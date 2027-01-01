extends Node3D
# Pooled effects: sparks, chunks, shell casings, flashes, marks on the floor.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")

const MAX_PARTS := 1400
const MAX_MARKS := 140
const MAX_LIGHTS := 10

# Each particle: pos, vel, life, max, size, color, gravity, drag, stretch
var sparks: Array = []
var chunks: Array = []
var spark_mm: MultiMesh
var chunk_mm: MultiMesh
var marks: Array[MeshInstance3D] = []
var mark_next := 0
var lights: Array = []
var flashes: Array = []
var puffs: Array = []
var blob_tex: Texture2D
var sfx: Node

func _ready() -> void:
	blob_tex = B.blob(0.35)
	spark_mm = _pool(Vector3(0.06, 0.06, 0.3), true)
	chunk_mm = _pool(Vector3(0.14, 0.14, 0.14), false)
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
	for i in count:
		var d := (dir + Vector3(randf_range(-cone, cone), randf_range(-cone * 0.4, cone), randf_range(-cone, cone))).normalized()
		_add(sparks, pos, d * speed * randf_range(0.35, 1.2), life * randf_range(0.5, 1.4), randf_range(0.6, 1.4), color, 14.0, 3.0, 1.6)

func gibs(pos: Vector3, dir: Vector3, color: Color, count: int, speed := 7.0) -> void:
	for i in count:
		var d := Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) + dir * 0.9
		_add(chunks, pos, d * speed * randf_range(0.3, 1.0), randf_range(1.2, 3.0), randf_range(0.7, 2.0), color * randf_range(0.7, 1.2), 22.0, 0.6)

func shell(pos: Vector3, dir: Vector3, big := false) -> void:
	var color := Color(0.8, 0.15, 0.08) if big else Color(0.95, 0.68, 0.22)
	var vel := dir * randf_range(2.0, 4.0) + Vector3.UP * randf_range(2.5, 4.5)
	_add(chunks, pos, vel, 3.5, 0.75 if big else 0.55, color, 20.0, 0.8, 2.2)

func light(pos: Vector3, color: Color, energy: float, reach: float, life: float) -> void:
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
	var n := B.node(self, quad, m, pos)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flashes.append({"n": n, "m": m, "life": life, "max": life, "grow": grow, "a": color.a})

func mark(pos: Vector3, color: Color, size: float) -> void:
	var m := marks[mark_next]
	mark_next = (mark_next + 1) % marks.size()
	m.position = Vector3(pos.x, 0.012 + mark_next * 0.00008, pos.z)
	m.rotation.y = randf() * TAU
	m.scale = Vector3(size * randf_range(0.7, 1.3), 1.0, size * randf_range(0.7, 1.3))
	(m.material_override as StandardMaterial3D).albedo_color = color
	m.visible = true

# Slow grey puffs that hang and drift: gun smoke, dust, burning wreckage.
func smoke(pos: Vector3, size: float, life: float, color := Color(0.35, 0.38, 0.45, 0.2)) -> void:
	if puffs.size() > 60:
		puffs[0].n.queue_free()
		puffs.remove_at(0)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m := B.unshaded(color, false, blob_tex)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	var n := B.node(self, quad, m, pos)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.append({"n": n, "m": m, "life": life, "max": life, "a": color.a, "v": Vector3(randf_range(-0.3, 0.3), 0.35, randf_range(-0.3, 0.3))})

# A hit on hard metal: a fan of bouncing sparks, a flicker of light and a wisp of smoke.
func sparks_hit(pos: Vector3, back: Vector3, count: int) -> void:
	spray(pos, back, Color(1.0, 0.72, 0.3), count, 12.0, 0.9, 0.35)
	spray(pos, back + Vector3.UP, Color(1.0, 0.95, 0.8), count / 3, 7.0, 0.6, 0.6)
	flash(pos, Color(1.0, 0.7, 0.35), 0.7, 0.08)
	light(pos + back * 0.3, Color(1.0, 0.62, 0.25), 1.6, 4.0, 0.09)
	if randf() < 0.35:
		smoke(pos, 0.7, 0.9)

func explosion(pos: Vector3, radius: float) -> void:
	for i in 7:
		smoke(pos + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)), radius, randf_range(1.6, 3.2), Color(0.12, 0.11, 0.11, 0.55))
	flash(pos, Color(1.0, 0.75, 0.35), radius * 2.2, 0.22, 0.9)
	flash(pos, Color(1.0, 0.35, 0.1, 0.8), radius * 3.0, 0.45, 0.7)
	light(pos + Vector3.UP, Color(1.0, 0.55, 0.2), 7.0, radius * 3.5, 0.5)
	spray(pos, Vector3.UP, Color(1.0, 0.65, 0.2), 60, 18.0, 1.6, 0.45)
	gibs(pos, Vector3.ZERO, Color(0.18, 0.16, 0.15), 18, 9.0)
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
	for i in range(puffs.size() - 1, -1, -1):
		var s: Dictionary = puffs[i]
		s.life -= delta
		if s.life <= 0.0:
			s.n.queue_free()
			puffs.remove_at(i)
			continue
		var age: float = 1.0 - s.life / s.max
		s.n.position += s.v * delta
		s.n.scale = Vector3.ONE * (0.5 + age * 1.3)
		s.m.albedo_color.a = s.a * (1.0 - age) * minf(1.0, age * 10.0)
	for i in range(flashes.size() - 1, -1, -1):
		var f: Dictionary = flashes[i]
		f.life -= delta
		if f.life <= 0.0:
			f.n.queue_free()
			flashes.remove_at(i)
			continue
		var k: float = f.life / f.max
		f.n.scale = Vector3.ONE * (1.0 + (1.0 - k) * f.grow)
		f.m.albedo_color.a = f.a * k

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
		if streak and vel.length() > 0.5:
			basis = Basis.looking_at(vel.normalized(), Vector3.UP if absf(vel.normalized().y) < 0.98 else Vector3.RIGHT)
			basis = basis.scaled_local(Vector3(p.size, p.size, p.size * p.s * clampf(vel.length() * 0.08, 0.3, 2.0)))
		else:
			var rest: bool = p.p.y <= 0.07 and absf(vel.y) < 0.4
			var roll: float = 0.0 if rest else float(p.spin) + p.life * 14.0
			basis = Basis.from_euler(Vector3(roll, p.spin, roll * 0.5)).scaled_local(Vector3(p.size, p.size, p.size * p.s) * minf(1.0, k * 5.0))
		mm.set_instance_transform(j, Transform3D(basis, p.p))
		var c: Color = p.c
		if streak:
			c.a = k
		mm.set_instance_color(j, c)
