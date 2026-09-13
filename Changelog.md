# 版本历史

版本号采用 **Alpha Build X** 规则：每次功能交付完成（批次 push + CI 绿）BUILD 递增 1，`src/version.js` 是版本常量唯一来源，主界面与游戏内左下角常驻显示。发布纪律详见[开发工作流](Dev-Workflow)。

| 版本 | 发布日期 | tag | 主题 |
|---|---|---|---|
| CubeWorld Alpha Build 4 | 2026-09-13 | `alpha-build-4` | UI 打磨包 |
| CubeWorld Alpha Build 3 | 2026-09-13 | `alpha-build-3` | 信标 + 玩家 buff 系统（Idea-2D-③） |
| CubeWorld Alpha Build 2 | 2026-09-13 | `alpha-build-2` | 凋灵 Boss（Idea-2D-②） |
| CubeWorld Alpha Build 1 | 2026-09-13 | `alpha-build-1` | 确立版本号规则，首次正式发布 |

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

> 素材来源：GitHub Releases（illagerCPR/CubeWorld，tag alpha-build-1 ~ alpha-build-4 发布说明）、project-mc/src/version.js
