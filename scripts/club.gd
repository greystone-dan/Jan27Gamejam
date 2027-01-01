extends Node3D
# The melee weapon: the end of your own cable folded in half and gripped like a club.
# The blows are whole-body keyframes in combo.gd: no physics. The far end of the club follows the
# fist's path a moment later, so it drags behind the swing and whips through.
# The cable itself is drawn by the rope arm (arm.gd), which asks lay() where the club is.
# Click for the light string. Hold and drag, then let go, for a heavy blow that goes the way you
# dragged: up lifts, down smashes, sideways sweeps. Hold still to charge a thrust. Block is its own
# button; a dodge is the dash. Waiting a beat between clicks branches the string.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const Combo := preload("res://scripts/combo.gd")
# Held still this long, a press becomes a charged thrust.
const HOLD := 0.28
# A drag this far, as a share of the screen's height, picks a heavy blow.
const DRAG := 0.07
# A block raised this recently turns a hit into a parry.
const PARRY := 0.22
const N := 48 # as many points as the arm's loop has

var game: Node
var combo := Combo.new()
# The way this blow goes. It turns to whoever is nearest your aim, then stays put.
var face := Vector2(0, -1)
# Ground to cover this frame, for player.gd to walk.
var travel := 0.0
# This frame's blow, from combo.step().
var ev := {}
var held := 0.0
# Seconds left in which a click answers a parry or a late dodge.
var counter := 0.0
var blocked_for := 0.0
var _aim_at_press := Vector2(0, -1)
var charge := 0.0
# This blow began in the air.
var falling := false
var landed := false
var _pressed := false
var _swung := false
var struck := []
var p := PackedVector3Array()
var v := PackedVector3Array()
var was := PackedVector3Array()
var hand := Vector3.ZERO
# Where the fist has pointed lately, newest first, as [clock, direction]. The fold runs LAG seconds late.
var _led: Array = []
var _now := 0.0
const LAG := 0.035
var _hand_was := Vector3.ZERO
var _lamp: OmniLight3D
var _trail: ImmediateMesh
var _past: Array = []
var volt: Node3D                 # the electricity in it

func _ready() -> void:
	_lamp = B.lamp(self, Color(1.0, 0.5, 0.2), 0.0, 2.6, Vector3.ZERO)
	_trail = ImmediateMesh.new()
	var m := B.unshaded(Color(1, 1, 1, 0.99), true)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var t := B.node(self, _trail, m)
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	volt = preload("res://scripts/volt.gd").new()
	get_parent().add_child.call_deferred(volt)

func busy() -> bool:
	return combo.move != ""

# In the middle of a blow: hands and feet are spoken for.
func striking() -> bool:
	return busy() and not combo.ready_for_more()

func live() -> bool:
	return game.cord_on and game.cord.live

func stow() -> void:
	combo.stop()
	visible = false
	charge = 0.0
	travel = 0.0
	ev = {}
	_pressed = false
	counter = 0.0
	p.resize(0)
	_past.clear()
	_trail.clear_surfaces()

