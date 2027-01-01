extends Node3D
# The player: movement, aiming, dashing and both guns.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const Body := preload("res://scripts/body.gd")
const Guns := preload("res://scripts/guns.gd")
const RADIUS := 0.5
const GUN_Y := 0.95

var game: Node
var vel := Vector2.ZERO
var push := Vector2.ZERO
var aim := Vector2(0, -1)
var hp := 100.0
var invuln := 0.0
var dash_time := 0.0
var dash_wait := 0.0
var dash_dir := Vector2.ZERO
var bloom := 0.0
var gun := 0
var ammo := [32, 6]
var mag := [32, 6]
var reload_time := 0.0
var fire_wait := 0.0
var gun_kick := 0.0
var step := 0.0
var cover := -1
var cover_normal := Vector2.ZERO
var crouched := false
var stand_time := 0.0
var duck := 0.0
var aiming := false
var aim_blend := 0.0
var anchor := Vector2.ZERO
var lean := Vector2.ZERO
var travel := {}
var press_time := 0.0
var away_time := 0.0
# The push you arrived with does not count as pulling away.
var held := Vector2.ZERO
var last_move := Vector2.ZERO
var hidden_time := 0.0
var offer := {}
var pack: Node3D
var reeling := false
# Carried over an edge after letting go of the line.
var hop := 0.0
# Jumping, or falling off something: height gained a second, and how much of the last fall was from a jump.
var air := false
var rise_speed := 0.0
var fell := 0.0
var end_time := 0.0
var club_blend := 0.0
var reel_spent := false
var hop_dir := Vector2.ZERO
var beam: MeshInstance3D
var lean_input := 0.0
var tilt := 0.0
var reach := Vector2.ZERO
var crouch_on := false
var blind := 0.0
var arms: Node3D
# How far recoil has thrown the aim, in radians.
var thrown := 0.0
var beam_mat: StandardMaterial3D
# The animated body, and the robot parts it replaces.
var body: Node
var robot_parts: Array[Node3D] = []
var gun_shift := Vector3.ZERO

var torso: Node3D
var hips: Node3D
var gun_nodes: Array[Node3D] = []
var muzzle: Marker3D
var legs: Array[Node3D] = []
var torch: SpotLight3D

var pos2: Vector2:
	get:
		return Vector2(position.x, position.z)
	set(v):
		position.x = v.x
		position.z = v.y

