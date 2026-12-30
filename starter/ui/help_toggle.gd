extends Node2D

# 顶上牌子右边的小问号：玩到一半点它，把开场那块板子再叫出来看一遍。
# 圆按钮 40×40，落在最上面那排墙格上，不挡人走的地方。

const Look = preload("res://ui/look.gd")
const Panels = preload("res://ui/look_panels.gd")
const Paint = preload("res://ui/paint.gd")

var pressed: bool = false


func _ready() -> void:
	queue_redraw()


func center_of() -> Vector2:
	return Panels.HELP_BTN_RECT.position + Panels.HELP_BTN_RECT.size * 0.5


func hit(pos: Vector2) -> bool:
	return Panels.HELP_BTN_RECT.has_point(pos)


func _draw() -> void:
	var font := Look.font()
	var rect: Rect2 = Panels.HELP_BTN_RECT
	if pressed:
		rect.position.y += Panels.CORNER_BTN_PRESS_DY
	var center: Vector2 = rect.position + rect.size * 0.5
	var fill: Color = Panels.CORNER_BTN_DOWN if pressed else Panels.CORNER_BTN_FILL
	Paint.dot(self, center, Panels.CORNER_BTN_RADIUS, fill)
	Paint.ring(self, center, Panels.CORNER_BTN_RADIUS - Panels.CORNER_BTN_BORDER * 0.5,
		Panels.CORNER_BTN_LINE, Panels.CORNER_BTN_BORDER)
	var base: float = Paint.baseline_for_center(font, center.y, Panels.CORNER_BTN_FONT)
	Paint.text_center(self, font, center.x, base, "?", Panels.CORNER_BTN_FONT,
		Panels.CORNER_BTN_GLYPH)
