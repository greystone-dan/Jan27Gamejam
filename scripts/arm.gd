extends "res://scripts/rope_arm.gd"
# The rope arm in play. rope_arm.gd does the machinery and the look; this hands the decisions to the
# game: the cable behind him comes from cord.gd, the club's swing from club.gd, and what a throw
# catches, and when it winds in, from hook.gd.
const Tune := preload("res://scripts/tune.gd")
const STOUT := 11.0              # as much as the back reel can show, in metres

# The last of the cable behind him, ending at his back: [points in the world]. Set every frame.
var tail := PackedVector3Array()
# club.gd, while it swings.
var swinging: Node
var hauling := false
# 1 when he stands still enough for a whole-body pose, 0 when his legs and gun are needed.
var calm := 1.0
var still := true
var catch_r := POST              # how wide the loop closes on what it caught
var feel := {"wind": 0.06, "wave": 0.0, "latch": 0.1, "brace": 0.0}   # hook.gd's: how this throw should look
var along_way := 0.0             # how far the loop has flown, 0 to 1
var _over := Vector3.ZERO        # where the loop was when it got there
var _rolled := -1.0              # how far the whip's wave has run
var _twang := 0.0
var _skid := Vector3.ZERO
var _was_swing := false

static func on(to: Node3D, cheap: bool) -> Node3D:
	var me: Node3D = load("res://scripts/arm.gd").new()
	me.robot = to
	me.light = cheap
	me.small = true
	me.skel = to.skel
	me._build()
	me._reel.set_shader_parameter("all_of_it", STOUT / K)
	return me

# What is wound on his back. The reel shows it in proportion, whatever the throw has been tuned to.
func store() -> float:
	return STOUT * clampf((back - out) / maxf(back - CARRY, 1.0), 0.0, 1.0)

func throw_range() -> float:
	return float(Tune.v.throw_reach)

func spare() -> float:
	return maxf(0.0, total - base_out)

# The line his loop hangs along, pointing out of the fist.
func along() -> Vector3:
	return (skel.global_transform.basis * _H.basis.z).normalized()

func fist() -> Vector3:
	return skel.global_transform * _H.origin

# Where point i is when the loop is held out as a club, sagging under its weight.
func stiff(i: int) -> Vector3:
	return _hung(skel.global_transform * _H, _shape(_at(i), out))

func far(i: int) -> float:
	return clampf(1.0 - absf(2.0 * _at(i) / maxf(out, 0.01) - 1.0), 0.0, 1.0)

func pose(face: float) -> Dictionary:
	var d := super(face)
	if d.has("rig_w"):
		d.rig_w *= calm
	return d

# Straight into the club, whatever the loop was doing.
func snatch() -> void:
	_twang = 0.0
	action = ""
	_next = ""
	_auto = false
	hooked = false
	_target = null
	ring = 0.0
	clutch = 0.0
	power = 0.0
	twist = 0.0
	_spear = 0.0
	_spin = 0.0
	_loose = 0.0

func catching(what: Node3D, size: float) -> void:
	_target = what
	catch_r = size

func release() -> void:
	hauling = false
	_target = null
	bends.clear()
	if hooked and _hand().distance_to(_head) < 2.0:
		# He is right on top of it: the loop just slips off as he goes by.
		hooked = false
		_start("home")
	elif hooked:
		_start("off")
	elif action in ["whip", "fly", "bite", "hold"]:
		_start("home")
	elif action != "lie":
		cancel()

# hook.gd flies the loop: it knows what is in the way.
func fly_to(at: Vector3) -> void:
	_head = at

func bite(what: Node3D, at: Vector3) -> void:
	_target = what
	_head = at
	_spear = 0.0
	rigid = 0.0
	_over = at
	hooked = true
	_start("bite")

# The slack is out: the line cracks tight and the pull goes through his whole body.
func snap() -> void:
	_twang = 1.0
	_tight.y += 14.0
	if not _rig_v.is_empty():
		_rig_v.hand = Vector3(0.0, 0.6, -3.2)
		_rig_v.hip = Vector3(0.0, -0.8, -1.4)
		_rig_v.lean = -2.0

# Nothing caught. It bounces and slides with what speed it has left.
func land(at: Vector3, speed: Vector3) -> void:
	_target = null
	_goal = at
	_head = at
	_skid = speed
	_spear = 0.0
	rigid = 0.0
	ring_r = 0.07
	hooked = false
	_start("lie")

# Enough of it is in to throw again.
func wound() -> bool:
	return action != "draw" or out < 3.0

# 0 to 1 and back: how hard he is leaning into it at this moment.
func heave() -> float:
	return 0.55 + 0.9 * (0.5 - 0.5 * cos(_clock * 9.0))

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

