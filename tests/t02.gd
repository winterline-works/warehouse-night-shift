extends RefCounted

# T02 暂停时排五拒六、撤掉最后一条，松开后按原顺序一条条做；
# 以及即时指令清空排队、队列里的手电和起点核对。

var Sim = null
var checker = null


func _init(sim_script, common) -> void:
	Sim = sim_script
	checker = common


func check() -> int:
	checker.section("T02 排五拒六、撤一后按序走完四条")
	_queue_five_and_run()
	checker.section("T02 即时指令清空排队")
	_immediate_clears_queue()
	checker.section("T02 队列里的手电和紧跟的移动")
	_toggle_in_queue()
	checker.section("T02 不暂停直接开关手电")
	_toggle_when_running()
	checker.section("T02 起点核对")
	_start_check()
	checker.section("T02 三人各自排满五条")
	_three_queues()
	checker.section("T02 撤回和下令的拒因先后")
	_withdraw_reasons()
	checker.section("T02 一步之内的长路点串")
	_long_chain()
	checker.section("T02 构局里的非法指令和队列项")
	_bad_layout_orders()
	checker.section("T02 run_order 的拒因先后")
	_run_order_reasons()
	checker.section("T02 错类型的指令不翻灯")
	_wrong_type_toggle()
	checker.section("T02 run_order 的步数必须是整数")
	_float_steps()
	checker.section("T02 指令日志的开始和做完")
	_order_log_events()
	return checker.finish("T02")


func _long_chain() -> void:
	# 40 段小碎步合计 0.1 格：跑步一步就该全部走完，不能因为段数多就把后半截丢了。
	var s = Sim.new(20261229)
	var points: Array = [[5, 5]]
	for i in range(1, 41):
		points.append([5.0 + 0.0025 * i, 5])
	var issued: Dictionary = s.issue_order("lead", {"run": points})
	checker.truth("T02 四十段碎步下令被收", issued.ok)
	s.advance(1)
	var snap: Dictionary = s.snapshot()
	checker.check("T02 四十段碎步一步走完", snap.squad.lead.pos, [5.1, 5])
	checker.check("T02 四十段碎步走完清指令", snap.squad.lead.order, null)
	checker.check("T02 四十段碎步只推一步", snap.tick, 1)


func _with_engineer() -> Variant:
	# 工兵挪到 [12,5]，其余保持默认。
	var s = Sim.new(20261229)
	var loaded: Dictionary = s.load_layout({"squad": {"engineer": {"pos": [12, 5]}}})
	checker.truth("T02 工兵构局被收", loaded.ok)
	return s


func _gap(a: Array, b: Array) -> float:
	# 自己算两点直线距离，不借被测规则层的测距函数当标准答案。
	var dx := float(a[0]) - float(b[0])
	var dy := float(a[1]) - float(b[1])
	return sqrt(dx * dx + dy * dy)


func _walk(from: Array, to: Array) -> Dictionary:
	return {"walk": [from, to]}


