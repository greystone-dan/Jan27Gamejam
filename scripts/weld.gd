extends RefCounted
# Joins many small fixed meshes into a few big ones, so the graphics card is asked to draw a
# handful of things instead of hundreds. Pieces are joined when they share a material and lie in
# the same part of the room, so what is out of sight can still be left out.
const CELL := 10.0

# Joins every visible mesh under root, leaving out anything inside the nodes listed in skip.
# The joined meshes are added to root and returned. The pieces are freed, or only hidden if keep.
static func under(root: Node3D, skip: Array = [], keep := false, cell := CELL) -> Array[MeshInstance3D]:
	var groups := {}
	var pieces: Array[MeshInstance3D] = []
	_gather(root, Transform3D.IDENTITY, skip, groups, pieces, cell)
	var made: Array[MeshInstance3D] = []
	for g: Dictionary in groups.values():
		var st := SurfaceTool.new()
		for p: Array in g.parts:
			st.append_from(p[0], p[1], p[2])
		var n := MeshInstance3D.new()
		n.mesh = st.commit()
		n.material_override = g.material
		n.cast_shadow = g.shadow
		n.layers = g.layers
		root.add_child(n)
		made.append(n)
	for p in pieces:
		if keep:
			p.visible = false
		else:
			p.mesh = null
			if p.get_child_count() == 0:
				p.queue_free()
	return made

static func _gather(n: Node, at: Transform3D, skip: Array, groups: Dictionary, pieces: Array[MeshInstance3D], size: float) -> void:
	for c in n.get_children():
		if c in skip or not c is Node3D or not c.visible or c.is_queued_for_deletion() or c.get_script():
			continue
		var here: Transform3D = at * c.transform
		if c is MeshInstance3D and c.mesh and not c.skin:
			for i in c.mesh.get_surface_count():
				var m: Material = c.get_active_material(i)
				var cell: Vector3 = ((here * c.mesh.get_aabb()).get_center() / size).floor()
				# Only pieces with the same kinds of data in them can be joined.
				var key := [m, cell, c.cast_shadow, c.layers, _data(c.mesh, i)]
				if not groups.has(key):
					groups[key] = {"material": m, "shadow": c.cast_shadow, "layers": c.layers, "parts": []}
				groups[key].parts.append([c.mesh, i, here])
			pieces.append(c)
		_gather(c, here, skip, groups, pieces, size)

static func _data(mesh: Mesh, i: int) -> int:
	if mesh is ArrayMesh:
		return mesh.surface_get_format(i) & 0xFF
	return -1
