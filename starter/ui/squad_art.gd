extends "res://ui/brush.gd"


# 三名队员的矢量画法：卡片头像按 72×72 方格稿原大画，地图上把稿心对准格中心再除以 1.9。
# 笔法在 brush.gd，颜色和尺寸都从 look.gd 取。

var lamp_on: bool = true
# 眼睛和嘴的样式：站着睁眼微笑；卡片里倒下时闭眼，地图上倒下时画叉。
var eye_style: String = "open"
var mouth_style: String = "smile"


static func draw(canvas: CanvasItem, kind: String, center: Vector2, scale: float,
		is_detail: bool, opts: Dictionary = {}) -> void:
	var art := new(canvas, center, scale, is_detail, opts)
	if not is_detail:
		art._map_shadow()
	art.lamp_on = bool(opts.get("flashlight", true))
	art.eye_style = str(opts.get("eyes", "open"))
	art.mouth_style = str(opts.get("mouth", "smile"))
	match kind:
		"lead":
			art._lead()
		"medic":
			art._medic()
		"engineer":
			art._engineer()
		"trapped_freed":
			art._trapped_freed()


func _init(canvas: CanvasItem, center: Vector2, scale: float, is_detail: bool,
		opts: Dictionary) -> void:
	setup(canvas, center, scale, is_detail, Art.ART_INK)
	origin = Art.ART_CENTER
	lw_out = Art.ART_OUTLINE if detail else Art.ART_MAP_OUTLINE
	lw_in = Art.ART_SEAM if detail else Art.ART_MAP_SEAM
	lamp_on = bool(opts.get("flashlight", true))


func _map_shadow() -> void:
	_shadow(Art.ART_MAP_SHADOW_OFFSET, Art.ART_MAP_SHADOW_SIZE, Art.ART_MAP_SHADOW,
		Art.ART_MAP_SHADOW_ALPHA)

# ---------- 共用脸和身子 ----------

func _body_base(color: Color, left: Color, right: Color) -> void:
	_group([
		[Art.ART_BODY_C, Art.ART_BODY_SIZE, Art.ART_BODY_R, 0.0, color],
		[Art.ART_SHOULDER_L, Art.ART_SHOULDER_SIZE, Art.ART_SHOULDER_RADIUS,
			Art.ART_SHOULDER_DEG, left],
		[Art.ART_SHOULDER_R, Art.ART_SHOULDER_SIZE, Art.ART_SHOULDER_RADIUS,
			-Art.ART_SHOULDER_DEG, right],
	], lw_out)


func _face_base(shift: Vector2) -> void:
	_ellipse(Art.ART_EAR_C + shift, Art.ART_EAR_SIZE * 0.5, Art.ART_EAR, lw_out)
	_rrect(Art.ART_FACE_C + shift, Art.ART_FACE_SIZE, Art.ART_FACE_R, 0.0,
		Art.ART_SKIN, lw_out)
	_cheek_shade(shift)
	var shade := Color(Art.ART_FOREHEAD_SHADE.r, Art.ART_FOREHEAD_SHADE.g,
		Art.ART_FOREHEAD_SHADE.b, Art.ART_FOREHEAD_ALPHA)
	_rrect(Art.ART_FOREHEAD_SHADE_C + shift, Art.ART_FOREHEAD_SHADE_SIZE,
		Art.ART_FOREHEAD_SHADE_R, 0.0, shade)


func _cheek_shade(shift: Vector2) -> void:
	# 月牙贴着墨边内侧的脸左缘，外沿是一条直线，内沿往右鼓，上下两端收成尖。
	var left: float = Art.ART_FACE_C.x - Art.ART_FACE_SIZE.x * 0.5 + _d(lw_out)
	var top: float = Art.ART_CHEEK_SHADE_TOP
	var bottom: float = Art.ART_CHEEK_SHADE_BOTTOM
	var steps: int = 8
	var pts := PackedVector2Array()
	pts.append(Vector2(left, top) + shift)
	for i in range(1, steps):
		var t: float = float(i) / float(steps)
		pts.append(Vector2(left + Art.ART_CHEEK_SHADE_W * sin(PI * t),
			lerpf(top, bottom, t)) + shift)
	pts.append(Vector2(left, bottom) + shift)
	_poly(pts, Art.ART_CHEEK_SHADE)


