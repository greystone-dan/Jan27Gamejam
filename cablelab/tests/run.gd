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
	seed(1) # his idle glances are random: this makes every run the same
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
	var base := Vector2(m.arm.base.x, m.arm.base.z)
	check("the end of the cable holds him", before.x < -1.5 and before.x > -3.6 and absf(m.pos().distance_to(base) - before.distance_to(base)) < 0.05 and stretch(0) < 0.05, "at %.1f, moved %.2f m, stretch %.1f%%" % [before.x, m.pos().distance_to(before), stretch(0) * 100.0])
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
	await clips()
	await spools()
	await strung()
	await hands()
	await next_loop()
	await one_hand()
	await looking()
	await walk(Vector2(7.0, 3.0), 200)
	print("walked to ", m.pos(), " stretch ", stretch(0))
	# Frame cost of the cable alone.
	var t := Time.get_ticks_usec()
	for i in 200 * fps / 60:
		m.sim.step(1.0 / 60.0)
	print("cable step: %.3f ms, cable out %.1f m" % [(Time.get_ticks_usec() - t) / 200000.0, m.sim.get_length(0)])
	print("failures: ", fails)
	quit(1 if fails else 0)


# Loops hooked to his belt: clip a crate on, clip a post on, take them back in order.
func clips() -> void:
	m._reset()
	await walk(Vector2(-4.2, 1.4))
	await walk(Vector2(-3.9, 3.4))
	await catch_(Vector2(-1.2, 4.6))
	await run(idle(Vector2(-1.2, 4.6), Vector2.ZERO, true), 90)
	await clip_()
	print("      crate at ", m.sim.body_pos(m.crates[0].body), " its loop %.1f m" % m.clips[0].len)
	check("the crate's loop goes on his belt", m.clips.size() == 1 and m.state == "", "%d on, hand %s" % [m.clips.size(), m.state])
	# Walk off with it.
	var body: int = m.crates[0].body
	var was: Vector3 = m.sim.body_pos(body)
	await walk(Vector2(-3.6, -0.2), 300)
	await walk(Vector2(1.2, 1.4), 400)
	var now: Vector3 = m.sim.body_pos(body)
	check("the clipped crate follows him", was.distance_to(now) > 2.0, "%.1f m, now %.1f m behind" % [was.distance_to(now), Vector2(now.x, now.z).distance_to(m.pos())])
	# A second loop over the drop, and both go across.
	var far: Vector2 = m.posts[4].p
	await catch_(far)
	check("a second loop flies with one clipped on", m.state == "hooked" and m.clips.size() == 1, m.state)
	await run(idle(far, Vector2.ZERO, true), 330)
	now = m.sim.body_pos(body)
	check("he winches over with the crate hanging off him", m.pos().x > 5.0 and now.x > 2.6, "he is at %.1f, the crate at %.1f" % [m.pos().x, now.x])
	await shot("08-clipped")
	await run(idle(far), 10)
	await clip_()
	check("two on his belt", m.clips.size() == 2, str(m.clips.size()))
	await run(idle(far), 30)
	await clip_()
	check("the last on is the first off", m.clips.size() == 1 and m.state == "hooked" and m.hooked.kind == "post", "%d on, hand %s" % [m.clips.size(), m.state])
	await run(idle(far, Vector2.ZERO, true), 4)
	await run(idle(far), 90)
	await clip_()
	check("then the crate's", m.clips.is_empty() and m.state == "hooked" and m.hooked.kind == "crate", "%d on, hand %s" % [m.clips.size(), m.state])

func catch_(aim: Vector2) -> void:
	await run(idle(aim, Vector2.ZERO, true), 25)
	await run(idle(aim), 75)

func clip_() -> void:
	var i := idle(m.aim_at)
	i["c"] = true
	await run(i, 4)
	await run(idle(m.aim_at), 30)

# Each clip has its own spool: one winds in and out while the others stay as they are.
func spools() -> void:
	m._reset()
	await walk(Vector2(-4.4, -0.2))
	for i in [0, 1]:
		await catch_(m.posts[i].p)
		await clip_()
		await walk(Vector2(-4.9, 0.4))
	await run(idle(m.posts[1].p), 30)
	for i in 2:
		var at: Vector2 = m.pos()
		var to: Vector2 = m.posts[m.clips[i].h.i].p
		var lens := [m.clips[0].len, m.clips[1].len]
		var out := idle(m.posts[1].p)
		out["spool"] = [0.0, 0.0, 0.0]
		out.spool[1 - i] = -1.0
		await run(out, 60) # slack on the other one, so it can go
		check("letting out spool %d leaves the other alone" % (2 - i), m.clips[1 - i].len > lens[1 - i] + 3.0 and absf(m.clips[i].len - lens[i]) < 0.1, "%.1f and %.1f m, were %.1f and %.1f" % [m.clips[0].len, m.clips[1].len, lens[0], lens[1]])
		var back := idle(m.posts[1].p)
		back["spool"] = [0.0, 0.0, 0.0]
		back.spool[i] = 1.0
		lens = [m.clips[0].len, m.clips[1].len]
		await run(back, 150)
		check("winding in spool %d takes him to what it holds" % (i + 1), m.pos().distance_to(to) < minf(1.9, at.distance_to(to)) and absf(m.clips[1 - i].len - lens[1 - i]) < 0.1, "from %.1f to %.1f m away, the other %.1f m" % [at.distance_to(to), m.pos().distance_to(to), m.clips[1 - i].len])

