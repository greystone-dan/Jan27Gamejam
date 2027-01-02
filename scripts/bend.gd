extends RefCounted
# The club meeting solid things. The swing itself is animated (combo.gd); this takes over for a moment when
# the cable runs into a wall, a pillar, a post or a robot. From there it is a rope: what has not arrived yet
# keeps its speed, folds round the thing if that is narrow or springs back if it is a wall, and then
# comes back to the animation.
const T := preload("res://scripts/tune.gd")
const K := 24                    # spots along the club, fist to fold
const SKIN := 0.055
const WRAPS := 1.7               # anything no wider than this gets wrapped

var line := PackedVector3Array() # where it is drawn
var vel := PackedVector3Array()
var loose := 0.0                 # 1: a rope. 0: the animation
var snag := {}                   # what it has caught on
var _pose := PackedVector3Array()
var _shut := 0.0

func reset() -> void:
	line.resize(0)
	_pose.resize(0)
	loose = 0.0
	snag = {}
	_shut = 0.0

# Everything solid within reach: flat shapes with a top.
static func around(game: Node, hand: Vector3, far: float, people: bool) -> Array:
	var me := Vector2(hand.x, hand.z)
	var found := []
	var level: Node = game.level
	for i in level.walls.size():
		var w: Rect2 = level.walls[i]
		if me.distance_to(me.clamp(w.position, w.end)) < far:
			# A cable post is a square to walk round but a round thing to wrap.
			if level.owners[i] == null and game.puzzle.posts.any(func(c: Dictionary) -> bool: return w.has_point(c.p) and w.size.x < 0.8):
				continue
			var high: float = 1.15 if level.low[i] else 3.4
			if level.owners[i] and not level.low[i]:
				high = level.owners[i].data.high
			found.append({"r": w, "top": high, "from": -1.0, "i": i})
	var z: Node = game.puzzle
	for c in z.posts:
		if me.distance_to(c.p) < far:
			found.append({"p": c.p, "rad": 0.26, "top": 1.75, "from": -1.0, "i": -2})
	if people:
		for e in game.enemies:
			if not e.dead and not e.grabbed and me.distance_to(e.pos2) < far + e.radius:
				found.append({"p": e.pos2, "rad": e.radius * 0.72, "top": maxf(e.height, 1.0) + 0.45 + e.alt, "from": e.alt - 0.2, "i": -3, "who": e})
	return found

static func _inside(o: Dictionary, q: Vector3, skin: float) -> bool:
	if q.y > o.top or q.y < o.from:
		return false
	var p := Vector2(q.x, q.z)
	return o.r.grow(skin).has_point(p) if o.has("r") else p.distance_to(o.p) < o.rad + skin

static func _middle(o: Dictionary) -> Vector2:
	return o.r.get_center() if o.has("r") else o.p

# The way out of it from here, flat.
static func _out(o: Dictionary, p: Vector2, skin: float) -> Array:
	if o.has("p"):
		var d: Vector2 = p - o.p
		var n := d.normalized() if d.length() > 0.001 else Vector2.RIGHT
		return [o.p + n * (o.rad + skin), n]
	var w: Rect2 = o.r.grow(skin)
	var sides := [p.x - w.position.x, w.end.x - p.x, p.y - w.position.y, w.end.y - p.y]
	match sides.find(sides.min()):
		0: return [Vector2(w.position.x, p.y), Vector2.LEFT]
		1: return [Vector2(w.end.x, p.y), Vector2.RIGHT]
		2: return [Vector2(p.x, w.position.y), Vector2.UP]
	return [Vector2(p.x, w.end.y), Vector2.DOWN]

