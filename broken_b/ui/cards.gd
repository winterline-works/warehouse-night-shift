extends Node2D

# 左边三张队员卡片：头像框、名字、身份色点、心形血槽和队列格。
# 每一格都从快照里读，选中的那张用不同的底色和亮边。

const Look = preload("res://ui/look.gd")
const Art = preload("res://ui/look_art.gd")
const Paint = preload("res://ui/paint.gd")
const Constants = preload("res://sim/constants.gd")
const AvatarScript = preload("res://ui/avatar.gd")

const IDS := ["lead", "medic", "engineer"]
const NAMES := {"lead": "队长", "medic": "医护", "engineer": "工兵"}

var sim = null
var selected: String = "lead"
var _avatars: Dictionary = {}


func _ready() -> void:
	for i in IDS.size():
		var id: String = IDS[i]
		var avatar = AvatarScript.new()
		avatar.kind = id
		var rect := _card_rect(i)
		avatar.position = rect.position + Art.AVATAR_OFFSET
		add_child(avatar)
		_avatars[id] = avatar
	queue_redraw()


func rect_of(id: String) -> Rect2:
	var index: int = IDS.find(id)
	if index < 0:
		return Rect2()
	return _card_rect(index)


func hit(pos: Vector2) -> String:
	# 点到哪张卡片就报哪个队员，没点到给空串。
	for i in IDS.size():
		if _card_rect(i).has_point(pos):
			return IDS[i]
	return ""


func _unit_color(id: String) -> Color:
	match id:
		"medic":
			return Look.MEDIC
		"engineer":
			return Look.ENGINEER
	return Look.LEAD


func _card_rect(index: int) -> Rect2:
	var y: float = Look.CARD_TOP + float(index) * (Look.CARD_H + Look.CARD_GAP)
	return Rect2(Look.CARD_X, y, Look.CARD_W, Look.CARD_H)


func _draw() -> void:
	if sim == null:
		return
	var snap: Dictionary = sim.snapshot()
	var font := Look.font()
	for i in IDS.size():
		var id: String = IDS[i]
		var unit: Dictionary = snap.squad[id]
		_draw_card(_card_rect(i), id, unit, font)
		_update_avatar(id, unit)


func _draw_card(rect: Rect2, id: String, unit: Dictionary, font: Font) -> void:
	var picked: bool = id == selected
	if picked:
		Paint.fill_round(self, rect, Look.CARD_RADIUS, Look.CARD_SELECTED)
		Paint.stroke_round(self, rect, Look.CARD_RADIUS, Look.LIT, Look.CARD_BORDER_SELECTED)
		_draw_mark(rect)
	else:
		Paint.fill_round(self, rect, Look.CARD_RADIUS, Look.CARD)
		Paint.stroke_round(self, rect, Look.CARD_RADIUS, Look.CARD_LINE, Look.CARD_BORDER)
	var top: float = rect.position.y
	# 名字和名字右边的身份色点。
	var name: String = NAMES[id]
	var name_base: float = top + Art.CARD_NAME_BASELINE
	Paint.text_left(self, font, Art.CARD_TEXT_LEFT, name_base, name, Look.CARD_NAME_FONT,
		Look.TEXT)
	var name_w: float = Paint.text_width(font, name, Look.CARD_NAME_FONT)
	Paint.dot(self, Vector2(Art.CARD_TEXT_LEFT + name_w + Art.CARD_DOT_GAP,
		name_base - 7.0), Look.CARD_DOT_RADIUS, _unit_color(id))
	# 心形和血槽。
	_draw_heart(Vector2(Art.CARD_HEART_X, top + Art.CARD_HEART_Y),
		Art.CARD_HEART_SIZE, Art.CARD_HEART)
	var bar := Rect2(Art.CARD_BAR_X, top + Art.CARD_BAR_Y,
		Art.CARD_TEXT_RIGHT - Art.CARD_BAR_X, Art.CARD_BAR_H)
	Paint.fill_round(self, bar, Look.CARD_BAR_RADIUS, Look.CARD_BAR_EMPTY)
	var max_hp: float = maxf(float(unit.max_hp), 1.0)
	var ratio: float = clampf(float(unit.hp) / max_hp, 0.0, 1.0)
	if ratio > 0.0:
		var width: float = minf(bar.size.x * ratio, bar.size.x)
		Paint.fill_round(self, Rect2(bar.position, Vector2(width, bar.size.y)),
			Look.CARD_BAR_RADIUS, Look.HP_BAR)
	# 队列行：同色短箭头、数量、右边五格。
	var row_y: float = top + Art.CARD_QUEUE_ROW
	var queued: int = int(unit.queue_length)
	var side: Color = _unit_color(id)
	_draw_queue_arrow(Vector2(Art.CARD_TEXT_LEFT, row_y), Art.CARD_QUEUE_ARROW, side)
	var q_text: String = "%d/%d" % [queued, int(Constants.MAX_QUEUE)]
	var q_base: float = Paint.baseline_for_center(font, row_y, Look.CARD_QUEUE_FONT)
	Paint.text_left(self, font, Art.CARD_QUEUE_COUNT_X, q_base, q_text,
		Look.CARD_QUEUE_FONT, Look.TEXT)
	for k in int(Constants.MAX_QUEUE):
		var slot := Rect2(
			Art.CARD_QUEUE_SLOT_X
				+ float(k) * (Art.CARD_QUEUE_SLOT_SIZE.x + Art.CARD_QUEUE_SLOT_GAP),
			row_y - Art.CARD_QUEUE_SLOT_SIZE.y * 0.5,
			Art.CARD_QUEUE_SLOT_SIZE.x, Art.CARD_QUEUE_SLOT_SIZE.y)
		var tint: Color = side if k < queued else Look.HP_EMPTY
		Paint.fill_round(self, slot, 2.0, tint)
	# 医护右上角：还剩几次扶人。
	if id == "medic" and unit.revive_left != null:
		var badge: String = "扶%d/%d" % [int(unit.revive_left), int(Constants.REVIVE_LIMIT)]
		var badge_w: float = Paint.text_width(font, badge, Look.CARD_BADGE_FONT)
		Paint.text_left(self, font, Art.CARD_TEXT_RIGHT - badge_w,
			top + Art.CARD_BADGE_BASELINE, badge, Look.CARD_BADGE_FONT, Look.MEDIC)
	# 倒下的队员整张卡片压暗一档，状态字最后写。
	if bool(unit.down):
		Paint.fill_round(self, rect, Look.CARD_RADIUS, Look.CARD_VEIL)
		if id == "medic":
			var down_text: String = "倒下"
			var down_w: float = Paint.text_width(font, down_text, Art.CARD_DOWN_MEDIC_FONT)
			Paint.text_left(self, font, Art.CARD_TEXT_RIGHT - down_w,
				top + Art.CARD_DOWN_MEDIC_BASELINE, down_text, Art.CARD_DOWN_MEDIC_FONT,
				Look.CARD_DOWN_TEXT)
		else:
			var dot_x: float = Art.CARD_TEXT_LEFT + name_w + Art.CARD_DOT_GAP
			var down_x: float = dot_x + Look.CARD_DOT_RADIUS + Art.CARD_DOT_GAP
			Paint.text_left(self, font, down_x, name_base, "倒下", Look.CARD_DOWN_FONT,
				Look.CARD_DOWN_TEXT)


