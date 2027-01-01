extends SceneTree
# Takes pictures of the flesh enemies. Run it where a window is fine, such as in the cloud:
#   godot --path . --audio-driver Dummy --resolution 1920x1080 --script tools/shots/flesh.gd -- <folder for the pictures>
var T = load("res://scripts/tune.gd")
var g: Node
var out := "."
var close: Camera3D

func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	run()

func wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func idle() -> Dictionary:
	return {"lean": 0.0, "crouch": false, "move": Vector2.ZERO, "aim": Vector2(0, -1), "fire": false, "peek": false, "cover": false, "dash": false, "reload": false, "swap": false}

func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))

func near(name: String, p: Vector3, from: Vector3, up: float) -> void:
	close.look_at_from_position(p + from, p + Vector3(0, up, 0))
	close.current = true
	g.hud.visible = false
	await shot(name)
	g.hud.visible = true
	g.camera.current = true

func run() -> void:
	T.path = "user://shots.json"
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await wait(1.0)
	g.connect_link()
	g.bot = idle
	g.god = true
	g.panel_open = false
	g.hud.panel.visible = false
	g.clear_all()
	for c in g.level.covers:
		c.queue_free()
	g.level.covers.clear()
	for i in g.level.walls.size():
		g.level.walls[i] = g.level.GONE
	close = Camera3D.new()
	close.fov = 40
	g.world.add_child(close)
	g.player.pos2 = Vector2(0, 5)
	g.still = true
	g.spawn_at("stump", Vector2(-3, 0))
	g.spawn_at("clump", Vector2(3, 0))
	var s: Node = g.enemies[0]
	var c: Node = g.enemies[1]
	await wait(3.0)
	# Side on and well lit, to compare with the sketch.
	g.env.ambient_light_energy = 2.5
	await near("1_stump_side", s.position, Vector3(0, 1.2, 5.0), 0.5)
	await near("2_clump_side", c.position, Vector3(0, 1.8, 7.5), 1.4)
	g.env.ambient_light_energy = T.v.ambient
	await near("3_stump_mood", s.position, Vector3(1.5, 3.2, 3.6), 0.3)
	await near("4_clump_mood", c.position, Vector3(1.0, 5.0, 5.5), 1.0)
	await shot("5_in_game")
	# Limbs shot off.
	s.flesh.wound_limb(0, 999.0, Vector2(1, 0), g.world)
	s.flesh.wound_limb(1, 999.0, Vector2(1, 0), g.world)
	await wait(0.8)
	await near("6_stump_limbs_off", s.position, Vector3(1.5, 3.2, 4.2), 0.2)
	# Moving, and the clump's strike.
	g.still = false
	await wait(0.9)
	await near("7_stump_dragging", s.position, Vector3(1.8, 2.6, 3.8), 0.3)
	g.player.pos2 = Vector2(3, 5)
	g.enemies.erase(s)
	s.queue_free()
	c.cooldown = 0.0
	var seen := {}
	var start := Time.get_ticks_msec()
	while seen.size() < 2 and Time.get_ticks_msec() - start < 20000:
		await process_frame
		if c.state == "rear" and c.timer < 0.3 and not seen.has("rear"):
			seen["rear"] = true
			await shot("8_clump_rearing")
		if c.state == "hold" and not seen.has("hold"):
			seen["hold"] = true
			await near("9_clump_slam", c.position, Vector3(6.5, 3.0, 4.0), 0.8)
	print("DONE ", seen.keys())
	quit()
