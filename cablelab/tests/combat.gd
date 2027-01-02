extends "res://tests/fight.gd"
# Every blow of the strings, targets that break, throwing small things, the current, tighten and loosen.
#   godot --headless --path cablelab --fixed-fps 60 -s tests/combat.gd       (strip=, keep=, game as in fight.gd)
func click(aim: Vector2, move := Vector2.ZERO, extra := {}) -> void:
	for d in [true, false]:
		var b := idle(aim, move)
		b["L"] = d
		b["R"] = false
		b["wheel"] = 0
		b.merge(extra)
		await run(b, 4 if d else 1)

func keys(aim: Vector2, frames: int, extra := {}) -> void:
	var b := idle(aim)
	b.merge({"L": false, "R": false, "wheel": 0})
	b.merge(extra, true)
	for i in frames:
		await run(b, 1)
		talk()

# Click whenever the blow before is far enough along, and say what was struck by each.
func talk() -> void:
	if OS.has_environment("TALK") and Engine.get_process_frames() % 2 == 0:
		var l: PackedVector3Array = m.sim.points(m.loop_c)
		var q: Vector3 = m.sim.body_pos(m.crates[2].body)
		var me: Vector3 = m.robot.position
		var d := Vector3(m.aim_dir.x, 0, m.aim_dir.y)
		var e: Vector3 = l[35] - me
		var f: Vector3 = m.arm.fist() - me
		print("  %s %.2f it %.2f off %.0fdeg | fist fwd %.2f side %.2f y %.2f | end fwd %.2f side %.2f y %.2f  %.0f m/s %s" % [m.moves.combo.move, m.moves.combo.t, Vector2(q.x - me.x, q.z - me.z).length(), rad_to_deg(Vector2(d.x, d.z).angle_to(Vector2(q.x - me.x, q.z - me.z))), f.dot(d), f.dot(Vector3(-d.z, 0, d.x)), f.y, e.dot(d), e.dot(Vector3(-d.z, 0, d.x)), e.y, m.moves.swing_speed, m.moves._struck.keys(), ])

func string_(to: Vector2, n_: int) -> Array:
	var out := []
	for k in n_:
		var was: Array = m.moves.blows.duplicate()
		await click(to)
		var seen := false
		for i in 90:
			await keys(to, 1)
			seen = seen or m.moves.blows != was
			if seen and m.moves.combo.MOVES.has(m.moves.combo.move) and m.moves.combo.t >= float(m.moves.combo.MOVES[m.moves.combo.move].cancel):
				break
		out.append([m.moves.combo.move, not m.moves._struck.is_empty(), snappedf(stretch(m.loop_c), 0.01)])
	return out

func begin(what: String) -> bool:
	var yes := super(what)
	if yes:
		m.moves.blows.clear()
		m.moves.hits = 0
		m.things.broken = 0
		m.charged = false
		m.moves.club = 2.5
	return yes

# As in fight.gd, with more floor round him.
func face_up(off: float, which := 2) -> Vector2:
	var at := Vector2(1.2, 0.6)
	var to := at - Vector2(off, 0)
	m.sim.set_body(m.crates[which].body, Vector3(to.x, 0.35, to.y))
	m.sim.set_body(m.me, Vector3(at.x, 0.5, at.y))
	m.sim.set_length(m.main_c, 15.5)
	for i in 3:
		await act(to, 1)
	m._new_loop()
	# The cable behind him lands, then he is put back where he was.
	await act(to, 60)
	m.sim.set_body(m.crates[which].body, Vector3(to.x, 0.35, to.y))
	m.sim.set_body(m.me, Vector3(at.x, 0.5, at.y))
	await act(to, 40)
	return to

func tough(i: int, on := 9999.0) -> void:
	m.crates[i].hp = on