# pose: the club's cable as animated, out to the fold and back. Returns what it ran into this frame:
# {"at", "n", "speed", "i", "who"} or {}. The bent cable is written back into pose.
func step(game: Node, pose: PackedVector3Array, delta: float, hot: bool, catch_people: bool) -> Dictionary:
	var n := pose.size()
	var want := PackedVector3Array()
	want.resize(K)
	for j in K:
		want[j] = (pose[j] + pose[n - 1 - j]) * 0.5
	if line.size() != K or line[0].distance_to(want[0]) > 2.5:
		line = want.duplicate()
		_pose = want.duplicate()
		vel.resize(K)
		vel.fill(Vector3.ZERO)
		snag = {}
		loose = 0.0
		return {}
	var hit := {}
	var long := want[0].distance_to(want[K - 1])
	var near := around(game, want[0], long + 0.7, snag.has("who") or (hot and catch_people))
	_shut = maxf(0.0, _shut - delta)
	if near.is_empty() and loose <= 0.0:
		_keep(want, delta)
		return {}
	if snag.is_empty() and hot and _shut <= 0.0 and loose < 0.5 and delta > 0.0:
		hit = _meet(near, want, delta)
		if not hit.is_empty():
			snag = hit.duplicate()
			snag.t = 0.0
			loose = 1.0
	if not snag.is_empty():
		snag.t += delta
		if snag.t > snag.hold or (snag.has("who") and (not is_instance_valid(snag.who) or snag.who.dead)):
			snag = {}
			_shut = 0.12
	elif loose > 0.0:
		loose = maxf(0.0, loose - delta / maxf(0.02, float(T.v.club_free)))
	if loose > 0.0:
		_swim(near, want, delta)
	else:
		for j in K:
			vel[j] = (want[j] - _pose[j]) / maxf(delta, 0.001)
			line[j] = want[j]
	_pose = want
	# Whatever is left inside something solid lies against it instead.
	var k := smoothstep(0.0, 1.0, loose)
	var drawn := PackedVector3Array()
	drawn.resize(K)
	for j in K:
		var q := want[j].lerp(line[j], k)
		if j > 0 and k < 1.0:
			for o in near:
				if not o.has("who") and _inside(o, q, 0.02):
					if q.y > o.top - 0.35:
						q.y = o.top + T.CABLE
					elif not _inside(o, want[0], 0.0):
						var to := _toward(o, want[0], q)
						q = Vector3(to.x, q.y, to.y)
		drawn[j] = q
	# Both strands follow the middle line, one above the other where it is wrapped.
	for j in K:
		var a := want[mini(j + 1, K - 1)] - want[maxi(j - 1, 0)]
		var b := drawn[mini(j + 1, K - 1)] - drawn[maxi(j - 1, 0)]
		var off := pose[j] - want[j]
		var bent := turn(a, b) * off
		bent = bent.lerp(Vector3.UP * off.length(), k * clampf(j / 6.0, 0.0, 1.0))
		pose[j] = drawn[j] + bent
		pose[n - 1 - j] = drawn[j] - bent
	return hit

func _keep(want: PackedVector3Array, delta: float) -> void:
	for j in K:
		vel[j] = (want[j] - _pose[j]) / maxf(delta, 0.001)
	_pose = want
	line = want.duplicate()

# Back along the line to the fist, as far as the near side of it.
func _toward(o: Dictionary, hand: Vector3, q: Vector3) -> Vector2:
	var a := Vector2(hand.x, hand.z)
	var b := Vector2(q.x, q.z)
	for i in 8:
		var m := (a + b) * 0.5
		if _inside(o, Vector3(m.x, q.y, m.y), 0.02):
			b = m
		else:
			a = m
	return a

# The first solid thing the swing crosses this frame, from the fist outwards.
func _meet(near: Array, want: PackedVector3Array, delta: float) -> Dictionary:
	for j in range(3, K):
		var was := _pose[j]
		var go := want[j] - was
		if go.length() / delta < 4.0:
			continue
		var bits := clampi(ceili(go.length() / 0.07), 1, 16)
		for o in near:
			if _inside(o, was, SKIN):
				continue
			for b in range(1, bits + 1):
				var q := was + go * b / bits
				if not _inside(o, q, SKIN):
					continue
				# Coming down on top of low cover is not a knock on its side.
				if q.y > o.top - 0.12 and go.y < 0.0:
					break
				var flat := Vector2(q.x, q.z)
				var out := _out(o, flat, SKIN)
				var v := go / delta
				var arm := Vector2(q.x - want[0].x, q.z - want[0].z)
				var wide: float = maxf(o.r.size.x, o.r.size.y) if o.has("r") else o.rad * 2.0
				var hold: float = float(T.v.club_wrap) if wide < WRAPS else 0.07
				if o.has("who"):
					hold *= 0.45
				var hit := {"at": Vector3(out[0].x, q.y, out[0].y), "n": out[1], "speed": v.length(), "way": v.normalized(), "i": o.i, "j": j,
					"side": signf(arm.cross(Vector2(v.x, v.z))), "wraps": wide < WRAPS, "hold": hold, "mid": _middle(o)}
				if o.has("who"):
					hit.who = o.who
				return hit
	return {}

