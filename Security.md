# 安全与加固

Build 65 做了 9 轮全量审查修复，Build 66 又补了一轮审查修复，主题是**边界**：服务器传输层、管理接口、房间与落盘、客户端输入与存档、联机远端落地与运行时。本页汇总这些防护的**现有行为与口径**；运维操作见[服主运维](Server-Hosting)与[服务器管理面板](Admin-Panel)，协议细节见[网络协议](Network-Protocol)，实现见[服务器内部](Server-Internals)，仍有意的边界见[联机已知限制](Multiplayer-Limitations)。

## 1. 服务器传输与连接（Build 65 R2）

| 项 | 行为 |
|---|---|
| WebSocket 单帧上限 | **1 MiB**（`maxPayload`）；超限由 ws 断开。C2S 合法包远小于此 |
| 总连接数 | **256**；已满时新连接以 `1013`（服务器连接数已满）关闭 |
| 未握手连接（未 `hello`） | 单帧 ≤ **4 KiB**、最多 **8 帧**；超出分别以 `1009`（握手消息过大）/`1008`（握手消息过多）关闭，匿名连接不能靠大包或垃圾帧消耗解析 |
| 已进房连接坏帧 | 连续 **20** 帧 JSON 解析失败或缺 `t` → `1008` 关闭；成功解析后计数清零 |
| 消息处理异常 | 每条消息的处理包在 try/catch 内，异常记日志（`ws-message`）而不打断连接循环 |
| 握手 Origin | 浏览器带 `Origin` 时必须同主机（允许 5173→3001 端口不同）或回环等价（localhost/127.0.0.1/::1）；跨源 `403`。Node/测试客户端无 Origin 放行 |
| 被拒绝连接 | 协议版本不符/被拒绝后置 `rejected`，关闭前忽略其后续消息 |

- **限速兜底档**：新增连接级 `misc`（默认 **300** 次/分钟），覆盖所有未归类 C2S（容器/熔炉/掉落/怪物/魔法/记录类）与未知类型；**显式豁免**只有 `hello`、`world_ready`、`ping`、`pong`、`leave_room`。C2S 消息全集登记在 `server/protocol.js` 的 `C2S_TYPES`（纯元数据，新增 C2S 必须同步登记），回归套件逐项断言「被归类或显式豁免」。
- **房间级上限**（同轮）：队伍总数 **64**、容器账本跨维合计 **1024** 条、掉落物账本 **1024** 条；超限的客户端写入被拒并回滚/忽略，服务器自身散落（掉落物过多时从最旧起淘汰）。
- 这些上限/校验都在 `server/index.mjs`；跨源校验不替代鉴权，**默认无鉴权**仍是局域网信任语义。

## 2. 管理接口与鉴权（Build 65 R3 / R8）

| 面 | 行为 |
|---|---|
| 过期口令 | 只允许「续期当前账号自身（新过期时间须晚于当前且不超过 **24 小时**）」或「注销当前账号自身」；禁止替换 `adminAccounts`、改角色/备注/他人过期时间、改其他服务器配置 |
| 兼容接口 | `adminToken` / `adminTokenExpires` 的过期自助仅对 `default` 账号开放；非 default 账号须走 `adminAccounts` |
| 跨站请求 | 管理 API 带 `Origin` 时必须与 `Host` 同源，否则 `403`；写请求带 `Content-Type` 时必须是 `application/json`，否则 `415`（拒绝 `text/plain` 与表单「简单请求」） |
| 请求体 | 上限 **64 KiB**；超限 `413` 并断开连接；非 JSON 或非对象 `400`；空体按 `{}` |
| 房间路由 | 房间名须 ≤40 字符且非保留键（`__proto__`/`constructor`/`prototype`），否则 `400`；房间不存在返回 `404`（可回读磁盘存档，尊重 `TIDERIFT_DATA_DIR`）；玩家档案按房间存在性校验，缺失 `404` |
| 永久世界状态 | `aether_state`（复潮）只允许 host/op 且须身处天域；`finale_state` 的候潮献证须 host/op 且在天域（坐标须整数、绝对值 ≤3000 万），听潮完成须 host/op 且在末地 |
| 玩家模式 | `gamemode` 与 `player_full` 里的模式变更都要求 host/op——非 host/op 不能借 `player_full` 自封创造/旁观 |

