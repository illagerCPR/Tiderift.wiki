# 确定性世界生成

确定性是 Tiderift 联机模型的根基：各客户端只凭 `seed` 本地生成完全一致的世界，地形零协议传输，存档只记修改增量。本页描述确定性的铁律、种子派生全景、兼容面纪律与验证方式。玩法层面见 [World-Generation](World-Generation)、[Structures](Structures)、[Caves](Caves)。

## 确定性铁律

1. **一切世界生成是 `(seed, 坐标)` 的纯函数**：同 seed 下，任意端、任意区块生成顺序、任意线程，结果逐字节一致。
2. **全流程禁用 `Math.random`**：地形用 SimplexNoise，结构布局用 LCG 伪随机（`generateStructures` 的 `rand()`），装饰/风化/纹理像素用 per-block / per-position 哈希（如巨型蘑菇红/棕 `(x*31+z*17)%2`、要塞风化 per-block 哈希 14% 苔/12% 裂、SVG 纹理确定性撒点 `rng(seed)`）。
3. **例外**：非世界账本随机允许 `Math.random`——掉落掷数、作物生长、掷眼落地等"过程性"随机不要求两次进入结果一致。判断标准：该随机结果是否需要各端/各次进入对齐；**只要结果会写进世界或影响两端看到的世界，就必须确定性派生**。
4. **seed 是字符串**：菜单传入的 seed 是字符串（如 `'42'`），`TerrainGenerator` 内 `seed+N` 是字符串拼接（`'42'+9 === '429'`）→ 游戏内噪声场等于 node 里 `new TerrainGenerator('42')`（字符串），与 `new TerrainGenerator(42)`（数字）**完全不同**。node 冒烟找坐标必须用字符串 seed；联机两端 seed 类型经协议保持一致（两端一致即确定性成立）。

## 种子派生全景

| 内容 | 派生方式 | 关键参数/备注 |
|---|---|---|
| 基础地形 | SimplexNoise 噪声组，盐值 `seed+0..8` | `terrain.js` 现占 0-8，新增噪声取空闲加法偏移 |
| 群系 | `biomes.js` 判定链（河流→高山→温湿分带兜底），频率乘 `biomeFreqMul` | `mountainNoise` seed+9、沼泽 seed+10、向日葵 seed+11、蘑菇岛 seed+12 |
| 洞穴 | 三通道 3D Simplex（seed+6/7/8），世界对齐 4 格采样网格 + 三线性插值 | 意面 `a²+b²<0.006` 或奶酪 `c>0.66`；采样点必须世界对齐（跨区块连续的根基） |
| 村庄 | 布局 = `(seed, 结构类型, 锚点 cell)`；选址按海拔窗/坡度/探针环门控 | 海拔 65-92 + 坡度 ≤8 + `attempts: 6` + `probeR: [10,18]` |
| 要塞 | `anchorForCell` 3 点 seed 派生（120°±抖动、半径 700-900） | `stronghold.js` 的 `ringPoints` 是唯一来源（选址与命令面板探索列表共用） |
| 战利品/村民交易 | `chestLoot`/`villagerTrades` 纯函数，按 `(seed, 表名, 坐标)` 派生 | `villagerTradeSeed(ax, az, i)` 是单机与联机广播共用的唯一派生函数，勿在调用处另造哈希 |
| 容器内容 | **惰性生成**：结构求解只放 chest 方块并声明 `[x,y,z,表名]`；玩家打开时才按 `(seed, 表名, 坐标)` 生成 27 槽 | 玩家自放箱子查不到注册 = 空容器 |
| 方块纹理像素画 | hash2 确定性取色，无 `Math.random` | 新方块编号续接既有 seed 序列 |

## 结构与洞穴的密度锚点

阈值不是"能生成就行"——下列锚点是调参时的回归基线，任何改动先跑漏斗统计（node 双 seed 扫描统计）确认移动幅度可接受：

