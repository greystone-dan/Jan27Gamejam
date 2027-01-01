extends "res://rope_arm.gd"
# The rope arm with the throw the demo has now: the whip of his arm rolls down the cable, the loop falls
# in an arc, drops over, is drawn shut and cracks tight, and he sets his feet before the winch starts.
# Taken from the demo's scripts/arm.gd, for filming it in the lab. reel.gd flies the loop and hauls.
var feel := {"wind": 0.45, "wave": 0.85, "latch": 0.5, "brace": 0.22}
var along_way := 0.0
var hauling := false
var catch_r := POST
var _over := Vector3.ZERO
var _rolled := -1.0
var _twang := 0.0

static func on(to: Node3D, cheap := false, little := false) -> Node3D:
	var me: Node3D = load("res://throw_arm.gd").new()
	me.small = little
	me.robot = to
	me.light = cheap
	me.skel = to.skel
	me._build()
	return me

# Overhand: right back with the fist behind his head, over the top at full stretch, then down and out in front.
const COIL := {"hip": Vector3(0.14, 0.54, -0.3), "hip_turn": 0.6, "chest_turn": 0.8, "lean": -0.28, "roll": 0.14, "nod": -0.1,
	"footR": Vector3(0.34, 0.0, -0.38), "footL": Vector3(0.16, 0.0, 0.46), "hand": Vector3(0.26, 0.42, -0.34), "elbow": Vector3(1.0, 0.2, 0.3),
	"club": Vector2(0.0, 2.7), "gunarm": Vector2(-0.2, 0.5), "gun": Vector2(-0.3, 0.1), "spin": 0.0, "adv": 0.0, "lift": 0.0}
