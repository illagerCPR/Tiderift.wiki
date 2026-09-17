# 方块图鉴

CubeWorld 共注册 **197 种方块**（`BlockRegistry` 运行时计数；含不可获取的 `air`）。其中一批是**状态家族**——每个状态各计 1 种：`wheat_crop_0..7` 八个生长阶段、流体流动等级 `water_flow_1..7` / `lava_flow_1..3`（Build 26）、门 32 / 活板门 8 / 床 8 的朝向与开合状态（Build 27）；另有 13 种为 Alpha Build 14–19 世界观篇章新增，见下方「叙事方块」。README 中"60+ 方块材质"为**材质纹理口径**（方块纹理键实际 148 个，多面方块按 top/side/bottom 拆分），与方块种数不是同一统计——两者冲突时以源码注册数为准。

全部方块由程序化 16×16 SVG 像素画生成（`src/blocks/BlockDefs.js` 内联，无外部图片）。挖掘速度、掉落门控与合成用途详见 [Survival-Mechanics](Survival-Mechanics)、[Tools-Farming](Tools-Farming)、[Inventory-Crafting](Inventory-Crafting)；红石系方块的信号规则见 [Redstone](Redstone)。

## 自然方块（19 种）

| 方块 | name | 获取 / 来源 |
| --- | --- | --- |
| 空气 | `air` | 世界默认填充，不可获取 |
| 石头 | `stone` | 主世界石层；**挖掘掉 `stone` 本身（不掉圆石）**；圆石可熔炼回石头 |
| 草方块 | `grass_block` | 主世界地表；锄地对它使用即变耕地 |
| 菌丝体 | `mycelium` | 蘑菇岛地表 |
| 泥土 | `dirt` | 世界生成；挖草方块也掉泥土 |
| 砂土 | `coarse_dirt` | 世界生成 |
| 沙子 | `sand` | 世界生成；熔炼得玻璃 |
| 红沙 | `red_sand` | 世界生成；熔炼得玻璃 |
| 沙砾 | `gravel` | 世界生成；**挖掘 10% 掉燧石**（特殊掉落） |
| 粘土块 | `clay` | 世界生成 |
| 基岩 | `bedrock` | 世界底部屏障，不可破坏（hardness −1） |
| 水 | `water` | 流体源方块（等级 0）；空桶舀取得水桶。**Build 26 起可流动**：扰动后扩散出 `water_flow_1..7` 流动体（见下方[流体](#流体流动等级与相遇规则alpha-build-26)） |
| 岩浆 | `lava` | 流体源方块（等级 0），光照 15；空桶舀取得岩浆桶。Build 26 起可流动，扩散出 `lava_flow_1..3`，流动岩浆保持发光 |
| 冰 | `ice` | 寒冷生物群系生成 |
| 浮冰 | `packed_ice` | 寒冷生物群系生成 |
| 蓝冰 | `blue_ice` | 寒冷生物群系生成 |
| 雪块 | `snow_block` | 雪原生成 |
| 雪层 | `snow_layer` | 雪原表层薄雪装饰 |
| 黑曜石 | `obsidian` | 深层岩浆池缘生成（确定性 hash 置换）；需钻石镐才能掉落 |

## 矿石与深板岩（13 种）

矿石方块默认掉自身，放入熔炉冶炼成对应材料（`src/core/Smelting.js`）。

| 方块 | name | minTier | 冶炼产物 |
| --- | --- | --- | --- |
| 煤矿石 | `coal_ore` | 1 | 煤炭 |
| 铁矿石 | `iron_ore` | 2 | 铁锭 |
| 金矿石 | `gold_ore` | 3 | 金锭 |
| 钻石矿石 | `diamond_ore` | 3 | 钻石 |
| 绿宝石矿石 | `emerald_ore` | 3 | 绿宝石 |
| 红石矿石 | `redstone_ore` | 3 | 红石（微光，光照 9） |
| 青金石矿石 | `lapis_ore` | 2 | 青金石 |
| 铜矿石 | `copper_ore` | 2 | 铜锭 |
| 深板岩 | `deepslate` | 1 | 深层石层基岩质石材 |
| 深板岩煤矿石 | `deepslate_coal_ore` | 1 | 煤炭 |
| 深板岩铁矿石 | `deepslate_iron_ore` | 2 | 铁锭 |
| 深板岩金矿石 | `deepslate_gold_ore` | 3 | 金锭 |
| 深板岩钻石矿石 | `deepslate_diamond_ore` | 3 | 钻石 |

## 建材（35 种）

| 方块 | name | 获取 / 来源 |
| --- | --- | --- |
| 橡木/云杉/白桦/深色橡木/金合欢原木 | `oak_log` 等 | 树木砍伐（斧类工具）；4 木板可合成回原木 |
| 橡木/云杉/白桦/深色橡木/金合欢木板 | `*_planks` | 原木加工（合成），最常用的合成原料 |
| 橡树/云杉/白桦/金合欢树叶 | `*_leaves` | 树冠生成；半透明带透光孔 |
| 圆石 | `cobblestone` | 石头合成；熔炉配方原料，熔炼得石头 |
| 苔石 | `mossy_cobblestone` | 要塞等结构生成 |
| 石砖 | `stone_bricks` | 4 石头合成；要塞主材 |
| 苔石砖 / 裂石砖 | `mossy_stone_bricks` / `cracked_stone_bricks` | 要塞结构生成；裂石砖也可由石砖熔炼 |
| 红砖块 | `brick_block` | 粘土球熔炼成红砖后再合成 |
| 砂岩 / 红砂岩 | `sandstone` / `red_sandstone` | 沙漠地表生成 |
| 石英块 | `quartz_block` | 下界要塞区域生成 |
| 玻璃 | `glass` | 沙/红沙熔炼；半透明 |
| 白色混凝土 | `white_concrete` | 建筑用纯色方块 |
| 白色陶瓦 | `white_terracotta` | 建筑用方块 |
| 白色羊毛 | `white_wool` | 羊掉落；床配方原料，村民收购 |
| 干草块 | `hay_block` | 村庄农田生成 |
| 书架 | `bookshelf` | 要塞图书馆生成，含书纹侧面 |
| 铁块 / 金块 / 钻石块 / 绿宝石块 / 青金石块 / 煤炭块 | `iron_block` 等 | 9 锭/矿物压缩合成；铁傀儡召唤用铁块 |

## 功能方块（24 种）

| 方块 | name | 获取 / 来源与用途 |
| --- | --- | --- |
| 工作台 | `crafting_table` | 3×3 合成入口（背包仅 2×2），见 [Inventory-Crafting](Inventory-Crafting) |
| 熔炉 | `furnace` | 8 圆石合成（minTier 1）；燃料+熔炼 |
| 箱子 | `chest` | 8 木板合成；27 格存储，内容确定性生成见战利品表 |
| 潜影盒 | `shulker_box` | 潜影壳/箱子/潜影壳 竖排合成；27 格容器，**破坏时内容跟随盒体掉落** |
| 白色床 | `white_bed` | 3 羊毛×3 木板合成；**头尾双格半高形制（9/16，可走上）**，按朝向放置（Build 27）；右键设重生点（单机）+ 夜间入睡（见 [生存机制](Survival-Mechanics)）；下界/末地/天域睡床爆炸 |
| TNT | `tnt` | 5 火药 + 4 沙合成 |
| 火把 | `torch` | 煤 + 木棍合成 ×4；光照 14，cross 渲染 |
| 海晶灯 | `sea_lantern` | 结构战利品（瞭望塔等）；光照 15 |
| 红石灯 | `redstone_lamp` | 信号点亮发光（光照 15） |
| 红石火把 | `redstone_torch` | 红石 + 木棍合成；恒供信号源，光照 14 |
| 红石粉 | `redstone_wire` | 信号传导线，cross 渲染 |
| 红石块 | `redstone_block` | 9 红石合成；常开信号源 |
| 拉杆 | `lever` | 木棍 + 圆石合成；开关信号（方块+物品**双注册**） |
| 石按钮 / 橡木按钮 | `stone_button` / `oak_button` | 2 圆石 / 2 木板合成；脉冲信号（石按钮双注册） |
| 活塞 | `piston` | 木板+铁锭+圆石+红石合成；推拉方块 |
| 粘性活塞 | `sticky_piston` | 粘液球 + 活塞合成；可拉回方块 |
| 活塞头 | `piston_head` | 活塞伸出时的动态方块，不可正常获取 |
| 音符盒 | `note_block` | 8 木板 + 红石合成 |
| 橡木门 / 铁门 | `oak_door` / `iron_door` | 木板 / 铁锭合成；**2 格高双格门，4 朝向 + 开合状态**（Build 27 真实薄板形制 3/16 贴边）；右键开关木门，**铁门仅红石**；村庄房屋自动生成双格门 |
| 橡木活板门 | `oak_trapdoor` | 6 木板合成；关=格底水平板，开=竖板贴边（4 朝向 + 开合状态，Build 27）；右键开关 |
| 凋零骷髅头颅 | `wither_skeleton_skull` | 凋零骷髅掉落；与灵魂沙摆 T 型召唤凋灵（方块+物品双注册） |
| 信标 | `beacon` | 3 玻璃 + 下界之星 + 5 黑曜石合成；金字塔基座激活给 buff，光照 15 |

## 作物与植物（20 种）

| 方块 | name | 说明 |
| --- | --- | --- |
| 耕地 | `farmland` | 锄地对草方块/泥土使用获得；靠近水分层时作物生长更快 |
| 小麦（8 阶段） | `wheat_crop_0` … `wheat_crop_7` | **8 个生长阶段各为独立方块 id**（阶段不依赖 id 连续，`src/core/crops.js` 惰性查表）；每 8s 一拍随机推进 1 段，湿润耕地概率 0.3→0.6；成熟收获 = 小麦×1 + 种子 1–3，未熟仅种子×1 |
| 草丛 | `tall_grass` | 草原装饰，cross 渲染；**破坏 40% 掉小麦种子**（种子主来源） |
| 睡莲 | `lily_pad` | 水面 flat 渲染装饰 |
| 向日葵 | `sunflower` | 平原装饰，cross 渲染 |
| 红色蘑菇 / 棕色蘑菇 | `red_mushroom` / `brown_mushroom` | 蘑菇岛/树荫生成 |
| 蘑菇柄 / 红色蘑菇盖 / 棕色蘑菇盖 | `mushroom_stem` 等 | 巨型蘑菇结构组成 |
| 仙人掌 | `cactus` | 沙漠生成 |
| 南瓜 | `pumpkin` | 平原生成；铁傀儡召唤材料 |
| 西瓜 | `melon` | 破坏得西瓜片；**不再由世界生成**（Build 25 起村庄农田改种小麦），创造物品栏可得 |

## 下界 / 末地 / 天域方块（19 种）

| 方块 | name | 获取 / 来源 |
| --- | --- | --- |
| 下界岩 | `netherrack` | 下界主体地形；熔炼得下界砖 |
| 灵魂沙 | `soul_sand` | 下界地形；凋灵召唤基座 |
| 岩浆块 | `magma_block` | 下界地形；自发光（光照 6） |
| 下界砖块 | `nether_bricks` | 下界要塞主材（minTier 1） |
| 荧石 | `glowstone` | 下界生成 + 天域结构使用；光照 15 |
| 下界传送门 | `nether_portal` | 黑曜石门框 + 打火石点燃，portal 渲染，光照 13 |
| 末地石 | `end_stone` | 末地主岛地形 |
| 紫珀块 / 紫珀柱 | `purpur_block` / `purpur_pillar` | 末地城主材 |
| 末地砖 | `end_stone_bricks` | 末地城结构 |
| 紫颂植株 / 紫颂花 | `chorus_plant` / `chorus_flower` | 末地外岛紫颂树 |
| 末地传送门框架 | `end_portal_frame` | 要塞传送门房生成，不可破坏 |
| 末地传送门框架（已嵌眼） | `end_portal_frame_eye` | 嵌入末影之眼后的状态 |
| 末地传送门 | `end_portal` | 12 框架全部嵌眼后激活，光照 15 |
| 末地折跃门 | `end_gateway` | 击杀末影龙后激活的返程折跃 |
| 龙蛋 | `dragon_egg` | 击杀末影龙后在主岛中心 (0,0) 生成；真实方块可挖走 |
| 末影水晶 | `end_crystal` | 末地黑曜石柱顶，为龙回血；光照 15 |
| 天域传送门 | `aether_portal` | 天域维度入口，portal 渲染，光照 13 |

## 叙事方块（13 种，Alpha Build 14–19）

世界观篇章「一潮三分」的载体方块（故事见 [Worldview](Worldview)）：石碑家族右键可读碑文；祭坛承载天域复潮与终局仪式；append-only 注册（id 只增不改不插）。

| 方块 | name | 获取 / 来源 |
| --- | --- | --- |
| 星髓矿石 | `star_marrow_ore` | 天域生成；**铁镐可挖**，直接掉落星髓；挖它会被潮鸣记仇 |
| 星髓块 | `star_marrow_block` | 星髓合成；神殿内殿封门块，天域石碑的顶帽底座 |
| 云绒块 | `cloud_wool` | 云絮合成；**任何高度坠落无伤**（群岛基建核心） |
| 风阵块 | `gale_block` | 合成；放置即向上生成 12 格气流柱，拆块顺柱清除 |
| 气流 | `wind_current` | 风阵块 / 漩风井生成，cross 渲染；站入风流柱被持续托举（Shift 下潜脱出） |
| 风纹石碑 | `wind_stele` | 天域碑位生成（九章正文 + 候潮 / 归云章） |
| 烬纹石碑 | `ember_stele` | 下界碑位生成（烬火纪 4 章） |
| 苔纹石碑 | `moss_stele` | 主世界碑位生成（雨土纪 3 章） |
| 界纹石碑 | `end_stele` | 末地碑位生成（彼岸 2 章，碑芯只刻半截） |
| 恒昼祭坛 | `aether_altar` | 天空神殿内殿圣所；风暴图腾召唤守誓巨像、三残页 + 三心核复潮 |
| 潮心祭坛 | `tide_altar` | 复潮后由恒昼祭坛置换；右键献三潮之证开启候潮 |
| 原初祭坛 | `primordial_altar` | 候潮后由潮心祭坛置换；右键可复读候潮章 |
| 鲸骨块 | `whale_bone_block` | 鲸骨冢结构生成（月白肋纹建材，镐类可采集） |

## 流体：流动等级与相遇规则（Alpha Build 26）

水与岩浆会**真实流动**（`src/core/FluidSim.js`）。源方块（`water` / `lava`）等级恒 0 且永不衰减；流动体是独立方块 id——`water_flow_1..7`（1 最强，紧邻源）与 `lava_flow_1..3`，等级随方块 id 直接进存档与联机，零迁移。

| 规则 | 行为 |
|---|---|
| 触发 | 只在流体或其邻居被**放置/破坏/爆炸/活塞扰动**时扩散——**静态海洋/岩浆海永不自发流动**（原版同款策略） |
| 扩散节奏 | 水每 250ms 一步，岩浆每 500ms 一步（更粘滞）；下落**满强**（等级 1），水平扩散逐级 **+1 衰减** |
| 消退与升级 | 切断源头后流动体逐级波状消退，超上限变空气；供给变强（如上游来水）则**直接升级** |
| 相遇固化 | 水 × 岩浆**源** → **黑曜石**；水 × **流动**岩浆 → **圆石**；**流动岩浆**流向水 → **石头**（原版三条） |
| 桶 | 空桶**只能舀流体源**，流动中的流体不可舀；倒出则生成源方块 |
| 发光 | 流动岩浆保持光照 15 |
| 观感 | 水面高度按等级渲染（源 8/9 高，下落柱满高），不同高的相邻流体画出台阶侧壁（原版式部分水位） |

联机时流体由 **host/单机权威模拟**，客户端不跑模拟、靠 host 的批量方块广播收敛（见 [联机协议](Network-Protocol) 的 `block_set_batch`）。

## 门、活板门与床的形制（Alpha Build 27）

门/活板门/床从"一整块"升级为**真实形制**，状态（半格/朝向/开合）用独立方块 id 家族表达（`src/core/blockShape.js`；旧存档与联机协议零迁移，旧单格门加载时自动补齐上半）：

| 形制 | 规格 | 行为 |
|---|---|---|
| 门 | 2 格高双格薄板，厚 **3/16** 贴边；4 朝向 + 开合 | 右键开关（**铁门仅红石**）；关门挡人、开门可过；开门朝向绕固定铰链转 90°；放置时朝向贴玩家所站边，**破坏任一半连动另一半**，掉落整个门的材料 |
| 活板门 | 关 = 格底水平板；开 = 竖板贴边（4 朝向） | 右键开关；红石同样驱动 |
| 床 | 头尾双格、高 **9/16** 半高（枕头/毯子纹理），可像台阶一样走上 | 按朝向放置；睡眠玩法见 [生存机制](Survival-Mechanics) |

门与活板门面板**不可 auto-jump 踏越**（原版语义，杜绝坡顶"爬门穿门"）；红石供电切换**整扇门**状态（见 [Redstone](Redstone)）。

## 挖掘掉落等级门控（minTier）

门控判定收口在 `Game._blockDropName`：方块 `def.minTier > 0` 时，需手持**类型匹配**的工具（`held.tool === def.tool`）且 `held.tier ≥ minTier` 才掉落。**徒手/低级工具仍能挖碎方块，只是不掉落**（单机不进背包、联机不发 `drop_spawn`）。挖掘速度不受门控影响（速度只看工具类型匹配，另见 [Tools-Farming](Tools-Farming)）。

| minTier | 所需镐级 | 涵盖方块 |
| --- | --- | --- |
| 1 | 石镐+（木镐无效） | 石头、深板岩、煤矿石/深板岩煤矿石、圆石、苔石、石砖/苔石砖/裂石砖、红砖块、下界砖块、砂岩/红砂岩、石英块、熔炉 |
| 2 | 铁镐+ | 铁矿石、铜矿石、青金石矿石、深板岩铁矿石、铁块 |
| 3 | 钻石镐+ | 金矿石、红石矿石、钻石矿石、绿宝石矿石、深板岩金/钻石矿石、金块、钻石块 |
| 4 | 仅钻石镐（tier 4） | 黑曜石（hardness 12） |

- 特殊掉落也在 `_blockDropName` 分支：`gravel` → 10% `flint`（其余掉自身）；新增特殊方块掉落**勿在调用点散写**，统一加分支。
- 矿石挖掘经验按 `ORE_XP` 表（煤 1 / 红石 2 / 青金 3 / 钻 7 / 绿宝 7，铁金不给）；**掉落被门控拒绝时经验也不给**。
- 注意 `BlockRegistry.register` 是白名单——def 新增字段必须显式透传，否则静默丢弃（`minTier` 曾被吞）。

## 双注册与创造物品栏

- **同名双注册**（既是方块又在 `ItemDefs` 注册物品）：`lever`（拉杆）、`stone_button`（石按钮）、`wither_skeleton_skull`（凋零骷髅头颅）。
- **名称异构双注册**：方块 `redstone_torch` ↔ 物品 `redstone_torch_item`（红石火把）；物品 `bone_meal` 与 `bone_meal_item` 两个名字同为"骨粉"（历史遗留，使用交互两个名字都接受——注意 `bone_meal` 并非方块）。
- 创造物品栏**方块优先、同名只显示一次**：`InventoryScreen.renderCreative` 先列方块（跳过 `air`），再用 `Set` 过滤同名物品（见 `src/ui/InventoryScreen.js`）。

> 素材来源：src/blocks/BlockDefs.js、src/core/FluidSim.js、src/core/blockShape.js、src/core/BlockRegistry.js（源码枚举与实测计数）、docs/agent-notes/survival-items.md、fluid-sim.md、docs/worldview.md（叙事归属）、GitHub Releases alpha-build-14 ~ alpha-build-27
