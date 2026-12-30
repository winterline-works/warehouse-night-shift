extends RefCounted

# T07：扶人、门、总闸、跟随接手与结算。

var Sim = null
var checker = null


func _init(sim_script, common) -> void:
	Sim = sim_script
	checker = common


func check() -> int:
	checker.section("T07 扶人、门、总闸与接手")
	_revive()
	_revive_edges()
	_doors()
	_breaker()
	_following()
	_friendly_stops()
	_bullet_cell_edge()
	_handover()
	_shot_leader()
	_same_step_finish()
	checker.section("T07 中弹倒地当步清动作和进度")
	_down_clears_action()
	return checker.finish("T07")


func _revive() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {
			"lead": {"pos": [5, 5], "down": true},
			"medic": {"pos": [6, 5]},
			"engineer": {"pos": [7, 5], "down": true},
		},
	})
	checker.truth("T07 扶人局面可构造", placed.ok)
	var first: Dictionary = s.issue_order("medic", {"revive": "lead"})
	checker.truth("T07 第一次扶人接下", first.ok)
	s.advance(179)
	checker.check("T07 第一名第179步仍倒", s.snapshot().squad.lead.down, true)
	checker.check("T07 第一次扶人179步次数未扣", s.snapshot().squad.medic.revive_left, 2)
	s.advance(1)
	checker.check("T07 第一名第180步起身", s.snapshot().squad.lead.down, false)
	checker.check("T07 第一名恢复满血", s.snapshot().squad.lead.hp, 100)
	checker.check("T07 第一次完成扣一次", s.snapshot().squad.medic.revive_left, 1)

	var second: Dictionary = s.issue_order("medic", {"revive": "engineer"})
	checker.truth("T07 第二次扶人接下", second.ok)
	s.advance(179)
	checker.check("T07 第二名第359步仍倒", s.snapshot().squad.engineer.down, true)
	checker.check("T07 第二次扶人359步次数仍1", s.snapshot().squad.medic.revive_left, 1)
	s.advance(1)
	checker.check("T07 第二名第360步起身", s.snapshot().squad.engineer.down, false)
	checker.check("T07 第二名恢复满血", s.snapshot().squad.engineer.hp, 100)
	checker.check("T07 第二次完成次数归零", s.snapshot().squad.medic.revive_left, 0)
	checker.check("T07 两次扶完步数", s.snapshot().tick, 360)

	# 换成同一位置、同一时刻和真实剩余次数，只把队长按倒，再试第三次。
	placed = s.load_layout({
		"tick": 360,
		"squad": {
			"lead": {"pos": [5, 5], "down": true},
			"medic": {"pos": [6, 5], "revive_left": int(s.snapshot().squad.medic.revive_left)},
			"engineer": {"pos": [7, 5], "down": false, "hp": 100},
		},
	})
	checker.truth("T07 第三次扶人局面", placed.ok)
	checker.check("T07 第三次扶人沿用医护在六格", s.snapshot().squad.medic.pos, [6.0, 5.0])
	checker.check("T07 第三次扶人沿用工兵在七格", s.snapshot().squad.engineer.pos, [7.0, 5.0])
	var near: float = sqrt(pow(float(s.snapshot().squad.medic.pos[0]) - float(s.snapshot().squad.lead.pos[0]), 2) \
		+ pow(float(s.snapshot().squad.medic.pos[1]) - float(s.snapshot().squad.lead.pos[1]), 2))
	checker.truth("T07 第三次扶人前医护离队长一格半内", near <= 1.5 + 0.0001)
	var third: Dictionary = s.issue_order("medic", {"revive": "lead"})
	checker.check("T07 第三次扶人被拒", third.ok, false)
	checker.check("T07 第三次扶人原因次数用完", third.reason, "no_revive_left")
	checker.check("T07 第三次扶人次数仍0", s.snapshot().squad.medic.revive_left, 0)
	checker.check("T07 第三次扶人不走时", s.snapshot().tick, 360)


