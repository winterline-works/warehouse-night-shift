extends Node2D

# 下边整排按钮：三组，每组里隔得紧一点，组与组之间松一点，整排居中。
# 选中的走法亮着，用不上的压暗一档但不吞点击，按下去会往下沉一点。

const Look = preload("res://ui/look.gd")
const Panels = preload("res://ui/look_panels.gd")
const Paint = preload("res://ui/paint.gd")
const Icons = preload("res://ui/icons.gd")

# 每个按钮：显示的字和对应的小图标。
const GROUPS := [
	[["走", "walk"], ["跑", "run"], ["蹲", "crouch"]],
	[["开门", "open_door"], ["扶人", "revive"], ["开锁", "unlock"],
		["拉闸", "breaker"], ["手电", "flashlight"]],
	[["撤销", "undo"], ["暂停", "pause"], ["重开", "restart"]],
]

const GAITS := ["walk", "run", "crouch"]

var sim = null
# 这三项由主场景填：选中的队员、选中的走法、正按着的按钮。
var selected: String = "lead"
var gait: String = "walk"
var pressed: String = ""


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	var font := Look.font()
	var snap: Dictionary = sim.snapshot() if sim != null else {}
	_draw_plate()
	for entry in _buttons():
		_draw_button(entry.rect, entry.item[0], entry.item[1], font, snap)


func _draw_plate() -> void:
	draw_rect(Look.BAR_RECT, Look.PLATE)
	draw_rect(Rect2(Look.BAR_RECT.position, Vector2(Look.BAR_RECT.size.x, Look.BAR_LINE_H)),
		Look.PLATE_LINE)


func _buttons() -> Array:
	# 先按组算出整排要占多宽，再从左往右排，整排居中。
	var total: float = 0.0
	var count: int = 0
	for group in GROUPS:
		total += float(group.size()) * Look.BTN_SIZE.x
		total += float(group.size() - 1) * Look.BTN_INNER_GAP
		count += 1
	total += float(count - 1) * Look.BTN_GROUP_GAP
	var x: float = (Look.CANVAS.x - total) * 0.5
	var out: Array = []
	for group in GROUPS:
		for item in group:
			out.append({"item": item, "rect": Rect2(x, Look.BTN_Y, Look.BTN_SIZE.x, Look.BTN_SIZE.y)})
			x += Look.BTN_SIZE.x + Look.BTN_INNER_GAP
		x += Look.BTN_GROUP_GAP - Look.BTN_INNER_GAP
	return out


func rect_of(icon: String) -> Rect2:
	for entry in _buttons():
		if entry.item[1] == icon:
			return entry.rect
	return Rect2()


func center_of(icon: String) -> Vector2:
	var rect: Rect2 = rect_of(icon)
	return rect.position + rect.size * 0.5


func hit(pos: Vector2) -> String:
	# 点到哪个按钮，没点到就给个空串。
	for entry in _buttons():
		if entry.rect.has_point(pos):
			return str(entry.item[1])
	return ""


func _flashlight_on(snap: Dictionary) -> bool:
	# 手电是队长的那只，状态只看快照。
	if not snap.has("squad"):
		return false
	var lead: Dictionary = snap.squad.get("lead", {})
	return bool(lead.get("flashlight", false))


func _standing(snap: Dictionary, id: String) -> bool:
	if not snap.has("squad") or not snap.squad.has(id):
		return false
	return not bool(snap.squad[id].down)


func _any_standing(snap: Dictionary) -> bool:
	for id in ["lead", "medic", "engineer"]:
		if _standing(snap, id):
			return true
	return false


func _door_state(snap: Dictionary, kind: String) -> String:
	for door in snap.get("doors", []):
		if str(door.kind) == kind:
			return str(door.state)
	return ""


func _any_downed(snap: Dictionary) -> bool:
	if not snap.has("squad"):
		return false
	for id in ["lead", "engineer"]:
		if snap.squad.has(id) and bool(snap.squad[id].down):
			return true
	return false


