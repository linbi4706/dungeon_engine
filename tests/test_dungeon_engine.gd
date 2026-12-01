extends GutTest

## Dungeon Engine 独立单测（任务五 红线：原工程全绿，且插件自身有测试覆盖）。
## 所有 preload 都指向 res:src/，不引用 res://scripts 或 res://systems。

const CoordsScript := preload("res:src/coords.gd")
const RenderCfg := preload("res:src/render_config.gd")
const ProjectorScript := preload("res:src/projector_2d.gd")
const BoundsScript := preload("res:src/grid_bounds.gd")
const GridDataScript := preload("res:src/grid_data.gd")
const AtlasScript := preload("res:src/tile_atlas.gd")
const GenScript := preload("res:src/map_generator.gd")
const RendererScript := preload("res:src/tilemap_renderer.gd")
const EngineScript := preload("res:src/dungeon_engine.gd")
const DrawCommandScript := preload("res:src/draw_command.gd")

const EPS := 0.0001


# ── 坐标层 ────────────────────────────────────────────────────────────────

func test_coords_cell_roundtrip() -> void:
	var cell := Vector2i(3, 7)
	var center: Vector2 = CoordsScript.cell_to_world_center(cell)
	assert_almost_eq(center.x, 3.0 * 16.0 + 8.0, EPS, "格心 = cell*CELL + 半格")
	assert_eq(CoordsScript.world_to_cell(center), cell, "格心量化回同一格")


func test_coords_world_to_cell_floor_for_negatives() -> void:
	assert_eq(CoordsScript.world_to_cell(Vector2(-1.0, -1.0)), Vector2i(-1, -1), "负坐标向下取整")


func test_bounds_contains() -> void:
	var b = BoundsScript.make(10, 8)
	assert_true(b.contains_cell(Vector2i(0, 0)), "格 (0,0) 在内")
	assert_false(b.contains_cell(Vector2i(10, 0)), "格 (10,0) 越界（左闭右开）")
	assert_true(b.contains_world(Vector2(5.0, 5.0)), "世界 (5,5) 在内")
	assert_eq(b.width_cells(), 10, "宽格数 = 10")


# ── 投影层 ────────────────────────────────────────────────────────────────

func test_projector_ortho_formula() -> void:
	var p = ProjectorScript.new()
	var vp := Vector2(512, 488)
	var cam := Vector2(100.0, 200.0)
	var world := Vector2(100.0, 200.0)
	var screen: Vector2 = p.transform(world, cam, vp)
	# 相机处 → 画布中心
	assert_almost_eq(screen.x, vp.x * 0.5, EPS, "相机在画布中心 x")
	assert_almost_eq(screen.y, vp.y * 0.5, EPS, "相机在画布中心 y")


func test_projector_inverse_roundtrip() -> void:
	var p = ProjectorScript.new()
	var vp := Vector2(512, 488)
	var cam := Vector2(120.0, 340.0)
	var world := Vector2(156.0, 280.0)
	var screen: Vector2 = p.transform(world, cam, vp)
	var back: Vector2 = p.inverse(screen, cam, vp)
	assert_almost_eq(back.x, world.x, EPS, "反投影 x 一致")
	assert_almost_eq(back.y, world.y, EPS, "反投影 y 一致")


func test_projector_uniform_scaling() -> void:
	var p = ProjectorScript.new()
	var vp := Vector2(512, 488)
	var a: Vector2 = p.transform(Vector2(0, 0), Vector2.ZERO, vp)
	var b: Vector2 = p.transform(Vector2(16, 16), Vector2.ZERO, vp)
	var d: Vector2 = b - a
	assert_almost_eq(absf(d.x - d.y), 0.0, EPS, "横纵等比缩放（无错位）")


# ── 数据模型 ──────────────────────────────────────────────────────────────

func test_grid_data_from_dict_and_walkable() -> void:
	var d := {"w": 3, "h": 2, "offset_world": [0, 0], "tiles": [0, 1, 1, 0, 1, 0], "walkable": [0, 1, 1, 0, 1, 0]}
	var g = GridDataScript.from_dict(d)
	assert_true(g.is_valid(), "3x2 网格合法")
	assert_false(g.is_walkable(Vector2i(0, 0)), "(0,0) 不可走")
	assert_true(g.is_walkable(Vector2i(1, 0)), "(1,0) 可走")
	assert_false(g.is_walkable(Vector2i(3, 0)), "越界不可走")


