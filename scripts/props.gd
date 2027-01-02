extends Node3D
# Loose objects with real weight. Everything else in the game is flat and animated; these are rigid bodies
# that the club, bullets, blasts, flung robots and his own feet knock about. Nothing that walks is ever stopped
# by one: whoever walks into it shoves it aside. Anything can push them:
#   game.props.push(at, radius, speed)        everything near a point
#   shove(from, speed) on any node in the group "loose"
#   game.props.pull(body, toward, speed)      drag one, every physics frame
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const Weld := preload("res://scripts/weld.gd")
const Concrete := preload("res://scripts/concrete.gd")
const Loose := preload("res://scripts/loose.gd")
const GROUND := 16               # physics layers of their own, clear of the bodies in gore.gd
const THINGS := 32
const RUBBLE_MOST := 46

# mass in kg, size (x, height, z) or for round ones (radius, height), sound, what it takes to break
const KINDS := {
	"crate": {"mass": 9.0, "size": Vector3(0.56, 0.5, 0.56), "hp": 45.0, "sound": "wood"},
	"case": {"mass": 13.0, "size": Vector3(0.72, 0.34, 0.42), "sound": "clank"},
	"drum": {"mass": 17.0, "size": Vector2(0.27, 0.82), "sound": "clank", "ring": "drum"},
	"bottle": {"mass": 9.0, "size": Vector2(0.115, 0.72), "sound": "clank", "ring": "flask"},
	"pipe": {"mass": 5.0, "size": Vector2(0.045, 1.25), "sound": "clank", "ring": "flask"},
	"lump": {"mass": 22.0, "size": Vector3(0.5, 0.36, 0.42), "hp": 110.0, "sound": "stone"},
	"block": {"mass": 12.0, "size": Vector3(0.44, 0.22, 0.22), "hp": 60.0, "sound": "stone"},
	# What is left of them.
	"part": {"mass": 5.0, "size": Vector3.ONE, "sound": "clank"},
	"chip": {"mass": 3.0, "size": Vector3(0.2, 0.14, 0.17), "sound": "stone", "rubble": true},
	"chunk": {"mass": 7.0, "size": Vector3(0.32, 0.22, 0.27), "sound": "stone", "rubble": true},
	"plank": {"mass": 2.0, "size": Vector3(0.52, 0.03, 0.11), "sound": "wood", "rubble": true},
	"shard": {"mass": 1.0, "size": Vector3(0.24, 0.012, 0.16), "sound": "glass_tick", "rubble": true},
}
# What lies about, by how common it is.
const MIX := ["crate", "crate", "drum", "drum", "lump", "lump", "block", "block", "case", "bottle", "pipe", "pipe"]

static var _looks := {}
static var _shapes := {}

var game: Node
var items: Array[RigidBody3D] = []
var _solid: StaticBody3D
var _solid_of := 0
var _before := {}
# Which of them lie in each square of the floor, so that nobody has to look at them all.
const SQUARE := 2.0
var _squares := {}
var _stale := true
var _tick := 0

func _ready() -> void:
	add_to_group("props")

# ---------------- what they stand on ----------------

# The game itself is flat, so its walls and floor become real boxes for these.
func _solidify() -> void:
	var level: Node = game.level
	var key := hash([level.walls, level.bridges, level.HALF])
	if _solid and key == _solid_of:
		return
	_solid_of = key
	if _solid:
		_solid.queue_free()
	_solid = StaticBody3D.new()
	_solid.collision_layer = GROUND
	_solid.collision_mask = 0
	var m := PhysicsMaterial.new()
	m.friction = 0.8
	_solid.physics_material_override = m
	add_child(_solid)
	var half: Vector2 = level.HALF
	var ground: Array = [Rect2(-half - Vector2(2, 2), half * 2.0 + Vector2(4, 4))]
	for g: Rect2 in level.gaps:
		var left: Array = []
		for f: Rect2 in ground:
			if not f.intersects(g):
				left.append(f)
				continue
			var x := f.intersection(g)
			left.append(Rect2(f.position, Vector2(f.size.x, x.position.y - f.position.y)))
			left.append(Rect2(Vector2(f.position.x, x.end.y), Vector2(f.size.x, f.end.y - x.end.y)))
			left.append(Rect2(Vector2(f.position.x, x.position.y), Vector2(x.position.x - f.position.x, x.size.y)))
			left.append(Rect2(Vector2(x.end.x, x.position.y), Vector2(f.end.x - x.end.x, x.size.y)))
		ground = left.filter(func(f: Rect2) -> bool: return f.size.x > 0.01 and f.size.y > 0.01)
	for f: Rect2 in ground + level.bridges:
		_box(f, -1.0, 0.0)
	for i in level.walls.size():
		if level.walls[i].position.x < 500.0:
			_box(level.walls[i], 0.0, 1.12 if level.low[i] else 3.4)
	_box(Rect2(-half.x - 1.0, -half.y - 1.0, half.x * 2.0 + 2.0, 1.0), 0.0, 6.0)
	_box(Rect2(-half.x - 1.0, half.y, half.x * 2.0 + 2.0, 1.0), 0.0, 6.0)
	_box(Rect2(-half.x - 1.0, -half.y, 1.0, half.y * 2.0), 0.0, 6.0)
	_box(Rect2(half.x, -half.y, 1.0, half.y * 2.0), 0.0, 6.0)
	for b in items:
		if is_instance_valid(b):
			b.wake()

