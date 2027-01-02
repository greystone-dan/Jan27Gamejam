extends Node
# The referee of a melee: who he is locked on to, whose turn it is to attack, who is stunned,
# how long the run of hits is, and how full the overload and the guard are. club.gd does the swinging.
const B := preload("res://scripts/build.gd")
const UI := preload("res://scripts/ui.gd")
const T := preload("res://scripts/tune.gd")
const SEE := 15.0
const STUN := 3.0
const FINISHERS := ["fin_1", "fin_2", "fin_3"]
const CYAN := Color(0.45, 1.0, 0.92)
const AMBER := Color(1.0, 0.72, 0.25)
const RED := Color(1.0, 0.28, 0.16)

var game: Node
# Locked on to this one.
var target: Node3D = null
# Being finished off.
var victim: Node3D = null
var hits := 0
var _locked := false
var hits_for := 0.0
var title := ""
var title_for := 0.0
# Both run from 0 to 1.
var overload := 0.0
var guard := 1.0
var _guard_rest := 0.0
# Slow motion, seconds left.
var slow := 0.0
var _turns := {}   # who may attack, and for how long that holds
var _rest := 0.0   # a breath between one attack and the next
var _next_fin := 0
var _spin := 0.0
var _key: OmniLight3D
var _key_folk: OmniLight3D

static func ok(e: Variant) -> bool:
	return is_instance_valid(e) and not e.dead and not e.is_queued_for_deletion()

static func foe(e: Variant) -> bool:
	return ok(e) and e.type != "barrel"

func step(delta: float) -> void:
	_shudder()
	_show(delta)
	if Time.get_ticks_msec() >= game.freeze_until:
		_rock(delta)
	_spin += delta
	hits_for -= delta
	title_for -= delta
	slow = maxf(0.0, slow - delta)
	if hits_for <= 0.0:
		hits = 0
	_guard_rest -= delta
	if _guard_rest <= 0.0:
		guard = minf(1.0, guard + delta * 0.3)
	if not ok(victim) or not finishing():
		victim = null
	if _locked and not foe(target):
		# That one is done. On to the next.
		target = _nearest(SEE * 0.7)
	elif _locked and target.pos2.distance_to(game.player.pos2) > SEE * 1.3:
		target = null
	_locked = target != null
	_take_turns(delta)
	for e in game.enemies.duplicate():
		if not ok(e):
			continue
		e.daze = maxf(0.0, e.daze - delta * 0.1)
		if e.stun > 0.0:
			e.stun -= delta
			if e.stun <= 0.0:
				e.daze = 0.0
		if e.hurled > 0.0:
			_bowl(e, delta)

# A lamp on him and whoever he is fighting, from the camera's side, so that they never vanish into the
# dark. It shines on fighters alone: the floor and walls keep their shadows.
# People wear near black, so they have a stronger one of their own.
const FIGHTERS := 1 << 18
const FOLK := 1 << 17
func _show(delta: float) -> void:
	if not is_instance_valid(_key):
		_key = B.lamp(game.world, Color(1.0, 0.9, 0.78), 0.0, 5.5, Vector3.ZERO)
		_key.light_cull_mask = FIGHTERS
		_key.omni_attenuation = 0.8
		_key_folk = B.lamp(_key, Color(1.0, 0.9, 0.78), 0.0, 5.5, Vector3.ZERO)
		_key_folk.light_cull_mask = FOLK
		_key_folk.omni_attenuation = 0.8
		for l: OmniLight3D in [_key, _key_folk]:
			l.light_volumetric_fog_energy = 0.0
	var who: Node3D = target if foe(target) else (_nearest(4.5) if game.club.combo.move != "" else null)
	var want := 0.0
	if who:
		want = float(T.v.fight_light)
		_tag(game.player)
		for e in game.enemies:
			if ok(e) and e.pos2.distance_to(game.player.pos2) < 7.0:
				_tag(e)
		var mid: Vector2 = game.player.pos2 + (who.pos2 - game.player.pos2).limit_length(4.0) * 0.5
		var at := Vector3(mid.x, 1.0, mid.y)
		at += (game.camera.global_position - at).normalized() * 2.8
		_key.position = at if _key.light_energy < 0.05 else _key.position.lerp(at, 1.0 - exp(-delta * 9.0))
	_key.light_energy = lerpf(_key.light_energy, want, 1.0 - exp(-delta * 6.0))
	_key_folk.light_energy = _key.light_energy * 9.0
	_key.visible = _key.light_energy > 0.02 and not B.lamps_off