func _play() -> void:
	m.label.visible = false
	for st in ["a", "b"]:
		if not begin(st):
			continue
		var to: Vector2 = await face_up(1.35)
		tough(2)
		m.moves._string_b = st == "b"
		tag = st; n = 0
		var got := await string_(to, 5 if st == "a" else 4)
		await keys(to, 30)
		tag = ""
		print("      ", got)
		check("string %s: every blow lands" % st, got.all(func(g): return g[1]), "%.0f damage" % (9999.0 - m.crates[2].hp))
		await keys(to, 190)
		await sane("string " + st)
	for w in [["f", 0.0], ["b", PI], ["r", PI / 2], ["l", -PI / 2]]:
		if not begin("step_" + w[0]):
			continue
		var to: Vector2 = await face_up(2.2 if w[0] == "f" else 1.35)
		tough(2)
		await keys(to, 4)
		tag = "step_" + w[0]; n = 0
		await click(to, m.aim_dir.rotated(w[1]))
		await keys(to, 45)
		check("walking and a click: " + tag, tag in m.moves.blows and not m.moves._struck.is_empty(), str(m.moves.blows))
		tag = ""
	# A beat's wait branches the string.
	for w in [[0, "whirl"], [1, "upper"], [2, "flurry"]]:
		if not begin(w[1]):
			continue
		var to: Vector2 = await face_up(1.35)
		tough(2)
		m.moves._string_b = false
		await string_(to, w[0] + 1)
		while m.moves.combo.t < float(m.moves.combo.MOVES[m.moves.combo.move].cancel) + 0.25:
			await keys(to, 1)
		tag = w[1]; n = 0
		await click(to)
		await keys(to, 4)
		var high := 0.0
		for i in 50:
			await keys(to, 1)
			high = maxf(high, m.crates[2].y)
		tag = ""
		check("a beat's wait: " + w[1], w[1] in m.moves.blows and not m.moves._struck.is_empty(), "%s, thrown %.1f m up" % [m.moves.blows, high])
	if begin("air"):
		var to: Vector2 = await face_up(1.35)
		tough(2)
		tag = "air"; n = 0
		await drag_left(to, Vector2(0, -130), 30)
		await keys(to, 14)
		for i in 40:
			await keys(to, 1)
			if m.moves._juggle > 0.0: break
		var got := await string_(to, 3)
		await keys(to, 30)
		tag = ""
		check("up, then three in the air", got[0][0] == "j1" and got[2][0] == "j3" and got.any(func(g): return g[1]), str(got))
	for w in [["heavy", Vector2(0, 130)], ["sweep", Vector2(130, 0)]]:
		if not begin(w[0]):
			continue
		var to: Vector2 = await face_up(1.5)
		tough(2)
		tag = w[0]; n = 0
		await drag_left(to, w[1], 30)
		await keys(to, 70)
		tag = ""
		check("dragged: " + w[0], m.moves.blows[-1].begins_with(w[0]) and m.moves.hits > 0 and m.crates[2].hp < 9990, "%s, %.0f damage" % [m.moves.blows, 9999.0 - m.crates[2].hp])
	if begin("dodge"):
		var to: Vector2 = await face_up(1.6)
		var was: Vector2 = m.pos()
		tag = "dodge"; n = 0
		await keys(to, 12, {"dodge": true, "move": Vector2(1, 0)})
		var far: float = m.pos().distance_to(was)
		await click(to)
		await keys(to, 50)
		tag = ""
		check("a dodge, and the cut out of it", far > 1.0 and (m.moves.blows[-1] in ["phantom", "lunge"]), "%.1f m, %s" % [far, m.moves.blows])
		await keys(to, 160)
		await sane("dodge")
	if begin("break"):
		var to: Vector2 = await face_up(1.35)
		tough(2, 120.0)
		tag = "break"; n = 0
		var k := 0
		while m.things.broken == 0 and k < 14:
			var p: Vector3 = m.sim.body_pos(3)
			await string_(Vector2(p.x, p.z), 1)
			k += 1
		await keys(to, 40)
		tag = ""
		check("a robot breaks", m.things.broken == 1 and not m.crates[2].node.visible, "after %d blows, %d broken, %.0f left" % [k, m.things.broken, m.crates[2].hp])
		await keys(to, 300)
		check("and a new one comes", m.crates[2].node.visible and m.crates[2].hp == 120.0, "")
	# Small things: caught, wound in, thrown at a robot.
	for w in ["ball", "can", "block"]:
		if not begin("throw_" + w):
			continue
		var to: Vector2 = await face_up(5.0)
		tough(2, 500.0)
		var i := 0
		while m.crates[i].get("small", "") != w:
			i += 1
		var s: Vector2 = m.pos() + Vector2(-1.9, 1.0)
		m.sim.set_body(m.crates[i].body, Vector3(s.x, 0.35, s.y))
		await keys(s, 30)
		tag = "throw_" + w; n = 0
		var b := idle(s)
		b["e"] = true
		await run(b, 30)
		b = idle(s)
		await run(b, 50)
		check("the loop takes the %s" % w, m.state == "hooked" and m.hooked.i == i, m.state)
		await keys(s, 40, {"tight": 1.0})
		b = idle(s)
		var p: Vector3 = m.sim.body_pos(m.crates[i].body)
		b["fling"] = (to - Vector2(p.x, p.z)).normalized() * 0.9
		await run(b, 1)
		var high := 0.0
		for q in 60:
			await keys(to, 1)
			high = maxf(high, m.crates[i].y)
			if OS.has_environment("TALK") and q % 3 == 0:
				var z: Vector3 = m.sim.body_pos(m.crates[i].body)
				print("  T ", q, " at ", Vector3(z.x, m.crates[i].y, z.z).snappedf(0.01), " v ", m.sim.body_velocity(m.crates[i].body).snappedf(0.1), " to ", m.sim.body_pos(3).snappedf(0.01), m.state, m._sling)
		tag = ""
		check("thrown free, the %s hits" % w, m.crates[2].hp < 470.0, "%.0f damage, %.1f m high, loop %s" % [500.0 - m.crates[2].hp, high, m.state])
		await keys(to, 120)
		await sane("throw " + w)
	if begin("volt"):
		var to: Vector2 = await face_up(1.35)
		tough(2, 999.0)
		tough(3, 500.0)
		m.sim.set_body(4, Vector3(to.x - 1.3, 0.35, to.y + 0.3))
		await keys(to, 2, {"volt": true})
		await keys(to, 20)
		tag = "volt"; n = 0
		await string_(to, 2)
		tag = ""
		check("the current jumps to the next one", m.charged and m.crates[3].hp < 500.0 and m.crates[2].get("stun", 0.0) > 0.0, "%.0f and %.0f" % [999 - m.crates[2].hp, 500 - m.crates[3].hp])
		await keys(to, 2, {"volt": true})
		check("and off again", not m.charged, "")
	if begin("tight"):
		var to: Vector2 = await face_up(1.35)
		await keys(to, 90, {"tight": -1.0})
		var long: float = m.moves.club
		await string_(to, 2)
		await keys(to, 120, {"tight": 1.0})
		check("the club gets longer and shorter", long > 4.9 and m.moves.club < 2.0, "%.1f to %.1f" % [long, m.moves.club])
		m.moves.club = 2.5
		await keys(to, 200)
		var b := idle(to)
		b["e"] = true
		to = await face_up(3.5)
		b = idle(to); b["e"] = true
		await run(b, 30)
		await run(idle(to), 50)
		var was: float = m.loop_len
		await keys(to, 30, {"tight": -1.0})
		await keys(to, 30)
		check("let out, it stays out", m.loop_len > was + 1.2, "%.1f to %.1f m" % [was, m.loop_len])
		await keys(to, 200, {"tight": 1.0})
		check("tightened, it bites", m.crates[2].hp < 100.0 and m.state == "hooked" or m.things.broken > 0, "%.0f left" % m.crates[2].hp)
		await keys(to, 300, {"tight": 1.0})
		check("and crushes it", m.things.broken == 1 and m.state != "hooked", m.state)
		await keys(to, 100)
		await sane("tighten")
	if begin("trip"):
		# His cable tight from the base, he runs sideways and it takes a runner's legs away.
		await walk(Vector2(-5.6, 1.4))
		var r := 0
		while not m.crates[r].has("rig"): r += 1
		var c: Dictionary = m.crates[r]
		var b := idle(Vector2(-5.6, -3)); b["q"] = true
		await run(b, 40)
		m.sim.set_body(c.body, Vector3(-7.4, 0.35, -0.7))
		c.mood = "run"
		c.wait = 9.0
		m.things.trips = 0
		tag = "trip"; n = 0
		for i in 100:
			b = idle(Vector2(-5.6, -6), Vector2(0, -1)); b["run"] = true; b["z"] = true
			await run(b, 1)
			if OS.has_environment("TALK") and i % 5 == 0:
				var l: PackedVector3Array = m.sim.points(m.main_c)
				print("  R ", c.node.position.snappedf(0.01), " me ", m.pos().snappedf(0.01), " pull ", roundi(maxf(m.sim.tension_at(m.main_c, false), m.sim.tension_at(m.main_c, true))), " mid ", l[l.size() * 2 / 3].snappedf(0.01))
			if m.things.trips > 0: break
		await run(idle(Vector2(-5.6, -6)), 40)
		check("a tight cable takes a runner's legs away", m.things.trips > 0 and c.has("down"), "%d, he fell %d times" % [m.things.trips, m.falls])
		await run(idle(Vector2(-5.6, -6)), 130)
		tag = ""
		check("and it gets up again", not c.has("down") and c.low < 0.05, c.mood)
	if begin("own"):
		# Round a post and across his own cable.
		m.falls = 0
		for p in [Vector2(-4.0, 0.8), Vector2(-1.6, 2.2), Vector2(-2.6, 3.8), Vector2(-4.2, 3.9)]:
			await walk(p)
		tag = "own"; n = 0
		for i in 120:
			var b := idle(m.pos() + Vector2(0, -3), Vector2(0, -1)); b["run"] = true
			await run(b, 1)
			if OS.has_environment("TALK") and i % 4 == 0:
				var l: PackedVector3Array = m.sim.points(m.main_c)
				var best := Vector3.INF
				for q in l.slice(0, l.size() - 9):
					if Vector2(q.x - m.pos().x, q.z - m.pos().y).length() < Vector2(best.x - m.pos().x, best.z - m.pos().y).length(): best = q
				print("  O ", m.pos().snappedf(0.01), " v ", snappedf(m._vel.length(), 0.1), " T ", roundi(m.sim.tension_at(m.main_c, false)), " ", roundi(m.sim.tension_at(m.main_c, true)), " near ", best.snappedf(0.01))
			if m.falls: break
		check("crossing his own tight cable at a run, he trips", m.falls == 1, "")
		# And over a lump of concrete.
		m._reset()
		m.falls = 0
		for c in m.crates:
			if c.get("small", "") == "block": m.sim.set_body(c.body, Vector3(-5.0, 0.35, 0.0))
		for i in 90:
			var b := idle(Vector2(3, 0), Vector2(1, 0)); b["run"] = true
			await run(b, 1)
			if m.falls: break
		await run(idle(Vector2(3, 0)), 30)
		check("running, he trips over what lies in the way", m.falls == 1 and m.is_down(), str(m.pos()))
		await run(idle(Vector2(3, 0)), 90)
		tag = ""
		check("and gets up", not m.is_down() and not m.robot.fallen, "")
	if begin("fall"):
		m.falls = 0
		m.sim.set_length(m.main_c, 24.0)
		await walk(Vector2(-4.4, 0.8))
		var b := idle(Vector2(3, 0.8), Vector2(0, 1)); b["run"] = true
		m.tune.length = 6.5
		b.move = Vector2(1, 0)
		tag = "fall"; n = 0
		var top := 0.0
		for i in 200:
			await run(b, 1)
			top = maxf(top, m._vel.length())
			if OS.has_environment("TALK") and i % 3 == 0: print("  F ", m.pos().snappedf(0.01), " v ", snappedf(m._vel.length(), 0.1), " out ", snappedf(m.sim.get_length(m.main_c), 0.01), " T ", roundi(m.sim.tension_at(m.main_c, false)), " ", roundi(m.sim.tension_at(m.main_c, true)), " pelt ", m._pelt, " load ", roundi(m._load))
			if m.falls: break
		await run(idle(Vector2(3, 0.8)), 100)
		tag = ""
		m.tune.length = 26.0
		check("running out of cable puts him on his back", m.falls == 1 and not m.is_down(), "ran at %.1f m/s, fell %d" % [top, m.falls])
		await sane("fall")
	if begin("shield"):
		var him := Vector2(0.0, -0.4)
		await walk(him)
		var who := -1
		for i in m.crates.size():
			if m.crates[i].has("gun") and not m.crates[i].has("pool") and m.crates[i].home.y < -6.0: who = i
		m.things.armed = who
		var at := func() -> Vector2:
			var q: Vector3 = m.sim.body_pos(m.crates[who].body)
			return Vector2(q.x, q.z)
		var hull: float = m.hull
		for i in 420:
			await keys(at.call(), 1)
			if m.bullets.hits > 1: break
		check("they shoot, and it hurts", m.bullets.hits > 1 and m.hull < hull, "%d hits, hull %.0f" % [m.bullets.hits, m.hull])
		m.hull = m.HULL
		var was: int = m.bullets.hits
		tag = "shield"; n = 0
		for i in 700:
			await keys(at.call(), 1, {"guard": true})
			if not m.things.alive(m.crates[who]): break
		tag = ""
		check("the shield sends them back to where he looks", m.shield.caught > 2 and m.bullets.back > 1 and m.bullets.hits == was, "%d caught, %d hit, %d on him" % [m.shield.caught, m.bullets.back, m.bullets.hits - was])
		check("and that finishes it", not m.things.alive(m.crates[who]), "%.0f left" % m.crates[who].hp)
		m.things.armed = -1
	print("fails ", fails)
	quit(mini(fails, 1))

# Left down, dragged this many pixels, and let go.
func drag_left(to: Vector2, by: Vector2, over: int) -> void:
	for i in over:
		await keys(to, 1, {"L": true, "moved": by / 8.0 if i < 8 else Vector2.ZERO})
