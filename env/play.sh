#!/usr/bin/env bash
# 文字试玩入口：一次启动 Godot，从标准输入逐行收 JSON，每行回一行单行 JSON 到标准输出，
# 读到输入结束才退出。默认开 reference，后头跟一个工程目录名就开那一份。
# 回话走一份专用文件由这里搬到标准输出，引擎自己的标准输出和标准错误全转到标准错误，
# 所以标准输出里只有协议回话。没有显示器时自动套 xvfb-run 并默认用软件渲染。
# 标准输入按原始字节整段抄进请求文件，夹着的空字节也照抄，合不合 JSON 由入口那边判。
# 抄输入那段和引擎各自放进单独的一组进程：停这一局时只收自己这一组，旁边开着的那局不受影响。
set -uo pipefail

# 被当成后台活起的 bash 会带着"忽略 INT"的处置进来，那样 INT 的收尾装不上。
# 先借 env 把 TERM 和 INT 都恢复成默认，再原样重跑自己一次，进程号不变。
if [[ -z "${NIGHT_SHIFT_PLAY_REEXEC:-}" ]]; then
  if env --default-signal=INT,TERM true 2>/dev/null; then
    self="${BASH_SOURCE[0]}"
    if [[ "$self" != /* ]]; then
      self="$PWD/$self"
    fi
    NIGHT_SHIFT_PLAY_REEXEC=1 exec env --default-signal=INT,TERM bash "$self" "$@"
  fi
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version="${1:-reference}"
project="$root/$version"

if [[ ! -f "$project/project.godot" ]]; then
  echo "没有这个工程：$version" >&2
  exit 2
fi

tmp="$(mktemp -d "${TMPDIR:-/tmp}/night-shift-play.XXXXXX")"
if [[ -z "$tmp" || ! -d "$tmp" ]]; then
  echo "建不起临时目录，停。" >&2
  exit 1
fi
# 虚拟屏幕自己也要在临时目录里开一个放钥匙的小目录，指到这一趟的目录里，
# 收尾时连它一块删，收得再急也不会在 /tmp 里剩东西。
export TMPDIR="$tmp"
feeder=""
engine=""
req=""
resp=""
closed=""

# 把一组进程收干净：先整组 TERM，等它自己退，等不到再整组 KILL。
stop_group() {
  local leader="$1" i
  kill -TERM -- "-$leader" 2>/dev/null
  kill -TERM "$leader" 2>/dev/null
  for ((i = 0; i < 30; i++)); do
    kill -0 -- "-$leader" 2>/dev/null || kill -0 "$leader" 2>/dev/null || break
    sleep 0.05
  done
  kill -KILL -- "-$leader" 2>/dev/null
  kill -KILL "$leader" 2>/dev/null
}

# 自己起的活自己收：抄输入的、引擎那一组，还有临时目录。
cleanup() {
  trap '' TERM INT
  if [[ -n "$feeder" ]]; then
    stop_group "$feeder"
    wait "$feeder" 2>/dev/null
    feeder=""
  fi
  if [[ -n "$engine" ]]; then
    stop_group "$engine"
    wait "$engine" 2>/dev/null
    engine=""
  fi
  if [[ -n "$tmp" ]]; then
    rm -rf "$tmp"
    tmp=""
  fi
}
trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

req="$tmp/requests"
resp="$tmp/responses"
closed="$tmp/input_closed"
if ! : > "$req" || ! : > "$resp"; then
  echo "临时目录里写不了文件，停。" >&2
  exit 1
fi

# 后台的活默认会被塞成空的标准输入，先把标准输入另存一份，再明确交给抄行的那一段。
exec 4<&0

# 按原始字节把标准输入抄进请求文件，来多少写多少，夹着的空字节不丢；
# 读到输入结束再留个结束标记，最后一行没有换行也由这标记告诉入口该收尾了。
setsid bash -c 'cat > "$1" <&4; : > "$2"' night-shift-feed "$req" "$closed" <&4 &
feeder=$!

godot_cmd=(godot --quiet --audio-driver Dummy --path "$project"
  --script "$root/env/text_main.gd" -- "$root" "$req" "$resp" "$closed")
if [[ -z "${DISPLAY:-}" ]]; then
  # 没有显示器：套虚拟显示，渲染默认走软件，不用调用方自己包。
  export LIBGL_ALWAYS_SOFTWARE="${LIBGL_ALWAYS_SOFTWARE:-1}"
  export GALLIUM_DRIVER="${GALLIUM_DRIVER:-llvmpipe}"
  godot_cmd=(xvfb-run -a "${godot_cmd[@]}")
fi

# 引擎自己一组：它起的虚拟屏幕也在这组里，停的时候一并收掉；也不从标准输入拿东西。
setsid "${godot_cmd[@]}" </dev/null 1>&2 &
engine=$!

# 把响应文件里新出现的整行搬到标准输出；引擎退出且文件读空了就收工。
exec 3< "$resp"
while true; do
  if IFS= read -r line <&3; then
    printf '%s\n' "$line"
    continue
  fi
  if ! kill -0 "$engine" 2>/dev/null; then
    if IFS= read -r line <&3; then
      printf '%s\n' "$line"
      continue
    fi
    break
  fi
  sleep 0.003
done

wait "$engine"
code=$?
# 引擎和它那一组已经退干净了，别再让收尾去碰它们。
engine=""
exit "$code"
