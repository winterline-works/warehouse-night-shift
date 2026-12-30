extends RefCounted

# 画面用的颜色、字号和尺寸都写在这里，别处只引用这些名字，不再另写数字。

# ---------- 颜色 ----------

const BG := Color("201e3c")
const BG_EDGE := Color("101028")
const BG_CENTER := Color("201e3c")
const MARGIN_LINE := Color("2a2849")
const MARGIN_LINE_ALPHA := 0.55
const MARGIN_LINE_STEP := 24.0
const MARGIN_CARD_GAP_BANDS := [Vector2(242.0, 256.0), Vector2(348.0, 362.0),
	Vector2(454.0, 470.0)]
const CRATE_FILL := Color("201f3b")
const CRATE_LINE := Color("343154")
const CRATE_LINE_WIDTH := 1.5
const CRATE_DARK_INSET := 3.0
const CRATE_DARK := Color("181731")
const FLOOR := Color("43416a")
const FLOOR_NEAR := Color("29274a")
const FLOOR_SHADOW := Color("11112a")
const FLOOR_SHADOW_ALPHA := 0.34
const FLOOR_SHADOW_DEPTH := 10.0
const FLOOR_NEAR_CELLS := 3
const GRID_LINE := Color("211f40")
const GRID_ALPHA := 0.32
const CORRIDOR_DASH := Color("8d88ae")
const CORRIDOR_DASH_ALPHA := 0.28
const CORRIDOR_DASH_LEN := 10.0
const CORRIDOR_DASH_W := 1.5
const CORRIDOR_DASH_PERIOD := 24.0
const CORRIDOR_MIN_CELLS := 5
const WALL_EDGE := Color("464265")
const WALL_LIGHT := Color("7875a3")
const WALL_DARK := Color("16152f")
const PLATE := Color("171733")
const PLATE_LINE := Color("555477")
const CARD := Color("2d2b50")
const CARD_LINE := Color("3c385b")
const CARD_SELECTED := Color("414274")
const TEXT := Color("f4f3ff")
const TEXT_DARK := Color("181936")
const LEAD := Color("88e6ff")
const MEDIC := Color("82f5bf")
const ENGINEER := Color("fed572")
const HP_BAR := Color("83f5bf")
const HP_EMPTY := Color("67608a")
const BTN_TOP := Color("525274")
const BTN_BOTTOM := Color("2e2d4d")
const BTN_LINE := Color("555577")
const LIT := Color("8ae6ff")
const FLASHLIGHT_ON := Color("604355")
const FLASHLIGHT_LINE := Color("f7cf7a")
const EXTRACT_FILL := Color("215056")
const EXTRACT_LINE := Color("82f5bf")
const LOCK_YELLOW := Color("fcd274")
const DOOR := Color("8986b5")

# 派生色：总闸拉下后牌子和闪电变灰，拉闸后仓库盖一层暗色。
const BREAKER_OFF := HP_EMPTY
const VEIL := Color(0, 0, 0, 0.24)

# ---------- 画布和格子 ----------

const CANVAS := Vector2(1280, 720)
const CELL := 34.0
const MAP_ORIGIN := Vector2(250, 6)

# 圈房间的管子：8 像素粗，合并同向共线边后画整段，拐角内外同心圆角。
const PIPE := 8.0
const PIPE_EDGE := 2.0
const PIPE_BEND := 13.0
const PIPE_BEND_CENTER := 9.0
const PIPE_BEND_INNER := 5.0
const PIPE_BEND_OUTER := 13.0
const PIPE_BEND_STEPS := 8
const PIPE_BEND_REACH := 13.0
const PIPE_CLAMP_SIZE := Vector2(6, 10)
const PIPE_CLAMP_EVERY := 4
const PIPE_CLAMP_COLOR := Color("2b2949")
const PIPE_LAMP_SIZE := Vector2(18, 3)
const PIPE_LAMP_SEAT := Vector2(24, 7)
const PIPE_LAMP_COLOR := Color("b9c4ff")
const PIPE_LAMP_SEAT_COLOR := Color("131228")
const GRID_WIDTH := 1.0

