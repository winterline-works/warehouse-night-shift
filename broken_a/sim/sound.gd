class_name SimSound
extends RefCounted

# 脚步声：按走法取基础半径，再按沿线真正穿过的阻断格分组打折。
# 这里只算数，不碰局面，也不管谁发出发声指令。

const Constants = preload("res://sim/constants.gd")
const EPS := Constants.EPS


static func step_radius(gait: String) -> float:
	if gait == "run":
		return Constants.SOUND_RADIUS_RUN
	if gait == "walk":
		return Constants.SOUND_RADIUS_WALK
	if gait == "crouch":
		return Constants.SOUND_RADIUS_CROUCH
	return 0.0


static func crossed_cells(host, from: Array, to: Array) -> Array:
	# 线段真正穿过内部的格子，按从声源到敌人的先后排；两端那两格不算。
	var start: Array = host.cell_of(from)
	var finish: Array = host.cell_of(to)
	var lo_x: int = int(floor(minf(float(from[0]), float(to[0]))))
	# 格子的边界在整数加减半格：上界要按四舍五入那一列再往下取，不能只用 floor。
	var hi_x: int = int(floor(maxf(float(from[0]), float(to[0])) + Constants.CELL_HALF))
	var lo_y: int = int(floor(minf(float(from[1]), float(to[1]))))
	var hi_y: int = int(floor(maxf(float(from[1]), float(to[1])) + Constants.CELL_HALF))
	var hits: Array = []
	for x in range(maxi(0, lo_x), mini(Constants.MAP_WIDTH - 1, hi_x) + 1):
		for y in range(maxi(0, lo_y), mini(Constants.MAP_HEIGHT - 1, hi_y) + 1):
			if x == int(start[0]) and y == int(start[1]):
				continue
			if x == int(finish[0]) and y == int(finish[1]):
				continue
			var span: Array = host._cell_interval(from, to, x, y)
			if float(span[1]) - float(span[0]) > EPS and float(span[1]) > EPS \
					and float(span[0]) < 1.0 + EPS:
				hits.append([maxf(float(span[0]), 0.0), [x, y]])
	hits.sort_custom(_closer_first)
	var out: Array = []
	for hit in hits:
		out.append(hit[1])
	return out


static func _closer_first(a: Array, b: Array) -> bool:
	# 先看谁先进格；同一处进格就按格子坐标定先后，免得排序随运行浮动。
	if absf(float(a[0]) - float(b[0])) > EPS:
		return float(a[0]) < float(b[0])
	var ac: Array = a[1]
	var bc: Array = b[1]
	if int(ac[0]) != int(bc[0]):
		return int(ac[0]) < int(bc[0])
	return int(ac[1]) < int(bc[1])


static func wall_count(host, from: Array, to: Array) -> int:
	# 沿线连续的阻断格并成一道墙；中间穿过非阻断格就算下一道。
	var walls := 0
	var inside_wall := false
	for cell in crossed_cells(host, from, to):
		if host._cell_blocked(cell):
			if not inside_wall:
				walls += 1
				inside_wall = true
		else:
			inside_wall = false
	return walls


static func reach(host, source: Array, gait: String, listener: Array) -> float:
	var walls: int = wall_count(host, source, listener)
	return step_radius(gait) / pow(Constants.SOUND_WALL_HALVING, float(walls))


static func heard(host, source: Array, gait: String, listener: Array) -> bool:
	# 折扣后的半径够到听者就算听见，正好相等也算。
	var radius: float = reach(host, source, gait, listener)
	return radius + EPS >= host.distance(source, listener)