# Clipped to two posts and wound in tight between them, something has to give, and he must not tremble.
func strung() -> void:
	m._reset()
	await walk(Vector2(-4.4, -0.2))
	for i in [0, 1]:
		await catch_(m.posts[i].p)
		await run(idle(m.posts[i].p, Vector2.ZERO, true), 120)
		await run(idle(m.posts[i].p), 10)
		await clip_()
	check("clipped to two posts", m.clips.size() == 2, str(m.clips.size()))
	for how in ["standing", "pulling", "wound home"]:
		m.bot = idle(m.posts[1].p, Vector2(0, 1) if how == "pulling" else Vector2.ZERO)
		m.bot.q = how == "wound home"
		for i in 90 * fps / 60:
			await process_frame
		var shake := 0.0
		var last: Vector2 = m.pos()
		var step := Vector2.ZERO
		var over := 0.0
		for i in fps:
			await process_frame
			var now: Vector2 = m.pos() - last
			last = m.pos()
			shake += now.distance_to(step) # back and forth counts, steady sliding does not; 0.3 is half a centimetre a frame, his own trudging
			step = now
			for k in m.clips:
				over = maxf(over, m.sim.real_length(k.c) - m.sim.get_length(k.c))
		check("strung between them he does not tremble, " + how, shake < 0.3 and over < 0.2, "%.3f m in a second, clips over by %.2f m" % [shake, over])

# The loop between his hands hangs there. It must not swing by itself or float up.
func hands() -> void:
	m._reset()
	for how in ["standing", "after a walk"]:
		if how == "after a walk":
			await run(idle(Vector2(9, 0), Vector2(1, 0)), 90)
		await run(idle(Vector2(9, 0)), 90)
		var was := PackedVector3Array()
		var low := 9.0
		var sum := 0.0
		for i in fps:
			await process_frame
			var now: PackedVector3Array = m.sim.points(m.loop_c)
			for k in now.size():
				low = minf(low, now[k].y)
				if was.size() == now.size():
					sum += now[k].distance_to(was[k])
			was = now
		var mean := sum * fps / (fps - 1) / was.size()
		check("the loop hangs still between his hands, " + how, mean < 0.5 and low < 0.9, "%.2f m/s, lowest point %.2f m" % [mean, low])

# After a hook shuts he pulls out the next loop. It must come out calmly, and a throw asked for
# while he is still at it goes as soon as it can.
func next_loop() -> void:
	m._reset()
	await walk(Vector2(-4.4, -0.2))
	for k in 3:
		await catch_(m.posts[k].p)
		await run(idle(m.posts[k].p, Vector2.ZERO, true), 30)
		await run(idle(m.posts[k].p), 10)
		var press := idle(m.aim_at)
		press["c"] = true
		m.bot = press
		for i in fps:
			await process_frame
			if m.clips.size() > k:
				break
		m.bot = idle(m.posts[(k + 1) % 3].p)
		var fastest := 0.0
		var over := 0.0
		var was := PackedVector3Array()
		var took := 0
		while m._grab < 1.0 and took < 2 * fps:
			await process_frame
			took += 1
			var now: PackedVector3Array = m.sim.points(m.loop_c)
			if was.size() == now.size(): # how much faster the cable is than his hands
				var hands_ := maxf(now[0].distance_to(was[0]), now[-1].distance_to(was[-1]))
				for i in was.size():
					fastest = maxf(fastest, (now[i].distance_to(was[i]) - hands_) * fps)
			was = now
			over = maxf(over, m.sim.real_length(m.loop_c) - m.sim.get_length(m.loop_c))
		# The short loop may flip over to its other side as the left hand takes it: 6 cm in one frame.
		check("he pulls out a new loop over hook %d" % (k + 1), m.loop_len > 1.1 and took < fps and fastest < maxf(5.0, 0.06 * fps) and over < 0.12, "%.2f s, at most %.1f m/s faster than his hands, over by %.2f m" % [float(took) / fps, fastest, over])
		if k < 2:
			await run(idle(m.posts[k + 1].p), 30)
	# A throw asked for while his left hand is still busy.
	m._reset()
	await walk(Vector2(-4.4, -0.2))
	await catch_(m.posts[0].p)
	m.bot = idle(m.posts[0].p)
	m.bot["c"] = true
	for i in fps:
		await process_frame
		if m._grab < 0.5:
			break
	await run(idle(m.posts[1].p, Vector2.ZERO, true), 4)
	await run(idle(m.posts[1].p), 110)
	check("a throw asked for too early goes when he is ready", m.clips.size() == 1 and m.state == "hooked" and m.hooked.i == 1, "%d on, hand %s" % [m.clips.size(), m.state])