func _tag(who: Node3D) -> void:
	if who.has_meta("fighter"):
		return
	who.set_meta("fighter", true)
	_mark_as(who, FIGHTERS)
	if who != game.player and who.who != "" and is_instance_valid(who.rig.h):
		# A person's body lives beside the blood, not under them.
		_mark_as(who.rig.h, FOLK)

func _mark_as(top: Node, layer: int) -> void:
	for m: GeometryInstance3D in top.find_children("*", "GeometryInstance3D", true, false):
		m.layers |= layer

func gone(e: Node3D) -> void:
	if target == e:
		target = null
	if victim == e:
		victim = null
	if game.club.mark == e:
		game.club.mark = null

# ---------------- lock-on ----------------

func toggle() -> void:
	if foe(target):
		target = null
		_locked = false
		game.sfx.play("click", -8.0, 0.7)
		return
	var best := INF
	for e in game.enemies:
		if not foe(e) or not _seen(e):
			continue
		var to: Vector2 = e.pos2 - game.player.pos2
		if to.length() > SEE:
			continue
		var score := absf(game.player.aim.angle_to(to)) * 2.5 + to.length() * 0.5 + (100.0 if e.practice() else 0.0)
		if score < best:
			best = score
			target = e
	_locked = target != null
	if target:
		game.sfx.play("click", -4.0, 1.6)
	else:
		game.hud.say("NOTHING TO LOCK ON TO", 0.8)

# The next one round, clockwise on screen.
func cycle(way: int) -> void:
	if not foe(target):
		return
	var here: float = (target.pos2 - game.player.pos2).angle()
	var real := around(SEE) > 0
	var best := INF
	var found := target
	for e in game.enemies:
		if e == target or not foe(e) or e.pos2.distance_to(game.player.pos2) > SEE or not _seen(e) or (real and e.practice()):
			continue
		var far := wrapf(((e.pos2 - game.player.pos2).angle() - here) * way, 0.0, TAU)
		if far < best:
			best = far
			found = e
	if found != target:
		target = found
		game.sfx.play("click", -5.0, 1.8)

func _seen(e: Node3D) -> bool:
	return game.level.ray(game.player.pos2, e.pos2) > 0.99 or e.pos2.distance_to(game.player.pos2) < 3.0

# A practice dummy only if there is nobody real.
func _nearest(within: float) -> Node3D:
	var found: Node3D = null
	var best := INF
	for e in game.enemies:
		if not foe(e):
			continue
		var far: float = e.pos2.distance_to(game.player.pos2)
		var score := far + (100.0 if e.practice() else 0.0)
		if far < within and score < best and _seen(e):
			best = score
			found = e
	return found

# Locked on, he faces his target whatever the mouse does. Clicking right on someone else moves the lock.
func steer(input: Dictionary) -> void:
	if not foe(target) or input.get("throw", false) or game.hook.state in ["ready", "held"]:
		return
	if input.get("whip", false) and not game.using_pad and not game.touch.active and input.aim.length() > 1.01:
		var at: Vector2 = game.player.pos2 + input.aim
		for e in game.enemies:
			if e != target and foe(e) and e.pos2.distance_to(at) < e.radius + 0.5 and target.pos2.distance_to(at) > target.radius + 0.6:
				target = e
				game.sfx.play("click", -5.0, 1.8)
				break
	var to: Vector2 = target.pos2 - game.player.pos2
	if to.length() > 0.2:
		input.aim = to.normalized() * maxf(1.02, to.length())
		input.far = to.length()

# ---------------- turns ----------------

# Only so many come at him at once. The rest circle and wait.
func turn(e: Node3D) -> bool:
	return _turns.has(e)

# More than one of them near enough to matter.
func crowded() -> bool:
	return finishing() or around(9.0) > 1

func around(far: float) -> int:
	var n := 0
	for e in game.enemies:
		if foe(e) and not e.practice() and e.pos2.distance_to(game.player.pos2) < far:
			n += 1
	return n

