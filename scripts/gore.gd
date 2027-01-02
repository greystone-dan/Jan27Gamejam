extends Node3D
# Blood, limp bodies and the solid shapes they fall on. Only rooms with people in them have one.
# Blood drops and splats began as the stand-in from the human enemy lab.
const BODIES := 22   # guts count too
const Blood := preload("res://scripts/human/blood.gd")

var game: Node
var blood: Node3D
var _solid: StaticBody3D
var _solid_of := 0
var _check := 0.0
var _lamps: Array[OmniLight3D] = []   # a dim light left over the latest dead, or the dark swallows them
var _lamp := 0
var leash := 3.0   # how far the next kill's remains may travel before they are reined in

func _ready() -> void:
	blood = Blood.new()
	blood.met = _met
	blood.scale_bits = 1.7
	blood.lift = 0.014
	blood.shine = 0.25
	blood.self_lit = 2.3
	add_child(blood)
	for i in 3:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.78, 0.66)
		lamp.light_energy = 0.0
		lamp.omni_range = 3.8
		lamp.light_volumetric_fog_energy = 0.0
		lamp.visible = false
		add_child(lamp)
		_lamps.append(lamp)
	_solidify()

# ---------------- what bodies fall on ----------------

# The game itself is flat, so its walls and floor become real boxes only for limp bodies.
func _solidify() -> void:
	var level: Node = game.level
	var key := hash([level.walls, level.gaps])
	if _solid and key == _solid_of:
		return
	_solid_of = key
	if _solid:
		_solid.queue_free()
	_solid = StaticBody3D.new()
	_solid.collision_layer = 1
	_solid.collision_mask = 0
	add_child(_solid)
	var half: Vector2 = level.HALF
	# The floor, with the gaps cut out of it.
	var floor_: Array = [Rect2(-half - Vector2(2, 2), half * 2.0 + Vector2(4, 4))]
	for g: Rect2 in level.gaps:
		var left: Array = []
		for r: Rect2 in floor_:
			if not r.intersects(g):
				left.append(r)
				continue
			var x := r.intersection(g)
			left.append(Rect2(r.position, Vector2(r.size.x, x.position.y - r.position.y)))
			left.append(Rect2(Vector2(r.position.x, x.end.y), Vector2(r.size.x, r.end.y - x.end.y)))
			left.append(Rect2(Vector2(r.position.x, x.position.y), Vector2(x.position.x - r.position.x, x.size.y)))
			left.append(Rect2(Vector2(x.end.x, x.position.y), Vector2(r.end.x - x.end.x, x.size.y)))
		floor_ = left.filter(func(r: Rect2) -> bool: return r.size.x > 0.01 and r.size.y > 0.01)
	for r: Rect2 in floor_:
		_box(r, -1.0, 0.0)
	for i in level.walls.size():
		if level.walls[i].position.x < 500.0:
			_box(level.walls[i], 0.0, 1.15 if level.low[i] else 3.4)
	_box(Rect2(-half.x - 1.0, -half.y - 1.0, half.x * 2.0 + 2.0, 1.0), 0.0, 4.0)
	_box(Rect2(-half.x - 1.0, half.y, half.x * 2.0 + 2.0, 1.0), 0.0, 4.0)
	_box(Rect2(-half.x - 1.0, -half.y, 1.0, half.y * 2.0), 0.0, 4.0)
	_box(Rect2(half.x, -half.y, 1.0, half.y * 2.0), 0.0, 4.0)

func _box(r: Rect2, from: float, to: float) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(r.size.x, to - from, r.size.y)
	c.shape = b
	c.position = Vector3(r.get_center().x, (from + to) * 0.5, r.get_center().y)
	_solid.add_child(c)

# ---------------- bodies ----------------

# Takes over someone who has died, or is about to be cut up.
func take(h: Node3D) -> void:
	_solidify()
	h.scale = Vector3.ONE
	h.splattered.connect(splatter)
	h.burst.connect(blood.chunks)
	h.material.set_shader_parameter("fill", 1.8)
	h.add_to_group("gore")

func pool(h: Node3D) -> void:
	get_tree().create_timer(0.8, false).timeout.connect(_pool_now.bind(h.get_instance_id()))

