# 光照引擎

体素光照是"洞穴会黑、火把照亮 14 格、影柱随挖放实时变化"这些体验的直接来源：挖掉头顶一格土，阳光柱立刻直灌洞底；在洞壁插一支火把，14 级暖光逐格铺开、洞壁明暗平滑过渡；再把表层方块填回去，光柱瞬间熄灭。白天树冠下有影子、水面对岸有倒影，夜晚不点火把寸步难行——这些都不是预烘焙，而是 `src/core/LightEngine.js` 在每次方块变化时实时算出来的。光照是纯客户端视觉：不进存档、不进联机协议，各端依据相同的方块状态自行重建一致结果。

## 双通道体素光照

每格存 0-15 两级光，打包在 `chunk.light` 的一个字节里（高 4 位天光、低 4 位方块光）：

| 通道 | 光源 | 衰减规则 | 玩家可见效果 |
|---|---|---|---|
| 天光 sky | 直射天空（露天格 = 15） | 每经 1 级不透明度衰减 1；竖直向下穿过透明格**无衰减**（15 级光柱直达洞底） | 影柱、洞口明暗渐变、夜间整体变暗 |
| 方块光 block | `def.light >= 13` 的光源方块（火把/荧石/岩浆/红石灯等） | 六向逐格衰减 1 | 火把照亮 14 格、洞穴可照明、夜晚岸边光斑 |

不透明度 `op >= 15` 的实体方块截断两条通道；发光方块所在格直接写入自身 `light` 值。方块不透明度与 `light` 定义见 [Blocks](Blocks)。

## BFS 传播与区块初始化

`LightEngine.initChunkLight(chunk)` 在区块就绪时全量初始化光照（由 `World._finalizeChunk` 收尾调用，调用顺序勿变）：

| 步骤 | 行为 |
|---|---|
| 天光列播种 | 自上而下逐列累计：`op >= 15` 截零；`cur === 15 && op === 0` 的直射柱不衰减；否则 `cur = max(0, cur - 1 - op)` |
| 光源播种 | `def.light >= 13` 的格写入方块光并入队 |
| 邻居边界导入 | 四邻已初始化时，双向检查边界光照价差，只把差 ≥2 的格入队（入较高一侧） |
| 双通道泛洪 | `_flood` 从队列 BFS 把光推开 |

关键性能设计（勿回退）：**只把"光照价差 ≥2"的格入队 BFS**。露天 15 级直射柱的值即终值，横向传播只可能发生在"同 y 相邻两格光照差 ≥2"处（洞口/悬崖/水缘）。旧版全量入队 5 万+格曾致 `initChunkLight` 约 48ms/块（跨区块行走卡顿的主犯），价差版入队量降约一个数量级。

无天光维度（[下界](Nether)/[末地](The-End)）整块填充 `dimDef.light.ambientSky` 恒定环境天光，跳过列播种、邻居导入与天光 BFS；方块光通道照常——荧石/岩浆仍是照明主源。

## setBlock 增量更新

`World.setBlock`（唯一方块写入入口）写方块后调用 `LightEngine.onBlockChanged(gx, gy, gz, oldId, newId)`，按场景分路：

| 场景 | 天光通道 | 方块光通道 |
|---|---|---|
| 放置遮挡物（op 升高） | `_remove(0, …)` 清旧光域，含向下 15 光柱的消除 | 清格内传播光 |
| 放置光源（`newDef.light >= 13`） | — | 写入 `light` 值 + `_flood` |
| 挖开（op 降低） | `_reseedColumn` 重播种该列直射天光 + 6 邻居 `_flood` 横向流入 | 清格后由 6 邻居重新流入 |
| 移除/更换光源 | — | `_remove(1, …)` 清其整个光域 |

两个核心算法：

