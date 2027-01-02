extends Node3D
# The impact lab: a dark test bay with robots, plate, drums and gas bottles to shoot.
# Run with "-- film" for the automatic reel used for screenshots and video.

const Fx := preload("res://fx.gd")
const Sfx := preload("res://sfx.gd")
const VHS := preload("res://shaders/vhs.gdshader")

const GUNS := [
	{"name": "RIFLE", "rate": 0.095, "pellets": 1, "spread": 0.012, "dmg": 9.0, "size": 0.072, "punch": 0.5, "sound": "rifle", "kick": 0.012},
	{"name": "SLUG", "rate": 0.75, "pellets": 1, "spread": 0.0, "dmg": 62.0, "size": 0.125, "punch": 2.0, "sound": "slug", "kick": 0.07},
	{"name": "SCATTER", "rate": 0.6, "pellets": 11, "spread": 0.065, "dmg": 6.0, "size": 0.048, "punch": 0.2, "sound": "slug", "kick": 0.05},
	{"name": "THERMAL LANCE", "rate": 1.1, "pellets": 1, "spread": 0.0, "dmg": 75.0, "size": 0.075, "punch": 9.0, "sound": "lance", "kick": 0.045},
]
const TAPES := [
	{"name": "OFF"},
	{"name": "HOME TAPE", "soft": 2.2, "bleed": 7.0, "wobble": 0.5, "tracking": 0.2, "grain": 0.05, "lines": 0.1, "bloom": 0.35, "lift": 0.012, "lift_tint": Color(0.4, 0.45, 0.6), "tint": Color(1.02, 1.0, 0.96), "saturation": 0.88, "vignette": 0.35},
	{"name": "NIGHT CAMCORDER", "soft": 1.6, "bleed": 4.0, "wobble": 0.35, "tracking": 0.0, "grain": 0.1, "lines": 0.16, "bloom": 0.6, "lift": 0.04, "lift_tint": Color(0.3, 0.6, 0.45), "tint": Color(0.82, 1.06, 0.9), "saturation": 0.35, "vignette": 0.6},
]

var fx: Fx
var sfx: Sfx
var cam: Camera3D
var gun: Node3D
var muzzle: Node3D
var tape: ShaderMaterial
var tape_layer: CanvasLayer
var hud: Label
var cross: Label
var loose: Node3D
var stage: Node3D
var robots: Array = []
var extras: Array[FxPart] = []   # plate, drums and bottles
var nades: Array = []

var weapon := 0
var tape_look := 1
var cooldown := 0.0
var slow := false
var freeze := 0.0        # real seconds of hit-stop left
var shake := 0.0
var glitch := 0.0        # the tape flinching at big hits
var recoil := 0.0
var close := true
var yaw := 0.0
var pitch := -0.13
var dist := 4.6
var focus := Vector3(0, 1.15, 0)
var aim_point := Vector3.ZERO
var film := false
var film_t := 0.0
var film_step := 0
var firing := false
var stills := ""         # with "-- film stills=DIR", only these moments are drawn and saved
var still_times: Array = [1.0, 3.6, 5.95, 7.4, 9.3, 11.35, 14.05, 14.5, 15.4, 18.4, 22.6, 23.9, 25.0, 26.25, 29.35, 31.0]
var drawing := false
var look_env: Environment
var fast := false          # lighter graphics for a smaller graphics card

func _ready() -> void:
	seed(7)
	cam = Camera3D.new()
	gun = Node3D.new()
	muzzle = Node3D.new()
	tape = ShaderMaterial.new()
	tape_layer = CanvasLayer.new()
	hud = Label.new()
	cross = Label.new()
	_environment()
	fx = Fx.new()
	add_child(fx)
	fx.camera = cam
	sfx = Sfx.new()
	add_child(sfx)
	_room()
	cam.fov = 58
	add_child(cam)
	var ear := AudioListener3D.new()
	cam.add_child(ear)
	ear.make_current()
	_gun()
	_overlay()
	_reset()
	film = "film" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("stills="):
			stills = a.substr(7)
		elif a.begins_with("at="):
			still_times = Array(a.substr(3).split_floats(","))
	if not film:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	else:
		cross.visible = false

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.007, 0.01)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.27, 0.36)
	env.ambient_light_energy = 0.22
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.4
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_enabled = true
	env.ssao_intensity = 2.5
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.016
	env.volumetric_fog_albedo = Color(0.75, 0.8, 0.9)
	env.volumetric_fog_length = 30.0
	look_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _spot(at: Vector3, to: Vector3, colour: Color, energy: float, angle: float, shadow := true) -> void:
	var s := SpotLight3D.new()
	add_child(s)
	s.look_at_from_position(at, to, Vector3.UP)
	s.light_color = colour
	s.light_energy = energy
	s.spot_range = 16.0
	s.spot_angle = angle
	s.spot_attenuation = 0.8
	s.shadow_enabled = shadow
	s.light_volumetric_fog_energy = 1.2

