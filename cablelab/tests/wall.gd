# He swings right beside a wall, in eight directions: his fist must not go through it, or the cable
# gets caught on the far side and stretches.
# godot --headless --path cablelab --fixed-fps 60 -s tests/wall.gd [-- fps=60 off]   off: his arm as it was before
extends "res://tests/fight.gd"

func _play() -> void:
	m.label.visible = false
	if OS.get_cmdline_user_args().has("off"):
		m.robot.hand_room = Callable()
	var through := 0
	var over := 0.0
	var long := 0
	var frames := 0
	for side in [-7.05, -8.15]:
		for k in 8:
			m._reset()
			var at := Vector2(side, -6.2)
			m.sim.set_body(m.me, Vector3(at.x, 0.5, at.y))
			m.sim.set_length(m.main_c, 14.5)
			var to := at + Vector2.from_angle(TAU * k / 8.0) * 3.0
			await act(to, 2)
			m._new_loop()
			await act(to, 40)
			for i in 110:
				await act(m.pos() + Vector2.from_angle(TAU * k / 8.0) * 3.0, 1, i % 35 < 5)
				var f: Vector3 = m.arm.fist()
				# Tripped over his own cable, he lies where he fell.
				if m.robot.fallen: continue
				frames += 1
				if m.boxes.any(func(b): return (b.rect as Rect2).has_point(Vector2(f.x, f.z)) and f.y < b.top): through += 1
				var o: float = m.sim.real_length(m.loop_c) - m.loop_len
				over = maxf(over, o)
				if o > 0.35: long += 1
	check("his fist stays out of the wall", through < frames * 0.01, "%d of %d frames in it" % [through, frames])
	check("and the cable keeps its length", over < 1.2 and long < frames * 0.02, "%.2f m over at most, %d frames over 0.35" % [over, long])
	print("fails ", fails)
	quit(mini(fails, 1))
