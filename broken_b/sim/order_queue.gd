class_name SimOrderQueue
extends RefCounted

# 暂停冻结、指令排队、撤回和按序取令。
# 这里只管队列本身和暂停开关；一条指令合不合法、能不能开始执行，
# 由规则层按当下局面核对。

const Constants = preload("res://sim/constants.gd")


static func frozen(state: Dictionary) -> bool:
	# 暂停时一步都不许走；分没分出胜负由规则层自己看。
	return bool(state.paused)


static func set_paused(state: Dictionary, flag: bool) -> Dictionary:
	# 已结算后只读，不再改暂停；重复设成同一个值不算错。
	if state.result != "playing":
		return {"ok": false, "reason": "ended", "paused": bool(state.paused)}
	state.paused = flag
	return {"ok": true, "paused": flag}


static func queued(unit: Dictionary) -> bool:
	return not unit.queue.is_empty()


static func enqueue(unit: Dictionary, order: Variant) -> Dictionary:
	# 暂停时下的指令只进队尾，最多五条，第六条拒掉。
	if unit.queue.size() >= Constants.MAX_QUEUE:
		return {"ok": false, "reason": "queue_full"}
	unit.queue.append(order.duplicate(true))
	unit.queue_length = unit.queue.size()
	return {"ok": true, "reason": ""}


static func withdraw_last(unit: Dictionary) -> Dictionary:
	# 只撤这个人队列里最后那一条，正在执行的不动。
	if unit.queue.is_empty():
		return {"ok": false, "reason": "queue_empty"}
	unit.queue.pop_back()
	unit.queue_length = unit.queue.size()
	return {"ok": true, "reason": ""}


static func clear(unit: Dictionary) -> void:
	unit.queue.clear()
	unit.queue_length = 0


static func take_next(unit: Dictionary) -> Variant:
	# 队首取一条轮到它执行。移动指令的首项是 null 时，
	# 到这里换成队员当下的位置，后面好照常核对起点。
	if unit.queue.is_empty():
		return null
	var next: Variant = unit.queue.pop_front()
	unit.queue_length = unit.queue.size()
	if next is Dictionary and _is_movement(next):
		var points: Array = next[_movement_key(next)]
		if points.size() > 0 and points[0] == null:
			points[0] = [float(unit.pos[0]), float(unit.pos[1])]
	return next


static func _is_movement(order: Dictionary) -> bool:
	if order.size() != 1:
		return false
	var key: String = str(order.keys()[0])
	return key == "run" or key == "walk" or key == "crouch"


static func _movement_key(order: Dictionary) -> String:
	return str(order.keys()[0])