func control(tapped: bool, down: bool, delta: float, drag := Vector2.ZERO, block := false) -> void:
	travel = 0.0
	held = held + delta if down else 0.0
	counter = maxf(0.0, counter - delta)
	var who: Node3D = game.player
	block = block and not who.air
	blocked_for = blocked_for + delta if block else 0.0
	if not busy() and not tapped and not block:
		return
	delta *= 0.2 / maxf(0.05, float(T.v.whip_time))
	var queue := tapped
	if tapped:
		_pressed = true
		_aim_at_press = _toward()
		var now: String = combo.move
		if who.air:
			_begin("dive")
			_pressed = false
			queue = false
		elif now == "block" or now == "parry":
			_begin("ram")
			queue = false
		elif counter > 0.0:
			counter = 0.0
			_begin("lunge")
			queue = false
		elif now in ["l1", "l2"] and combo.t > float(combo.MOVES[now].cancel) + 0.2:
			# A beat late: the string branches.
			_begin("whirl" if now == "l1" else "upper")
			queue = false
	# Still held: a drag, or holding still, turns the press into a heavy blow.
	if _pressed and down and not who.air:
		var far: float = game.get_viewport().get_visible_rect().size.y * DRAG
		if drag.length() > far:
			_pressed = false
			_wind_up(_heavy_for(drag))
			queue = false
		elif held > HOLD and combo.move != "lunge":
			_wind_up("lunge")
			queue = false
	elif not down:
		_pressed = false
	# Up goes the guard, unless a blow is already on its way.
	if block and not combo.swinging() and not combo.move in ["block", "parry", "ram"] and not combo.move.begins_with("dodge"):
		_begin("block")
		combo.waiting = true
		queue = false
	if combo.move == "block":
		face = who.aim.normalized()
	# A dive waits for the floor.
	if combo.move == "dive" and who.air and combo.t + delta > 0.27:
		combo.t = 0.27 - delta
	combo.hold_guard = 0.9 if who.vel.length() < 0.5 and not who.air and not combo.move.begins_with("dodge") and combo.move != "block" else 0.0
	var keep: bool = block if combo.move == "block" else down
	ev = combo.step(delta, queue, false, keep, false, queue and who.dash_time > 0.0)
	if ev.started != "":
		_started(ev.started)
	if ev.again:
		struck = []
		_swung = false
	charge = combo.charge
	if combo.move == "":
		stow()
		return
	visible = not combo.move.begins_with("dodge")
	if ev.hit and not _swung:
		_swung = true
		game.sfx.play("dash", -3.0, 0.55 if ev.kind in ["slam", "spin"] else 0.85, 0.08)
		game.sfx.play("cord", -9.0, 0.8, 0.1)
	if not who.air:
		travel = _room_ahead(float(ev.travel) * float(T.v.club_step))

# Which heavy blow a drag asks for. Sideways goes the way it looks on screen.
func _heavy_for(drag: Vector2) -> String:
	if absf(drag.y) >= absf(drag.x):
		return "upper" if drag.y < 0.0 else "heavy"
	var screen_right := Vector2.RIGHT.rotated(game._turn())
	var his_right := Vector2(-_aim_at_press.y, _aim_at_press.x)
	var right := drag.x > 0.0
	if his_right.dot(screen_right) < -0.3:
		right = not right
	return "sweep_r" if right else "sweep_l"

# Start a blow that stays cocked until the button comes up.
func _wind_up(to: String) -> void:
	_begin(to)
	combo.waiting = true
	face = _aim_at_press

# The dash: lean into it, whichever way it goes.
func dodge(way: Vector2) -> void:
	var ahead: Vector2 = game.player.aim.normalized()
	var turn := ahead.angle_to(way)
	var to := "dodge_f"
	if absf(turn) > PI * 0.75:
		to = "dodge_b"
	elif absf(turn) > PI * 0.25:
		to = "dodge_r" if turn > 0.0 else "dodge_l"
	_pressed = false
	_begin(to)
	face = ahead
	visible = false

# Something swung at him mid-dash. The next click answers it.
func dodged() -> void:
	if counter <= 0.0:
		counter = 1.0
		game.hud.say("DODGED", 0.7)
		game._freeze(110)

# A hit coming in from `dir`. True if the guard dealt with it.
func guard(amount: float, dir: Vector2) -> bool:
	if not combo.move in ["block", "parry"] or face.dot(-dir) < 0.2:
		return false
	var who: Node3D = game.player
	var at: Vector3 = who.position + Vector3(face.x * 0.7, 1.0, face.y * 0.7)
	var parry := blocked_for <= PARRY or combo.move == "parry"
	game.fx.spray(at, Vector3(face.x, 0.4, face.y), Color(1.0, 0.85, 0.5), 22 if parry else 10, 11.0, 0.7, 0.25)
	game.fx.light(at, Color(1.0, 0.8, 0.55), 4.0 if parry else 2.0, 4.0, 0.09)
	game.sfx.play("clank", 0.0, 1.3 if parry else 0.8)
	if parry:
		who.invuln = 0.5
		counter = 1.2
		game.hud.say("PARRY", 0.7)
		game._freeze(130)
		_begin("parry")
		for e in game.enemies:
			var to: Vector2 = e.pos2 - who.pos2
			if not e.dead and to.length() < 2.6 + e.radius and face.dot(to.normalized()) > 0.2:
				e.trip()
				e.flinch = to.normalized() * 0.55
				e.push += to.normalized() * 7.0 / e.mass
	else:
		who.invuln = 0.35
		who.push += dir * 3.5
		if not game.god:
			who.hp = maxf(1.0, who.hp - amount * 0.15 * float(T.v.enemy_damage))
		game.camera_kick(dir * 0.25, 0.25)
	return true

