# 网络协议

本文面向贡献开发者，描述 Tiderift 局域网联机的通信协议：传输方式、全部消息类型、账本同步模型与限速/心跳机制。玩家侧的联机使用说明见 [Multiplayer-Guide](Multiplayer-Guide)，架设服务器的步骤见 [Server-Hosting](Server-Hosting)，服务器内部实现见 [Server-Internals](Server-Internals)。

## 传输与消息封装

- 传输层为 WebSocket（路径固定 `/ws`），全部消息为 JSON 文本帧。
- 消息统一封装为 `{ t: '<type>', ...fields }`，`t` 为消息类型字符串；类型常量集中在 `server/protocol.js` 的 `MSG` 表（客户端浏览器与服务器共用，共 **92** 个常量）。`PROTOCOL_VERSION` 自 Build 32 起为 **2**，Build 33–66 的新增字段与消息全部按"旧端忽略未知字段"的方式追加，未再升版本（Build 65–66 无新增消息，只做输入校验与传输上限）。Build 57–62 的教程 / 成就进度 / 蹲伏 / 表情 UI 是**零协议面**的本地展示层；Build 63 的 `emote` 是本批唯一新增消息（纯表现层，只广播表情 id，不升协议版本）。
- 连接建立后客户端首条消息必须是 `hello`，服务器回 `welcome`；之后才接受房间消息（`create_room` / `join_room` 等）。
- **协议版本协商**（Build 32）：`hello` 携带数字协议版本 `version`（`PROTOCOL_VERSION`，当前 **2**）。服务器校验：`version` 缺省按旧客户端放行并在 `welcome` 回 `legacy: true` 标记；版本号不一致则回 `kicked`（提示刷新页面）并断开，客户端停止自动重连。`welcome` 同时回 `protocol` 字段。Build 33 因新增重连握手消息把版本从 1 升至 2；**Build 34–37 只新增消息类型，不改变既有消息语义，协议版本保持 2**。
- `selfId` 由服务器分配（全连接递增整数）；S2C 广播一般带 `id` 标注来源玩家，客户端对 `id === selfId` 的消息通常忽略（本地已预测应用），`block_change` 除外（用于冲突校正）。
- **连接层上限（Build 65）**：WS 单帧 ≤ 1 MiB（`maxPayload`）；总连接 ≤ 256（超出 `1013` 关闭）；未 `hello` 的连接单帧 ≤ 4 KiB、最多 8 帧（超出 `1009` / `1008` 关闭）；进房后连续 20 帧 JSON 解析失败或缺 `t` → `1008` 关闭；每条消息处理包在 try/catch 内。浏览器握手带 `Origin` 时必须同主机或回环等价（`localhost`/`127.0.0.1`/`::1`），否则 `403`；无 `Origin` 的 Node/测试客户端放行。
- **服务端输入守卫（Build 66）**：方块/容器/漏斗/收割机/熔炉/工业/红石入口统一要求整数坐标、x/z 在 ±3000 万内、y ∈ `[0, CHUNK_HEIGHT)`；客户端 `isNetBlockPos` 用同一口径，非法项在两端都直接丢弃。房间名/文件名折叠孤立代理项，昵称剥 C0/C1 控制字符。
- **C2S 消息全集**登记在 `server/protocol.js` 的 `C2S_TYPES`（纯元数据，新增 C2S 必须同步登记）；限速回归逐项断言每个 C2S 类型被归类或显式豁免。

## 消息类型全表（与 `server/protocol.js` 对账）

> 载荷要点以源码（`server/index.mjs`、`server/room.js`、客户端 `src/net/NetworkManager.js`）为准；`protocol.js` 只有常量名，载荷语义来自设计文档 `docs/agent-notes/multiplayer.md` §5 与分阶段实现。设计文档 §5 中 `set_time`（写作 `t`）、`player_full`（写作 `slot,inventory?`）、`ping`（只写 `seq`）的字段名与现行源码不一致，下表一律按源码记录。

### 客户端 → 服务器（C2S）

