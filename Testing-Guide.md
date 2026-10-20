# 测试指南

面向贡献开发者的测试体系说明。项目**无测试框架、无 lint、无 typecheck**，所有回归由三类自建测试覆盖：**服务器回归套件**、**客户端确定性测试**与**浏览器手工/eval 探针验证**。前两类由一键跑批入口 `./server/run-all-tests.sh` 统一驱动并进 CI；第三类是人工/agent 驱动的冒烟验证，产出需人工复核，不进 CI。

## 测试体系总览

| 类别 | 位置 | 数量 | 依赖 | 进 CI |
|---|---|---|---|---|
| 服务器回归套件 | `server/test-*.mjs` | 17 | 真实 LAN 服务器（`test-store` 除外） | 是 |
| 客户端确定性测试 | `tests/*.mjs` | 52 | 无（纯 node 直跑） | 是 |
| 浏览器手工 + eval 探针 | 无固定文件 | — | Vite dev server（5173）等真实页面环境 | 否 |

三类测试分工：确定性测试锁**世界生成与内容表**的确定性（联机各端一致的地基）；服务器套件锁**联机协议与管理面板**行为；浏览器验证覆盖**渲染/音频/UI** 等只能在真实页面观察的部分。

## 服务器回归套件（17 个）

逐套件运行前先启动服务器（`node server/index.mjs` 或 `./start.sh server`），**`test-store` 除外**（无需服务器，可直接跑）：

| 套件 | 覆盖 | 需要服务器 |
|---|---|---|
| `node server/test-mp.mjs` | 协议端到端 34 项（方块/玩家/掉落物/怪物/红石/多房间/命令） | 是 |
| `node server/test-store.mjs` | 世界落盘往返 15 项 | 否 |
| `node server/test-admin.mjs` | 管理面板 API 26 项 | 是 |
| `node server/test-stage5.mjs` | 世界内换房/重建世界/时间戳插值 16 项 | 是 |
| `node server/test-stage6.mjs` | 手持物品/死亡掉落物/鉴权过期与日志 20 项 | 是 |
| `node server/test-stage10.mjs` | RTT/快捷栏同步/掉落归属锁/多账号轮换 41 项 | 是 |
| `node server/test-stage11.mjs` | 白名单/权限/挥动联动/头顶快捷栏/抖动自适应 45 项 | 是 |
| `node server/test-dim.mjs` | 联机维度同步（维度化账本隔离/按维度转发） | 是 |
| `node server/test-t5.mjs` | 容器（箱子）账本协议 + 挖必掉 | 是 |
| `node server/test-idea2.mjs` | 箭矢/凋灵之首事件同步 16 项 | 是 |
| `node server/test-profile.mjs` | 玩家档案（上报收录/落盘/恢复）22 项 | 是 |
| `node server/test-idea4.mjs` | 房间设置开关/限速/备份 42 项 | 是 |
| `node server/test-skinlog.mjs` | 客户端皮肤拉取日志（IP + 用户名 + 结果写入 `/api/logs` 的 `skin-fetch` 条目） | 是 |
| `node server/test-reconnect.mjs` | 重连维度恢复握手与恢复前消息门控（Build 33：`world_ready`/`world_resumed` 顺序、档案位置维度优先、失效回放取消） | 是 |
| `node server/test-hardening-net.mjs` | Build 32 轮 5 网络层加固：S6 限速扩档 / S7 皮肤端点加固 / S10 删房清理 / S11 协议版本校验 / S12 心跳热生效 | 是 |
| `node server/test-hardening-edge.mjs` | Build 31 批次一边界加固 22 项：畸形 Host/URL 不崩服（400/500 兜底）、重复建房不夺 host、CREATE/JOIN 无跨房间幽灵成员、房间名 40 字符口径 | 是 |
| `node server/test-hardening-store.mjs` | Build 31 批次一落盘加固 25 项：tmp+rename 原子替换、畸形快照不崩服、坏档归档 `corrupt/`、restore 内层逐项校验 | 是 |

> 上表来自 README §回归测试，已逐一核对 `server/test-*.mjs` 文件实际存在。

