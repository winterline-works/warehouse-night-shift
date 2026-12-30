extends RefCounted

# T08 丢目标后回岗的 600 步，以及地图行数和非法构局。

var Sim = null
var checker = null


func _init(sim_script, common) -> void:
	Sim = sim_script
	checker = common


func check() -> int:
	checker.section("T08 丢目标后 600 步")
	_lost_return_walk()
	_lost_return_tail()
	_search_waits_for_window()
	checker.section("T08 两名回岗的敌人不叠格")
	_return_pair()
	checker.section("T08 地图行数与非法构局")
	_map_shape()
	_bad_layouts()
	_reopen_from_default()
	checker.section("T08 搜寻绕开路障")
	_search_detours()
	checker.section("T08 构局接口补验")
	_illegal_orders()
	_layout_rejects()
	_cooldown_layouts()
	_return_budget()
	_bullet_layouts()
	_door_rebuild()
	_failed_layout_keeps_state()
	_reopen_consistency()
	return checker.finish("T08")


func _gap(a: Array, b: Array) -> float:
	# 自己算两点直线距离，不借被测规则层的测距函数当标准答案。
	var dx := float(a[0]) - float(b[0])
	var dy := float(a[1]) - float(b[1])
	return sqrt(dx * dx + dy * dy)


func _return_pair() -> void:
	# 两名敌人在同一步都要回到同一格：先到的站住，后到的等在外面，不许叠在一起。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"enemies": {
			"a": {"pos": [11.48, 14], "state": "返回", "facing": "east",
				"route": [[12, 14]], "anchor": [12, 14], "route_index": 0},
			"b": {"pos": [12, 14.52], "state": "返回", "facing": "south",
				"route": [[12, 13]], "anchor": [12, 13], "route_index": 0},
		},
	})
	checker.truth("T08 两头回岗同格构造", placed.ok)
	if not placed.ok:
		return
	s.advance(1)
	var snap: Dictionary = s.snapshot()
	checker.check("T08 回岗先到的占住格子", snap.enemies[0].cell, [12, 14])
	checker.check("T08 回岗后到的让在外面", snap.enemies[1].cell, [12, 15])
	checker.truth("T08 回岗两头当步不叠格", snap.enemies[0].cell != snap.enemies[1].cell)
	var overlap := false
	for i in 20:
		s.advance(1)
		var pair: Dictionary = s.snapshot()
		if pair.enemies[0].cell == pair.enemies[1].cell:
			overlap = true
			break
	checker.truth("T08 回岗两头二十步内不叠格", not overlap)


func _map_shape() -> void:
	var s = Sim.new(20261229)
	var rows: Array = s.map_rows()
	checker.check("T08 map_rows 行数", rows.size(), 18)
	var all_width := true
	for row in rows:
		if typeof(row) != TYPE_STRING or String(row).length() != 28:
			all_width = false
			break
	checker.truth("T08 每行 28 个字符", all_width)


