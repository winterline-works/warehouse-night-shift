extends RefCounted

# T06 五局逐步跑：潜行救人、抢格与撤离点被占、正门全队倒下、被困者倒下、超时。

var Sim = null
var checker = null


func _init(sim_script, common) -> void:
	Sim = sim_script
	checker = common


func check() -> int:
	checker.section("T06 第一局 潜行救人")
	_first_game()
	checker.section("T06 第二局 抢格和撤离点被占")
	_second_game()
	checker.section("T06 第三局 直冲正门全队倒下")
	_third_game()
	checker.section("T06 第四局 被困者倒下")
	_fourth_game()
	checker.section("T06 第五局 超时")
	_fifth_game()
	return checker.finish("T06")


func _second_game() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"doors": [{"cell": [7, 15], "state": "open"}],
		"trapped": {
			"pos": [10, 14], "freed": true, "state": "following", "rescuer": "lead",
			"trail": [[10, 14], [11, 14], [11, 15]],
		},
		"squad": {
			"lead": {"pos": [11, 15]},
			"medic": {"pos": [10, 16]},
			"engineer": {"pos": [12, 16]},
		},
		# c 在 [10.5,14] 朝东巡逻，路线和锚点沿用默认，此刻正占着撤离格。
		"enemies": {"c": {"pos": [10.5, 14]}},
	})
	checker.truth("T06 第二局构造", placed.ok)
	checker.check("T06 第二局开局 c 占着撤离格", s.snapshot().enemies[2].cell, [11, 14])

	for id in ["lead", "medic", "engineer"]:
		var start: Array = s.snapshot().squad[id].pos
		var issued: Dictionary = s.issue_order(id, {"crouch": [start, [11, 16]]})
		checker.truth("T06 第二局 %s 蹲向撤离格旁接下" % id, issued.ok)

	var c_x_ok := true
	var p_held_ok := true
	var playing_ok := true
	var held_bad := 0

	for index in range(1, 152):
		var moved: int = s.advance(1)
		if moved != 1:
			checker.truth("T06 第二局第 %d 步没能推进" % index, false)
			return
		var snap: Dictionary = s.snapshot()
		var c: Dictionary = snap.enemies[2]
		if absf(float(c.pos[0]) - (10.5 + float(index) / 150.0)) > 0.0001:
			c_x_ok = false
		if index == 19:
			checker.check("T06 第二局第19步 P 到 10.475", snap.trapped.pos, [10.475, 14])
		if index == 20:
			checker.check("T06 第二局第20步 P 要进撤离格被挡", snap.trapped.pos, [10.475, 14])
		if index == 40:
			checker.check("T06 第二局第40步队长落在撤离格右侧", snap.squad.lead.pos, [11, 16])
			checker.check("T06 第二局第40步医护让到十五行", snap.squad.medic.pos, [11, 15])
			checker.check("T06 第二局第40步工兵回到原位", snap.squad.engineer.pos, [12, 16])
			checker.check("T06 第二局第40步队长满血", snap.squad.lead.hp, 100)
			checker.check("T06 第二局第40步医护满血", snap.squad.medic.hp, 100)
			checker.check("T06 第二局第40步工兵满血", snap.squad.engineer.hp, 100)
		if index >= 20 and index <= 150:
			if absf(float(snap.trapped.pos[0]) - 10.475) > 0.0001 \
					or absf(float(snap.trapped.pos[1]) - 14.0) > 0.0001:
				p_held_ok = false
				held_bad = index
			if snap.result != "playing":
				playing_ok = false
		if index == 149:
			checker.check("T06 第二局第149步末 c 还在撤离格", c.cell, [11, 14])
		if index == 150:
			checker.check("T06 第二局第150步 c 走到 11.5", c.pos, [11.5, 14.0])
			checker.check("T06 第二局第150步 c 让出撤离格", c.cell, [12, 14])

	checker.truth("T06 第二局 c 每步向东 1/150 格", c_x_ok)
	if not p_held_ok:
		checker.truth("T06 第二局 P 第一次没停住的步数 %d" % held_bad, false)
	checker.truth("T06 第二局第20至150步 P 一直停在原地", p_held_ok)
	checker.truth("T06 第二局第20至150步一直是 playing", playing_ok)

	var last: Dictionary = s.snapshot()
	checker.check("T06 第二局第151步 P 进撤离格", last.trapped.pos, [10.575, 14])
	checker.check("T06 第二局第151步 P 所在格", last.trapped.cell, [11, 14])
	checker.check("T06 第二局第151步判赢", last.result, "win")
	checker.check("T06 第二局第151步胜利没有失败原因", last.reason, "")
	checker.check("T06 第二局第151步步数", last.tick, 151)
	checker.check("T06 第二局 c 全程照旧巡逻", last.enemies[2].state, "巡逻")
	checker.check("T06 第二局 c 路线没被动过", last.enemies[2].route, [[9, 14], [15, 14]])
	checker.check("T06 第二局 c 锚点没被动过", last.enemies[2].anchor, [9, 14])
	checker.check("T06 第二局 P 的带路者一直是队长", last.trapped.rescuer, "lead")
	checker.check("T06 第二局全程零开枪", last.shots_fired, 0)
	var frozen: Dictionary = s.snapshot()
	var extra: int = s.advance(10)
	checker.check("T06 第二局结算后再推十步没有推进", extra, 0)
	checker.check("T06 第二局结算后再推十步快照不变", s.snapshot(), frozen)

	# 分位挑格：先看四邻最短路，再看直线距离，最后看从正北顺时针的角度。
	# 目标格的东边和南边都被停稳的人占着，挤不进去的工兵只能让到东南角那一格。
	var moved = Sim.new(20261229)
	var placed_shift: Dictionary = moved.load_layout({
		"trapped": {"pos": [2, 5]},
		"squad": {
			"lead": {"pos": [4, 4]},
			"medic": {"pos": [3, 4], "down": true},
			"engineer": {"pos": [2, 6]},
		},
	})
	checker.truth("T06 分位次序局面", placed_shift.ok)
	if placed_shift.ok:
		_order(moved, "lead", {"crouch": [[4, 4], [2, 4]]})
		_order(moved, "engineer", {"crouch": [[2, 6], [2, 4]]})
		moved.advance(80)
		var shifted: Dictionary = moved.snapshot()
		checker.check("T06 分位后队长占住原格", shifted.squad.lead.pos, [2.0, 4.0])
		checker.check("T06 分位让到东南角", shifted.squad.engineer.pos, [3, 5])
		checker.check("T06 分位不动停稳的医护", shifted.squad.medic.pos, [3, 4])
		checker.check("T06 分位不动没获救的被困者", shifted.trapped.pos, [2, 5])


