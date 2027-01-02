extends Node3D
# What there is to hit and to throw: practice robots that take damage, break apart and come back, one with
# armor, one that slides to and fro, and small heavy things to catch, swing and throw.
# They are bodies of the simulation like the crates, in room.crates. Extra words on them:
#   hp, full     what it can take. At nothing it breaks            dead    seconds until a new one drops in
#   plates       armor still on it, each holds off PLATE damage     rail    [from, to, speed]: it slides between
#   small        it can be thrown free of the cable                 mid     how high the cable holds it
#   up           falling or thrown: its speed upward, c.y its height
#   rig          a robot on legs (scripts/machine.gd), that runs at him when he comes near
#   down         seconds it still lies on the floor, tripped
#   stun         seconds it cannot move, with current running over it
const PLATE := 45.0
const BACK := 4.0                # seconds before a broken one is replaced
const TARGETS := [
	{"home": Vector2(0.4, 5.9), "kind": "armor"},
	{"home": Vector2(-3.6, 5.0), "kind": "rail", "to": Vector2(-3.6, 7.2)},
	{"home": Vector2(7.2, -3.0), "kind": ""},
	{"home": Vector2(9.6, 3.4), "kind": ""},
]
const Machine := preload("res://scripts/machine.gd")
const RUNNERS := [Vector2(-10.6, 5.9), Vector2(10.4, -6.2)]
const SHOOTERS := [Vector2(-0.6, -7.3), Vector2(1.4, 7.0), Vector2(10.9, 6.4)]   # these keep their distance and fire
const POOL := ["run", "run", "run", "gun", "gun", "brute", "brute"]
const SPOTS := 8.5               # a shooter sees him from this close, if nothing is in between
const SEES := 5.2                # a runner comes at him from this close
const RUN := 5.0                 # this fast
const SHIN := Vector2(0.09, 1.4) # a tight cable at these heights trips a robot, or catches it in the chest
const LIES := 1.9                # and this long it stays down
const SMALL := [["ball", Vector2(-6.9, 1.3)], ["can", Vector2(-6.3, 2.0)], ["block", Vector2(-7.0, 2.7)], ["ball", Vector2(-1.8, -2.9)], ["can", Vector2(1.2, 2.2)],
	["block", Vector2(-1.3, 3.5)], ["can", Vector2(-4.6, -3.4)], ["ball", Vector2(6.2, 3.0)], ["can", Vector2(8.6, -2.4)]]

var room: Node3D
var broken := 0                  # for the tests
var thrown_hits := 0
var _bits: Array = []            # {n, v, w, t, r}
var _kit: Array = []             # the practice robot's two meshes
var _body_mat: StandardMaterial3D
var _bars: Array = []

func _mat(color: Color, rough: float, metal: float, glow := 0.0) -> StandardMaterial3D:
	return room._mat(color, rough, metal, glow)

func make(base: Mesh, body: Mesh) -> void:
	_kit = [base, body]
	for c in room.crates:
		if c.has("tip"):
			c["hp"] = 120.0
			c["full"] = 120.0
	for t in TARGETS:
		var armor: bool = t.kind == "armor"
		var big := 1.28 if armor else 1.0
		var n := Node3D.new()
		for k in 2:
			var b := MeshInstance3D.new()
			b.mesh = _kit[k]
			b.position.y = 0.2 * big * k
			b.scale = Vector3.ONE * big
			n.add_child(b)
		room.add_child(n)
		var c := {"node": n, "home": t.home, "body": 0, "y": 0.0, "stand": 0.0, "kilos": 80.0 if armor else 34.0, "tall": 1.32 * big, "wide": 0.30 * big, "over": 1.5 * big, "round": 0.36 * big, "open": 0.55 * big,
			"push": 30.0, "tip": Vector2.ZERO, "tip_v": Vector2.ZERO, "hp": 260.0 if armor else 120.0, "full": 260.0 if armor else 120.0, "big": big}
		if armor:
			c["armor"] = 4
			_dress(c)
		if t.kind == "rail":
			c["rail"] = [t.home, t.to, 1.3]
			room._slab(Rect2(t.home.x - 0.06, t.home.y, 0.12, t.to.y - t.home.y), 0.02, -0.02, _mat(Color(0.5, 0.29, 0.05), 0.5, 0.4, 0.2))
		room.crates.append(c)
	for h in RUNNERS + SHOOTERS:
		var n := Node3D.new()
		room.add_child(n)
		room.crates.append({"node": n, "home": h, "body": 0, "y": 0.0, "stand": 0.0, "kilos": 45.0, "tall": 1.55, "wide": 0.32, "over": 1.75, "round": 0.36, "open": 0.55, "push": 26.0, "hp": 90.0, "full": 90.0,
			"rig": null, "turn": randf() * TAU, "mood": "", "wait": 0.0, "low": 0.0, "fall": Vector2.ZERO})
		if h in SHOOTERS:
			room.crates[-1]["gun"] = {"left": 0, "side": 1.0, "next": 0.0}
			room.crates[-1].hp = 70.0
			room.crates[-1].full = 70.0
	for s in SMALL:
		room.crates.append(_small(s[0], s[1]))
	# These only come when he asks for a fight (waves.gd).
	for k in POOL:
		var brute: bool = k == "brute"
		var n := Node3D.new()
		room.add_child(n)
		var hp := 300.0 if brute else 70.0 if k == "gun" else 90.0
		var c := {"node": n, "home": Vector2(-60, -60), "body": 0, "y": 0.0, "stand": 0.0, "kilos": 150.0 if brute else 45.0, "tall": 2.1 if brute else 1.55, "wide": 0.55 if brute else 0.32, "over": 2.35 if brute else 1.75,
			"round": 0.6 if brute else 0.36, "open": 0.85 if brute else 0.55, "push": 26.0, "hp": hp, "full": hp, "rig": null, "turn": 0.0, "mood": "", "wait": 0.0, "low": 0.0, "fall": Vector2.ZERO, "pool": k}
		c["stands"] = c.tall
		if k == "gun":
			c["gun"] = {"left": 0, "side": 1.0, "next": 0.0}
		if brute:
			c["brute"] = true
		room.crates.append(c)
	for i in room.crates.size():
		room.crates[i]["body"] = i + 1

