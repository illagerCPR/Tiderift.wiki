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
| العربية | العربية | Build 7 | 按 MC ar_sa 风格；Build 63 起界面整体 **RTL**（`dir=rtl`，见下） |
| Русский | Русский | Build 9 | 按 MC 官方 ru_ru 术语 |
| Español | Español | Build 9 | 按 MC es_es 口径 |
| Português | Português | Build 9 | pt-BR 口径 |

**覆盖范围**：主菜单 / HUD / 暂停菜单 / 死亡界面 / 信标界面 / 背包 / 箱子 / 熔炉 / 交易 / 配方查看面板 / 命令面板 / 信息栏 / 四界游记 / 御风赛道 / 建筑蓝图 / 旧航路修复面板 / 游戏内手册 / 表情窗口 / 世界创建（额外内容选择）的全部界面文本，加上**全部方块 / 物品 / 怪物名称**（快捷栏物品名气泡、准星目标名、Boss 血条名、命令面板刷怪按钮名）都会跟随语言切换；Build 34–37 的四套玩法界面、机关房、潮候文案与 Build 51–56 的机器/施法文案同样 11 包齐全。存档槽位的时间戳也按当前语言格式化。

> **已知限制**：**服务器下发的文本不翻译**（如管理广播、踢出原因、房间开关提示），按服务器原文显示；**画布内绘制的文字不做镜像**（物品图标、远端头顶快捷栏这类 canvas 2D 内容），阿拉伯语下图标内的字形不会跟着翻转。

## 实现要点（给开发者）

- **模块**：`src/i18n/index.js`（`t` / `initLocale` / `setLocale` / `onLocaleChange` / `LOCALES` / `localeLabel`）+ `src/i18n/locales/` 十个语言包（以 `en.js` 键集为基准，**943 键**；Build 24 LAN +4、Build 27 睡眠消息 +3、Build 34–37 New Horizon 分四批共 +219、Build 38–49 分多批再 +45、B51–B56 额外内容 +147、B57–B58 手册与成就 +100、B59–B63 光效/蹲伏/表情/进度锁等 +18）；语言选择持久化在 `Settings.language`（`loadSettings` 白名单校验，非法值回落 zh-CN），`main.js` 启动时最先 `initLocale()`。
- **键约定**：`t()` 以**简体中文原文为键**（如 `t('单人游戏')`）——zh-CN 零字典直接返回原文，其余语言查包、缺项回落原文，支持 `{name}` 占位符插值。新加界面文本时各语言包要同步补键（正则扫 `t('…')` 字面量与 en.js 键集比对可做全量审计，`tests/i18n-parity.mjs` 兜底）。
- **例外：F3 调试屏不进 i18n**（Build 49）：技术面板的标签恒英文（字段会随调试需要不断增加，每加一行翻 10 个语言包不现实），数值里的生物群系 / 维度 / 方块名仍走 `t()`，与信息栏同源。新增调试字段时**不要**往语言包加键。
- **名称字典**：`src/i18n/names.js` 的 `NAME_I18N[注册名] = 十一列数组`（简 / 繁 / En / Fr / De / Ja / Ko / Ar / Ru / Es / Pt），共 **322 条**（Build 46 增加草径，Build 51–56 增加 16 种潮工/回响方块与 10 种焦点物品）；`src/i18n/name.js` 的 `tName(name, fallback)` 按语言 id 映射列下标，缺项回落注册侧简体。注册侧数据（`BlockCN` / `ItemCN` / `MobTypes.displayName`）保持简体不动，出口处翻译；names.js 扩列用逐行变换脚本 + 前列深度比对断言，勿手抄。
- **显示名统一出口**：`src/ui/itemName.js` 的 `getDisplayName(name)`——Hotbar / InventoryScreen / ChestScreen / FurnaceScreen / TradeScreen / RecipeViewer 六处共享，勿再建本地副本；怪物名出口 `tName(mob.type.name, mob.type.displayName)`（BossBar / CommandPanel / 准星三处，MobTypes 23 种全覆盖）。
- **刷新机制**：常驻 UI（主菜单 / 暂停菜单 / 死亡界面等构造期写死文本的面板）必须注册 `onLocaleChange` 重绘；容器类界面打开时才渲染，天然自愈。语言切换相关踩坑（变量遮蔽、实例分裂探针等）见[踩坑备忘集](Known-Pitfalls)。
- **新增语言五步**：`i18n/index.js`（`LOCALES` + `PACKS`）→ `name.js`（`LANG_IDX`）→ `names.js`（扩列）→ `locales/` 新文件 → 若是 RTL 语言再登记 `ui/direction.js` 的 `RTL_LOCALES`；`Settings.language` 白名单走 `LOCALES.some` 自动放行。翻译完成后程序化校验：键集 missing / extra 双向为零、占位符多重集一致、`node --check`。

