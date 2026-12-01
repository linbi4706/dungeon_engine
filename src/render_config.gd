extends RefCounted
class_name DungeonRenderConfig

## 全局渲染配置（表现层唯一「像素」入口）。
## 从废土战车 scripts/ui/render_config.gd 复制改造：剥离 MM1 特化字段，
## 只保留通用的量纲换算。
##
## 三层量纲：
##   ① 世界单位 world —— 逻辑层唯一量纲（1 格 = DungeonCoords.CELL = 16 世界单位）；
##   ② 屏幕像素 px   —— 最终画到屏幕上的量，只在 projector 里换算出来；
##   ③ 素材像素 sprite px —— PNG 图块自身的像素尺寸（本文件 TILE_PIXEL_SIZE）。
##
## 铁律：世界单位 × ZOOM = 屏幕像素。
## 逻辑层禁止引用本文件，只有投影层可以。

## 图块本身的像素尺寸（素材侧，只用于取图/切 atlas，不参与世界→屏幕换算）。
const TILE_PIXEL_SIZE: int = 16
## 相机缩放：1 世界单位 → 多少屏幕像素。
const ZOOM: float = 3.0
## 默认分辨率（测试/无节点环境用）。
const SCREEN_RESOLUTION: Vector2 = Vector2(512, 488)


## 1 素材像素对应的屏幕像素数（= 素材放大倍数）。
static func sprite_px_to_screen_px() -> float:
	return ZOOM


## 1 世界单位 → 屏幕像素（投影层的唯一缩放来源；禁止在别处写裸数字）。
static func units_to_px() -> float:
	return sprite_px_to_screen_px()


## 世界长度 → 屏幕像素长度。
static func world_to_screen_length(world_len: float) -> float:
	return world_len * units_to_px()


## 世界坐标 → 屏幕坐标（相对画布左上角，画布中心对齐相机）。
static func screen_transform(world_pos: Vector2, cam: Vector2, canvas_size: Vector2) -> Vector2:
	return canvas_size * 0.5 + (world_pos - cam) * units_to_px()


## 屏幕坐标 → 世界坐标（screen_transform 的逆运算）。
static func world_from_screen(screen_pos: Vector2, cam: Vector2, canvas_size: Vector2) -> Vector2:
	return cam + (screen_pos - canvas_size * 0.5) / units_to_px()


## 屏幕像素长度 → 世界长度（视口裁剪用）。
static func screen_to_world_length(px_len: float) -> float:
	return px_len / units_to_px()


## 相机居中于 cam 时，屏幕可见的世界矩形（视口裁剪唯一入口）。
static func visible_world_rect(cam: Vector2, canvas_size: Vector2) -> Rect2:
	var half_world: Vector2 = canvas_size * 0.5 / units_to_px()
	return Rect2(cam - half_world, half_world * 2.0)


## 默认分辨率下的视口。
static func visible_world_rect_at_default(cam: Vector2) -> Rect2:
	return visible_world_rect(cam, SCREEN_RESOLUTION)
