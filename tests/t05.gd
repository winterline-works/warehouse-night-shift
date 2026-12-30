extends RefCounted

# T05 发现距离、敌人与队员的视野、开火节奏和开火中换目标。

var Sim = null
var checker = null


func _init(sim_script, common) -> void:
	Sim = sim_script
	checker = common


func check() -> int:
	checker.section("T05 发现距离与视野")
	_discovery_distances()
	_squad_vision()
	_flashlight_vision_refresh()
	_fire_rhythm()
	_retarget_in_fire()
	_occlusion_priority()
	_crouch_keeps_range()
	return checker.finish("T05")


# 把 g 摆到 [25,14] 朝西站岗，其余按传入的覆盖来。
func _g_layout(breaker: bool, squad_patch: Dictionary) -> Dictionary:
	return {
		"breaker_pulled": breaker,
		"squad": squad_patch,
		"enemies": {"g": {"pos": [25, 14], "facing": "west",
			"route": [[25, 14]], "anchor": [25, 14]}},
	}


func _seen(label: String, snap: Dictionary, index: int, who: String) -> void:
	var enemy: Dictionary = snap.enemies[index]
	checker.check("%s 目标" % label, enemy.target, who)
	checker.check("%s 瞄准" % label, enemy.aim_ticks, 1)


func _blind(label: String, snap: Dictionary, index: int) -> void:
	var enemy: Dictionary = snap.enemies[index]
	checker.check("%s 没有目标" % label, enemy.target, null)
	checker.check("%s 瞄准为零" % label, enemy.aim_ticks, 0)
	checker.check("%s 还在巡逻" % label, enemy.state, "巡逻")


func _one_step(s, layout: Dictionary) -> Dictionary:
	var placed: Dictionary = s.load_layout(layout)
	if not placed.ok:
		checker.truth("T05 构造失败 %s" % str(placed.errors), false)
	s.advance(1)
	return s.snapshot()


func _discovery_distances() -> void:
	var s = null

	s = Sim.new(20261229)
	_seen("T05 亮灯关灯队长离七格",
		_one_step(s, _g_layout(false, {"lead": {"pos": [18, 14], "flashlight": false}})),
		6, "lead")

	s = Sim.new(20261229)
	_blind("T05 断闸后关灯队长离七格",
		_one_step(s, _g_layout(true, {"lead": {"pos": [18, 14], "flashlight": false}})), 6)

	s = Sim.new(20261229)
	_seen("T05 断闸后关灯队长离三格半",
		_one_step(s, _g_layout(true, {"lead": {"pos": [21.5, 14], "flashlight": false}})),
		6, "lead")

	s = Sim.new(20261229)
	_blind("T05 断闸后关灯队长离三格半多一点",
		_one_step(s, _g_layout(true, {"lead": {"pos": [21.49, 14], "flashlight": false}})), 6)

	s = Sim.new(20261229)
	_seen("T05 断闸后开手电的队长离七格",
		_one_step(s, _g_layout(true, {"lead": {"pos": [18, 14], "flashlight": true}})),
		6, "lead")

	s = Sim.new(20261229)
	var medic_snap: Dictionary = _one_step(s, _g_layout(true,
		{"lead": {"pos": [5, 5], "flashlight": false}, "medic": {"pos": [18, 14]}}))
	_blind("T05 断闸后医护离七格", medic_snap, 6)
	checker.check("T05 医护单独站七格时队长手电关着", medic_snap.squad.lead.flashlight, false)

	s = Sim.new(20261229)
	var engineer_snap: Dictionary = _one_step(s, _g_layout(true,
		{"lead": {"pos": [5, 5], "flashlight": false}, "engineer": {"pos": [18, 14]}}))
	_blind("T05 断闸后工兵离七格", engineer_snap, 6)
	checker.check("T05 工兵单独站七格时队长手电关着", engineer_snap.squad.lead.flashlight, false)

	# 队长开着手电留在出生点，不能把别人也照亮。
	s = Sim.new(20261229)
	_blind("T05 队长在出生点开手电时医护不暴露",
		_one_step(s, _g_layout(true, {"medic": {"pos": [18, 14]}})), 6)

	s = Sim.new(20261229)
	_blind("T05 队长在出生点开手电时工兵不暴露",
		_one_step(s, _g_layout(true, {"engineer": {"pos": [18, 14]}})), 6)

	# 正好 45 度看得见，偏出一点就看不见。
	s = Sim.new(20261229)
	_seen("T05 亮灯下正好四十五度",
		_one_step(s, _g_layout(false, {"lead": {"pos": [23, 16]}})), 6, "lead")

	s = Sim.new(20261229)
	_blind("T05 亮灯下四十五度多一点",
		_one_step(s, _g_layout(false, {"lead": {"pos": [23.01, 16]}})), 6)

	# b 面北看隔一道墙的队长。
	s = Sim.new(20261229)
	var snap: Dictionary = _one_step(s, {
		"squad": {"lead": {"pos": [20, 1]}},
		"enemies": {"b": {"pos": [20, 5], "facing": "north"}},
	})
	_blind("T05 隔墙看不见", snap, 1)