func _eyes(shift: Vector2) -> void:
	for eye in [Art.ART_EYE_L + shift, Art.ART_EYE_R + shift]:
		match eye_style:
			"cross":
				_cross_eye(eye)
			"closed":
				_closed_eye(eye)
			_:
				_ellipse(eye, Art.ART_EYE_SIZE * 0.5, Art.ART_EYE)
				cv.draw_circle(_p(eye + Art.ART_EYE_HI_OFF), Art.ART_EYE_HI_R * s,
					Art.ART_EYE_HI, true, -1.0, true)


func _cross_eye(eye: Vector2) -> void:
	# 躺在地上的人两只叉眼，大小按最终像素给。
	var r: float = _d(Art.DOWN_EYE_CROSS_SIZE * 0.5)
	var lw: float = _d(Art.DOWN_EYE_CROSS_LW)
	_line([eye + Vector2(-r, -r), eye + Vector2(r, r)], lw, ink)
	_line([eye + Vector2(-r, r), eye + Vector2(r, -r)], lw, ink)


func _closed_eye(eye: Vector2) -> void:
	# 卡片里倒下的人：下垂的闭眼弧，两端比中间低。
	var w: float = Art.ART_CLOSED_EYE_W * 0.5
	var pts: Array = _bezier(eye + Vector2(-w, 0.0), eye + Vector2(w, 0.0),
		eye + Vector2(0.0, -Art.ART_CLOSED_EYE_H * 2.0), 8)
	_line(pts, Art.ART_CLOSED_EYE_LW, ink)


func _mouth(shift: Vector2) -> void:
	match mouth_style:
		"flat":
			var mc: Vector2 = Art.ART_MOUTH_C + shift
			var half: float = Art.ART_FLAT_MOUTH_W * 0.5
			_line([mc + Vector2(-half, 0.0), mc + Vector2(half, 0.0)],
				Art.ART_FLAT_MOUTH_LW, ink)
		"none":
			pass
		_:
			_closed_mouth(shift)


func _blush(shift: Vector2) -> void:
	var col := Color(Art.ART_BLUSH.r, Art.ART_BLUSH.g, Art.ART_BLUSH.b,
		Art.ART_BLUSH_ALPHA)
	_ellipse(Art.ART_BLUSH_L + shift, Art.ART_BLUSH_L_SIZE * 0.5, col)
	_ellipse(Art.ART_BLUSH_R + shift, Art.ART_BLUSH_R_SIZE * 0.5, col)


func _closed_mouth(shift: Vector2) -> void:
	var mc: Vector2 = Art.ART_MOUTH_C + shift
	var half: float = Art.ART_MOUTH_W * 0.5
	var pts: Array = _bezier(mc + Vector2(-half, 0.0), mc + Vector2(half, 0.0),
		mc + Vector2(0.0, Art.ART_MOUTH_DROP * 2.0), 8)
	_line(pts, _d(lw_in), ink)


func _brows(shift: Vector2) -> void:
	for seg in [Art.ART_LEAD_BROW_L, Art.ART_LEAD_BROW_R]:
		var a: Vector2 = seg[0] + shift
		var b: Vector2 = seg[1] + shift
		_line([a, b], Art.ART_LEAD_BROW_W, ink)


# ---------- 队长 ----------

