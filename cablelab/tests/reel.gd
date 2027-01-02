extends "res://tests/mouse.gd"
# The fighting moves for the camera, one shot each: -- shot=swing strip=/folder
# It holds still, then plays the move at half speed (every frame kept, 30 a second).
var shot_ := "swing"
var words: Label
var step_ := 2
var from := Vector3(-4.2, 2.4, 1.9)   # the camera, from where he starts: right, up, ahead
var at := Vector3(0, 0.7, 1.6)

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shot="): shot_ = a.substr(5)
	super()

func _process(_d: float) -> bool:
	if strip != "" and tag != "":
		if RenderingServer.render_loop_enabled:
			root.get_texture().get_image().save_jpg("%s/%s%04d.jpg" % [strip, tag, n], 0.93)
			n += 1
		_skip = (_skip + 1) % step_
		RenderingServer.render_loop_enabled = _skip == 0
	return false
var _skip := 0
var spot := Vector3.ZERO

func set_up(text: String) -> void:
	m.label.visible = false
	words = Label.new()
	words.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	words.offset_top = -96
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_theme_font_size_override("font_size", 40)
	words.add_theme_color_override("font_outline_color", Color.BLACK)
	words.add_theme_constant_override("outline_size", 9)
	words.text = text
	m.label.get_parent().add_child(words)
	if from == Vector3.ZERO:
		return
	m.screen.visible = false
	eye = Camera3D.new()
	eye.fov = 46
	root.add_child(eye)
	eye.make_current()
	eye.look_at_from_position(spot + from, spot + at)
	for l in [[Vector3(1.5, 1.5, 1.0), 2.4, Color(1.0, 0.93, 0.84)], [Vector3(-4.5, 1.0, -2.0), 1.6, Color(0.7, 0.82, 1.0)]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_energy = l[1]
		o.light_color = l[2]
		o.omni_range = 9.0
		eye.add_child(o)

# Lit for filming. A shot ending in _side is filmed from `off` beside him, without the pointer.
func stage(where: Vector3, off: Vector3, to: Vector3) -> void:
	spot = where
	from = off if shot_.ends_with("_side") else Vector3.ZERO
	at = to
	set_up("")
	words.add_theme_font_override("font", load("res://assets/fonts/chakra_petch_600.woff2"))
	m.keys_shown = false
	m.screen.plain = true
	for w in m.get_children():
		if w is WorldEnvironment:
			w.environment.ambient_light_energy = 0.95
	if from == Vector3.ZERO:
		m.cam.fov = 44.0 if shot_ == "launch" else 37.0
		for l in [[Vector3(-4, 1, -4), 2.6, Color(1.0, 0.93, 0.84)], [Vector3(4, 0, -5), 1.6, Color(0.7, 0.82, 1.0)]]:
			var o := OmniLight3D.new()
			o.position = l[0]; o.light_energy = l[1]; o.light_color = l[2]; o.omni_range = 14.0
			m.cam.add_child(o)

func say(t: String) -> void:
	words.text = t if from == Vector3.ZERO else ""

func roll(what: String, slow: bool) -> void:
	tag = what
	step_ = 1 if slow else 2

func _play() -> void:
	m.moves._ring.transparency = 1.0
	spot = Vector3(-0.3, 0, -1.8)
	match shot_:
		"swing":
			var to: Vector2 = await face_up(1.5)
			from = Vector3(-2.9, 1.7, 2.9); at = Vector3(0.1, 0.8, 0.8)
			set_up("The club: folded loop in his right fist, left hand holds the slack")
			roll("a", false)
			await act(to, 75)
			roll("a", true)
			for k in 3:
				await act(to, 5, true)
				await act(to, 30)
			await act(to, 50)
			roll("a", false)
			await act(to, 100)
		"long":
			var to: Vector2 = await face_up(3.0)
			from = Vector3(-2.9, 2.9, 4.6); at = Vector3(0.2, 0.5, 1.2)
			set_up("The long swing: the arm fires extra cable out")
			roll("a", false)
			await act(to, 60)
			await act(to, 64, true)
			roll("a", true)
			await act(to, 70)
			roll("a", false)
			await act(to, 60)
		"ram", "magnet", "charge":
			m.moves.tip = m.moves.TIPS.find(shot_)
			m.moves._fit = 1.0
			var to: Vector2 = await face_up(4.4)
			from = Vector3(-4.1, 2.2, 3.0); at = Vector3(0.2, 0.55, 2.1)
			set_up({"ram": "The rope gun: two strands twist into one and fly straight.", "magnet": "Magnet tip: sticks to steel and winds it in.",
				"charge": "Explosive tip: blows up where it lands."}[shot_])
			roll("a", false)
			await act(to, 75)
			roll("a", true)
			var hold := 100 if shot_ == "magnet" else 8
			await act(to, hold, false, true)
			await act(to, 20 if shot_ == "magnet" else 70)
			roll("a", false)
			await act(to, 50)
		"throw":
			await walk(Vector2(-4.4, 1.4))
			await walk(Vector2(-3.9, 3.2))
			spot = Vector3(-3.9, 0, 3.2)
			from = Vector3(0.4, 3.0, 5.4); at = Vector3(1.3, 0.3, 0.8)
			set_up("The throw: coil back, hips first, arm last")
			roll("a", false)
			await act(Vector2(-1.2, 4.6), 50)
			roll("a", true)
			await act(Vector2(-1.2, 4.6), 1)
			var i := idle(Vector2(-1.2, 4.6), Vector2.ZERO, true)
			await run(i, 50)
			await act(Vector2(-1.2, 4.6), 70)
			roll("a", false)
			await act(m.aim_at, 30)
			await clip_()
			await act(m.aim_at, 70)
		"shoot", "shoot_side":
			await walk(Vector2(-4.4, -2.8))
			var to := spot_of(4)
			await pick("ram", to)
			await hold(to, 90)
			stage(Vector3(-4.4, 0, -2.8), Vector3(4.3, 1.7, 0.2), Vector3(0.0, 0.7, -1.7))
			say("Press right, drag back")
			roll("a", false)
			await hold(to, 30)
			await sling(toward(spot_of(4)).rotated(0.05), 0.95, 80, 40, Vector2(1010, 470))
			say("Let go")
			roll("a", true)
			await hold(to, 50)
			roll("a", false)
			await hold(to, 50)
		"fling", "fling_side":
			await walk(Vector2(-4.4, -2.8))
			var to := spot_of(4)
			await pick("magnet", to)
			await hold(to, 90)
			stage(Vector3(-4.0, 0, -2.8), Vector3(2.4, 2.5, 1.9), Vector3(0.9, 0.5, -1.7))
			say("The magnet tip sticks")
			roll("a", false)
			await hold(to, 20)
			await sling(toward(spot_of(4)), 0.8, 50, 20, Vector2(1010, 470))
			roll("a", true)
			await hold(to, 24)
			roll("a", false)
			await hold(to, 56)
			say("Drag again, the way you want it to go")
			await sling(spot_of(5) - spot_of(4), 1.0, 70, 40, Vector2(900, 560))
			say("Let go")
			roll("a", true)
			await hold(to, 60)
			roll("a", false)
			await hold(to, 60)
		"launch", "launch_side":
			var far: Vector2 = m.posts[4].p
			await walk(Vector2(-0.6, 0.5))
			await pick("loop", far)
			await hold(far, 90)
			stage(Vector3(3.2, 0, 0.3), Vector3(-0.9, 2.5, 7.0), Vector3(-0.3, 0.75, -0.3))
			say("The loop: drag back, let go")
			roll("a", false)
			await hold(far, 20)
			await sling(toward(far), 0.9, 60, 30, Vector2(820, 560))
			roll("a", true)
			await hold(far, 40)
			roll("a", false)
			await hold(far, 50)
			say("On a post, pull again and he goes to it")
			await sling(toward(far), 1.0, 60, 40, Vector2(820, 560))
			roll("a", true)
			await hold(far, 70)
			roll("a", false)
			await hold(far, 60)
		"game":
			from = Vector3.ZERO
			set_up("From the game's own camera, full speed.")
			m.moves._ring.transparency = 0.0
			await walk(Vector2(-4.0, -3.6))
			var b: Vector3 = m.sim.body_pos(3)
			var to := Vector2(b.x, b.z)
			await act(to, 30)
			roll("a", false)
			await act(to, 30)
			m.moves.tip = 1
			await act(to, 75, false, true)
			await act(to, 30)
			for k in 3:
				b = m.sim.body_pos(3)
				to = Vector2(b.x, b.z)
				await act(to, 5, true)
				await act(to, 32)
			await act(to, 40)
			b = m.sim.body_pos(4)
			to = Vector2(b.x, b.z)
			m.moves.tip = 2
			await act(to, 8, false, true)
			await act(to, 110)
	print(shot_, " ", n, " frames, hits ", m.moves.hits, " at ", m.pos())
	quit()
