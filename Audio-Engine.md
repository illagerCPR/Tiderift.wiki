# 音频引擎

Tiderift 没有任何音频文件：全部音效、怪物语音、风声与 BGM 由 `src/audio/AudioEngine.js` 用 WebAudio 实时合成（零资产，延续 [渲染管线](Rendering-Pipeline) 的"SVG 程序化纹理"思路）。模块级单例 `audio`（`export const audio = new AudioEngine()`），`main.js` 与各系统直接 import 使用；挖矿的敲击、脚步的材质变化、夜晚怪物的低吼都由这一处驱动。

## 架构总览

| 组件 | 说明 |
|---|---|
| 单例 `audio` | `src/audio/AudioEngine.js` 末尾导出，全局唯一 |
| 总线 | sfx / music 两条分轨 → master（音量+静音统一控制）；环境音与 BGM 全走 music 分轨 |
| 合成原语 | `_noise({when, dur, filter, freq, q, gain, rate, attack, bus})` 噪声爆音；`_tone({when, dur, from, to, type, gain, attack, bus})` 振荡器滑音；`noiseBuf` 1s 白噪声缓存复用 |
| 静默早退 | 所有发声入口 `if (!this.ctx) return`——headless/未解锁环境零副作用 |

## 自动播放策略

- AudioContext 必须在**首次真实用户手势**后创建：`main.js` 调 `audio.installUnlock()` 在 document capture 挂 pointerdown/keydown；`unlock()` 幂等（无 ctx 则建 + suspended 则 resume）。
- 合成事件（如 eval 里 `document.body.click()`）**不解锁**——自动化验证必须走真实输入事件。
- 解锁前改设置不丢：`volume/enabled` 先记实例字段，`_buildGraph()` 建图时回放。

## 材质九类分路

`blockCategory(def)` 按名称启发式把方块归 9 类（按序匹配，源码正则摘录）：

| 顺序 | 名称特征 | 类别 |
|---|---|---|
| 1 | glass / ice / shulker / sea_lantern | glass |
| 2 | wool / carpet / bed / banner | cloth |
| 3 | plank / wood / log / door / fence / chest / … | wood |
| 4 | sand / gravel / soul / powder / dirt / farmland / … | gravel |
| 5 | grass / leaves / flower / crop / hay / … | grass |
| 6 | iron / gold / anvil / rail / piston / lantern / … | metal |
| 7 | snow | snow |
| 8 | `def.fluid` | liquid |
| 9 | 兜底 | stone |

`CATEGORY_PARAMS` 每类定滤波器/频率/时长/增益，挖掘/放置/破坏/脚步共用：

| 类别 | filter | freq | dur | gain | 附加参数 |
|---|---|---|---|---|---|
| stone | lowpass | 900 | 0.16 | 1.0 | — |
| wood | lowpass | 650 | 0.14 | 0.9 | thump 95 |
| gravel | highpass | 500 | 0.12 | 0.8 | — |
| grass | bandpass | 2600 | 0.09 | 0.7 | — |
| glass | highpass | 3200 | 0.12 | 0.8 | ping 1900 |
| metal | bandpass | 1400 | 0.14 | 0.85 | ping 900 |
| cloth | lowpass | 480 | 0.12 | 0.6 | — |
| snow | lowpass | 700 | 0.10 | 0.55 | — |
| liquid | lowpass | 600 | 0.14 | 0.7 | plop 260 |

未命中回退 stone。**新方块音色怪 → 先查是否被启发式误分类**（名称正则命中了别的类），再考虑调参。

## 方块与动作音效

| 事件 | 方法 | 触发锚点（均在 Game.js） |
|---|---|---|
| 挖掘命中 | `digHit(def)` | 挖掘碎粒定时器 `_miningPuffTimer`（0.25s 节拍，天然限频勿另加节流） |
| 破坏/放置 | `blockBreak(def)` / `blockPlace(def)` | 创造/生存破坏与放置路径 |
| 受伤 | `hurt(amount)` | `player.onHurt`（与红屏 flashDamage 同源） |
| 食用 | `eat()` | `player.eat` 成功分支 |
| 射箭/箭命中 | `bowShoot(charge)` / `arrowHit()` | `_releaseBow` / `_updateArrows`（远端视觉箭也响） |

挖掘/脚步/落地/水花随距离衰减（近大远小），与画面所见一致。

| 爆炸与引信（Build 48） | 说明 |
|---|---|
| `fuse()` | 点燃时的嘶声（短噪声爆音） |
| `explosion()` | 低频轰鸣：强 lowpass 噪声 + 下滑振荡器叠加，配合白闪与镜头震动 |

两者都由 `TntSystem` 调用（点燃/爆炸当帧各一次，不逐帧反复触发）。

### 脚步 / 落地 / 水花

`Game._updateFootsteps(dt)` 在 Game.update 末段调用：

- **距离驱动步频**：累计水平位移 ≥ 2.1m 播 `step(def)`（材质九类变调，带随机 rate 抖动）；涉水时 1.6m 播 `splash()`。
- **落地判定**：上一帧 `_prevFallSpeed > 8` 且本帧 onGround 且不在水中 → `land(def)`（闷响 + 低频冲击）。
- 材质取 `_blockUnderFoot()`：贴脚格 → 脚下 0.45m 兜底（流体不算材质）。
- 跨帧状态 `_wasOnGround/_prevFallSpeed/_stepDist` 是 Game 共享型字段，数值零值无害，构造函数无需重置。

### 手册与成就音效（Build 58）