# Steel plates round its chest.
func _dress(c: Dictionary) -> void:
	for p in c.get("plates", []):
		if is_instance_valid(p):
			p.queue_free()
	c["plates"] = []
	c["off"] = 0.0
	for k in int(c.armor):
		var b := BoxMesh.new()
		b.size = Vector3(0.34, 0.42, 0.05)
		var p := MeshInstance3D.new()
		p.mesh = b
		p.material_override = _mat(Color(0.16, 0.17, 0.19), 0.38, 0.85)
		var w: float = k * TAU / float(c.armor) + PI / 4.0
		p.position = Vector3(sin(w) * 0.27, 0.62, cos(w) * 0.27)
		p.rotation = Vector3(-0.12, w, 0)
		var edge := MeshInstance3D.new()
		var e := BoxMesh.new()
		e.size = Vector3(0.345, 0.05, 0.056)
		edge.mesh = e
		edge.material_override = _mat(Color(0.75, 0.42, 0.04), 0.5, 0.3, 0.3)
		edge.position.y = 0.14
		p.add_child(edge)
		c.node.get_child(1).add_child(p)
		c.plates.append(p)

func _small(what: String, home: Vector2) -> Dictionary:
	var n := MeshInstance3D.new()
	var c := {"node": n, "home": home, "body": 0, "y": 0.0, "small": what, "push": 9.0, "q": Basis()}
	match what:
		"ball":
			# A demolition ball.
			var m := SphereMesh.new()
			m.radius = 0.19
			m.height = 0.38
			n.mesh = m
			n.material_override = _mat(Color(0.23, 0.235, 0.25), 0.34, 0.9)
			for k in 2:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.172
				ring.outer_radius = 0.2
				var r := MeshInstance3D.new()
				r.mesh = ring
				r.material_override = _mat(Color(0.75, 0.42, 0.04), 0.5, 0.3, 0.25)
				r.rotation.x = k * PI / 2.0
				n.add_child(r)
			c.merge({"kilos": 18.0, "tall": 0.38, "wide": 0.19, "stand": 0.19, "round": 0.215, "push": 2.5})
		"can":
			# A gas bottle. Hit hard, it goes up.
			var m := CylinderMesh.new()
			m.top_radius = 0.15
			m.bottom_radius = 0.15
			m.height = 0.44
			n.mesh = m
			n.material_override = _mat(Color(0.5, 0.06, 0.03), 0.42, 0.45)
			for k in 3:
				var h := CylinderMesh.new()
				h.top_radius = [0.05, 0.157, 0.1][k]
				h.bottom_radius = [0.05, 0.157, 0.15][k]
				h.height = [0.1, 0.07, 0.07][k]
				var r := MeshInstance3D.new()
				r.mesh = h
				r.material_override = _mat([Color(0.3, 0.3, 0.3), Color(0.85, 0.62, 0.06), Color(0.42, 0.05, 0.03)][k], 0.45, 0.5, [0.0, 0.4, 0.0][k])
				r.position.y = [0.33, 0.04, 0.255][k]
				n.add_child(r)
			c.merge({"kilos": 10.0, "tall": 0.56, "wide": 0.16, "stand": 0.22, "round": 0.19})
		_:
			# A lump of concrete with the iron still in it.
			var m := BoxMesh.new()
			m.size = Vector3(0.36, 0.3, 0.3)
			n.mesh = m
			n.material_override = _mat(Color(0.36, 0.35, 0.33), 0.95, 0.0)
			for k in 3:
				var b := CylinderMesh.new()
				b.top_radius = 0.012
				b.bottom_radius = 0.012
				b.height = 0.56
				var r := MeshInstance3D.new()
				r.mesh = b
				r.material_override = _mat(Color(0.3, 0.14, 0.07), 0.8, 0.5)
				r.rotation = Vector3(0, 0, PI / 2.0 + 0.1 * (k - 1))
				r.position = Vector3(0.02 * k, 0.08 - 0.07 * k, 0.08 * (k - 1))
				n.add_child(r)
			c.merge({"kilos": 14.0, "tall": 0.3, "wide": 0.19, "stand": 0.15, "round": 0.23})
	c["mid"] = float(c.tall) * 0.5
	c["over"] = float(c.tall) + 0.3
	c["open"] = float(c["round"]) + 0.2
	room.add_child(n)
	return c

func reset() -> void:
	for c in room.crates:
		c.erase("dead")
		c.erase("up")
		c.erase("stun")
		c.erase("loose")
		c.node.visible = true
		if c.has("pool"):
			park(c)
		else:
			_fresh(c)

# Out of the way until it is called for.
func park(c: Dictionary) -> void:
	if c.has("gun") and c.gun.has("beam"):
		c.gun.beam.visible = false
	c["dead"] = INF
	c.node.visible = false
	room.sim.set_body(c.body, Vector3(-60.0 - 3.0 * float(c.body), 0.35, -60.0))

# It drops in here.
func call_in(c: Dictionary, at: Vector2) -> void:
	c.erase("dead")
	c.erase("stun")
	c.node.visible = true
	_fresh(c)
	room.sim.set_body(c.body, Vector3(at.x, 0.35, at.y))
	room.sim.set_body_solid(c.body, c.tall)
	c.y = 3.4
	c["up"] = 0.0
	c.mood = "run"
	c.wait = randf_range(0.5, 1.1)

func _fresh(c: Dictionary) -> void:
	if c.has("rig"):
		c.hp = c.full
		c.tall = c.get("stands", 1.55)
		if c.rig:
			c.rig.queue_free()
		var eye := StandardMaterial3D.new()
		eye.albedo_color = Color(0.9, 0.1, 0.03)
		eye.emission_enabled = true
		eye.emission = Color(1.0, 0.1, 0.02)
		eye.emission_energy_multiplier = 2.6
		Machine.forced = {"legs": "bird", "torso": "torso", "head": "head", "gun": "gun" if c.has("gun") else "gun_scatter", "back": "shield"}
		c.rig = Machine.new()
		c.node.add_child(c.rig)
		if c.has("brute"):
			Machine.forced = {"legs": "walk", "arm": "ball" if randf() < 0.5 else "ram"}
			c.rig.scale = Vector3.ONE * 0.92
		c.rig.build("loader" if c.has("brute") else "gunner", eye)
		c.mood = ""
		c.low = 0.0
		c.erase("down")
	elif c.has("hp"):
		c.hp = c.full
		c.tip = Vector2.ZERO
		c.tip_v = Vector2.ZERO
		c.node.get_child(1).visible = true
		if c.has("armor"):
			_dress(c)
	c["was"] = Vector3.ZERO