func _box(dims: Vector3, at: Vector3, colour: Color, rough := 0.7, metal := 0.1, solid := true) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic = metal
	var mesh := BoxMesh.new()
	mesh.size = dims
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = at
	add_child(n)
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = dims
		shape.shape = box
		body.add_child(shape)
		n.add_child(body)
	return n

func _room() -> void:
	var floor_node := _box(Vector3(30, 1, 30), Vector3(0, -0.5, 0), Color.GRAY)
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://shaders/floor.gdshader")
	floor_node.material_override = fm
	# Back and side walls of ribbed steel.
	_box(Vector3(18, 6, 0.4), Vector3(0, 3, -4.4), Color(0.045, 0.048, 0.052), 0.55, 0.6)
	for i in range(-8, 9):
		_box(Vector3(0.16, 6, 0.14), Vector3(i * 1.1, 3, -4.13), Color(0.08, 0.08, 0.085), 0.45, 0.7, false)
	_box(Vector3(0.4, 6, 18), Vector3(-7.5, 3, 0), Color(0.035, 0.037, 0.04), 0.6, 0.5)
	_box(Vector3(0.4, 6, 18), Vector3(7.5, 3, 0), Color(0.035, 0.037, 0.04), 0.6, 0.5)
	# A hazard rail and a tube light on the back wall.
	for i in 30:
		_box(Vector3(0.18, 0.1, 0.06), Vector3(-5.2 + i * 0.36, 0.55, -4.05), Color(0.5, 0.35, 0.02) if i % 2 == 0 else Color(0.02, 0.02, 0.02), 0.5, 0.2, false)
	var tube := _box(Vector3(5.0, 0.05, 0.05), Vector3(0, 3.1, -4.0), Color.BLACK, 0.5, 0.0, false)
	var tm: StandardMaterial3D = tube.material_override
	tm.emission_enabled = true
	tm.emission = Color(0.35, 0.6, 0.75)
	tm.emission_energy_multiplier = 2.5
	_spot(Vector3(-3.5, 4.6, 2.6), Vector3(0, 0.8, -0.8), Color(1.0, 0.82, 0.6), 4.5, 30.0)
	_spot(Vector3(3.8, 3.6, -3.2), Vector3(0, 1.0, -0.6), Color(0.35, 0.6, 1.0), 4.5, 32.0)
	_spot(Vector3(-4.5, 3.0, -2.8), Vector3(-1.5, 1.0, -0.8), Color(0.9, 0.3, 0.15), 2.2, 30.0, false)
	_spot(Vector3(1.0, 5.0, 3.5), Vector3(0.5, 0.0, 0.0), Color(0.7, 0.78, 0.9), 0.7, 44.0, false)

func _gun() -> void:
	add_child(gun)
	gun.scale = Vector3.ONE * 0.6
	var dark := Color(0.018, 0.018, 0.02)
	for spec in [[Vector3(0.055, 0.055, 0.16), Vector3(0, 0.012, -0.24)], [Vector3(0.05, 0.05, 0.05), Vector3(0, 0.012, -0.48)], [Vector3(0.02, 0.04, 0.02), Vector3(0, 0.065, -0.42)], [Vector3(0.08, 0.05, 0.1), Vector3(0, -0.01, 0.2)], [Vector3(0.07, 0.095, 0.36), Vector3(0, 0, 0)], [Vector3(0.04, 0.04, 0.34), Vector3(0, 0.012, -0.32)],
			[Vector3(0.05, 0.13, 0.06), Vector3(0, -0.1, 0.1)], [Vector3(0.055, 0.14, 0.08), Vector3(0, -0.1, -0.08)], [Vector3(0.025, 0.035, 0.18), Vector3(0, 0.065, 0.02)]]:
		var p := FxPart.make(spec[0], 0.007, dark, 1.0)
		p.position = spec[1]
		gun.add_child(p)
	muzzle.position = Vector3(0, 0.012, -0.5)
	gun.add_child(muzzle)

