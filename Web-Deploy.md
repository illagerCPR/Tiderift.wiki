# 在线试玩与站点部署

Tiderift 有一个**免安装的网页版**：GitHub Pages 托管构建产物，打开即玩单机部分。

> 在线地址：<https://www.illageraris.dpdns.org/Tiderift/>

## 一、在线版能做什么

| 能做 | 不能做 |
|---|---|
| 单机游玩（创造 / 生存 / 旁观）、本地多槽位存档、导出导入存档 | 起联机房间（Pages 是纯静态托管，没有 Node 服务器） |
| 全部世界生成、维度、结构、玩法、红石、自动化 | 管理面板、玩家档案、服务器落盘 |
| 11 种界面语言、皮肤系统（按用户名拉取或上传） | 本地 `:3001` 皮肤代理（混合内容会被浏览器拦截） |

想联机可按[局域网联机](Multiplayer-Guide)自行部署服务器，或直接用 **[Docker 一体化部署](Docker-Deployment)**：后者既提供客户端又提供联机后端，与这个只托管静态文件的 Pages 站点不是同一个线上实例。

## 二、部署怎么触发

部署已从 CI 中**拆出来**，由独立工作流负责：

| 工作流 | 触发条件 | 做什么 |
|---|---|---|
| `.github/workflows/ci.yml` | push `master` / Pull Request / 手动 | 全量 `node --check`（`src` + `server` + `tests`）→ `npm run build` → `./server/run-all-tests.sh` 全套件 |
| `.github/workflows/release.yml`（B63 新增） | **push `beta-build-*` tag** / 手动 | 构建 → 打包 `dist`（tar.gz + zip + `SHA256SUMS`）→ 按提交生成说明 → 创建/更新 GitHub Release |
| `.github/workflows/deploy-pages.yml` | **push `beta-build-*` tag** / 手动 | 构建 → 上传 `dist` 作为 Pages 产物 → 部署 |

关键含义：**push `master` 只跑 CI，不再部署线上站点**。没打 tag 的批次不会更新线上版本——线上永远是"某个已发布 tag 的构建"。

**为什么三条发布流水线都以 tag push 为触发点（B63 起）**：Release 由 `release.yml` 用仓库的 `GITHUB_TOKEN` 创建，而 GitHub 规定"用 `GITHUB_TOKEN` 触发的事件不会再生 workflow run"（防递归）——`release: published` 的兄弟工作流永远收不到这个 Release。同时旧写法里 `push: tags` 与 `release: published` 的 `github.ref` 相同，会撞进同一个 concurrency group 互相取消（发布后仓库首页出现红叉的根因）。改成 tag push 后，一次 tag 同时触发三条互不依赖的流水线，既不漏部署也不会互相取消。

部署步骤（`deploy-pages.yml`）：`actions/checkout` → `setup-node`（版本取自 `.nvmrc`，当前 **26**）→ `npm ci` → `npm run build` → `configure-pages` → `upload-pages-artifact`（`dist`）→ `deploy-pages`。工作流权限为 `contents: read` / `pages: write` / `id-token: write`，并绑定 `github-pages` 环境（其 URL 由 `deploy-pages` 输出）。

`vite.config.js` 的 `base: './'` 用相对路径，所以产物可以直接挂在任何子路径（当前是 `/Tiderift/`）而不需要改配置。

## 三、环境策略与 tag 命名

`github-pages` 环境的部署分支策略配置为：**分支 `master` + tag `*`**。

- 版本 tag（`beta-build-49` 这类）天然匹配 `*`，所以改版本号命名规则（比如 Alpha → Beta）**不需要动环境配置**。
- 但 `*` **不跨 `/`**：将来若改用 `release/1.0` 这类带斜杠的 tag，需要把策略补成 `*/*`，否则部署会被环境规则拒绝。

## 四、手动补发与回滚

`deploy-pages.yml` 支持 `workflow_dispatch`，可指定任意 ref（tag 或 `master`）：

```bash
# 重新部署某个历史版本（回滚）
gh workflow run deploy-pages.yml --repo illagerCPR/Tiderift --ref beta-build-47

# 用 master 最新代码补发一次
gh workflow run deploy-pages.yml --repo illagerCPR/Tiderift --ref master
```

因为产物取自 ref 指向的提交，**回滚就是重跑一次工作流**，不需要 revert 代码。

## 五、静态托管带来的两处行为差异

1. **按用户名取皮肤以同源请求开头、随后改走第三方镜像**：Build 50 起客户端候选链先把 `location.origin` 作为同源代理候选，静态 Pages 上没有这个 API，该请求失败后继续尝试联机代理、本机 3001（仅本地或 http 页面）和第三方镜像 minotar → mc-heads；镜像不给 slim 判定时按 classic 臂宽渲染。不要把 Pages 的 `/api/skin/` 写成可用能力——这只是统一的候选尝试。
2. **跨域图片必须匿名载入**：拉镜像皮肤时用 `crossOrigin='anonymous'`，否则画布被污染、读像素抛 `SecurityError`——这正是线上"按用户名取皮肤必定失败"的老 bug。

