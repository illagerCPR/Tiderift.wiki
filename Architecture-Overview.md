# 架构总览

本页面向贡献开发者，描述 Tiderift 的总体架构：客户端如何组织、联机服务器承担什么、哪些横向约定必须遵守。玩法层面见 [Home](Home)，联机使用见 [Multiplayer-Guide](Multiplayer-Guide)，服务器内部细节见 [Server-Internals](Server-Internals)。

## 总体模型：thin-host + 各端自跑

Tiderift 是纯前端体素游戏（Vite 5 + Three.js 0.160），单机与联机共用同一套客户端代码。联机采用**轻量主机（thin-host）+ 各端自跑**模型：

- **服务器不是游戏权威，只是"账本 + 广播总线"**。Node 服务器（`server/`）只做：房间/玩家管理（多房间隔离）、seed 与 biomeScale 的唯一来源（host 决定）、方块/容器（箱子）/掉落物账本的 last-write-wins 仲裁、昼夜时间权威、消息广播与转发、世界落盘与玩家档案存储。
- **Build 34–36 的两处扩张**：①**房间共享账本**（游记标记 / 航路进度 / 赛道与成绩 / 共享蓝图 / 遗迹）——这是"服务器清洗并重算权威字段"的定点写账本，不是方块仲裁；②**服务器固定节拍权威**（Build 36 的漏斗搬运与熔炉烧炼，`flowSweep` 200ms）——物品流第一次由服务器持续模拟，客户端联机时只显示、不自行搬运。两处都守住"不把客户端本地世界当权威"的边界。
- **每个客户端本地确定性自模拟**：拿到相同 seed 后自行生成世界、自跑物理/AI/红石，对本地世界完全自洽（能单机运行）。网络只同步"本地产生的外部可见状态"增量，并接收"别人产生的状态"。

```
              ┌──────────────────────────────────┐
              │    Node 房间服务器 (server/)      │
              │  · 房间/玩家管理（多房间隔离）     │
              │  · seed / biomeScale 唯一来源     │
              │  · 方块/容器/掉落物账本仲裁        │
              │  · 昼夜时间权威                   │
              │  · 消息广播/转发 + 世界落盘        │
              └────────────────┬─────────────────┘
               WebSocket /ws (ws://主机IP:3001)
       ┌─────────────────────┴──────────────────────┐
       ▼                                            ▼
┌────────────────┐                          ┌────────────────┐
│   客户端 A      │    同 seed，各自生成      │   客户端 B      │
│   Game 实例     │◄──── 地形完全一致 ──────►│   Game 实例     │
│   本地物理/AI   │     只同步修改增量        │   本地物理/AI   │
│   setBlock→上报 │                          │   setBlock→上报 │
│   渲染远端玩家   │                          │   渲染远端玩家   │
└────────────────┘                          └────────────────┘
```

### 为什么不选权威服务器（选型记录）

| 方案 | 思路 | 结论 |
|---|---|---|
| A. 权威服务器 | 世界/物理/AI 全在 Node，客户端只发输入 | 否决：`Game.update()` 与 DOM/Three.js 紧耦合，等价于把核心逻辑重写一遍到服务端，工作量与风险最大 |
| B. WebRTC P2P | 浏览器直连，无服务器 | 否决：信令握手/仲裁麻烦，且仍需要一个协调节点，对局域网收益低 |
| **C. 轻量主机 + 各端自跑（选用）** | Node 服务器做房间管理 + 方块仲裁 + 玩家中继；各客户端同 seed 自行生成世界、自跑本地物理/AI，只同步增量 | 改动可控、可渐进 |

## 三个"架构红利"

联机模型之所以可行，依赖客户端架构中三个既有事实（docs/agent-notes/multiplayer.md §2.2）：

| # | 红利 | 内容 | 联机意义 |
|---|---|---|---|
| 1 | 确定性世界生成 | `TerrainGenerator(seed)` 用 SimplexNoise + LCG 伪随机，全流程无 `Math.random` | 客户端只需拿到 `seed` 即可本地生成世界，网络只同步"修改增量"，地形零协议传输 |
| 2 | `setBlock` 唯一写入入口 | 在 `World.setBlock` 挂回调即可截获所有方块变更（挖掘/放置/活塞/TNT 全覆盖） | 天然的网络上报 hook 点 |
| 3 | `modifiedBlocks` 现成增量格式 | `"x,y,z" -> id` 增量表随每次写方块维护 | 与网络消息格式天然一致 |

