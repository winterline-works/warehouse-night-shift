extends RefCounted

# T04 隔墙的声音衰减：正好四格、连续两格墙、门开和关的对照。

var Sim = null
var checker = null


func _init(sim_script, common) -> void:
	Sim = sim_script
	checker = common


func check() -> int:
	checker.section("T04 隔一道墙正好四格")
	_wall_and_hole()
	checker.section("T04 连续两格墙只算一道")
	_double_wall()
	checker.section("T04 门开和门的对照")
	_door_cases()
	checker.section("T04 半格边界与墙角")
	_half_cell_scan()
	return checker.finish("T04")


func _room_layout(extra_cells: Dictionary) -> Dictionary:
	var layout: Dictionary = {
		"squad": {"lead": {"pos": [20, 1.1]}},
		"enemies": {"b": {"pos": [20, 5], "facing": "south"}},
	}
	if not extra_cells.is_empty():
		layout["cells"] = {"set": extra_cells}
	return layout


func _wall_and_hole() -> void:
	# 房间里跑一步，发声点 [20,1] 到 b 正好 4 格；隔 [20,3] 那道墙只传 3 格。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout(_room_layout({}))
	checker.truth("T04 隔墙构造", placed.ok)
	if not placed.ok:
		return
	s.issue_order("lead", {"run": [[20, 1.1], [20, 1]]})
	s.advance(1)
	checker.check("T04 隔墙后队长位置", s.snapshot().squad.lead.pos, [20, 1])
	checker.check("T04 隔墙听不见", s.guard(1).state, "巡逻")
	checker.check("T04 隔墙没有声源", s.guard(1).sound_point, null)

	# 拆掉 [20,3]，同样的四格就听得见，b 保持听见前的朝向。
	var t = Sim.new(20261229)
	var opened: Dictionary = t.load_layout(_room_layout({"20,3": "."}))
	checker.truth("T04 拆墙构造", opened.ok)
	if not opened.ok:
		return
	t.issue_order("lead", {"run": [[20, 1.1], [20, 1]]})
	t.advance(1)
	checker.check("T04 拆墙后听见", t.guard(1).state, "查看")
	checker.check("T04 拆墙后朝向不变", t.guard(1).facing, "south")
	checker.check("T04 拆墙后声源", t.guard(1).sound_point, [20, 1])

	# 队长不挪窝，b 一直走到队长那一格的边上就过不去，计时一直是 0。
	t.advance(700)
	var b: Dictionary = t.guard(1)
	checker.check("T04 堵在队长格子边上", b.pos, [20, 1.5])
	checker.check("T04 堵住后还是查看", b.state, "查看")
	checker.check("T04 堵住后计时为零", b.inspect_ticks, 0)
	checker.check("T04 堵住后没有开火", b.shots_fired, 0)
	checker.check("T04 堵住后全局零开火", t.snapshot().shots_fired, 0)


func _double_wall() -> void:
	# [20,3] 和 [20,4] 连着两格墙，按一道算：6/2=3 够到 2.9 格。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"cells": {"set": {"20,4": "#"}},
		"squad": {"lead": {"pos": [20, 2]}},
		"enemies": {"b": {"pos": [20, 5], "facing": "south"}},
	})
	checker.truth("T04 两格墙构造", placed.ok)
	if not placed.ok:
		return
	s.issue_order("lead", {"run": [[20, 2], [20, 2.1]]})
	s.advance(1)
	checker.check("T04 两格墙后队长位置", s.snapshot().squad.lead.pos, [20, 2.1])
	checker.check("T04 两格墙只算一道", s.guard(1).state, "查看")
	checker.check("T04 两格墙后声源", s.guard(1).sound_point, [20, 2.1])


func _door_cases() -> void:
	# 普通门 D 在 [12,7]：关着算一道墙，开着不算。
	var closed_a: String = _door_step("a", [12, 9], "south", [[12, 5.1], [12, 5]],
		[{"cell": [12, 7], "state": "closed"}])
	checker.check("T04 关着的门挡住声音", closed_a, "巡逻")
	var open_a: String = _door_step("a", [12, 9], "south", [[12, 5.1], [12, 5]],
		[{"cell": [12, 7], "state": "open"}])
	checker.check("T04 开着的门不挡声音", open_a, "查看")

	# 锁门 L 在 [7,15]：锁着算一道墙，开锁以后不算。
	var locked_d: String = _door_step("d", [9, 15], "east", [[4.9, 15], [5, 15]],
		[{"cell": [7, 15], "state": "locked"}])
	checker.check("T04 锁着的门挡住声音", locked_d, "巡逻")
	var open_d: String = _door_step("d", [9, 15], "east", [[4.9, 15], [5, 15]],
		[{"cell": [7, 15], "state": "open"}])
	checker.check("T04 开锁后的门不挡声音", open_d, "查看")