func _queue_five_and_run() -> void:
	var s = _with_engineer()
	checker.check("T02 暂停", s.set_paused(true).paused, true)
	var paths: Array = [
		[[5, 5], [6, 5]], [[6, 5], [7, 5]], [[7, 5], [8, 5]],
		[[8, 5], [9, 5]], [[9, 5], [10, 5]],
	]
	for i in paths.size():
		var issued: Dictionary = s.issue_order("lead", _walk(paths[i][0], paths[i][1]))
		checker.truth("T02 第 %d 条被收" % (i + 1), issued.ok)
		checker.check("T02 第 %d 条入队后队列长度" % (i + 1), issued.queue_length, i + 1)
		checker.check("T02 第 %d 条入队后 tick" % (i + 1), s.snapshot().tick, 0)

	var sixth: Dictionary = s.issue_order("lead", _walk([10, 5], [11, 5]))
	checker.check("T02 第六条被拒", sixth.ok, false)
	checker.check("T02 第六条的原因", sixth.reason, "queue_full")
	checker.check("T02 第六条后队列长度", sixth.queue_length, 5)
	var held: Array = s.snapshot().squad.lead.queue
	checker.check("T02 被拒后仍是五条", held.size(), 5)
	for i in 5:
		if held.size() > i:
			checker.check("T02 被拒后第 %d 条没变" % (i + 1), held[i],
				_walk(paths[i][0], paths[i][1]))
		else:
			checker.check("T02 被拒后第 %d 条没变" % (i + 1),
				"队列 %d 条" % held.size(), "队列至少 %d 条" % (i + 1))

	var pulled: Dictionary = s.withdraw_last("lead")
	checker.truth("T02 撤掉最后一条", pulled.ok)
	checker.check("T02 撤回后队列长度", pulled.queue_length, 4)
	var left: Array = s.snapshot().squad.lead.queue
	checker.check("T02 撤回后剩四条", left.size(), 4)
	for i in 4:
		if left.size() > i:
			checker.check("T02 撤回后第 %d 条还在原位" % (i + 1), left[i],
				_walk(paths[i][0], paths[i][1]))
		else:
			checker.check("T02 撤回后第 %d 条还在原位" % (i + 1),
				"队列 %d 条" % left.size(), "队列至少 %d 条" % (i + 1))
	checker.check("T02 排令撤令都没推时间", s.snapshot().tick, 0)

	s.set_paused(false)
	var stops: Array = [[6.0, 5.0], [7.0, 5.0], [8.0, 5.0], [9.0, 5.0]]
	var ticks: Array = [20, 40, 60, 80]
	var closest := 999.0
	var a_strayed := 0
	var targeted := 0
	for i in 80:
		s.step()
		var snap: Dictionary = s.snapshot()
		closest = minf(closest, _gap(snap.squad.lead.pos, snap.enemies[0].pos))
		if snap.enemies[0].state != "巡逻":
			a_strayed += 1
		for enemy in snap.enemies:
			if enemy.target != null:
				targeted += 1
		if (i + 1) in ticks:
			var seg: int = ticks.find(i + 1)
			checker.check("T02 第 %d 步队长位置" % (i + 1), snap.squad.lead.pos, stops[seg])
			checker.check("T02 第 %d 步 tick" % (i + 1), snap.tick, ticks[seg])
	checker.check("T02 八十步里队长离 a 至少五格", closest >= 5.0, true)
	checker.check("T02 八十步里 a 一直巡逻", a_strayed, 0)
	checker.check("T02 八十步里没人盯上队长", targeted, 0)

	var done: Dictionary = s.snapshot().squad.lead
	checker.check("T02 走完后队列空", done.queue_length, 0)
	checker.check("T02 走完后没有当前指令", done.order, null)
	checker.check("T02 走完后 tick", s.snapshot().tick, 80)


func _immediate_clears_queue() -> void:
	var s = _with_engineer()
	s.set_paused(true)
	for path in [[[5, 5], [6, 5]], [[6, 5], [7, 5]], [[7, 5], [8, 5]]]:
		checker.truth("T02 清队前排令被收", s.issue_order("lead", _walk(path[0], path[1])).ok)
	checker.check("T02 清队前队列长度", s.withdraw_last("lead").queue_length, 2)

	s.set_paused(false)
	var issued: Dictionary = s.issue_order("lead", {"walk": [[5, 5], [8, 5]]})
	checker.truth("T02 即时指令被收", issued.ok)
	checker.check("T02 即时指令后队列长度", issued.queue_length, 0)
	var snap: Dictionary = s.snapshot()
	checker.check("T02 即时指令清空队列", snap.squad.lead.queue, [])
	checker.check("T02 即时指令替换当前指令", snap.squad.lead.order, {"walk": [[5, 5], [8, 5]]})

	s.advance(60)
	snap = s.snapshot()
	checker.check("T02 即时指令走完后位置", snap.squad.lead.pos, [8.0, 5.0])
	checker.check("T02 即时指令走完后 tick", snap.tick, 60)


