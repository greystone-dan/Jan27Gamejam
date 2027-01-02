extends "res://tests/run.gd"
# The club, the big blow and every tip, played by script.
#   godot --headless --path cablelab --fixed-fps 60 -s tests/fight.gd
# With a display, -- strip=/folder every=3 saves small pictures of the whole thing; only=big plays one part; game: from the game's own camera.
var strip := ""
var every := 3
var only := ""
var n := 0
var tag := ""
var close := true
var top := false
var keep := ""                   # save only this part's pictures
var wide := false
var eye: Camera3D

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("strip="): strip = a.substr(6)
		if a.begins_with("every="): every = int(a.substr(6))
		if a == "wide": wide = true
		if a == "top": top = true
		if a == "game": close = false
		if a.begins_with("keep="): keep = a.substr(5)
		if a.begins_with("only="): only = a.substr(5)
	super()

func _process(_d: float) -> bool:
	if strip != "" and tag != "" and (keep == "" or tag == keep):
		if RenderingServer.render_loop_enabled:
			var i := root.get_texture().get_image()
			i.save_jpg("%s/%s%03d.jpg" % [strip, tag, n / every], 0.9)
		n += 1
		RenderingServer.render_loop_enabled = n % every == 0
		if close:
			_look()
	return false

func _look() -> void:
	var p: Vector3 = m.robot.position
	var d := Vector3(m.aim_dir.x, 0, m.aim_dir.y)
	var side := Vector3(-d.z, 0, d.x)
	if eye == null:
		eye = Camera3D.new()
		eye.fov = 50
		root.add_child(eye)
		eye.make_current()
		var l := OmniLight3D.new()
		l.omni_range = 9.0
		l.light_energy = 1.2
		eye.add_child(l)
	if top:
		eye.look_at_from_position(p + d * 1.0 + Vector3(0, 6.5, 0), p + d * 1.0, d)
		return
	if wide:
		eye.look_at_from_position(p + side * 5.6 + Vector3(0, 2.6, 0) + d * 2.4, p + d * 2.4 + Vector3(0, 0.6, 0))
		return
	eye.look_at_from_position(p + side * 3.3 + Vector3(0, 1.7, 0) + d * 0.9, p + d * 0.9 + Vector3(0, 0.75, 0))

func act(aim: Vector2, frames: int, l := false, r := false, move := Vector2.ZERO) -> void:
	var i := idle(aim, move)
	i["l"] = l
	i["r"] = r
	await run(i, frames)

func begin(what: String) -> bool:
	if only != "" and only != what:
		return false
	m._reset()
	tag = ""
	return true

# Stand him `off` from a practice robot, facing it.
func face_up(off: float, which := 2) -> Vector2:
	var b: int = m.crates[which].body
	m.crates[which].hp = 9999.0
	var at := Vector2(0.2, -1.8)
	m.sim.set_body(b, Vector3(at.x, 0.35, at.y + off))
	m.sim.set_body(m.me, Vector3(at.x, 0.5, at.y))
	m.sim.set_length(m.main_c, 14.5)
	for i in 3:
		await act(at + Vector2(0, off), 1)
	m._new_loop()
	var to := at + Vector2(0, off)
	await act(to, 50)
	return to

func sane(what: String) -> void:
	# He keeps the club out a few seconds after a fight.
	for i in 320 * fps / 60:
		if m.moves.mode == "" and i > 20: break
		await process_frame
	for i in 30: await process_frame
	var line: PackedVector3Array = m.sim.points(m.loop_c)
	var far := 0.0
	for p in line:
		if not p.is_finite():
			far = INF
		far = maxf(far, p.distance_to(m.robot.position))
	check(what + ": both hands again, cable whole", m.moves.mode == "" and far < 2.5 and stretch(m.loop_c) < 0.1, "%s far %.1f stretch %.2f" % [m.moves.mode, far, stretch(m.loop_c)])

func _play() -> void:
	m.label.visible = false
	if begin("swing"):
		var to: Vector2 = await face_up(1.35)
		var from: Vector3 = m.sim.body_pos(3)
		tag = "swing"; n = 0
		await act(to, 6)
		var quickest := 0.0
		for k in 3:
			await act(to, 5, true)
			for i in 30:
				await act(to, 1)
				quickest = maxf(quickest, m.moves.swing_speed)
				if i % 5 == 0 and OS.has_environment("TALK"):
					var q: Vector3 = m.sim.body_pos(3)
					print("%s %.2f him %s it %s vel %s" % [m.moves.combo.move, m.moves.combo.t, m.pos(), Vector2(q.x, q.z), m._vel])
		await act(to, 70)
		tag = ""
		check("three swings land", m.moves.hits >= 3, "%d hits, end of the club %.0f m/s" % [m.moves.hits, quickest])
		check("the blows push it back", m.sim.body_pos(3).distance_to(from) > 0.3, "%.2f m" % m.sim.body_pos(3).distance_to(from))
		await act(to, 150)
		await sane("club")
	if begin("big"):
		var to: Vector2 = await face_up(1.7)
		var was: int = m.moves.hits
		var z: Vector3 = m.sim.body_pos(3)
		tag = "big"; n = 0
		await act(to, 75, true)
		check("held, he waits with it wound right back", m.moves._big and m.moves.combo.waiting and m.moves._charge > 0.95, "%s %.2f" % [m.moves.combo.move, m.moves._charge])
		await act(to, 70)
		tag = ""
		check("let go, the big blow lands", m.moves.hits > was and m.sim.body_pos(3).distance_to(z) > 0.5, "%d hits, %.2f m" % [m.moves.hits - was, m.sim.body_pos(3).distance_to(z)])
		await act(to, 200)
		await sane("big blow")
	for k in 3:
		var what: String = m.moves.TIPS[k]
		if not begin(what):
			continue
		m.moves.tip = k
		var to: Vector2 = await face_up(4.5)
		var from: Vector3 = m.sim.body_pos(3)
		var was: int = m.moves.hits
		tag = what; n = 0
		await act(to, 4)
		await act(to, 70 if k == 1 else 8, false, true)
		await act(to, 60)
		tag = ""
		var now: Vector3 = m.sim.body_pos(3)
		var gone := now.z - from.z
		check("%s hits" % what, m.moves.hits > was, "moved it %.2f m" % gone)
		check("%s does its job" % what, gone < -1.5 if k == 1 else gone > 0.4, "")
		await act(to, 120)
		await sane(what)
	if begin("post"):
		m.moves.tip = 1
		await walk(Vector2(-1.0, 0.6))
		var far: Vector2 = m.posts[4].p
		await act(far, 20)
		tag = "post"; n = 0
		for i in 16:
			await act(far, 10, false, true)
			print("  ", m.moves.mode, " ", m.pos(), " cable %.2f pull %.0f base %.1f" % [m.loop_len, m.sim.tension_at(m.loop_c, false), m.sim.tension_at(m.main_c, false)])
		tag = ""
		check("the magnet pulls him over the drop", m.pos().x > 5.0, str(m.pos()))
		await act(far, 120)
		await sane("post")
	print("fails ", fails)
	quit(mini(fails, 1))