func _overlay() -> void:
	tape_layer.layer = 5
	add_child(tape_layer)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	tape_layer.add_child(copy)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tape.shader = VHS
	rect.material = tape
	tape_layer.add_child(rect)
	var top := CanvasLayer.new()
	top.layer = 4
	add_child(top)
	hud.position = Vector2(36, 28)
	hud.add_theme_font_size_override("font_size", 26)
	hud.add_theme_color_override("font_color", Color(0.85, 0.9, 0.86, 0.85))
	hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	top.add_child(hud)
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 40)
	cross.add_theme_color_override("font_color", Color(1, 0.95, 0.85, 0.9))
	top.add_child(cross)
	_set_tape()

func _set_tape() -> void:
	tape_layer.visible = tape_look > 0
	for key: String in TAPES[tape_look]:
		if key != "name":
			tape.set_shader_parameter(key, TAPES[tape_look][key])

func _reset() -> void:
	if stage:
		stage.queue_free()
	stage = Node3D.new()
	add_child(stage)
	loose = Node3D.new()
	stage.add_child(loose)
	robots.clear()
	extras.clear()
	nades.clear()
	for spec in [[0, Vector3(0, 0, -0.9), 0.0], [1, Vector3(-1.75, 0, -1.7), 0.3], [2, Vector3(1.75, 0, -1.9), -0.35]]:
		var r := FxRobot.new(spec[0])
		r.home = spec[1]
		r.position = spec[1]
		r.rotation.y = spec[2]
		stage.add_child(r)
		robots.append(r)
	# Thin plate that holes clean through, and thick plate that only dents and sparks.
	_extra(Vector3(0.9, 1.25, 0.012), Vector3(-3.2, 0.85, -1.2), 0.5, Color(0.25, 0.07, 0.04), "plate", 9999, true)
	_extra(Vector3(0.9, 1.25, 0.11), Vector3(3.2, 0.85, -1.2), -0.5, Color(0.12, 0.12, 0.13), "plate", 9999, false)
	for x in [-3.2, 3.2]:
		var post := _box(Vector3(0.12, 0.25, 0.5), Vector3(x, 0.12, -1.2), Color(0.05, 0.05, 0.05))
		post.reparent(stage)
	for at in [Vector3(-2.35, 0.47, 0.15), Vector3(2.5, 0.47, 0.35)]:
		_extra(Vector3(0.56, 0.92, 0.56), at, randf() * TAU, Color(0.05, 0.11, 0.16), "drum", 140, false, 0.11)
	for at in [Vector3(1.05, 0.46, -2.2), Vector3(-0.95, 0.46, -2.6)]:
		_extra(Vector3(0.28, 0.92, 0.28), at, 0.0, Color(0.5, 0.06, 0.03), "bottle", 16, false, 0.135)

func _extra(dims: Vector3, at: Vector3, turn: float, paint: Color, kind: String, hp: float, thin: bool, bevel := 0.012) -> void:
	var p := FxPart.make(dims, bevel, paint, 1.0, thin)
	p.position = at
	p.rotation.y = turn
	p.kind = kind
	p.hp = hp
	p.full_hp = hp
	stage.add_child(p)
	if kind == "drum":
		for y in [-0.44, -0.16, 0.16, 0.44]:
			_trim(p, Vector3(0.585, 0.04, 0.585), Vector3(0, y, 0), 0.02)
	elif kind == "bottle":
		_trim(p, Vector3(0.09, 0.12, 0.09), Vector3(0, 0.51, 0), 0.02)
		_trim(p, Vector3(0.292, 0.1, 0.292), Vector3(0, 0.18, 0), 0.05, Color(0.5, 0.45, 0.35))
	extras.append(p)

func _all_parts() -> Array:
	var out: Array = []
	for r: FxRobot in robots:
		out.append_array(r.parts)
	out.append_array(extras)
	return out.filter(func(p) -> bool: return is_instance_valid(p))

func _trace(from: Vector3, dir: Vector3, skip: Array = []) -> Dictionary:
	var best := {}
	var best_t := 40.0
	for p: FxPart in _all_parts():
		if p in skip or (p.global_position - from).cross(dir).length() > p.size.length() * 0.6:
			continue
		var hit := p.trace(from, dir, best_t)
		if not hit.is_empty() and hit.t < best_t:
			best = hit
			best_t = hit.t
	return best

