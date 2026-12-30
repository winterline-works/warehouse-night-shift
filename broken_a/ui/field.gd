extends Node2D

# 场上的一切：手电光、敌人视线、脚步声的圈、路线、人、子弹和枪火、头顶的小牌和进度条。
# 只拿着 Sim 读快照和地图，移动、视野、子弹和胜负都不在这里算。

const Look = preload("res://ui/look.gd")
const Art = preload("res://ui/look_art.gd")
const Paint = preload("res://ui/paint.gd")
const Figure = preload("res://ui/figure.gd")
const Vision = preload("res://ui/vision.gd")
const RouteDraw = preload("res://ui/route_draw.gd")
const Glow = preload("res://ui/glow.gd")
const Constants = preload("res://sim/constants.gd")

const SQUAD_IDS := ["lead", "medic", "engineer"]
const ACTION_DURATIONS := {
	"open_door": Constants.OPEN_DOOR_DURATION,
	"unlock": Constants.UNLOCK_DURATION,
	"pull_breaker": Constants.BREAKER_DURATION,
	"revive": Constants.REVIVE_DURATION,
}

var sim = null
var selected: String = "lead"

var _prev_pos: Dictionary = {}
var _moved: Dictionary = {}
var _have_prev := false
var _lead_dir: Vector2 = Vector2(1.0, 0.0)
var _glow: Node2D = null


func _ready() -> void:
	_glow = Glow.new()
	_glow.sim = sim
	_glow.show_behind_parent = true
	add_child(_glow)
	queue_redraw()


func note_snapshot(snap: Dictionary) -> void:
	# 先看这一步真实挪了多少，再覆盖上一步的位置，手电才不会被人已走过的路点拽回去。
	var lead_pos := Vector2(float(snap.squad["lead"].pos[0]),
		float(snap.squad["lead"].pos[1]))
	var lead_old: Variant = _prev_pos.get("lead", null)
	if _have_prev and lead_old != null:
		var delta: Vector2 = lead_pos - lead_old
		if delta.length() > 0.0001:
			_lead_dir = delta.normalized()
	for id in SQUAD_IDS:
		var unit: Dictionary = snap.squad[id]
		var pos := Vector2(float(unit.pos[0]), float(unit.pos[1]))
		var old: Variant = _prev_pos.get(id, null)
		if _have_prev and old != null:
			_moved[id] = pos.distance_to(old) > 0.0001
		else:
			_moved[id] = false
	for id in SQUAD_IDS:
		var unit: Dictionary = snap.squad[id]
		_prev_pos[id] = Vector2(float(unit.pos[0]), float(unit.pos[1]))
	_have_prev = true


func _draw() -> void:
	if sim == null:
		return
	var snap: Dictionary = sim.snapshot()
	var rows: Array = sim.map_rows()
	var closed: Dictionary = Vision.closed_door_cells(snap.doors)
	var geo: Dictionary = Vision.build_grid(rows, closed)
	if _glow != null:
		_glow.sync(snap, rows, geo, _lead_dir)
		_glow.queue_redraw()
	_draw_rings(snap)
	_draw_routes(snap, rows)
	var blocked: Array = _blocked_rects(snap)
	_draw_units(snap)
	_draw_lamp_core(snap)
	_draw_bullets(snap)
	_draw_tags(snap, blocked)


# ---------- 坐标 ----------

func _to_px(pos: Array) -> Vector2:
	return _to_px_grid(Vector2(float(pos[0]), float(pos[1])))


func _to_px_grid(p: Vector2) -> Vector2:
	return Look.MAP_ORIGIN + (p + Vector2(0.5, 0.5)) * Look.CELL


func _unit_color(id: String) -> Color:
	match id:
		"medic":
			return Look.MEDIC
		"engineer":
			return Look.ENGINEER
	return Look.LEAD


# ---------- 头灯亮心 ----------

