extends Node2D

# 地图右边空地上的小喇叭：按一下把声音关掉，再按一下开回来。键盘 M 也接这里。

const Look = preload("res://ui/look.gd")
const Panels = preload("res://ui/look_panels.gd")
const Paint = preload("res://ui/paint.gd")

var muted: bool = false
var pressed: bool = false


func _ready() -> void:
	queue_redraw()


func center_of() -> Vector2:
	return Panels.SOUND_BTN_RECT.position + Panels.SOUND_BTN_RECT.size * 0.5


func hit(pos: Vector2) -> bool:
	return Panels.SOUND_BTN_RECT.has_point(pos)


func _draw() -> void:
	var rect: Rect2 = Panels.SOUND_BTN_RECT
	if pressed:
		rect.position.y += Panels.CORNER_BTN_PRESS_DY
	var center: Vector2 = rect.position + rect.size * 0.5
	Paint.dot(self, center, Panels.CORNER_BTN_RADIUS, Panels.CORNER_BTN_FILL)
	Paint.ring(self, center, Panels.CORNER_BTN_RADIUS - Panels.CORNER_BTN_BORDER * 0.5,
		Panels.CORNER_BTN_LINE, Panels.CORNER_BTN_BORDER)
	_draw_horn(center)
	if muted:
		_draw_slash(center)
	else:
		_draw_waves(center)


func _draw_horn(center: Vector2) -> void:
	# 左边一个小方口，右边一个朝外张开的喇叭口。
	var box := Rect2(center.x - Panels.SPEAKER_HORN - Panels.SPEAKER_BOX.x * 0.5,
		center.y - Panels.SPEAKER_BOX.y * 0.5, Panels.SPEAKER_BOX.x, Panels.SPEAKER_BOX.y)
	Paint.fill_round(self, box, 1.5, Panels.CORNER_BTN_GLYPH)
	var x0: float = box.end.x
	var horn := PackedVector2Array([
		Vector2(x0, center.y - Panels.SPEAKER_BOX.y * 0.34),
		Vector2(x0 + Panels.SPEAKER_HORN, center.y - Panels.SPEAKER_BOX.y * 0.8),
		Vector2(x0 + Panels.SPEAKER_HORN, center.y + Panels.SPEAKER_BOX.y * 0.8),
		Vector2(x0, center.y + Panels.SPEAKER_BOX.y * 0.34),
	])
	draw_colored_polygon(horn, Panels.CORNER_BTN_GLYPH)


func _draw_waves(center: Vector2) -> void:
	var origin := Vector2(center.x + Panels.SPEAKER_HORN - 1.0, center.y)
	for i in 2:
		var r: float = Panels.SPEAKER_WAVE_R if i == 0 else Panels.SPEAKER_WAVE2_R
		Paint.arc(self, origin, r, -0.72, 0.72, Panels.CORNER_BTN_GLYPH, Panels.SPEAKER_WAVE_W, 10)


func _draw_slash(center: Vector2) -> void:
	var span: float = Panels.SPEAKER_SLASH_SPAN
	Paint.line(self, center + Vector2(-span, -span), center + Vector2(span, span),
		Look.TAG_ALERT, Panels.SPEAKER_SLASH_W)