- **双队列移除 `_remove(channel, sx, sy, sz, startLevel)`**：第一队列从源头出发，把"亮度 < 当前级"（由本格传播而来）的格清零并继续深入；遇到"亮度 ≥ 当前级"的格（有其他更强来源）记入第二队列作为前沿；清完后把前沿重新 `_flood`，保证其他光源的光域无损。天光向下 15 光柱（下方格值与本格相等且透明）按"本格直供"一并移除。
- **列重播种 `_reseedColumn(gx, gz)`**：挖开方块后自上而下重算该列直射天光，与存量逐格比较——变亮的入泛洪队列、变暗的走 `_remove`，随后 6 邻居横向流入。

这就是"影柱随挖放实时变化"的实现：挖开地表 → 列重播种出 15 级光柱；放置方块 → 移除队列消柱 + 前沿重泛洪。

## 平滑光照与 AO

网格顶点在 `src/render/ChunkMesh.js`（`ChunkMeshBuilder`）构建时逐顶点采样光照：每顶点取面外相邻层的 side1/side2/corner 三格。

| 项 | 值/行为 |
|---|---|
| 开关 | `RenderQuality = { smoothLighting: true, aoEnabled: true }`（ChunkMesh.js 导出，视频设置面板写入 `game.settings.smoothLighting`） |
| 平滑光照 | 四角取邻格光均值 → 明暗渐变 |
| AO | 4 档遮蔽 0-3，乘子 `AO_CURVE = [1.0, 0.8, 0.62, 0.45]`（两侧+对角全遮蔽最暗） |
| 面向系数 | `FACE_LIGHT` 顶面 1.0 最亮、底面 0.5 最暗、X 侧 0.7、Z 侧 0.85；顶点色 = 面向系数 × AO |
| 对角线翻转 | AO 各向异性时翻转四边形对角线（绕向不变），避免暗色斜纹 |

**约束：`RenderQuality`（平滑光照/AO）切换后必须 `world.markAllDirty()`**——网格在后续帧分批重建后才生效，`src/ui/VideoSettings.js` 已按此接线。

## 昼夜变化只改 Shader Uniform

昼夜、天气与所有视觉档位共用一套着色器：uniform 挂在 `src/render/VoxelLight.js` 的 `VoxelLightUniforms`（`uTime/uSunDir/uSunColor/uSkyColor/uWind/uCloudTex/uCloudsY/uWaterFx/uCloudShadow/uReflOn/uReflMap/uTexMatrix` 等），`Game.update` 每帧写值。**着色器只编译一次，昼夜更替只改 uniform，不重建网格**——这也是视频设置切档零卡顿的基础。两个注入器分工：

| 注入器 | 作用面 |
|---|---|
| `applyVoxelLight` | solid 材质（体素光 + 云影） |
| `applyVoxelLightWater` | water 材质（云影 + 菲涅尔 + 太阳月亮高光 + 方块光倒影 + 波纹 + RT 反射） |

## 光照视觉增强（L1–L4 批次交付）

视频设置三档 `gfx: off | basic | full`（**Build 25 起默认 `full`**——此前默认 off；完整档四子项 `gfxBloom/gfxGodRays/gfxWaterReflection/gfxShadows` 随之默认全开，仍可逐项关闭；旧存档里显式改过的档位不受影响）+ 完整档子开关；设置存 `cubeworld-settings`（全局不按存档）。各效果玩家可见表现：