func _draw_lamp_core(snap: Dictionary) -> void:
	var lead: Dictionary = snap.squad["lead"]
	if bool(lead.down) or not bool(lead.flashlight):
		return
	var c: Vector2 = Glow.lamp_face_px(lead)
	draw_circle(c, Look.FLASH_CORE_D * 0.5, Look.FLASH_CORE_COLOR, true, -1.0, true)


# ---------- 脚步声的圈 ----------

func _draw_rings(snap: Dictionary) -> void:
	var phase: float = sin(float(snap.tick) * TAU / float(Look.RING_PERIOD_TICKS))
	for id in SQUAD_IDS:
		var unit: Dictionary = snap.squad[id]
		if bool(unit.down):
			continue
		if not RouteDraw.is_move(unit.order):
			continue
		# 只有正挪着或在暂停里排着走法的才画；只是手里排着别的事不补假圈。
		if not (bool(snap.paused) or _moved.get(id, false)):
			continue
		var key: String = str(unit.order.keys()[0])
		var radius_cells: float = Constants.SOUND_RADIUS_WALK
		if key == "run":
			radius_cells = Constants.SOUND_RADIUS_RUN
		elif key == "crouch":
			radius_cells = Constants.SOUND_RADIUS_CROUCH
		var center: Vector2 = _to_px(unit.pos)
		var base: Color = _unit_color(id)
		for k in Look.RING_FACTORS.size():
			var factor: float = float(Look.RING_FACTORS[k])
			var r: float = radius_cells * factor * Look.CELL
			var alpha: float = float(Look.RING_ALPHAS[k])
			if k == Look.RING_FACTORS.size() - 1:
				# 最里面那一圈跑起来轻轻外扩一点，外边那一圈始终贴着真实半径。
				if key == "run" and not bool(snap.paused):
					r *= 1.0 + Look.RING_INNER_EXPAND * (0.5 + 0.5 * phase)
				alpha = clampf(alpha + Look.RING_INNER_ALPHA_SWING * phase, 0.0, 1.0)
			_draw_ring(center, r, Color(base.r, base.g, base.b, alpha), Look.RING_WIDTHS[k])


func _draw_ring(center: Vector2, radius: float, color: Color, width: float) -> void:
	if radius <= 0.5:
		return
	var segs: int = maxi(Look.RING_MIN_SEGMENTS,
		int(ceil(TAU * radius / Look.RING_ARC_SAMPLE)))
	var pts := PackedVector2Array()
	for i in segs:
		var a: float = TAU * float(i) / float(segs)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	pts.append(pts[0])
	draw_polyline(pts, color, width, true)


# ---------- 路线 ----------

func _draw_routes(snap: Dictionary, rows: Array) -> void:
	var plans: Array = []
	for id in SQUAD_IDS:
		var unit: Dictionary = snap.squad[id]
		if bool(unit.down):
			continue
		var entries: Array = RouteDraw.plan_for(unit, snap, rows)
		if entries.is_empty():
			continue
		plans.append({"id": id, "color": _unit_color(id), "entries": entries})
	# 先把人占的地方登记下来，路线序号圆和箭头都躲着它们。
	var blocked: Array = []
	for id in SQUAD_IDS:
		blocked.append({"pos": _to_px(snap.squad[id].pos), "r": 17.0})
	blocked.append({"pos": _to_px(snap.trapped.pos), "r": 17.0})
	for enemy in snap.enemies:
		blocked.append({"pos": _to_px(enemy.pos), "r": 15.0})
	RouteDraw.draw_plans(self, plans, rows, blocked)


# ---------- 人 ----------