func _lead() -> void:
	_body_base(Art.ART_LEAD_BODY, Art.ART_LEAD_SHOULDER, Art.ART_LEAD_SHOULDER)
	# 左肩的青色斜色片。
	_rrect(Art.ART_LEAD_PATCH_C, Art.ART_LEAD_PATCH_SIZE, Art.ART_LEAD_PATCH_R,
		Art.ART_SHOULDER_DEG,
		Art.ART_LEAD_PATCH)
	# 胸前两块护板。
	for pc in Art.ART_LEAD_PADS:
		_rrect(pc, Art.ART_LEAD_PAD_SIZE, Art.ART_LEAD_PAD_R, 0.0, Art.ART_LEAD_PAD, lw_in)
		if detail:
			_rrect(pc + Vector2(0.0, -Art.ART_LEAD_PAD_SIZE.y * 0.5 + Art.ART_LEAD_PAD_TOP_H),
				Vector2(Art.ART_LEAD_PAD_SIZE.x - Art.ART_LEAD_PAD_TOP_INSET,
				Art.ART_LEAD_PAD_TOP_H - Art.ART_LEAD_PAD_TOP_H_ADJ), Art.ART_LEAD_PAD_TOP_R,
				0.0, Art.ART_LEAD_PAD_TOP)
	# 右耳罩在脸后面，只露一条边。
	_rrect(Art.ART_LEAD_EARCUP_R_C, Art.ART_LEAD_EARCUP_R_SIZE,
		Art.ART_LEAD_EARCUP_R_SMALL, 0.0,
		Art.ART_LEAD_EARCUP, lw_out)
	_face_base(Vector2.ZERO)
	# 两束深栗色短刘海。
	for bang in Art.ART_LEAD_BANGS:
		var x: float = bang.x
		var tip_y: float = bang.y + Art.ART_LEAD_BANG_TIP_DY
		_leaf(Vector2(x, Art.ART_LEAD_BANG_TOP), Vector2(x, tip_y), bang.z,
			Art.ART_LEAD_BANG_BEND,
			Art.ART_LEAD_HAIR, lw_in)
	_eyes(Vector2.ZERO)
	_blush(Vector2.ZERO)
	_brows(Vector2.ZERO)
	_mouth(Vector2.ZERO)
	# 左耳罩压在脸边。
	_rrect(Art.ART_LEAD_EARCUP_C, Art.ART_LEAD_EARCUP_SIZE, Art.ART_LEAD_EARCUP_R, 0.0,
		Art.ART_LEAD_EARCUP, lw_out)
	if detail:
		var strip_c: Vector2 = Art.ART_LEAD_EARCUP_C + Vector2(
			-Art.ART_LEAD_EARCUP_SIZE.x * 0.5 + Art.ART_LEAD_EARCUP_STRIP_W * 0.5, 0.0)
		_rrect(strip_c, Vector2(Art.ART_LEAD_EARCUP_STRIP_W,
			Art.ART_LEAD_EARCUP_SIZE.y - Art.ART_LEAD_EARCUP_STRIP_MARGIN),
			Art.ART_LEAD_EARCUP_STRIP_R, 0.0, Art.ART_LEAD_EARCUP_LT)
	_lead_helmet()


func _lead_helmet() -> void:
	_dome(Art.ART_LEAD_HELMET_C, Art.ART_LEAD_HELMET_R, Art.ART_LEAD_HELMET, lw_out)
	_ellipse(Art.ART_LEAD_DARK_C, Art.ART_LEAD_DARK_SIZE * 0.5, Art.ART_LEAD_HELMET_DARK)
	_ellipse(Art.ART_LEAD_HI_C, Art.ART_LEAD_HI_SIZE * 0.5, Art.ART_LEAD_HELMET_HI,
		0.0, Art.ART_LEAD_HI_DEG)
	# 青带下面压一条深蓝。
	var dark_pts: Array = []
	for p in Art.ART_LEAD_BAND:
		dark_pts.append(p + Vector2(0.0, Art.ART_LEAD_BAND_DARK_DY))
	_line(dark_pts, Art.ART_LEAD_BAND_DARK_W, Art.ART_LEAD_BAND_DARK)
	_line(Art.ART_LEAD_BAND, Art.ART_LEAD_BAND_W, Art.ART_LEAD_STRIPE)
	# 弯帽檐。
	_line(Art.ART_LEAD_BRIM, Art.ART_LEAD_BRIM_W, Art.ART_LEAD_HELMET, lw_out)
	# 耳罩上方的蓝色护片。
	_rrect(Art.ART_LEAD_WING_C, Art.ART_LEAD_WING_SIZE, Art.ART_LEAD_WING_R,
		Art.ART_LEAD_WING_DEG,
		Art.ART_LEAD_HELMET, lw_out)
	_lead_lamp()


