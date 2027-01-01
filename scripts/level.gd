extends Node3D
# A small test arena: a dead machine hall that something fleshy is growing into.
# Collision is flat: walls are rectangles on the ground plane.
const B := preload("res://scripts/build.gd")
const T := preload("res://scripts/tune.gd")
const Cover := preload("res://scripts/cover.gd")
const HALF := Vector2(19.0, 14.0)

# How close to a low wall you must be to lean over it.
const REACH := 1.25

var walls: Array[Rect2] = []
var low: Array[bool] = []
# The breakable cover each rectangle belongs to, or null for a pillar.
var owners: Array = []
var covers: Array = []
# Where the rectangle of a destroyed piece goes: far enough away to never matter.
const GONE := Rect2(900, 900, 0.01, 0.01)
var broken: Array = []
var fogs: Array = []
var fx: Node3D
var pulsers: Array = []
var flickers: Array = []
var time := 0.0

func _ready() -> void:
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = preload("res://shaders/floor.gdshader")
	# Floor in tiles, so each tile can pick its own nearby lights.
	var tile := PlaneMesh.new()
	tile.size = Vector2(6, 6)
	for x in range(-4, 4):
		for z in range(-3, 3):
			B.node(self, tile, floor_mat, Vector3(x * 6 + 3, 0, z * 6 + 3))

	var wall_mat := B.mat(Color(0.2, 0.22, 0.26), 0.35, 0.55)
	var trim := B.mat(Color(0.03, 0.1, 0.1), 0.0, 1.0, Color(0.1, 0.6, 0.65), 1.2)
	for i in range(-18, 19, 4):
		for z in [-HALF.y - 0.5, HALF.y + 0.5]:
			var h := 2.4 if z < 0 else 0.7
			B.box(self, Vector3(3.9, h, 1.0), wall_mat, Vector3(i, h / 2, z))
			if z < 0:
				B.box(self, Vector3(1.6, 0.12, 0.1), trim, Vector3(i, 1.7, z + 0.53))
	for i in range(-12, 13, 4):
		for x in [-HALF.x - 0.5, HALF.x + 0.5]:
			B.box(self, Vector3(1.0, 1.6, 3.9), wall_mat, Vector3(x, 0.8, i))

	_pillar(Vector2(-9, -5))
	_pillar(Vector2(9, 5))
	# Waist-high cover: crouch behind it, shoot over it. Each kind breaks in its own way.
	for c in [
		["concrete", Vector2(0, 3.2), Vector2(3.0, 0.7)], ["wood", Vector2(-4.5, -1), Vector2(0.5, 2.72)],
		["concrete", Vector2(4.5, -0.5), Vector2(0.7, 3.0)], ["metal", Vector2(0, -5), Vector2(3.0, 0.7)],
		["wood", Vector2(5.5, -7.5), Vector2(2.72, 0.5)], ["concrete", Vector2(-6, -8), Vector2(2.5, 0.7)],
		["metal", Vector2(-6, 6), Vector2(3.0, 0.7)], ["wood", Vector2(6.5, 7.5), Vector2(2.72, 0.5)],
		["metal", Vector2(11.5, -3), Vector2(0.7, 3.0)], ["concrete", Vector2(-11.5, 1), Vector2(0.7, 3.0)],
		["wood", Vector2(-13, -7), Vector2(2.72, 0.5)], ["concrete", Vector2(13.5, 9), Vector2(2.5, 0.7)],
		["wood", Vector2(0, 9.5), Vector2(2.72, 0.5)], ["metal", Vector2(-12.5, 8.5), Vector2(0.7, 3.0)],
		["concrete", Vector2(14, -8), Vector2(0.7, 2.5)],
		["glass", Vector2(8.3, 1.2), Vector2(0.14, 3.0)], ["glass", Vector2(-3.2, -9.2), Vector2(3.0, 0.14)],
		["glass", Vector2(-7.8, 2.2), Vector2(3.0, 0.14)]]:
		add_cover(c[0], c[1], c[2])

	# Pipes along the back wall.
	var pipe := B.mat(Color(0.28, 0.2, 0.15), 0.7, 0.45)
	B.tube(self, 0.18, 0.18, 38.0, pipe, Vector3(0, 0.5, -HALF.y + 0.2), Vector3(0, 0, PI / 2))
	B.tube(self, 0.1, 0.1, 38.0, pipe, Vector3(0, 1.05, -HALF.y + 0.12), Vector3(0, 0, PI / 2))

	_growth(Vector2(-18, -13), 2.4)
	_growth(Vector2(18, 13), 2.0)
	_growth(Vector2(17.5, -13), 1.5)
	_growth(Vector2(-17.5, 12.5), 1.2)

	# A few hard pools of light with darkness between them.
	for spot in [Vector3(-9, 3.6, 4), Vector3(8, 3.6, -6), Vector3(1, 4.0, 0.5)]:
		var l := B.lamp(self, Color(0.35, 0.65, 1.0), 3.0, 10.0, spot)
		l.shadow_enabled = true
		l.light_volumetric_fog_energy = 2.5
		flickers.append({"l": l, "e": 3.0, "seed": randf() * 10.0})
	for spot in [Vector3(14, 2.4, 3), Vector3(-14, 2.4, -3), Vector3(-2, 2.6, -12)]:
		var l := B.lamp(self, Color(1.0, 0.5, 0.18), 2.0, 8.0, spot)
		l.light_volumetric_fog_energy = 2.0
		flickers.append({"l": l, "e": 2.0, "seed": randf() * 10.0})

	# Torn cables that spit sparks.
	for at in [Vector3(-9, 2.9, -4), Vector3(9, 2.9, 4), Vector3(-3, 2.2, -13.3), Vector3(12, 2.0, -13.3), Vector3(-18.4, 1.8, 6)]:
		broken.append({"p": at, "t": randf_range(0.5, 4.0)})
	_fog()