func _ready() -> void:
	var paint := B.mat(Color(0.75, 0.5, 0.12), 0.45, 0.35, Color(0.25, 0.16, 0.02), 0.35)
	var steel := B.mat(Color(0.55, 0.58, 0.64), 0.3, 0.4)
	var dark := B.mat(Color(0.1, 0.11, 0.13), 0.6, 0.45)
	var visor := B.mat(Color(0.05, 0.2, 0.22), 0, 1, Color(0.2, 1.0, 0.95), 3.0)

	hips = Node3D.new()
	add_child(hips)
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0.24 * side, 0.55, 0)
		hips.add_child(leg)
		B.box(leg, Vector3(0.2, 0.45, 0.24), dark, Vector3(0, -0.18, 0))
		B.box(leg, Vector3(0.26, 0.14, 0.44), steel, Vector3(0, -0.48, -0.06))
		legs.append(leg)

	torso = Node3D.new()
	torso.position.y = GUN_Y
	add_child(torso)
	B.box(torso, Vector3(0.74, 0.52, 0.56), paint)
	B.box(torso, Vector3(0.4, 0.28, 0.42), steel, Vector3(0, 0.4, -0.02))
	B.box(torso, Vector3(0.3, 0.08, 0.06), visor, Vector3(0, 0.42, -0.25))
	B.box(torso, Vector3(0.5, 0.4, 0.22), dark, Vector3(0, 0.05, 0.38))
	B.tube(torso, 0.02, 0.02, 0.5, steel, Vector3(-0.18, 0.62, 0.3))
	B.ball(torso, 0.05, visor, Vector3(-0.18, 0.88, 0.3))
	for side in [-1.0, 1.0]:
		B.box(torso, Vector3(0.24, 0.3, 0.38), paint, Vector3(0.5 * side, 0.08, 0))

	# Gun and arms move together, so the whole lot can be raised to fire over cover.
	arms = Node3D.new()
	torso.add_child(arms)
	var carbine := Guns.carbine()
	carbine.position = Vector3(0.34, -0.02, -0.34)
	arms.add_child(carbine)
	gun_nodes.append(carbine)

	var scatter := Guns.scattergun()
	scatter.position = carbine.position
	arms.add_child(scatter)
	scatter.visible = false
	gun_nodes.append(scatter)

	# Right hand on the grip, left hand reaching across to the front.
	for arm in [[Vector3(0.52, 0.06, -0.02), Vector3(0.36, -0.12, -0.27)], [Vector3(-0.52, 0.06, -0.02), Vector3(0.28, -0.08, -0.8)]]:
		var from: Vector3 = arm[0]
		var to: Vector3 = arm[1]
		var limb := B.box(arms, Vector3(0.13, 0.13, from.distance_to(to)), dark, (from + to) / 2.0)
		limb.basis = Basis.looking_at((to - from).normalized())
		B.ball(arms, 0.085, steel, to)

	muzzle = Marker3D.new()
	muzzle.position = Vector3(0.34, -0.01, -1.38)
	arms.add_child(muzzle)

	torch = SpotLight3D.new()
	torch.position = Vector3(0, 0.45, -0.4)
	torch.rotation.x = -0.16
	torch.light_color = Color(1.0, 0.88, 0.7)
	torch.light_energy = 16.0
	torch.light_volumetric_fog_energy = 3.0
	torch.spot_range = 21.0
	torch.spot_attenuation = 0.8
	torch.spot_angle_attenuation = 0.7
	torch.light_size = 0.04
	torch.light_specular = 0.5
	torch.spot_angle = 32.0
	torch.shadow_enabled = true
	B.browser_shadows(torch)
	torso.add_child(torch)
	var line := BoxMesh.new()
	line.size = Vector3(0.018, 0.018, 1.0)
	beam_mat = B.unshaded(Color(1.0, 0.15, 0.1, 0.55), true)
	beam = B.node(self, line, beam_mat)
	beam.top_level = true
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visible = false
	robot_parts.append(hips)
	for part in torso.get_children() + arms.get_children():
		if part is MeshInstance3D:
			robot_parts.append(part)
	body = Body.make(self)
	pack = Node3D.new()
	body.carry("spine.003", pack, Vector3(0, -0.02, -0.2))
	var shell := B.mat(Color(0.12, 0.12, 0.12), 0.6, 0.45)
	var iron := B.mat(Color(0.25, 0.25, 0.24), 0.7, 0.4)
	B.box(pack, Vector3(0.34, 0.44, 0.17), shell)
	B.box(pack, Vector3(0.22, 0.16, 0.06), iron, Vector3(0, 0.06, -0.1))
	# A small winch hangs under it; the big one is at the base.
	for x in [-0.14, 0.14]:
		B.box(pack, Vector3(0.03, 0.2, 0.16), iron, Vector3(x, -0.28, -0.03))
		B.tube(pack, 0.085, 0.085, 0.025, iron, Vector3(x * 0.72, -0.3, -0.04), Vector3(0, 0, PI / 2), 14)
	B.tube(pack, 0.055, 0.055, 0.25, shell, Vector3(0, -0.3, -0.04), Vector3(0, 0, PI / 2), 12)
	B.ball(pack, 0.035, B.mat(Color(0.2, 0.08, 0.02), 0, 1, Color(1.0, 0.45, 0.1), 2.5), Vector3(0.11, 0.15, -0.09))
	use_robot(game.robot)
	B.lamp(self, Color(0.75, 0.82, 0.9), 0.9, 4.0, Vector3(-0.6, 2.4, 0.4))

# Swap between the animated body and the old robot. Only looks change.
func use_robot(on: bool) -> void:
	for part in robot_parts:
		part.visible = on
	body.model.visible = not on
	gun_shift = Vector3.ZERO if on else Body.GUN_SHIFT
	for g in gun_nodes:
		g.scale = Vector3.ONE * (1.0 if on else Body.GUN_SIZE)
	muzzle.position = Vector3(0.34, -0.01, -0.34 - 1.04 * (1.0 if on else Body.GUN_SIZE))

# Where the cord goes in.
func plug() -> Vector3:
	if game.robot:
		return Vector3(pos2.x, 0.95, pos2.y) - Vector3(aim.x, 0, aim.y) * 0.4
	return pack.global_transform * Vector3(0, -0.3, -0.12)

# Winched flat against something tall: shuffle to its nearer end.
func _slide_past(dir: Vector2) -> Vector2:
	var ahead := pos2 + dir * 0.15
	for i in game.level.walls.size():
		var w: Rect2 = game.level.walls[i]
		if game.level.low[i] or not w.grow(RADIUS).has_point(ahead):
			continue
		if pos2.x > w.position.x and pos2.x < w.end.x:
			return Vector2(-1.0 if pos2.x - w.position.x < w.end.x - pos2.x else 1.0, dir.y * 0.2)
		if pos2.y > w.position.y and pos2.y < w.end.y:
			return Vector2(dir.x * 0.2, -1.0 if pos2.y - w.position.y < w.end.y - pos2.y else 1.0)
	return dir

