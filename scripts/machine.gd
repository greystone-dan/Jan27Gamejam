extends Node3D
# The look and limbs of the rogue robots. The virus makes them build, so most are put together
# from pieces of each other: ball joints, pistons, bare frames and somebody else's armour.
#  scrapper:  a low chassis on five mismatched limbs, with wire cutters and an arm held up like a sting
#  assembler: three factory arms on a turntable bolted to the floor, and two small ones that weld
#  gunner:    a tall hunched frame with a long rifle and one big shoulder plate
#  loader:    a heavy lifter on reversed knees, with a ram for an arm and a claw for the other
#  drone:     a camera and a gun between two ducted fans
#  scrap:     a piece that has come off and lies on the floor until something uses it
# The parts are modelled by tools/enemies into assets/enemies; this hangs them on each other and
# moves them. Limbs are two bones bent to reach a foot or a target. Positions are measured from
# the floor under the robot, which faces -Z.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const Body := preload("res://scripts/robot_body.gd")

# The running game, for sounds and for the list of loose scrap.
static var host: Node
static var plain := false
# Each kind's meshes by part name, and in "<name>~" the light one for phones and simple graphics.
static var library := {}

# Steel, dark, black, chrome, rust, glass, glow, rubber, three paints and the inside of a joint:
# [colour, metal, rough]. Each kind has its own paints.
const PALETTE := [["6d6960", 0.85, 0.55], ["33312e", 0.8, 0.6], ["1c1b1a", 0.55, 0.65], ["a5a29a", 1.0, 0.28],
	["5e3822", 0.4, 0.8], ["1a0503", 0.3, 0.1], ["e01808", 0.0, 0.3], ["121110", 0.0, 0.55],
	[], [], [], ["141312", 0.0, 0.9]]
# Three coats for each kind, so a crowd is not one colour: the kind's own first.
const PAINT := {"gunner": [["5a261c", "3a3b30", "6e5014"], ["3f4a2c", "2e3026", "7a6a3a"], ["2e4152", "33363a", "8a4a1c"]],
	"loader": [["6a4c10", "35312a", "8a6a10"], ["6e2c10", "36302c", "8a7a5a"], ["5c6458", "2e3430", "8a3a14"]],
	"scrapper": [["34463f", "4e2c18", "524a24"], ["6a3410", "3c3c36", "5c5030"], ["55522a", "3a2418", "6e4414"]],
	"drone": [["66645a", "283034", "6e5014"], ["243446", "3c3c38", "8a4a1c"], ["7a5c10", "2a2a28", "66645a"]],
	"assembler": [["5a4614", "2f2c27", "7a5c10"], ["70340e", "302a26", "8a6a18"], ["445044", "2c302c", "8a7a1c"]]}

# Builds asked for by name, for pictures and tests: {"legs": "track"}. Empty means mixed.
static var forced := {}
static var turns := {}

var kind := "scrapper"
# Which pieces this one was put together from.
var made := {}
var rolled := 0.0
var coat := 0
# Each: up, low (nodes), a, b (bone lengths), p (shoulder, joint, end), gone, hurt and how it sits.
var limbs: Array = []
var trunk: Node3D
# Whole pieces besides limbs that fly off when it dies, the ones that hang from others first.
var loose: Array = []
var part := {}
var eye: StandardMaterial3D
var time := 0.0
var glow := 0.0
var squash := 1.0
var yaw := 0.0
var tip := Vector2.ZERO
var low := 0.0
var grown := 0
# How high its hips ride.
var stand := 0.93
# The assembler's striking arm: which, where it is going, and how far along it is.
var striker := -1
var wound := 0.0
var struck := 0.0
var target := Vector3.ZERO
var fans: Array = []
var blades: Array = []
# How raised the gun is, the kick of a shot, the jolt of being hit, and how flat it has fallen.
var aim := 0.0
var recoil := 0.0
var jolt := Vector2.ZERO
var downed := 0.0
var look := 0.0
var charge := 0.0
var swung := Vector2.ZERO
# A blow or a guard: which shape, and how far along (-1 wound back, 1 through).
var act := ""
var act_k := 0.0
var act_to := 0.0
var act_state := ""
# Scrap
var fade := 0.0
var fling := Vector3.ZERO
var spin := Vector3.ZERO
var axis := Vector3.UP
var thick := 0.1
var wanted: Node
# Nobody could get to it.
var useless := false

# ---------------- putting parts together ----------------

static func _load(kind_: String) -> Dictionary:
	if library.has(kind_):
		return library[kind_]
	var out := {}
	var coats: Array = []
	for scheme: Array in PAINT[kind_]:
		var pair := []
		for light in [false, true]:
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/enemy_simple.gdshader" if light else "res://shaders/enemy.gdshader")
			var colors := PackedColorArray()
			var metal := PackedVector2Array()
			for i in 16:
				var p: Array = PALETTE[mini(i, PALETTE.size() - 1)]
				if p.is_empty():
					p = [scheme[i - 8], 0.35, 0.65]
				colors.append(Color(p[0]))
				metal.append(Vector2(p[1], p[2]))
			mat.set_shader_parameter("colors", colors)
			if not light:
				mat.set_shader_parameter("metal_rough", metal)
				mat.set_shader_parameter("wear", Body._wear_map())
			pair.append(mat)
		coats.append(pair)
	out["coats"] = coats
	for light in [false, true]:
		var scene: Node = load("res://assets/enemies/%s%s.glb" % [kind_, "_lite" if light else ""]).instantiate()
		for n in scene.find_children("*", "MeshInstance3D", true, false):
			n.mesh.surface_set_material(0, coats[0][int(light)])
			out[String(n.name) + ("~" if light else "")] = n.mesh
		scene.free()
	library[kind_] = out
	return out

