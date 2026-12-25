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

**Build 50 容器路径**：设置 `TIDERIFT_DATA_DIR` 时，上表中的默认 `server/world` 改为 `<TIDERIFT_DATA_DIR>/world`，默认配置 `server/config.json` 改为 `<TIDERIFT_DATA_DIR>/config.json`。官方镜像设为 `/data`，因此所有持久数据共用一个卷；**未设置这个变量的源码开发与测试仍用原路径**。详见 [Docker 一体化部署](Docker-Deployment)。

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
  extraContent: { schema: 1, industry, magic },   // 额外内容清单（B51）；缺字段 → 双关，未知 schema → 读档失败
  player: { x, y, z, yaw, pitch, health, food, saturation,
            exhaustion, xp, xpLevel, onFire, airTicks,
            echo },                             // 回响（B51 R4；关闭魔法的世界保留数值但不生效）
  inventory: { slots, armor },            // 背包 serialize V2，见下
  dimensionBlocks: { <dim>: { "x,y,z": id } },      // 方块增量账本，按维度分桶
  dimensionContainers: { <dim>: { ... } },          // 容器账本（只记动过的箱子等）
  dimensionFurnaces: { <dim>: { ... } },            // 熔炉状态
  dimensionIndustry: { <dim>: { "x,y,z": state } }, // 潮工机器状态（B51；只含槽位 + 进度，拓扑纯派生不落盘）
  dragonDefeated,                         // 末影龙击败标记
  aetherDusk,                             // 天域复潮状态（Build 14；单机只信此字段，防跨存档泄漏）
  finalePrimordial,                       // 三潮之证已献证（候潮）标记与坐标（Build 18）
  finaleDone,                             // 听潮仪式完成（一次性；成就与纹章佩戴门控，Build 18/19）
  emblemWorn,                             // 原初纹章佩戴状态（与 finaleDone 联合校验，Build 19）
  bedSpawn,                               // 床重生点（单机；含维度校验字段）
  redstone,                               // RedstoneSystem.serialize()
  journal,                                // 四界游记：explored/discoveries/readSteles/markers/phenomena（Build 34/37）
  waymarks,                               // 天域旧航路进度（Build 34）
  ruins,                                  // 遗迹账本 + 领取记录（Build 35）
  races,                                  // 御风赛道与个人最佳（Build 34）
  blueprints,                             // 个人建筑蓝图（Build 35；序列化为数组）
  progress,                               // 教程与成就进度（B58：stats/tutorial/achievements/dims/flags/hints）
  sky: { time }                           // 昼夜时间 0-1
}
```

- **方块增量**：`"x,y,z" -> id`，只记修改过的方块；自然地形由种子确定性重建，不进存档（见 [Deterministic-Worldgen](Deterministic-Worldgen)）。
- **V1 → V2 迁移**：读档时旧平铺字段（`modifiedBlocks`/`containers`）在内存中归入主世界桶（`dimensionBlocks/dimensionContainers`），不回写；V1 无熔炉状态，迁入空表。Build 43 起迁移抽成 `normalizeSaveData(data)` 单点，**localStorage 加载与导入存档共用同一条路径**，不要再写第二份。
- **Build 34–37 新字段全部"旧档缺 → 回落"**：`journal` 缺 → 空游记；`waymarks`/`ruins` 缺或形状非法 → `null` → 空账本；`races` 缺 → 空赛道表；`blueprints` 缺 → `[]`（读侧显式补空数组）。不做版本号提升、不做迁移。
- **Build 51 起新增三处，但 `SAVE_VERSION` 仍为 2**：`extraContent`（清单）、`dimensionIndustry`（潮工状态）、`player.echo`（回响）。三者同样"旧档缺 → 回落"：清单缺 → 双关、潮工表缺 → 空表、回响缺 → 0。**清单是例外**：未知 `schema` 不是回落而是**读档失败**（`normalizeSaveData` 返回 `null`），因为静默降级会丢掉这个世界的内容规则。导入路径另有错误码 `bad-extra-content`。
- **Build 58 新增 `progress`（教程与成就），`SAVE_VERSION` 仍为 2**：形状 `{ v, stats, tutorial, achievements, dims, flags, hints, locked }`——计数器（`blocksBroken` / `logsBroken` / `mined:<name>` 等）、已解锁章节 id、已达成成就 id、到访维度与标记；**`locked` 是 Build 62 追加的冻结位** `{ tutorial, achievements }`（命令面板「锁定全部」会把该类别冻结，`_evaluate` 整段跳过）。读侧 `normalizeProgress` 丢弃未知 id、计数夹取非负整数、缺字段回落空进度（旧档 `locked` 缺省 false，`'yes'` / `1` 这类非 `true` 值一律丢弃）；`SaveTransfer.sanitizeSaveData` 显式再净化一次；`_composeSwitchLoadData()` 透传 `progress`（**漏传 = 换维清零**）。联机不写单机存档，进度为会话级。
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

### 存档导出 / 导入（Build 43，`.tidersave`）

导出文件是 **gzip(信封 JSON)**，单文件可备份、迁移、分享：

```text
// src/core/SaveTransfer.js —— *.tidersave
{
  format: 'tiderift-save', fileVersion: 1,
  app, build, exportedAt, slot,
  save: { /* 与 localStorage 内同一形状，原样搬运 */ }
}
```

| 项 | 规则 |
|---|---|
| 识别顺序 | 前两字节 `1f 8b` → gzip 解压；否则按 UTF-8 文本解析。信封认 `format`；无信封但顶层有 `version` + `seed`/`gamemode` 认**裸存档**（兼容手工 `.json`）；都不是 → `not-a-save` |
| 版本 | `save.version` 1/2 可入（V1 自动迁移）；**`build > BUILD` 一律拒绝**（旧客户端没有新方块 ID，`BlockRegistry.getById` 拿到 undefined 会抛）；裸档无 `build` 视作 0 |
| 解压上限 | **32MB**（流式累计，超限 `cancel()` 并抛 `too-large`）——防的是压缩炸弹，不是文件大小 |
| 净化 | 只修已知字段、保留未知字段；物品名必须在 `ItemRegistry` 或 `BlockRegistry`；数量按 `item.stack` 钳位、`<=0` 丢弃；坐标键正则 + ID 0..255 且已注册（**`id 0` 空气必须保留**，它是挖空记录）；维度白名单；`__proto__`/`prototype`/`constructor` 跳过且用 `Object.create(null)` 构造。**Build 65 深层净化**：潜影盒物品数据按 27 槽结构逐项校验（名字须已注册、数量钳位、禁止嵌套 `data`）；红石（`powered`/`timers`）/游记/航标/遗迹/赛道/蓝图分别用各自的 `reset` 或 `validateBlueprint` 重建，危险键与超长坐标键丢弃；文件大小在解码前先检查 |
| 写回 | `SaveSystem.importData` 改写 `slot` 字段；容量不足 catch `QuotaExceededError` → 返回 `'quota'`（不抛） |
| 降级 | 无 `CompressionStream` 的环境导出为未压缩 `.json`；导入端两种都认 |

**「原样搬运 `save`」是刻意的**：未知字段不丢，跨版本最稳；净化只做"安全与合法性"两件事，不做结构重写。

## 联机：服务器落盘与玩家档案

### 世界落盘（`server/store.js`）

- 世界状态由服务器落盘到 `server/world/<房间名>.json`，模型为**服务器内存账本 + 磁盘快照**；重启服务器后按相同房间名进房自动恢复。
- 落盘内容：**方块账本 / 容器账本 / 熔炉账本 / 掉落物 / 时间**，以及 Build 34–36 新增的**房间共享账本**（游记共享标记、天域航路进度、御风赛道与逐人成绩、共享蓝图、遗迹解开与领取记录）。各端本地地形仍由种子确定性重建。
- 房间共享账本的落盘形状（`server/store.js` `roomSnapshot`）：`journalMarkers`（数组 + `nextJournalMarkerId`）、`waymarks`（`[[键, {stage, byName}]]`）、`races`（赛道数组）+ `raceRecords`（`[[键, ms, byName]]`）、`blueprints`（服务端清洗后的权威对象数组）、`ruins`（`{键: {state, byName, at}}`）+ `ruinClaims`（`[[键, byId, byName, at]]`）。旧快照缺这些字段 → `Room.restore` 回落空表；坏项逐条跳过。
- 账本中**空气（`id=0`）显式保留**（Build 33 起）——确定性地形上的空气修改与「无账本项」不同义，否则区块重载/晚加入/快照恢复时被挖方块会复活。
- **漏斗索引不进快照**（Build 36）：服务器按方块账本重建 `dimensionHoppers`，纯派生数据；同理熔炉账本在恢复后按方块账本剪一遍，防幽灵槽位。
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
| 四界游记（揭图/发现/碑文/潮候） | 进存档 `journal`；揭图为 36 进制压缩串（上限每维 12000 格 / 发现 512 / 标记 64） | **个人数据不离开本机**，共享标记另进房间账本 `journalMarkers`（上限 256） | 揭图跨房不保留；旧档缺字段回落空游记 |
| 天域航路进度 | 进存档 `waymarks` | 房间权威账本 `waymarks`（上限 96 座，严格顺序 + 一次性） | 键 = 结构锚点 `ax,az`；客户端收到本人回执后才扣材料 |
| 御风赛道与成绩 | 进存档 `races` | 房间账本 `races` + `raceRecords`（每人每赛道只留更快一条） | 编辑递增修订号并清旧成绩；成绩键 `id#rev#byId` |
| 建筑蓝图 | 进存档 `blueprints`（个人数组，每存档 ≤24 张） | 房间账本 `blueprints`（服务端重算维度/作者/修订号） | 个人 `byId=''`；共享蓝图归属存连接期 id，重连后原创建者可能失权 |
| 遗迹账本与领取 | 进存档 `ruins`（解开 + 领取两表） | 房间账本 `ruins` + `ruinClaims`（全房一次性，先领者得） | 领取为终态，只有 op 重置可清；快照不存发奖明细，重启不补发 |
| 潮候观测记录 | 进存档 `journal.phenomena`（每维一条 + 纪念标记） | 进个人档案；**现象本身不落盘**（按服务器时间确定性推导） | 旧档缺字段回落空；开关只影响表现，不影响已记录数据 |
| 额外内容清单 | 进存档 `extraContent`（`{schema:1, industry, magic}`，冻结对象；槽位与导入摘要显示徽标） | 进房间快照与 `WORLD_INFO`（房间权威，建房时固定）；旧快照缺字段 → 双关，未知 schema → 该房间拒绝加入 | 世界规则不是设置：换维必须显式透传，漏传会悄悄变成双关 |
| 潮工机器状态 | 进存档 `dimensionIndustry`（按维度分桶，只含槽位 + 进度） | 进房间快照同字段；拓扑与方块索引**纯派生自方块账本** | 状态可丢可重建，拓扑不能落盘（否则与方块账本打架） |
| 回响值 | 进存档 `player.echo`（0..100） | 进玩家档案（服务器清洗 0..100，旧档案缺字段 → 0，越界整条拒绝） | 关闭魔法的世界保留数值但不生效 |
| 魔法冷却 | **不进存档** | **不进档案**（服务器为每玩家每法术自己记账） | 冷却属于施法者、是运行态：不该跨进程持久化，也不该借读档刷新；换维只走 `loadData` 顶层的 `magicCooldowns` 透传 |
| 教程与成就进度 | 进存档 `progress`（统计 / 已解锁章节 / 已达成成就 / 到访维度 / 标记 / **冻结位 `locked`**） | **不进服务器**：联机会话级，换房或重进从零 | 纯本地展示层，不参与世界判定；不升存档版本、不升协议版本。冻结位随存档走，读档后仍保持「锁定」 |
| 风压超载账本 | **不进存档**（按维度分桶的运行态 Map） | **不进快照**（服务器内存账本） | 增益跟着被点的那一格走；换维、读档、拆机、到点都作废 |
| 漏斗索引 | 不存（按方块账本重建） | 不存（`dimensionHoppers` 派生） | 纯派生数据，写进快照会与方块账本打架 |
| TNT 点燃态 / 引信 | **不存**（点燃态 `tnt_primed` 写方块时 `recordMod=false`；读档/区块重载归一化回 `tnt`） | 同左（点燃走 `block_set`，引信各端本地推进） | 引信只是运行期状态，没有"半炸的 TNT"这种存档语义 |
| 队伍与队名 | 不适用（单机无队伍） | **不存**（`Room.teams` 会话级内存，不进快照；重连=服务器侧新玩家对象，队伍自然清空） | 队长离队即解散，队伍生命周期不超过一次连接 |
| 消息速率统计 | 不适用 | **不存**（`server/stats.js` 每房 60 点环形缓冲，仅内存，空房回收） | 观测量不是状态；重启从零开始 |
| 导出文件 `.tidersave` | 用户文件系统（gzip 信封，含来源槽位/BUILD/导出时间） | — | 导入时重新净化并写入目标槽位 |
| 玩家每局运行态（生命/饱食/经验/效果/冲量/视角/蹲伏等） | 不存（运行时对象）；Build 65 起新世界/读档前由 `Player.resetForWorld()` 复位，随后按存档覆盖 | 同左（换维/重进同样复位） | 修复跨存档状态泄漏（死亡后回标题再开生存档 0 血）；新增每局状态字段须同时进 `resetForWorld` |
| 潮工既有机器状态（换维/收敛） | 随 `dimensionIndustry` 进存档 | 进房间快照；`loadDimensionBuckets` 省略工业快照时保留既有账本（Build 65） | 避免只传方块/容器时把全部维度机器状态误清 |
| 玩家皮肤 / 模型档 | localStorage `project-mc-skin-v1`（全局，不按存档） | `skin_set` 服务器内存账本（退房即删、重连重发，不进快照） | 上传 / 用户名拉取 / 默认三来源 |
| LAN 主机 IP | localStorage `project-mc-lan-host`（全局） | — | 主界面 LAN 状态组件持久化（Build 23） |
| 流体流动等级 / 方块状态家族 | 随方块修改增量自然进存档（状态 = 独立方块 id，零迁移） | 同左（联机账本同格式） | Build 26–28 状态家族：流体等级、门/床/活板门朝向开合、箱子/熔炉/头颅朝向与炉火态、红石灯亮灭；旧存档单格门加载时自动补齐上半（幂等迁移）。注意 `poweredBlocks` 不持久化——重载后红石灯保持落盘时的态，直到附近红石有更新 |

