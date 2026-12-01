extends RefCounted
class_name DungeonGridBounds

## 地图世界边界（替代原工程写死的 4096×4096 / WORLD_BOUNDS）。
## 在 DungeonEngine 初始化时传入；坐标换算、相机 clamp、生成算法都只认这里，
## 插件对地图总尺寸没有任何硬编码假设。
##
## 语义：世界坐标落在 [origin, origin + size) 内（左闭右开，与 Rect2.has_point 一致）。
## 通常 origin = Vector2.ZERO，size = Vector2(width, height) * DungeonCoords.CELL。

var origin: Vector2 = Vector2.ZERO
var size: Vector2 = Vector2.ZERO


static func make(width_cells: int, height_cells: int, origin_world: Vector2 = Vector2.ZERO) -> DungeonGridBounds:
	var b := DungeonGridBounds.new()
	b.origin = origin_world
	b.size = Vector2(float(width_cells) * float(DungeonCoords.CELL),
		float(height_cells) * float(DungeonCoords.CELL))
	return b


func rect() -> Rect2:
	return Rect2(origin, size)


## 世界坐标是否在边界内（左闭右开）。
func contains_world(world: Vector2) -> bool:
	if size.x <= 0.0 or size.y <= 0.0:
		return false
	return rect().has_point(world)


## 格坐标是否在边界内（基于 [0, width_cells) × [0, height_cells)）。
func contains_cell(cell: Vector2i) -> bool:
	var cw: int = int(roundf(size.x / float(DungeonCoords.CELL)))
	var ch: int = int(roundf(size.y / float(DungeonCoords.CELL)))
	return cell.x >= 0 and cell.y >= 0 and cell.x < cw and cell.y < ch


## 相机位置 clamp 到边界内（让相机中心不越界太远）。
func clamp_camera(cam: Vector2) -> Vector2:
	return Vector2(clampf(cam.x, origin.x, origin.x + size.x),
		clampf(cam.y, origin.y, origin.y + size.y))


func width_cells() -> int:
	return int(roundf(size.x / float(DungeonCoords.CELL)))


func height_cells() -> int:
	return int(roundf(size.y / float(DungeonCoords.CELL)))
