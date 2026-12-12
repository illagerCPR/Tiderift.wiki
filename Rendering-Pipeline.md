# 渲染管线

一帧的旅程：`Game.loop` 的 rAF 驱动 `Game.update` → `game.renderer.render()`（无参、固定渲染游戏场景）→ "完整"光照档走 PostFX 后处理链、其余档直渲 THREE 场景。地形生成与网格构建都已下沉到 Worker 线程，主线程只做装配与提交——见 [确定性世界生成](Deterministic-Worldgen) 与 [光照引擎](Lighting-Engine)。

## 渲染链路一览

| 环节 | 职责 | 源码 |
|---|---|---|
| Renderer 包装类 | 持有 `THREE.WebGLRenderer`/`scene`/`camera`；`render()` 无参固定渲游戏场景（完整档经 PostFX）；相机启用 layer 1（天体）与 layer 2（水面） | `src/render/Renderer.js` |
| PostFX 后处理链 | RenderPass → UnrealBloomPass（半分辨率）→ GodRays → ColorGrade → OutputPass；惰性构建，构建失败 try/catch 回退直渲；WebGL2 才开 `samples:4` MSAA | `src/render/PostFX.js` |
| 区块网格 | `_collectData` 纯数据收集（Worker 复用）+ `assembleMeshes` 主线程 THREE 装配；solid/water/light 三组，水面与**均一实体面**都做贪心合并 | `src/render/ChunkMesh.js` |
| 天空 | 云/星空/方形日月/水面流动动画/水下滤镜；完整档的天空球是**天顶+地平线双色渐变 + 方向光晕**（B59 R3），雾色取地平线色 | `src/render/Sky.js` / `src/render/SkyGradient.js` |
| 体素光注入 | 顶点色（平滑光照+AO）、16 色号顶点属性 `aBlockColor`、共享 shader uniform；完整档按 LUT 曲线取光 | `src/render/VoxelLight.js` / `src/render/light/` |
| 完整档效果 | 太阳阴影 `SunShadow.js` / 平面真反射 `PlanarReflection.js`（详见 [光照引擎](Lighting-Engine)） | `src/render/` |

### 渲染器包装类陷阱（新渲染入口必读）

`game.renderer` 是 `Renderer` **包装类**，其 `render()` **无参**、固定渲染游戏 scene/camera。子系统想自己画别的场景（如主菜单全景）必须取底层 `game.renderer.renderer`（THREE.WebGLRenderer 实例）自行传 `(scene, camera)`；把 `(scene, camera)` 传给包装类会被**静默忽略**——不报错、帧帧渲染空游戏场景，表象是白屏（曾真出）。`PanoramaBake` 与 `Panorama` 均按此写法；菜单期 `Game.loop` 因 `running=false` 自停，画布仅由 `Panorama._tick` 驱动，无双渲染打架。

## 地形与网格构建 Worker 化

### TerrainWorker（地形生成）

| 组件 | 行为 |
|---|---|
| `src/workers/TerrainWorker.js` | 每 `seed + biomeScale` 缓存一个 `TerrainGenerator`（噪声表初始化较重），LRU ≤4 防换房/换维堆积；块数据 `chunk.blocks.buffer` 以 Transferable 零拷贝回传 |
| `src/workers/TerrainWorkerClient.js` | 请求-回执队列 + 轮询（RR）分发 2 个 worker；`onerror` 置 `broken=true` 熔断并 reject 全部在途请求 |
| 回退 | `broken` 后全部走主线程同步 `ensureChunk`；headless 无 Worker 环境（构造失败→broken）自动同步路径 |

调用约定（勿改）：

- `World.ensureChunk(cx, cz)` **保持同步**——`setBlock` 等大量调用方依赖即时语义；
- 异步预取走 `World.requestChunk(cx, cz)`：返回 `true` = 已有/已在途；`false` = 当前不可用（非主世界/Worker 失败），调用方 `if (!requestChunk()) ensureChunk()` 回退；
- worker 回执与同步路径共用收尾 `_finalizeChunk(c)`：applyModifications → initChunkLight → 作物扫描，**顺序勿变**（LightEngine 邻居导入语义耦合）；回执到达时同步路径已建 → 丢弃；
- 仅主世界注入（nether/end/aether 生成器类不同）；`_disposeWorld` 首行 `terrainWorker.dispose()` terminate（新建型资源跨存档必须销毁）；
- Worker 模块图必须补 `import '../blocks/BlockDefs.js'` 副作用注册——方块 id 注册在模块顶层执行，缺它则 BlockRegistry 为空、生成全空气（且 `ok:true` 不报错）。

