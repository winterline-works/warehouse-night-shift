extends Node2D

# 光和敌人视锥画在这一层：手电扇形在下，敌人视锥在上；整层压在人下面。
# 只读快照、地图和门状态，自己不算任何规则。

const Look = preload("res://ui/look.gd")
const Art = preload("res://ui/look_art.gd")
const Vision = preload("res://ui/vision.gd")
const Constants = preload("res://sim/constants.gd")

var sim = null
var lead_dir: Vector2 = Vector2(1.0, 0.0)

var _cones: ConeField = null
var _snap: Dictionary = {}
var _geo: Dictionary = {}


class ConeField extends Node2D:
	# 把可见敌人的视锥按先后叠成一块：后面的只画前面没盖住的部分，
	# 重叠处不再一层层加深，最高也就单张视锥的上限。
	var snap: Dictionary = {}
	var geo: Dictionary = {}

	func _draw() -> void:
		if snap.is_empty():
			return
		var half: float = deg_to_rad(Constants.ENEMY_VISION_HALF_ANGLE)
		var radius: float = Constants.ENEMY_VISION_RANGE_BLACKOUT if bool(snap.breaker_pulled) \
			else Constants.ENEMY_VISION_RANGE
		var list: Array = []
		for enemy in snap.enemies:
			if bool(enemy.seen_by_squad):
				list.append(enemy)
		# 开火的先画，重叠处留给上限更高的那一张。
		list.sort_custom(func(a, b): return _rank(a) < _rank(b))
		var covered: Array = []
		for enemy in list:
			_draw_cone(enemy, half, radius, covered)

	func _rank(enemy: Dictionary) -> int:
		return 0 if str(enemy.state) == "开火" else 1

	func _draw_cone(enemy: Dictionary, half: float, radius: float, covered: Array) -> void:
		var origin := Vector2(float(enemy.pos[0]), float(enemy.pos[1]))
		var angle: float = Vision.facing_angle(str(enemy.facing))
		var rays: Array = Vision.cone_rays(origin, angle, half, radius, geo,
			deg_to_rad(Look.VISION_ANGLE_STEP_DEG))
		if rays.size() < 2:
			return
		var firing: bool = str(enemy.state) == "开火"
		var far: Color = Look.VISION_FIRE_FAR if firing else Look.VISION_FAR
		var near: Color = Look.VISION_NEAR
		var poly := PackedVector2Array()
		poly.append(_to_px(origin))
		var dirs: Array = []
		for ray in rays:
			var dir := Vector2(cos(float(ray.angle)), sin(float(ray.angle)))
			dirs.append(dir)
			poly.append(_to_px(origin + dir * float(ray.dist)))
		if _signed_area(poly) < 0.0:
			poly.reverse()
		var parts: Array = [poly]
		for prev in covered:
			var next: Array = []
			for part in parts:
				next.append_array(Geometry2D.clip_polygons(part, prev))
			parts = next
			if parts.is_empty():
				break
		var center_px: Vector2 = _to_px(origin)
		for part in parts:
			if _signed_area(part) > 0.1:
				_fill_part(part, center_px, radius, near, far)
		covered.append(poly)
		# 两条朝向边
		var origin_px: Vector2 = _to_px(origin)
		for idx in [0, rays.size() - 1]:
			var ray: Dictionary = rays[idx]
			var dir: Vector2 = dirs[idx]
			draw_line(origin_px, _to_px(origin + dir * float(ray.dist)), Look.VISION_EDGE,
				Look.VISION_EDGE_WIDTH, true)
		# 远弧只画真正够到射程的那几段，别把墙边截断线也描红。
		var arc := PackedVector2Array()
		for i in rays.size():
			var ray: Dictionary = rays[i]
			if float(ray.dist) >= radius - 1e-4:
				arc.append(_to_px(origin + dirs[i] * radius))
			else:
				if arc.size() >= 2:
					draw_polyline(arc, Look.VISION_EDGE, Look.VISION_ARC_WIDTH, true)
				arc = PackedVector2Array()
		if arc.size() >= 2:
			draw_polyline(arc, Look.VISION_EDGE, Look.VISION_ARC_WIDTH, true)

	func _fill_part(part: PackedVector2Array, origin_px: Vector2, radius: float,
			near: Color, far: Color) -> void:
		var clean := PackedVector2Array()
		for p in part:
			if clean.is_empty() or clean[-1].distance_to(p) > 0.05:
				clean.append(p)
		if clean.size() >= 2 and clean[0].distance_to(clean[-1]) < 0.05:
			clean.remove_at(clean.size() - 1)
		if clean.size() < 3:
			return
		var radius_px: float = radius * Look.CELL
		var convex_parts: Array = Geometry2D.decompose_polygon_in_convex(clean)
		for piece in convex_parts:
			if piece.size() < 3:
				continue
			var colors: Array = []
			for p in piece:
				var t: float = clampf(p.distance_to(origin_px) / maxf(radius_px, 0.001), 0.0, 1.0)
				colors.append(near.lerp(far, t))
			for i in range(1, piece.size() - 1):
				var a: Vector2 = piece[0]
				var b: Vector2 = piece[i]
				var c: Vector2 = piece[i + 1]
				if absf((b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)) < 0.05:
					continue
				draw_polygon(PackedVector2Array([a, b, c]),
					PackedColorArray([colors[0], colors[i], colors[i + 1]]))

	func _signed_area(p: PackedVector2Array) -> float:
		var s: float = 0.0
		for i in p.size():
			var a: Vector2 = p[i]
			var b: Vector2 = p[(i + 1) % p.size()]
			s += a.x * b.y - b.x * a.y
		return s * 0.5

	func _to_px(p: Vector2) -> Vector2:
		return Look.MAP_ORIGIN + (p + Vector2(0.5, 0.5)) * Look.CELL


