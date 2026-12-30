extends SceneTree

# 文字试玩入口：一次启动，从请求文件里逐行读 JSON，每行回一条单行 JSON，
# 读到标准输入结束才退出。回话写进响应文件，由 env/play.sh 搬到标准输出，
# 引擎自己的输出不会混进来。
# 这里只调 Sim 的公开方法，画面只在截图那一下才刷新，规则一处也不自己算。

const VIEW_SIZE := Vector2i(1280, 720)
const SQUAD_IDS := ["lead", "medic", "engineer"]
const GAITS := ["run", "walk", "crouch"]

var sim = null
var game = null
var viewport: SubViewport = null

# 交付目录、请求文件、响应文件、输入结束标记，都从启动参数来。
var root_dir: String = ""
var req_path: String = ""
var resp_path: String = ""
var done_path: String = ""

var _req_file: FileAccess = null
var _req_offset: int = 0
var _req_tail: PackedByteArray = PackedByteArray()
var _resp_file: FileAccess = null
var _dir: DirAccess = null


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 4:
		printerr("用法：text_main.gd <交付目录> <请求文件> <响应文件> <结束标记>")
		quit(2)
		return
	root_dir = str(args[0])
	req_path = str(args[1])
	resp_path = str(args[2])
	done_path = str(args[3])
	_dir = DirAccess.open("/")
	_req_file = FileAccess.open(req_path, FileAccess.READ)
	_resp_file = FileAccess.open(resp_path, FileAccess.WRITE)
	if _req_file == null or _resp_file == null:
		printerr("打不开请求或响应文件")
		quit(2)
		return
	if not await _setup_scene():
		quit(2)
		return
	_run()


func _setup_scene() -> bool:
	var scene = load("res://main.tscn")
	if scene == null:
		printerr("主场景没载起来")
		return false
	viewport = SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.disable_3d = true
	# 平时不画，截图那一下才打开。
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	game = scene.instantiate()
	viewport.add_child(game)
	# 主场景要等进树以后才把一切摆好，等一帧再收掉开局那块说明板子。
	await process_frame
	# 时间不按真实时钟推，只有 step 才走。这一句得等它进树以后再说，早说会被进树那一套盖掉。
	game.set_process(false)
	game.help_panel.open = false
	game.pump(0.0)
	sim = game.sim
	if sim == null:
		printerr("主场景里没有 Sim")
		return false
	return true


func _run() -> void:
	while true:
		for raw in _pull_lines():
			await _handle(raw)
		if _input_closed():
			break
		# 没活的时候歇一毫秒再看，不空转也不画。
		OS.delay_msec(1)
	# 收尾前把刚落到盘上的几行也走完。
	for raw in _pull_lines():
		await _handle(raw)
	# 最后一行没带换行时还留在尾巴里，输入到这儿算结束，照收。
	if not _req_tail.is_empty():
		var tail: PackedByteArray = _req_tail
		_req_tail = PackedByteArray()
		await _handle(_decode_line(tail))
	quit(0)


func _input_closed() -> bool:
	# 结束标记一落，请求文件就不会再长了；尾巴先不忙算，等 _run 收尾时当最后一行走。
	if _dir == null or not _dir.file_exists(done_path):
		return false
	return _req_file.get_length() <= _req_offset


# ---------- 收发 ----------

func _pull_lines() -> Array:
	# 从上次读到的位置往后取，只交出到最后一个换行为止的整行，半行留着下次再拼。
	var lines: Array = []
	if _req_file == null:
		return lines
	var size: int = int(_req_file.get_length())
	if size <= _req_offset:
		return lines
	_req_file.seek(_req_offset)
	var chunk: PackedByteArray = _req_file.get_buffer(size - _req_offset)
	_req_offset = size
	var buf: PackedByteArray = PackedByteArray()
	buf.append_array(_req_tail)
	buf.append_array(chunk)
	var cut: int = -1
	for i in range(buf.size() - 1, -1, -1):
		if buf[i] == 10:
			cut = i
			break
	if cut < 0:
		_req_tail = buf
		return lines
	var text: String = _decode_line(buf.slice(0, cut))
	for piece in text.split("\n"):
		lines.append(str(piece))
	_req_tail = buf.slice(cut + 1)
	return lines


