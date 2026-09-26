# 致谢

## 项目

**Tiderift**（中文名**裂潮**；原 Project-MC / Web-MC / CubeWorld）是开源的网页版 3D 体素沙盒游戏：基于 Vite 5 + Three.js 0.160 的纯前端体素游戏，支持单机存档与局域网联机（thin-host 架构）。

- 仓库：<https://github.com/illagerCPR/Tiderift>
- 版本历史见[版本历史](Changelog)

## 技术栈

| 组件 | 说明 |
|---|---|
| Vite 5 | 构建与开发服务器 |
| Three.js 0.160 | WebGL 渲染（体素网格 / 天空 / 粒子 / 后处理） |
| Node + ws | 局域网房间服务器（thin-host 权威账本） |
| Web Audio API | 程序化合成音效 / BGM / 怪物语音（零音频资产） |
| 程序化 SVG 纹理 | 211 种方块与 140 种物品的贴图按原版像素风代码重绘（零贴图资产）；方块物品栏图标由 `BlockIcon.js` 等轴三面合成 |
| Web Worker | 地形生成与网格构建多线程化 |

## 素材声明

- 全部方块/物品贴图、音效、音乐均为**程序化生成或原版风格像素重绘**，不含任何第三方版权资产；本项目与 Mojang / Microsoft 无关联，"原版风格"仅指视觉致敬。
- 项目 Logo 与主菜单全景图位于仓库 `res/` 目录（全景图为自研工具预烘焙生成）。

## Wiki

- 本 Wiki 由编撰计划驱动分批次建设：规划、批次安排与素材映射见[编撰计划](_Plan)。
- 所有页面均标注素材来源（项目 README、设计文档、批次笔记与源码），如发现与最新代码不符，欢迎提 Issue 或 PR。
- 本地预览：`./preview.sh` 后访问 <http://127.0.0.1:4567>（gollum）。

> 素材来源：project-mc/README.md（开头与技术栈）、res/ 目录、Tiderift.wiki/_Plan.md
