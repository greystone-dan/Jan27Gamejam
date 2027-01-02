extends SceneTree
# Random play, looking for the cable breaking: godot --headless --path cablelab --fixed-fps 60 -s tests/fuzz.gd -- seed=1 secs=120
var m: Node3D
func _init() -> void:
	seed(1) # his idle glances are random: this makes every run the same
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	_play.call_deferred()
func _play() -> void:
	var rng := RandomNumberGenerator.new()
	var secs := 120
	var fps := 60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): rng.seed = int(a.substr(5))
		if a.begins_with("secs="): secs = int(a.substr(5))
		if a.begins_with("fps="): fps = int(a.substr(4))
	var per := 60.0 / fps
	var hand := RandomNumberGenerator.new()
	hand.seed = rng.seed
	var inp := {"move": Vector2.ZERO, "aim": Vector2.ZERO, "e": false, "q": false, "z": false, "c": false}
	var worst := [0.0, 0.0]
	var long := [0, 0]
	var states := {}
	var crossed := 0
	var bad := 0
	var clipped := 0
	var over := [0.0, 0]
	var fight := [0.0, 0, 0]   # most over while fighting, frames over 0.6 m, frames fighting with a hook full
	var was := ""
	var still := 0
	for f in secs * fps:
		if rng.randf() < 0.03 * per:
			inp.move = Vector2.from_angle(rng.randf() * TAU) if rng.randf() < 0.8 else Vector2.ZERO
		if rng.randf() < 0.02 * per:
			inp.aim = m.posts[rng.randi() % 6].p if rng.randf() < 0.6 else Vector2(rng.randf_range(-12, 12), rng.randf_range(-8, 8))
		if rng.randf() < 0.04 * per: inp.e = not inp.e
		if rng.randf() < 0.008 * per: inp.q = rng.randf() < 0.3
		if rng.randf() < 0.008 * per: inp.z = rng.randf() < 0.3
		if rng.randf() < 0.02 * per: inp["spool"] = [float(rng.randi_range(-1, 1)), float(rng.randi_range(-1, 1)), 0.0]
		inp.c = rng.randf() < 0.02 * per
		if not "nofight" in OS.get_cmdline_user_args():
			if rng.randf() < 0.04 * per: inp["l"] = not inp.get("l", false)
			if rng.randf() < 0.04 * per: inp["r"] = not inp.get("r", false)
			inp["tip"] = int(rng.randf() < 0.01 * per)
		if "mouse" in OS.get_cmdline_user_args():
			# The same hands on the mouse instead.
			inp["L"] = inp.get("l", false)
			inp["R"] = inp.get("r", false)
			inp["wheel"] = inp.get("tip", 0)
			inp["moved"] = Vector2(hand.randf_range(-30, 30), hand.randf_range(-30, 30)) if hand.randf() < 0.3 else Vector2.ZERO
			inp["M"] = hand.randf() < 0.02 * per
			if hand.randf() < 0.03 * per: inp["guard"] = not inp.get("guard", false)
			inp.e = false
		if hand.randf() < 0.02 * per: m.one_hand = not m.one_hand
		m.bot = inp
		clipped = maxi(clipped, m.clips.size())
		await process_frame
		states[m.state] = states.get(m.state, 0) + 1
		if m.moves.mode != "":
			states["*" + m.moves.mode] = states.get("*" + m.moves.mode, 0) + 1
		var p: Vector2 = m.pos()
		if not p.is_finite() or absf(p.x) > 12.1 or absf(p.y) > 8.1:
			bad += 1
			if bad < 4: print("  out of the room at ", p, " state ", m.state)
		for c in [0, 1]:
			if c == 1 and not m.state in ["hooked", "lie", "home"]: continue
			var ch: int = m.loop_c if c == 1 else 0
			var s: float = m.sim.real_length(ch) - m.sim.get_length(ch)
			if s > worst[c]: worst[c] = s
			if s > 0.35:
				long[c] += 1
				if OS.get_cmdline_user_args().has("why"): print("    f%d %s len %.2f real %.2f me %s holds %s ends %s clips %d base %.1f T %.0f / %.0f" % [f, m.state, m.sim.get_length(ch), s + m.sim.get_length(ch), p.snapped(Vector2.ONE * 0.01), m.hooked, [inp.e, inp.q], m.clips.size(), m.sim.get_length(0), m.sim.tension_at(ch, false), m.sim.tension_at(0, true)])
				if long[c] % 20 == 1: print("  cable %d over by %.1f in %s at %s, f %d, len %.1f, q %s z %s" % [c, s, m.state, p, f, m.sim.get_length(ch), inp.q, inp.z])
		if m.moves.mode != "":
			var o: float = m.sim.real_length(m.loop_c) - m.loop_len
			if not is_finite(o) or o > 0.6:
				fight[1] += 1
				if fight[1] % 20 == 1: print("  his loop over by %.1f, %s %s, len %.1f, tip %s, hooks %d, at %s, f %d" % [o, m.moves.mode, m.moves.combo.move, m.loop_len, m.moves.TIPS[m.moves.tip], m.clips.size(), p, f])
			fight[0] = maxf(fight[0], o)
			if not m.clips.is_empty(): fight[2] += 1
			if m.moves.mode == was: still += 1
			else: still = 0
			was = m.moves.mode
			if still == 900 and was in ["shoot", "fly", "back"]: print("  STUCK in ", was, " at ", p, " f ", f, " len ", m.loop_len, " grip ", m.in_one_hand, " fit ", m.moves._fit)
		for k in m.clips:
			var o: float = m.sim.real_length(k.c) - m.sim.get_length(k.c)
			over = [maxf(over[0], o), over[1] + int(o > 0.35)]
		if p.x > 5.3: crossed += 1
		if OS.get_cmdline_user_args().has("trace") and m.state != "" and f < 130: print(f, " ", m.state, " len %.2f real %.2f head %s T %.0f %.0f" % [m.sim.get_length(m.loop_c), m.sim.real_length(m.loop_c), m._head, m.sim.tension_at(m.loop_c, false), m.sim.tension_at(m.loop_c, true)])
	print("seed %d: worst overstretch %.2f m / %.2f m, frames over 0.35 m: %s, out of room %d, across %d, most clipped %d, clips over %s, %s" % [rng.seed, worst[0], worst[1], long, bad, crossed, clipped, over, states])
	print("   fighting: over %.2f m, %d frames over 0.6, %d frames with a hook full, hits %d" % [fight[0], fight[1], fight[2], m.moves.hits])
	quit()
