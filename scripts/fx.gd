extends Node3D
# Pooled effects: sparks, chunks, shell casings, flashes, marks on the floor.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const Boom := preload("res://scripts/boom.gd")

const MAX_PARTS := 1400
const MAX_MARKS := 140
const MAX_LIGHTS := 16
const MAX_LITTER := 700
const MAX_SCORCH := 14
const MAX_BOLTS := 48
const MAX_PITS := 260
# The kinds of mark pit.gdshader draws, and how many bits of a blast go looking for a wall.
const STONY := 0
const METAL := 1
const WOOD := 2
const SOOT := 3
const PEPPER := 22
const View := preload("res://scripts/blast_view.gd")
const Puffs := preload("res://scripts/puffs.gd")
const Shards := preload("res://scripts/shards.gd")

# Each particle: pos, vel, life, max, size, color, gravity, drag, stretch
var _bolts: Array[Dictionary] = []
var chunks: Array = []
# Sparks without the simulated air: set going here, and flown by shaders/spark.gdshader.
var spark_mm: MultiMesh
var spark_look: ShaderMaterial
var _spark_next := 0
var _sparks_till := 0.0
var chunk_mm: MultiMesh
var marks: Array[MeshInstance3D] = []
var mark_next := 0
var lights: Array = []
var flashes: Array = []
var blob_tex: Texture2D
var sfx: Node
# The simulated air (wind.gd), on machines that can run it. Without it the plain effects below are used.
var air: Node3D
# Broken bits that tumble, then lie where they stop until the next blast kicks them up.
var rocks: Array = []
var rock_mm: MultiMesh
var litter: Array = []
# Where each of them lies, far below the floor if there is none: quick to go through as a front passes.
var _litter_at := PackedVector3Array()
var litter_mm: MultiMesh
var _litter_next := 0
var scorches: Array[Dictionary] = []
var _scorch_next := 0
# Holes, dents and soot on walls and cover. They stay until newer ones take their place.
var pit_mm: MultiMesh
var _pits: Array = []
var _pit_next := 0
# Pressure fronts on the move. `on_front` is called as each one grows: the wave, how far it was, how far it is.
var waves: Array = []
var view: CanvasLayer
var puffs: Puffs                 # smoke for when there is no simulated air
var shards: Shards               # broken glass and splinters
var rubble: Node3D               # broken concrete that falls; the level sets it
var on_front := Callable()
# The level, for its walls, low cover and gaps.
var ground: Node
var _tops := PackedByteArray()
var _tops_wide := 0
var _tops_at := -1.0
var _clock := 0.0
var _soon: Array = []

func _ready() -> void:
	blob_tex = B.blob(0.35)
	_spark_pool()
	chunk_mm = _pool(Vector3(0.1, 0.06, 0.08))
	rock_mm = _pool(Vector3.ONE, _rock())
	litter_mm = _pool(Vector3.ONE, _rock())
	litter_mm.instance_count = MAX_LITTER
	litter.resize(MAX_LITTER)
	_litter_at.resize(MAX_LITTER)
	_litter_at.fill(Vector3(0, -999, 0))
	var face := QuadMesh.new()
	face.size = Vector2.ONE
	var hurt := ShaderMaterial.new()
	hurt.shader = preload("res://shaders/pit.gdshader")
	face.material = hurt
	pit_mm = MultiMesh.new()
	pit_mm.transform_format = MultiMesh.TRANSFORM_3D
	pit_mm.use_custom_data = true
	pit_mm.mesh = face
	pit_mm.instance_count = MAX_PITS
	pit_mm.visible_instance_count = 0
	_pits.resize(MAX_PITS)
	var all := MultiMeshInstance3D.new()
	all.multimesh = pit_mm
	all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	all.custom_aabb = AABB(Vector3(-60, -1, -60), Vector3(120, 6, 120))
	add_child(all)
	view = View.new()
	add_child(view)
	puffs = Puffs.new()
	add_child(puffs)
	shards = Shards.new()
	add_child(shards)
	for i in MAX_SCORCH:
		var flat := PlaneMesh.new()
		flat.size = Vector2.ONE
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/scorch.gdshader")
		var n := B.node(self, flat, paint, Vector3(0, -5, 0))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		scorches.append({"n": n, "m": paint, "hot": 0.0})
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

# One broken lump: a twenty-sided ball with its corners knocked about and flat faces, a bit wider than it is tall.
func _rock() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var g := (1.0 + sqrt(5.0)) / 2.0
	var at := PackedVector3Array()
	for c: Vector3 in [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g),
			Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]:
		at.append(c.normalized() * rng.randf_range(0.6, 1.25) * Vector3(0.052, 0.034, 0.044))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
			[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]:
		var n := (at[f[2]] - at[f[0]]).cross(at[f[1]] - at[f[0]]).normalized()
		for i: int in f:
			st.set_normal(n)
			st.add_vertex(at[i])
	return st.commit()

func _spark_pool() -> void:
	var face := QuadMesh.new()
	spark_look = ShaderMaterial.new()
	spark_look.shader = preload("res://shaders/spark.gdshader")
	spark_look.render_priority = 25
	face.material = spark_look
	spark_mm = MultiMesh.new()
	spark_mm.transform_format = MultiMesh.TRANSFORM_3D
	spark_mm.use_colors = true
	spark_mm.mesh = face
	spark_mm.instance_count = MAX_PARTS
	spark_mm.visible_instance_count = 0
	var all := MultiMeshInstance3D.new()
	all.multimesh = spark_mm
	all.custom_aabb = AABB(Vector3(-100, -10, -100), Vector3(200, 40, 200))
	all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(all)

func _spark(pos: Vector3, vel: Vector3, life: float, size: float, color: Color, gravity := 15.0, drag := 2.2) -> void:
	spark_mm.set_instance_transform(_spark_next, Transform3D(Basis(vel, Vector3(_clock, life, size), Vector3(gravity, drag, randf())), pos))
	spark_mm.set_instance_color(_spark_next, color)
	_spark_next = (_spark_next + 1) % MAX_PARTS
	spark_mm.visible_instance_count = maxi(spark_mm.visible_instance_count, _spark_next if _spark_next else MAX_PARTS)
	_sparks_till = maxf(_sparks_till, _clock + life)

