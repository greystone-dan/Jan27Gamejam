extends Node3D
# The look and limbs of the rogue robots. The virus makes them build, so most are put together
# from pieces of each other: ball joints, pistons, bare frames and somebody else's armour.
#  scrapper:  a low chassis on five mismatched limbs
#  assembler: three factory arms on a turntable bolted to the floor, and two small ones that weld
#  gunner:    a thin two-legged frame with a rifle
#  loader:    a heavy two-legged lifter with a ram for an arm
#  drone:     a camera between two fans
#  scrap:     a piece that has come off and lies on the floor until something uses it
# Limbs are two bones bent to reach a foot or a target. Positions are measured from the floor
# under the robot.
const T := preload("res://scripts/tune.gd")
const S := preload("res://scripts/surface.gd")
const B := preload("res://scripts/build.gd")

# The running game, for sounds and for the list of loose scrap.
static var host: Node
static var made := {}
static var plain := false
const FLAT := {"bone": Color(0.55, 0.55, 0.52), "dark": Color(0.14, 0.145, 0.155), "plate": Color(0.3, 0.33, 0.33), "orange": Color(0.38, 0.19, 0.09), "yellow": Color(0.33, 0.3, 0.2), "hose": Color(0.06, 0.06, 0.065)}

var kind := "scrapper"
# Each: up, low (nodes), a, b (bone lengths), p (shoulder, joint, end), gone, hurt and how it sits.
var limbs: Array = []
var trunk: Node3D
# Whole pieces besides limbs that fly off when it dies.
var loose: Array = []
var eye: StandardMaterial3D
var time := 0.0
var glow := 0.0
var squash := 1.0
var yaw := 0.0
var tip := Vector2.ZERO
var low := 0.0
var grown := 0
# The assembler's striking arm: which, where it is going, and how far along it is.
var striker := -1
var wound := 0.0
var struck := 0.0
var target := Vector3.ZERO
var fans: Array = []
# Scrap
var fade := 0.0
var fling := Vector3.ZERO
var spin := Vector3.ZERO
var axis := Vector3.UP
var thick := 0.1
var wanted: Node
# Nobody could get to it.
var useless := false

# ---------------- putting shapes together ----------------

static func paint(name: String) -> Material:
	match name:
		"bone":
			return S.worn("m_bone", Color(0.4, 0.4, 0.39), 0.75, 0.42, {"rust": 0.55, "grime": 0.7, "scale": 2.4, "carried": true})
		"dark":
			return S.worn("m_dark", Color(0.055, 0.057, 0.062), 0.5, 0.5, {"grime": 0.6, "scale": 2.4, "carried": true})
		"plate":
			return S.worn("m_plate", Color(0.2, 0.22, 0.22), 0.55, 0.5, {"rust": 0.8, "scuffs": 1.0, "scale": 2.0, "carried": true})
		"orange":
			return S.worn("m_orange", Color(0.2, 0.1, 0.05), 0.15, 0.6, {"rust": 0.7, "scuffs": 1.0, "scale": 2.0, "carried": true})
		"yellow":
			return S.worn("m_yellow", Color(0.19, 0.17, 0.12), 0.15, 0.6, {"rust": 0.8, "scuffs": 1.0, "scale": 1.6, "carried": true})
		"hose":
			return S.worn("m_hose", Color(0.02, 0.02, 0.022), 0.0, 0.5, {"grime": 0.3, "carried": true})
	return null

static func box(mat: String, size: Vector3, at := Vector3.ZERO, turn := Vector3.ZERO) -> Array:
	return [[B.rounded(size), mat, Transform3D(Basis.from_euler(turn), at)]]

static func ball(mat: String, r: float, at := Vector3.ZERO) -> Array:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 14
	m.rings = 7
	return [[m, mat, Transform3D(Basis(), at)]]

static func rod(mat: String, r: float, a: Vector3, b: Vector3, end := -1.0) -> Array:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if end < 0.0 else end
	m.height = a.distance_to(b)
	m.radial_segments = 10
	m.rings = 1
	return [[m, mat, Transform3D(along(b - a), (a + b) / 2.0)]]

static func ring(mat: String, r: float, wide: float, at: Vector3, turn := Vector3.ZERO) -> Array:
	var m := TorusMesh.new()
	m.inner_radius = r - wide
	m.outer_radius = r + wide
	m.rings = 18
	m.ring_segments = 6
	return [[m, mat, Transform3D(Basis.from_euler(turn), at)]]

static func hose(r: float, points: Array, mat := "hose") -> Array:
	var curve := Curve3D.new()
	for i in points.size():
		var before: Vector3 = points[maxi(0, i - 1)]
		var after: Vector3 = points[mini(points.size() - 1, i + 1)]
		curve.add_point(points[i], (before - after) / 6.0, (after - before) / 6.0)
	var out := []
	var long := curve.get_baked_length()
	var n := maxi(3, int(long / 0.12))
	for i in n:
		out += rod(mat, r, curve.sample_baked(long * i / n), curve.sample_baked(minf(long, long * (i + 1.15) / n)))
	return out

# A camera eye looking along -Z.
static func lens(r: float, at: Vector3) -> Array:
	return rod("dark", r, at + Vector3(0, 0, r), at - Vector3(0, 0, r * 0.7)) + ring("bone", r, r * 0.2, at - Vector3(0, 0, r * 0.7), Vector3(PI / 2, 0, 0)) + [["eye", r * 0.62, at - Vector3(0, 0, r * 0.75)]]

static func along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))

