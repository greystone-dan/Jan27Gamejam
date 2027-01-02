extends Node3D
# What a throw of the loop does in the game. The rope arm (arm.gd) makes the throw and draws the
# cable; this decides where it goes, what it catches, and what winding it in does.
#   Hold the cable button, point, let go: the loop goes there. A quick tap throws right away.
#   On a gamepad or a touch screen the throw is pulled back like a slingshot instead.
#   The loop is a thing in the air: the first wall or robot in its way stops it.
#   Once it has caught something, hold the button to wind in. The winch pulls on both ends, so the
#   lighter one moves: you go to anything solid, anything light comes to you, and a loader and you
#   meet in the middle. Let go of the button on the way and you fly on. A tap lets go.
const T := preload("res://scripts/tune.gd")
const Loads := preload("res://scripts/loads.gd")
const SIDE := 20.0 # a pull shorter than this, in pixels, is a tap

# Three ways it can feel; Y steps through them while you play.
#   time: how long the flight takes, against a heavy throw. fall: gravity on it, so how high it has to go.
#   wind: seconds his body takes to swing into it. wave: how big a wave the whip of his arm sends down the cable, in metres.
#   latch: seconds for the loop to drop over, close and come tight. brace: how long he sets his feet after.
#   surge: how much winding in comes in heaves. ramp: seconds to get going. haul: how fast, against the slider.
#   go: it winds in by itself.
const FEELS := [
	{"name": "HEAVY", "about": "LATCHES, THEN HOLD E TO REEL IN", "time": 1.0, "fall": 24.0, "wind": 0.45, "wave": 0.85, "latch": 0.5, "brace": 0.22, "surge": 1.0, "ramp": 0.6, "haul": 0.85, "go": false},
	{"name": "SNAP", "about": "FAST   REELS IN BY ITSELF", "time": 0.5, "fall": 16.0, "wind": 0.14, "wave": 0.4, "latch": 0.12, "brace": 0.0, "surge": 0.0, "ramp": 0.12, "haul": 1.0, "go": true},
	{"name": "HEAVY AUTO", "about": "LATCHES, THEN REELS IN BY ITSELF", "time": 1.0, "fall": 24.0, "wind": 0.45, "wave": 0.85, "latch": 0.5, "brace": 0.22, "surge": 1.0, "ramp": 0.6, "haul": 0.85, "go": true},
]
const OVER := 0.45               # it comes down from this far above what it is meant for
var game: Node
# off, ready (aiming), out (in the air), stuck (round something), held (something in your grip)
var state := "off"
var what := {}
var held := false
var zip := false
var auto := false
var wait := 0.0
var grip := 0.0
var length := 0.0
# Where the slingshot points, from you, on the floor, and how hard it is pulled.
var pull := Vector2.ZERO
var power := 0.0
var spot := Vector2.ZERO
# What the ring is on. Cleared by itself once that thing has gone, as the robot may be deleted between the
# aiming and the drawing, and asking a deleted robot anything stops the whole game.
var caught_by_spot := {}:
	get:
		for k in ["e", "body"]:
			if caught_by_spot.has(k) and not is_instance_valid(caught_by_spot[k]):
				caught_by_spot = {}
				break
		return caught_by_spot
# Things you have thrown: {"e", "v", "t"}
var flung: Array = []
const LIGHT := ["scrapper", "gunner", "drone", "dummy", "mover", "barrel"]
var _mark: Node3D
var _arm: Node3D
# The loop's end in the air: where it is, how fast, and what it is meant for.
var _head := Vector3.ZERO
var _speed := 0.0
var _from_y := 0.0
var _whole := 1.0               # the length of this flight, and how long it takes
var _takes := 0.5
var _cinch := 0.0               # until the loop has closed
var _pulls := 0.0               # how long it has been winding, for the heaves
var _last := false
var _path := Vector2.ZERO
var _aside := Vector2.ZERO
# Winding in. rest: how much cable there is between you now. turns: how fast the winch takes it in.
var rest := 0.0
var turns := 0.0
var bends: Array[Vector2] = []   # corners the line runs round, from you to what it holds
var _stall := 0.0
var _was_at := Vector2.ZERO
var _was_far := 0.0
var _foe_v := Vector2.ZERO
var _asked := false
var _hand := Vector2.ZERO        # the pull as the mouse has it, before it is steadied
var _lock := {}                  # what the aiming help has settled on
var _lock_pull := Vector2.ZERO
var _carry_on := false
var _sway := Vector2.ZERO        # how what he holds is moving
var blocked := false             # the throw as aimed would hit a wall first
const YANK := 10.0               # how fast a loose thing of 10 kg comes in
const HURL := 15.0               # and how hard it leaves, swung past you
const MINE := 5.0                # your weight; a scrapper is 1.6 and a loader 4.5
const GRIP := 175.0              # what your feet hold against the winch
const MOST := 450.0              # all the winch has
const STIFF := 2500.0            # the give in the cable
const DAMP := 60.0
var _time := 0.0
var _down := 0.0
var _quick := 0.0
var _flying := 0.0

func _ready() -> void:
	_mark = Node3D.new()
	add_child(_mark)

var _loads: Node3D
var _loads_for: Variant

# A new room has new loose things, so its hanging blocks are hung again.
func _hang_loads() -> void:
	var props: Variant = game.get("props")
	if props == null or is_same(props, _loads_for) or game.puzzle == null:
		return
	_loads_for = props
	if is_instance_valid(_loads):
		_loads.queue_free()
	_loads = Loads.new()
	props.get_parent().add_child(_loads)
	_loads.build(game, game.puzzle.info.get("loads", []))

# Up on its chain: nothing on the floor gets in the way of a throw at it.
func _hung(got: Dictionary) -> bool:
	return got.get("kind", "") == "loose" and is_instance_valid(_loads) and is_instance_valid(got.body) and _loads.holds(got.body)

func feel() -> Dictionary:
	return FEELS[clampi(int(T.v.throw_feel) - 1, 0, FEELS.size() - 1)]

# A ring, a winder or a battery stands still and has nothing to brace against: the throw at one is
# quicker off the arm and quicker through the air than a blow aimed at a robot.
func quick() -> Dictionary:
	var got := what if state in ["out", "stuck"] else caught_by_spot
	if not got.get("kind", "") in ["ring", "pulley", "block"]:
		return feel()
	var f := feel().duplicate()
	f.wind = float(f.wind) * 0.55
	f.time = float(f.time) * 0.75
	return f

