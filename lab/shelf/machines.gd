# The factory machines (scripts/kit_machines.gd) on the lab's asset shelf, working.
const M := preload("res://scripts/kit_machines.gd")

const KINDS := {
	"assembly_arm": "arm", "overhead_rail_arm": "rail_arm", "parts_conveyor": "conveyor", "conveyor_corner": "turn",
	"hydraulic_press": "press", "stamping_press": "stamp", "melt_furnace": "furnace", "pouring_ladle": "ladle",
	"scrap_hopper": "hopper", "coating_vat": "vat", "gantry_crane": "crane", "build_cradle": "cradle", "assembly_table": "table",
}
# Shorter than usual, to stay on their own plot.
const FIT := {"rail_arm": {"long": 4.2}, "crane": {"long": 4.4}}

# Works its machine. A node with a script is also left alone when still scenery is joined up.
class Worker extends Node3D:
	var t := 0.0
	func _process(delta: float) -> void:
		t += delta
		M.run(self, t)

static func piece(kind: String, parent: Node, at: Vector3, turn: float, options: Dictionary) -> Node3D:
	var what: String = KINDS[kind]
	var o: Dictionary = FIT.get(what, {}).duplicate()
	o.merge(options, true)
	var n := M.piece(what, parent, at, turn, o)
	n.set_script(Worker)
	n.set_process(true)
	return n