func _bad_layouts() -> void:
	var base = Sim.new(20261229)
	var before: Dictionary = base.snapshot()

	var res: Dictionary = base.load_layout({"map": [
		"############################"
	]})
	checker.check("T08 错行数", res.ok, false)
	checker.truth("T08 错行数带错误", res.errors.size() > 0)
	checker.check("T08 错行数后原局不变", base.snapshot(), before)

	var bad_width: Array = base.map_rows()
	bad_width[0] = "###########################"
	res = base.load_layout({"map": bad_width})
	checker.check("T08 错列数", res.ok, false)
	checker.truth("T08 错列数带错误", res.errors.size() > 0)
	checker.check("T08 错列数后原局不变", base.snapshot(), before)

	res = base.load_layout({"cells": {"set": {"20,3": "?"}}})
	checker.check("T08 未知字符", res.ok, false)
	checker.truth("T08 未知字符带错误", res.errors.size() > 0)
	checker.check("T08 未知字符后原局不变", base.snapshot(), before)

	res = base.load_layout({"squad": {"lead": {"pos": [0, 0]}}})
	checker.check("T08 队员进墙", res.ok, false)
	checker.truth("T08 队员进墙带错误", res.errors.size() > 0)
	checker.check("T08 队员进墙后原局不变", base.snapshot(), before)

	res = base.load_layout({"squad": {"medic": {"pos": [5, 10]}}})
	checker.check("T08 队员进敌格", res.ok, false)
	checker.truth("T08 队员进敌格带错误", res.errors.size() > 0)
	checker.check("T08 队员进敌格后原局不变", base.snapshot(), before)

	res = base.load_layout({"enemies": {"a": {"lost_elapsed": 600}}})
	checker.check("T08 计时越界", res.ok, false)
	checker.truth("T08 计时越界带错误", res.errors.size() > 0)
	checker.check("T08 计时越界后原局不变", base.snapshot(), before)

	# 停着的自己人重格、格子越界、扶人次数越界、被困者状态乱填，都得拒。
	res = base.load_layout({"squad": {"medic": {"pos": [5, 5]}}})
	checker.check("T08 队员之间重格", res.ok, false)
	checker.truth("T08 队员之间重格带错误", res.errors.size() > 0)
	checker.check("T08 队员之间重格后原局不变", base.snapshot(), before)

	res = base.load_layout({"cells": {"set": {"28,3": "."}}})
	checker.check("T08 格子横坐标越界", res.ok, false)
	checker.truth("T08 格子横坐标越界带错误", res.errors.size() > 0)

	res = base.load_layout({"cells": {"set": {"3,-1": "."}}})
	checker.check("T08 格子纵坐标为负", res.ok, false)
	checker.truth("T08 格子纵坐标为负带错误", res.errors.size() > 0)

	res = base.load_layout({"squad": {"medic": {"revive_left": 3}}})
	checker.check("T08 扶人次数越界", res.ok, false)
	checker.truth("T08 扶人次数越界带错误", res.errors.size() > 0)

	res = base.load_layout({"trapped": {"freed": true, "state": "跟着"}})
	checker.check("T08 被困者状态乱填", res.ok, false)
	checker.truth("T08 被困者状态乱填带错误", res.errors.size() > 0)

	res = base.load_layout({"enemies": {"a": {"fire_cooldown": 5}}})
	checker.check("T08 不在开火却带着冷却", res.ok, false)
	checker.truth("T08 不在开火却带着冷却带错误", res.errors.size() > 0)
	var firing = Sim.new(20261229)
	checker.check("T08 开火带着冷却能过", firing.load_layout({
		"enemies": {"a": {"state": "开火", "target": "lead", "aim_ticks": 48,
			"fire_cooldown": 0}}
	}).ok, true)
	checker.check("T08 越界和乱填后原局不变", base.snapshot(), before)

	# 锁门还锁着，被困者却要跟着门另一边的队长：省略轨迹时连线走不通，构造要拒。
	res = base.load_layout({
		"trapped": {"pos": [6, 15], "freed": true, "state": "following", "rescuer": "lead"},
		"squad": {
			"lead": {"pos": [8, 15]},
			"engineer": {"pos": [3, 4]},
		},
	})
	checker.check("T08 无路的跟随轨迹被拒", res.ok, false)
	checker.truth("T08 无路跟随构局带错误", res.errors.size() > 0)
	checker.check("T08 无路跟随构局后原局不变", base.snapshot(), before)


func _reopen_from_default() -> void:
	# 构局是从默认局面重开一局，不接着上一局往下走。
	var s = Sim.new(20261229)
	s.advance(5)
	s.set_paused(true)
	var placed: Dictionary = s.load_layout({"squad": {"engineer": {"pos": [12, 5]}}})
	checker.truth("T08 重开一局的构造", placed.ok)
	var snap: Dictionary = s.snapshot()
	checker.check("T08 重开后回到第零步", snap.tick, 0)
	checker.check("T08 重开后取消暂停", snap.paused, false)
	checker.check("T08 重开后局号归一", snap.game_index, 1)
	checker.check("T08 重开后队长回出生点", snap.squad.lead.pos, [5, 5])
	checker.check("T08 重开后门回默认", [snap.doors[0].state, snap.doors[1].state],
		["closed", "locked"])

	# 回程预算按眼下的门算：锁门挡住就没路可走，构造得拒；开锁以后同一条能过。
	var broken: Dictionary = {
		"enemies": {"e": {
			"pos": [4, 15], "facing": "east", "state": "返回",
			"route": [[8, 15]], "route_index": 0, "anchor": [8, 15],
			"lost_elapsed": 0, "search_ticks": 0,
			"last_seen": [4, 15], "lost_pos": [4, 15],
		}},
	}
	var locked: Dictionary = s.load_layout(broken)
	checker.truth("T08 锁门挡住的回程被拒",
		locked.ok == false and locked.errors.size() > 0)
	var unlocked_layout: Dictionary = broken.duplicate(true)
	unlocked_layout["doors"] = [{"cell": [7, 15], "state": "open"}]
	checker.truth("T08 开锁后同一条回程能过", s.load_layout(unlocked_layout).ok)


