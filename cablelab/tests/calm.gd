extends SceneTree
# How lively the cable is: speeds in each situation. godot --headless --path cablelab --fixed-fps 60 -s tests/calm.gd -- spikes
var fr := 0
var prev := {}
# How lively the cable is. For each scene: mean and worst point speed (m/s), how often the
# cable's sideways movement reverses, and how far up off the floor it hops.
var m
func _init():
	seed(1) # his idle glances are random: this makes every run the same
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	go.call_deferred()
func inp(mv, aim, e=false, q=false): return {"move":mv,"aim":aim,"e":e,"q":q,"z":false}
func meas(name_, c, i_, frames):
	m.bot = i_
	var sum := 0.0; var n := 0; var worst := 0.0; var hop := 0.0; var fast := 0
	var tail := 0.0; var tn := 0
	for f in frames:
		var a: PackedVector3Array = m.sim.points(c)
		await process_frame
		var b: PackedVector3Array = m.sim.points(c)
		var me_v: float = m._vel.length()
		fr += 1
		if OS.get_cmdline_user_args().has("spikes"):
			for ch in 2:
				if ch == 1 and m.state in ["", "draw"]: continue
				var A: PackedVector3Array = prev.get(ch, PackedVector3Array()); var B: PackedVector3Array = m.sim.points(ch)
				var w := 0.0; var wi := 0
				for k in range(1, mini(A.size(), B.size())):
					var v: float = A[A.size()-k].distance_to(B[B.size()-k]) * 60.0
					if v > w: w = v; wi = k
				if w > 9.0: print("   f%d %s ch%d k%d v%.0f at %s me %s len %.2f real %.2f far %.1f st %s T %.0f" % [fr, name_, ch, wi, w, B[B.size()-wi].snapped(Vector3.ONE*.01), m.pos().snapped(Vector2.ONE*.01), m.sim.get_length(ch), m.sim.real_length(ch), Vector2(m.arm.base.x,m.arm.base.z).distance_to(m.pos()), m.state, m.sim.tension_at(ch, true)])
		for ch in 2: prev[ch] = m.sim.points(ch)
		for k in range(8, mini(a.size(), b.size()) - 4):
			var i := k if c == 1 else -1 - k
			var v: float = a[i].distance_to(b[i]) * 60.0
			sum += v; n += 1
			worst = maxf(worst, v)
			if v > me_v + 1.5: fast += 1
			if f > frames - 20: tail += v; tn += 1
			if c == 0 and k > 14: hop = maxf(hop, b[i].y)
	print("%-28s mean %.2f  worst %.1f  faster than him+1.5: %.1f%%  last third s %.2f  top %.2f" % [name_, sum / maxi(n,1), worst, 100.0 * fast / maxi(n,1), tail / maxi(tn,1), hop])
func go():
	await meas("stand", 0, inp(Vector2.ZERO, Vector2(0,0)), 60)
	await meas("walk right", 0, inp(Vector2(1,0), Vector2(5,0)), 120)
	await meas("stop", 0, inp(Vector2.ZERO, Vector2(5,0)), 90)
	await meas("walk down", 0, inp(Vector2(0,1), Vector2(-2,8)), 40)
	await meas("walk back", 0, inp(Vector2(-1,0), Vector2(-9,0)), 70)
	await meas("stop", 0, inp(Vector2.ZERO, Vector2(-9,0)), 90)
	await meas("turn on the spot", 0, inp(Vector2.ZERO, Vector2(9,0)), 60)
	m._reset()
	for q in [Vector2(-4.2,1.4), Vector2(-3.9,3.4)]:
		while m.pos().distance_to(q) > .15:
			var d = (q - m.pos()).normalized()
			m.bot = inp(d, q + d)
			await process_frame
	await meas("settle", 0, inp(Vector2.ZERO, Vector2(-1.2,4.6)), 60)
	await meas("draw", 0, inp(Vector2.ZERO, Vector2(-1.2,4.6), true), 25)
	m.bot = inp(Vector2.ZERO, Vector2(-1.2,4.6))
	await process_frame
	await meas("loop in flight", m.loop_c, inp(Vector2.ZERO, Vector2(-1.2,4.6)), 16)
	await meas("loop just caught", m.loop_c, inp(Vector2.ZERO, Vector2(-1.2,4.6)), 30)
	await meas("loop holding", m.loop_c, inp(Vector2.ZERO, Vector2(-1.2,4.6)), 60)
	await meas("loop winching", m.loop_c, inp(Vector2.ZERO, Vector2(-1.2,4.6), true), 45)
	await meas("main while winching", 0, inp(Vector2.ZERO, Vector2(-1.2,4.6)), 30)
	await meas("dragging, main", 0, inp(Vector2(-.6,-.8), Vector2(-9,0)), 50)
	await meas("dragging, loop", m.loop_c, inp(Vector2(-1,0), Vector2(-9,0)), 50)
	print("violent: ", m.sim.real_length(0) - m.sim.get_length(0))
	quit()
