# 服主运维

面向服主的运维手册：启停服务器、`config.json` 逐项详解、世界备份与恢复、限速调优、改配置的两种途径与部署验证。管理面板的功能细节见 [服务器管理面板](Admin-Panel)。长期开服推荐直接使用 **[Docker 一体化部署](Docker-Deployment)**；本页先讲源码启动与通用运维。

## 启动与停止

| 形态 | 启动 | 停止 |
|---|---|---|
| Linux / macOS（源码） | `./start.sh server` | `./start.sh server-stop` |
| Windows（PowerShell，源码） | `.\start.cmd server` | `.\start.cmd server-stop` |
| Docker / Compose（Build 50） | `docker run -d --name tiderift -p 3001:3001 -v tiderift-data:/data --restart unless-stopped ghcr.io/illagercpr/tiderift-server:latest`；或在仓库中 `docker compose up -d` | `docker stop tiderift` / `docker compose stop`（数据卷保留） |

- 源码服务器启动后监听 `ws://0.0.0.0:3001/ws`。管理面板固定为 **`http://<服务器IP>:3001/admin`**；本地源码未构建 `dist/` 时，`http://<服务器IP>:3001/` 也回退到管理面板。
- **Build 50 的同源托管**：存在 `dist/index.html` 时，`GET /` 返回游戏客户端，不再把管理面板放在 `/`。Docker 镜像已包含构建产物，玩家直接用 `http://<服务器IP>:3001/`。
- **缺依赖自动安装**：脚本检测到 `server/node_modules/ws` 缺失时，自动在 `server/` 下执行 `npm install`（start.sh 与 start.cmd 行为一致）。
- Windows 首次监听可能弹出防火墙授权，需**放行 TCP 3001**。
- 服务器重启后，玩家需按**相同房间名**重新加入以恢复世界；断线自动重连仅在服务器运行期间有效。
- Docker 当前固定建议映射 3001:3001；客户端 WebSocket 端口仍固定为 3001，镜像不内置 TLS。完整限制、环境变量和排障见[Docker 一体化部署](Docker-Deployment)。

## config.json 详解

默认值以 `server/config.js` 为权威来源。普通源码运行时读写 `server/config.json`；Build 50 起若显式设置 `TIDERIFT_DATA_DIR`，则读写 `<TIDERIFT_DATA_DIR>/config.json`，世界也改用其 `world/` 子目录。容器内该变量为 `/data`，世界与配置因此共用一卷；**未设置变量的原有路径不变**。

| 名称 | 含义 | 默认值 | 合法范围 |
|---|---|---|---|
| `dropTtlMs` | 掉落物过期毫秒 | `300000`（5 分钟） | 1000 ~ 3600000 |
| `heartbeatMs` | 心跳间隔毫秒（超时未收到 pong 视为掉线） | `15000` | 2000 ~ 60000 |
| `maxPlayersPerRoom` | 每房间最大玩家数（超出拒绝加入） | `10` | 1 ~ 64 |
| `rateLimits.chat` | 聊天/命令每分钟令牌桶容量（0 = 不限制） | `30` | 0 ~ 100000 |
| `rateLimits.block` | `block_set` 每分钟容量（0 = 不限制） | `900` | 0 ~ 100000 |
| `rateLimits.state` | `player_state` 每分钟容量（0 = 不限制） | `1800` | 0 ~ 100000 |
| `rateLimits.join` | `create_room`/`join_room`/`switch_room` 每分钟容量（Build 32） | `30` | 0 ~ 100000 |
| `rateLimits.skin` | `skin_set` 每分钟容量（Build 32） | `30` | 0 ~ 100000 |
| `rateLimits.profile` | `profile_save` 每分钟容量（Build 32） | `60` | 0 ~ 100000 |
| `rateLimits.skinFetch` | 皮肤代理按来源 IP 限频（Build 32） | `30` | 0 ~ 100000 |
| `rateLimits.ruin` | 遗迹上报/领取每分钟容量（Build 35） | `120` | 0 ~ 100000 |
| `rateLimits.misc` | 未归类 C2S 与未知类型的兜底档（Build 65） | `300` | 0 ~ 100000 |
| `flowEnabled` | 漏斗搬运总开关（Build 36；关掉后漏斗只是个能装的容器） | `true` | 布尔 |
| `flowIntervalMs` | 漏斗搬运节拍毫秒（Build 36；sweep 粒度即 200ms，配更小无意义） | `200` | 200 ~ 5000 |
| `backupIntervalMinutes` | 自动备份间隔分钟（0 = 关闭） | `0` | 0 ~ 14400（最多 10 天） |
| `backupKeep` | 每房间保留备份份数 | `10` | 1 ~ 50 |
| `adminToken` | 管理口令（空 = 关闭鉴权） | `""`（空） | 字符串 ≤64 |
| `adminTokenExpires` | 口令过期时间，**存盘为 Unix 秒**（面板按分钟输入、保存时自动换算） | `0`（永不过期） | 0 ~ 4102444800 |
| `adminAccounts` | 多账号列表 `[{token,label,expires,role}]` | `[]`（不鉴权） | ≤10 个账号；token 1~64 字符、备注 ≤24、role 为 `op`/`viewer` |
| `roomWhitelist` | 房间白名单 `{房间名: [昵称...]}`，非空时仅名单内昵称可进 | `{}`（不启用） | ≤32 房 × 每房 ≤16 昵称 |
| `roomOps` | 房间 op 名单（host 级游戏权限） | `{}`（不启用） | 同上 |
| `roomSettings` | 房间开关 `{房间名: {pvp,mobs}}` | `{}`（全开） | 仅认 boolean，缺省 = 开 |

