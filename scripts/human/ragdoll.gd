extends RefCounted
## A loose body: a handful of heavy points joined by bones, thrown about and then laid over the
## skeleton. No muscle at all, so it folds, whips and flops. A hard hit on a wall sticks there,
## flattens, then slides down. Cut-away parts simply drop out.

const GRAVITY := 11.0
const STEPS := 4          # per physics tick
const PASSES := 5
const STICK_SPEED := 3.5  # into a wall, m/s
const HOLD := 0.9         # seconds splayed against it before it starts to slide
const SLIDE := 0.42       # then down it at this speed, m/s

# point: the bone whose joint it sits on, the next point toward the trunk, how thick, how heavy
const POINTS := {
	"pelvis": ["hips", "", 0.12, 12.0], "chest": ["spine.002", "pelvis", 0.14, 14.0], "neck": ["neck", "chest", 0.08, 4.0],
	"head": ["head", "neck", 0.11, 5.0],
	"sh_l": ["upper_arm.L", "neck", 0.08, 4.0], "el_l": ["forearm.L", "sh_l", 0.05, 1.5], "ha_l": ["hand.L", "el_l", 0.04, 0.8],
	"sh_r": ["upper_arm.R", "neck", 0.08, 4.0], "el_r": ["forearm.R", "sh_r", 0.05, 1.5], "ha_r": ["hand.R", "el_r", 0.04, 0.8],
	"hp_l": ["thigh.L", "pelvis", 0.1, 7.0], "kn_l": ["shin.L", "hp_l", 0.07, 4.0], "ft_l": ["foot.L", "kn_l", 0.07, 2.0],
	"hp_r": ["thigh.R", "pelvis", 0.1, 7.0], "kn_r": ["shin.R", "hp_r", 0.07, 4.0], "ft_r": ["foot.R", "kn_r", 0.07, 2.0]}
const BONES := [["pelvis", "chest"], ["pelvis", "hp_l"], ["pelvis", "hp_r"], ["hp_l", "hp_r"], ["hp_l", "chest"], ["hp_r", "chest"],
	["chest", "neck"], ["chest", "sh_l"], ["chest", "sh_r"], ["neck", "sh_l"], ["neck", "sh_r"], ["sh_l", "sh_r"], ["neck", "head"],
	["sh_l", "el_l"], ["el_l", "ha_l"], ["sh_r", "el_r"], ["el_r", "ha_r"],
	["hp_l", "kn_l"], ["kn_l", "ft_l"], ["hp_r", "kn_r"], ["kn_r", "ft_r"]]
# never closer than this share of their distance as the body stood at rest
const APART := [["sh_l", "ha_l", 0.3], ["sh_r", "ha_r", 0.3], ["hp_l", "ft_l", 0.35], ["hp_r", "ft_r", 0.35],
	["chest", "head", 0.8], ["chest", "el_l", 0.55], ["chest", "el_r", 0.55], ["chest", "kn_l", 0.45], ["chest", "kn_r", 0.45],
	["kn_l", "kn_r", 0.7], ["ft_l", "ft_r", 0.6], ["pelvis", "head", 0.65]]
# loose springs that give the spine a little body: [a, b, strength]
const SOFT := [["pelvis", "neck", 0.04], ["hp_l", "sh_l", 0.01], ["hp_r", "sh_r", 0.01], ["hp_l", "sh_r", 0.01], ["hp_r", "sh_l", 0.01]]

var names: Array = POINTS.keys()
var p := PackedVector3Array()      # world
var q := PackedVector3Array()      # where each was a step ago
var rest := PackedVector3Array()   # skeleton space, as built
var on := []                       # takes part
var held := 0.0                    # seconds left stuck to a wall
var sliding := false               # coming down it
var wall := Vector3.ZERO           # that wall: its normal and how far out it is
var wall_at := 0.0
var _smear := 0.0
var _slid := 0.0
var planes := []                   # per point: walls and floor it has met, [normal, offset, where]
var ids := PackedInt32Array()      # skeleton bone of each point
var sticks := []                   # [i, j, length, strength, only_push]
var squash_normal := Vector3.ZERO
var squash_offset := 0.0
var squash_at := Vector3.ZERO
var squash := 0.0
var _quiet := 0.0
var _said := 0.0                   # rest between splats
var _age := 0.0
var twitch := randf_range(2.5, 5.0)  # seconds it goes on jerking
var _jerk := 0.4