| 消息名（`t`） | 载荷要点 | 触发场景 |
|---|---|---|
| `hello` | `name, version`（Build 32 起 `version` = 数字协议版本 `PROTOCOL_VERSION`，用于版本协商，见上文；昵称截断 16 字符）；Build 51 起另含可选 `extras: {schema, ids}` 声明客户端支持的额外内容模块 | 连接建立后首条 |
| `create_room` | `seed, mode, room?, biomeScale?, restart?, extraContent?`；`seed` 是世界种子的唯一来源；`extraContent`（Build 51）是建房草稿 `{schema, industry, magic}`，**只在首次创建时固定**，重复建房不覆盖 | 主菜单开房；换房到不存在房间时客户端自动走此分支 |
| `join_room` | `room?`（缺省 `default`；同名房间共享同一世界）；加入**已存在**房间时 `extraContent` 草稿被完全忽略（房间清单由建房者固定） | 加入指定房间 |
| `leave_room` | 无 | 主动退出（服务器移出房间并关闭连接） |
| `switch_room` | `room` | 世界内换房（保持连接，`/room <名>` 命令） |
| `world_reset` | 无 | 重建当前房间世界（仅 host/op 采纳，`/rebuild`） |
| `switch_dimension` | `dim, pos?`（`pos={x,z,portal}` 传送门落点，服务器不解释语义、原样回传本人） | 玩家穿过传送门请求换维度 |
| `block_set` | `x, y, z, id`（`id=0` 表示清除；范围 0–65535，坐标经 `safeInt` 清洗） | 本地挖掘/放置/爆炸产物上报 |
| `block_set_batch` | `changes`（方块改动数组，250ms 窗口内覆盖式合并） | Build 26 流体批量通道：host 权威流体模拟的连续改动批量上报，限速**按消息计不按格数** |
| `block_change_batch` | 同 `block_set_batch` 载荷（服务器合并后转发） | `block_set_batch` 的 S2C 广播，各端应用后与 host 收敛 |
| `container_set` | `x, y, z, items`（27 槽整箱数组） | 关闭箱子界面时整箱落账本 |
| `drop_spawn` | `x, y, z, name, count, data?`（`data` 为潜影盒内容，27 槽）+ `vx,vy,vz?` 可选初速（Q 丢弃沿视线抛出用，向后兼容） | 方块掉落/玩家丢弃物品上报 |
| `drop_taken` | `id` | 拾取掉落物请求 |
| `mob_spawn` | `type, x, y, z, tradeSeed?`（交易种子透传，服务器不解释） | host 端发现怪物生成时上报 |
| `mob_attack` | `id, damage, x, y, z`（位置供校正） | 玩家近战/箭矢命中怪物 |
| `mob_died` | `id` | 怪物死亡（掉落由击杀端产出上报） |
| `redstone_state` | `x, y, z, on` | lever/button 等红石源状态变化（低频） |
| `arrow_shot` | `x, y, z, dx, dy, dz`（初速；六个数值必须 `typeof number && isFinite`，否则脏包丢弃） | 射出箭矢 |
| `wither_skull` | 同 `arrow_shot` | 凋灵之首发射 |
| `player_state` | `x, y, z, yaw, pitch, onGround, flying, inWater, selected, held, mine`，可选 `rtt`（0–9999 整数，Build 38 L1）与 `sprint`（0/1，Build 44）（约 20Hz） | 每帧汇总的本机状态；`rtt` 只在取整值变化时附带，`sprint` 由远端用于步态选择 |
| `player_full` | `health, food, saturation, mode, selected, held, hotbar?`（9 槽快捷栏快照） | 加入/属性变更/重生后等低频全量 |
| `attack_player` | `targetId, damage` | 攻击另一玩家（PvP） |
| `player_died` | `x, y, z, drops[]`（先读背包再清空；最多产出 64 组） | 本地检测到死亡 |
| `respawn` | `x, y, z` | 重生（服务器据此更新该玩家位置） |
| `gamemode` | `mode`（`survival`/`creative`/`spectator`） | 切换游戏模式（仅 host/op 被采纳） |
| `profile_save` | `profile`（背包 V2 紧凑格式 + 位置/维度/状态） | 客户端每 15s 周期上报（观战期间也发） |
| `set_time` | `time`（0–1） | host/op 设定昼夜时间（`/time`） |
| `chat` | `text`（截断 120 字符；以 `/` 开头转交服务器命令处理，不进房间广播），可选 `ch`（`'room'` 缺省 / `'team'` / `'dm'`）与 `to`（`dm` 目标昵称）（Build 38 L3） | 聊天、私聊、队伍频道或命令 |
| `emote` | `id`（`wave` / `bow` / `cheer` / `dance` / `point` / `laugh`，Build 63） | 播放表情动作：服务器校验 id 属于 `Emotes.js` 白名单后向同维度他人广播；**纯表现层**，不进账本、不落盘 |
| `team_join` | `team`（Build 38 L3） | 加入同名队伍；不存在则以自己为队长新建（无邀请制） |
| `team_leave` | —— | 退出当前队伍（队长退出 = 解散） |
| `team_list` | —— | 请求全量队伍结构（回 `teams`） |
| `ping` | `seq, ts`（`ts=performance.now()`） | 客户端每 2s 的 RTT 直测 |
| `pong` | `seq`（不带 `ts`，与 RTT 探测区分） | 回应服务器心跳，防止被判定掉线 |
| `skin_set` | `data`（64×64 皮肤 PNG 的 dataURL，校验 `data:image/png;base64` 前缀 + 16KB 体积防线）、`model`（归一为 classic/slim） | 进房后（WELCOME 即发）；皮肤设置保存后实时重发 |
| `aether_state` / `finale_state` | 复潮开关 / 献证（锁首献者坐标）/ 听潮 `startTs` 等终局状态 | 复潮仪式、三潮之证献证、听潮仪式触发时上报（服务器权威**只进不退**） |
| `world_ready` | `recoveryId, dim`（Build 33 新增） | 断线重连恢复：客户端应用完目标维度权威快照后上报，等服务器 `world_resumed` 确认（恢复期间其余消息被门控） |
| `journal_marker` | `dim, x, y, z, label, color`（Build 34-A） | 分享一个个人游记标记到房间（**只有明确点"分享"才发**；揭图数据永不外发）。服务器清洗坐标/文本/颜色并生成 `id` 与 owner 字段 |
| `journal_marker_delete` | `id` | 删除共享标记（仅 owner 或房间 `operator`；越权静默拒绝，不回错误码） |
| `waymark_submit` | `key, stage`（`key` = 结构锚点 `"ax,az"`，`stage` = 1..3）（Build 34-B） | 提交天域旧航路的一个修复阶段（严格顺序 + 一次性；**收到本人回执后才扣材料**） |
| `race_save` | `id?, name, dim, mode, points:[{x,y,z}]`（Build 34-C） | 新建/编辑御风赛道；服务器分配修订号并重算归属 |
| `race_delete` | `id` | 删除赛道（创建者或 `operator`） |
| `race_record` | `id, revision, ms`（**必须是整数毫秒**） | 上报完赛用时；服务器只留更快的一条，修订号不符直接丢弃 |
| `ruin_state` | `key`（Build 35-D） | 上报本人解开了某处机关（判定在客户端；服务器只校验键合法性、维度一致与一次性） |
| `ruin_claim` | `key` | 领取机关房纪念奖励（**全房一次性**，先到者得） |
| `blueprint_save` | `blueprint:{id, name, size, palette, data}`（Build 35-E） | 分享建筑蓝图到房间；服务器重算维度/作者/修订号并清洗尺寸、体积与压缩串上限 |
| `blueprint_delete` | `id` | 删除共享蓝图（创建者或 `operator`） |
| `furnace_open` | `x, y, z`（Build 36-F2） | 打开熔炉时请求权威状态（只回本人一条） |
| `furnace_set` | `x, y, z, input, fuel, output` | 玩家改动熔炉三个内容槽；**进度字段一律以服务器为准**，客户端发什么都不采信 |
| `industry_action` | `x, y, z, op`（`insert` / `extract` / `signal` / `turn`）+ `slot?`（机器槽）与 `inv?`（背包槽）（Build 51–52） | 潮工机器投料/取物、离合闸拨杆与红石信号上报。服务器校验槽位归属，**不属于这台机器的槽位直接拒**（不回落到输出槽） |
| `industry_open` | `x, y, z`（Build 52） | 打开机器界面时请求权威状态与网络摘要；服务器**定向**回一条 `industry_state`（无 `res`，带 `net`），之后约每秒刷新 |
| `hopper_filter` | `x, y, z, name`（Build 53） | 设置分拣漏斗的过滤格（漏斗容器本体仍归服务器，`container_set` 对它继续整箱拒绝） |
| `harvest_output` | `x, y, z, name, count`（Build 53） | 收割机产物上报：服务器核对「该格是容器 + 旁边那台机器朝外开刀」后写权威账本并广播，装不下的部分转掉落物 |
| `magic_cast` | `spell, dim?, dx,dy,dz?, tx,ty,tz?`（Build 51–55） | 施法表现上报。服务器只做硬约束（房间启用魔法、法术 ID 合法、方向归一化、起点在本人附近 ≤12 格、每玩家每法术独立冷却、落点跨度 ≤22 格），**不扣回响、不判伤害**；`tx,ty,tz` 是折步落点（B54 可选字段，B56 起也承载风压超载的目标机器格） | 