# Swap the robots already standing between the two.
static func simplify(on: bool, world: Node) -> void:
	if on == plain:
		return
	plain = on
	for n in world.find_children("*", "MeshInstance3D", true, false):
		if n.has_meta("full"):
			n.mesh = n.get_meta("flat" if on else "full")
			n.set_surface_override_material(0, n.get_meta("coat")[int(on)])
			_cheap_shadow(n, n.get_meta("flat"), not on)

# Shadows are drawn once for every lamp that casts one, so the light model casts them.
static func _cheap_shadow(n: MeshInstance3D, flat: Mesh, on: bool) -> void:
	var proxy: MeshInstance3D = n.get_node_or_null("shadow")
	if on and not proxy:
		proxy = MeshInstance3D.new()
		proxy.name = "shadow"
		proxy.mesh = flat
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		n.add_child(proxy)
	if proxy:
		proxy.visible = on
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _part(parent: Node3D, name_: String, at := Vector3.ZERO) -> MeshInstance3D:
	var meshes := _load(kind)
	var n := MeshInstance3D.new()
	var full: Mesh = meshes[name_]
	var flat: Mesh = meshes.get(name_ + "~", full)
	n.mesh = flat if plain else full
	n.set_meta("full", full)
	n.set_meta("flat", flat)
	n.set_meta("coat", meshes.coats[coat])
	n.set_surface_override_material(0, meshes.coats[coat][int(plain)])
	if not plain and meshes.has(name_ + "~"):
		_cheap_shadow(n, flat, true)
	if n.mesh.get_surface_count() > 1:
		n.set_surface_override_material(1, eye)
	parent.add_child(n)
	n.position = at
	# Where it hangs when nothing is moving it.
	n.set_meta("rest", at)
	return n

func _limb(a: float, b: float, up: String, lower: String, extra: Dictionary) -> Dictionary:
	var d := {"a": a, "b": b, "up": _part(self, up), "low": _part(self, lower), "p": [Vector3.ZERO, Vector3.UP, Vector3.UP], "gone": false, "hurt": 0.0, "seed": randf() * 10.0}
	d.merge(extra)
	limbs.append(d)
	return d

func _leg(style: int, a: float, b: float, extra: Dictionary) -> void:
	var d := {"foot": Vector2.INF, "step": 1.0, "from": Vector2.ZERO}
	d.merge(extra)
	_limb(a, b, "up", "low%d" % style, d)

# No two the same: what it stands on goes round in turn, everything else is a free pick.
func _pick(slot: String, options: Array, in_turn := false) -> String:
	var i := randi()
	if in_turn:
		var key := kind + slot
		i = turns.get(key, i % options.size())
		turns[key] = i + 1
	made[slot] = forced[slot] if forced.has(slot) and options.has(forced[slot]) else options[i % options.size()]
	return made[slot]

func _walker(x: float, a: float, b: float, up: String, lower: String, foot: String, hip: Vector2, knee: float) -> void:
	limbs.append({"a": a, "b": b, "up": _part(self, up), "low": _part(self, lower), "pad": _part(self, foot),
		"p": [Vector3.ZERO, Vector3.UP, Vector3.UP], "gone": false, "hurt": 0.0, "hip": Vector2(x * hip.x, hip.y), "knee": knee, "foot": Vector2.INF, "step": 1.0, "from": Vector2.ZERO})

