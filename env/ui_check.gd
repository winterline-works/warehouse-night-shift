extends SceneTree

# 操作自检：不开画面也能跑。造主场景，用真的鼠标点击事件去点卡片、按钮和地图，
# 时间由脚本按固定步长推，看规则层的状态到底变没变。
# 每条打印实测、要求、过或不过；只要有一条不过就退出 1。

const STEP := 1.0 / 60.0
const GAITS := ["walk", "run", "crouch"]

var game = null
var look = null
var fails: int = 0
var total: int = 0


func _initialize() -> void:
	var scene = load("res://main.tscn")
	if scene == null:
		printerr("主场景没载起来")
		quit(2)
		return
	look = load("res://ui/look.gd")
	game = scene.instantiate()
	# 时间由这个脚本按固定步长推，不让引擎按真实时钟走。
	game.set_process(false)
	root.add_child(game)
	await process_frame
	game.set_process(false)

	_section("开场板子挡着，没点开始不推步")
	_check("开局摆着开场板子", bool(game.help_panel.open), true)
	_check("板子上的按钮写着开始", str(game.help_panel.label()), "开始")
	var start_tick: int = int(_snap().tick)
	_pump(1.0)
	_check("没点开始前不推步", int(_snap().tick), start_tick)
	_click(game.help_panel.center_of())
	_check("点了开始板子就关掉", bool(game.help_panel.open), false)
	_pump(0.5)
	_check("点完开始时间开始走", int(_snap().tick) > start_tick, true)

	_section("只点左键选人")
	_check_select()
	_section("点歪了只冒一句话")
	_check_bad_click()
	_section("走、跑、蹲各走一次")
	_check_gaits()
	_section("手电开关一次")
	_check_flashlight()
	_section("工兵去开普通门")
	_check_open_door()
	_section("拉闸")
	_check_breaker()
	_section("暂停排满五条、第六条出提示、撤一条")
	_check_queue()
	_section("重开要问一句")
	_check_restart_ask()
	_section("问号再看一遍、喇叭和 M 键")
	_check_help_review()
	_check_sound_toggle()

	# 汇总行只用“过”和条数，别把失败那个词写进来，外面的校验按这几个字认账。
	print("操作 | 总共 %d 条，过了 %d 条，错了 %d 条" % [total, total - fails, fails])
	quit(1 if fails > 0 else 0)


# ---------- 各项检查 ----------

func _check_select() -> void:
	_click(_card_center("lead"))
	_check("点队长卡片选中队长", _selected(), "lead")
	_click(_card_center("medic"))
	_check("点医护卡片选中医护", _selected(), "medic")
	_click(_card_center("engineer"))
	_check("点工兵卡片选中工兵", _selected(), "engineer")
	_click(_cell(5, 5))
	_check("点地图上的队长选中队长", _selected(), "lead")
	# 点卡片和队员不算下令，手上一张空单。
	var snap: Dictionary = game.sim.snapshot()
	_check("点卡片和队员不下移动的令", _orders(snap), {"lead": "", "medic": "", "engineer": ""})


func _check_bad_click() -> void:
	game.toast.clear()
	_click(_cell(0, 0))
	var snap: Dictionary = game.sim.snapshot()
	_check("点墙不下令", _order_key(snap.squad.lead.order), "")
	_check("点墙冒小字", game.toast.text != "", true)


func _check_gaits() -> void:
	_click(_card_center("lead"))
	var spots := {"walk": [5, 6], "run": [4, 6], "crouch": [4, 5]}
	for gait in GAITS:
		_pump_until(func(): return _order_key(_snap().squad.lead.order) == "", 400)
		var before: Array = _snap().squad.lead.pos
		_click(_button_center(gait))
		var spot: Array = spots[gait]
		_click(_cell(int(spot[0]), int(spot[1])))
		var snap: Dictionary = _snap()
		var order: Variant = snap.squad.lead.order
		_check("点%s再点地面走出%s的令" % [gait_name(gait), gait_name(gait)],
			_order_key(order), gait)
		var first: Variant = _first_point(order)
		var gap: float = _gap(first, before)
		_check("%s的令第一项是当下位置" % gait_name(gait), gap <= 0.01, true)
		_pump(1.0)
		var moved: float = _gap(before, _snap().squad.lead.pos)
		_check("%s之后人真的挪了窝" % gait_name(gait), moved > 0.1, true)


func gait_name(gait: String) -> String:
	match gait:
		"run": return "跑"
		"crouch": return "蹲"
	return "走"


func _check_flashlight() -> void:
	var before: bool = bool(_snap().squad.lead.flashlight)
	_click(_button_center("flashlight"))
	var after: bool = bool(_snap().squad.lead.flashlight)
	_check("点手电按钮翻一次", [before, after], [true, false])


func _check_open_door() -> void:
	_click(_card_center("engineer"))
	_click(_button_center("walk"))
	_click(_button_center("open_door"))
	var snap: Dictionary = _snap()
	_check("让工兵去开门时动的是工兵",
		[_order_key(snap.squad.engineer.order), _order_key(snap.squad.lead.order),
			_order_key(snap.squad.medic.order)],
		["walk", "", ""])
	var opened: bool = _pump_until(func(): return _door_state("normal") == "open", 3000)
	_check("工兵走到门边把普通门开了", _door_state("normal"), "open")
	_check("开门在限定步数内做完", opened, true)


