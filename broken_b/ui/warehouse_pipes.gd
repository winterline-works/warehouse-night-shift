extends RefCounted

# 圈着地面的墙管：沿地面的闭合外边一笔画完，再按直段摆固定夹和小灯条。
# 只读地图，把画布和地图行传进来。

const Look = preload("res://ui/look.gd")
const Constants = preload("res://sim/constants.gd")
const RoomMap = preload("res://ui/room_map.gd")


# ---------- 圈房间的管子 ----------

static func _edge_key(orient: int, line: int, sign: int) -> String:
	return "%d,%d,%d" % [orient, line, sign]


static func _collect_edges(rows: Array) -> Dictionary:
	# 只收地面和墙之间的边；同向共线的先按行或列归到一起。
	var horiz := {}   # line=gy, sign=+1 表示墙在上方，-1 表示墙在下方
	var vert := {}    # line=gx, sign=+1 表示墙在左边，-1 表示墙在右边
	for cy in int(Constants.MAP_HEIGHT):
		for cx in int(Constants.MAP_WIDTH):
			if not RoomMap.is_floor(rows, cx, cy):
				continue
			if not RoomMap.is_floor(rows, cx, cy - 1):
				var k := _edge_key(0, cy, 1)
				if not horiz.has(k):
					horiz[k] = []
				horiz[k].append(cx)
			if not RoomMap.is_floor(rows, cx, cy + 1):
				var k := _edge_key(0, cy + 1, -1)
				if not horiz.has(k):
					horiz[k] = []
				horiz[k].append(cx)
			if not RoomMap.is_floor(rows, cx - 1, cy):
				var k := _edge_key(1, cx, 1)
				if not vert.has(k):
					vert[k] = []
				vert[k].append(cy)
			if not RoomMap.is_floor(rows, cx + 1, cy):
				var k := _edge_key(1, cx + 1, -1)
				if not vert.has(k):
					vert[k] = []
				vert[k].append(cy)
	var out: Array = []
	for k in horiz.keys():
		var parts: Array = str(k).split(",")
		var line: int = int(parts[1])
		var sign: int = int(parts[2])
		for run in _merge_runs(horiz[k]):
			out.append({"orient": 0, "line": line, "sign": sign,
				"from": run.x, "to": run.y})
	for k in vert.keys():
		var parts: Array = str(k).split(",")
		var line: int = int(parts[1])
		var sign: int = int(parts[2])
		for run in _merge_runs(vert[k]):
			out.append({"orient": 1, "line": line, "sign": sign,
				"from": run.x, "to": run.y})
	return {"runs": out}


static func _merge_runs(indices: Array) -> Array:
	var sorted: Array = indices.duplicate()
	sorted.sort()
	var out: Array = []
	var i: int = 0
	while i < sorted.size():
		var start: int = sorted[i]
		var end: int = start
		while i + 1 < sorted.size() and sorted[i + 1] == end + 1:
			i += 1
			end = sorted[i]
		out.append(Vector2i(start, end))
		i += 1
	return out


static func _run_points(run: Dictionary) -> Array:
	# 返回 [起点(格线坐标), 终点, 指向地面的法线, 走向]。
	var o: Vector2 = Look.MAP_ORIGIN
	var cell: float = Look.CELL
	var a: Vector2
	var b: Vector2
	var normal: Vector2
	var dir: Vector2
	if int(run.orient) == 0:
		var y: float = o.y + float(run.line) * cell
		a = Vector2(o.x + float(run.from) * cell, y)
		b = Vector2(o.x + float(run.to + 1) * cell, y)
		normal = Vector2(0.0, float(run.sign))
		dir = Vector2(1.0, 0.0)
	else:
		var x: float = o.x + float(run.line) * cell
		a = Vector2(x, o.y + float(run.from) * cell)
		b = Vector2(x, o.y + float(run.to + 1) * cell)
		normal = Vector2(float(run.sign), 0.0)
		dir = Vector2(0.0, 1.0)
	return [a, b, normal, dir]


