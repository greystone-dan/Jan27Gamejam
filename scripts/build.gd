extends RefCounted
# Small helpers that make the placeholder art out of basic shapes.

static func mat(color: Color, metal := 0.0, rough := 0.8, glow := Color.BLACK, glow_energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = glow_energy
	return m

static func unshaded(color: Color, additive := false, tex: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0 or additive or tex != null:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if tex != null:
		m.albedo_texture = tex
	return m

static func node(parent: Node, mesh: Mesh, material: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func box(parent: Node, size: Vector3, material: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	return node(parent, rounded(size), material, pos, rot)

static var _rounded := {}

# A box with rounded edges, so edges catch the light instead of reading as blocks.
static func rounded(size: Vector3) -> ArrayMesh:
	if _rounded.has(size):
		return _rounded[size]
	var half := size / 2.0
	var bevel := minf(0.09, minf(size.x, minf(size.y, size.z)) * 0.3)
	var inner := half - Vector3.ONE * bevel
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	# Each face: its normal axis and sign, then the two axes across it.
	for face in [[0, 1.0, 1, 2], [0, -1.0, 2, 1], [1, 1.0, 2, 0], [1, -1.0, 0, 2], [2, 1.0, 0, 1], [2, -1.0, 1, 0]]:
		var a: int = face[0]
		var u: int = face[2]
		var v: int = face[3]
		var us := [-half[u], -inner[u], inner[u], half[u]]
		var vs := [-half[v], -inner[v], inner[v], half[v]]
		var first := verts.size()
		for j in 4:
			for i in 4:
				var p := Vector3.ZERO
				p[a] = half[a] * face[1]
				p[u] = us[i]
				p[v] = vs[j]
				var core := p.clamp(-inner, inner)
				var n := (p - core).normalized()
				verts.append(core + n * bevel)
				normals.append(n)
		for j in 3:
			for i in 3:
				var k := first + j * 4 + i
				index.append_array([k, k + 5, k + 1, k, k + 4, k + 5])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_rounded[size] = mesh
	return mesh

static func ball(parent: Node, radius: float, material: Material, pos := Vector3.ZERO, squash := 1.0) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0 * squash
	m.radial_segments = 28
	m.rings = 14
	return node(parent, m, material, pos)

static func tube(parent: Node, top: float, bottom: float, height: float, material: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, sides := 28) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = sides
	m.rings = 1
	return node(parent, m, material, pos, rot)

# No small lamps in the barest graphics.
static var lamps_off := false

static func lamp(parent: Node, color: Color, energy: float, reach: float, pos: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.position = pos
	if lamps_off:
		l.set_meta("lit", true)
		l.visible = false
	parent.add_child(l)
	return l

# Soft round blob used for glows, scorch marks and oil.
static func blob(hardness := 0.0) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, hardness, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t

# The browser renderer stripes lit floors with their own shadow unless it is pushed off them.
static func browser_shadows(l: Light3D) -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		l.shadow_bias = 0.25
		l.shadow_normal_bias = 3.0
		l.shadow_blur = 1.0