func alive(c: Dictionary) -> bool:
	return float(c.get("dead", 0.0)) <= 0.0

# Up in the air, this fast.
func pop(c: Dictionary, quick: float) -> void:
	if quick > 0.3:
		c["up"] = maxf(quick, float(c.get("up", 0.0)))
		c.y = maxf(c.y, 0.01)

# ---------------- damage ----------------

func hurt(i: int, much: float, way: Vector3, at: Vector3, shock := true) -> void:
	var c: Dictionary = room.crates[i]
	if not alive(c):
		return
	if c.get("small", "") == "can" and much > 24.0:
		c["fuse"] = 0.09 if not c.has("fuse") else c.fuse
		c["hot"] = true
	if not c.has("hp"):
		return
	if shock and room.charged:
		much *= 1.5
		_shock(i, much, way, at)
	if c.has("armor") and c.plates.size() > 0:
		# The armor takes most of it, a plate at a time.
		c.off += much
		much *= 0.35
		while c.off >= PLATE and c.plates.size() > 0:
			c.off -= PLATE
			var p: MeshInstance3D = c.plates.pop_front()
			_throw_bit(p.mesh, p.material_override, p.global_transform, way * 3.0 + Vector3(randf_range(-2, 2), 3.5, randf_range(-2, 2)), 5.0)
			p.queue_free()
			room.moves.bang.sparks(at, way + Vector3.UP, 1.2)
			room.snd.once("bite", -1.0, 0.55)
	if c.has("rig"):
		c.rig.hit(Vector2(way.x, way.z), c.turn, much)
		if c.has("brute") and much < 45.0:
			# A light blow does not put it off.
			c.mood = "run" if c.mood == "" else c.mood
		else:
			# Whatever it was about to do, it does not.
			c.mood = "run"
			c.wait = maxf(float(c.wait), 0.45)
			c.rig.pose("", 0.0, "")
			if c.has("gun"):
				c.gun.left = 0
		if float(c.get("down", 0.0)) > 0.0:
			much *= 1.5 # flat on the floor it cannot ride the blow
	c.hp -= much
	_say(i, much)
	if c.hp <= 0.0:
		_break(i, way, at)

# Struck by the club: it rocks with the blow and lights up for an instant.
func struck(i: int, way: Vector2, side: float, big: bool) -> void:
	var c: Dictionary = room.crates[i]
	if not c.has("hp"):
		return
	var hard := 1.5 if big else 1.0
	c["rock"] = ((c.get("rock", Vector2.ZERO) as Vector2) * 0.3 + way * 0.26 * hard).limit_length(0.7)
	c["rock_v"] = way * 4.5 * hard
	c["twist_v"] = side * 6.0 * hard
	c["lit"] = 0.03
	_light(c, true)
	if not _shaken.has(c):
		_shaken.append(c)
func say_at(at: Vector3, what: String) -> void:
	words.append([at, what, 0.0, true])

var _shaken: Array = []
var _white: StandardMaterial3D

func _light(c: Dictionary, on: bool) -> void:
	if _white == null:
		_white = StandardMaterial3D.new()
		_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_white.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_white.albedo_color = Color(0.42, 0.32, 0.2)
	for n in c.node.find_children("*", "MeshInstance3D", true, false):
		n.material_overlay = _white if on else null

# Everyone just struck shudders while time stands still.
func shudder() -> void:
	for c in _shaken:
		if is_instance_valid(c.node):
			c["shook"] = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.05
			c.node.position += c.shook - c.get("shook_was", Vector3.ZERO)
			c["shook_was"] = c.shook

func _settle(delta: float) -> void:
	for c in _shaken.duplicate():
		c["shook_was"] = Vector3.ZERO
		c.lit -= delta
		if c.lit <= 0.0 and c.lit > -1.0:
			_light(c, false)
			c.lit = -2.0
		c.rock_v += (-c.rock * 150.0 - c.rock_v * 9.0) * delta
		c.rock += c.rock_v * delta
		c["twist_v"] += (-float(c.get("twist", 0.0)) * 110.0 - c.twist_v * 9.0) * delta
		c["twist"] = float(c.get("twist", 0.0)) + c.twist_v * delta
		if c.lit <= -2.0 and c.rock.length() < 0.02 and c.rock_v.length() < 0.15 and absf(c.twist_v) < 0.15:
			c.rock = Vector2.ZERO
			c.twist = 0.0
			_shaken.erase(c)

# The tilt of something that has been struck, for whoever places it.
func rocked(c: Dictionary) -> Basis:
	var r: Vector2 = c.get("rock", Vector2.ZERO)
	var out := Basis(Vector3.UP, c.get("twist", 0.0))
	return Basis(Vector3(r.y, 0, -r.x).normalized(), r.length()) * out if r.length() > 0.001 else out

var words: Array = []            # numbers that float up, for ui.gd: [at, text, age, big]
func _say(i: int, much: float) -> void:
	room.crates[i]["seen"] = 3.0
	if much < 3.0:
		return
	var p: Vector3 = room.sim.body_pos(room.crates[i].body)
	words.append([Vector3(p.x + randf_range(-0.2, 0.2), float(room.crates[i].tall) + room.crates[i].y, p.z), str(roundi(much)), 0.0, much > 40.0])