# ---------- 公共的小工具 ----------

func _tick(s) -> int:
	return int(s.snapshot().tick)


func _advance_to(s, target: int) -> bool:
	var left: int = target - _tick(s)
	if left > 0:
		s.advance(left)
	return _tick(s) == target


var _gate_watch_note := ""


func _watch_outside(s, target: int) -> void:
	# 一步一查正门区以外的五名敌人：a、b、c、d、h 都不该被惊动，也不该开枪。
	while _tick(s) < target:
		if s.snapshot().result != "playing":
			break
		if s.advance(1) != 1:
			if _gate_watch_note == "":
				_gate_watch_note = "第 %d 步推不动" % (_tick(s) + 1)
			break
		if _gate_watch_note != "":
			continue
		var snap: Dictionary = s.snapshot()
		for i in [0, 1, 2, 3, 7]:
			var enemy: Dictionary = snap.enemies[i]
			if enemy.state != "巡逻" or enemy.target != null \
					or int(enemy.shots_fired) != 0:
				_gate_watch_note = "第 %d 步 %s 变成 %s" % [
					int(snap.tick), enemy.id, enemy.state]
				break


func _order(s, unit: String, order: Dictionary) -> void:
	var result: Dictionary = s.issue_order(unit, order)
	if not result.ok:
		checker.truth("T06 %s 下 %s 被拒：%s" % [unit, str(order), str(result.reason)], false)


