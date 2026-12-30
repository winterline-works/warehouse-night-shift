extends RefCounted

# 画面里人物头像和场上人物的颜色、尺寸。和 look.gd 是同一套画面常数，太长按画什么分开。

# ---------- 队员头像方格稿（72×72，中心 (36,36)） ----------

# 线宽：卡片按稿子原大，地图按最终像素另给。
const ART_INK := Color("211130")
const ART_OUTLINE := 2.4
const ART_SEAM := 1.6
const ART_MAP_SCALE := 1.0 / 1.9
const ART_MAP_OUTLINE := 1.8
const ART_MAP_SEAM := 1.1
const ART_CENTER := Vector2(36.0, 36.0)
const ART_MAP_SHADOW_OFFSET := Vector2(0.0, 15.0)
const ART_MAP_SHADOW_SIZE := Vector2(26.0, 6.0)
const ART_MAP_SHADOW := Color("100e29")
const ART_MAP_SHADOW_ALPHA := 0.42

# 共用肤色、五官和身子。
const ART_SKIN := Color("fdc6a2")
const ART_EAR := Color("f6aa82")
const ART_CHEEK_SHADE := Color("ef9d7f")
const ART_FOREHEAD_SHADE := Color("8a5a3c")
const ART_FOREHEAD_ALPHA := 0.18
const ART_EYE := Color("20112d")
const ART_EYE_HI := Color("fffcff")
const ART_BLUSH := Color("ff897f")
const ART_BLUSH_ALPHA := 0.88

const ART_FACE_C := Vector2(39.0, 37.5)
const ART_FACE_SIZE := Vector2(46.0, 35.0)
const ART_FACE_R := 15.0
const ART_EAR_C := Vector2(16.0, 42.0)
const ART_EAR_SIZE := Vector2(11.0, 12.0)
const ART_ENG_SHIFT := Vector2(-6.0, 0.0)
# 脸颊阴影是贴着脸左内缘的一弯细月牙：最宽 3，上端和耳顶齐，下端到脸左下圆角起弯处就收掉。
const ART_CHEEK_SHADE_W := 3.0
const ART_CHEEK_SHADE_TOP := ART_EAR_C.y - ART_EAR_SIZE.y * 0.5
const ART_CHEEK_SHADE_BOTTOM := ART_FACE_C.y + ART_FACE_SIZE.y * 0.5 - ART_FACE_R
const ART_FOREHEAD_SHADE_C := Vector2(39.0, 22.6)
const ART_FOREHEAD_SHADE_SIZE := Vector2(34.0, 2.2)

const ART_EYE_L := Vector2(34.0, 41.0)
const ART_EYE_R := Vector2(51.0, 40.5)
const ART_EYE_SIZE := Vector2(6.2, 8.4)
const ART_EYE_HI_OFF := Vector2(0.9, -1.5)
const ART_EYE_HI_R := 1.05

const ART_BLUSH_L := Vector2(26.5, 46.5)
const ART_BLUSH_L_SIZE := Vector2(7.0, 5.5)
const ART_BLUSH_R := Vector2(56.0, 46.0)
const ART_BLUSH_R_SIZE := Vector2(6.0, 5.0)
const ART_MOUTH_C := Vector2(42.5, 47.5)
const ART_MOUTH_W := 6.0
const ART_MOUTH_DROP := 2.0
const ART_MOUTH_LINE := 1.6

const ART_BODY_C := Vector2(36.0, 59.0)
const ART_BODY_SIZE := Vector2(36.0, 20.0)
const ART_BODY_R := 8.0
const ART_SHOULDER_L := Vector2(20.0, 60.0)
const ART_SHOULDER_R := Vector2(52.0, 60.0)
const ART_SHOULDER_SIZE := Vector2(14.0, 14.0)
const ART_SHOULDER_RADIUS := 5.0
const ART_SHOULDER_DEG := 24.0
const ART_COLLAR_C := Vector2(37.0, 54.0)
const ART_COLLAR_SIZE := Vector2(22.0, 9.0)

