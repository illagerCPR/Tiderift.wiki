# 测试指南

面向贡献开发者的测试体系说明。项目**无测试框架、无 lint、无 typecheck**，所有回归由三类自建测试覆盖：**客户端纯 node 套件**、**服务器套件**与**浏览器手工/eval 探针验证**。前两类由一键跑批入口 `./server/tests/run-all-tests.sh`（即 `npm test`）统一驱动并进 CI；第三类是人工/agent 驱动的冒烟验证，产出需人工复核，不进 CI。

Build 65 起，客户端 125 个碎片套件按领域归并为 **10 个领域套件 + 6 个独立/元套件**；Build 65 把服务端套件迁入 `server/tests/`，Build 66 再把 31 个服务端套件归并为 **6 个域套件**（2 个纯 node + 4 个联机）。旧套件没有删除：每个旧套件成为新域套件里的一个 `isolated()` 分节，保留原断言与分段汇总。

## 测试体系总览

| 类别 | 位置 | 数量 | 依赖 | 进 CI |
|---|---|---|---|---|
| 客户端套件 | `tests/*.mjs` | **16**（10 领域 + 6 独立/元） | 无（纯 node 直跑） | 是 |
| 服务器套件 | `server/tests/*.mjs` | **6**（`store`、`room-ledgers` 纯 node；`net-lifecycle`、`admin-security`、`gameplay-sync`、`extra-content` 联机） | 纯 node 直跑，或真实 LAN 服务器（3001） | 是 |
| 浏览器手工 + eval 探针 | 无固定文件 | — | Vite dev server（5173）等真实页面环境 | 否 |

当前基线（Build 66 本地实跑）：客户端 **16 套件 / 54,648 断言**，服务端 **6 套件 / 1,076 断言**，合计 **22 套件 / 55,724 断言**，输出 `RESULT: ALL PASS`。

两类回归共享同一份 runner 纪律：

- 客户端套件经 `tests/harness.mjs`（`assert(name,cond,extra)` 累积、`ok(cond,msg)` fail-fast 默认静默、`configure({verbose:true})`、`finish(label)`）逐条打印 `PASS`，任一断言失败打印 `FAIL` 并以非零码退出；
- 服务器套件经 `server/tests/test-lib.mjs`（`configure({style})`、`counts()`、`finish()`；socket 关闭态走 `finish({natural:true})` 置 `process.exitCode`）；
- `tests/framework-guard.mjs` 是元断言：两侧各只有一份 runner、套件都 import 本侧框架、无复制粘贴失败样板、套件数不低于下限（当前客户端下限 12、服务端下限 5，防目录被清空后的假绿）；
- 共享模块放 `tests/lib/` 与 `server/tests/lib/`（`game-env.mjs`、`isolate.mjs`、`server-paths.mjs`、`ws-track.mjs`）——单层扫描会拦截顶层多出来的 runner/套件样板。

## 客户端套件（16 个）

`tests/` 顶层现有 16 个套件文件（10 个领域套件 + 6 个独立/元套件），按 `run-all-tests.sh` 的 `PURE_NODE_SUITES` 顺序列出。合并套件内部按 `// ── <旧套件名> ──` 分段，每段包在 `isolated()`（`tests/lib/isolate.mjs`）里还原 `globalThis` 改动；新增断言优先追加到对应主题套件的分节，不再为每个批次新建碎片文件。