- 既有规则继续有效：`viewer` 角色非 GET 一律 403；备份导出 op 专属；口令不回显；`/api/*` 未授权 401。
- 「过期口令放行保存配置」的逃生口收窄为**只能动自己**，不能再借 `POST /api/config` 整体替换账号列表提权。

## 3. 房间、账本与落盘（Build 65 R8 / Build 66）

- **空房即时回收**：最后一名玩家退房后 `Room.removePlayer` 完成 `flushWorld` / `saveProfiles`，触发 `onEmpty` 从内存房间表删除并清掉自动备份节流时间戳；存档保留，下次按房间名恢复。`/api/stats` 与回收共用同一活跃判据。
- **房间加载只读自己**：`store.loadRoomSnapshot` 只读目标房间这一份快照；重复 `create_room` 只在首次固定 seed/清单时落盘，不再全量重写所有房间。
- **房间名与文件名单射**：房间名 trim 后截断 40 字符，内存 key（`normalizeRoomName` / `Room` 构造器）与落盘文件名（`roomFileName`）共用同一口径；截断可能切出孤立代理项，先截断再 `toWellFormedText()` 统一替换为 U+FFFD（`Buffer.from` 会把不同孤立代理项编码成同一替换字符，导致两个房间撞进同一个文件名）。备份文件按**精确前缀**匹配，回退目录同样尊重 `TIDERIFT_DATA_DIR`。
- **批量写入共用放置闸门**：`block_set_batch` 的每格都过与单条路径相同的准入校验（模块开关 → 每房间漏斗上限 → 潮工方块总数上限 → 单网络节点上限）；被拒的格跳过并回滚，不能借批量通道绕过单条上限。
- **世界坐标守卫**：方块/容器/漏斗/收割机/熔炉/工业/红石入口统一要求整数坐标、x/z 在 ±3000 万内、y 在 `[0, CHUNK_HEIGHT)`；越界项直接丢弃——否则永远挖不掉的条目会留在存档里，并在每次进房时反复下发。该口径与客户端 `isNetBlockPos` 一致。
- **畸形编码**：皮肤代理与各房间管理路由的路径段解码失败（`%ZZ`、截断的 UTF-8）返回 `400` 而非抛 `URIError` 变成 `500`。
- **昵称清洗**：`hello` 的昵称剥掉 C0/C1 控制字符（含 ESC 序列与换行）后截断 16 字符，为空回落「玩家」——防止伪造终端日志行或改写日志显示；昵称仍进控制台/聊天/玩家列表。
- **被踢/被拒连接**：从房间分发面摘净、`_kicked` 连接不再被当作房内玩家；同连接同房间重进先清旧队伍成员资格（`teams` 不留幽灵），队伍状态以服务器回执为准。

## 4. 客户端：网络输入、界面与存档（Build 65 R4–R6）

