extends Node3D
# What a throw of the loop does in the game. The rope arm (arm.gd) makes the throw and draws the
# cable; this decides where it goes, what it catches, and what winding it in does.
#   The slingshot: hold the cable button, pull back, let go. Further back throws further.
#   A quick tap throws straight at what you point at.
#   Once it has caught something, hold the button to wind in: you go to anything solid, and
#   anything light comes to you. A tap lets go.
const T := preload("res://scripts/tune.gd")
const SIDE := 20.0 # a pull shorter than this, in pixels, is a tap

var game: Node
# off, ready (pulling back), out (in the air), stuck (round something), held (something in your grip)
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
var caught_by_spot := {}
# Things you have thrown: {"e", "v", "t"}
var flung: Array = []
const LIGHT := ["scrapper", "gunner", "drone", "dummy", "mover", "barrel"]
var _mark: Node3D
var _arm: Node3D
var _time := 0.0
var _down := 0.0
var _quick := 0.0
var _flying := 0.0

func _ready() -> void:
	_mark = Node3D.new()
	add_child(_mark)

func arm() -> Node3D:
	return game.player.arm

# The loop is wound on his own back reel, so it never costs walking distance.
func taken() -> float:
	return 0.0

func drop() -> void:
	if state == "held" and is_instance_valid(what.e) and not what.e.dead:
		_put_down(what.e)
	if state != "off" and arm():
		arm().release()
	auto = false
	state = "off"
	what = {}
	zip = false
	power = 0.0

# pressed: the cable button. want: where the slingshot is asked to throw, from you; zero for a tap.
func control(pressed: bool, want: Vector2, delta: float) -> void:
	_time += delta
	wait -= delta
	_move_flung(delta)
	_down = _down + delta if pressed else 0.0
	if pressed and not held:
		if state == "held":
			fling()
		elif state == "off" and wait <= 0.0:
			state = "ready"
			pull = Vector2.ZERO
			power = 0.0
			game.sfx.play("click", -8.0, 0.8)
	elif not pressed and held:
		if state == "ready" and _quick <= 0.0:
			if power > 0.06:
				_throw()
			elif _was_down < 0.3:
				launch()
			else:
				drop()
		elif state == "stuck" and _was_down < 0.2:
			drop()
			game.sfx.play("click", -4.0, 0.7)
	_was_down = _down
	held = pressed
	match state:
		"ready":
			if _quick > 0.0:
				_quick -= delta
				if _quick <= 0.0:
					_let_go()
			else:
				pull = want
				power = clampf(want.length() / reach_now(), 0.0, 1.0)
				_aim_at(game.player.pos2 + want.limit_length(reach_now()))
			arm().draw_back(maxf(power, 0.15))
		"out":
			_flying += delta
			_follow_mark()
			if arm().action in ["bite", "hold"]:
				_bite()
			elif arm().action in ["lie", "home", ""] and _flying > 0.1:
				drop()
		"stuck":
			_follow_mark()
			_keep_hold()
		"held":
			_follow_mark()
			_carry(delta)
var _was_down := 0.0

# One press: throw at whatever you point at, or let go of it, or throw what you hold.
func launch() -> void:
	if state == "held":
		fling()
	elif state == "stuck" or state == "out":
		drop()
		game.sfx.play("click", -4.0, 0.7)
	elif wait <= 0.0:
		var p: Node3D = game.player
		var best := _target(p.aim)
		if best.is_empty():
			_aim_at(p.pos2 + p.aim * clampf(p.aim_far, 2.0, reach_now()))
		else:
			_aim_at(best.p)
		state = "ready"
		power = clampf(spot.distance_to(p.pos2) / reach_now(), 0.25, 1.0)
		_quick = 0.09
		arm().draw_back(power)

func _let_go() -> void:
	_quick = 0.0
	_throw()

func _grab(e: Node) -> void:
	state = "held"
	what = {"kind": "foe", "e": e}
	auto = false
	grip = float(T.v.grip_time)
	e.trip()
	e.grabbed = true
	e.vel = Vector2.ZERO
	game.player.reel_spent = true
	game.sfx.play("clank", -2.0, 0.7)
	game.camera_kick(-game.player.aim * 0.2, 0.2)
	game.hud.say("GOT IT   PRESS AGAIN TO THROW" if game.touch.active else "GOT IT   PRESS THE WHEEL TO THROW", 1.2)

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
	_place(e, e.pos2.lerp(p.pos2 + p.aim * (0.75 + e.radius), minf(1.0, delta * 22.0)))
	e.rotation.y = atan2(-p.aim.x, -p.aim.y) + sin(_time * 30.0) * 0.06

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
	flung.append({"e": e, "v": game.player.aim * float(T.v.fling_speed), "t": 0.0})
	wait = 0.25
	game.sfx.play("dash", -2.0, 0.8)
	game.camera_kick(game.player.aim * 0.35, 0.25)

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
	var t: float = _tall_ray(from, at)
	if t < 1.0:
		at = from.lerp(at, maxf(0.0, t - 0.4 / maxf(0.4, from.distance_to(at))))
	spot = at
	caught_by_spot = {}
	var best := float(T.v.throw_catch)
	for c in _holds():
		var far: float = c.p.distance_to(at) - c.r
		if far < best and not game.level._tall_between(from, c.p, -1):
			best = far
			caught_by_spot = c

