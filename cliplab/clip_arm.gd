extends "res://throw_arm.gd"
# The rope arm with a belt of three clips, and the cable running through both arms. Still one cable:
#   base, back reel, right arm, right fist, the loop, left hand, left arm, his head.
# Clip a loop and it becomes: reel, right arm, loop 2, left arm, clip 1, loop 1, clip 1, head. And so on, up to three.
# That is route 1. On route 2 each hand has its own loop, and the clips take the right hand's:
#   reel, right arm, right loop, right arm, the clips, left arm, left loop, left arm, his head.
# It is posed, not simulated: show.gd moves the hands and turns the values below from 0 to 1.
const PLACES := [Vector3(0.24, 0.12, 0.20), Vector3(0.0, 0.085, 0.24), Vector3(-0.24, 0.05, 0.20)]  # on his hips; 1 is at his left
const INNER := 0.030             # the strand nearer his belly in a clip
const OUTER := 0.100
const GRAB := 0.505              # from the left elbow to the cable in that hand
const TUBE := 220
const BIG_REEL := 15.0           # three loops and a fourth in hand need this much on his back

var posts: Array = []            # Node3D, one for each loop
var held: Array = []             # {len, mark}: loops already clipped
var phase_ := "live"             # live, dock, neck
var dock := 0.0
var drop_l := 1.0                # the last clipped loop's tail: 0 still in the left arm, 1 straight to its next clip
var slack_l := 0.0               # how much that tail droops before the reel takes it in
var drop_r := 0.0                # way 2: 0 in the right arm, 1 out of it
var took := 0.0                  # the left hand has the cable
var laid := 0.0                  # the cable lies in the left arm
var fresh := 0.0                 # the next loop has been fed out
var jaw := [0.0, 0.0, 0.0]       # 1 is open
var gate_l := 0.0
var gate_r := 0.0
var two_gates := false
var route := 1                   # 1: one loop between both hands. 2: a loop in each hand
var left_at := Vector3(0.2, 0.3, 0.45)   # where the left hand goes, from his hips
var right_at := Transform3D()    # the right fist, from his hips: Y along the cable
var right_w := true
var hand_l := Vector3.ZERO       # where the left hand holds the cable
var bare_at := Vector3(-0.24, 0.36, 0.42)
var paid := 0.0

var _P: Transform3D
var _LF: Transform3D
var _LU: Transform3D
var _left_now := Vector3.INF
var _tubes: Array = []
var _parts := {}
var _jaws: Array = []
var _gl: Array = []
var _cl: Array = []
var _gr: Array = []
var _cl2: Array = []
var _gl2: Array = []
var _gr2: Array = []
var _loose_w := 0.0
var _let_go := 0.0
var _begun := false
var _hand_to_clip := 0.2

static func on(to: Node3D, _cheap := false, _little := false) -> Node3D:
	var me: Node3D = load("res://clip_arm.gd").new()
	me.small = true
	me.robot = to
	me.back = BIG_REEL
	me.skel = to.skel
	me._build()
	return me

func _build() -> void:
	super()
	var kit: Node = (load("res://assets/arm/clips.glb") as PackedScene).instantiate()
	for n in kit.get_children():
		_parts[String(n.name)] = (n as MeshInstance3D).mesh
	kit.free()
	_add("Bar")
	for i in 3:
		_add("Clip")
		_jaws.append(_add("Jaw"))
		_cl.append(_add("Cradle"))
		_gl.append(_add("Gate"))
		_gr.append(_add("Gate"))
		_cl2.append(_add("Cradle"))
		_gl2.append(_add("Gate"))
		_gr2.append(_add("Gate"))
	for i in 5:
		var m := MeshInstance3D.new()
		m.mesh = _tube(TUBE * 2, 12)
		m.custom_aabb = AABB(Vector3(-20, -4, -20), Vector3(40, 12, 40))
		var sm := ShaderMaterial.new()
		sm.shader = cable_mat.shader
		m.material_override = sm
		add_child(m)
		_tubes.append(m)

