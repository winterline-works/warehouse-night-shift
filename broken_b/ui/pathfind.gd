extends RefCounted

# 画面这一层的寻路：读地图行和门的状态，帮玩家挑一条不撞墙的路，把拐点交给规则层去走。
# 这里只负责指路，不判定规则；能不能走、会不会被看见，还是规则层说了算。

const EPS := 1e-9
# 四邻按上、右、下、左的顺序试，挑出来的路每次都一样。
const NEIGHBORS := [[0, -1], [1, 0], [0, 1], [-1, 0]]


static func cell_key(cell: Array) -> String:
	return "%d,%d" % [int(cell[0]), int(cell[1])]


static func cell_of(pos: Array) -> Array:
	# 和规则层一样按四舍五入落格，正好半格往前进位。
	return [int(floor(float(pos[0]) + 0.5 + EPS)), int(floor(float(pos[1]) + 0.5 + EPS))]


static func door_states(doors: Array) -> Dictionary:
	# 门格到状态的查表，键写成 "x,y"。
	var out := {}
	for door in doors:
		out[cell_key(door.cell)] = str(door.state)
	return out


static func enemy_cells(snap: Dictionary) -> Dictionary:
	# 敌人占着的格子当挡住，路点不往那里排。
	var out := {}
	for enemy in snap.enemies:
		out[cell_key(enemy.cell)] = true
	return out


static func tile(rows: Array, cell: Array) -> String:
	if int(cell[1]) < 0 or int(cell[1]) >= rows.size():
		return "#"
	var row: String = rows[int(cell[1])]
	if int(cell[0]) < 0 or int(cell[0]) >= row.length():
		return "#"
	return row[int(cell[0])]


static func walkable(rows: Array, doors: Dictionary, cell: Array) -> bool:
	# 能走的是地板、撤离点、各种标记落脚的格子，还有已经打开的门；墙、总闸和没开的门都不行。
	var ch: String = tile(rows, cell)
	if ch == "#" or ch == "B":
		return false
	if ch == "D" or ch == "L":
		return doors.get(cell_key(cell), "") == "open"
	return true


static func line_clear(rows: Array, doors: Dictionary, foes: Dictionary, from_pos: Array,
		to_pos: Array) -> bool:
	# 直线过去有没有挡：只看真的穿过格子内部的那些格，擦墙角不算。
	var a := Vector2(float(from_pos[0]), float(from_pos[1]))
	var b := Vector2(float(to_pos[0]), float(to_pos[1]))
	var x0: int = int(floor(minf(a.x, b.x) - 0.5))
	var x1: int = int(floor(maxf(a.x, b.x) + 0.5))
	var y0: int = int(floor(minf(a.y, b.y) - 0.5))
	var y1: int = int(floor(maxf(a.y, b.y) + 0.5))
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var cell: Array = [cx, cy]
			if not _crossed(a, b, cell):
				continue
			if foes.has(cell_key(cell)) or not walkable(rows, doors, cell):
				return false
	return true


static func _crossed(a: Vector2, b: Vector2, cell: Array) -> bool:
	# 线段穿过这一格内部才算穿：只擦墙角、贴着格边走都不算。
	var sx: Vector2 = _span(a.x, b.x, int(cell[0]))
	var sy: Vector2 = _span(a.y, b.y, int(cell[1]))
	var lo: float = maxf(0.0, maxf(sx.x, sy.x))
	var hi: float = minf(1.0, minf(sx.y, sy.y))
	return hi - lo > EPS


static func _span(a: float, b: float, c: int) -> Vector2:
	# 线段在某一维上落进第 c 格开区间里的 t 范围；落不进去就返回空区间。
	var lo: float = float(c) - 0.5
	var hi: float = float(c) + 0.5
	var d: float = b - a
	if absf(d) < EPS:
		if a > lo + EPS and a < hi - EPS:
			return Vector2(0.0, 1.0)
		return Vector2(1.0, 0.0)
	var t0: float = (lo - a) / d
	var t1: float = (hi - a) / d
	if t0 > t1:
		return Vector2(t1, t0)
	return Vector2(t0, t1)


static func find_route(rows: Array, doors: Dictionary, foes: Dictionary, start_pos: Array,
		goal_cell: Array) -> Dictionary:
	# 先看能不能直着走过去，挡着了再按四邻绕路，只把拐点交出去。
	if foes.has(cell_key(goal_cell)) or not walkable(rows, doors, goal_cell):
		return {"ok": false, "points": []}
	var goal_point: Array = [float(goal_cell[0]), float(goal_cell[1])]
	if line_clear(rows, doors, foes, start_pos, goal_point):
		return {"ok": true, "points": [goal_point]}
	var cells: Array = _bfs(rows, doors, foes, cell_of(start_pos), goal_cell)
	if cells.is_empty():
		return {"ok": false, "points": []}
	return {"ok": true, "points": _corners(cells)}


