extends RefCounted
# The mouse, turned into what he does. Two buttons and the wheel do everything:
#   nothing held:            left swings the club; hold it for the long swing
#   right held:              he aims what is picked; left sends it; letting go of right puts it away
#   something on his cable:  right winds it in, left lets go, left held hooks a loop to his belt
#   wheel:                   picks the loop or one of the gun's tips
# read() takes the raw buttons and gives main.gd and moves.gd the same orders a test script gives.
const PICKS := ["loop", "ram", "magnet", "charge", "grab"]
const HOLD := 0.26               # left held this long on a caught loop hooks it to his belt

var room: Node3D
var pick := 1
var rolled := 9.0                # seconds since the wheel last turned, for the picker on screen
var aiming := false
var held := 0.0                  # how far through the hold that hooks a loop, 0 to 1

var _l := false
var _r := false
var _eat := false                # this left press has been used
var _send := false               # a shot or throw is asked for, and goes as soon as he is ready
var _gone := false               # the loop has been thrown on this hold of right
var _t := 0.0
var _down := -1.0
var _since := 0.0                # how long something has been on his cable

func choose(k: int) -> void:
	k = posmod(k, PICKS.size())
	rolled = 0.0
	if k == pick:
		return
	pick = k
	_send = false
	_gone = false
	_t = 0.0
	if k > 0:
		room.moves.fit(k - 1)
	room.snd.once("clip_on", -14.0, 1.4)

func read(l: bool, r: bool, wheel: int, delta: float) -> Dictionary:
	rolled += delta
	if wheel != 0:
		choose(pick + wheel)
	var l_hit := l and not _l
	var r_up := _r and not r
	_l = l
	_r = r
	if not l:
		_eat = false
	var out := {"l": false, "r": false, "e": false, "c": false, "tip": 0, "wait": true, "haul": false, "drop": false, "cancel": false}
	var at: String = room.moves.mode
	var loop: bool = room.state in ["hooked", "clip"]
	aiming = false
	held = 0.0
	if loop or at == "stuck":
		_since += delta
		_send = false
		if loop:
			# Right held through the throw winds in once it has bitten and he has set his feet.
			out.haul = r and _since > 0.3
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
			_gone = true
		else:
			out.r = r
			out.l = l
			_eat = l
		return out
	_since = 0.0
	_down = -1.0
	if not r:
		if r_up and not _send:
			out.cancel = true
		_gone = false
		_t = 0.0
	if r or _send:
		aiming = r
		_t += delta
		if l_hit:
			_send = true
			_eat = true
		if pick == 0:
			if room.state in ["lie", "home"]:
				_gone = _gone and not (r and room.state == "home" and room.loop_len < 2.5)
			elif _gone and room.state == "" and room._grab >= 1.0:
				_gone = false
				_t = 0.0
			out.e = not _gone
			if _send and room.state == "draw" and _t > 0.2:
				if _back_off_belt():
					out.c = true
				_send = false
				_gone = true
				out.e = out.c
		else:
			out.r = true
			out.wait = not _send
			if at == "fly":
				_send = false
		return out
	out.l = l and not _eat
	return out

# Sent at what his last hooked loop already holds, his hand takes that loop back instead.
func _back_off_belt() -> bool:
	if room.clips.is_empty():
		return false
	var spot: Vector3 = room._spot(room.clips[-1].h)
	return Vector2(spot.x, spot.z).distance_to(room.aim_at) < 0.8