func _lead_lamp() -> void:
	if lamp_on:
		var glow := Color(Art.ART_LEAD_LAMP_GLOW.r, Art.ART_LEAD_LAMP_GLOW.g,
			Art.ART_LEAD_LAMP_GLOW.b, Art.ART_LEAD_LAMP_GLOW_ALPHA)
		cv.draw_circle(_p(Art.ART_LEAD_LAMP_GLOW_C), Art.ART_LEAD_LAMP_GLOW_R * s, glow,
			true, -1.0, true)
	_rrect(Art.ART_LEAD_LAMP_C, Art.ART_LEAD_LAMP_SIZE, Art.ART_LEAD_LAMP_R, 0.0,
		Art.ART_LEAD_LAMP_BODY, lw_out)
	var ring_c: Vector2 = Art.ART_LEAD_LAMP_C + Vector2(
		-Art.ART_LEAD_LAMP_SIZE.x * 0.5 + Art.ART_LEAD_LAMP_RING_W * 0.5
			+ Art.ART_LEAD_LAMP_RING_OFF, 0.0)
	_rrect(ring_c, Vector2(Art.ART_LEAD_LAMP_RING_W,
		Art.ART_LEAD_LAMP_SIZE.y - Art.ART_LEAD_LAMP_RING_MARGIN),
		Art.ART_LEAD_LAMP_RING_R, 0.0, Art.ART_LEAD_LAMP_RING)
	_ellipse(Art.ART_LEAD_LAMP_LENS_C, Art.ART_LEAD_LAMP_LENS_SIZE * 0.5, ink)
	var face_col: Color = Art.ART_LEAD_LAMP_ON if lamp_on else Art.ART_LEAD_LAMP_OFF
	_ellipse(Art.ART_LEAD_LAMP_LENS_C, Art.ART_LEAD_LAMP_FACE_SIZE * 0.5, face_col)
	cv.draw_circle(_p(Art.ART_LEAD_LAMP_HI_C), Art.ART_LEAD_LAMP_HI_SIZE.x * 0.5 * s,
		Art.ART_LEAD_LAMP_HI, true, -1.0, true)


# ---------- 医护 ----------

func _medic() -> void:
	# 左后的整滴马尾，一圈外轮廓，不再串三颗圆。
	_leaf(Art.ART_MEDIC_TAIL_BASE_PT, Art.ART_MEDIC_TAIL_TIP_PT,
		Art.ART_MEDIC_TAIL_SIZE.x, Art.ART_MEDIC_TAIL_BEND,
		Art.ART_MEDIC_TAIL_BASE, lw_out)
	_leaf(Art.ART_MEDIC_TAIL_LEAF_BASE_PT, Art.ART_MEDIC_TAIL_LEAF_TIP_PT,
		Art.ART_MEDIC_TAIL_LEAF_SIZE.x, 0.0, Art.ART_MEDIC_TAIL_LEAF)
	_rrect(Art.ART_MEDIC_TIE_C, Art.ART_MEDIC_TIE_SIZE, Art.ART_MEDIC_TIE_R, 0.0,
		Art.ART_MEDIC_TIE)
	# 脸后的深棕发团。
	_ellipse(Art.ART_MEDIC_HAIR_BACK_C, Art.ART_MEDIC_HAIR_BACK_SIZE * 0.5,
		Art.ART_MEDIC_HAIR_BACK, lw_out)
	_body_base(Art.ART_MEDIC_BODY_NEAR, Art.ART_MEDIC_BODY_NEAR, Art.ART_MEDIC_BODY_FAR)
	# 两根深绿背带和浅薄荷扣。
	for x in Art.ART_MEDIC_STRAP_X:
		_rrect(Vector2(x, Art.ART_MEDIC_STRAP_CY), Art.ART_MEDIC_STRAP_SIZE,
			Art.ART_MEDIC_STRAP_R, 0.0,
			Art.ART_MEDIC_STRAP, lw_in)
		if detail:
			_rrect(Vector2(x, Art.ART_MEDIC_STRAP_CY),
				Vector2(Art.ART_MEDIC_BUCKLE_W, Art.ART_MEDIC_BUCKLE_H),
				Art.ART_MEDIC_BUCKLE_R, 0.0,
				Art.ART_MEDIC_BUCKLE)
	# 弯围领，下沿压一道更深的绿。
	_rrect(Art.ART_COLLAR_C, Art.ART_MEDIC_COLLAR_SIZE, Art.ART_MEDIC_COLLAR_R, 0.0,
		Art.ART_MEDIC_COLLAR, lw_in)
	_rrect(Art.ART_COLLAR_C + Art.ART_MEDIC_COLLAR_LOW_OFF, Art.ART_MEDIC_COLLAR_LOW_SIZE,
		Art.ART_MEDIC_COLLAR_LOW_R, 0.0,
		Art.ART_MEDIC_COLLAR_LOW)
	_face_base(Vector2.ZERO)
	# 侧发和偏分刘海。
	_leaf(Art.ART_MEDIC_SIDE_L_BASE, Art.ART_MEDIC_SIDE_L_TIP, Art.ART_MEDIC_SIDE_L_W,
		Art.ART_MEDIC_SIDE_L_BEND, Art.ART_MEDIC_HAIR, lw_in)
	_leaf(Art.ART_MEDIC_SIDE_R_BASE, Art.ART_MEDIC_SIDE_R_TIP, Art.ART_MEDIC_SIDE_R_W,
		Art.ART_MEDIC_SIDE_R_BEND, Art.ART_MEDIC_HAIR, lw_in)
	_leaf(Art.ART_MEDIC_BANG_BASE, Art.ART_MEDIC_BANG_TIP, Art.ART_MEDIC_BANG_W,
		Art.ART_MEDIC_BANG_BEND, Art.ART_MEDIC_HAIR, lw_in)
	_leaf(Art.ART_MEDIC_BANG2_BASE, Art.ART_MEDIC_BANG2_TIP, Art.ART_MEDIC_BANG2_W,
		Art.ART_MEDIC_BANG2_BEND, Art.ART_MEDIC_HAIR, lw_in)
	_eyes(Vector2.ZERO)
	_blush(Vector2.ZERO)
	if mouth_style == "smile":
		_smile_mouth()
	else:
		_mouth(Vector2.ZERO)
	if detail:
		_line(Art.ART_MEDIC_LASH, _d(Art.ART_MEDIC_LASH_W), ink)
	_medic_helmet()