# ── 生成算法 ──────────────────────────────────────────────────────────────

func test_generate_dungeon_valid_and_connected() -> void:
	var gen = GenScript.new()
	var g = gen.generate_dungeon(30, 24, 12345)
	assert_not_null(g, "生成不能返回 null")
	assert_true(g.is_valid(), "生成网格合法")
	assert_eq(g.tiles.size(), 30 * 24, "tiles 长度 = w*h")
	assert_eq(g.walkable.size(), 30 * 24, "walkable 长度 = w*h")
	# 连通性：所有地面格必须从第一块地面可达
	var floors: Array = []
	var first: Vector2i = Vector2i(-1, -1)
	for y in range(g.height):
		for x in range(g.width):
			if g.is_walkable(Vector2i(x, y)):
				floors.append(Vector2i(x, y))
				if first == Vector2i(-1, -1):
					first = Vector2i(x, y)
	assert_gt(floors.size(), 0, "必须有地面格")
	var reached: Array = gen.check_connectivity(first, floors, g.walkable_callable())
	assert_eq(reached.size(), floors.size(), "所有地面格连通（无死路）")


# ── Legend：语义化生成 ─────────────────────────────────────────────────────

func test_legend_set_legend_makes_wall_and_floor_use_legend_numbers() -> void:
	var gen = GenScript.new()
	gen.set_legend({"wall": 7, "floor": 3, "water": 11})
	var g = gen.generate_dungeon(20, 16, 555)
	assert_not_null(g, "带 legend 生成不能返回 null")
	var seen: Dictionary = {}
	var floor_count: int = 0
	var wall_count: int = 0
	for y in range(g.height):
		for x in range(g.width):
			var tid: int = int(g.tiles[y * g.width + x])
			seen[tid] = true
			if tid == 3:
				floor_count += 1
			elif tid == 7:
				wall_count += 1
	assert_eq(floor_count + wall_count, 20 * 16, "所有格要么是 legend[\"floor\"]=3，要么是 legend[\"wall\"]=7")
	assert_gt(floor_count, 0, "必须出现 legend[\"floor\"] 对应的数字 3，而不是硬编码的 1")
	assert_gt(wall_count, 0, "必须出现 legend[\"wall\"] 对应的数字 7，而不是硬编码的 0")
	# 关键断言：绝不能出现内置硬编码数字 0 或 1
	assert_false(seen.has(0), "网格里不应出现硬编码的 wall=0")
	assert_false(seen.has(1), "网格里不应出现硬编码的 floor=1")
	assert_eq(int(g.legend["wall"]), 7, "产出 grid.legend 记录 wall=7")
	assert_eq(int(g.legend["floor"]), 3, "产出 grid.legend 记录 floor=3")
	assert_eq(int(g.legend["water"]), 11, "产出 grid.legend 记录 water=11（非生成语义也随字典带回）")
	# 消费端按语义取数字：放「水」时取 legend["water"]，而不是写死的 11
	var water_id: int = int(g.legend["water"])
	var last: int = g.width * g.height - 1
	g.tiles[last] = water_id
	g.walkable[last] = 0   # 水不可走（与语义一致）
	assert_eq(int(g.tiles[last]), 11, "按 legend[\"water\"] 取到的数字 = 11")
	# walkable 只落在 floor 数字上
	for y in range(g.height):
		for x in range(g.width):
			var tid2: int = int(g.tiles[y * g.width + x])
			if tid2 == 3:
				assert_eq(int(g.walkable[y * g.width + x]), 1, "floor 格应可走")
			else:
				assert_eq(int(g.walkable[y * g.width + x]), 0, "非 floor 格应不可走")


func test_legend_generate_dungeon_per_call_param_overrides_instance() -> void:
	var gen = GenScript.new()
	gen.set_legend({"wall": 7, "floor": 3})
	# 单次调用传入新 legend，应覆盖实例默认
	var g = gen.generate_dungeon(16, 16, 42, {}, {"wall": 99, "floor": 88})
	assert_not_null(g, "带参 legend 生成不能返回 null")
	var seen: Dictionary = {}
	for y in range(g.height):
		for x in range(g.width):
			seen[int(g.tiles[y * g.width + x])] = true
	assert_false(seen.has(7), "单次调用的 wall=99 应覆盖实例默认的 wall=7")
	assert_false(seen.has(3), "单次调用的 floor=88 应覆盖实例默认的 floor=3")
	assert_true(seen.has(99), "应出现传参的 wall=99")
	assert_true(seen.has(88), "应出现传参的 floor=88")


