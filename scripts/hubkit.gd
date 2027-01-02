extends RefCounted
# Our own doors and home hub pieces for the robot factory, built from numbers like the concrete
# kit (concrete.gd) and used the same way. A piece stands on the floor at its middle, faces +Z,
# and carries "size" (the ground it fills), "rects" (the solid parts) and, if it moves, "pose":
#
#   var d := Hubkit.piece("blast_door", self, Vector3(0, 0, -4))
#   Hubkit.pose(d, 1.0)                # 0 shut or at rest .. 1 open or working
#
# Nothing here is wired into a level yet.
const C := preload("res://scripts/concrete.gd")
const S := preload("res://scripts/surface.gd")
const B := preload("res://scripts/build.gd")
const PAINT := preload("res://shaders/plant_paint.gdshader")
const MONO := preload("res://assets/fonts/share_tech_mono.woff2")
const BOLD := preload("res://assets/fonts/chakra_petch_600.woff2")

const KINDS := {
	"blast_door": "two thick steel leaves that slide into concrete pockets",
	"shutter": "corrugated roller shutter that winds up into a hood",
	"drop_gate": "barred gate that lifts on chains",
	"crank_door": "heavy sliding door hung from a rail, worked by a hand wheel",
	"cage_gate": "pair of mesh leaves that swing open",
	"hatch": "round-shouldered pressure door with a wheel",
	"freight_lift": "caged lift platform with a folding scissor gate",
	"call_post": "post with two push buttons and a lamp",
	"winch_station": "the home base: cable drum, motor, gears and guide wheel",
	"console": "old upgrade console with tube screens, keys, switches and tape reels",
	"repair_bay": "cradle with two jointed repair arms",
	"breaker_board": "three big knife switches, gauges and fuses",
	"lamp_hanging": "enamel shade lamp on a chain",
	"lamp_wall": "caged wall lamp",
	"lamp_flood": "two floodlights on a tripod",
	"lamp_beacon": "red warning beacon on a post",
	"lamp_tubes": "hanging tube light with one tube dead",
}

# ---------------- materials ----------------

static func paint(name: String, colour: Color, metal := 0.25, rough := 0.55, o := {}) -> ShaderMaterial:
	var key := "hub_" + name
	var m := S.worn(key, colour, metal, rough, {})
	if not m.has_meta("full"):
		m.set_meta("full", PAINT)
		if not S.simple and not S.bare:
			m.shader = PAINT
		for k: String in o:
			m.set_shader_parameter(k, o[k])
	return m

static func green() -> ShaderMaterial: return paint("green", Color(0.12, 0.22, 0.18), 0.25, 0.55, {"chips": 0.35})
static func grey() -> ShaderMaterial: return paint("grey", Color(0.17, 0.2, 0.22), 0.45, 0.5)
static func dark() -> ShaderMaterial: return paint("dark", Color(0.055, 0.06, 0.065), 0.5, 0.5, {"chips": 0.35})
static func yellow() -> ShaderMaterial: return paint("yellow", Color(0.6, 0.38, 0.03), 0.15, 0.6)
static func hazard() -> ShaderMaterial: return paint("hazard", Color(0.62, 0.4, 0.03), 0.15, 0.6, {"stripes": 1.0})
static func red() -> ShaderMaterial: return paint("red", Color(0.33, 0.055, 0.03), 0.25, 0.55)
static func cream() -> ShaderMaterial: return paint("cream", Color(0.42, 0.38, 0.27), 0.1, 0.55, {"chips": 0.12, "rust": 0.25, "grime": 0.55})
static func blue() -> ShaderMaterial: return paint("blue", Color(0.07, 0.13, 0.2), 0.3, 0.55)
static func iron() -> ShaderMaterial: return paint("iron", Color(0.25, 0.23, 0.21), 0.8, 0.42, {"chips": 0.55, "rust": 0.8})
static func brass() -> ShaderMaterial: return paint("brass", Color(0.5, 0.31, 0.09), 0.85, 0.38, {"chips": 0.15, "rust": 0.2})
static func rubber() -> ShaderMaterial: return paint("rubber", Color(0.006, 0.006, 0.007), 0.0, 0.78, {"chips": 0.0, "rust": 0.0, "grime": 0.2, "scuff": 0.08})
static func china() -> ShaderMaterial: return paint("china", Color(0.6, 0.58, 0.5), 0.0, 0.3, {"chips": 0.15, "rust": 0.15})

static var _glows := {}

# Something that gives off its own light. Not cached when it will be switched.
static func glow(colour: Color, energy := 2.0, shared := true) -> StandardMaterial3D:
	var key := "%s%.2f" % [colour, energy]
	if shared and _glows.has(key):
		return _glows[key]
	var m := B.mat(colour * 0.35, 0.0, 0.35, colour, energy)
	if shared:
		_glows[key] = m
	return m

# ---------------- shapes ----------------

static func box(n: Node, size: Vector3, m: Material, at := Vector3.ZERO, rot := Vector3.ZERO, bevel := 0.02) -> MeshInstance3D:
	return C.box(n, size, m, at, rot, minf(bevel, minf(size.x, size.y) * 0.3))

# A round bar from one point to another.
static func rod(n: Node, a: Vector3, b: Vector3, r: float, m: Material, sides := 8) -> MeshInstance3D:
	var d := b - a
	var mi := B.tube(n, r, r, d.length(), m, (a + b) / 2.0, Vector3.ZERO, sides)
	var up := d.normalized()
	var x := up.cross(Vector3.BACK) if absf(up.z) < 0.99 else up.cross(Vector3.RIGHT)
	x = x.normalized()
	mi.basis = Basis(x, up, x.cross(up))
	return mi

# A drum or disc lying along an axis: 0 x, 1 y, 2 z.
static func disc(n: Node, r: float, long: float, axis: int, m: Material, at := Vector3.ZERO, sides := 24) -> MeshInstance3D:
	var turn := Vector3(0, 0, PI / 2) if axis == 0 else (Vector3.ZERO if axis == 1 else Vector3(PI / 2, 0, 0))
	return B.tube(n, r, r, long, m, at, turn, sides)

static func hoop(n: Node, r: float, thick: float, axis: int, m: Material, at := Vector3.ZERO, around := 32, through := 8) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r + thick
	t.rings = around
	t.ring_segments = through
	var turn := Vector3(0, 0, PI / 2) if axis == 0 else (Vector3.ZERO if axis == 1 else Vector3(PI / 2, 0, 0))
	return B.node(n, t, m, at, turn)

# A shape turned on a lathe about the upright axis. profile: (radius, height). Listed going up, the
# surface faces outward; listed going down, it faces inward.
static func lathe(n: Node, profile: PackedVector2Array, m: Material, at := Vector3.ZERO, sides := 24) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var p := profile[i]
		var q := profile[i + 1]
		var slope := Vector2(q.y - p.y, p.x - q.x).normalized()
		for s in sides:
			var a := s * TAU / sides
			var b := (s + 1) * TAU / sides
			var va := Vector3(cos(a), 0, sin(a))
			var vb := Vector3(cos(b), 0, sin(b))
			var quad := [va * p.x + Vector3.UP * p.y, vb * p.x + Vector3.UP * p.y, vb * q.x + Vector3.UP * q.y, va * q.x + Vector3.UP * q.y]
			var norms := [va, vb, vb, va]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal((norms[k] * slope.x + Vector3.UP * slope.y).normalized())
				st.add_vertex(quad[k])
	var mat := m
	return B.node(n, st.commit(), mat, at)

static func bolt(n: Node, at: Vector3, axis := 2, r := 0.035, m: Material = null) -> void:
	disc(n, r, 0.04, axis, m if m else iron(), at, 6)

static func rivets(n: Node, from: Vector3, to: Vector3, count: int, axis := 2, r := 0.028) -> void:
	for i in count:
		bolt(n, from.lerp(to, i / maxf(1.0, count - 1)), axis, r)

static func part(n: Node, at := Vector3.ZERO) -> Node3D:
	var p := Node3D.new()
	p.position = at
	n.add_child(p)
	return p

static func text(n: Node, words: String, at: Vector3, size := 0.18, colour := Color(0.85, 0.75, 0.5), font: Font = BOLD, lit := false) -> Label3D:
	var l := Label3D.new()
	l.text = words
	l.font = font
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = colour
	l.outline_size = 0
	l.shaded = not lit
	l.position = at
	n.add_child(l)
	return l

static func plate(n: Node, words: String, at: Vector3, wide: float, m: Material = null, colour := Color(0.04, 0.035, 0.03)) -> void:
	box(n, Vector3(wide, 0.22, 0.03), m if m else yellow(), at)
	text(n, words, at + Vector3(0, 0, 0.019), 0.13, colour)

# A lamp that lights its surroundings, with the light node kept so a level can dim it.
static func light(n: Node, at: Vector3, colour: Color, energy: float, reach: float) -> OmniLight3D:
	return B.lamp(n, colour, energy, reach, at)

# Diagonal wire mesh filling a frame in the x,y plane.
static func mesh_panel(n: Node, r: Rect2, z: float, step: float, m: Material) -> void:
	for dir in [1.0, -1.0]:
		var lo: float = r.position.x * dir - r.end.y if dir > 0 else -r.end.x - r.end.y
		var hi: float = r.end.x - r.position.y if dir > 0 else -r.position.x - r.position.y
		var c := lo + step / 2.0
		while c < hi:
			# The line x * dir - y = c, cut to the rectangle.
			var pts: Array[Vector2] = []
			for y in [r.position.y, r.end.y]:
				var x: float = (c + y) * dir
				if x >= r.position.x - 0.001 and x <= r.end.x + 0.001:
					pts.append(Vector2(x, y))
			for x in [r.position.x, r.end.x]:
				var y: float = x * dir - c
				if y > r.position.y and y < r.end.y:
					pts.append(Vector2(x, y))
			if pts.size() >= 2 and pts[0].distance_to(pts[1]) > 0.05:
				rod(n, Vector3(pts[0].x, pts[0].y, z), Vector3(pts[1].x, pts[1].y, z), 0.008, m, 4)
			c += step

# ---------------- the pieces ----------------

static func piece(kind: String, parent: Node, at: Vector3, turn := 0.0, o := {}) -> Node3D:
	var n := Node3D.new()
	n.name = kind
	n.position = at
	n.rotation.y = deg_to_rad(turn)
	parent.add_child(n)
	n.set_meta("size", Vector2.ONE)
	match kind:
		"blast_door": _blast_door(n, o)
		"shutter": _shutter(n, o)
		"drop_gate": _drop_gate(n, o)
		"crank_door": _crank_door(n, o)
		"cage_gate": _cage_gate(n, o)
		"hatch": _hatch(n, o)
		"freight_lift": _freight_lift(n, o)
		"call_post": _call_post(n, o)
		"winch_station": _winch_station(n, o)
		"console": _console(n, o)
		"repair_bay": _repair_bay(n, o)
		"breaker_board": _breaker_board(n, o)
		"lamp_hanging": _lamp_hanging(n, o)
		"lamp_wall": _lamp_wall(n, o)
		"lamp_flood": _lamp_flood(n, o)
		"lamp_beacon": _lamp_beacon(n, o)
		"lamp_tubes": _lamp_tubes(n, o)
	pose(n, o.get("pose", 0.0))
	return n