## 客户端模块地图（`src/`）

| 目录/文件 | 职责 |
|---|---|
| `src/main.js` | 入口：创建单个 `Game` 实例 + `MenuScreen` + `NetworkManager`，`window.game` 全局暴露 |
| `src/version.js` | 版本常量（`BUILD` / `VERSION_LABEL`，主界面与 HUD 左下角引用） |
| `src/i18n/` | 本地化核心（`t` / `setLocale` / `onLocaleChange`）、10 语言包 `locales/`（简中为零字典原文）、方块/物品/怪物名称 11 语字典 `names.js`（Alpha Build 5 起） |
| `src/player/` | `Game`（中枢与主循环，每帧驱动物理/怪物/红石/方块/UI，约 3000 行）、`Player`、`Controls`、`Physics`（含水中上岸助推）、`Inventory`、`Raycast`（含共享球体射线 `raySphereHit`）、`constants.js`（移动常量集中）、`PhenomenaView`（潮候表现与观测，Build 37）、`SoulView`（灵魂出窍的相机位姿，B41）、`TntSystem`（点燃态/引信/爆炸结算，B48）、`IndustrySystem`（潮工单机 tick 与交互，B51）、`MagicSystem`（施法 / 弹道 / 缓降 / 回响 HUD，B51）、`ProgressSystem`（教程 / 成就事件上报与 0.5s 轮询，B58）；**域门面**（Build 32 轮 8 起）：`Summoning`（召唤）、`GlideWind`（滑翔/风）、`Endgame`（终局）、`Projectiles`（弹射物）、`Beacon`（信标）、`PortalSystem`（传送门）、`Placement`（放置/容器/漏斗与熔炉 tick）、`AetherFinale`（天域终局/复潮）、`InteractionController`（点击消费协议） |
| `src/world/` | 地形生成（SimplexNoise、`TerrainGenerator`）、生物群系；`structures/` 下 `tide_sluice` / `ember_circuit` / `frame_rack` 三种机关房（Build 35） |
| `src/blocks/` `src/items/` | 方块/物品定义 + SVG 程序化纹理（模块顶层执行注册，属副作用导入，见下文 Worker 一节） |
| `src/core/` | `World`、`Chunk`、`RedstoneSystem`、`Crafting`、`SaveSystem`、`LightEngine`、`Settings`、`BlockRegistry`/`ItemRegistry`、`FluidSim`（流体模拟）、`AirSupply`（氧气/溺水纯函数，Build 30）、`ModifiedBlocks`（账本与分桶索引）、`Portals`、`ItemCategories`；**New Horizon 新增的纯数据/纯函数模块**：`Journal`（游记，B34）、`Waymarks`（航路，B34）、`RaceTracks`/`RaceRun`（赛道与计时，B34）、`Blueprints`（蓝图与 RLE，B35）、`Ruins`（机关推导与判定，B35）、`HopperFlow`（搬运纯算法，B36）、`FurnaceTick`/`Smelting`（烧炼权威 tick，B36）、`Phenomena`（现象时间推导，B37）；**额外内容批次（B51–B56）**：`ExtraContent`（清单规范化 / 归属元数据 / 门控判定，`src/content/` 另有 `industry/defs.js` 与 `magic/defs.js` 两张单点真值表）、`Industry`（拓扑分量 / 供需效率 / 锅炉与机器推进，纯算法）、`Magic`（回响钳制 / 施法五关 / 落点裁剪 / 生命周期表）；**光照批次（B59–B60）**：`BlockLightColor`（16 色号调色板与方块名映射）；**手感与表现批次新增**：`DebugInfo`（F3 调试屏纯逻辑：朝向/区块/时钟/行组装，B49）、`Explosion`（爆炸衰减与免疫纯数学，B48）、`SaveTransfer`（`.tidersave` gzip 信封与净化，B43）；**手册批次（B58）**：`Tutorial`（12 章定义与条件求值）、`Achievements`（19 项成就表）、`ProgressState`（进度对象与净化；B62 追加 `locked` 冻结位）、`NoticeQueue`（横幅队列纯逻辑） |
| `src/render/` | `Renderer`、`ChunkMesh`、`Sky`、`SVGTextures`、粒子/后处理/手持物/主菜单全景/远端快捷栏、`BlockIcon`（方块图标统一入口）；`GhostPreview`（蓝图幽灵预览，B35）、`fpHandPose`（第一人称手部姿态纯数学，B44）；**光照批次（B59）**：`SkyGradient`（天顶/地平线双色渐变与光晕）、`light/LightingModel`（亮度曲线 / 光色 / `GFX_TIERS` 档位能力表，纯函数 node 可测）、`light/Lightmap`（16×16 LUT 纹理）、`light/EntityMaterial`（统一实体材质，替换全部 Lambert）；Build 39 起 `ChunkMesh` 含实体方块贪心合并（`aUvTile` 图集平铺）与 B60 的顶点色号/水深色，Build 49 起 `Renderer` 提供 `resetStats()` / `stats` 整帧渲染统计 |
| `src/entity/` | `Mob`、`MobManager`、`RemotePlayer`（远端玩家）、`WitherAI`/`DragonAI`（Boss AI）、`PlayerSkin`（双层皮肤与六面 UV）；**`src/entity/anim/`（B44–B47）**：`HumanoidAnimator`（玩家动作器）、`MobRig`/`MobAnimator`（怪物骨架与六种体型模板）、`YawTurn`（转身限速）、`DeathPose`（类原版侧倒）、`Emotes`（六种表情与权重包络，B63）；`mobNavigation`（敌对生物局部寻路纯逻辑：列分类 / 三采样 / 轴向绕行，B57） |
| `src/audio/` | `AudioEngine`（WebAudio 程序化合成音效/BGM/怪物语音，模块级单例，零音频资产） |
| `src/workers/` | `TerrainWorker`(+`TerrainWorkerClient`)、`MeshWorker`(+`MeshWorkerClient`)——地形生成与网格构建下沉 Worker 线程 |
| `src/ui/` | `MenuScreen`、`HUD`、`Hotbar`、`InventoryScreen`、`ChatBox`、`VideoSettings`、`CommandPanel`、`ChestScreen` 等；New Horizon 新增 `JournalScreen`、`WaymarkScreen`、`RaceScreen`/`RaceHud`、`BlueprintScreen`、`FurnaceScreen`（B34–B36）；**B38–B49 新增**：`PlayerListScreen`（Tab 玩家列表，B38）、`DebugScreen`（F3 调试屏，B49）、`slotBackdrop`（槽位底纹单一入口，B45）；**B51–B56 新增**：`ExtraContentScreen`（世界创建前的模块选择，B51）、`MachineScreen`（潮工机器界面：槽位/配方/供需/进度/停转原因，B52）；**B58 新增**：`GuideScreen`（手册：教程 / 成就两页，`H` 键）、`NoticeBanner`（右上角解锁横幅，队列在 `core/NoticeQueue`）；**B62–B63**：`CommandPanel` 的「教程与成就」卡、`EmoteScreen`（`O` 键表情窗口）、`direction.js`（RTL 唯一收口点：`applyLocaleDirection` / `anchorToSide` / `pinLtr` / `autoDirection`）、`escapeHtml.js`（Build 65 统一的 HTML 转义出口） |
| `src/net/` | `NetworkManager`（联机客户端网络层，含各房间账本的 pending 缓存与 `onWorldStarted` 冲掉时序）、`playerColor`（玩家配色） |

