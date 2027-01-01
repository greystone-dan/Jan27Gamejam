extends Node3D
# The power cable that feeds the robot, from the winch at the base to the clamp on his back. The
# last of it is drawn by his arm (arm.gd), where it runs on as the loop and into his head.
# Its route is the shortest line round everything the robot has walked past: a list of corners,
# which grows when the cord catches on one and shrinks when you walk back round it.
# That route decides how far you can go and what the cable is wrapped round. The cable you see is
# a physical rope (rope.gd) between the same two ends, round the same solids. The winch at the
# base pays it out as you pull, and takes up what you leave lying about.
const T := preload("res://scripts/tune.gd")
const Rope := preload("res://scripts/rope.gd")
const MOST := 500
const GAP := 0.1
const POLES := 10000
const TAIL := 4 # pieces at the robot's end that the arm draws

# What the base winch has to know: it was made to read a rope arm.
class Reel extends Node3D:
	var base := Vector3.ZERO
	var base_mark := 0.0
	var base_tension := 0.0
	var left := 17.0
	func spare() -> float:
		return left

var game: Node
var socket := Vector2.ZERO
var corners: Array[Vector2] = []
var end := Vector2.ZERO
var taut := 0.0
var _skin: ShaderMaterial
var strain := 0.0
# How many robots have fallen over the cable.
var tripped := 0
var winch: Node3D
var reel := Reel.new()
var was_taut := false
var beacon: OmniLight3D
# Braced: the winch on your back locks, so the cable stays at this length and pulls tight.
var braced := false
var lock := 0.0
# Counts down after something last bit the cable.
var sick := 0.0
# A shake running down the cable from you toward the base: how far it has got, and how hard.
var wave := -1.0
var wave_push := 0.0
var wave_wait := 0.0
# Reeling in a dead robot
var pulling := false
# Carrying a charge: whatever touches it gets it.
var live := false
var charge := 1.0
var _hum := 0.0
var pull_wait := 0.0
var pull_speed := 0.0
var _links: MultiMesh
var _beads: MultiMesh
var cable := Rope.new()
var _winding := false
# The route length it was last pulled tight at. It rests there until you move.
var _snug := -1.0
# How long it has been pulled tighter than it can go: then it has caught on something the route has not.
var _wrong := 0.0
var relaid := 0
var _seen: Array = []
# Low things he went over the top of: the cable lies across them and does not catch on them.
# By wall number; what only the cable minds (poles) counts on from POLES.
var over: Array[int] = []
var _poles: Array = []
var _bumps: Array = []
var _snags: Array = []
var _drawn := 0
var _drawn_size := 0
var _drawn_thick := 0.0
var _frame := 0
var _time := 0.0

func _ready() -> void:
	cable.pin_end = true
	# The only light left on a dead robot.
	beacon = preload("res://scripts/build.gd").lamp(self, Color(1.0, 0.08, 0.03), 0.0, 5.0, Vector3.ZERO)
	var hose := CylinderMesh.new()
	hose.top_radius = 1.0
	hose.bottom_radius = 1.0
	hose.height = 1.0
	hose.radial_segments = 10
	hose.rings = 1
	_skin = ShaderMaterial.new()
	_skin.shader = preload("res://shaders/cord.gdshader")
	add_child(reel)
	_links = _many(hose, _skin, 0)
	_links.use_custom_data = true
	_links.instance_count = MOST
	# Collars with a strip of light, where sections of cable join.
	var bead := CylinderMesh.new()
	bead.top_radius = 1.25
	bead.bottom_radius = 1.25
	bead.height = 0.05
	bead.radial_segments = 10
	bead.rings = 1
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.vertex_color_use_as_albedo = true
	_beads = _many(bead, lit, 0)
	_beads.use_colors = true
	_beads.instance_count = MOST / 4

func _many(mesh: Mesh, m: Material, count: int) -> MultiMesh:
	mesh.surface_set_material(0, m) if mesh is ArrayMesh else mesh.set("material", m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 15, 80))
	add_child(n)
	return mm

func on() -> bool:
	return game.cord_on

func longest() -> float:
	var room: float = game.puzzle.cable()
	return float(T.v.cord_length) * (room / float(T.defaults.cord_length) if room > 0.0 else 1.0) + float(game.spool)

