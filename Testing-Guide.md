# 测试指南

面向贡献开发者的测试体系说明。项目**无测试框架、无 lint、无 typecheck**，所有回归由三类自建测试覆盖：**服务器回归套件**、**客户端确定性测试**与**浏览器手工/eval 探针验证**。前两类由一键跑批入口 `./server/run-all-tests.sh` 统一驱动并进 CI；第三类是人工/agent 驱动的冒烟验证，产出需人工复核，不进 CI。

## 测试体系总览

| 类别 | 位置 | 数量 | 依赖 | 进 CI |
|---|---|---|---|---|
| 服务器回归套件 | `server/test-*.mjs` | 31 | 真实 LAN 服务器（`test-store` / `test-journal` / `test-waymark` / `test-race` / `test-blueprint` / `test-ruin` / `test-flow` / `test-furnace` / `test-extra-content` / `test-industry` / `test-magic` / `test-extra-synergy` / `test-extra-matrix` 为纯 node 直跑或 `Room` 直接实例化；`test-emote` 是纯 node 的白名单/转发断言） | 是 |
| 客户端确定性测试 | `tests/*.mjs` | 125 | 无（纯 node 直跑） | 是 |
| 浏览器手工 + eval 探针 | 无固定文件 | — | Vite dev server（5173）等真实页面环境 | 否 |

三类测试分工：确定性测试锁**世界生成与内容表**的确定性（联机各端一致的地基）；服务器套件锁**联机协议与管理面板**行为；浏览器验证覆盖**渲染/音频/UI** 等只能在真实页面观察的部分。

## 服务器回归套件（31 个）

逐套件运行前先启动服务器（`node server/index.mjs` 或 `./start.sh server`），**`test-store`、B34–B36 的账本套件、B51–B56 的额外内容 / 工业 / 魔法 / 联动 / 矩阵套件、以及 B63 的 `test-emote`**无需服务器，可直接跑（部分直接实例化 `Room`）：

| 套件 | 覆盖 | 需要服务器 |
|---|---|---|
| `node server/test-mp.mjs` | 协议端到端 34 项（方块/玩家/掉落物/怪物/红石/多房间/命令） | 是 |
| `node server/test-store.mjs` | 世界落盘往返 15 项 | 否 |
| `node server/test-admin.mjs` | 管理面板 API 26 项 | 是 |
| `node server/test-stage5.mjs` | 世界内换房/重建世界/时间戳插值 16 项 | 是 |
| `node server/test-stage6.mjs` | 手持物品/死亡掉落物/鉴权过期与日志 20 项 | 是 |
| `node server/test-stage10.mjs` | RTT/快捷栏同步/掉落归属锁/多账号轮换 41 项 | 是 |
| `node server/test-stage11.mjs` | 白名单/权限/挥动联动/头顶快捷栏/抖动自适应 45 项 | 是 |
| `node server/test-dim.mjs` | 联机维度同步（维度化账本隔离/按维度转发） | 是 |
| `node server/test-t5.mjs` | 容器（箱子）账本协议 + 挖必掉 | 是 |
| `node server/test-idea2.mjs` | 箭矢/凋灵之首事件同步 16 项 | 是 |
| `node server/test-profile.mjs` | 玩家档案（上报收录/落盘/恢复）22 项 | 是 |
| `node server/test-idea4.mjs` | 房间设置开关/限速/备份 42 项 | 是 |
| `node server/test-skinlog.mjs` | 客户端皮肤拉取日志（IP + 用户名 + 结果写入 `/api/logs` 的 `skin-fetch` 条目） | 是 |
| `node server/test-reconnect.mjs` | 重连维度恢复握手与恢复前消息门控（Build 33：`world_ready`/`world_resumed` 顺序、档案位置维度优先、失效回放取消） | 是 |
| `node server/test-hardening-net.mjs` | Build 32 轮 5 网络层加固：S6 限速扩档 / S7 皮肤端点加固 / S10 删房清理 / S11 协议版本校验 / S12 心跳热生效 | 是 |
| `node server/test-hardening-edge.mjs` | Build 31 批次一边界加固 22 项：畸形 Host/URL 不崩服（400/500 兜底）、重复建房不夺 host、CREATE/JOIN 无跨房间幽灵成员、房间名 40 字符口径 | 是 |
| `node server/test-hardening-store.mjs` | Build 31 批次一落盘加固 25 项：tmp+rename 原子替换、畸形快照不崩服、坏档归档 `corrupt/`、restore 内层逐项校验 | 是 |
| `node server/test-journal.mjs` | B34-A 房间共享标记：清洗、分享广播、同内容幂等、owner/operator 删除权限、账本上限 256、写入限速、落盘往返、旧档兼容（直接实例化 `Room`，不需要起服） | 否 |
| `node server/test-waymark.mjs` | B34-B 航路账本 34 项：键与阶段清洗、严格顺序、并发同阶段先到者胜、维度门控、上限 96、令牌桶 30、落盘往返、坏项兼容 | 否 |
| `node server/test-race.mjs` | B34-C 赛道与成绩 73 项：赛道清洗与上限、修订号递增与旧成绩清理、逐人成绩、删除权限、快照往返 | 否 |
| `node server/test-blueprint.mjs` | B35-E 共享蓝图：尺寸/体积/压缩串超限拒绝、服务端重算维度与作者、修订与删改权限、快照往返 | 否 |
| `node server/test-ruin.mjs` | B35-D 遗迹账本：键清洗、维度一致、单向入账、全房一次性领取（先到者得）、限速与上限、op 重置、快照往返 | 否 |
| `node server/test-flow.mjs` | B36-F1 漏斗 16 项：服务器真搬货 + `by:0` 广播、客户端改写被拒并回滚、第 65 个漏斗被拒并提示 | 否 |
| `node server/test-stage12.mjs` | B38 三件套 37 项：`stats.js` 纯模块（定长环形 / 总量累加 / 空房回收 / 脏值丢弃）、`/api/stats` 端到端计数与采样、viewer 可读而非 GET 仍 403；私聊与队伍分流（未组队提示不外泄、`TEAMS` 广播、双人队伍、离线私聊提示、退队后收不到、队长退队解散、满 8 人拒绝第 9 人） | 是 |
| `node server/test-furnace.mjs` | B36-F2 熔炉 18 项：`furnace_open` 权威回执、改动按 `by` 广播、服务器产出恰好一份、点燃态方块对齐、漏斗取产物送仓库、挖毁清理与散落 | 否 |
| `node server/test-extra-content.mjs` | B51 R1/R2 额外内容基石 **27 项**：`hello.extras` 能力协商、`create_room`/`join_room` 草稿、`world_info` 权威清单、旧档缺字段回落双关、未知 schema 拒绝加入、换房继承与 `/rebuild` 保留 | 否 |
| `node server/test-industry.mjs` | B51 R3 潮工最小闭环 **42 项**（B52 扩第七段、B53 扩第八段）：关闭工业拒绝写入并回滚、投料/取物权威回执、服务器真的产出、两人同抢不复制、拆机器散落与账本清理、快照落盘与重启恢复、`INDUSTRY_OPEN` 权威状态与指定槽位、切割机产出、离合闸红石优先、128 节点网络读数与超限拒绝 | 否 |
| `node server/test-magic.mjs` | B51 R4 魔法最小闭环 **19 项**（B54/B55 扩展）：关闭魔法拒绝写入与施法、表现只广播给同维他人、冷却内重复丢弃、起点过远拒绝、非法法术/方向拒绝、回响随档案恢复、进阶法术 ID 与越界落点清洗、PvP 封顶仍按基础烬矢满蓄 | 否 |
| `node server/test-extra-synergy.mjs` | B56 R1/R2 双开联动 **41 项**：单开房间拒绝压印机写入与丢弃联动法术；双开房间写入、广播、计时不重置、够不着/指着轴拒绝、4.2 秒内出货、拆机散落、两人同抢不复制 | 否 |
| `node server/test-extra-matrix.mjs` | B56 R3 四组合世界规则矩阵 **48 项**：四种清单的创建与能力协商、缺模块客户端被点名拒绝、旧客户端只在双关房间放行、联动写入判定、换房继承、重建保留清单换种子、离开重进从落盘恢复 | 否 |
| `node server/test-emote.mjs` | B63 表情动作 **118 行**（纯 node 直跑）：`MSG.EMOTE` 白名单校验（未知 id 丢弃）、同维度转发且不含发起者、跨维度不转发、限速走 `chat` 档、不进账本/不落盘 | 否 |

