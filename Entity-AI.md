# 实体与怪物 AI

> 本文面向贡献开发者，梳理 `src/entity/` 的文件组织、box-parts 建模约束、AI 行为分层与联机事件同步取舍。玩家向的生物清单与掉落表见 [Mobs](Mobs)；联机同步的设计边界与已知限制见 [Multiplayer-Limitations](Multiplayer-Limitations)、[Network-Protocol](Network-Protocol)。

## 实体文件组织

`src/entity/` 共 10 个文件：

| 文件 | 职责 |
|---|---|
| `Entity.js` | 实体基类：`position` / `velocity` / `yaw` / `health` / `dead` 等公共字段（玩家与怪物共用） |
| `EntityPhysics.js` | 通用实体物理：重力 + AABB 碰撞（`collide()`）、`moveAxis` 分轴移动 |
| `Mob.js` | 单只怪物：类型字段展开、AI 状态机（chase/wander/attack/jump/burn/explode/lineOfSight）、朝向、Boss AI 分发；水平方向自 B57 起由 `_steerDirection` + `mobNavigation` 接管 |
| `MobTextures.js` | `MobTypes` 类型注册表、各物种 box-parts 部件常量（`HUMANOID_PARTS` 等）、96×64 皮肤 atlas 生成 |
| `MobManager.js` | 生成（`trySpawn`/`_spawnAt`）、每帧更新、渲染资源、受击/死亡结算、掉落物、联机事件收发 |
| `RemotePlayer.js` | 远端玩家实体：方块人关节模型 + 时间戳插值 + 昵称/手持物/头顶快捷栏 |
| `DragonAI.js` | 末影龙 Boss 状态机（circle/dive/perch，纯函数） |
| `WitherAI.js` | 凋灵 Boss 状态机（rise/hover/狂暴，纯函数） |
| `StormColossusAI.js` | 守誓巨像 Boss 状态机（rise/guard/storm/rupture 三阶段，纯函数） |
| `PlayerSkin.js` | 玩家皮肤：partRects 区域表（classic/slim）、双层贴图应用、legacy 64×32 归一 |
| `LocalPlayerModel.js` | 本地玩家方块人模型（第三人称；与 RemotePlayer 共源 PARTS 布局） |

要点：

- 类型表 `MobTypes[typeName]` 字段：`health` / `damage` / `speed` / `width` / `height` / `attackRange` / `detectionRange` / `passive` / `neutral` / `flying` / `boss` / `xp` / `drops` 等。`Mob` 实例上的攻击伤害属性名是 **`attackDamage`**（早期叫 `damage`，曾与同名方法冲突，勿回退命名）。
- Boss AI 是纯函数（`updateDragonAI` / `updateWitherAI`），只改写 `mob.velocity` / `yaw` / 自有状态字段，不持有渲染对象；由 `Mob.update` 按 `type.boss` 分发——凋零分支插在 dragon 分支之后，且**要传 `mobManager`**（dragon 分支不传），齐射靠 `mobManager.onWitherShoot` 回调注入，AI 不直接碰渲染层。
- 怪物攻击分流用 `target.isMob` **鸭子标记**而非 `instanceof`——Vite HMR 下同一类会存在双模块实例，instanceof 会失效。
- 释放纪律：`MobManager.dispose()` 释放 type 级共享资源（`mobGeometries` 全 dispose、`mobMaterials.map` 全 dispose、`mobTextures` 清空），`Game._disposeWorld()` 末尾必须调用它，否则切换存档时旧 geometry/texture 会泄漏到 GPU。

## 怪物建模与贴图（box-parts 立体建模）

