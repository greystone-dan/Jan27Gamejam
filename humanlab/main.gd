extends Node3D
## Human enemy lab. Click a body to shoot it apart; 1 2 3 pick who the camera looks at,
## A cycles the animation, R stands them up again, mouse wheel zooms, right-drag turns the view.
## Pictures: godot --path humanlab -- --stills <folder>      Film: -- --film <folder>

const Volt := preload("res://volt.gd")
const WALL_Z := -2.3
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
var environment: Environment
var volt: Node3D
var swing := {}        # the club swing under way
var arm_swing := {}    # the steel arm swing under way
var club: MeshInstance3D
var steel: Node3D
var drag_from := Vector2.ZERO
var slash_line: Line2D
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
	fill.light_energy = 1.2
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
	env.ambient_light_energy = 1.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.1
	environment = env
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
	var wall := StandardMaterial3D.new()
	wall.albedo_texture = tex
	wall.albedo_color = Color(0.9, 0.86, 0.8)
	wall.uv1_scale = Vector3(5, 3, 3)
	wall.roughness = 0.9
	for spec in [[Vector3(0, 1.5, WALL_Z - 0.15), Vector3(7.0, 3.0, 0.3)], [Vector3(-3.65, 1.5, WALL_Z + 1.0), Vector3(0.3, 3.0, 2.3)],
			[Vector3(3.65, 1.5, WALL_Z + 1.0), Vector3(0.3, 3.0, 2.3)]]:
		var block := StaticBody3D.new()
		block.position = spec[0]
		var box := BoxShape3D.new()
		box.size = spec[1]
		var shape_ := CollisionShape3D.new()
		shape_.shape = box
		block.add_child(shape_)
		var mesh := BoxMesh.new()
		mesh.size = spec[1]
		mesh.material = wall
		var seen := MeshInstance3D.new()
		seen.mesh = mesh
		block.add_child(seen)
		add_child(block)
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
	blood = preload("res://human/blood.gd").new()
	blood.wall_z = WALL_Z
	blood.wall_x = 3.5
	add_child(blood)
	swing = {}
	arm_swing = {}
	if volt:
		volt.reset()
	for i in WHO.size():
		var h := Human.make(WHO[i], lite)
		add_child(h)
		h.position.x = (i - 1) * gap
		h.bled.connect(blood.spray)
		h.burst.connect(blood.chunks)
		h.splattered.connect(_splatter)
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
		var at := h.skeleton.global_transform * h._pose(h.bone("hips")).origin
		blood.pool(at, 0.75, 7.0)


func _splatter(at: Vector3, normal: Vector3, speed: float) -> void:
	if speed > 0.0:
		blood.splat(at, clampf(speed * 0.065, 0.15, 0.6), 0.15, normal)
		for i in int(speed):
			var side := Vector3(randfn(0, 0.35), randfn(0, 0.35), randfn(0, 0.35))
			side -= normal * side.dot(normal)
			blood.streak(at + side, randf_range(0.025, 0.07), normal, side * 6.0 + normal * -2.0)


## The electric club: a loop of live cable swung across whoever is under the pointer.
var club_only: Human   # the film script swings at one of them


func swing_club(at: Vector3, tilt := 0.0) -> void:
	if not swing.is_empty():
		return
	if not volt:
		volt = Volt.new()
		add_child(volt)
		volt.environment = environment
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.03, 0.03, 0.035)
		m.roughness = 0.35
		m.metallic = 0.4
		club = MeshInstance3D.new()
		club.mesh = ImmediateMesh.new()
		club.material_override = m
		add_child(club)
	var toward := camera.global_position - at
	toward.y = 0.0
	toward = toward.normalized()
	swing = {"t": 0.0, "fist": at + toward * 0.95 + Vector3.UP * 0.05, "ahead": -toward, "tilt": tilt, "was": PackedVector3Array()}


func _loop_at(k: float) -> PackedVector3Array:
	var ahead: Vector3 = swing.ahead
	var side := ahead.cross(Vector3.UP).normalized()
	var across := side.rotated(ahead, swing.tilt)
	var angle := lerpf(1.6, -1.6, k)
	var dir := (ahead * cos(angle) + across * sin(angle)).normalized()
	var wide := dir.cross(Vector3.UP).normalized() * 0.06
	var out := PackedVector3Array()
	for i in 13:
		var u := i / 12.0
		out.append(swing.fist + dir * u * 1.45 + wide * minf(1.0, (1.0 - u) * 5.0))
	for i in 13:
		var u := 1.0 - i / 12.0
		out.append(swing.fist + dir * u * 1.45 - wide * minf(1.0, (1.0 - u) * 5.0))
	return out


