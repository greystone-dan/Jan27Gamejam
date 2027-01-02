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
		"seed": randf(), "turn": randf() * TAU, "spin": randf_range(-0.35, 0.35),
		"wide": size * 0.5, "curl": 0.0, "torn": false, "far": 0.0})

# A front going past takes the smoke with it.
func shove(push: Callable) -> void:
	for p in list:
		p.v += push.call(p.p)

# Something sweeps through from a to b at `v`: the cards it meets are dragged along, turned and wrung round on
# themselves, and a big one it goes right through is torn in two.
func stir(a: Vector3, b: Vector3, v: Vector3, wide: float, cut: float) -> void:
	var fast := v.length()
	if fast < 0.5:
		return
	var run := b - a
	var len2 := maxf(run.length_squared(), 0.0001)
	var side := Vector3(-v.z, 0.0, v.x) / fast
	var mid := (a + b) * 0.5
	var reach := wide + run.length() * 0.5 + 2.2
	reach *= reach
	for i in range(list.size() - 1, -1, -1):
		var p := list[i]
		var at: Vector3 = p.p
		if at.distance_squared_to(mid) > reach:
			continue
		var off := at - (a + run * clampf((at - a).dot(run) / len2, 0.0, 1.0))
		var big: float = p.wide
		var near := 1.0 - off.length() / (wide + big * 0.8)
		if near <= 0.0:
			continue
		var which := 1.0 if off.dot(side) > 0.0 else -1.0
		p.v = (p.v as Vector3).lerp((v * 0.75).limit_length(5.0) + side * which * minf(fast, 9.0) * 0.22, minf(1.0, near * 0.55))
		# The side away from the sweep hangs back, so it rolls.
		p.spin = clampf(p.spin + which * fast * near * 0.04, -1.8, 1.8)
		p.curl = clampf(p.curl + which * fast * near * 0.016, -1.1, 1.1)
		if cut > 0.3 and near > 0.45 and big > 0.45 and not p.torn and list.size() < MOST:
			p.torn = true
			p.size *= 0.74
			var q := p.duplicate()
			q.p = at - side * which * big * 0.45
			q.v = (p.v as Vector3) * 0.6 - side * which * fast * 0.3
			q.p.y += randf_range(-0.1, 0.2)
			q.seed = randf()
			q.spin = -p.spin
			q.curl = -p.curl
			p.p = at + side * which * big * 0.3
			list.insert(i + 1, q)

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
		p.wide = wide
		p.spin *= exp(-0.9 * delta)
		# The shader only wants its width, so there is room to say how far it is wrung round.
		multimesh.set_instance_transform(j, Transform3D(Basis(Vector3(wide, 0, 0), Vector3(p.curl, wide, 0), Vector3(0, 0, wide)), p.p))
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