func _pool(size: Vector3, shape: Mesh = null) -> MultiMesh:
	var mesh: Mesh = shape
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = size
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.5 if shape == null else 0.9
	m.metallic = 0.3 if shape == null else 0.0
	if shape:
		shape.surface_set_material(0, m)
	else:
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
	if air:
		# Orange and white ones are hot metal and take their colour from how hot they are. Blue ones are electricity.
		var cold := color.b > color.r + 0.1
		air.sparks(pos, dir, roundi(count * 0.75), speed * 1.25, cone * 0.8, life * 2.0, 0.95 if cold else clampf(0.75 + speed * 0.05, 0.9, 1.6), color if cold else Color.WHITE)
		return
	life *= float(T.v.spark_life) * 1.25
	for i in roundi(count * 1.8 * float(T.v.sparks)):
		var d := (dir + Vector3(randf_range(-cone, cone), randf_range(-cone * 0.4, cone), randf_range(-cone, cone))).normalized()
		_spark(pos, d * speed * randf_range(0.15, 1.3), life * randf_range(0.3, 1.0) * (3.0 if randf() < 0.12 else 1.0), randf_range(0.5, 1.2), color)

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
		_add(rocks, from, d * speed * randf_range(0.2, 1.0), 6.0, size * randf_range(0.3, 1.0), color * randf_range(0.65, 1.1), 20.0, 0.6, minf(stretch, 3.0))

func shell(pos: Vector3, dir: Vector3, big := false) -> void:
	var color := Color(0.8, 0.15, 0.08) if big else Color(0.95, 0.68, 0.22)
	var vel := dir * randf_range(2.0, 4.0) + Vector3.UP * randf_range(2.5, 4.5)
	_add(chunks, pos, vel, 3.5, 0.55 if big else 0.34, color * 0.7, 20.0, 0.8, 2.4)

# Phones go without flashes of light.
var dark := false

# `mist` is how much of it hangs in the air as a glow.
func light(pos: Vector3, color: Color, energy: float, reach: float, life: float, mist := 1.0) -> void:
	if dark:
		return
	var slot: Dictionary = lights[0]
	for s in lights:
		if s.life < slot.life:
			slot = s
	# Right against a wall it would only burn a white patch into it, so it steps back and dims a little.
	var gap := 1.2
	if ground:
		var p := Vector2(pos.x, pos.z)
		var out := Vector2.ZERO
		for i in ground.walls.size():
			if pos.y < (1.4 if ground.low[i] else 3.0):
				var q := p.clamp(ground.walls[i].position, ground.walls[i].end)
				if q.distance_squared_to(p) < gap * gap:
					gap = q.distance_to(p)
					out = (p - q) / maxf(gap, 0.001)
		pos += Vector3(out.x, 0, out.y) * maxf(0.0, 0.95 - gap)
		energy *= 0.3 + 0.7 * gap / 1.2
	# Nine pellets landing together are one flash, not nine.
	for s in lights:
		if s.life > 0.0 and s.max - s.life < 0.03 and absf(s.max - life) < 0.06 and (s.node as OmniLight3D).position.distance_squared_to(pos) < 1.0:
			s.energy = maxf(s.energy, minf(energy, s.energy * 1.25))
			return
	var l: OmniLight3D = slot.node
	l.position = pos
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	l.light_volumetric_fog_energy = mist
	l.visible = true
	slot.life = life
	slot.max = life
	slot.energy = energy

# A glowing ball that swells and fades: muzzle flashes, impacts, explosions.
func flash(pos: Vector3, color: Color, size: float, life: float, grow := 0.6) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m := B.unshaded(color, true, blob_tex)
	m.render_priority = 26
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	if size > 1.2 and not dark:
		# Fades where it meets the floor instead of being cut off in a straight line.
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = size * 0.35
	var n := B.node(self, quad, m, pos)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flashes.append({"n": n, "m": m, "life": life, "max": life, "grow": grow, "a": color.a})

# Lightning between two points that flickers out: a jagged line that forks, never the same twice. `soft` is
# for many at once: no light of its own, a violet tint and less glow.
func arc(a: Vector3, b: Vector3, life := 0.1, wide := 0.03, soft := false, tint := Color(0.42, 0.66, 1.0)) -> void:
	var far := a.distance_to(b)
	if far < 0.05:
		return
	var slot := {}
	for s in _bolts:
		if s.life <= 0.0:
			slot = s
			break
	if slot.is_empty():
		if _bolts.size() >= MAX_BOLTS:
			return
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/bolt.gdshader")
		paint.render_priority = 26
		var n := MeshInstance3D.new()
		n.mesh = ImmediateMesh.new()
		n.material_override = paint
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.custom_aabb = AABB(Vector3(-100, -10, -100), Vector3(200, 40, 200))
		add_child(n)
		slot = {"n": n, "m": paint}
		_bolts.append(slot)
	slot.life = life
	slot.max = life
	slot.n.visible = true
	var c := Color(0.62, 0.48, 1.0) if soft else tint
	slot.m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	slot.m.set_shader_parameter("seed", randf())
	slot.m.set_shader_parameter("left", 1.0)
	var mesh: ImmediateMesh = slot.n.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var thin := wide * 0.22
	var main := _jagged(a, b, clampi(int(far / 0.09), 5, 26), 0.13)
	_strip(mesh, main, thin, 0.55 if soft else 1.0)
	for i in (0 if far < 0.6 else randi_range(1, 2 if far < 2.0 else 3)):
		# A fork leaves part of the way along and dies in the air.
		var k := randi_range(1, main.size() - 3)
		var on := (main[k + 1] - main[k]).normalized()
		var off := (on + Vector3(randf_range(-1, 1), randf_range(-0.7, 0.7), randf_range(-1, 1)) * 0.9).normalized() * far * randf_range(0.12, 0.35)
		_strip(mesh, _jagged(main[k], main[k] + off, 6, 0.16), thin * 0.6, 0.4)
	mesh.surface_end()
	if not soft:
		light((a + b) / 2.0, Color(0.5, 0.8, 1.0), 2.5, 4.0, life, 0.15)

