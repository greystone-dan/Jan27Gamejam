extends Node3D
# Three enemy types and an explosive barrel.
#  drone:   a floating robot that keeps its distance and fires slow bolts
#  crawler: flesh with tentacles that rushes and lunges
#  brute:   flesh fused into a machine frame; winds up, then charges
#  barrel:  does not move; explodes
const B := preload("res://scripts/build.gd")

const STATS := {
	"drone": {"hp": 55.0, "r": 0.5, "speed": 4.0, "mass": 1.0, "y": 1.0},
	"crawler": {"hp": 38.0, "r": 0.48, "speed": 6.0, "mass": 0.8, "y": 0.5},
	"brute": {"hp": 320.0, "r": 0.95, "speed": 2.6, "mass": 4.5, "y": 1.1},
	"barrel": {"hp": 30.0, "r": 0.5, "speed": 0.0, "mass": 100.0, "y": 0.7},
}

var type := "drone"
var hp := 1.0
var radius := 0.5
var speed := 3.0
var mass := 1.0
var height := 1.0
var vel := Vector2.ZERO
var push := Vector2.ZERO
var state := "move"
var timer := 0.0
var cooldown := 1.5
var hit_flash := 0.0
var stagger := 0.0
var born := 0.6
var strafe := 1.0
var time := 0.0
var dead := false

var body: Node3D
var legs: Array[Node3D] = []
var flash_mat: StandardMaterial3D
var meshes: Array[MeshInstance3D] = []
var eye_mat: StandardMaterial3D

var pos2: Vector2:
	get:
		return Vector2(position.x, position.z)
	set(v):
		position.x = v.x
		position.z = v.y

func setup(kind: String, at: Vector2) -> void:
	type = kind
	var s: Dictionary = STATS[kind]
	hp = s.hp
	radius = s.r
	speed = s.speed * randf_range(0.9, 1.1)
	mass = s.mass
	height = s.y
	pos2 = at
	strafe = 1.0 if randf() < 0.5 else -1.0
	time = randf() * 10.0
	cooldown = randf_range(0.8, 2.2)
	if kind == "barrel":
		born = 0.0
	body = Node3D.new()
	add_child(body)
	flash_mat = B.unshaded(Color(1.6, 1.5, 1.4))
	call("_build_" + kind)
	_collect(body)

func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			meshes.append(c)
			c.set_meta("mat", c.material_override)
		_collect(c)

func _build_drone() -> void:
	var shell := B.mat(Color(0.62, 0.66, 0.74), 0.25, 0.4)
	var dark := B.mat(Color(0.12, 0.13, 0.15), 0.6, 0.5)
	eye_mat = B.mat(Color(0.2, 0.05, 0.02), 0, 1, Color(1.0, 0.35, 0.05), 3.0)
	B.box(body, Vector3(0.75, 0.42, 0.8), shell)
	B.box(body, Vector3(0.5, 0.2, 0.5), dark, Vector3(0, 0.3, 0.05))
	B.ball(body, 0.15, eye_mat, Vector3(0, 0, -0.42))
	for side in [-1.0, 1.0]:
		B.tube(body, 0.28, 0.28, 0.12, dark, Vector3(0.62 * side, 0.05, 0))
		B.box(body, Vector3(0.14, 0.14, 0.7), dark, Vector3(0.3 * side, -0.2, -0.25))

func _build_crawler() -> void:
	var flesh := B.mat(Color(0.55, 0.13, 0.13), 0.0, 0.3, Color(0.35, 0.02, 0.02), 0.6)
	eye_mat = B.mat(Color(0.3, 0.2, 0.0), 0, 1, Color(1.0, 0.85, 0.2), 2.5)
	B.ball(body, 0.46, flesh, Vector3.ZERO, 0.75)
	B.ball(body, 0.28, flesh, Vector3(0.12, 0.18, 0.28))
	B.ball(body, 0.09, eye_mat, Vector3(-0.13, 0.12, -0.4))
	B.ball(body, 0.06, eye_mat, Vector3(0.14, 0.2, -0.37))
	for i in 6:
		var pivot := Node3D.new()
		pivot.rotation.y = TAU * i / 6.0 + 0.5
		body.add_child(pivot)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.1, 0.35)
		pivot.add_child(knee)
		for j in 4:
			B.ball(knee, 0.14 - j * 0.028, flesh, Vector3(0, -j * 0.09, j * 0.17))
		legs.append(knee)

func _build_brute() -> void:
	var steel := B.mat(Color(0.48, 0.5, 0.55), 0.25, 0.45)
	var flesh := B.mat(Color(0.48, 0.1, 0.11), 0.0, 0.28, Color(0.35, 0.02, 0.03), 0.7)
	eye_mat = B.mat(Color(0.2, 0.0, 0.0), 0, 1, Color(1.0, 0.08, 0.05), 3.0)
	B.box(body, Vector3(1.3, 0.9, 1.1), steel)
	B.ball(body, 0.72, flesh, Vector3(0, 0.45, 0.15))
	B.ball(body, 0.42, flesh, Vector3(0.55, 0.65, -0.1))
	B.box(body, Vector3(0.7, 0.18, 0.1), eye_mat, Vector3(0, 0.15, -0.58))
	B.box(body, Vector3(0.38, 0.38, 1.3), steel, Vector3(-0.86, -0.1, -0.2))
	for j in 6:
		B.ball(body, 0.24 - j * 0.022, flesh, Vector3(0.82 + sin(j * 0.9) * 0.15, -j * 0.12, -j * 0.18))
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0.45 * side, -0.55, 0)
		body.add_child(leg)
		B.box(leg, Vector3(0.36, 0.7, 0.5), steel, Vector3(0, -0.2, 0))
		legs.append(leg)

