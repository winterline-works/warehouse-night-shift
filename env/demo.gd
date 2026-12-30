extends SceneTree

# 自动演示：把主场景放进一块固定画面里，只送真实的鼠标点击来玩两局。
# 第一局照 T06 第一局的潜行路线从开局打到赢；第二局点“再来一局”，
# 三个人开普通门后从正门 [20,13] 冲进去，打到全队倒下。
# 画面推步由这里按固定步长推，读快照只用来判断步数、到位没有和是否结算。
# 两局结算时各存一张 win.png、lose.png 到参数给的目录；走不到结算就退出 1。

const SHOT_SIZE := Vector2i(1280, 720)
# 一帧最多走几步的演示加速，和主场景里的开关是一回事。
const DEMO_SPEED := 4
const STEP := 1.0 / 60.0

var game = null
var look = null
var viewport: SubViewport = null
var out_dir: String = ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = "/tmp/night-shift-demo" if args.is_empty() else str(args[0])
	var made: int = DirAccess.make_dir_recursive_absolute(out_dir)
	if made != OK and not DirAccess.dir_exists_absolute(out_dir):
		printerr("建不了输出目录：%s" % out_dir)
		quit(2)
		return
	var scene = load("res://main.tscn")
	if scene == null:
		printerr("主场景没载起来")
		quit(2)
		return
	look = load("res://ui/look.gd")
	viewport = SubViewport.new()
	viewport.size = SHOT_SIZE
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	game = scene.instantiate()
	# 时间由这个脚本按固定步长推，不让引擎按真实时钟走。
	game.set_process(false)
	game.demo_speed = DEMO_SPEED
	viewport.add_child(game)
	game.pump(0.0)
	await process_frame

	# 开场板子还摆着，先点“开始”。
	_click(game.help_panel.center_of())
	game.pump(0.0)

	if not _play_win():
		quit(1)
		return
	if not await _capture("win.png"):
		quit(1)
		return
	# 结算板子上点“再来一局”，开第二局。
	_click(game.result_panel.center_of())
	game.pump(0.0)
	if not _play_lose():
		quit(1)
		return
	if not await _capture("lose.png"):
		quit(1)
		return
	print("演示结束：赢和输都走到结算")
	quit(0)


# ---------- 第一局：潜行救人 ----------

func _play_win() -> bool:
	_select("engineer")
	_set_gait("walk")
	if not _move_to("engineer", [12, 5], 600):
		return false
	if not _move_to("engineer", [12, 6], 300):
		return false
	if not _press_action("open_door"):
		return false
	if not _wait_until(func(): return _door_state("normal") == "open", 400):
		printerr("普通门没打开")
		return false
	_set_gait("crouch")
	if not _move_to("engineer", [12, 9], 800):
		return false
	if not _move_to("engineer", [10, 9], 600):
		return false
	if not _move_to("engineer", [9, 8], 600):
		return false
	if not _press_action("breaker"):
		return false
	if not _wait_until(func(): return bool(_snap().breaker_pulled), 600):
		printerr("总闸没拉下来")
		return false
	if not _move_to("engineer", [10, 9], 600):
		return false
	if not _move_to("engineer", [12, 9], 600):
		return false
	if not _move_to("engineer", [12, 12], 800):
		return false
	if not _move_to("engineer", [8, 12], 1000):
		return false
	# 等 c 走回巡逻路线的左端，下一步才朝东背对着撤离者。
	if not _advance_to_tick(1800):
		return false
	if not _move_to("engineer", [8, 15], 800):
		return false
	if not _press_action("unlock"):
		return false
	if not _wait_until(func(): return _door_state("locked") == "open", 600):
		printerr("锁门没打开")
		return false
	if not _move_to("engineer", [4, 15], 800):
		return false
	if not _wait_until(func(): return bool(_snap().trapped.freed), 200):
		printerr("被困者没获救")
		return false
	if not _move_to("engineer", [11, 15], 1200):
		return false
	if not _move_to("engineer", [11, 14], 600):
		return false
	_click_cell([12, 14])
	if not _wait_until(func(): return str(_snap().result) != "playing", 1200):
		printerr("第一局没走到结算")
		return false
	var snap: Dictionary = _snap()
	if str(snap.result) != "win":
		printerr("第一局不是赢：%s %s" % [snap.result, snap.reason])
		return false
	print("第一局赢了，第 %d 步" % int(snap.tick))
	return true


# ---------- 第二局：正门全队倒下 ----------