func attacking(e: Node3D) -> bool:
	return e.state in ["coil", "lunge", "windup", "charge", "butt", "tell", "swing", "recover"]

func _take_turns(delta: float) -> void:
	_rest -= delta
	for e in _turns.keys():
		if not ok(e):
			_turns.erase(e)
			continue
		_turns[e] -= delta
		var spent: bool = not attacking(e) and (e.cooldown > 0.6 or _turns[e] <= 0.0)
		if spent or e.stun > 0.0 or e.down > 0.0 or e.alt > 0.0:
			_turns.erase(e)
			_rest = maxf(_rest, float(T.v.crowd_gap) * randf_range(0.7, 1.3))
	if _rest > 0.0 or finishing() or _turns.size() >= int(T.v.crowd_most):
		return
	var best := INF
	var found: Node3D = null
	for e in game.enemies:
		if not ok(e) or _turns.has(e) or not e.type in ["scrapper", "loader", "gunner"] or e.cooldown > 0.0 or e.stagger > 0.0 or e.stun > 0.0 or e.down > 0.0:
			continue
		var far: float = e.pos2.distance_to(game.player.pos2)
		if far > (2.6 if e.type == "gunner" else 9.0):
			continue
		if far < best:
			best = far
			found = e
	if found:
		_turns[found] = 3.5
		_rest = float(T.v.crowd_gap)

# Seconds until this one's blow lands, or -1.
func warned(e: Node3D) -> float:
	return maxf(0.0, e.timer) if e.state in ["coil", "windup", "butt", "tell"] and e.stun <= 0.0 and e.down <= 0.0 else -1.0

# Whoever is about to hit him first.
func threat() -> Node3D:
	var soon := 1.0
	var found: Node3D = null
	for e in game.enemies:
		if not ok(e) or e.pos2.distance_to(game.player.pos2) > 6.0:
			continue
		var t := 0.0 if e.state in ["lunge", "charge", "swing"] else warned(e)
		if t >= 0.0 and t < soon:
			soon = t
			found = e
	return found

# ---------------- hits ----------------

func landed(e: Node3D, ev: Dictionary, heavy: bool) -> void:
	hits += 1
	hits_for = 2.4
	title = game.club.combo.title()
	title_for = 1.1
	charge(0.05 if not heavy else 0.08)
	if not ok(e) or e.type == "barrel":
		return
	var tough: float = {"loader": 2.4, "assembler": 3.0}.get(e.type, 1.0)
	daze(e, (0.34 if heavy else 0.17) * float(T.v.stun_rate) / tough)

func daze(e: Node3D, amount: float) -> void:
	if not foe(e) or e.stun > 0.0 or finishing():
		return
	e.daze += amount
	if e.daze >= 1.0:
		knock_silly(e)

func knock_silly(e: Node3D) -> void:
	e.daze = 1.0
	e.stun = STUN
	e.trip()
	game.sfx.play("servo", -3.0, 0.5)
	game.fx.spray(e.position + Vector3.UP, Vector3.UP, Color(0.6, 0.85, 1.0), 14, 6.0, 1.2, 0.35)

func charge(amount: float) -> void:
	var was := overload
	overload = minf(1.0, overload + amount * float(T.v.overload_rate))
	if was < 1.0 and overload >= 1.0:
		game.sfx.play("spawn", -6.0, 1.8)

# A body sent flying takes the legs from whoever it meets, and a wall hurts.
func _bowl(e: Node3D, delta: float) -> void:
	e.hurled -= delta
	var way: Vector2 = e.push.normalized()
	if e.push.length() < 2.5:
		return
	# Into a wall, whether he was on his feet, on his back or in the air.
	if e.push.length() > 5.0:
		var next: Vector2 = e.pos2 + way * (e.push.length() * delta + 0.06)
		var off: Vector2 = game.level.resolve(next, e.radius, e.alt > 1.0) - next
		if off.length() > 0.03 and -way.dot(off.normalized()) > 0.4:
			var n := off.normalized()
			var wall: Dictionary = game.level.strike(e.pos2, e.pos2 - n * (e.radius + 0.5), [])
			if wall.is_empty():
				wall = {"i": -1}
			wall.n = n
			splat(e, way, wall)
			return
	for o in game.enemies.duplicate():
		if o == e or not ok(o) or o.grabbed or o.pos2.distance_to(e.pos2) > o.radius + e.radius + 0.25:
			continue
		if (o.pos2 - e.pos2).dot(way) < 0.0 or o in e.bowled:
			continue
		e.bowled.append(o)
		o.push += way * 6.0 / o.mass
		o.flinch = way * 0.5
		game.fx.spray(o.position + Vector3.UP * 0.6, Vector3(way.x, 0.5, way.y), Color(1.0, 0.8, 0.45), 14, 10.0, 0.9, 0.25)
		game.sfx.play("clank", -1.0, 0.7, 0.1)
		daze(o, 0.3)
		if o.damage(18.0, way, 2.0):
			game._kill(o, way)
		else:
			o.fall(way, 1.3)

