extends RefCounted
# Everything done with the working end of the cable: throwing, the lasso, catching, the club.
const Rope := preload("res://rope.gd")
const Club := preload("res://club.gd")
const CLUB_CABLE := 4.0 # cable tied up in the half loop

enum {CAST, SWING, FLICK, SIDEARM, LOB, BOLAS}
const STYLES := ["CAST", "SWING", "FLICK", "SIDEARM", "LOB", "BOLAS"]
const HINTS := [
	"Aim, then let go. The arm winds up and casts it.",
	"Hold to whirl it. Let go as the head swings toward your aim.",
	"The hand follows your drag. Whip it and let go. No aim help.",
	"Curves in from the side. Flick across as you let go to pick the side. Wraps posts.",
	"High and slow, over walls, and drops on what you aim at.",
	"Three weights spin and wrap a dummy up (hook tool).",
]
# name, gravity, drag, bend, friction, head weight
const FEELS := [
	["HEAVY CABLE", 24.0, 1.4, 0.8, 0.5, 0.05],
	["ROPE", 17.0, 0.7, 0.35, 0.3, 0.07],
	["SPRINGY WIRE", 12.0, 0.25, 0.95, 0.12, 0.06],
	["FLOATY", 7.0, 1.8, 0.25, 0.2, 0.14],
]

var game: Node
var rope := Rope.new()
var club := Club.new()
var club_side := 1.0 # which side the next swing starts from
var _slammed := false
var style := 0
var feel := 1
# stowed, held, cast, flying, loose, stuck, grab, strike, slam, sling, loop
var state := "stowed"
var clock := 0.0
var length := 0.0 # cable paid out from the hand
var hand := Vector3.ZERO
var grip := {}
var aim := Vector2.ZERO # where this throw is going
var aim_y := 0.1
var steer := 0.0
var spin := 0.0
var spin_speed := 0.0
var flick := Vector2.ZERO # how fast the drag is moving, metres a second
var _drag_was := Vector2.ZERO
var _grab_v := Vector2.ZERO
var swing_hit: Array = []
# The slingshot throw: two strands with a half circle of cable at the far end.
const LOOP_R := 1.2
const LOOP_N := 41 # points: strand, bend, strand
const BEND_FROM := 14
const BEND_TO := 26
var looped := false
var _throw_from := Vector2.ZERO
var _throw_y := 1.0
var held_for := 0.0 # how long the button was down before letting go
var curve := Vector3.ZERO # sideways pull while a sidearm throw is in the air
var curve_time := 0.0
var curve_side := 1.0
var snare := false

func pick_style(i: int) -> void:
	style = i
	stow()
	game.hud.say(STYLES[i] + ": " + HINTS[i], 3.0)

func pick_feel(i: int) -> void:
	feel = i
	_apply_feel()
	game.hud.say("Feel: " + FEELS[i][0], 1.5)

func _apply_feel() -> void:
	var f: Array = FEELS[feel]
	rope.gravity = f[1]
	rope.drag = f[2]
	rope.bend = f[3]
	rope.grip = f[4]

func stow() -> void:
	looped = false
	state = "stowed"
	grip = {}
	length = 0.0

func lasso() -> bool:
	return game.tool == 1

func _new_rope() -> void:
	_apply_feel()
	rope.steps = int(game.tune.steps[1])
	var n := int(game.tune.points[1])
	var bolas := style == BOLAS and not lasso()
	rope.lay(hand, n, 20 if lasso() else 0, FEELS[feel][5], 3 if bolas else 0)
	rope.ring_r = 0.35
	rope.shape = 0.08

func press() -> void:
	if state == "stuck":
		# A light catch can be grabbed and swung. Anything else is let go.
		if grip.kind == "dummy":
			state = "grab"
			clock = 0.0
			_grab_v = Vector2.ZERO
		else:
			stow()
		return
	if state == "loose":
		stow()
		return
	if state != "stowed":
		return
	state = "held"
	clock = 0.0
	if game.tool == 2:
		return
	spin = game.face.angle() + PI
	spin_speed = 5.0
	_drag_was = Vector2.ZERO
	flick = Vector2.ZERO
	length = 1.4
	hand = _pose(0.0)
	_new_rope()
	rope.seg = length / (rope.count - 1)

