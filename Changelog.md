# 版本历史

版本号采用 **Alpha Build X** 规则：每次功能交付完成（批次 push + CI 绿）BUILD 递增 1，`src/version.js` 是版本常量唯一来源，主界面与游戏内左下角常驻显示。发布纪律详见[开发工作流](Dev-Workflow)。

| 版本 | 发布日期 | tag | 主题 |
|---|---|---|---|
| CubeWorld Alpha Build 7 | 2026-09-13 | `alpha-build-7` | 语言切换独立界面 + 阿拉伯语 + 手持物像素挤出 3D |
| CubeWorld Alpha Build 6 | 2026-09-13 | `alpha-build-6` | 多语言扩展（法 / 德 / 日 / 韩）+ Esc 关闭背包修复 |
| CubeWorld Alpha Build 5 | 2026-09-13 | `alpha-build-5` | 本地化系统（i18n 三语）+ 信标基座修复 |
| CubeWorld Alpha Build 4 | 2026-09-13 | `alpha-build-4` | UI 打磨包 |
| CubeWorld Alpha Build 3 | 2026-09-13 | `alpha-build-3` | 信标 + 玩家 buff 系统（Idea-2D-③） |
| CubeWorld Alpha Build 2 | 2026-09-13 | `alpha-build-2` | 凋灵 Boss（Idea-2D-②） |
| CubeWorld Alpha Build 1 | 2026-09-13 | `alpha-build-1` | 确立版本号规则，首次正式发布 |

## CubeWorld Alpha Build 7 —— 语言独立界面 + 阿拉伯语 + 手持物 3D

- 语言切换独立成界面（`src/ui/LanguageScreen.js`）：主界面与暂停菜单新增地球图标小按钮（像素风 SVG、无文本），点击打开语言列表（当前语言高亮），即选即存；视频设置语言行保留
- 新增阿拉伯语（العربية）：全部界面文本 + 272 条名称按 MC ar_sa 风格本地化；界面布局保持 LTR（不做 RTL 镜像，已知限制）
- 手持物立体化：工具 / 物品 / 火把等十字方块从双面贴图薄片改为 MC 风格**像素挤出**——每个不透明像素生成带厚度的小立方（只生成暴露面），剑刃、工具柄呈现真实 3D 厚度；远端玩家手持物共享受益
- 热修：命令面板生成实体的怪物名未跟随语言（字典路由错误，改走名称字典 `tName`）
- `BUILD` 递增至 7

## CubeWorld Alpha Build 6 —— 多语言扩展 + Esc 修复

- 新增 4 种界面语言：Français / Deutsch / 日本語 / 한국어（语言行 7 语循环，即选即存持久化）；全部界面文本 + 272 条名称按 Minecraft 官方 fr_fr / de_de / ja_jp / ko_kr 术语本地化
- 修复：物品栏打开时按 `Esc` 无法关闭（原实现直接忽略，现与箱子 / 熔炉 / 交易一致按 `Esc` 关闭，且不会误弹暂停菜单）
- `BUILD` 递增至 6

## CubeWorld Alpha Build 5 —— 本地化系统 + 信标基座修复

- 本地化（i18n）核心 `src/i18n/`：简体中文 / 繁體中文 / English 三语界面，语言在视频设置「音频与操作」组切换，即选即存（`Settings.language` 持久化）；主菜单 / HUD / 暂停 / 死亡 / 信标 / 背包 / 箱子 / 熔炉 / 交易 / 配方查看 / 命令面板 / 信息栏全量生效
- 三语名称字典：272 条覆盖全部方块 / 物品 / 怪物显示名（繁体按台服译名惯例：終界 / 界伏 / 凋零怪 / 鐵魔像等），快捷栏气泡与准星目标名跟随语言
- 信标修复：金字塔基座首层从 3×3 起（1~4 层 = 3×3 / 5×5 / 7×7 / 9×9），与原版一致（原实现从 5×5 起，整塔多耗 40 块）
- 热修 ×2：InfoBar 局部变量遮蔽 i18n `t()` 致创建 / 进入存档报错；命令面板 / 类 JEI 面板 / 视频设置切语言后静态文本残留旧语言（补语言切换重建 / 刷新机制）+ JEI 面板 5 处漏接翻译
- `BUILD` 递增至 5

## CubeWorld Alpha Build 4 —— UI 打磨包

- 世界加载屏：原版风泥土噪点平铺背景 + 压暗叠层，进度条同步泥土色
- 全界面按钮统一石质材质（新增 `src/ui/StoneStyle.js` 共享模块），危险动作为红棕 danger 变体
- 视频设置重排：分组两列网格（画面 8 项 / 光影增强 5 项 / 音频与操作 4 项）
- 暂停菜单保存按钮显式反馈（「✓ 已保存」+ 1.2s 防连点）
- `BUILD` 递增至 4，版本号同步纪律首次完整执行

## CubeWorld Alpha Build 3 —— 信标 + 玩家 buff 系统

- `Player.effects` 状态效果系统：信标 buff 与凋零 debuff 统一管理（移速/急迫/抗性/跳跃/力量）
- `beacon` 方块：原版式合成（下界之星 + 玻璃 3 + 黑曜石 5），夜间发光
- 金字塔基座检测（铁/金/钻石/绿宝石块 1~4 层）：层数决定效果等级与作用范围，拆层实时降级
- BeaconScreen 效果选择界面，4s 周期脉冲无缝续期 + 信标光柱渲染
- 本 tag 含版本号对齐修正（`BUILD=3`）

## CubeWorld Alpha Build 2 —— 凋灵 Boss

- 凋零骷髅头颅方块化：同名物品互通，T 型摆塔（4 灵魂沙 + 3 头颅）召唤
- WitherAI：召唤升空蓄能 → 环绕悬飞 → 低血狂暴提速，周期三连发凋灵之首扇形弹幕
- 凋灵之首弹射物：8 伤 + 凋零 II 10s（持续扣血可致死）+ 紫黑滤镜；Boss 免疫击退
- BossBar 多实例重构（凋灵红条 / 末影龙紫条可并存）
- 击杀掉落下界之星（信标合成核心材料）

## CubeWorld Alpha Build 1 —— 首次正式发布

- 确立版本号规则（Alpha Build X，每次功能交付 BUILD 递增 1）
- `src/version.js` 作为版本常量唯一来源（BUILD / VERSION_LABEL），主界面与游戏内左下角常驻显示
- 版本号与发布规则写入项目 AGENTS.md

> 素材来源：GitHub Releases（illagerCPR/CubeWorld，tag alpha-build-1 ~ alpha-build-7 发布说明）、project-mc/src/version.js