# A line broken again and again, each time by less.
func _jagged(a: Vector3, b: Vector3, count: int, rough: float) -> PackedVector3Array:
	var out := PackedVector3Array([a])
	var far := a.distance_to(b)
	var drift := Vector3.ZERO
	for i in range(1, count):
		var k := float(i) / count
		drift = drift * 0.72 + Vector3(randf_range(-1, 1), randf_range(-0.8, 0.8), randf_range(-1, 1)) * rough * far * 0.34
		out.append(a.lerp(b, k) + drift * sin(k * PI))
	out.append(b)
	return out

func _strip(mesh: ImmediateMesh, p: PackedVector3Array, thin: float, glow: float) -> void:
	mesh.surface_set_color(Color(1, 1, 1, glow))
	for i in p.size() - 1:
		var way := (p[i + 1] - p[i]).normalized()
		var w0 := thin * (1.0 - 0.5 * i / p.size())
		var w1 := thin * (1.0 - 0.5 * (i + 1) / p.size())
		mesh.surface_set_normal(way)
		for v: Array in [[i, -1.0, w0], [i, 1.0, w0], [i + 1, 1.0, w1], [i, -1.0, w0], [i + 1, 1.0, w1], [i + 1, -1.0, w1]]:
			mesh.surface_set_uv(Vector2(v[1], v[2]))
			mesh.surface_add_vertex(p[v[0]])

# A soft puff that swells, lifts and thins out.
func smoke(pos: Vector3, size: float, life: float, color := Color(0.16, 0.16, 0.18, 0.4)) -> void:
	if air:
		# Pale puffs are dust, dark ones soot.
		var much := color.a * 1.5
		var pale := clampf((color.v - 0.12) * 5.0, 0.0, 1.0)
		air.puff(pos, pos + Vector3.UP * size * 0.15, size * 0.42, Vector4(much * (1.0 - pale), 0.12, 0, much * pale * 0.9), {"vel": Vector3(randf_range(-0.5, 0.5), 0.9, randf_range(-0.5, 0.5)), "mix": 0.3, "out": 0.8, "rag": 0.8})
		return
	color.a = minf(1.0, color.a * float(T.v.smoke))
	if color.a <= 0.0:
		return
	puffs.add(pos, Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5)), size, life * 1.3, Color(color, minf(1.0, color.a * 1.3)), 1.9)

# A bullet striking metal: a shower of sparks, a few that linger, smoke and a blink of light.
func impact(at: Vector3, back: Vector3, heavy := true) -> void:
	if air:
		var n := back.normalized()
		# The round splashes: a flat crown of sparks along the plate, a thin jet back, a slower spray that
		# bounces, flakes of the plate itself and a breath of burnt paint.
		air.sparks(at + n * 0.03, n, 24 if heavy else 8, 17.0, -0.3, 0.32, 1.75, Color.WHITE, {"size": 0.95})
		air.sparks(at + n * 0.03, n, 12 if heavy else 4, 21.0, 0.45, 0.38, 1.75, Color.WHITE, {"size": 0.9})
		for i in roundi((3 if heavy else 1) * float(T.v.debris)):
			_add(chunks, at + n * 0.04, (n + Vector3(randf_range(-0.9, 0.9), randf_range(0.1, 1.2), randf_range(-0.9, 0.9))) * randf_range(2.0, 5.5), randf_range(0.7, 1.4), randf_range(0.2, 0.5), Color(0.34, 0.33, 0.32) * randf_range(0.5, 1.2), 17.0, 0.5)
		air.sparks(at + n * 0.03, n + Vector3.UP * 0.5, 9 if heavy else 3, 6.0, 0.9, 1.3, 1.25, Color.WHITE, {"bounce": 0.6, "wind": 0.7, "size": 0.75})
		air.puff(at + n * 0.05, at + n * 0.4, 0.15, Vector4(0.45 if heavy else 0.12, 0.05 if heavy else 0.0, 0, 0.3 if heavy else 0.12), {"vel": n * 6.0 + Vector3.UP * 0.6, "mix": 0.6, "rag": 0.8})
		if heavy or randf() < 0.3:
			flash(at + n * 0.05, Color(1.0, 0.75, 0.45, 0.9), 0.3 if heavy else 0.2, 0.05)
			light(at + n * 0.3, Color(1.0, 0.6, 0.28), 3.2, 4.0, 0.09)
		return
	spray(at, back, Color(1.0, 0.7, 0.25), 18 if heavy else 7, 13.0, 0.9, 0.3)
	spray(at, back + Vector3.UP, Color(1.0, 0.5, 0.1), 5 if heavy else 2, 6.0, 0.8, 0.9)
	flash(at, Color(1.0, 0.7, 0.35, 0.8), 0.26, 0.05)
	if heavy or randf() < 0.4:
		smoke(at + back * 0.2, 0.5, 0.8)
		light(at + back * 0.3, Color(1.0, 0.55, 0.2), 3.2, 4.5, 0.12)

# A round going into concrete, brick or earth: a hard little jet of ground-up stone straight back at the
# shooter, a slower puff that hangs, chips, and only a few sparks.
func chip(at: Vector3, back: Vector3, color: Color, heavy := true) -> void:
	# Now and then a shot knocks a real bit off the face.
	if rubble and heavy and randf() < 0.3:
		var out := back.normalized()
		rubble.shatter(Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at + out * 0.14), Vector3(0.22, 0.17, 0.2), 3, out * 2.5, 1.2)
	var n := back.normalized()
	if air:
		var dust := 1.0 if heavy else 0.5
		air.puff(at + n * 0.05, at + n * (0.55 if heavy else 0.3), 0.13, Vector4(0, 0, 0, 1.2 * dust), {"vel": n * randf_range(8, 13) + Vector3(randf_range(-1, 1), randf_range(0, 2), randf_range(-1, 1)), "mix": 0.85, "rag": 0.8})
		air.puff(at + n * 0.15, at + n * 0.25, 0.24, Vector4(0.1, 0, 0, 0.38 * dust), {"vel": n * 2.2 + Vector3.UP * 0.5, "mix": 0.5, "out": 1.5, "rag": 0.9})
		air.sparks(at + n * 0.03, n, 9 if heavy else 3, 14.0, 0.7, 0.3, 1.5, Color.WHITE, {"size": 0.85})
	else:
		spray(at, back, Color(1.0, 0.65, 0.3), 7 if heavy else 3, 10.0, 0.9, 0.2)
		if heavy or randf() < 0.3:
			smoke(at + back * 0.2, 0.7, 1.1, Color(0.42, 0.41, 0.39, 0.4))
	for i in roundi((7 if heavy else 2) * float(T.v.debris)):
		var d := (n + Vector3(randf_range(-0.8, 0.8), randf_range(-0.2, 1.0), randf_range(-0.8, 0.8))).normalized()
		var big := randf()
		_add(rocks, at + n * 0.05, d * randf_range(2.0, 8.0), 6.0, 0.12 + 0.55 * big * big, color * randf_range(0.6, 1.1), 20.0, 0.6, randf_range(0.7, 1.5))