func _box(f: Rect2, from: float, to: float) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(f.size.x, to - from, f.size.y)
	c.shape = b
	c.position = Vector3(f.get_center().x, (from + to) * 0.5, f.get_center().y)
	_solid.add_child(c)

# ---------------- making them ----------------

func add(kind: String, at: Vector3, turn := Basis.IDENTITY, speed := Vector3.ZERO) -> RigidBody3D:
	_solidify()
	var k: Dictionary = KINDS[kind]
	var b := Loose.new()
	b.kind = kind
	b.props = self
	b.mass = k.mass
	b.hp = k.get("hp", INF)
	var size: Variant = k.size
	if size is Vector3:
		b.r = maxf(size.x, size.z) * 0.5
		b.high = size.y
	else:
		b.thin = size.x
		b.r = maxf(size.x, 0.2) if kind != "pipe" else 0.35
		b.high = size.y
	b.collision_layer = THINGS
	b.collision_mask = GROUND | THINGS
	b.angular_damp = 0.35 if size is Vector2 else 0.9
	b.linear_damp = 0.25
	var m := PhysicsMaterial.new()
	m.friction = 0.75 if k.sound == "stone" else 0.5
	m.bounce = 0.12 if k.sound in ["stone", "wood"] else 0.28
	b.physics_material_override = m
	var c := CollisionShape3D.new()
	c.shape = _shape(kind)
	b.add_child(c)
	for p: Array in _look(kind):
		B.node(b, p[0], p[1])
	b.set_meta("r", b.r)
	b.add_to_group("loose")
	add_child(b)
	b.transform = Transform3D(turn, at)
	b.linear_velocity = speed
	b._was = speed
	if k.has("rubble"):
		b.angular_velocity = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 16.0
		b.life = float(T.v.loose_last) * randf_range(0.7, 1.2)
		var old := items.filter(func(i: Variant) -> bool: return is_instance_valid(i) and i.life < 900.0)
		for i in old.size() - RUBBLE_MOST:
			old[i].life = minf(old[i].life, 1.0)
	else:
		b.continuous_cd = true
	items.append(b)
	_stale = true
	return b

static func _shape(kind: String) -> Shape3D:
	if not _shapes.has(kind):
		var size: Variant = KINDS[kind].size
		if size is Vector3:
			var s := BoxShape3D.new()
			s.size = size
			_shapes[kind] = s
		else:
			var s := CylinderShape3D.new()
			s.radius = size.x
			s.height = size.y
			_shapes[kind] = s
	return _shapes[kind]

