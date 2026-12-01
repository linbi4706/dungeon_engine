extends RefCounted
class_name DungeonMapGenerator

## 生成算法工具（从废土战车 tools/map_gen/map_gen_tool.gd 复制改造为纯净标准接口）。
##
## 剥离了所有 mm_ 前缀 / 数据路径 / 实体逻辑。只保留：
##   generate_dungeon(width, height, seed, legend) → 一块完整的 DungeonGridData
##   scatter_entities(rect, count, min_dist) → 泊松盘撒点（不关心是什么实体）
##   check_connectivity(start_cell, target_cells) → BFS 连通性
##   snap_to_walkable(ideal, is_walkable)   → 吸附到最近可走格
##   check_overlap(new_rect, existing_rects) → AABB 碰撞
##
## 默认地形语义（可通过 legend 覆盖）：
##   tile_id 0 = 墙，tile_id 1 = 地面；walkable 仅在地面格 = 1。
##
## Legend（语义字典）契约：
##   set_legend({semantic: tile_id})  注入实例默认字典，例如 {"wall":0,"floor":1,"water":2}。
##   generate_dungeon(..., legend)    传入字典时优先生效，未传则用实例默认，再缺省用 0/1。
##   apply_legend(grid, target)       把 grid 里按【源语义】标的数字重映射为 target 的数字，
##                                    并把 grid.legend 指向 target。源语义取自 grid.legend，
##                                    为空时回退到 {"wall":0,"floor":1}。
##   引擎渲染只认 tiles 里的数字；legend 让 Agent 可以全程用语义编程，不写死 0/1/2。

const AlgorithmsScript := preload("res:///src/algorithms.gd")
const GridDataScript := preload("res:///src/grid_data.gd")

const TILE_WALL: int = 0
const TILE_FLOOR: int = 1

## 实例默认 legend（由 set_legend 注入）。
var _legend: Dictionary = {}
## 本次生成期间解析出的墙/地面 tile_id（生成流程内部使用，生成结束后不保留）。
var _id_wall: int = TILE_WALL
var _id_floor: int = TILE_FLOOR

var _algs = null


func _init() -> void:
	_algs = AlgorithmsScript.new()


# ============================================================
# Legend 接口（任务：外部 Agent 语义化生成）
# ============================================================

## 注入实例默认语义字典，例如 {"wall":0,"floor":1,"water":2}。
## 生成器内部的所有墙/地面 tile_id 都从这里解析，不再写死 0/1。
func set_legend(legend: Dictionary) -> void:
	_legend = legend.duplicate(true) if legend is Dictionary else {}


## 读取当前实例默认 legend 的副本。
func get_legend() -> Dictionary:
	return _legend.duplicate(true)


## 合并优先级：per-call legend > 实例默认 > 内置默认 {wall:0, floor:1}。
## 返回的字典一定包含 "wall" 和 "floor" 两个键；其它语义（如 water）原样保留。
func _resolve_legend(per_call: Dictionary) -> Dictionary:
	var merged: Dictionary = {"wall": TILE_WALL, "floor": TILE_FLOOR}
	for k in _legend:
		merged[String(k)] = int(_legend[k])
	if per_call is Dictionary:
		for k in per_call:
			merged[String(k)] = int(per_call[k])
	return merged


# ============================================================
# 公开标准接口（任务 §三）
# ============================================================

## 生成一块完整地图：随机房间 + 走廊。
## 返回 DungeonGridData（含 tiles + walkable + legend）。失败返回 null 并 push_error。
## legend 传 {"wall":7,"floor":3,"water":11} 时，生成的墙格=7、地面格=3，而不是写死的 0/1。
func generate_dungeon(width: int, height: int, seed: int = 0,
		opts: Dictionary = {}, legend: Dictionary = {}) -> DungeonGridData:
	if width < 4 or height < 4:
		push_error("[DungeonMapGenerator] 地图尺寸太小（%d×%d），至少 4×4" % [width, height])
		return null
	var merged := _resolve_legend(legend)
	_id_wall = int(merged["wall"])
	_id_floor = int(merged["floor"])
	var rng := RandomNumberGenerator.new()
	if seed != 0:
		rng.seed = seed & 0x7FFFFFFF   # 保持正值（uint 字段，GDScript 无 uint() 全局转换）
	else:
		rng.randomize()
	# 初始化全墙
	var tiles: Array = []
	var walkable: Array = []
	for i in range(width * height):
		tiles.append(_id_wall)
		walkable.append(0)
	var g := GridDataScript.new()
	g.width = width
	g.height = height
	g.offset_world = Vector2.ZERO
	g.tiles = tiles
	g.walkable = walkable
	var rooms: Array = _gen_rooms(g, rng, opts)
	_carve_rooms(g, rooms)
	_connect_rooms(g, rooms, rng)
	# walkable 由 tiles 派生：地面格 = 可走
	for y in range(height):
		for x in range(width):
			g.walkable[y * width + x] = 1 if int(g.tiles[y * width + x]) == _id_floor else 0
	g.grid_id = "dungeon_%dx%d_s%d" % [width, height, seed]
	g.legend = merged.duplicate(true)
	# 基本验收：至少有一块连通的地面
	var start: Vector2i = _first_floor(g)
	if start == Vector2i(-1, -1):
		push_error("[DungeonMapGenerator] 生成失败：没有地面格")
		return null
	return g