> 上表来自 README §回归测试，已逐一核对 `server/test-*.mjs` 文件实际存在。

## 客户端确定性测试（125 个）

全部位于 `tests/`，node 直跑无需服务器（CI 经 `run-all-tests.sh` 调用，125 个全部注册进 `PURE_NODE_SUITES` 数组——**清单以脚本内数组为准，新增套件只加一行**）。断言方式统一：经 `tests/harness.mjs`（Build 32 起唯一框架，`framework-guard` 元断言保证无第二份 runner 样板）逐条打印 `PASS`，任一断言失败打印 `FAIL` 并 `process.exit(1)`；Game.js 级套件另配 `tests/lib/game-env.mjs` 假环境（见下表）。下表按 `run-all-tests.sh` 的执行顺序列出：

| 文件 | 断言内容 |
|---|---|
| `structure-determinism.mjs` | 结构生成：同 seed 双次区块字节一致、生成顺序无关、跨区块结构连续、单区块耗时在预算内 |
| `loot-determinism.mjs` | 战利品/交易表：chestLoot 按 (seed, 表, 坐标) 双次逐字节一致、村民交易表结构合法、两端独立求解 chests 注册表完全一致 |
| `cave-determinism.mjs` | 自然洞穴：同 seed 双次区块字节一致、空腔密度合理（2%-12%）、基岩层与水下防倒灌壳保护规则、单区块耗时预算 |
| `biome-determinism.mjs` | 主世界群系：同 seed 群系/高度双次一致、抽样顺序无关、七群系全部在场且占比合理、高山海拔锚点、相邻列高度连续 |
| `dimension-determinism.mjs` | 已实现维度（下界等）地形：确定性、生成顺序无关、出生点安全 |
| `biome-scale-determinism.mjs` | 群系规模档位：small 档与旧版生成逐字节一致、档位单调放大、非法配置清洗兜底 |
| `portals-unit.mjs` | 传送门逻辑（假 World 内存方块表）：框校验/填充/拆门/自动返程门/账本搜门（含末地环） |
| `nether-fortress.mjs` | 下界要塞：维度作用域/记录自洽/布局确定性/区块落地/战利品表 |
| `nether-mobs.mjs` | 下界怪物：类型注册/模型一致/生成表分布/中立悬浮标记 |
| `end-islands.mjs` | 末地外岛：群系在场/密度带宽/锚点确定性/群系方块同源 |
| `end-dragon.mjs` | 末影龙：类型注册/柱顶水晶/DragonAI 状态机/击败链路/末地门控 |
| `end-gateway.mjs` | 龙败奖励链：折跃门注册/选址/建门/角度配对/返程喷泉门/幂等门控 |
| `end-city.mjs` | 末地城：方块/潜影贝注册/选址漏斗/落地/箱子三向/loot 保底/确定性 |
| `aether-structures.mjs` | 天域三结构：维度作用域/选址漏斗/落地/箱子三向/loot/确定性 |
| `aether-mobs.mjs` | 天域生物：类型注册/模型/生成表分布/悬浮被动标记 |

**Alpha Build 14 – Beta Build 29 新增（23 个）**：