# 墙外货物装饰：按格子坐标固定摆放，组间留一到三格空白。
const CRATE_SPREAD := 11
const CRATE_INSET := 7.0
const CRATE_X_SIZE := Vector2(20, 20)
const CRATE_BUCKLE_SIZE := Vector2(28, 24)
const CRATE_BUCKLE_STEP := 20.0
const CRATE_SHELF_SIZE := Vector2(32, 18)
const CRATE_SHELF_LINE_WIDTH := 1.4
const FAN_DIAMETER := 26.0
const FAN_BLADE_COUNT := 5
const FAN_BLADE_LEN := 10.0
const FAN_BLADE_W := 4.0
const FAN_HUB_R := 3.0
const WALL_HOSE_W := 4.0
const WALL_HOSE_DARK_W := 7.0
const WALL_HOSE_ELBOW := 10.0
const WALL_HOSE_COLOR := Color("35325a")
const WALL_HOSE_DARK := Color("171633")
const WALL_HOSE_STEPS := [Vector2(0, 0), Vector2(16, 0), Vector2(16, 16), Vector2(30, 16)]

# 门、总闸、撤离点
const DOOR_BOARD_CLOSED := 14.0
const DOOR_BOARD_OPEN := 5.0
const DOOR_BOARD_THICK := 10.0
const DOOR_SEAM := 2.0
const DOOR_EDGE := 2.0
const DOOR_BOARD_RADIUS := 3.0
const DOOR_OUTLINE := 2.0
const DOOR_CENTER_LINE := 2.0
const DOOR_CENTER_COLOR := Color("d4d4ff")
const DOOR_FRAME := Color("171633")
const LOCK_PLATE := Vector2(24, 28)
const LOCK_PLATE_RADIUS := 4.0
const LOCK_PLATE_FILL := Color("1d1b38")
const LOCK_PLATE_BORDER := 2.0
const LOCK_BODY := Vector2(14, 11)
const LOCK_BODY_RADIUS := 3.0
const LOCK_SHACKLE_RADIUS := 5.0
const LOCK_SHACKLE_W := 2.4
const LOCK_KEY_DOT := 2.0
const LOCK_KEY_STEM := 3.5
const BREAKER_PLATE := 28.0
const BREAKER_RADIUS := 6.0
const BREAKER_BORDER := 2.0
const BREAKER_FILL := Color("201d38")
const BREAKER_OFF_FILL := Color("2b2a42")
const BREAKER_BOLT := Vector2(11, 18)
const BREAKER_HANDLE := Vector2(7, 6)
const BREAKER_HANDLE_COLOR := Color("ff897f")
const BREAKER_HANDLE_DROP := 7.0
const EXTRACT_BOX := 32.0
const EXTRACT_RADIUS := 8.0
const EXTRACT_BORDER := 2.0
const EXTRACT_CORNER := 7.0
const EXTRACT_CORNER_W := 2.6
const EXTRACT_RUNNER_W := 11.0
const EXTRACT_RUNNER_H := 16.0
const EXTRACT_RUNNER_LINE := 2.2
const EXTRACT_HEAD_D := 4.0
const EXTRACT_ARROW_LEN := 8.0
const EXTRACT_ARROW_GAP := 2.0
const EXTRACT_LABEL_FONT := 12
const EXTRACT_LABEL_DY := 30.0
const EXTRACT_LABEL_OUTLINE := 2.0
const EXTRACT_LABEL_DARK := Color("0d2a2e")

# ---------- 顶上牌子 ----------

const SIGN_RECT := Rect2(500, 8, 280, 48)
const SIGN_RADIUS := 24.0
const SIGN_BORDER := 2.0
const SIGN_FONT := 24
const SIGN_SPLIT_X := 640.0
const SIGN_ICON_W := 16.0
const SIGN_ICON_GAP := 8.0
const SIGN_BAR_W := 5.0
const SIGN_BAR_GAP := 4.0
const SIGN_BAR_H := 20.0
const SIGN_CLOCK_RADIUS := 9.0
const SIGN_CLOCK_WIDTH := 2.2
const SIGN_SHADOW_DY := 3.0
const SIGN_SHADOW_COLOR := Color(0, 0, 0, 0.34)
const SIGN_TOP_HI := Color("a09bc9")
const SIGN_TOP_HI_W := 1.5
const SIGN_SPLIT_W := 1.5
const SIGN_SPLIT_H := 24.0
const SIGN_SPLIT_COLOR := Color("66618c")

# ---------- 左边卡片 ----------