# Where a ray leaves the room: floor or walls.
func _trace_room(from: Vector3, dir: Vector3) -> Dictionary:
	var best := {"t": 30.0, "normal": Vector3.UP}
	for plane in [[1, 0.0, Vector3.UP], [2, -4.06, Vector3.BACK], [0, -7.3, Vector3.RIGHT], [0, 7.3, Vector3.LEFT]]:
		var axis: int = plane[0]
		if dir[axis] * plane[2][axis] < -0.0001:
			var t: float = (plane[1] - from[axis]) / dir[axis]
			if t > 0.0 and t < best.t:
				best = {"t": t, "normal": plane[2]}
	best.pos = from + dir * best.t
	return best

func fire(at: Vector3) -> void:
	var g: Dictionary = GUNS[weapon]
	cooldown = g.rate
	var from := muzzle.global_position
	var aim := (at - from).normalized()
	recoil = minf(recoil + g.kick * 3.0, 0.25)
	shake += g.kick
	sfx.play(g.sound, from, -4.0 if weapon == 0 else 0.0)
	fx.muzzle(from, aim, 1.0 if weapon == 0 else 1.8)
	if weapon < 3:
		var side := gun.global_basis.x
		fx.flakes(gun.global_position + side * 0.05, (side + Vector3.UP * 0.8).normalized(), 1, 2.6, Color(0.8, 0.55, 0.18) if weapon != 2 else Color(0.5, 0.06, 0.04), 0.022)
	for i in int(g.pellets):
		var dir: Vector3 = (aim + fx.rand_unit() * g.spread * randf()).normalized()
		_round(from, dir, g, [], 1.0)

func _round(from: Vector3, dir: Vector3, g: Dictionary, skip: Array, power: float) -> void:
	var lance: bool = g.name == "THERMAL LANCE"
	var hit := _trace(from, dir, skip)
	var room := _trace_room(from, dir)
	var end: Vector3 = hit.pos if not hit.is_empty() and hit.t < room.t else room.pos
	if lance:
		fx.tracer(from, end, Color(0.6, 1.6, 4.0), 0.018, 0.22)
		fx.tracer(from, end, Color(3.0, 3.5, 4.0), 0.005, 0.09)
		for k in 10:
			var q := from.lerp(end, k / 10.0)
			fx.arc(q, q + fx.rand_unit() * 0.25, 0.12)
			fx.puff(q, Vector3.ZERO, 1, 0.12, 0.8, Color(0.5, 0.65, 0.8, 0.12), 0.02)
	elif randf() < 0.75 or weapon != 2:
		var span := from.distance_to(end)
		fx.tracer(from.lerp(end, clampf(1.0 - 2.2 / maxf(span, 0.1), 0.0, 0.8)), end, Color(5.0, 2.6, 0.8), 0.009, 0.05)
	if hit.is_empty() or hit.t >= room.t:
		_hit_room(room, dir, g)
		return
	_hit_part(hit, dir, g, power, skip)

func _hit_room(room: Dictionary, dir: Vector3, g: Dictionary) -> void:
	var at: Vector3 = room.pos
	var n: Vector3 = room.normal
	var bounce := dir.bounce(n)
	var wall := n != Vector3.UP
	fx.spray(at, bounce, 26 if wall else 8, 8.0, 0.5, 0.95, 0.5)
	fx.puff(at + n * 0.05, n * 1.4, 3, 0.2 + g.size, 1.4, Color(0.25, 0.23, 0.2, 0.35), 0.05)
	fx.flakes(at, n, 6, 3.5, Color(0.1, 0.09, 0.08), 0.014)
	fx.decal(at, n, g.size * 2.4, Color(0.004, 0.003, 0.002, 0.95))
	if wall:
		fx.light(at + n * 0.2, Color(1.0, 0.6, 0.25), 1.2, 2.0, 0.1)