| 项 | 锚点 | 备注 |
|---|---|---|
| 洞穴空腔占比 | 6-7% | 山地/平原露头 2.3-3.4% 列；单区块 +0.6ms |
| 河流占比 | 基线 ~0.3%（细线状） | `biome-determinism` 占比区间下限勿设 1% |
| 沼泽 | 占比 ~11%，水洼率 ~27% | 睡莲判定必须查顶层水格（水洼深 2 格时 `surfaceY+1` 会沉到水下，曾真出） |
| 向日葵平原 / 蘑菇岛 | ~1.6% / ~2.2% | 判定插位见上文种子派生全景 |
| 村庄选址 | 海拔窗 65-92 + 坡度 ≤8 + `attempts: 6` + `probeR: [10,18]` | 大探针环会系统性排除沙漠小斑块；改动前先跑 node 漏斗统计 |
| 要塞 | 环带 700-900，2-3 座属正常 | 海拔门 60-100 拒绝深水/极峰，个别 seed 第三座可被合理拒绝 |

冒烟锚点示例（seed `'42'`，字符串）：高山 (-2000, 928) 峰 106 雪顶；桦木森林 (-2000, -1984)；针叶林 (-2000, -1976)；沼泽 (-2000, -1616) 水塘+睡莲。高山冒烟先传 y=130 等落地（`getHeightAt` 对未生成区返回错误值）。

## 额外内容的生成闸口（Build 51–56）

两个可选模块的内容全部走**同一个结构闸口**，不影响确定性契约：

| 约定 | 内容 |
|---|---|
| 注册与生成分离 | 结构定义永远注册，`StructureManager.typeActive`（= `dimMatches ∧ extraMatches`）决定这一刻要不要生成；关闭模块的世界里该类结构**零生成**，旧结构的随机流**逐字节不变** |
| 独立 salt | 潮工断坊（salt 8419）与四类回响遗迹（各占一维、各自 salt）都是**新增流**，不掺进既有结构的随机序列——这正是"关闭模块 = 逐字节不变"能成立的原因 |
| 全关基线夹具 | `extra-content-unit` 用种子 20251123 的 9 区块采样滚动哈希做夹具，双开清单不得改变这条基线之外的基础地形；确需改动必须同时更新夹具并写明理由 |
| 密度锚点 | 回响遗迹调参后约每 800~1600 格一处（下界曾每 400 格一座，B55 复评调稀）；潮工断坊是小体量、`probeR [10,14]`，默认探针环几乎全落选 |

## 兼容面纪律：改参数 = 移动全世界

- **已发布的概率/盐值参数是兼容面**：噪声盐偏移、洞穴阈值（0.006/0.66）、村庄选址参数、loot/交易派生、风化比例、`BIOME_SCALES` 档位……任何一项改动都会**移动全世界生成结果**（地形、结构位置、群系分布、箱子内容全部变化）。
- **联机两端必须同版本**：不同版本客户端对同 seed 生成不同世界。房间 `biomeScale` 首次开房固定，重复开房/加入/重启恢复不得覆盖（3 处 `WORLD_INFO` 发送都必须带 `biomeScale`）。
- **small=1.0 是逐字节锚点**：`BIOME_SCALES.small` 的 `freqMul=1.0` 必须与旧版逐字节一致（IEEE754 乘 1.0 精确无损）——旧存档、旧联机世界与全部确定性测试依赖它；调档位数值先跑 `tests/biome-scale-determinism.mjs`。
- 旧存档兼容回落：存档无 `biomeScale` 字段读侧回落 `small`（不回写）；旧联机世界由房间快照恢复档位。
- 改阈值前先跑漏斗统计（node 双 seed 扫描统计占比/密度锚点），确认移动幅度可接受再动。

## 布局求解与逐区块裁剪严格分离

- `StructureManager` 的**布局求解是纯函数**：布局只由 `(seed, 结构类型, 锚点 cell)` 决定；逐区块裁剪只消费已求解的布局。二者严格分离，保证任意端/任意区块顺序结果逐字节一致（联机根基）。
- 结构位置、群系、洞穴全部由种子派生，不依赖运行时状态（玩家位置、已生成区块等）。
- 新增结构类型必须：`registerStructureType` 注册进 `structures/catalog.js` + `solve` 保持纯函数 + 注册追加顺序即绘制优先级。
- `recordsNear` 布局缓存是 LRU（会被长距离探索驱逐），周期性运行时逻辑（如村民生成）必须用 `recordsAround`（按需重求解）；容器注册表 `sm.chests` 只增不减、幂等，不受 LRU 驱逐影响。