func build(kind_: String, eyes: StandardMaterial3D) -> void:
	kind = kind_
	eye = eyes
	coat = forced.coat.to_int() if forced.has("coat") else randi() % 3
	time = randf() * 20.0
	match kind:
		"scrapper":
			yaw = randf() * TAU
			match _pick("body", ["spider", "hauler", "wheel"], true):
				"spider":
					trunk = _part(self, "body", Vector3(0, 0.66, 0))
					part.head = _part(trunk, "head", Vector3(0, 0.02, -0.22))
					part.tail = _part(trunk, "tail", Vector3(0, 0.18, 0.14))
					for i in 5:
						var dir := Vector2.from_angle(TAU * i / 5.0 + randf_range(-0.15, 0.15))
						_leg([0, 2, 1, 0, 2][i], 0.62, 0.86, {"dir": dir, "long": randf_range(0.98, 1.2)})
					loose = [part.head, part.tail, trunk]
				"hauler":
					trunk = _part(self, "hauler", Vector3(0, 0.55, 0))
					part.head = _part(trunk, "hhead", Vector3(0, 0.31, -0.19))
					# Two big arms that drag it, and what is left of one leg.
					for x in [-1.0, 1.0]:
						_limb(0.62, 0.86, "up", "fist", {"foot": Vector2.INF, "step": 1.0, "from": Vector2.ZERO, "dir": Vector2(x, 0), "side": x})
					loose = [part.head, trunk]
				"wheel":
					trunk = _part(self, "wheelbody", Vector3(0, 0.6, 0))
					part.wheel = _part(trunk, "wheel")
					part.head = _part(trunk, "whead", Vector3(0, 0.66, -0.06))
					for x in [-1.0, 1.0]:
						_limb(0.62, 0.86, "up", "bladearm", {"dir": Vector2(x, 0), "side": x})
					loose = [part.head, part.wheel, trunk]
		"gunner":
			var legs := _pick("legs", ["bird", "piston", "track"], true)
			stand = 0.7 if legs == "track" else 0.93
			trunk = _part(self, "hips", Vector3(0, stand, 0))
			part.torso = _part(trunk, _pick("torso", ["torso", "torso_drum"]), Vector3(0, 0.1, 0))
			part.head = _part(part.torso, _pick("head", ["head", "head_crt", "head_dish"]), Vector3(0, 0.52, -0.03))
			part.gun = _part(part.torso, _pick("gun", ["gun", "gun_scatter", "gun_cannon"]), Vector3(0, 0.47, 0))
			var back := _pick("back", ["shield", "tank"])
			part.back = _part(part.torso, back, Vector3(-0.3, 0.47, 0.02))
			loose = [part.head, part.gun, part.back, part.torso, trunk]
			if legs == "track":
				part.base = _part(self, "tracks")
				loose.append(part.base)
			else:
				var end := "_p" if legs == "piston" else ""
				for x in [-1.0, 1.0]:
					_walker(x, 0.48, 0.52, "thigh" + end, "shin" + end, "foot" + end, Vector2(0.15 if end == "" else 0.19, 0), -1.0)
		"loader":
			var legs := _pick("legs", ["walk", "treads"], true)
			stand = 1.05 if legs == "treads" else 1.0
			trunk = _part(self, "hips", Vector3(0, stand, 0))
			part.torso = _part(trunk, _pick("torso", ["torso", "torso_furnace"]), Vector3(0, 0.18, 0))
			part.head = _part(part.torso, _pick("head", ["head", "head_cab"]), Vector3(0, 0.72, -0.3))
			loose = [part.head]
			# Its right arm does the hitting.
			match _pick("arm", ["ram", "fork", "ball"], true):
				"ram":
					part.right = _part(part.torso, "ram", Vector3(0.72, 0.5, 0))
					part.ramhead = _part(part.right, "ramhead", Vector3(0.22, -0.34, -0.47))
					loose.append(part.ramhead)
				"fork":
					part.right = _part(part.torso, "fork_r", Vector3(0.72, 0.5, 0))
				"ball":
					part.right = _part(part.torso, "wball", Vector3(0.72, 0.5, 0))
					part.chain = _part(part.right, "chainball", Vector3(0.3, 0.04, -0.38))
					loose.append(part.chain)
			match _pick("hand", ["claw", "fork", "saw"] if made.arm != "ball" else ["claw", "saw"]):
				"claw":
					part.left = _part(part.torso, "claw", Vector3(-0.72, 0.5, 0))
				"fork":
					part.left = _part(part.torso, "fork_l", Vector3(-0.72, 0.5, 0))
				"saw":
					part.left = _part(part.torso, "sawarm", Vector3(-0.72, 0.5, 0))
					part.saw = _part(part.left, "bigblade", Vector3(-0.34, -0.38, -0.54))
					loose.append(part.saw)
			loose.append_array([part.right, part.left, part.torso, trunk])
			if legs == "treads":
				part.base = _part(self, "treads")
				loose.append(part.base)
			else:
				for x in [-1.0, 1.0]:
					_walker(x, 0.5, 0.6, "thigh", "shin", "foot", Vector2(0.42, 0.05), 1.0)
		"drone":
			match _pick("frame", ["twin", "halo", "quad"], true):
				"twin":
					trunk = _part(self, "body")
					for x in [-1.0, 1.0]:
						fans.append(_part(trunk, "fan", Vector3(x * 0.54, 0.1, 0)))
						part["arm%d" % int(x)] = _part(trunk, "arm", Vector3(x * 0.115, -0.17, -0.02))
					part.gun = _part(trunk, "gun", Vector3(0, -0.2, -0.05))
					loose = [part["arm-1"], part.arm1, part.gun, fans[0], fans[1], trunk]
				"halo":
					trunk = _part(self, "halo")
					fans.append(_part(trunk, "rotor", Vector3(0, 0.23, 0)))
					loose = [fans[0], trunk]
				"quad":
					trunk = _part(self, "quad")
					for i in 4:
						var at := Vector2.from_angle(i * TAU / 4.0 + TAU / 8.0) * 0.5
						fans.append(_part(trunk, "qfan", Vector3(at.x, 0.08, at.y)))
					part.saw = _part(trunk, "qsaw", Vector3(0, -0.24, -0.02))
					loose = fans + [part.saw, trunk]
		"assembler":
			_part(self, "base")
			trunk = _part(self, "core")
			var turn := randf() * TAU
			var hands := [0, 1, 2, 3]
			hands.shuffle()
			for i in 3:
				var style: int = hands[i]
				var d := _limb(2.3, 2.1, "armu", "arml", {"thick": true, "ang": turn + TAU * i / 3.0, "out": 1.9, "tall": [1.5, 1.9, 1.2][i]})
				d["hand"] = _part(self, "claw%d" % style)
				if style == 1:
					blades.append(_part(d.hand, "blade", Vector3(0, 0.416, 0)))
			for i in 2:
				var d := _limb(0.8, 0.8, "toolu", "tooll", {"thick": false, "ang": turn + PI * i + 0.6, "out": 0.75, "tall": 0.7})
				d["weld"] = true