func _run_club(delta: float) -> void:
	if swing.is_empty():
		if volt:
			volt.drive(delta, PackedVector3Array(), false, camera)
		return
	swing.t += delta
	var k := smoothstep(0.0, 1.0, clampf((swing.t - 0.12) / 0.24, 0.0, 1.0))
	var now := _loop_at(k)
	var was: PackedVector3Array = swing.was
	if was.size() and k > 0.0 and k < 1.0:
		for h in humans:
			if (club_only == null or h == club_only) and h.sweep(was, now):
				volt.burst(now[8], (now[8] - was[8]).normalized(), 1.4)
	swing.was = now
	volt.drive(delta, now, k > 0.0 and k < 1.0, camera)
	var mesh: ImmediateMesh = club.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in now.size() - 1:
		var axis := (now[i + 1] - now[i]).normalized()
		var u := axis.cross(Vector3.UP).normalized()
		var w := axis.cross(u)
		for j in 6:
			var a := u * cos(j * TAU / 6.0) + w * sin(j * TAU / 6.0)
			var b := u * cos((j + 1) * TAU / 6.0) + w * sin((j + 1) * TAU / 6.0)
			for q in [[i, a], [i + 1, a], [i + 1, b], [i, a], [i + 1, b], [i, b]]:
				mesh.surface_set_normal(q[1])
				mesh.surface_add_vertex(now[q[0]] + q[1] * 0.022)
	mesh.surface_end()
	if swing.t > 0.75:
		mesh.clear_surfaces()
		swing = {}


## The steel gun arm, swung hard: power as in Human.impact.
func smash(h: Human, at: Vector3, power: float) -> void:
	if not arm_swing.is_empty():
		return
	if not steel:
		steel = Node3D.new()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.2, 0.21)
		m.metallic = 0.85
		m.roughness = 0.35
		for spec in [[0.075, 0.5, 0.0, 0.0], [0.045, 0.42, -0.46, 0.0], [0.055, 0.06, -0.69, 0.0], [0.028, 0.5, -0.2, 0.09], [0.09, 0.14, 0.28, 0.0]]:
			var c := CylinderMesh.new()
			c.top_radius = spec[0]
			c.bottom_radius = spec[0]
			c.height = spec[1]
			c.material = m
			var mi := MeshInstance3D.new()
			mi.mesh = c
			mi.position = Vector3(spec[3], spec[2], 0)
			steel.add_child(mi)
		for k in 7:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.07
			ring.outer_radius = 0.092
			ring.material = m
			var r := MeshInstance3D.new()
			r.mesh = ring
			r.position = Vector3(0, -0.2 + k * 0.065, 0)
			steel.add_child(r)
		add_child(steel)
	var away := at - camera.global_position
	away.y = 0.0
	away = away.normalized()
	var side := away.cross(Vector3.UP).normalized()
	# comes from the right, drives through and back
	var way := (away * 0.8 - side * 0.6).normalized()
	arm_swing = {"t": 0.0, "at": at, "way": way, "who": h, "power": power, "done": false}


func _run_arm(delta: float) -> void:
	if arm_swing.is_empty():
		if steel:
			steel.visible = false
		return
	arm_swing.t += delta
	var way: Vector3 = arm_swing.way
	var t: float = arm_swing.t
	var k := -1.3 + pow(clampf(t / 0.16, 0.0, 1.0), 2.0) * 1.3 + clampf((t - 0.16) / 0.12, 0.0, 1.0) * 0.45
	steel.visible = t < 0.42
	steel.position = (arm_swing.at as Vector3) + way * k
	steel.basis = Basis(Quaternion(Vector3.DOWN, way))
	steel.position -= way * 0.66
	if t >= 0.16 and not arm_swing.done:
		arm_swing.done = true
		var h: Human = arm_swing.who
		if is_instance_valid(h):
			h.impact(arm_swing.at, way * (9.0 + arm_swing.power), arm_swing.power)
	if t > 0.5:
		arm_swing = {}


## A clean cut along a line drawn on the screen.
func slash(a: Vector2, b: Vector2) -> void:
	var from := camera.project_ray_origin(a)
	var normal := camera.project_ray_normal(a).cross(camera.project_ray_normal(b)).normalized()
	var line := b - a
	for h in humans:
		# the place on this body that the line passes over
		var best := Vector3.ZERO
		var near := 60.0
		for i in h.skeleton.get_bone_count():
			var n := h.skeleton.get_bone_name(i)
			if n.contains("f_") or n.contains("thumb") or n == "root":
				continue
			var p := h.skeleton.global_transform * h._pose(i).origin
			var s := camera.unproject_position(p)
			var d := Geometry2D.get_closest_point_to_segment(s, a, b).distance_to(s)
			if d < near:
				near = d
				best = p - normal * (p - from).dot(normal)
		if near < 60.0:
			var way := normal.cross(camera.project_ray_normal((a + b) * 0.5)).normalized()
			if way.dot(camera.global_basis * Vector3(line.x, -line.y, 0)) < 0.0:
				way = -way
			h.slice(best, normal, way * 1.8, true)