## 客户端确定性测试（52 个）

全部位于 `tests/`，node 直跑无需服务器（CI 经 `run-all-tests.sh` 调用，52 个全部注册进 `PURE_NODE_SUITES` 数组——**清单以脚本内数组为准，新增套件只加一行**）。断言方式统一：经 `tests/harness.mjs`（Build 32 起唯一框架，`framework-guard` 元断言保证无第二份 runner 样板）逐条打印 `PASS`，任一断言失败打印 `FAIL` 并 `process.exit(1)`；Game.js 级套件另配 `tests/lib/game-env.mjs` 假环境（见下表）。下表按 `run-all-tests.sh` 的执行顺序列出：

| 文件 | 断言内容 |
|---|---|
| `structure-determinism.mjs` | 结构生成：同 seed 双次区块字节一致、生成顺序无关、跨区块结构连续、单区块耗时在预算内 |
| `loot-determinism.mjs` | 战利品/交易表：chestLoot 按 (seed, 表, 坐标) 双次逐字节一致、村民交易表结构合法、两端独立求解 chests 注册表完全一致 |
| `cave-determinism.mjs` | 自然洞穴：同 seed 双次区块字节一致、空腔密度合理（2%-12%）、基岩层与水下防倒灌壳保护规则、单区块耗时预算 |
| `biome-determinism.mjs` | 主世界群系：同 seed 群系/高度双次一致、抽样顺序无关、七群系全部在场且占比合理、高山海拔锚点、相邻列高度连续 |
| `dimension-determinism.mjs` | 已实现维度（下界等）地形：确定性、生成顺序无关、出生点安全 |
| `biome-scale-determinism.mjs` | 群系规模档位：small 档与旧版生成逐字节一致、档位单调放大、非法配置清洗兜底 |
| `portals-unit.mjs` | 传送门逻辑（假 World 内存方块表）：框校验/填充/拆门/自动返程门/账本搜门（含末地环） |
| `nether-fortress.mjs` | 下界要塞：维度作用域/记录自洽/布局确定性/区块落地/战利品表 |
| `nether-mobs.mjs` | 下界怪物：类型注册/模型一致/生成表分布/中立悬浮标记 |
| `end-islands.mjs` | 末地外岛：群系在场/密度带宽/锚点确定性/群系方块同源 |
| `end-dragon.mjs` | 末影龙：类型注册/柱顶水晶/DragonAI 状态机/击败链路/末地门控 |
| `end-gateway.mjs` | 龙败奖励链：折跃门注册/选址/建门/角度配对/返程喷泉门/幂等门控 |
| `end-city.mjs` | 末地城：方块/潜影贝注册/选址漏斗/落地/箱子三向/loot 保底/确定性 |
| `aether-structures.mjs` | 天域三结构：维度作用域/选址漏斗/落地/箱子三向/loot/确定性 |
| `aether-mobs.mjs` | 天域生物：类型注册/模型/生成表分布/悬浮被动标记 |

**Alpha Build 14 – Beta Build 29 新增（23 个）**：