static func along(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))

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
	recoil = move_toward(recoil, 0.0, delta * 7.0)
	jolt = jolt.lerp(Vector2.ZERO, minf(1.0, delta * 8.0))
	if face.length() > 0.1:
		look = lerp_angle(look, wrapf(atan2(-face.x, -face.y) - turn, -PI, PI), minf(1.0, delta * 9.0))
	# The way it is moving, as it sees it.
	var ahead := Basis(Vector3.UP, turn).inverse() * Vector3(vel.x, 0, vel.y)
	swung = swung.lerp(Vector2(ahead.x, ahead.z), minf(1.0, delta * 4.0))
	match kind:
		"scrapper":
			_move_scrapper(delta, here, vel, state, face)
		"assembler":
			_move_assembler(delta, face)
		"gunner":
			_walk(delta, here, vel, turn)
			_move_gunner(delta, vel, state)
		"loader":
			_walk(delta, here, vel, turn)
			_move_loader(delta, vel, state)
		"drone":
			_move_drone(delta, vel, state)
	_act(delta)

func pose(name_: String, k: float, state_: String) -> void:
	if name_ != "":
		act = name_
	act_to = k if name_ != "" else 0.0
	act_state = state_

# Laid over whatever the body was doing. Right is its own right; turning left is positive.
func _act(delta: float) -> void:
	act_k = lerpf(act_k, act_to, minf(1.0, delta * (30.0 if act_state == "swing" else 14.0)))
	if act == "" or absf(act_k) < 0.01:
		return
	var k := act_k
	var w := absf(k)
	var side := 1.0 if act == "right" else -1.0
	match kind:
		"gunner":
			var torso: Node3D = part.torso
			var gun: Node3D = part.gun
			match act:
				"right", "left":
					torso.rotation.y += side * k * 1.25
					torso.rotation.z += side * k * 0.18
					gun.rotation.x = lerpf(gun.rotation.x, 0.0, w)
					gun.rotation.y = lerpf(gun.rotation.y, side * k * 0.9 + side * 0.9, w)
					gun.position += Vector3(0, 0.02, -0.18 * maxf(0.0, k))
				"guard":
					gun.rotation = gun.rotation.lerp(Vector3(-0.15, 1.35, 0.55), w)
					gun.position += Vector3(0, 0.06, -0.16) * w
					torso.rotation.x -= 0.22 * w
					part.head.rotation.x += 0.25 * w
				"kick":
					torso.rotation.x += (0.15 + 0.25 * maxf(0.0, k)) * w
					if limbs.size() > 0:
						var d: Dictionary = limbs[1]
						var hip := Vector3(d.hip.x, stand, 0)
						var foot := Vector3(d.hip.x, 0.55, 0.3) if k < 0.0 else Vector3(d.hip.x * 0.4, 0.85, -0.95)
						var at: Vector3 = d.pad.position.lerp(foot, w)
						_bend(d, hip, at, Vector3(0, 0.1, d.knee))
						d.pad.position = at
				"hop":
					torso.rotation.x += 0.25 * w
		"loader":
			var torso: Node3D = part.torso
			var right: Node3D = part.right
			var left: Node3D = part.left
			match act:
				"right", "left":
					var arm: Node3D = right if act == "right" else left
					torso.rotation.y += side * k * 0.9
					# Held out level and swung across.
					arm.rotation.x = lerpf(arm.rotation.x, 1.15, w)
					arm.rotation.y = lerpf(arm.rotation.y, side * k * 1.35, w)
					arm.rotation.z = lerpf(arm.rotation.z, side * 0.35, w)
					if part.has("chain") and act == "right":
						part.chain.rotation = part.chain.rotation.lerp(Vector3(1.1, 0, side * 0.5), w)
				"over":
					var up := 2.25 if k < 0.0 else lerpf(2.25, 0.25, k)
					for arm in [right, left]:
						arm.rotation.x = lerpf(arm.rotation.x, up, w)
					torso.rotation.x += 0.3 * maxf(0.0, -k) - 0.55 * maxf(0.0, k)
				"guard":
					right.rotation = right.rotation.lerp(Vector3(1.35, 0.85, 0), w)
					left.rotation = left.rotation.lerp(Vector3(1.35, -0.85, 0), w)
					torso.rotation.x -= 0.2 * w
					part.head.rotation.x -= 0.2 * w
		"scrapper":
			if made.body == "spider":
				var head: Node3D = part.head
				head.rotation.x += -0.5 * k if k < 0.0 else -0.35 * k
				part.tail.rotation.x += 0.9 * maxf(0.0, -k) - 1.1 * maxf(0.0, k)
				trunk.basis = trunk.basis * Basis(Vector3.UP, side * k * 0.6 * float(act != "over")) * Basis(Vector3.RIGHT, 0.45 * maxf(0.0, -k) - 0.3 * maxf(0.0, k))
				trunk.position.y += 0.18 * maxf(0.0, -k)
			else:
				var turn := Basis(Vector3.UP, yaw)
				trunk.basis = trunk.basis * Basis(Vector3.UP, side * k * 0.55 * float(act in ["right", "left"])) * Basis(Vector3.RIGHT, 0.4 * maxf(0.0, -k) - 0.35 * maxf(0.0, k))
				for d in limbs:
					var x: float = d.side
					# Which arm does it: one for a cut, both for the rest.
					if act in ["right", "left"] and x != side:
						continue
					var wheel: bool = made.body == "wheel"
					var root_ := Vector3(0, 0.6, 0) + turn * Vector3(x * 0.2, 0.42, 0.1) if wheel else Vector3(0, 0.55, 0) + turn * Vector3(x * 0.3, 0.2, -0.08)
					var to := Vector3(x * 1.15, 1.3, 0.35)
					if act in ["right", "left"]:
						to = to.lerp(Vector3(-x * 0.55, 0.45, -1.25), maxf(0.0, k))
					elif act == "over":
						to = Vector3(x * 0.4, 1.75, 0.1).lerp(Vector3(x * 0.3, 0.1, -1.25), maxf(0.0, k))
					elif act == "spin":
						to = Vector3(x * 1.35, 0.7, -0.1)
					elif act == "guard":
						to = Vector3(-x * 0.15, 1.0, -0.6)
					var hand: Vector3 = (d.p[2] as Vector3).lerp(turn * to, w)
					_bend(d, root_, hand, Vector3.UP + turn * Vector3(x, 0, 0.3))
		"assembler":
			# Every arm out low and right round.
			trunk.rotation.y += k * PI * float(k > 0.0)
			for d in limbs:
				if d.gone:
					continue
				var rest: Vector3 = d.p[2]
				var flat := Vector3(rest.x, 0, rest.z).normalized()
				var turn := Basis(Vector3.UP, k * PI)
				var to := turn * (flat * (1.5 if k < 0.0 else 2.5)) + Vector3.UP * (1.5 if k < 0.0 else 0.45)
				var root_ := Vector3(flat.x * 0.3, 0.95 if d.thick else 0.7, flat.z * 0.3)
				var end := rest.lerp(to, w)
				_bend(d, root_, end, Vector3.UP + flat * 0.1)
				if d.has("hand"):
					d.hand.transform = Transform3D(along((end - d.p[1]).normalized()), end)
		"drone":
			trunk.rotation.x += -0.5 * maxf(0.0, -k) * -1.0 - 0.7 * maxf(0.0, k)