| 套件 | 断言数 | 覆盖（旧套件已并入） |
|---|---|---|
| `worldgen` | 2,458 | 世界生成/结构/群系/洞穴/维度/loot/传送门（structure/loot/cave/biome/dimension determinism、nether 与 end 结构、aether 结构、潮火之炉、鲸骨冢、末地城、原初祭坛等） |
| `endgame` | 418 | 末影龙/折跃门/终局篇（DragonAI、龙蛋、原初祭坛与纹章、听潮门控、四界同潮演出） |
| `rendering` | 486 | 网格/光照/阴影/天空/水色/交叉面（贪心合并与 u/v 轴、B59 光模/实体光/天空大气/软阴影/水体、B60 彩色光数据层与渲染层、B61 背光面、B64 交叉面双绕向） |
| `player-animation` | 950 | 皮肤/骨架/动作/蹲伏/表情（skinview3d 六面对拍、legacy 64×32、第一人称手、HumanoidAnimator、MobRig、转身/死亡/飞行前倾、B62 蹲伏、B63 表情包络） |
| `player-world` | 3,724 | 流体/物理/设置/爆炸/索敌/射线/账本索引（build26 流体、build30 水中上岸与氧气、build42 面板与设置、build48 TNT、build62 索敌豁免、ray-sphere 与 mob-ray-select、modifiedBlocks 索引、B65 资源释放与 B66 写方块守卫） |
| `content` | 1,632 | 门床形制/方块材质/更名/草径/存档导入导出（build27/28、build29 更名与图标、build46/47 草径、build43 存档转移、B65 XSS 转义与深层净化） |
| `gameplay-systems` | 1,192 | 游记/航标/竞速/蓝图/遗迹/漏斗/熔炉/现象/教程/成就（journal/waymarks/race/blueprint/ruin + reward、hopper、furnace、phenomena、B58 教程与成就、B53 断坊与长时 soak） |
| `extra-content` | 2,894 | 工业/魔法/额外内容组合与性能（extra-content-unit、industry/magic、build52 生产网络、build53 分拣漏斗/收割机/压力表、build54 四潮、build55 遗迹与进阶、build56 双开联动与性能、build56 世界规则矩阵） |
| `ui` | 526 | 主界面/菜单/槽位/调试屏/书写方向/布局（build23 LAN 状态、build24 修复、build45 槽位底纹、build49 调试屏、build57 打磨、build58 创造栏行距、B62 界面修复、B63 RTL、B65 聊天与按键门控） |
| `net-tooling` | 296 | 网络消息/账本/重连/落盘回放/镜像与发布脚本（net-message-guard、net-block-ledger、net-reconnect、room-persist-replay、build57/64 的发布流水线与脚本、B65 客户端输入校验与 B66 远端只记账） |
| `i18n-parity` | 39,628 | 10 语言包键集与占位符全量对齐 + 静态/动态键覆盖审计（`master=779` = 静态 456 + 动态 323） |
| `leak-guards` | 61 | 资源释放守卫（unloadChunk 三 mesh、InventoryScreen.dispose、光标层契约、B65 音频监听器/HUD 缓存/Worker 释放/掉落物释放） |
| `version-pin` | 7 | 版本常量唯一来源（`BUILD`/`VERSION_LABEL` 断言 + 套件无第二处字面量版本钉值的元断言） |
| `framework-guard` | 8 | 测试框架元断言（两侧各一份 runner、无第二份本地 runner、无复制粘贴样板、每个套件 import 本侧框架、套件数下限） |
| `game-behavior` | 226 | Game.js node 级行为回归（boot/帧循环/射线链/生存挖掘/重开生命周期/床重生点保留；假环境 `tests/lib/game-env.mjs`；B65 帧循环续链与跨存档状态复位） |
| `ui-audio-smoke` | 142 | `src/ui` + `src/audio` 的最小 DOM 壳下全量 import 冒烟与具名导出核对 |

## 服务器套件（6 个）

全部在 `server/tests/`，`run-all-tests.sh` 把它们分进 `SERVER_PURE_SUITES`（不需要起服，直接实例化 `Room` / 调 store）与 `SERVER_LIVE_SUITES`（需要 3001 已起服）。合并方式与客户端同构：每个旧套件是 `isolated()` 分节，保留原断言与分段汇总；联机段结束由 `server/tests/lib/ws-track.mjs` 关闭本段连接并等服务器处理 close，等价旧版「每套件一进程」退出时的清理，避免玩家/房间泄漏到下一节。

| 套件 | 断言数 | 依赖服务器 | 覆盖（旧套件已并入） |
|---|---|---|---|
| `store` | 58 | 否 | 世界落盘往返、配置清洗、房间文件名单射（旧 test-store / test-hardening-store 等） |
| `room-ledgers` | 237 | 否 | 蓝图/游记/航标/赛道/遗迹账本与快照往返（旧 test-blueprint / test-journal / test-waymark / test-race / test-ruin） |
| `net-lifecycle` | 266 | 是 | 协议端到端、房间生命周期、换房/重建、维度同步、重连握手、皮肤/档案、管理鉴权与心跳（旧 test-mp / test-stage5 / test-stage6 / test-dim / test-reconnect / test-profile / test-idea4 / test-skinlog 等） |
| `admin-security` | 202 | 是 | 管理面板 API、备份、限速、安全加固（旧 test-admin / test-hardening-net / test-hardening-edge 及 B65 新增的同源/Origin/传输上限/过期口令边界） |
| `gameplay-sync` | 136 | 是 | 容器、漏斗、熔炉、箭矢、表情、速率统计与队伍（旧 test-t5 / test-idea2 / test-flow / test-furnace / test-emote / test-stage12 等） |
| `extra-content` | 177 | 是 | 工业/魔法/额外内容组合矩阵（旧 test-extra-content / test-industry / test-magic / test-extra-synergy / test-extra-matrix） |