## 服务器模块地图（`server/`）

| 文件 | 职责 |
|---|---|
| `server/index.mjs` | 入口：http 管理面板 + WebSocket `/ws`，多房间管理 + `/api` 接口；Build 50 起同源托管客户端 `dist/`（`GET /`）、管理面板固定在 `/admin`，静态兜底排在 `/api/*` 之后 |
| `server/room.js` | 房间：玩家集合、方块/容器/熔炉账本、掉落物账本、消息路由、世界恢复、踢人/清掉落物、玩家档案校验、房间共享账本（游记/航路/赛道/蓝图/遗迹） |
| `server/store.js` | 世界落盘 + 快照备份（`server/world/<房间名>.json`）、玩家档案读写、坏档归档 `corrupt/`（详见 [Save-Formats](Save-Formats)） |
| `server/flow.js` / `server/furnace.js` | Build 36：漏斗搬运与熔炉烧炼的服务端薄壳（id 镜像表 + 共享纯函数再导出，见 [Server-Internals](Server-Internals)） |
| `server/industry.js` / `server/magic.js` | Build 51：潮工与魔法的服务端薄壳——方块/法术 id 镜像表、归属查表、施法形状与频率硬约束、冷却记账、PvP 封顶，算法与客户端共用同一份纯函数 |
| `server/config.js` | 服务器配置（默认值 + 读写 `server/config.json`，面板改配置即生效并持久化） |
| `server/stats.js` | Build 38：每房间消息/字节速率（每秒一点、60 点环形、空房回收，仅内存） |
| `server/ratelimit.js` | 令牌桶限速（**八个连接级档**，含 `misc` 兜底档 + 皮肤代理按 IP 限频，共九项；热生效） |
| `server/protocol.js` | 消息类型常量（**92** 个）与 `PROTOCOL_VERSION = 2`（浏览器与服务器共用，见 [Network-Protocol](Network-Protocol)） |
| `server/admin.html` | 服务器管理面板页面（房间/玩家/配置/世界/白名单/账号管理/重置遗迹） |
| `server/client-sim.mjs` | 双端验证模拟客户端（Build 65 起移出 Docker 运行镜像） |
| `server/tests/*.mjs` + `server/tests/run-all-tests.sh` | **6** 个服务端域套件（2 纯 node + 4 联机）与 CI 同款一键跑批入口（另有 `tests/` **16** 个客户端套件：10 领域 + 6 独立/元，见 [Testing-Guide](Testing-Guide)） |

