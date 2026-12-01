extends RefCounted
class_name DungeonGridData

## 单张网格地图的数据模型（替代原工程 data/world/mm_tile_grids.json 的内联字典）。
## 由外部注入：从 JSON / 字典构造，或由 generate_dungeon() 产出。
## 引擎只负责渲染格子 + 提供 walkable 判定，不关心格子内容是什么游戏实体。
##
## 字段语义：
##   grid_id       : 字符串 id（调试用，可空）
##   width/height  : 格数
##   offset_world  : 网格左上角在世界坐标里的位置（单图通常 Vector2.ZERO）
##   tiles         : 一维平铺数组，长度 = width*height，元素 = tile_id（int）
##   walkable      : 一维平铺数组，长度 = width*height，元素 = 0/1（1 可走）
## tiles 与 walkable 解耦：同一个 tile_id 可以在不同地图里有不同可走性，由数据决定。

var grid_id: String = ""
var width: int = 0
var height: int = 0
var offset_world: Vector2 = Vector2.ZERO
var tiles: Array = []        # Array[int]
var walkable: Array = []     # Array[int] 0/1
## 语义字典（可选）：语义名 → tile_id，如 {"wall":0, "floor":1, "water":2}。
## 引擎渲染只看 tiles 里的数字；legend 仅供 Agent 把数字翻译回语义，或用于 apply_legend 重映射。
var legend: Dictionary = {}


## 从字典构造（兼容原工程 mm_tile_grids.json 的 region 结构）。
## 期望：{w, h, offset_world:[x,y], tiles:[...], walkable:[...]}
static func from_dict(d: Dictionary) -> DungeonGridData:
	var g := DungeonGridData.new()
	if not (d is Dictionary):
		return g
	g.width = int(d.get("w", d.get("width", 0)))
	g.height = int(d.get("h", d.get("height", 0)))
	var off = d.get("offset_world", [0, 0])
	if off is Array and (off as Array).size() >= 2:
		g.offset_world = Vector2(float((off as Array)[0]), float((off as Array)[1]))
	var t = d.get("tiles", [])
	g.tiles = (t as Array).duplicate() if t is Array else []
	var w = d.get("walkable", [])
	g.walkable = (w as Array).duplicate() if w is Array else []
	var lg = d.get("legend", {})
	g.legend = (lg as Dictionary).duplicate(true) if lg is Dictionary else {}
	return g


func to_dict() -> Dictionary:
	return {
		"grid_id": grid_id,
		"w": width,
		"h": height,
		"offset_world": [offset_world.x, offset_world.y],
		"tiles": tiles.duplicate(),
		"walkable": walkable.duplicate(),
		"legend": legend.duplicate(true),
	}


func is_valid() -> bool:
	return width > 0 and height > 0 and tiles.size() == width * height


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func tile_at(cell: Vector2i) -> int:
	if not in_bounds(cell):
		return -1
	return int(tiles[cell.y * width + cell.x])


func is_walkable(cell: Vector2i) -> bool:
	if not in_bounds(cell):
		return false
	return int(walkable[cell.y * width + cell.x]) != 0


func origin() -> Vector2:
	return offset_world


func size_cells() -> Vector2i:
	return Vector2i(width, height)


## 网格在世界坐标里的矩形（左闭右开）。
func world_rect() -> Rect2:
	var c: float = float(DungeonCoords.CELL)
	return Rect2(offset_world, Vector2(float(width) * c, float(height) * c))


## 可走判定的闭包（喂给 check_connectivity / snap_to_walkable）。
func walkable_callable() -> Callable:
	return Callable(self, "_is_walkable_cb")


func _is_walkable_cb(cell: Vector2i) -> bool:
	return is_walkable(cell)
