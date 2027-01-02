extends RefCounted
# Recipes for the big ones. Each throws heat, smoke, dust and sparks into the simulated air (wind.gd) and
# lets the air decide what it looks like, so no two are the same and cover really does shelter you.
# A blast here is a hard blink of light, a pressure front, and then smoke, grit and sparks. Flame is a
# slider, and low to start with.
const T := preload("res://scripts/tune.gd")

static func way(up := 0.0) -> Vector3:
	var a := randf() * TAU
	var y := randf_range(up, 1.0)
	return Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))

# About this many, never quite the same.
static func some(n: Variant) -> int:
	return maxi(0, roundi(float(n) * randf_range(0.65, 1.35)))

# How far a pressure front has got, as a share of its reach. Fast at first, then slowing.
static func front_at(k: float) -> float:
	return pow(clampf(k, 0.0, 1.0), 0.62)

# `size` is about how far the smoke of the first burst reaches, in metres. Every number here is a slider
# on the Explosions and Blast parts pages.
static func fire(fx: Node3D, at: Vector3, size: float) -> void:
	var air: Node3D = fx.air
	var v: Dictionary = T.v
	size *= float(v.boom_size)
	var rich := float(v.boom_fuel)
	var push := float(v.boom_push)
	var thick := float(v.boom_smoke)
	var s := size / 2.2
	at.y = maxf(at.y, 0.35)
	# What kind of blast it is this time: how much it leans, and which way.
	var lean := way(0.2) * randf_range(0.0, 0.9) * float(v.boom_lean)
	var tall := randf_range(0.5, 1.5) * float(v.boom_tall)
	# The charge itself: white for a blink, burnt out a moment later unless there is fuel.
	air.puff(at, at + (Vector3.UP * 0.3 * tall + lean * 0.3) * s, 0.42 * s, Vector4(0.3, 2.5, 2.7 * rich, 0), {"out": 9.0 * push, "rag": 0.9, "swell": 14.0 * push})
	# Smoke and ground-up concrete, flung out hard enough to keep their fingers.
	if thick > 0.0:
		air.puff(at, at + (Vector3.UP * 0.6 * tall + lean * 0.5) * s, 0.62 * s, Vector4(2.2, 0.0, 0, 1.8) * thick, {"out": 9.0 * push, "rag": 1.0, "swell": 14.0 * push})
	for i in some(v.boom_lobes):
		var d := (way(0.0) * Vector3(1, tall, 1) + lean * 0.7).normalized()
		# One or two of them carry what is still burning.
		var burns := rich * (1.9 if i < 2 else 0.0)
		air.puff(at + d * 0.3 * s, at + d * randf_range(0.8, 1.4) * s, randf_range(0.2, 0.36) * s, Vector4(1.5 * thick + 0.2, 1.9 * minf(burns * 1.5, 1.0), 2.3 * burns, 1.1 * thick),
			{"vel": d * randf_range(10, 24) * push, "mix": 0.85, "rag": 0.9})
	# Thrown grit, each lump drawing a thin line of dust behind it: the spikes of a real blast.
	for i in some(v.boom_streaks):
		var d := (way(0.0) * Vector3(1.0, randf_range(0.3, 1.1), 1.0) + lean * 0.3).normalized()
		air.burner(at + d * 0.35 * s, randf_range(0.14, 0.34), randf_range(0.07, 0.13) * s, Vector4(5, 1.5, 0, 17) * minf(thick + 0.2, 1.4),
			{"run": d * randf_range(14, 30) * sqrt(s) * sqrt(push), "slow": 3.6, "fall": 8.0, "vel": d * 9.0, "mix": 0.6, "rag": 0.5})
	# Tongues of flame that outrun the ball and fall.
	for i in some(v.boom_jets):
		var d := (way(0.05) + lean * 0.5).normalized()
		air.burner(at + d * 0.5 * s, randf_range(0.25, 0.6), randf_range(0.14, 0.22) * s, Vector4(9, 24 * minf(1.0, rich * 2.0), 22 * rich, 0),
			{"run": d * randf_range(8, 15) * sqrt(s), "slow": 2.6, "fall": 7.0, "vel": d * 7.0, "mix": 0.5, "rag": 0.6})
	# Smaller pops inside the smoke.
	for i in some(v.boom_pops):
		var d := way(0.1)
		air.later(randf_range(0.1, 0.45), func() -> void:
			var p := at + d * randf_range(0.5, 1.2) * s
			air.puff(p, p + d * 0.2, 0.3 * s, Vector4(0.5, 1.9, 2.0 * rich, 0.3), {"out": 6.0 * push, "rag": 0.9, "swell": 12.0 * push})
			air.sparks(p, d, 70, 13.0, 1.0, 0.7, 1.6)
			fx.light(p, Color(1.0, 0.6, 0.25), 5.0 * float(v.boom_flash), size * 2.5, 0.1, 0.4))
	# Small fires left on the floor, and the hole smoking by itself for a while.
	for i in some(v.boom_fires):
		var p := Vector3(at.x, 0.06, at.z) + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(0.3, 1.3) * s
		air.burner(p, randf_range(1.5, 4.0), randf_range(0.14, 0.24), Vector4(0.9, 7.0, 5.0, 0), {"rag": 0.5})
	if thick > 0.0:
		air.burner(Vector3(at.x, 0.1, at.z), randf_range(2.5, 4.5), 0.3 * s, Vector4(2.2, 0.5, 0, 0.9) * thick, {"vel": Vector3(0.1, 1.3, 0), "mix": 0.15, "rag": 1.0})
	# Sparks: a fast scatter, a low sheet that skids and bounces along the floor, slow ones that come down later,
	# and a few embers that go where the air takes them.
	var many := float(v.boom_sparks) * s
	var root := sqrt(s)
	air.sparks(at, Vector3.UP * 0.35, roundi(120 * many), 23.0 * root, 1.35, 0.5, 1.9, Color.WHITE, {"radius": 0.2, "wind": 1.5})
	# Most leave in sheaves, where the casing tore, so it is never an even ball like a firework.
	for i in some(8.0):
		var d := (way(0.0) * Vector3(1.0, randf_range(0.3, 0.9), 1.0) + lean * 0.5).normalized()
		air.sparks(at + d * 0.15, d, roundi(randf_range(10, 34) * many), randf_range(22, 36) * root, randf_range(0.12, 0.34), randf_range(0.35, 0.75), 1.9, Color.WHITE, {"radius": 0.1, "wind": 1.3, "size": randf_range(0.8, 1.25)})
	for i in 5:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + randf()) / 5.0)
		air.sparks(Vector3(at.x, 0.14, at.z), d + Vector3.UP * 0.1, roundi(38 * many), 16.0 * root, 0.55, 1.3, 1.65, Color.WHITE, {"radius": 0.15, "wind": 0.45, "bounce": 0.62})
	air.sparks(at, Vector3.UP + lean, roundi(60 * many), 11.0 * root, 0.9, 1.9, 1.5, Color.WHITE, {"radius": 0.3, "wind": 0.35, "bounce": 0.6, "size": 1.15})
	air.sparks(at + Vector3.UP * 0.4, Vector3.UP, roundi(70 * s * float(v.boom_embers)), 5.0, 1.4, 2.6, 1.1, Color.WHITE, {"radius": 0.9 * s, "wind": 5.5, "size": 0.62})
	# Lumps of hot wreckage, each trailing its own smoke.
	for i in some(v.boom_lumps):
		var d := (way(0.25) + lean * 0.6).normalized()
		var lump: Dictionary = fx.lump(at + d * 0.3, d * randf_range(7, 14) * root, randf_range(1.6, 3.0), randf_range(0.8, 2.0), Color(0.05, 0.045, 0.04))
		var hot := randf_range(0.0, 2.0) * rich
		air.burner(func() -> Variant: return lump.p if lump.life > 0.0 else null, randf_range(0.5, 1.3), 0.12, Vector4(8, 2 + 8 * hot, 7 * hot, 2), {"rag": 0.3})
	# A hard white blink, then the low orange of everything still glowing.
	fx.light(at + Vector3.UP * 0.5, Color(1.0, 0.86, 0.68), 26.0 * float(v.boom_flash), size * 5.0, 0.08, 0.5)
	fx.light(at + Vector3.UP * 0.4, Color(1.0, 0.42, 0.13), 3.4 * float(v.boom_flash), size * 2.4, 0.7, 0.3)

