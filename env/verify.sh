#!/usr/bin/env bash
# 一条命令跑完六步复验：建镜像、目录自检、参考实现和三个版本跑题、文字试玩重放。
# 用法：bash env/verify.sh [--baseline] [--first]
#   默认把结果写进 evidence/rerun/；带 --baseline 写进 evidence/baseline/。
#   带 --first 时把 --first 交给 env/check_layout.sh，并在日志结尾写明这是头一遍。
# 每一趟先写进自己新建的临时目录，六步全过了才在目的地旁边备一整套、再整批换进去；
# 换不成就把旧的原样放回去。没过的话原来留着的文件不动，这一趟的日志留在临时目录里，并告诉你在哪儿。
# 哪一步对不上就立刻停下并返回非零。
set -uo pipefail

to_baseline=0
first=0
for arg in "$@"; do
  case "$arg" in
    --baseline) to_baseline=1 ;;
    --first) first=1 ;;
    *) echo "用法：bash env/verify.sh [--baseline] [--first]" >&2; exit 2 ;;
  esac
done

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)" || {
  echo "找不到交付包根目录，停。" >&2
  exit 1
}
cd "$root" || { echo "进不去交付包根目录，停。" >&2; exit 1; }

# ---------- 先问一声 docker 连不连得上 ----------
if ! command -v docker >/dev/null 2>&1; then
  echo "缺少 docker：第 1 步要用它建镜像，第 2 到 5 步要在断网容器里跑。装好 docker 再跑这条命令。" >&2
  exit 1
fi

info_out="$(docker info 2>&1)"
info_rc=$?
if [[ $info_rc -ne 0 ]]; then
  if printf '%s\n' "$info_out" | grep -qi 'permission denied'; then
    echo "docker 没权限：当前账号连不上 docker 的套接字，把账号加到 docker 组或换个有权限的账号再跑。" >&2
  elif printf '%s\n' "$info_out" | grep -qiE 'cannot connect to the docker daemon|is the docker daemon running|connection refused|dial unix.*docker\.sock'; then
    echo "docker 服务没起：连不上 docker 的守护进程，先把服务起起来再跑。" >&2
  else
    echo "docker 用不了（docker info 退出 $info_rc）：" >&2
  fi
  printf '%s\n' "$info_out" | grep -v '^[[:space:]]*$' | head -n 5 | sed 's/^/  /' >&2
  exit 1
fi

# docker --version 自己出错就停，别把报错当成版本号记进日志。
ver_out="$(docker --version 2>&1)"
ver_rc=$?
if [[ $ver_rc -ne 0 || -z "$ver_out" ]]; then
  echo "docker --version 出错（退出 $ver_rc），停：" >&2
  printf '%s\n' "$ver_out" | grep -v '^[[:space:]]*$' | head -n 5 | sed 's/^/  /' >&2
  exit 1
fi
docker_version="$(printf '%s\n' "$ver_out" | head -n1)"

# ---------- 后头要用的变量先摆好，免得收尾时碰上没定义的 ----------
created_out=0
tmp=""
vlog=""
lock_mkdir=""
run_pid=""
current_cidfile=""
cid_seq=0

# ---------- 动手前看清楚要写进去的地方 ----------
if [[ $to_baseline -eq 1 ]]; then
  out="evidence/baseline"
else
  out="evidence/rerun"
fi
dest_names=(
  step6_docker_build.log step6_layout.log step6_reference_test.log
  step6_starter_test.log step6_broken_a_test.log step6_broken_b_test.log
  step6_playtest_replay.log step6_verify.log
  run.jsonl a.png win.png lose.png
)
art_names=(run.jsonl a.png win.png lose.png)

if [[ -L evidence ]]; then
  echo "evidence 是符号链接，不往里写，停。" >&2
  exit 1
fi
if [[ ! -d evidence ]]; then
  echo "没有 evidence 这个目录，停。" >&2
  exit 1
fi
if [[ -L "$out" ]]; then
  echo "$out 是符号链接，不往里写，停。" >&2
  exit 1
fi
if [[ -e "$out" && ! -d "$out" ]]; then
  echo "$out 不是目录，停。" >&2
  exit 1