# Seconds in the air for a throw this long. It is thrown hard enough to get there, and no harder.
func flight(far: float) -> float:
	return (0.36 + 0.045 * far) * float(quick().time) * 20.0 / float(T.v.throw_speed)

# How far above the straight line it is, a share u of the way: what gravity makes of that time.
func lift(far: float, u: float) -> float:
	return float(feel().fall) * pow(flight(far), 2.0) * 0.5 * u * (1.0 - u)

func arm() -> Node3D:
	return game.player.arm

# The loop is wound on his own back reel, so it never costs walking distance.
func taken() -> float:
	return 0.0

func drop() -> void:
	if state == "held" and is_instance_valid(what.e) and not what.e.dead:
		_put_down(what.e)
	elif state == "stuck" and what.get("kind", "") == "foe" and is_instance_valid(what.e) and not what.e.dead:
		_loose(what.e)
	if state != "off" and arm():
		arm().release()
	auto = false
	state = "off"
	what = {}
	zip = false
	power = 0.0
	turns = 0.0
	_carry_on = false
	bends.clear()

# Off the line, and still moving.
func _loose(e: Node) -> void:
	if e.grabbed:
		e.grabbed = false
		e.rotation.x = 0.0
		if e.practice():
			e.push = _foe_v * 0.5
		elif e.type != "drone" and game.level.gap_at(e.pos2):
			_lose(e)
		else:
			_place(e, game.level.resolve(e.pos2, e.radius))
			e.position.y = e.height
			e.push = _foe_v * 0.5

# pressed: the cable button. want: where the slingshot is asked to throw, from you; zero for a tap.
func control(pressed: bool, want: Vector2, delta: float) -> void:
	_time += delta
	wait -= delta
	_hang_loads()
	_move_flung(delta)
	_down = _down + delta if pressed else 0.0
	if pressed and not held:
		if state == "held":
			fling()
		else:
			_asked = state in ["off", "out"]
	elif not pressed and held and _asked and state == "off" and _was_down < 0.3:
		# A tap that came while the last throw was still being put away.
		launch(maxf(wait, 0.0))
	if not pressed or state in ["stuck", "held"]:
		_asked = false
	elif _asked and state == "off" and wait <= 0.0:
		# Pressed too soon still counts: it starts as soon as the arm is free.
		_asked = false
		state = "ready"
		_lock = {}
		pull = Vector2.ZERO
		power = 0.0
		game.sfx.play("click", -8.0, 0.8)
	if not pressed and held:
		if state == "ready" and _quick <= 0.0:
			if pull.distance_to(_hand) > 1.5:
				# A quick flick: take what was meant, not where the steadying had got to.
				pull = _hand
				_settle()
			if power > 0.06 and (game.club.busy() or not arm().wound()):
				_quick = 0.01 # as soon as the blow is over, or the last throw is back in
			elif power > 0.06:
				_throw()
			elif _was_down < 0.3:
				launch()
			else:
				drop()
		elif state == "stuck" and _was_down < 0.2:
			drop()
			game.sfx.play("click", -4.0, 0.7)
		elif state == "stuck" and zip:
			_sling()
	_was_down = _down
	held = pressed
	match state:
		"ready":
			if game.club.busy() and not game.club.striking():
				game.club.stow()
			if _quick > 0.0:
				_quick -= delta if not game.club.busy() and arm().wound() else 0.0
				if _quick <= 0.0:
					_let_go()
			else:
				# Steadied: a shaking hand does not shake the throw.
				_hand = want
				pull = pull.lerp(want, 1.0 - exp(-delta * 15.0)) if pull != Vector2.ZERO else want
				_settle()
			arm().draw_back(maxf(power, 0.15))
		"out":
			_follow_mark()
			if arm().action == "fly":
				if not _last:
					_fired()
				_fly(delta)
			elif arm().action != "whip":
				drop()
		"stuck":
			if _cinch > 0.0:
				var was := _cinch
				_cinch -= delta
				if was > float(feel().brace) and _cinch <= float(feel().brace):
					_taut()
				if _cinch <= 0.0:
					auto = _goes()
			_follow_mark()
			_keep_hold()
		"held":
			_follow_mark()
			_carry(delta)
var _was_down := 0.0

# One press: throw at whatever you point at, or let go of it, or throw what you hold.
func launch(after := 0.0) -> void:
	if state == "held":
		fling()
	elif state == "stuck" or state == "out":
		drop()
		game.sfx.play("click", -4.0, 0.7)
	elif wait <= after:
		var p: Node3D = game.player
		var best := _target(p.aim)
		if best.is_empty():
			_aim_at(p.pos2 + p.aim * clampf(p.aim_far, 2.0, reach_now()))
		else:
			_aim_at(best.p)
		state = "ready"
		power = clampf(spot.distance_to(p.pos2) / reach_now(), 0.25, 1.0)
		_quick = 0.09 + after
		arm().draw_back(power)

func _let_go() -> void:
	_quick = 0.0
	_throw()

func _grab(e: Node) -> void:
	state = "held"
	_sway = _foe_v
	what = {"kind": "foe", "e": e}
	auto = false
	grip = float(T.v.grip_time)
	e.trip()
	e.grabbed = true
	e.vel = Vector2.ZERO
	game.player.reel_spent = true
	game.sfx.play("clank", -2.0, 0.7)
	game.camera_kick(-game.player.aim * 0.2, 0.2)
	game.hud.say("GOT IT   PRESS AGAIN TO THROW" if game.touch.active else "GOT IT   %s TO THROW" % ("LB" if game.using_pad else "E"), 1.2)

func _place(e: Node, at: Vector2) -> void:
	e.pos2 = at
	e.home = at
	e.knocked = Vector2.ZERO
	e.push = Vector2.ZERO
	e.position = Vector3(at.x, e.height + 0.3, at.y)

func _put_down(e: Node) -> void:
	e.grabbed = false
	_place(e, game.level.resolve(e.pos2, e.radius))
	e.position.y = e.height
	if game.level.gap_at(e.pos2):
		_lose(e)

# Into the drop.
func _lose(e: Node) -> void:
	if e.practice():
		_place(e, game.level.resolve(game.player.pos2 + Vector2(0.9, 0), e.radius))
		e.grabbed = false
		return
	game._kill(e, Vector2.DOWN)