func _toggle_in_queue() -> void:
	var s = _with_engineer()
	s.set_paused(true)
	checker.truth("T02 排队第一条移动", s.issue_order("lead", _walk([5, 5], [6, 5])).ok)
	checker.truth("T02 排队开关手电", s.issue_order("lead", {"toggle_flashlight": true}).ok)
	checker.truth("T02 排队第三条移动", s.issue_order("lead", _walk([6, 5], [7, 5])).ok)
	checker.check("T02 排完三条", s.snapshot().squad.lead.queue_length, 3)

	s.set_paused(false)
	s.advance(20)
	var snap: Dictionary = s.snapshot()
	checker.check("T02 二十步后队长位置", snap.squad.lead.pos, [6.0, 5.0])
	checker.check("T02 二十步后手电还开着", snap.squad.lead.flashlight, true)
	checker.check("T02 二十步后还剩两条", snap.squad.lead.queue_length, 2)

	s.advance(1)
	snap = s.snapshot()
	checker.check("T02 第二十一步队长位置", snap.squad.lead.pos, [6.05, 5])
	checker.check("T02 第二十一步手电关了", snap.squad.lead.flashlight, false)
	checker.check("T02 第二十一步队列取空", snap.squad.lead.queue_length, 0)
	checker.check("T02 第二十一步 tick", snap.tick, 21)

	s.advance(19)
	snap = s.snapshot()
	checker.check("T02 第四十步队长位置", snap.squad.lead.pos, [7.0, 5.0])
	checker.check("T02 第四十步 tick", snap.tick, 40)


func _toggle_when_running() -> void:
	var s = _with_engineer()
	s.set_paused(true)
	checker.truth("T02 排队长移动", s.issue_order("lead", _walk([5, 5], [8, 5])).ok)
	checker.truth("T02 排队接续移动", s.issue_order("lead", _walk([8, 5], [9, 5])).ok)

	s.set_paused(false)
	s.advance(10)
	var snap: Dictionary = s.snapshot()
	checker.check("T02 走十步队长位置", snap.squad.lead.pos, [5.5, 5])

	var toggled: Dictionary = s.issue_order("lead", {"toggle_flashlight": true})
	checker.truth("T02 走着也能直接开关手电", toggled.ok)
	snap = s.snapshot()
	checker.check("T02 开关手电不推时间", snap.tick, 10)
	checker.check("T02 开关手电立即翻转", snap.squad.lead.flashlight, false)
	checker.check("T02 开关手电不动当前指令", snap.squad.lead.order, {"walk": [[5, 5], [8, 5]]})
	checker.check("T02 开关手电不清队列", snap.squad.lead.queue_length, 1)

	s.advance(70)
	snap = s.snapshot()
	checker.check("T02 两条走完后队长位置", snap.squad.lead.pos, [9, 5])
	checker.check("T02 两条走完后 tick", snap.tick, 80)


func _start_check() -> void:
	# 暂停时 run_order 直接拒，恢复后才真的走。
	var s = Sim.new(20261229)
	s.set_paused(true)
	var rejected: Dictionary = s.run_order("lead", {"walk": [[5, 5], [6, 5]]}, 20)
	checker.check("T02 暂停时 run_order 被拒", rejected.ok, false)
	checker.check("T02 暂停时 run_order 原因", rejected.reason, "paused")
	checker.check("T02 暂停时 run_order 推进步数", rejected.advanced, 0)
	checker.check("T02 暂停时 run_order 不动人", s.snapshot().squad.lead.pos, [5, 5])

	s.set_paused(false)
	var accepted: Dictionary = s.run_order("lead", {"walk": [[5, 5], [6, 5]]}, 20)
	checker.truth("T02 恢复后 run_order 被收", accepted.ok)
	checker.check("T02 恢复后推进步数", accepted.advanced, 20)
	checker.check("T02 恢复后队长位置", s.snapshot().squad.lead.pos, [6.0, 5.0])

	# 起点差 0.011 格拒掉，差 0.01 格算对上，首点不搬人。
	var a = Sim.new(20261229)
	var off: Dictionary = a.run_order("lead", {"walk": [[5.011, 5], [6, 5]]}, 0)
	checker.check("T02 差 0.011 格被拒", off.ok, false)
	checker.check("T02 差 0.011 格的原因", off.reason, "start_mismatch")
	checker.check("T02 差 0.011 格推进步数", off.advanced, 0)
	var on: Dictionary = a.run_order("lead", {"walk": [[5.01, 5], [6, 5]]}, 0)
	checker.truth("T02 差 0.01 格被收", on.ok)
	checker.check("T02 差 0.01 格不挪人", a.snapshot().squad.lead.pos, [5, 5])
	checker.check("T02 差 0.01 格不推时间", a.snapshot().tick, 0)

	# 暂停时两条都排上，松开第一步跳过错的那条，接着做对的那条。
	var b = Sim.new(20261229)
	b.set_paused(true)
	checker.truth("T02 错起点也能先排上",
		b.issue_order("lead", {"walk": [[5.011, 5], [6, 5]]}).ok)
	checker.truth("T02 对起点也排上",
		b.issue_order("lead", {"walk": [[5.01, 5], [6, 5]]}).ok)
	checker.check("T02 两条都排上", b.snapshot().squad.lead.queue_length, 2)
	b.set_paused(false)
	checker.check("T02 第一步推进", b.step(), true)
	checker.check("T02 跳过错项后位置", b.snapshot().squad.lead.pos, [5.05, 5])
	checker.check("T02 跳过错项后 tick", b.snapshot().tick, 1)
	var log: Array = b.snapshot().order_log
	checker.check("T02 错项和接着开始的都记一条", log.size(), 2)
	if log.size() >= 1:
		checker.check("T02 错项跳过的事件", log[0].event, "skipped")
		checker.check("T02 错项跳过的原因", log[0].reason, "start_mismatch")
	else:
		checker.check("T02 错项跳过的事件", "日志 %d 条" % log.size(), "日志至少 1 条")
		checker.check("T02 错项跳过的原因", "日志 %d 条" % log.size(), "日志至少 1 条")
	if log.size() >= 2:
		checker.check("T02 接着那条记成开始", log[1].event, "accepted")
		checker.check("T02 接着那条没有原因", log[1].reason, "")
	else:
		checker.check("T02 接着那条记成开始", "日志 %d 条" % log.size(), "日志至少 2 条")
		checker.check("T02 接着那条没有原因", "日志 %d 条" % log.size(), "日志至少 2 条")


