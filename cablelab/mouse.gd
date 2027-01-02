extends RefCounted
# The mouse, turned into what he does. The mouse turns him and the camera with him; the cross in the
# middle of the screen is what he aims at.
#   left:                    swings the club; held still, one big blow; held and pushed, a heavy one that way
#   right held:              the slingshot. Pull the mouse back, toward him, to draw it: that is always the
#                            way, wherever he faces. Left and right aims. Let go and it shoots away from him.
#                            Left first puts it away
#   something on his cable:  the same pull flings it to where he looks, or him to a post.
#                            Left lets go, left held hooks a loop to his belt
#   wheel pressed:           push the mouse toward what he should fire, let go
#   wheel rolled:            up lets cable out, down takes it in
# read() takes the raw buttons and gives main.gd and moves.gd the same orders a test script gives.
const PICKS := ["loop", "ram", "magnet", "charge"]   # up, right, down, left on the picker
const HOLD := 0.26               # left held this long on a caught loop hooks it to his belt
const DRAW := 210.0              # how far back the mouse goes to draw it all the way
const GIVE := 5.0                # the most it follows the mouse, in full draws a second
const TAP := 0.4                 # how hard a quick press sends it
const PUSH := 34.0               # how far the mouse goes before the picker takes it as a direction
const NOTCH := 0.15              # seconds of winding for each notch of the wheel
const CATCH := 0.20              # radians off the cross at which something draws his aim
const LEAVE := 0.33              # and at which it lets go again

var room: Node3D
var pick := 1
var rolled := 9.0                # seconds since the choice last changed, for the picker on screen
var choosing := false            # the wheel is pressed
var turn := Vector2.ZERO         # how the mouse has been pushed since
var aiming := false              # right is held to shoot or throw
var tugging := false             # right is held, with something caught
var held := 0.0                  # how far through the hold that hooks a loop, 0 to 1
var pull := 0.0                  # how far it is drawn, 0 to 1
var way := Vector2.ZERO          # the way a catch will be flung, on the floor
var aim := Vector2.ZERO          # the spot on the floor it will go to
var locked := Vector2.INF        # the thing that is in line for it, if any
var winding := 0.0               # what the wheel is doing to the cable: 1 in, -1 out
var push := Vector2.ZERO         # how the mouse has moved since left went down

var _on := ""                    # which thing that is
var _l := false
var _r := false
var _eat := false                # this left press has been used
var _spent := false              # and this right press
var _send := false               # a shot or throw is asked for, and goes as soon as he is ready
var _had := false                # something was on his cable when right went down
var _out := false                # the loop has left his hand since it was asked for
var _t := 0.0
var _down := -1.0
var _notch := 0
var _wind := 0.0                 # seconds of winding still to do, + in, - out

func choose(k: int) -> void:
	k = posmod(k, PICKS.size())
	rolled = 0.0
	if k == pick:
		return
	pick = k
	_send = false
	_t = 0.0
	_on = ""
	if k > 0:
		room.moves.fit(k - 1)
	room.snd.once("clip_on", -14.0, 1.4)

# How much of the mouse's movement turns the camera just now, sideways and up and down. Drawing the
# slingshot, up and down is the pull.
func looks() -> Vector2:
	return Vector2.ZERO if choosing else Vector2(0.35, 0.35) if _l else Vector2(0.6, 0.0) if aiming or tugging else Vector2.ONE

# `middle` is the wheel pressed, `wheel` its notches since last time (+ is down), `moved` how the mouse
# moved in pixels, `spot` what he looks at on the floor.
func read(l: bool, r: bool, middle: bool, wheel: int, moved: Vector2, spot: Vector2, delta: float) -> Dictionary:
	rolled += delta
	if middle:
		if not choosing:
			turn = Vector2.ZERO
		turn = (turn + moved).limit_length(PUSH * 2.2)
		rolled = 0.0
		if turn.length() > PUSH:
			choose(posmod(roundi((turn.angle() + PI / 2.0) / (PI / 2.0)), 4))
	elif choosing:
		rolled = 0.45
	choosing = middle
	if wheel != 0:
		if signf(wheel) != signf(_wind):
			_wind = 0.0
		_wind = clampf(_wind + wheel * NOTCH, -0.6, 0.6)
	winding = signf(_wind)
	_wind = move_toward(_wind, 0.0, delta)
	var l_hit := l and not _l
	var r_hit := r and not _r
	var r_up := _r and not r
	_l = l
	_r = r
	if not l:
		_eat = false
	push = Vector2.ZERO if l_hit or not l else push + moved
	var caught: bool = room.state in ["hooked", "clip"] or room.moves.mode == "stuck"
	if r_hit:
		_spent = false
		_had = caught
		_send = false
		_notch = 0
		_t = 0.0
		_on = ""
		pull = 0.0
	# The press that shot it is not the one that pulls on it.
	var on := r and not _spent
	if on:
		_draw(moved.y, delta)
	var out := {"l": false, "r": false, "e": false, "c": false, "tip": 0, "wait": true, "haul": false, "drop": false, "cancel": false}
	if not _send:
		aiming = on and not _had
	if aiming or _send:
		_line_up(spot)
	else:
		locked = Vector2.INF
	tugging = on and _had and caught
	held = 0.0
	if caught:
		if _send:
			_send = false
			aiming = false
		_hold(out, l, l_hit, r_up, spot, delta)
	else:
		_down = -1.0
		_ready_up(out, l_hit, on, r_up, delta)
		if not on and not _send:
			out.l = l and not _eat
	out["aim"] = aim if aiming or _send else spot
	out["pull"] = pull
	# How far he pushed while left was held, in heights of the screen: a heavy blow.
	out["drag"] = push / 900.0
	return out