## 从右到左：阿拉伯语 RTL（Build 63）

阿拉伯语是唯一的 RTL 语言，**唯一收口点是 `src/ui/direction.js`**：`RTL_LOCALES`（当前只有 `ar`）→ `applyLocaleDirection(locale)` 写 `<html dir/lang>`；`i18n/index.js` 的 `initLocale` 与 `setLocale` 各调一次，且**先换方向再通知重绘**（`onLocaleChange` 的监听器渲染时读到的已是新 `dir`）。界面代码不要自己判 `getLocale() === 'ar'`。

| 情况 | 做法 |
|---|---|
| flex 行、文本对齐、grid 自动排布、逻辑属性（`margin-inline-*` / `border-inline-start-width`） | `dir` 一键镜像；游戏 UI 绝大多数布局是 flex 行 + 居中，主体镜像因此自动完成 |
| 贴边常驻元素（主菜单版本号与许可入口、HUD 版本号、InfoBar、DebugScreen、ChatBox 与输入框、NoticeBanner） | 物理 `left/right` 不会被 `dir` 镜像，必须用 `anchorToSide(el, 'left'|'right', offset)` 登记「逻辑边 + 偏移」，方向变化时换边并置对侧 `auto` |
| 槽位顺序类（HUD 快捷栏、背包两条快捷栏行） | 用 `pinLtr(el)` 钉死 `dir="ltr"`——否则槽位 1 会被排到最右边，而数字键 1 仍选第一个槽 |
| 用户内容（聊天输入框、昵称/房间名输入框、聊天消息逐条） | `autoDirection(el)` / `dir="auto"`，跟随内容语言；IP/种子输入框直接 `dir="ltr"`（技术串不该跟着翻） |
| NoticeBanner 左侧强调边 | `border-inline-start-width` 逻辑属性，跟着方向走 |
| **不要镜像 canvas 里的文字** | 物品图标、`RemoteHotbarSprite` 这类 canvas 2D 字形排布是另一套，强行镜像会把图标弄反；已写进 README 已知限制 |

回归 `tests/build63-rtl.mjs`（61 断言）用最小 `document` 桩驱动 `applyLocaleDirection`，断言锚点在 ltr/rtl 之间换边、监听器只在变化时触发，并对源码做绊线（贴边元素不得再写死 `left:10px`）。

## 相关页面

- [操作与键位](Controls) —— `ESC` 与界面操作的完整键位
- [方块图鉴](Blocks) / [物品图鉴](Items) / [生物图鉴](Mobs) —— 名称已按语言切换
- [踩坑备忘集](Known-Pitfalls) —— i18n 批次踩坑

> 素材来源：GitHub Releases（illagerCPR/Tiderift，alpha-build-5 / 6 / 7 / 9 / 13、beta-build-34 ~ 64 发布说明；B51–B56 两批各扩 ten-语文案（机器原因码、施法失败码、残片与进阶 lore、回响碑文）与 en 键 678 → **825**；B58 教程 12 章正文 + 成就 19 项名称与说明再 +100 → **925**；B59–B63 光效开关 / 蹲伏 / 表情 / 进度锁 / README 文案再 +18 → **943**）；project-mc/src/i18n/（index.js / names.js / name.js）、src/ui/direction.js（RTL 唯一收口点）、src/ui/itemName.js、src/ui/LanguageScreen.js、src/core/Settings.js；源码实测（en **943** 键 / names **322** 条 ×11 列）；project-mc/docs/agent-notes/ui-misc.md（Build 5 / 6 / 7 / 9 / 13 批次备忘、B63 RTL 全节）、journal.md / races.md / blueprints.md / ruins.md / phenomena.md（B34–B37 新文案）、ui-misc.md（B42 更名 / B43 导入文案 / B49 面板）；tests/build63-rtl.mjs（61 断言）；project-mc/README.md（特性列表「多语言界面」条目、已知限制）