func _hit_part(hit: Dictionary, dir: Vector3, g: Dictionary, power: float, skip: Array) -> void:
	var p: FxPart = hit.part
	var at: Vector3 = hit.pos
	var n: Vector3 = hit.world_normal
	var square := -dir.dot(n)
	var bounce := dir.bounce(n).normalized()
	var lance: bool = g.name == "THERMAL LANCE"
	var size: float = g.size * (0.75 + 0.25 * power)
	var inv_basis: Basis = p.global_basis.inverse()
	if square < 0.38 and not lance:
		# Glancing: a long bright gouge and the round sings off.
		var run := (inv_basis * (dir - n * dir.dot(n))).normalized() * size * 2.6
		p.add_wound(hit.local - run * 0.3, hit.normal, size * 0.55, 2, fx.now, run)
		fx.spray(at, (bounce * 0.4 + dir).normalized(), 46, 14.0, 0.2, 1.1, 0.55)
		fx.light(at + n * 0.15, Color(1.0, 0.75, 0.4), 1.6, 2.2, 0.08)
		fx.flakes(at, n, 4, 3.0, Color(0.6, 0.58, 0.55), 0.008)
		sfx.play("ping", at, -6.0)
		var room := _trace_room(at, bounce)
		var second := _trace(at + bounce * 0.01, bounce, [p])
		if not second.is_empty() and second.t < room.t and power > 0.5:
			fx.tracer(at, second.pos, Color(3.0, 1.4, 0.4), 0.006, 0.07)
			_hit_part(second, bounce, g, power * 0.45, [p])
		else:
			fx.tracer(at, at + bounce * minf(room.t, 2.5), Color(3.0, 1.4, 0.4), 0.006, 0.09)
		_push(p, dir * g.dmg * 0.012, at)
		return

	var through: bool = (p.thin or lance or (g.punch >= 1.0 and p.size[p.size.min_axis_index()] < 0.2 and p.kind != "plate")) and p.kind != "bottle"
	var wound := 5 if lance else (0 if (g.punch >= 0.4 or p.thin) else 1)
	p.add_wound(hit.local, hit.normal, size, wound, fx.now)
	fx.light(at + n * 0.22, Color(1.0, 0.62, 0.28), 0.7 * g.size / 0.055, 2.4, 0.09)
	fx.spray(at, (bounce + n).normalized(), int(16 + g.dmg * 0.7), 7.0 + g.size * 40.0, 0.75, 1.05, 0.6)
	fx.spray(at, n, int(6 + g.dmg * 0.2), 3.0, 1.0, 0.8, 1.2)
	fx.flakes(at, (n + bounce).normalized(), int(3 + g.dmg * 0.15), 4.0, p.mat.get_shader_parameter("paint") * 1.6, 0.012)
	fx.puff(at + n * 0.03, n * 0.9, 1, 0.1 + g.size, 1.1, Color(0.3, 0.29, 0.28, 0.25), 0.02)
	sfx.play("clank", at, -5.0 if g.pellets == 1 else -14.0, 1.25 - g.size * 3.5)
	if p.owner_bot and randf() < 0.5:
		fx.splash(at, n, int(4 + g.dmg * 0.2), 3.5)

	if through:
		var exit: Vector3 = hit.exit
		p.add_wound(hit.exit_local, -hit.normal, size * 1.35, 4 if not lance else 5, fx.now)
		fx.spray(exit, dir, int(20 + g.dmg * 0.7), 11.0, 0.35, 1.1, 0.5)
		fx.flakes(exit, dir, int(4 + g.dmg * 0.12), 6.0, Color(0.5, 0.48, 0.45), 0.016)
		if p.owner_bot:
			fx.splash(exit, dir, int(6 + g.dmg * 0.4), 5.5)
		if g.punch >= 1.0 or p.thin:
			var next_skip := skip.duplicate()
			next_skip.append(p)
			_round(exit + dir * 0.005, dir, g, next_skip, power * 0.75)

	if lance:
		sfx.play("zap", at, -2.0)
		for k in 7:
			fx.arc(at, at + (fx.rand_unit() * 0.4 + n * 0.1), randf_range(0.2, 0.9))
	if g.name == "SLUG":
		freeze = maxf(freeze, 0.045)
		glitch = maxf(glitch, 0.35)
		p.add_wound(hit.local, hit.normal, size * 2.0, 1, fx.now)
	_push(p, dir * g.dmg * 0.045 * power, at)
	_damage(p, g.dmg * power, dir, at)

func _push(p: FxPart, push: Vector3, at: Vector3) -> void:
	if p.body:
		p.body.apply_impulse(push * 1.4, at - p.body.global_position)
	elif p.owner_bot:
		p.owner_bot.shove(push * 0.55)

