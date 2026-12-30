extends SceneTree

# 共用入口：脚本位置从启动参数取，规则文件仍从当前版本的 res:// 读取。
# 只给一个具体的题文件时，只跑那一题；给的是本入口就按文件名顺序跑整个 tests 目录。

func _init() -> void:
	var script_path := ""
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		script_path = args[0]
	else:
		script_path = get_script().resource_path
	var tests_dir := script_path.get_base_dir()
	var common_script = load(tests_dir.path_join("check.gd"))
	var sim_script = load("res://sim/sim.gd")
	if common_script == null or sim_script == null:
		printerr("找不到测试公用文件或规则层")
		quit(2)
		return
	var common = common_script.new()
	var failed: Array[String] = []
	var files: Array[String] = _test_files(script_path)
	for path in files:
		common.begin()
		var test_script = load(path)
		if test_script == null:
			printerr("题目无法载入：%s" % path.get_file())
			failed.append(path.get_file())
			continue
		var test = test_script.new(sim_script, common)
		if not test.has_method("check"):
			printerr("题目缺少 check()：%s" % path.get_file())
			failed.append(path.get_file())
			continue
		var count: int = int(test.call("check"))
		if not common.did_finish():
			# check() 自己中途断了，不算通过。
			common.take_errors()
			printerr("题目没跑到收尾，算没过：%s" % path.get_file())
			failed.append(path.get_file().get_basename().to_upper())
			continue
		if count != 0:
			failed.append(path.get_file().get_basename().to_upper())
	if _is_test_file_name(script_path.get_file()):
		# 只跑一题时，那题自己的一行结论就够了，总数交给 env/test.sh 汇总。
		quit(1 if not failed.is_empty() else 0)
		return
	print("总失败：", failed)
	quit(1 if not failed.is_empty() else 0)


func _test_files(script_path: String) -> Array[String]:
	var out: Array[String] = []
	if _is_test_file_name(script_path.get_file()):
		# 传进来的是某一题，就只跑这一题，卡不卡死由外面给的时限管。
		return [script_path]
	var tests_dir := script_path.get_base_dir()
	for file in DirAccess.get_files_at(tests_dir):
		if _is_test_file_name(file):
			out.append(tests_dir.path_join(file))
	out.sort()
	return out


func _is_test_file_name(file: String) -> bool:
	return file.begins_with("t") and file.ends_with(".gd") \
		and file.substr(1, 1).is_valid_int()
