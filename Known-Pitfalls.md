# 踩坑备忘集

> 本页从 `docs/agent-notes/` 全部 **20 篇**批次备忘（Build 50 起含 `infrastructure.md`，Build 56 起含 `extra-content.md`，Build 57 起含 `infrastructure.md`，Build 58 起含 `progression.md`）中提炼**可跨任务复用的教训**，按主题分组检索，供改代码前自查与 code review 引用。
>
> - 每条格式：**现象 → 原因 → 正确做法**，括号内为出处笔记；系统设计本身见对应页面（[Rendering-Pipeline](Rendering-Pipeline)、[Network-Protocol](Network-Protocol)、[Docker-Deployment](Docker-Deployment) 等）。
> - 素材没写的结论本页不收录；条目中的"勿回退"均有过实际翻车记录，改动相关代码前先读本页对应条目。
>
> **分组索引**：1 确定性 / Worker 与模块注册 · 2 渲染与 WebGL · 3 Vite 开发与验证探针 · 4 UI 子系统与生命周期 · 5 联机协议与同步 · 6 服务器与测试 · 7 世界生成参数 · 8 生存交互与物理 · 9 音频 · 10 Windows、容器与运维工具

## 1. 确定性 / Worker 与模块注册

- **worker 生成"全空气"且不报错** → 地形 worker 模块图漏了 `import '../blocks/BlockDefs.js'` 的顶层副作用（方块 id 在该模块顶层注册，主线程靠 Game.js 导入链完成）
  → worker 图必须补这行 import；BlockDefs 顶层只做 SVG 字符串生成、DOM 全在函数体内，worker 安全。故障表象只有字节数差异、非零块数 0，极易漏检。（ui）
- **`Math.random` 用错地方破坏联机一致** → 世界账本相关的一切（方块生成、结构布局、箱子内容 `chestLoot`/`villagerTrades`、纹理像素撒点）必须纯函数或种子化 rng
  → 物品像素画撒点用确定性 `rng(seed)`；掉落、掷眼碎裂、作物生长这类非账本随机才允许 `Math.random`（掉落不进世界账本、生长是 host 权威）。（ui / gameplay）
- **方块/物品 def 新增字段"写了不生效"** → `BlockRegistry.register` / `ItemRegistry.register` 是**白名单透传**，新字段不显式透传会被静默丢弃（`minTier`、`armorSlot`/`armorPoints` 都曾中招，行为全错）
  → 新字段必须同步加进 register 白名单；勿只看 BlockDefs/ItemDefs 源码就以为生效。（gameplay）
- **战利品表引用"幽灵物品"（箱子渲染空图标）** → 表条目引用了从未注册的物品（flint 曾如此）→ 物品先注册再进战利品表；排查箱子空图标先查注册表。（gameplay）
- **创造物品栏出现两个相同槽位** → `lever` / `stone_button` 等既是方块又是物品，合并展示列表不去重 → 方块优先、同名物品跳过；新加"既是方块又是物品"的项目先查双注册。（ui）
- **作物阶段方块对不上号** → `wheat_crop_0..7` 每阶段是独立方块 id 且**不依赖 id 连续**，`src/core/crops.js` 惰性查表 `CROP_STAGE_IDS` → 增删作物 id 必须同步该表。（gameplay）
- **旧存档读档炸掉 / 方块"变成别的东西"** → 背包序列化已升 V2 对象形 `{slots, armor}`，deserialize 双形兼容 → 旧数组形分支**不能删**（全部旧存档靠它）。同理，BlockDefs 追加新方块一律加在文件**末尾**（追加位置防方块 ID 错位）。（gameplay）
- **状态家族在文件中部展开 → 全表方块 ID 整体推移**（B27 门家族实锤：`note_block` 从 121 被推到 158，之后所有方块的数字 ID 变号，旧存档/联机账本里的方块全变别的东西）
  → **B28 起的铁律：本名留原位、变体只追加到 `BlockDefs.js` 文件末尾**；`build28-block-textures.mjs` 有 ID 零漂移钉值断言（改注册顺序必炸）。（rendering-animation）
- **同一族纹理"变体 = 基础图 + 叠加"写崩启动** → `pixelSvg(px)` 返回的是 **SVG 字符串**，对字符串调 `setPx/fillRect` 抛 `Cannot assign to read only property`（B28 踩到 3 次）
  → 必须拆两层：`xxxPx(seed) → 像素数组` + `xxxTex(seed) = pixelSvg(xxxPx(seed))`；漏了会让 `img.onerror` → 图集构建 reject → **游戏启动失败**（测试有全量 SVG 可渲染性断言）。（rendering-animation）
- **node 套件里 `ItemRegistry.getByName` 全空** → 套件只 `import ItemRegistry` 而没有副作用导入 `ItemDefs.js`（注册在模块顶层执行，与 worker 模块图同款陷阱，B29 再踩一次）
  → 测试里必须补 `import '../src/items/ItemDefs.js'`（方块侧同理补 `BlockDefs.js`）。（rendering-animation / ui）
- **worker 泄漏 / worker 挂了全卡死** → 新建型 worker 资源必须 `_disposeWorld()` 时 terminate/dispose（跨存档泄漏）；worker `.catch` 要置 `broken=true` 熔断并回退同步路径（headless 无 Worker 环境自动回退）
  → `World.ensureChunk` 保持同步语义，worker 化只新增 `requestChunk()` 供调用方显式回退；`_finalizeChunk` 的 applyModifications → initChunkLight → 作物扫描**顺序勿变**（LightEngine 邻居导入语义耦合）。（ui / rendering-animation）
- **注册名与 def 字段是兼容面** → `stack/food/tool/tier/durability/damage` 与注册名本身进存档/合成/协议 → 不得改动；localStorage 存档前缀 `project-mc-save-` 在仓库改名时也**特意不改**（改名会孤立浏览器现有存档）。（ui）

## 2. 渲染与 WebGL

- **自建渲染入口白屏（无报错）** → 把 `(scene, camera)` 传给了 `game.renderer` 包装类的 `render()`——它无参、固定渲染游戏场景，参数被静默忽略 → 子系统自渲染必须取底层 `game.renderer.renderer`（THREE.WebGLRenderer）。（ui）
- **`geo.setIndex(TypedArray)` 后画面冻结、rAF 静默死亡** → three 0.160 会把原始 TypedArray 原样存为 `geo.index`（不是 BufferAttribute），渲染期读 `attribute.array` 得 undefined → `byteLength` 抛错打断 `Game.loop` 的 rAF 链且无 uncaught 日志
  → 必须 `geo.setIndex(new THREE.BufferAttribute(g.index, 1))` 显式包装，solid/water/light 三组都要。（rendering-animation）
- **放置发光方块后画面永久冻结、时间不走** → `ChunkMesh.build()` 里顶点微抬引用了未定义变量（历史上的 `yOff`）→ 含发光方块的区块一重建就 ReferenceError → `Game.update` 抛错、rAF 链断裂
  → 排查"画面冻住"先手动 `game.update(0.016)` 抓异常（浏览器 console 工具只显示 console.\*，不捕获 pageerror）。（rendering-animation）
- **MeshBasicMaterial 开 `lights: true` 也不出影子（静默失效）** → three 0.160 `materialNeedsLights()` 只认 Lambert/Toon/Phong/Standard/ShaderMaterial，Basic 不挂 shadow uniforms（无报错、无影子）
  → onBeforeCompile 手工挂 `ShadowUniforms` 三件套（共享引用）+ fragment 手工声明 `uniform bool receiveShadow`。（rendering-animation）
- **开太阳阴影后 tab 崩溃循环（Vite 反复重连表象）** → shadow pass 首帧前 `sh.map` 为 null，uShadowMap 绑空纹理在 SwiftShader 下崩溃 → `ready=false` 时 `uShadowOn=0` 短路采样的门控不能删。（rendering-animation）
- **影子边缘逐帧抖动** → uniform 每帧 copy 导致 shadow map 与矩阵错位 1 帧 + PCF 硬边缘逐像素振荡 + 斜面自阴影
  → 三件套：uniform **引用式**同步（`uShadowMatrix.value = [sh.matrix]`）+ `PCFSoftShadowMap` + `normalBias 0.15`；shadow pass 保持每帧更新（节流会造成"冻结数帧+跳格"的阶梯闪动，已否决）。（rendering-animation）
- **shader 编译错误、声明顺序错乱** → onBeforeCompile replace 链对同一锚点 `#include <common>` 执行了两次（第二次插在第一次结果之前）→ 同一锚点只拼接一次。（rendering-animation）
- **水面倒影"频繁闪动"** → 半分辨率反射 RT 没开 mipmap，掠射区逐像素高频噪点 → RT 必须 `generateMipmaps + LinearMipmapLinearFilter`（render 到 RT 后自动生成）。（rendering-animation）
- **等轴图标把火把/玻璃糊成灰方块** → 面压暗只做了 `multiply`——透明像素被填成灰色实块
  → 必须 **`multiply` + `destination-in` 两步**（`destination-in` 用原图抠回 alpha 再落笔）；另两处易漏：`ctx.setTransform` 用完**必须复位** `setTransform(1,0,0,1,0,0)`（否则污染后续绘制）、图标缓存按 `` `${name}@${size}` `` 存 **Promise**（并发首绘只建一次）+ `isStale` 守卫防闪烁。（rendering-lighting / Build 29）
- **泛光开不出来 / 整屏白化** → 泛光 RT 是线性亮度（无 sRGB）：阈值 0.8 高到只有太阳过阈；强度低于视觉差分阈（约 6/255）形同未开；天空 mesh color 是 raw 值直进 RT（正午 0.66）整片过阈洗白
  → 按实测定标（threshold 1.05 / strength 0.9 / radius 0.5），替换高亮提取掩除蓝天（属性名是 `materialHighPassFilter` 不是 `material`）；新增加法混合天体/粒子先同查一遍——泛光/体积光会放大加法 sprite（日晕白化曾真出，完整档直接隐藏 sunGlow）。（rendering-animation）
- **手持物/透明贴图黑底** → SVG 纹理的透明像素按 RGB(0,0,0) 渲染 → 材质必须 `alphaTest: 0.5`（不用 transparent：保持深度写入、双面薄片无排序伪影）。（world）
- **box-parts 怪物建模三类回退坑** → 三角形绕序回退 `(0,1,2)(0,2,3)`（法线平均成 ~0，"同色纸片"）、yaw 回退 `atan2(-nx,-nz)`（脸背对移动方向）、top/bot 复用 front cell（"脸贴头顶"）
  → 绕序 `(0,1,2)(1,3,2)` + `computeVertexNormals()`、yaw `atan2(nx,nz)`、atlas 每面独立 cell 且画布尺寸与 `MOB_ATLAS` 同步；细节见 [Entity-AI](Entity-AI)。（gameplay）
- **远处天空变纯黑** → 天空球半径 500 固定在原点，玩家离原点超过 far−500 后球面被远裁剪面裁掉露出 clearColor → `Sky.update()` 每帧 `skyMesh.position.set(playerPos)` + 构造时 `frustumCulled = false`。（gameplay）
- **下界整体全黑** → 无天光维度的光源播种被包进天光分支一起跳过 → 方块光源 LUT 必须**独立扫描播种**；确定性测试不跑 LightEngine，这类 bug 只有浏览器冒烟（断言 `getBlockLightAt(光源格)==15`）能抓。（world）
- **水面"区块边界"两段色差/方形硬截断** → ① 两片分离水体 α 叠加过深（opacity 已降 0.48）；② 雾距大于加载边界（旧 fog far 160 > 6 区块加载圈 96 格）在雾起效前截断
  → 雾参数 `near=dist×0.5、far=dist×0.95` 必须经 `applyFogRange` 同源调用（applySettings 与出水恢复两处都要走它，写死数值改渲染距离即复发）。（world）