# A robot's oil and cells going up: a crack, sparks, grit and a gout of black smoke, one quick lick of flame.
static func small(fx: Node3D, at: Vector3, size: float) -> void:
	var air: Node3D = fx.air
	var rich := float(T.v.boom_fuel)
	var thick := float(T.v.boom_smoke)
	for i in randi_range(3, 5):
		var d := way(0.1)
		# Only the first of them is alight.
		var lit := minf(1.0, rich * 2.0) if i == 0 else 0.0
		air.puff(at + d * 0.1, at + d * 0.5 * size, 0.24 * size, Vector4(1.3 * thick, 1.7 * lit, 1.3 * rich * lit, 0.3 * thick), {"vel": d * randf_range(7, 15), "mix": 0.75, "rag": 0.9})
	var many := float(T.v.boom_sparks)
	air.sparks(at, Vector3.UP * 0.5, roundi(90 * many), 17.0, 1.25, 0.5, 1.8, Color.WHITE, {"radius": 0.12})
	air.sparks(at, Vector3.UP * 0.3, roundi(40 * many), 8.0, 1.2, 1.5, 1.45, Color.WHITE, {"radius": 0.2, "wind": 0.4, "bounce": 0.6})
	air.sparks(at, Vector3.UP, 14, 4.0, 1.3, 1.8, 1.15, Color.WHITE, {"radius": 0.3, "wind": 5.0, "size": 0.65})
	for i in randi_range(1, 3):
		var d := way(0.3)
		var hot := randf_range(0.0, 2.0) * rich
		var l: Dictionary = fx.lump(at, d * randf_range(4, 9), randf_range(1.4, 2.4), randf_range(0.6, 1.2), Color(0.06, 0.055, 0.05))
		air.burner(func() -> Variant: return l.p if l.life > 0.0 else null, randf_range(0.5, 1.0), 0.11, Vector4(6, 1 + 6 * hot, 5 * hot, 1), {"rag": 0.3})
	# The wreck goes on smoking.
	air.burner(Vector3(at.x, 0.1, at.z), randf_range(1.6, 3.2), 0.16, Vector4(2.6 * thick, 0.8 + 4.0 * rich, 3.0 * rich, 0), {"vel": Vector3(0, 1.4, 0), "mix": 0.2, "rag": 0.6})
	fx.light(at, Color(1.0, 0.72, 0.42), 10.0 * float(T.v.boom_flash), 7.0, 0.09, 0.5)