func _door_step(enemy_id: String, enemy_pos: Array, facing: String,
		route: Array, doors: Array) -> String:
	# 把一名敌人摆到门另一边，队长跑一步发声，返回这名敌人当步的状态。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {"lead": {"pos": route[0]}},
		"enemies": {enemy_id: {"pos": enemy_pos, "facing": facing,
			"route": [enemy_pos], "anchor": enemy_pos, "route_index": 0}},
		"doors": doors,
	})
	checker.truth("T04 门构造 %s" % enemy_id, placed.ok)
	if not placed.ok:
		return ""
	var issued: Dictionary = s.issue_order("lead", {"run": route})
	checker.truth("T04 门下令 %s" % enemy_id, issued.ok)
	s.advance(1)
	var index: int = ["a", "b", "c", "d", "e", "f", "g", "h"].find(enemy_id)
	return str(s.guard(index).state)


func _half_cell_scan() -> void:
	# b 在 [x,5]，队长在 [x,1.1] 往北跑一步；[20,3] 的墙要算进半径衰减和视线上。
	# x 取 20 与 19.6：后者属于第 20 列，扫格子时不能因为下界取整就漏掉这一列。
	for facing in ["south", "north"]:
		for x in [20.0, 19.6]:
			var s = Sim.new(20261229)
			var placed: Dictionary = s.load_layout({
				"squad": {"lead": {"pos": [x, 1.1]}},
				"enemies": {"b": {"pos": [x, 5], "facing": facing}},
			})
			checker.truth("T04 半格构造 %s %s" % [str(x), facing], placed.ok)
			if not placed.ok:
				continue
			var issued: Dictionary = s.issue_order("lead", {"run": [[x, 1.1], [x, 1]]})
			checker.truth("T04 半格下令 %s %s" % [str(x), facing], issued.ok)
			s.advance(1)
			checker.check("T04 半格后队长位置 %s %s" % [str(x), facing],
				s.snapshot().squad.lead.pos, [x, 1])
			var b: Dictionary = s.guard(1)
			checker.check("T04 半格隔墙不看不听 %s %s" % [str(x), facing],
				[b.state, b.target, b.sound_point], ["巡逻", null, null])

	# 起终点贴着格边界：舍入后落进墙格的那一步不许走。
	for pair in [[[19.6, 2.45], [19.6, 2.55]], [[20, 2.4], [20, 4]]]:
		var m = Sim.new(20261229)
		var placed_m: Dictionary = m.load_layout({
			"squad": {"lead": {"pos": pair[0]}},
			"enemies": {"b": {"pos": [20, 5], "facing": "south"}},
		})
		checker.truth("T04 墙角构造 %s" % str(pair[0]), placed_m.ok)
		if not placed_m.ok:
			continue
		var run: Dictionary = m.issue_order("lead", {"run": [pair[0], pair[1]]})
		checker.truth("T04 墙角下令 %s" % str(pair[0]), run.ok)
		m.advance(1)
		checker.check("T04 墙角不进墙格 %s" % str(pair[0]),
			m.snapshot().squad.lead.pos, pair[0])

	# 子弹沿 19.6 这列向北，第 8 步才进 [20,3] 的墙里，消失不能早也不能晚。
	var b_sim = Sim.new(20261229)
	var placed_b: Dictionary = b_sim.load_layout({
		"bullets": [{"pos": [19.6, 5], "vel": [0, -0.2]}],
	})
	checker.truth("T04 子弹穿半格构造", placed_b.ok)
	if placed_b.ok:
		b_sim.advance(7)
		checker.check("T04 子弹第七步还在墙外", b_sim.snapshot().bullets,
			[{"pos": [19.6, 3.6], "vel": [0, -0.2]}])
		b_sim.advance(1)
		checker.check("T04 子弹第八步进墙消失", b_sim.snapshot().bullets, [])