### MeshWorker（网格构建）

- **收集/装配分离**：`ChunkMesh._collectData(chunk)` 纯数据收集（typed arrays + portalCells，只依赖本地缓存与 `BlockRegistry`，与 world/Three 零耦合），Worker 直接复用同一实现，与同步路径字节级一致；`assembleMeshes(out, chunk)` 主线程专用 THREE 装配。
- **派发**（`Game._dispatchMeshBuild`）：填缓存 → `slice()` 三份副本（勿转移 scratch 本体）→ worker build（transfer）→ 回执校验 `world.getChunk === chunk && _meshVersion === version` 后装配替换；`chunk._meshInFlight` 防重复派发；异常置 `meshWorker.broken=true` 熔断 + 立即同步 build 兜底。版本号 `_meshBuildSeq` 是 Game 全局单调序号。
- **预算**：`rebuildDirtyChunks` 按 12ms 预算每帧多次派发（每派发仅 ~1-2ms 缓存填充+拷贝，~20ms 收集已卸给 Worker）。

⚠️ **three 0.160 陷阱**：`geo.setIndex(原始 TypedArray)` 会被原样存为 `geo.index`（不是 BufferAttribute），渲染期读 `attribute.array` → undefined → 崩溃 → rAF 链断裂、画面冻结且 loop 静默死亡。typed array 索引必须 `geo.setIndex(new THREE.BufferAttribute(g.index, 1))` 显式包装，solid/water/light 三组都要。

**CW-1 区块边界水体直线分界（Build 24 根治，自初始 commit 前遗留）**：症状是相邻区块的水面交界处出现一条直线分界。三层根因逐层修复——① 未加载邻居被当空气，多画边界剖面；② 邻居就绪后两侧光照价差已不存在，网格永不重建；③ 邻居数据到位触发的重建请求被 worker 在途状态吞掉。修复后初载与远距传送均行为级验证逐顶点收敛（断言入 `build24-fixes.mjs`）。

**流体部分水位与通用 AABB 盒（Build 26/27）**：流体顶点按**流动等级高度**渲染（源 8/9 高、下落柱满高），`_mergeWaterTops` 按 (y, 高度) 分层贪心合并，同型流体顶/底面恒剔内面、侧面仅同高剔（不同高画出台阶侧壁）；岩浆部分高度与 light mesh 对齐。`ChunkMesh.addBox` 是通用 AABB 盒渲染器（盒空间坐标即 UV 比例切条，贴边内缩防 z-fighting），门板 3/16 贴边与床面 9/16 都走它，为未来楼梯/台阶留口；worker 与主线程共用 `_collectData` 自动生效。

### 实体方块贪心合并（Build 39 / 40）

`_collectData` 内对「四角天光、方块光、AO **全等且互等**」的普通立方体面做**逐切片二维贪心**，同贴图、同朝向、同光照的相邻面合成一张四边形。判据不能放宽：合并四边形只有 4 个顶点，只要有一格带梯度，插值就与原逐格插值不同；流体与自发光面另外排除（它们各自已有合并/共面逻辑）。

| 项 | 说明 |
|---|---|
| 切片轴 | ±X → `slice=x/u=y/v=z`；±Y → `slice=y/u=x/v=z`；±Z → `slice=z/u=x/v=y`；平面格数上界 256×16 |
| 图集平铺 | 合并面跨多格后不能靠重复 UV（图集里会采到邻格），改用顶点属性 **`aUvTile(u0, v0, repU, repV)`**，片元里 `fract` 在图集子区域内按格重复；未合并面填 `(u0,v0,1,1)`，行为逐像素不变 |
| 采样细节 | `rep` 乘 0.999999 压缩，防 `fract(1.0)=0` 让四边形远边采到对侧纹素；图集是 `NearestFilter` + 不开 mipmap，**勿改成线性过滤或 mip** |
| `uAtlasSpan` | 图集单 tile 跨度，构造期从 `atlasUV` 首项推导——**图集若是等距网格才成立**，改成不等距格这套平铺直接失效 |
| 收益 | 实测 solid 顶点数与四边形数各 **−31.0%**（49 区块），`_collectData` 每区块 +2.1% |
| 开关 | `RenderQuality.greedyMesh`（默认开，仅供同场景 A/B 对拍，不接设置面板）；**必须随派发下发到 Worker**，否则主线程与 Worker 各渲一套 |

