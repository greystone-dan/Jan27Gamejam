# The doors and home hub pieces (scripts/hubkit.gd) on the lab's asset shelf. Doors and working
# pieces run through their movement over and over, so they can be watched while walking round.
extends RefCounted
const H := preload("res://scripts/hubkit.gd")
const C := preload("res://scripts/concrete.gd")

# In shelf order, with a narrow piece either side of the wide ones so they don't crowd.
const KINDS := {
	"call_post": "", "crank_door": "", "lamp_beacon": "", "blast_door": "", "lamp_wall": "",
	"shutter": "", "lamp_flood": "", "drop_gate": "", "hatch": "", "cage_gate": "",
	"freight_lift": "", "lamp_hanging": "", "winch_station": "", "console": "",
	"repair_bay": "", "breaker_board": "", "lamp_tubes": "",
}

class Cycle extends Node:
	var of: Node3D
	var t := 0.0
	func _process(delta: float) -> void:
		t = fmod(t + delta, 9.0)
		H.pose(of, smoothstep(2.0, 3.8, t) * (1.0 - smoothstep(6.5, 8.3, t)))

static func piece(kind: String, parent: Node, at: Vector3, turn: float, options: Dictionary) -> Node3D:
	# The crank door's rail runs off to one side: centre the whole of it on its plot.
	if kind == "crank_door":
		at.x -= 1.5
	var n := H.piece(kind, parent, at, turn, options)
	if kind == "lamp_wall":
		C.piece("wall", n, Vector3(0, 0, -0.42), 0.0, {"long": 2.0, "high": 3.2, "thick": 0.8})
		n.set_meta("size", Vector2(2.0, 0.9))
		n.set_meta("rects", [Rect2(-1.0, -0.85, 2.0, 0.9)])
	# Lamps stay lit.
	if not kind.begins_with("lamp_"):
		var c := Cycle.new()
		c.of = n
		n.add_child(c)
	return n