- **建模**：每只怪是一个 `BufferGeometry`，由若干 cuboid 部件合并而成（head/body/双臂/双腿等），约 6 部位 × 6 面 × 2 三角形 ≈ 72 三角形/怪。部件盒格式 `[minX, minY, minZ, maxX, maxY, maxZ]`，**局部坐标系原点在脚底 y=0，+Z 是脸/头的方向**。蜘蛛为 8 腿（4 对）+ 头胸 + 腹部（约 240 顶点）；凋灵 Boss 7 部件 ≈168 顶点。
- **部件常量**（`MobTextures.js`）：`HUMANOID_PARTS`（僵尸，**手臂沿 +Z 前伸**）、`SKELETON_PARTS`（细肢宽 0.14、全骨白）、`CREEPER_PARTS`、`SPIDER_PARTS`（头胸在前 z∈[0.26,0.60]）、`WITHER_BOSS_PARTS`（注意：`WITHER_PARTS` 已被凋零骷髅占用，勿复用旧名）。
- **法线是立体感关键**：`MobManager.buildMaterials()` 合并 geometry 后必须 `geo.computeVertexNormals()`，且每面两三角形绕序统一为 `(0,1,2)(1,3,2)`——沿用 `(0,1,2)(0,2,3)` 会让两三角形一朝外一朝内、法线平均成 ~0，`MeshLambertMaterial` 方向光失效 → 全表面同色（"同色纸片"根因）。方块没这个问题是因为 `ChunkMesh.js` 手动写死了每面法线。
- **皮肤 atlas**：每 type 一份私有 96×64 `CanvasTexture`（4 行 × 6 列，cell 16×16 方形像素），**不合并进全局方块/物品图集**。行 = head/body/前组肢体/后组肢体；列 = front/back/left/right/top/bot，每面独立 cell（top/bot 复用 front 会"脸贴头顶"）。UV 查表 `mobSkinUV(partRow, faceCol)`，列映射 `FACE_COL`，atlas 尺寸常量 `MOB_ATLAS` 导出——`buildMaterials` 画布必须与之一致（不同步会把 96 宽图压进小画布，UV 全错）。侧面与顶/底用显式 `uvs` 选择器，防止四个侧面水平镜像。
- **明暗**：两层。① 方向光（依赖上面的法线）；② `FACE_BRIGHTNESS` 逐像素静态面亮度（front 1.0 / back 0.80 / left 1.05 / right 0.88 / top 0.96 / bottom 0.70）提供夜晚也有辨识度的体积感。怪物因此**随环境光照明暗**（洞穴里变暗、白天正常），与方块体素光一致。
- **朝向**：`Mob.js` 的 yaw 必须为 `atan2(nx, nz)`（nx/nz 指向移动/玩家方向），使局部 +Z（脸面）旋到移动方向；旧公式 `atan2(-nx, -nz)` 会让脸背对移动方向（蜘蛛头拖在身后）。chase 与 wander 两处都要用对。
- **异步注意**：`buildMaterials()` 是 async（SVG → Image → Canvas），`Game.start()` 必须 `await this.mobManager.buildMaterials()`。
- **原版风皮肤锚点**：脸朝移动方向、僵尸/骷髅手臂前伸、苦力怕经典脸（眼 4×4，嘴上窄中宽下分叉）、蜘蛛头前红眼。改皮肤时保持 6 面 partCells 结构与三色调色板纪律。

## 生成与 AI 行为

### 生成（MobManager.trySpawn）

- 敌对怪**夜晚优先**，上限 `MAX_MOBS=20`；生成节流 `SPAWN_INTERVAL=2.5s`。
- 被动动物（牛/羊/鸡）白天草地成群（2-3 只）生成，独立上限 `MAX_PASSIVE=12`（不含村民、不挤敌对名额）；被动分支插在**亮度门之前**（白天可生成）。
- `_spawnAt(typeName, wx, wy, wz)` 是 trySpawn 尾部提取的共用入口（群生成、村庄补员、手工召唤都走它）——联机下自动经 mob 广播（`mob_spawn` 回执创建实体），勿在调用点本地直接 `spawnMob`。
- 维度差异：末地 `trySpawn` 只刷末影人（50%，末地唯一常驻敌人是末影龙）；下界走 `pickNetherSpawn` 纯函数（要塞平台 70% 烈焰人 / 20% 猪灵 / 10% 凋零骷髅；灵魂沙峡谷 45% 凋零骷髅 + 约 25% 哭嚎者；荒地 85% 猪灵 + 约 12% 哭嚎者）；**天域走 `pickAetherSpawnV2`**（水晶群守卫 40% / 潮鸣 30%，霜原守卫 10% / 岚隼 12%，草地岚隼 8%；云绒兽白天草地群生成；复潮后入夜守卫/岚隼加成、云绒兽缩群）；**有天花维度（下界）的实体落点必须下探穿悬挂体**——"首个实心即停"的扫描会被天花顶面拒绝绝大多数列。
- 末影人：`neutral: true`，受击激怒 + **受击 60% 瞬移**（±16 格下扫首个"实心 + 2 格净空"，8 次失败原地不动）；夜晚主世界 10% 混入、末地主产。

