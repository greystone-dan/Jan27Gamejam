extends RefCounted
# Our own factory machinery, built from numbers in the same way as the concrete kit. A machine is
# a Node3D standing on the floor at its middle, its working side toward +Z. Meta "size" is the
# ground rectangle it fills and "rects" the solid parts, so Concrete.rects() works on it too.
#
#   var m := Machines.piece("press", self, Vector3(3, 0, 2))
#   Machines.run(m, time)          # works its moving parts
#
# Moving parts carry meta "moving", so a level joining up still meshes can
# leave them alone; piece() has already joined up the rest (join: false to skip). The half-built
# robots are made from the same parts as the enemy robots.
const C := preload("res://scripts/concrete.gd")
const S := preload("res://scripts/surface.gd")
const Robots := preload("res://scripts/machine.gd")
const Weld := preload("res://scripts/weld.gd")
const STRIPES := preload("res://shaders/stripes.gdshader")
const FIRE := preload("res://shaders/firebox.gdshader")
const WEAR := preload("res://assets/art/surfaces/wear_noise.png")

const KINDS := {
	"arm": "assembly arm on a bolted plinth, gripper or welding torch (tool, pose)",
	"rail_arm": "arm hanging from an overhead rail (long, high)",
	"conveyor": "belt conveyor with a drive motor and parts riding it (long, parts)",
	"turn": "quarter turn of roller conveyor",
	"hopper": "feed hopper on legs, full of scrap, with a chute",
	"press": "four-column hydraulic press with a half-pressed plate",
	"stamp": "stamping press with a flywheel",
	"furnace": "brick melt furnace with a lit mouth and a chimney (light)",
	"ladle": "pouring ladle of molten metal in a tipping frame",
	"crane": "bridge crane with a magnet carrying a robot body (long, high, deep)",
	"cradle": "upright build cradle holding a half-built robot",
	"table": "assembly table with a robot body and two small arms",
	"vat": "coating vat with a hoist frame over it",
}

static var _mats := {}

# ---------------- materials ----------------

static func _paint(name: String, color: Color, metal := 0.25, rough := 0.58, rust := 0.42, grime := 0.75, scuffs := 0.55) -> ShaderMaterial:
	return S.worn("mach_" + name, color, metal, rough, {"rust": rust, "grime": grime, "scuffs": scuffs, "bumps": 0.25, "scale": 1.6})

static func yellow() -> ShaderMaterial:
	return _paint("yellow", Color(0.5, 0.3, 0.045))

static func red() -> ShaderMaterial:
	return _paint("red", Color(0.28, 0.065, 0.035))

static func green() -> ShaderMaterial:
	return _paint("green", Color(0.18, 0.28, 0.21))

static func blue() -> ShaderMaterial:
	return _paint("blue", Color(0.15, 0.23, 0.31))

static func dark() -> ShaderMaterial:
	return _paint("dark", Color(0.11, 0.11, 0.115), 0.5, 0.5, 0.35, 0.6, 0.45)

static func steel() -> ShaderMaterial:
	return _paint("steel", Color(0.3, 0.29, 0.275), 0.6, 0.46, 0.4, 0.65, 0.65)

# Fresh off the line, not yet painted.
static func primer() -> ShaderMaterial:
	return _paint("primer", Color(0.43, 0.41, 0.36), 0.35, 0.5, 0.18, 0.55, 0.5)

static func chrome() -> ShaderMaterial:
	return _paint("chrome", Color(0.55, 0.55, 0.53), 0.95, 0.24, 0.08, 0.45, 0.3)

static func rust() -> ShaderMaterial:
	return _paint("rust", Color(0.17, 0.085, 0.045), 0.35, 0.82, 0.9, 0.7, 0.4)

static func rubber() -> ShaderMaterial:
	return _paint("rubber", Color(0.035, 0.033, 0.03), 0.0, 0.85, 0.0, 0.5, 0.25)

static func brass() -> ShaderMaterial:
	return _paint("brass", Color(0.36, 0.24, 0.08), 0.85, 0.4, 0.15, 0.6, 0.4)

static func brick(i: int) -> ShaderMaterial:
	var tones := [Color(0.24, 0.09, 0.05), Color(0.19, 0.075, 0.045), Color(0.27, 0.13, 0.075)]
	return _paint("brick%d" % i, tones[i], 0.0, 0.9, 0.0, 0.85, 0.15)

static func stripes() -> ShaderMaterial:
	if not _mats.has("stripes"):
		var m := ShaderMaterial.new()
		m.shader = STRIPES
		m.set_shader_parameter("wear", WEAR)
		_mats["stripes"] = m
	return _mats["stripes"]

static func glow(color: Color, power := 2.0) -> StandardMaterial3D:
	var key := "glow%s%.1f" % [color.to_html(), power]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color.darkened(0.6)
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = power
		m.roughness = 0.35
		_mats[key] = m
	return _mats[key]

static func fire() -> ShaderMaterial:
	if not _mats.has("fire"):
		var m := ShaderMaterial.new()
		m.shader = FIRE
		_mats["fire"] = m
	return _mats["fire"]

static func molten() -> ShaderMaterial:
	if not _mats.has("molten"):
		var m := ShaderMaterial.new()
		m.shader = FIRE
		m.set_shader_parameter("flat_pool", true)
		_mats["molten"] = m
	return _mats["molten"]

# ---------------- shapes ----------------