| 面 | 防护 |
|---|---|
| 服务端消息解析 | `parseServerMessage` 单点解析；`_handle` 再防空值/非对象 |
| 网络坐标/方块 ID | `isNetBlockPos`（整数、x/z ±3000 万、y `[0, CHUNK_HEIGHT)`）与 `isValidNetBlockId`（整数 0..255）在 `block_set`/`block_set_batch`/`container_set`/`furnace_set` 等入口逐项校验；非法项跳过 |
| 本地写方块 | `World.setBlock` / `recordBlockChange` 共用 `isValidWrite`（整数坐标、高度范围、ID 0..255），防 NaN 区块与非法 ID 写进 Uint8Array |
| UI 转义 | `src/ui/escapeHtml.js` 为唯一转义出口；LAN 状态、存档槽列表、导入对话框、启动错误、tooltip 等拼 HTML 处一律经它转义 |
| 存档导入 | 32MB 解压上限（既有）+ 深层净化：潜影盒物品数据按 27 槽结构逐项校验（名字须已注册、数量钳位、禁止嵌套 `data`）、红石/游记/航标/遗迹/赛道/蓝图逐类重建式净化（危险键跳过、坐标键正则），`__proto__`/`prototype`/`constructor` 不进入对象 |
| localStorage 不可用 | 读写全部包在 try/catch（`SecurityError` 按空槽处理）——iframe 嵌入或隐私模式下主菜单不再启动崩溃 |
| 聊天输入门控 | 暂停/死亡/暂停菜单/命令面板/其他输入阻挡界面打开时不能开聊天；聊天框 ESC 只关聊天、不冒泡去开暂停菜单；关闭时恢复打开前的 `paused`/`controls`（已被模态界面接管则不覆盖） |
| 按键残留 | `controls.enabled=false`（容器/背包等界面打开）期间不记录新按键，`keyup` 始终清理；`isJumping`/`isSneaking`/`isSprinting` 都要求 `enabled` |
| 形制方块放置 | 门/床/活板门等 `blockDef.part` 方块放置失败时原地中止——不再落入普通放置而扣物品 |

## 5. 联机远端、玩家状态与运行时（Build 65 R1/R5/R6 / Build 66）

- **未加载区块的远端改动只记账**：远端 `block_set` 落在尚未加载的区块时走 `World.recordBlockChange`——只写 `modifiedBlocks` 与漏斗/收割机/工业派生索引，不 `ensureChunk` 同步生成地形；区块日后加载时由 `_finalizeChunk` 按账本补齐。进房回放是整本账本，逐条生成会让卡顿随改动范围线性增长。
- **容器账本同步清理**：远端删除或替换任意容器方块（箱子、漏斗家族、潜影盒，含未加载区块）都清本地容器账本；旧内容不会在之后同位置新放的容器里「复活」。
- **跨存档玩家状态复位**：`Player.resetForWorld()` 在 `Game.start()` 装入存档/新世界前复位生命/饱食/经验/效果/冲量/视角/蹲伏等（随后由读档与 `setMode` 覆写）；修复「死亡后回标题再开生存档 0 血」一类跨存档泄漏，维度出生点应用存档字段。
- **工业状态保留**：`loadDimensionBuckets` 省略工业快照时保留既有 `dimensionIndustry`，不再无条件清空所有维度机器状态。
- **帧循环不冻死**：`requestAnimationFrame` 续链放在 `finally` 中；`update()`/`render()` 任一次异常只丢一帧，不会让整局冻住。
- **Worker 释放先拒后停**：`MeshWorkerClient`/`TerrainWorkerClient` 的 `dispose` 先 reject 全部在途请求再 terminate Worker，调用方 `await` 不会永不 settle。
- **资源释放与每帧开销（R7）**：`AudioEngine` 解锁监听器在音频 running 后移除；`Settings` 读档数值统一 finite + 范围钳制；`MobManager` 掉落物统一 `disposeForEntity`（共享几何/贴图不 dispose）；HUD 血量/饥饿/护甲/氧气/经验行按 key 缓存重建；`Hud`/`InfoBar` 等避免每帧重建 DOM；`SkyGradient`/`ChunkMesh` 复用输出数组减少 GC 压力。

## 6. 红石与输入门控（Build 65 R6）

- **门的红石状态只记下半**：整扇门只在「下半键」保存一份充能态，旧存档/旧逻辑的上半条目在更新时清除；同一轮 BFS 不会把门切换两次，断电分支也会真正关门。门任一半充能即开（两半取最大信号）。
- **活板门红石强制开/关**：`setTrapdoorOpen` 与玩家右键的 toggle 区分；断电回关。
- **遗留状态清理**：非红石状态载体上的 `poweredBlocks`/`buttonTimers` 条目在更新与存档前（`pruneStaleState`，只清已加载区块）清理；远程回执保留同一载体上的充能态，避免重复触发。
- **输入门控补全**：见 §4 聊天门控与按键残留两条；门/床/活板门形制放置失败不再半途转成普通放置。

