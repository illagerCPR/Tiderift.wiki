# 致谢

## 项目

**Tiderift**（中文名**裂潮**；原 Project-MC / Web-MC / CubeWorld）是开源的网页版 3D 体素沙盒游戏：基于 Vite 5 + Three.js 0.160 的纯前端体素游戏，支持单机存档与局域网联机（thin-host 架构）。

- 仓库：<https://github.com/illagerCPR/Tiderift>
- 在线试玩（GitHub Pages 单机版）：<https://www.illageraris.dpdns.org/Tiderift/>
- 版本历史见[版本历史](Changelog)
- 开源协议见[开源协议与素材声明](License)（**AGPL-3.0**）

## 技术栈

| 组件 | 说明 |
|---|---|
| Vite 5 | 构建与开发服务器 |
| Three.js 0.160 | WebGL 渲染（体素网格 / 天空 / 粒子 / 后处理） |
| Node + ws | 局域网房间服务器（thin-host 权威账本） |
| Web Audio API | 程序化合成音效 / BGM / 怪物语音（零音频资产） |
| 程序化 SVG 纹理 | **239** 种非空气方块与 150 种物品的贴图按原版像素风代码重绘（零贴图资产，纹理键 237）；方块物品栏图标由 `BlockIcon.js` 等轴三面合成 |
| Web Worker | 地形生成与网格构建多线程化 |

## 素材声明

- 全部方块/物品贴图、音效、音乐均为**程序化生成或原版风格像素重绘**，不含任何第三方版权资产；本项目与 Mojang / Microsoft 无关联，"原版风格"仅指视觉致敬。
- **默认皮肤、Logo 与主菜单全景图均为本项目原创**（Build 40 起默认皮肤整体重绘，仓库不再包含任何 Mojang 皮肤素材）；Logo 与全景图位于仓库 `res/` 目录（全景图为自研工具预烘焙生成）。
- 玩家皮肤可由用户上传或按用户名从第三方镜像拉取，那部分内容版权归原作者，本项目只做渲染、不内置不再分发。
- 第三方组件的许可证与版权声明见仓库根目录 `THIRD-PARTY-NOTICES.md`（three.js / ws / Vite，均为 MIT）。

## 托管与流水线

| 服务 | 用途 |
|---|---|
| GitHub | 源码、Issue、Release、CI（`ci.yml`：语法检查 + 构建 + 全套件回归） |
| GitHub Actions | 回归套件自动跑批；**Release 发布时**触发 Pages 部署（`deploy-pages.yml`） |
| GitHub Pages | 在线单机版（自定义域名），详见[在线试玩与部署](Web-Deploy) |

## Wiki

- 本 Wiki 由编撰计划驱动分批次建设：规划、批次安排与素材映射见[编撰计划](_Plan)。
- 所有页面均标注素材来源（项目 README、设计文档、批次笔记与源码），如发现与最新代码不符，欢迎提 Issue 或 PR。
- 本地预览：`./preview.sh` 后访问 <http://127.0.0.1:4567>（gollum）。

> 素材来源：project-mc/README.md（开头与技术栈、§在线试玩、§许可证）、LICENSE、THIRD-PARTY-NOTICES.md、.github/workflows/ci.yml 与 deploy-pages.yml、res/ 目录、Tiderift.wiki/_Plan.md
