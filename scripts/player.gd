extends Node3D
# The robot: movement, aiming, dashing and both guns.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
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

	var carbine := Node3D.new()
	carbine.position = Vector3(0.5, -0.06, -0.3)
	torso.add_child(carbine)
	B.box(carbine, Vector3(0.18, 0.2, 0.6), dark, Vector3(0, 0, -0.15))
	B.tube(carbine, 0.055, 0.055, 0.55, steel, Vector3(0, 0.02, -0.65), Vector3(PI / 2, 0, 0))
	B.box(carbine, Vector3(0.1, 0.22, 0.14), steel, Vector3(0, -0.17, -0.1))
	gun_nodes.append(carbine)

	var scatter := Node3D.new()
	scatter.position = carbine.position
	torso.add_child(scatter)
	B.box(scatter, Vector3(0.28, 0.24, 0.5), dark, Vector3(0, 0, -0.1))
	for side in [-1.0, 1.0]:
		B.tube(scatter, 0.085, 0.085, 0.5, steel, Vector3(0.08 * side, 0.02, -0.55), Vector3(PI / 2, 0, 0))
	scatter.visible = false
	gun_nodes.append(scatter)

	muzzle = Marker3D.new()
	muzzle.position = Vector3(0.5, -0.04, -1.3)
	torso.add_child(muzzle)

	torch = SpotLight3D.new()
	torch.position = Vector3(0, 0.45, -0.4)
	torch.rotation.x = -0.16
	torch.light_color = Color(0.85, 0.92, 1.0)
	torch.light_energy = 7.0
	torch.light_volumetric_fog_energy = 3.0
	torch.spot_range = 18.0
	torch.spot_angle = 32.0
	torch.shadow_enabled = true
	torso.add_child(torch)
	B.lamp(self, Color(0.65, 0.8, 0.9), 0.7, 4.5, Vector3(0, 2.6, 0.5))

func control(delta: float, input: Dictionary) -> void:
	var move: Vector2 = input.move
	var want_aim: Vector2 = input.aim
	if want_aim.length() > 0.1:
		aim = want_aim.normalized()
	invuln -= delta
	dash_wait -= delta
	fire_wait -= delta
	bloom = maxf(0.0, bloom - delta * 3.5)
	gun_kick = lerpf(gun_kick, 0.0, minf(1.0, delta * 16.0))

	if input.cover:
		if cover >= 0:
			cover = -1
		else:
			_take_cover()
	if input.fire or input.peek:
		if crouched:
			fire_wait = maxf(fire_wait, 0.09)
		stand_time = 0.35
	stand_time -= delta

	if input.dash and dash_wait <= 0.0:
		cover = -1
		dash_dir = move.normalized() if move.length() > 0.1 else aim
		dash_time = 0.16
		dash_wait = 0.75
		invuln = maxf(invuln, 0.22)
		game.sfx.play("dash", -6.0)

	if dash_time > 0.0:
		dash_time -= delta
		vel = dash_dir * 24.0
		game.fx.spray(position + Vector3(0, 0.4, 0), Vector3(-dash_dir.x, 0.1, -dash_dir.y), Color(0.3, 0.8, 1.0), 2, 5.0, 0.4, 0.2)
		if dash_time <= 0.0:
			vel = dash_dir * float(T.v.move_speed)
	elif cover >= 0:
		_move_in_cover(delta, move)
	else:
		vel = vel.move_toward(move.limit_length(1.0) * float(T.v.move_speed), delta * 70.0)
	push = push.lerp(Vector2.ZERO, minf(1.0, delta * 12.0))
	if cover >= 0:
		push = Vector2.ZERO
	pos2 = game.level.resolve(pos2 + (vel + push) * delta, RADIUS)
	crouched = cover >= 0 and stand_time <= 0.0 and pos2.distance_to(pos2.clamp(game.level.walls[cover].position, game.level.walls[cover].end)) < RADIUS + 0.3
	duck = lerpf(duck, 1.0 if crouched else 0.0, minf(1.0, delta * 18.0))

	# Torso follows the aim; legs follow the movement.
	torso.rotation.y = atan2(-aim.x, -aim.y)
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
	gun_nodes[gun].position.z = -0.3 + gun_kick * 0.28
	gun_nodes[gun].rotation.x = gun_kick * 0.2
	torso.rotation.x = gun_kick * (0.08 if gun == 1 else 0.025)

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