func _begin(to: String) -> void:
	var fresh := {"started": ""}
	combo._start(to, fresh)
	_started(to)

func _started(to: String) -> void:
	struck = []
	_swung = false
	landed = false
	falling = game.player.air
	face = _toward()
	if to in ["heavy", "whirl", "sweep_r", "sweep_l"]:
		game.sfx.play("servo", -8.0, 0.7)
		game.sfx.play("cord", -6.0, 0.6)

# Your aim, or the enemy close to it.
func _toward() -> Vector2:
	var aim: Vector2 = game.player.aim
	var best := 0.9
	var found := aim
	for e in game.enemies:
		var to: Vector2 = e.pos2 - game.player.pos2
		if e.dead or e.grabbed or to.length() > 4.2 or to.length() < 0.1:
			continue
		var score := absf(aim.angle_to(to)) + to.length() * 0.1
		if score < best:
			best = score
			found = to.normalized()
	return found

# A swing stops short of walking through someone. A ram carries on into them.
func _room_ahead(far: float) -> float:
	if far <= 0.0 or ev.kind == "ram":
		return far
	for e in game.enemies:
		var to: Vector2 = e.pos2 - game.player.pos2
		if not e.dead and absf(face.angle_to(to)) < 0.7:
			far = minf(far, maxf(0.0, to.length() - e.radius - 0.85))
	# Nor does he step off an edge.
	if not game.player.air:
		var s := 0.0
		while s < far + 0.5:
			s += 0.15
			if game.level.gap_at(game.player.pos2 + face * s):
				return maxf(0.0, s - 0.65)
	return far

# The pose for robot_body.gd.
func pose() -> Dictionary:
	return {"rig": combo.rig(), "rig_w": combo.weight, "face": atan2(face.x, face.y)}

func lift() -> float:
	return 0.0 if game.player.air else combo.lift()

func reach() -> float:
	return float(T.v.club_length)

# Where the cable of the club is now. It points where the fist does, but the far end comes along
# a moment later.
func lay(arm: Node3D, delta: float) -> PackedVector3Array:
	hand = arm.fist()
	var dir: Vector3 = arm.along()
	_now += delta
	if p.size() != N or _led.is_empty() or p[0].distance_to(hand) > 3.0:
		_led.clear()
		p.resize(N)
		v.resize(N)
		for i in N:
			p[i] = arm.stiff(i)
	_led.push_front([_now, dir])
	while _led.size() > 2 and _now - _led[-2][0] > LAG * 1.5:
		_led.pop_back()
	was = p.duplicate()
	for i in N:
		var far: float = arm.far(i)
		var trail := _late(far * far * LAG)
		# It drags behind, but never so far that it bows into a hoop.
		var off := trail.angle_to(dir)
		if off > 0.4 * far and off < 3.1:
			trail = dir.slerp(trail, 0.4 * far / off)
		var at: Vector3 = arm.stiff(i)
		if off > 0.001 and off < 3.1:
			at = hand + Quaternion(dir, trail) * (at - hand)
		# It lies on whatever it comes down on.
		at.y = maxf(at.y, game.level.top_at(Vector2(at.x, at.z)) + T.CABLE)
		p[i] = at
		v[i] = (at - was[i]) / maxf(delta, 0.001)
	return p

# What it meets, once the body and the arm have been posed.
func follow(delta: float) -> void:
	if not busy() or p.size() != N:
		return
	if ev.get("hit", false):
		_hit()
	if ev.get("slam", false):
		var end := tip()
		_slam(Vector2(end.x, end.z), face)
	_remember(delta)

# Which way it pointed this long ago.
func _late(ago: float) -> Vector3:
	var then := _now - ago
	for i in range(1, _led.size()):
		if _led[i][0] <= then:
			var a: Array = _led[i]
			var b: Array = _led[i - 1]
			var k: float = (then - a[0]) / maxf(b[0] - a[0], 0.0001)
			return (a[1] as Vector3).slerp(b[1], clampf(k, 0.0, 1.0))
	return _led[-1][1]

func tip() -> Vector3:
	return p[N / 2]

# The tuning sets a plain blow; each move is heavier or lighter than that.
func _hurt() -> float:
	return float(T.v.whip_hurt) * float(ev.dmg) / 30.0

