extends Node3D
# Rope sandbox: plain shapes, one room, every cable idea in it. Not part of the game's build.
const Cable := preload("res://cable.gd")
const Tool := preload("res://tool.gd")
const Sfx := preload("res://sfx.gd")
const Hud := preload("res://hud.gd")

const HALF := Vector2(22, 14)
const BASE := Vector2(0, 12.5)
const START := Vector2(0, 9.0)
const TOOLS := ["HOOK", "LASSO", "CLUB"]

# Numbers you can change on screen: name, value, step, lowest, highest.
var tune := {
	"cable": ["Cable length (m)", 60.0, 5.0, 10.0, 120.0],
	"reach": ["Throw reach (m)", 8.0, 1.0, 3.0, 14.0],
	"points": ["Rope points", 28.0, 4.0, 12.0, 48.0],
	"steps": ["Physics steps", 10.0, 2.0, 4.0, 20.0],
	"assist": ["Aim help (m)", 1.5, 0.5, 0.0, 4.0],
	"speed": ["Walk speed", 6.0, 1.0, 3.0, 12.0],
}

var cable := Cable.new()
var hands := Tool.new()
var sfx: Node
var shake := 0.0
var freeze := 0.0 # a short stop when something heavy lands
var _club_mesh: MultiMesh
var _trail_mesh: MultiMesh
var _trail: Array[Vector3] = []
var _rings: Array = []
var _sparks: Array = []
var _arm: MultiMesh
var _camera_at := Vector3.ZERO
var zoom := 1.0 # under 1 brings the camera closer
var _wraps: Array = []
var _balls: Array[MeshInstance3D] = []
var _coil: Node3D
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
var aim_point := Vector2.ZERO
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
	_line_mesh = _many(0.055, Color(1.0, 0.72, 0.15), 200)
	_loop_mesh = _many(0.055, Color(1.0, 0.85, 0.35), 24)
	_arm = _many(0.1, Color(0.6, 0.65, 0.72), 2)
	_club_mesh = _many(0.12, Color(1.0, 0.6, 0.1), 40)
	_trail_mesh = _many(0.04, Color(1.0, 0.95, 0.75), 10)
	sfx = Sfx.new()
	add_child(sfx)
	hands.game = self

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

	_coil = Node3D.new()
	add_child(_coil)
	for i in 3:
		var t := TorusMesh.new()
		t.inner_radius = 0.24 + i * 0.03
		t.outer_radius = 0.31 + i * 0.03
		_mesh(_coil, t, Color(1.0, 0.72, 0.15), Vector3(0, -i * 0.05, 0)).rotation.x = 0.5
	var ball := SphereMesh.new()
	ball.radius = 0.16
	ball.height = 0.32
	for i in 6:
		_balls.append(_mesh(self, ball, Color(0.85, 0.87, 0.9), Vector3.ZERO))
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
	hands.stow()
	locked = false
	wave = -1.0
	zipping = false
	door.lift = 0.0
	door.from = -1.0
	_shut(true)
	move_block(Vector2(13, 1) - block.p)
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
	hands.stow()

func lock() -> void:
	locked = not locked
	lock_len = cable.used()

func jolt() -> void:
	sfx.play("twang", -6.0, 0.7)
	if hands.state == "stuck" and hands.grip.get("kind") == "dummy":
		# Slam what you are holding.
		var d: Dictionary = hands.grip.d
		d.stun = 2.0
		if not d.heavy:
			d.push = (d.p - pos).orthogonal().normalized() * 14.0
	elif cable.used() > 1.0:
		wave = 0.0

# How far a throw can go. The line is a loop, out and back, so each metre takes two of cable.
func throw_reach() -> float:
	var slack := maxf(0.0, float(tune.cable[1]) - cable.used())
	return minf(tune.reach[1], slack / 2.0)

func press() -> void:
	hands.press()

func release() -> void:
	hands.release()

# Things worth throwing at.
func targets() -> Array:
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
	if freeze > 0.0:
		freeze -= delta
		delta *= 0.08
	aim_point = hud.aim_at(pos, face)
	if aim_point.distance_to(pos) > 0.2:
		face = (aim_point - pos).normalized()
	reel = hud.reeling()
	if not reel:
		reel_spent = false
	_walk(delta)
	hands.process(delta)
	_dummies(delta)
	_puzzles(delta)
	_effects(delta)
	_draw_all(delta)

# How much cable the working end has taken from the cable.
func in_hand() -> float:
	return hands.length * (2.0 if hands.looped else 1.0)

func limit() -> float:
	var most := maxf(2.0, float(tune.cable[1]) - in_hand())
	return minf(most, lock_len) if locked else most