static func pose(n: Node3D, k: float) -> void:
	if n.has_meta("pose"):
		(n.get_meta("pose") as Callable).call(clampf(k, 0.0, 1.0))

static func _solid(n: Node3D, size: Vector2, rects: Array = []) -> void:
	n.set_meta("size", size)
	if not rects.is_empty():
		n.set_meta("rects", rects)

# ---------------- doors ----------------

# Concrete post each side of an opening, with a lintel across.
static func _surround(n: Node3D, gap: float, high: float, side: float, thick: float) -> void:
	for s in [-1.0, 1.0]:
		var x: float = s * (gap / 2.0 + side / 2.0)
		box(n, Vector3(side, high + 0.1, thick), C.mat(0.92), Vector3(x, (high + 0.1) / 2.0, 0), Vector3.ZERO, 0.08)
		box(n, Vector3(side + 0.14, 0.28, thick + 0.16), C.mat(0.76, 0.0), Vector3(x, 0.14, 0), Vector3.ZERO, 0.07)
	box(n, Vector3(gap + side * 2.0 + 0.2, 0.55, thick + 0.1), C.mat(1.08, 0.0), Vector3(0, high + 0.37, 0), Vector3.ZERO, 0.12)

static func _blast_door(n: Node3D, o: Dictionary) -> void:
	var gap: float = o.get("gap", 3.0)
	var high := 3.0
	var half := gap / 2.0
	var pocket := half + 0.25
	# The pockets the leaves run into: a thin concrete face front and back.
	for s in [-1.0, 1.0]:
		var x: float = s * (half + pocket / 2.0)
		for z in [-0.34, 0.34]:
			box(n, Vector3(pocket, high, 0.22), C.mat(0.92), Vector3(x, high / 2.0, z), Vector3.ZERO, 0.05)
			box(n, Vector3(pocket + 0.1, 0.28, 0.3), C.mat(0.76, 0.0), Vector3(x + s * 0.05, 0.14, z), Vector3.ZERO, 0.06)
			# Steel jamb on the lip of the opening.
			box(n, Vector3(0.16, high, 0.08), dark(), Vector3(s * (half + 0.08), high / 2.0, z + signf(z) * 0.13), Vector3.ZERO, 0.02)
			rivets(n, Vector3(s * (half + 0.08), 0.35, z + signf(z) * 0.18), Vector3(s * (half + 0.08), high - 0.2, z + signf(z) * 0.18), 8)
		box(n, Vector3(0.3, high + 0.1, 0.94), C.mat(0.86, 0.0), Vector3(s * (half + pocket + 0.12), (high + 0.1) / 2.0, 0), Vector3.ZERO, 0.08)
	var wide := gap + pocket * 2.0 + 0.6
	box(n, Vector3(wide, 0.6, 1.0), C.mat(1.06, 0.0), Vector3(0, high + 0.3, 0), Vector3.ZERO, 0.12)
	box(n, Vector3(gap + 0.5, 0.22, 0.1), dark(), Vector3(0, high + 0.12, 0.52))
	rivets(n, Vector3(-half, high + 0.12, 0.58), Vector3(half, high + 0.12, 0.58), 12)
	plate(n, str(o.get("sign", "SECTOR 07")), Vector3(0, high + 0.4, 0.52), 1.1)
	box(n, Vector3(gap + 0.4, 0.04, 0.5), iron(), Vector3(0, 0.02, 0))
	var lamp_m := glow(Color(1.0, 0.45, 0.05), 2.5, false)
	for s in [-1.0, 1.0]:
		var x: float = s * (half + 0.35)
		box(n, Vector3(0.26, 0.16, 0.14), dark(), Vector3(x, high + 0.36, 0.55))
		disc(n, 0.07, 0.07, 2, lamp_m, Vector3(x, high + 0.36, 0.63), 12)
	var lamp := light(n, Vector3(0, high + 0.35, 1.0), Color(1.0, 0.5, 0.12), 0.8, 3.5)
	var leaves: Array[Node3D] = []
	for s in [-1.0, 1.0]:
		var leaf := part(n)
		leaves.append(leaf)
		var x: float = s * half / 2.0
		box(leaf, Vector3(half - 0.01, high - 0.06, 0.3), grey(), Vector3(x, high / 2.0, 0), Vector3.ZERO, 0.04)
		for z in [-1.0, 1.0]:
			var f: float = z * 0.17
			# Raised border and stiffening ribs.
			for y in [0.18, 1.0, 2.05, high - 0.18]:
				box(leaf, Vector3(half - 0.08, 0.17, 0.07), grey(), Vector3(x, y, f), Vector3.ZERO, 0.025)
				rivets(leaf, Vector3(x - half * 0.36, y, f + z * 0.045), Vector3(x + half * 0.36, y, f + z * 0.045), 5)
			box(leaf, Vector3(0.14, high - 0.2, 0.08), grey(), Vector3(s * (half - 0.12), high / 2.0, f), Vector3.ZERO, 0.025)
			box(leaf, Vector3(0.2, high - 0.12, 0.085), hazard(), Vector3(s * 0.12, high / 2.0, f), Vector3.ZERO, 0.02)
			# A bracing strut across the middle panel.
			box(leaf, Vector3(1.25, 0.11, 0.045), dark(), Vector3(x + s * 0.04, 1.52, z * 0.165), Vector3(0, 0, -s * z * 0.6 if z > 0 else s * 0.6), 0.015)
			# The lock hub.
			var hub := Vector3(s * 0.52, 1.52, z * 0.22)
			disc(leaf, 0.27, 0.09, 2, dark(), hub)
			hoop(leaf, 0.2, 0.035, 2, iron(), hub + Vector3(0, 0, z * 0.07), 24, 6)
			for a in 6:
				var arm := Vector2.from_angle(a * PI / 3.0) * 0.2
				rod(leaf, hub + Vector3(0, 0, z * 0.07), hub + Vector3(arm.x, arm.y, z * 0.07), 0.025, iron(), 6)
			disc(leaf, 0.06, 0.1, 2, red(), hub + Vector3(0, 0, z * 0.08), 10)
		# Interlocking teeth down the meeting edge.
		for i in 7:
			if i % 2 == (0 if s < 0 else 1):
				box(leaf, Vector3(0.14, 0.34, 0.22), iron(), Vector3(-s * 0.05, 0.35 + i * 0.4, 0), Vector3.ZERO, 0.04)
		text(leaf, "0" if s < 0 else "7", Vector3(s * 0.92, 2.45, 0.215), 0.5, Color(0.75, 0.72, 0.6, 0.9))
	var pose_ := func(k: float) -> void:
		var e := smoothstep(0.0, 1.0, k)
		for i in 2:
			leaves[i].position.x = (-1.0 if i == 0 else 1.0) * e * (half - 0.12)
		lamp_m.emission = Color(1.0, 0.45, 0.05).lerp(Color(0.2, 1.0, 0.35), e)
		lamp.light_color = lamp_m.emission
	n.set_meta("pose", pose_)
	_solid(n, Vector2(wide, 1.0), [Rect2(-wide / 2.0, -0.5, wide / 2.0 - half, 1.0), Rect2(half, -0.5, wide / 2.0 - half, 1.0)])

static func _shutter(n: Node3D, o: Dictionary) -> void:
	var gap: float = o.get("gap", 3.0)
	var high := 2.9
	_surround(n, gap, high + 0.35, 0.65, 0.8)
	for s in [-1.0, 1.0]:
		var x: float = s * (gap / 2.0 - 0.02)
		for z in [-0.12, 0.12]:
			box(n, Vector3(0.14, high, 0.06), iron(), Vector3(x, high / 2.0, z))
		rivets(n, Vector3(x, 0.3, 0.165), Vector3(x, high - 0.25, 0.165), 9, 2, 0.022)
	# The hood over the rolled-up slats, with its drum ends and chain.
	box(n, Vector3(gap + 0.35, 0.55, 0.55), green(), Vector3(0, high + 0.25, 0.22), Vector3.ZERO, 0.14)
	for s in [-1.0, 1.0]:
		disc(n, 0.25, 0.08, 0, dark(), Vector3(s * (gap / 2.0 + 0.2), high + 0.25, 0.25))
		bolt(n, Vector3(s * (gap / 2.0 + 0.26), high + 0.25, 0.25), 0, 0.07)
		box(n, Vector3(0.06, 0.6, 0.58), dark(), Vector3(s * gap * 0.25, high + 0.25, 0.22))
	for i in 12:
		hoop(n, 0.04, 0.011, 2 if i % 2 == 0 else 0, iron(), Vector3(gap / 2.0 + 0.32, high + 0.05 - i * 0.065, 0.46), 10, 4)
	rod(n, Vector3(gap / 2.0 + 0.32, high + 0.1, 0.46), Vector3(gap / 2.0 + 0.32, 1.6, 0.46), 0.008, iron(), 5)
	plate(n, str(o.get("sign", "STORES")), Vector3(0, high + 0.28, 0.52), 0.9)
	var slats: Array[Node3D] = []
	var count := 15
	var each := high / count
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in count:
		var slat := part(n, Vector3(0, each * (i + 0.5), 0))
		slats.append(slat)
		var m: Material = paint("slat", Color(0.26, 0.29, 0.27), 0.5, 0.45, {"chips": 0.55, "rust": 0.9}) if i > 0 else hazard()
		box(slat, Vector3(gap - 0.06, each - 0.015, 0.07), m, Vector3.ZERO, Vector3.ZERO, 0.03)
		disc(slat, 0.045, gap - 0.08, 0, m, Vector3(0, 0, 0.025), 8)
		# One or two have been stove in.
		if i == 5 or i == 6:
			slat.rotation = Vector3(0, rng.randf_range(-0.03, 0.03), 0.018)
			slat.position.z = -0.035
	box(slats[0], Vector3(0.5, 0.05, 0.06), dark(), Vector3(0, 0, 0.09))
	for x in [-0.23, 0.23]:
		box(slats[0], Vector3(0.05, 0.05, 0.08), dark(), Vector3(x, 0, 0.06))
	var pose_ := func(k: float) -> void:
		var lift := smoothstep(0.0, 1.0, k) * (high - 0.25)
		for i in count:
			var y := each * (i + 0.5) + lift
			slats[i].position.y = y
			slats[i].visible = y < high
	n.set_meta("pose", pose_)
	var side := 0.65
	_solid(n, Vector2(gap + side * 2.0, 0.9), [Rect2(-gap / 2.0 - side, -0.45, side, 0.9), Rect2(gap / 2.0, -0.45, side, 0.9)])

