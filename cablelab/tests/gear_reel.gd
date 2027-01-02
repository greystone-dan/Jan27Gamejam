extends "res://tests/mouse.gd"
# One plain take of the rope gear, as small pictures for ffmpeg: -- strip=/folder
# xvfb-run godot --path . --resolution 854x480 --audio-driver Dummy --fixed-fps 60 -s tests/gear_reel.gd -- strip=/folder
var n := 0
var on := false
var eye2: Camera3D
var keep: Camera3D
var side := Vector3.ZERO
var look := Vector3.ZERO
func _process(_d: float) -> bool:
	if on:
		if RenderingServer.render_loop_enabled:
			root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [strip, n / 2], 0.9)
		n += 1
		RenderingServer.render_loop_enabled = n % 2 == 0
	return false
# Beside the line from him to `to`, `back` metres off.
func stand(to: Vector2, back: float, flip := 1.0, near := 0.5) -> void:
	var here: Vector2 = m.pos()
	var mid := here.lerp(to, near)
	var d := (to - here).normalized()
	var s := Vector2(-d.y, d.x) * flip
	var at := mid + s * back - d * back * 0.25
	eye2.look_at_from_position(Vector3(at.x, 2.3, at.y), Vector3(mid.x, 1.05, mid.y))
# What he aims by is the game's own camera, so this one is only seen, never used for aiming.
func shoot(what: String, to: Vector2, pull: float, back: float, flip: float, after: int) -> void:
	await pick(what, to)
	await hold(to, 40)
	stand(to, back, flip)
	on = true
	await hold(to, 30)
	await sling(toward(to), pull, 30, 24, Vector2(900, 500))
	await hold(to, after)
	on = false
	RenderingServer.render_loop_enabled = false
func _play() -> void:
	m.label.visible = false
	m.screen.visible = false
	tag = ""
	eye2 = Camera3D.new()
	eye2.fov = 42
	var vp := m.get_viewport()
	root.add_child(eye2)
	for w in m.get_children():
		if w is WorldEnvironment: w.environment.ambient_light_energy = 1.1
	RenderingServer.viewport_attach_camera(vp.get_viewport_rid(), eye2.get_camera_rid())
	await walk(Vector2(-4.4, -2.6))
	await shoot("loop", m.posts[1].p, 0.12, 4.4, 1.0, 70)
	for i in 30:
		if m.state == "": break
		await hold(m.posts[1].p, 4, i % 4 == 0)
	await hold(m.posts[1].p, 60)
	for w in ["ram", "magnet", "charge"]:
		await shoot(w, spot_of(4), 0.9, 3.9, 1.0, 75)
		for i in 60:
			if m.moves.mode == "": break
			await hold(spot_of(4), 4, i % 4 == 0)
	quit()
