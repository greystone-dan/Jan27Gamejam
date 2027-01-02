extends "res://scripts/rope_arm.gd"
# The robot's arms, showing the one cable. Nothing here decides where the loops go: their points
# come from the simulation (main.gd). This poses the arms and draws the cable on him:
#   loose:    base, back reel, right arm, loop, left hand, chest plug
#   hooked:   base, back reel, right arm, loop, left hand, belt hook, what it holds, belt hook, chest plug
#   one hand: base, back reel, right arm, folded loop, right fist again, slack, left hand, and on as before
# From the plug in his chest a lead of fixed length goes to his head. Nothing slides through the plug.
# The left hand only holds the cable. Hooks, ring and left arm are the character design's (cliplab).
const Tube := preload("res://loop_tube.gd")
const Gear := preload("res://gear.gd")
const Launcher := preload("res://launcher.gd")
const LATCH := Vector3(0, 0.062, -0.005)
const LAMP := Vector3(0.036, 0.084, -0.026)
const ROLL := 0.011              # how far a roller's groove is from its middle
const PLACES := [Vector3(0.24, 0.12, 0.20), Vector3(0.0, 0.085, 0.24), Vector3(-0.24, 0.05, 0.20)]  # the hooks, on his belt; 1 is at his left
const RING := Vector3(0.235, 0.10, 0.30)   # the plug in his chest: all his cable ends here
const LEAD := 0.84               # metres of cable from there to his head, always the same
const LEAD_N := 30
const INNER := 0.030             # the strand nearer his belly in a clip
const OUTER := 0.100
const GRAB := 0.505              # from the left elbow to the cable in that hand
const LOOP_OUT := Vector3(0.12, -0.012, 0.13)    # where a clipped loop leaves its clip, and comes back
const LOOP_IN := Vector3(-0.12, -0.012, 0.19)
const NECK := Vector3(-0.10, 0.006, 0.035)       # where the cable from his arm goes into the last hook
const TAIL := 44                 # points from a clipped loop on to the next clip, or his head

