extends "res://tests/run.gd"
# One continuous take of clipping and the spools, for the film writer on the PC:
#   branch.ps1 -Folder cablelab -Script res://tests/take.gd -Name clips -Set "FPS=60" -Fps 60
# With a display in the cloud, SHEET=folder saves a small picture every half second instead.
var words: Label
var n := 0
var sheet := OS.get_environment("SHEET")

func _init() -> void:
	super()
	if OS.get_environment("FPS") != "":
		fps = int(OS.get_environment("FPS"))
	RenderingServer.render_loop_enabled = sheet == ""

func _process(_d: float) -> bool:
	if sheet != "":
		if RenderingServer.render_loop_enabled:
			var i := root.get_texture().get_image()
			i.resize(426, 240)
			i.save_jpg("%s/t%03d.jpg" % [sheet, n / (fps / 2)])
		n += 1
		RenderingServer.render_loop_enabled = n % (fps / 2) == 0
	return false

func say(what: String) -> void:
	words.text = what
	print("%s at %s, clips %d, hand %s" % [what, m.pos().snapped(Vector2.ONE * 0.1), m.clips.size(), m.state])

func spool(which: int, way: float, frames: int) -> void:
	var i := idle(m.aim_at)
	i["spool"] = [0.0, 0.0, 0.0]
	i.spool[which] = way
	await run(i, frames)

func _play() -> void:
	m.label.visible = false
	words = Label.new()
	words.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	words.position.y -= 64
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_theme_font_size_override("font_size", 26)
	words.add_theme_color_override("font_outline_color", Color.BLACK)
	words.add_theme_constant_override("outline_size", 6)
	m.label.get_parent().add_child(words)
	await run(idle(Vector2(-4, 0)), 70)
	await walk(Vector2(-4.4, 1.4))
	await walk(Vector2(-3.9, 3.2))
	say("Throw a loop round the crate")
	await catch_(Vector2(-1.2, 4.6))
	await run(idle(m.aim_at), 20)
	say("Clip it to his chest")
	await clip_()
	await run(idle(m.aim_at), 30)
	await walk(Vector2(-3.9, 0.9), 200)
	say("Throw another while it holds")
	await walk(Vector2(-1.4, 0.4), 200)
	await catch_(m.posts[1].p)
	await clip_()
	await run(idle(m.aim_at), 30)
	say("Each clip has its own spool: wind in the post's")
	await spool(1, 1.0, 90)
	await spool(1, 0.0, 30)
	say("Let it out, and wind in the crate's")
	await spool(1, -1.0, 50)
	await spool(0, 1.0, 70)
	await walk(Vector2(0.9, 0.6), 200)
	say("The last loop on comes off first")
	await run(idle(m.posts[1].p), 20)
	await clip_()
	await run(idle(m.posts[1].p, Vector2.ZERO, true), 4)
	await run(idle(m.posts[1].p), 70)
	await spool(0, -1.0, 28)
	say("Catch the far post and winch over, crate and all")
	var far: Vector2 = m.posts[4].p
	await catch_(far)
	await run(idle(far, Vector2.ZERO, true), 290)
	await run(idle(far), 10)
	await run(idle(far, Vector2.ZERO, true), 4)
	await walk(Vector2(8.6, 2.2), 150)
	await run(idle(Vector2(5, 1)), 60)
	say("")
	print("crates ", m.sim.body_pos(m.crates[0].body), " goals ", m.goals, " seconds ", Engine.get_process_frames() / float(fps))
	quit()