func _bowl_pts(center: Vector2, size: Vector2, inset: float) -> PackedVector2Array:
	var w: float = maxf(size.x * 0.5 - inset, 0.2)
	var top: float = center.y - size.y * 0.5 + inset
	var h: float = maxf(size.y - 2.0 * inset, 0.2)
	var pts := PackedVector2Array()
	pts.append(Vector2(center.x - w, top))
	pts.append(Vector2(center.x + w, top))
	for i in range(1, 12):
		var a: float = PI * float(i) / 12.0
		pts.append(Vector2(center.x + cos(a) * w, top + sin(a) * h))
	return pts


func _smile_mouth() -> void:
	var mc: Vector2 = Art.ART_MEDIC_MOUTH_C
	var size: Vector2 = Art.ART_MEDIC_MOUTH_SIZE
	_poly(_bowl_pts(mc, size, 0.0), Art.ART_MEDIC_MOUTH_OUT)
	_poly(_bowl_pts(mc, size, Art.ART_MEDIC_LIP_INSET), Art.ART_MEDIC_MOUTH_IN)
	var inner_bottom: float = mc.y + size.y * 0.5 - Art.ART_MEDIC_LIP_INSET
	var tongue_c := Vector2(mc.x, inner_bottom - Art.ART_MEDIC_TONGUE_SIZE.y * 0.5
		- Art.ART_MEDIC_TONGUE_DROP)
	_ellipse(tongue_c, Art.ART_MEDIC_TONGUE_SIZE * 0.5, Art.ART_MEDIC_TONGUE)


func _medic_helmet() -> void:
	_dome(Art.ART_MEDIC_HELMET_C, Art.ART_MEDIC_HELMET_R, Art.ART_MEDIC_HELMET, lw_out)
	_ellipse(Art.ART_MEDIC_HELMET_SHADE_C, Art.ART_MEDIC_HELMET_SHADE_SIZE * 0.5,
		Art.ART_MEDIC_HELMET_SHADE)
	_line(Art.ART_MEDIC_BRIM, Art.ART_MEDIC_BRIM_W, Art.ART_MEDIC_HELMET, lw_out)
	# 左侧护翼压住发团上缘。
	_rrect(Art.ART_MEDIC_WING_C, Art.ART_MEDIC_WING_SIZE, Art.ART_MEDIC_WING_R,
		Art.ART_MEDIC_WING_DEG,
		Art.ART_MEDIC_HELMET, lw_out)
	# 两条薄荷绿斜带，四周留 2 宽白边。
	_rrect(Art.ART_MEDIC_BAND_C, Art.ART_MEDIC_BAND_SIZE, Art.ART_MEDIC_BAND_R,
		Art.ART_MEDIC_WING_DEG, Art.ART_MEDIC_HELMET)
	_rrect(Art.ART_MEDIC_BAND_C, Art.ART_MEDIC_BAND_IN_SIZE, Art.ART_MEDIC_BAND_IN_R,
		Art.ART_MEDIC_WING_DEG, Art.ART_MEDIC_MINT)
	_rrect(Art.ART_MEDIC_SIDE_BAND_C, Art.ART_MEDIC_SIDE_BAND_SIZE,
		Art.ART_MEDIC_SIDE_BAND_R,
		Art.ART_MEDIC_SIDE_BAND_DEG, Art.ART_MEDIC_HELMET)
	_rrect(Art.ART_MEDIC_SIDE_BAND_C, Art.ART_MEDIC_SIDE_BAND_IN_SIZE,
		Art.ART_MEDIC_SIDE_BAND_IN_R,
		Art.ART_MEDIC_SIDE_BAND_DEG, Art.ART_MEDIC_MINT)
	# 红十字。
	_rrect(Art.ART_MEDIC_CROSS_C, Art.ART_MEDIC_CROSS_V, Art.ART_MEDIC_CROSS_R, 0.0,
		Art.ART_MEDIC_CROSS)
	_rrect(Art.ART_MEDIC_CROSS_C, Art.ART_MEDIC_CROSS_H, Art.ART_MEDIC_CROSS_R, 0.0,
		Art.ART_MEDIC_CROSS)


