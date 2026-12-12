# 光照引擎

体素光照是"洞穴会黑、火把照亮 14 格、影柱随挖放实时变化"这些体验的直接来源：挖掉头顶一格土，阳光柱立刻直灌洞底；在洞壁插一支火把，14 级暖光逐格铺开、洞壁明暗平滑过渡；再把表层方块填回去，光柱瞬间熄灭。光照是纯客户端视觉：不进存档、不进联机协议，各端依据相同的方块状态自行重建一致结果。

Build 59–60 对**观感层**做了一次重构：数据层（双通道 BFS）保持原样，新增**光照内核**（亮度曲线 + 光照贴图 LUT）、**统一实体材质**、**渐变天空与大气**、**方向光与软阴影**、**彩色方块光**。目标是让完整档接近 Iris / OptiFine 一类光影包的观感——同一套光贯穿天空、地形、水与实体，而不是给旧管线叠特效。

## 双通道体素光照（数据层，未改动）

每格存 0-15 两级光，打包在 `chunk.light` 的一个字节里（高 4 位天光、低 4 位方块光）：

| 通道 | 光源 | 衰减规则 | 玩家可见效果 |
|---|---|---|---|
| 天光 sky | 直射天空（露天格 = 15） | 每经 1 级不透明度衰减 1；竖直向下穿过透明格**无衰减**（15 级光柱直达洞底） | 影柱、洞口明暗渐变、夜间整体变暗 |
| 方块光 block | `def.light >= 13` 的光源方块（火把/荧石/岩浆/红石灯等，共 18 种） | 六向逐格衰减 1 | 火把照亮 14 格、洞穴可照明、夜晚岸边光斑 |

不透明度 `op >= 15` 的实体方块截断两条通道；发光方块所在格直接写入自身 `light` 值。方块不透明度与 `light` 定义见 [Blocks](Blocks)。

## BFS 传播与区块初始化

`LightEngine.initChunkLight(chunk)` 在区块就绪时全量初始化光照（由 `World._finalizeChunk` 收尾调用，调用顺序勿变）：

| 步骤 | 行为 |
|---|---|
| 天光列播种 | 自上而下逐列累计：`op >= 15` 截零；`cur === 15 && op === 0` 的直射柱不衰减；否则 `cur = max(0, cur - 1 - op)` |
| 光源播种 | `def.light >= 13` 的格写入方块光并入队（彩色档同时写色号，见下文） |
| 邻居边界导入 | 四邻已初始化时，双向检查边界光照价差，只把差 ≥2 的格入队（入较高一侧） |
| 双通道泛洪 | `_flood` 从队列 BFS 把光推开 |

关键性能设计（勿回退）：**只把"光照价差 ≥2"的格入队 BFS**。露天 15 级直射柱的值即终值，横向传播只可能发生在"同 y 相邻两格光照差 ≥2"处（洞口/悬崖/水缘）。旧版全量入队 5 万+格曾致 `initChunkLight` 约 48ms/块（跨区块行走卡顿的主犯），价差版入队量降约一个数量级。

无天光维度（[下界](Nether)/[末地](The-End)）整块填充 `dimDef.light.ambientSky` 恒定环境天光，跳过列播种、邻居导入与天光 BFS；方块光通道照常——荧石/岩浆仍是照明主源。

## setBlock 增量更新

`World.setBlock`（唯一方块写入入口）写方块后调用 `LightEngine.onBlockChanged(gx, gy, gz, oldId, newId)`，按场景分路：

| 场景 | 天光通道 | 方块光通道 |
|---|---|---|
| 放置遮挡物（op 升高） | `_remove(0, …)` 清旧光域，含向下 15 光柱的消除 | 清格内传播光 |
| 放置光源（`newDef.light >= 13`） | — | 写入 `light` 值（与色号）+ `_flood` |
| 挖开（op 降低） | `_reseedColumn` 重播种该列直射天光 + 6 邻居 `_flood` 横向流入 | 清格后由 6 邻居重新流入 |
| 移除/更换光源 | — | `_remove(1, …)` 清其整个光域 |

两个核心算法：

