extends Node3D
# Pooled effects: sparks, chunks, shell casings, flashes, marks on the floor.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")

const MAX_PARTS := 1400
const MAX_MARKS := 140
const MAX_LIGHTS := 16

# Each particle: pos, vel, life, max, size, color, gravity, drag, stretch
var _arc_mesh: BoxMesh
var sparks: Array = []
var chunks: Array = []
var spark_mm: MultiMesh
var chunk_mm: MultiMesh
var marks: Array[MeshInstance3D] = []
var mark_next := 0
var lights: Array = []
var flashes: Array = []
var blob_tex: Texture2D
var sfx: Node

func _ready() -> void:
	blob_tex = B.blob(0.35)
	spark_mm = _pool(Vector3.ONE, true)
	chunk_mm = _pool(Vector3(0.1, 0.06, 0.08), false)
	for i in MAX_MARKS:
		var quad := PlaneMesh.new()
		quad.size = Vector2.ONE
		var m := B.node(self, quad, B.unshaded(Color(0, 0, 0, 0.5), false, blob_tex), Vector3(0, -5, 0))
		m.visible = false
		marks.append(m)
	for i in MAX_LIGHTS:
		var l := B.lamp(self, Color.WHITE, 0.0, 6.0, Vector3(0, -20, 0))
		l.visible = false
		lights.append({"node": l, "life": 0.0, "max": 1.0, "energy": 0.0})

func _pool(size: Vector3, glowing: bool) -> MultiMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	if glowing:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		m.roughness = 0.5
		m.metallic = 0.3
	mesh.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = MAX_PARTS
	mm.visible_instance_count = 0
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.custom_aabb = AABB(Vector3(-100, -10, -100), Vector3(200, 40, 200))
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	return mm

func _add(list: Array, pos: Vector3, vel: Vector3, life: float, size: float, color: Color, gravity: float, drag: float, stretch := 1.0) -> void:
	if list.size() >= MAX_PARTS:
		list.pop_front()
	list.append({"p": pos, "v": vel, "life": life, "max": life, "size": size, "c": color, "g": gravity, "d": drag, "s": stretch, "spin": randf() * TAU})

func spray(pos: Vector3, dir: Vector3, color: Color, count: int, speed: float, cone := 0.7, life := 0.25) -> void:
	life *= float(T.v.spark_life) * 1.25
	for i in roundi(count * 1.8 * float(T.v.sparks)):
		var d := (dir + Vector3(randf_range(-cone, cone), randf_range(-cone * 0.4, cone), randf_range(-cone, cone))).normalized()
		_add(sparks, pos, d * speed * randf_range(0.15, 1.3), life * randf_range(0.3, 1.0) * (3.0 if randf() < 0.12 else 1.0), randf_range(0.5, 1.2), color, 15.0, 2.2)

func gibs(pos: Vector3, dir: Vector3, color: Color, count: int, speed := 7.0) -> void:
	for i in count:
		var d := Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) + dir * 0.9
		_add(chunks, pos, d * speed * randf_range(0.3, 1.0), randf_range(1.2, 3.0), randf_range(0.4, 1.5), color * randf_range(0.7, 1.2), 22.0, 0.6)

# Black drops of oil. They do not glow: only the light shows them.
func oil(pos: Vector3, dir: Vector3, count: int, speed: float, cone := 0.8) -> void:
	for i in count:
		var d := (dir + Vector3(randf_range(-cone, cone), randf_range(-cone * 0.3, cone), randf_range(-cone, cone))).normalized()
		_add(chunks, pos, d * speed * randf_range(0.2, 1.1), randf_range(0.3, 0.9), randf_range(0.2, 0.55), Color(0.014, 0.012, 0.01), 18.0, 1.2, 2.5)

# Bits of a broken material. stretch makes splinters and shards.
func debris(pos: Vector3, dir: Vector3, color: Color, count: int, speed: float, size: float, stretch := 1.0) -> void:
	for i in roundi(count * float(T.v.debris)):
		var d := Vector3(randf_range(-1, 1), randf_range(0.1, 1.1), randf_range(-1, 1)) + dir * 0.8
		var from := pos + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.2, 0.2))
		_add(chunks, from, d * speed * randf_range(0.2, 1.0), randf_range(1.5, 4.5), size * randf_range(0.3, 1.0), color * randf_range(0.65, 1.1), 20.0, 0.8, stretch)

func shell(pos: Vector3, dir: Vector3, big := false) -> void:
	var color := Color(0.8, 0.15, 0.08) if big else Color(0.95, 0.68, 0.22)
	var vel := dir * randf_range(2.0, 4.0) + Vector3.UP * randf_range(2.5, 4.5)
	_add(chunks, pos, vel, 3.5, 0.55 if big else 0.34, color * 0.7, 20.0, 0.8, 2.4)

# Phones go without flashes of light.
var dark := false

