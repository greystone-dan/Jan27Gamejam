extends Node3D
# The melee weapon: the end of your own cable folded in half and gripped like a club.
# The blows are whole-body keyframes in combo.gd: no physics. The far end of the club follows the
# fist's path a moment later, so it drags behind the swing and whips through.
# The cable itself is drawn by the rope arm (arm.gd), which asks lay() where the club is.
# Click for the light string. Hold and drag, then let go, for a heavy blow that goes the way you
# dragged: up lifts, down smashes, sideways sweeps. Hold still to charge a thrust. Block is its own
# button; a dodge is the dash. Waiting a beat between clicks branches the string, and so does
# moving as you start one. He steps to whoever he is striking. fight.gd picks who that is when
# locked on, and says who is stunned (a click finishes them) and whose turn it is to attack.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const Combo := preload("res://scripts/combo.gd")
const Fight := preload("res://scripts/fight.gd")
# Held still this long, a press becomes a charged thrust.
const HOLD := 0.28
# A drag this far, as a share of the screen's height, picks a heavy blow.
const DRAG := 0.07
# A block raised this recently turns a hit into a parry.
const PARRY := 0.22
const Bend := preload("res://scripts/bend.gd")
const N := 48 # as many points as the arm's loop has

var game: Node
var combo := Combo.new()
# The way this blow goes. It turns to whoever is nearest your aim, then stays put.
var face := Vector2(0, -1)
# Where that is turning to, and who is there.
var heading := Vector2(0, -1)
var mark: Node3D = null
# Sideways ground to cover this frame.
var slide := Vector2.ZERO
# A move waiting for the one before it to finish.
var _then := ""
var _then_for := 0.0
# A launcher has just sent someone up: the next click follows.
var _juggle := 0.0
var _string_b := false
var _answer := ""
var _parry_left := false
# The frame on which a shot was parried.
var parried := -1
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
# p is the cable as drawn, bent round whatever it met. This is the swing as animated, and what it strikes
# goes by that, so a wall on one side never robs him of a hit on the other.
var ghost := PackedVector3Array()
var bend := Bend.new()
# Seconds left of the jolt from hitting something that does not give.
var _jar := 0.0
var _caught := false
var _knocked := []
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

# Whether the last blow that landed was a heavy one.
var was_heavy := false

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
	_then = ""
	_juggle = 0.0
	slide = Vector2.ZERO
	mark = null
	p.resize(0)
	ghost.resize(0)
	bend.reset()
	_past.clear()
	_trail.clear_surfaces()