func _lost_one(pos: Array, route_index: int, elapsed: int) -> Dictionary:
	return {
		"enemies": {"h": {
			"pos": pos, "facing": "east", "state": "返回",
			"route": [[15, 9], [20, 9]], "route_index": route_index,
			"anchor": [15, 9] if route_index == 0 else [20, 9],
			"lost_elapsed": elapsed, "search_ticks": mini(60, elapsed),
			"last_seen": [18.5, 9], "lost_pos": [17, 9],
		}},
	}


func _lost_return_walk() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout(_lost_one([17, 9], 0, 0))
	checker.truth("T08 刚丢失第零步构造", placed.ok)
	if not placed.ok:
		return

	var last_pos: Array = [17.0, 9.0]
	var no_jump := true
	var search_ok := true
	var wait_ok := true
	for index in range(1, 602):
		s.advance(1)
		var h: Dictionary = s.guard(7)
		var pos: Array = h.pos
		var step_x := float(pos[0]) - float(last_pos[0])
		var step_y := float(pos[1]) - float(last_pos[1])
		if sqrt(step_x * step_x + step_y * step_y) > 0.1 + 0.0001:
			no_jump = false
		last_pos = pos.duplicate()
		var x: float = float(pos[0])
		if index <= 60:
			if absf(x - (17.0 + 0.025 * index)) > 0.0001:
				search_ok = false
			if int(h.lost_elapsed) != index or int(h.search_ticks) != index:
				search_ok = false
			if index == 60:
				checker.check("T08 第六十步搜到十八点五", h.pos, [18.5, 9])
		elif index <= 94:
			if absf(x - (18.5 - 0.1 * (index - 60))) > 0.0001:
				search_ok = false
			if int(h.lost_elapsed) != index or int(h.search_ticks) != 60:
				search_ok = false
		elif index == 95:
			checker.check("T08 第九十五步回到锚点", h.pos, [15, 9])
			checker.check("T08 第九十五步还是返回", h.state, "返回")
			checker.check("T08 第九十五步计时", [h.lost_elapsed, h.search_ticks], [95, 60])
		elif index <= 599:
			if absf(float(h.pos[0]) - 15.0) > 0.0001 or absf(float(h.pos[1]) - 9.0) > 0.0001 \
					or h.state != "返回" or int(h.lost_elapsed) != index \
					or int(h.search_ticks) != 60:
				wait_ok = false
		elif index == 600:
			checker.check("T08 第六百步原地切巡逻", h.state, "巡逻")
			checker.check("T08 第六百步还在锚点上", h.pos, [15, 9])
			checker.check("T08 第六百步丢失计时清零", h.lost_elapsed, 0)
			checker.check("T08 第六百步搜寻计时清零", h.search_ticks, 0)
			checker.check("T08 第六百步最后所见清空", h.last_seen, null)
			checker.check("T08 第六百步丢失点清空", h.lost_pos, null)
		elif index == 601:
			checker.check("T08 第六百零一步才沿路线走", h.pos, [15 + 1.0 / 150.0, 9])
			checker.check("T08 第六百零一步还在巡逻", h.state, "巡逻")
	checker.truth("T08 搜寻头六十步和回程三十五步", search_ok)
	checker.truth("T08 回岗后一直等到第五百九十九步", wait_ok)
	checker.truth("T08 全程没有瞬移", no_jump)


