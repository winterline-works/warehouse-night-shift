class_name SimSound
extends RefCounted

# 规则层的脚步声算法。
# 负责：按走法取基础半径、沿线穿过哪些格、连续阻断格并成几道墙、
# 按穿墙道数打折后的半径、以及某个敌人听没听见。
# 对应 REQUIREMENTS.md 2.6「声音怎么穿墙」，数值取自 2.2 与
# sim/constants.gd（SOUND_RADIUS_*、SOUND_WALL_HALVING、EPS）。
#
# 这里只算数，不读写整局状态，也不管谁该发脚步声（那是 sim.gd 的事）。
# host 是 sim.gd 的 Sim 实例，下面几个函数借它查地形和量距离，能直接用的
# 现成工具：host.cell_of(pos) 取格、host.distance(a, b) 量直线距离、
# host._cell_blocked(cell) 判阻断格、
# host._cell_interval(a, b, cx, cy) 求线段落在一格内部的参数区间。
# 用 host._cell_blocked 之前，先调 host._ensure_grid() 让它把阻断格表备好。

const Constants = preload("res://sim/constants.gd")
const EPS := Constants.EPS


static func step_radius(gait: String) -> float:
	# 按走法取脚步声的基础半径（不含穿墙折扣）。
	# gait：走法名，只有 run、walk、crouch 三种；不认识的值返回 0。
	# 返回格数。不改任何状态。
	return 0.0


static func crossed_cells(host, from: Array, to: Array) -> Array:
	# 从声源 from 到听者 to 这条线段真正穿过内部的格子。
	# host：Sim 实例；from、to：[x, y] 两个坐标点，from 是声源。
	# 起点和终点各按 host.cell_of 归格；返回 [[cx, cy], ...]，只含中间那些格，
	# 不含 from 和 to 自己所在的格，按从声源到听者的先后排。
	# 起点和终点归到同一格时中间没有格子，返回空数组。不改任何状态。
	return []


static func wall_count(host, from: Array, to: Array) -> int:
	# 这条线段上算几道墙：阻断格按 2.6 的并墙规则合并后计数。
	# host：Sim 实例；from、to：两个坐标点。
	# 数墙前先调 host._ensure_grid() 备好阻断格表，再用 host._cell_blocked。
	# 返回整数道数。不改任何状态。
	return 0


static func reach(host, source: Array, gait: String, listener: Array) -> float:
	# 按走法和穿墙道数，折算后能传多远的半径。
	# host：Sim 实例；source：发声点；gait：走法名；listener：听者位置。
	# 返回格数。不改任何状态。
	return 0.0


static func heard(host, source: Array, gait: String, listener: Array) -> bool:
	# 站在 listener 的这名敌人听不听得见这个声音（按 2.6 的判定）。
	# host：Sim 实例；source：发声点；gait：走法名；listener：听者位置。
	# 判断时把折算后的半径加上容差 EPS 再和 source 到 listener 的直线距离
	# 比较，正好相等也算听见。
	# 返回布尔。不改任何状态。
	return false