### 服务器 → 客户端（S2C）

| 消息名（`t`） | 载荷要点 | 触发场景 |
|---|---|---|
| `welcome` | `selfId, players: []`（`players` 恒为空，进房后由 `player_join` 回放），Build 32 起另含 `protocol`（服务器协议版本）与 `legacy`（旧客户端未上报版本时为 true） | `hello` 回执 |
| `room_created` | `roomId` | 开房确认 |
| `world_info` | `seed, mode, time, hostId, room, restart, biomeScale, settings:{pvp,mobs}`，另含 `aetherDusk?` 与终局 `finale?` 状态快照（复潮/候潮/听潮）；`restart=true` 表示换房/重建，客户端保持连接重启本地世界 | 进房/换房/重建后下发 |
| `player_join` | 回放版含 `id, name, mode, pos, dim, selected, held, hotbar?`；他人加入时的简版广播仅 `id, name, mode, pos` | 新玩家进入 / 进房回放 / 重建后重放 |
| `player_leave` | `id, name` | 玩家离开/断线/被踢 |
| `block_change` | `x, y, z, id, by, d`（`d`=维度） | 方块仲裁后的同维度广播（服务器唯一权威） |
| `container_set` | `x, y, z, items, by, d` | 容器整箱广播（含进房/换维回放，`by=0`） |
| `drop_spawn` | `id, x, y, z, name, count, d, data?, owner?, ownerLock?`（`ownerLock`=归属锁剩余毫秒） | 掉落物生成广播（含发起者与回放） |
| `drop_taken` | `id, by, d?`（`by=0` 表示过期自然消失或管理清空） | 拾取/过期/清空掉落物广播 |
| `drop_deny` | `id, owner`（`owner=0` 表示账本中已不存在或跨维度） | 拾取请求被拒绝，客户端据此回滚 |
| `mob_spawn` | `id, type, x, y, z, d, tradeSeed?` | 怪物生成广播（含发起者，各端创建同一实体） |
| `mob_attack` | `id, fromId, damage, x, y, z` | 怪物受击广播（不含发起者） |
| `mob_died` | `id` | 怪物死亡广播（不含发起者） |
| `redstone_state` | `x, y, z, on, by` | 红石源状态广播（不含发起者） |
| `arrow_shot` | `id, x, y, z, dx, dy, dz`（`id`=射者 id，不含发起者） | 箭矢初速广播 |
| `wither_skull` | 同 `arrow_shot` | 凋灵之首广播 |
| `player_state` | `id` + 同 C2S 字段 + `ts`（服务器时间戳毫秒） | 高频状态转发（同维度，不含发起者） |
| `emote` | `id`（发起者）+ `emote`（表情 id） | 表情动作广播（同维度，不含发起者）；各端本地解算姿态 |
| `player_full` | `id, health, food, saturation, mode, selected, held, hotbar?` | 低频全量转发 |
| `attack_player` | `fromId, targetId, damage` | 服务器扣血后的互殴广播 |
| `player_died` | `id` | 玩家死亡广播 |
| `respawn` | `id, x, y, z, health, food` | 玩家重生广播 |
| `gamemode` | `id, mode` | 模式变更广播 |
| `player_dimension` | `id, dim, name, pos, selected, held` | 某玩家维度变更（发给全房间，含切换者本人） |
| `dimension_world` | `dim, blocks:[{x,y,z,id}], containers:[{x,y,z,items}], pos?` | 目标维度账本整体下发（仅发给换维者） |
| `player_profile` | `profile` | 进房后下发该昵称已有档案（仅发本人） |
| `room_settings` | `room, pvp, mobs` | 管理面板改动后向该房间在线玩家热广播 |
| `time` | `time` | host 设定时间后的昼夜广播 |
| `pong` | `seq, ts`（原样回显客户端探测的 `ts`） | RTT 探测回执 |
| `chat` | `from, fromId, text`（`fromId=0` 为系统提示），并回显可选 `ch` / `to`（Build 38 L3） | 聊天/系统提示广播；`team` 只发队友并含发送者回显，`dm` 发目标 + 发送者回显 |
| `teams` | `teams: [{leader, members: [{id, name}]}]`（Build 38 L3） | 进房与每次队伍变更后**全房**下发（上限 8 人/队） |
| `kicked` | `reason` | 管理踢出/房间满员（客户端停止自动重连并返回主菜单） |
| `skin_set` | `id, data, model` | 皮肤广播（不含发起者）；`joinRoom` 回放房内已有皮肤（除本人） |
| `aether_state` / `finale_state` | 服务器权威的复潮 / 终局状态（听潮 `startTs` 经服务器时钟重排） | 状态变更广播；随房间快照落盘，重连/重启不回退 |
| `colossus_slam` | `id?` + 落点坐标（不含发起者，各端本地结算伤害 + 击退 + 粒子） | 守誓巨像跳跃震地事件 |
| `world_resumed` | `recoveryId, dim`（Build 33 新增） | 重连恢复确认：服务端收到 `world_ready` 后回执，客户端据此重新开放联机状态收发 |
| `journal_marker_add` | `marker`（Build 34-A） | 共享标记入账后广播（**含分享者本人**，多端一致） |
| `journal_marker_removed` | `id, by` | 共享标记删除广播 |
| `journal_markers` | `markers: []` | 进房/重连全量下发房间共享标记（客户端在 `onWorldStarted()` 统一冲掉缓存） |
| `waymark_update` | `key, stage, byId, byName` | 航路阶段入账后广播（含提交者本人） |
| `waymark_deny` | `key, stage, current, reason` | 拒绝提交并回权威当前阶段（客户端据此**不扣材料**） |
| `waymarks` | `list:[[key, stage, byName], ...]` | 进房/重连全量下发航路进度 |
| `races` | `tracks:[...], records:[[key, ms, byName], ...]` | 进房/重连全量下发赛道与逐人最佳 |
| `race_update` | `track` | 赛道新增/编辑后广播（含保存者本人） |
| `race_removed` | `id` | 赛道删除广播 |
| `race_record_update` | `id, revision, byId, byName, ms` | 成绩入账广播（只广播更快的一条） |
| `race_deny` | `id, reason` | 保存/删除/上报被拒 |
| `ruin_state` | `ruins: {键: {state, byName, at}}`（与 C2S 同一条消息，S2C 为全量形态） | 进房/重连/op 重置后的**全量**下发（形状与 `Ruins.serialize()` 同构，客户端直接 `reset`） |
| `ruin_update` | `key, state:'solved', byId, byName, at` | 机关解开入账广播（含提交者本人，多端顺序一致） |
| `ruin_claimed` | `key, byId, byName, at` | 领取成功回执，**只发领取者本人** |
| `ruin_deny` | `key, reason`（`key`/`dim`/`rate`/`limit`/`locked`/`claimed`） | 上报/领取被拒 |
| `blueprints` | `blueprints: []` | 进房/重连全量下发房间共享蓝图 |
| `blueprint_update` | `blueprint` | 保存/编辑广播（含提交者） |
| `blueprint_removed` | `id` | 删除广播 |
| `blueprint_deny` | `id, reason` | 保存/删除被拒 |
| `container_deny` | `x, y, z, items, d, by:0`（Build 36-F1） | 该容器正被服务器漏斗搬运管理时，拒绝客户端改写并回**权威内容**，客户端据此回滚本地并把打开的箱子界面刷新为服务器内容 |
| `furnace_set` | `x, y, z, d, by, input, fuel, output, burnTime, burnMax, cookTime`（与 C2S 同名双向） | 熔炉内容或进度广播；内容变化即时发，进度按 **500ms** 节拍只同步正在烧的炉子 |
| `industry_state` | `x, y, z, d, kind, slots, progress, reason, net?`（Build 51–52） | 机器权威状态与网络摘要（`net` 含 supply/demand/efficiency/nodes/boilers/machines/cuts/overload）。动作回执带 `res` 只发发起者；`industry_open` 与约每秒刷新只发界面持有者；槽位变化即时广播，进度按 500ms 节流，**静置机器零消息** |
| `magic_effect` | `id, spell, x, y, z, dx, dy, dz?, x2, y2, z2?`（Build 51–55） | 施法表现广播（**只发给同维度其他玩家**，不含发起者）。远端只播弹道球与水汽/尘，不扣回响、不结算伤害；折步落点三点必须齐全且在 16→22 格内才透传，非法则整字段丢弃 |

