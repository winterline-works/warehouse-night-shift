class_name SimInspectChase
extends RefCounted

# 听见声音以后走过去查看、在声源处数满 360 步，以及看见目标以后的追击移动。
# 看见开火和丢目标返回巡逻不在这里，留在 sim.gd。

const Constants = preload("res://sim/constants.gd")
const Sound = preload("res://sim/sound.gd")
const EPS := Constants.EPS


static func enter_inspect(enemy: Dictionary, source: Array) -> void:
	# 转去查看最新声源：计时清零，朝向照听见之前的样子，丢目标的账一并抹掉。
	enemy.state = "查看"
	enemy.sound_point = [float(source[0]), float(source[1])]
	enemy.inspect_ticks = 0
	enemy.target = null
	enemy.aim_ticks = 0
	enemy.fire_cooldown = 0
	enemy.lost_elapsed = 0
	enemy.search_ticks = 0
	enemy.last_seen = null
	enemy.lost_pos = null


static func enter_chase(enemy: Dictionary) -> void:
	# 看见人就切到追击，把查看和返回留下的计时清掉。
	# 这个函数只管判断阶段，不碰朝向；转身在调用方的追击更新阶段做，
	# 因为判断看见之前不能先转向新目标。
	enemy.state = "追击"
	enemy.inspect_ticks = 0
	enemy.sound_point = null
	enemy.lost_elapsed = 0
	enemy.search_ticks = 0
	enemy.last_seen = null
	enemy.lost_pos = null


static func tick_inspect(enemy: Dictionary) -> void:
	# 本步开始前就站在声源上才数这一步；满 360 步当步清计时转返回。
	enemy.inspect_ticks = int(enemy.inspect_ticks) + 1
	if int(enemy.inspect_ticks) >= Constants.INSPECT_DURATION:
		enter_return(enemy)


static func enter_return(enemy: Dictionary) -> void:
	# 查看够时间了，下一步起步回锚点，没有丢目标的计时。
	enemy.state = "返回"
	enemy.inspect_ticks = 0
	enemy.sound_point = null
	enemy.lost_elapsed = 0
	enemy.search_ticks = 0
	enemy.last_seen = null
	enemy.lost_pos = null


static func listen(host, enemy: Dictionary, sounds: Array, lost_now: bool,
		start_pos: Variant) -> void:
	# 先看人再听声：这一步刚丢了目标的先不听，已有目标的也不改去查看。
	if enemy.target != null or enemy.state == "追击" or enemy.state == "开火":
		return
	if lost_now:
		return
	var best: Variant = pick_sound(host, enemy, sounds)
	if best != null:
		# 换到新声源，计时从 0 数起，这一步不加。
		enter_inspect(enemy, best.pos)
		return
	if enemy.state != "查看":
		return
	if start_pos == null:
		return
	if host.distance(start_pos, enemy.sound_point) <= EPS:
		tick_inspect(enemy)


static func pick_sound(host, enemy: Dictionary, sounds: Array) -> Variant:
	# 听见的声源里挑最近的；一样近就照队长、医护、工兵的先后。
	var best: Variant = null
	var best_gap := INF
	for sound in sounds:
		if not Sound.heard(host, sound.pos, str(sound.gait), enemy.pos):
			continue
		var gap: float = host.distance(sound.pos, enemy.pos)
		if gap < best_gap - EPS:
			best_gap = gap
			best = sound
	return best


static func move_inspect(host, enemy: Dictionary) -> void:
	if enemy.sound_point == null:
		return
	# 有路就绕过去，声源那格被人占着就走到边上看，不硬挤进去。
	walk_toward(host, enemy, enemy.sound_point, Constants.INSPECT_SPEED, null,
		host._enemy_route(enemy, enemy.sound_point))


static func move_chase(host, enemy: Dictionary) -> void:
	# 目标是上一步看见的位置；构局直接摆出来的追击没有那个记录，就朝目标此刻的位置走。
	var goal: Variant = host._chase_goal(enemy)
	if goal == null:
		return
	walk_toward(host, enemy, goal, Constants.CHASE_SPEED, enemy.anchor)


static func walk_toward(host, enemy: Dictionary, goal: Array, budget: float,
		anchor: Variant, planned: Array = []) -> void:
	# 直走不通就经可走格中心绕，路段之间把剩下的移动量接着用；走不动就等。
	var path: Array = planned if not planned.is_empty() else host._connect_points(enemy.pos, goal)
	var remaining: float = budget
	var guard := 0
	while remaining > EPS and guard < 32 and path.size() >= 2:
		guard += 1
		var point: Array = path[1]
		if host.distance(enemy.pos, point) <= EPS:
			path.remove_at(0)
			continue
		var moved: float = advance_along(host, enemy, point, remaining, anchor)
		if moved <= EPS:
			return
		remaining -= moved
		if host.distance(enemy.pos, point) <= EPS:
			path.remove_at(0)
		else:
			return


static func advance_along(host, enemy: Dictionary, point: Array, amount: float,
		anchor: Variant) -> float:
	# 朝一个路点走一小段；追出去不能越过锚点 6 格，越界就沿本步线段截断。
	var from: Array = enemy.pos
	var gap: float = host.distance(from, point)
	if gap <= EPS:
		return 0.0
	var travel: float = minf(amount, gap)
	var next: Array = [float(from[0]) + (float(point[0]) - float(from[0])) * travel / gap,
		float(from[1]) + (float(point[1]) - float(from[1])) * travel / gap]
	if anchor != null:
		var here: float = host.distance(from, anchor)
		if here <= Constants.CHASE_MAX_DISTANCE + EPS:
			if host.distance(next, anchor) > Constants.CHASE_MAX_DISTANCE + EPS:
				var cut: Variant = cut_to_circle(from, next, anchor)
				if cut == null:
					return 0.0
				next = cut
				travel = host.distance(from, next)
				if travel <= EPS:
					return 0.0
		elif host.distance(next, anchor) >= here - EPS:
			# 起点已经在圈外，只许往锚点这边靠。
			return 0.0
	var result: Array = host._move_enemy_line(enemy, next, travel)
	if not result[0]:
		return 0.0
	return travel


static func cut_to_circle(from: Array, to: Array, anchor: Array) -> Variant:
	# 在 from 到 to 这条线段上找离锚点正好 6 格的那个点。
	var limit: float = Constants.CHASE_MAX_DISTANCE
	var dx: float = float(to[0]) - float(from[0])
	var dy: float = float(to[1]) - float(from[1])
	var fx: float = float(from[0]) - float(anchor[0])
	var fy: float = float(from[1]) - float(anchor[1])
	var a: float = dx * dx + dy * dy
	if a <= EPS:
		return null
	var b: float = 2.0 * (fx * dx + fy * dy)
	var c: float = fx * fx + fy * fy - limit * limit
	var disc: float = b * b - 4.0 * a * c
	if disc < 0.0:
		return null
	var root: float = sqrt(maxf(disc, 0.0))
	# 起点正好在圈上时二次方程有两个根，一个是起点自己，一个是往圈外走后的交点；
	# 取线段上靠后的那个根，才不会把截断点算回原地。
	var best: Variant = null
	for t in [(-b - root) / (2.0 * a), (-b + root) / (2.0 * a)]:
		if float(t) >= -EPS and float(t) <= 1.0 + EPS:
			if best == null or float(t) > float(best):
				best = float(t)
	if best == null:
		return null
	var t_value: float = clampf(float(best), 0.0, 1.0)
	return [float(from[0]) + dx * t_value, float(from[1]) + dy * t_value]