# Patches of thicker fog drifting low over the floor.
func _fog() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	var tex := NoiseTexture3D.new()
	tex.width = 64
	tex.height = 16
	tex.depth = 64
	tex.seamless = true
	tex.noise = noise
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.45, 0.8])
	ramp.colors = PackedColorArray([Color.BLACK, Color.WHITE])
	tex.color_ramp = ramp
	for i in 2:
		var m := FogMaterial.new()
		m.density = 0.22
		m.albedo = Color(0.55, 0.65, 0.75)
		m.density_texture = tex
		m.edge_fade = 0.4
		var v := FogVolume.new()
		v.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		v.size = Vector3(46, 1.6 + i, 36)
		v.position = Vector3(i * 5.0, 0.5 + i * 0.2, i * -4.0)
		v.material = m
		add_child(v)
		fogs.append(v)

func _pillar(at: Vector2) -> void:
	var m := B.mat(Color(0.4, 0.42, 0.48), 0.15, 0.6)
	B.box(self, Vector3(2.0, 3.0, 2.0), m, Vector3(at.x, 1.5, at.y))
	B.box(self, Vector3(2.15, 0.14, 2.15), B.mat(Color(0.2, 0.12, 0.02), 0, 1, Color(1.0, 0.6, 0.1), 1.4), Vector3(at.x, 2.4, at.y))
	walls.append(Rect2(at - Vector2(1, 1), Vector2(2, 2)))
	low.append(false)
	owners.append(null)

func add_cover(kind: String, at: Vector2, size: Vector2) -> void:
	var c := Cover.new()
	add_child(c)
	c.fx = fx
	c.setup(kind, at, size)
	covers.append(c)
	_match(c)

# A piece of the given kind, standing across the direction you face.
func size_for(kind: String, facing: Vector2) -> Vector2:
	var k: Dictionary = Cover.KINDS[kind]
	return Vector2(k.span, k.thick) if absf(facing.y) >= absf(facing.x) else Vector2(k.thick, k.span)

func mend() -> void:
	for c in covers:
		c.build()
		_match(c)