# Concrete coming down: a hard burst of grit, thick dust that boils out and rolls along the floor,
# and a haze that hangs where it stood. `size` is about how wide the broken thing was, `much` how thick.
# Many breaks at once share what dust there is, so a fight never turns into a white wall.
var _dusted := 0.0
var _dusted_at := 0

func concrete_dust(at: Vector3, way: Vector3, size: float, much := 1.0) -> void:
	much *= float(T.v.get("crush_dust", 1.0))
	if much <= 0.0:
		return
	var now := Time.get_ticks_msec()
	_dusted *= exp(-(now - _dusted_at) / 900.0)
	_dusted_at = now
	var fresh := much
	much /= 1.0 + maxf(0.0, _dusted - 2.5) * 0.25
	_dusted += fresh
	size = clampf(size, 0.3, 3.0)
	var floor_at := Vector3(at.x, 0.18, at.z)
	if air:
		for i in roundi(2 + size * 2.0):
			var d := (way * 0.7 + Vector3(randf_range(-1, 1), randf_range(-0.3, 0.8), randf_range(-1, 1))).normalized()
			air.puff(at + d * 0.08, at + d * randf_range(0.3, 0.4 + size * 0.5), randf_range(0.2, 0.26 + size * 0.14), Vector4(0, 0, 0, randf_range(1.5, 2.4) * much),
				{"vel": d * randf_range(2.5, 6.5), "mix": 0.8, "rag": 1.0, "swirl": 2.0})
		air.puff(floor_at, floor_at + way * 0.4, 0.28 + size * 0.2, Vector4(0, 0, 0, 1.7 * much), {"vel": way * 2.0, "out": 3.0 + size, "mix": 0.55, "rag": 1.0})
		air.puff(floor_at + Vector3.UP * 0.3, at + Vector3.UP * 0.4, 0.3 + size * 0.22, Vector4(0, 0, 0, 0.75 * much), {"mix": 0.15, "out": 0.6, "rag": 0.9})
		return
	for i in roundi(3 + size * 3.0):
		var d := Vector3(randf_range(-1, 1), randf_range(-0.1, 0.7), randf_range(-1, 1))
		puffs.add(at + d * size * 0.25, way * randf_range(0.5, 2.5) + d * randf_range(0.8, 2.4), randf_range(0.6, 0.8 + size * 0.5), randf_range(1.4, 3.2),
			Color(0.5, 0.47, 0.42, 0.5 * much) * Color(1, 1, 1, randf_range(0.7, 1.1)), 2.4, 0.0, 3.2, 0.12)
	for i in 8:
		var d := Vector2.from_angle(i * TAU / 8.0 + randf_range(-0.2, 0.2))
		puffs.add(floor_at, Vector3(d.x, 0.05, d.y) * randf_range(2.0, 4.0), 0.5 + size * 0.25, randf_range(1.0, 1.9), Color(0.47, 0.44, 0.39, 0.38 * much), 2.6, 0.0, 3.6, 0.05)

# A piece of wall giving way: dust blown out along `way`, and more that rolls off along the floor.
func crumble(at: Vector3, way: Vector3) -> void:
	if air:
		for i in 2:
			var d := (way + Vector3(randf_range(-0.7, 0.7), randf_range(-0.1, 0.7), randf_range(-0.7, 0.7))).normalized()
			air.puff(at + d * 0.1, at + d * randf_range(0.5, 0.9), randf_range(0.2, 0.32), Vector4(0, 0, 0, randf_range(0.5, 0.9)), {"vel": d * randf_range(4, 9), "mix": 0.8, "rag": 1.0})
		air.puff(Vector3(at.x, 0.15, at.z), Vector3(at.x, 0.2, at.z) + way * 0.5, 0.3, Vector4(0, 0, 0, 0.5), {"vel": way * 3.0, "out": 4.0, "mix": 0.5, "rag": 1.0})
		air.sparks(at, way + Vector3.UP * 0.4, 5, 8.0, 0.8, 0.5, 1.4, Color.WHITE, {"bounce": 0.5})
		return
	for i in 2:
		puffs.add(at + Vector3(randf_range(-0.3, 0.3), randf_range(-0.4, 0.4), randf_range(-0.3, 0.3)), way * randf_range(1.0, 4.0) + Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)),
			randf_range(0.7, 1.1), randf_range(1.2, 2.2), Color(0.42, 0.4, 0.37, 0.55) * randf_range(0.8, 1.1), 2.0, 0.0, 3.6, 0.1)

# A round skipping off armour: a long flat blade of sparks the way it goes on, and a hot streak of smoke.
func glance(at: Vector3, normal: Vector3, on: Vector3, heavy := true) -> void:
	if air == null:
		spray(at, on + Vector3.UP * 0.1, Color(1.0, 0.85, 0.5), 14, 17.0, 0.25, 0.3)
		return
	air.sparks(at, on + Vector3.UP * 0.08, 34 if heavy else 12, 24.0, 0.2, 0.45, 1.7, Color.WHITE, {"size": 1.1})
	air.sparks(at, on * 0.6 + normal + Vector3.UP * 0.3, 14 if heavy else 5, 9.0, 0.7, 0.9, 1.35, Color.WHITE, {"bounce": 0.6})
	air.puff(at, at + on * 0.9, 0.14, Vector4(0.12, 0.5, 0, 0), {"vel": on * 11.0, "mix": 0.7, "rag": 0.6})
	flash(at + normal * 0.05, Color(1.0, 0.85, 0.6, 1.0), 0.34, 0.06)
	light(at + normal * 0.25, Color(1.0, 0.7, 0.4), 4.0, 4.5, 0.1)

