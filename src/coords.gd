extends RefCounted
class_name DungeonCoords

## 坐标换算的**唯一入口**（从废土战车 systems/world/coords.gd 复制改造）。
##
## 三种坐标系：
##   - 世界坐标 world：float Vector2，单位 = 世界单位，全域落在 GridBounds 内；
##   - 格坐标 cell：Vector2i，单位 = 格（1 格 = CELL 世界单位）；
##   - 局部格：世界坐标先减网格 offset 再取格。
##
## 本文件之外出现 `* CELL` / `+ HALF_CELL` / `floor(p / CELL)` 都属于缺陷。
## 与原 MapCoords 的区别：CELL 仍为 16（世界单位/格的铁律），但**不再绑定 4096×4096**，
## 世界边界由 DungeonGridBounds 在初始化时注入。

## 格边长（contract：1 tile = 16 世界单位，铁律，不许改）。
const CELL: int = 16
## 半格（格心偏移）。只在这里出现。
const HALF_CELL: float = 8.0


## 世界坐标 → 格坐标（向下取整；负坐标同样向下取整）。
static func world_to_cell(world: Vector2) -> Vector2i:
	return Vector2i(int(floorf(world.x / float(CELL))), int(floorf(world.y / float(CELL))))


## 格坐标 → 格心世界坐标（不含 offset）。
static func cell_to_world_center(cell: Vector2i) -> Vector2:
	return Vector2(float(cell.x) * float(CELL) + HALF_CELL,
		float(cell.y) * float(CELL) + HALF_CELL)


## 格坐标 → 格左上角世界坐标（不含 offset）。
static func cell_to_world_origin(cell: Vector2i) -> Vector2:
	return Vector2(float(cell.x) * float(CELL), float(cell.y) * float(CELL))


## 世界坐标 → 局部格（先减 offset_world）。
static func local_world_to_cell(offset_world: Vector2, world: Vector2) -> Vector2i:
	return world_to_cell(world - offset_world)


## 局部格 → 世界坐标（格左上角 + offset）。
static func local_cell_to_world(offset_world: Vector2, cell: Vector2i) -> Vector2:
	return cell_to_world_origin(cell) + offset_world


## 局部格 → 世界格心坐标（offset + cell*CELL + 半格）。
static func local_cell_to_world_center(offset_world: Vector2, cell: Vector2i) -> Vector2:
	return cell_to_world_center(cell) + offset_world


## 格是否在 [0, size_cell) 内。
static func cell_in_bounds(cell: Vector2i, size_cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size_cell.x and cell.y < size_cell.y


## 世界坐标是否落在世界矩形内（左闭右开）。
static func world_in_rect(world: Vector2, rect_world: Rect2) -> bool:
	if rect_world.size.x <= 0.0 or rect_world.size.y <= 0.0:
		return false
	return rect_world.has_point(world)


## 两个世界坐标是否落在同一格。
static func is_same_cell(a: Vector2, b: Vector2) -> bool:
	return world_to_cell(a) == world_to_cell(b)


## 世界坐标量化到所在格心（返回格坐标）。
static func quantize_world(world: Vector2) -> Vector2i:
	return world_to_cell(world)
