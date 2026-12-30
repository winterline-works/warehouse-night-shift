extends RefCounted

# 画形状的小工具。颜色和尺寸都由调用方传进来，这里不藏配色。

static func round_points(rect: Rect2, radius: float, seg: int = 6) -> PackedVector2Array:
	# 圆角矩形的轮廓点，顺时针一圈，起点在右上角弧的顶端。
	var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	if r <= 0.0:
		pts.append(rect.position)
		pts.append(rect.position + Vector2(rect.size.x, 0.0))
		pts.append(rect.position + rect.size)
		pts.append(rect.position + Vector2(0.0, rect.size.y))
		return pts
	var corners: Array = [
		[Vector2(rect.end.x - r, rect.position.y + r), -PI * 0.5],
		[Vector2(rect.end.x - r, rect.end.y - r), 0.0],
		[Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5],
		[Vector2(rect.position.x + r, rect.position.y + r), PI],
	]
	for corner in corners:
		var c: Vector2 = corner[0]
		var start: float = corner[1]
		for i in seg + 1:
			var a: float = start + PI * 0.5 * float(i) / float(seg)
			pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


static func fill_round(canvas: CanvasItem, rect: Rect2, radius: float, color: Color) -> void:
	canvas.draw_colored_polygon(round_points(rect, radius), color)


static func fill_round_gradient(canvas: CanvasItem, rect: Rect2, radius: float,
		top: Color, bottom: Color) -> void:
	# 上深下浅的圆角方块：顶点色按 y 在上下两个颜色中间插值。
	var pts := round_points(rect, radius)
	var colors := PackedColorArray()
	var span: float = maxf(rect.size.y, 0.001)
	for p in pts:
		var t: float = clampf((p.y - rect.position.y) / span, 0.0, 1.0)
		colors.append(top.lerp(bottom, t))
	canvas.draw_polygon(pts, colors)


static func stroke_round(canvas: CanvasItem, rect: Rect2, radius: float, color: Color,
		width: float, seg: int = 6) -> void:
	# 描边整个落在 rect 里面，边线和尺寸对得上。
	var inset: float = width * 0.5
	var inner := Rect2(rect.position + Vector2(inset, inset), rect.size - Vector2(width, width))
	var inner_radius: float = maxf(radius - inset, 0.0)
	var pts := round_points(inner, inner_radius, seg)
	var loop := PackedVector2Array(pts)
	loop.append(pts[0])
	canvas.draw_polyline(loop, color, width, true)


static func line(canvas: CanvasItem, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	canvas.draw_line(a, b, color, width, true)


static func polyline(canvas: CanvasItem, pts: PackedVector2Array, color: Color, width: float,
		closed: bool = false) -> void:
	var out := PackedVector2Array(pts)
	if closed and pts.size() > 0:
		out.append(pts[0])
	canvas.draw_polyline(out, color, width, true)


static func dot(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_circle(center, radius, color, true, -1.0, true)


static func ring(canvas: CanvasItem, center: Vector2, radius: float, color: Color, width: float) -> void:
	canvas.draw_arc(center, radius, 0.0, TAU, 28, color, width, true)


static func arc(canvas: CanvasItem, center: Vector2, radius: float, from_angle: float,
		to_angle: float, color: Color, width: float, steps: int = 16) -> void:
	canvas.draw_arc(center, radius, from_angle, to_angle, steps, color, width, true)


static func text_width(font: Font, s: String, size: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func text_left(canvas: CanvasItem, font: Font, x: float, baseline_y: float, s: String,
		size: int, color: Color) -> void:
	canvas.draw_string(font, Vector2(x, baseline_y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func text_center(canvas: CanvasItem, font: Font, center_x: float, baseline_y: float,
		s: String, size: int, color: Color) -> void:
	var w: float = text_width(font, s, size)
	canvas.draw_string(font, Vector2(center_x - w * 0.5, baseline_y), s,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func baseline_for_center(font: Font, center_y: float, size: int) -> float:
	# 让一行字在竖直方向上看起来居中时的基线位置。
	return center_y + (font.get_ascent(size) - font.get_descent(size)) * 0.5