fi
if [[ ! -d "$out" ]]; then
  if ! mkdir "$out"; then
    echo "建不起目录 $out，停。" >&2
    exit 1
  fi
  created_out=1
fi
root_real="$(cd "$root" && pwd -P)" || { echo "认不出交付包的真实位置，停。" >&2; exit 1; }
out_real="$(cd "$out" && pwd -P)" || { echo "进不去 $out，停。" >&2; exit 1; }
if [[ "$out_real" != "$root_real/$out" ]]; then
  echo "$out 定下来不是这份工程里的真目录（$out_real），停。" >&2
  exit 1
fi
for name in "${dest_names[@]}"; do
  dest="$out/$name"
  if [[ -L "$dest" ]]; then
    echo "$dest 是符号链接，不覆盖，停。" >&2
    exit 1
  fi
  if [[ -e "$dest" && ! -f "$dest" ]]; then
    echo "$dest 不是普通文件，停。" >&2
    exit 1
  fi
done

# ---------- 这一趟的临时目录 ----------
tmp="$(mktemp -d "${TMPDIR:-/tmp}/night-shift-verify.XXXXXX")"
if [[ -z "$tmp" || ! -d "$tmp" ]]; then
  echo "建不起临时目录，停。" >&2
  exit 1
fi
vlog="$tmp/step6_verify.log"
if ! : > "$vlog"; then
  echo "临时目录里写不了日志，停。" >&2
  exit 1
fi

# ---------- 函数 ----------
docker_env=()

# 每一句总日志都得真写进去，写不进去就当场停。
log() {
  if ! printf '%s\n' "$*" >> "$vlog"; then
    echo "总日志写不进去了，停在：“$*”" >&2
    exit 1
  fi
}

# 每起一个容器用一个还没出现过的新名字，不预先建文件：docker 自己会建，建之前文件就在的话它会拒绝并退出 125。
next_cidfile() {
  cid_seq=$((cid_seq + 1))
  current_cidfile="$tmp/cidfile.$cid_seq"
  if [[ -e "$current_cidfile" ]]; then
    echo "这一趟的容器编号文件名 $current_cidfile 已经在了，停。" >&2
    return 1
  fi
  return 0
}

# 读当前那个容器的编号，还没起或没写下来就是空。
current_cid() {
  if [[ -n "$current_cidfile" && -s "$current_cidfile" ]]; then
    head -n1 "$current_cidfile" 2>/dev/null
  fi
}

# 只收自己起的那一个容器和还在跑的 docker run，别的容器、镜像、缓存一概不碰。
# 删不掉就把编号说清楚，返回 1。
drop_container() {
  local cid out rc=0
  if [[ -n "$run_pid" ]]; then
    kill -TERM "$run_pid" 2>/dev/null
    wait "$run_pid" 2>/dev/null
    run_pid=""
  fi
  cid="$(current_cid)"
  if [[ -n "$cid" ]]; then
    out="$(docker rm -f "$cid" 2>&1)"
    if [[ $? -ne 0 ]]; then
      echo "自己起的容器删不掉，编号是 $cid：$out" >&2
      rc=1
    fi
  fi
  if [[ -n "$current_cidfile" ]]; then
    rm -f "$current_cidfile" 2>/dev/null || true
  fi
  current_cidfile=""
  return $rc
}

# 每步跑完收容器；删不掉不算过。
remove_container() {
  if ! drop_container; then
    leave "自己起的容器删不掉（编号见上面），结果不能算过"
  fi
}

# 停下：把原因写进日志、打到终端，自己起的容器收掉，这一趟的日志留在临时目录。
# $1 是给终端的那句实情，不说就按“原来留着的文件一个字没动”。
leave() {
  local why="${1:-原来留着的文件一个字没动}"
  log "停下：$why"
  if [[ $created_out -eq 1 && -n "$out" && -d "$out" ]]; then
    rmdir "$out" 2>/dev/null || true
  fi
  echo "没跑完：$why。这一趟的日志还在临时目录里：$tmp" >&2
  exit 1
}

# 收尾：放开锁，收掉自己起的容器。这里不退出，也不写总日志，免得又转回来。
on_exit() {
  if [[ -n "$lock_mkdir" ]]; then
    rmdir "$lock_mkdir" 2>/dev/null || true
  fi
  drop_container || true
}