新增服务器断言优先追加到对应域套件的分节（`// ── test-xxx ──` 或 `// ── <case> ──`）；只有全新子系统或需要独立进程隔离时才新建 `server/tests/<主题>.mjs`，并在 `run-all-tests.sh` 对应数组加一项。

> 旧套件名在 `Changelog` 的历史版本节里仍按当时口径出现；它们现在是上表套件内的分节。旧命令 `node server/test-xxx.mjs` 已不适用——入口统一为 `server/tests/run-all-tests.sh` 与 `npm test`。

## 一键跑批

```bash
npm test        # 等价于 ./server/tests/run-all-tests.sh（Build 31 起 npm test 即入口；B65 起脚本移入 server/tests/）
```

CI 与本地共用的同一入口，**任何套件失败整体退出 1**。套件清单不写死数量——客户端套件即脚本顶部 `PURE_NODE_SUITES` 数组（新增只加一行），服务器纯 node 与联机套件分列 `SERVER_PURE_SUITES` / `SERVER_LIVE_SUITES`。流程：

1. 先跑 **16** 个客户端纯 node 套件（放最前，避免占用 3001 端口检查）；
2. 再跑 **2** 个服务器纯 node 套件（`store`、`room-ledgers`，不依赖起服）；
3. 检查 3001 端口空闲（被占用则报错退出，需先 `./start.sh server-stop`）；
4. 清空 `server/world/` 与 `server/config.json`，保证干净状态；
5. `./start.sh server` 起真实服务器，等 3001 就绪（最多 10 秒，超时退出）；
6. 依次跑 **4** 个服务器联机套件（`net-lifecycle` → `admin-security` → `gameplay-sync` → `extra-content`；顺序保留依赖）；
7. `./start.sh server-stop` 停服；全部通过输出 `RESULT: ALL PASS`；
8. 收尾**自动清除**鉴权账号与测试世界（API 级 + 文件级 `rm server/config.json` + `rm -rf server/world/`，恢复默认无鉴权；Alpha Build 23）。

### Docker 镜像冒烟（独立于回归套件）

`.github/workflows/docker.yml` 的 `smoke` job 在 amd64 上真实构建并起容器，检查：`GET /` 返回客户端、`GET /admin` 返回管理面板、`GET /api/status` 返回 JSON、目录穿越返回 404、`/ws` 完成 `hello → welcome` 握手，以及 `docker restart` 后服务仍可用。它验证的是**镜像装配与同源托管**，不替代 `run-all-tests.sh`；镜像本身不包含 `tests/`、`server/tests/`、`client-sim.mjs` 或运行数据，不能在容器里跑回归。详见[Docker 一体化部署](Docker-Deployment)。

## 重要注意事项

### 回归测试非幂等

回归测试对**同一台持续运行的服务器**非幂等，重复跑批会被污染：

- 测试房间与世界存档会累积（遗留 `server/world/*.json`）；
- 鉴权用例会改动口令（`server/config.json` 遗留 adminAccounts）——鉴权断言依赖「未开启」或明确账号前提，遗留账号会污染后续断言。

重复跑批前请重启服务器，或清空 `server/world/` 与 `server/config.json`——`run-all-tests.sh` 已自动处理（清状态后起全新服务器；跑批**收尾**还会再清一次，连续跑批更省心）。另注意：跑批**中途**的非幂等仍存在（前序联机套件会留下管理账号），后序套件的管理 API 断言必须带 Bearer 头（从 config.json 读未过期账号），否则 401 假阴性。

### 服务器套件时序敏感

- 套件里的 `waitFor(p, pred, timeout)` 助手必须**等待并 resolve 具体消息对象**（如 `waitFor(B, m => m.t === 'drop_spawn' && m.name === 'apple')`），不要 `resolve(true)`——CI 与本地时序不同（消息经 waiter 而非 inbox 到达）时，非对象假值会让断言失真；
- 新增用例沿用既有套件的 `waitFor` 模式，不要用固定 sleep 凑时延；
- 提交联机相关改动前**连跑 3 次** `run-all-tests.sh` 压时序，防止偶发竞态漏过单次跑批。