func _swim(near: Array, want: PackedVector3Array, delta: float) -> void:
	var bits := clampi(ceili(delta / 0.0045), 1, 6)
	var dt := delta / bits
	if dt <= 0.0:
		return
	var rest := PackedFloat32Array()
	for j in K - 1:
		rest.append(maxf(0.01, want[j].distance_to(want[j + 1])))
	if snag.has("t") and snag.t <= delta * 1.01:
		# The moment it hits: what is beyond the contact flies on, what struck it springs off.
		for j in K:
			var v := (want[j] - _pose[j]) / delta
			if not snag.wraps:
				var nn := Vector3(snag.n.x, 0, snag.n.y)
				v -= nn * v.dot(nn) * 1.45
				v += Vector3(randf() - 0.5, randf() * 0.8, randf() - 0.5) * 3.0
			vel[j] = v.limit_length(26.0)
	if snag.has("who"):
		snag.mid = snag.who.pos2
	var hand_was := line[0]
	for b in bits:
		var was := line.duplicate()
		line[0] = hand_was.lerp(want[0], float(b + 1) / bits)
		for j in range(1, K):
			var v := vel[j]
			v.y -= 9.8 * dt
			if not snag.is_empty() and snag.wraps and j >= int(snag.j):
				# Round it goes, tighter and tighter.
				var r := Vector2(line[j].x, line[j].z) - (snag.mid as Vector2)
				var out := r.normalized()
				var along := Vector2(-out.y, out.x) * float(snag.side)
				var pace: float = clampf(snag.speed, 9.0, 24.0) * clampf(1.15 - snag.t / snag.hold, 0.0, 1.0) * float(T.v.club_curl)
				var go := along * pace - out * pace * 0.55
				var flat := Vector2(v.x, v.z).lerp(go, 1.0 - exp(-dt * 26.0))
				var lay_at: float = snag.at.y - (j - int(snag.j)) * 0.012
				v = Vector3(flat.x, lerpf(v.y, (lay_at - line[j].y) * 9.0, 1.0 - exp(-dt * 30.0)), flat.y)
			line[j] += v * dt
		for round_ in 7:
			for j in K - 1:
				var d := line[j + 1] - line[j]
				var l := d.length()
				if l < 0.0001:
					continue
				var fix := d * ((l - rest[j]) / l)
				if j == 0:
					line[1] -= fix
				else:
					line[j] += fix * 0.42
					line[j + 1] -= fix * 0.58
			# Stiff cable does not kink.
			for j in range(1, K - 1):
				line[j] = line[j].lerp((line[j - 1] + line[j + 1]) * 0.5, 0.06)
			for j in range(1, K):
				for o in near:
					if _inside(o, line[j], SKIN):
						var out := _out(o, Vector2(line[j].x, line[j].z), SKIN)
						line[j] = Vector3(out[0].x, line[j].y, out[0].y)
				line[j].y = maxf(line[j].y, T.CABLE)
		# Cable does not stretch.
		for j in K - 1:
			var d := line[j + 1] - line[j]
			if d.length() > rest[j] * 1.02:
				line[j + 1] = line[j] + d.normalized() * rest[j] * 1.02
		for j in range(1, K):
			vel[j] = ((line[j] - was[j]) / dt).limit_length(30.0) * exp(-dt * 1.5)

# The shortest turn from one direction to another, whatever they are.
static func turn(a: Vector3, b: Vector3) -> Quaternion:
	if a.length() < 0.0001 or b.length() < 0.0001:
		return Quaternion.IDENTITY
	a = a.normalized()
	b = b.normalized()
	var axis := a.cross(b)
	if axis.length() < 0.0001:
		if a.dot(b) > 0.0:
			return Quaternion.IDENTITY
		axis = a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT)
	return Quaternion(axis.normalized(), a.angle_to(b))