var _quiet_note := ""


func _march_to(s, target: int) -> bool:
	# 走到第 target 步，每步都查八名敌人还在巡逻、没人开过枪。
	var now := _tick(s)
	while now < target:
		if s.advance(1) != 1:
			_quiet_note = "第 %d 步推不动" % (now + 1)
			return false
		now += 1
		var snap: Dictionary = s.snapshot()
		if int(snap.shots_fired) != 0:
			_quiet_note = "第 %d 步有人开枪" % now
			return false
		for enemy in snap.enemies:
			if enemy.state != "巡逻" or enemy.target != null:
				_quiet_note = "第 %d 步 %s 变成 %s" % [now, enemy.id, enemy.state]
				return false
	return true


func _step_where_is(s, unit: String, cell: Array) -> void:
	var snap: Dictionary = s.snapshot()
	checker.check("T06 第%d步 %s 在 %s" % [int(snap.tick), unit, str(cell)],
		snap.squad[unit].pos, [float(cell[0]), float(cell[1])])


func _first_game() -> void:
	var s = Sim.new(20261229)
	_quiet_note = ""

	_order(s, "engineer", {"walk": [[8, 5], [12, 5], [12, 6]]})
	_march_to(s, 100)
	_step_where_is(s, "engineer", [12, 6])
	_order(s, "engineer", {"open_door": [12, 7]})
	_march_to(s, 189)
	checker.check("T06 第一局第189步门还关着", s.snapshot().doors[0].state, "closed")
	_march_to(s, 190)
	checker.check("T06 第一局第190步门打开", s.snapshot().doors[0].state, "open")
	_order(s, "engineer", {"crouch": [[12, 6], [12, 9]]})
	_march_to(s, 310)
	_step_where_is(s, "engineer", [12, 9])
	_order(s, "engineer", {"crouch": [[12, 9], [10, 9], [9, 8]]})
	_march_to(s, 447)
	_step_where_is(s, "engineer", [9, 8])
	_order(s, "engineer", {"pull_breaker": true})
	_march_to(s, 566)
	checker.check("T06 第一局第566步应急灯还亮", s.snapshot().breaker_pulled, false)
	_march_to(s, 567)
	checker.check("T06 第一局第567步应急灯熄灭", s.snapshot().breaker_pulled, true)
	_order(s, "engineer", {"crouch": [[9, 8], [10, 9], [12, 9]]})
	_march_to(s, 704)
	_step_where_is(s, "engineer", [12, 9])
	_order(s, "engineer", {"crouch": [[12, 9], [12, 12], [8, 12]]})
	_march_to(s, 984)
	_step_where_is(s, "engineer", [8, 12])

	_march_to(s, 1800)
	var c: Dictionary = s.guard(2)
	checker.check("T06 第一局第1800步 c 回到左端", c.pos, [9, 14])
	checker.check("T06 第一局第1800步 c 还在巡逻", c.state, "巡逻")

	_order(s, "engineer", {"crouch": [[8, 12], [8, 15]]})
	_march_to(s, 1801)
	c = s.guard(2)
	checker.check("T06 第一局第1801步 c 往东迈出一步", c.pos, [9.0 + 1.0 / 150.0, 14])
	checker.check("T06 第一局第1801步 c 朝东", c.facing, "east")
	_march_to(s, 1920)
	_step_where_is(s, "engineer", [8, 15])
	_order(s, "engineer", {"unlock": [7, 15]})
	_march_to(s, 2099)
	checker.check("T06 第一局第2099步锁还锁着", s.snapshot().doors[1].state, "locked")
	_march_to(s, 2100)
	checker.check("T06 第一局第2100步锁打开", s.snapshot().doors[1].state, "open")
	_order(s, "engineer", {"crouch": [[8, 15], [4.5, 15]]})
	_march_to(s, 2240)
	var snap: Dictionary = s.snapshot()
	checker.check("T06 第一局第2240步被困者获救", snap.trapped.freed, true)
	checker.check("T06 第一局第2240步认工兵带路", snap.trapped.rescuer, "engineer")
	checker.check("T06 第一局第2240步被困者还没动", snap.trapped.pos, [3, 15])
	_march_to(s, 2245)
	checker.check("T06 第一局第2245步被困者跟到三格半", s.snapshot().trapped.pos, [3.5, 15])
	_order(s, "engineer", {"crouch": [[4.5, 15], [11, 15], [11, 14], [12, 14]]})
	_march_to(s, 2564)
	checker.check("T06 第一局第2564步还没判赢", s.snapshot().result, "playing")
	_march_to(s, 2565)
	snap = s.snapshot()
	checker.check("T06 第一局第2565步被困者还在十五行", snap.trapped.pos, [11, 14.5])
	checker.check("T06 第一局第2565步还没判赢", snap.result, "playing")
	_march_to(s, 2566)
	snap = s.snapshot()
	checker.check("T06 第一局第2566步被困者进撤离格", snap.trapped.pos, [11, 14.475])
	checker.check("T06 第一局第2566步工兵在旁", snap.squad.engineer.pos, [11.525, 14])
	checker.check("T06 第一局第2566步判赢", snap.result, "win")
	checker.check("T06 第一局第2566步没有失败原因", snap.reason, "")
	checker.check("T06 第一局第2566步步数", snap.tick, 2566)
	c = snap.enemies[2]
	checker.check("T06 第一局 c 的横坐标", c.pos[0], 9.0 + 766.0 / 150.0)
	checker.check("T06 第一局 c 朝东背对撤离者", c.facing, "east")
	checker.truth("T06 第一局全程没人被惊动 %s" % _quiet_note, _quiet_note == "")

	var before: Dictionary = s.snapshot()
	s.advance(10)
	checker.check("T06 第一局结算后再推十步不变", s.snapshot(), before)


