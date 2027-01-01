#!/usr/bin/env bash
# Runs a project on a virtual display, optionally presses keys, and saves a screenshot.
#   tools/shot.sh [project folder] [out.png] [steps]
# Steps are comma separated, done in order. At 60 frames a second:
#   wait:60          do nothing for 60 frames
#   d:30             hold the D key for 30 frames (key names as Godot spells them: Space, Shift, V)
#   d+w:30           hold two at once
#   mouse@900,300:10 point at that spot and hold the left button for 10 frames
#   shot:/tmp/a.png  save an extra screenshot here
# Example: tools/shot.sh . /tmp/game.png wait:30,d:60,mouse@900,300:20
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
G="$("$here/godot.sh")"
project="$(cd "${1:-$here/..}" && pwd)"
out="$(realpath -m "${2:-/tmp/shot.png}")"
rm -f "$out"
"$G" --headless --path "$project" --import >/dev/null 2>&1 || true
log="$(mktemp)"; trap 'rm -f "$log"' EXIT
code=0
timeout 400 xvfb-run -a "$G" --path "$project" --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 \
  --script "$here/check/shot.gd" -- "$out" "${3:-wait:30}" >"$log" 2>&1 || code=$?
sed -i '/WARNING: Could not set V-Sync mode/,+1d' "$log"  # only happens on the virtual display
grep -E -A2 '(ERROR|WARNING):' "$log" | head -20 || true
if [ $code -ne 0 ] || [ ! -s "$out" ]; then echo "FAILED (exit $code)"; tail -5 "$log"; exit 1; fi
echo "saved $out"
