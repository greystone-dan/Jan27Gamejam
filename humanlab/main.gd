extends Node3D
## Human enemy lab. Click a body to shoot it apart; 1 2 3 pick who the camera looks at,
## A cycles the animation, R stands them up again, mouse wheel zooms, right-drag turns the view.
## Pictures: godot --path humanlab -- --stills <folder>      Film: -- --film <folder>

const WHO := ["raider", "gunner", "brute"]
const ANIMS := ["Pistol_Idle", "Idle", "Walk", "Jog_Fwd", "Pistol_Aim_Neutral", "Pistol_Shoot"]

var humans: Array[Human] = []
var blood: Node3D
var camera: Camera3D
var focus := Vector3(0, 1.0, 0)
var yaw := 0.0
var pitch := 0.12
var dist := 4.6
var anim := 0
var hits := {}
var lite := OS.has_feature("web")


func _ready() -> void:
	_room()
	camera = Camera3D.new()
	camera.fov = 34
	add_child(camera)
	var fill := OmniLight3D.new()  # a soft light that travels with the view
	fill.position = Vector3(-1.2, 0.5, -0.8)
	fill.omni_range = 9.0
	fill.omni_attenuation = 0.6
	fill.light_energy = 0.8
	fill.light_color = Color(0.86, 0.9, 1.0)
	camera.add_child(fill)
	_reset()
	_aim()
	var args := OS.get_cmdline_user_args()
	if args.has("--test"):
		_test()
	elif args.size() >= 2 and args[0] == "--stills":
		_stills(args[1])
	elif args.size() >= 2 and args[0] == "--film":
		_film(args[1])
	else:
		_help()


func _room() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.053, 0.062)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.5, 0.62)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 32, 0)
	key.light_color = Color(1.0, 0.9, 0.78)
	key.light_energy = 2.2
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 14.0
	key.shadow_blur = 1.5
	add_child(key)
	for l in [[Vector3(-3.2, 2.4, -2.2), Color(0.25, 0.55, 1.0), 5.0], [Vector3(3.4, 2.0, -1.6), Color(1.0, 0.66, 0.46), 1.8],
			[Vector3(0.5, 2.6, 2.6), Color(0.9, 0.92, 1.0), 2.6]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = 7.0
		add_child(o)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	var m := StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.05, 0.047, 0.045))
	ramp.set_color(1, Color(0.12, 0.112, 0.105))
	tex.color_ramp = ramp
	m.albedo_texture = tex
	m.uv1_scale = Vector3(6, 6, 6)
	m.roughness = 0.65
	plane.material = m
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	add_child(ground)


func _reset(gap := 1.25) -> void:
	for n in get_tree().get_nodes_in_group("gore"):
		n.free()
	for h in humans:
		h.free()
	humans.clear()
	if blood:
		blood.free()
	blood = preload("res://blood.gd").new()
	add_child(blood)
	for i in WHO.size():
		var h := Human.make(WHO[i], lite)
		add_child(h)
		h.position.x = (i - 1) * gap
		h.bled.connect(blood.spray)
		h.died.connect(_pool.bind(h))
		h.play(ANIMS[anim], 0.0)
		h.player.advance(i * 0.4)
		humans.append(h)
	hits.clear()


func _pool(h: Human) -> void:
	get_tree().create_timer(1.4).timeout.connect(_pool_now.bind(h.get_instance_id()))


func _pool_now(id: int) -> void:
	var h := instance_from_id(id) as Human
	if h:
		var at := h.skeleton.global_transform * h.skeleton.get_bone_global_pose(h.bone("hips")).origin
		blood.splat(at, 0.75, 5.0)


func _aim() -> void:
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	camera.position = focus + dir * dist
	camera.look_at(focus)