func control(tapped: bool, down: bool, delta: float, drag := Vector2.ZERO, block := false) -> void:
	travel = 0.0
	slide = Vector2.ZERO
	var fight: Node = game.fight
	var real := delta
	held = held + delta if down else 0.0
	counter = maxf(0.0, counter - delta)
	var who: Node3D = game.player
	block = block and not who.air
	blocked_for = blocked_for + delta if block else 0.0
	if not busy() and not tapped and not block:
		return
	delta *= 0.2 / maxf(0.05, float(T.v.whip_time))
	if _jar > 0.0:
		_jar -= real
		delta *= 0.25
	if not Fight.ok(mark):
		mark = null
	_then_for -= delta
	_juggle -= delta
	var fixed: bool = combo.move in ["guard_break", "overload"] or fight.finishing()
	if fixed and not combo.ready_for_more():
		tapped = false
		block = false
		_pressed = false
	var queue := tapped
	if tapped:
		_pressed = true
		_aim_at_press = _toward()
		var to := _answer_to()
		if to != "":
			queue = false
			_pressed = _pressed and to != "dive"
			# Out of a guard, a parry or a dodge the answer is instant. Otherwise the blow before it runs its course.
			if not combo.busy() or combo.ready_for_more() or _guarding() or combo.move.begins_with("dodge") or combo.move == "hurt":
				_go(to)
			else:
				_then = to
				_then_for = 0.5
	if _then != "" and combo.ready_for_more():
		var to := _then
		_then = ""
		if _then_for > 0.0:
			queue = false
			_go(to if to != "finish" or fight.ripe() else "l1")
	# Still held: a drag, or holding still, turns the press into a heavy blow.
	if _pressed and down and not who.air:
		var far: float = game.get_viewport().get_visible_rect().size.y * DRAG
		if block and fight.overload >= 1.0:
			if held > HOLD:
				_pressed = false
				queue = false
				who.invuln = maxf(who.invuln, 1.0)
				_begin("overload")
		elif drag.length() > far:
			_pressed = false
			_then = ""
			_wind_up(_heavy_for(drag))
			queue = false
		elif held > HOLD and combo.move != "lunge" and not fight.finishing():
			_then = ""
			_wind_up("lunge")
			queue = false
	elif not down:
		_pressed = false
	# Up goes the guard, unless a blow is already on its way.
	if block and not combo.swinging() and not _guarding() and not (combo.move in ["ram", "bash", "overload", "guard_break", "hurt"] and not combo.ready_for_more()) and not fight.finishing() and not (busy() and combo.waiting) and not combo.move.begins_with("dodge"):
		_begin("block")
		combo.waiting = true
		queue = false
	if combo.move in ["block", "block_hit"]:
		# He turns to whoever is about to hit him.
		var near: Node3D = fight.threat()
		heading = (near.pos2 - who.pos2).normalized() if near else who.aim.normalized()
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
		_knocked = []
		_caught = false
		_swung = false
	charge = combo.charge
	if combo.move == "":
		stow()
		return
	_turn(real)
	visible = not combo.move.begins_with("dodge") and combo.move != "hurt"
	if ev.hit and not _swung:
		_swung = true
		game.sfx.play("dash", -3.0, 0.55 if ev.kind in ["slam", "spin"] else 0.85, 0.08)
		game.sfx.play("cord", -9.0, 0.8, 0.1)
	if not who.air:
		travel = _room_ahead(maxf(float(ev.travel), _close_in(delta)) * float(T.v.club_step))
		var slip: float = combo.MOVES[combo.move].get("slip", 0.0)
		if slip != 0.0 and combo.t < 0.3:
			var side := Vector2(-face.y, face.x) * slip * delta / 0.3 * float(T.v.club_step)
			if not game.level.gap_at(who.pos2 + side.normalized() * 0.7):
				slide = side
	if ev.final:
		fight.final_blow(face)

# In a move that nothing of his own can break off.
func stuck() -> bool:
	return busy() and not combo.ready_for_more() and (game.fight.finishing() or combo.move in ["guard_break", "overload"])

func _guarding() -> bool:
	return combo.move in ["block", "parry", "parry_l", "block_hit"]

# What this click means, if it is more than the next blow of the string.
func _answer_to() -> String:
	var who: Node3D = game.player
	var fight: Node = game.fight
	var now: String = combo.move
	if who.air:
		return "dive"
	if fight.ripe() and not fight.finishing():
		return "finish"
	if counter > 0.0 and _answer != "":
		var to := _answer
		counter = 0.0
		_answer = ""
		return to
	if now in ["block", "block_hit"]:
		return "bash"
	if now in ["parry", "parry_l"]:
		return "riposte"
	if _juggle > 0.0:
		_juggle = 0.0
		return "j1"
	if combo.busy() and not now.begins_with("dodge") and now != "hurt":
		var m: Dictionary = combo.MOVES[now]
		# A beat late: the string branches.
		return String(m.pause) if m.has("pause") and combo.t > float(m.cancel) + 0.2 else ""
	if who.dash_time > 0.0:
		return ""
	return _opener()

# The first blow of a string: two plain strings by turns, or a cut that goes the way he is moving.
func _opener() -> String:
	var who: Node3D = game.player
	var move: Vector2 = who.last_move
	var near := _pick()
	if move.length() > 0.4:
		var turn := absf(_aim_at_press.angle_to(move))
		if turn > PI * 0.72:
			return "step_b"
		if turn > PI * 0.28:
			return "step_r" if _aim_at_press.angle_to(move) > 0.0 else "step_l"
		if near and near.pos2.distance_to(who.pos2) > 2.2:
			return "step_f"
	_string_b = not _string_b
	return "l1" if _string_b else "m1"

func _go(to: String) -> void:
	if to == "finish":
		var e: Node3D = game.fight.ripe()
		if e == null:
			_begin("l1")
			return
		var pick: String = game.fight.pick_finisher(e)
		_begin(pick)
		mark = e
		heading = (e.pos2 - game.player.pos2).normalized()
		game.player.invuln = maxf(game.player.invuln, float(combo.MOVES[pick].cancel) + 0.25)
	else:
		_begin(to)

