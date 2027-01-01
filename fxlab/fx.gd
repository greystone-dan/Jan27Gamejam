extends Node3D
# Everything that flies, glows or stains, simulated here rather than by a particle node so each
# piece can bounce, split, cool and leave a mark.

const SPARKS := 7000
const DROPS := 900
const CHIPS := 700
const SMOKE := 500

var now := 0.0
var camera: Camera3D
var sparks := Pool.new()
var drops := Pool.new()
var chips := Pool.new()
var smoke := Pool.new()
var lights: Array = []
var decals: Array[Decal] = []
var decal_at := 0
var tracers: Array = []
var arcs: Array = []
var blasts: Array = []
var noise3d: NoiseTexture3D
var blot: Array[ImageTexture] = []
var glow_dot: ImageTexture
var _spark_buf := PackedFloat32Array()
var _smoke_buf := PackedFloat32Array()
var _drop_mm: MultiMesh
var _chip_mm: MultiMesh
var _spark_mm: MultiMesh
var _smoke_mm: MultiMesh

# Flat arrays for one kind of particle.
class Pool:
	var pos := PackedVector3Array()
	var vel := PackedVector3Array()
	var life := PackedFloat32Array()
	var max_life := PackedFloat32Array()
	var a := PackedFloat32Array()   # temperature, or size
	var b := PackedFloat32Array()   # spare: bounces, spin
	var col := PackedColorArray()
	var n := 0
	var cap := 0

	func setup(c: int) -> void:
		cap = c
		for arr in [pos, vel, life, max_life, a, b, col]:
			arr.resize(c)
		pos.resize(c); vel.resize(c); life.resize(c); max_life.resize(c); a.resize(c); b.resize(c); col.resize(c)

	func add(p: Vector3, v: Vector3, l: float, x: float, y := 0.0, c := Color.WHITE) -> void:
		var i := n
		if n < cap:
			n += 1
		else:
			i = randi() % cap
		pos[i] = p; vel[i] = v; life[i] = l; max_life[i] = l; a[i] = x; b[i] = y; col[i] = c

	func kill(i: int) -> void:
		n -= 1
		pos[i] = pos[n]; vel[i] = vel[n]; life[i] = life[n]; max_life[i] = max_life[n]; a[i] = a[n]; b[i] = b[n]; col[i] = col[n]

func _ready() -> void:
	sparks.setup(SPARKS)
	drops.setup(DROPS)
	chips.setup(CHIPS)
	smoke.setup(SMOKE)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/spark.gdshader")
	_spark_mm = _multi(quad, sm, SPARKS, false, true)
	_spark_buf.resize(SPARKS * 16)
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/smoke.gdshader")
	_smoke_mm = _multi(puff, pm, SMOKE, true, true)
	_smoke_buf.resize(SMOKE * 20)
	var drop := SphereMesh.new()
	drop.radius = 0.5
	drop.height = 1.0
	drop.radial_segments = 6
	drop.rings = 3
	var wet := StandardMaterial3D.new()
	wet.vertex_color_use_as_albedo = true
	wet.roughness = 0.08
	wet.metallic = 0.3
	_drop_mm = _multi(drop, wet, DROPS, true, false)
	var shard := PrismMesh.new()
	shard.size = Vector3(1.0, 1.4, 0.25)
	var bare := StandardMaterial3D.new()
	bare.vertex_color_use_as_albedo = true
	bare.metallic = 0.8
	bare.roughness = 0.35
	_chip_mm = _multi(shard, bare, CHIPS, true, false)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.045
	noise.fractal_octaves = 3
	noise3d = NoiseTexture3D.new()
	noise3d.width = 64
	noise3d.height = 64
	noise3d.depth = 64
	noise3d.seamless = true
	noise3d.noise = noise
	for i in 4:
		blot.append(_blot_texture(i))
	glow_dot = _blot_texture(-1)
	for i in 24:
		var l := OmniLight3D.new()
		l.visible = false
		l.omni_attenuation = 1.6
		add_child(l)
		lights.append({"node": l, "life": 0.0, "max": 1.0, "energy": 0.0})
	for i in 160:
		var d := Decal.new()
		d.visible = false
		d.upper_fade = 0.01
		d.lower_fade = 0.01
		add_child(d)
		decals.append(d)

