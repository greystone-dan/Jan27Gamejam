extends RefCounted
# Our own props and clutter for the robot factory, built from numbers like the concrete kit, so there
# are no model files. A prop is a Node3D standing on the floor at its middle, its front facing +z.
#
#   var p := Clutter.piece("lockers", self, Vector3(3, 0, 2), 90.0)
#   var wreck := Clutter.piece("crate", self, Vector3.ZERO, 0.0, {"broken": true})
#
# Meta: "size" is the ground rectangle it fills (x by z, before turning), so Concrete.rects(p) works
# for level.walls; "breaks" is "wood", "metal", "glass", "stone" or "" (it only gets knocked about).
# Options: broken, seed, join (false keeps every part as its own mesh, for taking it apart).
const S := preload("res://scripts/surface.gd")
const B := preload("res://scripts/build.gd")
const Weld := preload("res://scripts/weld.gd")
const C := preload("res://scripts/concrete.gd")
const CRT := preload("res://shaders/crt.gdshader")

# kind: [name shown, what it breaks as]
const KINDS := {
	"crate": ["Shipping crate", "wood"],
	"crate_steel": ["Steel parts case", "metal"],
	"crate_stack": ["Stacked crates", "wood"],
	"pallet": ["Pallet", "wood"],
	"pallet_stack": ["Pallet stack", "wood"],
	"drum": ["Oil drum", "metal"],
	"drum_group": ["Drums on a pallet", "metal"],
	"gas_rack": ["Gas bottle rack", "metal"],
	"cable_spool": ["Cable spool", "wood"],
	"lockers": ["Worker lockers", "metal"],
	"shelving": ["Parts shelving", "metal"],
	"desk": ["Office desk", "wood"],
	"chair": ["Swivel chair", "metal"],
	"terminal": ["CRT terminal", "glass"],
	"console": ["Control console", "glass"],
	"tape_cabinet": ["Tape computer", "glass"],
	"tool_bench": ["Tool bench", "wood"],
	"tool_chest": ["Rolling tool chest", "metal"],
	"hand_cart": ["Hand cart", "metal"],
	"work_light": ["Work light", "glass"],
	"extinguisher": ["Fire extinguisher", "metal"],
	"robot_head": ["Scrap robot head", ""],
	"robot_arm": ["Scrap robot arm", ""],
	"robot_leg": ["Scrap robot leg", ""],
	"robot_torso": ["Scrap robot torso", "metal"],
	"scrap_heap": ["Robot scrap heap", "metal"],
	"parts_bin": ["Bin of spares", "metal"],
	"debris": ["Fallen debris", "stone"],
	"litter": ["Paper and bits", ""],
}

# ---------------- materials ----------------

static func _m(key: String, color: Color, metal: float, rough: float, extra := {}) -> ShaderMaterial:
	var all := {"scale": 1.6, "rust": 0.0, "grime": 0.65, "scuffs": 0.6}
	all.merge(extra, true)
	return S.worn("clutter_" + key, color, metal, rough, all)

static func wood(dark := false) -> ShaderMaterial:
	return _m("wood_dark" if dark else "wood", Color(0.22, 0.15, 0.09) if dark else Color(0.4, 0.28, 0.16), 0.0, 0.9, {"grain_line": 0.65, "grime": 0.75})

static func paint(name: String) -> ShaderMaterial:
	var c: Color = {"green": Color(0.17, 0.24, 0.2), "red": Color(0.33, 0.07, 0.045), "yellow": Color(0.55, 0.37, 0.05),
		"blue": Color(0.1, 0.17, 0.25), "beige": Color(0.42, 0.38, 0.28), "grey": Color(0.24, 0.25, 0.25)}[name]
	return _m("paint_" + name, c, 0.4, 0.55, {"rust": 0.5, "scuffs": 0.9})

static func steel() -> ShaderMaterial:
	return _m("steel", Color(0.28, 0.28, 0.29), 0.8, 0.45, {"rust": 0.35})

static func iron() -> ShaderMaterial:
	return _m("iron", Color(0.15, 0.14, 0.13), 0.65, 0.55, {"rust": 0.55})

static func rusty() -> ShaderMaterial:
	return _m("rusty", Color(0.25, 0.13, 0.07), 0.5, 0.7, {"rust": 1.0})

static func rubber() -> ShaderMaterial:
	return _m("rubber", Color(0.035, 0.035, 0.035), 0.0, 0.75)

static func paper() -> ShaderMaterial:
	return _m("paper", Color(0.55, 0.52, 0.42), 0.0, 0.95, {"grime": 0.5})

static func brass() -> ShaderMaterial:
	return _m("brass", Color(0.45, 0.31, 0.11), 0.9, 0.4)

static func lit(color: Color, power := 2.0) -> StandardMaterial3D:
	var key := "clutter_lit_%s_%.1f" % [color.to_html(), power]
	if not _lamps.has(key):
		_lamps[key] = B.mat(color * 0.4, 0.0, 0.4, color, power)
	return _lamps[key]

static func screen(color: Color, seed_: int) -> ShaderMaterial:
	var key := "%s%d" % [color.to_html(), seed_ % 4]
	if not _screens.has(key):
		var m := ShaderMaterial.new()
		m.shader = CRT
		m.set_shader_parameter("glow", color)
		m.set_shader_parameter("seed", float(seed_ % 4) * 13.0 + 1.0)
		_screens[key] = m
	return _screens[key]

static var _lamps := {}
static var _screens := {}

const GREEN := Color(0.35, 1.0, 0.45)
const AMBER := Color(1.0, 0.62, 0.16)
const RED := Color(1.0, 0.12, 0.08)

# ---------------- shapes ----------------

static func bx(n: Node, size: Vector3, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, bevel := 0.012) -> MeshInstance3D:
	return C.box(n, size, m, pos, rot, bevel)

static func cyl(n: Node, r: float, h: float, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, sides := 16) -> MeshInstance3D:
	return B.tube(n, r, r, h, m, pos, rot, sides)

# A round rod from one point to another.
static func rod(n: Node, a: Vector3, b: Vector3, r: float, m: Material, sides := 8) -> MeshInstance3D:
	var mi := cyl(n, r, maxf(0.001, a.distance_to(b)), m, (a + b) / 2.0, Vector3.ZERO, sides)
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(side, up, side.cross(up))
	return mi

# A run of cable through a few points.
static func hose(n: Node, points: Array, r: float, m: Material) -> void:
	for i in points.size() - 1:
		rod(n, points[i], points[i + 1], r, m, 6)
		if i > 0:
			B.ball(n, r, m, points[i])

# A group of parts that can be placed and tipped as one.
static func at(n: Node, pos := Vector3.ZERO, rot := Vector3.ZERO) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation = rot
	n.add_child(g)
	return g

static func stencil(n: Node, text: String, pos: Vector3, high: float, color := Color(0.75, 0.72, 0.6, 0.85), rot := Vector3.ZERO) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = high / 64.0
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.position = pos
	l.rotation = rot
	n.add_child(l)

# ---------------- parts shared by several props ----------------

