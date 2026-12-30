extends Node2D

# 按钮条上头冒的一句话：出来停两秒，最后半秒淡掉。字由主场景填，这里只管画。

const Look = preload("res://ui/look.gd")
const Panels = preload("res://ui/look_panels.gd")
const Paint = preload("res://ui/paint.gd")

var text: String = ""
# 还剩多少秒，到零就不画了。
var left: float = 0.0


func say(message: String) -> void:
	text = message
	left = Panels.TOAST_HOLD
	queue_redraw()


func clear() -> void:
	text = ""
	left = 0.0
	queue_redraw()


func _draw() -> void:
	if text == "" or left <= 0.0:
		return
	var font := Look.font()
	var text_w: float = Paint.text_width(font, text, Panels.TOAST_FONT)
	var w: float = maxf(text_w + Panels.TOAST_PAD_X * 2.0, Panels.TOAST_MIN_W)
	var rect := Rect2(Panels.TOAST_CENTER_X - w * 0.5,
		Panels.TOAST_CENTER_Y - Panels.TOAST_BOX_H * 0.5, w, Panels.TOAST_BOX_H)
	var a: float = clampf(left / Panels.TOAST_FADE, 0.0, 1.0)
	var shadow := Rect2(rect.position + Vector2(0.0, Panels.TOAST_SHADOW_DY), rect.size)
	Paint.fill_round(self, shadow, Panels.TOAST_RADIUS,
		Color(Panels.TOAST_SHADOW, Panels.TOAST_SHADOW.a * a))
	Paint.fill_round(self, rect, Panels.TOAST_RADIUS, Color(Panels.TOAST_FILL, Panels.TOAST_FILL.a * a))
	Paint.stroke_round(self, rect, Panels.TOAST_RADIUS, Color(Panels.TOAST_LINE, a),
		Panels.TOAST_BORDER)
	var base: float = Paint.baseline_for_center(font, Panels.TOAST_CENTER_Y, Panels.TOAST_FONT)
	Paint.text_center(self, font, Panels.TOAST_CENTER_X, base, text, Panels.TOAST_FONT,
		Color(Panels.TOAST_TEXT, a))