# The parts of each kind, built once and shared.
static func _look(kind: String) -> Array:
	if _looks.has(kind):
		return _looks[kind]
	var n := Node3D.new()
	var size: Variant = KINDS[kind].size
	match kind:
		"crate":
			var wood := S.worn("loose_wood", Color(0.34, 0.23, 0.13), 0.0, 0.9, {"grain_line": 0.6, "grime": 0.8, "rust": 0.0, "scale": 1.6})
			var dark := S.worn("loose_wood_dark", Color(0.2, 0.135, 0.08), 0.0, 0.9, {"grain_line": 0.6, "grime": 0.9, "rust": 0.0, "scale": 1.6})
			B.box(n, size * Vector3(0.93, 0.95, 0.93), dark)
			for i in 4:
				for side in [-1.0, 1.0]:
					B.box(n, Vector3(size.x * 0.88, 0.105, 0.03), wood, Vector3(0, -0.18 + i * 0.12, side * size.z * 0.475))
					B.box(n, Vector3(0.03, 0.105, size.z * 0.88), wood, Vector3(side * size.x * 0.475, -0.18 + i * 0.12, 0))
				for side in [-1.0, 1.0]:
					B.box(n, Vector3(size.x * 0.96, 0.03, 0.12), wood, Vector3(0, side * size.y * 0.475, -0.2 + i * 0.133))
			for x in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					B.box(n, Vector3(0.07, size.y, 0.07), dark, Vector3(x * size.x * 0.455, 0, z * size.z * 0.455))
		"case":
			var shell := S.worn("loose_case", Color(0.2, 0.23, 0.2), 0.55, 0.55, {"rust": 0.35, "scuffs": 1.0, "scale": 1.8})
			var trim := S.worn("loose_trim", Color(0.09, 0.09, 0.09), 0.5, 0.5, {"scale": 2.0})
			B.box(n, size * Vector3(0.97, 0.94, 0.95), shell)
			B.box(n, Vector3(size.x, 0.025, size.z * 0.985), trim, Vector3(0, 0.05, 0))
			for x in [-0.2, 0.2]:
				B.box(n, Vector3(0.07, 0.11, 0.03), trim, Vector3(x, 0.05, size.z * 0.49))
			for x in [-1.0, 1.0]:
				B.box(n, Vector3(0.05, size.y, 0.05), trim, Vector3(x * size.x * 0.47, 0, size.z * 0.46))
				B.box(n, Vector3(0.05, size.y, 0.05), trim, Vector3(x * size.x * 0.47, 0, -size.z * 0.46))
		"drum":
			var steel := S.worn("loose_drum", Color(0.3, 0.15, 0.075), 0.5, 0.6, {"rust": 0.8, "scuffs": 1.0, "grime": 0.8, "scale": 1.4})
			var dark := S.worn("loose_drum_rim", Color(0.14, 0.1, 0.08), 0.7, 0.5, {"rust": 0.7, "scale": 2.0})
			B.tube(n, size.x * 0.95, size.x * 0.95, size.y * 0.96, steel, Vector3.ZERO, Vector3.ZERO, 20)
			for y in [-0.49, -0.17, 0.17, 0.49]:
				B.tube(n, size.x, size.x, 0.035, dark if absf(y) > 0.4 else steel, Vector3(0, y * size.y, 0), Vector3.ZERO, 20)
			B.tube(n, 0.035, 0.035, 0.03, dark, Vector3(0.14, size.y * 0.5, 0.06), Vector3.ZERO, 8)
		"bottle":
			var paint := S.worn("loose_bottle", Color(0.16, 0.2, 0.23), 0.4, 0.5, {"rust": 0.5, "scuffs": 1.0, "scale": 2.0})
			var brass := S.worn("loose_brass", Color(0.35, 0.25, 0.1), 0.9, 0.4, {"scale": 3.0})
			B.tube(n, size.x * 0.97, size.x * 0.97, size.y * 0.78, paint, Vector3(0, -size.y * 0.11, 0), Vector3.ZERO, 16)
			B.ball(n, size.x * 0.97, paint, Vector3(0, size.y * 0.28, 0), 0.8)
			B.tube(n, 0.03, 0.035, 0.09, brass, Vector3(0, size.y * 0.44, 0), Vector3.ZERO, 8)
			B.tube(n, 0.055, 0.055, 0.02, brass, Vector3(0, size.y * 0.48, 0), Vector3.ZERO, 8)
		"pipe":
			var iron := S.worn("loose_pipe", Color(0.2, 0.18, 0.16), 0.75, 0.5, {"rust": 0.9, "scale": 2.2})
			B.tube(n, size.x * 0.9, size.x * 0.9, size.y, iron, Vector3.ZERO, Vector3.ZERO, 10)
			for y in [-0.5, 0.5]:
				B.tube(n, size.x * 1.35, size.x * 1.35, 0.06, iron, Vector3(0, y * (size.y - 0.06), 0), Vector3.ZERO, 10)
		"plank":
			B.node(n, _stone(size, 3, 0.05), S.worn("loose_wood", Color(0.34, 0.23, 0.13), 0.0, 0.9, {"grain_line": 0.6, "grime": 0.8, "rust": 0.0, "scale": 1.6}))
		"shard":
			B.node(n, _stone(size, 5, 0.5), S.worn("loose_glass", Color(0.45, 0.6, 0.62), 0.2, 0.12, {"rust": 0.0, "grime": 0.2, "scale": 2.0}))
		_:
			var grey: Material = Concrete.mat(1.0, 0.0)
			B.node(n, _stone(size, kind.hash() % 100, 0.1 if kind == "block" else 0.3), grey)
			if kind == "lump":
				# Reinforcing bars stick out of the broken end.
				var iron := S.worn("loose_pipe", Color(0.2, 0.18, 0.16), 0.75, 0.5, {"rust": 0.9, "scale": 2.2})
				for b in [[Vector3(0.24, 0.05, 0.08), Vector3(0.1, 0.0, -1.3)], [Vector3(0.22, -0.04, -0.1), Vector3(-0.3, 0.2, -1.7)], [Vector3(0.2, 0.06, -0.02), Vector3(0.4, 0, -1.1)]]:
					B.tube(n, 0.012, 0.012, 0.24, iron, b[0], b[1], 6)
	_looks[kind] = Weld.under(n).map(func(m: MeshInstance3D) -> Array: return [m.mesh, m.material_override])
	n.free()
	return _looks[kind]