## 账本与同步模型

服务器是唯一权威（轻量主机模型），核心账本都在 `Room` 对象上，各端本地世界通过广播收敛。

### 方块账本：last-write-wins

- 服务器主副本为维度分桶的 `Map("x,y,z" -> id)`；收到 `block_set` **直接覆盖**并同维度广播 `block_change`，不合并、不排队。
- **`id=0`（空气）显式入账**（Build 33 修复）：确定性地形上的空气修改与「该坐标没有账本项」是两回事——此前按删除处理，导致被挖方块在区块重载/晚加入/快照恢复时复活；现在 0 值照常写账本、随回放与落盘同步。
- 发送方本地已预测应用；若被他人后到写入覆盖，会再收到 `block_change` 覆盖回来。局域网信任场景可接受（见 [Multiplayer-Limitations](Multiplayer-Limitations)）。
- 远端落地同样写入**本地** `modifiedBlocks` 账本（Build 33 修复，`applyRemoteBlock` 不再跳过落账），本端区块卸载重载后远端修改仍在；`_applyingRemote` 防回环标志改 try/finally 兜底，方块/红石回调抛错也不会卡死在"应用远端"态。
- `id=0` 挖除方块时，同坐标的容器账本一并删除（内容散落由挖掘方 `drop_spawn` 上报）。
- **TNT 与爆炸（Build 48，不新增消息）**：点燃 = 把方块换成 `tnt_primed`，走普通 `block_set`；引信是**各端本地状态**（4.0 秒固定时长，误差 < 一帧）；一次爆炸要清上百格，`TntSystem` 期间置 `world._batchBlockWrites`，由既有 `block_set_batch`（250ms 合批）发出——逐条发会瞬间打满 `rateLimits.block = 900/min` 被服务器丢包。伤害各端本地结算（玩家各算自己、怪物与苦力怕同口径），不新增伤害广播。

