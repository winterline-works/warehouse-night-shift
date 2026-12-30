extends RefCounted

# 把队员手上正在走的和排着队的指令读成画面上的路线。
# 只读快照和地图：移动画虚线加小箭头和终点圆圈，排着的动作在它发生的地方画带序号的圆点。

const Look = preload("res://ui/look.gd")
const Paint = preload("res://ui/paint.gd")

const MOVE_KEYS := ["run", "walk", "crouch"]
const UNIT_ORDER := ["lead", "medic", "engineer"]


static func _key(order: Dictionary) -> String:
	return str(order.keys()[0])


static func is_move(order: Variant) -> bool:
	return order is Dictionary and MOVE_KEYS.has(_key(order))


static func plan_for(unit: Dictionary, snap: Dictionary, rows: Array) -> Array:
	var out: Array = []
	var cursor: Array = unit.pos
	var current: Variant = unit.order
	if is_move(current):
		var pts: Array = current[_key(current)]
		var path: Array = _remaining_path(unit.pos, pts)
		if path.size() >= 2:
			out.append({"type": "path", "points": path})
		if path.size() > 0:
			cursor = path[-1]
	var queue: Array = unit.queue
	for i in queue.size():
		var order: Dictionary = queue[i]
		var key: String = _key(order)
		if MOVE_KEYS.has(key):
			var raw: Array = order[key]
			var path2: Array = []
			if raw[0] == null:
				path2.append(cursor)
			else:
				path2.append(raw[0])
			for j in range(1, raw.size()):
				path2.append(raw[j])
			out.append({"type": "path", "points": path2})
			cursor = path2[-1]
		else:
			var spot: Variant = _action_spot(key, order[key], snap, rows, cursor)
			if spot != null:
				out.append({"type": "dot", "pos": spot, "number": i + 1})
	return out

static func _remaining_path(pos: Array, pts: Array) -> Array:
	# 只画从人到还没到的那些路点，已经走过的别再拉回去。
	if pts.size() < 2:
		return [pos]
	var p: Vector2 = Vector2(float(pos[0]), float(pos[1]))
	var best_i: int = -1
	var best_d: float = 1e9
	for i in range(1, pts.size()):
		var a: Vector2 = Vector2(float(pts[i - 1][0]), float(pts[i - 1][1]))
		var b: Vector2 = Vector2(float(pts[i][0]), float(pts[i][1]))
		var d: float = _seg_dist(p, a, b)
		if d < best_d - 1e-6:
			best_d = d
			best_i = i
	if best_i < 0:
		return [pos]
	var path: Array = [pos]
	var start_j: int = best_i
	if p.distance_to(Vector2(float(pts[best_i][0]), float(pts[best_i][1]))) < 0.01:
		start_j = best_i + 1
	for j in range(start_j, pts.size()):
		if Vector2(float(pts[j][0]), float(pts[j][1])).distance_to(p) > 0.01:
			path.append(pts[j])
	return path


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len2: float = ab.length_squared()
	if len2 < 1e-9:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _action_spot(key: String, value: Variant, snap: Dictionary, rows: Array,
		cursor: Array) -> Variant:
	match key:
		"open_door", "unlock":
			return [float(value[0]), float(value[1])]
		"pull_breaker":
			var cell := _find_char(rows, "B")
			if cell.x < 0:
				return null
			return [float(cell.x), float(cell.y)]
		"revive":
			var target: String = str(value)
			if not snap.squad.has(target):
				return null
			var unit: Dictionary = snap.squad[target]
			return [float(unit.pos[0]), float(unit.pos[1])]
		"toggle_flashlight":
			return [float(cursor[0]), float(cursor[1])]
	return null


static func _find_char(rows: Array, mark: String) -> Vector2i:
	for cy in rows.size():
		var row: String = rows[cy]
		for cx in row.length():
			if row[cx] == mark:
				return Vector2i(cx, cy)
	return Vector2i(-1, -1)


static func to_px(point: Variant) -> Vector2:
	return Look.MAP_ORIGIN + (Vector2(float(point[0]), float(point[1]))
		+ Vector2(0.5, 0.5)) * Look.CELL


