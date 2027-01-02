extends "res://tests/fight.gd"
# Everything done with the mouse alone, as a player does it: L, R, the wheel and a spot on the floor.
#   godot --headless --path cablelab --fixed-fps 60 -s tests/mouse.gd
func hold(aim: Vector2, frames: int, l := false, r := false, wheel := 0, move := Vector2.ZERO) -> void:
	m.bot = {"move": move, "aim": aim, "q": false, "z": false, "L": l, "R": r, "wheel": wheel}
	for i in frames:
		await process_frame

func pick(what: String, aim: Vector2) -> void:
	while m.mouse.PICKS[m.mouse.pick] != what:
		await hold(aim, 3, false, false, 1)

func _play() -> void:
	m.label.visible = false
	var to: Vector2 = await face_up(4.2)
	tag = "ram"
	await pick("ram", to)
	var z: float = m.sim.body_pos(3).z
	await hold(to, 45, false, true)
	check("holding right aims and sends nothing", m.moves.mode == "shoot" and m.moves.hits == 0, m.moves.mode)
	await hold(to, 3, true, true)
	await hold(to, 30, false, true)
	check("left sends the ram", m.moves.hits == 1, "pushed %.2f m" % (m.sim.body_pos(3).z - z))
	await hold(to, 40, false, true)
	check("still held, he is ready again", m.moves.mode == "shoot", m.moves.mode)
	await hold(to, 80)
	check("let go, he puts it away", m.moves.mode == "", m.moves.mode)
	m._reset()
	tag = "magnet"
	to = await face_up(4.2)
	await pick("magnet", to)
	await hold(to, 4, false, true)
	await hold(to, 3, true, true)
	await hold(to, 60)
	check("a magnet stays on with nothing held", m.moves.mode == "stuck", m.moves.mode)
	await hold(to, 70, false, true)
	var far: float = m.pos().distance_to(Vector2(m.sim.body_pos(3).x, m.sim.body_pos(3).z))
	check("right winds it in", far < 2.2, "%.2f m away" % far)
	var hits: int = m.moves.hits
	await hold(to, 3, true)
	await hold(to, 60)
	check("left lets go and swings", m.moves.hits > hits, m.moves.mode)
	await hold(to, 120)
	m._reset()
	tag = "grab"
	to = await face_up(5.5)
	await pick("grab", to)
	await hold(to, 20, false, true)
	await hold(to, 3, true, true)
	var took := 0
	while took < 120:
		await hold(to, 1)
		took += 1
		if m.moves.mode == "back":
			break
	far = m.pos().distance_to(Vector2(m.sim.body_pos(3).x, m.sim.body_pos(3).z))
	check("one click of the grabber brings it to him", far < 1.9, "%.2f m away after %.2f s" % [far, took / 60.0])
	await hold(to, 120)
	m._reset()
	tag = "zip"
	await walk(Vector2(-1.0, 0.6))
	await pick("grab", m.posts[4].p)
	await hold(m.posts[4].p, 30, false, true)
	await hold(m.posts[4].p, 3, true, true)
	await hold(m.posts[4].p, 110)
	check("or him to a post, over the drop", m.pos().x > 5.0, str(m.pos()))
	m._reset()
	tag = "loop"
	await walk(Vector2(-4.4, -0.2))
	var post: Vector2 = m.posts[1].p
	await pick("loop", post)
	await hold(post, 40, false, true)
	check("holding right draws the loop back", m.state == "draw", m.state)
	await hold(post, 30)
	check("letting go puts it away", m.state == "", m.state)
	await hold(post, 40, false, true)
	await hold(post, 3, true, true)
	await hold(post, 80)
	check("left throws it", m.state == "hooked", m.state)
	await hold(post, 30, true)
	await hold(post, 60)
	check("left held hooks it to his belt", m.clips.size() == 1 and m.state == "", m.state)
	await hold(post, 40, false, true)
	await hold(post, 3, true, true)
	await hold(post, 20)
	check("thrown at what it holds, he takes it back", m.clips.is_empty() and m.state == "hooked", m.state)
	await hold(post, 4, true)
	await hold(post, 90)
	check("left tapped lets it go", m.state == "" and m.moves.mode == "", m.state)
	tag = ""
	print("fails ", fails)
	quit(mini(fails, 1))