# How far it lets you go right now.
func limit() -> float:
	var most: float = longest() - game.hook.taken()
	return minf(most, lock) if braced else most

func brace(hold_it: bool) -> void:
	if hold_it and not braced:
		lock = maxf(2.0, used())
		strain = 0.7
		game.sfx.play("cord", -6.0, 1.3)
	braced = hold_it

# The stretches between bends, as [from, to].
func legs() -> Array:
	var found := []
	var from := socket
	for c in corners:
		found.append([from, c])
		from = c
	found.append([from, end])
	return found

# The nearest part of the cable that is not right behind the robot.
func nearest(p: Vector2) -> Vector2:
	var best := Vector2.INF
	for i in range(0, cable.p.size(), 2):
		var at := Vector2(cable.p[i].x, cable.p[i].z)
		if at.distance_squared_to(end) > 6.25 and (best == Vector2.INF or at.distance_squared_to(p) < best.distance_squared_to(p)):
			best = at
	return best

# Send power down it, or cut it off. It lasts a few seconds and then has to build up again.
func power() -> void:
	if not on():
		return
	if live:
		live = false
		game.sfx.play("click", -2.0, 0.6)
	elif charge > 0.15:
		live = true
		strain = 1.0
		game.sfx.play("spawn", -3.0, 1.9)
		game.sfx.play("glass_tick", 0.0, 0.4)
		game.camera_kick(Vector2.ZERO, 0.12)
		for i in 5:
			_crackle()
	else:
		game.hud.say("CHARGING", 0.6)
		game.sfx.play("click", -4.0, 0.4)

func _run_power(delta: float) -> void:
	if not live:
		charge = minf(1.0, charge + delta / float(T.v.live_rest))
		return
	charge -= delta / float(T.v.live_time)
	_hum -= delta
	if _hum <= 0.0:
		_hum = 0.11
		game.sfx.play("glass_tick", -17.0, 0.35, 0.2)
	if randf() < delta * (8.0 + used()):
		_crackle()
	if charge <= 0.0:
		charge = 0.0
		live = false
		game.sfx.play("click", 0.0, 0.4)
		game.fx.smoke(game.player.plug(), 0.6, 0.8)

# A spark jumping along the surface.
func _crackle() -> void:
	if cable.p.size() < 8:
		return
	var i := randi() % (cable.p.size() - 5)
	var up := Vector3(randf_range(-0.15, 0.15), randf_range(0.1, 0.45), randf_range(-0.15, 0.15))
	game.fx.arc(cable.p[i], cable.p[i + 2] + up, 0.05, 0.018)
	game.fx.arc(cable.p[i + 2] + up, cable.p[i + 4], 0.05, 0.018)

# Is this stretch tied off at both ends?
func _tied(leg: Array) -> bool:
	var ends := 0
	for p: Vector2 in leg:
		for d in game.puzzle.cleats:
			if d.fast and p.distance_to(d.p) < 0.62:
				ends += 1
				break
	return ends == 2 and leg[0].distance_to(leg[1]) > 1.2

# A tight cable trips and burns whatever it touches, and a live one shocks it, tight or not.
func sweep() -> void:
	_catch_feet()
	var near := 0.3 if live else 0.12
	var all := braced or live
	var found := [] if all else legs().filter(_tied)
	if not all and found.is_empty():
		return
	for e in game.enemies.duplicate():
		if e.dead or e.type in ["barrel", "assembler"] or e.shocked > 0.0:
			continue
		var at := Vector2.INF
		if all:
			at = _touching(e.pos2, e.radius + near)
		for leg in found:
			var on_leg := Geometry2D.get_closest_point_to_segment(e.pos2, leg[0], leg[1])
			if on_leg.distance_to(e.pos2) < e.radius + near:
				at = on_leg
		if at == Vector2.INF or (not live and at.distance_to(end) < 0.6):
			continue
		e.shocked = 0.45 if all else 0.9
		var heading: Vector2 = e.vel
		game.zap(e, at)
		if heading.length() > 0.6 and e.wary <= 0.0:
			e.fall(heading, FALLS.get(e.type, 1.0))
		if live:
			game.fx.arc(Vector3(at.x, 0.15, at.y), Vector3(e.pos2.x, 1.0, e.pos2.y), 0.1, 0.03)
			game.arc_from(e, float(T.v.cord_shock) * 0.5)
		strain = 1.0