## 关键横向约定

### 1. 单一方块写入入口 `World.setBlock`

- `World.setBlock` 是**唯一**方块修改入口，挖掘/放置/TNT 爆炸/活塞全覆盖；所有调用方（含怪物 AI 破坏、红石）都必须走它。
- 写方块同时维护 `this.modifiedBlocks`（`"x,y,z" -> id` 增量表）并驱动体素光增量更新（见 [Lighting-Engine](Lighting-Engine)）。
- 联机时：本地发起的修改统一经 `setBlock` 上报服务器；远端落地走 `applyRemoteBlock` 路径，并带 **`_applyingRemote` 防回环标志**——远端落地会再次触发 `setBlock`，若不区分"本地发起"与"远端落地"会造成回环重发。**目标区块未加载时走 `World.recordBlockChange`（Build 66）**：只写修改账本与漏斗/收割机/工业派生索引，不 `ensureChunk` 同步生成地形，区块加载时按账本补齐。
- 新增任何"会改方块"的功能前，先确认它走的是 `setBlock` 而不是直接改 `Chunk` 数组。

### 2. 新建型资源的生命周期：`start()` 创建 / `_disposeWorld()` 销毁

- `Game.start()`（新建/读档/换维/联机重启都走它）会**重建所有"新建型"子系统**：`TerrainWorker`、粒子系统、`CommandPanel`、`ChestScreen` 等 UI 均在 `start()` 中创建。
- 对应的 `_disposeWorld()` 负责统一销毁：`TerrainWorker` 在首行 `dispose()` terminate，粒子系统 dispose GPU 资源，新建型 UI `el.remove()` 并移除挂在 `document` 上的监听器。
- **跨存档残留 = 内存泄漏或事件串档**（如监听器引用未移除）。新增子系统一律照此惯例：`start()` 里创建、`_disposeWorld()` 里销毁，不依赖构造/析构时序。
- **玩家每局状态复位（Build 65）**：`Player` 是跨存档共享实例，`Game.start()` 在装入存档/新世界前调用 `Player.resetForWorld()`（生命/饱食/经验/效果/冲量/视角/蹲伏），随后由读档与 `setMode` 覆写；新增的每局状态字段要同时进 `resetForWorld`。