func _physics_process(delta: float) -> void:
	_run_club(delta)
	_run_arm(delta)


func _aim() -> void:
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	camera.position = focus + dir * dist
	camera.look_at(focus)


func _help() -> void:
	var l := Label.new()
	l.text = "DRAG across a body: slice it     Q: swing the electric club     F: steel arm, HARD     T: tear in half\nClick: shoot (third hit takes the part off)     G: burst the head     B: blow a hole\n1 2 3: look at one     0: all     A: animation     R: reset     Right-drag: turn     Wheel: zoom"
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
			drag_from = e.position
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.position.distance_to(drag_from) > 40.0:
			slash(drag_from, e.position)
		else:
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
			KEY_Q, KEY_F, KEY_T:
				var u := _under(get_viewport().get_mouse_position())
				if u.is_empty():
					u = _closest(get_viewport().get_mouse_position())
				if u.size():
					if e.keycode == KEY_Q:
						swing_club(u[1], randf_range(-0.6, 0.6))
					else:
						smash(u[0], u[1], 2.0 if e.keycode == KEY_F else 3.0)
			KEY_B:
				var u := _under(get_viewport().get_mouse_position())
				if u.is_empty():
					u = _closest(get_viewport().get_mouse_position())
				if u.size():
					u[0].blow_out(u[1], randf_range(0.095, 0.125))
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


## The chest of the standing human nearest the screen point, for a key pressed with the mouse elsewhere.
func _closest(screen: Vector2) -> Array:
	var best := []
	var near := INF
	for h in humans:
		var chest := h.global_position + Vector3(0, float(h.info.height) * 0.68, 0.05)
		var d := camera.unproject_position(chest).distance_to(screen)
		if not h.dead and d < near:
			near = d
			best = [h, chest]
	return best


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
			var p := h.skeleton.global_transform * h._pose(i).origin
			var t := (p - from).dot(dir)
			var off := (from + dir * t).distance_to(p)
			if off < 0.2 and t + off * 4.0 < near:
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
	for i in 3:
		var h := humans[i]
		var top: float = h.info.height
		for other in humans:
			other.visible = other == h
		_look(h.position + Vector3(0, top * 0.84, 0), 0.35, 0.05, 1.2)
		await _wait(3)
		await _save(out + "/%s-face.png" % WHO[i])
		_look(h.position + Vector3(0, top * 0.52, 0), 0.6, 0.08, 2.7)
		await _wait(3)
		await _save(out + "/%s-full.png" % WHO[i])
	for h in humans:
		h.visible = true
	# a cut through each: across the chest, an arm, on a slant through the hips
	_reset()
	await _wait(5)
	for h in humans:
		h.player.pause()
	var at := func(h: Human, y: float): return h.global_position + Vector3(0, y, 0.05)
	humans[0].slice(at.call(humans[0], 1.28), Vector3(0.45, 1.0, 0.1), Vector3(-0.6, 0.6, 0.3), true)
	humans[1].slice(at.call(humans[1], 1.06), Vector3(-0.2, 1.0, -0.1), Vector3(0.4, 1.2, 0.2), true)
	humans[2].slice(at.call(humans[2], 1.36), Vector3(0.5, 1.0, 0.0), Vector3(0.9, 0.8, 0.5), true)
	for h in humans:
		h.player.pause()
	await _wait(9)
	_look(Vector3(0, 1.05, 0), 0.0, 0.16, 4.4)
	await _wait(3)
	await _save(out + "/sliced.png")
	_look(humans[0].position + Vector3(0, 1.1, 0), 0.4, 0.4, 2.0)
	await _wait(3)
	await _save(out + "/slice-close.png")
	await _wait(120)
	_look(Vector3(0, 0.4, -0.3), 0.25, 0.7, 4.4)
	await _wait(3)
	await _save(out + "/sliced-after.png")
	# holes blown through
	_reset()
	await _wait(8)
	humans[0].blow_out(humans[0].global_position + Vector3(0.03, 1.22, 0.12), 0.11)
	humans[1].blow_out(humans[1].global_position + Vector3(-0.02, 1.05, 0.12), 0.11)
	humans[2].blow_out(humans[2].global_position + Vector3(0.02, 1.4, 0.14), 0.125)
	_look(Vector3(0, 1.1, 0), 0.15, 0.08, 3.4)
	await _wait(8)
	await _save(out + "/holes.png")
	_look(humans[0].position + Vector3(0, 1.2, 0), 0.35, 0.05, 1.4)
	await _wait(60)
	await _save(out + "/hole-close.png")
	# the steel arm
	_reset()
	await _wait(5)
	_look(Vector3(0.0, 0.95, -0.4), 0.7, 0.18, 5.0)
	smash(humans[1], humans[1].position + Vector3(0, 1.25, 0.12), 1.0)
	await _wait(14)
	await _save(out + "/smash.png")
	await _wait(14)
	await _save(out + "/smash-wall.png")
	await _wait(20)
	_look(Vector3(0.6, 0.95, -0.5), -0.5, 0.18, 4.4)
	smash(humans[2], humans[2].position + Vector3(0, 1.15, 0.15), 3.0)
	await _wait(22)
	await _save(out + "/tear.png")
	await _wait(150)
	await _save(out + "/tear-after.png")
	# the electric club
	_reset()
	await _wait(5)
	_look(Vector3(-0.9, 1.05, 0), 0.75, 0.16, 3.4)
	swing_club(humans[0].position + Vector3(0, 1.2, 0), 0.45)
	await _wait(15)
	await _save(out + "/club.png")
	await _wait(8)
	await _save(out + "/club-after.png")
	get_tree().quit()