func _help() -> void:
	var l := Label.new()
	l.text = "Click a body to hit it (the third hit in one place takes it off)\nSHIFT+click: take it off at once     G: burst a head     X: cut all three in half\n1 2 3: look at one     0: all     A: animation     R: reset\nRight-drag: turn     Wheel: zoom"
	l.position = Vector2(16, 12)
	l.add_theme_font_size_override("font_size", 15)
	var layer := CanvasLayer.new()
	layer.add_child(l)
	add_child(layer)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		yaw -= e.relative.x * 0.008
		pitch = clampf(pitch + e.relative.y * 0.006, -0.1, 1.4)
		_aim()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = clampf(dist * (0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 0.7, 10.0)
			_aim()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_shoot(e.position, e.shift_pressed)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_R:
				_reset()
			KEY_A:
				anim = (anim + 1) % ANIMS.size()
				for h in humans:
					if not h.dead:
						h.play(ANIMS[anim])
			KEY_G:
				var h := _under(get_viewport().get_mouse_position())
				if h.size():
					h[0].burst_head(Vector3(0, 0, -2))
			KEY_X:
				for h in humans:
					h.sever("waist", Vector3(randf_range(-1, 1), 1.0, -1.5))
			KEY_1, KEY_2, KEY_3:
				focus = humans[e.keycode - KEY_1].position + Vector3(0, 1.0, 0)
				dist = 2.6
				_aim()
			KEY_0:
				focus = Vector3(0, 1.0, 0)
				dist = 4.6
				_aim()


## The human under the screen point and where on the body: [human, point], or empty.
func _under(screen: Vector2) -> Array:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var best := []
	var near := INF
	for h in humans:
		for i in h.skeleton.get_bone_count():
			var n := h.skeleton.get_bone_name(i)
			if n.contains("f_") or n.contains("thumb") or n == "root":
				continue
			var p := h.skeleton.global_transform * h.skeleton.get_bone_global_pose(i).origin
			var t := (p - from).dot(dir)
			var off := (from + dir * t).distance_to(p)
			if off < 0.16 and t + off * 4.0 < near:
				near = t + off * 4.0
				best = [h, from + dir * (t - 0.08)]
	return best


func _shoot(screen: Vector2, at_once: bool) -> void:
	var u := _under(screen)
	if u.is_empty():
		return
	var h: Human = u[0]
	var at: Vector3 = u[1]
	var dir := camera.project_ray_normal(screen)
	h.hit(at, -dir)
	var c := h.nearest_cut(at)
	var key := "%d %s" % [h.get_instance_id(), c]
	hits[key] = hits.get(key, 0) + 1
	if c != "" and (at_once or hits[key] >= 3):
		h.sever(c, dir * 2.5)
	elif not h.dead:
		h.play("Hit_Chest", 0.05)
		get_tree().create_timer(0.35).timeout.connect(_settle.bind(h.get_instance_id()))


func _settle(id: int) -> void:
	var h := instance_from_id(id) as Human
	if h and not h.dead:
		h.play(ANIMS[anim])


# ---- pictures ----
func _wait(frames: int) -> void:
	# skip drawing while waiting; needs --fixed-fps
	for i in frames:
		RenderingServer.render_loop_enabled = i >= frames - 3
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


func _look(at: Vector3, y: float, p: float, d: float) -> void:
	focus = at
	yaw = y
	pitch = p
	dist = d
	_aim()


func _stills(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	_look(Vector3(0, 0.98, 0), 0.0, 0.06, 4.5)
	await _wait(20)
	await _save(out + "/lineup.png")
	_look(Vector3(0, 0.98, 0), PI - 0.35, 0.15, 4.8)
	await _wait(3)
	await _save(out + "/back.png")
	for i in 3:
		var h := humans[i]
		var top: float = h.info.height
		for other in humans:
			other.visible = other == h
		_look(h.position + Vector3(0, top * 0.52, 0), 0.55, 0.08, top * 1.75)
		await _wait(3)
		await _save(out + "/%s.png" % WHO[i])
		_look(h.position + Vector3(0, top * 0.84, 0), 0.35, 0.05, 1.15)
		await _wait(3)
		await _save(out + "/%s-face.png" % WHO[i])
		other_side(h)
		await _wait(3)
		await _save(out + "/%s-side.png" % WHO[i])
	for h in humans:
		h.visible = true
	# dismemberment
	humans[0].sever("shoulder_R", Vector3(-1.6, 0.6, 0.6))
	humans[1].burst_head(Vector3(0, 0, -1))
	humans[2].sever("waist", Vector3(1.0, 1.0, 0.4))
	_look(Vector3(0, 0.95, 0), 0.0, 0.16, 4.6)
	await _wait(14)
	await _save(out + "/gore-moment.png")
	await _wait(130)
	_look(Vector3(0, 0.25, 0.1), 0.25, 0.75, 4.4)
	await _wait(3)
	await _save(out + "/gore-after.png")
	_reset()
	await _wait(5)
	for h in humans:
		h.play("Jog_Fwd", 0.0)
		h.player.advance(h.position.x * 0.3)
	_look(Vector3(0, 0.9, 0), 0.5, 0.12, 4.6)
	await _wait(9)
	await _save(out + "/jog.png")
	_look(Vector3(0, 0.6, 0), 0.6, 0.95, 9.0)
	await _wait(3)
	await _save(out + "/game-camera.png")
	_reset()
	await _wait(5)
	for h in humans:
		h.visible = h == humans[0]
	humans[0].burst_head(Vector3(0, 0, -1))
	await _wait(6)
	_look(humans[0].position + Vector3(0, 1.55, 0), 0.3, 0.25, 1.5)
	await _wait(3)
	await _save(out + "/headburst.png")
	await _wait(150)
	var hips := humans[0].skeleton.global_transform * humans[0].skeleton.get_bone_global_pose(humans[0].bone("head")).origin
	_look(hips, 0.4, 0.85, 1.7)
	await _wait(3)
	await _save(out + "/headburst-floor.png")
	_reset()
	await _wait(5)
	var g := humans[1]
	for c in ["elbow_L", "knee_R"]:
		g.sever(c, Vector3(1.5, 0.5, 1.0))
	await _wait(10)
	for other in humans:
		other.visible = other == g
	_look(g.position + Vector3(0, 0.8, 0), 0.5, 0.25, 2.8)
	await _wait(3)
	await _save(out + "/limbs.png")
	_reset()
	await _wait(5)
	for h in humans:
		h.visible = h == humans[0]
	humans[0].player.pause()
	humans[0].sever("waist", Vector3.ZERO)
	await _wait(2)
	for n in get_tree().get_nodes_in_group("gore"):
		n.freeze = true
		n.global_position += Vector3(0, 0.45, 0)
	_look(humans[0].position + Vector3(0, 1.25, 0), 0.5, 0.2, 2.5)
	await _wait(3)
	await _save(out + "/wound.png")
	get_tree().quit()


func other_side(h: Human) -> void:
	_look(h.position + Vector3(0, h.info.height * 0.52, 0), -1.45, 0.08, h.info.height * 1.75)


func _film(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var frame := 0
	var shots := [
		[0.0, func(): _look(Vector3(0, 0.98, 0), -0.25, 0.1, 4.6)],
		[2.5, func(): humans[0].hit(humans[0].posed(Vector3(0.03, 1.3, 0.16), humans[0].bone("spine")), Vector3(0, 0, 1))],
		[3.0, func(): humans[0].hit(humans[0].posed(Vector3(-0.08, 1.4, 0.16), humans[0].bone("spine")), Vector3(0, 0, 1))],
		[3.8, func(): humans[0].sever("shoulder_R", Vector3(-1.8, 0.5, -0.5))],
		[5.6, func(): humans[0].sever("neck", Vector3(-0.5, 1.2, -1.0))],
		[8.0, func(): humans[1].burst_head(Vector3(0, 0, -1.5))],
		[10.5, func(): humans[2].sever("elbow_L", Vector3(1.8, 0.6, 0.6))],
		[12.0, func(): humans[2].sever("waist", Vector3(1.2, 1.2, -0.6))],
	]
	var t := 0.0
	var next := 0
	while t < 17.0:
		while next < shots.size() and t >= shots[next][0]:
			shots[next][1].call()
			next += 1
		if t > 13.5:
			var k := smoothstep(13.5, 16.0, t)
			_look(Vector3(0, 0.98, 0).lerp(Vector3(0, 0.2, 0), k), lerpf(-0.25, 0.35, k), lerpf(0.1, 0.8, k), 4.6)
		RenderingServer.render_loop_enabled = frame % 2 == 0  # needs --fixed-fps
		await get_tree().process_frame
		if frame % 2 == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(out + "/%05d.jpg" % (frame / 2), 0.92)
		frame += 1
		t = frame / 60.0
	get_tree().quit()


## Takes every body apart every way, full and light models, and times the worst cut.
func _test() -> void:
	var cuts := ["elbow_L", "knee_R", "shoulder_R", "thigh_L", "neck", "waist", "shoulder_L", "elbow_R", "knee_L", "thigh_R"]
	var worst := 0.0
	var wrong := 0
	for light in [false, true]:
		lite = light
		for order in 3:
			_reset()
			await get_tree().process_frame
			await get_tree().process_frame
			for h in humans:
				var list := cuts.duplicate()
				if order == 1:
					list.reverse()
				if order == 2:
					h.burst_head(Vector3.FORWARD)
					h.hit(h.global_position + Vector3(0, 1.2, 0.1))
				for c in list:
					var start := Time.get_ticks_usec()
					h.sever(c, Vector3(0, 1, -1))
					worst = maxf(worst, (Time.get_ticks_usec() - start) / 1000.0)
					await get_tree().process_frame
				# after every cut, nothing but what can never come off may still show
				for n: String in h.parts:
					if n.begins_with("seg_") and n != "seg_pelvis" and h.parts[n].visible:
						print("still showing ", n, " ", h.name)
						wrong += 1
			await get_tree().create_timer(0.5).timeout
	print("test done: worst cut %.1f ms, %d faults" % [worst, wrong])
	get_tree().quit(1 if wrong else 0)