# Drawn back as far as the mouse has been pulled toward him. Pushed forward again, it eases off.
func _draw(back: float, delta: float) -> void:
	_pressed = clampf(_pressed + back / DRAW, 0.0, 1.0)
	pull = move_toward(pull, _pressed, GIVE * delta)
	var n := int(pull * 9.0)
	if n != _notch:
		room.snd.once("clip_on", -24.0 + 8.0 * pull, 1.5 + 0.7 * pull)
		_notch = n
var _pressed := 0.0              # how far the mouse has been pulled, 0 to 1

# What he looks at, or the thing close to that line. Once it has one, his aim stays on it until he
# clearly looks away.
func _line_up(spot: Vector2) -> void:
	var here: Vector2 = room.pos()
	var look := spot - here
	var far := look.length()
	aim = spot
	locked = Vector2.INF
	if far < 0.2:
		return
	if pick == 0:
		# The further back he draws it, the further out the loop goes.
		far = lerpf(1.6, maxf(2.0, room.reach_now()), maxf(pull, TAP))
		aim = here + look.normalized() * far
	var reach: float = room.reach_now() + 0.35 if pick == 0 else 10.0
	var best := CATCH
	var found := ""
	var things := []
	for i in room.crates.size():
		var c: Dictionary = room.crates[i]
		if room.things.alive(c):
			var p: Vector3 = room.sim.body_pos(c.body)
			# A shot is for the big ones first. The loop takes anything.
			things.append(["c%d" % i, Vector2(p.x, p.z), 0.07 if c.has("small") and pick in [1, 3] else 0.0])
	if pick != 1:
		for i in room.posts.size():
			things.append(["p%d" % i, room.posts[i].p, 0.02])
	for it in things:
		var v: Vector2 = it[1] - here
		if v.length() < 0.5 or v.length() > reach:
			continue
		# Near him a body covers more of his view, and things at the distance he looks count first.
		var off: float = maxf(0.0, absf(v.angle_to(look)) - 0.25 / v.length()) + it[2] + 0.016 * absf(v.length() - far)
		if it[0] == _on:
			off -= LEAVE - CATCH
		if off < best:
			best = off
			found = it[0]
			locked = it[1]
			aim = it[1]
	if found != _on and found != "":
		room.snd.once("clip_on", -22.0, 2.0)
	_on = found

func _ready_up(out: Dictionary, l_hit: bool, on: bool, r_up: bool, delta: float) -> void:
	if not on:
		_pressed = 0.0
	if on and l_hit:
		# Left: he puts it away.
		_eat = true
		_spent = true
		aiming = false
		_send = false
		out.cancel = true
		return
	if r_up and not _spent and not _had:
		_send = true
		_out = false
		pull = maxf(pull, TAP)
	if not (on and not _had or _send):
		return
	_t += delta
	if pick == 0:
		if _send and _out:
			_send = room.state in ["draw", "fly"]
			return
		out.e = true
		if _send and room.state == "draw" and _t > 0.2:
			out.e = false
			_out = true
			# Sent at what his last hooked loop already holds, his hand takes that loop back instead.
			if _back_off_belt():
				out.c = true
				out.e = true
				_send = false
	else:
		out.r = true
		out.wait = not _send
		if room.moves.mode == "fly":
			_send = false

# With something on his cable.
func _hold(out: Dictionary, l: bool, l_hit: bool, r_up: bool, spot: Vector2, delta: float) -> void:
	var loop: bool = room.moves.mode != "stuck"
	_t += delta
	if tugging or r_up and _had:
		way = _toward(spot)
	if r_up and _had and not _spent:
		out["fling"] = way * maxf(pull, TAP)
	if not _r:
		_pressed = 0.0
	if tugging and l_hit:
		_spent = true
		_eat = true
		return
	if not loop:
		out.l = l and not _eat
		_eat = l
		return
	if l_hit:
		_down = 0.0
	elif _down >= 0.0:
		_down += delta
		held = clampf((_down - 0.1) / (HOLD - 0.1), 0.0, 1.0)
		if not l:
			out.drop = true
			_down = -1.0
		elif _down >= HOLD:
			out.c = true
			_down = -1.0
	_eat = _eat or l

# From what he holds to where he looks.
func _toward(spot: Vector2) -> Vector2:
	var it: Dictionary = room.caught()
	var from: Vector2 = room.pos()
	if it.has("i"):
		var b: Vector3 = room.sim.body_pos(room.crates[it.i].body)
		from = Vector2(b.x, b.z)
	var d := spot - from
	return d.normalized() if d.length() > 0.5 else (spot - room.pos() as Vector2).normalized()

func _back_off_belt() -> bool:
	if room.clips.is_empty():
		return false
	var spot: Vector3 = room._spot(room.clips[-1].h)
	return Vector2(spot.x, spot.z).distance_to(aim) < 0.8
