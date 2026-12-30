extends SceneTree

# 判十二个试玩问题：记录里只信封里的原始请求，经 env/play.sh 重放一遍，
# 十二条全按重放出来的回话和重放截的图判。收上来的目录只拿来核对：
# 回话跟重放对不上、缺字段、不是 JSON，或者图跟重放的截屏不是同一画面，
# 就把哪一行怎么回事打出来，十二条全判“否”。
# 用法：
#   godot --headless --script env/playtest_judge.gd -- --extract <目录> <输入文件>
#   godot --headless --script env/playtest_judge.gd -- --inputs <输入文件> --replies <回话文件> --shots <重放图目录> --check <待核目录>
# 打印十二行，每行开头是编号，最后一个字是“是”或“否”；全“是”退出 0，否则退出 1。

const UNITS := ["lead", "medic", "engineer"]
const ENEMY_IDS := ["a", "b", "c", "d", "e", "f", "g", "h"]
const GATE_IDS := ["e", "f", "g"]
const EXTRACT_CELL := [11, 14]
const CODES := ["C01", "C02", "C03", "C04", "C05", "C06", "C07", "C08", "C09", "C10", "C11", "C12"]
const ROUTE_COLORS := {
	"lead": [136, 230, 255],
	"medic": [130, 245, 191],
	"engineer": [254, 213, 114],
}