trap on_exit EXIT
interrupted() {
  local code="$1"
  trap '' TERM INT
  drop_container || true
  # 这一趟自己新建的空目录收掉，原来就有的不动。
  if [[ $created_out -eq 1 && -n "$out" && -d "$out" ]]; then
    rmdir "$out" 2>/dev/null || true
  fi
  log "被信号打断，没跑完，原来留着的文件没动。"
  echo "被信号打断，没跑完，原来留着的文件没动。这一趟的日志在 $tmp" >&2
  exit "$code"
}
trap 'interrupted 143' TERM
trap 'interrupted 130' INT

# ---------- 同一份工程同时只许跑一趟 ----------
# 锁拿到手以后，后头不管停在哪一步，退出时都会在 on_exit 里放开。
if command -v flock >/dev/null 2>&1; then
  exec 9< "$root/evidence"
  if ! flock -n 9; then
    echo "这份工程已经有一趟复验在跑，等它跑完再来。" >&2
    exit 1
  fi
else
  lock_dir="${TMPDIR:-/tmp}/night-shift-verify-lock-$(printf '%s' "$root_real" | cksum | cut -d' ' -f1)"
  if ! mkdir "$lock_dir" 2>/dev/null; then
    echo "这份工程已经有一趟复验在跑，等它跑完再来。" >&2
    exit 1
  fi
  lock_mkdir="$lock_dir"
fi

