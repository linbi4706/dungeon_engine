extends RefCounted
class_name DungeonTilemapRenderer

## 通用网格瓦片渲染器（合并原工程 worldmap / town / interior 三套渲染逻辑）。
##
## 不再区分地图类型——只管「一张网格 + 一张图集」。外部注入：
##   - grid        : DungeonGridData（或可被 from_dict 解析的字典）
##   - atlas       : DungeonTileAtlas（纹理 + 切片）
## 职责：Chunk 粗裁剪 → 可视格细裁剪 → 产 DungeonDrawCommand（不自己画）。
## 真正的投影/绘制在 DungeonProjector2D.draw_commands()；本类不认识屏幕像素。
##
## 性能铁律（与原 GridRenderCore 一致，不许退化）：
##   ① 先按 CHUNK_CELLS×CHUNK_CELLS 做包围盒碰撞，屏外整块跳过；
##   ② 块内夹到可视格区间，绝不扫整张网格；
##   ③ 单帧 TILE 指令数只与视口大小有关，与网格总尺寸无关。

const CoordsScript := preload("res://src/coords.gd")
const DrawCommandScript := preload("res://src/draw_command.gd")
const GridDataScript := preload("res://src/grid_data.gd")

## Chunk 边长（格）。与图块尺寸无关，纯遍历粒度。
const CHUNK_CELLS: int = 16

var grid: DungeonGridData = null
var atlas = null  # DungeonTileAtlas（实例类型不写 class_name 以兼容外部注入）


func set_grid(g) -> void:
	if g is DungeonGridData:
		grid = g
	elif g is Dictionary:
		grid = GridDataScript.from_dict(g)
	else:
		push_error("[DungeonTilemapRenderer] set_grid 只接受 DungeonGridData 或 Dictionary")


func set_atlas(a) -> void:
	atlas = a


func is_ready() -> bool:
	return grid != null and grid.is_valid() and atlas != null and atlas.is_ready()


## 产 DrawCommand（不绘制）。返回 {commands: Array, tile_count: int, chunk_count: int}。
func build(cam: Vector2, projector, vp_size: Vector2) -> Dictionary:
	var out: Dictionary = {"commands": [], "tile_count": 0, "chunk_count": 0}
	if not is_ready() or projector == null:
		return out
	var w: int = grid.width
	var h: int = grid.height
	var origin: Vector2 = grid.offset_world
	var c: float = float(CoordsScript.CELL)
	var view: Rect2 = projector.visible_world_rect(cam, vp_size)
	var full := Rect2(origin, Vector2(float(w) * c, float(h) * c))
	if not view.intersects(full):
		return out
	var chunks: Rect2i = _visible_chunks(view, origin, w, h, c)
	if chunks.size.x <= 0 or chunks.size.y <= 0:
		return out
	var tiles: Array = grid.tiles
	var cmds: Array = []
	var tile_count: int = 0
	var chunk_count: int = 0
	var tile_px: int = atlas.tile_px
	for chy in range(chunks.position.y, chunks.end.y):
		for chx in range(chunks.position.x, chunks.end.x):
			chunk_count += 1
			var gx0: int = chx * CHUNK_CELLS
			var gy0: int = chy * CHUNK_CELLS
			var gx1: int = mini(gx0 + CHUNK_CELLS, w)
			var gy1: int = mini(gy0 + CHUNK_CELLS, h)
			# 块内再夹到可视格（左闭右开）
			var vx0: int = clampi(int(floor((view.position.x - origin.x) / c)), gx0, gx1)
			var vy0: int = clampi(int(floor((view.position.y - origin.y) / c)), gy0, gy1)
			var vx1: int = clampi(int(ceil((view.end.x - origin.x) / c)), gx0, gx1)
			var vy1: int = clampi(int(ceil((view.end.y - origin.y) / c)), gy0, gy1)
			for cy in range(vy0, vy1):
				for cx in range(vx0, vx1):
					var idx: int = cy * w + cx
					if idx < 0 or idx >= tiles.size():
						continue
					var tid: int = int(tiles[idx])
					if tid < 0:
						continue
					var world_tl := Vector2(origin.x + float(cx) * c, origin.y + float(cy) * c)
					var atlas_rect: Rect2 = atlas.atlas_rect_for(tid)
					cmds.append(DrawCommandScript.tile(atlas.texture, world_tl, c, atlas_rect, grid.grid_id))
					tile_count += 1
	out["commands"] = cmds
	out["tile_count"] = tile_count
	out["chunk_count"] = chunk_count
	return out


## 兼容旧接口：直接画（内部 = build + projector.draw_commands）。
func draw(canvas: CanvasItem, cam: Vector2, projector, vp_size: Vector2) -> int:
	if projector == null:
		return 0
	var part: Dictionary = build(cam, projector, vp_size)
	if canvas == null:
		return int(part["tile_count"])
	return projector.draw_commands(canvas, part["commands"], cam, vp_size)


func _visible_chunks(view: Rect2, origin: Vector2, w: int, h: int, c: float) -> Rect2i:
	var chunk_world: float = float(CHUNK_CELLS) * c
	var cx0: int = clampi(int(floor((view.position.x - origin.x) / chunk_world)), 0,
		maxi(0, (w - 1) / CHUNK_CELLS))
	var cy0: int = clampi(int(floor((view.position.y - origin.y) / chunk_world)), 0,
		maxi(0, (h - 1) / CHUNK_CELLS))
	var cx1: int = clampi(int(floor((view.end.x - origin.x) / chunk_world)), 0,
		maxi(0, (w - 1) / CHUNK_CELLS))
	var cy1: int = clampi(int(floor((view.end.y - origin.y) / chunk_world)), 0,
		maxi(0, (h - 1) / CHUNK_CELLS))
	return Rect2i(cx0, cy0, cx1 - cx0 + 1, cy1 - cy0 + 1)