# ---------- 工兵 ----------

func _engineer() -> void:
	var shift: Vector2 = Art.ART_ENG_SHIFT
	_body_base(Art.ART_ENG_BODY, Art.ART_ENG_SLEEVE, Art.ART_ENG_SLEEVE)
	_poly(PackedVector2Array(Art.ART_ENG_VNECK_PTS), Art.ART_ENG_VNECK, lw_in)
	# 背心两侧竖带。
	for x in Art.ART_ENG_STRAP_X:
		var mid: float = (Art.ART_ENG_STRAP_Y.x + Art.ART_ENG_STRAP_Y.y) * 0.5
		var h: float = Art.ART_ENG_STRAP_Y.y - Art.ART_ENG_STRAP_Y.x
		_rrect(Vector2(x, mid), Vector2(Art.ART_ENG_STRAP_W, h), Art.ART_ENG_STRAP_R, 0.0,
			Art.ART_ENG_STRAP)
	# 两道反光条，中缝留空。
	for y in Art.ART_ENG_REFLECT_Y:
		var half_gap: float = Art.ART_ENG_REFLECT_GAP
		_rrect(Vector2((Art.ART_ENG_REFLECT_X.x + 36.0 - half_gap) * 0.5, y),
			Vector2(36.0 - half_gap - Art.ART_ENG_REFLECT_X.x, Art.ART_ENG_REFLECT_H),
			Art.ART_ENG_REFLECT_R, 0.0,
			Art.ART_ENG_REFLECT)
		_rrect(Vector2((36.0 + half_gap + Art.ART_ENG_REFLECT_X.y) * 0.5, y),
			Vector2(Art.ART_ENG_REFLECT_X.y - 36.0 - half_gap, Art.ART_ENG_REFLECT_H),
			Art.ART_ENG_REFLECT_R, 0.0,
			Art.ART_ENG_REFLECT)
	_face_base(shift)
	# 短软三角形刘海，偏向右。
	var bang_base: Vector2 = Art.ART_ENG_BANG_C + Art.ART_ENG_BANG_BASE_OFF
	var bang_tip: Vector2 = Art.ART_ENG_BANG_C + Art.ART_ENG_BANG_TIP_OFF
	_leaf(bang_base, bang_tip, Art.ART_ENG_BANG_W, Art.ART_ENG_BANG_BEND,
		Art.ART_ENG_HAIR, lw_in)
	_eyes(shift)
	_blush(shift)
	_mouth(shift)
	_engineer_hat()
	_engineer_wrench()
	_engineer_glove()


func _eng_hat_pts() -> PackedVector2Array:
	var center: Vector2 = Art.ART_ENG_HAT_C
	var radii: Vector2 = Art.ART_ENG_HAT_R
	var pts := PackedVector2Array()
	var steps: int = 24
	for i in steps + 1:
		var a: float = PI + PI * float(i) / float(steps)
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	var bottom: float = Art.ART_ENG_HAT_BOTTOM - center.y
	pts.append(center + Vector2(radii.x, bottom))
	pts.append(center + Vector2(-radii.x, bottom))
	return pts


