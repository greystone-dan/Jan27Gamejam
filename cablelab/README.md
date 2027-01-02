# Cable test room

One simulated cable (C++, `src/cable_sim.cpp`) that both holds the robot and is what you see. Play it at /cable/ on the game's web page, or open this folder in Godot 4.8.

- `main.gd`: the room, controls, winches and the throw. `cable_arm.gd`: poses the robot's rope arm and draws the cable it is given. `sound.gd`: what it sounds like.
- `scripts/`, `shaders/` and `assets/` are copies from the demo (commit c98e134). Change them there, not here.
- The robot without armour (`assets/robot/bare.glb`) the belt hooks and chest ring (`assets/arm/clips.glb`) are copies from `cliplab/`.
- Each cable's links are solved together (a tridiagonal system), so a pull reaches the far end at once and it does not stretch.
- Rebuild the library after changing the C++: `GODOT_CPP=/path/to/godot-cpp cablelab/build.sh` (needs scons, mingw-w64, Emscripten 4.0.11). The results in `bin/` are committed. Built with godot-cpp 23828eff, `api_version=4.8`.
- The browser export needs `extensions_support=true` and the `web_dlink_nothreads` templates. No special server headers.
- Clipping: a caught loop can be hooked to his belt (up to three, `clips` in `main.gd`). Each clipped loop is its own section of cable with both ends at its clip (`PLACES` in `cable_arm.gd`, on the Pelvis bone; move the hooks there), drawn by `loop_tube.gd`. All lengths come out of one pack. The last one clipped is the first off. Each clip has its own spool (`spool` in the input: wind in or let out).
- The ready loop hangs between his right fist and his left hand, which only holds it. It is simulated all the time; `dress` in `cable_arm.gd` draws the rest of the route, from the left hand to the last hook in use, then the chest ring and his head.
- After a hook shuts (`_grab`, 0 to 1 over `GRAB` seconds) the loop in hand first runs from his right fist to that hook, then his left hand takes it and pulls. `held()` in `cable_arm.gd` is where the loop ends at any moment.
- What he is tied to must not depend on his animation more than it has to: hooks follow his turn but not his hips' sway (`calm`), his hips follow `_drift` (where he goes over a second) and not every tug, and a loop slides round what it holds until both strands carry the same (`_even`). Without these a tight cable and his own walk set each other shaking.
- Bending is in real units (`straight`, newton square metres), and winches, reels and clips slip when pulled harder than they can hold. If the cable ever has to be longer than it is, let something slip rather than making it stretch: that is what makes it tremble.
- For melee and shots, each cable can have: `set_pair` (folded double, points i and n-1-i stay side by side; the fold counts as clamped), `set_fast` (its own top speed), `set_stiff` (its own bending stiffness), `set_point_weight` (a tip), and `hits` (what it ran into during the last step: body, point, closing speed, push). `set_body_solid(b, top, low)` leaves a gap under a body.
- Tests: `tests/parts.gd` (those features alone), `tests/run.gd` (scripted play), `tests/calm.gd` (how fast the cable moves in each situation), `tests/fuzz.gd` (random play), `tests/film.gd` (clips). Usage is at the top of each.
