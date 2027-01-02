extends "res://tests/combat.gd"
# The waves, a parry, a dash out from under a blow, a brute into the wall; then a simple fighter plays three waves.
#   godot --headless --path cablelab --fixed-fps 60 -s tests/waves.gd
func at_(i: int) -> Vector2:
	var q: Vector3 = m.sim.body_pos(m.crates[i].body)
	return Vector2(q.x, q.z)

func put(i: int, off: Vector2, mood: String, wait: float) -> void:
	m.things.call_in(m.crates[i], m.pos() + off)
	m.crates[i].y = 0.0
	await keys(m.pos() + off, 20)
	m.sim.set_body(m.crates[i].body, Vector3(m.pos().x + off.x, 0.35, m.pos().y + off.y))
	m.crates[i].mood = mood
	m.crates[i].wait = wait
	m.things._swing_to = 0.0

func one(kind: String) -> int:
	for i in m.crates.size():
		if m.crates[i].get("pool", "") == kind: return i
	return -1

func _play() -> void:
	m.label.visible = false
	if begin("parry"):
		await walk(Vector2(-3.5, 1.0))
		var i := one("run")
		await put(i, Vector2(1.3, 0), "tell", 0.38)
		while m.crates[i].mood == "tell" and m.crates[i].wait > 0.15: await keys(at_(i), 1)
		await keys(at_(i), 25, {"guard": true})
		check("shield up just in time: parried, and it goes down", m.crates[i].has("down") and m.edge > 0.0 and m.hull == m.HULL, "%s hull %.0f" % [m.crates[i].mood, m.hull])
		m._reset()
		await walk(Vector2(-3.5, 1.0))
		await put(i, Vector2(1.3, 0), "tell", 0.38)
		while m.crates[i].mood == "tell" and m.crates[i].wait > 0.08: await keys(at_(i), 1)
		await keys(at_(i), 12, {"dodge": true, "move": Vector2(0, 1)})
		check("a dash out from under it", m.edge > 0.0 and m.hull == m.HULL, "edge %.1f hull %.0f" % [m.edge, m.hull])
	if begin("brute"):
		await walk(Vector2(-9.6, 4.0))
		for c in m.crates:
			if c.has("rig"): m.waves._off(c)
		m.hull = m.HULL
		var i := one("brute")
		await put(i, Vector2(3.4, 0), "run", 0.2)
		var stood: Vector2 = m.pos()
		for k in 300:
			if m.crates[i].mood == "charge" and at_(i).distance_to(m.pos()) < 2.4: break
			await keys(at_(i), 1)
		check("it rears and charges", m.crates[i].mood == "charge", m.crates[i].mood)
		await keys(at_(i), 10, {"dodge": true, "move": Vector2(0, -1)})
		for k in 90:
			await keys(at_(i), 1)
			if float(m.crates[i].get("stun", 0.0)) > 0.0: break
		check("it misses, hits the wall, and is stunned", float(m.crates[i].get("stun", 0.0)) > 0.0 and m.hull == m.HULL, "%s at %s, hull %.0f" % [m.crates[i].mood, at_(i), m.hull])
	if begin("full"):
		await walk(Vector2(-4.0, 0.5))
		for k in 3:
			m.things.call_in(m.crates.filter(func(c): return c.get("pool", "") == "run" or c.has("pool") and not c.has("gun") and not c.has("brute"))[k], Vector2(-2.2, 0.5).rotated(0.0) + Vector2(0, k - 1.0))
		await keys(Vector2(0, 0.5), 50)
		m.power = m.FULL
		m.hull = 1000.0
		await keys(Vector2(0, 0.5), 50, {"L": true})
		await keys(Vector2(0, 0.5), 50)
		check("full, the big blow lets it all out", m.power < m.FULL, "blows %s, alive %s" % [m.moves.blows, m.crates.filter(func(c): return c.has("pool") and m.things.alive(c)).map(func(c): return snappedf(c.hp, 1))])
	if begin("waves"):
		await walk(Vector2(-4.0, 0.5))
		m.waves.go()
		var far := 0
		var lost := 0
		var worst := 0.0
		for k in 60 * 100:
			if m.waves.wave > 3: break
			if not m.waves.on:
				lost += 1 # this simple player loses now and then
				if lost > 2: break
				m.waves.go()
			var near := -1
			for i in m.crates.size():
				if m.crates[i].has("rig") and m.things.alive(m.crates[i]) and (near < 0 or at_(i).distance_to(m.pos()) < at_(near).distance_to(m.pos())): near = i
			if near >= 0:
				m.things.armed = near if m.crates[near].has("gun") else -1
				var d: float = at_(near).distance_to(m.pos())
				var danger: bool = m.crates[near].mood in ["tell", "charge", "rear"] and not m.moves.combo.swinging()
				await keys(at_(near), 1, {"L": d < 3.0 and k % 8 < 4 and not danger, "guard": danger, "move": (at_(near) - m.pos()).normalized() if d > 2.0 and not danger else Vector2.ZERO})
			else:
				await keys(Vector2(0, 0), 1)
			if k % 300 == 0: print("   %ds wave %d left %d hull %.0f chain %d" % [k / 60, m.waves.wave, m.waves.left, m.hull, m.chain], m.crates.filter(func(c): return c.has("rig") and m.things.alive(c)).map(func(c): return [c.get("pool", "-"), snappedf(c.hp, 1), c.mood, snappedf(c.node.position.distance_to(m.robot.position), 0.1)]), m.moves.mode, m.state)
			worst = maxf(worst, stretch(m.loop_c))
			far = k
		check("three waves beaten", m.waves.wave > 3, "wave %d in %.0f s, %d points, hull %.0f, %d falls, lost %d" % [m.waves.wave, far / 60.0, m.waves.score, m.hull, m.falls, lost])
		m.waves.go()
		await keys(Vector2(0, 0), 30)
		check("and off again", not m.waves.on and m.crates.filter(func(c): return c.has("pool") and m.things.alive(c)).is_empty(), "")
	print("fails ", fails)
	quit(mini(fails, 1))