func _take_cover() -> void:
	var level: Node = game.level
	var i: int = level.nearest_cover(pos2, 3.5)
	if i < 0:
		return
	var w: Rect2 = level.walls[i]
	# Get on the side away from where you are aiming, if it is close.
	var spot: Vector2 = level.cover_spot(i, pos2 + aim * 12.0, RADIUS, pos2.x - w.get_center().x if w.size.x >= w.size.y else pos2.y - w.get_center().y)
	if spot.distance_to(pos2) > 3.5:
		var threat := w.get_center() * 2.0 - pos2
		spot = level.cover_spot(i, threat, RADIUS, pos2.x - w.get_center().x if w.size.x >= w.size.y else pos2.y - w.get_center().y)
	cover = i
	var from_wall := spot - spot.clamp(w.position, w.end)
	cover_normal = from_wall.normalized()
	# Vault to the spot.
	game.fx.smoke(position + Vector3(0, 0.3, 0), 0.9, 0.5)
	position.x = spot.x
	position.z = spot.y
	vel = Vector2.ZERO
	game.sfx.play("clank", -10.0, 0.6)

# Slide along the cover; push away from it to leave.
func _move_in_cover(delta: float, move: Vector2) -> void:
	var w: Rect2 = game.level.walls[cover]
	if move.dot(cover_normal) > 0.75:
		cover = -1
		return
	var tangent := Vector2(absf(cover_normal.y), absf(cover_normal.x))
	var slide := move.dot(tangent)
	var offset := (pos2 - w.get_center()).dot(tangent)
	var limit := tangent.dot(w.size) / 2.0 + 0.1
	if (offset >= limit and slide > 0.0) or (offset <= -limit and slide < 0.0):
		slide = 0.0
	vel = vel.move_toward(tangent * slide * float(T.v.move_speed) * 0.6, delta * 70.0)

func _reload() -> void:
	reload_time = 0.95 if gun == 0 else 1.15
	game.sfx.play("reload", -3.0, 0.8)
	for i in (3 if gun == 0 else 2):
		game.fx.shell(muzzle.global_position, Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.2, gun == 1)

func _fire() -> void:
	var big := gun == 1
	ammo[gun] -= 1
	fire_wait += 1.0 / float(T.v.scatter_rate if big else T.v.carbine_rate)
	fire_wait = maxf(fire_wait, 0.0)
	var m := muzzle.global_position
	var d3 := Vector3(aim.x, 0, aim.y)
	# Bullets start at the robot's chest so nothing point-blank can be missed.
	var start := pos2 + Vector2(-aim.y, aim.x) * 0.3
	if big:
		for i in 9:
			var a := deg_to_rad((i - 4) * 3.4 + randf_range(-2.0, 2.0))
			game.bullet(start, aim.rotated(a), float(T.v.bullet_speed) * randf_range(0.85, 1.05), float(T.v.scatter_damage), 5.5, 0.22, true)
	else:
		var spread := deg_to_rad(float(T.v.carbine_spread) * (1.0 + bloom * 1.8))
		game.bullet(start, aim.rotated(randf_range(-spread, spread)), float(T.v.bullet_speed), float(T.v.carbine_damage), 4.0, 0.6, false)
		bloom = minf(1.0, bloom + 0.16)
	var side := Vector3(-aim.y, 0, aim.x)
	game.fx.shell(position + side * 0.55 + Vector3(0, GUN_Y, 0) + d3 * 0.2, side, big)
	var power := 2.6 if big else 1.0
	game.fx.flash(m, Color(1.0, 0.78, 0.4), 1.1 * (1.7 if big else 1.0) * randf_range(0.8, 1.2), 0.06, 0.4)
	game.fx.flash(m + d3 * 0.45, Color(1.0, 0.5, 0.15), 0.6 * power, 0.05, 0.2)
	game.fx.light(m + Vector3(0, 0.35, 0), Color(1.0, 0.68, 0.32), 5.5 * float(T.v.flash) * (1.6 if big else 1.0), 9.0 if big else 7.0, 0.09)
	game.fx.spray(m, d3, Color(1.0, 0.7, 0.25), int(5 * power), 14.0, 0.35, 0.14)
	gun_kick = 1.0
	push -= aim * (7.0 if big else 0.9) * float(T.v.recoil_push)
	game.camera_kick(-aim * (0.55 if big else 0.13), 0.34 if big else 0.09)
	if big:
		game.sfx.play("scatter", 1.0)
	else:
		game.sfx.play("shot", -3.0, 1.0, 0.09)
	# Pitch the click up as the magazine runs low, as a warning you can hear.
	if ammo[gun] <= (1 if big else 7):
		game.sfx.play("click", -6.0, 1.6 - ammo[gun] * 0.06)