func _pool_now(id: int) -> void:
	var h: Object = instance_from_id(id)
	if h and h.is_inside_tree():
		var at: Vector3 = h.skeleton.global_transform * h._pose(h.bone("hips")).origin
		if at.y < 1.0 and at.y > -0.5:
			_light(Vector3(at.x, 2.3, at.z))
			blood.pool(Vector3(at.x, 0.0, at.z), 1.25, 5.0)

func lamp(at: Vector3) -> void:
	_light(Vector3(at.x, 2.3, at.z))

# It comes up softly, holds while there is something to see, and dies away.
func _light(at: Vector3) -> void:
	var lamp := _lamps[_lamp % _lamps.size()]
	_lamp += 1
	if lamp.has_meta("fade"):
		(lamp.get_meta("fade") as Tween).kill()
	lamp.position = at
	lamp.light_energy = 0.0
	lamp.visible = true
	var fade := lamp.create_tween()
	fade.tween_property(lamp, "light_energy", 1.8, 0.4)
	fade.tween_interval(5.0)
	fade.tween_property(lamp, "light_energy", 0.0, 4.0)
	fade.tween_callback(lamp.hide)
	lamp.set_meta("fade", fade)

# The oldest remains go first.
func _clear_old() -> void:
	var all := get_children().filter(func(n: Node) -> bool: return n.is_in_group("gore") and not n.is_queued_for_deletion())
	for i in all.size():
		if i < all.size() - BODIES or all[i].global_position.y < -12.0:
			all[i].queue_free()

# ---------------- loose things ----------------

# A body in flight, or a half of one, takes crates and drums with it.
func _physics_process(delta: float) -> void:
	if not game.props:
		return
	var things: Array = []
	var asked := false
	for h in get_children():
		if not h.is_in_group("gore") or h.get("limp") == null or h.limp.asleep():
			continue
		_rein(h)
		for part: String in ["pelvis", "chest"]:
			if not h.limp.on[h.limp.names.find(part)]:
				continue
			var at: Vector3 = h.limp.at(part)
			var was: Variant = h.get_meta(part) if h.has_meta(part) else null
			h.set_meta(part, at)
			if was == null:
				continue
			var speed: Vector3 = (at - (was as Vector3)) / delta
			if speed.length() < 2.5:
				continue
			if not asked:
				things = game.props.live()
				asked = true
			for b in things:
				var to: Vector3 = b.global_position - at
				if b.hot <= 0.0 and Vector2(to.x, to.z).length() < b.r + 0.28 and absf(to.y) < b.high * 0.5 + 0.35:
					b.knock((speed.normalized() + to.normalized() * 0.5 + Vector3.UP * 0.3).normalized(), minf(speed.length() * 0.8, 7.0), at)

# Nothing flies out of the picture: past its leash a piece loses the speed that is carrying it away.
func _rein(h: Node) -> void:
	var limp: RefCounted = h.limp
	var i: int = limp.on.find(true)
	if i < 0:
		return
	var at: Vector3 = limp.p[i]
	if not h.has_meta("from"):
		h.set_meta("from", at)
		h.set_meta("leash", leash)
		return
	var from: Vector3 = h.get_meta("from")
	var out := Vector3(at.x - from.x, 0.0, at.z - from.z)
	var far: float = out.length()
	var most: float = h.get_meta("leash")
	var k := clampf((far - most * 0.6) / (most * 0.4), 0.0, 1.0)
	if k <= 0.0:
		return
	out /= far
	var q: PackedVector3Array = limp.q
	var p: PackedVector3Array = limp.p
	for j in p.size():
		var away := Vector3(p[j].x - q[j].x, 0.0, p[j].z - q[j].z).dot(out)
		if away > 0.0:
			q[j] += out * away * 0.3 * k
	limp.q = q

# ---------------- blood ----------------
# The camera stands high, so everything is drawn a size up.

func spray(at: Vector3, direction: Vector3, amount: float) -> void:
	blood.spray(at, direction, amount)

# A blow that does not kill still draws blood: a spurt off the far side, drips under them, and from
# something as heavy as the club, bits.
func struck(at: Vector3, way: Vector3, amount: float) -> void:
	var out := Vector3(way.x, 0, way.z).normalized()
	blood.spray(at + out * 0.18, out + Vector3.UP * 0.45, clampf(amount / 9.0, 1.0, 4.0))
	var floor_ := Vector3(at.x, 0.0, at.z) + out * randf_range(0.5, 1.1)
	splat(floor_, clampf(amount / 60.0, 0.2, 0.55), 0.15)
	if amount >= 14.0:
		blood.chunks(at + out * 0.15, out + Vector3.UP * 0.5, clampi(int(amount / 8.0), 2, 6), 2.4)

