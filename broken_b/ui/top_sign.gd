extends Node2D

# 顶上那块牌子：左半边显示暂停还是进行中，右半边是小钟和剩余时间。
# 剩余时间直接读快照里的秒数，这里不算时间。

const Look = preload("res://ui/look.gd")
const Paint = preload("res://ui/paint.gd")

var sim = null


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	var snap: Dictionary = sim.snapshot()
	var font := Look.font()
	var rect: Rect2 = Look.SIGN_RECT
	var shadow := Rect2(rect.position + Vector2(0.0, Look.SIGN_SHADOW_DY), rect.size)
	Paint.fill_round(self, shadow, Look.SIGN_RADIUS, Look.SIGN_SHADOW_COLOR)
	Paint.fill_round(self, rect, Look.SIGN_RADIUS, Look.PLATE)
	Paint.stroke_round(self, rect, Look.SIGN_RADIUS, Look.PLATE_LINE, Look.SIGN_BORDER)
	# 上沿一道细亮边。
	var top_y: float = rect.position.y + Look.SIGN_TOP_HI_W * 0.5 + 0.4
	Paint.line(self, Vector2(rect.position.x + Look.SIGN_RADIUS, top_y),
		Vector2(rect.end.x - Look.SIGN_RADIUS, top_y), Look.SIGN_TOP_HI, Look.SIGN_TOP_HI_W)
	var mid_y: float = rect.position.y + rect.size.y * 0.5
	# 正中间一根竖分隔线。
	Paint.line(self, Vector2(Look.SIGN_SPLIT_X, mid_y - Look.SIGN_SPLIT_H * 0.5),
		Vector2(Look.SIGN_SPLIT_X, mid_y + Look.SIGN_SPLIT_H * 0.5), Look.SIGN_SPLIT_COLOR,
		Look.SIGN_SPLIT_W)
	_draw_state_half(bool(snap.paused), font, mid_y, rect)
	_draw_time_half(float(snap.remaining_seconds), font, mid_y, rect)


func _draw_state_half(paused: bool, font: Font, mid_y: float, rect: Rect2) -> void:
	var label: String = "已暂停" if paused else "进行中"
	var text_w: float = Paint.text_width(font, label, Look.SIGN_FONT)
	var total_w: float = Look.SIGN_ICON_W + Look.SIGN_ICON_GAP + text_w
	var left_center: float = (rect.position.x + Look.SIGN_SPLIT_X) * 0.5
	var start_x: float = left_center - total_w * 0.5
	if paused:
		# 两道黄竖杠。
		var bar_top: float = mid_y - Look.SIGN_BAR_H * 0.5
		var bar_x: float = start_x + (Look.SIGN_ICON_W - (Look.SIGN_BAR_W * 2.0 + Look.SIGN_BAR_GAP)) * 0.5
		Paint.fill_round(self, Rect2(bar_x, bar_top, Look.SIGN_BAR_W, Look.SIGN_BAR_H),
			2.0, Look.LOCK_YELLOW)
		Paint.fill_round(self, Rect2(bar_x + Look.SIGN_BAR_W + Look.SIGN_BAR_GAP, bar_top,
			Look.SIGN_BAR_W, Look.SIGN_BAR_H), 2.0, Look.LOCK_YELLOW)
	else:
		# 没暂停就换成三角。
		var tri := PackedVector2Array([
			Vector2(start_x + 2.0, mid_y - Look.SIGN_BAR_H * 0.5),
			Vector2(start_x + Look.SIGN_ICON_W, mid_y),
			Vector2(start_x + 2.0, mid_y + Look.SIGN_BAR_H * 0.5),
		])
		draw_colored_polygon(tri, Look.MEDIC)
	var base: float = Paint.baseline_for_center(font, mid_y, Look.SIGN_FONT)
	Paint.text_left(self, font, start_x + Look.SIGN_ICON_W + Look.SIGN_ICON_GAP, base,
		label, Look.SIGN_FONT, Look.TEXT)


func _draw_time_half(remaining_seconds: float, font: Font, mid_y: float, rect: Rect2) -> void:
	# 剩下不到一秒也按一秒算，向上取整，走到零就是 00:00。
	var total_seconds: int = maxi(0, int(ceil(remaining_seconds)))
	var text: String = "%02d:%02d" % [total_seconds / 60, total_seconds % 60]
	var text_w: float = Paint.text_width(font, text, Look.SIGN_FONT)
	var clock_d: float = Look.SIGN_CLOCK_RADIUS * 2.0
	var total_w: float = clock_d + Look.SIGN_ICON_GAP + text_w
	var right_center: float = (Look.SIGN_SPLIT_X + rect.end.x) * 0.5
	var start_x: float = right_center - total_w * 0.5
	var clock_c := Vector2(start_x + Look.SIGN_CLOCK_RADIUS, mid_y)
	Paint.ring(self, clock_c, Look.SIGN_CLOCK_RADIUS, Look.LIT, Look.SIGN_CLOCK_WIDTH)
	Paint.line(self, clock_c, clock_c + Vector2(0.0, -Look.SIGN_CLOCK_RADIUS * 0.62),
		Look.LIT, Look.SIGN_CLOCK_WIDTH)
	Paint.line(self, clock_c, clock_c + Vector2(Look.SIGN_CLOCK_RADIUS * 0.5, 1.0),
		Look.LIT, Look.SIGN_CLOCK_WIDTH)
	var base: float = Paint.baseline_for_center(font, mid_y, Look.SIGN_FONT)
	Paint.text_left(self, font, start_x + clock_d + Look.SIGN_ICON_GAP, base, text,
		Look.SIGN_FONT, Look.TEXT)
