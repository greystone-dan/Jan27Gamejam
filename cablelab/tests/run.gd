extends SceneTree
# Plays the room by script and reports. Optional: -- shots=/folder to save pictures (needs a display).
#   godot --headless --path cablelab --fixed-fps 60 -s tests/run.gd
var m: Node3D
var shots := ""
var fails := 0
var fps := 60                    # fps=144 with --fixed-fps 144 plays it at another screen speed

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.substr(6)
		if a.begins_with("fps="):
			fps = int(a.substr(4))
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	RenderingServer.render_loop_enabled = false
	_play.call_deferred()

func idle(aim: Vector2, move := Vector2.ZERO, e := false) -> Dictionary:
	return {"move": move, "aim": aim, "e": e, "q": false, "z": false}

func run(inp: Dictionary, frames: int) -> void:
	m.bot = inp
	for i in maxi(1, frames * fps / 60):
		await process_frame

# Walk him to a spot, or give up.
func walk(to: Vector2, most := 600) -> void:
	for i in most * fps / 60:
		var d: Vector2 = to - m.pos()
		if d.length() < 0.15:
			break
		m.bot = idle(to + d.normalized() * 2.0, d.normalized())
		await process_frame
	await run(idle(to + Vector2(1, 0)), 10)

func shot(name_: String) -> void:
	if shots != "":
		# Drawing is off between pictures, to save time. Needs --fixed-fps.
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots + "/" + name_ + ".png")
		RenderingServer.render_loop_enabled = false