# Seconds on the ground, by robot.
const FALLS := {"scrapper": 0.95, "gunner": 1.3, "loader": 1.7}

# A robot that walks over the cable catches its feet on it, loose or tight.
func _catch_feet() -> void:
	for e in game.enemies:
		if e.dead or not FALLS.has(e.type) or e.wary > 0.0 or e.down > 0.0 or e.grabbed or e.born > 0.0 or e.position.y > e.height + 0.25:
			continue
		var speed: float = e.vel.length()
		if speed < 0.6:
			continue
		var way: Vector2 = e.vel / speed
		var a: Vector2 = e.pos2 - way * 0.1
		var b: Vector2 = e.pos2 + way * (0.2 + e.radius * 0.4)
		for i in range(2, cable.p.size() - 2, 2):
			var u := cable.p[i - 2]
			if u.y > 0.5 or absf(u.x - a.x) > 1.5 or absf(u.z - a.y) > 1.5:
				continue
			var v := cable.p[i]
			var hit = Geometry2D.segment_intersects_segment(a, b, Vector2(u.x, u.z), Vector2(v.x, v.z))
			# Not the last bit behind his heels: that swings about too much to be fair.
			if v.y > 0.5 or hit == null or end.distance_to(hit) < 0.9:
				continue
			e.fall(e.vel, FALLS[e.type])
			tripped += 1
			# The cable is dragged along by the foot, and he feels the tug.
			cable.wake(maxi(1, i - 8))
			for k in range(maxi(1, i - 6), mini(cable.p.size() - 1, i + 6)):
				cable.q[k] -= Vector3(way.x, 0.25, way.y) * 0.07 * (1.0 - absf(k - i + 1) / 7.0)
			strain = maxf(strain, 0.6)
			game.sfx.play("cord", -4.0, 0.8)
			break

# Where the cable itself touches something this big, or INF.
func _touching(p: Vector2, reach: float) -> Vector2:
	for v in cable.p:
		if v.y < 1.6 and absf(v.x - p.x) < reach and absf(v.z - p.y) < reach and Vector2(v.x, v.z).distance_to(p) < reach:
			return Vector2(v.x, v.z)
	return Vector2.INF

# Flick the cable: a hump runs along it and knocks off whatever it passes under.
func shake(flick: Vector2) -> void:
	if wave_wait > 0.0 or used() < 3.0:
		return
	var along := (end - _last()).normalized()
	wave = 0.0
	wave_wait = 0.45
	wave_push = clampf(flick.length() * 0.35, 0.5, 1.5) * (signf(along.cross(flick)) if absf(along.cross(flick)) > 0.05 else 1.0)
	strain = maxf(strain, 0.3)
	game.sfx.play("dash", -6.0, 0.7)
	game.sfx.play("cord", -9.0, 1.5)

func _run_wave(delta: float) -> void:
	wave_wait -= delta
	if wave < 0.0:
		return
	wave += delta * 26.0
	if wave > used():
		wave = -1.0
		return
	var at := point_back(wave)
	# The hump throws up each piece of the cable as it goes by.
	var n := cable.p.size()
	var k := n - 2 - int(wave / cable.seg)
	if k > 2:
		cable.wake(k - 10)
		var flat := (cable.p[k + 1] - cable.p[k - 1]).cross(Vector3.UP).normalized()
		for i in range(k - 1, k + 2):
			cable.push(i, flat * wave_push * 4.5 + Vector3.UP * (2.5 + 2.5 * absf(wave_push)))
	for e in game.enemies.duplicate():
		if not e.dead and not e.type in ["barrel", "assembler"] and e.shocked <= 0.0 and e.pos2.distance_to(at) < e.radius + 1.0 and wave > 1.0:
			e.shocked = 0.5
			game.zap(e, at)
			e.push += (e.pos2 - at).normalized() * 9.0

# The point this far along the cable from the robot.
func point_back(far: float) -> Vector2:
	var from := end
	for i in range(corners.size(), -1, -1):
		var to: Vector2 = corners[i - 1] if i > 0 else socket
		var d := from.distance_to(to)
		if far <= d:
			return from.move_toward(to, far)
		far -= d
		from = to
	return socket