func _play_lose() -> bool:
	var snap: Dictionary = _snap()
	if int(snap.game_index) != 2 or int(snap.tick) != 0:
		printerr("点再来一局没开出第二局：第 %d 局第 %d 步" % [
			int(snap.game_index), int(snap.tick)])
		return false
	_select("engineer")
	_set_gait("walk")
	if not _move_to("engineer", [12, 5], 600):
		return false
	if not _move_to("engineer", [12, 6], 300):
		return false
	if not _press_action("open_door"):
		return false
	if not _wait_until(func(): return _door_state("normal") == "open", 400):
		printerr("普通门没打开")
		return false
	# 三个人蹲到走廊东头排开，别惊动巡逻的 c，再从正门冲进去。
	if not _move_to("engineer", [12, 12], 1000):
		return false
	if not _move_to("engineer", [19, 12], 1400):
		return false
	_select("lead")
	_set_gait("crouch")
	if not _move_to("lead", [12, 12], 1400):
		return false
	if not _move_to("lead", [18, 12], 1400):
		return false
	_select("medic")
	_set_gait("crouch")
	if not _move_to("medic", [12, 12], 1600):
		return false
	if not _move_to("medic", [17, 12], 1400):
		return false
	# 三个人各点正门里的一个格子，走进去等正门哨开火。
	_select("lead")
	_set_gait("walk")
	_click_cell([20, 13])
	_select("medic")
	_set_gait("walk")
	_click_cell([20, 12])
	_select("engineer")
	_set_gait("walk")
	_click_cell([20, 14])
	for i in 20000:
		var now: Dictionary = _snap()
		if str(now.result) != "playing":
			break
		_pump_once()
	snap = _snap()
	if str(snap.result) != "lose" or str(snap.reason) != "squad_down":
		printerr("第二局不是全队倒下：%s %s（第 %d 步）" % [
			str(snap.result), str(snap.reason), int(snap.tick)])
		return false
	print("第二局全队倒下，第 %d 步" % int(snap.tick))
	return true


# ---------- 点击和推步 ----------

func _click(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		viewport.push_input(ev, true)


func _cell_center(cell: Array) -> Vector2:
	return look.MAP_ORIGIN \
		+ (Vector2(float(cell[0]), float(cell[1])) + Vector2(0.5, 0.5)) * look.CELL


func _click_cell(cell: Array) -> void:
	_click(_cell_center(cell))


func _select(id: String) -> void:
	var rect: Rect2 = game.cards.rect_of(id)
	_click(rect.position + rect.size * 0.5)


func _set_gait(name: String) -> void:
	_click(game.buttons.center_of(name))


func _press_action(icon: String) -> bool:
	_click(game.buttons.center_of(icon))
	return _action_started(icon)


func _action_started(icon: String) -> bool:
	# 点的按钮得真的变成了工程师的指令，不然就是点空了。
	var order: Variant = _snap().squad.engineer.order
	if order == null:
		printerr("点“%s”没下成指令，提示：%s" % [icon, game.toast.text])
		return false
	return true


func _move_to(id: String, cell: Array, max_ticks: int) -> bool:
	_click_cell(cell)
	# 点下去以后要么动起来，要么因为已经在那儿而没有指令；先等一拍再判断。
	_pump_once()
	var snap: Dictionary = _snap()
	if str(snap.result) != "playing":
		return true
	if snap.squad[id].order == null and not _at(id, cell):
		printerr("点 %s 没让 %s 动起来，提示：%s" % [str(cell), id, game.toast.text])
		return false
	return _wait_until(func(): return _arrived(id, cell), max_ticks)


func _arrived(id: String, cell: Array) -> bool:
	var snap: Dictionary = _snap()
	if str(snap.result) != "playing":
		return true
	var unit: Dictionary = snap.squad[id]
	if unit.order != null:
		return false
	return int(unit.cell[0]) == int(cell[0]) and int(unit.cell[1]) == int(cell[1])


func _at(id: String, cell: Array) -> bool:
	var unit_cell: Array = _snap().squad[id].cell
	return int(unit_cell[0]) == int(cell[0]) and int(unit_cell[1]) == int(cell[1])


func _advance_to_tick(target: int) -> bool:
	# 快到目标步数时一帧只走一步，正好停在那一拍。
	while int(_snap().tick) < target:
		if str(_snap().result) != "playing":
			return false
		if target - int(_snap().tick) <= DEMO_SPEED:
			game.demo_speed = 1
		_pump_once()
	game.demo_speed = DEMO_SPEED
	return int(_snap().tick) >= target


func _wait_until(cond: Callable, max_ticks: int) -> bool:
	for i in max_ticks:
		if bool(cond.call()):
			return true
		_pump_once()
	return bool(cond.call())


func _pump_once() -> void:
	game.pump(STEP)


func _snap() -> Dictionary:
	return game.sim.snapshot()


func _door_state(kind: String) -> String:
	for door in _snap().doors:
		if str(door.kind) == kind:
			return str(door.state)
	return ""


# ---------- 截图 ----------

func _capture(name: String) -> bool:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	if image == null:
		printerr("没取到画面")
		return false
	var err: int = image.save_png(out_dir.path_join(name))
	if err != OK:
		printerr("存图失败：%s %d" % [name, err])
		return false
	return true
