# 开发工作流

面向贡献开发者的日常工作流程：环境搭建、开发命令、修改后验证、CI、交付纪律、版本发布与批次备忘制度。约定以仓库根目录 `AGENTS.md` 为权威，本页是其面向新贡献者的整理。

## 开发环境

| 项 | 要求 |
|---|---|
| Node.js | 18+（开发与 CI 均以 **Node 26** 验证，版本取自 `.nvmrc`；Build 42 收尾把测试里的废弃 `module.register` 迁到 `registerHooks`） |
| 前端依赖 | `npm install`（three / vite） |
| 服务器依赖 | `npm install --prefix server ws`；`./start.sh server` 缺依赖时会自动在 `server/` 下 npm install |
| 技术栈 | Vite 5 + Three.js 0.160，纯 vanilla JS（ESM 原生导入）；无 TypeScript、无 lint、无 typecheck、无测试框架（server 包名 `tiderift-server`） |
| 平台 | 双平台对标：Windows（PowerShell 5.1，`start.cmd`）与 Linux/macOS（bash，`start.sh`） |
| 文档分工 | README 只留用户向内容（Build 31 批次四出仓；Build 40 `348d79a` 再精简到 146 行，Build 58 补回「教程与成就」节，Build 63 补中英双语与贡献指南后为 **390 行**，另有 `README_en-US.md` **349 行**、`CONTRIBUTING.md` **202 行**）；开发者四节（含开发命令与回归明细）在 `docs/development.md`（**160 行**）；`docs/` 整体归并为 **15 个主题文件 / 1,085 行**（4 个顶层文档 + 8 篇 `agent-notes` + 3 篇 `archives`，Build 65） |
| 许可证 | **AGPL-3.0**（`package.json` 的 `license` 字段 + 根目录 `LICENSE`）；第三方组件声明在 `THIRD-PARTY-NOTICES.md`。见[开源协议](License) |

## 开发命令

| 命令 | 用途 |
|---|---|
| `./start.sh start` / `stop` / `restart` / `status` | Vite dev server 启停（http://127.0.0.1:5173；Windows 用 `.\start.cmd` 同款动作） |
| `./start.sh server` / `server-stop` | LAN 服务器启停（`ws://0.0.0.0:3001/ws` + 管理面板 http://127.0.0.1:3001/） |
| `node --check <file>` | 语法检查——**唯一可自动化验证手段**，每个改动文件都要跑 |
| `npm run build` | 生产构建（产物输出 `dist/`） |
| `npm run preview` | 预览构建产物 |
| `npm test` / `./server/tests/run-all-tests.sh` | 全套回归测试（Build 31 起 `npm test` 即入口，Build 65 起脚本位于 `server/tests/`，CI 同款入口，明细见 [测试指南](Testing-Guide)） |

注意：**不走 `npm run dev`**——`start.cmd` / `start.sh` 直接后台拉起 `node node_modules/vite/bin/vite.js`（Linux 下 `nohup` 常驻，pid 兜底在 `.run/`，日志 `dev-out.log`/`dev-err.log`）。端口 5173 无响应时先 `status`，必要时 `restart`。

## 修改后验证要求

