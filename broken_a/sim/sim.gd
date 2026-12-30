class_name Sim
extends RefCounted

# 规则层。画面只拿快照，不从这里伸手改节点。

const Constants = preload("res://sim/constants.gd")
const Sound = preload("res://sim/sound.gd")
const InspectChase = preload("res://sim/inspect_chase.gd")
const OrderQueue = preload("res://sim/order_queue.gd")
const EPS := Constants.EPS
# 构局核对折线两端时的宽松量，只用来吃掉浮点误差，不是玩法数值。
const POINT_EPS := Constants.POINT_EPS

var _state: Dictionary = {}
var _step_flags: Dictionary = {}
var _enemy_taken: Array = []
# 地图和门不常改，阻断格和两个固定格子的坐标查表只在改动后重算。
var _block_grid: Array = []
var _breaker_cell_cache: Array = []
var _extract_cell_cache: Array = []


func _init(seed_value: int = 0) -> void:
	# 没有随机数，种子只占住接口位置。
	_state = _make_default_state(1)
	_enter_default()


# ---------- 对外接口 ----------

func load_layout(layout: Dictionary) -> Dictionary:
	# 从开局默认值重开一局，再按构造字段逐个覆盖；不合法就把原局连同缓存原样还回去。
	var errors: Array[String] = []
	var backup: Dictionary = _layout_backup()
	_state = _make_default_state(1)
	_drop_grid()
	if layout.has("map"):
		errors.append_array(_read_map(layout["map"]))
	if layout.has("cells"):
		errors.append_array(_read_map_cells(layout["cells"]))
	# 门跟着新地图里的 D、L 重建，先关着和锁着，再套 doors 里的覆盖。
	_rebuild_doors()
	_drop_grid()
	if layout.has("doors"):
		errors.append_array(_read_door_overrides(layout["doors"]))
	if layout.has("squad"):
		errors.append_array(_read_squad(layout["squad"]))
	if layout.has("trapped"):
		errors.append_array(_read_trapped(layout["trapped"]))
	if layout.has("enemies"):
		errors.append_array(_read_enemies(layout["enemies"]))
	if layout.has("bullets"):
		errors.append_array(_read_bullets(layout["bullets"]))
	for key in ["game_index", "tick", "tick_limit", "paused", "breaker_pulled",
			"shots_fired", "shots_hit"]:
		if layout.has(key):
			errors.append_array(_read_scalar(key, layout[key]))
	# 时间、剩余时间、格子和可见标记都按覆盖后的 tick 重算，再拿去校验。
	_refresh_derived()
	errors.append_array(_check_units_and_layout())
	if not errors.is_empty():
		_restore_layout(backup)
		return {"ok": false, "errors": errors}
	var whole_errors := _validate_layout()
	if not whole_errors.is_empty():
		_restore_layout(backup)
		return {"ok": false, "errors": whole_errors}
	_step_flags = {}
	_enemy_taken = []
	_after_layout_fixups()
	for enemy in _state.enemies:
		enemy.lost_return = enemy.state == "返回" and enemy.last_seen != null
		enemy.search_arrived = false
		enemy.seen_pos = null
	_refresh_derived()
	for enemy in _state.enemies:
		var pos: Array = enemy.pos
		enemy.cell = cell_of(pos)
		var sp: Variant = enemy.sound_point
		enemy.sound_point = _null_point(sp)
		var ls: Variant = enemy.last_seen
		enemy.last_seen = _null_point(ls)
		var lp: Variant = enemy.lost_pos
		enemy.lost_pos = _null_point(lp)
	_state.trapped.cell = cell_of(_state.trapped.pos)
	for unit in _state.squad.values():
		unit.cell = cell_of(unit.pos)
	_refresh_vision()
	return {"ok": true, "errors": []}


func _layout_backup() -> Dictionary:
	return {
		"state": _state.duplicate(true),
		"flags": _step_flags.duplicate(true),
		"taken": _enemy_taken.duplicate(true),
		"block": _block_grid.duplicate(true),
		"breaker": _breaker_cell_cache.duplicate(true),
		"extract": _extract_cell_cache.duplicate(true),
	}


func _restore_layout(backup: Dictionary) -> void:
	_state = backup["state"]
	_step_flags = backup["flags"]
	_enemy_taken = backup["taken"]
	_block_grid = backup["block"]
	_breaker_cell_cache = backup["breaker"]
	_extract_cell_cache = backup["extract"]


func _rebuild_doors() -> void:
	# 按当前地图里的 D、L 建回两扇门：普通门关着，锁门锁着。
	var doors: Array = []
	for symbol in ["D", "L"]:
		var found := false
		for y in Constants.MAP_HEIGHT:
			if found:
				break
			var row: String = _state.map[y]
			for x in Constants.MAP_WIDTH:
				if row[x] == symbol:
					doors.append({
						"cell": [x, y],
						"kind": "normal" if symbol == "D" else "locked",
						"state": "closed" if symbol == "D" else "locked",
					})
					found = true
					break
	_state.doors = doors


func restart() -> Dictionary:
	_state = _make_default_state(int(_state.game_index) + 1)
	_enter_default()
	return {"ok": true, "snapshot": snapshot()}


func _enter_default() -> void:
	# 刚摆好的默认局面也要把查表和可见标记算齐，不能等走了一步才有人被看见。
	_step_flags = {}
	_enemy_taken = []
	_drop_grid()
	_refresh_derived()
	_refresh_vision()


func set_paused(flag: bool) -> Dictionary:
	return OrderQueue.set_paused(_state, flag)


func issue_order(unit_id: String, order: Variant) -> Dictionary:
	if _state.result != "playing":
		return _order_result(false, "ended", false, unit_id)
	var format_error := _order_format_error(unit_id, order)
	if format_error != "":
		return _order_result(false, format_error, false, unit_id)
	var unit: Dictionary = _state.squad[unit_id]
	if _order_wrong_unit(unit_id, order):
		return _order_result(false, "wrong_unit", false, unit_id)
	if unit.down:
		return _order_result(false, "unit_down", false, unit_id)
	if OrderQueue.frozen(_state):
		var enqueued := OrderQueue.enqueue(unit, order)
		if not enqueued.ok:
			return _order_result(false, "queue_full", false, unit_id)
		return _order_result(true, "", true, unit_id)
	# 不暂停时先做完整核对，再替换当前指令。
	var action_error := _valid_error(unit_id, order)
	if action_error != "":
		return _order_result(false, action_error, false, unit_id)
	if _is_toggle(order):
		unit.flashlight = not bool(unit.flashlight)
		_refresh_vision()
		return _order_result(true, "", false, unit_id)
	unit.order = order.duplicate(true)
	unit.order_progress = 0
	unit.order_started = false
	OrderQueue.clear(unit)
	unit.move_target = 1 if _is_movement_key(_order_key(order)) else null
	return _order_result(true, "", false, unit_id)


func withdraw_last(unit_id: String) -> Dictionary:
	# 失败原因按约定先后：已结算、队员名不对，然后才是暂停和队列。
	if _state.result != "playing":
		return {"ok": false, "reason": "ended", "queue_length": _queue_len(unit_id)}
	if not Constants.SQUAD_IDS.has(unit_id):
		return {"ok": false, "reason": "bad_order", "queue_length": 0}
	if not OrderQueue.frozen(_state):
		return {"ok": false, "reason": "not_paused", "queue_length": _queue_len(unit_id)}
	var unit: Dictionary = _state.squad[unit_id]
	var removed := OrderQueue.withdraw_last(unit)
	if not removed.ok:
		return {"ok": false, "reason": removed.reason,
			"queue_length": unit.queue_length}
	return {"ok": true, "reason": "", "queue_length": unit.queue_length}


func step() -> bool:
	# 暂停或者已经分出胜负，这一步什么都不改。
	if _state.result != "playing":
		return false
	if OrderQueue.frozen(_state):
		for enemy in _state.enemies:
			enemy.inspect_ticks = int(enemy.inspect_ticks) + 1
			if enemy.target != null:
				enemy.aim_ticks = int(enemy.aim_ticks) + 1
			if int(enemy.fire_cooldown) > 0:
				enemy.fire_cooldown = int(enemy.fire_cooldown) - 1
			if enemy.state == "返回" or int(enemy.lost_elapsed) > 0:
				enemy.lost_elapsed = int(enemy.lost_elapsed) + 1
				if int(enemy.search_ticks) < Constants.SEARCH_WINDOW:
					enemy.search_ticks = int(enemy.search_ticks) + 1
		return false
	_run_step()
	return true


func advance(count: int) -> int:
	if count <= 0:
		return 0
	var done := 0
	for i in count:
		if _state.result != "playing":
			break
		if step():
			done += 1
	return done


func run_order(unit: String, order_dict: Variant, steps: Variant) -> Dictionary:
	if _state.result != "playing":
		return {"ok": false, "reason": "ended", "advanced": 0, "snapshot": snapshot()}
	if not _is_int(steps) or int(steps) < 0:
		return {"ok": false, "reason": "bad_order", "advanced": 0, "snapshot": snapshot()}
	var format_error := _order_format_error(unit, order_dict)
	if format_error != "":
		return {"ok": false, "reason": format_error, "advanced": 0, "snapshot": snapshot()}
	if _order_wrong_unit(unit, order_dict):
		return {"ok": false, "reason": "wrong_unit", "advanced": 0, "snapshot": snapshot()}
	if _state.squad[unit].down:
		return {"ok": false, "reason": "unit_down", "advanced": 0, "snapshot": snapshot()}
	if OrderQueue.frozen(_state):
		return {"ok": false, "reason": "paused", "advanced": 0, "snapshot": snapshot()}
	var issued := issue_order(unit, order_dict)
	if not issued.ok:
		return {"ok": false, "reason": issued.reason, "advanced": 0, "snapshot": snapshot()}
	var advanced := advance(int(steps))
	return {"ok": true, "reason": "", "advanced": advanced, "snapshot": snapshot()}


func snapshot() -> Dictionary:
	# 整份深拷贝，只给约定里的字段，外面怎么改都不牵动这一局的内部状态。
	var squad := {}
	for id in Constants.SQUAD_IDS:
		var unit: Dictionary = _state.squad[id]
		squad[id] = {
			"pos": _point_copy(unit.pos),
			"cell": [int(unit.cell[0]), int(unit.cell[1])],
			"hp": int(unit.hp),
			"max_hp": int(unit.max_hp),
			"down": bool(unit.down),
			"order": unit.order.duplicate(true) if unit.order != null else null,
			"order_progress": int(unit.order_progress),
			"queue": unit.queue.duplicate(true),
			"queue_length": int(unit.queue_length),
			"flashlight": unit.flashlight,
			"revive_left": unit.revive_left,
		}
	var trapped: Dictionary = _state.trapped
	var doors: Array = []
	for door in _state.doors:
		doors.append({"cell": [int(door.cell[0]), int(door.cell[1])],
			"kind": door.kind, "state": door.state})
	var enemies: Array = []
	for enemy in _state.enemies:
		enemies.append(_public_enemy(enemy))
	var bullets: Array = []
	for bullet in _state.bullets:
		bullets.append({"pos": _point_copy(bullet.pos), "vel": _point_copy(bullet.vel)})
	return {
		"game_index": int(_state.game_index),
		"tick": int(_state.tick),
		"paused": bool(_state.paused),
		"time_seconds": float(_state.time_seconds),
		"tick_limit": int(_state.tick_limit),
		"remaining_ticks": int(_state.remaining_ticks),
		"remaining_seconds": float(_state.remaining_seconds),
		"result": _state.result,
		"reason": _state.reason,
		"breaker_pulled": bool(_state.breaker_pulled),
		"doors": doors,
		"squad": squad,
		"trapped": {
			"pos": _point_copy(trapped.pos),
			"cell": [int(trapped.cell[0]), int(trapped.cell[1])],
			"hp": int(trapped.hp),
			"max_hp": int(trapped.max_hp),
			"down": bool(trapped.down),
			"freed": bool(trapped.freed),
			"location": trapped.location,
			"state": trapped.state,
			"rescuer": trapped.rescuer,
			"wake_point": _null_point(trapped.wake_point),
			"trail": trapped.trail.duplicate(true),
		},
		"enemies": enemies,
		"bullets": bullets,
		"shots_fired": int(_state.shots_fired),
		"shots_hit": int(_state.shots_hit),
		"order_log": _state.order_log.duplicate(true),
	}


func _public_enemy(enemy: Dictionary) -> Dictionary:
	# 一名敌人对外的样子，别处要读敌人时都走这里。
	return {
		"id": enemy.id,
		"index": int(enemy.index),
		"pos": _point_copy(enemy.pos),
		"cell": [int(enemy.cell[0]), int(enemy.cell[1])],
		"state": enemy.state,
		"facing": enemy.facing,
		"seen_by_squad": bool(enemy.seen_by_squad),
		"target": enemy.target,
		"aim_ticks": int(enemy.aim_ticks),
		"fire_cooldown": int(enemy.fire_cooldown),
		"inspect_ticks": int(enemy.inspect_ticks),
		"lost_elapsed": int(enemy.lost_elapsed),
		"search_ticks": int(enemy.search_ticks),
		"anchor": [int(enemy.anchor[0]), int(enemy.anchor[1])],
		"route": enemy.route.duplicate(true),
		"route_index": int(enemy.route_index),
		"sound_point": _null_point(enemy.sound_point),
		"last_seen": _null_point(enemy.last_seen),
		"lost_pos": _null_point(enemy.lost_pos),
		"shots_fired": int(enemy.shots_fired),
	}


