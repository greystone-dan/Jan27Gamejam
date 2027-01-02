extends Node3D
# Blocks of concrete hung on chains over places robots come through. A level lists them under
# "loads". Throw the loop on one, wait for company, then hold E: the chain parts and it comes down
# on whatever is underneath. After that it is a loose lump like any other.
const B := preload("res://scripts/build.gd")
const HIGH := 3.0
const HURT := 220.0
const WIDE := 1.9                # how near to where it lands it still crushes

var game: Node
var hung: Array = []             # {"body", "chain", "mark"}
var falling: Array = []
var _wait: StandardMaterial3D    # the ring while there is nobody under it
var _now: StandardMaterial3D     # and while there is: pull
var _time := 0.0

func build(of: Node, at: Array) -> void:
	game = of
	var steel := B.mat(Color(0.09, 0.08, 0.07), 0.8, 0.4)
	_wait = B.mat(Color(0.3, 0.16, 0.02), 0.0, 0.8, Color(1.0, 0.6, 0.1), 0.7)
	_now = B.mat(Color(0.03, 0.3, 0.1), 0.0, 0.8, Color(0.2, 1.0, 0.45), 2.6)
	for p: Vector2 in at:
		var body: RigidBody3D = game.props.add("lump", Vector3(p.x, HIGH, p.y))
		body.freeze = true
		body.r = 0.75
		body.set_meta("r", body.r)
		for c in body.get_children():
			if c is MeshInstance3D:
				c.scale = Vector3(2.4, 2.0, 2.4)
			elif c is CollisionShape3D:
				var box := BoxShape3D.new()
				box.size = Vector3(1.2, 0.72, 1.0)
				c.shape = box
		var chain := Node3D.new()
		chain.position = Vector3(p.x, 0, p.y)
		add_child(chain)
		for i in 14:
			B.box(chain, Vector3(0.14, 0.2, 0.04) if i % 2 == 0 else Vector3(0.04, 0.2, 0.14), steel, Vector3(0, HIGH + 0.5 + i * 0.17, 0))
		var mark := Node3D.new()
		mark.position = Vector3(p.x, 0.03, p.y)
		add_child(mark)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.85
		ring.outer_radius = 0.95
		B.node(mark, ring, _wait, Vector3.ZERO)
		B.lamp(self, Color(1.0, 0.7, 0.3), 1.4, 3.5, Vector3(p.x, HIGH + 1.2, p.y))
		# A plumb line from the block to the middle of its ring, so you can see where it will land.
		for i in 9:
			B.box(mark, Vector3(0.035, 0.17, 0.035), _wait, Vector3(0, 0.15 + i * 0.3, 0))
		hung.append({"body": body, "chain": chain, "mark": mark, "at": p})

func holds(body: RigidBody3D) -> bool:
	return hung.any(func(h: Dictionary) -> bool: return h.body == body)

func release(body: RigidBody3D) -> void:
	for i in range(hung.size() - 1, -1, -1):
		var h: Dictionary = hung[i]
		if h.body != body:
			continue
		hung.remove_at(i)
		h.chain.queue_free()
		h.mark.queue_free()
		body.freeze = false
		body.sleeping = false
		body.linear_velocity = Vector3(0, -3.0, 0)
		falling.append(body)
		game.sfx.play("clank", 2.0, 0.45)

# Whether a robot is standing where this one would crush it.
func caught(at: Vector2) -> bool:
	return game.enemies.any(func(e: Node) -> bool: return not e.dead and e.type != "drone" and e.pos2.distance_to(at) <= WIDE + e.radius)

func _physics_process(delta: float) -> void:
	_time += delta
	for h: Dictionary in hung:
		var under := caught(h.at)
		for part in h.mark.get_children():
			part.material_override = _now if under else _wait
		var beat := 1.0 + (0.09 * sin(_time * 14.0) if under else 0.0)
		h.mark.scale = Vector3(beat, 1.0, beat)
	for i in range(falling.size() - 1, -1, -1):
		var body: Variant = falling[i]
		if not is_instance_valid(body):
			falling.remove_at(i)
		elif body.global_position.y < 0.75:
			falling.remove_at(i)
			_land(Vector2(body.global_position.x, body.global_position.z))

func _land(at: Vector2) -> void:
	for e in game.enemies.duplicate():
		if e.dead or e.pos2.distance_to(at) > WIDE + e.radius:
			continue
		var way: Vector2 = (e.pos2 - at).normalized()
		if e.damage(HURT, way, 12.0):
			game._kill(e, way)
	var floor_at := Vector3(at.x, 0.15, at.y)
	game.props.push(floor_at, 3.5, 9.0)
	game.fx.spray(floor_at, Vector3.UP, Color(0.75, 0.72, 0.66), 60, 9.0, 1.4, 0.5)
	game.fx.light(floor_at, Color(1.0, 0.75, 0.45), 4.0, 7.0, 0.15)
	# A tonne of concrete: a ring of dust off the floor, cracks where it struck, and a beat to feel it.
	game.fx.wave(floor_at, 4.5, 14.0, 0.7, 1.0)
	game.fx.scorch(Vector3(at.x, 0.02, at.y), 1.5, 1.0)
	for i in 7:
		var out := Vector2.from_angle(i * TAU / 7.0 + randf() * 0.5)
		game.fx.smoke(floor_at + Vector3(out.x, 0.25, out.y) * 1.1, 1.5, 1.3, Color(0.42, 0.4, 0.36, 0.45))
	game._freeze(70)
	game.camera_kick(Vector2.ZERO, 0.9)
	game.sfx.play("stone", 4.0, 0.5)