1. `node --check` **每个**改动文件（无 lint/typecheck，这是唯一的自动化静态检查）；
2. 浏览器手测（playwright-cli / agent-browser，验证口径见 [测试指南](Testing-Guide)）；
3. **联机改动**：跑全套件回归 `./server/tests/run-all-tests.sh`，保持全绿；
4. 改动某子系统前，先读 `docs/agent-notes/` 对应主题备忘（见下文[批次备忘制度](#批次备忘制度)）。

## CI

`.github/workflows/ci.yml`：

| 项 | 内容 |
|---|---|
| 触发 | push 到 `master`、所有 PR、手动 `workflow_dispatch` |
| 并发 | 同 ref 新跑自动取消旧跑（`cancel-in-progress`） |
| 环境 | ubuntu-latest，Node **26**（取自 `.nvmrc`；缓冲端与 server 两份 package-lock），超时 10 分钟 |
| 步骤 | Install frontend deps（`npm ci`）→ Install server deps（`npm ci --prefix server`）→ Syntax check all JS sources（`node --check` 全量）→ Build frontend（`npm run build`）→ Run full regression suites（`./server/tests/run-all-tests.sh`，步骤名不写数量，防漂移——Build 31 批次三纪律） |

`node --check` 级语法由 build 与套件加载覆盖；agent 驱动的浏览器冒烟**不进 CI**。

### 部署：CI、Pages 与 Docker 已拆分（2026-11-02 / 2026-11-19 起）

| 工作流 | 触发 | 作用 |
|---|---|---|
| `ci.yml` | push `master` / PR / 手动 | 语法检查 + 构建 + 全套件（**不再部署**） |
| `release.yml`（B63 新增） | push `beta-build-*` tag / 手动 | 构建前端 → 打包 `dist`（tar.gz + zip + `SHA256SUMS`）→ 按 Conventional Commits 生成说明 → 创建/更新 GitHub Release |
| `deploy-pages.yml` | push `beta-build-*` tag / 手动 | 构建并部署到 GitHub Pages |
| `docker.yml` | push `master` / push `beta-build-*` tag / PR / 手动 | 构建并推送 GHCR 一体化镜像；PR 只构建，master 出 `:master`，tag 出正式版 |

要点：**push master 只跑 CI，不自动更新 Pages / Release**；线上 Pages 永远是"某个已发布 tag 的构建"。**B63 起三条发布工作流统一以 tag push 为触发点**——这是有意为之：Release 由 `release.yml` 用仓库 `GITHUB_TOKEN` 创建，而 GitHub 不会为 `GITHUB_TOKEN` 触发的事件再生 workflow run（防递归），`release: published` 永远收不到自动创建的 Release；同时避免 `push: tags` 与 `release: published` 撞进同一个 concurrency group 互相取消（旧版发布后仓库首页红叉的根因）。一次 tag push 同时触发三条互不依赖的流水线，推送后应分别确认 Release / Pages / Docker Image 三个工作流都成功。`github-pages` 环境策略 = 分支 `master` + tag `*`（`*` 不跨 `/`，改用 `release/1.0` 这类 tag 时要补 `*/*`）。手动补发/回滚：`gh workflow run deploy-pages.yml --repo illagerCPR/Tiderift --ref <tag 或 master>`。部署细节见[在线试玩与站点部署](Web-Deploy)与[Docker 一体化部署](Docker-Deployment)。

## 交付纪律

- **每完成一个阶段性批次（实现 + 验证 + 提交后）立即 `git push origin master`**，不积压未推送的本地提交；
- 推送后用 `gh run watch <runId> --repo illagerCPR/Tiderift --exit-status` 等 CI 变绿，再收尾汇报；
- 一个批次 = 一次 push + CI 绿 = 一个 Release（版本规则见下）。
- **一个 Build 可以含多个里程碑**：New Horizon 的做法是每个里程碑一次独立签名提交 + 一次 push + 等 CI 绿，但**只有该 Build 的最后一个里程碑才递增 `BUILD` 并发布**（A/B 保持 Build 33、C 内升 34；E 保持 34、D 内升 35；F-1 保持 35、F-2 内升 36）。不得把多个里程碑合成一笔提交，也不为中间里程碑提前升版本。
- **修复轮次可以留在同一 Build**：同一批里若出现回归（如 B48 轮 1 的村庄床与门、B40 的贴图拉伸修复），修复提交保留在**下一个** Build 里一起发——B40 就是"B39 的贪心合并回归 + AGPL/Pages 工程侧"同一 Release 上线；不要为了赶修复提前单独升版本。
- **已交付的计划/审计稿归档**：用 `git mv` 移入 `docs/archives/`（只读留档，不再续写），归档后同步改完仓库内所有引用路径（含 `src/` 注释里的文档引用）。活文档不进归档：`README.md`、`AGENTS.md`、`docs/TODO.md`、`docs/bug.md`、`docs/development.md`、`docs/worldview.md`、`docs/agent-notes/`（8 篇）与在办计划；Build 65 起已交付档案统一合入 `docs/archives/` 的 3 篇主题归档（build-plans / extra-content-design / narrative-design）。
- **发布授权（2026-10-23 起）**：只要本轮计划文件已明确写出该 Release（如 `docs/archives/build-plans.md` 写明发布 `beta-build-34`），CI 全绿后即直接 `git tag -s` + push tag + `gh release create`，**无需再逐次向用户确认**；计划未提及发布时才先问。
- **规划稿不等于已交付**：新增总纲/路线图（如 `docs/archives/extra-content-design.md`，B51–56 已按期交付并归档）可以独立提交，但要明确标注“只规划、不实施、不升版本”；在功能真正进入代码并发布前，不得把计划中的模块写成现有能力，也不得为规划稿递增 `BUILD`。

## 版本发布 checklist

- 版本格式 **`Tiderift Beta Build X`**（Build 1–28 以旧名发布为 `CubeWorld Alpha Build X`；**Build 29 起定名 Tiderift / 裂潮并转入 Beta**，X 连续不重置），每次功能批次交付（push + CI 绿）递增 1；
- 版本常量唯一来源 **`src/version.js`**（`BUILD` 数字 + `VERSION_LABEL` 模板）——递增版本只改这一个数字，其他地方一律引用常量，禁止硬编码版本文本；测试侧的版本钉值唯一来源是 **`tests/version-pin.mjs`**（Build 31 批次三，含「全仓无第二处钉值」元断言，其他套件一律 import 常量）；
- `BUILD` 递增必须**与 GitHub Release 同批次提交**：主界面（`MenuScreen.versionEl`）与游戏内 HUD 左下角（`Hud.versionTag`）引用 `VERSION_LABEL` 自动跟随，改常量即改界面；
- 发布前**核对 `src/version.js` 的 `BUILD` 数值 = 目标 Build 号**。历史教训：曾连续 3 个 Release 忘改常量，界面一直显示 Build 1，显示版本与实际版本脱节；
- 发布命令（tag 指向已绿的 master 提交；Build 29 起 tag 前缀 `beta-build-`，仓库已更名 `illagerCPR/Tiderift`、旧 URL 自动重定向）：

```bash
git tag -s beta-build-<X> -m "Tiderift Beta Build <X>"
git push origin beta-build-<X>
# 之后由 release.yml 自动生成说明并创建 Release，无需手工 gh release create
```

- **B63 起 Release 说明自动生成**：`scripts/release-notes.mjs` 读上一个发布 tag 到当前 tag 的提交，按 Conventional Commits 分成「新功能 / 修复 / 性能 / 重构 / 文档 / 测试 / 构建 / 持续集成 / 发布 / 其他」章节，未知 type 归「其他」；`--platform gitlab` 形态不列产物表、对比链接走 `/-/compare/`。手写说明会漏条目、也会让中英文 README 与 Release 页各说各的，所以不再手工维护。
- **GitLab 镜像侧同样 tag 触发**（B64）：`.gitlab-ci.yml` 只在 `beta-build-<X>` tag 上跑 `release` 与 `pages` 两个作业；`release` 作业先核对 `src/version.js` 的 `BUILD` 与 tag 号一致（不一致整条流水线失败、站点不发），再用 `scripts/gitlab-release.mjs` 以 `CI_JOB_TOKEN` 调 REST API 创建/更新 Release。分支提交零作业——日常 CI 与产物打包在主仓库侧完成。

### 修正已发布 tag 的正确姿势

需要重打 tag 时，`gh release delete` + `git push origin :refs/tags/<tag>` 之后，**不要**立即 `gh release create --target <sha>`——远端 tag 删除有传播延迟，会报错（`Release.target_commitish is invalid`）。正确顺序：

1. 本地 `git tag <tag> <sha>`；
2. `git push origin refs/tags/<tag>`；
3. 再创建 Release（`gh release create <tag> ...`，**不带** `--target`；B63 起也可直接推 tag 交给 `release.yml`）。

## 批次备忘制度

- 额外内容（工业 / 魔法）的任何改动前**必读** `docs/agent-notes/extra-content.md`：注册永远全量、清单显式传递、五道归属闸口、单点真值表（`content/industry/defs.js` / `content/magic/defs.js`）四条纪律违反即回退。
- 改动某子系统前**必须先读** `docs/agent-notes/` 对应主题文件（索引表见 `AGENTS.md`「批次备忘索引」）：`world.md`（地形/结构/群系/loot/维度/传送门/流体/世界账本）、`rendering-animation.md`（渲染/光照/材质/网格/皮肤/动作/表情）、`gameplay.md`（生存/工具/合成/门床/TNT/移动蹲伏/怪物与战斗/滑翔）、`progression.md`（教程/成就/游记/航标/竞速/蓝图/遗迹/潮候）、`ui.md`（菜单/设置/输入门控/音频/i18n/书写方向/存档界面）、`multiplayer.md`（联机协议/管理面板/服务器防回退）、`infrastructure.md`（Docker/Pages/发布流水线）、`extra-content.md`（工业/魔法）；共 **8 篇**。已交付的审计/计划/设计稿在 `docs/archives/`（build-plans / extra-content-design / narrative-design 3 篇只读归档）；
- **新增断言**优先写入已存在的领域套件分节（`// ── <case> ──`，需要隔离包在 `isolated()`），不再为每个批次新建碎片文件；只有全新子系统或需独立进程隔离时才新建 `tests/<名>.mjs` 或 `server/tests/<主题>.mjs`，并登记到 `server/tests/run-all-tests.sh` 对应数组（Build 65–66 起）；
- 新批次的踩坑备忘**追加到对应主题文件**，并同步更新 `AGENTS.md` 索引表；**禁止**直接追加到 `AGENTS.md`（全局级陷阱除外）；
- **`AGENTS.md` 预算 65536 字节**：会话注入超限会被**静默截断**——因此备忘原文一律搬移到 `docs/agent-notes/` 控制体积，`AGENTS.md` 只保留每轮会话必需内容与索引表；
- **文档归档约定（2026-10-23 起）**：已交付的审计 / 计划 / 设计稿用 `git mv` 移入 **`docs/archives/`**（只读留档，不再续写）；活文档不进归档——`README.md`、`AGENTS.md`、`docs/TODO.md`、`docs/bug.md`、`docs/development.md`、`docs/worldview.md`、`docs/agent-notes/multiplayer.md`、`docs/agent-notes/` 与在办计划。归档后必须同步改完仓库内所有引用路径（含 `src/` 注释里的文档引用）。

## 平台差异与工具链注意

| 场景 | Windows（PowerShell） | Linux / macOS（bash） |
|---|---|---|
| 启停脚本 | `.\start.cmd <动作>` | `./start.sh <动作>` |
| 链式命令 | 用 `;` + `if ($?)`，**不要用 `&&`** | 标准 bash，可用 `&&` |
| 含空格的可执行文件路径 | call 操作符 `& "路径\工具.cmd"` | 引号包裹即可 |
| playwright-cli | 必须用带 `.cmd` 的完整路径（直接 `playwright-cli open` 会启动失败） | 直接 `playwright-cli <cmd>` |
| agent-browser 会话变量 | `$env:AGENT_BROWSER_SESSION` 跨进程不保留，每条命令内联设置 | 内联前缀 `AGENT_BROWSER_SESSION=...` |

另外，Windows 下 `eval` 传字符串字面量常被 PowerShell 吃掉引号/反引号——含 `name: "torch"` 之类的参数改用 `String.fromCharCode(...)` 拼接，或把脚本写到临时文件再 `eval --filename`；Linux/macOS 下 bash 引号规则正常，此陷阱不适用。

## 代码风格约定

- 纯 vanilla JS（.js），无 TypeScript、无 JSX；
- 注释用中文，代码标识符用英文（不用汉语拼音）；
- 文件头部保留简短中文说明注释（如 `// Game.js -- 游戏主类`），新文件保持此习惯；
- 不额外添加注释，除非明确要求。

## 相关页面

- [测试指南](Testing-Guide) —— 回归套件明细与 headless 验证口径
- [架构总览](Architecture-Overview) —— 代码结构与子系统
- [联机指南](Multiplayer-Guide) / [服务器搭建](Server-Hosting) —— 手动联机验证
- [已知陷阱](Known-Pitfalls) —— 高危 bug 与批次踩坑速查
- [更新日志](Changelog) —— 各批次与 Release 记录

> 素材来源：`AGENTS.md`（全文，含发布授权、文档归档约定、Build 50 Docker 部署与规划稿纪律、Build 65/66 交付速查）；README §快速开始/§开发命令/§Docker 部署；`.github/workflows/ci.yml`、`.github/workflows/release.yml`（B63 自动发布）、`.github/workflows/deploy-pages.yml`、`.github/workflows/docker.yml`、`.gitlab-ci.yml`（B64 tag 触发）、`scripts/release-notes.mjs`、`scripts/gitlab-release.mjs`；`Dockerfile`、`docker-compose.yml`；`docs/agent-notes/`（**8** 篇主题备忘与体积纪律）、`docs/archives/`（3 篇只读归档）；`README.md`（390 行）/`README_en-US.md`（349 行）/`CONTRIBUTING.md`（202 行）/`docs/development.md`（160 行）；GitHub Releases beta-build-33 ~ 66