func _revive_edges() -> void:
	var s = Sim.new(20261229)
	checker.truth("T07 医护倒下局面", s.load_layout({
		"squad": {
			"medic": {"down": true},
			"lead": {"down": true},
		},
	}).ok)
	var r: Dictionary = s.issue_order("medic", {"revive": "lead"})
	checker.truth("T07 倒下的医护不能扶人", r.ok == false and r.reason == "unit_down")

	s = Sim.new(20261229)
	checker.truth("T07 不能扶被困者局面", s.load_layout({
		"trapped": {"down": true, "hp": 0},
	}).ok)
	r = s.issue_order("medic", {"revive": "trapped"})
	checker.check("T07 被困者不能被扶原因", r.reason, "invalid_target")

	s = Sim.new(20261229)
	checker.truth("T07 扶人距离三格局面", s.load_layout({
		"squad": {
			"lead": {"pos": [5, 5], "down": true},
			"medic": {"pos": [8, 5]},
			"engineer": {"pos": [10, 5]},
		},
	}).ok)
	r = s.issue_order("medic", {"revive": "lead"})
	checker.check("T07 三格扶人被拒", [r.ok, r.reason], [false, "out_of_range"])

	s = Sim.new(20261229)
	checker.truth("T07 扶人正好一格半局面", s.load_layout({
		"squad": {
			"lead": {"pos": [5, 5], "down": true},
			"medic": {"pos": [6.5, 5]},
			"engineer": {"pos": [11, 5]},
		},
	}).ok)
	r = s.issue_order("medic", {"revive": "lead"})
	checker.truth("T07 一格半扶人接受", r.ok)


func _doors() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {"engineer": {"pos": [12, 6]}},
		"enemies": _enemies_away(),
	})
	checker.truth("T07 开门局面", placed.ok)
	var r: Dictionary = s.issue_order("engineer", {"open_door": [12, 7]})
	checker.truth("T07 开门接下", r.ok)
	s.advance(89)
	checker.check("T07 开门第89步仍关", s.snapshot().doors[0].state, "closed")
	s.advance(1)
	checker.check("T07 开门第90步打开", s.snapshot().doors[0].state, "open")
	r = s.issue_order("engineer", {"open_door": [12, 7]})
	checker.check("T07 已开的门再开被拒", [r.ok, r.reason], [false, "invalid_target"])

	s = Sim.new(20261229)
	placed = s.load_layout({
		"squad": {"engineer": {"pos": [8, 15]}},
		"enemies": _enemies_away(),
	})
	checker.truth("T07 锁门阻挡局面", placed.ok)
	r = s.issue_order("engineer", {"crouch": [[8, 15], [6, 15]]})
	checker.truth("T07 蹲行穿锁门接下", r.ok)
	s.advance(21)
	checker.check("T07 锁门把工兵挡在门外", s.snapshot().squad.engineer.pos, [7.5, 15.0])
	r = s.issue_order("engineer", {"open_door": [7, 15]})
	checker.check("T07 普通开门不能开锁门", [r.ok, r.reason], [false, "invalid_target"])

	s = Sim.new(20261229)
	placed = s.load_layout({
		"doors": [{"cell": [7, 15], "state": "locked"}],
		"squad": {"engineer": {"pos": [8, 15]}},
		# 把 d 挪开，免得开锁后的视线干扰这一条。
		"enemies": _enemies_away(),
	})
	checker.truth("T07 开锁局面", placed.ok)
	r = s.issue_order("engineer", {"unlock": [7, 15]})
	checker.truth("T07 开锁接下", r.ok)
	s.advance(179)
	checker.check("T07 开锁第179步仍锁", s.snapshot().doors[1].state, "locked")
	s.advance(1)
	checker.check("T07 开锁第180步打开", s.snapshot().doors[1].state, "open")
	r = s.issue_order("engineer", {"crouch": [[8, 15], [6, 15]]})
	checker.truth("T07 开锁后蹲进房间接下", r.ok)
	s.advance(60)
	checker.check("T07 开锁后蹲六十步只到六格半", s.snapshot().squad.engineer.pos, [6.5, 15.0])
	s.advance(20)
	checker.check("T07 开锁后走到房间内", s.snapshot().squad.engineer.pos, [6.0, 15.0])
	checker.check("T07 锁门开后不再锁", s.snapshot().doors[1].state, "open")
	checker.check("T07 隔两格还没救出被困者", s.snapshot().trapped.freed, false)

	# 同一步里工兵把门开好，队长才轮到挪窝：收完指令再一起走。
	s = Sim.new(20261229)
	placed = s.load_layout({
		"squad": {
			"lead": {"pos": [12, 6], "order": {"crouch": [[12, 6], [12, 8]]}},
			"engineer": {"pos": [11, 6], "order": {"open_door": [12, 7]},
				"order_progress": 69},
		},
		"enemies": _enemies_away(),
	})
	checker.truth("T07 开门同一步局面", placed.ok)
	s.advance(19)
	checker.check("T07 第十九步队长蹲到门外", s.snapshot().squad.lead.pos, [12.0, 6.475])
	s.advance(1)
	checker.check("T07 第二十步门还没开", s.snapshot().doors[0].state, "closed")
	# 6.5 已经算第七行，门关着就只许留在 6.475，不能停在舍入进门的边界点上。
	checker.check("T07 第二十步队长留在门外", s.snapshot().squad.lead.pos, [12.0, 6.475])
	checker.check("T07 第二十步队长还在第六行", s.snapshot().squad.lead.cell, [12, 6])
	s.advance(1)
	checker.check("T07 第二十一步门打开", s.snapshot().doors[0].state, "open")
	checker.check("T07 第二十一步队长同一步进门", s.snapshot().squad.lead.pos, [12.0, 6.5])

	# 巡逻兵过锁门：锁着就卡在门外，开了就走进去。
	for lock_state in ["locked", "open"]:
		s = Sim.new(20261229)
		placed = s.load_layout({
			"breaker_pulled": true,
			"doors": [{"cell": [7, 15], "state": lock_state}],
			"enemies": {
				"d": {"pos": [8, 15], "facing": "west", "state": "巡逻",
					"route": [[8, 15], [6, 15]], "anchor": [8, 15], "route_index": 0},
				"c": {"pos": [15, 14], "state": "巡逻", "route_index": 1, "anchor": [15, 14]},
			},
		})
		checker.truth("T07 巡逻兵与锁门局面 %s" % lock_state, placed.ok)
		s.advance(90)
		if lock_state == "locked":
			checker.check("T07 锁着时巡逻兵留在门外", s.snapshot().enemies[3].cell, [8, 15])
			checker.check("T07 锁着时巡逻兵一步没动", s.snapshot().enemies[3].pos, [8, 15])
		else:
			checker.check("T07 开着时巡逻兵走进锁门格", s.snapshot().enemies[3].pos, [7.4, 15.0])
			checker.check("T07 走进锁门格后的所在格", s.snapshot().enemies[3].cell, [7, 15])
		checker.check("T07 巡逻兵过门时被困者仍锁着 %s" % lock_state,
			s.snapshot().trapped.freed, false)