| 文件 | 断言内容 |
|---|---|
| `aether-content.mjs` | 天域篇内容：方块/物品注册、石碑九章、名称 11 列、MobTypes 全员 names 覆盖 |
| `aether-boss.mjs` | 守誓巨像：注册/三阶段状态机只进不退/风弹与震地/图腾配方 |
| `i18n-parity.mjs` | 10 语言包键集与占位符全量对齐 + 静态/动态键（碑文/lore/群系名）覆盖审计 |
| `nether-steles.mjs` | 烬火纪碑文 4 章、石碑注册与维度计数 |
| `nether-structures.mjs` | 潮火之炉：选址漏斗/落地/碑位三向/FORCED 保底/确定性 |
| `overworld-steles.mjs` | 雨土纪碑文 3 章、苔纹石碑注册 |
| `overworld-structures.mjs` | 潮冢与村庄/要塞碑位：河段命中/水填语义/碑位三向/bbox 不外扩 |
| `end-steles.mjs` | 彼岸碑文 2 章、拾遗者 lore、龙留白断言 |
| `end-structures.mjs` | 拾遗者石环与守望界碑：密度/主岛硬编码位/折跃门与群系边界不变量 |
| `endgame-content.mjs` | 终局内容：原初祭坛/纹章注册、候潮章、append-only 纪律 |
| `endgame-tide.mjs` | 四界同潮演出：段配置/包络确定性/停写回落/接线绊线 |
| `endgame-finale.mjs` | 听潮仪式：门控真值表/纹章发放/`finaleDone` 持久化/成就横幅与佩戴 |
| `whale-barrow.mjs` | 鲸骨冢：注册/solve 确定性/归云章留白/风柱穿门 |
| `build20-fixes.mjs` | 石碑四格/中键取物/创造不可激怒/F5 三视角/永昼泄漏等七连修复 153 断言 |
| `build21-skins.mjs` | 皮肤：partRects/双层 overlay/`skin_set` 协议/Mojang 代理/回退链 391 断言 |
| `build22-fixes.mjs` | Build 22 修复批次回归（overlay 对齐/体素光染色等） |
| `build23-menu-lan.mjs` | 主界面 LAN 状态组件/皮肤输入框自适应/跑批自动清理 83 断言 |
| `build24-fixes.mjs` | Build 24 回归 71 断言：LAN 默认服务器设置（UI 引脚/存储键兼容/编辑不落盘与设为默认绊线/联机页地址输入框移除）、积雪针叶林树修复（双 seed 行为级 + surfaceY 扫描绊线）、i18n +4 键 ×10 包 |
| `build25-fixes.mjs` | Build 25 回归 36 断言：全景单机位（独立机位移除绊线）、树让位结构（`footprintsNear`/margin 3/守卫位于 rand 之后）、村庄农田原版化（行为级）、光照增强默认完整档 |
| `build26-fluid.mjs` | Build 26 流体 88 断言：注册家族与等级语义/扰动触发与静态海洋不流/供给重算与消退升级/相遇固化三条/桶仅舀源/联机批量通道/部分水位几何级断言 |
| `build27-doors-beds.mjs` | Build 27 门床 113 断言：状态家族注册/白名单透传/红石整扇切换/几何（3/16 门板、9/16 床面）/格内碰撞与 auto-jump 门禁/村庄双格门配对/旧存档迁移幂等 |
| `build28-block-textures.mjs` | Build 28 方块材质 251 断言：方块 ID 零漂移钉值 / 状态家族规模 / 白名单逐字段透传 / `faceTex` 四向解析 / `ChunkMesh` 六面 UV 实测 / 多面纠偏清单 / 全局 SVG 引用完整性与可渲染性 / 红石灯真机行为 / 图标链绊线 |
| `build29-rename-icons.mjs` | Beta Build 29 更名与图标 405 断言：更名落地（版本标签/标题/徽章/面板）× 创造栏技术方块过滤 × 等轴判定正反清单 / 三面贴图齐备 / 矩阵·亮度·multiply·缓存·`isStale` 绊线 / 7 站委托 / 旧图标链仅剩一处 |

**Beta Build 30 – 33 新增（14 个）**：

