# 存档格式

本页面向贡献开发者，描述单机存档、全局设置与联机持久化的存储位置与数据结构。使用说明见 [Quick-Start](Quick-Start)，联机配置见 [Multiplayer-Guide](Multiplayer-Guide)、[Server-Hosting](Server-Hosting)。

## 存储总览

| 数据 | 载体 | 位置 | 内容 |
|---|---|---|---|
| 单机世界 | 浏览器 localStorage | `project-mc-save-N`（N=1..6 槽位） | seed + 方块增量 + 玩家/背包 + 红石 + 时间 + bedSpawn 等 |
| 全局设置 | 浏览器 localStorage | `cubeworld-settings` | 视频设置/音量/界面语言（`language`，Build 5 起）等，**全局，不按存档** |
| JEI 偏好 | 浏览器 localStorage | `cubeworld-jei-panel-enabled` / `cubeworld-jei-favorites` | 面板开关（J 键）/ 收藏，独立 key 全局持久 |
| 联机世界 | 服务器磁盘 | `server/world/<房间名>.json` | 方块账本 / 掉落物 / 时间 |
| 联机玩家档案 | 服务器磁盘 | `server/world/players/<房间名>.players.json` | 背包 / 位置 / 生命饥饿经验等（按房间+昵称） |

## 单机存档（`src/core/SaveSystem.js`）

- localStorage 多槽位，key 前缀 `project-mc-save-`，`MAX_SAVE_SLOTS = 6`，`SAVE_VERSION = 2`。
- **改名不改前缀（兼容面纪律）**：项目历经 Web-MC → CubeWorld → **Tiderift**（Beta Build 29 起）数次改名，但 localStorage 存档前缀 `project-mc-save-` **特意不改**——改名会孤立所有浏览器现有存档；同理 `cubeworld-settings`（设置）、`project-mc-skin-v1`（皮肤）、`project-mc-lan-host`（LAN 主机）等键一律保留旧名，属**兼容面**，勿"顺手"重命名。
- 旧版单存档 key `project-mc-save`（无槽位）在 `listSaves()` 时自动迁移到槽位 1。

### 存档 data 字段（V2）

```text
// src/core/SaveSystem.js —— localStorage key: project-mc-save-<slot>
{
  version: 2, slot, timestamp,
  seed, dimension, gamemode, cheatsEnabled, biomeScale,   // 旧档无 biomeScale → 读侧回落 'small'
  player: { x, y, z, yaw, pitch, health, food, saturation,
            exhaustion, xp, xpLevel, onFire, airTicks },
  inventory: { slots, armor },            // 背包 serialize V2，见下
  dimensionBlocks: { <dim>: { "x,y,z": id } },      // 方块增量账本，按维度分桶
  dimensionContainers: { <dim>: { ... } },          // 容器账本（只记动过的箱子等）
  dimensionFurnaces: { <dim>: { ... } },            // 熔炉状态
  dragonDefeated,                         // 末影龙击败标记
  aetherDusk,                             // 天域复潮状态（Build 14；单机只信此字段，防跨存档泄漏）
  finalePrimordial,                       // 三潮之证已献证（候潮）标记与坐标（Build 18）
  finaleDone,                             // 听潮仪式完成（一次性；成就与纹章佩戴门控，Build 18/19）
  emblemWorn,                             // 原初纹章佩戴状态（与 finaleDone 联合校验，Build 19）
  bedSpawn,                               // 床重生点（单机；含维度校验字段）
  redstone,                               // RedstoneSystem.serialize()
  sky: { time }                           // 昼夜时间 0-1
}
```

- **方块增量**：`"x,y,z" -> id`，只记修改过的方块；自然地形由种子确定性重建，不进存档（见 [Deterministic-Worldgen](Deterministic-Worldgen)）。
- **V1 → V2 迁移**：读档时旧平铺字段（`modifiedBlocks`/`containers`）在内存中归入主世界桶（`dimensionBlocks/dimensionContainers`），不回写；V1 无熔炉状态，迁入空表。
- `F6` 手动保存（Build 20 起，原 F5）/ `autoSave` 均走 `SaveSystem.save(game)`；**联机模式不写本地存档**（世界状态由服务器落盘，见下）。