# 在断网容器里跑一段命令：不挂任何目录，标准输出和标准错误直接落进日志；
# 容器编号写进这一趟新建的那个编号文件，后面要搬东西或收尾都靠它，认的是这一趟建出来的镜像编号。
run_in_container() {
  local logfile="$1" cmd="$2"
  if ! next_cidfile; then
    leave "挪不出新的容器编号文件名"
  fi
  if [[ ${#docker_env[@]} -gt 0 ]]; then
    docker run --cidfile "$current_cidfile" --network none "${docker_env[@]}" "$image_id" bash -c "$cmd" \
      >"$logfile" 2>&1 &
  else
    docker run --cidfile "$current_cidfile" --network none "$image_id" bash -c "$cmd" \
      >"$logfile" 2>&1 &
  fi
  run_pid=$!
  wait "$run_pid"
  local rc=$?
  run_pid=""
  return $rc
}

# ---------- 总日志的开头：系统、处理器、内存、docker 版本 ----------
os_name=""
if [[ -r /etc/os-release ]]; then
  os_name="$( . /etc/os-release 2>/dev/null; printf '%s' "${PRETTY_NAME:-}" )"
fi
if [[ -z "$os_name" ]]; then
  os_name="$(uname -srm 2>/dev/null || echo 未知系统)"
fi
cpu_model="$(grep -m1 'model name' /proc/cpuinfo 2>/dev/null | sed 's/^[^:]*:[[:space:]]*//' || true)"
if [[ -z "$cpu_model" ]]; then
  cpu_model="未知处理器"
fi
cpu_num="$(nproc 2>/dev/null || echo '?')"
memory=""
if [[ -r /proc/meminfo ]]; then
  mem_kb="$(awk '/^MemTotal:/ { print $2 }' /proc/meminfo 2>/dev/null || true)"
  if [[ -n "$mem_kb" ]]; then
    memory="$(awk -v kb="$mem_kb" 'BEGIN { printf "%.1f GiB", kb / 1048576 }')"
  fi
fi
if [[ -z "$memory" ]]; then
  memory="未知内存"
fi
log "《仓库夜班》第六步复验"
log "系统：$os_name"
log "处理器：$cpu_model，共 $cpu_num 核"
log "内存：$memory"
log "docker 版本：$docker_version"

# 只挑最要紧的几行报错打给人看。
show_lines() {
  local picked
  picked="$(grep -iE 'error|failed|denied|resolve|timed out|unable|not found|cannot|出错' "$1" 2>/dev/null | tail -n 12 || true)"
  if [[ -z "$picked" ]]; then
    picked="$(tail -n 8 "$1" 2>/dev/null || true)"
  fi
  printf '%s\n' "$picked" | sed 's/^/  /' >&2
}

# ---------- 第 1 步：在宿主机建镜像 ----------
log "第 1 步命令：docker build -f env/Dockerfile -t night-shift ."
docker build -f env/Dockerfile -t night-shift . >"$tmp/step6_docker_build.log" 2>&1 &
run_pid=$!
wait "$run_pid"
rc1=$?
run_pid=""
log "第 1 步退出码：$rc1"
if [[ $rc1 -ne 0 ]]; then
  if grep -qiE 'temporary failure resolving|could not resolve host|connection timed out|network is unreachable|failed to fetch|unable to locate package|i/o timeout' "$tmp/step6_docker_build.log"; then
    log "停在第 1 步：构建时下不动依赖或引擎（网络问题），退出码 $rc1"
    echo "第 1 步没通过：构建时下不动依赖或引擎（网络问题）。最要紧的几行：" >&2
  else
    log "停在第 1 步：镜像没建成，退出码 $rc1"
    echo "第 1 步没通过：镜像没建成（退出码 $rc1）。最要紧的几行：" >&2
  fi
  show_lines "$tmp/step6_docker_build.log"
  echo "完整构建日志在这一趟的临时目录里：$tmp/step6_docker_build.log" >&2
  leave
fi

log "取镜像编号命令：docker image inspect -f {{.Id}} night-shift"
image_out="$(docker image inspect -f '{{.Id}}' night-shift 2>&1)"
rc=$?
image_id="$(printf '%s\n' "$image_out" | head -n1)"
log "取镜像编号退出码：$rc"
if [[ $rc -ne 0 || -z "$image_id" ]]; then
  log "停在第 1 步：建完镜像拿不到这一回的镜像编号（退出 $rc）"
  echo "第 1 步没通过：建完镜像拿不到这一回的镜像编号（退出 $rc）：" >&2
  printf '%s\n' "$image_out" | head -n 5 | sed 's/^/  /' >&2
  leave
fi
log "镜像编号：$image_id"

log "查引擎版本命令：docker run --network none $image_id godot --version"
run_in_container "$tmp/godot_version.txt" "godot --version"
rc=$?
remove_container
godot_ver="$(head -n1 "$tmp/godot_version.txt" 2>/dev/null || true)"
log "查引擎版本退出码：$rc"
if [[ $rc -ne 0 || -z "$godot_ver" ]]; then
  log "停在第 1 步：在镜像里查引擎版本没起来，退出码 $rc"
  echo "第 1 步没通过：在镜像里查引擎版本没起来（退出码 $rc）。输出：" >&2
  tail -n 5 "$tmp/godot_version.txt" 2>/dev/null | sed 's/^/  /' >&2
  leave
fi
case "$godot_ver" in
  4.8.stable*|4.8-stable*) ;;
  *)
    log "停在第 1 步：容器里的引擎版本是 $godot_ver，不是 4.8-stable"
    echo "第 1 步没通过：容器里的引擎版本是 $godot_ver，不是 4.8-stable。" >&2
    leave ;;
esac
log "引擎版本：$godot_ver"

# ---------- 第 2 步：目录自检 ----------
layout_cmd="bash env/check_layout.sh"
if [[ $first -eq 1 ]]; then
  layout_cmd="$layout_cmd --first"
fi
log "第 2 步命令：docker run --network none $image_id bash -c '$layout_cmd'"
run_in_container "$tmp/step6_layout.log" "$layout_cmd"
rc2=$?
remove_container
log "第 2 步退出码：$rc2"
if [[ $rc2 -ne 0 ]]; then
  log "停在第 2 步：目录自检退出码 $rc2"
  echo "第 2 步没通过：目录自检退出码 $rc2。最要紧的几行：" >&2
  show_lines "$tmp/step6_layout.log"
  echo "完整日志在这一趟的临时目录里：$tmp/step6_layout.log" >&2
  leave
fi
last_line="$(grep -v '^[[:space:]]*$' "$tmp/step6_layout.log" | tail -n1 || true)"
if [[ "$last_line" != "全部通过" ]]; then
  log "停在第 2 步：目录自检的日志里没见到最后那句“全部通过”"
  echo "第 2 步没通过：目录自检的日志里没见到最后那句“全部通过”，最后一行是：$last_line" >&2
  leave
fi

# 把“总失败：[...]”那行拆成排好序的编号串，空的就是没有失败。
# 只认两种写法：“总失败：[]” 和 “总失败：["T01", "T04"]”，别的（多打逗号、编号里夹空格、重复）都不算。
parse_total_line() {
  local line="$1" re ids x seen=""
  re='^总失败：\["T0[1-8]"(, "T0[1-8]")*\]$'
  if [[ "$line" == "总失败：[]" ]]; then
    printf ''
    return 0
  fi
  if [[ ! "$line" =~ $re ]]; then
    echo "“总失败”那行写法不规矩：$line" >&2
    return 1
  fi
  ids="$(printf '%s' "$line" | sed -e 's/^总失败：\[//' -e 's/\]$//' -e 's/"//g' -e 's/,[[:space:]]*/ /g')"
  local -a arr=()
  read -r -a arr <<< "$ids"
  for x in "${arr[@]}"; do
    case " $seen " in
      *" $x "*) echo "“总失败”里 $x 写了不止一遍" >&2; return 1 ;;
    esac
    seen="$seen $x"
  done
  printf '%s' "$(printf '%s\n' "${arr[@]}" | LC_ALL=C sort | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
  return 0
}