const CARD_X := 14.0
const CARD_W := 212.0
const CARD_H := 92.0
const CARD_TOP := 150.0
const CARD_GAP := 14.0
const CARD_RADIUS := 14.0
const CARD_PAD := 12.0
const CARD_BORDER := 2.0
const CARD_BORDER_SELECTED := 3.0
const CARD_AVATAR := 72.0
const CARD_AVATAR_RADIUS := 10.0
const CARD_NAME_FONT := 20
const CARD_DOT_RADIUS := 3.5
const CARD_BAR_RADIUS := 3.5
const CARD_BAR_EMPTY := Color("1c1a34")
const CARD_QUEUE_FONT := 15
const CARD_BADGE_FONT := 13
const CARD_DOWN_FONT := 14
const CARD_DOWN_TEXT := Color("d9d6f0")
const CARD_MARK_GAP := 4.0
const CARD_MARK_SIZE := Vector2(10, 16)
# 倒下时整张卡片盖一层暗色，名字旁的状态字另给一个压过暗色也看得清的颜色。
const CARD_VEIL := Color(0, 0, 0, 0.32)

# ---------- 下边按钮 ----------

const BAR_RECT := Rect2(0, 632, 1280, 88)
const BAR_LINE_H := 2.0
const BTN_SIZE := Vector2(104, 74)
const BTN_Y := 639.0
const BTN_RADIUS := 12.0
const BTN_BORDER := 2.0
const BTN_INNER_GAP := 7.0
const BTN_GROUP_GAP := 16.0
const BTN_FONT := 18
const BTN_ICON := 28.0
const BTN_ICON_DY := 25.0
const BTN_LABEL_BASELINE := 61.0
const BTN_ICON_LINE := 2.6
const BTN_TOP_HI := Color(1, 1, 1, 0.14)
const BTN_TOP_HI_W := 1.0
const BTN_SHADOW_DY := 2.0
const BTN_SHADOW := Color(0, 0, 0, 0.28)
const BTN_GAIT := Color("88e6ff")
const BTN_PAUSE_FILL := Color("8ae6ff")
const BTN_PAUSE_TEXT := Color("181936")

# 中文字体：按这个顺序找，找不到就退到系统兜底。
const FONT_NAMES := ["Noto Sans CJK SC", "PingFang SC", "Microsoft YaHei", "WenQuanYi Zen Hei", "sans-serif"]
const FONT_WEIGHT := 600

static var _font: SystemFont = null


static func font() -> SystemFont:
	if _font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(FONT_NAMES)
		f.font_weight = FONT_WEIGHT
		f.allow_system_fallback = true
		_font = f
	return _font

# ---------- 人物 ----------

# 路线上的小圆点用这个墨色勾边；其余人物颜色都在下面各行里。
const CHAR_INK := Color("1d1530")
# 灰影整人按这个不透明度画。
const GHOST_ALPHA := 0.75

# 取景框：选中的队员用亮青色（39×41，倒下时 41×27），还没救出的被困者用黄色（36×38）。
const SELECT_FRAME := Color("8ae6ff")
const SELECT_FRAME_MARGIN := Vector2(19.5, 20.5)
const SELECT_FRAME_DOWN_MARGIN := Vector2(20.5, 13.5)
const SELECT_FRAME_ARM := 7.0
const SELECT_FRAME_WIDTH := 2.0
const TRAP_FRAME_MARGIN := Vector2(18.0, 19.0)
const TRAP_FRAME_ARM := 7.0
const TRAP_FRAME_WIDTH := 2.0

# ---------- 光、视线和圈 ----------

const VISION_NEAR := Color("e0707c", 0.14)
const VISION_FAR := Color("e0707c", 0.28)
const VISION_FIRE_FAR := Color("e0707c", 0.40)
const VISION_CAP_ALPHA := 0.50
const VISION_EDGE := Color("e0707c", 0.52)
const VISION_EDGE_WIDTH := 1.3
const VISION_ARC_WIDTH := 1.0
const VISION_RAY_STEP := 0.02
const VISION_ANGLE_STEP_DEG := 1.5
const VISION_RADIAL_STEPS := 6
const VISION_FIRE_EXTRA := 0.12

const FLASH_RAMP_STOPS := [0.0, 0.35, 0.70, 1.0]
const FLASH_RAMP_COLORS := [Color("fff9d6", 0.92), Color("ffeaa1", 0.85),
	Color("ffc55f", 0.69), Color("dc9844", 0.42)]
