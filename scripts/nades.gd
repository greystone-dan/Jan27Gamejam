extends Node3D
# His grenades, lobbed from under the gun to where he points. V throws a frag; hold V to let the coil
# charge one with plasma instead. They bounce off walls and cover, and roll.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const FALL := 17.0
const SIZE := 0.1

var game: Node
var left := 3.0
var held := 0.0
var flying: Array = []
var _down := false

func most() -> int:
	return int(T.v.nade_carry)

func step(delta: float) -> void:
	left = minf(float(most()), left + delta / maxf(0.1, float(T.v.nade_refill)))
	for i in range(flying.size() - 1, -1, -1):
		if _fly(flying[i], delta):
			flying[i].n.queue_free()
			flying.remove_at(i)

# Called every frame with whether the button is down.
func control(down: bool, aim: Vector2, far: float, delta: float) -> void:
	var tint: Color = game.coil.tint
	if down and left >= 1.0:
		held += delta
		if held > 0.18:
			# The coil feeds it: threads run from his arm to the gun.
			var m: Vector3 = game.player.muzzle()
			var k := minf(1.0, held / 0.55)
			if game.fx.air:
				game.fx.air.ion_color = tint
				game.fx.air.puff(m, m, 0.22 + 0.1 * k, Vector4.ZERO, {"ions": 7.0 * k * delta, "swirl": 40.0 * delta, "rag": 0.5})
				if randf() < delta * 30.0:
					game.fx.air.sparks(m, Vector3.UP, 2, 2.0, 1.2, 0.35, 1.1, tint, {"wind": 4.0, "size": 0.7, "radius": 0.2})
			if randf() < delta * 12.0:
				game.fx.arc(m + Vector3(randf_range(-0.4, 0.4), randf_range(-0.5, 0.2), randf_range(-0.4, 0.4)), m, 0.06, 0.016)
			if not _down and held >= 0.55:
				_down = true
				game.fx.light(m, tint, 5.0, 4.0, 0.15)
				game.sfx.play("zap", -6.0, 1.5)
	elif held > 0.0:
		throw(held >= 0.55, aim, far)
		held = 0.0
		_down = false
	elif down and not _down:
		_down = true
		game.hud.say("NO GRENADES", 0.6)
		game.sfx.play("click")
	elif not down:
		_down = false

func throw(plasma: bool, aim: Vector2, far: float) -> void:
	left -= 1.0
	var m: Vector3 = game.player.muzzle()
	var from: Vector2 = game.player.hit_point() + aim * 0.5
	far = clampf(far, 2.0, 13.0) - 0.5
	var time := clampf(far / 13.0, 0.28, 0.85)
	# It lands a little short and rolls the rest.
	var flat := aim * far * 0.86 / time
	launch(Vector3(from.x, m.y, from.y), Vector3(flat.x, FALL * time * 0.5 - m.y / time, flat.y), plasma, time + float(T.v.nade_fuse))
	var d3 := Vector3(aim.x, 0.25, aim.y).normalized()
	game.fx.muzzle(m, d3, false, game.coil.tint if plasma else Color(1.0, 0.62, 0.22))
	game.fx.smoke(m + d3 * 0.2, 0.5, 0.8, Color(0.4, 0.4, 0.4, 0.5))
	game.player.gun_kick = 1.0
	game.player.push -= aim * 2.0
	game.camera_kick(-aim * 0.2, 0.1)
	game.sfx.play("thump", 0.0)