# 核对一份跑题日志：八道题每道正好一行收尾、“总失败”正好一行且写法规矩，两边对得上。
# 每道题还要看总数大于零，失败数跟“过”“不过”对得上。
# 通过时把排好序的失败编号打到标准输出（没有就空），返回 0；对不上就说明哪里不对，返回 1。
check_test_log() {
  local file="$1"
  if [[ ! -f "$file" ]]; then
    echo "跑题日志不见了：$file" >&2
    return 1
  fi
  local pattern='实测=失败[0-9]+ 总[0-9]+ 要求=全部通过 \| (过|不过)[[:space:]]*$'
  local total
  total="$(grep -cE "^T[0-9][0-9] \| ${pattern}" "$file" || true)"
  if [[ "$total" != "8" ]]; then
    echo "八道题的收尾行一共有 $total 行，要正好八行" >&2
    return 1
  fi
  local n code cnt line fails tot verdict verdict_ids=""
  for n in 1 2 3 4 5 6 7 8; do
    code="T0$n"
    cnt="$(grep -cE "^${code} \| ${pattern}" "$file" || true)"
    if [[ "$cnt" != "1" ]]; then
      echo "$code 的收尾行有 $cnt 行，要正好一行" >&2
      return 1
    fi
    line="$(grep -E "^${code} \| ${pattern}" "$file" | head -n1)"
    fails="$(printf '%s' "$line" | sed -n 's/^[^|]*| 实测=失败\([0-9][0-9]*\) .*$/\1/p')"
    tot="$(printf '%s' "$line" | sed -n 's/^[^|]*| 实测=失败[0-9][0-9]* 总\([0-9][0-9]*\) .*$/\1/p')"
    verdict="$(printf '%s' "$line" | awk -F'|' '{ gsub(/^[[:space:]]+|[[:space:]]+$/, "", $3); print $3 }')"
    if [[ -z "$fails" || -z "$tot" || -z "$verdict" ]]; then
      echo "$code 的收尾行读不出失败数、总数或结论：$line" >&2
      return 1
    fi
    if [[ "$tot" -le 0 ]]; then
      echo "$code 的断言总数是 $tot，得大于零" >&2
      return 1
    fi
    if [[ "$fails" -eq 0 && "$verdict" != "过" ]]; then
      echo "$code 失败数是 0，结论却写着“$verdict”" >&2
      return 1
    fi
    if [[ "$fails" -gt 0 && "$verdict" != "不过" ]]; then
      echo "$code 失败数是 $fails，结论却写着“$verdict”" >&2
      return 1
    fi
    if [[ "$verdict" == "不过" ]]; then
      verdict_ids="$verdict_ids $code"
    fi
  done
  local line_cnt
  line_cnt="$(grep -cE '^总失败：' "$file" || true)"
  if [[ "$line_cnt" != "1" ]]; then
    echo "“总失败”有 $line_cnt 行，要正好一行" >&2
    return 1
  fi
  line="$(grep -E '^总失败：' "$file" | head -n1)"
  local ids
  ids="$(parse_total_line "$line")"
  if [[ $? -ne 0 ]]; then
    return 1
  fi
  verdict_ids="$(printf '%s\n' $verdict_ids | sed '/^$/d' | LC_ALL=C sort | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
  if [[ "$ids" != "$verdict_ids" ]]; then
    echo "“总失败”写的是 [$ids]，各题收尾写的是 [$verdict_ids]，两边对不上" >&2
    return 1
  fi
  printf '%s' "$ids"
  return 0
}