func _damage(p: FxPart, amount: float, dir: Vector3, at: Vector3) -> void:
	if p.body != null or p.kind == "plate":
		return
	p.hp -= amount
	if p.hp > 0.0:
		return
	if p.kind == "bottle":
		_burst_bottle(p)
	elif p.kind == "drum":
		p.come_loose(loose, dir * 3.0 + Vector3.UP * 5.0, at)
		extras.erase(p)
		extras.append(p)
		explode(p.global_position, 1.7)
	elif p.owner_bot:
		var bot: FxRobot = p.owner_bot
		var gone := bot.sever(p, loose, dir * 3.2 + Vector3.UP * 1.2, at)
		fx.spray(at, -dir + Vector3.UP, 60, 7.0, 1.0, 1.0, 0.9)
		sfx.play("clank", at, 0.0, 0.5)
		if p.kind == "frame":
			# The stump keeps spitting for a moment.
			for k in 5:
				fx.arc(at, at + fx.rand_unit() * 0.22, randf_range(0.3, 1.6))
			fx.splash(at, Vector3.UP, 40, 3.5)
			sfx.play("zap", at, -8.0)
		if bot.dead and gone.size() > 4:
			freeze = maxf(freeze, 0.09)
			glitch = maxf(glitch, 0.7)
			fx.light(at, Color(0.4, 0.65, 1.0), 4.0, 4.0, 0.3)

func _burst_bottle(p: FxPart) -> void:
	var at := p.global_position
	extras.erase(p)
	p.queue_free()
	explode(at, 2.1)

func explode(at: Vector3, radius: float) -> void:
	fx.explode(at, radius)
	sfx.play("boom", at, 3.0)
	freeze = maxf(freeze, 0.07)
	glitch = 1.0
	shake += 0.22
	var reach := radius * 1.7
	# Shrapnel: short rounds fired in every direction, so the blast marks what it reaches.
	var shard := {"name": "SHRAPNEL", "dmg": 5.0, "size": 0.035, "punch": 0.3, "pellets": 12}
	for i in 60:
		var dir := fx.rand_unit()
		dir.y = absf(dir.y) * 0.7 - 0.1
		dir = dir.normalized()
		var hit := _trace(at, dir)
		if not hit.is_empty() and hit.t < reach:
			var p: FxPart = hit.part
			if p.kind != "bottle":
				_hit_part(hit, dir, shard, 0.6, [])
	for p: FxPart in _all_parts():
		var to := p.global_position - at
		var d := to.length()
		if d > reach or p.is_queued_for_deletion():
			continue
		var k := 1.0 - d / reach
		p.add_wound(p.to_local(at).clamp(-p.size * 0.5, p.size * 0.5), p.to_local(at).normalized(), 0.12 + k * 0.28, 3, fx.now)
		if p.body:
			p.body.apply_impulse((to.normalized() + Vector3.UP * 0.6) * k * 7.0 * p.body.mass, fx.rand_unit() * 0.1)
		elif p.kind == "bottle":
			var id := p.get_instance_id()
			get_tree().create_timer(0.12 + d * 0.06, false).timeout.connect(func() -> void:
				var bottle := instance_from_id(id) as FxPart if is_instance_id_valid(id) else null
				if bottle and bottle in extras:
					_burst_bottle(bottle))
		elif p.owner_bot:
			p.owner_bot.shove(to.normalized() * k * 0.5)
			_damage(p, 70.0 * k * k, to.normalized() + Vector3.UP * 0.3, p.global_position)

