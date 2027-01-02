extends "res://tests/mouse.gd"
# Close pictures of hand, belt and tips: -- strip=folder
var eye2: Camera3D
var want := ""
func snap(what: String, at: Vector3, off: Vector3, fov := 40.0) -> void:
	RenderingServer.render_loop_enabled = true
	eye2.fov = fov
	eye2.look_at_from_position(at + off, at)
	await process_frame
	await process_frame
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [strip, what], 0.92)
	RenderingServer.render_loop_enabled = false
func dirs() -> Array:
	var f := Vector3(m.aim_dir.x, 0, m.aim_dir.y)
	return [f, Vector3(-f.z, 0, f.x)]
func hand(what: String) -> void:
	var d := dirs()
	var h: Transform3D = m.arm.grip_line()
	await snap(what + "_r", h.origin, d[1] * 1.0 + d[0] * 0.35 + Vector3.UP * 0.35)
	await snap(what + "_f", h.origin, -d[1] * 0.35 + d[0] * 0.9 + Vector3.UP * 0.5)
func belt(what: String) -> void:
	var d := dirs()
	var b: Vector3 = m.arm.skel.global_transform * m.arm._clip(1).origin
	await snap(what + "_bf", b, d[0] * 1.1 + Vector3.UP * 0.35 + d[1] * 0.25)
	await snap(what + "_bt", b, d[0] * 0.75 + Vector3.UP * 0.95 - d[1] * 0.3)
func _play() -> void:
	m.label.visible = false
	m.screen.visible = false
	tag = ""
	eye2 = Camera3D.new(); root.add_child(eye2); eye2.make_current()
	for w in m.get_children():
		if w is WorldEnvironment: w.environment.ambient_light_energy = 1.3
	var key := OmniLight3D.new(); key.position = Vector3(-0.6, 0.6, 0.2); key.light_energy = 1.0; key.omni_range = 5.0; eye2.add_child(key)
	await walk(Vector2(-4.8, -2.9))
	var post: Vector2 = m.posts[1].p
	await pick("ram", post)
	await hold(post, 60)
	await hand("idle"); await belt("idle")
	await hold(post, 40, false, true)
	await hand("aim")
	var tip: Vector3 = m.moves._tip_at.origin
	var d := dirs()
	await hold(post, 30, false, true)
	await snap("aim_top", m.arm.fist() + d[0] * 0.25, Vector3.UP * 2.2 + d[0] * 0.01 - d[1] * 0.01, 34.0)
	await snap("aim_game", m.arm.fist(), Vector3.UP * 2.6 - d[0] * 2.0, 36.0)
	await snap("tip_ram", tip, d[1] * 0.55 + d[0] * 0.35 + Vector3.UP * 0.25)
	for what in ["magnet", "charge"]:
		await pick(what, post)
		await hold(post, 60, false, true)
		tip = m.moves._tip_at.origin
		await snap("tip_" + what, tip, d[1] * 0.55 + d[0] * 0.35 + Vector3.UP * 0.25)
	await hold(post, 4, true, true)
	await hold(post, 40)
	await pick("loop", post)
	await hold(post, 30, false, true)
	await hold(post, 80)
	await hold(post, 30, true)
	await hold(post, 90)
	await belt("hooked")
	await hand("hooked")
	quit()
