extends "res://tests/mouse.gd"
# A throw or a shot as a strip of small pictures: -- strip=/folder what=loop|ram|magnet|charge view=side|game every=2
var what := "loop"
var view := "side"
var gap := 2
var pull := 0.8
var count := 0
var on := false
var eye2: Camera3D
func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("what="): what = a.substr(5)
		if a.begins_with("view="): view = a.substr(5)
		if a.begins_with("gap="): gap = int(a.substr(4))
		if a.begins_with("pull="): pull = float(a.substr(5))
	super()
func _process(_d: float) -> bool:
	if on and (eye2 == null or eye2.current or m.state == "fly" or m.moves.mode == "fly"):
		# The game's own camera aims, so this one takes over only once it has left.
		if eye2 != null and not eye2.current and (m.state == "fly" or m.moves.mode == "fly"):
			eye2.make_current()
		if RenderingServer.render_loop_enabled:
			var i := root.get_texture().get_image()
			i.save_jpg("%s/%s_%s_%03d.jpg" % [strip, what, view, count / gap], 0.9)
		count += 1
		RenderingServer.render_loop_enabled = count % gap == 0
	return false
func _play() -> void:
	m.label.visible = false
	tag = ""
	await walk(Vector2(-4.4, -2.6))
	var to: Vector2 = m.posts[1].p if what == "loop" else spot_of(4)
	await pick(what, to)
	await hold(to, 70)
	if view == "side":
		m.screen.visible = false
		eye2 = Camera3D.new(); root.add_child(eye2); eye2.fov = 42
		var mid: Vector2 = (m.pos() + to) * 0.5
		var d: Vector2 = (to - m.pos()).normalized()
		var s := Vector2(-d.y, d.x) * (1.0 if what != "loop" else 1.0)
		var back := 5.4 if what == "loop" else 4.2
		eye2.look_at_from_position(Vector3(mid.x + s.x * back, 2.3, mid.y + s.y * back), Vector3(mid.x, 1.15, mid.y))
		for w in m.get_children():
			if w is WorldEnvironment: w.environment.ambient_light_energy = 1.2
	on = true
	await sling(toward(to), pull, 24, 6, Vector2(900, 500))
	await hold(to, 50)
	quit()