### 容器账本：整箱 last-write-wins

- 箱子不做槽位级增量同步：客户端关闭箱子界面时 `container_set` 上报 **27 槽整箱**，服务器校验后整箱覆盖账本并同维度广播。
- 每槽经 `sanitizeStack` 清洗（`name` 截断、`count` 1–64、可选 `data`）；箱子未被动过时两端由确定性生成对齐，不回放。

### 掉落物账本：过期 + 归属锁 + 拒绝回滚

| 机制 | 规则 |
|---|---|
| 生成 | `drop_spawn` 由服务器分配唯一 `id` 入账本，同维度广播（含发起者）；潜影盒内容走可选 `data` 字段 |
| 过期 | 超过 `dropTtlMs`（默认 300000，即 5 分钟，面板可热改）由 10s sweep 清理，广播 `drop_taken{by:0}` |
| 归属锁 | 仅死亡掉落物携带 `owner/ownerUntil`（**3 秒**）；锁内非 owner 拾取被拒 |
| 拒绝 | 服务器回 `drop_deny` + 补发 `drop_spawn`（凭此重建实体）；账本中已不存在的 `drop_taken` **也回 deny**，防止两人同时拾取复制物品 |
| 回滚 | 客户端收到 `drop_deny` 后 `takePendingPickup(id)` 取拾取留档 + `Inventory.removeItems(name, count)` 回滚本地入包；另有本地预判拦截（锁内直接不拾取） |

### 怪物：事件同步（无状态同步）

服务器不跑怪物 AI、不记录怪物位置，只做三件事：`mob_spawn` 分配唯一 `id` 并同维度广播（各端据此创建同一实体）；`mob_attack` / `mob_died` 纯转发（不含发起者，发起端已本地结算）。同一只怪在各端独立跑 AI，位置允许轻微漂移，受击消息带 `x,y,z` 供校正；伤害由攻击端权威结算。mobs 开关关闭时服务器拒绝分配 id 并给发起者系统提示。

### 弹道：事件式同步（箭矢 / 凋灵之首 / 风弹）

`arrow_shot` / `wither_skull` 只广播**初速**，各端本地确定性积分（重力、寿命一致即视觉对齐）；不进任何账本，钉墙/消失各端本地处理。远端箭命中怪不结算伤害（伤害由射端走 `mob_attack`），只本地 despawn。守誓巨像的风弹复用 `wither_skull` 通道（payload 带 `k:'gale'`，青色弹、命中 6 伤 + 击退），跳跃震地则是独立事件 `colossus_slam`（不含发起者，各端本地结算）。

### 皮肤与终局状态（Build 14–21 新增）

- **皮肤**：`skin_set` 双向——客户端 WELCOME 即上报（`dataURL + model`，服务器校验前缀 + 16KB + 模型归一），服务器存**内存账本**（退房即删、重连重发，不进快照），广播不含发起者；`joinRoom` 回放房内已有皮肤。远端玩家按 skin 模档自动重建双臂几何。正版皮肤拉取走服务器代理 `GET /api/skin/:用户名`（见 [Server-Internals](Server-Internals)）。
- **复潮 / 终局**：`aether_state` / `finale_state` 服务器权威**只进不退**——献证锁首献者坐标、听潮 `startTs` 按服务器时钟重排（各端演出对齐）；状态随房间快照落盘，`WORLD_INFO` 在首次进房 / 换房 restart / 重连三处携带快照，客户端 `start` 落地（`WORLD_INFO` 先达时暂存）。

### 会话级数据：队伍与消息速率（Build 38）

这两类数据**不进任何快照、不落盘**，随连接消失：

