#!/usr/bin/env bash
# Pictures (or a film) of the human enemy lab:  tools/humans/stills.sh <folder> [--film]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
G="$("$here/../godot.sh")"
p="$here/../../humanlab"
mode=--stills; res=1600x900
if [ "${2:-}" = "--film" ]; then mode=--film; res=1280x720; fi
"$G" --headless --path "$p" --import >/dev/null 2>&1 || true
xvfb-run -a -s "-screen 0 1600x1000x24" "$G" --path "$p" --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 \
  --resolution $res -- $mode "$(realpath -m "$1")" 2>&1 | grep -v -E 'V-Sync|set_window_vsync|display_server'
