#!/usr/bin/env bash
# 文字试玩的重放和判分。
# 记录里只认每行的 input，经 env/play.sh 从头重放一遍，十二条全按重放出来的回话和重放截的图判；
# 收上来的目录只拿来核对，回话或缺字段、不是 JSON、跟重放对不上，图缺了或不是同一画面，都判否。
# 用法：
#   bash env/verify_playtest.sh [输出目录] [工程]          照 playtest/inputs.jsonl 重放再判，默认 evidence/rerun 和 reference
#   bash env/verify_playtest.sh --judge <目录> [工程]      照目录里 run.jsonl 每行的 input 重放再判，工程默认 reference
# 十二条全“是”才退出 0，否则退出 1。单独判的时候不动目录里原有的东西。
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
judge="$root/env/playtest_judge.gd"
inputs="$root/playtest/inputs.jsonl"

tmp="$(mktemp -d "${TMPDIR:-/tmp}/night-shift-verify.XXXXXX")"
if [[ -z "$tmp" || ! -d "$tmp" ]]; then
  echo "建不起临时目录，停。" >&2
  exit 1
fi
cleanup() {
  rm -rf "$tmp"
}
trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

# 数一个文件有几行，文件不在就当零行。
count_lines() {
  if [[ -f "$1" ]]; then
    awk 'END { print NR }' "$1"
  else
    echo 0
  fi
}

replay() {
  # $1 输入文件，$2 工程名，$3 图目录，$4 回话文件
  if ! mkdir -p "$3"; then
    echo "建不起图目录：$3" >&2
    return 1
  fi
  SHOT_DIR="$3" timeout 300 bash "$root/env/play.sh" "$2" < "$1" \
    > "$4" 2> "$tmp/play.err"
  return $?
}

# 十二条结论得齐：C01 到 C12 每条正好一行，每条末尾是单独的“是”。缺一条、多一条、有“不是”都不算。
check_judge_lines() {
  local raw="$1" n code cnt line
  cnt="$(grep -cE '^C[0-9][0-9] ' "$raw" || true)"
  if [[ "$cnt" != "12" ]]; then
    echo "判分结论有 $cnt 行，要 C01 到 C12 每条正好一行。" >&2
    return 1
  fi
  for n in $(seq -w 1 12); do
    code="C$n"
    cnt="$(grep -cE "^${code} " "$raw" || true)"
    if [[ "$cnt" != "1" ]]; then
      echo "$code 的结论有 $cnt 行，要正好一行。" >&2
      return 1
    fi
    line="$(grep -E "^${code} " "$raw" | head -n1)"
    if [[ "$(printf '%s' "$line" | awk '{ print $NF }')" != "是" ]]; then
      echo "$code 的结论末尾不是单独的“是”：$line" >&2
      return 1
    fi
  done
  return 0
}

run_judge() {
  # $1 输入文件，$2 回话文件，$3 重放图目录，$4 待核目录
  local raw="$tmp/judge.out"
  timeout 300 godot --headless --script "$judge" -- \
    --inputs "$1" --replies "$2" --shots "$3" --check "$4" \
    > "$raw" 2> "$tmp/judge.err"
  local rc=$?
  grep -E '^(C[0-9][0-9] |核对：)' "$raw" || true
  if [[ $rc -eq 124 || $rc -eq 137 ]]; then
    echo "判分脚本超时了，不算过。" >&2
    return 1
  fi
  if ! grep -qE '^C[0-9][0-9] ' "$raw"; then
    echo "判分脚本没给出十二条结论（退出 $rc），引擎的输出在这里：" >&2
    cat "$tmp/judge.err" >&2
    return 1
  fi
  if ! check_judge_lines "$raw"; then
    echo "判分结论不齐或有没判“是”的（判分脚本退出 $rc），不算过。" >&2
    return 1
  fi
  if [[ $rc -ne 0 ]]; then
    echo "十二条都打出来了，可判分脚本自己退出 $rc，不算过。" >&2
    return $rc
  fi
  return 0
}

run_extract() {
  # $1 待核目录，$2 抽出来的输入文件
  local raw="$tmp/extract.out"
  timeout 300 godot --headless --script "$judge" -- --extract "$1" "$2" \
    > "$raw" 2> "$tmp/extract.err"
  local rc=$?
  grep -E '^(C[0-9][0-9] |核对：)' "$raw" || true
  if [[ $rc -ne 0 && ! -f "$2" ]]; then
    if ! grep -qE '^C[0-9][0-9] ' "$raw"; then
      cat "$tmp/extract.err" >&2
    fi
    return 1
  fi
  return $rc
}

shots="$tmp/shots"
replies="$tmp/replies.jsonl"

