extends Node3D
# A small test arena: a dead factory hall.
# Collision is flat: walls are rectangles on the ground plane.
const B := preload("res://scripts/build.gd")
const T := preload("res://scripts/tune.gd")
const Cover := preload("res://scripts/cover.gd")
const Room := preload("res://scripts/room.gd")
const Stone := preload("res://scripts/stone.gd")
const Rubble := preload("res://scripts/rubble.gd")
const Concrete := preload("res://scripts/concrete.gd")
const Factory := preload("res://scripts/factory.gd")
# Half the size of the floor. A level can ask for a bigger one with "half"; see levels.gd.
var HALF := Vector2(19.0, 14.0)

# How close to a low wall you must be to lean over it.
const REACH := 1.25

var walls: Array[Rect2] = []
# Walls that slide when walked into (loose batteries).
var shoved := {}
var low: Array[bool] = []
# The breakable cover each rectangle belongs to, or null for a pillar.
var owners: Array = []
var covers: Array = []
# Breakable kit pieces that are not straight cover (stone.gd).
var stones: Array = []
# Where the rectangle of a destroyed piece goes: far enough away to never matter.
const GONE := Rect2(900, 900, 0.01, 0.01)
var broken: Array = []
var rubble: Node3D
var fogs: Array = []
var fx: Node3D
var room: Node3D
var layout := "arena"
# A level with floors of its own is built as the factory, not the test room.
var floors: Array = []
var base_at := Vector2(-6, -5.35)
var extra: Array = []
var gaps: Array = []
# Solid ground across a gap, once it is pulled out.
var bridges: Array = []
var flickers: Array = []
var time := 0.0
# The level's own light, and how much power the lamps get. See levels.gd.
var mood := {}
var mains := 1.0
var mains_goal := 1.0

func _ready() -> void:
	if floors.is_empty():
		room = Room.new()
	else:
		room = Factory.new()
		room.floors = floors
		room.BASE = base_at
	room.gaps = gaps
	room.mood = mood
	add_child(room)
	rubble = Rubble.new()
	rubble.level = self
	add_child(rubble)
	fx.rubble = rubble
	flickers = room.lamps
	for r in room.blocks:
		walls.append(r)
		low.append(false)
		owners.append(null)
	# Waist-high cover: crouch behind it, shoot over it. Each kind breaks in its own way.
	for c in extra if layout != "arena" else [
		["concrete", Vector2(0, 3.2), Vector2(3.0, 0.7)], ["wood", Vector2(-4.5, -1), Vector2(0.5, 2.72)],
		["concrete", Vector2(4.5, -0.5), Vector2(0.7, 3.0)], ["metal", Vector2(0, -5), Vector2(3.0, 0.7)],
		["wood", Vector2(5.5, -7.5), Vector2(2.72, 0.5)], ["concrete", Vector2(-6, -8), Vector2(2.5, 0.7)],
		["metal", Vector2(-6, 6), Vector2(3.0, 0.7)], ["wood", Vector2(6.5, 7.5), Vector2(2.72, 0.5)],
		["metal", Vector2(11.5, -3), Vector2(0.7, 3.0)], ["concrete", Vector2(-11.5, 1), Vector2(0.7, 3.0)],
		["wood", Vector2(-13, -7), Vector2(2.72, 0.5)], ["concrete", Vector2(13.5, 9), Vector2(2.5, 0.7)],
		["wood", Vector2(0, 9.5), Vector2(2.72, 0.5)], ["metal", Vector2(-12.5, 8.5), Vector2(0.7, 3.0)],
		["concrete", Vector2(14, -8), Vector2(0.7, 2.5)],
		["pillar", Vector2(-2.6, 6.6), Vector2(0.9, 0.9)], ["pillar", Vector2(8.6, -5.2), Vector2(0.9, 0.9)], ["pillar", Vector2(-8.6, -3.6), Vector2(0.9, 0.9)],
		["glass", Vector2(8.3, 1.2), Vector2(0.14, 3.0)], ["glass", Vector2(3.4, -10.2), Vector2(3.0, 0.14)],
		["glass", Vector2(-7.8, 2.2), Vector2(3.0, 0.14)]]:
		add_cover(c[0], c[1], c[2])
	for s: Array in room.stone:
		add_stone(s[0], s[1], s[2], s[3])

	# Torn cables that spit sparks.
	for at in [Vector3(-9, 2.9, -4), Vector3(9, 2.9, 4), Vector3(-3, 2.2, -13.3), Vector3(12, 2.0, -13.3), Vector3(-18.4, 1.8, 6)]:
		broken.append({"p": at, "t": randf_range(0.5, 4.0)})
	_fog()

