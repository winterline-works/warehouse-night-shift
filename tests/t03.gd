extends RefCounted

# T03 五格处跑与蹲的差别、三种步声的半径边界、声源更新和查看计时。

var Sim = null
var checker = null


func _init(sim_script, common) -> void:
	Sim = sim_script
	checker = common


func check() -> int:
	checker.section("T03 五格处跑与蹲")
	_run_and_crouch()
	checker.section("T03 半径边界")
	_radius_edges()
	checker.section("T03 声源被占、换声源和等待中重听")
	_sound_updates()
	checker.section("T03 完整查看计时")
	_inspect_cycle()
	_home_facing()
	_sight_turn_facing()
	_return_detour()
	_return_blocked()
	checker.section("T03 一步出去又回来不发声")
	_same_step_return_silent()
	checker.section("T03 查看声源不能出地图")
	_bad_sound_point()
	checker.section("T03 查看不能迈进关着的门")
	_inspect_door_block()
	checker.section("T03 站在六格线上追击")
	_chase_circle_edge()
	return checker.finish("T03")


func _enemy(s, index: int) -> Dictionary:
	return s.guard(index)


func _run_and_crouch() -> void:
	# 跑：第 1 步就出声，a 当步转查看；蹲：一路安静，a 一直巡逻。
	var s = Sim.new(20261229)
	var run_result: Dictionary = s.run_order("lead", {"run": [[5, 5], [15, 5]]}, 10)
	checker.truth("T03 跑步下令被收", run_result.ok)
	checker.check("T03 跑十步后队长位置", s.snapshot().squad.lead.pos, [6.0, 5.0])
	checker.check("跑过后敌人状态", _enemy(s, 0).state, "查看")

	var t = Sim.new(20261229)
	var crouch_result: Dictionary = t.run_order("lead", {"crouch": [[5, 5], [15, 5]]}, 10)
	checker.truth("T03 蹲行下令被收", crouch_result.ok)
	checker.check("T03 蹲十步后队长位置", t.snapshot().squad.lead.pos, [5.25, 5])
	checker.check("蹲过后敌人状态", _enemy(t, 0).state, "巡逻")

	# 分开跑，逐步读数：跑一步看一步，蹲到终点都不惊动 a。
	var r = Sim.new(20261229)
	r.run_order("lead", {"run": [[5, 5], [15, 5]]}, 0)
	var run_states: Array = []
	var crouch_states: Array = []
	for i in 10:
		r.advance(1)
		run_states.append(_enemy(r, 0).state)
	checker.check("T03 跑十步每步都查看", run_states,
		["查看", "查看", "查看", "查看", "查看", "查看", "查看", "查看", "查看", "查看"])

	var c = Sim.new(20261229)
	c.run_order("lead", {"crouch": [[5, 5], [15, 5]]}, 0)
	for i in 10:
		c.advance(1)
		crouch_states.append(_enemy(c, 0).state)
	checker.check("T03 蹲十步每步都巡逻", crouch_states,
		["巡逻", "巡逻", "巡逻", "巡逻", "巡逻", "巡逻", "巡逻", "巡逻", "巡逻", "巡逻"])
	# 蹲到 [15,5] 一共 400 步，中途每一步 a 都得是巡逻，不能转走又转回来。
	var all_patrol := true
	for i in range(390):
		c.advance(1)
		if _enemy(c, 0).state != "巡逻":
			all_patrol = false
	checker.truth("T03 蹲满四百步每步都巡逻", all_patrol)
	checker.check("T03 蹲到终点队长位置", c.snapshot().squad.lead.pos, [15.0, 5.0])
	checker.check("T03 蹲满四百步敌人状态", _enemy(c, 0).state, "巡逻")
	checker.check("T03 蹲满四百步敌人位置", _enemy(c, 0).pos, [5.0, 10.0])

	# 跑的第 1 步就切查看：队长在 [5.1,5]，a 还在原地。
	var first = Sim.new(20261229)
	_first_hears(first, [5, 5], {"run": [[5, 5], [15, 5]]})
	checker.check("T03 跑第一步队长位置", first.snapshot().squad.lead.pos, [5.1, 5])
	checker.check("T03 跑第一步敌人状态", _enemy(first, 0).state, "查看")
	checker.check("T03 跑第一步声源", _enemy(first, 0).sound_point, [5.1, 5])
	checker.check("T03 跑第一步计时", _enemy(first, 0).inspect_ticks, 0)