# Which way to go to follow the cable home, slipping round the corner it is caught on.
func inward() -> Vector2:
	var to := _last()
	if corners.is_empty() or end.distance_to(to) > 0.8:
		return (to - end).normalized()
	var prev: Vector2 = corners[-2] if corners.size() > 1 else socket
	var inner := (prev - to).normalized() + (end - to).normalized()
	var outer := -inner.normalized() if inner.length() > 0.01 else (to - end).orthogonal().normalized()
	return (to + outer * 0.5 + (prev - to).normalized() * 0.6 - end).normalized()

# ---------------- the route ----------------

func _fixed() -> float:
	var sum := 0.0
	var from := socket
	for c in corners:
		sum += from.distance_to(c)
		from = c
	return sum

func _last() -> Vector2:
	return corners[-1] if corners.size() else socket

func used() -> float:
	return _fixed() + _last().distance_to(end)

func left() -> float:
	return maxf(0.0, longest() - used())

# Could the robot stand at p without pulling the cord past its length?
func reaches(p: Vector2) -> bool:
	return not on() or _fixed() + _last().distance_to(p) <= limit()

func reset(p: Vector2) -> void:
	corners.clear()
	cable.p.clear()
	over.clear()
	_furnish()
	end = p
	pulling = false
	braced = false
	taut = 0.0
	was_taut = false

# Move the robot's end, catching on any corner the cord sweeps over.
func follow(p: Vector2) -> void:
	_climb(p)
	if p.distance_to(end) > 0.0005:
		var path: Array[Vector2] = [socket]
		path.append_array(corners)
		path.append(end)
		path.append(p)
		end = p
		corners = _tighten(path)
	elif _frame % 10 == 0 and corners.size():
		# Cover may have been shot away.
		var path: Array[Vector2] = [socket]
		path.append_array(corners)
		path.append(end)
		corners = _tighten(path)

func _tighten(path: Array[Vector2]) -> Array[Vector2]:
	for turn in 6:
		var changed := false
		var i := path.size() - 2
		while i >= 1:
			var b := path[i]
			if _holds(path[i - 1], b, path[i + 1]):
				i -= 1
				continue
			var round_: Array[Vector2] = _round(path[i - 1], b, path[i + 1])
			path.remove_at(i)
			for k in round_.size():
				path.insert(i + k, round_[k])
			changed = true
			i -= 1
		if not changed:
			break
	return path.slice(1, path.size() - 1)

func _solids() -> Array:
	return _snags if _snags.size() else game.level.walls

func _solid(i: int) -> Rect2:
	return _poles[i - POLES] if i >= POLES else game.level.walls[i]

# What stands in the room that only the cable minds: thin poles it bends round, and low plates it lies on.
func _furnish() -> void:
	_poles.clear()
	_bumps.clear()
	var z: Node = game.puzzle
	for r in z.rings:
		_poles.append(Rect2(r.p - Vector2(0.06, 0.06), Vector2(0.12, 0.12)))
	for q in z.pulleys:
		for x in [-0.75, 0.75]:
			_poles.append(Rect2(q.p + Vector2(x - 0.07, -0.57), Vector2(0.14, 0.14)))
	for d in z.sockets:
		if not d.has("base"):
			_bumps.append([d.p, 0.34, 0.37])
			_bumps.append([d.p, 0.66, 0.08])
	for d in z.cleats:
		_bumps.append([d.p, 0.75, 0.07])
	for d in z.plates:
		_bumps.append([d.p, 1.0, 0.08])
	if z.pad.has("p"):
		_bumps.append([z.pad.p, 1.3, 0.11])

# Going over the top of something low takes the cable over with him. It stays across it until the
# cable has slid off the end or he has gone back round.
func _climb(p: Vector2) -> void:
	var walls: Array = game.level.walls
	for i in walls.size():
		if game.level.low[i] and not i in over and walls[i] != game.level.GONE and game.level._slab(end, p - end, walls[i].grow(0.2)) <= 1.0:
			over.append(i)
	for i in _poles.size():
		if not i + POLES in over and game.level._slab(end, p - end, _poles[i].grow(GAP + 0.01)) <= 1.0:
			over.append(i + POLES)
	if over.size():
		over = over.filter(func(i: int) -> bool: return _across(i, p))
	_snags = walls.duplicate()
	_snags.append_array(_poles)
	for i in over:
		_snags[i - POLES + walls.size() if i >= POLES else i] = game.level.GONE