# 队长：青带、侧灯、耳机。
const ART_LEAD_BODY := Color("364472")
const ART_LEAD_SHOULDER := Color("5068a6")
const ART_LEAD_PATCH := Color("70e9ff")
const ART_LEAD_PATCH_C := Vector2(18.5, 58.0)
const ART_LEAD_PATCH_SIZE := Vector2(10.0, 6.0)
const ART_LEAD_PAD := Color("405589")
const ART_LEAD_PAD_TOP := Color("7294d0")
const ART_LEAD_PADS := [Vector2(31.0, 64.0), Vector2(44.0, 64.0)]
const ART_LEAD_PAD_SIZE := Vector2(11.0, 8.0)
const ART_LEAD_PAD_TOP_H := 2.0
const ART_LEAD_COLLAR := Color("536cb0")
const ART_LEAD_COLLAR_INNER := Color("282548")
const ART_LEAD_INNER_SIZE := Vector2(10.0, 3.6)
const ART_LEAD_EARCUP := Color("484065")
const ART_LEAD_EARCUP_LT := Color("61577a")
const ART_LEAD_EARCUP_C := Vector2(14.0, 40.0)
const ART_LEAD_EARCUP_SIZE := Vector2(14.0, 19.0)
const ART_LEAD_EARCUP_R := 6.0
const ART_LEAD_EARCUP_STRIP_W := 4.0
const ART_LEAD_EARCUP_R_C := Vector2(60.0, 39.0)
const ART_LEAD_EARCUP_R_SIZE := Vector2(8.0, 15.0)
const ART_LEAD_HAIR := Color("4d303a")
const ART_LEAD_BANGS := [Vector3(25.0, 31.0, 7.0), Vector3(43.0, 30.0, 9.0)]
const ART_LEAD_BANG_TOP := 25.5
const ART_LEAD_BROW_L := [Vector2(30.5, 33.0), Vector2(37.5, 35.0)]
const ART_LEAD_BROW_R := [Vector2(54.5, 33.0), Vector2(47.5, 35.0)]
const ART_LEAD_BROW_W := 2.1
const ART_LEAD_HELMET := Color("7896ec")
const ART_LEAD_HELMET_DARK := Color("597cc2")
const ART_LEAD_HELMET_HI := Color("a1bcff")
const ART_LEAD_HELMET_C := Vector2(35.0, 31.0)
const ART_LEAD_HELMET_R := Vector2(28.0, 27.0)
const ART_LEAD_DARK_C := Vector2(22.0, 22.0)
const ART_LEAD_DARK_SIZE := Vector2(23.0, 17.0)
const ART_LEAD_HI_C := Vector2(24.0, 13.0)
const ART_LEAD_HI_SIZE := Vector2(18.0, 4.0)
const ART_LEAD_HI_DEG := -25.0
const ART_LEAD_BAND := [Vector2(12.0, 22.5), Vector2(22.0, 18.0), Vector2(35.0, 17.0),
	Vector2(47.0, 17.5), Vector2(57.5, 19.5)]
const ART_LEAD_BAND_W := 5.0
const ART_LEAD_BAND_DARK := Color("4666a3")
const ART_LEAD_BAND_DARK_W := 3.0
const ART_LEAD_BAND_DARK_DY := 3.0
const ART_LEAD_STRIPE := Color("6eedfc")
const ART_LEAD_BRIM := [Vector2(8.0, 30.0), Vector2(20.0, 27.0), Vector2(35.0, 25.5),
	Vector2(50.0, 27.0), Vector2(64.0, 30.0)]
const ART_LEAD_BRIM_W := 6.0
const ART_LEAD_BRIM_DARK_W := 2.0
const ART_LEAD_WING_C := Vector2(10.0, 32.0)
const ART_LEAD_WING_SIZE := Vector2(12.0, 14.0)
const ART_LEAD_WING_DEG := 16.0
const ART_LEAD_LAMP_BODY := Color("3d3358")
const ART_LEAD_LAMP_RING := Color("484566")
const ART_LEAD_LAMP_C := Vector2(60.0, 17.0)
const ART_LEAD_LAMP_SIZE := Vector2(18.0, 15.0)
const ART_LEAD_LAMP_RING_W := 4.0
const ART_LEAD_LAMP_LENS_C := Vector2(63.0, 17.0)
const ART_LEAD_LAMP_LENS_SIZE := Vector2(13.0, 14.0)
const ART_LEAD_LAMP_FACE_SIZE := Vector2(9.0, 10.0)
const ART_LEAD_LAMP_ON := Color("fff58d")
const ART_LEAD_LAMP_OFF := Color("8d8ba3")
const ART_LEAD_LAMP_GLOW := Color("fff58d")
const ART_LEAD_LAMP_GLOW_ALPHA := 0.22
const ART_LEAD_LAMP_GLOW_R := 10.0
const ART_LEAD_LAMP_GLOW_C := Vector2(59.0, 15.0)
const ART_LEAD_LAMP_HI := Color("fffbe0")
const ART_LEAD_LAMP_HI_C := Vector2(61.4, 14.2)
const ART_LEAD_LAMP_HI_SIZE := Vector2(3.0, 3.0)

