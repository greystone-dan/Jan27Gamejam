#!/usr/bin/env bash
# Checks Godot projects and fails on any error or warning, which Godot's own exit code can miss.
#   tools/check.sh                 every project in this repository
#   tools/check.sh sandbox         just one project folder (any path with a project.godot)
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
G="$("$here/godot.sh")" || exit 1
if [ $# -eq 0 ]; then
  mapfile -t projects < <(find "$here/.." -name project.godot -not -path '*/.godot/*' -printf '%h\n' | sort)
else
  projects=("$@")
fi
failed=0
log="$(mktemp)"; trap 'rm -f "$log"' EXIT
step() { # name, command...
  local name=$1; shift
  timeout 120 "$@" >"$log" 2>&1
  local code=$?
  # Expected when the repository root holds other small projects.
  sed -i '/WARNING: Detected another project.godot/,+1d' "$log"
  if [ $code -ne 0 ] || grep -qE '^ *(SCRIPT |USER |SHADER )?(ERROR|WARNING):' "$log"; then
    echo "FAIL  $name (exit $code$([ $code -eq 124 ] && echo ', timed out'))"
    grep -E -A2 '(ERROR|WARNING):' "$log" | head -30
    failed=1; return 1
  fi
}
for p in "${projects[@]}"; do
  p="$(cd "$p" && pwd)" || exit 1
  echo "== $p"
  step "import" "$G" --headless --path "$p" --import
  step "scripts and scenes" "$G" --headless --path "$p" --script "$here/check/check.gd" && \
    { grep '^CHECKED' "$log" || { echo "FAIL  the checker did not finish"; failed=1; }; }
  step "run main scene for 300 frames" "$G" --headless --path "$p" --quit-after 300
done
[ $failed -eq 0 ] && echo "PASS" || echo "FAILED"
exit $failed
