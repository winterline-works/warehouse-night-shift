extends RefCounted

# 画画用的公共笔法：椭圆、圆角块、弧带、粗线和叶片，整套人物共用这一份。
# 坐标用「稿子单位」写，落到画布时按 origin、scale 和整体倾角换算；
# 颜色和尺寸一律由调用方从 look.gd 取，这里不藏配色。

const Look = preload("res://ui/look.gd")
const Art = preload("res://ui/look_art.gd")
const Paint = preload("res://ui/paint.gd")

var cv: CanvasItem
var c: Vector2 = Vector2.ZERO
# 稿子上的哪一点落在画布上的 c 处。
var origin: Vector2 = Vector2.ZERO
var s: float = 1.0
# 整件东西绕 c 顺时针转几度。
var rot_deg: float = 0.0
var detail: bool = false
var lw_out: float = 0.0
var lw_in: float = 0.0
var ink: Color = Art.ART_INK
# 稿子的两个轴向各自再拉多少倍，平时不拉。
var stretch: Vector2 = Vector2.ONE
# 主体色向 fade_to 混多少，墨色不跟着淡。
var fade: float = 0.0
var fade_to: Color = Look.BG


func setup(canvas: CanvasItem, center: Vector2, scale: float, is_detail: bool,
		base_ink: Color) -> void:
	cv = canvas
	c = center
	s = scale
	detail = is_detail
	ink = base_ink


# ---------- 坐标和基础形状 ----------

func _p(p: Vector2) -> Vector2:
	var local: Vector2 = (p - origin) * s * stretch
	if rot_deg != 0.0:
		local = _rot(local, rot_deg)
	return c + local


func _fade(col: Color) -> Color:
	if fade <= 0.0:
		return col
	var out: Color = col.lerp(fade_to, fade)
	out.a = col.a
	return out


func _d(px: float) -> float:
	return px / s


func _rot(p: Vector2, deg: float) -> Vector2:
	var a: float = deg_to_rad(deg)
	return Vector2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a))


func _ellipse_pts(center: Vector2, radii: Vector2, deg: float = 0.0,
		steps: int = 26) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps:
		var a: float = TAU * float(i) / float(steps)
		var local := Vector2(cos(a) * radii.x, sin(a) * radii.y)
		out.append(_p(center + _rot(local, deg)))
	return out


func _arc_pts(center: Vector2, radii: Vector2, from_a: float, to_a: float,
		steps: int = 20) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps + 1:
		var a: float = from_a + (to_a - from_a) * float(i) / float(steps)
		out.append(_p(center + Vector2(cos(a) * radii.x, sin(a) * radii.y)))
	return out


func _rrect_pts(center: Vector2, size: Vector2, radius: float, deg: float = 0.0) -> PackedVector2Array:
	var local := Paint.round_points(Rect2(-size * 0.5, size), radius, 6)
	var out := PackedVector2Array()
	for p in local:
		out.append(_p(center + _rot(p, deg)))
	return out


func _poly(pts_d: PackedVector2Array, color: Color, ink_w: float = 0.0) -> void:
	var pts := PackedVector2Array()
	for p in pts_d:
		pts.append(_p(p))
	cv.draw_colored_polygon(pts, _fade(color))
	if ink_w > 0.0 and pts.size() > 1:
		var loop := PackedVector2Array(pts)
		loop.append(pts[0])
		cv.draw_polyline(loop, ink, ink_w, true)


func _ellipse(center: Vector2, radii: Vector2, color: Color, ink_w: float = 0.0,
		deg: float = 0.0, steps: int = 26) -> void:
	if ink_w > 0.0:
		cv.draw_colored_polygon(_ellipse_pts(center, radii, deg, steps), ink)
		var d: float = _d(ink_w)
		cv.draw_colored_polygon(_ellipse_pts(center,
			Vector2(maxf(radii.x - d, 0.2), maxf(radii.y - d, 0.2)), deg, steps), _fade(color))
	else:
		cv.draw_colored_polygon(_ellipse_pts(center, radii, deg, steps), _fade(color))


func _rrect(center: Vector2, size: Vector2, radius: float, deg: float, color: Color,
		ink_w: float = 0.0) -> void:
	if ink_w > 0.0:
		cv.draw_colored_polygon(_rrect_pts(center, size, radius, deg), ink)
		var d: float = _d(ink_w)
		cv.draw_colored_polygon(_rrect_pts(center,
			Vector2(maxf(size.x - 2.0 * d, 0.2), maxf(size.y - 2.0 * d, 0.2)),
			maxf(radius - d, 0.0), deg), _fade(color))
	else:
		cv.draw_colored_polygon(_rrect_pts(center, size, radius, deg), _fade(color))