- 读取规则：字段缺失/非法/越界时**回退默认值**；JSON 语法错误则整体读取失败并以默认配置启动——手工编辑后建议先过一遍 JSON 校验。
- 旧配置只写 `adminToken` 的会自动迁移为 `default` 账号。

## 备份与恢复

| 机制 | 说明 |
|---|---|
| 世界落盘 | 源码默认每房间 `server/world/<房间名>.json`；设置 `TIDERIFT_DATA_DIR` 后为 `<TIDERIFT_DATA_DIR>/world/<房间名>.json`（镜像中即 `/data/world/`）。**服务器重启不丢世界**：重启后同名进房自动恢复 |
| 玩家档案 | 同一数据目录的 `world/players/<房间名>.players.json`：背包/位置/生命/饥饿/经验等；客户端 15 秒上报、服务器 10 秒节流落盘（退房立即落盘）——**换设备重进不丢**；位置仅同维度恢复 |
| 自动备份 | 每 `backupIntervalMinutes` 分钟一次（0 = 关闭），服务器每 60 秒巡检一次；只备份**内存中已建世界**的房间；超出 `backupKeep` 的旧份自动清理；每次备份写操作日志；重启后备份计时重新开始 |
| 手动备份 | 面板「下载房间备份」：内存有世界则直出最新快照（比磁盘存档新），否则回读磁盘存档，都没有返回 404（op 专属） |

- 备份文件：`<数据目录>/world/backups/<房间名>-<毫秒时间戳>.json`（源码默认 `server/world/backups/`，镜像为 `/data/world/backups/`），与房间存档为**同一序列化格式**，列表按时间降序。
- **恢复**：停服 → 将备份 JSON 覆盖为对应数据目录的 `world/<房间名>.json`（源码 `server/world/…`、Docker 卷 `/data/world/…`）→ 重启服务器后同名进房即恢复。
- Docker 部署可从容器外操作命名卷，但更稳妥的做法是在管理面板下载备份并保留独立副本；`docker compose down -v` 会连卷一起删除。
- 「删除房间」会连带删除世界存档、玩家档案文件、该房全部备份与自动备份节流时间戳（Build 32 起，同名重建不会「复活」旧档案）；换/新建世界只需换一个房间名。

## 限速说明

**八个连接级档**令牌桶限速 + 一项按来源 IP 的皮肤代理限频（`server/ratelimit.js`，Build 32 由三档扩为六档、Build 35 增 `ruin`、Build 65 增 `misc` 兜底），限额 = **每分钟消息数**，`0` = 不限制：

| 档位 | 覆盖消息 | 默认容量 | 阈值依据 |
|---|---|---|---|
| `chat` | 聊天与聊天命令（`/` 开头同档） | `30` | 人工节奏 |
| `block` | `block_set`（挖/放方块）；`block_set_batch` 按 1 条计 | `900` | 挖放峰值约 15 次/秒 |
| `state` | `player_state`（20Hz 位置状态） | `1800` | 客户端 20Hz = 1200/分钟，留余量 |
| `join` | `create_room` / `join_room` / `switch_room`（重操作，每条触发整账本回放） | `30` | Build 32 |
| `skin` | `skin_set`（16KB 皮肤数据向全房广播） | `30` | Build 32 |
| `profile` | `profile_save`（整档字段校验） | `60` | Build 32 |
| `ruin` | `ruin_state` / `ruin_claim`（每次解开或领取才发一条） | `120` | Build 35；房间内另有 20+10/分令牌桶二次把关 |
| `misc` | 所有未归类 C2S（容器/熔炉/掉落/怪物/魔法/记录类等）与未知类型 | `300` | Build 65；未知类型不再静默放行 |

