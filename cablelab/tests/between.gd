extends "res://tests/run.gd"
# Hooked to two posts at once and pulled about, again and again, each a little different. This is where
# a tight cable and his own body set each other shaking. Counts the runs where he shakes.
#   godot --headless --path cablelab --fixed-fps 60 -s tests/between.gd -- fps=60 from=0 n=10
func _play() -> void:
	var from := 0
	var n := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("from="): from = int(a.substr(5))
		if a.begins_with("n="): n = int(a.substr(2))
	var bad := 0
	for v in range(from, from + n):
		m._reset()
		await walk(Vector2(-4.4 + 0.07 * (v % 5), -0.2 - 0.05 * (v % 3)))
		for i in ([0, 1] if v % 2 == 0 else [1, 0]):
			await catch_(m.posts[i].p)
			await run(idle(m.posts[i].p, Vector2.ZERO, true), 90 + 5 * v)
			await run(idle(m.posts[i].p), 10)
			await clip_()
			await run(idle(m.posts[1 - i].p), 30)
		var line := "fps %d v%d on %d:" % [fps, v, m.clips.size()]
		for how in ["standing", "pull z", "pull x", "home"]:
			m.bot = idle(m.posts[1].p, Vector2(0, 1) if how == "pull z" else Vector2(1, 0.3).normalized() if how == "pull x" else Vector2.ZERO)
			m.bot.q = how == "home"
			for i in 75 * fps / 60:
				await process_frame
			var shake := 0.0
			var last: Vector2 = m.pos()
			var step := Vector2.ZERO
			for i in fps:
				await process_frame
				var now: Vector2 = m.pos() - last
				last = m.pos()
				shake += now.distance_to(step)
				step = now
			line += "  %s %.2f" % [how, shake]
			if shake > 0.3:
				bad += 1
		print(line)
	print("fps %d bad %d of %d" % [fps, bad, n * 4])
	quit(1 if bad > 0 else 0)