func light(pos: Vector3, color: Color, energy: float, reach: float, life: float) -> void:
	if dark:
		return
	var slot: Dictionary = lights[0]
	for s in lights:
		if s.life < slot.life:
			slot = s
	var l: OmniLight3D = slot.node
	l.position = pos
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	l.visible = true
	slot.life = life
	slot.max = life
	slot.energy = energy

# A glowing ball that swells and fades: muzzle flashes, impacts, explosions.
func flash(pos: Vector3, color: Color, size: float, life: float, grow := 0.6) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m := B.unshaded(color, true, blob_tex)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	if size > 1.2 and not dark:
		# Fades where it meets the floor instead of being cut off in a straight line.
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = size * 0.35
	var n := B.node(self, quad, m, pos)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flashes.append({"n": n, "m": m, "life": life, "max": life, "grow": grow, "a": color.a})

# A jagged spark between two points that flickers out.
func arc(a: Vector3, b: Vector3, life := 0.1, wide := 0.03) -> void:
	if _arc_mesh == null:
		_arc_mesh = BoxMesh.new()
		_arc_mesh.size = Vector3(1, 1, 1)
		_arc_mesh.material = B.unshaded(Color(1.6, 2.6, 4.0), true)
	var count := clampi(int(a.distance_to(b) / 0.3), 2, 12)
	var from := a
	var bolt := Node3D.new()
	add_child(bolt)
	for i in count:
		var to := a.lerp(b, float(i + 1) / count)
		if i < count - 1:
			to += Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 1)) * 0.16
		var n := B.node(bolt, _arc_mesh, null, (from + to) / 2.0)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if from.distance_to(to) > 0.01:
			n.look_at_from_position((from + to) / 2.0, to, Vector3.UP if absf((to - from).normalized().y) < 0.95 else Vector3.RIGHT)
		n.scale = Vector3(wide, wide, from.distance_to(to))
		from = to
	light((a + b) / 2.0, Color(0.5, 0.8, 1.0), 2.5, 4.0, life)
	get_tree().create_timer(life).timeout.connect(bolt.queue_free)

# A soft puff that swells, lifts and thins out.
func smoke(pos: Vector3, size: float, life: float, color := Color(0.16, 0.16, 0.18, 0.4)) -> void:
	color.a = minf(1.0, color.a * float(T.v.smoke))
	if color.a <= 0.0:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m := B.unshaded(color, false, blob_tex)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	if size > 1.2 and not dark:
		# Fades where it meets the floor instead of being cut off in a straight line.
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = size * 0.35
	var n := B.node(self, quad, m, pos)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flashes.append({"n": n, "m": m, "life": life, "max": life, "grow": 1.8, "a": color.a, "rise": 0.6})

# A bullet striking metal: a shower of sparks, a few that linger, smoke and a blink of light.
func impact(at: Vector3, back: Vector3, heavy := true) -> void:
	spray(at, back, Color(1.0, 0.7, 0.25), 18 if heavy else 7, 13.0, 0.9, 0.3)
	spray(at, back + Vector3.UP, Color(1.0, 0.5, 0.1), 5 if heavy else 2, 6.0, 0.8, 0.9)
	flash(at, Color(1.0, 0.7, 0.35, 0.8), 0.26, 0.05)
	if heavy or randf() < 0.4:
		smoke(at + back * 0.2, 0.5, 0.8)
		light(at + back * 0.3, Color(1.0, 0.55, 0.2), 3.2, 4.5, 0.12)

# A ragged star of flame at the barrel, gone in a blink.
func muzzle(pos: Vector3, dir: Vector3, big: bool, tint := Color(1.0, 0.62, 0.22)) -> void:
	var base := Basis.looking_at(dir)
	var length := (1.0 if big else 0.6) * randf_range(0.75, 1.25)
	var spikes := [[dir, length, 0.075]]
	for i in (6 if big else 4):
		var a := TAU * i / (6.0 if big else 4.0) + randf() * 0.9
		var out: Vector3 = (dir * randf_range(0.6, 1.4) + base.x * cos(a) + base.y * sin(a) * 0.6).normalized()
		spikes.append([out, length * randf_range(0.3, 0.65), 0.035])
	for s in spikes:
		var mesh := PrismMesh.new()
		mesh.size = Vector3(s[2] * (1.8 if big else 1.0), s[1], 0.012)
		var m := B.unshaded(Color(tint.r * 3.5, tint.g * 3.5, tint.b * 3.5), true)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var n := B.node(self, mesh, m, pos + s[0] * s[1] * 0.5)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The prism points up its own Y, so turn Y along the spike.
		n.basis = Basis(Quaternion(Vector3.UP, s[0]))
		flashes.append({"n": n, "m": m, "life": 0.045, "max": 0.045, "grow": 0.25, "a": 1.0})
	flash(pos, Color(tint.r, tint.g, tint.b, 0.7), 0.75 if big else 0.4, 0.04, 0.2)
	if big or randf() < 0.3:
		smoke(pos + dir * 0.3, 0.55 if big else 0.3, 0.7, Color(0.3, 0.3, 0.32, 0.22))