func _lost_return_tail() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"enemies": {"h": {
			"pos": [20, 9], "facing": "east", "state": "返回",
			"route": [[15, 9], [20, 9]], "route_index": 1, "anchor": [20, 9],
			"lost_elapsed": 597, "search_ticks": 60,
			"last_seen": [19, 9], "lost_pos": [18, 9],
		}},
	})
	checker.truth("T08 第五百九十七步构造", placed.ok)
	var states: Array = []
	for index in range(3):
		s.advance(1)
		var h: Dictionary = s.guard(7)
		states.append(h.state)
		if index == 0:
			checker.check("T08 第五百九十八步还在返回", h.lost_elapsed, 598)
		if index == 1:
			checker.check("T08 第五百九十九步还在返回", h.lost_elapsed, 599)
	checker.check("T08 三步依次返回返回巡逻", states, ["返回", "返回", "巡逻"])

	# 只剩三步却要走四十步的回程，构造得当场拒绝。
	var before: Dictionary = s.snapshot()
	var late: Dictionary = s.load_layout({
		"enemies": {"h": {
			"pos": [16, 9], "facing": "east", "state": "返回",
			"route": [[15, 9], [20, 9]], "route_index": 1, "anchor": [20, 9],
			"lost_elapsed": 597, "search_ticks": 60,
			"last_seen": [19, 9], "lost_pos": [18, 9],
		}},
	})
	checker.truth("T08 走不完的回程被拒", late.ok == false and late.errors.size() > 0)
	checker.check("T08 走不完的回程不改动当前局", s.snapshot(), before)


func _illegal_orders() -> void:
	# 当前指令或队列不是合法指令时，构局要拒绝，原局连同步数一起原样保留。
	var s = Sim.new(20261229)
	s.advance(8)
	var before: Dictionary = s.snapshot()
	var cases: Array = [
		{"label": "指令类型 42", "field": "order", "value": 42},
		{"label": "指令类型 false", "field": "order", "value": false},
		{"label": "指令键不是字符串", "field": "order", "value": {8: true}},
		{"label": "指令键不认识", "field": "order", "value": {"fly": 1}},
		{"label": "队列项键不是字符串", "field": "queue", "value": [{8: true}]},
		{"label": "队列项不是字典", "field": "queue", "value": ["bad"]},
	]
	for case in cases:
		var patch: Dictionary = {"squad": {"lead": {case.field: case.value}}}
		var res: Dictionary = s.load_layout(patch)
		checker.check("T08 %s 被拒" % case.label, res.ok, false)
		checker.truth("T08 %s 带错误" % case.label, res.errors.size() > 0)
		checker.check("T08 %s 后原局不变" % case.label, s.snapshot(), before)
		checker.check("T08 %s 后步数还是八" % case.label, s.snapshot().tick, 8)


func _layout_rejects() -> void:
	# 各种非法覆盖都要在第 0 步被拒，原局不动。
	var s = Sim.new(20261229)
	var before: Dictionary = s.snapshot()
	var rejects: Array = [
		{"label": "两个敌人同格", "layout": {"enemies": {"a": {"pos": [20, 5]}}}},
		{"label": "队员站在锁门上", "layout": {"squad": {"lead": {"pos": [7, 15]}}}},
		{"label": "被困者站在关门上", "layout": {"trapped": {"pos": [12, 7]}}},
		{"label": "敌人站在关门上", "layout": {"enemies": {"b": {"pos": [12, 7]}}}},
		{"label": "敌人表是空数组", "layout": {"enemies": []}},
		{"label": "敌人表是整数", "layout": {"enemies": 123}},
		{"label": "动作进度为负", "layout": {"squad": {"lead": {"order_progress": -5}}}},
		{"label": "返回缺坐标", "layout": {"enemies": {"h": {
			"state": "返回", "lost_elapsed": 100, "search_ticks": 0}}}},
		{"label": "子弹在地图外", "layout": {"bullets": [{"pos": [-8, 5], "vel": [0.2, 0]}]}},
		{"label": "路线不是整数格", "layout": {"enemies": {"b": {
			"route": [[20.99, 5]], "anchor": [20, 5]}}}},
		{"label": "跟随轨迹只有一点", "layout": {"trapped": {"freed": true,
			"state": "following", "rescuer": "lead", "trail": [[8, 8]]}}},
		{"label": "门坐标带小数", "layout": {"doors": [{"cell": [12.8, 7.1], "state": "open"}]}},
	]
	for case in rejects:
		var res: Dictionary = s.load_layout(case.layout)
		checker.check("T08 %s 被拒" % case.label, res.ok, false)
		checker.truth("T08 %s 带错误" % case.label, res.errors.size() > 0)
		checker.check("T08 %s 后原局不变" % case.label, s.snapshot(), before)

	# 走着的队长经过停着的医护同格不算重格，可以构局。
	var crossing: Dictionary = s.load_layout({"squad": {
		"lead": {"pos": [5.55, 5], "order": {"walk": [[5, 5], [7, 5]]}},
		"medic": {"pos": [6, 5]},
	}})
	checker.check("T08 走着的队长经过停着的医护能构局", crossing.ok, true)