const FLASH_HALF_ANGLE_DEG := 20.0
const FLASH_ANGLE_STEP_DEG := 1.5
const FLASH_SIDE_FADE_DEG := 3.0
const FLASH_RADIAL_STEPS := 8
const FLASH_CORE_D := 5.0
const FLASH_CORE_COLOR := Color("fffbe8")
const FLASH_HALO_D := 18.0
const FLASH_HALO_COLOR := Color("fff1a8", 0.32)

const RING_FACTORS := [1.0, 0.667, 0.333]
const RING_ALPHAS := [0.18, 0.32, 0.46]
const RING_WIDTHS := [1.2, 1.4, 1.6]
const RING_MIN_SEGMENTS := 64
const RING_ARC_SAMPLE := 5.0
const RING_PERIOD_TICKS := 40
const RING_INNER_EXPAND := 0.035
const RING_INNER_ALPHA_SWING := 0.05

# ---------- 路线 ----------

const ROUTE_UNDER := Color("17152e")
const ROUTE_UNDER_WIDTH := 4.5
const ROUTE_WIDTH := 2.6
const ROUTE_DASH := 9.0
const ROUTE_GAP := 6.0
const ROUTE_ARROW_SPACING := 60.0
const ROUTE_ARROW_MIN_GAP := 54.0
const ROUTE_ARROW_MAX_GAP := 66.0
const ROUTE_ARROW_LEN := 10.0
const ROUTE_ARROW_HALF := 4.0
const ROUTE_ARROW_INK := Color("17152e")
const ROUTE_ARROW_INK_W := 1.4
const ROUTE_ARROW_CLEAR := 9.0
const ROUTE_ARROW_SEARCH := 4.0
const ROUTE_END_RADIUS := 6.0
const ROUTE_END_BORDER := 2.5
const ROUTE_END_DOT := 2.0
const ROUTE_DOT_RADIUS := 8.0
const ROUTE_DOT_FONT := 12
const ROUTE_DOT_OUTLINE := 1.5
const ROUTE_LEADER_W := 1.4
const ROUTE_SHARED_TWO := 3.0
const ROUTE_SHARED_THREE := 5.0
const ROUTE_CONVERGE := 10.0

# ---------- 子弹和枪火 ----------

const BULLET_CORE := Color("fffce5")
const BULLET_LEN := 8.0
const BULLET_W := 3.0
const BULLET_TAIL_LEN := 14.0
const BULLET_TAIL := Color("ff9b3d")
const BULLET_TAIL_NEAR := Color("fffce5", 0.85)
const BULLET_TAIL_W := 2.0
const MUZZLE_INNER := Color("fffce5")
const MUZZLE_OUTER := Color("ff9b3d")
const MUZZLE_OUTER_LEN := 8.0
const MUZZLE_INNER_LEN := 4.0
const MUZZLE_CORE := 4.0
const MUZZLE_FWD_EXTRA := 4.0

# ---------- 头顶的小牌和进度条 ----------

const TAG_SIZE := Vector2(18.0, 17.0)
const TAG_RADIUS := 7.0
const TAG_BORDER := 1.5
const TAG_FONT := 14
const TAG_SPIKE_H := 3.0
const TAG_SPIKE_HALF := 2.6
const TAG_SEAM := 2.0
const TAG_QUESTION := Color("f4d079")
const TAG_ALERT := Color("ff818c")
const TAG_RETURN := Color("9fb4d8")
const TAG_INK := Color("181936")
# 牌心先试着放在头顶，其次左上、右上，再试两侧和下方。
const TAG_OFFSETS := [Vector2(0, -27), Vector2(-21, -20), Vector2(21, -20),
	Vector2(-25, 0), Vector2(25, 0), Vector2(0, 26)]
const TAG_LEADER_W := 1.5
const TAG_ARROW_SIZE := Vector2(10, 8)
const TAG_ARROW_WIDTH := 2.0

const PROGRESS_W := 30.0
const PROGRESS_H := 4.0
const PROGRESS_OFFSETS := [Vector2(0, -24), Vector2(0, -35), Vector2(-24, -24),
	Vector2(24, -24), Vector2(0, 24)]
const PROGRESS_BG := Color("171733")
const PROGRESS_BORDER := Color("1d1530")