func _multi(mesh: Mesh, mat: Material, count: int, colours: bool, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colours
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	inst.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 30, 120))
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	return mm

# A ragged round splat (or, for -1, a soft dot), painted in code.
func _blot_texture(kind: int) -> ImageTexture:
	var img := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = kind + 7
	noise.frequency = 0.06
	for y in 128:
		for x in 128:
			var p := Vector2(x - 63.5, y - 63.5) / 63.5
			var r := p.length()
			var a := 0.0
			if kind < 0:
				a = pow(maxf(0.0, 1.0 - r), 2.0)
			else:
				var streak := noise.get_noise_1d(p.angle() * 40.0) * 0.5 + noise.get_noise_2d(x, y) * 0.45
				a = smoothstep(0.75, 0.25, r - streak)
				a *= smoothstep(1.0, 0.85, r)
			img.set_pixel(x, y, Color(a, a, a, a) if kind < 0 else Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# --- spawning ---

func rand_unit() -> Vector3:
	var v := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1))
	return v.normalized()

# A cone of hot metal. spread 0 is a jet, 1 is everywhere.
func spray(at: Vector3, dir: Vector3, count: int, speed: float, spread := 0.5, temp := 1.0, life := 0.7) -> void:
	for i in count:
		var d := (dir + rand_unit() * spread * randf()).normalized()
		var fast := pow(randf(), 1.7)
		sparks.add(at, d * speed * (0.15 + fast * 1.1), life * randf_range(0.25, 1.4), temp * randf_range(0.7, 1.15), 2.0)

func splash(at: Vector3, dir: Vector3, count: int, speed: float, colour := Color(0.012, 0.009, 0.006)) -> void:
	for i in count:
		var d := (dir + rand_unit() * 0.55).normalized()
		drops.add(at, d * speed * randf_range(0.15, 1.0), randf_range(0.8, 2.0), randf_range(0.008, 0.028), 0.0, colour)

func flakes(at: Vector3, dir: Vector3, count: int, speed: float, colour: Color, size := 0.018) -> void:
	for i in count:
		var d := (dir + rand_unit() * 0.8).normalized()
		chips.add(at, d * speed * randf_range(0.2, 1.0), randf_range(1.5, 5.0), size * randf_range(0.4, 1.5), randf() * TAU, colour * randf_range(0.6, 1.3))

func puff(at: Vector3, vel: Vector3, count: int, size: float, life: float, colour: Color, jitter := 0.1) -> void:
	for i in count:
		smoke.add(at + rand_unit() * jitter, vel * randf_range(0.3, 1.0) + rand_unit() * jitter * 2.0, life * randf_range(0.6, 1.3), size * randf_range(0.6, 1.4), randf(), colour)

func light(at: Vector3, colour: Color, energy: float, reach: float, life: float, shadow := false) -> void:
	var slot: Dictionary = lights[0]
	for s in lights:
		if s.life < slot.life:
			slot = s
	var l: OmniLight3D = slot.node
	l.position = at
	l.light_color = colour
	l.omni_range = reach
	l.light_energy = energy
	l.shadow_enabled = shadow
	l.light_volumetric_fog_energy = 0.35
	l.visible = true
	slot.life = life
	slot.max = life
	slot.energy = energy

func decal(at: Vector3, normal: Vector3, size: float, colour: Color, glow := 0.0) -> void:
	var d := decals[decal_at]
	decal_at = (decal_at + 1) % decals.size()
	d.texture_albedo = blot[randi() % blot.size()]
	d.texture_emission = glow_dot if glow > 0.0 else null
	d.emission_energy = glow
	d.modulate = colour
	d.size = Vector3(size, 0.08, size)
	d.global_position = at
	var up := normal.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	d.basis = Basis(side, up, side.cross(up)).rotated(up, randf() * TAU)
	d.set_meta("glow", glow)
	d.visible = true