# Current runs over it, holds it, and jumps to whoever stands close.
func _shock(i: int, much: float, way: Vector3, at: Vector3) -> void:
	var c: Dictionary = room.crates[i]
	c["stun"] = maxf(float(c.get("stun", 0.0)), 0.9)
	room.volt.burst(at, -way, 0.9)
	room.volt.cling(_places(c))
	room.snd.once("zap", -5.0, 1.0)
	var p: Vector3 = room.sim.body_pos(c.body)
	for k in room.crates.size():
		var o: Dictionary = room.crates[k]
		if k == i or not o.has("hp") or not alive(o):
			continue
		var q: Vector3 = room.sim.body_pos(o.body)
		if Vector2(p.x - q.x, p.z - q.z).length() < 2.3:
			o["stun"] = 0.7
			room.volt.cling([Vector3(p.x, 0.8 + c.y, p.z), Vector3(q.x, 0.9, q.z)] + _places(o))
			hurt(k, much * 0.4, (q - p).normalized(), Vector3(q.x, 0.8, q.z), false)

func _places(c: Dictionary) -> Array:
	var p: Vector3 = room.sim.body_pos(c.body)
	var out := []
	for k in 7:
		var w := k * 2.4
		out.append(Vector3(p.x + sin(w) * c.wide * 1.05, c.y + float(c.tall) * (0.15 + 0.12 * k), p.z + cos(w) * c.wide * 1.05))
	return out

func _break(i: int, way: Vector3, at: Vector3) -> void:
	var c: Dictionary = room.crates[i]
	broken += 1
	_let_go(i)
	var p: Vector3 = c.node.position
	var big: float = c.get("big", 1.0)
	var fly := Vector3(way.x, 0, way.z) * 4.0
	var bang: Node3D = room.moves.bang
	bang.sparks(at, way + Vector3.UP, 2.2)
	bang.dust(p + Vector3.UP * 0.5, 0.6, 12)
	bang.flash(p + Vector3.UP, Color(1.0, 0.6, 0.25), 5.0, 5.0, 0.25)
	room.snd.once("boom", -6.0, 1.5)
	room._knock = 1.5
	# The top half flies off whole, the base falls over, and the rest is scrap.
	if c.has("rig"):
		c.rig.burst(Vector2(way.x, way.z), room)
	for k in 2 if not c.has("rig") else 0:
		var b: MeshInstance3D = c.node.get_child(k)
		_throw_bit(b.mesh, b.material_override, b.global_transform, fly * (1.0 if k else 0.3) + Vector3(0, 4.2 if k else 1.0, 0), 0.0, 0.26 * big if k else 0.12)
	for pl in c.get("plates", []):
		_throw_bit(pl.mesh, pl.material_override, pl.global_transform, fly + Vector3(randf_range(-3, 3), 4, randf_range(-3, 3)), 6.0)
	if _body_mat == null:
		_body_mat = _mat(Color(0.3, 0.29, 0.28), 0.5, 0.7)
	for k in 12:
		var m := BoxMesh.new()
		m.size = Vector3(randf_range(0.05, 0.2), randf_range(0.03, 0.08), randf_range(0.06, 0.16)) * big
		var q := p + Vector3(randf_range(-0.2, 0.2), randf_range(0.3, 1.1) * big, randf_range(-0.2, 0.2))
		_throw_bit(m, _body_mat, Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), q), fly * randf_range(0.3, 1.3) + Vector3(randf_range(-2.5, 2.5), randf_range(1.5, 5.0), randf_range(-2.5, 2.5)), 9.0)
	_gone(c, INF if room.waves.on else BACK if not c.has("rig") else 7.0)
	room.killed(c, p)

func _gone(c: Dictionary, back: float) -> void:
	if c.has("gun") and c.gun.has("beam"):
		c.gun.beam.visible = false
	c["dead"] = back
	c["y"] = 0.0
	c.erase("up")
	c.erase("stun")
	c.erase("fuse")
	c.node.visible = false
	room.sim.set_body(c.body, Vector3(-60.0 - 3.0 * float(c.body), 0.35, -60.0))

# Nothing of his cable holds it any more.
func _let_go(i: int) -> void:
	if room.state in ["hooked", "clip"] and room.hooked.get("kind", "") == "crate" and room.hooked.i == i:
		room._drop()
	if room.moves.caught().get("i", -1) == i:
		room.moves.let_go()
	room.unhook("crate", i)

func _throw_bit(mesh: Mesh, mat: Material, at: Transform3D, v: Vector3, spin: float, r := 0.04) -> void:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	add_child(n)
	n.global_transform = at
	_bits.append({"n": n, "v": v, "w": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * maxf(spin, 5.0), "t": randf_range(3.0, 4.5), "r": r})
	if _bits.size() > 70:
		_bits.pop_front().n.queue_free()

func _blow_can(i: int) -> void:
	var c: Dictionary = room.crates[i]
	var p: Vector3 = c.node.position
	_let_go(i)
	_gone(c, 6.0)
	room.moves.blast(p)
	for k in room.crates.size():
		var o: Dictionary = room.crates[k]
		if not alive(o):
			continue
		var q: Vector3 = room.sim.body_pos(o.body)
		var far := Vector2(q.x - p.x, q.z - p.z).length()
		if far < 2.6:
			hurt(k, 95.0 * (1.0 - far / 3.4), (q - p).normalized(), Vector3(q.x, 0.8, q.z), false)
			pop(o, 3.0 * (1.0 - far / 3.0))

# ---------------- every step ----------------

var _lines := {}                 # where each cable was a step ago

func step(delta: float) -> void:
	_fall(delta)
	_settle(delta)
	_dt = delta
	_turn_to -= delta
	_swing_to -= delta
	for i in room.crates.size():
		var c: Dictionary = room.crates[i]
		c["seen"] = maxf(0.0, float(c.get("seen", 0.0)) - delta)
		if c.has("dead"):
			c.dead -= delta
			if c.dead <= 0.0 and room.pos().distance_to(c.home) > 1.2:
				# A new one drops in.
				c.erase("dead")
				c.node.visible = true
				_fresh(c)
				room.sim.set_body(c.body, Vector3(c.home.x, 0.35, c.home.y))
				c.y = 2.6
				c["up"] = 0.0
			continue
		if c.has("fuse"):
			c.fuse -= delta
			if c.fuse <= 0.0:
				_blow_can(i)
				continue
		var v: Vector3 = room.sim.body_velocity(c.body)
		var stunned: bool = float(c.get("stun", 0.0)) > 0.0
		if stunned:
			c.stun -= delta
			if c.has("tip_v"):
				c.tip_v += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 5.0
		if c.has("rail"):
			_slide(c, stunned)
		if c.has("rig"):
			if c.has("gun") and armed != i and room.bot != null:
				c.wait = 1.0 # tests of other things are left in peace
			_runner(i, c, v, stunned, delta)
		_crash(i, c, v, delta)
		c["was"] = v
	for k in [room.main_c, room.loop_c] + room.clips.map(func(q: Dictionary) -> int: return q.c):
		_lines[k] = room.sim.points(k)
	for w in words:
		w[2] += delta
	words = words.filter(func(w: Array) -> bool: return w[2] < 0.8)

