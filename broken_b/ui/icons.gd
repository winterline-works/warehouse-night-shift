extends RefCounted

# 按钮上的线条小图标。每个都画在中心为原点、半边长 size/2 的方框里，
# 线宽统一 2.6，端头都是圆的。

const Look = preload("res://ui/look.gd")


static func draw_icon(canvas: CanvasItem, icon: String, center: Vector2, size: float,
		color: Color) -> void:
	match icon:
		"walk":
			_walk(canvas, center, size, color)
		"run":
			_run(canvas, center, size, color)
		"crouch":
			_crouch(canvas, center, size, color)
		"open_door":
			_open_door(canvas, center, size, color)
		"revive":
			_revive(canvas, center, size, color)
		"unlock":
			_unlock(canvas, center, size, color)
		"breaker":
			_breaker(canvas, center, size, color)
		"flashlight":
			_flashlight(canvas, center, size, color)
		"undo":
			_undo(canvas, center, size, color)
		"pause":
			_pause(canvas, center, size, color)
		"resume":
			_resume(canvas, center, size, color)
		"restart":
			_restart(canvas, center, size, color)


static func _p(center: Vector2, half: float, x: float, y: float) -> Vector2:
	return center + Vector2(x, y) * half


static func _seg(canvas: CanvasItem, center: Vector2, half: float, ax: float, ay: float,
		bx: float, by: float, color: Color, w: float) -> void:
	_line(canvas, _p(center, half, ax, ay), _p(center, half, bx, by), color, w)


static func _line(canvas: CanvasItem, a: Vector2, b: Vector2, color: Color, w: float) -> void:
	canvas.draw_line(a, b, color, w, true)
	canvas.draw_circle(a, w * 0.5, color, true, -1.0, true)
	canvas.draw_circle(b, w * 0.5, color, true, -1.0, true)


static func _path(canvas: CanvasItem, center: Vector2, half: float, coords: Array,
		color: Color, w: float, closed: bool = false) -> void:
	var pts: Array = []
	for c in coords:
		pts.append(_p(center, half, c[0], c[1]))
	if closed:
		pts.append(pts[0])
	for i in range(pts.size() - 1):
		_line(canvas, pts[i], pts[i + 1], color, w)


static func _head(canvas: CanvasItem, center: Vector2, half: float, x: float, y: float,
		r: float, color: Color) -> void:
	canvas.draw_circle(_p(center, half, x, y), r * half, color, true, -1.0, true)


static func _arc(canvas: CanvasItem, center: Vector2, radius: float, from_a: float, to_a: float,
		color: Color, w: float, steps: int = 16) -> void:
	var pts: Array = []
	for i in steps + 1:
		var a: float = from_a + (to_a - from_a) * float(i) / float(steps)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	for i in range(pts.size() - 1):
		_line(canvas, pts[i], pts[i + 1], color, w)


static func _arrow(canvas: CanvasItem, tip: Vector2, dir: Vector2, length: float, color: Color,
		w: float) -> void:
	var back: Vector2 = (-dir).normalized()
	for turn in [-0.55, 0.55]:
		_line(canvas, tip, tip + back.rotated(turn) * length, color, w)


# ---------- 三种步态 ----------

