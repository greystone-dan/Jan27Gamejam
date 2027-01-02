extends RefCounted
# Our own steel and pipework kit for the robot factory, to go with the concrete kit. Every piece
# is built here from numbers, so there are no model files. Pieces work like Concrete's: a Node3D
# standing on the floor at its middle, meta "size" the ground rectangle it covers, and meta
# "rects" the parts of it that are solid (none for things overhead or flush in the floor).
#
#   var p := Metal.piece("catwalk", self, Vector3(3, 0, 2), 90.0, {"long": 6.0, "high": 2.6})
#
# Wall pieces (kinds marked "wall") have their back at z = 0, so put them on the face of a wall.
# Every piece takes "paint": green, grey, oxide, blue, dark, rusty or red. KINDS lists the rest.
# Nothing here is a thin black line or striped yellow, so nothing can pass for the player's cable.
const C := preload("res://scripts/concrete.gd")
const S := preload("res://scripts/surface.gd")
const SHADER := preload("res://shaders/metal.gdshader")

const KINDS := {
	# pipes
	"pipe_run": "wall: three pipes on brackets (long, high)",
	"pipe_bend": "two fat pipes turning a corner on low stands (long)",
	"pipe_riser": "wall: pipes climbing out of the floor and turning into the wall (high)",
	"valve": "fat pipe on stands with a hand wheel and a gauge (long)",
	"manifold": "header tank with four valved branches (long)",
	"pipe_burst": "a pipe split open and sagging off its stand (long)",
	"pipe_bridge": "overhead pipe rack on two steel posts (long, high)",
	# ducts and vents
	"duct": "wall: square air duct on hangers (long, high)",
	"duct_bend": "wall: duct coming along and dropping to a floor intake (long, high)",
	"duct_fallen": "a length of duct come down and crushed (long)",
	"vent": "wall: louvred vent (wide, high)",
	"fan": "wall: big extractor fan behind bars, a blade missing (wide)",
	"cowl": "capped air stack standing on the floor (wide, high)",
	# girders
	"column": "steel I column on a bolted base plate (high)",
	"girder": "overhead I beam with stiffeners (long, high)",
	"truss": "overhead lattice girder (long, high)",
	"frame": "two columns, a beam and knee braces (long, high)",
	"girder_fallen": "a beam come down across a lump of concrete (long)",
	# walkways
	"catwalk": "grated walkway on legs, rails both sides (long, high, wide)",
	"catwalk_corner": "corner of a walkway (high, wide)",
	"catwalk_broken": "walkway torn off and drooping to the floor (long, high, wide)",
	"stairs": "steel stair with a rail each side (high, wide)",
	"ladder": "wall: ladder with safety hoops (high)",
	# railings, grates, fences
	"rail": "handrail with a kick plate (long)",
	"rail_bent": "handrail smashed outwards (long)",
	"fence": "bar mesh partition in a steel frame (long, high)",
	"grate": "floor grating over a dark drain, flush (long, wide)",
	"grate_open": "floor grating with one cover lifted and leaning (long, wide)",
}

# name: colour, metal, rough, chips, rust
const PAINTS := {
	"green": [Color(0.23, 0.31, 0.26), 0.15, 0.5, 0.45, 0.6],
	"grey": [Color(0.32, 0.345, 0.35), 0.5, 0.5, 0.36, 0.65],
	"oxide": [Color(0.29, 0.125, 0.085), 0.1, 0.62, 0.52, 0.7],
	"blue": [Color(0.17, 0.27, 0.36), 0.15, 0.5, 0.45, 0.6],
	"dark": [Color(0.17, 0.175, 0.18), 0.65, 0.45, 0.4, 0.5],
	"rusty": [Color(0.17, 0.125, 0.095), 0.35, 0.72, 0.65, 0.85],
	"tread": [Color(0.34, 0.35, 0.355), 0.55, 0.45, 0.4, 0.5],
	"red": [Color(0.48, 0.06, 0.035), 0.1, 0.45, 0.35, 0.4],
	"face": [Color(0.75, 0.73, 0.62), 0.0, 0.3, 0.1, 0.2],
	"void": [Color(0.008, 0.008, 0.009), 0.0, 1.0, 0.0, 0.0],
}

static var _meshes := {}

static func paint(name: String) -> ShaderMaterial:
	var p: Array = PAINTS[name]
	var m := S.worn("metal_" + name, p[0], p[1], p[2], {"rust": p[4]})
	if m.has_meta("full"):
		return m
	m.set_meta("full", SHADER)
	if not S.simple and not S.bare:
		m.shader = SHADER
	var flat_dark := name == "void"
	m.set_shader_parameter("mask", C.MASK)
	m.set_shader_parameter("relief", C.RELIEF)
	m.set_shader_parameter("paint", p[0])
	m.set_shader_parameter("metal", p[1])
	m.set_shader_parameter("rough", p[2])
	m.set_shader_parameter("chips", p[3])
	m.set_shader_parameter("rust", p[4])
	m.set_shader_parameter("grime", 0.0 if flat_dark else 0.6)
	return m

# ---------------- shapes ----------------

# A round tube along a path of points, smooth round its length, with closed ends.
static func tube(parent: Node, path: PackedVector3Array, r: float, m: Material, sides := 14) -> MeshInstance3D:
	var key := "tube%s|%.3f|%d" % [path, r, sides]
	if not _meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[PackedVector3Array] = []
		var dirs: Array[Vector3] = []
		var side := Vector3.ZERO
		for i in path.size():
			var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			if side == Vector3.ZERO:
				side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
			side = (side - along * side.dot(along)).normalized()
			var ring := PackedVector3Array()
			for k in sides:
				ring.append(side.rotated(along, k * TAU / sides))
			rings.append(ring)
			dirs.append(along)
		for i in path.size() - 1:
			for k in sides:
				var j := (k + 1) % sides
				for v in [[i, k], [i + 1, k], [i + 1, j], [i, k], [i + 1, j], [i, j]]:
					var out: Vector3 = rings[v[0]][v[1]]
					st.set_normal(out)
					st.add_vertex(path[v[0]] + out * r)
		for end in [0, path.size() - 1]:
			var out: Vector3 = dirs[end] * (-1.0 if end == 0 else 1.0)
			for k in sides:
				var j := (k + 1) % sides
				var a: Vector3 = path[end] + rings[end][k] * r
				var b: Vector3 = path[end] + rings[end][j] * r
				if (b - path[end]).cross(a - path[end]).dot(out) < 0.0:
					var keep := a
					a = b
					b = keep
				for v: Vector3 in [path[end], a, b]:
					st.set_normal(out)
					st.add_vertex(v)
		_meshes[key] = st.commit()
	return C._node(parent, _meshes[key], m)

static func rod(parent: Node, a: Vector3, b: Vector3, r: float, m: Material, sides := 8) -> void:
	tube(parent, PackedVector3Array([a, b]), r, m, sides)

# A flat strut of square section from a to b.
static func strut(parent: Node, a: Vector3, b: Vector3, thick: float, m: Material, deep := -1.0) -> MeshInstance3D:
	var dir := b - a
	var x := dir.normalized()
	var z := x.cross(Vector3.UP)
	z = Vector3.BACK if z.length() < 0.01 else z.normalized()
	var n := C.box(parent, Vector3(dir.length(), thick, deep if deep > 0.0 else thick), m, (a + b) / 2.0, Vector3.ZERO, minf(0.012, thick * 0.2))
	n.basis = Basis(x, z.cross(x).normalized(), z)
	return n