func _ready() -> void:
	# 视锥整组画完后再压一次不透明度，重叠处也不超过一半。
	_cones = ConeField.new()
	add_child(_cones)
	queue_redraw()


func sync(snap: Dictionary, rows: Array, geo: Dictionary, direction: Vector2) -> void:
	_snap = snap
	_geo = geo
	lead_dir = direction
	_cones.snap = snap
	_cones.geo = geo
	_cones.queue_redraw()


func _draw() -> void:
	if sim == null or _snap.is_empty():
		return
	_draw_flashlight()
	_draw_halo()


func _to_px(p: Vector2) -> Vector2:
	return Look.MAP_ORIGIN + (p + Vector2(0.5, 0.5)) * Look.CELL


static func flash_color(t: float) -> Color:
	# 按离光源的距离在四个色标之间取值。
	var stops: Array = Look.FLASH_RAMP_STOPS
	var colors: Array = Look.FLASH_RAMP_COLORS
	t = clampf(t, 0.0, 1.0)
	for i in range(stops.size() - 1):
		var a: float = float(stops[i])
		var b: float = float(stops[i + 1])
		if t <= b or i == stops.size() - 2:
			var f: float = 0.0
			if b > a:
				f = clampf((t - a) / (b - a), 0.0, 1.0)
			return colors[i].lerp(colors[i + 1], f)
	return colors[0]


func _draw_flashlight() -> void:
	var lead: Dictionary = _snap.squad["lead"]
	if bool(lead.down) or not bool(lead.flashlight):
		return
	var origin := Vector2(float(lead.pos[0]), float(lead.pos[1]))
	var angle: float = atan2(lead_dir.y, lead_dir.x)
	var half: float = deg_to_rad(Look.FLASH_HALF_ANGLE_DEG)
	var radius: float = Constants.LEAD_FLASHLIGHT_RANGE
	var rays: Array = Vision.cone_rays(origin, angle, half, radius, _geo,
		deg_to_rad(Look.FLASH_ANGLE_STEP_DEG))
	if rays.size() < 2:
		return
	var fade_deg: float = Look.FLASH_SIDE_FADE_DEG
	var steps: int = Look.FLASH_RADIAL_STEPS
	var pts: Array = []
	var cols: Array = []
	for ray in rays:
		var a: float = float(ray.angle)
		var off: float = rad_to_deg(absf(a - angle))
		var fade: float = 1.0
		if off > Look.FLASH_HALF_ANGLE_DEG - fade_deg:
			fade = clampf((Look.FLASH_HALF_ANGLE_DEG - off) / fade_deg, 0.0, 1.0)
		var d: float = float(ray.dist)
		var dir := Vector2(cos(a), sin(a))
		var row_pts: Array = []
		var row_cols: Array = []
		for k in steps + 1:
			var frac: float = float(k) / float(steps)
			var abs_d: float = d * frac
			var col: Color = flash_color(abs_d / radius)
			col.a *= fade
			row_pts.append(_to_px(origin + dir * abs_d))
			row_cols.append(col)
		pts.append(row_pts)
		cols.append(row_cols)
	for i in rays.size() - 1:
		for k in steps:
			var quad := PackedVector2Array([
				pts[i][k], pts[i][k + 1], pts[i + 1][k + 1], pts[i + 1][k]])
			var qcols := PackedColorArray([
				cols[i][k], cols[i][k + 1], cols[i + 1][k + 1], cols[i + 1][k]])
			draw_polygon(quad, qcols)


func _draw_halo() -> void:
	var lead: Dictionary = _snap.squad["lead"]
	if bool(lead.down):
		return
	var center: Vector2 = lamp_face_px(lead)
	if bool(lead.flashlight):
		draw_circle(center, Look.FLASH_HALO_D * 0.5, Look.FLASH_HALO_COLOR, true, -1.0, true)


static func lamp_face_px(lead: Dictionary) -> Vector2:
	var center: Vector2 = Look.MAP_ORIGIN + (Vector2(float(lead.pos[0]), float(lead.pos[1]))
		+ Vector2(0.5, 0.5)) * Look.CELL
	var off: Vector2 = (Art.ART_LEAD_LAMP_LENS_C - Art.ART_CENTER) * Art.ART_MAP_SCALE
	return center + off