func _carry(delta: float) -> void:
	var e = what.e
	grip -= delta
	if not is_instance_valid(e) or e.dead:
		state = "off"
		what = {}
		arm().release()
		return
	if grip <= 0.0:
		drop()
		return
	var p: Node3D = game.player
	# It hangs on his arm and has weight: it lags behind when he turns and swings past when he stops.
	var n := maxi(1, ceili(delta * 120.0))
	var soft := 20.0 - 3.0 * minf(weight(e), 2.0)
	var at: Vector2 = e.pos2
	var goal: Vector2 = p.pos2 + p.aim * (0.75 + e.radius)
	if at.distance_to(goal) > 2.5:
		at = goal
		_sway = Vector2.ZERO
	for k in n:
		_sway += ((goal - at) * soft * soft - (_sway - p.vel) * 1.1 * soft) * delta / n
		at += _sway * delta / n
	# Never through him.
	var off: Vector2 = at - p.pos2
	if off.length() < 0.5 + e.radius:
		at = p.pos2 + (off.normalized() if off.length() > 0.05 else p.aim) * (0.5 + e.radius)
	_place(e, game.level.resolve(at, e.radius * 0.6, true))
	var lag: Vector2 = (goal - at).rotated(-p.aim.angle())
	e.rotation = Vector3(clampf(lag.x * 0.8, -0.5, 0.5), atan2(-p.aim.x, -p.aim.y) + sin(_time * 30.0) * 0.06, clampf(lag.y * 0.9, -0.6, 0.6))

# What you hold takes hits from in front.
func shields(dir: Vector2) -> bool:
	return state == "held" and is_instance_valid(what.e) and not what.e.dead and dir.dot(game.player.aim) < -0.35

func fling() -> void:
	var e = what.e
	state = "off"
	what = {}
	arm().release()
	if not is_instance_valid(e) or e.dead:
		return
	e.rotation.x = 0.0
	e.rotation.z = 0.0
	flung.append({"e": e, "v": _fling_dir(e) * float(T.v.fling_speed), "t": 0.0})
	wait = 0.25
	game.sfx.play("dash", -2.0, 0.8)
	game.camera_kick(game.player.aim * 0.35, 0.25)

# Where you aim, bent a little towards a robot that is nearly in line.
func _fling_dir(e: Node) -> Vector2:
	var p: Node3D = game.player
	var dir: Vector2 = p.aim
	var best := 0.35
	for other in game.enemies:
		if other == e or other.dead or other.type == "barrel":
			continue
		var to: Vector2 = other.pos2 + other.vel * (other.pos2.distance_to(e.pos2) / float(T.v.fling_speed)) - e.pos2
		var off := absf(p.aim.angle_to(to))
		if to.length() < float(T.v.fling_speed) * 0.55 and off < best and _tall_ray(e.pos2, other.pos2) >= 1.0:
			best = off
			dir = to.normalized()
	return dir

func _move_flung(delta: float) -> void:
	for i in range(flung.size() - 1, -1, -1):
		var f: Dictionary = flung[i]
		var e = f.e
		if not is_instance_valid(e) or e.dead:
			flung.remove_at(i)
			continue
		f.t += delta
		var next: Vector2 = e.pos2 + f.v * delta
		var free: Vector2 = game.level.resolve(next, e.radius * 0.8, true)
		var struck: Node = null
		for other in game.enemies:
			if other != e and not other.dead and other.pos2.distance_to(next) < other.radius + e.radius:
				struck = other
				break
		if struck or free.distance_to(next) > 0.04:
			flung.remove_at(i)
			_crash(e, struck, f.v.normalized())
			continue
		_place(e, next)
		e.position.y = e.height + 0.3 + sin(minf(f.t / 0.55, 1.0) * PI) * 0.5
		e.rotation.y += delta * 14.0
		if f.t > 0.55:
			flung.remove_at(i)
			if e.type == "barrel":
				_crash(e, null, f.v.normalized())
			else:
				_put_down(e)

func _crash(e: Node, struck: Node, dir: Vector2) -> void:
	_put_down(e)
	if e.dead:
		return
	game.sfx.play("clank", 1.0, 0.6)
	game.camera_kick(dir * 0.3, 0.35)
	game.fx.spray(Vector3(e.pos2.x, 0.8, e.pos2.y), Vector3(-dir.x, 0.5, -dir.y), Color(1.0, 0.75, 0.4), 18, 10.0, 1.0, 0.3)
	var hit := float(T.v.fling_hurt)
	if struck and struck.damage(hit, dir, 14.0):
		game._kill(struck, dir)
	elif struck:
		struck.stagger = 0.7
	if not e.dead:
		e.stagger = 0.7
		if e.damage(hit, -dir, 4.0):
			game._kill(e, dir)

# Settle on a landing place, and on what the loop would come down round there.
func _aim_at(at: Vector2) -> void:
	var from: Vector2 = game.player.pos2
	var t: float = _tall_ray(from, at, _skip(at))
	# What you can see near the cursor counts, even if the cursor itself is behind a wall.
	var seen := _nearest(at, from)
	if t < 1.0 and seen.is_empty():
		at = from.lerp(at, maxf(0.0, t - 0.4 / maxf(0.4, from.distance_to(at))))
	blocked = t < 1.0 and seen.is_empty()
	spot = at
	caught_by_spot = seen if not seen.is_empty() else _nearest(at, from)
	if state == "ready" and _quick <= 0.0:
		_help()
	# Whoever stands in the way gets it instead.
	var to: Vector2 = caught_by_spot.p if not caught_by_spot.is_empty() else at
	var first := {} if _hung(caught_by_spot) else _foe_on(from, to, caught_by_spot.get("e"))
	if not first.is_empty():
		caught_by_spot = first

func _settle() -> void:
	_aim_at(game.player.pos2 + pull.limit_length(reach_now()))
	power = clampf(pull.length() / reach_now(), 0.0, 1.0)
	if not _lock.is_empty() and power > 0.06:
		power = clampf(spot.distance_to(game.player.pos2) / reach_now(), 0.2, 1.0)