func _walk(delta: float) -> void:
	var move: Vector2 = hud.move()
	var next := pos + move * float(tune.speed[1]) * delta
	# A raised club is heavy.
	if tool == 2 and hands.state in ["held", "slam"]:
		next = pos + (next - pos) * 0.5
	zipping = false
	if reel and hands.state == "stuck" and hands.grip.kind in ["ring", "heavy"]:
		# Winch yourself to it, over pits too.
		zipping = true
		next = pos.move_toward(hands.grip.p, 13.0 * delta)
		if next.distance_to(hands.grip.p) < 1.2:
			hands.stow()
			reel_spent = true
			zipping = false
	elif reel and tool != 2 and not reel_spent and hands.state == "stowed" and not _drag_by_cable(delta) and cable.used() > 0.6:
		# Reel yourself back along the cable.
		var to := cable.last()
		if pos.distance_to(to) < 0.6:
			var p := cable.path()
			to = p[maxi(0, p.size() - 3)]
		next = pos.move_toward(to, 9.0 * delta)
		if locked:
			lock_len = minf(lock_len, cable.used())
	next = resolve(next, 0.4, not zipping)
	cable.follow(next)
	# The end of the cable.
	var over := cable.used() - limit()
	if over > 0.0 and not zipping:
		var back := cable.last() - next
		next = resolve(next + back.normalized() * minf(over, back.length()), 0.4, true)
		cable.follow(next)
	pos = next

# Push a circle out of walls (and pits).
func resolve(p: Vector2, r: float, mind_pits: bool) -> Vector2:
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
	move_block(pull.normalized() * 2.5 * delta)
	return true

func move_block(by: Vector2) -> void:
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

# What the rope can rest on.
func boxes() -> Array:
	var found: Array = []
	for i in solids.size():
		if not (i == door.i and not door.shut):
			found.append([solids[i], tops[i]])
	return found

# Round things. Whatever the loop is cinched on is left out.
func rounds(held: Variant) -> Array:
	var found: Array = []
	for d in dummies:
		if held == null or not is_same(d, held):
			found.append([d.p, d.r, 1.3])
	return found

# A dummy moving fast knocks over the ones it hits.
func knock(mover: Dictionary, v: Vector2) -> void:
	if v.length() < 6.0:
		return
	for d in dummies:
		if is_same(d, mover) or d.p.distance_to(mover.p) > d.r + mover.r + 0.1 or d.stun > 0.0:
			continue
		d.stun = 1.5
		d.push = (d.p - mover.p).normalized() * minf(14.0, v.length() * (0.25 if d.heavy else 0.8))
		sfx.play("thud", -3.0, 0.8)
		burst(_at(d.p, 0.9))
		shake = maxf(shake, 0.35)

# Wrapped up by a bolas.
func tie(d: Dictionary) -> void:
	d.tied = 5.0
	d.stun = 1.0
	_wraps.append({"d": d, "t": 0.0})
	sfx.play("clank", -8.0, 1.4)
	sfx.play("whoosh", -6.0, 1.8)
	burst(_at(d.p, 0.9))
	shake = maxf(shake, 0.25)

# A shock ring where something slams into the floor.
func ring(at: Vector2) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.85
	t.outer_radius = 1.0
	var n := _mesh(self, t, Color(1.0, 0.85, 0.5), _at(at, 0.06))
	_rings.append({"n": n, "t": 0.0})

func burst(at: Vector3) -> void:
	for i in 10:
		var n := _box(self, Vector3(0.09, 0.09, 0.09), Color(1.0, 0.85, 0.3), at)
		_sparks.append({"n": n, "v": Vector3(randf_range(-4, 4), randf_range(1, 6), randf_range(-4, 4)), "t": randf_range(0.2, 0.45)})

func _effects(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 1.6)
	for r in _rings.duplicate():
		r.t += delta
		var k: float = r.t / 0.28
		r.n.scale = Vector3(0.3 + k * 1.5, maxf(0.05, 1.0 - k), 0.3 + k * 1.5)
		if k >= 1.0:
			r.n.queue_free()
			_rings.erase(r)
	for s in _sparks.duplicate():
		s.t -= delta
		s.v.y -= 20.0 * delta
		s.n.position += s.v * delta
		if s.t <= 0.0:
			s.n.queue_free()
			_sparks.erase(s)

func _dummies(delta: float) -> void:
	for d in dummies:
		d.stun = maxf(0.0, d.stun - delta)
		d.tied = maxf(0.0, d.tied - delta)
		if d.walks and d.stun <= 0.0 and d.tied <= 0.0:
			var aim: Vector2 = d.home + Vector2(sin(Time.get_ticks_msec() * 0.0007) * 5.0, 0)
			d.p = d.p.move_toward(aim, 2.0 * delta)
		if d.push.length() > 0.1:
			d.p = resolve(d.p + d.push * delta, d.r, true)
			knock(d, d.push)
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
	_draw_hands()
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
	var want := _at(pos, 0) + Vector3(0, 15, 9.5) * zoom
	_camera_at = want if _camera_at == Vector3.ZERO else _camera_at.lerp(want, minf(1.0, delta * 6.0))
	camera.position = _camera_at + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * shake * 1.4
	camera.rotation = Vector3(-atan2(15.0, 9.5), 0, 0)