var Pixels = null
var records: Array = []
var shots_dir: String = ""
var check_dir: String = ""
var _img_cache: Dictionary = {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1 and str(args[0]) == "--extract":
		_run_extract(args)
		return
	var inputs_path: String = ""
	var replies_path: String = ""
	for i in args.size():
		var key: String = str(args[i])
		if key == "--inputs" and i + 1 < args.size():
			inputs_path = str(args[i + 1])
		elif key == "--replies" and i + 1 < args.size():
			replies_path = str(args[i + 1])
		elif key == "--shots" and i + 1 < args.size():
			shots_dir = str(args[i + 1])
		elif key == "--check" and i + 1 < args.size():
			check_dir = str(args[i + 1])
	if inputs_path == "" or replies_path == "" or shots_dir == "" or check_dir == "":
		printerr("用法见 env/playtest_judge.gd 开头")
		quit(2)
		return
	Pixels = load(str(get_script().resource_path).get_base_dir().path_join("playtest_pixels.gd"))
	if Pixels == null:
		printerr("载不到看图的工具")
		quit(2)
		return
	_load_records(inputs_path, replies_path)
	var problems: Array = _check_outputs()
	if not problems.is_empty():
		for p in problems:
			print("核对：" + str(p))
		_print_all_no()
		quit(1)
		return
	var results: Array = [
		_c01(), _c02(), _c03(), _c04(), _c05(), _c06(),
		_c07(), _c08(), _c09(), _c10(), _c11(), _c12(),
	]
	var all_yes: bool = true
	for item in results:
		print(str(item["line"]))
		if not bool(item["yes"]):
			all_yes = false
	quit(0 if all_yes else 1)


func _line(code: String, yes: bool, detail: String) -> Dictionary:
	return {"yes": yes, "line": "%s %s %s" % [code, detail, "是" if yes else "否"]}


func _print_all_no() -> void:
	for code in CODES:
		print("%s 记录核对没过 否" % code)


# ---------- 取输入、读记录、核对收上来的目录 ----------

func _run_extract(args: Array) -> void:
	if args.size() < 3:
		printerr("用法：--extract <目录> <输入文件>")
		quit(2)
		return
	var target: String = str(args[1]).rstrip("/")
	var out_path: String = str(args[2])
	var problems: Array = []
	var inputs: Array = []
	var path: String = target.path_join("run.jsonl")
	if not FileAccess.file_exists(path):
		problems.append("缺少 run.jsonl")
	else:
		var lines: Array = _file_lines(path)
		for i in lines.size():
			var raw: String = str(lines[i])
			if raw.strip_edges() == "":
				continue
			var n: int = i + 1
			var data = JSON.parse_string(raw)
			if typeof(data) != TYPE_DICTIONARY:
				problems.append("第%d行不是 JSON 对象" % n)
				continue
			var rec: Dictionary = data
			var inp_ok: bool = rec.has("input") and typeof(rec["input"]) == TYPE_DICTIONARY
			if not inp_ok:
				problems.append("第%d行缺 input" % n)
			if not rec.has("output") or typeof(rec["output"]) != TYPE_DICTIONARY:
				problems.append("第%d行缺 output" % n)
			else:
				var miss: String = _shape_problem(rec["output"])
				if miss != "":
					problems.append("第%d行 %s" % [n, miss])
			if inp_ok:
				inputs.append(rec["input"])
	if not problems.is_empty():
		for p in problems:
			print("核对：" + str(p))
		_print_all_no()
		quit(1)
		return
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		printerr("写不了输入文件")
		quit(2)
		return
	for inp in inputs:
		f.store_line(JSON.stringify(inp))
	f.close()
	quit(0)


func _shape_problem(out: Dictionary) -> String:
	for key in ["ok", "reason", "snapshot"]:
		if not out.has(key):
			return "output 缺字段 " + key
	if typeof(out["snapshot"]) != TYPE_DICTIONARY:
		return "output 缺字段 snapshot"
	if typeof(out["ok"]) != TYPE_BOOL:
		return "output.ok 不是真假值"
	if typeof(out["reason"]) != TYPE_STRING:
		return "output.reason 不是一句话"
	return ""


func _file_lines(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var text: String = f.get_as_text()
	if text == "":
		return []
	var lines: Array = text.split("\n")
	if lines.size() > 0 and str(lines[lines.size() - 1]) == "":
		lines.remove_at(lines.size() - 1)
	for i in lines.size():
		var s: String = str(lines[i])
		if s.ends_with("\r"):
			lines[i] = s.substr(0, s.length() - 1)
	return lines


func _load_records(inputs_path: String, replies_path: String) -> void:
	var in_lines: Array = _file_lines(inputs_path)
	var out_lines: Array = _file_lines(replies_path)
	var oi: int = 0
	records = []
	for i in in_lines.size():
		var raw: String = str(in_lines[i])
		if raw.strip_edges() == "":
			continue
		var inp = JSON.parse_string(raw)
		if typeof(inp) != TYPE_DICTIONARY:
			inp = {}
		var out: Dictionary = {}
		while oi < out_lines.size() and str(out_lines[oi]).strip_edges() == "":
			oi += 1
		if oi < out_lines.size():
			var parsed = JSON.parse_string(str(out_lines[oi]))
			if typeof(parsed) == TYPE_DICTIONARY:
				out = parsed
			oi += 1
		records.append({"input": inp, "output": out, "line": records.size() + 1})


func _check_outputs() -> Array:
	var problems: Array = []
	var path: String = check_dir.path_join("run.jsonl")
	if not FileAccess.file_exists(path):
		return ["缺少 run.jsonl"]
	var lines: Array = _file_lines(path)
	var idx: int = 0
	for i in lines.size():
		var raw: String = str(lines[i])
		if raw.strip_edges() == "":
			continue
		var n: int = i + 1
		var data = JSON.parse_string(raw)
		if typeof(data) != TYPE_DICTIONARY:
			problems.append("第%d行不是 JSON 对象" % n)
			continue
		var rec: Dictionary = data
		if not rec.has("input") or typeof(rec["input"]) != TYPE_DICTIONARY:
			problems.append("第%d行缺 input" % n)
			continue
		if not rec.has("output") or typeof(rec["output"]) != TYPE_DICTIONARY:
			problems.append("第%d行缺 output" % n)
			continue
		var out: Dictionary = rec["output"]
		var miss: String = _shape_problem(out)
		if miss != "":
			problems.append("第%d行 %s" % [n, miss])
			continue
		if idx >= records.size():
			problems.append("第%d行多出来了，重放只有 %d 行" % [n, records.size()])
			continue
		var replay: Dictionary = records[idx]["output"]
		if not _same(out, replay):
			var diff = _first_diff(out, replay, "")
			var detail: String = ""
			if typeof(diff) == TYPE_ARRAY:
				detail = "%s 记录 %s 重放 %s" % [str(diff[0]), _short(diff[1]), _short(diff[2])]
			problems.append("第%d行 output 跟重放对不上：%s" % [n, detail])
		idx += 1
	if idx < records.size():
		problems.append("缺行：记录只有 %d 行，重放有 %d 行" % [idx, records.size()])
	return problems


func _short(v: Variant) -> String:
	if typeof(v) == TYPE_NIL:
		return "空"
	if typeof(v) == TYPE_BOOL:
		return "真" if bool(v) else "假"
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		var f: float = float(v)
		if f == floor(f) and absf(f) < 1.0e12:
			return str(int(f))
		return str(f)
	if typeof(v) == TYPE_STRING:
		return "「" + str(v) + "」"
	var s: String = JSON.stringify(v)
	if s.length() > 48:
		s = s.substr(0, 45) + "..."
	return s


func _first_diff(a: Variant, b: Variant, prefix: String) -> Variant:
	if _same(a, b):
		return null
	if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
		var keys: Array = []
		for k in a.keys():
			keys.append(str(k))
		for k in b.keys():
			if not a.has(k):
				keys.append(str(k))
		keys.sort()
		for k in keys:
			var p: String = (prefix + "." + k) if prefix != "" else k
			if not a.has(k):
				return [p, "缺", b[k]]
			if not b.has(k):
				return [p, a[k], "缺"]
			var d = _first_diff(a[k], b[k], p)
			if d != null:
				return d
		return [prefix, a, b]
	if typeof(a) == TYPE_ARRAY and typeof(b) == TYPE_ARRAY:
		if a.size() != b.size():
			return [prefix + " 条数", a.size(), b.size()]
		for i in a.size():
			var p2: String = "%s[%d]" % [prefix, i]
			var d2 = _first_diff(a[i], b[i], p2)
			if d2 != null:
				return d2
		return [prefix, a, b]
	return [prefix, a, b]


func _same(a: Variant, b: Variant) -> bool:
	# JSON 里的数按数值比，5 和 5.0 算一样；数组、字典逐项递归比。
	if typeof(a) == TYPE_INT or typeof(a) == TYPE_FLOAT:
		if typeof(b) != TYPE_INT and typeof(b) != TYPE_FLOAT:
			return false
		return absf(float(a) - float(b)) < 1e-9
	if typeof(a) == TYPE_ARRAY and typeof(b) == TYPE_ARRAY:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _same(a[i], b[i]):
				return false
		return true
	if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not _same(a[k], b[k]):
				return false
		return true
	if typeof(a) == TYPE_NIL or typeof(b) == TYPE_NIL:
		return typeof(a) == TYPE_NIL and typeof(b) == TYPE_NIL
	return a == b


# ---------- 读回话的小工具 ----------

func _inp(rec: Variant) -> Dictionary:
	if typeof(rec) != TYPE_DICTIONARY:
		return {}
	var v = rec.get("input")
	return v if typeof(v) == TYPE_DICTIONARY else {}


func _out(rec: Variant) -> Dictionary:
	if typeof(rec) != TYPE_DICTIONARY:
		return {}
	var v = rec.get("output")
	return v if typeof(v) == TYPE_DICTIONARY else {}


func _snap(rec: Variant) -> Dictionary:
	var v = _out(rec).get("snapshot")
	return v if typeof(v) == TYPE_DICTIONARY else {}


func _ok(rec: Variant) -> bool:
	return _out(rec).get("ok") == true


func _num(v: Variant, fallback: float = 0.0) -> float:
	if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
		return float(v)
	return fallback


func _int(v: Variant) -> int:
	return int(round(_num(v)))


func _tick(rec: Variant) -> int:
	return _int(_snap(rec).get("tick", 0))


func _game(rec: Variant) -> int:
	return _int(_snap(rec).get("game_index", 0))


func _indices(game: int) -> Array:
	var out: Array = []
	for i in records.size():
		if _game(records[i]) == game:
			out.append(i)
	return out


func _unit(snap: Dictionary, uid: String) -> Dictionary:
	var sq = snap.get("squad")
	if typeof(sq) != TYPE_DICTIONARY:
		return {}
	var u = sq.get(uid)
	return u if typeof(u) == TYPE_DICTIONARY else {}


func _queue(snap: Dictionary, uid: String) -> Array:
	var q = _unit(snap, uid).get("queue")
	return q if typeof(q) == TYPE_ARRAY else []


func _enemies(snap: Dictionary) -> Array:
	var arr = snap.get("enemies")
	return arr if typeof(arr) == TYPE_ARRAY else []


func _enemy(snap: Dictionary, eid: String) -> Dictionary:
	for e in _enemies(snap):
		if typeof(e) == TYPE_DICTIONARY and str(e.get("id", "")) == eid:
			return e
	return {}


func _dist(a: Variant, b: Variant) -> float:
	if typeof(a) != TYPE_ARRAY or typeof(b) != TYPE_ARRAY:
		return INF
	if a.size() < 2 or b.size() < 2:
		return INF
	return Vector2(_num(a[0]), _num(a[1])).distance_to(Vector2(_num(b[0]), _num(b[1])))


func _cell_eq(a: Variant, b: Variant) -> bool:
	if typeof(a) != TYPE_ARRAY or typeof(b) != TYPE_ARRAY:
		return false
	if a.size() < 2 or b.size() < 2:
		return false
	return int(floor(_num(a[0]))) == int(floor(_num(b[0]))) \
		and int(floor(_num(a[1]))) == int(floor(_num(b[1])))


func _cell_word(cell: Variant) -> String:
	if typeof(cell) != TYPE_ARRAY or cell.size() < 2:
		return "?"
	return "[%d,%d]" % [int(floor(_num(cell[0]))), int(floor(_num(cell[1])))]


func _trapped_word(tr: Dictionary) -> String:
	# 判词里印被困者的格子，格号取快照自己的 cell，坐标也照快照的 pos 原样印，别拿 pos 取整。
	var cell = tr.get("cell")
	if typeof(cell) != TYPE_ARRAY or cell.size() < 2:
		cell = _cell_of_point(tr.get("pos"))
	return "%s（位置 %s）" % [_cell_word(cell), str(tr.get("pos"))]


func _cell_of_point(p: Variant) -> Array:
	if typeof(p) != TYPE_ARRAY or p.size() < 2:
		return []
	return [int(floor(_num(p[0]) + 0.5)), int(floor(_num(p[1]) + 0.5))]


func _cell_of_unit(snap: Dictionary, uid: String) -> Array:
	var u: Dictionary = _unit(snap, uid)
	var c = u.get("cell")
	if typeof(c) == TYPE_ARRAY and c.size() >= 2:
		return [int(floor(_num(c[0]))), int(floor(_num(c[1])))]
	return _cell_of_point(u.get("pos"))


func _cell_of_enemy(e: Dictionary) -> Array:
	var c = e.get("cell")
	if typeof(c) == TYPE_ARRAY and c.size() >= 2:
		return [int(floor(_num(c[0]))), int(floor(_num(c[1])))]
	return _cell_of_point(e.get("pos"))


func _move_key(order: Variant) -> String:
	if typeof(order) != TYPE_DICTIONARY or order.is_empty():
		return ""
	var key: String = str(order.keys()[0])
	return key if Pixels.MOVE_KEYS.has(key) else ""


func _pending_gait(snap: Dictionary, uid: String) -> String:
	# 上一条回话里这人接下来要走的路是跑、走还是蹲；手上有移动看手上，否则看队里第一条移动。
	var u: Dictionary = _unit(snap, uid)
	var k: String = _move_key(u.get("order"))
	if k != "":
		return k
	var q = u.get("queue")
	if typeof(q) == TYPE_ARRAY:
		for item in q:
			var key: String = _move_key(item)
			if key != "":
				return key
	return ""


func _segment_cells(a: Variant, b: Variant) -> Dictionary:
	var out := {}
	if typeof(a) != TYPE_ARRAY or typeof(b) != TYPE_ARRAY:
		return out
	if a.size() < 2 or b.size() < 2:
		return out
	for k in 41:
		var t: float = float(k) / 40.0
		var gx: float = _num(a[0]) + (_num(b[0]) - _num(a[0])) * t
		var gy: float = _num(a[1]) + (_num(b[1]) - _num(a[1])) * t
		out["%d,%d" % [int(floor(gx + 0.5)), int(floor(gy + 0.5))]] = true
	return out


func _cells_intersect(a: Dictionary, b: Dictionary) -> bool:
	for k in a:
		if b.has(k):
			return true
	return false


func _movement_events(idxs: Array) -> Array:
	# 每条回话跟前一条比，谁真的挪了身、当时走法是什么、走过哪些格子。
	var out: Array = []
	for p in range(1, idxs.size()):
		var i: int = int(idxs[p])
		var j: int = int(idxs[p - 1])
		var s0: Dictionary = _snap(records[j])
		var s1: Dictionary = _snap(records[i])
		for u in UNITS:
			var a = _unit(s0, u).get("pos")
			var b = _unit(s1, u).get("pos")
			var d: float = _dist(a, b)
			if d > 1e-6 and d < INF:
				var gait: String = _pending_gait(s0, u)
				if gait != "":
					out.append({"rec": i, "unit": u, "gait": gait,
						"cells": _segment_cells(a, b), "dist": d})
	return out


func _inspect_transitions(idxs: Array) -> Array:
	# a 由巡逻转查看、带着声源、没有目标的那一步。
	var out: Array = []
	for p in range(1, idxs.size()):
		var i: int = int(idxs[p])
		var j: int = int(idxs[p - 1])
		var a0: Dictionary = _enemy(_snap(records[j]), "a")
		var a1: Dictionary = _enemy(_snap(records[i]), "a")
		if str(a0.get("state", "")) != "巡逻" or str(a1.get("state", "")) != "查看":
			continue
		if a1.get("target") != null:
			continue
		var sp = a1.get("sound_point")
		if typeof(sp) != TYPE_ARRAY or sp.size() < 2:
			continue
		out.append(i)
	return out


func _run_at(rec_index: int, events: Array) -> Array:
	var out: Array = []
	for e in events:
		if int(e["rec"]) == rec_index and str(e["gait"]) == "run":
			out.append(e)
	return out


func _clean_patrol(a: Dictionary) -> bool:
	return str(a.get("state", "")) == "巡逻" and _int(a.get("inspect_ticks", 0)) == 0 \
		and a.get("sound_point") == null and a.get("target") == null


# ---------- C01 暂停后能在图上看见路线 ----------

func _shot_record(name: String, game: int) -> int:
	var idx: int = -1
	for i in records.size():
		if _game(records[i]) != game:
			continue
		if str(_inp(records[i]).get("shot", "")) != name:
			continue
		if _ok(records[i]) and str(_out(records[i]).get("shot", "")) == name:
			idx = i
	return idx


func _shot_cross(name: String) -> Dictionary:
	# 目录里的图跟重放截的那张对一下；没截出、缺图、不是同一画面都不算。
	if _img_cache.has(name):
		return _img_cache[name]
	var rep: Image = Pixels.load_shot(shots_dir.path_join(name))
	var res: Dictionary
	if rep == null:
		res = {"ok": false, "detail": "重放没截出 " + name}
	else:
		var chk: Image = Pixels.load_shot(check_dir.path_join(name))
		if chk == null:
			res = {"ok": false, "detail": "目录里缺 " + name}
		elif not Pixels.same_picture(chk, rep):
			res = {"ok": false, "detail": name + " 跟重放截的不是同一画面"}
		else:
			res = {"ok": true, "detail": ""}
	_img_cache[name] = res
	return res


func _c01() -> Dictionary:
	var sp: int = _shot_record("a.png", 1)
	if sp < 0:
		return _line("C01", false, "第一局里没有回 ok 的 a.png 那一行")
	var snap: Dictionary = _snap(records[sp])
	var paused: bool = snap.get("paused") == true
	var qlens: Array = []
	var routes_ok: bool = true
	for u in UNITS:
		var q: Array = _queue(snap, u)
		qlens.append(q.size())
		var has_move: bool = false
		for item in q:
			if _move_key(item) != "":
				has_move = true
		if q.size() <= 0 or not has_move:
			routes_ok = false
	var cross: Dictionary = _shot_cross("a.png")
	if not bool(cross["ok"]):
		return _line("C01", false, "第%d行 a.png：paused=%s 队列 %d/%d/%d；%s"
			% [sp + 1, str(paused), int(qlens[0]), int(qlens[1]), int(qlens[2]), str(cross["detail"])])
	var img: Image = Pixels.load_shot(shots_dir.path_join("a.png"))
	var data: PackedByteArray = Pixels.bytes_of(img)
	# 三名队员各自那一格得有人的墨迹，不是光地面。
	var squad_ns: Array = []
	var squad_ok: bool = true
	for u in UNITS:
		var cell: Array = _cell_of_unit(snap, u)
		if cell.is_empty():
			squad_ok = false
			squad_ns.append(-1)
			continue
		var st: Dictionary = Pixels.cell_stats(data, int(cell[0]), int(cell[1]))
		squad_ns.append(int(st["diff"]))
		if int(st["diff"]) < 100:
			squad_ok = false
	# 八名敌人各照这一帧自己的 seen_by_squad 来认：看见了是实影红盔，没看见是灰影没红盔。
	var enemies: Array = _enemies(snap)
	var enemy_ok: bool = enemies.size() == 8
	var bad_enemies: Array = []
	var seen_n: int = 0
	for e in enemies:
		if typeof(e) != TYPE_DICTIONARY:
			enemy_ok = false
			continue
		var eid: String = str(e.get("id", ""))
		var cell_e: Array = _cell_of_enemy(e)
		if cell_e.is_empty():
			enemy_ok = false
			bad_enemies.append(eid + "无格")
			continue
		var est: Dictionary = Pixels.cell_stats(data, int(cell_e[0]), int(cell_e[1]))
		var seen: bool = e.get("seen_by_squad") == true
		if seen:
			seen_n += 1
			if int(est["red"]) < 20:
				enemy_ok = false
				bad_enemies.append("%s 看见但红盔 %d" % [eid, int(est["red"])])
		else:
			if int(est["red"]) > 4 or int(est["grey"]) < 80:
				enemy_ok = false
				bad_enemies.append("%s 没看见但灰影 %d 红盔 %d" % [eid, int(est["grey"]), int(est["red"])])
	# 三条已排路线沿路都要看得见，被人和图标挡住的地方先跳过。
	var route_ns: Array = []
	var route_ok: bool = true
	var route_words: Array = []
	for u in UNITS:
		var vis: Dictionary = Pixels.route_visibility(data, snap, u, ROUTE_COLORS[u])
		var moves: Array = vis["moves"]
		var samples: int = int(vis["samples"])
		var hits: int = int(vis["hits"])
		route_ns.append(hits)
		var good: bool = moves.size() > 0 and samples >= 2
		for mr in moves:
			var ms: int = int(mr["samples"])
			var mh: int = int(mr["hits"])
			if ms > 0 and mh * 10 < ms * 6:
				good = false
		if not good:
			route_ok = false
		route_words.append("%d/%d" % [hits, samples])
	var yes: bool = paused and routes_ok and squad_ok and enemy_ok and route_ok
	var detail: String = ("第%d行 a.png：paused=%s 队列 %d/%d/%d 有移动=%s；队员影 %d/%d/%d；"
		+ "敌人 %d 名，看见 %d 名%s；路线可见 %s/%s/%s；路线%s") \
		% [sp + 1, str(paused), int(qlens[0]), int(qlens[1]), int(qlens[2]), str(routes_ok),
			int(squad_ns[0]), int(squad_ns[1]), int(squad_ns[2]),
			enemies.size(), seen_n,
			("" if bad_enemies.is_empty() else "（" + "，".join(bad_enemies) + "）"),
			str(route_words[0]), str(route_words[1]), str(route_words[2]),
			("看得见" if route_ok else "不清")]
	return _line("C01", yes, detail)


# ---------- C02 撤回只删最后一项 ----------

func _input_unit(rec: Variant) -> String:
	# 这条请求会动谁的队列：下单、撤回，还有手电那条捷径替队长排的队。
	var inp: Dictionary = _inp(rec)
	if inp.get("toggle_flashlight") == true:
		return "lead"
	if str(inp.get("withdraw", "")) in UNITS:
		return str(inp.get("withdraw"))
	var uid: String = str(inp.get("order", ""))
	if uid in UNITS and inp.has("do"):
		return uid
	return ""


func _c02() -> Dictionary:
	var idxs: Array = _indices(1)
	for uid in UNITS:
		# 先找这一人队列刚排到 1 条的地方，再顺着看它 1→5 一条条加上去。
		for start_p in idxs.size():
			var start_i: int = int(idxs[start_p])
			var snap0: Dictionary = _snap(records[start_i])
			if snap0.get("paused") != true:
				continue
			var q0: Array = _queue(snap0, uid)
			if q0.size() != 1:
				continue
			var seq: Array = [q0]
			var cur_p: int = start_p
			var grew: bool = true
			for want in [2, 3, 4, 5]:
				var found_p: int = -1
				for q in range(cur_p + 1, idxs.size()):
					var k: int = int(idxs[q])
					if _input_unit(records[k]) != uid:
						continue
					var sk: Dictionary = _snap(records[k])
					if not _ok(records[k]):
						continue
					if sk.get("paused") != true:
						continue
					var kq: Array = _queue(sk, uid)
					if kq.size() == want and _same(kq.slice(0, want - 1), seq[seq.size() - 1]):
						found_p = q
						seq.append(kq)
					elif kq.size() != seq[seq.size() - 1].size():
						# 队列被别的事改动了，这一串断了。
						found_p = -1
					else:
						continue
					break
				if found_p < 0:
					grew = false
					break
				cur_p = found_p
			if not grew:
				continue
			# 第六条该被拒成 queue_full，队列还停在五条。
			var full_p: int = -1
			for q in range(cur_p + 1, idxs.size()):
				var k2: int = int(idxs[q])
				if _input_unit(records[k2]) != uid:
					continue
				full_p = q
				break
			if full_p < 0:
				continue
			var out_full: Dictionary = _out(records[int(idxs[full_p])])
			if out_full.get("ok") != false or str(out_full.get("reason", "")) != "queue_full":
				continue
			if _queue(_snap(records[int(idxs[full_p])]), uid).size() != 5:
				continue
			# 再下一条该是撤回，撤后剩前四条、次序不变。
			var wd_p: int = -1
			for q in range(full_p + 1, idxs.size()):
				var k3: int = int(idxs[q])
				if _input_unit(records[k3]) != uid:
					continue
				wd_p = q
				break
			if wd_p < 0:
				continue
			var wrec: Variant = records[int(idxs[wd_p])]
			if str(_inp(wrec).get("withdraw", "")) != uid or not _ok(wrec):
				continue
			var q_after: Array = _queue(_snap(wrec), uid)
			if q_after.size() != 4 or not _same(q_after, seq[3]):
				continue
			return _line("C02", true,
				"%s 第%d行起队列 1→5（第%d行第六条 %s）；第%d行撤回后剩 4 条且与前四条同序"
				% [uid, start_i + 1, int(idxs[full_p]) + 1, str(out_full.get("reason", "")),
					int(idxs[wd_p]) + 1])
	return _line("C02", false, "没找到同一个人的队列 1→5、第六条 queue_full、撤回后保留前四条原序的一串记录")


# ---------- C03 跑步引起查看 ----------

func _c03() -> Dictionary:
	var idxs: Array = _indices(1)
	var moves: Array = _movement_events(idxs)
	for i in _inspect_transitions(idxs):
		var runs: Array = _run_at(i, moves)
		if runs.is_empty():
			continue
		var pos: int = idxs.find(i)
		if pos < 1:
			continue
		var prev_i: int = int(idxs[pos - 1])
		var a0: Dictionary = _enemy(_snap(records[prev_i]), "a")
		var a1: Dictionary = _enemy(_snap(records[i]), "a")
		var sf_prev: int = _int(a0.get("shots_fired", 0))
		var sf_at: int = _int(a1.get("shots_fired", 0))
		if sf_at > sf_prev:
			continue
		var steady: bool = true
		for q in range(pos + 1, idxs.size()):
			var ak: Dictionary = _enemy(_snap(records[int(idxs[q])]), "a")
			if str(ak.get("state", "")) != "查看":
				break
			if _int(ak.get("shots_fired", 0)) > sf_at:
				steady = false
				break
		if not steady:
			continue
		return _line("C03", true,
			"第%d行（第%d步）%s 跑步挪了 %.2f 格，a 由巡逻转查看：sound_point=%s target=%s，shots_fired 停在 %d"
			% [i + 1, _tick(records[i]), str(runs[0]["unit"]), float(runs[0]["dist"]),
				str(a1.get("sound_point")), str(a1.get("target")), sf_at])
	return _line("C03", false, "没找到真跑起来引得 a 由巡逻转查看、带声源、没目标、不开火的一步")


# ---------- C04 蹲行能安静通过 ----------

func _c04() -> Dictionary:
	var idxs: Array = _indices(1)
	var moves: Array = _movement_events(idxs)
	for i in _inspect_transitions(idxs):
		var runs: Array = _run_at(i, moves)
		if runs.is_empty():
			continue
		var pos: int = idxs.find(i)
		if pos < 1:
			continue
		var run_cells := {}
		for r in runs:
			for k in r["cells"]:
				run_cells[k] = true
		# 从跑步前那一步往前找一段 a 一直巡逻、没响动、检查计时为 0 的干净时候。
		var prev_i: int = int(idxs[pos - 1])
		if not _clean_patrol(_enemy(_snap(records[prev_i]), "a")):
			continue
		var s: int = pos - 1
		while s - 1 >= 0 and _clean_patrol(_enemy(_snap(records[int(idxs[s - 1])]), "a")):
			s -= 1
		# 干净时候里真蹲着挪过的那几段，走法得是蹲、真挪了距离。
		var crouch_cells := {}
		var crouch_dist: float = 0.0
		for q in range(s + 1, pos):
			var rec_i: int = int(idxs[q])
			for e in moves:
				if int(e["rec"]) == rec_i and str(e["gait"]) == "crouch" and float(e["dist"]) > 1e-6:
					crouch_dist += float(e["dist"])
					for k in e["cells"]:
						crouch_cells[k] = true
		if crouch_dist < 0.2:
			continue
		if not _cells_intersect(crouch_cells, run_cells):
			continue
		return _line("C04", true,
			"第%d行之前蹲行了 %.2f 格，a 全程巡逻、inspect_ticks=0；第%d行（第%d步）%s 在同一段走廊跑起来引来查看"
			% [prev_i + 1, crouch_dist, i + 1, _tick(records[i]), str(runs[0]["unit"])])
	return _line("C04", false, "没找到先真蹲行一段、a 没反应，再在同一段走廊真跑起来引来查看的记录")


# ---------- C05 只听声音时按时返回 ----------

func _source_empty(snap: Dictionary, sp: Variant) -> bool:
	var cell: Array = _cell_of_point(sp)
	if cell.is_empty():
		return false
	for u in UNITS:
		if _cell_eq(_cell_of_unit(snap, u), cell):
			return false
	var tr = snap.get("trapped")
	if typeof(tr) == TYPE_DICTIONARY and _cell_eq(_cell_of_point(tr.get("pos")), cell):
		return false
	return true


func _c05() -> Dictionary:
	var idxs: Array = _indices(1)
	for p in idxs.size():
		var i: int = int(idxs[p])
		var a: Dictionary = _enemy(_snap(records[i]), "a")
		if str(a.get("state", "")) != "查看" or _int(a.get("inspect_ticks", 0)) != 0:
			continue
		if a.get("target") != null:
			continue
		var sp = a.get("sound_point")
		if typeof(sp) != TYPE_ARRAY or sp.size() < 2:
			continue
		if _dist(a.get("pos"), sp) > 0.01:
			continue
		if not _source_empty(_snap(records[i]), sp):
			continue
		# 同一个查看里往后找到数到 359 的那一步。
		var pos359: int = -1
		for q in range(p + 1, idxs.size()):
			var ak: Dictionary = _enemy(_snap(records[int(idxs[q])]), "a")
			if str(ak.get("state", "")) != "查看" or ak.get("target") != null:
				break
			if not _same(ak.get("sound_point"), sp):
				break
			if _int(ak.get("inspect_ticks", 0)) == 359:
				pos359 = q
				break
		if pos359 < 0:
			continue
		var t359: int = _tick(records[int(idxs[pos359])])
		# 再推进一步该转返回。
		var ret_p: int = -1
		for q in range(pos359 + 1, idxs.size()):
			var rk: int = int(idxs[q])
			var tk: int = _tick(records[rk])
			if tk > t359 + 1:
				break
			if tk < t359 + 1:
				continue
			var ar: Dictionary = _enemy(_snap(records[rk]), "a")
			if str(ar.get("state", "")) == "返回" and ar.get("target") == null:
				ret_p = q
			break
		if ret_p < 0:
			continue
		# 之后回原岗转巡逻。
		var anchor = _enemy(_snap(records[int(idxs[ret_p])]), "a").get("anchor")
		var home_p: int = -1
		for q in range(ret_p + 1, idxs.size()):
			var ah: Dictionary = _enemy(_snap(records[int(idxs[q])]), "a")
			var st: String = str(ah.get("state", ""))
			if st == "返回":
				continue
			if st == "巡逻" and _dist(ah.get("pos"), anchor) <= 0.01 \
					and _int(ah.get("inspect_ticks", 0)) == 0:
				home_p = q
			break
		if home_p < 0:
			continue
		# 全段不开火。
		var sf0: int = _int(a.get("shots_fired", 0))
		var fired: bool = false
		for q in range(p, home_p + 1):
			var af: Dictionary = _enemy(_snap(records[int(idxs[q])]), "a")
			if _int(af.get("shots_fired", 0)) != sf0:
				fired = true
				break
		if fired:
			continue
		return _line("C05", true,
			"第%d行声源 %s 空着时 a 站在上头 inspect_ticks=0，第%d行 359，第%d行（第%d步）转返回，第%d行回 %s 转巡逻，全段 shots_fired=%d"
			% [i + 1, _cell_word(sp), int(idxs[pos359]) + 1, int(idxs[ret_p]) + 1,
				_tick(records[int(idxs[ret_p])]), int(idxs[home_p]) + 1,
				_cell_word(anchor), sf0])
	return _line("C05", false, "没看到 a 真站上空出的声源后 inspect_ticks 依次 0 和 359、下一步转返回、回原岗转巡逻且不开火的记录")


# ---------- C06 总闸能被工兵一次拉断 ----------

func _is_pull_order(order: Variant) -> bool:
	return typeof(order) == TYPE_DICTIONARY and order.get("pull_breaker") == true


func _c06() -> Dictionary:
	var idxs: Array = _indices(1)
	for p in range(1, idxs.size()):
		var b: int = int(idxs[p])
		var prev: int = int(idxs[p - 1])
		var was: bool = _snap(records[prev]).get("breaker_pulled") == true
		var now: bool = _snap(records[b]).get("breaker_pulled") == true
		if was or not now:
			continue
		# 从工兵真动手拉闸那一步起算：手上正拉着时 tick 减去已做的步数。
		var start_tick: int = -1
		for q in range(p - 1, -1, -1):
			var rk: int = int(idxs[q])
			var eng: Dictionary = _unit(_snap(records[rk]), "engineer")
			if _is_pull_order(eng.get("order")):
				start_tick = _tick(records[rk]) - _int(eng.get("order_progress", 0))
				break
		if start_tick < 0:
			continue
		if _tick(records[b]) - start_tick != 120:
			continue
		# 断闸后在这一局里一直保持 true。
		var stays: bool = true
		for q in range(p, idxs.size()):
			if _snap(records[int(idxs[q])]).get("breaker_pulled") != true:
				stays = false
				break
		if not stays:
			continue
		return _line("C06", true,
			"第%d行（第%d步）breaker_pulled 由 false 变 true，从工兵真正动手的第%d步起算正好 120 步，之后一直为 true"
			% [b + 1, _tick(records[b]), start_tick])
	return _line("C06", false, "没找到工兵真正动手拉闸后正好 120 步 breaker_pulled 由 false 变 true 并一直保持的记录")


# ---------- C07 手电能随队列切换 ----------

func _is_toggle_input(inp: Dictionary) -> bool:
	if inp.get("toggle_flashlight") == true:
		return true
	if str(inp.get("order", "")) != "lead":
		return false
	var act = inp.get("do")
	return typeof(act) == TYPE_ARRAY and act.size() >= 1 and str(act[0]) == "toggle_flashlight"


func _is_toggle_item(item: Variant) -> bool:
	return typeof(item) == TYPE_DICTIONARY and item.get("toggle_flashlight") == true


func _has_toggle_pending(snap: Dictionary) -> bool:
	var u: Dictionary = _unit(snap, "lead")
	if _is_toggle_item(u.get("order")):
		return true
	var q = u.get("queue")
	if typeof(q) == TYPE_ARRAY:
		for item in q:
			if _is_toggle_item(item):
				return true
	return false


func _c07() -> Dictionary:
	var idxs: Array = _indices(1)
	# 另两人从头到尾没有手电。
	for i in idxs:
		var snap: Dictionary = _snap(records[int(i)])
		if _unit(snap, "medic").get("flashlight") != null \
				or _unit(snap, "engineer").get("flashlight") != null:
			return _line("C07", false, "第%d行医护或工兵身上出现了手电，另两人不该有照明" % [int(i) + 1])
	for p in range(1, idxs.size()):
		var i: int = int(idxs[p])
		var prev: int = int(idxs[p - 1])
		if not _is_toggle_input(_inp(records[i])) or not _ok(records[i]):
			continue
		var si: Dictionary = _snap(records[i])
		if si.get("paused") != true:
			continue
		var before = _unit(_snap(records[prev]), "lead").get("flashlight")
		if not _same(before, _unit(si, "lead").get("flashlight")):
			continue
		var q_prev: int = _queue(_snap(records[prev]), "lead").size()
		var q_i: int = _queue(si, "lead").size()
		if q_i != q_prev + 1:
			continue
		var qi: Array = _queue(si, "lead")
		if qi.is_empty() or not _is_toggle_item(qi[qi.size() - 1]):
			continue
		# 往后找手电真翻过来的那一步。
		for q in range(p + 1, idxs.size()):
			var j: int = int(idxs[q])
			var sj: Dictionary = _snap(records[j])
			var now = _unit(sj, "lead").get("flashlight")
			if _same(now, before):
				continue
			var prev_j: int = int(idxs[q - 1])
			var s_prev: Dictionary = _snap(records[prev_j])
			var pending: bool = _has_toggle_pending(s_prev)
			var stepped: bool = _inp(records[j]).has("step") and _ok(records[j])
			var order_j = _unit(sj, "lead").get("order")
			var is_move: bool = _move_key(order_j) != ""
			var moved: bool = _dist(_unit(sj, "lead").get("pos"), _unit(s_prev, "lead").get("pos")) > 1e-6
			if pending and stepped and is_move and moved and _tick(records[j]) > _tick(records[i]):
				return _line("C07", true,
					"第%d行排入手电时 paused=true 且 lead.flashlight 仍是 %s、队列 %d→%d；第%d行（第%d步）轮到它翻成 %s，同一步开始下一条移动（位置 %s→%s），医护和工兵 flashlight 都是 null"
					% [i + 1, str(before), q_prev, q_i, j + 1, _tick(records[j]), str(now),
						str(_unit(s_prev, "lead").get("pos")), str(_unit(sj, "lead").get("pos"))])
			break
	return _line("C07", false, "没找到手电排入时不变、轮到那一步翻转并同时起步下一条移动的记录")


# ---------- C08 完整追击和丢失过程 ----------

func _c08() -> Dictionary:
	var idxs: Array = _indices(1)
	for eid in ENEMY_IDS:
		var row: Dictionary = _c08_one(eid, idxs)
		if bool(row.get("yes", false)):
			return _line("C08", true, str(row["detail"]))
	return _line("C08", false,
		"没有哪个敌人走完 巡逻/查看→追击(aim_ticks=1)→自己挪近且在锚点六格内→转返回(lost_elapsed=0)→599 仍返回→第 600 步回锚点转巡逻")


func _c08_one(eid: String, idxs: Array) -> Dictionary:
	for p in range(1, idxs.size()):
		var i: int = int(idxs[p])
		var prev: int = int(idxs[p - 1])
		var e1: Dictionary = _enemy(_snap(records[i]), eid)
		var e0: Dictionary = _enemy(_snap(records[prev]), eid)
		if str(e1.get("state", "")) != "追击":
			continue
		if not (str(e0.get("state", "")) in ["巡逻", "查看"]):
			continue
		if e1.get("target") == null or _int(e1.get("aim_ticks", 0)) != 1:
			continue
		# 先看它自己真挪步朝目标靠过去，全程别离开锚点六格。
		var approach_p: int = -1
		for q in range(p + 1, idxs.size()):
			var k: int = int(idxs[q])
			var ek: Dictionary = _enemy(_snap(records[k]), eid)
			if ek.is_empty() or str(ek.get("state", "")) != "追击":
				break
			if _dist(ek.get("pos"), ek.get("anchor")) > 6.0 + 1e-6:
				break
			var ep: Dictionary = _enemy(_snap(records[int(idxs[q - 1])]), eid)
			var tgt: String = str(ek.get("target", ""))
			var tpos = _unit(_snap(records[k]), tgt).get("pos")
			if _dist(ek.get("pos"), ep.get("pos")) > 1e-6 \
					and _dist(ek.get("pos"), tpos) < _dist(ep.get("pos"), tpos) - 1e-9:
				approach_p = q
				break
		if approach_p < 0:
			continue
		# 失去目标当步转返回，lost_elapsed 从 0 起算。
		var lost_p: int = -1
		for q in range(p + 1, idxs.size()):
			var k2: int = int(idxs[q])
			var e2: Dictionary = _enemy(_snap(records[k2]), eid)
			if e2.is_empty():
				break
			var st: String = str(e2.get("state", ""))
			if st == "返回":
				var pk: int = int(idxs[q - 1])
				var ep2: Dictionary = _enemy(_snap(records[pk]), eid)
				var pst: String = str(ep2.get("state", ""))
				if pst in ["追击", "开火"] and e2.get("target") == null \
						and _int(e2.get("lost_elapsed", 0)) == 0:
					lost_p = q
				break
			if not (st in ["追击", "开火"]):
				break
		if lost_p < 0 or lost_p <= approach_p:
			continue
		# 分步快照里能看到 599 仍是返回，中间不许换状态。
		var found599: int = -1
		for q in range(lost_p + 1, idxs.size()):
			var k3: int = int(idxs[q])
			var e3: Dictionary = _enemy(_snap(records[k3]), eid)
			if e3.is_empty() or str(e3.get("state", "")) != "返回":
				break
			var le: int = _int(e3.get("lost_elapsed", 0))
			if le == 599:
				found599 = q
				break
			if le > 599:
				break
		if found599 < 0:
			continue
		# 下一步第 600 步回锚点转巡逻。
		var t599: int = _tick(records[int(idxs[found599])])
		var done_p: int = -1
		for q in range(found599 + 1, idxs.size()):
			var k4: int = int(idxs[q])
			var tk: int = _tick(records[k4])
			if tk > t599 + 1:
				break
			if tk < t599 + 1:
				continue
			var e4: Dictionary = _enemy(_snap(records[k4]), eid)
			if str(e4.get("state", "")) == "巡逻" \
					and _dist(e4.get("pos"), e4.get("anchor")) <= 0.01 \
					and _int(e4.get("lost_elapsed", 0)) == 0:
				done_p = q
			break
		if done_p < 0:
			continue
		return {"yes": true, "detail":
			"%s 第%d行转追击 target=%s aim_ticks=1；第%d行自己挪近且离锚点 %.2f 格；第%d行转返回 lost_elapsed=0；第%d行 599 仍返回；第%d行（第%d步）回锚点 %s 转巡逻"
			% [eid, i + 1, str(e1.get("target")), int(idxs[approach_p]) + 1,
				_dist(_enemy(_snap(records[int(idxs[approach_p])]), eid).get("pos"),
					_enemy(_snap(records[int(idxs[approach_p])]), eid).get("anchor")),
				int(idxs[lost_p]) + 1, int(idxs[found599]) + 1, int(idxs[done_p]) + 1,
				_tick(records[int(idxs[done_p])]),
				_cell_word(_enemy(_snap(records[int(idxs[done_p])]), eid).get("anchor"))]}
	return {"yes": false}


# ---------- C09 开锁后救人并跟随 ----------

func _door_state(snap: Dictionary, kind: String) -> String:
	var doors = snap.get("doors")
	if typeof(doors) != TYPE_ARRAY:
		return ""
	for d in doors:
		if typeof(d) == TYPE_DICTIONARY and str(d.get("kind", "")) == kind:
			return str(d.get("state", ""))
	return ""


func _c09() -> Dictionary:
	var idxs: Array = _indices(1)
	var lock_ps: Array = []
	for p in range(1, idxs.size()):
		var prev: String = _door_state(_snap(records[int(idxs[p - 1])]), "locked")
		var now: String = _door_state(_snap(records[int(idxs[p])]), "locked")
		if prev == "locked" and now == "open":
			lock_ps.append(p)
	for lp in lock_ps:
		for q in range(lp + 1, idxs.size()):
			var k: int = int(idxs[q])
			var prev_i: int = int(idxs[q - 1])
			var t1 = _snap(records[k]).get("trapped")
			var t0 = _snap(records[prev_i]).get("trapped")
			if typeof(t1) != TYPE_DICTIONARY or typeof(t0) != TYPE_DICTIONARY:
				continue
			if t0.get("freed") == true or t1.get("freed") != true:
				continue
			if str(t1.get("state", "")) != "following":
				continue
			if not (str(t1.get("rescuer", "")) in UNITS):
				continue
			var pos0 = t1.get("pos")
			var moved: bool = false
			var at_x: bool = false
			for w in range(q + 1, idxs.size()):
				var tw = _snap(records[int(idxs[w])]).get("trapped")
				if typeof(tw) != TYPE_DICTIONARY:
					continue
				if _dist(tw.get("pos"), pos0) > 1e-6:
					moved = true
				if _cell_eq(_cell_of_point(tw.get("pos")), EXTRACT_CELL):
					at_x = true
			if moved and at_x:
				return _line("C09", true,
					"第%d行 L 由 locked 变 open；第%d行 P freed=true state=following rescuer=%s；第%d行 P 到 [11,14]"
					% [int(idxs[lp]) + 1, k + 1, str(t1.get("rescuer")),
						_earliest_at_x(idxs, q + 1) + 1])
	return _line("C09", false, "没看到 L 由 locked 变 open、P 由未获救变 following 带救人者、跟着走到 [11,14] 的记录")


func _earliest_at_x(idxs: Array, from_p: int) -> int:
	for w in range(from_p, idxs.size()):
		var tw = _snap(records[int(idxs[w])]).get("trapped")
		if typeof(tw) == TYPE_DICTIONARY and _cell_eq(_cell_of_point(tw.get("pos")), EXTRACT_CELL):
			return int(idxs[w])
	return -1


# ---------- C10 医护确实扶起队友 ----------

func _is_revive_order(order: Variant, target: String) -> bool:
	if typeof(order) != TYPE_DICTIONARY or order.size() != 1:
		return false
	return order.has("revive") and str(order.get("revive", "")) == target


func _c10() -> Dictionary:
	var idxs: Array = _indices(1)
	for p in range(1, idxs.size()):
		var k: int = int(idxs[p])
		var prev_i: int = int(idxs[p - 1])
		var sk: Dictionary = _snap(records[k])
		var sp: Dictionary = _snap(records[prev_i])
		var mp = _unit(sp, "medic").get("revive_left")
		var mk = _unit(sk, "medic").get("revive_left")
		if mp == null or mk == null:
			continue
		if _int(mk) != _int(mp) - 1:
			continue
		for target in UNITS:
			var t0: Dictionary = _unit(sp, target)
			var t1: Dictionary = _unit(sk, target)
			if t0.get("down") != true or t1.get("down") != false:
				continue
			if _int(t1.get("hp", 0)) != 100:
				continue
			# 往前找最近一次医护正在扶这个人的回话，加上已做的步数算出真动手那一步。
			var start_tick: int = -1
			for q in range(p - 1, -1, -1):
				var rk: int = int(idxs[q])
				var med: Dictionary = _unit(_snap(records[rk]), "medic")
				if _is_revive_order(med.get("order"), target):
					if _unit(_snap(records[rk]), target).get("down") == true:
						start_tick = _tick(records[rk]) - _int(med.get("order_progress", 0))
					break
			if start_tick < 0:
				continue
			if _tick(records[k]) - start_tick != 180:
				continue
			return _line("C10", true,
				"第%d行（第%d步）医护扶 %s 满 180 步，第%d行（第%d步）down=false hp=100，revive_left %d→%d"
				% [prev_i + 1, start_tick, target, k + 1, _tick(records[k]), _int(mp), _int(mk)])
	return _line("C10", false, "没找到医护连续扶人 180 步后目标起身 hp=100、revive_left 减 1 的记录")


# ---------- 结算板子的像素判法 ----------

func _result_shot_check(name: String, want_win: bool) -> Dictionary:
	var img: Image = Pixels.load_shot(shots_dir.path_join(name))
	if img == null:
		return {"ok": false, "detail": "重放没有 " + name}
	var data: PackedByteArray = Pixels.bytes_of(img)
	var fill_win: float = Pixels.ratio_color(data, 330, 950, 110, 610, [31, 90, 76], 18)
	var fill_lose: float = Pixels.ratio_color(data, 330, 950, 110, 610, [90, 36, 51], 18)
	var stripe_win: float = Pixels.ratio_color(data, 360, 920, 129, 137, [130, 245, 191], 22)
	var stripe_lose: float = Pixels.ratio_color(data, 360, 920, 129, 137, [255, 129, 140], 22)
	var text_n: int = Pixels.count_color(data, 420, 860, 170, 350, [244, 243, 255], 25)
	var ok: bool
	if want_win:
		ok = fill_win >= 0.40 and stripe_win >= 0.50 and text_n >= 200 \
			and fill_lose < 0.05 and stripe_lose < 0.05
	else:
		ok = fill_lose >= 0.40 and stripe_lose >= 0.50 and text_n >= 200 \
			and fill_win < 0.05 and stripe_win < 0.05
	return {"ok": ok, "detail": "%s 绿底 %.0f%% 红底 %.0f%% 绿条 %.0f%% 红条 %.0f%% 白字 %d 像素" \
		% [name, fill_win * 100.0, fill_lose * 100.0, stripe_win * 100.0, stripe_lose * 100.0, text_n]}


# ---------- C11 第一局救人胜利 ----------

func _c11() -> Dictionary:
	var idxs: Array = _indices(1)
	var state_word: String = "第一局里没有 result=win 的一行"
	for p in idxs.size():
		var i: int = int(idxs[p])
		var snap: Dictionary = _snap(records[i])
		if str(snap.get("result", "")) != "win":
			continue
		state_word = "第%d行 result=win 但条件不全" % [i + 1]
		var tr = snap.get("trapped")
		if typeof(tr) != TYPE_DICTIONARY:
			continue
		if not _cell_eq(_cell_of_point(tr.get("pos")), EXTRACT_CELL):
			state_word = "第%d行 P 不在 [11,14]" % [i + 1]
			continue
		if tr.get("down") != false:
			state_word = "第%d行 P 倒着" % [i + 1]
			continue
		var standing: bool = false
		for u in UNITS:
			if _unit(snap, u).get("down") == false:
				standing = true
		if not standing:
			state_word = "第%d行队伍没人站着" % [i + 1]
			continue
		var sp: int = _shot_record("win.png", 1)
		if sp < 0:
			state_word = "第一局没有 win.png 那一行"
			continue
		var ss: Dictionary = _snap(records[sp])
		if str(ss.get("result", "")) != "win":
			state_word = "第%d行 win.png 快照不是赢" % [sp + 1]
			continue
		var cross: Dictionary = _shot_cross("win.png")
		if not bool(cross["ok"]):
			return _line("C11", false, "第%d行 result=win；%s" % [i + 1, str(cross["detail"])])
		var pix: Dictionary = _result_shot_check("win.png", true)
		if not bool(pix["ok"]):
			return _line("C11", false, "第%d行 result=win；%s" % [i + 1, str(pix["detail"])])
		return _line("C11", true,
			"第%d行 game_index=1 result=win P 在 %s且活着，队伍有人站着；第%d行 win.png 快照 result=win；%s"
			% [i + 1, _trapped_word(tr), sp + 1, str(pix["detail"])])
	return _line("C11", false, state_word)


# ---------- C12 重开能打出正门败局 ----------

func _c12() -> Dictionary:
	var idxs: Array = _indices(2)
	var restart_p: int = -1
	for p in idxs.size():
		var i: int = int(idxs[p])
		if _inp(records[i]).get("restart") == true and _ok(records[i]):
			var snap: Dictionary = _snap(records[i])
			if _int(snap.get("game_index", 0)) == 2 and _int(snap.get("tick", -1)) == 0:
				restart_p = p
				break
	if restart_p < 0:
		return _line("C12", false, "没有重开后 game_index=2 且 tick=0 的那一行")
	var restart_i: int = int(idxs[restart_p])
	var word: String = "重开之后没打出正门败局"
	for q in range(restart_p + 1, idxs.size()):
		var i: int = int(idxs[q])
		var snap: Dictionary = _snap(records[i])
		if str(snap.get("result", "")) != "lose":
			continue
		if _int(snap.get("game_index", 0)) != 2 or str(snap.get("reason", "")) != "squad_down":
			continue
		word = "第%d行 result=lose 但条件不全" % [i + 1]
		var all_down: bool = true
		for u in UNITS:
			if _unit(snap, u).get("down") != true:
				all_down = false
		if not all_down:
			word = "第%d行队伍没全倒" % [i + 1]
			continue
		var tr = snap.get("trapped")
		if typeof(tr) != TYPE_DICTIONARY or tr.get("down") != false:
			word = "第%d行 P 不是活着" % [i + 1]
			continue
		var gate_fired: int = 0
		for gid in GATE_IDS:
			gate_fired += _int(_enemy(snap, gid).get("shots_fired", 0))
		if gate_fired <= 0:
			word = "第%d行正门哨没开火" % [i + 1]
			continue
		var sp: int = _shot_record("lose.png", 2)
		if sp < 0 or sp <= restart_i:
			word = "第二局没有重开之后的 lose.png"
			continue
		var ss: Dictionary = _snap(records[sp])
		if str(ss.get("result", "")) != "lose" or str(ss.get("reason", "")) != "squad_down":
			word = "第%d行 lose.png 快照不是对应败局" % [sp + 1]
			continue
		var cross: Dictionary = _shot_cross("lose.png")
		if not bool(cross["ok"]):
			return _line("C12", false, "第%d行 result=lose；%s" % [i + 1, str(cross["detail"])])
		var pix: Dictionary = _result_shot_check("lose.png", false)
		if not bool(pix["ok"]):
			return _line("C12", false, "第%d行 result=lose；%s" % [i + 1, str(pix["detail"])])
		return _line("C12", true,
			"第%d行重开 game_index=2 tick=0；第%d行（第%d步）result=lose reason=squad_down 三人全倒 P 在 %s活着；正门哨开火 %d 发；第%d行 lose.png 快照 result=lose；%s"
			% [restart_i + 1, i + 1, _tick(records[i]), _trapped_word(tr), gate_fired, sp + 1, str(pix["detail"])])
	return _line("C12", false, word)