func _first_hears(s, place: Array, order: Dictionary) -> void:
	# 把队长放到该局起点，a 固定在 [5,10] 朝南，然后只走一步。
	var placed: Dictionary = s.load_layout({
		"squad": {"lead": {"pos": place}},
		"enemies": {"a": {"pos": [5, 10], "facing": "south"}},
	})
	checker.truth("T03 边界构造 %s" % str(place), placed.ok)
	if not placed.ok:
		return
	var issued: Dictionary = s.issue_order("lead", order)
	checker.truth("T03 边界下令 %s" % str(place), issued.ok)
	s.advance(1)


func _radius_edges() -> void:
	# 正好 6、3、1 格都听得见；各多 0.01 格就听不见。
	var heard_cases: Array = [
		{"gait": "run", "start": [5, 4.1], "end": [5, 4], "label": "跑六格"},
		{"gait": "walk", "start": [5, 6.95], "end": [5, 7], "label": "走三格"},
		{"gait": "crouch", "start": [5, 8.975], "end": [5, 9], "label": "蹲一格"},
	]
	var quiet_cases: Array = [
		{"gait": "run", "start": [5, 4.09], "end": [5, 3.99], "label": "跑六格多零点零一"},
		{"gait": "walk", "start": [5, 6.94], "end": [5, 6.99], "label": "走三格多零点零一"},
		{"gait": "crouch", "start": [5, 8.965], "end": [5, 8.99], "label": "蹲一格多零点零一"},
	]
	for case in heard_cases:
		var s = Sim.new(20261229)
		_first_hears(s, case.start, {case.gait: [case.start, case.end]})
		checker.check("T03 %s 后队长位置" % case.label, s.snapshot().squad.lead.pos, case.end)
		checker.check("T03 %s 听见" % case.label, _enemy(s, 0).state, "查看")
		checker.check("T03 %s 声源" % case.label, _enemy(s, 0).sound_point, case.end)
	for case in quiet_cases:
		var s = Sim.new(20261229)
		_first_hears(s, case.start, {case.gait: [case.start, case.end]})
		checker.check("T03 %s 后队长位置" % case.label, s.snapshot().squad.lead.pos, case.end)
		checker.check("T03 %s 没听见" % case.label, _enemy(s, 0).state, "巡逻")
		checker.check("T03 %s 没有声源" % case.label, _enemy(s, 0).sound_point, null)


func _sound_updates() -> void:
	# 队长跑一步就停在 a 隔壁的格子里，a 进不去也数不到查看计时。
	var blocked = Sim.new(20261229)
	blocked.run_order("lead", {"run": [[5, 5], [5.1, 5]]}, 1)
	checker.check("T03 停步后敌人状态", _enemy(blocked, 0).state, "查看")
	blocked.advance(300)
	var blocked_enemy: Dictionary = _enemy(blocked, 0)
	checker.check("T03 声源格被占后还在查看", blocked_enemy.state, "查看")
	checker.check("T03 声源格被占后计时为零", blocked_enemy.inspect_ticks, 0)
	checker.truth("T03 进不了队长所在格",
		blocked_enemy.cell != blocked.snapshot().squad.lead.cell)
	checker.check("T03 只看不出手 本人发数", blocked_enemy.shots_fired, 0)
	checker.check("T03 只看不出手 全局发数", blocked.snapshot().shots_fired, 0)

	# a 已经在别处看了 100 步，新声音一响就换点清零。
	var moving = Sim.new(20261229)
	var placed: Dictionary = moving.load_layout({
		"enemies": {"a": {"pos": [5, 9], "facing": "south", "state": "查看",
			"sound_point": [5, 9], "inspect_ticks": 100, "route": [[5, 10]],
			"anchor": [5, 10]}},
	})
	checker.truth("T03 换声源构造", placed.ok)
	if placed.ok:
		moving.issue_order("lead", {"run": [[5, 5], [5.1, 5]]})
		moving.advance(1)
		var moved_enemy: Dictionary = _enemy(moving, 0)
		checker.check("T03 换声源后状态", moved_enemy.state, "查看")
		checker.check("T03 换声源后声源", moved_enemy.sound_point, [5.1, 5])
		checker.check("T03 换声源后计时清零", moved_enemy.inspect_ticks, 0)

	# 正在丢目标返回里等着，新声音把它拉去查看，丢目标的账一起清掉。
	var listening = Sim.new(20261229)
	var placed_back: Dictionary = listening.load_layout({
		"enemies": {"a": {"pos": [5, 10], "facing": "south", "state": "返回",
			"lost_elapsed": 300, "search_ticks": 60,
			"last_seen": [5, 9], "lost_pos": [5, 9]}},
	})
	checker.truth("T03 返回中重听构造", placed_back.ok)
	if placed_back.ok:
		listening.issue_order("lead", {"run": [[5, 5], [5.1, 5]]})
		listening.advance(1)
		var heard_enemy: Dictionary = _enemy(listening, 0)
		checker.check("T03 返回中重听转查看", heard_enemy.state, "查看")
		checker.check("T03 返回中重听声源", heard_enemy.sound_point, [5.1, 5])
		checker.check("T03 返回中重听计时清零", heard_enemy.inspect_ticks, 0)
		checker.check("T03 返回中重听丢失计时清零", heard_enemy.lost_elapsed, 0)
		checker.check("T03 返回中重听搜寻计时清零", heard_enemy.search_ticks, 0)
		checker.check("T03 返回中重听清空最后所见", heard_enemy.last_seen, null)
		checker.check("T03 返回中重听清空丢失点", heard_enemy.lost_pos, null)