func _decode_line(bytes: PackedByteArray) -> String:
	# 引擎按 UTF-8 解码，碰上空字节就在那儿截断，一句话后面那一截会被吃掉；
	# 空字节横竖不是 JSON 认的字，换成同样不成语法的控制字符再解，整句才看得全。
	var out: PackedByteArray = bytes.duplicate()
	for i in out.size():
		if out[i] == 0:
			out[i] = 1
	return out.get_string_from_utf8()


func _emit(line: String) -> void:
	_resp_file.store_string(line + "\n")
	_resp_file.flush()


func _reply(ok: bool, reason: String, extra: Dictionary = {}) -> void:
	var out := {"ok": ok, "reason": reason, "snapshot": sim.snapshot()}
	for key in extra:
		out[key] = extra[key]
	_emit(JSON.stringify(out))


# ---------- 认输入 ----------

func _is_true(value: Variant) -> bool:
	return typeof(value) == TYPE_BOOL and bool(value)


func _number_to_int(value: Variant) -> Variant:
	# JSON 里的数一律是浮点，整数的格点按整数交给规则层，不然门的格子对不上。
	if typeof(value) == TYPE_FLOAT:
		var num: float = float(value)
		if is_finite(num) and num == floor(num) and absf(num) < 1.0e15:
			return int(num)
	return value


func _cell_value(value: Variant) -> Variant:
	if typeof(value) != TYPE_ARRAY or value.size() != 2:
		return value
	return [_number_to_int(value[0]), _number_to_int(value[1])]


func _is_count(value: Variant) -> bool:
	# 非负整数：JSON 里的数一律是浮点，整数值才算。多大都收，走不走得完由推步那边定。
	if typeof(value) == TYPE_INT:
		return int(value) >= 0
	if typeof(value) != TYPE_FLOAT:
		return false
	var num: float = float(value)
	if is_nan(num):
		return false
	if is_inf(num):
		return num > 0.0
	return num >= 0.0 and num == floor(num)


# ---------- 严格的 JSON 语法 ----------
# 引擎自带的解析很松：多一个逗号、数字前头带零都照收。这里照 JSON 的语法自己走一遍，
# 只放行写得规矩的那种，别的句子一概不认，交回上层回 bad_order。
# 数只查写法（不接受 0003、.5、1.、+1），多大都算过得去，大小另有别处约束。

var _json_src: String = ""
var _json_at: int = 0

const JSON_MAX_DEPTH := 64


func _json_syntax_ok(text: String) -> bool:
	_json_src = text
	_json_at = 0
	_json_skip_ws()
	if not _json_value(0):
		return false
	_json_skip_ws()
	return _json_at == _json_src.length()


func _json_skip_ws() -> void:
	# JSON 只认空格、制表、换行、回车这四种空白，Windows 换行的回车就落在这儿。
	while _json_at < _json_src.length():
		var code: int = _json_src.unicode_at(_json_at)
		if code == 32 or code == 9 or code == 10 or code == 13:
			_json_at += 1
		else:
			break


func _json_peek() -> int:
	if _json_at >= _json_src.length():
		return -1
	return _json_src.unicode_at(_json_at)


func _json_is_digit(code: int) -> bool:
	return code >= 48 and code <= 57


func _json_literal(word: String) -> bool:
	if _json_src.length() - _json_at < word.length():
		return false
	if _json_src.substr(_json_at, word.length()) != word:
		return false
	_json_at += word.length()
	return true


func _json_value(depth: int) -> bool:
	if depth > JSON_MAX_DEPTH:
		return false
	var code: int = _json_peek()
	if code == 123:
		return _json_object(depth)
	if code == 91:
		return _json_array(depth)
	if code == 34:
		return _json_string()
	if code == 45 or _json_is_digit(code):
		return _json_number()
	if code == 116:
		return _json_literal("true")
	if code == 102:
		return _json_literal("false")
	if code == 110:
		return _json_literal("null")
	return false


