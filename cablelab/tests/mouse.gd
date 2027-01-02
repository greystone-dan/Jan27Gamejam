extends "res://tests/fight.gd"
# Everything done with the mouse alone, as a player does it: L, R, the wheel and where he looks.
#   godot --headless --path cablelab --fixed-fps 60 -s tests/mouse.gd
func hold(aim: Vector2, frames: int, l := false, r := false, wheel := 0, move := Vector2.ZERO) -> void:
	m.bot = {"move": move, "aim": aim, "q": false, "z": false, "L": l, "R": r, "wheel": wheel}
	for i in frames:
		await process_frame

func pick(what: String, aim: Vector2) -> void:
	var side := Vector2.UP.rotated(m.mouse.PICKS.find(what) * PI / 2.0)
	for i in 6:
		m.bot = {"move": Vector2.ZERO, "aim": aim, "q": false, "z": false, "L": false, "R": false, "M": i < 5, "moved": side * 14.0, "wheel": 0}
		await process_frame

# Look, hold right, pull the mouse back until it is drawn this far, and let go. `drag` points away from what he sends it
# at, as a slingshot is drawn. Caught things are flung along `drag`.
func sling(drag: Vector2, pull := 1.0, over := 0, rest := 0, _px := Vector2.ZERO) -> void:
	var it: Dictionary = m.caught()
	var look: Vector2 = m.pos() - drag
	if it.has("i"):
		look = spot_of(m.crates[it.i].body) + drag.normalized() * 3.0
	m.bot = {"move": Vector2.ZERO, "aim": look, "q": false, "z": false, "L": false, "R": true, "wheel": 0}
	for i in 90:
		m.bot["moved"] = Vector2(0, clampf((pull - m.mouse._pressed) * m.mouse.DRAW, -14.0, 14.0))
		await process_frame
		if i >= 1 and m.mouse.pull >= pull * 0.97 and i >= (over + rest if pull >= 0.8 else 0):
			break
	m.bot = m.bot.duplicate()
	m.bot.R = false
	m.bot.moved = Vector2.ZERO
	await process_frame

func toward(p: Vector2) -> Vector2:
	return m.pos() - p

func spot_of(b: int) -> Vector2:
	var p: Vector3 = m.sim.body_pos(b)
	return Vector2(p.x, p.z)

func _play() -> void:
	m.label.visible = false
	var to: Vector2 = await face_up(4.2)
	tag = "ram"
	await pick("ram", to)
	for pull in [0.1, 1.0]:
		var z: float = spot_of(3).y
		var hits: int = m.moves.hits
		await sling(toward(spot_of(3)).rotated(0.08), pull)
		await hold(to, 60)
		check("pulled back %.1f and let go, the ram hits" % pull, m.moves.hits == hits + 1, "pushed %.2f m" % (spot_of(3).y - z))
	await hold(to, 60)
	check("he puts it away", m.moves.mode == "", m.moves.mode)
	var shots: int = m.moves.hits
	await hold(to, 20, false, true)
	await hold(to, 4, true, true)
	await hold(to, 20, false, true)
	await hold(to, 60)
	check("left while aiming sends nothing", m.moves.hits == shots and m.moves.mode == "", m.moves.mode)
	m._reset()
	tag = "magnet"
	to = await face_up(4.2)
	await pick("magnet", to)
	await hold(to, 3, false, true)
	await hold(to, 70)
	check("a tap shoots at the pointer, and a magnet stays on", m.moves.mode == "stuck", m.moves.mode)
	var was := spot_of(3)
	await sling(Vector2(-1, 0.6))
	await hold(to, 50)
	check("dragged aside, it is flung aside", spot_of(3).distance_to(was) > 2.5, str(spot_of(3) - was))
	await sling(m.pos() - spot_of(3))
	await hold(to, 50)
	var far: float = m.pos().distance_to(spot_of(3))
	check("dragged toward him, it comes to him", far < 2.0, "%.2f m away" % far)
	var hits: int = m.moves.hits
	await hold(spot_of(3), 3, true)
	await hold(spot_of(3), 60)
	check("left lets go and swings", m.moves.hits > hits, m.moves.mode)
	await hold(to, 120)
	m._reset()
	tag = "wind"
	to = await face_up(4.2)
	await pick("magnet", to)
	await hold(to, 3, false, true)
	await hold(to, 60)
	for i in 9:
		await hold(to, 10, false, false, 1)
	far = m.pos().distance_to(spot_of(3))
	check("rolling the wheel down winds it in", far < 2.4, "%.2f m away" % far)
	m._reset()
	tag = "zip"
	await walk(Vector2(-0.6, 0.5))
	await pick("loop", m.posts[4].p)
	await hold(m.posts[4].p, 40)
	await sling(toward(m.posts[4].p), 0.9)
	await hold(m.posts[4].p, 70)
	check("the loop catches the far post", m.state == "hooked", m.state)
	await sling(toward(m.posts[4].p))
	await hold(m.posts[4].p, 70)
	check("and a pull sends him to it, over the drop", m.pos().x > 5.0 and m.state != "hooked", str(m.pos()))
	m._reset()
	tag = "loop"
	await walk(Vector2(-4.4, -0.2))
	var post: Vector2 = m.posts[1].p
	await hold(post, 40, false, true)
	check("holding right draws the loop back", m.state == "draw", m.state)
	await hold(post, 4, true, true)
	await hold(post, 40)
	check("left puts it away", m.state == "", m.state)
	await sling(toward(post), 0.9)
	await hold(post, 80)
	check("let go, it is thrown", m.state == "hooked", m.state)
	await hold(post, 30, true)
	await hold(post, 60)
	check("left held hooks it to his belt", m.clips.size() == 1 and m.state == "", m.state)
	await hold(post, 30, false, true)
	await hold(post, 30)
	check("thrown at what it holds, he takes it back", m.clips.is_empty() and m.state == "hooked", m.state)
	await hold(post, 4, true)
	await hold(post, 90)
	check("left tapped lets it go", m.state == "" and m.moves.mode == "", m.state)
	m._reset()
	tag = "crate"
	await walk(Vector2(-3.9, 3.2))
	await sling(toward(spot_of(1)), 0.35)
	await hold(spot_of(1), 80)
	check("the loop catches a crate", m.state == "hooked", m.state)
	was = spot_of(1)
	await sling(Vector2(0.3, -1))
	await hold(was, 50)
	check("and flings it", spot_of(1).distance_to(was) > 1.0, str(spot_of(1) - was))
	m._reset()
	tag = "roll"
	to = await face_up(4.2)
	for w in [-1, 1]:
		var had: float = m.moves.club
		for i in 5:
			await hold(to, 10, false, false, w)
		var has: float = m.moves.club
		check("rolled %s, the loop in his hand gets %s" % [["up", "longer"], ["down", "shorter"]][int(w > 0)], (has - had) * -w > 0.3, "%.2f to %.2f" % [had, has])
	tag = ""
	print("fails ", fails)
	quit(mini(fails, 1))