### headless / 浏览器验证口径

- **音频**：headless 听不到声音，断言走引擎内部——eval 动态 `import('/src/audio/AudioEngine.js')`（与页面同模块实例）包一层 `_noise/_tone` 计数，直调事件方法断言调用数；
- **画面**：agent-browser screenshot 对持续渲染的 WebGL 画布可能冻结在旧帧，画面级验证以 `gl.readPixels` 帧缓冲导出为准（render → readPixels → 小画布 → toDataURL）；DOM 截图不受影响；
- **rAF 节流**：headless/后台标签页帧极慢，依赖 requestAnimationFrame 节拍的逻辑会失真——与帧率/时序强耦合的验证（如周期性上行消息、服务端计数类断言）改走 node 套件；
- **指针锁**：playwright 无 pointer lock 能力，ESC 暂停/死亡屏等流程只能 eval 直调 `pauseMenu.show()` / `deathScreen.show()`；agent-browser 能捕获指针锁做真实输入验证，但 agent 驱动不可重复，不进 CI 回归门槛；
- **Vite HMR 实例分裂陷阱**：页面开着时编辑过某模块后，动态 `import('/src/xxx.js')` 裸 URL 会拿到与页面**不同的模块实例**（dev server 给 import 规格永久加 `?t=`）——先 `fetch('/src/main.js')` 提取页面实际 import 的 URL 再 import 同一 URL；生产 build 无此问题。

### 域套件的分节纪律

- 每个旧套件在新套件里保留 `// ── <旧名> ──` 分段注释与 `await isolated(async () => { ... })`，分节内自有 `finish` 调用；新加断言优先追加到同主题分节的末尾，或写一个新的 `// ── <case> ──` 分节；
- `isolated()` 会还原该分节对 `globalThis` 的改动（含动态 import 后的缓存污染副产物）；**不要**在分节外留下全局状态，也不要在分节里 `process.exit`；
- `framework-guard` 只按单层扫描 `tests/` 与 `server/tests/` 顶层，共享库必须放 `lib/` 子目录；
- 改了套件组织（合并/新建/改名）后同步改 `run-all-tests.sh` 的数组、`framework-guard` 的下限和文档；服务端套件数下限 5、客户端套件数下限 12 是防目录被清空的最低保护，不是目标值。

## 相关页面

- [开发工作流](Dev-Workflow) —— 修改后验证要求、CI、交付纪律、docs 归档约定
- [安全与加固](Security) —— B65–B66 的校验与侵入面清单
- [架构总览](Architecture-Overview) / [服务器内部](Server-Internals) —— 被测系统结构
- [确定性世界生成](Deterministic-Worldgen) —— 确定性测试锁定的原理背景
- [联机指南](Multiplayer-Guide) / [服主运维](Server-Hosting) —— 手动联机验证环境
- [已知陷阱](Known-Pitfalls) —— 各批次踩坑速查

> 素材来源：README §回归测试/§开发命令；`server/tests/run-all-tests.sh`（`PURE_NODE_SUITES` 16 项 + `SERVER_PURE_SUITES` 2 项 + `SERVER_LIVE_SUITES` 4 项）；`tests/*.mjs` 与 `server/tests/*.mjs` 头注释；`tests/harness.mjs`、`server/tests/test-lib.mjs`、`tests/lib/{game-env,isolate}.mjs`、`server/tests/lib/{server-paths,ws-track}.mjs`；`tests/framework-guard.mjs`、`tests/version-pin.mjs`；`docs/development.md` §回归测试与 CI、`docs/agent-notes/*.md`（B65 测试归并、B66 服务端六域套件）；本地实跑 `server/tests/run-all-tests.sh`（**16 + 6 = 22 套件、55,724 断言全绿 `RESULT: ALL PASS`**；各套件实测断言数：worldgen 2458 / endgame 418 / rendering 486 / player-animation 950 / player-world 3724 / content 1632 / gameplay-systems 1192 / extra-content 2894 / ui 526 / net-tooling 296 / i18n-parity 39628 / leak-guards 61 / version-pin 7 / framework-guard 8 / game-behavior 226 / ui-audio-smoke 142；server：store 58 / room-ledgers 237 / net-lifecycle 266 / admin-security 202 / gameplay-sync 136 / extra-content 177）；GitHub Releases beta-build-65 / beta-build-66