func launch(at: Vector3, vel: Vector3, plasma: bool, fuse: float) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = at
	var tint: Color = game.coil.tint
	var shell := CapsuleMesh.new()
	shell.radius = 0.075
	shell.height = 0.26
	B.node(n, shell, B.mat(Color(0.16, 0.17, 0.15), 0.8, 0.4))
	var band := CylinderMesh.new()
	band.top_radius = 0.08
	band.bottom_radius = 0.08
	band.height = 0.05
	var lit := B.mat(Color(0.02, 0.02, 0.02), 0.0, 0.5, tint if plasma else Color(1.0, 0.25, 0.05), 5.0)
	B.node(n, band, lit)
	var lamp := B.lamp(n, tint if plasma else Color(1.0, 0.3, 0.08), 0.8, 2.5, Vector3.ZERO)
	var g := {"n": n, "p": at, "v": vel, "fuse": fuse, "all": fuse, "plasma": plasma, "lit": lit, "lamp": lamp, "spin": randf_range(8, 14)}
	flying.append(g)
	if game.fx.air:
		game.fx.air.burner(func() -> Variant: return g.p if g.fuse > 0.0 else null, fuse, 0.11,
			Vector4.ZERO if plasma else Vector4(1.6, 0.6, 0, 0), {"fade": false, "ions": 5.0 if plasma else 0.0, "rag": 0.3})

func _fly(g: Dictionary, delta: float) -> bool:
	g.fuse -= delta
	g.v.y -= FALL * delta
	var from := Vector2(g.p.x, g.p.z)
	var to := from + Vector2(g.v.x, g.v.z) * delta
	# Over low cover while it is high enough.
	var over: Array = game.level.all_low() if g.p.y > 1.2 else []
	var wall: Dictionary = game.level.strike(from, to, over)
	if not wall.is_empty() and wall.n == Vector2.ZERO:
		# It came down inside something: out by the nearest side, and it stops there.
		to = game.level.resolve(from, SIZE + 0.05)
		g.v = Vector3(0, minf(g.v.y, 0.0), 0)
	elif not wall.is_empty():
		var flat := Vector2(g.v.x, g.v.z).bounce(wall.n) * 0.45
		g.v.x = flat.x
		g.v.z = flat.y
		to = from.lerp(to, wall.t) + wall.n * 0.06
		_knock(g, Vector3(wall.n.x, 0, wall.n.y))
	g.p = Vector3(to.x, g.p.y + g.v.y * delta, to.y)
	var ground: float = (game.level.top_at(to) if g.p.y > 1.0 else 0.0) + SIZE
	if g.p.y < ground:
		g.p.y = ground
		if g.v.y < -2.2:
			_knock(g, Vector3.UP)
		g.v.y = absf(g.v.y) * 0.36 if g.v.y < -1.2 else 0.0
		g.v.x *= 0.68
		g.v.z *= 0.68
		g.spin *= 0.6
	g.n.position = g.p
	g.n.rotate_x(g.spin * delta)
	g.n.rotate_z(g.spin * 0.6 * delta)
	# It blinks faster as it runs out.
	var k: float = clampf(g.fuse / g.all, 0.0, 1.0)
	var blink := 1.0 if fmod(g.fuse, 0.06 + 0.2 * k) < 0.04 + 0.05 * k else 0.15
	g.lit.emission_energy_multiplier = 9.0 * blink
	g.lamp.light_energy = 2.2 * blink
	# A direct hit sets it off.
	for e in game.enemies:
		if not e.dead and g.p.y < 1.9 and e.pos2.distance_to(to) < e.radius + 0.15 and g.fuse < g.all - 0.05:
			g.fuse = 0.0
	if g.fuse > 0.0:
		return false
	if g.plasma:
		game.plasma_blast(g.p, float(T.v.plasma_size))
	else:
		game._blast(g.p, float(T.v.nade_size), float(T.v.nade_hurt), 16.0)
	return true

func _knock(g: Dictionary, n: Vector3) -> void:
	game.fx.spray(g.p, n, Color(1.0, 0.8, 0.5), 3, 4.0, 0.9, 0.3)
	game.sfx.play("clank", -12.0, 1.6, 0.2, 40)
	if game.fx.air:
		game.fx.air.puff(g.p, g.p, 0.2, Vector4(0, 0, 0, 0.12), {"out": 1.5})