# ---------- 第 3 步：参考实现跑题 ----------
test_timeout="${TEST_TIMEOUT:-120}"
log "第 3 步命令：docker run --network none -e TEST_TIMEOUT=$test_timeout $image_id bash -c 'bash env/test.sh reference'"
docker_env=(-e "TEST_TIMEOUT=$test_timeout")
run_in_container "$tmp/step6_reference_test.log" "bash env/test.sh reference"
rc3=$?
remove_container
docker_env=()
log "第 3 步退出码：$rc3"
if [[ $rc3 -ne 0 ]]; then
  log "停在第 3 步：参考实现跑题退出码 $rc3，要的是 0"
  echo "第 3 步没通过：参考实现跑题退出码 $rc3，要的是 0。最后几行：" >&2
  tail -n 8 "$tmp/step6_reference_test.log" 2>/dev/null | sed 's/^/  /' >&2
  leave
fi
ids3="$(check_test_log "$tmp/step6_reference_test.log")"
if [[ $? -ne 0 ]]; then
  log "停在第 3 步：参考实现的跑题日志收尾行或“总失败”对不上"
  echo "第 3 步没通过：跑题日志的收尾行或“总失败”对不上，日志：$tmp/step6_reference_test.log" >&2
  leave
fi
if [[ -n "$ids3" ]]; then
  log "停在第 3 步：参考实现的失败编号不是空的：[$ids3]"
  echo "第 3 步没通过：参考实现的失败编号不是空的：[$ids3]" >&2
  leave
fi

# ---------- 第 4 步：三个版本跑题 ----------
check_variant() {
  local name="$1" logfile="$2" expect="$3"
  log "第 4 步命令：docker run --network none -e TEST_TIMEOUT=$test_timeout $image_id bash -c 'bash env/test.sh $name'"
  docker_env=(-e "TEST_TIMEOUT=$test_timeout")
  run_in_container "$logfile" "bash env/test.sh $name"
  local rc=$?
  remove_container
  docker_env=()
  log "第 4 步（$name）退出码：$rc"
  if [[ $rc -eq 3 ]]; then
    log "停在第 4 步：$name 退出 3（超时、没跑到收尾或有脚本报错），不算答对"
    echo "第 4 步没通过：$name 退出 3，是超时、没跑完或有脚本报错，不算答对。" >&2
    leave
  fi
  if [[ $rc -ne 1 ]]; then
    log "停在第 4 步：$name 退出码是 $rc，对照版只认退出 1"
    echo "第 4 步没通过：$name 退出码是 $rc，对照版只认退出 1。" >&2
    leave
  fi
  local got
  got="$(check_test_log "$logfile")"
  if [[ $? -ne 0 ]]; then
    log "停在第 4 步：$name 的跑题日志收尾行或“总失败”对不上"
    echo "第 4 步没通过：$name 的跑题日志收尾行或“总失败”对不上。" >&2
    leave
  fi
  local want
  want="$(printf '%s' "$expect" | tr ',' '\n' | LC_ALL=C sort | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
  if [[ "$got" != "$want" ]]; then
    log "停在第 4 步：$name 的失败编号是 [$got]，要求 [$want]"
    echo "第 4 步没通过：$name 的失败编号不对，实测 [$got]，要求 [$want]。" >&2
    leave
  fi
}
check_variant "starter" "$tmp/step6_starter_test.log" "T01,T02,T03,T04"
check_variant "broken_a" "$tmp/step6_broken_a_test.log" "T01"
check_variant "broken_b" "$tmp/step6_broken_b_test.log" "T04"

