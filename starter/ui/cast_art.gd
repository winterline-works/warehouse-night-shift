extends "res://ui/brush.gd"


# 场上的其他人：圆盔守卫（含灰影）和还没救出来的被困者。
# 坐标以格心为原点、向右向下为正，单位就是最终像素；笔法沿用 brush.gd，颜色和尺寸在 look.gd。

var ghost := false
var short_gun := false
var facing := "east"


# ---------- 敌人 ----------

static func draw_foe(canvas: CanvasItem, center: Vector2, is_ghost: bool, dir: String,
		short: bool) -> void:
	var art := new()
	art.setup(canvas, center, 1.0, false, Art.FOE_INK)
	art.origin = Vector2.ZERO
	art.ghost = is_ghost
	art.facing = dir
	art.short_gun = short
	art._foe()


static func gun_end(center: Vector2, dir: String, short: bool) -> Vector2:
	# 枪口的位置，画枪和画火花都取这一处。
	var path: Array = Art.FOE_GUN_PATHS.get(dir, Art.FOE_GUN_PATHS["east"])
	var a: Vector2 = path[0]
	var b: Vector2 = path[1]
	if short:
		b = a + (b - a) * Art.FOE_GUN_SHORT
	return center + b


func _ink_col() -> Color:
	if ghost:
		return Color(Art.GHOST_EDGE.r, Art.GHOST_EDGE.g, Art.GHOST_EDGE.b, Look.GHOST_ALPHA)
	return Art.FOE_INK


func _col(normal: Color, gray: Color) -> Color:
	if not ghost:
		return normal
	return Color(gray.r, gray.g, gray.b, Look.GHOST_ALPHA)


func _foe() -> void:
	ink = _ink_col()
	var lw: float = Art.FOE_OUTLINE
	var seam: float = Art.FOE_SEAM
	_shadow(Art.FOE_SHADOW_OFF, Art.FOE_SHADOW_SIZE, Art.FOE_SHADOW,
		Art.FOE_SHADOW_ALPHA)
	# 圆肩
	_rrect(Art.FOE_SHOULDER_C, Art.FOE_SHOULDER_SIZE, Art.FOE_SHOULDER_R, 0.0,
		_col(Art.FOE_SHOULDER, Art.GHOST_MAIN), lw)
	# 圆盔：左上弧光，右侧压一道暗红（面罩下面那截盔面本来就露不出来）
	_rrect(Art.FOE_HELMET_C, Art.FOE_HELMET_SIZE, Art.FOE_HELMET_R, 0.0,
		_col(Art.FOE_HELMET, Art.GHOST_MAIN), lw)
	_ellipse(Art.FOE_HI_C, Art.FOE_HI_SIZE * 0.5, _col(Art.FOE_HI, Art.GHOST_DETAIL),
		0.0, Art.FOE_HI_DEG)
	_arc(Art.FOE_HELMET_C, Art.FOE_DARK_RADII, Art.FOE_DARK_FROM, Art.FOE_DARK_TO,
		Art.FOE_DARK_W, _col(Art.FOE_DARK, Art.GHOST_EDGE))
	# 面罩压在头的下半部
	_rrect(Art.FOE_VISOR_C, Art.FOE_VISOR_SIZE, Art.FOE_VISOR_R, 0.0,
		_col(Art.FOE_VISOR, Art.GHOST_VISOR))
	# 两道斜眉，内端略低；下面各接一只竖眼，和护片之间断开
	for brow in [Art.FOE_BROW_L, Art.FOE_BROW_R]:
		_line(brow, Art.FOE_BROW_W, _col(Art.FOE_BROW, Art.GHOST_DETAIL))
	for side in [-1.0, 1.0]:
		_ellipse(Vector2(side * Art.FOE_EYE_X, Art.FOE_EYE_Y), Art.FOE_EYE_SIZE * 0.5,
			_col(Art.FOE_EYE, Art.GHOST_DETAIL))
	# 胸前短护片
	_rrect(Art.FOE_CHEST_C, Art.FOE_CHEST_SIZE, Art.FOE_CHEST_R, 0.0,
		_col(Art.FOE_CHEST, Art.GHOST_DETAIL))
	_gun()


func _gun() -> void:
	var path: Array = Art.FOE_GUN_PATHS.get(facing, Art.FOE_GUN_PATHS["east"])
	var a: Vector2 = path[0]
	var b: Vector2 = path[1]
	var dir: Vector2 = (b - a).normalized()
	var length: float = a.distance_to(b)
	if short_gun:
		length *= Art.FOE_GUN_SHORT
		b = a + dir * length
	var deg: float = rad_to_deg(atan2(dir.y, dir.x))
	var seam: float = Art.FOE_SEAM
	# 护手压在肩头，后面接枪管，末端一个炮口。
	_rrect(a + dir * Art.FOE_GUN_GUARD_OFF, Art.FOE_GUN_GUARD_SIZE, Art.FOE_GUN_GUARD_R,
		deg, _col(Art.FOE_GUN, Art.GHOST_DETAIL), seam)
	var start: Vector2 = a + dir * Art.FOE_GUN_BARREL_START
	var barrel_len: float = maxf(length - Art.FOE_GUN_BARREL_START, 1.0)
	_rrect((start + b) * 0.5, Vector2(barrel_len, Art.FOE_GUN_W), Art.FOE_GUN_W * 0.45, deg,
		_col(Art.FOE_GUN, Art.GHOST_MAIN), seam)
	_rrect(b, Art.FOE_MUZZLE_SIZE, Art.FOE_MUZZLE_R, deg,
		_col(Art.FOE_GUN_DARK, Art.GHOST_EDGE), seam)


