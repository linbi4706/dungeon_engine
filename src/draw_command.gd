extends RefCounted
class_name DungeonDrawCommand

## 绘制指令（从废土战车 scripts/ui/renderers/draw_command.gd 复制改造）。
##
## 铁律：Renderer 不许调用任何 draw_* API，只描述「要画什么」：
## 纹理 + 世界坐标 + 世界尺寸 + 素材切片 → 丢给 DungeonProjector2D 去执行真正的投影与绘制。
## 未来换 2.5D：只写一个 projector 子类覆盖 transform()，渲染器一行不用改。
## 世界坐标系里只有 world_pos / world_size；素材像素只在 atlas_rect 里出现。

enum Kind {
	TILE = 0,     ## 图块：atlas_rect 从图集切，按 world_size 铺到世界矩形
	SPRITE = 1,   ## 精灵：整张纹理（或切片）缩放贴到世界矩形，可中心锚点
	RECT = 2,     ## 纯色矩形（底色/氛围叠色/高亮）
	LINE = 3,     ## 线段
	CIRCLE = 4,   ## 实心圆
	ARC = 5,      ## 圆弧（描边圈）
	POLY = 6,     ## 多边形
	TEXT = 7,     ## 文字（字号是 UI 像素，不随世界缩放）
}

var kind: int = Kind.TILE
var texture: Texture2D = null
## 世界坐标：默认矩形左上角；centered=true 时是中心点。
var world_pos: Vector2 = Vector2.ZERO
## 世界尺寸。LINE 用 position/end_pos；CIRCLE/ARC 用 x 当半径。
var world_size: Vector2 = Vector2.ZERO
## 素材像素切片（TILE/SPRITE 用）。
var atlas_rect: Rect2 = Rect2()
var color: Color = Color.WHITE
var centered: bool = false
var line_width: float = 0.0
var points: PackedVector2Array = PackedVector2Array()
var text: String = ""
var font_size: int = 11
var align_center: bool = true
var tag: String = ""
var flip_h: bool = false


## 图块：从图集切 atlas，铺满从 world_pos 起、边长 tile_world_size 的世界方块。
static func tile(tex: Texture2D, world_pos: Vector2, tile_world_size: float,
		atlas: Rect2, tag: String = "") -> DungeonDrawCommand:
	var c := DungeonDrawCommand.new()
	c.kind = Kind.TILE
	c.texture = tex
	c.world_pos = world_pos
	c.world_size = Vector2(tile_world_size, tile_world_size)
	c.atlas_rect = atlas
	c.tag = tag
	return c


## 纯色矩形。
static func rect(world_pos: Vector2, world_size: Vector2, color: Color, tag: String = "") -> DungeonDrawCommand:
	var c := DungeonDrawCommand.new()
	c.kind = Kind.RECT
	c.world_pos = world_pos
	c.world_size = world_size
	c.color = color
	c.tag = tag
	return c


## 居中实心圆。
static func circle(world_center: Vector2, world_radius: float, color: Color, tag: String = "") -> DungeonDrawCommand:
	var c := DungeonDrawCommand.new()
	c.kind = Kind.CIRCLE
	c.world_pos = world_center
	c.world_size = Vector2(world_radius, world_radius)
	c.color = color
	c.centered = true
	c.tag = tag
	return c


## 居中圆弧（描边）。
static func arc(world_center: Vector2, world_radius: float, width_world: float,
		color: Color, tag: String = "") -> DungeonDrawCommand:
	var c := DungeonDrawCommand.new()
	c.kind = Kind.ARC
	c.world_pos = world_center
	c.world_size = Vector2(world_radius, world_radius)
	c.line_width = width_world
	c.color = color
	c.centered = true
	c.tag = tag
	return c


## 线段。
static func line(from_world: Vector2, to_world: Vector2, width_world: float,
		color: Color, tag: String = "") -> DungeonDrawCommand:
	var c := DungeonDrawCommand.new()
	c.kind = Kind.LINE
	c.world_pos = from_world
	c.world_size = to_world
	c.line_width = width_world
	c.color = color
	c.tag = tag
	return c


## 多边形（顶点已是世界坐标）。
static func poly(world_points: PackedVector2Array, color: Color, tag: String = "") -> DungeonDrawCommand:
	var c := DungeonDrawCommand.new()
	c.kind = Kind.POLY
	c.points = world_points
	c.color = color
	c.tag = tag
	return c


## 文字（world_pos = 锚点；字号是 UI 像素）。
static func text_at(world_pos: Vector2, body: String, font_size_px: int, color: Color,
		center: bool = true, tag: String = "") -> DungeonDrawCommand:
	var c := DungeonDrawCommand.new()
	c.kind = Kind.TEXT
	c.world_pos = world_pos
	c.text = body
	c.font_size = font_size_px
	c.color = color
	c.align_center = center
	c.tag = tag
	return c


## 精灵。
static func sprite(tex: Texture2D, world_rect_or_center: Vector2, world_size: Vector2,
		centered: bool = false, flip_h: bool = false, tag: String = "") -> DungeonDrawCommand:
	var c := DungeonDrawCommand.new()
	c.kind = Kind.SPRITE
	c.texture = tex
	c.world_pos = world_rect_or_center
	c.world_size = world_size
	c.centered = centered
	c.flip_h = flip_h
	c.tag = tag
	return c