static func _drop_gate(n: Node3D, o: Dictionary) -> void:
	var gap: float = o.get("gap", 3.0)
	var high := 2.8
	for s in [-1.0, 1.0]:
		var x: float = s * (gap / 2.0 + 0.2)
		# An I-beam upright on a concrete foot.
		box(n, Vector3(0.6, 0.35, 0.7), C.mat(0.82, 0.0), Vector3(x, 0.175, 0), Vector3.ZERO, 0.09)
		for z in [-0.18, 0.18]:
			box(n, Vector3(0.36, high * 2.0 - 0.9, 0.06), green(), Vector3(x, (high * 2.0 - 0.9) / 2.0, z))
		box(n, Vector3(0.07, high * 2.0 - 0.9, 0.36), green(), Vector3(x, (high * 2.0 - 0.9) / 2.0, 0))
		rivets(n, Vector3(x, 0.55, 0.22), Vector3(x, high * 2.0 - 1.1, 0.22), 14)
		box(n, Vector3(0.5, 0.12, 0.5), dark(), Vector3(x, 0.4, 0))
	var top := high * 2.0 - 0.85
	box(n, Vector3(gap + 0.9, 0.34, 0.46), green(), Vector3(0, top, 0))
	box(n, Vector3(gap + 0.9, 0.09, 0.5), hazard(), Vector3(0, top - 0.2, 0))
	plate(n, str(o.get("sign", "NO ENTRY")), Vector3(0, top, 0.245), 1.0, red(), Color(0.9, 0.85, 0.7))
	var wheels: Array[Node3D] = []
	var chains: Array[MeshInstance3D] = []
	var weights: Array[Node3D] = []
	for s in [-1.0, 1.0]:
		var wheel := part(n, Vector3(s * (gap / 2.0 - 0.12), top + 0.38, 0))
		wheels.append(wheel)
		hoop(wheel, 0.24, 0.04, 2, iron(), Vector3.ZERO, 24, 6)
		for a in 5:
			var arm := Vector2.from_angle(a * TAU / 5.0) * 0.24
			rod(wheel, Vector3.ZERO, Vector3(arm.x, arm.y, 0), 0.022, iron(), 6)
		disc(wheel, 0.06, 0.14, 2, dark(), Vector3.ZERO, 10)
		box(n, Vector3(0.1, 0.4, 0.08), dark(), Vector3(s * (gap / 2.0 - 0.12), top + 0.3, -0.12))
		chains.append(rod(n, Vector3(s * (gap / 2.0 - 0.36), top + 0.38, 0), Vector3(s * (gap / 2.0 - 0.36), high - 0.1, 0), 0.022, iron(), 6))
		var w := part(n, Vector3(s * (gap / 2.0 + 0.55), 3.2, 0))
		weights.append(w)
		for i in 4:
			box(w, Vector3(0.24, 0.15, 0.3), dark(), Vector3(0, i * 0.17, 0), Vector3.ZERO, 0.04)
		rod(n, Vector3(s * (gap / 2.0 + 0.55), 3.9, 0), Vector3(s * (gap / 2.0 + 0.55), top + 0.38, 0), 0.015, iron(), 6)
		rod(n, Vector3(s * (gap / 2.0 - 0.12), top + 0.62, 0), Vector3(s * (gap / 2.0 + 0.55), top + 0.38, 0), 0.022, iron(), 6)
	var gate := part(n)
	var bars := 11
	for i in bars:
		var x := -gap / 2.0 + 0.14 + i * (gap - 0.28) / (bars - 1)
		rod(gate, Vector3(x, 0.16, 0), Vector3(x, high, 0), 0.032, iron())
		lathe(gate, PackedVector2Array([Vector2(0.001, 0.0), Vector2(0.06, 0.14), Vector2(0.032, 0.17)]), iron(), Vector3(x, 0.02, 0), 8)
	for y in [0.3, 1.15, 2.0, high]:
		box(gate, Vector3(gap - 0.06, 0.11, 0.1), hazard() if y == 0.3 else dark(), Vector3(0, y, 0))
		for i in bars:
			bolt(gate, Vector3(-gap / 2.0 + 0.14 + i * (gap - 0.28) / (bars - 1), y, 0.062), 2, 0.026)
	var pose_ := func(k: float) -> void:
		var lift := smoothstep(0.0, 1.0, k) * (high - 0.45)
		gate.position.y = lift
		for i in 2:
			var long: float = top + 0.38 - (high - 0.1 + lift)
			(chains[i].mesh as CylinderMesh).height = maxf(0.05, long)
			chains[i].position.y = top + 0.38 - long / 2.0
			wheels[i].rotation.z = lift * 4.0 * (1.0 if i == 0 else -1.0)
			weights[i].position.y = 3.2 - lift
	# Each gate owns its chain meshes, so that changing one does not move the rest.
	for c in chains:
		c.mesh = c.mesh.duplicate()
	n.set_meta("pose", pose_)
	var half := gap / 2.0
	_solid(n, Vector2(gap + 1.5, 0.7), [Rect2(-half - 0.75, -0.35, 0.75, 0.7), Rect2(half, -0.35, 0.75, 0.7)])

static func _crank_door(n: Node3D, o: Dictionary) -> void:
	var gap: float = o.get("gap", 3.0)
	var high := 2.9
	_surround(n, gap, high + 0.25, 0.55, 0.6)
	var rail_y := high + 0.18
	box(n, Vector3(gap * 2.0 + 0.9, 0.12, 0.14), iron(), Vector3(gap / 2.0 + 0.1, rail_y, 0.52))
	for i in 5:
		var x := -gap / 2.0 - 0.1 + i * (gap * 2.0 + 0.4) / 4.0
		box(n, Vector3(0.14, 0.14, 0.24), dark(), Vector3(x, rail_y, 0.42))
		bolt(n, Vector3(x, rail_y, 0.6), 2, 0.045)
	box(n, Vector3(gap * 2.0 + 0.5, 0.05, 0.12), iron(), Vector3(gap / 2.0 + 0.1, 0.025, 0.5))
	var end_x := gap * 1.5 + 0.55
	box(n, Vector3(0.34, 0.16, 0.44), C.mat(0.8, 0.0), Vector3(end_x, 0.08, 0.42), Vector3.ZERO, 0.05)
	box(n, Vector3(0.16, rail_y + 0.08, 0.14), green(), Vector3(end_x, (rail_y + 0.08) / 2.0, 0.36), Vector3.ZERO, 0.03)
	rod(n, Vector3(end_x, rail_y - 0.7, 0.38), Vector3(end_x - 0.6, rail_y - 0.04, 0.48), 0.035, iron())
	var leaf := part(n, Vector3(0, 0, 0.5))
	var red_ := paint("door_red", Color(0.27, 0.075, 0.035), 0.35, 0.55, {"chips": 0.6, "rust": 0.9})
	box(leaf, Vector3(gap + 0.24, high - 0.16, 0.14), red_, Vector3(0, high / 2.0 - 0.02, 0))
	for i in 6:
		box(leaf, Vector3(0.06, high - 0.5, 0.05), red_, Vector3(-gap / 2.0 + 0.32 + i * (gap - 0.64) / 5.0, high / 2.0 - 0.02, 0.085))
	for y in [0.2, high / 2.0, high - 0.24]:
		box(leaf, Vector3(gap + 0.26, 0.18, 0.08), dark(), Vector3(0, y, 0.09))
		rivets(leaf, Vector3(-gap / 2.0, y, 0.14), Vector3(gap / 2.0, y, 0.14), 11)
	for s in [-1.0, 1.0]:
		box(leaf, Vector3(0.16, high - 0.16, 0.08), dark(), Vector3(s * (gap / 2.0 + 0.04), high / 2.0 - 0.02, 0.09))
	for y in [0.75, 2.12]:
		box(leaf, Vector3(gap * 1.04, 0.1, 0.04), dark(), Vector3(0, y, 0.09), Vector3(0, 0, 0.36 if y < 1.5 else -0.36))
	box(leaf, Vector3(0.08, 0.5, 0.06), yellow(), Vector3(-gap / 2.0 + 0.3, 1.25, 0.18))
	var wheels: Array[Node3D] = []
	for x in [-gap * 0.32, gap * 0.32]:
		box(leaf, Vector3(0.12, 0.55, 0.05), iron(), Vector3(x, high + 0.08, 0.12))
		var w := part(leaf, Vector3(x, rail_y + 0.16, 0.06))
		wheels.append(w)
		disc(w, 0.12, 0.09, 2, dark(), Vector3.ZERO, 16)
		hoop(w, 0.12, 0.025, 2, iron(), Vector3.ZERO, 18, 6)
		box(w, Vector3(0.18, 0.04, 0.12), iron())
	# The crank pedestal.
	var base := Vector3(-gap / 2.0 - 0.42, 0, 1.0)
	box(n, Vector3(0.5, 0.14, 0.5), C.mat(0.8, 0.0), base + Vector3(0, 0.07, 0), Vector3.ZERO, 0.04)
	box(n, Vector3(0.22, 0.95, 0.2), green(), base + Vector3(0, 0.6, 0), Vector3.ZERO, 0.05)
	box(n, Vector3(0.36, 0.34, 0.26), green(), base + Vector3(0, 1.15, 0), Vector3.ZERO, 0.09)
	var wheel := part(n, base + Vector3(0, 1.15, 0.22))
	hoop(wheel, 0.33, 0.032, 2, yellow(), Vector3.ZERO, 28, 8)
	for a in 4:
		var arm := Vector2.from_angle(a * PI / 2.0 + 0.4) * 0.33
		rod(wheel, Vector3.ZERO, Vector3(arm.x, arm.y, 0), 0.022, iron(), 6)
	disc(wheel, 0.07, 0.1, 2, dark(), Vector3.ZERO, 12)
	rod(wheel, Vector3(0.23, 0.23, 0), Vector3(0.23, 0.23, 0.15), 0.028, iron(), 8)
	var pose_ := func(k: float) -> void:
		var x := smoothstep(0.0, 1.0, k) * (gap + 0.05)
		leaf.position.x = x
		wheel.rotation.z = -k * TAU * 3.0 + 0.3
		for w in wheels:
			w.rotation.z = -x / 0.12
	n.set_meta("pose", pose_)
	var half := gap / 2.0
	_solid(n, Vector2(gap + 1.1, 1.4), [Rect2(-half - 0.55, -0.3, 0.55, 0.6), Rect2(half, -0.3, 0.55, 0.6), Rect2(base.x - 0.25, 0.75, 0.5, 0.5)])

static func _cage_gate(n: Node3D, o: Dictionary) -> void:
	var gap: float = o.get("gap", 3.0)
	var high := 2.4
	var wire := paint("wire", Color(0.28, 0.28, 0.26), 0.8, 0.45, {"chips": 0.5, "rust": 0.7})
	var leaves: Array[Node3D] = []
	for s in [-1.0, 1.0]:
		var px: float = s * (gap / 2.0 + 0.1)
		box(n, Vector3(0.44, 0.22, 0.44), C.mat(0.82, 0.0), Vector3(px, 0.11, 0), Vector3.ZERO, 0.08)
		box(n, Vector3(0.16, high + 0.35, 0.16), yellow(), Vector3(px, (high + 0.35) / 2.0, 0), Vector3.ZERO, 0.03)
		box(n, Vector3(0.22, 0.06, 0.22), dark(), Vector3(px, high + 0.38, 0))
		var leaf := part(n, Vector3(s * gap / 2.0, 0, 0))
		leaves.append(leaf)
		var w := gap / 2.0 - 0.03
		var mid: float = -s * w / 2.0
		for x in [-s * 0.05, -s * w]:
			rod(leaf, Vector3(x, 0.14, 0), Vector3(x, high, 0), 0.036, yellow())
		for y in [0.14, 1.0, high]:
			rod(leaf, Vector3(-s * 0.05, y, 0), Vector3(-s * w, y, 0), 0.036, yellow())
		mesh_panel(leaf, Rect2(mid - w / 2.0 + 0.05, 0.18, w - 0.1, 0.78), 0.0, 0.14, wire)
		mesh_panel(leaf, Rect2(mid - w / 2.0 + 0.05, 1.04, w - 0.1, high - 1.08), 0.0, 0.14, wire)
		for y in [0.45, high - 0.35]:
			box(leaf, Vector3(0.22, 0.1, 0.09), dark(), Vector3(-s * 0.06, y, 0))
			disc(leaf, 0.045, 0.18, 1, iron(), Vector3(0, y, 0), 8)
		box(leaf, Vector3(0.14, 0.24, 0.1), dark(), Vector3(-s * (w - 0.03), 1.15, 0))
		if s > 0:
			plate(leaf, "CAGE 2", Vector3(mid, 1.55, 0.06), 0.62)
	rod(leaves[0], Vector3(gap / 2.0 - 0.18, 1.15, 0.07), Vector3(gap / 2.0 + 0.12, 1.15, 0.07), 0.022, iron())
	var pose_ := func(k: float) -> void:
		var e := smoothstep(0.0, 1.0, k)
		leaves[0].rotation.y = -e * 1.75
		leaves[1].rotation.y = e * 1.6
	n.set_meta("pose", pose_)
	_solid(n, Vector2(gap + 0.6, 0.44), [Rect2(-gap / 2.0 - 0.32, -0.22, 0.44, 0.44), Rect2(gap / 2.0 - 0.12, -0.22, 0.44, 0.44)])