- **双队列移除 `_remove(channel, sx, sy, sz, startLevel)`**：第一队列从源头出发，把"亮度 < 当前级"（由本格传播而来）的格清零并继续深入；遇到"亮度 ≥ 当前级"的格（有其他更强来源）记入第二队列作为前沿；清完后把前沿重新 `_flood`，保证其他光源的光域无损。天光向下 15 光柱（下方格值与本格相等且透明）按"本格直供"一并移除。
- **列重播种 `_reseedColumn(gx, gz)`**：挖开方块后自上而下重算该列直射天光，与存量逐格比较——变亮的入泛洪队列、变暗的走 `_remove`，随后 6 邻居横向流入。

这就是"影柱随挖放实时变化"的实现：挖开地表 → 列重播种出 15 级光柱；放置方块 → 移除队列消柱 + 前沿重泛洪。

## 光照内核：LightingModel + Lightmap（Build 59 R1）

旧的完整档用一条线性式子 `lv = max(sun*sky*day, torch*block)` 再把结果抬底，15 级量化直接进着色器——暗部没有层次、受光与背光拉不开。B59 把"级别 → 线性光色"抽成**唯一真相**：

| 模块 | 职责 |
|---|---|
| `src/render/light/LightingModel.js` | 纯函数（不依赖 three / DOM，node 可测）：天光曲线 `skyLevelCurve`、方块光曲线 `blockLevelCurve`、`evaluate()`（片元公式的 JS 镜像）、`GFX_TIERS` 档位能力表 |
| `src/render/light/Lightmap.js` | 把曲线烘成两张 **16×16 RGBA8** `DataTexture`（`skyLut` / `blockLut`）；内容只取决于曲线常量，模块加载时构建一次，切档/换昼夜/改亮度都**不需重建** |
| `src/render/VoxelLight.js` | `lutLevel()` 按顶点插值出的**分数级别**采样 `(clamp(l,0,1)*15+0.5)/16`，LinearFilter 负责级间插值 |

曲线口径：

| 项 | 公式/常量 | 效果 |
|---|---|---|
| 天光 | vanilla 型 `l/(4-3l)`（`SKY_CURVE_MIX = 1.0`） | 中段压暗，受光面与背光面拉开对比 |
| 方块光 | `l^1.15 × 1.25`（钳 0..1） | 火把光池近处更亮、远处梯度更缓（旧版 2~3 格陡降） |

**为什么必须走纹理而不能逐顶点算**：逐顶点算会把曲线冻进网格，改曲线就得重建所有区块；LUT 让曲线与顶点数据解耦。

档位由 `uLightMode` 分支：`1` = 新光模（完整档），`0` = 旧线性管线（关闭/基础档，**逐字节不变**，实测 off 档天空区 mean|Δ|=0.000）。粒子与掉落物在 CPU 侧调用同一 `evaluate()`，不再有第四套公式。

### 档位能力表 GFX_TIERS

所有增强的门控从 `LightingModel.GFX_TIERS` 派生，新增效果只改这一处：

| 能力 | off | basic | full |
|---|---|---|---|
| `lightmap` 曲线光模 | ✗ | ✗ | ✓ |
| `waterFx` 水面反射 | ✗ | ✓ | ✓ |
| `cloudShadow` 云影 | ✗ | ✓ | ✓ |
| `atmosphere` 渐变天空 + 地平线雾 + 高度雾 | ✗ | ✗ | ✓ |
| `shadows` / `coloredLight` / `bloom` / `godRays` / `planarReflection` | ✗ | ✗ | ✓ |

## 实体统一材质（Build 59 R2）

旧实现里地形走 GLSL `max()`、实体走 Lambert + 场景 Ambient + emissive 染色——同格火把下，方块、怪、手、粒子是四种亮度，夜间手持物近乎全黑。B59 让实体接入同一套光：