func release() -> void:
	if state == "grab":
		var d: Dictionary = grip.d
		if clock < 0.22 and _grab_v.length() < 3.0:
			stow()
		elif _grab_v.length() > 6.0:
			d.push = (_grab_v * 1.8).limit_length(24.0)
			d.stun = 1.8
			game.sfx.play("throw", -6.0, 0.8)
			game.hud.say("FLUNG", 0.8)
			stow()
		else:
			state = "stuck"
		return
	if state != "held":
		return
	held_for = clock
	if game.tool == 2:
		snare = game.reel
		state = "strike" if clock < 0.3 else "slam"
		clock = 0.0
		swing_hit = []
		_slammed = false
		club_side = -club_side
		game.sfx.play("whoosh", -3.0, 0.55 if state == "slam" else 0.75)
		return
	if style == SIDEARM:
		var across: float = (game.aim_point - game.pos).normalized().cross(flick)
		if absf(across) > 2.0:
			curve_side = -signf(across)
	if style in [CAST, SIDEARM, LOB, BOLAS]:
		_choose_target()
		state = "cast"
		clock = 0.0
	else:
		_launch()

# Where the throw is meant to go, snapped to something near it.
func _choose_target() -> void:
	var reach: float = game.tune.reach[1]
	aim = game.pos + (game.aim_point - game.pos).limit_length(reach)
	aim_y = 0.15
	var best: float = game.tune.assist[1]
	for c in game.targets():
		var off: float = c.p.distance_to(aim)
		if off < best and c.p.distance_to(game.pos) <= reach + 0.5:
			best = off
			aim = c.p
			aim_y = c.y

func _launch() -> void:
	var reach: float = game.tune.reach[1]
	var head := rope.ring_centre() if lasso() else rope.p[rope.head()]
	var v := Vector3.ZERO
	steer = 0.0
	curve = Vector3.ZERO
	if style == SIDEARM:
		# Leave wide of the target and be pulled back round onto it.
		var to := aim - Vector2(head.x, head.z)
		var time := clampf(to.length() / 11.0, 0.45, 0.8)
		var out := to.rotated(1.0 * curve_side) / time * 1.15
		var pull := (to - out * time) * 2.0 / (time * time)
		v = Vector3(out.x, (aim_y - head.y) / time + 0.5 * rope.gravity * time, out.y)
		curve = Vector3(pull.x, 0, pull.y)
		curve_time = time
	elif style == LOB:
		var to := aim - Vector2(head.x, head.z)
		var time := clampf(0.65 + to.length() * 0.03, 0.65, 0.95)
		var boost := 1.0 + rope.drag * time * 0.4
		v = Vector3(to.x / time * boost, (aim_y + 0.3 - head.y) / time + 0.5 * rope.gravity * time, to.y / time * boost)
		steer = 4.0
	elif style == CAST or style == BOLAS:
		var to := aim - Vector2(head.x, head.z)
		var time := clampf(to.length() / 15.0, 0.25, 0.6)
		if lasso():
			time += 0.12
		var boost := 1.0 + rope.drag * time * 0.5
		v = Vector3(to.x / time, (aim_y - head.y) / time + 0.5 * rope.gravity * time, to.y / time) * boost
		steer = 7.0
	elif style == SWING:
		_choose_target()
		var want: Vector2 = (aim - game.pos).normalized()
		var going := Vector2(-sin(spin), cos(spin))
		var off := absf(want.angle_to(going))
		var power := clampf(spin_speed / 17.0, 0.45, 1.0)
		var dir := want
		if off < 0.6:
			game.hud.say("PERFECT", 0.8)
			steer = 5.0
		else:
			# Badly timed: it leaves partly the way it was already going.
			dir = want.slerp(going, 0.45).normalized()
			power *= 0.8
			game.hud.say("EARLY" if want.angle_to(going) < 0.0 else "LATE", 0.8)
			steer = 1.0
		var speed := 8.0 + 13.0 * power
		v = Vector3(dir.x * speed, 3.5, dir.y * speed)
		if steer < 2.0:
			aim = game.pos + dir * reach * power
	else:
		var speed := flick.length()
		if speed < 2.0:
			# No whip in it: it just drops.
			v = rope.velocity(rope.head())
		else:
			var dir := flick / speed
			var go := clampf(speed * 1.3, 7.0, 26.0)
			v = Vector3(dir.x * go, 4.0, dir.y * go)
		aim = game.pos + Vector2(v.x, v.z).normalized() * reach
		aim_y = 0.15
	if lasso():
		rope.ring_r = clampf(0.5 + held_for * 0.6, 0.6, 1.35)
		rope.shape = 0.12
		for i in rope.ring:
			var j := rope.count + i
			var out := rope.p[j] - head
			# Keep some of the spin, so the loop turns in the air.
			rope.push(j, v + Vector3(-out.z, 0, out.x) * 5.0)
	else:
		rope.push(rope.head(), v)
		for i in rope.balls:
			var j := rope.count + i
			var out := rope.p[j] - rope.p[rope.head()]
			rope.push(j, v + Vector3(-out.z, 0, out.x) * 14.0)
	for i in range(1, rope.count):
		var k := float(i) / (rope.count - 1)
		rope.push(i, v * k)
	state = "flying"
	clock = 0.0
	game.sfx.play("throw", -5.0, 1.2 if lasso() else 1.0)