# A streak from the muzzle to where the round ended up.
func tracer(from: Vector3, to: Vector3, colour: Color, wide: float, life: float) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(wide, wide, 1.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = colour
	var n := MeshInstance3D.new()
	n.mesh = box
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	var length := from.distance_to(to)
	if length < 0.05:
		n.queue_free()
		return
	n.look_at_from_position((from + to) / 2.0, to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT)
	n.scale = Vector3(1, 1, length)
	tracers.append({"n": n, "m": m, "life": life, "max": life, "c": colour})

# Electricity crawling between two points, redrawn jagged every frame while it lasts.
func arc(a: Vector3, b: Vector3, life: float) -> void:
	arcs.append({"a": a, "b": b, "life": life, "next": 0.0})

func muzzle(at: Vector3, dir: Vector3, power: float) -> void:
	light(at + dir * 0.15, Color(1.0, 0.62, 0.28), 3.0 * power, 5.0 * power, 0.07, power > 1.2)
	tracer(at, at + dir * 0.28 * power, Color(6.0, 3.4, 1.2, 1.0), 0.05 * power, 0.04)
	for i in 3:
		var side := rand_unit()
		side = (side - dir * side.dot(dir)).normalized()
		tracer(at, at + (dir * 0.3 + side * 0.9).normalized() * 0.16 * power, Color(4.0, 1.8, 0.5, 1.0), 0.018 * power, 0.035)
	spray(at, dir, int(8 * power), 9.0 * power, 0.35, 0.9, 0.15)
	puff(at + dir * 0.1, dir * 1.6, 2, 0.16 * power, 0.9, Color(0.45, 0.43, 0.4, 0.16), 0.03)

func explode(at: Vector3, radius: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/fireball.gdshader")
	m.set_shader_parameter("noise_tex", noise3d)
	m.set_shader_parameter("size", radius)
	m.set_shader_parameter("seed", randf() * 7.0)
	m.render_priority = 2
	var box := BoxMesh.new()
	box.size = Vector3.ONE * radius * 2.6
	var ball := MeshInstance3D.new()
	ball.mesh = box
	ball.material_override = m
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	ball.global_position = at + Vector3(0, radius * 0.25, 0)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/shock.gdshader")
	sm.render_priority = 1
	var globe := SphereMesh.new()
	globe.radius = 1.0
	globe.height = 2.0
	var shock := MeshInstance3D.new()
	shock.mesh = globe
	shock.material_override = sm
	shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shock)
	shock.global_position = at
	blasts.append({"ball": ball, "m": m, "shock": shock, "sm": sm, "age": 0.0, "r": radius})
	light(at + Vector3(0, 0.6, 0), Color(1.0, 0.5, 0.18), 9.0, radius * 6.0, 0.75, true)
	light(at + Vector3(0, 0.3, 0), Color(1.0, 0.88, 0.65), 10.0, radius * 3.5, 0.1)
	spray(at, Vector3.UP, 500, 17.0, 1.0, 1.15, 1.1)
	spray(at, Vector3.UP, 90, 7.0, 0.8, 1.0, 2.8)
	flakes(at, Vector3.UP, 110, 11.0, Color(0.12, 0.11, 0.1), 0.035)
	# Dust kicked out flat along the floor.
	for i in 40:
		var a := TAU * i / 40.0
		smoke.add(Vector3(at.x, 0.15, at.z), Vector3(cos(a), 0.05, sin(a)) * randf_range(5.0, 9.0), randf_range(1.2, 2.2), randf_range(0.5, 1.1), randf(), Color(0.2, 0.17, 0.14, 0.4))
	puff(at + Vector3(0, 0.7, 0), Vector3(0, 0.7, 0), 26, radius * 0.34, 4.0, Color(0.03, 0.028, 0.027, 0.38), radius * 0.45)
	decal(Vector3(at.x, 0.0, at.z), Vector3.UP, radius * 2.2, Color(0.005, 0.004, 0.003, 0.95))
	decal(Vector3(at.x, 0.0, at.z), Vector3.UP, radius * 0.9, Color(1.0, 0.3, 0.05, 0.5), 1.5)

# --- simulation ---

func _process(delta: float) -> void:
	now += delta
	_sparks(delta)
	_drops(delta)
	_chips(delta)
	_smoke(delta)
	for s in lights:
		if s.life > 0.0:
			s.life -= delta
			var k := maxf(s.life / s.max, 0.0)
			s.node.light_energy = s.energy * k * k
			if s.life <= 0.0:
				s.node.visible = false
	for d in decals:
		if d.visible and d.emission_energy > 0.01:
			d.emission_energy *= exp(-delta * 0.9)
			if d.emission_energy <= 0.05 and d.get_meta("glow") > 0.0:
				d.modulate = Color(0.01, 0.008, 0.006, d.modulate.a)
	for i in range(tracers.size() - 1, -1, -1):
		var t: Dictionary = tracers[i]
		t.life -= delta
		if t.life <= 0.0:
			t.n.queue_free()
			tracers.remove_at(i)
		else:
			t.m.albedo_color = Color(t.c.r, t.c.g, t.c.b, t.life / t.max)
	for i in range(arcs.size() - 1, -1, -1):
		var e: Dictionary = arcs[i]
		e.life -= delta
		e.next -= delta
		if e.life <= 0.0:
			arcs.remove_at(i)
			continue
		if e.next <= 0.0:
			e.next = 0.035
			var from: Vector3 = e.a
			for k in 6:
				var to: Vector3 = e.a.lerp(e.b, (k + 1) / 6.0) + (rand_unit() * 0.07 if k < 5 else Vector3.ZERO)
				tracer(from, to, Color(0.6, 1.8, 5.0, 1.0), 0.004, 0.04)
				from = to
			if randf() < 0.5:
				spray(e.b, rand_unit(), 3, 4.0, 1.0, 1.1, 0.25)
	for i in range(blasts.size() - 1, -1, -1):
		var b: Dictionary = blasts[i]
		b.age += delta
		var k: float = b.age / 2.4
		b.m.set_shader_parameter("age", k)
		var sk: float = b.age / 0.32
		b.shock.scale = Vector3.ONE * (0.3 + b.r * 3.0 * (1.0 - pow(1.0 - minf(sk, 1.0), 2.0)))
		b.sm.set_shader_parameter("age", minf(sk, 1.0))
		b.shock.visible = sk < 1.0
		if k >= 1.0:
			b.ball.queue_free()
			b.shock.queue_free()
			blasts.remove_at(i)

func _sparks(delta: float) -> void:
	var p := sparks
	var i := 0
	var drag := exp(-delta * 1.4)
	while i < p.n:
		p.life[i] -= delta
		if p.life[i] <= 0.0:
			p.kill(i)
			continue
		var v := p.vel[i] * drag
		v.y -= 9.8 * delta
		var q := p.pos[i] + v * delta
		if q.y < 0.005 and v.y < 0.0:
			q.y = 0.005
			v = Vector3(v.x * 0.55, -v.y * randf_range(0.2, 0.5), v.z * 0.55)
			# A hard landing breaks it into smaller ones.
			if p.b[i] > 0.0 and v.y > 0.6 and randf() < 0.4:
				p.b[i] -= 1.0
				p.add(q, v + Vector3(randf_range(-1.5, 1.5), randf_range(0.2, 1.2), randf_range(-1.5, 1.5)), p.life[i] * 0.6, p.a[i] * 0.85, 0.0)
		p.pos[i] = q
		p.vel[i] = v
		i += 1
	var buf := _spark_buf
	for k in p.n:
		var o := k * 16
		var q := p.pos[k]
		var v := p.vel[k]
		buf[o] = 1.0; buf[o + 3] = q.x; buf[o + 5] = 1.0; buf[o + 7] = q.y; buf[o + 10] = 1.0; buf[o + 11] = q.z
		buf[o + 12] = v.x; buf[o + 13] = v.y; buf[o + 14] = v.z
		buf[o + 15] = p.a[k] * sqrt(p.life[k] / p.max_life[k])
	RenderingServer.multimesh_set_buffer(_spark_mm.get_rid(), buf)
	_spark_mm.visible_instance_count = p.n

func _drops(delta: float) -> void:
	var p := drops
	var i := 0
	while i < p.n:
		p.life[i] -= delta
		var v := p.vel[i]
		v.y -= 9.8 * delta
		var q := p.pos[i] + v * delta
		if q.y < 0.005:
			if randf() < 0.35:
				decal(Vector3(q.x, 0.0, q.z), Vector3.UP, p.a[i] * randf_range(5.0, 14.0), Color(p.col[i].r, p.col[i].g, p.col[i].b, 0.92))
			p.kill(i)
			continue
		if p.life[i] <= 0.0:
			p.kill(i)
			continue
		p.pos[i] = q
		p.vel[i] = v
		var dir := v.normalized()
		var side := dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT).normalized()
		var stretch := 1.0 + minf(v.length() * 0.35, 3.0)
		var s := p.a[i]
		_drop_mm.set_instance_transform(i, Transform3D(Basis(side * s, dir * s * stretch, side.cross(dir) * s), q))
		_drop_mm.set_instance_color(i, p.col[i])
		i += 1
	_drop_mm.visible_instance_count = p.n

