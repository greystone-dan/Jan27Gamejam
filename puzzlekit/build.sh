#!/usr/bin/env bash
# Puts the puzzle sandbox together in a folder: the demo at the commit in puzzlekit/BASE,
# plus the sandbox's own files. The robot, cable and throw are the demo's, unchanged.
#   puzzlekit/build.sh <output folder>        then: godot --path <output folder>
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