| 数据 | 形态 | 生命周期 |
|---|---|---|
| 队伍 | `Room.teams: Map<队名, {leaderId, members:Set<id>}>` + `player.team` | 队名即组队标识（同名即同队、无邀请制）；上限 **8 人**；队长退出/退房 = **解散**（其余成员 `team` 一并清空并发系统提示）。重连 = 服务器侧新玩家对象 = 队伍自然清空 |
| 消息速率 | `server/stats.js` 每房 **60 个点**的定长环形（每秒一点：入/出条数 + 入/出字节） | 空房即回收；`GET /api/stats` 读取快照（viewer 角色可读） |

分流口径的三个易错点：`team` 只发队友但**必须含发送者回显**（否则自己看不到自己说的话）；`dm` 发目标 + 发送者回显，目标不在线回系统提示；客户端未识别的 `/` 输入**必须原样透传**（`/room` `/seed` `/rebuild` 是服务端命令，客户端吞掉就等于砍掉既有功能）。

### 维度化账本隔离

- 方块/容器账本按维度分桶（`dimensionBlocks` / `dimensionContainers`：`dim -> Map("x,y,z" -> ...)`），同坐标跨维度互不干扰。
- 方块/容器/掉落物/怪物/红石/弹道/`player_state` 等全部经 `broadcastDim` **只转发给同维度在线玩家**；跨维度拾取一律拒绝。
- 换维流程：`switch_dimension` → 全体广播 `player_dimension` → 向切换者下发 `dimension_world`（目标维度方块/容器账本全量）+ 同维度掉落物回放 + 同维度 `player_join` 回放。维度地形由种子确定性生成（见 [Dimensions-Portals](Dimensions-Portals)、[Deterministic-Worldgen](Deterministic-Worldgen)）。

### 额外内容清单：能力协商与房间权威（Build 51–56）

「工业 / 魔法」两个可选模块的清单**不是随时可切的设置，而是房间的世界规则**，因此它和 seed / biomeScale 走同一套生命周期：

| 环节 | 消息 / 字段 | 语义 |
|---|---|---|
| 能力声明 | `hello.extras = {schema, ids}` | 客户端支持的模块列表。**旧客户端不报**（缺 `extras`）= 只支持双关房间 |
| 建房草稿 | `create_room.extraContent` / `join_room.extraContent` | 首次创建时固定；**重复建房不覆盖**；加入已存在房间**完全忽略草稿**；隐式创建（加入不存在的房间）采用该请求的草稿 |
| 房间权威 | `world_info.extraContent` | 进房 / 换房 restart / 重连三处携带，客户端据此落地 |
| 拒绝 | `kicked` | 房间启用了客户端不支持的内容 → 踢出并**点名缺失模块**；双关房间旧客户端照常可进 |
| 房间操作 | `/room` 与 `/rebuild` | 换到新房间**继承当前房间清单**（不重置）；`/rebuild` 保留清单、只换种子 |
| 快照 | `store.roomSnapshot.extraContent` | 未知 schema 会让该房间**拒绝任何加入**（`extraBroken`，不静默降级） |

清单形状固定为 `{schema: 1, industry: boolean, magic: boolean}`，只认严格 `=== true`；缺字段 = 双关，未知 schema = 拒绝。**它是冻结对象**，换维重建与 `Game.start` 必须显式透传同一份，漏传会让换维后的世界悄悄变成双关。

### 房间共享账本（Build 34–36）

Build 34–35 的探索/建造内容共用同一套「房间权威账本」模板（`race_*` 是首个实现，`waymark_*` / `ruin_*` / `blueprint_*` / `journal_marker*` 照抄）：

| 环节 | 约定 |
|---|---|
| 写入 | 客户端发一条 C2S 意图（坐标/文本/阶段/成绩），**服务器清洗并重算权威字段**（id、owner、维度、作者、修订号）后再入账 |
| 广播 | 入账后向同房间广播一条 S2C（**含提交者本人**，保证多端顺序一致）；被拒时单独回 `*_deny` 并附原因 |
| 全量 | 进房 / 重连 / op 重置时用一条全量消息下发整张表（`journal_markers` / `waymarks` / `races` / `blueprints` / `ruin_state`） |
| 时序 | 全量消息通常紧跟 `WORLD_INFO` 到达，此时客户端可能仍在重建世界 → `NetworkManager` 先缓存（`_pendingXxx`），在 `onWorldStarted()` 统一冲掉 |
| 落盘 | 随房间快照写入 `server/world/<房间名>.json`；旧快照缺字段回落空表，坏项逐条跳过 |
| 限速 | 房间内写入令牌桶 **突发 20 + 每分钟补 10**（`allowXxxWrite`）；连接级另按档限速（见下） |

| 账本 | 键 | 上限 | 特殊语义 |
|---|---|---|---|
| 游记共享标记 `journalMarkers` | 服务端生成 `j-<n>` | 256 条（丢最旧） | **个人标记不入账**；只有点「分享」才上报；揭图数据永不外发 |
| 天域航路 `waymarks` | `"ax,az"` | 96 座 | 严格顺序 + 一次性；客户端收到本人回执才扣材料 |
| 御风赛道 `races` / `raceRecords` | 赛道 id / `id#rev#byId` | 24 条 / 240 条 | 编辑递增修订号并清旧成绩；成绩只留更快一条 |
| 共享蓝图 `blueprints` | 服务端分配 id | 24 张 | 服务器重算维度/作者/修订号；超限尺寸/体积/串长直接拒 |
| 遗迹 `ruins` / `ruinClaims` | `"维度\|类型\|锚点x\|锚点z"` | 96 处 | 解开单向；领取**全房一次性**（先到者得），op 可重置 |

