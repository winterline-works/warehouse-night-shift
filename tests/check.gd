extends RefCounted

# 所有考题共用的输出和断言。总数由入口统一统计。

class ScriptErrorWatch extends Logger:
	# 只数脚本自身的运行错误；这类错误会中断当前函数却不影响外层继续跑。
	var count: int = 0

	func _log_error(function: String, file: String, line: int, code: String,
			rationale: String, editor_notify: bool, error_type: int,
			script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			count += 1


var failures: int = 0
var total: int = 0
var _watch: ScriptErrorWatch = null
var _finished: bool = false


func _init() -> void:
	_watch = ScriptErrorWatch.new()
	OS.add_logger(_watch)


func begin() -> void:
	# 入口在每道题开始前清一次账。
	_finished = false
	_watch.count = 0


func did_finish() -> bool:
	return _finished


func take_errors() -> int:
	var n: int = _watch.count
	_watch.count = 0
	return n


func check(label: String, actual: Variant, expected: Variant) -> bool:
	var ok: bool = _same(actual, expected)
	_format_line(label, actual, expected)
	if not ok:
		failures += 1
	total += 1
	return ok


func truth(label: String, actual: Variant) -> bool:
	return check(label, bool(actual), true)


func section(title: String) -> void:
	print("-- %s --" % title)


func finish(title: String) -> int:
	_finished = true
	var script_errors: int = take_errors()
	if script_errors > 0:
		print("-- 中途脚本错误 %d 处，算没过 --" % script_errors)
		failures += script_errors
	var verdict := "过" if failures == 0 else "不过"
	print("%s | 实测=失败%d 总%d 要求=全部通过 | %s" % [title, failures, total, verdict])
	# 这一题的账结清，下一题从零开始记，免得前一题的失败拖累后一题。
	var failed := failures
	failures = 0
	total = 0
	return failed


func _same(a: Variant, b: Variant) -> bool:
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _same(a[i], b[i]):
				return false
		return true
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for key in a.keys():
			if not b.has(key) or not _same(a[key], b[key]):
				return false
		return true
	if a is float and b is float:
		# 只有两边都是浮点数（位置这类量）才给 0.0001 的容差。
		return absf(a - b) <= 0.0001
	return a == b


func _format_line(label: String, actual: Variant, expected: Variant) -> void:
	# 过与不过都照这一行打印，判定在 check() 里累计。
	print("%s 实测=%s 要求=%s" % [label, _show(actual), _show(expected)])


func _show(value: Variant) -> String:
	if value is Array:
		var parts: PackedStringArray = []
		for item in value:
			parts.append(_show(item))
		return "[" + ", ".join(parts) + "]"
	if value is Dictionary:
		var parts: PackedStringArray = []
		for key in value.keys():
			parts.append("%s:%s" % [key, _show(value[key])])
		return "{" + ", ".join(parts) + "}"
	if value == null:
		return "null"
	if value is bool:
		return "true" if value else "false"
	return str(value)