func _inspect_cycle() -> void:
	# 一步一步走完 611 步：到声源、数满 360、走回岗位。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({"squad": {"lead": {"pos": [5, 5.1]}}})
	checker.truth("T03 计时构造", placed.ok)
	if not placed.ok:
		return
	s.issue_order("lead", {"run": [[5, 5.1], [5, 5]]})
	s.advance(1)
	checker.check("T03 第 1 步队长到位", s.snapshot().squad.lead.pos, [5, 5])
	checker.check("T03 第 1 步敌人转查看", _enemy(s, 0).state, "查看")
	checker.check("T03 第 1 步声源", _enemy(s, 0).sound_point, [5, 5])
	s.issue_order("lead", {"crouch": [[5, 5], [7, 5]]})

	var state_log: Array = []
	var shots_log: Array = []
	var keep_north_facing := true
	for tick in range(2, 612):
		s.advance(1)
		var enemy: Dictionary = _enemy(s, 0)
		shots_log.append(int(enemy.shots_fired))
		if tick <= 561 and enemy.facing != "south":
			keep_north_facing = false
		if tick == 201:
			checker.check("T03 第 201 步刚到声源", enemy.pos, [5, 5])
			checker.check("T03 第 201 步计时为零", enemy.inspect_ticks, 0)
			checker.check("T03 第 201 步还在查看", enemy.state, "查看")
		elif tick == 202:
			checker.check("T03 第 202 步计时为一", enemy.inspect_ticks, 1)
		elif tick == 560:
			checker.check("T03 第 560 步计时三百五十九", enemy.inspect_ticks, 359)
			checker.check("T03 第 560 步还在查看", enemy.state, "查看")
		elif tick == 561:
			checker.check("T03 第 561 步转返回", enemy.state, "返回")
			checker.check("T03 第 561 步计时清零", enemy.inspect_ticks, 0)
		elif tick == 562:
			checker.check("T03 第 562 步开始回程", enemy.state, "返回")
			checker.check("T03 第 562 步声源清空", enemy.sound_point, null)
		elif tick == 611:
			checker.check("T03 第 611 步走回岗位", enemy.pos, [5, 10])
			checker.check("T03 第 611 步转巡逻", enemy.state, "巡逻")
			# 站岗的一回到岗位就照原朝向站好，不留着走回来时的朝向。
			checker.check("T03 第 611 步朝向回原样", enemy.facing, "south")
		state_log.append(enemy.state)

	checker.check("T03 第 2 到 560 步一直是查看",
		_blocks_are(state_log, 0, 558, "查看"), true)
	checker.truth("T03 第 2 到 561 步一直朝南", keep_north_facing)
	checker.check("T03 第 561 到 610 步一直是返回",
		_blocks_are(state_log, 559, 608, "返回"), true)
	checker.check("T03 全段零开火", shots_log.max(), 0)
	checker.check("T03 全段零开火总数", s.snapshot().shots_fired, 0)
	checker.check("T03 全段队长满血", s.snapshot().squad.lead.hp, 100)