func _json_object(depth: int) -> bool:
	_json_at += 1
	_json_skip_ws()
	if _json_peek() == 125:
		_json_at += 1
		return true
	while true:
		_json_skip_ws()
		if _json_peek() != 34 or not _json_string():
			return false
		_json_skip_ws()
		if _json_peek() != 58:
			return false
		_json_at += 1
		_json_skip_ws()
		if not _json_value(depth + 1):
			return false
		_json_skip_ws()
		var code: int = _json_peek()
		if code == 44:
			# 逗号后头必须真有一对键值，直接接到右花括号上不算。
			_json_at += 1
			continue
		if code == 125:
			_json_at += 1
			return true
		return false
	return false


func _json_array(depth: int) -> bool:
	_json_at += 1
	_json_skip_ws()
	if _json_peek() == 93:
		_json_at += 1
		return true
	while true:
		_json_skip_ws()
		if not _json_value(depth + 1):
			return false
		_json_skip_ws()
		var code: int = _json_peek()
		if code == 44:
			_json_at += 1
			continue
		if code == 93:
			_json_at += 1
			return true
		return false
	return false


func _json_string() -> bool:
	_json_at += 1
	while _json_at < _json_src.length():
		var code: int = _json_src.unicode_at(_json_at)
		if code == 34:
			_json_at += 1
			return true
		if code == 92:
			_json_at += 1
			if _json_at >= _json_src.length():
				return false
			var esc: int = _json_src.unicode_at(_json_at)
			if esc == 34 or esc == 92 or esc == 47 or esc == 98 or esc == 102 \
					or esc == 110 or esc == 114 or esc == 116:
				_json_at += 1
			elif esc == 117:
				if _json_src.length() - _json_at < 5:
					return false
				for i in 4:
					var hex: int = _json_src.unicode_at(_json_at + 1 + i)
					var digit: bool = hex >= 48 and hex <= 57
					var lower: bool = hex >= 97 and hex <= 102
					var upper: bool = hex >= 65 and hex <= 70
					if not (digit or lower or upper):
						return false
				_json_at += 5
			else:
				return false
			continue
		# 字符串里不许有控制字符，夹进来的空字节解码后也是不认的字。
		if code < 32:
			return false
		_json_at += 1
	return false


func _json_number() -> bool:
	if _json_peek() == 45:
		_json_at += 1
	var code: int = _json_peek()
	if code == 48:
		# 前头带零的整数只能就一个 0，后头不许再接数字。
		_json_at += 1
	elif _json_is_digit(code):
		_json_at += 1
		while _json_is_digit(_json_peek()):
			_json_at += 1
	else:
		return false
	if _json_peek() == 46:
		_json_at += 1
		if not _json_is_digit(_json_peek()):
			return false
		while _json_is_digit(_json_peek()):
			_json_at += 1
	if _json_peek() == 101 or _json_peek() == 69:
		_json_at += 1
		if _json_peek() == 43 or _json_peek() == 45:
			_json_at += 1
		if not _json_is_digit(_json_peek()):
			return false
		while _json_is_digit(_json_peek()):
			_json_at += 1
	return true