func fall() -> void:
	air = false
	game.club.stow()
	hop = 0.0
	game.hook.drop()
	reeling = false
	torch.visible = false
	if game.robot:
		visible = false
		return
	arms.visible = false
	beam.visible = false
	body.die()

func rise() -> void:
	position.y = 0.0
	torch.visible = true
	visible = true
	arms.visible = true
	body.revive()

func control(delta: float, input: Dictionary) -> void:
	var move: Vector2 = input.move
	var want_aim: Vector2 = input.aim
	if want_aim.length() > 0.1:
		want_aim = want_aim.normalized().rotated(thrown)
		if float(T.v.gun_swing) >= 60.0:
			aim = want_aim
		else:
			aim = aim.rotated(aim.angle_to(want_aim) * minf(1.0, delta * float(T.v.gun_swing))).normalized()
	thrown = lerpf(thrown, 0.0, minf(1.0, delta * float(T.v.aim_settle)))
	mag = [int(T.v.carbine_mag), int(T.v.scatter_mag)]
	for i in 2:
		ammo[i] = mag[i] if game.endless_ammo else mini(ammo[i], mag[i])
	invuln -= delta
	dash_wait -= delta
	fire_wait -= delta
	bloom = maxf(0.0, bloom - delta * 3.5)
	gun_kick = lerpf(gun_kick, 0.0, minf(1.0, delta * float(T.v.gun_return)))

	last_move = move
	if move.distance_to(held) > 0.35:
		held = Vector2.ZERO
	aiming = input.peek
	aim_blend = lerpf(aim_blend, 1.0 if aiming else 0.0, minf(1.0, delta * float(T.v.aim_raise)))
	# Looking for cover takes a while, so only every few frames unless it is wanted now.
	if input.cover or input.get("low", false) or Engine.get_process_frames() % 4 == 0 or not travel.is_empty() or air:
		offer = _find_offer(move)
	if input.cover:
		if not offer.is_empty():
			_go_to(offer)
		elif cover >= 0:
			_leave_cover()
	# One button to get low: to the cover shown, out of it, or just down.
	if input.get("low", false):
		if crouch_on:
			crouch_on = false
		elif not offer.is_empty():
			_go_to(offer)
		elif cover >= 0:
			_leave_cover()
		else:
			crouch_on = true
	if input.get("jump", false):
		_jump(move)
	if input.crouch:
		crouch_on = not crouch_on
	lean_input = input.lean
	# In cover the trigger alone fires blind; aiming or leaning brings you up.
	var up: bool = input.peek or lean_input != 0.0 or (input.fire and cover < 0)
	if up:
		if crouched:
			fire_wait = maxf(fire_wait, float(T.v.pop_delay))
		stand_time = float(T.v.pop_hold)
	stand_time -= delta
	var blind_now: bool = cover >= 0 and travel.is_empty() and input.fire and stand_time <= 0.0
	if blind_now and blind < 0.5:
		fire_wait = maxf(fire_wait, 0.12)
	blind = move_toward(blind, 1.0 if blind_now else 0.0, delta * 9.0)

	# The cable: hold to winch yourself in along it, or to lock it tight.
	var cable: Node = game.cord
	var flick: Vector2 = input.get("flick", Vector2.ZERO)
	var line: Node = game.hook
	line.control(input.get("throw", false), flick, delta)
	line.zip = false
	var line_used: bool = line.state == "stuck" or line.state == "out"
	# After the line lets go, the button has to be pressed again before it reels the cable.
	if not input.get("reel", false):
		reel_spent = false
	if input.get("launch", false):
		line.launch()
	var club: Node = game.club
	var swing_now: bool = input.get("whip", false)
	if swing_now and line.state in ["ready", "out", "stuck"]:
		line.drop()
	club.control(swing_now and line.state != "held", input.get("whip_held", false) and line.state == "off", delta)
	line_used = line.state == "stuck" or line.state == "out"
	reeling = ((input.get("reel", false) and not reel_spent) or (line.auto and line.state == "stuck")) and (line_used or (game.cord_on and cable.used() > 1.2)) and not travel.has("hauled")
	cable.brace(game.cord_on and input.get("brace", false) and not reeling)
	if cable.braced and flick.length() > 1.6:
		cable.shake(flick)
	if hop > 0.0 and hop <= delta:
		# Drop down where the swing ends instead of sailing on.
		vel = hop_dir * 2.0
	hop = maxf(0.0, hop - delta)
	if reeling:
		_leave_cover()
		travel = {}
		crouch_on = false
		dash_time = 0.0
		game.sfx.play("click", -12.0, 0.45, 0.1, 70)
	if input.dash and dash_wait <= 0.0 and not reeling and not air:
		_leave_cover()
		crouch_on = false
		travel = {}
		dash_dir = move.normalized() if move.length() > 0.1 else aim
		dash_time = float(T.v.dash_time)
		dash_wait = float(T.v.dash_wait)
		invuln = maxf(invuln, dash_time + 0.06)
		game.sfx.play("dash", -6.0)

	if dash_time > 0.0:
		dash_time -= delta
		vel = dash_dir * float(T.v.dash_speed) * (float(T.v.cord_dash) if game.cord_on else 1.0)
		# Dash straight through a window.
		game.level.smash(pos2, RADIUS + 0.45, ["glass"], 1000.0, dash_dir)
		game.fx.spray(position + Vector3(0, 0.4, 0), Vector3(-dash_dir.x, 0.1, -dash_dir.y), Color(0.3, 0.8, 1.0), 2, 5.0, 0.4, 0.2)
		if dash_time <= 0.0:
			vel = dash_dir * float(T.v.move_speed)
	elif hop > 0.0:
		vel = hop_dir * float(T.v.zip_speed) * 0.55
	elif reeling:
		# A heavy thing on the line comes to you; otherwise you go to the line.
		var pulled: Vector2 = line.winch(delta)
		if pulled != Vector2.INF:
			vel = vel.move_toward(pulled, delta * 110.0)
		else:
			var heavy: bool = game.puzzle.tow(delta)
			vel = vel.move_toward(Vector2.ZERO if heavy else _slide_past(cable.inward()) * float(T.v.self_reel), delta * 60.0)
			if not heavy:
				# The winch takes you through a window.
				game.level.smash(pos2, RADIUS + 0.3, ["glass"], 1000.0, cable.inward())
	elif not travel.is_empty():
		_travel(delta)
	elif cover >= 0:
		_move_in_cover(delta, move)
	else:
		var pace: float = float(T.v.move_speed) * (float(T.v.crouch_pace) if crouch_on else (float(T.v.aim_pace) if aiming else 1.0)) * game.cord.pace() * (float(T.v.brace_pace) if cable.braced else 1.0) * (float(T.v.carry_pace) if line.state == "held" else 1.0)
		if air:
			# You can bend a jump, not stop it.
			vel = vel.move_toward(move.limit_length(1.0) * pace, delta * float(T.v.jump_steer) * (1.0 if move.length() > 0.1 else 0.2))
		else:
			vel = vel.move_toward(move.limit_length(1.0) * pace, delta * float(T.v.accel if move.length() > 0.1 else T.v.brake))
			if position.y < 0.3:
				_auto_cover(delta, move)
	vel = game.cord.soften(vel)
	push = push.lerp(Vector2.ZERO, minf(1.0, delta * 12.0))
	if not travel.is_empty():
		var held_at: Vector2 = game.cord.hold(pos2, vel)
		if held_at.distance_to(pos2) > 0.05:
			travel = {}
			_leave_cover()
		pos2 = held_at
	elif cover >= 0:
		push = Vector2.ZERO
		anchor = game.level.resolve(anchor + vel * delta, RADIUS)
		lean = lean.lerp(_wanted_lean(), minf(1.0, delta * 16.0))
		pos2 = game.level.resolve(anchor + lean, RADIUS)
		var slid: Vector2 = game.cord.hold(pos2, vel)
		anchor += slid - pos2
		pos2 = slid
	else:
		# Winding a pulley or hauling something in does not hold you up.
		var winched: bool = hop > 0.0 or (reeling and (line.zip or not line.state in ["stuck", "out"]))
		var flying: bool = winched or air or position.y > 0.9
		pos2 = game.cord.hold(game.level.resolve(pos2 + (vel + push) * delta, RADIUS, flying), vel)
		if not winched and (air or position.y > 0.3):
			_fall(delta)
		# Winched along, you clear low cover and gaps.
		var up_high := 0.0
		if line.zip or hop > 0.0:
			up_high = 0.9
		elif reeling:
			for i in game.level.walls.size():
				if game.level.low[i] and game.level.walls[i].grow(0.3).has_point(pos2):
					up_high = 1.1
		if winched:
			air = false
		if winched or not (air or position.y > 0.3):
			position.y = lerpf(position.y, up_high, minf(1.0, delta * 14.0))
		if game.level.gap_at(pos2) and not winched and not air and dash_time <= 0.0:
			game.fall_in()
			return
	crouched = travel.is_empty() and stand_time <= 0.0 and (cover >= 0 or crouch_on)
	_lean_body(delta)
	hidden_time = hidden_time + delta if crouched else maxf(0.0, hidden_time - delta * 0.5)
	duck = lerpf(duck, 1.0 if crouched else (0.75 if crouch_on else 0.0), minf(1.0, delta * float(T.v.duck_speed)))
	_update_beam()
	torch.light_energy = float(T.v.torch) * (randf_range(0.15, 0.9) if cable.sick > 0.0 else 1.0)
	if cable.sick > 0.0 and not game.god:
		hp = maxf(minf(hp, 5.0), hp - float(T.v.cord_bite) * delta)

	# Torso follows the aim; legs follow the movement.
	torso.rotation.y = atan2(-aim.x, -aim.y) - club.twist()
	if vel.length() > 0.5:
		hips.rotation.y = lerp_angle(hips.rotation.y, atan2(-vel.x, -vel.y), minf(1.0, delta * 14.0))
		var before := step
		step += delta * vel.length() * 1.7
		if int(before / PI) != int(step / PI):
			game.sfx.play("click", -20.0, 0.35)
	var swing := sin(step) * 0.6 * clampf(vel.length() / 5.0, 0.0, 1.0)
	legs[0].rotation.x = swing
	legs[1].rotation.x = -swing
	torso.position.y = GUN_Y + absf(cos(step)) * 0.05 - duck * 0.45
	hips.scale.y = 1.0 - duck * 0.5
	var jump := gun_kick * float(T.v.gun_kick)
	gun_nodes[gun].position.z = -0.34 + jump * 0.13
	gun_nodes[gun].rotation.x = jump * 0.09
	gun_nodes[gun].rotation.z = randf_range(-0.05, 0.05) * jump
	# Blind fire holds the gun up over the cover.
	arms.position = Vector3(0, blind * 0.78, -blind * 0.18) + gun_shift
	torso.rotation.x = jump * (0.07 if gun == 1 else 0.018)
	# The club takes the right hand, so the left tucks the gun in.
	club_blend = lerpf(club_blend, 1.0 if club.busy() else 0.0, minf(1.0, delta * 20.0))
	arms.position += Vector3(-0.22, -0.16, 0.16) * club_blend
	arms.rotation.x = -0.55 * club_blend
	arms.rotation.y = 0.5 * club_blend
	# Bend at the hips into a lean.
	var right := Vector3(cos(torso.rotation.y), 0, -sin(torso.rotation.y))
	var side := Vector2(-aim.y, aim.x)
	var across := reach.dot(side)
	torso.position.x = right.x * across
	torso.position.z = right.z * across
	torso.rotation.z = -tilt * float(T.v.lean_tilt)
	body.follow(delta)

	if input.swap:
		gun = 1 - gun
		reload_time = 0.0
		fire_wait = 0.18
		gun_nodes[0].visible = gun == 0
		gun_nodes[1].visible = gun == 1
		game.sfx.play("reload", -6.0, 1.3)

	if reload_time > 0.0:
		reload_time -= delta
		gun_nodes[gun].rotation.x = sin(reload_time * 9.0) * 0.5
		if reload_time <= 0.0:
			ammo[gun] = mag[gun]
			game.sfx.play("reload", -3.0, 1.5)
		return
	if input.reload and ammo[gun] < mag[gun]:
		_reload()
	elif input.fire and fire_wait <= 0.0:
		if ammo[gun] <= 0:
			game.sfx.play("click")
			_reload()
		else:
			_fire()