# Stopped by a wall while flying. The harder he was going, the more it hurts him and the wall.
func splat(e: Node3D, way: Vector2, wall := {}) -> void:
	var hard := clampf(e.push.length() / 11.0, 0.5, 1.6)
	e.hurled = 0.0
	e.push = -way * 2.5 * hard / e.mass
	e.flinch = -way * 0.5
	var n: Vector2 = wall.get("n", -way)
	var at: Vector3 = Vector3(e.pos2.x, maxf(0.6, e.alt + e.height * 0.6), e.pos2.y) - Vector3(n.x, 0, n.y) * e.radius
	var out := Vector3(n.x, 0.45, n.y)
	game.fx.spray(at, out, Color(1.0, 0.8, 0.45), int(26 * hard), 12.0, 1.0, 0.3)
	game.fx.spray(at, Vector3(0, 1, 0), Color(1.0, 0.9, 0.7), int(16 * hard), 9.0, 1.3, 0.35)
	game.fx.light(at + out * 0.3, Color(1.0, 0.8, 0.55), 3.0 * hard, 4.5, 0.1)
	for i in 3:
		game.fx.smoke(at + Vector3(randf() - 0.5, randf() * 0.6, randf() - 0.5), 0.9 + 0.4 * hard, 1.0, Color(0.42, 0.41, 0.39, 0.35))
	if not wall.is_empty():
		var kind: String = game.level.kind_of(wall.i)
		if kind != "metal":
			game.fx.debris(at, out, game.level.Cover.KINDS[kind].debris, int(12 * hard), 5.5, 0.8)
		game.level.damage(wall.i, Vector2(at.x, at.z), 70.0 * hard * sqrt(e.mass), way, n)
	game.sfx.play("boom", -8.0, 1.4)
	game.sfx.play("clank", -3.0, 0.5, 0.1)
	game.camera_kick(way * 0.3 * hard, 0.35 * hard)
	game._freeze(int(70 * hard))
	rattle(e)
	game.props.push(at, 1.6, 5.0 * hard)
	daze(e, 0.3 + 0.2 * hard)
	e.stagger = maxf(e.stagger, 0.8)
	if hard > 0.7 and e.alt <= 0.0 and e.down <= 0.0 and e.mass < 4.0 and not e.practice():
		e.fall(way, 1.2)
	if not e.practice() and e.hp > 14.0 * hard:
		e.damage(14.0 * hard, way, 0.0)

# Whoever is struck is knocked over with the blow and twisted round by it, then rocks back
# upright like something heavy on a spring. The first part shows at once, before the pause.
var _rocking := {}
func rock(e: Node3D, way: Vector2, side: float, hard: float) -> void:
	hard *= float(T.v.hit_rock) / (1.0 if e.mass < 3.0 else 2.0)
	if hard <= 0.0 or e.rig == null or e.practice():
		return
	var r: Dictionary = _rocking.get(e, {"a": Vector2.ZERO, "v": Vector2.ZERO, "y": 0.0, "w": 0.0})
	r.a = (r.a * 0.3 + way * 0.3 * hard).limit_length(0.7)
	r.v = way * 5.0 * hard
	r.y = clampf(r.y * 0.3 + side * 0.25 * hard, -0.8, 0.8)
	r.w = side * 6.0 * hard
	_rocking[e] = r
	e.flinch = r.a
	e.rig.rotation.y = r.y
	if e.down <= 0.0 and e.alt <= 0.0:
		var tip := (-e.flinch as Vector2).rotated(e.rotation.y)
		e.rotation.x = -tip.y
		e.rotation.z = tip.x