func _breaker() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {"engineer": {"pos": [9, 8]}},
		"enemies": _enemies_away(),
	})
	checker.truth("T07 拉闸局面", placed.ok)
	var r: Dictionary = s.issue_order("engineer", {"pull_breaker": true})
	checker.truth("T07 拉闸接下", r.ok)
	s.advance(119)
	checker.check("T07 拉闸第119步还亮", s.snapshot().breaker_pulled, false)
	s.advance(1)
	checker.check("T07 拉闸第120步熄灭", s.snapshot().breaker_pulled, true)
	r = s.issue_order("engineer", {"pull_breaker": true})
	checker.check("T07 再拉闸被拒", [r.ok, r.reason], [false, "breaker_already_pulled"])

	for id in ["lead", "medic"]:
		s = Sim.new(20261229)
		r = s.issue_order(id, {"pull_breaker": true})
		checker.check("T07 %s 拉闸越权" % id, r.reason, "wrong_unit")
		r = s.issue_order(id, {"unlock": [7, 15]})
		checker.check("T07 %s 开锁越权" % id, r.reason, "wrong_unit")


func _following() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"doors": [{"cell": [7, 15], "state": "open"}],
		"trapped": {
			"pos": [7, 5], "freed": true, "state": "following", "rescuer": "engineer",
			"trail": [[7, 5], [8, 5]],
		},
		"squad": {
			"engineer": {"pos": [8, 5]},
			"lead": {"pos": [20, 14]},
			"medic": {"pos": [10, 4]},
		},
		"enemies": _enemies_away(),
	})
	checker.truth("T07 跟随局面", placed.ok)
	var r: Dictionary = s.issue_order("engineer", {"walk": [[8, 5], [12, 5]]})
	checker.truth("T07 带路者向东接下", r.ok)
	s.advance(80)
	checker.check("T07 工兵到十二格", s.snapshot().squad.engineer.pos, [12.0, 5.0])
	checker.check("T07 被困者停在十一格", s.snapshot().trapped.pos, [11.0, 5.0])
	checker.check("T07 被困者仍跟工兵", s.snapshot().trapped.rescuer, "engineer")

	r = s.issue_order("engineer", {"walk": [[12, 5], [10, 5]]})
	checker.truth("T07 折返接下", r.ok)
	var last: Array = s.snapshot().trapped.pos.duplicate()
	var max_hop := 0.0
	var at_twenty: Array = []
	for i in range(1, 41):
		s.advance(1)
		var pos: Array = s.snapshot().trapped.pos.duplicate()
		var dx := float(pos[0]) - float(last[0])
		var dy := float(pos[1]) - float(last[1])
		max_hop = maxf(max_hop, sqrt(dx * dx + dy * dy))
		last = pos
		if i == 20:
			at_twenty = pos.duplicate()
	checker.check("T07 折返四十步后工兵回十格", s.snapshot().squad.engineer.pos, [10.0, 5.0])
	checker.check("T07 折返二十步时被困者才到十二格", at_twenty, [12.0, 5.0])
	checker.check("T07 折返四十步后被困者回到十一格", s.snapshot().trapped.pos, [11.0, 5.0])
	checker.truth("T07 跟随单步不超过二十分之一", max_hop <= 0.05 + 0.0001)

	# 带路者一步里拐了个直角：轨迹要留住拐点，不能把两头直接拉直线。
	var bend = Sim.new(20261229)
	placed = bend.load_layout({
		"doors": [{"cell": [7, 15], "state": "open"}],
		"trapped": {
			"pos": [10, 5], "freed": true, "state": "following", "rescuer": "engineer",
			"trail": [[10, 5], [11, 5]],
		},
		"squad": {
			"engineer": {"pos": [11, 5]},
			"lead": {"pos": [20, 14]},
			"medic": {"pos": [10, 4]},
		},
		"enemies": _enemies_away(),
	})
	checker.truth("T07 单步拐弯跟随局面", placed.ok)
	var bend_order: Dictionary = bend.issue_order("engineer",
		{"run": [[11, 5], [11.05, 5], [11.05, 5.05]]})
	checker.truth("T07 单步拐弯下令", bend_order.ok)
	bend.advance(1)
	var bend_snap: Dictionary = bend.snapshot()
	checker.check("T07 单步拐弯带路者到转角后", bend_snap.squad.engineer.pos, [11.05, 5.05])
	checker.check("T07 单步拐弯被困者走满一格", bend_snap.trapped.pos, [10.1, 5.0])
	checker.check("T07 单步拐弯轨迹留着拐点", bend_snap.trapped.trail,
		[[10.1, 5.0], [11.05, 5.0], [11.05, 5.05]])