# Join a list of shapes into one mesh with a surface for each paint, made once for each name.
static func join(name: String, list: Callable) -> Array:
	if made.has(name):
		return made[name]
	var eyes := []
	var groups := {}
	for s in list.call():
		if s[0] is String:
			eyes.append([s[1], s[2]])
			continue
		var g: Array = groups.get_or_add(s[1], [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()])
		var from: Array = s[0].surface_get_arrays(0)
		var t: Transform3D = s[2]
		var first: int = g[0].size()
		var verts: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
		g[0].append_array(t * verts)
		g[1].append_array(Transform3D(t.basis, Vector3.ZERO) * normals)
		for k: int in from[Mesh.ARRAY_INDEX]:
			g[2].append(first + k)
	var mesh := ArrayMesh.new()
	for mat in groups:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = groups[mat][0]
		arrays[Mesh.ARRAY_NORMAL] = groups[mat][1]
		arrays[Mesh.ARRAY_INDEX] = groups[mat][2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, paint(mat))
	# The same shape as one piece, with the colours in its corners: one draw call.
	var whole := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	for mat in groups:
		var first: int = whole[0].size()
		whole[0].append_array(groups[mat][0])
		whole[1].append_array(groups[mat][1])
		var tones := PackedColorArray()
		tones.resize(groups[mat][0].size())
		tones.fill(FLAT[mat])
		whole[2].append_array(tones)
		for k: int in groups[mat][2]:
			whole[3].append(first + k)
	var flat := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = whole[0]
	arrays[Mesh.ARRAY_NORMAL] = whole[1]
	arrays[Mesh.ARRAY_COLOR] = whole[2]
	arrays[Mesh.ARRAY_INDEX] = whole[3]
	flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if not made.has("_flat"):
		made["_flat"] = ShaderMaterial.new()
		made["_flat"].shader = preload("res://shaders/bare.gdshader")
	flat.surface_set_material(0, made["_flat"])
	mesh.set_meta("flat", flat)
	flat.set_meta("full", mesh)
	made[name] = [mesh, eyes]
	return made[name]

# Swap the robots already standing between the two.
static func simplify(on: bool, world: Node) -> void:
	if on == plain:
		return
	plain = on
	for n in world.find_children("*", "MeshInstance3D", true, false):
		if n.mesh and n.mesh.has_meta("flat" if on else "full"):
			n.mesh = n.mesh.get_meta("flat" if on else "full")

func _part(parent: Node3D, name: String, list: Callable) -> Node3D:
	var got := join(name, list)
	var n := MeshInstance3D.new()
	n.mesh = got[0].get_meta("flat") if plain else got[0]
	parent.add_child(n)
	for e in got[1]:
		B.ball(n, e[0], eye, e[1], 0.7)
	return n

# ---------------- pieces ----------------

# Upper bone: a ball joint, a shaft and a piston beside it.
static func _upper_bone(long: float, r: float) -> Array:
	var side := Vector3(0, 0, r * 1.5)
	return ball("bone", r * 1.5) + rod("bone", r, Vector3.UP * r, Vector3.UP * long, r * 0.75) \
		+ ring("orange", r * 1.05, r * 0.25, Vector3.UP * long * 0.22) \
		+ rod("dark", r * 0.62, side + Vector3.UP * long * 0.14, side + Vector3.UP * long * 0.56) \
		+ rod("bone", r * 0.3, side + Vector3.UP * long * 0.55, side * 0.6 + Vector3.UP * long * 0.95) \
		+ ball("dark", r * 0.5, side + Vector3.UP * long * 0.14)

# Lower bones, each from a different robot.
static func _lower_bone(style: int, long: float, r: float) -> Array:
	var up := Vector3.UP
	var out := ball("bone", r * 1.35)
	match style:
		0:
			# An open frame round a piston, ending in a point.
			for a in 4:
				var s := Vector2.from_angle(a * PI / 2 + PI / 4) * r * 1.5
				out += rod("dark", r * 0.28, Vector3(s.x, long * 0.16, s.y), Vector3(s.x, long * 0.62, s.y))
			out += box("plate", Vector3(r * 3.0, r * 0.5, r * 3.0), up * long * 0.16)
			out += box("orange", Vector3(r * 3.0, r * 0.6, r * 3.0), up * long * 0.4)
			out += box("plate", Vector3(r * 3.0, r * 0.5, r * 3.0), up * long * 0.63)
			out += rod("bone", r * 0.7, Vector3.ZERO, up * long * 0.66)
			out += rod("bone", r * 0.75, up * long * 0.62, up * long, r * 0.12)
		1:
			# A plated shin with a broad foot.
			out += rod("bone", r * 0.7, Vector3.ZERO, up * long * 0.94)
			out += box("plate", Vector3(r * 2.6, long * 0.52, r * 1.4), Vector3(0, long * 0.46, -r * 0.9), Vector3(0.06, 0, 0))
			out += box("dark", Vector3(r * 3.4, r * 0.8, r * 4.2), Vector3(0, long * 0.97, -r * 0.5))
			out += rod("dark", r * 0.4, Vector3(0, long * 0.2, r * 1.3), Vector3(0, long * 0.85, r * 0.9))
		2:
			# Somebody's arm, walking on its fingers.
			out += rod("bone", r * 0.6, Vector3.ZERO, up * long * 0.72)
			out += box("plate", Vector3(r * 2.3, long * 0.42, r * 2.3), up * long * 0.36)
			out += ring("orange", r * 1.35, r * 0.2, up * long * 0.62)
			out += ball("bone", r * 1.0, up * long * 0.74)
			for a in 3:
				var s := Vector2.from_angle(a * TAU / 3.0 + 0.5)
				var mid := Vector3(s.x * r * 2.3, long * 0.86, s.y * r * 2.3)
				out += rod("dark", r * 0.38, up * long * 0.75, mid)
				out += rod("bone", r * 0.38, mid, Vector3(s.x * r * 1.6, long * 1.02, s.y * r * 1.6), r * 0.1)
		3:
			# A heavy leg with a slab of a foot.
			out += rod("bone", r * 0.85, Vector3.ZERO, up * long * 0.95)
			out += box("yellow", Vector3(r * 2.5, long * 0.6, r * 2.2), up * long * 0.45)
			out += box("dark", Vector3(r * 3.6, r * 1.0, r * 5.0), Vector3(0, long * 0.97, -r * 0.6))
			for x in [-1.0, 1.0]:
				out += rod("dark", r * 0.35, Vector3(x * r * 1.4, long * 0.1, r), Vector3(x * r * 1.4, long * 0.85, r))
	return out