## velocity in m/s; `struck` is where the blow landed: that part leads and the rest trails after it.
func start(h, velocity: Vector3, struck := Vector3.INF) -> void:
	var sk: Skeleton3D = h.skeleton
	var to: Transform3D = sk.global_transform
	var dt := 1.0 / (Engine.physics_ticks_per_second * STEPS)
	for n: String in names:
		var i: int = h._named(POINTS[n][0])
		ids.append(i)
		var at: Vector3 = to * sk.get_bone_global_pose(i).origin
		var home := sk.get_bone_global_rest(i).origin
		if n == "head":
			at += to.basis * sk.get_bone_global_pose(i).basis.y.normalized() * 0.13
			home += Vector3.UP * 0.13
		rest.append(home)
		var v := velocity
		if struck.is_finite():
			var near := exp(-at.distance_squared_to(struck) / 0.16)
			v = velocity * lerpf(0.5, 1.5, near)
		var loose: float = 2.0 / (1.0 + POINTS[n][3] * 0.4) * clampf(velocity.length() / 6.0, 0.25, 1.5)
		v += Vector3(randf_range(-1, 1), randf_range(-0.6, 1.2), randf_range(-1, 1)) * loose
		p.append(at)
		q.append(at - v * dt)
		planes.append([])
	on.resize(p.size())
	trim(h)


## Works out which points are still part of this body, and the joins between them.
func trim(h) -> void:
	var kept := {}
	for i in names.size():
		var n: String = names[i]
		var up: String = POINTS[n][1]
		var sample := rest[i] if up == "" else rest[i].lerp(rest[names.find(up)], 0.12)
		kept[n] = h._math.kept(h.cuts, sample) and not (n == "head" and h.head_burst)
	for i in names.size():
		var n: String = names[i]
		var up: String = POINTS[n][1]
		var yes: bool = kept[n] or (up != "" and kept[up] and not (n == "head" and h.head_burst))
		for m: String in names:  # the stump's own bone still needs its far end
			if POINTS[m][1] == n and kept[m]:
				yes = true
		on[i] = yes
	_carry_what_shows(h)
	sticks.clear()
	for b in BONES:
		_join(b[0], b[1], 1.0, false, (rest[names.find(b[0])] - rest[names.find(b[1])]).length())
	for b in APART:
		_join(b[0], b[1], 1.0, true, (rest[names.find(b[0])] - rest[names.find(b[1])]).length() * b[2])
	for b in SOFT:
		_join(b[0], b[1], b[2], false, (rest[names.find(b[0])] - rest[names.find(b[1])]).length())
	wake()


## A sliver can miss every joint and would hang in the air: whatever is still drawn, the point nearest
## the middle of it (and the next one in) always takes part.
func _carry_what_shows(h) -> void:
	# every fourth point is plenty to find the middle; only a sliver needs them all
	var found := _middle_of(h, 4)
	if found[1] < 8:
		found = _middle_of(h, 1)
	var middle: Vector3 = found[0]
	var count: int = found[1]
	if count == 0:
		return
	middle /= count
	var near := 0
	for i in names.size():
		if rest[i].distance_squared_to(middle) < rest[near].distance_squared_to(middle):
			near = i
	on[near] = true
	var up: String = POINTS[names[near]][1]
	on[names.find(up) if up != "" else names.find("chest")] = true


func _middle_of(h, step: int) -> Array:
	var samples: Dictionary = h._cores[h.who_].samples
	var middle := Vector3.ZERO
	var count := 0
	for n: String in samples:
		if not h.parts[n].visible and not h.cuts.is_empty():
			continue
		var some: PackedVector3Array = samples[n]
		for i in range(0, some.size(), step):
			if h._math.kept(h.cuts, some[i]):
				middle += some[i]
				count += 1
	return [middle, count]


func _join(a: String, b: String, strength: float, only_push: bool, length: float) -> void:
	var i := names.find(a)
	var j := names.find(b)
	if on[i] and on[j]:
		sticks.append([i, j, length, strength, only_push])


func wake() -> void:
	_quiet = 0.0


func asleep() -> bool:
	return _quiet > 0.8


func at(n: String) -> Vector3:
	return p[names.find(n)]


## Adds speed (m/s) to every point, more to those near `struck`.
func shove(velocity: Vector3, struck := Vector3.INF) -> void:
	var dt := 1.0 / (Engine.physics_ticks_per_second * STEPS)
	for i in p.size():
		var share := 1.0
		if struck.is_finite():
			share = lerpf(0.4, 1.6, exp(-p[i].distance_squared_to(struck) / 0.16))
		q[i] -= velocity * share * dt
	_let_go()
	wake()