func _check_breaker() -> void:
	# 总闸旁边站着一个守卫，蹲着摸过去才不会把它引到落脚点上。
	_click(_button_center("crouch"))
	_click(_button_center("breaker"))
	_check("点拉闸后工兵动身", _order_key(_snap().squad.engineer.order) != "", true)
	var pulled: bool = _pump_until(func(): return bool(_snap().breaker_pulled), 4000)
	_check("总闸拉下来了", bool(_snap().breaker_pulled), true)
	_check("拉闸在限定步数内做完", pulled, true)


func _check_queue() -> void:
	_click(_button_center("pause"))
	_check("点暂停键暂停", bool(_snap().paused), true)
	_click(_card_center("lead"))
	var spots := [[5, 6], [6, 6], [6, 5], [7, 5], [7, 6]]
	for spot in spots:
		_click(_cell(int(spot[0]), int(spot[1])))
	_check("暂停时连点五处排出五条", int(_snap().squad.lead.queue_length), 5)
	game.toast.clear()
	_click(_cell(8, 6))
	_check("第六条不收了", int(_snap().squad.lead.queue_length), 5)
	_check("第六条冒一句提示", game.toast.text.find("排满") >= 0, true)
	_click(_button_center("undo"))
	_check("点撤销撤掉最后一条", int(_snap().squad.lead.queue_length), 4)
	# 松开暂停，接着做剩下的。
	_click(_button_center("pause"))
	_check("再点暂停键继续", bool(_snap().paused), false)


func _check_restart_ask() -> void:
	var before_index: int = int(_snap().game_index)
	_click(_button_center("restart"))
	_check("点重开先问一句", bool(game.modal.open), true)
	_check("问话期间局号没动", int(_snap().game_index), before_index)
	var tick_before: int = int(_snap().tick)
	_pump(1.0)
	_check("问话期间不推步", int(_snap().tick), tick_before)
	_click(game.modal.center_of("cancel"))
	_check("点取消就关上问话", bool(game.modal.open), false)
	_check("取消后这一局照旧", int(_snap().game_index), before_index)
	_click(_button_center("restart"))
	_click(game.modal.center_of("restart"))
	var snap: Dictionary = _snap()
	_check("点重开才真的重开", int(snap.game_index), before_index + 1)
	_check("重开后回到开局", [int(snap.tick), bool(snap.paused)],
		[0, false])


func _check_help_review() -> void:
	_click(game.help_toggle.center_of())
	_check("点问号把开场板子再叫出来", bool(game.help_panel.open), true)
	_check("这时按钮写着继续", str(game.help_panel.label()), "继续")
	var tick_before: int = int(_snap().tick)
	_pump(1.0)
	_check("板子开着时不推步", int(_snap().tick), tick_before)
	_click(game.help_panel.center_of())
	_check("点继续把板子收起来", bool(game.help_panel.open), false)
	_pump(1.0)
	_check("收起来以后接着走", int(_snap().tick) > tick_before, true)


func _check_sound_toggle() -> void:
	_click(game.sound_toggle.center_of())
	_check("点喇叭把声音关掉", bool(game.audio.muted), true)
	_check("喇叭按钮跟着变灰", bool(game.sound_toggle.muted), true)
	_key(KEY_M)
	_check("按 M 把声音开回来", bool(game.audio.muted), false)


# ---------- 点击和推进 ----------

func _click(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		# 真事件按视口坐标送进去，走引擎那套派发。
		root.push_input(ev, true)


func _key(keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	root.push_input(ev, true)


func _pump(seconds: float) -> void:
	var count: int = int(round(seconds / STEP))
	for i in count:
		game.pump(STEP)


func _pump_until(cond: Callable, max_pumps: int) -> bool:
	for i in max_pumps:
		if bool(cond.call()):
			return true
		game.pump(STEP)
	return bool(cond.call())


func _cell(cx: int, cy: int) -> Vector2:
	return look.MAP_ORIGIN + (Vector2(float(cx), float(cy)) + Vector2(0.5, 0.5)) * look.CELL


func _card_center(id: String) -> Vector2:
	var rect: Rect2 = game.cards.rect_of(id)
	return rect.position + rect.size * 0.5


func _button_center(icon: String) -> Vector2:
	return game.buttons.center_of(icon)


# ---------- 读状态和打账 ----------

func _snap() -> Dictionary:
	return game.sim.snapshot()


func _selected() -> String:
	return str(game.cards.selected)


func _order_key(order: Variant) -> String:
	if order is Dictionary and order.size() > 0:
		return str(order.keys()[0])
	return ""


func _orders(snap: Dictionary) -> Dictionary:
	return {
		"lead": _order_key(snap.squad.lead.order),
		"medic": _order_key(snap.squad.medic.order),
		"engineer": _order_key(snap.squad.engineer.order),
	}


func _first_point(order: Variant) -> Array:
	if not (order is Dictionary) or order.size() == 0:
		return []
	var pts: Array = order[order.keys()[0]]
	if pts.is_empty() or pts[0] == null:
		return []
	return [float(pts[0][0]), float(pts[0][1])]


func _gap(a: Variant, b: Variant) -> float:
	if a == null or b == null:
		return 999.0
	var dx: float = float(a[0]) - float(b[0])
	var dy: float = float(a[1]) - float(b[1])
	return sqrt(dx * dx + dy * dy)


func _door_state(kind: String) -> String:
	for door in _snap().doors:
		if str(door.kind) == kind:
			return str(door.state)
	return ""


func _section(title: String) -> void:
	print("-- %s --" % title)


func _check(label: String, actual: Variant, expected: Variant) -> void:
	var ok: bool = str(actual) == str(expected)
	total += 1
	if not ok:
		fails += 1
	print("操作 %s 实测=%s 要求=%s %s" % [label, str(actual), str(expected),
		"过" if ok else "不过"])