static func _grid_edges_at(runs: Array, v: Vector2) -> Array:
	# 找出所有以这个网格顶点为端点的边，给拐角配对用。
	var out: Array = []
	for run in runs:
		var pts: Array = _run_points(run)
		var a: Vector2 = pts[0]
		var b: Vector2 = pts[1]
		var n: Vector2 = pts[2]
		var d: Vector2 = pts[3]
		if a.distance_to(v) < 0.01:
			out.append({"run": run, "normal": n, "dir": d})
		elif b.distance_to(v) < 0.01:
			out.append({"run": run, "normal": n, "dir": -d})
	return out


static func draw(canvas: Node2D, rows: Array) -> void:
	# 暗边、墙边、亮边三层都沿着地面的闭合外边一笔画完；固定夹和灯条另按直段摆。
	for loop in _boundary_loops(rows):
		_draw_pipe_loop(canvas, rows, loop)
	var runs: Array = _collect_edges(rows).runs
	var lamp_counter: int = 0
	for run in runs:
		var pts: Array = _run_points(run)
		var a: Vector2 = pts[0]
		var b: Vector2 = pts[1]
		var normal: Vector2 = pts[2]
		var dir: Vector2 = pts[3]
		var reach: float = Look.PIPE_BEND_REACH
		var start_trim: float = reach if _has_corner(runs, a) else 0.0
		var end_trim: float = reach if _has_corner(runs, b) else 0.0
		var a2: Vector2 = a + dir * start_trim
		var b2: Vector2 = b - dir * end_trim
		if a2.distance_to(b2) > 0.5:
			var length: float = a2.distance_to(b2)
			_draw_pipe_fittings(canvas, a2, b2, normal, length, lamp_counter)
			lamp_counter += 1


static func _has_corner(runs: Array, v: Vector2) -> bool:
	var edges: Array = _grid_edges_at(runs, v)
	return edges.size() == 2 and absf(edges[0].normal.dot(edges[1].normal)) < 0.5


static func _add_edge(adj: Dictionary, a: Vector2i, b: Vector2i) -> void:
	# 格线上的一条边，两头的顶点互相登记。
	if not adj.has(a):
		adj[a] = []
	if not adj.has(b):
		adj[b] = []
	adj[a].append(b)
	adj[b].append(a)


static func _boundary_loops(rows: Array) -> Array:
	# 把所有能走的格子（门格也算）并成一片，沿着外边一个顶点接一个顶点走回起点；
	# 每个顶点正好连两条边，所以出来的是几条各自闭合的线。
	var adj := {}
	for cy in int(Constants.MAP_HEIGHT):
		for cx in int(Constants.MAP_WIDTH):
			if not RoomMap.is_floor(rows, cx, cy):
				continue
			if not RoomMap.is_floor(rows, cx, cy - 1):
				_add_edge(adj, Vector2i(cx, cy), Vector2i(cx + 1, cy))
			if not RoomMap.is_floor(rows, cx, cy + 1):
				_add_edge(adj, Vector2i(cx, cy + 1), Vector2i(cx + 1, cy + 1))
			if not RoomMap.is_floor(rows, cx - 1, cy):
				_add_edge(adj, Vector2i(cx, cy), Vector2i(cx, cy + 1))
			if not RoomMap.is_floor(rows, cx + 1, cy):
				_add_edge(adj, Vector2i(cx + 1, cy), Vector2i(cx + 1, cy + 1))
	var seen := {}
	var loops: Array = []
	for start in adj.keys():
		if seen.has(start):
			continue
		var loop: Array = []
		var prev := Vector2i(-1, -1)
		var cur: Vector2i = start
		while true:
			loop.append(cur)
			seen[cur] = true
			var nbs: Array = adj[cur]
			if nbs.size() != 2:
				break
			var next: Vector2i = nbs[0] if nbs[0] != prev else nbs[1]
			prev = cur
			cur = next
			if cur == start or seen.has(cur):
				break
		if cur == start and loop.size() >= 3:
			loops.append(loop)
	return loops