- **cross 类方块之后整区块索引错位** → `addCross()` 画 2 面共 8 顶点且内部推进两次索引，调用处只 `idx+=4` → 新增特殊 renderType 一律"方法返回推进后索引、调用处接收返回值"。（world）
- **全景烘焙四张水平面字节级相同（yaw 失效）** → 避水取景的水平面朝向把方向向量整体替换成 `[cos,0,sin]`——yaw=0 时四个水平面基准方向相同，替换后四张图完全一样
  → 必须按**各自基准 dir** 绕 y 轴旋转（`dir[0]*cs + dir[2]*sn`）；同类坑：机位过高（脚下 ±10 max）会把远处山体算进取景，山顶机位只见雾中远景（收窄到 ±3）。（panorama-bake / Build 25）
- **CW-1 水面在区块交界断成两截** → 三层叠加：未加载邻居当空气多画边界面 / 邻居就绪后无光照价差永不重建 / worker 在途重建请求被吞
  → 三层分别修（边界面守卫 + 强制重建入队 + 在途请求不吞重建）；验证必须覆盖初载与远距传送两条路径。（rendering-lighting / Build 24）
- **切渲染档位全场景重建 / 或反过来该重建的不重建** → gfx 后处理与着色器特效挂共享 uniform，切档只写 uniform、**零重建**（勿回退成 markAllDirty）
  → 但**平滑光照**（RenderQuality）切换例外，必须 `world.markAllDirty()`——两个场景勿混。（rendering-animation / ui）
- **手持物像素挤出上下颠倒 / 白画被遮挡面** → `extrudeSpriteGeometry` 的行号翻转 `Y=(y)=>0.5-y/h` 方向写反会把物品上下颠倒；给每个像素无脑生成全部侧面会多画内部面 → 行号翻转勿反；alpha≥128 才算实体像素、**只输出暴露面**（前后恒暴露，±x/±y 相邻透明才生成侧面）；勿回退 PlaneGeometry 薄片。（rendering-animation / ui）
- **rgba 半透明像素在 cross 方块上画成色块** → solid 材质是 `alphaTest + transparent:false`，rgba 半透明像素按不透明 RGB 填色（气流 `wind_current` 曾真错） → cross 渲染一律**二值 alpha**（全画 / 全透，火把同款）；rgba 半透明只给 transparent 材质（水面）。（ui）
- **大平原草方块顶面出现长条涂抹（材质被拉伸）** → 贪心合并的 `FACE_UV_AXIS` 把纹理 u/v 写反：顶点 UV 顺序决定「角0→角1 = v 方向、角0→角2 = u 方向」，写反使合并面 `repU/repV` 互换；贪心先沿一轴铺满，平坦地表极易产出 16×1 长条区，贴图被压成细条并拉长。方形合并区（w=d）前后逐像素相同，所以方形平板自检抓不到。→ 修正为 `u: 角0→角2` / `v: 角0→角1`；回归用**独立 oracle**（从输出 `position` 反推物理跨度），勿复用出错推导。（Build 40）
- **贪心合并后画面乱纹理/顶点属性整体错位** → `aUvTile` 是 vec4，**solid 几何每个顶点都必须写满**；漏写会让属性长度与顶点数错位。未合并面填 `(u0,v0,1,1)`。片元平铺用 `fract` 且 `rep` 乘 0.999999 防远边采到对侧纹素；图集是 `NearestFilter`、不开 mipmap，**勿改成线性过滤或 mip**。（Build 39/40）
- **游戏里改 `RenderQuality` 开关毫无效果** → Worker 是独立模块实例，quality 未随派发下发时它恒用默认值 → **新增 RenderQuality 开关必须同步 `_dispatchMeshBuild` 的 quality 下发链**，否则主线程与 Worker 各渲一套。（Build 40）
- **F3 面板的 draw calls / 三角面小得离谱** → `THREE.WebGLRenderer.info` 默认 `autoReset=true`，每次 `render()` 前清零；一帧多 pass 时读到的是最后一遍 → `autoReset=false` + 帧首 `resetStats()` + 帧末读 `stats`，才是整帧累计。（Build 49）
- **线上按用户名取皮肤必定失败** → 跨域图未启 CORS 载入 → 画布污染 → `toDataURL` 抛 `SecurityError` 被 try/catch 吞掉；静态托管还在请求必然被混合内容拦截的 `http://<站点>:3001` → 镜像图必须 `crossOrigin='anonymous'`；候选链按「联机代理 → 本机 3001（仅本地/http）→ minotar → mc-heads」收敛。（Build 41）
- **皮肤后脑/头顶/底面朝向不对** → `FACE_MAP` 的 back 多翻 u、top 少翻 v、bottom 多翻 v（正面与两侧本来就对，默认皮肤这些区域多为纯色所以长期没被发现）→ 以参考渲染器 `setUVs` 为 oracle 逐点比对 144 个角点，唯一零差异方案 = `top[U,V] / bottom[U] / back[无]`；改表必跑 `build41-skin-uv`。（Build 41）
- **旧版 64×32 皮肤左臂左腿整条纯黑** → 旧转换只把下半身下移 16px，左肢 base/overlay 仍透明而材质 `transparent:false` → 按 1.8 语义补位：左肢 base 取右肢几何镜像、overlay 直拷、**head 的 hat 区保持原样**；镜像算子必须排在 overlay 直拷之前。（Build 41）
- **第一人称手臂「像用肩膀交互」** → 手臂盒长轴是 Z 却按长轴 Y 的皮肤绘制、六面同贴正面 → 长轴改回 Y + 六面走同一套 `FACE_MAP` + 整块绕 X 转，手落远端、臂正面朝上；顺带把手臂抬进视野（此前 95% 在视锥外）。（Build 41）
- **袖子/第二层皮肤在近裁面附近出现黑边或空洞** → overlay 材质 `alphaTest` 为 0 时完全透明像素仍写深度 → `alphaTest` 必须 >0（0.01）；袖壳作为 `armMesh` 子节点随手臂动，别另算变换。（Build 46）


## 3. Vite 开发与验证探针

- **eval 动态 import 探针数据全对不上（单例字段/计数错）** → 页面开着时编辑过模块后，Vite 给 importer 的 import 规格永久加 `?t=<时间戳>`（dev server 生命周期内不消失），裸 URL `import('/src/xxx.js')` 拿到的是另一个模块实例
  → 先 `fetch('/src/main.js')` 提取页面实际 import 的 URL（含 `?t=`）再 import 同一 URL；生产 build 单 bundle 无此问题。（ui / rendering-animation）
- **WebGL 画面截图冻结在旧帧** → 无头截图对持续渲染的画布可能不更新合成器表面
  → 画面验证用 `gl.readPixels` 帧缓冲导出（render → readPixels → toDataURL），DOM 截图不受影响；视觉断言用开/关两帧 readPixels 数值差分（>6/255 像素占比），肉眼比对 JPEG 太粗。（ui / rendering-animation）
- **改了 sky.time / 切了档位后断言"效果为零"** → eval 与 RAF 渲染循环竞速，读到的是上一帧状态 → 断言前 sleep ≥1s 等下一帧喂 uniform/UI 刷新（曾三次误判"效果为零"）；UI 面板 show/toggle 后同理等 ≥0.3s。（rendering-animation / ui）
- **无头环境墙钟与帧率全部失真** → 软渲染下 RAF 变速（约 2.3× 慢），FPS 绝对值无意义（开/关 A/B 相对值仍可信）；页面 RAF 可能停转（截图冻结帧）
  → 时序类断言手动 `g.running=false` + `g.update(1/60)` 步进数帧；复用会话记得恢复 `running=true + requestAnimationFrame(g.loop)`。（gameplay / rendering-animation）
- **依赖精确瞄准/指针锁的交互验证不可靠** → mouse move 是绝对坐标制、指针锁瞄准本就漂移
  → 补齐前置状态后直调目标方法走真实代码路径；右键交互用 `controls.mouseRight = true` + 逐帧 update 步进（真实处理器路径）；滑翔读 `p.pitch` 字段不经相机。（gameplay / world）
- **冒烟"卡住"先查 paused 与共享字段残留** → 直调 UI 的 show()/hide() 会把 `paused` 留成 true，掉落 age 等全停；直调 respawn() 不隐藏死亡屏属测试痕迹
  → 防怪物干扰可置 `spawnEnabled=false` + `detectionRange=0` + `burningInDay=false`；旁观瞬移后要重置相机平滑字段。（multiplayer / mobs-entities）
- **换维窗口误判"未触发"** → 联机换维重建世界窗口 10-20s → 轮询断言给足时间再下结论。（world）
- **裸 import 探针验 i18n"切了没生效"** → 页面模块链被 HMR 编辑过（如 Game.js）后，`import('/src/i18n/index.js')` 是新实例，对它 setLocale 再用页面实例的 tName 读到切换前的语言值（假象；Build 9 再次命中） → 验语言切换走 UI 真实路径（语言行 / 语言列表点击 + 断言主菜单按钮文本）；改持久化语言后必须 reload 页面（菜单监听在页面实例上）。（ui）
- **方法删除后调用点残留（node --check 查不出）** → 回退 / 重构删了方法，某处 show() 残留调用（实例：`_syncRecipeTab`）→ 运行时 TypeError → **删方法后必须 grep 方法名全仓**，回退干净 = 整文件还原而非选择性摘除。（ui）
- **`Game.start` 是 async，eval 同步调完就测 = 假阴性** → 图集与 buildMaterials await 未完成，`mobGeometries` 为空致 spawnMob 早退（spawned=0 假象，hit/cleared 不受影响） → await start 完成后再测。（gameplay）

## 4. UI 子系统与生命周期

- **同一帧内暂停菜单既打开又关闭** → PauseMenu 自带 ESC 监听器，与 Game 的 ESC 切换在同一事件里各响应一次 → 菜单键盘统一由 Game 分发、组件不再自带 ESC 监听；需要抢先的面板（如 VideoSettings）用 document capture 拦截 + stopPropagation。（ui）
- **render() 重建 innerHTML 后按钮失灵** → per-render 重新绑定事件随重建失效 → 面板按钮一律**事件委托挂构造期**（重建后仍有效）。（ui）
- **换房/重建后一次按键开多个输入框** → ChatBox 的全局 document 键盘监听在反复 `start()` 中堆积 → 全局监听器保存引用并在 dispose 时 removeEventListener。（multiplayer）
- **跨存档共享实例残留（诡异"上一局"状态）** → HUD/InventoryScreen/Game 字段跨存档共享
  → armorRow 要在 hideAll/创造/旁观分支都隐藏；tooltip 必须随 `returnCursorItem()`/hide 一起隐藏；`bedSpawn` / `eyeFlight` mesh 等共享字段 `start()` 必须重置或清理（mesh 要 scene remove + dispose）；新建型 worker/UI 子系统在 `_disposeWorld()` dispose/remove。（gameplay / ui）
- **连续换维"切过去又弹回旧维度"** → `start()` 不可重入，连续换维并发执行互相覆盖共享子系统（竞态曾真出）
  → 单机 switchDimension 与联机 applyDimensionWorld 全部进 `_dimSwitchJob` promise 串行链；同维重复 dimension_world 走账本覆盖 + markAllDirty，不重建世界。（world）
- **换维后联机标志/群系档位丢失、传送门落点悬空嵌墙** → 合成换维 loadData 时漏传字段
  → `networkMode`（start 第 6 参）与 `biomeScale` 必须透传；漏 biomeScale 时落点按 small 群系计算，与实际世界（large/huge）地形不符。（world）
- **新容器界面打开后 JEI 伴随面板不跟随** → RecipeViewer 的 `containerVisible` 检测与 `_visiblePanel()` 是两处同源判断
  → 新增容器类 UI 两处都要加；也不要给 RecipeViewer 接管 controls/ESC（它随容器界面显隐，容器界面自身已处理指针与按键）。（ui）