# It fired.
func kick() -> void:
	recoil = 1.0

# A blow from this way, in the world, on a robot facing turn.
func hit(dir: Vector2, turn: float, amount: float) -> void:
	var local := Basis(Vector3.UP, turn).inverse() * Vector3(dir.x, 0, dir.y)
	jolt = (jolt + Vector2(local.x, local.z) * clampf(amount * 0.012, 0.08, 0.45)).limit_length(0.5)

# Arms and head thrashing while it is on the floor.
func _flail(k: float) -> float:
	return sin(time * 17.0 + k) * downed * 0.5

func _move_gunner(delta: float, vel: Vector2, state: String) -> void:
	var firing := state == "peek" or state == "fire"
	var want := 1.0 if firing else (0.15 if low > 0.5 else 0.4)
	aim = move_toward(aim, want * (1.0 - downed), delta * (5.0 if firing else 2.5))
	var k := smoothstep(0.0, 1.0, aim)
	var torso: Node3D = part.torso
	var stride: float = limbs[0].step - limbs[1].step if limbs.size() else sin(time * 23.0) * minf(1.0, vel.length()) * 0.12
	torso.rotation = Vector3(-0.08 - 0.3 * low - 0.06 * minf(vel.length(), 4.0) * 0.5 + recoil * 0.07 + jolt.y * 0.9,
		clampf(look, -0.8, 0.8) * 0.4 * k + stride * 0.09 + jolt.x * 0.5, -jolt.x * 0.7 + sin(time * 1.7) * 0.015)
	# It looks about while it waits, in sharp little moves, and locks on when it shoots.
	var beat := time * 0.8
	var scan := sin((floorf(beat) + smoothstep(0.6, 0.85, beat - floorf(beat))) * 2.4) * 0.7 * (1.0 - k)
	var head: Node3D = part.head
	head.rotation = Vector3(-torso.rotation.x * 0.8 - 0.1 * k + jolt.y * 1.4 + _flail(1.0), clampf(look - torso.rotation.y, -1.3, 1.3) * (0.35 + 0.65 * k) + scan, 0.12 * k + _flail(2.0))
	var gun: Node3D = part.gun
	gun.rotation = Vector3(lerpf(-0.75, -torso.rotation.x, k) + recoil * 0.13 + _flail(3.0), clampf(look - torso.rotation.y, -0.7, 0.7) * k + 0.5 * (1.0 - k), _flail(4.0))
	gun.position = gun.get_meta("rest") + Vector3(0, -0.04 * (1.0 - k), recoil * 0.07)
	part.back.rotation = Vector3(stride * 0.12 + jolt.y, 0, absf(stride) * 0.08 + jolt.x + recoil * 0.05)

func _move_loader(delta: float, vel: Vector2, state: String) -> void:
	# -1 drawn right back, 1 thrown forward.
	var want := -1.0 if state == "windup" else (1.0 if state == "charge" else 0.0)
	charge = move_toward(charge, want, delta * (9.0 if state == "charge" else 2.8))
	var stride: float = limbs[0].step - limbs[1].step if limbs.size() else 0.0
	var torso: Node3D = part.torso
	torso.rotation = Vector3(-0.05 - maxf(charge, 0.0) * 0.18 + jolt.y * 0.35, charge * (0.75 if made.arm == "ball" else 0.42) + stride * 0.1 + jolt.x * 0.2, stride * 0.05 + sin(time * 1.3) * 0.012)
	var shake := sin(time * 47.0) * 0.012 * maxf(-charge, 0.0)
	torso.position = torso.get_meta("rest") + Vector3(shake, sin(time * (19.0 if part.has("base") else 2.6)) * 0.012, 0)
	var right: Node3D = part.right
	match made.arm:
		"ram":
			right.rotation = Vector3(charge * (0.75 if charge < 0.0 else 0.6) - stride * 0.15 + _flail(1.0), 0, maxf(-charge, 0.0) * 0.2)
			part.ramhead.position = part.ramhead.get_meta("rest") + Vector3(0, 0, -charge * (0.24 if charge < 0.0 else 0.32))
		"fork":
			_fork(right, stride, 1.0)
		"ball":
			right.rotation = Vector3(charge * 0.7 + _flail(1.0), 0, 0.15 + maxf(-charge, 0.0) * 0.5)
			# The ball lags behind whatever the arm does.
			part.chain.rotation = Vector3(charge * 1.1 + sin(time * 3.3) * 0.16 - swung.y * 0.12 + _flail(2.0), 0, sin(time * 2.1) * 0.14 + swung.x * 0.1)
	var left: Node3D = part.left
	if made.hand == "fork":
		_fork(left, stride, -1.0)
	else:
		left.rotation = Vector3(-charge * 0.5 + stride * 0.3 + _flail(2.5), 0, -0.08 - absf(charge) * 0.25 + _flail(3.5))
	if part.has("saw") and is_instance_valid(part.saw):
		part.saw.rotation.x += delta * (7.0 + 30.0 * absf(charge))
	part.head.rotation = Vector3(jolt.y + _flail(5.0) * 0.5, clampf(look - torso.rotation.y, -0.9, 0.9), 0)