# 医护：白盔、偏分棕发、绿围领。
const ART_MEDIC_BODY_NEAR := Color("91e4ac")
const ART_MEDIC_BODY_FAR := Color("63ae8e")
const ART_MEDIC_COLLAR := Color("448d7e")
const ART_MEDIC_COLLAR_LOW := Color("2a5b60")
const ART_MEDIC_STRAP := Color("254745")
const ART_MEDIC_STRAP_X := [29.0, 51.0]
const ART_MEDIC_STRAP_SIZE := Vector2(4.0, 12.0)
const ART_MEDIC_STRAP_CY := 63.0
const ART_MEDIC_BUCKLE := Color("c9f5dc")
const ART_MEDIC_BUCKLE_H := 3.0
const ART_MEDIC_TAIL_BASE := Color("402239")
const ART_MEDIC_TAIL_C := Vector2(12.0, 53.0)
const ART_MEDIC_TAIL_SIZE := Vector2(15.0, 21.0)
const ART_MEDIC_TAIL_LEAF := Color("713f42")
const ART_MEDIC_TAIL_LEAF_C := Vector2(11.5, 52.0)
const ART_MEDIC_TAIL_LEAF_SIZE := Vector2(8.0, 15.0)
const ART_MEDIC_TIE := Color("2f6b57")
const ART_MEDIC_TIE_C := Vector2(15.0, 47.5)
const ART_MEDIC_TIE_SIZE := Vector2(5.0, 4.0)
const ART_MEDIC_HAIR_BACK := Color("402239")
const ART_MEDIC_HAIR_BACK_C := Vector2(36.0, 34.0)
const ART_MEDIC_HAIR_BACK_SIZE := Vector2(53.0, 40.0)
const ART_MEDIC_HAIR := Color("673a3f")
const ART_MEDIC_SIDE_L_BASE := Vector2(22.0, 33.0)
const ART_MEDIC_SIDE_L_TIP := Vector2(22.0, 52.5)
const ART_MEDIC_SIDE_L_W := 6.0
const ART_MEDIC_SIDE_R_BASE := Vector2(59.5, 32.0)
const ART_MEDIC_SIDE_R_TIP := Vector2(61.0, 43.0)
const ART_MEDIC_SIDE_R_W := 4.5
const ART_MEDIC_BANG_BASE := Vector2(40.0, 25.0)
const ART_MEDIC_BANG_TIP := Vector2(19.0, 32.0)
const ART_MEDIC_BANG_W := 10.0
const ART_MEDIC_BANG_BEND := 2.0
const ART_MEDIC_BANG2_BASE := Vector2(39.5, 24.0)
const ART_MEDIC_BANG2_TIP := Vector2(40.0, 35.0)
const ART_MEDIC_BANG2_W := 5.0
const ART_MEDIC_HELMET := Color("fff9f2")
const ART_MEDIC_HELMET_SHADE := Color("dfdfee")
const ART_MEDIC_HELMET_C := Vector2(36.0, 30.0)
const ART_MEDIC_HELMET_R := Vector2(28.5, 26.5)
const ART_MEDIC_HELMET_SHADE_C := Vector2(48.0, 23.0)
const ART_MEDIC_HELMET_SHADE_SIZE := Vector2(22.0, 16.0)
const ART_MEDIC_BRIM := [Vector2(6.0, 30.0), Vector2(20.0, 26.5), Vector2(36.0, 25.0),
	Vector2(52.0, 26.5), Vector2(65.0, 30.0)]