func _draw_units(snap: Dictionary) -> void:
	var trapped: Dictionary = snap.trapped
	var tp: Vector2 = _to_px(trapped.pos)
	var trapped_down: bool = bool(trapped.down)
	Figure.draw_person(self, "trapped", tp,
		{"freed": bool(trapped.freed), "down": trapped_down})
	if not bool(trapped.freed) and not trapped_down:
		_draw_corners(tp, Look.TRAP_FRAME_MARGIN, Look.TRAP_FRAME_ARM,
			Look.LOCK_YELLOW, Look.TRAP_FRAME_WIDTH)
	for id in SQUAD_IDS:
		var unit: Dictionary = snap.squad[id]
		Figure.draw_person(self, id, _to_px(unit.pos),
			{"down": bool(unit.down), "flashlight": unit.flashlight == true})
	for enemy in snap.enemies:
		var cp: Vector2 = _to_px(enemy.pos)
		var seen: bool = bool(enemy.seen_by_squad)
		var facing: String = str(enemy.facing)
		Figure.draw_person(self, "enemy", cp, {
			"facing": facing,
			"ghost": not seen,
			"short_gun": _gun_is_crowded(enemy, snap),
		})
	if snap.squad.has(selected):
		var sel: Dictionary = snap.squad[selected]
		var margin: Vector2 = Look.SELECT_FRAME_DOWN_MARGIN if bool(sel.down) \
			else Look.SELECT_FRAME_MARGIN
		_draw_corners(_to_px(sel.pos), margin, Look.SELECT_FRAME_ARM,
			Look.SELECT_FRAME, Look.SELECT_FRAME_WIDTH)


func _gun_is_crowded(enemy: Dictionary, snap: Dictionary) -> bool:
	# 旁边有人时把枪身前段缩短，别让枪口伸进邻居的脸。
	var pos := Vector2(float(enemy.pos[0]), float(enemy.pos[1]))
	var end: Vector2 = pos + Figure.muzzle_point(Vector2.ZERO, str(enemy.facing), false) / Look.CELL
	var others: Array = []
	for id in SQUAD_IDS:
		others.append(snap.squad[id].pos)
	others.append(snap.trapped.pos)
	for other in snap.enemies:
		if int(other.index) != int(enemy.index):
			others.append(other.pos)
	for other in others:
		var q := Vector2(float(other[0]), float(other[1]))
		if q.distance_to(end) < Art.FOE_GUN_CLEAR and q.distance_to(pos) > 0.001:
			return true
	return false


func _draw_corners(center: Vector2, margin: Vector2, arm: float, color: Color,
		width: float) -> void:
	var l: float = center.x - margin.x
	var r: float = center.x + margin.x
	var t: float = center.y - margin.y
	var b: float = center.y + margin.y
	var corners: Array = [
		[Vector2(l, t + arm), Vector2(l, t), Vector2(l + arm, t)],
		[Vector2(r - arm, t), Vector2(r, t), Vector2(r, t + arm)],
		[Vector2(r, b - arm), Vector2(r, b), Vector2(r - arm, b)],
		[Vector2(l + arm, b), Vector2(l, b), Vector2(l, b - arm)],
	]
	for corner in corners:
		_stroke(PackedVector2Array(corner), color, width)


# ---------- 子弹和枪火 ----------

func _draw_bullets(snap: Dictionary) -> void:
	for bullet in snap.bullets:
		var px: Vector2 = _to_px(bullet.pos)
		var vel := Vector2(float(bullet.vel[0]), float(bullet.vel[1]))
		var dir: Vector2 = vel.normalized() if vel.length() > 0.0001 else Vector2(1.0, 0.0)
		# 向后 14 的橙白尾迹，越远越淡。
		_gradient_line(px - dir * Look.BULLET_LEN * 0.5,
			px - dir * (Look.BULLET_LEN * 0.5 + Look.BULLET_TAIL_LEN),
			Look.BULLET_TAIL_W, Look.BULLET_TAIL_NEAR, Color(Look.BULLET_TAIL, 0.0))
		# 弹头：长 8 宽 3 的圆头短条。
		_round_blob(px, Vector2(Look.BULLET_LEN, Look.BULLET_W), Look.BULLET_W * 0.5,
			dir.angle(), Look.BULLET_CORE)
	for enemy in snap.enemies:
		if not bool(enemy.seen_by_squad) or str(enemy.state) != "开火":
			continue
		var short_gun: bool = _gun_is_crowded(enemy, snap)
		var facing: String = str(enemy.facing)
		var muzzle: Vector2 = Figure.muzzle_point(_to_px(enemy.pos), facing, short_gun)
		_draw_muzzle(muzzle, Vision.facing_angle(facing))