- **命令面板打开瞬间弹出暂停菜单** → 指针锁 unlock 路径的 `_setupPauseOnUnlock` 不知道面板可见 → 该防护点要加 `commandPanel.visible` 判断；C 键本身有三重门（cheatsEnabled / running / deathScreen.visible）。（ui）
- **背包界面开关几次后监听器成堆/内存只涨不降** → `InventoryScreen` 曾无 `dispose()`：3 个 document 监听器 + tooltip/cursorEl/el 全部悬挂 → 新建型 UI 一律补 `dispose()` 并在 `_disposeWorld()` 单点收口；`World.unloadChunk` 要同时释放 lightMesh geometry（曾漏，区块反复加载即泄漏）；`returnToMenu` 后共享 scene 残留投射物与光柱同理收口。（Build 31 批次二，`tests/leak-guards.mjs` 钉住）
- **退出/换维后旧世界图集残留（异步启动完成又挂回）** → 世界图集与网格材质必须在退出、换维及**异步启动取消**时释放；`start` 中途失败也要回收 worker 与 mob manager；异步图集加载完成时世界已销毁则不得再挂回（重复清理幂等：builder 材质与世界图集只释放一次，水纹理缓存可复用）。（Build 33，`game-behavior` B32-8 断言钉住）
- **游记界面一打开就报 null（`game.journal` 未定义）** → 新建型子系统的创建顺序写错：JournalScreen 的 `render()` 直接读 `game.journal` → **先建 Journal → 再 `reset(loadData.journal)` → 最后建 JournalScreen**，反序必炸。（Build 34-A）
- **`N` / `G` / `B` 面板打开时还能挖方块/攻击/蓄力弓** → 新界面漏进 `_anyInputBlockingUI()` 清单 → 三个界面的 `visible` 都要并入该清单（与背包/箱子同款门控），否则指针锁下的世界输入会穿透面板。（Build 34–35）
- **蓝图幽灵预览关闭后场景残留/材质被二次释放** → 预览的共享 `geometry`/`material` 是模块级单例，关闭时**不得**释放；每次重建的轮廓 `LineSegments` 的 geometry/material 与 `InstancedMesh.instanceMatrix` 缓冲必须显式释放（`InstancedMesh.dispose()`）；轮廓材质别在建时就 `dispose`，否则关闭时二次释放同一材质。（Build 35-E，`leak-guards` 同款纪律）
- **`PHENOMENES` 写成 `PHENOMENA`（拼错导入名）只在浏览器启动时才暴露** → `node --check` 只查语法不查标识符，纯模块套件也覆盖不到要真 DOM 的 `JournalScreen` → 新增浏览器侧代码必须跑 `tests/game-behavior.mjs`（boot 断言会在 `start()` 的 try/catch 里把它暴露成 `running=false`）或真实浏览器手测；只跑本批新套件不够。（Build 37-G）
- **按住 Tab 切窗口后玩家列表卡在显示态** → 松开 `Tab` 的 `keyup` 永远收不到 → 面板自己监听 `window blur` 收起；同理按住 Tab 期间可能又用 E 开背包，`hide()` 只在"没有其它阻断界面"时才恢复输入。（Build 38）
- **单机按 Tab 焦点跑出画布** → 原计划"仅联机时 preventDefault"是错的，单机同样要吞键（此时 `_showPlayerList` 返回 false、面板不出现）。（Build 38）
- **装了盔甲后槽位还透出四件套轮廓** → 纹样在搭网格时无条件 `background: #8b8b8b url(...)`，物品图标 canvas 透明处就透出来 → 纹样只存 `el.dataset.armorIcon`，由 `bindSlots` 按 `!!inventory.armor[idx]` 决定挂不挂；且只写 `backgroundImage`，**不写 `background` 简写**（简写会冲掉底色与边框）。（Build 45）
- **灵魂出窍时人物朝向被鼠标带偏** → 图省事"临时改 `player.yaw` 再还原"，中途任何一帧都会污染人物朝向 → 相机位姿与玩家位姿分离：`SoulView` 自持 `position/yaw/pitch`，`Player.updateCamera(world, view)` 有 view 时直接写相机并 return，鼠标位移改到 `Controls.lookTarget`。（Build 41）
- **归体那一帧人往下掉** → 区块卸载锚点切到相机后，会把**身体所在区块**一起卸掉，`getBlock` 读到空气 → 卸载循环里常驻身体区块（`if (chunk.cx === bodyCx && chunk.cz === bodyCz) continue;`）。（Build 41）
- **点命令面板的「灵魂出窍」后相机卡在半空不可操作** → 面板 `show()` 会 `paused=true` + `controls.enabled=false` → 必须先 `hide()` 再 `toggleSoul()`。（Build 41）
- **点槽位的「导出」顺便把存档开了** → 槽位点击守卫只排除了 `.del-btn` → 改成 `e.target.closest('button')`；导出用 `URL.createObjectURL` 后必须 `revokeObjectURL`（`leak-guards` 盯这条）。（Build 43）
- **F3 屏挡住了准星/鼠标/背景** → 调试屏是纯文字 + 描边阴影，**不得出现 `background` / `border`**（源码绊线直接拦）；标签恒英文不进 i18n；与信息栏同角落，打开时信息栏让位、关掉恢复。（Build 49）


### i18n 批次（Build 5–7）

- **游戏启动即炸（创建/进入存档报错）** → 局部变量 `t`（如 sky.time）遮蔽 i18n 翻译函数 `t()`，翻译调用命中数字 → 含局部 `t` 的作用域要用翻译就重命名局部变量（实例：InfoBar 改名 `timeVal`），接线前全量排查同类遮蔽。（ui）
- **游戏中切语言后静态文本残留旧语言** → CommandPanel / RecipeViewer / VideoSettings 是构造期一次性 DOM 且未注册 `onLocaleChange` → 常驻 UI 必须注册监听或提供重绘：整体重建（`_rebuild`）与骨架 `_applyLang` 刷新两条路都行；dispose 时解绑监听。（ui）
- **_mkBtn 双重翻译** → 约定 label 传简体中文原文、内部统一 `t(label)` → 调用点不要再包一层 t（当前无害但语义错，勿扩散）。（ui）
- **命令面板怪物名始终简体** → mobEntries 走界面翻译 `t()` 查语言包（无怪物名键，缺项回落原文） → 名字类翻译一律走 `tName(注册名, fallback)` 查 names.js 11 语字典——`t`（界面文本）与 `tName`（名称）是两条路由，勿混。（ui）
- **新增语言漏改一处** → LOCALES+PACKS（i18n/index.js）/ LANG_IDX（i18n/name.js）/ names.js 扩列 / locales 新文件**四处同步**；Settings.language 白名单走 `LOCALES.some` 自动放行无需改。（ui）

## 5. 联机协议与同步

- **重连后"联机数据对不上"（账本/村民漂移）** → 重连重入房发了空 payload `JOIN_ROOM {}`，服务端落到 default 房（房间静默漂移）→ 重连必须带 `JOIN_ROOM { room: this.room }`；排查先核对两端 `net.room` 是否一致。（world）
- **异步加载窗口内的本地方块改动静默丢失（账本不收敛）** → `net.bindWorld(world)` 绑定过晚 → 必须在 `new World` 之后立即绑定（start 的异步加载窗口内放方块也要上报）。（world）
- **NaN 消息被校验放行成 0** → `JSON.stringify(NaN)` 序列化为 null，`Number(null)=0` 能混过 `.map(Number).every(Number.isFinite)` 转换式校验（NaN 弹丸被静默放行为 x=0）
  → 脏包校验**先 typeof 再 isFinite**（`typeof v === 'number' && Number.isFinite(v)`）；玩家档案等数字字段同款：全部 typeof 强校验 + 任一非法整体拒绝（防半套档案污染）。（multiplayer）
- **箭矢同步语义搞反** → 箭矢是**事件式**同步（只广播初速，各端本地确定性积分）+ **伤害射端权威**（远端箭 `remote:true, dmg:0` 只 despawn 不结算）
  → 别改成状态同步或远端结算；"远端箭命中本地模拟的怪会即时消失"是设计行为，冒烟"没收到箭"先排除弹道撞怪再怀疑链路。（multiplayer）
- **两人同时拾取复制物品** → 账本已不存在的 `drop_taken` 若不回复 deny 会被利用 → 该分支不能删：deny + 客户端回滚（取拾取留档 + `Inventory.removeItems` 回滚）。（multiplayer）
- **潜影盒内容在同步中丢失/串盒** → 携带 data 的物品两处都要改：校验任一槽嵌套 data 整体拒绝降级（all-or-nothing，勿逐槽丢弃）；`Inventory.add` 堆叠条件必须加 `!s.data && !data`（漏了会串内容、带 data 物品不该堆叠）。（multiplayer）
- **换维/存档后末影龙复活** → 龙败链只挂在本地死亡链入口 → 幂等标记要挂满三个入口（本地死亡、`applyRemoteMobAttack` 致死、`applyRemoteMobDeath`）
  → `dragonDefeated` 标记持久化三处同改（SaveSystem.save / `_composeSwitchLoadData` / start 恢复），漏一处=换维或存档后龙复活。（gameplay）
- **改消息处理分支把重连逻辑"切断"** → switch case 中间误插 break，后面的 restart/重连逻辑变成不可达代码（WORLD_INFO case 曾真出）→ 在既有 case 顶部统一处理新字段，勿在中间插 break。（multiplayer）
- **房间设置开关语义漂移** → pvp/mobs 只认 boolean（缺省/非布尔=开，与"未配置即全开"一致）
  → 服务器权威过滤（`Room.onAttack`/`onMobSpawn`）+ 客户端 `sendMobSpawn` 发送口短路闸门（单一漏斗，本端与各端一致零漂移）→ 别在多个游戏分支各自判断。（multiplayer）
- **联机客户端跑了 host 专属模拟** → 生长、怪物生成、村庄补员等 host 权威逻辑要在客户端短路（`spawnEnabled` / `networkMode && !isHost` 门控），host 的 setBlock/广播自动带回各端 → 客户端只消费广播，不写生长/生成逻辑。（gameplay / world）
- **流体模拟客户端也跑 → 各端分叉** → 流体与生长同款 host 权威：客户端 **muted 不积累模拟队列**，靠 host 的 `block_set_batch` 广播收敛（250ms 窗口覆盖式合并）；限速**按消息计不按格数**——给批量通道按格限速会误杀正常流动。（Build 26）
- **白名单/Op 名单位置放错** → `roomWhitelist`/`roomOps`/`roomSettings` 存 config.json 而**不进房间快照**（管理面板实时改 + 与房间存档生命周期解耦）
  → 入房拦截用 trimmed 房间名查名单；拒绝必须给系统聊天提示（勿静默忽略）。（multiplayer）
