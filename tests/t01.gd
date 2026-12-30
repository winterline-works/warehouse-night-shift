extends RefCounted

# T01 默认开局核对、暂停 300 步全部冻结，以及暂停与中弹撞在同一步。

var Sim = null
var checker = null


func _init(sim_script, common) -> void:
	Sim = sim_script
	checker = common


class CountingSim extends "res://sim/sim.gd":
	# 记下 advance 实际向 step 发了几次请求。
	var calls := 0

	func step() -> bool:
		calls += 1
		return super.step()


func check() -> int:
	checker.section("T01 默认开局")
	_opening()
	checker.section("T01 暂停三百步冻结")
	_pause_freeze()
	checker.section("T01 暂停和中弹撞在同一步")
	_pause_and_hit()
	checker.section("T01 暂停时 advance 仍发起每一次步请求")
	_advance_counts_requests()
	checker.section("T01 结算后不能改变暂停")
	_paused_after_end()
	return checker.finish("T01")


func _opening() -> void:
	var s = Sim.new(20261229)
	var snap: Dictionary = s.snapshot()
	checker.check("T01 开局 tick", snap.tick, 0)
	checker.check("T01 开局 paused", snap.paused, false)
	checker.check("T01 开局 game_index", snap.game_index, 1)
	checker.check("T01 开局 result", snap.result, "playing")
	checker.check("T01 开局 remaining_ticks", snap.remaining_ticks, 36000)
	checker.check("T01 开局 remaining_seconds", snap.remaining_seconds, 600)

	var spots := {"lead": [5, 5], "medic": [3, 5], "engineer": [8, 5]}
	for id in _squad_ids():
		var unit: Dictionary = snap.squad[id]
		checker.check("T01 开局 %s 位置" % id, unit.pos, spots[id])
		checker.check("T01 开局 %s 生命" % id, unit.hp, 100)
		checker.check("T01 开局 %s 站着" % id, unit.down, false)
		checker.check("T01 开局 %s 队列空" % id, unit.queue, [])
	checker.check("T01 开局 队长手电开", snap.squad.lead.flashlight, true)
	checker.check("T01 开局 医护扶人剩余", snap.squad.medic.revive_left, 2)

	var trapped: Dictionary = snap.trapped
	checker.check("T01 开局 被困者位置", trapped.pos, [3, 15])
	checker.check("T01 开局 被困者生命", trapped.hp, 80)
	checker.check("T01 开局 被困者站着", trapped.down, false)
	checker.check("T01 开局 被困者未获救", trapped.freed, false)
	checker.check("T01 开局 被困者所在", trapped.location, "trap_room")

	# 八名敌人的位置、朝向、状态、锚点和路线都照 3.1 的表。
	var table: Array = [
		{"pos": [5, 10], "facing": "south", "anchor": [5, 10], "route": [[5, 10]]},
		{"pos": [20, 5], "facing": "south", "anchor": [20, 5], "route": [[20, 5]]},
		{"pos": [9, 14], "facing": "east", "anchor": [9, 14], "route": [[9, 14], [15, 14]]},
		{"pos": [8, 9], "facing": "west", "anchor": [8, 9], "route": [[8, 9]]},
		{"pos": [19, 16], "facing": "north", "anchor": [19, 16], "route": [[19, 16]]},
		{"pos": [22, 16], "facing": "north", "anchor": [22, 16], "route": [[22, 16]]},
		{"pos": [24, 14], "facing": "west", "anchor": [24, 14], "route": [[24, 14]]},
		{"pos": [15, 9], "facing": "east", "anchor": [15, 9], "route": [[15, 9], [20, 9]]},
	]
	var names: Array = ["a", "b", "c", "d", "e", "f", "g", "h"]
	checker.check("T01 八名敌人", snap.enemies.size(), 8)
	for i in table.size():
		var enemy: Dictionary = snap.enemies[i]
		var want: Dictionary = table[i]
		checker.check("T01 敌人 %s 编号" % names[i], enemy.id, names[i])
		checker.check("T01 敌人 %s 位置" % names[i], enemy.pos, want.pos)
		checker.check("T01 敌人 %s 朝向" % names[i], enemy.facing, want.facing)
		checker.check("T01 敌人 %s 状态" % names[i], enemy.state, "巡逻")
		checker.check("T01 敌人 %s 锚点" % names[i], enemy.anchor, want.anchor)
		checker.check("T01 敌人 %s 路线" % names[i], enemy.route, want.route)
	var seen: Array = []
	for enemy in snap.enemies:
		seen.append(enemy.seen_by_squad)
	checker.check("T01 开局被队员看见的敌人", seen,
		[true, false, false, false, false, false, false, false])

	checker.check("T01 开局总闸", snap.breaker_pulled, false)
	checker.check("T01 开局 D 状态", snap.doors[0].state, "closed")
	checker.check("T01 开局 L 状态", snap.doors[1].state, "locked")
	checker.check("T01 开局子弹", snap.bullets, [])

	var rows: Array = s.map_rows()
	checker.check("T01 地图行数", rows.size(), 18)
	var widths_ok := true
	for row in rows:
		if String(row).length() != 28:
			widths_ok = false
	checker.check("T01 地图每行 28 字符", widths_ok, true)
	checker.check("T01 地图 [20,3]", String(rows[3])[20], "#")
	checker.check("T01 地图 [20,13]", String(rows[13])[20], ".")
	checker.check("T01 地图 [5,7]", String(rows[7])[5], ".")
	checker.check("T01 地图 [12,7]", String(rows[7])[12], "D")
	checker.check("T01 地图 [7,15]", String(rows[15])[7], "L")