# Straight legs joined by rounded corners.
static func bends(points: Array, radius: float) -> PackedVector3Array:
	var path := PackedVector3Array([points[0]])
	for i in range(1, points.size() - 1):
		var p: Vector3 = points[i]
		var a: Vector3 = (points[i - 1] - p).normalized()
		var b: Vector3 = (points[i + 1] - p).normalized()
		var from := p + a * radius
		var to := p + b * radius
		for k in 7:
			var t := k / 6.0
			path.append(from.lerp(p, t).lerp(p.lerp(to, t), t))
	path.append(points[points.size() - 1])
	return path

# A bolted joint: a wide collar with bolt heads, facing along dir.
static func flange(parent: Node, at: Vector3, dir: Vector3, r: float, m: Material) -> void:
	var d := dir.normalized()
	var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	for s in [-1.0, 1.0]:
		rod(parent, at + d * s * 0.008, at + d * s * 0.055, r * 1.34, m, 16)
	for i in 8:
		var off := side.rotated(d, (i + 0.5) * TAU / 8) * r * 1.18
		rod(parent, at + off - d * 0.085, at + off + d * 0.085, r * 0.085 + 0.008, paint("dark"), 6)

# A run of tube with a flange at each given distance along a straight stretch.
static func _pipe(parent: Node, a: Vector3, b: Vector3, r: float, m: Material, every := 1.6) -> void:
	rod(parent, a, b, r, m, 16)
	var long := a.distance_to(b)
	var count := int(long / every)
	for i in count:
		flange(parent, a.lerp(b, (i + 0.5) / count), b - a, r, m)

# A stand holding a pipe up off the floor.
static func _saddle(parent: Node, at: Vector3, across: Vector3, r: float) -> void:
	var m := paint("dark")
	var h := at.y - r
	var turn := Vector3(0, atan2(-across.z, across.x), 0)
	C.box(parent, Vector3(r * 2.6, 0.05, 0.26), m, Vector3(at.x, 0.025, at.z), turn, 0.012)
	C.box(parent, Vector3(0.12, h, 0.1), m, Vector3(at.x, h / 2.0, at.z), turn, 0.012)
	C.box(parent, Vector3(r * 2.1, 0.08, 0.14), m, Vector3(at.x, h - 0.01, at.z), turn, 0.012)
	var strap := PackedVector3Array()
	var side := across.normalized()
	for i in 11:
		var angle := PI * i / 10.0
		strap.append(at + side * cos(angle) * (r + 0.015) + Vector3.UP * sin(angle) * (r + 0.015))
	tube(parent, strap, 0.022, m, 5)

static func _wheel(parent: Node, at: Vector3, axis: Vector3, r: float) -> void:
	var m := paint("red")
	var d := axis.normalized()
	var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var rim := PackedVector3Array()
	for i in 25:
		rim.append(at + side.rotated(d, i * TAU / 24) * r)
	tube(parent, rim, r * 0.12, m, 8)
	for i in 4:
		rod(parent, at, at + side.rotated(d, i * TAU / 4 + 0.4) * r, r * 0.08, m, 6)
	rod(parent, at - d * 0.04, at + d * 0.05, r * 0.2, m, 8)
	rod(parent, at - d * 0.18, at, r * 0.09, paint("dark"), 8)

static func _gauge(parent: Node, at: Vector3, facing: Vector3, r := 0.11) -> void:
	var d := facing.normalized()
	rod(parent, at - d * 0.05, at + d * 0.02, r, paint("dark"), 16)
	rod(parent, at + d * 0.02, at + d * 0.03, r * 0.8, paint("face"), 16)
	var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	rod(parent, at + d * 0.037, at + d * 0.037 + side.rotated(d, 2.2) * r * 0.68, 0.007, paint("red"), 4)

# An I beam from a to b: two flanges and a web. "up" is which way the web stands.
static func beam(parent: Node, a: Vector3, b: Vector3, deep: float, wide: float, m: Material, up := Vector3.UP) -> void:
	var x := (b - a).normalized()
	var y := (up - x * up.dot(x)).normalized()
	var z := x.cross(y)
	var long := a.distance_to(b)
	var mid := (a + b) / 2.0
	for part in [[Vector3(long, 0.04, wide), deep / 2.0 - 0.02], [Vector3(long, 0.04, wide), -deep / 2.0 + 0.02], [Vector3(long, deep - 0.06, 0.035), 0.0]]:
		var n := C.box(parent, part[0], m, mid + y * float(part[1]), Vector3.ZERO, 0.008)
		n.basis = Basis(x, y, z)

static func _bolts(parent: Node, at: Vector3, x: float, z: float) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			rod(parent, at + Vector3(sx * x, 0, sz * z), at + Vector3(sx * x, 0.06, sz * z), 0.028, paint("rusty"), 6)

# A steel column with a base plate and a cap plate.
static func _column(parent: Node, x: float, z: float, h: float, m: Material, size := 0.28) -> void:
	C.box(parent, Vector3(size + 0.24, 0.07, size + 0.24), paint("dark"), Vector3(x, 0.035, z), Vector3.ZERO, 0.02)
	_bolts(parent, Vector3(x, 0.07, z), size / 2.0 + 0.06, size / 2.0 + 0.06)
	beam(parent, Vector3(x, 0.07, z), Vector3(x, h - 0.04, z), size, size * 0.85, m, Vector3.RIGHT)
	for sz in [-1.0, 1.0]:
		strut(parent, Vector3(x, 0.07, z + sz * size * 0.4), Vector3(x, 0.38, z + sz * 0.02), 0.03, m)
	C.box(parent, Vector3(size + 0.06, 0.05, size + 0.06), m, Vector3(x, h - 0.025, z), Vector3.ZERO, 0.015)

# Open bar grating filling a rectangle, its top at y.
static func grating(parent: Node, x0: float, x1: float, z0: float, z1: float, y: float, m: Material, pitch := 0.11) -> void:
	var w := x1 - x0
	var d := z1 - z0
	var mid := Vector3((x0 + x1) / 2.0, y - 0.03, (z0 + z1) / 2.0)
	var count := maxi(1, int(w / pitch))
	for i in count + 1:
		C.box(parent, Vector3(0.028, 0.05, d), m, Vector3(x0 + w * i / count, mid.y, mid.z), Vector3.ZERO, 0.006)
	var ties := maxi(1, int(d / 0.42))
	for i in ties + 1:
		C.box(parent, Vector3(w, 0.022, 0.028), m, Vector3(mid.x, y - 0.018, z0 + d * i / ties), Vector3.ZERO, 0.005)

# A handrail standing on the line a to b: posts, two rails and a kick plate.
static func handrail(parent: Node, a: Vector3, b: Vector3, m: Material, kick := true) -> void:
	var long := a.distance_to(b)
	var posts := maxi(1, int(ceil(long / 1.15)))
	var up := Vector3.UP
	for i in posts + 1:
		var p := a.lerp(b, float(i) / posts)
		rod(parent, p, p + up * 1.05, 0.038, m, 8)
		C.box(parent, Vector3(0.11, 0.03, 0.11), m, p + up * 0.015, Vector3.ZERO, 0.008)
	rod(parent, a + up * 1.05, b + up * 1.05, 0.05, m, 10)
	rod(parent, a + up * 0.58, b + up * 0.58, 0.03, m, 8)
	if kick:
		strut(parent, a + up * 0.09, b + up * 0.09, 0.14, m, 0.018)