| 文件 | 断言内容 |
|---|---|
| `aether-content.mjs` | 天域篇内容：方块/物品注册、石碑九章、名称 11 列、MobTypes 全员 names 覆盖 |
| `aether-boss.mjs` | 守誓巨像：注册/三阶段状态机只进不退/风弹与震地/图腾配方 |
| `i18n-parity.mjs` | 10 语言包键集与占位符全量对齐 + 静态/动态键（碑文/lore/群系名）覆盖审计 |
| `nether-steles.mjs` | 烬火纪碑文 4 章、石碑注册与维度计数 |
| `nether-structures.mjs` | 潮火之炉：选址漏斗/落地/碑位三向/FORCED 保底/确定性 |
| `overworld-steles.mjs` | 雨土纪碑文 3 章、苔纹石碑注册 |
| `overworld-structures.mjs` | 潮冢与村庄/要塞碑位：河段命中/水填语义/碑位三向/bbox 不外扩 |
| `end-steles.mjs` | 彼岸碑文 2 章、拾遗者 lore、龙留白断言 |
| `end-structures.mjs` | 拾遗者石环与守望界碑：密度/主岛硬编码位/折跃门与群系边界不变量 |
| `endgame-content.mjs` | 终局内容：原初祭坛/纹章注册、候潮章、append-only 纪律 |
| `endgame-tide.mjs` | 四界同潮演出：段配置/包络确定性/停写回落/接线绊线 |
| `endgame-finale.mjs` | 听潮仪式：门控真值表/纹章发放/`finaleDone` 持久化/成就横幅与佩戴 |
| `whale-barrow.mjs` | 鲸骨冢：注册/solve 确定性/归云章留白/风柱穿门 |
| `build20-fixes.mjs` | 石碑四格/中键取物/创造不可激怒/F5 三视角/永昼泄漏等七连修复 153 断言 |
| `build21-skins.mjs` | 皮肤：partRects/双层 overlay/`skin_set` 协议/Mojang 代理/回退链 391 断言 |
| `build22-fixes.mjs` | Build 22 修复批次回归（overlay 对齐/体素光染色等） |
| `build23-menu-lan.mjs` | 主界面 LAN 状态组件/皮肤输入框自适应/跑批自动清理 **126 断言**；Build 50 扩入 `defaultLanHost()` 同源推导（http/https、file: 与无 location 回退） |
| `build24-fixes.mjs` | Build 24 回归 71 断言：LAN 默认服务器设置（UI 引脚/存储键兼容/编辑不落盘与设为默认绊线/联机页地址输入框移除）、积雪针叶林树修复（双 seed 行为级 + surfaceY 扫描绊线）、i18n +4 键 ×10 包 |
| `build25-fixes.mjs` | Build 25 回归 36 断言：全景单机位（独立机位移除绊线）、树让位结构（`footprintsNear`/margin 3/守卫位于 rand 之后）、村庄农田原版化（行为级）、光照增强默认完整档 |
| `build26-fluid.mjs` | Build 26 流体 88 断言：注册家族与等级语义/扰动触发与静态海洋不流/供给重算与消退升级/相遇固化三条/桶仅舀源/联机批量通道/部分水位几何级断言 |
| `build27-doors-beds.mjs` | Build 27 门床 113 断言：状态家族注册/白名单透传/红石整扇切换/几何（3/16 门板、9/16 床面）/格内碰撞与 auto-jump 门禁/村庄双格门配对/旧存档迁移幂等 |
| `build28-block-textures.mjs` | Build 28 方块材质 251 断言：方块 ID 零漂移钉值 / 状态家族规模 / 白名单逐字段透传 / `faceTex` 四向解析 / `ChunkMesh` 六面 UV 实测 / 多面纠偏清单 / 全局 SVG 引用完整性与可渲染性 / 红石灯真机行为 / 图标链绊线 |
| `build29-rename-icons.mjs` | Beta Build 29 更名与图标 405 断言：更名落地（版本标签/标题/徽章/面板）× 创造栏技术方块过滤 × 等轴判定正反清单 / 三面贴图齐备 / 矩阵·亮度·multiply·缓存·`isStale` 绊线 / 7 站委托 / 旧图标链仅剩一处 |

**Beta Build 30 – 33 新增（14 个）**：

| 文件 | 断言内容 |
|---|---|
| `build30-water-exit-air.mjs` | Build 30 体验批次 42 断言：水中上岸助推（贴岸逐帧上爬/翻沿上岸/两格高墙不助推/潜游与坠水掠墙不干扰）/ `bodyInWater` 浸水判定 / 陆上 auto-step 保持 / 氧气原版口径（满氧 15 秒·溺水 2 血每秒·帧率无关）/ 接线绊线 |
| `leak-guards.mjs` | 资源释放回归守卫 51 断言（Build 31 批次二 + 轮 6 F5）：`unloadChunk` 三 mesh 释放 / `InventoryScreen.dispose()` 接线 / 光标层组合件契约 / `_disposeWorld` 单点收口 |
| `version-pin.mjs` | 版本钉值唯一来源 7 断言（Build 31 批次三）：`BUILD`/`VERSION_LABEL` 断言 + tests/ 无第二处字面量版本钉值的元断言（其余套件一律引用常量） |
| `framework-guard.mjs` | 测试框架元断言 8 断言（Build 32 轮 7）：`tests/harness.mjs` 与 `server/test-lib.mjs` 各一份存在 / 无第二处本地 runner / 无复制粘贴失败样板 / 每个套件都 import 本侧框架 / 套件数量下限防假绿 |
| `room-persist-replay.mjs` | 落盘节流 + 账本回放打包 45 断言（Build 32 轮 5）：`Room` 直接实例化不依赖服务器进程 |
| `net-message-guard.mjs` | 客户端消息入口防御 18 断言（Build 32 轮 5 S13）：`parseServerMessage` 脏输入 + `_handle` 空值不抛 |
| `ray-sphere.mjs` | 共享球体射线纯函数 740 断言（Build 32 轮 6）：命中/未命中/背向/相切/非单位方向口径 + 帧射线缓存与 UI 阻断清单唯一性 |
| `world-mod-index.mjs` | 修改方块账本分桶索引与热路径坐标键 359 断言（Build 32 轮 6）：索引一致性 + 与旧全量扫描实现等价性对照 |
| `mob-ray-select.mjs` | 怪物球体射线选择 + dispose 复用 + Boss 列表 2310 断言（Build 32 轮 6）：与改前逐字实现随机对拍 + 源码唯一性断言 |
| `cw1-mesh-stability.mjs` | CW-1 区块边界稳定态收敛 34 断言（Build 32 补网）：缺邻居构建 → 反向标脏 → 重建与参照构建逐顶点一致 |
| `ui-audio-smoke.mjs` | `src/ui` + `src/audio` import 冒烟 91 断言（Build 32 轮 7）：最小 DOM 壳下全量 import + 跨模块具名导出核对 |
| `game-behavior.mjs` | Game.js node 级行为回归 218 断言（Build 32 轮 8 起）：boot/帧循环/射线链/生存挖掘/重开生命周期/地形确定性/床重生点保留（B32-7/8）/无人守契约；假环境见 `tests/lib/game-env.mjs` |
| `net-block-ledger.mjs` | Build 33 空气方块入账 9 断言：远端方块修改写本地账本 + 区块卸载重载后保留且不回环 |
| `net-reconnect.mjs` | Build 33 重连恢复 13 断言：握手顺序、档案位置优先级与世界门控 |