# ---------- 没救出来的被困者：低头缩肩、双手抱膝 ----------

func _hair_arch_pts() -> PackedVector2Array:
	var c: Vector2 = Art.TRAP_HAIR_C
	var r: Vector2 = Art.TRAP_HAIR_SIZE * 0.5
	var pts := PackedVector2Array()
	for i in 25:
		var a: float = PI + PI * float(i) / 24.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	var inner_c: Vector2 = Art.TRAP_HAIR_ARCH_C
	var inner_r: Vector2 = Art.TRAP_HAIR_ARCH_R
	for i in 21:
		var a: float = PI * float(i) / 20.0
		pts.append(inner_c + Vector2(cos(a) * inner_r.x, -sin(a) * inner_r.y))
	return pts


static func draw_trapped(canvas: CanvasItem, center: Vector2) -> void:
	var art := new()
	art.setup(canvas, center, 1.0, false, Art.FOE_INK)
	art.origin = Vector2.ZERO
	art._trapped()


func _trapped() -> void:
	ink = Art.FOE_INK
	var lw: float = Art.FOE_OUTLINE
	var seam: float = Art.FOE_SEAM
	_shadow(Art.TRAP_SHADOW_OFF, Art.TRAP_SHADOW_SIZE, Art.TRAP_SHADOW, Art.TRAP_SHADOW_ALPHA)
	# 外套和缩起来的肩
	_rrect(Art.TRAP_COAT_C, Art.TRAP_COAT_SIZE, Art.TRAP_COAT_R, 0.0, Art.TRAP_COAT, lw)
	# 两只膝盖
	for knee in Art.TRAP_KNEE_C:
		_ellipse(knee, Vector2(Art.TRAP_KNEE_D, Art.TRAP_KNEE_D) * 0.5, Art.TRAP_KNEE,
			seam)
	# 两只袖子从肩斜向内抱住腿
	for i in Art.TRAP_SHOULDER_C.size():
		var shoulder: Vector2 = Art.TRAP_SHOULDER_C[i]
		var knee: Vector2 = Art.TRAP_KNEE_C[i]
		var end: Vector2 = shoulder + (knee - shoulder).normalized() * Art.TRAP_SLEEVE_L
		_line([shoulder, end], Art.TRAP_SLEEVE_W, Art.TRAP_COAT, seam)
	# 鞋底落在 y=14
	for shoe in Art.TRAP_SHOE_C:
		_rrect(shoe, Art.TRAP_SHOE_SIZE, Art.TRAP_SHOE_R, 0.0, Art.TRAP_SHOE, seam)
	# 脸和头发整张往右下倾 9 度
	var saved: Array = _push(Vector2.ZERO, Art.TRAP_FACE_DEG)
	_ellipse(Art.TRAP_FACE_C, Art.TRAP_FACE_SIZE * 0.5, Art.TRAP_SKIN, lw, 0.0, 32)
	# 拱形发盖：外面一圈大拱，底下掏一个小拱，额头的中间露在拱口里。
	_poly(_hair_arch_pts(), Art.TRAP_HAIR, seam)
	for bang in Art.TRAP_BANGS:
		_leaf(bang[0], bang[1], Art.TRAP_BANG_W, bang[2], Art.TRAP_HAIR, seam)
	_ellipse(Art.TRAP_HAIR_HI_C, Art.TRAP_HAIR_HI_SIZE * 0.5, Art.TRAP_HAIR_HI, 0.0,
		Art.TRAP_HAIR_HI_DEG)
	# 两只下垂的闭眼弧和一张小倒 U 嘴
	for eye in Art.TRAP_EYE_C:
		_arc(eye, Art.TRAP_EYE_R, PI, TAU, Art.TRAP_EXPR_LW, ink, 8)
	_arc(Art.TRAP_MOUTH_C, Art.TRAP_MOUTH_R, PI, TAU, Art.TRAP_EXPR_LW, ink, 8)
	_pop(saved)
	# 两只小手露在袖口，压在脸和膝盖前面
	for hand in Art.TRAP_HAND_C:
		_rrect(hand, Art.TRAP_HAND_SIZE, Art.TRAP_HAND_R, 0.0, Art.TRAP_SKIN)