| 效果 | 档位 | 玩家可见效果 | 实现锚点 |
|---|---|---|---|
| 水面反射 | 基础档起 | 水面泛天光、波纹起伏、夜晚岸边火把光斑 | `applyVoxelLightWater` 菲涅尔混天空色（俯视时反射近似天空色，天然连续） |
| 云影 | 基础档起 | 云层影子随风在地表漂移，只压暗天光分量（火把光不受影响） | 云纹映射与 `Sky.wind` 同源；下界/末地云隐藏自动关 |
| 泛光 | 完整档 | 荧石/岩浆/红石灯等光源块溢光、太阳带光晕；雪/云/晨昏天空全部出阈不发光 | `PostFX.js` UnrealBloomPass 半分辨率；阈值 1.05（HDR 线性域）/强度 0.9/半径 0.5，蓝天掩除防天空洗白；光源块 HDR 提亮 2.2、太阳盘 1.25 |
| 色调映射/分级 | 完整档 | ACESFilmic + 饱和 1.12 + 暗角 0.16，曝光 1.0 | `PostFX.js` ColorGrade/OutputPass；直渲路径必须保持 NoToneMapping |
| 体积光 God Rays | 完整档 | 低角度太阳/月亮光柱更强，光柱穿不透山体遮挡 | `PostFX.js` 256² 掩码两段式（保留深度）+ 24 采样径向模糊；出屏/非主世界自动关 |
| 平面真反射 | 完整档子开关 `gfxWaterReflection` | 水面映出对岸建筑与天空；入水即时关断走回退不闪帧 | `PlanarReflection.js` 半分辨率 RT 镜像（mipmap 必开，防掠射区噪点闪烁）；基于 `WATER_Y=65` 全游戏唯一水面假设 |
| 太阳阴影 | 完整档 | 树冠投影、背光立面白天变暗且随太阳方向实时变化；树冠下/洞穴天光弱自动无影 | `SunShadow.js` onBeforeCompile 注入 + PCFSoftShadowMap + light-space snap；影子 = 太阳直射差（权重随天光衰减，防双重变暗）；shadow pass 每帧更新（节流会产生阶梯闪动） |

关闭档必须逐字节保持现状：`uWaterFx/uCloudShadow = 0`、`GfxState.lightBoost = 1`、云色不调制、`NoToneMapping`、postfx 关闭。

## 实体接入体素光（Alpha Build 22）

此前体素光只作用于方块面；Build 22 起本地 / 联机玩家与第一人称手臂按**所在格体素光**采样染色，夜晚火把旁呈现暖光——实现走材质 emissive 通道（`emissiveMap = map` 保持皮肤纹理），受光直发光随白天自动归零。怪物与玩家的明暗观感自此统一（怪物此前已随环境光照明暗）。

## 设计约束（贡献者必读）

- **光照纯客户端视觉**：不进存档（见 [Save-Formats](Save-Formats)）、不进联机协议（见 [Network-Protocol](Network-Protocol)）；各端靠相同方块状态重建。新增光照相关字段不得写入这两条链路。
- 新视觉效果一律挂共享 uniform（编译一次、切档只写值），禁止为切档/昼夜触发网格重建或 `markAllDirty`。
- 区块光照初始化与邻居导入只入"价差 ≥2"的格，勿回退全量入队（会复活跨区块行走卡顿）。
- shader replace 链不得对同一锚点重复调用 `#include <common>`（第二次会插在第一次结果之前，声明顺序错误导致编译失败；合并为单次拼接）。
- 新增加法混合天体/粒子前先查泛光过阈风险：泛光/体积光会放大"本来无害的加法 sprite"（完整档曾因日晕 sprite + 晨昏天空过阈整片白化，现解法是完整档直接隐藏 `sky.sunGlow`）。
- 光源方块的 light 面顶点微抬依赖 `build()` 作用域内的 `yOff` 常量，删除会因含发光方块区块重建抛 `ReferenceError` 断裂 rAF 链（表象为画面永久冻结且时间不走）。

## 相关页面

[架构总览](Architecture-Overview) · [渲染管线](Rendering-Pipeline)（网格构建与 uniform 注入链路） · [方块](Blocks) · [洞穴](Caves) · [世界生成](World-Generation)（`initChunkLight` 的调用时机） · [存档格式](Save-Formats) · [网络协议](Network-Protocol) · [已知坑](Known-Pitfalls)

> 素材来源：project-mc/README.md（§特性列表·§架构要点"体素光照"条目）；docs/agent-notes/rendering-lighting.md（光照视觉增强批次 L1-L4、阶段 9 材质重绘）；docs/agent-notes/ui-misc.md（视频设置节）；src/core/LightEngine.js、src/render/ChunkMesh.js、src/render/Renderer.js、src/ui/VideoSettings.js 结构抽查