static func _bfs(rows: Array, doors: Dictionary, foes: Dictionary, start: Array,
		goal: Array) -> Array:
	var start_key: String = cell_key(start)
	var goal_key: String = cell_key(goal)
	if start_key == goal_key:
		return [start]
	var prev := {start_key: null}
	var queue: Array = [start]
	var head: int = 0
	while head < queue.size():
		var cur: Array = queue[head]
		head += 1
		for step in NEIGHBORS:
			var nxt: Array = [int(cur[0]) + int(step[0]), int(cur[1]) + int(step[1])]
			var nk: String = cell_key(nxt)
			if prev.has(nk):
				continue
			if foes.has(nk) or not walkable(rows, doors, nxt):
				continue
			prev[nk] = cur
			if nk == goal_key:
				return _rebuild(prev, start_key, goal)
			queue.append(nxt)
	return []


static func _rebuild(prev: Dictionary, start_key: String, goal: Array) -> Array:
	var cells: Array = []
	var cur: Variant = goal
	while cur != null:
		cells.append(cur)
		if cell_key(cur) == start_key:
			break
		cur = prev.get(cell_key(cur), null)
	cells.reverse()
	return cells


static func _corners(cells: Array) -> Array:
	# 一串格子只留拐弯的那几格和终点，交给规则层当路点。
	var out: Array = []
	for i in range(1, cells.size()):
		var last: bool = i == cells.size() - 1
		var turn: bool = false
		if not last:
			var d1: Array = _step(cells[i - 1], cells[i])
			var d2: Array = _step(cells[i], cells[i + 1])
			turn = d1[0] != d2[0] or d1[1] != d2[1]
		if last or turn:
			out.append([float(cells[i][0]), float(cells[i][1])])
	return out


static func _step(a: Array, b: Array) -> Array:
	return [int(b[0]) - int(a[0]), int(b[1]) - int(a[1])]


static func approach_cell(rows: Array, doors: Dictionary, foes: Dictionary, start_pos: Array,
		target_point: Array, radius: float) -> Dictionary:
	# 目标旁边 radius 以内找一个最近的可达地板格当落脚点；门格和总闸格本身不当落脚点。
	var start: Array = cell_of(start_pos)
	var dist := {cell_key(start): 0}
	var queue: Array = [start]
	var head: int = 0
	var best: Variant = null
	var best_rank: Array = []
	while head < queue.size():
		var cur: Array = queue[head]
		head += 1
		var d: int = int(dist[cell_key(cur)])
		var rank: Array = [d, _to_target(cur, target_point)]
		if _can_stand(rows, doors, foes, cur) and rank[1] <= radius + EPS:
			if best == null or _smaller(rank, best_rank, cur, best):
				best = cur
				best_rank = rank
		for step in NEIGHBORS:
			var nxt: Array = [int(cur[0]) + int(step[0]), int(cur[1]) + int(step[1])]
			var nk: String = cell_key(nxt)
			if dist.has(nk):
				continue
			if foes.has(nk) or not walkable(rows, doors, nxt):
				continue
			dist[nk] = d + 1
			queue.append(nxt)
	if best == null:
		return {"ok": false, "cell": []}
	return {"ok": true, "cell": best}


static func _can_stand(rows: Array, doors: Dictionary, foes: Dictionary, cell: Array) -> bool:
	# 落脚点得是地板：门格不算，总闸不算，敌人站着的不算。
	var ch: String = tile(rows, cell)
	if ch == "D" or ch == "L" or ch == "B":
		return false
	if foes.has(cell_key(cell)):
		return false
	return walkable(rows, doors, cell)


static func _to_target(cell: Array, target_point: Array) -> float:
	var dx: float = float(cell[0]) - float(target_point[0])
	var dy: float = float(cell[1]) - float(target_point[1])
	return sqrt(dx * dx + dy * dy)


static func _smaller(rank: Array, best_rank: Array, cell: Array, best: Array) -> bool:
	# 先比路长短，再比离目标多近，最后按行、列定个固定次序。
	if rank[0] != best_rank[0]:
		return rank[0] < best_rank[0]
	if absf(float(rank[1]) - float(best_rank[1])) > EPS:
		return rank[1] < best_rank[1]
	if int(cell[1]) != int(best[1]):
		return int(cell[1]) < int(best[1])
	return int(cell[0]) < int(best[0])
