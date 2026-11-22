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
| `.github/workflows/deploy-pages.yml` | **Release 发布（`release: published`）** / 手动 | 构建 → 上传 `dist` 作为 Pages 产物 → 部署 |

关键含义：**push `master` 只跑 CI，不再部署线上站点**。没发 Release 的批次不会更新线上版本——线上永远是"某个已发布 tag 的构建"。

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
2. 核对 `src/version.js` 的 `BUILD` 是否等于目标 Build 号。
3. `git tag -s` 签名 tag 并 push → `gh release create` → **发布瞬间触发 Pages 部署**（同一发布事件也会触发独立的 Docker Image 工作流；两者的成功状态要分别核对）。
4. 需要补发/回滚时用 `workflow_dispatch`。Docker 的镜像标签与数据卷回滚见[Docker 一体化部署](Docker-Deployment)。

完整的提交、签名与版本纪律见[开发工作流](Dev-Workflow)。

> 素材来源：README.md §在线试玩/§Docker 部署、.github/workflows/ci.yml、.github/workflows/deploy-pages.yml、.github/workflows/docker.yml、vite.config.js（`base: './'`）、AGENTS.md（「GitHub Pages 部署（2026-11-02 起）」与「Docker 部署（B50 起）」条目）、docs/agent-notes/ui-misc.md（B41 M3 皮肤来源链）、docs/agent-notes/rendering-lighting.md（B41 皮肤 UV）、docs/agent-notes/docker.md（B50 同源部署）、src/entity/PlayerSkin.js（B50 同源候选）、src/ui/SkinScreen.js（传 `origin`）、commit `d27c2df` / `24a956e` / `5d3efbd` / `8d1a990`