# A lump with flat broken faces: a box whose corners have been knocked about, filled out to its hull.
static func _stone(size: Vector3, seed_: int, rough: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	# Each corner is cut off by its own amount along each edge, which leaves 24 points.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	var cut := {}
	for x in [-1, 1]:
		for y in [-1, 1]:
			for z in [-1, 1]:
				var c := Vector3(x, y, z)
				var full := c * h * Vector3(rng.randf_range(1.0 - rough, 1.0), rng.randf_range(1.0 - rough * 0.5, 1.0), rng.randf_range(1.0 - rough, 1.0))
				var bite := minf(h.x, minf(h.y, h.z)) * (0.2 + rough * 1.6)
				cut[c] = [full - Vector3(x * bite * rng.randf_range(0.4, 1.3), 0, 0), full - Vector3(0, y * bite * rng.randf_range(0.4, 1.3), 0), full - Vector3(0, 0, z * bite * rng.randf_range(0.4, 1.3))]
	# The six faces, each an eight-sided ring round its four corners.
	for a in 3:
		for s in [-1.0, 1.0]:
			var u := (a + 1) % 3
			var w := (a + 2) % 3
			var ring: Array = []
			for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var c := Vector3.ZERO
				c[a] = s
				c[u] = q[0]
				c[w] = q[1]
				var pair: Array = [cut[c][u], cut[c][w]]
				# Going round, each corner is met along one edge and left along the other.
				if q[0] == q[1]:
					pair.reverse()
				ring.append_array(pair)
			_fan(st, ring, Vector3(1 if a == 0 else 0, 1 if a == 1 else 0, 1 if a == 2 else 0) * s)
	for c: Vector3 in cut:
		_fan(st, cut[c], c)
	# And the strip along each edge, between two cut corners.
	for a in 3:
		var u := (a + 1) % 3
		var w := (a + 2) % 3
		for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			var lo := Vector3.ZERO
			lo[a] = -1
			lo[u] = q[0]
			lo[w] = q[1]
			var hi := lo
			hi[a] = 1
			var out := lo
			out[a] = 0
			_fan(st, [cut[lo][u], cut[lo][w], cut[hi][w], cut[hi][u]], out)
	return st.commit()

static func _fan(st: SurfaceTool, ring: Array, out: Vector3) -> void:
	var mid := Vector3.ZERO
	for p: Vector3 in ring:
		mid += p / ring.size()
	for i in ring.size():
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % ring.size()]
		var n := (a - mid).cross(b - mid)
		if n.length() < 0.0000001:
			continue
		if n.dot(out) > 0.0:
			var t := a
			a = b
			b = t
			n = -n
		st.set_normal(-n.normalized())
		for p: Vector3 in [mid, a, b]:
			st.add_vertex(p)

# A piece that has come off a robot gets a real body to ride on. Past the limit, and for the smallest
# ones, machine.gd's own cheap tumbling does.
func _adopt(s: Node3D) -> void:
	s.set_meta("seen", true)
	var parts := 0
	for b: Variant in items:
		parts += 1 if is_instance_valid(b) and b.kind == "part" else 0
	if parts >= int(float(T.v.loose_parts) * (0.4 if game.graphics == 2 else 1.0)):
		return
	# A box round it, lying along its length.
	var along := Basis(Quaternion(Vector3.UP, s.axis.normalized())) if absf(s.axis.y) < 0.999 and s.axis.length_squared() > 0.0001 else Basis.IDENTITY
	var into := s.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		if not m.visible or m.mesh == null:
			continue
		var bit := Transform3D(along.inverse(), Vector3.ZERO) * (into * m.global_transform) * m.mesh.get_aabb()
		box = bit if first else box.merge(bit)
		first = false
	if first or box.get_longest_axis_size() < 0.22:
		return
	var b := Loose.new()
	b.kind = "part"
	b.props = self
	b.rider = s
	b.mass = clampf(box.size.x * box.size.y * box.size.z * 90.0, 2.0, 14.0)
	b.r = clampf(box.get_longest_axis_size() * 0.5, 0.15, 0.5)
	b.high = maxf(0.15, minf(box.size.x, box.size.z))
	b.collision_layer = THINGS
	b.collision_mask = GROUND | THINGS
	b.angular_damp = 0.8
	b.linear_damp = 0.25
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	# A little inside the looks, so that it lies on the floor and not above it.
	shape.size = (box.size * 0.82).max(Vector3.ONE * 0.05)
	c.shape = shape
	c.transform = Transform3D(along, along * box.get_center())
	b.add_child(c)
	b.set_meta("r", b.r)
	b.add_to_group("loose")
	add_child(b)
	b.global_transform = Transform3D(s.global_basis.orthonormalized(), s.global_position)
	b.linear_velocity = s.fling
	b.angular_velocity = s.spin
	b._was = s.fling
	s.set_meta("held", true)
	items.append(b)
	_stale = true

