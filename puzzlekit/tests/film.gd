# Films the sandbox's pieces being used, as numbered frames (30 a second of game time).
#   xvfb-run -a godot --path <built folder> --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 \
#     -s <repo>/puzzlekit/tests/film.gd -- <frames folder> [every] [shot,shot]
# every: keep one frame in this many (2 for the film, 60 for stills to look over).
extends "pieces.gd"

var out := ""
var every := 2
var only: Array = []
var rolling := false
var n := 0
var saved := 0
var caption: Label
var notes: Array = []
var focus := Vector2.INF
var follow := false

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	if a.size() > 1:
		every = int(a[1])
	if a.size() > 2:
		only = a[2].split(",")
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	process_frame.connect(_tick)
	RenderingServer.frame_post_draw.connect(_keep)
	RenderingServer.frame_pre_draw.connect(_aim)
	change_scene_to_file("res://scenes/bench.tscn")
	await frames(10)
	g = current_scene
	var layer := CanvasLayer.new()
	layer.layer = 30
	root.add_child(layer)
	caption = Label.new()
	caption.add_theme_font_size_override("font_size", 52)
	caption.add_theme_color_override("font_outline_color", Color.BLACK)
	caption.add_theme_constant_override("outline_size", 12)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.anchor_right = 1.0
	caption.anchor_top = 1.0
	caption.anchor_bottom = 1.0
	caption.offset_top = -130
	layer.add_child(caption)
	for s: String in ["build", "button", "lever", "crank", "post", "cleat", "wire", "meter", "battery", "target", "ring", "ferry"]:
		if only.is_empty() or s in only:
			var from := saved
			await call("shot_" + s)
			rolling = false
			print("shot %s: frames %d to %d" % [s, from, saved])
	for line: String in notes:
		print(line)
	quit()

func _tick() -> void:
	n += 1
	RenderingServer.render_loop_enabled = rolling and n % every == 0

# A still camera on the whole of what is being shown, not one that follows the robot.
func _aim() -> void:
	if g and follow:
		focus = focus.lerp(g.player.pos2, 0.06)
	if g and focus != Vector2.INF and g.mode != "build":
		g.look = focus
		g.camera.position = Vector3(focus.x, 0, focus.y) + g._cam_offset()
		g.camera.h_offset = 0.0

func _keep() -> void:
	if rolling and RenderingServer.render_loop_enabled:
		root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [out, saved], 0.93)
		saved += 1

# A fresh room with the robot standing at from.
func stage(title: String, items: Array, from: Vector2, middle: Vector2, zoom := 1.15, cable := 60.0) -> void:
	rolling = false
	await room(items, cable)
	g.T.v.cam_zoom = zoom * 0.84
	for l: Label3D in g.puzzle.labels:
		l.pixel_size = 0.0065
	g.god = false
	focus = middle
	follow = false
	g.ui.keys.visible = false
	g.ui.play_button.visible = false
	await put(from)
	g.look = from
	g.hud.banner_time = 0.0
	caption.text = title
	await frames(40)
	rolling = true
	await frames(80)

# What should have happened, so a shot that missed is not sent.
func saw(what: String, ok: bool) -> void:
	notes.append(("ok    " if ok else "MISSED  ") + what)

func hold(seconds: float) -> void:
	want["move"] = Vector2.ZERO
	await frames(int(seconds * 60))

func shot_build() -> void:
	rolling = false
	focus = Vector2.INF
	want = {}
	g.load_layout({"name": "t", "goal": "", "cable": 50.0, "items": []})
	g._build()
	g.bot = _input_now
	caption.text = "Building: pick a piece, click to place it. Same colour = wired"
	await frames(40)
	rolling = true
	await frames(90)
	var steps := [["lever", -8, -3, 1], ["pit", -6, 2, 1], ["pit", -2, 2, 1], ["pit", 2, 2, 1], ["pit", 6, 2, 1], ["pit", 10, 2, 1], ["pit", 14, 2, 1], ["pit", -10, 2, 1], ["pit", -14, 2, 1], ["pit", -18, 2, 1], ["pit", 18, 2, 1],
		["bridge", -2, 2, 1], ["button", 4, 7, 2], ["door", 9, 8, 2], ["exit", 13, 9, 2]]
	for s: Array in steps:
		g.tool = s[0]
		g.colour = s[3]
		g.ui.refresh()
		g.place({"t": s[0], "x": float(s[1]), "y": float(s[2]), "c": s[3], "r": 0})
		await frames(16 if s[0] == "pit" else 55)
	await frames(90)
	saw("build: %d pieces placed" % g.layout.items.size(), g.layout.items.size() == steps.size())

func shot_button() -> void:
	await stage("Floor button: holds its door open while you stand on it", [it("button", -3, -3), it("door", 3, -3)], Vector2(-3, -7), Vector2(0, -4), 1.0)
	await walk(Vector2(-3, -3))
	await hold(2.0)
	saw("button opens the door", open())
	await walk(Vector2(-3, -6))
	await hold(2.0)