# Where the hand is. The arm follows this, so it is most of the animation.
func _pose(delta: float) -> Vector3:
	var face: Vector2 = game.face
	var side := Vector2(-face.y, face.x)
	var at: Vector2 = game.pos + side * 0.55
	var y := 0.95
	if game.tool == 2 and state in ["held", "strike", "slam", "stowed"]:
		var reach := 0.0
		if state == "held":
			y = lerpf(0.95, 2.0, clampf((clock - 0.12) / 0.4, 0.0, 1.0))
		elif state == "slam":
			var k := clampf(clock / 0.18, 0.0, 1.0)
			y = lerpf(2.1, 0.8, k)
			reach = 0.6 * k
		elif state == "strike":
			y = 1.1
		at += face * reach
		return Vector3(at.x, y, at.y)
	match state:
		"sling":
			# Drawn back like the band of a slingshot.
			var k: float = game.hud.sling_wants() / float(game.tune.reach[1])
			at += -face * (0.2 + 0.6 * k) + side * 0.1
			y = 1.2 + 0.5 * k
		"loop":
			var k := clampf(clock / 0.18, 0.0, 1.0)
			at = game.pos + side * lerpf(0.55, 0.35, k) + face * lerpf(-0.6, 0.9, k)
			y = lerpf(1.8, 1.1, k)
		"held":
			if game.tool != 2 and style == SIDEARM:
				# Arm out wide to the side it will curve from.
				var k := minf(1.0, clock / 0.25)
				at += side * curve_side * 0.8 * k - face * 0.2 * k - side * 0.55 * (1.0 - curve_side) * k
				y = 1.15
			elif game.tool != 2 and style == BOLAS:
				spin += delta * 13.0
				at = game.pos + side * 0.2 + Vector2.from_angle(spin) * 0.3
				y = 2.15
			elif game.tool != 2 and (style == CAST or style == LOB):
				# Wind up: back and high.
				var k := minf(1.0, clock / 0.25)
				at += -face * 0.55 * k + side * 0.15 * k
				y = lerpf(0.95, 1.85, k)
			elif style == SWING:
				spin_speed = move_toward(spin_speed, 17.0, delta * 10.0)
				var before := int(spin / TAU)
				spin += spin_speed * delta
				if int(spin / TAU) != before:
					game.sfx.play("whoosh", -14.0, 0.5 + spin_speed / 14.0)
				at = game.pos + side * 0.2 + Vector2.from_angle(spin) * 0.28
				y = 2.05
			else:
				var pull: Vector2 = game.hud.drag_now().limit_length(1.6)
				at = game.pos + pull
				y = 1.6
		"cast":
			var k := clampf(clock / 0.13, 0.0, 1.0)
			var dir: Vector2 = (aim - game.pos).normalized()
			at = game.pos + side * 0.45 * (1.0 - k) + dir * lerpf(-0.6, 1.0, k * k)
			y = 1.85 + sin(k * PI) * 0.45 - k * 0.5
		"flying":
			var dir: Vector2 = (aim - game.pos).normalized()
			var k := clampf(clock / 0.3, 0.0, 1.0)
			at = game.pos + side * 0.4 * k + dir * lerpf(1.0, 0.6, k)
			y = lerpf(1.6, 1.05, k)
		"grab", "stuck":
			if grip.has("p"):
				at = game.pos + (grip.p - game.pos).normalized() * 0.6
				y = 1.1
	return Vector3(at.x, y, at.y)