const ART_MEDIC_BRIM_W := 6.0
const ART_MEDIC_WING_C := Vector2(14.0, 28.0)
const ART_MEDIC_WING_SIZE := Vector2(19.0, 13.0)
const ART_MEDIC_WING_DEG := -19.0
const ART_MEDIC_BAND_C := Vector2(14.0, 28.0)
const ART_MEDIC_BAND_SIZE := Vector2(16.0, 7.0)
const ART_MEDIC_BAND_IN_SIZE := Vector2(12.0, 3.0)
const ART_MEDIC_BAND_R := 3.0
const ART_MEDIC_SIDE_BAND_C := Vector2(56.0, 24.0)
const ART_MEDIC_SIDE_BAND_SIZE := Vector2(10.0, 6.0)
const ART_MEDIC_SIDE_BAND_IN_SIZE := Vector2(6.0, 2.0)
const ART_MEDIC_SIDE_BAND_DEG := 24.0
const ART_MEDIC_MINT := Color("90e3ab")
const ART_MEDIC_CROSS := Color("f92731")
const ART_MEDIC_CROSS_C := Vector2(42.0, 16.0)
const ART_MEDIC_CROSS_H := Vector2(15.0, 5.0)
const ART_MEDIC_CROSS_V := Vector2(5.0, 15.0)
const ART_MEDIC_CROSS_R := 1.0
const ART_MEDIC_MOUTH_C := Vector2(42.5, 48.0)
const ART_MEDIC_MOUTH_SIZE := Vector2(7.0, 5.5)
const ART_MEDIC_MOUTH_OUT := Color("2a1636")
const ART_MEDIC_MOUTH_IN := Color("802837")
const ART_MEDIC_TONGUE := Color("ff6868")
const ART_MEDIC_TONGUE_SIZE := Vector2(4.0, 2.5)
const ART_MEDIC_LASH := [Vector2(53.4, 37.2), Vector2(55.9, 35.6)]
const ART_MEDIC_LASH_W := 1.4

# 工兵：带棱黄帽、橙背心、扳手。
const ART_ENG_BODY := Color("fc8226")
const ART_ENG_SLEEVE := Color("535882")
const ART_ENG_VNECK := Color("292341")
const ART_ENG_VNECK_PTS := [Vector2(28.0, 50.0), Vector2(44.0, 50.0), Vector2(36.0, 60.0)]
const ART_ENG_STRAP := Color("292341")
const ART_ENG_STRAP_X := [23.5, 48.5]
const ART_ENG_STRAP_W := 5.0
const ART_ENG_STRAP_Y := Vector2(52.0, 69.0)
const ART_ENG_REFLECT := Color("ffde23")
const ART_ENG_REFLECT_Y := [61.0, 66.0]
const ART_ENG_REFLECT_H := 3.0
const ART_ENG_REFLECT_GAP := 1.5
const ART_ENG_HAT := Color("fece05")
const ART_ENG_HAT_HI := Color("ffeb65")
const ART_ENG_HAT_SHADE := Color("e99807")
const ART_ENG_RIDGE_DARK := Color("d78308")
const ART_ENG_RIDGE_LIGHT := Color("ffe343")
const ART_ENG_HAT_C := Vector2(32.0, 25.0)
const ART_ENG_HAT_R := Vector2(25.5, 21.0)
const ART_ENG_HAT_BOTTOM := 28.0
const ART_ENG_HAT_HI_C := Vector2(23.0, 11.5)
const ART_ENG_HAT_HI_SIZE := Vector2(17.0, 4.0)
const ART_ENG_HAT_HI_DEG := -28.0
const ART_ENG_HAT_SHADE_C := Vector2(50.5, 17.0)
const ART_ENG_HAT_SHADE_SIZE := Vector2(9.0, 22.0)
const ART_ENG_RIDGES := [[Vector2(32.0, 6.0), Vector2(31.0, 16.0), Vector2(30.0, 27.0)],
	[Vector2(40.0, 7.0), Vector2(44.0, 16.0), Vector2(46.0, 26.0)]]
const ART_ENG_RIDGE_W := [4.0, 3.0]
const ART_ENG_BRIM := [Vector2(5.6, 31.0), Vector2(18.0, 27.5), Vector2(32.0, 25.0),
	Vector2(48.0, 26.0), Vector2(61.0, 28.0)]