# A walkway deck from x0 to x1: side channels, cross bearers and grating, top at y.
static func _deck(parent: Node, x0: float, x1: float, wide: float, y: float) -> void:
	var m := paint("dark")
	for s in [-1.0, 1.0]:
		C.box(parent, Vector3(x1 - x0, 0.18, 0.06), m, Vector3((x0 + x1) / 2.0, y - 0.09, s * (wide / 2.0 - 0.03)), Vector3.ZERO, 0.012)
	var bearers := maxi(1, int((x1 - x0) / 1.0))
	for i in bearers + 1:
		C.box(parent, Vector3(0.07, 0.07, wide - 0.08), m, Vector3(lerpf(x0 + 0.04, x1 - 0.04, float(i) / bearers), y - 0.1, 0), Vector3.ZERO, 0.012)
	grating(parent, x0 + 0.02, x1 - 0.02, -wide / 2.0 + 0.07, wide / 2.0 - 0.07, y, paint("tread"), 0.1)

static func _leg(parent: Node, x: float, z: float, h: float) -> void:
	var m := paint("green")
	C.box(parent, Vector3(0.28, 0.05, 0.28), paint("dark"), Vector3(x, 0.025, z), Vector3.ZERO, 0.012)
	_bolts(parent, Vector3(x, 0.05, z), 0.09, 0.09)
	C.box(parent, Vector3(0.16, h - 0.14, 0.16), m, Vector3(x, (h - 0.14) / 2.0, z), Vector3.ZERO, 0.025)

# A square duct along x, with its bolted joints.
static func _duct(parent: Node, x0: float, x1: float, at: Vector3, size: float, m: Material) -> void:
	C.box(parent, Vector3(x1 - x0, size, size), m, at + Vector3((x0 + x1) / 2.0, 0, 0), Vector3.ZERO, 0.045)
	var joints := maxi(1, int((x1 - x0) / 1.1))
	for i in joints + 1:
		var x := lerpf(x0 + 0.03, x1 - 0.03, float(i) / joints)
		C.box(parent, Vector3(0.06, size + 0.09, size + 0.09), m, at + Vector3(x, 0, 0), Vector3.ZERO, 0.014)
	for i in joints:
		# A pressed panel in the top and front of each length, to stiffen the sheet.
		var mid := lerpf(x0, x1, (i + 0.5) / joints)
		var long := (x1 - x0) / joints - 0.24
		C.box(parent, Vector3(long, 0.025, size - 0.2), m, at + Vector3(mid, size / 2.0 + 0.008, 0), Vector3.ZERO, 0.01)
		C.box(parent, Vector3(long, size - 0.2, 0.025), m, at + Vector3(mid, 0, size / 2.0 + 0.008), Vector3.ZERO, 0.01)