# ---------------- running, and tripping ----------------

func _runner(i: int, c: Dictionary, v: Vector3, stunned: bool, delta: float) -> void:
	var p: Vector3 = room.sim.body_pos(c.body)
	var here := Vector2(p.x, p.z)
	var to: Vector2 = room.pos() - here
	var flat := Vector2(v.x, v.z)
	c.wait -= delta
	var drive := Vector2.ZERO
	var face := Vector2(-sin(c.turn), -cos(c.turn))
	var loose: bool = float(c.get("loose", 0.0)) > 0.0 or c.y > 0.05
	var held: bool = room.caught().get("i", -1) == i or room._held("crate", i)
	var state := "move"
	if c.has("down"):
		c.down -= delta
		if c.down <= 0.0:
			c.erase("down")
			c.tall = c.get("stands", 1.55)
			room.sim.set_body_solid(c.body, c.tall)
			c.wait = 0.5
	else:
		# The drop is between them: it waits for him to come round.
		var same: bool = (here.x < room.PIT.position.x) == (room.pos().x < room.PIT.end.x) and not room.PIT.has_point(room.pos())
		if c.has("gun"):
			state = _shooter(i, c, here, to, delta)
			drive = c.gun.drive
			if c.mood != "":
				face = to.normalized()
		elif c.mood == "" and to.length() < SEES and same:
			c.mood = "run"
			room.snd.once("zap", -16.0, 0.5)
		if c.has("gun"):
			pass
		elif c.mood == "run" and (not same or to.length() > 13.0):
			c.mood = "home"
		if c.has("gun"):
			pass
		elif c.mood == "home":
			var back: Vector2 = c.home - here
			if same and to.length() < SEES * 0.8:
				c.mood = "run"
			elif back.length() < 0.3:
				c.mood = ""
			else:
				drive = _round(here, back) * 2.2
				face = drive.normalized()
		elif c.mood == "run":
			face = to.normalized()
			if c.wait <= 0.0:
				if c.has("brute"):
					drive = _brute(c, here, to)
				elif to.length() > 1.25 + (1.3 if _swing_to > 0.0 else 0.0):
					drive = _round(here, to) * RUN
				elif _swing_to > 0.0:
					# One of them swings at a time. The others go round him.
					drive = to.normalized().orthogonal() * (1.6 if i % 2 else -1.6)
				elif not room.is_down():
					# It swings the gun like a club.
					c.mood = "tell"
					c.wait = 0.38
					_swing_to = 0.75
					room.snd.once("ring", -14.0, 0.8)
		elif c.mood in ["rear", "charge"]:
			drive = _charge(i, c, here, to)
			state = "windup" if c.mood == "rear" else "charge"
			if c.mood == "charge":
				face = c.way
			else:
				face = to.normalized()
		elif c.mood == "tell":
			face = to.normalized()
			c.rig.pose("right", -1.0, "tell")
			if c.wait <= 0.0:
				c.mood = "swing"
				c.wait = 0.16
				drive = face * 5.0
				if to.length() < 1.65:
					if room._dash_left() > 0.0:
						room.dodged()
					else:
						room.struck(to.normalized(), i)
		elif c.mood == "swing":
			c.rig.pose("right", 1.0, "swing")
			if c.wait <= 0.0:
				c.mood = "run"
				c.wait = 1.0
				c.rig.pose("", 0.0, "")
		if not held or flat.length() > 1.6:
			var over := _snag(i, here, flat)
			if over != Vector2.ZERO:
				trip(i, over)
	if stunned or loose or held and not c.mood == "run":
		drive = Vector2.ZERO
	elif held:
		drive *= 0.45
	room.sim.drive_body(c.body, drive)
	# Pulled over, or up again.
	c.low = move_toward(c.low, 1.0 if c.has("down") else 0.0, delta * (4.2 if c.has("down") else 1.8))
	var k: float = c.low * c.low if c.has("down") else smoothstep(0.0, 1.0, c.low)
	if c.has("down") and c.low >= 1.0 and not c.get("landed", false):
		c["landed"] = true
		room.snd.once("bite", -5.0, 0.5)
		room.snd.once("boom", -15.0, 1.3)
		room.moves.bang.dust(p + Vector3(c.fall.x, 0, c.fall.y) * 0.8 - Vector3.UP * 0.3, 0.6, 12)
		room.moves.bang.sparks(Vector3(p.x + c.fall.x * 0.8, 0.1, p.z + c.fall.y * 0.8), Vector3(c.fall.x, 0.6, c.fall.y), 0.8)
		room._knock = maxf(room._knock, 0.8)
		hurt(i, 12.0, Vector3(c.fall.x, 0, c.fall.y), p, false)
		if not alive(c):
			return
	if not c.has("down"):
		c.turn = lerp_angle(c.turn, atan2(-face.x, -face.y), 1.0 - exp(-delta * 9.0))
	var rig: Node3D = c.rig
	rig.downed = k
	var axis := Vector3(c.fall.y, 0, -c.fall.x)
	c.node.basis = (Basis(axis.normalized(), 1.45 * k) if axis.length() > 0.1 else Basis()) * rocked(c) * Basis(Vector3.UP, c.turn)
	c.node.position.y += 0.22 * k
	rig.move(delta, Vector3(p.x, 0, p.z), flat if not c.has("down") else Vector2.ZERO, state, c.turn, face)

