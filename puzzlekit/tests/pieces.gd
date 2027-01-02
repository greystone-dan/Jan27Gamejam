# Plays every piece in the built sandbox through the game's own input, and says what failed.
#   godot --headless --path <built folder> --fixed-fps 60 -s <repo>/puzzlekit/tests/pieces.gd
extends SceneTree

var g: Node
var want := {}
var fails := 0

func _initialize() -> void:
	_run()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1

func _input_now() -> Dictionary:
	var d := {"lean": 0.0, "crouch": false, "move": Vector2.ZERO, "aim": Vector2(0, -1), "fire": false, "peek": false, "cover": false, "jump": false, "low": false, "dash": false, "reload": false, "swap": false, "launch": false, "whip": false, "drag": Vector2.ZERO, "block": false, "whip_held": false, "reel": false, "brace": false, "throw": false, "pull": Vector2.ZERO, "far": 5.0, "drop": false, "flick": Vector2.ZERO}
	d.merge(want, true)
	return d

func frames(n: int) -> void:
	for i in n:
		await process_frame

func room(items: Array, cable := 60.0) -> void:
	want = {}
	g.layout = {"name": "t", "goal": "", "cable": cable, "items": items}
	g._changed()
	g._play()
	g.god = true
	g.bot = _input_now
	await frames(20)

func it(t: String, x: float, y: float, c := 1, r := 0) -> Dictionary:
	return {"t": t, "x": x, "y": y, "c": c, "r": r}

func put(at: Vector2) -> void:
	g.player.pos2 = at
	g.cord.reset(at)
	await frames(20)

func walk(to: Vector2, most := 900) -> bool:
	for i in most:
		var way: Vector2 = to - g.player.pos2
		if way.length() < 0.3:
			break
		want["move"] = way.normalized()
		await process_frame
	want["move"] = Vector2.ZERO
	await frames(20)
	return g.player.pos2.distance_to(to) < 0.8

# Hold the throw, point at a spot, let go, then hold to wind for a while.
func throw_at(at: Vector2, wind := 150) -> void:
	var way: Vector2 = at - g.player.pos2
	want = {"throw": true, "pull": way, "aim": way.normalized(), "far": way.length()}
	await frames(30)
	want["throw"] = false
	await frames(90)
	if wind > 0:
		want["throw"] = true
		await frames(wind)
		want["throw"] = false
	await frames(30)

func lit(i: int) -> bool:
	var s: Dictionary = g.puzzle.switches[i]
	return s.of.live if s.has("of") else s.live

func open(i := 0) -> bool:
	return g.puzzle.machines[i].k > 0.9