# Give each unbroken run of a cover its own rectangle. A rectangle keeps its index while any
# of it stands, because robots remember which one they are behind.
func _match(c: Node) -> void:
	var left: Array = c.runs().map(func(r: Array) -> Rect2: return c.rect(r))
	var idle := []
	for i in c.pieces:
		var best := -1
		var most := 0.0
		for j in left.size():
			var shared: float = left[j].intersection(walls[i]).get_area()
			if shared > most:
				most = shared
				best = j
		walls[i] = left.pop_at(best) if best >= 0 else GONE
		if best < 0:
			idle.append(i)
	for i in idle:
		if not left.is_empty():
			walls[i] = left.pop_back()
	for r in left:
		c.pieces.append(walls.size())
		walls.append(r)
		low.append(c.data.low)
		owners.append(c)

func kind_of(i: int) -> String:
	return owners[i].kind if i >= 0 and owners[i] else "concrete"

func is_glass(i: int) -> bool:
	return owners[i] != null and owners[i].kind == "glass"

# Where a shot from a to b first meets something solid, glass included:
# how far along, which wall (-1 for the edge of the room), the face, and where it comes out.
func strike(a: Vector2, b: Vector2, skip: Array) -> Dictionary:
	var best := {}
	var d := b - a
	var t := 2.0
	for i in walls.size():
		if skip.has(i):
			continue
		var k := _slab(a, d, walls[i])
		if k <= 1.0 and k < t:
			t = k
			best = {"t": k, "i": i}
	for axis in 2:
		if absf(b[axis]) > HALF[axis] and absf(d[axis]) > 0.0001:
			var k: float = (signf(d[axis]) * HALF[axis] - a[axis]) / d[axis]
			if k < t:
				t = k
				best = {"t": maxf(k, 0.0), "i": -1, "n": Vector2(-signf(d.x), 0) if axis == 0 else Vector2(0, -signf(d.y))}
	if best.is_empty() or best.i < 0:
		return best
	var w := walls[best.i]
	var p := a + d * t
	# The face is the side it is nearest to, facing the shot.
	var gaps := [absf(p.x - w.position.x), absf(p.x - w.end.x), absf(p.y - w.position.y), absf(p.y - w.end.y)]
	var normals := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
	var least := INF
	for j in 4:
		if gaps[j] < least and normals[j].dot(d) < 0.0:
			least = gaps[j]
			best["n"] = normals[j]
	if not best.has("n"):
		best["n"] = -d.normalized()
	var out := INF
	for axis in 2:
		if absf(d[axis]) > 0.00001:
			out = minf(out, maxf((w.position[axis] - a[axis]) / d[axis], (w.end[axis] - a[axis]) / d[axis]))
	best["out"] = a + d * out
	return best

func damage(i: int, at: Vector2, amount: float, dir: Vector2, normal: Vector2) -> void:
	var c: Node = owners[i] if i >= 0 else null
	if c and c.strike(at, amount, dir, normal):
		_match(c)

func blast(centre: Vector2, radius: float, amount: float) -> void:
	for c in covers:
		if c.blast(centre, radius, amount):
			_match(c)

# Something heavy running into cover of the given kinds.
func smash(at: Vector2, r: float, kinds: Array, amount: float, dir: Vector2) -> void:
	for i in walls.size():
		if owners[i] and kinds.has(owners[i].kind):
			var near := at.clamp(walls[i].position, walls[i].end)
			if near.distance_to(at) < r and (near - at).dot(dir) > 0.0:
				damage(i, near, amount, dir, -dir)

# Is there still cover at i for someone standing at p?
func shelters(i: int, p: Vector2, reach := 1.0) -> bool:
	return i >= 0 and p.distance_to(p.clamp(walls[i].position, walls[i].end)) < reach

func _growth(at: Vector2, size: float) -> void:
	var flesh := B.mat(Color(0.4, 0.07, 0.08), 0.0, 0.35, Color(0.5, 0.03, 0.04), 0.5)
	for i in int(size * 7):
		var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * size
		var r := randf_range(0.25, 0.75) * size * 0.55
		var s := B.ball(self, r, flesh, Vector3(at.x + off.x, r * 0.35, at.y + off.y), 0.8)
		pulsers.append({"n": s, "seed": randf() * TAU})
	for i in 5:
		var a := Vector2(-at.x, -at.y).angle() + randf_range(-0.8, 0.8)
		var prev := Vector3(at.x, 0.25, at.y)
		for j in 9:
			a += randf_range(-0.35, 0.35)
			prev += Vector3(cos(a), -0.02, sin(a)) * size * 0.28
			B.ball(self, 0.2 * size * (1.0 - j / 11.0) * 0.6, flesh, prev, 0.6)
	var l := B.lamp(self, Color(1.0, 0.12, 0.1), 2.2, 6.0 + size * 2.0, Vector3(at.x * 0.9, 1.6, at.y * 0.9))
	flickers.append({"l": l, "e": 2.2, "seed": -1.0})

