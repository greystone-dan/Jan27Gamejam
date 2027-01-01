extends Node3D
# Rope sandbox: plain shapes, one room, every cable idea in it. Not part of the game's build.
const Cable := preload("res://cable.gd")
const Line := preload("res://line.gd")
const Hud := preload("res://hud.gd")

const HALF := Vector2(22, 14)
const BASE := Vector2(0, 12.5)
const START := Vector2(0, 9.0)
const TOOLS := ["HOOK", "LASSO", "BLADE"]

# Numbers you can change on screen: name, value, step, lowest, highest.
var tune := {
	"cable": ["Cable length (m)", 60.0, 5.0, 10.0, 120.0],
	"reach": ["Throw reach (m)", 8.0, 1.0, 3.0, 14.0],
	"points": ["Line points", 20.0, 4.0, 8.0, 48.0],
	"turns": ["Line stiffness", 8.0, 2.0, 2.0, 24.0],
	"gravity": ["Line gravity", 17.0, 3.0, 5.0, 38.0],
	"assist": ["Aim help (m)", 1.5, 0.5, 0.0, 4.0],
	"speed": ["Walk speed", 6.0, 1.0, 3.0, 12.0],
}

var cable := Cable.new()
var line := Line.new()
var hud: Control

var solids: Array[Rect2] = []
var tops: Array[float] = []
var pits: Array[Rect2] = []
var posts: Array = []
var dummies: Array = []
var rings: Array[Vector2] = []
var block := {}
var plate := Vector2(13, 6)
var pulley := {}
var door := {}

var pos := START
var face := Vector2(0, -1)
var robot: Node3D
var camera: Camera3D

var tool := 0
# stowed, held, flying, stuck, loose, strike, lash
var state := "stowed"
var clock := 0.0
var length := 2.0
var head := Vector3.ZERO
var head_vel := Vector3.ZERO
var flight := 0.0
var aim_point := Vector2.ZERO
var grip := {}
var loop_r := 0.6
var swing_hit: Array = []
var snare := false

var reel := false
# Set when reeling finishes a catch, so the same press does not then haul you home.
var reel_spent := false
var locked := false
var lock_len := 0.0
var wave := -1.0
var zipping := false

var _cable_mesh: MultiMesh
var _line_mesh: MultiMesh
var _loop_mesh: MultiMesh
var _mats := {}
var _crosses: Array[Node3D] = []
var _door_node: Node3D
var _block_node: Node3D
var _plate_node: MeshInstance3D
var _aim_node: Node3D
var _signs := {}