# Where a shot has just flown: it drags the air along and bores a hole through any smoke.
func wake(a: Vector3, b: Vector3, wide := 0.2) -> void:
	if air and air.smoky():
		var d := (b - a).normalized()
		air.puff(a, b, wide, Vector4.ZERO, {"vel": d * 9.0, "mix": 0.45, "out": 2.2, "swirl": 5.0})

# Whether there is any smoke to disturb.
func smoky() -> bool:
	return air.smoky() if air else not puffs.list.is_empty()

# Something has swept from a to b and shoves the smoke along at `v`. `cut` is how much of it is torn out on the
# way (0 to 1). See stir.gd.
func stir(a: Vector3, b: Vector3, v: Vector3, wide: float, cut := 0.0) -> void:
	if air:
		air.puff(a, b, wide, Vector4(-1, 0, 0, -1) * cut * 0.02, {"vel": v, "mix": 0.8, "out": 0.8 * cut, "swirl": 2.0, "rag": 0.5, "brief": true})
	else:
		puffs.stir(a, b, v, wide, cut)

# A robot giving out: a small burst of burning oil, much less than a real blast.
func pop(at: Vector3, size: float) -> void:
	wave(at, size * 2.6, 6.0 * float(T.v.boom_wave), 0.6 * float(T.v.boom_ring), 0.35 * float(T.v.boom_dust))
	if air:
		Boom.small(self, at, size)
		return
	smoke(at, size * 1.2, 1.5)
	flash(at, Color(1.0, 0.6, 0.25), size * 2.2, 0.18)
	light(at, Color(1.0, 0.55, 0.2), 4.0, 8.0, 0.25)

# A charge of plasma: the air is sucked in, then thrown out as lightning. tint is the coil's colour.
func plasma(at: Vector3, radius: float, tint: Color, marks_: Array = []) -> void:
	if air:
		Boom.plasma(self, at, radius, tint, marks_)
	else:
		flash(at, Color(tint.r, tint.g, tint.b, 0.9), radius * 2.4, 0.3, 0.8)
		light(at + Vector3.UP, tint, 7.0, radius * 3.5, 0.5)
		spray(at, Vector3.UP, tint, 50, 14.0, 1.5, 0.4)
	for m in marks_:
		arc(at.lerp(m, 0.1), m, 0.2, 0.034, false, tint)
	scorch(at, radius * 2.2, 0.0)
	if sfx:
		sfx.play("boom", -2.0, 1.5, 0.1, 40)
		sfx.play("zap", 2.0, 0.6, 0.1, 40)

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
		m.render_priority = 26
		var n := B.node(self, mesh, m, pos + s[0] * s[1] * 0.5)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The prism points up its own Y, so turn Y along the spike.
		n.basis = Basis(Quaternion(Vector3.UP, s[0]))
		flashes.append({"n": n, "m": m, "life": 0.045, "max": 0.045, "grow": 0.25, "a": 1.0})
	flash(pos, Color(tint.r, tint.g, tint.b, 0.7), 0.75 if big else 0.4, 0.04, 0.2)
	if big:
		# The scattergun thumps the air: a small ripple, and dust off the floor under the barrel.
		wave(pos + dir * 0.2, 1.8, 3.0, 0.4, 0.3)
	if air:
		# Burning gas that the next shot pushes aside, then a haze that hangs over a long fight.
		var far := 0.7 if big else 0.25
		air.puff(pos + dir * 0.06, pos + dir * far, 0.17 if big else 0.12, Vector4(0.5 if big else 0.1, 0.5 if big else 0.3, 0.1 if big else 0.0, 0.9 if big else 0.1), {"vel": dir * (16.0 if big else 9.0), "mix": 0.8, "rag": 0.7})
		if big:
			# What is left in the barrel drifts out after it.
			air.burner(pos + dir * 0.05, 0.5, 0.1, Vector4(0.6, 0.3, 0, 2.2), {"vel": dir * 1.6 + Vector3.UP * 0.5, "mix": 0.4, "rag": 0.9})
		air.sparks(pos, dir, 20 if big else 4, 19.0, 0.35, 0.22, 1.5, Color.WHITE, {"size": 0.7})
		return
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

# A lump of wreckage that the caller can follow. Returns its record: p is where it is, life how long it has left.
func lump(pos: Vector3, vel: Vector3, life: float, size: float, color: Color) -> Dictionary:
	_add(rocks, pos, vel, life, size, color, 20.0, 0.5)
	return rocks[-1]

# A blast's mark on the floor: soot in rays, broken slabs and cracks. `size` is how wide it is.
func scorch(pos: Vector3, size: float, broken := 1.0) -> void:
	var s := scorches[_scorch_next]
	_scorch_next = (_scorch_next + 1) % scorches.size()
	s.hot = 1.0
	s.n.position = Vector3(pos.x, 0.024 + _scorch_next * 0.0003, pos.z)
	s.n.rotation.y = randf() * TAU
	s.n.scale = Vector3(size, 1.0, size)
	s.n.visible = true
	s.m.set_shader_parameter("seed", randf())
	s.m.set_shader_parameter("broken", broken)
	s.m.set_shader_parameter("soot", float(T.v.boom_soot))