func _home_facing() -> void:
	# 站岗的回去以后照原朝向站好，不留着走回来时的朝向。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {"lead": {"pos": [5, 5]}},
		"enemies": {"a": {"pos": [5, 9], "facing": "east", "state": "查看",
			"route": [[5, 10]], "route_index": 0, "anchor": [5, 10],
			"sound_point": [5, 9], "inspect_ticks": 359}},
	})
	checker.truth("T03 回岗朝向局面", placed.ok)
	if not placed.ok:
		return
	s.advance(1)
	checker.check("T03 数满三百六十步转返回", _enemy(s, 0).state, "返回")
	checker.check("T03 回岗路上还没转向", _enemy(s, 0).facing, "east")
	s.advance(30)
	checker.check("T03 走回岗位", _enemy(s, 0).pos, [5, 10])
	checker.check("T03 回岗后转巡逻", _enemy(s, 0).state, "巡逻")
	checker.check("T03 回岗后朝向恢复原样", _enemy(s, 0).facing, "east")


func _sight_turn_facing() -> void:
	# 单点守卫朝南，队长落在它的 45 度边界上（横竖各一格）。
	# 判断时不先转向，看见以后追击更新阶段才转身；平手优先水平，所以转东。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {"lead": {"pos": [13, 6]}},
		"enemies": {"a": {"pos": [12, 5], "facing": "south",
			"route": [[12, 5]], "route_index": 0, "anchor": [12, 5]}},
	})
	checker.truth("T03 看见转向局面", placed.ok)
	if not placed.ok:
		return
	s.advance(1)
	checker.check("T03 边界上看见队长", _enemy(s, 0).target, "lead")
	checker.check("T03 看见当步计数为一", _enemy(s, 0).aim_ticks, 1)
	checker.check("T03 看见后进追击", _enemy(s, 0).state, "追击")
	checker.check("T03 平手优先水平转东", _enemy(s, 0).facing, "east")


func _return_detour() -> void:
	# 回岗路上有倒下的人挡着，能绕就绕过去，到岗后照样等满 600 步才切巡逻。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {
			"lead": {"pos": [25, 16]},
			"medic": {"pos": [24, 16]},
			"engineer": {"pos": [8, 4], "down": true},
		},
		"enemies": {"a": {"pos": [3, 4], "facing": "south", "state": "返回",
			"route": [[14, 4]], "route_index": 0, "anchor": [14, 4],
			"lost_elapsed": 100, "search_ticks": 60,
			"last_seen": [3, 4], "lost_pos": [3, 4]}},
	})
	checker.truth("T03 绕开挡路人局面", placed.ok)
	if not placed.ok:
		return
	var last: Array = s.guard(0).pos
	var max_hop := 0.0
	var arrival := -1
	var states_ok := true
	for index in range(1, 501):
		s.advance(1)
		var enemy: Dictionary = s.guard(0)
		max_hop = maxf(max_hop, _gap(last, enemy.pos))
		last = enemy.pos
		if arrival < 0 and _gap(enemy.pos, [14, 4]) <= 0.0001:
			arrival = index
		if index < 500 and enemy.state != "返回":
			states_ok = false
		if index == 500:
			checker.check("T03 第五百步切回巡逻", enemy.state, "巡逻")
			checker.check("T03 第五百步站在岗位上", enemy.pos, [14, 4])
			checker.check("T03 绕回岗位后朝向照原样", enemy.facing, "south")
	checker.check("T03 绕路单步不超过十分之一", max_hop <= 0.1 + 0.0001, true)
	checker.check("T03 绕路时一直守到满六百步", states_ok, true)
	checker.truth("T03 绕路也能按时回到岗位", arrival > 0 and arrival <= 200)


func _return_blocked() -> void:
	# 通道被倒下的人堵死：不许穿人，停在旁边最近的可达空格等，状态还是返回。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {"engineer": {"pos": [21, 12], "down": true}},
		"enemies": {"g": {"pos": [20, 12], "facing": "east", "state": "返回",
			"route": [[25, 12]], "route_index": 0, "anchor": [25, 12],
			"lost_elapsed": 100, "search_ticks": 60,
			"last_seen": [20, 12], "lost_pos": [20, 12]}},
	})
	checker.truth("T03 通道堵死局面", placed.ok)
	if not placed.ok:
		return
	s.advance(200)
	var waited: Dictionary = s.guard(6)
	checker.check("T03 堵死时仍在返回", waited.state, "返回")
	checker.check("T03 堵死时停在最近的可达空格", waited.pos, [20, 12])
	checker.check("T03 堵死时计时照走", waited.lost_elapsed, 300)
	checker.check("T03 堵死时没穿人", waited.cell, [20, 12])
	s.advance(300)
	checker.check("T03 满六百步也还没让开", s.guard(6).state, "返回")