| 文件 | 断言内容 |
|---|---|
| `build30-water-exit-air.mjs` | Build 30 体验批次 42 断言：水中上岸助推（贴岸逐帧上爬/翻沿上岸/两格高墙不助推/潜游与坠水掠墙不干扰）/ `bodyInWater` 浸水判定 / 陆上 auto-step 保持 / 氧气原版口径（满氧 15 秒·溺水 2 血每秒·帧率无关）/ 接线绊线 |
| `leak-guards.mjs` | 资源释放回归守卫 51 断言（Build 31 批次二 + 轮 6 F5）：`unloadChunk` 三 mesh 释放 / `InventoryScreen.dispose()` 接线 / 光标层组合件契约 / `_disposeWorld` 单点收口 |
| `version-pin.mjs` | 版本钉值唯一来源 7 断言（Build 31 批次三）：`BUILD`/`VERSION_LABEL` 断言 + tests/ 无第二处字面量版本钉值的元断言（其余套件一律引用常量） |
| `framework-guard.mjs` | 测试框架元断言 8 断言（Build 32 轮 7）：`tests/harness.mjs` 与 `server/test-lib.mjs` 各一份存在 / 无第二处本地 runner / 无复制粘贴失败样板 / 每个套件都 import 本侧框架 / 套件数量下限防假绿 |
| `room-persist-replay.mjs` | 落盘节流 + 账本回放打包 45 断言（Build 32 轮 5）：`Room` 直接实例化不依赖服务器进程 |
| `net-message-guard.mjs` | 客户端消息入口防御 18 断言（Build 32 轮 5 S13）：`parseServerMessage` 脏输入 + `_handle` 空值不抛 |
| `ray-sphere.mjs` | 共享球体射线纯函数 740 断言（Build 32 轮 6）：命中/未命中/背向/相切/非单位方向口径 + 帧射线缓存与 UI 阻断清单唯一性 |
| `world-mod-index.mjs` | 修改方块账本分桶索引与热路径坐标键 359 断言（Build 32 轮 6）：索引一致性 + 与旧全量扫描实现等价性对照 |
| `mob-ray-select.mjs` | 怪物球体射线选择 + dispose 复用 + Boss 列表 2310 断言（Build 32 轮 6）：与改前逐字实现随机对拍 + 源码唯一性断言 |
| `cw1-mesh-stability.mjs` | CW-1 区块边界稳定态收敛 34 断言（Build 32 补网）：缺邻居构建 → 反向标脏 → 重建与参照构建逐顶点一致 |
| `ui-audio-smoke.mjs` | `src/ui` + `src/audio` import 冒烟 91 断言（Build 32 轮 7）：最小 DOM 壳下全量 import + 跨模块具名导出核对 |
| `game-behavior.mjs` | Game.js node 级行为回归 218 断言（Build 32 轮 8 起）：boot/帧循环/射线链/生存挖掘/重开生命周期/地形确定性/床重生点保留（B32-7/8）/无人守契约；假环境见 `tests/lib/game-env.mjs` |
| `net-block-ledger.mjs` | Build 33 空气方块入账 9 断言：远端方块修改写本地账本 + 区块卸载重载后保留且不回环 |
| `net-reconnect.mjs` | Build 33 重连恢复 13 断言：握手顺序、档案位置优先级与世界门控 |

## 一键跑批

```bash
./server/run-all-tests.sh   # 或 npm test（Build 31 起，两者同一入口）
```

CI 与本地共用的同一入口，**任何套件失败整体退出 1**。套件清单不写死数量——纯 node 套件即脚本顶部 `PURE_NODE_SUITES` 数组（新增只加一行），服务器套件即下方循环列表。流程：

1. 先跑全部 **52** 个确定性测试（纯 node，放最前避免占用 3001 端口检查）；
2. 检查 3001 端口空闲（被占用则报错退出，需先 `./start.sh server-stop`）；
3. 清空 `server/world/` 与 `server/config.json`，保证干净状态；
4. `./start.sh server` 起真实服务器，等 3001 就绪（最多 10 秒，超时退出）；
5. 依次跑 **17** 个服务器套件（test-mp → test-store → test-admin → test-stage5 → test-stage6 → test-stage10 → test-stage11 → test-idea2 → test-profile → test-idea4 → test-t5 → test-dim → test-reconnect → test-skinlog → test-hardening-net → test-hardening-edge → test-hardening-store）；
6. `./start.sh server-stop` 停服；全部通过输出 `RESULT: ALL PASS`；
7. 收尾**自动清除**鉴权账号与测试世界（API 级 + 文件级 `rm server/config.json` + `rm -rf server/world/`，恢复默认无鉴权；Alpha Build 23）。

## 重要注意事项

### 回归测试非幂等

回归测试对**同一台持续运行的服务器**非幂等，重复跑批会被污染：

- 测试房间与世界存档会累积（遗留 `server/world/*.json`）；
- 鉴权用例会改动口令（`server/config.json` 遗留 adminAccounts）——`test-stage11.mjs` 第 1 用例依赖"鉴权未开启"前提，遗留账号 = 鉴权开启，必炸。