func _parse_request(raw: String) -> Dictionary:
	# 认得的形状才给出 kind，别的都交回空字典，由上层回 bad_order。
	if not _json_syntax_ok(raw):
		return {}
	var parser := JSON.new()
	if parser.parse(raw.strip_edges()) != OK:
		return {}
	var data: Variant = parser.data
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var req: Dictionary = data
	if req.is_empty():
		return {}
	if req.size() == 1:
		if req.has("pause") and _is_true(req["pause"]):
			return {"kind": "pause"}
		if req.has("continue") and _is_true(req["continue"]):
			return {"kind": "continue"}
		if req.has("toggle_flashlight") and _is_true(req["toggle_flashlight"]):
			return {"kind": "toggle"}
		if req.has("restart") and _is_true(req["restart"]):
			return {"kind": "restart"}
		if req.has("step") and _is_count(req["step"]):
			# 原样留着数，别在这儿转成整数：太大转过去会绕回负数。
			return {"kind": "step", "count": req["step"]}
		if req.has("shot") and typeof(req["shot"]) == TYPE_STRING:
			return {"kind": "shot", "name": str(req["shot"])}
		if req.has("withdraw") and typeof(req["withdraw"]) == TYPE_STRING:
			return {"kind": "withdraw", "unit": str(req["withdraw"])}
	for key in req.keys():
		if key != "order" and key != "do" and key != "gait":
			return {}
	if not req.has("order") or not req.has("do"):
		return {}
	if typeof(req["order"]) != TYPE_STRING or typeof(req["do"]) != TYPE_ARRAY:
		return {}
	var gait: String = "walk"
	if req.has("gait"):
		if typeof(req["gait"]) != TYPE_STRING or not GAITS.has(str(req["gait"])):
			return {}
		gait = str(req["gait"])
	return {"kind": "order", "unit": str(req["order"]), "do": req["do"], "gait": gait}


func _handle(raw: String) -> void:
	var req: Dictionary = _parse_request(raw)
	if req.is_empty():
		_reply(false, "bad_order")
		return
	match str(req.kind):
		"pause":
			_reply_from(sim.set_paused(true))
		"continue":
			_reply_from(sim.set_paused(false))
		"restart":
			_do_restart()
		"step":
			_do_step(req.count)
		"withdraw":
			_reply_from(sim.withdraw_last(str(req.unit)))
		"toggle":
			# 替队长下手电，暂停时和别的指令一样排队。
			_reply_from(sim.issue_order("lead", {"toggle_flashlight": true}))
		"order":
			_do_order(req)
		"shot":
			await _do_shot(str(req.name))


func _reply_from(res: Dictionary) -> void:
	_reply(bool(res.get("ok", false)), str(res.get("reason", "")))


# ---------- 指令、推步和重开 ----------

func _do_order(req: Dictionary) -> void:
	var unit: String = str(req.unit)
	if not SQUAD_IDS.has(unit):
		_reply(false, "bad_order")
		return
	var act: Array = req.do
	if act.is_empty() or typeof(act[0]) != TYPE_STRING:
		_reply(false, "bad_order")
		return
	var kind: String = str(act[0])
	var order: Dictionary = {}
	match kind:
		"move":
			# 路点平铺在 "move" 后面。不暂停时首位填当下位置，暂停排队时首位留 null 占位。
			var snap: Dictionary = sim.snapshot()
			var first: Variant = null
			if not bool(snap.paused):
				var pos: Array = snap.squad[unit].pos
				first = [float(pos[0]), float(pos[1])]
			var path: Array = [first]
			for i in range(1, act.size()):
				path.append(_cell_value(act[i]))
			order = {str(req.gait): path}
		"open_door", "unlock":
			if act.size() != 2:
				_reply(false, "bad_order")
				return
			order = {kind: _cell_value(act[1])}
		"revive":
			if act.size() != 2 or typeof(act[1]) != TYPE_STRING:
				_reply(false, "bad_order")
				return
			order = {"revive": str(act[1])}
		"pull_breaker":
			if act.size() != 1:
				_reply(false, "bad_order")
				return
			order = {"pull_breaker": true}
		"toggle_flashlight":
			if act.size() != 1:
				_reply(false, "bad_order")
				return
			order = {"toggle_flashlight": true}
		_:
			_reply(false, "bad_order")
			return
	_reply_from(sim.issue_order(unit, order))


