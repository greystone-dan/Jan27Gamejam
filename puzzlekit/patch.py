# The few changes the sandbox needs in the demo's own files. Each must match exactly once,
# so a new BASE that has moved on fails loudly instead of half working.
import pathlib, sys

root = pathlib.Path(sys.argv[1])

def swap(name, old, new):
    path = root / name
    text = path.read_text()
    if text.count(old) != 1:
        sys.exit(f"patch.py: expected one '{old}' in {name}, found {text.count(old)}")
    path.write_text(text.replace(old, new))

swap("project.godot", 'config/name="Jan27 Game Jam"', 'config/name="Rope Puzzle Sandbox"')
swap("project.godot", 'run/main_scene="res://scenes/main.tscn"', 'run/main_scene="res://scenes/bench.tscn"')
# The sandbox's room is made at run time from the pieces you place.
swap("scripts/puzzle.gd", "static func data(name: String) -> Dictionary:\n",
     'static var bench_data := {}\n\nstatic func data(name: String) -> Dictionary:\n\tif name == "bench":\n\t\treturn bench_data\n')
swap("scripts/main.gd", "puzzle = Puzzle.new()", "puzzle = _new_puzzle()")
swap("scripts/main.gd", "func _environment() -> void:", "func _new_puzzle() -> Node3D:\n\treturn Puzzle.new()\n\nfunc _environment() -> void:")
swap("scripts/hud.gd", '"PULLEY", Color', 'q.get("label", "PULLEY"), Color')
swap("scripts/hud.gd", 'if z.pad.live and', 'if z.pad.get("live", false) and')
# The sandbox reads its own list of pieces, not the levels' one.
swap("scripts/puzzle.gd", 'if info.has("items"):\n\t\tworks = Works.new()', 'if info.has("items") and which != "bench":\n\t\tworks = Works.new()')
# The demo's floor grates look like drops but are not; in the sandbox only your pits may look like that.
swap("scripts/room.gd", "pit = pit or p[0].distance_to(at) < 1.0", "pit = false")
swap("scripts/room.gd", "\tfor p in PITS:\n\t\tif not _in_gap", "\tfor p in []:\n\t\tif not _in_gap")
# Pillars in the middle of the floor would get in the way of what you build.
swap("scripts/room.gd", "for at in [Vector2(-9, -5), Vector2(9, 5)]:", "for at in []:")
# Loose hoses on the floor look too much like your own cable when you are reading a puzzle.
swap("scripts/room.gd", "func _hoses() -> void:\n", "func _hoses() -> void:\n\treturn\n")
