#!/usr/bin/env bash
# Prints the path of a Godot 4.8 binary, downloading it on Linux if needed.
set -euo pipefail
V=4.8-stable
if [ -n "${GODOT:-}" ]; then echo "$GODOT"; exit; fi
if command -v godot >/dev/null && godot --version 2>/dev/null | grep -q '^4\.8'; then command -v godot; exit; fi
dir="$HOME/.cache/godot-$V"; bin="$dir/Godot_v${V}_linux.x86_64"
if [ ! -x "$bin" ]; then
  mkdir -p "$dir"
  base=https://github.com/godotengine/godot-builds/releases/download/$V
  (cd "$dir" && curl -fsSL --retry 3 --remote-name-all $base/Godot_v${V}_linux.x86_64.zip $base/SHA512-SUMS.txt \
    && sha512sum --quiet --ignore-missing -c SHA512-SUMS.txt && unzip -qo Godot_v${V}_linux.x86_64.zip) >&2
fi
echo "$bin"