# ---------- 第 5 步：文字试玩重放，四件产物用 docker cp 拿出来 ----------
artdir="$tmp/artifacts"
if ! mkdir "$artdir"; then
  echo "建不起临时目录里的产物目录，停。" >&2
  exit 1
fi
log "第 5 步命令：docker run --network none $image_id bash -c 'bash env/verify_playtest.sh .verify-out'"
run_in_container "$tmp/step6_playtest_replay.log" "bash env/verify_playtest.sh .verify-out"
rc5=$?
cid="$(current_cid)"
cp_rc=""
if [[ $rc5 -eq 0 ]]; then
  if [[ -z "$cid" ]]; then
    log "停在第 5 步：没拿到这一趟容器的编号，取不出四件产物"
    echo "第 5 步没通过：没拿到这一趟容器的编号，取不出四件产物。" >&2
    leave
  fi
  log "第 5 步取产物命令：docker cp $cid:/work/.verify-out/. <这一趟临时目录的产物目录>"
  docker cp "$cid:/work/.verify-out/." "$artdir" >"$tmp/cp.log" 2>&1
  cp_rc=$?
  log "第 5 步取产物退出码：$cp_rc"
fi
remove_container
log "第 5 步退出码：$rc5"
if [[ $rc5 -ne 0 ]]; then
  log "停在第 5 步：文字试玩重放退出码 $rc5"
  echo "第 5 步没通过：文字试玩重放退出码 $rc5，日志：$tmp/step6_playtest_replay.log" >&2
  tail -n 8 "$tmp/step6_playtest_replay.log" 2>/dev/null | sed 's/^/  /' >&2
  leave
fi
if [[ "$cp_rc" != "0" ]]; then
  log "停在第 5 步：从容器里取四件产物没成（docker cp 退出 $cp_rc）"
  echo "第 5 步没通过：从容器里取四件产物没成（docker cp 退出 $cp_rc）：" >&2
  tail -n 5 "$tmp/cp.log" 2>/dev/null | sed 's/^/  /' >&2
  leave
fi

c_count="$(grep -cE '^C[0-9][0-9] ' "$tmp/step6_playtest_replay.log" || true)"
if [[ "$c_count" != "12" ]]; then
  log "停在第 5 步：试玩判分的结论有 $c_count 行，要正好十二行"
  echo "第 5 步没通过：试玩判分的结论有 $c_count 行，要 C01 到 C12 每条正好一行。" >&2
  leave
fi
for n in $(seq -w 1 12); do
  code="C$n"
  cnt="$(grep -cE "^${code} " "$tmp/step6_playtest_replay.log" || true)"
  if [[ "$cnt" != "1" ]]; then
    log "停在第 5 步：$code 的结论有 $cnt 行，要正好一行"
    echo "第 5 步没通过：$code 的结论有 $cnt 行，要正好一行。" >&2
    leave
  fi
  line="$(grep -E "^${code} " "$tmp/step6_playtest_replay.log" | head -n1)"
  if [[ "$(printf '%s' "$line" | awk '{ print $NF }')" != "是" ]]; then
    log "停在第 5 步：$code 的结论末尾不是单独的“是”"
    echo "第 5 步没通过：$code 的结论末尾不是单独的“是”：$line" >&2
    leave
  fi
done
for f in "${art_names[@]}"; do
  if [[ ! -s "$artdir/$f" ]]; then
    log "停在第 5 步：取出来的四件里缺非空的 $f"
    echo "第 5 步没通过：取出来的四件里缺非空的 $f。" >&2
    leave
  fi
done

# ---------- 六步都过了，才在目的地旁边备一整套，再整批换进去 ----------
log "第 6 步：六步全部通过，准备把这一趟的结果换进 $out"
if [[ $first -eq 1 ]]; then
  log "这是头一遍收日志（--first）：目录自检跳过了基线相关的几处，还没全查。"
fi

# 这十二件每一件从哪儿拿：四件产物在 docker cp 搬回来的目录里，八个日志在这一趟的临时目录里。
source_of() {
  case "$1" in
    run.jsonl|a.png|win.png|lose.png) printf '%s' "$artdir/$1" ;;
    *) printf '%s' "$tmp/$1" ;;
  esac
}