func test_legend_apply_legend_remaps_raw_numbers() -> void:
	var gen = GenScript.new()
	# 先用默认语义 {wall:0, floor:1} 生成，再重映射到 {wall:7, floor:3, water:11}
	var g = gen.generate_dungeon(16, 12, 7)
	# 手动塞一个 water 格（数字 2 属于源语义里没有的，apply 时保持不动）
	g.legend = {"wall": 0, "floor": 1}
	g.tiles[0] = 2
	gen.apply_legend(g, {"wall": 7, "floor": 3, "water": 11})
	assert_eq(int(g.tiles[0]), 2, "源 legend 里没有的语义（2）保持原数字不映射")
	assert_eq(int(g.legend["wall"]), 7, "重映射后 grid.legend 指向 target")
	assert_eq(int(g.legend["floor"]), 3, "重映射后 grid.legend 指向 target floor")
	var has_old_zero: bool = false
	var has_old_one: bool = false
	for y in range(g.height):
		for x in range(g.width):
			var tid: int = int(g.tiles[y * g.width + x])
			if tid == 0:
				has_old_zero = true
			if tid == 1:
				has_old_one = true
	assert_false(has_old_zero, "旧 wall=0 应全部重映射为 7")
	assert_false(has_old_one, "旧 floor=1 应全部重映射为 3")


func test_legend_griddata_roundtrip_preserves_legend() -> void:
	var g = GridDataScript.new()
	g.width = 2
	g.height = 2
	g.tiles = [0, 1, 1, 0]
	g.walkable = [0, 1, 1, 0]
	g.legend = {"wall": 0, "floor": 1, "water": 2}
	var d: Dictionary = g.to_dict()
	assert_eq(int(d["legend"]["water"]), 2, "to_dict 保留 legend")
	var g2 = GridDataScript.from_dict(d)
	assert_eq(int(g2.legend["water"]), 2, "from_dict 还原 legend")
	assert_eq(g2.tiles.size(), 4, "from_dict 还原 tiles")


func test_generate_dungeon_rejects_tiny() -> void:
	var gen = GenScript.new()
	assert_null(gen.generate_dungeon(2, 2, 1), "2x2 太小应失败")
	assert_push_error_count(1, "拒绝小地图必须报一条 push_error（预期内错误）")


func test_scatter_entities_min_dist() -> void:
	var gen = GenScript.new()
	var pts: Array = gen.scatter_entities(Rect2(0, 0, 100, 100), 20, 10.0)
	assert_gt(pts.size(), 1, "应撒出多个点")
	for i in range(pts.size()):
		for j in range(i + 1, pts.size()):
			var a: Vector2 = pts[i] if pts[i] is Vector2 else Vector2.ZERO
			var b: Vector2 = pts[j] if pts[j] is Vector2 else Vector2.ZERO
			assert_true(a.distance_to(b) >= 10.0 - 0.001,
				"点间距离 >= min_dist（i=%d j=%d d=%.2f）" % [i, j, a.distance_to(b)])
	assert_push_error_count(0, "正常撒点不得报错")


func test_scatter_overflow_fails_gracefully() -> void:
	var gen = GenScript.new()
	# 10x10 区域放 30 个 min_dist=10 的点 → 放不下
	var pts: Array = gen.scatter_entities(Rect2(0, 0, 10, 10), 30, 10.0)
	assert_lt(pts.size(), 30, "空间不足时不会放满 30 个")
	assert_push_error_count(1, "空间不足必须报一条 FATAL push_error（预期内错误）")


func test_check_overlap() -> void:
	var gen = GenScript.new()
	var existing: Array = [Rect2(0, 0, 10, 10), Rect2(20, 20, 5, 5)]
	var conflict: Rect2 = gen.check_overlap(Rect2(5, 5, 4, 4), existing)
	assert_false(conflict == Rect2(), "应检测到重叠")
	var none: Rect2 = gen.check_overlap(Rect2(100, 100, 4, 4), existing)
	assert_true(none == Rect2(), "无重叠返回空 Rect2")