func process(delta: float) -> void:
	clock += delta
	var drag_now: Vector2 = game.hud.drag_now()
	if delta > 0.0:
		flick = flick.lerp((drag_now - _drag_was) / delta, minf(1.0, delta * 14.0))
	_drag_was = drag_now
	if state == "sling":
		aim = game.hud.sling_spot()
	hand = _pose(delta)
	if game.tool == 2:
		_club(delta)
		return
	if state == "stowed":
		return
	match state:
		"sling":
			_bight(delta)
		"loop":
			_loop_fly(delta)
		"held":
			_held(delta)
		"cast":
			_held(delta)
			if clock >= 0.09:
				_launch()
		"flying":
			_flying(delta)
		"loose":
			_loose(delta)
		"stuck", "grab":
			_hold(delta)

func _step(delta: float) -> void:
	# A flying loop passes over the dummy it was thrown at, so it can drop round it.
	var over: Variant = grip.get("d")
	if lasso() and state == "flying":
		for d in game.dummies:
			if d.p.distance_to(aim) < 1.0:
				over = d
	rope.step(delta, hand, game.boxes(), game.rounds(over))

func _held(delta: float) -> void:
	if state == "held":
		if lasso():
			length = 1.5
			rope.ring_r = clampf(0.4 + clock * 0.7, 0.4, 1.2)
		elif style == FLICK:
			length = minf(3.2, 1.4 + clock * 3.0)
		else:
			length = 1.3
	rope.seg = length / (rope.count - 1)
	if rope.balls and not lasso():
		# The weights fan out and circle under the hand.
		var knot := rope.head()
		rope.lead(knot, hand + Vector3(cos(spin), -0.15, sin(spin)) * 0.5, minf(1.0, delta * 14.0), delta)
		for i in rope.balls:
			var a := spin * 1.3 + i * TAU / rope.balls
			var j := rope.count + i
			rope.lead(j, rope.p[knot] + Vector3(cos(a), 0, sin(a)) * rope.TAIL_LENGTH, minf(1.0, delta * 20.0), delta)
	if lasso() and style != FLICK:
		# Whirl the loop flat overhead. Each point only leans toward its place, so it lags and flexes.
		spin += delta * (0.0 if style == SWING else 10.0)
		var c := hand + Vector3(cos(spin), 0, sin(spin)) * 0.7 + Vector3(0, 0.35, 0)
		for i in rope.ring:
			var j := rope.count + i
			var a := i * TAU / rope.ring + spin + PI
			var want := c + Vector3(cos(a), 0, sin(a)) * rope.ring_r
			rope.lead(j, want, minf(1.0, delta * 16.0), delta)
	elif style == SWING and not lasso():
		# Help the head keep up with the hand.
		var tip := rope.head()
		var out := Vector3(cos(spin), 0, sin(spin))
		var want := hand + out * length * 0.95
		rope.lead(tip, want, minf(1.0, delta * 12.0), delta)
	_step(delta)