### 背包序列化（serialize V2）

```js
// src/player/Inventory.js
serialize() {
  const enc = (s) => s ? { n: s.name, c: s.count, d: s.data } : null;
  // V2：对象形 {slots, armor}；旧版数组形仅 slots（deserialize 双形兼容）
  return { slots: this.slots.map(enc), armor: this.armor.map(enc) };
}
```

- 槽位紧凑格式 `{n, c, d}` = 名称/数量/附加数据；`d`（潜影盒内容）是**容器格式 `{name, count}`**，字段名与外层 `{n, c}` 不同——服务器端消毒分两套校验，改动时勿混用。
- `deserialize` 双形兼容：`Array.isArray(data)` 为真按旧数组形（仅 slots）处理，否则按 V2 对象形恢复 slots + armor。
- **注册名是兼容面**：`ItemDefs` 注册名与 def 字段（stack/food/tool/tier/durability/damage）被存档/合成引用，**不得改动**（见 [Items](Items)）。

## 联机：服务器落盘与玩家档案

### 世界落盘（`server/store.js`）

- 世界状态由服务器落盘到 `server/world/<房间名>.json`，模型为**服务器内存账本 + 磁盘快照**；重启服务器后按相同房间名进房自动恢复。
- 落盘内容：**方块账本 / 掉落物 / 时间**（各端本地地形仍由种子确定性重建）。账本中**空气（`id=0`）显式保留**（Build 33 起）——确定性地形上的空气修改与「无账本项」不同义，否则区块重载/晚加入/快照恢复时被挖方块会复活。
- **原子落盘**（Build 31，S3）：统一先写同目录临时文件再 `rename` 替换，写入中途崩溃/掉电不留截断档。
- **坏档归档**（Build 31，S2）：解析失败或形状非法（内层 entries/containers/drops 非数组）的快照移入 `server/world/corrupt/<原名>-<毫秒ts>.json` 保留现场并告警；`Room.restore` 对内层账本逐项校验、坏项跳过，畸形快照不再崩服。
- 支持世界自动备份（面板配置 `backupIntervalMinutes` / `backupKeep`）与备份下载。
- 新加入者不回读任何本地增量：`joinRoom` 时服务器回放账本现状（`block_change` 历史 + 只回放动过的箱子），加入即见现状。

### 玩家档案（Idea-3C）

- 存储：`server/world/players/<房间名>.players.json`，结构 `{昵称: {inventory, position, dim, health, food, saturation, xp, xpLevel, savedAt}}`——**背包/位置服务器按房间持久化，换设备重进不丢**。
- `inventory` 直接复用客户端 SaveSystem 的背包 serialize V2 紧凑格式 `{slots:[{n,c,d}], armor:[{n,c,d}]}`。
- 节拍：客户端 `profile_save` 每 15s 周期上报；服务器收录只进内存 + 标脏，10s 节流落盘，玩家移除时立即保存，shutdown 全刷；进房时 `player_profile` **仅发给本人**。
- 客户端应用：进房消息到达时世界未就绪 → 缓存 `_pendingProfile`，`onWorldStarted()` 应用；**位置仅同维度应用**（异维档案坐标无意义，只恢复背包/状态）。
- 校验（`room.js sanitizePlayerProfile`）：全部数值字段 `typeof number` 强校验（JSON 的 `NaN`/`Infinity` 序列化为 `null`，`Number(null)=0` 强转会被洗成合法值——禁止强转）；任一字段非法**整体拒绝**；坐标 ±3e7、y∈[-300,1000]、health/food/saturation∈[0,20]。

## "存什么 / 不存什么"边界表