func _third_game() -> void:
	# 全程逐步看着正门区以外的五名敌人，不只到最后才数枪。
	var s = Sim.new(20261229)
	_gate_watch_note = ""
	_order(s, "engineer", {"walk": [[8, 5], [12, 5], [12, 6]]})
	_order(s, "lead", {"walk": [[5, 5], [12, 5]]})
	_order(s, "medic", {"walk": [[3, 5], [11, 5]]})
	_watch_outside(s, 100)
	_order(s, "engineer", {"open_door": [12, 7]})
	_watch_outside(s, 189)
	checker.check("T06 第三局第189步普通门还关着", s.snapshot().doors[0].state, "closed")
	_watch_outside(s, 190)
	checker.check("T06 第三局第190步普通门打开", s.snapshot().doors[0].state, "open")
	_watch_outside(s, 940)
	_order(s, "engineer", {"crouch": [[12, 6], [12, 12], [19.5, 12]]})
	_order(s, "lead", {"crouch": [[12, 5], [12, 12], [18.5, 12]]})
	_order(s, "medic", {"crouch": [[11, 5], [12, 5], [12, 12], [17.5, 12]]})
	_watch_outside(s, 1465)
	checker.check("T06 第三局第1465步正门哨还没看见人", s.guard(5).target, null)
	_watch_outside(s, 1466)
	checker.check("T06 第三局第1466步正门哨看见工兵", s.guard(5).target, "engineer")
	_watch_outside(s, 1480)
	var snap: Dictionary = s.snapshot()
	checker.check("T06 第三局第1480步工兵在十九格半", snap.squad.engineer.pos, [19.5, 12.0])
	checker.check("T06 第三局第1480步队长在十八格半", snap.squad.lead.pos, [18.5, 12.0])
	checker.check("T06 第三局第1480步医护在十七格半", snap.squad.medic.pos, [17.5, 12])
	_order(s, "engineer", {"walk": [[19.5, 12], [20, 12], [20, 12.5]]})
	_order(s, "lead", {"walk": [[18.5, 12], [20, 12], [20, 13]]})
	_order(s, "medic", {"walk": [[17.5, 12], [20, 12]]})
	_watch_outside(s, 1500)
	checker.check("T06 第三局第1500步工兵到门外", s.snapshot().squad.engineer.pos, [20, 12.5])
	_order(s, "engineer", {"run": [[20, 12.5], [20, 14]]})
	_watch_outside(s, 1515)
	checker.check("T06 第三局第1515步工兵冲进交火区", s.snapshot().squad.engineer.pos, [20.0, 14.0])
	_watch_outside(s, 2200)
	snap = s.snapshot()
	checker.check("T06 第三局正门区以外一直没被惊动", _gate_watch_note, "")
	checker.check("T06 第三局判输", snap.result, "lose")
	checker.check("T06 第三局失败原因是全队倒下", snap.reason, "squad_down")
	checker.check("T06 第三局三人全倒",
		[snap.squad.lead.down, snap.squad.medic.down, snap.squad.engineer.down],
		[true, true, true])
	checker.check("T06 第三局被困者还活着", snap.trapped.down, false)
	checker.check("T06 第三局被困者还没获救", snap.trapped.freed, false)
	checker.truth("T06 第三局在 2200 步内结算", int(snap.tick) <= 2200)
	var gate_shots: int = int(snap.enemies[4].shots_fired) + int(snap.enemies[5].shots_fired)
	checker.truth("T06 第三局正门哨至少开过一枪（%d 发）" % gate_shots, gate_shots >= 1)
	var elsewhere := 0
	for i in [0, 1, 2, 3, 7]:
		elsewhere += int(snap.enemies[i].shots_fired)
	checker.check("T06 第三局正门区以外没人开过枪", elsewhere, 0)


