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
var feel := {"wind": 0.06, "wave": 0.0, "arc": 0.0}   # hook.gd's: how this throw should look
var along_way := 0.0             # how far the loop has flown, 0 to 1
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

# Where point i is when the loop is held out stiff.
func stiff(i: int) -> Vector3:
	return skel.global_transform * _H * _shape(_at(i), out)

func far(i: int) -> float:
	return clampf(1.0 - absf(2.0 * _at(i) / maxf(out, 0.01) - 1.0), 0.0, 1.0)

func pose(face: float) -> Dictionary:
	var d := super(face)
	if d.has("rig_w"):
		d.rig_w *= calm
	return d

# Straight into the club, whatever the loop was doing.
func snatch() -> void:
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
	ring_r = 0.07
	hooked = true
	_start("bite")

# The slack is out: the line cracks tight and the pull goes through his whole body.
func snap() -> void:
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

const COIL := {"hip": Vector3(0.14, 0.5, -0.3), "hip_turn": 0.95, "chest_turn": 1.3, "lean": 0.02, "roll": 0.12, "nod": -0.05,
	"footR": Vector3(0.34, 0.0, -0.38), "footL": Vector3(0.16, 0.0, 0.46), "hand": Vector3(0.44, 0.34, -0.46), "elbow": Vector3(1.0, 0.1, -0.8),
	"club": Vector2(0.0, -0.1), "gunarm": Vector2(-0.8, 0.2), "gun": Vector2(-0.3, 0.1), "spin": 0.0, "adv": 0.0, "lift": 0.0}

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
	if action == "whip" and t < wind:
		# He drops his weight back with it, then swings it through with hips, chest and arm in turn.
		if t < wind * 0.5:
			_toward(COIL, 24.0, dt)
		else:
			_toward(WHIP, 30.0, dt)
		grip = "pair"
		_spear = 1.0
		_tight = _spring(_tight, 1.1, 22.0, 0.45, dt)
		tension = clampf(_tight.x, -0.1, 1.3)
		return
	if action == "haul" or action == "bite" and hauling and t > 0.07:
		action = "hold"
	if action == "hold":
		# The game moves him, or it. The loop only has to fit.
		var beat := 0.5 - 0.5 * cos(_clock * 9.0)
		var b := BRACE.duplicate()
		b.hand = BRACE.hand + Vector3(0.02, 0.03, -0.14) * beat
		b.lean = -0.1 - 0.1 * beat
		_toward(b if hauling else SHOW, 9.0, dt)
		grip = "pair"
		clutch = 0.0
		ring_r = move_toward(ring_r, catch_r, dt * 0.9)
		_head = _post()
		out = move_toward(out, clampf(_need() * (0.985 if hauling else 1.04), 0.4, back - 0.1), dt * (70.0 if hauling or out > _need() * 1.1 else 8.0))
		_tight = _spring(_tight, 0.75 + 0.25 * beat if hauling else 0.3, 22.0, 0.45, dt)
		tension = clampf(_tight.x, -0.1, 1.3)
		return
	if action == "fly":
		# Held off from ending by itself: bite() or land() does that.
		_head_v = Vector3.ZERO
		t = minf(t, _fly * 0.5) if t < 1.0 else t
	elif action == "lie":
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
	if action == "bite" and hauling:
		_head = _post()
	out = minf(out, back - 0.05)
	if action == "home" and out > 1.2:
		# Long throws wind in quicker than the lab's, so the next one is not kept waiting.
		out = maxf(CARRY, out - out * 3.2 * dt)
	elif action == "off" and t > 0.14:
		hooked = false
		_start("home")

func _line(dt: float) -> void:
	if not swinging:
		super(dt)
		if action == "fly" and dt > 0.0:
			_live(dt)
		return
	if p.size() != N:
		p.resize(N)
		v.resize(N)
		for i in N:
			p[i] = stiff(i)
	was = p.duplicate()
	p = swinging.lay(self, dt)
	for i in N:
		v[i] = (p[i] - was[i]) / maxf(dt, 0.001)

# In the air it is a cable, not a pole: what has left his fist still hangs on the arc the loop flew, a
# wave from the swing runs out along it, and the two strands spring apart as it comes down.
func _live(_dt: float) -> void:
	var line := _head - p[0]
	var far := line.length()
	if far < 0.6:
		return
	var z := line / far
	var x := z.cross(Vector3.UP).normalized()
	var up := x.cross(z)
	var full := smoothstep(0.6, 2.5, far)
	var bow := float(feel.arc) * 0.055 * far * full
	var wave := float(feel.wave) * full * (1.0 - 0.6 * along_way)
	var open := 0.26 * smoothstep(0.45, 0.95, along_way) * minf(1.0, float(feel.arc) + 0.35)
	# Each strand opens to the side it is already on.
	var side := 1.0 if (skel.global_transform.basis * _H.basis.x).dot(x) < 0.0 else -1.0
	for i in range(2, N - 2):
		var u := clampf((p[i] - p[0]).dot(z) / far, 0.0, 1.0)
		var body := sin(PI * u)
		p[i] += up * bow * 4.0 * u * (1.0 - u) + (x * 0.8 + up * 0.6) * wave * body * sin(u * 9.0 - t * 30.0)
		var near := clampf((far * (1.0 - u)) / 0.8, 0.0, 1.0)
		p[i] += x * (1.0 if i < N / 2 else -1.0) * open * sin(PI * near) * side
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
