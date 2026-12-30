#!/usr/bin/env bash
# 跑一个版本的整套考题：每题单独起一次 Godot，各自有时限，卡住就算没过，接着跑下一题。
# 退出码：0 全过；1 有断言没过；3 是超时、没跑到收尾或有脚本报错，跟断言没过分开。
# 时限默认 120 秒，环境变量 TEST_TIMEOUT 可以改。
set -uo pipefail

if [[ $# -ne 1 ]]; then
  echo "用法：bash env/test.sh <版本>" >&2
  exit 2
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)" || exit 2
version="$1"
project="$root/$version"
entry="$root/tests/run.gd"
limit="${TEST_TIMEOUT:-120}"

if [[ ! -f "$project/project.godot" ]]; then
  echo "没有这个版本：$version" >&2
  exit 2
fi

# 每题的输出先落到这一趟的临时目录里，看完再照原样打出去，好分辨是断言没过还是没跑完。
tmp="$(mktemp -d "${TMPDIR:-/tmp}/night-shift-test.XXXXXX")"
if [[ -z "$tmp" || ! -d "$tmp" ]]; then
  echo "建不起临时目录，停。" >&2
  exit 2
fi
cleanup() { rm -rf "$tmp"; }
trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

failed=()
ran=0
hard=0
for file in "$root"/tests/t*.gd; do
  [[ -e "$file" ]] || continue
  ran=$((ran + 1))
  name="$(basename "$file" .gd | tr '[:lower:]' '[:upper:]')"
  out="$tmp/$name.log"
  code=0
  if command -v timeout >/dev/null 2>&1; then
    timeout "$limit" godot --headless --path "$project" --script "$entry" -- "$file" >"$out" 2>&1 || code=$?
  else
    godot --headless --path "$project" --script "$entry" -- "$file" >"$out" 2>&1 || code=$?
  fi
  cat "$out"

  finish="$(grep -E "^${name} \| 实测=失败[0-9]+ 总[0-9]+ 要求=全部通过 \| (过|不过)[[:space:]]*$" "$out" | tail -n1 || true)"
  this_hard=0
  if [[ $code -eq 124 || $code -eq 137 ]]; then
    echo "$name 超过 ${limit} 秒没跑完，算没过"
    this_hard=1
  elif grep -qE '题目没跑到收尾|题目无法载入|题目缺少 check|找不到测试公用文件或规则层' "$out"; then
    echo "$name 没跑到收尾，算没过"
    this_hard=1
  elif grep -qE 'SCRIPT ERROR|中途脚本错误' "$out"; then
    echo "$name 里有脚本报错，算没过"
    this_hard=1
  elif [[ -z "$finish" ]]; then
    echo "$name 没见到收尾那一行，算没过"
    this_hard=1
  elif [[ $code -ne 0 && $code -ne 1 ]]; then
    echo "$name 跑出意外的退出码 $code，算没过"
    this_hard=1
  fi

  if [[ $this_hard -eq 1 ]]; then
    hard=1
    failed+=("$name")
  elif [[ "$finish" == *不过 ]] || [[ $code -ne 0 ]]; then
    failed+=("$name")
  fi
done

if [[ $ran -eq 0 ]]; then
  echo "没有找到任何考题" >&2
  exit 2
fi

if [[ ${#failed[@]} -eq 0 ]]; then
  echo "总失败：[]"
else
  joined=""
  for name in "${failed[@]}"; do
    if [[ -z "$joined" ]]; then
      joined="\"$name\""
    else
      joined="$joined, \"$name\""
    fi
  done
  echo "总失败：[$joined]"
fi

if [[ $hard -ne 0 ]]; then
  exit 3
fi
if [[ ${#failed[@]} -ne 0 ]]; then
  exit 1
fi
exit 0
