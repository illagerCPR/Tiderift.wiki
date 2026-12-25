# Docker 一体化部署

Beta Build 50 起提供官方 **GHCR 镜像**：一个容器同时托管游戏客户端、联机服务器与管理面板，默认只需对外暴露 **TCP 3001**。玩家不需要安装 Node 或自行构建前端。

> 镜像：`ghcr.io/illagercpr/tiderift-server`（GHCR 仓库名全小写）。GitHub Container Registry 上的包为 `illagerCPR/Tiderift` 的 `tiderift-server`。

## 最快的启动方式

```bash
docker run -d --name tiderift \
  -p 3001:3001 \
  -v tiderift-data:/data \
  --restart unless-stopped \
  ghcr.io/illagercpr/tiderift-server:latest
```

| 地址 | 用途 |
|---|---|
| `http://<主机IP>:3001/` | 游戏客户端 |
| `http://<主机IP>:3001/admin` | 服务器管理面板 |
| `ws://<主机IP>:3001/ws` | 联机 WebSocket，由客户端自动推导 |

在本机启动时，将 `<主机IP>` 换成 `127.0.0.1`；给局域网玩家使用时换成主机实际局域网地址，并放行 **TCP 3001**。进入主菜单 →「局域网联机」，填写昵称和房间名即可创建或加入房间。

未保存过 LAN 默认服务器时，http(s) 页面会以 `location.hostname` 作为服务器主机名，因此容器部署时无需再手填 IP；此前持久化在 `project-mc-lan-host` 的旧值仍优先，必要时先在主界面「LAN 默认服务器设置」改为部署主机。

## 镜像与平台

| 标签 | 更新时机 / 用途 |
|---|---|
| `:latest` | 推送 `beta-build-*` tag 时更新，指向当前正式版本 |
| `:beta-build-50` | 固定到 Build 50，适合需要明确版本的生产部署 |
| `:master` | push master 时构建，属于开发测试通道 |
| `:sha-<短哈希>` | 固定具体提交 |

- 支持 **`linux/amd64` 与 `linux/arm64`**，Docker 会按主机平台选择架构。
- 正式发布可显式固定版本：`ghcr.io/illagercpr/tiderift-server:beta-build-50`。
- Build 50 发布说明记录镜像约 **260 MB**；它来自 `node:26-alpine` 基础镜像，不能当作以后每一版的固定大小。
- 首次发布 GHCR 包后，维护者需在包设置确认可见性为 **Public**；若匿名拉取提示 401，先检查可见性，而不是反复执行登录。

## 数据放在哪里

示例把 Docker 命名卷 `tiderift-data` 挂到 `/data`。世界、玩家档案和服务器配置都位于这个卷中：

```text
/data/
├── world/
│   ├── <房间名>.json
│   ├── players/<房间名>.players.json
│   ├── backups/
│   └── corrupt/
└── config.json
```

| 操作 | 数据结果 |
|---|---|
| `docker restart tiderift` | 数据保留，重启后按同名房间恢复 |
| `docker stop` / `docker start` | 数据保留 |
| `docker rm tiderift` 后重建容器并挂同一卷 | 数据保留 |
| `docker compose down` | 默认保留命名卷 |
| `docker compose down -v` 或手动删除卷 | **会删除数据，操作前先备份** |

- 重要世界仍应通过管理面板下载备份；数据卷只是持久化，不等于异地备份。
- 备份、坏档归档和玩家档案的机制与目录内结构不变，详见[存档格式](Save-Formats)与[服主运维](Server-Hosting)。
- 镜像以非 root 的 `node` 用户（UID 1000）运行。若改用宿主机目录绑定挂载，必须保证该用户对目录有读写权限；命名卷由 Dockerfile 预先设置属主。
- **不要分别单独挂载尚不存在的 `config.json` 文件**：Docker 可能将它创建为目录，服务器写入时得到 `EISDIR`。统一挂 `/data` 目录正是为了避开这个问题。

## 使用 Docker Compose

仓库根目录已提供 `docker-compose.yml`，默认使用 `latest` 镜像、持久卷、自动重启、健康检查和日志轮转：

```bash
docker compose up -d
docker compose ps
docker compose logs -f
docker compose down       # 默认保留数据卷
```

需要固定生产版本时，把 compose 文件的 `image:` 改为 `ghcr.io/illagercpr/tiderift-server:beta-build-50` 或目标版本，再重新创建服务。自行构建则将 `image:` 换为本地镜像名，并启用示例中已注释的 `build: .`。

