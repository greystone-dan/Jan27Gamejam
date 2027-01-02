#!/usr/bin/env bash
# Puts the rope-only test room together in a folder: the demo at the commit in riglab/BASE,
# plus the room's own files. The robot, cable, throw and melee are the demo's.
#   riglab/build.sh <output folder>        then: godot --path <output folder>
set -euo pipefail
kit="$(cd "$(dirname "$0")" && pwd)"
out="$(realpath -m "${1:?output folder}")"
base="$(tr -d '[:space:]' < "$kit/BASE")"
cd "$kit/.."
git cat-file -e "$base^{commit}" 2>/dev/null || git fetch --depth 1 origin "$base"
mkdir -p "$out"
git archive "$base" | tar -x -C "$out"
cp -r "$kit/game/." "$out/"
python3 "$kit/patch.py" "$out"