func _draw_muzzle(muzzle: Vector2, angle: float) -> void:
	# 四尖星：外长 8、内长 4，射击方向那一尖再伸出 4，中心 4×4 暖白。
	var pts := PackedVector2Array()
	for i in 8:
		var a: float = angle + float(i) * PI * 0.25
		var r: float = Look.MUZZLE_OUTER_LEN if i % 2 == 0 else Look.MUZZLE_INNER_LEN
		if i == 0:
			r += Look.MUZZLE_FWD_EXTRA
		pts.append(muzzle + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, Look.MUZZLE_OUTER)
	_round_blob(muzzle, Vector2(Look.MUZZLE_CORE, Look.MUZZLE_CORE), Look.MUZZLE_CORE * 0.35,
		angle, Look.MUZZLE_INNER)


func _gradient_line(a: Vector2, b: Vector2, width: float, near: Color, far: Color) -> void:
	var dir: Vector2 = (b - a).normalized()
	var side: Vector2 = Vector2(-dir.y, dir.x) * width * 0.5
	draw_polygon(PackedVector2Array([a + side, a - side, b - side, b + side]),
		PackedColorArray([near, near, far, far]))


func _round_blob(center: Vector2, size: Vector2, radius: float, angle: float,
		color: Color) -> void:
	var pts: PackedVector2Array = Paint.round_points(Rect2(-size * 0.5, size), radius, 4)
	var out := PackedVector2Array()
	for p in pts:
		out.append(center + p.rotated(angle))
	draw_colored_polygon(out, color)


# ---------- 头顶的小牌和进度条 ----------

func _blocked_rects(snap: Dictionary) -> Array:
	# 先把界面边界、全场的人脸和取景框登记下来，后面放进度条和小牌都躲着它们。
	var out: Array = []
	out.append(Rect2(0.0, Look.CARD_TOP - 12.0, Look.CARD_X + Look.CARD_W + 14.0,
		float(3) * (Look.CARD_H + Look.CARD_GAP)))
	out.append(Look.SIGN_RECT.grow(6.0))
	out.append(Look.BAR_RECT)
	var trapped: Dictionary = snap.trapped
	out.append(_figure_rect("trapped", _to_px(trapped.pos), bool(trapped.down)))
	for id in SQUAD_IDS:
		var unit: Dictionary = snap.squad[id]
		var cp: Vector2 = _to_px(unit.pos)
		out.append(_figure_rect(id, cp, bool(unit.down)))
		if id == selected:
			var margin: Vector2 = Look.SELECT_FRAME_DOWN_MARGIN if bool(unit.down) \
				else Look.SELECT_FRAME_MARGIN
			out.append(Rect2(cp - margin, margin * 2.0).grow(Look.SELECT_FRAME_WIDTH))
	for enemy in snap.enemies:
		out.append(_figure_rect("enemy", _to_px(enemy.pos), false))
	return out


func _figure_rect(kind: String, center: Vector2, down: bool) -> Rect2:
	if down:
		return Rect2(center + Art.FACE_BLOCK_DOWN_OFFSET, Art.FACE_BLOCK_DOWN_SIZE)
	if kind == "enemy":
		return Rect2(center + Art.FACE_BLOCK_FOE_OFFSET, Art.FACE_BLOCK_FOE_SIZE)
	if kind == "trapped":
		return Rect2(center + Art.FACE_BLOCK_TRAP_OFFSET, Art.FACE_BLOCK_TRAP_SIZE)
	return Rect2(center + Art.FACE_BLOCK_OFFSET, Art.FACE_BLOCK_SIZE)


