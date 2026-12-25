# Tiderift Wiki

**Tiderift**（中文名**裂潮**；原 Project-MC / Web-MC / CubeWorld）是网页版 3D 体素沙盒游戏：基于 **Vite 5 + Three.js 0.160** 的纯前端体素游戏，支持**单机存档**与**局域网联机**（thin-host 架构，Node 房间服务器 + 各端同种子确定性生成）。当前版本 **Tiderift Beta Build 66**（Build 29 起定名 Tiderift 并进入 Beta，Build 数连续不重置），版本历史见[版本历史](Changelog)。

亮点一览：

- 程序化生成无限世界：确定性种子，联机各端地形一致，地形/网格构建 Worker 多线程
- 四大维度（主世界/下界/末地/天域）与传送门，创造/生存/旁观三模式
- **原创世界观「一潮三分」**：四个维度是裂潮之日的四块碎片，故事写在石碑碑文、遗物 lore 与遗迹里，终局仪式「潮归其位」，详见[世界观](Worldview)
- **New Horizon 四部曲**（Build 34–37）：[四界游记](Journal)手绘探索地图与遗迹发现、[旧航路修复](Structures)、[御风竞速](Racing)与自建赛道、[建筑蓝图](Blueprints)与材料清单、可动手解开的[机关房](Structures)、[漏斗与生产链](Automation)自动化、四维[潮候现象](Phenomena)
- **手感与表现批次**（Build 38–49）：[动作系统](Animation)（位移积分相位、六种怪物骨架、转身平滑、类原版死亡侧倒）、[TNT 与爆炸](Explosives)、[F3 调试屏与 Tab 玩家列表](HUD)、贪心网格合并（实体面数 −31%）、灵魂出窍自由摄像（`P`）、存档导出导入（`.tidersave`）
- **「魔幻现实」篇章**（Build 51–56，可选模块）：新建世界时可分别开启[工业：潮工](Industry)与[魔法：四潮回响](Magic)两个额外内容模块——潮压锅炉/传动轴/碎石机/切割机/离合闸/压力表/分拣漏斗/收割机组成完整生产与物流线，四支基础焦点 + 四支进阶焦点覆盖风/烬/雨/无潮四系；两个都开才有[联动](Industry)（刻纹压印机、风压超载）。世界创建后不可更改，旧存档永远保持原始体验
- **教程与成就 + 手感打磨**（Build 57–58）：游戏内[手册](Guide)（`H` 键）按进度渐进解锁 12 章教程、记录 19 项成就，进度跟存档走；敌对生物能上 1 格台阶、绕 2 格挡墙，创造栏固定高度不再跳，菜单全景换成潮工断坊与回响遗迹实景
- **光影与表现批次**（Build 59–64）：完整档[光照重构](Lighting-Engine)——曲线光模与 16×16 LUT、地形/水/实体同一套光、天顶与地平线渐变天空、方向光与 PCSS 软阴影（含月光）、[彩色方块光](Graphics)（火把暖橙/海晶青/岩浆橙红）、水体深度色与八度波纹；[表情动作](Animation)（`O` 键六种）、[蹲伏](Survival-Mechanics)（`Shift`，1.5 格碰撞与防坠边）、作物与火把薄片修复；工程侧改为**推 tag 自动发布**（Release 说明自动生成、Pages 与镜像同源触发）
- **安全与加固批次**（Build 65–66）：9 轮全量代码审查修复加一轮复核修复，见[安全与加固](Security)——WebSocket 帧/连接数/未握手帧上限、管理接口同源与 JSON 校验、过期口令只能自助续期或注销自身、存档导入深层净化与界面转义、聊天与按键输入门控、远端方块改动在未加载区块只记账、跨存档玩家状态复位、空房回收与房间文件名单射；测试与文档体系同步归并（16 个纯 node 域套件 + 6 个服务端域套件、docs 归并为 15 个主题文件）
- **239 种方块**（注册表 240 含空气；含可流动的水/岩浆、门/床/活板门真实形制、定向面与状态家族、漏斗四朝向、潮工机器、草径、TNT 点燃态）、150 种物品（SVG 原版像素风重绘，方块图标等轴三面化），挖掘/合成/耕种/红石/盔甲/经验
- 怪物与 Boss（凋零、末影龙、铁傀儡、守誓巨像）、村庄村民与交易、要塞/下界要塞/末地城
- 体素光照（天光/方块光 BFS + 平滑光照/AO）、粒子系统、程序化音频（无音频文件）
- 11 种界面语言（简中/繁中/英/法/德/日/韩/阿/俄/西/葡）即选即存，阿拉伯语为完整 RTL 布局，玩家皮肤系统（含线上按用户名拉取），手持物为像素挤出 3D 模型
- 局域网联机：方块/掉落物/怪物/箭矢/红石/流体/容器/熔炉同步、伺服权威的漏斗搬运、多房间、世界落盘、断线重连跨维度恢复、管理面板（含消息速率折线）、鉴权与九项限速（八连接级档 + 皮肤代理按 IP）
- **[Docker 一体化部署](Docker-Deployment)**（Build 50）：GHCR 官方镜像，客户端、联机服务器与管理面板共用 3001 端口；`linux/amd64` / `linux/arm64` 双架构，数据卷持久化
- **[在线试玩](Web-Deploy)**（GitHub Pages 单机版）：<https://www.illageraris.dpdns.org/Tiderift/>；源码以 **AGPL-3.0** 开源，见[开源协议](License)