# The arm, the coil of spare cable, the line and the loop or club on its end.
func _draw_hands() -> void:
	var state: String = hands.state
	var side := Vector2(-face.y, face.x)
	var shoulder := _at(pos + side * 0.38, 1.0)
	var hand: Vector3 = hands.hand
	var elbow := shoulder.lerp(hand, 0.5) + _at(side * 0.22, -0.18)
	_piece(_arm, 0, shoulder, elbow)
	_piece(_arm, 1, elbow, hand)
	_arm.visible_instance_count = 2
	# Lean into the throw.
	robot.rotation.x = 0.0
	if state == "held" and (hands.style in [0, 4] or tool == 2):
		robot.rotation.x = 0.18 * minf(1.0, hands.clock / 0.25)
	elif state == "cast" or (state == "flying" and hands.clock < 0.2):
		robot.rotation.x = -0.25
	var n := 0
	var loop := 0
	var shown := 0
	var thick := 0
	if state == "loop" or state == "sling":
		robot.rotation.x = -0.2 if state == "loop" else 0.2
	if tool == 2 and (state == "stuck" or state == "grab"):
		_piece(_line_mesh, 0, hand, _at(hands.grip.p, 0.9))
		n = 1
	elif tool == 2 and hands.club.p.size() > 0:
		var c: PackedVector3Array = hands.club.p
		for i in c.size() - 1:
			_piece(_club_mesh, i, c[i], c[i + 1])
		thick = c.size() - 1
		# The two ends wrapped together in the fist.
		var back: Vector3 = (hand - c[c.size() / 2]).normalized()
		_piece(_club_mesh, thick, hand - back * 0.12, hand + back * 0.28)
		thick += 1
	elif tool != 2 and state != "stowed" and hands.rope.p.size() > 2:
		var r = hands.rope
		# A smooth curve through the points.
		var last: int = r.count - 1
		var from: Vector3 = r.p[0]
		for i in last:
			var a: Vector3 = r.p[maxi(0, i - 1)]
			var b: Vector3 = r.p[i]
			var c: Vector3 = r.p[i + 1]
			var d: Vector3 = r.p[mini(last, i + 2)]
			for k in range(1, 4):
				var to: Vector3 = b.cubic_interpolate(c, a, d, k / 3.0)
				_piece(_line_mesh, n, from, to)
				from = to
				n += 1
		for i in r.ring:
			_piece(_loop_mesh, i, r.p[r.count + i], r.p[r.count + (i + 1) % r.ring])
		loop = r.ring
		if r.balls:
			for i in r.balls:
				var at: Vector3 = r.p[r.count + i]
				_balls[shown].position = at
				shown += 1
				_piece(_loop_mesh, i, r.p[last], at)
			loop = r.balls
		elif r.ring:
			_piece(_line_mesh, n, from, r.p[r.count])
			n += 1
		elif not hands.looped:
			# The hook on the end.
			var tip: Vector3 = r.p[last]
			var way: Vector3 = (tip - r.p[last - 1]).normalized()
			if way.length() > 0.5:
				_piece(_loop_mesh, 0, tip - way * 0.05, tip + way * 0.3)
				var across := way.cross(Vector3.UP).normalized() * 0.22
				_piece(_loop_mesh, 1, tip + way * 0.3 - across, tip + way * 0.3 + across)
				loop = 2
	# Weights still winding round what they caught.
	for w in _wraps.duplicate():
		w.t += get_process_delta_time()
		if w.t > 0.6:
			_wraps.erase(w)
			continue
		for i in 3:
			if shown >= _balls.size():
				break
			var a: float = w.t * 22.0 + i * TAU / 3.0
			var rad: float = w.d.r + 0.12 + maxf(0.0, 0.5 - w.t)
			_balls[shown].position = _at(w.d.p + Vector2.from_angle(a) * rad, 1.1 - w.t - i * 0.12)
			shown += 1
	for i in _balls.size():
		_balls[i].visible = i < shown
	_line_mesh.visible_instance_count = n
	_loop_mesh.visible_instance_count = loop
	_club_mesh.visible_instance_count = thick
	# A streak behind the far end of the club while it is moving fast.
	if thick > 0 and state in ["strike", "slam"]:
		_trail.push_front(hands.club.tip())
	elif _trail.size():
		_trail.pop_back()
	while _trail.size() > 9:
		_trail.pop_back()
	for i in _trail.size() - 1:
		_piece(_trail_mesh, i, _trail[i], _trail[i + 1])
	_trail_mesh.visible_instance_count = maxi(0, _trail.size() - 1)
	# Cable you have not paid out, coiled in the hand.
	var spare := 0.0
	if tool != 2 and state in ["held", "cast", "flying", "stuck", "loose"]:
		spare = clampf(1.0 - hands.length / float(tune.reach[1]), 0.0, 1.0)
	_coil.visible = spare > 0.05
	_coil.position = hand + Vector3(0, -0.18, 0)
	_coil.scale = Vector3.ONE * (0.35 + spare * 0.65)
	_aim_node.visible = not (state == "held" and hands.style == hands.FLICK)