func _rock(delta: float) -> void:
	for e: Variant in _rocking.keys():
		if not is_instance_valid(e) or e.rig == null:
			_rocking.erase(e)
			continue
		var r: Dictionary = _rocking[e]
		var d := minf(delta, 0.03)
		r.v += (-r.a * 150.0 - r.v * 8.0) * d
		r.a += r.v * d
		r.w += (-r.y * 110.0 - r.w * 9.0) * d
		r.y += r.w * d
		e.flinch = r.a
		e.rig.rotation.y = r.y
		if r.a.length() + absf(r.y) < 0.02 and r.v.length() + absf(r.w) < 0.15:
			e.rig.rotation.y = 0.0
			_rocking.erase(e)

# Everyone struck shudders while time stands still.
var _rattled := []
func rattle(e: Node3D) -> void:
	if not _rattled.has(e):
		_rattled.append(e)

func _shudder() -> void:
	var still: bool = Time.get_ticks_msec() < game.freeze_until
	for e: Variant in _rattled.duplicate():
		if not is_instance_valid(e) or e.rig == null or not still:
			_rattled.erase(e)
			if is_instance_valid(e) and e.rig:
				e.rig.position.x = 0.0
				e.rig.position.z = 0.0
			continue
		var much := 0.055 * float(T.v.hit_shudder)
		e.rig.position.x = randf_range(-much, much)
		e.rig.position.z = randf_range(-much, much)

# ---------------- finishers ----------------

func finishing() -> bool:
	return game.club.combo.move in FINISHERS

# A stunned one in reach, the way he is pointing if there is a choice.
func ripe() -> Node3D:
	var best := INF
	var found: Node3D = null
	for e in game.enemies:
		if not foe(e) or e.stun <= 0.15 or e.grabbed or e.alt > 0.3:
			continue
		var to: Vector2 = e.pos2 - game.player.pos2
		if to.length() > 3.0 + e.radius or not _seen(e):
			continue
		var score := absf(game.player.aim.angle_to(to)) + to.length() * 0.4 - (1.0 if e == target else 0.0)
		if score < best:
			best = score
			found = e
	return found

func pick_finisher(e: Node3D) -> String:
	victim = e
	e.stun = maxf(e.stun, 2.6)
	e.down = 0.0
	_next_fin += 1
	return FINISHERS[(_next_fin - 1) % FINISHERS.size()]

# The killing blow.
func final_blow(way: Vector2) -> void:
	var e := victim
	slow = 0.2
	game._freeze(200)
	game.camera_kick(way * 0.6, 0.6)
	charge(0.15)
	hits += 1
	hits_for = 3.0
	title = game.club.combo.title()
	title_for = 2.0
	var at: Vector2 = game.player.pos2 + way
	if ok(e):
		at = e.pos2
		var up := Vector3(at.x, 1.0, at.y)
		game.club.volt.burst(up, Vector3(way.x, 0.4, way.y), 2.2)
		game.fx.spray(up, Vector3(way.x, 0.6, way.y), Color(1.0, 0.85, 0.5), 40, 15.0, 1.2, 0.45)
		game.fx.light(up, Color(0.6, 0.85, 1.0), 7.0, 9.0, 0.3)
		game.sfx.play("boom", -2.0, 1.1)
		e.stun = 0.0
		e.daze = 0.0
		var big: bool = e.type in ["loader", "assembler"]
		var hurt := 190.0 if big else 9999.0
		if e.practice():
			hurt = 999.0
		if e.damage(hurt, way, 10.0):
			game._kill(e, way)
		else:
			e.fall(way, 1.8)
	# Everyone close by is blown back.
	for o in game.enemies:
		if ok(o) and o != e and o.pos2.distance_to(at) < 3.2:
			var d: Vector2 = (o.pos2 - at).normalized()
			o.trip()
			o.push += d * 11.0 / o.mass
			o.flinch = d * 0.5