func _group(parts: Array, ink_w: float) -> void:
	# 连在一起的衣服一次包外轮廓：先把每块都用墨色铺满，再盖各自的颜色，内部不留第二道线。
	var d: float = _d(ink_w)
	for part in parts:
		cv.draw_colored_polygon(_rrect_pts(part[0], part[1], part[2], part[3]), ink)
	for part in parts:
		var size: Vector2 = part[1]
		var radius: float = part[2]
		cv.draw_colored_polygon(_rrect_pts(part[0],
			Vector2(maxf(size.x - 2.0 * d, 0.2), maxf(size.y - 2.0 * d, 0.2)),
			maxf(radius - d, 0.0), part[3]), _fade(part[4]))


func _line(pts_d: Array, width_d: float, color: Color, ink_w: float = 0.0) -> void:
	var pts := PackedVector2Array()
	for p in pts_d:
		pts.append(_p(p))
	var w: float = width_d * s
	if pts.size() < 2:
		return
	if ink_w > 0.0:
		_stroke(pts, w, ink)
		_stroke(pts, maxf(w - 2.0 * ink_w, 0.4), _fade(color))
	else:
		_stroke(pts, w, _fade(color))


func _stroke(pts: PackedVector2Array, width: float, color: Color) -> void:
	cv.draw_polyline(pts, color, width, true)
	_caps(pts, width * 0.5, color)


func _caps(pts: PackedVector2Array, radius: float, color: Color) -> void:
	for p in pts:
		cv.draw_circle(p, radius, color, true, -1.0, true)


func _arc(center: Vector2, radii: Vector2, from_a: float, to_a: float, width_d: float,
		color: Color, steps: int = 16) -> void:
	# 不带墨边的弧带，线端圆。
	var pts := _arc_pts(center, radii, from_a, to_a, steps)
	_stroke(pts, width_d * s, _fade(color))


func _bezier(a: Vector2, b: Vector2, ctrl: Vector2, steps: int = 10) -> Array:
	var out: Array = []
	for i in steps + 1:
		var t: float = float(i) / float(steps)
		var u: float = 1.0 - t
		out.append(a * (u * u) + ctrl * (2.0 * u * t) + b * (t * t))
	return out


func _leaf_pts(base: Vector2, tip: Vector2, width: float, bend: float,
		steps: int = 10) -> PackedVector2Array:
	var axis: Vector2 = tip - base
	if axis.length() < 0.001:
		return PackedVector2Array()
	var dir: Vector2 = axis.normalized()
	var perp := Vector2(-dir.y, dir.x)
	var left: Array = []
	var right: Array = []
	for i in steps + 1:
		var t: float = float(i) / float(steps)
		var mid: Vector2 = base + axis * t + perp * (bend * sin(t * PI))
		var half: float = width * 0.5 * pow(maxf(1.0 - t, 0.0), 0.55)
		left.append(mid + perp * half)
		right.append(mid - perp * half)
	var out := PackedVector2Array()
	for p in left:
		out.append(p)
	for i in range(steps, -1, -1):
		out.append(right[i])
	return out


func _leaf(base: Vector2, tip: Vector2, width: float, bend: float, color: Color,
		ink_w: float = 0.0) -> void:
	_poly(_leaf_pts(base, tip, width, bend), color, ink_w)


func _dome(center: Vector2, radii: Vector2, color: Color, ink_w: float) -> void:
	# 上半椭圆接一条平底，平底会被帽檐盖住；描边只描弧顶和两侧，不画水平直径。
	var outer := _arc_pts(center, radii, PI, TAU, 24)
	cv.draw_colored_polygon(outer, ink if ink_w > 0.0 else _fade(color))
	if ink_w > 0.0:
		var d: float = _d(ink_w)
		var inner := _arc_pts(center, radii - Vector2(d, d), PI, TAU, 24)
		cv.draw_colored_polygon(inner, _fade(color))


func _shadow(offset: Vector2, size: Vector2, color: Color, alpha: float) -> void:
	# 脚下的椭圆暗影，offset 是最终像素，不随稿子缩放。
	var col := Color(color.r, color.g, color.b, alpha)
	var pts := PackedVector2Array()
	var mid: Vector2 = c + offset
	for i in 20:
		var a: float = TAU * float(i) / 20.0
		pts.append(mid + Vector2(cos(a) * size.x * 0.5, sin(a) * size.y * 0.5))
	cv.draw_colored_polygon(pts, col)


func _push(pivot: Vector2, deg: float) -> Array:
	# 临时换一套坐标系：以 pivot 为原点再转 deg 度，先记下原样好还原。
	var saved: Array = [c, origin, rot_deg]
	var world: Vector2 = _p(pivot)
	c = world
	origin = pivot
	rot_deg += deg
	return saved


func _pop(saved: Array) -> void:
	c = saved[0]
	origin = saved[1]
	rot_deg = saved[2]