# A brute walks up, rears back with its lamps on, and comes straight across the room. It cannot turn by then:
# step aside and it runs into the wall, and that stuns it.
var _dt := 0.016
var _swing_to := 0.0             # seconds until another of them may swing at him
func _brute(c: Dictionary, here: Vector2, to: Vector2) -> Vector2:
	# Something in its way that it cannot walk round, it goes through.
	var v: Vector3 = room.sim.body_velocity(c.body)
	c["slow"] = float(c.get("slow", 0.0)) + _dt if Vector2(v.x, v.z).length() < 0.8 else 0.0
	if to.length() > 5.0 and c.slow < 0.6:
		return _round(here, to) * 2.4
	c.slow = 0.0
	c.mood = "rear"
	c.wait = 0.75
	room.snd.once("ring", -6.0, 0.35)
	room.snd.once("zap", -12.0, 0.4)
	return Vector2.ZERO

func _charge(i: int, c: Dictionary, here: Vector2, to: Vector2) -> Vector2:
	if c.mood == "rear":
		if c.wait <= 0.0:
			c.mood = "charge"
			c.wait = 1.15
			c["way"] = to.normalized()
			c["hit_him"] = false
			room.snd.once("swish", 0.0, 0.5)
			room.moves.bang.dust(Vector3(here.x, 0.2, here.y), 0.7, 10)
		return Vector2.ZERO
	if not c.hit_him and to.length() < 1.15:
		c.hit_him = true
		if room._dash_left() > 0.0:
			room.dodged()
		else:
			room.struck(c.way, i, 26.0)
			c.wait = minf(c.wait, 0.12)
	var v: Vector3 = room.sim.body_velocity(c.body)
	# What is loose in its way goes flying.
	for k in room.crates.size():
		var o: Dictionary = room.crates[k]
		if k == i or not alive(o):
			continue
		var q: Vector3 = room.sim.body_pos(o.body)
		var d := Vector2(q.x, q.z) - here
		if d.length() < float(c.wide) + float(o.wide) + 0.25 and d.dot(c.way) > 0.0 and float(o.get("bowled", 0.0)) < room._clock:
			o["bowled"] = room._clock + 0.6
			var out := (c.way as Vector2).rotated(0.7 * signf((c.way as Vector2).cross(d) + 0.001))
			room.moves._shove(o, Vector3(out.x, 0, out.y), 600.0, q)
			hurt(k, 20.0, Vector3(out.x, 0, out.y), Vector3(q.x, 0.7, q.z), false)
			trip(k, out)
			pop(o, 2.0)
			_thud(Vector3(q.x, 0.6, q.z), Vector3(c.way.x, 0, c.way.y), 8.0)
	var wall: bool = room.bullets._blocked(Vector3(here.x, 0.5, here.y), Vector3(here.x + c.way.x * 0.95, 0.5, here.y + c.way.y * 0.95))
	if wall and c.wait < 1.0 and Vector2(v.x, v.z).dot(c.way) < 4.0 and not c.hit_him:
		# Into something that does not give.
		c.mood = "run"
		c.wait = 2.2
		c["stun"] = 1.9
		_thud(Vector3(here.x + c.way.x * 0.6, 1.0, here.y + c.way.y * 0.6), Vector3(c.way.x, 0, c.way.y), 14.0)
		room.stop(0.06)
		room.jolt(c.way, 0.5)
		hurt(i, 40.0, Vector3(-c.way.x, 0, -c.way.y), Vector3(here.x, 1.0, here.y), false)
		words.append([c.node.position + Vector3.UP * 2.2, "STUNNED", 0.0, true])
		return Vector2.ZERO
	# Not into the drop.
	if room.PIT.grow(0.7).has_point(here + c.way * 0.5) or c.wait <= 0.0:
		c.mood = "run"
		c.wait = 1.1
		return Vector2.ZERO
	return c.way * 8.5

# It keeps some way off, steps to and fro, takes aim with a thin red line, and fires three.
var armed := -1                  # the one a test wants to be shot at by
var _turn_to := 0.0              # one at a time: seconds until another may open fire
func _shooter(i: int, c: Dictionary, here: Vector2, to: Vector2, delta: float) -> String:
	var g: Dictionary = c.gun
	g["drive"] = Vector2.ZERO
	var from := Vector3(here.x, 1.15, here.y)
	var at := Vector3(room.pos().x, 1.0, room.pos().y)
	g["look"] = float(g.get("look", 0.0)) - delta
	if g.look <= 0.0:
		g.look = 0.2
		g["sees"] = to.length() < SPOTS * (1.0 if c.mood == "" else 1.3) and room.bullets.clear(from, at) and (armed == i or room.bot == null)
	_sight(c, false, from, at)
	if not g.sees:
		g.left = 0
		c.mood = ""
		c.wait = maxf(c.wait, 0.4)
		var home: Vector2 = c.home - here
		if home.length() > 0.5:
			g.drive = _round(here, home) * 1.6
		return "move"
	if c.mood == "":
		c.mood = "run"
		c.wait = 0.9
		room.snd.once("zap", -16.0, 0.5)
	if g.left > 0:
		g.next -= delta
		# It leads him a little less than it should, so that walking across its fire is enough.
		if g.next > 0.14:
			g["to"] = at
		_sight(c, g.left == 3, from, g.get("to", at))
		if g.next <= 0.0:
			g.left -= 1
			g.next = 0.2
			var way: Vector3 = (g.to as Vector3) - from
			c.rig.kick()
			room.bullets.fire(from + Vector3(way.x, 0, way.z).normalized() * 0.55, way.rotated(Vector3.UP, randf_range(-0.03, 0.03)), i)
			g.to = at
			if g.left == 0:
				c.wait = randf_range(1.5, 2.3)
				g.side = -g.side if randf() < 0.6 else g.side
		return "fire"
	if c.wait <= 0.0 and not room.is_down() and _turn_to <= 0.0:
		_turn_to = 1.9
		g.left = 3
		g.next = 0.7
		g["to"] = at
		return "fire"
	var side: Vector2 = to.normalized().orthogonal() * float(g.side) * 1.3
	var far := to.length()
	g.drive = _round(here, side + to.normalized() * clampf((far - 5.5) * 0.8, -2.2, 1.6))
	g.drive *= 1.7
	return "move"