**B40 的教训（u/v 轴写反 → 贴图拉伸）**：顶点 UV 顺序 `(u0,v0)(u0,v1)(u1,v0)(u1,v1)` 决定「角0→角1 是纹理 **v** 方向、角0→角2 是 **u** 方向」。B39 把两者写反，合并面的 `repU/repV` 互换——贪心先沿一个轴铺满再向另一轴扩展，平坦地表极易产出 16×1 长条合并区，于是贴图被压成 16 倍细条、另一向拉长 16 倍，就是玩家截图里那条"材质被异常拉伸"。方形合并区（w=d）前后逐像素相同，所以 B39 的方形平板自检没抓到。

回归网 `tests/build40-greedy-uv-axis.mjs` 用**独立 oracle**：从已输出的 `position` 反推「顶点0→顶点2 的物理距离（格）」作为 `repU`、「顶点0→顶点1 的距离」作为 `repV`，不复用 `FACE_UV_AXIS` 的推导——回退到旧写法时 3 条断言必红。

## 薄片几何：交叉面双面绕向（Build 64）

`ChunkMesh.addCross` 画的是**单层薄片**（两个交叉面）——作物、火把、花、蘑菇、草丛、紫颂、按钮、拉杆、红石线都走它。旧实现每个交叉面只推一组三角形，两片外法线分别是 `+x-z` 与 `+x+z`，于是 `-x` 那一整象限（`x<0` 且 `|x|>|z|`）两片都是背面，被 `FrontSide` + `alphaTest` 整片剔除：从西南方走近，整片小麦只剩边缘几根细线，某些方向干脆"消失"（玩家截图里的"一排细黄竖线"）。

修法是每个交叉面追加一组**反向索引**（与 `addFlat` / `addPortalPane` 已有写法一致）：顶点、法线、UV、`aUvTile`、顶点色、方块光色全部不动，只多 12 个索引/面。变量控制实测：退回旧写法时 6 条断言变红（缺方位 `3,4,5`）。

**不要把 solid/light 材质改成 `DoubleSide`**：那会让整个区块的实心面都双面渲染（填充翻倍），而 AO/法线都是按正面设计的。双面只属于薄片几何，就该由几何自己写第二组绕向。回归 `tests/build64-cross-double-sided.mjs` 对注册表里**全部** `renderType==='cross'` 方块逐个断言 8 顶点/8 三角形、正反 dot = −1、水平 8 方位各至少一个正面三角形。

## 顶点色号与水深色（Build 59 R5 / 60 R2）

`_collectData` 除了逐顶点光照，还产出两类写进顶点属性的颜色数据，**都没有新增顶点属性之外的结构**：

| 数据 | 载体 | 用途 |
|---|---|---|
| 方块光色号 | 顶点属性 `aBlockColor`（Uint8×3 normalized） | 完整档彩色方块光；四角平滑时只对 `blkL>0` 的邻居求均值并**重新归一化**，否则着色边缘会变暗 |
| 水深乘子 | **既有**顶点色通道 | 水面格向下数连续水格（上限 24）取 `WATER_DEPTH_TINT` 乘子，浅水亮青、深水暗蓝 |

贪心合并的判据里包含颜色（`recs.col[i] === recs.col[j]`）与四角光照全等——只要有一格颜色或梯度不同就不能合并，否则合并后色相/明暗会错。详见[光照引擎](Lighting-Engine)。



所有材质必须程序化绘制，无外部图片资源：`src/render/SVGTextures.js` 走 SVG 字符串 → Canvas → THREE.Texture 管线，16×16 像素风。