func _squad_ids() -> Array:
	return ["lead", "medic", "engineer"]


func _pause_freeze() -> void:
	# 摆一个有活动计时、有目标、还有飞行中子弹的局面，暂停后谁都不许动。
	var s = Sim.new(20261229)
	var loaded: Dictionary = s.load_layout({
		"enemies": {
			"h": {"pos": [15, 9], "state": "返回", "anchor": [15, 9],
				"route": [[15, 9], [20, 9]], "route_index": 0,
				"lost_elapsed": 120, "search_ticks": 60,
				"last_seen": [18, 9], "lost_pos": [17, 9]},
			"g": {"pos": [24, 14], "state": "开火", "target": "lead",
				"aim_ticks": 48, "fire_cooldown": 10, "facing": "west"},
			"a": {"pos": [5, 9], "state": "查看", "sound_point": [5, 9],
				"inspect_ticks": 50},
		},
		"squad": {"lead": {"pos": [21, 14], "hp": 100}},
		"bullets": [{"pos": [21.6, 14], "vel": [-0.2, 0]}],
	})
	checker.truth("T01 暂停冻结构局被收", loaded.ok)

	s.set_paused(true)
	var baseline: Dictionary = s.snapshot()
	checker.check("T01 按下暂停后 paused", baseline.paused, true)
	var base_digest := _digest(baseline)

	var advanced := 0
	var drift := 0
	for i in 300:
		if s.step():
			advanced += 1
		if _digest(s.snapshot()) != base_digest:
			drift += 1
	checker.check("T01 三百次步请求实际推进", advanced, 0)
	checker.check("T01 三百次步请求无一格变动", drift, 0)

	var snap: Dictionary = s.snapshot()
	checker.check("T01 暂停后 tick", snap.tick, 0)
	checker.check("T01 暂停后 remaining_ticks", snap.remaining_ticks, 36000)
	checker.check("T01 暂停后 paused", snap.paused, true)
	_check_frozen(snap, baseline)

	checker.check("T01 暂停后 h 丢失计时", s.guard(7).lost_elapsed, 120)
	checker.check("T01 暂停后 h 搜寻计时", s.guard(7).search_ticks, 60)
	checker.check("T01 暂停后 h 位置", s.guard(7).pos, [15, 9])
	checker.check("T01 暂停后 g 冷却", s.guard(6).fire_cooldown, 10)
	checker.check("T01 暂停后 g 瞄准", s.guard(6).aim_ticks, 48)
	checker.check("T01 暂停后 a 查看计时", s.guard(0).inspect_ticks, 50)
	if snap.bullets.size() >= 1:
		checker.check("T01 暂停后子弹位置", snap.bullets[0].pos, [21.6, 14])
	else:
		checker.check("T01 暂停后子弹位置",
			"子弹 %d 条" % snap.bullets.size(), "子弹至少 1 条")
	checker.check("T01 暂停后命中数", snap.shots_hit, 0)