**Beta Build 34 – 37 新增（9 个，全部本地实跑核对断言数）**：

| 文件 | 断言内容 |
|---|---|
| `journal-unit.mjs` | B34-A 四界游记 129 断言：文本/坐标/颜色清洗、发现幂等键、上限丢最旧、36 进制压缩串序列化往返与坏项跳过、揭图跨格去重、个人与共享标记 |
| `waymarks-unit.mjs` | B34-B 旧航路 53 断言：阶段定义、键与名称清洗、递增一次性、序列化往返与上限 96、材料缺口、**同种子双端解出同一塔锚点与同一"下一座航路"**（半径 0 如实返回 null） |
| `race-unit.mjs` | B34-C 御风竞速 97 断言：赛道清洗与校验（点位 3–12 / 单段 ≤512 / 坐标量级）、修订号与旧成绩分离、顺序检查点判定（乱序/折返/高速穿过）、取消与超时、用时格式化 |
| `blueprint-unit.mjs` | B35-E 建筑蓝图 58 断言：模型清洗、规范 RLE 往返与上限（边长 32 / 体积 32768 / 串 16KB / 名称 24 / 每集合 24 张）、两次框选捕获、材料需求统计、个人与房间集合 |
| `ruin-unit.mjs` | B35-D 可解遗迹（阶段 1）206 断言：三套机关推导（水线/灯/槽）、判定与缺失项、状态机单向、0.25s 节流、结构几何与推导一致、维度作用域 |
| `ruin-reward.mjs` | B35-D 可解遗迹（阶段 2）204 断言：纪念方块/铭牌注册与纹理、奖励蓝图生成与缓存副本、领取去重、i18n 动态键、**解封只走 `World.setBlock`**（写入次数 = 解封格数 = 本地钩子触发次数）与"不直接写 chunk"源码绊线 |
| `hopper-unit.mjs` | B36-F1 漏斗 61 断言：方块 id 钉值（217–220）、配置白名单、朝向语义、先出后进、满/空/不可堆叠、一堆 tick、`touched` 去重、确定性 |
| `furnace-unit.mjs` | B36-F2 熔炉 112 断言：id 钉值（71/200–206 与点燃态）、烧炼语义、大步长追赶有界（钳 1s）、漏斗进出料路由（燃料槽优先 / 下方只取产物）、快照恢复、权威 tick 产出与点燃态切换、挖毁散落 |
| `phenomena-unit.mjs` | B37-G 潮候 95 断言：四维窗口互不重叠、预兆 60 秒随 `dayLength` 折算、阶段边界与跨午夜回绕、观测累计（8 秒门槛 / 两倍速回退 / `dt=0`）、锚键清洗、游记桶去重与一次性纪念、铭牌方块、**红线源码守卫（`PhenomenaView` 无 `setBlock(`）** |

**Beta Build 38 – 49 新增（22 个，全部本地实跑核对断言数）**：

| 文件 | 断言内容 |
|---|---|
| `build39-greedy-mesh.mjs` | B39 贪心合并 11 断言：均一平板合并到 6 面、天光切分不合并、`aUvTile` 对齐、平铺跨度、合并采样与逐面采样逐点一致（误差 < 一个纹素的 1%）、Worker 路径绊线 |
| `build40-greedy-uv-axis.mjs` | B40 u/v 轴 6 断言：用**独立 oracle** 从顶点几何反推纹理 u/v 跨度，守 8×16 非方形平板 / 浮空薄板六面 / 天光切分；自发光面 rep 恒为 (1,1) |
| `build41-skin-uv.mjs` | B41 皮肤六面 5 断言：144 个角色空间角点对拍 skinview3d 参考表 + 旧翻转负控（回退时不一致全部落在 T/B/Bk） |
| `build41-legacy-skin.mjs` | B41 legacy 64×32 11 断言：左肢镜像补位、overlay 直拷、hat 不被顶替、无空洞、只有 64×32 判为 legacy、算子顺序 |
| `build41-fp-arm-uv.mjs` | B41 第一人称手臂 9 断言：六面各就各位、长轴 Y、旋转后手在远端、正面朝上、面表与 `partRects` 键集一致、负控 |
| `build41-skin-candidates.mjs` | B41 取皮肤候选链 **17 断言**（B50 扩 ④ 条）：同源 origin 优先与同址去重、HTTPS 无混合内容、无 origin 不生成同源项、Pages 不再试 3001、镜像顺序（minotar → mc-heads）、URL 编码、混合内容约束 |
| `build41-soul-camera.mjs` | B41 灵魂出窍 22 断言：位姿分离、相机跟随、穿墙、退出复原、viewMode 复原、六处收口幂等、门控与**身体区块常驻**绊线 |
| `build42-panel-settings.mjs` | B42 面板与设置 80 断言：三段式布局与不可压缩项、矮视口整块滚动、自动跳跃开关（只对玩家生效 / 怪物恒开 / 水中助推不受控）、更名与 i18n 绊线 |
| `build43-save-transfer.mjs` | B43 存档导出/导入 **621 断言**（全套件最大）：gzip 往返、magic 三分支、裸档兼容、V1 迁移、跨版本拒绝、六类脏数据净化、原型污染、解压炸弹 32MB、文件名、`SaveSystem` 读写与配额、菜单接线、i18n 10 包 |
| `build44-anim-humanoid.mjs` | B44 玩家动作器 46 断言：相位=位移积分、停步每帧变化有界、腾空/游泳/飞行权重与互斥、落地包络、冲刺前倾、挖掘叠加、姿态符号、确定性 + 无 NaN + dt 钳制 |
| `build44-anim-fp-hand.mjs` | B44 第一人称手 35 断言：静止/bob/挥动包络/连续挖掘/换手抬起/跳跃下落落地/游泳/冲刺/拉弓/关闭 bob/确定性与接线 |
| `build44-mob-rig.mjs` | B44 怪物骨架 50 断言：部件几何与独立 oracle 逐顶点对拍、pivot 规则全表、体型判定全表、六种动作模板、攻击/受击/追视钳制、确定性、装配绊线 |
| `build45-slot-backdrop.mjs` | B45 盔甲槽纹样 18 断言：空槽显示 / 有物品隐藏 / 无图标 / 无元素、**不写 `background` 简写**、接线绊线 |
| `build45-mob-turn.mjs` | B45 转身平滑 30 断言：角度归一、跨 ±π 接缝走短边、单步限速、落位不过冲、180° 用时、接线绊线 |
| `build46-grass-path.mjs` | B46 草径 52 断言：尾部追加与 ID 零漂移、形制 15/16 与 `cellBox`、创造分类、十一语、**真村庄两种变体 120 个道路采样点全是 grass_path**、铲子分支绊线 |
| `build46-fp-arm-overlay.mjs` | B46 手臂袖子 47 断言：overlay 区域钉值（classic `(44,36,4,12)` / slim 3 宽）、`overlayScaleFactor` 数值与非法输入、六面 UV 全不同于 base（负控）、真 `FirstPersonHand` 换肤后的父子关系/缩放/材质/同贴图、重复换肤只留一层且各 dispose 一次 |
| `build47-mob-death.mjs` | B47 死亡动画 39 断言：逐 tick 与独立 oracle 对拍、单调/钳位/NaN、单帧推进帧数、红光衰减、躺平姿态语义（Rz(π/2) 后身体各点 y≈0）、旧三件套退场绊线 |
| `build47-fly-lean.mjs` | B47 飞行前倾 25 断言：悬停基准、起步首帧增量、0.1/0.5/1 秒三点、停止过渡、**帧率无关**（30/120fps 一致）、模式切换连续、旧"速度直映"表达式绊线 |
| `build47-grass-path-tex.mjs` | B47 草径贴图 23 断言：直接解析 SVG 像素——黄化草色（r≈g、蓝占比低）、每列草唇 2~4px、与草方块/泥土可区分、注册零漂移 |
| `build48-bed-door.mjs` | B48 床与门 78 断言：3 个 seed 的床头尾配对且同朝向、床格未被陈设覆盖、开门窗口 ≥0.38（实测 0.4 居中）、关门挡人、小台阶不受自动跳跃门控、实体物理 |
| `build48-tnt.mjs` | B48 TNT 81 断言：方块表 223、衰减与免疫（基岩/黑曜石）、4 秒引信帧率无关、幂等（重复点燃不重置）、区块未加载冻结、连锁错峰、红石只点燃、归一化、怪物伤害、接线 |
| `build49-debug-hand.mjs` | B49 调试屏与手臂 101 断言：朝向/区块/时钟/帧率计/大数字与定点小数、文本行组装、**无背景框与无边框源码绊线**、真 `FirstPersonHand` 手臂显隐、`resetForWorld` 三项复位 |