# Keep turning to whoever he is striking until the blow is on its way.
func _turn(delta: float) -> void:
	var m: Dictionary = combo.MOVES[combo.move]
	var early: bool = combo.t < float(m.get("hit", [0.0])[0]) or game.fight.finishing()
	if early and mark and Fight.ok(mark):
		var to: Vector2 = mark.pos2 - game.player.pos2
		if to.length() > 0.3:
			heading = to.normalized()
	var off := face.angle_to(heading)
	face = face.rotated(clampf(off, -delta * 17.0, delta * 17.0)).normalized()

# Ground to cover this frame so that the blow reaches them.
func _close_in(delta: float) -> float:
	if not mark or not Fight.ok(mark) or not ev.kind in ["cut", "thrust", "launch", "slam", "spin"]:
		return 0.0
	var fin: bool = game.fight.finishing()
	var when: float = combo.MOVES[combo.move].hit[0]
	if combo.t > when + 0.04 and not fin:
		return 0.0
	var gap: float = mark.pos2.distance_to(game.player.pos2) - mark.radius - (0.8 if fin else 1.0)
	return clampf(gap * delta / maxf(0.05, when - combo.t), 0.0, delta * 15.0)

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
	heading = _aim_at_press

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
	mark = null
	face = ahead
	heading = ahead
	visible = false

# Something swung at him mid-dash. The next click answers it.
func dodged() -> void:
	if counter <= 0.0:
		counter = 1.0
		_answer = "phantom"
		game.fight.charge(0.12)
		game.hud.say("DODGED", 0.7)
		game._freeze(110)

# A hit coming in from `dir`. True if the guard dealt with it.
func guard(amount: float, dir: Vector2) -> bool:
	if not _guarding():
		return false
	var who: Node3D = game.player
	face = -dir.normalized()
	heading = face
	var at: Vector3 = who.position + Vector3(face.x * 0.7, 1.0, face.y * 0.7)
	var parry := blocked_for <= PARRY or combo.move in ["parry", "parry_l"]
	game.fx.spray(at, Vector3(face.x, 0.4, face.y), Color(1.0, 0.85, 0.5), 22 if parry else 10, 11.0, 0.7, 0.25)
	game.fx.light(at, Color(1.0, 0.8, 0.55), 4.0 if parry else 2.0, 4.0, 0.09)
	game.sfx.play("clank", 0.0, 1.3 if parry else 0.8)
	if T.v.volt_power > 0.0:
		volt.burst(at, Vector3(face.x, 0.5, face.y), 1.6 if parry else 0.8)
	# His heels dig in.
	var heels := Vector3(who.pos2.x, 0.1, who.pos2.y)
	for i in 2:
		game.fx.smoke(heels + Vector3(-face.x * 0.3 + randf() * 0.5 - 0.25, 0.0, -face.y * 0.3 + randf() * 0.5 - 0.25), 0.7, 0.7, Color(0.42, 0.41, 0.39, 0.3))
	if parry:
		game.fx.spray(at, Vector3(0, 1, 0), Color(1.0, 0.92, 0.75), 26, 13.0, 1.5, 0.35)
		game.fx.flash(at, Color(0.8, 0.92, 1.0), 1.5, 0.09)
		game.fx.wave(Vector3(at.x, 0.3, at.z), 2.6, 3.0, 0.5)
		game.camera_kick(face * 0.35, 0.35)
		who.invuln = 0.5
		counter = 1.2
		_answer = "riposte"
		parried = Engine.get_process_frames()
		game.fight.charge(0.2)
		game.hud.say("PARRY", 0.7)
		game._freeze(130)
		_begin("parry_l" if _parry_left else "parry")
		_parry_left = not _parry_left
		face = -dir.normalized()
		heading = face
		for e in game.enemies:
			var to: Vector2 = e.pos2 - who.pos2
			if not e.dead and to.length() < 2.6 + e.radius and face.dot(to.normalized()) > 0.2:
				e.trip()
				e.flinch = to.normalized() * 0.55
				e.push += to.normalized() * 9.0 / e.mass
				# The blow goes back up its arm: it reels, wide open.
				game.fight.rock(e, to.normalized(), 1.0 if _parry_left else -1.0, 1.9)
				game.fight.rattle(e)
				game.fight.daze(e, 0.45)
		return true
	who.invuln = 0.35
	who.push += dir * 3.5
	game.camera_kick(dir * 0.25, 0.25)
	game._freeze(55)
	for e in game.enemies:
		var to: Vector2 = e.pos2 - who.pos2
		if not e.dead and to.length() < 2.2 + e.radius and face.dot(to.normalized()) > 0.5:
			game.fight.rock(e, to.normalized(), 0.0, 0.5)
	if not game.fight.wear_guard(amount):
		game.hud.say("GUARD BROKEN", 0.9)
		game.sfx.play("clank", 0.0, 0.4)
		game._freeze(110)
		who.push += dir * 6.0
		who.invuln = 0.7
		_begin("guard_break")
		return true
	if not game.god:
		who.hp = maxf(1.0, who.hp - amount * 0.15 * float(T.v.enemy_damage))
	_begin("block_hit")
	return true