static func _edge_normal(rows: Array, a: Vector2i, b: Vector2i) -> Vector2:
	# 沿 a→b 走这条格线时地面在哪边，返回指向地面的法线（像素坐标，y 向下）。
	# 横边看下方那格，竖边看右方那格；格号取两个端点里小的那个。
	if a.y == b.y:
		if RoomMap.is_floor(rows, mini(a.x, b.x), a.y):
			return Vector2(0.0, 1.0)
		return Vector2(0.0, -1.0)
	if RoomMap.is_floor(rows, a.x, mini(a.y, b.y)):
		return Vector2(1.0, 0.0)
	return Vector2(-1.0, 0.0)


static func _corner_kind(rows: Array, loop: Array, i: int) -> int:
	# 1 是地面内角 90 的凸角，-1 是地面内角 270 的凹角（墙的凸角），0 是直行。
	var n: int = loop.size()
	var prev: Vector2i = loop[(i - 1 + n) % n]
	var cur: Vector2i = loop[i]
	var next: Vector2i = loop[(i + 1) % n]
	var d1: Vector2i = cur - prev
	var d2: Vector2i = next - cur
	if d1.x * d2.x + d1.y * d2.y != 0:
		return 0
	# 两条边夹出来的那一格是地面就是凸角，是墙就是凹角。
	var dx: int = d2.x - d1.x
	var dy: int = d2.y - d1.y
	var sector := Vector2i(cur.x + mini(dx, 0), cur.y + mini(dy, 0))
	return 1 if RoomMap.is_floor(rows, sector.x, sector.y) else -1


static func _draw_pipe_loop(canvas: Node2D, rows: Array, loop: Array) -> void:
	var n: int = loop.size()
	var pts: Array = []
	var normals: Array = []
	for i in n:
		var a: Vector2i = loop[i]
		var b: Vector2i = loop[(i + 1) % n]
		pts.append(Look.MAP_ORIGIN + Vector2(float(a.x), float(a.y)) * Look.CELL)
		normals.append(_edge_normal(rows, a, b))
	# 直段：那头是凸角就让出 13 像素给圆角，是凹角就直接走到拐角点上，跟旁边的墙边接成一条线。
	for i in n:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % n]
		var dir: Vector2 = (q - p).normalized()
		var trim_a: float = Look.PIPE_BEND_REACH if _corner_kind(rows, loop, i) == 1 else 0.0
		var trim_b: float = Look.PIPE_BEND_REACH if _corner_kind(rows, loop, (i + 1) % n) == 1 else 0.0
		var a2: Vector2 = p + dir * trim_a
		var b2: Vector2 = q - dir * trim_b
		if a2.distance_to(b2) > 0.5:
			_draw_straight_pipe(canvas, a2, b2, normals[i])
	# 拐角：凸角是退进地面 13 的一圈圆角，凹角是绕着拐角点往里数 8 的一圈圆角。
	for i in n:
		var kind: int = _corner_kind(rows, loop, i)
		if kind == 0:
			continue
		var p: Vector2 = pts[i]
		var n1: Vector2 = normals[(i - 1 + n) % n]
		var n2: Vector2 = normals[i]
		if kind == 1:
			var c: Vector2 = p + (n1 + n2) * Look.PIPE_BEND_OUTER
			var a1: float = atan2(-n1.y, -n1.x)
			var a2: float = atan2(-n2.y, -n2.x)
			_draw_pipe_bend(canvas, c, Look.PIPE_BEND_OUTER, Look.PIPE_BEND_INNER, a1,
				a1 + wrapf(a2 - a1, -PI, PI))
		else:
			var a1: float = atan2(n1.y, n1.x)
			var a2: float = atan2(n2.y, n2.x)
			_draw_pipe_bend(canvas, p, 0.0, Look.PIPE, a1, a1 + wrapf(a2 - a1, -PI, PI))


static func _draw_pipe_bend(canvas: Node2D, c: Vector2, r_wall: float, r_floor: float, a1: float, a2: float) -> void:
	# 半径按离墙的距离分层：r_wall 是贴着墙那层，r_floor 是离墙一个管宽那层。
	# 暗边贴着墙，中间是墙色，亮边在最里头。
	var edge: float = Look.PIPE_EDGE
	var far: float = Look.PIPE - edge
	_draw_pipe_band(canvas, c, r_wall, r_floor, 0.0, edge, a1, a2, Look.WALL_DARK)
	_draw_pipe_band(canvas, c, r_wall, r_floor, edge, far, a1, a2, Look.WALL_EDGE)
	_draw_pipe_band(canvas, c, r_wall, r_floor, far, Look.PIPE, a1, a2, Look.WALL_LIGHT)