# A factory arm is two truss beams, with a claw or a cutter on the end.
static func _beam(long: float, w: float) -> Array:
	var out := ball("bone", w * 1.05) + rod("dark", w * 0.8, Vector3(-w * 1.3, 0, 0), Vector3(w * 1.3, 0, 0))
	for x in [-1.0, 1.0]:
		out += box("yellow", Vector3(w * 0.35, long * 0.92, w * 1.5), Vector3(x * w * 0.85, long * 0.5, 0))
	for i in 4:
		out += rod("dark", w * 0.2, Vector3(-w * 0.8, long * (0.15 + 0.22 * i), -w * 0.5), Vector3(w * 0.8, long * (0.26 + 0.22 * i), w * 0.5))
	out += rod("dark", w * 0.42, Vector3(0, long * 0.08, w * 1.2), Vector3(0, long * 0.5, w * 1.2))
	out += rod("bone", w * 0.22, Vector3(0, long * 0.5, w * 1.2), Vector3(0, long * 0.9, w * 0.7))
	out += hose(w * 0.2, [Vector3(w * 1.2, 0.1, -w), Vector3(w * 1.9, long * 0.35, -w * 1.5), Vector3(w * 1.4, long * 0.7, -w * 1.2), Vector3(w * 0.6, long * 0.95, -w * 0.4)])
	return out

static func _claw(w: float, style: int) -> Array:
	var up := Vector3.UP
	var out := ball("bone", w * 1.1) + rod("dark", w * 0.9, Vector3.ZERO, up * w * 1.9) + ring("orange", w * 1.0, w * 0.2, up * w * 1.5)
	if style == 1:
		# A cutting disc.
		out += rod("bone", w * 1.9, Vector3(-0.03, w * 3.2, 0), Vector3(0.03, w * 3.2, 0))
		for i in 10:
			var a := i * TAU / 10.0
			out += box("dark", Vector3(0.05, w * 0.5, w * 0.5), Vector3(0, w * 3.2 + sin(a) * w * 1.95, cos(a) * w * 1.95), Vector3(-a + 0.6, 0, 0))
		out += box("yellow", Vector3(w * 1.2, w * 1.5, w * 2.6), Vector3(0, w * 2.2, 0))
		return out
	for i in 3:
		var s := Vector2.from_angle(i * TAU / 3.0)
		var knee := Vector3(s.x * w * 2.1, w * 3.0, s.y * w * 2.1)
		out += rod("bone", w * 0.5, up * w * 1.8, knee) + ball("dark", w * 0.55, knee)
		out += rod("plate", w * 0.5, knee, Vector3(s.x * w * 0.7, w * 5.2, s.y * w * 0.7), w * 0.12)
	return out

static func _scrapper_body() -> Array:
	var out := box("dark", Vector3(0.62, 0.34, 0.66), Vector3(0, 0, 0), Vector3(0.1, 0, 0.12))
	out += box("plate", Vector3(0.5, 0.12, 0.6), Vector3(-0.1, 0.22, 0.02), Vector3(0.12, 0.2, 0.18))
	out += box("orange", Vector3(0.34, 0.1, 0.4), Vector3(0.23, 0.2, 0.12), Vector3(0.1, -0.35, -0.3))
	# Half of a second robot's ribs.
	for i in 3:
		out += ring("bone", 0.27 - i * 0.025, 0.022, Vector3(0.05, 0.27 + i * 0.1, 0.1 + i * 0.035), Vector3(0.35, 0, 0.1))
	out += rod("bone", 0.05, Vector3(0.03, 0.1, 0.3), Vector3(0.1, 0.56, 0.3))
	out += ball("dark", 0.13, Vector3(0.06, 0.4, 0.14))
	# Its eyes: one good camera on a stalk, one small one low down.
	out += rod("dark", 0.04, Vector3(-0.1, 0.15, -0.2), Vector3(-0.13, 0.42, -0.34))
	out += lens(0.125, Vector3(-0.13, 0.45, -0.38))
	out += lens(0.07, Vector3(0.19, 0.08, -0.38))
	out += lens(0.05, Vector3(0.05, 0.02, -0.38))
	out += hose(0.028, [Vector3(-0.28, 0.1, 0.25), Vector3(-0.42, 0.42, 0.1), Vector3(-0.2, 0.55, -0.1), Vector3(-0.12, 0.44, -0.28)])
	out += hose(0.035, [Vector3(0.3, 0.05, 0.2), Vector3(0.46, 0.4, 0.2), Vector3(0.25, 0.6, 0.25), Vector3(0.05, 0.4, 0.2)])
	out += hose(0.022, [Vector3(0.3, -0.05, -0.2), Vector3(0.42, 0.25, -0.28), Vector3(0.2, 0.3, -0.2)])
	out += rod("dark", 0.012, Vector3(0.24, 0.2, 0.3), Vector3(0.34, 0.95, 0.42), 0.006)
	return out