# Everything he has saved up, into the floor.
func discharge(at: Vector2) -> void:
	overload = 0.0
	slow = 0.14
	game._freeze(180)
	game.camera_kick(Vector2.ZERO, 1.0)
	var spot := Vector3(at.x, 0.3, at.y)
	game.fx.light(spot + Vector3.UP, Color(0.5, 0.8, 1.0), 10.0, 14.0, 0.5)
	game.sfx.play("boom", 0.0, 0.8)
	for i in 28:
		var d := Vector2.from_angle(i * TAU / 28.0)
		game.fx.spray(spot + Vector3(d.x, 0, d.y) * 1.2, Vector3(d.x, 0.15, d.y), Color(0.55, 0.85, 1.0), 4, 20.0, 0.2, 0.35)
		if i % 4 == 0:
			game.club.volt.burst(spot + Vector3(d.x, 0.3, d.y) * 1.8, Vector3(d.x, 0.3, d.y), 1.6)
	for i in range(game.bolts.size() - 1, -1, -1):
		if game.bolts[i].p.distance_to(at) < 6.0:
			game.bolts[i].n.queue_free()
			game.bolts.remove_at(i)
	for e in game.enemies.duplicate():
		if not ok(e) or e.grabbed or e.pos2.distance_to(at) > float(T.v.overload_wide) + e.radius:
			continue
		var d: Vector2 = (e.pos2 - at).normalized()
		hits += 1
		hits_for = 3.0
		e.hurled = 0.6
		e.bowled = []
		e.flinch = d * 0.6
		daze(e, 0.5)
		if e.damage(45.0, d, 34.0):
			game._kill(e, d)
		else:
			e.toss(4.5)
	game.club.struck = game.enemies.duplicate()

# ---------------- guard ----------------

# What a blocked blow costs. False if that was the last of it.
func wear_guard(amount: float) -> bool:
	guard -= amount * 0.022 * float(T.v.guard_wear)
	_guard_rest = 1.1
	if guard > 0.0:
		return true
	guard = 0.45
	return false

func hurt() -> void:
	hits = 0

# ---------------- on screen ----------------

func _flat(size: Vector2, at: Vector3) -> Vector2:
	var cam: Camera3D = game.camera
	return Vector2(-999, -999) if cam.is_position_behind(at) else cam.unproject_position(at)

func _ring_at(draw: CanvasItem, at: Vector2, wide: float, from: float, to: float, tone: Color, thick: float) -> void:
	var line := PackedVector2Array()
	var steps := maxi(2, int(absf(to - from) * 8.0))
	for i in steps + 1:
		var d := Vector2.from_angle(lerpf(from, to, float(i) / steps)) * wide
		line.append(game.camera.unproject_position(Vector3(at.x + d.x, 0.06, at.y + d.y)))
	draw.draw_polyline(line, tone, thick, true)

