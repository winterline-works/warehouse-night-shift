extends Control

# 主场景：开一局，把仓库底图、场上的东西、顶上牌子、左边卡片和下边按钮摆上去，接上键鼠的操作。
# 画面只拿着 Sim：读快照和地图，下令只走它的公开方法，移动、视野、子弹和胜负一概不自己算。

const SimScript = preload("res://sim/sim.gd")
const Constants = preload("res://sim/constants.gd")
const Look = preload("res://ui/look.gd")
const WarehouseScript = preload("res://ui/warehouse.gd")
const FieldScript = preload("res://ui/field.gd")
const TopSignScript = preload("res://ui/top_sign.gd")
const CardsScript = preload("res://ui/cards.gd")
const ButtonsScript = preload("res://ui/buttons.gd")
const ToastScript = preload("res://ui/toast.gd")
const ModalScript = preload("res://ui/modal.gd")
const OrdersScript = preload("res://ui/orders.gd")
const Words = preload("res://ui/words.gd")
const HelpPanelScript = preload("res://ui/help_panel.gd")
const ResultPanelScript = preload("res://ui/result_panel.gd")
const HelpToggleScript = preload("res://ui/help_toggle.gd")
const SoundToggleScript = preload("res://ui/sound_toggle.gd")
const AudioScript = preload("res://ui/audio.gd")

# 规则层不用随机数，这里给个固定种子占住接口。
const SEED := 20261229
# 一帧最多补这么多步，掉帧太久就丢掉多余的时间。
const MAX_CATCHUP_STEPS := 8
const SQUAD_IDS := ["lead", "medic", "engineer"]
const SELECT_KEYS := {KEY_1: "lead", KEY_2: "medic", KEY_3: "engineer"}
const GAIT_KEYS := {KEY_W: "walk", KEY_S: "run", KEY_C: "crouch"}
const ACTION_KEYS := {KEY_E: "open_door", KEY_R: "revive", KEY_Q: "unlock",
	KEY_B: "pull_breaker", KEY_F: "toggle_flashlight"}
# 按钮上的名字和规则层的指令名对照。
const BUTTON_KINDS := {"open_door": "open_door", "revive": "revive", "unlock": "unlock",
	"breaker": "pull_breaker", "flashlight": "toggle_flashlight"}

var sim = null
var layers: Array = []
var field = null
var cards = null
var buttons = null
var toast = null
var modal = null
var orders = null
var help_panel = null
var result_panel = null
var help_toggle = null
var sound_toggle = null
var audio = null

# 选中的走法，开局是走。
var gait: String = "walk"
# 演示脚本用的加速开关：一帧里多推几步。平时是 1，一步一步走。
var demo_speed: int = 1
# 攒着还没换成步数的真实时间。
var _clock: float = 0.0
# 正按着的按钮，松开就清。
var _pressed: String = ""
# 非暂停时先走过去再做的动作：{"actor": 谁, "move": 那段路, "order": 要做的事}。
var _pending: Dictionary = {}
var _last_snap_key: String = ""
var _last_view_key: String = ""
var _dirty: bool = true


func _ready() -> void:
	sim = SimScript.new(SEED)
	orders = OrdersScript.new(sim)
	var warehouse = _make_layer(WarehouseScript)
	field = _make_layer(FieldScript)
	var top_sign = _make_layer(TopSignScript)
	cards = _make_layer(CardsScript)
	buttons = _make_layer(ButtonsScript)
	# 提示条和弹窗不读快照，只由主场景填字和开关，用不着拿到 Sim。
	toast = ToastScript.new()
	modal = ModalScript.new()
	help_panel = HelpPanelScript.new()
	result_panel = ResultPanelScript.new()
	result_panel.sim = sim
	help_toggle = HelpToggleScript.new()
	sound_toggle = SoundToggleScript.new()
	# 开局先摆着开场那块板子，点过“开始”之前规则层一步都不走。
	help_panel.open = true
	for node in [toast, modal, help_panel, result_panel, help_toggle, sound_toggle]:
		add_child(node)
	# 层次从下往上：底图、场上、牌子卡片、按钮提示、两个小圆按钮、问话、开场和结算板子。
	for node in [warehouse, field, top_sign, cards, buttons, toast, help_toggle, sound_toggle,
			modal, help_panel, result_panel]:
		layers.append(node)
	# 声音这一层不画东西，只听快照的变化。
	audio = AudioScript.new()
	add_child(audio)
	_refresh()