func _run() -> void:
	change_scene_to_file("res://scenes/bench.tscn")
	await frames(10)
	g = current_scene
	var keep: Dictionary = g.layout.duplicate(true)

	await room([it("button", 0, 0), it("door", 6, 0), it("fence", -6, 0, 2), it("button", -6, 4, 2)])
	check("door starts shut", not open())
	await put(Vector2(0, 0))
	await frames(60)
	check("button opens door", open())
	await put(Vector2(0, 3))
	await frames(90)
	check("door shuts when you step off", g.puzzle.machines[0].k < 0.1)

	await room([it("load", 0, 2), it("door", 6, 0)])
	await put(Vector2(0, 7))
	var robot: Node = g._spawn("scrapper", Vector2(0, 2))
	await throw_at(Vector2(0, 2), 0)
	robot.pos2 = Vector2(0, 2)
	want = {"throw": true, "aim": Vector2(0, -1), "pull": Vector2(0, -5)}
	await frames(25)
	want = {}
	await frames(60)
	check("a hanging block comes down and crushes the robot under it", not is_instance_valid(robot) or robot.dead)
	g._play()
	await frames(20)
	check("starting again hangs the block back up", g.hook._loads.hung.size() == 1)

	await room([it("lever", 0, 2), it("door", 6, 0), it("latch", -6, 0)])
	await put(Vector2(0, 6))
	await throw_at(Vector2(0, 2), 0)
	check("loop pulls the lever on", lit(0))
	await frames(60)
	check("lever door stays open", open(0) and open(1))
	g.hook.drop()
	await frames(60)
	await throw_at(Vector2(0, 2), 0)
	check("second pull turns the lever off", not lit(0))
	await frames(60)
	check("shortcut door stays open", open(1) and not open(0))

	await room([it("crank", 0, 2), it("door", 6, 0)])
	await put(Vector2(0, 6))
	await throw_at(Vector2(0, 2), 0)
	await frames(60)
	check("loop winds the crank", open())
	g.hook.drop()
	await frames(9 * 60)
	check("crank runs down and the door shuts", g.puzzle.machines[0].k < 0.1)

	await room([it("target", 0, -2), it("shutter", 6, 0)])
	check("reverse door starts open", open())
	await put(Vector2(0, 3))
	want = {"aim": Vector2(0, -1), "fire": true, "peek": true}
	await frames(40)
	want = {}
	await frames(60)
	check("shot flips the target", lit(0))
	check("reverse door shuts", g.puzzle.machines[0].k < 0.1)

	await room([it("post", 0, 0), it("door", 8, 0)])
	await put(Vector2(-3, -2))
	await walk(Vector2(-3, 2))
	await walk(Vector2(3, 2))
	await walk(Vector2(3, -1))
	await frames(60)
	check("post goes live when the cable bends round it", lit(0))

	await room([it("wire", 0, 0), it("door", 8, 0), it("coil", 0, 5, 2), it("door", -8, 0, 2)])
	await put(Vector2(0, -3))
	await walk(Vector2(0, 7))
	await frames(40)
	check("trip wire sees the cable", lit(0))
	await frames(20)
	check("cable laid on the contact opens its door", g.puzzle.on_colour.get(2, false))

	await room([it("far", 10, 0), it("near", -10, 0, 2), it("door", 5, 5), it("door", -5, 5, 2)])
	check("short meter on at the start", g.puzzle.on_colour.get(2, false))
	await put(Vector2(-2, -11))
	await walk(Vector2(17, 12), 1500)
	await frames(40)
	check("long meter on with lots out", g.puzzle.on_colour.get(1, false))
	check("short meter off with lots out", not g.puzzle.on_colour.get(2, false))

	await room([it("pit", -2, 2), it("pit", 2, 2), it("bridge", 0, 2), it("button", -8, -4)])
	await put(Vector2(0, -2))
	g.puzzle.switches[0].p = g.player.pos2
	await frames(100)
	check("bridge comes out", not g.level.gap_at(Vector2(0, 2)))
	g.puzzle.switches[0].p = Vector2(0, -2)
	await walk(Vector2(0, 2))
	check("you can stand on the bridge", g.mode == "play")

	await room([it("pit", -2, 2), it("bridge", -2, 2, 2)])
	await put(Vector2(-2, -1))
	await walk(Vector2(-2, 3), 200)
	check("walking into a pit hauls you home", g.mode == "dead" or g.player.pos2.y < 0.0)

	await room([it("pit", -2, 6), it("pit", 2, 6), it("pit", 6, 6), it("ferry", -2.5, 2.5, 1, 0), it("button", -8, -4)])
	await put(Vector2(-2.5, 2.5))
	g.puzzle.switches[0].p = Vector2(-2.5, 2.5)
	for i in 120:
		g.puzzle.switches[0].p = g.player.pos2
		await process_frame
	check("ferry carries you (%.1f)" % g.player.pos2.x, g.player.pos2.x > -1.0 and g.mode == "play")

	await room([it("fence", 0, 0)])
	await put(Vector2(0, -3))
	await walk(Vector2(0, 3), 200)
	check("fence hauls you home", g.mode == "dead" or g.player.pos2.y < 0.0)

	await room([it("exit", 0, 0)])
	await put(Vector2(0, -3))
	await walk(Vector2(0, 0))
	await frames(60)
	check("exit lift solves the puzzle", g.puzzle.solved > 0.0)

	await room([it("battery", 0, 0), it("button", 0, -4), it("door", 8, 0)])
	await put(Vector2(0, -7))
	await throw_at(Vector2(0, 0), 300)
	check("battery is dragged onto the button (%s)" % g.puzzle.blocks[0].p, g.puzzle.on_colour.get(1, false))

	await room([it("ring", 0, 0), it("pit", -2, 2), it("pit", 2, 2)])
	await put(Vector2(0, 5.5))
	await throw_at(Vector2(0, 0), 240)
	check("ring winches you over a pit (%s)" % g.player.pos2, g.player.pos2.y < 2.0 and g.mode == "play")

	await room([it("reel", 0, 0), it("socket", 5, 0)], 30.0)
	var before: float = g.cord.longest()
	await put(Vector2(0, -2))
	await walk(Vector2(0, 0))
	check("reel adds cable", g.cord.longest() > before + 7.0)
	await walk(Vector2(5, 1.2))
	g.use_line()
	await frames(10)
	check("socket restarts the cable", g.cord.socket == Vector2(5, 0))

	await room([it("cleat", 0, 0), it("door", 8, 0)])
	await put(Vector2(-3, -1))
	await walk(Vector2(-3, 1.5))
	await walk(Vector2(2, 1.5))
	await walk(Vector2(2, -2))
	await walk(Vector2(-2, -2))
	g.cord.power()
	await frames(150)
	check("cleat made fast and powered opens its door", open())

	g.bot = Callable()
	g.layout = keep
	g._changed()
	for of: Dictionary in g.P.examples():
		g.load_layout(of)
		await frames(30)
		var bad := 0
		for i in g.layout.items.size():
			var a: Dictionary = g.layout.items[i]
			for j in range(i + 1, g.layout.items.size()):
				var b: Dictionary = g.layout.items[j]
				if not (a.t == "wall" and b.t == "wall") and not a.t in ["pit", "bridge", "ferry"] and not b.t in ["pit", "bridge", "ferry"] and g.P.rect(a).grow(-0.05).intersects(g.P.rect(b)):
					bad += 1
					print("      overlap ", a, b)
			if g.P.rect(a).intersects(g.P.BASE_KEEP):
				bad += 1
				print("      on the winch ", a)
		var has := {}
		for d: Dictionary in g.layout.items:
			if g.P.KINDS[d.t][0] == 0:
				has[d.c] = has.get(d.c, 0) + 1
		for d: Dictionary in g.layout.items:
			if g.P.KINDS[d.t][0] == 1 and d.t != "exit" and not has.has(d.c):
				bad += 1
				print("      nothing switches ", d)
		if of.name == "Sampler" and has.values().any(func(n: int) -> bool: return n > 1):
			bad += 1
			print("      the sampler should show one switch per colour ", has)
		check("'%s' loads with nothing overlapping" % of.name, bad == 0 and g.layout.items.size() == of.items.size())
	g.load_layout(keep)
	print("FAILED %d" % fails if fails else "ALL PASS")
	quit(1 if fails else 0)