# Hit hard with no guard up: it breaks off what he was doing.
func flinch(dir: Vector2) -> void:
	if combo.swinging() or game.fight.finishing() or game.player.air:
		return
	_pressed = false
	_then = ""
	_begin("hurt")
	mark = null
	face = -dir.normalized()
	heading = face

func _begin(to: String) -> void:
	var fresh := {"started": ""}
	if not busy():
		face = game.player.aim.normalized()
	combo._start(to, fresh)
	_started(to)

func _started(to: String) -> void:
	struck = []
	_knocked = []
	_caught = false
	_swung = false
	landed = false
	falling = game.player.air
	mark = _pick() if combo.MOVES[to].has("hit") else null
	heading = _toward()
	if to in ["heavy", "whirl", "sweep_r", "sweep_l"]:
		game.sfx.play("servo", -8.0, 0.7)
		game.sfx.play("cord", -6.0, 0.6)

# Who the next blow is for: the one he is locked on to, or the one close to your aim, or the way he is
# moving, or failing that whoever is right on top of him.
func _pick() -> Node3D:
	var who: Node3D = game.player
	var far := float(T.v.club_reach)
	var locked: Node3D = game.fight.target
	if Fight.foe(locked) and locked.pos2.distance_to(who.pos2) < far + 1.5:
		return locked
	var ways: Array = [[who.aim, 0.8, far]]
	if who.last_move.length() > 0.4:
		ways.append([who.last_move, 0.6, far])
	ways.append([who.aim, PI + 0.1, 2.3])
	for w in ways:
		var best := INF
		var found: Node3D = null
		for e in game.enemies:
			var to: Vector2 = e.pos2 - who.pos2
			if e.dead or e.grabbed or to.length() > w[2] + e.radius or to.length() < 0.1:
				continue
			var off := absf((w[0] as Vector2).angle_to(to))
			if off > w[1] or game.level._tall_between(who.pos2, e.pos2, -1):
				continue
			var score := off + to.length() * 0.22 + (0.4 if e.down > 0.0 else 0.0)
			if score < best:
				best = score
				found = e
		if found:
			return found
	return null

func _toward() -> Vector2:
	var e := _pick()
	return (e.pos2 - game.player.pos2).normalized() if e else game.player.aim.normalized()

# A swing stops short of walking through someone. A ram carries on into them.
func _room_ahead(far: float) -> float:
	if absf(far) < 0.0001 or ev.kind == "ram":
		return far
	for e in game.enemies:
		var to: Vector2 = e.pos2 - game.player.pos2
		if far > 0.0 and not e.dead and absf(face.angle_to(to)) < 0.7:
			far = minf(far, maxf(0.0, to.length() - e.radius - 0.85))
	# He keeps an arm's length off anything solid, or his fist would be in it.
	if far > 0.0:
		var me: Vector2 = game.player.pos2
		for side in [-0.35, 0.0, 0.35]:
			var wall: Dictionary = game.level.strike(me, me + face.rotated(side) * (far + 1.2), [])
			if not wall.is_empty():
				far = clampf(float(wall.t) * (far + 1.2) - 1.2, 0.0, far)
	# Nor does he step off an edge.
	if not game.player.air:
		var s := 0.0
		while s < absf(far) + 0.5:
			s += 0.15
			if game.level.gap_at(game.player.pos2 + face * s * signf(far)):
				return maxf(0.0, s - 0.65) * signf(far)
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
	if ghost.size() != N:
		ghost = p.duplicate()
	was = ghost.duplicate()
	for i in N:
		var far: float = arm.far(i)
		var trail := _late(far * far * LAG)
		# It drags behind, but never so far that it bows into a hoop.
		var lag := Bend.turn(dir, trail)
		var off := lag.get_angle()
		if off > 0.4 * far and off > 0.0001:
			lag = Quaternion(lag.get_axis().normalized(), 0.4 * far)
		var at: Vector3 = arm.stiff(i)
		p[i] = hand + lag * (at - hand)
		p[i].y = maxf(p[i].y, T.CABLE)
		at = p[i]
		# It lies on whatever it comes down on.
		at.y = maxf(at.y, game.level.top_at(Vector2(at.x, at.z)) + T.CABLE)
		ghost[i] = at
		v[i] = (at - was[i]) / maxf(delta, 0.001)
	if float(T.v.club_solid) <= 0.0:
		p = ghost.duplicate()
		return p
	var hot: bool = ev.get("hit", false) or ev.get("slam", false)
	var met := bend.step(game, p, delta, hot, not _caught and ev.get("kind", "") in ["cut", "spin", "launch"])
	if not met.is_empty():
		_met(met)
	return p

