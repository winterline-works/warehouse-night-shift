extends RefCounted

# 裁剪光影扇形的几何工具。只读地图和门的状态，沿每条射线往前探，
# 碰到墙格或没打开的门就停，不参与任何规则判定。

const Look = preload("res://ui/look.gd")


static func closed_door_cells(doors: Array) -> Dictionary:
	var out := {}
	for door in doors:
		if String(door.state) != "open":
			var cell: Array = door.cell
			out["%d,%d" % [int(cell[0]), int(cell[1])]] = true
	return out


static func build_grid(rows: Array, closed_doors: Dictionary) -> Dictionary:
	# 先把能挡光线的格子转成一维数组，射线查询只看数组，快得多。
	var h: int = rows.size()
	var w: int = 0
	if h > 0:
		w = String(rows[0]).length()
	var grid := PackedByteArray()
	grid.resize(w * h)
	for cy in h:
		var row: String = rows[cy]
		for cx in w:
			var ch: String = row[cx] if cx < row.length() else "#"
			var solid: bool = ch == "#"
			if ch == "D" or ch == "L":
				solid = closed_doors.has("%d,%d" % [cx, cy])
			grid[cy * w + cx] = 1 if solid else 0
	return {"grid": grid, "w": w, "h": h}


static func cell_blocked(geo: Dictionary, cx: int, cy: int) -> bool:
	var w: int = int(geo.w)
	var h: int = int(geo.h)
	if cx < 0 or cy < 0 or cx >= w or cy >= h:
		return true
	return int(geo.grid[cy * w + cx]) != 0


static func ray_distance(origin: Vector2, angle: float, max_dist: float, geo: Dictionary) -> float:
	# 一直走到墙边，最后不足一步的距离也要查；误差不超过一步（约 0.7 像素）。
	var dir := Vector2(cos(angle), sin(angle))
	var step: float = Look.VISION_RAY_STEP
	var dist: float = 0.0
	while dist < max_dist:
		var next: float = minf(dist + step, max_dist)
		var p: Vector2 = origin + dir * next
		var cx: int = int(floor(p.x + 0.5))
		var cy: int = int(floor(p.y + 0.5))
		if cell_blocked(geo, cx, cy):
			return dist
		dist = next
	return max_dist


static func facing_angle(facing: String) -> float:
	match facing:
		"east":
			return 0.0
		"south":
			return PI * 0.5
		"west":
			return PI
		"north":
			return -PI * 0.5
	return 0.0


static func cone_rays(origin: Vector2, center_angle: float, half_angle: float,
		radius: float, geo: Dictionary, angle_step: float) -> Array:
	# 返回每条射线的角度和它撞到墙为止的长度。
	var span: float = half_angle * 2.0
	var steps: int = maxi(1, int(ceil(span / angle_step)))
	var out: Array = []
	for i in steps + 1:
		var a: float = center_angle - half_angle + span * float(i) / float(steps)
		out.append({"angle": a, "dist": ray_distance(origin, a, radius, geo)})
	return out