# Taking the loop to the hook on his belt.
const CLIP := {"hip": Vector3(0.0, 0.66, -0.02), "hip_turn": 0.0, "chest_turn": -0.15, "lean": 0.12, "roll": 0.0, "nod": 0.35,
	"footR": Vector3(0.26, 0.0, -0.16), "footL": Vector3(0.22, 0.0, 0.26), "hand": Vector3(0.2, -0.12, 0.42), "elbow": Vector3(1.0, -0.5, -0.2),
	"club": Vector2(0.0, 0.3), "gunarm": Vector2(-0.2, 0.15), "gun": Vector2(-0.2, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}
# The throw of the open loop, overhand. Coiled right back; the heave, led by the hips with the arm last;
# the follow-through down over his front foot; then the jolt as it bites, and he sits back into it.
const COIL := {"hip": Vector3(0.13, 0.52, -0.30), "hip_turn": 0.62, "chest_turn": 0.88, "lean": -0.13, "roll": 0.05, "nod": 0.0,
	"footR": Vector3(0.34, 0.0, -0.42), "footL": Vector3(0.16, 0.0, 0.50), "hand": Vector3(0.34, 0.44, -0.26), "elbow": Vector3(1.0, 0.1, 0.2),
	"club": Vector2(0.15, 2.55), "gunarm": Vector2(-0.7, 0.3), "gun": Vector2(-0.3, 0.15), "spin": 0.0, "adv": 0.0, "lift": 0.0}
const HEAVE := {"hip": Vector3(0.02, 0.60, 0.24), "hip_turn": -0.15, "chest_turn": 0.05, "lean": 0.16, "roll": 0.0, "nod": 0.0,
	"footR": Vector3(0.30, 0.05, -0.36), "footL": Vector3(0.18, 0.0, 0.66), "hand": Vector3(0.16, 0.52, 0.42), "elbow": Vector3(1.0, 0.2, 0.0),
	"club": Vector2(0.0, 1.2), "gunarm": Vector2(0.3, 0.4), "gun": Vector2(-0.4, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}
const FOLLOW := {"hip": Vector3(-0.04, 0.50, 0.34), "hip_turn": -0.45, "chest_turn": -0.72, "lean": 0.46, "roll": -0.10, "nod": -0.15,
	"footR": Vector3(0.28, 0.06, -0.10), "footL": Vector3(0.20, 0.0, 0.70), "hand": Vector3(-0.14, -0.22, 0.70), "elbow": Vector3(0.7, -0.7, 0.1),
	"club": Vector2(-0.2, -0.35), "gunarm": Vector2(0.5, 0.5), "gun": Vector2(-0.5, -0.1), "spin": 0.0, "adv": 0.0, "lift": 0.0}
const WATCH := {"hip": Vector3(0.0, 0.58, 0.14), "hip_turn": 0.0, "chest_turn": 0.05, "lean": 0.16, "roll": 0.0, "nod": 0.0,
	"footR": Vector3(0.28, 0.0, -0.20), "footL": Vector3(0.22, 0.0, 0.52), "hand": Vector3(0.10, -0.06, 0.66), "elbow": Vector3(0.9, -0.5, -0.4),
	"club": Vector2(0.0, 0.1), "gunarm": Vector2(0.0, 0.25), "gun": Vector2(-0.3, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}
const BITE := {"hip": Vector3(0.0, 0.54, 0.16), "hip_turn": -0.1, "chest_turn": -0.15, "lean": 0.28, "hand": Vector3(0.06, 0.0, 0.80), "nod": 0.1}
# Winding in, he throws his weight back and comes up again, over and over.
const LUG := {"hip": Vector3(0.06, 0.47, -0.34), "hip_turn": 0.55, "chest_turn": 0.70, "lean": -0.30, "hand": Vector3(0.20, -0.24, 0.26), "footR": Vector3(0.32, 0.0, -0.46)}
const PACE := {"hip": 1.35, "footR": 1.35, "footL": 1.35, "hip_turn": 1.25, "lean": 1.1, "chest_turn": 1.0, "hand": 0.9, "club": 0.75, "gunarm": 0.8}
var drawn := 0.0                 # how far he has coiled for the throw, 0 to 1
var mode := ""                   # "", "draw", "fly", "hooked", "lie", "home"
var hauling := false
var strands := PackedVector3Array()   # the thrown loop, fist to fist, in the world; empty when in hand
var tail := PackedVector3Array()      # the last of the cable from the base, ending at his back
var loop_len := CARRY
var open_len := 1.0                    # how much of it is in the open loop
var _want := PackedFloat32Array()
var clipped := 0                 # how many loops are on his belt
var opening := 0.0               # the next clip's jaw: 1 is open
# After a hook shuts, 0 to 1: the left hand lets go, takes the cable between the right fist and that
# hook, and pulls. The reel turns and a new loop comes down the right arm.
var grab := 1.0
var hand_l := Vector3.ZERO       # where the left hand holds the cable, on the robot
# 0 to 1, for melee: his left hand brings its end of the loop over to the right fist, which takes both
# strands. At a half it has them, and the left hand draws back, holding the slack in between.
var one := 0.0
var slack := PackedVector3Array()     # that slack, fist to left hand, in the world; empty without it
var slack_hand := Vector3(0.22, 0.19, 0.42)   # where he holds it, from his hips
var cut := 0                     # where in what dress() gave the cable lies still on him
var _lead: MeshInstance3D
# Turns the two strands of the folded loop are wound round each other, the same as given to the sim's
# set_twist. Wound, that stretch has a finer tube of its own, as a coil needs more points than a loop.
var wound := 0.0
var _rope: MeshInstance3D
var _arch := 0.05                # how high the lead stands, so that its length comes out right
var guard := 0.0                 # 0 to 1: his left forearm is up across him, with the shield on it
var jolt := 0.0                  # something has just hit it
var _left_now := Vector3.INF
var _LF := Transform3D()
var _LU := Transform3D()
var _hooks: Array = []           # the three hooks on his belt, in their parts
var _latch := [0.0, 0.0, 0.0]
var _lit := [0.0, 0.0, 0.0]
var hook_run := [0.0, 0.0, 0.0]  # metres of cable that have run through each hook, to turn its rollers
var _bar: MeshInstance3D
var _plug: MeshInstance3D
var gun: Node3D                  # the launcher on the back of his right hand

static func on(to: Node3D) -> Node3D:
	var me: Node3D = load("res://cable_arm.gd").new()
	me.robot = to
	me.small = true
	me.skel = to.skel
	me._build()
	me._want.resize(N)
	var kit := Gear.parts("res://assets/gear/belt.glb")
	me._bar = kit.Bar
	me._plug = kit.Ring
	me.add_child(me._bar)
	me.add_child(me._plug)
	for k in 3:
		var hook := {}
		for what in ["Hook", "Latch", "HookLamp", "RollA", "RollB"]:
			var m := MeshInstance3D.new()
			m.mesh = kit["Roll" if what.begins_with("Roll") else what].mesh
			m.material_override = Gear.lamp() if what == "HookLamp" else Gear.material()
			me.add_child(m)
			hook[what] = m
		me._hooks.append(hook)
	for n in ["Hook", "Latch", "HookLamp", "Roll"]:
		kit[n].free()
	me.gun = Launcher.new()
	me.gun.build(Gear.parts("res://assets/gear/launcher.glb"))
	me.add_child(me.gun)
	me._lead = Tube.new(LEAD_N)
	me._lead.top_level = true
	me.add_child(me._lead)
	me._rope = Tube.new(Tube.LONG)
	me._rope.top_level = true
	me._rope.visible = false
	me.add_child(me._rope)
	return me

func fist() -> Vector3:
	return skel.global_transform * _H * Vector3(-FOLD * smoothstep(0.3, 0.5, one), 0.085, 0)

# Where the slack comes out at the back of it.
func fist_back() -> Vector3:
	return skel.global_transform * _H * Vector3(FOLD, 0.08, -0.12)

# The line his right fist grips along, with the fist's middle at its start and +Z out of the fist.
func grip_line() -> Transform3D:
	return skel.global_transform * _H * Transform3D(Basis(), Vector3(0, 0.085, 0))

# Where the left hand holds it.
func left() -> Vector3:
	return skel.global_transform * hand_l

# His left forearm: its elbow, +Z along it to the hand.
func left_arm() -> Transform3D:
	return skel.global_transform * _LF

# Where the loop in hand ends: in his left hand. Until that hand has it, the cable goes on to the hook.
func held() -> Vector3:
	return skel.global_transform * _held()

func _held() -> Vector3:
	var at := hand_l if grab >= 1.0 or clipped == 0 else (_clip(clipped - 1) * NECK).lerp(hand_l, smoothstep(0.34, 0.46, grab))
	return at.lerp(_H * Vector3(FOLD, 0.085, 0), smoothstep(0.38, 0.5, one))

# Where hooked loop `k` leaves his belt, and comes back.
func loop_ends(k: int) -> Array:
	var c := skel.global_transform * _clip(k)
	return [c * LOOP_OUT, c * LOOP_IN]

# With nothing going on, his right fist is up in front too, and the loop hangs between his hands.
func rest_hand() -> Transform3D:
	var along := Vector3(0.75, -0.15, 0.55).normalized()
	var x := Vector3.UP.cross(along).normalized()
	var at := Vector3(-0.30, 0.16, 0.46)
	if grab < 1.0 and clipped > 0:
		# Out of the way, so the other hand can get at the cable.
		var c: Vector3 = PLACES[clipped - 1]
		at = at.lerp(Vector3(minf(-0.34, c.x - 0.24), c.y - 0.02, 0.48), smoothstep(0.0, 0.25, grab) * (1.0 - smoothstep(0.65, 1.0, grab)))
	# In towards the other hand while the strands change over.
	at = at.lerp(Vector3(-0.12, 0.24, 0.50), sin(PI * one))
	return skel.global_transform * _bone("Pelvis") * Transform3D(Basis(x, along, x.cross(along)), at)

func clamp_at() -> Vector3:
	return skel.global_transform * (_D * CLAMP) if _ready_ else robot.winch().origin

# What the back reel shows wound on it. The reel as built takes three full layers and no more: past that the
# cable would run off its side. So the pack is drawn to fit, however many metres are in it.
const FULL_REEL := 13.9
var in_pack := 1.0               # how much of the pack is still on the reel, 0 to 1
func store() -> float:
	return FULL_REEL * clampf(in_pack, 0.0, 1.0)

func _act(dt: float) -> void:
	back = 26.0
	out = clampf(loop_len, CARRY, back - 0.5)
	clutch = 1.0 if mode == "fly" else 0.0
	var pull := 0.12
	match mode:
		"draw":
			var goal := DRAW.duplicate()
			var u := smoothstep(0.0, 1.0, drawn)
			for k in goal:
				goal[k] = lerp(goal[k], COIL[k], u)
			# Held, it trembles a little: all his weight is behind it.
			goal.hand += Vector3(0, sin(_clock * 31.0), sin(_clock * 23.0)) * 0.012 * u
			_sprung(goal, 12.0, dt)
			pull = 0.4 + 0.4 * u
		"heave":
			_sprung(HEAVE, 34.0, dt)
			pull = 0.9
		"fly":
			_sprung(FOLLOW if t < 0.24 else WATCH, 26.0 if t < 0.24 else 9.0, dt)
		"hooked":
			if t < 0.14:
				var goal := BRACE.duplicate()
				goal.merge(BITE, true)
				_sprung(goal, 24.0, dt)
			else:
				var goal := BRACE.duplicate()
				_beat = _beat + dt * 1.7 if hauling else 0.0
				var heave_ := 0.5 - 0.5 * cos(TAU * minf(_beat, 1000.0)) if hauling else 0.0
				for k in LUG:
					goal[k] = lerp(goal[k], LUG[k], maxf(heave_, 0.35 * float(hauling)))
				_sprung(goal, 11.0, dt)
			pull = 1.0 if hauling else 0.55
		"clip":
			_toward(CLIP, 16.0, dt)
			pull = 0.5
		"home", "lie":
			_toward(SHOW, 9.0, dt)
			pull = 0.3
		_:
			_rig_w = move_toward(_rig_w, 0.0, dt * 3.5)
			if _rig_w <= 0.0:
				_rig = {}
	_tight = _spring(_tight, pull, 22.0, 0.45, dt)
	tension = clampf(_tight.x, -0.1, 1.3)
	grip = "open" if mode == "fly" else "pair"

var _beat := 0.0
# Like _toward, but his hips and feet run ahead and his hand and the cable in it follow.
func _sprung(goal: Dictionary, speed: float, dt: float) -> void:
	if _rig.is_empty():
		_toward(goal, speed, dt)
		return
	var w := _rig_w
	for k in goal:
		_rig_w = w
		_toward({k: goal[k]}, speed * float(PACE.get(k, 1.0)), dt)

func set_mode(to: String) -> void:
	if to != mode:
		mode = to
		t = 0.0

func _line(_dt: float) -> void:
	var hand := skel.global_transform * _H
	p.resize(N)
	if strands.size() < 2:
		for i in N:
			var at := hand * _shape(_at(i), out)
			at.y = maxf(at.y, RC * K)
			p[i] = at
		return
	var long := 0.0
	for i in strands.size() - 1:
		long += strands[i].distance_to(strands[i + 1])
	# More of the drawn points go where the loop is open, so it stays round.
	for i in N:
		_want[i] = _at(i) / maxf(out, 0.01) * long
	_place(strands, p, _want)

# How far along the cable each drawn point is. The stripes use it too, so it must match _line.
func _at(i: int) -> float:
	if strands.size() < 2:
		return super(i)
	var mid := clampf(open_len, out * 0.25, out * 0.7)
	var side := N / 2 - MID
	var leg := (out - mid) * 0.5
	if i < side:
		return leg * i / side
	if i >= N - side:
		return out - leg * (N - 1 - i) / side
	return leg + mid * float(i - side) / (N - 1 - 2 * side)

func _to_base(_dt: float) -> void:
	_bp.resize(NB)
	var line := tail
	if line.size() < 2:
		var from := skel.global_transform * (_D * CLAMP)
		line = PackedVector3Array([from + Vector3.DOWN * 0.3, from])
	_resample(line, _bp, NB)

# The same line with `n` points, evenly spread along it.
static func _resample(line: PackedVector3Array, into: PackedVector3Array, n: int) -> void:
	var total_ := 0.0
	for i in line.size() - 1:
		total_ += line[i].distance_to(line[i + 1])
	var want := PackedFloat32Array()
	for i in n:
		want.append(total_ * i / (n - 1))
	_place(line, into, want)

# Points on the line at these distances along it, lowest first.
static func _place(line: PackedVector3Array, into: PackedVector3Array, want: PackedFloat32Array) -> void:
	var seg := 0
	var before := 0.0
	var seg_len := line[0].distance_to(line[1])
	for i in want.size():
		while seg < line.size() - 2 and want[i] > before + seg_len:
			before += seg_len
			seg += 1
			seg_len = line[seg].distance_to(line[seg + 1])
		into[i] = line[seg].lerp(line[seg + 1], clampf((want[i] - before) / maxf(seg_len, 0.0001), 0.0, 1.0))

# ---------------- the left arm, the belt and the chest ring (from cliplab) ----------------

func _clip(k: int) -> Transform3D:
	return _bone("Pelvis") * Transform3D(Basis(), PLACES[k])

func drive(delta: float) -> void:
	_left_arm(clampf(delta, 0.0, 0.04))
	super(delta)
	robot._pistons() # again, now that his left arm has moved
	_bar.transform = _bone("Pelvis")
	_plug.transform = _bone("Chest") * Transform3D(Basis(), RING)
	for k in 3:
		var at := _clip(k)
		var wide := opening if k == clipped else 0.0
		# A latch snaps back a little too far, and a hook with a loop in it is lit.
		_latch[k] = _latch[k] + (-1.9 * wide - _latch[k]) * (1.0 - exp(-delta * (18.0 if wide > 0.0 else 34.0)))
		_lit[k] = move_toward(_lit[k], 1.0 if k < clipped else 0.0, delta * 5.0)
		var h: Dictionary = _hooks[k]
		h.Hook.transform = at
		h.Latch.transform = at * Transform3D(Basis(Vector3.RIGHT, _latch[k]), LATCH)
		h.HookLamp.transform = at * Transform3D(Basis(), LAMP)
		Gear.shine(h.HookLamp, 0.05 + 2.6 * _lit[k])
		for s in [1, -1]:
			h["RollA" if s > 0 else "RollB"].transform = at * Transform3D(Basis(Vector3.BACK, -hook_run[k] / ROLL), Vector3(0.060 * s, -0.056, 0))
	gun.transform = _H * Transform3D(Basis(), Vector3(0, 0.085, 0))

func _left_arm(dt: float) -> void:
	var hips := _bone("Pelvis")
	var at := Vector3(0.20, 0.20, 0.50)
	var quick := 11.0
	if clipped > 0:
		# High enough to keep the hooks in sight, and over the last one used.
		at = Vector3(PLACES[clipped - 1].x * 0.6 + 0.12, 0.40, 0.50)
	if grab < 0.46 and clipped > 0:
		# Off the hook and out to the side, then onto the cable half way to the right fist.
		quick = 30.0
		var c := PLACES[clipped - 1] as Vector3
		at = c + Vector3(0.16, 0.05, 0.30) if grab < 0.16 else hips.affine_inverse() * ((_clip(clipped - 1) * NECK).lerp(_H * Vector3(0, 0.085, 0), 0.5)) + Vector3(0.0, 0.0, 0.01)
	elif grab < 1.0:
		quick = 16.0
	match mode:
		"draw":
			# Out in front, along the throw.
			at = Vector3(0.24, 0.26, 0.44).lerp(Vector3(0.10, 0.40, 0.56), drawn)
		"heave":
			at = Vector3(0.26, 0.24, 0.40)
			quick = 20.0
		"fly":
			at = Vector3(0.30, 0.16, 0.34)
		"clip":
			at = hips.affine_inverse() * (_clip(mini(clipped, 2)) * Vector3(0.20, 0.03, 0.22))
	if one > 0.0:
		quick = 34.0
		var by := hips.affine_inverse() * (_H * Vector3(FOLD + 0.085, 0.10, -0.03))
		at = at.lerp(by, smoothstep(0.0, 0.36, one)) if one < 0.5 else by.lerp(slack_hand, smoothstep(0.5, 1.0, one))
	if guard > 0.0:
		# Up across his chest, behind the shield.
		at = at.lerp(Vector3(-0.02, 0.50, 0.44) + Vector3(0, 0.02, -0.10) * jolt, smoothstep(0.0, 1.0, guard))
		quick = lerpf(quick, 34.0, guard)
	var goal := hips * at
	if robot.hand_room.is_valid():
		goal = skel.global_transform.affine_inverse() * (robot.hand_room.call(skel.global_transform * goal, dt, 1) as Vector3)
	_left_now = goal if _left_now == Vector3.INF else _left_now.lerp(goal, 1.0 - exp(-dt * quick))
	var s := _bone("UpperArmL").origin
	var upper: Vector3 = robot._rest("ForearmL")
	var fore: Vector3 = (robot._rest("Muzzle0") as Vector3).normalized()
	var l1 := upper.length()
	var to := _left_now - s
	var d := clampf(to.length(), absf(l1 - GRAB) + 0.05, (l1 + GRAB) * 0.985)
	to = to.normalized()
	var pole := _bone("Chest").basis.orthonormalized() * Vector3(0.9, -0.75, -0.55)
	var bend := (pole - to * pole.dot(to)).normalized()
	var along := (l1 * l1 - GRAB * GRAB + d * d) / (2.0 * d)
	var e := s + to * along + bend * sqrt(maxf(0.0, l1 * l1 - along * along))
	var w := s + to * d
	robot._turn_global("UpperArmL", Basis(Quaternion(upper.normalized(), (e - s).normalized())))
	# The model's forearm was built with its own sideways axis; that is where the cable lies.
	var x0 := Vector3(0, 1, 0.3).cross(fore).normalized()
	var z := (w - e).normalized()
	var x := Vector3(1, 0.12, 0.1)
	x = (x - z * x.dot(z)).normalized()
	robot._turn_global("ForearmL", Basis(x, z.cross(x), z) * Basis(x0, fore.cross(x0), fore).inverse())
	_LF = Transform3D(Basis(x, z.cross(x), z), e)
	_LU.origin = s
	hand_l = _LF * Vector3(0, 0, GRAB)

func _keys(key: PackedVector3Array, n: int) -> PackedVector3Array:
	var far := _smooth(key)
	var line := PackedVector3Array()
	for i in n:
		line.append(_curve.sample_baked(far * i / (n - 1), true))
	return line

# From the left hand on: into the last hook used, or the chest plug if there is none.
func _from_left() -> PackedVector3Array:
	var side := _LF.basis.x
	var key := PackedVector3Array([hand_l, hand_l + side * 0.075])
	if clipped == 0:
		var q := _bone("Chest")
		key.append((hand_l + side * 0.13).lerp(q * (RING + Vector3(0.05, -0.2, 0.12)), 0.5) + Vector3.DOWN * 0.03)
		key.append_array([q * (RING + Vector3(0, -0.10, 0.008)), q * (RING + Vector3(0, -0.02, 0))])
	else:
		var c := _clip(clipped - 1)
		key.append(hand_l + side * 0.10 + Vector3(0, 0.07, -0.05))
		key.append(hand_l.lerp(c * Vector3(-0.09, 0.125, 0.15), 0.62) + Vector3(0.03, 0.06, 0.02))
		key.append(c * Vector3(-0.115, 0.09, 0.13))
		key.append_array([c * Vector3(-0.115, 0.012, 0.055), c * Vector3(-0.055, 0, INNER), c * Vector3(0, 0, INNER)])
	return key

# The same while he is still getting hold of it: from the loop's end straight into the hook.
func _from_held(n: int) -> PackedVector3Array:
	if one > 0.3:
		# On through the right fist, along the slack, and through the left hand.
		var key := PackedVector3Array([_held()])
		var inv := skel.global_transform.affine_inverse()
		for i in range(0, slack.size() - 2, 2):
			key.append(inv * slack[i])
		var on_ := _from_left()
		return _keys(key + on_ if _held().distance_to(on_[0]) > 0.02 else on_, n)
	var full := _keys(_from_left(), n)
	if grab >= 1.0 or clipped == 0:
		return full
	var c := _clip(clipped - 1)
	var e := _held()
	var into := PackedVector3Array([e])
	if e.distance_to(c * NECK) > 0.04:
		into.append_array([e.lerp(c * NECK, 0.5), c * NECK])
	into.append_array([c * Vector3(-0.055, 0, INNER), c * Vector3(0, 0, INNER)])
	var short := _keys(into, n)
	var u := smoothstep(0.46, 0.95, grab)
	for i in n:
		full[i] = short[i].lerp(full[i], u)
	return full

# The lead from the plug to his head. The arch over his shoulder rises or sinks to use up its length.
func _draw_lead() -> void:
	var q := _bone("Chest")
	var sock := _socket()
	var rear := sock * Vector3(0, 0.20, 0)
	var aside := _LU.origin - rear
	aside.y = 0.0
	aside = aside.normalized()
	for n in 3:
		var up := Vector3.UP * _arch
		var far := _smooth(PackedVector3Array([q * (RING + Vector3(0, 0.02, 0)), q * (RING + Vector3(0, 0.10, -0.01)), _LU.origin + Vector3(-0.03, 0.10, 0.06) + up,
			rear + aside * 0.17 + up * 0.9, rear + aside * 0.08 + Vector3(0, 0.035, 0) + up * 0.5, rear, sock * Vector3(0, 0.12, 0)]))
		_arch = clampf(_arch + (LEAD / K - far) * 0.5, -0.06, 0.30)
	var line := PackedVector3Array()
	var long := _curve.get_baked_length()
	for i in LEAD_N:
		line.append(skel.global_transform * _curve.sample_baked(long * i / (LEAD_N - 1), true))
	_lead.draw(line)

# A clipped loop as it is drawn: through its clip, along `line` from the simulation, back through the
# clip, and on to the clip before it or the plug in his chest.
func dress(k: int, line: PackedVector3Array) -> PackedVector3Array:
	var c := _clip(k)
	var key := PackedVector3Array([c * LOOP_IN, c * Vector3(-0.10, -0.004, 0.125), c * Vector3(-0.055, 0, OUTER), c * Vector3(0, 0, OUTER), c * Vector3(0.055, 0, OUTER)])
	if k > 0:
		var q := _clip(k - 1)
		key.append(c * Vector3(0.10, -0.012, 0.095))
		key.append((c * Vector3(0.10, -0.03, 0.09)).lerp(q * Vector3(-0.10, -0.03, 0.05), 0.5) + Vector3(0, -0.01, 0))
		key.append_array([q * Vector3(-0.10, -0.012, 0.035), q * Vector3(-0.055, 0, INNER), q * Vector3(0, 0, INNER)])
	else:
		var q := _bone("Chest")
		key.append(c * Vector3(0.105, 0.02, 0.10))
		key.append_array([q * (RING + Vector3(0, -0.10, 0.01)), q * (RING + Vector3(0, -0.02, 0))])
	var x := skel.global_transform
	var all := PackedVector3Array([x * (c * Vector3(0, 0, INNER)), x * (c * Vector3(0.055, 0, INNER)), x * (c * Vector3(0.10, -0.004, 0.060))])
	all.append_array(line)
	var tail_ := _keys(key, TAIL + 1)
	var near := INF
	for i in range(1, TAIL + 1):
		var off := tail_[i].distance_to(c * Vector3(0, 0, OUTER))
		if off < near:
			near = off
			cut = all.size()
		all.append(x * tail_[i])
	return all

# Everything up to the loop is the rope arm's own. Past it the cable goes by the left hand.
func _draw() -> void:
	super()
	_draw_lead()
	if strands.size() < 2:
		return
	var line := _from_held(NH + 1)
	var i0 := ALL - NH - 1
	var n := Vector3(_side[i0].x, _side[i0].y, _side[i0].z)
	var run := _pts[i0].w
	for i in range(1, NH + 1):
		var d := (line[mini(i + 1, NH)] - line[i - 1]).normalized()
		n = (n - d * n.dot(d)).normalized()
		run -= line[i].distance_to(line[i - 1])
		_pts[i0 + i] = Vector4(line[i].x, line[i].y, line[i].z, run)
		_side[i0 + i] = Vector4(n.x, n.y, n.z, 0.0)
	_rope.visible = absf(wound) > 0.02 and one >= 0.5
	if _rope.visible:
		_draw_wound()
		for i in range(ALL - NH - N, ALL - NH):
			_side[i].w = 1.0
	cable_mat.set_shader_parameter("pts", _pts)
	cable_mat.set_shader_parameter("side", _side)

# The twisted pair. Between two points of the simulation a strand may go more than half way round, so
# it is not drawn point to point: the middle line and the turn of each pair are, and the strands follow.
func _draw_wound() -> void:
	var n := strands.size()
	var half := n / 2
	var ends := half - 3          # from here on the fold is drawn as it is
	var mid := PackedVector3Array()
	var sides := PackedVector3Array()
	var ups := PackedVector3Array()
	var turn := PackedFloat32Array()
	var wide := PackedFloat32Array()
	for i in half:
		mid.append((strands[i] + strands[n - 1 - i]) * 0.5)
	var side := strands[n - 1] - strands[0]
	for i in half:
		var along := (mid[mini(i + 1, half - 1)] - mid[maxi(i - 1, 0)]).normalized()
		side = side - along * side.dot(along)
		side = side.normalized() if side.length() > 0.0001 else along.cross(Vector3.UP).normalized()
		var up := along.cross(side)
		var off := (strands[n - 1 - i] - strands[i]) * 0.5
		var due := TAU * wound * i / half
		var is_ := atan2(off.dot(up), off.dot(side))
		sides.append(side)
		ups.append(up)
		turn.append(due + wrapf(is_ - due, -PI, PI))
		wide.append(Vector2(off.dot(up), off.dot(side)).length())
	var one_way := PackedVector3Array()
	var back_ := PackedVector3Array()
	var at := PackedFloat32Array()
	var many := (Tube.LONG - 16) / 2
	for k in many:
		var x := float(ends) * k / (many - 1)
		var i := mini(int(x), ends - 1)
		var f := x - i
		var m := mid[i].cubic_interpolate(mid[i + 1], mid[maxi(i - 1, 0)], mid[i + 2], f)
		var a := lerpf(turn[i], turn[i + 1], f)
		var out_ := (sides[i].lerp(sides[i + 1], f) * cos(a) + ups[i].lerp(ups[i + 1], f) * sin(a)) * lerpf(wide[i], wide[i + 1], f)
		one_way.append(m - out_)
		back_.append(m + out_)
		at.append(x)
	# Round the fold.
	var line := one_way.duplicate()
	var place := at.duplicate()
	var far := n - 1 - ends
	for k in range(1, 17):
		var x := lerpf(ends, far, k / 17.0)
		var i := int(x)
		line.append(strands[i].cubic_interpolate(strands[i + 1], strands[i - 1], strands[i + 2], x - i))
		place.append(x)
	for k in range(many - 1, -1, -1):
		line.append(back_[k])
		place.append(n - 1 - at[k])
	for k in place.size():
		place[k] = (loop_len * (1.0 - place[k] / (n - 1))) / K
	_rope.lay(line, place)