func other_side(h: Human) -> void:
	_look(h.position + Vector3(0, h.info.height * 0.52, 0), -1.45, 0.08, h.info.height * 1.75)


func _film(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var frame := 0
	var shots := [
		[0.0, func(): _look(Vector3(0, 0.98, -0.3), -0.15, 0.1, 4.9)],
		# the electric club across the raider alone
		[1.4, func(): _look(Vector3(-1.1, 1.0, -0.2), 0.55, 0.16, 3.4)],
		[2.2, func():
			club_only = humans[0]
			swing_club(humans[0].position + Vector3(0, 1.22, 0), 0.45)],
		[3.1, func(): _look(Vector3(-1.2, 0.4, -0.4), 0.5, 0.55, 3.3)],
		# the steel arm sends the gunner into the wall
		[5.0, func(): _look(Vector3(-0.1, 0.95, -0.9), -0.64, 0.17, 4.6)],
		[6.2, func(): smash(humans[1], humans[1].position + Vector3(0, 1.28, 0.12), 2.0)],
		# and tears the brute in half
		[9.0, func(): _look(Vector3(0.9, 1.25, -0.8), -0.6, 0.14, 5.0)],
		[10.0, func(): smash(humans[2], humans[2].position + Vector3(0, 1.15, 0.15), 3.0)],
		[13.0, func(): _look(Vector3(0, 0.5, -0.9), 0.1, 0.55, 5.0)],
	]
	var t := 0.0
	var next := 0
	while t < 16.0:
		while next < shots.size() and t >= shots[next][0]:
			shots[next][1].call()
			next += 1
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
	RenderingServer.render_loop_enabled = false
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
					if n in ["seg_head", "seg_forearm_L", "seg_forearm_R", "seg_shin_L", "seg_shin_R"] and h.parts[n].visible:
						print("still showing ", n, " ", h.name)
						wrong += 1
			await get_tree().create_timer(0.5).timeout
	for light in [false, true]:
		lite = light
		for power in [1.0, 2.0, 3.0]:
			_reset()
			await _wait(4)
			RenderingServer.render_loop_enabled = false
			for h in humans:
				h.impact(h.global_position + Vector3(0, 1.2, 0.15), Vector3(2, 0, -11), power)
			for i in 90:
				await get_tree().physics_frame
			for h in humans:
				var hips: Vector3 = h.limp.at("pelvis")
				print("power %d %s ends at %s splats %d" % [power, h.who_, hips.snapped(Vector3.ONE * 0.1), blood.splats.size()])
				if hips.y < -0.3 or hips.z < WALL_Z - 0.3 or not hips.is_finite():
					wrong += 1
				h.slice(h.skeleton.global_transform * h._pose(h.bone("spine")).origin, Vector3.RIGHT, Vector3.UP, true)
		_reset()
		await _wait(4)
		RenderingServer.render_loop_enabled = false
		for i in 3:
			swing_club(humans[i].position + Vector3(0, 1.25, 0), 0.3 * i)
			for k in 60:
				await get_tree().physics_frame
			print("club ", humans[i].who_, " cuts ", humans[i].cuts.size())
			if humans[i].cuts.is_empty():
				wrong += 1
	print("test done: worst cut %.1f ms, %d faults" % [worst, wrong])
	get_tree().quit(1 if wrong else 0)