func _fourth_game() -> void:
	var s = Sim.new(20261229)
	_quiet_note = ""
	_order(s, "engineer", {"walk": [[8, 5], [12, 5], [12, 6]]})
	_march_to(s, 100)
	_order(s, "engineer", {"open_door": [12, 7]})
	_march_to(s, 190)
	_order(s, "engineer", {"crouch": [[12, 6], [12, 9]]})
	_march_to(s, 310)
	_order(s, "engineer", {"crouch": [[12, 9], [10, 9], [9, 8]]})
	_march_to(s, 447)
	_march_to(s, 567)
	checker.check("T06 第四局第567步应急灯还亮", s.snapshot().breaker_pulled, false)
	_order(s, "engineer", {"crouch": [[9, 8], [10, 9], [12, 9]]})
	_march_to(s, 704)
	_order(s, "engineer", {"crouch": [[12, 9], [12, 12], [8, 12]]})
	_march_to(s, 984)
	_march_to(s, 1800)
	_order(s, "engineer", {"crouch": [[8, 12], [8, 15]]})
	_march_to(s, 1920)
	_order(s, "engineer", {"unlock": [7, 15]})
	_march_to(s, 2100)
	checker.check("T06 第四局第2100步锁打开", s.snapshot().doors[1].state, "open")
	_order(s, "engineer", {"crouch": [[8, 15], [4.5, 15]]})
	_march_to(s, 2240)
	checker.check("T06 第四局第2240步被困者获救", s.snapshot().trapped.freed, true)
	_march_to(s, 2245)
	_order(s, "engineer", {"crouch": [[4.5, 15], [8, 15], [8, 14], [10, 14], [8, 14]]})
	_march_to(s, 2585)
	var snap: Dictionary = s.snapshot()
	checker.check("T06 第四局第2585步工兵在十四行八列", snap.squad.engineer.pos, [8, 14])
	checker.check("T06 第四局第2585步被困者在十四行九列", snap.trapped.pos, [9.0, 14.0])
	_march_to(s, 2700)
	checker.check("T06 第四局第2700步 c 还朝东", s.guard(2).facing, "east")
	checker.check("T06 第四局第2700步还没人进撤离格", s.snapshot().trapped.cell, [9, 14])
	checker.check("T06 第四局第2700步还在进行", s.snapshot().result, "playing")
	checker.truth("T06 第四局第2700步前没人被惊动 %s" % _quiet_note, _quiet_note == "")

	_advance_to(s, 2701)
	var c: Dictionary = s.guard(2)
	checker.check("T06 第四局第2701步 c 转向西", c.facing, "west")
	checker.check("T06 第四局第2701步 c 瞄上被困者", c.target, "trapped")
	checker.check("T06 第四局第2701步瞄准第一格", c.aim_ticks, 1)
	_advance_to(s, 2748)
	checker.check("T06 第四局第2748步开第一枪", s.guard(2).shots_fired, 1)
	checker.check("T06 第四局第2748步被困者还八十血", s.snapshot().trapped.hp, 80)
	var hp_after_first := -1
	for probe_step in range(2749, 2779):
		s.advance(1)
		if int(s.snapshot().trapped.hp) != 80:
			hp_after_first = int(s.snapshot().trapped.hp)
			break
	checker.check("T06 第四局第一枪把被困者打到四十血", hp_after_first, 40)
	_advance_to(s, 2778)
	checker.check("T06 第四局第2778步被困者还有四十血", s.snapshot().trapped.hp, 40)
	checker.check("T06 第四局第2778步开第二枪", s.guard(2).shots_fired, 2)

	var now := _tick(s)
	while now < 2850:
		if s.advance(1) != 1:
			break
		now += 1
		if s.snapshot().result != "playing":
			break
	snap = s.snapshot()
	checker.check("T06 第四局判输", snap.result, "lose")
	checker.check("T06 第四局失败原因是被困者倒下", snap.reason, "trapped_down")
	checker.check("T06 第四局被困者倒下", snap.trapped.down, true)
	checker.check("T06 第四局第二枪把被困者打到零血", snap.trapped.hp, 0)
	checker.check("T06 第四局三名队员还站着",
		[snap.squad.lead.down, snap.squad.medic.down, snap.squad.engineer.down],
		[false, false, false])
	checker.truth("T06 第四局在 2850 步内判输（%d 步）" % int(snap.tick), int(snap.tick) <= 2850)