| 数据 | 单机 | 联机 | 原因/说明 |
|---|---|---|---|
| 自然地形/洞穴/结构 | 不存（seed 确定性重建） | 不传不存（同 seed 各端自生成） | 确定性生成的根基收益 |
| 方块修改增量 | 进存档 `dimensionBlocks` | 进服务器账本 → `server/world/<房间名>.json` | `"x,y,z" -> id`，两端格式一致 |
| 玩家背包 | 进存档 `inventory`（V2） | **不进世界存档，进玩家档案**（按房间独立持久化） | 各端自管背包，不做全量同步 |
| 掉落物 | 不持久化（实体） | **进服务器账本**（落盘，含 TTL 过期） | 掉落物同步由服务器仲裁 |
| 光照 | **不进存档** | **不进协议** | 光照纯客户端视觉，setBlock 时本地增量重算 |
| 昼夜时间 | 进存档 `sky.time` | 服务器权威 + 落盘 | 单机本地走，联机服务器为准 |
| 红石 | 进存档 `redstone` | 各端独立收敛 + lever/button 状态低频广播；服务器落盘清单为方块/掉落物/时间 | 高频红石可能有轻微 tick 漂移 |
| bedSpawn | 进存档（含维度校验）；Build 33 起跨维度切换与存档加载保留，缺 `bedSpawn` 的旧存档按 `null` 加载 | 玩家档案字段清单未含 | 档案结构见上 |
| 村民 | 不进存档（随村庄重载重生） | 同左 | 交易进度也不持久化（会话内），与村民生命周期一致 |
| 视频设置/界面语言/JEI 偏好 | `cubeworld-settings` 等独立 key，全局不按存档 | 同左 | 不随存档切换；`language` 非法值回落 zh-CN |
| 天域复潮/候潮/听潮状态 | 进存档（`aetherDusk` / `finalePrimordial` / `finaleDone`） | 房间权威**只进不退**，随房间快照落盘（`AETHER_STATE` / `FINALE_STATE`） | 换维透传携带；联机 `WORLD_INFO` 先达时暂存，`start` 落地（见 [Worldview](Worldview)） |
| 纹章佩戴 | 进存档 `emblemWorn`（与 `finaleDone` 联合校验） | 同上 | 佩戴效果见 [Worldview](Worldview) |
| 玩家皮肤 / 模型档 | localStorage `project-mc-skin-v1`（全局，不按存档） | `skin_set` 服务器内存账本（退房即删、重连重发，不进快照） | 上传 / 用户名拉取 / 默认三来源 |
| LAN 主机 IP | localStorage `project-mc-lan-host`（全局） | — | 主界面 LAN 状态组件持久化（Build 23） |
| 流体流动等级 / 方块状态家族 | 随方块修改增量自然进存档（状态 = 独立方块 id，零迁移） | 同左（联机账本同格式） | Build 26–28 状态家族：流体等级、门/床/活板门朝向开合、箱子/熔炉/头颅朝向与炉火态、红石灯亮灭；旧存档单格门加载时自动补齐上半（幂等迁移）。注意 `poweredBlocks` 不持久化——重载后红石灯保持落盘时的态，直到附近红石有更新 |

## 改动注意

- 改存档结构必须保持**旧档可读**（新增字段读侧回落默认值，参考 `biomeScale`/V1 迁移先例）；破坏性变更需要迁移逻辑而不是提高版本号了事。
- `localStorage` 是同步 JSON 全量写入，超长探索存档自动保存存在单帧尖峰（已知问题，见 [Known-Pitfalls](Known-Pitfalls)）。
- 服务器侧校验器严禁 `Number(null)` 式强转（见玩家档案一节）。

> 素材来源：README §架构要点、§已知限制（联机）；src/core/SaveSystem.js、src/player/Inventory.js、src/core/Settings.js（`language` 字段与白名单清洗）、src/entity/PlayerSkin.js（skin prefs）、src/core/Game.js（终局状态字段）源码核对；server/store.js（S2 坏档归档 / S3 原子落盘）、server/room.js（空气显式入账）源码核对；lan-multiplayer-design.md §2.1、§8；agent-notes/multiplayer.md（Idea-3C 玩家档案节）；agent-notes/ui-misc.md（CubeWorld 改造节：localStorage 前缀兼容面、ItemDefs 注册名兼容面；JEI 批次备忘；Build 5 i18n 批次备忘）；agent-notes/dimensions-portals.md（复潮持久化三路）；GitHub Releases alpha-build-14 / 18 / 19 / 23、beta-build-31 / 33
