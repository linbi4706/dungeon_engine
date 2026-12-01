# Dungeon Engine（通用地牢引擎插件）

一个与宿主工程完全隔离的 Godot 4.7 插件：坐标换算 / 正交投影 / **Chunk 视口裁剪瓦片渲染** / 房间-走廊生成 / 泊松撒点 / BFS 连通性。

> 本插件从《废土战车》工程的表现层与生成层**复制改造**而来，但**不引用**原工程的任何代码（`res://scripts/`、`res://systems/`、`res://data/` 一概不在依赖里）。所有逻辑都在 `addons/dungeon_engine/` 内部，原工程零污染。

## 一、在一个空白 Godot 项目中启用

1. 把整个 `addons/dungeon_engine/` 目录复制到目标项目的 `addons/dungeon_engine/`。
2. 打开 **项目 → 项目设置 → 插件**，勾选 **Dungeon Engine** 启用（纯运行时库，启用与否不影响功能；核心脚本始终在 `res://addons/dungeon_engine/src/` 下可直接 preload）。
3. 在场景里实例化 `DungeonEngine` 节点，或代码 `DungeonEngine.new()`。

依赖：Godot 4.7.x。无第三方插件。

## 二、注入图集和地图数据

引擎不硬编码任何素材路径。你用两个 setter 注入：

```gdscript
const EngineScript := preload("res://addons/dungeon_engine/src/dungeon_engine.gd")
const AtlasScript := preload("res://addons/dungeon_engine/src/tile_atlas.gd")

var engine := EngineScript.new()
engine.size = Vector2(512, 488)

# ① 注入图集：一张 PNG 横向排列 N 个 tile（tile_px 见方），tile_id 按行优先。
var atlas := AtlasScript.new()
atlas.setup_from_path("res://path/to/your_atlas.png", 16)   # 16 = 图块像素边长
engine.set_tile_atlas(atlas)

# ② 注入地图数据：DungeonGridData 或字典 {w,h,offset_world,tiles,walkable}
engine.set_grid({
    "w": 40, "h": 30,
    "offset_world": [0, 0],
    "tiles":    [0,1,1, ...],   # 一维平铺，长度 = w*h，元素 = tile_id
    "walkable": [0,1,1, ...],   # 一维平铺，0/1
})

add_child(engine)
```

也可以用生成器产出 `DungeonGridData`（见下）。

非行优先的图集布局，用 `atlas.set_atlas_map({tile_id: [col, row], ...})` 覆盖切片位置。

## 三、相机与可通行判定

```gdscript
engine.center_on(Vector2(100, 100))          # 相机对准世界坐标
engine.pan_by(Vector2(8, 0))                  # 按屏幕像素平移（正值 = 画面左上滚）
engine.set_camera(Vector2(...))               # 直接设相机（自动 clamp 到地图边界）

engine.is_walkable(Vector2i(3, 4))            # 格坐标可走？
engine.is_walkable_world(Vector2(56, 72))     # 世界坐标可走？
```

## 四、生成算法（纯净标准接口）

```gdscript
const GenScript := preload("res://addons/dungeon_engine/src/map_generator.gd")
var gen := GenScript.new()

# 生成一块完整地图（随机房间 + 走廊，保证连通）
var grid: DungeonGridData = gen.generate_dungeon(40, 30, seed, {"room_count": 6})
engine.set_grid(grid)

# 泊松盘撒点（不关心撒的是什么实体）
var points: Array = gen.scatter_entities(Rect2(0, 0, 200, 200), 30, 10.0)

# BFS 连通性：返回可达的 target 列表
var reached: Array = gen.check_connectivity(start_cell, target_cells, grid.walkable_callable())

# 地面吸附 / AABB 碰撞
var snapped: Vector2i = gen.snap_to_walkable(ideal, grid.walkable_callable(), 5)
var conflict: Rect2 = gen.check_overlap(new_rect, existing_rects)
```

地形语义默认 `tile_id 0 = 墙`、`tile_id 1 = 地面`，walkable 由生成器派生。

## 五、Legend 语义字典：外部 Agent 如何用语义生成

引擎渲染只认 `tiles` 里的数字，但 Agent 不想硬编码 `0`/`1`/`2` 这些魔数。**Legend（语义字典）** 就是 `{"语义名": tile_id}` 的映射，让生成与消费全程用语义编程，数字只在最后落盘时出现。

`DungeonGridData` 自带一个可选字段 `legend`；`to_dict()` / `from_dict()` 会一并序列化/还原，所以字典随网格一起流转。

### 5.1 生成时直接传 legend（推荐）

```gdscript
const GenScript := preload("res://addons/dungeon_engine/src/map_generator.gd")
var gen := GenScript.new()

# 你的素材约定：tile_id 7 = 墙，3 = 地面，11 = 水
var legend := {"wall": 7, "floor": 3, "water": 11}

# 传 legend → 生成的墙格=7、地面格=3，绝不是写死的 0/1
var grid: DungeonGridData = gen.generate_dungeon(40, 30, seed, {"room_count": 6}, legend)
print(grid.legend)        # {"wall":7, "floor":3, "water":11}（随网格带回）
engine.set_grid(grid)
```

