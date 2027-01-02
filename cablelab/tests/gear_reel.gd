extends "res://tests/mouse.gd"
# One plain take of the rope gear, as small pictures for ffmpeg: -- strip=/folder
# xvfb-run godot --path . --resolution 854x480 --audio-driver Dummy --fixed-fps 60 -s tests/gear_reel.gd -- what=ram strip=/folder
var seen := 0
var on := false
var near_hand := false
var eye2: Camera3D
var side := Vector3.ZERO
var look := Vector3.ZERO
func _process(_d: float) -> bool:
	if near_hand and eye2 != null and m.aim_dir.length() > 0.5:
		var f := Vector3(m.aim_dir.x, 0, m.aim_dir.y)
		var h: Vector3 = m.arm.fist() + f * 0.15
		look = h if look == Vector3.ZERO else look.lerp(h, 0.12)
		eye2.look_at_from_position(look + Vector3(-f.z, 0, f.x) * 1.25 + f * 0.75 + Vector3.UP * 0.75, look)
	if on:
		if RenderingServer.render_loop_enabled:
			root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [strip, seen / 2], 0.9)
		seen += 1
		RenderingServer.render_loop_enabled = seen % 2 == 0
	return false
# Beside the line from him to `to`, `back` metres off.
func stand(to: Vector2, back: float, flip := 1.0, near := 0.44) -> void:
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
	# One shot a run, so that several can be filmed at once: what=loop, ram, magnet, charge, or close for the launcher in his hand.
	for a in OS.get_cmdline_user_args():
		if a == "what=loop":
			await shoot("loop", m.posts[1].p, 0.12, 4.4, 1.0, 70)
		elif a == "what=close":
			# The launcher in his hand, going with it.
			await walk(Vector2(-5.5, -2.9))
			var key := OmniLight3D.new()
			key.position = Vector3(-0.5, 0.5, 0.2)
			key.light_energy = 0.9
			key.omni_range = 4.0
			eye2.add_child(key)
			near_hand = true
			await shoot("charge", spot_of(4), 0.9, 4.6, 1.0, 40)
		elif a.begins_with("what="):
			await shoot(a.substr(5), spot_of(4), 0.9, 4.6, 1.0, 80)
	quit()