func _process(delta: float) -> void:
	time += delta
	for i in fogs.size():
		fogs[i].position.x = i * 5.0 + sin(time * 0.07 + i * 2.0) * 5.0
		fogs[i].position.z = i * -4.0 + cos(time * 0.05 + i) * 4.0
	for c in broken:
		c.t -= delta
		if c.t <= 0.0 and fx:
			c.t = randf_range(0.08, 0.2) if randf() < 0.55 else randf_range(1.5, 4.5)
			fx.spray(c.p, Vector3(randf_range(-0.4, 0.4), -0.2, randf_range(-0.4, 0.4)), Color(0.75, 0.85, 1.0), randi_range(8, 18), 6.0, 1.2, 0.6)
			fx.light(c.p, Color(0.6, 0.75, 1.0), 2.5, 5.0, 0.09)
	for p in pulsers:
		p.n.scale = Vector3.ONE * (1.0 + 0.07 * sin(time * 2.2 + p.seed))
	for f in flickers:
		if f.seed < 0.0:
			f.l.light_energy = f.e * (0.8 + 0.2 * sin(time * 2.2)) * float(T.v.lamps)
		else:
			var dip := 0.25 if sin(time * 1.3 + f.seed) + sin(time * 17.0 + f.seed * 3.0) > 1.75 else 1.0
			f.l.light_energy = f.e * dip * float(T.v.lamps)

# Push a circle out of walls and the arena edge.
func resolve(p: Vector2, r: float) -> Vector2:
	p.x = clampf(p.x, -HALF.x + r, HALF.x - r)
	p.y = clampf(p.y, -HALF.y + r, HALF.y - r)
	for w in walls:
		var near := p.clamp(w.position, w.end)
		var d := p - near
		var dist := d.length()
		if dist < r:
			if dist > 0.001:
				p = near + d / dist * r
			else:
				var c := w.get_center()
				var s := p - c
				if absf(s.x) / w.size.x > absf(s.y) / w.size.y:
					p.x = c.x + signf(s.x) * (w.size.x / 2 + r)
				else:
					p.y = c.y + signf(s.y) * (w.size.y / 2 + r)
	return p

# How far along a->b (0..1) the segment first touches a wall, or 2.0 if it does not.
# skip lists low walls that are being fired over.
func ray(a: Vector2, b: Vector2, skip: Array = []) -> float:
	var best := 2.0
	var d := b - a
	for i in walls.size():
		# You can see, and shoot, through glass.
		if not skip.has(i) and not is_glass(i):
			best = minf(best, _slab(a, d, walls[i]))
	if absf(b.x) > HALF.x and absf(d.x) > 0.0001:
		best = minf(best, (signf(d.x) * HALF.x - a.x) / d.x)
	if absf(b.y) > HALF.y and absf(d.y) > 0.0001:
		best = minf(best, (signf(d.y) * HALF.y - a.y) / d.y)
	return best

func all_low() -> Array:
	return range(walls.size()).filter(func(i: int) -> bool: return low[i])

func near_cover(p: Vector2, reach := REACH) -> Array:
	var found := []
	for i in walls.size():
		if low[i] and p.distance_to(p.clamp(walls[i].position, walls[i].end)) < reach:
			found.append(i)
	return found

# The nearest piece of cover within reach, or -1.
func nearest_cover(p: Vector2, reach: float) -> int:
	var best := -1
	for i in walls.size():
		if low[i]:
			var d := p.distance_to(p.clamp(walls[i].position, walls[i].end))
			if d < reach:
				reach = d
				best = i
	return best