func check(what: String, ok: bool, detail := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", what, detail])
	if not ok:
		fails += 1

func stretch(c: int) -> float:
	return m.sim.real_length(c) / m.sim.get_length(c) - 1.0

# The deepest the cable behind him is inside any post, in metres.
func inside() -> float:
	var line: PackedVector3Array = m.sim.points(m.main_c)
	var worst := 0.0
	for p in m.posts:
		for i in line.size() - 1:
			var a := Vector2(line[i].x, line[i].z)
			var b := Vector2(line[i + 1].x, line[i + 1].z)
			if maxf(line[i].y, line[i + 1].y) < p.top:
				worst = maxf(worst, p.r - Geometry2D.get_closest_point_to_segment(p.p, a, b).distance_to(p.p))
	return worst

func _play() -> void:
	await run(idle(Vector2(0, 0)), 100)
	await shot("01-start")
	check("he stands still when left alone", m.pos().distance_to(m.START) < 0.05, str(m.pos()))
	var a: PackedVector3Array = m.sim.points(0)
	await run(idle(Vector2(0, 0)), 1)
	var b: PackedVector3Array = m.sim.points(0)
	var most := 0.0
	for i in mini(a.size(), b.size()):
		most = maxf(most, a[-1 - i].distance_to(b[-1 - i]))
	check("the cable lies still too", most < 0.015, "%.4f m a frame" % most)
	check("rests without stretching", stretch(0) < 0.02, "%.1f%%" % (stretch(0) * 100.0))
	# Round the first post.
	var post: Vector2 = m.posts[0].p
	var post_r: float = m.posts[0].r
	var worst := 0.0
	for q in [post + Vector2(0, 1.2), post + Vector2(1.2, 0), post + Vector2(0, -1.2), post + Vector2(-1.2, 0), post + Vector2(0, 1.4), post + Vector2(2.5, 1.0)]:
		await walk(q)
		worst = maxf(worst, inside())
	await run(idle(Vector2(0, 0)), 60)
	await shot("02-wrapped")
	check("wraps round a post", m.goals.wrap, "%.2f turns" % m.sim.turns_about(0, post, post_r + 0.9))
	check("stays out of the post", worst < 0.08, "%.3f m inside" % worst)
	check("no stretch when wrapped", stretch(0) < 0.04, "%.1f%%" % (stretch(0) * 100.0))
	# Pulling against it.
	m._reset()
	m.tune.length = 8.0
	await run(idle(Vector2(20, 0), Vector2(1, 0)), 240)
	var before: Vector2 = m.pos()
	await run(idle(Vector2(20, 0), Vector2(1, 0)), 60)
	check("the end of the cable holds him", before.x < -1.5 and before.x > -3.6 and absf(m.pos().x - before.x) < 0.05 and m.pos().distance_to(before) < 0.2 and stretch(0) < 0.05, "at %.1f, moved %.2f m, stretch %.1f%%" % [before.x, m.pos().distance_to(before), stretch(0) * 100.0])
	await shot("03-taut")
	# Home again.
	m._reset()
	m.tune.length = 26.0
	await run(idle(Vector2(0, 0)), 30)
	# Crate: throw the loop on it and winch it in.
	await walk(Vector2(-4.2, 1.4))
	await walk(Vector2(-4.2, 4.0))
	var stood: Vector2 = m.pos()
	var c: Vector3 = m.sim.body_pos(1)
	var aim := Vector2(c.x, c.z)
	await run(idle(aim, Vector2.ZERO, true), 20)
	await shot("04-aim")
	await run(idle(aim), 12)
	await shot("05-flying")
	await run(idle(aim), 40)
	check("the loop catches the crate", m.state == "hooked", m.state)
	await shot("06-caught")
	check("catching it does not yank it", Vector2(m.sim.body_pos(1).x, m.sim.body_pos(1).z).distance_to(aim) < 0.3, str(m.sim.body_pos(1)))
	await run(idle(aim, Vector2.ZERO, true), 60)
	c = m.sim.body_pos(1)
	check("winching drags the crate", Vector2(c.x, c.z).distance_to(aim) > 0.8, "%.2f m, he moved %.2f" % [Vector2(c.x, c.z).distance_to(aim), m.pos().distance_to(stood)])
	check("and he stays put", m.pos().distance_to(stood) < 0.5)
	await shot("07-dragging")
	await run(idle(aim), 5)
	await run(idle(aim, Vector2.ZERO, true), 4)
	await run(idle(aim), 90)
	check("a tap lets go and it winds home", m.state == "", m.state)
	# Across the drop.
	m._reset()
	await run(idle(Vector2(0, 0)), 20)
	await walk(Vector2(-1.5, 1.4))
	await walk(Vector2(1.3, 0.4))
	stood = m.pos()
	var far: Vector2 = m.posts[4].p
	await run(idle(far, Vector2.ZERO, true), 20)
	for i in 4:
		await run(idle(far), 6)
		await shot("08-throw-%d" % i)
	await run(idle(far), 30)
	check("the throw does not tow him", m.pos().distance_to(stood) < 0.25, "%.2f m" % m.pos().distance_to(stood))
	check("the loop catches the far post", m.state == "hooked", "%s at %s" % [m.state, m.pos()])
	await run(idle(far, Vector2.ZERO, true), 45)
	await shot("09-over-the-drop")
	await run(idle(far, Vector2.ZERO, true), 120)
	check("winches himself across", m.pos().x > 5.3, "at %s, y %.2f" % [m.pos(), m.robot.position.y])
	await shot("10-across")
	# Base winch drags him home.
	await run(idle(far), 5)
	await run(idle(far, Vector2.ZERO, true), 4)
	await run(idle(far), 60)
	var at: Vector2 = m.pos()
	m.bot = idle(far)
	m.bot.q = true
	for i in 420 * fps / 60:
		await process_frame
	check("the base winch drags him back", m.pos().x < at.x - 1.0, str(m.pos()))
	await walk(Vector2(7.0, 3.0), 200)
	print("walked to ", m.pos(), " stretch ", stretch(0))
	# Frame cost of the cable alone.
	var t := Time.get_ticks_usec()
	for i in 200 * fps / 60:
		m.sim.step(1.0 / 60.0)
	print("cable step: %.3f ms, cable out %.1f m" % [(Time.get_ticks_usec() - t) / 200000.0, m.sim.get_length(0)])
	print("failures: ", fails)
	quit(1 if fails else 0)