static func group(parent: Node, at := Vector3.ZERO, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation = rot
	parent.add_child(n)
	return n

static func _mesh(parent: Node, mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func box(p: Node, size: Vector3, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, bevel := 0.025) -> MeshInstance3D:
	return C.box(p, size, m, pos, rot, bevel)

# A round piece standing on +Y about its middle, turned from a profile of (radius, height).
static func lathe(profile: PackedVector2Array, sides := 16) -> ArrayMesh:
	var key := "lathe%s%d" % [profile, sides]
	if _mats.has(key):
		return _mats[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var a := profile[i]
		var b := profile[i + 1]
		var d := (b - a).normalized()
		var out := Vector2(d.y, -d.x)  # (outward, up) for a profile walked bottom to top
		for s in sides:
			var t0 := s * TAU / sides
			var t1 := (s + 1) * TAU / sides
			var quad := [[a, t0], [a, t1], [b, t1], [b, t0]]
			for k: int in [0, 1, 2, 0, 2, 3]:
				var p: Vector2 = quad[k][0]
				var t: float = quad[k][1]
				st.set_normal(Vector3(cos(t) * out.x, out.y, sin(t) * out.x).normalized())
				st.add_vertex(Vector3(cos(t) * p.x, p.y, sin(t) * p.x))
	var mesh := st.commit()
	_mats[key] = mesh
	return mesh

# A chamfered cylinder. axis is "x", "y" or "z".
static func cyl(p: Node, r: float, long: float, m: Material, pos := Vector3.ZERO, axis := "y", sides := 16) -> MeshInstance3D:
	var k := minf(0.025, minf(r, long) * 0.25)
	var h := long / 2.0
	var mesh := lathe(PackedVector2Array([Vector2(0.001, -h), Vector2(r - k, -h), Vector2(r, -h + k), Vector2(r, h - k), Vector2(r - k, h), Vector2(0.001, h)]), sides)
	var rot := Vector3.ZERO
	if axis == "x":
		rot = Vector3(0, 0, -PI / 2)
	elif axis == "z":
		rot = Vector3(PI / 2, 0, 0)
	return _mesh(p, mesh, m, pos, rot)

static func _aim(n: Node3D, dir: Vector3) -> void:
	var y := dir.normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.95 else Vector3.RIGHT).normalized()
	n.basis = Basis(x, y, x.cross(y))

# A round rod from a to b.
static func rod(p: Node, a: Vector3, b: Vector3, r: float, m: Material, sides := 10) -> MeshInstance3D:
	var n := cyl(p, r, a.distance_to(b), m, (a + b) / 2.0, "y", sides)
	_aim(n, b - a)
	return n

# A square bar from a to b.
static func strut(p: Node, a: Vector3, b: Vector3, thick: float, m: Material) -> MeshInstance3D:
	var n := box(p, Vector3(thick, a.distance_to(b), thick), m, (a + b) / 2.0, Vector3.ZERO, thick * 0.15)
	_aim(n, b - a)
	return n

# A hydraulic ram: fat sleeve from a, bright shaft to b, eyes at both ends.
static func ram(p: Node, a: Vector3, b: Vector3, r := 0.06) -> void:
	var mid := a.lerp(b, 0.58)
	rod(p, a, mid, r, dark())
	rod(p, mid - (b - a).normalized() * 0.03, mid + (b - a).normalized() * 0.05, r * 1.18, steel())
	rod(p, mid, b, r * 0.55, chrome())
	for e: Vector3 in [a, b]:
		cyl(p, r * 0.9, r * 2.6, steel(), e, "x", 10)

# A pipe or hose along a smooth curve through the points.
static func hose(p: Node, points: Array, r: float, m: Material) -> void:
	var path: Array[Vector3] = []
	for i in points.size() - 1:
		var a: Vector3 = points[maxi(0, i - 1)]
		var b: Vector3 = points[i]
		var c: Vector3 = points[i + 1]
		var d: Vector3 = points[mini(points.size() - 1, i + 2)]
		for k in 6:
			path.append(b.cubic_interpolate(c, a, d, k / 6.0))
	path.append(points[-1])
	for i in path.size() - 1:
		var dir := (path[i + 1] - path[i]).normalized()
		rod(p, path[i] - dir * r * 0.35, path[i + 1] + dir * r * 0.35, r, m, 8)

# A steel I beam from a to b, its web upright.
static func ibeam(p: Node, a: Vector3, b: Vector3, high: float, wide: float, m: Material) -> void:
	var d := b - a
	var g := group(p, (a + b) / 2.0)
	g.basis = Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)
	var long := d.length()
	for s in [-1.0, 1.0]:
		box(g, Vector3(wide, high * 0.14, long), m, Vector3(0, s * high * 0.43, 0), Vector3.ZERO, 0.008)
	box(g, Vector3(wide * 0.22, high * 0.76, long), m, Vector3.ZERO, Vector3.ZERO, 0.005)

# Bolt heads in a ring, on a face looking along axis.
static func bolts(p: Node, at: Vector3, r: float, count: int, axis := "y", size := 0.035) -> void:
	for i in count:
		var t := i * TAU / count + 0.3
		var off := Vector3(cos(t) * r, 0, sin(t) * r)
		if axis == "z":
			off = Vector3(cos(t) * r, sin(t) * r, 0)
		elif axis == "x":
			off = Vector3(0, sin(t) * r, cos(t) * r)
		cyl(p, size, size * 1.4, steel(), at + off, axis, 6)

# A bolted foot plate.
static func foot(p: Node, at: Vector3, w: float, d: float) -> void:
	box(p, Vector3(w, 0.07, d), dark(), at + Vector3(0, 0.035, 0))
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			cyl(p, 0.035, 0.06, steel(), at + Vector3(x * (w / 2.0 - 0.07), 0.09, z * (d / 2.0 - 0.07)), "y", 6)

static func lamp(p: Node, at: Vector3, color: Color, size := 0.07) -> void:
	cyl(p, size * 1.25, size * 0.8, dark(), at, "y", 10)
	cyl(p, size, size * 1.3, glow(color, 1.8), at + Vector3(0, size * 0.9, 0), "y", 10)
	for i in 3:
		rod(p, at + Vector3(cos(i * TAU / 3) * size * 1.15, size * 0.3, sin(i * TAU / 3) * size * 1.15), at + Vector3(0, size * 2.1, 0), 0.007, steel(), 5)

# A round pressure gauge facing +Z.
static func gauge(p: Node, at: Vector3, r := 0.09, needle := 0.6) -> void:
	cyl(p, r, 0.06, brass(), at, "z")
	cyl(p, r * 0.8, 0.065, _paint("dial", Color(0.5, 0.48, 0.4), 0.0, 0.4, 0.0, 0.6, 0.1), at, "z")
	var tip := Vector3(sin(needle * 4.0 - 2.0), cos(needle * 4.0 - 2.0), 0) * r * 0.65
	rod(p, at + Vector3(0, 0, 0.04), at + tip + Vector3(0, 0, 0.04), 0.006, red(), 5)

# A cabinet with a lit screen and buttons, facing +Z.
static func controls(p: Node, at: Vector3, turn := 0.0) -> void:
	var g := group(p, at, Vector3(0, turn, 0))
	box(g, Vector3(0.12, 0.9, 0.12), dark(), Vector3(0, 0.45, 0))
	foot(g, Vector3.ZERO, 0.4, 0.34)
	var head := group(g, Vector3(0, 1.05, 0.02), Vector3(-0.35, 0, 0))
	box(head, Vector3(0.56, 0.4, 0.2), green())
	box(head, Vector3(0.3, 0.2, 0.02), glow(Color(0.25, 1.0, 0.45), 0.8), Vector3(-0.08, 0.05, 0.105))
	for i in 3:
		cyl(head, 0.028, 0.05, [red(), yellow(), steel()][i], Vector3(0.17, 0.11 - i * 0.09, 0.11), "z", 8)
	for i in 4:
		box(head, Vector3(0.05, 0.035, 0.02), steel(), Vector3(-0.2 + i * 0.08, -0.12, 0.105))

static func chain(p: Node, from: Vector3, long: float) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.032
	torus.outer_radius = 0.062
	torus.rings = 10
	torus.ring_segments = 6
	for i in int(long / 0.085):
		var n := _mesh(p, torus, steel(), from - Vector3(0, i * 0.085 + 0.04, 0))
		n.rotation = Vector3(PI / 2, 0, 0) if i % 2 == 0 else Vector3(0, 0, PI / 2)
		n.scale = Vector3(1.0, 1.0, 1.0)

# ---------------- robot parts ----------------

# One mesh from an enemy robot, as bare unpainted metal or in a factory paint.
static func part(p: Node, kind: String, name: String, pos: Vector3, rot := Vector3.ZERO, m: Material = null) -> MeshInstance3D:
	var lib: Dictionary = Robots._load(kind)
	return _mesh(p, lib[name + "~"], m if m else steel(), pos, rot)

# A robot as far as the line got with it. Hips at the origin, facing +Z.
# stage 0: spine and hips; 1: + chest; 2: + head and one arm; legs says how many are on.
static func half_robot(p: Node, at: Vector3, stage := 2, legs := 1) -> Node3D:
	var g := group(p, at, Vector3(0, PI, 0))
	part(g, "gunner", "hips", Vector3.ZERO, Vector3.ZERO, primer())
	rod(g, Vector3.ZERO, Vector3(0, 0.32, 0), 0.05, dark())
	for i in 5:
		cyl(g, 0.085, 0.04, steel(), Vector3(0, 0.08 + i * 0.055, 0))
	if stage >= 1:
		part(g, "gunner", "torso", Vector3(0, 0.3, 0), Vector3.ZERO, primer())
		for s in [-1.0, 1.0]:
			cyl(g, 0.09, 0.1, dark(), Vector3(s * 0.38, 0.98, 0), "x")
	if stage >= 2:
		part(g, "gunner", "head", Vector3(0, 1.15, 0), Vector3.ZERO, primer())
		# One arm on, one waiting.
		rod(g, Vector3(0.44, 0.98, 0), Vector3(0.56, 0.55, 0), 0.055, steel())
		cyl(g, 0.07, 0.16, dark(), Vector3(0.56, 0.55, 0), "x")
		rod(g, Vector3(0.56, 0.55, 0), Vector3(0.58, 0.16, -0.1), 0.045, chrome())
		for s in [-1.0, 1.0]:
			rod(g, Vector3(0.58 + s * 0.03, 0.16, -0.1), Vector3(0.58 + s * 0.07, 0.02, -0.14), 0.018, dark(), 6)
		# Loose wires where the other should be.
		for i in 3:
			hose(g, [Vector3(-0.44, 0.98, 0), Vector3(-0.52 - i * 0.03, 0.82, -0.05 + i * 0.05), Vector3(-0.5 - i * 0.05, 0.68 - i * 0.06, -0.02 + i * 0.04)], 0.012, [red(), brass(), blue()][i])
	for i in legs:
		var s := -1.0 if i == 0 else 1.0
		part(g, "gunner", "thigh", Vector3(s * 0.2, -0.05, 0), Vector3(PI, 0, 0), primer())
		part(g, "gunner", "shin", Vector3(s * 0.2, -0.54, 0), Vector3(PI, 0, 0), primer())
		part(g, "gunner", "foot", Vector3(s * 0.2, -1.1, 0.02), Vector3.ZERO, primer())
	if legs < 2:
		cyl(g, 0.07, 0.12, dark(), Vector3(0.2, -0.05, 0), "x")
	return g

# ---------------- arms ----------------

# Three joints and a wrist on a turntable, reaching toward +Z. Returns the turntable, which
# carries its joints as meta so run() and pose() can move them.
static func _arm(parent: Node, at: Vector3, tool: String, scale_ := 1.0, paint: Material = null, hung := false) -> Node3D:
	var coat: Material = paint if paint else yellow()
	var root := group(parent, at)
	if hung:
		root.rotation.z = PI
	root.scale = Vector3.ONE * scale_
	var turret := group(root)
	turret.set_meta("moving", true)
	cyl(turret, 0.42, 0.14, dark(), Vector3(0, 0.07, 0), "y", 20)
	bolts(turret, Vector3(0, 0.15, 0), 0.34, 8)
	cyl(turret, 0.3, 0.3, coat, Vector3(0, 0.28, 0), "y", 18)
	for s in [-1.0, 1.0]:
		box(turret, Vector3(0.13, 0.52, 0.42), coat, Vector3(s * 0.25, 0.62, 0), Vector3.ZERO, 0.06)
	box(turret, Vector3(0.34, 0.26, 0.3), dark(), Vector3(0, 0.52, -0.3), Vector3.ZERO, 0.05)  # motor

	var shoulder := group(turret, Vector3(0, 0.74, 0))
	cyl(shoulder, 0.17, 0.72, steel(), Vector3.ZERO, "x", 18)
	for s in [-1.0, 1.0]:
		cyl(shoulder, 0.1, 0.05, red(), Vector3(s * 0.375, 0, 0), "x")
		bolts(shoulder, Vector3(s * 0.4, 0, 0), 0.07, 5, "x", 0.018)
	box(shoulder, Vector3(0.28, 1.45, 0.3), coat, Vector3(0, 0.72, 0), Vector3.ZERO, 0.09)
	box(shoulder, Vector3(0.3, 0.5, 0.18), dark(), Vector3(0, 0.6, 0), Vector3.ZERO, 0.03)
	box(shoulder, Vector3(0.295, 0.14, 0.315), stripes(), Vector3(0, 1.05, 0), Vector3.ZERO, 0.02)
	ram(shoulder, Vector3(0, -0.06, -0.34), Vector3(0, 0.95, -0.2), 0.065)
	box(shoulder, Vector3(0.1, 0.12, 0.14), dark(), Vector3(0, 0.95, -0.17))

	var elbow := group(shoulder, Vector3(0, 1.45, 0))
	cyl(elbow, 0.15, 0.46, dark(), Vector3.ZERO, "x", 18)
	for s in [-1.0, 1.0]:
		cyl(elbow, 0.08, 0.05, red(), Vector3(s * 0.25, 0, 0), "x")
	box(elbow, Vector3(0.3, 0.32, 0.34), coat, Vector3(0, 0.02, 0), Vector3.ZERO, 0.08)
	box(elbow, Vector3(0.19, 1.05, 0.2), coat, Vector3(0, 0.62, 0), Vector3.ZERO, 0.055)
	cyl(elbow, 0.11, 0.3, steel(), Vector3(0, -0.24, 0), "y")  # counterweight motor
	hose(elbow, [Vector3(0.17, -0.1, -0.12), Vector3(0.2, 0.3, -0.2), Vector3(0.13, 0.75, -0.14), Vector3(0.08, 1.1, -0.06)], 0.028, rubber())
	hose(elbow, [Vector3(-0.17, -0.1, -0.12), Vector3(-0.2, 0.35, -0.18), Vector3(-0.1, 1.05, -0.1)], 0.02, red())

	var wrist := group(elbow, Vector3(0, 1.18, 0))
	cyl(wrist, 0.09, 0.28, dark(), Vector3.ZERO, "x")
	cyl(wrist, 0.075, 0.2, steel(), Vector3(0, 0.12, 0))
	cyl(wrist, 0.13, 0.05, steel(), Vector3(0, 0.235, 0))
	bolts(wrist, Vector3(0, 0.27, 0), 0.095, 6, "y", 0.016)
	if tool == "weld":
		box(wrist, Vector3(0.14, 0.16, 0.14), dark(), Vector3(0, 0.33, 0))
		hose(wrist, [Vector3(0, 0.38, 0), Vector3(0, 0.5, 0.02), Vector3(0, 0.6, 0.1)], 0.033, brass())
		rod(wrist, Vector3(0, 0.6, 0.1), Vector3(0, 0.66, 0.17), 0.012, chrome(), 6)
		box(wrist, Vector3(0.026, 0.026, 0.026), glow(Color(0.55, 0.75, 1.0), 4.0), Vector3(0, 0.665, 0.175))
		hose(wrist, [Vector3(-0.06, 0.3, -0.06), Vector3(-0.13, 0.15, -0.16), Vector3(-0.08, -0.15, -0.16)], 0.018, rubber())
	else:
		box(wrist, Vector3(0.34, 0.08, 0.14), dark(), Vector3(0, 0.3, 0))
		for s in [-1.0, 1.0]:
			box(wrist, Vector3(0.055, 0.24, 0.1), steel(), Vector3(s * 0.15, 0.45, 0))
			box(wrist, Vector3(0.09, 0.055, 0.1), steel(), Vector3(s * 0.12, 0.575, 0))
			box(wrist, Vector3(0.015, 0.16, 0.07), rubber(), Vector3(s * 0.115, 0.46, 0))
	for g: Node3D in [shoulder, elbow, wrist]:
		g.set_meta("moving", true)
	turret.set_meta("joints", [turret, shoulder, elbow, wrist])
	return turret

# yaw turns the whole arm; the others tip each joint forward, in radians.
static func pose(turret: Node3D, yaw: float, shoulder: float, elbow: float, wrist: float) -> void:
	var j: Array = turret.get_meta("joints")
	j[0].rotation.y = yaw
	j[1].rotation.x = shoulder
	j[2].rotation.x = elbow
	j[3].rotation.x = wrist

# ---------------- the machines ----------------

static func piece(kind: String, parent: Node, at: Vector3, turn := 0.0, o := {}) -> Node3D:
	var n := Node3D.new()
	n.name = kind
	n.set_meta("kind", kind)
	n.position = at
	n.rotation.y = deg_to_rad(turn)
	parent.add_child(n)
	var size := Vector2.ONE
	match kind:
		"arm":
			C.box(n, Vector3(1.4, 0.34, 1.4), C.mat(0.8, 0.0), Vector3(0, 0.17, 0), Vector3.ZERO, 0.09)
			for s in [-1.0, 1.0]:
				box(n, Vector3(1.22, 0.07, 0.1), dark(), Vector3(0, 0.35, s * 0.58))
				box(n, Vector3(0.1, 0.07, 1.06), dark(), Vector3(s * 0.58, 0.35, 0))
			bolts(n, Vector3(0, 0.35, 0), 0.56, 6, "y", 0.04)
			var a := _arm(n, Vector3(0, 0.34, 0), o.get("tool", "grip"), 1.0, red() if o.get("tool", "grip") == "weld" else yellow())
			var p: Array = o.get("pose", [0.0, 0.25, 1.35, 0.7])
			pose(a, p[0], p[1], p[2], p[3])
			n.set_meta("arm", a)
			n.set_meta("rest", p)
			size = Vector2(1.4, 1.4)
		"rail_arm":
			var long: float = o.get("long", 5.0)
			var h: float = o.get("high", 4.3)
			for x in [-long / 2.0, long / 2.0]:
				C.box(n, Vector3(0.6, 0.3, 0.9), C.mat(0.8, 0.0), Vector3(x, 0.15, 0), Vector3.ZERO, 0.07)
				ibeam(n, Vector3(x, 0.3, 0), Vector3(x, h, 0), 0.26, 0.22, green())
				foot(n, Vector3(x, 0.3, 0), 0.46, 0.46)
				strut(n, Vector3(x, h - 0.7, 0), Vector3(x - signf(x) * 0.65, h - 0.12, 0), 0.09, green())
			ibeam(n, Vector3(-long / 2.0 - 0.3, h + 0.12, 0), Vector3(long / 2.0 + 0.3, h + 0.12, 0), 0.34, 0.3, green())
			# The toothed rack the carriage drives along.
			for i in int(long / 0.16):
				box(n, Vector3(0.07, 0.06, 0.05), steel(), Vector3(-long / 2.0 + 0.1 + i * 0.16, h + 0.13, 0.19))
			var car := group(n, Vector3(long * 0.08, h - 0.12, 0))
			car.set_meta("moving", true)
			box(car, Vector3(0.9, 0.24, 0.6), dark(), Vector3(0, 0.02, 0), Vector3.ZERO, 0.05)
			box(car, Vector3(0.92, 0.1, 0.62), stripes(), Vector3(0, -0.06, 0))
			cyl(car, 0.13, 0.3, blue(), Vector3(-0.28, 0.25, 0.28), "x")
			cyl(car, 0.09, 0.1, steel(), Vector3(-0.05, 0.25, 0.24), "z")
			var a := _arm(car, Vector3(0, -0.1, 0), o.get("tool", "weld"), 1.0, yellow(), true)
			pose(a, 0.0, 0.5, 1.15, 0.55)
			n.set_meta("arm", a)
			n.set_meta("rest", [0.0, 0.5, 1.15, 0.55])
			n.set_meta("car", car)
			lamp(n, Vector3(-long / 2.0, h + 0.3, 0), Color(1.0, 0.45, 0.05))
			hose(n, [Vector3(-long / 2.0, h + 0.3, -0.2), Vector3(-long * 0.25, h - 0.12, -0.24), Vector3(long * 0.08 - 0.3, h + 0.05, -0.3)], 0.03, rubber())
			n.set_meta("rects", [Rect2(-long / 2.0 - 0.3, -0.45, 0.6, 0.9), Rect2(long / 2.0 - 0.3, -0.45, 0.6, 0.9)])
			size = Vector2(long + 0.6, 0.9)
		"conveyor":
			var long: float = o.get("long", 5.0)
			var h := 0.72
			for s in [-1.0, 1.0]:
				box(n, Vector3(long, 0.26, 0.08), green(), Vector3(0, h - 0.05, s * 0.52), Vector3.ZERO, 0.02)
				box(n, Vector3(long, 0.05, 0.12), steel(), Vector3(0, h + 0.1, s * 0.53))
				for i in int(long / 0.4):
					cyl(n, 0.022, 0.03, steel(), Vector3(-long / 2.0 + 0.2 + i * 0.4, h - 0.05, s * 0.57), "z", 6)
			for x in [-long / 2.0 + 0.35, 0.0, long / 2.0 - 0.35]:
				for s in [-1.0, 1.0]:
					box(n, Vector3(0.1, h - 0.2, 0.1), dark(), Vector3(x, (h - 0.2) / 2.0, s * 0.46))
					foot(n, Vector3(x, 0, s * 0.46), 0.24, 0.22)
				box(n, Vector3(0.08, 0.08, 0.92), dark(), Vector3(x, 0.24, 0))
			strut(n, Vector3(-long / 2.0 + 0.35, 0.24, -0.46), Vector3(0, h - 0.2, -0.46), 0.05, dark())
			strut(n, Vector3(long / 2.0 - 0.35, 0.24, -0.46), Vector3(0, h - 0.2, -0.46), 0.05, dark())
			# The belt, its end drums, and the seams that show it moving.
			box(n, Vector3(long - 0.24, 0.05, 0.9), rubber(), Vector3(0, h + 0.03, 0))
			box(n, Vector3(long - 0.24, 0.04, 0.9), rubber(), Vector3(0, h - 0.16, 0))
			for x in [-long / 2.0 + 0.12, long / 2.0 - 0.12]:
				cyl(n, 0.125, 0.9, rubber(), Vector3(x, h - 0.07, 0), "z", 18)
				cyl(n, 0.055, 1.18, chrome(), Vector3(x, h - 0.07, 0), "z", 10)
			var belt := group(n)
			belt.set_meta("moving", true)
			var slats: Array = []
			for i in int((long - 0.3) / 0.22):
				slats.append(box(belt, Vector3(0.035, 0.016, 0.88), dark(), Vector3(-long / 2.0 + 0.2 + i * 0.22, h + 0.06, 0), Vector3.ZERO, 0.004))
				slats[-1].set_meta("moving", true)
			n.set_meta("slats", slats)
			# Drive motor and its belt guard at one end.
			cyl(n, 0.16, 0.42, blue(), Vector3(long / 2.0 - 0.35, 0.36, 0.72), "x")
			for i in 5:
				cyl(n, 0.18, 0.025, blue(), Vector3(long / 2.0 - 0.5 + i * 0.07, 0.36, 0.72), "x")
			box(n, Vector3(0.22, 0.56, 0.1), yellow(), Vector3(long / 2.0 - 0.12, 0.52, 0.64), Vector3.ZERO, 0.04)
			box(n, Vector3(0.5, 0.07, 0.4), dark(), Vector3(long / 2.0 - 0.35, 0.18, 0.66))
			strut(n, Vector3(long / 2.0 - 0.35, 0.2, 0.46), Vector3(long / 2.0 - 0.35, 0.2, 0.8), 0.07, dark())
			controls(n, Vector3(-long / 2.0 + 0.6, 0, 0.86))
			var riders: Array = []
			if o.get("parts", true):
				var spots := [-0.3, 0.02, 0.3]
				var ride := group(belt, Vector3(long * spots[0], h + 0.07, 0))
				part(ride, "gunner", "torso", Vector3(-0.45, 0.28, 0), Vector3(0, 0, -PI / 2), primer()).scale = Vector3.ONE * 1.15
				riders.append(ride)
				ride = group(belt, Vector3(long * spots[1], h + 0.07, 0.04))
				part(ride, "gunner", "head_crt", Vector3(0, 0.02, 0), Vector3(0, 2.6, 0), green()).scale = Vector3.ONE * 1.25
				riders.append(ride)
				ride = group(belt, Vector3(long * spots[2], h + 0.07, -0.05))
				part(ride, "loader", "shin", Vector3(-0.28, 0.12, 0), Vector3(0, 0.25, PI / 2))
				part(ride, "gunner", "hips", Vector3(0.35, 0.14, 0.1), Vector3(0, 0.8, 0), red()).scale = Vector3.ONE * 1.3
				riders.append(ride)
				for r: Node3D in riders:
					r.set_meta("moving", true)
			n.set_meta("riders", riders)
			# An inspection arch over the line.
			var ax := -long * 0.13
			for s in [-1.0, 1.0]:
				box(n, Vector3(0.18, 1.55, 0.14), yellow(), Vector3(ax, 0.78, s * 0.72), Vector3.ZERO, 0.04)
				foot(n, Vector3(ax, 0, s * 0.72), 0.34, 0.26)
				box(n, Vector3(0.07, 0.6, 0.03), glow(Color(1.0, 0.16, 0.05), 1.3), Vector3(ax, 1.08, s * 0.64))
			box(n, Vector3(0.36, 0.26, 1.62), yellow(), Vector3(ax, 1.62, 0), Vector3.ZERO, 0.07)
			box(n, Vector3(0.38, 0.09, 1.64), stripes(), Vector3(ax, 1.56, 0))
			lamp(n, Vector3(ax, 1.77, 0), Color(1.0, 0.45, 0.05), 0.06)
			n.set_meta("long", long)
			size = Vector2(long, 1.2)
			n.set_meta("rects", [Rect2(-long / 2.0, -0.6, long, 1.2)])
		"turn":
			var h := 0.72
			# Turns from -X to +Z about a corner.
			var pivot := Vector3(-1.1, 0, 1.1)
			for i in 9:
				var t := -PI / 2 + (i + 0.5) * PI / 2 / 9.0
				var dir := Vector3(cos(t), 0, sin(t))
				var mid := pivot + dir * 1.1
				rod(n, mid - dir * 0.47 + Vector3(0, h, 0), mid + dir * 0.47 + Vector3(0, h, 0), 0.07, steel(), 12)
			for rad in [0.6, 1.6]:
				var pts: Array = []
				for i in 7:
					var t := -PI / 2 + i * PI / 12.0
					pts.append(pivot + Vector3(cos(t), 0, sin(t)) * rad)
				for i in 6:
					var a: Vector3 = pts[i]
					var b: Vector3 = pts[i + 1]
					var seg := box(n, Vector3(a.distance_to(b) + 0.03, 0.2, 0.08), green(), (a + b) / 2.0 + Vector3(0, h - 0.02, 0), Vector3.ZERO, 0.015)
					seg.rotation.y = -atan2(b.z - a.z, b.x - a.x)
				for i in [0, 3, 6]:
					var a: Vector3 = pts[i]
					box(n, Vector3(0.09, h - 0.1, 0.09), dark(), a + Vector3(0, (h - 0.1) / 2.0, 0))
					foot(n, a, 0.22, 0.22)
			size = Vector2(2.2, 2.2)
		"hopper":
			for x in [-0.75, 0.75]:
				for z in [-0.65, 0.65]:
					ibeam(n, Vector3(x, 0, z), Vector3(x * 0.85, 2.1, z * 0.85), 0.14, 0.12, dark())
					foot(n, Vector3(x, 0, z), 0.3, 0.3)
			for z in [-0.6, 0.6]:
				strut(n, Vector3(-0.72, 0.35, z), Vector3(0.66, 1.75, z), 0.05, steel())
				strut(n, Vector3(0.72, 0.35, z), Vector3(-0.66, 1.75, z), 0.05, steel())
			# The funnel: four sloped plates and an upright rim.
			for side in 4:
				var g := group(n, Vector3.ZERO, Vector3(0, side * PI / 2, 0))
				var w := 0.62
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var lo := [Vector3(-0.28, 1.45, 0.28), Vector3(0.28, 1.45, 0.28)]
				var hi := [Vector3(-w - 0.3, 2.35, w + 0.3), Vector3(w + 0.3, 2.35, w + 0.3)]
				var out := Vector3(0, -0.6, 0.8).normalized()
				C._quad(st, lo[0], lo[1], hi[1], hi[0], out)
				C._quad(st, lo[0] - out * 0.04, lo[1] - out * 0.04, hi[1] - out * 0.04, hi[0] - out * 0.04, -out)
				_mesh(g, st.commit(), yellow())
				box(g, Vector3((w + 0.3) * 2.0 + 0.06, 0.42, 0.07), yellow(), Vector3(0, 2.55, w + 0.3))
				box(g, Vector3((w + 0.3) * 2.0 + 0.14, 0.09, 0.12), steel(), Vector3(0, 2.79, w + 0.3))
				box(g, Vector3((w + 0.3) * 2.0 + 0.08, 0.12, 0.09), stripes(), Vector3(0, 2.4, w + 0.31))
				for i in 5:
					cyl(g, 0.022, 0.03, steel(), Vector3(-0.72 + i * 0.36, 2.62, w + 0.35), "z", 6)
				strut(g, Vector3(w + 0.3, 2.35, w + 0.3), Vector3(0.28, 1.45, 0.28), 0.06, steel())
			# The chute out of the bottom.
			cyl(n, 0.3, 0.34, dark(), Vector3(0, 1.34, 0), "y", 12)
			var chute := group(n, Vector3(0, 1.05, 0.48), Vector3(0.55, 0, 0))
			box(chute, Vector3(0.6, 0.05, 1.05), steel())
			for s in [-1.0, 1.0]:
				box(chute, Vector3(0.05, 0.2, 1.05), yellow(), Vector3(s * 0.31, 0.08, 0))
			part(chute, "gunner", "hips", Vector3(0.02, 0.12, 0.25), Vector3(0.4, 0.7, 0.2), rust())
			# Heaped scrap showing over the rim.
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			var bits := ["thigh", "shin", "foot", "head", "hips", "shield"]
			for i in 22:
				var pos := Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(2.35, 2.68), rng.randf_range(-0.6, 0.6))
				part(n, "gunner", bits[i % bits.size()], pos, Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU), [rust(), steel(), dark()][i % 3])
			box(n, Vector3(1.75, 0.08, 1.75), dark(), Vector3(0, 2.34, 0))
			# A ladder up one side.
			for s in [-0.2, 0.2]:
				rod(n, Vector3(-1.05, 0, s), Vector3(-0.98, 2.9, s), 0.025, steel(), 6)
			for i in 9:
				rod(n, Vector3(-1.045 + i * 0.007, 0.3 + i * 0.29, -0.2), Vector3(-1.045 + i * 0.007, 0.3 + i * 0.29, 0.2), 0.017, steel(), 6)
			size = Vector2(2.1, 1.9)
		"press":
			C.box(n, Vector3(2.5, 0.28, 1.9), C.mat(0.8, 0.0), Vector3(0, 0.14, 0), Vector3.ZERO, 0.08)
			box(n, Vector3(2.2, 0.62, 1.55), green(), Vector3(0, 0.59, 0), Vector3.ZERO, 0.08)
			box(n, Vector3(2.22, 0.14, 1.57), stripes(), Vector3(0, 0.84, 0))
			box(n, Vector3(1.6, 0.12, 1.1), steel(), Vector3(0, 0.96, 0), Vector3.ZERO, 0.03)
			for x in [-0.92, 0.92]:
				for z in [-0.6, 0.6]:
					cyl(n, 0.11, 2.4, chrome(), Vector3(x, 2.05, z))
					cyl(n, 0.17, 0.2, dark(), Vector3(x, 0.98, z))
					cyl(n, 0.16, 0.16, steel(), Vector3(x, 3.75, z), "y", 8)
			box(n, Vector3(2.3, 0.56, 1.6), green(), Vector3(0, 3.38, 0), Vector3.ZERO, 0.1)
			box(n, Vector3(2.0, 0.08, 1.3), dark(), Vector3(0, 3.7, 0))
			cyl(n, 0.34, 0.6, dark(), Vector3(0, 3.98, 0), "y", 20)
			cyl(n, 0.38, 0.1, steel(), Vector3(0, 4.28, 0), "y", 20)
			bolts(n, Vector3(0, 4.35, 0), 0.3, 10)
			for s in [-1.0, 1.0]:
				hose(n, [Vector3(s * 0.25, 4.2, -0.2), Vector3(s * 0.7, 4.3, -0.5), Vector3(s * 1.05, 3.9, -0.72), Vector3(s * 1.2, 2.6, -0.75), Vector3(s * 1.12, 0.85, -0.82)], 0.05, dark() if s > 0 else red())
				lamp(n, Vector3(s * 1.0, 3.68, 0.65), Color(1.0, 0.45, 0.05))
			gauge(n, Vector3(-0.55, 3.38, 0.82), 0.14, 0.3)
			gauge(n, Vector3(-0.2, 3.38, 0.82), 0.1, 0.75)
			box(n, Vector3(0.62, 0.2, 0.03), yellow(), Vector3(0.5, 3.38, 0.81))
			# The ram and its die come down the columns.
			var head := group(n, Vector3(0, 2.2, 0))
			head.set_meta("moving", true)
			cyl(head, 0.2, 1.4, chrome(), Vector3(0, 0.85, 0), "y", 18)
			box(head, Vector3(2.16, 0.34, 1.42), yellow(), Vector3.ZERO, Vector3.ZERO, 0.08)
			box(head, Vector3(2.18, 0.1, 1.44), stripes(), Vector3(0, -0.13, 0))
			box(head, Vector3(1.3, 0.24, 0.86), steel(), Vector3(0, -0.28, 0), Vector3.ZERO, 0.05)
			box(head, Vector3(0.6, 0.12, 0.44), dark(), Vector3(0, -0.45, 0), Vector3.ZERO, 0.04)
			n.set_meta("head", head)
			# What was in it when the power went.
			box(n, Vector3(1.05, 0.05, 0.72), rust(), Vector3(0, 1.04, 0), Vector3(0, 0.05, 0))
			part(n, "gunner", "shield", Vector3(0.1, 1.24, 0), Vector3(PI / 2, 0.4, 0), steel())
			controls(n, Vector3(1.55, 0, 0.9), -0.3)
			size = Vector2(2.5, 1.9)
		"stamp":
			C.box(n, Vector3(1.6, 0.24, 2.0), C.mat(0.8, 0.0), Vector3(0, 0.12, 0), Vector3.ZERO, 0.07)
			# A C shaped frame, open to the front.
			var side := PackedVector2Array([Vector2(-0.85, 0), Vector2(0.75, 0), Vector2(0.75, 0.9), Vector2(-0.05, 1.0), Vector2(-0.12, 1.75), Vector2(0.62, 1.95), Vector2(0.62, 2.7), Vector2(-0.5, 2.85), Vector2(-0.85, 2.4)])
			for x in [-0.46, 0.46]:
				_mesh(n, C.extrude(side, 0.16, 0.04), blue(), Vector3(x, 0.24, 0), Vector3(0, -PI / 2, 0))
			box(n, Vector3(0.76, 0.7, 0.5), blue(), Vector3(0, 0.62, -0.5), Vector3.ZERO, 0.06)
			box(n, Vector3(0.76, 0.5, 0.7), dark(), Vector3(0, 2.7, 0.15), Vector3.ZERO, 0.06)
			box(n, Vector3(0.9, 0.16, 0.86), steel(), Vector3(0, 1.08, 0.3), Vector3.ZERO, 0.04)
			box(n, Vector3(0.94, 0.08, 0.06), stripes(), Vector3(0, 1.06, 0.75))
			for x in [-0.26, 0.26]:
				box(n, Vector3(0.09, 0.8, 0.09), steel(), Vector3(x, 2.25, 0.62))
			var slide := group(n, Vector3(0, 1.72, 0.38))
			slide.set_meta("moving", true)
			box(slide, Vector3(0.6, 0.42, 0.4), yellow(), Vector3.ZERO, Vector3.ZERO, 0.05)
			box(slide, Vector3(0.36, 0.2, 0.28), steel(), Vector3(0, -0.3, 0))
			cyl(slide, 0.08, 0.5, chrome(), Vector3(0, 0.35, 0))
			n.set_meta("slide", slide)
			# The flywheel and its guard.
			var wheel := group(n, Vector3(0.74, 2.6, -0.2))
			wheel.set_meta("moving", true)
			var rim := lathe(PackedVector2Array([Vector2(0.5, -0.08), Vector2(0.66, -0.08), Vector2(0.66, 0.08), Vector2(0.5, 0.08), Vector2(0.5, -0.08)]), 28)
			_mesh(wheel, rim, red(), Vector3.ZERO, Vector3(0, 0, -PI / 2))
			for i in 6:
				var t := i * TAU / 6.0
				rod(wheel, Vector3.ZERO, Vector3(0, cos(t), sin(t)) * 0.54, 0.045, red(), 8)
			cyl(wheel, 0.15, 0.24, steel(), Vector3.ZERO, "x")
			bolts(wheel, Vector3(0.14, 0, 0), 0.09, 5, "x", 0.02)
			n.set_meta("wheel", wheel)
			rod(n, Vector3(-0.55, 2.6, -0.2), Vector3(0.74, 2.6, -0.2), 0.06, chrome())
			cyl(n, 0.22, 0.4, green(), Vector3(-0.2, 3.22, -0.4), "x")
			strut(n, Vector3(-0.2, 2.9, -0.4), Vector3(-0.2, 3.1, -0.4), 0.2, dark())
			gauge(n, Vector3(0.22, 2.75, 0.52), 0.1, 0.5)
			lamp(n, Vector3(-0.25, 2.96, 0.3), Color(1.0, 0.15, 0.05), 0.06)
			# A stack of blanks waiting, and what came out.
			for i in 5:
				box(n, Vector3(0.5, 0.035, 0.4), rust() if i % 2 else steel(), Vector3(-1.08, 0.03 + i * 0.045, 0.55), Vector3(0, i * 0.09, 0), 0.006)
			size = Vector2(1.9, 2.0)
		"furnace":
			C.box(n, Vector3(3.2, 0.24, 2.6), C.mat(0.75, 0.0), Vector3(0, 0.12, 0), Vector3.ZERO, 0.08)
			# Brick courses round the fire, leaving the mouth open at the front.
			var rng := RandomNumberGenerator.new()
			rng.seed = 11
			for row in 12:
				var y := 0.33 + row * 0.19
				var inset := 0.0 if row < 9 else (row - 8) * 0.13
				var w := 1.3 - inset
				var d := 0.95 - inset
				var at_x := -w + (0.17 if row % 2 else 0.0)
				while at_x < w - 0.08:
					var bw := minf(0.36, w - at_x)
					for z in [d, -d]:
						var cx := at_x + bw / 2.0
						if z > 0 and absf(cx) < 0.62 and y > 0.55 and y < 1.62:
							continue
						box(n, Vector3(bw - 0.025, 0.17, 0.2), brick(rng.randi() % 3), Vector3(cx, y, z + rng.randf_range(-0.012, 0.012)), Vector3.ZERO, 0.02)
					at_x += bw
				var at_z := -d + 0.1
				while at_z < d - 0.12:
					var bw := minf(0.36, d - 0.1 - at_z)
					for x in [-w + 0.1, w - 0.1]:
						box(n, Vector3(0.2, 0.17, bw - 0.025), brick(rng.randi() % 3), Vector3(x + rng.randf_range(-0.012, 0.012), y, at_z + bw / 2.0), Vector3.ZERO, 0.02)
					at_z += bw
			box(n, Vector3(2.2, 1.9, 1.4), brick(1), Vector3(0, 1.3, -0.1))
			# The fire, in its iron mouth.
			var mouth := _mesh(n, QuadMesh.new(), fire(), Vector3(0, 1.08, 0.865))
			mouth.set_meta("moving", true)  # joined up, its fire would lose its place
			(mouth.mesh as QuadMesh).size = Vector2(1.16, 0.98)
			for x in [-0.66, 0.66]:
				box(n, Vector3(0.18, 1.22, 0.24), dark(), Vector3(x, 1.08, 0.98), Vector3.ZERO, 0.04)
				for i in 5:
					cyl(n, 0.03, 0.04, steel(), Vector3(x, 0.62 + i * 0.23, 1.11), "z", 6)
			box(n, Vector3(1.6, 0.2, 0.28), dark(), Vector3(0, 1.72, 0.98), Vector3.ZERO, 0.05)
			box(n, Vector3(1.5, 0.12, 0.5), steel(), Vector3(0, 0.53, 1.06), Vector3.ZERO, 0.03)
			for i in 7:
				box(n, Vector3(0.05, 0.28, 0.05), dark(), Vector3(-0.48 + i * 0.16, 0.73, 0.99))
			box(n, Vector3(1.18, 0.05, 0.06), dark(), Vector3(0, 0.86, 0.99))
			# The iron door, hauled up on its chains.
			box(n, Vector3(1.3, 0.62, 0.12), rust(), Vector3(0, 2.14, 1.1), Vector3.ZERO, 0.04)
			box(n, Vector3(1.32, 0.09, 0.15), stripes(), Vector3(0, 1.89, 1.1))
			for x in [-0.4, 0.4]:
				cyl(n, 0.03, 0.04, steel(), Vector3(x, 2.33, 1.17), "z", 8)
				chain(n, Vector3(x, 2.92, 1.13), 0.5)
				strut(n, Vector3(x, 2.72, 0.7), Vector3(x, 2.94, 1.15), 0.08, dark())
			rod(n, Vector3(-0.55, 2.94, 1.13), Vector3(0.55, 2.94, 1.13), 0.05, steel())
			# Iron straps, hood and chimney.
			for y in [0.42, 1.98]:
				for z in [-1.07, 1.07]:
					for s in [-1.0, 1.0]:
						box(n, Vector3(0.56 if y < 1.0 else 0.5, 0.09, 0.04), dark(), Vector3(s * 1.04, y, z))
				for x in [-1.32, 1.32]:
					box(n, Vector3(0.04, 0.09, 2.14), dark(), Vector3(x, y, 0))
			_mesh(n, lathe(PackedVector2Array([Vector2(0.95, 0), Vector2(0.98, 0.08), Vector2(0.44, 0.75), Vector2(0.4, 0.75)]), 16), dark(), Vector3(0, 2.55, -0.15))
			cyl(n, 0.4, 1.5, rust(), Vector3(0, 3.95, -0.15))
			for y in [3.35, 4.05, 4.68]:
				cyl(n, 0.45, 0.09, dark(), Vector3(0, y, -0.15))
			gauge(n, Vector3(1.0, 1.5, 1.09), 0.13, 0.9)
			hose(n, [Vector3(1.38, 0.35, 0.3), Vector3(1.55, 0.9, 0.3), Vector3(1.55, 2.0, 0.2), Vector3(1.2, 2.5, 0.0), Vector3(0.6, 2.85, -0.1)], 0.09, rust())
			cyl(n, 0.14, 0.05, red(), Vector3(1.66, 1.35, 0.3), "x", 12)
			if o.get("light", true):
				var l := OmniLight3D.new()
				l.light_color = Color(1.0, 0.45, 0.12)
				l.light_energy = 2.4
				l.omni_range = 6.0
				l.position = Vector3(0, 1.0, 1.55)
				n.add_child(l)
				n.set_meta("light", l)
			size = Vector2(3.2, 2.6)
		"ladle":
			for x in [-1.05, 1.05]:
				C.box(n, Vector3(0.5, 0.26, 1.2), C.mat(0.8, 0.0), Vector3(x, 0.13, 0), Vector3.ZERO, 0.07)
				for z in [-0.45, 0.45]:
					ibeam(n, Vector3(x, 0.24, z), Vector3(x, 1.42, 0), 0.16, 0.14, green())
				cyl(n, 0.16, 0.26, dark(), Vector3(x, 1.45, 0), "x")
				bolts(n, Vector3(x + signf(x) * 0.14, 1.45, 0), 0.11, 6, "x", 0.02)
			var pot := group(n, Vector3(0, 1.45, 0))
			pot.set_meta("moving", true)
			pot.rotation.x = 0.16
			rod(pot, Vector3(-1.05, 0, 0), Vector3(1.05, 0, 0), 0.07, steel())
			_mesh(pot, lathe(PackedVector2Array([Vector2(0.01, -0.62), Vector2(0.46, -0.62), Vector2(0.56, -0.5), Vector2(0.7, 0.42), Vector2(0.76, 0.46), Vector2(0.76, 0.56), Vector2(0.62, 0.56), Vector2(0.58, 0.4), Vector2(0.01, 0.4)]), 22), rust())
			for y in [-0.3, 0.14]:
				var r: float = 0.56 + (y + 0.5) * 0.152
				cyl(pot, r + 0.03, 0.09, dark(), Vector3(0, y, 0), "y", 22)
			_mesh(pot, lathe(PackedVector2Array([Vector2(0.6, 0.47), Vector2(0.01, 0.47)]), 22), molten())
			box(pot, Vector3(0.3, 0.07, 0.3), dark(), Vector3(0, 0.55, 0.76))
			box(pot, Vector3(0.17, 0.025, 0.36), glow(Color(1.0, 0.4, 0.05), 2.2), Vector3(0, 0.585, 0.74))
			n.set_meta("pot", pot)
			# The tipping wheel.
			var hand := lathe(PackedVector2Array([Vector2(0.27, -0.025), Vector2(0.32, -0.025), Vector2(0.32, 0.025), Vector2(0.27, 0.025), Vector2(0.27, -0.025)]), 20)
			_mesh(n, hand, yellow(), Vector3(1.36, 1.45, 0), Vector3(0, 0, -PI / 2))
			for i in 4:
				rod(n, Vector3(1.36, 1.45, 0), Vector3(1.36, 1.45 + cos(i * PI / 2) * 0.29, sin(i * PI / 2) * 0.29), 0.02, yellow(), 6)
			# A mould tray under the lip.
			box(n, Vector3(1.4, 0.18, 0.6), dark(), Vector3(0, 0.09, 0.95), Vector3.ZERO, 0.04)
			for i in 3:
				box(n, Vector3(0.34, 0.03, 0.4), glow(Color(1.0, 0.3, 0.03), 1.6 - i * 0.7) if i < 2 else rust(), Vector3(-0.44 + i * 0.44, 0.185, 0.95), Vector3.ZERO, 0.006)
			size = Vector2(2.6, 1.8)
			n.set_meta("rects", [Rect2(-1.3, -0.6, 2.6, 1.8)])
		"crane":
			var long: float = o.get("long", 7.0)
			var h: float = o.get("high", 4.9)
			var d: float = o.get("deep", 2.4)
			for x in [-long / 2.0, long / 2.0]:
				for z in [-d / 2.0, d / 2.0]:
					C.box(n, Vector3(0.6, 0.36, 0.6), C.mat(0.82, 0.0), Vector3(x, 0.18, z), Vector3.ZERO, 0.08)
					ibeam(n, Vector3(x, 0.36, z), Vector3(x, h, z), 0.24, 0.2, dark())
					foot(n, Vector3(x, 0.36, z), 0.42, 0.42)
				ibeam(n, Vector3(x, h + 0.1, -d / 2.0 - 0.2), Vector3(x, h + 0.1, d / 2.0 + 0.2), 0.26, 0.24, dark())
				strut(n, Vector3(x, h - 0.8, -d / 2.0), Vector3(x, h, -d / 2.0 + 0.8), 0.08, dark())
				strut(n, Vector3(x, h - 0.8, d / 2.0), Vector3(x, h, d / 2.0 - 0.8), 0.08, dark())
			var bridge := group(n, Vector3(0, h + 0.45, 0))
			bridge.set_meta("moving", true)
			for z in [-0.28, 0.28]:
				ibeam(bridge, Vector3(-long / 2.0 - 0.15, 0, z), Vector3(long / 2.0 + 0.15, 0, z), 0.44, 0.16, yellow())
			for x in [-long / 2.0, long / 2.0]:
				box(bridge, Vector3(0.34, 0.3, 1.0), dark(), Vector3(x, -0.08, 0), Vector3.ZERO, 0.04)
				box(bridge, Vector3(0.36, 0.1, 1.02), stripes(), Vector3(x, 0.1, 0))
				for z in [-0.4, 0.4]:
					cyl(bridge, 0.12, 0.09, steel(), Vector3(x, -0.2, z), "x")
			var car := group(bridge, Vector3(long * 0.1, 0.3, 0))
			car.set_meta("moving", true)
			box(car, Vector3(0.85, 0.22, 0.78), red(), Vector3.ZERO, Vector3.ZERO, 0.05)
			cyl(car, 0.17, 0.5, dark(), Vector3(-0.05, 0.24, 0), "z")
			for i in 5:
				cyl(car, 0.185, 0.025, steel(), Vector3(-0.05, 0.24, -0.18 + i * 0.09), "z")
			box(car, Vector3(0.26, 0.26, 0.3), blue(), Vector3(0.28, 0.24, 0.12), Vector3.ZERO, 0.04)
			lamp(car, Vector3(0.32, 0.4, -0.22), Color(1.0, 0.45, 0.05), 0.06)
			var hook := group(car, Vector3.ZERO)
			hook.set_meta("moving", true)
			chain(hook, Vector3(-0.1, -0.12, 0), 1.25)
			cyl(hook, 0.46, 0.2, yellow(), Vector3(-0.1, -1.5, 0), "y", 24)
			cyl(hook, 0.48, 0.08, stripes(), Vector3(-0.1, -1.6, 0), "y", 24)
			cyl(hook, 0.4, 0.06, dark(), Vector3(-0.1, -1.67, 0), "y", 24)
			cyl(hook, 0.1, 0.14, dark(), Vector3(-0.1, -1.36, 0))
			for i in 3:
				var t := i * TAU / 3.0
				rod(hook, Vector3(-0.1, -1.24, 0), Vector3(-0.1 + cos(t) * 0.36, -1.43, sin(t) * 0.36), 0.022, steel(), 6)
			var load_ := group(hook, Vector3(-0.1, -2.75, 0), Vector3(0.0, 0.3, 0.1))
			half_robot(load_, Vector3.ZERO, 2, 2)
			n.set_meta("bridge", bridge)
			n.set_meta("car", car)
			n.set_meta("hook", hook)
			hose(n, [Vector3(-long / 2.0, h + 0.5, -d / 2.0), Vector3(-long * 0.25, h - 0.1, -0.5), Vector3(long * 0.05, h + 0.5, -0.4)], 0.028, rubber())
			var solid: Array = []
			for x in [-long / 2.0, long / 2.0]:
				for z in [-d / 2.0, d / 2.0]:
					solid.append(Rect2(x - 0.3, z - 0.3, 0.6, 0.6))
			n.set_meta("rects", solid)
			size = Vector2(long + 0.6, d + 0.6)
		"cradle":
			cyl(n, 0.95, 0.2, C.mat(0.8, 0.0), Vector3(0, 0.1, 0), "y", 8)
			cyl(n, 0.74, 0.12, dark(), Vector3(0, 0.24, 0), "y", 24)
			cyl(n, 0.77, 0.05, stripes(), Vector3(0, 0.22, 0), "y", 24)
			bolts(n, Vector3(0, 0.31, 0), 0.62, 12)
			for x in [-0.86, 0.86]:
				ibeam(n, Vector3(x, 0.0, -0.35), Vector3(x, 3.4, -0.35), 0.2, 0.18, blue())
				foot(n, Vector3(x, 0, -0.35), 0.4, 0.5)
				strut(n, Vector3(x, 0.08, -0.95), Vector3(x, 1.1, -0.35), 0.09, blue())
				# Two clamp arms a side reaching in to hold the body.
				for y: float in [1.22, 1.98]:
					var s := signf(x)
					box(n, Vector3(0.2, 0.22, 0.24), dark(), Vector3(x - s * 0.08, y, -0.35))
					ram(n, Vector3(x - s * 0.14, y, -0.33), Vector3(s * 0.4, y, -0.05), 0.055)
					box(n, Vector3(0.08, 0.2, 0.22), yellow(), Vector3(s * 0.4, y, -0.02), Vector3.ZERO, 0.02)
			ibeam(n, Vector3(-1.0, 3.45, -0.35), Vector3(1.0, 3.45, -0.35), 0.24, 0.2, blue())
			box(n, Vector3(0.6, 0.2, 0.34), dark(), Vector3(0, 3.25, -0.35))
			rod(n, Vector3(0, 3.22, -0.35), Vector3(0, 2.95, -0.08), 0.035, chrome())
			half_robot(n, Vector3(0, 1.4, -0.02), 2, 1).scale = Vector3.ONE * 1.12
			# The other leg, waiting its turn in a rack.
			box(n, Vector3(0.42, 0.12, 0.42), dark(), Vector3(-1.35, 0.06, 0.4))
			part(n, "gunner", "thigh", Vector3(-1.35, 0.7, 0.4), Vector3.ZERO, yellow())
			part(n, "gunner", "shin", Vector3(-1.35, 0.18, 0.4), Vector3.ZERO, yellow())
			part(n, "gunner", "foot", Vector3(-1.35, 0.16, 0.43), Vector3.ZERO, steel())
			# Feed lines into its back.
			for i in 3:
				var s := float(i - 1)
				hose(n, [Vector3(s * 0.4, 3.36, -0.4), Vector3(s * 0.55, 2.8, -0.62), Vector3(s * 0.32, 2.0, -0.45), Vector3(s * 0.12, 1.8, -0.18)], 0.028, [red(), rubber(), brass()][i])
			for x in [-0.86, 0.86]:
				lamp(n, Vector3(x, 3.58, -0.35), Color(0.25, 1.0, 0.45) if x < 0 else Color(1.0, 0.15, 0.05), 0.06)
			controls(n, Vector3(1.3, 0, 0.55), -0.4)
			size = Vector2(2.9, 1.9)
			n.set_meta("rects", [Rect2(-1.55, -0.95, 2.7, 1.75)])
		"table":
			for x in [-0.95, 0.95]:
				for z in [-0.42, 0.42]:
					box(n, Vector3(0.14, 0.72, 0.14), dark(), Vector3(x, 0.36, z))
					foot(n, Vector3(x, 0, z), 0.28, 0.28)
			box(n, Vector3(2.3, 0.14, 1.15), green(), Vector3(0, 0.76, 0), Vector3.ZERO, 0.04)
			box(n, Vector3(2.1, 0.04, 0.96), steel(), Vector3(0, 0.85, 0))
			for z in [-0.59, 0.59]:
				box(n, Vector3(2.3, 0.08, 0.05), stripes(), Vector3(0, 0.76, z))
			box(n, Vector3(1.8, 0.06, 0.8), dark(), Vector3(0, 0.28, 0))
			for i in 7:
				part(n, "gunner", ["foot", "head", "shield", "hips"][i % 4], Vector3(-0.72 + i * 0.24, 0.4, -0.12 + (i % 3) * 0.12), Vector3(0, i * 1.9, 0), primer() if i % 2 else steel())
			# The body on its back, head toward -X.
			var body := group(n, Vector3(0.18, 1.04, 0), Vector3(0, 0, PI / 2))
			var lying := group(body, Vector3.ZERO, Vector3(0, -PI / 2, 0))
			half_robot(lying, Vector3.ZERO, 1, 1)
			part(n, "gunner", "head", Vector3(-1.0, 0.87, 0.12), Vector3(0, 0.6, 0), primer())
			for i in 3:
				hose(n, [Vector3(-0.75, 1.1, -0.05 + i * 0.05), Vector3(-0.9, 1.22 - i * 0.04, -0.2 + i * 0.1), Vector3(-1.0, 1.1, 0.12)], 0.01, [red(), brass(), blue()][i])
			var arms: Array = []
			for k in 2:
				var x := -0.75 if k == 0 else 0.75
				box(n, Vector3(0.4, 0.14, 0.28), dark(), Vector3(x, 0.76, -0.68))
				var a := _arm(n, Vector3(x, 0.83, -0.72), "weld" if k == 0 else "grip", 0.38, red() if k == 0 else yellow())
				var p: Array = [0.35 if k == 0 else -0.3, 0.35, 1.5, 0.7]
				pose(a, p[0], p[1], p[2], p[3])
				a.set_meta("rest", p)
				arms.append(a)
			n.set_meta("arms", arms)
			# A magnifying lamp on a jointed stalk.
			hose(n, [Vector3(1.12, 0.84, -0.5), Vector3(1.2, 1.5, -0.55), Vector3(0.75, 1.95, -0.3), Vector3(0.35, 1.8, -0.05)], 0.03, steel())
			_mesh(n, lathe(PackedVector2Array([Vector2(0.2, -0.08), Vector2(0.21, -0.06), Vector2(0.07, 0.08), Vector2(0.01, 0.09)]), 14), green(), Vector3(0.35, 1.76, -0.03))
			cyl(n, 0.13, 0.015, glow(Color(1.0, 0.85, 0.6), 2.0), Vector3(0.35, 1.69, -0.03))
			size = Vector2(2.4, 1.6)
			n.set_meta("rects", [Rect2(-1.2, -0.95, 2.4, 1.6)])
		"vat":
			C.box(n, Vector3(2.7, 0.18, 1.9), C.mat(0.75, 0.0), Vector3(0, 0.09, 0), Vector3.ZERO, 0.06)
			for z in [-0.72, 0.72]:
				box(n, Vector3(2.2, 0.95, 0.09), rust(), Vector3(0, 0.65, z), Vector3.ZERO, 0.03)
				box(n, Vector3(2.34, 0.1, 0.18), steel(), Vector3(0, 1.14, z), Vector3.ZERO, 0.03)
				box(n, Vector3(2.22, 0.14, 0.11), stripes(), Vector3(0, 0.9, z))
				for i in 4:
					box(n, Vector3(0.09, 0.95, 0.06), dark(), Vector3(-0.95 + i * 0.633, 0.65, z + signf(z) * 0.06))
			for x in [-1.1, 1.1]:
				box(n, Vector3(0.09, 0.95, 1.4), rust(), Vector3(x, 0.65, 0), Vector3.ZERO, 0.03)
				box(n, Vector3(0.18, 0.1, 1.5), steel(), Vector3(x, 1.14, 0), Vector3.ZERO, 0.03)
			# The pickle: dull and skinned over, with a faint sick shine.
			var soup := StandardMaterial3D.new() if not _mats.has("soup") else _mats["soup"] as StandardMaterial3D
			soup.albedo_color = Color(0.07, 0.12, 0.04)
			soup.roughness = 0.12
			soup.emission_enabled = true
			soup.emission = Color(0.18, 0.4, 0.05)
			soup.emission_energy_multiplier = 0.35
			_mats["soup"] = soup
			box(n, Vector3(2.12, 0.04, 1.36), soup, Vector3(0, 0.98, 0), Vector3.ZERO, 0.004)
			for i in 9:
				_mesh(n, lathe(PackedVector2Array([Vector2(0.06, 0), Vector2(0.045, 0.03), Vector2(0.001, 0.045)]), 8), soup, Vector3(-0.8 + fmod(i * 0.47, 1.6), 1.0, -0.45 + fmod(i * 0.31, 0.9))).scale = Vector3.ONE * (0.5 + (i % 3) * 0.4)
			# The hoist over it.
			for x in [-1.28, 1.28]:
				ibeam(n, Vector3(x, 0.18, -0.5), Vector3(x, 3.1, 0), 0.14, 0.12, dark())
				ibeam(n, Vector3(x, 0.18, 0.5), Vector3(x, 3.1, 0), 0.14, 0.12, dark())
			ibeam(n, Vector3(-1.45, 3.18, 0), Vector3(1.45, 3.18, 0), 0.22, 0.18, dark())
			var rack := group(n, Vector3(0.1, 0, 0))
			rack.set_meta("moving", true)
			box(rack, Vector3(0.3, 0.16, 0.26), yellow(), Vector3(0, 3.0, 0))
			chain(rack, Vector3(0, 2.92, 0), 0.62)
			rod(rack, Vector3(-0.75, 2.22, 0), Vector3(0.75, 2.22, 0), 0.045, steel())
			for x in [-0.6, 0.6]:
				rod(rack, Vector3(0, 2.34, 0), Vector3(x, 2.22, 0), 0.02, steel(), 6)
				chain(rack, Vector3(x, 2.2, 0), 0.35)
			part(rack, "gunner", "torso", Vector3(-0.6, 0.98, 0), Vector3(0.05, 0.4, 0), primer())
			part(rack, "loader", "shin", Vector3(0.6, 1.85, 0), Vector3(0.1, 0.8, 0.05), rust())
			n.set_meta("rack", rack)
			gauge(n, Vector3(-0.7, 0.6, 0.8), 0.11, 0.2)
			hose(n, [Vector3(1.16, 0.4, 0.4), Vector3(1.5, 0.45, 0.4), Vector3(1.55, 1.2, 0.2), Vector3(1.28, 1.3, 0.1), Vector3(0.9, 1.2, 0.1)], 0.07, rust())
			size = Vector2(2.9, 1.9)
		_:
			push_error("No machine called " + kind)
	n.set_meta("size", size)
	if o.get("join", true):
		join(n)
	return n