func _throw() -> void:
	state = "out"
	_flying = 0.0
	what = caught_by_spot.duplicate()
	wait = 0.35
	var at := Vector3(spot.x, 0.1, spot.y)
	if not what.is_empty():
		_follow_mark()
		at = _mark.global_position
	arm().let_go(at, _mark if not what.is_empty() else null)
	arm().catch_r = what.get("size", 0.13)
	# It is fired, not tossed: a clack of the rollers, a flash at the fist and a kick.
	var hard: float = 0.5 + 0.5 * power
	game.sfx.play("clank", -3.0, 1.7)
	game.sfx.play("dash", -1.0, 1.5)
	game.sfx.play("cord", -4.0, 1.6)
	game.camera_kick(-game.player.aim * 0.45 * hard, 0.22 * hard)
	game.fx.light(game.player.hand(), Color(1.0, 0.75, 0.4), 3.0 * hard, 5.0, 0.08)

# How far along a throw gets before something taller than him stops it, 0 to 1.
func _tall_ray(a: Vector2, b: Vector2) -> float:
	var first := 1.0
	for i in game.level.walls.size():
		if not game.level.low[i]:
			first = minf(first, game.level._slab(a, b - a, game.level.walls[i]))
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
	if z.info.get("light", false) or z.info.get("loop", false):
		for b in z.blocks:
			if not b.held:
				found.append({"kind": "block", "p": b.p, "r": 0.7, "size": 0.9, "b": b})
	for e in game.enemies:
		if not e.dead and not e.grabbed:
			found.append({"kind": "foe", "p": e.pos2, "r": e.radius, "size": clampf(e.radius * 0.8, 0.25, 0.8), "e": e})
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
		var s: float = off * 12.0 + point.distance_to(c.p) * 0.35 - (2.0 if c.kind in ["ring", "pulley"] else 0.0)
		if s < score and not game.level._tall_between(from, c.p, -1):
			score = s
			best = c
	return best

func _follow_mark() -> void:
	if not what.is_empty():
		_mark.global_position = _hold_point()

func _bite() -> void:
	# It may have walked out from under the loop while that was in the air.
	if what.is_empty() or what.kind == "foe" and (not is_instance_valid(what.e) or what.e.dead or what.e.grabbed or what.e.pos2.distance_to(spot) > float(T.v.throw_catch) + what.e.radius + 0.8):
		what = {}
		arm().catching(null, 0.13)
		drop()
		return
	state = "stuck"
	auto = what.kind == "foe" and what.e.type in LIGHT
	game.sfx.play("clank", -1.0, 0.9)
	var at := _hold_point()
	game.fx.spray(at, Vector3.UP, Color(1.0, 0.75, 0.35), 14, 7.0, 1.0, 0.25)
	if what.kind == "foe":
		what.e.stagger = maxf(what.e.stagger, 0.5)
		if what.e.type != "barrel":
			game.zap(what.e, what.e.pos2)
	if not auto:
		game.hud.say("CAUGHT   HOLD THROW TO WIND IN" if game.touch.active else "CAUGHT   HOLD THE WHEEL BUTTON TO WIND IN", 0.9)

func _hold_point() -> Vector3:
	match what.get("kind", ""):
		"foe":
			if is_instance_valid(what.e) and not what.e.dead:
				return Vector3(what.e.pos2.x, 0.8, what.e.pos2.y)
			return _mark.global_position
		"pulley":
			return game.puzzle.handle(what.q)
		"block":
			return Vector3(what.b.p.x, 0.7, what.b.p.y)
		"ring":
			return Vector3(what.p.x, what.high, what.p.y)
	return _mark.global_position

func _keep_hold() -> void:
	length = game.player.pos2.distance_to(Vector2(_mark.global_position.x, _mark.global_position.z))
	if what.kind == "foe" and (not is_instance_valid(what.e) or what.e.dead):
		drop()
	elif not zip and length > reach_now() * 1.5:
		drop()

# Reeling with the line out. Returns the speed it gives you, or INF if the line is not in use.
func winch(delta: float) -> Vector2:
	if state == "out":
		return Vector2.ZERO
	if state != "stuck":
		return Vector2.INF
	var p: Node3D = game.player
	var at := _hold_point()
	var to: Vector2 = Vector2(at.x, at.z) - p.pos2
	var far := to.length()
	var dir := to / maxf(far, 0.01)
	if what.kind == "foe" and what.e.type in LIGHT:
		var e: Node3D = what.e
		e.stagger = 0.5
		var tug := 20.0 if auto else 12.0
		e.vel = Vector2.ZERO
		if e.type == "barrel":
			e.pos2 = game.level.resolve(e.pos2 - dir * minf(tug * delta, maxf(0.0, far - 1.3)), e.radius, true)
			e.position = Vector3(e.pos2.x, e.height, e.pos2.y)
		elif e.practice():
			e.home -= dir * minf(tug * delta, maxf(0.0, far - 1.3))
		else:
			var next: Vector2 = game.level.resolve(e.pos2 - dir * tug * delta, e.radius, true)
			e.pos2 = next
		if far < 1.5:
			_grab(e)
		return Vector2.ZERO
	if what.kind == "pulley":
		game.puzzle.wind(what.q, delta)
		if what.q.live and what.q.kind == "bridge":
			drop()
			p.reel_spent = true
		return Vector2.ZERO
	if what.kind == "block":
		if far < 1.5:
			return Vector2.ZERO
		game.puzzle.drag(what.b, -dir * float(T.v.tow_speed) * 1.3 * delta)
		return Vector2.ZERO
	zip = true
	if far < (0.9 if what.kind == "ring" else 1.25):
		# Let go at the top and carry on over the edge.
		drop()
		p.reel_spent = true
		p.hop = 0.28
		p.hop_dir = dir
		return dir * float(T.v.zip_speed) * 0.5
	return dir * float(T.v.zip_speed)

# Held down with something on the loop: wind in.
func winding() -> bool:
	return state == "stuck" and held and _down > 0.16

func cancel() -> void:
	if state == "ready":
		drop()
		wait = 0.2

func draw() -> void:
	pass