func _chips(delta: float) -> void:
	var p := chips
	var i := 0
	while i < p.n:
		p.life[i] -= delta
		if p.life[i] <= 0.0:
			p.kill(i)
			continue
		var v := p.vel[i]
		var q := p.pos[i]
		var s := p.a[i]
		if v.length_squared() > 0.0:
			v.y -= 9.8 * delta
			q += v * delta
			p.b[i] += delta * v.length() * 3.0
			if q.y < s * 0.15:
				q.y = s * 0.15
				v = Vector3(v.x * 0.5, -v.y * 0.3, v.z * 0.5)
				if v.length() < 0.5:
					v = Vector3.ZERO
			p.pos[i] = q
			p.vel[i] = v
		var spin := p.b[i]
		var basis := Basis.from_euler(Vector3(spin if v != Vector3.ZERO else PI / 2.0, spin * 0.7, 0.0 if v == Vector3.ZERO else spin * 1.3))
		_chip_mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * s * minf(p.life[i] * 2.0, 1.0)), q))
		_chip_mm.set_instance_color(i, p.col[i])
		i += 1
	_chip_mm.visible_instance_count = p.n

func _smoke(delta: float) -> void:
	var p := smoke
	var i := 0
	var drag := exp(-delta * 2.2)
	while i < p.n:
		p.life[i] -= delta
		if p.life[i] <= 0.0:
			p.kill(i)
			continue
		var v := p.vel[i] * drag
		v.y += 0.25 * delta
		p.vel[i] = v
		p.pos[i] += v * delta
		i += 1
	var buf := _smoke_buf
	for k in p.n:
		var o := k * 20
		var q := p.pos[k]
		var c := p.col[k]
		var age := 1.0 - p.life[k] / p.max_life[k]
		buf[o] = 1.0; buf[o + 3] = q.x; buf[o + 5] = 1.0; buf[o + 7] = q.y; buf[o + 10] = 1.0; buf[o + 11] = q.z
		buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = c.a
		buf[o + 16] = age; buf[o + 17] = p.a[k] * (0.6 + age * 1.4); buf[o + 18] = p.b[k]; buf[o + 19] = 0.0
	RenderingServer.multimesh_set_buffer(_smoke_mm.get_rid(), buf)
	_smoke_mm.visible_instance_count = p.n