static func _gunner_body() -> Array:
	var out := box("dark", Vector3(0.3, 0.16, 0.2), Vector3(0, 0.02, 0))
	for i in 4:
		out += ring("bone", 0.065, 0.022, Vector3(0, 0.12 + i * 0.05, 0.02))
	out += box("dark", Vector3(0.26, 0.34, 0.2), Vector3(0, 0.46, 0.03))
	for i in 3:
		out += ring("bone", 0.2 - i * 0.015, 0.016, Vector3(0, 0.34 + i * 0.09, 0.0), Vector3(0.12, 0, 0))
	# Armour: a chest plate and two unmatched shoulders.
	out += box("plate", Vector3(0.4, 0.26, 0.07), Vector3(0, 0.52, -0.19), Vector3(-0.15, 0, 0))
	out += box("orange", Vector3(0.1, 0.07, 0.02), Vector3(0.11, 0.56, -0.23), Vector3(-0.15, 0, 0))
	out += rod("bone", 0.045, Vector3(-0.34, 0.63, 0.02), Vector3(0.34, 0.63, 0.02))
	out += box("plate", Vector3(0.2, 0.09, 0.28), Vector3(0.36, 0.72, 0.0), Vector3(0, 0, -0.25))
	out += box("orange", Vector3(0.17, 0.08, 0.24), Vector3(-0.35, 0.71, 0.02), Vector3(0, 0, 0.3))
	# Head: a slab with a lit slot.
	out += rod("bone", 0.04, Vector3(0, 0.62, 0.02), Vector3(0, 0.8, 0))
	out += box("dark", Vector3(0.24, 0.17, 0.27), Vector3(0, 0.87, -0.03))
	out += box("plate", Vector3(0.27, 0.07, 0.3), Vector3(0, 0.97, -0.02), Vector3(0.08, 0, 0))
	out += [["eye", 0.045, Vector3(-0.055, 0.87, -0.17)], ["eye", 0.045, Vector3(0.055, 0.87, -0.17)], ["eye", 0.04, Vector3(0, 0.5, 0.17)]]
	out += rod("dark", 0.01, Vector3(0.09, 0.95, 0.08), Vector3(0.13, 1.25, 0.14), 0.005)
	out += hose(0.02, [Vector3(0.08, 0.84, 0.1), Vector3(0.2, 0.82, 0.24), Vector3(0.14, 0.6, 0.17)])
	out += hose(0.02, [Vector3(-0.08, 0.84, 0.1), Vector3(-0.2, 0.8, 0.24), Vector3(-0.14, 0.58, 0.17)])
	# Arms on the rifle.
	for s in [[Vector3(0.36, 0.62, 0.02), Vector3(0.44, 0.36, -0.06), Vector3(0.24, 0.38, -0.28)], [Vector3(-0.36, 0.62, 0.02), Vector3(-0.36, 0.34, -0.3), Vector3(0.14, 0.4, -0.66)]]:
		out += ball("bone", 0.075, s[0]) + rod("bone", 0.04, s[0], s[1]) + ball("bone", 0.055, s[1]) + rod("dark", 0.05, s[1], s[2], 0.03) + ball("dark", 0.05, s[2])
	out += box("dark", Vector3(0.09, 0.15, 0.62), Vector3(0.2, 0.43, -0.42))
	out += box("plate", Vector3(0.07, 0.07, 0.34), Vector3(0.2, 0.54, -0.42))
	out += rod("bone", 0.028, Vector3(0.2, 0.45, -0.7), Vector3(0.2, 0.45, -1.12)) + rod("dark", 0.042, Vector3(0.2, 0.45, -1.0), Vector3(0.2, 0.45, -1.14))
	out += box("orange", Vector3(0.06, 0.22, 0.1), Vector3(0.2, 0.3, -0.45), Vector3(0.2, 0, 0))
	return out

static func _loader_body() -> Array:
	var out := box("dark", Vector3(0.9, 0.35, 0.7), Vector3(0, 0.05, 0))
	out += rod("bone", 0.24, Vector3(0, 0.1, 0), Vector3(0, 0.4, 0))
	out += box("yellow", Vector3(1.25, 0.75, 1.0), Vector3(0, 0.72, 0.05), Vector3(0.08, 0, 0))
	out += box("dark", Vector3(0.8, 0.34, 0.3), Vector3(0, 0.72, -0.48))
	out += box("plate", Vector3(1.0, 0.16, 0.9), Vector3(-0.1, 1.15, 0.05), Vector3(0.05, 0.12, 0.08))
	out += lens(0.15, Vector3(-0.2, 0.74, -0.62)) + lens(0.09, Vector3(0.12, 0.8, -0.62)) + lens(0.07, Vector3(0.28, 0.66, -0.62))
	# A roll cage, with the last driver's seat still in it.
	for x in [-0.55, 0.55]:
		out += hose(0.045, [Vector3(x, 1.0, 0.5), Vector3(x, 1.6, 0.35), Vector3(x, 1.55, -0.3), Vector3(x, 1.0, -0.48)], "dark")
	out += rod("dark", 0.045, Vector3(-0.55, 1.6, 0.3), Vector3(0.55, 1.6, 0.3))
	# Exhausts and tanks.
	for x in [-0.3, 0.3]:
		out += rod("bone", 0.13, Vector3(x, 0.45, 0.66), Vector3(x, 1.05, 0.66)) + rod("dark", 0.06, Vector3(x, 1.05, 0.66), Vector3(x, 1.45, 0.72))
	# The ram.
	out += ball("bone", 0.24, Vector3(0.82, 0.85, 0))
	out += rod("yellow", 0.22, Vector3(0.9, 0.72, 0.35), Vector3(0.9, 0.5, -0.55))
	out += rod("bone", 0.12, Vector3(0.9, 0.5, -0.5), Vector3(0.9, 0.42, -0.9))
	out += box("plate", Vector3(0.56, 0.56, 0.3), Vector3(0.9, 0.4, -1.0), Vector3(-0.2, 0, 0)) + box("orange", Vector3(0.6, 0.14, 0.32), Vector3(0.9, 0.4, -1.01), Vector3(-0.2, 0, 0))
	# The other arm came from something smaller.
	out += ball("bone", 0.18, Vector3(-0.8, 0.9, 0)) + rod("bone", 0.1, Vector3(-0.8, 0.9, 0), Vector3(-1.0, 0.4, -0.15)) + ball("bone", 0.13, Vector3(-1.0, 0.4, -0.15))
	out += rod("dark", 0.11, Vector3(-1.0, 0.4, -0.15), Vector3(-0.86, 0.25, -0.7), 0.07)
	for a in 3:
		var s := Vector2.from_angle(a * TAU / 3.0) * 0.16
		out += rod("bone", 0.045, Vector3(-0.86, 0.25, -0.7), Vector3(-0.86 + s.x, 0.25 + s.y, -0.92)) + rod("bone", 0.045, Vector3(-0.86 + s.x, 0.25 + s.y, -0.92), Vector3(-0.86 + s.x * 0.4, 0.25 + s.y * 0.4, -1.1), 0.01)
	out += hose(0.05, [Vector3(0.5, 0.6, 0.5), Vector3(0.95, 1.2, 0.5), Vector3(1.05, 0.95, 0.1), Vector3(0.95, 0.7, -0.1)])
	out += hose(0.04, [Vector3(-0.5, 0.7, 0.4), Vector3(-0.95, 1.25, 0.2), Vector3(-0.95, 0.8, -0.05)])
	return out