# Dips and draws back, then drives forward and up.
func _fork(arm: Node3D, stride: float, way: float) -> void:
	arm.position = arm.get_meta("rest") + Vector3(0, charge * (0.22 if charge > 0.0 else 0.14), -charge * 0.35 + stride * 0.08 * way)
	arm.rotation = Vector3(maxf(charge, 0.0) * 0.25 + _flail(way), 0, 0)

func _move_drone(delta: float, vel: Vector2, state: String) -> void:
	for i in fans.size():
		fans[i].rotation.y += delta * (38.0 if i % 2 else -38.0) * (0.55 if made.frame == "halo" else 1.0)
	var aiming := state == "aim"
	trunk.rotation = Vector3(jolt.y * 1.2 + sin(time * 2.3) * 0.04, jolt.x * 0.7, -swung.x * 0.07 - jolt.x + sin(time * 1.9) * 0.05)
	if part.has("saw"):
		part.saw.rotation.y += delta * (30.0 if aiming else 12.0)
		trunk.rotation.x -= swung.length() * 0.06
	if made.frame == "halo":
		trunk.rotation.y = sin(time * 0.9) * 0.25 * float(not aiming)
	if not part.has("gun"):
		return
	# The arms hang behind the way it goes, and draw up when it takes aim.
	for x in [-1, 1]:
		var arm: Node3D = part["arm%d" % x]
		arm.rotation = Vector3(clampf(swung.y * 0.14, -0.7, 0.7) + sin(time * 3.1 + x) * 0.1 + (0.7 if aiming else 0.0) + recoil * 0.4, 0,
			x * (0.1 + sin(time * 2.2 + x * 2.0) * 0.06) - clampf(swung.x * 0.08, -0.4, 0.4))
	var gun: Node3D = part.gun
	gun.rotation.x = recoil * 0.2
	gun.position = gun.get_meta("rest") + Vector3(0, 0, recoil * 0.09)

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
	match made.body:
		"spider":
			_move_spider(delta, here, vel, state, face)
		"hauler":
			_move_hauler(delta, here, vel, state, face)
		"wheel":
			_move_wheel(delta, here, vel, state, face)

# Reaches out, plants a fist and hauls itself up to it, one arm after the other.
func _move_hauler(delta: float, here: Vector3, vel: Vector2, state: String, face: Vector2) -> void:
	var at := Vector2(here.x, here.z)
	if face.length() > 0.1:
		yaw = lerp_angle(yaw, atan2(-face.x, -face.y), minf(1.0, delta * 5.0))
	var size := 1.0 + 0.1 * grown
	var pulling := 0.0
	var turn := Basis(Vector3.UP, yaw)
	for i in limbs.size():
		var d: Dictionary = limbs[i]
		var x: float = d.side
		var local := Vector2(x * 0.6, -0.62)
		d.dir = local.normalized().rotated(-yaw)
		var ideal: Vector2 = at + local.rotated(-yaw) * size + vel * 0.35
		var free: bool = limbs[1 - i].step >= 1.0 or limbs[1 - i].gone
		var lift := _step(d, ideal, 0.42, 4.6, delta, free)
		pulling += lift * x
		var end: Vector2 = d.foot - at
		if end.length() > 1.4 * size:
			end = end.normalized() * 1.4 * size
			d.foot = at + end
		var hip := Vector3(0, 0.55, 0) + turn * Vector3(x * 0.3, 0.2, -0.08) * size
		var reach := Vector3(end.x, 0.03 + lift * 0.55 + downed * maxf(0.0, sin(time * 14.0 + d.seed)) * 0.5, end.y)
		# Rears both fists before it throws itself at you.
		if state == "coil" or state == "lunge":
			var spot := turn * Vector3(x * 0.4, 0, -0.4 if state == "coil" else -1.25)
			reach = reach.lerp(Vector3(spot.x, 1.25 if state == "coil" else 0.25, spot.z), 0.85)
		_bend(d, hip, reach, Vector3.UP + turn * Vector3(x * 0.8, 0, 0.3))
	var rear: float = 0.35 if state == "coil" else (-0.3 if state == "lunge" else 0.0)
	trunk.basis = turn * Basis(Vector3.BACK, pulling * 0.28 + jolt.x) * Basis(Vector3.RIGHT, rear + jolt.y + absf(pulling) * 0.14) * Basis.from_scale(Vector3.ONE * size)
	trunk.position = Vector3(0, 0.55 * size + absf(pulling) * 0.1 - 0.06 * lost(), 0)
	part.head.rotation = Vector3(sin(time * 2.1) * 0.12 - absf(pulling) * 0.2 + _flail(1.0), sin(time * 1.3) * 0.35 * float(state == "move"), sin(time * 4.3) * 0.1)

