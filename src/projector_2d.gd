extends RefCounted
class_name DungeonProjector2D

## 世界 → 画布的投影器（从废土战车 scripts/ui/projector_2d.gd 复制改造）。
##
## 调用约定不变：projector.transform(world, cam, canvas_size) 返回相对画布左上角的屏幕像素。
## 当前 = 标准 2D 正交俯视：屏幕 = 画布中心 + (世界 − 相机) × units_to_px()。
##
## 未来 2.5D：新写 /projector_iso.gd extends DungeonProjector2D，
## 只覆盖 transform()（及派生量），渲染层只换实例、不改一行绘制代码。
## 反投影（点击取格）与视口裁剪同样只走本类。

const RenderCfg := preload("res:///src/render_config.gd")
const DrawCommandScript := preload("res:///src/draw_command.gd")


## 世界坐标 → 画布像素坐标（相对画布左上角）。
func transform(world_pos: Vector2, cam: Vector2, canvas_size: Vector2) -> Vector2:
	return RenderCfg.screen_transform(world_pos, cam, canvas_size)


## 画布像素坐标 → 世界坐标（transform 的逆运算）。
func inverse(screen_pos: Vector2, cam: Vector2, canvas_size: Vector2) -> Vector2:
	return RenderCfg.world_from_screen(screen_pos, cam, canvas_size)


## 世界长度 → 画布像素长度。
func length_to_px(world_len: float) -> float:
	return RenderCfg.world_to_screen_length(world_len)


## 素材像素 → 画布像素。
func sprite_px_to_screen_px() -> float:
	return RenderCfg.sprite_px_to_screen_px()


## 相机居中于 cam 时屏幕上可见的世界矩形（视口裁剪）。
func visible_world_rect(cam: Vector2, canvas_size: Vector2) -> Rect2:
	return RenderCfg.visible_world_rect(cam, canvas_size)


## 投影器名字（调试用）。
func id() -> StringName:
	return &"ortho2d"


## ── DrawCommand 执行器 ──────────────────────────────────────────────────
## 渲染器只产 DungeonDrawCommand（世界坐标 + 世界尺寸 + 素材切片），
## 由本函数统一投影成屏幕像素再下单。换 2.5D 只需覆盖 transform()。
## 返回本帧实际下发的「纹理绘制」次数。
func draw_commands(canvas: CanvasItem, commands: Array, cam: Vector2,
		canvas_size: Vector2, font: Font = null) -> int:
	var tex_draws: int = 0
	for raw in commands:
		var c := raw as DungeonDrawCommand
		if c == null:
			continue
		match c.kind:
			DrawCommandScript.Kind.TILE, DrawCommandScript.Kind.SPRITE:
				var tl: Vector2 = transform(c.world_pos, cam, canvas_size)
				var sz: Vector2 = Vector2(length_to_px(c.world_size.x), length_to_px(c.world_size.y))
				var dst := Rect2(tl, sz)
				if dst.position.x >= canvas_size.x or dst.position.y >= canvas_size.y \
						or dst.end.x <= 0.0 or dst.end.y <= 0.0:
					continue
				if c.texture == null:
					continue
				if c.kind == DrawCommandScript.Kind.TILE:
					canvas.draw_texture_rect_region(c.texture, dst, c.atlas_rect, c.color)
				else:
					var u := Rect2(dst)
					if c.flip_h:
						u = Rect2(Vector2(dst.position.x + dst.size.x, dst.position.y),
							Vector2(-dst.size.x, dst.size.y))
					if c.atlas_rect.size.x > 0.0 and c.atlas_rect.size.y > 0.0:
						canvas.draw_texture_rect_region(c.texture, u, c.atlas_rect, c.color)
					else:
						canvas.draw_texture_rect(c.texture, u, false, c.color)
				tex_draws += 1
			DrawCommandScript.Kind.RECT:
				var rtl: Vector2 = transform(c.world_pos, cam, canvas_size)
				canvas.draw_rect(Rect2(rtl, Vector2(length_to_px(c.world_size.x),
					length_to_px(c.world_size.y))), c.color)
			DrawCommandScript.Kind.LINE:
				canvas.draw_line(transform(c.world_pos, cam, canvas_size),
					transform(c.world_size, cam, canvas_size), c.color,
					maxf(length_to_px(c.line_width), 1.0))
			DrawCommandScript.Kind.CIRCLE:
				canvas.draw_circle(transform(c.world_pos, cam, canvas_size),
					length_to_px(c.world_size.x), c.color)
			DrawCommandScript.Kind.ARC:
				canvas.draw_arc(transform(c.world_pos, cam, canvas_size),
					length_to_px(c.world_size.x), 0.0, TAU, 28, c.color,
					maxf(length_to_px(c.line_width), 1.0))
			DrawCommandScript.Kind.POLY:
				var pts := PackedVector2Array()
				for p in c.points:
					pts.append(transform(p, cam, canvas_size))
				canvas.draw_colored_polygon(pts, c.color)
			DrawCommandScript.Kind.TEXT:
				if font == null or c.text == "":
					continue
				var tp: Vector2 = transform(c.world_pos, cam, canvas_size)
				if c.align_center:
					canvas.draw_string(font, tp, c.text, HORIZONTAL_ALIGNMENT_CENTER,
						-1.0, c.font_size, c.color)
				else:
					canvas.draw_string(font, tp, c.text, HORIZONTAL_ALIGNMENT_LEFT,
						-1.0, c.font_size, c.color)
	return tex_draws


## 无状态默认实例。
static var default_projector:
	get:
		if default_projector == null:
			default_projector = new()
		return default_projector
