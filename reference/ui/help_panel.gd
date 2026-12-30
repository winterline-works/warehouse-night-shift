extends Node2D

# 开场那块板子：写着怎么玩，下面一个大按钮。玩到一半点问号也能再弹一次，按钮改写成“继续”。
# 只管画和认按钮，真正开始或继续由主场景去接。

const Look = preload("res://ui/look.gd")
const Panels = preload("res://ui/look_panels.gd")
const Paint = preload("res://ui/paint.gd")

var open: bool = false
# 从问号点开的那种，按钮写“继续”。
var review: bool = false
# 正按着按钮没松开。
var pressed: bool = false
# 按字体实际高低算出来的板子、各行和按钮的位置，算一次就存着。
var _metrics: Dictionary = {}


func _ready() -> void:
	queue_redraw()


func label() -> String:
	return "继续" if review else "开始"


func _layout() -> Dictionary:
	if not _metrics.is_empty():
		return _metrics
	var font := Look.font()
	var title_h: float = font.get_ascent(Panels.HELP_TITLE_FONT) \
		+ font.get_descent(Panels.HELP_TITLE_FONT)
	var line_h: float = font.get_ascent(Panels.HELP_FONT) + font.get_descent(Panels.HELP_FONT)
	var gaps: int = Panels.HELP_LINES.size() - 1
	# 顶上的牌子和下边的按钮条之间那段空当，板子不许压出去。
	var room: float = Look.BAR_RECT.position.y - Look.SIGN_RECT.end.y
	var fixed: float = Panels.HELP_PAD_TOP + title_h + Panels.HELP_TITLE_GAP + line_h \
		+ Panels.HELP_BTN_GAP + Panels.HELP_BTN_SIZE.y + Panels.HELP_PAD_BOTTOM
	var step: float = Panels.HELP_LINE_STEP
	# 放不下就把行距收一点，字号不动。
	if gaps > 0 and fixed + step * float(gaps) > room:
		step = maxf((room - fixed) / float(gaps), 0.0)
	var height: float = fixed + step * float(maxi(gaps, 0))
	var rect := Rect2((Look.CANVAS.x - Panels.HELP_W) * 0.5,
		(Look.CANVAS.y - height) * 0.5, Panels.HELP_W, height)
	# 下面几个都是每行字的竖直中心，画的时候由它换算成基线。
	var title_center: float = rect.position.y + Panels.HELP_PAD_TOP + title_h * 0.5
	var first_center: float = rect.position.y + Panels.HELP_PAD_TOP + title_h \
		+ Panels.HELP_TITLE_GAP + line_h * 0.5
	var last_bottom: float = first_center + step * float(maxi(gaps, 0)) + line_h * 0.5
	var size: Vector2 = Panels.HELP_BTN_SIZE
	var btn := Rect2(rect.position.x + (rect.size.x - size.x) * 0.5,
		last_bottom + Panels.HELP_BTN_GAP, size.x, size.y)
	_metrics = {"rect": rect, "title_center": title_center, "first_center": first_center,
		"step": step, "button": btn}
	return _metrics


func button_rect() -> Rect2:
	return _layout()["button"]


func center_of() -> Vector2:
	var rect: Rect2 = button_rect()
	return rect.position + rect.size * 0.5


func hit(pos: Vector2) -> String:
	if not open:
		return ""
	if button_rect().has_point(pos):
		return "go"
	return ""


func _draw() -> void:
	if not open:
		return
	var font := Look.font()
	var layout: Dictionary = _layout()
	var rect: Rect2 = layout["rect"]
	draw_rect(Rect2(Vector2.ZERO, Look.CANVAS), Panels.PANEL_VEIL)
	var shadow := Rect2(rect.position + Vector2(0.0, Panels.PANEL_SHADOW_DY), rect.size)
	Paint.fill_round(self, shadow, Panels.PANEL_RADIUS, Panels.PANEL_SHADOW)
	Paint.fill_round(self, rect, Panels.PANEL_RADIUS, Panels.HELP_FILL)
	Paint.stroke_round(self, rect, Panels.PANEL_RADIUS, Panels.HELP_LINE, Panels.PANEL_BORDER)
	# 标题和每一行都以板子的中线为准居中。
	var mid_x: float = rect.position.x + rect.size.x * 0.5
	Paint.text_center(self, font, mid_x,
		Paint.baseline_for_center(font, float(layout["title_center"]),
			Panels.HELP_TITLE_FONT), Panels.HELP_TITLE, Panels.HELP_TITLE_FONT, Panels.PANEL_TEXT)
	for i in Panels.HELP_LINES.size():
		var line_y: float = float(layout["first_center"]) + float(i) * float(layout["step"])
		var base: float = Paint.baseline_for_center(font, line_y, Panels.HELP_FONT)
		Paint.text_center(self, font, mid_x, base,
			str(Panels.HELP_LINES[i]), Panels.HELP_FONT, Panels.PANEL_TEXT)
	_draw_button(font)


func _draw_button(font: Font) -> void:
	var rect: Rect2 = button_rect()
	if pressed:
		rect.position.y += Panels.CORNER_BTN_PRESS_DY
	else:
		var shadow := Rect2(rect.position + Vector2(0.0, Look.BTN_SHADOW_DY), rect.size)
		Paint.fill_round(self, shadow, Panels.HELP_BTN_RADIUS, Look.BTN_SHADOW)
	Paint.fill_round(self, rect, Panels.HELP_BTN_RADIUS, Panels.ACTION_BTN_FILL)
	Paint.stroke_round(self, rect, Panels.HELP_BTN_RADIUS, Panels.ACTION_BTN_LINE,
		Panels.PANEL_BORDER)
	var mid_x: float = rect.position.x + rect.size.x * 0.5
	Paint.text_center(self, font, mid_x,
		Paint.baseline_for_center(font, rect.position.y + rect.size.y * 0.5,
			Panels.HELP_BTN_FONT), label(), Panels.HELP_BTN_FONT, Panels.ACTION_BTN_TEXT)