# ---------------- what lies about ----------------

# Every place in the room's plan that has to stay clear.
static func _spots(d: Variant, found: Array) -> void:
	if d is Vector2:
		found.append(d)
	elif d is Rect2:
		found.append(d.get_center())
	elif d is Array:
		for x: Variant in d:
			_spots(x, found)
	elif d is Dictionary:
		for k: Variant in d:
			if not k in ["covers", "bulkheads", "gaps", "mood"]:
				_spots(d[k], found)

func scatter(info: Dictionary, name_: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = name_.hash()
	var clear: Array = [game.home_at, game.level.room.BASE]
	_spots(info, clear)
	var level: Node = game.level
	var half: Vector2 = level.HALF
	# The slider is for a room of the usual size. Bigger ones get more, up to a point.
	var many := int(float(T.v.loose_many) * (0.6 if game.graphics == 2 else 1.0) * clampf(half.x * half.y / 266.0, 0.5, 2.6))
	var made := 0
	for go in many * 12:
		if made >= many:
			break
		# Beside a wall or a piece of cover, never out in the open.
		var at: Vector2
		if rng.randf() < 0.4 or level.walls.is_empty():
			at = Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y))
			var side := rng.randi() % 4
			if side < 2:
				at.x = (half.x - 0.5) * (1 if side == 0 else -1)
			else:
				at.y = (half.y - 1.0) * (1 if side == 2 else -1)
		else:
			var w: Rect2 = level.walls[rng.randi() % level.walls.size()].grow(rng.randf_range(0.35, 0.6))
			if w.position.x > 500.0:
				continue
			at = Vector2(rng.randf_range(w.position.x, w.end.x), w.position.y if rng.randf() < 0.5 else w.end.y)
			if rng.randf() < 0.5:
				at = Vector2(w.position.x if rng.randf() < 0.5 else w.end.x, rng.randf_range(w.position.y, w.end.y))
		if not _free(at, 0.34, clear):
			continue
		for i in rng.randi_range(1, 3):
			var kind: String = MIX[rng.randi() % MIX.size()]
			var p := at + (Vector2.ZERO if i == 0 else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.6, 0.95))
			if not _free(p, 0.34, clear) or items.any(func(b: RigidBody3D) -> bool: return Vector2(b.position.x, b.position.z).distance_to(p) < b.r + 0.36):
				continue
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			var up: float = KINDS[kind].size.y * 0.5
			if kind == "pipe" or (kind in ["drum", "bottle"] and rng.randf() < 0.25):
				turn = turn * Basis(Vector3.RIGHT, PI / 2)
				up = KINDS[kind].size.x
			add(kind, Vector3(p.x, up + 0.01, p.y), turn)
			made += 1
			if kind == "crate" and rng.randf() < 0.35:
				add("crate" if rng.randf() < 0.6 else "block", Vector3(p.x + 0.03, 0.78 if rng.randf() < 0.0 else 0.8, p.y), Basis(Vector3.UP, rng.randf() * TAU))
				made += 1

func _free(p: Vector2, r: float, clear: Array) -> bool:
	var level: Node = game.level
	if absf(p.x) > level.HALF.x - r or absf(p.y) > level.HALF.y - r:
		return false
	for w: Rect2 in level.walls:
		if w.grow(r - 0.02).has_point(p):
			return false
	for g: Rect2 in level.gaps:
		if g.grow(0.5).has_point(p):
			return false
	for c: Vector2 in clear:
		if c.distance_to(p) < 1.5:
			return false
	return true

# A piece of cover has just come apart.
func crumble(kind: String, where: Vector3, way: Vector3, long: float) -> void:
	if float(T.v.loose_many) <= 0.0:
		return
	var what: String = {"concrete": "chunk", "pillar": "chunk", "wood": "plank", "glass": "shard"}.get(kind, "")
	if what == "":
		return
	var tall := 2.3 if kind in ["pillar", "glass"] else 1.0
	for i in {"concrete": 5, "pillar": 12, "wood": 5, "glass": 4}[kind]:
		var at := Vector3(where.x + randf_range(-0.5, 0.5) * long, randf_range(0.15, tall), where.z + randf_range(-0.5, 0.5) * long)
		var go := way * randf_range(0.5, 4.5) + Vector3(randf_range(-1.6, 1.6), randf_range(0.5, 3.0), randf_range(-1.6, 1.6))
		add(what if randf() < 0.55 or what != "chunk" else "chip", at, Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), go)

