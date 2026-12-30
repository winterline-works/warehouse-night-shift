extends SceneTree

# 启动自检：headless 起一次引擎，把规则层载起来，报一下开局和一步之后的样子。
# 不判对错，只把看到的原样打出来，给后面的人对一眼。

func _init() -> void:
	print("引擎版本：%s" % Engine.get_version_info().string)
	var sim_script = load("res://sim/sim.gd")
	var constants = load("res://sim/constants.gd")
	if sim_script == null or constants == null:
		printerr("规则层没载起来")
		quit(2)
		return
	var sim = sim_script.new(20261229)
	var snap: Dictionary = sim.snapshot()
	print("地图：%d 行 × %d 列" % [sim.map_rows().size(), String(sim.map_rows()[0]).length()])
	print("开局：第 %d 局，第 %d 步，剩余 %d 步，结果 %s" % [
		int(snap.game_index), int(snap.tick), int(snap.remaining_ticks), snap.result])
	var spots: Array = []
	for id in constants.SQUAD_IDS:
		var unit: Dictionary = snap.squad[id]
		spots.append("%s%s" % [id, str(unit.pos)])
	print("队员：%s" % ", ".join(spots))
	print("被困者：%s，所在 %s，状态 %s" % [
		str(snap.trapped.pos), snap.trapped.location, snap.trapped.state])
	print("敌人：%d 名，状态 %s" % [snap.enemies.size(), snap.enemies[0].state])
	print("门：%s" % str(snap.doors))
	print("走一步：%s" % str(sim.step()))
	snap = sim.snapshot()
	print("第 %d 步后结果 %s，八名敌人 %d 名" % [
		int(snap.tick), snap.result, snap.enemies.size()])
	quit(0)