func _engineer_hat() -> void:
	_poly(_eng_hat_pts(), Art.ART_ENG_HAT, lw_out)
	_ellipse(Art.ART_ENG_HAT_HI_C, Art.ART_ENG_HAT_HI_SIZE * 0.5, Art.ART_ENG_HAT_HI,
		0.0, Art.ART_ENG_HAT_HI_DEG)
	_ellipse(Art.ART_ENG_HAT_SHADE_C, Art.ART_ENG_HAT_SHADE_SIZE * 0.5,
		Art.ART_ENG_HAT_SHADE)
	# 从帽顶往右下弯的凸棱，暗侧压着亮侧。
	for idx in Art.ART_ENG_RIDGES.size():
		if idx == 1 and not detail:
			continue
		var w: float = Art.ART_ENG_RIDGE_W[idx]
		_line(Art.ART_ENG_RIDGES[idx], w, Art.ART_ENG_RIDGE_DARK)
		var light: Array = []
		for p in Art.ART_ENG_RIDGES[idx]:
			light.append(p + Vector2(w * Art.ART_ENG_RIDGE_HI_X, 0.0))
		_line(light, w * Art.ART_ENG_RIDGE_HI_W, Art.ART_ENG_RIDGE_LIGHT)
	# 向两边伸出的帽檐，上缘一道亮黄。
	_line(Art.ART_ENG_BRIM, Art.ART_ENG_BRIM_W, Art.ART_ENG_HAT, lw_out)
	var hi: Array = []
	for p in Art.ART_ENG_BRIM:
		hi.append(p + Vector2(0.0, Art.ART_ENG_BRIM_HI_DY))
	_line(hi, Art.ART_ENG_BRIM_HI_W, Art.ART_ENG_HAT_HI)


func _jaw_shape(center: Vector2, radius: float, half: float, bottom_x: float,
		deg: float) -> PackedVector2Array:
	var outer_x: float = sqrt(maxf(radius * radius - half * half, 0.01))
	var local := PackedVector2Array()
	local.append(Vector2(outer_x, -half))
	local.append(Vector2(bottom_x, -half))
	local.append(Vector2(bottom_x, half))
	local.append(Vector2(outer_x, half))
	var a: float = atan2(half, outer_x)
	var steps: int = 22
	for i in range(1, steps):
		var ang: float = a + (TAU - 2.0 * a) * float(i) / float(steps)
		local.append(Vector2(cos(ang) * radius, sin(ang) * radius))
	var out := PackedVector2Array()
	for p in local:
		out.append(_p(center + _rot(p, deg)))
	return out


func _engineer_wrench() -> void:
	# 小图上扳手太细，轮廓比大图收窄，免得把金属色整个吃掉。
	var wline: float = lw_out if detail else lw_in
	# 圆头金属柄，左边一道亮带。
	_line([Art.ART_ENG_WRENCH_A, Art.ART_ENG_WRENCH_B], Art.ART_ENG_WRENCH_W,
		Art.ART_ENG_WRENCH, wline)
	var hi_a: Vector2 = Art.ART_ENG_WRENCH_A + Vector2(Art.ART_ENG_WRENCH_HI_DX, 0.0)
	var hi_b: Vector2 = Art.ART_ENG_WRENCH_B + Vector2(Art.ART_ENG_WRENCH_HI_DX, 0.0)
	_line([hi_a, hi_b], Art.ART_ENG_WRENCH_HI_W, Art.ART_ENG_WRENCH_HI)
	# 开口朝右上的钳口：先把整块铺成墨色，再把往里缩一圈的形状填金属色，
	# 两只颚就各自填满，中间的缺口露着底色，背后和柄连在一起。
	var r: float = Art.ART_ENG_JAW_R
	var half: float = Art.ART_ENG_JAW_GAP * 0.5
	var d: float = _d(Art.ART_ENG_JAW_LINE if detail else Art.ART_MAP_SEAM)
	var outer_x: float = sqrt(maxf(r * r - half * half, 0.01))
	var bottom: float = outer_x - Art.ART_ENG_JAW_DEPTH
	cv.draw_colored_polygon(_jaw_shape(Art.ART_ENG_JAW_C, r, half, bottom,
		Art.ART_ENG_JAW_OPEN_DEG), ink)
	cv.draw_colored_polygon(_jaw_shape(Art.ART_ENG_JAW_C, r - d, half + d, bottom + d,
		Art.ART_ENG_JAW_OPEN_DEG), _fade(Art.ART_ENG_WRENCH))