# Where to stand so that cover i sits between you and the threat.
func cover_spot(i: int, threat: Vector2, r: float, along := 0.0) -> Vector2:
	var w := walls[i]
	var c := w.get_center()
	var away := c - threat
	# Use a long face.
	var normal := Vector2(0, signf(away.y)) if w.size.x >= w.size.y else Vector2(signf(away.x), 0)
	var tangent := Vector2(absf(normal.y), absf(normal.x))
	var half := w.size / 2
	return c + normal * (absf(normal.dot(half)) + r + 0.05) + tangent * clampf(along, -tangent.dot(half), tangent.dot(half))

# The four sides of a wall you can shelter against: the standing line and its outward normal.
func faces(i: int, r: float) -> Array:
	var w := walls[i]
	var g := w.grow(r + 0.05)
	return [
		{"a": Vector2(w.position.x, g.position.y), "b": Vector2(w.end.x, g.position.y), "n": Vector2.UP},
		{"a": Vector2(w.position.x, g.end.y), "b": Vector2(w.end.x, g.end.y), "n": Vector2.DOWN},
		{"a": Vector2(g.position.x, w.position.y), "b": Vector2(g.position.x, w.end.y), "n": Vector2.LEFT},
		{"a": Vector2(g.end.x, w.position.y), "b": Vector2(g.end.x, w.end.y), "n": Vector2.RIGHT}]

# The best place to take cover. toward is where the player is pushing or looking,
# and threats are the guns to hide from. Returns {} if there is nowhere good.
func best_spot(from: Vector2, toward: Vector2, strict: bool, threats: Array, r: float, reach: float, skip := -1) -> Dictionary:
	var best := {}
	var best_score := INF
	for i in walls.size():
		if i == skip or is_glass(i) or walls[i] == GONE:
			continue
		for face in faces(i, r):
			var p: Vector2 = Geometry2D.get_closest_point_to_segment(from + toward * 1.5, face.a, face.b)
			var d := from.distance_to(p)
			if d > reach or resolve(p, r).distance_to(p) > 0.08 or _tall_between(from, p, i):
				continue
			var along := (p - from).normalized().dot(toward) if d > 0.3 else 0.0
			if strict and along < 0.6:
				continue
			var open := 0
			for t in threats:
				if ray(t, p) > 1.0:
					open += 1
			var score := d * 0.7 - along * 3.5 + open * 2.5
			if threats.is_empty():
				# With nobody about, prefer the side away from where you look.
				score += maxf(0.0, face.n.dot(toward)) * 2.0
			if score < best_score:
				best_score = score
				best = {"i": i, "p": p, "n": face.n, "open": open}
	return best

func _tall_between(a: Vector2, b: Vector2, skip: int) -> bool:
	for i in walls.size():
		if i != skip and not low[i] and _slab(a, b - a, walls[i]) <= 1.0:
			return true
	return false

# A direction toward goal that goes round whatever is in the way.
func steer(from: Vector2, goal: Vector2, r: float) -> Vector2:
	var d := goal - from
	var first := 2.0
	var block := -1
	for i in walls.size():
		var t := _slab(from, d, walls[i].grow(r * 0.9))
		if t < first:
			first = t
			block = i
	if block < 0:
		return d.normalized()
	var g := walls[block].grow(r + 0.2)
	var best := d.normalized()
	var best_len := INF
	for corner in [g.position, g.end, Vector2(g.position.x, g.end.y), Vector2(g.end.x, g.position.y)]:
		if from.distance_to(corner) < 0.3 or _slab(from, corner - from, walls[block].grow(r * 0.85)) <= 1.0:
			continue
		if absf(corner.x) > HALF.x - r or absf(corner.y) > HALF.y - r:
			continue
		var length: float = from.distance_to(corner) + corner.distance_to(goal)
		if length < best_len:
			best_len = length
			best = (corner - from).normalized()
	return best

func _slab(a: Vector2, d: Vector2, w: Rect2) -> float:
	var t0 := 0.0
	var t1 := 1.0
	for i in 2:
		if absf(d[i]) < 0.00001:
			if a[i] < w.position[i] or a[i] > w.end[i]:
				return 2.0
		else:
			var u := (w.position[i] - a[i]) / d[i]
			var v := (w.end[i] - a[i]) / d[i]
			t0 = maxf(t0, minf(u, v))
			t1 = minf(t1, maxf(u, v))
			if t0 > t1:
				return 2.0
	return t0
