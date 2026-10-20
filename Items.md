# 物品图鉴

Tiderift 共注册 **140 种物品**（`ItemRegistry` 运行时计数，含 `lever`、`stone_button`、`wither_skeleton_skull` 三种与方块同名的双注册物品；其中 13 种为 Alpha Build 14–19 世界观篇章新增，见下方「叙事物品」）。README 中"85 个物品图标"为旧口径——源码内联 SVG 图标实际 140 个（每个注册物品 1 张），两者冲突时以源码注册数为准。

物品定义在 `src/items/ItemDefs.js`（`reg(name, def, svg)` 白名单注册，关键字段 `stack`/`food`/`tool`/`tier`/`damage`/`armorSlot`/`armorPoints`）。物品获取途径汇总：合成（[Inventory-Crafting](Inventory-Crafting)）、熔炼、挖掘/击杀掉落、结构战利品箱（确定性生成，见 [World-Generation](World-Generation)）、村民交易（绿宝石体系，见 [Villages-Villagers](Villages-Villagers)）。

## 工具（35 种）

**5 材质 × 4 工具 + 5 剑**。等级 tier 决定挖掘掉落门控与速度：`TOOL_TIER_SPEED` = {1: 2, 2: 4, 3: 6, 4: 8}；**金质单独 9× 速度但 tier=1**（与木质同级，挖不动高级矿）。耐久 = tier × 100（盔甲系统整体无耐久，工具按 tier 定值）；剑不是挖掘工具。

| 材质 | tier | 耐久 | 剑伤害（2+tier） | 成品 |
| --- | --- | --- | --- | --- |
| 木质 wood | 1 | 100 | 3 | 木镐/木斧/木铲/木锄/木剑 |
| 石质 stone | 2 | 200 | 4 | 石镐/石斧/石铲/石锄/石剑 |
| 铁质 iron | 3 | 300 | 5 | 铁镐/铁斧/铁铲/铁锄/铁剑 |
| 金质 gold | **1** | 100 | 3 | 金镐/金斧/金铲/金锄/金剑（速度快、等级低） |
| 钻石 diamond | 4 | 400 | 6 | 钻石镐/钻石斧/钻石铲/钻石锄/钻石剑 |

| 工具 | name | 获取 / 用途 |
| --- | --- | --- |
| 弓 | `bow` | 合成（木棍×3 + 线×2）；按住蓄力、松手发射，初速 `28×(0.3+0.7c)`、伤害 `2+round(6c)`，消耗 `arrow`×1（创造不耗） |
| 箭 | `arrow` | 合成 ×4（燧石+木棍+羽毛）；村民可购 |
| 盾牌 | `shield` | 合成；持握格挡 |
| 剪刀 | `shears` | 合成 |
| 钓鱼竿 | `fishing_rod` | 合成 |
| 打火石 | `flint_and_steel` | 铁锭 + 燧石合成（shapeless）；点燃下界门、点火 |
| 桶 / 水桶 / 岩浆桶 | `bucket` / `water_bucket` / `lava_bucket` | 空桶**仅能舀流体源**（流动中流体不可舀，Build 26；Build 32 修复舀取落空）/ 对面倒出；岩浆桶可作熔炉燃料 |
| 牛奶桶 | `milk_bucket` | 对牛使用空桶获得，stack=1 |

## 盔甲（16 种）

4 材质 × 头/胸/腿/靴。`armorSlot` 决定装备槽，`armorPoints` 按原版点数；减伤公式 `amount *= 1 - min(20, armor) * 0.04`（最高 80%），armor 由装备槽 4 格汇总。无耐久消耗。

| 材质 | 头盔 helmet | 胸甲 chestplate | 护腿 leggings | 靴子 boots |
| --- | --- | --- | --- | --- |
| 皮革 leather | 1 | 3 | 2 | 1 |
| 铁 iron | 2 | 6 | 5 | 2 |
| 金 gold | 2 | 5 | 3 | 1 |
| 钻石 diamond | 3 | 8 | 6 | 3 |

（`armorPoints` 单位为护甲点；每 2 点折 1 盾 HUD 图标，见 [Survival-Mechanics](Survival-Mechanics)。）

## 食物（16 种，`food` 字段 > 0）