# Aiming help. Pointing roughly the right way is enough: the marker settles on the thing nearest your
# line, and stays there while you walk, until you clearly pull for something else.
func _help() -> void:
	var ease_ := float(T.v.throw_help)
	var from: Vector2 = game.player.pos2
	var far := pull.length()
	if ease_ <= 0.0 or far < 0.06 * reach_now():
		_lock = {}
		return
	var dir := pull / far
	far = minf(far, reach_now())
	var best := {}
	var held_on := {}
	var least := INF
	for c in _holds():
		var to: Vector2 = c.p - from
		if to.length() > reach_now() + 0.3 or to.length() < 1.0 or _tall_ray(from, c.p, _skip(c.p)) < 1.0:
			continue
		if _same(c, _lock):
			held_on = c
		var along := to.dot(dir)
		var aside := maxf(0.0, absf(to.cross(dir)) - c.r * 0.5)
		var off := absf(along - far)
		if along < 0.5 or aside > (0.45 + 0.14 * along) * ease_ or off > 3.2 * ease_:
			continue
		var score := aside * 1.6 + off * 0.5 - (0.5 if _same(c, _lock) else 0.0) + (0.0 if c.kind != "loose" else (-1.0 if _hung(c) else 0.7)) # a switch or a robot comes before a crate, but a hung block before both
		if score < least:
			least = score
			best = c
	if not held_on.is_empty() and pull.distance_to(_lock_pull) < 0.7 * ease_:
		best = held_on
	elif not best.is_empty():
		_lock_pull = pull
	_lock = best
	if not best.is_empty():
		caught_by_spot = best
		spot = best.p
		blocked = false

func _same(a: Dictionary, b: Dictionary) -> bool:
	if b.is_empty() or a.kind != b.kind:
		return false
	for k in ["e", "b", "q", "body"]:
		if a.has(k):
			return is_same(a[k], b[k])
	return a.p == b.p

# What a loop coming down here would go round.
func _nearest(at: Vector2, from: Vector2) -> Dictionary:
	var found := {}
	var best := float(T.v.throw_catch)
	for c in _holds():
		var far: float = c.p.distance_to(at) - c.r
		if c.kind == "foe" and c.p.distance_to(from) < 0.9:
			continue
		if c.kind == "loose":
			# A switch or a robot comes before a crate. A hung block comes before the robot under it.
			far += -1.0 if _hung(c) else 0.4
		if caught_by_spot.get("p", Vector2.INF) == c.p:
			far -= 0.25 # so it does not flicker between two
		if far < best and _tall_ray(from, c.p, _skip(c.p)) >= 1.0:
			best = far
			found = c
	return found

# The first robot the loop would run into on the way, other than the one it is for.
func _foe_on(a: Vector2, b: Vector2, but: Variant) -> Dictionary:
	var found := {}
	var first := 1.0
	var d := b - a
	for e in game.enemies:
		if e.dead or e.grabbed or e == but or e.born > 0.0:
			continue
		var t: float = (e.pos2 - a).dot(d) / maxf(d.length_squared(), 0.0001)
		if t <= 0.0 or t >= first or (a + d * t).distance_to(e.pos2) > e.radius * 0.75 + 0.1:
			continue
		first = t
		found = _as_hold(e)
	return found

func _as_hold(e: Node) -> Dictionary:
	return {"kind": "foe", "p": e.pos2, "r": e.radius, "size": clampf(e.radius * 0.8, 0.25, 0.8), "e": e}

# A post or a battery is solid itself, but that must not keep the loop off it.
func _skip(at: Vector2) -> Array:
	var found := []
	for i in game.level.walls.size():
		if (not game.level.owners[i]) and game.level.walls[i].get_area() < 4.0 and game.level.walls[i].grow(0.05).has_point(at):
			found.append(i)
	return found

func _throw() -> void:
	state = "out"
	_last = false
	_flying = 0.0
	what = caught_by_spot.duplicate()
	wait = 0.3
	var at := Vector3(spot.x, 0.1, spot.y)
	if not what.is_empty():
		_follow_mark()
		at = _mark.global_position
	arm().feel = quick()
	arm().let_go(at, null)
	arm().catch_r = what.get("size", 0.13)
	game.sfx.play("cord", -9.0, 0.7)

# The moment it leaves: a clack of the rollers, a flash at the fist and a kick.
func _fired() -> void:
	# He swings at where it is now, not where it was when the button came up.
	if what.get("kind", "") == "foe" and is_instance_valid(what.e) and not what.e.dead and what.e.pos2.distance_to(spot) < 2.5:
		spot = what.e.pos2
	var hard: float = 0.5 + 0.5 * power
	game.sfx.play("clank", -3.0, 1.7)
	game.sfx.play("dash", -1.0, 1.5)
	game.sfx.play("cord", -4.0, 1.6)
	game.camera_kick(-game.player.aim * 0.45 * hard, 0.22 * hard)
	game.fx.light(game.player.hand(), Color(1.0, 0.75, 0.4), 3.0 * hard, 5.0, 0.08)

