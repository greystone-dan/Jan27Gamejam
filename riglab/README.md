# Rope room

A try-out of the game with no guns: the rope does everything. Plain room, the demo's robot, cable, throw and club.
The demo itself is not changed and keeps its guns.

Play: https://greystone-dan.github.io/Jan27Gamejam/ropeonly/

Build: `riglab/build.sh <folder>`, then `godot --path <folder>`.
Tests: `godot --headless --path <folder> --fixed-fps 60 -s <repo>/riglab/tests/moves.gd` (also `fuzz.gd -- <seed>`, and `film.gd`).

The robots stand and wait until you press H.

## How it works
- The cable runs from the base to his head, so it has no free end. A throw is always a loop, and clip-ons go on its far bend.
- **Carabiners** (right click): the caught thing's loop moves to his hip and his hand is free. Two at most.
- One clipped and one on the loop, hold E: the two are hauled into each other. Two clipped, hold Q: the same.
- A clipped line keeps its length, holds him to posts, drags light things and trips whatever it sweeps.
- **Clip-ons** (1-4): bare loop, crane hook (rips a piece off), lifting magnet (gathers scrap, E flings it), drop weight (slams, heavier melee).

`scripts/rig/` holds all of it; `patch.py` is the few edits to the demo's own files.