static func _is_wall(rows: Array, p: Vector2) -> bool:
	var g: Vector2 = (p - Look.MAP_ORIGIN) / Look.CELL - Vector2(0.5, 0.5)
	var cx: int = int(floor(g.x + 0.5))
	var cy: int = int(floor(g.y + 0.5))
	if cy < 0 or cy >= rows.size():
		return true
	var row: String = rows[cy]
	if cx < 0 or cx >= row.length():
		return true
	return row[cx] == "#"


# ---------- 所有路线一起排版 ----------

static func draw_plans(canvas: CanvasItem, plans: Array, rows: Array, blocked: Array) -> void:
	var prepared: Array = []
	for plan in plans:
		var built: Dictionary = _build_plan(plan, rows)
		if not built.is_empty():
			prepared.append(built)
	if prepared.is_empty():
		return
	var segs: Array = _collect_segments(prepared)
	var routes: Array = []
	for ci in prepared.size():
		var built_route: Dictionary = _build_route_polyline(prepared, segs, ci, rows)
		routes.append(built_route)
	for ci in prepared.size():
		var poly: Dictionary = routes[ci]
		draw_route_polyline(canvas, prepared[ci].color, poly.points, poly.path_ends, blocked)
	var font := Look.font()
	for ci in prepared.size():
		_draw_dots(canvas, prepared[ci], blocked, font)


static func _build_plan(plan: Dictionary, rows: Array) -> Dictionary:
	var entries: Array = plan.entries
	var paths: Array = []
	var dots: Array = []
	for entry in entries:
		if String(entry.type) == "path":
			var pts: Array = []
			for p in entry.points:
				pts.append(to_px(p))
			if pts.size() >= 2:
				paths.append(pts)
		else:
			dots.append(entry)
	if paths.is_empty() and dots.is_empty():
		return {}
	return {"id": String(plan.id), "color": plan.color, "paths": paths, "dots": dots,
		"unit": plan.get("unit", null)}


static func _collect_segments(prepared: Array) -> Array:
	# 把每条路拆成一段段直线，记下每条线上被哪些人共用。
	var segs: Array = []
	for ci in prepared.size():
		var paths: Array = prepared[ci].paths
		for pi in paths.size():
			var pts: Array = paths[pi]
			for si in range(pts.size() - 1):
				var a: Vector2 = pts[si]
				var b: Vector2 = pts[si + 1]
				if a.distance_to(b) < 0.01:
					continue
				var horizontal: bool = absf(a.y - b.y) < 0.01
				var vertical: bool = absf(a.x - b.x) < 0.01
				var seg := {
					"unit": ci, "path": pi, "a": a, "b": b,
					"axis": horizontal or vertical,
					"horizontal": horizontal,
					"fixed": a.y if horizontal else a.x,
					"lo": minf(a.x, b.x) if horizontal else minf(a.y, b.y),
					"hi": maxf(a.x, b.x) if horizontal else maxf(a.y, b.y),
					"cuts": [],
				}
				segs.append(seg)
	return segs


static func _share_intervals(a: Dictionary, b: Dictionary) -> Array:
	if not bool(a.axis) or not bool(b.axis):
		return []
	if bool(a.horizontal) != bool(b.horizontal):
		return []
	if absf(float(a.fixed) - float(b.fixed)) > 0.5:
		return []
	var lo: float = maxf(float(a.lo), float(b.lo))
	var hi: float = minf(float(a.hi), float(b.hi))
	if hi - lo < 2.0:
		return []
	return [lo, hi]