func _do_step(want: Variant) -> void:
	var snap: Dictionary = sim.snapshot()
	if str(snap.result) != "playing":
		_reply(false, "ended")
		return
	if bool(snap.paused):
		_reply(false, "paused")
		return
	# 步数多大都收：剩下的时间里推到分出胜负为止，到了时限自然会停，
	# 再往后的步数不必真去数，所以按“够走到头”的数交下去。
	var room: int = int(snap.remaining_ticks) + 1
	var count: int = room
	if typeof(want) == TYPE_INT:
		count = mini(int(want), room)
	elif float(want) <= float(room):
		count = int(want)
	sim.advance(count)
	_reply(true, "")


func _do_restart() -> void:
	var res: Dictionary = sim.restart()
	# 上一局的结算板子不许盖住下一局，重启后立刻收掉再刷新。
	game.result_panel.open = false
	game.pump(0.0)
	_reply_from(res)


# ---------- 截图 ----------

func _do_shot(name: String) -> void:
	var target: Dictionary = _shot_target(name)
	if not bool(target.ok):
		_reply(false, "bad_order")
		return
	var dir: String = str(target.dir)
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	# 先把画面刷新出来，再等这几帧真画完，最后从 SubViewport 取图。
	game.pump(0.0)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if image == null or image.save_png(str(target.path)) != OK:
		_reply(false, "bad_order")
		return
	_reply(true, "", {"shot": name})


func _valid_name(name: String) -> bool:
	# 只收 ASCII 字母、数字、下划线或连字符再加 .png，路径分隔符、. 和 .. 自然进不来。
	if not name.ends_with(".png") or name.length() <= 4:
		return false
	var stem: String = name.substr(0, name.length() - 4)
	for i in stem.length():
		var code: int = stem.unicode_at(i)
		var digit: bool = code >= 48 and code <= 57
		var upper: bool = code >= 65 and code <= 90
		var lower: bool = code >= 97 and code <= 122
		if not (digit or upper or lower or code == 95 or code == 45):
			return false
	return true


func _shot_target(name: String) -> Dictionary:
	# 文件名只认纯名字；存哪里看 SHOT_DIR，没设就用 /tmp/shots。
	if not _valid_name(name):
		return {"ok": false}
	var base: String = OS.get_environment("SHOT_DIR")
	if base == "":
		base = "/tmp/shots"
	if not base.is_absolute_path():
		base = _cwd().path_join(base)
	var dir: String = _resolve_real(base)
	if dir == "":
		return {"ok": false}
	var path: String = dir.path_join(name)
	# 目标要是现成的符号链接，解出来得还在原地，不许指到别处去。
	var real_path: String = _resolve_real(path)
	if real_path != path:
		return {"ok": false}
	var repo: String = _resolve_real(root_dir)
	if _inside(repo, path) or _inside(repo, real_path):
		return {"ok": false}
	return {"ok": true, "dir": dir, "path": path}


func _cwd() -> String:
	var here: String = OS.get_environment("PWD")
	if here == "" or not here.is_absolute_path():
		return "/"
	return here


func _inside(root: String, path: String) -> bool:
	if root == "":
		return false
	if root == "/":
		return true
	var base: String = root.rstrip("/")
	return path == base or path.begins_with(base + "/")


func _resolve_real(path: String, depth: int = 0) -> String:
	# 一段一段往下走，碰上符号链接就把它的目标摊开重走，得出不带链接的真实路径。
	if depth > 40:
		return path
	var parts: PackedStringArray = path.split("/", false)
	var out: String = ""
	var i: int = 0
	while i < parts.size():
		var name: String = str(parts[i])
		i += 1
		if name == ".":
			continue
		if name == "..":
			out = out.get_base_dir()
			if out == ".":
				out = ""
			continue
		var candidate: String = out + "/" + name
		var link: String = ""
		if _dir != null and _dir.is_link(candidate):
			link = str(_dir.read_link(candidate))
		if link != "":
			var rest: Array = parts.slice(i)
			var joined: String = link
			if not link.is_absolute_path():
				joined = out + "/" + link
			for piece in rest:
				joined = joined + "/" + str(piece)
			return _resolve_real(joined, depth + 1)
		out = candidate
	return out if out != "" else "/"