func guard(index: int) -> Variant:
	if index < 0 or index >= _state.enemies.size():
		return null
	return _public_enemy(_state.enemies[index])


func map_rows() -> Array:
	return _state.map.duplicate()


# ---------- 基础查询 ----------

func cell_of(pos: Array) -> Array:
	return [int(floor(float(pos[0]) + Constants.CELL_HALF + EPS)),
		int(floor(float(pos[1]) + Constants.CELL_HALF + EPS))]


func distance(a: Array, b: Array) -> float:
	var dx: float = float(a[0]) - float(b[0])
	var dy: float = float(a[1]) - float(b[1])
	return sqrt(dx * dx + dy * dy)


func in_bounds(cell: Array) -> bool:
	return int(cell[0]) >= 0 and int(cell[0]) < Constants.MAP_WIDTH \
		and int(cell[1]) >= 0 and int(cell[1]) < Constants.MAP_HEIGHT


func tile_at(cell: Array) -> String:
	if not in_bounds(cell):
		return "#"
	return _state.map[int(cell[1])][int(cell[0])]


func _ensure_grid() -> void:
	# 阻断格查表：墙和关着（含锁着）的门都算，顺带记下总闸和撤离点在哪一格。
	if not _block_grid.is_empty():
		return
	_block_grid = []
	_breaker_cell_cache = []
	_extract_cell_cache = []
	for y in Constants.MAP_HEIGHT:
		var row := PackedByteArray()
		row.resize(Constants.MAP_WIDTH)
		var text: String = _state.map[y]
		for x in Constants.MAP_WIDTH:
			var ch: String = text[x]
			row[x] = 1 if ch == "#" else 0
			if ch == "B":
				_breaker_cell_cache = [x, y]
			elif ch == "X":
				_extract_cell_cache = [x, y]
		_block_grid.append(row)
	for door in _state.doors:
		if door.state != "open":
			_block_grid[int(door.cell[1])][int(door.cell[0])] = 1


func _drop_grid() -> void:
	_block_grid = []


func _cell_blocked(cell: Array) -> bool:
	if not in_bounds(cell):
		return true
	return _block_grid[int(cell[1])][int(cell[0])] != 0


func line_blocked(a: Array, b: Array) -> bool:
	# 只有真正穿过阻断格内部才算挡住；贴着边或擦过角不算。
	_ensure_grid()
	if _cell_blocked(cell_of(a)):
		return true
	var lo_x: int = int(floor(minf(a[0], b[0])))
	# 上界按四舍五入算：终点落在某列右半边时，那一列也要扫到。
	var hi_x: int = int(floor(maxf(a[0], b[0]) + Constants.CELL_HALF))
	var lo_y: int = int(floor(minf(a[1], b[1])))
	var hi_y: int = int(floor(maxf(a[1], b[1]) + Constants.CELL_HALF))
	for y in range(maxi(0, lo_y), mini(Constants.MAP_HEIGHT - 1, hi_y) + 1):
		for x in range(maxi(0, lo_x), mini(Constants.MAP_WIDTH - 1, hi_x) + 1):
			if _block_grid[y][x] == 0:
				continue
			var span: Array = _cell_interval(a, b, x, y)
			if float(span[1]) - float(span[0]) > EPS and float(span[1]) > EPS \
					and float(span[0]) < 1.0 + EPS:
				return true
	return false


func _line_tiles(a: Array, b: Array) -> Array:
	# 沿线段列出的格子，开头是出发点那一格；只擦角的不算真正穿过。
	var start: Array = cell_of(a)
	var out: Array = [start]
	var lo_x: int = int(floor(minf(a[0], b[0])))
	# 上界按四舍五入算：终点落在某列右半边时，那一列也要扫到。
	var hi_x: int = int(floor(maxf(a[0], b[0]) + Constants.CELL_HALF))
	var lo_y: int = int(floor(minf(a[1], b[1])))
	var hi_y: int = int(floor(maxf(a[1], b[1]) + Constants.CELL_HALF))
	for x in range(maxi(0, lo_x), mini(Constants.MAP_WIDTH - 1, hi_x) + 1):
		for y in range(maxi(0, lo_y), mini(Constants.MAP_HEIGHT - 1, hi_y) + 1):
			if x == int(start[0]) and y == int(start[1]):
				continue
			var span: Array = _cell_interval(a, b, x, y)
			if float(span[1]) - float(span[0]) > EPS and float(span[1]) > EPS \
					and float(span[0]) < 1.0 + EPS:
				out.append([x, y])
	return out


func _cell_interval(a: Array, b: Array, cx: int, cy: int) -> Array:
	# 返回线段进入和离开格子的两个时刻。这里用 64 位浮点装在数组里交出去，
	# 不用单精度的向量，免得刚过的门槛被压回端点。
	var t0 := 0.0
	var t1 := 1.0
	var dx: float = float(b[0]) - float(a[0])
	var dy: float = float(b[1]) - float(a[1])
	if absf(dx) <= EPS:
		if float(a[0]) <= float(cx) - Constants.CELL_HALF + EPS or float(a[0]) >= float(cx) + Constants.CELL_HALF - EPS:
			return [1.0, 0.0]
	else:
		var p0 := (float(cx) - Constants.CELL_HALF - float(a[0])) / dx
		var p1 := (float(cx) + Constants.CELL_HALF - float(a[0])) / dx
		t0 = maxf(t0, minf(p0, p1))
		t1 = minf(t1, maxf(p0, p1))
	if absf(dy) <= EPS:
		if float(a[1]) <= float(cy) - Constants.CELL_HALF + EPS or float(a[1]) >= float(cy) + Constants.CELL_HALF - EPS:
			return [1.0, 0.0]
	else:
		var q0 := (float(cy) - Constants.CELL_HALF - float(a[1])) / dy
		var q1 := (float(cy) + Constants.CELL_HALF - float(a[1])) / dy
		t0 = maxf(t0, minf(q0, q1))
		t1 = minf(t1, maxf(q0, q1))
	return [t0, t1]


func _refresh_derived() -> void:
	_state.time_seconds = float(_state.tick) / Constants.TICKS_PER_SECOND
	_state.remaining_ticks = maxi(0, Constants.TICK_LIMIT - int(_state.tick))
	_state.remaining_seconds = float(_state.remaining_ticks) / Constants.TICKS_PER_SECOND
	for key in Constants.SQUAD_IDS:
		var unit: Dictionary = _state.squad[key]
		unit.cell = cell_of(unit.pos)
		unit.queue_length = unit.queue.size()
	_state.trapped.cell = cell_of(_state.trapped.pos)
	_state.trapped.location = _trapped_location_of(_state.trapped.cell)
	for i in _state.enemies.size():
		_state.enemies[i].cell = cell_of(_state.enemies[i].pos)


func _refresh_vision() -> void:
	# 谁被队员看见只给画面和状态字段用，一步只需在收尾时刷一次。
	var seen := _enemies_seen_by_squad()
	for i in _state.enemies.size():
		_state.enemies[i].seen_by_squad = seen[i]


func _enemies_seen_by_squad() -> Array:
	var spots: Array = []
	var limits: Array = []
	for id in Constants.SQUAD_IDS:
		var unit: Dictionary = _state.squad[id]
		if unit.down:
			continue
		var radius := Constants.SQUAD_BASE_RANGE
		if id == "lead":
			radius = Constants.LEAD_FLASHLIGHT_RANGE if unit.flashlight \
				else Constants.LEAD_DARK_RANGE
		spots.append(unit.pos)
		limits.append((radius + EPS) * (radius + EPS))
	var result: Array = []
	for enemy in _state.enemies:
		var visible := false
		var ex: float = float(enemy.pos[0])
		var ey: float = float(enemy.pos[1])
		for i in spots.size():
			var dx: float = float(spots[i][0]) - ex
			var dy: float = float(spots[i][1]) - ey
			if dx * dx + dy * dy <= float(limits[i]) \
					and not line_blocked(spots[i], enemy.pos):
				visible = true
				break
		result.append(visible)
	return result


# ---------- 默认状态与构造校验 ----------

func _make_default_state(index: int) -> Dictionary:
	var map: Array = []
	for row in Constants.DEFAULT_MAP:
		map.append(String(row))
	var doors: Array = []
	for door in Constants.DEFAULT_DOORS:
		doors.append(door.duplicate(true))
	var squad := {}
	for id in Constants.SQUAD_IDS:
		var start: Dictionary = Constants.DEFAULT_SQUAD[id]
		squad[id] = {
			"pos": [float(start.pos[0]), float(start.pos[1])],
			"cell": [int(start.pos[0]), int(start.pos[1])],
			"hp": Constants.SQUAD_MAX_HP,
			"max_hp": Constants.SQUAD_MAX_HP,
			"down": false,
			"order": null,
			"order_progress": 0,
			"queue": [],
			"queue_length": 0,
			"flashlight": start.flashlight,
			"revive_left": start.revive_left,
			"move_target": null,
			"order_started": false,
		}
	var trapped := {
		"pos": [float(Constants.DEFAULT_TRAPPED.pos[0]), float(Constants.DEFAULT_TRAPPED.pos[1])],
		"cell": [int(Constants.DEFAULT_TRAPPED.pos[0]), int(Constants.DEFAULT_TRAPPED.pos[1])],
		"hp": Constants.TRAPPED_MAX_HP,
		"max_hp": Constants.TRAPPED_MAX_HP,
		"down": false,
		"freed": false,
		"location": "trap_room",
		"state": "locked",
		"rescuer": null,
		"wake_point": null,
		"trail": [],
		"move_to": null,
	}
	var enemies: Array = []
	for entry in Constants.DEFAULT_ENEMIES:
		var route: Array = []
		for point in entry.route:
			route.append([int(point[0]), int(point[1])])
		enemies.append({
			"id": entry.id,
			"index": entry.index,
			"pos": [float(entry.pos[0]), float(entry.pos[1])],
			"cell": [int(entry.pos[0]), int(entry.pos[1])],
			"state": "巡逻",
			"facing": entry.facing,
			"home_facing": entry.facing,
			"seen_by_squad": false,
			"target": null,
			"aim_ticks": 0,
			"fire_cooldown": 0,
			"inspect_ticks": 0,
			"lost_elapsed": 0,
			"search_ticks": 0,
			"anchor": [int(entry.anchor[0]), int(entry.anchor[1])],
			"route": route,
			"route_index": 0,
			"sound_point": null,
			"last_seen": null,
			"lost_pos": null,
			"shots_fired": 0,
			"move_target": null,
			"patrol_returning": false,
			"lost_return": false,
			"search_arrived": false,
			"seen_pos": null,
		})
	var result := {
		"game_index": index,
		"tick": 0,
		"paused": false,
		"time_seconds": 0.0,
		"tick_limit": Constants.TICK_LIMIT,
		"remaining_ticks": Constants.TICK_LIMIT,
		"remaining_seconds": float(Constants.TICK_LIMIT) / Constants.TICKS_PER_SECOND,
		"result": "playing",
		"reason": "",
		"breaker_pulled": false,
		"doors": doors,
		"map": map,
		"squad": squad,
		"trapped": trapped,
		"enemies": enemies,
		"bullets": [],
		"shots_fired": 0,
		"shots_hit": 0,
		"order_log": [],
		"layout_errors": [],
	}
	return result


func _read_map(value: Variant) -> Array[String]:
	var errors: Array[String] = []
	if value is not Array:
		errors.append("map 必须是字符串数组")
		return errors
	var rows: Array = value
	if rows.size() != Constants.MAP_HEIGHT:
		errors.append("map 行数不对")
		return errors
	var valid := ".#DLBXP12345678abcdefgh"
	for y in rows.size():
		if rows[y] is not String:
			errors.append("map 第 %d 行不是字符串" % (y + 1))
			continue
		var row: String = rows[y]
		if row.length() != Constants.MAP_WIDTH:
			errors.append("map 第 %d 行长度不对" % (y + 1))
			continue
		for ch in row:
			if not valid.contains(ch):
				errors.append("map 第 %d 行有未知字符" % (y + 1))
				break
	if errors.is_empty():
		_state.map = []
		for row in rows:
			_state.map.append(String(row))
	return errors


func _read_map_cells(value: Variant) -> Array[String]:
	var errors: Array[String] = []
	if value is not Dictionary or not value.has("set") or value["set"] is not Dictionary:
		errors.append("cells 必须是带 set 的字典")
		return errors
	for key in value["set"].keys():
		var parsed := _parse_cell_key(key)
		if parsed.is_empty() or not in_bounds(parsed):
			errors.append("cells 的格子坐标不对")
			continue
		var ch: Variant = value["set"][key]
		if ch is not String or ch.length() != 1 or not "#.DLBXP".contains(ch):
			errors.append("cells 的字符不对")
			continue
		_set_map_cell(parsed, ch)
	return errors


func _read_door_overrides(value: Variant) -> Array[String]:
	var errors: Array[String] = []
	if value is not Array:
		errors.append("doors 必须是数组")
		return errors
	for item in value:
		if item is not Dictionary or not _is_cell(item.get("cell", null)):
			errors.append("门的格子不对")
			continue
		var cell: Array = item["cell"]
		var found := false
		for door in _state.doors:
			if door.cell == [int(cell[0]), int(cell[1])]:
				found = true
				if item.has("state"):
					if not ["closed", "locked", "open"].has(item["state"]):
						errors.append("门的状态不对")
					else:
						door.state = item["state"]
				break
		if not found:
			errors.append("doors 只能改已有的门")
	return errors


