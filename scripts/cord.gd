extends Node3D
# The black power cable that feeds the robot, from a socket at the base to the backpack.
# Its route is the shortest line round everything the robot has walked past: a list of corners,
# which grows when the cord catches on one and shrinks when you walk back round it.
# That route decides how far you can go. The pieces drawn along it only add sag and lag.
const T := preload("res://scripts/tune.gd")
const LINK := 0.22
const MOST := 500
const GAP := 0.1
const FLOOR_Y := 0.07

var game: Node
var socket := Vector2.ZERO
var corners: Array[Vector2] = []
var end := Vector2.ZERO
var taut := 0.0
var strain := 0.0
var drum: Node3D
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
var _spots: Array[Vector3] = []
var _high: Array[float] = []
var lifted := 0.0
var _frame := 0
var _time := 0.0
var _wobble := FastNoiseLite.new()

func _ready() -> void:
	_wobble.frequency = 0.17
	# The only light left on a dead robot.
	beacon = preload("res://scripts/build.gd").lamp(self, Color(1.0, 0.08, 0.03), 0.0, 5.0, Vector3.ZERO)
	var hose := CylinderMesh.new()
	hose.top_radius = 1.0
	hose.bottom_radius = 1.0
	hose.height = 1.0
	hose.radial_segments = 10
	hose.rings = 1
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.022, 0.022, 0.025)
	rubber.roughness = 0.32
	rubber.metallic_specular = 0.75
	rubber.rim_enabled = true
	rubber.rim = 0.5
	_links = _many(hose, rubber, MOST)
	# Collars with a strip of light, where sections of cable join.
	var bead := CylinderMesh.new()
	bead.top_radius = 1.3
	bead.bottom_radius = 1.3
	bead.height = 0.055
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
	for leg in legs():
		var at := Geometry2D.get_closest_point_to_segment(p, leg[0], leg[1])
		if at.distance_to(end) > 2.5 and (best == Vector2.INF or at.distance_to(p) < best.distance_to(p)):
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
	if _spots.size() < 8:
		return
	var i := randi() % (_spots.size() - 5)
	var up := Vector3(randf_range(-0.15, 0.15), randf_range(0.1, 0.45), randf_range(-0.15, 0.15))
	game.fx.arc(_spots[i], _spots[i + 2] + up, 0.05, 0.018)
	game.fx.arc(_spots[i + 2] + up, _spots[i + 4], 0.05, 0.018)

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
	var near := 0.3 if live else 0.12
	var found := legs() if braced or live else legs().filter(_tied)
	if found.is_empty():
		return
	for e in game.enemies.duplicate():
		if e.dead or e.type in ["barrel", "assembler"] or e.shocked > 0.0:
			continue
		for leg in found:
			var at := Geometry2D.get_closest_point_to_segment(e.pos2, leg[0], leg[1])
			if at.distance_to(e.pos2) < e.radius + near and (live or at.distance_to(end) > 0.6):
				e.shocked = 0.45 if braced or live else 0.9
				game.zap(e, at)
				if live:
					game.fx.arc(Vector3(at.x, 0.15, at.y), Vector3(e.pos2.x, 1.0, e.pos2.y), 0.1, 0.03)
					game.arc_from(e, float(T.v.cord_shock) * 0.5)
				strain = 1.0
				break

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
	_spots.clear()
	_high.clear()
	end = p
	pulling = false
	braced = false
	taut = 0.0
	was_taut = false

