# Films the moves as numbered frames (30 a second of game time), each with a caption.
#   xvfb-run -a godot --path <built> --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 \
#     --resolution 1280x720 -s <repo>/riglab/tests/film.gd -- <frames folder> [every] [shot,shot]
extends "base.gd"

var out := ""
var every := 2
var only: Array = []
var rolling := false
var n := 0
var saved := 0
var caption: Label

func run() -> void:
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
	var layer := CanvasLayer.new()
	layer.layer = 30
	root.add_child(layer)
	caption = Label.new()
	caption.add_theme_font_size_override("font_size", 50)
	caption.add_theme_color_override("font_outline_color", Color.BLACK)
	caption.add_theme_constant_override("outline_size", 12)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.anchor_right = 1.0
	caption.offset_top = 790
	layer.add_child(caption)
	for s: String in ["post", "robots", "crate", "hook", "magnet", "weight", "trip"]:
		if only.is_empty() or s in only:
			var from := saved
			await call("shot_" + s)
			await frames(60)
			rolling = false
			print("shot %s: frames %d to %d" % [s, from, saved])

func _tick() -> void:
	n += 1
	RenderingServer.render_loop_enabled = rolling and n % every == 0
	if g and g.hud:
		g.hud.banner_time = 0.0

func _keep() -> void:
	if rolling and RenderingServer.render_loop_enabled:
		root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [out, saved], 0.92)
		saved += 1

func stage(title: String, at: Vector2) -> void:
	rolling = false
	await clean(at)
	g.T.v.cam_zoom = 0.7
	caption.text = title
	await frames(40)
	rolling = true
	await frames(60)

func say(text: String) -> void:
	caption.text = text

func still_foe(type: String, at: Vector2) -> Node:
	g.still = false
	var e := foe(type, at)
	g.still = true
	return e

func shot_post() -> void:
	await stage("Throw the loop round a post", Vector2(-2, 2))
	await throw_at(Vector2(-6, 2))
	say("Right click: clip it to your hip. Your hands are free")
	g.rig.carabiner()
	await frames(80)
	want = {"move": Vector2(0.5, 1).normalized()}
	await frames(70)
	want = {"move": Vector2(1, -0.6).normalized()}
	await frames(70)
	say("Hold Q: reel yourself in")
	want = {}
	g.fake_reel = true
	await frames(80)
	g.fake_reel = false

func shot_robots() -> void:
	await stage("Loop one robot", Vector2(0, 2))
	var a := still_foe("scrapper", Vector2(-4.5, 0))
	var b := still_foe("scrapper", Vector2(4.5, 0))
	await frames(30)
	await throw_at(a.pos2)
	say("Clip it to your hip")
	g.rig.carabiner()
	await frames(70)
	say("Loop the second one and clip that too")
	await throw_at(b.pos2)
	await frames(20)
	g.rig.carabiner()
	await frames(80)
	say("Hold Q: slam them together")
	g.fake_reel = true
	await frames(100)
	g.fake_reel = false
	g.still = false

func shot_crate() -> void:
	await stage("Loop a crate and clip it", Vector2(0, 2))
	g.still = true
	var a := foe("loader", Vector2(5, -2))
	var crate: RigidBody3D = g.props.add("crate", Vector3(-4.5, 0.3, 0))
	await frames(40)
	await throw_at(Vector2(-4.5, 0))
	g.rig.carabiner()
	await frames(70)
	say("Loop a robot, hold E: the crate is hauled into it")
	await throw_at(a.pos2)
	await frames(40)
	await hold(1.6)
	g.still = false

func shot_hook() -> void:
	await stage("Crane hook: catch a big robot and wind", Vector2(0, 3))
	g.rig.select(1)
	g.still = true
	var a := foe("loader", Vector2(0, -2.5))
	await frames(50)
	await throw_at(a.pos2)
	await frames(30)
	await hold(0.6)
	await frames(90)
	g.still = false

func shot_magnet() -> void:
	await stage("Lifting magnet: throw it into scrap", Vector2(0, 3))
	g.rig.select(2)
	for i in 3:
		g.props.add("drum", Vector3(-4.0 + i * 0.8, 0.5, -0.5 - i * 0.2))
	g.still = true
	var a := foe("scrapper", Vector2(4, -1))
	await frames(60)
	await throw_at(Vector2(-3.2, -0.7))
	await frames(40)
	want = {"aim": Vector2(1, 0)}
	await frames(50)
	say("Aim and press E: fling the lot")
	want = {"aim": (a.pos2 - g.player.pos2).normalized()}
	await frames(30)
	want.throw = true
	await frames(5)
	want.throw = false
	await frames(90)
	g.still = false

func shot_weight() -> void:
	await stage("Drop weight: a throw slams the floor", Vector2(0, 3))
	g.rig.select(3)
	g.still = true
	var a := foe("scrapper", Vector2(-1, -1.5))
	var b := foe("scrapper", Vector2(0.6, -2))
	await frames(40)
	await throw_at(Vector2(-0.2, -1.8))
	await frames(100)
	say("And the club swings heavier with it on")
	var c := foe("loader", Vector2(g.player.pos2.x, g.player.pos2.y - 1.8))
	want = {"aim": Vector2(0, -1)}
	for i in 3:
		tap.whip = true
		await frames(50)
	g.still = false

func shot_trip() -> void:
	await stage("A clipped line trips whatever it sweeps", Vector2(-1, 2))
	await throw_at(Vector2(-6, 2))
	g.rig.carabiner()
	g.still = true
	var a := foe("scrapper", Vector2(-3.2, 3.8))
	var b := foe("scrapper", Vector2(-2.4, 5.0))
	await frames(50)
	a.cooldown = 100.0
	b.cooldown = 100.0
	want = {"move": Vector2(0.15, 1).normalized(), "aim": Vector2(0, 1)}
	await frames(100)
	want = {}
	await frames(40)
	g.still = false