# Rolls, leans into it, and carries two long blades out wide.
func _move_wheel(delta: float, here: Vector3, vel: Vector2, state: String, face: Vector2) -> void:
	if face.length() > 0.1:
		yaw = lerp_angle(yaw, atan2(-face.x, -face.y), minf(1.0, delta * 4.0))
	var turn := Basis(Vector3.UP, yaw)
	var ahead := turn.inverse() * Vector3(vel.x, 0, vel.y)
	rolled += ahead.z / 0.58 * delta
	part.wheel.rotation.x = rolled
	tip = tip.lerp(Vector2(ahead.x, ahead.z), minf(1.0, delta * 5.0))
	var lean := clampf(tip.y * 0.07, -0.25, 0.25)
	trunk.basis = turn * Basis(Vector3.BACK, clampf(-tip.x * 0.12, -0.35, 0.35) + sin(time * 3.7) * 0.03 + jolt.x) * Basis.from_scale(Vector3.ONE * (1.0 + 0.1 * grown))
	trunk.position = Vector3(0, 0.6, 0)
	var spin_up := sin(time * 16.0) * 0.5 if state == "build" else 0.0
	for d in limbs:
		var x: float = d.side
		d.dir = Vector2(x, 0).rotated(-yaw)
		var reach := Vector3(x * 0.95, 0.55 + sin(time * 2.6 + x) * 0.08 + spin_up * x, -0.35 - tip.y * 0.05)
		if state == "coil":
			reach = Vector3(x * 1.15, 1.6, 0.35)
		elif state == "lunge":
			reach = Vector3(x * 0.2, 0.4, -1.35)
		reach.y += _flail(x * 2.0) * 1.2
		_bend(d, Vector3(0, 0.6, 0) + turn * Vector3(x * 0.2, 0.42, 0.1), turn * reach, Vector3.UP + turn * Vector3(x, 0, 0.4))
	part.head.rotation = Vector3(lean * -1.5 + jolt.y + _flail(1.0) + (0.25 if state == "coil" else 0.0), sin(time * 1.7) * 0.4 * float(state == "move"), sin(time * 2.9) * 0.08)

func _move_spider(delta: float, here: Vector3, vel: Vector2, state: String, face: Vector2) -> void:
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
	var working := state == "build"
	var head: Node3D = part.head
	head.rotation = Vector3(0.3 * float(state == "coil") - 0.35 * float(state == "lunge") + (sin(time * 31.0) * 0.14 if working else sin(time * 2.7) * 0.07) + jolt.y,
		sin(time * 1.9) * 0.3 * float(state == "move") + jolt.x, sin(time * 5.3) * 0.08 + _flail(1.0))
	var sting: float = 0.75 if state == "coil" else (-0.85 if state == "lunge" else (-0.35 + sin(time * 19.0) * 0.25 if working else sin(time * 2.2) * 0.12))
	part.tail.rotation = Vector3(lerpf(part.tail.rotation.x, sting, minf(1.0, delta * 20.0)) + jolt.y + _flail(2.0), sin(time * 1.4) * 0.2, _flail(3.0))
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
		var kicking := downed * maxf(0.0, sin(time * 14.0 + d.seed)) * 0.5
		_bend(d, hip, Vector3(end.x, 0.03 + lift * 0.3 + kicking - here.y * 0.4, end.y), Vector3.UP * 1.0 + Vector3(dir.x, 0, dir.y) * 0.25)

func _walk(delta: float, here: Vector3, vel: Vector2, turn: float) -> void:
	var big := kind == "loader"
	var at := Vector2(here.x, here.z)
	var world := Basis(Vector3.UP, turn)
	var back := world.inverse()
	var fast := vel.length()
	var hips := lerpf(stand, stand - 0.45 if part.has("base") else 0.42, low) + (0.008 * sin(time * 31.0) if part.has("base") else 0.025 * sin(time * 2.0))
	var rate := clampf(fast * (1.5 if big else 1.9), 5.0, 12.0)
	var rise := 0.0
	for i in limbs.size():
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
		foot.y = 0.04 + lift * (0.2 if big else 0.17) + downed * maxf(0.0, sin(time * 13.0 + i * PI)) * 0.35
		_bend(d, Vector3(d.hip.x, hips, d.hip.y), foot, Vector3(0, 0.1, d.knee))
		# The foot stays flat, and trails its toes as it swings.
		d.pad.position = foot
		d.pad.rotation = Vector3(-lift * 0.5, 0, 0)
		if big and d.step >= 1.0 and d.get("air", false) and host:
			var down := Vector3(d.foot.x, 0.05, d.foot.y)
			host.fx.smoke(down, 0.35, 0.5)
			host.sfx.play("clank", -20.0, 0.4, 0.1, 300)
		d.air = d.step < 1.0
	# The trunk rides on the hips and leans into the run.
	var ahead := back * Vector3(vel.x, 0, vel.y)
	tip = tip.lerp(Vector2(ahead.x, ahead.z) * (0.02 if big else 0.035), minf(1.0, delta * 8.0))
	if part.has("base"):
		part.base.rotation.x = tip.y * 0.35
		part.base.position.y = absf(sin(time * 29.0)) * 0.012 * minf(1.0, fast)
	trunk.position = Vector3(0, hips + 0.05 * rise, 0)
	trunk.rotation = Vector3(tip.y, 0.0, -tip.x + (limbs[0].step - limbs[1].step if limbs.size() else 0.0) * 0.03)