# His fist cannot be inside a wall: how far he has to stand back for that. Follows at once, lets go slowly.
var back := Vector2.ZERO
func _stand_back(delta: float) -> void:
	var need := Vector2.ZERO
	if busy() and float(T.v.club_solid) > 0.0 and not combo.move.begins_with("dodge"):
		var me: Vector2 = game.player.pos2
		var fist := Vector2(hand.x, hand.z) - back
		for i in game.level.walls.size():
			var w: Rect2 = game.level.walls[i]
			if me.distance_to(me.clamp(w.position, w.end)) > 1.6 or hand.y > (1.2 if game.level.low[i] else 3.4):
				continue
			w = w.grow(0.12)
			if not w.has_point(fist) or w.has_point(me):
				continue
			# Out through the side he is standing on.
			var t := 0.0
			for k in 10:
				t += 0.1
				if not w.has_point(fist.lerp(me, t)):
					break
			var d := (me - fist) * t
			if d.length() > need.length():
				need = d
	back = back.lerp(need.limit_length(0.8), 1.0 - exp(-delta * (60.0 if need.length() > back.length() else 9.0)))

# It ran into something solid.
func _met(hit: Dictionary) -> void:
	if hit.has("who"):
		_caught = true
		return
	var n := Vector3(hit.n.x, 0.25, hit.n.y)
	var hard := clampf(hit.speed / 22.0, 0.25, 1.3)
	var kind: String = game.level.kind_of(hit.i) if hit.i >= 0 else "metal"
	var look: Dictionary = game.level.Cover.KINDS[kind]
	game.fx.spray(hit.at, n, Color(1.0, 0.8, 0.45), int(26 * hard), 12.0, 0.8, 0.35)
	game.fx.spray(hit.at, hit.way, Color(1.0, 0.9, 0.7), int(14 * hard), 15.0, 0.4, 0.25)
	game.fx.light(hit.at + n * 0.2, Color(1.0, 0.8, 0.55), 3.5 * hard, 4.0, 0.08)
	if kind != "metal":
		game.fx.debris(hit.at, n, look.debris, int(9 * hard), 5.0, 0.7)
		game.fx.smoke(hit.at + n * 0.2, 0.8, 0.9, Color(0.42, 0.41, 0.39, 0.35))
	if T.v.volt_power > 0.0:
		volt.burst(hit.at, n, 0.8 * hard)
	game.sfx.play("clank", -3.0, 0.7 if hit.wraps else 0.5, 0.12)
	game.sfx.play(look.sound, -3.0, 0.8, 0.1)
	game.camera_kick(-hit.n * 0.2 * hard, 0.22 * hard)
	game._freeze(int(60 * hard))
	game.level.damage(hit.i, Vector2(hit.at.x, hit.at.z), _hurt() * 0.8, Vector2(hit.way.x, hit.way.z).normalized(), hit.n)
	# The blow comes back up his arm.
	_jar = 0.09 * hard * float(T.v.club_solid)
	if not game.player.air:
		game.player.push += hit.n * 1.6 * hard * float(T.v.club_solid)

# A hit can end the blow it came from: a drum goes up beside him, or he is hurt and lets go.
func _cut_off() -> bool:
	return ev.is_empty() or not ev.has("kind") or ghost.size() != N or v.size() != N or was.size() != N