# ---------------- what knocks them about ----------------

# Something has moved, come or gone.
func stir() -> void:
	_stale = true

func _sort() -> void:
	_stale = false
	_squares.clear()
	var kept: Array[RigidBody3D] = []
	for b: Variant in items:
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		kept.append(b)
		if not b.sleeping:
			_stale = true
		var c := Vector2i(floori(b.position.x / SQUARE), floori(b.position.z / SQUARE))
		if _squares.has(c):
			_squares[c].append(b)
		else:
			_squares[c] = [b]
	items = kept

# Those that may lie within `far` of the stretch between two points.
func _near(from: Vector2, to: Vector2, far: float) -> Array:
	var found := []
	var lo := Vector2i(((from.min(to) - Vector2(far, far)) / SQUARE).floor())
	var hi := Vector2i(((from.max(to) + Vector2(far, far)) / SQUARE).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for b: Variant in _squares.get(Vector2i(x, y), []):
				if is_instance_valid(b) and not b.is_queued_for_deletion():
					found.append(b)
	return found

func live() -> Array:
	return items.filter(func(b: Variant) -> bool: return is_instance_valid(b) and not b.is_queued_for_deletion())

func push(at: Vector3, radius: float, speed: float) -> void:
	for b in live():
		var far: float = b.global_position.distance_to(at)
		if far < radius:
			b.shove(at, speed * (1.0 - far / radius))
	for s in game.scraps:
		if is_instance_valid(s) and not s.has_meta("held"):
			var far: float = s.global_position.distance_to(at)
			if far < radius:
				_kick_scrap(s, (s.global_position - at).normalized() + Vector3.UP * 0.5, speed * (1.0 - far / radius))

func pull(b: RigidBody3D, toward: Vector3, speed: float) -> void:
	var to := toward - b.global_position
	to.y = 0.0
	if to.length() > 0.05:
		b.wake()
		var go := to.normalized() * speed
		b.linear_velocity = Vector3(go.x, minf(b.linear_velocity.y, 1.0), go.z)

func _kick_scrap(s: Node3D, way: Vector3, speed: float) -> void:
	s.position.y += 0.05
	s.fling = way * speed + Vector3.UP * speed * 0.3
	s.spin = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 18.0

# The club's cable has moved from `was` to `now`. Returns where it struck something, for sparks.
func swat(was: PackedVector3Array, now: PackedVector3Array, done: Array, delta: float, weight: float) -> Array:
	var hits := []
	if now.is_empty() or float(T.v.loose_club) <= 0.0:
		return hits
	var fist := now[0]
	for b in live() + game.scraps:
		if not is_instance_valid(b) or b.has_meta("held") or b in done or b.global_position.distance_to(fist) > 3.0:
			continue
		var c: Vector3 = b.global_position
		var wide: float = (b.r if b is RigidBody3D else 0.2) + 0.14
		for i in range(5, now.size() / 2 + 1, 2):
			var near := Geometry3D.get_closest_point_to_segment(c, was[i], now[i])
			var flat := Vector2(near.x - c.x, near.z - c.z).length()
			# He swings over low things. The cable is allowed to catch them anyway.
			if flat > wide or near.y - c.y > 0.95 or c.y - near.y > 0.6:
				continue
			var v := (now[i] - was[i]) / maxf(delta, 0.001)
			if v.length() < 4.0:
				continue
			done.append(b)
			var way := v.normalized()
			way.y = maxf(way.y, 0.0) + 0.28
			var go := clampf(v.length() * 0.45, 3.5, 9.5) * weight * float(T.v.loose_club)
			if b is RigidBody3D:
				b.knock(way.normalized(), go, near)
				hurt(b, 30.0 * weight, way)
				hits.append([near.lerp(c, 0.5), way, b.kind])
			else:
				_kick_scrap(b, way.normalized(), go)
				hits.append([c, way, "scrap"])
			break
	return hits

# A shot goes by. It knocks what it clips and flies on.
func shot(from: Vector2, to: Vector2, dir: Vector2, b: Dictionary) -> void:
	for o in _near(from, to, 0.5):
		var c := Vector2(o.global_position.x, o.global_position.z)
		if o.life < 900.0 or o.global_position.y + o.high * 0.5 < 0.45 or c.distance_to(Geometry2D.get_closest_point_to_segment(c, from, to)) > o.r + 0.04:
			continue
		var met: Array = b.get_or_add("met", [])
		if o in met:
			continue
		met.append(o)
		var d3 := Vector3(dir.x, 0.12, dir.y)
		var at : Vector3 = Vector3(c.x, minf(1.0, o.global_position.y + o.high * 0.35), c.y) - Vector3(dir.x, 0, dir.y) * o.r
		o.knock(d3, 1.2 if b.pellet else 2.6, at)
		hurt(o, float(b.dmg) * 0.6, d3)
		_chips(o.kind, at, -d3, 0.5)

func hurt(o: RigidBody3D, amount: float, way: Vector3) -> void:
	o.hp -= amount
	if o.hp > 0.0 or o.is_queued_for_deletion():
		return
	var at := o.global_position
	var wood: bool = o.kind == "crate"
	game.fx.debris(at, way, Color(0.55, 0.36, 0.19) if wood else Color(0.5, 0.49, 0.46), 12, 5.0, 0.9, 4.0 if wood else 1.0)
	game.fx.smoke(at, 0.8, 0.9, Color(0.36, 0.3, 0.22, 0.3) if wood else Color(0.42, 0.41, 0.39, 0.4))
	game.sfx.play("splinter" if wood else "crumble", -6.0, 1.2, 0.1, 40)
	o.queue_free()
	var go := o.linear_velocity
	for i in 7 if wood else 4:
		add("plank" if wood else ("chunk" if i == 0 else "chip"), at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.1, 0.25), randf_range(-0.2, 0.2)),
			Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), go * randf_range(0.4, 1.0) + Vector3(randf_range(-2, 2), randf_range(0.5, 3.0), randf_range(-2, 2)))

