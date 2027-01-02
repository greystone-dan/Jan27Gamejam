extends RefCounted
# The steel and pipework kit (scripts/metalworks.gd) in the lab's asset yard. Names carry the
# numbers used in the review pictures. Wall pieces get a stretch of wall behind them and the
# overhead beams sit on two pillars.
const M := preload("res://scripts/metalworks.gd")
const C := preload("res://scripts/concrete.gd")

const KINDS := {
	"1_wall_pipes": "pipe_run", "2_pipe_riser": "pipe_riser", "3_pipe_rack": "pipe_bridge",
	"4_pipe_corner": "pipe_bend", "5_valve": "valve", "6_manifold": "manifold", "7_burst_pipe": "pipe_burst",
	"8_wall_duct": "duct", "9_duct_intake": "duct_bend", "10_fan": "fan", "11_louvre_vent": "vent",
	"12_fallen_duct": "duct_fallen", "13_air_stack": "cowl",
	"14_lattice_girder": "truss", "15_i_beam": "girder", "16_column": "column", "17_portal_frame": "frame",
	"18_fallen_girder": "girder_fallen",
	"19_catwalk": "catwalk", "20_catwalk_corner": "catwalk_corner", "21_stairs": "stairs", "22_ladder": "ladder",
	"23_broken_catwalk": "catwalk_broken",
	"24_handrail": "rail", "25_smashed_rail": "rail_bent", "26_mesh_partition": "fence",
	"27_drain_grating": "grate", "28_lifted_grating": "grate_open",
}
# The wall behind each wall piece, by its length.
const WALLS := {"pipe_run": 4.6, "pipe_riser": 2.4, "duct": 4.4, "duct_bend": 3.4, "fan": 2.4, "vent": 2.4, "ladder": 2.0}
# Sizes that fit one plot of the yard.
const OPTIONS := {
	"pipe_bridge": {"long": 4.4, "high": 2.8}, "truss": {"long": 4.8, "high": 2.4}, "girder": {"long": 4.8, "high": 2.8},
	"frame": {"long": 4.2, "high": 3.0}, "catwalk": {"high": 1.8}, "catwalk_corner": {"high": 1.8},
	"catwalk_broken": {"high": 1.8}, "stairs": {"high": 1.8}, "ladder": {"high": 2.8},
}

static func piece(kind: String, parent: Node3D, at: Vector3, turn: float, _options: Dictionary) -> Node3D:
	var what: String = KINDS[kind]
	var o: Dictionary = OPTIONS.get(what, {})
	var n := Node3D.new()
	n.position = at
	n.rotation.y = deg_to_rad(turn)
	parent.add_child(n)
	var solid: Array[Rect2] = []
	if WALLS.has(what):
		var wall := C.piece("wall", n, Vector3(0, 0, -0.38), 0.0, {"long": WALLS[what], "high": 3.2})
		solid.append_array(C.rects(wall))
	# Stairs are turned so their treads face whoever walks up the yard.
	var p := M.piece(what, n, Vector3.ZERO, 62.0 if what == "stairs" else 0.0, o)
	solid.append_array(C.rects(p))
	if what in ["truss", "girder"]:
		for s in [-1.0, 1.0]:
			var high: float = float(o.high) - (0.23 if what == "girder" else 0.06)
			var pillar := C.piece("pillar", n, Vector3(s * (float(o.long) / 2.0 - 0.3), 0, 0), 0.0, {"high": high, "wide": 0.6})
			solid.append_array(C.rects(pillar))
	n.set_meta("size", p.get_meta("size"))
	n.set_meta("rects", solid)
	return n