# Patches of thicker fog drifting low over the floor.
func _fog() -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return # the browser renderer has no fog volumes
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
		m.albedo = Color(0.6, 0.66, 0.68)
		m.density_texture = tex
		m.edge_fade = 0.4
		var v := FogVolume.new()
		v.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		v.size = Vector3(HALF.x * 2.0 + 8.0, 1.6 + i, HALF.y * 2.0 + 8.0)
		v.position = Vector3(i * 5.0, 0.5 + i * 0.2, i * -4.0)
		v.material = m
		add_child(v)
		fogs.append(v)

# A kit piece that breaks under fire and heavy blows, drawn and damaged as cover is.
func add_stone(kind: String, at: Vector2, turn := 0.0, options := {}, clip := Rect2()) -> Node3D:
	# Straight walls and columns standing square break as cover does, a section at a time.
	if clip != Rect2() or not Cover.breaks(kind, turn):
		var s := Stone.new()
		add_child(s)
		s.fx = fx
		s.setup(kind, at, turn, options, clip)
		stones.append(s)
		s.match_walls(self)
		return s
	var along := {"pillar": 1.2, "pillar_round": 1.27, "wall": 4.0, "barrier": 2.4, "block": 1.5}
	var size := Vector2(options.get("long", along[kind]), 0.76)
	if kind.begins_with("pillar"):
		size = Vector2.ONE * float(options.get("wide", 1.0 if kind == "pillar" else 1.1)) * (1.2 if kind == "pillar" else 1.15)
	elif kind == "wall":
		size.y = float(options.get("thick", 0.6)) + 0.16
	if absf(fposmod(turn, 180.0) - 90.0) < 45.0:
		size = Vector2(size.y, size.x)
	return add_cover(Cover.FORMS[kind].kind, at, size, kind, options)

# A piece of the concrete kit that you cannot walk through. See concrete.gd for the kinds.
func add_concrete(kind: String, at: Vector2, turn := 0.0, options := {}) -> Node3D:
	var n := Concrete.piece(kind, self, Vector3(at.x, 0, at.y), turn, options)
	for r in Concrete.rects(n):
		walls.append(r)
		low.append(kind in ["barrier", "block", "steps", "ramp", "rubble", "pipe", "conveyor", "plinth", "wall_broken", "slab_stack", "teeth", "parapet"])
		owners.append(null)
	return n

func add_cover(kind: String, at: Vector2, size: Vector2, form := "", options := {}) -> Node3D:
	var c := Cover.new()
	add_child(c)
	c.fx = fx
	c.setup(kind, at, size, form, options)
	covers.append(c)
	_match(c)
	return c

# A piece of the given kind, standing across the direction you face.
func size_for(kind: String, facing: Vector2) -> Vector2:
	var k: Dictionary = Cover.KINDS[kind]
	return Vector2(k.span, k.thick) if absf(facing.y) >= absf(facing.x) else Vector2(k.thick, k.span)

func mend() -> void:
	rubble.clear()
	fx.clear_pits(AABB(Vector3(-99, -1, -99), Vector3(198, 9, 198)))
	for c in covers + stones:
		c.build()
		_match(c)