static func _build_route_polyline(prepared: Array, segs: Array, ci: int, rows: Array) -> Dictionary:
	# 把这一名队员的路线按共用情况错开，拼成一条连续折线。
	var mine: Array = []
	for seg in segs:
		if int(seg.unit) == ci:
			mine.append(seg)
	# 先把所有共用区间的端点加进切口。
	for seg in mine:
		seg.cuts = [float(seg.lo), float(seg.hi)]
		for other in segs:
			if int(other.unit) == ci:
				continue
			var overlap: Array = _share_intervals(seg, other)
			if overlap.is_empty():
				continue
			seg.cuts.append(float(overlap[0]))
			seg.cuts.append(float(overlap[1]))
	var pieces: Array = []
	for seg in mine:
		if not bool(seg.axis):
			# 斜着走的一段不跟人错开，照原样连过去。
			pieces.append({"a": seg.a, "b": seg.b, "normal": Vector2.ZERO, "offset": 0.0,
				"path": int(seg.path), "horizontal": false})
			continue
		var cuts: Array = seg.cuts.duplicate()
		cuts.sort()
		var unique: Array = []
		for c in cuts:
			if unique.is_empty() or absf(float(c) - float(unique[-1])) > 0.5:
				unique.append(float(c))
		var horizontal: bool = bool(seg.horizontal)
		var forward: bool = true
		if horizontal:
			forward = float(seg.a.x) <= float(seg.b.x)
		else:
			forward = float(seg.a.y) <= float(seg.b.y)
		var seg_pieces: Array = []
		for i in range(unique.size() - 1):
			var lo: float = float(unique[i])
			var hi: float = float(unique[i + 1])
			if hi - lo < 0.5:
				continue
			var unit_list: Array = _sharing_units(segs, seg, lo, hi)
			var offset: float = _offset_for(unit_list, ci)
			var a: Vector2
			var b: Vector2
			if horizontal:
				a = Vector2(lo, float(seg.fixed))
				b = Vector2(hi, float(seg.fixed))
			else:
				a = Vector2(float(seg.fixed), lo)
				b = Vector2(float(seg.fixed), hi)
			var normal := Vector2(0.0, 1.0) if horizontal else Vector2(1.0, 0.0)
			offset = _clamp_offset((a + b) * 0.5, normal, offset, rows)
			seg_pieces.append({"a": a, "b": b, "normal": normal, "offset": offset,
				"path": int(seg.path), "horizontal": horizontal})
		if not forward:
			seg_pieces.reverse()
			for piece in seg_pieces:
				var tmp: Vector2 = piece.a
				piece.a = piece.b
				piece.b = tmp
		pieces.append_array(seg_pieces)
	# 按每条路线的先后顺序拼起来。
	var ordered: Array = []
	var paths: Array = prepared[ci].paths
	var path_ends: Array = []
	for pi in paths.size():
		path_ends.append(paths[pi][-1])
	var points: Array = []
	for pi in paths.size():
		for piece in pieces:
			if int(piece.path) != pi:
				continue
			var a: Vector2 = piece.a
			var b: Vector2 = piece.b
			var normal: Vector2 = piece.normal
			var off: float = float(piece.offset)
			var end_pt: Vector2 = paths[pi][-1]
			# 每条移动的终点最后 10 像素收回真实端点。
			if b.distance_to(end_pt) < 0.05:
				_append_taper(points, a, b, normal, off, Look.ROUTE_CONVERGE)
			else:
				_append_offset(points, a, normal, off)
				_append_offset(points, b, normal, off)
		# 路线若没有分段（例如只有单点）也把终点记着。
	return {"points": points, "path_ends": path_ends}


static func _sharing_units(segs: Array, seg: Dictionary, lo: float, hi: float) -> Array:
	var found := {}
	if not bool(seg.axis):
		return [int(seg.unit)]
	for other in segs:
		if not bool(other.axis):
			continue
		if bool(other.horizontal) != bool(seg.horizontal):
			continue
		if absf(float(other.fixed) - float(seg.fixed)) > 0.5:
			continue
		if minf(hi, float(other.hi)) - maxf(lo, float(other.lo)) < 2.0:
			continue
		found[int(other.unit)] = true
	var ids: Array = found.keys()
	ids.sort()
	return ids


static func _offset_for(units: Array, ci: int) -> float:
	var n: int = units.size()
	if n <= 1 or not units.has(ci):
		return 0.0
	var rank: int = units.find(ci)
	if n == 2:
		return -Look.ROUTE_SHARED_TWO if rank == 0 else Look.ROUTE_SHARED_TWO
	if n == 3:
		return (float(rank) - 1.0) * Look.ROUTE_SHARED_THREE
	return (float(rank) - (float(n - 1) * 0.5)) * Look.ROUTE_SHARED_THREE


static func _clamp_offset(mid: Vector2, normal: Vector2, offset: float, rows: Array) -> float:
	# 那边是墙就往通道中心收，绝不画进墙里。
	var out: float = offset
	var guard: int = 0
	while absf(out) > 0.01 and guard < 8:
		if not _is_wall(rows, mid + normal * out):
			return out
		out *= 0.5
		guard += 1
	return 0.0


static func _append_offset(points: Array, p: Vector2, normal: Vector2, offset: float) -> void:
	var q: Vector2 = p + normal * offset
	if points.is_empty() or points[-1].distance_to(q) > 0.05:
		points.append(q)