func _fits(rect: Rect2, blocked: Array) -> bool:
	# 四周留出界面边和画布边，和已经占下的东西至少隔 2 像素。
	if rect.position.x < Art.TAG_EDGE or rect.position.y < Art.TAG_EDGE:
		return false
	if rect.end.x > Look.CANVAS.x - Art.TAG_EDGE:
		return false
	if rect.end.y > Look.BAR_RECT.position.y - Art.TAG_EDGE:
		return false
	var grown: Rect2 = rect.grow(Look.TAG_SEAM)
	for other in blocked:
		if grown.intersects(other):
			return false
	return true


func _find_spot(base: Vector2, size: Vector2, offsets: Array, blocked: Array) -> Array:
	# 先按给定次序试位置，都挤就围着最想放的那处一圈圈往外找。返回 [中心, 有没有挪过]。
	for off in offsets:
		var spot: Vector2 = base + off
		if _fits(_spot_rect(spot, size), blocked):
			return [spot, false]
	var anchor: Vector2 = base + offsets[0]
	for step in range(1, Art.TAG_SEARCH_STEPS + 1):
		var radius: float = float(step) * Art.TAG_SEARCH_STEP
		for i in Art.TAG_SEARCH_ANGLES:
			var a: float = TAU * float(i) / float(Art.TAG_SEARCH_ANGLES)
			var spot: Vector2 = anchor + Vector2(cos(a), sin(a)) * radius
			if _fits(_spot_rect(spot, size), blocked):
				return [spot, true]
	return [anchor, false]


func _spot_rect(center: Vector2, size: Vector2) -> Rect2:
	return Rect2(center - size * 0.5, size)


func _draw_tags(snap: Dictionary, blocked: Array) -> void:
	var font := Look.font()
	# 耗时动作条：宽 30 高 4，中心先想着放头顶，同样躲脸和小牌。
	var bar_size := Vector2(Look.PROGRESS_W, Look.PROGRESS_H)
	for id in SQUAD_IDS:
		var unit: Dictionary = snap.squad[id]
		if bool(unit.down) or not (unit.order is Dictionary):
			continue
		var key: String = str(unit.order.keys()[0])
		if not ACTION_DURATIONS.has(key):
			continue
		var spot: Array = _find_spot(_to_px(unit.pos), bar_size, Look.PROGRESS_OFFSETS,
			blocked)
		blocked.append(_spot_rect(spot[0], bar_size).grow(Look.TAG_SEAM))
		_draw_progress(spot[0], int(unit.order_progress), int(ACTION_DURATIONS[key]),
			_unit_color(id))
	# 敌人的牌按编号占位：没有牌的实色巡逻敌人也占着自己的脸，不另外画。
	var tag_box := Look.TAG_SIZE + Vector2(0.0, Look.TAG_SPIKE_H)
	for enemy in snap.enemies:
		if not bool(enemy.seen_by_squad):
			continue
		var state: String = str(enemy.state)
		var text: String = ""
		var color: Color = Look.TAG_RETURN
		if state == "查看":
			text = "?"
			color = Look.TAG_QUESTION
		elif state == "追击" or state == "开火":
			text = "!"
			color = Look.TAG_ALERT
		elif state != "返回":
			continue
		var base: Vector2 = _to_px(enemy.pos)
		var spot: Array = _find_spot(base, tag_box, Look.TAG_OFFSETS, blocked)
		blocked.append(_spot_rect(spot[0], tag_box).grow(Look.TAG_SEAM))
		if bool(spot[1]):
			_leader_line(spot[0], base, Look.TAG_SIZE, color)
		_draw_tag(spot[0], text, color, font)


func _leader_line(tag: Vector2, unit: Vector2, size: Vector2, color: Color) -> void:
	# 挤开去的小牌拉一条短引线指回本人。
	var delta: Vector2 = unit - tag
	if delta.length() < 1.0:
		return
	var dir: Vector2 = delta.normalized()
	var start: Vector2 = tag + dir * (maxf(size.x, size.y) * 0.5 + 1.0)
	var end: Vector2 = unit - dir * Art.FACE_BLOCK_SIZE.y * 0.5
	if (end - start).dot(dir) <= 0.0:
		return
	_stroke(PackedVector2Array([start, end]), color, Look.TAG_LEADER_W)