**Beta Build 51 – 56 新增（21 个，全部本地实跑核对断言数）**：

| 文件 | 断言内容 |
|---|---|
| `extra-content-unit.mjs` | B51 R1 额外内容基石 98 断言：清单规范化与旧形态回落、未知 schema 拒绝、归属元数据清洗与 fail-closed、配方（合成 + 烧炼）闸口、结构闸口与维度过滤同点、`World` 清单同源、无全局串状态、**全关基线夹具**（种子 20251123 的 9 区块采样滚动哈希） |
| `docker-image-files.mjs` | 镜像服务器文件清单 18 断言：入口 import 闭包 ⊆ runtime `COPY` 列表、`COPY src` 红线、负控（清单外的文件会被抓到） |
| `industry-unit.mjs` | B51 R3 潮工最小闭环 74 断言：方块 ID 钉值（224–226）、归属与配方、拓扑分量与 128 超限、锅炉点火与空桶回收、供需效率降速、槽位动作、`dt` 钳制与确定性、状态清洗、存档与导入净化、接线绊线 |
| `magic-unit.mjs` | B51 R4 四潮回响最小闭环 70 断言：仪台与焦点 ID 钉值（227 / 141–143）、11 语名字、配方归属、回响钳制与调谐、施法五关真值表、风步落点裁剪、冷却、形状校验、存档与档案清洗、接线绊线 |
| `build52-industry-unit.mjs` | B52 R1 潮工生产网络 132 断言：228/229 ID 钉值、切割/碎石配方类型互不回退、网络闸门与环路与跨维、副产物确定性、指定槽位、机器状态原因、清洗与存档、纹理键 |
| `build52-machine-ui.mjs` | B52 R2 机器界面 112 断言：停转原因与槽位文案全覆盖、界面数据与算法同源、右键与潜行分流、`INDUSTRY_OPEN` 与槽位归属校验、生命周期接线 |
| `build52-network.mjs` | B52 R3 网络不变量 34 断言：离合闸红石观察纯函数、断开保温不丢料、两线并行、拆轴只影响子网、接线绊线 |
| `build53-filter-hopper.mjs` | B53 R1 分拣漏斗 124 断言：230–233 ID 钉值、27 槽不变量、过滤只认同名/空滤全通、过滤格不流动、满箱回退、26 格缓冲、熔炉两向、守恒与确定性、`World` 索引、接线绊线 |
| `build53-harvester.mjs` | B53 R2 收割机 119 断言：234–237 ID 钉值、前后几何、只收成熟作物、产物同源手割、三种安全停止、原子入箱、一拍一格、`World` 索引、接线绊线 |
| `build53-gauge-limits.mjs` | B53 R3 压力表与两道上限 72 断言：238 ID 钉值、读数含锅炉·机器·断路位置、五种表状态、并网规模（含断闸口径）、512/128 常量、文案覆盖、预检与权威回滚绊线 |
| `build53-workshop.mjs` | B53 R4 潮工断坊 76 断言：注册与工业门控、残墙/火把/箱子、断坊碑四行、四格形制、箱子三向 + loot 桶保底、确定性、旧结构随机流不变、布局无工业方块 |
| `build53-soak.mjs` | B53 R4 长时 soak 19 断言：切割机 64 原木精确守恒（消耗 ×6 = 产出）、断网期间进度保温、槽满即停；12000 步整线扰动不变量与确定性 |
| `build54-four-tides.mjs` | B54 R1 四潮齐备 198 断言：144/145 ID 钉值、11 语名字、创造分类、魔法配方只认 magic 且不含工业件、四支法术真值表、`planMend` 不溢出/满血拒绝、`resolveBlinkTarget` 最远可站立点与不越墙不落未加载、落点形状校验、失败不扣回响绊线 |
| `build54-charge-feedback.mjs` | B54 R2 蓄力与反馈统一 253 断言：蓄力插值（0→上限/中点取整/脏值钳制）、费用与冷却不涨、四系都有蓄力收益、9 个失败码的文案与 HUD 脉冲分路、10 个语言包逐个覆盖、蓄力通道与暂停作废绊线、`boltDamage` 真值表（**只有一处取伤害**） |
| `build54-lifecycle-split.mjs` | B54 R3 死亡/换维规则与四类分流 65 断言：生命周期表（死亡/换维都留回响与冷却、清蓄力弹道缓降防护）、冷却清洗、自我效果只作用本人、怪物伤害单点一次、PvP 走既有闸门且墙后不打、远端只表现、换维冷却挂在 `loadData` 顶层的绊线 |
| `build55-echo-ruins.mjs` | B55 R1 四维回响遗迹 348 断言：四类 cell/salt/维度/归属、关魔法零生成、维度隔离、标志材质、水盆恰好 9 格、碑位四格、箱子三向一致、**记录真的写进真实区块**、四表确定性、残片 `FORCED` 且无配方、旧结构随机流不变、残片 ID 146 与十语 lore |
| `build55-advanced-tides.mjs` | B55 R2 四潮进阶 246 断言：四支 handler 复用、费用冷却均高于基础、蓄力只插值 `charged`、ID 147–150、十语 lore、落点上限 22、冷却清洗认进阶、溅射真值表（最近优先/越界剔除/dead 跳过）、**唯一玩家伤害入口**、溅射排除直击目标四条绊线 |
| `build55-echo-narrative.mjs` | B55 R3 回响碑/游记/蓝图 334 断言：四章追加在表尾且旧章不动、十语 16 键、四格碑四向一致、`blueprintFromBlocks` 合法/确定/体素对拍/非法输入、读碑记图接线、游记「回响遗迹」段 |
| `extra-synergy-unit.mjs` | B56 R1/R2 双开联动 338 断言：压印机 id 钉值（239）、双模块归属与单开拒绝、槽位路由、1:1 守恒、缺残片/缺压/产物满、风压超载真值表/账本有界与到期/1.5 倍速且潮压不变、idle 回退不受影响、协议目标格、接线绊线、10 语文案 |
| `extra-matrix.mjs` | B56 R3 四组合世界规则矩阵 137 断言：四种清单各自的创建/读取/导入导出/屏幕与配方可见性/门控真值表/换维透传/无串扰 |
| `build56-perf.mjs` | B56 R4 性能与资源收尾 39 断言：全关世界零常驻、满预算 512 方块的 tick 与拓扑重建预算、过载线性扫描、弹体池上限 24 与粒子池 1600、`dispose()` 与机器界面释放 |