# ---------------- jumping ----------------

# High enough for a lunge or a slamming arm to pass under.
func above() -> bool:
	return position.y > 0.55

func _gravity() -> float:
	return 8.0 * float(T.v.jump_high) / pow(float(T.v.jump_time), 2.0)

# From cover with nothing pressed you go over the top of it.
func _jump(move: Vector2) -> void:
	if air or reeling or hop > 0.0 or not travel.is_empty() or game.hook.state == "held":
		return
	var top := position.y
	if cover >= 0:
		var way := move.normalized() if move.length() > 0.3 else -cover_normal
		if not game.level.low[cover] and way.dot(-cover_normal) > 0.3:
			way = cover_normal
		_leave_cover()
		vel = way * float(T.v.move_speed) * 0.8
	position.y = top
	# The weight of the cable comes up with you.
	rise_speed = _gravity() * float(T.v.jump_time) / 2.0 * (sqrt(game.cord.pace()) if game.cord_on else 1.0)
	vel = vel.limit_length(float(T.v.move_speed))
	# A push from standing still carries you a step.
	if move.length() > 0.3 and vel.dot(move.normalized()) < float(T.v.move_speed) * 0.55:
		vel = move.normalized() * float(T.v.move_speed) * 0.55
	air = true
	crouch_on = false
	dash_time = 0.0
	stand_time = 0.1
	game.fx.smoke(position + Vector3(0, 0.1, 0), 0.8, 0.45)
	game.sfx.play("dash", -8.0, 1.25)
	game.sfx.play("servo", -10.0, 1.7)