func _read_squad(value: Variant) -> Array[String]:
	var errors: Array[String] = []
	if value is not Dictionary:
		errors.append("squad 必须是字典")
		return errors
	for id in value.keys():
		if not Constants.SQUAD_IDS.has(id) or value[id] is not Dictionary:
			errors.append("squad 的队员不对")
			continue
		var patch: Dictionary = value[id]
		var unit: Dictionary = _state.squad[id]
		if patch.has("pos"):
			if not _is_point(patch["pos"]):
				errors.append("队员位置不对")
			else:
				unit.pos = _point_copy(patch["pos"])
		if patch.has("hp"):
			if not _is_int(patch["hp"]):
				errors.append("队员字段不对")
			else:
				unit.hp = int(patch["hp"])
		if patch.has("order_progress"):
			if not _is_int(patch["order_progress"]) or int(patch["order_progress"]) < 0:
				errors.append("动作进度不对")
			else:
				unit.order_progress = int(patch["order_progress"])
		if patch.has("down"):
			if patch["down"] is not bool:
				errors.append("队员倒地标记不对")
			else:
				unit.down = patch["down"]
		if patch.has("flashlight"):
			if patch["flashlight"] != null and patch["flashlight"] is not bool:
				errors.append("手电标记不对")
			else:
				unit.flashlight = patch["flashlight"]
		if patch.has("revive_left"):
			if patch["revive_left"] != null and (not _is_int(patch["revive_left"])
					or int(patch["revive_left"]) < 0 or int(patch["revive_left"]) > Constants.REVIVE_LIMIT):
				errors.append("扶人次数不对")
			elif patch["revive_left"] != null:
				unit.revive_left = int(patch["revive_left"])
			else:
				unit.revive_left = null
		if patch.has("down") and patch["down"] == true:
			unit.hp = 0
		if patch.has("hp") and _is_int(patch["hp"]) and int(patch["hp"]) <= 0:
			unit.down = true
		if patch.has("order"):
			var value_order: Variant = patch["order"]
			if value_order == null:
				unit.order = null
				unit.move_target = null
				unit.order_started = false
			elif _layout_order_error(id, value_order, false) != "":
				errors.append("队员指令不对")
			else:
				unit.order = value_order.duplicate(true)
				# 带着进度摆进来的动作早就开始了，不再补记开始。
				unit.order_started = int(unit.order_progress) > 0
				# 构局直接摆一条走在半路的移动指令，得同时把下一段路点摆好。
				unit.move_target = null
				if _is_movement_key(_order_key(unit.order)):
					unit.move_target = 1
		if patch.has("queue"):
			if patch["queue"] is not Array:
				errors.append("队员队列不对")
			elif patch["queue"].size() > Constants.MAX_QUEUE:
				errors.append("队员队列过长")
			else:
				var queue_ok := true
				for item in patch["queue"]:
					if _layout_order_error(id, item, true) != "":
						queue_ok = false
						break
				if not queue_ok:
					errors.append("队员队列里有非法指令")
				else:
					unit.queue = patch["queue"].duplicate(true)
					unit.queue_length = unit.queue.size()
	return errors


func _read_trapped(value: Variant) -> Array[String]:
	var errors: Array[String] = []
	if value is not Dictionary:
		errors.append("trapped 必须是字典")
		return errors
	var patch: Dictionary = value
	var item: Dictionary = _state.trapped
	if patch.has("pos"):
		if not _is_point(patch["pos"]):
			errors.append("被困者位置不对")
		else:
			item.pos = _point_copy(patch["pos"])
	for key in ["hp"]:
		if patch.has(key):
			if not _is_int(patch[key]):
				errors.append("被困者字段不对")
			else:
				item[key] = int(patch[key])
	for key in ["down", "freed"]:
		if patch.has(key):
			if patch[key] is not bool:
				errors.append("被困者字段不对")
			else:
				item[key] = patch[key]
	if patch.has("state"):
		if not ["locked", "following", "stopped"].has(patch["state"]):
			errors.append("被困者状态不对")
		else:
			item.state = patch["state"]
	if patch.has("rescuer"):
		if patch["rescuer"] != null and not Constants.SQUAD_IDS.has(patch["rescuer"]):
			errors.append("被困者的带路人不对")
		else:
			item.rescuer = patch["rescuer"]
	if patch.has("down") and patch["down"] == true:
		item.hp = 0
	if patch.has("hp") and _is_int(patch["hp"]) and int(patch["hp"]) <= 0:
		item.down = true
	if patch.has("trail"):
		if patch["trail"] is not Array:
			errors.append("追赶轨迹不对")
		else:
			item.trail = patch["trail"].duplicate(true)
	if patch.get("freed", item.freed) == false:
		item.state = "locked"
		item.rescuer = null
		item.trail = []
		item.wake_point = null
	elif patch.has("freed") and patch["freed"] == true and not patch.has("state"):
		item.state = "following" if item.rescuer != null else "stopped"
	if item.state == "locked":
		item.rescuer = null
		item.trail = []
		item.wake_point = null
	return errors


func _read_enemies(value: Variant) -> Array[String]:
	var errors: Array[String] = []
	if value is not Dictionary:
		errors.append("enemies 必须是字典")
		return errors
	for id in value.keys():
		var index := Constants.ENEMY_IDS.find(id)
		if index < 0 or value[id] is not Dictionary:
			errors.append("enemies 的敌人不对")
			continue
		var patch: Dictionary = value[id]
		var item: Dictionary = _state.enemies[index]
		if patch.has("pos"):
			if not _is_point(patch["pos"]):
				errors.append("敌人位置不对")
			else:
				item.pos = _point_copy(patch["pos"])
		if patch.has("route"):
			if patch["route"] is not Array:
				errors.append("敌人路线不对")
			else:
				item.route = _copy_points(patch["route"])
		if patch.has("route_index"):
			if not _is_int(patch["route_index"]):
				errors.append("敌人路线索引不对")
			else:
				item.route_index = int(patch["route_index"])
		if patch.has("anchor"):
			if not _is_cell(patch["anchor"]):
				errors.append("敌人锚点不对")
			else:
				item.anchor = [int(patch["anchor"][0]), int(patch["anchor"][1])]
		for key in ["state", "facing", "target", "last_seen", "lost_pos", "sound_point"]:
			if patch.has(key):
				item[key] = patch[key]
		if patch.has("facing"):
			# 构局给的朝向就是这名守卫的原朝向，回岗切巡逻时照它站好。
			item["home_facing"] = patch["facing"]
		for key in ["aim_ticks", "fire_cooldown", "inspect_ticks", "lost_elapsed", "search_ticks"]:
			if patch.has(key):
				if not _is_int(patch[key]):
					errors.append("敌人计时不对")
				else:
					item[key] = int(patch[key])
	return errors


func _read_bullets(value: Variant) -> Array[String]:
	var errors: Array[String] = []
	if value is not Array:
		errors.append("bullets 必须是数组")
		return errors
	for bullet in value:
		if bullet is not Dictionary or not bullet.has("pos") or not bullet.has("vel"):
			errors.append("子弹格式不对")
			continue
		if not _is_point(bullet["pos"]) or not _is_point(bullet["vel"]):
			errors.append("子弹格式不对")
			continue
		if absf(float(bullet["vel"][0])) > Constants.BULLET_VELOCITY_CAP \
				or absf(float(bullet["vel"][1])) > Constants.BULLET_VELOCITY_CAP:
			errors.append("子弹速度不对")
	_state.bullets = value.duplicate(true)
	return errors


func _read_scalar(key: String, value: Variant) -> Array[String]:
	var errors: Array[String] = []
	match key:
		"game_index", "tick", "tick_limit", "shots_fired", "shots_hit":
			if not _is_int(value):
				errors.append("字段 %s 不是整数" % key)
				return errors
			if key == "tick_limit" and int(value) != Constants.TICK_LIMIT:
				errors.append("tick_limit 不对")
				return errors
			if int(value) < 0:
				errors.append("字段 %s 越界" % key)
				return errors
			_state[key] = int(value)
		"paused", "breaker_pulled":
			if value is not bool:
				errors.append("字段 %s 必须是布尔" % key)
				return errors
			_state[key] = value
	return errors


func _is_number(value: Variant) -> bool:
	return value is int or value is float


func _is_int(value: Variant) -> bool:
	if value is int:
		return true
	if value is float and is_equal_approx(value, round(value)):
		return true
	return false