## 导航

| 板块 | 页面 |
|---|---|
| **玩家手册** | [快速开始](Quick-Start) · [游戏模式](Game-Modes) · [操作与键位](Controls) · [画面与光影设置](Graphics) · [游戏内手册](Guide) · [界面与多语言](Interface-Language) · [屏幕信息与读数](HUD) · [背包与合成](Inventory-Crafting) · [生存机制](Survival-Mechanics) · [工具与耕种](Tools-Farming) · [红石](Redstone) · [爆炸与 TNT](Explosives) · [动作与动画](Animation) · [方块图鉴](Blocks) · [物品图鉴](Items) · [命令面板](Commands-Panel) |
| **世界与生物** | [世界观](Worldview) · [世界生成](World-Generation) · [生物群系](Biomes) · [自然洞穴](Caves) · [结构总览](Structures) · [村庄与村民](Villages-Villagers) · [维度与传送门](Dimensions-Portals) · [下界](Nether) · [末地](The-End) · [生物图鉴](Mobs) |
| **探索与建造** | [四界游记](Journal) · [潮候现象](Phenomena) · [御风竞速](Racing) · [建筑蓝图](Blueprints) · [自动化生产](Automation) |
| **额外内容（魔幻现实）** | [工业：潮工](Industry) · [魔法：四潮回响](Magic) · 双开联动（见两页末节） |
| **联机指南** | [局域网联机](Multiplayer-Guide) · **[Docker 一体化部署](Docker-Deployment)** · [聊天命令](Chat-Commands) · [服务器管理面板](Admin-Panel) · [服主运维](Server-Hosting) · [安全与加固](Security) · [联机已知限制](Multiplayer-Limitations) |
| **开发者文档** | [架构总览](Architecture-Overview) · [确定性世界生成](Deterministic-Worldgen) · [光照引擎](Lighting-Engine) · [渲染管线](Rendering-Pipeline) · [实体与怪物 AI](Entity-AI) · [音频引擎](Audio-Engine) · [网络协议](Network-Protocol) · [服务器内部](Server-Internals) · [存档格式](Save-Formats) · [测试指南](Testing-Guide) · [开发工作流](Dev-Workflow) · [踩坑备忘集](Known-Pitfalls) |
| **杂项** | [在线试玩与部署](Web-Deploy) · [常见问题](FAQ) · [版本历史](Changelog) · [开源协议与素材声明](License) · [致谢](Credits) |

> Wiki 编撰进行中：完整页面规划、批次安排与写作规范见 **[Wiki 编撰计划](_Plan)**。
>
> 仓库：<https://github.com/illagerCPR/Tiderift> · 本地预览：`./preview.sh` 后访问 <http://127.0.0.1:4567>