func _squad_vision() -> void:
	# 亮灯和断闸各跑一遍，队员自己的视野都不该变。
	for breaker in [false, true]:
		var tag := "断闸" if breaker else "亮灯"

		var s = Sim.new(20261229)
		var placed: Dictionary = s.load_layout(
			_g_layout(breaker, {"lead": {"pos": [18, 14], "flashlight": true}}))
		checker.truth("T05 %s 队长开手电七格构局" % tag, placed.ok)
		checker.check("T05 %s 队长开手电看见七格外" % tag,
			s.snapshot().enemies[6].seen_by_squad, true)
		placed = s.load_layout(
			_g_layout(breaker, {"lead": {"pos": [18, 14], "flashlight": false}}))
		checker.truth("T05 %s 队长关手电七格构局" % tag, placed.ok)
		checker.check("T05 %s 队长关手电看不见七格外" % tag,
			s.snapshot().enemies[6].seen_by_squad, false)

		# 把 a 挪到出生房间那排，看三个人的视距。
		var base := {
			"breaker_pulled": breaker,
			"enemies": {"a": {"pos": [13, 5], "route": [[13, 5]], "anchor": [13, 5]}},
		}
		s = Sim.new(20261229)
		var patch: Dictionary = base.duplicate(true)
		patch["squad"] = {"lead": {"pos": [5, 5], "flashlight": true}}
		placed = s.load_layout(patch)
		checker.truth("T05 %s 队长开手电八格构局" % tag, placed.ok)
		checker.check("T05 %s 队长开手电八格看见 a" % tag,
			s.snapshot().enemies[0].seen_by_squad, true)

		s = Sim.new(20261229)
		patch = base.duplicate(true)
		patch["squad"] = {"lead": {"pos": [5, 5], "flashlight": false}, "engineer": {"pos": [3, 4]}}
		placed = s.load_layout(patch)
		checker.truth("T05 %s 队长关手电八格构局" % tag, placed.ok)
		checker.check("T05 %s 队长关手电八格看不见 a" % tag,
			s.snapshot().enemies[0].seen_by_squad, false)

		s = Sim.new(20261229)
		patch = base.duplicate(true)
		patch["squad"] = {"lead": {"pos": [9, 5], "flashlight": false}}
		placed = s.load_layout(patch)
		checker.truth("T05 %s 队长关手电四格构局" % tag, placed.ok)
		checker.check("T05 %s 队长关手电四格看见 a" % tag,
			s.snapshot().enemies[0].seen_by_squad, true)

		for id in ["medic", "engineer"]:
			s = Sim.new(20261229)
			patch = base.duplicate(true)
			patch["squad"] = {"lead": {"pos": [5, 5], "flashlight": false}, id: {"pos": [9, 5]}}
			placed = s.load_layout(patch)
			checker.truth("T05 %s %s 四格构局" % [tag, id], placed.ok)
			checker.check("T05 %s %s 四格看见 a" % [tag, id],
				s.snapshot().enemies[0].seen_by_squad, true)

			s = Sim.new(20261229)
			patch = base.duplicate(true)
			patch["squad"] = {"lead": {"pos": [5, 5], "flashlight": false}, id: {"pos": [8.99, 5]}}
			placed = s.load_layout(patch)
			checker.truth("T05 %s %s 四格多构局" % [tag, id], placed.ok)
			checker.check("T05 %s %s 四格多一点看不见 a" % [tag, id],
				s.snapshot().enemies[0].seen_by_squad, false)