func _draw_heart(center: Vector2, size: Vector2, color: Color) -> void:
	var r: float = size.x * 0.26
	var cy: float = center.y - size.y * 0.5 + r
	Paint.dot(self, Vector2(center.x - size.x * 0.24, cy), r, color)
	Paint.dot(self, Vector2(center.x + size.x * 0.24, cy), r, color)
	var tri := PackedVector2Array([
		Vector2(center.x - size.x * 0.48, cy + r * 0.35),
		Vector2(center.x + size.x * 0.48, cy + r * 0.35),
		Vector2(center.x, center.y + size.y * 0.5),
	])
	draw_colored_polygon(tri, color)


func _draw_queue_arrow(center: Vector2, size: Vector2, color: Color) -> void:
	var half_w: float = size.x * 0.5
	var half_h: float = size.y * 0.5
	var head_w: float = size.x * 0.52
	var pts := PackedVector2Array([
		center + Vector2(-half_w, -half_h * 0.34),
		center + Vector2(half_w - head_w, -half_h * 0.34),
		center + Vector2(half_w - head_w, -half_h),
		center + Vector2(half_w, 0.0),
		center + Vector2(half_w - head_w, half_h),
		center + Vector2(half_w - head_w, half_h * 0.34),
		center + Vector2(-half_w, half_h * 0.34),
	])
	draw_colored_polygon(pts, color)


func _update_avatar(id: String, unit: Dictionary) -> void:
	if not _avatars.has(id):
		return
	var avatar = _avatars[id]
	var lit: bool = true
	if id == "lead":
		lit = unit.flashlight == true
	avatar.set_state(id, bool(unit.down), lit)


func _draw_mark(rect: Rect2) -> void:
	# 选中卡片右边外头的小三角，尖端朝着卡片。
	var cy: float = rect.position.y + rect.size.y * 0.5
	var half_h: float = Look.CARD_MARK_SIZE.y * 0.5
	var x: float = rect.end.x + Look.CARD_MARK_GAP
	var tri := PackedVector2Array([
		Vector2(x, cy),
		Vector2(x + Look.CARD_MARK_SIZE.x, cy - half_h),
		Vector2(x + Look.CARD_MARK_SIZE.x, cy + half_h),
	])
	draw_colored_polygon(tri, Look.LIT)