func _stroke(pts: PackedVector2Array, color: Color, width: float) -> void:
	draw_polyline(pts, color, width, true)
	for p in pts:
		Paint.dot(self, p, width * 0.5, color)


func _draw_tag(center: Vector2, text: String, color: Color, font: Font) -> void:
	var rect := Rect2(center - Look.TAG_SIZE * 0.5, Look.TAG_SIZE)
	var ink: Color = Look.TAG_INK
	# 底部的小尖角
	var bottom: float = rect.end.y
	draw_colored_polygon(PackedVector2Array([
		Vector2(center.x - Look.TAG_SPIKE_HALF - Look.TAG_BORDER, bottom - 1.0),
		Vector2(center.x, bottom + Look.TAG_SPIKE_H),
		Vector2(center.x + Look.TAG_SPIKE_HALF + Look.TAG_BORDER, bottom - 1.0)]), ink)
	Paint.fill_round(self, rect, Look.TAG_RADIUS, ink)
	Paint.fill_round(self, rect.grow(-Look.TAG_BORDER),
		maxf(Look.TAG_RADIUS - Look.TAG_BORDER, 0.5), color)
	draw_colored_polygon(PackedVector2Array([
		Vector2(center.x - Look.TAG_SPIKE_HALF, bottom - Look.TAG_BORDER),
		Vector2(center.x, bottom + Look.TAG_SPIKE_H - Look.TAG_BORDER),
		Vector2(center.x + Look.TAG_SPIKE_HALF, bottom - Look.TAG_BORDER)]), color)
	if text != "":
		var base: float = Paint.baseline_for_center(font, center.y, Look.TAG_FONT)
		Paint.text_center(self, font, center.x, base, text, Look.TAG_FONT, ink)
	else:
		_draw_return_arrow(center)


func _draw_return_arrow(center: Vector2) -> void:
	# 宽 10 高 8、线宽 2 的回弯箭头：右边竖上去，绕个半圆，左边落下来带尖。
	var r: float = Look.TAG_ARROW_SIZE.x * 0.5 - 1.4
	var top: float = -Look.TAG_ARROW_SIZE.y * 0.5 + 0.2
	var pts: Array = [center + Vector2(r, -Look.TAG_ARROW_SIZE.y * 0.5 + 1.0),
		center + Vector2(r, top)]
	for i in 9:
		var a: float = PI * float(i) / 8.0
		pts.append(center + Vector2(cos(a) * r, top - sin(a) * 3.4))
	var tip: Vector2 = center + Vector2(-r, top + 3.8)
	pts.append(tip)
	_stroke(PackedVector2Array(pts), Look.TAG_INK, Look.TAG_ARROW_WIDTH)
	_stroke(PackedVector2Array([tip + Vector2(-2.3, -2.4), tip, tip + Vector2(2.3, -2.4)]),
		Look.TAG_INK, Look.TAG_ARROW_WIDTH)


func _draw_progress(center: Vector2, progress: int, duration: int, color: Color) -> void:
	var rect := Rect2(center - Vector2(Look.PROGRESS_W, Look.PROGRESS_H) * 0.5,
		Vector2(Look.PROGRESS_W, Look.PROGRESS_H))
	Paint.fill_round(self, rect, Look.PROGRESS_H * 0.5, Look.PROGRESS_BG)
	var ratio: float = clampf(float(progress) / float(maxi(duration, 1)), 0.0, 1.0)
	if ratio > 0.0:
		var fill := Rect2(rect.position, Vector2(maxf(rect.size.x * ratio, Look.PROGRESS_H),
			rect.size.y))
		fill.size.x = minf(fill.size.x, rect.size.x)
		Paint.fill_round(self, fill, Look.PROGRESS_H * 0.5, color)
	Paint.stroke_round(self, rect, Look.PROGRESS_H * 0.5, Look.PROGRESS_BORDER, 1.0)