## 改动注意

- 改存档结构必须保持**旧档可读**（新增字段读侧回落默认值，参考 `biomeScale`/V1 迁移先例）；破坏性变更需要迁移逻辑而不是提高版本号了事。
- `localStorage` 是同步 JSON 全量写入，超长探索存档自动保存存在单帧尖峰（已知问题，见 [Known-Pitfalls](Known-Pitfalls)）。
- 服务器侧校验器严禁 `Number(null)` 式强转（见玩家档案一节）。
- **localStorage 不可用**（iframe 嵌入、第三方 Cookie 拦截、隐私模式）时访问本身会抛 `SecurityError`：`SaveSystem` 的读槽/删槽/列表全部包在 try/catch 里按「空槽」处理，主菜单不在启动阶段崩溃（Build 66）。
- **房间存档文件名**：`store.roomFileName` 与内存房间名共用 `toWellFormedText`（先截断 40 再折叠孤立代理项为 U+FFFD），保证两个不同房间名不会落到同一文件；备份按精确前缀匹配，回退目录同样尊重 `TIDERIFT_DATA_DIR`（Build 65/66）。

> 素材来源：README §架构要点、§已知限制（联机）、§Docker 部署；src/core/SaveSystem.js（`SAVE_VERSION` / `normalizeSaveData` / `exportSlotRaw` / `importData` / `extraContent` / `dimensionIndustry` / `player.echo` / B66 读槽 try/catch）、src/core/SaveTransfer.js（gzip 信封 / 32MB 上限 / 深层净化 / 文件大小前置检查）、src/player/Inventory.js、src/core/Settings.js（`language` 字段与白名单清洗）、src/entity/PlayerSkin.js（skin prefs）、src/player/Game.js（终局状态字段 / B65 `Player.resetForWorld` 调用）、src/core/Journal.js / Waymarks.js / RaceTracks.js / Blueprints.js / Ruins.js / Phenomena.js（B34–B37 字段序列化与净化入口）、src/player/TntSystem.js（点燃态不入账本）源码核对；server/store.js（S2 坏档归档 / S3 原子落盘 / B34–B36 房间账本快照 / B50 `TIDERIFT_DATA_DIR` / B51 `extraContent` 与 `dimensionIndustry` / B65/B66 `toWellFormedText` 与精确备份前缀）、src/content/ExtraContent.js（清单规范化与序列化）、src/core/Magic.js（`MAGIC_LIFECYCLE`）、src/player/IndustrySystem.js（潮工状态只含槽位与进度）、src/core/ProgressState.js（`progress` 形状与净化）、src/player/ProgressSystem.js（事件上报）、server/config.js（B50 配置目录同源）、server/room.js（空气显式入账、漏斗索引、熔炉清理、队伍会话内存、y 坐标守卫）、server/stats.js（环形采样不落盘）源码核对；docs/agent-notes/progression.md、docs/agent-notes/multiplayer.md、docs/agent-notes/extra-content.md（§6.3 存档与导入、§7.4 落盘、§12.3 冷却位、§14.2 过载账本）、docs/agent-notes/infrastructure.md（B50 数据卷）、docs/agent-notes/ui.md（localStorage 前缀兼容面、ItemDefs 注册名兼容面、B43 存档导出/导入）、docs/agent-notes/world.md（复潮持久化三路）；GitHub Releases alpha-build-14 / 18 / 19 / 23、beta-build-31 ~ 66
