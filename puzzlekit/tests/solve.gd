# Walks each ready-made puzzle from start to exit, the way a player would.
extends "pieces.gd"

func start(i: int) -> void:
	want = {}
	g.load_layout(g.P.examples()[i])
	g._play()
	g.god = true
	g.bot = _input_now
	await frames(40)

func go(points: Array) -> bool:
	for p: Vector2 in points:
		if not await walk(p, 1500):
			print("      stuck at %s going to %s, cable %.0f of %.0f" % [g.player.pos2, p, g.cord.used(), g.cord.longest()])
			return false
	return true

func loop_off() -> void:
	want = {}
	g.hook.drop()
	await frames(60)

func done(what: String) -> void:
	await frames(60)
	check("%s: solved (at %s, cable %.0f of %.0f)" % [what, g.player.pos2, g.cord.used(), g.cord.longest()], g.puzzle.solved > 0.0)

func _run() -> void:
	change_scene_to_file("res://scenes/bench.tscn")
	await frames(10)
	g = current_scene

	await start(1)
	g.clear_all()
	check("bridge: walk to the edge", await go([Vector2(-8, -5)]))
	await throw_at(Vector2(-8, 2.5))
	check("bridge: lever on across the pit", lit(0))
	await loop_off()
	check("bridge: cross it", await go([Vector2(-2, -5), Vector2(-2, 1.5)]))
	# Round the cleat, south side first.
	check("bridge: round the cleat", await go([Vector2(13, 1), Vector2(13.5, 3.6), Vector2(17, 3.6), Vector2(17, 0.8), Vector2(12.5, 0.8)]))
	g.cord.power()
	await frames(180)
	check("bridge: shortcut door opens", open(1))
	check("bridge: to the lift", await go([Vector2(10, 2.5), Vector2(10, 9)]))
	await done("Lever bridge")

	await start(2)
	check("long: battery side needs the door", not open(0))
	check("long: wind round the west post", await go([Vector2(-8, -9), Vector2(-13.5, -6), Vector2(-11, -4), Vector2(2, -3), Vector2(9, -1), Vector2(10, 0.5)]))
	await frames(60)
	check("long: door opens with %.0f m out" % g.cord.used(), open(0))
	check("long: through, west of the battery and button", await go([Vector2(10, 6), Vector2(-7, 7), Vector2(-7, 9)]))
	await throw_at(Vector2(1, 9), 300)
	check("long: battery on the button (battery %s, robot %s, %.0f of %.0f)" % [g.puzzle.blocks[0].p, g.player.pos2, g.cord.used(), g.cord.longest()], g.puzzle.on_colour.get(2, false))
	await loop_off()
	check("long: to the lift", await go([Vector2(-6, 7), Vector2(10, 7), Vector2(10, 9)]))
	await done("Long way round")

	await start(3)
	check("relay: stand by the crank", await go([Vector2(-5, -10)]))
	await throw_at(Vector2(-5, -7))
	await loop_off()
	check("relay: through before it shuts", await go([Vector2(-11, -5.5), Vector2(-11, -1.2)]))
	g.use_line()
	await frames(10)
	check("relay: plugged in", g.cord.socket == Vector2(-11, 0))
	check("relay: fetch the reel", await go([Vector2(-16, 1)]))
	check("relay: to the target", await go([Vector2(-8, 2), Vector2(2, 3.5)]))
	want = {"aim": Vector2(0, -1), "fire": true, "peek": true}
	await frames(30)
	want = {}
	await frames(30)
	check("relay: fence off", g.puzzle.on_colour.get(2, false))
	check("relay: lay the cable on the contact", await go([Vector2(3.5, 1.5), Vector2(6.8, 1.5)]))
	g.cord.power()
	await frames(20)
	check("relay: last door opens", g.puzzle.on_colour.get(3, false))
	check("relay: to the lift", await go([Vector2(10, 1), Vector2(10, 5), Vector2(10, 10)]))
	await done("Relay")
	print("FAILED %d" % fails if fails else "ALL PASS")
	quit(1 if fails else 0)