func _across(i: int, p: Vector2) -> bool:
	var r := _solid(i)
	if r == game.level.GONE:
		return false
	if r.grow(0.25).has_point(p):
		return true
	var g := r.grow(GAP)
	var from := socket
	for c in corners + ([p] as Array[Vector2]):
		if game.level._slab(from, c - from, g) <= 1.0:
			return true
		from = c
	for v in cable.p:
		if r.has_point(Vector2(v.x, v.z)):
			return true
	return false

func _top(i: int) -> float:
	if i >= POLES:
		return 9.0
	if game.level.owners[i]:
		return game.level.owners[i].data.high
	return 0.66 if game.level.walls[i].size.x < 0.6 else 1.05

# Is b a corner that the cord is really bent round?
func _holds(a: Vector2, b: Vector2, c: Vector2) -> bool:
	var to_a := (a - b).normalized()
	var to_c := (c - b).normalized()
	var inner := to_a + to_c
	if to_a == Vector2.ZERO or to_c == Vector2.ZERO:
		return false
	# Almost straight: it has only just caught, so which way it bends is not clear yet.
	var straight := inner.length() < 0.002
	inner = inner.normalized() * 0.03
	for w in _solids():
		if w == game.level.GONE:
			continue
		var g: Rect2 = w.grow(GAP)
		if g.grow(0.01).has_point(b) and (straight or g.has_point(b + inner)) and _is_corner(g, b):
			return true
	return false

func _is_corner(g: Rect2, p: Vector2) -> bool:
	return (absf(p.x - g.position.x) < 0.005 or absf(p.x - g.end.x) < 0.005) and (absf(p.y - g.position.y) < 0.005 or absf(p.y - g.end.y) < 0.005)

# The way from a to c once b lets go: round any corner inside the triangle.
func _round(a: Vector2, b: Vector2, c: Vector2) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var area := (b - a).cross(c - a)
	if absf(area) < 0.00001:
		return found
	var toward := (b - (a + c) / 2.0)
	var across := (c - a).orthogonal().normalized() if a.distance_to(c) > 0.001 else toward.normalized()
	if across.dot(toward) < 0.0:
		across = -across
	var box := Rect2(a, Vector2.ZERO).expand(b).expand(c)
	for w in _solids():
		if w == game.level.GONE:
			continue
		var g: Rect2 = w.grow(GAP)
		if not g.intersects(box, true):
			continue
		for p: Vector2 in [g.position, g.end, Vector2(g.position.x, g.end.y), Vector2(g.end.x, g.position.y)]:
			if p.distance_to(a) < 0.002 or p.distance_to(c) < 0.002 or p.distance_to(b) < 0.002:
				continue
			# It only catches if the solid part is on the side the cord is moving to.
			if Geometry2D.point_is_inside_triangle(p, a, b, c) and not g.has_point(p + across * 0.03):
				found.append(p)
	if found.is_empty():
		return found
	var hull := PackedVector2Array(found)
	hull.append(a)
	hull.append(c)
	hull = Geometry2D.convex_hull(hull)
	hull.remove_at(hull.size() - 1)
	var n := hull.size()
	var at := hull.find(a)
	var to := hull.find(c)
	if at < 0 or to < 0:
		return found if found.size() == 1 else [] as Array[Vector2]
	# One way round goes straight from a to c; the other goes by the corners.
	for way in [1, -1]:
		var chain: Array[Vector2] = []
		var k := posmod(at + way, n)
		while k != to:
			chain.append(hull[k])
			k = posmod(k + way, n)
		if chain.size():
			return chain
	return [] as Array[Vector2]

# ---------------- holding the robot back ----------------

# How much of its speed the robot keeps while hauling this much cord.
func pace() -> float:
	if not on():
		return 1.0
	return clampf(1.0 - float(T.v.cord_drag) * (used() / 60.0 + corners.size() * 0.08), 0.35, 1.0)

