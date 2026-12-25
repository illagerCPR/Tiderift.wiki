# 服务器内部

本文面向贡献开发者，剖析 `server/` 目录的内部实现：各文件职责、`Room` 对象结构、落盘与配置、限速器、管理接口与启动/回归流程。协议消息本身见 [Network-Protocol](Network-Protocol)，对外使用见 [Server-Hosting](Server-Hosting) 与 [Admin-Panel](Admin-Panel)。

## server/ 文件职责总表

| 文件/目录 | 职责 |
|---|---|
| `index.mjs` | 入口：`node:http` 监听（默认 3001，`PORT` 环境变量可覆盖）+ WebSocket upgrade（路径 `/ws`，Build 65 起带帧/连接数/未握手帧上限与 Origin 校验）+ 多房间生命周期（`Map<房间名, Room>`，空房即时回收）+ 白名单/聊天命令/换房 + `/api/*` 管理接口（同源与 JSON 校验、体上限 64 KiB）+ `/api/skin/:用户名` Mojang 皮肤代理 + 心跳与各类 sweep 定时器；Build 50 同时同源托管客户端 `dist/`（静态兜底在 `/api/*` 之后） |
| `room.js` | `Room` 类：玩家集合、维度化方块/容器/熔炉账本、掉落物账本、消息路由与仲裁、世界恢复、踢人/清掉落物、皮肤账本（`playerSkins`）、复潮/终局状态、**房间共享账本**（游记标记/航路/赛道/蓝图/遗迹）、**会话级队伍**（`teams`，不进快照）、漏斗索引（派生） |
| `flow.js` | Build 36 F-1：漏斗搬运的服务端薄壳——导出 `HOPPER_FACING_BY_ID`（217~220）与 `CONTAINER_BLOCK_IDS` 镜像表，并再导出客户端同一份纯函数 `tickHopperFlow` |
| `furnace.js` | Build 36 F-2：熔炉 id → 朝向/点燃态镜像表（`FURNACE_ID_INFO`）与 `furnaceInfoOf`，供服务器对齐点燃态方块 |
| `industry.js` | Build 51 R3：潮工的服务端薄壳——方块 id → 机器种类镜像表（224–239，含 B52–B56 追加的切割机/离合闸/压力表/压印机）与 `industryAllowedIn(id, manifest)` 归属查表（普通潮工 = `['industry']`，联动 = 两个都要），共享纯函数 `Industry.js` 再导出 |
| `magic.js` | Build 51 R4：魔法的服务端薄壳——法术形状/频率硬约束（`sanitizeCast`：法术 ID 合法、方向归一化、起点 ≤12 格、落点跨度上限）、每玩家每法术独立冷却记账、`MAGIC_PVP_DAMAGE_CAP`（按烬矢满蓄 10 点封顶）、风压超载四重校验（双开关 → 目标机器 → 距离 → 该网络已过载 → 维度预算） |
| `store.js` | 世界落盘：默认 `server/world/<房间名>.json` 读写；设置 `TIDERIFT_DATA_DIR` 时改为 `<数据目录>/world/`。另有玩家档案、备份（快照/列表/修剪，按精确前缀匹配）、坏档归档 `corrupt/`；`roomFileName` 与内存房间名共用 `toWellFormedText` + 截断 40 口径（单射，Build 65/66） |
| `config.js` | 服务器配置：默认值 + 校验器 + 读写 `server/config.json`（`TIDERIFT_DATA_DIR` 存在时为 `<数据目录>/config.json`）；含 `flowEnabled` / `flowIntervalMs` |
| `ratelimit.js` | Idea-4C 消息速率限制：lazy-refill 令牌桶（**八个连接级档**：chat/block/state/join/skin/profile/ruin/**misc**，另加按 IP 的 `skinFetch`）；Build 65 起未归类 C2S 走 `misc` 兜底、显式豁免只剩 HELLO/WORLD_READY/PING/PONG/LEAVE_ROOM |
| `stats.js` | Build 38 L2：每房间消息/字节速率统计——每秒一点、每房 **60 点**定长环形（入向在 `ws.on('message')` 先记再解析，出向挂在 `Room.sendTo` 这个唯一漏斗），空房回收；仅供 `GET /api/stats` 与面板折线，**不进快照、不落盘** |
| `protocol.js` | 消息类型常量 `MSG` + 协议版本 `PROTOCOL_VERSION`（客户端浏览器与服务器共用，MSG **92** 个，`PROTOCOL_VERSION = 2`） |
| `admin.html` | 自包含管理面板页面（房间/玩家/配置/世界/账号/备份/重置遗迹） |
| `client-sim.mjs` | 模拟第二玩家客户端（临时联机验证工具，配合浏览器 host；Build 65 起不在 Docker 运行镜像内） |
| `tests/` | **6** 个域套件（Build 66）：`store.mjs` / `room-ledgers.mjs`（纯 node），`net-lifecycle.mjs` / `admin-security.mjs` / `gameplay-sync.mjs` / `extra-content.mjs`（联机）；旧 31 个 `test-*.mjs` 变成域套件内的 `isolated()` 分节并保留原断言；`server/tests/test-lib.mjs` 是共用库，`tests/lib/` 放 `server-paths.mjs` 与 `ws-track.mjs` |
| `tests/run-all-tests.sh` | 一键回归入口（Build 65 起从 `server/` 迁入 `server/tests/`；客户端纯 node 套件 → 服务器纯 node 套件 → 清状态 → 起服 → 联机套件 → 停服 → 自动清除测试世界与鉴权账号） |
| `world/` | 落盘目录：`<房间名>.json` 世界快照、`players/` 玩家档案、`backups/` 世界备份、`corrupt/` 坏档归档 |

## index.mjs：入口与连接生命周期

- `getRoom(name)` 惰性建房：名字第一次被引用时创建空 `Room`（世界尚未生成，`seed=null`）。
- 连接处理（`ws.on('message')`）按固定顺序分发：
  1. **传输层前置**（Build 65）：总连接 >256 直接 `1013` 关闭；未进房连接单帧 >4 KiB → `1009`、>8 帧 → `1008`；进房后 JSON 解析失败/缺 `t` 连续 20 帧 → `1008` 关闭；
  2. JSON 解析失败或无 `t` 直接丢弃（计数），`pong` → 刷新心跳存活标志（任何连接的 pong 都有效）；
  3. 未进房（`player=null`）时只接受 `hello`：分配自增 `id`、创建连接级限速器组、回 `welcome`（昵称先剥 C0/C1 控制字符再截 16 字符）；
  4. 限速钩子：`tierOf` 分档（显式豁免 HELLO/WORLD_READY/PING/PONG/LEAVE_ROOM，其余未归类落 `misc`）→ `allow()` 失败丢包并 `player.dropped[tier]++`；
  5. `create_room`/`join_room`：先过白名单（用 trimmed 房间名查名单），再 `addPlayer`（满员直接 `kicked`），成功后进入房间；
  6. `leave_room` / `switch_room` / `world_reset` / `profile_save` 各有专用分支；
  7. `chat` 以 `/` 开头 → 服务器聊天命令（`/rooms` `/seed` `/room` `/rebuild` `/help`，仅回给发起者）；
  8. 其余交给 `room.handle(player, msg)` 路由。
- 周期任务：`dropSweep`（10s 掉落物过期）、`profileSweep`（10s 档案脏刷盘）、`backupSweep`（60s 自动备份，`backupIntervalMinutes=0` 关闭）、`rateReportSweep`（10s 限速丢包聚合日志，WeakMap 增量快照防刷屏）、**`flowSweep`（200ms，Build 36）**——遍历房间依次推进漏斗搬运与熔炉烧炼（`tickFlow` / `tickFurnaces`，按 `flowIntervalMs` 门控、`flowEnabled===false` 整段短路）、**`statsTick`（1s，Build 38）**——把这一秒的流量差值压成一个点、清桶、剪到 60 点，并回收空房（判据 `roomIsActive` 与 `/api/stats` 过滤共用同一函数），随进程退出清理。
- **空房即时回收（Build 65）**：最后一人退房完成 `flushWorld` / `saveProfiles` 后由 `room.onEmpty` 从 `rooms` 删除并清 `lastBackupAt`；存档保留，下次同名房间从磁盘恢复。
- **连接拒绝**：协议版本不符或 Origin 被拒后连接置 `rejected`，关闭前忽略后续消息；被踢（`_kicked`）的玩家从房间分发面摘除。

### 静态站同源托管（Build 50）

镜像与生产部署下，同一个 Node 进程同时服务客户端静态文件、管理面板、API 与 WebSocket。实现约束集中在 `index.mjs`：

| 项 | 行为 |
|---|---|
| 静态根 | `process.env.TIDERIFT_STATIC_DIR`（未设置时回退 `<仓库根>/dist`）；启动时以 `index.html` 是否存在求值一次 `HAS_STATIC` |
| 路由顺序 | `/api/skin/*` → `/admin` → `/`（有客户端时）→ `/api/*` → 静态兜底 → 404。**静态兜底不能早于 `/api/*`**，否则会抢占接口 |
| `/admin` | 始终可用，不依赖 `HAS_STATIC`；管理面板健康检查也用它 |
| `/` | 有 `dist/index.html` 时返回客户端；源码本地未构建时回退到管理面板（开发基线，勿改） |
| 缓存 | `assets/*`（Vite 内容哈希）`public, max-age=31536000, immutable`；`index.html` 等 `no-cache` |
| 路径安全 | `path.resolve(STATIC_DIR, '.' + rel)` 后做带分隔符的前缀比较；`/../package.json`、URL 编码变体均 404 |
| 健康检查 | 容器探针请求 `/admin`。**不要用 `/api/status`**：配置管理账号后它会 401 |

静态文件请求只处理 GET/HEAD；目录穿越检查必须在读取文件之前完成。`HAS_STATIC` 只在进程启动求值意味着：容器构建产物必须在启动时就位，运行期间临时出现/消失不会被重新识别。

### stats.js：消息速率统计（Build 38 L2）

- **出向必须挂在 `Room.sendTo`**：那是房间流量的唯一漏斗（`broadcast` / `broadcastDim` 最终都经它）。挂在 `index.mjs` 的 `send()` 上会漏掉**所有**房间广播——那个函数只管握手与管理面板自己的发送。
- **入向先记再解析**：`ws.on('message')` 里在 `JSON.parse` 之前按 `raw.length` 记字节，畸形包同样占带宽，不该从统计里漏掉。
- **在线人数是即时量**：路由里现读 `rooms.get(name).players.size`，不要存进采样——1 秒一次采样，刚进房的玩家会被读到 0。
- **两条线各自归一**：面板折线蓝=消息/秒、橙=字节/秒，量级差两个数量级，共用 Y 轴会让消息线贴在底边。
- **只在内存**：不进 `roomSnapshot`、不落盘，关服即丢；`GET /api/stats` 对 viewer 放行，非 GET 仍由统一规则 403。
- 退出：SIGINT/SIGTERM 触发 `shutdown()` 全量保存房间与档案。
- **入口加固**（Build 31 批次一 S1/S4/S5 + Build 32 轮 5 S11/S12）：
  - **S1 永不崩服**：URL 解析移入 try（畸形 Host 请求回 400，此前在 try 外抛出 → unhandledRejection → 进程终止）；handler 顶层兜底任何未捕获异常回 500；进程级 `uncaughtException` / `unhandledRejection` 只记日志、不再走 Node 默认终止（单个畸形请求带不走全部房间与连接）；
  - **S4 房间名口径**：trim 后截断 40 字符，内存 key 与 `store.roomFileName` 落盘口径一致；
  - **S5 幽灵成员防线**：`createRoom`/`joinRoom` 登记前先 `leaveCurrentRoom`（与 switchRoom 同语义），同一玩家不会在两个房间同时登记；重复建房不再被夺 host；
  - **S11 协议版本校验**：`hello.version` 缺省按旧客户端放行（`welcome` 回 `legacy` 标记），版本不符回 `kicked` 并断开（见 [Network-Protocol](Network-Protocol)）；
  - **S12 心跳热生效**：自管理 setTimeout 链 + 200ms 轮询步长，每轮现读 `serverConfig.heartbeatMs`；连接关闭清理心跳定时器。

### Mojang 皮肤代理（Build 21）

- `GET /api/skin/:用户名`（**鉴权外**——玩家没有管理口令也可用；响应带 `Access-Control-Allow-Origin:*` 修跨端口 CORS）：三跳 `api.mojang.com` 用户名 → uuid → sessionserver textures → `textures.minecraft.net` PNG，返回 `{data, model, source:'mojang'}`；**5 分钟内存缓存**防限速；用户名 3-16 正则校验；每次拉取写入操作日志（`skin-fetch` 条目：IP + 用户名 + 结果）。
- **代理加固**（Build 32 轮 5 S7）：按**来源 IP** 限频（`rateLimits.skinFetch`，默认 30 次/分钟，超限回 429 + `Retry-After`）；拉取日志改 **10s 窗口按 IP 聚合**（同窗口只更新同一条目，汇总请求数/缓存命中/失败数与最近用户名，不再逐次新增行）——既保住「谁在拉皮肤」的审计能力，又防日志被刷爆。
- 浏览器直连 Mojang API 不可行（无 CORS 头），必须经服务器中转；客户端回退链：联机走连接中的服务器代理 → 单机本机 3001 → 第三方镜像 minotar（按 classic 渲染），均失败提示改用上传。

## room.js：Room 类

### 对象结构

| 字段 | 说明 |
|---|---|
| `players: Map<id, player>` | 在线玩家（含 `ws/name/pos/mode/health/...`、限速器 `rate`、丢包计数 `dropped`） |
| `dimensionBlocks / dimensionContainers: Map<dim, Map("x,y,z" -> ...)>` | M4 维度分桶账本，同坐标跨维互不干扰 |
| `drops: Map<dropId, entry>` | 掉落物账本（含 `dim/spawnedAt/owner?/ownerUntil?`），服务器重启从快照恢复 |
| `seed / biomeScale` | 世界种子与群系规模档位（`null`=未定） |
| `time / hostId / nextDropId / nextMobId` | 权威时间、房主、id 计数器 |
| `playerProfiles / _profilesDirty` | Idea-3C 玩家档案（内存 + 脏标记） |
| `playerSkins: Map<id, {data, model}>` | 皮肤账本（内存态：退房即删、重连重发，不进快照存档） |
| `aetherDusk / finale` | 复潮与终局状态（服务器权威**只进不退**，随房间快照落盘） |
| `journalMarkers / nextJournalMarkerId` | B34-A 房间共享游记标记（个人揭图不入账），上限 256，id 由服务器生成 |
| `waymarks` | B34-B 天域航路进度 `Map<"ax,az", {stage, byName}>`，上限 96，严格顺序 + 一次性 |
| `races / raceRecords` | B34-C 赛道定义与逐人最佳（成绩键 `id#rev#byId`），上限 24 / 240 |
| `blueprints` | B35-E 房间共享蓝图（服务端清洗后的权威对象），上限 24 |
| `ruins / ruinClaims` | B35-D 遗迹解开账本与全房一次性领取记录，上限 96 |
| `dimensionFurnaces` | B36-F2 熔炉账本 `Map<dim, Map("x,y,z" -> {input,fuel,output,burnTime,burnMax,cookTime})>`，上限跨维度合计 256 |
| `dimensionHoppers` | B36-F1 漏斗索引（**纯派生**：按方块账本维护，恢复时重建、不进快照），上限跨维度合计 64 |
| `extraContent` | B51 世界规则清单 `{schema:1, industry, magic}`（冻结）；首次 `create_room` 固定，`/room` 继承、`/rebuild` 保留；未知 schema 置 `extraBroken` 并**拒绝任何加入** |
| `dimensionIndustry` | B51 潮工账本 `Map<dim, Map("x,y,z" -> {slots, progress, ...})>`；只含槽位与进度，拓扑纯派生；跨维度合计每房间 **512** 个潮工方块、单网络 **128** 节点 |
| `overloads` | B56 风压超载账本 `Map<dim, Map("x,y,z" -> {left, rate})>`——**按被点的那一格记**，不自造网络 ID（拓扑每次方块变化都重建）；每维最多 8 条、不进快照 |

### 房间级参数：首次创建即固定

- `seed` 与 `biomeScale` 只在**首次开房**时从 `create_room` 取值（`if (this.seed === null)` / `if (this.biomeScale === null)` 守卫）：重复开房、加入、重启恢复均**不得覆盖**；房间从磁盘恢复后由首个加入者接管 host。
- 所有 `WORLD_INFO` 下发路径（`createRoom`/`joinRoom`/`resetWorld` 三出口）**必须携带** `seed`、`biomeScale`、`settings`，客户端据此重建一致世界。

### 关键方法

| 方法 | 行为 |
|---|---|
| `handle(player, msg)` | 消息路由 switch（`block_set`/`container_set`/掉落/怪物/红石/弹道/状态/PING 等） |
| `addPlayer` / `removePlayer` | 入房初始化（恒在主世界、生存初始状态）；退房广播 `player_leave` 并立即刷档案，host 缺位时按加入顺序移交 |
| `joinRoom` | 回放：`world_info` → 存量玩家 `player_join`（含 `selected/held/hotbar`）→ 同维度方块账本 `block_change` → 容器 `container_set` → 掉落物 `drop_spawn`（含归属锁剩余）→ 广播新人 → 下发 `player_profile` |
| `restore(snap)` | 重启恢复：seed/biomeScale/time/计数器/维度账本/掉落物（过期不恢复、归属锁过期自动失效）；旧平铺格式迁移进主世界桶 |
| `resetWorld` | 仅 host/op：新随机 seed + 清空方块/容器/掉落账本 + 时间复位，广播 `world_info(restart:true)` 并重放 `player_join` |
| `kickPlayer` / `clearDrops` | 管理踢出（先 `kicked` 再断开）/ 清空掉落物（广播 `drop_taken{by:0}`） |
| `isOperator` | host，或昵称在 `config.roomOps[房间名]` 名单内（gamemode/set_time/world_reset 三处鉴权，拒绝给系统聊天提示） |
| `settings()` | Idea-4A 房间开关 `config.roomSettings[房间名]`（缺省/缺字段 = 全开）；PvP 关 → `attack_player` 不结算，mobs 关 → 不分配 id |
| `onContainerSet` / `_isFlowManaged`（B36-F1） | 容器写入分支：该格是漏斗、或最近 1 秒内被搬运写过（`_flowHot` 热窗口）→ **拒绝客户端改写**并回 `container_deny` 权威内容；其余走原有 LWW |
| `trackHopperBlock` / `tickFlow`（B36-F1） | 方块变动时维护 `dimensionHoppers`；`tickFlow` 用共享纯函数推进，内容变化以 `container_set {by:0}` 按容器合并广播 |
| `onFurnaceSet` / `tickFurnaces` / `dropFurnaceAt`（B36-F2） | 熔炉内容 last-write-wins；服务器按 dt（钳到 1s）推进烧炼并广播进度；方块不再是熔炉时清账本并按权威散落 |
| `resetRuins`（B35-D） | op 入口：重置单处或全房遗迹账本与领取记录（管理面板按钮同源） |
| `tickIndustrySweep` / `onIndustryAction`（B51–B52） | 每 200ms 按维度推进潮工网络（`dt` 钳到 ≤1 秒，**不追赶离线生产**）；槽位变化即时广播、进度 500ms 节流、静置机器零消息；动作按槽位归属校验，`industry_open` 定向回权威状态与网络摘要 |
| `onBlockSet` / `onBlockSetBatch` 的潮工分支（B51–B53） | 关闭工业（或联动缺模块）时拒绝写入并回滚该格旧值 + 系统提示；`dropIndustryAt` 在每条方块消失路径上清账，漏一处就留幽灵机器 |
| `onMagicCast` / `onOverloadCast`（B51–B56） | 校验房间启用魔法与法术合法性后**只转发表现**给同维他人（不扣回响、不判伤害）；`gale_overload` 分流到双开关 → 目标机器 → 距离 → 网络未过载 → 维度预算的五重检查 |
| `onHopperFilter` / `onHarvestOutput`（B53） | 分拣漏斗过滤格单开消息（容器本体仍服务器独占）；收割产物由主机权威上报，服务器核对「该格是容器 + 旁边机器朝外开刀」后写权威账本 |

**多房间隔离与同名共享**：`index.mjs` 持 `Map<房间名, Room>`——同名房间共享同一世界（不同连接进同名房即同图），不同房间世界完全隔离互不可见；房间名即世界的持久化键。

## store.js：世界落盘

- 落盘布局：内存账本 + 磁盘快照。源码默认直接写 `server/world/<房间名>.json`；Build 50 起设置 `TIDERIFT_DATA_DIR` 时写 `<TIDERIFT_DATA_DIR>/world/<房间名>.json`（镜像中为 `/data/world/`）。方块/容器/掉落物变更即 `save()`，SIGINT 全量保存；重启后 `Room.restore` 恢复。方块/掉落物/时间会持久化，各端本地地形由种子确定性生成，落盘**不含**玩家背包/位置（玩家档案单独保存）。
- **原子落盘**（Build 31 批次一 S3）：先写同目录临时文件再 `rename` 替换——写入中途崩溃/掉电不会留下截断档（截断档 = 静默丢档）。
- **坏档归档**（Build 31 批次一 S2）：解析失败或形状非法（内层 entries/containers/drops 非数组）的快照移入 `server/world/corrupt/<原名>-<毫秒ts>.json` 保留现场并告警——既不让畸形档流进 `restore` 崩服，也不静默丢档；`Room.restore` 对内层账本逐项校验，坏项告警跳过。
- 快照结构（V2）：`{ name, seed, biomeScale, time, nextDropId, nextMobId, dimensionBlocks: {dim: [entries]}, dimensionContainers: {dim: [entries]}, dimensionFurnaces: {dim: [entries]}, drops: [...], journalMarkers: [...], nextJournalMarkerId, waymarks: [[键, {stage, byName}]], races: [...], raceRecords: [[键, ms, byName]], blueprints: [...], ruins: {键: {state, byName, at}}, ruinClaims: [[键, byId, byName, at]], savedAt }`；`roomSnapshot` 为 saveRoom 与备份导出共用，序列化**逐字段一致，勿分叉两套**。
- **对不完整房间对象鲁棒**：`roomSnapshot` 里每个账本都写成 `room.xxx ? [...] : []`——单测与备份导出可能只提供账本字段子集，直接 `map.values()` 会让整批服务端套件"断言全过但进程非 0"（B34-A/B 各踩过一次）。
- 文件名清洗：`roomFileName` 保留中文/字母/数字/连字符、其余替换 `_`、截断 40 字符；Build 66 起与内存 `normalizeRoomName` 共用 `toWellFormedText`（先截断再折叠孤立代理项）保持单射，避免两个孤儿代理房间名落到同一文件。
- 玩家档案独立目录 `server/world/players/<房间名>.players.json`（高频写与房间快照分离，避免写放大）。
- 备份（Idea-4B）：`backups/<房间名>-<毫秒ts>.json`；`listBackups` 按时间戳降序（最新在前），`pruneBackups` 只保留 `backupKeep` 份；管理接口优先用内存 `roomSnapshot` 直出（比磁盘新），不在内存时回读磁盘，都没有 → 404。

## config.js：配置读写与热改

| 配置项 | 默认值 | 说明 |
|---|---|---|
| `dropTtlMs` | 300000 | 掉落物过期毫秒（1s–1h） |
| `heartbeatMs` | 15000 | 心跳间隔（2s–60s），超时未收 pong 判掉线 |
| `maxPlayersPerRoom` | 10 | 单房间人数上限（1–64），超限拒绝入房 |
| `adminAccounts` | `[]` | 管理账号 ≤10 项 `{token,label,expires,role}`；空数组 = 不鉴权（局域网信任） |
| `roomWhitelist` / `roomOps` | `{}` | 房间白名单 / op 名单（≤32 房 × 16 名）；存 config 而非房间快照（与房间存档生命周期解耦） |
| `roomSettings` | `{}` | `{<房间名>: {pvp, mobs}}`，仅认 boolean，缺省 = 开 |
| `backupIntervalMinutes` / `backupKeep` | 0 / 10 | 自动备份间隔（0=关闭）/ 每房间保留份数 |
| `flowEnabled` / `flowIntervalMs` | `true` / `200` | Build 36：漏斗搬运总开关 / 搬运节拍毫秒（合法区间 **200–5000**，sweep 粒度即 200ms）；布尔开关只认 boolean，字符串脏值忽略 |
| `rateLimits` | `chat:30, block:900, state:1800, join:30, skin:30, profile:60, skinFetch:30, ruin:120` | 限速档位（次/分钟，0=不限制；Build 32 由三档扩为六档 + 皮肤代理按 IP 限频，Build 35 增 `ruin`，详见 [Network-Protocol](Network-Protocol)） |

- 配置路径：默认 `server/config.json`；Build 50 起设置 `TIDERIFT_DATA_DIR` 时读写 `<数据目录>/config.json`（镜像中 `/data/config.json`），与世界数据同卷持久化。
- 读取：`loadConfig()` 缺失/非法字段回退默认值；旧配置（仅 `adminToken`）自动迁移为 `default` 账号。写入：`applyConfig()` 校验合并（非法字段忽略），`saveConfig()` 落盘当前配置路径。
- **热改与重启持久**：管理面板 `POST /api/config` → `applyConfig` → 替换内存 config 对象 → 各模块活读（限速/掉落 TTL/心跳/房间开关即时生效），同时落盘，重启保留。
- 旧字段 `adminToken`/`adminTokenExpires` 是 `default` 账号的兼容接口，`applyConfig` 双向同步；口令**不回显**（接口返回与日志均掩码 `****`）。

## ratelimit.js：令牌桶与热改约束

- `RateLimiter(getLimit)`：lazy-refill 令牌桶——首次 `allow()` 才按当前限额灌满，此后按流逝时间补充（`limit/60000` 每毫秒），封顶为新容量；`limit<=0` 视为不限制。
- **热改上限的关键模式**：`getLimit` 是闭包，每次 `allow()` **现取** `config.rateLimits`——面板改配置即时生效，`tokens` 超过新容量会自动收敛，无需重建限速器。⚠️ 若在构造时把容量缓存成数值，热改会**静默失效**（不报错），这是防回退红线。
- `tierOf(msgType, MSG)` 认**八个连接级档**：`chat`（`CHAT`，含 `/` 命令）/ `block`（`BLOCK_SET` 与 `BLOCK_SET_BATCH`，批量按 1 条计）/ `state`（`PLAYER_STATE`）/ `join`（`CREATE_ROOM`/`JOIN_ROOM`/`SWITCH_ROOM`，Build 32）/ `skin`（`SKIN_SET`，Build 32）/ `profile`（`PROFILE_SAVE`，Build 32）/ `ruin`（`RUIN_STATE`/`RUIN_CLAIM`，Build 35）/ **`misc`（未归类 C2S 与未知类型的兜底，默认 300，Build 65）**；**显式豁免**只剩 `HELLO` / `WORLD_READY` / `PING` / `PONG` / `LEAVE_ROOM`（心跳与握手绝不丢）。皮肤代理的 `skinFetch` 档不走 `tierOf`，在 http 层按来源 IP 单独限频。
- **C2S 消息全集**登记在 `server/protocol.js` 的 `C2S_TYPES`（纯元数据，不上线）；`tests/net-tooling.mjs` 的 `server-transport-hardening` 分节逐项断言每个 C2S 类型都被归类或显式豁免，新增 C2S 必须同步登记。
- `createConnectionLimiters(config)` 按连接创建八档限速器组，挂在 `player.rate` 上；未进 `config` 白名单的档位由代码级 `TIER_FALLBACK` 兜底（`ruin: 120`、`misc: 300`），config 一旦收录同名键即以 config 为准。

## admin 面板与 /api 接口

- `http://<host>:3001/` 返回自包含 `admin.html`（3s 轮询 `/api/status` 刷新房间卡）。房间名/玩家名渲染经转义（Build 31 批次一修复面板 XSS）。
- **管理 API 守卫（Build 65 R8 / 66）**：带 `Origin` 的请求必须与 `Host` 同源（否则 403）；写请求带 `Content-Type` 时必须是 `application/json`（否则 415）；请求体上限 64 KiB（413）；非 JSON 对象 400；房间/玩家路由的畸形百分号编码返回 400；房间不存在返回 404（内存无房间时回读磁盘存档，尊重 `TIDERIFT_DATA_DIR`）。
- 鉴权中间件（`authState(req)`，返回 `{state, role}`，勿退化为字符串）：
  - 无账号配置 = 不鉴权（局域网信任）；有账号时校验 `Authorization: Bearer <token>`，未授权 **401**；
  - 口令过期 → `expired`：**仅放行 `POST /api/config` 的自助续期/注销**——只能续期当前账号自身（≤24h）或注销自身，不能替换账号列表、改角色/备注/他人过期时间或改其他配置（Build 65 R3）；其余 401 且错误注明「过期」；
  - `viewer` 角色非 GET 一律 **403**（该检查必须在各路由前）；备份导出为 **op 专属**（路由内显式判 `role !== 'op'`）。
- 主要接口：

| 接口 | 方法 | 用途 |
|---|---|---|
| `/api/status` | GET | 服务器/房间/玩家状态（含限速丢包 `dropped`、房间开关） |
| `/api/stats` | GET | Build 38 L2：每房间消息/字节速率（`{at, pointLimit, rooms:[{name, totals, points:[{t,inMsgs,outMsgs,inBytes,outBytes}]}]}`）；每秒一点、每房 60 点、空房不出现；viewer 可读 |
| `/api/config` | GET/POST | 读/写配置（POST 落盘 + 热生效） |
| `/api/whoami` | GET | 当前身份（`state/role`） |
| `/api/whitelist` | GET/POST | 房间白名单读写 |
| `/api/settings` | GET | 全部房间开关表（viewer 可读） |
| `/api/logs` | GET | 管理操作日志（内存环形缓冲 200 条，`logAdmin` 记录 config/broadcast/kick/clear-drops/delete-room/auth-fail/http-guard/ws-message 等） |
| `/api/tokens` `/api/tokens/rotate` `/api/tokens/revoke` | POST | 生成/轮换/撤销管理账号（明文仅创建/轮换响应返回一次；`id` = token 的 SHA-256 前 8 位，轮换后 id 变化） |
| `/api/broadcast` `/api/kick` | POST | 全房间系统广播 / 按玩家 id 踢出 |
| `/api/room/<名>/clear-drops` `/delete` | POST | 清掉落物 / 删房间（踢人 + 删磁盘存档 + 内存移除；Build 32 起连带删除玩家档案文件、全部备份与自动备份节流时间戳，同名重建不会「复活」旧档案） |
| `/api/room/<名>/players` | GET/DELETE | 玩家档案列表 / 清除指定昵称档案（防伪造覆盖） |
| `/api/room/<名>/settings` | POST | 改房间开关（只认 boolean 否则 400），落盘 + 向该房间热广播 `room_settings` |
| `/api/room/<名>/ruins` | GET/POST | Build 35：读/重置遗迹账本；POST 体 `{ key? }`，缺省重置全房，`viewer` 被全局 403 拦 |
| `/api/room/<名>/backup` | GET | 导出世界快照（op 专属；`Content-Disposition` 头只放 ASCII） |

## 世界内换房 / 重建（服务器侧）

| 操作 | 服务器行为 |
|---|---|
| `switch_room` | 保持 WebSocket 连接：目标房过白名单（不通过 → 游戏内聊天拒绝，**不踢线**）→ 满员拒绝并留在原房 → 从旧房移除、加入新房 → 回 `world_info(restart:true)`；目标房不存在时 `getRoom` 新建并由首个加入者成为 host |
| `world_reset`（`/rebuild`） | 仅 `isOperator`：`resetWorld()` 新随机 seed、清空方块/容器/掉落账本、时间复位、计数器复位 → 广播 `world_info(restart:true)` + 对每个玩家重放 `player_join`，各端保持连接重启本地世界 |

客户端收到 `restart` 后 `_ready=false` 缓存消息 → 用新 seed 重启本地世界 → `onWorldStarted()` 落地缓存，全程不断连接（换房/重建后背包按生存初始重置，各房间背包互不相通，见 [Multiplayer-Limitations](Multiplayer-Limitations)）。

## 启动与回归流程

- 手动启动：`node server/index.mjs`（或 `./start.sh server` / `./start.sh server-stop`）。
- `server/tests/run-all-tests.sh`（CI 同款入口，即 `npm test`；Build 65 起脚本从 `server/` 迁入 `server/tests/`）流程：
  1. 先跑 **16** 个客户端纯 node 套件（`tests/`，避免占用 3001 端口检查）；
  2. 再跑 **2** 个服务器纯 node 套件（`store`、`room-ledgers`）；
  3. 确认 3001 空闲（被占用直接报错退出）；
  4. **清状态**：`rm -rf server/world` + `rm -f server/config.json`（测试非幂等：遗留快照/账号会污染跑批）；
  5. `./start.sh server` 后台起服，轮询等待 3001 就绪（最多 10 秒）；
  6. 依次跑 **4** 个服务器联机套件（`net-lifecycle` → `admin-security` → `gameplay-sync` → `extra-content`；各段用 `isolated()` 隔离，段末 `ws-track.mjs` 关闭连接），任一失败累计；
  7. `./start.sh server-stop` 停服，汇总 `ALL PASS` / `FAILED`（退出码 1）；收尾清除测试世界与鉴权账号。

> 完整跑批 = **16 个客户端套件 + 6 个服务端域套件**（合计 **22**，Build 66 本地实跑全绿；客户端断言 54,648、服务端断言 1,076，共 **55,724**）。读者请以脚本数组与实跑输出为准；`npm test` 即 `bash server/tests/run-all-tests.sh`。

## 相关页面

[Network-Protocol](Network-Protocol) · [Architecture-Overview](Architecture-Overview) · [Admin-Panel](Admin-Panel) · [Server-Hosting](Server-Hosting) · [Testing-Guide](Testing-Guide) · [Dev-Workflow](Dev-Workflow) · [Known-Pitfalls](Known-Pitfalls) · [Save-Formats](Save-Formats) · [Deterministic-Worldgen](Deterministic-Worldgen)

> 素材来源：project-mc/server/index.mjs（static 托管 / 连接上限与 Origin 校验 / `flowSweep` / `statsTick` / `/api/stats` / `tickIndustrySweep`）、project-mc/server/room.js（队伍会话内存 / `sendTo` 单漏斗 / `extraContent` / `dimensionIndustry` / `overloads` / `onMagicCast` / 空房回收与坐标守卫）、project-mc/server/stats.js（60 点环形 / 空房回收）、project-mc/server/store.js（房间账本快照 / `toWellFormedText` / 文件名单射 / `TIDERIFT_DATA_DIR`）、project-mc/server/config.js（配置路径变量 / `misc` 限速）、project-mc/server/ratelimit.js（八连接级档 + `skinFetch` / 豁免表）、project-mc/server/protocol.js（92 常量 / `C2S_TYPES`）、project-mc/server/flow.js、project-mc/server/furnace.js、project-mc/server/industry.js、project-mc/server/magic.js、project-mc/server/tests/run-all-tests.sh（16 + 6）、project-mc/Dockerfile、project-mc/docker-compose.yml、project-mc/.github/workflows/docker.yml、project-mc/docs/agent-notes/infrastructure.md（B50 Docker）、project-mc/docs/agent-notes/multiplayer.md（B36 F-1/F-2、B38 L1/L2/L3、B48、B65/B66 加固）、project-mc/docs/agent-notes/extra-content.md（B51–B56 全六轮）、project-mc/docs/agent-notes/progression.md、project-mc/README.md（已知限制）；GitHub Releases alpha-build-18 / 21 / 22 / 23（皮肤代理 / skin-fetch 日志 / 跑批清理）、beta-build-31 / 32（S1–S13 加固与扩档）、beta-build-34 ~ 66（房间账本 / 自动化 / 速率统计 / 一体化镜像 / 额外内容 / 表情转发 / B65·B66 安全加固与测试归并）