# Give each unbroken run of a cover its own rectangle. A rectangle keeps its index while any
# of it stands, because robots remember which one they are behind.
func _match(c: Node) -> void:
	if c.has_method("match_walls"):
		c.match_walls(self)
		return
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
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(0.001)
	for i in walls.size():
		if not box.intersects(walls[i]) or skip.has(i):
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
	var kind := kind_of(i)
	if kind != "glass":
		fx.pit(Vector3(at.x, randf_range(0.5, 0.95) if i >= 0 and low[i] else 0.95 + randf_range(-0.16, 0.16), at.y), normal, i,
			{"metal": fx.METAL, "wood": fx.WOOD}.get(kind, fx.STONY), randf_range(0.34, 0.56) * (0.65 if amount < 15.0 else 1.0) * (0.5 if kind == "metal" else 1.0))
	if c and c.strike(at, amount, dir, normal):
		_match(c)

func blast(centre: Vector2, radius: float, amount: float) -> void:
	rubble.shove(Vector3(centre.x, 0.3, centre.y), 9.0, radius * 1.6)
	_spall(centre, radius)
	for c in covers + stones:
		if c.blast(centre, radius, amount):
			_match(c)

# A blast against something that stays standing still tears pieces off its face.
func _spall(centre: Vector2, radius: float) -> void:
	var torn := 0
	for i in walls.size():
		if owners[i] or torn >= 4:
			continue
		var near := centre.clamp(walls[i].position, walls[i].end)
		var d := near.distance_to(centre)
		if d > radius * 0.75 or d < 0.05:
			continue
		torn += 1
		var out := (centre - near) / d
		var high := 0.35 if low[i] else randf_range(0.5, 1.4)
		var at := Vector3(near.x + out.x * 0.16, high, near.y + out.y * 0.16)
		var way := Vector3(out.x, 0.2, out.y)
		rubble.shatter(Transform3D(Basis.from_euler(Vector3(0, randf() * TAU, 0)), at), Vector3(0.6, 0.42, 0.28), 8, way * 3.0 * (1.0 - d / radius), 1.8)
		fx.concrete_dust(at, way, 0.9, 0.8)

# Something heavy running into cover of the given kinds.
func smash(at: Vector2, r: float, kinds: Array, amount: float, dir: Vector2) -> void:
	for i in walls.size():
		if owners[i] and kinds.has(owners[i].kind):
			var near := at.clamp(walls[i].position, walls[i].end)
			if near.distance_to(at) < r and (near - at).dot(dir) > 0.0:
				damage(i, near, amount, dir, -dir)

# How high the ground is here: the top of low cover, or the floor.
func top_at(p: Vector2) -> float:
	for i in walls.size():
		if low[i] and walls[i].has_point(p):
			return 1.15
	return 0.0

# Is there still cover at i for someone standing at p?
func shelters(i: int, p: Vector2, reach := 1.0) -> bool:
	return i >= 0 and p.distance_to(p.clamp(walls[i].position, walls[i].end)) < reach

# How badly a blast has rattled the lamps, 1 and falling.
var shaken := 0.0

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
	mains = move_toward(mains, mains_goal, delta * 0.5)
	# Coming on, the lamps stutter.
	var power := float(T.v.lamps) * mains * (randf_range(0.3, 1.0) if mains < mains_goal else 1.0)
	shaken = maxf(0.0, shaken - delta * 0.8)
	for i in flickers.size():
		var f: Dictionary = flickers[i]
		var dip := 1.0
		if f.seed >= -1.5 and f.seed < 0.0:
			dip = 0.8 + 0.2 * sin(time * 2.2)
		elif f.seed >= 0.0 and sin(time * 1.3 + f.seed) + sin(time * 17.0 + f.seed * 3.0) > 1.75:
			dip = 0.25
		# A blast rattles every lamp in the room for a second.
		if shaken > 0.02 and sin(time * 47.0 + i * 5.1) + sin(time * 83.0 + i * 2.3) > 1.7 - shaken * 2.2:
			dip *= 0.12
		f.l.light_energy = f.e * dip * power