# Slow the last stretch, in the direction that pulls.
func soften(vel: Vector2) -> Vector2:
	if not on():
		return vel
	var out := (end - _last()).normalized()
	var pull := vel.dot(out)
	if pull <= 0.0:
		return vel
	var near := clampf(left() / maxf(0.01, float(T.v.cord_give)), 0.0, 1.0) if not braced else 1.0
	return vel - out * pull * (1.0 - near) * 0.75

# Where the robot ends up, given where it wanted to be.
func hold(p: Vector2, vel: Vector2) -> Vector2:
	if not on():
		return p
	follow(p)
	var over := used() - limit()
	if over > 0.0:
		var back := _last() - p
		for i in 2:
			p = game.level.resolve(p + back.normalized() * clampf(used() - limit(), 0.0, back.length()), 0.45)
			follow(p)
		if not was_taut:
			was_taut = true
			var hit := vel.dot(-back.normalized())
			if hit > 3.0:
				strain = 1.0
				game.sfx.play("clank", -4.0, 0.55)
				game.sfx.play("cord", -3.0, clampf(1.3 - hit * 0.02, 0.7, 1.2))
				game.camera_kick(back.normalized() * minf(0.7, hit * 0.03), minf(0.45, hit * 0.018))
	elif limit() - used() > 0.6:
		was_taut = false
	return p

# ---------------- reeling in ----------------

func pull_in() -> void:
	live = false
	braced = false
	pulling = true
	pull_wait = float(T.v.reel_wait)
	pull_speed = 0.0

# Drags the robot back along the cord. True once it is home.
func haul(delta: float, hurry: bool) -> bool:
	if not on():
		return pulling and _tick(delta * 2.0)
	if _tick(delta):
		if pull_speed == 0.0:
			strain = 1.0
			game.sfx.play("cord", 0.0, 0.8)
			game.sfx.play("clank", -3.0, 0.45)
			game.camera_kick(Vector2.ZERO, 0.3)
		pull_speed = move_toward(pull_speed, float(T.v.reel_speed) * (3.0 if hurry else 1.0), delta * 30.0)
		var go := pull_speed * delta
		while go > 0.0:
			var to := _last()
			var d := end.distance_to(to)
			if d > go:
				end = end.move_toward(to, go)
				break
			go -= d
			end = to
			if corners.is_empty():
				return true
			corners.pop_back()
			game.sfx.play("clank", -10.0, 0.7, 0.2)
		if randf() < delta * 30.0:
			game.fx.spray(Vector3(end.x, 0.1, end.y), Vector3(0, 0.7, 0), Color(1.0, 0.6, 0.2), 3, 5.0, 0.9, 0.3)
		if randf() < delta * 7.0:
			game.fx.smoke(Vector3(end.x, 0.2, end.y), 0.7, 0.7)
		game.sfx.play("click", -12.0, 0.5, 0.1, 55)
	return end.distance_to(socket) < 0.3

func _tick(delta: float) -> bool:
	pull_wait -= delta
	return pull_wait <= 0.0

# ---------------- drawing ----------------