func _check_frozen(snap: Dictionary, baseline: Dictionary) -> void:
	# 全员位置、生命、倒地，所有计时、目标和子弹都和按下暂停那一步一样。
	for id in _squad_ids():
		var unit: Dictionary = snap.squad[id]
		var was: Dictionary = baseline.squad[id]
		checker.check("T01 暂停后 %s 位置" % id, unit.pos, was.pos)
		checker.check("T01 暂停后 %s 生命" % id, unit.hp, was.hp)
		checker.check("T01 暂停后 %s 倒地" % id, unit.down, was.down)
	checker.check("T01 暂停后被困者位置", snap.trapped.pos, baseline.trapped.pos)
	checker.check("T01 暂停后被困者生命", snap.trapped.hp, baseline.trapped.hp)
	checker.check("T01 暂停后被困者倒地", snap.trapped.down, baseline.trapped.down)
	checker.check("T01 暂停后子弹数", snap.bullets.size(), 1)
	if snap.bullets.size() >= 1:
		checker.check("T01 暂停后子弹速度", snap.bullets[0].vel, [-0.2, 0])
	else:
		checker.check("T01 暂停后子弹速度",
			"子弹 %d 条" % snap.bullets.size(), "子弹至少 1 条")


func _digest(snap: Dictionary) -> Dictionary:
	# 十二个单位的位置、八名敌人的计分板和子弹，用来一眼看出有没有冻结住。
	var positions: Array = []
	for id in _squad_ids():
		positions.append(snap.squad[id].pos)
	positions.append(snap.trapped.pos)
	var timers: Array = []
	for enemy in snap.enemies:
		positions.append(enemy.pos)
		timers.append([enemy.aim_ticks, enemy.fire_cooldown, enemy.inspect_ticks,
			enemy.lost_elapsed, enemy.search_ticks, enemy.target, enemy.state])
	var bullets: Array = []
	for bullet in snap.bullets:
		bullets.append([bullet.pos, bullet.vel])
	return {"positions": positions, "timers": timers, "bullets": bullets}


func _pause_and_hit() -> void:
	# 子弹下一步就会飞进队长那一格：暂停时不许结算，恢复后第一步才中一枪。
	var s = Sim.new(20261229)
	var loaded: Dictionary = s.load_layout({
		"squad": {"lead": {"pos": [21, 14], "hp": 100}},
		"bullets": [{"pos": [21.6, 14], "vel": [-0.2, 0]}],
	})
	checker.truth("T01 中弹构局被收", loaded.ok)

	s.set_paused(true)
	checker.check("T01 暂停后推进被挡", s.step(), false)
	var paused_snap: Dictionary = s.snapshot()
	if paused_snap.bullets.size() >= 1:
		checker.check("T01 暂停时子弹不动", paused_snap.bullets[0].pos, [21.6, 14])
	else:
		checker.check("T01 暂停时子弹不动",
			"子弹 %d 条" % paused_snap.bullets.size(), "子弹至少 1 条")
	checker.check("T01 暂停时队长满血", paused_snap.squad.lead.hp, 100)
	checker.check("T01 暂停时命中数", paused_snap.shots_hit, 0)
	checker.check("T01 暂停时 tick", paused_snap.tick, 0)

	s.set_paused(false)
	checker.check("T01 恢复后第一步推进", s.step(), true)
	var hit_snap: Dictionary = s.snapshot()
	checker.check("T01 中弹后队长生命", hit_snap.squad.lead.hp, 60)
	checker.check("T01 中弹后命中数", hit_snap.shots_hit, 1)
	checker.check("T01 中弹后子弹消失", hit_snap.bullets, [])
	checker.check("T01 中弹后 tick", hit_snap.tick, 1)

	s.advance(1)
	var after_snap: Dictionary = s.snapshot()
	checker.check("T01 下一步生命不变", after_snap.squad.lead.hp, 60)
	checker.check("T01 下一步命中数不变", after_snap.shots_hit, 1)


func _advance_counts_requests() -> void:
	var s = CountingSim.new(20261229)
	s.set_paused(true)
	var advanced: int = s.advance(300)
	checker.check("T01 暂停时 advance 返回零", advanced, 0)
	checker.check("T01 暂停时 advance 发起三百次请求", s.calls, 300)
	checker.check("T01 暂停时 advance 后 tick 仍零", s.snapshot().tick, 0)


func _paused_after_end() -> void:
	var s = Sim.new(20261229)
	checker.truth("T01 起点是第三万六千步", s.load_layout({"tick": 36000}).ok)
	checker.check("T01 超时那一步推进", s.step(), true)
	var before: Dictionary = s.snapshot()
	checker.check("T01 超时已结算", [before.result, before.reason], ["lose", "timeout"])
	var tried: Dictionary = s.set_paused(true)
	checker.check("T01 结算后设暂停不改变快照", s.snapshot(), before)
	checker.check("T01 结算后仍是没暂停", s.snapshot().paused, false)
	checker.check("T01 结算后设暂停被拒", tried.get("ok", true), false)
	checker.check("T01 结算后设暂停的原因", tried.get("reason", ""), "ended")
	checker.check("T01 结算后返回的暂停状态", tried.get("paused", true), false)