func _cooldown_layouts() -> void:
	# 开火时冷却是 0 到 47 都行，48 越界。
	var all_ok := true
	for cd in range(48):
		var s = Sim.new(20261229)
		var aim := 1 if cd == 47 else 48
		var res: Dictionary = s.load_layout({"enemies": {"h": {
			"state": "开火", "target": "lead", "aim_ticks": aim, "fire_cooldown": cd}}})
		if not res.ok:
			all_ok = false
		if cd == 0 or cd == 29 or cd == 30 or cd == 47:
			checker.check("T08 开火冷却 %d 能构局" % cd, res.ok, true)
	checker.truth("T08 开火冷却零到四十七都能构局", all_ok)
	var edge = Sim.new(20261229)
	var before: Dictionary = edge.snapshot()
	var too_big: Dictionary = edge.load_layout({"enemies": {"h": {
		"state": "开火", "target": "lead", "aim_ticks": 48, "fire_cooldown": 48}}})
	checker.check("T08 开火冷却 48 被拒", too_big.ok, false)
	checker.truth("T08 开火冷却 48 带错误", too_big.errors.size() > 0)
	checker.check("T08 开火冷却 48 后原局不变", edge.snapshot(), before)


func _return_budget() -> void:
	# 回程路直且空就按直线算，零点五一格六步走完，余六步能构局。
	var cases: Array = [
		{"label": "余六步够", "elapsed": 594, "pos": [15.51, 9], "ok": true},
		{"label": "近一点也够", "elapsed": 594, "pos": [15.49, 9], "ok": true},
		{"label": "余五步不够", "elapsed": 595, "pos": [15.51, 9], "ok": false},
	]
	for case in cases:
		var s = Sim.new(20261229)
		var res: Dictionary = s.load_layout({"enemies": {"h": {
			"pos": case.pos, "facing": "east", "state": "返回",
			"route": [[15, 9], [20, 9]], "route_index": 0, "anchor": [15, 9],
			"lost_elapsed": case.elapsed, "search_ticks": 60,
			"last_seen": [18, 9], "lost_pos": [17, 9]}}})
		checker.check("T08 %s" % case.label, res.ok, case.ok)
	var walk = Sim.new(20261229)
	var placed: Dictionary = walk.load_layout({"enemies": {"h": {
		"pos": [15.51, 9], "facing": "east", "state": "返回",
		"route": [[15, 9], [20, 9]], "route_index": 0, "anchor": [15, 9],
		"lost_elapsed": 585, "search_ticks": 60,
		"last_seen": [18, 9], "lost_pos": [17, 9]}}})
	checker.truth("T08 零点五一格余十五步能构局", placed.ok)
	if placed.ok:
		walk.advance(6)
		checker.check("T08 六步走回锚点", walk.guard(7).pos, [15, 9])


func _bullet_layouts() -> void:
	# 弹速只收模长零点二，多零点零零九也不行。
	var s = Sim.new(20261229)
	var before: Dictionary = s.snapshot()
	for speed in [0.191, 0.209]:
		var res: Dictionary = s.load_layout({"bullets": [{"pos": [8, 5], "vel": [speed, 0]}]})
		checker.check("T08 弹速 %s 被拒" % str(speed), res.ok, false)
		checker.truth("T08 弹速 %s 带错误" % str(speed), res.errors.size() > 0)
		checker.check("T08 弹速 %s 后原局不变" % str(speed), s.snapshot(), before)
	var good: Dictionary = s.load_layout({"bullets": [{"pos": [8, 5], "vel": [0.2, 0]}]})
	checker.check("T08 弹速零点二能构局", good.ok, true)

	# 子弹刚迈进墙格一点点，比浮点容差大，就该当步撞墙消失。
	var graze = Sim.new(20261229)
	var grazed: Dictionary = graze.load_layout({"bullets": [
		{"pos": [15.300000005, 5.0], "vel": [0.2, 0.0]}]})
	checker.truth("T08 刚进墙的子弹构造", grazed.ok)
	if grazed.ok:
		graze.advance(1)
		checker.check("T08 刚进墙的子弹当步消失", graze.snapshot().bullets.size(), 0)


