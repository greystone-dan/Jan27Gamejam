extends SceneTree
# Random play, looking for the cable breaking: godot --headless --path cablelab --fixed-fps 60 -s tests/fuzz.gd -- seed=1 secs=120
var m: Node3D
func _init() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	_play.call_deferred()
func _play() -> void:
	var rng := RandomNumberGenerator.new()
	var secs := 120
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): rng.seed = int(a.substr(5))
		if a.begins_with("secs="): secs = int(a.substr(5))
	var inp := {"move": Vector2.ZERO, "aim": Vector2.ZERO, "e": false, "q": false, "z": false}
	var worst := [0.0, 0.0]
	var long := [0, 0]
	var states := {}
	var crossed := 0
	var bad := 0
	for f in secs * 60:
		if rng.randf() < 0.03:
			inp.move = Vector2.from_angle(rng.randf() * TAU) if rng.randf() < 0.8 else Vector2.ZERO
		if rng.randf() < 0.02:
			inp.aim = m.posts[rng.randi() % 6].p if rng.randf() < 0.6 else Vector2(rng.randf_range(-12, 12), rng.randf_range(-8, 8))
		if rng.randf() < 0.04: inp.e = not inp.e
		if rng.randf() < 0.008: inp.q = rng.randf() < 0.3
		if rng.randf() < 0.008: inp.z = rng.randf() < 0.3
		m.bot = inp
		await physics_frame
		states[m.state] = states.get(m.state, 0) + 1
		var p: Vector2 = m.pos()
		if not p.is_finite() or absf(p.x) > 12.1 or absf(p.y) > 8.1:
			bad += 1
			if bad < 4: print("  out of the room at ", p, " state ", m.state)
		for c in [0, 1]:
			if c == 1 and not m.state in ["hooked", "lie", "home"]: continue
			var s: float = m.sim.real_length(c) - m.sim.get_length(c)
			if s > worst[c]: worst[c] = s
			if s > 0.35:
				long[c] += 1
				if long[c] % 20 == 1: print("  cable %d over by %.1f in %s at %s, f %d, len %.1f, q %s z %s" % [c, s, m.state, p, f, m.sim.get_length(c), inp.q, inp.z])
		if p.x > 5.3: crossed += 1
	print("seed %d: worst overstretch %.2f m / %.2f m, frames over 0.35 m: %s, out of room %d, across %d, %s" % [rng.seed, worst[0], worst[1], long, bad, crossed, states])
	quit()