### 通用 AI（Mob.update）

状态机覆盖 idle/wander/chase/attack/jump/burn/explode/lineOfSight：游荡、追击、近战（带受击击退）、亡灵白天燃烧（`burningInDay`）、苦力怕引信爆炸。扩展标记：`neutral`（受击激怒 25s + 16 格同族传播）、`flying`（物理跳过重力，竖直悬停控制；chase 对齐目标 y、游荡漂回 hoverBaseY、跳跃分支须 `!flying`）、`igniteOnHit`（命中点燃玩家，复用 `player.onFire`）、`witherOnHit`（命中附加凋零 II）。怪 vs 怪伤害统一走 `mobAttackMob`（伤害 + hitFlash + 击退）。

### 局部寻路（Build 57）

`src/entity/mobNavigation.js` 是**纯逻辑**模块（注入 `solid(bx,by,bz)`，node 可测），`Mob.chase` 的水平方向自 B57 起交给 `_steerDirection` 接管：

| 函数 | 职责 |
|---|---|
| `classifyColumn` | 把前方列分成 open / step / wall：身体竖直区间内最低实心块顶面 ≤ 1 格且站上去后头部净空 → step；否则 wall |
| `probeAhead` | 左 / 中 / 右三条横向采样取**最坏值**；采样距离强制 `max(dist, half + 0.15)`，保证落在身体前缘之外（宽体怪必须） |
| `dirClearance` | 沿给定轴向逐格分类，返回可走连续距离（选绕行侧用） |
| `chooseDetour` | 先判哪根轴被挡（±x / ±z），切线轴取另一根，比较两个符号的可走距离；平局看目标在切向哪一侧，再平局默认正侧。返回**轴向单位向量** |

- step → 起跳 `MOB_JUMP_VELOCITY = 9`（旧值 8 欧拉后只有 0.94 格，够不到 1 格顶面）；wall → 贴墙轴向绕行，近（0.55 格）/ 远（1.15 格）两个直行探测都通才回正，绕行方向被堵（L 形墙角）先反向、反向也堵再重新选切向；每 0.6 秒检测水平位移，连续两次 < 0.12 格视为卡住并换边。
- **不要改回「目标方向 + 侧偏」的斜向绕行**：长墙贴墙走时目标方向会随位置漂移，按目标方向算出的侧边会周期性翻转（实测 1.4 秒抖一次、永远绕不过长墙）；轴向切向只由「哪根轴被挡」决定，稳定。
- 悬浮怪不跳，蜘蛛攀爬分支不变；村民逃跑分支的跳速也统一为同一常量。

### 创造/旁观豁免（Build 20；Build 62 补全）

- **索敌排除**：`Mob.update` 通用索敌链入口统一 `playerTargetable = !player.creative && !player.spectator`——视线索敌与 aggro 死追两处目标选择、潜影贝射击入口、铁傀儡激怒追击分支全部排除（旁观此前会被追打只是 hurt() 无效，顺手修复）。
- **激怒排除**：`MobManager.attackMob(origin, dir, maxDist, damage, opts)` 新增 `opts.provoke`（缺省 true 零漂移）——创造玩家命中仍生效（伤害 / 击退 / 受击反馈 / 掉落）但不设置 neutral / guardian 激怒；创造分支挖星髓不再 `angerTideEchoes`（生存保留）。联机重放走 `applyRemoteMobAttack` 不经 attackMob，语义零漂移。
- **B62 补的两层**（旧版只在"选新目标"处门控，切模式时已锁定的目标不会释放）：
  1. **同帧事件层**：`Player.setMode` 的 `onModeChange` 回调 → `Game` 注册 → `MobManager.clearHostileTargets(player)`，清 `target` / `aiState='idle'` / `aggro` / 苦力怕 `fuseTimer`——按钮按下那一帧就生效。
  2. **每帧兜底**：`Mob.update` 通用敌对分支里 `!playerTargetable && this.target === player` 时当场释放（覆盖联机远端、脚本改模式等不经 `setMode` 的路径）。