func _fall(delta: float) -> void:
	var top: float = game.level.top_at(pos2) if position.y > 0.5 else 0.0
	if not air:
		if position.y <= top + 0.05:
			position.y = top
			return
		# Walked off the edge.
		air = true
		rise_speed = 0.0
	rise_speed -= _gravity() * delta
	position.y += rise_speed * delta
	fell = clampf(-rise_speed / 8.0, 0.0, 1.0)
	if top == 0.0 and position.y < 0.9:
		# Coming down beside something slides you clear of it.
		pos2 = game.level.resolve(pos2, RADIUS * clampf(1.0 - position.y / 0.9, 0.05, 1.0))
	if rise_speed < 0.0 and position.y <= top:
		position.y = top
		air = false
		if top == 0.0 and not game.level.gap_at(pos2):
			pos2 = game.level.resolve(pos2, RADIUS)
		if not game.level.gap_at(pos2):
			game.fx.smoke(position + Vector3(0, 0.1, 0), 1.0, 0.5)
			game.sfx.play("clank", -12.0, 0.5, 0.1)
			game.camera_kick(Vector2.ZERO, 0.08)
			vel *= 0.85

# Guns that could be shooting at you.
func _threats() -> Array:
	var found := []
	for e in game.enemies:
		if (e.type == "gunner" or e.type == "drone") and pos2.distance_to(e.pos2) < 17.0:
			found.append(e.pos2)
	return found