| 项 | 说明 |
|---|---|
| 方块材质 | `src/blocks/BlockDefs.js`：`makeTex/setPx/fillRect/rgb/hash2` 像素画工具 + 三色噪声 `noiseTex`（基色为主 + 暗/亮碎点 + 抖动）+ 2×2 斑驳 `blotchTex`；结构化图案按原版配色校准（圆石错缝、石砖受光边、木板端缝、原木年轮等） |
| 定向面 | 方块可声明 `textures.front` + `facing` → **`faceTex = {n,s,e,w}`**（正面 = front，其余 = side）；`ChunkMesh` 的 `faceTexName(def, face)` 统一取纹理键（cube 主路径与 `addBox` 形制路径共用）。箱子锁扣、熔炉炉口、头颅五官只出现在朝向面（Build 28） |
| 物品图标 | `src/items/ItemDefs.js`：`art()` 助手（对角柄/撒点等）+ `P` 调色板 [亮,基,暗] 三色纪律；撒点必须用确定性 `rng(seed)`，勿回退 Math.random（破坏确定性生成约定） |
| 规模 | **239** 种非空气方块（注册表 240 项含空气）/ 150 种物品注册（纹理键 **237**，多面方块按 top/side/bottom 拆分；状态家族共用纹理） |
| 兼容面 | 注册名 / textures key / SVG 管线是存档与合成兼容面，不得改动（`redstone_block` 双注册已清理）；**方块数字 id = 注册顺序**，新变体一律追加到 `BlockDefs.js` 文件末尾（见 [踩坑备忘集](Known-Pitfalls)） |
| 平铺约束 | 水体波纹用 `sin(x*π/8 + y*π/4)`（16 的整数分频周期）保证 RepeatWrapping 无缝，勿改非周期函数 |

## 方块图标：等轴三面渲染（Beta Build 29）

`src/render/BlockIcon.js` 是**方块图标统一入口**：`drawIconInto(ctx, size, name, resolveItemSvg, isStale)` 三级解析——物品 SVG 平铺 → 满格立方方块等轴三面（`getBlockIcon`）→ 其余方块单面平铺兜底（`getFlatBlockSvg`）。**新 UI 一律调用它，禁止自绘方块图标链**。

| 项 | 说明 |
|---|---|
| 等轴几何 | 32px 设计基准：菱形上顶点 (16,2) / 左 (2,10) / 右 (30,10) / 前 (16,18)，侧棱高 14；三组矩阵按 16px 源图归一（0.875 = 14/16），`setTransform` 后直接 `drawImage`，**用完必须复位** `setTransform(1,0,0,1,0,0)` |
| 面亮度 | 原版同款 top **1.0** / 左面 front **0.8** / 右面 side **0.6**——箱子锁扣、熔炉炉口出现在左面且比顶面暗一档 |
| 压暗两步 | `multiply` + `destination-in` 缺一不可：只 multiply 会把透明像素填成灰块（火把/玻璃类贴图糊成方片），`destination-in` 用原图抠回 alpha |
| 形制判定 | `isIsoBlock(def)`（`ItemCategories.js` 纯函数）：`renderType === 'cube'` 且无 `shape` 且非流体才等轴；cross/portal/flat、门/床/活板门（带 shape）→ 平铺 sprite |
| 缓存 | 图标 canvas 按 `` `${name}@${size}` `` 存 **Promise**（并发首绘只建一次）；变暗贴图 `WeakMap<Image, Map<level, canvas>>`，二次绘制全同步 |
| 调用站 | Hotbar / InventoryScreen / ChestScreen / FurnaceScreen / TradeScreen / RecipeViewer / RemoteHotbarSprite **7 站统一委托**；`isStale` 守卫延续防闪烁语义 |

当前口径：创造栏 134 个方块中 **116 个等轴、18 个平铺**（流体被过滤，平铺的是 cross/portal/门床类形制方块；草径等非满格形制方块走单面平铺）。

## ParticleSystem 粒子

`src/render/ParticleSystem.js`：THREE.Points + 顶点色 + 对象池 1600（swap-with-last）。两个实例由 `Game.start` 创建：