`generate_dungeon` 内部所有墙/地面 tile_id 都从 `legend` 解析，不再写死常量。walkable 只在 `legend["floor"]` 对应的数字格上置 1。

### 5.2 实例默认 legend（多次生成共用一套语义）

```gdscript
gen.set_legend({"wall": 7, "floor": 3, "water": 11})
var a := gen.generate_dungeon(40, 30, 1)   # 用实例默认 legend
var b := gen.generate_dungeon(60, 40, 2)   # 同上
```

调用时再传 `legend` 参数会**覆盖**实例默认（优先级：单次参数 > 实例默认 > 内置 `{wall:0, floor:1}`）。

### 5.3 apply_legend：把已有网格的数字翻译到另一套语义

当一个网格是按「源语义」标的数字，而你的渲染图集用的是另一套数字时，用 `apply_legend` 原地重映射：

```gdscript
# 源网格按 {wall:0, floor:1} 生成
var grid := gen.generate_dungeon(20, 16, 7)

# 翻译到你的素材数字：wall 0→7，floor 1→3，water 2→11
gen.apply_legend(grid, {"wall": 7, "floor": 3, "water": 11})
# 之后 grid.tiles 里不再有 0/1，grid.legend 指向新字典
engine.set_grid(grid)
```

源语义取自 `grid.legend`（为空时回退 `{"wall":0, "floor":1}`）；目标语义优先用入参，否则用 `set_legend` 注入的实例默认。目标字典里没有的语义保持原数字不动。

### 5.4 Agent 工作流建议

1. 先和素材对齐，定一份 `legend`（语义名 → 你图集中的 tile_id）。
2. 生成时把 `legend` 传给 `generate_dungeon`，或 `set_legend` 后生成——产出的网格数字就是渲染能直接用的。
3. 消费端想判断「这格是不是水」，**不要**写 `tile_id == 11`，写 `grid.legend.get("water")` 后比较：
   ```gdscript
   var water_id := int(grid.legend.get("water", -1))
   if grid.tile_at(cell) == water_id:
       ...
   ```
   这样换一套素材只改 legend，业务代码零改动。
4. 跨进程/文件传递时用 `grid.to_dict()`（含 `legend`），对端 `DungeonGridData.from_dict()` 还原。

## 六、2.5D / 斜视角扩展

渲染层从头到尾不知道「屏幕像素」是什么：它只产 `DungeonDrawCommand`（世界坐标 + 世界尺寸 + 素材切片），投影全交给 `DungeonProjector2D`。要换 2.5D：

```gdscript
class_name ProjectorIso extends DungeonProjector2D
func transform(world_pos, cam, canvas_size) -> Vector2:
    # 只覆盖这个（以及派生量），渲染层一行不用改
    ...

engine.set_projector(ProjectorIso.new())
```

## 七、验收验证

- **独立出图**：`addons/dungeon_engine/demo/demo_runner.gd` 是一个完全自包含的 SceneTree 主脚本，程序化生成临时图集 + 随机地图，摄像机平移三个取景位并截屏，同时打印 Chunk 命中数。运行：
  ```
  Godot --path . -s addons/dungeon_engine/demo/demo_runner.gd -- --out=res://_dungeon_out
  ```
  （**不能带 `--headless`**，dummy 渲染下 `get_texture()` 为 null。）
- **交互演示**：把 `addons/dungeon_engine/demo/demo_scene.tscn` 设为主场景运行，方向键移动相机。
- **单测**：`addons/dungeon_engine/tests/test_dungeon_engine.gd`，用 GUT 跑：
  ```
  Godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://addons/dungeon_engine/tests -gexit
  ```

## 八、文件清单

| 文件 | 职责 |
|------|------|
| `plugin.gd` / `plugin.cfg` | 插件入口（根目录） |
| `src/dungeon_engine.gd` | 主节点（Control）：编排渲染 + 相机 + walkable 查询 |
| `src/tilemap_renderer.gd` | 通用瓦片渲染器（Chunk 粗裁剪 → 可视格细裁剪 → 产 DrawCommand） |
| `src/projector_2d.gd` | 正交投影器（世界→屏幕 + DrawCommand 执行器） |
| `src/render_config.gd` | 渲染配置（TILE_PIXEL_SIZE / ZOOM / 量纲换算） |
| `src/coords.gd` | 坐标换算唯一入口（格↔世界） |
| `src/grid_bounds.gd` | 地图世界边界（替代写死的 4096×4096） |
| `src/grid_data.gd` | 网格数据模型（tiles + walkable） |
| `src/tile_atlas.gd` | 图集切片来源（外部注入） |
| `src/draw_command.gd` | 绘制指令（渲染器不下 draw_*） |
| `src/map_generator.gd` | 生成算法工具（generate_dungeon / scatter / connectivity / snap / overlap） |
| `src/algorithms.gd` | 底层四个算法（AABB / 泊松 / BFS / 吸附）逐字保留 |
| `demo/` | 独立出图 + 交互演示 |
| `tests/` | GUT 单测 |
| `docs/` | 用户文档（USER_GUIDE.md） |