func _door_rebuild() -> void:
	# 地图挪了 D、L，doors 跟着重建：D 关着、L 锁着，再套 doors 覆盖。
	var moved_cells: Dictionary = {"set": {
		"12,7": ".", "13,7": "D", "7,15": ".", "6,15": "L"}}
	var s = Sim.new(20261229)
	var moved: Dictionary = s.load_layout({"cells": moved_cells})
	checker.truth("T08 挪门的构局", moved.ok)
	if not moved.ok:
		return
	var snap: Dictionary = s.snapshot()
	checker.check("T08 普通门跟着新地图", snap.doors[0].cell, [13, 7])
	checker.check("T08 普通门开局关着", snap.doors[0].state, "closed")
	checker.check("T08 锁门跟着新地图", snap.doors[1].cell, [6, 15])
	checker.check("T08 锁门开局锁着", snap.doors[1].state, "locked")
	var opened: Dictionary = s.load_layout({"cells": moved_cells,
		"doors": [{"cell": [6, 15], "state": "open"}]})
	checker.truth("T08 新锁门可套覆盖", opened.ok)
	checker.check("T08 新锁门覆盖成开", s.snapshot().doors[1].state, "open")
	var stale: Dictionary = s.load_layout({"cells": moved_cells,
		"doors": [{"cell": [12, 7], "state": "open"}]})
	checker.check("T08 老门格不能再覆盖", stale.ok, false)


func _failed_layout_keeps_state() -> void:
	# 被拒的构局不能留下缓存；原来那一局往后走一百步要和没调用过一样。
	var layout_ok: Dictionary = {
		"doors": [{"cell": [7, 15], "state": "open"}],
		"enemies": {"g": {
			"pos": [4, 15], "facing": "east", "state": "返回",
			"route": [[8, 15]], "route_index": 0, "anchor": [8, 15],
			"lost_elapsed": 0, "search_ticks": 0,
			"last_seen": [5.5, 15], "lost_pos": [4, 15],
		}},
	}
	var base = Sim.new(20261229)
	checker.truth("T08 回程构局能开", base.load_layout(layout_ok).ok)
	var control = Sim.new(20261229)
	checker.truth("T08 对照组同布局", control.load_layout(layout_ok).ok)
	var bad: Dictionary = layout_ok.duplicate(true)
	bad.erase("doors")
	var refused: Dictionary = base.load_layout(bad)
	checker.check("T08 缺开锁的布局被拒", refused.ok, false)
	checker.truth("T08 缺开锁的布局带错误", refused.errors.size() > 0)
	checker.check("T08 被拒后快照一致", base.snapshot(), control.snapshot())
	var drift := false
	for i in 100:
		base.advance(1)
		control.advance(1)
		var a: Dictionary = base.guard(6)
		var b: Dictionary = control.guard(6)
		if float(a.pos[0]) != float(b.pos[0]) or float(a.pos[1]) != float(b.pos[1]) \
				or a.state != b.state or int(a.lost_elapsed) != int(b.lost_elapsed) \
				or int(a.search_ticks) != int(b.search_ticks):
			drift = true
			break
	checker.truth("T08 被拒后一百步轨迹一致", not drift)
	checker.check("T08 被拒后第一百步快照一致", base.snapshot(), control.snapshot())