| 实例 | 尺寸 | 取色/发光 |
|---|---|---|
| `game.particles` 方块碎屑 | 0.12 | 生成时从图集 canvas 采样贴图像素色，并按体素光衰减（洞里碎屑发暗）；完整档改调 `LightingModel.evaluate()` 的 JS 镜像，与地形同一套曲线 |
| `game.fireParticles` 火焰烟 | 0.09 | 自发光不衰减（火把/燃烧实体/熔岩火花） |

爆炸碎屑经 `redstone.onBlockDestroyed` / `mobManager.onBlockDestroyed` 回调注入（Game.start 注入，回调内必须判空 `this.particles`）。熔岩点燃玩家：`player.onFire=3`（入水即灭）+ 每秒 1 血 + 火焰粒子 + 火屏滤镜。粒子是新建型子系统：`start()` 创建、`_disposeWorld()` dispose。密度受视频设置"粒子密度"档控制。

## 主菜单全景

`src/render/Panorama.js` 播放 `res/panorama/{px,nx,py,ny,pz,nz}.jpg`（512² 六面 90°，~280KB）：BoxGeometry(BackSide) 内壁天空盒自转 + 动态云层（`makeCloudTexture` 从 Sky.js 导出，offset 漂移）。烘焙工具 `src/render/PanoramaBake.js`（URL `?bake-panorama=1` 触发；Build 24/25 两度重写：机位从六面独立群系收敛为**单一机位**，六面共享中心连续拍摄消除 cubemap 接缝；逐面生命周期加载→拍→释放控内存峰值；完整光照增强档烘焙）。**勿回退实时渲染小世界**：构建等待 2-4s、机位难控、无头验证困难。

**Build 57 起全景改为额外内容展示**：烘焙世界开启 `{ industry: true, magic: true }` 双清单并**恢复结构生成**（B25 的「禁结构、画面零建筑」作废，回归断言已同步）。种子 193 下潮工断坊 `(168,152)` 与主世界回响遗迹 `(168,136)` 只隔 16 格，`pickExtraShowcase` 取最近的一对、机位放在两处连线中点的侧向（约 48° 夹角、15~30 格），六面仍从**同一 center** 拍摄保证 cubemap 连续；找不到成对结构时退回 B25 的 `pickPanoramaSpot`（多群系交界）。产物仍是 `res/panorama/{px,nx,py,ny,pz,nz}.jpg`（512²，py 为天空面、压缩后体积天然偏小）。激活期画布 CSS `blur(4px)+brightness(0.9)`，进入游戏必须清除。

## 天空系统（Sky.js / SkyGradient.js）

B59 R3 起天空分两条路径：**完整档走渐变**（`SkyGradient` 的 ShaderMaterial），**关闭/基础档与固定天色维度走下平色路径**（`uMode = 0`，与旧纯色球逐像素一致，属红线）。

| 元素 | 玩家可见表现 |
|---|---|
| 天顶/地平线渐变 | 完整档按视线仰角在天顶色与地平线色之间插值，`pow(up, 1.25)` 让地平线附近的暖带更宽；地平线以下压暗一档（飞天俯视时下半球不与环境同样亮） |
| 太阳方向光晕 | 宽晕（`pow 5`）+ 紧核（`pow 32`）叠加，贴地平线最暖（橙红）、正午收敛为淡金；晨昏在地平线拉出暖带 |
| 雾 | 颜色取**地平线色**（不再复制天空球色），与天空连续；完整档另有高度雾（低处更浓、山巅更透），水下单独雾色/雾距 |
| 云层 | 云纹理随风漂移（`Sky.wind` 公开字段，每帧喂 `uWind`；[云影](Lighting-Engine)与云层 offset 同源） |
| 星空 | 夜间星点（layer 0，不进体积光掩码防噪点） |
| 方形太阳/月亮 | 方形日月盘随 `sky.time` 走 layer 1（体积光/水面反射可见）；夜晚 `shadowOn=false` |
| 晨昏光晕 | 旧 `sunGlow` sprite 在完整档直接隐藏（泛光会把晨昏天推白），基础/关闭档保持可见 |
| 水面流动动画 | 水材质波纹随 `uTime` 流动（暂停冻结属预期） |
| 水下滤镜 | 入水后屏幕滤镜与雾效变化 |

