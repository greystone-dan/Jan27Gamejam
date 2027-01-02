extends "res://tests/run.gd"
# Films one scene: -- shots=/folder scene=wrap|crate|cross|weight|clips|turn   (needs a display and --fixed-fps 60)
var scene := "wrap"
var n := 0
var rolling := false

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("scene="):
			scene = a.substr(6)
	super()

func _process(_d: float) -> bool:
	# Pictures of every other frame: 30 a second.
	if rolling:
		# Only those are drawn (needs --fixed-fps; take this out if the room gets GPU particles).
		if RenderingServer.render_loop_enabled:
			root.get_texture().get_image().save_jpg("%s/%s%04d.jpg" % [shots, scene, n], 0.92)
			n += 1
		RenderingServer.render_loop_enabled = not RenderingServer.render_loop_enabled
	return false

func roll() -> void:
	RenderingServer.render_loop_enabled = true
	rolling = true

func _play() -> void:
	match scene:
		"wrap":
			await walk(Vector2(-7.6, -1.4))
			roll()
			var post: Vector2 = m.posts[0].p
			for q in [Vector2(1.1, 1.0), Vector2(1.1, -1.0), Vector2(-1.1, -1.0), Vector2(-1.2, 1.0), Vector2(2.6, 1.2)]:
				await walk(post + q)
			m.bot = idle(Vector2(0, 0))
			m.bot.q = true
			for i in 80: await process_frame
		"crate":
			await walk(Vector2(-4.2, 1.0))
			await walk(Vector2(-3.6, 1.6))
			roll()
			var c: Vector3 = m.sim.body_pos(1)
			var aim := Vector2(c.x, c.z)
			await run(idle(aim), 20)
			await run(idle(aim, Vector2.ZERO, true), 35)
			await run(idle(aim), 75)
			await run(idle(aim, Vector2.ZERO, true), 50)
			await run(idle(Vector2(-7, 1)), 5)
			for q in [Vector2(-5.2, 0.6), Vector2(-7.6, 1.6), Vector2(-9.0, 3.4), Vector2(-9.6, 6.6)]:
				await walk(q, 260)
			await run(idle(Vector2(-8, 5)), 30)
		"weight":
			# Free, then the same walk with the cable dragged round two posts.
			await walk(Vector2(-4.4, 0.4))
			await walk(Vector2(-2.3, 0.2))
			await walk(Vector2(-2.3, -2.0))
			await walk(Vector2(-4.6, -2.0))
			await walk(Vector2(-4.6, 0.6))
			roll()
			await walk(Vector2(1.2, 1.4))
			await run(idle(Vector2(6, 1.4)), 25)
		"lean":
			# Prints how far he leans: free, then hauling.
			for q in [Vector2(-5, 0.4), Vector2(-2.3, 0.2), Vector2(-2.3, -2.0), Vector2(-4.6, -2.0), Vector2(-4.6, 0.6), Vector2(1.2, 1.4)]:
				await walk(q)
				print(q, " lean %.2f roll %.2f load %.0f speed %.1f strain %.0f" % [m.robot._tip.x, m.robot._roll.x, m._load, m._vel.length(), m._strain])
		"clips":
			await walk(Vector2(-4.2, 1.4))
			await walk(Vector2(-3.9, 3.4))
			var c: Vector3 = m.sim.body_pos(1)
			roll()
			await catch_(Vector2(c.x, c.z))
			await clip_()
			await walk(Vector2(-3.6, -0.2), 300)
			await walk(Vector2(1.2, 1.4), 400)
			var far: Vector2 = m.posts[4].p
			await catch_(far)
			await run(idle(far, Vector2.ZERO, true), 260)
			await clip_()
			await run(idle(far), 40)
		"turn":
			await walk(Vector2(-5.5, 1.0))
			roll()
			for a in 8:
				await run(idle(m.pos() + Vector2.from_angle(a * PI / 2.0) * 3.0), 22)
		"cross":
			await walk(Vector2(-1.5, 1.4))
			await walk(Vector2(1.3, 0.4))
			roll()
			var far: Vector2 = m.posts[4].p
			await run(idle(far), 15)
			await run(idle(far, Vector2.ZERO, true), 40)
			await run(idle(far), 70)
			await run(idle(far, Vector2.ZERO, true), 170)
			await run(idle(far), 20)
			await run(idle(far, Vector2.ZERO, true), 4)
			await run(idle(far), 40)
			await walk(Vector2(9.5, 3.0), 90)
	print(scene, " ", n, " frames ", m.goals)
	quit()