- **被挖方块"复活"（区块重载/晚加入/重启恢复后又在）** → 空气（`id=0`）修改曾被当「无账本项」从服务端账本**删除**——确定性地形上的空气是显式修改，不是没改过 → 0 值必须照常写账本、随回放与落盘同步；远端落地也要写入**本地** `modifiedBlocks`（`applyRemoteBlock` 不再传跳过标志），否则本端区块卸载重载后远端修改丢失；`_applyingRemote` 防回环标志用 try/finally 兜底（回调抛错会卡死在"应用远端"态）。（Build 33）
- **重连后联机状态错乱（维度不对/过期回放污染新世界）** → 重连不能"连上就收发" → 先应用目标维度权威快照 → 发 `world_ready{recoveryId,dim}` → 等 `world_resumed` 确认才开放收发；恢复途中换房/换维/再断线/世界重建要**取消旧恢复序列**（recoveryId 对不上的迟到回执丢弃）；恢复期间仅白名单消息（hello/join_room/world_ready/ping/pong/switch_room/leave_room/chat）放行。（Build 33）
- **潜影盒掉落在联机路径丢内容** → 广播/重放/归属锁拒绝补发三条路径都要带完整 27 槽 `data`（补发曾只给裸条目）→ 改任何 drop 路径先核对 `data` 透传；归属锁 deny 补发是最容易漏的一条。（Build 33）
- **房间账本"整张表丢失"（赛道/航路/蓝图进来是空的）** → 全量消息紧跟 `WORLD_INFO` 到达，此时 `Game.start` 可能仍在重建世界，直接写入会被 `_disposeWorld` 清掉 → 一律先缓存 `NetworkManager._pendingXxx`，在 `onWorldStarted()` 统一冲掉（`RACES` 还要在 `Game.start` 末尾再冲一次，只挂一处会在"消息晚于世界就绪"的时序里丢整张表）；换房/断线/重连必须清空本地共享账本缓存。（Build 34–35）
- **航路修复"点了没扣材料但也没生效"/材料白扣** → 材料扣减时机错：联机提交是"客户端发 → 服务器校验 → 广播含本人" → **必须在收到本人回执（`byId === selfId`）后才扣材料**；被拒（`waymark_deny`：别人抢先/阶段不对/非天域/限速）时不能扣。同理航标芯方块**只由提交方放置**，远端回执不得再 `setBlock`（否则各端重复写、广播放大）。（Build 34-B）
- **漏斗在客户端也自己搬 → 与服务器结果互相覆盖** → 联机时 `Placement.updateHopperFlow` **首行早退**，客户端只播显示、绝不本地转移；服务器每 200ms 用同一纯函数推进并以 `container_set {by:0}` 广播。（Build 36-F-1）
- **玩家用旧箱子视图覆盖刚被漏斗搬走的物品** → `Room.onContainerSet` 必须用 `_isFlowManaged` 分界：该格是漏斗，或该容器最近 1 秒内被搬运写过（`_flowHot` 热窗口）→ 拒绝客户端改写并回 `container_deny` 权威内容，客户端据此回滚。**改这条判定前先想清楚这个竞态**。（Build 36-F-1）
- **两人同时开同一个熔炉各产一份** → 熔炉进度曾由"谁开着谁算" → 联机时 `Placement.updateFurnaces` 首行早退，**进度与产出全部归服务器**（`flowSweep` 里的 `tickFurnaces`，dt 钳到 1s 防进程挂起后大步长追赶）；C2S 的 `furnace_set` 只接受三个内容槽，进度字段一律以服务器为准。（Build 36-F-2）
- **"这是不是我保存的赛道/蓝图"永远对不上** → 服务器 `player.id` 是数字、账本里的 `byId` 是字符串 → 所有比较统一 `String(a) === String(b)`；用 `byId` 查远端玩家时两种键都要试（先字符串再 `Number`，非有限值不查），否则界面恒显示兜底名。注意共享蓝图/赛道记的是**连接期 id**，重连后原创建者可能失权（首版无登录体系）。（Build 34-C / 35-E）
- **遗迹解开了但联机没记账/没发奖** → 解开瞬间若正好处于世界重建（`net._ready === false`），`sendRuinState`/`sendRuinClaim` 返回 false 且**不重试**；解封的方块改动也可能丢 → 重连后重复上报是幂等的（不会重复发奖），走近机关房再判定一次即可；**不要为此新增协议或补发逻辑**。（Build 35-D）
- **重连后延迟再也不上报** → 重连 = 服务器侧全新玩家对象，客户端 `_roster`/`_sentRtt` 未清 → `_connectSocket` 与 `WELCOME` 都要清空名单并把 `_sentRtt` 归 null。（Build 38）
- **面板折线有点但房间不在列表 / 或反过来** → 采样回收与 `/api/stats` 过滤必须共用同一个 `roomIsActive` 判据。（Build 38）
- **一次爆炸瞬间打满方块限速、大片改动被服务器丢包** → 爆炸要清上百格，逐条 `block_set` 必被丢 → `TntSystem` 期间置 `world._batchBlockWrites = true`（`finally` 复位），由既有 `block_set_batch`（250ms）合批送出。（Build 48）
- **一次爆炸里有新点燃的 TNT 当场自爆** → 连锁点燃会在爆炸过程中新增引信，不先快照本轮要推进的键，新引信会在同一帧吃掉整帧 dt → **推进前快照键集合**。（Build 48）
- **玩家被炸却"推不动"** → 地面移动每帧用输入覆写 `velocity.x/z`，直接加 velocity 会被下一帧清掉 → 走独立通道 `Player.knockback`，在 `physics.collide` 前叠加并按 `0.02^dt` 衰减。（Build 48）
- **队长退队后解散通知发不出去** → `removePlayer` 里必须在 `players.delete` **之前** `leaveTeam`，否则解散时找不到成员；`TEAM_LIMIT` 判断要在 `members.add` 之前。（Build 38）


## 6. 服务器与测试

- **测试全部 404** → 测试的 `api()` 帮助函数基座已含 `/api`，路径又传了 `/api/status` → 变成 `/api/api/...` → 路径只传 `/status`。（multiplayer）
- **测试报 "URL is not a constructor"（batch 假 401）** → 测试文件里 `const URL = 'ws://...'` 遮蔽了全局 URL 类，校验器 `new URL(...)` 抛错被 catch 吞成"无鉴权"
  → 文件内别用 `URL` 当常量名；读文件路径用 `fileURLToPath(import.meta.url)` + path.join。（multiplayer）
- **重复跑批结果诡异（鉴权突然开启/房间残留/限速收紧未还原）** → 回归测试对同一台 live 服务器**非幂等**：前序套件遗留 `server/world/*.json`、config 里的 adminToken/adminAccounts/rateLimits
  → 跑批前清空 `server/world/` 与 `server/config.json`（`run-all-tests.sh` 已自动处理）；断言鉴权的用例必须带 Bearer 头（从 config.json 读未过期账号），否则 401 假阴性；收尾必须 POST /config 还原默认。（multiplayer）
- **管理面板改限速不生效** → RateLimiter 构造期缓存了容量 → getLimit 闭包必须**每次 allow() 现取** `config.rateLimits`（tokens 超新容量自动收敛），勿缓存容量值。（multiplayer）
- **下载中文房间名备份报 invalid character** → Content-Disposition 头只放 ASCII → 房间名先过 `[^\w-] → _` 清洗再进 header（`roomFileName` 中文保留只用于磁盘文件名）。（multiplayer）
- **心跳/普通消息被限速误杀，或丢包日志刷爆** → `tierOf` 现认八个连接级档（chat/block/state/join/skin/profile/ruin/misc，Build 32 扩六档、Build 35 增 `ruin`、Build 65 增 `misc` 兜底）；**显式豁免**只剩 HELLO/WORLD_READY/PING/PONG/LEAVE_ROOM，其余未归类落 `misc`（300/min），心跳绝不丢
  → 新增高频消息先确认豁免语义（豁免靠「不在档位表」，勿把高频消息加进档位表）；超限丢包日志走 10s sweep + WeakMap 增量快照聚合，勿逐包写（200 条环形缓冲瞬间刷爆）。（multiplayer）
- **测试/冒烟硬编码方块 id** → 方块 id 数字会随注册顺序变化 → 一律 `BlockRegistry.getByName(name).id`（曾因硬编码 54/80 误判"门未生成"）。（world）
- **快照与落盘内容对不上 / 容器幻影物品** → `roomSnapshot` 与 `saveRoom` 分叉了两套序列化；容器数量校验钳位不当
  → 快照结构与落盘**逐字段一致**勿分叉；`sanitizeStack` 将 count<1 清为 null 空槽（曾钳到 1 出幻影物品，勿改回 `Math.max(1,...)`）。（multiplayer / worldgen-structures）
- **备份拿到旧档** → 备份 API 在内存有世界时用 `roomSnapshot` 直出（比磁盘新），不在内存时才回读磁盘；自动备份 sweep 只处理内存中已建世界的房间（磁盘存档本身是备份源）。（multiplayer）
- **复潮/终局状态被客户端"修回去"** → `aetherDusk`/`finale` 是房间权威**只进不退**（献证锁首献者坐标、听潮 startTs 经服务器时钟重排），随快照落盘 → 客户端只消费 `AETHER_STATE`/`FINALE_STATE` 与 WORLD_INFO 快照，勿加本地回退；联机 `WORLD_INFO` 先于 start() 到达（先写 game 字段），start 里 loadData 无字段时保留现值、单机才只信存档字段（Build 20 泄漏修复的分野）。（multiplayer / dimensions-portals）
- **一个畸形请求带走整个服务器** → URL 解析曾在 try 外：畸形 Host 一抛就是 unhandledRejection → 进程终止 → URL 解析入 try（回 400）、handler 顶层兜底回 500、进程级 `uncaughtException`/`unhandledRejection` 只记日志不终止；同理畸形世界快照逐项校验 + 坏档归档 `corrupt/`（勿让畸形档流进 restore 抛 TypeError）；落盘 tmp+rename 原子替换（截断档 = 静默丢档）。（Build 31 批次一 S1–S3）
- **同名房间重建后"复活"旧玩家档案/旧备份** → 删房只删了世界存档 → 删房必须连带删玩家档案文件、该房全部备份与自动备份节流时间戳（内存残留）。（Build 32 轮 5 S10）
- **CREATE/JOIN 后同一玩家在两个房间同时登记（幽灵成员）/ 重复建房被夺 host** → 登记前先 `leaveCurrentRoom`（与 switchRoom 同语义）；房间名统一 trim + 截断 40 字符（内存 key 与落盘文件名同口径）。（Build 31 批次一 S4/S5）
- **版本号 bump 漏改测试钉值/全仓 sed 扫改** → 版本钉值只能写在 `tests/version-pin.mjs`（含「tests/ 无第二处 BUILD 钉值」元断言），其他套件一律 `import { BUILD }`；同理 CI 步骤名/开发者文档不写会漂移的计数。（Build 31 批次三）
- **复制粘贴第二份测试 runner（断言样板漂移）** → tests/ 与 server/ 各自只有一份框架（`tests/harness.mjs` / `server/tests/test-lib.mjs`），`framework-guard` 元断言把守：无第二处本地 runner、无复制粘贴失败样板、每个套件都 import 本侧框架、套件数量下限防目录被清空的假绿。（Build 32 轮 7）
- **新增房间账本后整批服务端套件"断言全过但进程非 0"** → `roomSnapshot` 直接 `room.journalMarkers.values()`，而既有套件（如 `test-t5`）会用**对象字面量**当假 Room 调 `store.saveRoom` → 每个账本字段都写成 `room.xxx ? [...] : []`（对不完整房间对象鲁棒）；B34-A 与 B34-B 各踩过一次。（Build 34）
- **漏斗/熔炉方块 id 与服务器镜像表不一致** → 服务器不 import 客户端注册表，`server/flow.js` 的 `HOPPER_FACING_BY_ID`（217–220）与 `server/furnace.js` 的 `FURNACE_ID_INFO`（71 / 200–206）是**注册顺序的镜像**，由套件逐 id 用 `BlockRegistry` 对拍钉住 → **在 `BlockDefs.js` 中部插方块 = 同时打破镜像表与旧存档**，只能尾部追加。（Build 36）
- **服务器凭空给结构箱子建了空容器，覆盖 loot** → 容器/熔炉只有在"该格在方块账本里且 id 属于对应家族"时才允许创建空条目 → 未开过的结构箱子不在方块账本里，因此不会被漏斗凭空覆盖战利品；客户端单机侧同理按 `getBlock` 的 def 判定。（Build 36-F-1/F-2）
- **漏斗索引写进快照后与方块账本打架** → `dimensionHoppers` 是**纯派生**数据（按方块账本维护，恢复时重建、重置世界时清空），**不进 `roomSnapshot`**；熔炉账本则要落盘，并在恢复后按方块账本剪一遍防幽灵槽位。（Build 36-F-1/F-2）
- **改漏斗搬运开关后只剩代码兜底（面板不生效/重启丢值）** → `flowEnabled`/`flowIntervalMs` 必须**五处同改**：`config.js` 的 `DEFAULTS` + `RANGES` + `loadConfig` 数值键白名单 + `applyConfig`（布尔专用分支）+ `admin.html` 表单回显与提交；漏任何一处都只剩代码兜底，`flowIntervalMs` 合法区间 [200, 5000]。（Build 36-F-1）
- **面板上刚进房的人显示 0 在线** → 把在线人数存进了 1 秒一次的采样 → 人数是即时量，路由里现读 `rooms.get(name).players.size`。（Build 38）
- **服务端套件断言"复用早期客户端"必然出错** → 初版把 rtt 断言挂在第 58 行就 `ws.close()` 的客户端上 → 这类断言要用新连的客户端收实时包、再让更晚加入的客户端收回放包。（Build 38）
- **统计数值与真实流量对不上** → 出向挂在 `index.mjs` 的 `send()` 会漏掉所有房间广播（那只管握手/面板）→ 必须挂 `Room.sendTo` 这个唯一漏斗；入向在 `JSON.parse` 之前按 `raw.length` 记，畸形包也算流量。（Build 38）


