extends RefCounted
class_name DungeonTileAtlas

## 图集切片来源（外部注入，替代原工程硬编码的 MmTileset / tileset_global.json）。
##
## 最简模型：一张 atlas 纹理是 N×M 个 tile_px 的小块，tile_id 按行优先 = (col, row)，
## col = tile_id % cols，row = tile_id / cols，cols = texture.width / tile_px。
## 非平凡布局可用 set_atlas_map({tile_id: [col, row]}) 覆盖。
##
## 用法：
##   var atlas := DungeonTileAtlas.new()
##   atlas.setup_from_path("res://path/to/atlas.png", 16)   # 或 setup(tex, 16)
##   renderer.tile_atlas = atlas

var texture: Texture2D = null
var tile_px: int = 16
var _cols: int = 0
var _overrides: Dictionary = {}    # tile_id:int -> Vector2i(col,row)


## 直接用已加载的纹理初始化。
func setup(tex: Texture2D, px: int) -> void:
	texture = tex
	tile_px = px
	_recompute_cols()


## 从资源路径加载纹理初始化（res:// 或 user:// 或绝对路径）。
func setup_from_path(path: String, px: int) -> bool:
	texture = load(path)
	if texture == null:
		push_error("[DungeonTileAtlas] 无法加载纹理：%s" % path)
		return false
	tile_px = px
	_recompute_cols()
	return true


func _recompute_cols() -> void:
	_cols = 0
	if texture != null and tile_px > 0:
		_cols = texture.get_width() / tile_px


## 覆盖某 tile_id 的切片位置（用于非行优先布局）。
func set_atlas_map(map: Dictionary) -> void:
	_overrides = {}
	for k in map.keys():
		var v = map[k]
		if v is Array and (v as Array).size() >= 2:
			_overrides[int(k)] = Vector2i(int((v as Array)[0]), int((v as Array)[1]))


func is_ready() -> bool:
	return texture != null and tile_px > 0


func cols() -> int:
	return _cols


## tile_id → 图集里的像素矩形（左上 + tile_px 见方）。
func atlas_rect_for(tile_id: int) -> Rect2:
	var cell: Vector2i
	if _overrides.has(tile_id):
		cell = _overrides[tile_id]
	else:
		var c: int = _cols if _cols > 0 else 1
		cell = Vector2i(tile_id % c, tile_id / c)
	return Rect2(float(cell.x) * float(tile_px), float(cell.y) * float(tile_px),
		float(tile_px), float(tile_px))
