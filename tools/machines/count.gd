# Triangles and draw calls for each machine, before and after the still meshes are joined.
#   godot --headless --path . --script tools/machines/count.gd
extends SceneTree
const M := preload("res://scripts/kit_machines.gd")
const C := preload("res://scripts/concrete.gd")

var f := 0

func _tris(n: Node) -> Array:
	var tris := 0
	var draws := 0
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if not m.mesh or not m.visible or m.is_queued_for_deletion():
			continue
		for i in m.mesh.get_surface_count():
			draws += 1
			var a := m.mesh.surface_get_arrays(i)
			var ix: Variant = a[Mesh.ARRAY_INDEX]
			tris += (ix.size() if ix != null and ix.size() > 0 else a[Mesh.ARRAY_VERTEX].size()) / 3
	return [tris, draws]

func _process(_d: float) -> bool:
	for kind: String in M.KINDS:
		var n := M.piece(kind, root, Vector3.ZERO, 0.0, {"join": false})
		var before := _tris(n)
		M.join(n)
		M.run(n, 3.0)
		print("%-9s %6d triangles, %4d draws, %3d after joining, size %s, %d solid" % [kind, before[0], before[1], _tris(n)[1], n.get_meta("size"), C.rects(n).size()])
		n.free()
	return true