- **Boss 也纳入豁免**（旧版完全没看 creative/spectator，会一直环绕/齐射/俯冲）：`DragonAI` 不可索敌时不进 dive/perch、不咬，切模式瞬间若正在俯冲直接收回 circle；`WitherAI` 原地悬停（`rise` 开场直接落 `hover`）、不环绕不齐射；`StormColossusAI` 的 `rise` 照常完成，其余阶段悬停并清震地状态。**召唤与龙战本身不属"激怒"语义**，仍可正常触发（终局调试依赖创造打龙）。回归 `tests/build62-mob-target.mjs`（16 断言）含生存玩家对照，防止把索敌整体关掉。

### 村民与铁傀儡护卫

- **村民**（`passive: true`，damage 0 / detectionRange 0，drops 空）三态：home 半径 24 的绳拴游荡（逃离时**家向偏置**，防被敌怪拖离村庄）、玩家 4 格注视、8 格内敌对逃离（速度 ×1.6）。僵尸/骷髅索敌**含村民**（`findNearestMob` 取玩家与村民较近者；苦力怕/蜘蛛仅玩家——防自爆拆村）。村民不进存档，随村庄重载重生；生成/补挂 home/随村清扫的生命周期详见 [Villages-Villagers](Villages-Villagers)。
- **铁傀儡**（`passive: true` + `guardian: true` 双标记；血 100 / 伤 12 / 速 2.8 / xp 0）：passive 使其不占敌对与动物名额、被动族互不威胁（村民不逃铁傀儡、僵尸不猎铁傀儡）；`Mob.updateGuardianAI`——敌对怪进入 12 格索敌即 `chase()`（chase 的 `target.isMob` 分支自动走 `mobAttackMob`），被玩家攻击则 aggro 20s 死追攻击者，无敌情时按有无 home 走 `wanderVillage`/`wander`。`mobAttackMob` 对 `iron_golem` 攻击者**击退加倍**（水平 12 / 垂直 7）。村庄自动补员：存活村民 ≥5 且无存活护卫，死亡后 60s 冷却（`villageGolemSeen` 记录最后存活时刻），生成点取 `meta.villagerSpawns[0]` 加固定偏移（两端一致）。玩家可用 T 型结构（南瓜头 + 2 格铁柱 + 双臂，头/柱底/柱中三个完成入口都识别）手工召唤，检测只在本地放置成功路径调用（防联机多端重复召唤）。

### Boss 战