本地构建也可直接执行：

```bash
docker build -t tiderift:local .
docker run -d --name tiderift \
  -p 3001:3001 -v tiderift-data:/data \
  tiderift:local
```

## 环境变量

| 变量 | 镜像内默认值 | 作用 |
|---|---|---|
| `PORT` | `3001` | Node 服务监听端口 |
| `HOST` | `0.0.0.0` | 监听地址 |
| `TIDERIFT_DATA_DIR` | `/data` | 数据根目录；世界写入其子目录 `world/`，配置直接写 `config.json` |
| `TIDERIFT_STATIC_DIR` | `/app/dist` | 客户端构建产物目录 |
| `NODE_ENV` | `production` | Node 运行环境 |

这些默认值由 Dockerfile 设置；**非容器的源码启动仍沿用原路径与默认端口**。服务器默认读 `server/world/` 与 `server/config.json`，不会仅仅因为源码新增了 Docker 支持就改变本地开发或测试的数据位置。只有显式设置 `TIDERIFT_DATA_DIR` 才切换目录。

> 端口注意：自动推导只解决主机名，客户端 `lanWsUrl()` 的端口仍固定追加 **3001**。不能仅改 `-p 3002:3001` 或改 `PORT=3002` 后就期待客户端自动跟随；当前最简单的可玩方式是按示例把主机 3001 映射到容器 3001。

## 同源部署带来了什么

| 路径 | 返回 / 行为 |
|---|---|
| `GET /` | `dist/index.html`；容器内已有构建产物，所以进入游戏 |
| `GET /admin` | 自包含管理面板，始终可用；不要只记 `/`，那是本地开发无 `dist` 时的回退 |
| `GET /assets/*` | 带内容哈希的 Vite 资源，缓存一年并标记 `immutable` |
| `GET /api/*` | 原有管理 API，静态兜底排在它们之后，不会抢接口 |
| `WS /ws` | 联机协议，`PROTOCOL_VERSION` 仍为 2，不新增消息常量 |

皮肤候选链相应新增**同源代理优先项**：`${location.origin}/api/skin/<用户名>` → 联机连接对应代理 → 本机 3001（仅本地/http）→ minotar → mc-heads。这样在同源部署下可按用户名获取皮肤及 slim 标记，无需从 https 页面请求一个会被混合内容策略拒绝的 http 第三方地址。

如果另把 `dist` 单独部署到 CDN，就不能享受这套同源推导：仍需手填服务器主机；这不是容器丢失配置。GitHub Pages 的单机版行为仍见[在线试玩与站点部署](Web-Deploy)。

## 验证与排障

基础检查：

```bash
docker ps --filter name=tiderift
docker logs --tail 100 tiderift
curl -f http://127.0.0.1:3001/
curl -f http://127.0.0.1:3001/admin
curl -f http://127.0.0.1:3001/api/status
```

- 客户端页应出现 `<title>Tiderift</title>`，`/admin` 应出现「服务器管理面板」，`/api/status` 应包含 `bootTime`。
- 内置 `HEALTHCHECK` 每 30 秒请求 `/admin`。这里没有使用 `/api/status`，因为配置管理账号后该接口可能要求鉴权并返回 401，不能把它当作进程未就绪。
- 启动后立即写不进 `/data`，先查卷或绑定目录的读写权限与属主；缺少运行文件则使用官方完整镜像/重新构建，不要在运行阶段以 root 随意 `chmod` 来掩盖构建错误。
- 目录穿越请求（如 `/../package.json`）必须返回 404。服务端把路径 `path.resolve` 到静态目录再做带分隔符的前缀比较，不能简化为可能越界的 `path.join`。
- 本地没有构建 `dist` 时，`HAS_STATIC` 在进程启动时求值为 false，`GET /` 回退管理面板。这是开发基线；若容器里 `/` 不是游戏，查 `dist/index.html` 是否存在，而非重启等待它自行出现。

## 镜像怎么发布

`.github/workflows/docker.yml` 独立于普通 CI 和 Pages：

| 触发 | 行为 |
|---|---|
| push `master` | 构建双架构并推 `:master` / `:sha-<短哈希>` |
| push `beta-build-*` tag | 构建并推对应版本 tag 与 `:latest`（**正式版唯一出口**） |
| Pull Request | 只验证构建，不登录、不推送 GHCR |
| 手动 `workflow_dispatch` | 用于补跑构建（选 tag 即出正式版镜像） |