# A mark on the wall or cover of this index (-1 for the outer wall), on the face that looks along `normal`.
func pit(at: Vector3, normal: Vector2, i: int, kind: int, size: float) -> void:
	if size < 0.03:
		return
	var out := Vector3(normal.x, 0, normal.y)
	var side := Vector3.UP.cross(out)
	var up := 9.0
	var left := -9.0
	var right := 9.0
	if ground and i >= 0:
		# It ends where the wall does.
		var r: Rect2 = ground.walls[i]
		var a := Vector3(r.position.x - at.x, 0, r.position.y - at.z).dot(side)
		var b := Vector3(r.end.x - at.x, 0, r.end.y - at.z).dot(side)
		left = minf(a, b) * 2.0 / size
		right = maxf(a, b) * 2.0 / size
		if ground.low[i]:
			up = (1.08 - at.y) * 2.0 / size
	# Later ones lie a hair in front, so that they never flicker against each other.
	at += out * (0.014 + 0.008 * _pit_next / MAX_PITS + (0.0 if kind == SOOT else 0.009))
	if at.y < 0.4 and i >= 0 and ground and ground.low[i]:
		# Cover stands on a wider foot.
		at += out * 0.034
	pit_mm.set_instance_transform(_pit_next, Transform3D(Basis(side * size, Vector3.UP * size, out * size), at))
	pit_mm.set_instance_custom_data(_pit_next, Color(kind + randf() * 0.98, up, left, right))
	_pits[_pit_next] = at
	pit_mm.visible_instance_count = maxi(pit_mm.visible_instance_count, _pit_next + 1)
	_pit_next = (_pit_next + 1) % MAX_PITS

# What a piece of cover loses takes its marks with it.
func clear_pits(box: AABB) -> void:
	for i in pit_mm.visible_instance_count:
		if _pits[i] != null and box.has_point(_pits[i]):
			_pits[i] = null
			pit_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -9, 0)))

# Bits of the blast hit the walls round it: soot on the nearest faces, and a spread of holes that fly open one
# after another, each with its own puff of dust.
func _pepper(pos: Vector3, size: float) -> void:
	if ground == null:
		return
	var from := Vector2(pos.x, pos.z)
	var far := size * 2.0
	var sooty := {}
	var loud := 0
	var turn := randf()
	for n in PEPPER:
		var way := Vector2.from_angle(TAU * (n + turn) / PEPPER)
		var hit: Dictionary = ground.strike(from, from + way * far, [])
		if hit.is_empty() or hit.t < 0.02 or ground.kind_of(hit.i) == "glass":
			continue
		var gap: float = hit.t * far
		var near := 1.0 - gap / far
		var spot := from + way * gap
		var metal: bool = ground.kind_of(hit.i) == "metal"
		var key := [hit.i, hit.n]
		if not sooty.has(key) and near > 0.25 and -way.dot(hit.n) > 0.75:
			sooty[key] = true
			pit(Vector3(spot.x, minf(0.9, pos.y + 0.4), spot.y), hit.n, hit.i, SOOT, size * (0.9 + 1.5 * near) * float(T.v.boom_soot))
		if randf() > near * 1.5:
			continue
		var y := pos.y + randf_range(-0.1, 0.75) * minf(1.0, gap)
		if hit.i >= 0 and ground.low[hit.i] and y > 1.0:
			continue
		var at := Vector3(spot.x, maxf(0.1, y), spot.y)
		var kind: int = {"metal": METAL, "wood": WOOD}.get(ground.kind_of(hit.i), STONY)
		var big := randf()
		var wide := (0.22 + 0.55 * big * big) * (0.7 + 0.7 * near) * (0.45 if metal else 1.0)
		loud += 1
		var heard := loud <= 7
		_soon.append([_clock + gap / 45.0, func() -> void:
			pit(at, hit.n, hit.i, kind, wide)
			if heard and metal:
				spray(at, Vector3(hit.n.x, 0.3, hit.n.y), Color(1.0, 0.85, 0.6), 4, 8.0, 0.8, 0.25)
			elif heard:
				chip(at, Vector3(hit.n.x, 0.25, hit.n.y), STONE, false)])

# The front of a blast. It bends the picture, rolls the dust and the smoke before it, kicks up what lies about,
# and tells the game as it passes. `speed` is how hard it hits in metres a second next to the middle.
func wave(at: Vector3, reach: float, speed: float, strong := 1.0, dust := 0.0) -> void:
	var w := {"at": at, "reach": reach, "all": 0.09 + reach * 0.034, "t": 0.0, "was": 0.0, "speed": speed}
	waves.append(w)
	if not dark and strong > 0.0:
		view.wave(at, func() -> Vector2: return Vector2(w.reach * Boom.front_at(w.t), w.t), strong)
	if air:
		air.front(at, reach, w.all, speed, dust)
		return
	puffs.shove(func(p: Vector3) -> Vector3: return (p - at).normalized() * force(w, p) * 0.6)
	# Dust swept along the floor behind the front.
	var many := roundi(6.0 * dust * minf(reach, 7.0) * float(T.v.smoke) * (0.5 if dark else 1.0) * 0.45)
	for i in many:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + randf()) / many)
		puffs.add(Vector3(at.x, 0.25, at.z) + d * reach * 0.14, d * reach * randf_range(1.0, 2.2), randf_range(0.35, 0.6) * sqrt(reach), randf_range(0.9, 1.9), Color(0.36, 0.33, 0.29, 0.5), 2.1, 0.0, 4.5, 0.12)

# How hard the front hits at this place, in metres a second. Cover takes most of it.
func force(w: Dictionary, p: Vector3) -> float:
	var k := clampf(1.0 - (w.at as Vector3).distance_to(p) / float(w.reach), 0.0, 1.0)
	return float(w.speed) * k * sqrt(k) * (0.25 if _behind(w.at, p) else 1.0)

func _behind(a: Vector3, b: Vector3) -> bool:
	_survey()
	for i in range(1, 9):
		var p := a.lerp(b, i / 9.0)
		if _top(p.x, p.z) > maxf(p.y, 0.5):
			return true
	return false

# How high the solid things stand, in squares of a quarter metre, so bits can bounce off walls for next to nothing.
func _survey() -> void:
	if ground == null or _clock < _tops_at:
		return
	_tops_at = _clock + 0.3
	var half: Vector2 = ground.HALF
	_tops_wide = int(half.x * 8.0)
	_tops.resize(_tops_wide * int(half.y * 8.0))
	_tops.fill(0)
	for i in ground.walls.size():
		_raise(ground.walls[i], 12 if ground.low[i] else 34)
	for g: Rect2 in ground.gaps:
		_raise(g, 255)

