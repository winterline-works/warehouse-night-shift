extends Node

# 声音这一层：把合成的短音放进一撮播放器里，照前后两张快照的变化按下去。
# 只读快照，不改局面；没有声卡时听不见，但不会报错。

const Synth = preload("res://ui/audio_synth.gd")

const SQUAD_IDS := ["lead", "medic", "engineer"]
# 脚步声的最小间隔（按步算）：跑得最密，蹲着最疏。
const STEP_GAP := {"run": 18, "walk": 24, "crouch": 34}
# 每种声音的音量（分贝）。
const VOLUMES := {
	"walk": -9.0, "run": -6.0, "crouch": -16.0,
	"door": -3.0, "unlock": -2.0, "thud": -1.0, "power_down": -4.0,
	"alert": -5.0, "gunshot": 0.0, "win": -3.0, "lose": -3.0,
}
# 同时能响几声；多了就顶着最早那个接着播。
const VOICES := 12

var muted: bool = false

var _streams: Dictionary = {}
var _voices: Array = []
var _next_voice: int = 0
var _prev: Dictionary = {}
var _prev_index: int = 0
var _have_prev: bool = false
var _last_gait: Dictionary = {"lead": "walk", "medic": "walk", "engineer": "walk"}
var _last_step: Dictionary = {"lead": -9999, "medic": -9999, "engineer": -9999}


func _ready() -> void:
	_streams = Synth.build_all()
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_voices.append(player)


func set_muted(flag: bool) -> void:
	muted = flag
	if muted:
		for player in _voices:
			player.stop()


func toggle_mute() -> void:
	set_muted(not muted)


func _play(key: String, volume_db: float = 0.0) -> void:
	if muted or not _streams.has(key):
		return
	var player: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	player.stream = _streams[key]
	player.volume_db = volume_db + float(VOLUMES.get(key, 0.0))
	player.play()


# ---------- 照快照的变化按声音 ----------

func note_snapshot(snap: Dictionary) -> void:
	var index: int = int(snap.get("game_index", 1))
	var tick: int = int(snap.get("tick", 0))
	if not _have_prev or index != _prev_index or tick < int(_prev.get("tick", 0)):
		# 新的一局、或者步数往回退了（外部摆了一局别的）：只记下基准，不播结算也不补脚步。
		_prev = snap
		_prev_index = index
		_have_prev = true
		for id in SQUAD_IDS:
			_last_step[id] = -9999
		return
	_walk_sounds(snap)
	_door_sounds(snap)
	_breaker_sounds(snap)
	_enemy_sounds(snap)
	_result_sounds(snap)
	_prev = snap


func _walk_sounds(snap: Dictionary) -> void:
	if bool(snap.get("paused", false)) or not snap.has("squad") or _prev.squad.is_empty():
		return
	var tick: int = int(snap.get("tick", 0))
	for id in SQUAD_IDS:
		var unit: Dictionary = snap.squad[id]
		var before: Dictionary = _prev.squad.get(id, {})
		if before.is_empty() or bool(unit.get("down", false)):
			continue
		if _gap(before.pos, unit.pos) <= 0.001:
			continue
		var gait: String = _gait_of(id, unit)
		if tick - int(_last_step[id]) < int(STEP_GAP.get(gait, 24)):
			continue
		_last_step[id] = tick
		_play(gait)


func _gait_of(id: String, unit: Dictionary) -> String:
	# 走法看当前指令；刚走完那一步指令已经空了，就沿用这个人上一次的走法。
	var order: Variant = unit.get("order", null)
	if order is Dictionary and order.size() > 0:
		var key: String = str(order.keys()[0])
		if STEP_GAP.has(key):
			_last_gait[id] = key
	return str(_last_gait.get(id, "walk"))


func _door_sounds(snap: Dictionary) -> void:
	if not snap.has("doors") or _prev.doors.is_empty():
		return
	for door in snap.doors:
		var old_state: String = _door_state(_prev.doors, door.cell)
		if old_state == str(door.state) or str(door.state) != "open":
			continue
		# 锁门开了是一声咔哒，普通门开了是木门那一声。
		_play("unlock" if str(door.kind) == "locked" else "door")


func _door_state(doors: Array, cell: Variant) -> String:
	for door in doors:
		if door.cell == cell:
			return str(door.state)
	return ""


func _breaker_sounds(snap: Dictionary) -> void:
	if bool(snap.get("breaker_pulled", false)) and not bool(_prev.get("breaker_pulled", false)):
		_play("thud")
		_play("power_down")


func _enemy_sounds(snap: Dictionary) -> void:
	if not snap.has("enemies") or _prev.enemies.is_empty():
		return
	var prev_enemies: Array = _prev.enemies
	for i in snap.enemies.size():
		if i >= prev_enemies.size():
			break
		var old_target: Variant = prev_enemies[i].target
		var new_target: Variant = snap.enemies[i].target
		if new_target != null and (old_target == null or str(old_target) != str(new_target)):
			_play("alert")
			break
	if int(snap.get("shots_fired", 0)) > int(_prev.get("shots_fired", 0)):
		_play("gunshot")


func _result_sounds(snap: Dictionary) -> void:
	var before: String = str(_prev.get("result", "playing"))
	var now: String = str(snap.get("result", "playing"))
	if before != "playing" or now == "playing" or now == before:
		return
	_play("win" if now == "win" else "lose")


func _gap(a: Variant, b: Variant) -> float:
	if not (a is Array) or not (b is Array) or a.size() < 2 or b.size() < 2:
		return 999.0
	var dx: float = float(a[0]) - float(b[0])
	var dy: float = float(a[1]) - float(b[1])
	return sqrt(dx * dx + dy * dy)