# Whatever the moving cable touches gets hit, once a blow.
func _hit() -> void:
	var mine: Vector2 = game.player.pos2
	for e in game.enemies.duplicate():
		if e.dead or e.grabbed or e in struck or e.pos2.distance_to(mine) > reach() + e.radius + 1.0:
			continue
		if ev.kind == "ram":
			if e.pos2.distance_to(mine) < e.radius + 0.75:
				_club(e, ((e.pos2 - mine).normalized() * 0.5 + face).normalized(), Vector3(e.pos2.x, 1.0, e.pos2.y))
			continue
		for i in range(7, N - 7):
			if v[i].length() < 3.0 or p[i].y > e.height + 1.7:
				continue
			var at := Vector2(p[i].x, p[i].z)
			var near := Geometry2D.get_closest_point_to_segment(e.pos2, Vector2(was[i].x, was[i].z), at)
			if near.distance_to(e.pos2) < e.radius + 0.2 and not game.level._tall_between(mine, e.pos2, -1):
				var way: Vector2 = Vector2(v[i].x, v[i].z).normalized() * 0.7 + (e.pos2 - mine).normalized() * 0.5
				_club(e, way.normalized(), Vector3(near.x, clampf(p[i].y, 0.5, 1.3), near.y))
				break
	var end := tip()
	var flat := Vector2(end.x, end.z)
	var heading := Vector2(v[N / 2].x, v[N / 2].z).normalized()
	if v[N / 2].length() > 6.0:
		game.level.smash(flat, 0.3, ["glass"], 1000.0, heading)
	# It bats shots back where they came from.
	for i in range(game.bolts.size() - 1, -1, -1):
		var b: Dictionary = game.bolts[i]
		if b.p.distance_to(Geometry2D.get_closest_point_to_segment(b.p, mine, flat)) < 0.7:
			game.bullet(b.p, -b.d, 60.0, 24.0, 4.0, 0.6, false)
			game.fx.spray(b.n.position, Vector3(-b.d.x, 0.3, -b.d.y), Color(1.0, 0.8, 0.5), 10, 9.0, 0.8, 0.2)
			game.sfx.play("clank", -4.0, 1.5)
			b.n.queue_free()
			game.bolts.remove_at(i)

func _slam(at: Vector2, heading: Vector2) -> void:
	landed = true
	var fallen: float = game.player.fell if falling else 0.0
	var wide := float(T.v.slam_wide) * (1.0 + 0.35 * charge + 0.4 * fallen)
	var spot := Vector3(at.x, game.level.top_at(at) + 0.05, at.y)
	for i in 14:
		var d := Vector2.from_angle(i * TAU / 14.0)
		game.fx.smoke(spot + Vector3(d.x, 0.1, d.y) * 0.5 * wide, 0.9, 0.6, Color(0.3, 0.29, 0.27, 0.3))
		game.fx.spray(spot, Vector3(d.x, 0.25, d.y), Color(1.0, 0.75, 0.4), 2, 11.0, 0.25, 0.25)
	game.fx.debris(spot, Vector3.UP, Color(0.3, 0.3, 0.3), 10, 6.0, 0.7)
	game.fx.mark(spot, Color(0.02, 0.02, 0.02, 0.8), wide * 1.3)
	game.fx.light(spot + Vector3.UP * 0.4, Color(1.0, 0.7, 0.4), 4.0, 6.0, 0.1)
	game.sfx.play("boom", -7.0, 1.5)
	game.sfx.play("clank", 0.0, 0.45)
	game.sfx.play("crumble", -5.0, 0.9)
	game.camera_kick(face * 0.35, 0.4 + 0.2 * charge + 0.2 * fallen)
	game._freeze(70)
	game.level.smash(at, 0.7, ["glass", "wood", "concrete", "pillar"], 90.0 * (1.0 + charge), (at - game.player.pos2).normalized())
	for e in game.enemies.duplicate():
		if not e.dead and not e in struck and not e.grabbed and e.pos2.distance_to(at) < e.radius + wide and not game.level._tall_between(at, e.pos2, -1):
			_club(e, (e.pos2 - at).normalized() if e.pos2.distance_to(at) > 0.05 else heading, Vector3(e.pos2.x, 0.8, e.pos2.y))

