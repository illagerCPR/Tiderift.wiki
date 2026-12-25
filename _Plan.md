# Tiderift Wiki 编撰计划

> 本计划由项目现状调研拟定，随编撰进展滚动更新。
> 仓库：`illagerCPR/Tiderift`（本地工作副本 `~/projects/project-mc/`）· 本 Wiki 仓库：`Tiderift.wiki`

## 1. 定位与读者

Wiki 是项目的**权威文档站**，服务于三类读者：

| 读者 | 关心什么 | 对应板块 |
|---|---|---|
| 玩家 | 怎么玩、有什么内容、怎么联机 | 玩家手册 · 世界与生物 · 联机指南 |
| 房主/服主 | 开房、管理面板、运维与排障 | 联机指南 |
| 贡献开发者 | 架构、协议、确定性约束、测试与踩坑 | 开发者文档 |

写作原则：**玩家页讲"是什么、怎么用"，开发者页讲"为什么这样设计、约束是什么"**，两侧互链但不混写。

## 2. 信息源与素材映射

所有页面必须从下列一手素材提炼改写，**禁止臆造参数**；素材未覆盖的细节须回源码核对（`src/`、`server/`、`tests/`），核对不了先标注 `> TODO(核对源码)`。

| 素材 | 位置 | 主要滋养板块 |
|---|---|---|
| README（390 行）与英文版（349 行） | `project-mc/README.md`、`README_en-US.md` | 全站骨架：特性总览、快速开始、联机教程、Docker 部署、操作键位、教程与成就、已知限制 |
| 联机主题备忘（77 行） | `docs/agent-notes/multiplayer.md` | 联机指南（运行形态）、网络协议、服务器内部、架构总览 |
| 各子系统批次踩坑备忘（8 篇约 483 行） | `docs/agent-notes/`（world / rendering-animation / gameplay / progression / ui / extra-content / multiplayer / infrastructure） | 对应特性页的实现细节 + Known-Pitfalls 踩坑集 |
| AGENTS.md | `project-mc/AGENTS.md` | 开发工作流、提交与交付约定、版本发布纪律、Pages 与 Docker 部署策略 |
| 许可证与部署配置 | `LICENSE`、`THIRD-PARTY-NOTICES.md`、`.github/workflows/ci.yml`、`.github/workflows/deploy-pages.yml`、`.github/workflows/docker.yml`、`Dockerfile`、`docker-compose.yml`、`.dockerignore`、`vite.config.js` | License 页、Web-Deploy 页、Docker 部署页、Dev-Workflow |
| 客户端确定性测试（16 个套件） | `project-mc/tests/*.mjs`（10 个领域套件 + 6 个独立/元套件） | 世界生成/结构/群系页面的行为佐证、Testing-Guide |
| 服务器回归套件（6 个域套件） | `server/tests/*.mjs` + `server/tests/run-all-tests.sh` | Testing-Guide、协议页消息清单 |
| 世界观定稿与已交付计划（叙事/设计素材） | `docs/worldview.md`（一潮三分总纲，核对至 Build 23）、`docs/archives/narrative-design.md`（天域篇）、`docs/archives/build-plans.md` | Worldview 页、Nether / The-End / Structures / Mobs 叙事段、Journal / Racing / Blueprints / Automation / Phenomena |
| 源码 | `src/`（player/world/core/render/entity/audio/workers/ui/net/blocks/items）与 `server/` | 参数核对、实现细节兜底 |
| Release 历史 | GitHub Releases | Changelog |

## 3. 页面规划（信息架构）

命名规范：文件名用英文连字符（GitHub Wiki 惯例），页面首行给中文标题；链接一律 `[中文显示](Page-Name)`（gollum 与 GitHub Wiki 双端兼容）。共 57 个内容页 + 4 个导航页，`*` 标记本计划落定后即建的占位页。

### 板块 A · 首页与导航
| 页面 | 内容要点 | 主要素材 |
|---|---|---|
| `Home` * | 项目一图流简介（3 句话）+ 五大板块入口 + 最新 Release 徽标 | README 开头 |
| `_Sidebar` * | 全站目录树（常驻左侧） | 本计划 §3 |
| `_Footer` * | 仓库链接、License/素材声明一行 | — |

### 板块 B · 玩家手册（上手与机制）
| 页面 | 内容要点 | 主要素材 |
|---|---|---|
| `Quick-Start` * | 环境要求、安装、dev/构建/启动命令（start.sh / start.cmd） | README §快速开始 |
| `Game-Modes` * | 创造/生存/旁观三模式差异、飞行、命令存档开关 | README、ui-misc |
| `Controls` * | 全键位表（WASD/E/C/H/T/R/F5/ESC…）+ 观战键位 | README §操作说明 |
| `Graphics` | **画面与光影设置**（B59–B63）：三档 off/basic/full、完整档六项子开关（泛光/体积光/反射/阴影/软阴影/彩色方块光）、完整档看到什么、各端可不同档、已知限制 | src/core/Settings.js、VideoSettings.js、LightingModel.js（GFX_TIERS）、Game.js、rendering-animation.md（B59–B61） |
| `Guide` | **游戏内手册**（B58）：`H` 键与暂停菜单入口、12 章教程的解锁条件与渐进规则、19 项成就全表、进度存 `progress` 与换维透传、联机会话级、额外内容闸口、只讲操作不解读世界观 | progression.md、Tutorial.js、Achievements.js、ProgressState.js、ProgressSystem.js、GuideScreen.js、NoticeBanner/NoticeQueue、SaveSystem.js |
| `Inventory-Crafting` * | 背包/快捷栏、合成、JEI 伴随面板（R 查配方）、潜影盒 | README、ui-misc |
| `Survival-Mechanics` * | 生命/饥饿/经验/盔甲、床与重生点、死亡掉落规则 | survival-items（P1/P2） |
| `Tools-Farming` * | 挖掘工具（速度/等级门控）、桶、耕种（锄地/播种/收获）、弓蓄力 | survival-items（P1/P3） |
| `Redstone` * | 拉杆/活塞/TNT/红石灯等元件与收敛规则 | README、multiplayer 笔记 |
| `Explosives` | 爆炸与 TNT（B48）：合成与获取、三种点燃方式、4 秒引信与闪烁/冻结/取消、爆炸半径与衰减伤害击退、黑曜石基岩免疫、表现（火球/白闪/震屏/音效）、联机口径（点燃走 block_set、引信各端本地、爆炸合批、不落存档） | survival-items（B48）、multiplayer（B48）、TntSystem.js、Explosion.js |
| `Animation` | 动作与动画（B44–B47）：玩家动作器（位移积分相位/五状态权重/落地包络）、第一人称手（换手/跳跃/游泳/拉弓/手持不显手臂）、怪物骨架（pivot 规则/六种体型模板/追视钳制）、转身平滑（期望 vs 渲染朝向/各类型角速度）、类原版死亡侧倒、飞行前倾阻尼、边界清单 | rendering-animation.md、HumanoidAnimator/MobRig/MobAnimator/YawTurn/DeathPose、fpHandPose |
| `HUD` | 屏幕信息与读数（B38 L1 / B49）：左上角信息栏逐行含义、F3 调试屏全字段与三条实现约定（标签英文/10Hz/整帧渲染统计）、按住 Tab 的玩家列表（分区/延迟/队伍标记）、提示条与左下角版本号 | ui-misc（B38 L1/B49）、multiplayer（B38 L1）、DebugInfo/DebugScreen/PlayerListScreen |
| `Blocks` * | 方块图鉴（239 种）：分类 + 获取方式 | blocks/、survival-items |
| `Items` * | 物品图鉴（85 图标）：分类 + 来源 | items/、survival-items |
| `Commands-Panel` * | C 键命令面板：传送/时间/模式/给物品等 | ui-misc（命令面板） |
| `Interface-Language` | 11 种界面语言：切换入口（地球按钮 / 视频设置）、覆盖范围、**阿拉伯语 RTL 全节**（`ui/direction.js` / `anchorToSide` / `pinLtr` / `autoDirection`、canvas 不镜像）；实现要点（t() 原文键 / 名称字典 / 新增语言五步） | Release 5-7、src/i18n/、src/ui/direction.js、ui-misc（Build 5/6/7 与 B63 批次备忘） |

