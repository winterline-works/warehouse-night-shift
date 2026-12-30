extends RefCounted

# 画面这一层把玩家的点击打算成能交给规则层的指令：谁去做、先走到哪、路点和动作怎么拼。
# 只读快照和地图，做成做不成还是规则层说了算。

const PathFind = preload("res://ui/pathfind.gd")
const Constants = preload("res://sim/constants.gd")
const Words = preload("res://ui/words.gd")

const MOVE_KEYS := ["walk", "run", "crouch"]
const SQUAD_IDS := ["lead", "medic", "engineer"]
# 动作归谁做：只有一个人会的那几样交给他，开门谁都会，用选中的那个。
const ACTOR := {
	"unlock": "engineer",
	"pull_breaker": "engineer",
	"revive": "medic",
	"toggle_flashlight": "lead",
}

var sim = null


func _init(sim_ref = null) -> void:
	sim = sim_ref


# ---------- 读一手的局面 ----------

static func is_move(order: Variant) -> bool:
	return order is Dictionary and MOVE_KEYS.has(str(order.keys()[0]))


static func move_end(order: Variant) -> Variant:
	# 一条移动指令最后要站在哪一格。
	if not is_move(order):
		return null
	var pts: Array = order[str(order.keys()[0])]
	if pts.is_empty():
		return null
	var last: Variant = pts[pts.size() - 1]
	if last == null:
		return null
	return [float(last[0]), float(last[1])]


static func route_anchor(unit: Dictionary) -> Array:
	# 这个人排到最后会站在哪：先看排着的移动，再看正在走的，都没排就用当下的位置。
	var queue: Array = unit.queue
	for i in range(queue.size() - 1, -1, -1):
		var end: Variant = move_end(queue[i])
		if end != null:
			return end
	if is_move(unit.order):
		var now: Variant = move_end(unit.order)
		if now != null:
			return now
	return [float(unit.pos[0]), float(unit.pos[1])]


static func target_cells(rows: Array) -> Dictionary:
	# 地图上 D、L、B 的位置，动作就指着这几个格。
	var out := {}
	for y in rows.size():
		var row: String = str(rows[y])
		for x in row.length():
			match row[x]:
				"D": out["door"] = [x, y]
				"L": out["lock"] = [x, y]
				"B": out["breaker"] = [x, y]
	return out


static func pick_revive_target(snap: Dictionary, anchor: Array) -> String:
	# 医护去扶谁：倒下的队友里离她最近的；一样近先扶队长。
	var here := Vector2(float(anchor[0]), float(anchor[1]))
	var best := ""
	var best_d := 0.0
	for id in ["lead", "engineer"]:
		var unit: Dictionary = snap.squad[id]
		if not bool(unit.down):
			continue
		var d: float = here.distance_to(Vector2(float(unit.pos[0]), float(unit.pos[1])))
		if best == "" or d < best_d - 1e-9:
			best = id
			best_d = d
	return best


static func actor_for(kind: String, selected: String, snap: Dictionary) -> String:
	if ACTOR.has(kind):
		return str(ACTOR[kind])
	# 开门谁都会：先用选中的那个，他倒下了就换一个还站着的。
	if _standing(snap, selected):
		return selected
	for id in SQUAD_IDS:
		if _standing(snap, id):
			return id
	return selected


static func _standing(snap: Dictionary, id: String) -> bool:
	if not snap.squad.has(id):
		return false
	return not bool(snap.squad[id].down)


func _context() -> Dictionary:
	var snap: Dictionary = sim.snapshot()
	var rows: Array = sim.map_rows()
	return {
		"snap": snap,
		"rows": rows,
		"doors": PathFind.door_states(snap.doors),
		"foes": PathFind.enemy_cells(snap),
		"paused": bool(snap.paused),
	}


# ---------- 点地图：一条走动指令 ----------

func plan_move(unit_id: String, goal_cell: Array, gait: String) -> Dictionary:
	var ctx := _context()
	var snap: Dictionary = ctx.snap
	var rows: Array = ctx.rows
	var doors: Dictionary = ctx.doors
	var foes: Dictionary = ctx.foes
	var paused: bool = ctx.paused
	var unit: Dictionary = snap.squad[unit_id]
	# 点在不该站人的格子上就不下令，只冒一句小字。
	var ch: String = PathFind.tile(rows, goal_cell)
	if ch == "#":
		return _refuse(Words.CLICK_WALL)
	if ch == "B":
		return _refuse(Words.CLICK_BREAKER)
	if ch == "D" or ch == "L":
		if doors.get(PathFind.cell_key(goal_cell), "") != "open":
			return _refuse(Words.CLICK_CLOSED_DOOR)
	if foes.has(PathFind.cell_key(goal_cell)):
		return _refuse(Words.CLICK_ENEMY)
	var start: Array = route_anchor(unit) if paused else _pos_of(unit)
	var route: Dictionary = PathFind.find_route(rows, doors, foes, start, goal_cell)
	if not bool(route.ok):
		return _refuse(Words.CLICK_NO_WAY)
	var order: Dictionary = _move_order(unit, route.points, gait, paused)
	return {"ok": true, "message": "", "order": order}