static func _drone_body() -> Array:
	var out := ball("dark", 0.26) + ring("plate", 0.27, 0.05, Vector3.ZERO, Vector3(PI / 2, 0, 0)) + lens(0.17, Vector3(0, -0.02, -0.16))
	out += box("plate", Vector3(0.3, 0.1, 0.42), Vector3(0, 0.25, 0.08), Vector3(0.15, 0, 0)) + box("orange", Vector3(0.12, 0.06, 0.2), Vector3(0.05, 0.31, 0.1), Vector3(0.15, 0, 0.1))
	for x in [-1.0, 1.0]:
		out += rod("bone", 0.045, Vector3(x * 0.2, 0.06, 0), Vector3(x * 0.4, 0.1, 0))
		out += ring("plate", 0.3, 0.035, Vector3(x * 0.64, 0.1, 0)) + rod("dark", 0.07, Vector3(x * 0.64, 0.02, 0), Vector3(x * 0.64, 0.16, 0))
		out += rod("dark", 0.018, Vector3(x * 0.64 - 0.3, 0.06, 0), Vector3(x * 0.64 + 0.3, 0.06, 0))
	# Two little arms hang under it, and a gun.
	out += rod("dark", 0.05, Vector3(0, -0.22, 0.1), Vector3(0, -0.24, -0.42)) + rod("bone", 0.028, Vector3(0, -0.24, -0.4), Vector3(0, -0.245, -0.6))
	for x in [-1.0, 1.0]:
		out += rod("bone", 0.025, Vector3(x * 0.14, -0.2, 0.08), Vector3(x * 0.24, -0.45, 0.02)) + ball("bone", 0.035, Vector3(x * 0.24, -0.45, 0.02)) + rod("bone", 0.02, Vector3(x * 0.24, -0.45, 0.02), Vector3(x * 0.14, -0.66, -0.1), 0.004)
	out += hose(0.02, [Vector3(0.1, 0.1, 0.24), Vector3(0.12, -0.15, 0.42), Vector3(0.0, -0.4, 0.38), Vector3(-0.05, -0.7, 0.3)])
	return out

static func _assembler_base() -> Array:
	var out := []
	var base := CylinderMesh.new()
	base.top_radius = 0.95
	base.bottom_radius = 1.05
	base.height = 0.16
	base.radial_segments = 8
	out.append([base, "plate", Transform3D(Basis(), Vector3(0, 0.08, 0))])
	for i in 8:
		var s := Vector2.from_angle(i * TAU / 8.0 + 0.39) * 0.84
		out += rod("bone", 0.05, Vector3(s.x, 0.15, s.y), Vector3(s.x, 0.21, s.y))
	out += ring("yellow", 0.66, 0.07, Vector3(0, 0.2, 0))
	# Bits it has not used yet, and the cables it lives on.
	for i in 7:
		var a := i * TAU / 7.0 + 0.3
		var far := 1.45 + 0.35 * sin(i * 2.3)
		var s := Vector2.from_angle(a)
		var bend := Vector2.from_angle(a + 0.45 * sin(i * 1.7))
		out += hose(0.05 + 0.02 * (i % 2), [Vector3(s.x * 0.5, 0.35, s.y * 0.5), Vector3(s.x * 0.95, 0.24, s.y * 0.95), Vector3(s.x * 1.25, 0.05, s.y * 1.25), Vector3(bend.x * far, 0.04, bend.y * far)])
		if i % 2:
			out += box(["orange", "bone", "plate"][i / 2], Vector3(0.3, 0.14, 0.22), Vector3(bend.x * far, 0.08, bend.y * far), Vector3(0.2, i, 0.1))
	return out

static func _assembler_core() -> Array:
	var out := rod("dark", 0.55, Vector3(0, 0.18, 0), Vector3(0, 0.46, 0), 0.5) + rod("bone", 0.32, Vector3(0, 0.45, 0), Vector3(0, 0.98, 0))
	out += box("yellow", Vector3(0.62, 0.42, 0.62), Vector3(0, 0.74, 0)) + box("dark", Vector3(0.4, 0.3, 0.5), Vector3(0, 1.06, 0.02))
	out += lens(0.13, Vector3(0, 1.08, -0.3)) + lens(0.07, Vector3(0.19, 0.84, -0.34)) + lens(0.07, Vector3(-0.19, 0.84, -0.34))
	out += hose(0.045, [Vector3(0.3, 0.3, 0.3), Vector3(0.55, 0.8, 0.35), Vector3(0.3, 1.15, 0.2)]) + hose(0.045, [Vector3(-0.3, 0.3, 0.3), Vector3(-0.6, 0.7, 0.3), Vector3(-0.3, 1.1, 0.2)])
	return out

func _limb(name: String, a: float, b: float, up: Callable, lower: Callable, extra: Dictionary) -> Dictionary:
	var d := {"a": a, "b": b, "up": _part(self, name + "_u", up), "low": _part(self, name + "_l", lower), "p": [Vector3.ZERO, Vector3.UP, Vector3.UP], "gone": false, "hurt": 0.0, "seed": randf() * 10.0}
	d.merge(extra)
	limbs.append(d)
	return d

func _leg(style: int, a: float, b: float, r: float, extra: Dictionary) -> void:
	var d := {"foot": Vector2.INF, "step": 1.0, "from": Vector2.ZERO}
	d.merge(extra)
	_limb("leg%d_%.2f" % [style, r], a, b, _upper_bone.bind(a, r), _lower_bone.bind(style, b, r), d)