**Beta Build 57 – 58 新增（4 个，全部本地实跑核对断言数）**：

| 文件 | 断言内容 |
|---|---|
| `build57-polish.mjs` | B57 打磨 77 断言：创造栏固定高度（505 / 320 算式与页签切换不跳）、回响条与蓄力条 `-430px` 与翅翼间隔 8px、寻路纯逻辑（三分类 / 宽体采样 / 轴向绕行）与**真实 `Mob + EntityPhysics` 仿真**（1 格台阶上到、2 格墙绕过且全程不原地起跳、1×1 柱绕过、两遍确定性一致）、全景种子与六面贴图单机位、`.gitlab-ci.yml` 作业形状与**本地环境禁词**扫查 |
| `build58-tutorial.mjs` | B58 R1 教程 94 断言：12 章表与文本键、条件 DSL 真值表、渐进解锁与一次性、开局静默解锁、额外内容闸口（关模块不显示不判定）、进度净化与序列化、横幅队列、存档与导入、换维透传绊线、**世界观禁用词**、事件接线绊线、`ProgressSystem` stub 行为 |
| `build58-achievements.mjs` | B58 R2 成就 54 断言：19 项表与分组（14 + 2 + 2 + 1）、条件真值、一次性、额外内容闸口、横幅文案与同帧排序、手册成就页 `???` 与计数、存档净化、事件接线（含失败路径不计数）、世界观禁用词 |
| `build58-inventory-gap.mjs` | B58 R3 创造栏行距 15 断言：`align-content: start` 与 `scrollbar-gutter: stable` 绊线、44 + 2 行距几何契约（修复前 104.66px 的病态拉伸不可能复现）、6 行 / 54 格可见阈值、B57 固定高度常量不变量、`align-content` 只改创造栏一处 |

**Beta Build 59 – 64 新增（17 个，全部本地实跑核对断言数）**：