func _flying(delta: float) -> void:
	var reach: float = game.tune.reach[1]
	var head := rope.ring_centre() if lasso() else rope.p[rope.head()]
	# Pay cable out of the coil as the head pulls it.
	var need := Vector2(head.x - hand.x, head.z - hand.z).length()
	if lasso():
		need -= rope.ring_r
	var was := length
	length = clampf(maxf(length, need * 1.1 + 0.4), 1.0, reach)
	if length >= reach and was < reach:
		game.sfx.play("twang", -8.0)
		game.shake = maxf(game.shake, 0.15)
	rope.seg = length / (rope.count - 1)
	# A nudge toward what you aimed at.
	var to := Vector3(aim.x, aim_y, aim.y) - head
	var flat := Vector2(to.x, to.z)
	if steer > 0.0 and clock < 0.7 and flat.length() > 0.4:
		var first := rope.count if lasso() else rope.head()
		var last := rope.count + rope.ring if lasso() else rope.head() + 1
		for j in range(first, last):
			var v := rope.velocity(j)
			var pace := Vector2(v.x, v.z).length()
			var want := flat.normalized() * maxf(pace, 7.0)
			var bent := Vector2(v.x, v.z).lerp(want, minf(1.0, steer * delta))
			rope.push(j, Vector3(bent.x, v.y, bent.y))
	if curve != Vector3.ZERO and clock < curve_time:
		var first := rope.count if lasso() else rope.head()
		var after := rope.count + rope.ring if lasso() else rope.head() + 1 + rope.balls
		for j in range(first, after):
			rope.push(j, rope.velocity(j) + curve * delta)
	_step(delta)
	head = rope.ring_centre() if lasso() else rope.p[rope.head()]
	if lasso():
		_try_loop(head)
	else:
		_try_hook(head)
		if state == "flying":
			_try_wrap()
	if state != "flying":
		return
	var slow := rope.velocity(rope.count if lasso() else rope.head()).length() < 2.0
	if (head.y < 0.3 and clock > 0.25) or (slow and clock > 0.4) or clock > 1.6:
		state = "loose"
		rope.shape = 0.0
		game.sfx.play("thud", -14.0, 1.4)

func _try_hook(head: Vector3) -> void:
	for c in game.targets():
		# Any of the bolas weights can make the catch.
		for i in rope.balls:
			var b: Vector3 = rope.p[rope.count + i]
			if c.kind == "dummy" and Vector2(b.x, b.z).distance_to(c.p) < c.r + 0.35 and b.y < 2.2:
				_bite(c)
				return
		var near: bool = Vector2(head.x, head.z).distance_to(c.p) < c.r + 0.3
		if near and head.y < c.y + 1.0:
			_bite(c)
			return

# The loop has to come down round the thing.
func _try_loop(centre: Vector3) -> void:
	if clock < 0.12:
		return
	var at := Vector2(centre.x, centre.z)
	var best := {}
	var near := rope.ring_r * 0.95
	for c in game.targets():
		if at.distance_to(c.p) < near and centre.y < c.y + 1.1:
			near = at.distance_to(c.p)
			best = c
	if not best.is_empty():
		_bite(best)

# The line whipped round a post or a dummy, and holds.
func _try_wrap() -> void:
	if clock < 0.15:
		return
	var around: Array = game.targets()
	for post in game.posts:
		around.append({"kind": "ring", "p": post.p, "y": 1.2, "r": 0.4})
	for c in around:
		if c.kind == "ring" and c.y > 1.5:
			continue
		if absf(rope.winding(c.p, c.r)) > 2.6:
			_bite(c)
			game.hud.say("WRAPPED", 0.8)
			return

# ---------------- the slingshot loop ----------------

func sling_start() -> bool:
	if state != "stowed":
		stow()
	_apply_feel()
	rope.steps = int(game.tune.steps[1])
	state = "sling"
	looped = true
	clock = 0.0
	length = 0.8
	hand = _pose(0.0)
	rope.lay(hand, LOOP_N, 0, 1.0)
	rope.w[LOOP_N - 1] = 0.0
	return true

func sling_throw(spot: Vector2) -> void:
	if state != "sling":
		return
	aim = spot
	_throw_from = Vector2(hand.x, hand.z)
	_throw_y = hand.y
	state = "loop"
	clock = 0.0
	for i in range(BEND_FROM, BEND_TO + 1):
		rope.w[i] = 0.0
	game.sfx.play("throw", -5.0, 0.9)

# The other end of the loop comes back to the robot, just beside the hand.
func _second_hand() -> Vector3:
	var side := Vector2(-game.face.y, game.face.x) * 0.22
	return hand + Vector3(side.x, -0.05, side.y)