func _engineer_glove() -> void:
	_ellipse(Art.ART_ENG_GLOVE_C, Vector2(Art.ART_ENG_GLOVE_D, Art.ART_ENG_GLOVE_D) * 0.5,
		Art.ART_ENG_GLOVE, lw_out)
	if detail:
		cv.draw_arc(_p(Art.ART_ENG_GLOVE_C + Art.ART_ENG_THUMB_OFF),
			Art.ART_ENG_THUMB_R * s, deg_to_rad(Art.ART_ENG_THUMB_FROM),
			deg_to_rad(Art.ART_ENG_THUMB_TO), 12,
			Art.ART_ENG_GLOVE_DARK, Art.ART_ENG_THUMB_W * s, true)


# ---------- 获救的被困者：不戴帽，复用队员的小脸和肩形 ----------

func _trapped_freed() -> void:
	var parts: Array = [
		[Art.ART_TRAPF_BODY_C, Art.ART_TRAPF_BODY_SIZE, Art.ART_TRAPF_BODY_R, 0.0,
			Art.ART_TRAPF_BODY],
	]
	for sleeve in Art.ART_TRAPF_SLEEVE_C:
		parts.append([sleeve, Art.ART_TRAPF_SLEEVE_SIZE, Art.ART_TRAPF_SLEEVE_R, 0.0,
			Art.ART_TRAPF_SLEEVE])
	_group(parts, lw_out)
	_face_base(Vector2.ZERO)
	# 头发拱顶和两束刘海。
	_dome(Art.ART_TRAPF_HAIR_C, Art.ART_TRAPF_HAIR_SIZE * 0.5, Art.ART_TRAPF_HAIR, lw_out)
	_line([Art.ART_TRAPF_HAIR_C + Vector2(-Art.ART_TRAPF_HAIR_SIZE.x * 0.5, 0.0),
		Art.ART_TRAPF_HAIR_C + Vector2(Art.ART_TRAPF_HAIR_SIZE.x * 0.5, 0.0)],
		_d(Art.ART_MAP_SEAM), ink)
	_ellipse(Art.ART_TRAPF_HAIR_HI_C, Art.ART_TRAPF_HAIR_HI_SIZE * 0.5,
		Art.ART_TRAPF_HAIR_HI, 0.0, Art.ART_TRAPF_HAIR_HI_DEG)
	for bang in Art.ART_TRAPF_BANGS:
		_leaf(bang[0], bang[1], Art.ART_TRAPF_BANG_W, bang[2], Art.ART_TRAPF_HAIR, lw_in)
	_eyes(Vector2.ZERO)
	_blush(Vector2.ZERO)
	_mouth(Vector2.ZERO)
	# 胸前的米色围巾。
	_rrect(Art.ART_TRAPF_SCARF_C, Art.ART_TRAPF_SCARF_SIZE, Art.ART_TRAPF_SCARF_R, 0.0,
		Art.ART_TRAPF_SCARF)
	_rrect(Art.ART_TRAPF_SCARF_TAIL_C, Art.ART_TRAPF_SCARF_TAIL_SIZE,
		Art.ART_TRAPF_SCARF_R, 0.0, Art.ART_TRAPF_SCARF)


# ---------- 倒地：整个人缩到站姿约 72%，向左躺倒，头在左边 ----------

static func draw_down(canvas: CanvasItem, kind: String, center: Vector2) -> void:
	var art := new(canvas, center, Art.ART_MAP_SCALE * Art.DOWN_SCALE, false, {})
	art.rot_deg = Art.DOWN_ROT
	art.stretch = Art.DOWN_STRETCH
	art.fade = Art.DOWN_FADE
	# 头心对准格心左边 6 像素处。
	var head_local: Vector2 = (Art.ART_FACE_C - Art.ART_CENTER) * art.s * art.stretch
	art.c = center + Art.DOWN_HEAD_OFFSET - art._rot(head_local, art.rot_deg)
	art.eye_style = "cross"
	art.mouth_style = "none"
	art.lamp_on = false
	art._shadow(Art.DOWN_SHADOW_OFF, Art.DOWN_SHADOW_SIZE, Art.FOE_SHADOW,
		Art.DOWN_SHADOW_ALPHA)
	match kind:
		"medic":
			art._medic()
		"engineer":
			art._engineer()
		"trapped":
			art._trapped_freed()
		_:
			art._lead()