## 六、发布纪律（与 CI 的关系）

1. 功能批次 push `master` → 等 CI 绿（全量语法检查 + 构建 + 全套件）。
2. 核对 `src/version.js` 的 `BUILD` 是否等于目标 Build 号（`release.yml` 与 GitLab 侧都会先核对，不一致直接失败）。
3. `git tag -s beta-build-<X>` 并 push → **一次 tag push 同时触发** Release（含自动生成的说明与构建产物）、Pages 部署、Docker 镜像构建；三者的成功状态要分别核对。
4. Release 说明由 `scripts/release-notes.mjs` 按 Conventional Commits 生成，不再手写；手写会漏条目、也会让中英文 README 与 Release 页各说各的。
5. 需要补发/回滚时用 `workflow_dispatch`（在「Use workflow from」里选已有 tag）。Docker 的镜像标签与数据卷回滚见[Docker 一体化部署](Docker-Deployment)。

完整的提交、签名与版本纪律见[开发工作流](Dev-Workflow)。

## 七、GitLab 镜像流水线（Build 57 起；B64 改为 tag 触发 + 自动 Release）

除 GitHub 侧外，仓库还带一条 **GitLab 镜像流水线**（`.gitlab-ci.yml`），在自托管 GitLab 上同时产出 **Release** 与 **Pages 站点**：

| 项 | 规则 |
|---|---|
| 触发 | `workflow` 规则只在 `$CI_COMMIT_TAG` 匹配 `beta-build-<数字>` 时放行，**分支提交零作业**——日常 CI 与产物打包在主仓库侧完成，镜像站也不会被无关提交覆盖 |
| `release` 作业 | 先核对 `src/version.js` 的 `BUILD` 与 tag 号一致（不一致整条流水线失败、站点不发）→ `release-notes.mjs --platform gitlab` 生成说明 → `gitlab-release.mjs` 用 `CI_JOB_TOKEN` 调 REST API 创建/更新 Release（**不附构建产物**） |
| 为什么不用 `release:` 关键字 | 它要从外网取 `release-cli` 二进制，且只用 `CI_SERVER_URL` 访问 API（作业容器里那个地址未必可达）；脚本改从作业里真实的 git remote 推导 API 根地址，取不到再退回 `CI_API_V4_URL` |
| `pages` 作业 | 作业名必须是 `pages` 并声明 `pages: true`——只产出 artifacts 而不声明，GitLab 不会把它发布成站点；步骤 `npm ci` → `npm run build` → `dist` 改名 `public` |
| 子路径 | 靠 `vite.config.js` 的 `base: './'`：产物里脚本/样式/贴图都是相对路径，项目站挂在 `/<namespace>/<project>/` 子路径下仍能加载。**不要把 `base` 改回 `'/'`** |
| 顺序 | `release` 在前、`pages` 在后：版本常量与 tag 不一致时整条失败，站点不会被发出去 |
| 环境细节 | 流水线里**不写**站点域名、端口、runner、内网拓扑；仓库任何文本都不写运行环境细节（回归套件设禁词绊线） |

依赖用 `npm ci` 加仓库内 `package-lock.json`（锁文件未更新时 CI 会失败，这是有意的可复现约束）。改了 `.gitlab-ci.yml` 之后先跑 `node tests/build64-gitlab-release.mjs` 与 `node tests/build57-polish.mjs`，再跑全量。

> 素材来源：README.md §在线试玩/§Docker 部署、.github/workflows/ci.yml、.github/workflows/release.yml（B63 tag 发布与自动说明）、.github/workflows/deploy-pages.yml、.github/workflows/docker.yml、.gitlab-ci.yml（B57 pages、B64 tag 触发与 release 作业）、scripts/release-notes.mjs、scripts/gitlab-release.mjs、vite.config.js（`base: './'`）、AGENTS.md（「GitHub Pages 部署（2026-11-02 起）」与「Docker 部署（B50 起）」条目）、docs/agent-notes/ui-misc.md（B41 M3 皮肤来源链）、docs/agent-notes/rendering-lighting.md（B41 皮肤 UV）、docs/agent-notes/docker.md（B50 同源部署）、docs/agent-notes/gitlab-pages.md（B57 Pages 作业形状、B64 tag 触发与自动 Release、禁词纪律）、src/entity/PlayerSkin.js（B50 同源候选）、src/ui/SkinScreen.js（传 `origin`）、tests/build57-polish.mjs、tests/build64-gitlab-release.mjs（作业形状、tag 门控与禁词断言）、commit `d27c2df` / `24a956e` / `5d3efbd` / `8d1a990` / `b8b212a`
