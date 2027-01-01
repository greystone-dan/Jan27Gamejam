#!/usr/bin/env bash
# Records a video of a project in the cloud, where Godot draws on the processor and every pixel costs.
#   tools/film.sh [--final] <project folder> <out.mp4> <seconds> [godot args...]
# Default is a draft: 1280x720 with anti-aliasing off, about 3 times faster than --final
# (1920x1080, anti-aliasing as the project has it). Film drafts while you work out the shots,
# and run --final once, for the trailer or anything Daniel will post.
# Frames are 30 a second. Extra args go to Godot, for example: res://film.tscn -- shot=throw
# Running several films at once on one machine does not finish them any sooner.
# For a script that saves its own frames (armlab/reel.gd), turn anti-aliasing off in it instead.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
W=1280 H=720 final=0
if [ "${1:-}" = "--final" ]; then final=1; W=1920 H=1080; shift; fi
[ $# -ge 3 ] || { sed -n '2,10p' "$0"; exit 2; }
G="$("$here/godot.sh")"
project="$(cd "$1" && pwd)"; out="$(realpath -m "$2")"; frames=$(awk "BEGIN{print int($3*30)}"); shift 3
cfg="$project/override.cfg"
[ ! -e "$cfg" ] || { echo "FAILED: $cfg already exists (another film running here?)"; exit 1; }
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp" "$cfg"' EXIT
{
  # Keep the project's 1920x1080 layout and scale it to the window, so menus and text are not cut off.
  printf '[display]\nwindow/size/viewport_width=1920\nwindow/size/viewport_height=1080\nwindow/stretch/mode="canvas_items"\n'
  printf 'window/size/window_width_override=%d\nwindow/size/window_height_override=%d\n' $W $H
  [ $final = 1 ] || printf '[rendering]\nanti_aliasing/quality/msaa_3d=0\n'
} >"$cfg"
"$G" --headless --path "$project" --import >/dev/null 2>&1 || true
code=0
xvfb-run -a -s "-screen 0 2560x1440x24" "$G" --path "$project" --resolution ${W}x$H --audio-driver Dummy \
  --fixed-fps 30 --write-movie "$tmp/film.avi" --quit-after "$frames" "$@" >"$tmp/log" 2>&1 || code=$?
sed -i '/WARNING: Could not set V-Sync mode/,+1d' "$tmp/log"
grep -E -A2 '(SCRIPT ERROR|ERROR):' "$tmp/log" | head -20 || true
if [ $code -ne 0 ] || [ ! -s "$tmp/film.avi" ]; then echo "FAILED (exit $code)"; tail -5 "$tmp/log"; exit 1; fi
ffmpeg -v error -y -i "$tmp/film.avi" -c:v libx264 -crf 20 -pix_fmt yuv420p -c:a aac -b:a 128k -movflags +faststart "$out"
echo "saved $out"
