extends RefCounted
# Recipes for the big ones. Each throws fuel, heat, dust and sparks into the simulated air (wind.gd) and
# lets the air decide what it looks like, so no two are the same and cover really does shelter you.

static func _way(up := 0.0) -> Vector3:
	var a := randf() * TAU
	var y := randf_range(up, 1.0)
	return Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))

const T := preload("res://scripts/tune.gd")

# A blast of flame and soot. `size` is about how far the fireball reaches, in metres. Every number here
# is a slider on the Explosions page.
static func fire(fx: Node3D, at: Vector3, size: float, rich := 1.0) -> void:
	var air: Node3D = fx.air
	var v: Dictionary = T.v
	size *= float(v.boom_size)
	rich *= float(v.boom_fuel)
	var push := float(v.boom_push)
	var s := size / 2.2
	at.y = maxf(at.y, 0.35)
	# What kind of blast it is this time: how much it leans, and which way.
	var lean := _way(0.2) * randf_range(0.0, 0.9) * float(v.boom_lean)
	var tall := randf_range(0.5, 1.5) * float(v.boom_tall)
	air.puff(at, at + (Vector3.UP * 0.35 * tall + lean * 0.4) * s, 0.5 * s, Vector4(0.5, 2.3, 2.7 * rich, 0), {"out": 11.0 * push, "rag": 0.9, "swell": 25.0 * push})
	for i in _some(v.boom_lobes):
		var d := (_way(0.0) * Vector3(1, tall, 1) + lean * 0.7).normalized()
		air.puff(at + d * 0.3 * s, at + d * randf_range(0.7, 1.1) * s, randf_range(0.2, 0.34) * s, Vector4(0.7, 2.0, 2.3 * rich, 0), {"vel": d * randf_range(10, 22) * push, "mix": 0.8, "rag": 0.8})
	# Tongues of flame that outrun the ball and fall.
	for i in _some(v.boom_jets):
		var d := (_way(0.05) + lean * 0.5).normalized()
		air.burner(at + d * 0.5 * s, randf_range(0.25, 0.6), randf_range(0.14, 0.22) * s, Vector4(9, 24, 22 * rich, 0),
			{"run": d * randf_range(8, 15) * sqrt(s), "slow": 2.6, "fall": 7.0, "vel": d * 7.0, "mix": 0.5, "rag": 0.6})
	# The front of the blast lifts a ring of dust off the floor.
	if float(v.boom_dust) > 0.0:
		for i in 10:
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + randf()) / 10.0)
			var foot := Vector3(at.x, 0.15, at.z)
			air.puff(foot + d * 0.8 * s, foot + d * 1.3 * s, 0.3 * s, Vector4(0, 0, 0, randf_range(0.5, 1.3) * float(v.boom_dust)), {"vel": d * randf_range(6, 12) * push, "mix": 0.9, "rag": 0.9})
	# Smaller pops inside the smoke.
	for i in _some(v.boom_pops):
		var d := _way(0.1)
		air.later(randf_range(0.1, 0.45), func() -> void:
			var p := at + d * randf_range(0.5, 1.2) * s
			air.puff(p, p + d * 0.2, 0.3 * s, Vector4(0.3, 1.9, 2.0 * rich, 0), {"out": 6.0 * push, "rag": 0.9, "swell": 12.0 * push})
			air.sparks(p, d, 40, 11.0, 1.0, 0.7, 1.5)
			fx.light(p, Color(1.0, 0.6, 0.25), 5.0 * float(v.boom_flash), size * 2.5, 0.12))
	# Small fires left on the floor.
	for i in _some(v.boom_fires):
		var p := Vector3(at.x, 0.06, at.z) + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(0.3, 1.3) * s
		air.burner(p, randf_range(1.5, 4.0), randf_range(0.14, 0.24), Vector4(0.9, 7.0, 5.0, 0), {"rag": 0.5})
	# Sparks: a fast shell, slower ones that bounce about, and embers that go where the air takes them.
	var many := float(v.boom_sparks) * s
	air.sparks(at, Vector3.UP * 0.4, roundi(230 * many), 21.0 * sqrt(s), 1.3, 0.55, 1.7, Color.WHITE, {"radius": 0.2})
	air.sparks(at, Vector3.UP * 0.7 + lean, roundi(90 * many), 12.0 * sqrt(s), 1.0, 1.5, 1.35, Color.WHITE, {"radius": 0.3, "wind": 0.5, "bounce": 0.6})
	air.sparks(at + Vector3.UP * 0.4, Vector3.UP, roundi(110 * s * float(v.boom_embers)), 5.0, 1.4, 2.6, 1.1, Color.WHITE, {"radius": 0.9 * s, "wind": 5.5, "size": 0.62})
	# Lumps of hot wreckage, each trailing its own smoke.
	for i in _some(v.boom_lumps):
		var d := (_way(0.25) + lean * 0.6).normalized()
		var lump: Dictionary = fx.lump(at + d * 0.3, d * randf_range(6, 13) * sqrt(s), randf_range(1.6, 3.0), randf_range(0.7, 1.9), Color(0.05, 0.045, 0.04))
		air.burner(func() -> Variant: return lump.p if lump.life > 0.0 else null, randf_range(0.5, 1.3), 0.13, Vector4(7, 9, 6, 0), {"rag": 0.3})
	fx.light(at + Vector3.UP * 0.5, Color(1.0, 0.82, 0.6), 22.0 * float(v.boom_flash), size * 5.0, 0.1)
	if float(v.boom_ring) > 0.0:
		fx.ring(at, size * 1.9, 0.26, float(v.boom_ring))
	fx.shove(at, size * 2.2, 11.0)