# Where Space would take you right now, or {} if it would do nothing new.
func _find_offer(move: Vector2) -> Dictionary:
	if not travel.is_empty() or air or position.y > 0.3:
		return {}
	var level: Node = game.level
	var pushing := move.length() > 0.3
	var toward := move.normalized() if pushing else aim
	if cover >= 0:
		# Already in cover: only offer another piece, in the direction you push.
		if not pushing or move.normalized().dot(cover_normal) < -0.9:
			return {}
		return level.best_spot(pos2, toward, true, _threats(), RADIUS, float(T.v.cover_jump), cover, game.cord.reaches)
	return level.best_spot(pos2, toward, false, _threats(), RADIUS, float(T.v.cover_reach), -1, game.cord.reaches)

func _go_to(spot: Dictionary) -> void:
	var from := pos2
	cover = -1
	lean = Vector2.ZERO
	var length := from.distance_to(spot.p)
	travel = {"from": from, "spot": spot, "t": 0.0, "time": clampf(length / float(T.v.cover_dash), 0.08, 1.2)}
	game.fx.smoke(position + Vector3(0, 0.3, 0), 0.9, 0.5)
	game.sfx.play("dash", -10.0, 0.8)

# Slide to the new cover, hopping anything low on the way.
func _travel(delta: float) -> void:
	travel.t += delta / travel.time
	var k := minf(1.0, travel.t)
	var spot: Dictionary = travel.spot
	var at: Vector2 = travel.from.lerp(spot.p, k)
	position.x = at.x
	position.z = at.y
	var over := false
	for i in game.level.walls.size():
		if game.level.walls[i].grow(0.3).has_point(at):
			over = true
	position.y = lerpf(position.y, 1.1 if over else 0.0, minf(1.0, delta * 22.0))
	vel = (spot.p - travel.from).normalized() * 8.0
	if k >= 1.0:
		if travel.has("hauled"):
			travel = {}
			vel = Vector2.ZERO
			position.y = 0.0
			return
		_enter(spot)
		travel = {}

func _enter(spot: Dictionary) -> void:
	cover = spot.i
	cover_normal = spot.n
	anchor = spot.p
	lean = Vector2.ZERO
	vel = Vector2.ZERO
	position.y = 0.0
	away_time = 0.0
	held = last_move
	stand_time = 0.0
	game.fx.smoke(position + Vector3(0, 0.2, 0), 0.8, 0.4)
	game.sfx.play("clank", -12.0, 0.6)

# Hauled off your feet and out of cover.
func grab(to: Vector2) -> void:
	air = false
	_leave_cover()
	crouch_on = false
	travel = {}
	stand_time = 0.4
	hidden_time = 0.0
	travel = {"from": pos2, "spot": {"p": to}, "t": 0.0, "time": 0.28, "hauled": true}

func _leave_cover() -> void:
	if cover >= 0 or not travel.is_empty():
		position.y = 0.0
	cover = -1
	lean = Vector2.ZERO

# Running into a piece of cover puts you into it.
func _auto_cover(delta: float, move: Vector2) -> void:
	if move.length() < 0.5 or aiming or stand_time > 0.0:
		press_time = 0.0
		return
	var level: Node = game.level
	for i in level.walls.size():
		if level.is_glass(i):
			continue
		for face in level.faces(i, RADIUS):
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(pos2, face.a, face.b)
			if near.distance_to(pos2) < 0.25 and move.normalized().dot(-face.n) > 0.85:
				if level.gap_at(near):
					return
				press_time += delta
				if press_time > float(T.v.cover_stick):
					press_time = 0.0
					_enter({"i": i, "p": near, "n": face.n})
				return
	press_time = 0.0