func draw(delta: float, back: Vector3) -> void:
	visible = on()
	if not visible:
		return
	_frame += 1
	_time += delta
	_run_wave(delta)
	_run_power(delta)
	strain = maxf(0.0, strain - delta * 1.8)
	sick = maxf(0.0, sick - delta)
	var long := used()
	var slack := longest() - long
	var want := 1.0 if (pulling and pull_wait <= 0.0) or braced or game.player.reeling else clampf(1.0 - slack / 6.0, 0.0, 1.0)
	taut = lerpf(taut, want, minf(1.0, delta * 10.0))
	_run_cable(delta, back)
	beacon.position = back + Vector3(0, 0.7, 0)
	beacon.visible = pulling
	beacon.light_energy = 3.0 + 2.0 * sin(_time * 14.0)
	var spots := cable.p
	# The arm carries on from a few points short of the end.
	var join := maxi(1, spots.size() - 1 - TAIL)
	game.player.arm.tail = spots.slice(join)
	_skin.set_shader_parameter("shift", game.player.arm.base_mark)
	if winch:
		_run_winch(delta)
	var count := mini(MOST, join + 1)
	_links.visible_instance_count = maxi(0, count - 1)
	var beads := 0
	var r := T.CABLE
	var danger := clampf(1.0 - slack / 4.0, 0.0, 1.0)
	if pulling:
		danger = 1.0
	var lock_glow := 1.0 if braced else 0.0
	var calm := Color(0.9, 0.5, 0.12).lerp(Color(0.45, 0.8, 1.0), lock_glow).lerp(Color(1.0, 0.07, 0.03), danger)
	if live:
		calm = Color(0.45, 0.85, 1.6) * (2.0 + 2.0 * randf())
	# Collars of light only when there is something to say. Otherwise it is plain cable.
	var lit := live or braced or pulling or danger > 0.05 or sick > 0.0
	# What sleeps has not moved since it was last drawn.
	var fresh := count != _drawn_size or r != _drawn_thick
	var from := 0 if fresh else maxi(0, mini(_drawn, cable.awake) - 2)
	_drawn = cable.awake
	_drawn_size = count
	_drawn_thick = r
	for k in count - 1:
		var bead := k % 6 == 3 and beads < MOST / 4 and lit
		if k < from and not bead:
			continue
		var a := spots[k]
		var d := spots[k + 1] - a
		var far := maxf(d.length(), 0.02)
		d /= far
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var y := d.cross(x)
		# Pieces overlap a little, so bends stay closed.
		_links.set_instance_custom_data(k, Color((join - k - 1) * cable.seg / 1.08, far * 1.12 / 1.08, 0.0))
		_links.set_instance_transform(k, Transform3D(Basis(x * r, d * far * 1.12, -y * r), a + d * far * 0.5))
		if bead and lit:
			# Pulses of power run out from the base.
			var pulse := pow(maxf(0.0, sin(k * 0.22 - _time * (5.0 + danger * 7.0))), 6.0)
			_beads.set_instance_transform(beads, Transform3D(Basis(x * r, d, -y * r), a + d * far * 0.5))
			_beads.set_instance_color(beads, (Color(1.0, 0.05, 0.02) if sick > 0.0 and fmod(_time * 9.0 + k, 2.0) > 1.0 else calm) * (1.1 + 6.0 * pulse + danger * 1.5 + lock_glow * 3.0))
			beads += 1
	_beads.visible_instance_count = beads

# ---------------- the cable itself ----------------

func _run_cable(delta: float, back: Vector3) -> void:
	var light: bool = game.graphics > 0
	var seg := 0.34 if light else 0.24
	cable.steps = 16 if light else 24
	cable.bend = float(T.v.cord_stiff)
	cable.friction = float(T.v.cord_floor)
	# Up one side and down the other of what it lies across.
	var long := used() + over.size() * 1.3
	var home := socket.is_equal_approx(game.level.room.BASE)
	var high := 0.72 if home else 0.35
	var from_ := reel.base if home and reel.base != Vector3.ZERO else Vector3(socket.x, high, socket.y)
	if cable.p.size() < 3 or cable.seg != seg or cable.start.distance_to(from_) > 0.5 or cable.end.distance_to(back) > 2.5:
		cable.seg = seg
		_relay(back, high)
	cable.start = from_
	cable.end = back
	var tight: bool = pulling or braced or game.player.reeling or longest() - long < 0.4
	# Take up slack once a good deal lies about. Pull it all in when it has to be tight.
	var goal := long + 0.15
	if not tight:
		if cable.length() > long * 1.25 + 4.0:
			_winding = true
		elif cable.length() < long * 1.1 + 2.0:
			_winding = false
		goal = long * 1.1 + 1.9
	var over := cable.excess()
	if over > 0.04 and cable.length() > long * 1.03 + 0.6 and cable.slide():
		for i in mini(4, int(over / cable.seg)):
			cable.slide()
	elif over > 0.04:
		cable.wind(minf(over, 32.0 * delta))
		_snug = long
	elif (tight or _winding) and absf(long - _snug) > 0.08 and cable.length() > goal + 0.05:
		cable.wind(-minf(cable.length() - goal, maxf(14.0, pull_speed * 1.5) * delta if tight else 5.0 * delta))
	var boxes := _boxes()
	if boxes != _seen:
		_seen = boxes
		cable.wake()
	_floors()
	cable.step(delta, boxes)
	# It is heavy: a sharp tug never throws it up over your head.
	for i in range(maxi(1, cable.awake), cable.p.size() - 1):
		if cable.p[i].y > back.y + 0.05 and cable.p[i].y > cable.q[i].y:
			cable.q[i].y = cable.p[i].y
	cable.rest_up()
	_shove(delta)
	# Longer than the way round should ever need: it has caught on the wrong side of something.
	_wrong = _wrong + delta if cable.length() > maxf(long * 1.3 + 5.0, 6.0) and cable.excess() > 0.1 or cable.excess() > 1.0 else 0.0
	if _wrong > 0.4:
		relaid += 1
		_relay(back, high)