## 7. 世界生成参数

- **长距离探索后村民/结构逻辑失灵** → `recordsNear` 只读 LRU 缓存（maxCache=128），长距离探索会把记录驱逐
  → 周期性运行时逻辑（村民生成等）必须用 `recordsAround`（3×3 cell 按需重求解）；结构箱子注册表 `sm.chests` 只增不减、幂等，不受 LRU 影响——两者机制不同勿混用。（world）
- **照搬原版直觉调结构选址门控 → 密度全崩** → 本作河流/地形碎片化与原版不同，门控以实测漏斗统计为准
  → 村庄海拔窗 65-92 + 坡度 ≤8 + `attempts: 6` + `probeR: [10,18]`（大探针环系统性排除沙漠小斑块）；末地城平坦全距门勿收紧回 6（特定 seed 会 0 接受）；下界要塞选址要 ±8 聚类取最大簇（单一中位数+全距门控曾 0% 接受）；改动前先跑 node 漏斗统计。（world）
- **坡地村民卡进实心方块掉虚空** → 直接用 groundY+1 落点 → 村民出生点必须 `spawnAt`（清柱 + 按 `baseAt` 实际地形垫台）。（world）
- **下界怪物/实体生成近乎不可能** → 有天花维度用"首个实心即停"扫描，被天花顶面拒绝约 93% 列
  → 实体落点必须**下探穿悬挂体**（MobManager `trySpawn` 与 `CommandPanel._spawnMob` 两处都要）；`findGroundY` 同理会命中天花把生成物嵌进岩层。（world）
- **结构在下界求解报错** → StructureManager 各入口没按维度过滤 → 全入口按 `generator.dimensionId` 过滤（下界挂结构后会在缺 `getBaseHeight` 的生成器上抛错）
  → `NetherGenerator.generateChunk` 的出生探测/选址探针必须传 `decorate=false`（结构选址内部再入 generateChunk，不关装饰会递归）。（world）
- **改一处阈值全服地形搬家** → 岩浆缘黑曜石的 hash 盐/概率、洞穴阈值、群系频率都是**确定性契约**（两端同版本才一致）
  → 改前先跑对应 determinism 测试 + 漏斗统计；`biomeScale==='small'`（freqMul 1.0）必须与旧版逐字节一致（旧存档/联机/全部确定性测试的锚点）；只缩放群系布局噪声，洞穴频率与基础地形不缩放；峡谷盖层等装饰遍取群系一律走 `getBiome` 单一来源（方向写反曾致全列不生效）。（gameplay / world）
- **传送门扫描/激活断言失败** → 四个易错点：① `detectPortalInterior` 必须用轴无关 u 偏移坐标（写成 minX/dz 混淆会使 z 轴扫描不前进）；② 末地环激活窗口原点相对点击格枚举 `[-4..0]`（漏 -4 远边点击失效曾真出）
  → ③ 建门层高语义：`baseY = findGroundY`（立地面首格空气层），**站位 baseY+1**；④ 拆框清波 `removeConnectedPortals` 要挂在全部破坏入口（新增爆炸破坏等也要挂）。（world）
- **折跃门配对错乱** → `gatewayTarget` 按"两端门角度最近"配对 → 两端 `outerAnchors()` / `gatewayPlacements` 纯函数必须一致，别在别处另造锚点表。（world）
- **睡莲沉到水下** → lily_pad 判定写成 `surfaceY+1`（水洼深 2 格时不在水面，曾真出）→ 必须判顶层水格 `chunk.get(x, SEA_LEVEL, z)===WATER`。（world）
- **node 调试坐标和游戏内对不上** → 菜单 seed 是字符串，`seed+N` 在 JS 里是字符串拼接（`'42'+9='429'`）
  → node 侧复现必须用同类型**字符串** seed 构造生成器（数字 seed 是完全不同的噪声场）；联机两端 seed 类型经协议保持一致。（world）
- **积雪针叶林一棵树都不长** → `generateStructures` 的 surfaceY 扫描没跳过 `snow_layer`——薄雪先于结构铺放，surfaceName 恒为 snow_layer，`surfaceBlock('snow_block')` 匹配失败、treeChance 形同虚设（实测多 seed spruce 恒 0）
  → surfaceY 扫描跳过雪层；注意修复后雪原列 rand 序列变化，该群系内树/装饰分布整体微移（结构锚点带独立 salt 不受影响）。（Build 24）
- **树让位结构误伤确定性** → 足迹守卫放在植被 `rand()` 判定**之前**，会把无足迹区块的植被 rand 流整体前移，与旧版逐字节不一致
  → 守卫必须在 rand 判定之后（无足迹区块 rand 流不变）；`footprintsNear(margin=3)` 依据树冠半径 ≤2 + 树干让位；纯查询不写块、区块顺序无关。（Build 25）
- **流体判定按方块名写死，流动体全部漏判** → 流动体是 `water_flow_1..7` / `lava_flow_1..3` 独立 id，`def.name === 'water'` 全部落空（在水中窒息/浮力/岩浆烧人全失效）
  → 判定一律走 BlockRegistry 白名单透传的 `fluidType` 字段（Game/EntityPhysics/MobManager/ChunkMesh/crops/PanoramaBake 十处调用点全改）；流动岩浆 light 15 随 id 自带。（Build 26）
- **存档重载后瀑布断流** → 流体是**扰动触发**扩散，区块重载后流动格无人再扰动就永远静止在半空
  → 区块加载/重载时扫描流动格**再入队**（FluidSim 计划队列收口）；同款思路：作物重载回填。（Build 26）
- **不同高流体侧面被误剔成"透墙"** → 同型流体剔除不分高度 → 顶/底面恒剔，侧面仅**同高**剔（不同高必须画台阶侧壁）；`_mergeWaterTops` 贪心合并按 (y, 高度) 分层，只按 y 合并把不同水位焊成一张平面。（Build 26）
- **把航标方块塞进 `solveTower()` → 新旧存档两种塔** → 航标不是生成物，而是三阶段修复后经 `World.setBlock` 放上去的；塔的选址/箱子/碑文在既有世界已落盘，改 `solveTower` 几何会让老存档的塔"变形"并触发 `structure-determinism` 失败 → 只追加"修复后放置"，不动 solver。（Build 34-B）
- **把"重新点亮旧航标"写成"旧荧石原本是灭的"** → 塔顶四角荧石一直就是普通照明（light 15），修复产生的是**新的**航标芯方块 + 游记"已修复"标记 + 导航 → 叙述与实现都别把旧荧石当熄灭状态。（Build 34-B）
- **下界机关房出现数比另两维高一个数量级** → `ember_circuit` 用 cell 24 / chance 0.5 时，下界腔体门控通过率远高于群系/平坦门控
  → 只动 `EMBER_CIRCUIT_DEF` 自己的常量（cell 24→32、chance 0.5→0.05，salt/attempts 不变），另两维与所有其它结构常量一字未动；调完用等面积扫描复测（实测 298→24）。（Build 35-D）

## 8. 生存交互与物理

- **cross 方块全部被准星穿透（火把拆不掉/按钮点不着/作物无法交互）** → 旧命中条件 `def.solid && !def.fluid` 排除了 cross 渲染类型
  → 改为 `!def.fluid && (def.solid || def.renderType === 'cross')`；流体仍仅空桶 `includeFluid` 时可命中，勿全局开。（gameplay）
- **摔落伤害从未生效（存量死代码）** → `moveAxis` y 轴落地把 velocity.y 清零，旧 `onGround && velocity.y < -15` 永假
  → `Physics.collide` 在 moveAxis 前**捕获冲击速度**（`impactVy` 等），Game 侧读它结算（本作摔落伤害按落地瞬时速度算，无 fallDistance 字段勿臆造）。（gameplay / world）
- **鞘翅落地后 HUD 恒亮、滑翔反复抖动** → 站立时每帧重力 vy≈-0.533 恰低于展开阈值 -0.5，每帧"折叠↔展开"振荡
  → aero 展开前置条件**必须含 `!p.onGround`**；滑翔折叠与气动分两层（折叠在移动分支之前、气动不覆写水平速度），合并会让入水后 gliding 残留 true；滑翔禁用 auto-jump 的 `!entity.gliding` 门控勿删（否则俯冲撞山被逐级抬升"漂移爬山"）。（gameplay）
- **门/活板门可以 auto-jump 踏越（坡顶"爬门穿门"）** → auto-jump 只看格子体素、不认格内 AABB，薄板门板被当成可踏上表面
  → 门/活板门面板**禁 auto-jump 踏越**；碰撞统一收缩到**格内 AABB**（关门挡人/开门可过/床 9/16 半高可走上，`blockShape.js` 换算）。（Build 27）
- **红石开门用"删除方块"实现** → 供电即 setBlock(0)，门被红石一点就凭空消失、无开合态可言
  → Build 27 废除：红石 `toggleDoor` 改**整扇状态切换**（关↔开改写方块 id 家族），判定按 `def.part`（door_lower/door_upper/trapdoor）不按名字枚举。（Build 27）
- **家族判定写 `def.name === X` → 非朝北态静默失效**（真出：朝南的箱子被远端挖掉后容器缓存不清理；非朝北头颅 T 型召唤无反应）
  → 全部改 `def.baseBlock === X`（`Game` 破坏/右键开界面、`NetworkManager.applyRemoteBlock` 的 `wasChest` 清缓存、`RedstoneSystem` 红石灯分支、凋灵召唤 `isSkull()`）；**家族基名自身也要带 `baseBlock`**，否则"朝北态"（最常见）漏出家族判定；基名另带 `facingBase` 供放置换态。（Build 28）
- **掉落工具门控被 baseBlock 短路 → 空手抱走熔炉** → `_blockDrops` 里 `if (def.baseBlock) return [...]` 排在 `minTier` 判定之前
  → 正确顺序：潜影盒特判 → **`minTier` 工具门控** → baseBlock 基础物品；中键取物同样要 `def.baseBlock || name` 映射（否则快捷栏拿到 `chest_e` 这类不存在的物品）。（Build 28）
- **耕地图标变成一块土** → 图标链默认取 `side`，而多面纠偏后耕地侧面回到泥土 → 需要显式 `icon: 'farmland'` 回指顶面；此类"最好看的面不是 side"的方块一律显式声明 icon。（Build 28）
- **掷眼方位提示全错位 / 对空右键崩溃** → 方向数组必须从'北'起顺时针（`atan2(dx, -dz)`，北=-Z），曾从'东'起全错位
  → 扔出分支必须在 hit 守卫之外（对空掷出是原版手势），`if (sel && hit)` 守卫勿回退（曾对空右键必崩）。（gameplay）
- **弓松手不发射 / 蓄力状态卡住** → 松手检测必须在 handleMouseInput **顶部**、UI 早退之前（否则 mouseup 漏检）
  → 换手持物 / 开 UI / 暂停 / 进观战**四路取消**都要接 `_cancelBowCharge`；对空蓄力依赖的守卫放宽 `!(mouseRight && bowLikeHeld)` 勿回退；蓄力中吞掉全部右键分支防中途误触。（gameplay）
