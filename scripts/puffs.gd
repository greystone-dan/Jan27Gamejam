extends MultiMeshInstance3D
# Smoke and dust where the simulated air cannot run (the browser, and the simple graphics): cards that drift,
# slow down, swell and wear away. One draw call for all of them. fx.gd adds them.
const MOST := 150

var list: Array[Dictionary] = []
var _noise: ImageTexture
var _turn := 0
# The player: smoke between them and the camera thins out, so a fight inside a cloud can still be followed.
var hero: Node3D
var clear := 0.8
var _over := 0.0

func _ready() -> void:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.035
	n.fractal_octaves = 4
	_noise = ImageTexture.create_from_image(n.get_seamless_image(128, 128))
	var face := QuadMesh.new()
	face.size = Vector2(2, 2)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/puff.gdshader")
	m.set_shader_parameter("noise", _noise)
	# After marks and glass, before tracers, flashes and sparks, which shine through.
	m.render_priority = 20
	face.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = face
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-80, -2, -80), Vector3(160, 12, 160))

# `size` is how wide it starts, `grow` how many times wider it ends, `slow` how fast it loses its speed.
func add(at: Vector3, v: Vector3, size: float, life: float, color: Color, grow := 1.9, heat := 0.0, slow := 3.0, rise := 0.5) -> void:
	if list.size() >= MOST:
		list.pop_front()
	list.append({"p": at, "v": v, "size": size * 0.5, "left": life, "life": life, "c": color, "grow": grow, "heat": heat, "slow": slow, "rise": rise,
		"seed": randf(), "turn": randf() * TAU, "spin": randf_range(-0.35, 0.35)})

# A front going past takes the smoke with it.
func shove(push: Callable) -> void:
	for p in list:
		p.v += push.call(p.p)

func _process(delta: float) -> void:
	if list.is_empty():
		if multimesh.visible_instance_count > 0:
			multimesh.visible_instance_count = 0
		return
	var i := list.size() - 1
	while i >= 0:
		var p := list[i]
		p.left -= delta
		if p.left <= 0.0:
			list.remove_at(i)
		i -= 1
	var cam := get_viewport().get_camera_3d()
	_turn += 1
	if cam and _turn % 6 == 0:
		# Far ones first. They hardly change places, so now and then is enough.
		var way := -cam.global_basis.z
		for p in list:
			p.far = way.dot(p.p)
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far > b.far)
	multimesh.visible_instance_count = list.size()
	var eye := cam.global_position if cam else Vector3.ZERO
	var to := (hero.global_position + Vector3.UP * 0.9 - eye) if cam and is_instance_valid(hero) else Vector3.ZERO
	var gap := to.length()
	to = to.normalized()
	# A card or two hide nothing.
	var much := clear * clampf((_over - 1.0) / 2.5, 0.0, 1.0)
	_over = 0.0
	for j in list.size():
		var p := list[j]
		p.v *= exp(-p.slow * delta)
		p.p += (p.v + Vector3(0.12, p.rise, -0.05)) * delta
		p.p.y = maxf(p.p.y, 0.1)
		p.turn += p.spin * delta
		var k: float = 1.0 - p.left / p.life
		# Swells fast at first, then hangs.
		var wide: float = p.size * (1.0 + (p.grow - 1.0) * (1.0 - pow(1.0 - k, 2.6)))
		multimesh.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ONE * wide), p.p))
		var c: Color = p.c
		if gap > 0.0:
			var off: Vector3 = p.p - eye
			var along := off.dot(to)
			if along < gap + 0.9:
				var close := smoothstep(3.2, 0.9, (off - to * along).length())
				_over += close * c.a
				c.a *= 1.0 - much * close
		multimesh.set_instance_color(j, c)
		multimesh.set_instance_custom_data(j, Color(k, p.seed, p.heat, p.turn))
