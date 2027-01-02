# Random buttons in the full room, to shake out script errors.
extends "base.gd"

func run() -> void:
	var rng := RandomNumberGenerator.new()
	var seed_ := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() else 1
	rng.seed = seed_
	for step in 900:
		match rng.randi_range(0, 9):
			0, 1:
				var t: Array = g.enemies + g.props.live()
				if t.size():
					var o: Node = t[rng.randi() % t.size()]
					var at: Vector2 = o.pos2 if "pos2" in o else Vector2(o.global_position.x, o.global_position.z)
					var to: Vector2 = at - g.player.pos2
					want = {"aim": to.normalized(), "pull": to, "far": to.length(), "throw": true}
			2: want.throw = not want.get("throw", false)
			3: g.rig.carabiner()
			4: g.fake_reel = not g.fake_reel
			5: g.rig.select(rng.randi() % 4) if rng.randf() < 0.4 else null
			6: want.move = Vector2.from_angle(rng.randf() * TAU) if rng.randf() < 0.7 else Vector2.ZERO
			7: tap.whip = true
			8: g.restart_level() if rng.randf() < 0.03 else null
		await frames(rng.randi_range(3, 20))