func mark(pos: Vector3, color: Color, size: float) -> void:
	var m := marks[mark_next]
	mark_next = (mark_next + 1) % marks.size()
	m.position = Vector3(pos.x, 0.012 + mark_next * 0.00008, pos.z)
	m.rotation.y = randf() * TAU
	m.scale = Vector3(size * randf_range(0.7, 1.3), 1.0, size * randf_range(0.7, 1.3))
	(m.material_override as StandardMaterial3D).albedo_color = color
	m.visible = true

func explosion(pos: Vector3, radius: float) -> void:
	flash(pos, Color(1.0, 0.75, 0.35), radius * 2.2, 0.22, 0.9)
	flash(pos, Color(1.0, 0.35, 0.1, 0.8), radius * 3.0, 0.45, 0.7)
	light(pos + Vector3.UP, Color(1.0, 0.55, 0.2), 7.0, radius * 3.5, 0.5)
	spray(pos, Vector3.UP, Color(1.0, 0.65, 0.2), 60, 18.0, 1.6, 0.45)
	gibs(pos, Vector3.ZERO, Color(0.18, 0.16, 0.15), 18, 9.0)
	for i in 6:
		smoke(pos + Vector3(randf_range(-1, 1), randf_range(0.0, 0.8), randf_range(-1, 1)) * radius * 0.4, radius * 0.7, randf_range(1.0, 2.2))
	mark(pos, Color(0.02, 0.015, 0.01, 0.85), radius * 1.6)
	sfx.play("boom", 2.0, 1.0, 0.1, 40)

func _process(delta: float) -> void:
	_step(sparks, spark_mm, delta, true)
	_step(chunks, chunk_mm, delta, false)
	for s in lights:
		if s.life > 0.0:
			s.life -= delta
			var l: OmniLight3D = s.node
			l.light_energy = s.energy * clampf(s.life / s.max, 0.0, 1.0)
			l.visible = s.life > 0.0
	for i in range(flashes.size() - 1, -1, -1):
		var f: Dictionary = flashes[i]
		f.life -= delta
		if f.life <= 0.0:
			f.n.queue_free()
			flashes.remove_at(i)
			continue
		var k: float = f.life / f.max
		f.n.scale = f.n.scale if f.n.mesh is PrismMesh else Vector3.ONE * (1.0 + (1.0 - k) * f.grow)
		f.m.albedo_color.a = f.a * k
		f.n.position.y += f.get("rise", 0.0) * delta

func _step(list: Array, mm: MultiMesh, delta: float, streak: bool) -> void:
	var i := list.size() - 1
	while i >= 0:
		var p: Dictionary = list[i]
		p.life -= delta
		if p.life <= 0.0:
			list.remove_at(i)
			i -= 1
			continue
		p.v.y -= p.g * delta
		p.v *= maxf(0.0, 1.0 - p.d * delta)
		p.p += p.v * delta
		if p.p.y < 0.05:
			p.p.y = 0.05
			p.v.y = -p.v.y * 0.35
			p.v.x *= 0.65
			p.v.z *= 0.65
		i -= 1
	mm.visible_instance_count = list.size()
	for j in list.size():
		var p: Dictionary = list[j]
		var k: float = clampf(p.life / p.max, 0.0, 1.0)
		var basis: Basis
		var vel: Vector3 = p.v
		if streak:
			# A hair-thin line as long as the spark travels in a blink, so slow ones are just dots.
			var fast := vel.length()
			var way := vel / fast if fast > 0.05 else Vector3.FORWARD
			var thin: float = 0.011 * p.size * float(T.v.spark_size)
			basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
			basis = basis.scaled_local(Vector3(thin, thin, maxf(thin, fast * 0.022 * p.size * float(T.v.spark_size))))
		else:
			var rest: bool = p.p.y <= 0.07 and absf(vel.y) < 0.4
			var roll: float = 0.0 if rest else float(p.spin) + p.life * 14.0
			basis = Basis.from_euler(Vector3(roll, p.spin, roll * 0.5)).scaled_local(Vector3(p.size, p.size, p.size * p.s) * minf(1.0, k * 5.0))
		mm.set_instance_transform(j, Transform3D(basis, p.p))
		var c: Color = p.c
		if streak:
			# Sparks start white-hot and cool to a dull red.
			var heat := clampf((k - 0.65) / 0.35, 0.0, 1.0)
			c = c.lerp(Color(1.0, 0.95, 0.85), heat * 0.8).lerp(Color(c.r, c.g * 0.25, c.b * 0.2), clampf(1.0 - k * 2.0, 0.0, 1.0)) * 6.0
			c.a = minf(1.0, k * 1.6)
		mm.set_instance_color(j, c)