| 文件 | 断言内容 |
|---|---|
| `build59-lighting-model.mjs` | B59 R1 光模 79 断言：天光/方块光曲线单调与端点、NaN 与越界钳制、调色板常量、`evaluate()` 与 LUT 逐格一致 ±1、`GFX_TIERS` 能力表、粒子/Game/PanoramaBake 同源绊线 |
| `build59-entity-light.mjs` | B59 R2 实体统一材质 61 断言：Lambert 全退场绊线、`cloneEntityMaterial` 保留注入、六面数组材质、受击闪光、7 处接入、夜间实体与地形同亮度公式 |
| `build59-sky-atmos.mjs` | B59 R3 天空大气 68 断言：stops 插值/越界、太阳光晕色、平色路径与旧纯色球一致、雾取地平线、高度雾在 `uFogHeight=0` 时逐字等价、**每个 GLSL `uXxx` 都有声明**的绊线 |
| `build59-shadow.mjs` | B59 R4 方向光与软阴影 42 断言：太阳/月亮双路系数、PCSS blocker 与半影、月光切 `-sunDir`、反射按需门控、`world.chunks` 是 Map 的遍历绊线 |
| `build59-water-lightcolor.mjs` | B59 R5 水体 27 断言：水深色表单调、24 格上限、八度波纹与视角振幅、菲涅尔混合区间、彩色光未做时的兜底 |
| `build60-light-color.mjs` | B60 R1 彩色光数据层 63 断言：18 种光源色号钉值、色号 0 与 `uTorchTint` 同值、归一化只改色相、`mixIndexOf` 近似混合、色号 0 未染色不发分配、世界 `setColoredLight` 重跑光照 |
| `build60-light-color-mesh.mjs` | B60 R2 渲染层 49 断言：`aBlockColor` 属性、四角只取有色格并重新归一化、颜色参与贪心合并判据、Worker 载荷、设置开关 |
| `build61-shadow-backface.mjs` | B61 背光面 17 断言：`shadowL` 取当前有效光源方向、朝向门控在 `#ifdef USE_SHADOWMAP` 区内、保留 `receiveShadow`/天光前置条件、实体同源、负控「不得用 `dot(n, sunD)`」、定义早于使用 |
| `build62-mob-target.mjs` | B62 索敌 16 断言：旧目标释放、苦力怕引信清除、管理器即时清理不影响别的目标、三个 Boss 不俯冲不齐射、生存玩家对照 |
| `build62-progress-lock.mjs` | B62 进度冻结 24 断言：默认值/往返/旧档兼容/非法值丢弃、`removeUnlock`/`clearUnlocks`/`setLocked`、**冻结后条件已满足也不再自动解锁** |
| `build62-sneak.mjs` | B62 蹲伏 35 断言：1.8↔1.5 碰撞、眼高指数过渡、移速 ×0.3、禁止疾跑、防坠边（平台/床/台阶）、头顶站不起保持蹲、跨存档复位、射线/入水/弹道都用 `player.eyeHeight` |
| `build62-ui.mjs` | B62 界面 24 断言：创造档右键工作台走 3×3（断言分支顺序）、主界面精简（副标题与键位块移除、按钮组补偿）、T 恤皮肤图标、favicon SVG/PNG 同点阵 |
| `build63-emote.mjs` | B63 表情 111 断言：六种预置 id 钉值、`emoteWeight` 包络（0.24/0.32）、时长必须大于淡入淡出之和、最上层混合与增量通道、鞠躬脚不陷地、`reset()` 清动作、联机白名单与限速 |
| `build63-release-notes.mjs` | B63 发布说明生成 56 断言：Conventional Commits 分组、未知 type 归「其他」、`--platform gitlab` 不列产物表、对比链接形态、`--log` 三种行格式、坏输入退出码 |
| `build63-rtl.mjs` | B63 RTL 61 断言：`applyLocaleDirection` 写 `<html dir/lang>`、`anchorToSide` 换边、`pinLtr` 钉死槽位、`autoDirection` 用户内容、监听器只在变化时触发、源码绊线（贴边元素不得写死 `left:10px`） |
| `build64-cross-double-sided.mjs` | B64 交叉面 21 断言：注册表**全部** `renderType==='cross'` 方块逐个 8 顶点/8 三角形、正面两片同向/反面两片同向、正反 dot=−1、水平 8 方位都有正面、solid/light 仍 `FrontSide`、同族薄片（睡莲/传送门）保持双面 |
| `build64-gitlab-release.mjs` | B64 GitLab 发布 53 断言：`.gitlab-ci.yml` 只由 tag 触发、版本常量核对、`--platform gitlab`、`gitlab-release.mjs` 的 API 根推导与 `CI_JOB_TOKEN`、pages 作业 `pages: true` 与 tag 门控 |

## 一键跑批

```bash
./server/run-all-tests.sh   # 或 npm test（Build 31 起，两者同一入口）
```

CI 与本地共用的同一入口，**任何套件失败整体退出 1**。套件清单不写死数量——纯 node 套件即脚本顶部 `PURE_NODE_SUITES` 数组（新增只加一行），服务器套件即下方循环列表。流程：

1. 先跑全部 **125** 个确定性测试（纯 node，放最前避免占用 3001 端口检查）；
2. 检查 3001 端口空闲（被占用则报错退出，需先 `./start.sh server-stop`）；
3. 清空 `server/world/` 与 `server/config.json`，保证干净状态；
4. `./start.sh server` 起真实服务器，等 3001 就绪（最多 10 秒，超时退出）；
5. 依次跑 **31** 个服务器套件（test-mp → test-store → test-admin → test-stage5 → test-stage6 → test-stage10 → test-stage11 → test-idea2 → **test-emote** → test-profile → test-idea4 → test-t5 → test-dim → test-reconnect → test-skinlog → test-hardening-net → test-hardening-edge → test-hardening-store → test-journal → test-waymark → test-race → test-blueprint → test-ruin → test-flow → test-furnace → test-stage12 → test-extra-content → test-industry → test-magic → test-extra-synergy → test-extra-matrix）；
6. `./start.sh server-stop` 停服；全部通过输出 `RESULT: ALL PASS`；
7. 收尾**自动清除**鉴权账号与测试世界（API 级 + 文件级 `rm server/config.json` + `rm -rf server/world/`，恢复默认无鉴权；Alpha Build 23）。

### Docker 镜像冒烟（独立于回归套件）

`.github/workflows/docker.yml` 的 `smoke` job 在 amd64 上真实构建并起容器，检查：`GET /` 返回客户端、`GET /admin` 返回管理面板、`GET /api/status` 返回 JSON、目录穿越返回 404、`/ws` 完成 `hello → welcome` 握手，以及 `docker restart` 后服务仍可用。它验证的是**镜像装配与同源托管**，不替代 `run-all-tests.sh`；镜像本身不包含 `tests/`、`server/test-*.mjs` 或运行数据，不能在容器里跑回归。详见[Docker 一体化部署](Docker-Deployment)。

## 重要注意事项

### 回归测试非幂等

回归测试对**同一台持续运行的服务器**非幂等，重复跑批会被污染：

- 测试房间与世界存档会累积（遗留 `server/world/*.json`）；
- 鉴权用例会改动口令（`server/config.json` 遗留 adminAccounts）——`test-stage11.mjs` 第 1 用例依赖"鉴权未开启"前提，遗留账号 = 鉴权开启，必炸。

重复跑批前请重启服务器，或清空 `server/world/` 与 `server/config.json`——`run-all-tests.sh` 已自动处理（清状态后起全新服务器；Build 23 起跑批**收尾**还会再清一次，连续跑批更省心）。另注意：跑批**中途**的非幂等仍存在（前序套件 test-admin/stage11 会留下管理账号），后序套件的管理 API 断言必须带 Bearer 头（从 config.json 读未过期账号），否则 401 假阴性。

### 服务器套件时序敏感

