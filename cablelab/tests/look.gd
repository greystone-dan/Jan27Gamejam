extends "res://tests/mouse.gd"
# Stills of him from close by, to see how the cable sits on him: -- strip=folder
var eye2: Camera3D
func stills(what: String) -> void:
	var p: Vector2 = m.pos()
	var f: Vector2 = m.aim_dir
	var s := Vector2(-f.y, f.x)
	RenderingServer.render_loop_enabled = true
	for v in [["front", f * 2.3 + s * 0.5], ["right", s * 2.3 + f * 0.3], ["left", -s * 2.3 + f * 0.3], ["back", -f * 2.3 + s * 0.7]]:
		var o: Vector2 = v[1]
		eye2.look_at_from_position(Vector3(p.x + o.x, 1.7, p.y + o.y), Vector3(p.x, 0.95, p.y))
		await process_frame
		await process_frame
		root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [strip, what, v[0]], 0.93)
	RenderingServer.render_loop_enabled = false

func _play() -> void:
	m.label.visible = false
	m.screen.visible = false
	tag = ""
	eye2 = Camera3D.new(); eye2.fov = 50; root.add_child(eye2); eye2.make_current()
	for w in m.get_children():
		if w is WorldEnvironment: w.environment.ambient_light_energy = 1.3
	await walk(Vector2(-4.8, -2.9))
	var post: Vector2 = m.posts[1].p
	await pick("ram", post)
	await hold(post, 60)
	await stills("idle")
	await hold(post, 40, false, true)
	await stills("aim")
	await hold(post, 4, true, true)
	await hold(post, 40)
	await pick("loop", post)
	await hold(post, 90)
	await stills("loop")
	await hold(post, 30, false, true)
	await hold(post, 80)
	await stills("caught")
	await hold(post, 30, true)
	await hold(post, 90)
	await stills("belt")
	print(m.state, m.clips.size())
	quit()
