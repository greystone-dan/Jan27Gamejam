extends SceneTree
# Checks the cable's own features, without the room: a loop folded double, a heavy tip, speed, hits.
#   godot --headless --path cablelab -s tests/parts.gd
const LN := 72
var fails := 0
var sim: RefCounted
var c := 0
var hand := 0

func check(what: String, ok: bool, detail := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, detail])
	if not ok:
		fails += 1

# A loop of this length, held by both ends at one spot, hanging down folded double.
func make(length: float, at := Vector3(0, 2.0, 0)) -> void:
	sim = ClassDB.instantiate("CableSim")
	sim.set_feel(14.0, 0.9, 10.0, 0.06, 0.25, 0.22)
	var line := PackedVector3Array()
	for i in LN:
		var u := float(i) / (LN - 1)
		line.append(at + Vector3(-0.04 + 0.08 * u, -length * 0.5 * (1.0 - absf(2.0 * u - 1.0)), 0))
	c = sim.add_chain(line, length, 1.0 / (LN - 1), false)
	hold(at, Vector3.RIGHT)

func hold(at: Vector3, side: Vector3) -> void:
	sim.pin(c, 0, at - side * 0.04)
	sim.pin(c, -1, at + side * 0.04)

func apart() -> float:
	var p: PackedVector3Array = sim.points(c)
	var most := 0.0
	for i in range(2, LN / 2):
		most = maxf(most, p[i].distance_to(p[LN - 1 - i]))
	return most

func tip() -> Vector3:
	var p: PackedVector3Array = sim.points(c)
	return (p[LN / 2 - 1] + p[LN / 2]) * 0.5

# Swings the hand round in a half circle and says how fast the tip got, and how far the strands came apart.
func swing(seconds: float) -> Dictionary:
	var fastest := 0.0
	var wide := 0.0
	var long := 0.0
	var was := tip()
	var n := int(seconds * 60.0)
	for i in n + 20:
		var a := PI * smoothstep(0.0, 1.0, minf(1.0, float(i) / n))
		var out := Vector3(cos(a), 0, sin(a))
		hold(Vector3(0, 1.6, 0) + out * 0.6, Vector3(-sin(a), 0, cos(a)))
		sim.step(1.0 / 60.0)
		fastest = maxf(fastest, tip().distance_to(was) * 60.0)
		was = tip()
		wide = maxf(wide, apart())
		long = maxf(long, sim.real_length(c) / sim.get_length(c))
	return {"fast": fastest, "wide": wide, "long": long}

func _init() -> void:
	_go.call_deferred()

func _go() -> void:
	# Folded double: loose, then held together.
	make(2.4, Vector3(0.6, 1.6, 0))
	var loose := swing(0.3)
	make(2.4, Vector3(0.6, 1.6, 0))
	sim.set_pair(c, 1, LN / 2, 0.08, 1.0)
	var pair := swing(0.3)
	check("held together, the two strands stay side by side", pair.wide < 0.14 and pair.wide < loose.wide, "%.2f m apart at most, %.2f m without" % [pair.wide, loose.wide])
	# Its own top speed.
	make(2.4, Vector3(0.6, 1.6, 0))
	sim.set_pair(c, 1, LN / 2, 0.08, 1.0)
	sim.set_fast(c, 30.0)
	var whip := swing(0.3)
	check("given its own top speed, the tip whips", whip.fast > pair.fast * 1.15 and whip.fast < 31.0 and whip.wide < 0.16 and whip.long < 1.05, "%.1f m/s, %.1f m/s without, %.2f m apart, length x%.2f" % [whip.fast, pair.fast, whip.wide, whip.long])
	# A tip's weight stays when the length changes, and it swings on.
	make(2.4)
	sim.set_pair(c, 1, LN / 2, 0.08, 1.0)
	for i in 2:
		sim.set_point_weight(c, LN / 2 - i, 1.0)
	sim.set_length(c, 2.6)
	for i in 120:
		sim.step(1.0 / 60.0)
	check("a heavy tip hangs still at the end of its cable", absf(tip().y - 0.7) < 0.06, "at %.2f m" % tip().y)
	check("and it is felt in the hand", sim.tension_at(c, false) + sim.tension_at(c, true) > 30.0, "%.0f N" % (sim.tension_at(c, false) + sim.tension_at(c, true)))
	# Stiffness: held out level, a stiff club sags less.
	var drop := []
	var stir := 0.0
	for stiff in [2.0, 120.0]:
		make(1.6, Vector3(0, 1.6, 0))
		sim.set_pair(c, 1, LN / 2, 0.08, 1.0)
		sim.set_stiff(c, stiff)
		var line := PackedVector3Array()
		for i in LN:
			var u := 1.0 - absf(2.0 * float(i) / (LN - 1) - 1.0)
			line.append(Vector3(0.8 * u, 1.6, -0.04 if i < LN / 2 else 0.04))
		sim.reset_chain(c, line)
		for i in 90:
			# Gripped over a hand's width, so it has a direction.
			for k in 7:
				sim.pin(c, k, line[k])
				sim.pin(c, LN - 1 - k, line[LN - 1 - k])
			sim.step(1.0 / 60.0)
		drop.append(1.6 - tip().y)
		stir = 0.0
		var before := tip()
		for i in 30:
			sim.step(1.0 / 60.0)
			stir = maxf(stir, tip().distance_to(before) * 60.0)
			before = tip()
		print("      stiffness %d: sags %.2f m, moving %.2f m/s at rest" % [stiff, drop[-1], stir])
	check("a stiff club sags less than a soft one", drop[1] < drop[0] * 0.5 and stir < 0.5, "%.2f m and %.2f m, moving %.2f m/s at rest" % [drop[1], drop[0], stir])
	# Hits: a dummy in the way is felt, and pushed. A tall gap under it is not.
	for low in [0.0, 2.4]:
		make(2.4, Vector3(0.6, 1.6, 0))
		sim.set_pair(c, 1, LN / 2, 0.08, 1.0)
		sim.set_fast(c, 30.0)
		sim.set_point_weight(c, LN / 2, 1.5)
		var dummy: int = sim.add_body(Vector3(0, 0.5, 1.3), 40.0, 0.35, 12.0)
		sim.set_body_solid(dummy, low + 2.2, low)
		var best := {}
		var far := 0.0
		for i in 40:
			var a := PI * smoothstep(0.0, 1.0, minf(1.0, i / 18.0))
			hold(Vector3(0, 1.6, 0) + Vector3(cos(a), 0, sin(a)) * 0.6, Vector3(-sin(a), 0, cos(a)))
			sim.step(1.0 / 60.0)
			far = maxf(far, tip().z)
			for h in sim.hits(c):
				if best.is_empty() or h.speed > best.speed:
					best = h
		var moved: float = Vector3(0, 0.5, 1.3).distance_to(sim.body_pos(dummy))
		if low == 0.0:
			print("      tip reached out to ", far, " m")
			check("a swing that lands says what it hit and how hard", not best.is_empty() and best.body == dummy and best.speed > 4.0 and best.push > 0.0 and moved > 0.01, "%s, moved it %.2f m" % [str(best), moved])
		else:
			check("a swing below something passes under it", best.is_empty() and moved < 0.01, str(best))
	print("failures: ", fails)
	quit(1 if fails else 0)