const SENTRY_CELLS := {
	0: [5, 10], 1: [20, 5], 3: [8, 9], 4: [19, 16], 5: [22, 16], 6: [24, 14],
}


func _fifth_game() -> void:
	var s = Sim.new(20261229)
	var c_ok := true
	var h_ok := true
	var sentry_ok := true
	var quiet_ok := true
	var seen_ok := true
	var stay_ok := true
	var note := ""
	var marks := {}
	for index in range(1, 36001):
		if s.advance(1) != 1:
			note = "第 %d 步推不动" % index
			quiet_ok = false
			break
		for i in range(8):
			var enemy: Dictionary = s.guard(i)
			if enemy.state != "巡逻" or int(enemy.shots_fired) != 0:
				quiet_ok = false
				if note == "":
					note = "第 %d 步 %s 成了 %s" % [index, enemy.id, enemy.state]
			if enemy.target != null:
				seen_ok = false
				if note == "":
					note = "第 %d 步 %s 看见了 %s" % [index, enemy.id, str(enemy.target)]
			if i == 2:
				var j: int = index % 1800
				if absf(float(enemy.pos[0]) - (9.0 + float(mini(j, 1800 - j)) / 150.0)) > 0.0001 \
						or absf(float(enemy.pos[1]) - 14.0) > 0.0001:
					c_ok = false
				if index <= 1600 and index % 1800 in [224, 225, 374, 375, 1425, 1426, 1575, 1576]:
					marks[index] = enemy.cell
			elif i == 7:
				var jh: int = index % 1500
				if absf(float(enemy.pos[0]) - (15.0 + float(mini(jh, 1500 - jh)) / 150.0)) > 0.0001 \
						or absf(float(enemy.pos[1]) - 9.0) > 0.0001:
					h_ok = false
			else:
				var home: Array = SENTRY_CELLS[i]
				if absf(float(enemy.pos[0]) - float(home[0])) > 0.0001 \
						or absf(float(enemy.pos[1]) - float(home[1])) > 0.0001:
					sentry_ok = false
		if index % 500 == 0:
			var snap: Dictionary = s.snapshot()
			if absf(float(snap.squad.lead.pos[0]) - 5.0) > 0.0001 \
					or absf(float(snap.squad.medic.pos[0]) - 3.0) > 0.0001 \
					or absf(float(snap.squad.engineer.pos[0]) - 8.0) > 0.0001 \
					or absf(float(snap.squad.lead.pos[1]) - 5.0) > 0.0001 \
					or absf(float(snap.squad.medic.pos[1]) - 5.0) > 0.0001 \
					or absf(float(snap.squad.engineer.pos[1]) - 5.0) > 0.0001 \
					or absf(float(snap.trapped.pos[0]) - 3.0) > 0.0001 \
					or absf(float(snap.trapped.pos[1]) - 15.0) > 0.0001 \
					or snap.result != "playing":
				stay_ok = false

	checker.truth("T06 第五局 c 每步照公式走 %s" % note, c_ok)
	checker.truth("T06 第五局 h 每步照公式走 %s" % note, h_ok)
	checker.truth("T06 第五局六个岗哨原地不动 %s" % note, sentry_ok)
	checker.truth("T06 第五局全程没人开火 %s" % note, quiet_ok)
	checker.truth("T06 第五局四名自己人没被看见 %s" % note, seen_ok)
	checker.truth("T06 第五局自己人原地不动 %s" % note, stay_ok)
	checker.check("T06 第五局东行占撤离格前一步", marks.get(224, []), [10, 14])
	checker.check("T06 第五局东行占撤离格第一步", marks.get(225, []), [11, 14])
	checker.check("T06 第五局东行占撤离格最后一步", marks.get(374, []), [11, 14])
	checker.check("T06 第五局东行让出撤离格", marks.get(375, []), [12, 14])
	checker.check("T06 第五局西行让出撤离格前一步", marks.get(1425, []), [12, 14])
	checker.check("T06 第五局西行占撤离格第一步", marks.get(1426, []), [11, 14])
	checker.check("T06 第五局西行占撤离格最后一步", marks.get(1575, []), [11, 14])
	checker.check("T06 第五局西行让出撤离格", marks.get(1576, []), [10, 14])

	var last: Dictionary = s.snapshot()
	checker.check("T06 第五局第36000步还在进行", last.result, "playing")
	checker.check("T06 第五局第36000步剩余零", last.remaining_ticks, 0)
	checker.check("T06 第五局第36000步步数", last.tick, 36000)
	s.advance(1)
	var end: Dictionary = s.snapshot()
	checker.check("T06 第五局第36001步超时输", end.result, "lose")
	checker.check("T06 第五局失败原因是超时", end.reason, "timeout")
	checker.check("T06 第五局没人倒下",
		[end.squad.lead.down, end.squad.medic.down, end.squad.engineer.down, end.trapped.down],
		[false, false, false, false])