func _usable(icon: String, snap: Dictionary) -> bool:
	# 这会儿用得上的才亮着；用不上的只是画暗，点击照样往下走。
	if snap.is_empty():
		return false
	match icon:
		"walk", "run", "crouch", "pause", "restart":
			return true
		"open_door":
			return _door_state(snap, "normal") == "closed" and _any_standing(snap)
		"unlock":
			return _door_state(snap, "locked") == "locked" and _standing(snap, "engineer")
		"breaker":
			return not bool(snap.get("breaker_pulled", false)) and _standing(snap, "engineer")
		"revive":
			var medic: Dictionary = snap.squad.get("medic", {})
			return _standing(snap, "medic") and int(medic.get("revive_left", 0)) > 0 \
				and _any_downed(snap)
		"flashlight":
			return _standing(snap, "lead")
		"undo":
			if not bool(snap.get("paused", false)):
				return false
			var unit: Dictionary = snap.squad.get(selected, {})
			return int(unit.get("queue_length", 0)) > 0
	return true


func _draw_button(base: Rect2, label: String, icon: String, font: Font,
		snap: Dictionary) -> void:
	var paused: bool = snap.has("paused") and bool(snap.paused)
	var flash_on: bool = icon == "flashlight" and _flashlight_on(snap)
	var chosen: bool = GAITS.has(icon) and icon == gait
	var down: bool = pressed == icon
	var rect: Rect2 = base
	if down:
		rect.position.y += Panels.BTN_PRESS_DY
	else:
		# 底下先压一条向下偏 2 的暗影。
		var shadow := Rect2(rect.position + Vector2(0.0, Look.BTN_SHADOW_DY), rect.size)
		Paint.fill_round(self, shadow, Look.BTN_RADIUS, Look.BTN_SHADOW)
	if icon == "pause":
		# 暂停键始终亮青实底，深色图文。
		Paint.fill_round(self, rect, Look.BTN_RADIUS, Look.BTN_PAUSE_FILL)
		if paused:
			label = "继续"
			icon = "resume"
	elif chosen:
		Paint.fill_round(self, rect, Look.BTN_RADIUS, Panels.BTN_ON_FILL)
		Paint.stroke_round(self, rect, Look.BTN_RADIUS, Panels.BTN_ON_LINE, Look.BTN_BORDER)
	elif flash_on:
		Paint.fill_round(self, rect, Look.BTN_RADIUS, Look.FLASHLIGHT_ON)
		Paint.stroke_round(self, rect, Look.BTN_RADIUS, Look.FLASHLIGHT_LINE, Look.BTN_BORDER)
	else:
		Paint.fill_round_gradient(self, rect, Look.BTN_RADIUS, Look.BTN_TOP, Look.BTN_BOTTOM)
		Paint.stroke_round(self, rect, Look.BTN_RADIUS, Look.BTN_LINE, Look.BTN_BORDER)
	# 顶部 1 宽浅边。
	Paint.line(self, Vector2(rect.position.x + Look.BTN_RADIUS,
		rect.position.y + Look.BTN_TOP_HI_W * 0.5 + Look.BTN_BORDER),
		Vector2(rect.end.x - Look.BTN_RADIUS,
		rect.position.y + Look.BTN_TOP_HI_W * 0.5 + Look.BTN_BORDER),
		Look.BTN_TOP_HI, Look.BTN_TOP_HI_W)
	var tint: Color = _icon_color(icon, flash_on, chosen)
	var mid_x: float = rect.position.x + rect.size.x * 0.5
	Icons.draw_icon(self, icon, Vector2(mid_x, rect.position.y + Look.BTN_ICON_DY),
		Look.BTN_ICON, tint)
	Paint.text_center(self, font, mid_x, rect.position.y + Look.BTN_LABEL_BASELINE,
		label, Look.BTN_FONT, tint)
	if not _usable(icon, snap):
		Paint.fill_round(self, base, Look.BTN_RADIUS,
			Color(Panels.BTN_DIM_COLOR, Panels.BTN_DIM_ALPHA))


func _icon_color(icon: String, flash_on: bool, chosen: bool) -> Color:
	if icon == "walk" or icon == "run" or icon == "crouch":
		return Panels.BTN_ON_TEXT if chosen else Look.BTN_GAIT
	if chosen:
		return Panels.BTN_ON_TEXT
	if icon == "revive":
		return Look.MEDIC
	if icon == "unlock" or icon == "breaker":
		return Look.LOCK_YELLOW
	if icon == "flashlight":
		return Look.FLASHLIGHT_LINE if flash_on else Look.TEXT
	if icon == "pause" or icon == "resume":
		return Look.BTN_PAUSE_TEXT
	return Look.TEXT