## Worker 化与确定性

- `TerrainWorker` 把地形生成下沉到 Worker 线程（主线程解堵，不是裸生成提速）。**同 seed 跨线程字节级一致**（探针验证：三区块与主线程逐字节一致），Worker 化不破坏确定性。
- **worker 图必须补 `import '../blocks/BlockDefs.js'`（副作用注册）**：方块 id 注册在 BlockDefs 模块顶层执行，主线程由 `Game.js` 导入完成；worker 图缺它 → `BlockRegistry` 为空 → `getByName` 全 undefined → 生成**全空气**（生成不报错，只表现为字节差异）。BlockDefs 顶层只做 SVG 字符串生成、DOM 全在函数体内，故 worker 安全。
- `TerrainWorkerClient`：每 `seed+规模` 缓存生成器（LRU≤4）、`chunk.blocks.buffer` Transferable 回传、失败置 `broken` 熔断回退同步路径——回退只是性能退化，不改变生成结果。
- **门控与生命周期**：仅主世界注入 Worker（`dimension === 'overworld'`，nether/end 等维度生成器类不同）；注入点在 `Game.start` 的 `new World` 之后（换维/联机重启全走 start，天然覆盖）；`_disposeWorld()` 首行 `terrainWorker.dispose()` terminate（新建型资源，跨存档必须销毁，见 [Architecture-Overview](Architecture-Overview) 生命周期约定）。
- `World.ensureChunk` 保持同步可用（大量调用方依赖）；Worker 路径新增 `requestChunk(cx, cz)`：已有/在途返回 true，不可用返回 false，调用方按 `if (!requestChunk()) ensureChunk()` 回退。回执落地时同步路径已建则丢弃；finalize 收尾顺序（applyModifications → initChunkLight → 作物扫描）勿变。

## 联机一致性的验证方式

| 验证 | 位置 | 断言 |
|---|---|---|
| 结构确定性 | `tests/structure-determinism.mjs`（接入 `run-all-tests.sh` 首位，纯 node 不占端口） | 同 seed 双次字节一致 / 生成顺序无关 / 跨区块连续 / 耗时预算 |
| loot/交易确定性 | `tests/loot-determinism.mjs` | 5 表确定性 / 交易表发散 / 坐标-表名-方块三向一致 / 两端 chests 注册表一致 / `ringPoints` 锚点一致 |
| 群系确定性 | `tests/biome-determinism.mjs`、`tests/biome-scale-determinism.mjs` | 同 seed 双次一致 / 顺序无关 / 群系占比区间 / small=1.0 锚点 |
| 洞穴确定性 | `tests/cave-determinism.mjs` | 跨区块连续 / 水面列防倒灌保护壳 |
| 维度确定性 | `tests/dimension-determinism.mjs` | 各维度生成确定性 |

- **同种子双端比对**即上述测试的模型：同 seed 跑两次（等价于两端）比对输出字节。联机冒烟补充锚点：host 选定 `biomeScale` 后 join 端自动一致，两端 `generator.getBiome(同坐标)` 同值；新加入者经服务器账本回放（`block_change` 历史）看到世界现状。
- 改动任何生成逻辑后的最小回归：先跑 `tests/` 确定性套件，再按 [Testing-Guide](Testing-Guide) 冒烟。

## 改动前检查清单

- [ ] 是否引入了 `Math.random` 或运行时状态（玩家/区块顺序）进入生成路径？
- [ ] 是否改动了已发布的概率/盐值/阈值参数（会移动全世界）？
- [ ] 新增噪声盐值是否与 0-12 现有占用冲突？
- [ ] 是否跑过对应 `tests/*-determinism.mjs` 与漏斗统计？
- [ ] node 冒烟是否使用**字符串** seed？

> 素材来源：README §架构要点；lan-multiplayer-design.md §2.1-2.2；agent-notes/worldgen-structures.md（自然建筑生成 / T5 / W 批次 / 生物群系规模与群系扩展批次备忘）；agent-notes/ui-misc.md（CubeWorld 改造节、Idea-3B Worker 化批次备忘）
