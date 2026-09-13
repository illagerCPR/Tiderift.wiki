# CubeWorld Wiki

**CubeWorld**（原 Project-MC / Web-MC）是网页版 3D 体素沙盒游戏：基于 **Vite 5 + Three.js 0.160** 的纯前端体素游戏，支持**单机存档**与**局域网联机**（thin-host 架构，Node 房间服务器 + 各端同种子确定性生成）。

亮点一览：

- 程序化生成无限世界：确定性种子，联机各端地形一致，地形/网格构建 Worker 多线程
- 四大维度（主世界/下界/末地/天域）与传送门，创造/生存/旁观三模式
- 60+ 方块材质、85 物品图标，挖掘/合成/耕种/红石/盔甲/经验
- 怪物与 Boss（凋零、末影龙、铁傀儡）、村庄村民与交易、要塞/下界要塞/末地城
- 体素光照（天光/方块光 BFS + 平滑光照/AO）、粒子系统、程序化音频（无音频文件）
- 局域网联机：方块/掉落物/怪物/箭矢/红石同步、多房间、世界落盘、管理面板、鉴权与限速

## 导航

| 板块 | 页面 |
|---|---|
| **玩家手册** | [[Quick-Start|快速开始]] · [[Game-Modes|游戏模式]] · [[Controls|操作与键位]] · [[Inventory-Crafting|背包与合成]] · [[Survival-Mechanics|生存机制]] · [[Tools-Farming|工具与耕种]] · [[Redstone|红石]] · [[Blocks|方块图鉴]] · [[Items|物品图鉴]] · [[Commands-Panel|命令面板]] |
| **世界与生物** | [[World-Generation|世界生成]] · [[Biomes|生物群系]] · [[Caves|自然洞穴]] · [[Structures|结构总览]] · [[Villages-Villagers|村庄与村民]] · [[Dimensions-Portals|维度与传送门]] · [[Nether|下界]] · [[The-End|末地]] · [[Mobs|生物图鉴]] |
| **联机指南** | [[Multiplayer-Guide|局域网联机]] · [[Chat-Commands|聊天命令]] · [[Admin-Panel|服务器管理面板]] · [[Server-Hosting|服主运维]] · [[Multiplayer-Limitations|联机已知限制]] |
| **开发者文档** | [[Architecture-Overview|架构总览]] · [[Deterministic-Worldgen|确定性世界生成]] · [[Lighting-Engine|光照引擎]] · [[Rendering-Pipeline|渲染管线]] · [[Entity-AI|实体与怪物 AI]] · [[Audio-Engine|音频引擎]] · [[Network-Protocol|网络协议]] · [[Server-Internals|服务器内部]] · [[Save-Formats|存档格式]] · [[Testing-Guide|测试指南]] · [[Dev-Workflow|开发工作流]] · [[Known-Pitfalls|踩坑备忘集]] |
| **杂项** | [[FAQ|常见问题]] · [[Changelog|版本历史]] · [[Credits|致谢]] |

> Wiki 编撰进行中：完整页面规划、批次安排与写作规范见 **[[_Plan|Wiki 编撰计划]]**。
>
> 仓库：<https://github.com/illagerCPR/CubeWorld> · 本地预览：`./preview.sh` 后访问 <http://127.0.0.1:4567>
