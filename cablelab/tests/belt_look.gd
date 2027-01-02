extends "res://tests/close.gd"
# Close pictures of a loop hooked onto the belt: -- strip=folder
func _play() -> void:
	m.label.visible = false
	m.screen.visible = false
	tag = ""
	eye2 = Camera3D.new(); root.add_child(eye2)
	for w in m.get_children():
		if w is WorldEnvironment: w.environment.ambient_light_energy = 1.3
	var key := OmniLight3D.new(); key.position = Vector3(-0.6, 0.6, 0.2); key.light_energy = 1.0; key.omni_range = 5.0; eye2.add_child(key)
	await walk(Vector2(-4.8, -2.9))
	var post: Vector2 = m.posts[1].p
	await pick("loop", post)
	await sling(toward(post), 0.2, 16, 4)
	await hold(post, 60)
	for i in 120:
		await hold(post, 1, true)
		if m.clips.size() > 0: break
	print("hooked on the belt: ", m.clips.size(), " ", m.state)
	await hold(post, 90)
	eye2.make_current()
	var d := dirs()
	for k in 3:
		var b: Vector3 = m.arm.skel.global_transform * m.arm._clip(k).origin
		await snap("hook%d_front" % k, b, d[0] * 0.75 - d[1] * 0.25 + Vector3.UP * 0.12, 46.0)
		await snap("hook%d_left" % k, b, d[0] * 0.35 - d[1] * 0.7 + Vector3.UP * 0.25, 46.0)
	quit()