func _three_queues() -> void:
	# 三个人各排五条，第六次都拒；撤队长的不碰另外两人。
	var s = Sim.new(20261229)
	s.set_paused(true)
	var starts := {"lead": [5, 5], "medic": [3, 5], "engineer": [8, 5]}
	for id in ["lead", "medic", "engineer"]:
		var from: Array = starts[id]
		var to: Array = [int(from[0]) + 1, from[1]]
		for i in 5:
			var issued: Dictionary = s.issue_order(id, _walk(from, to))
			checker.truth("T02 %s 第 %d 条被收" % [id, i + 1], issued.ok)
			checker.check("T02 %s 第 %d 条入队后长度" % [id, i + 1],
				issued.queue_length, i + 1)
		var sixth: Dictionary = s.issue_order(id,
			_walk(to, [int(to[0]) + 1, to[1]]))
		checker.check("T02 %s 第六条被拒" % id, sixth.ok, false)
		checker.check("T02 %s 第六条的原因" % id, sixth.reason, "queue_full")
		checker.check("T02 %s 第六条后长度" % id, sixth.queue_length, 5)

	var pulled: Dictionary = s.withdraw_last("lead")
	checker.truth("T02 撤队长的一条", pulled.ok)
	checker.check("T02 撤后队长剩四条", pulled.queue_length, 4)
	var snap: Dictionary = s.snapshot()
	checker.check("T02 队长的队列长度", snap.squad.lead.queue_length, 4)
	checker.check("T02 队长的队列条数", snap.squad.lead.queue.size(), 4)
	checker.check("T02 医护不受影响", snap.squad.medic.queue_length, 5)
	checker.check("T02 工兵不受影响", snap.squad.engineer.queue_length, 5)
	checker.check("T02 医护五条原样", snap.squad.medic.queue,
		[_walk([3, 5], [4, 5]), _walk([3, 5], [4, 5]), _walk([3, 5], [4, 5]),
			_walk([3, 5], [4, 5]), _walk([3, 5], [4, 5])])
	checker.check("T02 工兵五条原样", snap.squad.engineer.queue,
		[_walk([8, 5], [9, 5]), _walk([8, 5], [9, 5]), _walk([8, 5], [9, 5]),
			_walk([8, 5], [9, 5]), _walk([8, 5], [9, 5])])
	checker.check("T02 排满撤一也不推时间", snap.tick, 0)