func build(kind_: String, eyes: StandardMaterial3D) -> void:
	kind = kind_
	eye = eyes
	time = randf() * 20.0
	match kind:
		"scrapper":
			trunk = _part(self, "scrapper", _scrapper_body)
			trunk.position.y = 0.66
			yaw = randf() * TAU
			for i in 5:
				var dir := Vector2.from_angle(TAU * i / 5.0 + randf_range(-0.15, 0.15))
				_leg([0, 2, 1, 0, 2][i], 0.62, 0.86, 0.058, {"dir": dir, "long": randf_range(0.98, 1.2)})
		"gunner":
			trunk = _part(self, "gunner", _gunner_body)
			for x in [-1.0, 1.0]:
				_leg(1, 0.48, 0.52, 0.045, {"hip": Vector2(x * 0.15, 0.0), "knee": -1.0})
			loose = [trunk]
		"loader":
			trunk = _part(self, "loader", _loader_body)
			for x in [-1.0, 1.0]:
				_leg(3, 0.5, 0.6, 0.11, {"hip": Vector2(x * 0.42, 0.05), "knee": 1.0})
			loose = [trunk]
		"drone":
			trunk = _part(self, "drone", _drone_body)
			for x in [-1.0, 1.0]:
				var fan := _part(trunk, "fan", func() -> Array: return box("dark", Vector3(0.5, 0.012, 0.07), Vector3.ZERO, Vector3(0.25, 0, 0)) + box("dark", Vector3(0.07, 0.012, 0.5), Vector3.ZERO, Vector3(0, 0, 0.25)))
				fan.position = Vector3(x * 0.64, 0.12, 0)
				fans.append(fan)
		"assembler":
			_part(self, "assembler_base", _assembler_base)
			trunk = _part(self, "assembler_core", _assembler_core)
			var turn := randf() * TAU
			for i in 3:
				var style: int = [0, 1, 0][i]
				var d := _limb("arm%d" % style, 2.3, 2.1, _beam.bind(2.3, 0.15), func() -> Array: return _beam(2.1, 0.11), {"thick": true, "ang": turn + TAU * i / 3.0, "out": 1.9, "tall": [1.5, 1.9, 1.2][i]})
				d["hand"] = _part(self, "claw%d" % style, _claw.bind(0.13, style))
			for i in 2:
				var d := _limb("tool", 0.8, 0.8, _upper_bone.bind(0.8, 0.05), _lower_bone.bind(0, 0.8, 0.045), {"thick": false, "ang": turn + PI * i + 0.6, "out": 0.75, "tall": 0.7})
				d["weld"] = true

# ---------------- motion ----------------

# Two bones from a to c, bending toward pole. They telescope if c is out of reach.
func _bend(d: Dictionary, a: Vector3, c: Vector3, pole: Vector3) -> void:
	var la: float = d.a
	var lb: float = d.b
	var to := c - a
	var far := maxf(to.length(), 0.05)
	var longer := maxf(1.0, far / ((la + lb) * 0.985))
	la *= longer
	lb *= longer
	var dir := to / far
	far = maxf(far, absf(la - lb) + 0.02)
	var x := (la * la - lb * lb + far * far) / (2.0 * far)
	var side := (pole - dir * pole.dot(dir)).normalized()
	var joint := a + dir * x + side * sqrt(maxf(0.0, la * la - x * x))
	d.p = [a, joint, c]
	d.up.transform = _bone(a, joint, longer, side)
	d.low.transform = _bone(joint, c, longer, side)

static func _bone(a: Vector3, b: Vector3, longer: float, side: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var x := y.cross(side)
	x = x.normalized() if x.length() > 0.05 else y.cross(Vector3.FORWARD).normalized()
	return Transform3D(Basis(x, y * longer, x.cross(y)), a)

# here: where the robot stands. turn: which way it faces, if its node turns.
func move(delta: float, here: Vector3, vel: Vector2, state: String, turn := 0.0, face := Vector2.ZERO) -> void:
	time += delta
	match kind:
		"scrapper":
			_move_scrapper(delta, here, vel, state, face)
		"assembler":
			_move_assembler(delta, face)
		"gunner", "loader":
			_walk(delta, here, vel, turn)
		"drone":
			for i in fans.size():
				fans[i].rotation.y += delta * (38.0 if i else -38.0)

# One foot stays put while the body passes over it, then swings forward.
func _step(d: Dictionary, ideal: Vector2, slack: float, rate: float, delta: float, free: bool) -> float:
	if d.foot == Vector2.INF or d.foot.distance_to(ideal) > 2.5:
		d.foot = ideal
		d.step = 1.0
	if d.step >= 1.0 and free and d.foot.distance_to(ideal) > slack:
		d.step = 0.0
		d.from = d.foot
	if d.step < 1.0:
		d.step = minf(1.0, d.step + delta * rate)
		d.foot = d.from.lerp(ideal, smoothstep(0.0, 1.0, d.step))
		return sin(d.step * PI)
	return 0.0

func _move_scrapper(delta: float, here: Vector3, vel: Vector2, state: String, face: Vector2) -> void:
	var at := Vector2(here.x, here.z)
	squash = lerpf(squash, 0.55 if state == "coil" else (1.25 if state == "lunge" else (0.75 if state == "build" else 1.0 + 0.05 * sin(time * 7.0))), minf(1.0, delta * 14.0))
	tip = tip.lerp(vel * 0.05, minf(1.0, delta * 6.0))
	if face.length() > 0.1:
		yaw = lerp_angle(yaw, atan2(-face.x, -face.y), minf(1.0, delta * 7.0))
	var size := 1.0 + 0.1 * grown
	# Losing legs drops a side of it.
	var sag := 0.05 * lost()
	trunk.basis = Basis(Vector3(1, 0, 0), clampf(tip.y, -0.4, 0.4)) * Basis(Vector3(0, 0, 1), clampf(-tip.x, -0.4, 0.4)) * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.05 * sin(time * 3.1)) * Basis.from_scale(Vector3.ONE * size)
	trunk.position = Vector3(0, 0.66 * squash * size - sag, 0)
	for i in limbs.size():
		var d: Dictionary = limbs[i]
		var dir: Vector2 = d.dir
		var ideal: Vector2 = at + dir * d.long * size + vel * 0.15
		var lift := _step(d, ideal, 0.42 + 0.06 * i if state != "lunge" else 0.1, 6.5, delta, true)
		var end: Vector2 = d.foot - at
		if end.length() > 1.45 * size:
			end = end.normalized() * 1.45 * size
			d.foot = at + end
		var hip := trunk.position + Vector3(dir.x * 0.27, 0.0, dir.y * 0.27) * size
		_bend(d, hip, Vector3(end.x, 0.03 + lift * 0.3 - here.y * 0.4, end.y), Vector3.UP * 1.0 + Vector3(dir.x, 0, dir.y) * 0.25)

