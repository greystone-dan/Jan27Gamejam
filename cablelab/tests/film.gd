extends "res://tests/run.gd"
# Films one scene: -- shots=/folder scene=wrap|crate|cross   (needs a display and --fixed-fps 60)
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
		if Engine.get_process_frames() % 2 == 0:
			root.get_texture().get_image().save_jpg("%s/%s%04d.jpg" % [shots, scene, n], 0.92)
			n += 1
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
			for i in 80: await physics_frame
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
			for q in [Vector2(-5.2, 0.6), Vector2(-7.6, 1.6), Vector2(-8.6, 3.4), Vector2(-8.6, 6.75)]:
				await walk(q, 120)
			await run(idle(Vector2(-8, 5)), 30)
		"cross":
			await walk(Vector2(-1.5, 1.4))
			await walk(Vector2(1.3, 0.4))
			roll()
			var far: Vector2 = m.posts[4].p
			await run(idle(far), 15)
			await run(idle(far, Vector2.ZERO, true), 40)
			await run(idle(far), 70)
			await run(idle(far, Vector2.ZERO, true), 110)
			await run(idle(far), 20)
			await run(idle(far, Vector2.ZERO, true), 4)
			await run(idle(far), 40)
			await walk(Vector2(9.5, 3.0), 90)
	print(scene, " ", n, " frames ", m.goals)
	quit()