func _add(what: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _parts[what]
	m.set_meta("what", what)
	m.add_to_group("belt")
	add_child(m)
	return m

# ---------------- what the demonstration calls ----------------

# The loop that has been pushed into the next clip now belongs to it.
func hand_over() -> void:
	var k := held.size()
	# The stripes stay where they are on the cable when the loop changes hands.
	held.append({"len": _length(_held_line(k, 0.0)), "mark": paid / K - _hand_to_clip})
	phase_ = "neck"
	hooked = false
	ring = 0.0
	_spear = 0.0
	rigid = 1.0
	out = CARRY
	action = "posed"
	_target = null
	p.resize(0)
	drop_l = 0.0
	slack_l = 1.0
	took = 0.0
	laid = 0.0
	fresh = 0.0

func live() -> void:
	phase_ = "live"
	action = ""

# Jump straight to having `n` loops clipped and the next one ready.
func set_held(n: int) -> void:
	held.clear()
	hooked = false
	ring = 0.0
	_spear = 0.0
	rigid = 1.0
	out = CARRY
	action = ""
	_next = ""
	hauling = false
	along_way = 0.0
	_target = null
	_rig = {}
	_rig_w = 0.0
	p.resize(0)
	phase_ = "live"
	dock = 0.0
	drop_l = 1.0
	slack_l = 0.0
	drop_r = 0.0
	took = 0.0
	laid = 0.0
	fresh = 0.0
	gate_l = 0.0
	gate_r = 0.0
	jaw = [0.0, 0.0, 0.0]
	_loose_w = 0.0
	for k in n:
		held.append({"len": 0.0, "mark": 0.0})
	if _begun:
		for k in n:
			held[k].len = _length(_held_line(k, 0.0))

func clip(k: int) -> Transform3D:
	return _P * Transform3D(Basis(), PLACES[k])

# His own pose: the throw, with the hips kept nearly still, since cables are tied to them now.
func pose(face: float) -> Dictionary:
	var d := super(face)
	if d.has("rig"):
		var r: Dictionary = (d.rig as Dictionary).duplicate()
		var h: Vector3 = r.hip
		r.hip = Vector3(h.x * 0.3, lerpf(0.7, h.y, 0.35), h.z * 0.3)
		r.hip_turn = float(r.hip_turn) * 0.35
		d.rig = r
	if right_w and action in ["", "posed"]:
		d["hand"] = skel.global_transform * _bone("Pelvis") * right_at
	return d

func _act(dt: float) -> void:
	if action == "posed":
		_let_go = move_toward(_let_go, 1.0, dt * 1.6)
		_rig_w = move_toward(_rig_w, 0.0, dt * 2.0 * _let_go)
		if _rig_w <= 0.0:
			_rig = {}
		if hooked:
			out = move_toward(out, _need() * 1.03, dt * 2.0)
			_head = _post()
			ring_r = move_toward(ring_r, catch_r, dt)
		_tight = _spring(_tight, 0.15, 22.0, 0.45, dt)
		tension = clampf(_tight.x, -0.1, 1.3)
		clutch = 0.0
		twist = 0.0
		return
	_let_go = 0.0
	super(dt)
	twist = 0.0

func store() -> float:
	return clampf(back - paid, 0.1, 14.2)

func drive(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.04)
	_clock += dt
	t += dt
	var paid_was := paid
	var base_was := base_out
	_act(dt)
	_P = _bone("Pelvis")
	_left_arm(dt)
	_pose_bones(dt)
	_line(dt)
	_to_base(dt)
	var want := _measure()
	paid = want if not _begun else lerpf(paid, want, 1.0 - exp(-dt * 14.0))
	if not _begun:
		paid_was = paid
	if dt > 0.0:
		flow = (paid - paid_was) / dt
		base_flow = (base_out - base_was) / dt
	_wheels(dt, paid - paid_was, base_out - base_was)
	_begun = true
	_loose_w = move_toward(_loose_w, 0.0 if action in ["", "posed"] and not hooked else 1.0, dt * 4.0)
	_belt()
	_draw()

# ---------------- the left arm ----------------

func _left_arm(dt: float) -> void:
	var goal := _P * left_at
	_left_now = goal if _left_now == Vector3.INF else _left_now.lerp(goal, 1.0 - exp(-dt * 11.0))
	var s := _bone("UpperArmL").origin
	var upper: Vector3 = robot._rest("ForearmL")
	var fore: Vector3 = (robot._rest("Muzzle0") as Vector3).normalized()
	var l1 := upper.length()
	var l2 := GRAB
	var to := _left_now - s
	var d := clampf(to.length(), absf(l1 - l2) + 0.05, (l1 + l2) * 0.985)
	to = to.normalized()
	var chest := _bone("Chest").basis.orthonormalized()
	var pole := chest * Vector3(0.9, -0.75, -0.55)
	var bend := (pole - to * pole.dot(to)).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var e := s + to * along + bend * sqrt(maxf(0.0, l1 * l1 - along * along))
	var w := s + to * d
	robot._turn_global("UpperArmL", Basis(Quaternion(upper.normalized(), (e - s).normalized())))
	# The model's forearm was built with its own sideways axis; that is where the cable lies.
	var up0 := Vector3(0, 1, 0.3)
	var x0 := up0.cross(fore).normalized()
	var z := (w - e).normalized()
	var x := Vector3(1, 0.12, 0.1)
	x = (x - z * x.dot(z)).normalized()
	robot._turn_global("ForearmL", Basis(x, z.cross(x), z) * Basis(x0, fore.cross(x0), fore).inverse())
	_LF = Transform3D(Basis(x, z.cross(x), z), e)
	var uz := (e - s).normalized()
	var ux := (x + Vector3(0.6, 0.2, 0))
	ux = (ux - uz * ux.dot(uz)).normalized()
	_LU = Transform3D(Basis(ux, uz.cross(ux), uz), s)
	hand_l = _LF * Vector3(0, 0, GRAB)

# ---------------- clips, gates ----------------

const ON_FORE := [0.30, 0.13]
const LIES := 0.092              # how far out from the left arm's middle the cable lies

func _belt() -> void:
	var clips := 0
	for c in get_children():
		if not c.has_meta("what"):
			continue
		if c.get_meta("what") == "Bar":
			c.transform = _P
		elif c.get_meta("what") == "Clip":
			c.transform = clip(clips)
			clips += 1
	for k in 3:
		_jaws[k].transform = clip(k) * Transform3D(Basis(Vector3.RIGHT, -2.1 * float(jaw[k])), Vector3(0, 0.052, 0.132))
	for i in 3:
		var limb := _LF if i < 2 else _LU
		var at := limb * Vector3(LIES, 0, ON_FORE[i] if i < 2 else 0.19)
		_hinge(_cl[i], at, limb.basis.z, limb.basis.x, 0.0)
		_hinge(_gl[i], at, limb.basis.z, limb.basis.x, gate_l if route == 1 else 0.0)
		at = limb * Vector3(-LIES, 0, ON_FORE[i] if i < 2 else 0.19)
		_cl2[i].visible = route == 2
		_gl2[i].visible = route == 2
		_gr2[i].visible = route == 2
		_hinge(_cl2[i], at, limb.basis.z, -limb.basis.x, 0.0)
		_hinge(_gl2[i], at, limb.basis.z, -limb.basis.x, 0.0)
		_gr[i].visible = two_gates
		var right: Transform3D = [_F, _U, _U][i]
		var q: Vector3 = [Vector3(0, 0.09, 0.092), Vector3(0, 0.235, RS + 0.002), Vector3(0, 0.10, RS + 0.002)][i]
		_hinge(_gr[i], right * q, right.basis.y, right.basis.z, gate_r)
		q = [Vector3(0.155, 0.285, 0.055), Vector3(0.168, 0.14, 0.050), Vector3(0.150, 0.235, 0)][i]
		_hinge(_gr2[i], right * q, right.basis.y, right.basis.x, gate_l)

# Put a gate so the cable at `at`, running along `way`, lies behind it, facing `out_`.
func _hinge(m: Node3D, at: Vector3, way: Vector3, out_: Vector3, open: float) -> void:
	way = way.normalized()
	out_ = (out_ - way * out_.dot(way)).normalized()
	var b := Basis(way, out_.cross(way), out_)
	m.transform = Transform3D(b * Basis(Vector3.RIGHT, -2.0 * open), at + b * Vector3(0, 0.046, 0.035))

# ---------------- where the cable runs ----------------

func _keys(key: PackedVector3Array, n: int) -> PackedVector3Array:
	var far := _smooth(key)
	var line := PackedVector3Array()
	for i in n:
		line.append(_curve.sample_baked(far * i / (n - 1), true))
	return line

static func _length(line: PackedVector3Array) -> float:
	var far := 0.0
	for i in line.size() - 1:
		far += line[i].distance_to(line[i + 1])
	return far

static func _even(line: PackedVector3Array, n: int) -> PackedVector3Array:
	var step := _length(line) / (n - 1)
	var new_ := PackedVector3Array()
	var i := 0
	var gone := 0.0
	var seg := line[0].distance_to(line[1])
	for k in n:
		var want := step * k
		while gone + seg < want and i < line.size() - 2:
			gone += seg
			i += 1
			seg = line[i].distance_to(line[i + 1])
		new_.append(line[i].lerp(line[i + 1], clampf((want - gone) / maxf(seg, 0.00001), 0.0, 1.0)))
	return new_

# From line a to line b, swinging out by `by` halfway so the cable goes round him and not through him.
static func _morph(a: PackedVector3Array, b: PackedVector3Array, u: float, by := Vector3.ZERO) -> PackedVector3Array:
	if u <= 0.0:
		return a
	if u >= 1.0:
		return b
	var new_ := PackedVector3Array()
	var n := b.size()
	var even := _even(a, n)
	for i in n:
		new_.append(even[i].lerp(b[i], u) + by * sin(PI * u) * sin(PI * i / (n - 1)))
	return new_

func _post_in(k: int) -> Vector3:
	return skel.global_transform.affine_inverse() * (posts[k] as Node3D).global_position

# Loop k: out of its clip at his left side, round its post, and back in at his right side.
# `full` is its length; what it doesn't need hangs down.
func _held_line(k: int, full: float) -> PackedVector3Array:
	var c := clip(k)
	var post := _post_in(k)
	var from := c * Vector3(0.12, -0.012, 0.13)
	var to := c * Vector3(-0.12, -0.012, 0.19)
	var ahead := post - c.origin
	ahead.y = 0.0
	ahead = ahead.normalized()
	var side := Vector3.UP.cross(ahead)
	var r := POST / K
	var d := post.distance_to(from)
	var spare := maxf(0.0, (full - 2.0 * d - 0.6) * 0.5) if full > 0.0 else 0.05
	var hang := minf(0.3, sqrt(0.375 * d * spare)) + 0.03
	var key := PackedVector3Array([c * Vector3(0, 0, INNER), c * Vector3(0.055, 0, INNER), c * Vector3(0.10, -0.004, 0.060), from])
	var a := post + side * r
	var b := post - side * r
	for u in [0.3, 0.6]:
		key.append(from.lerp(a, u) + Vector3.DOWN * hang * 4.0 * u * (1.0 - u))
	for i in 7:
		var g := PI * i / 6.0
		key.append(post + (side * cos(g) + ahead * sin(g)) * r)
	for u in [0.4, 0.7]:
		key.append(b.lerp(to, u) + Vector3.DOWN * hang * 4.0 * u * (1.0 - u))
	key.append_array([to, c * Vector3(-0.10, -0.004, 0.125), c * Vector3(-0.055, 0, OUTER), c * Vector3(0, 0, OUTER)])
	return _keys(key, 130)

# From the left hand, along the left arm and over his shoulder to `n` - 1, the last clip, or his head if there is none.
func _left_run(n: int) -> PackedVector3Array:
	var key := PackedVector3Array([hand_l, _LF * Vector3(0.060, 0, GRAB - 0.008), _LF * Vector3(0.105, 0, GRAB - 0.075)])
	for s in ON_FORE:
		key.append(_LF * Vector3(LIES, 0, s))
	key.append(_LF.origin + (_LF.basis.x + _LU.basis.x).normalized() * 0.115)
	key.append(_LU * Vector3(LIES, 0, 0.19))
	key.append(_LU * Vector3(0.10, 0, 0.05))
	if n == 0:
		key.append(_LU.origin + Vector3(0.06, 0.15, 0.0))
		key.append_array(_into_head(_LU.origin))
	else:
		var c := clip(n - 1)
		var chest := _bone("Chest")
		key.append(_LU.origin + Vector3(0.02, 0.10, 0.10))
		key.append(_LU.origin + Vector3(-0.02, -0.05, 0.19))
		key.append(chest * Vector3(0.20, -0.06, 0.40).lerp(chest.affine_inverse() * c * Vector3(-0.12, 0.25, 0.14), 0.35))
		key.append(c * Vector3(-0.135, 0.12, 0.10))
		key.append_array([c * Vector3(-0.105, 0.025, 0.045), c * Vector3(-0.055, 0, INNER), c * Vector3(0, 0, INNER)])
	return _keys(key, 90)

# From the right fist, up the inside of the right arm, and on to the last clip or to the left shoulder.
func _right_run(n: int) -> PackedVector3Array:
	var inv := skel.global_transform.affine_inverse()
	var back_ := _shape(out, out)
	var turn := _H * (back_ + Vector3(0.02, -0.07, -0.165))
	var key := PackedVector3Array([inv * p[N - 1], _H * (back_ + Vector3(0, 0, -0.10)), _H * (back_ + Vector3(0.012, -0.020, -0.165)),
		turn.lerp(_F * Vector3(0.160, 0.40, 0.055), 0.5), _F * Vector3(0.155, 0.285, 0.055), _F * Vector3(0.168, 0.14, 0.050), _F.origin + _axis * 0.170, _U * Vector3(0.150, 0.235, 0.0)])
	var chest := _bone("Chest")
	key.append((_U * Vector3(0.12, 0.08, 0.02)).lerp(chest * Vector3(-0.26, 0.12, 0.30), 0.5))
	if n == 0:
		key.append(chest * Vector3(-0.14, 0.02, 0.33))
		key.append(chest * Vector3(0.08, 0.02, 0.33))
		key.append(_left_start())
	else:
		var c := clip(n - 1)
		key.append(chest * Vector3(-0.17, -0.04, 0.34))
		key.append(c * Vector3(-0.135, 0.12, 0.10))
		key.append_array([c * Vector3(-0.105, 0.025, 0.045), c * Vector3(-0.055, 0, INNER), c * Vector3(0, 0, INNER)])
	return _keys(key, 100)

func _left_start() -> Vector3:
	return _bone("Chest") * Vector3(0.235, 0.16, 0.22)

# Route 2: the left arm's own loop. Out along the arm, round a loop that hangs at the wrist, back up, and into his head.
func _left_chain() -> PackedVector3Array:
	var key := PackedVector3Array([_left_start(), _LU * Vector3(0.10, 0, 0.05), _LU * Vector3(LIES, 0, 0.19), _LF.origin + (_LF.basis.x + _LU.basis.x).normalized() * 0.115])
	for s in [0.13, 0.30]:
		key.append(_LF * Vector3(LIES, 0, s))
	var wrist := _LF * Vector3(0, 0, 0.40)
	var x := _LF.basis.x
	key.append(wrist + x * 0.10 + Vector3(0, -0.06, 0))
	key.append(wrist + x * 0.13 + Vector3(0, -0.24, 0.03))
	key.append(wrist + Vector3(0, -0.37, 0.05))
	key.append(wrist - x * 0.13 + Vector3(0, -0.24, 0.03))
	key.append(wrist - x * 0.10 + Vector3(0, -0.06, 0))
	for s in [0.30, 0.13]:
		key.append(_LF * Vector3(-LIES, 0, s))
	key.append(_LF.origin - (_LF.basis.x + _LU.basis.x).normalized() * 0.115)
	key.append(_LU * Vector3(-LIES, 0, 0.19))
	key.append(_LU * Vector3(-0.07, 0.10, 0.0))
	key.append(_LU.origin + Vector3(0.0, 0.17, -0.02))
	key.append_array(_into_head(_LU.origin))
	return _keys(key, 150)

func _run(n: int) -> PackedVector3Array:
	return _left_run(n) if route == 1 else _right_run(n)

func _into_head(from: Vector3) -> PackedVector3Array:
	var sock := _socket()
	var rear := sock * Vector3(0, 0.20, 0)
	var aside := from - rear
	aside.y = 0.0
	aside = aside.normalized()
	return PackedVector3Array([rear + aside * 0.17 + Vector3(0, 0.02, 0), rear + aside * 0.08 + Vector3(0, 0.06, 0), rear, sock * Vector3(0, 0.12, 0)])

# A clipped loop's tail: on to the clip before it, or up to his head from the first.
func _tail(k: int, droop_: float) -> PackedVector3Array:
	var c := clip(k)
	var key := PackedVector3Array([c * Vector3(0, 0, OUTER), c * Vector3(0.055, 0, OUTER)])
	if k > 0:
		var q := clip(k - 1)
		key.append(c * Vector3(0.10, -0.012, 0.095))
		key.append((c * Vector3(0.10, -0.03, 0.09)).lerp(q * Vector3(-0.10, -0.03, 0.05), 0.5) + Vector3(0, -0.01 - 0.34 * droop_, 0.16 * droop_))
		key.append_array([q * Vector3(-0.10, -0.012, 0.035), q * Vector3(-0.055, 0, INNER), q * Vector3(0, 0, INNER)])
	elif route == 2:
		var chest := _bone("Chest")
		key.append(c * Vector3(0.11, 0.015 - 0.05 * droop_, 0.10 + 0.02 * droop_))
		key.append(c * Vector3(0.155, 0.11 - 0.34 * droop_, 0.08 + 0.10 * droop_))
		key.append(chest * Vector3(0.235, -0.10 - 0.16 * droop_, 0.24 + 0.16 * droop_))
		key.append(_left_start())
	else:
		var chest := _bone("Chest")
		key.append(c * Vector3(0.11, 0.015 - 0.05 * droop_, 0.10 + 0.02 * droop_))
		key.append(c * Vector3(0.155, 0.11 - 0.34 * droop_, 0.08 + 0.10 * droop_))
		key.append(chest * Vector3(0.235, -0.10 - 0.16 * droop_, 0.24 + 0.16 * droop_))
		key.append(chest * Vector3(0.19, 0.15, 0.27))
		key.append_array(_into_head(chest * Vector3(0.19, 0.2, 0.25)))
	return _keys(key, 60)

# The loop in his hands when nothing is going on: it hangs between them.
func _rest_loop(a: Vector3, way: Vector3, full: float) -> PackedVector3Array:
	var gap := a.distance_to(hand_l)
	var low := maxf(0.05, (full / K - gap) * 0.47)
	var mid := (a + hand_l) * 0.5
	var in_ := hand_l - _LF.basis.x * 0.09
	var ahead := Vector3(0, 0, 1)
	return _keys(PackedVector3Array([a, a + way * 0.10, a.lerp(mid, 0.45) + Vector3.DOWN * low * 0.72 + ahead * 0.10, mid + Vector3.DOWN * low + ahead * 0.11, in_.lerp(mid, 0.45) + Vector3.DOWN * low * 0.72 + ahead * 0.08, in_, hand_l]), N)

# The thrown loop: the rope arm's own, with its second strand led to the left hand.
func _thrown(inv: Transform3D) -> PackedVector3Array:
	var line := PackedVector3Array()
	var off := hand_l - inv * p[N - 1] if route == 1 else Vector3.ZERO
	for i in N:
		var u := maxf(0.0, 2.0 * i / (N - 1) - 1.0)
		line.append(inv * p[i] + off * u)
	return line

# Everything past the right fist as far as the last clip, or his head.
func _past_fist(inv: Transform3D) -> PackedVector3Array:
	var a := inv * p[0]
	var way := (_H.basis.z).normalized()
	var n := held.size()
	var line := PackedVector3Array()
	if phase_ == "neck":
		var c := clip(n - 1)
		a = a.lerp(_P * bare_at, drop_r)
		var end := c * Vector3(-0.10, 0.006, 0.035)
		var mid := a.lerp(end, 0.5) + Vector3.DOWN * 0.02
		var m := mid.lerp(hand_l, took)
		var into := PackedVector3Array([c * Vector3(-0.055, 0, INNER), c * Vector3(0, 0, INNER)])
		var one := _keys(PackedVector3Array([a, a + way * 0.05 * (1.0 - drop_r), a.lerp(m, 0.6) + Vector3.DOWN * 0.02, m]) if drop_r < 1.0 else PackedVector3Array([a, a.lerp(m, 0.5) + Vector3(-0.03, 0, 0.02), m]), N)
		if fresh > 0.0 and route == 1:
			one = _morph(one, _rest_loop(a, way, out), fresh)
		var key := PackedVector3Array([m, m.lerp(end, 0.5) + Vector3(0, -0.03, 0.03) * took, end])
		key.append_array(into)
		if route == 2:
			# The fold he pulled out is laid up the inside of the right arm, and then the loop is fed out of the fist.
			var fold := one
			fold.append_array(_keys(key, 60).slice(1))
			if laid <= 0.0:
				return fold
			var b := inv * p[N - 1]
			var tight := _keys(PackedVector3Array([a, a + way * 0.06, a.lerp(b, 0.5) + way * 0.10, b + way * 0.06, b]), N)
			tight = _morph(tight, _thrown(inv), fresh)
			tight.append_array(_right_run(n).slice(1))
			return _morph(fold, tight, laid, Vector3(0.02, 0.06, 0.18))
		var two := _morph(_keys(key, 90), _left_run(n), laid, Vector3(0.10, 0.0, 0.16)) if laid > 0.0 else _keys(key, 90)
		line.append_array(one)
		line.append_array(two.slice(1))
		return line
	if route == 2:
		var own := _thrown(inv)
		if phase_ == "dock":
			own = _morph(own, _docked(a, way, n), dock)
		line.append_array(own)
		line.append_array(_right_run(n).slice(1))
		return line
	var loop := _rest_loop(a, way, out) if _loose_w <= 0.0 else _thrown(inv)
	if _loose_w > 0.0 and _loose_w < 1.0:
		loop = _morph(_rest_loop(a, way, out), loop, _loose_w)
	if phase_ == "dock":
		loop = _morph(loop, _docked(a, way, n), dock)
	line.append_array(loop)
	line.append_array(_left_run(n).slice(1))
	return line

# Both strands lying in clip k, from fist to left hand.
func _docked(a: Vector3, way: Vector3, k: int) -> PackedVector3Array:
	var c := clip(k)
	var line := _keys(PackedVector3Array([a, a + way * 0.04, c * Vector3(-0.10, 0.004, 0.035), c * Vector3(-0.055, 0, INNER), c * Vector3(0, 0, INNER)]), 14)
	_hand_to_clip = _length(line)
	line.append_array(_held_line(k, 0.0).slice(1))
	line.append_array(_lead_out(k).slice(1))
	return line

func _lead_out(k: int) -> PackedVector3Array:
	var c := clip(k)
	if route == 2:
		# Back over the top of the clip to the same fist.
		var b := skel.global_transform.affine_inverse() * p[N - 1]
		return _keys(PackedVector3Array([c * Vector3(0, 0, OUTER), c * Vector3(0.055, 0, OUTER), c * Vector3(0.105, 0.04, 0.135), c * Vector3(0.07, 0.105, 0.17), (c * Vector3(-0.06, 0.12, 0.18)).lerp(b, 0.3), b]), 24)
	return _keys(PackedVector3Array([c * Vector3(0, 0, OUTER), c * Vector3(0.055, 0, OUTER), c * Vector3(0.10, 0.006, 0.11), hand_l - _LF.basis.x * 0.05, hand_l]), 14)

var _line_now := PackedVector3Array()
var _held_now: Array = []
var _left_now_line := PackedVector3Array()

# Lay out the cable, and add up how much of it is past the fist.
func _measure() -> float:
	var inv := skel.global_transform.affine_inverse()
	_line_now = _past_fist(inv)
	var all := _length(_line_now)
	_held_now.clear()
	for k in held.size():
		var line := _held_line(k, held[k].len)
		var last := k == held.size() - 1
		var tail := _tail(k, slack_l if last else 0.0)
		if last and drop_l < 1.0:
			var still := _lead_out(k)
			still.append_array(_run(k).slice(1))
			tail = _morph(still, tail, drop_l, Vector3(0.16, 0.0, 0.14) if route == 1 else Vector3(-0.05, 0.0, 0.25))
		line.append_array(tail.slice(1))
		_held_now.append(line)
		all += _length(line)
	_left_now_line = PackedVector3Array()
	if route == 2:
		_left_now_line = _left_chain()
		all += _length(_left_now_line)
	return all * K

func _lay_tube(i: int, line: PackedVector3Array, start: float, n: Vector3) -> void:
	_tubes[i].visible = true
	line = _even(line, TUBE)
	var step := _length(line) / (TUBE - 1)
	var pts := PackedVector4Array()
	var side := PackedVector4Array()
	pts.resize(TUBE)
	side.resize(TUBE)
	for j in TUBE:
		var q := line[j]
		var d := (line[mini(j + 1, TUBE - 1)] - line[maxi(j - 1, 0)]).normalized()
		n = (n - d * n.dot(d)).normalized()
		pts[j] = Vector4(q.x, q.y, q.z, start - step * j)
		side[j] = Vector4(n.x, n.y, n.z, 0.0)
	var m: ShaderMaterial = _tubes[i].material_override
	m.set_shader_parameter("pts", pts)
	m.set_shader_parameter("side", side)
	m.set_shader_parameter("radius", RC)

func _draw() -> void:
	var lead := paid / K
	_lay_tube(0, _line_now, lead, _H.basis.x)
	_tubes[4].visible = route == 2
	if route == 2:
		_lay_tube(4, _left_now_line, _length(_left_now_line), Vector3.UP)
	for k in 3:
		_tubes[k + 1].visible = k < _held_now.size()
		if k < _held_now.size():
			_lay_tube(k + 1, _held_now[k], held[k].mark, Vector3.UP)
	var slack := 1.0 - clampf(tension, 0.0, 1.0)
	var inv := skel.global_transform.affine_inverse()
	var line := PackedVector3Array()
	# 1. The base to the eye under the drum.
	for i in NB:
		line.append(inv * _bp[i])
	# 2. Held by the clamp, then up and into the hollow axle.
	var key := PackedVector3Array()
	for q in [CLAMP, Vector3(0.292, -0.13, -0.045), Vector3(0.288, -0.065, -0.018), Vector3(0.255, -0.012, 0.0), Vector3(0.205, 0, 0), Vector3(0.10, 0, 0)]:
		key.append(_D * q)
	var into_axle := _smooth(key)
	for i in NC * 2 - 2:
		line.append(_curve.sample_baked(into_axle * (i + 1.0) / (NC * 2 - 2), true))
	var lay := _lay(store() / K)
	var ang := _leave(lay.y)
	var off := _D * Vector3(lay.z, lay.y * sin(ang), lay.y * cos(ang))
	var up := _D.basis * Vector3(0, -cos(ang), sin(ang))
	line.append(off - up * 0.02)
	line.append(off - up * 0.01)
	# 3. Up from the winch, over the sprung pulley, round the elbow and through the rollers.
	key.clear()
	key.append(off)
	key.append(_D * Vector3(lay.z, EY - 0.02, EZ))
	key.append(_D * Vector3(lay.z, EY + 0.02, EZ))
	var drop := 0.05 * clampf(tension, 0.0, 1.2)
	var hub := _M * Vector3(0, -drop, 0)
	var mi := _M.affine_inverse()
	var eye := key[2]
	key.append(_ease_(0, eye.lerp(hub + _M.basis * Vector3(0, 0.02, -SR), 0.5), 0.035 * slack))
	var a_in := fposmod(_tangent(mi * eye - Vector3(0, -drop, 0), SR, -1.0), TAU)
	var saddle := _U * Vector3(0, 0.085, RS)
	var a_out := minf(wrapf(_tangent(mi * saddle - Vector3(0, -drop, 0), SR, 1.0), -PI * 0.75, PI * 1.25), a_in - 0.5)
	for i in 7:
		var a := lerpf(a_in, a_out, i / 6.0)
		var r := SR + 0.022 * slack * sin(PI * i / 6.0)
		key.append(_M * Vector3(0, r * sin(a) - drop, r * cos(a)))
	var gap := key[key.size() - 1]
	var shoulder := _U.origin
	var aside := (_M.basis * Vector3(-1, 0, 0)).normalized()
	for i in 2:
		var q := gap.lerp(saddle, (i + 1) / 3.0)
		var gap_ := q - shoulder
		if gap_.length() < 0.112:
			q = shoulder + (gap_ + aside * 0.06).normalized() * 0.112
		if i == 0:
			q = _ease_(1, q, 0.018 * slack)
		key.append(q)
	key.append(saddle)
	key.append(_U * Vector3(0, 0.215, RS + 0.004 * slack))
	for i in 6:
		var a := _bend * i / 5.0
		if i == 0 and _bend < 0.3:
			continue
		key.append(_F.origin + (_U.basis.z).rotated(_axis, -a) * (RS + 0.012 * slack * sin(PI * i / 5.0)))
	key.append(_F * Vector3(0, 0.09, 0.090 + 0.012 * slack))
	key.append(_F * Vector3(0, 0.165, 0.052))
	key.append(_F * Vector3(0, YF, 0.030 + 0.008 * clutch))
	key.append(_F * Vector3(0, 0.32, 0.006))
	key.append(_C * Vector3(0, 0.40, -0.018))
	key.append(_C * Vector3(0, 0.462, -0.050))
	var into := _shape(0.0, maxf(out, 0.1))
	var throat := _H * (into + Vector3(0, -0.012, -0.165))
	key.append(_ease_(2, (_C * Vector3(0, 0.535, -0.098)).lerp(throat, 0.25), 0.012 * slack))
	key.append(throat)
	key.append(_H * (into + Vector3(0, 0, -0.10)))
	key.append(inv * p[0])
	var long := _smooth(key)
	var to_gap := _curve.get_closest_offset(gap)
	var bare := _P * bare_at
	for i in NA:
		var at := long * float(i) / (NA - 1)
		var q := _curve.sample_baked(at, true)
		if drop_r > 0.0 and at > to_gap:
			# Way 2: out of the gates, from the back pulley straight to where the left hand can reach it.
			var u := (at - to_gap) / (long - to_gap)
			var free := gap.lerp(bare, u) + Vector3(-0.16, 0.10, 0.10) * sin(PI * u) * (1.0 - 0.3 * u)
			q = q.lerp(free, drop_r) + Vector3(-0.16, 0.05, 0.16) * sin(PI * drop_r) * sin(PI * u)
		line.append(q)
	var fist := NB + NC * 2 + NA
	var mark := PackedFloat32Array()
	mark.resize(fist)
	var run := lead
	for i in range(fist - 1, -1, -1):
		if i < fist - 1:
			run = 0.0 if i == NB + NC * 2 - 3 else run + line[i].distance_to(line[i + 1])
		mark[i] = run
	base_mark = mark[0] if behind else mark[0] + base_out / K
	_reel.set_shader_parameter("spare", store() / K)
	_reel.set_shader_parameter("loose", _loose)
	_reel.set_shader_parameter("mark", mark[NB + NC * 2])
	var n := _H.basis.x
	for i in range(fist - 1, -1, -1):
		var d := (line[mini(i + 1, fist - 1)] - line[maxi(i - 1, 0)]).normalized()
		n = (n - d * n.dot(d)).normalized()
		_pts[i] = Vector4(line[i].x, line[i].y, line[i].z, mark[i])
		_side[i] = Vector4(n.x, n.y, n.z, 1.0 if i >= NB + NC * 2 - 4 and i < NB + NC * 2 or not behind and i < NB - 1 else 0.0)
	for i in range(fist, ALL):
		_pts[i] = _pts[fist - 1]
		_side[i] = _side[fist - 1]
		if i > fist:
			_side[i].w = 1.0
	cable_mat.set_shader_parameter("pts", _pts)
	cable_mat.set_shader_parameter("side", _side)
	cable_mat.set_shader_parameter("radius", RC)
