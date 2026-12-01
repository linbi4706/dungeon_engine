extends SceneTree

## Dungeon Engine 独立出图验证（任务四）。
##
## 这是一个**完全自包含**的 SceneTree 主脚本：不引用《废土战车》的任何代码，
## 只用 addons/ 里的脚本。它：
##   1. 程序化生成一张 2 色临时图集（墙=深灰、地面=亮灰）→ ImageTexture，证明「外部注入图集」。
##   2. 用 DungeonMapGenerator.generate_dungeon() 生成一块 40×30 的随机地图。
##   3. 用 BFS 校验生成地图的连通性（所有地面格可达）—— 失败 push_error 并退出 1。
##   4. 实例化 DungeonEngine，注入图集 + 网格，挂到 root。
##   5. 摄像机自动平移 3 个取景位（左上 / 中心 / 右下），每个位置截屏，
##      并打印 Chunk 命中数 / 纹理绘制数，证明 Chunk 视口裁剪生效。
##
## 运行（不能带 --headless，dummy 渲染 get_texture() 为 null）：
##   $env:APPDATA="<abs>/.tmp_appdata"
##   Godot --path . -s demo/demo_runner.gd

const EngineScript := preload("res://src/dungeon_engine.gd")
const AtlasScript := preload("res://src/tile_atlas.gd")
const GenScript := preload("res://src/map_generator.gd")
const RendererScript := preload("res://src/tilemap_renderer.gd")
const ProjectorScript := preload("res://src/projector_2d.gd")
const CoordsScript := preload("res://src/coords.gd")
const RenderCfg := preload("res://src/render_config.gd")

const TILE_PX: int = 16
const MAP_W: int = 40
const MAP_H: int = 30
const SEED: int = 20261201

var _engine = null
var _stage: int = 0
var _frames: int = 0
var _shots: int = 0
var _out_dir: String = "res://_dungeon_out"
var _failures: int = 0
var _cameras: Array = []


func _initialize() -> void:
	for raw in OS.get_cmdline_user_args():
		var arg: String = String(raw)
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	print("=== Dungeon Engine 独立出图验证 ===")

	# 1) 程序化生成临时图集：32x16 = 横向 2 个 tile（tile 0 墙，tile 1 地面）。
	var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	var wall := Color(0.18, 0.18, 0.22)
	var floor := Color(0.55, 0.50, 0.42)
	for y in range(16):
		for x in range(32):
			var c: Color = wall if x < 16 else floor
			# 加点噪点，让画面不那么平
			var n: float = float(((x * 7 + y * 13) % 5)) / 40.0
			c = Color(clampf(c.r + n - 0.06, 0.0, 1.0), clampf(c.g + n - 0.06, 0.0, 1.0),
				clampf(c.b + n - 0.06, 0.0, 1.0), 1.0)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	print("[demo] 程序化图集已生成：%dx%d px，%d 个 tile" % [img.get_width(), img.get_height(), img.get_width() / TILE_PX])

	# 2) 生成地牢。
	var gen = GenScript.new()
	var grid = gen.generate_dungeon(MAP_W, MAP_H, SEED, {"room_count": 6, "room_min_size": 3, "room_max_size": 8})
	if grid == null:
		push_error("[demo] generate_dungeon 失败")
		quit(1)
		return
	print("[demo] 地牢已生成：%dx%d 格（seed=%d）" % [grid.width, grid.height, SEED])

	# 3) BFS 连通性校验：所有地面格必须从第一块地面可达。
	var floor_cells: Array = []
	var first: Vector2i = Vector2i(-1, -1)
	for y in range(grid.height):
		for x in range(grid.width):
			if grid.is_walkable(Vector2i(x, y)):
				floor_cells.append(Vector2i(x, y))
				if first == Vector2i(-1, -1):
					first = Vector2i(x, y)
	var reached: Array = gen.check_connectivity(first, floor_cells, grid.walkable_callable())
	if reached.size() != floor_cells.size():
		_failures += 1
		printerr("[demo] FAIL: 连通性不足 —— 地面格 %d，可达 %d" % [floor_cells.size(), reached.size()])
	else:
		print("[demo] 连通性校验通过：%d 个地面格全部可达" % floor_cells.size())

	# 4) 实例化引擎，注入图集 + 网格。
	var atlas = AtlasScript.new()
	atlas.setup(tex, TILE_PX)
	_engine = EngineScript.new()
	_engine.size = RenderCfg.SCREEN_RESOLUTION
	_engine.set_tile_atlas(atlas)
	_engine.set_grid(grid)
	root.add_child(_engine)

	# 摄像机取 3 个取景位（用世界坐标中心点）。
	var rect: Rect2 = _engine.get_bounds().rect()
	_cameras = [
		["左上", rect.position + Vector2(60.0, 60.0)],
		["中心", rect.get_center()],
		["右下", rect.end - Vector2(60.0, 60.0)],
	]
	print("[demo] 开始出图（%d 个取景位）…" % _cameras.size())


func _process(_delta: float) -> bool:
	_frames += 1
	if _stage >= _cameras.size():
		_finish()
		return false
	if _frames == 4:
		var label: String = String((_cameras[_stage] as Array)[0])
		var cam: Vector2 = (_cameras[_stage] as Array)[1]
		_engine.set_camera(cam)
		# 打印 Chunk 裁剪性能数字（走与引擎相同的 build 路径）。
		var part: Dictionary = _renderer_stats(cam)
		print("[demo] 取景 %s：可见瓦片 %d，命中 Chunk %d 块"
			% [label, int(part["tile_count"]), int(part["chunk_count"])])
	if _frames >= 10:
		_shot("cam_%d_%s" % [_stage, String((_cameras[_stage] as Array)[0])])
		_stage += 1
		_frames = 0
	return false


func _renderer_stats(cam: Vector2) -> Dictionary:
	# 走与引擎内部相同的 build 路径，复用引擎已注入的图集与网格。
	var r = RendererScript.new()
	r.set_grid(_engine.get_grid())
	r.set_atlas(_engine.get_tile_atlas())
	return r.build(cam, ProjectorScript.default_projector, RenderCfg.SCREEN_RESOLUTION)


func _shot(name: String) -> void:
	var t: Texture2D = root.get_texture()
	if t == null:
		push_error("[demo] root.get_texture() 为 null（是不是带了 --headless？）")
		quit(1)
		return
	var img: Image = t.get_image()
	var path: String = "%s/%s.png" % [_out_dir, name]
	var err: int = img.save_png(path)
	_shots += 1
	print("[demo] %s → err=%d size=%dx%d" % [path, err, img.get_width(), img.get_height()])


func _finish() -> void:
	print("")
	if _failures == 0:
		print("DUNGEON ENGINE DEMO PASS（%d 张截图）" % _shots)
	else:
		printerr("DUNGEON ENGINE DEMO FAIL: %d checks" % _failures)
	quit(0 if _failures == 0 else 1)
