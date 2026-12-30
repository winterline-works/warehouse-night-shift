#!/usr/bin/env bash
# 自动演示：打开主场景，只靠点按钮和点地图打两局，赢一局、全队倒下一局，
# 各存一张 win.png、lose.png 到指定目录；不给目录就用 /tmp/night-shift-demo。
# 用法：xvfb-run -a bash env/demo.sh [目录]
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="${1:-/tmp/night-shift-demo}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"

timeout 30 godot --audio-driver Dummy --path "$root/reference" --script "$root/env/demo.gd" -- "$out"