# Push a circle out of walls and the arena edge.
func gap_at(p: Vector2) -> bool:
	for r: Rect2 in bridges:
		if r.has_point(p):
			return false
	for g: Rect2 in gaps:
		if g.has_point(p):
			return true
	return false

# flying: passes over anything low.
func resolve(p: Vector2, r: float, flying := false) -> Vector2:
	p.x = clampf(p.x, -HALF.x + r, HALF.x - r)
	p.y = clampf(p.y, -HALF.y + r, HALF.y - r)
	for i in walls.size():
		if flying and low[i]:
			continue
		var w := walls[i]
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
	# Pushed out of one thing and into another, in a tight corner: take the nearest free spot.
	if _inside(p, 0.0, flying):
		for k in range(1, 25):
			for turn in 12:
				var at := p + Vector2.from_angle(turn * TAU / 12.0) * k * 0.15
				if not _inside(at, r * 0.95, flying):
					return at
	return p

func _inside(p: Vector2, r: float, flying: bool) -> bool:
	if absf(p.x) > HALF.x - r or absf(p.y) > HALF.y - r:
		return true
	for i in walls.size():
		if not (flying and low[i]) and walls[i].grow(r).has_point(p):
			return true
	return false

# How far along a->b (0..1) the segment first touches a wall, or 2.0 if it does not.
# skip lists low walls that are being fired over.
func ray(a: Vector2, b: Vector2, skip: Array = []) -> float:
	var best := 2.0
	var d := b - a
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(0.001)
	for i in walls.size():
		# You can see, and shoot, through glass. Most walls are nowhere near, so that comes first.
		if box.intersects(walls[i]) and not skip.has(i) and not is_glass(i):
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
func best_spot(from: Vector2, toward: Vector2, strict: bool, threats: Array, r: float, reach: float, skip := -1, allowed := Callable()) -> Dictionary:
	var best := {}
	var best_score := INF
	for i in walls.size():
		var w := walls[i]
		if from.distance_to(from.clamp(w.position, w.end)) > reach + r + 0.5 or i == skip or is_glass(i) or w == GONE:
			continue
		for face in faces(i, r):
			var p: Vector2 = Geometry2D.get_closest_point_to_segment(from + toward * 1.5, face.a, face.b)
			var d := from.distance_to(p)
			if d > reach or resolve(p, r).distance_to(p) > 0.08 or _tall_between(from, p, i) or gap_at(p):
				continue
			if allowed.is_valid() and not allowed.call(p):
				continue
			# Not outside the room, and not through something too tall to hop.
			if absf(p.x) > HALF.x - r + 0.05 or absf(p.y) > HALF.y - r + 0.05 or (not low[i] and _slab(from, p - from, walls[i]) <= 1.0):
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
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(0.001)
	for i in walls.size():
		if i != skip and not low[i] and box.intersects(walls[i]) and _slab(a, b - a, walls[i]) <= 1.0:
			return true
	return false

# A direction toward goal that goes round whatever is in the way, however many things that is.
# The floor is a grid of half metre squares, one grid for each width of walker, made again when a wall
# comes or goes. Ways found are kept for a moment, since a walker asks every frame.
const CELL := 0.5
var _maps := {}
var _maps_of := 0
var _ways := {}
var _ways_from := 0

# The whole way from one place to another, round whatever is in the way.
func route(from: Vector2, goal: Vector2, r: float) -> PackedVector2Array:
	var map := _map(r)
	return map.get_point_path(_free_cell(map, from), _free_cell(map, goal), true)