# Move the robot's end, catching on any corner the cord sweeps over.
func follow(p: Vector2) -> void:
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
	return game.level.walls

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
	if drum:
		drum.rotation.z = -_time * 9.0 if pulling and pull_wait <= 0.0 else -long * 1.6
	var path: Array[Vector2] = [socket]
	path.append_array(corners)
	path.append(end)
	var count := mini(MOST, int(long / LINK) + 1)
	while _spots.size() > count:
		_spots.pop_back()
		_high.pop_back()
	var leg := 0
	var before := 0.0
	var span := path[0].distance_to(path[1])
	var low: Array[Rect2] = []
	for i in game.level.walls.size():
		if game.level.low[i] and game.level.walls[i] != game.level.GONE:
			low.append(game.level.walls[i])
	lifted = lerpf(lifted, 1.0 if braced else 0.0, minf(1.0, delta * 12.0))
	var sag := lerpf(1.7, 7.0, taut)
	var droop := lerpf(2.0, 0.55, taut)
	for k in count:
		var s := k * LINK
		while s > before + span and leg < path.size() - 2:
			before += span
			leg += 1
			span = path[leg].distance_to(path[leg + 1])
		var t := s - before
		var dir := (path[leg + 1] - path[leg]) / maxf(span, 0.001)
		var p := path[leg] + dir * t
		# Slack lies in lazy curves, pinned where the cord bends.
		var pinned := clampf(minf(t, span - t) / 1.1, 0.0, 1.0)
		var loose := _wobble.get_noise_1d(s) * 1.9 * (1.0 - taut) * pinned
		loose += sin(s * 9.0 + _time * 50.0) * 0.04 * strain * pinned
		var from_end := long - s
		var hump := 0.0
		if wave >= 0.0:
			var w := (from_end - wave) / 1.1
			hump = exp(-w * w)
			loose += hump * wave_push
		p += dir.orthogonal() * loose
		if k >= _spots.size():
			_spots.append(Vector3(p.x, back.y if from_end < 1.0 else FLOOR_Y, p.y))
			_high.append(FLOOR_Y)
		if (k + _frame) % 4 == 0:
			var h := FLOOR_Y
			if game.level.gap_at(p):
				h = -0.25
			for r in low:
				if r.has_point(p):
					h = 1.2
					break
			_high[k] = h
		# It hangs from the backpack and meets the floor further off the tighter it is.
		var lift := pow(clampf(1.0 - from_end / sag, 0.0, 1.0), droop)
		var close := clampf(1.0 - from_end / 1.2, 0.0, 1.0)
		var aim := Vector3(p.x, maxf(maxf(_high[k], 0.48 * lifted * minf(1.0, s)), lerpf(FLOOR_Y, back.y, lift)), p.y)
		aim.y += hump * absf(wave_push) * 0.7
		aim = aim.lerp(Vector3(back.x, aim.y, back.z), close * close)
		var start := clampf(1.0 - s / 1.2, 0.0, 1.0)
		aim.y = maxf(aim.y, (0.75 if socket.is_equal_approx(game.level.room.BASE) else 0.35) * start)
		_spots[k] = _spots[k].lerp(aim, minf(1.0, delta * lerpf(9.0 + 22.0 * taut + 50.0 * hump, 60.0, close)))
	if count > 0:
		_spots[count - 1] = back
	beacon.position = back + Vector3(0, 0.7, 0)
	beacon.visible = pulling
	beacon.light_energy = 3.0 + 2.0 * sin(_time * 14.0)
	_links.visible_instance_count = maxi(0, count - 1)
	var beads := 0
	var r := float(T.v.cord_thick)
	var danger := clampf(1.0 - slack / 4.0, 0.0, 1.0)
	if pulling:
		danger = 1.0
	var lock_glow := 1.0 if braced else 0.0
	var calm := Color(0.9, 0.5, 0.12).lerp(Color(0.45, 0.8, 1.0), lock_glow).lerp(Color(1.0, 0.07, 0.03), danger)
	if live:
		calm = Color(0.45, 0.85, 1.6) * (2.0 + 2.0 * randf())
	for k in count - 1:
		var a := _spots[k]
		var d := _spots[k + 1] - a
		var far := maxf(d.length(), 0.02)
		d /= far
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		var y := d.cross(x)
		# Pieces overlap a little, so bends stay closed.
		_links.set_instance_transform(k, Transform3D(Basis(x * r, d * far * 1.12, -y * r), a + d * far * 0.5))
		if k % 6 == 3 and beads < MOST / 4:
			# Pulses of power run out from the base.
			var pulse := pow(maxf(0.0, sin(k * 0.22 - _time * (5.0 + danger * 7.0))), 6.0)
			_beads.set_instance_transform(beads, Transform3D(Basis(x * r, d, -y * r), a + d * far * 0.5))
			_beads.set_instance_color(beads, (Color(1.0, 0.05, 0.02) if sick > 0.0 and fmod(_time * 9.0 + k, 2.0) > 1.0 else calm) * (1.1 + 6.0 * pulse + danger * 1.5 + lock_glow * 3.0))
			beads += 1
	_beads.visible_instance_count = beads