- 套件的 `waitFor(p, pred, timeout)` 助手必须**等待并 resolve 具体消息对象**（如 `waitFor(B, m => m.t === 'drop_spawn' && m.name === 'apple')`），不要 `resolve(true)`——CI 与本地时序不同（消息经 waiter 而非 inbox 到达）时，非对象假值会让断言失真；
- 新增用例沿用既有套件的 `waitFor` 模式，不要用固定 sleep 凑时延；
- 提交联机相关改动前**连跑 3 次** `run-all-tests.sh` 压时序，防止偶发竞态漏过单次跑批。

### headless / 浏览器验证口径

- **音频**：headless 听不到声音，断言走引擎内部——eval 动态 `import('/src/audio/AudioEngine.js')`（与页面同模块实例）包一层 `_noise/_tone` 计数，直调事件方法断言调用数；
- **画面**：agent-browser screenshot 对持续渲染的 WebGL 画布可能冻结在旧帧，画面级验证以 `gl.readPixels` 帧缓冲导出为准（render → readPixels → 小画布 → toDataURL）；DOM 截图不受影响；
- **rAF 节流**：headless/后台标签页帧极慢，依赖 requestAnimationFrame 节拍的逻辑会失真——与帧率/时序强耦合的验证（如周期性上行消息、服务端计数类断言）改走 node 套件；
- **指针锁**：playwright 无 pointer lock 能力，ESC 暂停/死亡屏等流程只能 eval 直调 `pauseMenu.show()` / `deathScreen.show()`；agent-browser 能捕获指针锁做真实输入验证，但 agent 驱动不可重复，不进 CI 回归门槛；
- **Vite HMR 实例分裂陷阱**：页面开着时编辑过某模块后，动态 `import('/src/xxx.js')` 裸 URL 会拿到与页面**不同的模块实例**（dev server 给 import 规格永久加 `?t=`）——先 `fetch('/src/main.js')` 提取页面实际 import 的 URL 再 import 同一 URL；生产 build 无此问题。

## 相关页面

- [开发工作流](Dev-Workflow) —— 修改后验证要求、CI、交付纪律
- [架构总览](Architecture-Overview) / [服务器内部](Server-Internals) —— 被测系统结构
- [确定性世界生成](Deterministic-Worldgen) —— 确定性测试锁定的原理背景
- [联机指南](Multiplayer-Guide) / [服务器搭建](Server-Hosting) —— 手动联机验证环境
- [已知陷阱](Known-Pitfalls) —— 各批次踩坑速查

> 素材来源：README §回归测试/§开发命令；`server/run-all-tests.sh`（`PURE_NODE_SUITES` 数组 **125** 项 + 服务器套件循环 **31** 项）；`server/test-*.mjs`（31 个，已核对存在；`test-lib.mjs` 是共用库不算套件）；`tests/*.mjs` 头注释与实跑输出（**125 个纯 node + 31 个服务端本地实跑全绿，`RESULT: ALL PASS`**；B34–B37 九个逐条核对：journal 129 / waymarks 53 / race 97 / blueprint 58 / ruin 206 / ruin-reward 204 / hopper 61 / furnace 112 / phenomena 95；**B38–B49 新增 22 个逐条核对：build39 11 / build40 6 / build41-skin-uv 5 / legacy-skin 11 / fp-arm-uv 9 / skin-candidates 13 / soul-camera 22 / build42 80 / build43 621 / build44-anim-humanoid 46 / anim-fp-hand 35 / mob-rig 50 / build45-slot-backdrop 18 / mob-turn 30 / build46-grass-path 52 / fp-arm-overlay 47 / build47-mob-death 39 / fly-lean 25 / grass-path-tex 23 / build48-bed-door 78 / tnt 81 / build49-debug-hand 101**；**B51–B56 新增 21 个实测断言数：extra-content-unit 98 / docker-image-files 18 / industry-unit 74 / magic-unit 70 / build52-industry-unit 132 / build52-machine-ui 112 / build52-network 34 / build53-filter-hopper 124 / build53-harvester 119 / build53-gauge-limits 72 / build53-workshop 76 / build53-soak 19 / build54-four-tides 198 / build54-charge-feedback 253 / build54-lifecycle-split 65 / build55-echo-ruins 348 / build55-advanced-tides 246 / build55-echo-narrative 334 / extra-synergy-unit 338 / extra-matrix 137 / build56-perf 39；**B57–B58 新增 4 个实测断言数：build57-polish 77 / build58-tutorial 94 / build58-achievements 54 / build58-inventory-gap 15**；**B59–B64 新增 17 个实测断言数：build59-lighting-model 79 / entity-light 61 / sky-atmos 68 / shadow 42 / water-lightcolor 27 / build60-light-color 63 / light-color-mesh 49 / build61-shadow-backface 17 / build62-mob-target 16 / progress-lock 24 / sneak 35 / ui 24 / build63-emote 111 / release-notes 56 / rtl 61 / build64-cross-double-sided 21 / gitlab-release 53；服务端新增：test-emote（B63，纯 node）**；B51–B56 服务端新增：test-extra-content 27 / test-industry 42 / test-magic 19 / test-extra-synergy 41 / test-extra-matrix 48**；B50 本地实跑：build41-skin-candidates **17**、build23-menu-lan **126**；B32 段：build30 42 / leak-guards 51 / version-pin 7 / framework-guard 8 / room-persist-replay 45 / net-message-guard 18 / ray-sphere 740 / world-mod-index 359 / mob-ray-select 2310 / cw1-mesh-stability 34 / ui-audio-smoke 91 / game-behavior 218 / net-block-ledger 9 / net-reconnect 13；`i18n-parity` 现为 **39628 断言**（master 779 = 静态 456 + 动态 323））；`tests/harness.mjs` / `server/test-lib.mjs` / `tests/lib/game-env.mjs`；`docs/agent-notes/multiplayer.md`（B38 L2/L3）、`ui-misc.md`（B43/B45/B49）、`animation.md`（B44–B47）、`docker.md`（B50 镜像冒烟）、`extra-content.md`（B51–B56 全六轮）、`journal.md` / `waymarks.md` / `races.md` / `ruins.md` / `blueprints.md` / `phenomena.md`；`.github/workflows/ci.yml`、`.github/workflows/docker.yml`；GitHub Releases alpha-build-20 ~ 28 / beta-build-29 ~ 64（新增套件断言数）；`docs/agent-notes/rendering-lighting.md`（B59–B61）、`movement.md`（B62）、`ui-misc.md`（B62/B63）、`gitlab-pages.md`（B64）