func _friendly_stops() -> void:
	# 队长穿过医护那一格时中弹倒地：不能和站着的医护叠在同一个停格里。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {
			"lead": {"pos": [5.45, 5], "hp": 40},
			"medic": {"pos": [6, 5]},
		},
		"enemies": _enemies_away(),
		"bullets": [{"pos": [6.6, 5], "vel": [-0.2, 0]}],
	})
	checker.truth("T07 穿队友中弹局面", placed.ok)
	if not placed.ok:
		return
	var issued: Dictionary = s.issue_order("lead", {"run": [[5.45, 5], [7, 5]]})
	checker.truth("T07 穿队友跑向医护接下", issued.ok)
	s.advance(1)
	var snap: Dictionary = s.snapshot()
	checker.check("T07 队长第一步中弹倒地", snap.squad.lead.down, true)
	checker.check("T07 医护还在原格", snap.squad.medic.cell, [6, 5])
	checker.check("T07 倒地的队长让开医护那一格", snap.squad.lead.cell, [6, 4])
	checker.truth("T07 倒地和医护不叠在同一格", snap.squad.lead.cell != snap.squad.medic.cell)
	s.advance(14)
	var later: Dictionary = s.snapshot()
	checker.check("T07 第十五步仍不重叠", [later.squad.lead.cell, later.squad.medic.cell],
		[[6, 4], [6, 5]])