# The melee grip: both strands in his right fist, side by side, with slack on to his left hand. He
# walks about with it, gives the strand back, and a throw asked for in that grip still goes.
func one_hand() -> void:
	m._reset()
	await run(idle(Vector2(9, 0)), 30)
	m.one_hand = true
	var jump := 0.0
	var was: PackedVector3Array = m.sim.points(m.loop_c)
	var apart := 0.0
	var taut := 9.0
	var far := 0.0
	var lead := [9.0, 0.0]
	for i in 4 * fps:
		m.bot = idle(Vector2(9, 0), Vector2(1, 0) if i > fps and i < 3 * fps else Vector2.ZERO)
		await process_frame
		var now: PackedVector3Array = m.sim.points(m.loop_c)
		for k in now.size():
			jump = maxf(jump, (now[k].distance_to(was[k]) - m._vel.length() / fps) * fps)
		was = now
		if m.in_one_hand >= 1.0 and i > fps:
			for k in range(1, now.size() / 2):
				apart = maxf(apart, now[k].distance_to(now[now.size() - 1 - k]))
			taut = minf(taut, m.sim.get_length(m.slack_c) - m.arm.fist_back().distance_to(m.arm.left()))
			far = maxf(far, m.sim.real_length(m.slack_c) / m.sim.get_length(m.slack_c) - 1.0)
			var long: float = lead_()
			lead = [minf(lead[0], long), maxf(lead[1], long)]
	check("his right fist takes both strands, and they hang side by side", m.in_one_hand >= 1.0 and apart < 0.13, "%.2f m apart at most" % apart)
	check("the slack to his left hand stays slack", taut > 0.05 and far < 0.03, "%.2f m to spare at least, stretched %.1f%%" % [taut, far * 100.0])
	check("nothing jumps as the strands change over", jump < 7.0, "%.1f m/s at most" % jump)
	check("the lead from his chest to his head keeps its length", lead[1] - lead[0] < 0.02, "%.3f to %.3f m" % lead)
	m.one_hand = false
	await run(idle(Vector2(9, 0)), 40)
	check("and the left hand gets its strand back", m.in_one_hand <= 0.0 and m.arm.slack.is_empty(), str(m.in_one_hand))
	m.one_hand = true
	await run(idle(Vector2(9, 0)), 40)
	await run(idle(m.posts[0].p, Vector2.ZERO, true), 2)
	for i in 2 * fps:
		m.bot = idle(m.posts[0].p)
		await process_frame
		if m.state == "fly":
			break
	check("a throw asked for with one hand goes once he has both on it", m.state == "fly" and m.in_one_hand <= 0.0, m.state)

# With a crate on the loop he still turns with the mouse, and turns to the crate only to tug it.
func looking() -> void:
	m._reset()
	await walk(Vector2(-4.2, 1.4))
	await walk(Vector2(-3.9, 3.4))
	await catch_(Vector2(-1.2, 4.6))
	await run(idle(Vector2(-1.2, 4.6)), 40)
	var here: Vector2 = m.pos()
	var fastest := 0.0
	var over := 0.0
	var was: PackedVector3Array = m.sim.points(m.loop_c)
	for i in 3 * fps:
		var turn := TAU * float(i) / (1.5 * fps)
		m.bot = idle(m.pos() + Vector2(sin(turn), cos(turn)) * 5.0)
		await process_frame
		var now: PackedVector3Array = m.sim.points(m.loop_c)
		for k in range(1, mini(was.size(), now.size())):
			fastest = maxf(fastest, was[was.size() - k].distance_to(now[now.size() - k]) * fps)
		was = now
		over = maxf(over, m.sim.real_length(m.loop_c) - m.sim.get_length(m.loop_c))
	check("turned round twice with a crate on the loop, the cable stays calm", m.state == "hooked" and fastest < maxf(15.0, 0.14 * fps) and over < 0.3, "%s, %.1f m/s at most, over by %.2f m, moved %.2f m" % [m.state, fastest, over, m.pos().distance_to(here)])
	var back: Vector2 = m.pos() + Vector2(-3.0, -2.0)
	await run(idle(back), 50)
	check("he faces where he looks, with his back to the crate", m.aim_dir.dot((back - m.pos()).normalized()) > 0.95, str(m.aim_dir))
	m.mouse.tugging = true
	await run(idle(back), 50)
	var c: Vector3 = m.sim.body_pos(m.crates[0].body)
	check("and turns to it to tug", m.aim_dir.dot((Vector2(c.x, c.z) - m.pos()).normalized()) > 0.95, str(m.aim_dir))
	m.mouse.tugging = false

func lead_() -> float:
	var sum := 0.0
	for i in m.arm.LEAD_N - 1:
		var a: Vector4 = m.arm._lead._pts[i]
		var b: Vector4 = m.arm._lead._pts[i + 1]
		sum += Vector3(a.x, a.y, a.z).distance_to(Vector3(b.x, b.y, b.z))
	return sum