func grenade(at: Vector3) -> void:
	var from := muzzle.global_position
	var n := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	n.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.12, 0.08)
	m.emission_enabled = true
	m.emission = Color(1, 0.2, 0.05)
	m.emission_energy_multiplier = 2.0
	n.material_override = m
	stage.add_child(n)
	n.global_position = from
	var flight := 0.65
	var vel := (at - from) / flight + Vector3.UP * 4.9 * flight
	nades.append({"n": n, "v": vel, "t": 0.9, "m": m})
	sfx.play("clank", from, -8.0, 0.6)

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	freeze = maxf(0.0, freeze - real)
	Engine.time_scale = 0.06 if freeze > 0.0 else (0.16 if slow else 1.0)
	for p: FxPart in _all_parts():
		p.mat.set_shader_parameter("now", fx.now)
	cooldown -= delta
	shake *= exp(-real * 9.0)
	recoil *= exp(-delta * 11.0)
	glitch = maxf(0.0, glitch - real * 2.2)
	if tape_look > 0:
		var t: Dictionary = TAPES[tape_look]
		tape.set_shader_parameter("wobble", t.wobble + glitch * 2.5)
		tape.set_shader_parameter("tracking", t.tracking + glitch * 0.7)
		tape.set_shader_parameter("bleed", t.bleed + glitch * 16.0)
	if stills != "":
		_stills()
	if film:
		_film(delta)
	else:
		_camera_input(real)
	_place_camera()
	_aim()
	if firing and cooldown <= 0.0:
		fire(aim_point)
	for i in range(nades.size() - 1, -1, -1):
		var g: Dictionary = nades[i]
		g.t -= delta
		g.v.y -= 9.8 * delta
		var n: MeshInstance3D = g.n
		n.global_position += g.v * delta
		if n.global_position.y < 0.06:
			n.global_position.y = 0.06
			g.v = Vector3(g.v.x * 0.5, -g.v.y * 0.35, g.v.z * 0.5)
		n.global_position.z = maxf(n.global_position.z, -4.0)
		g.m.emission_energy_multiplier = 6.0 if fmod(g.t, 0.18) < 0.09 else 0.3
		if g.t <= 0.0:
			var at := n.global_position
			n.queue_free()
			nades.remove_at(i)
			explode(at + Vector3(0, 0.15, 0), 2.0)
	hud.visible = not film
	hud.text = "IMPACT LAB    %s\n1 rifle   2 slug   3 scatter   4 thermal lance   G grenade\nleft click fire    right drag look    wheel zoom    WASD move\nT slow motion %s    V %s view    P tape: %s    R reset    Q quality: %s    H hide this    %d fps" % [
		GUNS[weapon].name, "ON" if slow else "off", "close" if close else "game", TAPES[tape_look].name, "fast" if fast else "full", Engine.get_frames_per_second()] if hud.get_meta("full", true) else ""

func _camera_input(real: float) -> void:
	var move := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	focus += move.rotated(Vector3.UP, yaw) * real * 2.6
	focus.x = clampf(focus.x, -4.0, 4.0)
	focus.z = clampf(focus.z, -2.5, 2.5)
	firing = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func _place_camera() -> void:
	var p := pitch if close else -0.86
	var d := dist if close else 8.2
	var back := Vector3(0, 0, 1).rotated(Vector3.RIGHT, p).rotated(Vector3.UP, yaw)
	cam.global_position = focus + back * d
	cam.look_at(focus)
	cam.fov = 58.0 if close else 44.0
	cam.h_offset = randf_range(-1, 1) * shake * 0.12
	cam.v_offset = randf_range(-1, 1) * shake * 0.12

func _aim() -> void:
	var view := get_viewport().get_visible_rect().size
	var mouse := get_viewport().get_mouse_position()
	if film:
		mouse = cam.unproject_position(aim_point)
	else:
		var from := cam.project_ray_origin(mouse)
		var dir := cam.project_ray_normal(mouse)
		var hit := _trace(from, dir)
		var room := _trace_room(from, dir)
		aim_point = hit.pos if not hit.is_empty() and hit.t < room.t else room.pos
		cross.position = mouse - cross.size * 0.5
	# The gun hangs low on the right of the view and points at the mark.
	var hand := cam.global_transform * Vector3(0.27, -0.23, -0.62 + recoil * 0.3)
	gun.look_at_from_position(hand, hand + (aim_point - hand).normalized(), Vector3.UP)
	gun.scale = Vector3.ONE * 0.6
	gun.rotate_object_local(Vector3.RIGHT, recoil * 0.6)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		yaw = clampf(yaw - e.relative.x * 0.005, -1.4, 1.4)
		pitch = clampf(pitch - e.relative.y * 0.004, -1.2, -0.02)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(1.6, dist - 0.3)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(8.0, dist + 0.3)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4: weapon = e.physical_keycode - KEY_1
			KEY_G: grenade(aim_point)
			KEY_T, KEY_SPACE: slow = not slow
			KEY_V: close = not close
			KEY_R: _reset()
			KEY_Q:
				fast = not fast
				look_env.ssr_enabled = not fast
				look_env.ssao_enabled = not fast
				get_viewport().msaa_3d = Viewport.MSAA_DISABLED if fast else Viewport.MSAA_2X
				get_viewport().scaling_3d_scale = 0.75 if fast else 1.0
			KEY_H: hud.set_meta("full", not hud.get_meta("full", true))
			KEY_P:
				tape_look = (tape_look + 1) % TAPES.size()
				_set_tape()
			KEY_F11: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_MAXIMIZED)
			KEY_ESCAPE: get_tree().quit()