const ART_ENG_BRIM_W := 6.0
const ART_ENG_BRIM_HI_W := 2.0
const ART_ENG_BRIM_HI_DY := -2.0
const ART_ENG_HAIR := Color("513140")
const ART_ENG_BANG_C := Vector2(32.0, 30.0)
const ART_ENG_BANG_W := 10.0
const ART_ENG_BANG_H := 9.0
const ART_ENG_WRENCH := Color("bdbed9")
const ART_ENG_WRENCH_HI := Color("e6e7f2")
const ART_ENG_WRENCH_A := Vector2(51.0, 66.0)
const ART_ENG_WRENCH_B := Vector2(61.0, 47.0)
const ART_ENG_WRENCH_W := 7.0
const ART_ENG_WRENCH_HI_W := 1.5
const ART_ENG_WRENCH_HI_DX := -1.8
const ART_ENG_JAW_C := Vector2(62.0, 42.0)
const ART_ENG_JAW_R := 8.5
const ART_ENG_JAW_OPEN_DEG := -63.0
const ART_ENG_JAW_GAP := 4.0
const ART_ENG_JAW_DEPTH := 6.0
# 钳口的墨边按像素给：卡片 1.5，地图跟着小图线宽。两只颚里头的金属色要剩下小半块。
const ART_ENG_JAW_LINE := 1.5
const ART_ENG_GLOVE := Color("5c4f6b")
const ART_ENG_GLOVE_DARK := Color("40364d")
const ART_ENG_GLOVE_C := Vector2(54.0, 60.0)
const ART_ENG_GLOVE_D := 12.0

# 卡片头像框和文字栏。
const AVATAR_BG := Color("191832")
const AVATAR_BORDER := Color("373558")
const AVATAR_BORDER_W := 2.0
const AVATAR_EDGE := Color("4a4872")
const AVATAR_EDGE_W := 1.0
const AVATAR_OFFSET := Vector2(12.0, 10.0)
const AVATAR_INNER_PAD := 2.0
const CARD_TEXT_LEFT := 110.0
const CARD_TEXT_RIGHT := 214.0
const CARD_NAME_BASELINE := 31.0
const CARD_DOT_D := 7.0
const CARD_DOT_GAP := 9.0
const CARD_HEART_X := 116.0
const CARD_HEART_Y := 47.0
const CARD_HEART_SIZE := Vector2(11.0, 10.0)
const CARD_HEART := Color("ff7e8e")
const CARD_BAR_X := 127.0
const CARD_BAR_Y := 43.5
const CARD_BAR_H := 7.0
const CARD_QUEUE_ROW := 70.0
const CARD_QUEUE_ARROW := Vector2(13.0, 8.0)
const CARD_QUEUE_COUNT_X := 127.0
const CARD_QUEUE_SLOT_X := 164.0
const CARD_QUEUE_SLOT_SIZE := Vector2(8.0, 10.0)
const CARD_QUEUE_SLOT_GAP := 2.5
const CARD_BADGE_BASELINE := 19.0
const CARD_DOWN_MEDIC_BASELINE := 36.0
const CARD_DOWN_MEDIC_FONT := 12
const CARD_DOWN_ALPHA := 0.68
const ART_MEDIC_LIP_INSET := 0.9
const ART_ENG_THUMB_R := 3.2
const ART_ENG_THUMB_W := 1.6
const ART_FOREHEAD_SHADE_R := 1.0
const ART_LEAD_PATCH_R := 2.0
const ART_LEAD_PAD_R := 2.0
const ART_LEAD_PAD_TOP_INSET := 2.0
const ART_LEAD_PAD_TOP_H_ADJ := 0.4
const ART_LEAD_PAD_TOP_R := 1.0
const ART_LEAD_EARCUP_R_SMALL := 4.0
const ART_LEAD_EARCUP_STRIP_MARGIN := 5.0
const ART_LEAD_EARCUP_STRIP_R := 1.8
const ART_LEAD_BANG_TIP_DY := 4.0
const ART_LEAD_BANG_BEND := 1.0
const ART_LEAD_WING_R := 4.0
const ART_LEAD_LAMP_R := 7.0
const ART_LEAD_LAMP_RING_OFF := 0.6
const ART_LEAD_LAMP_RING_MARGIN := 5.0
const ART_LEAD_LAMP_RING_R := 1.8
const ART_MEDIC_TAIL_BASE_PT := Vector2(14.5, 44.0)
const ART_MEDIC_TAIL_TIP_PT := Vector2(5.5, 61.0)
const ART_MEDIC_TAIL_BEND := -2.0
const ART_MEDIC_TAIL_LEAF_BASE_PT := Vector2(11.0, 48.0)
const ART_MEDIC_TAIL_LEAF_TIP_PT := Vector2(8.0, 59.0)
const ART_MEDIC_TIE_R := 2.0
const ART_MEDIC_STRAP_R := 1.5
const ART_MEDIC_BUCKLE_W := 6.0
const ART_MEDIC_BUCKLE_R := 1.2
const ART_MEDIC_COLLAR_SIZE := Vector2(25.0, 10.0)
const ART_MEDIC_COLLAR_R := 5.0
const ART_MEDIC_COLLAR_LOW_OFF := Vector2(0.0, 3.8)
const ART_MEDIC_COLLAR_LOW_SIZE := Vector2(23.0, 3.0)
const ART_MEDIC_COLLAR_LOW_R := 1.5
const ART_MEDIC_SIDE_L_BEND := 0.6
const ART_MEDIC_SIDE_R_BEND := -0.5
const ART_MEDIC_BANG2_BEND := 0.5
const ART_MEDIC_TONGUE_DROP := 0.3
const ART_MEDIC_WING_R := 5.0
const ART_MEDIC_BAND_IN_R := 1.5
const ART_MEDIC_SIDE_BAND_R := 2.0
const ART_MEDIC_SIDE_BAND_IN_R := 1.0
const ART_ENG_STRAP_R := 1.5
const ART_ENG_REFLECT_X := Vector2(21.0, 51.0)
const ART_ENG_REFLECT_R := 1.4
const ART_ENG_BANG_BASE_OFF := Vector2(-1.0, -4.5)
const ART_ENG_BANG_TIP_OFF := Vector2(2.0, 4.5)
const ART_ENG_BANG_BEND := 1.5
const ART_ENG_RIDGE_HI_X := -0.28
const ART_ENG_RIDGE_HI_W := 0.45
const ART_ENG_THUMB_OFF := Vector2(0.4, 0.4)
const ART_ENG_THUMB_FROM := 20.0
const ART_ENG_THUMB_TO := 165.0