| 食物 | name | 饱食度 food | 获取 |
| --- | --- | --- | --- |
| 苹果 | `apple` | 4 | 树叶掉落/村民出售；村民收购 |
| 金苹果 | `golden_apple` | 4 | 战利品（末地船/天空神殿）；村民可购（5 绿宝石） |
| 面包 | `bread` | 5 | 3 小麦合成；村民可购 |
| 牛排 | `cooked_beef` | 8 | 生牛肉熔炼；村民可购 |
| 生牛肉 | `beef` | 3 | 牛掉落；村民收购 |
| 熟鸡肉 | `cooked_chicken` | 6 | 生鸡肉熔炼 |
| 生鸡肉 | `raw_chicken` | 2 | 鸡掉落 |
| 熟鳕鱼 | `cooked_cod` | 5 | 钓鱼获得生鳕鱼后熔炼 |
| 胡萝卜 | `carrot` | 3 | 村庄农田；村民收购 |
| 马铃薯 | `potato` | 1 | 村庄农田；村民收购 |
| 烤马铃薯 | `baked_potato` | 5 | 马铃薯熔炼 |
| 西瓜片 | `melon_slice` | 2 | 破坏西瓜 |
| 饼干 | `cookie` | 2 | 小麦合成 ×8 |
| 腐肉 | `rotten_flesh` | 4 | 僵尸类掉落 |
| 蜘蛛眼 | `spider_eye` | 2 | 蜘蛛掉落 |
| 紫颂果 | `chorus_fruit` | 4 | 末地紫颂树；**食用随机短距传送**（`Game._chorusTeleport`） |

## 材料（38 种）

| 材料 | name | 获取 |
| --- | --- | --- |
| 木棍 | `stick` | 木板合成；几乎全部工具配方骨架 |
| 煤炭 | `coal` | 煤矿石熔炼/挖矿；火把与村民收购原料 |
| 木炭 | `charcoal` | 原木熔炼 |
| 铁锭 / 金锭 / 铜锭 | `iron_ingot` 等 | 对应矿石或粗矿熔炼 |
| 钻石 / 绿宝石 / 青金石 / 红石 | `diamond` 等 | 对应矿石熔炼/挖矿 |
| 下界石英 | `quartz` | 下界石英块/矿石 |
| 铁粒 / 金粒 / 钻石粒 | `*_nugget` | 小单位矿物 |
| 粗铁 / 粗金 / 粗铜 | `iron_ingot_raw` 等 | 挖矿直掉，熔炼成锭 |
| 粘土球 | `clay_ball` | 粘土块分解；熔炼成红砖 |
| 红砖 | `brick` | 粘土球熔炼；红砖块原料 |
| 下界砖 | `nether_brick` | 下界岩熔炼 |
| 线 | `string` | 蜘蛛掉落；弓配方 |
| 羽毛 | `feather` | 鸡掉落；箭配方 |
| 皮革 | `leather` | 牛掉落；皮革盔甲原料 |
| 骨头 | `bone` | 骷髅系掉落；合成骨粉 ×3 |
| 骨粉 | `bone_meal` | 骨头合成（shapeless ×3）——**与 `bone_meal_item` 双名注册共存**（历史遗留） |
| 火药 | `gunpowder` | 苦力怕/恶魂掉落；TNT 原料 |
| 粘液球 | `slime_ball` | 史莱姆掉落；粘性活塞原料 |
| 燧石 | `flint` | **沙砾挖掘 10% 掉落**（曾是幽灵物品，现已注册）；箭与打火石原料 |
| 染料 | `dye` | 所有颜色合并注册为 1 种（红色染料代表） |
| 糖 | `sugar` | 甘蔗加工 |
| 小麦 | `wheat` | 耕种收获；村民收购（16–24 换 1 绿宝石） |
| 鸡蛋 | `egg` | 鸡产出，stack=16 |
| 烈焰棒 | `blaze_rod` | 烈焰人掉落（10 经验）；可合成烈焰粉 ×2 |
| 烈焰粉 | `blaze_powder` | 烈焰棒合成；末影之眼原料 |
| 恶魂之泪 | `ghast_tear` | 恶魂掉落 |
| 潜影壳 | `shulker_shell` | 潜影贝掉落；潜影盒原料 |
| 下界之星 | `nether_star` | **凋灵击杀掉落**；信标合成核心 |
| 凋零骷髅头颅 | `wither_skeleton_skull` | 凋零骷髅掉落；与同名方块双注册 |

## 特殊物品（13 种）

| 物品 | name | 说明 |
| --- | --- | --- |
| 鞘翅 | `elytra` | `armorSlot: 'chest'`、`armorPoints: 0`——**穿胸甲槽但不减伤**；**末地船船长箱必出**（FORCED 保底）；穿后坠落自动展开滑翔（俯冲极速 ~27 m/s），撞墙减速并受伤停滑，见 [The-End](The-End) |
| 附魔之瓶 | `experience_bottle` | 右键饮用 **+3~11 经验**；多张战利品表与村民交易（2 绿宝石 2–4 瓶）可获取 |
| 末影珍珠 | `ender_pearl` | stack=16；末影之眼原料，战利品/末影人掉落 |
| 末影之眼 | `ender_eye` | 烈焰粉 + 末影珍珠合成；**掷出后飞向最近要塞**（80% 落回 / 20% 碎裂），嵌入传送门框架激活末地门 |
| 书 / 附魔书 | `book` / `enchanted_book` | 合成/战利品（要塞图书馆） |
| 地图 | `map` | 战利品 |
| 指南针 | `compass` | 战利品；村民可购（4 绿宝石） |
| 钟 | `clock` | 合成/战利品 |
| 鞍 | `saddle` | 战利品 |
| 命名牌 | `name_tag` | 战利品 |
| 矿车 | `minecart` | 合成，stack=1 |
| 船 | `boat` | 合成，stack=1 |