### 断线重连：先恢复后开放（Build 33）

自动重连不再是「连上就收发」，而是**先恢复目标维度的权威状态、经握手确认后再开放联机收发**：

1. 重连后客户端重新 `hello` + `join_room`，进入恢复态（`isRecovering`）——期间除 `hello` / `join_room` / `world_ready` / `ping` / `pong` / `switch_room` / `leave_room` / `chat` 白名单外的消息一律门控不发；
2. 服务器按档案记录的位置维度下发该维度权威快照（账本回放 + 档案）；客户端**先应用快照**，再发 `world_ready {recoveryId, dim}`；
3. 服务器回 `world_resumed {recoveryId, dim}` 确认，客户端才重新开放全部联机状态收发。

**失效回放取消**：恢复途中发生换房、换维、再次断线或世界重建时，旧的恢复序列作废（`recoveryId` 对不上的迟到回执被丢弃），不会把过期快照应用进新世界。档案位置维度优先于其他来源；`world_info` 的 `restart` 路径（换房/重建）不走该握手。

## 玩家档案（Idea-3C）

| 环节 | 行为 |
|---|---|
| 上报 | 客户端每 15s 发 `profile_save {profile}`（背包 V2 格式 `{slots:[{n,c,d}], armor:[{n,c,d}]}` + 位置/`dim`/`health`/`food`/`saturation`/`xp`/`xpLevel`） |
| 收录 | `sanitizePlayerProfile` 数值字段全部 `typeof number` 强校验（防 `NaN` 序列化成 `null` 被洗成 0）；任一字段非法 → **整档拒绝**；按 `房间+昵称` 键收录，last-write-wins |
| 落盘 | 只进内存 + 标脏，10s sweep 节流写 `server/world/players/<房间名>.players.json`；退房立即刷盘 |
| 恢复 | 进房后服务器查表下发 `player_profile`（仅本人）；客户端世界就绪后应用，**位置仅同维度应用**，异维档案只恢复背包/状态 |

背包/物品栏不做全量实时同步（各端自管），联机仅同步快捷栏快照、手持槽位与生命/饥饿（见 [Inventory-Crafting](Inventory-Crafting)、[Save-Formats](Save-Formats)）。

## 限速：令牌桶九项（Idea-4C；Build 32 由三档扩为六档，Build 35 增 `ruin`，Build 65 增 `misc` 兜底）

- `server/ratelimit.js` 提供按连接实例化的 lazy-refill 令牌桶；限额单位为**次数/分钟**，`0 = 不限制`。
- **八个连接级档位**（`tierOf` 映射；**显式豁免**只有 `hello` / `world_ready` / `ping` / `pong` / `leave_room`，其余未归类一律落 `misc` 兜底档），加上一个**按来源 IP** 的 `skinFetch` 档，共九项：

| 档位 | 覆盖消息 | 默认值（次/分钟） |
|---|---|---|
| `chat` | `chat`（含 `/` 命令）；`team_join` / `team_leave` / `team_list` 也挂这一档（每次组队操作都会向全房广播 `teams`，不挂档会被刷，Build 38）；`emote` 同样挂这一档（Build 63） | 30 |
| `block` | `block_set`；`block_set_batch` 按 1 条计（不按格数，防流体模拟误伤） | 900 |
| `state` | `player_state`（客户端 20Hz=1200/min，留余量） | 1800 |
| `join`（Build 32） | `create_room` / `join_room` / `switch_room`（每条触发一次整账本回放的重操作） | 30 |
| `skin`（Build 32） | `skin_set`（16KB 皮肤数据向全房广播） | 30 |
| `profile`（Build 32） | `profile_save`（整档字段校验 + 节流落盘） | 60 |
| `ruin`（Build 35） | `ruin_state` / `ruin_claim`（每次解开或领取才发一条，低频；房间内另有 20+10/min 令牌桶二次把关） | 120 |
| `misc`（Build 65） | 所有未归类 C2S（容器/熔炉/掉落/怪物/魔法/记录类等）与未知类型；未知类型不再被静默放行 | 300 |

- 另有 `skinFetch` 档（默认 30 次/分钟）按**来源 IP** 限制 `GET /api/skin/` 皮肤代理，超限回 429 + `Retry-After`（Build 32，S7）。
- 阈值活读 `config.rateLimits`：管理面板改配置**热生效**（详见 [Server-Internals](Server-Internals)）。
- 超速消息直接丢弃并计数（`player.dropped[tier]++`），管理面板房间卡「限速丢包」列与聚合日志可见；正常游玩不会触发。
- **房间级上限（Build 65）**：队伍总数 64、容器账本跨维合计 1024 条、掉落物账本 1024 条；客户端写入到上限后被拒（掉落物过多时服务器从最旧起淘汰）。
- **`misc` 档的意义**：旧规则对未列出的消息天然豁免，未知/新类型可绕过限速；Build 65 改为默认归类 + 显式豁免清单。

## RTT 测量与远端玩家插值

