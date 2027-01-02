# The few changes the test room needs in the demo's own files. Each must match exactly once,
# so a new BASE that has moved on fails loudly instead of half working.
import pathlib, sys

root = pathlib.Path(sys.argv[1])

def swap(name, old, new):
    path = root / name
    text = path.read_text()
    if text.count(old) != 1:
        sys.exit(f"patch.py: expected one '{old}' in {name}, found {text.count(old)}")
    path.write_text(text.replace(old, new))

swap("project.godot", 'config/name="Jan27 Game Jam"', 'config/name="Rope Only Test Room"')
swap("project.godot", 'run/main_scene="res://scenes/main.tscn"', 'run/main_scene="res://scenes/rig.tscn"')
# The plain room, as data.
swap("scripts/puzzle.gd", "static func data(name: String) -> Dictionary:\n",
     'static func data(name: String) -> Dictionary:\n\tif name == "rig":\n\t\treturn preload("res://scripts/rig/room_data.gd").ROOM\n')
# The throw that knows about carabiners and clip-ons.
swap("scripts/main.gd", "hook = Hook.new()", "hook = _new_hook()")
swap("scripts/main.gd", "func _environment() -> void:", "func _new_hook() -> Node3D:\n\treturn Hook.new()\n\nfunc _environment() -> void:")
# No guns: none on his arm, and no ammunition on the screen.
swap("scripts/robot_body.gd", '_show("Gun0", i == 0)\n\t_show("Gun1", i == 1)', '_show("Gun0", false)\n\t_show("Gun1", false)')
swap("scripts/hud.gd", "func _paint_arms(p: Node) -> void:\n", "func _paint_arms(p: Node) -> void:\n\tif p != null:\n\t\treturn\n")
# A flat, open floor: no grates that look like drops, no pillars in the middle.
swap("scripts/room.gd", "pit = pit or p[0].distance_to(at) < 1.0", "pit = false")
swap("scripts/room.gd", "\tfor p in PITS:\n\t\tif not _in_gap", "\tfor p in []:\n\t\tif not _in_gap")
swap("scripts/room.gd", "for at in [Vector2(-9, -5), Vector2(9, 5)]:", "for at in []:")
