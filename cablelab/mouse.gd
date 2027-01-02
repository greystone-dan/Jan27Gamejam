extends RefCounted
# The mouse, turned into what he does. Two buttons and the wheel do everything:
#   left:                    swings the club; held, the long swing
#   right, drag, let go:     a slingshot. He shoots or throws what is picked the other way from the drag,
#                            harder the farther it is pulled. Without a drag it goes at the pointer
#   something on his cable:  right, drag, let go flings it the way you drag, or him to a post.
#                            Right held still winds it in, left lets go, left held hooks a loop to his belt
#   wheel:                   picks the loop or one of the gun's tips
# read() takes the raw buttons and gives main.gd and moves.gd the same orders a test script gives.
const PICKS := ["loop", "ram", "magnet", "charge"]
const HOLD := 0.26               # left held this long on a caught loop hooks it to his belt
const DEAD := 16.0               # pixels of a 900 high screen before a press is a drag
const FULL := 250.0              # and for a full pull
const TILT := 1.23               # the floor is seen at a slant: up and down the screen counts for more
const TAP := 0.4                 # how hard a press without a drag shoots

var room: Node3D
var pick := 1
var rolled := 9.0                # seconds since the wheel last turned, for the picker on screen
var aiming := false              # right is held to shoot or throw
var tugging := false             # right is held, and dragged, with something caught
var held := 0.0                  # how far through the hold that hooks a loop, 0 to 1
var from := Vector2.ZERO         # where right went down, on the screen
var at := Vector2.ZERO           # and where the pointer is
var pull := 0.0                  # how far it is pulled, 0 to 1
var way := Vector2.ZERO          # the way it will go, on the floor
var aim := Vector2.ZERO          # the spot on the floor it will go to
var left_from := Vector2.ZERO    # where left went down
var locked := Vector2.INF        # the thing that is in line for it, if any

var dragged_left := true         # a test without a real pointer turns this off
var _l := false
var _r := false
var _eat := false                # this left press has been used
var _spent := false              # and this right press
var _dragged := false
var _send := false               # a shot or throw is asked for, and goes as soon as he is ready
var _had := false                # something was on his cable when right went down
var _out := false                # the loop has left his hand since it was asked for
var _t := 0.0
var _down := -1.0
var _notch := 0

func choose(k: int) -> void:
	k = posmod(k, PICKS.size())
	rolled = 0.0
	if k == pick:
		return
	pick = k
	_send = false
	_t = 0.0
	if k > 0:
		room.moves.fit(k - 1)
	room.snd.once("clip_on", -14.0, 1.4)

# `pointer` is where the mouse is on the screen, `spot` what is under it on the floor.
func read(l: bool, r: bool, wheel: int, pointer: Vector2, spot: Vector2, delta: float) -> Dictionary:
	rolled += delta
	if wheel != 0 and not tugging:
		choose(pick + wheel)
	at = pointer
	var l_hit := l and not _l
	var r_hit := r and not _r
	var r_up := _r and not r
	_l = l
	_r = r
	if not l:
		_eat = false
	var caught: bool = room.state in ["hooked", "clip"] or room.moves.mode == "stuck"
	if l_hit:
		left_from = pointer
	if r_hit:
		from = pointer
		_spent = false
		_dragged = false
		_had = caught
		_send = false
		_notch = 0
		_t = 0.0
	# The press that shot it is not the one that pulls on it.
	var on := r and not _spent
	if on:
		_pull(spot, caught and _had)
	var out := {"l": false, "r": false, "e": false, "c": false, "tip": 0, "wait": true, "haul": false, "drop": false, "cancel": false}
	if not _send:
		aiming = on and not _had
	tugging = on and _had and caught and _dragged
	held = 0.0
	if caught:
		if _send:
			_send = false
			aiming = false
		_hold(out, l, l_hit, on, r_up, delta)
	else:
		_down = -1.0
		_ready_up(out, l_hit, on, r_up, delta)
		if not on and not _send:
			out.l = l and not _eat
	out["aim"] = aim if aiming or _send else spot
	out["pull"] = pull
	# How far left has been dragged, in heights of the screen: a heavy blow.
	out["drag"] = (pointer - left_from) / 900.0 if l and dragged_left else Vector2.ZERO
	return out

# How far back it is drawn, and so where it will go.
func _pull(spot: Vector2, tug: bool) -> void:
	var d := at - from
	_dragged = _dragged or d.length() > DEAD
	pull = clampf((d.length() - DEAD) / (FULL - DEAD), 0.0, 1.0) if _dragged else 0.0
	# A tick for every notch of the reel as the cable is drawn back.
	var n := int(pull * 9.0)
	if n != _notch:
		room.snd.once("clip_on", -24.0 + 8.0 * pull, 1.5 + 0.7 * pull)
		_notch = n
	locked = Vector2.INF
	if not _dragged or d.length() < 1.0:
		aim = spot
		return
	way = Vector2(d.x, d.y * TILT).normalized() * (1.0 if tug else -1.0)
	if tug:
		return
	var here: Vector2 = room.pos()
	var reach: float = room.reach_now()
	var far: float = lerpf(1.8, maxf(1.8, reach), pow(pull, 0.8)) if pick == 0 else 9.5
	aim = here + way * far
	# Whatever stands close to that line is what he means.
	var best := 0.21
	var things := []
	for c in room.crates:
		if not room.things.alive(c):
			continue
		var p: Vector3 = room.sim.body_pos(c.body)
		things.append(Vector2(p.x, p.z))
	if pick != 1:
		for p in room.posts:
			things.append(p.p)
	for p in things:
		var v: Vector2 = p - here
		var along := v.dot(way)
		if along < 0.6 or v.length() > (reach + 0.35 if pick == 0 else 10.0) or pick == 0 and absf(along - far) > 2.4:
			continue
		var off := absf(v.angle_to(way)) + 0.012 * along + (0.03 * absf(along - far) if pick == 0 else 0.0)
		if off < best:
			best = off
			locked = p
			aim = p

func _ready_up(out: Dictionary, l_hit: bool, on: bool, r_up: bool, delta: float) -> void:
	if on and l_hit or r_up and _dragged and pull <= 0.0 and not _spent:
		# Left, or letting it back to where it began: he puts it away.
		_eat = l_hit
		_spent = true
		aiming = false
		_send = false
		out.cancel = true
		return
	if r_up and not _spent and not _had:
		_send = true
		_out = false
		if not _dragged:
			pull = TAP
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
func _hold(out: Dictionary, l: bool, l_hit: bool, on: bool, r_up: bool, delta: float) -> void:
	var loop: bool = room.moves.mode != "stuck"
	_t += delta
	if r_up and _had and _dragged and not _spent and pull > 0.0:
		out["fling"] = way * pull
	out.haul = on and _had and not _dragged and _t > 0.22
	out.r = out.haul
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

func _back_off_belt() -> bool:
	if room.clips.is_empty():
		return false
	var spot: Vector3 = room._spot(room.clips[-1].h)
	return Vector2(spot.x, spot.z).distance_to(aim) < 0.8