func _walk(delta: float, here: Vector3, vel: Vector2, turn: float) -> void:
	var big := kind == "loader"
	var at := Vector2(here.x, here.z)
	var world := Basis(Vector3.UP, turn)
	var back := world.inverse()
	var fast := vel.length()
	var hips := lerpf(1.0 if big else 0.93, 0.42, low) + 0.025 * sin(time * 2.0)
	var rate := clampf(fast * (1.5 if big else 1.9), 5.0, 12.0)
	var rise := 0.0
	for i in 2:
		var d: Dictionary = limbs[i]
		var out := world * Vector3(d.hip.x * (1.25 + 0.5 * low), 0, d.hip.y)
		var ideal := at + Vector2(out.x, out.z) + vel * (0.2 if big else 0.13)
		var lift := _step(d, ideal, 0.16 + fast * 0.05, rate, delta, limbs[1 - i].step >= 0.55)
		rise += lift
		var foot := back * Vector3(d.foot.x - at.x, 0, d.foot.y - at.y)
		var most := 0.75 if big else 0.72
		if Vector2(foot.x, foot.z).length() > most:
			var short := Vector2(foot.x, foot.z).normalized() * most
			foot = Vector3(short.x, 0, short.y)
		foot.y = 0.04 + lift * (0.2 if big else 0.17)
		_bend(d, Vector3(d.hip.x, hips, d.hip.y), foot, Vector3(0, 0.1, d.knee))
	# The trunk rides on the hips and leans into the run.
	var ahead := back * Vector3(vel.x, 0, vel.y)
	tip = tip.lerp(Vector2(ahead.x, ahead.z) * (0.02 if big else 0.035), minf(1.0, delta * 8.0))
	trunk.position = Vector3(0, hips + 0.05 * rise, 0)
	trunk.rotation = Vector3(tip.y + 0.1 * low, 0.0, -tip.x + (limbs[0].step - limbs[1].step) * 0.03)

func _move_assembler(delta: float, face: Vector2) -> void:
	var sway := float(T.v.arm_sway)
	if face.length() > 0.1:
		yaw = lerp_angle(yaw, atan2(-face.x, -face.y), minf(1.0, delta * 2.5))
	trunk.rotation.y = yaw
	eye.emission_energy_multiplier = 3.0 + glow * 7.0
	for i in limbs.size():
		var d: Dictionary = limbs[i]
		# Servos: a quick move, then still.
		var beat: float = time * (0.55 if d.thick else 0.9) + d.seed
		var k := floorf(beat) + smoothstep(0.55, 0.95, beat - floorf(beat))
		var spot := Vector2(sin(k * 2.1 + d.seed), cos(k * 1.7)) * sway
		var ang: float = d.ang + spot.x * 0.4
		var out := Vector2.from_angle(ang)
		var far: float = d.out + spot.y * (0.35 if d.thick else 0.15)
		var hip := Vector3(out.x * 0.3, 0.95 if d.thick else 0.7, out.y * 0.3)
		var end := Vector3(out.x * far, d.tall + spot.y * 0.3, out.y * far)
		var pole := Vector3.UP * 1.0 + Vector3(out.x, 0, out.y) * 0.1
		if d.has("weld"):
			# It never stops working on itself.
			end = Vector3(out.x * 0.55, 0.45 + 0.2 * spot.y, out.y * 0.55) + Vector3(-out.y, 0, out.x) * spot.x * 0.4
			if host and not d.gone and randf() < delta * 5.0 and beat - floorf(beat) < 0.5:
				var w := global_position + end
				host.fx.spray(w, Vector3.UP, Color(0.6, 0.8, 1.0), 4, 4.0, 1.2, 0.25)
				if randf() < 0.5:
					host.fx.light(w, Color(0.5, 0.75, 1.0), 2.5, 3.5, 0.08)
		if i == striker:
			end = _strike(end)
		_bend(d, hip, end, pole)
		if d.has("hand"):
			var down: Vector3 = (Vector3.DOWN * 0.9 + (end - d.p[1]).normalized() * 0.5).normalized()
			d.hand.transform = Transform3D(along(down), end)

# Rear back, then come down along the floor, arching over whatever is in the way.
func _strike(rest: Vector3) -> Vector3:
	var flat := Vector3(target.x, 0, target.z)
	var way := flat.normalized()
	var back := -way * 0.7 + Vector3.UP * (3.5 + 0.04 * sin(time * 55.0))
	var end := rest.lerp(back, smoothstep(0.0, 1.0, wound))
	return end.lerp(flat + Vector3.UP * 0.55, struck)

# The best arm to strike with. -1 if none are left.
func pick_striker(dir: Vector2) -> int:
	var best := -1
	var most := -INF
	for i in limbs.size():
		var d: Dictionary = limbs[i]
		if d.gone or not d.get("thick", false):
			continue
		var score: float = Vector2(d.p[2].x, d.p[2].z).dot(dir) + randf()
		if score > most:
			most = score
			best = i
	return best

# ---------------- losing and finding limbs ----------------

func sheds() -> bool:
	return kind == "scrapper" or kind == "assembler"

# What can be hit away from the body: [from, to, radius, limb], flat on the ground plane.
func targets(here: Vector2) -> Array:
	var found := []
	if not sheds():
		return found
	for i in limbs.size():
		var d: Dictionary = limbs[i]
		if d.gone or d.has("weld"):
			continue
		if kind == "scrapper" or (i == striker and struck > 0.3):
			found.append([here + Vector2(d.p[0].x, d.p[0].z), here + Vector2(d.p[2].x, d.p[2].z), 0.13 if kind == "scrapper" else 0.24, i])
	return found