func steer(from: Vector2, goal: Vector2, r: float) -> Vector2:
	if _walkable(from, goal, r):
		return (goal - from).normalized()
	var now := Time.get_ticks_msec()
	if now - _ways_from > 400 or _ways.size() > 400:
		_ways.clear()
		_ways_from = now
	var map := _map(r)
	var a := _free_cell(map, from)
	var b := _free_cell(map, goal)
	var key := [a, b, map]
	if not _ways.has(key):
		_ways[key] = map.get_point_path(a, b, true)
	var way: PackedVector2Array = _ways[key]
	# Make for the furthest corner he can walk straight to.
	for i in range(mini(way.size() - 1, 24), 0, -1):
		if (i % 2 == 0 or i < 4) and _walkable(from, way[i], r):
			return (way[i] - from).normalized()
	if way.size() > 1:
		return (way[1] - from).normalized()
	return (goal - from).normalized()

func _walkable(from: Vector2, to: Vector2, r: float) -> bool:
	for w in walls:
		if _slab(from, to - from, w.grow(r * 0.9)) <= 1.0:
			return false
	for g: Rect2 in gaps:
		if _slab(from, to - from, g.grow(0.1)) <= 1.0:
			if bridges.is_empty():
				return false
			# A bridge is the way over: look at the ground under each step of the line.
			var steps := int(from.distance_to(to) / 0.25) + 1
			for i in steps + 1:
				if gap_at(from.lerp(to, float(i) / steps)):
					return false
	return true

func _map(r: float) -> AStarGrid2D:
	var made_of := hash([walls, gaps, bridges])
	if made_of != _maps_of:
		_maps_of = made_of
		_maps.clear()
		_ways.clear()
	var wide := 0.5 if r < 0.7 else 0.95
	if _maps.has(wide):
		return _maps[wide]
	var map := AStarGrid2D.new()
	var half := Vector2i((HALF / CELL).ceil())
	map.region = Rect2i(-half, half * 2 + Vector2i.ONE)
	map.cell_size = Vector2(CELL, CELL)
	map.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	map.update()
	for w: Rect2 in walls:
		_block(map, w.grow(wide))
	for g: Rect2 in gaps:
		_block(map, g.grow(0.15))
	# Squares on a bridge, clear of its edges, are floor again.
	for b: Rect2 in bridges:
		var over := b.grow_individual(-0.3, 0.3, -0.3, 0.3)
		for x in range(int(ceil(over.position.x / CELL)), int(floor(over.end.x / CELL)) + 1):
			for y in range(int(ceil(over.position.y / CELL)), int(floor(over.end.y / CELL)) + 1):
				var c := Vector2i(x, y)
				var p := Vector2(c) * CELL
				if map.is_in_boundsv(c) and not walls.any(func(w: Rect2) -> bool: return w.grow(wide).has_point(p)):
					map.set_point_solid(c, false)
	_maps[wide] = map
	return map

func _block(map: AStarGrid2D, area: Rect2) -> void:
	var from := Vector2i((area.position / CELL).ceil())
	var to := Vector2i((area.end / CELL).floor())
	var cells := Rect2i(from, to - from + Vector2i.ONE)
	if cells.size.x > 0 and cells.size.y > 0 and cells.intersects(map.region):
		map.fill_solid_region(cells.intersection(map.region), true)

# The open square nearest to a place.
func _free_cell(map: AStarGrid2D, p: Vector2) -> Vector2i:
	var at := Vector2i((p / CELL).round()).clamp(map.region.position, map.region.end - Vector2i.ONE)
	if not map.is_point_solid(at):
		return at
	for ring in range(1, 7):
		var best := at
		var far := INF
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				var c := at + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == ring and map.is_in_boundsv(c) and not map.is_point_solid(c) and (Vector2(c) * CELL).distance_squared_to(p) < far:
					far = (Vector2(c) * CELL).distance_squared_to(p)
					best = c
		if far < INF:
			return best
	return at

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