func _reopen_consistency() -> void:
	# 新局的分位顺序不能受上一局的受阻记录影响。
	var layout: Dictionary = {"squad": {
		"lead": {"pos": [5.49, 5], "order": {"walk": [[5.49, 5], [5.51, 5]]}},
		"medic": {"pos": [5.51, 5], "order": {"walk": [[5.51, 5], [5.51, 5]]}},
	}}
	var fresh = Sim.new(20261229)
	checker.truth("T08 分位重开构造", fresh.load_layout(layout).ok)
	fresh.advance(1)
	var fresh_snap: Dictionary = fresh.snapshot()

	var dirty = Sim.new(20261229)
	var pre: Dictionary = dirty.load_layout({"squad": {"medic": {"pos": [5, 4]}}})
	checker.truth("T08 医护撞墙前构造", pre.ok)
	var ran: Dictionary = dirty.run_order("medic", {"run": [[5, 4], [5, 3]]}, 6)
	checker.truth("T08 医护撞墙下令被收", ran.ok)
	checker.check("T08 医护撞墙后卡在墙边", dirty.snapshot().squad.medic.pos, [5, 3.5])
	checker.truth("T08 分位重开第二局构造", dirty.load_layout(layout).ok)
	dirty.advance(1)
	var dirty_snap: Dictionary = dirty.snapshot()

	checker.check("T08 重开前后队长位置一致",
		fresh_snap.squad.lead.pos, dirty_snap.squad.lead.pos)
	checker.check("T08 重开前后医护位置一致",
		fresh_snap.squad.medic.pos, dirty_snap.squad.medic.pos)
	checker.check("T08 新局队长站中间", fresh_snap.squad.lead.pos, [5.51, 5])
	checker.check("T08 新局医护让到斜格", fresh_snap.squad.medic.pos, [6, 4])


func _search_waits_for_window() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"enemies": {"h": {
			"pos": [17, 9], "facing": "east", "state": "返回",
			"route": [[15, 9], [20, 9]], "route_index": 0, "anchor": [15, 9],
			"lost_elapsed": 0, "search_ticks": 0,
			"last_seen": [17.5, 9], "lost_pos": [17, 9],
		}},
	})
	checker.truth("T08 半步搜索构造", placed.ok)
	if not placed.ok:
		return
	for index in range(1, 62):
		s.advance(1)
		var h: Dictionary = s.guard(7)
		if index == 20:
			checker.check("T08 第二十步搜到目标点", h.pos, [17.5, 9])
			checker.check("T08 第二十步仍在搜寻", h.lost_elapsed, 20)
		elif index == 21:
			checker.check("T08 第二十一步留在目标点", h.pos, [17.5, 9])
			checker.check("T08 第二十一步还在返回", h.state, "返回")
		elif index == 45:
			checker.check("T08 第四十五步仍留在目标点", h.pos, [17.5, 9])
		elif index == 60:
			checker.check("T08 第六十步仍在目标点", h.pos, [17.5, 9])
			checker.check("T08 第六十步搜寻计数封顶", [h.lost_elapsed, h.search_ticks], [60, 60])
		elif index == 61:
			checker.check("T08 第六十一步才开始回岗", h.pos, [17.4, 9])


func _search_detours() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"enemies": {"g": {
			"pos": [12.49, 11.4], "facing": "west", "state": "返回",
			"route": [[12, 10]], "route_index": 0, "anchor": [12, 10],
			"lost_elapsed": 0, "search_ticks": 0,
			"last_seen": [13.2, 12], "lost_pos": [12, 10],
		}},
	})
	checker.truth("T08 绕障搜寻构造", placed.ok)
	if not placed.ok:
		return
	s.advance(1)
	var first: Dictionary = s.guard(6)
	checker.check("T08 绕障搜寻第一步走到可走的那段", first.pos,
		[12.4741866357284, 11.4193633031897])
	checker.check("T08 绕障搜寻第一步可站", s.legal_stop_cell(first.cell), true)
	checker.truth("T08 绕障搜寻不离开丢失点一点五格",
		_gap(first.pos, [12, 10]) <= 1.5 + 0.0001)
	s.advance(59)
	var sixtieth: Dictionary = s.guard(6)
	checker.check("T08 绕障搜寻被一点五格上限挡住", sixtieth.pos, first.pos)
	checker.check("T08 绕障搜寻第六十步仍在返回", sixtieth.state, "返回")
	checker.check("T08 绕障搜寻第六十步没有落进墙格", s.legal_stop_cell(sixtieth.cell), true)
	s.advance(1)
	var after: Dictionary = s.guard(6)
	checker.truth("T08 绕障搜寻第六十一步开始回岗",
		_gap(after.pos, [12, 10]) < _gap(sixtieth.pos, [12, 10]) - 0.05)