func _sight(c: Dictionary, on: bool, from: Vector3, at: Vector3) -> void:
	var g: Dictionary = c.gun
	if not g.has("beam"):
		if not on:
			return
		var m := CylinderMesh.new()
		m.top_radius = 0.008
		m.bottom_radius = 0.008
		m.height = 1.0
		m.radial_segments = 5
		m.rings = 1
		var red := StandardMaterial3D.new()
		red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		red.albedo_color = Color(2.0, 0.12, 0.05)
		m.material = red
		g["beam"] = MeshInstance3D.new()
		g.beam.mesh = m
		g.beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g.beam)
	g.beam.visible = on
	if on:
		var y := at - from
		var x := y.normalized().cross(Vector3.UP).normalized()
		g.beam.transform = Transform3D(Basis(x, y, x.cross(y.normalized())), (from + at) * 0.5)

# Its blow came back at it: it reels, and its next one is a while off.
func stagger(i: int, way: Vector2) -> void:
	var c: Dictionary = room.crates[i]
	if not c.has("rig") or not alive(c):
		return
	c.rig.hit(way, c.turn, 30.0)
	c.wait = 1.1
	c.mood = "run"
	if c.has("brute") and room.shield.fresh():
		c["stun"] = 1.8
	c.rig.pose("", 0.0, "")
	if c.has("gun"):
		c.gun.left = 0
	room.sim.kick_body(c.body, Vector3(way.x, 0, way.y) * 3.5)

# Straight there, but round posts and along walls.
func _round(here: Vector2, to: Vector2) -> Vector2:
	var way := to.normalized()
	for p in room.posts:
		var d: Vector2 = p.p - here
		if d.length() < 1.5 and d.dot(way) > 0.0 and d.length() < to.length() and absf(way.cross(d)) < p.r + 0.5:
			way = (way + d.orthogonal().normalized() * (1.2 if way.cross(d) < 0.0 else -1.2) * -1.0).normalized()
	for b in room.boxes:
		var rect := (b.rect as Rect2).grow(0.45)
		if rect.has_point(here + way * 0.5):
			if not rect.has_point(here + Vector2(way.x, 0) * 0.5):
				way = Vector2(signf(way.x) if absf(way.x) > 0.1 else 1.0, 0)
			else:
				way = Vector2(0, signf(way.y) if absf(way.y) > 0.1 else 1.0)
	if room.PIT.grow(0.5).has_point(here + way * 0.7):
		way.x = 0.0
	return way

# Does it run into a tight cable just now, or a tight cable into it, as he runs with one end? The way it will fall, or nothing. `i` is -1 for him.
func _snag(i: int, here: Vector2, going: Vector2) -> Vector2:
	var lines := [[room.main_c, 0, 9]]
	for k in room.clips:
		if i < 0 or k.h.kind != "crate" or k.h.i != i:
			lines.append([k.c, 9, 9])
	if room.caught().get("i", -1) != i and (room.state == "hooked" or room.moves.mode == "stuck"):
		lines.append([room.loop_c, 9, 9])
	var wide := 0.52 if i >= 0 else 0.4
	for l in lines:
		var pull: float = maxf(room.sim.tension_at(l[0], false), room.sim.tension_at(l[0], true))
		if pull < (45.0 if i >= 0 else 30.0):
			continue
		var line: PackedVector3Array = room.sim.points(l[0])
		# What hangs from his own back cannot trip him.
		var from: int = l[1] if i < 0 else 0
		var to: int = line.size() - (l[2] if i < 0 else 3)
		var old: PackedVector3Array = _lines.get(l[0], line)
		if old.size() != line.size():
			continue
		for k in range(from, to):
			var q := line[k]
			if q.y < (SHIN.x if i >= 0 else 0.03) or q.y > SHIN.y:
				continue
			var d := Vector2(q.x, q.z) - here
			if d.length() > wide:
				continue
			var by := (q - old[k]) * 60.0
			var rush := going - Vector2(by.x, by.z).limit_length(8.0)
			if rush.length() < 1.8:
				continue
			var way := rush.normalized()
			if d.dot(way) < 0.02:
				continue
			# Along the cable he may run as he likes.
			var along := line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]
			if absf(Vector2(along.x, along.z).normalized().dot(way)) > 0.85:
				continue
			return way if q.y < 0.95 else -way
	if i < 0 and going.length() > 3.8:
		# At a run, a lump of concrete in the way will do it too.
		for c in room.crates:
			if c.has("small") and alive(c) and c.y < 0.1 and float(c.get("loose", 0.0)) <= 0.0:
				var q: Vector3 = room.sim.body_pos(c.body)
				var d := Vector2(q.x, q.z) - here
				if d.length() < float(c.wide) + 0.46 and d.normalized().dot(going.normalized()) > 0.6:
					room.sim.kick_body(c.body, Vector3(going.x, 0, going.y) * 0.5)
					return going.normalized()
	return Vector2.ZERO

# Feet caught, the rest carries on.
func trip(i: int, way: Vector2) -> void:
	var c: Dictionary = room.crates[i]
	if not c.has("rig") or c.has("down") or not alive(c) or c.has("brute") and c.mood == "charge" and float(c.get("stun", 0.0)) <= 0.0:
		return
	trips += 1
	c["down"] = LIES
	c["landed"] = false
	if c.has("gun"):
		c.gun.left = 0
		_sight(c, false, Vector3.ZERO, Vector3.ZERO)
	c.fall = way
	c.mood = "run"
	c.rig.pose("", 0.0, "")
	c.tall = 0.5
	room.sim.set_body_solid(c.body, c.tall)
	room.snd.once("bite_soft", -3.0, 0.8)
	words.append([c.node.position + Vector3.UP * 1.6, "TRIPPED", 0.0, true])
var trips := 0

# To and fro, if nothing has hold of it.
func _slide(c: Dictionary, stunned: bool) -> void:
	var p: Vector3 = room.sim.body_pos(c.body)
	var here := Vector2(p.x, p.z)
	var to: Vector2 = c.rail[1] if c.get("there", false) else c.rail[0]
	if here.distance_to(to) < 0.2:
		c["there"] = not c.get("there", false)
	var held: bool = room.caught().get("i", -1) == room.crates.find(c) or c.y > 0.02 or float(c.get("loose", 0.0)) > 0.0
	room.sim.drive_body(c.body, Vector2.ZERO if stunned or held else (to - here).normalized() * float(c.rail[2]))