func _make_layer(script):
	var node = script.new()
	node.sim = sim
	add_child(node)
	return node


func _process(delta: float) -> void:
	pump(delta)


func pump(delta: float) -> void:
	# 一帧里做的几件事：先让提示条走时，再把真实时间换成模拟步，然后看看待续动作，最后按需要重画。
	_tick_toast(delta)
	_advance_clock(delta)
	_advance_pending()
	_refresh()


# ---------- 时间 ----------

func _blocked() -> bool:
	# 只要有板子或问话挡在前头，时间就不走。
	return modal.open or help_panel.open or result_panel.open


func _advance_clock(delta: float) -> void:
	if sim == null or _blocked():
		return
	var snap: Dictionary = sim.snapshot()
	if bool(snap.paused) or str(snap.result) != "playing":
		_clock = 0.0
		return
	var step_dt: float = 1.0 / float(Constants.TICKS_PER_SECOND)
	# 演示时把真实时间按倍数放大，一帧多补几步；每一步还是分开调 sim.step()。
	var speed: int = maxi(demo_speed, 1)
	var cap: int = MAX_CATCHUP_STEPS * speed
	_clock += maxf(delta, 0.0) * float(speed)
	var taken: int = 0
	while _clock >= step_dt and taken < cap:
		if not sim.step():
			break
		_clock -= step_dt
		taken += 1
	if _clock >= step_dt * float(cap):
		# 掉帧太久就只认这些步，别把后面的帧也拖住。
		_clock = 0.0


func _tick_toast(delta: float) -> void:
	if toast == null or toast.left <= 0.0:
		return
	toast.left = maxf(0.0, toast.left - maxf(delta, 0.0))
	if toast.left <= 0.0 and toast.text != "":
		toast.text = ""
		_dirty = true


func _say(message: String) -> void:
	if toast == null:
		return
	toast.say(message)
	_dirty = true


# ---------- 待续动作：先走到地方，再接着做 ----------

func _advance_pending() -> void:
	if _pending.is_empty() or _blocked():
		return
	var snap: Dictionary = sim.snapshot()
	if bool(snap.paused) or str(snap.result) != "playing":
		_pending = {}
		return
	var actor: String = str(_pending.actor)
	var unit: Dictionary = snap.squad[actor]
	if bool(unit.down):
		_pending = {}
		return
	if unit.order == null:
		var order: Dictionary = _pending.order
		_pending = {}
		_issue(actor, order)
		return
	if str(unit.order) != str(_pending.move):
		# 中途改成了别的令，这条待续动作就不做了。
		_pending = {}


# ---------- 画面同步 ----------

func _sync_views() -> void:
	if field != null and cards != null:
		field.selected = cards.selected
	if buttons != null and cards != null:
		buttons.selected = cards.selected
		buttons.gait = gait
		buttons.pressed = _pressed
	if modal != null:
		modal.pressed = _pressed
	if help_panel != null:
		help_panel.pressed = _pressed == "help_go"
	if result_panel != null:
		result_panel.pressed = _pressed == "result_go"
	if help_toggle != null:
		help_toggle.pressed = _pressed == "help_toggle"
	if sound_toggle != null:
		sound_toggle.pressed = _pressed == "sound_toggle"
	if help_toggle != null:
		# 板子挡在前头时，主画面上那两个小圆按钮先收起来。
		var covered: bool = help_panel.open or result_panel.open
		help_toggle.visible = not covered
		sound_toggle.visible = not covered