static func _draw_pipe_band(canvas: Node2D, c: Vector2, r_wall: float, r_floor: float, d0: float, d1: float,
		a1: float, a2: float, color: Color) -> void:
	var r0: float = lerpf(r_wall, r_floor, d0 / Look.PIPE)
	var r1: float = lerpf(r_wall, r_floor, d1 / Look.PIPE)
	# 凹角的暗边里圈收到拐角点上，给个极小的半径免得绕出重复的点。
	_draw_annulus(canvas, c, maxf(minf(r0, r1), 0.05), maxf(r0, r1), a1, a2, color)


static func _draw_straight_pipe(canvas: Node2D, a: Vector2, b: Vector2, normal: Vector2) -> void:
	var w: float = Look.PIPE
	var edge: float = Look.PIPE_EDGE
	var p := [a, b, b + normal * w, a + normal * w]
	canvas.draw_colored_polygon(PackedVector2Array(p), Look.WALL_EDGE)
	canvas.draw_colored_polygon(PackedVector2Array([a, b, b + normal * edge, a + normal * edge]),
		Look.WALL_DARK)
	canvas.draw_colored_polygon(PackedVector2Array([a + normal * (w - edge), b + normal * (w - edge),
		b + normal * w, a + normal * w]), Look.WALL_LIGHT)


static func _draw_annulus(canvas: Node2D, c: Vector2, r0: float, r1: float, a1: float, a2: float, color: Color) -> void:
	var steps: int = Look.PIPE_BEND_STEPS
	var pts := PackedVector2Array()
	for i in steps + 1:
		var a: float = a1 + (a2 - a1) * float(i) / float(steps)
		pts.append(c + Vector2(cos(a), sin(a)) * r1)
	for i in range(steps, -1, -1):
		var a: float = a1 + (a2 - a1) * float(i) / float(steps)
		pts.append(c + Vector2(cos(a), sin(a)) * r0)
	canvas.draw_colored_polygon(pts, color)


static func _draw_pipe_fittings(canvas: Node2D, a: Vector2, b: Vector2, normal: Vector2, length: float,
		index: int) -> void:
	var dir: Vector2 = (b - a) / length
	var span: float = length / Look.CELL
	# 固定夹：每 3 到 5 格一段，落在管带中间。
	var k: int = 2
	while float(k) + 0.5 < span - 0.5:
		var at: Vector2 = a + dir * float(k) * Look.CELL
		_draw_oriented_rect(canvas, at + normal * (Look.PIPE * 0.5), dir, Look.PIPE_CLAMP_SIZE,
			Look.PIPE_CLAMP_COLOR)
		k += Look.PIPE_CLAMP_EVERY
	# 少量直墙嵌一段淡蓝灯芯，外衬暗座。
	if span >= 6.0 and index % 2 == 0:
		var mid: Vector2 = (a + b) * 0.5 + normal * (Look.PIPE * 0.5)
		_draw_oriented_rect(canvas, mid, dir, Look.PIPE_LAMP_SEAT, Look.PIPE_LAMP_SEAT_COLOR)
		_draw_oriented_rect(canvas, mid, dir, Look.PIPE_LAMP_SIZE, Look.PIPE_LAMP_COLOR)


static func _draw_oriented_rect(canvas: Node2D, center: Vector2, dir: Vector2, size: Vector2, color: Color) -> void:
	# dir 是沿墙方向；size.x 沿墙，size.y 横跨管带。
	var side := Vector2(-dir.y, dir.x)
	var hx: Vector2 = dir * size.x * 0.5
	var hy: Vector2 = side * size.y * 0.5
	var pts := PackedVector2Array([center - hx - hy, center + hx - hy,
		center + hx + hy, center - hx + hy])
	canvas.draw_colored_polygon(pts, color)