### 3. Game.js 域门面委托（Build 32 轮 8 起）

- `Game` 不再直接实现各玩法的分支逻辑，而是按域拆为**门面对象**（构造时注入 `game` 引用）：召唤 `Summoning`、滑翔/风 `GlideWind`、终局 `Endgame`、弹射物 `Projectiles`、信标 `Beacon`、传送门 `PortalSystem`、放置/容器 `Placement`、天域终局/复潮 `AetherFinale`，鼠标输入统一经 `InteractionController`（点击消费协议显式化）。Game.js 由 3785 行收敛到 2321 行。
- 迁移以**行为回归网**为前提：`tests/game-behavior.mjs`（node 级，假环境 `tests/lib/game-env.mjs`）先用行为钉子锁住可观察行为，再逐域搬迁；新增 Game 级行为应补对应的行为钉子而非直接堆进 `Game`。

### 4. 服务器固定节拍权威（Build 36 起）

Build 36 引入本项目**第一次由服务器持续模拟物品流**，与既有"客户端改 → 服务器广播"的容器路径并存：

| 方面 | 约定 |
|---|---|
| 决策 | 搬运与烧炼的算法是**纯函数**（`HopperFlow.tickHopperFlow` / `FurnaceTick`），客户端与服务端**共用同一份实现**，不写第二套 |
| 执行 | `server/index.mjs` 的 `flowSweep` 每 200ms 遍历房间推进；单机由 `Placement` 用同一纯函数推进 |
| 客户端 | 联机时 `Placement` 的漏斗/熔炉推进方法**首行早退**——客户端只显示服务器结果，绝不本地转移 |
| 分界 | 容器被漏斗管理时（本格是漏斗，或最近 1 秒内被搬运写过）服务器**拒绝客户端改写**并回 `container_deny` 回滚；熔炉则是 last-write-wins（玩家必须能给炉子塞燃料） |
| 索引 | 漏斗索引是**纯派生**（按方块账本维护），不写进快照；熔炉账本随快照落盘并在恢复后按方块账本剪一遍 |
| 配置 | `flowEnabled` / `flowIntervalMs` 热生效；漏改 `DEFAULTS`/`RANGES`/`loadConfig`/`applyConfig`/面板表单任一处都只剩代码兜底 |

> 这条边界是 B36 的核心：**"谁在模拟"必须在协议层可知**——客户端不能因为本地也有一份算法就自行推进，否则两条路径会互相覆盖。

### 5. 额外内容的归属闸门（Build 51 起）

「工业 / 魔法」两个可选模块横跨方块、物品、配方、结构生成、物理 tick 与网络六个面，它们的**唯一开关是世界清单**（`World.extraContent`，冻结对象），而不是任何模块级「当前世界配置」：

| 约定 | 内容 |
|---|---|
| 注册永远全量 | 方块/物品/配方/结构定义在任何世界里都注册，数字 ID 一律尾部追加；开关只决定「生成 / 获取 / 放置 / 交互 / 模拟 / 网络」是否启用。**绝不按开关条件注册**（否则 ID 会漂移、旧存档全错位） |
| 清单显式传递 | `World` 构造时把同一份清单写进生成器（结构闸口与 Worker 同源）；换维重建与存档读出都必须**显式透传**，漏传会悄悄变成双关 |
| 五道闸 | 注册 / 获取（创造栏、配方查询、合成与烧炼）/ 放置与交互 / 生成（`StructureManager.typeActive`）/ 模拟与网络（tick 早退、服务器拒绝写入并回滚） |
| fail-closed | 归属写错内容 ID 的定义**永不启用**（不会被意外放行）；清单缺失 = 双关、未知 schema = 拒绝，不静默降级 |
| 单点真值表 | 工业数值只在 `content/industry/defs.js`、法术数值只在 `content/magic/defs.js`；界面、算法与服务器都从这两张表读，**不要写第二份数字** |

### 6. 外部输入的边界（Build 65–66）

外部输入分四道关，细节见[安全与加固](Security)：