> 具体色值、锚点与验收数据见[光照引擎](Lighting-Engine)的「天空渐变与大气」节；本页只讲它在管线里的位置。**改 `SkyGradient.SKY_STOPS` 前先读 B60 R3 的色调映射实测结论**——正午偏白不是曲线问题，加深天顶色才是入口。

时间轴 `sky.time` ∈ [0,1]：半夜 0.00 / 日出 0.25 / 正午 0.50 / 日落 0.75（[命令面板](Commands-Panel)预设同款）。联机时昼夜由服务器权威同步（见 [Network-Protocol](Network-Protocol)）。

## 远端玩家渲染

实现位于 `src/entity/RemotePlayer.js` 与 `src/render/RemoteHotbarSprite.js`：

| 能力 | 说明 |
|---|---|
| 位置插值 | 时间戳对齐 + 按网络抖动自适应延迟（RTT 为主信号），各端不漂移 |
| 行走摆臂/头部俯仰 | 按远端移动与视角状态驱动动画 |
| 3D 手持物 | 方块为六面贴图立方体、cross 方块与物品为**像素挤出 3D 模型**（Alpha Build 7 起，与本地手持物共享几何缓存）；挖掘挥动联动；手持物可能穿墙（与原版一致的简化处理） |
| 玩家皮肤 | 双层贴图（base + overlay）+ classic/slim 双模型，按 `skin_set` 同步；模档与几何不符时自动重建双臂几何（Alpha Build 21） |
| 头顶快捷栏 | 整条快捷栏快照同步（选中槽位与手持物），新加入者可见 |

本地第一人称手持物由 `src/render/FirstPersonHand.js` + `HeldItemMesh.js` 渲染（像素挤出见下节）。第一人称手臂在 **B41** 重做：盒子长轴改回 **Y**（与原版模型同构）、六面各取皮肤对应区域（与第三人称同一套 `FACE_MAP`）、整块绕 X 转 `π/2 + 0.55` 让手落远端、臂正面朝上，并把手臂从视野外抬进画面、手持物挂到掌前；**B46** 再补上第二层皮肤（袖子）——同尺寸盒 + overlay UV + `alphaTest: 0.01`，作为手臂网格的**子节点**随挥动一起动，外扩比例与第三人称共用 `overlayScaleFactor(px) = (px+0.5)/px`；**B49** 起手持物品时整条手臂隐藏（只切 `armMesh.visible`，袖子跟着藏）。体素光染色对 base 与 overlay 两个材质各自快照基色。

### 玩家皮肤与玩家模型（Alpha Build 21）