- **末影龙**（`DragonAI.js`）：三态状态机——circle（绕主岛 r30/y88 盘旋，引导点切向飞行）→ dive（周期俯冲，1.7× 速度）→ perch（血量 <40% 栖息最近存活水晶柱顶，回血 4/s，回到 85% 离开）。柱环与水晶存活全部经 `world` 实时查询（水晶被打碎立刻反映），**柱顶 +2 是 end.js 与 DragonAI 两处依赖的硬约定**；击碎末影水晶的爆炸复用 `mobManager.pendingExplosions` 破坏路径。末地/天域 trySpawn 不刷普通怪。龙败链路幂等（本地死亡、远端伤害致死、远端死亡广播三个入口都挂标记），奖励链激活返程门/折跃门/龙蛋，详见 [The-End](The-End)。
- **凋零**（`WitherAI.js`）：玩家用底排 4 灵魂沙 + 头排 3 凋零骷髅头颅召唤（头/沙层位由放置物决定；`_trySummonWither` 与铁傀儡同款"只在本地放置分支调用"防多端重复）。状态机：rise（升空蓄能 4s，只升不攻）→ hover（绕玩家 8 格切向引导点 + 正弦浮沉，齐射周期 2.8s、三发扇形 ±0.14rad）→ 血量 <50% 狂暴（速度 ×1.45、齐射 1.6s）。齐射经 `mobManager.onWitherShoot` 回调由 Game 生成弹射物（本地 + 联机广播），AI 不直接碰渲染层。**凋零 II**：`Player.effects` 的 `wither` 效果（同名取 max 刷新，创造/旁观拒绝），扣血节拍在 `Game.updateSurvival` 每秒 1 血直扣、不走 hurt、可致死。`type.boss` 的怪在玩家攻击路径**免击退**（`attackMob` 击退段包 `if (!closest.type.boss)`；`mobAttackMob` 不受影响，铁傀儡仍可击退凋灵）。Boss 血条 `BossBar.update(mobs[])` 接收 `type.boss` 数组、内部 `Map<typeName, row>` 惰性建行（凋灵红条 / 龙紫条），新增 Boss 类型在 `_row` 补配色分支。
- **守誓巨像**（`StormColossusAI.js`，Build 14）：手持风暴图腾对恒昼祭坛右键召唤（创造不消耗；房间 `mobs=false` 时客户端预检拒绝，提示走 chatBox）。四段状态机只进不退：rise（0.6s 立起）→ guard 岩卫（贴地横扫 + 周期 7s 跳跃震地）→ storm（66% 血线：环绕悬浮 + 2.6s 风弹齐射 + 9s 俯冲）→ rupture（33%：贴脸 + 1.7s 双段齐射 + 风拽光环）。**风弹复用 `wither_skull` 通道**（payload `k:'gale'`：青色 18 速 6 伤 + 击退，protocol/room/NetworkManager 三处透传）；震地是新事件 `COLOSSUS_SLAM`（except 发起者，各端 `_applyColossusSlam` 本地结算）。**风拽光环不在 AI 内**——mob 是 host 权威，拉本地玩家会跨端错位，由 `Game._updateColossusAura` 各端对本地玩家结算（读 `mob.health` 判阶段，creative flying / spectator 免疫）。HP 160、`type.boss` 自动接入 BossBar 多实例；掉落 storm_core + heart_shard 走标准死亡链，**可重复召唤、不需要龙败式持久化**。⚠️ AI 初始化漏字段 = NaN 污染（`colossusPhase` 曾漏赋值，`undefined += dt` → NaN 静默失效）。
- **潜影贝**（`stationary`，speed 0）：原地 0.6s 蓄力（hitFlash 复用为紫闪提示）→ 有视线直线判定命中（4 伤 + 击退），射击间隔 2.5s；**无投射物实体**——躲在墙后即躲弹是设计行为。生成随末地城（`updateEndCitySpawns` 仿村民：host 权威广播 + 去重 + 随城清扫）。

## 受击反馈系统（per-mob 资源，勿共享）