# What it meets, once the body and the arm have been posed.
func follow(delta: float) -> void:
	_stand_back(delta)
	if not busy() or p.size() != N:
		return
	if ev.get("hit", false):
		_hit()
		if _cut_off():
			return
		for m in game.props.swat(was, ghost, _knocked, delta, 0.9 if float(ev.dmg) < 40.0 else 1.35):
			game.props._chips(m[2] if m[2] != "scrap" else "pipe", m[0], m[1], 1.0)
			game.fx.light(m[0], Color(1.0, 0.8, 0.55), 2.2, 3.5, 0.07)
			game.sfx.play("clank" if m[2] != "crate" else "wood", -4.0, 0.9, 0.12, 30)
			game.camera_kick(Vector2(m[1].x, m[1].z) * 0.12, 0.12)
			game._freeze(45)
	if ev.get("slam", false):
		var end := ghost[N / 2]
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
			var all := Bend.turn(a[1], b[1])
			return Quaternion.IDENTITY.slerp(all, clampf(k, 0.0, 1.0)) * (a[1] as Vector3)
	return _led[-1][1]

func tip() -> Vector3:
	return p[N / 2]

# The tuning sets a plain blow; each move is heavier or lighter than that.
func _hurt() -> float:
	return float(T.v.whip_hurt) * float(ev.dmg) / 30.0

# Whatever the moving cable touches gets hit, once a blow.
func _hit() -> void:
	var mine: Vector2 = game.player.pos2
	# A finisher is already won: its blows land even if the cable only brushes past.
	var victim: Node3D = game.fight.victim
	if game.fight.finishing() and is_instance_valid(victim) and not victim.dead and not victim in struck:
		var m: Dictionary = combo.MOVES[combo.move]
		var since := float(m.hit[0])
		for b in m.get("beats", []):
			if combo.t >= float(b):
				since = float(b)
		if combo.t >= since + 0.06 and victim.pos2.distance_to(mine) < reach() + victim.radius + 0.6:
			var to: Vector2 = (victim.pos2 - mine).normalized()
			var side: Vector2 = victim.pos2 - to * victim.radius
			_club(victim, to, Vector3(side.x, 1.0, side.y))
	for e in game.enemies.duplicate():
		if _cut_off():
			return
		if e.dead or e.grabbed or e in struck or e.pos2.distance_to(mine) > reach() + e.radius + 1.0:
			continue
		if ev.kind == "ram":
			if e.pos2.distance_to(mine) < e.radius + 0.75:
				_club(e, ((e.pos2 - mine).normalized() * 0.5 + face).normalized(), Vector3(e.pos2.x, 1.0, e.pos2.y))
			continue
		for i in range(7, N - 7):
			if v[i].length() < 3.0 or ghost[i].y > e.height + e.alt + 1.7 or ghost[i].y < e.alt - 0.5:
				continue
			var at := Vector2(ghost[i].x, ghost[i].z)
			var near := Geometry2D.get_closest_point_to_segment(e.pos2, Vector2(was[i].x, was[i].z), at)
			if near.distance_to(e.pos2) < e.radius + 0.2 and not game.level._tall_between(mine, e.pos2, -1):
				var way: Vector2 = Vector2(v[i].x, v[i].z).normalized() * 0.7 + (e.pos2 - mine).normalized() * 0.5
				_club(e, way.normalized(), Vector3(near.x, clampf(ghost[i].y, 0.5, 1.3), near.y))
				break
	if _cut_off():
		return
	var end := ghost[N / 2]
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

func _slam(at: Vector2, way: Vector2) -> void:
	landed = true
	if combo.move == "overload":
		game.fight.discharge(game.player.pos2)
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
	game.props.push(Vector3(at.x, 0.0, at.y), wide * 1.5, 9.0)
	for e in game.enemies.duplicate():
		if ev.is_empty():
			return
		if not e.dead and not e in struck and not e.grabbed and e.pos2.distance_to(at) < e.radius + wide and not game.level._tall_between(at, e.pos2, -1):
			_club(e, ((e.pos2 - at).normalized() + (e.pos2 - game.player.pos2).normalized() * 1.3).normalized() if e.pos2.distance_to(at) > 0.05 else way, Vector3(e.pos2.x, 0.8, e.pos2.y))