static func _append_taper(points: Array, a: Vector2, b: Vector2, normal: Vector2,
		offset: float, length: float) -> void:
	# 末段把偏移量在最后一段长度里收回到 0。
	var seg_len: float = a.distance_to(b)
	if seg_len < 0.01:
		return
	var dir: Vector2 = (b - a) / seg_len
	var taper: float = minf(length, seg_len)
	var start: Vector2 = b - dir * taper
	_append_offset(points, a, normal, offset)
	if taper < seg_len - 0.05:
		_append_offset(points, start, normal, offset)
	_append_offset(points, b, normal, 0.0)


# ---------- 画一条路线 ----------

static func draw_route_polyline(canvas: CanvasItem, color: Color, points: Array,
		path_ends: Array, blocked: Array) -> void:
	if points.size() < 2:
		for end in path_ends:
			_draw_end_circle(canvas, end, color)
		return
	var lengths: Array = [0.0]
	for i in range(points.size() - 1):
		lengths.append(float(lengths[-1]) + points[i].distance_to(points[i + 1]))
	var total: float = float(lengths[-1])
	_draw_dash_pass(canvas, points, lengths, total, Look.ROUTE_UNDER,
		Look.ROUTE_UNDER_WIDTH, 0.0)
	_draw_dash_pass(canvas, points, lengths, total, color, Look.ROUTE_WIDTH, 0.0)
	_draw_arrows(canvas, points, lengths, total, color)
	for end in path_ends:
		_draw_end_circle(canvas, end, color)


static func _point_at(points: Array, lengths: Array, s: float) -> Array:
	# 返回 [坐标, 方向]。
	if points.size() < 2:
		return [points[0], Vector2(1, 0)]
	s = clampf(s, 0.0, float(lengths[-1]))
	for i in range(points.size() - 1):
		var l0: float = float(lengths[i])
		var l1: float = float(lengths[i + 1])
		if s <= l1 or i == points.size() - 2:
			var seg_len: float = maxf(l1 - l0, 0.0001)
			var f: float = clampf((s - l0) / seg_len, 0.0, 1.0)
			return [points[i].lerp(points[i + 1], f), (points[i + 1] - points[i]).normalized()]
	return [points[-1], Vector2(1, 0)]


static func _draw_dash_pass(canvas: CanvasItem, points: Array, lengths: Array, total: float,
		color: Color, width: float, phase: float) -> void:
	var stride: float = Look.ROUTE_DASH + Look.ROUTE_GAP
	var t: float = -phase
	while t < total:
		var s0: float = maxf(t, 0.0)
		var s1: float = minf(t + Look.ROUTE_DASH, total)
		if s1 > s0 + 0.1:
			_draw_dash_segment(canvas, points, lengths, s0, s1, color, width)
		t += stride


static func _draw_dash_segment(canvas: CanvasItem, points: Array, lengths: Array,
		s0: float, s1: float, color: Color, width: float) -> void:
	# 一段虚线可能跨好几个折线小段，按采样点描出来并补圆头。
	var pts := PackedVector2Array()
	var count: int = maxi(2, int(ceil((s1 - s0) / 4.0)) + 1)
	for i in count:
		var s: float = s0 + (s1 - s0) * float(i) / float(count - 1)
		pts.append(_point_at(points, lengths, s)[0])
	canvas.draw_polyline(pts, color, width, true)
	for p in [pts[0], pts[-1]]:
		canvas.draw_circle(p, width * 0.5, color, true, -1.0, true)


static func _corner_positions(points: Array, lengths: Array) -> Array:
	# 折角、起点和终点的弧长位置，箭头要离它们远一点。
	var out: Array = []
	if points.size() < 2:
		return out
	out.append(0.0)
	out.append(float(lengths[-1]))
	for i in range(1, points.size() - 1):
		var d1: Vector2 = (points[i] - points[i - 1]).normalized()
		var d2: Vector2 = (points[i + 1] - points[i]).normalized()
		if d1.dot(d2) < 0.98:
			out.append(float(lengths[i]))
	return out


