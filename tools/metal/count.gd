# Builds every piece once and prints its triangles and meshes.
extends SceneTree
const M := preload("res://scripts/metalworks.gd")
const C := preload("res://scripts/concrete.gd")

func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	for kind: String in M.KINDS:
		var p := M.piece(kind, world, Vector3.ZERO)
		var tris := 0
		var meshes := 0
		for mi: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh:
				meshes += 1
				for i in mi.mesh.get_surface_count():
					var a := mi.mesh.surface_get_arrays(i)
					var index: Variant = a[Mesh.ARRAY_INDEX]
					tris += (index.size() if index != null and index.size() > 0 else a[Mesh.ARRAY_VERTEX].size()) / 3
		for mm: MultiMeshInstance3D in p.find_children("*", "MultiMeshInstance3D", true, false):
			meshes += 1
		print("%-16s %6d tris  %d meshes  %d solid" % [kind, tris, meshes, C.rects(p).size()])
	quit()
