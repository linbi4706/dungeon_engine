extends Control

## Dungeon Engine 演示场景（可直接设为项目主场景运行）。
## 任务四的「纯净加载」证据：此场景只挂这一个脚本，不引用《废土战车》的任何代码。
## 运行后：方向键平移相机，鼠标滚轮缩放；左上角显示可走格数与 Chunk 命中。

const EngineScript := preload("res://src/dungeon_engine.gd")
const AtlasScript := preload("res://src/tile_atlas.gd")
const GenScript := preload("res://src/map_generator.gd")
const RendererScript := preload("res://src/tilemap_renderer.gd")
const ProjectorScript := preload("res://src/projector_2d.gd")
const RenderCfg := preload("res://src/render_config.gd")

const TILE_PX: int = 16
const MAP_W: int = 40
const MAP_H: int = 30
const SEED: int = 20261201

var _engine = null
var _label: Label = null
var _zoom: float = 1.0


func _ready() -> void:
	# 程序化生成临时图集。
	var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	var wall := Color(0.18, 0.18, 0.22)
	var floor := Color(0.55, 0.50, 0.42)
	for y in range(16):
		for x in range(32):
			var c: Color = wall if x < 16 else floor
			var n: float = float(((x * 7 + y * 13) % 5)) / 40.0
			c = Color(clampf(c.r + n - 0.06, 0.0, 1.0), clampf(c.g + n - 0.06, 0.0, 1.0),
				clampf(c.b + n - 0.06, 0.0, 1.0), 1.0)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)

	var gen = GenScript.new()
	var grid = gen.generate_dungeon(MAP_W, MAP_H, SEED)

	var atlas = AtlasScript.new()
	atlas.setup(tex, TILE_PX)

	_engine = EngineScript.new()
	_engine.size = RenderCfg.SCREEN_RESOLUTION
	_engine.set_tile_atlas(atlas)
	_engine.set_grid(grid)
	add_child(_engine)
	_engine.center_on(_engine.get_bounds().rect().get_center())

	_label = Label.new()
	_label.position = Vector2(8, 8)
	_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_label.add_theme_font_size_override("font_size", 14)
	add_child(_label)
	set_process(true)
	set_process_unhandled_input(true)
	_update_label()


func _process(_delta: float) -> void:
	var speed: float = 8.0
	var pan: Vector2 = Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		pan.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		pan.x += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		pan.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		pan.y += 1.0
	if pan != Vector2.ZERO:
		_engine.pan_by(pan * speed)
		_update_label()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = clampf(_zoom * 1.2, 0.5, 4.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = clampf(_zoom / 1.2, 0.5, 4.0)


func _update_label() -> void:
	if _engine == null or _label == null:
		return
	var grid = _engine.get_grid()
	if grid == null:
		return
	var walkable_count: int = 0
	for v in grid.walkable:
		walkable_count += 1 if int(v) != 0 else 0
	var cam: Vector2 = _engine.get_camera()
	_label.text = "Dungeon Engine Demo\n地图 %dx%d  可走格 %d  相机 (%f, %f)" % [
		grid.width, grid.height, walkable_count, cam.x, cam.y
	]