func _gap(a: Array, b: Array) -> float:
	# 自己算两点直线距离，不借被测规则层的测距函数当标准答案。
	var dx := float(a[0]) - float(b[0])
	var dy := float(a[1]) - float(b[1])
	return sqrt(dx * dx + dy * dy)


func _blocks_are(states: Array, from: int, to: int, wanted: String) -> bool:
	# state_log 的第 0 项是第 2 步。
	for i in range(from, to + 1):
		if states[i] != wanted:
			return false
	return true


func _same_step_return_silent() -> void:
	# 队长一步里先跑到 [4.95,5] 又折回 [5,5]：步前步后位置没变，就该安静。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"doors": [{"cell": [7, 15], "state": "open"}],
		"trapped": {
			"pos": [6, 5], "freed": true, "state": "following", "rescuer": "lead",
			"trail": [[6, 5], [5, 5]],
		},
	})
	checker.truth("T03 折返静音构造", placed.ok)
	if not placed.ok:
		return
	var issued: Dictionary = s.issue_order("lead", {"run": [[5, 5], [4.95, 5], [5, 5]]})
	checker.truth("T03 折返静音下令", issued.ok)
	s.advance(1)
	checker.check("T03 折返后队长回到原处", s.snapshot().squad.lead.pos, [5, 5])
	checker.check("T03 折返后背对的 a 还在巡逻", _enemy(s, 0).state, "巡逻")
	checker.check("T03 折返后 a 没有声源", _enemy(s, 0).sound_point, null)
	checker.check("T03 折返后 a 查看计时为零", _enemy(s, 0).inspect_ticks, 0)


func _bad_sound_point() -> void:
	# 查看的目标声源必须落在地图里，不能给地图外的坐标。
	var s = Sim.new(20261229)
	var before: Dictionary = s.snapshot()
	var res: Dictionary = s.load_layout({
		"enemies": {"a": {"state": "查看", "sound_point": [-2, 0]}},
	})
	checker.check("T03 地图外声源被拒", res.ok, false)
	checker.truth("T03 地图外声源带错误", res.errors.size() > 0)
	checker.check("T03 地图外声源后原局不变", s.snapshot(), before)


func _inspect_door_block() -> void:
	# 关着的普通门和锁着的门都算墙：查看时朝门边上的声源走，只能留在门外那格。
	var cases: Array = [
		{"label": "关着的 D", "pos": [12.0, 6.45], "route": [[12, 6]],
			"anchor": [12, 6], "sound": [12.0, 6.5], "cell": [12, 6]},
		{"label": "锁着的 L", "pos": [6.45, 15.0], "route": [[6, 15]],
			"anchor": [6, 15], "sound": [6.5, 15.0], "cell": [6, 15]},
	]
	for case in cases:
		var s = Sim.new(20261229)
		var placed: Dictionary = s.load_layout({
			"enemies": {"a": {"pos": case.pos, "route": case.route,
				"route_index": 0, "anchor": case.anchor, "state": "查看",
				"sound_point": case.sound}},
		})
		checker.truth("T03 %s 查看构造" % case.label, placed.ok)
		if not placed.ok:
			continue
		s.advance(10)
		var enemy: Dictionary = _enemy(s, 0)
		checker.check("T03 %s 留在门外那一格" % case.label, enemy.cell, case.cell)
		checker.check("T03 %s 没进门格" % case.label, enemy.cell != [12, 7] and enemy.cell != [7, 15], true)


func _chase_circle_edge() -> void:
	# 追击的敌人正好站在锚点六格线上，本步要往圈外走：
	# 应该沿这条线段截到圈上那个点，而不是把起点当成截断点原地卡死。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {"lead": {"pos": [10.996, 6.0]}},
		"enemies": {"a": {"pos": [11.0, 5.0], "facing": "south",
			"route": [[5, 5]], "route_index": 0, "anchor": [5, 5],
			"state": "追击", "target": "lead", "aim_ticks": 1}},
	})
	checker.truth("T03 六格线追击构造", placed.ok)
	if not placed.ok:
		return
	s.advance(1)
	var a: Dictionary = _enemy(s, 0)
	checker.check("T03 六格线追击截到圈上", a.pos, [10.999808, 5.047999])
	checker.check("T03 六格线追击离锚点正好六格", _gap(a.pos, [5, 5]), 6.0)