# Something going fast into something else. Weight and speed make the blow.
func _crash(i: int, c: Dictionary, v: Vector3, _delta: float) -> void:
	var was: Vector3 = c.get("was", Vector3.ZERO)
	var quick := Vector2(was.x, was.z).length()
	if float(c.get("loose", 0.0)) <= 0.0 and not c.has("up") or quick < 4.5:
		return
	var p: Vector3 = room.sim.body_pos(c.body)
	for k in room.crates.size():
		var o: Dictionary = room.crates[k]
		if k == i or not alive(o) or c.y > float(o.tall) + o.y:
			continue
		var q: Vector3 = room.sim.body_pos(o.body)
		var d := Vector3(q.x - p.x, 0, q.z - p.z)
		if d.length() > float(c.wide) + float(o.wide) + 0.05 + quick / 60.0:
			continue
		var into := Vector3(was.x, 0, was.z).dot(d.normalized())
		if into < 3.5 or c.get("last", -1) == k and float(c.get("last_t", 0.0)) > room._clock:
			continue
		c["last"] = k
		c["last_t"] = room._clock + 0.5
		thrown_hits += 1
		if OS.has_environment("TALK"): print("CR ", i, " ", k, " ", into, " ", was, " hp ", o.get("hp"))
		var way := d.normalized()
		var at := p + way * float(c.wide)
		at.y = c.y + float(c.tall) * 0.5
		var mass: float = minf(float(c.kilos), 40.0)
		room.moves._shove(o, way, mass * into * 1.1, at)
		if o.has("tip_v"):
			o.tip_v += Vector2(way.x, way.z) * into * 0.5
		hurt(k, minf(mass * into * 0.32, 130.0), way, at)
		trip(k, Vector2(way.x, way.z))
		hurt(i, mass * into * 0.14 if c.has("hp") else 40.0 if into > 6.0 else 0.0, -way, at, false)
		# It keeps little of its speed and bounces up.
		var now: Vector3 = room.sim.body_velocity(c.body)
		room.sim.kick_body(c.body, was * 0.15 - way * into * 0.12 - Vector3(now.x, 0, now.z))
		c["up"] = 2.6 if c.has("small") else float(c.get("up", 0.0))
		c.y = maxf(c.y, 0.01)
		_thud(at, way, into)
		return
	# A wall, or a post, took its speed.
	var lost := quick - Vector2(v.x, v.z).length()
	if lost > 4.0 and float(c.get("wall_t", 0.0)) < room._clock:
		c["wall_t"] = room._clock + 0.3
		var way := Vector3(was.x, 0, was.z).normalized()
		_thud(p + way * float(c.wide), way, lost)
		if c.has("small"):
			room.sim.kick_body(c.body, -way * lost * 0.3)
			pop(c, 1.8)
		hurt(i, lost * 3.0, -way, p, false)

func _thud(at: Vector3, way: Vector3, hard: float) -> void:
	var bang: Node3D = room.moves.bang
	bang.sparks(at, -way, clampf(hard / 9.0, 0.4, 1.8))
	bang.dust(at, 0.35, 6)
	room._knock = maxf(room._knock, clampf(hard / 9.0, 0.4, 1.4))
	room.snd.once("bite", lerpf(-9.0, 0.0, clampf(hard / 14.0, 0, 1)), 0.6)
	if hard > 9.0:
		room.snd.once("boom", -14.0, 1.8)

# Height of what is in the air. main.gd asks for each of them in turn.
func height(c: Dictionary, delta: float) -> void:
	c.up -= 14.0 * delta
	c.y += c.up * delta
	if c.y <= 0.0 and c.up < 0.0:
		c.y = 0.0
		var hard: float = -c.up
		if hard > 1.6:
			c.up = hard * (0.34 if c.has("small") else 0.18)
			room.snd.once("step_1", clampf(hard * 2.0 - 16.0, -16.0, -4.0), 0.5 if c.kilos > 30.0 else 0.8)
			if hard > 4.0:
				room.moves.bang.dust(c.node.position, 0.35, 6)
		else:
			c.erase("up")

# A small thing rolls or tumbles the way it goes.
func turn(c: Dictionary, delta: float) -> void:
	var v: Vector3 = room.sim.body_velocity(c.body)
	v.y = 0.0
	var air: bool = c.has("up") and c.y > 0.02
	var axis := Vector3.UP.cross(v)
	var q: Basis = c.q
	if c.small == "ball" or air:
		if axis.length() > 0.05:
			q = Basis(axis.normalized(), v.length() / float(c.stand) * delta * (1.0 if c.small == "ball" else 0.45)) * q
	else:
		# On the floor it settles on its base.
		q = Basis(q.get_rotation_quaternion().slerp(Basis(Vector3.UP, q.get_euler().y).get_rotation_quaternion(), 1.0 - exp(-delta * 9.0)))
	c.q = q.orthonormalized()
	c.node.basis = c.q

func _fall(delta: float) -> void:
	var keep: Array = []
	for b in _bits:
		b.t -= delta
		if b.t <= 0.0:
			b.n.queue_free()
			continue
		b.v.y -= 14.0 * delta
		var p: Vector3 = b.n.position + b.v * delta
		var over: bool = room.PIT.has_point(Vector2(p.x, p.z))
		if p.y < b.r and not over:
			p.y = b.r
			b.v = Vector3(b.v.x * 0.6, absf(b.v.y) * 0.3 if b.v.y < -1.0 else 0.0, b.v.z * 0.6)
			b.w *= 0.55
		p.x = clampf(p.x, -11.9, 11.9)
		p.z = clampf(p.z, -7.9, 7.9)
		b.n.position = p
		if b.w.length() > 0.05:
			b.n.basis = Basis(b.w.normalized(), b.w.length() * delta) * b.n.basis
		if b.t < 0.5:
			b.n.basis = b.n.basis.scaled(Vector3.ONE * (1.0 - delta * 4.0))
		keep.append(b)
	_bits = keep