func _move_assembler(delta: float, face: Vector2) -> void:
	var sway := float(T.v.arm_sway)
	if face.length() > 0.1:
		yaw = lerp_angle(yaw, atan2(-face.x, -face.y), minf(1.0, delta * 2.5))
	trunk.rotation.y = yaw
	eye.emission_energy_multiplier = 3.0 + glow * 7.0
	for b in blades:
		b.rotation.x += delta * (4.0 + 26.0 * maxf(wound, struck))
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

# ---------------- shot marks ----------------

const SCARS := 5
static var clock := 0.0

# The marks cool by this clock. Called once a frame.
static func tick(delta: float) -> void:
	clock += delta
	for kind_ in library:
		for pair: Array in library[kind_].coats:
			pair[0].set_shader_parameter("now", clock)

# Leaves a hole, or a groove where a shot skipped off, on whatever part the shot met. way: where it was going;
# inward: for a groove, straight into the surface. Returns the place on the surface, for the sparks.
func scar(at: Vector3, way: Vector3, strength: float, groove: bool, inward := Vector3.ZERO) -> Vector3:
	var into := inward if groove and inward != Vector3.ZERO else way
	var parts := find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return n.has_meta("full") and n.is_visible_in_tree())
	for go in 5:
		# Shots fly level, so spread the marks up and down the body.
		var from := Vector3(at.x, at.y + randf_range(-0.3, 0.3) * (1.0 if go < 2 else 2.0) - (0.25 if go > 2 else 0.0), at.z) - into * 1.6
		var found := []
		for n: MeshInstance3D in parts:
			var back := n.global_transform.affine_inverse()
			var hit: Variant = n.mesh.get_aabb().grow(-0.01).intersects_ray(back * from, (back.basis * into).normalized())
			if hit != null:
				var spot: Vector3 = n.global_transform * (hit as Vector3)
				found.append([from.distance_to(spot), n, hit, spot, (back.basis * into).normalized()])
		if found.is_empty():
			continue
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		if found[0][0] > 3.4:
			continue
		if not plain:
			# The nearest box may be empty where the line crosses it, so the one behind is marked as well.
			for f in found.slice(0, 2):
				var n: MeshInstance3D = f[1]
				var i: int = n.get_meta("scars", 0)
				n.set_meta("scars", (i + 1) % SCARS)
				n.set_instance_shader_parameter("hit%d" % i, Vector4(f[2].x, f[2].y, f[2].z, clock))
				var d: Vector3 = f[4]
				n.set_instance_shader_parameter("way%d" % i, Vector4(d.x, d.y, d.z, -strength if groove else strength))
		return found[0][3]
	return at

func _drop(nodes: Array, mid: Vector3, line: Vector3, wide: float, dir: Vector2, world: Node3D) -> void:
	var piece: Node3D = load("res://scripts/machine.gd").new()
	piece.kind = "scrap"
	piece.axis = line.normalized()
	piece.thick = wide
	world.add_child(piece)
	piece.global_position = global_transform * mid
	piece.global_basis = Basis(global_basis.get_rotation_quaternion()) * Basis.from_scale(global_basis.get_scale())
	var back := global_transform.affine_inverse()
	for n: Node3D in nodes:
		var copy := n.duplicate() as Node3D
		for m in [copy] + copy.find_children("*", "MeshInstance3D", true, false):
			m.material_overlay = null
		var at := back * n.global_transform
		piece.add_child(copy)
		copy.transform = Transform3D(Basis(), -mid) * at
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
	var plate := _part(trunk, "plate")
	var a := grown * 2.1
	plate.position = Vector3(cos(a) * 0.3, 0.2 + 0.06 * grown, sin(a) * 0.3)
	plate.rotation = Vector3(sin(a) * 0.7, a, -cos(a) * 0.7)
	return true

# A heavy blow tears something off that it can still walk without. False if it has nothing left to lose.
func tear(dir: Vector2, world: Node3D) -> bool:
	var spare: Array = []
	for name_ in ["back", "ramhead", "saw", "chain", "tail", "arm-1", "arm1"]:
		if part.has(name_) and is_instance_valid(part[name_]) and part[name_].visible:
			spare.append(part[name_])
	if spare.is_empty():
		return false
	var n: MeshInstance3D = spare.pick_random()
	loose.erase(n)
	_shed(n, dir, world)
	return true

func burst(dir: Vector2, world: Node3D) -> void:
	for d in limbs:
		if not d.gone:
			_detach(d, (dir + Vector2.from_angle(randf() * TAU)).normalized(), world)
		if d.has("pad"):
			_shed(d.pad, dir, world)
	for n in loose:
		_shed(n, dir, world)
	# Its lights die as it comes apart.
	eye.emission_energy_multiplier = 0.5

# One part and whatever still hangs on it.
func _shed(n: MeshInstance3D, dir: Vector2, world: Node3D) -> void:
	var box := n.mesh.get_aabb()
	var at := global_transform.affine_inverse() * n.global_transform
	var long := box.size.max_axis_index()
	var line := Vector3.ZERO
	line[long] = 1.0
	_drop([n], at * box.get_center(), at.basis * line, clampf(box.size[box.size.min_axis_index()] * 0.5, 0.05, 0.5), dir, world)
	n.visible = false

# A loose piece: tumbles, clatters, lies there, and in the end sinks away.
func _process(delta: float) -> void:
	if kind != "scrap":
		return
	fade += delta
	if has_meta("held"):
		# props.gd has given it a real body, which moves it.
		if fade > float(T.v.scrap_time) + 1.5:
			queue_free()
		return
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