if [[ "${1:-}" == "--judge" ]]; then
  if [[ $# -lt 2 || $# -gt 3 ]]; then
    echo "用法：bash env/verify_playtest.sh --judge <目录> [工程]" >&2
    exit 2
  fi
  dir="${2%/}"
  project="${3:-reference}"
  if [[ -L "$dir" ]]; then
    echo "核对：给的这个目录是个符号链接，不拿它判，也不往里写什么：$dir" >&2
    for code in C01 C02 C03 C04 C05 C06 C07 C08 C09 C10 C11 C12; do
      echo "$code 记录核对没过 否"
    done
    exit 1
  fi
  if [[ ! -d "$dir" ]]; then
    echo "核对：没有这个目录：$dir"
    for code in C01 C02 C03 C04 C05 C06 C07 C08 C09 C10 C11 C12; do
      echo "$code 记录核对没过 否"
    done
    exit 1
  fi
  got="$tmp/inputs.jsonl"
  run_extract "$dir" "$got"
  rc=$?
  if [[ $rc -ne 0 ]]; then
    exit $rc
  fi
  replay "$got" "$project" "$shots" "$replies"
  play_rc=$?
  hard=0
  if [[ $play_rc -ne 0 ]]; then
    echo "重放没跑完（退出 $play_rc），照已有的结果继续判：" >&2
    tail -n 5 "$tmp/play.err" >&2 || true
    hard=1
  fi
  n_in="$(count_lines "$got")"
  n_out="$(count_lines "$replies")"
  if [[ "$n_in" != "$n_out" ]]; then
    echo "核对：发了 $n_in 条、回了 $n_out 条，对不上，不算过。" >&2
    hard=1
  fi
  run_judge "$got" "$replies" "$shots" "$dir"
  jrc=$?
  if [[ $hard -ne 0 ]]; then
    exit 1
  fi
  exit $jrc
fi

outdir="${1:-evidence/rerun}"
project="${2:-reference}"
if [[ -L "$outdir" ]]; then
  echo "输出目录 $outdir 是个符号链接，不往里写，停。" >&2
  exit 1
fi
mkdir -p "$outdir" || exit 2
outdir_abs="$(cd "$outdir" && pwd)"
if [[ "$outdir_abs" == "$root/playtest" ]]; then
  echo "不能把重放结果写进 playtest/ 目录" >&2
  exit 2
fi

replay "$inputs" "$project" "$shots" "$replies"
play_rc=$?
hard=0
if [[ $play_rc -ne 0 ]]; then
  echo "重放没跑完（退出 $play_rc），照已有的结果继续判：" >&2
  tail -n 5 "$tmp/play.err" >&2 || true
  hard=1
fi
n_in="$(count_lines "$inputs")"
n_out="$(count_lines "$replies")"
if [[ "$n_in" != "$n_out" ]]; then
  echo "核对：发了 $n_in 条、回了 $n_out 条，对不上，不算过。" >&2
  hard=1
fi

# 一行请求配一行回话，写进输出目录的 run.jsonl；回话不够就写 null。写不进去就当场停。
if [[ ! -r "$inputs" ]]; then
  echo "读不了输入文件：$inputs，停。" >&2
  exit 1
fi
if ! : > "$outdir_abs/run.jsonl"; then
  echo "写不了 $outdir_abs/run.jsonl，停。" >&2
  exit 1
fi
exec 5< "$inputs"
exec 6< "$replies"
lineno=0
while IFS= read -r inline <&5 || [[ -n "$inline" ]]; do
  lineno=$((lineno + 1))
  outline="null"
  if IFS= read -r got <&6 || [[ -n "$got" ]]; then
    outline="$got"
  fi
  if ! printf '{"input":%s,"output":%s}\n' "$inline" "$outline" >> "$outdir_abs/run.jsonl"; then
    echo "往 $outdir_abs/run.jsonl 写第 $lineno 行没成，停。" >&2
    exit 1
  fi
done
exec 5<&-
exec 6<&-

# 重放截的图按名字搬进输出目录，先清掉上次留下的同名图。搬不成就当场停。
while IFS= read -r shotfile; do
  name="$(basename "$shotfile")"
  if ! rm -f "$outdir_abs/$name"; then
    echo "清不掉输出目录里旧的 $name，停。" >&2
    exit 1
  fi
  if ! cp "$shotfile" "$outdir_abs/$name"; then
    echo "把图 $name 搬进 $outdir_abs 没成，停。" >&2
    exit 1
  fi
done < <(find "$shots" -maxdepth 1 -type f -name '*.png' 2>/dev/null)

run_judge "$inputs" "$replies" "$shots" "$outdir_abs"
jrc=$?
if [[ $hard -ne 0 ]]; then
  exit 1
fi
exit $jrc