# ---------- 敌人、灰影和被困者（地图上的最终像素，原点在格心） ----------

const FOE_INK := Color("211130")
const FOE_OUTLINE := 2.0
const FOE_SEAM := 1.4
const FOE_SHADOW := Color("100e29")
const FOE_SHADOW_ALPHA := 0.42
const FOE_SHADOW_OFF := Vector2(0, 13)
const FOE_SHADOW_SIZE := Vector2(24, 5)

const FOE_SHOULDER := Color("6b3442")
const FOE_SHOULDER_C := Vector2(0, 8)
const FOE_SHOULDER_SIZE := Vector2(21, 11)
const FOE_SHOULDER_R := 5.5

const FOE_HELMET := Color("d76073")
const FOE_HELMET_C := Vector2(0, -2)
const FOE_HELMET_SIZE := Vector2(28, 26)
const FOE_HELMET_R := 13.0
const FOE_HI := Color("ff9aa2")
const FOE_HI_C := Vector2(-4.5, -9.6)
const FOE_HI_SIZE := Vector2(13, 3)
const FOE_HI_DEG := -22.0
const FOE_DARK := Color("9e435e")
const FOE_DARK_W := 4.0
const FOE_DARK_RADII := Vector2(11.9, 11.2)
const FOE_DARK_FROM := -1.15
const FOE_DARK_TO := -0.45

const FOE_VISOR := Color("292038")
const FOE_VISOR_C := Vector2(0, 1)
const FOE_VISOR_SIZE := Vector2(25, 16)
const FOE_VISOR_R := 7.0
const FOE_BROW := Color("ffe6ea")
const FOE_BROW_W := 2.0
const FOE_BROW_L := [Vector2(-9.6, -4.4), Vector2(-3.6, -2.9)]
const FOE_BROW_R := [Vector2(9.6, -4.4), Vector2(3.6, -2.9)]
const FOE_EYE := Color("ff9499")
const FOE_EYE_X := 5.0
const FOE_EYE_Y := 1.0
const FOE_EYE_SIZE := Vector2(2.8, 4.5)
const FOE_CHEST := Color("f47a86")
const FOE_CHEST_C := Vector2(0, 10)
const FOE_CHEST_SIZE := Vector2(13, 3)
const FOE_CHEST_R := 1.5

