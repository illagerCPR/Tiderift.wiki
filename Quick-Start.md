# 快速开始

Tiderift 是网页版 3D 沙盒游戏（Web 版我的世界），基于 Vite 5 + Three.js 的纯前端体素游戏。只需安装依赖、启动开发服务器，浏览器打开即可游玩；想和朋友联机，再多跑一个房间服务器即可。

> 不想装环境？**在线试玩**：<https://www.illageraris.dpdns.org/Tiderift/>（GitHub Pages 单机版，联机仍需自建服务器）。详见[在线试玩与部署](Web-Deploy)。

## 不装 Node：Docker 开服（Build 50）

已有 Docker 的机器可以直接启动官方镜像。它会同时提供单机页面与联机房间服务器，玩家打开同一个 3001 端口即可，不需要再分别启动 Vite：

```bash
docker run -d --name tiderift \
  -p 3001:3001 \
  -v tiderift-data:/data \
  --restart unless-stopped \
  ghcr.io/illagercpr/tiderift-server:latest
```

- 游戏：`http://<主机IP>:3001/`；管理面板：`http://<主机IP>:3001/admin`。
- 未保存过 LAN 主机时，服务器地址自动推导为当前页面所在主机；已有保存值仍需在「LAN 默认服务器设置」中调整。
- `/data` 卷保存世界、玩家档案与服务器配置，删除容器不会自动清掉这份数据；不要对重要数据使用 `docker compose down -v`。
- 当前客户端 WebSocket 端口固定 3001、且硬编码 `ws://`，HTTPS / `wss://` 仍需另行改造，详细限制与解决方案见 **[Docker 一体化部署](Docker-Deployment)**。

下面是**源码开发/自行构建**的路线，不是 Docker 用户的必经步骤。

## 60 秒开玩（单机）

1. 安装 Node.js 18+ 与 npm（推荐 Node 26，与 CI 一致）。
2. 在项目根目录执行 `npm install` 安装依赖。
3. 启动开发服务器：Linux/macOS 运行 `./start.sh start`，Windows（PowerShell）运行 `.\start.cmd start`。
4. 浏览器打开 `http://127.0.0.1:5173`，即可开始单机游戏。
5. 想玩 Build 51–56 的**额外内容**？在「创建新世界」前先点「额外内容: … 选择…」，分别勾选**工业**与**魔法**（默认全关）——**创建后不可更改**，旧存档永远保持原始体验。见[工业：潮工](Industry)、[魔法：四潮回响](Magic)。
6. 进世界后按 **`H`** 打开**手册**：教程章节会跟着你的进度一章章解锁，成就也在同一本手册里查。见[游戏内手册](Guide)。

## 环境要求

| 项目 | 要求 |
|---|---|
| Node.js | 18 及以上（开发与 CI 以 **Node 26** 验证，见 `.nvmrc`） |
| npm | 随 Node.js 一并安装 |

## 安装依赖

在项目根目录执行：

```bash
npm install                     # 前端依赖（three / vite）
npm install --prefix server ws  # 联机服务器依赖（只玩单机可暂不安装）
```

## 启动开发服务器

启停脚本支持以下子命令（Linux/macOS 为 `./start.sh`，Windows 为 `.\start.cmd`）：

| 子命令 | 作用 |
|---|---|
| `start` | 启动 Vite dev server（默认动作，可省略参数） |
| `stop` | 停止开发服务器 |
| `restart` | 重启开发服务器 |
| `status` | 查看运行状态 |

```bash
# Linux / macOS
./start.sh start

# Windows (PowerShell)
.\start.cmd start
```

启动成功后，浏览器打开 `http://127.0.0.1:5173` 即可开始单机游戏。

> 提示：脚本以后台方式启动服务器。Linux/macOS 下日志写入 `dev-out.log` / `dev-err.log`，`./start.sh stop` 可随时停止，`./start.sh status` 用于确认是否在运行。

## 生产构建

```bash
npm run build     # 产物输出到 dist/
npm run preview   # 预览构建产物
```

## 启动联机服务器（可选）

想和局域网内的朋友同玩，先在开房机上启动房间服务器：

```bash
# Linux / macOS
./start.sh server         # 启动联机服务器 → ws://0.0.0.0:3001/ws
./start.sh server-stop    # 停止

# Windows (PowerShell)
.\start.cmd server        # 启动联机服务器 → ws://0.0.0.0:3001/ws
.\start.cmd server-stop   # 停止
```

- Linux/macOS 下 `./start.sh server` 会在 `server/` 缺少依赖时自动执行 `npm install` 补装。
- Windows 首次监听可能弹出防火墙授权，需**放行 TCP 3001**。

服务器启动后地址为 `ws://<开房机IP>:3001/ws`，开房与加入步骤见[联机指南](Multiplayer-Guide)。

## 下一步

- [Docker 一体化部署](Docker-Deployment) —— 官方镜像、compose、数据卷与生产排障
- [操作与键位](Controls) —— 移动、挖掘放置、背包、聊天等全部按键
- [游戏内手册](Guide) —— 教程章节与成就（`H` 键）
- [游戏模式](Game-Modes) —— 创造 / 生存 / 旁观三种模式的区别
- [联机指南](Multiplayer-Guide) —— 局域网开房、加入房间与服务器管理

> 素材来源：project-mc/README.md §快速开始/§局域网联机/§Docker 部署、project-mc/start.sh、project-mc/start.cmd、Dockerfile、docker-compose.yml、docs/agent-notes/infrastructure.md、docs/agent-notes/progression.md（B58 手册入口）；GitHub Release beta-build-50 / 58