func _act(dt: float) -> void:
	# Two metres of cable go out for each metre of reach.
	back = throw_range() * 2.1 + 2.0
	calm = move_toward(calm, 1.0 if still else 0.0, dt * (16.0 if action in ["whip", "fly"] else 7.0))
	if swinging:
		if not _was_swing:
			snatch()
			_was_swing = true
		is_club = true
		grip = "pair"
		rigid = 1.0
		_rig_w = 0.0
		_rig = {}
		out = move_toward(out, 2.0 * float(Tune.v.club_length) + 0.1, dt * 26.0)
		_tight = _spring(_tight, 0.35, 22.0, 0.45, dt)
		tension = clampf(_tight.x, -0.1, 1.3)
		return
	if _was_swing:
		_was_swing = false
		is_club = false
		_start("home")
	var wind: float = feel.wind
	if action == "whip":
		_rolled = -1.0
	if action == "whip" and t < wind:
		# He drops his weight back with it, then swings it through with hips, chest and arm in turn.
		if t < wind * 0.4:
			_toward(COIL, minf(9.0 / wind, 90.0), dt)
		elif t < wind * 0.74:
			_toward(OVER, minf(14.0 / wind, 90.0), dt)
		else:
			_toward(DOWN, minf(16.0 / wind, 90.0), dt)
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
	if action == "lie":
		_skid.y -= 16.0 * dt
		_head += _skid * dt
		if _head.y < RC * K:
			_head.y = RC * K
			_skid.y = absf(_skid.y) * 0.25
		_skid = _skid.move_toward(Vector3(0, _skid.y, 0), 14.0 * dt)
		_goal = _head
	super(dt)
	if action == "draw" and out > 2.6:
		# Still out from the last throw: whip it in first, as loose cable, then load.
		out = maxf(2.5, out - dt * (12.0 + out * 6.0))
		if not wound():
			_spear = 0.0
			rigid = minf(rigid, 0.2)
			twist = 0.0
			clutch = 0.0
	out = minf(out, back - 0.05)
	if action == "home" and out > 1.2:
		# Long throws wind in quicker than the lab's, so the next one is not kept waiting.
		out = maxf(CARRY, out - out * 3.2 * dt)
	elif action == "off" and t > 0.14:
		hooked = false
		_start("home")

# In the air. It leaves his fist as a stiff spear, and then the twist is out of it and it is what it is: a
# heavy loop of cable falling in an arc, dragging the rest of its length off the reel behind it.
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

# It drops over, lies there for a moment with the slack falling, and is drawn shut. Then it comes tight
# and he sets his feet against it. Nothing moves until that is done.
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

const HEAVE := {"hip": Vector3(0.06, 0.5, -0.28), "hip_turn": 0.5, "chest_turn": 0.6, "lean": -0.26, "roll": 0.03, "nod": 0.08,
	"footR": Vector3(0.32, 0.0, -0.34), "footL": Vector3(0.24, 0.0, 0.5), "hand": Vector3(0.18, -0.3, 0.3), "elbow": Vector3(1.0, -0.2, -0.9),
	"club": Vector2(0.0, -0.12), "gunarm": Vector2(-0.3, 0.25), "gun": Vector2(-0.2, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}

func _line(dt: float) -> void:
	if not swinging:
		whippy = 0.2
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
		return
	if p.size() != N:
		p.resize(N)
		v.resize(N)
		for i in N:
			p[i] = stiff(i)
	was = p.duplicate()
	whippy = 0.08 # club.gd already has the far end come along late
	_hangs(skel.global_transform * _H, dt)
	p = swinging.lay(self, dt)
	for i in N:
		v[i] = (p[i] - was[i]) / maxf(dt, 0.001)

# The whip of his arm: one big roll of cable that runs from his fist to the loop, up and over and out to
# the side, with its back swing behind it. The cable itself does the rest.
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

# Cable this thick cannot fold into a zigzag: each bit pulls its neighbours smooth.
func _heavy() -> void:
	for k in 3:
		var even := p.duplicate()
		for i in range(3, N - 3):
			if i < N / 2 - MID - 1 or i > N / 2 + MID:
				p[i] = even[i].lerp((even[i - 1] + even[i + 1]) * 0.5, 0.45)

# Its shape: sideways and up, at a share u of the way along, when the roll has got to `at`.
static func _roll(u: float, at: float) -> Vector2:
	var q := (u - at * 0.95) / 0.17
	var hump := exp(-q * q)
	var ends := smoothstep(0.0, 0.15, u) * smoothstep(1.02, 0.85, u) * smoothstep(0.0, 0.2, at)
	return Vector2(-2.0 * q * hump * 0.75, hump * 0.9 - 0.35 * exp(-(q + 1.9) * (q + 1.9))) * ends

# Plucked: it has just come tight, and it hums.
func _shiver(dt: float) -> void:
	_twang = maxf(0.0, _twang - dt * 2.6)
	var x := (_head - p[0]).cross(Vector3.UP).normalized()
	for i in range(3, N - 3):
		var u := 1.0 - absf(2.0 * i / (N - 1) - 1.0)
		p[i] += (x * 0.7 + Vector3.UP * 0.7) * sin(_clock * 75.0) * sin(u * PI * 2.0) * 0.07 * _twang * _twang

# Still stiff, just out of his fist: the whip of his arm runs out along it.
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

# The cable behind him is cord.gd's. Only its last few centimetres are drawn here, into the clamp.
func _to_base(_dt: float) -> void:
	var from := skel.global_transform * (_D * CLAMP)
	_bp.resize(NB)
	var line := tail if tail.size() > 1 else PackedVector3Array([from + Vector3.DOWN * 0.3, from])
	var gap := from - line[line.size() - 1]
	var last := line.size() - 1
	for i in NB:
		var at := float(last) * i / (NB - 1)
		var k := mini(int(at), last - 1)
		_bp[i] = line[k].cubic_interpolate(line[k + 1], line[maxi(k - 1, 0)], line[mini(k + 2, last)], at - k) + gap * (float(i) / (NB - 1))

func clamp_at() -> Vector3:
	return skel.global_transform * (_D * CLAMP) if _ready_ else robot.winch().origin

# However busy the arm was, a throw that has been let go always goes.
func let_go(point: Vector3, what: Node3D = null) -> void:
	if action != "draw":
		snatch()
		_start("draw")
	super(point, what)