func _chips(kind: String, at: Vector3, out: Vector3, much: float) -> void:
	match KINDS[kind].sound:
		"clank": game.fx.spray(at, out, Color(1.0, 0.82, 0.5), int(14 * much), 11.0, 0.8, 0.3)
		"wood": game.fx.debris(at, out, Color(0.55, 0.36, 0.19), int(7 * much), 4.0, 0.5, 5.0)
		"stone":
			game.fx.debris(at, out, Color(0.5, 0.49, 0.46), int(7 * much), 4.0, 0.5)
			game.fx.smoke(at, 0.5, 0.7, Color(0.42, 0.41, 0.39, 0.3))

func sound(b: RigidBody3D, jolt: float) -> void:
	var kind: Dictionary = KINDS[b.kind]
	if b.life < 900.0 and jolt < 4.0:
		return
	var loud := _loud(b, -24.0 + jolt * 1.7, -6.0)
	# A hard knock is duller and deeper than a tap. Hollow things ring.
	var pitch := clampf(1.5 - b.mass * 0.035, 0.55, 1.4) * clampf(1.12 - jolt * 0.018, 0.85, 1.1)
	if kind.has("ring"):
		game.sfx.play(kind.ring, loud + 3.0, clampf(1.12 - jolt * 0.018, 0.85, 1.1), 0.1, 45)
		loud -= 7.0
	game.sfx.play(kind.sound, loud, pitch, 0.15, 45)
	if jolt > 6.0 and kind.sound == "clank":
		game.fx.spray(b.global_position - Vector3.UP * b.high * 0.4, Vector3.UP, Color(1.0, 0.8, 0.45), 6, 6.0, 1.0, 0.25)

func _loud(b: RigidBody3D, want: float, most: float) -> float:
	return clampf(want - b.global_position.distance_to(Vector3(game.player.pos2.x, 0, game.player.pos2.y)) * 0.6, -40.0, most)

# It comes down on the floor: dust goes out low, all the way round.
func land(b: RigidBody3D, speed: float) -> void:
	if b.mass < 4.0:
		return
	var at := Vector3(b.global_position.x, 0.06, b.global_position.z)
	var much := clampf(speed * sqrt(b.mass) / 30.0, 0.25, 1.0)
	game.fx.smoke(at, 0.5 + much * 0.7, 0.6, Color(0.42, 0.41, 0.39, 0.32 * much))
	if much > 0.6 and KINDS[b.kind].sound != "clank":
		game.fx.debris(at, Vector3.UP * 0.3, Color(0.5, 0.49, 0.46), 4, 2.5, 0.35)