# Joins the still meshes of a machine, and those of each moving part among themselves, so that
# each is a few draw calls. Done by piece() unless asked not to.
static func join(n: Node3D) -> void:
	var parts := moving(n)
	Weld.under(n, parts, false, 100.0)
	for p: Node3D in parts:
		if not p is MeshInstance3D:
			join(p)

# The parts that move, for Weld.under to leave alone.
static func moving(n: Node) -> Array:
	var found: Array = []
	for c in n.get_children():
		if c.has_meta("moving"):
			found.append(c)
		else:
			found.append_array(moving(c))
	return found

# Works the moving parts at time t, in seconds.
static func run(n: Node3D, t: float) -> void:
	match n.get_meta("kind", ""):
		"arm":
			var r: Array = n.get_meta("rest")
			pose(n.get_meta("arm"), r[0] + sin(t * 0.7) * 0.7, r[1] + sin(t * 1.1) * 0.22, r[2] + sin(t * 1.4 + 1.0) * 0.25, r[3] + sin(t * 2.3) * 0.25)
		"rail_arm":
			(n.get_meta("car") as Node3D).position.x = sin(t * 0.45) * 1.5
			var r: Array = n.get_meta("rest")
			pose(n.get_meta("arm"), r[0] + sin(t * 0.8) * 0.6, r[1] + sin(t * 1.2) * 0.25, r[2] + sin(t * 1.7) * 0.25, r[3] + sin(t * 2.6) * 0.2)
		"conveyor":
			var long: float = n.get_meta("long")
			var run_ := long - 0.44
			var slats: Array = n.get_meta("slats")
			for i in slats.size():
				slats[i].position.x = -run_ / 2.0 + fposmod(i * 0.22 + t * 0.5, slats.size() * 0.22)
			for r: Node3D in n.get_meta("riders"):
				if not r.has_meta("from"):
					r.set_meta("from", r.position.x)
				r.position.x = -run_ / 2.0 + fposmod(float(r.get_meta("from")) + run_ / 2.0 + t * 0.5, run_)
		"press":
			# Slow up, then a sudden stroke.
			var f := fposmod(t / 2.6, 1.0)
			var down := 1.0 - smoothstep(0.0, 0.5, f) if f < 0.72 else smoothstep(0.72, 0.8, f)
			(n.get_meta("head") as Node3D).position.y = 2.35 - down * 0.74
		"stamp":
			(n.get_meta("wheel") as Node3D).rotation.x = t * 4.0
			(n.get_meta("slide") as Node3D).position.y = 1.72 - maxf(0.0, sin(t * 4.0)) * 0.22
		"ladle":
			(n.get_meta("pot") as Node3D).rotation.x = 0.16 + smoothstep(0.2, 1.0, sin(t * 0.6)) * 0.4
		"crane":
			var car: Node3D = n.get_meta("car")
			car.position.x = sin(t * 0.35) * 1.8
			(n.get_meta("hook") as Node3D).rotation.z = sin(t * 1.7) * 0.05
		"table":
			var arms: Array = n.get_meta("arms")
			for i in arms.size():
				var r: Array = arms[i].get_meta("rest")
				pose(arms[i], r[0] + sin(t * 1.6 + i * 2.0) * 0.25, r[1] + sin(t * 2.1 + i) * 0.15, r[2] + sin(t * 2.7 + i) * 0.2, r[3])
		"vat":
			(n.get_meta("rack") as Node3D).position.y = -0.55 * smoothstep(-0.3, 0.9, sin(t * 0.5))
		"furnace":
			if n.has_meta("light"):
				(n.get_meta("light") as Light3D).light_energy = 2.2 + sin(t * 9.0) * 0.18 + sin(t * 23.0) * 0.14