- `src/render/light/EntityMaterial.js` = `MeshBasicMaterial` + 统一注入：同格 lightmap × 面向系数 + 太阳 N·L × 阴影 + 受击/燃烧 emissive 通道。**Lambert 已从 `src/` 全部退场**（套件有绊线）。
- 接入 `MobManager`、`PlayerSkin`（base + overlay 双材质）、`LocalPlayerModel`、`FirstPersonHand`（手臂 + 二层袖子）、`HeldItemMesh`、`DropMesh` 等 7 处。
- `entityLight.js` 降级为采样器：只按同档公式取样写 uniform，不再改颜色/emissive。
- **两个坑**：`Material.copy()` 不复制 `onBeforeCompile`，克隆必须走 `cloneEntityMaterial()`；方块手持物模板的 `material` 是**六面数组**，克隆/写 uniform 要判 `Array.isArray`。
- 实测夜/火把下实体与同格地形亮度差 **< 3%**（阈值 5%）。

低档也跟随同档地形公式（关闭/基础档线性、完整档曲线），保证"同档内实体与地形一致"——用户 2026-12-01 拍板，实体特例不受 off 档逐字节红线保护。

## 天空渐变与大气（Build 59 R3）

旧的天空球是纯色、雾色直接复制天空色，晨昏必然"整屏同色灰"。现在：

| 项 | 做法 |
|---|---|
| 天空 | `src/render/SkyGradient.js`：`SKY_STOPS` 11 锚点双色表（天顶 / 地平线，纯数据 + `sampleSkyStops` 插值）+ ShaderMaterial；仰角曲线 `pow(up, 1.25)` 让地平线暖带更宽；太阳方向宽晕（pow 5）+ 紧核（pow 32） |
| 平色路径 | `uMode = 0` 与旧纯色球逐像素一致——关闭/基础档与下界/末地/天域这类固定天色维度全走它 |
| 雾 | 颜色取**地平线色**（天空与雾连续）；高度雾替换 `<fog_fragment>`（低处 ×1.35 / 山巅 ×0.55），`uFogHeight=0` 时逐字等价原生式 |
| 实测 | 晨昏地平线 R−B +9.6（07:00）/ +46.1（17:30）；正午天顶↔地平线亮度差 9.6%；过曝率 0.06% |

## 方向光与软阴影（Build 59 R4；B61 修背光面）

完整档有统一方向光模型，太阳与月亮各一路 N·L（受光提亮 0.16 / 0.10、背光压暗 0.42 / 0.26），地形与实体**系数同源**，且不再依赖阴影开关——关掉阴影也有立体感。旧式（关闭/基础档）保留"仅阴影开启时压暗"的写法。

软阴影走 PCSS 式：**5 点 blocker 搜索**（未遮挡面只付 5 次采样）→ 半影随"接收面到遮挡物距离"放大 → **3×3 自适应 PCF**。近处接触影锐、远处长影边缘软。月光阴影复用同一 shadow 相机，夜间切到 `-sunDir`，强度 0.32（日光 0.5）。

**B61 背光面条纹修复**：旧版对背光面也查 shadow map，而阴影图在该处是方块顶面阶梯、接收面与遮挡物只隔 0.6~1 格，判定在阈值附近逐 texel 抖动 → 雪墙等近白表面上出现水平斑马纹。修法是给阴影计算加**朝向门控**：

```glsl
vec3 shadowL = sunD.y >= 0.0 ? sunD : -sunD;   // 白天太阳 / 夜间月亮
if (uShadowOn > 0.5 && receiveShadow && vVoxelLight.x > 0.01 && dot(nrmW, shadowL) > 0.0) { … }
```

用 `sunD` 直接判会让夜间月光阴影整体失效（夜间 `sunD.y<0`，被月光照亮的面 `dot(n, sunD) < 0`），所以必须取"当前有效光源方向"。实体材质同源门控。

按需渲染：反射只在"水面在视锥内"时渲（视线朝上快判 + 水面包围球视锥测试，3 帧缓存）；反射 pass 实测 130 calls / 535k tris，水面出画整趟省掉。

## 彩色方块光（Build 60）

B59 的方块光是单一暖色（`uTorchTint`），火把、海晶灯、岩浆在夜里都是同一种琥珀色。B60 加入 16 色号调色板：

```
方块注册名 → BlockLightColor.colorIndexOf(def) → 色号 0..15（只有 def.light>=13 才染色）
     ↓ LightEngine 播种时同时写入 Chunk.lightColor（Uint8Array 65536，懒分配）
BFS 与亮度同步传播（色相随亮度走、不随距离衰减；同强度多源竞争按调色板近似混合）
     ↓ World.getBlockLightColor()
ChunkMesh → 顶点属性 aBlockColor（Uint8×3 normalized），四角只对有色格求均值并重新归一化
     ↓ VoxelLight: blkTint = mix(uTorchTint, vBlockColor, uColoredLight)
```