- **联机时床重生不生效（或被误"修复"）** → 床重生**仅单机**且 `bedSpawn.dimension === world.dimension` 才用（联机重生位置由服务器协调）→ 勿放开成联机也用；`start()` 用 `loadData.bedSpawn || null` 重置。（gameplay）
- **耕地重载后不再生长 / 登记表被当持久数据** → `world.cropMap` 是**易失运行期登记表**：靠 `World.setBlock` 末尾钩子全路径收口 + `ensureChunk` 末尾重载扫描回填
  → 生长是每 8s 一拍 + 阶段即方块 id 随存档持久化，勿改成每帧随机刻；cropMap 存的是作物层坐标（y=作物格）不是耕地层。（gameplay）
- **沿 z 撞墙的实体瞬移到远点（怪物凭空消失/出现在远处地下后坠世界）** → `EntityPhysics.moveAxis` z 轴碰撞回退误用了 x 轴方块坐标 `bx`（一帧约 180 格）
  → 碰撞回退坐标必须取**当前轴**的方块坐标（`axis==='z' ? bz : bx`），勿回退。（world）
- **末地/天域虚空不掉血** → `Physics.collide` 末尾的旧主世界安全网 `y<-10 → y=100` 把玩家永远弹回 → hasVoid 维度必须跳过该救援（EntityPhysics 的 y<-10 → dead 是虚空杀怪语义，保留）。（world）
- **掉落断言写 cobblestone 全挂** → 本作石头掉 `stone`（cobblestone 是 stone 的合成/熔炼产物）→ 断言与表按实际掉落写；同理徒手/低级工具能挖碎但不掉落（minTier 门控），掉落被拒时挖矿经验也不给。（gameplay）
- **信标基座首层检测从 5×5 起（与原版不符）** → `_getBeaconPower` 旧实现 half=l+1，首层按 5×5 判定，整塔多耗 40 块 → Build 5 修复为 half=l（首层 3×3，1~4 层 = 3×3/5×5/7×7/9×9）；**勿改回**。（gameplay）
- **上升气流的升力加在 collide 之前 = 被同帧重力抵消** → 追加升力若在 physics.collide 前，当帧重力直接吃掉 → 升力必须 **collide 之后**追加（`vy=min(6, vy+45dt)`），Shift 下潜脱出；只作用玩家。（ui / world）
- **AI 状态字段漏 init = NaN 污染** → `colossusPhase` 未在 init 块赋值，`undefined += dt` → NaN 扩散到位置/距离，齐射静默失效（曾真出） → 新 AI 的全部状态字段必须在 init 块赋初值。（gameplay）
- **Boss 被静态清除半径抹掉** → despawn 的 80 格清除不看 boss 标记，走远的龙/凋灵/巨像直接消失 → 清除条件加 `!mob.type.boss`，Boss 只经死亡链移除。（world）
- **摔落/伤害类冒烟在创造模式恒 false** → 创造 hurt 恒 false → 冒烟前切生存（命令面板生存按钮）；且面板开着 update 暂停、物理不走。（ui）
- **水中上岸"瞬抬一格"手感假/被当 bug 修** → 旧实现是自动瞬抬上一格台阶（水下也能蹿上岸沿）→ Build 30 改类原版**上浮助推**：贴岸碰撞给 `WATER_EXIT_BOOST`（与 Space 上浮同级），沿岸壁逐帧上爬、翻沿后由水平移速带上岸；助推依赖 `bodyInWater`（脚/躯干浸水）而非眼位 `inWater`——用错判定会让半没入水的贴岸不触发；`stepH>1.0` 高墙不助推、潜游下潜与坠水掠墙不打断；陆上 auto-step 是独立路径勿合并。（Build 30）
- **氧气/溺水结算随帧率漂移** → 按帧扣气的旧实现高帧率氧气消耗翻倍 → `src/core/AirSupply.js` 纯函数按 dt 折算：满氧 300 tick=15 秒、耗尽每秒扣 2 血（`DROWN_INTERVAL=1.0` 计时器，不持久化）、出水 600 tick/s 回氧约半秒回满；60/30fps 行为一致。（Build 30）
- **空桶舀不到水/岩浆（舀取恒落空）** → 射线拾取把流体源当"不可选"跳过，舀取分支永远拿不到目标 → 流体**源**方块要对桶类物品可选中（Build 32 修复）；流动流体仍不可舀（Build 26 语义）。同类排查先看"选块是否命中"，别先怀疑交互分支。（Build 32）
- **手持弓/末影之眼右键被静默吞掉** → 放置重叠守卫（防方块放进自己身体）曾站在 `if (blockDef)` 外面，非方块物品的右键分支被一并拦死 → 守卫只在**手持方块**时生效（移入 `if (blockDef)`）；弓蓄力、掷末影之眼等行为回归已钉进 `mob-ray-select`/`game-behavior` 链路。（Build 32 轮 9 步 1，H1）
- **暂停/死亡后竞速计时不停（回到游戏还在跑）** → `PauseMenu.show`/`DeathScreen.show` 会置 `game.paused=true`，而 `Game.update` 在 paused 时整段跳过——`_updateRace` 里的 `if (this.paused)` 永远等不到那一帧 → 两处 `show()` 各自显式调 `game._cancelRace(…)`；其余取消条件（换维/标桩被拆）仍留在 `_updateRace` 里。（Build 34-C）
- **跑到终点却没有成绩** → 客户端 `sendRaceRecord` 用 `Number.isInteger` 校验，而 `run.elapsedMs` 是浮点 → 上报前 `Math.round`；服务端对非整数静默丢弃（无日志）。同类"静默丢弃"先查类型校验。（Build 34-C）
- **高速滑翔"穿门而过没算检查点"** → 单帧位移可达数格，逐帧点距判定会漏 → 触发用「上一帧位置 → 本帧位置」的**线段距离**（半径 7 格）；单帧最多推进一个点位（检查点与终点同帧只算前者）。（Build 34-C）
- **长边方向上"第二角"被拒（捕获失败）** → 两次点选的可达判定按**每次点选当场的玩家位置**（`isWithinCaptureReach`），不是按包围盒对角 → 按对角判定会让"一头点第一角、走到另一头点第二角"误拒；含未加载区块时拒绝保存（别把空洞读成空气）。（Build 35-E）
- **遗迹"关键件被挖毁"误判/未加载区块被当成缺件** → 判定读块必须走账本优先采样器 `makeWorldSample`：**先查 `world.modifiedBlocks`（命中即用账本值），未命中再判区块是否加载，未加载返回 -1（未知）**，最后才 `world.getBlock` —— 直接用 `getBlock` 对未加载区块返回 0，会把"没加载"误判成"缺件"。（Build 35-D）
- **机关解开了但只有自己这端开门（联机不同步/重连复活）** → 解封必须走 `World.setBlock`（同时标脏、更新光照、写账本、触发联机上报），**禁止直接写 `chunk.set(...)`**；`ruin-reward` 用"写入次数 = 解封格数 = 本地钩子触发次数"钉住这条。（Build 35-D）
- **潮候纪念"开局 5 秒内永远不发"** → 冷却写成 `now() - lastAt < 5000`，而 `performance.now()` 从进程启动计时（开局只有几十毫秒）→ 冷却语义一律写成**到期时刻** `_xxxRetryAt`，不要写"上次时间戳"。（Build 37-G）
- **背包满时纪念奖励被永久吞掉** → `inventory.add` 剩料 > 0 时必须把已发的标记**改回 false** 并进入重试冷却（潮候 5 秒），提示"背包已满"；不能先落标记再发物品。（Build 37-G）
- **明明开着门却过不去、只能砸墙** → 1 格门洞里开门态门板是 3/16 贴边薄板，玩家 0.6 宽只剩 0.2125 m 容差且窗口偏心 → 开门态给 `passable`（只跳过碰撞），**`solid` 必须保持 true**（它还驱动面剔除、AO、体素光与准星）；窗口变 0.4 m 且居中。（Build 48）
- **关掉「自动跳跃」后进不了村屋** → 门外草径顶面 15/16、门内木地板 1，进门要抬 1/16，旧逻辑把这一步也交给 auto-jump → 抬升 ≤0.6 格的小台阶恒可踏越（`SMALL_STEP`），0.6~1.0 格才看开关；怪物与水中助推恒开。（Build 48）
- **红石一通电 TNT 当帧就没了** → 旧实现把供电直接当引爆 → 红石分支只回调 `onTntPowered`（点燃），`detonateTNT` 已删除；打火石右键判定要排在传送门点火之前。（Build 48）
- **草径顶面与邻格侧面之间透出一条竖缝** → 形制方块只画自己 6 个面，邻格实心面靠 `neighborDef.transparent` 判剔除 → 草径必须声明 `transparent: true`（同时让天光按不遮挡传播）。（Build 46）
- **草径在物品栏里变成一块土** → 容量默认图标取 side，而 side 贴图是泥土 → 显式 `icon: 'grass_path_top'`（与 B28 耕地同款陷阱）；非满格立方 → `isIsoBlock=false`，图标走单面平铺。（Build 46）
- **换村庄路面后旧 seed 的村庄位置变了** → 只换材质、不消耗额外 rng；`pathAt` 与 `spawnAt` 共用 `M.path`，地基 `M.base` 不动 → 布局逐字节不变，`structure-determinism` / `loot-determinism` 不受影响。（Build 46）
- **村庄的床只有一格、像单人榻** → 只写了一个方块，且写的是 `white_bed`（= 床尾·朝北本名）→ 床头贴后墙（`bedId('head','s')`）+ 床尾在它前一格，坐标写死不消耗 rng；回归断言"同格最后写入者必须是床"。（Build 48）


## 9. 音频

- **headless 验证听不到任何声音** → AudioContext 必须首次**真实**用户手势后创建；eval 合成事件（`document.body.click()`）不解锁
  → 断言走引擎内部（import 与页面同一模块实例、包计数探针）；所有发声入口 `if (!this.ctx) return` 静默早退是正确形态，勿改成报错。（ui）
- **解锁前改的音量设置丢失** → unlock 前尚无音频图 → volume/enabled 记在实例字段、`_buildGraph()` 时回放。（ui）
- **新方块脚步/破坏音色怪** → `blockCategory` 按名称启发式归 9 类，未命中回退 stone → 先查是否被误分类，必要时补启发式。（ui）
- **反馈音被限频吞掉 / 挖掘音 spam** → 限频分工：挖掘命中音挂在 0.25s 碎粒定时器上天然限频（勿另加节流）
  → 怪物语音 `_gate('voice', 0.3)` **只门 idle**——受击/死亡反馈音必须即时；怪 vs 怪（`mobAttackMob` 链）不播受击音（防混战噪音，防回退勿加）。（ui）
- **新存档开局"闹鬼"（继承上一局环境音相位）** → `audio.resetAmbient()` 漏调 → 必须在 `Game.start` 调（sky.time 重置旁）。（ui）

## 10. Windows、容器与运维工具