- `MobManager.spawnMob()` 中每只怪 **`mat.clone()` 克隆材质**——emissive 是 per-mob 状态（受击红光 / 死亡红光 / 燃烧火光三态都靠 emissive 表达），所有同 type 共享一份 material 会让一只怪受击时全部同 type 变红。
- 每只怪独立挂载血条：64×8 Canvas + `CanvasTexture`（NearestFilter）+ `THREE.Sprite`（renderOrder 1000、depthTest false）；受击时 `_updateHealthBar(mob)` 重绘并淡出 3s（末 1 秒透明）。相关常量：`HIT_FLASH_DURATION=0.25` / `HEALTH_BAR_FADE=3.0` / `DEATH_ANIM_DURATION=0.4` / `HEALTH_BAR_WIDTH=1.0`。
- **死亡两段式**：`mob.dead=true` 当帧进入 `dyingAnim`，动画结束后才 `dropLoot` + 释放资源 + 从数组 splice——**不要在 dead 当帧立即 splice**，否则玩家看不到死亡动画。动画本身在 Build 47 改为类原版侧倒：`DeathPose.stepDeathAnim` 只写 `mob.bodyRoot.rotation.z`（绕本地前后轴、以脚为支点），sqrt 缓动约 0.675 秒躺平、1 秒后移除，**不缩放/不自旋/不淡出**；红光改走尸体 `emissive` 衰减（前 0.5 秒）。不要改写成 `mob.mesh.rotation.z`——group 上已有 `rotation.y = displayYaw`，欧拉叠加语义容易漂移。
- **朝向两套值（Build 45）**：`mob.yaw` 是 AI 期望朝向（`chase`/`flee`/游荡/Boss 状态机照旧），`mob.displayYaw` 是实际渲染朝向，由 `YawTurn.turnToward(displayYaw, yaw, turnRate*dt)` 限速追赶；`mesh.rotation.y` 与头部追视基线都用 `displayYaw`——所以转身期间头先到、身子后到。角速度表在 `Mob.js` 顶部 `MOB_TURN_RATE`（敌对 4.0 / 被动 2.6 / dragon 1.4 / storm_colossus 1.2 / wither 2.0 / iron_golem 2.0 rad/s）。怪物朝向不进协议，**零协议改动**。
- **骨架装配（Build 44）**：`group → bodyRoot → 关节 pivot → mesh`；`buildPartGeometryData(part)` 的输出与旧合并几何**逐顶点等价**，且顶点已是模型局部坐标——`mesh.position` 相对 pivot 只能平移 `-pivot`（曾误写成"部件中心 − pivot"，整只怪散架）。每只怪共享**一个** per-mob 材质实例，几何是 type 级共享资源。
- 玩家攻击怪**不走 `Entity.damage()`**（后者带无敌帧），而是 `MobManager.attackMob()` 内直接扣血并自行设置 hitFlash / 击退 / 血条。命中几何：判定球心取**身体中点**（`y - height*0.5`）、半径 `max(width,height)*0.5`——旧的脚底球对高个怪（末影人/凋零骷髅）几乎无法平射命中。
- 释放纪律：`dispose()` / `_removeMobResources()` 释放 per-mob 资源（material、SpriteMaterial、CanvasTexture）；geometry 是 type 共享的，**不能 dispose**。

## 事件同步模型

怪物同步是**事件同步**而非状态同步（thin-host 折衷）：

1. **生成**：host 权威（单机与 host 的 `spawnEnabled=true`）；生成统一走 `_spawnAt` → `mob_spawn` 广播，实体在各端由回执创建。房间设置 `mobs=false` 时双闸：服务器 `onMobSpawn` 不分配 id 不转发，客户端 `NetworkManager.sendMobSpawn` 发送口短路（单一漏斗，本端与各端一致零漂移）。
2. **受击/死亡**：广播受击与死亡事件；受击时附带**位置校正**。各端 AI 独立运行，同一只怪的位置可能有轻微漂移——局域网信任场景可接受（见 [Multiplayer-Limitations](Multiplayer-Limitations)）。非攻击致死（白天燃烧、掉虚空）各端可能各自产生掉落物。
3. **音效口径**：`applyRemoteMobAttack`（远端同步伤害）也播受击音/受击反馈；**怪 vs 怪（`mobAttackMob` 链）不播受击音**——避免混战噪音，防回退勿加。
4. **掉落**：怪物掉落是**世界实体**（`dropLoot → droppedItems`，pickupDelay 1s、走近拾取），不是直进背包；挖矿/砾石掉落才是直进背包路径。
5. **经验归属**：击杀经验只奖励**击杀端**且要求 `mob.playerHitAt`（attackMob 内打点）在 **5 秒窗口内**——仇恨杀村民等间接击杀不给；创造模式不加经验；掉落被 minTier 门控拒绝时挖矿经验同理不给（原版口径）。
6. **弹射物语义对照**：箭矢 = **射端权威**（远端箭 `remote:true, dmg:0` 只做视觉，不结算伤害），事件式同步只广播初速、各端本地积分；凋灵之首 = **命中本地玩家本地结算**（同怪咬人语义），广播纯视觉（服务器仅转发 except 发起者），客户端生成远端弹射物后不再回播（防回声环）。

> 素材来源：project-mc `docs/agent-notes/mobs-entities.md`（主体，含 B57 局部寻路节），辅以 `multiplayer.md` / `survival-items.md` 相关节与 `src/entity/` 源码抽查（Mob.js、mobNavigation.js、MobManager.js、MobTextures.js、DragonAI.js、WitherAI.js、StormColossusAI.js、PlayerSkin.js、RemotePlayer.js）；GitHub Releases alpha-build-14 / 20 / 21