func step(h, delta: float) -> void:
	_age += delta
	_said -= delta
	if held <= 0.0 and not sliding:
		squash = move_toward(squash, 0.5 if squash > 0.5 else squash, delta * 1.4)
	_twitch(delta)
	if asleep():
		return
	var space: PhysicsDirectSpaceState3D = h.get_world_3d().direct_space_state
	var dt := delta / STEPS
	var moved := 0.0
	for s in STEPS:
		var stuck := held > 0.0 or sliding
		for i in p.size():
			if not on[i]:
				continue
			var v := (p[i] - q[i]) * 0.999
			moved = maxf(moved, v.length() / dt)
			q[i] = p[i]
			if stuck:
				# glued: the body is drawn flat onto the wall, holds there, then creeps down it
				var off: float = wall.dot(p[i]) - wall_at - POINTS[names[i]][2] * 0.6
				v *= 0.8 if held > 0.0 else 0.0
				v -= wall * off * (0.035 if held > 0.0 else 0.05)
				if sliding:
					v += Vector3.DOWN * SLIDE * dt
				p[i] += v
			else:
				p[i] += v + Vector3.DOWN * GRAVITY * dt * dt
		for k in PASSES:
			for st in sticks:
				var i: int = st[0]
				var j: int = st[1]
				var d := p[j] - p[i]
				var length := d.length()
				if length < 0.0001 or (st[4] and length >= st[2]):
					continue
				var wi: float = 1.0 / POINTS[names[i]][3]
				var wj: float = 1.0 / POINTS[names[j]][3]
				var fix: Vector3 = d * ((length - st[2]) / length * st[3] / (wi + wj))
				p[i] += fix * wi
				p[j] -= fix * wj
			_knees()
		for i in p.size():
			if on[i]:
				_collide(h, space, i, dt)
		if held > 0.0:
			held -= dt
			sliding = held <= 0.0
			moved = 1.0
		elif sliding:
			_slid += dt
			moved = 1.0
	if sliding:
		_creep(h, delta)
	_quiet = _quiet + delta if moved < 0.12 and _age > 0.5 else 0.0


## While it slides: the flattened patch follows it down and leaves a smear; at the bottom it slumps.
func _creep(h, delta: float) -> void:
	var low := INF
	var middle := Vector3.ZERO
	var count := 0
	for i in p.size():
		if on[i]:
			low = minf(low, p[i].y - POINTS[names[i]][2])
			middle += p[i]
			count += 1
	middle /= maxi(count, 1)
	var foot := middle - wall * (wall.dot(middle) - wall_at)
	squash_at = foot
	_smear -= delta
	if _smear <= 0.0:
		_smear = 0.09
		h._smeared(foot + Vector3(randf_range(-0.07, 0.07), randf_range(0.15, 0.3), 0), wall)  # behind, then left above
	var hips := at("pelvis").y
	if hips < 0.32 or low < -0.02 or _slid > 2.8:
		_let_go()


func _let_go() -> void:
	held = 0.0
	sliding = false
	_slid = 0.0


## The dying nerves: an arm flaps, a leg kicks, less and less.
func _twitch(delta: float) -> void:
	if twitch <= 0.0 or held > 0.0 or sliding:
		return
	twitch -= delta
	_jerk -= delta
	if _jerk > 0.0:
		return
	_jerk = randf_range(0.06, 0.4)
	var dt := 1.0 / (Engine.physics_ticks_per_second * STEPS)
	var strength := clampf(twitch / 2.5, 0.25, 1.0)
	for n in [["ha_l", "ha_r", "ft_l", "ft_r", "kn_l", "kn_r"].pick_random(), ["el_l", "el_r", "head", "chest"].pick_random()]:
		var i := names.find(n)
		if on[i]:
			q[i] -= Vector3(randf_range(-1, 1), randf_range(0.2, 1.6), randf_range(-1, 1)) * strength * (0.8 if n in ["head", "chest"] else 1.7) * dt
	wake()


## Knees only bend one way.
func _knees() -> void:
	var across := at("hp_l") - at("hp_r")
	var up := at("chest") - at("pelvis")
	var ahead := across.cross(up).normalized()
	for side in ["l", "r"]:
		var i := names.find("kn_" + side)
		if not on[i]:
			continue
		var mid := (at("hp_" + side) + at("ft_" + side)) * 0.5
		var bend := (p[i] - mid).dot(ahead)
		if bend < 0.0 and held <= 0.0 and not sliding:
			p[i] -= ahead * bend * 0.5