func _withdraw_reasons() -> void:
	# 已结算排在最前，队员名不对其次，然后才是没暂停、队列为空。
	var s = Sim.new(20261229)
	checker.check("T02 没暂停撤回拒", s.withdraw_last("lead").reason, "not_paused")
	checker.check("T02 没暂停撤回原因先于空队列",
		s.withdraw_last("trapped").reason, "bad_order")
	s.set_paused(true)
	checker.check("T02 暂停撤空队列", s.withdraw_last("lead").reason, "queue_empty")
	checker.check("T02 暂停撤不存在的队员", s.withdraw_last("trapped").reason, "bad_order")

	var ended = Sim.new(20261229)
	checker.truth("T02 结算局面可构造", ended.load_layout({"tick": 36000}).ok)
	ended.advance(1)
	checker.check("T02 结算局面已输", ended.snapshot().reason, "timeout")
	checker.check("T02 结算后撤回先报已结束", ended.withdraw_last("lead").reason, "ended")
	checker.check("T02 结算后撤回怪名也报已结束",
		ended.withdraw_last("trapped").reason, "ended")
	checker.check("T02 结算后下令也报已结束",
		ended.issue_order("lead", _walk([5, 5], [6, 5])).reason, "ended")


func _bad_layout_orders() -> void:
	# 构局里的当前指令和队列项都要按指令格式先验，非法项当场拒绝。
	var s = Sim.new(20261229)
	var before: Dictionary = s.snapshot()
	var bad_layouts: Array = [
		{"squad": {"lead": {"order": {"fly": 1}}}},
		{"squad": {"lead": {"order": {"fly": 1}, "order_progress": -5, "queue": ["bad"]}}},
		{"squad": {"lead": {"queue": ["bad"]}}},
	]
	for i in bad_layouts.size():
		var res: Dictionary = s.load_layout(bad_layouts[i])
		checker.check("T02 构局非法指令第 %d 条被拒" % (i + 1), res.ok, false)
		checker.truth("T02 构局非法指令第 %d 条带错误" % (i + 1), res.errors.size() > 0)
		checker.check("T02 构局非法指令第 %d 条后原局不变" % (i + 1), s.snapshot(), before)


func _run_order_reasons() -> void:
	var s = Sim.new(20261229)
	s.set_paused(true)
	var wrong: Dictionary = s.run_order("lead", {"pull_breaker": true}, 1)
	checker.check("T02 暂停时越权的 run_order 被拒", wrong.ok, false)
	checker.check("T02 暂停时越权的 run_order 先报角色", wrong.reason, "wrong_unit")
	checker.check("T02 暂停时越权的 run_order 不推进", wrong.advanced, 0)

	var bad: Dictionary = s.run_order("lead", {"walk": [[5, 5], [6, 5]]}, -1)
	checker.check("T02 暂停时负步数的 run_order 被拒", bad.ok, false)
	checker.check("T02 暂停时负步数的 run_order 先报格式", bad.reason, "bad_order")
	checker.check("T02 暂停时负步数的 run_order 不推进", bad.advanced, 0)

	var downed = Sim.new(20261229)
	downed.load_layout({"paused": true, "squad": {"medic": {"down": true}}})
	var down: Dictionary = downed.run_order("medic", {"revive": "lead"}, 1)
	checker.check("T02 暂停时倒地下令被拒", down.ok, false)
	checker.check("T02 暂停时倒地下令先报倒地", down.reason, "unit_down")
	checker.check("T02 暂停时倒地下令不推进", down.advanced, 0)

	var ok_paused: Dictionary = s.run_order("lead", {"walk": [[5, 5], [6, 5]]}, 1)
	checker.check("T02 暂停时合法 run_order 仍报暂停", ok_paused.reason, "paused")
	checker.check("T02 暂停时合法 run_order 不推进", ok_paused.advanced, 0)
	checker.check("T02 暂停时合法 run_order 不入队", s.snapshot().squad.lead.queue_length, 0)