### 板块 B2 · 探索与建造（New Horizon 玩法，批次 12 新建）
| 页面 | 内容要点 | 主要素材 |
|---|---|---|
| `Journal` | 四界游记（N 键）：四维手绘探索地图、抵达才入册的遗迹发现、碑文回看、个人/共享标记、潮候观测栏；存档与联机边界 | progression.md、JournalScreen、build-plans.md |
| `Phenomena` | 潮候现象（B37）：四维现象与可见范围、一天一轮的窗口、60 秒预兆、8 秒观测与两倍速回退、潮候铭牌、开关与红线 | progression.md、Phenomena.js、PhenomenaView.js |
| `Racing` | 御风竞速（G 键）：御风标桩与配方、建赛道/点位上限、顺序检查点与线段触发、成绩与修订号、取消规则、两榜不混排 | progression.md、RaceTracks/RaceRun、build-plans.md |
| `Blueprints` | 建筑蓝图（B 键）：两次框选捕获、RLE 与各项上限、幽灵预览、材料清单三列、房间共享与 byId 限制 | progression.md、Blueprints.js、GhostPreview、BlueprintScreen |
| `Automation` | 漏斗与生产链（B36）：漏斗四朝向与 27 槽、服务器 200ms 权威搬运、两条同步路径分界、熔炉进账本、最小生产链、配置与已知边界 | multiplayer.md（B36 F-1/F-2）、HopperFlow/FurnaceTick、server/flow.js |

### 板块 B3 · 额外内容：魔幻现实（Build 51–56，批次 15 新建）
| 页面 | 内容要点 | 主要素材 |
|---|---|---|
| `Industry` | **工业：潮工**（B51–B53/B56）：世界创建前的模块选择与「创建后不可更改」、从锅炉到产线的入门、9 类方块与潮压网络（供给/需求/效率、512 方块与 128 节点两道拒绝放置的上限、断网保温、环路）、机器界面（槽位/配方/供需/进度/停转原因）、碎石与切割两张互不回退的配方表与有限副产物、离合闸红石优先、分拣漏斗与收割机、潮工断坊、联机 200ms 权威与落盘边界、与魔法的双开联动、已知限制 | extra-content.md（§7/§10/§11/§14）、content/industry/defs.js、Industry.js、IndustrySystem.js、MachineScreen.js、tide_workshop.js、server/industry.js、README §额外内容 |
| `Magic` | **魔法：四潮回响**（B51/B54/B55/B56）：回响资源与仪台调谐、四支基础焦点与四支进阶焦点全表（材料/费用/冷却/满蓄上限）、四维回响遗迹（四类独立 salt 与环境语言、残片保底且无配方）、蓄力只买效果不买费用、失败反馈码表、死亡/换维的保留与清空规则、四类结算唯一出口、联机硬约束与 PvP 封顶、风压超载、已知限制 | extra-content.md（§8/§12/§13/§14）、content/magic/defs.js、Magic.js、MagicSystem.js、echoRuins.js、server/magic.js、README §额外内容 |

### 板块 C · 世界与生物
| 页面 | 内容要点 | 主要素材 |
|---|---|---|
| `Worldview` | **世界观**（通俗易懂）：一潮三分故事线、四界篇章各有什么可看、收集线速查（残页/三证/终局仪式）、留白纪律；实现要点（steles.js 章节表 / 石碑四格形制 / append-only） | docs/worldview.md、docs/archives/narrative-design.md、Release 14-19 |
| `World-Generation` * | 确定性种子生成、地形/群系/结构"纯函数"概念（玩家视角） | README 架构要点 |
| `Biomes` * | 群系清单与规模档位（小/中/大/巨大）、已实现与规划中 | worldgen-structures（群系扩展） |
| `Caves` * | 自然洞穴：意面通道 + 奶酪空腔、岩浆湖、露头 | worldgen-structures（W 批次） |
| `Structures` * | 总览页：村庄/要塞/下界要塞/末地城 + 石碑家族/潮火之炉/潮冢/拾遗者石环/鲸骨冢/原初祭坛 生成与战利品箱子 | worldgen-structures（T0-T5）、tests |
| `Villages-Villagers` * | 村庄结构、村民 AI/交易表、僵尸猎杀村民、铁傀儡护村 | README、mobs-entities |
| `Dimensions-Portals` * | 主世界/下界/末地/天域四维度、传送门搭建与通行 | dimensions-portals |
| `Nether` * | 下界专属：灵魂沙峡谷、要塞、下界怪物、黑曜石生存闭环 | dimensions-portals、survival-items P0 |
| `The-End` * | 末影龙战、龙蛋/龙败奖励、末地城、末地折跃门 | dimensions-portals、tests |
| `Mobs` * | 生物图鉴：敌对（僵尸/骷髅/苦力怕/蜘蛛/末影人/凋零骷髅/凋零 Boss）、被动动物、Boss AI 与掉落 | mobs-entities、README |

