extends Node3D
# Small bursts for the rope's blows and tips: sparks, a flash, a blast. Plain particles, so they
# look the same in the browser.
var _dot := _make_dot()
var _balls: Array = []
var _lights: Array = []

static func _make_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t

func _bits(at: Vector3, count: int, life: float, mesh: Mesh) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.mesh = mesh
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	add_child.call_deferred(p)
	p.finished.connect(p.queue_free)
	return p

func _paint(add: bool, billboard := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if billboard:
		m.albedo_texture = _dot
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
	return m

static func _fade(cols: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(range(cols.size()).map(func(i): return float(i) / (cols.size() - 1)))
	g.colors = PackedColorArray(cols)
	return g

static func _grow(a: float, b: float) -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, a))
	c.add_point(Vector2(0.35, lerpf(a, b, 0.75)))
	c.add_point(Vector2(1, b))
	return c

# Hot streaks thrown off a blow, along `way`.
func sparks(at: Vector3, way: Vector3, hard := 1.0) -> void:
	var b := BoxMesh.new()
	b.size = Vector3(0.014, 0.014, 0.13)
	b.material = _paint(true, false)
	var p := _bits(at, int(12 + 26 * hard), 0.45, b)
	p.direction = (way.normalized() + Vector3.UP * 0.5).normalized()
	p.spread = 48.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0 + 5.0 * hard
	p.gravity = Vector3(0, -12, 0)
	p.particle_flag_align_y = false
	p.scale_amount_min = 0.5
	p.color_ramp = _fade([Color(3.0, 2.3, 1.2, 1), Color(2.2, 0.8, 0.15, 1), Color(0.8, 0.12, 0.0, 0)])
	p.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	b.size = Vector3(0.014, 0.13, 0.014)
	flash(at, Color(1.0, 0.65, 0.3), 1.6 * hard, 2.5, 0.12)

# A blow landing: a white star, a fan of hot streaks that goes on through them, and a light.
func hit(at: Vector3, way: Vector3, big: bool) -> void:
	var k := 1.5 if big else 1.0
	var b := BoxMesh.new()
	b.size = Vector3(0.018, 0.22, 0.018) * k
	b.material = _paint(true, false)
	var p := _bits(at, 30 if big else 18, 0.26, b)
	p.direction = (way.normalized() + Vector3.UP * 0.25).normalized()
	p.spread = 34.0
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 15.0 * k
	p.gravity = Vector3(0, -9, 0)
	p.damping_min = 8.0
	p.damping_max = 16.0
	p.scale_amount_min = 0.4
	p.color_ramp = _fade([Color(4.0, 3.6, 2.6, 1), Color(3.0, 1.5, 0.35, 1), Color(0.9, 0.15, 0.0, 0)])
	p.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	for j in 2:
		var q := QuadMesh.new()
		q.size = Vector2(1.5 - 1.15 * j, 0.10 + 0.25 * j) * k
		q.material = _paint(true)
		q.material.no_depth_test = true
		q.material.billboard_keep_scale = true
		var s := _bits(at, 3 if j == 0 else 1, 0.11, q)
		s.gravity = Vector3.ZERO
		s.initial_velocity_max = 0.0
		s.angle_min = -180.0
		s.angle_max = 180.0
		s.scale_amount_curve = _grow(1.0, 0.25)
		s.color = Color(3.0, 2.6, 1.9)
	sparks(at, -way + Vector3.UP * 0.5, 0.5 * k)
	flash(at - way * 0.3 + Vector3.UP * 0.2, Color(1.0, 0.75, 0.45), 4.0 * k, 4.5, 0.13)

func dust(at: Vector3, size := 0.5, count := 8, way := Vector3.ZERO) -> void:
	var q := QuadMesh.new()
	q.material = _paint(false)
	var p := _bits(at, count, 0.8, q)
	p.direction = Vector3.UP if way == Vector3.ZERO else way
	p.spread = 80.0 if way == Vector3.ZERO else 18.0
	p.initial_velocity_min = 0.3 if way == Vector3.ZERO else 3.0
	p.initial_velocity_max = 1.4 if way == Vector3.ZERO else 4.5
	p.gravity = Vector3(0, 0.2, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	p.scale_amount_curve = _grow(0.4, 1.3)
	p.color_ramp = _fade([Color(0.30, 0.27, 0.23, 0.34), Color(0.24, 0.22, 0.2, 0.18), Color(0.2, 0.19, 0.18, 0)])

func flash(at: Vector3, color: Color, energy: float, far: float, life: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = far
	add_child(l)
	l.global_position = at
	_lights.append({"n": l, "e": energy, "t": life, "life": life})

func blast(at: Vector3, radius: float) -> void:
	flash(at + Vector3.UP * 0.5, Color(1.0, 0.55, 0.2), 9.0, radius * 3.5, 0.5)
	var hot := SphereMesh.new()
	hot.radial_segments = 24
	hot.rings = 12
	for k in 2:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/blast.gdshader")
		m.set_shader_parameter("seed", randf() * 9.0)
		m.render_priority = k
		var b := MeshInstance3D.new()
		b.mesh = hot
		b.material_override = m
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		b.global_position = at + Vector3(0, 0.1 + 0.2 * k, 0)
		_balls.append({"n": b, "m": m, "t": 0.0, "life": 0.42 + 0.12 * k, "r": radius * (0.95 - 0.3 * k)})
	# Dust pushed out along the floor.
	for i in 10:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 10.0)
		dust(Vector3(at.x, 0.12, at.z) + way * radius * 0.7, 0.55, 2, way)
	sparks(at, Vector3.UP, 2.4)
	var q := QuadMesh.new()
	q.material = _paint(false)
	var p := _bits(at + Vector3.UP * 0.2, 26, 1.5, q)
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 4.2
	p.gravity = Vector3(0, 0.9, 0)
	p.damping_min = 3.0
	p.damping_max = 5.0
	p.scale_amount_min = radius * 0.35
	p.scale_amount_max = radius * 0.7
	p.scale_amount_curve = _grow(0.35, 1.35)
	p.color_ramp = _fade([Color(0.9, 0.4, 0.1, 0.5), Color(0.10, 0.09, 0.085, 0.8), Color(0.08, 0.077, 0.074, 0.5), Color(0.06, 0.06, 0.06, 0)])

func _process(delta: float) -> void:
	for i in range(_lights.size() - 1, -1, -1):
		var l: Dictionary = _lights[i]
		l.t -= delta
		l.n.light_energy = l.e * pow(maxf(l.t / l.life, 0.0), 2.0)
		if l.t <= 0.0:
			l.n.queue_free()
			_lights.remove_at(i)
	for i in range(_balls.size() - 1, -1, -1):
		var b: Dictionary = _balls[i]
		b.t += delta
		var u: float = minf(1.0, b.t / b.life)
		var s: float = b.r * (0.25 + 0.75 * (1.0 - pow(1.0 - u, 3.0)))
		b.n.scale = Vector3.ONE * s * 2.0
		b.m.set_shader_parameter("age", u)
		if u >= 1.0:
			b.n.queue_free()
			_balls.remove_at(i)