func shot_lever() -> void:
	var items: Array = [it("lever", -5, 2), it("bridge", -2, -2)]
	for x in [-18, -14, -10, -6, -2, 2, 6, 10, 14, 18]:
		items.append(it("pit", x, -2))
	await stage("Pull lever: throw the loop across the pit and reel it", items, Vector2(-5, -5), Vector2(-3.5, -1.5))
	await throw_at(Vector2(-5, 2), 100)
	saw("lever pulled", lit(0))
	g.hook.drop()
	await hold(1.5)
	await walk(Vector2(-2, -5))
	await walk(Vector2(-2, 2))
	saw("crossed the bridge", g.mode == "play" and g.player.pos2.y > 1.0)
	await hold(1.0)

func shot_crank() -> void:
	await stage("Spring crank: wind it, then beat the door before it shuts", [it("crank", -5, -2), it("door", 3, -2)], Vector2(-5, -7), Vector2(-1, -3), 1.1)
	await throw_at(Vector2(-5, -2), 110)
	saw("crank winds the door open", open())
	g.hook.drop()
	await hold(9.0)
	saw("door shuts again", g.puzzle.machines[0].k < 0.1)

func shot_post() -> void:
	await stage("Post: on while the cable is bent round it", [it("post", -2, -3), it("door", 6, -3)], Vector2(-5, -7), Vector2(0.5, -3))
	await walk(Vector2(-5, 0))
	await walk(Vector2(1, 0))
	await walk(Vector2(1.5, -4))
	await hold(2.0)
	saw("post opens the door", open())

func shot_cleat() -> void:
	await stage("Cleat: take the cable round it, then power it (G)", [it("cleat", -2, -3), it("door", 6, -3)], Vector2(-5, -5.5), Vector2(0.5, -3))
	for p: Vector2 in [Vector2(-5, -1), Vector2(0.5, -1), Vector2(0.5, -5), Vector2(-4, -5)]:
		await walk(p)
	await hold(0.5)
	g.cord.power()
	await hold(3.0)
	saw("cleat opens the door", open())

func shot_wire() -> void:
	await stage("Trip wire and live contact: lay the cable across, then power it", [it("wire", -3, -5), it("door", 4, -5), it("coil", -3, 0, 2), it("door", 4, 0, 2)], Vector2(-3, -8), Vector2(0, -3), 1.2)
	await walk(Vector2(-3, 3))
	await hold(1.5)
	saw("wire opens its door", open(0))
	g.cord.power()
	await hold(2.5)
	saw("contact opens its door", open(1))

func shot_meter() -> void:
	await stage("Long-cable meter: opens with 28 m of cable out", [it("post", -11, 0, 6), it("far", 3, 5), it("door", 8, 5)], Vector2(-6, -6), Vector2(-6, -6), 1.45)
	follow = true
	await walk(Vector2(-14, -4), 1500)
	await walk(Vector2(-14, 3))
	await walk(Vector2(-8, 3))
	await walk(Vector2(6, 2.5), 1500)
	await hold(2.5)
	saw("meter opens the door (%.0f m out)" % g.cord.used(), open())

func shot_battery() -> void:
	await stage("Battery: loop it and drag it onto the button", [it("battery", 1, -3), it("button", -3, -3), it("door", -3, 2)], Vector2(-7, -3), Vector2(-2.5, -1.5), 1.0)
	await throw_at(Vector2(1, -3), 300)
	await hold(1.5)
	saw("battery dropped in the button", g.puzzle.blocks[0].held)

func shot_target() -> void:
	await stage("Shot target: flips a reverse door shut, or anything else", [it("target", -3, -2), it("shutter", 3, -2)], Vector2(-3, -7), Vector2(0, -3.5), 1.1)
	want = {"aim": Vector2(0, 1), "fire": true, "peek": true}
	await frames(35)
	want = {}
	await hold(2.5)
	saw("target shuts the reverse door", g.puzzle.machines[0].k < 0.1)

func shot_ring() -> void:
	var items: Array = [it("ring", -2, 2)]
	for x in [-18, -14, -10, -6, -2, 2, 6, 10, 14, 18]:
		items.append(it("pit", x, -2))
	await stage("Hook ring: loop it and winch across", items, Vector2(-2, -5.5), Vector2(-2, -1.5), 1.1)
	await throw_at(Vector2(-2, 2), 220)
	await hold(1.5)
	saw("winched over the pit", g.player.pos2.y > -0.5 and g.mode == "play")

func shot_ferry() -> void:
	var items: Array = [it("ferry", -6.5, -2.5, 1, 0), it("button", -10, -8)]
	for x in [-10, -6, -2, 2, 6]:
		items.append(it("pit", x, -2))
	await stage("Ferry platform: carries you across while its switch is on", items, Vector2(-6.5, -5.5), Vector2(-4, -3.5))
	await walk(Vector2(-6.5, -2.5))
	# Switched on from here, as if someone else stood on the button.
	var k := 0
	while k < 200:
		g.puzzle.switches[0].p = g.player.pos2
		await process_frame
		k += 1
	g.puzzle.switches[0].p = Vector2(99, 99)
	await hold(1.5)
	saw("ferry carried the robot (x %.1f)" % g.player.pos2.x, g.player.pos2.x > -3.0 and g.mode == "play")