func _raise(r: Rect2, high: int) -> void:
	var half: Vector2 = ground.HALF
	var deep := _tops.size() / maxi(_tops_wide, 1)
	var a := ((r.position + half) * 4.0).round()
	var b := ((r.end + half) * 4.0).round()
	for z in range(maxi(0, int(a.y)), mini(deep, int(b.y))):
		for x in range(maxi(0, int(a.x)), mini(_tops_wide, int(b.x))):
			_tops[z * _tops_wide + x] = high

# The height of what stands here: 0 for floor, -9 over a gap.
func _top(x: float, z: float) -> float:
	if _tops.is_empty():
		return 0.0
	var half: Vector2 = ground.HALF
	var i := int((x + half.x) * 4.0)
	var j := int((z + half.y) * 4.0)
	if i < 0 or j < 0 or i >= _tops_wide or j * _tops_wide + i >= _tops.size():
		return 9.0
	var h := _tops[j * _tops_wide + i]
	return -9.0 if h == 255 else h * 0.1

func _run_waves(delta: float) -> void:
	for i in range(waves.size() - 1, -1, -1):
		var w: Dictionary = waves[i]
		w.t += delta / w.all
		var now: float = w.reach * Boom.front_at(w.t)
		var mid: Vector3 = w.at
		# Between these two, squared, is what it passes this time.
		var near2: float = w.was * w.was
		var far2 := now * now
		for list: Array in [chunks, rocks]:
			for c in list:
				var far := mid.distance_squared_to(c.p)
				if far > near2 and far <= far2 and far > 0.16:
					c.v += _thrown(w, c.p, 1.1)
		for j in litter_mm.visible_instance_count:
			var far := mid.distance_squared_to(_litter_at[j])
			if far > near2 and far <= far2:
				var l: Dictionary = litter[j]
				var v := _thrown(w, l.p, randf_range(0.3, 1.0) / (0.5 + 0.5 * float(l.size)))
				if v.length_squared() > 1.44:
					_lift(j, v)
		if is_inside_tree():
			for n in get_tree().get_nodes_in_group("loose"):
				var far: float = n.global_position.distance_to(w.at)
				if far > w.was and far <= now and n.has_method("shove"):
					n.shove(w.at, force(w, n.global_position))
		if on_front.is_valid():
			on_front.call(w, w.was, now)
		w.was = now
		if w.t >= 1.0:
			waves.remove_at(i)

func _thrown(w: Dictionary, p: Vector3, much: float) -> Vector3:
	var d := p - (w.at as Vector3)
	d.y = 0.0
	return (d.normalized() + Vector3.UP * randf_range(0.25, 0.7)) * force(w, p) * much

func _lift(j: int, v: Vector3) -> void:
	var l: Dictionary = litter[j]
	litter[j] = null
	_litter_at[j] = Vector3(0, -999, 0)
	litter_mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -9, 0)))
	_add(rocks, l.p + Vector3.UP * 0.05, v, 6.0, l.size, l.c, 20.0, 0.6, l.s)

# Clears the floor of it.
func sweep() -> void:
	litter.fill(null)
	_litter_at.fill(Vector3(0, -999, 0))
	_litter_next = 0
	litter_mm.visible_instance_count = 0

# What lies about is dull and dusty, whatever colour it broke off from.
static func _dull(c: Color) -> Color:
	return c * 0.55

# Broken bits in flight: they turn, bounce off the floor, walls and cover, and then lie still.
func _tumble(delta: float) -> void:
	if rocks.is_empty():
		rock_mm.visible_instance_count = 0
		return
	_survey()
	for i in range(rocks.size() - 1, -1, -1):
		var p: Dictionary = rocks[i]
		p.life -= delta
		var v: Vector3 = p.v
		v.y -= p.g * delta
		v *= maxf(0.0, 1.0 - p.d * delta)
		var was: Vector3 = p.p
		var at := was + v * delta
		var low: float = 0.026 * p.size + 0.004
		var top := _top(at.x, at.z)
		# Chips knocked off a wall start inside it, and may leave.
		if top > 0.0 and at.y < top and was.y >= _top(was.x, was.z):
			if was.y >= top and _top(was.x, was.z) >= top - 0.01:
				low += top
			elif was.y >= top:
				low += top
			else:
				# Into the side of something: turn back whichever way it came.
				if _top(at.x, was.z) > at.y:
					v.x *= -0.35
				if _top(was.x, at.z) > at.y:
					v.z *= -0.35
				at = Vector3(was.x, at.y, was.z)
				top = _top(at.x, at.z)
		if top >= 0.0 and at.y < low:
			at.y = low
			if v.y < -1.5:
				v.y *= -randf_range(0.2, 0.45)
				p.spin += randf_range(-1.0, 1.0)
			else:
				v.y = 0.0
			v.x *= 0.62
			v.z *= 0.62
		p.v = v
		p.p = at
		var still: bool = v.length_squared() < 0.05 and at.y <= low + 0.01
		if still and low < 0.2:
			_lay(p, Basis.from_euler(Vector3(0.0, p.spin, 0.0)).scaled_local(Vector3(p.size, p.size, p.size * p.s)))
			p.life = 0.0
		if p.life <= 0.0 or at.y < -4.0:
			p.life = 0.0
			rocks.remove_at(i)
	rock_mm.visible_instance_count = rocks.size()
	for j in rocks.size():
		var p: Dictionary = rocks[j]
		var roll: float = p.spin + p.p.y * 6.0 + p.p.x * 7.0
		rock_mm.set_instance_transform(j, Transform3D(Basis.from_euler(Vector3(roll, p.spin, roll * 0.7)).scaled_local(Vector3(p.size, p.size, p.size * p.s)), p.p))
		rock_mm.set_instance_color(j, _dull(p.c))