# Blown apart: a ring of it thrown out over the floor from where they stood.
func blown(at: Vector3) -> void:
	var from := Vector3(at.x, 0.0, at.z)
	blood.chunks(at, Vector3.UP, 14, 4.5)
	splat(from, 1.1, 0.2)
	for i in 22:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 22.0 + randf_range(-0.2, 0.2))
		var p := from + way * randf_range(0.7, 2.4)
		if not game.level.gap_at(Vector2(p.x, p.z)):
			blood.streak(p, randf_range(0.08, 0.2), Vector3.UP, way * 6.0)
			if i % 4 == 0:
				splat(p + way * 0.25, randf_range(0.25, 0.5), 0.15)
	_light(Vector3(at.x, 2.3, at.z))

# A killing shot goes out the back: a fan of it thrown across the floor behind.
func through(at: Vector3, way: Vector3) -> void:
	way = Vector3(way.x, 0, way.z).normalized()
	var side := Vector3(-way.z, 0, way.x)
	blood.spray(at + way * 0.15, way + Vector3.UP * 0.25, 4.0)
	blood.chunks(at + way * 0.15, way + Vector3.UP * 0.4, 7, 2.6)
	var from := Vector3(at.x, 0.0, at.z)
	for i in 4:
		var far := 0.5 + i * 0.5
		splat(from + way * far + side * randfn(0, 0.12 + 0.06 * i), randf_range(0.55, 0.75) - i * 0.08, 0.12)
	for i in 14:
		var far := randf_range(0.4, 3.0)
		var p := from + way * far + side * randfn(0, 0.14 * far)
		if not game.level.gap_at(Vector2(p.x, p.z)):
			blood.streak(p, randf_range(0.07, 0.17), Vector3.UP, (way * 5.0 + side * randfn(0, 1.0)))

func splatter(at: Vector3, normal: Vector3, speed: float) -> void:
	if speed <= 0.0:
		return
	splat(at, clampf(speed * 0.085, 0.2, 0.8), 0.15, normal)
	for i in mini(6, int(speed * 0.7)):
		var side := Vector3(randfn(0, 0.4), randfn(0, 0.4), randfn(0, 0.4))
		side -= normal * side.dot(normal)
		if normal.y < 0.7 or not game.level.gap_at(Vector2(at.x + side.x, at.z + side.z)):
			blood.streak(at + side, randf_range(0.04, 0.11), normal, side * 6.0 - normal * 2.0)

# On whatever faces `normal`. On a wall it also runs down.
func splat(at: Vector3, size: float, grow := 0.0, normal := Vector3.UP) -> void:
	if normal.y > 0.7 and game.level.gap_at(Vector2(at.x, at.z)):
		return
	blood.splat(at, size, grow, normal)

func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		_solidify()
		_clear_old()

# Where a flying drop or lump has just met the floor or a wall.
func _met(p: Vector3) -> Array:
	if p.y < 0.0:
		if p.y > -3.0 and game.level.gap_at(Vector2(p.x, p.z)):
			return []
		return [Vector3(p.x, 0.0, p.z), Vector3.UP]
	var q := Vector2(p.x, p.z)
	for i in game.level.walls.size():
		var r: Rect2 = game.level.walls[i]
		var tall: float = 1.15 if game.level.low[i] else 3.4
		if p.y < tall and r.has_point(q):
			# out through whichever face is nearest
			var ways := [[q.x - r.position.x, Vector3.LEFT, Vector3(r.position.x, p.y, p.z)],
				[r.end.x - q.x, Vector3.RIGHT, Vector3(r.end.x, p.y, p.z)],
				[q.y - r.position.y, Vector3.FORWARD, Vector3(p.x, p.y, r.position.y)],
				[r.end.y - q.y, Vector3.BACK, Vector3(p.x, p.y, r.end.y)],
				[tall - p.y, Vector3.UP, Vector3(p.x, tall, p.z)]]
			var best: Array = ways[0]
			for w in ways:
				if w[0] < best[0]:
					best = w
			return [best[2], best[1]]
	return []