func _fire_rhythm() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({"squad": {"lead": {"pos": [21, 9]}}})
	checker.truth("T05 开火节奏构造", placed.ok)

	var pos_at_48: Array = []
	var bullet_after_48: Array = []
	var pos_at_78: Array = []
	for index in range(1, 79):
		s.advance(1)
		var h: Dictionary = s.guard(7)
		if index == 1:
			checker.check("T05 第1步锁定队长", h.target, "lead")
			checker.check("T05 第1步瞄准是一", h.aim_ticks, 1)
		if index == 47:
			checker.check("T05 第47步还没开火", h.shots_fired, 0)
			checker.check("T05 第47步瞄准是四十七", h.aim_ticks, 47)
			checker.check("T05 第47步没有子弹", s.snapshot().bullets.size(), 0)
		if index == 48:
			checker.check("T05 第48步切开火", h.state, "开火")
			checker.check("T05 第48步打出第一发", h.shots_fired, 1)
			checker.check("T05 第48步瞄准封顶", h.aim_ticks, 48)
			checker.check("T05 第48步冷却三十", h.fire_cooldown, 30)
			pos_at_48 = h.pos.duplicate()
			var fired: Array = s.snapshot().bullets
			if fired.size() >= 1:
				bullet_after_48 = fired[0].pos.duplicate()
		if index == 49:
			var flying: Array = s.snapshot().bullets
			if flying.size() >= 1 and bullet_after_48.size() >= 2:
				var bullet: Dictionary = flying[0]
				checker.check("T05 子弹一步飞零点二格",
					absf(absf(float(bullet.pos[0]) - float(bullet_after_48[0])) - 0.2), 0.0)
				checker.check("T05 子弹朝目标水平飞", bullet.vel[1], 0)
			else:
				checker.check("T05 子弹一步飞零点二格",
					"子弹 %d 条" % flying.size(), "子弹至少 1 条")
				checker.check("T05 子弹朝目标水平飞",
					"子弹 %d 条" % flying.size(), "子弹至少 1 条")
		if index == 77:
			checker.check("T05 第77步仍只一发", h.shots_fired, 1)
			checker.check("T05 第77步冷却剩一", h.fire_cooldown, 1)
		if index == 78:
			checker.check("T05 第78步打第二发", h.shots_fired, 2)
			checker.check("T05 第78步冷却又回三十", h.fire_cooldown, 30)
			checker.check("T05 第78步还在开火", h.state, "开火")
			pos_at_78 = h.pos.duplicate()
	checker.check("T05 开火后站定不动", pos_at_78, pos_at_48)


func _retarget_in_fire() -> void:
	# 开火中目标倒下：留在开火，改瞄眼前的人，从 1 重新数满 48 步。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {
			"lead": {"pos": [5, 5]},
			"medic": {"pos": [19, 9]},
			"engineer": {"pos": [20, 9], "down": true},
		},
		"enemies": {"h": {"pos": [15, 9], "facing": "east", "state": "开火",
			"target": "engineer", "aim_ticks": 48, "fire_cooldown": 0}},
	})
	checker.truth("T05 开火换目标构造", placed.ok)

	for index in range(1, 49):
		s.advance(1)
		var h: Dictionary = s.guard(7)
		if index == 1:
			checker.check("T05 换目标后还在开火", h.state, "开火")
			checker.check("T05 换目标后瞄医护", h.target, "medic")
			checker.check("T05 换目标第一步瞄准一", h.aim_ticks, 1)
			checker.check("T05 换目标第一步冷却四十七", h.fire_cooldown, 47)
			checker.check("T05 换目标第一步没开枪", h.shots_fired, 0)
			checker.check("T05 换目标时不动", h.pos, [15, 9])
		if index == 47:
			checker.check("T05 换目标第47步还在开火", h.state, "开火")
			checker.check("T05 换目标第47步还瞄医护", h.target, "medic")
			checker.check("T05 换目标第47步瞄准四十七", h.aim_ticks, 47)
			checker.check("T05 换目标第47步冷却一", h.fire_cooldown, 1)
			checker.check("T05 换目标第47步还没开枪", h.shots_fired, 0)
			checker.check("T05 换目标第47步仍不动", h.pos, [15.0, 9.0])
		if index == 48:
			checker.check("T05 换目标第48步还在开火", h.state, "开火")
			checker.check("T05 换目标第48步还瞄医护", h.target, "medic")
			checker.check("T05 换目标第48步瞄准满", h.aim_ticks, 48)
			checker.check("T05 换目标第48步开一枪", h.shots_fired, 1)
			checker.check("T05 换目标第48步冷却三十", h.fire_cooldown, 30)
			checker.check("T05 换目标第48步仍不动", h.pos, [15.0, 9.0])

	# 眼前一个都不剩：转返回，目标和两项计时都清掉。
	placed = s.load_layout({
		"squad": {
			"lead": {"pos": [5, 5]},
			"medic": {"pos": [19, 9], "down": true},
			"engineer": {"pos": [20, 9], "down": true},
		},
		"enemies": {"h": {"pos": [15, 9], "facing": "east", "state": "开火",
			"target": "engineer", "aim_ticks": 48, "fire_cooldown": 0}},
	})
	checker.truth("T05 丢目标构造", placed.ok)
	s.advance(1)
	var gone: Dictionary = s.guard(7)
	checker.check("T05 丢目标转返回", gone.state, "返回")
	checker.check("T05 丢目标后目标为空", gone.target, null)
	checker.check("T05 丢目标后瞄准清零", gone.aim_ticks, 0)
	checker.check("T05 丢目标后冷却清零", gone.fire_cooldown, 0)
	checker.check("T05 丢目标那一步记零", gone.lost_elapsed, 0)