func _lay(p: Dictionary, turned: Basis) -> void:
	litter[_litter_next] = {"p": p.p, "size": p.size, "s": p.s, "c": p.c}
	_litter_at[_litter_next] = p.p
	litter_mm.set_instance_transform(_litter_next, Transform3D(turned, p.p))
	litter_mm.set_instance_color(_litter_next, _dull(p.c))
	_litter_next = (_litter_next + 1) % litter.size()
	litter_mm.visible_instance_count = maxi(litter_mm.visible_instance_count, _litter_next if _litter_next else MAX_LITTER)

# Dust and grit shaken from overhead, a moment after the blast.
func rain(at: Vector3, wide: float, count: int) -> void:
	for i in count:
		var p := at + Vector3(randf_range(-1, 1) * wide, 0, randf_range(-1, 1) * wide)
		_soon.append([_clock + randf_range(0.12, 0.7), func() -> void:
			p.y = randf_range(3.4, 4.2)
			if air:
				air.burner(p, randf_range(0.5, 1.1), 0.1, Vector4(0, 0, 0, 2.6), {"vel": Vector3(0, -3.4, 0), "mix": 0.35, "rag": 0.6})
			for k in randi_range(2, 5):
				_add(rocks, p + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), Vector3(0, -1, 0), 6.0, randf_range(0.15, 0.5), STONE * randf_range(0.6, 1.0), 20.0, 0.3)])

const STONE := Color(0.3, 0.29, 0.27)

func explosion(pos: Vector3, radius: float) -> void:
	var v: Dictionary = T.v
	var s := radius * float(v.boom_size)
	if air:
		Boom.fire(self, pos, radius)
	else:
		# The same blast for machines that cannot simulate smoke: a blink of light, sparks, dust and grit.
		flash(pos, Color(1.0, 0.85, 0.6), s * 1.3, 0.09, 0.6)
		light(pos + Vector3.UP * 0.6, Color(1.0, 0.8, 0.55), 11.0, s * 4.0, 0.12)
		light(pos + Vector3.UP * 0.3, Color(1.0, 0.45, 0.15), 2.5, s * 2.2, 0.6)
		var many := float(v.boom_sparks)
		spray(pos, Vector3.UP * 0.5, Color(1.0, 0.7, 0.35), roundi(100 * many), 22.0, 1.6, 0.45)
		spray(pos, Vector3.UP, Color(1.0, 0.55, 0.2), roundi(50 * many), 9.0, 1.3, 1.1)
		for i in 9:
			# In sheaves, where the casing tore.
			spray(pos, Boom.way(0.05), Color(1.0, 0.72, 0.38), roundi(randf_range(10, 30) * many), randf_range(22.0, 34.0), 0.22, 0.5)
		var thick := float(v.boom_smoke) * float(v.smoke) * (0.5 if dark else 1.0)
		for i in roundi(20.0 * thick):
			# Dark smoke that is flung out, stops dead in the air and climbs. The first few still burn inside.
			var d := Boom.way(0.05)
			puffs.add(pos + d * s * 0.2, d * (randf_range(3.0, 7.5) if i % 3 else 1.0) * s * 0.5, s * randf_range(0.7, 1.15), randf_range(1.3, 3.2), Color(0.2, 0.196, 0.2, 0.85) * randf_range(0.75, 1.15),
				randf_range(1.7, 2.4), (1.0 if i < 6 else 0.25) * minf(1.0, 0.4 + float(v.boom_fuel) * 2.4), 4.2, randf_range(0.25, 0.85))
	wave(pos, s * 2.9, 12.0 * float(v.boom_wave), float(v.boom_ring), 0.9 * float(v.boom_dust))
	if not dark:
		view.blink(1.0)
	# Broken floor, mostly small and low, a few big lumps high.
	for i in roundi(46.0 * float(v.boom_rocks) * float(v.debris) * clampf(s / 2.2, 0.5, 1.6)):
		var d := Boom.way(0.05)
		var big := randf()
		big = 0.25 + 2.1 * big * big * big
		_add(rocks, pos + d * 0.3, d * randf_range(3.5, 15.0) / (0.7 + big * 0.3) + Vector3.UP * randf_range(0.0, 3.5), 6.0, big, STONE * randf_range(0.5, 1.15), 20.0, 0.5, randf_range(0.7, 1.6))
	scorch(pos, s * 2.5, float(v.boom_cracks))
	_pepper(pos, s)
	rain(pos, s * 2.0, Boom.some(v.boom_rain))
	if sfx:
		sfx.play("blast%d" % (randi() % 3), 1.0, clampf(1.25 - s * 0.1, 0.8, 1.15), 0.05, 40)

func _process(delta: float) -> void:
	_step(chunks, chunk_mm, delta)
	for s in lights:
		if s.life > 0.0:
			s.life -= delta
			var l: OmniLight3D = s.node
			l.light_energy = s.energy * clampf(s.life / s.max, 0.0, 1.0)
			l.visible = s.life > 0.0
	_clock += delta
	if _clock > _sparks_till:
		_spark_next = 0
		spark_mm.visible_instance_count = 0
	else:
		spark_look.set_shader_parameter("now", _clock)
		spark_look.set_shader_parameter("big", float(T.v.spark_size))
	for i in range(_soon.size() - 1, -1, -1):
		if _clock >= _soon[i][0]:
			_soon.pop_at(i)[1].call()
	puffs.clear = float(T.v.air_clear)
	_run_waves(delta)
	_tumble(delta)
	for z in _bolts:
		if z.life > 0.0:
			z.life -= delta
			z.m.set_shader_parameter("left", maxf(0.0, z.life / z.max))
			z.n.visible = z.life > 0.0
	for c in scorches:
		if c.hot > 0.0:
			c.hot = maxf(0.0, c.hot - delta * 0.45)
			c.m.set_shader_parameter("hot", c.hot)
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

func _step(list: Array, mm: MultiMesh, delta: float) -> void:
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
		var rest: bool = p.p.y <= 0.07 and absf(p.v.y) < 0.4
		var roll: float = 0.0 if rest else float(p.spin) + p.life * 14.0
		var basis := Basis.from_euler(Vector3(roll, p.spin, roll * 0.5)).scaled_local(Vector3(p.size, p.size, p.size * p.s) * minf(1.0, k * 5.0))
		mm.set_instance_transform(j, Transform3D(basis, p.p))
		mm.set_instance_color(j, p.c)