const FOE_GUN := Color("494363")
const FOE_GUN_DARK := Color("3a3550")
const FOE_GUN_W := 4.0
const FOE_GUN_GUARD_OFF := 1.5
const FOE_GUN_GUARD_SIZE := Vector2(6, 5)
const FOE_GUN_GUARD_R := 2.0
const FOE_GUN_BARREL_START := 2.0
const FOE_MUZZLE_SIZE := Vector2(3, 5)
const FOE_MUZZLE_R := 1.2
const FOE_GUN_SHORT := 0.45
const FOE_GUN_PATHS := {
	"east": [Vector2(10, 5), Vector2(20, 5)],
	"west": [Vector2(-10, 5), Vector2(-20, 5)],
	"north": [Vector2(10, -4), Vector2(16, -13)],
	"south": [Vector2(10, 5), Vector2(16, 14)],
}

# 灰影：深、中、浅三层灰，整人半透。
const GHOST_MAIN := Color("4e586e")
const GHOST_EDGE := Color("27263f")
const GHOST_VISOR := Color("303348")
const GHOST_DETAIL := Color("8991a6")

# 被困者（抱膝）
const TRAP_SHADOW := Color("100e29")
const TRAP_SHADOW_ALPHA := 0.42
const TRAP_SHADOW_OFF := Vector2(0, 16)
const TRAP_SHADOW_SIZE := Vector2(25, 5)
const TRAP_COAT := Color("d98f5c")
const TRAP_COAT_C := Vector2(0, 6)
const TRAP_COAT_SIZE := Vector2(26, 17)
const TRAP_COAT_R := 8.0
const TRAP_KNEE := Color("865050")
const TRAP_KNEE_C := [Vector2(-4, 10), Vector2(4, 10)]
const TRAP_KNEE_D := 9.0
const TRAP_SLEEVE_W := 5.0
const TRAP_SLEEVE_L := 10.0
const TRAP_SHOULDER_C := [Vector2(-9.5, 2.0), Vector2(9.5, 2.0)]
const TRAP_SHOE := Color("4c3043")
const TRAP_SHOE_C := [Vector2(-6.5, 12.5), Vector2(6.5, 12.5)]
const TRAP_SHOE_SIZE := Vector2(7, 3)
const TRAP_SHOE_R := 1.2
const TRAP_SKIN := Color("fdc6a2")
const TRAP_FACE_C := Vector2(0, -5)
const TRAP_FACE_SIZE := Vector2(25, 20)
const TRAP_FACE_DEG := 9.0
const TRAP_HAIR := Color("734236")
const TRAP_HAIR_C := Vector2(0, -9.0)
const TRAP_HAIR_SIZE := Vector2(26, 13)
const TRAP_HAIR_ARCH_R := Vector2(10.0, 9.0)
const TRAP_HAIR_ARCH_C := Vector2(0, -2.0)
const TRAP_HAIR_HI := Color("9a5f47")
const TRAP_HAIR_HI_C := Vector2(-6.0, -12.0)
const TRAP_HAIR_HI_SIZE := Vector2(8, 3)
const TRAP_HAIR_HI_DEG := -20.0
const TRAP_BANGS := [[Vector2(-2.8, -10.6), Vector2(-1.6, -7.8), 0.5],
	[Vector2(1.6, -10.6), Vector2(2.8, -7.8), -0.5]]
const TRAP_BANG_W := 4.2
const TRAP_EYE_C := [Vector2(-4, -4), Vector2(5, -3)]
const TRAP_EYE_R := Vector2(2.0, 1.4)
const TRAP_MOUTH_C := Vector2(0, 1)
const TRAP_MOUTH_R := Vector2(1.5, 1.2)
const TRAP_EXPR_LW := 1.3
const TRAP_HAND_C := [Vector2(-3.4, 10.8), Vector2(3.4, 10.8)]
const TRAP_HAND_SIZE := Vector2(4, 4)
const TRAP_HAND_R := 1.2