| 约定 | 说明 |
|---|---|
| 色号 0 | 「未染色」，调色板第 0 项与 `uTorchTint` 同值 `(1.00, 0.82, 0.58)`——关闭彩色时与 B59 逐位一致 |
| 归一化 | 每色 `max(r,g,b)=1`：染色只改色相，不改总亮度（亮度仍由 light 通道决定） |
| 调色板 | 火把 1 / 荧石·炉火·红石灯 2 / 岩浆 3 / 红石火把 4 / 海晶灯 5 / 下界门 6 / 天域门 7 / 末地门·水晶·折跃门 8 / 信标·航标 9 / 原初坛·潮心坛 10 / 天域坛·星髓 11，余为预留 |
| 完整档专属 | `GFX_TIERS.coloredLight` 只有 full 为真；off/basic 恒 0 且颜色数组永不分配 |
| 开关 | 设置 →「彩色方块光」；关闭时 `World.setColoredLight(false)` 释放数组；再打开会对已有区块**重跑 `initChunkLight`**（色号与亮度在同一次 BFS 里产生） |
| 贪心合并 | 颜色参与合并判据（`recs.col[i] === recs.col[j]`），否则合并后色相错 |

实测（封闭房间、夜晚、天花板左海晶灯右火把）：海晶灯侧 R−B **−25.9**、火把侧 **+42.3**；关彩色时 +11.2 / +35.6，左右平均亮度 158 → 158（染色不改总亮度）。

## 平滑光照与 AO

网格顶点在 `src/render/ChunkMesh.js`（`ChunkMeshBuilder`）构建时逐顶点采样光照：每顶点取面外相邻层的 side1/side2/corner 三格。

| 项 | 值/行为 |
|---|---|
| 开关 | `RenderQuality = { smoothLighting: true, aoEnabled: true }`（ChunkMesh.js 导出，设置面板写入 `game.settings.smoothLighting`） |
| 平滑光照 | 四角取邻格光均值 → 明暗渐变；完整档把均值交给 LUT 曲线，低档仍走线性式 |
| AO | 4 档遮蔽 0-3，乘子 `AO_CURVE = [1.0, 0.8, 0.62, 0.45]`（两侧+对角全遮蔽最暗） |
| 面向系数 | `FACE_LIGHT` 顶面 1.0 最亮、底面 0.5 最暗、X 侧 0.7、Z 侧 0.85；顶点色 = 面向系数 × AO |
| 对角线翻转 | AO 各向异性时翻转四边形对角线（绕向不变），避免暗色斜纹 |

**约束：`RenderQuality`（平滑光照/AO）切换后必须 `world.markAllDirty()`**——网格在后续帧分批重建后才生效，`src/ui/VideoSettings.js` 已按此接线。

## 昼夜变化只改 Shader Uniform

昼夜、天气与所有视觉档位共用一套着色器：uniform 挂在 `src/render/VoxelLight.js` 的 `VoxelLightUniforms`（`uTime/uSunDir/uSunColor/uSkyColor/uDayLight/uMinLight/uTorchTint/uCloudShadow/uReflOn/uReflMap/uTexMatrix/`，B59 新增 `uLightMode/uSkyLut/uBlockLut/uShadowSoft/uColoredLight/uFogHeight` 等），`Game.update` 每帧写值。**着色器只编译一次，昼夜更替只改 uniform，不重建网格**——这也是设置切档零卡顿的基础。两个注入器分工：

| 注入器 | 作用面 |
|---|---|
| `applyVoxelLight` | solid 材质（体素光 + 方向光 + 阴影 + 云影 + 高度雾） |
| `applyVoxelLightWater` | water 材质（云影 + 菲涅尔 + 太阳月亮高光 + 方块光倒影 + 波纹 + 深度色 + RT 反射） |

## 水体观感（Build 59 R5）