const OVER := {"hip": Vector3(0.06, 0.68, 0.02), "hip_turn": 0.0, "chest_turn": 0.1, "lean": 0.05, "roll": 0.08, "nod": 0.0,
	"footR": Vector3(0.3, 0.0, -0.34), "footL": Vector3(0.18, 0.0, 0.6), "hand": Vector3(0.14, 0.78, 0.2), "elbow": Vector3(1.0, 0.0, 0.2),
	"club": Vector2(0.0, 1.5), "gunarm": Vector2(0.2, 0.2), "gun": Vector2(-0.3, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}
const DOWN := {"hip": Vector3(0.0, 0.56, 0.28), "hip_turn": -0.3, "chest_turn": -0.4, "lean": 0.45, "roll": -0.05, "nod": -0.1,
	"footR": Vector3(0.28, 0.0, -0.3), "footL": Vector3(0.2, 0.0, 0.64), "hand": Vector3(0.0, 0.2, 0.78), "elbow": Vector3(0.9, 0.1, -0.1),
	"club": Vector2(0.0, 0.25), "gunarm": Vector2(0.45, 0.4), "gun": Vector2(-0.4, -0.1), "spin": 0.0, "adv": 0.0, "lift": 0.0}
# The arm carries on down after it has let go.
const THROUGH := {"hip": Vector3(0.0, 0.5, 0.26), "hip_turn": -0.4, "chest_turn": -0.5, "lean": 0.5, "roll": -0.05, "nod": -0.2,
	"footR": Vector3(0.28, 0.0, -0.3), "footL": Vector3(0.2, 0.0, 0.64), "hand": Vector3(0.0, -0.28, 0.6), "elbow": Vector3(1.0, -0.1, -0.5),
	"club": Vector2(0.0, 0.3), "gunarm": Vector2(0.4, 0.3), "gun": Vector2(-0.4, -0.1), "spin": 0.0, "adv": 0.0, "lift": 0.0}

const HEAVE := {"hip": Vector3(0.06, 0.5, -0.28), "hip_turn": 0.5, "chest_turn": 0.6, "lean": -0.26, "roll": 0.03, "nod": 0.08,
	"footR": Vector3(0.32, 0.0, -0.34), "footL": Vector3(0.24, 0.0, 0.5), "hand": Vector3(0.18, -0.3, 0.3), "elbow": Vector3(1.0, -0.2, -0.9),
	"club": Vector2(0.0, -0.12), "gunarm": Vector2(-0.3, 0.25), "gun": Vector2(-0.2, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}

func _act(dt: float) -> void:
	var wind: float = feel.wind
	if action == "whip":
		_rolled = -1.0
	if action == "whip" and t < wind:
		# He drops his weight back with it, then swings it through with hips, chest and arm in turn.
		if t < wind * 0.4:
			_toward(COIL, 9.0 / wind, dt)
		elif t < wind * 0.74:
			_toward(OVER, 14.0 / wind, dt)
		else:
			_toward(DOWN, 16.0 / wind, dt)
		grip = "pair"
		_spear = 1.0
		_tight = _spring(_tight, 1.1, 22.0, 0.45, dt)
		tension = clampf(_tight.x, -0.1, 1.3)
		return
	if action == "fly":
		_sail(dt)
		return
	if action == "bite" and t < feel.latch + feel.brace:
		_latch(dt)
		return
	if action in ["haul", "bite"]:
		action = "hold"
	if action == "hold":
		# The game moves him, or it. The loop only has to fit.
		var beat := 0.5 - 0.5 * cos(_clock * 9.0)
		var b := BRACE.duplicate()
		b.hand = BRACE.hand + Vector3(0.02, 0.03, -0.14) * beat
		b.lean = -0.1 - 0.1 * beat
		_toward(b if hauling else BRACE, 9.0, dt)
		grip = "pair"
		clutch = 0.0
		ring_r = move_toward(ring_r, catch_r, dt * 0.9)
		_head = _post()
		out = move_toward(out, clampf(_need() * (0.985 if hauling else 1.01), 0.4, back - 0.1), dt * (70.0 if hauling or out > _need() * 1.1 else 8.0))
		_tight = _spring(_tight, 0.75 + 0.25 * beat if hauling else 0.45, 22.0, 0.45, dt)
		tension = clampf(_tight.x, -0.1, 1.3)
		return
	super(dt)

func bite(what: Node3D, at: Vector3) -> void:
	_target = what
	_head = at
	_spear = 0.0
	rigid = 0.0
	_over = at
	hooked = true
	_start("bite")

func snap() -> void:
	_twang = 1.0
	_tight.y += 14.0
	if not _rig_v.is_empty():
		_rig_v.hand = Vector3(0.0, 0.6, -3.2)
		_rig_v.hip = Vector3(0.0, -0.8, -1.4)
		_rig_v.lean = -2.0

func fly_to(at: Vector3) -> void:
	_head = at

func _sail(dt: float) -> void:
	_toward(THROUGH if t < 0.3 else SHOW, 15.0 if t < 0.3 else 9.0, dt)
	grip = "open"
	clutch = 0.0
	_spin = move_toward(_spin, 0.0, dt * 200.0)
	_loose = 0.022 * (0.5 + power)
	twist = move_toward(twist, 0.0, dt * 14.0)
	if along_way > 0.06:
		_spear = move_toward(_spear, 0.0, dt * 20.0)
	if _spear <= 0.0:
		rigid = 0.0
		ring = move_toward(ring, 1.0, dt * 9.0)
		ring_r = move_toward(ring_r, maxf(0.34, catch_r), dt * 2.2)
		out = clampf(_need() * (1.05 + 0.14 * float(feel.wave)), out - dt * 6.0, back - 0.1)
	else:
		ring = 0.0
		ring_r = 0.1
	_tight = _spring(_tight, -0.1, 22.0, 0.45, dt)
	tension = clampf(_tight.x, -0.1, 1.3)

func _latch(dt: float) -> void:
	var all: float = feel.latch
	var fall := clampf(t / (all * 0.3), 0.0, 1.0)
	var shut := smoothstep(all * 0.3, all * 0.85, t)
	var pull := smoothstep(all * 0.6, all, t)
	_head = _over.lerp(_post(), fall * fall)
	ring = move_toward(ring, 1.0, dt * 14.0)
	var wide := maxf(0.34, catch_r * 1.15)
	ring_r = move_toward(ring_r, lerpf(wide, catch_r, shut), dt * 3.0)
	out = clampf(_need() * lerpf(1.12, 1.0, pull), out - dt * 9.0, minf(out + dt * 9.0, back - 0.1))
	grip = "loose" if t < all * 0.45 else "pair"
	if t < all * 0.55:
		_toward(SHOW, 10.0, dt)
	else:
		# Hand over his hip, weight back, heels in.
		_toward(HEAVE, 12.0, dt)
	_tight = _spring(_tight, 1.1 if t > all else 0.5 * pull, 22.0, 0.45, dt)
	tension = clampf(_tight.x, -0.1, 1.3)
	twist = 0.0
	clutch = 0.0
	_spear = 0.0
	rigid = 0.0

func _line(dt: float) -> void:
	if action == "fly" and _spear <= 0.0 and p.size() == N:
		# The same loose cable as when it lies round something, hung from the loop in the air.
		var ahead := _head - _hand()
		ahead.y = 0.0
		_flip = -1.0 if ahead.cross(Vector3.UP).dot(p[0] - p[N - 1]) > 0.0 else 1.0
		# The open loop points the way the cable behind it pulls, and lies flat again as it drops over.
		var pulls := (_head - p[N / 2 - MID - 4]).normalized()
		pulls = pulls.lerp(ahead.normalized(), maxf(0.25, smoothstep(0.7, 1.0, along_way)))
		nose = (nose.lerp(pulls, 1.0 - exp(-dt * 16.0)) if nose != Vector3.ZERO else ahead).normalized()
		action = "bite"
		hooked = true
		_wave(dt, along_way)
		super(dt)
		action = "fly"
		hooked = false
		nose = nose if along_way < 1.0 else Vector3.ZERO
		_heavy()
		return
	nose = Vector3.ZERO
	if action == "bite" and t < feel.latch * 0.4 and p.size() == N:
		_wave(dt, 1.0 + 0.5 * t / (feel.latch * 0.4)) # the last of it breaks over the loop
	if _twang > 0.0 and p.size() == N:
		_shiver(dt)
	super(dt)
	if action == "bite" and p.size() == N and dt > 0.0:
		_heavy()
	if action == "fly" and dt > 0.0:
		_live(dt)

func _wave(dt: float, at: float) -> void:
	var line := _head - p[0]
	line.y = 0.0
	var far := line.length()
	if far < 0.8:
		return
	var z := line / far
	var x := z.cross(Vector3.UP)
	var big := float(feel.wave) * minf(1.0, far / 3.5)
	for i in range(3, N - 3):
		var u := clampf((p[i] - p[0]).dot(z) / far, 0.0, 1.0)
		var d := _roll(u, at) - (_roll(u, _rolled) if _rolled >= 0.0 and _rolled <= at else Vector2.ZERO)
		p[i] += (x * d.x * 0.3 + Vector3.UP * d.y * 1.15) * big
		v[i] += (x * d.x * 0.3 + Vector3.UP * d.y * 1.15) * big / maxf(dt, 0.004) * 0.25
	_rolled = at

func _heavy() -> void:
	for k in 3:
		var even := p.duplicate()
		for i in range(3, N - 3):
			if i < N / 2 - MID - 1 or i > N / 2 + MID:
				p[i] = even[i].lerp((even[i - 1] + even[i + 1]) * 0.5, 0.45)

static func _roll(u: float, at: float) -> Vector2:
	var q := (u - at * 0.95) / 0.17
	var hump := exp(-q * q)
	var ends := smoothstep(0.0, 0.15, u) * smoothstep(1.02, 0.85, u) * smoothstep(0.0, 0.2, at)
	return Vector2(-2.0 * q * hump * 0.75, hump * 0.9 - 0.35 * exp(-(q + 1.9) * (q + 1.9))) * ends

func _shiver(dt: float) -> void:
	_twang = maxf(0.0, _twang - dt * 2.6)
	var x := (_head - p[0]).cross(Vector3.UP).normalized()
	for i in range(3, N - 3):
		var u := 1.0 - absf(2.0 * i / (N - 1) - 1.0)
		p[i] += (x * 0.7 + Vector3.UP * 0.7) * sin(_clock * 75.0) * sin(u * PI * 2.0) * 0.07 * _twang * _twang

func _live(_dt: float) -> void:
	var line := _head - p[0]
	var far := line.length()
	if far < 0.6:
		return
	var z := line / far
	var x := z.cross(Vector3.UP).normalized()
	var up := x.cross(z)
	var full := smoothstep(0.6, 2.5, far)
	var wave := float(feel.wave) * full * (1.0 - 0.6 * along_way)
	for i in range(2, N - 2):
		var u := clampf((p[i] - p[0]).dot(z) / far, 0.0, 1.0)
		var body := sin(PI * u)
		p[i] += (x * 0.8 + up * 0.6) * wave * body * sin(u * 9.0 - t * 30.0)
		p[i].y = maxf(p[i].y, RC * K)
