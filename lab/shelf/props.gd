# The factory props (scripts/clutter.gd) on the lab's asset shelf.
const P := preload("res://scripts/clutter.gd")
const KINDS := P.KINDS

static func piece(kind: String, parent: Node, at: Vector3, turn: float, options: Dictionary) -> Node3D:
	var n := P.piece(kind, parent, at, turn, options)
	# Paper and bits on the floor stop nothing.
	if kind == "litter":
		n.remove_meta("size")
	return n
