extends RefCounted
class_name DungeonAlgorithms

## 地图生成算法集（从废土战车 tools/map_gen/map_gen_algorithms.gd 逐字复制改造）。
##
## ★ 四个核心算法保留原实现，只剥离了对 res://systems/world/coords.gd 的 preload
##   （本插件自带 DungeonCoords，且这些函数本身不依赖它）。
## 量纲：全部是格坐标（Vector2i）或世界坐标（Vector2），像素概念不在此出现。


# ============================================================
# 算法 1：区域 AABB 碰撞检测
# ============================================================

# 传入新区块矩形与现有区域矩形列表，返回首个冲突的区域矩形；无冲突返回空 Rect2。
func check_overlap(new_rect: Rect2, existing_rects: Array) -> Rect2:
	for r in existing_rects:
		var rect: Rect2 = r if r is Rect2 else Rect2()
		if new_rect.intersects(rect):
			return rect
	return Rect2()


# ============================================================
# 算法 2：泊松盘采样（Poisson Disk Sampling）—— 防扎堆
# ============================================================

func scatter_points(rect: Rect2, count: int, min_dist: float) -> Array:
	var points: Array = []
	var max_attempts: int = 30
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	while points.size() < count:
		var placed: bool = false
		for i in range(max_attempts):
			var p := Vector2(
				rng.randf_range(rect.position.x, rect.end.x),
				rng.randf_range(rect.position.y, rect.end.y)
			)
			var valid: bool = true
			for existing in points:
				var ex: Vector2 = existing if existing is Vector2 else Vector2.ZERO
				if p.distance_to(ex) < min_dist:
					valid = false
					break
			if valid:
				points.append(p)
				placed = true
				break
		if not placed:
			push_error("FATAL: 空间不足，无法在 %d 面积内放置 %d 个间距为 %f 的点"
				% [rect.get_area(), count, min_dist])
			break
	return points


# ============================================================
# 算法 3：BFS 连通性检测 —— 防迷宫死锁
# ============================================================

# 输入：起点(start)，终点列表(targets)，判定可走的闭包函数(is_walkable)
# 返回：可达的 target 列表；若返回长度 < targets 长度，说明有死路
func check_connectivity(start: Vector2i, targets: Array, is_walkable: Callable) -> Array:
	var queue: Array = [start]
	var visited: Dictionary = {start: true}
	var reached_targets: Array = []
	var dirs := [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]
	var head: int = 0
	var target_set: Dictionary = {}
	for t in targets:
		var tv: Vector2i = t if t is Vector2i else Vector2i.ZERO
		target_set[tv] = true

	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if target_set.has(cur):
			reached_targets.append(cur)
			if reached_targets.size() == targets.size():
				return reached_targets
		for d in dirs:
			var nxt: Vector2i = cur + d
			if not visited.has(nxt) and is_walkable.call(nxt):
				visited[nxt] = true
				queue.append(nxt)
	return reached_targets


# ============================================================
# 算法 4：地面吸附（Snap to Walkable）
# ============================================================

# 传入理想落点，在 max_radius 范围内螺旋寻找最近的 walkable 格子。
func snap_to_walkable(ideal_pos: Vector2i, is_walkable: Callable, max_radius: int = 5) -> Vector2i:
	if is_walkable.call(ideal_pos):
		return ideal_pos
	for r in range(1, max_radius + 1):
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if abs(x) != r and abs(y) != r:
					continue  # 只查边缘
				var p: Vector2i = ideal_pos + Vector2i(x, y)
				if is_walkable.call(p):
					return p
	push_error("FATAL: 落点 %s 附近找不到可走格子" % ideal_pos)
	return ideal_pos