### 板块 D · 联机指南（玩家与服主）
| 页面 | 内容要点 | 主要素材 |
|---|---|---|
| `Multiplayer-Guide` * | thin-host 一句话概念（玩家视角）、开房/加入步骤、防火墙、断线重连、Docker 开服入口 | README §局域网联机、§Docker 部署 |
| `Docker-Deployment` | 一体化部署（B50）：GHCR 镜像与标签、单端口路由与同源地址/皮肤推导、`/data` 持久卷、compose、环境变量、验证排障、GHCR 多架构发布流程、TLS 与自定义端口限制 | README §Docker 部署、Dockerfile、docker-compose.yml、docker.yml、infrastructure.md、server/index.mjs、lanStatus.js、PlayerSkin.js |
| `Chat-Commands` * | T 聊天命令：`/rooms` `/seed` `/room` `/rebuild` `/help` | README 联机节 |
| `Admin-Panel` * | 管理面板全功能：状态/配置/广播/踢人/世界管理/白名单/多账号/鉴权/日志 | README §管理面板、multiplayer 笔记 |
| `Server-Hosting` * | 服主运维：启动/停止、config.json 项详解、备份与恢复、性能注意 | server/config.js、Idea-4 笔记 |
| `Security` | **安全与加固**（B65–B66）：WS 传输上限/连接数/未握手帧/Origin、九项限速与 `misc` 兜底、管理接口同源与 JSON 校验、过期口令自助边界、房间/落盘/坐标/昵称清洗、客户端转义与存档深层净化、远端只记账与容器账本清理、红石门状态、输入门控、性能释放、回归覆盖 | server/index.mjs、server/room.js、server/config.js、ratelimit.js、src/core/SaveTransfer.js、src/ui/escapeHtml.js、src/core/RedstoneSystem.js、docs/agent-notes/multiplayer.md / ui.md / gameplay.md |
| `Multiplayer-Limitations` * | 已知限制清单（怪物漂移/LWW/背包不同步/观战…）及原因 | README §已知限制 |

### 板块 E · 开发者文档
| 页面 | 内容要点 | 主要素材 |
|---|---|---|
| `Architecture-Overview` * | thin-host + 各端自跑总图、模块地图（src/ 各目录职责）、三大架构红利 | README §架构要点、lan-design §2-3 |
| `Deterministic-Worldgen` * | 确定性约束：seed 纯函数、禁 Math.random、兼容面纪律、Worker 化 | lan-design、worldgen/mobs 笔记 |
| `Lighting-Engine` * | 双通道 BFS 天光/方块光、增量更新、平滑光照+AO、纯客户端不进协议 | README、rendering-lighting |
| `Rendering-Pipeline` * | ChunkMesh/Worker 网格构建、粒子、后处理、SVG 纹理、远端玩家渲染 | rendering-lighting、ui-misc |
| `Entity-AI` * | Mob/MobManager、box-parts 建模、Boss AI（凋零/末影龙/守誓巨像）、事件同步取舍 | mobs-entities |
| `Audio-Engine` * | WebAudio 程序化合成：九类分路、距离衰减、怪物语音、BGM | ui-misc（Idea-3A/B） |
| `Network-Protocol` * | C2S/S2C 消息类型全表、账本模型（LWW/容器/掉落物/档案）、限速、RTT 插值 | lan-design §5/§7、protocol.js、multiplayer 笔记 |
| `Server-Internals` * | room/store/config/ratelimit 职责、世界落盘与备份、玩家档案 | server/ 源码、lan-design §10 |
| `Save-Formats` * | 本地 localStorage 槽位格式、服务器落盘快照、存什么/不存什么的边界 | README 架构要点、store.js |
| `Testing-Guide` * | **16** 个客户端套件（10 领域 + 6 独立/元）+ **6** 个服务端域套件逐个说明、`server/tests/run-all-tests.sh` 用法、非幂等注意 | README §回归测试、tests/、server/tests/ |
| `Dev-Workflow` * | node --check、构建、CI、提交/push 约定、版本发布 checklist（常量核对！） | AGENTS.md |
| `Known-Pitfalls` * | 全部踩坑备忘按主题重组成检索式清单（本 wiki 独有价值） | agent-notes 全部 8 篇 |

### 板块 F · 杂项
| 页面 | 内容要点 | 主要素材 |
|---|---|---|
| `FAQ` * | 装机/联机/存档高频问题（随批次 1-3 沉淀） | 各页常见问答 |
| `Changelog` * | Release 时间线（版本号纪律已入 Dev-Workflow） | GitHub Releases |
| `Web-Deploy` | 在线试玩与站点部署：Pages 地址与能力边界、Release 触发（push master 只跑 CI）、工作流步骤与权限、环境策略（master + tag `*`）、手动补发与回滚、静态托管两处差异（皮肤镜像/匿名跨域） | README §在线试玩、deploy-pages.yml、AGENTS.md、ui-misc（B41 M3） |
| `License` | 开源协议与素材声明：AGPL-3.0 第 13 条对网页版的实际含义、第三方组件清单（three.js / ws / Vite）、零贴图零音频与原创素材、与 Minecraft 的关系、再分发建议 | LICENSE、THIRD-PARTY-NOTICES.md、package.json、README §许可证 |
| `Credits` * | 原版像素风重绘素材声明、技术栈致谢 | README、res/ |

## 4. 编撰批次与里程碑

按"先能用、后深入"排序，每批次完成即 commit（建议同步 push）并用 gollum 通读验收。