func _refresh() -> void:
	if sim == null or field == null or cards == null:
		return
	_sync_views()
	var snap: Dictionary = sim.snapshot()
	var snap_key: String = str(snap)
	if snap_key != _last_snap_key:
		_last_snap_key = snap_key
		field.note_snapshot(snap)
		audio.note_snapshot(snap)
		_watch_result(snap)
		_dirty = true
	var view_key: String = "%s|%s|%s|%s|%s|%s|%s" % [cards.selected, gait, _pressed,
		modal.open, help_panel.open, result_panel.open, sound_toggle.muted]
	if view_key != _last_view_key:
		_last_view_key = view_key
		_dirty = true
	if toast != null and toast.left > 0.0:
		_dirty = true
	if not _dirty:
		return
	_dirty = false
	for node in layers:
		node.queue_redraw()


func _watch_result(snap: Dictionary) -> void:
	# 一分出胜负就把结算板子摆出来，等玩家点“再来一局”。
	if result_panel.open or str(snap.result) == "playing":
		return
	result_panel.open = true
	_pending = {}
	_clock = 0.0
	_pressed = ""


# ---------- 键鼠 ----------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_on_press(event.position)
		else:
			_on_release()
		accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		if _on_key(event.keycode):
			accept_event()


func _on_press(pos: Vector2) -> void:
	if result_panel.open:
		_pressed = "result_go" if result_panel.hit(pos) == "again" else ""
		if _pressed == "result_go":
			_restart_from_result()
		_refresh()
		return
	if help_panel.open:
		_pressed = "help_go" if help_panel.hit(pos) == "go" else ""
		if _pressed == "help_go":
			_close_help()
		_refresh()
		return
	if modal.open:
		# 弹窗开着时只认它那两个按钮。
		var which: String = modal.hit(pos)
		_pressed = which
		if which == "restart":
			_confirm_restart()
		elif which == "cancel":
			_close_modal()
		_refresh()
		return
	if sound_toggle.hit(pos):
		_pressed = "sound_toggle"
		_toggle_sound()
		_refresh()
		return
	if help_toggle.hit(pos):
		_pressed = "help_toggle"
		_open_help()
		_refresh()
		return
	var icon: String = buttons.hit(pos)
	if icon != "":
		_pressed = icon
		_do_button(icon)
		_refresh()
		return
	var card: String = cards.hit(pos)
	if card != "":
		cards.selected = card
		_refresh()
		return
	var cell: Variant = _cell_at(pos)
	if cell != null:
		_click_cell(cell)
		_refresh()


func _on_release() -> void:
	if _pressed == "":
		return
	_pressed = ""
	_refresh()


func _on_key(keycode: int) -> bool:
	if keycode == KEY_M:
		_toggle_sound()
		_refresh()
		return true
	if result_panel.open:
		if keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
			_restart_from_result()
			_refresh()
			return true
		return false
	if help_panel.open:
		if keycode == KEY_ESCAPE or keycode == KEY_ENTER or keycode == KEY_KP_ENTER \
				or keycode == KEY_SPACE:
			_close_help()
			_refresh()
			return true
		return false
	if modal.open:
		if keycode == KEY_ESCAPE:
			_close_modal()
			_refresh()
			return true
		return false
	if SELECT_KEYS.has(keycode):
		cards.selected = str(SELECT_KEYS[keycode])
		_refresh()
		return true
	if GAIT_KEYS.has(keycode):
		gait = str(GAIT_KEYS[keycode])
		_refresh()
		return true
	if ACTION_KEYS.has(keycode):
		_do_action(str(ACTION_KEYS[keycode]))
		_refresh()
		return true
	match keycode:
		KEY_SPACE:
			_toggle_pause()
		KEY_Z:
			_undo()
		KEY_T:
			_ask_restart()
		_:
			return false
	_refresh()
	return true


