#!/usr/bin/env bash
# Builds the cable library for Linux, Windows and the browser.
#   GODOT_CPP=/path/to/godot-cpp cablelab/build.sh
# Needs scons, g++, mingw-w64, and Emscripten 4.0.11 on the PATH for the browser one.
set -euo pipefail
cd "$(dirname "$0")"
scons -j4 platform=linux target=template_release
scons -j4 platform=windows target=template_release use_mingw=yes
command -v emcc >/dev/null && scons -j4 platform=web target=template_release threads=no
rm -f bin/*.a bin/*.lib bin/*.def src/*.o src/*.os