func _build_barrel() -> void:
	var red := B.mat(Color(0.55, 0.09, 0.05), 0.5, 0.45)
	B.tube(body, 0.45, 0.45, 1.3, red)
	B.tube(body, 0.48, 0.48, 0.14, B.mat(Color(0.25, 0.18, 0.02), 0, 1, Color(1.0, 0.7, 0.05), 1.3), Vector3(0, 0.25, 0))
	B.tube(body, 0.47, 0.47, 0.1, B.mat(Color(0.1, 0.1, 0.1), 0.6, 0.4), Vector3(0, -0.4, 0))

func damage(amount: float, dir: Vector2, force: float) -> bool:
	hp -= amount
	hit_flash = 0.07
	push += dir * force / mass
	if type != "barrel" and (type != "brute" or amount > 30.0):
		stagger = maxf(stagger, 0.08)
	return hp <= 0.0

func think(delta: float, game: Node) -> void:
	time += delta
	hit_flash -= delta
	var lit := hit_flash > 0.0
	for m in meshes:
		m.material_override = flash_mat if lit else m.get_meta("mat")

	if born > 0.0:
		born -= delta
		var k := clampf(1.0 - born / 0.6, 0.05, 1.0)
		body.scale = Vector3(k, k, k)
		position.y = height * k
		return
	if type == "barrel":
		position.y = height
		return

	var to: Vector2 = game.player.pos2 - pos2
	var dist := to.length()
	var dir := to / maxf(dist, 0.01)
	var sees: bool = game.level.ray(pos2, game.player.pos2) > 1.0
	var want := Vector2.ZERO
	cooldown -= delta
	stagger -= delta
	timer -= delta

	match type:
		"drone":
			if state == "move":
				var side := Vector2(-dir.y, dir.x) * strafe
				if not sees or dist > 9.5:
					want = dir + side * 0.35
				elif dist < 6.0:
					want = -dir + side * 0.6
				else:
					want = side * 0.75
				if cooldown <= 0.0 and sees and dist < 13.0:
					state = "aim"
					timer = 0.45
			else:
				eye_mat.emission_energy_multiplier = 3.0 + (0.45 - timer) * 16.0
				if timer <= 0.0:
					state = "move"
					cooldown = randf_range(1.6, 2.6)
					strafe = -strafe
					eye_mat.emission_energy_multiplier = 3.0
					game.enemy_shot(pos2 + dir * 0.7, dir)
		"crawler":
			if state == "move":
				want = (dir + Vector2(-dir.y, dir.x) * sin(time * 4.0) * 0.45).normalized()
				if dist < 2.6 and cooldown <= 0.0:
					state = "coil"
					timer = 0.22
			elif state == "coil":
				if timer <= 0.0:
					state = "lunge"
					timer = 0.25
					vel = dir * 13.0
			elif timer <= 0.0:
				state = "move"
				cooldown = 0.9
			if dist < radius + 0.6:
				game.hurt_player(8.0, dir)
		"brute":
			if state == "move":
				want = dir
				if dist < 9.0 and cooldown <= 0.0 and sees:
					state = "windup"
					timer = 0.7
					game.sfx.play("spawn", -4.0, 0.6)
			elif state == "windup":
				body.position.x = sin(time * 60.0) * 0.07
				vel = -dir * 0.6
				if timer <= 0.0:
					state = "charge"
					timer = 0.75
					vel = dir * 14.0
					body.position.x = 0.0
			elif timer <= 0.0:
				state = "move"
				cooldown = 2.4
			if dist < radius + 0.65:
				game.hurt_player(22.0 if state == "charge" else 12.0, dir)

	if state == "move":
		var target := want * speed * (0.15 if stagger > 0.0 else 1.0)
		vel = vel.lerp(target, minf(1.0, delta * 8.0))
	elif state == "aim" or state == "coil":
		vel = vel.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))

	push = push.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))
	pos2 = game.level.resolve(pos2 + (vel + push) * delta, radius)

	var face := dir if state != "charge" else vel.normalized()
	rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.y), minf(1.0, delta * 10.0))

	match type:
		"drone":
			position.y = height + sin(time * 3.0) * 0.12
			body.rotation.x = -0.18 * clampf(vel.length() / speed, 0.0, 1.0)
		"crawler":
			position.y = height + absf(sin(time * 9.0)) * 0.08
			body.scale = Vector3(1, 0.7, 1.15) if state == "coil" else Vector3.ONE
			for i in legs.size():
				legs[i].rotation.x = sin(time * 14.0 + i * 2.1) * 0.35
		"brute":
			position.y = height + absf(sin(time * 5.0)) * 0.09
			for i in legs.size():
				legs[i].rotation.x = sin(time * 5.0 + i * PI) * 0.45 * clampf(vel.length() / 2.0, 0.0, 1.0)