## 把 grid 里按【源语义】标的数字，重映射为 target 语义字典里的数字。
## 源语义取自 grid.legend（为空时回退 {"wall":0,"floor":1}）；target 优先用入参，
## 否则用 set_legend 注入的实例默认。映射后 grid.legend 指向 target，tiles 原地修改。
## 例：源 {wall:0,floor:1,water:2}，target {wall:7,floor:3,water:11}
##     → tiles [0,1,2] 变为 [7,3,11]；target 里没有的语义保持原数字。
func apply_legend(grid: DungeonGridData, target: Dictionary = {}) -> DungeonGridData:
	var target_legend: Dictionary = {}
	if target is Dictionary and target.size() > 0:
		target_legend = target.duplicate(true)
	elif _legend.size() > 0:
		target_legend = _legend.duplicate(true)
	else:
		push_error("[DungeonMapGenerator] apply_legend 需要 target：先 set_legend 或传参")
		return grid
	var source: Dictionary = grid.legend if grid.legend.size() > 0 else {"wall": TILE_WALL, "floor": TILE_FLOOR}
	# 源反向表：raw_id → semantic
	var rev: Dictionary = {}
	for k in source:
		rev[int(source[k])] = String(k)
	for i in range(grid.tiles.size()):
		var old: int = int(grid.tiles[i])
		if rev.has(old):
			var sem: String = String(rev[old])
			if target_legend.has(sem):
				grid.tiles[i] = int(target_legend[sem])
	grid.legend = target_legend
	return grid


## 泊松盘撒点（不关心撒的是什么实体）。
## rect 是世界/格坐标矩形都可以，只看两点欧氏距离；返回 Array[Vector2]。
func scatter_entities(rect: Rect2, count: int, min_dist: float) -> Array:
	return _algs.scatter_points(rect, count, min_dist)


## BFS 连通性：start 出发能否到达 targets 中的每一个。
## is_walkable 是 Callable(Vector2i) -> bool；返回可达的 target 列表。
func check_connectivity(start_cell: Vector2i, target_cells: Array, is_walkable: Callable) -> Array:
	return _algs.check_connectivity(start_cell, target_cells, is_walkable)


## AABB 碰撞：返回首个冲突矩形，无冲突返回空。
func check_overlap(new_rect: Rect2, existing_rects: Array) -> Rect2:
	return _algs.check_overlap(new_rect, existing_rects)


## 地面吸附：在 max_radius 内螺旋找最近可走格。
func snap_to_walkable(ideal_pos: Vector2i, is_walkable: Callable, max_radius: int = 5) -> Vector2i:
	return _algs.snap_to_walkable(ideal_pos, is_walkable, max_radius)


# ============================================================
# 内部：房间 + 走廊生成（简单但稳定，保证连通）
# ============================================================

func _gen_rooms(g: DungeonGridData, rng: RandomNumberGenerator, opts: Dictionary) -> Array:
	var room_count: int = int(opts.get("room_count", 5))
	var min_s: int = int(opts.get("room_min_size", 3))
	var max_s: int = int(opts.get("room_max_size", 7))
	var attempts: int = room_count * 20
	var rooms: Array = []
	var i: int = 0
	while rooms.size() < room_count and i < attempts:
		i += 1
		var rw: int = rng.randi_range(min_s, max_s)
		var rh: int = rng.randi_range(min_s, max_s)
		var rx: int = rng.randi_range(1, g.width - rw - 2)
		var ry: int = rng.randi_range(1, g.height - rh - 2)
		var nr := Rect2i(rx, ry, rw, rh)
		var ok: bool = true
		for r in rooms:
			var rr: Rect2i = r if r is Rect2i else Rect2i()
			# 留 1 格间距
			var inflated := Rect2i(rr.position - Vector2i.ONE, rr.size + Vector2i(2, 2))
			if inflated.intersects(nr):
				ok = false
				break
		if ok:
			rooms.append(nr)
	return rooms


func _carve_rooms(g: DungeonGridData, rooms: Array) -> void:
	for r in rooms:
		var rr: Rect2i = r if r is Rect2i else Rect2i()
		for y in range(rr.position.y, rr.position.y + rr.size.y):
			for x in range(rr.position.x, rr.position.x + rr.size.x):
				g.tiles[y * g.width + x] = _id_floor


func _connect_rooms(g: DungeonGridData, rooms: Array, rng: RandomNumberGenerator) -> void:
	if rooms.size() < 2:
		return
	for i in range(1, rooms.size()):
		var a: Rect2i = rooms[i - 1] if rooms[i - 1] is Rect2i else Rect2i()
		var b: Rect2i = rooms[i] if rooms[i] is Rect2i else Rect2i()
		var ax: int = a.position.x + a.size.x / 2
		var ay: int = a.position.y + a.size.y / 2
		var bx: int = b.position.x + b.size.x / 2
		var by: int = b.position.y + b.size.y / 2
		if rng.randf() < 0.5:
			_carve_h(g, ax, bx, ay)
			_carve_v(g, ay, by, bx)
		else:
			_carve_v(g, ay, by, ax)
			_carve_h(g, ax, bx, by)


func _carve_h(g: DungeonGridData, x0: int, x1: int, y: int) -> void:
	var lo: int = mini(x0, x1)
	var hi: int = maxi(x0, x1)
	for x in range(lo, hi + 1):
		g.tiles[y * g.width + x] = _id_floor


func _carve_v(g: DungeonGridData, y0: int, y1: int, x: int) -> void:
	var lo: int = mini(y0, y1)
	var hi: int = maxi(y0, y1)
	for y in range(lo, hi + 1):
		g.tiles[y * g.width + x] = _id_floor


func _first_floor(g: DungeonGridData) -> Vector2i:
	for y in range(g.height):
		for x in range(g.width):
			if int(g.tiles[y * g.width + x]) == _id_floor:
				return Vector2i(x, y)
	return Vector2i(-1, -1)