- **水深吸收色**：网格构建期 `ChunkMesh._waterDepthAt` 从水面格向下数连续水格（上限 24），按 `WATER_DEPTH_TINT` 取乘子写进**既有顶点色通道**（零新增顶点属性）——浅水亮青、深水暗蓝。实测浅/深亮度差 31.6%。
- **波纹法线**：三组不同频率/相位的滚动波叠加，振幅随视角 `mix(0.030, 0.075, 1-ndv)`——正视平缓、掠射起伏明显。
- **反射分层**：菲涅尔 `pow(1-ndv, 3)`，反射强度 `mix(0.30, 0.86, fresnel)`；有 RT 时顶面采真场景倒影（波纹扰动采样 + 越界回退天空色）。
- 太阳/月亮高光与方块光暖色倒影保留（夜晚岸边火把在水面拉出暖色光斑）。

## 设计约束（贡献者必读）

- **光照纯客户端视觉**：不进存档（见 [Save-Formats](Save-Formats)）、不进联机协议（见 [Network-Protocol](Network-Protocol)）；各端靠相同方块状态重建。新增光照相关字段不得写入这两条链路。
- **曲线只有一个来源**：`LightingModel.js`。`Lightmap.js` / `Game.js` 里不得出现第二份 `4 - 3 *` 公式（套件有绊线）；实体、粒子、掉落物一律走 `evaluate()` 或同一 lightmap。
- 新增视觉效果一律挂共享 uniform（编译一次、切档只写值），禁止为切档/昼夜触发网格重建或 `markAllDirty`。
- **关闭/基础档红线**：`uLightMode = 0` 的 else 分支必须逐字保留旧表达式；新效果用 `GFX_TIERS` 能力表门控，别在 shader 里散落 `if (full)`。
- GLSL 里引用的每个 `uXxx` 都必须在同一段 shader 源里有 `uniform` 声明——`uFogHeight` 曾只进 uniform 表忘了声明，导致片元编译失败、整个 solid/water 网格消失，而 node 套件与 `window.onerror` 都看不见（three 只打 `console.error`）；`build59-sky-atmos` 现有绊线。**GLSL 双下划线开头的标识符是保留字**，用它命名会让 fragment 编译失败、整屏黑。
- 区块光照初始化与邻居导入只入"价差 ≥2"的格，勿回退全量入队（会复活跨区块行走卡顿）。
- shader replace 链不得对同一锚点重复调用 `#include <common>`（第二次会插在第一次结果之前，声明顺序错误导致编译失败；合并为单次拼接）。
- 光源方块的 light 面顶点微抬依赖 `build()` 作用域内的 `yOff` 常量，删除会因含发光方块区块重建抛 `ReferenceError` 断裂 rAF 链（表象为画面永久冻结且时间不走）。
- 改色调映射前先读 B60 R3 的实测结论：ACES 的正午天顶饱和度（0.240）高于 Khronos Neutral（0.138）与 AgX（0.064），换曲线只会更灰；要加深天空蓝度请改 `SkyGradient.SKY_STOPS` 或太阳光晕强度。

## 相关页面

[架构总览](Architecture-Overview) · [渲染管线](Rendering-Pipeline)（网格构建与 uniform 注入链路） · [画面与光影设置](Graphics)（玩家视角的三档与开关） · [方块](Blocks) · [洞穴](Caves) · [世界生成](World-Generation)（`initChunkLight` 的调用时机） · [存档格式](Save-Formats) · [网络协议](Network-Protocol) · [已知坑](Known-Pitfalls)

> 素材来源：project-mc/docs/agent-notes/rendering-lighting.md（B59 光照重构全节、B60 彩色方块光、B61 背光面阴影、B64 交叉面）；docs/archives/render-lighting-plan-b59.md、plan-b60.md、plan-b61.md；src/render/light/LightingModel.js、Lightmap.js、EntityMaterial.js、src/core/BlockLightColor.js、src/render/SkyGradient.js、VoxelLight.js、ChunkMesh.js、SunShadow.js、src/core/LightEngine.js；tests/build59-lighting-model / build59-entity-light / build59-sky-atmos / build59-shadow / build59-water-lightcolor / build60-light-color / build60-light-color-mesh / build61-shadow-backface 实跑输出；GitHub Releases beta-build-59 ~ 61