# The base winch turns with what goes out. Its drum shows the share that is left.
func _run_winch(delta: float) -> void:
	if socket.is_equal_approx(game.level.room.BASE):
		reel.left = 17.0 * clampf(1.0 - cable.length() / maxf(longest() * 1.1, 1.0), 0.04, 1.0)
	reel.base_mark = game.player.arm.base_mark + (cable.p.size() - 1 - TAIL) * cable.seg / 1.08
	reel.base_tension = 1.0 if longest() - used() < 0.4 else 0.0
	winch.arm = reel
	winch.drive(delta)

func _relay(back: Vector3, high: float) -> void:
	_wrong = 0.0
	var path: Array[Vector2] = [socket]
	path.append_array(corners)
	path.append(Vector2(back.x, back.z))
	cable.lay_path(path, high, back.y, used() * 1.04 + 0.4 + over.size() * 1.5)
	for i in over:
		if i < POLES:
			for k in range(1, cable.p.size() - 1):
				if _solid(i).grow(0.1).has_point(Vector2(cable.p[k].x, cable.p[k].z)):
					cable.p[k].y = maxf(cable.p[k].y, _top(i) + Rope.RADIUS)
		cable.q = cable.p.duplicate()
	# Let it settle where it was laid, out of sight.
	_floors()
	for i in 4:
		cable.step(0.016, _boxes())
		cable.q = cable.p.duplicate()

# The solids near enough to matter, as [Rect2, top]. It cannot be pulled up over cover: snagging is the point.
func _boxes() -> Array:
	var area := Rect2(end, Vector2.ZERO).expand(socket)
	for c in corners:
		area = area.expand(c)
	for i in range(0, cable.p.size(), 4):
		area = area.expand(Vector2(cable.p[i].x, cable.p[i].z))
	area = area.grow(0.8)
	var found := []
	for w: Rect2 in _solids():
		if w != game.level.GONE and area.intersects(w):
			found.append([w.grow(0.04), 9.0])
	for i in over:
		if i < POLES:
			found.append([_solid(i).grow(0.04), _top(i) + Rope.RADIUS])
	for e in game.enemies:
		if e.type == "barrel" and not e.dead and not e.grabbed and area.has_point(e.pos2):
			found.append([Rect2(e.pos2 - Vector2(0.4, 0.4), Vector2(0.8, 0.8)), 1.1])
	return found.slice(0, 62)

func _floors() -> void:
	if game.level.gaps.is_empty() and _bumps.is_empty():
		cable.floors.clear()
		return
	var n := cable.p.size()
	cable.floors.resize(n)
	for i in range(0 if n != _drawn_size else cable.awake, n):
		var at := Vector2(cable.p[i].x, cable.p[i].z)
		var high := -1.1 if game.level.gap_at(at) else Rope.RADIUS
		for b in _bumps:
			if at.distance_squared_to(b[0]) < b[1] * b[1]:
				high = maxf(high, b[2] + Rope.RADIUS)
		cable.floors[i] = high

# A dragged cable pushes barrels along.
func _shove(delta: float) -> void:
	for e in game.enemies:
		if e.type != "barrel" or e.dead or e.grabbed:
			continue
		var push := Vector2.ZERO
		for i in range(cable.awake, cable.p.size()):
			var v := cable.p[i]
			if v.y < 1.2 and absf(v.x - e.pos2.x) < 0.56 and absf(v.z - e.pos2.y) < 0.56:
				push += (e.pos2 - Vector2(v.x, v.z)).normalized() * 0.3
		if push != Vector2.ZERO:
			e.pos2 = game.level.resolve(e.pos2 + push.limit_length(1.0) * 2.5 * delta, e.radius)
			e.home = e.pos2
			e.position = Vector3(e.pos2.x, e.position.y, e.pos2.y)