# The loop in the air. It bends a little after something that moves, and stops at whatever it meets.
func _fly(delta: float) -> void:
	_flying += delta
	var a: Node3D = arm()
	var goal := Vector3(spot.x, game.level.top_at(spot) + 0.08, spot.y)
	if what.get("kind", "") == "foe" and (not is_instance_valid(what.e) or what.e.dead or what.e.grabbed or what.e.pos2.distance_to(spot) > float(T.v.throw_catch) + what.e.radius + 2.4):
		what = {}
	if not what.is_empty():
		goal = _hold_point()
	if not _last:
		_last = true
		_head = a._head
		_speed = 12.0
		# It leaves from his right hand but flies the line he aimed along, so a corner beside him
		# never catches what he could see past.
		var from: Vector2 = game.player.pos2
		var to := Vector2(goal.x, goal.z) - from
		var ahead := clampf((Vector2(_head.x, _head.z) - from).dot(to.normalized()), 0.0, to.length() * 0.6)
		var clear := _tall_ray(from, from + to.normalized() * ahead, _skip(Vector2(goal.x, goal.z)))
		_path = from + to.normalized() * ahead * minf(clear, 1.0) * (1.0 if clear >= 1.0 else 0.9)
		_aside = (Vector2(_head.x, _head.z) - _path).limit_length(0.8)
		_head.y = lerpf(_head.y, goal.y, 0.0 if ahead < to.length() * 0.6 else 0.6)
		if clear < 1.0:
			_stop(Vector3(_path.x, _head.y, _path.y), Vector3(to.x, 0, to.y).normalized())
			return
		_whole = maxf(to.length() - ahead, 0.05)
		_from_y = _head.y
		_takes = flight(_whole)
		_speed = _whole / _takes
	var flat := Vector2(goal.x, goal.z) - _path
	var step := minf(_speed * delta, flat.length())
	var here := _path
	var next := here + flat.normalized() * step
	var wall := _tall_ray(here, next, _skip(Vector2(goal.x, goal.z)))
	var struck := {} if _hung(what) else _foe_on(here, here + (next - here) * minf(wall, 1.0), what.get("e"))
	if not struck.is_empty():
		what = struck
		_follow_mark()
		_bite()
		return
	if wall < 1.0:
		var i := _wall_at(here.lerp(next, wall) + flat.normalized() * 0.02)
		if i >= 0 and game.level.is_glass(i):
			game.level.damage(i, here.lerp(next, wall), 1000.0, flat.normalized(), -flat.normalized())
			_speed *= 0.8
		else:
			var at := here.lerp(next, maxf(0.0, wall - 0.02))
			_stop(Vector3(at.x, _head.y, at.y), Vector3(flat.x, 0, flat.y).normalized())
			return
	_path = next
	# Nothing pushes it once it has left: it goes at one speed, and falls.
	var done := clampf(1.0 - (flat.length() - step) / _whole, 0.0, 1.0)
	var high := lerpf(_from_y, goal.y + (OVER if not what.is_empty() else 0.0), done) + lift(_whole, done)
	_aside = _aside.move_toward(Vector2.ZERO, step * 0.5)
	if _aside != Vector2.ZERO and _tall_ray(here, next + _aside * 1.2) < 1.0:
		_aside = Vector2.ZERO
	_head = Vector3(next.x + _aside.x, maxf(high, game.level.top_at(next) + 0.06), next.y + _aside.y)
	var left := flat.length() - step
	if left < 0.02 or _flying > _takes * 1.5 + 0.15:
		_head = Vector3(goal.x, _head.y, goal.z) if left < 0.02 else _head
		if what.is_empty():
			# Something may have walked in under it.
			what = _nearest(spot, game.player.pos2)
		if not what.is_empty():
			_follow_mark()
			_bite()
			return
		a.land(_head, Vector3(flat.x, 0, flat.y).normalized() * minf(_speed * 0.12, 9.0 * (_tall_ray(next, next + flat.normalized() * 0.5) - 0.3) if flat.length() > 0.001 else 0.0) + Vector3.DOWN * 3.0)
		game.sfx.play("clank", -12.0, 1.3)
		game.fx.spray(_head, Vector3.UP, Color(1.0, 0.75, 0.4), 5, 4.0, 1.0, 0.2)
		drop()
		return
	a.along_way = done
	a.fly_to(_head)

# Into a wall: a clang, a shower of sparks, and it drops at the foot of it.
func _stop(at: Vector3, dir: Vector3) -> void:
	var hard := clampf(_speed / float(T.v.throw_speed), 0.4, 1.0)
	arm().land(at - dir * 0.08, -dir * 3.5 * hard + Vector3.UP * 1.0)
	game.sfx.play("clank", 0.0, 1.15)
	game.fx.spray(at, -dir, Color(1.0, 0.75, 0.4), int(20 * hard), 9.0, 1.0, 0.3)
	game.fx.light(at, Color(1.0, 0.7, 0.35), 3.0 * hard, 4.0, 0.08)
	game.camera_kick(Vector2(dir.x, dir.z) * 0.15, 0.12)
	what = {}
	drop()

func _wall_at(at: Vector2) -> int:
	for i in game.level.walls.size():
		if not game.level.low[i] and game.level.walls[i].grow(0.03).has_point(at):
			return i
	return -1

# How far along a throw gets before something taller than him stops it, 0 to 1.
func _tall_ray(a: Vector2, b: Vector2, skip := []) -> float:
	var first := 1.0
	for i in game.level.walls.size():
		if not game.level.low[i] and not skip.has(i):
			first = minf(first, game.level._slab(a, b - a, game.level.walls[i]))
	for axis in 2:
		if absf(b[axis]) > game.level.HALF[axis] and absf(b[axis] - a[axis]) > 0.001:
			first = minf(first, maxf(0.0, (signf(b[axis]) * game.level.HALF[axis] - a[axis]) / (b[axis] - a[axis])))
	return first

func reach_now() -> float:
	return float(T.v.throw_reach)

# Everything a loop could go round: {"kind", "p", "r", "size" of the loop round it, ...}
func _holds() -> Array:
	var found: Array = []
	var z: Node = game.puzzle
	for r in z.rings:
		found.append({"kind": "ring", "p": r.p, "r": 0.3, "size": 0.13, "high": 1.5})
	for q in z.pulleys:
		if not (q.live and q.kind == "bridge"):
			found.append({"kind": "pulley", "p": q.p, "r": 0.4, "size": 0.13, "q": q})
	for c in z.cleats:
		found.append({"kind": "ring", "p": c.p, "r": 0.0, "size": 0.16, "high": 0.45})
	for c in z.posts:
		found.append({"kind": "ring", "p": c.p, "r": 0.1, "size": 0.3, "high": 1.3})
	for b in z.blocks:
		if not b.held:
			found.append({"kind": "block", "p": b.p, "r": 0.7, "size": 0.9, "b": b})
	for e in game.enemies:
		if not e.dead and not e.grabbed:
			found.append(_as_hold(e))
	# Loose things lying about, but not rubble that is about to fade.
	var props: Variant = game.get("props")
	if props:
		for body in props.live():
			if body.life >= 900.0:
				var r: float = body.get_meta("r", body.r)
				found.append({"kind": "loose", "p": Vector2(body.global_position.x, body.global_position.z), "r": r, "size": clampf(r, 0.16, 0.5), "body": body})
	return found

# The best thing to catch near this direction.
func _target(dir: Vector2) -> Dictionary:
	var best := {}
	var score := 1e9
	var from: Vector2 = game.player.pos2
	var point: Vector2 = from + dir * game.player.aim_far
	for c in _holds():
		var to: Vector2 = c.p - from
		var off := absf(dir.angle_to(to))
		if to.length() > reach_now() + 0.3 or to.length() < 1.0 or off > (0.5 if c.kind in ["ring", "pulley"] else 0.3) + c.r / to.length():
			continue
		var s: float = off * 12.0 + point.distance_to(c.p) * 0.35 - (2.0 if c.kind in ["ring", "pulley"] else 0.0) + (0.0 if c.kind != "loose" else (-2.0 if _hung(c) else 2.0))
		if s < score and _tall_ray(from, c.p, _skip(c.p)) >= 1.0:
			score = s
			best = c
	return best