# A length of square duct along x that has been stamped on: sides pushed in, corners bent.
static func _crushed(parent: Node, long: float, size: float, m: Material, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var rings: Array = []
	var segs := 6
	for i in segs + 1:
		var x := lerpf(-long / 2.0, long / 2.0, float(i) / segs)
		var ring: Array[Vector3] = []
		for k in 8:
			var p := Vector2.from_angle(k * TAU / 8 + PI / 4) * (size * 0.707 if k % 2 == 0 else size / 2.0)
			var dent := rng.randf_range(0.68, 1.08)
			var squash := 1.0 - 0.45 * maxf(0.0, 1.0 - absf(float(i) / segs - 0.6) * 3.0)
			ring.append(Vector3(x + rng.randf_range(-0.05, 0.05), p.y * dent * squash, p.x * lerpf(1.0, dent, 0.5)))
		rings.append(ring)
	var st := SurfaceTool.new()
	var dark := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		for k in 8:
			var j := (k + 1) % 8
			var a: Vector3 = rings[i][k]
			var b: Vector3 = rings[i + 1][k]
			var c: Vector3 = rings[i + 1][j]
			var d: Vector3 = rings[i][j]
			var out := (a + b + c + d) / 4.0
			out.x = 0.0
			C._quad(st, a, b, c, d, out)
	for end in [0, segs]:
		var mid := Vector3.ZERO
		for v: Vector3 in rings[end]:
			mid += v / 8.0
		for k in 8:
			C._tri(dark, mid, rings[end][k], rings[end][(k + 1) % 8], Vector3(-1 if end == 0 else 1, 0, 0))
		for k in 8:
			rod(parent, rings[end][k], rings[end][(k + 1) % 8], 0.03, m, 4)
	C._node(parent, st.commit(), m)
	C._node(parent, dark.commit(), paint("void"))
	for i in [2, 4]:
		for k in 8:
			rod(parent, rings[i][k], rings[i][(k + 1) % 8], 0.022, m, 4)

static func _ring_path(at: Vector3, r: float, sides := 24) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in sides + 1:
		p.append(at + Vector3(cos(i * TAU / sides), sin(i * TAU / sides), 0) * r)
	return p

# One mesh a material, to keep the draw calls down. (weld.gd splits a piece into octants round
# its middle, so pieces join their own meshes here.)
static func _join(root: Node3D) -> void:
	var groups := {}
	var done: Array[MeshInstance3D] = []
	for c: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var at := c.transform
		var up := c.get_parent()
		while up != root:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		var key := [c.material_override, c.mesh is ArrayMesh]
		if not groups.has(key):
			groups[key] = []
		groups[key].append([c.mesh, at])
		done.append(c)
	for c in done:
		c.get_parent().remove_child(c)
		c.free()
	for key: Array in groups:
		var st := SurfaceTool.new()
		for part: Array in groups[key]:
			st.append_from(part[0], 0, part[1])
		C._node(root, st.commit(), key[0])

# ---------------- the pieces ----------------

static func piece(kind: String, parent: Node3D, at: Vector3, turn := 0.0, o := {}, join := true) -> Node3D:
	var n := Node3D.new()
	n.name = kind
	n.position = at
	n.rotation.y = deg_to_rad(turn)
	parent.add_child(n)
	var size := Vector2.ONE
	var solid: Variant = null
	match kind:
		"pipe_run":
			var long: float = o.get("long", 4.0)
			var h: float = o.get("high", 2.2)
			var lines := [[0.2, h, "oxide"], [0.13, h - 0.46, o.get("paint", "green")], [0.085, h - 0.75, "grey"]]
			for l: Array in lines:
				var r: float = l[0]
				_pipe(n, Vector3(-long / 2.0, l[1], r + 0.12), Vector3(long / 2.0, l[1], r + 0.12), r, paint(l[2]), 1.9)
			for x in [-long * 0.36, long * 0.04, long * 0.38]:
				C.box(n, Vector3(0.09, 1.25, 0.05), paint("dark"), Vector3(x, h - 0.35, 0.025), Vector3.ZERO, 0.012)
				for l: Array in lines:
					var r: float = l[0]
					strut(n, Vector3(x, float(l[1]) - r - 0.04, 0), Vector3(x, float(l[1]) - r - 0.04, r * 2.0 + 0.16), 0.06, paint("dark"))
			_gauge(n, Vector3(long * 0.22, h + 0.33, 0.32), Vector3(0, 0.3, 1))
			rod(n, Vector3(long * 0.22, h + 0.1, 0.32), Vector3(long * 0.22, h + 0.3, 0.32), 0.022, paint("dark"))
			size = Vector2(long, 0.6)
			solid = []
		"pipe_bend":
			var long: float = o.get("long", 3.0)
			var half := long / 2.0
			for l in [[0.24, 0.62, -0.36, o.get("paint", "green")], [0.15, 0.5, 0.34, "oxide"]]:
				var r: float = l[0]
				var y: float = l[1]
				var off: float = l[2]
				# Outer pipe turns wide, inner one tight, so they never cross.
				var corner := Vector3(-off, y, off)
				tube(n, bends([Vector3(-half, y, off), corner, Vector3(-off, y, half)], 0.65 if off < 0.0 else 0.4), r, paint(l[3]), 16)
				flange(n, Vector3(-half + 0.07, y, off), Vector3.RIGHT, r, paint(l[3]))
				flange(n, Vector3(-off, y, half - 0.07), Vector3.BACK, r, paint(l[3]))
				flange(n, Vector3(-off - 0.75, y, off), Vector3.RIGHT, r, paint(l[3]))
				flange(n, Vector3(-off, y, off + 0.75), Vector3.BACK, r, paint(l[3]))
				_saddle(n, Vector3(-half + 0.4, y, off), Vector3.BACK, r)
				_saddle(n, Vector3(-off, y, half - 0.4), Vector3.RIGHT, r)
			size = Vector2(long, long)
			solid = [Rect2(-half, -0.6, half + 0.6, 1.1), Rect2(-0.55, -0.6, 1.15, half + 0.6)]
		"pipe_riser":
			var h: float = o.get("high", 2.8)
			for l in [[-0.42, 0.18, h, o.get("paint", "oxide")], [0.08, 0.12, h - 0.55, "green"], [0.45, 0.09, h - 0.95, "grey"]]:
				var x: float = l[0]
				var r: float = l[1]
				var top: float = l[2]
				tube(n, bends([Vector3(x, 0, r + 0.16), Vector3(x, top, r + 0.16), Vector3(x, top, -0.05)], minf(0.3, r * 2.0)), r, paint(l[3]), 14)
				flange(n, Vector3(x, 0.07, r + 0.16), Vector3.UP, r, paint(l[3]))
				flange(n, Vector3(x, top * 0.55 + x * 0.2, r + 0.16), Vector3.UP, r, paint(l[3]))
				flange(n, Vector3(x, top, 0.05), Vector3.BACK, r, paint(l[3]))
			C.box(n, Vector3(1.3, 0.09, 0.06), paint("dark"), Vector3(0, h * 0.36, 0.03), Vector3.ZERO, 0.012)
			for x in [-0.42, 0.08, 0.45]:
				strut(n, Vector3(x, h * 0.36, 0), Vector3(x, h * 0.36, 0.24), 0.07, paint("dark"))
			_wheel(n, Vector3(-0.42, 1.15, 0.78), Vector3.BACK, 0.23)
			C.box(n, Vector3(0.44, 0.34, 0.44), paint("dark"), Vector3(-0.42, 1.15, 0.34), Vector3.ZERO, 0.08)
			_gauge(n, Vector3(0.08, 1.5, 0.43), Vector3.BACK)
			size = Vector2(1.4, 0.8)
			solid = [Rect2(-0.7, 0.0, 1.35, 0.7)]
		"valve":
			var long: float = o.get("long", 2.6)
			var m := paint(o.get("paint", "blue"))
			var y := 0.72
			_pipe(n, Vector3(-long / 2.0, y, 0), Vector3(long / 2.0, y, 0), 0.23, m, 2.4)
			for x in [-long / 2.0 + 0.04, long / 2.0 - 0.04]:
				flange(n, Vector3(x, y, 0), Vector3.RIGHT, 0.23, m)
			tube(n, PackedVector3Array([Vector3(-0.3, y, 0), Vector3(-0.16, y, 0), Vector3(0.16, y, 0), Vector3(0.3, y, 0)]), 0.3, m, 12)
			for x in [-0.33, 0.33]:
				flange(n, Vector3(x, y, 0), Vector3.RIGHT, 0.26, m)
			C.box(n, Vector3(0.3, 0.3, 0.3), m, Vector3(0, y + 0.32, 0), Vector3.ZERO, 0.07)
			rod(n, Vector3(0, y + 0.4, 0), Vector3(0, y + 0.72, 0), 0.045, paint("dark"))
			_wheel(n, Vector3(0, y + 0.74, 0), Vector3.UP, 0.34)
			rod(n, Vector3(long * 0.28, y + 0.2, 0), Vector3(long * 0.28, y + 0.46, 0), 0.025, paint("dark"))
			_gauge(n, Vector3(long * 0.28, y + 0.52, 0), Vector3(0, 0.7, 1))
			for x in [-long / 2.0 + 0.45, long / 2.0 - 0.45]:
				_saddle(n, Vector3(x, y, 0), Vector3.BACK, 0.23)
			size = Vector2(long, 0.75)
		"manifold":
			var long: float = o.get("long", 3.2)
			var m := paint(o.get("paint", "green"))
			_pipe(n, Vector3(-long / 2.0, 0.55, -0.25), Vector3(long / 2.0, 0.55, -0.25), 0.29, m, 99.0)
			for x in [-long / 2.0, long / 2.0]:
				flange(n, Vector3(x, 0.55, -0.25), Vector3.RIGHT, 0.29, m)
			for x in [-long * 0.34, long * 0.34]:
				_saddle(n, Vector3(x, 0.55, -0.25), Vector3.BACK, 0.29)
			for i in 4:
				var x := lerpf(-long / 2.0 + 0.4, long / 2.0 - 0.4, i / 3.0)
				var out := paint(["oxide", "grey", "oxide", "grey"][i])
				tube(n, bends([Vector3(x, 0.72, -0.25), Vector3(x, 1.18, -0.25), Vector3(x, 1.18, 0.45), Vector3(x, 0.0, 0.45)], 0.2), 0.095, out, 10)
				flange(n, Vector3(x, 0.88, -0.25), Vector3.UP, 0.095, out)
				flange(n, Vector3(x, 0.07, 0.45), Vector3.UP, 0.095, out)
				C.box(n, Vector3(0.22, 0.22, 0.22), out, Vector3(x, 0.58, 0.45), Vector3.ZERO, 0.06)
				rod(n, Vector3(x, 0.58, 0.5), Vector3(x, 0.58, 0.68), 0.03, paint("dark"))
				_wheel(n, Vector3(x, 0.58, 0.72), Vector3.BACK, 0.15)
			_gauge(n, Vector3(0, 1.08, -0.25), Vector3(0, 0.6, 1), 0.16)
			rod(n, Vector3(0, 0.8, -0.25), Vector3(0, 1.0, -0.25), 0.03, paint("dark"))
			size = Vector2(long, 1.4)
			solid = [Rect2(-long / 2.0, -0.55, long, 1.25)]
		"pipe_burst":
			var long: float = o.get("long", 3.6)
			var m := paint(o.get("paint", "rusty"))
			var y := 0.85
			_pipe(n, Vector3(-long / 2.0, y, 0), Vector3(-0.35, y, 0), 0.23, m, 1.2)
			tube(n, PackedVector3Array([Vector3(0.3, 0.52, 0.18), Vector3(0.65, 0.33, 0.22), Vector3(1.1, 0.27, 0.16), Vector3(long / 2.0, 0.25, 0.1)]), 0.23, m, 16)
			flange(n, Vector3(1.25, 0.26, 0.14), Vector3.RIGHT, 0.23, m)
			# The torn ends: ragged petals of split steel and the dark inside.
			var rng := RandomNumberGenerator.new()
			rng.seed = 41
			for end in [[Vector3(-0.35, y, 0), Vector3.RIGHT], [Vector3(0.3, 0.52, 0.18), Vector3(-0.85, 0.45, -0.1)]]:
				var from: Vector3 = end[0]
				var d: Vector3 = (end[1] as Vector3).normalized()
				var side := d.cross(Vector3.UP).normalized()
				rod(n, from + d * 0.002, from + d * 0.008, 0.19, paint("void"), 16)
				for i in 9:
					var out := side.rotated(d, i * TAU / 9 + rng.randf() * 0.3)
					var tip := from + out * (0.23 + rng.randf_range(0.0, 0.14)) + d * rng.randf_range(0.04, 0.24)
					strut(n, from + out * 0.215 - d * 0.02, tip, 0.014, m, rng.randf_range(0.06, 0.13))
			_saddle(n, Vector3(-long / 2.0 + 0.4, y, 0), Vector3.BACK, 0.23)
			C.box(n, Vector3(0.6, 0.05, 0.26), paint("dark"), Vector3(0.1, 0.03, -0.55), Vector3(0, 0.6, 0), 0.012)
			strut(n, Vector3(0.05, 0.05, -0.5), Vector3(0.75, 0.16, -0.15), 0.1, paint("dark"))
			C.strew(n, Vector3(0.1, 0, 0.35), 0.75, 12, 0.14, 7, paint("rusty"))
			size = Vector2(long, 1.0)
			solid = [Rect2(-long / 2.0, -0.35, long, 0.75)]
		"pipe_bridge":
			var long: float = o.get("long", 6.0)
			var h: float = o.get("high", 3.4)
			var m := paint(o.get("paint", "green"))
			for x in [-long / 2.0, long / 2.0]:
				_column(n, x, 0, h, m, 0.24)
				beam(n, Vector3(x, h + 0.08, -0.75), Vector3(x, h + 0.08, 0.75), 0.18, 0.12, m)
				for s in [-1.0, 1.0]:
					strut(n, Vector3(x, h - 0.65, s * 0.1), Vector3(x, h - 0.02, s * 0.62), 0.07, m)
			for l in [[-0.5, 0.17, "oxide"], [-0.04, 0.22, "grey"], [0.46, 0.12, "blue"]]:
				var r: float = l[1]
				_pipe(n, Vector3(-long / 2.0 - 0.3, h + 0.17 + r, l[0]), Vector3(long / 2.0 + 0.3, h + 0.17 + r, l[0]), r, paint(l[2]), 2.2)
			size = Vector2(long + 0.6, 1.5)
			solid = [Rect2(-long / 2.0 - 0.25, -0.25, 0.5, 0.5), Rect2(long / 2.0 - 0.25, -0.25, 0.5, 0.5)]
		"duct":
			var long: float = o.get("long", 4.0)
			var h: float = o.get("high", 2.6)
			var m := paint(o.get("paint", "grey"))
			_duct(n, -long / 2.0, long / 2.0, Vector3(0, h, 0.44), 0.6, m)
			for x in [-long * 0.32, long * 0.32]:
				strut(n, Vector3(x, h - 0.37, 0), Vector3(x, h - 0.37, 0.8), 0.08, paint("dark"))
				strut(n, Vector3(x, h - 0.9, 0.02), Vector3(x, h - 0.4, 0.55), 0.055, paint("dark"))
			# A register on the front of one length.
			C.box(n, Vector3(0.52, 0.36, 0.05), paint("dark"), Vector3(0.5, h, 0.76), Vector3.ZERO, 0.012)
			for i in 5:
				C.box(n, Vector3(0.44, 0.035, 0.05), m, Vector3(0.5, h - 0.12 + i * 0.06, 0.79), Vector3(0.6, 0, 0), 0.008)
			size = Vector2(long, 0.8)
			solid = []
		"duct_bend":
			var long: float = o.get("long", 3.0)
			var h: float = o.get("high", 2.6)
			var m := paint(o.get("paint", "grey"))
			var x := long / 2.0 - 0.35
			_duct(n, -long / 2.0, x - 0.35, Vector3(0, h, 0.44), 0.6, m)
			C.box(n, Vector3(0.7, 0.7, 0.7), m, Vector3(x, h, 0.44), Vector3.ZERO, 0.09)
			C.box(n, Vector3(0.6, h - 0.75, 0.6), m, Vector3(x, (h - 0.75) / 2.0 + 0.45, 0.44), Vector3.ZERO, 0.045)
			for y in [h - 0.37, h * 0.55, 0.55]:
				C.box(n, Vector3(0.69, 0.06, 0.69), m, Vector3(x, y, 0.44), Vector3.ZERO, 0.014)
			C.box(n, Vector3(0.82, 0.5, 0.82), paint("dark"), Vector3(x, 0.25, 0.46), Vector3.ZERO, 0.05)
			for i in 4:
				C.box(n, Vector3(0.62, 0.035, 0.07), m, Vector3(x, 0.13 + i * 0.09, 0.87), Vector3(0.6, 0, 0), 0.008)
			strut(n, Vector3(-long * 0.25, h - 0.37, 0), Vector3(-long * 0.25, h - 0.37, 0.8), 0.08, paint("dark"))
			strut(n, Vector3(-long * 0.25, h - 0.9, 0.02), Vector3(-long * 0.25, h - 0.4, 0.55), 0.055, paint("dark"))
			size = Vector2(long, 0.9)
			solid = [Rect2(x - 0.42, 0.0, 0.84, 0.9)]
		"duct_fallen":
			var long: float = o.get("long", 2.8)
			var m := paint(o.get("paint", "grey"))
			for part in [[long * 0.6, Vector3(-long * 0.2, 0.28, -0.05), Vector3(0.14, 0.12, 0.05), 5],
					[long * 0.42, Vector3(long * 0.32, 0.3, 0.22), Vector3(0.6, -0.65, -0.12), 9]]:
				var length := Node3D.new()
				n.add_child(length)
				_crushed(length, part[0], 0.6, m, part[3])
				length.position = part[1]
				length.rotation = part[2]
			C.box(n, Vector3(0.7, 0.03, 0.5), m, Vector3(long * 0.25, 0.03, -0.62), Vector3(0, 0.7, 0), 0.008)
			strut(n, Vector3(-0.4, 0.04, 0.6), Vector3(0.35, 0.04, 0.75), 0.06, paint("dark"))
			strut(n, Vector3(-0.9, 0.04, 0.55), Vector3(-0.65, 0.04, 0.95), 0.05, paint("dark"))
			C.strew(n, Vector3(0.2, 0, 0.1), 1.3, 22, 0.17, 11, paint("rusty"))
			size = Vector2(long, 1.1)
		"vent":
			var w: float = o.get("wide", 1.4)
			var h: float = o.get("high", 1.0)
			var y := 1.5
			var m := paint(o.get("paint", "dark"))
			C.box(n, Vector3(w, h, 0.03), paint("void"), Vector3(0, y, 0.015), Vector3.ZERO, 0.004)
			for s in [-1.0, 1.0]:
				C.box(n, Vector3(w + 0.14, 0.11, 0.17), m, Vector3(0, y + s * h / 2.0, 0.085), Vector3.ZERO, 0.02)
				C.box(n, Vector3(0.11, h - 0.1, 0.17), m, Vector3(s * w / 2.0, y, 0.085), Vector3.ZERO, 0.02)
			var slats := int(h / 0.16)
			for i in slats:
				var bent := 0.17 if i == 2 else 0.0
				C.box(n, Vector3(w - 0.08, 0.018, 0.17), paint("tread"), Vector3(0, y - h / 2.0 + (i + 0.6) * h / slats, 0.08), Vector3(0.7, 0, bent), 0.005)
			_bolts(n, Vector3(0, y, 0.17), w / 2.0 + 0.01, 0.0)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					rod(n, Vector3(sx * w / 2.0, y + sy * h / 2.0, 0.15), Vector3(sx * w / 2.0, y + sy * h / 2.0, 0.2), 0.028, paint("rusty"), 6)
			size = Vector2(w + 0.14, 0.2)
			solid = []
		"fan":
			var w: float = o.get("wide", 1.8)
			var r := w / 2.0 - 0.14
			var y: float = w / 2.0 + o.get("lift", 0.7)
			var m := paint(o.get("paint", "green"))
			C.box(n, Vector3(w, w, 0.03), paint("void"), Vector3(0, y, 0.015), Vector3.ZERO, 0.004)
			for s in [-1.0, 1.0]:
				C.box(n, Vector3(w + 0.1, 0.13, 0.34), m, Vector3(0, y + s * w / 2.0, 0.17), Vector3.ZERO, 0.025)
				C.box(n, Vector3(0.13, w - 0.1, 0.34), m, Vector3(s * w / 2.0, y, 0.17), Vector3.ZERO, 0.025)
			tube(n, _ring_path(Vector3(0, y, 0.22), r, 32), 0.06, m, 10)
			for i in 5:
				if i == 3:
					continue
				var a := i * TAU / 5 + 0.5
				var blade := C.box(n, Vector3(r * 0.86, r * 0.46, 0.025), paint("grey"), Vector3(cos(a), sin(a), 0) * r * 0.52 + Vector3(0, y, 0.12), Vector3.ZERO, 0.008)
				blade.basis = Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, 0.5)
			rod(n, Vector3(0, y, 0.03), Vector3(0, y, 0.24), r * 0.2, paint("dark"), 16)
			for k in [0.5, 1.0]:
				tube(n, _ring_path(Vector3(0, y, 0.33), r * k), 0.016, paint("dark"), 6)
			for i in 8:
				var d := Vector3(cos(i * TAU / 8), sin(i * TAU / 8), 0)
				rod(n, Vector3(0, y, 0.33), Vector3(0, y, 0.33) + d * r * 1.12, 0.018, paint("dark"), 6)
			rod(n, Vector3(0, y, 0.31), Vector3(0, y, 0.37), 0.09, paint("dark"), 12)
			size = Vector2(w + 0.1, 0.4)
			solid = []
		"cowl":
			var w: float = o.get("wide", 0.9)
			var h: float = o.get("high", 1.7)
			var m := paint(o.get("paint", "grey"))
			var r := w * 0.34
			C.box(n, Vector3(w, 0.14, w), paint("dark"), Vector3(0, 0.07, 0), Vector3.ZERO, 0.03)
			_bolts(n, Vector3(0, 0.14, 0), w * 0.39, w * 0.39)
			rod(n, Vector3(0, 0.1, 0), Vector3(0, h - 0.34, 0), r, m, 20)
			for y in [0.24, h * 0.52, h - 0.4]:
				rod(n, Vector3(0, y, 0), Vector3(0, y + 0.07, 0), r + 0.035, m, 20)
			for i in 10:
				var d := Vector3(cos(i * TAU / 10), 0, sin(i * TAU / 10)) * r * 0.9
				rod(n, d + Vector3(0, h - 0.36, 0), d + Vector3(0, h - 0.12, 0), 0.022, paint("dark"), 6)
			rod(n, Vector3(0, h - 0.34, 0), Vector3(0, h - 0.18, 0), r * 0.62, paint("void"), 16)
			var cap := CylinderMesh.new()
			cap.top_radius = 0.1
			cap.bottom_radius = w * 0.6
			cap.height = 0.24
			cap.radial_segments = 20
			cap.rings = 0
			C._node(n, cap, m, Vector3(0, h, 0))
			rod(n, Vector3(0, h + 0.1, 0), Vector3(0, h + 0.17, 0), 0.09, paint("dark"), 10)
			size = Vector2(w, w)
		"column":
			var h: float = o.get("high", 4.0)
			var m := paint(o.get("paint", "oxide"))
			_column(n, 0, 0, h, m, o.get("wide", 0.36))
			for y in [1.3, h - 0.6]:
				C.box(n, Vector3(0.28, 0.05, 0.3), m, Vector3(0, y, 0), Vector3.ZERO, 0.012)
			size = Vector2(0.6, 0.6)
		"girder":
			var long: float = o.get("long", 6.0)
			var h: float = o.get("high", 4.0)
			var m := paint(o.get("paint", "oxide"))
			beam(n, Vector3(-long / 2.0, h, 0), Vector3(long / 2.0, h, 0), 0.46, 0.26, m)
			var count := int(long / 0.9)
			for i in count + 1:
				var x := lerpf(-long / 2.0 + 0.05, long / 2.0 - 0.05, float(i) / count)
				C.box(n, Vector3(0.03, 0.39, 0.23), m, Vector3(x, h, 0), Vector3.ZERO, 0.006)
			for x in [-long / 2.0 + 0.2, 0.0, long / 2.0 - 0.2]:
				C.box(n, Vector3(0.36, 0.28, 0.07), paint("dark"), Vector3(x, h, 0), Vector3.ZERO, 0.012)
				for dx in [-0.11, 0.11]:
					for dy in [-0.08, 0.08]:
						rod(n, Vector3(x + dx, h + dy, -0.06), Vector3(x + dx, h + dy, 0.06), 0.022, paint("rusty"), 6)
			size = Vector2(long, 0.3)
			solid = []
		"truss":
			var long: float = o.get("long", 8.0)
			var h: float = o.get("high", 4.0)
			var m := paint(o.get("paint", "green"))
			var deep := 0.8
			for y in [h, h + deep]:
				C.box(n, Vector3(long, 0.11, 0.16), m, Vector3(0, y, 0), Vector3.ZERO, 0.018)
			var bays := maxi(2, int(long / 0.85))
			for i in bays + 1:
				var x := -long / 2.0 + long / bays * i
				strut(n, Vector3(x, h, 0), Vector3(x, h + deep, 0), 0.07, m)
				if i < bays:
					var flip := i % 2 == 0
					strut(n, Vector3(x, h if flip else h + deep, 0), Vector3(x + long / bays, h + deep if flip else h, 0), 0.065, m)
				for y in [h, h + deep]:
					C.box(n, Vector3(0.24, 0.17, 0.05), paint("dark"), Vector3(clampf(x, -long / 2.0 + 0.12, long / 2.0 - 0.12), y, 0.075), Vector3.ZERO, 0.01)
			size = Vector2(long, 0.2)
			solid = []
		"frame":
			var long: float = o.get("long", 5.0)
			var h: float = o.get("high", 4.0)
			var m := paint(o.get("paint", "oxide"))
			for x in [-long / 2.0, long / 2.0]:
				_column(n, x, 0, h, m, 0.32)
				var s := -signf(x)
				strut(n, Vector3(x + s * 0.12, h - 0.9, 0), Vector3(x + s * 0.95, h, 0), 0.11, m, 0.09)
				C.box(n, Vector3(0.44, 0.34, 0.04), paint("dark"), Vector3(x + s * 0.08, h - 0.1, 0.16), Vector3.ZERO, 0.01)
				for dx in [-0.12, 0.12]:
					for dy in [-0.09, 0.09]:
						rod(n, Vector3(x + s * 0.08 + dx, h - 0.1 + dy, 0.16), Vector3(x + s * 0.08 + dx, h - 0.1 + dy, 0.21), 0.025, paint("rusty"), 6)
			beam(n, Vector3(-long / 2.0 - 0.25, h + 0.17, 0), Vector3(long / 2.0 + 0.25, h + 0.17, 0), 0.34, 0.24, m)
			size = Vector2(long + 0.6, 0.6)
			solid = [Rect2(-long / 2.0 - 0.28, -0.28, 0.56, 0.56), Rect2(long / 2.0 - 0.28, -0.28, 0.56, 0.56)]
		"girder_fallen":
			var long: float = o.get("long", 4.6)
			var m := paint(o.get("paint", "rusty"))
			# One end still rests on a lump of concrete, the other has folded onto the floor.
			C.box(n, Vector3(0.9, 0.62, 0.8), C.mat(0.9, 0.0), Vector3(long * 0.22, 0.31, 0.05), Vector3(0, 0.4, 0), 0.1)
			beam(n, Vector3(-long / 2.0, 0.14, 0.1), Vector3(long * 0.22, 0.8, 0), 0.34, 0.24, m, Vector3(0, 1, 0.35))
			beam(n, Vector3(long * 0.22, 0.8, 0), Vector3(long / 2.0, 0.45, -0.35), 0.34, 0.24, m, Vector3(0, 1, -0.6))
			C.strew(n, Vector3(long * 0.22, 0, 0), 1.0, 16, 0.3, 17)
			for i in 3:
				C.bar(n, Vector3(long * 0.22 - 0.2 + i * 0.2, 0.55, 0.25), Vector3(0.2 * i - 0.2, 0.6, 1), 0.55, 23 + i)
			size = Vector2(long, 1.0)
			solid = [Rect2(-long / 2.0, -0.4, long, 0.85)]
		"catwalk":
			var long: float = o.get("long", 4.0)
			var h: float = o.get("high", 2.4)
			var w: float = o.get("wide", 1.3)
			_deck(n, -long / 2.0, long / 2.0, w, h)
			for s in [-1.0, 1.0]:
				handrail(n, Vector3(-long / 2.0 + 0.04, h, s * (w / 2.0 - 0.03)), Vector3(long / 2.0 - 0.04, h, s * (w / 2.0 - 0.03)), paint(o.get("paint", "green")))
			var legs := [-long / 2.0 + 0.3, long / 2.0 - 0.3]
			var feet: Array[Rect2] = []
			for x: float in legs:
				for s in [-1.0, 1.0]:
					_leg(n, x, s * (w / 2.0 - 0.1), h)
					feet.append(Rect2(x - 0.14, s * (w / 2.0 - 0.1) - 0.14, 0.28, 0.28))
				strut(n, Vector3(x, 0.25, -w / 2.0 + 0.1), Vector3(x, h - 0.2, w / 2.0 - 0.1), 0.05, paint("dark"))
				strut(n, Vector3(x, 0.25, w / 2.0 - 0.1), Vector3(x, h - 0.2, -w / 2.0 + 0.1), 0.05, paint("dark"))
			size = Vector2(long, w)
			solid = feet
		"catwalk_corner":
			var h: float = o.get("high", 2.4)
			var w: float = o.get("wide", 1.3)
			var half := w / 2.0
			_deck(n, -half, half, w, h)
			var m := paint(o.get("paint", "green"))
			handrail(n, Vector3(-half, h, -half + 0.03), Vector3(half - 0.03, h, -half + 0.03), m)
			handrail(n, Vector3(half - 0.03, h, -half + 0.03), Vector3(half - 0.03, h, half), m)
			var feet: Array[Rect2] = []
			for x in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					_leg(n, x * (half - 0.1), z * (half - 0.1), h)
					feet.append(Rect2(x * (half - 0.1) - 0.14, z * (half - 0.1) - 0.14, 0.28, 0.28))
			size = Vector2(w, w)
			solid = feet
		"catwalk_broken":
			var long: float = o.get("long", 4.6)
			var h: float = o.get("high", 2.4)
			var w: float = o.get("wide", 1.3)
			var m := paint(o.get("paint", "green"))
			var stand := -long / 2.0 + 1.5
			_deck(n, -long / 2.0, stand, w, h)
			for s in [-1.0, 1.0]:
				handrail(n, Vector3(-long / 2.0 + 0.04, h, s * (w / 2.0 - 0.03)), Vector3(stand - 0.1, h, s * (w / 2.0 - 0.03)), m)
				_leg(n, -long / 2.0 + 0.3, s * (w / 2.0 - 0.1), h)
				_leg(n, stand - 0.25, s * (w / 2.0 - 0.1), h)
			# The torn length hangs from the break to the floor.
			var fall := Node3D.new()
			n.add_child(fall)
			var run := long / 2.0 - stand
			var drop := h - 0.1
			var slope := sqrt(run * run + drop * drop)
			_deck(fall, 0.0, slope, w, 0.0)
			handrail(fall, Vector3(0.1, 0, -w / 2.0 + 0.03), Vector3(slope * 0.8, 0, -w / 2.0 + 0.03), m)
			fall.position = Vector3(stand, h - 0.04, 0.03)
			fall.rotation = Vector3(0.07, 0, -atan2(drop, run))
			for i in 2:
				var p := Vector3(stand + 0.05, h - 0.1, (i * 2 - 1) * (w / 2.0 - 0.03))
				tube(n, PackedVector3Array([p + Vector3(0, 1.1, 0), p + Vector3(0.3, 0.9, i * 0.2), p + Vector3(0.36, 0.5, i * 0.3)]), 0.034, m, 8)
			C.strew(n, Vector3(long / 2.0 - 0.3, 0, 0.3), 0.9, 12, 0.18, 29, paint("rusty"))
			size = Vector2(long, w)
			solid = [Rect2(-long / 2.0, -w / 2.0, 1.6, w), Rect2(long / 2.0 - 1.2, -w / 2.0, 1.2, w)]
		"stairs":
			var h: float = o.get("high", 2.4)
			var w: float = o.get("wide", 1.3)
			var run := h * 1.25
			var steps := int(round(h / 0.22))
			var m := paint(o.get("paint", "green"))
			var low := Vector3(-run / 2.0, 0.0, 0)
			var top := Vector3(run / 2.0, h, 0)
			for s in [-1.0, 1.0]:
				var side := Vector3(0, 0, s * (w / 2.0 - 0.03))
				strut(n, low + side + Vector3(0.08, 0.08, 0), top + side + Vector3(0, -0.04, 0), 0.22, paint("dark"), 0.06)
				var a := low + side + Vector3(0.2, 0.15, 0)
				var b := top + side
				for i in 4:
					var p := a.lerp(b, i / 3.0)
					rod(n, p, p + Vector3.UP * 1.0, 0.038, m, 8)
				rod(n, a + Vector3.UP, b + Vector3.UP, 0.05, m, 10)
				rod(n, a + Vector3.UP * 0.55, b + Vector3.UP * 0.55, 0.03, m, 8)
				_leg(n, run / 2.0 - 0.12, s * (w / 2.0 - 0.1), h)
			for i in steps:
				var f := (i + 1.0) / steps
				var x := -run / 2.0 + run * f - run / steps / 2.0
				var y := h * f
				grating(n, x - run / steps / 2.0, x + run / steps / 2.0 + 0.03, -w / 2.0 + 0.07, w / 2.0 - 0.07, y, paint("tread"), 0.09)
				C.box(n, Vector3(0.07, 0.06, w - 0.1), paint("grey"), Vector3(x - run / steps / 2.0, y - 0.022, 0), Vector3.ZERO, 0.014)
			size = Vector2(run + 0.1, w)
		"ladder":
			var h: float = o.get("high", 3.4)
			var m := paint(o.get("paint", "oxide"))
			for x in [-0.26, 0.26]:
				tube(n, bends([Vector3(x, 0.0, 0.17), Vector3(x, h + 0.9, 0.17), Vector3(x, h + 0.9, -0.05)], 0.14), 0.034, m, 8)
				for y in [0.5, h * 0.5, h - 0.15]:
					strut(n, Vector3(x, y, 0), Vector3(x, y, 0.17), 0.05, paint("dark"))
			var rungs := int((h + 0.5) / 0.3)
			for i in rungs:
				rod(n, Vector3(-0.26, 0.28 + i * 0.3, 0.17), Vector3(0.26, 0.28 + i * 0.3, 0.17), 0.02, paint("grey"), 6)
			var hoops := 4
			var first := 2.1
			var path_x := []
			for i in hoops:
				var y := lerpf(first, h + 0.6, i / float(hoops - 1))
				var hoop := PackedVector3Array()
				for k in 15:
					var a := PI * k / 14.0
					hoop.append(Vector3(cos(a) * 0.42, y, 0.17 + sin(a) * 0.66))
				tube(n, hoop, 0.024, m, 6)
			for a in [PI * 0.25, PI * 0.5, PI * 0.75]:
				path_x = [Vector3(cos(a) * 0.42, first, 0.17 + sin(a) * 0.66), Vector3(cos(a) * 0.42, h + 0.6, 0.17 + sin(a) * 0.66)]
				rod(n, path_x[0], path_x[1], 0.016, m, 6)
			size = Vector2(0.9, 0.85)
			solid = [Rect2(-0.4, 0.0, 0.8, 0.45)]
		"rail":
			var long: float = o.get("long", 3.0)
			handrail(n, Vector3(-long / 2.0, 0, 0), Vector3(long / 2.0, 0, 0), paint(o.get("paint", "green")))
			size = Vector2(long, 0.14)
		"rail_bent":
			var long: float = o.get("long", 3.4)
			var m := paint(o.get("paint", "green"))
			var half := long / 2.0
			handrail(n, Vector3(-half, 0, 0), Vector3(-half + 1.0, 0, 0), m)
			handrail(n, Vector3(half - 0.7, 0, 0), Vector3(half, 0, 0), m, false)
			for l in [[1.05, 0.62, 0.62, 0.036], [0.58, 0.3, 0.42, 0.022]]:
				tube(n, bends([Vector3(-half + 1.0, l[0], 0), Vector3(-0.1, l[1], l[2]), Vector3(half - 0.9, float(l[1]) + 0.12, 0.3)], 0.35), l[3], m, 8)
			rod(n, Vector3(-0.15, 0, 0.05), Vector3(-0.05, 0.62, 0.6), 0.028, m, 8)
			strut(n, Vector3(-0.2, 0.05, 0.2), Vector3(0.75, 0.05, 0.75), 0.018, m, 0.14)
			size = Vector2(long, 0.9)
			solid = [Rect2(-half, -0.1, long, 0.5)]
		"fence":
			var long: float = o.get("long", 3.0)
			var h: float = o.get("high", 2.2)
			var m := paint(o.get("paint", "dark"))
			var bays := maxi(1, int(round(long / 1.5)))
			for i in bays + 1:
				var x := -long / 2.0 + long / bays * i
				C.box(n, Vector3(0.1, h, 0.1), paint("green"), Vector3(x, h / 2.0, 0), Vector3.ZERO, 0.018)
				C.box(n, Vector3(0.22, 0.04, 0.22), m, Vector3(x, 0.02, 0), Vector3.ZERO, 0.01)
			for y in [0.18, h - 0.06]:
				C.box(n, Vector3(long, 0.08, 0.07), paint("green"), Vector3(0, y, 0), Vector3.ZERO, 0.015)
			var bars := int(long / 0.16)
			for i in bars:
				var x := -long / 2.0 + long / bars * (i + 0.5)
				rod(n, Vector3(x, 0.2, 0), Vector3(x, h - 0.06, 0), 0.012, m, 5)
			for y in [h * 0.38, h * 0.68]:
				C.box(n, Vector3(long, 0.035, 0.035), m, Vector3(0, y, 0.015), Vector3.ZERO, 0.008)
			size = Vector2(long, 0.22)
		"grate", "grate_open":
			var long: float = o.get("long", 3.0)
			var w: float = o.get("wide", 1.2)
			var m := paint(o.get("paint", "dark"))
			var x := long / 2.0
			var z := w / 2.0
			C.box(n, Vector3(long - 0.06, 0.02, w - 0.06), paint("void"), Vector3(0, 0.008, 0), Vector3.ZERO, 0.004)
			for s in [-1.0, 1.0]:
				C.box(n, Vector3(long + 0.16, 0.075, 0.11), paint("grey"), Vector3(0, 0.035, s * z), Vector3.ZERO, 0.018)
				C.box(n, Vector3(0.11, 0.075, w - 0.08), paint("grey"), Vector3(s * x, 0.035, 0), Vector3.ZERO, 0.018)
			var covers := maxi(1, int(round(long / 1.0)))
			var each := long / covers
			for i in covers:
				var a := -x + each * i + 0.06
				var b := a + each - 0.12
				var open := kind == "grate_open" and i == covers / 2
				var cover := Node3D.new()
				n.add_child(cover)
				grating(cover, a, b, -z + 0.07, z - 0.07, 0.07, paint("tread"), 0.085)
				for edge in [a, b]:
					C.box(cover, Vector3(0.04, 0.055, w - 0.14), m, Vector3(edge, 0.042, 0), Vector3.ZERO, 0.01)
				if open:
					# Lifted out and left lying half over its own frame.
					cover.position = Vector3(0.12, 0.12, w * 0.74)
					cover.rotation = Vector3(-0.17, 0.2, 0)
			size = Vector2(long + 0.16, w + 0.1)
			solid = []
		_:
			push_error("no metal piece called " + kind)
	n.set_meta("size", size)
	if solid != null:
		var parts: Array[Rect2] = []
		parts.assign(solid)
		n.set_meta("rects", parts)
	if join:
		_join(n)
	return n
