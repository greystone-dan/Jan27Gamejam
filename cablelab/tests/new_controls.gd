extends "res://tests/mouse.gd"
# A short clip of the controls from the player's own view. Needs --fixed-fps 60 and a display.
#   ... --resolution 960x540 -s tests/new_controls.gd -- out=/folder part=pick
var out := ""
var _still := 0
func look(aim: Vector2, frames: int, extra := {}, film := true) -> void:
	for i in frames:
		m.bot = {"move": Vector2.ZERO, "aim": aim, "q": false, "z": false, "L": false, "R": false, "wheel": 0}
		m.bot.merge(extra, true)
		RenderingServer.render_loop_enabled = film and i % 2 == 0
		await process_frame
		if film and i % 2 == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [out, _still], 0.92)
			_still += 1

func _play() -> void:
	m.label.visible = false
	var part := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("part="): part = a.substr(5)
	RenderingServer.render_loop_enabled = false
	match part:
		"camera":
			var a := Vector2(-3, 0.5)
			await look(a, 40, {}, false)
			await look(a, 50)
			for i in 110:
				var t := smoothstep(0.0, 1.0, i / 110.0)
				await look(m.pos() + Vector2(4, 0).rotated(sin(t * TAU) * 0.9), 1, {"move": Vector2(1, 0) if i > 20 else Vector2.ZERO})
		"pick":
			var to: Vector2 = await face_up(4.2)
			await look(to, 50, {}, false)
			await look(to, 50)
			for d in [Vector2(0, 9), Vector2(-9, 0), Vector2(9, 0)]:
				await look(to, 8, {"M": true, "moved": d * 1.6})
				await look(to, 26, {"M": true})
			await look(to, 30)
			await look(to, 60, {"R": true})
			await look(to, 45, {"R": true, "moved": Vector2(0, 5)})
			await look(to, 25, {"R": true})
			await look(to, 110)
		"big":
			var to: Vector2 = await face_up(1.9)
			await look(to, 50, {}, false)
			await look(to, 60)
			await look(to, 75, {"L": true})
			await look(to, 110)
		"shield":
			await walk(Vector2(0.0, -0.4))
			var who := -1
			for i in m.crates.size():
				if m.crates[i].has("gun") and m.crates[i].home.y < -6.0: who = i
			var go := 0
			m.things.armed = who
			for i in 420:
				var q: Vector3 = m.sim.body_pos(m.crates[who].body)
				await look(Vector2(q.x, q.z), 1, {"guard": i > 40})
				if not m.things.alive(m.crates[who]): go += 1
				if go > 50: break
	quit()
