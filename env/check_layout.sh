#!/usr/bin/env bash
# 交付包自检：必交清单、追踪表、来源表、留档、数据文件和禁词。
# 用法：bash env/check_layout.sh [--first]
# 带 --first 时放过第六步那八个还没生成的日志，以及 evidence/baseline/ 和来源表的对照
# （头一遍留档还没补进表）；已经有的十件留档照查，别的也照常严查。
set -uo pipefail

first=0
for arg in "$@"; do
  case "$arg" in
    --first) first=1 ;;
    *) echo "用法：bash env/check_layout.sh [--first]" >&2; exit 2 ;;
  esac
done

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)" || exit 2
cd "$root" || { echo "进不去交付包目录" >&2; exit 2; }

errors=0
fail() { echo "出错：$*"; errors=$((errors + 1)); }
pass() { echo "通过：$*"; }

# JSON 要用一份临时 GDScript 来查，放进这次自己的临时目录，收尾删掉。
tmp="$(mktemp -d "${TMPDIR:-/tmp}/night-shift-layout.XXXXXX")"
if [[ -z "$tmp" || ! -d "$tmp" ]]; then
  echo "建不起临时目录，停。" >&2
  exit 2
fi
cleanup() { rm -rf "$tmp"; }
trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

# 交付包里该查的普通文件：跳过 git 记录、重跑留档，以及引擎自己生成的缓存和 .uid/.import。
list_files() {
  find . \
    \( -path ./.git -o -path ./evidence/rerun -o -name .godot \) -prune \
    -o -type f -print \
    | sed 's|^\./||' \
    | grep -v -E '\.(uid|import)$' \
    | LC_ALL=C sort
}

# 文件里有能读的正文才算有内容，只剩空格换行也算空。
has_text() {
  [[ -f "$1" && -r "$1" ]] && grep -q '[^[:space:]]' -- "$1" 2>/dev/null
}

# 一张真 PNG：头八个字节固定，中间紧跟 IHDR 块，末尾是 IEND 块，还得够大。
# 只截开头几个字节、或者半截没写完的，都过不了。
is_png() {
  local f="$1" size
  [[ -f "$f" && -r "$f" ]] || return 1
  size="$(wc -c < "$f" 2>/dev/null)" || return 1
  [[ "$size" -ge 100 ]] || return 1
  [[ "$(head -c 8 -- "$f" 2>/dev/null | od -An -tx1 | tr -d ' \n')" == "89504e470d0a1a0a" ]] || return 1
  [[ "$(tail -c +13 -- "$f" 2>/dev/null | head -c 4)" == "IHDR" ]] || return 1
  [[ "$(tail -c 12 -- "$f" 2>/dev/null | od -An -tx1 | tr -d ' \n')" == "0000000049454e44ae426082" ]] || return 1
}

# ---------- 1. 必交文件和目录 ----------
echo "== 1. 必交文件和目录"
before=$errors
for d in starter reference broken_a broken_b env tests playtest ai_trace evidence; do
  [[ -d "$d" && ! -L "$d" ]] || fail "缺少目录：$d"
done

# 必交清单自己列，不从来源表推：来源表把一条登记和文件一块删掉也认得出来。
required=(
  .dockerignore .gitignore
  REQUIREMENTS.md TRACE.md SOURCES.md CHANGELOG.md README.md LICENSE.md
  licenses/Godot.txt
  ai_trace/step1.md ai_trace/step2.md ai_trace/step3.md ai_trace/step4.md
  ai_trace/step5.md ai_trace/step5b.md ai_trace/step6.md
  tests/README.md tests/run.gd tests/check.gd
  tests/t01.gd tests/t02.gd tests/t03.gd tests/t04.gd
  tests/t05.gd tests/t06.gd tests/t07.gd tests/t08.gd
  playtest/PLAN.md playtest/feedback.md playtest/inputs.jsonl
  playtest/rubric.json playtest/run.jsonl
  playtest/a.png playtest/win.png playtest/lose.png
  env/Dockerfile env/check_layout.sh env/demo.gd env/demo.sh env/play.sh
  env/playtest_judge.gd env/playtest_pixels.gd env/shot.gd env/shot.sh
  env/smoke.gd env/test.sh env/text_main.gd env/ui_check.gd env/verify.sh
  env/verify_playtest.sh
)
sim_parts=(constants inspect_chase order_queue sim sound)
ui_parts=(audio audio_synth avatar brush buttons cards cast_art field figure game
  glow help_panel help_toggle icons look look_art look_panels modal orders paint
  pathfind result_panel room_map route_draw sound_toggle squad_art toast top_sign
  vision warehouse warehouse_fixtures warehouse_pipes words)