static func _walk(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	# 走：躯干竖直，两腿前后迈开。
	var half: float = size * 0.5
	var w: float = Look.BTN_ICON_LINE
	_head(canvas, center, half, 0.0, -0.66, 0.24, color)
	_seg(canvas, center, half, 0.0, -0.4, 0.0, 0.14, color, w)
	_seg(canvas, center, half, 0.0, 0.14, -0.34, 0.8, color, w)
	_seg(canvas, center, half, 0.0, 0.14, 0.34, 0.8, color, w)
	_seg(canvas, center, half, 0.0, -0.28, -0.4, 0.04, color, w)
	_seg(canvas, center, half, 0.0, -0.28, 0.4, 0.04, color, w)


static func _run(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	# 跑：整个人往前倾 28 度，后面追两条 6 像素的速度线。
	var half: float = size * 0.5
	var w: float = Look.BTN_ICON_LINE
	var lean: float = deg_to_rad(28.0)
	var shoulder: Vector2 = _p(center, half, 0.2, 0.04)
	var head: Vector2 = shoulder + Vector2(sin(lean), -cos(lean)) * half * 0.62
	canvas.draw_circle(head, half * 0.24, color, true, -1.0, true)
	_line(canvas, shoulder, shoulder + Vector2(-sin(lean), cos(lean)) * half * 0.5, color, w)
	var hip: Vector2 = shoulder + Vector2(-sin(lean), cos(lean)) * half * 0.5
	_line(canvas, hip, hip + Vector2(-0.34, 0.62) * half, color, w)
	_line(canvas, hip, hip + Vector2(0.4, 0.5) * half, color, w)
	_line(canvas, shoulder, shoulder + Vector2(0.4, 0.22) * half, color, w)
	_line(canvas, shoulder, shoulder + Vector2(-0.34, 0.3) * half, color, w)
	var speed: float = 6.0 / half
	for yy in [-0.42, -0.12]:
		_seg(canvas, center, half, -0.86, yy, -0.86 + speed, yy, color, w)


static func _crouch(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	# 蹲：头往下压 5 像素，膝盖折起来。
	var half: float = size * 0.5
	var w: float = Look.BTN_ICON_LINE
	var drop: float = 5.0 / half
	_head(canvas, center, half, -0.16, -0.62 + drop, 0.23, color)
	_seg(canvas, center, half, -0.12, -0.38 + drop, 0.1, 0.12, color, w)
	_seg(canvas, center, half, 0.1, 0.12, 0.46, 0.24, color, w)
	_seg(canvas, center, half, 0.46, 0.24, 0.42, 0.66, color, w)
	_seg(canvas, center, half, 0.1, 0.12, -0.28, 0.6, color, w)
	_seg(canvas, center, half, -0.12, -0.34 + drop, 0.36, -0.14 + drop, color, w)


# ---------- 五个动作 ----------

static func _open_door(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	var half: float = size * 0.5
	var w: float = Look.BTN_ICON_LINE
	var door := Rect2(_p(center, half, -0.74, -0.8), Vector2(0.56 * half, 1.6 * half))
	_path(canvas, center, half, [
		[-0.74, -0.8], [-0.18, -0.8], [-0.18, 0.8], [-0.74, 0.8]], color, w, true)
	_head(canvas, center, half, -0.38, 0.06, 0.07, color)
	_seg(canvas, center, half, 0.06, 0.0, 0.72, 0.0, color, w)
	_arrow(canvas, _p(center, half, 0.72, 0.0), Vector2(1, 0), 0.32 * half, color, w)


static func _revive(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	var half: float = size * 0.5
	var w: float = Look.BTN_ICON_LINE
	_head(canvas, center, half, -0.36, -0.6, 0.22, color)
	_seg(canvas, center, half, -0.38, -0.34, -0.42, 0.12, color, w)
	_seg(canvas, center, half, -0.42, 0.12, -0.62, 0.72, color, w)
	_seg(canvas, center, half, -0.42, 0.12, -0.16, 0.72, color, w)
	_seg(canvas, center, half, -0.34, -0.26, 0.04, -0.12, color, w)
	var cx: float = 0.5
	var cy: float = -0.36
	_seg(canvas, center, half, cx - 0.32, cy, cx + 0.32, cy, color, w)
	_seg(canvas, center, half, cx, cy - 0.34, cx, cy + 0.34, color, w)


static func _unlock(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	var half: float = size * 0.5
	var w: float = Look.BTN_ICON_LINE
	var body := Rect2(_p(center, half, -0.56, 0.04), Vector2(0.92 * half, 0.72 * half))
	_path(canvas, center, half, [
		[-0.56, 0.04], [0.36, 0.04], [0.36, 0.76], [-0.56, 0.76]], color, w, true)
	# 开口的锁梁：右边抬起来留一道口。
	var arc_c: Vector2 = _p(center, half, -0.1, 0.04)
	_arc(canvas, arc_c, 0.32 * half, PI, TAU * 0.92, color, w, 14)
	_head(canvas, center, half, -0.1, 0.38, 0.1, color)


static func _breaker(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	var half: float = size * 0.5
	var w: float = Look.BTN_ICON_LINE
	_path(canvas, center, half, [
		[0.16, -0.86], [-0.42, 0.06], [-0.02, 0.06],
		[-0.16, 0.86], [0.44, -0.12], [0.04, -0.12],
	], color, w, true)


static func _flashlight(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	var half: float = size * 0.5
	var w: float = Look.BTN_ICON_LINE
	var body := Rect2(_p(center, half, -0.78, -0.2), Vector2(0.84 * half, 0.4 * half))
	_path(canvas, center, half, [
		[-0.78, -0.2], [-0.02, -0.2], [-0.02, 0.2], [-0.78, 0.2]], color, w, true)
	_seg(canvas, center, half, 0.08, -0.32, 0.58, -0.56, color, w)
	_seg(canvas, center, half, 0.08, 0.32, 0.58, 0.56, color, w)
	_seg(canvas, center, half, 0.14, 0.0, 0.78, 0.0, color, w)


# ---------- 三个控制 ----------

static func _undo(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	# 回弯箭头：从右下往上绕个半圈，折回左边带箭头。
	var half: float = size * 0.5
	var w: float = Look.BTN_ICON_LINE
	_seg(canvas, center, half, 0.5, 0.78, 0.5, 0.12, color, w)
	_arc(canvas, _p(center, half, 0.0, 0.12), 0.5 * half, 0.0, PI, color, w, 14)
	_seg(canvas, center, half, -0.5, 0.12, -0.5, -0.3, color, w)
	_arrow(canvas, _p(center, half, -0.5, -0.3), Vector2(0, -1), 0.34 * half, color, w)


static func _pause(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	var half: float = size * 0.5
	var bar_w: float = 0.24 * half
	var bar_h: float = 1.16 * half
	var top: float = center.y - bar_h * 0.5
	var left_x: float = center.x - 0.36 * half
	var right_x: float = center.x + 0.12 * half
	for cx in [left_x, right_x]:
		canvas.draw_rect(Rect2(cx, top, bar_w, bar_h), color)


static func _resume(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	var half: float = size * 0.5
	var tri := PackedVector2Array([
		_p(center, half, -0.34, -0.62),
		_p(center, half, 0.56, 0.0),
		_p(center, half, -0.34, 0.62),
	])
	canvas.draw_colored_polygon(tri, color)


static func _restart(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	# 290 度的圆箭头。
	var half: float = size * 0.5
	var w: float = Look.BTN_ICON_LINE
	var radius: float = 0.56 * half
	var from_angle: float = -PI * 0.5
	var sweep: float = deg_to_rad(290.0)
	var to_angle: float = from_angle + sweep
	_arc(canvas, center, radius, from_angle, to_angle, color, w, 24)
	var tip: Vector2 = center + Vector2(cos(to_angle), sin(to_angle)) * radius
	var dir := Vector2(-sin(to_angle), cos(to_angle))
	_arrow(canvas, tip, dir, radius * 0.52, color, w)
