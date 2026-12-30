extends Node2D

# 重开这一局的问话：整屏压暗，中间一块牌子问一句，下面两个大按钮。
# 只管画和辨认点到哪个按钮，真重开由主场景去做。

const Look = preload("res://ui/look.gd")
const Panels = preload("res://ui/look_panels.gd")
const Paint = preload("res://ui/paint.gd")

const PROMPT := "重开这一局？"
const LABELS := {"restart": "重开", "cancel": "取消"}

var open: bool = false
# 正按着的那个按钮，松开就清掉。
var pressed: String = ""


func _ready() -> void:
	queue_redraw()


func button_rects() -> Dictionary:
	var panel: Rect2 = Panels.MODAL_RECT
	var total: float = Panels.MODAL_BTN_SIZE.x * 2.0 + Panels.MODAL_BTN_GAP
	var x: float = panel.position.x + (panel.size.x - total) * 0.5
	var y: float = panel.position.y + Panels.MODAL_BTN_DY
	return {
		"restart": Rect2(x, y, Panels.MODAL_BTN_SIZE.x, Panels.MODAL_BTN_SIZE.y),
		"cancel": Rect2(x + Panels.MODAL_BTN_SIZE.x + Panels.MODAL_BTN_GAP, y,
			Panels.MODAL_BTN_SIZE.x, Panels.MODAL_BTN_SIZE.y),
	}


func center_of(which: String) -> Vector2:
	var rect: Rect2 = button_rects().get(which, Rect2())
	return rect.position + rect.size * 0.5


func hit(pos: Vector2) -> String:
	if not open:
		return ""
	for which in button_rects().keys():
		if button_rects()[which].has_point(pos):
			return str(which)
	return ""


func _draw() -> void:
	if not open:
		return
	var font := Look.font()
	draw_rect(Rect2(Vector2.ZERO, Look.CANVAS), Panels.MODAL_VEIL)
	var rect: Rect2 = Panels.MODAL_RECT
	var shadow := Rect2(rect.position + Vector2(0.0, Panels.MODAL_SHADOW_DY), rect.size)
	Paint.fill_round(self, shadow, Panels.MODAL_RADIUS, Panels.MODAL_SHADOW)
	Paint.fill_round(self, rect, Panels.MODAL_RADIUS, Panels.MODAL_FILL)
	Paint.stroke_round(self, rect, Panels.MODAL_RADIUS, Panels.MODAL_LINE, Panels.MODAL_BORDER)
	var prompt_y: float = rect.position.y + Panels.MODAL_PROMPT_DY
	var base: float = Paint.baseline_for_center(font, prompt_y, Panels.MODAL_PROMPT_FONT)
	Paint.text_center(self, font, rect.position.x + rect.size.x * 0.5, base, PROMPT,
		Panels.MODAL_PROMPT_FONT, Look.TEXT)
	for which in ["restart", "cancel"]:
		_draw_button(which, font)


func _draw_button(which: String, font: Font) -> void:
	var rect: Rect2 = button_rects()[which]
	var down: bool = pressed == which
	if down:
		rect.position.y += Panels.BTN_PRESS_DY
	else:
		var shadow := Rect2(rect.position + Vector2(0.0, Look.BTN_SHADOW_DY), rect.size)
		Paint.fill_round(self, shadow, Panels.MODAL_BTN_RADIUS, Look.BTN_SHADOW)
	if which == "restart":
		Paint.fill_round(self, rect, Panels.MODAL_BTN_RADIUS, Panels.MODAL_GO_FILL)
		Paint.stroke_round(self, rect, Panels.MODAL_BTN_RADIUS, Panels.BTN_ON_LINE,
			Panels.MODAL_BORDER)
	else:
		Paint.fill_round(self, rect, Panels.MODAL_BTN_RADIUS, Panels.MODAL_CANCEL_FILL)
		Paint.stroke_round(self, rect, Panels.MODAL_BTN_RADIUS, Panels.MODAL_CANCEL_LINE,
			Panels.MODAL_BORDER)
	var tint: Color = Panels.MODAL_GO_TEXT if which == "restart" else Panels.MODAL_CANCEL_TEXT
	var mid_x: float = rect.position.x + rect.size.x * 0.5
	Paint.text_center(self, font, mid_x, rect.position.y + Panels.MODAL_BTN_LABEL_DY,
		str(LABELS[which]), Panels.MODAL_BTN_FONT, tint)