for v in starter reference broken_a broken_b; do
  required+=("$v/project.godot" "$v/main.tscn")
  for f in "${sim_parts[@]}"; do required+=("$v/sim/$f.gd"); done
  for f in "${ui_parts[@]}"; do required+=("$v/ui/$f.gd"); done
done
for f in "${required[@]}"; do
  if [[ ! -e "$f" ]]; then fail "缺少必交文件：$f"; continue; fi
  if [[ -L "$f" || ! -f "$f" ]]; then fail "必交文件不是普通文件：$f"; continue; fi
  if [[ ! -r "$f" ]]; then fail "必交文件读不了：$f"; continue; fi
  case "$f" in
    *.png) is_png "$f" || fail "必交图片不是完整的 PNG：$f"; continue ;;
  esac
  has_text "$f" || fail "必交文件是空的：$f"
done

# 许可证不是看几个字就算数：MIT 正文得在，授权那两句也得在。
if [[ -f LICENSE.md && -r LICENSE.md ]]; then
  grep -q 'MIT' LICENSE.md || fail "LICENSE.md 里没有 MIT 许可证"
  for phrase in 'Permission is hereby granted, free of charge' \
      'THE SOFTWARE IS PROVIDED "AS IS"' 'WITHOUT WARRANTY OF ANY KIND' \
      'Copyright'; do
    grep -qF -- "$phrase" LICENSE.md || fail "LICENSE.md 里缺 MIT 许可证正文这句：$phrase"
  done
  grep -q '不允许' LICENSE.md && fail "LICENSE.md 里的授权被改成不允许"
  grep -q '允许用于模型训练与评测' LICENSE.md || fail "LICENSE.md 里没有允许用于模型训练与评测这句话"
  grep -q '允许改写加工' LICENSE.md || fail "LICENSE.md 里没有允许改写加工这句话"
fi

# 目录里不许混进链接。
while IFS= read -r link; do
  [[ -n "$link" ]] && fail "目录里混进了链接：$link"
done < <(find . -path ./.git -prune -o -type l -print | sed 's|^\./||' | LC_ALL=C sort)

[[ $errors -eq $before ]] && pass "必交文件和目录齐全"