- **设置口令过期时间后立刻过期/偏差 8 小时** → PowerShell `Get-Date -UFormat %s` 的 epoch 受时区影响偏约 8 小时 → 用 `[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()`。（multiplayer）
- **Windows 首次启动联机服务器被拦截** → 防火墙授权 → 首次监听需放行 TCP 3001（README 运维提示）。（README）
- **Docker 里静态兜底抢了 API / 客户端打开正常但管理接口 404** → 静态文件处理排在 `/api/*` 之前时，`/api/...` 会被当成静态路径 → 路由顺序固定为 `/api/skin/*` → `/admin` → `/` → `/api/*` → 静态兜底 → 404，`GET /admin` 与 API 不能被 `HAS_STATIC` 门控。（B50）
- **镜像启动后 `/` 仍是管理面板** → `HAS_STATIC` 在进程启动时只求值一次，而构建产物未进镜像或路径错误 → Dockerfile 必须把 builder 的 `/app/dist` 拷到 `TIDERIFT_STATIC_DIR`；本地未构建时 `/` 回退管理面板是**正确开发行为**，不要为此让运行时动态切换。（B50）
- **容器内读取未加载路径 / 目录穿越拿到仓库文件** → 用 `path.join(STATIC_DIR, rel)` 并不限制 `../` → 必须以 `path.resolve` 解析后与带 `path.sep` 的根做前缀比较；`docker.yml` 冒烟用 `/../package.json` 断言 404。（B50）
- **单独挂载 `config.json` 后服务器抛 `EISDIR`** → 宿主机文件不存在时 Docker 会创建同名目录 → 统一挂 `/data` 目录，并让 `store.js` / `config.js` 都从 `TIDERIFT_DATA_DIR` 派生；不要单独 bind mount 尚不存在的文件。（B50）
- **arm64 构建在本地 `exec format error`** → runtime 阶段的 `RUN` 会在目标架构执行，而本地没有 QEMU binfmt → 把 `npm ci` / 构建放到 `$BUILDPLATFORM` 的 builder/deps 阶段，runtime 只做 `COPY`，且每一份都带 `--chown=node:node`；漏 chown 会以非 root 用户启动后 `EACCES`。（B50）
- **镜像里服务器启动报 `ERR_MODULE_NOT_FOUND`** → `server/room.js` / `flow.js` / `furnace.js` 直接 import `../src/...`，依赖闭包达 33 个文件且随功能增长 → runtime 必须整体 `COPY src ./src`；前端构建还必须单独拷 `server/protocol.js`，否则 Vite 解析失败。（B50）
- **容器一直显示不健康，面板 API 却正常** → 探针用了 `/api/status`，开启管理口令后返回 401 → 健康检查与 compose 都改用恒可用的 `/admin`；同理 `GET /api/skin/` 是公开接口而其它管理 API 可能要鉴权。（B50）
- **匿名 `docker pull` GHCR 镜像 401** → 包首次发布后可见性默认可能不是 Public，而 workflow 无法代改 → 到仓库 Packages 包设置确认 Public；不要反复用 `docker login` 掩盖可见性问题。（B50）
- **Docker 版玩家连到自己的 127.0.0.1** → `getLanHost()` 曾直接返回常量默认主机 → Build 50 起无保存值时用 `location.hostname`（`http(s)`），无 `location` 或 `file:` 才回退 `127.0.0.1`；旧持久化值仍优先，调试“自动地址不对”先查 `project-mc-lan-host`。客户端端口仍是 3001、WS 仍为 `ws://`，改端口或挂 HTTPS 不能只改反向代理。（B50）

## 11. 额外内容（工业 / 魔法，Build 51–56）

- **按开关条件注册方块** → 数字 ID 由注册顺序决定，条件注册会让不同世界的 ID 错位、旧存档全部读错 → **注册永远全量**，开关只决定「生成/获取/放置/交互/模拟/网络」是否启用。（B51）
- **用模块级「当前世界开关」代替清单传递** → 换维、重载、联机加入时两份世界规则会打架 → 清单由 `World.extraContent` 持有、构造时写进生成器，换维与 `Game.start` **必须显式透传**；漏传的典型症状是"换维后变成双关"。（B51）
- **未知 schema 静默降级成双关** → 会悄悄丢掉这个世界的内容规则 → `normalizeExtraContent` 返回 `null`，由调用方拒绝加载/加入；存档侧错误码 `bad-extra-content`。（B51）
- **UI 文案表 + `t(table[key])` 动态键** → `i18n-parity` 扫不到静态键，10 个语言包全漏、界面静默回落中文（B51 的机器回执文案就这么漏过）→ UI 文案一律写成 `switch` 里的字面量 `t('…')`；只有"表由别处导出且在 parity 测试里登记"的动态键才允许。（B52）
- **两块配方表合并** → 切割机与碎石机是**两张表**：`processorRecipeFor(kind, name)` 按机器种类选表，碎石机拿原木 = 无配方（进度回退）→ 别写成"合并成一张大表"。（B52）
- **用「删掉闸门节点」实现断开** → 界面节点数会对不上、拓扑重建语义也不同 → 断开的离合闸**留在网内但不导流**（`conducts()` 早退），两侧自然成为两个连通分量。（B52）
- **给分拣漏斗多加一格** → 会撞 `length === 27` 的一串校验（存档/联机/容器界面全部按 27 格）→ 最后一格被**征用**为过滤槽，缓冲只剩 26 格。（B53）
- **收割机放不下时塞一半** → 会吞掉作物 → 用副本干跑 + 整批原子写入（`insertAllOrNothing`），只塞一半也拒绝，作物留在田里。（B53）
- **新增停转原因码忘了加 `reasonText` case** → B52 的「原因文案不重复」绊线会立刻抓到，否则该码显示成「待机」（B53 的 `cut` 就这样被抓住）。（B53）
- **只测定义表的蓄力插值** → 不算测通过：效果链路上任何"回表"都可能把插值结果丢掉（满蓄烬矢曾只打 6 点而不是 10 点）→ 伤害在**发射时钉在弹体上**，推进阶段统一走 `boltDamage`，并补"只有一处取伤害"的绊线。（B54）
- **把换维冷却塞进 `playerData`** → `start()` 读不到，表现为"换维后冷却清零"（实测复现过）→ 冷却必须挂在 `loadData` **顶层** `magicCooldowns`。（B54）
- **溅射按半径挑「活的」目标** → 直击目标没死就会被再打一次（僵尸 20 → 3 应为 8）→ `attackMob` 命中时记 `lastHitMob`，溅射把它作为 exclude 并即时清空。（B55）
- **`slowFallVy` 写成死字段** → 定义表里改了但 `Physics` 一直用常量 −3 → 缓降上限必须由法术给（`entity.slowFallVy` 优先、缺省回落 `SLOW_FALL_MAX`），死亡/换维/换档清零。（B55）
- **风压超载只在 `castHeld` 里实现** → 右键链是分段顺序判定，机器界面排在焦点通道之前，真实右键永远被界面吃掉 → 必须在机器界面分支里**预判**（`canOverloadAt → beginCharge`）。（B56）
- **机器界面沿用「点名台词」的临时 ID 记账** → 拓扑每次方块变化都会重建，自造网络 ID 会失效 → 过载账本按**被点的那一格**记（`"x,y,z" -> {left, rate}`），`evaluateNetworks` 时贴成 `comp.overload`；拆轴后只有含该格的子网继续过载。（B56）
- **按 `children.length` 数创造栏搜索结果** → 无结果时会塞一个 `…` 占位 div，会把"没找到"数成 1 → 统计必须过滤占位节点。（B56）

## 12. 手册、寻路与固定高度网格（Build 57–58）

- **固定高度 `grid` 不写 `align-content`** → 初值 `normal` 等同 `stretch`，内容不足一屏时把剩余高度均摊进 auto 行轨道：3 行分类实测行距 **104.66px**（正确 44 + 2 = 46px），有滚动条时反而正常，于是表现为"只有部分分类行距大" → 任何固定高度的网格都要显式 `align-content: start`；再用 `scrollbar-gutter: stable` 让有无滚动条时宽度一致。（B58）
- **把行距问题归因于"分类物品少"** → 与物品数量无关，是剩余高度的分配方式；修完要按 44 + 2 复算几何契约，别只看截图。（B58）
- **1 格台阶沿用旧跳速 8** → 欧拉积分后实际只上升约 0.94 格，1 格顶面（+1.0）永远够不到 → `MOB_JUMP_VELOCITY = 9`（与玩家一致，理论 1.27 格、60fps 欧拉后约 1.19），村民逃跑分支同步。（B57）
- **绕行用"目标方向 + 侧偏"** → 长墙贴墙走时目标方向随位置漂移，侧边周期性翻转（实测 1.4 秒抖一次、永远绕不过）→ 绕行方向只由"哪根轴被挡"决定，用**轴向切向**；近 / 远两个直行探测都通才回正，每 0.6 秒位移 < 0.12 格判定卡住并换边。（B57）
- **宽体怪只探中心一点** → 蜘蛛半宽 0.7 贴柱角时中心射线落进相邻格，漏判后原地硬顶 → 左 / 中 / 右三采样取最坏值，采样距离强制 `max(dist, half + 0.15)`，保证采样线落在身体前缘之外。（B57）
- **新增的进度字段没加换维透传** → 下界 / 末地 / 天域往返一次就清零 → `_composeSwitchLoadData()` 必须显式透传 `progress`（与 journal / waymarks / ruins 同类陷阱）。（B58）
- **把统计钩子挂进 `World.setBlock` 或失败路径** → 读档回放、远端同步、回响不足、背包满都会被算成"做过" → 只挂**成功路径**的事件入口，维度变化走 0.5s 轮询。（B58）
- **新增章节 / 成就忘了登记动态文本键** → `t(def.title)` 扫不到静态字面量，10 个语言包全漏、界面静默回落中文 → 定义表导出 `TUTORIAL_TEXT_KEYS` / `ACHIEVEMENT_TEXT_KEYS` 并在 `i18n-parity` 动态键表登记。（B58）
- **教程里写世界观** → 用户硬口径：手册只讲怎么做；回归网对文本做禁用词绊线（裂潮 / 原初 / 一潮三分 / 誓约 / 候潮 / 潮冢 / 拾遗者 / 纪元 / 末潮 / 彼岸）。（B58）
- **改了全景烘焙世界的结构清单却没同步旧断言** → B25 的「禁结构」断言会假失败 → 同步改成「恢复结构」，并让 B57 套件守种子 / 双清单 / 单机位 / 六面贴图。（B57）
- **`pages` 作业只产出 artifacts 不声明 `pages: true`** → GitLab 不会把它发布成站点 → 作业名必须是 `pages` 且显式声明；产物目录只认 `public/`，Vite 的 `dist` 要改名。（B57）
- **把 `base` 改回 `'/'`** → 项目站挂在子路径下时脚本 / 样式 / 贴图全部 404 → 保持 `base: './'` 的相对路径。（B57）
- **在仓库文本里写运行环境细节** → 既会泄漏内网拓扑，也会被回归的禁词绊线拦下 → 域名 / 端口 / runner / 内网信息只留在运行环境侧。（B57）

## 13. 光照重构、表情与发布流水线（Build 59–64）

