extends Control
class_name DungeonEngine

## 地牢引擎主节点（任务一/二/四 的入口）。
##
## 一个独立的表现层节点：只渲染「地图格子」+ 提供 walkable 判定 + 相机移动。
## 不认识 NPC / 战车 / 宝箱 / 区域 id 等任何游戏实体，也不引用 res://scripts 或 res://systems。
##
## 最小用法（见 demo/demo_runner.gd）：
##   var engine := DungeonEngine.new()
##   engine.setup_with_atlas_path(atlas_path, tile_px)
##   engine.set_grid(dungeon_grid_data_or_dict)
##   add_child(engine)
##   # 每帧 engine.move_camera(...) 或 engine.pan_by(...)
##
## 可通行判定：engine.is_walkable(cell) / engine.is_walkable_world(world)。

const CoordsScript := preload("res://src/coords.gd")
const RenderCfg := preload("res://src/render_config.gd")
const BoundsScript := preload("res://src/grid_bounds.gd")
const ProjectorScript := preload("res://src/projector_2d.gd")
const RendererScript := preload("res://src/tilemap_renderer.gd")
const AtlasScript := preload("res://src/tile_atlas.gd")
const GridDataScript := preload("res://src/grid_data.gd")

## 背景色（地图外 / 未覆盖区域）。
var background_color: Color = Color(0.06, 0.06, 0.08)

var _bounds: DungeonGridBounds = null
var _renderer = null
var _projector = null
var _atlas = null
var _grid: DungeonGridData = null
var _camera: Vector2 = Vector2.ZERO
var _camera_ready: bool = false


func _ready() -> void:
	if _projector == null:
		_projector = ProjectorScript.default_projector
	_renderer = RendererScript.new()
	if _atlas != null:
		_renderer.set_atlas(_atlas)
	if _grid != null:
		_renderer.set_grid(_grid)
	queue_redraw()


# ── 外部注入接口 ──────────────────────────────────────────────────────────

## 注入图集（已构造好的 DungeonTileAtlas）。
func set_tile_atlas(atlas) -> void:
	_atlas = atlas
	if _renderer != null:
		_renderer.set_atlas(atlas)
	queue_redraw()


## 用资源路径注入图集（res:// / user:// / 绝对路径均可）。
func setup_with_atlas_path(atlas_path: String, tile_px: int) -> bool:
	var a = AtlasScript.new()
	if not a.setup_from_path(atlas_path, tile_px):
		return false
	set_tile_atlas(a)
	return true


## 注入网格数据（DungeonGridData 或字典 {w,h,offset_world,tiles,walkable}）。
func set_grid(g) -> void:
	if g is DungeonGridData:
		_grid = g
	elif g is Dictionary:
		_grid = GridDataScript.from_dict(g)
	else:
		push_error("[DungeonEngine] set_grid 只接受 DungeonGridData 或 Dictionary")
		return
	_bounds = BoundsScript.make(_grid.width, _grid.height, _grid.offset_world)
	if _renderer != null:
		_renderer.set_grid(_grid)
	if not _camera_ready:
		_camera = _bounds.rect().get_center()
		_camera_ready = true
	queue_redraw()


func get_grid() -> DungeonGridData:
	return _grid


func get_tile_atlas():
	return _atlas


func get_bounds() -> DungeonGridBounds:
	return _bounds


## 注入投影器（2.5D 时传子类实例）。
func set_projector(p) -> void:
	_projector = p
	queue_redraw()


# ── 可通行判定（引擎对游戏层的唯一规则输出）────────────────────────────────

func is_walkable(cell: Vector2i) -> bool:
	if _grid == null:
		return false
	return _grid.is_walkable(cell)


func is_walkable_world(world: Vector2) -> bool:
	if _grid == null:
		return false
	return _grid.is_walkable(CoordsScript.world_to_cell(world - _grid.offset_world))


# ── 相机 ───────────────────────────────────────────────────────────────────

func get_camera() -> Vector2:
	return _camera


func set_camera(cam: Vector2) -> void:
	_camera = cam
	_camera_ready = true
	if _bounds != null:
		_camera = _bounds.clamp_camera(_camera)
	queue_redraw()


## 按像素平移相机（方向键/触控用）。正值 = 相机向右下走 = 画面向左上滚。
func pan_by(delta_px: Vector2) -> void:
	var world_delta: Vector2 = delta_px / RenderCfg.units_to_px()
	set_camera(_camera + world_delta)


## 把相机中心对准某个世界坐标。
func center_on(world: Vector2) -> void:
	set_camera(world)


# ── 渲染 ───────────────────────────────────────────────────────────────────

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background_color)
	if _renderer == null or _projector == null:
		return
	if not _renderer.is_ready():
		return
	_renderer.draw(self, _camera, _projector, size)