| 批次 | 内容 | 产出 | 验收标准 |
|---|---|---|---|
| **批次 0 · 骨架**（已完成） | 建 `_Sidebar`/`_Footer`/Home 改版/全部占位页（每页含标题 + 一句现状 + TODO 标记）+ `preview.sh` | 39 页可导航骨架 | gollum 中侧边栏全链接可点，无红链 |
| **批次 1 · 玩家上手** | 板块 B 全部 10 页 | 玩家可照页开玩 | 快速开始命令逐条可执行；键位表与 README 一致 |
| **批次 2 · 世界与生物** | 板块 C 全部 9 页 | 图鉴类页面成型 | 生物/结构清单与 tests/、笔记交叉核对无出入 |
| **批次 3 · 联机与服主** | 板块 D 全部 6 页 | 服主可照页开房管服 | 管理面板功能清单与 admin.html/README 一致；Docker 页命令与镜像配置可执行 |
| **批次 4 · 开发者文档** | 板块 E 全部 12 页（最重） | 协议表、踩坑集、测试指南齐备 | Network-Protocol 消息表与 protocol.js 对账；Known-Pitfalls 覆盖 7 篇笔记全部条目 |
| **批次 5 · 打磨** | FAQ、Changelog、Credits、全站交叉链接、双端渲染检查 | 全站收口 | 无红链、无 TODO(核对源码) 残留、gollum 与 GitHub Wiki 渲染一致 |
| **批次 6 · Build 5–7 增量更新**（已完成） | Alpha Build 5/6/7 发布后回查素材：新增界面与多语言页，Changelog 补 3 版，修订 Controls / Inventory-Crafting / Rendering-Pipeline / Save-Formats / Mobs / Commands-Panel / Credits / Redstone / Known-Pitfalls / FAQ / Home 与导航 | 1 新页 + 14 页修订 | Release 说明与源码（src/i18n/、HeldItemMesh.js、Settings.js）对账；版本引用无旧 Build 残留；无红链 |
| **批次 7 · Build 8–23 增量更新**（已完成，素材截止 `alpha-build-23` / commit `e2378c3`） | 15 版增量：新增**世界观**页（一潮三分叙事，一页双段），Changelog 补 15 版，修订 Mobs / Structures / Nether / The-End / Dimensions-Portals / World-Generation / Villages-Villagers / Blocks / Items / Controls / Game-Modes / Inventory-Crafting / Commands-Panel / Interface-Language / Multiplayer-Guide / Network-Protocol / Server-Internals / Server-Hosting / Admin-Panel / Testing-Guide / Save-Formats / Rendering-Pipeline / Lighting-Engine / Entity-AI / FAQ / Known-Pitfalls / Home 与导航 | 1 新页 + 25 页修订 | Release 说明与源码对账（方块 143 / 物品 140 / 生物 23 / 语言 11 / en 407 键 / names 301 行）；碑文章节 9+4+3+2（另有候潮/归云 2 章）；三件套扫描零残留 |
| **批次 8 · Build 24–25 增量更新**（已完成，素材截止 `alpha-build-25` / commit `75b2c42`） | 2 版增量：Changelog 补 2 版；**Multiplayer-Guide 详写皮肤获取与网络过程**（候选回退链 / `/api/skin/` 代理三跳 / 5 分钟缓存 / skin-fetch 日志 / `skin_set` 上报-校验-账本-广播-回放）+ Build 24 LAN 默认服务器设置（联机页地址输入框移除）；修订 Testing-Guide（32→34 套件）/ Interface-Language（407→411 键）/ Lighting-Engine（默认完整档）/ Villages-Villagers / Structures / Blocks（西瓜不再世界生成）/ Rendering-Pipeline（CW-1 根治 + 全景单机位）/ Known-Pitfalls（+4 条）/ FAQ / Home | 10 页修订 | Release 说明与源码对账（en 411 键 / 协议 45 常量不变 / 方块 143 / 物品 140 / build25-fixes 36 断言实跑绿）；旧版本号与旧行为表述零残留；无红链 |
| **批次 9 · Build 26–27 增量更新**（已完成，素材截止 `alpha-build-27` / commit `60f58e6`） | 2 版增量：Changelog 补 2 版；Blocks 新增**流体**与**门床形制**两节（143→197 种：流体等级 10 + 门 32/活板门 8/床 8 状态家族）；修订 Tools-Farming（桶仅舀源/删"静态水体"旧行）/ Items / Redstone（铁门仅红石/整扇切换）/ Survival-Mechanics（入睡条件/黑屏/异维度爆炸）/ Multiplayer-Guide + Network-Protocol（`block_set_batch` 双消息 45→47）/ Testing-Guide（34→36 全注册）/ Save-Formats / Rendering-Pipeline（部分水位/addBox）/ Known-Pitfalls（+5 条）/ FAQ（+2 问答）/ Interface-Language（411→414 键）/ Villages-Villagers / Home | 15 页修订 | Release 说明与源码对账（方块 197 / en 414 键 / 协议 47 常量 / 物品 140 / build26-fluid 88 + build27-doors-beds 113 断言实跑绿）；"水体静态/供电删门"等旧行为表述零残留；无红链 |
| **批次 10 · 更名 Tiderift + Build 28–29 增量更新**（已完成，素材截止 `beta-build-29` / commit `5294f20`） | **全站更名**（CubeWorld → Tiderift / 裂潮，仓库与 CI 命令路径改 `illagerCPR/Tiderift`，Changelog 保留 Build 1–28 历史版本名并加改名说明，本地 wiki 目录与远端同步改名）；Changelog 补 2 版；Blocks 新增**定向面纹理与功能方块状态家族**节（197→211：箱子 4/熔炉 8/头颅 4/红石灯 2）+ 耕地/箱子/熔炉/头颅/红石灯行；Inventory-Crafting（创造栏过滤技术方块 85 项、口径 262 项、等轴图标）；Rendering-Pipeline（faceTex 定向面 + BlockIcon 等轴三面节）；Redstone（灯两态）/ Mobs（头颅四朝向召唤）/ Save-Formats（家族零迁移 + 改名不改前缀）/ Testing-Guide（36→38 套件）/ Known-Pitfalls（+8 条）/ FAQ（改名问答）/ Dev-Workflow（Beta 版号规则与发布命令）/ Credits / Home | 16 页修订 | Release 说明与源码对账（方块 211 / en 414 键 / 协议 47 常量 / 物品 140 / build28 251 + build29 405 断言实跑绿 / 创造栏 262 项·等轴 108）；全站无旧项目名残留（仅保留源文档历史小节引用）；无红链 |
| **批次 11 · Build 30–33 增量更新**（已完成，素材截止 `beta-build-33` / commit `a14547a`） | 4 版增量：Changelog 补 4 版；Survival-Mechanics（B30 氧气原版口径 15 秒·溺水 2 血每秒 + 新增「水中行动」节：贴岸上浮助推/陆上台阶不变；B33 床重生点跨维保留）；Blocks / Items / Tools-Farming（B32 空桶舀取流体源修复，B26「流动不可舀」语义不变）；Network-Protocol（MSG 47→**49**：`world_ready`/`world_resumed`；`PROTOCOL_VERSION` v2 版本协商；空气方块显式入账；远端修改写本地账本；重连「先恢复后开放」节；限速三档→**六档** + skinFetch 按 IP；心跳热生效）；Server-Internals（B31 S1–S5 加固 / S2 坏档归档 / S3 原子落盘 / S7 皮肤端点 / S10 删房清理 / S11 / S12 / 套件 13→**17**）；Testing-Guide（38→**52** 纯 node 套件全注册，新套件 14 个逐条断言数实跑核对；跑批 52+17；npm test）；Architecture-Overview（i18n/2·src/core 补全、域门面委托节、server 表更新）；Dev-Workflow（npm test / version-pin / CI 步骤名防漂移 / README 出仓 / tiderift-server）；Save-Formats（原子落盘 / 坏档归档 / 空气入账 / bedSpawn）；Known-Pitfalls（+13 条）/ Multiplayer-Guide / Admin-Panel / Server-Hosting / FAQ / Home | 17 页修订 | Release 说明与源码对账（方块 211 / 物品 140 / en 414 键 / MSG 49 常量实测 / 52 纯 node 套件本地实跑全绿：build30 42、leak-guards 51、version-pin 7、framework-guard 8、room-persist-replay 45、net-message-guard 18、ray-sphere 740、world-mod-index 359、mob-ray-select 2310、cw1-mesh-stability 34、ui-audio-smoke 91、game-behavior 218、net-block-ledger 9、net-reconnect 13；服务端 17 套件以 CI 绿为准）；「氧气每秒扣 1 / 三档限速 / 45 常量 / 38 套件」等旧行为表述零残留；无红链 |
| **批次 12 · Build 34–37 增量更新**（已完成，素材截止 `beta-build-37` / commit `9dba810`） | 4 版增量 + **New Horizon 四部曲**：**新建 5 页**（Journal 四界游记 / Phenomena 潮候现象 / Racing 御风竞速 / Blueprints 建筑蓝图 / Automation 漏斗与生产链，并新增侧栏「探索与建造」组）；Changelog 补 4 版 + 4 详细节；Structures（旧航路三阶段修复 + 三种机关房：潮闸/烬火回路/构件架 + 速览两条）；Blocks（211→**222**，新增「New Horizon 玩法方块 11 种」节，纹理键 203）；Controls（N/G/B 三键 + 互斥说明）；Redstone（烬火回路房机关）；Inventory-Crafting（`race_post`/`hopper` 两个新配方）；Game-Modes（竞速 assisted 不计最佳）；Network-Protocol（MSG 49→**80**：5 套房间账本 31 条消息 + `container_deny`/`furnace_*`；「房间共享账本」通用模式节；限速六档→**七连接级档 + skinFetch**）；Server-Internals（`flow.js`/`furnace.js`、`flowSweep` 200ms、房间账本对象字段、快照结构与鲁棒性、配置 3 项、24 套件）；Architecture-Overview（src/core 九个新模块、player/render/ui 新件、server 两文件、新增「服务器固定节拍权威」横向约定）；Testing-Guide（52→**61** 纯 node、17→**24** 服务端，九个新套件断言数**实跑核对**）；Dev-Workflow（多里程碑一 Build 节奏 / 发布授权 / docs/archives 归档约定 / agent-notes 14 篇）；Save-Formats（6 个新字段 + 7 行边界表 + 房间账本落盘形状）；Known-Pitfalls（+22 条跨 4/5/6/7/8 节）；Interface-Language（en 414→**633** 键）；Admin-Panel / Server-Hosting（重置遗迹、`flowEnabled`/`flowIntervalMs`/`rateLimits.ruin`）；Multiplayer-Guide / Multiplayer-Limitations / FAQ / Home / _Sidebar / _Plan | 5 新页 + 20 页修订 | Release 说明与源码对账（方块 **222** / 物品 **140** / en **633** 键 / names 301×11 / MSG **80** 常量实测 / PROTOCOL_VERSION 仍为 2 / 纯 node **61** + 服务端 **24** 套件；九个新套件本地实跑全绿：journal 129、waymarks 53、race 97、blueprint 58、ruin 206、ruin-reward 204、hopper 61、furnace 112、phenomena 95；服务端 7 个新账本套件以 CI 绿为准）；「49 常量 / 六档限速 / 52 套件 / 17 套件 / 211 方块 / 414 键」等旧表述零残留；无红链 |
| **批次 13 · Build 38–49 增量更新 + 开源协议与 Pages 部署**（已完成，素材截止 `beta-build-49` / commit `0cb6267`） | 12 版增量：**新建 5 页**（Animation 动作与动画 / Explosives 爆炸与 TNT / HUD 屏幕信息与读数 / Web-Deploy 在线试玩与部署 / License 开源协议与素材声明）；Changelog 补 12 版 + 12 详细节；Home（版本 49、223 方块、F3/Tab/动作/TNT/存档迁移/在线试玩亮点、导航表）；Blocks（**222→223**：草径 ID 222、TNT 点燃态 223，纹理键 **208**，`passable`/`blastResist` 新字段，修正空气入册口径）；Rendering-Pipeline（贪心合并 B39/B40 + 整帧渲染统计 B49 + 皮肤六面纠偏 B41）；Save-Formats（`normalizeSaveData` 单点、`.tidersave` gzip 信封、32MB 上限、六类净化）；Network-Protocol（MSG 80→**84**：`TEAM_*`/`TEAMS`，`CHAT.ch/to`、`player_state.rtt`/`sprint`、`/api/stats`）；Server-Internals（`stats.js` 环形采样、队伍会话内存、25 套件）；Testing-Guide（61→**83** 纯 node、24→**25** 服务端，22 个新套件断言数实跑核对）；Controls（Tab/F3/P、自动跳跃设置）；Commands-Panel（Build 42 三段式布局、灵魂出窍卡）；Game-Modes（飞行前倾、灵魂出窍、自动跳跃）；Survival-Mechanics（开门 passable、小台阶 0.6、双格床）；Inventory-Crafting（创造栏 271 项、盔甲槽空槽纹样）；Interface-Language（en 633→**678** 键）；Multiplayer-Guide / Chat-Commands（/msg /t /team）；Admin-Panel（速率折线 + `/api/stats`）；Multiplayer-Limitations；Mobs / Entity-AI（骨架与转向）；Villages-Villagers（草径路面、双格床）；Redstone（TNT 只点燃）；Audio-Engine（爆炸音）；Architecture-Overview（新模块地图）；Dev-Workflow（Pages 触发、AGPL、Node 26、多里程碑节奏）；Known-Pitfalls（+33 条跨 2/4/5/6/8 节）；FAQ / Credits / Quick-Start / _Sidebar / _Plan | 5 新页 + 29 页修订 | Release 说明与源码对账（方块 **223**（注册表 224 含空气）/ 物品 **140** / en **678** 键 / names 302×11 / MSG **84** 常量实测 / `PROTOCOL_VERSION` 仍为 2 / 纯 node **83** + 服务端 **25** 套件 / 创造栏 **271** 项·技术方块过滤 **89** / 纹理键 **208**）；22 个新套件本地实跑全绿：build39 11、build40 6、build41-skin-uv 5、legacy-skin 11、fp-arm-uv 9、skin-candidates 13、soul-camera 22、build42 80、build43 621、build44-anim 46+35+50、build45 18+30、build46 52+47、build47 39+25+23、build48 78+81、build49 101；服务端 `test-stage12` 以 CI 绿为准；「222 方块 / 61 套件 / 24 套件 / 633 键 / 80 常量 / 270 项」等旧表述零残留；无红链 |
| **批次 18 · Build 65–66 增量更新（安全加固 + 测试与文档归并）**（已完成，素材截止 `beta-build-66` / commit `d538abf`） | 2 版增量：**新建 1 页**（Security 安全与加固）；Changelog 补 2 版详细节（B66 复核修复·服务端六域套件 / B65 9 轮审查修复）+ 版本表两行；Home（版本 66、安全与加固亮点、九项限速、导航加安全页）；_Sidebar 加页；**Testing-Guide 重写**（16 纯 node = 10 领域 + 6 独立/元、6 服务端域套件、断言数、新目录 `server/tests/`）；Dev-Workflow（`npm test` 路径、docs 15 文件 1,085 行、备忘 8 篇、提交信息全英文）；Architecture-Overview（`escapeHtml`、测试与服务端模块表、55,724 断言）；Server-Internals（连接上限/Origin/misc 档、空房回收、文件名单射、`server/tests` 结构）；Network-Protocol（传输上限、限速九项与豁免、`C2S_TYPES`、y 范围）；Admin-Panel（过期口令自助边界、同源/JSON/体上限、日志 `http-guard`）；Server-Hosting（九项限速与 `misc`、`server/tests` 路径）；Save-Formats（导入深层净化、localStorage 容错、跨存档复位）；Multiplayer-Limitations（默认无鉴权/无 TLS 维持、B65 行为边界）；Multiplayer-Guide（测试入口路径）；Known-Pitfalls（新增 §14 共 21 条）；FAQ（套件数与安全问答）；Redstone（门下半状态/活板门强制）；Controls（聊天门控/按键残留）；Game-Modes（host/op 模式权限）；The-End / Dimensions-Portals（复潮/终局 host/op 与维度校验）；Docker-Deployment（client-sim 移出镜像、ws 8.23.3）；全站 49 页「素材来源」docs 旧路径迁移到归并后的 15 个文件 | 1 新页 + 21 个内容页修订（另有 Home / _Sidebar / _Plan 三个导航页） | Release 与源码对账（`BUILD=66` / 方块注册 **240**（非空气 **239**）/ 物品 **150** / en **943** 键 / MSG **92** / `PROTOCOL_VERSION=2` / `SAVE_VERSION=2` / **16 纯 node + 6 服务端 = 22 套件本地实跑全绿 `RESULT: ALL PASS`**，断言 54,648 + 1,076 = **55,724**；服务端断言 1,076 与 B66 归并提交一致；`i18n-parity` 39,628；无红链 |
| **批次 17 · Build 59–64 增量更新（光照重构 + 彩色光 + 六项修复 + 表情与发布自动化）**（已完成，素材截止 `beta-build-64` / commit `6371dff`） | 6 版增量：**新建 1 页**（Graphics 画面与光影设置）；Changelog 补 6 版详细节（B64 交叉面 / B63 表情·RTL·发布自动化 / B62 六项修复 / B61 背光面条纹 / B60 彩色方块光 / B59 光照重构）；Home（版本 64、光影与表现亮点、导航加画面设置）；_Sidebar 加页；**Lighting-Engine 重写**（曲线光模 + 16×16 LUT、GFX_TIERS 能力表、实体统一材质、渐变天空与大气、方向光/PCSS/月光、彩色方块光全流程、B61 朝向门控、水体）；Rendering-Pipeline（渐变天空、交叉面双面绕向、顶点色号与水深色、粒子同源、约束补两条）；Controls（`O` 表情、`Shift` 蹲伏明细与互斥、表情节）；Survival-Mechanics（蹲伏与潜行节）；Game-Modes / Mobs / Entity-AI（创造旁观豁免补全与 Boss）；Animation（蹲伏姿态、表情全节、修「没有潜行姿态」旧表述）；Commands-Panel（教程与成就锁定卡）；Inventory-Crafting（创造档工作台）；Interface-Language（943 键、阿语 RTL 全节、新增语言五步）；Save-Formats（`progress.locked`）；Network-Protocol（MSG **91→92** `emote`、限速挂 chat 档）；Multiplayer-Limitations（表情与姿态节）；Audio-Engine（`emote()`）；Testing-Guide（**125 + 31 = 156**、17 个新套件断言数、i18n 39628）；Dev-Workflow（发布自动化与 tag 触发、文档行数、备忘 21 篇）；Web-Deploy（Release/Pages/Docker 三条 tag 触发、GitLab tag 发布）；Docker-Deployment（触发面修正）；Architecture-Overview / Server-Internals（新模块、MSG 92、156）；Known-Pitfalls（新增 §13 共 27 条）；FAQ（+7 问答、套件数、来源行）；Guide（进度锁定）；Home / _Sidebar / _Plan 导航页 | 1 新页 + **26 个内容页**修订（另有 Home / _Sidebar / _Plan 三个导航页） | Release 与源码对账（`BUILD=64` / 方块注册 **240**（非空气 **239**）/ 物品 **150** / en **943** 键（B58 925 → B59 926 → B60 927 → B62 935 → B63 943）/ MSG **92** / `PROTOCOL_VERSION=2` / `SAVE_VERSION=2` / 纯 node **125** + 服务端 **31** = **156 套件本地实跑全绿 `RESULT: ALL PASS`**）；17 个新纯 node 套件实测断言数：build59-lighting-model 79 / entity-light 61 / sky-atmos 68 / shadow 42 / water-lightcolor 27 / build60-light-color 63 / light-color-mesh 49 / build61-shadow-backface 17 / build62-mob-target 16 / progress-lock 24 / sneak 35 / ui 24 / build63-emote 111 / release-notes 56 / rtl 61 / build64-cross-double-sided 21 / gitlab-release 53；`i18n-parity` **39628** 断言（master 779 = 静态 456 + 动态 323）；「91 常量 / 108 套件 / 138 套件 / 925 键 / 30 个服务端 / 阿语 LTR / 没有潜行姿态」等旧表述零残留；无红链 |
| **批次 16 · Build 57–58 增量更新（手册与成就 + 打磨）**（已完成，素材截止 `beta-build-58` / commit `e9ae7e2`） | 2 版增量：**新建 1 页**（Guide 游戏内手册：教程与成就）；Changelog 补 2 版详细节（B58 教程 / 成就 / 创造栏行距；B57 局部寻路 / 创造栏固定高度 / 回响条去重叠 / 全景改额外内容展示 / GitLab Pages 流水线）；Home（版本 58、教程与成就亮点、导航加手册）；_Sidebar（玩家手册组加「游戏内手册」）；Quick-Start（进世界按 `H` 开手册）；Controls（`H` 键 + 四界面互斥 + 输入隔离清单）；HUD（新增「解锁横幅与手册」节：青蓝 / 金色、同帧排队 3.2s、开局静默）；Mobs（新增「寻路与越障」节：1 格台阶可上、2 格墙绕行、宽体采样、村民同步）；Entity-AI（`mobNavigation` 四函数与 `_steerDirection`、旧跳速 8 不够用、禁止斜向绕行）；Rendering-Pipeline（全景 B57 改双清单 + 恢复结构 + seed 193 成对选址，B25 禁结构作废）；Save-Formats（`progress` 字段、净化与换维透传、边界表加一行）；Multiplayer-Limitations（新增「手册进度」节 3 行）；Web-Deploy（新增 GitLab Pages 镜像站节：`pages` 作业形状 / `public` 产物 / 默认分支 / `base: './'` / 禁写环境细节）；Testing-Guide（纯 node **104→108**、4 个新套件断言数实跑核对、跑批步骤与来源行）；Interface-Language（en **825→925** 键、names 322 条）；Architecture-Overview（`ProgressSystem` / `Tutorial` / `Achievements` / `ProgressState` / `NoticeQueue` / `GuideScreen` / `NoticeBanner` / `mobNavigation`、套件 108）；Server-Internals（套件 108+30=138）；Dev-Workflow（备忘 17→20 篇、新增 progression.md / infrastructure.md 必读）；Known-Pitfalls（新增 §12 共 13 条 B57–B58 条目）；FAQ（修正旧套件数、+4 问答、来源行去「仅规划未实施」）；_Plan | 1 新页 + 20 页修订 | Release 与源码对账（`BUILD=58` / 方块注册 **240**（非空气 **239**）/ 物品 **150** / en **925** 键 / MSG **91** / `PROTOCOL_VERSION=2` / `SAVE_VERSION=2` / 纯 node **108** + 服务端 **30** = **138 套件本地实跑全绿 `RESULT: ALL PASS`**）；4 个新纯 node 套件实测断言数：build57-polish 77 / build58-tutorial 94 / build58-achievements 54 / build58-inventory-gap 15；`i18n-parity` 38814 断言（master 766 = 静态 449 + 动态 317）；「104 套件 / 134 套件 / 825 键 / 678 键 / Build 56」等旧表述零残留；无红链 |
| **批次 15 · Build 51–56 增量更新（「魔幻现实」收官 + 工业/魔法两页）**（已完成，素材截止 `beta-build-56` / commit `5bb1751`） | 6 版增量 + 两个新玩法模块：**新建 2 页**（Industry 工业：潮工 / Magic 魔法：四潮回响，并新增侧栏「额外内容（魔幻现实）」组）；Changelog 补 6 版详细节 + 把 B50 的「后续规划」改为「已交付」；Home（版本 56、239 方块、150 物品、魔幻现实亮点与导航）；Quick-Start（创建世界时的模块选择）；Game-Modes（额外内容选择与「创建后不可更改」）；Controls（焦点蓄力、机器界面、风压超载）；HUD（回响条与三种失败脉冲）；Blocks（**223→239**：潮工 10 种 + 仪台 + 压印机，纹理键 **208→237**，新增「潮工与回响方块」节）；Items（**140→150**：回响尘/四基础焦点/残片/四进阶焦点，新增「额外内容物品」节）；Inventory-Crafting（创造栏 271 项为「双关口径」、新增 16 条额外内容配方）；Structures（潮工断坊 + 四维回响遗迹）；Journal（回响遗迹发现段）；Worldview（「魔幻现实」篇章与留白纪律）；Redstone（离合闸红石优先）；Automation（两条自动化线与互链）；Multiplayer-Guide（建房时的清单固定与能力协商）；Multiplayer-Limitations（额外内容 9 条边界）；Save-Formats（`extraContent` / `dimensionIndustry` / `player.echo` / 冷却不落盘 + 6 行边界表）；Network-Protocol（MSG **84→91**：`industry_*` / `magic_*` / `hopper_filter` / `harvest_output`，新增「额外内容清单：能力协商与房间权威」节）；Server-Internals（`server/industry.js` / `server/magic.js`、房间三张新账本、跑批 30 套件）；Architecture-Overview（新模块地图 + 第 5 条横向约定「额外内容归属闸门」）；Testing-Guide（纯 node **83→104**、服务端 **25→30**，21+5 个新套件断言数实跑核对）；Dev-Workflow（`extra-content.md` 必读纪律）；Known-Pitfalls（新增 §11 共 16 条）；Deterministic-Worldgen（额外内容生成闸口与全关基线夹具）；Docker-Deployment（runtime 文件闭包回归）；FAQ（+7 问答）；_Sidebar / _Plan | 2 新页 + 26 页修订 | Release 与源码对账（`BUILD=56` / 方块注册 **240**（非空气 **239**）/ 物品 **150** / en **825** 键 / MSG **91** / `PROTOCOL_VERSION=2` / 纯 node **104** + 服务端 **30** = **134 套件本地实跑全绿 `RESULT: ALL PASS`**）；21 个新纯 node 套件实测断言数：extra-content-unit 98 / docker-image-files 18 / industry-unit 74 / magic-unit 70 / build52-industry-unit 132 / build52-machine-ui 112 / build52-network 34 / build53-filter-hopper 124 / build53-harvester 119 / build53-gauge-limits 72 / build53-workshop 76 / build53-soak 19 / build54-four-tides 198 / build54-charge-feedback 253 / build54-lifecycle-split 65 / build55-echo-ruins 348 / build55-advanced-tides 246 / build55-echo-narrative 334 / extra-synergy-unit 338 / extra-matrix 137 / build56-perf 39；服务端：test-extra-content 27 / test-industry 42 / test-magic 19 / test-extra-synergy 41 / test-extra-matrix 48；创造栏四组合实测：双关 271 / 仅工业 279 / 仅魔法 282 / 双开 291；明确区分已发布的 B51–56 与仍未实施的后续规划 |
| **批次 14 · Build 50 与额外内容规划**（已完成，素材截止 `beta-build-50` / commit `c735242`） | 1 版增量 + 规划对账：**新建 Docker-Deployment**（GHCR 镜像与标签、单端口同源路由、同源地址/皮肤推导、`/data` 卷、compose、环境变量、GHCR 多架构发布、TLS/端口限制、排障）；Changelog（B50 详细节 + Build 51–56 规划说明）；Home（版本 50、Docker 亮点与导航）；Quick-Start（Docker 快速入口与源码路线分流）；Multiplayer-Guide（容器开服、同源默认主机、皮肤候选链）；Server-Hosting（镜像启停、`TIDERIFT_DATA_DIR`、备份恢复路径）；Save-Formats（数据目录覆盖路径）；Web-Deploy（Pages 与 Docker 两种形态、Pages 同源皮肤尝试）；Architecture-Overview（部署形态与 Dockerfile）；Server-Internals（静态路由、缓存、目录穿越、数据目录）；Testing-Guide（`build23` 126 / `skin-candidates` 17、镜像冒烟）；Dev-Workflow（Docker 工作流、README 225 行、17 篇备忘、规划稿纪律）；Known-Pitfalls（+9 条 Docker/静态托管/镜像构建，§10）；FAQ / Multiplayer-Limitations / _Sidebar / _Plan | 1 新页 + 16 页修订 | Release 与源码对账（`BUILD=50` / 方块注册 **224**（非空气 **223**）/ 物品 **140** / en **678** 键 / MSG **84** / `PROTOCOL_VERSION=2` / 测试仍 **83 + 25** 套；`build41-skin-candidates` 17、`build23-menu-lan` 126 断言本地实跑 PASS；Docker Image 工作流在 `8d1a990`、`8a8f408` 与 Release 均成功）；明确区分已交付的 B50 与尚未实施、不升版本的 B51–56 规划；无红链 |

