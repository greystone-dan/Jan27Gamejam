# Cable test room

One simulated cable (C++, `src/cable_sim.cpp`) that both holds the robot and is what you see. Play it at /cable/ on the game's web page, or open this folder in Godot 4.8.

- `main.gd`: the room, controls, winches and the throw. `cable_arm.gd`: poses the robot's rope arm and draws the cable it is given. `sound.gd`: what it sounds like.
- `scripts/`, `shaders/` and `assets/` are copies from the demo (commit c98e134). Change them there, not here.
- Each cable's links are solved together (a tridiagonal system), so a pull reaches the far end at once and it does not stretch.
- Rebuild the library after changing the C++: `GODOT_CPP=/path/to/godot-cpp cablelab/build.sh` (needs scons, mingw-w64, Emscripten 4.0.11). The results in `bin/` are committed. Built with godot-cpp 23828eff, `api_version=4.8`.
- The browser export needs `extensions_support=true` and the `web_dlink_nothreads` templates. No special server headers.
- Tests: `tests/run.gd` (scripted play), `tests/calm.gd` (how fast the cable moves in each situation), `tests/fuzz.gd` (random play), `tests/film.gd` (clips). Usage is at the top of each.