# ---------- 获救的被困者（走队员那套方格稿，单位是稿子单位） ----------

const ART_TRAPF_BODY := Color("d98f5c")
const ART_TRAPF_BODY_C := Vector2(36, 54)
const ART_TRAPF_BODY_SIZE := Vector2(38, 19)
const ART_TRAPF_BODY_R := 8.0
const ART_TRAPF_SLEEVE := Color("c07a4c")
const ART_TRAPF_SLEEVE_C := [Vector2(17.1, 53.5), Vector2(54.9, 53.5)]
const ART_TRAPF_SLEEVE_SIZE := Vector2(11.4, 15.2)
const ART_TRAPF_SLEEVE_R := 4.0
const ART_TRAPF_SCARF := Color("f0dcb4")
const ART_TRAPF_SCARF_C := Vector2(36, 47.0)
const ART_TRAPF_SCARF_SIZE := Vector2(27, 5.7)
const ART_TRAPF_SCARF_R := 2.6
const ART_TRAPF_SCARF_TAIL_C := Vector2(24.5, 52.5)
const ART_TRAPF_SCARF_TAIL_SIZE := Vector2(5.0, 9.0)
const ART_TRAPF_HAIR := Color("734236")
const ART_TRAPF_HAIR_C := Vector2(36, 19.8)
const ART_TRAPF_HAIR_SIZE := Vector2(51, 28.5)
const ART_TRAPF_HAIR_HI := Color("9a5f47")
const ART_TRAPF_HAIR_HI_C := Vector2(23.0, 11.0)
const ART_TRAPF_HAIR_HI_SIZE := Vector2(14, 5)
const ART_TRAPF_HAIR_HI_DEG := -24.0
const ART_TRAPF_BANGS := [[Vector2(30.0, 22.0), Vector2(27.5, 35.0), 1.0],
	[Vector2(44.0, 21.0), Vector2(47.5, 34.0), -1.0]]
const ART_TRAPF_BANG_W := 11.0

# ---------- 倒下的：横放，头在左边 ----------

const DOWN_SCALE := 0.72
const DOWN_ROT := -90.0
const DOWN_STRETCH := Vector2(1.0, 1.4)
const DOWN_HEAD_OFFSET := Vector2(-6, 0)
const DOWN_SHADOW_OFF := Vector2(-1, 8)
const DOWN_SHADOW_SIZE := Vector2(34, 8)
const DOWN_SHADOW_ALPHA := 0.38
const DOWN_FADE := 0.5
const DOWN_EYE_CROSS_SIZE := 3.0
const DOWN_EYE_CROSS_LW := 1.2
# 卡片里躺不下人，只把眼睛闭起来：弧宽高按稿子单位给。
const ART_CLOSED_EYE_W := 9.0
const ART_CLOSED_EYE_H := 2.4
const ART_CLOSED_EYE_LW := 1.8
const ART_FLAT_MOUTH_W := 5.0
const ART_FLAT_MOUTH_LW := 1.5

# 界面边上留给牌子的空处，和找空位时一圈圈往外试的步子。
const TAG_EDGE := 4.0
const TAG_SEARCH_STEP := 4.0
const TAG_SEARCH_STEPS := 24
const TAG_SEARCH_ANGLES := 16

# 登记占位时每张脸占多大：站着的队员、倒下的、敌人、抱膝的被困者。
const FACE_BLOCK_OFFSET := Vector2(-13.5, -17)
const FACE_BLOCK_SIZE := Vector2(27, 24)
const FACE_BLOCK_DOWN_OFFSET := Vector2(-18, -12)
const FACE_BLOCK_DOWN_SIZE := Vector2(25, 24)
const FACE_BLOCK_FOE_OFFSET := Vector2(-14.5, -15)
const FACE_BLOCK_FOE_SIZE := Vector2(29, 26)
const FACE_BLOCK_TRAP_OFFSET := Vector2(-13, -17)
const FACE_BLOCK_TRAP_SIZE := Vector2(26, 24)
# 枪口离别人多近就算贴脸，要缩短枪身（单位是格）。
const FOE_GUN_CLEAR := 0.85