# --- the automatic reel ---
# Each row: time, then what happens. The camera eases toward the last "cam" row.
var reel_cam := [Vector3(0, 1.2, -0.6), 0.05, -0.1, 4.2]
const REEL := [
	[0.0, "gun", 0], [0.6, "burst", Vector3(0.1, 1.45, -0.7), 0.9],
	[2.4, "cam", [Vector3(0.0, 1.4, -0.8), 0.45, -0.08, 2.1]], [3.2, "burst", Vector3(-0.1, 1.38, -0.72), 0.6],
	[5.0, "gun", 1], [5.0, "cam", [Vector3(0, 1.3, -0.8), -0.4, -0.12, 3.0]], [5.9, "shot", Vector3(0.12, 1.5, -0.72)],
	[7.0, "shot", Vector3(-0.38, 1.58, -0.85)],
	[8.4, "gun", 2], [8.4, "cam", [Vector3(-1.5, 1.2, -1.4), 0.2, -0.14, 3.2]], [9.2, "shot", Vector3(-1.75, 1.45, -1.55)],
	[10.4, "gun", 3], [10.4, "cam", [Vector3(1.4, 1.2, -1.5), -0.5, -0.12, 3.4]], [11.2, "shot", Vector3(1.78, 1.5, -1.75)],
	[13.0, "cam", [Vector3(0.6, 0.9, -1.4), -0.1, -0.2, 5.4]], [13.8, "gun", 1], [13.9, "shot", Vector3(1.05, 0.55, -2.2)],
	[17.0, "nade", Vector3(-0.9, 0.1, -0.9)],
	[20.5, "reset"], [20.5, "gun", 0], [20.5, "cam", [Vector3(0, 1.43, -0.75), 0.25, -0.04, 1.35]],
	[21.9, "burst", Vector3(-0.08, 1.44, -0.72), 0.5], [23.6, "gun", 1], [23.7, "shot", Vector3(0.13, 1.42, -0.72)],
	[26.0, "gun", 3], [26.1, "shot", Vector3(0.0, 1.85, -0.74)],
	[28.0, "gun", 1], [28.0, "cam", [Vector3(-3.0, 1.0, -1.2), 0.75, -0.08, 2.0]], [29.2, "shot", Vector3(-3.3, 1.1, -1.15)],
	[29.9, "shot", Vector3(-3.05, 0.8, -1.23)],
	[32.0, "end"],
]
var burst_until := 0.0

func _film(delta: float) -> void:
	film_t += delta
	while film_step < REEL.size() and film_t >= REEL[film_step][0]:
		var row: Array = REEL[film_step]
		film_step += 1
		match row[1]:
			"gun": weapon = row[2]
			"cam": reel_cam = row[2]
			"burst":
				aim_point = row[2]
				burst_until = film_t + row[3]
			"shot":
				aim_point = row[2]
				_aim()
				fire(aim_point)
			"nade": grenade(row[2])
			"reset": _reset()
			"end": get_tree().quit()
	firing = film_t < burst_until
	var k := 1.0 - exp(-delta * 3.0)
	focus = focus.lerp(reel_cam[0], k)
	yaw = lerpf(yaw, reel_cam[1], k)
	pitch = lerpf(pitch, reel_cam[2], k)
	dist = lerpf(dist, reel_cam[3], k)

func _stills() -> void:
	var vp := get_viewport().get_viewport_rid()
	if drawing:
		get_viewport().get_texture().get_image().save_png("%s/t%05.2f.png" % [stills, still_times[0]])
		still_times.pop_front()
		drawing = false
	if still_times.is_empty():
		get_tree().quit()
		return
	# A few frames early, so shadows and fog have settled.
	var near: bool = film_t >= still_times[0] - 0.14
	RenderingServer.viewport_set_update_mode(vp, RenderingServer.VIEWPORT_UPDATE_ALWAYS if near else RenderingServer.VIEWPORT_UPDATE_DISABLED)
	drawing = film_t >= still_times[0]

# Surface detail that rides on a piece but is not shot at.
func _trim(on: Node3D, dims: Vector3, at: Vector3, round_by: float, paint := Color(0.03, 0.03, 0.032)) -> void:
	var t := FxPart.make(dims, round_by, paint, 0.9)
	t.position = at
	on.add_child(t)