**不要再挂 `release: published`**：B63 起 Release 由 `release.yml` 用 `GITHUB_TOKEN` 创建，而 `GITHUB_TOKEN` 触发的事件不会再生 workflow run（防递归），`release: published` 收不到自动创建的 Release；旧版两者并存时 `github.ref` 相同还会撞进同一个 concurrency group 互相取消（发布后首页红叉的根因）。

Build 50 对应 tag 提交还升级了 `docker/setup-qemu-action` 至 v4，以消除旧版 Node 20 的弃用警告。发布后的工作流运行状态必须另外检查，不能只看普通 CI。

简化的发布顺序是：master CI 与 Docker 工作流通过 → 推送版本 tag（一次触发 Release / Pages / Docker 三条）→ 分别确认三条工作流完成 → 检查镜像可拉取。回滚应用时拉取/固定旧版本 tag，并保留同一数据卷；若新版本改变了数据形状，回滚代码前仍须先审查兼容性和备份。

Dockerfile 采用 **builder / deps / runtime 三阶段**：前两阶段固定 `$BUILDPLATFORM` 完成依赖安装和前端构建，runtime 阶段不做任何 `RUN`，只用 `COPY --chown=node:node` 交付产物。它避免跨架构构建时被目标平台 `RUN` 要求 QEMU 执行，也避免非 root 用户遇到 root 属主文件。前端要拷 `server/protocol.js`，服务器 runtime 也要完整拷 `src/`——后者直接 import 了客户端共享纯逻辑，不能只拷几个看似相关的文件。

## 当前限制

| 限制 | 影响 |
|---|---|
| **不内置 TLS，尚未实现 `wss://` 推导** | `lanWsUrl()` 当前硬编码 `ws://`；在 HTTPS 反向代理后不能只改证书就宣称联机可用，需另行改造 WebSocket URL 与部署配置 |
| 自动地址不含自定义端口 | 当前推荐保留 3001 端口映射，见上文 |
| 镜像的服务器文件清单是回归守着的 | runtime 必须完整拷贝 `server/` 与它 import 的 `src/` 纯逻辑闭包（B51 起新增 `server/industry.js` / `server/magic.js`）——漏拷会在容器里报 `ERR_MODULE_NOT_FOUND`，`tests/net-tooling.mjs`（18 断言）专门守这条 |
| 镜像不包含测试、文档或运行时数据 | `docker run ... npm test` 不是镜像内支持的验证方式；用 CI 或源码仓做全量回归。Build 65 起开发用 `server/client-sim.mjs` 也移出运行镜像（`tests/net-tooling.mjs` 的 `docker-image-files` 守卫），`server/` 的 `ws` 升到 8.23.3 |
| 一体化不等于强权威游戏服务器 | 仍是 thin-host：各端同种子本地模拟，服务器负责账本、房间、时间与部分定点权威模拟；没有增加反作弊能力 |
| 管理面板默认无鉴权 | 暴露到非信任网络前必须配置管理账号/口令，限制来源，并先解决 TLS 与 WebSocket 部署问题 |

## 相关页面

- [快速开始](Quick-Start) · [局域网联机](Multiplayer-Guide) · [服主运维](Server-Hosting)
- [在线试玩与站点部署](Web-Deploy)：Pages 与 Docker 是两种不同部署形态
- [存档格式](Save-Formats) · [服务器内部](Server-Internals) · [开发工作流](Dev-Workflow)

> 素材来源：`Dockerfile`、`docker-compose.yml`、`.dockerignore`、`.github/workflows/docker.yml`、`docs/agent-notes/infrastructure.md`、`AGENTS.md` §Docker 部署（B50 起）、README §Docker 部署；`server/index.mjs`、`server/store.js`、`server/config.js`、`src/net/lanStatus.js`、`src/entity/PlayerSkin.js`、`src/ui/SkinScreen.js`；GitHub Release `beta-build-50` / `beta-build-65`（client-sim 移出镜像、ws 8.23.3）及 Docker Image 工作流记录；`.github/workflows/release.yml`（B63 tag 发布）与 `docs/agent-notes/infrastructure.md`（B63 触发面修正）；`tests/net-tooling.mjs` 的 `docker-image-files` 分节。