| 事件 | 方法 | 触发锚点 |
|---|---|---|
| 教程章节解锁 | `chapterUnlocked()` | 章节**首次**解锁时（两声轻铃；开局批量解锁静默，不播） |
| 成就达成 | `achievement()` | 成就**首次**达成时（上行三音 + 高次噪片，与金色横幅同帧） |

两者都是一次性短音，由 `ProgressSystem` 在派发解锁/达成时调用；`AudioContext` 未解锁时静默早退（不为它加 fallback 计时器）。

### 表情音效（Build 63）

`emote()` 是本地播放表情时的一声轻提示（与右下角表情名提示同帧）。它是**表现层反馈**：远端玩家播表情时不响（只播动作），不听音也完全不影响功能；`AudioContext` 未解锁时同样静默早退。

## 怪物语音

| 机制 | 行为 |
|---|---|
| 预设表 | `VOICE_PRESETS` 按 typeName 预设 tones+noise（音量克制 0.05~0.16），收录 villager/cow/sheep/chicken/zombie/skeleton/creeper/spider/blaze/enderman/iron_golem/dragon/wither/shulker 等；未匹配回退 `VOICE_DEFAULT` |
| 模式变体 | `_mobVoice(typeName, dist, mode)`：hurt ×1.35 音高 / ×1.4 增益 / ×0.7 时长；death ×0.75 音高 / ×1.3 增益 / ×1.5 时长；idle 原样 |
| 距离衰减 | `att = 1 - dist/28`，>28 格全静音 |
| 限频 | 全局限频 `_gate('voice', 0.3)` 只门 idle（`mobIdle`）；受击/死亡是反馈音必须即时（`mobHurt/mobDeath` 不过门） |
| 钩子 | 环境叫声在 `Mob.update` 顶部（dragon/shulker 早退分支**之前**，`_voiceTimer` 4-12s 随机）；受击/死亡在 `MobManager.attackMob`（扣血处判 dead）与 `applyRemoteMobAttack`（远端同步伤害也响） |
| 怪 vs 怪 | `mobAttackMob` 链**不播受击音**——避免混战噪音，勿加 |

新增怪类型时在 `VOICE_PRESETS` 补一行；怪物 AI 细节见 [Entity-AI](Entity-AI)、[Mobs](Mobs)。

## 环境音与 BGM

`audio.tickAmbient(dt, daylight)` 每帧由 Game.update 驱动，**计划式调度**（无常驻节点）：

| 元素 | 行为 |
|---|---|
| 风声 swell | 随机 9-23s 间隔触发一次 4-6s 低通噪声涌动，强度随 daylight（增益 0.018 + 0.022×daylight），慢起音 |
| BGM 和弦垫 | 每 4.6s 一组和弦：C-G-Am-F 低音区循环（根音 130.81/98.0/110.0/87.31 Hz），正弦 + 微失谐 + 慢起音，`_bgmIndex` 顺序轮换 |
| 暂停 | 暂停时 Game.update 停止调用 → 自然静默（无节点泄漏），恢复即续 |
| 相位复位 | `audio.resetAmbient()` 必须在 `Game.start` 调（`sky.time` 重置旁）——否则新存档继承上一局的调度相位会显得"闹鬼" |

全部走 music 分轨，受 music 开关控制。

## 设置面

| 设置 | Settings key | 默认 | 生效路径 |
|---|---|---|---|
| 音效 | `sound` | `true` | `applySettings` → `audio.setEnabled`（master 静音） |
| 音乐 | `music` | `true` | `applySettings` → `audio.setMusicEnabled`（music 分轨 gain 0/0.5） |
| 音量 | `volume` | `60`（clamp 0-100） | `applySettings` → `audio.setVolume` |

视频设置面板三行：音量（步进 10 循环）/ 音效 / 音乐；设置存 `cubeworld-settings`（全局不按存档）。unlock 前改设置不丢（实例字段，`_buildGraph()` 时回放）。

## 设计约束（贡献者必读）

- 所有发声入口保持 `if (!this.ctx) return` 静默早退；新音效一律走 sfx/music 分轨，勿绕过 master。
- 新增怪先补 `VOICE_PRESETS`；新方块音色怪先查 `blockCategory` 误分类。
- 环境音保持计划式调度（无常驻节点），"暂停即静默"是设计行为；`resetAmbient()` 不许从 `Game.start` 挪走。
- 挖掘命中音挂在碎粒定时器上（天然 0.25s 限频），勿另加节流。
- headless 验证口径：听不到声，断言走引擎内部——动态 import 引擎模块、包一层 `_noise/_tone` 计数，再直调事件方法断言调用数/滤波频率；真实路径抽 2-3 条用同一探针复验。注意 Vite dev 下 `?t=` 时间戳 URL 会导致模块实例分裂（裸 URL import 会拿到假单例），生产 build 无此问题。

## 相关页面

[渲染管线](Rendering-Pipeline) · [架构总览](Architecture-Overview) · [Mobs](Mobs) · [Entity-AI](Entity-AI) · [Testing-Guide](Testing-Guide) · [Known-Pitfalls](Known-Pitfalls)

> 素材来源：docs/agent-notes/ui.md（Idea-3A 音频底座 / Idea-3A-② 怪物音·脚步·BGM）、docs/agent-notes/progression.md（B58 章节解锁 / 成就音效）、docs/agent-notes/rendering-animation.md（B63 表情音效 `emote()`）；project-mc/README.md（§特性列表"程序化音频"）；src/audio/AudioEngine.js、src/player/Game.js（音频接线处）、src/player/ProgressSystem.js（B58 音效调用点）结构抽查
