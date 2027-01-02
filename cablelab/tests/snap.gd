extends "res://tests/combat.gd"
# How quick it all is: seconds from the button to the blow, between blows, and to get moving.
#   godot --headless --path cablelab --fixed-fps 60 -s tests/snap.gd
func wait_hit(to: Vector2, most := 120) -> float:
	var was: int = m.moves.hits
	for i in most:
		await keys(to, 1)
		if m.moves.hits > was:
			return (i + 4.0) / 60.0
	return 9.0

func _play() -> void:
	m.label.visible = false
	begin("snap")
	for off in [1.35, 2.6, 3.4]:
		m._reset()
		var to: Vector2 = await face_up(off)
		tough(2)
		await keys(to, 30)
		var out := []
		for k in 5:
			var was: int = m.moves.hits
			await click(to)
			out.append(snappedf(await wait_hit(to) if m.moves.hits == was else 0.06, 0.01))
		var first: float = out[0]
		check("a click from standing easy, %.1f m off, lands" % off, first < [0.34, 0.45, 0.6][[1.35, 2.6, 3.4].find(off)], "%s s from each click to its hit" % [out])
	# Mashing: hits in 2 seconds.
	m._reset()
	var to: Vector2 = await face_up(1.35)
	tough(2)
	var was: int = m.moves.hits
	for i in 24:
		await click(to)
	check("mashing for two seconds", m.moves.hits - was >= 5, "%d hits" % (m.moves.hits - was))
	# Getting going, turning round, and stopping.
	m._reset()
	await keys(Vector2(4, 0), 40)
	var go := 0
	for i in 60:
		await keys(m.pos() + Vector2(5, 0), 1, {"move": Vector2(1, 0)})
		go += 1
		if m._vel.length() > 0.9 * m.tune.walk: break
	var stop := 0
	await keys(m.pos() + Vector2(5, 0), 20, {"move": Vector2(1, 0)})
	for i in 60:
		await keys(m.pos() + Vector2(5, 0), 1)
		stop += 1
		if m._vel.length() < 0.3: break
	check("walks and stops at once", go <= 13 and stop <= 14, "%.2f s to walk, %.2f s to stop" % [go / 60.0, stop / 60.0])
	var turn := 0
	var back: Vector2 = -m.aim_dir
	for i in 90:
		await keys(m.pos() + back * 5.0, 1)
		turn += 1
		if absf((m.aim_dir as Vector2).angle_to(back)) < 0.1: break
	check("turns right round", turn <= 20, "%.2f s" % (turn / 60.0))
	var from: Vector2 = m.pos()
	await keys(from + Vector2(5, 0), 14, {"dodge": true, "move": Vector2(0, 1)})
	check("a dash", m.pos().distance_to(from) > 1.8, "%.2f m in %.2f s" % [m.pos().distance_to(from), 14 / 60.0])
	m._reset()
	to = await face_up(4.2)
	await keys(to, 60)
	var h: int = m.moves.hits
	m.bot = idle(to); m.bot.merge({"L": false, "R": true, "wheel": 0, "moved": Vector2(0, 60)})
	for i in 6: await process_frame
	m.bot.R = false
	var t := 0
	for i in 90:
		await process_frame
		t += 1
		if m.moves.hits > h: break
	var again := 0
	for i in 200:
		await keys(to, 1)
		again += 1
		if m.moves.mode != "back" or m.loop_len <= m.moves.GUN + 0.05: break
	check("ready again after a shot", again <= 42, "%.2f s" % (again / 60.0))
	# A dash and the shield both break off a swing.
	for what in ["dodge", "guard"]:
		m._reset()
		await walk(Vector2(-2.0, -0.2))
		await keys(Vector2(2, -0.2), 20)
		await keys(Vector2(2, -0.2), 2, {"L": true})
		await keys(Vector2(2, -0.2), 7)
		var in_swing: bool = m.moves.combo.busy()
		await keys(Vector2(2, -0.2), 3, {what: true, "move": Vector2(0, 1)})
		check("%s breaks off a swing" % what, in_swing and (m.moves._dash_t > 0.0 if what == "dodge" else m.shield.held), str(in_swing))
		await keys(Vector2(2, -0.2), 30)
	m._reset()
	await walk(Vector2(-4.4, -0.2))
	m.mouse.pick = 0
	var post: Vector2 = m.posts[1].p
	await keys(post, 40)
	m.bot = idle(post); m.bot.merge({"L": false, "R": true, "wheel": 0, "moved": Vector2(0, 60)})
	for i in 6: await process_frame
	m.bot = idle(post); m.bot.merge({"L": false, "R": false, "wheel": 0})
	var fly := 0
	for i in 200:
		await process_frame
		fly += 1
		if m.state == "hooked": break
	check("a quick throw catches", fly <= 60, "%.2f s, %s" % [fly / 60.0, m.state])
	await click(post)
	var home := 0
	for i in 200:
		await keys(post, 1)
		home += 1
		if m.state == "" and m._grab >= 1.0: break
	check("let go, it is back in his hand", home <= 45, "%.2f s" % (home / 60.0))
	check("a quick shot lands", t < 30, "%.2f s from letting go" % (t / 60.0))
	print("fails ", fails)
	quit(mini(fails, 1))