| 关 | 位置 | 约定 |
|---|---|---|
| 协议 | `src/net/netMessage.js` + `NetworkManager` / `room.js` | 坐标/ID/形状逐项校验（整数、x/z ±3000 万、y ∈ [0, CHUNK_HEIGHT)、id 0..255 且已注册）；服务端消息解析单点 `parseServerMessage` |
| 界面 | `src/ui/escapeHtml.js` | 所有把外部字符串拼进 HTML 的地方必须先转义（LAN 状态/存档槽/导入对话框/启动错误/tooltip） |
| 存档 | `src/core/SaveTransfer.js` | 32MB 解压上限 + 逐类重建式净化（潜影盒 27 槽、红石/游记/航标/遗迹/赛道/蓝图），危险键不进对象；`localStorage` 不可用按空槽处理 |
| 服务器入口 | `server/index.mjs` | WS 帧/连接/未握手帧上限、Origin 校验、管理 API 同源与 `application/json` 校验（体 ≤64 KiB）、过期口令只能自助续期/注销；房间名/昵称清洗与文件名单射 |

## 部署形态（Build 50）

同一份服务器代码有两种入口，但**默认路径与测试基线不变**：

| 形态 | 客户端由谁提供 | 服务器数据位置 | 主要约束 |
|---|---|---|---|
| 源码开发 / 自建 | Vite 5173 与手工 `npm run build`；未构建时 `/` 回退管理面板 | `server/world/` + `server/config.json` | 本页所述客户端/服务器分进程形态 |
| Docker 一体化镜像 | 服务器同源提供构建后的 `dist/`（`GET /`），管理面板固定在 `/admin` | 挂载卷 `/data/world/` + `/data/config.json`（由 `TIDERIFT_DATA_DIR` 推导） | 单端口 3001、非 root、不内置 TLS，`ws://` 尚未支持 `wss://` |

- `HAS_STATIC` 在进程启动时求值一次；静态兜底必须排在 `/api/*` 之后，路径经 `path.resolve` 前缀校验防目录穿越。
- 前端与服务器仍共享 `server/protocol.js` 等纯模块；镜像的 builder 阶段要拷协议文件，runtime 阶段要完整拷 `src/`（服务器直接 import 这些纯逻辑）。
- Docker 不改变 thin-host 权威边界，也不引入新的协议消息；详见 [Docker 一体化部署](Docker-Deployment)。

## 相关页面
| 主题 | 页面 |
|---|---|
| 确定性世界生成与联机根基 | [Deterministic-Worldgen](Deterministic-Worldgen) |
| 存档格式（单机/联机） | [Save-Formats](Save-Formats) |
| 网络协议消息 | [Network-Protocol](Network-Protocol) |
| 服务器内部实现 | [Server-Internals](Server-Internals) |
| 联机已知限制 | [Multiplayer-Limitations](Multiplayer-Limitations) |
| 体素光照 / 渲染 | [Lighting-Engine](Lighting-Engine) / [Rendering-Pipeline](Rendering-Pipeline) |
| 开发与测试流程 | [Dev-Workflow](Dev-Workflow) / [Testing-Guide](Testing-Guide) |

> 素材来源：README §项目结构、§架构要点、§局域网联机、§Docker 部署；docs/agent-notes/multiplayer.md §2.1-2.2、§3；docs/agent-notes/ui.md（CubeWorld 改造节、新建型 UI 惯例、B62/B63 主界面与 RTL、B65 escapeHtml）；docs/agent-notes/progression.md（B58 新建型 ProgressSystem / GuideScreen / NoticeBanner、B62 进度锁）；docs/agent-notes/rendering-animation.md（B59 光模/天空/实体材质、B60 彩色光、B63 表情）；docs/agent-notes/gameplay.md（B62 蹲伏）、docs/agent-notes/world.md（T5 批次备忘与全景）、docs/agent-notes/infrastructure.md（B50 Docker、B57/B64 流水线）；Dockerfile、docker-compose.yml、server/index.mjs、src/net/lanStatus.js、src/entity/PlayerSkin.js；docs/archives/extra-content-design.md、docs/archives/build-plans.md、docs/archives/narrative-design.md；src/ 与 server/ 源码实测（Game.js 约 3000 行、MSG **92**、套件 **16+6 = 22**、55,724 断言）；docs/agent-notes/extra-content.md（B51–B56 归属五道闸与两条主线的分层）
