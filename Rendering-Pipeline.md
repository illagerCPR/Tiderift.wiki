# 渲染管线

一帧的旅程：`Game.loop` 的 rAF 驱动 `Game.update` → `game.renderer.render()`（无参、固定渲染游戏场景）→ "完整"光照档走 PostFX 后处理链、其余档直渲 THREE 场景。地形生成与网格构建都已下沉到 Worker 线程，主线程只做装配与提交——见 [确定性世界生成](Deterministic-Worldgen) 与 [光照引擎](Lighting-Engine)。

## 渲染链路一览

| 环节 | 职责 | 源码 |
|---|---|---|
| Renderer 包装类 | 持有 `THREE.WebGLRenderer`/`scene`/`camera`；`render()` 无参固定渲游戏场景（完整档经 PostFX）；相机启用 layer 1（天体）与 layer 2（水面） | `src/render/Renderer.js` |
| PostFX 后处理链 | RenderPass → UnrealBloomPass（半分辨率）→ GodRays → ColorGrade → OutputPass；惰性构建，构建失败 try/catch 回退直渲；WebGL2 才开 `samples:4` MSAA | `src/render/PostFX.js` |
| 区块网格 | `_collectData` 纯数据收集（Worker 复用）+ `assembleMeshes` 主线程 THREE 装配；solid/water/light 三组，水面贪心合并 | `src/render/ChunkMesh.js` |
| 天空 | 云/星空/方形日月/晨昏光晕/水面流动动画/水下滤镜 | `src/render/Sky.js` |
| 体素光注入 | 顶点色（平滑光照+AO）与共享 shader uniform | `src/render/VoxelLight.js` |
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

## SVGTextures 程序化贴图

所有材质必须程序化绘制，无外部图片资源：`src/render/SVGTextures.js` 走 SVG 字符串 → Canvas → THREE.Texture 管线，16×16 像素风。

| 项 | 说明 |
|---|---|
| 方块材质 | `src/blocks/BlockDefs.js`：`makeTex/setPx/fillRect/rgb/hash2` 像素画工具 + 三色噪声 `noiseTex`（基色为主 + 暗/亮碎点 + 抖动）+ 2×2 斑驳 `blotchTex`；结构化图案按原版配色校准（圆石错缝、石砖受光边、木板端缝、原木年轮等） |
| 定向面 | 方块可声明 `textures.front` + `facing` → **`faceTex = {n,s,e,w}`**（正面 = front，其余 = side）；`ChunkMesh` 的 `faceTexName(def, face)` 统一取纹理键（cube 主路径与 `addBox` 形制路径共用）。箱子锁扣、熔炉炉口、头颅五官只出现在朝向面（Build 28） |
| 物品图标 | `src/items/ItemDefs.js`：`art()` 助手（对角柄/撒点等）+ `P` 调色板 [亮,基,暗] 三色纪律；撒点必须用确定性 `rng(seed)`，勿回退 Math.random（破坏确定性生成约定） |
| 规模 | 222 种方块 / 140 种物品注册（纹理键 203，多面方块按 top/side/bottom 拆分；状态家族共用纹理） |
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

当前口径：创造栏 125 个方块中 **108 个等轴、17 个平铺**（流体被过滤，平铺的是 cross/portal/门床类形制方块）。

## ParticleSystem 粒子

`src/render/ParticleSystem.js`：THREE.Points + 顶点色 + 对象池 1600（swap-with-last）。两个实例由 `Game.start` 创建：

| 实例 | 尺寸 | 取色/发光 |
|---|---|---|
| `game.particles` 方块碎屑 | 0.12 | 生成时从图集 canvas 采样贴图像素色，并按体素光衰减（洞里碎屑发暗） |
| `game.fireParticles` 火焰烟 | 0.09 | 自发光不衰减（火把/燃烧实体/熔岩火花） |

爆炸碎屑经 `redstone.onBlockDestroyed` / `mobManager.onBlockDestroyed` 回调注入（Game.start 注入，回调内必须判空 `this.particles`）。熔岩点燃玩家：`player.onFire=3`（入水即灭）+ 每秒 1 血 + 火焰粒子 + 火屏滤镜。粒子是新建型子系统：`start()` 创建、`_disposeWorld()` dispose。密度受视频设置"粒子密度"档控制。

## 主菜单全景

`src/render/Panorama.js` 播放 `res/panorama/{px,nx,py,ny,pz,nz}.jpg`（512² 六面 90°，~280KB）：BoxGeometry(BackSide) 内壁天空盒自转 + 动态云层（`makeCloudTexture` 从 Sky.js 导出，offset 漂移）。烘焙工具 `src/render/PanoramaBake.js`（URL `?bake-panorama=1` 触发；Build 24/25 两度重写：机位从六面独立群系收敛为**单一机位**——`pickPanoramaSpot` 按群系多样性探针选址多群系交界带，六面共享中心连续拍摄消除 cubemap 接缝；逐面生命周期加载→拍→释放控内存峰值；烘焙世界经 `StructureManager.disabled` **禁用结构生成**，画面零建筑；完整光照增强档烘焙）。**勿回退实时渲染小世界**：构建等待 2-4s、机位难控、无头验证困难。激活期画布 CSS `blur(4px)+brightness(0.9)`，进入游戏必须清除。