# 暂存目录开在目的地旁边，跟目的地同一块盘，换的时候只在本盘上挪，不半截跨盘。
stage_dir="$(mktemp -d "$out/.stage.XXXXXX")"
if [[ -z "$stage_dir" || ! -d "$stage_dir" ]]; then
  echo "建不起目的地旁边的暂存目录，停。" >&2
  leave "建不起目的地旁边的暂存目录"
fi
for name in "${dest_names[@]}"; do
  src="$(source_of "$name")"
  if [[ ! -s "$src" ]]; then
    log "停在第 6 步：要换进去的 $name 没准备好"
    echo "第 6 步没通过：要换进去的 $name 没准备好。" >&2
    rm -rf "$stage_dir"
    leave
  fi
  if ! cp -- "$src" "$stage_dir/$name"; then
    log "停在第 6 步：把 $name 备进暂存目录没成"
    echo "第 6 步没通过：把 $name 备进暂存目录没成。" >&2
    rm -rf "$stage_dir"
    leave
  fi
  if [[ ! -s "$stage_dir/$name" ]]; then
    log "停在第 6 步：$name 备进暂存目录以后是空的"
    echo "第 6 步没通过：$name 备进暂存目录以后是空的。" >&2
    rm -rf "$stage_dir"
    leave
  fi
done

log "第 6 步：十二件都在暂存目录里备齐了，开始整批换进 $out"

# 一整套都齐了才动手换：旧的先挪进暂存目录里的 .old，新的再挪到位。
old_dir="$stage_dir/.old"
if ! mkdir "$old_dir"; then
  echo "建不起暂存目录里的备份处，停。" >&2
  rm -rf "$stage_dir"
  leave "建不起暂存目录里的备份处"
fi
swapped=()
swap_rc=0
for name in "${dest_names[@]}"; do
  swapped+=("$name")
  if [[ -e "$out/$name" ]]; then
    if ! mv -f -- "$out/$name" "$old_dir/$name"; then
      swap_rc=1
      break
    fi
  fi
  if ! mv -f -- "$stage_dir/$name" "$out/$name"; then
    swap_rc=1
    break
  fi
done

if [[ $swap_rc -ne 0 ]]; then
  restore_rc=0
  for name in "${swapped[@]}"; do
    if [[ -e "$stage_dir/$name" ]]; then
      # 这一件的新文件还没换进去，把旧的放回原位就行。
      if [[ -e "$old_dir/$name" ]]; then
        mv -f -- "$old_dir/$name" "$out/$name" || restore_rc=1
      fi
    else
      # 这一件已经换进去了，先撤掉新的，再把旧的放回原位。
      rm -f -- "$out/$name" || restore_rc=1
      if [[ -e "$old_dir/$name" ]]; then
        mv -f -- "$old_dir/$name" "$out/$name" || restore_rc=1
      fi
    fi
  done
  if [[ $restore_rc -eq 0 ]]; then
    log "停在第 6 步：把 $name 换进 $out 没成，$out 已经恢复成换之前的样子"
    echo "第 6 步没通过：把 $name 换进 $out 没成，$out 已经恢复成换之前的样子。" >&2
    rm -rf "$stage_dir"
    leave "把结果换进 $out 没成，$out 已经恢复成换之前的样子"
  fi
  log "停在第 6 步：把 $name 换进 $out 没成，旧的也没能全放回去，$out 里半新半旧"
  echo "第 6 步没通过：把 $name 换进 $out 没成，旧的也没能全放回去。$out 里现在半新半旧，别当结果用。" >&2
  echo "这一趟备齐的一整套还留在 $stage_dir 里。" >&2
  exit 1
fi

# 收尾这两句只能在换完以后写；写进目的地那份日志里，写不进去就说清，不当全过。
tail_note="第 6 步：十二件都换进 $out 了"
if ! printf '%s\n' "$tail_note" >> "$out/step6_verify.log"; then
  echo "结果已经换进 $out，可收尾那几句没写进 $out/step6_verify.log，停。" >&2
  exit 1
fi
rm -rf "$stage_dir"
rm -rf "$tmp"
echo "六步全部通过，结果在 $out"
if [[ $first -eq 1 ]]; then
  echo "这是头一遍收日志（--first）：目录自检跳过了基线相关的几处，还没全查。"
fi
exit 0