func _move_order(unit: Dictionary, points: Array, gait: String, paused: bool) -> Dictionary:
	# 非暂停第一项填队员当下 pos；暂停排队第一项填 null，轮到它时由规则层换成本人位置。
	var pts: Array = []
	if paused:
		pts.append(null)
	else:
		pts.append(_pos_of(unit))
	for p in points:
		pts.append([float(p[0]), float(p[1])])
	return {gait: pts}


static func _pos_of(unit: Dictionary) -> Array:
	return [float(unit.pos[0]), float(unit.pos[1])]


# ---------- 点动作按钮：够得着就做，够不着先走过去 ----------

func plan_action(kind: String, selected: String, gait: String = "walk") -> Dictionary:
	var ctx := _context()
	var snap: Dictionary = ctx.snap
	var rows: Array = ctx.rows
	var doors: Dictionary = ctx.doors
	var foes: Dictionary = ctx.foes
	var paused: bool = ctx.paused
	var actor: String = actor_for(kind, selected, snap)
	var unit: Dictionary = snap.squad[actor]
	var anchor: Array = route_anchor(unit) if paused else _pos_of(unit)
	var built: Dictionary = _action_order(kind, snap, rows, anchor)
	if not bool(built.ok):
		return built
	var action_order: Dictionary = built.order
	if kind == "toggle_flashlight" or bool(unit.down):
		# 手电是当下就翻的；该动手的人倒下了就交给规则层去拒，理由从那边来。
		return _plan(actor, [action_order], false)
	if _within(anchor, built.target):
		return _plan(actor, [action_order], false)
	# 离得远就先替他排一条走到目标 1.5 格以内最近可达的地板格，再排动作。
	var near: Dictionary = PathFind.approach_cell(rows, doors, foes, anchor, built.target,
		float(Constants.INTERACT_RANGE))
	if not bool(near.ok):
		return _refuse(Words.reason_text("out_of_range"))
	var route: Dictionary = PathFind.find_route(rows, doors, foes, anchor, near.cell)
	if not bool(route.ok):
		return _refuse(Words.reason_text("out_of_range"))
	if paused and int(unit.queue_length) + 2 > int(Constants.MAX_QUEUE):
		# 只剩一个队位就别只排一半。
		return _refuse(Words.reason_text("queue_full"))
	# 走过去这一段用玩家当下选的走法，想悄悄摸过去就先换成蹲。
	var move: Dictionary = _move_order(unit, route.points, gait, paused)
	return _plan(actor, [move, action_order], not paused)


func _action_order(kind: String, snap: Dictionary, rows: Array, anchor: Array) -> Dictionary:
	match kind:
		"open_door":
			return _door_order("open_door", "door", "closed", rows, snap, Words.NO_DOOR,
				Words.DOOR_OPENED)
		"unlock":
			return _door_order("unlock", "lock", "locked", rows, snap, Words.NO_LOCK,
				Words.LOCK_OPENED)
		"pull_breaker":
			if bool(snap.breaker_pulled):
				return _refuse(Words.reason_text("breaker_already_pulled"))
			var table := target_cells(rows)
			if not table.has("breaker"):
				return _refuse(Words.NO_BREAKER)
			var cell: Array = table.breaker
			return {"ok": true, "message": "", "order": {"pull_breaker": true},
				"target": [float(cell[0]), float(cell[1])]}
		"revive":
			if int(snap.squad.medic.revive_left) == 0:
				return _refuse(Words.reason_text("no_revive_left"))
			var target: String = pick_revive_target(snap, anchor)
			if target == "":
				return _refuse(Words.NO_DOWNED)
			var pos: Array = _pos_of(snap.squad[target])
			return {"ok": true, "message": "", "order": {"revive": target}, "target": pos}
		"toggle_flashlight":
			return {"ok": true, "message": "", "order": {"toggle_flashlight": true},
				"target": [0.0, 0.0]}
	return _refuse(Words.reason_text("bad_order"))


func _door_order(kind: String, slot: String, want: String, rows: Array, snap: Dictionary,
		missing: String, already: String) -> Dictionary:
	# 开门和开锁长得一样：先找门格，再看它还在不在该有的状态。
	var table := target_cells(rows)
	if not table.has(slot):
		return _refuse(missing)
	var cell: Array = table[slot]
	for door in snap.doors:
		if int(door.cell[0]) == int(cell[0]) and int(door.cell[1]) == int(cell[1]):
			if str(door.state) != want:
				return _refuse(already)
			return {"ok": true, "message": "", "order": {kind: [int(cell[0]), int(cell[1])]},
				"target": [float(cell[0]), float(cell[1])]}
	return _refuse(missing)


static func _within(anchor: Array, target: Array) -> bool:
	var dx: float = float(anchor[0]) - float(target[0])
	var dy: float = float(anchor[1]) - float(target[1])
	return sqrt(dx * dx + dy * dy) <= float(Constants.INTERACT_RANGE) + 1e-9


func _plan(actor: String, orders: Array, defer: bool) -> Dictionary:
	return {"ok": true, "message": "", "actor": actor, "orders": orders, "defer": defer}


static func _refuse(message: String) -> Dictionary:
	return {"ok": false, "message": message, "actor": "", "orders": [], "defer": false}