## 天空系统（Sky.js）

| 元素 | 玩家可见表现 |
|---|---|
| 云层 | 云纹理随风漂移（`Sky.wind` 公开字段，每帧喂 `uWind`；[云影](Lighting-Engine)与云层 offset 同源） |
| 星空 | 夜间星点（layer 0，不进体积光掩码防噪点） |
| 方形太阳/月亮 | 方形日月盘随 `sky.time` 走 layer 1（体积光/水面反射可见）；夜晚 `shadowOn=false` |
| 晨昏光晕 | sunGlow sprite；完整档直接隐藏（泛光会把晨昏天推白），基础/关闭档保持可见 |
| 水面流动动画 | 水材质波纹随 `uTime` 流动（暂停冻结属预期） |
| 水下滤镜 | 入水后屏幕滤镜与雾效变化 |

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

本地第一人称手持物由 `src/render/FirstPersonHand.js` + `HeldItemMesh.js` 渲染（像素挤出见下节）；第一人称手臂贴皮肤右臂 UV，Build 22 起手臂模型缩小并接入体素光染色。同步边界与限制见 [Multiplayer-Limitations](Multiplayer-Limitations)。

### 玩家皮肤与玩家模型（Alpha Build 21）

- **皮肤核心 `src/entity/PlayerSkin.js`**：`partRects(model)` 纯函数区域表（classic/slim 双模型，slim 仅臂宽 3px；六面区域按 Minecraft 标准排布公式推导）；`applySkinToRig` **双层应用**——base 覆写 mesh UV + 材质，overlay 克隆几何 + 外扩 0.5px 壳挂同 pivot + alphaTest 防透明排序；legacy 64×32 自动归一化。
- **布局 `buildParts(model)`**：与原版比例对齐（head 8³ / body 8×12×4 / arm 4(3)×12×4 / leg 4×12×4 px，1px=1/16 格、总高 32px，肩髋 pivot 比部件顶低 2px）；`LocalPlayerModel`（第三人称本地方块人）与 `RemotePlayer` 共源。两处修复：抬头反向低头（rotation.x 翻正为 `+pitch`）、手持物挂点从模型背后移到掌前。
- **皮肤来源三路**：内置默认（`res/default_skin/` classic+slim）→ 本地上传 PNG（校验归一）→ 服务器代理按用户名拉取（见 [Server-Internals](Server-Internals)）；`SkinScreen`（主菜单小按钮进入）提供 2D 正面预览 / 切档 / 上传 / 拉取 / 恢复默认；偏好持久化在 localStorage `project-mc-skin-v1`。
- **实体体素光染色（Build 22）**：本地/联机玩家与第一人称手臂按所在格体素光采样染色，夜间火把旁走 emissive 暖光通道（`emissiveMap = map` 保持纹理、白天自动归零）；怪物与玩家观感统一。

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

## 设计约束（贡献者必读）

- 新渲染入口勿持包装类调 `render(scene, camera)`（静默忽略 → 白屏）；子系统自持循环（如全景）不得与 `Game.loop` 双驱动。
- 直渲路径必须保持 `NoToneMapping`（只有完整档切 ACESFilmic），否则双重色调映射；主菜单全景自持渲染不经 PostFX 链。
- 主线程只做装配：新增大计算量渲染准备优先下沉 Worker，保持"收集纯数据、主线程装配"分层。
- 验证口径：视觉断言用 `gl.readPixels` 数值差分（开/关各取一帧比 >6/255 像素占比），肉眼 JPEG 对比太粗；headless 软渲染 FPS 绝对值无意义但 A/B 相对值可信；对持续渲染的 WebGL 画布，无头截图可能冻结在旧帧，以 `readPixels` 帧缓冲导出为准；eval 与 RAF 循环竞速时切档/改 uniform 后须 sleep ≥1s 再断言。

> 素材来源：project-mc/README.md（§特性列表·§项目结构·§联机）；docs/agent-notes/rendering-lighting.md（Idea-3B-② 网格 Worker 化、阶段 9、验证方法论、Build 7 手持物像素挤出）；docs/agent-notes/ui-misc.md（CubeWorld 改造节：渲染器包装类陷阱/全景/粒子/物品重绘、Build 10 掉落物批次备忘）；src/render/Renderer.js、src/workers/TerrainWorker*.js、src/render/ParticleSystem.js、src/render/SVGTextures.js、src/render/HeldItemMesh.js、src/entity/PlayerSkin.js 结构抽查；GitHub Releases alpha-build-10 / 21 / 22