## 7. 有意保留的边界

- 管理面板默认**无鉴权**、镜像**不内置 TLS**、`ws://` 尚无 `wss://`——仍是局域网信任模型；对外暴露前必须配置管理账号并自行加 TLS 反代。
- 上述 Origin/Content-Type/JSON 校验只约束**浏览器**（非浏览器客户端可伪造任意头），不是身份验证；真正的权限仍靠 Bearer token 与 role。
- 服务端不持有世界生成结果，仍只做形状、范围、上限与权限校验；客户端仍是自跑模拟的信任端（thin-host），合法包可以由自定义客户端构造——详见[联机已知限制](Multiplayer-Limitations)。
- 旧数据（遗留 `poweredBlocks` 上半键、越界 y 条目、孤立代理项房间名）不会被回溯迁移；新逻辑读取/更新时会逐步收敛。

## 8. 回归覆盖

| 层 | 套件 |
|---|---|
| 客户端纯 node | `tests/net-tooling.mjs`（网络消息/账本/重连/镜像与发布脚本）、`tests/content.mjs`（存档导入导出与 XSS 转义）、`tests/leak-guards.mjs`（资源释放守卫）、`tests/gameplay-systems.mjs`（红石/自动化）、`tests/game-behavior.mjs`（帧循环/生命周期）、`tests/ui.mjs`（聊天门控/界面） |
| 服务端 | `server/tests/admin-security.mjs`（管理面板/备份/限速/安全加固/Origin/传输上限）、`server/tests/net-lifecycle.mjs`（协议/房间生命周期/玩家同步/限速）、`server/tests/room-ledgers.mjs`、`server/tests/gameplay-sync.mjs`、`server/tests/store.mjs`、`server/tests/extra-content.mjs` |

Build 65–66 合并后的服务端套件把旧文件（含 `test-hardening-net` / `test-hardening-edge` / `test-hardening-store` 等）变成 `admin-security` 等域套件内的分节，旧用例断言数保留。

## 相关页面

- [服主运维](Server-Hosting) — 配置、限速、备份与对外暴露须知
- [服务器管理面板](Admin-Panel) — 鉴权、账号过期与操作日志
- [网络协议](Network-Protocol) — 消息表、限速与连接阶段
- [服务器内部](Server-Internals) — 入口、房间、落盘与限速实现
- [存档格式](Save-Formats) — 导入净化与本地存储边界
- [联机已知限制](Multiplayer-Limitations) — thin-host 边界、默认无鉴权等有意取舍
- [测试指南](Testing-Guide) — 合并后的套件结构与跑批
- [踩坑备忘集](Known-Pitfalls) — §14 Build 65–66 条目

> 素材来源：project-mc `server/index.mjs`、`server/room.js`、`server/config.js`、`server/ratelimit.js`、`server/store.js`、`server/protocol.js`（`C2S_TYPES` / 九档限速 / 连接上限与 Origin 校验）、`src/core/SaveTransfer.js`、`src/core/SaveSystem.js`、`src/core/World.js`、`src/net/netMessage.js`、`src/net/NetworkManager.js`、`src/ui/escapeHtml.js`、`src/ui/ChatBox.js`、`src/player/Controls.js`、`src/player/Player.js`、`src/player/Game.js`、`src/core/RedstoneSystem.js`；docs/agent-notes/multiplayer.md、docs/agent-notes/ui.md、docs/agent-notes/gameplay.md（B65–B66 各节）；GitHub Releases beta-build-65 / beta-build-66；本地实跑 `server/tests/run-all-tests.sh`（16 纯 node + 6 服务端 = 22 套件、55,724 断言 `RESULT: ALL PASS`）