func _cell_at(pos: Vector2) -> Variant:
	# 屏幕上的点落在哪一格，点在地图上才给格号。
	var local: Vector2 = (pos - Look.MAP_ORIGIN) / Look.CELL
	var cx: int = int(floor(local.x))
	var cy: int = int(floor(local.y))
	if cx < 0 or cy < 0 or cx >= int(Constants.MAP_WIDTH) or cy >= int(Constants.MAP_HEIGHT):
		return null
	return [cx, cy]


# ---------- 点地图和下动作 ----------

func _click_cell(cell: Array) -> void:
	var snap: Dictionary = sim.snapshot()
	if str(snap.result) != "playing":
		_say(Words.reason_text("ended"))
		return
	# 点在地图上的队员身上就是选他，不下走动的令。
	for id in SQUAD_IDS:
		var unit_cell: Array = snap.squad[id].cell
		if int(unit_cell[0]) == int(cell[0]) and int(unit_cell[1]) == int(cell[1]):
			cards.selected = id
			return
	var plan: Dictionary = orders.plan_move(cards.selected, cell, gait)
	if not bool(plan.ok):
		_say(str(plan.message))
		return
	_issue(cards.selected, plan.order)


func _do_button(icon: String) -> void:
	match icon:
		"walk", "run", "crouch":
			gait = icon
		"undo":
			_undo()
		"pause":
			_toggle_pause()
		"restart":
			_ask_restart()
		_:
			if BUTTON_KINDS.has(icon):
				_do_action(str(BUTTON_KINDS[icon]))


func _do_action(kind: String) -> void:
	if kind == "":
		return
	var snap: Dictionary = sim.snapshot()
	if str(snap.result) != "playing":
		_say(Words.reason_text("ended"))
		return
	var plan: Dictionary = orders.plan_action(kind, cards.selected, gait)
	if not bool(plan.ok):
		_say(str(plan.message))
		return
	var actor: String = str(plan.actor)
	var list: Array = plan.orders
	if bool(plan.defer) and list.size() >= 2:
		# 先把这段路下下去，等他走到了再自动接着下动作。
		if _issue(actor, list[0]):
			_pending = {"actor": actor, "move": list[0], "order": list[1]}
		return
	for order in list:
		if not _issue(actor, order):
			return


func _issue(unit_id: String, order: Dictionary) -> bool:
	var res: Dictionary = sim.issue_order(unit_id, order)
	if bool(res.get("ok", false)):
		return true
	var reason: String = str(res.get("reason", ""))
	_say(Words.reason_text(reason))
	return false


func _undo() -> void:
	var res: Dictionary = sim.withdraw_last(cards.selected)
	if not bool(res.get("ok", false)):
		_say(Words.reason_text(str(res.get("reason", ""))))


func _toggle_pause() -> void:
	var snap: Dictionary = sim.snapshot()
	var want: bool = not bool(snap.paused)
	if want:
		# 暂停就把那条等着接着做的动作取消掉。
		_pending = {}
	sim.set_paused(want)
	_clock = 0.0


func _ask_restart() -> void:
	modal.open = true
	_pressed = ""
	_clock = 0.0


func _close_modal() -> void:
	modal.open = false
	_pressed = ""


func _open_help() -> void:
	# 玩到一半点问号：板子开着时不推步，点掉回到原状，按钮写“继续”。
	help_panel.review = true
	help_panel.open = true
	_pressed = ""
	_clock = 0.0


func _close_help() -> void:
	help_panel.open = false
	_pressed = ""
	_clock = 0.0


func _toggle_sound() -> void:
	audio.toggle_mute()
	sound_toggle.muted = audio.muted


func _restart_from_result() -> void:
	# 点“再来一局”直接开新局，不再弹开场那块板子。
	result_panel.open = false
	sim.restart()
	_pending = {}
	_clock = 0.0
	gait = "walk"
	cards.selected = "lead"
	toast.clear()
	_dirty = true


func _confirm_restart() -> void:
	modal.open = false
	_pressed = ""
	sim.restart()
	_pending = {}
	_clock = 0.0
	gait = "walk"
	cards.selected = "lead"
	toast.clear()
	_dirty = true