## 叙事物品（13 种，Alpha Build 14–19）

世界观篇章「一潮三分」的收集线与装备（故事见 [Worldview](Worldview)）；带 lore 的物品悬浮提示有灰字来历行。天域篇的复潮线与终局三潮线整理见 Worldview 的收集线速查表。

| 物品 | name | 获取 / 用途 |
| --- | --- | --- |
| 云絮 | `cloud_fluff` | 云绒兽掉落；云绒块原料；鲸骨冢考古箱 |
| 星髓 | `star_marrow` | 星髓矿石直接掉落（铁镐）；神殿圣所保底；潮冢 / 鲸骨冢箱可见 |
| 潮汐残页（涨潮 / 星髓 / 裂潮） | `page_rising` / `page_marrow` / `page_sunder` | 天域结构探索；带残文 lore；**复潮仪式材料**（三页 + 三心核对恒昼祭坛） |
| 风暴图腾 | `storm_totem` | 合成；对恒昼祭坛右键**召唤守誓巨像**（创造不消耗；房间关怪时拒绝） |
| 风暴之核 | `storm_core` | 守誓巨像掉落；**三潮之证**之一（风潮） |
| 心核碎片 | `heart_shard` | 守誓巨像掉落；复潮仪式材料（三枚） |
| 缚风之剑 | `wind_brand` | 伤害 7；神殿宝箱与巨像掉落链 |
| 御风斗篷 | `gale_cloak` | 护甲 3（胸甲槽）；**缓降**（落地钳制下坠速度）+ 天域跳跃增强 |
| 哀潮之泪 | `mourn_tear` | 哭嚎者必掉 1-2 / 潮火之炉箱保底；**三潮之证**之一（坠潮），tooltip 记坠潮哀鸣 |
| 雨潮残页 | `page_rain` | 潮冢箱保底 / 要塞箱约 3% 低权；**三潮之证**之一（雨潮），扣雨民祖训 |
| 原初纹章 | `primordial_emblem` | 听潮仪式结束发放（每人一枚，不可合成）；通关存档**佩戴**后无敌 + 创造式飞行 + 基岩心形（取下即失效） |

## 红石物品（5 种）

| 物品 | name | 说明 |
| --- | --- | --- |
| 红石火把 | `redstone_torch_item` | 红石 + 木棍合成；与方块 `redstone_torch` 名称异构双注册 |
| 红石中继器 | `repeater` | 信号中继/延时 |
| 红石比较器 | `comparator` | 信号比较 |
| 拉杆 | `lever` | 与同名方块双注册，创造物品栏只显示方块侧 |
| 石按钮 | `stone_button` | 与同名方块双注册 |

信号规则与建造要点见 [Redstone](Redstone)。

## 种植与杂项（4 种）

| 物品 | name | 说明 |
| --- | --- | --- |
| 橡树树苗 / 云杉树苗 | `oak_sapling` / `spruce_sapling` | 树叶破坏掉落，种植成树 |
| 小麦种子 | `wheat_seeds` | **草丛破坏 40% 掉落**（主来源）+ 收获成熟小麦 1–3；右键耕地播种 |
| 骨粉 | `bone_meal_item` | 与 `bone_meal` 双名注册；右键作物催熟 +1..+3 段 |

## 投掷 / 消耗类

以源码行为为准：**掷出类**仅 `ender_eye`（掷眼寻要塞，对空亦可掷）；**饮用类**仅 `experience_bottle`（+3~11 经验）；**催熟类**为骨粉两个注册名。源码未注册雪球（`snowball`）等原版投掷物，故不列入。

## 村民交易速览（绿宝石体系）

- **收购（玩家卖给村民）**：小麦 16–24、煤炭 12–20、胡萝卜 14–22、马铃薯 14–22、生牛肉 6–10、白色羊毛 10–16、苹果 8–14 → 1 绿宝石。
- **出售（村民卖给玩家）**：面包 1 宝石 ×4–6、箭 1 宝石 ×8–16、火把 2 宝石 ×16–24、铁锭 3 宝石 ×2–4、苹果 1 宝石 ×3–5、指南针 4 宝石 ×1、金苹果 5 宝石 ×1、牛排 2 宝石 ×4–8、附魔之瓶 2 宝石 ×2–4。

> 素材来源：src/blocks/BlockDefs.js、src/items/ItemDefs.js（源码枚举）、docs/agent-notes/survival-items.md、docs/worldview.md（收集线定稿）、GitHub Releases alpha-build-14 ~ alpha-build-19