func _face_limits() -> Dictionary:
	var w: Rect2 = game.level.walls[cover]
	var tangent := Vector2(absf(cover_normal.y), absf(cover_normal.x))
	return {"t": tangent, "offset": (anchor - w.get_center()).dot(tangent), "half": tangent.dot(w.size) / 2.0}

# Cover can be shot away. Shuffle along to what is left, or lose it.
func _keep_cover() -> bool:
	var level: Node = game.level
	if level.shelters(cover, anchor, RADIUS + 0.3):
		return true
	for i in level.walls.size():
		if level.shelters(i, anchor, RADIUS + 0.9) and not level.is_glass(i):
			for face in level.faces(i, RADIUS):
				if face.n == cover_normal:
					cover = i
					anchor = Geometry2D.get_closest_point_to_segment(anchor, face.a, face.b)
					return true
	_leave_cover()
	game.hud.say("COVER GONE", 0.9)
	return false

# Slide along the cover, round its corners, and pull away from it to leave.
func _move_in_cover(delta: float, move: Vector2) -> void:
	var level: Node = game.level
	if not _keep_cover():
		return
	if level.gap_at(pos2):
		_leave_cover()
		return
	if held == Vector2.ZERO and move.dot(cover_normal) > 0.7:
		away_time += delta
		if away_time > float(T.v.cover_leave):
			_leave_cover()
			return
	else:
		away_time = 0.0
	var f := _face_limits()
	var slide := move.dot(f.t)
	var at_end: bool = absf(slide) > 0.3 and f.offset * signf(slide) >= f.half - 0.05
	end_time = end_time + delta if at_end else 0.0
	if at_end and end_time > float(T.v.cover_leave) and move.dot(-cover_normal) <= 0.3 and not aiming:
		# Run straight on past the end.
		_leave_cover()
		return
	if at_end:
		# At the end: push toward the cover as well to swing round the corner.
		if move.dot(-cover_normal) > 0.3:
			var side: Vector2 = f.t * signf(slide)
			var w: Rect2 = level.walls[cover]
			var turn: Vector2 = w.get_center() + side * (side.abs().dot(w.size) / 2.0 + RADIUS + 0.05)
			turn += cover_normal * (cover_normal.abs().dot(w.size) / 2.0)
			_go_to({"i": cover, "p": turn, "n": side})
		slide = 0.0
	vel = vel.move_toward(f.t * slide * float(T.v.move_speed) * float(T.v.cover_slide), delta * float(T.v.accel))

# Near an end of the cover, aiming past it leans you out round the corner.
func _wanted_lean() -> Vector2:
	if lean_input != 0.0:
		# Leaning near a corner steps you just far enough to see round it.
		var side_of := Vector2(-aim.y, aim.x) * lean_input
		var lim := _face_limits()
		var s := signf(side_of.dot(lim.t))
		if absf(side_of.dot(lim.t)) > 0.3 and lim.half - lim.offset * s < 1.5:
			return lim.t * s * (lim.half - lim.offset * s + 0.15)
		return Vector2.ZERO
	# Blind fire round the end of tall cover reaches out too.
	if stand_time <= 0.0 and (blind <= 0.0 or game.level.low[cover]):
		return Vector2.ZERO
	var f := _face_limits()
	var tall: bool = not game.level.low[cover]
	var side := signf(aim.dot(f.t))
	if tall and f.half <= 1.05:
		side = 1.0 if side >= 0.0 else -1.0
	var room: float = f.half - f.offset * side
	var past: bool = absf(aim.dot(f.t)) > 0.35
	if room < (2.2 if tall else 0.7) and (tall or past):
		return f.t * side * (room + RADIUS + 0.25)
	return Vector2.ZERO

# The upper body swings out to the side while Q or E is held.
func _lean_body(delta: float) -> void:
	tilt = lerpf(tilt, lean_input if travel.is_empty() and dash_time <= 0.0 else 0.0, minf(1.0, delta * float(T.v.lean_speed)))
	var want := Vector2(-aim.y, aim.x) * tilt * float(T.v.lean_reach)
	# Do not lean into a wall.
	reach = game.level.resolve(pos2 + want, 0.2) - pos2

# What an enemy has to hit: only head and shoulder while leaning.
func hit_point() -> Vector2:
	return pos2 + reach

func hit_radius() -> float:
	if absf(tilt) > 0.5:
		return 0.28
	return 0.36 if crouch_on or cover >= 0 else RADIUS