func _club(e: Node, way: Vector2, at: Vector3) -> void:
	struck.append(e)
	var heavy: bool = ev.kind in ["slam", "launch", "ram", "spin"] or charge > 0.5 or float(ev.dmg) >= 45.0
	if T.v.volt_power > 0.0:
		volt.burst(at, Vector3(way.x, 0.2, way.y), 1.5 if heavy else 1.0)
		var skin: Array = []
		for i in 12:
			skin.append(Vector3(e.pos2.x, randf_range(0.2, e.height), e.pos2.y) + Vector3(randf() - 0.5, 0, randf() - 0.5) * e.radius * 1.6)
		volt.cling(skin)
	game._hit_enemy(e, {"d": way, "dmg": _hurt(), "f": float(T.v.whip_shove) * (0.6 + float(ev.shove) / 15.0)}, -1, at)
	if not e.dead:
		if heavy:
			e.trip()
		else:
			e.stagger = maxf(e.stagger, 0.7)
	e.flinch = way * (0.55 if heavy else 0.38)
	game.fx.spray(at, Vector3(way.x, 0.4, way.y), Color(1.0, 0.8, 0.45), 16, 13.0, 0.6, 0.25)
	game.fx.light(at, Color(1.0, 0.75, 0.45), 3.5, 5.0, 0.07)
	game.sfx.play("clank", 0.0, 0.6, 0.1)
	game.sfx.play("boom", -14.0, 2.0, 0.1)
	game.camera_kick(way * 0.3, 0.3)
	# A light cut only catches on the first thing it meets, so mashing stays quick.
	if heavy or struck.size() == 1:
		game._freeze(140 if heavy else 80)
	if live():
		game.arc_from(e, _hurt() * 0.5)

# ---------------- looks ----------------

func _remember(_delta: float) -> void:
	if ev.get("hit", false) and v[N / 2].length() > 7.0:
		# A few spots a frame, so a fast swing still draws a smooth curve. Only the outer end leaves a streak.
		for k in range(3, -1, -1):
			var dir := _late(LAG + _delta * k / 4.0)
			var from := hand.lerp(_hand_was, k / 4.0)
			_past.push_front([from + dir * reach() * 0.8, from + dir * (reach() - 0.05)])
		while _past.size() > 32:
			_past.pop_back()
	elif _past.size():
		_past.resize(maxi(0, _past.size() - 6))
	_hand_was = hand

# The current runs for as long as the club is out, harder while he swings it.
func _electric() -> void:
	if not volt.is_inside_tree():
		return
	for key in volt.v:
		if key != "bloom":
			volt.v[key] = T.v["volt_" + key]
	if game.simple:
		volt.v.blur = 0.0
	if game.graphics == 2:
		volt.v.light = 0.0
		volt.v.hit_flash = 0.0
	var arm: Node3D = game.player.arm
	volt.cable = arm.cable_mat
	volt.out = arm.out / arm.K
	volt.metal = []
	var out := busy() and visible and p.size() > 0
	if out:
		for e in game.enemies:
			if not e.dead and e.pos2.distance_to(game.player.pos2) < reach() + 1.5:
				volt.metal.append(Vector3(e.pos2.x, minf(0.9, e.height * 0.6), e.pos2.y))
	volt.drive(get_process_delta_time(), p if out else PackedVector3Array(), out and not combo.move in ["block", "parry"] and not combo.past_blow(), game.get_viewport().get_camera_3d())

func draw() -> void:
	_electric()
	if not busy() or p.size() == 0:
		return
	var hot: bool = live() or T.v.volt_power > 0.0
	var tone := Color(0.5, 0.8, 1.0) if hot else Color(1.0, 0.45, 0.1)
	_lamp.position = tip() + Vector3.UP * 0.15
	_lamp.light_color = tone
	_lamp.light_energy = 0.5 + charge * 1.6 + (2.0 * randf() if hot else 0.0)
	_trail.clear_surfaces()
	if _past.size() > 2 and T.v.volt_power <= 0.0:
		_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _past.size():
			var fade := pow(1.0 - float(i) / _past.size(), 2.0) * float(T.v.club_trail)
			_trail.surface_set_color(Color(0, 0, 0))
			_trail.surface_add_vertex(_past[i][0])
			_trail.surface_set_color(Color(tone.r, tone.g, tone.b) * 0.13 * fade)
			_trail.surface_add_vertex(_past[i][1])
		_trail.surface_end()

static func _frame(at: Vector3, across: Vector3, along: Vector3) -> Transform3D:
	var y := along.normalized()
	var x := (across - y * across.dot(y)).normalized()
	if x.length() < 0.5:
		x = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)