- **把亮度曲线写进顶点或复制第二份** → 改曲线就得重建所有区块，且地形/实体/粒子各算一套，同格亮度对不上 → 曲线只放 `LightingModel.js`，GPU 采样 16×16 LUT、CPU 走 `evaluate()` 镜像；`Lightmap` 与 `Game.js` 出现 `4 - 3 *` 就是回退信号。（B59）
- **GLSL 里引用 `uXxx` 却没写 `uniform` 声明** → 片元编译失败、**整个 solid/water 网格消失**，而 node 套件与 `window.onerror` 都看不见（three 只打 `console.error`）→ 新 uniform 必须同时进表与源码；`build59-sky-atmos` 有「每个 `uXxx` 都有声明」的绊线。（B59）
- **GLSL 标识符以双下划线开头** → `__acesFilmicLegacyToneMapping` 是保留名，fragment 直接编译失败、整屏黑 → 别用双下划线命名着色器函数。（B60）
- **PCSS 采样开太大** → 首版 8+16 采样在 SwiftShader 下会把页面卡死（软件光栅化付不起）→ 5 点 blocker + 3×3 PCF 才可测；改采样数要在软渲染上验证。（B59）
- **`Material.copy()` 不复制 `onBeforeCompile`** → 直接 `material.clone()` 会把光照注入丢掉，实体变回平光 → 必须走 `cloneEntityMaterial()`；方块手持物模板的 `material` 是**六面数组**，克隆/写 uniform 要判 `Array.isArray`。（B59）
- **用 `Object.keys()` 遍历 `world.chunks`** → 它是 **Map**，旧代码在 `PlanarReflection` 与 `SunShadow.setReceive` 里恒得到空数组——门控永远判「无水面」、`receiveShadow` 批量切换从未生效 → 用 `values()` / `forEach`。（B59）
- **阴影施加在背光面上** → 背光面本来只有环境光，却仍查 shadow map，而该处深度阶梯与阈值只差不到 1 格 → 近白表面出现水平斑马纹；用 `sunD` 直接判朝向还会让月光阴影整体失效 → 取 `sunD.y >= 0 ? sunD : -sunD` 再做 `dot(n, shadowL) > 0` 门控，实体同源。（B61）
- **彩色光只改色相不管归一化** → 每色必须 `max(r,g,b)=1`，顶点四角平均后要重新归一化，否则着色边缘变暗；贪心合并判据必须含颜色，否则合并后色相错。（B60）
- **切彩色光只翻开关不重跑光照** → 色号与亮度在同一次 BFS 里产生，只翻开关等于没有色号数据 → `World.setColoredLight(true)` 要对已有区块重跑 `initChunkLight`；关闭时释放数组。（B60）
- **给 `addCross/addFlat/addBox` 批量加参数** → 同一段 `if (voxLight) voxLight.push(...)` 在 `addPortalPane` 里也有，正则替换后引用未定义变量，运行时 `ReferenceError: blockColors is not defined`（由 `game-behavior` 套件抓出）→ 改「同一模式多处出现」的代码必须逐个确认作用域。（B60）
- **把交叉面材质改成 `DoubleSide` 修消失** → 整个区块实心面填充翻倍，AO/法线还按正面设计 → 薄片的双面由几何写第二组反向索引完成，只用 12 个索引/面；作物/火把"整片消失"的根因是 `-x` 象限两片都是背面。（B64）
- **蹲伏做进 `Controls.isSneaking()`** → 那是"按键态"，飞行下降、水中下潜、机器快捷投料都在读它；蹲伏是"状态"（还要求落地/非水）→ 分层放在 `Game._updateSneaking`。（B62）
- **只改眼高不改射线** → 准星射线从相机位置出发但 `_frameRay` 独立计算，只改相机视觉正确、射线仍从旧高度射出，出现"准星与命中点错位"；`_updateWaterState` / `Projectiles` / `MagicSystem` / 观战相机都要读 `player.eyeHeight`。（B62）
- **在 `setSneaking` 里直接改 eyeHeight** → 站起/蹲下瞬间相机瞬移、第三人称还被裁剪切线 → 过渡放每帧 `1 - exp(-14*dt)`；`_canStandUp()` 失败时保持蹲，别站进方块。（B62）
- **创造/旁观豁免只在"选新目标"处门控** → 切模式时已经写入的 `target` / `aiState='chase'` 不会释放，苦力怕 `fuseTimer` 照旧炸地形；三个 Boss 还没看模式 → 同帧事件清目标 + 每帧兜底两层都要有。（B62）
- **进度"锁定"只清空列表** → `_evaluate` 在每次事件与 0.5s 轮询里按条件补齐，下一次事件就全解锁 → 必须落 `locked` 冻结位并整段跳过判定。（B62）
- **给创造档右键工作台只改 `craftSize` 变量** → `render()` 先按 `player.creative` 分流，创造永远走分类栏 → 「工作台形态」必须是独立状态并**排在模式分支之前**；断言要查分支顺序，不只是"存在这个分支"。（B62）
- **阿拉伯语只翻文本不改布局** → flex 行的主轴线、文本对齐、逻辑属性都不会镜像；贴边常驻元素的物理 `left/right` 更不会自动换边 → 统一走 `ui/direction.js`：`anchorToSide` 登记贴边元素、`pinLtr` 钉死槽位顺序、`autoDirection` 给用户内容；**不要**镜像 canvas 里画的字。（B63）
- **表情写进基础动作层** → 步态正弦会被带到手臂上，动作看起来"抖" → 表情只在最上层按权重混合，单臂外展走 `armSpreadL/R` 增量通道；鞠躬不补偿 `bodyY` 会把脚埋进地面。（B63）
- **表情时长 ≤ 淡入 + 淡出（0.24 + 0.32）** → 权重永远到不了 1，表现为"动作没做完" → 新增表情先算时长下限。（B63）
- **表情 id 改名或删除** → `id` 是联机载荷，旧客户端收到未知 id 会静默忽略，改名等于甩掉旧端 → 只能追加。（B63）
- **`push: tags` 与 `release: published` 同时挂** → 两者 `github.ref` 都是 `refs/tags/<tag>`，撞进同一个 concurrency group 且 `cancel-in-progress`，release 那条会取消 tag push 那条，被取消的 run 计入 commit checks → 发布后首页红叉；B63 起统一改 tag push，且 `GITHUB_TOKEN` 创建的 Release 本来也不会触发兄弟工作流。（B60/B63）
- **手写 Release 说明** → 会漏条目，且中英文 README 与 Release 页各说各的 → 用 `scripts/release-notes.mjs` 按 Conventional Commits 生成；`type` 必须落在分组表内，未知 type 归「其他」。（B63）
- **GitLab 用 `release:` 关键字发 Release** → 要从外网取 `release-cli`，且只用 `CI_SERVER_URL` 访问 API（作业容器里未必可达）→ 走 `gitlab-release.mjs` + `CI_JOB_TOKEN`，API 根地址从真实 git remote 推导；`pages` 作业必须声明 `pages: true` 且产物只认 `public/`。（B64）
- **GitLab 分支提交也跑 pages** → 镜像站会被无关提交覆盖，且与主仓库 tag 发布口径不一致 → `workflow.rules` 只放行 `beta-build-\d+` tag，分支零作业。（B64）

## 14. 安全加固、输入边界与套件归并（Build 65–66）

- **在 `update()`/`render()` 外层直接续 rAF** → 一帧抛错就再也调不到 `requestAnimationFrame`，整局冻结且没有报错提示 → 续链放 `finally`，异常只丢一帧。（B65 R1）
- **靠新存档的字段缺省来"清状态"** → `Player` 是跨存档共享实例，生命/饱食/经验/效果/冲量/视角会从上一局泄漏（死亡后回标题再开生存档 0 血）→ `Game.start` 前调用 `Player.resetForWorld()`，读档字段随后覆盖。（B65 R1）
- **`loadDimensionBuckets` 无条件 `dimensionIndustry.clear()`** → 只传方块/容器的收敛调用会把全部维度机器状态清空 → 只有传了 `industryObj` 才重建，旧档/省略字段保留既有账本。（B65 R1）
- **WS 未握手的连接也走完整解析** → 匿名连接可以靠大包/垃圾帧耗尽解析与内存 → 单帧 1 MiB 总上限之外，未握手连接再限 4 KiB / 8 帧；已进房连续 20 帧坏格式断开；总连接 256。（B65 R2）
- **"未列出类型天然豁免"的限速规则** → 任何新消息/未知类型都能绕过限速 → 未归类默认落 `misc`（300/min），显式豁免清单只留 HELLO/WORLD_READY/PING/PONG/LEAVE_ROOM；新增 C2S 必须同步登记 `C2S_TYPES`。（B65 R2）
- **过期管理口令仍能走配置接口整体保存** → 过期口令可替换 `adminAccounts`、改角色或改无关配置 → 过期态只允许续期当前账号自身（≤24h）或注销自身，越权返回 403 并记 `auth-fail`。（B65 R3）
- **把远端字符串直接 `innerHTML` 拼接** → LAN 状态、存档槽、导入对话框、启动错误与 tooltip 都是注入面 → 统一走 `escapeHtml.js`，任何拼 HTML 的外部字符串先转义。（B65 R4）
- **存档导入只洗顶层字段** → 潜影盒 `data`、红石/游记/航标/遗迹/赛道/蓝图等嵌套结构可以夹带任意内容 → 逐类重建式净化（潜影盒 27 槽、各子系统 `reset`/`validateBlueprint`），危险键不进对象。（B65 R4）
- **`controls.enabled=false` 时仍记录按键** → 容器/背包界面里按的 WASD/Space 在界面关闭后变成残留输入 → keydown 记录前判 `enabled`，keyup 始终清理；`isJumping`/`isSneaking`/`isSprinting` 均要求 `enabled`。（B65 R6）
- **聊天框按 ESC 冒泡到 Game 的兜底 ESC** → 关聊天顺手打开暂停菜单（指针锁未恢复时）；聊天在暂停/死亡/容器界面打开时也能被强行唤出 → 聊天 `_canOpen()` 统一门控，ESC 在聊天框内 `stopPropagation`。（B65 R6）
- **红石门上下半各记一份 `poweredBlocks`** → 同一轮 BFS 把门切换两次，断电分支旧代码又不写方块导致门永不关闭 → 只在「下半键」记一份状态（任一半充能即开），更新时清掉上半遗留键；活板门红石强制开/关；非状态载体的遗留条目在更新与存档前 `pruneStaleState` 清理（只清已加载区块）。（B65 R6）
- **形制方块放置失败后继续走普通放置** → 门/床/活板门多格形制失败仍扣物品并落下一格普通方块 → `blockDef.part` 分支失败即 `CLICK_ABORT`。（B65 R6）
- **远端方块落到未加载区块时同步 `ensureChunk`** → 进房回放整本账本、每个已改区块都生成再卸载，进房卡顿随改动范围线性增长 → `World.recordBlockChange` 只写账本和派生索引，区块加载时 `_finalizeChunk` 按账本补齐。（B66）
- **远端删容器只清 `chest` 缓存** → 漏斗家族/潜影盒或未加载区块里的容器账本残留，之后同位置新放的容器开出别人的物品 → 判据改成「新方块是否仍为容器」，远端删除/替换时一律清本地容器账本。（B66）
- **直接读 `localStorage` 不兜 `SecurityError`** → iframe 嵌入或隐私模式下主菜单构造期 `listSaves()` 就抛异常、整个菜单崩溃 → `SaveSystem` 读/删/列表全部 try/catch 按空槽处理。（B66）
- **房间文件名的孤立代理项** → `Buffer.from` 把任何孤立代理项按替换字符编码，两个不同房间名落到同一个磁盘文件 → `toWellFormedText` 先截断再折叠为 U+FFFD，内存与磁盘共用口径；备份前缀必须精确匹配。（B66）
- **只在单条 `block_set` 上检查机器/漏斗上限** → `block_set_batch` 批量通道可以绕过上限 → 每格共用同一放置闸门，被拒格跳过并回滚。（B65 R8）
- **管理 API 只靠 token，不判 Origin/Content-Type** → 浏览器上的跨站表单/简单请求可用用户缓存口令发起 → 带 Origin 必须同源；写请求必须 `application/json`；请求体 ≤64 KiB；WS 握手也校验 Origin。（B65 R8）
- **测试/文档继续按"每批一个文件"增长** → 125 个纯 node 文件 + 31 个服务端文件 + 48 篇 docs 互相引用，改一处要同步几十处 → 归并后（B65/B66）为 16 + 6 个套件、8 篇备忘 + 3 篇归档 + 4 篇顶层文档 → 新增内容进既有分节，不再新建碎片文件；旧文档路径已迁移，别再把旧文件写回注释。（B65/B66）
- **Worker `dispose` 先 terminate 再处理在途请求** → 调用方 `await` 的 Promise 永不 settle（挂起泄漏）→ `MeshWorkerClient`/`TerrainWorkerClient` 先 reject 全部在途请求再 terminate。（B65 R5）
- **`block_set_batch` 的 y 越界** → 客户端本来就会丢弃的越界 y 若被服务端收进账本，这些永远挖不掉的条目会随进房回放反复下发 → 服务端全部方块相关入口统一 `isWorldPos`（整数、±3000 万、y ∈ [0, CHUNK_HEIGHT)）。（B66）

> 素材来源：project-mc `docs/agent-notes/` 全部 **8** 篇主题备忘（world、rendering-animation、gameplay、progression、ui、extra-content、multiplayer、infrastructure——Build 65 由 21 篇按主题归并），以及 `docs/archives/`（build-plans / extra-content-design / narrative-design）；个别运维条目取自 project-mc `README.md` 与 `AGENTS.md`；Build 5–64 的历史条目按批次出自 Git 历史中各批次备忘（现并入上述主题文件）；Build 65–66 条目出自 `docs/agent-notes/multiplayer.md`、`ui.md`、`gameplay.md`、`infrastructure.md` 与 B65/B66 源码核对（含 `server/tests/*.mjs` 与 `tests/*.mjs` 回归）；套件口径为 Build 66 实跑：16 纯 node + 6 服务端 = 22 套件、55,724 断言