- **皮肤核心 `src/entity/PlayerSkin.js`**：`partRects(model)` 纯函数区域表（classic/slim 双模型，slim 仅臂宽 3px；六面区域按 Minecraft 标准排布公式推导）；`applySkinToRig` **双层应用**——base 覆写 mesh UV + 材质，overlay 克隆几何 + 外扩 0.5px 壳挂同 pivot + alphaTest 防透明排序；legacy 64×32 自动归一化。
- **布局 `buildParts(model)`**：与原版比例对齐（head 8³ / body 8×12×4 / arm 4(3)×12×4 / leg 4×12×4 px，1px=1/16 格、总高 32px，肩髋 pivot 比部件顶低 2px）；`LocalPlayerModel`（第三人称本地方块人）与 `RemotePlayer` 共源。两处修复：抬头反向低头（rotation.x 翻正为 `+pitch`）、手持物挂点从模型背后移到掌前。
- **皮肤来源三路**：内置默认（`res/default_skin/` classic+slim）→ 本地上传 PNG（校验归一）→ 服务器代理按用户名拉取（见 [Server-Internals](Server-Internals)）；`SkinScreen`（主菜单小按钮进入）提供 2D 正面预览 / 切档 / 上传 / 拉取 / 恢复默认；偏好持久化在 localStorage `project-mc-skin-v1`。
- **实体体素光染色（Build 22）**：本地/联机玩家与第一人称手臂按所在格体素光采样染色，夜间火把旁走 emissive 暖光通道（`emissiveMap = map` 保持纹理、白天自动归零）；怪物与玩家观感统一。
- **六面 UV 纠偏（Build 41）**：`FACE_MAP` 的 `back` 多翻了 u（后脑/后背左右镜像）、`top` 少翻 v（头顶前后颠倒）、`bottom` 多翻 v（底面颠倒）；right/left/front 本来就对，而默认皮肤这几处多为对称纯色，所以自 B21 起一直没被发现。判据不靠肉眼——以 **skinview3d 3.4.2** 的 `setUVs` 为参考实现，把两边折算成「角色空间角点 + 面法线 → 图集像素」逐点比对 **6 部件 × 6 面 × 4 角 = 144 点**，穷举 64 种翻转组合后唯一零差异方案是 `top[U,V] / bottom[U] / back[无]`。改这张表必须跑 `tests/build41-skin-uv.mjs`（144 点钉值 + 旧表负控）。
- **legacy 64×32 归一化（Build 41）**：旧实现只把下半身下移 16px，左臂/左腿的 base 与 overlay 仍是透明 → 不透明材质把四肢渲染成**纯黑**。现在按 1.8 语义补位：左肢 base 取右肢的几何镜像、overlay 直拷自身 base、**head 的 hat 区保持原样**（1.7 皮肤自带帽层，拿 base 顶替会让头顶凭空多一层放大的头）。执行顺序有依赖：镜像算子必须排在 overlay 直拷之前。
- **线上取皮肤候选链（Build 41）**：跨域镜像图必须 `crossOrigin='anonymous'` 载入，否则画布被污染、`toDataURL` 抛 `SecurityError`；静态托管不再尝试必然被混合内容拦截的 `http://<站点>:3001`，候选链收敛为「联机代理 → 本机 3001（仅本地或 http 页面）→ minotar → mc-heads」。详见[在线试玩与部署](Web-Deploy)。

### 掉落物渲染（Alpha Build 10）

`DropMesh.js` 复用 HeldItemMesh 模板（方块 = 图集小立方 / 物品与 cross = 像素挤出 / portal = 薄片）：掉落组 = 模型（缩放 0.25，自旋 + 触地正弦浮动）+ 阴影贴片 + 数量角标精灵（count≥2 显示）；模板异步就绪时**必须自检 drop 仍存活**（拾取/焚毁可能早于模板完成）；模板进程级缓存共享 clone，drop 移除仅 scene.remove 不 dispose。物理与磁吸拾取见 [Inventory-Crafting](Inventory-Crafting)。

### 手持物像素挤出（Alpha Build 7）

`HeldItemMesh.extrudeSpriteGeometry(data, w, h, depth=0.125)` 替代物品 / cross 方块的双面贴图薄片：

- 贴图 32×32 中 **alpha≥128 的每个像素**生成一个带厚度的小立方体，**只输出暴露面**（前后恒暴露，±x/±y 相邻像素透明才生成侧面）——剑刃、工具柄呈现真实 3D 厚度；
- UV：front / back 用整像素 UV，侧面用像素窄条（取边缘色）；尺寸归一 [-0.5,0.5]²，canvas 行号 → 世界坐标 `Y=(y)=>0.5-y/h`（**行号翻转方向勿反**，反了物品上下颠倒）；
- 材质沿用 heldMaterial（Lambert + DoubleSide 兜底绕向 + alphaTest + 低强度自发光）；普通方块仍是 BoxGeometry 六面、portal 保持薄片；几何构建一次进进程缓存（cache Map），clone 零拷贝；
- **勿改回 PlaneGeometry 薄片**；远端玩家（RemotePlayer）手持物共享该缓存，自动受益。

## 蓝图幽灵预览（Beta Build 35）

`src/render/GhostPreview.js` 是建筑蓝图的**纯视觉**预览：不写世界、不生成区块、不触发光照重算。

- 共享 `geometry` / `material` 是**模块级单例**（半透明体素），关闭时不得释放；
- 每次重建的轮廓 `LineSegments` 的 geometry/material 与 `InstancedMesh.instanceMatrix` 缓冲必须显式释放（`InstancedMesh.dispose()`）；
- 方块数超过 **4096** 时降级为包围盒提示，避免实例过多拖慢画面；
- 支持 90° 旋转与逐格升降；关闭、换维、重开世界即释放（`_disposeWorld` 收口）。