func _bullet_cell_edge() -> void:
	# 子弹一步的终点正好压在格边上不算进格；深入一点点就得算命中。
	var cases: Array = [
		{"start": [4.3, 5], "hit": false, "pos": [4.5, 5]},
		{"start": [4.3000001, 5], "hit": true, "pos": [4.5000001, 5]},
		{"start": [4.300001, 5], "hit": true, "pos": [4.500001, 5]},
	]
	for case in cases:
		var s = Sim.new(20261229)
		var placed: Dictionary = s.load_layout({
			"bullets": [{"pos": case.start, "vel": [0.2, 0]}],
		})
		checker.truth("T07 子弹压边构造 %s" % str(case.start), placed.ok)
		if not placed.ok:
			continue
		s.advance(1)
		var snap: Dictionary = s.snapshot()
		checker.check("T07 子弹压边 %s 队长生命" % str(case.start),
			snap.squad.lead.hp, 60 if case.hit else 100)
		checker.check("T07 子弹压边 %s 命中数" % str(case.start),
			snap.shots_hit, 1 if case.hit else 0)
		if case.hit:
			checker.check("T07 子弹压边 %s 子弹消失" % str(case.start), snap.bullets, [])
		else:
			checker.check("T07 子弹压边 %s 子弹还在格边上" % str(case.start),
				snap.bullets, [{"pos": case.pos, "vel": [0.2, 0]}])


func _handover() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"doors": [{"cell": [7, 15], "state": "open"}],
		"trapped": {"pos": [11, 5], "freed": true, "state": "stopped"},
		"squad": {
			"engineer": {"pos": [12, 6], "down": true},
			"lead": {"pos": [9.5, 5]},
			"medic": {"pos": [12, 5]},
		},
		"enemies": _enemies_away(),
	})
	checker.truth("T07 同距离接手局面", placed.ok)
	checker.check("T07 两人都在接手范围时医护在一格", s.snapshot().squad.medic.pos, [12.0, 5.0])
	s.advance(1)
	checker.check("T07 两人都能接手时选队长", s.snapshot().trapped.rescuer, "lead")

	s = Sim.new(20261229)
	placed = s.load_layout({
		"doors": [{"cell": [7, 15], "state": "open"}],
		"trapped": {"pos": [11, 5], "freed": true, "state": "stopped"},
		"squad": {
			"engineer": {"pos": [12, 5], "down": true},
			"lead": {"pos": [5, 5]},
			"medic": {"pos": [12, 4]},
		},
		"enemies": _enemies_away(),
	})
	checker.truth("T07 医护单独接手局面", placed.ok)
	s.advance(1)
	checker.check("T07 队长够不着时选医护", s.snapshot().trapped.rescuer, "medic")

	s = Sim.new(20261229)
	placed = s.load_layout({
		"doors": [{"cell": [7, 15], "state": "open"}],
		"trapped": {"pos": [14, 14], "freed": true, "state": "stopped"},
		"squad": {
			"engineer": {"pos": [15, 14], "down": true},
			"lead": {"pos": [5, 5]},
			"medic": {"pos": [3, 5]},
		},
		"enemies": _enemies_away(),
	})
	checker.truth("T07 无人接手局面", placed.ok)
	s.advance(1)
	checker.check("T07 无人够得着时原地等", s.snapshot().trapped.pos, [14, 14])
	checker.check("T07 无人够得着时不乱找 rescuer", s.snapshot().trapped.rescuer, null)


func _shot_leader() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"doors": [{"cell": [7, 15], "state": "open"}],
		"trapped": {"pos": [11, 5], "freed": true, "state": "following", "rescuer": "engineer"},
		"squad": {
			"engineer": {"pos": [12, 5]},
			"lead": {"pos": [20, 14]},
			"medic": {"pos": [21, 14]},
		},
		"enemies": _enemies_away(),
		"bullets": [{"pos": [12.6, 5], "vel": [-0.2, 0]}],
	})
	checker.truth("T07 带路者中弹局面", placed.ok)
	s.advance(1)
	checker.check("T07 工兵中一枪只剩60血", s.snapshot().squad.engineer.hp, 60)
	checker.check("T07 工兵被同一发打后还站着", s.snapshot().squad.engineer.down, false)

	# 再接一发把带路者打倒，看同一步被困者先停下、rescuer 清空。
	placed = s.load_layout({
		"doors": [{"cell": [7, 15], "state": "open"}],
		"trapped": {"pos": [11, 5], "freed": true, "state": "following", "rescuer": "engineer"},
		"squad": {
			"engineer": {"pos": [12, 5], "hp": 40},
			"lead": {"pos": [20, 14]},
			"medic": {"pos": [21, 14]},
		},
		"enemies": _enemies_away(),
		"bullets": [{"pos": [12.6, 5], "vel": [-0.2, 0]}],
	})
	checker.truth("T07 带路者中弹倒局面", placed.ok)
	if not placed.ok:
		return
	s.advance(1)
	checker.check("T07 带路者中弹倒地", s.snapshot().squad.engineer.down, true)
	checker.check("T07 带路者倒当步被困者先停", s.snapshot().trapped.state, "stopped")
	checker.check("T07 带路者倒当步清 rescuer", s.snapshot().trapped.rescuer, null)
	checker.check("T07 带路者倒当步被困者不走", s.snapshot().trapped.pos, [11, 5])