# ---------- 2. 追踪表与编号 ----------
echo "== 2. 追踪表与编号"
before=$errors
if [[ -f TRACE.md && -r TRACE.md ]]; then
  # R01 到 R24、T01 到 T08、C01 到 C12 各正好一行；引到的编号都得真有；
  # 每条的问题、达标条件、证据都不许空着。
  while IFS= read -r msg; do
    [[ -n "$msg" ]] && fail "$msg"
  done < <(LC_ALL=C awk -F'|' '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function note(msg) { print msg }
    BEGIN {
      for (i = 1; i <= 24; i++) want[sprintf("R%02d", i)] = 1
      for (i = 1; i <= 8; i++) want[sprintf("T%02d", i)] = 1
      for (i = 1; i <= 12; i++) want[sprintf("C%02d", i)] = 1
    }
    {
      n = split($0, tok, /[^A-Za-z0-9_]+/)
      for (i = 1; i <= n; i++) {
        t = tok[i]
        if (t ~ /^[RTC][0-9]+$/ && !(t in want) && !(t in told)) {
          told[t] = 1
          note("TRACE.md 引了不存在的编号：" t)
        }
      }
      if ($0 !~ /^\|/) next
      # 上一行的格子不能留着给这一行用，先清干净，少写的栏才会是空的。
      delete f
      code = trim($2)
      if (!(code in want)) next
      rows[code]++
      for (i = 2; i <= NF; i++) f[i] = trim($i)
      if (code ~ /^R/) {
        if (f[4] !~ /T[0-9][0-9]/ && f[5] !~ /C[0-9][0-9]/) note("TRACE.md 的 " code " 没有对应的 T 或 C")
        if (f[4] == "") note("TRACE.md 的 " code " 缺测试")
        if (f[5] == "") note("TRACE.md 的 " code " 缺试玩")
        if (f[6] == "") note("TRACE.md 的 " code " 缺达标条件")
        if (f[7] == "") note("TRACE.md 的 " code " 缺证据")
      } else if (code ~ /^C/) {
        if (f[3] == "") note("TRACE.md 的 " code " 缺问题")
        if (f[4] == "") note("TRACE.md 的 " code " 缺达标条件")
        if (f[5] == "") note("TRACE.md 的 " code " 缺证据")
      } else {
        if (f[3] == "") note("TRACE.md 的 " code " 缺必须观察到的结果")
        if (f[4] == "") note("TRACE.md 的 " code " 缺证据")
      }
    }
    END {
      for (code in want) {
        if (!(code in rows)) note("TRACE.md 缺少 " code " 这一行")
        else if (rows[code] > 1) note("TRACE.md 的 " code " 写了 " rows[code] " 行，应该只有一行")
      }
    }
  ' TRACE.md)
else
  fail "缺少 TRACE.md 或读不了"
fi
[[ $errors -eq $before ]] && pass "R01 到 R24、T01 到 T08、C01 到 C12 各一行且对得上"

# ---------- 3. 来源表 ----------
echo "== 3. 来源表"
before=$errors
if [[ -f SOURCES.md && -r SOURCES.md ]]; then
  if grep -q '不允许用于模型训练与评测' SOURCES.md; then
    fail "SOURCES.md 的授权被改成不允许用于模型训练与评测"
  elif ! grep -q '允许用于模型训练与评测' SOURCES.md; then
    fail "SOURCES.md 缺允许用于模型训练与评测的授权声明"
  fi
  if grep -q '不允许改写加工' SOURCES.md; then
    fail "SOURCES.md 的授权被改成不允许改写加工"
  elif ! grep -q '允许改写加工' SOURCES.md; then
    fail "SOURCES.md 缺允许改写加工的授权声明"
  fi
  grep -q '游戏本体' SOURCES.md || fail "SOURCES.md 缺游戏本体第三方那一栏"
  grep -q '测试与截图环境' SOURCES.md || fail "SOURCES.md 缺测试与截图环境第三方那一栏"
  for w in "Godot 4.8-stable" "Debian" "Xvfb" "Mesa" "字体"; do
    grep -qF -- "$w" SOURCES.md || fail "SOURCES.md 第三方说明里没有：$w"
  done

  # 每一行：路径一格用反引号括起来，后三栏不空，同一个文件不写两行，路径不往上跳也不写绝对路径。
  declare -A listed=()
  while IFS= read -r out; do
    case "$out" in
      ERR\ *) fail "${out#ERR }" ;;
      P\ *)
        p="${out#P }"
        listed["$p"]=1
        # 头一遍的时候留档还没补进来源表，指向它们的登记先放过。
        if [[ $first -eq 1 && "$p" == evidence/baseline/* ]]; then
          continue
        fi
        [[ -f "$p" ]] || fail "来源表这一行在目录里找不到：$p"
        ;;
    esac
  done < <(LC_ALL=C awk -F'|' '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function note(msg) { print "ERR " msg }
    /^\|/ {
      c2 = trim($2)
      if (c2 == "路径" || c2 ~ /^-+$/) next
      if (c2 !~ /^`[^`]+`$/) { note("SOURCES.md 这一行的路径没用反引号括起来：" c2); next }
      p = substr(c2, 2, length(c2) - 2)
      if (p ~ /^\//) note("SOURCES.md 的路径不能是绝对路径：" p)
      else if (p ~ /(^|\/)\.\.(\/|$)/) note("SOURCES.md 的路径不能往上跳（带 ..）：" p)
      if (p in seen) note("SOURCES.md 里同一个文件写了两行：" p)
      seen[p] = 1
      if (trim($3) == "" || trim($4) == "" || trim($5) == "") note("SOURCES.md 的 " p " 后三栏有空着的")
      print "P " p
    }
  ' SOURCES.md)

  # 目录里的文件都得在来源表里。头一遍（--first）留档还没补进来源表，那一块先放过；
  # 不带 --first 就得一件不差，少登记或多出一件没登记的都点名。
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    if [[ $first -eq 1 && "$f" == evidence/baseline/* ]]; then
      continue
    fi
    [[ -n "${listed[$f]:-}" ]] || fail "来源表漏了文件：$f"
  done < <(list_files)
else
  fail "缺少 SOURCES.md 或读不了"
fi
[[ $errors -eq $before ]] && pass "来源表双向对得上"

# ---------- 4. 留档 ----------
echo "== 4. 证据文件"
before=$errors
fixed_ev=(step2_smoke.log step3_reference_test.log step4_starter_test.log
  step4_broken_a_test.log step4_broken_b_test.log step5_playtest_replay.log
  run.jsonl a.png win.png lose.png)
step6_ev=(step6_docker_build.log step6_layout.log step6_reference_test.log
  step6_starter_test.log step6_broken_a_test.log step6_broken_b_test.log
  step6_playtest_replay.log step6_verify.log)

declare -A ev_seen=()
check_ev() {
  local name="$1" f
  [[ -n "${ev_seen[$name]:-}" ]] && return
  ev_seen["$name"]=1
  f="evidence/baseline/$name"
  if [[ ! -e "$f" ]]; then fail "证据文件缺失：$f"; return; fi
  if [[ -L "$f" || ! -f "$f" ]]; then fail "证据文件不是普通文件：$f"; return; fi
  if [[ ! -r "$f" ]]; then fail "证据文件读不了：$f"; return; fi
  case "$name" in
    *.png) is_png "$f" || fail "证据图片不是完整的 PNG：$f" ;;
    *) has_text "$f" || fail "证据文件是空的：$f" ;;
  esac
}

for name in "${fixed_ev[@]}"; do check_ev "$name"; done
if [[ $first -eq 1 ]]; then
  for name in "${step6_ev[@]}"; do ev_seen["$name"]=1; done
  echo "  带 --first：第六步那八个还没生成的日志先放过，已经有的十件照查"
else
  for name in "${step6_ev[@]}"; do check_ev "$name"; done
fi

# TRACE.md 里点到的留档名，带不带反引号都算，写错了也得拦下来。
if [[ -f TRACE.md && -r TRACE.md ]]; then
  while IFS= read -r name; do
    [[ -z "$name" ]] && continue
    check_ev "$name"
  done < <(grep -oE '[A-Za-z0-9_]+\.(log|jsonl|png)' TRACE.md | sed 's|.*/||' | LC_ALL=C sort -u)
fi
[[ $errors -eq $before ]] && pass "证据文件齐全且非空"

# ---------- 5. 数据文件 ----------
echo "== 5. 数据文件"
before=$errors
# 四份都得送进去查，文件缺了前头会点名，这里不再自己跳过。
json_specs=("rubric|playtest/rubric.json" "lines|playtest/inputs.jsonl"
  "record|playtest/run.jsonl" "record|evidence/baseline/run.jsonl")
if ! command -v godot >/dev/null 2>&1; then
  fail "没有 godot，查不了 JSON"
else
  cat > "$tmp/json_check.gd" <<'GD'
extends SceneTree

# 查数据文件。每项参数写成「种类|路径」：
# rubric 是十二个观察项，每项都得有编号和几栏实打实的内容；
# lines 是一行一条指令，每行得是个非空对象；
# record 是试玩记录，每行同时有发的和回的，两头都得是非空对象。

func _initialize() -> void:
	var bad: int = 0
	for spec in OS.get_cmdline_user_args():
		var cut: int = spec.find("|")
		if cut < 0:
			continue
		var msg: String = _check(spec.substr(0, cut), spec.substr(cut + 1))
		if msg == "":
			print("好了：" + spec.substr(cut + 1))
		else:
			bad += 1
			print("坏了：" + spec.substr(cut + 1) + "：" + msg)
	quit(0)


func _check(kind: String, path: String) -> String:
	if not FileAccess.file_exists(path):
		return "文件不在"
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "读不了"
	var text: String = f.get_as_text()
	f.close()
	if kind == "rubric":
		return _check_rubric(text)
	return _check_lines(kind, text)


func _check_rubric(text: String) -> String:
	var doc := JSON.new()
	if doc.parse(text) != OK:
		return "第 %d 行解析不了：%s" % [doc.get_error_line(), doc.get_error_message()]
	if typeof(doc.data) != TYPE_ARRAY:
		return "整份不是数组"
	var rows: Array = doc.data
	if rows.size() != 12:
		return "应该有十二个观察项，这里是 %d 个" % rows.size()
	var seen: Dictionary = {}
	for i in rows.size():
		if typeof(rows[i]) != TYPE_DICTIONARY:
			return "第 %d 项不是对象" % (i + 1)
		var row: Dictionary = rows[i]
		for key in ["编号", "问题", "判定条件", "对应需求", "证据"]:
			if not row.has(key):
				return "第 %d 项少了%s" % [i + 1, key]
		var code: String = str(row["编号"])
		if not code.begins_with("C") or code.length() != 3:
			return "第 %d 项的编号不成样：%s" % [i + 1, code]
		if seen.has(code):
			return "编号 %s 写了两遍" % code
		seen[code] = 1
		for key in ["问题", "判定条件"]:
			if typeof(row[key]) != TYPE_STRING or str(row[key]).strip_edges() == "":
				return "%s 的%s是空的" % [code, key]
		for key in ["对应需求", "证据"]:
			var arr = row[key]
			if typeof(arr) != TYPE_ARRAY or arr.is_empty():
				return "%s 的%s是空的" % [code, key]
			for v in arr:
				if typeof(v) != TYPE_STRING or str(v).strip_edges() == "":
					return "%s 的%s里有空的或不是文字" % [code, key]
	for i in range(1, 13):
		var want: String = "C%02d" % i
		if not seen.has(want):
			return "缺了 %s 这一项" % want
	return ""


func _check_lines(kind: String, text: String) -> String:
	var lines: Array = text.split("\n")
	if lines.size() > 0 and str(lines[lines.size() - 1]) == "":
		lines.remove_at(lines.size() - 1)
	if lines.is_empty():
		return "一行都没有"
	for i in lines.size():
		var line: String = str(lines[i])
		if line.strip_edges() == "":
			return "第 %d 行是空的" % (i + 1)
		var one := JSON.new()
		if one.parse(line) != OK:
			return "第 %d 行不是 JSON：%s" % [i + 1, one.get_error_message()]
		if typeof(one.data) != TYPE_DICTIONARY:
			return "第 %d 行不是对象" % (i + 1)
		var rec: Dictionary = one.data
		if rec.is_empty():
			return "第 %d 行是个空对象" % (i + 1)
		if kind != "record":
			continue
		for key in ["input", "output"]:
			if not rec.has(key):
				return "第 %d 行少了 %s" % [i + 1, key]
			if typeof(rec[key]) != TYPE_DICTIONARY:
				return "第 %d 行的 %s 不是对象" % [i + 1, key]
			var part: Dictionary = rec[key]
			if part.is_empty():
				return "第 %d 行的 %s 是空的" % [i + 1, key]
	return ""
GD
  out="$(cd "$root" && XDG_CACHE_HOME="$tmp/xdg-cache" XDG_DATA_HOME="$tmp/xdg-data" \
    timeout 30 godot --headless --script "$tmp/json_check.gd" -- "${json_specs[@]}" 2>"$tmp/json_err.txt")"
  rc=$?
  saw=0
  while IFS= read -r line; do
    case "$line" in
      好了：*) saw=$((saw + 1)) ;;
      坏了：*) saw=$((saw + 1)); fail "数据文件 ${line#坏了：}" ;;
    esac
  done <<< "$out"
  if [[ $rc -ne 0 ]]; then
    # 引擎自己退出不是 0（超时是 124），它回的那几条都不算数，得当场点名。
    fail "查 JSON 的引擎自己退出 $rc，这一节没查完"
    head -n 5 -- "$tmp/json_err.txt" 2>/dev/null | sed 's/^/  引擎说：/' >&2
  elif [[ $saw -ne ${#json_specs[@]} ]]; then
    fail "JSON 检查没跑完，只回了 $saw 条，应该有 ${#json_specs[@]} 条"
  fi
fi
[[ $errors -eq $before ]] && pass "rubric、输入和试玩记录都读得通，内容也齐"

# ---------- 6. 禁词与敏感信息 ----------
echo "== 6. 禁词与敏感信息"
before=$errors
scan_files=()
while IFS= read -r f; do
  [[ -z "$f" ]] && continue
  case "$f" in *.png) continue ;; esac
  # 读不了的文件不能当“没有敏感信息”放过，当场报出来。
  if [[ ! -r "$f" ]]; then fail "这个文件读不了，查不了里头有没有敏感信息：$f"; continue; fi
  scan_files+=("$f")
done < <(list_files)

if [[ ${#scan_files[@]} -gt 0 ]]; then
  # 禁词、人名和本机路径都在脚本里拆成几节拼起来，免得脚本自己被自己扫出来；脚本本身也在扫描范围里。
  LC_ALL=C awk '
    BEGIN {
      nb = 0
      nb++; badw[nb] = "规" "格"
      nb++; badw[nb] = "口" "径"
      nb++; badw[nb] = "任" "务" "单"
      nb++; badw[nb] = "第" "几" "份"
      nb++; badw[nb] = "张" "三"
      nb++; badw[nb] = "李" "四"
      nb++; badw[nb] = "王" "五"
      nb++; badw[nb] = "小" "明"
      nb++; badw[nb] = "/" "home" "/"
      nb++; badw[nb] = "/" "Users" "/"
      nb++; badw[nb] = "/" "root" "/"
      nb++; badw[nb] = "/" "mnt" "/"
      nb++; badw[nb] = "/" "media" "/"
      nb++; badw[nb] = "C" ":" "\\" "Users"
      # 英文人名按整词认，Bobbing 这种词不算。
      nn = 0
      nn++; names[nn] = "A" "lice"; namere[nn] = "[^A-Za-z0-9_]" names[nn] "[^A-Za-z0-9_]"
      nn++; names[nn] = "Bo" "b"; namere[nn] = "[^A-Za-z0-9_]" names[nn] "[^A-Za-z0-9_]"
      pkhead = "-----" "BEGIN" " PRIVATE" " KEY-----"
    }
    function report(what, label) {
      key = FILENAME "\t" what "\t" label
      if (key in done) return
      done[key] = 1
      print "ERR " what "（" label "）在 " FILENAME " 第 " ln " 行里"
    }
    function scan(line,   i, padded, m, pos) {
      for (i = 1; i <= nb; i++)
        if (index(line, badw[i]) > 0) report("不该出现的内容", badw[i])
      padded = " " line " "
      for (i = 1; i <= nn; i++)
        if (padded ~ namere[i]) report("不该出现的人名", names[i])
      if (match(line, /[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+[.][A-Za-z][A-Za-z]+/))
        report("敏感信息", "邮箱")
      if (match(line, /:\/\/[^[:space:]\/]+@/))
        report("敏感信息", "网址里的用户名")
      if (index(line, pkhead) > 0)
        report("敏感信息", "私钥")
      if (match(line, /[A-Za-z]:[\\]/))
        report("敏感信息", "Windows 本机路径")
      if (match(line, /[s]k-[A-Za-z0-9_-]+/) && RLENGTH >= 19) report("敏感信息", "sk- 开头的密钥")
      if (match(line, /gh[p]_[A-Za-z0-9]+/) && RLENGTH >= 24) report("敏感信息", "GitHub 令牌")
      if (match(line, /github_[p]at_[A-Za-z0-9_]+/) && RLENGTH >= 31) report("敏感信息", "GitHub 令牌")
      if (match(line, /[A]KIA[0-9A-Z]+/) && RLENGTH >= 20) report("敏感信息", "AWS 密钥")
      if (match(line, /[A]Iza[0-9A-Za-z_-]+/) && RLENGTH >= 39) report("敏感信息", "Google 密钥")
      if (match(line, /xox[baprs]-[A-Za-z0-9-]+/) && RLENGTH >= 11) report("敏感信息", "Slack 令牌")
      if (match(line, /ey[J][A-Za-z0-9_-]+[.][A-Za-z0-9_-]+/) && RLENGTH >= 20) report("敏感信息", "网页令牌")
      if (match(line, /[Bb]earer[[:space:]]+[A-Za-z0-9._-]+/) && RLENGTH >= 23) report("敏感信息", "请求头里的令牌")
      # 查询参数里的值够长就算钥匙，纯字母也一样；?key=left 这样的平常参数不算。
      # 只报在哪儿，不把那串值印出来。
      pos = 1
      while (match(substr(line, pos), /[?&](api[_-]?key|apikey|access[_-]?token|auth[_-]?token|token|key|secret|password|passwd|pwd|signature|credential|auth)=[A-Za-z0-9._~-]+/)) {
        m = substr(line, pos + RSTART - 1, RLENGTH)
        pos = pos + RSTART + RLENGTH - 1
        sub(/^[?&][^=]*=/, "", m)
        if (length(m) >= 16) { report("敏感信息", "查询参数里的钥匙"); break }
      }
    }
    { ln = FNR; scan($0) }
  ' "${scan_files[@]}" > "$tmp/scan.out"
  rc=$?
  while IFS= read -r line; do
    case "$line" in
      ERR\ *) fail "${line#ERR }" ;;
    esac
  done < "$tmp/scan.out"
  [[ $rc -eq 0 ]] || fail "禁词扫描没跑成（退出 $rc）"
fi
[[ $errors -eq $before ]] && pass "没有禁词、人名、邮箱、本机路径和密钥"

echo
if [[ $errors -eq 0 ]]; then
  echo "全部通过"
  exit 0
fi
echo "共 $errors 处问题"
exit 1