static func _crate_body(n: Node, s: Vector3, rng: RandomNumberGenerator, broken: bool) -> void:
	var w := s.x
	var h := s.y
	var d := s.z
	var boards := maxi(3, int(h / 0.16))
	var step := h / boards
	if broken:
		bx(n, Vector3(w, 0.04, d), wood(true), Vector3(0, 0.03, 0))
		# Two sides still stand, ragged. The rest lies about.
		for i in boards:
			var left := w * rng.randf_range(0.35, 0.95) if i > 0 else w
			bx(n, Vector3(left, step * 0.9, 0.028), wood(), Vector3(-(w - left) / 2.0, step * (i + 0.5), -d / 2.0))
			var run := d * rng.randf_range(0.2, 0.8) * (1.0 - float(i) / boards)
			if run > 0.08:
				bx(n, Vector3(0.028, step * 0.9, run), wood(), Vector3(-w / 2.0, step * (i + 0.5), -(d - run) / 2.0))
		for x in [-1.0, 1.0]:
			bx(n, Vector3(0.06, h * (0.9 if x < 0 else 0.35), 0.06), wood(true), Vector3(x * w / 2.0, h * (0.45 if x < 0 else 0.17), -d / 2.0))
		for i in 16:
			var far := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.25, 1.0) * w
			bx(n, Vector3(rng.randf_range(0.2, w * 0.85), 0.025, rng.randf_range(0.06, 0.13)), wood(i % 4 == 0),
				Vector3(far.x, 0.05 + rng.randf() * 0.08, far.y + d * 0.2), Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)), 0.004)
		for i in 3:
			_gear(n, 0.09, Vector3(rng.randf_range(-w, w) * 0.35, 0.08 + i * 0.03, rng.randf_range(0.0, d * 0.5)), Vector3(rng.randf_range(-0.3, 0.3), rng.randf(), 0.1), rusty())
		return
	bx(n, s * Vector3(0.94, 0.96, 0.94), wood(true), Vector3(0, h / 2.0, 0))
	for i in boards:
		var y := step * (i + 0.5)
		for side in [-1.0, 1.0]:
			bx(n, Vector3(w * 0.9, step * 0.88, 0.03), wood(), Vector3(0, y, side * d * 0.48))
			bx(n, Vector3(0.03, step * 0.88, d * 0.9), wood(), Vector3(side * w * 0.48, y, 0))
	for i in 5:
		bx(n, Vector3(w * 0.19, 0.03, d * 0.98), wood(), Vector3(-w * 0.39 + i * w * 0.195, h - 0.01, 0))
	# Corner posts, a brace across the front and back, and steel corners.
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			bx(n, Vector3(0.08, h + 0.01, 0.08), wood(true), Vector3(x * (w / 2.0 - 0.03), h / 2.0, z * (d / 2.0 - 0.03)))
			for y in [0.05, h - 0.05]:
				bx(n, Vector3(0.11, 0.1, 0.11), iron(), Vector3(x * (w / 2.0 - 0.035), y, z * (d / 2.0 - 0.035)))
	var long := Vector2(w - 0.16, h - 0.12).length()
	for z in [-1.0, 1.0]:
		bx(n, Vector3(long, 0.085, 0.028), wood(true), Vector3(0, h / 2.0, z * (d / 2.0 + 0.008)), Vector3(0, 0, z * atan2(h - 0.12, w - 0.16)))
	stencil(n, "UNIT %02d" % rng.randi_range(2, 48), Vector3(0, h * 0.78, d / 2.0 + 0.035), h * 0.13)
	stencil(n, "▲ ▲", Vector3(-w * 0.24, h * 0.2, d / 2.0 + 0.035), h * 0.13)

static func _pallet(n: Node, rng: RandomNumberGenerator, broken := false) -> void:
	for z in [-0.45, 0.0, 0.45]:
		bx(n, Vector3(1.2, 0.022, 0.12), wood(true), Vector3(0, 0.011, z))
		for x in [-0.53, 0.0, 0.53]:
			if not (broken and x > 0.2 and z > 0.2):
				bx(n, Vector3(0.14, 0.085, 0.12), wood(true), Vector3(x, 0.064, z))
	for i in 7:
		var x := -0.54 + i * 0.18
		if broken and i in [2, 5]:
			bx(n, Vector3(0.135, 0.022, 0.45), wood(), Vector3(x, 0.117, -0.28), Vector3(0, rng.randf_range(-0.08, 0.08), 0), 0.004)
			bx(n, Vector3(0.135, 0.022, 0.4), wood(), Vector3(x + 0.12, 0.05, 0.68), Vector3(0.1, rng.randf_range(-0.7, 0.7), 0), 0.004)
		else:
			bx(n, Vector3(0.135, 0.022, 1.02), wood(), Vector3(x + rng.randf_range(-0.012, 0.012), 0.117, 0), Vector3(0, rng.randf_range(-0.02, 0.02), 0), 0.004)

static func _drum(n: Node, body: Material, mark: bool, broken := false) -> void:
	var r := 0.3
	var h := 0.9
	if broken:
		# Split, on its side, with what it held spread under it.
		var tip := at(n, Vector3(0, r * 0.85, 0), Vector3(PI / 2, 0.5, 0))
		var g := at(tip, Vector3(0, -h / 2.0, 0))
		g.scale = Vector3(1.0, 1.0, 0.8)
		_drum(g, body, mark)
		var oil := _m("oil", Color(0.085, 0.06, 0.035), 0.0, 0.18, {"grime": 0.0, "scuffs": 0.0})
		for spill in [[0.2, 0.34, 0.3], [0.42, 0.52, 0.2], [0.05, 0.62, 0.16], [0.52, 0.76, 0.09], [0.66, 0.9, 0.05], [-0.06, 0.34, 0.17], [0.34, 0.3, 0.22]]:
			_blot(n, spill[2], oil, Vector3(spill[0], 0.003 + spill[2] * 0.008, spill[1]), int(spill[2] * 100.0))
		cyl(n, r * 0.97, 0.03, iron(), Vector3(-0.6, 0.03, 0.35), Vector3(0.08, 0, 0.05), 20)
		return
	cyl(n, r * 0.95, h * 0.98, body, Vector3(0, h / 2.0, 0), Vector3.ZERO, 22)
	for y in [0.015, h * 0.34, h * 0.67, h - 0.015]:
		cyl(n, r, 0.032, iron() if y < 0.05 or y > h - 0.05 else body, Vector3(0, y, 0), Vector3.ZERO, 22)
	cyl(n, r * 0.86, 0.012, iron(), Vector3(0, h - 0.004, 0), Vector3.ZERO, 22)
	cyl(n, 0.04, 0.03, steel(), Vector3(0.15, h + 0.01, 0.07), Vector3.ZERO, 8)
	if mark:
		cyl(n, r * 0.962, h * 0.17, paint("yellow"), Vector3(0, h * 0.505, 0), Vector3.ZERO, 22)
		for a in [0.25, 2.35, 4.45]:
			bx(n, Vector3(0.11, 0.11, 0.008), iron(), Vector3(sin(a), 0, cos(a)) * r * 0.97 + Vector3(0, h * 0.505, 0), Vector3(0, a, PI / 4))