func _follow_mark() -> void:
	if not what.is_empty():
		_mark.global_position = _hold_point()

func _bite() -> void:
	arm().catch_r = what.get("size", 0.13)
	arm().bite(_mark, _head)
	state = "stuck"
	auto = false
	_cinch = float(feel().latch) + float(feel().brace)
	if what.kind != "foe":
		# Nothing to set your feet against: it closes and starts at once.
		_cinch = minf(_cinch, float(feel().brace) + 0.12)
	_pulls = 0.0
	turns = 0.0
	_stall = 0.0
	_foe_v = Vector2.ZERO
	_was_at = game.player.pos2
	bends.clear()
	length = game.player.pos2.distance_to(Vector2(_mark.global_position.x, _mark.global_position.z))
	rest = length + 0.15
	_was_far = length
	game.sfx.play("clank", -1.0, 0.9)
	var at := _hold_point()
	game.fx.spray(at, Vector3.UP, Color(1.0, 0.75, 0.35), 14, 7.0, 1.0, 0.25)
	if what.kind == "foe":
		# It lands with the weight it was fired with.
		var e: Node = what.e
		var dir: Vector2 = (e.pos2 - game.player.pos2).normalized()
		e.stagger = maxf(e.stagger, _cinch + 0.25)
		_foe_v = dir * _speed * 0.2 / weight(e)
		game.camera_kick(dir * 0.2, 0.15 + 0.1 * power)
		if e.type != "barrel":
			game.zap(e, e.pos2)
	elif what.kind == "ring":
		game.sfx.play("cord", -4.0, 1.3)
	if state == "stuck" and not _goes() and not (what.kind == "pulley" and what.q.kind in ["lever", "crank"]):
		var verb := "WIND IN" if what.kind != "loose" else ("BRING IT DOWN" if _hung(what) else "YANK IT")
		game.hud.say("CAUGHT   HOLD %s TO %s" % ["THROW" if game.touch.active else ("LB" if game.using_pad else "E"), verb], 0.9)

# How hard it is to move. Barrels and practice targets have their own numbers for being shot at.
func weight(e: Node) -> float:
	return float({"barrel": 1.2, "dummy": 1.5, "mover": 1.5, "assembler": 1e6}.get(e.type, e.mass))

func _hold_point() -> Vector3:
	match what.get("kind", ""):
		"foe":
			if is_instance_valid(what.e) and not what.e.dead:
				return Vector3(what.e.pos2.x, 0.8, what.e.pos2.y)
			return _mark.global_position
		"loose":
			if is_instance_valid(what.body):
				return what.body.global_position
		"pulley":
			return game.puzzle.handle(what.q)
		"block":
			return Vector3(what.b.p.x, 0.7, what.b.p.y)
		"ring":
			return Vector3(what.p.x, what.high, what.p.y)
	return _mark.global_position

# Winds in by itself once it has closed.
func _goes() -> bool:
	return what.kind == "foe" and what.e.type in LIGHT or feel().go and what.kind in ["foe", "ring"]

# The loop has dropped over it and the fingers close: the slack runs out and the line cracks tight.
func _taut() -> void:
	arm().snap()
	var at := _hold_point()
	var dir: Vector2 = (Vector2(at.x, at.z) - game.player.pos2).normalized()
	var hard := float(feel().surge)
	game.sfx.play("clank", -3.0, 0.75)
	game.sfx.play("cord", -2.0, 0.9)
	game.camera_kick(dir * (0.15 + 0.2 * hard), 0.12 + 0.1 * hard)
	game.fx.spray(at, Vector3(-dir.x, 0.6, -dir.y), Color(1.0, 0.75, 0.35), 8, 5.0, 1.0, 0.2)
	if what.kind == "foe" and hard > 0.0:
		# It is jerked off its balance.
		_foe_v = -dir * 3.0 / weight(what.e)
		if not what.e.practice() and weight(what.e) < 1000.0:
			what.e.push = -dir * 6.0 / weight(what.e)

func _keep_hold() -> void:
	if what.kind == "foe" and (not is_instance_valid(what.e) or what.e.dead) or what.kind == "loose" and not is_instance_valid(what.body):
		drop()
		return
	_route()
	length = _along()

# The line from you to what it holds, round any corner that is in the way.
func _route() -> void:
	var a: Vector2 = game.player.pos2
	var b := Vector2(_mark.global_position.x, _mark.global_position.z)
	var skip := _skip(b)
	if what.kind == "block":
		skip.append(what.b.i)
	if _tall_ray(a, b, skip) >= 1.0:
		bends.clear()
	elif bends.is_empty() or _tall_ray(a, bends[0], skip) < 1.0 or _tall_ray(bends[0], b, skip) < 1.0:
		bends.clear()
		var best := INF
		for i in game.level.walls.size():
			if game.level.low[i] or skip.has(i) or game.level._slab(a, b - a, game.level.walls[i]) > 1.0:
				continue
			var g: Rect2 = game.level.walls[i].grow(0.07)
			for c in [g.position, g.end, Vector2(g.position.x, g.end.y), Vector2(g.end.x, g.position.y)]:
				var far: float = a.distance_to(c) + c.distance_to(b)
				if far < best and _tall_ray(a, c, skip) >= 1.0 and _tall_ray(c, b, skip) >= 1.0:
					best = far
					bends.assign([c])
	arm().bends = bends

func _along() -> float:
	var at: Vector2 = game.player.pos2
	var sum := 0.0
	for c in bends:
		sum += at.distance_to(c)
		at = c
	return sum + at.distance_to(Vector2(_mark.global_position.x, _mark.global_position.z))

var _lean := 0.0