func _club(e: Node, way: Vector2, at: Vector3) -> void:
	struck.append(e)
	var m: Dictionary = combo.MOVES[combo.move]
	if e.blocks(way, m, charge):
		return
	var fight: Node = game.fight
	var ender: bool = m.has("ender")
	var heavy: bool = ender or ev.kind in ["slam", "launch", "ram", "spin"] or charge > 0.5 or float(ev.dmg) >= 40.0
	was_heavy = heavy
	if T.v.volt_power > 0.0:
		volt.burst(at, Vector3(way.x, 0.2, way.y), 1.5 if heavy else 1.0)
		var skin: Array = []
		for i in 12:
			skin.append(Vector3(e.pos2.x, e.alt + randf_range(0.2, e.height), e.pos2.y) + Vector3(randf() - 0.5, 0, randf() - 0.5) * e.radius * 1.6)
		volt.cling(skin)
	var hurt := _hurt()
	# The one being finished off waits for the last blow, and a light cut never kills: it leaves them
	# reeling, for a finisher.
	var spare: bool = e == fight.victim or ((not heavy or m.has("pop")) and e.type != "barrel" and not e.practice())
	var spent := false
	if spare:
		var left: float = e.hp * float(T.v.enemy_health) - 1.0
		if hurt >= left:
			hurt = maxf(0.0, left)
			spent = true
	elif e.stun > 0.0:
		hurt *= 1.4
	var shove := float(T.v.whip_shove) * (0.6 + float(ev.shove) / 15.0)
	if m.has("pull") or e == fight.victim:
		shove = 0.0
	elif not heavy and not ender:
		# Kept within reach of the next cut.
		shove *= 0.55
	game._hit_enemy(e, {"d": way, "dmg": hurt, "f": shove}, -1, at)
	fight.landed(e, ev, heavy)
	if not e.dead:
		if spent and e.stun <= 0.0 and e != fight.victim:
			fight.knock_silly(e)
		if m.has("pull"):
			e.push = (game.player.pos2 - e.pos2).normalized() * clampf((e.pos2.distance_to(game.player.pos2) - 1.4) * 9.0, 0.0, 16.0) / sqrt(e.mass)
		if heavy:
			e.trip()
		else:
			e.stagger = maxf(e.stagger, 0.7)
		if e != fight.victim:
			if m.has("pop"):
				e.toss(float(m.pop))
				if combo.move == "upper" and e.alt + e.rise > 0.0:
					_juggle = 1.1
			elif e.alt > 0.0:
				e.rise = -9.0 if ender else 2.5
			elif m.has("sweeps") or (ender and ev.kind == "slam"):
				e.fall(way, 1.5)
			if heavy and not m.has("pop") and ev.kind != "slam":
				e.hurled = 0.6
				e.bowled = []
				# A full swing takes them off their feet.
				if e.alt <= 0.0 and e.mass < 4.0 and not e.practice() and float(ev.dmg) >= 40.0:
					e.fall(way, 1.25)
		elif m.has("pop"):
			# Up he goes, to come down just as the club comes round again.
			e.toss(float(m.pop))
		fight.rattle(e)
	e.flinch = way * (0.55 if heavy else 0.38)
	if not e.dead:
		var going := Vector2(v[N / 2].x, v[N / 2].z)
		fight.rock(e, way, signf(-going.cross(way)), 1.35 if heavy else 1.0)
	game.fx.spray(at, Vector3(way.x, 0.4, way.y), Color(1.0, 0.8, 0.45), 16, 13.0, 0.6, 0.25)
	game.fx.light(at + Vector3.UP * 0.6, Color(1.0, 0.75, 0.45), 2.2, 5.0, 0.07)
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
	volt.drive(get_process_delta_time(), p if out else PackedVector3Array(), out and not _guarding() and not combo.past_blow(), game.get_viewport().get_camera_3d())

func draw() -> void:
	_electric()
	if not busy() or p.size() == 0:
		return
	var hot: bool = live() or T.v.volt_power > 0.0
	var tone := Color(0.5, 0.8, 1.0) if hot else Color(1.0, 0.45, 0.1)
	_lamp.position = tip() + Vector3.UP * 0.6
	_lamp.light_color = tone
	_lamp.light_energy = 0.5 + charge * 1.6 + (1.0 * randf() if hot else 0.0)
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