func _is_point(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _is_number(value[0]) and _is_number(value[1])


func _is_cell(value: Variant) -> bool:
	return value is Array and value.size() == 2 and _is_int(value[0]) and _is_int(value[1])


func _point_copy(value: Array) -> Array:
	return [float(value[0]), float(value[1])]


func _copy_points(value: Array) -> Array:
	# 路线格只收整数格；带小数的原样留着，后面校验会把它挡下来。
	var out: Array = []
	if value is not Array:
		return out
	for point in value:
		if _is_cell(point):
			out.append([int(point[0]), int(point[1])])
		else:
			out.append(point)
	return out


func _parse_cell_key(key: Variant) -> Array:
	if key is not String:
		return []
	var pieces: PackedStringArray = key.split(",")
	if pieces.size() != 2 or not pieces[0].is_valid_int() or not pieces[1].is_valid_int():
		return []
	return [int(pieces[0]), int(pieces[1])]


func _set_map_cell(cell: Array, ch: String) -> void:
	_drop_grid()
	var row: String = _state.map[cell[1]]
	var prefix := row.substr(0, cell[0])
	var suffix := row.substr(cell[0] + 1)
	_state.map[cell[1]] = prefix + ch + suffix


func _null_point(value: Variant) -> Variant:
	if value == null:
		return null
	return _point_copy(value)


# ---------- 指令格式 ----------

var _immediate_error := ""

func _order_format_error(unit_id: String, order: Variant) -> String:
	if not Constants.SQUAD_IDS.has(unit_id):
		return "bad_order"
	if order is not Dictionary or order.size() != 1:
		return "bad_order"
	var raw_key: Variant = order.keys()[0]
	if raw_key is not String:
		return "bad_order"
	var key: String = raw_key
	var value: Variant = order[key]
	match key:
		"run", "walk", "crouch":
			if value is not Array or value.size() < 2:
				return "bad_order"
			if typeof(value[0]) != TYPE_NIL and not _is_point(value[0]):
				return "bad_order"
			for point in value.slice(1):
				if not _is_point(point):
					return "bad_order"
			if not OrderQueue.frozen(_state) and typeof(value[0]) == TYPE_NIL:
				return "bad_order"
		"open_door", "unlock":
			if not _is_cell(value):
				return "bad_order"
		"revive":
			if value is not String:
				return "bad_order"
		"pull_breaker", "toggle_flashlight":
			if not (value is bool) or value != true:
				return "bad_order"
		_:
			return "bad_order"
	return ""


func _layout_order_error(unit_id: String, order: Variant, allow_null_start: bool) -> String:
	# 构局里的指令和队列项只按格式和角色先验一遍，位置和局面等轮到执行再看。
	if order is not Dictionary or order.size() != 1:
		return "指令格式不对"
	if order.keys()[0] is not String:
		return "指令格式不对"
	var key: String = order.keys()[0]
	var value: Variant = order[key]
	match key:
		"run", "walk", "crouch":
			if value is not Array or value.size() < 2:
				return "移动指令不对"
			if value[0] == null:
				if not allow_null_start:
					return "移动指令起点不对"
			elif not _is_point(value[0]):
				return "移动指令起点不对"
			for point in value.slice(1):
				if not _is_point(point):
					return "移动指令路点不对"
		"open_door", "unlock":
			if not _is_cell(value):
				return "门指令不对"
		"revive":
			if value is not String:
				return "扶人指令不对"
		"pull_breaker", "toggle_flashlight":
			if not (value is bool) or value != true:
				return "动作指令不对"
		_:
			return "未知指令"
	if _order_wrong_unit(unit_id, order):
		return "指令角色不对"
	return ""


func _order_wrong_unit(unit_id: String, order: Dictionary) -> bool:
	var key: String = str(order.keys()[0])
	if key == "toggle_flashlight" and unit_id != "lead":
		return true
	if key == "revive" and unit_id != "medic":
		return true
	if (key == "unlock" or key == "pull_breaker") and unit_id != "engineer":
		return true
	return false


func _order_result(ok: bool, reason: String, queued: bool, unit_id: String) -> Dictionary:
	return {"ok": ok, "reason": reason, "queued": queued,
		"queue_length": _queue_len(unit_id)}


func _queue_len(unit_id: String) -> int:
	if _state.squad.has(unit_id):
		return int(_state.squad[unit_id].queue_length)
	return 0


func _is_toggle(order: Dictionary) -> bool:
	return order.keys().size() == 1 and order.keys()[0] == "toggle_flashlight"


func _order_key(order: Dictionary) -> String:
	for key in order.keys():
		return str(key)
	return ""


func _immediate_ok(unit_id: String, order: Dictionary) -> bool:
	# 立即下令的完整校验；失败原因通过 _immediate_error 带回。
	var key := _order_key(order)
	var unit: Dictionary = _state.squad[unit_id]
	if key == "run" or key == "walk" or key == "crouch":
		var points: Array = order[key]
		if distance(unit.pos, points[0]) > Constants.START_TOLERANCE + EPS:
			_immediate_error = "start_mismatch"
			return false
		unit.move_target = 1
		unit.order_progress = 0
		return true
	if key == "toggle_flashlight":
		return true
	if key == "revive":
		var target: String = str(order[key])
		if unit.revive_left <= 0:
			_immediate_error = "no_revive_left"
			return false
		if not Constants.SQUAD_IDS.has(target) or target == unit_id \
				or not _state.squad[target].down:
			_immediate_error = "invalid_target"
			return false
		if distance(unit.pos, _state.squad[target].pos) > Constants.RESCUE_RANGE + EPS:
			_immediate_error = "out_of_range"
			return false
		return true
	if key == "open_door" or key == "unlock":
		var cell: Array = order[key]
		var found: Variant = _door_at(cell)
		if key == "open_door":
			if found == null or found.kind != "normal" or found.state != "closed":
				_immediate_error = "invalid_target"
				return false
		else:
			if found == null or found.kind != "locked" or found.state != "locked":
				_immediate_error = "invalid_target"
				return false
		if distance(unit.pos, cell) > Constants.INTERACT_RANGE + EPS:
			_immediate_error = "out_of_range"
			return false
		return true
	if key == "pull_breaker":
		if _state.breaker_pulled:
			_immediate_error = "breaker_already_pulled"
			return false
		if distance(unit.pos, _breaker_cell()) > Constants.INTERACT_RANGE + EPS:
			_immediate_error = "out_of_range"
			return false
		return true
	_immediate_error = "bad_order"
	return false


func _door_at(cell: Array) -> Variant:
	for door in _state.doors:
		if door.cell == cell:
			return door
	return null


func _breaker_cell() -> Array:
	_ensure_grid()
	return _breaker_cell_cache


# ---------- 一步内的推进 ----------

func _run_step() -> void:
	_state.order_log.clear()
	_phase_orders()
	_phase_move_squad()
	_phase_move_enemies()
	_phase_recognize()
	_phase_bullets()
	_phase_finish()
	_refresh_vision()


func _phase_orders() -> void:
	# 记下这一步谁动了、谁被挡住、步前谁就站着，停格分位要用。
	_step_flags = {
		"moved": {},
		"travel": {},
		"blocked": {},
		"blocked_prev": _step_flags.get("blocked", {}),
		"stopped_before": {},
		"start_pos": {},
		"path": {},
		"gait": {},
		"enemy_pos_start": {},
	}
	for id in Constants.SQUAD_IDS:
		var unit: Dictionary = _state.squad[id]
		_step_flags.start_pos[id] = _point_copy(unit.pos)
		var idle: bool = unit.down or unit.order == null \
			or not _is_movement_key(_order_key(unit.order)) \
			or bool(_step_flags.blocked_prev.get(id, false))
		_step_flags.stopped_before[id] = idle
	_step_flags.stopped_before["trapped"] = \
		_state.trapped.down or _state.trapped.state != "following"
	for id in Constants.SQUAD_IDS:
		var unit: Dictionary = _state.squad[id]
		if unit.down:
			if unit.order != null:
				_log(id, unit.order, "cancelled", "unit_down")
			unit.order = null
			unit.order_progress = 0
			unit.order_started = false
			unit.move_target = null
			continue
		_advance_unit_orders(id, unit)


func _advance_unit_orders(id: String, unit: Dictionary) -> void:
	var guard_count := 0
	while guard_count < 32:
		guard_count += 1
		if unit.order == null:
			if not OrderQueue.queued(unit):
				return
			var queued: Variant = OrderQueue.take_next(unit)
			var begin_error := _order_start_error(id, unit, queued)
			if begin_error == "":
				if _is_toggle(queued):
					_log(id, queued, "accepted", "")
					unit.flashlight = not bool(unit.flashlight)
					_log(id, queued, "completed", "")
					_refresh_derived()
					continue
				unit.order = queued.duplicate(true)
				unit.order_progress = 0
				unit.order_started = true
				unit.move_target = 1 if _is_movement_key(_order_key(queued)) else null
				_log(id, unit.order, "accepted", "")
			else:
				_log(id, queued, "skipped", begin_error)
				continue
		if unit.order == null:
			continue
		if not bool(unit.order_started):
			_log(id, unit.order, "accepted", "")
			unit.order_started = true
		var key := _order_key(unit.order)
		if _is_movement_key(key):
			# 走路由这一步的移动阶段负责，这里只把指令摆上。
			return
		var action_error := _valid_error(id, unit.order)
		if action_error != "":
			_log(id, unit.order, "cancelled", action_error)
			unit.order = null
			unit.order_progress = 0
			unit.order_started = false
			continue
		unit.order_progress += 1
		if unit.order_progress >= _action_duration(key):
			_complete_action(unit, unit.order)
			_log(id, unit.order, "completed", "")
			unit.order = null
			unit.order_progress = 0
			unit.order_started = false
			return
		return


func _is_movement_key(key: String) -> bool:
	return key == "run" or key == "walk" or key == "crouch"


func _movement_speed(key: String) -> float:
	if key == "run":
		return Constants.RUN_SPEED
	if key == "walk":
		return Constants.WALK_SPEED
	return Constants.CROUCH_SPEED


func _action_duration(key: String) -> int:
	match key:
		"open_door":
			return Constants.OPEN_DOOR_DURATION
		"unlock":
			return Constants.UNLOCK_DURATION
		"pull_breaker":
			return Constants.BREAKER_DURATION
		"revive":
			return Constants.REVIVE_DURATION
	return 0


func _order_start_error(id: String, unit: Dictionary, order: Variant) -> String:
	# 排队的一条轮到开始时，按当下局面核对格式、角色和站立；开关手电不耗时，直接放行。
	var format_error := _order_format_error(id, order)
	if format_error != "":
		return format_error
	if _order_wrong_unit(id, order):
		return "wrong_unit"
	if unit.down:
		return "unit_down"
	if _is_toggle(order):
		return ""
	return _valid_error(id, order)


func _valid_error(id: String, order: Dictionary) -> String:
	# 动作和即时移动的完整核对；过不了就把原因带回去。
	_immediate_error = ""
	if _immediate_ok(id, order):
		return ""
	return _immediate_error


func _log(unit_id: String, order: Variant, event: String, reason: String) -> void:
	_state.order_log.append({"unit": unit_id, "order": order.duplicate(true),
		"event": event, "reason": reason})


func _complete_action(unit: Dictionary, order: Dictionary) -> void:
	var key := _order_key(order)
	match key:
		"open_door", "unlock":
			var door: Variant = _door_at(order[key])
			if door != null:
				door.state = "open"
				_drop_grid()
		"pull_breaker":
			_state.breaker_pulled = true
		"revive":
			var target: String = str(order[key])
			if _state.squad.has(target):
				_state.squad[target].hp = Constants.SQUAD_MAX_HP
				_state.squad[target].down = false
				unit.revive_left = max(0, int(unit.revive_left) - 1)


func _move_unit_this_step(id: String, unit: Dictionary, key: String) -> void:
	var points: Array = unit.order[key]
	if unit.get("move_target", null) == null:
		unit.move_target = 1
	var remaining: float = _movement_speed(key)
	var moved := false
	var travelled := 0.0
	# 这一步真正走过的折线，把到达的中间路点都记下，跟随的人照着它拐弯。
	var path: Array = []
	while remaining > EPS:
		var raw_target: Variant = unit.get("move_target", 0)
		var index := 1 if raw_target == null else int(raw_target)
		if index >= points.size():
			break
		var target: Array = points[index]
		var from: Array = unit.pos
		var gap := distance(from, target)
		if gap <= EPS:
			unit.move_target = index + 1
			continue
		var travel: float = minf(remaining, gap)
		var next: Array = [float(from[0]) + (float(target[0]) - float(from[0])) * travel / gap,
			float(from[1]) + (float(target[1]) - float(from[1])) * travel / gap]
		if not _unit_move_allowed(from, next):
			break
		unit.pos = next
		moved = true
		travelled += travel
		remaining -= travel
		if travel >= gap - EPS:
			unit.move_target = index + 1
			path.append(_point_copy(target))
	if moved:
		unit.cell = cell_of(unit.pos)
		path.append(_point_copy(unit.pos))
		_step_flags.path[id] = path
	var end_target: Variant = unit.get("move_target", null)
	if end_target == null or int(end_target) >= points.size():
		_log(id, unit.order, "completed", "")
		unit.order = null
		unit.order_progress = 0
		unit.order_started = false
		unit.move_target = null
	_step_flags.moved[id] = moved
	_step_flags.travel[id] = travelled
	if moved:
		_step_flags.gait[id] = key
	if not moved and unit.order != null and _is_movement_key(_order_key(unit.order)):
		_step_flags.blocked[id] = true


func _unit_move_allowed(from: Array, to: Array) -> bool:
	# 队员沿直线线段前进；墙、门、总闸和敌人所在格都不能碰。
	if _terrain_blocked_segment(from, to):
		return false
	if _enemy_in_cell(cell_of(to)):
		return false
	for enemy in _state.enemies:
		if _segment_hits_unit_cell(from, to, enemy.cell, 0.0):
			return false
	return true


func _enemy_in_cell(cell: Array) -> bool:
	for enemy in _state.enemies:
		if _cell_equals(enemy.cell, cell):
			return true
	return false


func _terrain_blocked_segment(from: Array, to: Array) -> bool:
	_ensure_grid()
	# 终点按四舍五入算格：舍入后进墙格或总闸格，就算只贴着格边走也不许停。
	var landing: Array = cell_of(to)
	if _cell_blocked(landing) or tile_at(landing) == "B":
		return true
	for cell in _line_tiles(from, to):
		if _cell_blocked(cell):
			return true
		if tile_at(cell) == "B":
			return true
	return false


func _segment_hits_unit_cell(from: Array, to: Array, cell: Array, radius: float) -> bool:
	# 单位格按中心半径 0.5 的方框近似，用 64 位浮点算线段与方框内部求交；
	# 别用 32 位的向量，差一丝就分不出压在格边和已经进格。
	var half := Constants.CELL_HALF + radius
	var lo_x: float = float(cell[0]) - half
	var hi_x: float = float(cell[0]) + half
	var lo_y: float = float(cell[1]) - half
	var hi_y: float = float(cell[1]) + half
	var ax: float = float(from[0])
	var ay: float = float(from[1])
	var bx: float = float(to[0])
	var by: float = float(to[1])
	if absf(bx - ax) <= EPS and absf(by - ay) <= EPS:
		return ax > lo_x + EPS and ax < hi_x - EPS \
			and ay > lo_y + EPS and ay < hi_y - EPS
	var t0 := 0.0
	var t1 := 1.0
	if absf(bx - ax) <= EPS:
		if ax <= lo_x + EPS or ax >= hi_x - EPS:
			return false
	else:
		var q0 := (lo_x - ax) / (bx - ax)
		var q1 := (hi_x - ax) / (bx - ax)
		t0 = maxf(t0, minf(q0, q1))
		t1 = minf(t1, maxf(q0, q1))
	if absf(by - ay) <= EPS:
		if ay <= lo_y + EPS or ay >= hi_y - EPS:
			return false
	else:
		var r0 := (lo_y - ay) / (by - ay)
		var r1 := (hi_y - ay) / (by - ay)
		t0 = maxf(t0, minf(r0, r1))
		t1 = minf(t1, maxf(r0, r1))
	return t1 - t0 > EPS and t0 < 1.0 - EPS and t1 > EPS


func _phase_move_squad() -> void:
	# 收指令和动作都办完了，三名队员才按队长、医护、工兵依次挪窝；
	# 再处理救出、接手和跟随，最后收停格。
	for id in Constants.SQUAD_IDS:
		var unit: Dictionary = _state.squad[id]
		if unit.down or unit.order == null:
			continue
		var key := _order_key(unit.order)
		if _is_movement_key(key):
			_move_unit_this_step(id, unit, key)
	_update_trapped()
	_resolve_friendly_stops()


# ---------- 被困的人：救出、接手、跟随 ----------

func _update_trapped() -> void:
	# 每步先看能不能救出或接手，再看带路者有没有倒下，最后才沿折线走。
	var item: Dictionary = _state.trapped
	if item.down:
		return
	if not item.freed:
		_try_rescue()
		return
	if item.state == "stopped":
		_try_handover()
		return
	if item.state != "following":
		return
	var rescue_id := str(item.rescuer)
	if not Constants.SQUAD_IDS.has(rescue_id) or _state.squad[rescue_id].down:
		_stop_trapped()
		return
	_follow_step(rescue_id)


func _try_rescue() -> void:
	# 锁门开了以后，站着的队员走到 1.5 格以内就救出；当步只建路线。
	var item: Dictionary = _state.trapped
	if item.down or item.freed or not _locked_door_open():
		return
	var pick := _first_member_within(item.pos)
	if pick == "":
		return
	item.freed = true
	_begin_follow(item, pick)


func _try_handover() -> void:
	# 停在原地的人，等别的站着的队员进入 1.5 格再改跟；当步只建路线。
	var item: Dictionary = _state.trapped
	if item.down or not item.freed or item.state != "stopped":
		return
	var pick := _first_member_within(item.pos)
	if pick == "":
		return
	_begin_follow(item, pick)


func _begin_follow(item: Dictionary, pick: String) -> void:
	# 救出和接手都是当步只挂上带路人、连好折线，下一步才走。
	item.state = "following"
	item.rescuer = pick
	item.trail = _connect_points(item.pos, _state.squad[pick].pos)
	_update_wake_point()


func _stop_trapped() -> void:
	var item: Dictionary = _state.trapped
	item.state = "stopped"
	item.rescuer = null
	item.wake_point = null
	item.trail = []


func _first_member_within(pos: Array) -> String:
	# 同时有几个人够得着时，按队长、医护、工兵的次序选。
	for id in Constants.SQUAD_IDS:
		var unit: Dictionary = _state.squad[id]
		if unit.down:
			continue
		if distance(pos, unit.pos) <= Constants.RESCUE_RANGE + EPS:
			return id
	return ""


func _locked_door_open() -> bool:
	for door in _state.doors:
		if door.kind == "locked":
			return door.state == "open"
	return false


func _follow_step(rescue_id: String) -> void:
	# 追加带路者这一步实际走过的折线，再沿折线朝跟点走。
	var item: Dictionary = _state.trapped
	var walked: Array = _step_flags.path.get(rescue_id, [])
	for point in walked:
		_append_trail_point(point)
	_append_trail_point(_state.squad[rescue_id].pos)
	var need := maxf(0.0, _trail_length(item.trail) - Constants.FOLLOW_GAP)
	if need <= EPS:
		_update_wake_point()
		return
	var budget: float = Constants.FOLLOW_CATCHUP_SPEED
	if bool(_step_flags.moved.get(rescue_id, false)):
		budget = float(_step_flags.travel.get(rescue_id, 0.0))
	var moved := _advance_trapped(minf(budget, need))
	_step_flags.moved["trapped"] = moved > EPS
	_update_wake_point()


func _connect_points(from: Array, to: Array) -> Array:
	# 直达没挡就一条直线，有转角就沿可走格中心绕过去。
	var path: Array = []
	if distance(from, to) <= EPS:
		return [_point_copy(from)]
	if _line_segment_clear(from, to):
		return [_point_copy(from), _point_copy(to)]
	var cells := _cell_path(cell_of(from), cell_of(to))
	if cells.is_empty():
		# 没有能走通的路就不给连线，免得轨迹穿过墙和锁着的门。
		return []
	path.append(_point_copy(from))
	for i in range(1, cells.size() - 1):
		path.append([float(cells[i][0]), float(cells[i][1])])
	path.append(_point_copy(to))
	return path


func _cell_path(from: Array, to: Array) -> Array:
	# 四邻广度优先，上、右、下、左的顺序找最短路，只走地板和开着的门。
	if from == to:
		return [from]
	var seen := {str(from): true}
	var queue: Array = [[from, [from]]]
	var directions := [[0, -1], [1, 0], [0, 1], [-1, 0]]
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		var cell: Array = item[0]
		for d in directions:
			var next: Array = [int(cell[0]) + int(d[0]), int(cell[1]) + int(d[1])]
			if seen.has(str(next)) or not _enemy_cell_open(next):
				continue
			var line: Array = item[1].duplicate()
			line.append(next)
			if next == to:
				return line
			seen[str(next)] = true
			queue.append([next, line])
	return []


func _enemy_cell_open(cell: Array) -> bool:
	# 敌人和被困者只走地板和开着的门：墙、没开的门、总闸都不走。
	if not _walkable_tile(cell):
		return false
	if tile_at(cell) == "B":
		return false
	for door in _state.doors:
		if door.cell == cell and door.state != "open":
			return false
	return true


func _trail_length(trail: Array) -> float:
	var total := 0.0
	for i in range(1, trail.size()):
		total += distance(trail[i - 1], trail[i])
	return total


func _append_trail_point(point: Array) -> void:
	# 同一方向就拉直，拐点、折返点都留着。
	var trail: Array = _state.trapped.trail
	if trail.is_empty():
		trail.append(_point_copy(point))
		return
	var last: Array = trail[-1]
	if distance(last, point) <= EPS:
		return
	if trail.size() >= 2:
		var prev: Array = trail[-2]
		var d1: Array = [float(last[0]) - float(prev[0]), float(last[1]) - float(prev[1])]
		var d2: Array = [float(point[0]) - float(last[0]), float(point[1]) - float(last[1])]
		var cross: float = float(d1[0]) * float(d2[1]) - float(d1[1]) * float(d2[0])
		var dot: float = float(d1[0]) * float(d2[0]) + float(d1[1]) * float(d2[1])
		if absf(cross) <= EPS and dot > 0.0:
			trail[-1] = _point_copy(point)
			return
	trail.append(_point_copy(point))


func _update_wake_point() -> void:
	# 从折线尾端按路长倒量 1 格，不够就取被困者原处。
	var item: Dictionary = _state.trapped
	var trail: Array = item.trail
	if trail.is_empty():
		item.wake_point = null
		return
	var remain: float = Constants.FOLLOW_GAP
	for i in range(trail.size() - 1, 0, -1):
		var tail: Array = trail[i]
		var front: Array = trail[i - 1]
		var seg := distance(tail, front)
		if seg >= remain - EPS:
			var ratio: float = remain / seg if seg > EPS else 0.0
			item.wake_point = [float(tail[0]) + (float(front[0]) - float(tail[0])) * ratio,
				float(tail[1]) + (float(front[1]) - float(tail[1])) * ratio]
			return
		remain -= seg
	item.wake_point = _point_copy(trail[0])


func _advance_trapped(amount: float) -> float:
	# 沿折线前进，删去已走段；下一步再进敌格就停住，路线留着。
	var item: Dictionary = _state.trapped
	var trail: Array = item.trail
	var remaining := amount
	var moved := 0.0
	while remaining > EPS and trail.size() >= 2:
		var from: Array = trail[0]
		var to: Array = trail[1]
		var seg := distance(from, to)
		if seg <= EPS:
			trail.remove_at(0)
			continue
		var travel: float = minf(remaining, seg)
		var next: Array = [float(from[0]) + (float(to[0]) - float(from[0])) * travel / seg,
			float(from[1]) + (float(to[1]) - float(from[1])) * travel / seg]
		if _terrain_blocked_segment(from, next) or _enemy_in_cell(cell_of(next)):
			break
		item.pos = next
		item.cell = cell_of(next)
		moved += travel
		remaining -= travel
		if travel >= seg - EPS:
			trail.remove_at(0)
		else:
			trail[0] = _point_copy(next)
	if trail.size() == 1:
		item.pos = _point_copy(trail[0])
		item.cell = cell_of(item.pos)
	return moved


func _trail_on_displace(id: String, cell: Array) -> void:
	# 带路者被分位挪走，把这一段接在折线尾端，不让被困者白跟一截。
	var item: Dictionary = _state.trapped
	if not item.freed or item.state != "following" or item.rescuer != id:
		return
	_append_trail_point([float(cell[0]), float(cell[1])])
	_update_wake_point()


func _phase_move_enemies() -> void:
	# 记下这一步开始时谁占着哪一格：本步才让出的格，别人要等下一步才能进。
	_enemy_taken = []
	for id in Constants.SQUAD_IDS:
		_enemy_taken.append(cell_of(_state.squad[id].pos))
	_enemy_taken.append(cell_of(_state.trapped.pos))
	for enemy in _state.enemies:
		_enemy_taken.append(cell_of(enemy.pos))
		_step_flags.enemy_pos_start[enemy.id] = _point_copy(enemy.pos)
	for enemy in _state.enemies:
		match enemy.state:
			"巡逻":
				_move_patrol(enemy)
			"查看":
				InspectChase.move_inspect(self, enemy)
			"追击":
				InspectChase.move_chase(self, enemy)
			"返回":
				_move_return(enemy)
		enemy.cell = cell_of(enemy.pos)
		_sync_enemy_internal(enemy)
	_refresh_derived()


func _phase_recognize() -> void:
	# 先看人、再听声：这一步刚丢了最后一个目标的，先不听也不去查看。
	var sounds: Array = _step_sounds()
	for i in _state.enemies.size():
		var enemy: Dictionary = _state.enemies[i]
		var lost_now: bool = _move_enemy_senses(i)
		InspectChase.listen(self, enemy, sounds, lost_now,
			_step_flags.enemy_pos_start.get(enemy.id, null))
		_sync_enemy_internal(enemy)


func _step_sounds() -> Array:
	# 三名队员里步前步后位置真的变了的，各发一次脚步声，声源取走完后的位置。
	var out: Array = []
	for id in Constants.SQUAD_IDS:
		if not bool(_step_flags.moved.get(id, false)):
			continue
		var start: Variant = _step_flags.start_pos.get(id, null)
		if start != null and distance(start, _state.squad[id].pos) <= EPS:
			continue
		out.append({
			"pos": _point_copy(_state.squad[id].pos),
			"gait": str(_step_flags.gait.get(id, "walk")),
			"unit": id,
		})
	return out


func _move_patrol(enemy: Dictionary) -> void:
	# 单点站岗不动；两点路线到达端点就刷新锚点，剩余余量留到下一步折返。
	if enemy.route.size() == 1:
		return
	var goal: Array = enemy.route[1 - int(enemy.route_index)]
	if distance(enemy.pos, goal) <= EPS:
		enemy.pos = _point_copy(goal)
		enemy.route_index = 1 - int(enemy.route_index)
		enemy.anchor = [int(goal[0]), int(goal[1])]
		return
	var budget: float = Constants.PATROL_SPEED
	while budget > EPS and distance(enemy.pos, goal) > EPS:
		var step: float = minf(budget, distance(enemy.pos, goal))
		var result := _move_enemy_line(enemy, goal, step)
		if not result[0]:
			return
		enemy.facing = _facing_for(result[1], enemy.facing)
		budget -= step
		if distance(enemy.pos, goal) <= EPS:
			enemy.pos = _point_copy(goal)
			enemy.route_index = 1 - int(enemy.route_index)
			enemy.anchor = [int(goal[0]), int(goal[1])]
			return


func _move_return(enemy: Dictionary) -> void:
	# 丢目标返回：前 60 步向最后所见处搜寻，随后回锚点，到岗并满 600 步才转巡逻。
	# 查看满 360 步转来的返回没有丢目标计时，走到锚点那一步就切巡逻。
	# 路上能绕开挡路的人就绕；绕不开、或者岗位被人占着，就到旁边最近的可达空格等。
	var is_lost: bool = bool(enemy.get("lost_return", false))
	var elapsed := int(enemy.get("lost_elapsed", 0))
	var anchor_point: Array = [float(enemy.anchor[0]), float(enemy.anchor[1])]
	if is_lost and elapsed < Constants.SEARCH_WINDOW and enemy.last_seen != null:
		var search_goal: Array = enemy.last_seen
		if not bool(enemy.search_arrived):
			if distance(enemy.pos, search_goal) > EPS \
					and _search_step_worth_it(enemy, search_goal, elapsed):
				_return_walk(enemy, search_goal, Constants.SEARCH_SPEED, false)
			if distance(enemy.pos, search_goal) <= EPS:
				enemy.search_arrived = true
	elif distance(enemy.pos, anchor_point) > EPS:
		if not _return_walk(enemy, anchor_point, Constants.RETURN_SPEED, true):
			_wait_near_anchor(enemy, anchor_point)
	else:
		enemy.pos = _point_copy(anchor_point)
	_finish_return_step(enemy, elapsed, is_lost, anchor_point)


func _finish_return_step(enemy: Dictionary, elapsed: int, is_lost: bool,
		anchor_point: Array) -> void:
	# 丢目标返回每步都记一步；站回锚点且满 600 步的那一步切回巡逻。
	if not is_lost:
		if distance(enemy.pos, anchor_point) <= EPS:
			enemy.pos = _point_copy(anchor_point)
			_clear_return(enemy)
		return
	elapsed += 1
	enemy.lost_elapsed = elapsed
	enemy.search_ticks = mini(Constants.SEARCH_WINDOW, elapsed)
	if distance(enemy.pos, anchor_point) <= EPS:
		enemy.pos = _point_copy(anchor_point)
		if elapsed >= Constants.LOST_TOTAL:
			_clear_return(enemy)


func _return_walk(enemy: Dictionary, goal: Array, speed: float, strict: bool) -> bool:
	# 朝目标点挪一小步，能绕开挡路的人就绕。走成了返回 true。
	var path: Array = _enemy_route(enemy, goal, strict)
	if path.size() < 2:
		return false
	var from: Array = enemy.pos
	var point: Array = path[1]
	var gap: float = distance(from, point)
	if gap <= EPS:
		return false
	var travel: float = minf(speed, gap)
	var next: Array = [float(from[0]) + (float(point[0]) - float(from[0])) * travel / gap,
		float(from[1]) + (float(point[1]) - float(from[1])) * travel / gap]
	var result: Array = _move_enemy_line(enemy, next, travel)
	if not result[0]:
		return false
	enemy.facing = _facing_for(result[1], enemy.facing)
	return true


func _wait_near_anchor(enemy: Dictionary, anchor_point: Array) -> void:
	# 岗位被占或通道堵死：挪到离岗位最近的那格能走到的空地上等着，一让开就回去。
	var spot: Variant = _waiting_cell(enemy, anchor_point)
	if spot == null:
		return
	var target: Array = [float(spot[0]), float(spot[1])]
	if distance(enemy.pos, target) <= EPS:
		return
	_return_walk(enemy, target, Constants.RETURN_SPEED, true)


func _waiting_cell(enemy: Dictionary, anchor_point: Array) -> Variant:
	# 候着的格子：从自己脚下能走到、还没人占的空格，离岗位最近的那一个。
	# 远近次序照停格那条：四邻最短路步数、直线距离、从正北顺时针的角度。
	var anchor: Array = cell_of(anchor_point)
	var back: Dictionary = _walk_steps(anchor)
	var here: Array = cell_of(enemy.pos)
	var reach: Array = [[here[0], here[1]]]
	var seen := {str(here): true}
	var head := 0
	while head < reach.size():
		var cell: Array = reach[head]
		head += 1
		for d in [[0, -1], [1, 0], [0, 1], [-1, 0]]:
			var nxt: Array = [int(cell[0]) + int(d[0]), int(cell[1]) + int(d[1])]
			if seen.has(str(nxt)) or not _enemy_cell_open(nxt):
				continue
			if _enemy_cell_taken(nxt) and not _cell_equals(nxt, here):
				continue
			seen[str(nxt)] = true
			reach.append(nxt)
	var best: Variant = null
	var best_key: Array = []
	for cell in reach:
		if _enemy_cell_taken(cell) and not _cell_equals(cell, here):
			continue
		var steps: Variant = back.get(str(cell), null)
		if steps == null:
			continue
		var here_key: Array = _cell_order_key(cell, anchor, int(steps))
		if best == null or _key_before(here_key, best_key):
			best = cell
			best_key = here_key
	return best


func _enemy_route(enemy: Dictionary, goal: Array, strict: bool = false) -> Array:
	# 敌人朝目标点走的路：直走不被人挡住就直走；有弯就经能走的格中心绕。
	# strict 为真时绕不开也算没路；不然就退回按静态地形走，撞上人再等。
	var from: Array = enemy.pos
	if distance(from, goal) <= EPS:
		return [_point_copy(from)]
	if _enemy_line_free(enemy, goal):
		return [_point_copy(from), _point_copy(goal)]
	var path: Array = _enemy_cell_path(from, goal, true)
	if not path.is_empty():
		return path
	if strict:
		return []
	path = _enemy_cell_path(from, goal, false)
	if not path.is_empty():
		return path
	return _connect_points(from, goal)


func _enemy_line_free(enemy: Dictionary, goal: Array) -> bool:
	# 直线走过去既不穿地形，也不越过别人此刻占着的格。
	if not _line_segment_clear(enemy.pos, goal):
		return false
	var own: Array = cell_of(enemy.pos)
	for cell in _line_tiles(enemy.pos, goal):
		if _cell_equals(cell, own):
			continue
		if _enemy_cell_taken(cell):
			return false
	var finish: Array = cell_of(goal)
	if not _cell_equals(finish, own) and _enemy_cell_taken(finish):
		return false
	return true


func _enemy_cell_path(from: Array, to: Array, avoid_units: bool) -> Array:
	# 四邻广度优先，上、右、下、左的顺序找最短路，只走地板和开着的门；
	# avoid_units 为真时，别人此刻占着的格既不穿过也不落地。
	var start: Array = cell_of(from)
	var finish: Array = cell_of(to)
	if start == finish:
		return []
	var came := {str(start): null}
	var queue: Array = [start]
	var head := 0
	while head < queue.size():
		var cell: Array = queue[head]
		head += 1
		if cell == finish:
			break
		for d in [[0, -1], [1, 0], [0, 1], [-1, 0]]:
			var nxt: Array = [int(cell[0]) + int(d[0]), int(cell[1]) + int(d[1])]
			if came.has(str(nxt)) or not _enemy_cell_open(nxt):
				continue
			if avoid_units and _enemy_cell_taken(nxt):
				continue
			came[str(nxt)] = cell
			queue.append(nxt)
	if not came.has(str(finish)):
		return []
	var line: Array = [finish]
	var cur: Array = finish
	while came[str(cur)] != null:
		cur = came[str(cur)]
		line.append(cur)
	line.reverse()
	var out: Array = [_point_copy(from)]
	for i in range(1, line.size() - 1):
		out.append([float(line[i][0]), float(line[i][1])])
	out.append(_point_copy(to))
	return out


func _search_step_worth_it(enemy: Dictionary, goal: Array, elapsed: int) -> bool:
	# 搜寻的一小步：按能走的路取下一小段，不许离开丢失点超过 1.5 格，
	# 也不许走进让回程来不及的位置。
	var path: Array = _enemy_route(enemy, goal, false)
	if path.size() < 2:
		return false
	var point: Array = path[1]
	var gap: float = distance(enemy.pos, point)
	if gap <= EPS:
		return false
	var travel: float = minf(Constants.SEARCH_SPEED, gap)
	var next: Array = [float(enemy.pos[0]) + (float(point[0]) - float(enemy.pos[0])) * travel / gap,
		float(enemy.pos[1]) + (float(point[1]) - float(enemy.pos[1])) * travel / gap]
	if not _line_segment_clear(enemy.pos, next):
		return false
	if enemy.lost_pos != null \
			and distance(next, enemy.lost_pos) > Constants.SEARCH_MAX_DISTANCE + EPS:
		return false
	var back_steps := int(ceil((_static_return_length(next, enemy.anchor) - EPS)
		/ Constants.RETURN_SPEED))
	var search_left := Constants.SEARCH_WINDOW - (elapsed + 1)
	return back_steps + search_left <= Constants.LOST_TOTAL - (elapsed + 1)


func _clear_return(enemy: Dictionary) -> void:
	enemy.state = "巡逻"
	enemy.lost_elapsed = 0
	enemy.search_ticks = 0
	enemy.last_seen = null
	enemy.lost_pos = null
	enemy.lost_return = false
	enemy.facing = _route_facing(enemy)


func _route_facing(enemy: Dictionary) -> String:
	# 两点路线朝下一段取朝向，单点站岗回到原来的朝向。
	if enemy.route.size() == 2:
		var next: Array = enemy.route[1 - int(enemy.route_index)]
		return _facing_for([float(next[0]) - float(enemy.pos[0]),
			float(next[1]) - float(enemy.pos[1])], enemy.facing)
	return str(enemy.get("home_facing", enemy.facing))


func _facing_for(delta: Array, current: String = "north") -> String:
	# 四向里取最接近的，平手先取水平；没挪窝就保持原朝向。
	var dx: float = float(delta[0])
	var dy: float = float(delta[1])
	if absf(dx) <= EPS and absf(dy) <= EPS:
		return current
	if absf(dx) >= absf(dy):
		return "east" if dx > 0.0 else "west"
	return "south" if dy > 0.0 else "north"


func _move_enemy_line(enemy: Dictionary, goal: Array, amount: float) -> Array:
	if not _line_segment_clear(enemy.pos, goal):
		return [false, [0.0, 0.0]]
	var gap := distance(enemy.pos, goal)
	if gap <= EPS:
		return [false, [0.0, 0.0]]
	var travel: float = minf(amount, gap)
	var delta: Array = [(float(goal[0]) - float(enemy.pos[0])) * travel / gap,
		(float(goal[1]) - float(enemy.pos[1])) * travel / gap]
	var next: Array = [float(enemy.pos[0]) + float(delta[0]),
		float(enemy.pos[1]) + float(delta[1])]
	var start_cell: Array = cell_of(enemy.pos)
	var next_cell: Array = cell_of(next)
	if next_cell[0] != start_cell[0] or next_cell[1] != start_cell[1]:
		# 挪进别的格才要查地形和别人占的格；没出格就照走。
		if not _walkable_point(next):
			return [false, [0.0, 0.0]]
		if not _enemy_cells_free(enemy, next):
			return [false, [0.0, 0.0]]
	enemy.pos = next
	# 这一步占住的格子立刻记下，后面挪窝的同伴既不能穿过也不能停进来。
	_enemy_taken.append(cell_of(next))
	return [true, delta]


func _enemy_cells_free(enemy: Dictionary, next: Array) -> bool:
	# 敌人不穿过、不停进这一步开始时被别人占着的格；自己脚下那格不算。
	var from_cell: Array = cell_of(enemy.pos)
	for cell in _line_tiles(enemy.pos, next):
		if _cell_equals(cell, from_cell):
			continue
		if _enemy_cell_taken(cell):
			return false
	var landing: Array = cell_of(next)
	if _cell_equals(landing, from_cell):
		return true
	return not _enemy_cell_taken(landing)


func _enemy_cell_taken(cell: Array) -> bool:
	for taken in _enemy_taken:
		if _cell_equals(cell, taken):
			return true
	return false


func _walkable_point(point: Array) -> bool:
	# 落点看它四舍五入落在哪一格：关着或锁着的门不能站，墙和总闸也不能站。
	return _standable_tile(cell_of(point))


func _line_segment_clear(from: Array, to: Array) -> bool:
	# 直线走得通：不穿墙、不穿没开的门、不压总闸，终点落的那格也得能站。
	_ensure_grid()
	if _cell_blocked(cell_of(from)):
		return false
	if _cell_blocked(cell_of(to)) or tile_at(cell_of(to)) == "B":
		return false
	for cell in _line_tiles(from, to):
		if _cell_blocked(cell) or tile_at(cell) == "B":
			return false
	return true


# ---------- 敌人看人：锁定、瞄准、开火、丢目标 ----------

func _move_enemy_senses(index: int) -> bool:
	# 这一步先看人：锁定没换过的目标，或者从眼前的人里挑一个。
	# 返回这一步是不是刚丢掉了最后一个目标。
	var enemy: Dictionary = _state.enemies[index]
	var previous: Variant = enemy.target
	var seen := _visible_targets(enemy)
	var locked: Variant = null
	if previous != null and seen.has(previous):
		locked = previous
	elif not seen.is_empty():
		locked = _pick_enemy_target(enemy, seen)
	if locked == null:
		_enemy_loses_target(enemy)
		return previous != null and enemy.target == null
	_enemy_keeps_target(enemy, str(locked), previous)
	return false


func _visible_targets(enemy: Dictionary) -> Array:
	# 按队长、医护、工兵、被困者的次序列出眼前看得见的人：
	# 目标得站着、落在朝向左右各 45 度以内、不算远，中间还不能被挡住。
	var out: Array = []
	var dir: Array = Constants.DIRECTIONS[enemy.facing]
	var ex: float = float(enemy.pos[0])
	var ey: float = float(enemy.pos[1])
	var half_scale: float = tan(deg_to_rad(Constants.ENEMY_VISION_HALF_ANGLE))
	for id in Constants.FRIENDLY_ORDER:
		var record: Dictionary = _state.trapped if id == "trapped" else _state.squad[id]
		if bool(record.down):
			continue
		var point: Array = record.pos
		var dx: float = float(point[0]) - ex
		var dy: float = float(point[1]) - ey
		var limit: float = _enemy_vision_range(id) + EPS
		if dx * dx + dy * dy > limit * limit:
			continue
		if dx * dx + dy * dy > EPS:
			var ahead: float = float(dir[0]) * dx + float(dir[1]) * dy
			if ahead < -EPS:
				continue
			var cross: float = absf(float(dir[0]) * dy - float(dir[1]) * dx)
			if cross > ahead * half_scale + EPS:
				continue
		if not line_blocked(enemy.pos, point):
			out.append(id)
	return out


func _enemy_vision_range(id: String) -> float:
	# 拉闸后只有开着手电的队长还按原距离看，别人只剩一半。
	if not bool(_state.breaker_pulled):
		return Constants.ENEMY_VISION_RANGE
	if id == "lead" and bool(_state.squad["lead"].flashlight):
		return Constants.ENEMY_VISION_RANGE
	return Constants.ENEMY_VISION_RANGE_BLACKOUT


func _target_pos(id: String) -> Array:
	if id == "trapped":
		return _state.trapped.pos
	return _state.squad[id].pos


func _chase_goal(enemy: Dictionary) -> Variant:
	# 追击朝上一步看见的位置走；构局直接摆的追击没有记录，就朝目标此刻的位置。
	if enemy.seen_pos != null:
		return enemy.seen_pos
	if enemy.target != null:
		return _target_pos(str(enemy.target))
	return null


func _sync_enemy_internal(enemy: Dictionary) -> void:
	# 三个功能文件只碰快照列出的字段，这些内部记账在状态变化后由这里收拾。
	enemy.lost_return = enemy.state == "返回" and enemy.last_seen != null
	if enemy.state != "返回":
		enemy.search_arrived = false
	if enemy.state != "追击" and enemy.state != "开火":
		enemy.seen_pos = null


func _pick_enemy_target(enemy: Dictionary, seen: Array) -> Variant:
	# 先挑直线距离最近的；一样近就按 seen 里的先后，也就是队长到头。
	var best: Variant = null
	var best_gap := INF
	for id in seen:
		var gap: float = distance(enemy.pos, _target_pos(id))
		if gap < best_gap - EPS:
			best_gap = gap
			best = id
	return best


func _enemy_keeps_target(enemy: Dictionary, id: String, previous: Variant) -> void:
	# 追击更新阶段：目标还在眼前，数瞄准、到 48 步切开火，开火以后按 30 步的间隔再打。
	# 判断阶段不改朝向，到了这里才按朝向规则朝目标转（平手优先水平）。
	var switched: bool = previous != id
	var aim_before: int = int(enemy.aim_ticks)
	var point: Array = _target_pos(id)
	enemy.target = id
	enemy.seen_pos = _point_copy(point)
	if switched:
		enemy.aim_ticks = 1
	else:
		enemy.aim_ticks = mini(Constants.AIM_TO_FIRE, maxi(1, aim_before + 1))
	var aim_after: int = int(enemy.aim_ticks)
	if enemy.state != "开火":
		enemy.fire_cooldown = 0
		if enemy.state != "追击":
			_enemy_watch_target(enemy)
		if aim_after >= Constants.AIM_TO_FIRE:
			enemy.state = "开火"
			enemy.facing = _facing_toward(enemy, point)
			_enemy_fire(enemy)
		elif enemy.state == "追击":
			enemy.facing = _facing_toward(enemy, point)
		return
	if switched or aim_after < Constants.AIM_TO_FIRE:
		enemy.fire_cooldown = Constants.AIM_TO_FIRE - aim_after
	elif aim_before < Constants.AIM_TO_FIRE:
		enemy.facing = _facing_toward(enemy, point)
		_enemy_fire(enemy)
	else:
		enemy.fire_cooldown = int(enemy.fire_cooldown) - 1
		if int(enemy.fire_cooldown) <= 0:
			enemy.facing = _facing_toward(enemy, point)
			_enemy_fire(enemy)
	enemy.facing = _facing_toward(enemy, point)


func _enemy_watch_target(enemy: Dictionary) -> void:
	# 判断阶段的结尾：看见人就转“追击”，回岗和查看留下的一堆计时一并清掉。
	# 这里还不转身，朝向留到下面的追击更新阶段再朝目标取。
	InspectChase.enter_chase(enemy)


func _enemy_fire(enemy: Dictionary) -> void:
	# 开火只往目标此刻的中心送出一颗子弹，枪声不传给别的敌人听。
	var point: Array = _target_pos(str(enemy.target))
	var gap: float = distance(enemy.pos, point)
	enemy.fire_cooldown = Constants.FIRE_INTERVAL
	enemy.shots_fired = int(enemy.shots_fired) + 1
	_state.shots_fired = int(_state.shots_fired) + 1
	if gap <= EPS:
		return
	var vel: Array = [(float(point[0]) - float(enemy.pos[0])) / gap * Constants.BULLET_SPEED,
		(float(point[1]) - float(enemy.pos[1])) / gap * Constants.BULLET_SPEED]
	_state.bullets.append({"pos": _point_copy(enemy.pos), "vel": vel})


func _facing_toward(enemy: Dictionary, point: Array) -> String:
	# 朝目标转向：和按位移取四向用同一套，平手先取水平，原地不动保持原朝向。
	return _facing_for([float(point[0]) - float(enemy.pos[0]),
		float(point[1]) - float(enemy.pos[1])], enemy.facing)


func _enemy_loses_target(enemy: Dictionary) -> void:
	# 眼前一个都没有：原来在开火或追击就算丢了目标，转回岗位并从头计时。
	if enemy.target == null:
		enemy.aim_ticks = 0
		if enemy.state != "开火":
			enemy.fire_cooldown = 0
		enemy.seen_pos = null
		return
	var last_point: Variant = enemy.seen_pos
	if last_point == null:
		last_point = _point_copy(_target_pos(str(enemy.target)))
	enemy.target = null
	enemy.aim_ticks = 0
	enemy.fire_cooldown = 0
	enemy.seen_pos = null
	if enemy.state != "开火" and enemy.state != "追击":
		return
	enemy.state = "返回"
	enemy.lost_elapsed = 0
	enemy.search_ticks = 0
	enemy.last_seen = _point_copy(last_point)
	enemy.lost_pos = _point_copy(enemy.pos)
	enemy.lost_return = true
	enemy.search_arrived = false
	enemy.sound_point = null
	enemy.inspect_ticks = 0


func _phase_bullets() -> void:
	var kept: Array = []
	var someone_down := false
	for bullet in _state.bullets:
		var from: Array = bullet.pos
		var vel: Array = bullet.vel
		var to: Array = [float(from[0]) + float(vel[0]), float(from[1]) + float(vel[1])]
		# 一步线段按先后和格子相交：谁先碰上算谁；撞墙和打到人赶在同一点时算撞墙。
		var terrain_time := _bullet_terrain_time(from, to)
		var hit := _first_bullet_hit(from, to)
		if float(hit[0]) < terrain_time - EPS:
			var hit_id: String = str(hit[1])
			var victim: Dictionary = _state.trapped if hit_id == "trapped" else _state.squad[hit_id]
			victim.hp = maxi(0, int(victim.hp) - Constants.BULLET_DAMAGE)
			if victim.hp <= 0:
				victim.down = true
				if hit_id != "trapped":
					if victim.order != null:
						_log(hit_id, victim.order, "cancelled", "unit_down")
					victim.order = null
					victim.order_progress = 0
					victim.order_started = false
					victim.move_target = null
					OrderQueue.clear(victim)
					_on_squad_down(hit_id)
					someone_down = true
			_state.shots_hit += 1
			continue
		if terrain_time < INF:
			continue
		bullet.pos = to
		kept.append(bullet)
	_state.bullets = kept
	# 中弹倒地发生在停格之后，新倒下的人立刻按停格规矩让开别人已占的格。
	if someone_down:
		_resolve_friendly_stops()


func _on_squad_down(id: String) -> void:
	# 带路的人当步倒下，被困者当步就停下、清跟点与折线，下一步才改跟。
	var item: Dictionary = _state.trapped
	if item.freed and item.state == "following" and item.rescuer == id:
		_stop_trapped()


func _bullet_terrain_time(from: Array, to: Array) -> float:
	# 这一步最先撞上的墙或没开的门，给的是进入格子的时刻；没撞上返回无穷大。
	_ensure_grid()
	var best := INF
	for cell in _line_tiles(from, to):
		if not _cell_blocked(cell):
			continue
		var when := _segment_entry_time(from, to, cell)
		if when < best:
			best = when
	return best


func _first_bullet_hit(from: Array, to: Array) -> Array:
	# 按进入顺序处理格内单位；同一时刻进入同一格时按队长、医护、工兵、被困者挑。
	var order: Array = Constants.FRIENDLY_ORDER
	var hits: Array = []
	for id in order:
		var unit: Dictionary = _state.trapped if id == "trapped" else _state.squad[id]
		if unit.down:
			continue
		if _segment_hits_unit_cell(from, to, cell_of(unit.pos), 0.0):
			hits.append([_segment_entry_time(from, to, cell_of(unit.pos)), order.find(id), id])
	if hits.is_empty():
		return [INF, ""]
	hits.sort_custom(func(a, b): return a[0] < b[0] if absf(a[0] - b[0]) > EPS else a[1] < b[1])
	return [float(hits[0][0]), str(hits[0][2])]


func _segment_entry_time(from: Array, to: Array, cell: Array) -> float:
	# 进入格子内部的时刻，全程用 64 位浮点，免得把刚进格算成擦边。
	var lo_x: float = float(cell[0]) - Constants.CELL_HALF
	var hi_x: float = float(cell[0]) + Constants.CELL_HALF
	var lo_y: float = float(cell[1]) - Constants.CELL_HALF
	var hi_y: float = float(cell[1]) + Constants.CELL_HALF
	var ax: float = float(from[0])
	var ay: float = float(from[1])
	var bx: float = float(to[0])
	var by: float = float(to[1])
	var t0 := 0.0
	var t1 := 1.0
	if absf(bx - ax) <= EPS:
		if ax <= lo_x + EPS or ax >= hi_x - EPS:
			return INF
	else:
		var q0 := (lo_x - ax) / (bx - ax)
		var q1 := (hi_x - ax) / (bx - ax)
		t0 = maxf(t0, minf(q0, q1))
		t1 = minf(t1, maxf(q0, q1))
	if absf(by - ay) <= EPS:
		if ay <= lo_y + EPS or ay >= hi_y - EPS:
			return INF
	else:
		var r0 := (lo_y - ay) / (by - ay)
		var r1 := (hi_y - ay) / (by - ay)
		t0 = maxf(t0, minf(r0, r1))
		t1 = minf(t1, maxf(r0, r1))
	if t1 - t0 <= EPS:
		return INF
	return t0


func _phase_finish() -> void:
	# 步数加一，先判三条输再判赢，同一步同时满足算输。
	_state.tick = int(_state.tick) + 1
	if _state.trapped.down:
		_state.result = "lose"
		_state.reason = "trapped_down"
	elif _all_squad_down():
		_state.result = "lose"
		_state.reason = "squad_down"
	elif int(_state.tick) > Constants.TICK_LIMIT:
		_state.result = "lose"
		_state.reason = "timeout"
	elif _trapped_at_extract():
		_state.result = "win"
		_state.reason = ""
	_refresh_derived()


func _all_squad_down() -> bool:
	for id in Constants.SQUAD_IDS:
		if not _state.squad[id].down:
			return false
	return true


func _extract_cell() -> Array:
	_ensure_grid()
	return _extract_cell_cache


func _trapped_at_extract() -> bool:
	if _state.trapped.down or _state.trapped.hp <= 0:
		return false
	if cell_of(_state.trapped.pos) != _extract_cell():
		return false
	for id in Constants.SQUAD_IDS:
		if not _state.squad[id].down:
			return true
	return false


func _resolve_friendly_stops() -> void:
	# 已经停稳的人先占住原格，新停下的人再按队长、医护、工兵、被困者依次让位。
	var order: Array = Constants.FRIENDLY_ORDER
	var assigned: Array = []
	for id in order:
		var unit: Dictionary = _friendly_unit(id)
		if _steady(id):
			assigned.append(cell_of(unit.pos))
	for id in order:
		var unit: Dictionary = _friendly_unit(id)
		if _steady(id) or not _stopped_now(id, unit):
			continue
		var want: Array = cell_of(unit.pos)
		if not assigned.has(want):
			assigned.append(want)
			continue
		var alt: Variant = _nearest_free_cell(want, assigned)
		if alt == null:
			continue
		unit.pos = [float(alt[0]), float(alt[1])]
		unit.cell = alt
		assigned.append(alt)
		_trail_on_displace(id, alt)


func _friendly_unit(id: String) -> Dictionary:
	return _state.trapped if id == "trapped" else _state.squad[id]


func _steady(id: String) -> bool:
	# 步前就已经停下、这一步也没挪窝的人算已停稳者，优先保留原格。
	if not bool(_step_flags.get("stopped_before", {}).get(id, true)):
		return false
	return not bool(_step_flags.moved.get(id, false))


func _stopped_now(id: String, unit: Dictionary) -> bool:
	if id == "trapped":
		if unit.down or unit.state != "following":
			return true
		return not bool(_step_flags.moved.get("trapped", false))
	if unit.down or unit.order == null:
		return true
	if not _is_movement_key(_order_key(unit.order)):
		return true
	return not bool(_step_flags.moved.get(id, false))


func _nearest_free_cell(origin: Array, taken: Array) -> Variant:
	# 从原目标格出发，经眼下能走的地形做四邻搜索：自己人占着的格能穿过去，但不能落。
	# 挑格次序是四邻最短路步数、到原目标格中心的直线距离、从正北顺时针的角度。
	var cells: Array = [[int(origin[0]), int(origin[1]), 0]]
	var seen := {str(origin): true}
	var directions := [[0, -1], [1, 0], [0, 1], [-1, 0]]
	var head := 0
	while head < cells.size():
		var item: Array = cells[head]
		head += 1
		for d in directions:
			var nxt: Array = [int(item[0]) + int(d[0]), int(item[1]) + int(d[1])]
			if seen.has(str(nxt)) or not _friendly_cell_open(nxt):
				continue
			seen[str(nxt)] = true
			cells.append([nxt[0], nxt[1], int(item[2]) + 1])
	var best: Variant = null
	var best_key: Array = []
	for i in range(1, cells.size()):
		var cell: Array = [cells[i][0], cells[i][1]]
		if taken.has(cell):
			continue
		var here: Array = _cell_order_key(cell, origin, int(cells[i][2]))
		if best == null or _key_before(here, best_key):
			best = cell
			best_key = here
	return best


func _cell_order_key(cell: Array, origin: Array, steps: int) -> Array:
	var dx: float = float(cell[0]) - float(origin[0])
	var dy: float = float(cell[1]) - float(origin[1])
	var angle: float = fposmod(atan2(dx, -dy), TAU)
	return [steps, dx * dx + dy * dy, angle]


func _key_before(a: Array, b: Array) -> bool:
	# 先比步数，再比直线距离，最后比角度；浮点只留一点容差。
	if int(a[0]) != int(b[0]):
		return int(a[0]) < int(b[0])
	for i in [1, 2]:
		if absf(float(a[i]) - float(b[i])) > EPS:
			return float(a[i]) < float(b[i])
	return false


func _friendly_cell_open(cell: Array) -> bool:
	if not in_bounds(cell):
		return false
	var t := tile_at(cell)
	if t == "#" or t == "B":
		return false
	for door in _state.doors:
		if door.cell == cell and door.state != "open":
			return false
	for enemy in _state.enemies:
		if enemy.cell == cell:
			return false
	return true


func _validate_layout() -> Array[String]:
	# 检查默认值和覆盖后的完整状态，不把错误写回原局。
	var errors: Array[String] = []
	if _state.map.size() != Constants.MAP_HEIGHT:
		errors.append("map 行数不对")
	else:
		for row in _state.map:
			if String(row).length() != Constants.MAP_WIDTH:
				errors.append("map 列数不对")
			elif not _row_characters_ok(String(row)):
				errors.append("map 有未知字符")
	for symbol in ["D", "L", "B", "P", "X"]:
		if _count_map_symbol(symbol) != 1:
			errors.append("地图缺少或重复字符 %s" % symbol)
	if not _check_doors():
		errors.append("门的坐标和状态不对")
	if not _check_squad():
		errors.append("队员位置或数值不对")
	if not _check_trapped():
		errors.append("被困者状态不对")
	if not _check_enemies():
		errors.append("敌人状态不对")
	for bullet in _state.bullets:
		if not _bullet_valid(bullet):
			errors.append("子弹不对")
	return errors


func _count_map_symbol(symbol: String) -> int:
	var count := 0
	for row in _state.map:
		for ch in String(row):
			if ch == symbol:
				count += 1
	return count


func _walkable_tile(cell: Array, allow_breaker := false) -> bool:
	if not in_bounds(cell):
		return false
	var t := tile_at(cell)
	if t == "#":
		return false
	if t == "B" and not allow_breaker:
		return false
	return true


func _standable_tile(cell: Array) -> bool:
	# 眼下能站人的格：地板和开着的门；总闸、墙、关着或锁着的门都不行。
	if not _walkable_tile(cell, false):
		return false
	for door in _state.doors:
		if door.cell == cell and door.state != "open":
			return false
	return true


func _check_doors() -> bool:
	for door in _state.doors:
		var cell: Array = door.cell
		if not in_bounds(cell):
			return false
		if door.kind == "normal":
			if tile_at(cell) != "D" or not ["closed", "open"].has(door.state):
				return false
		elif door.kind == "locked":
			if tile_at(cell) != "L" or not ["locked", "open"].has(door.state):
				return false
		else:
			return false
	return true


func _check_squad() -> bool:
	for id in Constants.SQUAD_IDS:
		var unit: Dictionary = _state.squad[id]
		if not _is_int(unit.hp) or unit.hp < 0 or unit.hp > Constants.SQUAD_MAX_HP:
			return false
		if unit.down and unit.hp != 0:
			return false
		if unit.hp <= 0 and not unit.down:
			return false
		if not _is_point(unit.pos):
			return false
		var cell: Array = cell_of(unit.pos)
		if not _standable_tile(cell):
			return false
		for enemy in _state.enemies:
			if str(cell) == str(cell_of(enemy.pos)):
				return false
		if id == "lead" and unit.flashlight == null:
			return false
		if id == "lead" and unit.flashlight != true and unit.flashlight != false:
			return false
		if id != "lead" and unit.flashlight != null:
			return false
		if id == "medic" and not _is_int(unit.revive_left):
			return false
		if id != "medic" and unit.revive_left != null:
			return false
		if unit.queue_length > Constants.MAX_QUEUE or unit.queue.size() > Constants.MAX_QUEUE:
			return false
		if unit.queue_length != unit.queue.size():
			return false
	return true


func legal_stop_cell(cell: Array) -> bool:
	return _standable_tile(cell)


func _check_trapped() -> bool:
	var item: Dictionary = _state.trapped
	if not _is_int(item.hp) or item.hp < 0 or item.hp > Constants.TRAPPED_MAX_HP:
		return false
	if item.down and item.hp != 0:
		return false
	if item.hp <= 0 and not item.down:
		return false
	var cell: Array = cell_of(item.pos)
	if not _standable_tile(cell):
		return false
	if not item.freed and (item.state != "locked" or item.rescuer != null):
		return false
	if item.state == "following" and not Constants.SQUAD_IDS.has(item.rescuer):
		return false
	if item.state == "stopped" and item.rescuer != null:
		return false
	if item.trail is not Array:
		return false
	for point in item.trail:
		if not _is_point(point):
			return false
	# 跟随时折线两端要贴着被困者和带路者的位置；只有整条省略时才按连线补。
	if item.state == "following":
		if item.trail.is_empty():
			if _connect_points(item.pos, _state.squad[item.rescuer].pos).is_empty():
				return false
		else:
			if item.trail.size() < 2:
				return false
			var leader: Dictionary = _state.squad[item.rescuer]
			if distance(item.trail[0], item.pos) > POINT_EPS \
					or distance(item.trail[-1], leader.pos) > POINT_EPS:
				return false
	if not ["floor", "trap_room", "extract"].has(item.location):
		return false
	if item.state == "locked" and item.freed:
		return false
	return true


func _check_enemies() -> bool:
	for enemy in _state.enemies:
		if not _is_point(enemy.pos) or not Constants.FACINGS.has(enemy.facing):
			return false
		if not Constants.ENEMY_STATES.has(enemy.state):
			return false
		var cell: Array = cell_of(enemy.pos)
		if not in_bounds(cell) or not _standable_tile(cell):
			return false
		if enemy.route is not Array or not [1, 2].has(enemy.route.size()):
			return false
		for point in enemy.route:
			if not _is_cell(point) or not in_bounds(point):
				return false
			if not _walkable_tile(point, false):
				return false
		if not _is_int(enemy.route_index) or enemy.route_index < 0 \
				or enemy.route_index >= enemy.route.size():
			return false
		if enemy.anchor != enemy.route[enemy.route_index]:
			return false
		if enemy.aim_ticks < 0 or enemy.aim_ticks > Constants.AIM_TO_FIRE:
			return false
		if enemy.fire_cooldown < 0 or enemy.fire_cooldown > Constants.AIM_TO_FIRE - 1:
			return false
		# 冷却是开火状态的东西，别的时候一律是零。
		if enemy.state != "开火" and enemy.fire_cooldown != 0:
			return false
		if enemy.inspect_ticks < 0 or enemy.inspect_ticks > Constants.INSPECT_DURATION - 1:
			return false
		if enemy.lost_elapsed < 0 or enemy.lost_elapsed > Constants.LOST_TOTAL - 1:
			return false
		if enemy.search_ticks < 0 or enemy.search_ticks > Constants.SEARCH_WINDOW:
			return false
		if enemy.target != null and not Constants.FRIENDLY_ORDER.has(enemy.target):
			return false
		if enemy.target == null and enemy.aim_ticks != 0:
			return false
		if enemy.state == "追击" or enemy.state == "开火":
			if enemy.target == null:
				return false
		elif enemy.target != null:
			return false
		if enemy.state != "返回" and (enemy.last_seen != null or enemy.lost_pos != null):
			return false
		if enemy.state != "返回" and enemy.lost_elapsed != 0:
			return false
		if enemy.state != "返回" and enemy.search_ticks != 0:
			return false
		if enemy.state == "返回":
			if enemy.last_seen == null and enemy.lost_pos == null:
				# 查看满 360 步转来的返回不带丢失计时。
				if enemy.lost_elapsed != 0 or enemy.search_ticks != 0:
					return false
			else:
				if enemy.last_seen == null or not _is_point(enemy.last_seen) \
						or not in_bounds(cell_of(enemy.last_seen)) \
						or enemy.lost_pos == null or not _is_point(enemy.lost_pos) \
						or not in_bounds(cell_of(enemy.lost_pos)):
					return false
				if enemy.search_ticks != mini(Constants.SEARCH_WINDOW, enemy.lost_elapsed):
					return false
				# 剩下的时间够不够先搜完再走回锚点。
				var back_steps := int(ceil((_static_return_length(enemy.pos, enemy.anchor) - EPS)
					/ Constants.RETURN_SPEED))
				var search_left := Constants.SEARCH_WINDOW - int(enemy.search_ticks)
				if back_steps + search_left > Constants.LOST_TOTAL - int(enemy.lost_elapsed):
					return false
		if enemy.state == "查看" and enemy.sound_point == null:
			return false
		if enemy.state == "查看" and (not _is_point(enemy.sound_point) \
				or not in_bounds(cell_of(enemy.sound_point))):
			return false
		if enemy.state != "查看" and enemy.sound_point != null:
			return false
		if enemy.state != "查看" and enemy.inspect_ticks != 0:
			return false
	return true


func _bullet_valid(bullet: Variant) -> bool:
	if bullet is not Dictionary or not bullet.has("pos") or not bullet.has("vel"):
		return false
	if not _is_point(bullet["pos"]) or not _is_point(bullet["vel"]):
		return false
	if not in_bounds(cell_of(bullet["pos"])):
		return false
	return absf(distance([0.0, 0.0], bullet["vel"]) - Constants.BULLET_SPEED) <= EPS


func _static_return_length(from: Array, to: Array) -> float:
	# 静态地形下的最短回程：能直走就按直线算，挡路才经可走格中心绕。
	var path: Array = _connect_points(from, to)
	if path.size() < 2:
		if path.size() == 1:
			return 0.0
		return Constants.NO_PATH_LENGTH
	return _trail_length(path)


func _walk_steps(goal: Array) -> Dictionary:
	# 从 goal 那一格出发的四邻步数表，只走眼下能走的地板格和开着的门。
	var open := {}
	for x in Constants.MAP_WIDTH:
		for y in Constants.MAP_HEIGHT:
			var c: Array = [x, y]
			if _enemy_cell_open(c):
				open[str(c)] = true
	var dists := {}
	if not open.has(str(goal)):
		return dists
	dists[str(goal)] = 0
	var queue: Array = [goal]
	var head := 0
	while head < queue.size():
		var c: Array = queue[head]
		head += 1
		for d in [[0, -1], [1, 0], [0, 1], [-1, 0]]:
			var n: Array = [int(c[0]) + int(d[0]), int(c[1]) + int(d[1])]
			if open.has(str(n)) and not dists.has(str(n)):
				dists[str(n)] = int(dists[str(c)]) + 1
				queue.append(n)
	return dists


func _stats_ok() -> bool:
	return _state.tick >= 0 and _state.tick_limit == Constants.TICK_LIMIT and \
		_state.game_index >= 1 and _state.shots_fired >= 0 and _state.shots_hit >= 0


func _row_characters_ok(row: String) -> bool:
	var valid := ".#DLBXP12345678abcdefgh"
	for ch in row:
		if not valid.contains(ch):
			return false
	return true


func _layout_stopped(id: String, unit: Dictionary) -> bool:
	# 构局核对用：带着移动指令的队员算在走，其余都算停着。
	if bool(unit.get("down", false)):
		return true
	if id == "trapped":
		return unit.state != "following"
	var order: Variant = unit.get("order", null)
	if order is Dictionary and order.size() == 1 and _is_movement_key(_order_key(order)):
		return false
	return true


func _check_units_and_layout() -> Array[String]:
	var out: Array[String] = []
	if not _stats_ok():
		out.append("统计数值不对")
	if _state.time_seconds != float(_state.tick) / Constants.TICKS_PER_SECOND:
		out.append("时间不对")
	if _state.remaining_ticks != maxi(0, Constants.TICK_LIMIT - int(_state.tick)):
		out.append("剩余时间不对")
	var friendly: Array = []
	for id in Constants.SQUAD_IDS:
		var unit: Dictionary = _state.squad[id]
		friendly.append({
			"id": id,
			"cell": cell_of(unit.pos),
			"stopped": _layout_stopped(id, unit),
		})
	friendly.append({
		"id": "trapped",
		"cell": cell_of(_state.trapped.pos),
		"stopped": _layout_stopped("trapped", _state.trapped),
	})
	for i in friendly.size():
		for j in range(i + 1, friendly.size()):
			if not _cell_equals(friendly[i]["cell"], friendly[j]["cell"]):
				continue
			if not (bool(friendly[i]["stopped"]) and bool(friendly[j]["stopped"])):
				continue
			if friendly[i]["id"] == "trapped" or friendly[j]["id"] == "trapped":
				out.append("被困者和其他人重格")
			else:
				out.append("队员之间重格")
	var enemy_cells: Array = []
	for enemy in _state.enemies:
		var ecell: Array = cell_of(enemy.pos)
		if _cell_in_list(ecell, enemy_cells):
			out.append("敌人之间重格")
		enemy_cells.append(ecell)
		if _cell_equals(ecell, cell_of(_state.trapped.pos)):
			out.append("被困者和敌人重格")
		for id in Constants.SQUAD_IDS:
			if _cell_equals(ecell, cell_of(_state.squad[id].pos)):
				out.append("队员和敌人重格")
	return out


func _after_layout_fixups() -> void:
	var item: Dictionary = _state.trapped
	item.location = _trapped_location_of(cell_of(item.pos))
	if not item.freed:
		item.state = "locked"
		item.rescuer = null
	if item.state == "following" and not Constants.SQUAD_IDS.has(item.rescuer):
		item.state = "stopped"
		item.rescuer = null
	if item.state == "stopped":
		item.rescuer = null
		item.wake_point = null
		item.trail = []
	if item.freed and item.state == "following":
		if item.trail.size() < 2:
			item.trail = _connect_points(item.pos, _state.squad[item.rescuer].pos)
		_update_wake_point()


func _trapped_location_of(cell: Array) -> String:
	# 撤离点那一格、锁门西侧的小房间，其余算地面。
	if cell == _extract_cell():
		return "extract"
	if int(cell[1]) >= Constants.TRAP_ROOM_MIN_Y and int(cell[1]) <= Constants.TRAP_ROOM_MAX_Y \
			and int(cell[0]) >= Constants.TRAP_ROOM_MIN_X \
			and int(cell[0]) <= Constants.TRAP_ROOM_MAX_X:
		return "trap_room"
	return "floor"


func _cell_equals(a: Array, b: Array) -> bool:
	return int(a[0]) == int(b[0]) and int(a[1]) == int(b[1])


func _cell_in_list(cell: Array, cells: Array) -> bool:
	for other in cells:
		if _cell_equals(cell, other):
			return true
	return false