# The line while the winch stands still: it pays out as far as it goes, and then it holds. Something
# light comes along behind you. Returns your speed with that taken off.
func hold_back(vel: Vector2, delta: float) -> Vector2:
	if state != "stuck" or what.is_empty() or arm().hauling:
		return vel
	var p: Node3D = game.player
	var most := reach_now() * 1.15
	var light: bool = what.kind == "foe" and weight(what.e) < 3.0
	if not light:
		rest = clampf(length, rest, most)
	var over := length - rest
	if over <= 0.0:
		return vel
	var mark := Vector2(_mark.global_position.x, _mark.global_position.z)
	if light:
		var e: Node = what.e
		var dir: Vector2 = ((bends[-1] if bends.size() else p.pos2) - e.pos2).normalized()
		_shift(e, e.pos2 + dir * minf(over, 9.0 * delta))
		e.stagger = maxf(e.stagger, 0.2)
		rest = maxf(rest, length - 1.5)
		if length > most:
			rest = most
		return vel * 0.8
	var away: Vector2 = (p.pos2 - (bends[0] if bends.size() else mark)).normalized()
	var out := vel.dot(away)
	if length >= most and out > 0.0:
		# Keep leaning on it and the loop slips off, so it never ties you down.
		_lean += delta
		if _lean > 0.3 and not held:
			drop()
			game.sfx.play("click", -4.0, 0.7)
			return vel
		vel -= away * (out + minf(over, 0.5) * 6.0)
	else:
		_lean = 0.0
	return vel

func _shift(e: Node, to: Vector2) -> void:
	var at: Vector2 = game.level.resolve(to, e.radius, true)
	if e.practice():
		e.home += at - e.pos2
	e.pos2 = at

# Reeling with the line out. Returns your new speed, or INF if the line is not in use.
# The winch shortens the cable and the cable pulls on both ends with the same force. Your feet hold
# you until it pulls harder than they can.
func winch(delta: float) -> Vector2:
	if state == "out":
		return Vector2.ZERO
	if state != "stuck":
		return Vector2.INF
	var p: Node3D = game.player
	_follow_mark()
	_route()
	length = _along()
	var at := _hold_point()
	var mark := Vector2(at.x, at.z)
	var dir: Vector2 = ((bends[0] if bends.size() else mark) - p.pos2).normalized()
	if what.kind == "loose":
		return _yank(delta)
	if what.kind == "pulley":
		game.puzzle.wind(what.q, delta)
		var done: bool = (what.q.kind == "bridge" and what.q.live) or (what.q.kind == "crank" and what.q.k >= 1.0) \
			or (what.q.kind == "lever" and not what.q.armed)
		if done:
			drop()
			p.reel_spent = true
		return p.vel.move_toward(Vector2.ZERO, delta * 110.0)
	if what.kind == "block":
		if length > 1.5:
			# Heave by heave, in time with his arm.
			var was: Vector2 = what.b.p
			var from: Vector2 = bends[-1] if bends.size() else p.pos2
			game.puzzle.drag(what.b, (from - mark).normalized() * float(T.v.tow_speed) * 1.3 * delta * arm().heave())
			_stall = 0.0 if what.b.p.distance_to(was) > 0.0005 else _stall + delta
			if _stall > 0.7:
				_stall = 0.0
				game.sfx.play("clank", -6.0, 0.5)
				game.hud.say("IT IS STUCK ON SOMETHING", 1.0)
		return p.vel.move_toward(Vector2.ZERO, delta * 110.0)
	var foe: Node = what.e if what.kind == "foe" else null
	var heavy := weight(foe) if foe else 1e6
	var light := heavy < 3.0
	if foe and not foe.grabbed and light:
		foe.trip()
		foe.grabbed = true
	# What the walls really let you do since the last frame.
	var v: Vector2 = p.vel
	var did: Vector2 = (p.pos2 - _was_at) / maxf(delta, 0.001)
	if zip and did.length() < v.length() * 0.5:
		v = did
	_was_at = p.pos2
	var top := (float(T.v.haul_speed) if light else float(T.v.zip_speed) * 1.15) * float(feel().haul)
	var come: Vector2 = ((bends[-1] if bends.size() else p.pos2) - mark).normalized()
	var mine := length
	rest = minf(rest, length + 0.1)
	# In heaves: he leans back, the winch takes what that gives, and he sets his feet again.
	_pulls += delta
	var surge := float(feel().surge)
	var want := top * lerpf(1.0, (0.45 if light else 0.75) + (0.75 if light else 0.4) * (0.5 - 0.5 * cos(_pulls * 11.0)), surge)
	var n := maxi(1, ceili(delta * 240.0))
	var h := delta / n
	for k in n:
		turns = move_toward(turns, want, top / float(feel().ramp) * h)
		rest = maxf(0.3, maxf(rest - turns * h, mine - MOST / STIFF))
		var closing := v.dot(dir) + _foe_v.dot(come)
		var force := clampf(STIFF * (mine - rest) - DAMP * closing + DAMP * turns, 0.0, MOST) if mine > rest else 0.0
		# You, with your feet down until you are off.
		var net := force if zip else maxf(0.0, force - GRIP)
		v += dir * net / MINE * h
		if not zip and net <= 0.0:
			v = v.move_toward(Vector2.ZERO, 110.0 * h)
		if foe:
			_foe_v += come * force / heavy * h
			_foe_v = _foe_v.move_toward(Vector2.ZERO, (14.0 if light else 60.0) * h)
			# The line steers it: what goes sideways dies out.
			_foe_v = _foe_v.lerp(come * _foe_v.dot(come), minf(1.0, 6.0 * h))
		mine -= (v.dot(dir) + _foe_v.dot(come)) * h
	if not light:
		# Steer a little on the way, and the swing you came with stays with you.
		v += (p.last_move - dir * p.last_move.dot(dir)) * 16.0 * delta
		var side := v - dir * v.dot(dir)
		v -= side * minf(1.0, 2.5 * delta)
		if not zip and v.length() > 1.0:
			zip = true
			_stall = 0.0
		elif v.length() > 0.5 or p.pos2.distance_to(mark) < 2.0:
			zip = true
	if foe and heavy < 1000.0:
		_haul_in(foe, _foe_v * delta, delta)
		if state != "stuck":
			return v
		_follow_mark()
	length = _along()
	# Nothing gives: it has caught on something, or the cable behind you has run out.
	_stall = _stall + delta if _was_far - length < 0.8 * delta else maxf(0.0, _stall - delta * 2.0)
	_was_far = length
	if _stall > 0.45:
		game.hud.say("NO CABLE LEFT" if game.cord_on and game.cord.left() < 0.4 else "SNAGGED", 1.0)
		game.sfx.play("clank", -2.0, 0.6)
		p.reel_spent = true
		drop()
		return v * 0.3
	if light:
		if foe.pos2.distance_to(p.pos2) < 1.05 + foe.radius * 0.9:
			foe.grabbed = false
			foe.rotation.x = 0.0
			# He catches it, and takes the knock.
			p.push += _foe_v * 0.12
			_grab(foe)
		return v
	if p.pos2.distance_to(mark) < (0.9 if what.kind == "ring" else 0.75 + foe.radius):
		_arrive(dir, v, foe)
		return p.hop_dir * float(T.v.zip_speed) * 0.7
	return v

