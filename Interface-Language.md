# 界面与多语言

Tiderift 界面支持 **11 种语言**（Alpha Build 5 引入本地化系统，Build 6 / 7 / 9 陆续扩展）：全部界面文本与方块 / 物品 / 怪物名称均已本地化，语言选择**即选即存**，重启游戏后保持。

## 切换语言

共有三个入口，效果相同：

| 入口 | 位置 | 操作 |
|---|---|---|
| 地球按钮（主界面） | 主菜单主页一排小按钮中 | 点击像素风地球图标（无文本）打开语言列表 |
| 地球按钮（暂停菜单） | `ESC` 暂停菜单 | 同上；离开暂停菜单后返回暂停界面 |
| 视频设置「语言」行 | 视频设置「音频与操作」组 | 点击循环切换到下一种语言（顺序同下表） |

语言列表单列展示全部 11 种语言（各用**本语言自称**显示，如「日本語」「العربية」），**当前语言高亮**；点击任意一行立即生效并保存，无需确认或重启。`ESC` / 点击遮罩 / 返回键关闭列表。

## 支持的语言

| 语言 | 自称 | 加入版本 | 备注 |
|---|---|---|---|
| 简体中文 | 简体中文 | Build 5 | 默认语言，翻译键的基准原文 |
| 繁體中文 | 繁體中文 | Build 5 | 按 Minecraft 台服译名惯例（終界 / 界伏 / 凋零怪 / 鐵魔像等） |
| English | English | Build 5 | — |
| Français | Français | Build 6 | 按 MC 官方 fr_fr 术语 |
| Deutsch | Deutsch | Build 6 | 按 MC 官方 de_de 术语 |
| 日本語 | 日本語 | Build 6 | 按 MC 官方 ja_jp 术语 |
| 한국어 | 한국어 | Build 6 | 按 MC 官方 ko_kr 术语 |
| العربية | العربية | Build 7 | 按 MC ar_sa 风格；**界面布局保持 LTR**（见下） |
| Русский | Русский | Build 9 | 按 MC 官方 ru_ru 术语 |
| Español | Español | Build 9 | 按 MC es_es 口径 |
| Português | Português | Build 9 | pt-BR 口径 |

**覆盖范围**：主菜单 / HUD / 暂停菜单 / 死亡界面 / 信标界面 / 背包 / 箱子 / 熔炉 / 交易 / 配方查看面板 / 命令面板 / 信息栏 / 四界游记 / 御风赛道 / 建筑蓝图 / 旧航路修复面板的全部界面文本，加上**全部方块 / 物品 / 怪物名称**（快捷栏物品名气泡、准星目标名、Boss 血条名、命令面板刷怪按钮名）都会跟随语言切换；Build 34–37 新增的四套玩法界面（游记 / 赛道 / 蓝图 / 航标）与机关房、潮候文案同样 10 包齐全。存档槽位的时间戳也按当前语言格式化。

> **已知限制**：阿拉伯语仅做文本翻译，界面布局仍为 LTR，暂不做 RTL 镜像。另外**服务器下发的文本不翻译**（如管理广播、踢出原因、房间开关提示），按服务器原文显示。

## 实现要点（给开发者）

- **模块**：`src/i18n/index.js`（`t` / `initLocale` / `setLocale` / `onLocaleChange` / `LOCALES` / `localeLabel`）+ `src/i18n/locales/` 十个语言包（以 `en.js` 键集为基准，**925 键**；Build 24 LAN +4、Build 27 睡眠消息 +3、Build 34–37 New Horizon 分四批共 +219、Build 38–49 分多批再 +45、B51–B56 额外内容 +147、B57–B58 手册与成就 +100）；语言选择持久化在 `Settings.language`（`loadSettings` 白名单校验，非法值回落 zh-CN），`main.js` 启动时最先 `initLocale()`。
- **键约定**：`t()` 以**简体中文原文为键**（如 `t('单人游戏')`）——zh-CN 零字典直接返回原文，其余语言查包、缺项回落原文，支持 `{name}` 占位符插值。新加界面文本时各语言包要同步补键（正则扫 `t('…')` 字面量与 en.js 键集比对可做全量审计，`tests/i18n-parity.mjs` 兜底）。
- **例外：F3 调试屏不进 i18n**（Build 49）：技术面板的标签恒英文（字段会随调试需要不断增加，每加一行翻 10 个语言包不现实），数值里的生物群系 / 维度 / 方块名仍走 `t()`，与信息栏同源。新增调试字段时**不要**往语言包加键。
- **名称字典**：`src/i18n/names.js` 的 `NAME_I18N[注册名] = 十一列数组`（简 / 繁 / En / Fr / De / Ja / Ko / Ar / Ru / Es / Pt），共 **322 条**（Build 46 增加草径，Build 51–56 增加 16 种潮工/回响方块与 10 种焦点物品）；`src/i18n/name.js` 的 `tName(name, fallback)` 按语言 id 映射列下标，缺项回落注册侧简体。注册侧数据（`BlockCN` / `ItemCN` / `MobTypes.displayName`）保持简体不动，出口处翻译；names.js 扩列用逐行变换脚本 + 前列深度比对断言，勿手抄。
- **显示名统一出口**：`src/ui/itemName.js` 的 `getDisplayName(name)`——Hotbar / InventoryScreen / ChestScreen / FurnaceScreen / TradeScreen / RecipeViewer 六处共享，勿再建本地副本；怪物名出口 `tName(mob.type.name, mob.type.displayName)`（BossBar / CommandPanel / 准星三处，MobTypes 23 种全覆盖）。
- **刷新机制**：常驻 UI（主菜单 / 暂停菜单 / 死亡界面等构造期写死文本的面板）必须注册 `onLocaleChange` 重绘；容器类界面打开时才渲染，天然自愈。语言切换相关踩坑（变量遮蔽、实例分裂探针等）见[踩坑备忘集](Known-Pitfalls)。
- **新增语言四步**：`i18n/index.js`（`LOCALES` + `PACKS`）→ `name.js`（`LANG_IDX`）→ `names.js`（扩列）→ `locales/` 新文件；`Settings.language` 白名单走 `LOCALES.some` 自动放行。翻译完成后程序化校验：键集 missing / extra 双向为零、占位符多重集一致、`node --check`。

## 相关页面

- [操作与键位](Controls) —— `ESC` 与界面操作的完整键位
- [方块图鉴](Blocks) / [物品图鉴](Items) / [生物图鉴](Mobs) —— 名称已按语言切换
- [踩坑备忘集](Known-Pitfalls) —— i18n 批次踩坑

> 素材来源：GitHub Releases（illagerCPR/Tiderift，alpha-build-5 / 6 / 7 / 9 / 13、beta-build-34 ~ 58 发布说明；B51–B56 两批各扩 ten-语文案（机器原因码、施法失败码、残片与进阶 lore、回响碑文）与 en 键 678 → **825**；B58 教程 12 章正文 + 成就 19 项名称与说明再 +100 → **925**）；project-mc/src/i18n/（index.js / names.js / name.js）、src/ui/itemName.js、src/ui/LanguageScreen.js、src/core/Settings.js；源码实测（en **925** 键 / names **322** 条 ×11 列）；project-mc/docs/agent-notes/ui-misc.md（Build 5 / 6 / 7 / 9 / 13 批次备忘）、journal.md / races.md / blueprints.md / ruins.md / phenomena.md（B34–B37 新文案）、ui-misc.md（B42 更名 / B43 导入文案 / B49 面板）；project-mc/README.md（特性列表「多语言界面」条目、已知限制）