func _occlusion_priority() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {"lead": {"pos": [18, 8]}, "medic": {"pos": [18, 10]}},
		"enemies": {"h": {"pos": [15, 9], "facing": "east"}},
	})
	checker.truth("T05 等距构造", placed.ok)
	s.advance(1)
	checker.check("T05 等距时先瞄队长", s.guard(7).target, "lead")

	s = Sim.new(20261229)
	placed = s.load_layout({
		"squad": {"lead": {"pos": [20, 9]}, "medic": {"pos": [18, 9]}},
		"enemies": {"h": {"pos": [15, 9], "facing": "east"}},
	})
	checker.truth("T05 近者优先构造", placed.ok)
	s.advance(1)
	checker.check("T05 近的医护优先", s.guard(7).target, "medic")


func _crouch_keeps_range() -> void:
	# 蹲着不缩短敌人看人的距离：蹲到三格半那一步照样被发现。
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout(_g_layout(true,
		{"lead": {"pos": [21.475, 14], "flashlight": false}}))
	checker.truth("T05 蹲行构造", placed.ok)
	var issued: Dictionary = s.issue_order("lead", {"crouch": [[21.475, 14], [21.5, 14]]})
	checker.truth("T05 蹲行接下", issued.ok)
	s.advance(1)
	var snap: Dictionary = s.snapshot()
	checker.check("T05 蹲到三格半的位置", snap.squad.lead.pos, [21.5, 14])
	_seen("T05 蹲到三格半被发现", snap, 6, "lead")

	# 静止站到三格半一步，结果一样。
	s = Sim.new(20261229)
	snap = _one_step(s, _g_layout(true, {"lead": {"pos": [21.5, 14], "flashlight": false}}))
	_seen("T05 站到三格半被发现", snap, 6, "lead")

	# 八格视野之外：a 挪到 13.01，队长的八格和工兵的四格都够不着。
	s = Sim.new(20261229)
	placed = s.load_layout({
		"enemies": {"a": {"pos": [13.01, 5], "route": [[13, 5]], "anchor": [13, 5]}},
		"squad": {"engineer": {"pos": [3, 4]}},
	})
	checker.truth("T05 八格之外构造", placed.ok)
	s.advance(1)
	checker.check("T05 八格之外的 a 不被看见", s.guard(0).seen_by_squad, false)


func _flashlight_vision_refresh() -> void:
	var s = Sim.new(20261229)
	var placed: Dictionary = s.load_layout({
		"squad": {"lead": {"pos": [5, 5], "flashlight": true}, "engineer": {"pos": [3, 4]}},
		"enemies": {"a": {"pos": [12, 5], "facing": "north",
			"route": [[12, 5]], "anchor": [12, 5]}},
	})
	checker.truth("T05 手电视野构局", placed.ok)
	if not placed.ok:
		return
	checker.check("T05 关灯前 a 被看见", s.snapshot().enemies[0].seen_by_squad, true)
	var off: Dictionary = s.run_order("lead", {"toggle_flashlight": true}, 0)
	checker.truth("T05 即时关灯被收", off.ok)
	checker.check("T05 即时关灯走零步", s.snapshot().tick, 0)
	checker.check("T05 即时关灯后手电灭", s.snapshot().squad.lead.flashlight, false)
	checker.check("T05 即时关灯后快照立刻看不见 a",
		s.snapshot().enemies[0].seen_by_squad, false)
	checker.check("T05 即时关灯后 guard 立刻看不见 a", s.guard(0).seen_by_squad, false)
	var on: Dictionary = s.run_order("lead", {"toggle_flashlight": true}, 0)
	checker.truth("T05 即时开灯被收", on.ok)
	checker.check("T05 即时开灯后快照立刻看见 a",
		s.snapshot().enemies[0].seen_by_squad, true)
	checker.check("T05 即时开灯后 guard 立刻看见 a", s.guard(0).seen_by_squad, true)
	s.run_order("lead", {"toggle_flashlight": true}, 0)
	s.advance(1)
	checker.check("T05 关灯走一步后仍看不见 a",
		s.snapshot().enemies[0].seen_by_squad, false)