## 渲染统计口径（Build 49）

`THREE.WebGLRenderer.info` 默认 `autoReset = true`——**每次 `render()` 前清零**。本管线一帧可能跑多遍（反射 RT → 太阳掩码两遍 → composer 多 pass → 影子 pass），照默认读到的只是最后一遍（约一个全屏 quad 的数字），F3 面板会显得"渲染开销莫名很小"。

现在的口径：

| 项 | 做法 |
|---|---|
| 清零 | `Renderer` 构造时 `info.autoReset = false`，`Game.loop()` **帧首**调 `resetStats()` |
| 读取 | 帧末（`render()` 之后）读 `get stats()`，即**整帧所有 pass 的累计** |
| 入口 | 只有 `Renderer.resetStats()` 与 `Renderer.stats` 两个成员；调试屏只认这两个，别在别处直接摸底层 `renderer.info` |

参考量级（1280×720、SwiftShader 软渲染、完整档效果关闭）：约 200–380 draw calls / 41 万–80 万三角面。

## 设计约束（贡献者必读）

- 新渲染入口勿持包装类调 `render(scene, camera)`（静默忽略 → 白屏）；子系统自持循环（如全景）不得与 `Game.loop` 双驱动。
- 直渲路径必须保持 `NoToneMapping`（只有完整档切 ACESFilmic），否则双重色调映射；主菜单全景自持渲染不经 PostFX 链。全景烘焙读同一套光模（`PanoramaBake` 里 `uLightMode.value = 1`），保证菜单背景与进游戏后的观感一致。
- 主线程只做装配：新增大计算量渲染准备优先下沉 Worker，保持"收集纯数据、主线程装配"分层。**新增顶点属性 / Worker 载荷字段必须同时改 `MeshWorker` 与 `MeshWorkerClient`**，否则 Worker 路径与同步路径各渲一套（B39 的 `greedyMesh` 缺传就是前车之鉴）。
- 薄片的双面渲染由几何写反向索引完成，**不要给 solid/light 材质开 `DoubleSide`**；双面会让整区块实心面填充翻倍，并破坏按正面设计的 AO/法线。
- 新增完整档效果挂进 `LightingModel.GFX_TIERS` 能力表，由 `Settings.applySettings` 统一下发 uniform；不要在 `Game.update` 里散写 `if (settings.gfx === 'full')`。
- 验证口径：视觉断言用 `gl.readPixels` 数值差分（开/关各取一帧比 >6/255 像素占比），肉眼 JPEG 对比太粗；headless 软渲染 FPS 绝对值无意义但 A/B 相对值可信；对持续渲染的 WebGL 画布，无头截图可能冻结在旧帧，以 `readPixels` 帧缓冲导出为准；eval 与 RAF 循环竞速时切档/改 uniform 后须 sleep ≥1s 再断言。

> 素材来源：project-mc/README.md（§特性列表·§项目结构·§联机）；docs/agent-notes/rendering-lighting.md（Idea-3B-② 网格 Worker 化、阶段 9、验证方法论、Build 7 手持物像素挤出、B39 贪心合并、B40 u/v 轴修复、B41 皮肤六面/legacy/第一人称手臂、B49 渲染统计、**B59 光模/天空/阴影/水体、B60 彩色光与色调映射、B64 交叉面双面绕向**）；docs/agent-notes/ui-misc.md（CubeWorld 改造节：渲染器包装类陷阱/全景/粒子/物品重绘、Build 10 掉落物批次备忘、B41 皮肤来源链）、docs/agent-notes/worldgen-structures.md（B57 全景改为额外内容展示）；docs/agent-notes/animation.md（B46 手臂二层皮肤）；src/render/Renderer.js、src/workers/TerrainWorker*.js、src/render/ParticleSystem.js、src/render/SVGTextures.js、src/render/ChunkMesh.js、src/render/SkyGradient.js、src/render/VoxelLight.js、src/render/HeldItemMesh.js、src/entity/PlayerSkin.js 结构抽查；GitHub Releases alpha-build-10 / 21 / 22、beta-build-39 ~ 49、beta-build-59 / 60 / 64
