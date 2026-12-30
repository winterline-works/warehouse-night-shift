extends RefCounted

# 提示条、重开问话、开场和结算板子以及两个小圆按钮的颜色、尺寸。

# ---------- 提示条和重开弹窗 ----------

# 按钮条上头冒的一句话：出来停两秒，最后半秒淡掉。
const TOAST_FONT := 20
const TOAST_BOX_H := 40.0
const TOAST_PAD_X := 24.0
const TOAST_MIN_W := 140.0
const TOAST_CENTER_X := 640.0
const TOAST_CENTER_Y := 600.0
const TOAST_RADIUS := 20.0
const TOAST_BORDER := 2.0
const TOAST_FILL := Color(0.09, 0.08, 0.17, 0.94)
const TOAST_LINE := Color("66618c")
const TOAST_SHADOW_DY := 3.0
const TOAST_SHADOW := Color(0, 0, 0, 0.32)
const TOAST_TEXT := Color("ffe6a6")
const TOAST_HOLD := 2.0
const TOAST_FADE := 0.5

# 用不上的按钮整块压暗一档；按下去往下沉一点，选中的走法换成亮底。
const BTN_DIM_ALPHA := 0.5
const BTN_DIM_COLOR := Color(0.06, 0.05, 0.13)
const BTN_PRESS_DY := 2.0
const BTN_ON_FILL := Color("8ae6ff")
const BTN_ON_TEXT := Color("181936")
const BTN_ON_LINE := Color("d8f6ff")

# 重开那一问：整屏压暗，中间一块牌子，下面两个大按钮。
const MODAL_VEIL := Color(0.04, 0.03, 0.10, 0.62)
const MODAL_RECT := Rect2(430, 236, 420, 236)
const MODAL_RADIUS := 20.0
const MODAL_BORDER := 2.0
const MODAL_FILL := Color("2d2b50")
const MODAL_LINE := Color("66618c")
const MODAL_SHADOW_DY := 4.0
const MODAL_SHADOW := Color(0, 0, 0, 0.4)
const MODAL_PROMPT_FONT := 30
const MODAL_PROMPT_DY := 78.0
const MODAL_BTN_SIZE := Vector2(160, 64)
const MODAL_BTN_GAP := 32.0
const MODAL_BTN_DY := 128.0
const MODAL_BTN_RADIUS := 14.0
const MODAL_BTN_FONT := 24
const MODAL_BTN_LABEL_DY := 41.0
const MODAL_GO_FILL := Color("8ae6ff")
const MODAL_GO_TEXT := Color("181936")
const MODAL_CANCEL_FILL := Color("454478")
const MODAL_CANCEL_LINE := Color("8a88b5")
const MODAL_CANCEL_TEXT := Color("f4f3ff")

# ---------- 开场板子和结算板子 ----------

const PANEL_VEIL := Color(0.04, 0.03, 0.10, 0.66)
const PANEL_RADIUS := 22.0
const PANEL_BORDER := 3.0
const PANEL_SHADOW_DY := 6.0
const PANEL_SHADOW := Color(0, 0, 0, 0.42)
const PANEL_TEXT := Color("f4f3ff")

# 开场那块板子：标题、玩法若干行、下面一个大按钮，全部左右居中。字号 22。
# 板子的高不写死，按下面几段缝加上字和按钮的实际高度算出来，整块再在画面里居中。
const HELP_W := 680.0
# 板子上沿到标题顶、标题底到第一行顶、最后一行底到按钮顶、按钮底到板子下沿。
const HELP_PAD_TOP := 44.0
const HELP_TITLE_GAP := 32.0
const HELP_BTN_GAP := 40.0
const HELP_PAD_BOTTOM := 44.0
const HELP_FILL := Color("2d2b50")
const HELP_LINE := Color("66618c")
const HELP_TITLE_FONT := 32
const HELP_TITLE := "仓库夜班"
const HELP_LINES := [
	"队长开手电，医护扶人，工兵开锁和拉闸。",
	"点人、选走法、再点地面，队员就过去。",
	"随时能暂停，排好了再一起动。",
	"跑着响，蹲着轻，隔一堵墙声音小一半。",
	"场上的灰影子，是还没被看见的敌人。",
	"把被困的人带到绿色撤离点，就赢了。",
]
const HELP_FONT := 22
# 行跟行之间先按这个间距摆，板子搁不下时才往回收，字号不动。
const HELP_LINE_STEP := 44.0
const HELP_BTN_SIZE := Vector2(220, 64)
const HELP_BTN_RADIUS := 16.0
const HELP_BTN_FONT := 26

# 结算那块板子：赢绿底、输红底，位置大小一样，顶上一道同色细条。
const RESULT_RECT := Rect2(330, 110, 620, 500)
const RESULT_FILL_WIN := Color("1f5a4c")
const RESULT_LINE_WIN := Color("82f5bf")
const RESULT_FILL_LOSE := Color("5a2433")
const RESULT_LINE_LOSE := Color("ff818c")
const RESULT_STRIPE_H := 10.0
const RESULT_STRIPE_INSET := 18.0
const RESULT_TITLE_FONT := 40
const RESULT_TITLE_DY := 94.0
const RESULT_REASON_FONT := 26
const RESULT_REASON_DY := 152.0
const RESULT_LINE_FONT := 22
const RESULT_FIRST_DY := 212.0
const RESULT_LINE_STEP := 42.0
const RESULT_BTN_SIZE := Vector2(220, 64)
const RESULT_BTN_DY := 92.0
const RESULT_BTN_RADIUS := 16.0
const RESULT_BTN_FONT := 26
const RESULT_BTN_LABEL := "再来一局"

const ACTION_BTN_FILL := Color("8ae6ff")
const ACTION_BTN_TEXT := Color("181936")
const ACTION_BTN_LINE := Color("d8f6ff")

# 主画面上那两个小圆按钮：顶上牌子右边的问号，地图右边空地的喇叭。
const HELP_BTN_RECT := Rect2(800, 10, 40, 40)
const SOUND_BTN_RECT := Rect2(1221, 10, 40, 40)
const CORNER_BTN_RADIUS := 20.0
const CORNER_BTN_BORDER := 2.0
const CORNER_BTN_FILL := Color("2d2b50")
const CORNER_BTN_LINE := Color("66618c")
const CORNER_BTN_DOWN := Color("414274")
const CORNER_BTN_GLYPH := Color("f4f3ff")
const CORNER_BTN_FONT := 22
const CORNER_BTN_PRESS_DY := 2.0
const SPEAKER_BOX := Vector2(7.0, 10.0)
const SPEAKER_HORN := 7.0
const SPEAKER_WAVE_R := 5.0
const SPEAKER_WAVE2_R := 8.5
const SPEAKER_WAVE_W := 1.8
const SPEAKER_SLASH_W := 2.2
const SPEAKER_SLASH_SPAN := 9.0