# ---------------- building the room ----------------

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.1, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.68, 0.75)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.7
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 50
	add_child(camera)

	_box(self, Vector3(HALF.x * 2, 0.2, HALF.y * 2), Color(0.24, 0.25, 0.27), Vector3(0, -0.1, 0))
	for x in range(-20, 21, 4):
		_box(self, Vector3(0.04, 0.01, HALF.y * 2), Color(0.3, 0.31, 0.34), Vector3(x, 0.005, 0))
	for z in range(-12, 13, 4):
		_box(self, Vector3(HALF.x * 2, 0.01, 0.04), Color(0.3, 0.31, 0.34), Vector3(0, 0.005, z))

	_cable_mesh = _many(0.07, Color(0.04, 0.04, 0.05), 400)
	_line_mesh = _many(0.055, Color(1.0, 0.72, 0.15), 80)
	_loop_mesh = _many(0.055, Color(1.0, 0.72, 0.15), 24)

	_tube(self, 0.7, 0.4, Color(0.9, 0.55, 0.1), _at(BASE, 0.2))
	_label("BASE", _at(BASE, 1.1))

	# Posts to wrap in order, A then B then C.
	for i in 3:
		var at: Vector2 = [Vector2(-7, 5), Vector2(-14, 1), Vector2(-8, -3)][i]
		var n := _tube(self, 0.35, 1.8, Color(0.5, 0.52, 0.56), _at(at, 0.9))
		_solid(Rect2(at - Vector2(0.35, 0.35), Vector2(0.7, 0.7)), 1.8)
		posts.append({"p": at, "n": n, "id": "ABC"[i]})
		_label("ABC"[i], _at(at, 2.4))
	_signs.posts = _label("Wrap posts A, B, C", _at(Vector2(-11, 7.5), 0.6))

	# Walls to snag on.
	_wall(Rect2(-3, 1.5, 6, 0.7), 1.1)
	_wall(Rect2(-20, -3.5, 4, 0.7), 2.4)
	_wall(Rect2(6, -2, 0.7, 5), 2.4)

	# A pit with a hook ring over it.
	pits.append(Rect2(-22, -10.5, 13, 2.5))
	_box(self, Vector3(13, 0.03, 2.5), Color(0.01, 0.01, 0.015), Vector3(-15.5, 0.02, -9.25))
	for p in [Vector2(-15.5, -12.0), Vector2(0, -6), Vector2(10, 10)]:
		rings.append(p)
		_tube(self, 0.07, 1.5, Color(0.6, 0.62, 0.66), _at(p, 0.75))
		var t := TorusMesh.new()
		t.inner_radius = 0.22
		t.outer_radius = 0.34
		_mesh(self, t, Color(0.2, 0.75, 1.0), _at(p, 1.6)).rotation.x = PI / 2
	_label("Hook across the pit", _at(Vector2(-15.5, -12.0), 2.6))

	# A battery to drag onto a plate.
	var at := Vector2(13, 1)
	block = {"p": at, "i": _solid(Rect2(at - Vector2(0.75, 0.75), Vector2(1.5, 1.5)), 1.0)}
	_block_node = _box(self, Vector3(1.5, 1.0, 1.5), Color(0.75, 0.5, 0.15), _at(at, 0.5))
	_plate_node = _box(self, Vector3(2.2, 0.06, 2.2), Color(0.5, 0.15, 0.1), _at(plate, 0.03))
	_signs.plate = _label("Drag the battery here", _at(plate, 1.6))

	# A pulley post that lifts a door into a closed corner.
	var pp := Vector2(9, -5)
	_wall(Rect2(13, -14, 0.7, 5), 2.4)
	_wall(Rect2(18, -9, 4, 0.7), 2.4)
	door = {"rect": Rect2(13, -9, 5, 0.7), "lift": 0.0, "from": -1.0, "shut": true}
	door.i = _solid(door.rect, 2.4)
	_door_node = _box(self, Vector3(5, 2.4, 0.7), Color(0.65, 0.2, 0.15), _at(door.rect.get_center(), 1.2))
	pulley = {"p": pp}
	_solid(Rect2(pp - Vector2(0.4, 0.4), Vector2(0.8, 0.8)), 1.4)
	_tube(self, 0.4, 1.4, Color(0.3, 0.6, 0.35), _at(pp, 0.7))
	_signs.door = _label("Pulley: loop the cable round, then walk away", _at(pp, 2.3))
	_label("Goal", _at(Vector2(18, -12), 1.0))

	# Dummies. The big one is too heavy to pull.
	for d in [[Vector2(3, -3), 0.45, false], [Vector2(-2, -9), 0.45, false], [Vector2(4, -10), 0.45, false], [Vector2(15, 11), 0.45, true], [Vector2(-14, 9), 0.75, false]]:
		var n := Node3D.new()
		add_child(n)
		var body := _tube(n, d[1], 1.3, Color(0.75, 0.3, 0.3), Vector3(0, 0.65, 0))
		_box(n, Vector3(0.15, 0.15, 0.15), Color.WHITE, Vector3(0, 1.4, 0))
		var tie := TorusMesh.new()
		tie.inner_radius = d[1] + 0.02
		tie.outer_radius = d[1] + 0.16
		var wrap := _mesh(n, tie, Color(1.0, 0.72, 0.15), Vector3(0, 0.75, 0))
		dummies.append({"p": d[0], "home": d[0], "r": d[1], "walks": d[2], "heavy": d[1] > 0.6, "n": n, "body": body, "wrap": wrap, "stun": 0.0, "tied": 0.0, "push": Vector2.ZERO, "angle": 0.0, "was": null})

	robot = Node3D.new()
	add_child(robot)
	_tube(robot, 0.4, 0.9, Color(0.75, 0.8, 0.85), Vector3(0, 0.6, 0))
	_box(robot, Vector3(0.55, 0.55, 0.25), Color(0.25, 0.3, 0.35), Vector3(0, 0.8, 0.45))
	_box(robot, Vector3(0.18, 0.14, 0.2), Color(0.3, 1.0, 0.8), Vector3(0, 0.95, -0.38))

	_aim_node = Node3D.new()
	add_child(_aim_node)
	var mark := TorusMesh.new()
	mark.inner_radius = 0.25
	mark.outer_radius = 0.33
	_mesh(_aim_node, mark, Color(1, 1, 1), Vector3(0, 0.08, 0))

	cable.solids = solids
	cable.socket = BASE
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	reset()

