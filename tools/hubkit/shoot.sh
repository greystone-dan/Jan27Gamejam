#!/usr/bin/env bash
# Runs photos.gd with the full renderer on a virtual display (software Vulkan if there is no card).
#   tools/hubkit/shoot.sh out=/tmp/x [only=hatch,hub]
here="$(cd "$(dirname "$0")" && pwd)"
[ -f /opt/lavapipe/lvp_icd.json ] && export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json VK_DRIVER_FILES=/opt/lavapipe/lvp_icd.json
timeout "${LIMIT:-900}" xvfb-run -a -s "-screen 0 1920x1080x24" "$("$here/../godot.sh")" --path "$here/../.." \
  --rendering-method "${METHOD:-forward_plus}" --audio-driver Dummy --resolution "${RES:-1920x1080}" --fixed-fps 30 \
  --script "tools/hubkit/${SCRIPT:-photos}.gd" -- "$@" 2>&1 | grep -E -A3 "ERROR|WARNING|^saved" | grep -v -E "V-Sync|vsync" | head -60
