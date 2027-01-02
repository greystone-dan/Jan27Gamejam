extends RefCounted
const T := preload("res://scripts/tune.gd")
# Whatever moves through smoke takes some of it along: the swung cable cuts a channel and drags curls after it,
# the thrown loop bores through, and robots, wreckage and loose things trail it behind them.
# Costs nothing unless there is smoke about. main.gd calls step() once a frame.
const MOST := 16          # shoves a frame, the cable's first; half as many where smoke is only cards
# Along the cable from his hand to the far end of the loop: the near part moves too little to matter.
const ALONG := [0.3, 0.48, 0.64, 0.8, 0.96]

var game: Node
var _cable := PackedVector3Array()    # where those points were
var _loop: Variant = null
var _stood := {}                      # where each robot was
var _count := 0
var _most := MOST
# Gusts let go behind a fast pass: each rolls on by itself for a moment, and that is what billows.
var _gusts: Array[Dictionary] = []

func step(delta: float) -> void:
	var fx: Node3D = game.fx
	var much := float(T.v.smoke_stir)
	if much <= 0.0 or delta < 0.0001 or not fx.smoky():
		_cable.clear()
		_loop = null
		_stood.clear()
		_gusts.clear()
		return
	_count = 0
	_most = MOST if fx.air else MOST / 2
	_swing(fx, delta, much)
	_throw(fx, delta, much)
	_bodies(fx, delta, much)
	_things(fx, much)
	_roll(fx, delta)

func _gust(at: Vector3, v: Vector3, wide: float) -> void:
	if _gusts.size() >= 12:
		_gusts.pop_front()
	_gusts.append({"p": at, "v": v, "wide": wide, "left": 0.3})

func _roll(fx: Node3D, delta: float) -> void:
	for i in range(_gusts.size() - 1, -1, -1):
		var q := _gusts[i]
		q.left -= delta
		if q.left <= 0.0:
			_gusts.remove_at(i)
			continue
		var to: Vector3 = q.p + q.v * delta
		# The cards of the simple version coast by themselves.
		if fx.air:
			fx.stir(q.p, to, q.v, q.wide)
		q.p = to
		q.v *= exp(-delta * 7.0)
		q.wide += delta * 0.9

func _swing(fx: Node3D, delta: float, much: float) -> void:
	var club: Object = game.club
	if not club.busy() or club.p.size() != club.N:
		_cable.clear()
		return
	var now := PackedVector3Array()
	for k: float in ALONG:
		now.append(club.p[int(club.N * 0.5 * k)])
	if _cable.size() == now.size():
		for i in now.size():
			var v := (now[i] - _cable[i]) / delta
			var fast := v.length()
			if fast > 3.0:
				fx.stir(_cable[i], now[i], v.limit_length(22.0) * 0.72 * much, 0.3 + 0.06 * i, clampf((fast - 6.0) / 14.0, 0.0, 1.0) * much)
				_count += 1
				if i >= 2 and fast > 8.0:
					_gust(now[i], v.limit_length(16.0) * 0.5 * much + Vector3.UP * 0.6, 0.3 + 0.04 * i)
	_cable = now

func _throw(fx: Node3D, delta: float, much: float) -> void:
	var hook: Object = game.hook
	if hook.state != "out":
		_loop = null
		return
	var at: Vector3 = hook._head
	if _loop != null and (_loop as Vector3).distance_to(at) < 3.0:
		var v: Vector3 = (at - _loop) / delta
		if v.length() > 3.0:
			fx.stir(_loop, at, v.limit_length(16.0) * 0.6 * much, 0.34, 0.5 * much)
			_count += 1
	_loop = at

func _bodies(fx: Node3D, delta: float, much: float) -> void:
	var stood := {}
	for who: Node3D in [game.player] + game.enemies:
		var at := who.global_position
		at.y = 0.75 + (maxf(0.0, at.y - float(who.height)) if who != game.player else at.y)
		stood[who] = at
		if not _stood.has(who) or _count >= _most:
			continue
		var v: Vector3 = (at - _stood[who]) / delta
		var fast := v.length()
		if fast < 1.0 or fast > 60.0:
			continue
		# A walk parts the smoke; somebody knocked through it drags a tail behind him.
		var hard := clampf((fast - 4.0) / 8.0, 0.0, 1.0)
		fx.stir(_stood[who], at, v.limit_length(15.0) * lerpf(0.9, 0.75, hard) * much, 0.46 + 0.12 * hard, 0.35 * hard * much)
		_count += 1
		if hard > 0.3:
			_gust(at, v.limit_length(12.0) * 0.45 * much, 0.4)
	_stood = stood

func _things(fx: Node3D, much: float) -> void:
	for n: Node in game.get_tree().get_nodes_in_group("loose"):
		if _count >= _most:
			return
		if n is RigidBody3D and not n.sleeping:
			var v: Vector3 = n.linear_velocity
			if v.length_squared() > 9.0:
				var at: Vector3 = n.global_position
				fx.stir(at - v * 0.02, at, v.limit_length(14.0) * 0.6 * much, 0.3)
				_count += 1