func reset() -> void:
	pos = START
	cable.reset(START)
	state = "stowed"
	grip = {}
	locked = false
	wave = -1.0
	zipping = false
	door.lift = 0.0
	door.from = -1.0
	_shut(true)
	_move_block(Vector2(13, 1) - block.p)
	for d in dummies:
		d.p = d.home
		d.stun = 0.0
		d.tied = 0.0
		d.angle = 0.0
		d.was = null
		d.push = Vector2.ZERO

func _mat(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		_mats[c] = m
	return _mats[c]

func _mesh(parent: Node, mesh: Mesh, c: Color, at: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = _mat(c)
	n.position = at
	parent.add_child(n)
	return n

func _box(parent: Node, size: Vector3, c: Color, at: Vector3) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mesh(parent, m, c, at)

func _tube(parent: Node, r: float, h: float, c: Color, at: Vector3) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 16
	return _mesh(parent, m, c, at)

func _many(r: float, c: Color, count: int) -> MultiMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = 1.0
	m.radial_segments = 7
	m.rings = 1
	m.material = _mat(c)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = count
	mm.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 15, 80))
	add_child(n)
	return mm

func _label(text: String, at: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = at
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 64
	l.pixel_size = 0.008
	l.outline_size = 16
	l.no_depth_test = true
	add_child(l)
	return l

func _solid(r: Rect2, top: float) -> int:
	solids.append(r)
	tops.append(top)
	return solids.size() - 1

func _wall(r: Rect2, top: float) -> void:
	_solid(r, top)
	_box(self, Vector3(r.size.x, top, r.size.y), Color(0.45, 0.47, 0.5), _at(r.get_center(), top / 2.0))

func _at(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

# ---------------- what the buttons do ----------------

func pick(i: int) -> void:
	tool = i
	stow()

func stow() -> void:
	state = "stowed"
	grip = {}
	zipping = false

func lock() -> void:
	locked = not locked
	lock_len = cable.used()

func shake() -> void:
	if state == "stuck" and grip.get("kind") == "dummy":
		# Slam what you are holding.
		var d: Dictionary = grip.d
		d.stun = 2.0
		if not d.heavy:
			d.push = (d.p - pos).orthogonal().normalized() * 14.0
	elif cable.used() > 1.0:
		wave = 0.0

func press() -> void:
	if state == "stuck" or state == "loose":
		stow()
		return
	if state != "stowed":
		return
	state = "held"
	clock = 0.0
	length = 1.6
	line.count = int(tune.points[1])
	line.lay(_hand())

func release() -> void:
	if state != "held":
		return
	if tool == 2:
		snare = reel
		state = "strike" if clock < 0.35 else "lash"
		clock = 0.0
		swing_hit = []
		return
	# Throw at the aim point, or at whatever is close to it.
	var reach: float = tune.reach[1]
	var to := (aim_point - pos).limit_length(reach)
	var target := pos + to
	var best: float = tune.assist[1]
	var y := 0.1
	for c in _targets():
		var off: float = c.p.distance_to(target)
		if off < best and c.p.distance_to(pos) <= reach:
			best = off
			aim_point = c.p
			y = c.y
	if best < float(tune.assist[1]):
		target = aim_point
	var from := _hand()
	var flat := target - Vector2(from.x, from.z)
	flight = clampf(flat.length() / 16.0, 0.22, 0.65)
	head = from
	head_vel = Vector3(flat.x / flight, (y - from.y) / flight + 0.5 * 20.0 * flight, flat.y / flight)
	length = reach
	state = "flying"
	clock = 0.0

# Things worth throwing at.
func _targets() -> Array:
	var found: Array = []
	for r in rings:
		found.append({"kind": "ring", "p": r, "y": 1.6, "r": 0.34})
	for d in dummies:
		found.append({"kind": "dummy", "p": d.p, "y": 0.9, "r": d.r, "d": d})
	found.append({"kind": "block", "p": block.p, "y": 0.9, "r": 1.0})
	if tool == 1:
		for p in posts:
			found.append({"kind": "ring", "p": p.p, "y": 1.2, "r": 0.4})
	return found

# ---------------- every frame ----------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	clock += delta
	line.turns = int(tune.turns[1])
	line.gravity = tune.gravity[1]
	aim_point = hud.aim_at(pos, face)
	if aim_point.distance_to(pos) > 0.2:
		face = (aim_point - pos).normalized()
	reel = hud.reeling()
	if not reel:
		reel_spent = false
	_walk(delta)
	_tool(delta)
	_dummies(delta)
	_puzzles(delta)
	_draw_all(delta)

# How much cable the working end has taken from the cable.
func in_hand() -> float:
	if state == "stowed":
		return 0.0
	return length

func limit() -> float:
	var most := maxf(2.0, float(tune.cable[1]) - in_hand())
	return minf(most, lock_len) if locked else most

func _walk(delta: float) -> void:
	var move: Vector2 = hud.move()
	var next := pos + move * float(tune.speed[1]) * delta
	zipping = false
	if reel and state == "stuck" and grip.kind in ["ring", "heavy"]:
		# Winch yourself to it, over pits too.
		zipping = true
		next = pos.move_toward(grip.p, 13.0 * delta)
		if next.distance_to(grip.p) < 1.2:
			stow()
			reel_spent = true
			zipping = false
	elif reel and not reel_spent and state == "stowed" and not _drag_by_cable(delta) and cable.used() > 0.6:
		# Reel yourself back along the cable.
		var to := cable.last()
		if pos.distance_to(to) < 0.6:
			var p := cable.path()
			to = p[maxi(0, p.size() - 3)]
		next = pos.move_toward(to, 9.0 * delta)
		if locked:
			lock_len = minf(lock_len, cable.used())
	next = _resolve(next, 0.4, not zipping)
	cable.follow(next)
	# The end of the cable.
	var over := cable.used() - limit()
	if over > 0.0 and not zipping:
		var back := cable.last() - next
		next = _resolve(next + back.normalized() * minf(over, back.length()), 0.4, true)
		cable.follow(next)
	pos = next

# Push a circle out of walls (and pits).
func _resolve(p: Vector2, r: float, mind_pits: bool) -> Vector2:
	var all: Array[Rect2] = []
	for i in solids.size():
		if not (i == door.i and not door.shut):
			all.append(solids[i])
	if mind_pits:
		all.append_array(pits)
	for turn in 2:
		for w in all:
			var near := p.clamp(w.position, w.end)
			var d := p - near
			if d.length() >= r:
				continue
			if d.length() > 0.001:
				p = near + d.normalized() * r
			else:
				var gaps := [p.x - w.position.x, w.end.x - p.x, p.y - w.position.y, w.end.y - p.y]
				match gaps.find(gaps.min()):
					0: p.x = w.position.x - r
					1: p.x = w.end.x + r
					2: p.y = w.position.y - r
					3: p.y = w.end.y + r
	return p.clamp(-HALF + Vector2(r, r), HALF - Vector2(r, r))

# With the cable looped round the battery, reeling drags it instead of you.
func _drag_by_cable(delta: float) -> bool:
	var g: Rect2 = solids[block.i].grow(Cable.GAP + 0.02)
	var p := cable.path()
	var pull := Vector2.ZERO
	for i in range(1, p.size() - 1):
		if g.has_point(p[i]):
			pull += (p[i - 1] - p[i]).normalized() + (p[i + 1] - p[i]).normalized()
	if pull.length() < 0.05:
		return false
	_move_block(pull.normalized() * 2.5 * delta)
	return true

func _move_block(by: Vector2) -> void:
	var old: Rect2 = solids[block.i]
	var next := Rect2(old.position + by, old.size)
	for i in solids.size():
		if i != block.i and solids[i].intersects(next):
			return
	var c: Vector2 = next.get_center()
	if by.length() < 3.0 and (next.grow(0.4).has_point(pos) or absf(c.x) > HALF.x - 1 or absf(c.y) > HALF.y - 1):
		return
	# Bends that sit on the battery move with it.
	var g := old.grow(Cable.GAP + 0.02)
	for i in cable.corners.size():
		if g.has_point(cable.corners[i]):
			cable.corners[i] += by
	solids[block.i] = next
	block.p = c
	_block_node.position = _at(c, 0.5)

func _hand() -> Vector3:
	var side := Vector2(-face.y, face.x) * 0.45
	return _at(pos + side, 1.7 if state == "held" and tool != 2 else 1.0)

func _shut_solids() -> Array:
	var r: Array[Rect2] = []
	var t: Array[float] = []
	for i in solids.size():
		if not (i == door.i and not door.shut):
			r.append(solids[i])
			t.append(tops[i])
	return [r, t]

func _tool(delta: float) -> void:
	if state == "stowed":
		return
	var hand := _hand()
	var s := _shut_solids()
	match state:
		"held":
			if tool == 2:
				return
			# Whirl it over your head. The lasso loop opens the longer you hold.
			length = 1.2
			loop_r = clampf(0.5 + clock * 0.8, 0.5, 1.6)
			var a := clock * 11.0
			var at := hand + Vector3(cos(a), 0.2, sin(a)) * 1.1
			line.step(delta, hand, length, at, s[0], s[1])
		"flying":
			flight -= delta
			head_vel.y -= 20.0 * delta
			var next := head + head_vel * delta
			if Vector2(next.x - hand.x, next.z - hand.z).length() > tune.reach[1]:
				head_vel.x = 0.0
				head_vel.z = 0.0
				next = Vector3(head.x, next.y, head.z)
			# Walls stop the head.
			var flat := Vector2(next.x, next.z)
			for i in s[0].size():
				if next.y < s[1][i] and s[0][i].has_point(flat) and not (solids[block.i] == s[0][i]):
					head_vel = Vector3(0, minf(0.0, head_vel.y), 0)
					next = Vector3(head.x, next.y, head.z)
					break
			head = next
			line.step(delta, hand, maxf(1.2, minf(length, hand.distance_to(head) * 1.08)), head, s[0], s[1])
			if tool == 0:
				_try_hook()
			# The loop closes where it was aimed, not where it would fall to.
			if state == "flying" and tool == 1 and (flight <= 0.0 or head.y <= 0.15):
				_try_lasso()
			if state == "flying" and (head.y <= 0.15 or flight < -0.35 or (tool == 1 and flight <= 0.0)):
				head.y = maxf(head.y, 0.1)
				if state == "flying":
					state = "loose"
					length = clampf(hand.distance_to(head) * 1.1, 1.2, tune.reach[1])
		"loose":
			head.y = move_toward(head.y, 0.1, 6.0 * delta)
			line.step(delta, hand, length, head, s[0], s[1])
			if reel:
				head = head.move_toward(hand, 14.0 * delta)
				length = hand.distance_to(head)
				if length < 1.2:
					stow()
					reel_spent = true
		"stuck":
			_hold(delta, hand, s)
		"strike", "lash":
			_swing(delta, hand)

func _try_hook() -> void:
	for c in _targets():
		if Vector2(head.x, head.z).distance_to(c.p) < c.r + 0.35 and head.y < 2.4:
			_bite(c)
			return

func _try_lasso() -> void:
	var at := Vector2(head.x, head.z)
	var best := {}
	var near := loop_r
	for c in _targets():
		if at.distance_to(c.p) < near:
			near = at.distance_to(c.p)
			best = c
	if not best.is_empty():
		_bite(best)

func _bite(c: Dictionary) -> void:
	grip = c.duplicate()
	if grip.kind == "dummy" and grip.d.heavy:
		grip.kind = "heavy"
	state = "stuck"
	clock = 0.0
	length = clampf(pos.distance_to(c.p) + 0.5, 1.2, float(tune.reach[1]) + 0.5)

func _hold(delta: float, hand: Vector3, s: Array) -> void:
	if grip.has("d"):
		grip.p = grip.d.p
	elif grip.kind == "block":
		grip.p = block.p
	var far := pos.distance_to(grip.p)
	if grip.kind == "dummy":
		var d: Dictionary = grip.d
		if reel:
			length = maxf(1.2, length - 7.0 * delta)
		# It cannot get further from you than the line.
		if far > length:
			d.p = _resolve(d.p.move_toward(pos, far - length), d.r, true)
		d.stun = maxf(d.stun, 0.1)
		if reel and far < 1.4:
			d.stun = 2.0
			stow()
			reel_spent = true
			return
	elif grip.kind == "block":
		if reel and far > 1.9:
			_move_block((pos - block.p).normalized() * 3.0 * delta)
		length = maxf(1.2, pos.distance_to(block.p))
	else:
		# Rings, posts and the heavy dummy do not budge: they hold you.
		if far > length and not reel:
			pos = _resolve(pos.move_toward(grip.p, far - length), 0.4, true)
			cable.follow(pos)
	if far > float(tune.reach[1]) + 2.0:
		stow()
		return
	head = _at(grip.p, grip.y)
	loop_r = lerpf(loop_r, grip.r + 0.1, minf(1.0, delta * 14.0))
	line.step(delta, hand, maxf(length, hand.distance_to(head)), head, s[0], s[1])

# The loop used as a sword, or paid out as a whip.
func _swing(delta: float, hand: Vector3) -> void:
	var lash := state == "lash"
	var time := 0.28 if lash else 0.2
	var k := clampf(clock / time, 0.0, 1.0)
	var reach := 5.0 if lash else 2.3
	var turn := 0.0 if lash else lerpf(-1.25, 1.25, k)
	var far := reach * (sin(k * PI) * 0.8 + 0.2 if lash else 1.0)
	var tip := pos + face.rotated(turn) * far
	length = far
	head = _at(tip, 0.9)
	for d in dummies:
		if d in swing_hit:
			continue
		var at := Geometry2D.get_closest_point_to_segment(d.p, pos, tip)
		if at.distance_to(d.p) < d.r + 0.25:
			swing_hit.append(d)
			d.stun = 1.2
			if snare and not d.heavy:
				_bite({"kind": "dummy", "p": d.p, "y": 0.9, "r": d.r, "d": d})
				line.lay(hand)
				return
			d.push = (d.p - pos).normalized() * (3.0 if d.heavy else 11.0)
	if clock > time:
		stow()

func _dummies(delta: float) -> void:
	for d in dummies:
		d.stun = maxf(0.0, d.stun - delta)
		d.tied = maxf(0.0, d.tied - delta)
		if d.walks and d.stun <= 0.0 and d.tied <= 0.0:
			var aim: Vector2 = d.home + Vector2(sin(Time.get_ticks_msec() * 0.0007) * 5.0, 0)
			d.p = d.p.move_toward(aim, 2.0 * delta)
		if d.push.length() > 0.1:
			d.p = _resolve(d.p + d.push * delta, d.r, true)
			d.push = d.push.move_toward(Vector2.ZERO, 30.0 * delta)
		# Run a full circle round one, trailing the cable, and it is tied.
		var from: Vector2 = pos - d.p
		if from.length() < 4.0 and d.tied <= 0.0:
			if d.was != null:
				d.angle += angle_difference(d.was, from.angle())
			d.was = from.angle()
			if absf(d.angle) >= TAU * 0.98:
				d.tied = 5.0
				d.angle = 0.0
		else:
			d.angle = 0.0
			d.was = null
		# A locked or tight cable trips whatever touches it.
		if (locked or float(tune.cable[1]) - cable.used() < 0.3) and d.stun <= 0.0:
			var p := cable.path()
			for i in p.size() - 1:
				var at := Geometry2D.get_closest_point_to_segment(d.p, p[i], p[i + 1])
				if at.distance_to(d.p) < d.r + 0.1 and at.distance_to(pos) > 0.9:
					d.stun = 1.5
		d.n.position = _at(d.p, 0)
		d.wrap.visible = d.tied > 0.0
		d.body.rotation.z = 0.35 if d.stun > 0.0 else 0.0
		d.body.material_override = _mat(Color(1.0, 0.85, 0.4) if d.stun > 0.0 else (Color(0.55, 0.22, 0.22) if d.heavy else Color(0.75, 0.3, 0.3)))
	if wave >= 0.0:
		wave += delta * 26.0
		var at := cable.point_back(wave)
		for d in dummies:
			if d.stun <= 0.0 and wave > 1.0 and d.p.distance_to(at) < d.r + 1.0:
				d.stun = 1.2
				d.push = (d.p - at).normalized() * (2.0 if d.heavy else 9.0)
		if wave > cable.used():
			wave = -1.0

func _on_rect(r: Rect2) -> bool:
	var g := r.grow(Cable.GAP + 0.02)
	for c in cable.corners:
		if g.has_point(c):
			return true
	return false

func _shut(yes: bool) -> void:
	door.shut = yes
	var r: Rect2 = door.rect
	solids[door.i] = r if yes else Rect2(100, 100, 0.1, 0.1)

func _puzzles(_delta: float) -> void:
	# Posts: which order does the cable go round them?
	var order := ""
	for c in cable.corners:
		for p in posts:
			if Rect2(p.p - Vector2(0.35, 0.35), Vector2(0.7, 0.7)).grow(Cable.GAP + 0.02).has_point(c) and not order.contains(p.id):
				order += p.id
	for p in posts:
		p.n.material_override = _mat(Color(0.2, 0.9, 0.6) if order.contains(p.id) else Color(0.5, 0.52, 0.56))
	_signs.posts.text = "Wrap posts A, B, C" if order == "" else ("A B C in order. Done!" if order == "ABC" else "Order so far: " + " ".join(order.split()))
	# Pulley: cable drawn out after it catches lifts the door, 1 m for every 2 m.
	if _on_rect(Rect2(pulley.p - Vector2(0.4, 0.4), Vector2(0.8, 0.8))):
		if door.from < 0.0:
			door.from = cable.used()
		door.lift = clampf((cable.used() - door.from) * 0.5, 0.0, 2.4)
	else:
		door.from = -1.0
		door.lift = move_toward(door.lift, 0.0, 0.05)
	var open: bool = door.lift > 1.6
	if open == door.shut and (open or not door.rect.grow(0.5).has_point(pos)):
		_shut(not open)
	_door_node.position.y = 1.2 + door.lift
	_signs.door.text = "Pulley: loop the cable round, then walk away" if door.from < 0.0 else "Door %d%%" % int(minf(1.0, door.lift / 1.6) * 100)
	var on: bool = block.p.distance_to(plate) < 1.1
	_plate_node.material_override = _mat(Color(0.15, 0.7, 0.45) if on else Color(0.5, 0.15, 0.1))
	_signs.plate.text = "Battery home. Done!" if on else "Drag the battery here"

# ---------------- drawing ----------------

func _piece(mm: MultiMesh, i: int, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var far := maxf(d.length(), 0.01)
	d /= far
	var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	mm.set_instance_transform(i, Transform3D(Basis(x, d * far * 1.08, -d.cross(x)), (a + b) * 0.5))

func _draw_all(delta: float) -> void:
	robot.position = _at(pos, 0)
	robot.rotation.y = atan2(-face.x, -face.y)
	# The cable: straight between bends, with a little droop when slack.
	var slack := clampf((limit() - cable.used()) / 8.0, 0.0, 1.0)
	var p := cable.path()
	var spots: Array[Vector3] = [_at(p[0], 0.3)]
	var total := cable.used()
	var along := 0.0
	for i in p.size() - 1:
		var span := p[i].distance_to(p[i + 1])
		var steps := maxi(1, int(ceilf(span / 0.4)))
		var side := (p[i + 1] - p[i]).normalized().orthogonal()
		for k in range(1, steps + 1):
			var t := float(k) / steps
			var s := along + span * t
			var bend := sin(s * 1.7) * 0.45 * slack * sin(t * PI)
			var back := total - s
			var hump := 0.0
			if wave >= 0.0:
				hump = exp(-pow((back - wave) / 1.0, 2.0))
			var at := p[i].lerp(p[i + 1], t) + side * (bend + hump * 0.9)
			var y := 0.08 + hump * 0.7 + maxf(0.0, 1.0 - back / 2.0) * 0.7
			if locked:
				y = maxf(y, 0.55)
			spots.append(_at(at, y))
		along += span
	var n := mini(spots.size() - 1, _cable_mesh.instance_count)
	for i in n:
		_piece(_cable_mesh, i, spots[i], spots[i + 1])
	_cable_mesh.visible_instance_count = n
	# The working end.
	var count := 0
	var loop_at := Vector3.ZERO
	var loop_size := 0.0
	if state in ["held", "flying", "loose", "stuck"] and tool != 2 or (state == "stuck" and tool == 2):
		count = line.pts.size() - 1
		for i in count:
			_piece(_line_mesh, i, line.pts[i], line.pts[i + 1])
		loop_at = line.pts[count]
		loop_size = loop_r if tool == 1 else (grip.r + 0.1 if tool == 2 else 0.16)
	elif tool == 2 and state != "stowed":
		# A long narrow loop: the blade.
		var hand := _hand()
		var tip := head
		if state == "held":
			tip = _at(pos + face.rotated(-1.25) * 2.2, 1.2)
		var side := (tip - hand).cross(Vector3.UP).normalized() * 0.2
		var mid := hand.lerp(tip, 0.6)
		var shape := [hand, mid + side, tip, mid - side, hand]
		for i in 4:
			_piece(_line_mesh, i, shape[i], shape[i + 1])
		count = 4
	_line_mesh.visible_instance_count = count
	if loop_size > 0.0:
		for i in 20:
			var a := i * TAU / 20.0
			var b := (i + 1) * TAU / 20.0
			_piece(_loop_mesh, i, loop_at + Vector3(cos(a), 0, sin(a)) * loop_size, loop_at + Vector3(cos(b), 0, sin(b)) * loop_size)
	_loop_mesh.visible_instance_count = 20 if loop_size > 0.0 else 0
	# Red marks where the cable crosses itself.
	var hits := cable.crossings()
	while _crosses.size() < hits.size():
		_crosses.append(_box(self, Vector3(0.4, 0.4, 0.4), Color(1.0, 0.1, 0.05), Vector3.ZERO))
	for i in _crosses.size():
		_crosses[i].visible = i < hits.size()
		if i < hits.size():
			_crosses[i].position = _at(hits[i], 0.25)
	_aim_node.position = _at(pos + (aim_point - pos).limit_length(tune.reach[1]), 0)
	# The camera follows. Held upright, a phone keeps the same width in view.
	var size := get_viewport().get_visible_rect().size
	camera.keep_aspect = Camera3D.KEEP_WIDTH if size.x < size.y else Camera3D.KEEP_HEIGHT
	var want := _at(pos, 0) + Vector3(0, 18, 11)
	camera.position = want if camera.position == Vector3.ZERO else camera.position.lerp(want, minf(1.0, delta * 6.0))
	camera.rotation = Vector3(-atan2(18.0, 11.0), 0, 0)