# Let go at the top and carry on over the edge, or boots first into whoever was on the other end.
func _arrive(dir: Vector2, v: Vector2, foe: Node) -> void:
	var p: Node3D = game.player
	drop()
	p.reel_spent = true
	p.hop = 0.28
	p.hop_dir = (v.normalized() * 0.4 + dir * 0.6).normalized() * clampf(v.length() / float(T.v.zip_speed), 0.85, 1.25)
	if foe:
		p.hop = 0.1
		p.hop_dir = -dir * 0.5
		foe.trip()
		game.sfx.play("clank", 1.0, 0.5)
		game.camera_kick(dir * 0.4, 0.35)
		game.fx.spray(Vector3(foe.pos2.x, 0.9, foe.pos2.y) - Vector3(dir.x, 0, dir.y) * foe.radius, Vector3(-dir.x, 0.5, -dir.y), Color(1.0, 0.75, 0.4), 18, 9.0, 1.0, 0.3)
		if foe.damage(float(T.v.fling_hurt) * 0.5, dir, 8.0):
			game._kill(foe, dir)

# The button came up on the way: the loop slips off and you keep the speed you had.
func _sling() -> void:
	var p: Node3D = game.player
	var v: Vector2 = p.vel
	if game.level.gap_at(p.pos2 + v.normalized() * clampf(v.length(), 5.0, 14.0) * 0.26) or v.length() < 5.0 and game.level.gap_at(p.pos2):
		# That would drop you in. The winch brings you the rest of the way.
		_carry_on = true
		return
	drop()
	game.sfx.play("click", -4.0, 0.7)
	p.reel_spent = true
	if v.length() > 5.0:
		p.hop = 0.26
		p.hop_dir = v.normalized() * clampf(v.length() / (float(T.v.zip_speed) * 0.7), 0.6, 1.7)
		game.sfx.play("dash", -6.0, 0.9)

# Dragged along on the end of the line, off its feet. Walls hurt it, and so does whoever it meets.
func _haul_in(e: Node, by: Vector2, delta: float) -> void:
	var light := weight(e) < 3.0
	var want: Vector2 = e.pos2 + by
	var got: Vector2 = game.level.resolve(want, e.radius * (0.7 if light else 1.0), light)
	var hit := got.distance_to(want)
	var dir := by.normalized()
	if e.practice():
		e.home += got - e.pos2
	e.pos2 = got
	if light:
		e.position.y = lerpf(e.position.y, e.height + 0.22, minf(1.0, delta * 10.0))
		e.rotation.y = atan2(dir.x, dir.y)
		e.rotation.x = lerpf(e.rotation.x, 0.45, minf(1.0, delta * 12.0))
		if randf() < delta * 30.0:
			game.fx.spray(Vector3(got.x, 0.08, got.y), Vector3(-dir.x, 0.5, -dir.y), Color(1.0, 0.7, 0.35), 2, 5.0, 0.6, 0.2)
	else:
		e.stagger = maxf(e.stagger, 0.3)
		e.vel = Vector2.ZERO
	var speed := _foe_v.length()
	if hit > 0.03 and speed > 7.0 and hit > by.length() * 0.6:
		_foe_v *= 0.2
		game.sfx.play("clank", 0.0, 0.7)
		game.camera_kick(dir * 0.15, 0.2)
		game.fx.spray(Vector3(got.x, 0.8, got.y), Vector3(-dir.x, 0.4, -dir.y), Color(1.0, 0.75, 0.4), 12, 8.0, 1.0, 0.25)
		if e.damage(speed * 1.2, -dir, 0.0):
			game._kill(e, -dir)
			drop()
			return
	if speed < 6.0:
		return
	for other in game.enemies.duplicate():
		if other == e or other.dead or other.grabbed or other.born > 0.0 or other.pos2.distance_to(got) > other.radius + e.radius:
			continue
		# Bowled over.
		var w := weight(other)
		var give := 1.5 * speed * weight(e) / (weight(e) + w)
		other.push += (other.pos2 - got).normalized() * minf(give, 16.0)
		other.stagger = maxf(other.stagger, 0.7)
		_foe_v *= 1.0 - 0.5 * w / (weight(e) + w)
		game.sfx.play("clank", -1.0, 0.8)
		if other.damage(speed * 1.4, (other.pos2 - got).normalized(), 0.0):
			game._kill(other, dir)
		if e.dead or not is_instance_valid(e):
			drop()
			return

# Something loose comes to you, and if you are still holding on when it arrives it swings past
# and away to where you aim. Let go on the way and it carries on by itself.
func _yank(delta: float) -> Vector2:
	var p: Node3D = game.player
	if not is_instance_valid(what.body):
		drop()
		return game.player.vel
	if _hung(what):
		_loads.release(what.body)
		drop()
		game.player.reel_spent = true
		game.camera_kick(Vector2.ZERO, 0.25)
		return game.player.vel
	var body: RigidBody3D = what.body
	var at := Vector2(body.global_position.x, body.global_position.z)
	if at.distance_to(p.pos2) < 1.3 + float(what.r):
		var way := Vector3(p.aim.x, 0.16, p.aim.y).normalized()
		drop()
		p.reel_spent = true
		body.knock(way, HURL)
		game.sfx.play("dash", -2.0, 0.8)
		game.camera_kick(Vector2(way.x, way.z) * 0.3, 0.2)
	else:
		game.props.pull(body, Vector3(p.pos2.x, 0.8, p.pos2.y), YANK * clampf(sqrt(10.0 / body.mass), 0.6, 1.4))
	return p.vel.move_toward(Vector2.ZERO, delta * 110.0)

# Held down with something on the loop: wind in.
func winding() -> bool:
	# A loop on a lever or crank winds itself: one throw does the whole job.
	var self_winding: bool = state == "stuck" and what.get("kind", "") == "pulley" and what.q.kind in ["lever", "crank"]
	return state == "stuck" and _cinch <= 0.0 and (held and _down > 0.16 or _carry_on or self_winding)

func cancel() -> void:
	if state == "ready":
		drop()
		wait = 0.2

func draw() -> void:
	pass