- **RTT 直测**：客户端每 2s 发 `ping {seq, ts: performance.now()}`，`Room` 的 PING 分支回显 `seq` + `ts`；客户端 PONG 分支按 `ts` 计算样本，经 `src/net/netStats.js` 做 **EMA(0.8/0.2)** 平滑得到 `rttMs`，抖动为相邻样本差绝对值的 EMA（首样本无抖动）。游戏内信息栏显示「网络: Xms ± 抖动」。
- **把延迟发给别人（Build 38 L1）**：`rttMs` 原本只是「本端↔服务器」的往返，服务器从不把某玩家的延迟转给他人。`player_state` 因此新增可选 `rtt`（0–9999 整数，四舍五入），服务端钳后存 `player.rtt` 并原样透传；`joinInfo()` 也带 `rtt`，新加入者不必等下一次 20Hz 包。客户端只在**取整后的值变化时**附带该字段（20Hz 下不浪费带宽），未测得（`null`）时不带、服务器沿用上次值。重连 = 服务器侧全新玩家对象，客户端要清 `_roster` 与 `_sentRtt`，否则延迟再也不会重新上报。
- **时间戳对齐插值**：`player_state` 广播带服务器 `ts`；远端玩家样本缓冲（≤40 个），时钟偏移按 0.9/0.1 平滑，`renderTime = now + offset - delay` 线性插值重放（位置直插、yaw 最短角）。包围 `renderTime` 的下标必须钳到 `len-2`，否则越界异常会停摆整条游戏主循环。
- **自适应插值延迟**：`targetInterpDelay = clamp(0.05 + rtt/2000 + jitter/4000, 0.05, 0.4)`（秒）——抖动权重是 RTT 的一半；缓冲「头余量」仅作 RTT 缺失时的欠载保护。距离突变 >4 格直接快照并清空缓冲，防止传送回拉。

## 心跳保活与被踢语义

| 机制 | 行为 |
|---|---|
| 服务器心跳 | 每 `heartbeatMs`（默认 15000，可配 2s–60s）向每个连接发 `ping {seq}`；收到任何 `pong` 刷新存活标志，连续两次未刷新则 `terminate()` 断开。Build 32 起心跳周期**热生效**：自管理 setTimeout 链每轮现读 `serverConfig.heartbeatMs`（200ms 轮询步长），面板改值无需重启；连接关闭清理定时器不泄漏 |
| 断线语义 | 连接关闭即从房间移除并广播 `player_leave`（断线≠被踢，客户端会自动重连，重连同房间名即可恢复世界） |
| 被踢语义 | 服务器发 `kicked {reason}`（管理踢出、房间满员、白名单拒绝），50ms 后断开底层连接；客户端置 `_explicitClose` **停止自动重连**，返回主菜单 |

## 相关页面

[Architecture-Overview](Architecture-Overview) · [Server-Internals](Server-Internals) · [Server-Hosting](Server-Hosting) · [Admin-Panel](Admin-Panel) · [Multiplayer-Guide](Multiplayer-Guide) · [Multiplayer-Limitations](Multiplayer-Limitations) · [Dimensions-Portals](Dimensions-Portals) · [Testing-Guide](Testing-Guide)

> 说明：设计文档 §5.2 曾把 `set_time` 的载荷字段写作 `t`，而源码 `server/room.js` 的 `onSetTime()` 实际读取 `msg.time`（外层的 `msg.t` 是消息类型分发字段，两者不冲突）。设计文档与源码存在此差异，本页以源码为准。

> 素材来源：project-mc/server/protocol.js（**92** 常量实测；Build 33 新增 `world_ready` / `world_resumed`，Build 34–36 新增 31 条房间账本与自动化消息，Build 38 新增 `team_*` / `teams`，Build 51–53 新增 `industry_*` / `magic_cast` / `magic_effect` / `hopper_filter` / `harvest_output`，B63 新增 `emote`；Build 65–66 无新增消息，只加传输上限与输入守卫；`C2S_TYPES` 登记全部 C2S 消息）、project-mc/server/room.js（队伍会话内存 / `player.rtt` 透传 / `sendTo` 单一出向漏斗 / 额外内容权威清单 / `tickIndustrySweep` / `onMagicCast` / B65 权限与坐标校验 / B66 y 范围守卫）、project-mc/server/index.mjs（S11 版本协商 / S12 心跳热读 / B36 `flowSweep` / B38 `GET /api/stats` / B65 WS 上限与 Origin 校验）、project-mc/server/ratelimit.js（八连接级档 + `skinFetch`、显式豁免表、`misc` 兜底）、project-mc/server/stats.js（60 点环形缓冲 / 空房回收）、project-mc/server/flow.js、server/furnace.js（B36 两条同步路径）、project-mc/server/industry.js、server/magic.js（B51 起两端共用纯函数）、project-mc/src/content/ExtraContent.js（清单规范化与能力协商）、project-mc/src/player/TntSystem.js（B48 点燃与合批）、project-mc/src/net/netMessage.js（`parseServerMessage` / `isNetBlockPos` / `isValidNetBlockId`）、project-mc/docs/agent-notes/multiplayer.md（架构、协议、B36 F-1/F-2、B38 L1/L2/L3、B48、B65/B66 加固）、docs/agent-notes/extra-content.md（§6.4 LAN 权威、§10.3 `INDUSTRY_OPEN`、§12.1 落点字段、§14.2 超载目标格）、docs/agent-notes/progression.md、docs/agent-notes/world.md、project-mc/README.md（已知限制）、project-mc/src/net/NetworkManager.js、project-mc/src/net/netStats.js；GitHub Releases alpha-build-10 / 14 / 18 / 21 / 26、beta-build-32 ~ 66（新消息；B59–B62 无新增，B63 新增 `emote`，B64 无新增，B65/B66 无新增）