重复跑批前请重启服务器，或清空 `server/world/` 与 `server/config.json`——`run-all-tests.sh` 已自动处理（清状态后起全新服务器；Build 23 起跑批**收尾**还会再清一次，连续跑批更省心）。另注意：跑批**中途**的非幂等仍存在（前序套件 test-admin/stage11 会留下管理账号），后序套件的管理 API 断言必须带 Bearer 头（从 config.json 读未过期账号），否则 401 假阴性。

### 服务器套件时序敏感

- 套件的 `waitFor(p, pred, timeout)` 助手必须**等待并 resolve 具体消息对象**（如 `waitFor(B, m => m.t === 'drop_spawn' && m.name === 'apple')`），不要 `resolve(true)`——CI 与本地时序不同（消息经 waiter 而非 inbox 到达）时，非对象假值会让断言失真；
- 新增用例沿用既有套件的 `waitFor` 模式，不要用固定 sleep 凑时延；
- 提交联机相关改动前**连跑 3 次** `run-all-tests.sh` 压时序，防止偶发竞态漏过单次跑批。

### headless / 浏览器验证口径

- **音频**：headless 听不到声音，断言走引擎内部——eval 动态 `import('/src/audio/AudioEngine.js')`（与页面同模块实例）包一层 `_noise/_tone` 计数，直调事件方法断言调用数；
- **画面**：agent-browser screenshot 对持续渲染的 WebGL 画布可能冻结在旧帧，画面级验证以 `gl.readPixels` 帧缓冲导出为准（render → readPixels → 小画布 → toDataURL）；DOM 截图不受影响；
- **rAF 节流**：headless/后台标签页帧极慢，依赖 requestAnimationFrame 节拍的逻辑会失真——与帧率/时序强耦合的验证（如周期性上行消息、服务端计数类断言）改走 node 套件；
- **指针锁**：playwright 无 pointer lock 能力，ESC 暂停/死亡屏等流程只能 eval 直调 `pauseMenu.show()` / `deathScreen.show()`；agent-browser 能捕获指针锁做真实输入验证，但 agent 驱动不可重复，不进 CI 回归门槛；
- **Vite HMR 实例分裂陷阱**：页面开着时编辑过某模块后，动态 `import('/src/xxx.js')` 裸 URL 会拿到与页面**不同的模块实例**（dev server 给 import 规格永久加 `?t=`）——先 `fetch('/src/main.js')` 提取页面实际 import 的 URL 再 import 同一 URL；生产 build 无此问题。

## 相关页面

- [开发工作流](Dev-Workflow) —— 修改后验证要求、CI、交付纪律
- [架构总览](Architecture-Overview) / [服务器内部](Server-Internals) —— 被测系统结构
- [确定性世界生成](Deterministic-Worldgen) —— 确定性测试锁定的原理背景
- [联机指南](Multiplayer-Guide) / [服务器搭建](Server-Hosting) —— 手动联机验证环境
- [已知陷阱](Known-Pitfalls) —— 各批次踩坑速查

> 素材来源：README §回归测试/§开发命令；`server/run-all-tests.sh`（`PURE_NODE_SUITES` 数组 + 服务器套件循环）；`server/test-*.mjs`（17 个，已核对存在）；`tests/*.mjs` 头注释与实跑输出（52 个全部本地实跑 PASS：build30 42 / leak-guards 51 / version-pin 7 / framework-guard 8 / room-persist-replay 45 / net-message-guard 18 / ray-sphere 740 / world-mod-index 359 / mob-ray-select 2310 / cw1-mesh-stability 34 / ui-audio-smoke 91 / game-behavior 218 / net-block-ledger 9 / net-reconnect 13）；`tests/harness.mjs` / `server/test-lib.mjs` / `tests/lib/game-env.mjs`；`docs/agent-notes/multiplayer.md`、`ui-misc.md`；`.github/workflows/ci.yml`；GitHub Releases alpha-build-20 ~ 28 / beta-build-29 ~ 33（新增套件断言数）