# About this many, never quite the same.
static func _some(n: Variant) -> int:
	return maxi(0, roundi(float(n) * randf_range(0.65, 1.35)))

# A robot's oil and cells going up. Mostly smoke and sparks, one quick lick of flame.
static func small(fx: Node3D, at: Vector3, size: float) -> void:
	var air: Node3D = fx.air
	for i in randi_range(2, 3):
		var d := _way(0.1)
		air.puff(at + d * 0.1, at + d * 0.45 * size, 0.24 * size, Vector4(0.6, 1.8, 1.5, 0), {"vel": d * randf_range(5, 11), "mix": 0.7, "rag": 0.9})
	air.sparks(at, Vector3.UP * 0.5, 70, 13.0, 1.2, 0.6, 1.6, Color.WHITE, {"radius": 0.15})
	air.sparks(at, Vector3.UP, 24, 4.0, 1.3, 1.8, 1.15, Color.WHITE, {"radius": 0.3, "wind": 5.0, "size": 0.65})
	for i in randi_range(1, 3):
		var d := _way(0.3)
		var l: Dictionary = fx.lump(at, d * randf_range(4, 9), randf_range(1.4, 2.4), randf_range(0.6, 1.2), Color(0.06, 0.055, 0.05))
		air.burner(func() -> Variant: return l.p if l.life > 0.0 else null, randf_range(0.5, 1.0), 0.12, Vector4(5, 8, 5, 0), {"rag": 0.3})
	air.burner(Vector3(at.x, 0.1, at.z), randf_range(1.2, 2.6), 0.16, Vector4(1.6, 5.0, 3.5, 0), {"rag": 0.5})
	fx.light(at, Color(1.0, 0.65, 0.3), 8.0, 7.0, 0.14)

# The coil's charge going off. It pulls the smoke into a knot, holds it for a blink, and bursts into a
# ball of lightning that lingers as glowing threads in whatever smoke is left.
static func plasma(fx: Node3D, at: Vector3, radius: float, tint: Color, _targets: Array) -> void:
	var air: Node3D = fx.air
	at.y = maxf(at.y, 0.45)
	air.ion_color = tint
	# In.
	for i in 3 if float(T.v.plasma_pull) > 0.0 else 0:
		air.later(i * 0.035, func() -> void:
			air.puff(at, at, radius * 0.95, Vector4.ZERO, {"out": -13.0 * float(T.v.plasma_pull), "swirl": 6.0})
			air.puff(at, at, 0.3, Vector4.ZERO, {"ions": 1.2}))
	air.sparks(at, Vector3.UP, 30, 2.0, 1.4, 0.4, 1.0, tint, {"radius": radius * 0.8, "wind": 14.0, "size": 0.8})
	# Out.
	air.later(0.12, func() -> void:
		air.puff(at, at + Vector3.UP * 0.2, radius * 0.5, Vector4(0.25, 0.1, 0, 0.1), {"out": 17.0, "ions": 2.0, "swell": 32.0, "swirl": 15.0, "rag": 0.9})
		for i in randi_range(5, 8):
			var d := _way(0.0)
			air.puff(at + d * 0.2, at + d * randf_range(0.7, 1.1) * radius, randf_range(0.16, 0.26), Vector4(0.1, 0, 0, 0), {"vel": d * randf_range(9, 20), "mix": 0.8, "ions": randf_range(1.4, 2.6), "swirl": 9.0, "rag": 0.7})
		for i in 4:
			var d := _way(0.0)
			air.burner(at + d * 0.3, randf_range(0.3, 0.8), 0.2, Vector4.ZERO, {"run": d * randf_range(6, 13), "slow": 2.0, "fall": 5.0, "ions": 26.0, "swirl": 4.0, "rag": 0.6})
		for i in _some(T.v.plasma_arcs):
			var d := _way(0.0)
			fx.arc(at + d * 0.3 * radius, at + d * randf_range(0.8, 1.35) * radius, randf_range(0.07, 0.2), 0.024, true)
		air.sparks(at, Vector3.UP * 0.3, 90, 17.0, 1.4, 0.55, 1.1, tint, {"radius": radius * 0.45, "size": 0.8})
		air.sparks(at, Vector3.UP * 0.5, 80, 5.0, 1.4, 1.8, 1.1, tint, {"radius": radius * 0.5, "wind": 6.0, "size": 0.7})
		fx.light(at + Vector3.UP * 0.5, tint.lerp(Color(0.6, 0.45, 1.0), 0.5), 14.0, radius * 5.0, 0.16, 0.06)
		fx.ring(at, radius * 2.0, 0.24)
		fx.shove(at, radius * 2.0, 8.0))