static func _hatch(n: Node3D, o: Dictionary) -> void:
	var w := 1.4
	var high := 2.25
	_surround(n, w + 0.1, high + 0.25, 0.7, 0.75)
	box(n, Vector3(w + 0.1, 0.24, 0.5), C.mat(0.8, 0.0), Vector3(0, 0.12, 0), Vector3.ZERO, 0.05)
	var outline := func(wide: float, tall: float, cut: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for c in [[1.0, -1.0, -PI / 2], [1.0, 1.0, 0.0], [-1.0, 1.0, PI / 2], [-1.0, -1.0, PI]]:
			var mid := Vector2(c[0] * (wide / 2.0 - cut), c[1] * (tall / 2.0 - cut))
			for i in 5:
				pts.append(mid + Vector2.from_angle(c[2] + i * PI / 8.0) * cut)
		return pts
	var mid_y := 0.26 + high / 2.0
	# Steel filling the corners round the door.
	for s in [-1.0, 1.0]:
		box(n, Vector3(0.12, high, 0.2), dark(), Vector3(s * (w / 2.0 + 0.04), mid_y, 0.05))
	box(n, Vector3(w + 0.2, 0.14, 0.2), dark(), Vector3(0, mid_y + high / 2.0 + 0.04, 0.05))
	var door := part(n, Vector3(-w / 2.0 + 0.04, 0, 0.12))
	var cx := w / 2.0 - 0.04
	C._node(door, C.extrude(outline.call(w - 0.08, high - 0.04, 0.4), 0.16, 0.035), green(), Vector3(cx, mid_y, 0))
	C._node(door, C.extrude(outline.call(w - 0.32, high - 0.3, 0.32), 0.07, 0.025), green(), Vector3(cx, mid_y, 0.1))
	for i in 14:
		var a := i * TAU / 14.0
		bolt(door, Vector3(cx + cos(a) * (w / 2.0 - 0.13), mid_y + sin(a) * (high / 2.0 - 0.13), 0.1), 2, 0.032)
	# Porthole.
	hoop(door, 0.19, 0.045, 2, brass(), Vector3(cx, mid_y + 0.52, 0.16), 28, 8)
	disc(door, 0.17, 0.03, 2, glow(Color(0.25, 0.55, 0.45), 0.5), Vector3(cx, mid_y + 0.52, 0.14), 24)
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		bolt(door, Vector3(cx + cos(a) * 0.26, mid_y + 0.52 + sin(a) * 0.26, 0.145), 2, 0.025, brass())
	var wheel := part(door, Vector3(cx, mid_y - 0.18, 0.25))
	hoop(wheel, 0.27, 0.03, 2, red(), Vector3.ZERO, 28, 8)
	for a in 3:
		var arm := Vector2.from_angle(a * TAU / 3.0 + PI / 2) * 0.27
		rod(wheel, Vector3.ZERO, Vector3(arm.x, arm.y, 0), 0.02, iron(), 6)
	disc(wheel, 0.065, 0.13, 2, iron(), Vector3(0, 0, -0.04), 12)
	for s in [[-1.0, 0.7], [-1.0, -0.7], [1.0, 0.45], [1.0, -0.55]]:
		var end := Vector3(cx + s[0] * (w / 2.0 - 0.17), mid_y + s[1], 0.17)
		rod(door, Vector3(cx, mid_y - 0.18, 0.17), end, 0.018, iron(), 6)
		box(door, Vector3(0.17, 0.09, 0.07), dark(), end)
	for y in [mid_y - 0.65, mid_y + 0.65]:
		disc(door, 0.055, 0.28, 1, iron(), Vector3(0.0, y, 0.06), 10)
		box(door, Vector3(0.26, 0.12, 0.05), dark(), Vector3(0.14, y, 0.1))
	plate(n, "PUMP ROOM", Vector3(0, high + 0.52, 0.45), 0.85)
	var pose_ := func(k: float) -> void:
		wheel.rotation.z = -smoothstep(0.0, 0.35, k) * TAU
		door.rotation.y = -smoothstep(0.3, 1.0, k) * 1.9
	n.set_meta("pose", pose_)
	var half := (w + 0.1) / 2.0
	_solid(n, Vector2(half * 2.0 + 1.4, 0.8), [Rect2(-half - 0.7, -0.4, 0.7, 0.8), Rect2(half, -0.4, 0.7, 0.8)])

static func _freight_lift(n: Node3D, o: Dictionary) -> void:
	var w := 3.4
	var h := w / 2.0
	var high := 3.4
	# Deck of chequer plate inside a striped edge.
	box(n, Vector3(w, 0.12, w), iron(), Vector3(0, 0.03, 0))
	var tread := paint("tread", Color(0.17, 0.17, 0.165), 0.75, 0.45, {"chips": 0.35})
	for i in 13:
		for k in 13:
			var turn := PI / 4 if (i + k) % 2 == 0 else -PI / 4
			box(n, Vector3(0.15, 0.015, 0.035), tread, Vector3(-1.44 + i * 0.24, 0.095, -1.44 + k * 0.24), Vector3(0, turn, 0), 0.004)
	for s in [-1.0, 1.0]:
		box(n, Vector3(w + 0.1, 0.06, 0.16), yellow(), Vector3(0, 0.1, s * (h - 0.06)))
		box(n, Vector3(0.16, 0.06, w - 0.2), yellow(), Vector3(s * (h - 0.06), 0.1, 0))
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var p := Vector3(x * (h + 0.08), 0, z * (h + 0.08))
			box(n, Vector3(0.36, 0.25, 0.36), C.mat(0.82, 0.0), p + Vector3(0, 0.125, 0), Vector3.ZERO, 0.07)
			box(n, Vector3(0.18, high, 0.18), green(), p + Vector3(0, high / 2.0, 0), Vector3.ZERO, 0.03)
			rivets(n, p + Vector3(0, 0.5, z * 0.1 if z > 0 else 0.1), p + Vector3(0, high - 0.3, z * 0.1 if z > 0 else 0.1), 8, 2, 0.022)
	# Top frame, winding sheaves and hoist ropes.
	for s in [-1.0, 1.0]:
		box(n, Vector3(w + 0.35, 0.22, 0.18), green(), Vector3(0, high, s * (h + 0.08)))
		box(n, Vector3(0.18, 0.22, w + 0.1), green(), Vector3(s * (h + 0.08), high, 0))
	box(n, Vector3(w + 0.2, 0.2, 0.3), dark(), Vector3(0, high + 0.16, -h + 0.5))
	var sheaves: Array[Node3D] = []
	for x in [-1.0, 1.0]:
		var wheel := part(n, Vector3(x * 0.95, high + 0.5, -h + 0.5))
		sheaves.append(wheel)
		hoop(wheel, 0.28, 0.045, 0, iron(), Vector3.ZERO, 24, 6)
		for a in 5:
			var arm := Vector2.from_angle(a * TAU / 5.0) * 0.28
			rod(wheel, Vector3.ZERO, Vector3(0, arm.y, arm.x), 0.025, iron(), 6)
		disc(wheel, 0.07, 0.2, 0, dark(), Vector3.ZERO, 10)
		rod(n, Vector3(x * 0.95, high + 0.5, -h + 0.22), Vector3(x * 0.95, 0.1, -h + 0.22), 0.018, rubber(), 6)
	# Mesh walls: back and both sides, waist high plate below.
	var wire := paint("wire", Color(0.28, 0.28, 0.26), 0.8, 0.45, {"chips": 0.5, "rust": 0.7})
	for side in 3:
		var wall := part(n)
		wall.rotation.y = [PI, PI / 2, -PI / 2][side]
		box(wall, Vector3(w, 0.62, 0.05), blue(), Vector3(0, 0.43, h + 0.07))
		for y in [0.76, 2.4]:
			rod(wall, Vector3(-h, y, h + 0.07), Vector3(h, y, h + 0.07), 0.035, yellow())
		for x in [-h / 3.0, h / 3.0]:
			rod(wall, Vector3(x, 0.74, h + 0.07), Vector3(x, 2.4, h + 0.07), 0.028, yellow())
		mesh_panel(wall, Rect2(-h + 0.05, 0.78, w - 0.1, 1.6), h + 0.07, 0.2, wire)
	# Scissor gate across the front, folding away to the left.
	var gate := part(n, Vector3(-h + 0.04, 0, h + 0.1))
	var stems: Array[Node3D] = []
	var links: Array = []
	var cells := 10
	for i in cells + 1:
		var stem := part(gate)
		stems.append(stem)
		rod(stem, Vector3(0, 0.12, 0), Vector3(0, 2.15, 0), 0.022, dark(), 6)
	for i in cells:
		for y in [0.25, 0.85, 1.45]:
			for up in [1.0, -1.0]:
				var bar := box(gate, Vector3(1.0, 0.035, 0.014), iron(), Vector3.ZERO, Vector3.ZERO, 0.004)
				links.append([bar, i, y, up])
	box(n, Vector3(w + 0.1, 0.07, 0.12), dark(), Vector3(0, 2.2, h + 0.1))
	# Call panel and floor number.
	box(n, Vector3(0.34, 0.6, 0.14), cream(), Vector3(h + 0.08, 1.35, h + 0.22), Vector3.ZERO, 0.04)
	var up_m := glow(Color(0.25, 1.0, 0.35), 2.5, false)
	disc(n, 0.05, 0.05, 2, up_m, Vector3(h + 0.08, 1.52, h + 0.3), 12)
	disc(n, 0.05, 0.06, 2, red(), Vector3(h + 0.08, 1.3, h + 0.3), 12)
	disc(n, 0.05, 0.06, 2, dark(), Vector3(h + 0.08, 1.14, h + 0.3), 12)
	box(n, Vector3(0.8, 0.38, 0.06), dark(), Vector3(0, high + 0.02, h + 0.2))
	text(n, "LIFT  B1", Vector3(0, high + 0.02, h + 0.235), 0.19, Color(1.0, 0.6, 0.15), MONO, true)
	light(n, Vector3(0, high - 0.4, 0), Color(1.0, 0.75, 0.45), 1.2, 4.0)
	var pose_ := func(k: float) -> void:
		var e := smoothstep(0.0, 1.0, k)
		var cell := lerpf((w - 0.08) / cells, 0.07, e)
		for i in cells + 1:
			stems[i].position.x = i * cell
		for l: Array in links:
			var bar: MeshInstance3D = l[0]
			var run := Vector2(cell, 0.5 * l[3])
			bar.position = Vector3((l[1] + 0.5) * cell, l[2] + 0.25, 0.0 if l[3] > 0 else 0.016)
			bar.rotation.z = run.angle()
			bar.scale.x = run.length()
		up_m.emission_energy_multiplier = 0.4 + e * 2.5
		for s in sheaves:
			s.rotation.x = e * 1.5
	n.set_meta("pose", pose_)
	_solid(n, Vector2(w + 0.5, w + 0.5), [Rect2(-h - 0.25, -h - 0.25, w + 0.5, 0.3), Rect2(-h - 0.25, -h, 0.3, w + 0.25), Rect2(h - 0.05, -h, 0.3, w + 0.25)])

static func _call_post(n: Node3D, o: Dictionary) -> void:
	box(n, Vector3(0.4, 0.1, 0.4), iron(), Vector3(0, 0.05, 0), Vector3.ZERO, 0.03)
	for x in [-0.13, 0.13]:
		for z in [-0.13, 0.13]:
			bolt(n, Vector3(x, 0.11, z), 1, 0.03)
	box(n, Vector3(0.14, 1.0, 0.12), yellow(), Vector3(0, 0.55, 0), Vector3.ZERO, 0.03)
	var head := part(n, Vector3(0, 1.18, 0))
	head.rotation.x = -0.25
	box(head, Vector3(0.42, 0.44, 0.2), green(), Vector3.ZERO, Vector3.ZERO, 0.06)
	var a := glow(Color(0.25, 1.0, 0.35), 0.2, false)
	var b := glow(Color(1.0, 0.1, 0.05), 2.5, false)
	for s in [[-0.09, a], [0.09, b]]:
		hoop(head, 0.06, 0.012, 2, iron(), Vector3(s[0], -0.06, 0.105), 16, 6)
		disc(head, 0.05, 0.06, 2, s[1], Vector3(s[0], -0.06, 0.11), 14)
	box(head, Vector3(0.3, 0.09, 0.02), cream(), Vector3(0, 0.11, 0.105), Vector3.ZERO, 0.004)
	text(head, "CALL", Vector3(0, 0.11, 0.118), 0.07, Color(0.05, 0.04, 0.03))
	rod(n, Vector3(0, 1.0, -0.09), Vector3(0, 0.08, -0.09), 0.025, iron())
	var pose_ := func(k: float) -> void:
		a.emission_energy_multiplier = 0.2 + k * 2.6
		b.emission_energy_multiplier = 2.5 - k * 2.3
	n.set_meta("pose", pose_)
	_solid(n, Vector2(0.4, 0.4))

# ---------------- home hub ----------------

static func _winch_station(n: Node3D, o: Dictionary) -> void:
	box(n, Vector3(3.4, 0.22, 2.2), C.mat(0.9, 0.0), Vector3(0, 0.11, 0), Vector3.ZERO, 0.07)
	box(n, Vector3(3.46, 0.07, 0.14), yellow(), Vector3(0, 0.2, 1.08))
	var axle_y := 1.15
	# Two cheek plates carry the axle.
	var cheek := PackedVector2Array([Vector2(-0.75, 0), Vector2(0.75, 0), Vector2(0.75, 0.2), Vector2(0.28, axle_y + 0.08), Vector2(0.16, axle_y + 0.2), Vector2(-0.16, axle_y + 0.2), Vector2(-0.28, axle_y + 0.08), Vector2(-0.75, 0.2)])
	for x in [-0.95, 0.75]:
		C._node(n, C.extrude(cheek, 0.12, 0.025), green(), Vector3(x, 0.22, 0), Vector3(0, PI / 2, 0))
		for z in [-0.6, 0.6]:
			bolt(n, Vector3(x + (0.08 if x > 0 else -0.08), 0.32, z), 0, 0.055)
		disc(n, 0.17, 0.2, 0, iron(), Vector3(x, axle_y + 0.22, 0))
		for a in 6:
			bolt(n, Vector3(x + (0.11 if x > 0 else -0.11), axle_y + 0.22 + sin(a * PI / 3.0) * 0.12, cos(a * PI / 3.0) * 0.12), 0, 0.025)
	rod(n, Vector3(-0.9, 0.55, -0.55), Vector3(0.75, 0.55, -0.55), 0.05, iron())
	var drum := part(n, Vector3(-0.1, axle_y + 0.22, 0))
	disc(drum, 0.09, 2.05, 0, iron())
	disc(drum, 0.42, 1.38, 0, dark())
	# The cable, wound turn by turn. The last turns sit on a second layer.
	var turns := 22
	for i in turns:
		hoop(drum, 0.46, 0.031, 0, rubber(), Vector3(-0.65 + i * 0.062, 0, 0), 30, 7)
	for i in 9:
		hoop(drum, 0.515, 0.031, 0, rubber(), Vector3(-0.618 + i * 0.062, 0, 0), 30, 7)
	for x in [-0.73, 0.73]:
		disc(drum, 0.68, 0.05, 0, red(), Vector3(x, 0, 0), 32)
		hoop(drum, 0.68, 0.035, 0, iron(), Vector3(x, 0, 0), 40, 6)
		var face: float = x + signf(x) * 0.04
		for a in 6:
			var arm := Vector2.from_angle(a * PI / 3.0)
			box(drum, Vector3(0.04, 0.5, 0.09), red(), Vector3(face, arm.y * 0.38, arm.x * 0.38), Vector3(a * PI / 3.0 + PI / 2, 0, 0), 0.01)
			bolt(drum, Vector3(face + signf(x) * 0.02, arm.y * 0.58, arm.x * 0.58), 0, 0.035)
	# Great gear on the right, turned by a pinion off the motor.
	var gear := part(drum, Vector3(1.0, 0, 0))
	hoop(gear, 0.5, 0.05, 0, iron(), Vector3.ZERO, 40, 6)
	for i in 30:
		var a := i * TAU / 30.0
		box(gear, Vector3(0.1, 0.09, 0.055), iron(), Vector3(0, sin(a) * 0.57, cos(a) * 0.57), Vector3(-a, 0, 0), 0.012)
	for a in 5:
		var arm := Vector2.from_angle(a * TAU / 5.0) * 0.5
		rod(gear, Vector3.ZERO, Vector3(0, arm.y, arm.x), 0.035, iron(), 6)
	var pinion := part(n, Vector3(0.9, 0.61, 0.66))
	disc(pinion, 0.14, 0.1, 0, dark(), Vector3.ZERO, 16)
	for i in 10:
		var a := i * TAU / 10.0
		box(pinion, Vector3(0.1, 0.06, 0.05), iron(), Vector3(0, sin(a) * 0.16, cos(a) * 0.16), Vector3(-a, 0, 0), 0.01)
	# Motor.
	var motor := Vector3(1.32, 0.61, 0.66)
	disc(n, 0.29, 0.56, 0, blue(), motor)
	for i in 7:
		disc(n, 0.33, 0.028, 0, blue(), motor + Vector3(-0.2 + i * 0.067, 0, 0))
	disc(n, 0.2, 0.12, 0, dark(), motor + Vector3(0.34, 0, 0))
	box(n, Vector3(0.5, 0.2, 0.5), dark(), motor + Vector3(0, -0.31, 0), Vector3.ZERO, 0.05)
	box(n, Vector3(0.22, 0.14, 0.2), cream(), motor + Vector3(0, 0.36, 0))
	# Brake lever with a red grip.
	rod(n, Vector3(-1.25, 0.25, 0.55), Vector3(-1.38, 1.25, 0.8), 0.03, iron())
	rod(n, Vector3(-1.37, 1.17, 0.78), Vector3(-1.4, 1.38, 0.83), 0.05, red())
	box(n, Vector3(0.22, 0.16, 0.5), dark(), Vector3(-1.25, 0.28, 0.55))
	# The cable leaves the drum, drops to the guide sheave and runs off across the floor.
	var guide := part(n, Vector3(-0.35, 0.42, 1.32))
	box(n, Vector3(0.5, 0.09, 0.44), iron(), Vector3(-0.35, 0.045, 1.32))
	hoop(guide, 0.18, 0.04, 0, brass(), Vector3.ZERO, 28, 8)
	disc(guide, 0.13, 0.05, 0, brass(), Vector3.ZERO, 20)
	for x in [-0.09, 0.09]:
		box(n, Vector3(0.035, 0.42, 0.2), yellow(), Vector3(-0.35 + x, 0.26, 1.32))
		bolt(n, Vector3(-0.35 + x * 1.3, 0.42, 1.32), 0, 0.04)
	var lay := PackedVector3Array([Vector3(-0.35, axle_y - 0.28, 0.43), Vector3(-0.35, 0.58, 1.22), Vector3(-0.35, 0.62, 1.34), Vector3(-0.35, 0.52, 1.47), Vector3(-0.35, 0.09, 1.7), Vector3(-0.34, 0.036, 2.0)])
	for i in lay.size() - 1:
		rod(n, lay[i], lay[i + 1], 0.036, rubber())
		B.ball(n, 0.036, rubber(), lay[i + 1])
	# Control box on its own post: gauge and lamps.
	var post := Vector3(-1.5, 0, -0.65)
	box(n, Vector3(0.14, 1.7, 0.14), dark(), post + Vector3(0, 1.05, 0))
	box(n, Vector3(0.52, 0.62, 0.24), green(), post + Vector3(0, 1.78, 0.04), Vector3.ZERO, 0.05)
	disc(n, 0.14, 0.04, 2, cream(), post + Vector3(0, 1.9, 0.17), 20)
	hoop(n, 0.145, 0.018, 2, brass(), post + Vector3(0, 1.9, 0.19), 24, 6)
	var needle := part(n, post + Vector3(0, 1.88, 0.2))
	box(needle, Vector3(0.012, 0.11, 0.008), red(), Vector3(0, 0.05, 0), Vector3.ZERO, 0.002)
	var lamp_m := glow(Color(1.0, 0.6, 0.12), 2.5, false)
	disc(n, 0.045, 0.05, 2, lamp_m, post + Vector3(-0.12, 1.6, 0.17), 12)
	disc(n, 0.045, 0.05, 2, glow(Color(0.2, 0.9, 0.3), 2.0), post + Vector3(0.12, 1.6, 0.17), 12)
	plate(n, "CABLE  BASE 01", Vector3(0.8, 0.11, 1.115), 1.0)
	light(n, post + Vector3(0.4, 2.0, 0.7), Color(1.0, 0.6, 0.2), 1.0, 4.0)
	var pose_ := func(k: float) -> void:
		drum.rotation.x = k * TAU * 2.0
		pinion.rotation.x = -k * TAU * 7.4
		guide.rotation.x = k * TAU * 7.0
		needle.rotation.z = 0.9 - k * 1.8
	n.set_meta("pose", pose_)
	_solid(n, Vector2(3.4, 2.4), [Rect2(-1.75, -1.1, 3.5, 2.2), Rect2(-0.65, 1.1, 0.6, 0.45)])

static func _crt(n: Node3D, at: Vector3, wide: float, tall: float, colour: Color, lines: String, letter: float) -> StandardMaterial3D:
	# A deep tube case with a raised bezel, a bulged screen and its writing.
	box(n, Vector3(wide + 0.18, tall + 0.18, 0.34), cream(), at + Vector3(0, 0, -0.17), Vector3.ZERO, 0.07)
	box(n, Vector3(wide * 0.75, tall * 0.75, 0.3), cream(), at + Vector3(0, 0, -0.46), Vector3.ZERO, 0.1)
	for s in [-1.0, 1.0]:
		box(n, Vector3(wide + 0.18, 0.08, 0.07), dark(), at + Vector3(0, s * (tall + 0.06) / 2.0, 0.02))
		box(n, Vector3(0.08, tall + 0.02, 0.07), dark(), at + Vector3(s * (wide + 0.06) / 2.0, 0, 0.02))
	var screen := B.mat(Color(0.004, 0.012, 0.008), 0.0, 0.18, colour * 0.25, 0.08)
	box(n, Vector3(wide, tall, 0.05), screen, at + Vector3(0, 0, -0.012), Vector3.ZERO, 0.02)
	var l := text(n, lines, at + Vector3(-wide * 0.44, tall * 0.41, 0.018), letter, colour, MONO, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return screen

static func _console(n: Node3D, o: Dictionary) -> void:
	# Desk: two pedestals and a sloped top.
	for s in [-1.0, 1.0]:
		box(n, Vector3(0.5, 0.82, 0.8), green(), Vector3(s * 0.83, 0.41, -0.05), Vector3.ZERO, 0.05)
		for i in 3:
			box(n, Vector3(0.4, 0.2, 0.03), green(), Vector3(s * 0.83, 0.18 + i * 0.24, 0.36), Vector3.ZERO, 0.012)
			box(n, Vector3(0.14, 0.03, 0.035), iron(), Vector3(s * 0.83, 0.22 + i * 0.24, 0.385), Vector3.ZERO, 0.006)
	box(n, Vector3(1.18, 0.5, 0.06), dark(), Vector3(0, 0.55, -0.4))
	box(n, Vector3(2.3, 0.09, 0.95), dark(), Vector3(0, 0.87, 0.02), Vector3.ZERO, 0.03)
	# Keyboard.
	var board := part(n, Vector3(-0.15, 0.96, 0.24))
	board.rotation.x = 0.14
	box(board, Vector3(1.0, 0.07, 0.4), cream(), Vector3.ZERO, Vector3.ZERO, 0.025)
	var key_m := paint("key", Color(0.07, 0.065, 0.06), 0.1, 0.45, {"chips": 0.0, "rust": 0.0})
	for row in 4:
		for i in 13 - (row % 2):
			box(board, Vector3(0.055, 0.035, 0.055), key_m, Vector3(-0.43 + i * 0.07 + (row % 2) * 0.035, 0.05, -0.14 + row * 0.075), Vector3.ZERO, 0.008)
	box(board, Vector3(0.44, 0.035, 0.045), key_m, Vector3(0, 0.05, 0.165), Vector3.ZERO, 0.008)
	box(board, Vector3(0.09, 0.04, 0.09), red(), Vector3(0.42, 0.055, 0.09), Vector3.ZERO, 0.012)
	# Switch panel, sloping up to the right of the keys.
	var panel := part(n, Vector3(0.78, 1.02, 0.18))
	panel.rotation.x = 0.45
	box(panel, Vector3(0.62, 0.09, 0.46), green(), Vector3.ZERO, Vector3.ZERO, 0.025)
	var toggles: Array[Node3D] = []
	for i in 5:
		var x := -0.22 + i * 0.11
		var t := part(panel, Vector3(x, 0.06, 0.1))
		toggles.append(t)
		rod(t, Vector3.ZERO, Vector3(0, 0.09, 0), 0.012, iron(), 6)
		B.ball(t, 0.02, iron(), Vector3(0, 0.095, 0))
		disc(panel, 0.022, 0.02, 1, glow(Color(1.0, 0.55, 0.1) if i % 3 else Color(0.25, 1.0, 0.35), 1.8), Vector3(x, 0.055, -0.02), 10)
	for i in 3:
		disc(panel, 0.04, 0.07, 1, dark(), Vector3(-0.18 + i * 0.18, 0.07, -0.15), 14)
		box(panel, Vector3(0.008, 0.01, 0.035), china(), Vector3(-0.18 + i * 0.18, 0.108, -0.165), Vector3.ZERO, 0.002)
	# Tube screens.
	var stand := part(n, Vector3(-0.2, 0.96, -0.12))
	box(stand, Vector3(0.5, 0.1, 0.4), dark(), Vector3(0, 0, -0.05))
	var main := _crt(stand, Vector3(0, 0.45, 0.02), 0.84, 0.62, Color(0.3, 1.0, 0.45), "UPGRADE BAY\n> ARM     MK1\n> CABLE   18M\n> PACK     --\nSCRAP 0042_", 0.088)
	var small := part(n, Vector3(0.68, 1.24, -0.2))
	small.rotation.y = -0.3
	_crt(small, Vector3(0, 0.22, 0), 0.4, 0.3, Color(1.0, 0.62, 0.12), "LINE\nSTEADY", 0.072)
	box(small, Vector3(0.1, 0.24, 0.1), dark(), Vector3(0, -0.06, -0.2))
	# Tape cabinet at the left.
	var cab := Vector3(-1.5, 0, -0.12)
	box(n, Vector3(0.68, 1.95, 0.6), cream(), cab + Vector3(0, 0.975, 0), Vector3.ZERO, 0.05)
	box(n, Vector3(0.56, 0.74, 0.04), dark(), cab + Vector3(0, 1.46, 0.31))
	var reels: Array[Node3D] = []
	for s in [-1.0, 1.0]:
		var reel := part(n, cab + Vector3(s * 0.135, 1.58, 0.35))
		reels.append(reel)
		disc(reel, 0.125, 0.03, 2, iron(), Vector3.ZERO, 24)
		disc(reel, 0.07 if s > 0 else 0.1, 0.035, 2, paint("tape", Color(0.09, 0.04, 0.02), 0.0, 0.35, {"chips": 0.0}), Vector3.ZERO, 24)
		for a in 3:
			var arm := Vector2.from_angle(a * TAU / 3.0) * 0.11
			rod(reel, Vector3(0, 0, 0.022), Vector3(arm.x, arm.y, 0.022), 0.014, china(), 6)
		disc(reel, 0.028, 0.06, 2, china(), Vector3.ZERO, 10)
		bolt(n, cab + Vector3(s * 0.07, 1.25, 0.34), 2, 0.035, china())
	rod(n, cab + Vector3(-0.2, 1.48, 0.35), cab + Vector3(-0.07, 1.25, 0.35), 0.005, key_m, 4)
	rod(n, cab + Vector3(-0.07, 1.25, 0.35), cab + Vector3(0.07, 1.25, 0.35), 0.005, key_m, 4)
	rod(n, cab + Vector3(0.07, 1.25, 0.35), cab + Vector3(0.2, 1.52, 0.35), 0.005, key_m, 4)
	for i in 9:
		box(n, Vector3(0.44, 0.025, 0.02), dark(), cab + Vector3(0, 0.25 + i * 0.065, 0.305), Vector3.ZERO, 0.004)
	var row_m: Array[StandardMaterial3D] = []
	for i in 8:
		var m := glow(Color(1.0, 0.55, 0.1) if i % 4 else Color(1.0, 0.12, 0.05), 1.8, false)
		row_m.append(m)
		box(n, Vector3(0.035, 0.035, 0.02), m, cab + Vector3(-0.21 + i * 0.06, 0.96, 0.305), Vector3.ZERO, 0.005)
	plate(n, "UPGRADES", cab + Vector3(0, 2.08, 0.28), 0.64)
	# Cables looping from the back up into a conduit.
	for i in 4:
		var x := -0.5 + i * 0.3
		var a := Vector3(x, 1.1 + (i % 2) * 0.3, -0.75)
		rod(n, a, Vector3(x * 0.5, 0.55, -0.85), 0.022, rubber())
		rod(n, Vector3(x * 0.5, 0.55, -0.85), Vector3(1.28, 0.3 + i * 0.05, -0.65), 0.022, rubber())
	disc(n, 0.07, 2.4, 1, iron(), Vector3(1.32, 1.2, -0.65), 10)
	for y in [0.4, 1.3, 2.2]:
		disc(n, 0.09, 0.07, 1, dark(), Vector3(1.32, y, -0.65), 10)
	# A stool for nobody.
	var stool := Vector3(-0.15, 0, 0.95)
	disc(n, 0.22, 0.08, 1, red(), stool + Vector3(0, 0.56, 0), 20)
	for a in 3:
		var leg := Vector2.from_angle(a * TAU / 3.0 + 0.5) * 0.22
		rod(n, stool + Vector3(0, 0.52, 0), stool + Vector3(leg.x, 0.02, leg.y), 0.025, iron())
	var face := light(n, Vector3(-0.2, 1.5, 0.45), Color(0.35, 1.0, 0.5), 0.5, 2.2)
	var pose_ := func(k: float) -> void:
		main.emission_energy_multiplier = 0.06 + k * 0.06
		face.light_energy = 0.5 + k * 0.5
		for i in 2:
			reels[i].rotation.z = -k * TAU * (1.5 if i == 0 else 2.2)
		for i in toggles.size():
			toggles[i].rotation.x = -0.5 if k * 5.0 > i + 0.5 else 0.5
		for i in row_m.size():
			row_m[i].emission_energy_multiplier = 1.8 if int(i * 3 + k * 20) % 3 else 0.15
	n.set_meta("pose", pose_)
	_solid(n, Vector2(3.2, 1.3), [Rect2(-1.86, -0.9, 3.25, 1.35), Rect2(-0.4, 0.7, 0.5, 0.5)])

# A jointed arm: shoulder, elbow, wrist and a tool. Returns the shoulder to swing it by.
static func _arm(n: Node3D, at: Vector3, side: float, tool_: String) -> Array:
	var shoulder := part(n, at)
	disc(shoulder, 0.14, 0.22, 1, dark(), Vector3.ZERO, 16)
	B.ball(shoulder, 0.11, iron())
	var elbow_at := Vector3(-side * 0.3, 0.2, 0.55)
	for x in [-0.055, 0.055]:
		box(shoulder, Vector3(0.05, 0.13, elbow_at.length()), yellow(), elbow_at / 2.0 + Vector3(x, 0, 0), Vector3(-asin(elbow_at.y / elbow_at.length()), atan2(elbow_at.x, elbow_at.z), 0), 0.015)
	rod(shoulder, Vector3(0, -0.14, 0), elbow_at * 0.6 + Vector3(0, -0.06, 0), 0.028, iron())
	var elbow := part(shoulder, elbow_at)
	disc(elbow, 0.095, 0.22, 0, dark(), Vector3.ZERO, 16)
	bolt(elbow, Vector3(0.13, 0, 0), 0, 0.04)
	var wrist_at := Vector3(-side * 0.3, -0.5, 0.3)
	rod(elbow, Vector3.ZERO, wrist_at, 0.062, yellow(), 10)
	rod(elbow, Vector3(0, 0.08, 0), wrist_at * 0.9 + Vector3(0, 0.07, 0), 0.014, rubber(), 6)
	var wrist := part(elbow, wrist_at)
	B.ball(wrist, 0.08, iron())
	if tool_ == "weld":
		rod(wrist, Vector3.ZERO, Vector3(-side * 0.14, -0.2, 0.06), 0.045, dark())
		rod(wrist, Vector3(-side * 0.14, -0.2, 0.06), Vector3(-side * 0.2, -0.3, 0.09), 0.02, brass())
		B.ball(wrist, 0.022, glow(Color(0.5, 0.75, 1.0), 5.0), Vector3(-side * 0.21, -0.32, 0.1))
	else:
		box(wrist, Vector3(0.18, 0.08, 0.14), dark(), Vector3(-side * 0.05, -0.1, 0.02))
		for s in [-1.0, 1.0]:
			rod(wrist, Vector3(-side * 0.05 + s * 0.07, -0.12, 0.02), Vector3(-side * 0.05 + s * 0.1, -0.25, 0.04), 0.02, iron(), 6)
			rod(wrist, Vector3(-side * 0.05 + s * 0.1, -0.25, 0.04), Vector3(-side * 0.05 + s * 0.035, -0.34, 0.06), 0.017, iron(), 6)
	return [shoulder, elbow]

static func _repair_bay(n: Node3D, o: Dictionary) -> void:
	C.prism(n, C._octagon(3.0, 2.6, 0.7), 0.0, 0.14, iron(), 0.03)
	C.prism(n, C._octagon(2.5, 2.1, 0.58), 0.12, 0.17, yellow(), 0.01)
	C.prism(n, C._octagon(2.14, 1.76, 0.5), 0.13, 0.19, paint("tread", Color(0.17, 0.17, 0.165), 0.75, 0.45, {"chips": 0.35}), 0.012)
	for a in 8:
		bolt(n, Vector3(cos(a * PI / 4 + 0.39) * 1.35, 0.15, sin(a * PI / 4 + 0.39) * 1.15), 1, 0.05)
	# Back gantry.
	for s in [-1.0, 1.0]:
		box(n, Vector3(0.28, 2.75, 0.28), blue(), Vector3(s * 1.28, 1.375, -0.95), Vector3.ZERO, 0.04)
		box(n, Vector3(0.48, 0.2, 0.48), dark(), Vector3(s * 1.28, 0.1, -0.95), Vector3.ZERO, 0.05)
		rivets(n, Vector3(s * 1.28, 0.35, -0.8), Vector3(s * 1.28, 2.55, -0.8), 9)
		rod(n, Vector3(s * 1.28, 2.2, -0.95), Vector3(s * 0.75, 2.7, -0.95), 0.04, iron())
	box(n, Vector3(2.9, 0.3, 0.32), blue(), Vector3(0, 2.75, -0.95), Vector3.ZERO, 0.05)
	plate(n, "REPAIR", Vector3(0, 2.76, -0.775), 0.8)
	# The cradle he stands against: spine rail, shoulder clamps, hip pads.
	box(n, Vector3(0.2, 2.0, 0.14), dark(), Vector3(0, 1.15, -0.72))
	for i in 9:
		box(n, Vector3(0.28, 0.05, 0.05), iron(), Vector3(0, 0.55 + i * 0.18, -0.63))
	for s in [-1.0, 1.0]:
		rod(n, Vector3(0, 1.75, -0.72), Vector3(s * 0.5, 1.75, -0.6), 0.05, iron())
		box(n, Vector3(0.14, 0.3, 0.36), red(), Vector3(s * 0.52, 1.75, -0.44), Vector3.ZERO, 0.05)
		box(n, Vector3(0.1, 0.22, 0.24), rubber(), Vector3(s * 0.44, 1.75, -0.4), Vector3.ZERO, 0.04)
		rod(n, Vector3(0, 0.9, -0.72), Vector3(s * 0.36, 0.9, -0.62), 0.04, iron())
		box(n, Vector3(0.16, 0.2, 0.2), rubber(), Vector3(s * 0.38, 0.9, -0.52), Vector3.ZERO, 0.05)
	# Hoses drooping from the beam to the cradle.
	for i in 4:
		var x := -0.65 + i * 0.43
		var pts := [Vector3(x, 2.62, -0.9), Vector3(x * 0.9, 2.1, -0.68 - (i % 2) * 0.08), Vector3(x * 0.55, 1.95, -0.7), Vector3(x * 0.25, 2.2 - (i % 2) * 0.3, -0.72)]
		for k in 3:
			rod(n, pts[k], pts[k + 1], 0.028, rubber())
			B.ball(n, 0.028, rubber(), pts[k + 1])
		disc(n, 0.045, 0.09, 1, brass(), pts[3], 10)
	var arms: Array = []
	for s in [-1.0, 1.0]:
		box(n, Vector3(0.24, 0.24, 0.5), blue(), Vector3(s * 1.28, 1.6, -0.66))
		arms.append(_arm(n, Vector3(s * 1.22, 1.6, -0.38), s, "weld" if s < 0 else "claw"))
	# Lamp on a stalk, and a parts tray.
	rod(n, Vector3(0.9, 2.9, -0.95), Vector3(0.75, 3.15, -0.2), 0.03, iron())
	lathe(n, PackedVector2Array([Vector2(0.25, 0.0), Vector2(0.23, 0.04), Vector2(0.07, 0.16), Vector2(0.001, 0.17)]), green(), Vector3(0.75, 2.98, -0.15))
	B.ball(n, 0.07, glow(Color(1.0, 0.85, 0.6), 3.0), Vector3(0.75, 3.02, -0.15))
	light(n, Vector3(0.6, 2.7, 0.1), Color(1.0, 0.8, 0.55), 1.4, 4.0)
	var tray := Vector3(1.62, 0, 0.35)
	box(n, Vector3(0.5, 0.06, 0.7), red(), tray + Vector3(0, 0.82, 0))
	for x in [-0.21, 0.21]:
		for z in [-0.3, 0.3]:
			rod(n, tray + Vector3(x, 0.02, z), tray + Vector3(x, 0.8, z), 0.022, iron(), 6)
	box(n, Vector3(0.44, 0.04, 0.64), dark(), tray + Vector3(0, 0.35, 0))
	disc(n, 0.09, 0.08, 1, iron(), tray + Vector3(-0.08, 0.89, -0.18), 14)
	rod(n, tray + Vector3(0.05, 0.87, -0.05), tray + Vector3(0.12, 0.87, 0.26), 0.022, brass(), 8)
	box(n, Vector3(0.18, 0.12, 0.22), yellow(), tray + Vector3(-0.07, 0.91, 0.16))
	var pose_ := func(k: float) -> void:
		var e := smoothstep(0.0, 1.0, k)
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			# At rest the arms are folded back; at work they reach round to the cradle.
			(arms[i][0] as Node3D).rotation.y = s * lerpf(1.35, -0.25, e)
			(arms[i][1] as Node3D).rotation.y = s * lerpf(-1.9, 0.05, e)
	n.set_meta("pose", pose_)
	_solid(n, Vector2(3.6, 2.6), [Rect2(-1.52, -1.2, 0.5, 0.5), Rect2(1.04, -1.2, 0.5, 0.5), Rect2(-0.6, -0.85, 1.2, 0.5), Rect2(1.35, 0.0, 0.55, 0.7)])

static func _breaker_board(n: Node3D, o: Dictionary) -> void:
	for s in [-1.0, 1.0]:
		box(n, Vector3(0.14, 2.5, 0.14), dark(), Vector3(s * 1.2, 1.25, -0.1))
		box(n, Vector3(0.36, 0.08, 0.44), iron(), Vector3(s * 1.2, 0.04, -0.05))
	box(n, Vector3(2.5, 1.9, 0.12), green(), Vector3(0, 1.45, 0), Vector3.ZERO, 0.04)
	for y in [0.53, 2.37]:
		box(n, Vector3(2.56, 0.08, 0.18), dark(), Vector3(0, y, 0.01))
	for x in [-1.18, 1.18]:
		for y in [0.62, 1.45, 2.28]:
			bolt(n, Vector3(x, y, 0.08), 2, 0.035)
	var blades: Array[Node3D] = []
	var lamps_: Array[StandardMaterial3D] = []
	for i in 3:
		var x := -0.75 + i * 0.75
		box(n, Vector3(0.56, 0.82, 0.05), paint("slate", Color(0.045, 0.05, 0.055), 0.0, 0.35, {"chips": 0.1, "rust": 0.1}), Vector3(x, 1.18, 0.08))
		for px in [-0.15, 0.15]:
			for y in [0.92, 1.46]:
				disc(n, 0.06, 0.09, 2, china(), Vector3(x + px, y, 0.13), 14)
				box(n, Vector3(0.07, 0.09, 0.08), brass(), Vector3(x + px, y, 0.2), Vector3.ZERO, 0.012)
		# The knife: two copper blades and a handle, hinged at the bottom.
		var knife := part(n, Vector3(x, 0.92, 0.22))
		blades.append(knife)
		for px in [-0.15, 0.15]:
			box(knife, Vector3(0.035, 0.58, 0.05), brass(), Vector3(px, 0.29, 0), Vector3.ZERO, 0.008)
		rod(knife, Vector3(-0.2, 0.58, 0), Vector3(0.2, 0.58, 0), 0.035, rubber(), 10)
		rod(knife, Vector3(0, 0.58, 0), Vector3(0, 0.66, 0.15), 0.028, iron())
		rod(knife, Vector3(-0.11, 0.66, 0.16), Vector3(0.11, 0.66, 0.16), 0.05, red(), 12)
		var lamp := glow(Color(1.0, 0.1, 0.05), 2.5, false)
		lamps_.append(lamp)
		hoop(n, 0.07, 0.016, 2, brass(), Vector3(x, 1.95, 0.08), 18, 6)
		B.ball(n, 0.056, lamp, Vector3(x, 1.95, 0.08))
		plate(n, "ABC"[i], Vector3(x, 0.66, 0.09), 0.2, china())
	var needles: Array[Node3D] = []
	for s in [-1.0, 1.0]:
		var at := Vector3(s * 0.4, 2.14, 0.08)
		disc(n, 0.16, 0.06, 2, cream(), at, 24)
		hoop(n, 0.165, 0.022, 2, brass(), at + Vector3(0, 0, 0.035), 28, 6)
		for i in 7:
			var a := -1.0 + i / 3.0
			box(n, Vector3(0.008, 0.028, 0.006), dark(), at + Vector3(sin(a) * 0.12, cos(a) * 0.12, 0.034), Vector3(0, 0, -a), 0.001)
		var needle := part(n, at + Vector3(0, -0.03, 0.042))
		needles.append(needle)
		box(needle, Vector3(0.01, 0.13, 0.006), red(), Vector3(0, 0.06, 0), Vector3.ZERO, 0.001)
	for i in 6:
		var x := -1.06 + (i % 2) * 0.13
		disc(n, 0.045, 0.09, 2, china(), Vector3(x, 1.25 + (i / 2) * 0.22, 0.1), 12)
		disc(n, 0.025, 0.11, 2, brass(), Vector3(x, 1.25 + (i / 2) * 0.22, 0.1), 10)
	for i in 3:
		var x := -0.75 + i * 0.75
		disc(n, 0.05, 0.5, 1, iron(), Vector3(x, 2.66, -0.06), 10)
		disc(n, 0.075, 0.09, 1, dark(), Vector3(x, 2.44, -0.06), 10)
		rod(n, Vector3(x, 0.55, -0.06), Vector3(x, 0.02, -0.06), 0.035, iron())
	plate(n, "DANGER  600 V", Vector3(0, 2.49, 0.09), 1.1, yellow())
	var pose_ := func(k: float) -> void:
		for i in 3:
			var on := smoothstep(float(i) / 3.0, float(i + 1) / 3.0, k)
			# Off: the blade hangs out from the board. On: home in its jaws.
			blades[i].rotation.x = lerpf(1.05, 0.0, on)
			lamps_[i].emission = Color(1.0, 0.1, 0.05).lerp(Color(0.2, 1.0, 0.3), smoothstep(0.9, 1.0, on))
		for i in 2:
			needles[i].rotation.z = lerpf(1.0, -0.4 - i * 0.3, k)
	n.set_meta("pose", pose_)
	_solid(n, Vector2(2.8, 0.5))

# ---------------- lamps ----------------

static func _switched(n: Node3D, m: StandardMaterial3D, l: Light3D) -> void:
	var glows := m.emission_energy_multiplier
	var energy := l.light_energy
	var pose_ := func(k: float) -> void:
		m.emission_energy_multiplier = 0.05 + glows * (1.0 - k)
		l.light_energy = energy * (1.0 - k)
	n.set_meta("pose", pose_)

static func _lamp_hanging(n: Node3D, o: Dictionary) -> void:
	var high: float = o.get("high", 3.0)
	for i in 14:
		hoop(n, 0.035, 0.009, 2 if i % 2 == 0 else 0, iron(), Vector3(0, high + 0.52 + i * 0.055, 0), 10, 4)
	rod(n, Vector3(0.03, high + 0.42, 0), Vector3(0.03, high + 1.3, 0), 0.01, rubber(), 5)
	disc(n, 0.09, 0.16, 1, dark(), Vector3(0, high + 0.4, 0), 14)
	var shade := paint("enamel", Color(0.05, 0.16, 0.13), 0.2, 0.3, {"chips": 0.4})
	lathe(n, PackedVector2Array([Vector2(0.47, 0.0), Vector2(0.45, 0.07), Vector2(0.3, 0.2), Vector2(0.14, 0.3), Vector2(0.09, 0.36), Vector2(0.001, 0.37)]), shade, Vector3(0, high, 0), 28)
	# The white underside.
	lathe(n, PackedVector2Array([Vector2(0.06, 0.28), Vector2(0.28, 0.18), Vector2(0.42, 0.06), Vector2(0.47, 0.0)]), china(), Vector3(0, high, 0), 28)
	var bulb := glow(Color(1.0, 0.78, 0.45), 4.0, false)
	B.ball(n, 0.11, bulb, Vector3(0, high + 0.09, 0), 1.15)
	for a in 4:
		var arm := Vector2.from_angle(a * PI / 2.0) * 0.17
		rod(n, Vector3(arm.x, high + 0.22, arm.y), Vector3(arm.x * 0.6, high - 0.1, arm.y * 0.6), 0.008, iron(), 5)
	hoop(n, 0.1, 0.008, 1, iron(), Vector3(0, high - 0.1, 0), 20, 5)
	var l := light(n, Vector3(0, high - 0.25, 0), Color(1.0, 0.74, 0.44), 3.0, 6.5)
	_switched(n, bulb, l)
	_solid(n, Vector2(0.9, 0.9), [Rect2(0, 0, 0, 0)])

static func _lamp_wall(n: Node3D, o: Dictionary) -> void:
	var high: float = o.get("high", 2.2)
	box(n, Vector3(0.36, 0.44, 0.06), dark(), Vector3(0, high, 0.03))
	for x in [-0.13, 0.13]:
		for y in [-0.17, 0.17]:
			bolt(n, Vector3(x, high + y, 0.07))
	box(n, Vector3(0.14, 0.14, 0.2), green(), Vector3(0, high + 0.08, 0.15), Vector3.ZERO, 0.04)
	disc(n, 0.14, 0.1, 1, green(), Vector3(0, high + 0.06, 0.28), 18)
	var bulb := glow(Color(1.0, 0.6, 0.22), 3.0, false)
	lathe(n, PackedVector2Array([Vector2(0.001, -0.22), Vector2(0.06, -0.205), Vector2(0.1, -0.15), Vector2(0.11, 0.0)]), bulb, Vector3(0, high, 0.28), 18)
	for a in 6:
		var v := Vector2.from_angle(a * TAU / 6.0)
		rod(n, Vector3(v.x * 0.135, high, 0.28 + v.y * 0.135), Vector3(v.x * 0.11, high - 0.18, 0.28 + v.y * 0.11), 0.009, iron(), 5)
		rod(n, Vector3(v.x * 0.11, high - 0.18, 0.28 + v.y * 0.11), Vector3(0, high - 0.27, 0.28), 0.009, iron(), 5)
	hoop(n, 0.128, 0.009, 1, iron(), Vector3(0, high - 0.12, 0.28), 24, 5)
	disc(n, 0.028, 0.75, 1, iron(), Vector3(0, high + 0.59, 0.04), 8)
	var l := light(n, Vector3(0, high - 0.2, 0.6), Color(1.0, 0.62, 0.25), 1.8, 4.5)
	_switched(n, bulb, l)
	_solid(n, Vector2(0.4, 0.4), [Rect2(0, 0, 0, 0)])

static func _lamp_flood(n: Node3D, o: Dictionary) -> void:
	for a in 3:
		var v := Vector2.from_angle(a * TAU / 3.0 + PI / 2) * 0.55
		rod(n, Vector3(0, 0.75, 0), Vector3(v.x, 0.03, v.y), 0.028, yellow())
		disc(n, 0.06, 0.05, 1, rubber(), Vector3(v.x, 0.025, v.y), 10)
	rod(n, Vector3(0, 0.6, 0), Vector3(0, 1.9, 0), 0.036, yellow())
	disc(n, 0.06, 0.12, 1, dark(), Vector3(0, 1.3, 0), 10)
	rod(n, Vector3(-0.45, 1.9, 0), Vector3(0.45, 1.9, 0), 0.028, yellow())
	var face := glow(Color(1.0, 0.92, 0.75), 3.5, false)
	var first: SpotLight3D
	var spots: Array[SpotLight3D] = []
	for s in [-1.0, 1.0]:
		var head := part(n, Vector3(s * 0.34, 2.05, 0))
		head.rotation = Vector3(0.28, s * 0.22, 0)
		box(head, Vector3(0.46, 0.32, 0.18), dark(), Vector3.ZERO, Vector3.ZERO, 0.06)
		box(head, Vector3(0.37, 0.23, 0.02), face, Vector3(0, 0, 0.09), Vector3.ZERO, 0.02)
		for i in 3:
			rod(head, Vector3(-0.21, -0.07 + i * 0.07, 0.125), Vector3(0.21, -0.07 + i * 0.07, 0.125), 0.008, iron(), 5)
		rod(head, Vector3(0, -0.12, 0.125), Vector3(0, 0.12, 0.125), 0.008, iron(), 5)
		for i in 4:
			box(head, Vector3(0.4, 0.025, 0.06), dark(), Vector3(0, -0.09 + i * 0.06, -0.11), Vector3.ZERO, 0.006)
		var l := SpotLight3D.new()
		l.light_color = Color(1.0, 0.9, 0.72)
		l.light_energy = 3.0
		l.spot_range = 9.0
		l.spot_angle = 34.0
		l.position = Vector3(0, 0, 0.16)
		l.rotation.y = PI
		head.add_child(l)
		spots.append(l)
	rod(n, Vector3(0.03, 1.85, -0.03), Vector3(0.12, 0.5, -0.06), 0.014, rubber(), 5)
	box(n, Vector3(0.24, 0.2, 0.16), red(), Vector3(0.1, 0.5, -0.08))
	var pose_ := func(k: float) -> void:
		face.emission_energy_multiplier = 0.05 + 3.5 * (1.0 - k)
		for l in spots:
			l.light_energy = 3.0 * (1.0 - k)
	n.set_meta("pose", pose_)
	_solid(n, Vector2(0.9, 0.9))

static func _lamp_beacon(n: Node3D, o: Dictionary) -> void:
	box(n, Vector3(0.34, 0.08, 0.34), iron(), Vector3(0, 0.04, 0))
	disc(n, 0.055, 1.15, 1, hazard(), Vector3(0, 0.65, 0), 12)
	disc(n, 0.15, 0.14, 1, dark(), Vector3(0, 1.29, 0), 18)
	var bulb := glow(Color(1.0, 0.08, 0.03), 2.6, false)
	lathe(n, PackedVector2Array([Vector2(0.125, 0.0), Vector2(0.12, 0.13), Vector2(0.085, 0.2), Vector2(0.001, 0.23)]), bulb, Vector3(0, 1.36, 0), 18)
	for a in 4:
		var v := Vector2.from_angle(a * PI / 2.0 + PI / 4) * 0.14
		rod(n, Vector3(v.x, 1.36, v.y), Vector3(v.x * 0.7, 1.62, v.y * 0.7), 0.009, iron(), 5)
	hoop(n, 0.098, 0.009, 1, iron(), Vector3(0, 1.62, 0), 20, 5)
	var l := light(n, Vector3(0, 1.75, 0.15), Color(1.0, 0.1, 0.04), 1.8, 4.0)
	_switched(n, bulb, l)
	_solid(n, Vector2(0.34, 0.34))

static func _lamp_tubes(n: Node3D, o: Dictionary) -> void:
	var high: float = o.get("high", 3.0)
	var body := part(n, Vector3(0, high, 0))
	# One chain has slipped, so it hangs askew.
	body.rotation.z = 0.07
	box(body, Vector3(1.9, 0.11, 0.28), cream(), Vector3(0, 0.09, 0), Vector3.ZERO, 0.04)
	var live := glow(Color(0.75, 0.92, 1.0), 3.0, false)
	var dead := paint("dead_tube", Color(0.22, 0.24, 0.23), 0.1, 0.25, {"chips": 0.0, "rust": 0.0})
	for s in [-1.0, 1.0]:
		disc(body, 0.05, 1.66, 0, live if s > 0 else dead, Vector3(0, 0.0, s * 0.21), 12)
		for x in [-0.87, 0.87]:
			box(body, Vector3(0.09, 0.13, 0.17), dark(), Vector3(x, 0.02, s * 0.19))
		rod(n, Vector3(s * 0.75, high + 0.12 + s * 0.05, 0), Vector3(s * 0.75, high + 1.3, 0), 0.01, iron(), 5)
	var l := light(n, Vector3(0, high - 0.3, 0), Color(0.75, 0.9, 1.0), 2.0, 5.5)
	_switched(n, live, l)
	_solid(n, Vector2(1.9, 0.5), [Rect2(0, 0, 0, 0)])