func _collide(h, space: PhysicsDirectSpaceState3D, i: int, dt: float) -> void:
	var r: float = POINTS[names[i]][2]
	var way := p[i] - q[i]
	if way.length() > 0.0005:
		var ray := PhysicsRayQueryParameters3D.create(q[i], p[i] + way.normalized() * r, 1)
		var found := space.intersect_ray(ray)
		if found:
			var n: Vector3 = found.normal
			var known := false
			for pl in planes[i]:
				known = known or (pl[0] as Vector3).dot(n) > 0.95
			if not known:
				planes[i].append([n, n.dot(found.position), found.position])
	for k in range(planes[i].size() - 1, -1, -1):
		var pl: Array = planes[i][k]
		var n: Vector3 = pl[0]
		if p[i].distance_to(pl[2]) > 1.2:
			planes[i].remove_at(k)  # wandered off: look again
			continue
		var depth: float = pl[1] + r - n.dot(p[i])
		if depth <= 0.0:
			continue
		var v := p[i] - q[i]
		var into := -v.dot(n) / dt
		p[i] += n * depth
		var along := v - n * v.dot(n)
		q[i] = p[i] - along * (0.9 if absf(n.y) > 0.7 else 0.5)
		var upright := absf(n.y) < 0.5
		if upright and into > STICK_SPEED and held <= 0.0 and not sliding:
			held = HOLD
			wall = n
			wall_at = pl[1]
			squash_normal = n
			squash_offset = pl[1]
			squash_at = p[i] - n * r
			squash = clampf(into / 8.0, 0.8, 1.0)
		if into > STICK_SPEED and _said <= 0.0:
			_said = 0.12
			h._landed(p[i] - n * r, n, into)


## Lays the skeleton over the points.
func apply(h) -> void:
	var sk: Skeleton3D = h.skeleton
	var from: Transform3D = sk.global_transform.affine_inverse()
	var now := {}
	for i in names.size():
		now[names[i]] = from * p[i]
	var home := {}
	for i in names.size():
		home[names[i]] = rest[i]
	var hips := _frame(now.hp_l - now.hp_r, now.chest - now.pelvis) * _frame(home.hp_l - home.hp_r, home.chest - home.pelvis).inverse()
	var chest := _frame(now.sh_l - now.sh_r, now.neck - now.chest) * _frame(home.sh_l - home.sh_r, home.neck - home.chest).inverse()
	if not on[names.find("sh_l")] or not on[names.find("sh_r")]:
		chest = hips
	if not on[names.find("hp_l")] or not on[names.find("hp_r")]:
		hips = chest
	var turn := {"pelvis": hips, "chest": chest}
	# a half that was cut away still has skin on the torso's other bone (the raw end itself), so that
	# bone goes along with the half instead of staying where the body stood
	if not on[names.find("pelvis")]:
		now.pelvis = now.chest + chest * (home.pelvis - home.chest)
	if not on[names.find("chest")]:
		now.chest = now.pelvis + hips * (home.chest - home.pelvis)
	_lay(sk, "pelvis", hips, now.pelvis)
	var i1: int = h._named("spine.001")
	_turn(sk, i1, Basis(hips.get_rotation_quaternion().slerp(chest.get_rotation_quaternion(), 0.5)))
	_lay(sk, "chest", chest, now.chest)
	_turn(sk, h._named("spine.003"), chest)
	for c in [["neck", "head", "chest"], ["sh_l", "el_l", "chest"], ["el_l", "ha_l", "sh_l"], ["sh_r", "el_r", "chest"],
			["el_r", "ha_r", "sh_r"], ["hp_l", "kn_l", "pelvis"], ["kn_l", "ft_l", "hp_l"], ["hp_r", "kn_r", "pelvis"], ["kn_r", "ft_r", "hp_r"]]:
		var base: Basis = turn[c[2]]
		var was: Vector3 = (base * (home[c[1]] - home[c[0]])).normalized()
		var is_: Vector3 = (now[c[1]] - now[c[0]]).normalized()
		var r := base
		if on[names.find(c[1])] and was.length() > 0.5 and is_.length() > 0.5:
			r = Basis(Quaternion(was, is_)) * base
		turn[c[0]] = r
		if on[names.find(c[0])]:
			_lay(sk, c[0], r, now[c[0]])
	_lay(sk, "head", turn.neck, Vector3.INF)
	for c in [["ha_l", "el_l"], ["ha_r", "el_r"], ["ft_l", "kn_l"], ["ft_r", "kn_r"]]:
		if on[names.find(c[0])]:
			_lay(sk, c[0], turn[c[1]], now[c[0]])


static func _frame(across: Vector3, up: Vector3) -> Basis:
	var y := up.normalized()
	var x := (across - y * across.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


func _lay(sk: Skeleton3D, n: String, turned: Basis, where: Vector3) -> void:
	var i := ids[names.find(n)]
	_turn(sk, i, turned)
	if where.is_finite():
		var parent := sk.get_bone_parent(i)
		var base := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
		sk.set_bone_pose_position(i, base.affine_inverse() * where)


## Gives bone i its rest orientation turned by `turned`.
func _turn(sk: Skeleton3D, i: int, turned: Basis) -> void:
	if i < 0:
		return
	var parent := sk.get_bone_parent(i)
	var base := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var want := turned * sk.get_bone_global_rest(i).basis
	sk.set_bone_pose_rotation(i, (base.orthonormalized().inverse() * want.orthonormalized()).get_rotation_quaternion())