# Along the floor: metal throws sparks and screeches, stone and wood leave dust. Rolling does neither.
func slide(b: RigidBody3D) -> void:
	var v: Vector3 = b.linear_velocity
	v.y = 0.0
	if v.length() < 2.0:
		return
	var low: float = b.global_position.y
	var slip := v + b.angular_velocity.cross(Vector3(0, -low, 0))
	slip.y = 0.0
	var rub := slip.length()
	var at := Vector3(b.global_position.x, 0.04, b.global_position.z)
	var metal: bool = KINDS[b.kind].sound == "clank"
	if rub < 2.2:
		if b.kind == "drum":
			game.sfx.play("drum", _loud(b, -25.0 + v.length(), -14.0), 0.6, 0.12, 110)
		return
	if metal:
		game.fx.spray(at, slip.normalized() * 0.8 + Vector3.UP * 0.35, Color(1.0, 0.78, 0.42), 2 + int(rub * 0.4), rub * 0.9, 0.35, 0.22)
	elif b.mass > 4.0 and randf() < 0.5:
		game.fx.smoke(at, 0.4, 0.5, Color(0.42, 0.41, 0.39, 0.2))
	game.sfx.play("scrape" if metal else "grind", _loud(b, -27.0 + rub * 1.4, -12.0), clampf(1.2 - b.mass * 0.02, 0.8, 1.2), 0.12, 90)

func _physics_process(delta: float) -> void:
	if game == null or not is_instance_valid(game.level) or not game.player:
		return
	_tick += 1
	for s: Variant in game.scraps:
		if is_instance_valid(s) and not s.has_meta("seen"):
			_adopt(s)
	if _tick % 8 == 0:
		_solidify()
	if _stale:
		_sort()
	if items.is_empty():
		return
	var now := {}
	_shoulder(game.player, 0.42, game.player.position.y, now, delta)
	for e in game.enemies:
		if not e.dead and e.type != "drone" and e.type != "barrel":
			_shoulder(e, e.radius, e.alt, now, delta)
	_before = now
	for c: Variant in _hot.duplicate():
		if not is_instance_valid(c) or c.hot <= 0.0 or c.life < 900.0:
			_hot.erase(c)
		else:
			_ram(c, Vector2(c.position.x, c.position.z))

var _hot: Array = []

# Someone on foot. Lying still beside them is fine, but it gives way to whoever moves.
func _shoulder(who: Node3D, wide: float, up: float, now: Dictionary, delta: float) -> void:
	var me: Vector2 = who.pos2
	now[who] = me
	var step: Vector2 = (me - _before.get(who, me)) / maxf(delta, 0.001)
	var pace := step.length()
	for b in _near(me, me, wide + 0.5):
		if pace < 0.3 and b.sleeping:
			continue
		var d := Vector2(b.position.x, b.position.z) - me
		var room: float = b.r + wide * 0.85
		var far := d.length()
		if far >= room or b.position.y - b.high * 0.5 > 1.5 or up > b.high:
			continue
		var out := d / far if far > 0.02 else Vector2.RIGHT
		var need := (room - far) * 9.0 + maxf(0.0, step.dot(out)) * 1.05
		var v := Vector2(b.linear_velocity.x, b.linear_velocity.z)
		var has := v.dot(out)
		if has < need:
			b.wake()
			v += out * (need - has) * 0.6
			b.linear_velocity = Vector3(v.x, b.linear_velocity.y + (0.9 if pace > 6.0 and b.linear_velocity.y < 1.0 else 0.0), v.y)
			b.angular_velocity += Vector3(out.y, randf() - 0.5, -out.x) * minf(need, 6.0) * 0.12
			if pace > 9.0 and b.hot <= 0.0:
				b.hot = 0.7
				b.struck = [who]
				_hot.append(b)

# Flying into someone.
func _ram(b: RigidBody3D, at: Vector2) -> void:
	var v: Vector3 = b.linear_velocity
	if v.length() < 5.0:
		return
	for e in game.enemies.duplicate():
		if e.dead or e.grabbed or e in b.struck or e.pos2.distance_to(at) > e.radius + b.r or b.global_position.y > e.height + e.alt + 0.8:
			continue
		b.struck.append(e)
		var way := Vector2(v.x, v.z).normalized()
		var hit := clampf(v.length() * sqrt(b.mass) * 0.55 * float(T.v.loose_hurt), 0.0, 90.0)
		game._hit_enemy(e, {"d": way, "dmg": hit, "f": minf(14.0, v.length() * b.mass * 0.06)}, -1, b.global_position)
		if is_instance_valid(e) and not e.dead:
			e.stagger = maxf(e.stagger, 0.6)
			game.fight.daze(e, 0.25)
		_chips(b.kind, b.global_position, -v.normalized(), 1.3)
		b.linear_velocity = Vector3(-v.x * 0.25, maxf(1.5, v.y), -v.z * 0.25)
		hurt(b, v.length() * 4.0, v.normalized())
		return