另有 `skinFetch` 档（默认 30 次/分钟）按**来源 IP** 限制皮肤代理 `GET /api/skin/`，超限回 429。

- **热生效**：面板改容量立即生效；容量调小时桶内已有令牌自动收敛。
- 超速消息被**直接丢弃**并按玩家分档计数，面板「限速丢包」列可见；**正常游玩不会触发**默认阈值。
- **显式豁免**只有 `HELLO` / `WORLD_READY` / `PING` / `PONG` / `LEAVE_ROOM`——心跳与握手绝不丢；其余未归类消息一律落 `misc`（Build 65）。
- **房间级上限（Build 65）**：队伍 64、容器账本 1024 条、掉落物账本 1024 条；另有 WS 传输上限与连接上限（单帧 1 MiB、256 连接、未握手单帧 4 KiB / 最多 8 帧），详见[安全与加固](Security)。

## 改配置的两种方式

| 方式 | 生效时机 | 适用场景 |
|---|---|---|
| 面板热改 | **修改即生效**，自动写入 `server/config.json`（重启保留；非法值忽略） | 日常调整：限速、备份、口令、房间设置等 |
| 编辑 `config.json` 后重启服务器 | 重启后生效 | 服务器未运行、面板被锁死、批量修改 |

> 路径随数据目录变化：源码默认编辑 `server/config.json`；设置 `TIDERIFT_DATA_DIR`（镜像为 `/data`）时编辑 `<该目录>/config.json`。修改后先校验 JSON 再重启。

> 锁死逃生口：口令到期后面板仍可**自助续期当前账号（≤24h）或注销当前账号**（Build 65 起不能借过期口令整体改配置，见 [服务器管理面板](Admin-Panel) §鉴权）；若面板也无法进入，编辑当前配置路径（源码默认 `server/config.json`，设置了 `TIDERIFT_DATA_DIR` 时为 `<该目录>/config.json`）清空 `adminToken` 与 `adminAccounts` 后重启服务器。

## 验证部署

```bash
./server/tests/run-all-tests.sh   # 一键回归（即 npm test，Build 65 起脚本在 server/tests/）：清状态 → 起服 → 跑全部套件 → 停服 → 自动清除测试世界与鉴权账号（CI 同款入口）
```

- 回归对**同一台持续运行的服务器**非幂等（测试会遗留房间存档并改动口令）：重复跑批前重启服务器，或清空 `server/world/` 与 `server/config.json`——`server/tests/run-all-tests.sh` 已自动处理；Build 23 起跑批**收尾**还会自动清除鉴权账号与测试世界（API 级 + 文件级 `rm server/config.json` + `rm -rf server/world/`，恢复默认无鉴权），连续跑批更省心。
- 各测试套件覆盖范围见 [测试指南](Testing-Guide)。

## 性能与已知事项

- 客户端单机模式**每 30 秒自动保存**一次本地存档，大存档的周期性序列化是已知**单帧尖峰**来源；联机客户端不做本地自动保存（世界状态由服务器落盘），该尖峰不出现在联机中。
- 可通过面板「状态总览」的方块改动数与掉落物数评估房间负载；需要控制掉落物账本规模时，可调小 `dropTtlMs`。

## 相关页面

- 面板功能与鉴权：[服务器管理面板](Admin-Panel)；玩家开房流程：[局域网联机](Multiplayer-Guide)
- 服务器内部实现：[服务器内部](Server-Internals)；协议与账本：[网络协议](Network-Protocol)
- 存档边界：[存档格式](Save-Formats)；联机限制：[联机已知限制](Multiplayer-Limitations)

> 素材来源：README §局域网联机/§服务器管理、server/config.js（含 `rateLimits.misc`、`roomSettings`、`flowIntervalMs`）、server/ratelimit.js（八连接级档 + `skinFetch`）、server/store.js（`TIDERIFT_DATA_DIR` 与文件名单射）、server/index.mjs（传输上限/Origin/空房回收）、server/admin.html、server/tests/run-all-tests.sh、docs/agent-notes/multiplayer.md（B31/B32/B35/B36/B65/B66 防回退）、docs/agent-notes/infrastructure.md（Docker 与数据卷）、docs/agent-notes/ui.md（管理面板相关）、GitHub Releases beta-build-31 ~ 66