# The limb a shot into the body would tear: one on the side it came from.
func facing(dir: Vector2) -> int:
	var best := -1
	var most := -2.0
	if not sheds():
		return best
	for i in limbs.size():
		var d: Dictionary = limbs[i]
		if d.gone or d.has("weld"):
			continue
		var score := randf() * 1.2 if kind == "assembler" else -Vector2(d.dir).dot(dir)
		if score > most:
			most = score
			best = i
	return best

# Returns true when the limb comes off.
func wound_limb(i: int, amount: float, dir: Vector2, world: Node3D) -> bool:
	var d: Dictionary = limbs[i]
	d.hurt += amount
	if d.hurt < float(T.v.limb_tough) * (2.2 if d.get("thick", false) else 1.0):
		return false
	_detach(d, dir, world)
	return true

func _drop(nodes: Array, mid: Vector3, line: Vector3, wide: float, dir: Vector2, world: Node3D) -> void:
	var piece: Node3D = load("res://scripts/machine.gd").new()
	piece.kind = "scrap"
	piece.axis = line.normalized()
	piece.thick = wide
	world.add_child(piece)
	piece.global_position = global_transform * mid
	piece.global_basis = Basis(global_basis.get_rotation_quaternion())
	for n: Node3D in nodes:
		var copy := n.duplicate() as Node3D
		for m in [copy] + copy.find_children("*", "MeshInstance3D", true, false):
			m.material_overlay = null
		piece.add_child(copy)
		copy.transform = Transform3D(Basis(), -mid) * n.transform
	piece.fling = Vector3(dir.x, 0, dir.y) * randf_range(2.0, 5.0) + Vector3(randf_range(-1, 1), randf_range(2.5, 4.5), randf_range(-1, 1))
	piece.spin = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	if host:
		host.scraps.append(piece)

func _detach(d: Dictionary, dir: Vector2, world: Node3D) -> void:
	var nodes := [d.low]
	if d.has("hand"):
		nodes.append(d.hand)
	_drop(nodes, (d.p[1] + d.p[2]) / 2.0, d.p[2] - d.p[1], 0.09 if kind != "assembler" else 0.16, dir, world)
	d.gone = true
	d.low.visible = false
	if d.has("hand"):
		d.hand.visible = false

func lost() -> int:
	return limbs.filter(func(d: Dictionary) -> bool: return d.gone).size()

# Bolt a found piece on: a missing limb first, then extra armour. False if it needs nothing.
func attach() -> bool:
	for d in limbs:
		if d.gone:
			d.gone = false
			d.hurt = 0.0
			d.low.visible = true
			if d.has("hand"):
				d.hand.visible = true
			return true
	if kind != "scrapper" or grown >= int(T.v.grow_most):
		return false
	grown += 1
	var plate := _part(trunk, "plate%d" % (grown % 3), func() -> Array:
		return box(["plate", "orange", "yellow"][grown % 3], Vector3(0.44, 0.07, 0.34)) + rod("bone", 0.03, Vector3(-0.15, 0, 0.1), Vector3(-0.15, 0.07, 0.1)) + rod("bone", 0.03, Vector3(0.15, 0, -0.1), Vector3(0.15, 0.07, -0.1)))
	var a := grown * 2.1
	plate.position = Vector3(cos(a) * 0.3, 0.2 + 0.06 * grown, sin(a) * 0.3)
	plate.rotation = Vector3(sin(a) * 0.7, a, -cos(a) * 0.7)
	return true

func burst(dir: Vector2, world: Node3D) -> void:
	for d in limbs:
		if not d.gone:
			_detach(d, (dir + Vector2.from_angle(randf() * TAU)).normalized(), world)
	for n in loose:
		_drop([n], n.position + Vector3.UP * 0.4, Vector3.UP, 0.16 if kind == "gunner" else 0.5, dir, world)

# A loose piece: tumbles, clatters, lies there, and in the end sinks away.
func _process(delta: float) -> void:
	if kind != "scrap":
		return
	fade += delta
	var resting := position.y <= thick + 0.01 and absf(fling.y) < 1.0
	fling.y -= 18.0 * delta
	position += fling * delta
	if host and is_instance_valid(host.level):
		var clear: Vector2 = host.level.resolve(Vector2(position.x, position.z), 0.25)
		position = Vector3(clear.x, position.y, clear.y)
	if not resting:
		rotate_x(spin.x * delta)
		rotate_y(spin.y * delta)
		rotate_z(spin.z * delta)
	var over_edge: bool = host != null and is_instance_valid(host.level) and host.level.gap_at(Vector2(position.x, position.z))
	if over_edge:
		if position.y < -6.0:
			queue_free()
		return
	if position.y < thick:
		position.y = thick
		if fling.y < -2.5:
			if host:
				host.sfx.play("clank", -12.0, randf_range(0.6, 1.0), 0.1, 50)
				host.fx.spray(position, Vector3.UP, Color(1.0, 0.7, 0.3), 3, 4.0, 1.0, 0.2)
		fling = Vector3(fling.x * 0.6, -fling.y * 0.3 if fling.y < -2.0 else 0.0, fling.z * 0.6)
		spin *= 0.5
		# Settle on its side.
		var now := (basis * axis).normalized()
		var flat := Vector3(now.x, 0, now.z)
		if flat.length() > 0.05:
			var to := now.slerp(flat.normalized(), minf(1.0, delta * 12.0)).normalized()
			if now.distance_to(to) > 0.0005:
				basis = Basis(Quaternion(now, to)) * basis
	if fade > float(T.v.scrap_time):
		position.y = thick - (fade - float(T.v.scrap_time)) * 0.3
		if fade > float(T.v.scrap_time) + 2.0:
			queue_free()

func usable() -> bool:
	return kind == "scrap" and not useless and fade > 0.6 and fade < float(T.v.scrap_time) - 0.5
