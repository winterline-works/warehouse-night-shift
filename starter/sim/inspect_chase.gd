class_name SimInspectChase
extends RefCounted

# 规则层里「查看」和「追击」这两件事。
# 负责：听声挑最近声源并切「查看」、在声源处数满 360 步转「返回」、
# 「查看」时朝声源移动、看见目标切「追击」以及「追击」时的移动
# （追击位移不出锚点 Constants.CHASE_MAX_DISTANCE 的圈）。
# 对应 REQUIREMENTS.md 2.4「敌人看见人、换目标和开枪」里的追击部分、
# 2.5 的五种状态与「走法与预算」「朝向」，以及 3.2 里
# inspect_chase.gd 的分工。满 48 步开火和丢目标返回巡逻留在 sim.gd，
# 不在这一层。
#
# 这一层只按 sim.gd 的调度改单名敌人的字段，不碰整局状态、不发子弹、
# 不判胜负。host 是 sim.gd 的 Sim 实例，能直接用的现成工具：
# host.distance(a, b) 量直线距离、host.cell_of(pos) 取格、
# host._chase_goal(enemy) 取这名敌人当前该追的点、
# host._enemy_route(enemy, goal) 从敌人位置到 goal 的行走点列，会绕开别人
# 占着的格，绕不开才退回只看地形、
# host._connect_points(from, to) 两点之间的行走点列，只看墙、没开的门和
# 总闸，不躲人、
# host._move_enemy_line(enemy, goal, amount) 让敌人沿线走 amount 格，
# 它自己会改 enemy.pos 并登记占住的格；返回 [能不能走, 这一步挪了多少]，
# 第二样是位移量，不是走到的坐标。定好这一步最后要去哪儿以后才叫它，
# 别拿它试探。
# 另外同目录的 sound.gd（SimSound.heard）可以直接用来判听不听得见。

const Constants = preload("res://sim/constants.gd")
const Sound = preload("res://sim/sound.gd")
const EPS := Constants.EPS


static func enter_chase(enemy: Dictionary) -> void:
	# 把一名已锁定可见目标的敌人从当前状态切到「追击」。
	# enemy：一名敌人的字典，字段含义见 3.2 的 enemies 表。
	# 不改返回值。要改的字段按 2.5 的「状态字段的清零约定」：
	# state 置「追击」，查看和丢目标留下的计时与点（inspect_ticks、
	# sound_point、lost_elapsed、search_ticks、last_seen、lost_pos）清掉。
	# 朝向、位置、target、aim_ticks、fire_cooldown 不在这里动，
	# 那些由 sim.gd 的看见阶段和开火计时自己管。
	pass


static func listen(host, enemy: Dictionary, sounds: Array, lost_now: bool,
		start_pos: Variant) -> void:
	# 这一步的听声判断，sim.gd 每名敌人每步调一次（在看完人之后）。
	# host：Sim 实例；enemy：这名敌人的字典；
	# sounds：本步的脚步声数组，每项 {"pos": [x, y], "gait": 走法名, "unit": 队员 ID}；
	# lost_now：这一步是不是刚丢了最后一个目标（刚丢的那步先不听声）；
	# start_pos：本步移动阶段开始前这名敌人的位置 [x, y]，没有就 null。
	# 用它分辨这一步是本来就站在声源上还是这一步才走到：只有 start_pos
	# 不 null 且就在声源上（距离在容差内）才累计查看步数；start_pos 为 null
	# 不算已经到达，这一步不累计。
	# 一步里听到多处声音时取最近的，距离一样时按队长、医护、工兵的次序，
	# 比远近时留容差。同一个位置又响一声也算新听见，计时从 0 重来。
	# 不改返回值，也不改 enemy.pos。可能改的是：state（切「查看」或由
	# 「查看」转「返回」）、sound_point、inspect_ticks，以及切「查看」时
	# 顺带清掉的丢目标那几项（见 2.5 的清零约定）。
	# 在声源处站满 360 步的那一步切「返回」，同时把 inspect_ticks 归零、
	# sound_point 清空，并把 lost_elapsed、search_ticks 归零，last_seen、
	# lost_pos 清空。
	# 已有目标、正在追击或开火的敌人不受声音影响。
	pass


static func move_inspect(host, enemy: Dictionary) -> void:
	# 「查看」状态下这一步的移动，sim.gd 在敌人移动阶段调。
	# host：Sim 实例；enemy：这名敌人的字典（state 为「查看」时才会被调到）。
	# 不改返回值。要改的是 enemy.pos（走不动就留在原地），朝向和状态
	# 不由这里改；步子大小看 Constants.INSPECT_SPEED，行进规则见 2.5
	# 的「走法与预算」「朝向」。声源那格被别人占着时不能走进去。
	# 路上有人挡着，先绕开人走，绕不开就停在格边等；host._enemy_route
	# 会躲人，host._connect_points 只管墙、没开的门和总闸，不躲人。
	# 一步里走到拐点还有剩的移动量，接着走下一段；下一段走不成时，
	# 就停在已经走到的位置（拐点）等，不改道。
	pass


static func move_chase(host, enemy: Dictionary) -> void:
	# 「追击」状态下这一步的移动，sim.gd 在敌人移动阶段调。
	# host：Sim 实例；enemy：这名敌人的字典（state 为「追击」时才会被调到）。
	# 不改返回值。要改的是 enemy.pos，步子大小看 Constants.CHASE_SPEED；
	# 朝向和状态不由这里改。追的点由 host._chase_goal(enemy) 给，
	# 走不动就留在原地。
	# 一步里走到拐点还有剩的移动量，接着走下一段；下一段走不成时，
	# 就停在已经走到的位置（拐点）等。找路用 host._connect_points，
	# 只看墙、没开的门和总闸，路上有人挡着就停下等。
	# 位移要守住 2.5 里锚点 Constants.CHASE_MAX_DISTANCE 的圈：
	# 比距离时带容差，正好站在圈上算圈内。起点在圈内时，本步若会走出圈，
	# 就沿这条线段截断到恰好离锚点 CHASE_MAX_DISTANCE 处停下，截断点
	# 落进障碍格或被别人占着就留在原位。起点已经在圈外时，只有能让
	# 自己离锚点更近的一步才准走，否则原地不动。
	pass