static func _draw_arrows(canvas: CanvasItem, points: Array, lengths: Array, total: float,
		color: Color) -> void:
	if total < Look.ROUTE_ARROW_SPACING * 0.9:
		return
	var corners: Array = _corner_positions(points, lengths)
	var min_start: float = 20.0 + Look.ROUTE_ARROW_CLEAR + Look.ROUTE_ARROW_LEN * 0.5
	var clear: float = Look.ROUTE_ARROW_CLEAR + Look.ROUTE_ARROW_LEN * 0.5
	var last: float = -1000.0
	var s: float = min_start
	var step: float = Look.ROUTE_ARROW_SEARCH
	while s <= total - clear:
		if _clear_of(s, corners, min_start, total - clear, clear) and s - last >= Look.ROUTE_ARROW_MIN_GAP:
			var info: Array = _point_at(points, lengths, s)
			_draw_arrow(canvas, info[0], info[1], color)
			last = s
			s += Look.ROUTE_ARROW_SPACING
			continue
		s += step


static func _clear_of(s: float, corners: Array, min_start: float, max_end: float,
		clear: float) -> bool:
	if s < min_start or s > max_end:
		return false
	for c in corners:
		if absf(s - float(c)) < clear:
			return false
	return true


static func _draw_arrow(canvas: CanvasItem, pos: Vector2, dir: Vector2, color: Color) -> void:
	# 10×8 实心箭头，外面压 1.4 宽的墨边。
	var side := Vector2(-dir.y, dir.x)
	var half_len: float = Look.ROUTE_ARROW_LEN * 0.5
	var half_w: float = Look.ROUTE_ARROW_HALF
	var tip: Vector2 = pos + dir * half_len
	var left: Vector2 = pos - dir * half_len + side * half_w
	var right: Vector2 = pos - dir * half_len - side * half_w
	var ink: Color = Look.ROUTE_ARROW_INK
	var grow: float = Look.ROUTE_ARROW_INK_W
	var outer := PackedVector2Array([
		tip + dir * grow,
		left - dir * grow * 0.5 + side * grow,
		right - dir * grow * 0.5 - side * grow,
	])
	canvas.draw_colored_polygon(outer, ink)
	canvas.draw_colored_polygon(PackedVector2Array([tip, left, right]), color)


static func _draw_end_circle(canvas: CanvasItem, center: Vector2, color: Color) -> void:
	# 外径 12、深底、彩边 2.5、内点直径 4。
	canvas.draw_circle(center, Look.ROUTE_END_RADIUS, Look.ROUTE_UNDER, true, -1.0, true)
	Paint.ring(canvas, center, Look.ROUTE_END_RADIUS - Look.ROUTE_END_BORDER * 0.5,
		color, Look.ROUTE_END_BORDER)
	canvas.draw_circle(center, Look.ROUTE_END_DOT, color, true, -1.0, true)


# ---------- 动作序号圆 ----------

static func _draw_dots(canvas: CanvasItem, item: Dictionary, blocked: Array, font: Font) -> void:
	for dot in item.dots:
		var spot: Vector2 = to_px(dot.pos)
		var placed: Vector2 = _avoid(spot, blocked)
		if placed.distance_to(spot) > 0.5:
			canvas.draw_line(spot, placed, Color(item.color.r, item.color.g, item.color.b, 0.85),
				Look.ROUTE_LEADER_W, true)
		blocked.append({"pos": placed, "r": Look.ROUTE_DOT_RADIUS + 4.0})
		canvas.draw_circle(placed, Look.ROUTE_DOT_RADIUS, item.color, true, -1.0, true)
		Paint.ring(canvas, placed, Look.ROUTE_DOT_RADIUS, Look.CHAR_INK,
			Look.ROUTE_DOT_OUTLINE)
		var base: float = Paint.baseline_for_center(font, placed.y, Look.ROUTE_DOT_FONT)
		Paint.text_center(canvas, font, placed.x, base, str(int(dot.number)),
			Look.ROUTE_DOT_FONT, Look.TEXT_DARK)


static func _avoid(spot: Vector2, blocked: Array) -> Vector2:
	# 压在别人或标记上就挪开，留一条短引线。
	var p: Vector2 = spot
	for step in 8:
		var hit: Variant = null
		for b in blocked:
			var bp: Vector2 = b.pos
			if p.distance_to(bp) < Look.ROUTE_DOT_RADIUS + float(b.r) + 2.0:
				hit = b
				break
		if hit == null:
			return p
		var away: Vector2 = p - hit.pos
		if away.length() < 0.01:
			away = Vector2(1, 0)
		p = hit.pos + away.normalized() * (Look.ROUTE_DOT_RADIUS + float(hit.r) + 5.0)
	return p