# ── 渲染 / Chunk 裁剪 ─────────────────────────────────────────────────────

func _make_test_atlas():
	var a = AtlasScript.new()
	var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(32):
			img.set_pixel(x, y, Color(1, 1, 1, 1) if x < 16 else Color(0.5, 0.5, 0.5, 1.0))
	a.setup(ImageTexture.create_from_image(img), 16)
	return a


func test_renderer_build_produces_tiles_and_chunks() -> void:
	var gen = GenScript.new()
	var g = gen.generate_dungeon(40, 30, 777)
	var r = RendererScript.new()
	r.set_grid(g)
	r.set_atlas(_make_test_atlas())
	var p = ProjectorScript.new()
	var vp := RenderCfg.SCREEN_RESOLUTION
	var part: Dictionary = r.build(g.world_rect().get_center(), p, vp)
	assert_gt(int(part["tile_count"]), 0, "中心视角必须有瓦片被画")
	assert_gt(int(part["chunk_count"]), 0, "中心视角必须命中 Chunk")


func test_renderer_culling_offscreen_zero() -> void:
	var gen = GenScript.new()
	var g = gen.generate_dungeon(40, 30, 777)
	var r = RendererScript.new()
	r.set_grid(g)
	r.set_atlas(_make_test_atlas())
	var p = ProjectorScript.new()
	var vp := RenderCfg.SCREEN_RESOLUTION
	# 把相机放到离地图很远的地方 → 零瓦片
	var far := Vector2(1_000_000.0, 1_000_000.0)
	var part: Dictionary = r.build(far, p, vp)
	assert_eq(int(part["tile_count"]), 0, "屏外视角瓦片数 = 0（Chunk 裁剪生效）")


func test_renderer_draw_count_bounded_by_viewport() -> void:
	var gen = GenScript.new()
	var g = gen.generate_dungeon(200, 200, 42)  # 大地图
	var r = RendererScript.new()
	r.set_grid(g)
	r.set_atlas(_make_test_atlas())
	var p = ProjectorScript.new()
	var vp := RenderCfg.SCREEN_RESOLUTION
	var cell_px: float = p.length_to_px(16.0)
	# 视口预算：每维可见格数上限 = ceil(视口/格屏宽) + 2（左右各可能有半格）。
	var budget: int = (int(ceil(vp.x / cell_px)) + 2) * (int(ceil(vp.y / cell_px)) + 2)
	var part: Dictionary = r.build(Vector2(1600.0, 1600.0), p, vp)
	var n: int = int(part["tile_count"])
	assert_true(n <= budget, "200x200 地图中心视角瓦片数 %d <= 视口预算 %d（不随地图尺寸增长）" % [n, budget])
	# 关键断言：远小于地图总格数（40000），证明 Chunk 裁剪生效。
	assert_lt(n, 400, "瓦片数 %d 远小于地图 40000 格（视口裁剪生效）" % n)


# ── 引擎主节点 ────────────────────────────────────────────────────────────

func test_engine_isolated_render_no_errors() -> void:
	var engine = EngineScript.new()
	add_child_autofree(engine)
	engine.size = RenderCfg.SCREEN_RESOLUTION
	engine.set_tile_atlas(_make_test_atlas())
	var gen = GenScript.new()
	var g = gen.generate_dungeon(20, 15, 9)
	engine.set_grid(g)
	assert_not_null(engine.get_grid(), "引擎持有网格")
	assert_not_null(engine.get_bounds(), "引擎持有边界")
	# 触发一次重绘不崩
	engine.center_on(Vector2(100.0, 100.0))
	var cam: Vector2 = engine.get_camera()
	assert_true(cam.x > 0.0, "相机已定位")


func test_engine_walkable_query() -> void:
	var engine = EngineScript.new()
	add_child_autofree(engine)
	# 手搓一个 2x2：地面在 (1,1)
	var g = GridDataScript.new()
	g.width = 2
	g.height = 2
	g.tiles = [0, 0, 0, 1]
	g.walkable = [0, 0, 0, 1]
	engine.set_grid(g)
	assert_false(engine.is_walkable(Vector2i(0, 0)), "(0,0) 不可走")
	assert_true(engine.is_walkable(Vector2i(1, 1)), "(1,1) 可走")