# The coil's charge going off. It pulls the smoke into a knot, holds it for a blink, and bursts: a front, and
# then half a second of lightning lashing out of it at the floor and at whoever is near, in dirty smoke.
static func plasma(fx: Node3D, at: Vector3, radius: float, tint: Color, targets: Array) -> void:
	var air: Node3D = fx.air
	at.y = maxf(at.y, 0.6)
	air.ion_color = tint
	# In.
	for i in 3 if float(T.v.plasma_pull) > 0.0 else 0:
		air.later(i * 0.035, func() -> void:
			air.puff(at, at, radius * 0.95, Vector4.ZERO, {"out": -13.0 * float(T.v.plasma_pull), "swirl": 6.0})
			air.puff(at, at, 0.3, Vector4.ZERO, {"ions": 1.2}))
	air.sparks(at, Vector3.UP, 30, 2.0, 1.4, 0.4, 1.0, tint, {"radius": radius * 0.8, "wind": 14.0, "size": 0.8})
	# Out.
	air.later(0.12, func() -> void:
		air.puff(at, at + Vector3.UP * 0.2, radius * 0.5, Vector4(0.9, 0.05, 0, 0.6), {"out": 17.0, "ions": 1.3, "swell": 26.0, "swirl": 15.0, "rag": 1.0})
		for i in randi_range(5, 8):
			var d := way(0.0)
			air.puff(at + d * 0.2, at + d * randf_range(0.7, 1.1) * radius, randf_range(0.16, 0.26), Vector4(0.5, 0, 0, 0.3), {"vel": d * randf_range(9, 20), "mix": 0.8, "ions": randf_range(0.6, 1.3), "swirl": 9.0, "rag": 0.8})
		air.sparks(at, Vector3.UP * 0.3, 170, 21.0, 1.4, 0.5, 1.3, tint, {"radius": radius * 0.25, "size": 0.9})
		air.sparks(Vector3(at.x, 0.15, at.z), Vector3.UP * 0.2, 90, 12.0, 1.5, 1.1, 1.2, tint, {"radius": radius * 0.2, "wind": 0.5, "bounce": 0.6, "size": 0.8})
		air.sparks(at, Vector3.UP * 0.5, 50, 5.0, 1.4, 1.8, 1.1, tint, {"radius": radius * 0.5, "wind": 6.0, "size": 0.7})
		fx.light(at + Vector3.UP * 0.5, tint.lerp(Color(0.8, 0.8, 1.0), 0.4), 18.0, radius * 5.0, 0.1, 0.06)
		if not fx.dark:
			fx.view.blink(0.6)
		fx.wave(at, radius * 2.2, 8.0, 0.9 * float(T.v.boom_ring), 0.6))
	# Bolts, thick at first and then fewer and fewer.
	for i in some(float(T.v.plasma_arcs) * 4.0):
		var wait := 0.12 + 0.6 * pow(randf(), 2.2)
		air.later(wait, func() -> void:
			var d := way(0.0)
			var to := at + Vector3(d.x, 0, d.z).normalized() * randf_range(0.6, 1.5) * radius
			to.y = 0.03
			if not targets.is_empty() and randf() < 0.3:
				to = targets.pick_random()
			elif randf() < 0.3:
				to = at + d * radius * randf_range(0.6, 1.1)
			fx.arc(at + way(-1.0) * 0.25, to, randf_range(0.05, 0.13), randf_range(0.02, 0.045), true)
			if to.y < 0.1:
				air.sparks(to, Vector3.UP, 9, 6.0, 0.9, 0.4, 1.3, tint, {"size": 0.7})
			if randf() < 0.6:
				fx.light(at.lerp(to, 0.5) + Vector3.UP * 0.4, Color(0.62, 0.55, 1.0), randf_range(5.0, 11.0), radius * 3.0, 0.07, 0.1))
	# And it goes on ticking across the floor for a moment.
	for i in some(7.0):
		air.later(randf_range(0.5, 1.5), func() -> void:
			var d := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
			var from := Vector3(at.x, 0.05, at.z) + d * randf_range(0.1, 0.9) * radius
			fx.arc(from, from + Vector3(randf_range(-0.5, 0.5), 0.02, randf_range(-0.5, 0.5)), 0.07, 0.018, true))
