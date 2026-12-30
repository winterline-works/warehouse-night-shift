#!/usr/bin/env bash
# 截图：打开主场景，画几帧，存开场板子、开局、暂停排路线、五种敌人状态、赢和输六张 PNG 就退出。
# 后五张都是关掉开场板子以后拍的；赢和输两张是摆到差一步再走一步结算出来的。
# 用法：xvfb-run -a bash env/shot.sh <目录>
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "用法：bash env/shot.sh <目录>" >&2
  exit 2
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="$1"
mkdir -p "$out"
out="$(cd "$out" && pwd)"

timeout 30 godot --audio-driver Dummy --path "$root/reference" --script "$root/env/shot.gd" -- "$out"
