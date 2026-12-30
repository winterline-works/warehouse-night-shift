extends Node2D

# 结算那块板子：赢了绿的、输了红的，位置大小一样。
# 写赢还是输、为什么、用了多久剩多久、敌人开了几枪打中几枪、扶人用了几次。
# 数字全从快照里读，扶人的次数按上限减剩余算。

const Look = preload("res://ui/look.gd")
const Panels = preload("res://ui/look_panels.gd")
const Paint = preload("res://ui/paint.gd")
const Constants = preload("res://sim/constants.gd")

const REASONS := {
	"trapped_down": "关着的人倒下了",
	"squad_down": "三个人都倒下了",
	"timeout": "时间到了",
}

var sim = null
var open: bool = false
var pressed: bool = false


func _ready() -> void:
	queue_redraw()


func button_rect() -> Rect2:
	var panel: Rect2 = Panels.RESULT_RECT
	var size: Vector2 = Panels.RESULT_BTN_SIZE
	return Rect2(panel.position.x + (panel.size.x - size.x) * 0.5,
		panel.end.y - Panels.RESULT_BTN_DY - size.y, size.x, size.y)


func center_of() -> Vector2:
	var rect: Rect2 = button_rect()
	return rect.position + rect.size * 0.5


func hit(pos: Vector2) -> String:
	if not open:
		return ""
	if button_rect().has_point(pos):
		return "again"
	return ""


static func clock_text(seconds: float, up: bool) -> String:
	# 向上取整还是向下取整由调用方定；负的一律当零。
	var whole: int = int(ceil(seconds)) if up else int(floor(seconds))
	whole = maxi(whole, 0)
	return "%d:%02d" % [whole / 60, whole % 60]


func lines_of(snap: Dictionary) -> Array:
	# 三行：用时和剩余、开枪和打中、扶人用了几次。
	var elapsed: String = clock_text(float(snap.time_seconds), false)
	var left: String = clock_text(float(snap.remaining_seconds), true)
	var medic: Dictionary = snap.squad.medic
	var limit: int = int(Constants.REVIVE_LIMIT)
	var have: int = limit
	if medic.revive_left != null:
		have = int(medic.revive_left)
	return [
		"用时 %s　剩余 %s" % [elapsed, left],
		"敌人开了 %d 枪，打中 %d 枪" % [int(snap.shots_fired), int(snap.shots_hit)],
		"扶人用了 %d 次" % (limit - have),
	]


func _draw() -> void:
	if not open or sim == null:
		return
	var snap: Dictionary = sim.snapshot()
	var won: bool = str(snap.result) == "win"
	var font := Look.font()
	draw_rect(Rect2(Vector2.ZERO, Look.CANVAS), Panels.PANEL_VEIL)
	var rect: Rect2 = Panels.RESULT_RECT
	var shadow := Rect2(rect.position + Vector2(0.0, Panels.PANEL_SHADOW_DY), rect.size)
	Paint.fill_round(self, shadow, Panels.PANEL_RADIUS, Panels.PANEL_SHADOW)
	var fill: Color = Panels.RESULT_FILL_WIN if won else Panels.RESULT_FILL_LOSE
	var line: Color = Panels.RESULT_LINE_WIN if won else Panels.RESULT_LINE_LOSE
	Paint.fill_round(self, rect, Panels.PANEL_RADIUS, fill)
	Paint.stroke_round(self, rect, Panels.PANEL_RADIUS, line, Panels.PANEL_BORDER)
	# 顶上那一道绿或一道红。
	var stripe := Rect2(rect.position.x + Panels.RESULT_STRIPE_INSET,
		rect.position.y + Panels.RESULT_STRIPE_INSET,
		rect.size.x - Panels.RESULT_STRIPE_INSET * 2.0, Panels.RESULT_STRIPE_H)
	Paint.fill_round(self, stripe, Panels.RESULT_STRIPE_H * 0.5, line)
	var mid_x: float = rect.position.x + rect.size.x * 0.5
	var title: String = "赢了" if won else "输了"
	Paint.text_center(self, font, mid_x,
		Paint.baseline_for_center(font, rect.position.y + Panels.RESULT_TITLE_DY,
			Panels.RESULT_TITLE_FONT), title, Panels.RESULT_TITLE_FONT, Panels.PANEL_TEXT)
	var why: String = "人带出来了" if won else str(REASONS.get(str(snap.reason), "输了"))
	Paint.text_center(self, font, mid_x,
		Paint.baseline_for_center(font, rect.position.y + Panels.RESULT_REASON_DY,
			Panels.RESULT_REASON_FONT), why, Panels.RESULT_REASON_FONT, line)
	var rows: Array = lines_of(snap)
	for i in rows.size():
		var row_y: float = rect.position.y + Panels.RESULT_FIRST_DY + float(i) * Panels.RESULT_LINE_STEP
		Paint.text_center(self, font, mid_x,
			Paint.baseline_for_center(font, row_y, Panels.RESULT_LINE_FONT), str(rows[i]),
			Panels.RESULT_LINE_FONT, Panels.PANEL_TEXT)
	_draw_button(font)


func _draw_button(font: Font) -> void:
	var rect: Rect2 = button_rect()
	if pressed:
		rect.position.y += Panels.CORNER_BTN_PRESS_DY
	else:
		var shadow := Rect2(rect.position + Vector2(0.0, Look.BTN_SHADOW_DY), rect.size)
		Paint.fill_round(self, shadow, Panels.RESULT_BTN_RADIUS, Look.BTN_SHADOW)
	Paint.fill_round(self, rect, Panels.RESULT_BTN_RADIUS, Panels.ACTION_BTN_FILL)
	Paint.stroke_round(self, rect, Panels.RESULT_BTN_RADIUS, Panels.ACTION_BTN_LINE,
		Panels.PANEL_BORDER)
	var mid_x: float = rect.position.x + rect.size.x * 0.5
	Paint.text_center(self, font, mid_x,
		Paint.baseline_for_center(font, rect.position.y + rect.size.y * 0.5,
			Panels.RESULT_BTN_FONT), Panels.RESULT_BTN_LABEL, Panels.RESULT_BTN_FONT,
		Panels.ACTION_BTN_TEXT)
