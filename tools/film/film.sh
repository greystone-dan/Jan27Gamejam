#!/usr/bin/env bash
# The same in the cloud, far slower (about 0.8 s a frame): film.sh <film script> <out.avi|.ogv> <shots> [width height]
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; game="$(cd "$here/../.." && pwd)"; G="$("$game/tools/godot.sh")"
script=$1 out="$(realpath -m "$2")" shots=$3 W_=${4:-640} H_=${5:-360}; mkdir -p "$(dirname "$out")"
[ ! -e "$game/override.cfg" ] || { echo "override.cfg exists: another film is running here?"; exit 1; }
trap 'rm -f "$game/override.cfg"' EXIT
printf '[display]\nwindow/size/viewport_width=1920\nwindow/size/viewport_height=1080\nwindow/stretch/mode="canvas_items"\nwindow/size/window_width_override=%d\nwindow/size/window_height_override=%d\n[editor]\nmovie_writer/video_quality=0.9\n[rendering]\nanti_aliasing/quality/msaa_3d=0\n' $W_ $H_ > "$game/override.cfg"
W=$shots timeout -s KILL 1500 xvfb-run -a -s "-screen 0 2560x1440x24" "$G" --path "$game" --resolution ${W_}x$H_ ${VERB:-} --audio-driver Dummy --fixed-fps 30 --write-movie "$out" --script "$script" > "$out.log" 2>&1
echo "exit $?"; grep -a -A3 "ERROR\|^[0-9]* frames" "$out.log" | head -12