func _wrong_type_toggle() -> void:
	var s = Sim.new(20261229)
	var bad: Dictionary = s.issue_order("lead", {"toggle_flashlight": "false"})
	checker.check("T02 字符串开关被拒", bad.ok, false)
	checker.check("T02 字符串开关的原因", bad.reason, "bad_order")
	checker.check("T02 字符串开关不翻灯", s.snapshot().squad.lead.flashlight, true)
	checker.check("T02 字符串开关不推时间", s.snapshot().tick, 0)

	var bad_key: Dictionary = s.issue_order("lead", {8: true})
	checker.check("T02 非字符串键被拒", bad_key.ok, false)
	checker.check("T02 非字符串键的原因", bad_key.reason, "bad_order")
	checker.check("T02 非字符串键不动局面", s.snapshot().squad.lead.flashlight, true)


func _float_steps() -> void:
	var s = Sim.new(20261229)
	var values: Array = [0.5, -0.1, 1.9]
	for value in values:
		var res: Dictionary = s.call("run_order", "lead", {"toggle_flashlight": true}, value)
		checker.check("T02 步数 %s 被拒" % str(value), res.ok, false)
		checker.check("T02 步数 %s 的原因" % str(value), res.reason, "bad_order")
		checker.check("T02 步数 %s 不推进" % str(value), res.advanced, 0)
		checker.check("T02 步数 %s 不翻灯" % str(value), s.snapshot().squad.lead.flashlight, true)
		checker.check("T02 步数 %s 不推时间" % str(value), s.snapshot().tick, 0)


func _order_log_events() -> void:
	var s = Sim.new(20261229)
	checker.truth("T02 日志用例下令", s.issue_order("lead", {"walk": [[5, 5], [5.1, 5]]}).ok)
	s.advance(1)
	var first: Array = s.snapshot().order_log
	checker.check("T02 移动头一步只记开始", first.size(), 1)
	if first.size() >= 1:
		checker.check("T02 移动头一步的事件", first[0].event, "accepted")
		checker.check("T02 移动头一步的队员", first[0].unit, "lead")
		checker.check("T02 移动头一步无原因", first[0].reason, "")
	else:
		checker.check("T02 移动头一步的事件", "日志 %d 条" % first.size(), "日志至少 1 条")
		checker.check("T02 移动头一步的队员", "日志 %d 条" % first.size(), "日志至少 1 条")
		checker.check("T02 移动头一步无原因", "日志 %d 条" % first.size(), "日志至少 1 条")
	s.advance(1)
	var second: Array = s.snapshot().order_log
	checker.check("T02 移动做完记完成", second.size(), 1)
	if second.size() >= 1:
		checker.check("T02 移动做完的事件", second[0].event, "completed")
		checker.check("T02 移动做完无原因", second[0].reason, "")
	else:
		checker.check("T02 移动做完的事件", "日志 %d 条" % second.size(), "日志至少 1 条")
		checker.check("T02 移动做完无原因", "日志 %d 条" % second.size(), "日志至少 1 条")

	var t = Sim.new(20261229)
	t.set_paused(true)
	checker.truth("T02 日志用例排手电", t.issue_order("lead", {"toggle_flashlight": true}).ok)
	t.set_paused(false)
	t.advance(1)
	var toggle_log: Array = t.snapshot().order_log
	checker.check("T02 排队手电当步两条日志", toggle_log.size(), 2)
	if toggle_log.size() >= 1:
		checker.check("T02 排队手电先记开始", toggle_log[0].event, "accepted")
	else:
		checker.check("T02 排队手电先记开始",
			"日志 %d 条" % toggle_log.size(), "日志至少 1 条")
	if toggle_log.size() >= 2:
		checker.check("T02 排队手电再记完成", toggle_log[1].event, "completed")
		checker.check("T02 排队手电完成无原因", toggle_log[1].reason, "")
	else:
		checker.check("T02 排队手电再记完成",
			"日志 %d 条" % toggle_log.size(), "日志至少 2 条")
		checker.check("T02 排队手电完成无原因",
			"日志 %d 条" % toggle_log.size(), "日志至少 2 条")
	checker.check("T02 排队手电当步翻转", t.snapshot().squad.lead.flashlight, false)

	var u = Sim.new(20261229)
	u.advance(1)
	checker.check("T02 直接下即时手电前没有日志", u.snapshot().order_log, [])
	checker.truth("T02 直接下即时手电被收", u.issue_order("lead", {"toggle_flashlight": true}).ok)
	checker.check("T02 直接下即时手电不记日志", u.snapshot().order_log, [])
	checker.check("T02 直接下即时手电不推时间", u.snapshot().tick, 1)