func paint(draw: Control, font: Font) -> void:
	var size := draw.size
	var me: Vector2 = game.player.pos2
	# Overload and guard, under the hull.
	var full := overload >= 1.0
	if overload > 0.02:
		draw.draw_rect(Rect2(36, 92, 364, 10), Color(0, 0, 0, 0.55))
		draw.draw_rect(Rect2(38, 94, 360 * overload, 6), Color(0.55, 0.8, 1.0).lerp(Color.WHITE, 0.5 + 0.5 * sin(_spin * 9.0) if full else 0.0))
	if full:
		# Ready is said at the robot, where the eyes are.
		var beat := 0.5 + 0.5 * sin(_spin * 9.0)
		_ring_at(draw, me, 1.0 + 0.12 * beat, 0.0, TAU, Color(0.55, 0.85, 1.0, 0.6 + 0.4 * beat), 4.0)
		var feet: Vector2 = game.camera.unproject_position(game.player.position)
		var keys := "" if game.touch.active else ("LT + HOLD RB" if game.using_pad else "F + HOLD CLICK")
		UI.mark(draw, feet + Vector2(0, 130), keys, "OVERLOAD", Color(0.55, 0.85, 1.0), 24)
	if guard < 0.99:
		var at := _flat(size, game.player.position + Vector3.UP * 2.35)
		draw.draw_rect(Rect2(at.x - 52, at.y, 104, 10), Color(0, 0, 0, 0.6))
		draw.draw_rect(Rect2(at.x - 50, at.y + 2, 100 * guard, 6), AMBER if guard > 0.35 else RED)
	for e in game.enemies:
		if not ok(e):
			continue
		var top := _flat(size, e.position + Vector3.UP * (1.1 if e.type != "scrapper" else 1.3))
		var far: float = e.pos2.distance_to(me)
		# About to strike: a mark over it, and one on the floor by him pointing its way.
		var due := warned(e)
		if due >= 0.0 and far < 7.5 or e.state in ["lunge", "charge", "swing"] and far < 7.5:
			var k := 1.0 - clampf(due / 0.5, 0.0, 1.0)
			var tone := AMBER.lerp(RED, k)
			var y := top.y - 46.0
			draw.draw_colored_polygon(PackedVector2Array([Vector2(top.x, y - 24 - 8 * k), Vector2(top.x + 19 + 6 * k, y + 14), Vector2(top.x - 19 - 6 * k, y + 14)]), tone)
			draw.draw_string(font, Vector2(top.x - 20, y + 11), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 28, Color.BLACK)
			var a: float = (e.pos2 - me).angle()
			_ring_at(draw, me, 1.25, a - 0.35, a + 0.35, Color(tone, 0.9), 5.0 + 5.0 * k)
		if e.stun > 0.0 and e != victim:
			var near: bool = far < 3.0 + e.radius
			for i in 3:
				var d := Vector2.from_angle(_spin * 5.0 + i * TAU / 3.0)
				draw.draw_circle(top + Vector2(d.x * 30.0, d.y * 10.0 - 12.0), 5.0, Color(0.7, 0.9, 1.0))
			if near:
				UI.mark(draw, Vector2(top.x, top.y - 30), "" if game.touch.active else ("RB" if game.using_pad else "CLICK"), "FINISH", AMBER, 24)
	if foe(target):
		var wide: float = target.radius + 0.35
		for i in 4:
			var a := _spin * 0.8 + i * TAU / 4.0
			_ring_at(draw, target.pos2, wide, a - 0.45, a + 0.45, RED, 5.0)
		# What it has left, and how close it is to being stunned.
		var at := _flat(size, target.position + Vector3.UP * 1.1) + Vector2(-46, -18)
		if not target.practice():
			draw.draw_rect(Rect2(at.x - 2, at.y - 2, 96, 9), Color(0, 0, 0, 0.6))
			draw.draw_rect(Rect2(at.x, at.y, 92 * clampf(target.hp / maxf(1.0, target.hp_full), 0.0, 1.0), 5), RED)
		draw.draw_rect(Rect2(at.x - 2, at.y + 8, 96, 7), Color(0, 0, 0, 0.6))
		draw.draw_rect(Rect2(at.x, at.y + 10, 92 * clampf(target.daze, 0.0, 1.0), 3), Color(0.7, 0.9, 1.0))
	elif game.club.busy() and ok(game.club.mark):
		_ring_at(draw, game.club.mark.pos2, game.club.mark.radius + 0.3, 0.0, TAU, Color(CYAN, 0.35), 3.0)
	if hits > 1:
		var a := clampf(hits_for * 2.0, 0.0, 1.0)
		var pop := 1.0 + 0.35 * clampf(hits_for - 2.25, 0.0, 0.15) / 0.15
		draw.draw_string_outline(font, Vector2(size.x - 420, size.y * 0.42), "%d HITS" % hits, HORIZONTAL_ALIGNMENT_RIGHT, 380, int(54 * pop), 12, Color(0, 0, 0, 0.6 * a))
		draw.draw_string(font, Vector2(size.x - 420, size.y * 0.42), "%d HITS" % hits, HORIZONTAL_ALIGNMENT_RIGHT, 380, int(54 * pop), Color(AMBER, a))
	if title_for > 0.0 and title != "":
		draw.draw_string_outline(font, Vector2(size.x - 560, size.y * 0.42 + 40), title, HORIZONTAL_ALIGNMENT_RIGHT, 520, 28, 8, Color(0, 0, 0, 0.6 * minf(1.0, title_for * 2.0)))
		draw.draw_string(font, Vector2(size.x - 560, size.y * 0.42 + 40), title, HORIZONTAL_ALIGNMENT_RIGHT, 520, 28, Color(1, 1, 1, minf(1.0, title_for * 2.0)))
