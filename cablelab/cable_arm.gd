extends "res://scripts/rope_arm.gd"
# The robot's rope arm, showing the one cable. Nothing here decides where cable goes: the points
# come from the simulation (main.gd), and this only poses the arm and draws them.

# Taking the loop to the clip on his chest.
const CLIP := {"hip": Vector3(0.0, 0.66, -0.02), "hip_turn": 0.0, "chest_turn": -0.15, "lean": 0.12, "roll": 0.0, "nod": 0.35,
	"footR": Vector3(0.26, 0.0, -0.16), "footL": Vector3(0.22, 0.0, 0.26), "hand": Vector3(0.2, -0.12, 0.42), "elbow": Vector3(1.0, -0.5, -0.2),
	"club": Vector2(0.0, 0.3), "gunarm": Vector2(-0.2, 0.15), "gun": Vector2(-0.2, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}
var mode := ""                   # "", "draw", "fly", "hooked", "lie", "home"
var hauling := false
var strands := PackedVector3Array()   # the thrown loop, fist to fist, in the world; empty when in hand
var tail := PackedVector3Array()      # the last of the cable from the base, ending at his back
var loop_len := CARRY
var open_len := 1.0                    # how much of it is in the open loop
var _want := PackedFloat32Array()

static func on(to: Node3D) -> Node3D:
	var me: Node3D = load("res://cable_arm.gd").new()
	me.robot = to
	me.small = true
	me.skel = to.skel
	me._build()
	me._want.resize(N)
	return me

func fist() -> Vector3:
	return skel.global_transform * _H * Vector3(0, 0.085, 0)

func clamp_at() -> Vector3:
	return skel.global_transform * (_D * CLAMP) if _ready_ else robot.winch().origin

func _act(dt: float) -> void:
	back = 26.0
	out = clampf(loop_len, CARRY, back - 0.5)
	clutch = 1.0 if mode == "fly" else 0.0
	var pull := 0.12
	match mode:
		"draw":
			_toward(DRAW, 11.0, dt)
			pull = 0.4
		"fly":
			_toward(WHIP if t < 0.18 else SHOW, 20.0 if t < 0.18 else 8.0, dt)
		"hooked":
			_toward(BRACE, 10.0, dt)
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