func _same_step_finish() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"tick": 36000,
		"doors": [{"cell": [7, 15], "state": "open"}],
		"trapped": {
			"pos": [10.45, 14], "freed": true, "state": "following", "rescuer": "lead",
			"trail": [[10.45, 14], [11.55, 14]],
		},
		"squad": {
			"lead": {"pos": [11.55, 14]},
			"medic": {"pos": [10, 4]},
			"engineer": {"pos": [8, 5]},
		},
		"enemies": {
			"c": {"pos": [15, 14], "route": [[9, 14], [15, 14]],
				"route_index": 1, "anchor": [15, 14]},
			"d": {"pos": [20, 9], "route": [[20, 9]], "anchor": [20, 9]},
			"h": {"pos": [23, 12], "route": [[23, 12]], "anchor": [23, 12]},
		},
	})
	checker.truth("T07 同一步输赢局面", placed.ok)
	var c_state: Dictionary = s.snapshot().enemies[2]
	checker.check("T07 同一步输赢 c 用原路线", c_state.route, [[9, 14], [15, 14]])
	checker.check("T07 同一步输赢 c 路线下标一", c_state.route_index, 1)
	checker.check("T07 同一步输赢 c 锚点十五格", c_state.anchor, [15, 14])
	s.advance(1)
	checker.check("T07 同一步超时判输", s.snapshot().result, "lose")
	checker.check("T07 同一步超时原因", s.snapshot().reason, "timeout")
	checker.check("T07 同一步被困者已经进撤离格", s.snapshot().trapped.cell, [11, 14])


func _enemies_away() -> Dictionary:
	# 这些门槛题与敌人无关，把会巡逻或站岗的敌人挪开，免得互相干扰。
	return {
		"c": {"pos": [20, 12], "route": [[20, 12]], "anchor": [20, 12]},
		"d": {"pos": [20, 9], "route": [[20, 9]], "anchor": [20, 9]},
		"h": {"pos": [23, 12], "route": [[23, 12]], "anchor": [23, 12]},
	}


func _down_clears_action() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {"engineer": {"pos": [8, 15], "hp": 40,
			"order": {"unlock": [7, 15]}, "order_progress": 99}},
		"enemies": _enemies_away(),
		"bullets": [{"pos": [8.6, 15], "vel": [-0.2, 0]}],
	})
	checker.truth("T07 中弹清动作局面", placed.ok)
	if not placed.ok:
		return
	s.advance(1)
	var snap: Dictionary = s.snapshot()
	checker.check("T07 中弹当步倒地", snap.squad.engineer.down, true)
	checker.check("T07 中弹当步清掉当前动作", snap.squad.engineer.order, null)
	checker.check("T07 中弹当步清掉动作进度", snap.squad.engineer.order_progress, 0)
	checker.check("T07 中弹当步只记一条取消", snap.order_log.size(), 1)
	if snap.order_log.size() >= 1:
		checker.check("T07 中弹取消的队员", snap.order_log[0].unit, "engineer")
		checker.check("T07 中弹取消的事件", snap.order_log[0].event, "cancelled")
		checker.check("T07 中弹取消的原因", snap.order_log[0].reason, "unit_down")
		checker.check("T07 中弹取消的动作", snap.order_log[0].order, {"unlock": [7, 15]})
	else:
		checker.check("T07 中弹取消的队员",
			"日志 %d 条" % snap.order_log.size(), "日志至少 1 条")
		checker.check("T07 中弹取消的事件",
			"日志 %d 条" % snap.order_log.size(), "日志至少 1 条")
		checker.check("T07 中弹取消的原因",
			"日志 %d 条" % snap.order_log.size(), "日志至少 1 条")
		checker.check("T07 中弹取消的动作",
			"日志 %d 条" % snap.order_log.size(), "日志至少 1 条")
	s.advance(1)
	var later: Dictionary = s.snapshot()
	checker.check("T07 中弹下一步进度仍为零", later.squad.engineer.order_progress, 0)
	checker.check("T07 中弹下一步日志清空", later.order_log, [])