预计总工作量：6-7 个编撰日（实际已走完批次 18）；批次 4 占一半，可再按 E 板块页拆成 4a（架构/协议/服务器）与 4b（引擎细节/测试/工作流）两批。批次 12 起进入「跟着 Build 走」的常态增量节奏，单批 1–12 个版本，规划稿单独成批且注明未实施。

## 5. 写作规范

1. **语言**：简体中文；代码、命令、文件路径、参数名保留英文原样。
2. **命名与链接**：文件名英文连字符；站内链接统一用 Markdown 相对链接 `[中文显示](Page-Name)`——实测 gollum 与 GitHub Wiki 均正确解析为 wiki 内链。**禁用 `[[页面|别名]]` 双括号语法**：两端对两段语义解释正好相反（gollum 为 `[[显示|目标]]`，GitHub 为 `[[目标|显示]]`），双端必错其一。站外链接用标准 Markdown。
3. **可溯源性**：每页末尾加 `> 素材来源：` 区块列出出处文档/源文件；从踩坑笔记提炼的内容保留"现象→原因→修法"三段式。
4. **事实纪律**：数值参数（如火把照亮 14 格、掉落物 5 分钟消失）必须标注出处；两处素材冲突时以源码为准并在页内注明。
5. **代码块**：标注语言与文件路径（```js // src/core/LightEngine.js），玩家页代码块最少化。
6. **图片**：先文字后补图；游戏画面截图用 agent-browser/playwright 对着 dev server 抓（批次 5 可选），存 wiki 仓库根目录 `images/`。
7. **gollum 兼容**：只使用双端都支持的语法（标题/表格/围栏代码块/wiki 链接），避免 GitHub 特有 `note` 提示块与 HTML 深度嵌套。

## 6. 预览与验收（gollum）

gollum 6.1.0 已安装（用户级 gem），用仓库根目录的 `preview.sh` 一键启停：

```bash
./preview.sh start     # 默认端口 4567，浏览器打开 http://127.0.0.1:4567
./preview.sh stop      # pidfile 精确停止（不用 pkill）
./preview.sh status    # 查看状态
# 或手动启动（gollum 不在系统 PATH 时先 export PATH="$HOME/.local/share/gem/ruby/3.3.0/bin:$PATH"）
# gollum --port 4567 /path/to/Tiderift.wiki
```

- gollum 从 **git HEAD** 读取页面：文件系统上新增/修改的草稿需 commit 后才会出现在预览（gollum 网页端编辑则自动 commit）。
- 推送到 GitHub 后访问 https://github.com/illagerCPR/Tiderift/wiki 对比双端渲染。

## 7. 风险与注意事项

- **页面名大小写**：gollum 区分大小写，GitHub Wiki 链接不区分 → 统一按本计划页面名拼写，避免双端链接漂移。
- **素材时效**：README/笔记随项目迭代，编撰时以工作副本 `~/projects/project-mc/` 当前 master 为准；大版本发布后回查 §2 素材表。
- **中文页面名诱惑**：不用。中文文件名在 GitHub Wiki 可用但 URL 编码难看且跨端易碎，坚持英文文件名。
- **Home 页**：GitHub Wiki 固定以 `Home` 为首页，改名需同步改仓库设置，不动它。
- **推送纪律**：沿用项目约定——每批次完成后 commit 并 push，不积压本地提交。
