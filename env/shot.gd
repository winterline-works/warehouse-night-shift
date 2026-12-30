extends SceneTree

# 截图小工具：把主场景放进一块固定大小的画面里，画几帧，存成 PNG 就退出。
# 输出目录从启动参数取，图只写纯文件名。开场板子、开局、暂停排了路线、五种敌人状态、
# 赢和输各一张；后五张都在关掉开场板子以后拍，赢输两张是摆到差一步再走一步结算出来的。

const SHOT_SIZE := Vector2i(1280, 720)

var game = null

const PAUSED_LAYOUT := {
	"paused": true,
	"squad": {
		"lead": {
			"pos": [5, 5], "flashlight": true,
			"order": {"walk": [[5, 5], [9, 5]]},
			"queue": [
				{"walk": [null, [12, 5]]},
				{"run": [null, [12, 4]]},
				{"crouch": [null, [9, 4]]},
			],
		},
		"medic": {
			"pos": [3, 5], "order": null,
			"queue": [
				{"walk": [null, [6, 4]]},
				{"walk": [null, [6, 6]]},
			],
		},
		"engineer": {
			"pos": [8, 5],
			"order": {"crouch": [[8, 5], [11, 5]]},
			"queue": [
				{"crouch": [null, [12, 6]]},
				{"open_door": [12, 7]},
				{"walk": [null, [10, 6]]},
				{"walk": [null, [8, 5]]},
			],
		},
	},
}

# 差一步就赢：被困的人已经站在撤离点上，走一步就结算。
const WIN_LAYOUT := {
	"squad": {"lead": {"pos": [5, 5], "flashlight": true}, "medic": {"pos": [3, 5]},
		"engineer": {"pos": [8, 5]}},
	"trapped": {"pos": [11, 14], "freed": true, "state": "stopped"},
}

# 差一步就输：三名队员都倒下了，走一步就结算。
const LOSE_LAYOUT := {
	"squad": {"lead": {"down": true}, "medic": {"down": true}, "engineer": {"down": true}},
}

const STATES_LAYOUT := {
	"squad": {
		"lead": {"pos": [5, 5], "flashlight": true},
		"medic": {"pos": [3, 5]},
		"engineer": {"pos": [8, 5], "down": true},
	},
	"trapped": {"pos": [3, 15], "freed": false},
	"enemies": {
		"a": {"pos": [12, 5], "state": "巡逻", "facing": "west",
			"route": [[12, 5]], "anchor": [12, 5], "route_index": 0},
		"b": {"pos": [11, 4], "state": "查看", "facing": "south",
			"sound_point": [11, 5], "inspect_ticks": 30,
			"route": [[11, 4]], "anchor": [11, 4], "route_index": 0},
		"c": {"pos": [10, 6], "state": "追击", "facing": "east",
			"target": "lead", "aim_ticks": 20,
			"route": [[10, 6]], "anchor": [10, 6], "route_index": 0},
		"d": {"pos": [12, 6], "state": "开火", "facing": "west",
			"target": "lead", "aim_ticks": 48, "fire_cooldown": 24,
			"route": [[12, 6]], "anchor": [12, 6], "route_index": 0},
		"e": {"pos": [11, 6], "state": "返回", "facing": "north",
			"route": [[11, 6]], "anchor": [11, 6], "route_index": 0},
		"f": {"pos": [20, 5], "state": "巡逻", "facing": "south",
			"route": [[20, 5]], "anchor": [20, 5], "route_index": 0},
		"g": {"pos": [24, 14], "state": "巡逻", "facing": "west",
			"route": [[24, 14]], "anchor": [24, 14], "route_index": 0},
		"h": {"pos": [21, 9], "state": "巡逻", "facing": "east",
			"route": [[21, 9]], "anchor": [21, 9], "route_index": 0},
	},
	"bullets": [{"pos": [7, 4.5], "vel": [0.2, 0.0]}],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("缺少输出目录")
		quit(2)
		return
	var out_dir: String = args[0]
	var scene = load("res://main.tscn")
	if scene == null:
		printerr("主场景没载起来")
		quit(2)
		return
	var viewport := SubViewport.new()
	viewport.size = SHOT_SIZE
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	game = scene.instantiate()
	viewport.add_child(game)
	# 进树那一帧会把按真实时钟推步重新打开，等它进树、过完这一帧再关，时间才真停住。
	# 关掉以后几帧里时间不动，摆出来的局面原样进图；要重画就调一次 pump(0)。
	await process_frame
	game.set_process(false)
	game.pump(0.0)
	# 开场板子还摆着的时候拍一张，然后点“开始”把它收起来。
	if not await _capture(viewport, out_dir, "help.png"):
		quit(2)
		return
	game._on_press(game.help_panel.center_of())
	game._on_release()
	game.pump(0.0)
	if not await _capture(viewport, out_dir, "start.png"):
		quit(2)
		return
	var sim = game.sim
	if not _apply(sim, PAUSED_LAYOUT):
		quit(2)
		return
	if not await _capture(viewport, out_dir, "paused.png"):
		quit(2)
		return
	if not _apply(sim, STATES_LAYOUT):
		quit(2)
		return
	if not await _capture(viewport, out_dir, "states.png"):
		quit(2)
		return
	# 赢：摆到差一步，走一步结算，结算板子自己弹出来。
	if not _apply(sim, WIN_LAYOUT) or not _step_once(sim):
		quit(2)
		return
	if not await _capture(viewport, out_dir, "win.png"):
		quit(2)
		return
	if not _apply(sim, LOSE_LAYOUT) or not _step_once(sim):
		quit(2)
		return
	if not await _capture(viewport, out_dir, "lose.png"):
		quit(2)
		return
	quit(0)


func _step_once(sim) -> bool:
	# 走一步让胜负落地，再让画面重画一次；时间不会再多走。
	if not sim.step():
		printerr("这一步没走成")
		return false
	game.pump(0.0)
	var snap: Dictionary = sim.snapshot()
	if str(snap.result) == "playing":
		printerr("走完一步还没分出胜负")
		return false
	return true


func _apply(sim, layout: Dictionary) -> bool:
	var res: Dictionary = sim.load_layout(layout)
	if not bool(res.get("ok", false)):
		printerr("摆局面失败：%s" % str(res.get("errors", [])))
		return false
	# 摆完局面让画面跟着重画一次，时间不往前走。
	game.pump(0.0)
	return true


func _capture(viewport: SubViewport, out_dir: String, name: String) -> bool:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	if image == null:
		printerr("没取到画面")
		return false
	var err: int = image.save_png(out_dir.path_join(name))
	if err != OK:
		printerr("存图失败：%d" % err)
		return false
	return true