# A flat puddle with a ragged edge.
static func _blot(n: Node, r: float, m: Material, pos: Vector3, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var poly := PackedVector2Array()
	for i in 14:
		poly.append(Vector2.from_angle(i * TAU / 14.0) * r * rng.randf_range(0.65, 1.25))
	C._node(n, C.extrude(poly, 0.004, 0.001), m, pos, Vector3(-PI / 2, rng.randf() * TAU, 0))

static func _gear(n: Node, r: float, pos: Vector3, rot: Vector3, m: Material) -> void:
	var g := at(n, pos, rot)
	cyl(g, r * 0.8, r * 0.25, m)
	cyl(g, r * 0.25, r * 0.4, iron(), Vector3.ZERO, Vector3.ZERO, 8)
	for i in 10:
		var a := i * TAU / 10.0
		bx(g, Vector3(r * 0.22, r * 0.24, r * 0.35), m, Vector3(sin(a), 0, cos(a)) * r * 0.87, Vector3(0, a, 0), 0.003)

static func _wheel(n: Node, pos: Vector3, r: float) -> void:
	cyl(n, r, r * 0.6, rubber(), pos, Vector3(0, 0, PI / 2), 14)
	cyl(n, r * 0.45, r * 0.68, steel(), pos, Vector3(0, 0, PI / 2), 8)

static func _keyboard(n: Node, pos: Vector3, rot := Vector3.ZERO) -> void:
	var g := at(n, pos, rot)
	bx(g, Vector3(0.46, 0.035, 0.18), paint("beige"), Vector3(0, 0.018, 0))
	for row in 4:
		for i in 12:
			bx(g, Vector3(0.027, 0.018, 0.027), iron() if i in [0, 11] else paint("grey"), Vector3(-0.187 + i * 0.034, 0.042, -0.052 + row * 0.035), Vector3.ZERO, 0.004)

# The terminal by itself, sitting on whatever is at y = 0.
static func _terminal(n: Node, seed_: int, broken: bool) -> void:
	var case_ := paint("beige")
	bx(n, Vector3(0.3, 0.05, 0.26), case_, Vector3(0, 0.025, -0.04))
	bx(n, Vector3(0.52, 0.41, 0.32), case_, Vector3(0, 0.255, 0), Vector3.ZERO, 0.045)
	bx(n, Vector3(0.36, 0.3, 0.18), case_, Vector3(0, 0.25, -0.23), Vector3.ZERO, 0.05)
	bx(n, Vector3(0.43, 0.32, 0.015), iron(), Vector3(0, 0.27, 0.162))
	for i in 5:
		bx(n, Vector3(0.22, 0.008, 0.02), iron(), Vector3(0, 0.34 - i * 0.035, -0.325))
	if broken:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_
		for i in 9:
			var a := i * TAU / 9.0 + rng.randf() * 0.4
			bx(n, Vector3(rng.randf_range(0.05, 0.1), 0.014, 0.006), steel(), Vector3(cos(a) * 0.15, 0.27 + sin(a) * 0.105, 0.175), Vector3(0, 0, a), 0.001)
			bx(n, Vector3(0.05, 0.004, 0.035), steel(), Vector3(rng.randf_range(-0.3, 0.3), 0.004, rng.randf_range(0.18, 0.4)), Vector3(0, rng.randf() * TAU, 0), 0.001)
		hose(n, [Vector3(0.05, 0.25, 0.17), Vector3(0.1, 0.16, 0.24), Vector3(0.04, 0.05, 0.27)], 0.008, paint("red"))
		bx(n, Vector3(0.24, 0.17, 0.006), _m("board", Color(0.06, 0.2, 0.09), 0.2, 0.5), Vector3(-0.02, 0.27, 0.172))
		for i in 7:
			bx(n, Vector3(0.035, 0.022, 0.012), iron() if i % 3 else brass(), Vector3(-0.1 + (i % 4) * 0.055, 0.23 + (i / 4) * 0.07, 0.178), Vector3.ZERO, 0.002)
	else:
		var quad := QuadMesh.new()
		quad.size = Vector2(0.38, 0.27)
		B.node(n, quad, screen(GREEN if seed_ % 3 != 0 else AMBER, seed_), Vector3(0, 0.27, 0.171))
	cyl(n, 0.012, 0.012, lit(GREEN, 1.5), Vector3(0.21, 0.08, 0.166), Vector3(PI / 2, 0, 0), 8)

static func _dial(n: Node, pos: Vector3, r: float) -> void:
	cyl(n, r, 0.02, brass(), pos, Vector3(PI / 2, 0, 0), 16)
	cyl(n, r * 0.82, 0.024, paper(), pos, Vector3(PI / 2, 0, 0), 16)
	bx(n, Vector3(0.006, r * 0.75, 0.004), iron(), pos + Vector3(r * 0.2, r * 0.2, 0.014), Vector3(0, 0, -0.75), 0.001)

static func _robot_head(n: Node, eye: bool, m: Material = null) -> void:
	var g := at(n)
	bx(g, Vector3(0.3, 0.24, 0.28), m if m else paint("beige"), Vector3(0, 0.14, 0), Vector3.ZERO, 0.06)
	bx(g, Vector3(0.25, 0.09, 0.03), iron(), Vector3(0, 0.16, 0.14))
	cyl(g, 0.038, 0.035, steel(), Vector3(-0.055, 0.16, 0.16), Vector3(PI / 2, 0, 0))
	cyl(g, 0.022, 0.04, lit(RED, 2.5) if eye else iron(), Vector3(-0.055, 0.16, 0.163), Vector3(PI / 2, 0, 0), 10)
	cyl(g, 0.03, 0.03, iron(), Vector3(0.065, 0.16, 0.155), Vector3(PI / 2, 0, 0), 10)
	for x in [-1.0, 1.0]:
		cyl(g, 0.065, 0.05, steel(), Vector3(x * 0.165, 0.14, 0), Vector3(0, 0, PI / 2))
	cyl(g, 0.07, 0.07, iron(), Vector3(0, 0.005, 0), Vector3.ZERO, 12)
	rod(g, Vector3(0.09, 0.25, -0.05), Vector3(0.15, 0.4, -0.09), 0.006, iron())
	hose(g, [Vector3(0.03, 0.02, -0.05), Vector3(0.07, 0.015, -0.13)], 0.012, brass())

# An arm lying flat along x: shoulder, upper, elbow, fore, claw.
static func _joint(n: Node, pos: Vector3, r: float) -> void:
	cyl(n, r * 0.72, 0.012, steel(), pos, Vector3.ZERO, 14)
	cyl(n, r * 0.25, 0.028, brass(), pos, Vector3.ZERO, 8)
	for i in 6:
		var a := i * TAU / 6.0
		cyl(n, r * 0.09, 0.022, iron(), pos + Vector3(sin(a), 0, cos(a)) * r * 0.5, Vector3.ZERO, 6)

static func _robot_arm(n: Node, m: Material) -> void:
	var y := 0.09
	_joint(n, Vector3(-0.08, y + 0.087, 0.06), 0.075)
	_joint(n, Vector3(0.36, y + 0.046, -0.1), 0.055)
	rod(n, Vector3(-0.45, y + 0.075, 0.07), Vector3(-0.14, y + 0.075, 0.11), 0.014, steel())
	rod(n, Vector3(-0.45, y + 0.075, 0.07), Vector3(-0.3, y + 0.075, 0.09), 0.022, iron())
	B.ball(n, 0.1, steel(), Vector3(-0.55, y + 0.01, 0))
	rod(n, Vector3(-0.53, y, 0), Vector3(-0.12, y, 0.05), 0.04, iron(), 10)
	bx(n, Vector3(0.28, 0.13, 0.14), m, Vector3(-0.33, y + 0.025, 0.026), Vector3(0, -0.12, 0), 0.03)
	cyl(n, 0.075, 0.17, steel(), Vector3(-0.08, y, 0.06))
	for z in [-0.045, 0.045]:
		rod(n, Vector3(-0.07, y, 0.06 + z), Vector3(0.33, y - 0.02, -0.09 + z), 0.022, steel())
	bx(n, Vector3(0.24, 0.1, 0.13), m, Vector3(0.16, y, -0.026), Vector3(0, 0.36, 0), 0.025)
	cyl(n, 0.055, 0.13, iron(), Vector3(0.36, y - 0.02, -0.1))
	for z in [-1.0, 0.1, 1.0]:
		hose(n, [Vector3(0.39, y - 0.03, -0.11 + z * 0.045), Vector3(0.48, y - 0.045, -0.13 + z * 0.085), Vector3(0.55, 0.018, -0.15 + z * 0.045)], 0.017, iron())
	for z in [-0.04, 0.03]:
		rod(n, Vector3(-0.62, 0.09, z), Vector3(-0.71, 0.05, z * 2.2), 0.009, brass())

static func _robot_leg(n: Node, m: Material) -> void:
	_joint(n, Vector3(0.0, 0.202, -0.065), 0.085)
	for i in 3:
		bx(n, Vector3(0.035, 0.012, 0.13), steel(), Vector3(-0.38 + i * 0.08, 0.198, -0.035 + i * 0.008), Vector3(0, 0.12, 0), 0.002)
	B.ball(n, 0.11, steel(), Vector3(-0.55, 0.11, 0))
	rod(n, Vector3(-0.53, 0.1, 0), Vector3(-0.05, 0.09, -0.06), 0.05, iron(), 10)
	bx(n, Vector3(0.34, 0.15, 0.17), m, Vector3(-0.3, 0.12, -0.03), Vector3(0, 0.12, 0), 0.04)
	cyl(n, 0.085, 0.2, steel(), Vector3(0.0, 0.1, -0.065))
	rod(n, Vector3(0.01, 0.09, -0.06), Vector3(0.45, 0.08, 0.16), 0.045, iron(), 10)
	rod(n, Vector3(-0.1, 0.17, -0.07), Vector3(0.36, 0.14, 0.12), 0.018, steel())
	bx(n, Vector3(0.3, 0.11, 0.14), m, Vector3(0.24, 0.09, 0.06), Vector3(0, -0.46, 0), 0.03)
	var foot := at(n, Vector3(0.52, 0.09, 0.2), Vector3(0, -0.46, 0))
	bx(foot, Vector3(0.1, 0.2, 0.26), iron(), Vector3(0.03, 0.01, 0), Vector3.ZERO, 0.03)
	bx(foot, Vector3(0.05, 0.22, 0.28), rubber(), Vector3(0.09, 0.01, 0))

static func _robot_torso(n: Node, m: Material, open: bool) -> void:
	bx(n, Vector3(0.52, 0.52, 0.3), m, Vector3(0, 0.38, 0), Vector3.ZERO, 0.09)
	bx(n, Vector3(0.34, 0.14, 0.24), iron(), Vector3(0, 0.07, 0), Vector3.ZERO, 0.04)
	cyl(n, 0.09, 0.07, iron(), Vector3(0, 0.66, 0))
	for x in [-1.0, 1.0]:
		cyl(n, 0.1, 0.09, steel(), Vector3(x * 0.3, 0.48, 0), Vector3(0, 0, PI / 2))
		cyl(n, 0.05, 0.11, iron(), Vector3(x * 0.3, 0.48, 0), Vector3(0, 0, PI / 2), 10)
	bx(n, Vector3(0.3, 0.3, 0.012), iron(), Vector3(0, 0.38, 0.152))
	if open:
		for i in 4:
			bx(n, Vector3(0.25, 0.012, 0.03), steel(), Vector3(0, 0.29 + i * 0.06, 0.16))
		hose(n, [Vector3(-0.08, 0.44, 0.16), Vector3(0.02, 0.33, 0.23), Vector3(0.09, 0.22, 0.2)], 0.012, paint("red"))
		hose(n, [Vector3(0.07, 0.36, 0.16), Vector3(-0.02, 0.24, 0.21)], 0.01, brass())
		var door := at(n, Vector3(-0.17, 0.38, 0.17), Vector3(0, -2.1, 0))
		bx(door, Vector3(0.3, 0.32, 0.018), m, Vector3(0.15, 0, 0))
	else:
		bx(n, Vector3(0.32, 0.32, 0.02), m, Vector3(0, 0.38, 0.162))
		cyl(n, 0.045, 0.02, brass(), Vector3(0, 0.45, 0.175), Vector3(PI / 2, 0, 0), 12)
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				cyl(n, 0.012, 0.012, steel(), Vector3(x * 0.13, 0.38 + y * 0.13, 0.175), Vector3(PI / 2, 0, 0), 8)
		stencil(n, "R-%02d" % 7, Vector3(0, 0.33, 0.175), 0.08)

static func _chair(n: Node, broken: bool) -> void:
	var g := at(n, Vector3(0, 0.24, 0), Vector3(0, 0, PI / 2 - 0.06)) if broken else at(n)
	var top := at(g, Vector3(0, -0.28 if broken else 0.0, 0))
	for i in 5:
		var a := i * TAU / 5.0
		var out := Vector3(sin(a), 0, cos(a)) * 0.28
		rod(top, Vector3(0, 0.11, 0), out + Vector3(0, 0.08, 0), 0.022, iron())
		if not (broken and i == 2):
			cyl(top, 0.035, 0.035, rubber(), out + Vector3(0, 0.035, 0), Vector3(0, a, PI / 2), 10)
	cyl(top, 0.035, 0.34, steel(), Vector3(0, 0.28, 0), Vector3.ZERO, 10)
	bx(top, Vector3(0.46, 0.09, 0.45), paint("green"), Vector3(0, 0.49, 0), Vector3.ZERO, 0.04)
	rod(top, Vector3(0, 0.46, -0.16), Vector3(0, 0.72, -0.27), 0.02, iron())
	bx(top, Vector3(0.43, 0.36, 0.07), paint("green"), Vector3(0, 0.84, -0.27), Vector3(-0.08, 0, 0), 0.03)

# A solid lump of broken stuff: concrete, bent bar, plates and planks.
static func _debris(n: Node, rng: RandomNumberGenerator, wide: float, seed_: int) -> void:
	C.strew(n, Vector3.ZERO, wide * 0.4, int(wide * 24), minf(wide * 0.17, 0.4), seed_)
	C.strew(n, Vector3.ZERO, wide * 0.8, int(wide * 18), 0.13, seed_ + 1)
	for i in int(wide * 4):
		var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf() * wide * 0.5
		var tip := Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		var high := 0.06 + (wide * 0.5 - p.length()) * 0.3
		match i % 3:
			0: bx(n, Vector3(rng.randf_range(0.4, 0.8), 0.03, 0.11), wood(true), Vector3(p.x, high, p.y), tip, 0.004)
			1: bx(n, Vector3(rng.randf_range(0.25, 0.5), 0.015, rng.randf_range(0.2, 0.4)), rusty(), Vector3(p.x, high, p.y), tip, 0.002)
			2: C.bar(n, Vector3(p.x, high * 0.5, p.y), Vector3(p.x, 0.5, p.y), 0.7, seed_ + i)

# ---------------- the props ----------------

static func piece(kind: String, parent: Node, pos := Vector3.ZERO, turn := 0.0, o := {}) -> Node3D:
	var n := Node3D.new()
	n.name = kind
	n.position = pos
	n.rotation.y = deg_to_rad(turn)
	parent.add_child(n)
	var seed_: int = o.get("seed", absi(int(pos.x * 31.0 + pos.z * 47.0)) + 5)
	var broken: bool = o.get("broken", false)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var size := Vector2.ONE
	match kind:
		"crate":
			_crate_body(n, Vector3(0.85, 0.75, 0.85), rng, broken)
			size = Vector2(0.88, 0.88)
		"crate_steel":
			var body := at(n)
			bx(body, Vector3(0.95, 0.42, 0.55), paint("green"), Vector3(0, 0.23, 0), Vector3.ZERO, 0.04)
			for x in [-0.46, 0.0, 0.46]:
				bx(body, Vector3(0.05, 0.45, 0.58), iron(), Vector3(x, 0.23, 0))
			var lid := at(body, Vector3(0, 0.445, -0.275), Vector3(-1.9 if broken else 0.0, 0, 0))
			bx(lid, Vector3(0.97, 0.11, 0.57), paint("green"), Vector3(0, 0.055, 0.285), Vector3.ZERO, 0.035)
			bx(lid, Vector3(0.5, 0.012, 0.25), iron(), Vector3(0, 0.115, 0.285))
			for x in [-0.28, 0.28]:
				bx(body, Vector3(0.09, 0.11, 0.025), steel(), Vector3(x, 0.4, 0.285))
			stencil(body, "SERVO 12V", Vector3(0.23, 0.17, 0.281), 0.07)
			if broken:
				bx(body, Vector3(0.86, 0.02, 0.47), rubber(), Vector3(0, 0.45, 0))
				for i in 4:
					_gear(body, 0.085, Vector3(-0.3 + i * 0.2, 0.47, rng.randf_range(-0.1, 0.1)), Vector3(0, rng.randf(), 0), brass() if i % 2 == 0 else steel())
			size = Vector2(0.98, 0.6)
		"crate_stack":
			if broken:
				_crate_body(at(n, Vector3(-0.5, 0, 0), Vector3(0, 0.15, 0)), Vector3(0.85, 0.75, 0.85), rng, true)
				_crate_body(at(n, Vector3(0.55, 0, -0.05), Vector3(0, -0.2, 0)), Vector3(0.8, 0.7, 0.8), rng, false)
				_crate_body(at(n, Vector3(-0.15, 0.28, 0.75), Vector3(0.5, 0.6, -0.12)), Vector3(0.55, 0.45, 0.55), rng, false)
			else:
				_crate_body(at(n, Vector3(-0.46, 0, 0), Vector3(0, 0.08, 0)), Vector3(0.85, 0.75, 0.85), rng, false)
				_crate_body(at(n, Vector3(0.47, 0, -0.03), Vector3(0, -0.12, 0)), Vector3(0.8, 0.7, 0.8), rng, false)
				_crate_body(at(n, Vector3(-0.18, 0.76, 0.02), Vector3(0, 0.42, 0)), Vector3(0.65, 0.55, 0.65), rng, false)
			size = Vector2(1.8, 0.9)
		"pallet":
			_pallet(n, rng, broken)
			size = Vector2(1.2, 1.02)
		"pallet_stack":
			var count := 3 if broken else 6
			for i in count:
				_pallet(at(n, Vector3(rng.randf_range(-0.06, 0.06), i * 0.128, rng.randf_range(-0.05, 0.05)), Vector3(0, rng.randf_range(-0.1, 0.1), 0)), rng, broken and i == 2)
			if broken:
				_pallet(at(n, Vector3(0.95, 0.4, 0.15), Vector3(0, 0.2, -0.75)), rng, true)
				_pallet(at(n, Vector3(-0.25, 0.01, 1.05), Vector3(0, 0.9, 0)), rng, true)
			size = Vector2(1.25, 1.1)
		"drum":
			_drum(n, paint(["blue", "red", "green"][seed_ % 3]) if seed_ % 4 else rusty(), seed_ % 3 == 1, broken)
			size = Vector2(0.62, 0.62)
		"drum_group":
			_pallet(n, rng)
			_drum(at(n, Vector3(-0.3, 0.128, -0.2)), paint("red"), true)
			_drum(at(n, Vector3(0.32, 0.128, -0.22), Vector3(0, 1.0, 0)), rusty(), false)
			_drum(at(n, Vector3(0.3, 0.128, 0.36), Vector3(0, 2.0, 0)), paint("blue"), false)
			if broken:
				_drum(at(n, Vector3(-0.55, 0, 0.85), Vector3(0, -0.4, 0)), paint("blue"), true, true)
			else:
				_drum(at(n, Vector3(-0.31, 0.128, 0.36)), paint("blue"), false)
			size = Vector2(1.25, 1.05)
		"gas_rack":
			bx(n, Vector3(1.15, 0.07, 0.45), iron(), Vector3(0, 0.035, 0))
			for x in [-0.55, 0.55]:
				bx(n, Vector3(0.05, 1.1, 0.05), iron(), Vector3(x, 0.55, -0.18))
			bx(n, Vector3(1.15, 0.05, 0.04), iron(), Vector3(0, 1.08, -0.18))
			for i in 4:
				var g := at(n, Vector3(-0.39 + i * 0.26, 0.07, 0))
				if broken and i == 2:
					g.position = Vector3(0.3, 0.12, 0.6)
					g.rotation = Vector3(0, -0.3, PI / 2)
				var body := paint(["red", "blue", "yellow", "grey"][i])
				cyl(g, 0.11, 0.95, body, Vector3(0, 0.475, 0))
				B.ball(g, 0.11, body, Vector3(0, 0.95, 0), 0.75)
				cyl(g, 0.032, 0.1, brass(), Vector3(0, 1.07, 0), Vector3.ZERO, 8)
				cyl(g, 0.055, 0.015, paint("red"), Vector3(0, 1.13, 0), Vector3.ZERO, 10)
			# A chain across the front holds them in.
			if not broken:
				rod(n, Vector3(-0.55, 0.72, 0.13), Vector3(0.55, 0.68, 0.13), 0.011, steel())
			size = Vector2(1.2, 0.5)
		"cable_spool":
			var g := at(n, Vector3(0, 0.62, 0), Vector3(0, 0, PI / 2))
			if broken:
				g.position = Vector3(0, 0.33, 0)
				g.rotation = Vector3(0.06, 0, 0.12)
			for y in [-0.33, 0.33]:
				for i in 10:
					if broken and y > 0 and i in [1, 2, 7]:
						continue
					var a := i * TAU / 10.0
					bx(g, Vector3(0.365, 0.07, 0.62), _m("wood_old", Color(0.25, 0.18, 0.11), 0.0, 0.92, {"grain_line": 0.7, "grime": 0.9}), Vector3(sin(a) * 0.31, y, cos(a) * 0.31), Vector3(0, a, 0), 0.006)
				cyl(g, 0.16, 0.1, iron(), Vector3(0, y, 0))
			cyl(g, 0.3, 0.6, wood(true), Vector3.ZERO)
			for i in 9:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.3
				ring.outer_radius = 0.37 + (0.02 if i % 3 == 1 else 0.0)
				ring.rings = 24
				ring.ring_segments = 6
				B.node(g, ring, rusty(), Vector3(0, -0.24 + i * 0.06, 0))
			size = Vector2(0.8, 1.3)
		"lockers":
			var body := paint("green" if seed_ % 2 else "blue")
			bx(n, Vector3(1.38, 1.9, 0.06), body, Vector3(0, 1.0, -0.22))
			bx(n, Vector3(1.4, 0.08, 0.52), body, Vector3(0, 1.94, 0))
			bx(n, Vector3(1.38, 0.1, 0.48), iron(), Vector3(0, 0.05, 0))
			for i in 4:
				bx(n, Vector3(0.025, 1.85, 0.5), body, Vector3(-0.68 + i * 0.4533, 1.01, 0))
			for i in 3:
				var x := -0.453 + i * 0.4533
				var swing := 0.0
				if broken:
					swing = [-1.9, -0.5, 0.0][i]
				elif i == 2:
					swing = -0.35
				if swing != 0.0:
					bx(n, Vector3(0.43, 0.03, 0.44), iron(), Vector3(x, 1.5, -0.02))
					bx(n, Vector3(0.18, 0.16, 0.2), paint("yellow") if i == 0 else paint("red"), Vector3(x, 1.6, -0.05), Vector3(0, 0.3, 0), 0.05)
				var door := at(n, Vector3(x - 0.215, 1.0, 0.25), Vector3(0, swing, -0.1 if broken and i == 1 else 0.0))
				bx(door, Vector3(0.43, 1.8, 0.025), body, Vector3(0.215, 0, 0))
				for j in 5:
					bx(door, Vector3(0.24, 0.018, 0.012), iron(), Vector3(0.215, 0.72 - j * 0.055, 0.015))
					bx(door, Vector3(0.24, 0.018, 0.012), iron(), Vector3(0.215, -0.52 - j * 0.055, 0.015))
				bx(door, Vector3(0.03, 0.14, 0.035), steel(), Vector3(0.36, 0.05, 0.02))
				bx(door, Vector3(0.13, 0.07, 0.008), paper(), Vector3(0.215, 0.38, 0.016))
				stencil(door, "%02d" % (seed_ % 20 + i), Vector3(0.215, 0.38, 0.023), 0.06, Color(0.1, 0.08, 0.06))
			size = Vector2(1.4, 0.55)
		"shelving":
			var lean := 0.09 if broken else 0.0
			var frame := at(n, Vector3.ZERO, Vector3(0, 0, -lean))
			for x in [-0.88, 0.88]:
				for z in [-0.28, 0.28]:
					bx(frame, Vector3(0.05, 2.1, 0.05), paint("blue"), Vector3(x, 1.05, z))
				rod(frame, Vector3(x, 0.15, -0.28), Vector3(x, 1.95, 0.28), 0.012, iron())
			rod(frame, Vector3(-0.88, 0.2, -0.29), Vector3(0.88, 1.9, -0.29), 0.012, iron())
			for i in 4:
				var y := 0.22 + i * 0.6
				var fallen := broken and i == 2
				var shelf := at(frame, Vector3(0, y - (0.24 if fallen else 0.0), 0), Vector3(0, 0, -0.28 if fallen else 0.0))
				bx(shelf, Vector3(1.8, 0.035, 0.6), steel(), Vector3.ZERO)
				bx(shelf, Vector3(1.8, 0.07, 0.025), paint("yellow") if i == 1 else paint("blue"), Vector3(0, -0.01, 0.3))
				var x := -0.72
				while x < 0.6 and i < 3:
					var w := rng.randf_range(0.2, 0.44)
					match rng.randi() % 5:
						0: bx(shelf, Vector3(w, rng.randf_range(0.18, 0.34), 0.4), wood(), Vector3(x + w / 2.0, 0.16, 0), Vector3(0, rng.randf_range(-0.15, 0.15), 0))
						1: bx(shelf, Vector3(w, 0.2, 0.36), paint(["red", "green", "grey"][rng.randi() % 3]), Vector3(x + w / 2.0, 0.12, 0), Vector3.ZERO, 0.03)
						2:
							for g in 3:
								_gear(shelf, w * 0.45, Vector3(x + w / 2.0, 0.04 + g * w * 0.12, 0), Vector3(0, rng.randf(), 0), rusty() if g % 2 else steel())
						3: _robot_head(at(shelf, Vector3(x + w / 2.0, 0.02, 0), Vector3(0, rng.randf_range(-0.6, 0.6), 0)), false)
						4:
							for g in 2:
								cyl(shelf, 0.075, w, steel() if g else brass(), Vector3(x + w / 2.0, 0.095, -0.1 + g * 0.18), Vector3(0, 0, PI / 2), 10)
					x += w + rng.randf_range(0.04, 0.16)
			if broken:
				_crate_body(at(n, Vector3(0.45, 0, 0.75), Vector3(0, 0.5, 0)), Vector3(0.42, 0.34, 0.42), rng, true)
				_gear(n, 0.14, Vector3(-0.4, 0.03, 0.6), Vector3.ZERO, rusty())
			size = Vector2(1.85, 0.65)
		"desk":
			var top := at(n, Vector3(0, -0.04 if broken else 0.0, 0), Vector3(0, 0, -0.12 if broken else 0.0))
			bx(top, Vector3(1.5, 0.05, 0.75), wood(true), Vector3(0, 0.76, 0))
			bx(top, Vector3(1.53, 0.022, 0.78), steel(), Vector3(0, 0.728, 0), Vector3.ZERO, 0.004)
			for x in [-0.5, 0.5]:
				if broken and x > 0:
					bx(n, Vector3(0.44, 0.7, 0.68), paint("grey"), Vector3(0.74, 0.25, 0.05), Vector3(0, 0.2, 1.35))
					continue
				bx(n, Vector3(0.44, 0.72, 0.68), paint("grey"), Vector3(x, 0.36, 0))
				for i in 3:
					var out := 0.28 if (x < 0 and i == 0) else 0.0
					bx(n, Vector3(0.38, 0.19, 0.03), paint("grey"), Vector3(x, 0.59 - i * 0.22, 0.345 + out))
					bx(n, Vector3(0.14, 0.025, 0.03), iron(), Vector3(x, 0.61 - i * 0.22, 0.37 + out))
					if out > 0.0:
						bx(n, Vector3(0.36, 0.03, out), iron(), Vector3(x, 0.52, 0.34 + out / 2.0))
			bx(n, Vector3(0.6, 0.4, 0.03), paint("grey"), Vector3(0, 0.5, -0.31))
			if not broken:
				bx(n, Vector3(0.24, 0.005, 0.31), paper(), Vector3(-0.3, 0.79, 0.1), Vector3(0, 0.3, 0), 0.001)
				bx(n, Vector3(0.22, 0.03, 0.29), paper(), Vector3(0.44, 0.8, -0.05), Vector3(0, -0.2, 0), 0.004)
				cyl(n, 0.045, 0.1, paint("red"), Vector3(0.18, 0.835, 0.2), Vector3.ZERO, 12)
				cyl(n, 0.07, 0.02, iron(), Vector3(-0.58, 0.795, -0.2))
				rod(n, Vector3(-0.58, 0.8, -0.2), Vector3(-0.52, 1.14, -0.24), 0.012, steel())
				rod(n, Vector3(-0.52, 1.14, -0.24), Vector3(-0.38, 1.18, -0.08), 0.012, steel())
				var shade := at(n, Vector3(-0.35, 1.15, -0.04), Vector3(-0.6, 0.6, 0))
				B.tube(shade, 0.035, 0.085, 0.11, paint("green"), Vector3.ZERO, Vector3.ZERO, 14)
				cyl(shade, 0.06, 0.012, lit(Color(1.0, 0.8, 0.45), 2.5), Vector3(0, -0.058, 0))
			else:
				for i in 7:
					bx(n, Vector3(0.21, 0.004, 0.29), paper(), Vector3(rng.randf_range(-0.8, 0.9), 0.006 + i * 0.002, rng.randf_range(0.3, 0.9)), Vector3(0, rng.randf() * TAU, 0), 0.001)
			size = Vector2(1.55, 0.8)
		"chair":
			_chair(n, broken)
			size = Vector2(0.6, 0.6)
		"terminal":
			bx(n, Vector3(0.9, 0.04, 0.6), steel(), Vector3(0, 0.72, 0))
			for x in [-0.4, 0.4]:
				for z in [-0.25, 0.25]:
					bx(n, Vector3(0.045, 0.72, 0.045), iron(), Vector3(x, 0.36, z))
			bx(n, Vector3(0.82, 0.025, 0.5), iron(), Vector3(0, 0.2, 0))
			bx(n, Vector3(0.2, 0.44, 0.42), paint("beige"), Vector3(0.22, 0.44, -0.02), Vector3.ZERO, 0.025)
			for i in 3:
				bx(n, Vector3(0.13, 0.018, 0.01), iron(), Vector3(0.22, 0.58 - i * 0.06, 0.195))
			_terminal(at(n, Vector3(0, 0.74, -0.06), Vector3(0, 0.12, 0)), seed_, broken)
			_keyboard(n, Vector3(-0.04, 0.74, 0.22), Vector3(0, 0.05, 0))
			hose(n, [Vector3(0.05, 0.86, -0.38), Vector3(0.1, 0.5, -0.34), Vector3(0.22, 0.44, -0.24)], 0.012, rubber())
			size = Vector2(0.95, 0.65)
		"console":
			# A standing desk of switches under two tubes: something to walk up to and use.
			var body := paint("grey")
			var side := PackedVector2Array([Vector2(-0.34, 0), Vector2(0.3, 0), Vector2(0.3, 0.82), Vector2(0.46, 0.9), Vector2(0.46, 0.98), Vector2(0.02, 1.08), Vector2(0.02, 1.7), Vector2(-0.34, 1.75)])
			for x in [-0.72, 0.72]:
				C._node(n, C.extrude(side, 0.08, 0.018), iron(), Vector3(x, 0, 0), Vector3(0, -PI / 2, 0))
			bx(n, Vector3(1.38, 0.86, 0.6), body, Vector3(0, 0.43, -0.04))
			bx(n, Vector3(1.38, 0.78, 0.3), body, Vector3(0, 1.28, -0.17), Vector3.ZERO, 0.03)
			bx(n, Vector3(1.46, 0.06, 0.4), iron(), Vector3(0, 1.72, -0.16))
			var desk := at(n, Vector3(0, 0.99, 0.24), Vector3(0.22, 0, 0))
			bx(desk, Vector3(1.38, 0.06, 0.45), body, Vector3.ZERO)
			for i in 11:
				var on := i % 4 == 1 and not broken
				cyl(desk, 0.022, 0.03, lit(RED if i == 5 else AMBER, 2.2) if on else iron(), Vector3(-0.55 + i * 0.11, 0.045, -0.12), Vector3.ZERO, 10)
				rod(desk, Vector3(-0.55 + i * 0.11, 0.03, 0.0), Vector3(-0.55 + i * 0.11, 0.09, 0.02 if i % 3 else -0.03), 0.009, steel())
			_keyboard(desk, Vector3(-0.28, 0.03, 0.13))
			cyl(desk, 0.06, 0.035, paint("red"), Vector3(0.42, 0.05, 0.1), Vector3.ZERO, 14)
			for x in [-0.37, 0.18]:
				bx(n, Vector3(0.48, 0.38, 0.03), iron(), Vector3(x, 1.37, 0.0), Vector3.ZERO, 0.02)
				if broken and x < 0:
					for i in 7:
						bx(n, Vector3(0.09, 0.01, 0.004), steel(), Vector3(x + rng.randf_range(-0.16, 0.16), 1.37 + rng.randf_range(-0.12, 0.12), 0.02), Vector3(0, 0, rng.randf() * PI), 0.001)
				else:
					var quad := QuadMesh.new()
					quad.size = Vector2(0.4, 0.3)
					B.node(n, quad, screen(GREEN if x < 0 else AMBER, seed_ + int(x * 10)), Vector3(x, 1.37, 0.019))
			for i in 3:
				_dial(n, Vector3(0.57, 1.55 - i * 0.18, -0.005), 0.065)
			stencil(n, "LINE CONTROL 3", Vector3(-0.1, 1.63, -0.018), 0.06)
			bx(n, Vector3(0.9, 0.5, 0.02), iron(), Vector3(0, 0.44, 0.265))
			for i in 7:
				bx(n, Vector3(0.7, 0.022, 0.015), body, Vector3(0, 0.27 + i * 0.055, 0.28))
			if broken:
				var door := at(n, Vector3(0.62, 0.02, 0.5), Vector3(-1.5, 0.4, 0))
				bx(door, Vector3(0.9, 0.5, 0.02), body, Vector3(0, 0.25, 0))
				hose(n, [Vector3(-0.2, 0.5, 0.28), Vector3(-0.12, 0.34, 0.36), Vector3(-0.16, 0.24, 0.34)], 0.012, paint("red"))
				hose(n, [Vector3(-0.35, 0.4, 0.28), Vector3(-0.38, 0.22, 0.34)], 0.01, brass())
			size = Vector2(1.55, 0.85)
		"tape_cabinet":
			var body := paint("beige")
			bx(n, Vector3(0.82, 1.85, 0.6), body, Vector3(0, 0.96, 0), Vector3.ZERO, 0.035)
			bx(n, Vector3(0.84, 0.09, 0.62), iron(), Vector3(0, 0.045, 0))
			bx(n, Vector3(0.7, 0.72, 0.02), iron(), Vector3(0, 1.46, 0.3))
			for i in 2:
				var c := Vector3(-0.17 + i * 0.34, 1.6, 0.325)
				if broken and i == 1:
					c = Vector3(0.34, 0.16, 0.55)
				var reel := at(n, c, Vector3(PI / 2 - (0.4 if broken and i == 1 else 0.0), 0, 0))
				cyl(reel, 0.15, 0.012, steel(), Vector3.ZERO, Vector3.ZERO, 22)
				cyl(reel, 0.11 if i == 0 else 0.075, 0.026, rubber(), Vector3.ZERO, Vector3.ZERO, 22)
				cyl(reel, 0.032, 0.04, brass(), Vector3.ZERO, Vector3.ZERO, 10)
				for j in 3:
					var a := j * TAU / 3.0 + i
					bx(reel, Vector3(0.025, 0.028, 0.1), steel(), Vector3(sin(a), 0, cos(a)) * 0.085, Vector3(0, a, 0), 0.004)
			bx(n, Vector3(0.12, 0.08, 0.03), steel(), Vector3(0, 1.22, 0.315))
			if broken:
				hose(n, [Vector3(-0.17, 1.5, 0.34), Vector3(-0.08, 1.1, 0.37), Vector3(-0.14, 0.82, 0.36)], 0.007, rubber())
			else:
				for x in [-0.28, 0.28]:
					rod(n, Vector3(x * 1.05, 1.5, 0.33), Vector3(x * 0.2, 1.22, 0.33), 0.004, rubber())
			for row in 3:
				for i in 8:
					var on := (i * 5 + row * 3 + seed_) % 7 < 2 and not broken
					cyl(n, 0.016, 0.02, lit(AMBER if row else GREEN, 2.0) if on else iron(), Vector3(-0.28 + i * 0.08, 0.98 - row * 0.08, 0.305), Vector3(PI / 2, 0, 0), 8)
			for i in 9:
				bx(n, Vector3(0.6, 0.018, 0.015), iron(), Vector3(0, 0.22 + i * 0.045, 0.303))
			size = Vector2(0.86, 0.65)
		"tool_bench":
			var top := at(n, Vector3.ZERO, Vector3(0, 0, -0.08 if broken else 0.0))
			bx(top, Vector3(2.0, 0.09, 0.75), wood(true), Vector3(0, 0.88, 0), Vector3.ZERO, 0.015)
			for x in [-0.92, 0.92]:
				for z in [-0.31, 0.31]:
					if not (broken and x > 0 and z > 0):
						bx(n, Vector3(0.07, 0.86, 0.07), iron(), Vector3(x, 0.43, z))
			bx(n, Vector3(1.9, 0.04, 0.62), rusty(), Vector3(0, 0.26, 0))
			# Pegboard with tools hung on it.
			bx(n, Vector3(1.96, 0.9, 0.03), paint("green"), Vector3(0, 1.42, -0.36))
			for x in [-0.96, 0.96]:
				bx(n, Vector3(0.05, 1.9, 0.05), iron(), Vector3(x, 0.95, -0.36))
			for i in 7:
				if broken and i % 2 == 0:
					continue
				var x := -0.8 + i * 0.25
				var t := at(n, Vector3(x, 1.55 + (i % 2) * 0.06, -0.33))
				match i % 4:
					0:
						bx(t, Vector3(0.035, 0.3, 0.02), wood(), Vector3(0, -0.06, 0))
						bx(t, Vector3(0.15, 0.065, 0.05), iron(), Vector3(0, 0.1, 0.01))
					1:
						bx(t, Vector3(0.03, 0.32, 0.015), steel(), Vector3.ZERO)
						for y in [-0.17, 0.17]:
							var ring := TorusMesh.new()
							ring.inner_radius = 0.022
							ring.outer_radius = 0.048
							B.node(t, ring, steel(), Vector3(0, y, 0), Vector3(PI / 2, 0, 0))
					2:
						bx(t, Vector3(0.05, 0.13, 0.03), paint("red"), Vector3(0, 0.08, 0))
						cyl(t, 0.009, 0.24, steel(), Vector3(0, -0.1, 0), Vector3.ZERO, 6)
					3:
						bx(t, Vector3(0.07, 0.34, 0.008), steel(), Vector3(0, -0.07, 0), Vector3.ZERO, 0.002)
						bx(t, Vector3(0.11, 0.11, 0.03), wood(), Vector3(0, 0.13, 0))
			# A vise, a part under repair, a tin and loose nuts.
			var vise := at(top, Vector3(0.66, 0.925, 0.24))
			bx(vise, Vector3(0.16, 0.06, 0.2), paint("blue"), Vector3(0, 0.03, 0))
			for z in [-0.03, 0.11]:
				bx(vise, Vector3(0.2, 0.11, 0.05), paint("blue"), Vector3(0, 0.11, z))
			rod(vise, Vector3(-0.11, 0.07, 0.17), Vector3(0.11, 0.07, 0.17), 0.009, steel())
			_robot_arm(at(top, Vector3(-0.22, 0.925, 0.05), Vector3(0, 0.15, 0)), paint("yellow"))
			cyl(top, 0.07, 0.13, paint("red"), Vector3(0.34, 0.99, -0.2), Vector3.ZERO, 14)
			for i in 9:
				cyl(top, 0.018, 0.015, steel(), Vector3(rng.randf_range(-0.9, 0.9), 0.932, rng.randf_range(-0.28, 0.3)), Vector3.ZERO, 6)
			bx(n, Vector3(0.5, 0.24, 0.4), paint("red"), Vector3(-0.5, 0.4, 0), Vector3.ZERO, 0.03)
			_gear(n, 0.17, Vector3(0.45, 0.31, 0), Vector3(0, 0.3, 0), rusty())
			size = Vector2(2.0, 0.8)
		"tool_chest":
			var g := at(n, Vector3.ZERO, Vector3.ZERO)
			bx(g, Vector3(0.85, 0.8, 0.46), paint("red"), Vector3(0, 0.53, 0), Vector3.ZERO, 0.025)
			bx(g, Vector3(0.88, 0.04, 0.49), rubber(), Vector3(0, 0.95, 0))
			for i in 5:
				var out: float = [0.0, 0.22, 0.0, 0.1, 0.0][i] if broken else (0.16 if i == 1 else 0.0)
				var y := 0.84 - i * 0.14
				bx(g, Vector3(0.79, 0.125, 0.02), paint("red"), Vector3(0, y, 0.235 + out))
				bx(g, Vector3(0.72, 0.022, 0.025), steel(), Vector3(0, y + 0.04, 0.255 + out))
				if out > 0.0:
					bx(g, Vector3(0.76, 0.03, out), iron(), Vector3(0, y - 0.04, 0.23 + out / 2.0))
					for j in 4:
						rod(g, Vector3(-0.3 + j * 0.2, y, 0.26), Vector3(-0.22 + j * 0.2, y, 0.22 + out), 0.014, steel())
			for x in [-0.36, 0.36]:
				for z in [-0.17, 0.17]:
					_wheel(g, Vector3(x, 0.065, z), 0.065)
			rod(g, Vector3(0.46, 0.85, -0.18), Vector3(0.46, 0.85, 0.18), 0.018, steel())
			if not broken:
				bx(g, Vector3(0.3, 0.13, 0.18), paint("yellow"), Vector3(-0.2, 1.04, 0), Vector3(0, 0.2, 0), 0.03)
				rod(g, Vector3(0.05, 0.99, -0.1), Vector3(0.34, 0.99, 0.12), 0.018, steel())
			size = Vector2(0.95, 0.55)
		"hand_cart":
			var g := at(n)
			if broken:
				g.position.y = 0.32
				g.rotation = Vector3(0, 0, PI / 2 - 0.2)
			bx(g, Vector3(0.7, 0.05, 1.1), paint("yellow"), Vector3(0, 0.25, 0))
			for x in [-0.33, 0.33]:
				bx(g, Vector3(0.05, 0.09, 1.1), iron(), Vector3(x, 0.2, 0))
				rod(g, Vector3(x, 0.25, -0.52), Vector3(x, 0.98, -0.66), 0.022, paint("yellow"))
				for z in [-0.38, 0.38]:
					_wheel(g, Vector3(x * 1.06, 0.11, z), 0.11)
			rod(g, Vector3(-0.33, 0.98, -0.66), Vector3(0.33, 0.98, -0.66), 0.022, rubber())
			if not broken:
				_crate_body(at(g, Vector3(0, 0.275, -0.18), Vector3(0, 0.1, 0)), Vector3(0.48, 0.38, 0.48), rng, false)
				_robot_head(at(g, Vector3(-0.06, 0.28, 0.33), Vector3(0, -0.5, 0)), false)
			size = Vector2(0.8, 1.25)
		"work_light":
			var g := at(n)
			if broken:
				g.position = Vector3(0, 0.1, 0)
				g.rotation = Vector3(PI / 2 - 0.08, 0.3, 0)
			for i in 3:
				var a := i * TAU / 3.0 + 0.4
				rod(g, Vector3(0, 0.55, 0), Vector3(sin(a) * 0.42, 0.015, cos(a) * 0.42), 0.018, iron())
			rod(g, Vector3(0, 0.45, 0), Vector3(0, 1.65, 0), 0.022, steel())
			var head := at(g, Vector3(0, 1.72, 0.03), Vector3(0.28, 0, 0))
			bx(head, Vector3(0.5, 0.32, 0.14), paint("yellow"), Vector3.ZERO, Vector3.ZERO, 0.035)
			bx(head, Vector3(0.43, 0.25, 0.012), iron() if broken else lit(Color(1.0, 0.9, 0.7), 3.0), Vector3(0, 0, 0.072))
			for i in 4:
				rod(head, Vector3(-0.15 + i * 0.1, -0.13, 0.09), Vector3(-0.15 + i * 0.1, 0.13, 0.09), 0.005, iron())
			bx(g, Vector3(0.1, 0.14, 0.07), iron(), Vector3(0, 0.72, -0.05))
			if broken:
				for i in 9:
					bx(n, Vector3(rng.randf_range(0.04, 0.09), 0.006, rng.randf_range(0.02, 0.05)), steel(), Vector3(rng.randf_range(-0.35, 0.45), 0.005, rng.randf_range(1.2, 1.85)), Vector3(0, rng.randf() * TAU, 0), 0.001)
			size = Vector2(0.8, 0.8)
		"extinguisher":
			var g := at(n)
			if broken:
				g.position = Vector3(0.1, 0.09, 0)
				g.rotation = Vector3(0, 0.5, PI / 2)
				var foam := _m("foam", Color(0.42, 0.43, 0.42), 0.0, 1.0, {"grime": 0.4})
				for i in 9:
					_blot(n, rng.randf_range(0.06, 0.16), foam, Vector3(-0.42 - rng.randf() * 0.32, 0.003 + i * 0.0007, rng.randf_range(-0.2, 0.2)), i + 4)
					B.ball(n, rng.randf_range(0.02, 0.045), foam, Vector3(-0.42 - rng.randf() * 0.3, 0.006, rng.randf_range(-0.15, 0.15)), 0.5)
			cyl(g, 0.09, 0.46, paint("red"), Vector3(0, 0.25, 0))
			B.ball(g, 0.09, paint("red"), Vector3(0, 0.48, 0), 0.7)
			cyl(g, 0.095, 0.03, iron(), Vector3(0, 0.015, 0))
			cyl(g, 0.026, 0.08, brass(), Vector3(0, 0.57, 0), Vector3.ZERO, 8)
			bx(g, Vector3(0.14, 0.022, 0.035), iron(), Vector3(0.04, 0.63, 0))
			hose(g, [Vector3(-0.02, 0.59, 0), Vector3(-0.11, 0.55, 0.02), Vector3(-0.1, 0.3, 0.06), Vector3(-0.06, 0.22, 0.085)], 0.014, rubber())
			bx(g, Vector3(0.09, 0.14, 0.006), paper(), Vector3(0, 0.28, 0.09))
			size = Vector2(0.28, 0.28)
		"robot_head":
			var g := at(n, Vector3.ZERO, Vector3(0, 0, 0.22))
			g.position.y = 0.03
			_robot_head(g, not broken and seed_ % 2 == 0, paint(["yellow", "beige", "red"][seed_ % 3]))
			size = Vector2(0.4, 0.4)
		"robot_arm":
			_robot_arm(n, paint(["yellow", "grey", "red"][seed_ % 3]))
			size = Vector2(1.35, 0.45)
		"robot_leg":
			_robot_leg(n, paint(["grey", "yellow", "blue"][seed_ % 3]))
			size = Vector2(1.3, 0.5)
		"robot_torso":
			_robot_torso(at(n, Vector3(0, 0, 0), Vector3(-0.12, 0, 0.06)), paint("yellow" if seed_ % 2 else "grey"), broken or seed_ % 3 == 0)
			size = Vector2(0.75, 0.5)
		"scrap_heap":
			var low := 0.55 if broken else 1.0
			# A bed of bent plate and frame to carry the pieces.
			for i in 22:
				var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf() * (0.55 if not broken else 1.1)
				bx(n, Vector3(rng.randf_range(0.2, 0.55), rng.randf_range(0.03, 0.12), rng.randf_range(0.15, 0.4)),
					[rusty(), iron(), paint("grey"), iron()][i % 4], Vector3(p.x, (0.06 + (0.6 - minf(p.length(), 0.6)) * 0.5 * rng.randf()) * low, p.y),
					Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)))
			var spread := 1.0 if not broken else 1.9
			_robot_torso(at(n, Vector3(-0.15, 0.12 * low, -0.15) * spread, Vector3(-0.5, 0.4, 0.3)), paint("grey"), true)
			_robot_arm(at(n, Vector3(0.22, 0.38 * low, 0.18) * spread, Vector3(0.2, 0.8, -0.25)), paint("yellow"))
			_robot_leg(at(n, Vector3(-0.2, 0.24 * low, 0.35) * spread, Vector3(-0.1, -0.5, 0.12)), paint("grey"))
			_robot_leg(at(n, Vector3(0.3, 0.18 * low, -0.35) * spread, Vector3(0, 2.2, 0.35)), rusty())
			_robot_head(at(n, Vector3(0.28, 0.42 * low, -0.05) * spread, Vector3(0.25, 0.6, -0.3)), not broken)
			for i in 8:
				var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.45, 0.95) * spread
				_gear(n, rng.randf_range(0.05, 0.13), Vector3(p.x, 0.03, p.y), Vector3(rng.randf_range(-0.2, 0.2), rng.randf(), 0), [rusty(), steel(), brass()][i % 3])
			for i in 4:
				var a := i * 1.7
				hose(n, [Vector3(0, 0.35 * low, 0), Vector3(sin(a) * 0.3, 0.42 * low, cos(a) * 0.3), Vector3(sin(a + 0.3) * 0.42, 0.24 * low, cos(a + 0.3) * 0.42)], 0.01, paint("red") if i % 2 else brass())
			size = Vector2(1.4, 1.3)
		"parts_bin":
			var g := at(n)
			if broken:
				g.position = Vector3(-0.1, 0.43, 0)
				g.rotation = Vector3(0, 0, -PI / 2 + 0.12)
				g = at(g, Vector3(0, -0.37, 0))
			bx(g, Vector3(0.9, 0.06, 0.7), rusty(), Vector3(0, 0.13, 0))
			for x in [-0.46, 0.46]:
				bx(g, Vector3(0.045, 0.6, 0.72), paint("blue"), Vector3(x, 0.44, 0), Vector3(0, 0, -x * 0.12))
			for z in [-0.35, 0.35]:
				bx(g, Vector3(0.93, 0.6, 0.045), paint("blue"), Vector3(0, 0.44, z))
				bx(g, Vector3(1.0, 0.055, 0.07), iron(), Vector3(0, 0.75, z))
			for x in [-0.36, 0.36]:
				for z in [-0.26, 0.26]:
					_wheel(g, Vector3(x, 0.06, z), 0.06)
			stencil(g, "SPARES", Vector3(0, 0.48, 0.376), 0.13)
			if broken:
				for i in 14:
					var p := Vector3(rng.randf_range(0.2, 1.1), 0.04, rng.randf_range(-0.5, 0.5))
					if i % 2:
						_gear(n, rng.randf_range(0.05, 0.1), p, Vector3(rng.randf_range(-0.2, 0.2), rng.randf(), 0), [rusty(), steel(), brass()][i % 3])
					else:
						rod(n, p, p + Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25)), 0.025, steel())
				_robot_head(at(n, Vector3(0.85, 0.0, 0.35), Vector3(0.1, 0.9, 0.3)), false)
			else:
				_robot_arm(at(g, Vector3(0.05, 0.64, 0), Vector3(0.1, 0.5, 0.3)), paint("grey"))
				_robot_head(at(g, Vector3(-0.22, 0.6, 0.1), Vector3(0.3, -0.4, 0.4)), false)
				for i in 16:
					var p := Vector3(rng.randf_range(-0.34, 0.34), rng.randf_range(0.52, 0.68), rng.randf_range(-0.24, 0.24))
					_gear(g, rng.randf_range(0.06, 0.12), p, Vector3(rng.randf_range(-0.8, 0.8), rng.randf(), rng.randf_range(-0.8, 0.8)), [rusty(), steel(), iron()][i % 3])
			size = Vector2(1.05, 0.8)
		"debris":
			_debris(n, rng, 1.6 if broken else 2.6, seed_)
			size = Vector2(1.8, 1.8) if not broken else Vector2(1.1, 1.1)
		"litter":
			for i in 18:
				bx(n, Vector3(0.21, 0.003, 0.29) * (rng.randf_range(0.5, 1.0)), paper(), Vector3(rng.randf_range(-0.8, 0.8), 0.004 + i * 0.0006, rng.randf_range(-0.8, 0.8)),
					Vector3(0, rng.randf() * TAU, 0), 0.0005)
			for i in 14:
				var p := Vector3(rng.randf_range(-0.8, 0.8), 0.015, rng.randf_range(-0.8, 0.8))
				match i % 3:
					0: cyl(n, 0.022, 0.018, steel(), p, Vector3.ZERO, 6)
					1: rod(n, p, p + Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12)), 0.008, rusty())
					2: cyl(n, 0.035, 0.09, paint("green"), p + Vector3(0, 0.02, 0), Vector3(0, rng.randf() * TAU, PI / 2), 10)
			C.strew(n, Vector3.ZERO, 0.8, 14, 0.07, seed_)
			size = Vector2(0.1, 0.1)
		_:
			push_warning("no prop called " + kind)
	n.set_meta("size", size)
	n.set_meta("breaks", KINDS.get(kind, ["", ""])[1])
	if o.get("join", true):
		Weld.under(n)
	return n