func _update_beam() -> void:
	beam.visible = aim_blend > 0.5 and reload_time <= 0.0 and float(T.v.laser) > 0.0
	beam_mat.albedo_color = Color(1.0, 0.15, 0.1) * maxf(1.0, float(T.v.laser))
	beam_mat.albedo_color.a = minf(1.0, 0.55 * float(T.v.laser))
	if not beam.visible:
		return
	var from := muzzle.global_position
	var start := Vector2(from.x, from.z)
	var end := start + aim * 22.0
	var skip: Array = game.level.near_cover(pos2)
	var t: float = minf(1.0, game.level.ray(start, end, skip))
	for e in game.enemies:
		var close := Geometry2D.get_closest_point_to_segment(e.pos2, start, end)
		if close.distance_to(e.pos2) < e.radius:
			t = minf(t, start.distance_to(close) / 22.0)
	var length := maxf(0.05, 22.0 * t)
	var d3 := Vector3(aim.x, 0, aim.y)
	beam.global_transform = Transform3D(Basis.looking_at(d3).scaled_local(Vector3(1, 1, length)), from + d3 * length * 0.5)

func reload_length() -> float:
	# Behind cover you can take your time, which makes you quicker.
	return (0.95 if gun == 0 else 1.15) * float(T.v.reload) * (float(T.v.cover_reload) if cover >= 0 else 1.0)

func _reload() -> void:
	reload_time = reload_length()
	game.sfx.play("reload", -3.0, 0.8)
	for i in (3 if gun == 0 else 2):
		game.fx.shell(muzzle.global_position, Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.2, gun == 1)

func _fire() -> void:
	var big := gun == 1
	if not game.endless_ammo:
		ammo[gun] -= 1
	fire_wait += 1.0 / float(T.v.scatter_rate if big else T.v.carbine_rate)
	fire_wait = maxf(fire_wait, 0.0)
	var m := muzzle.global_position
	var d3 := Vector3(aim.x, 0, aim.y)
	# Bullets start at the robot's chest so nothing point-blank can be missed.
	var start := hit_point() + Vector2(-aim.y, aim.x) * 0.25
	var loose := 1.0 + blind * float(T.v.blind_spread)
	if crouch_on and cover < 0:
		loose *= 0.7
	elif cover >= 0 and aiming:
		# The gun rests on it.
		loose *= float(T.v.cover_steady)
	if big:
		var pellets := int(T.v.scatter_pellets)
		var width := float(T.v.scatter_width)
		for i in pellets:
			var a := deg_to_rad((width * (float(i) / maxf(pellets - 1, 1) - 0.5) + randf_range(-2.0, 2.0)) * (0.6 if aiming else 1.15) * (1.0 + blind * 0.8))
			game.bullet(start, aim.rotated(a), float(T.v.bullet_speed) * randf_range(0.85, 1.05), float(T.v.scatter_damage), 5.5, 0.22, true)
	else:
		var spread := deg_to_rad(float(T.v.carbine_spread) * (1.0 + bloom * float(T.v.bloom)) * (float(T.v.aim_tight) if aiming else float(T.v.hip_loose)) * loose)
		game.bullet(start, aim.rotated(randf_range(-spread, spread)), float(T.v.bullet_speed), float(T.v.carbine_damage), 4.0, 0.6, false)
		bloom = minf(1.0, bloom + 0.16)
	var side := Vector3(-aim.y, 0, aim.x)
	game.fx.shell(arms.global_position + side * 0.4 + d3 * 0.25, side, big)
	game.fx.muzzle(m, d3, big)
	game.fx.light(m + Vector3(0, 0.35, 0), Color(1.0, 0.72, 0.4), 6.5 * float(T.v.flash) * (1.6 if big else 1.0), 10.0 if big else 7.5, 0.06)
	game.fx.spray(m, d3, Color(1.0, 0.65, 0.2), 7 if big else 2, 16.0, 0.3, 0.12)
	gun_kick = 1.0
	thrown = clampf(thrown + deg_to_rad(float(T.v.aim_throw)) * randf_range(-1.0, 1.0) * (2.5 if big else 1.0), -0.6, 0.6)
	push -= aim * (7.0 if big else 0.7) * float(T.v.recoil_push)
	game.camera_kick(-aim * (0.55 if big else 0.13), 0.34 if big else 0.09)
	if big:
		game.sfx.play("scatter", 2.0, 1.0, 0.05)
	else:
		game.sfx.play("shot%d" % (randi() % 3), 0.0, 1.0, 0.05)
	# Pitch the click up as the magazine runs low, as a warning you can hear.
	if ammo[gun] <= (1 if big else 7):
		game.sfx.play("click", -6.0, 1.6 - ammo[gun] * 0.06)