# Put the far bend round `centre`: a half circle bulging away along `dir`.
func _bend(centre: Vector3, dir: Vector2, radius: float, t: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	var walls: Array = game.boxes()
	for i in range(BEND_FROM, BEND_TO + 1):
		var th := lerpf(-PI / 2.0, PI / 2.0, float(i - BEND_FROM) / (BEND_TO - BEND_FROM))
		var off := (dir * cos(th) + side * sin(th)) * radius
		var want := centre + Vector3(off.x, 0, off.y)
		# Drape over a wall or crate instead of disappearing inside it.
		for box in walls:
			if box[0].has_point(Vector2(want.x, want.z)):
				want.y = maxf(want.y, box[1] + 0.07)
		rope.p[i] = rope.p[i].lerp(want, t)
		rope.q[i] = rope.p[i]

func _loop_step(delta: float, strand: float) -> void:
	rope.seg = strand / BEND_FROM
	rope.p[LOOP_N - 1] = _second_hand()
	rope.q[LOOP_N - 1] = rope.p[LOOP_N - 1]
	rope.step(delta, hand, game.boxes(), game.rounds(grip.get("d")))

# While aiming, a small bight hangs from the hand.
func _bight(delta: float) -> void:
	var face: Vector2 = game.face
	_bend(hand + Vector3(face.x * 0.25, -0.5, face.y * 0.25), face, 0.3, minf(1.0, delta * 14.0))
	for i in range(BEND_FROM, BEND_TO + 1):
		rope.w[i] = 0.0
	_loop_step(delta, 0.75)

func _loop_fly(delta: float) -> void:
	var far := _throw_from.distance_to(aim)
	var u := clampf(clock / clampf(far / 13.0, 0.3, 0.65), 0.0, 1.0)
	# Facing the way the target on the floor was drawn.
	var dir: Vector2 = (aim - game.pos).normalized()
	var at := _throw_from.lerp(aim, u)
	var y := lerpf(_throw_y, 0.15, u) + sin(u * PI) * far * 0.18
	_bend(Vector3(at.x, y, at.y), dir, LOOP_R * minf(1.0, 0.25 + u * 1.2), 1.0)
	# The far tip of the bend is what has to arrive, so the strands stop short of it.
	var root := rope.p[BEND_FROM]
	var line := maxf(0.9, Vector2(root.x - hand.x, root.z - hand.z).length() * 1.06)
	length = maxf(1.0, _throw_from.distance_to(at))
	_loop_step(delta, line)
	if u < 1.0:
		return
	var best := {}
	var near := LOOP_R
	for c in game.targets():
		var off: float = c.p.distance_to(aim) - c.r * 0.5
		if off < near:
			near = off
			best = c
	if not best.is_empty():
		_bite(best)
		return
	# A miss: the bend lies where it landed until you reel it in or throw again.
	state = "loose"
	game.sfx.play("thud", -12.0, 1.3)

# The bend draws tight round the far side of what it caught.
func _cinch(delta: float) -> void:
	var away: Vector2 = (grip.p - game.pos).normalized()
	var radius: float = lerpf(LOOP_R, grip.r + 0.12, minf(1.0, clock / 0.22))
	var y := minf(grip.y, 0.95)
	_bend(Vector3(grip.p.x, y, grip.p.y), away, radius, minf(1.0, 0.25 + clock * 4.0))
	for i in range(BEND_FROM, BEND_TO + 1):
		rope.w[i] = 0.0
	_loop_step(delta, maxf(length, game.pos.distance_to(grip.p)))

# A loop lying on the floor. Reeling drags the bend back to you.
func _lie(delta: float) -> void:
	var mid := rope.p[(BEND_FROM + BEND_TO) / 2]
	if game.reel:
		var way := Vector3(hand.x - mid.x, 0, hand.z - mid.z)
		var move := way.limit_length(11.0 * delta)
		for i in range(BEND_FROM, BEND_TO + 1):
			rope.p[i] += move
			rope.q[i] = rope.p[i]
		if way.length() < 1.4:
			stow()
			game.reel_spent = true
			return
	var root := rope.p[BEND_FROM]
	var line := maxf(0.9, Vector2(root.x - hand.x, root.z - hand.z).length() * 1.06)
	length = maxf(1.0, game.pos.distance_to(Vector2(mid.x, mid.z)))
	if length > float(game.tune.reach[1]) + 2.0:
		stow()
		return
	_loop_step(delta, line)

func _loose(delta: float) -> void:
	if looped:
		_lie(delta)
		return
	if game.reel:
		length -= 11.0 * delta
		if length < 1.2:
			stow()
			game.reel_spent = true
			return
	rope.seg = length / (rope.count - 1)
	_step(delta)
	if not lasso() and rope.velocity(rope.head()).length() > 4.0:
		_try_hook(rope.p[rope.head()])

func _bite(c: Dictionary) -> void:
	if rope.balls and c.kind == "dummy":
		# The bolas lets go of the line and winds round its catch.
		var d: Dictionary = c.d
		game.tie(d)
		stow()
		return
	grip = c.duplicate()
	if grip.kind == "dummy" and grip.d.heavy:
		grip.kind = "heavy"
	state = "stuck"
	clock = 0.0
	length = clampf(game.pos.distance_to(c.p) + 0.5, 1.2, float(game.tune.reach[1]) + 0.5)
	game.sfx.play("clank", -6.0, 0.9 if lasso() else 1.1)
	game.sfx.play("thud", -8.0)
	game.burst(Vector3(c.p.x, c.y, c.p.y))
	game.shake = maxf(game.shake, 0.25)
	if grip.has("d"):
		var d: Dictionary = grip.d
		d.stun = maxf(d.stun, 0.6)
		d.push = (d.p - game.pos).normalized() * (1.0 if d.heavy else 4.0)

func _hold(delta: float) -> void:
	if grip.has("d"):
		grip.p = grip.d.p
	elif grip.kind == "block":
		grip.p = game.block.p
	var pos: Vector2 = game.pos
	var far := pos.distance_to(grip.p)
	if state == "grab":
		# Swing it round you: it chases your drag and keeps its speed.
		var d: Dictionary = grip.d
		var pull: Vector2 = game.hud.drag_now()
		var spot: Vector2 = pos + (pull.normalized() if pull.length() > 0.2 else (d.p - pos).normalized()) * minf(length, 4.0)
		_grab_v += (spot - d.p) * 40.0 * delta
		_grab_v *= exp(-2.5 * delta)
		var next: Vector2 = game.resolve(d.p + _grab_v * delta, d.r, true)
		if delta > 0.0:
			_grab_v = (next - d.p) / delta
		d.p = next
		d.stun = maxf(d.stun, 0.1)
		game.knock(d, _grab_v)
		grip.p = d.p
		far = pos.distance_to(d.p)
	elif grip.kind == "dummy":
		var d: Dictionary = grip.d
		if game.reel:
			length = maxf(1.2, length - 7.0 * delta)
		# It cannot get further from you than the line.
		if far > length:
			d.p = game.resolve(d.p.move_toward(pos, far - length), d.r, true)
		d.stun = maxf(d.stun, 0.1)
		if game.reel and far < 1.4:
			d.stun = 2.0
			stow()
			game.reel_spent = true
			return
	elif grip.kind == "block":
		if game.reel and far > 1.9:
			game.move_block((pos - game.block.p).normalized() * 3.0 * delta)
		length = maxf(1.2, pos.distance_to(game.block.p))
	else:
		# Rings, posts and the heavy dummy do not budge: they hold you.
		if far > length and not game.reel:
			game.pos = game.resolve(pos.move_toward(grip.p, far - length), 0.4, true)
			game.cable.follow(game.pos)
	if far > float(game.tune.reach[1]) + 2.0:
		stow()
		return
	if game.tool == 2:
		return
	if looped:
		_cinch(delta)
		return
	var at := Vector3(grip.p.x, grip.y, grip.p.y)
	if lasso():
		# Cinch: the loop closes round it over a fifth of a second.
		var k := minf(1.0, clock / 0.22)
		rope.ring_r = lerpf(rope.ring_r, grip.r + 0.08, k)
		rope.shape = 0.0
		var away := Vector2(pos - grip.p).angle()
		for i in rope.ring:
			var j := rope.count + i
			var a := away + i * TAU / rope.ring
			var want: Vector3 = Vector3(grip.p.x, minf(grip.y, 0.95), grip.p.y) + Vector3(cos(a), 0, sin(a)) * rope.ring_r
			rope.p[j] = rope.p[j].lerp(want, minf(1.0, 0.15 + k))
			rope.q[j] = rope.p[j]
			rope.w[j] = 0.0
	else:
		var tip := rope.head()
		rope.p[tip] = rope.p[tip].lerp(at, minf(1.0, delta * 25.0))
		rope.q[tip] = rope.p[tip]
		rope.w[tip] = 0.0
	# A little slack sags; reeling or pulling makes it go straight.
	var line: float = maxf(length, hand.distance_to(at) - (rope.ring_r if lasso() else 0.0))
	rope.seg = line / (rope.count - 1)
	_step(delta)

# Which way the half loop should point right now.
func _club_dir() -> Vector3:
	var face: Vector2 = game.face
	var yaw := 1.15 * club_side # held out to one side, ready
	var pitch := 0.12
	match state:
		"held":
			# Keep holding and it comes up over your head.
			var k := clampf((clock - 0.12) / 0.4, 0.0, 1.0)
			yaw = lerpf(1.5 * club_side, 1.9 * club_side, k)
			pitch = lerpf(0.15, 0.9, k)
		"strike":
			# The side it started from was swapped when you let go.
			var k := clampf((clock - 0.07) / 0.2, 0.0, 1.0)
			yaw = lerpf(-2.2, 2.2, k * k * (3.0 - 2.0 * k)) * club_side
			pitch = 0.0
		"slam":
			var k := clampf(clock / 0.18, 0.0, 1.0)
			yaw = 0.0
			pitch = lerpf(2.5, -0.55, k * k)
	var f := face.rotated(yaw)
	return Vector3(f.x * cos(pitch), sin(pitch), f.y * cos(pitch))

func _club(delta: float) -> void:
	if state == "stuck" or state == "grab":
		_hold(delta)
		return
	length = CLUB_CABLE
	if club.p.size() == 0 or club.p[0].distance_to(hand) > 4.0:
		club.lay(hand, _club_dir())
	club.step(delta, hand, _club_dir())
	if state != "strike" and state != "slam":
		return
	# Whatever the moving cable touches gets hit, once a swing.
	for d in game.dummies:
		if d in swing_hit:
			continue
		for i in range(3, club.N - 3):
			var at := club.p[i]
			if club.v[i].length() < 5.0 or at.y > 1.8 or Vector2(at.x, at.z).distance_to(d.p) > d.r + 0.2:
				continue
			_clubbed(d, Vector2(club.v[i].x, club.v[i].z), 13.0)
			break
		if state == "stuck":
			return
	var end := club.tip()
	if state == "slam" and not _slammed and clock > 0.08 and end.y < 0.35:
		_slammed = true
		var at := Vector2(end.x, end.z)
		game.sfx.play("thud", 2.0, 0.55)
		game.sfx.play("clank", -8.0, 0.5)
		game.ring(at)
		game.burst(Vector3(at.x, 0.2, at.y))
		game.shake = maxf(game.shake, 0.6)
		game.freeze = 0.07
		for d in game.dummies:
			if not d in swing_hit and d.p.distance_to(at) < d.r + 1.7:
				_clubbed(d, d.p - at, 10.0)
	if clock > (0.55 if state == "slam" else 0.45):
		state = "stowed"
		grip = {}

func _clubbed(d: Dictionary, way: Vector2, force: float) -> void:
	swing_hit.append(d)
	d.stun = 2.0 if state == "slam" else 1.2
	game.sfx.play("thud", 0.0, 0.75)
	game.burst(Vector3(d.p.x, 0.9, d.p.y))
	game.shake = maxf(game.shake, 0.45)
	game.freeze = 0.08
	if snare and not d.heavy:
		_bite({"kind": "dummy", "p": d.p, "y": 0.9, "r": d.r, "d": d})
		return
	var dir: Vector2 = way.normalized() if way.length() > 0.5 else (d.p - game.pos).normalized()
	d.push = dir * force * (0.35 if d.heavy else 1.0)
