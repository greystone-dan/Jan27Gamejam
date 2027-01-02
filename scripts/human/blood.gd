extends Node3D
## Blood and loose meat: flung drops and mist, splats shaped by how they landed, pools that spread,
## runs down walls, and lumps of flesh and bone that bounce, slap onto walls and slide off.
##   spray(at, direction, amount)      a hit, a spurt
##   splat(at, size, grow, normal)     something wet met a surface
##   pool(at, size, seconds)           it keeps coming out
##   chunks(at, direction, count, speed)
## Set `wall_z` (back wall) and `wall_x` (half width between side walls) to where the room ends.

const DROPS := 1600
const SPLATS := 1400
const MISTS := 240
const LUMPS := 70        # of each shape
const ATLAS := preload("res://assets/gore/blood_atlas.png")
enum { POOL, BURST, STREAK, RUN }

var wall_z := -100.0
var wall_x := 100.0
var splats: Array = []     # [transform, tile, born, seed]
var met := Callable()      # (point) -> [where, normal] or [], for a room that is not a plain box
var scale_bits := 1.0      # drops and lumps drawn bigger, for a camera that stands far off
var lift := 0.002          # how far splats sit off the surface
var shine := 1.0           # 0 takes the gloss off, for rooms with hard lamps
var self_lit := 0.0        # keeps red reading red in a very dark room
var _next := 0
var _growing: Array = []   # [slot, full transform, age, seconds]
var _drops: Array = []     # [position, velocity, size]
var _mists: Array = []     # [position, velocity, size, age, life]
var _lumps: Array = []     # {kind, p, v, turn, spin, size, stuck, rest, slot}
var _splat_multi: MultiMesh
var _drop_multi: MultiMesh
var _mist_multi: MultiMesh
var _lump_multis: Array = []
var _time := 0.0
var _splat_material := ShaderMaterial.new()


func _ready() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * 2.0
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform sampler2D atlas : filter_linear_mipmap;
uniform float now = 0.0;
uniform float shine = 1.0;
uniform float self_lit = 0.0;
varying flat vec4 data;
void vertex() { data = INSTANCE_CUSTOM; }
void fragment() {
	vec2 cell = vec2(mod(data.x, 4.0), floor(data.x / 4.0));
	vec2 uv = (clamp(UV, 0.004, 0.996) + cell) / 4.0;
	vec4 t = texture(atlas, uv);
	float e = 1.5 / 1024.0;
	vec2 slope = vec2(texture(atlas, uv + vec2(e, 0.0)).r - texture(atlas, uv - vec2(e, 0.0)).r,
		texture(atlas, uv + vec2(0.0, e)).r - texture(atlas, uv - vec2(0.0, e)).r);
	float dried = clamp((now - data.y) / 60.0, 0.0, 1.0);
	ALBEDO = mix(vec3(0.17, 0.003, 0.002), vec3(0.028, 0.0, 0.0), smoothstep(0.15, 0.85, t.r)) * (1.0 - dried * 0.35);
	NORMAL_MAP = normalize(vec3(-slope.x * 2.2, slope.y * 2.2, 1.0)) * 0.5 + 0.5;
	ROUGHNESS = mix(0.22, 0.04, t.r) + dried * 0.25 + (1.0 - shine) * 0.35;
	SPECULAR = mix(0.15, 0.5, shine);
	EMISSION = vec3(0.16, 0.002, 0.0) * self_lit * mix(1.0, 0.45, t.r);
	ALPHA = t.a * 0.97;
}
"""
	_splat_material.shader = shader
	_splat_material.set_shader_parameter("atlas", ATLAS)
	_splat_material.set_shader_parameter("shine", shine)
	_splat_material.set_shader_parameter("self_lit", self_lit)
	quad.material = _splat_material
	_splat_multi = _multi(quad, SPLATS, true)

	var drop := SphereMesh.new()
	drop.radius = 1.0
	drop.height = 2.0
	drop.radial_segments = 6
	drop.rings = 3
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.12, 0.002, 0.002)
	wet.roughness = 0.08 + (1.0 - shine) * 0.4
	wet.emission_enabled = true
	wet.emission = Color(0.14, 0.002, 0.0) * self_lit
	drop.material = wet
	_drop_multi = _multi(drop, DROPS, false)

	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 2.0
	var mist := Shader.new()
	mist.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
varying flat vec4 data;
void vertex() {
	data = INSTANCE_CUSTOM;
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]) * mat4(vec4(s.x, 0, 0, 0), vec4(0, s.y, 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float grain = noise(p * 5.0 + data.y) * 0.65 + noise(p * 13.0 + data.y * 3.0) * 0.5;
	ALBEDO = vec3(0.11, 0.002, 0.002);
	ALPHA = smoothstep(1.0, 0.1, length(p)) * smoothstep(0.35, 0.95, grain) * data.x;
}
"""
	var haze := ShaderMaterial.new()
	haze.shader = mist
	puff.material = haze
	_mist_multi = _multi(puff, MISTS, true)

	var meat := StandardMaterial3D.new()
	meat.vertex_color_use_as_albedo = true
	meat.roughness = 0.24 + (1.0 - shine) * 0.3
	meat.emission_enabled = true
	meat.emission = Color(0.09, 0.004, 0.002) * self_lit
	var bone := StandardMaterial3D.new()
	bone.vertex_color_use_as_albedo = true
	bone.roughness = 0.45
	for kind in 6:
		var mesh := _lump(kind) if kind < 4 else _shard(kind)
		mesh.surface_set_material(0, meat if kind < 4 else bone)
		_lump_multis.append(_multi(mesh, LUMPS, false))


func _multi(mesh: Mesh, count: int, custom: bool) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = custom
	m.mesh = mesh
	m.instance_count = count
	m.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 30, 120))
	add_child(mi)
	return m


## A torn lump: a ball pulled about by noise, red muscle, dark hollows, seams of yellow fat.
func _lump(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 5
	var noise := FastNoiseLite.new()
	noise.seed = seed_value * 7 + 1
	noise.frequency = 0.9
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 14
	sphere.rings = 8
	var arrays := sphere.get_mesh_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colours := PackedColorArray()
	var stretch := Vector3(rng.randf_range(0.7, 1.5), rng.randf_range(0.45, 0.8), rng.randf_range(0.6, 1.1))
	for i in v.size():
		var d := v[i]
		var bump := noise.get_noise_3dv(d * 1.3)
		var fine := noise.get_noise_3dv(d * 3.5 + Vector3.ONE * 9.0)
		v[i] = d * (1.0 + bump * 0.9 + fine * 0.45) * stretch
		var c := Color(0.09, 0.004, 0.003).lerp(Color(0.22, 0.014, 0.01), clampf(bump * 2.0 + 0.5, 0.0, 1.0))
		if fine > 0.22:
			c = Color(0.3, 0.16, 0.07)
		elif fine < -0.2:
			c = Color(0.04, 0.0, 0.0)
		colours.append(c)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = colours
	var tool := SurfaceTool.new()
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	tool.create_from(raw, 0)
	tool.generate_normals()
	return tool.commit()


## A splinter of bone with meat still on one end.
func _shard(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 11
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 6
	var sides := 7
	var bend := rng.randf_range(0.1, 0.4)
	var at := func(k: int, j: int) -> Array:
		var t := float(k) / (rings - 1)
		var r := lerpf(0.5, 0.28, t) * (1.35 if k == 0 else 1.0)
		var a := TAU * (j % sides) / sides
		var jag := 0.0 if k < rings - 1 else sin((j % sides) * 2.7 + seed_value) * 0.6
		var c := Color(0.3, 0.02, 0.01) if k < 2 else Color(0.62, 0.52, 0.34)
		return [Vector3(cos(a) * r + bend * t * t * 2.0, t * 3.2 - 1.6 + jag, sin(a) * r), c]
	for k in rings - 1:
		for j in sides:
			for corner in [[k, j], [k + 1, j], [k + 1, j + 1], [k, j], [k + 1, j + 1], [k, j + 1]]:
				var x: Array = at.call(corner[0], corner[1])
				tool.set_color(x[1])
				tool.add_vertex(x[0])
	tool.generate_normals()
	return tool.commit()


func spray(at: Vector3, direction: Vector3, amount: float) -> void:
	if amount <= 0.02:
		return
	var way := direction.normalized()
	# a coherent jet, strung out along its path
	var speed := randf_range(2.0, 3.6)
	for i in int(amount * 9.0):
		var v := way * (speed + randf_range(-0.25, 0.25)) + Vector3(randfn(0, 0.12), randfn(0.35, 0.12), randfn(0, 0.12))
		_drops.append([at + v * randf() * 0.05, v, randf_range(0.005, 0.01)])
	# and the scatter round it
	for i in int(amount * 11.0):
		var v := way * randf_range(0.4, 4.2) + Vector3(randfn(0, 0.9), randfn(0.5, 0.9), randfn(0, 0.9))
		_drops.append([at, v, randf_range(0.0025, 0.009) * (2.0 if randf() < 0.05 else 1.0)])
	while _drops.size() > DROPS:
		_drops.pop_front()
	if amount >= 0.9:
		for i in mini(int(amount * 2.0), 8):
			var v := way * randf_range(0.2, 1.4) + Vector3(randfn(0, 0.35), randfn(0.1, 0.35), randfn(0, 0.35))
			_mists.append([at + v * 0.05, v, randf_range(0.07, 0.18), 0.0, randf_range(0.35, 0.8)])
		while _mists.size() > MISTS:
			_mists.pop_front()


## Flings lumps of meat and bone.
func chunks(at: Vector3, direction: Vector3, count: int, speed := 3.5) -> void:
	for i in count:
		var kind := randi() % 4 if randf() < 0.82 else 4 + randi() % 2
		var size := randf_range(0.018, 0.048) * (1.7 if randf() < 0.12 else 1.0)
		if kind >= 4:
			size = randf_range(0.008, 0.02)
		var v := direction.normalized() * randf_range(0.3, 1.0) * speed + Vector3(randfn(0, 1.1), randfn(1.4, 0.9), randfn(0, 1.1))
		_lumps.append({"kind": kind, "p": at, "v": v, "turn": Basis.from_euler(Vector3(randf() * 6.0, randf() * 6.0, 0)),
			"spin": Vector3(randfn(0, 8), randfn(0, 8), randfn(0, 8)), "size": size, "stuck": 0.0, "wall": Vector3.ZERO,
			"rest": false, "marked": 0.0})
	var per := {}
	for i in range(_lumps.size() - 1, -1, -1):  # the oldest of each shape make room
		var k: int = _lumps[i].kind
		per[k] = per.get(k, 0) + 1
		if per[k] > LUMPS:
			_lumps.remove_at(i)


func _put(transform_: Transform3D, tile: int) -> int:
	var slot := _next
	_next = (_next + 1) % SPLATS
	var record := [transform_, tile, _time, randf() * 100.0]
	if slot < splats.size():
		splats[slot] = record
		_growing = _growing.filter(func(g): return g[0] != slot)
	else:
		splats.append(record)
		_splat_multi.visible_instance_count = splats.size()
	_splat_multi.set_instance_transform(slot, transform_)
	_splat_multi.set_instance_custom_data(slot, Color(tile, _time, record[3], 0))
	return slot


func _lift(normal: Vector3) -> Vector3:
	return normal * (lift + (_next % 400) * 0.000012)


## Lies flat on the surface facing `normal`, +u along `along` (flattened onto it).
func _face(normal: Vector3, along: Vector3) -> Basis:
	var n := normal.normalized()
	var x := along - n * along.dot(n)
	if x.length() < 0.01:
		x = n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP)
	x = x.normalized()
	return Basis(x, n, x.cross(n))


func splat(at: Vector3, size: float, grow := 0.0, normal := Vector3.UP) -> void:
	var wall := absf(normal.y) < 0.5
	var big := size > 0.22 or (wall and size > 0.1)
	var tile: int = (BURST * 4 if big and grow < 0.5 else POOL * 4) + randi() % 4
	var turn := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1))
	var reach := size * (1.5 if tile >= BURST * 4 else 1.0)
	var t := Transform3D(_face(normal, turn).scaled_local(Vector3(reach, 1, reach)), at + _lift(normal))
	var slot := _put(t, tile)
	if grow > 0.0:
		_growing.append([slot, t, 0.0, grow])
	if wall and size > 0.12:
		_run(at - Vector3.UP * size * 0.25, normal, size)


## A streak where something struck at a slant, pointing the way it was going.
func streak(at: Vector3, size: float, normal: Vector3, velocity: Vector3) -> void:
	var along := velocity - normal * velocity.dot(normal)
	var slant := clampf(along.length() / maxf(absf(velocity.dot(normal)), 0.3), 0.4, 3.0)
	var t := Transform3D(_face(normal, along).scaled_local(Vector3(size * (1.0 + slant), 1, size * 1.25)), at + _lift(normal))
	_put(t, STREAK * 4 + randi() % 4)


## Blood running down a wall from `at`.
func _run(at: Vector3, normal: Vector3, size: float) -> void:
	var wide := size * randf_range(0.7, 1.1)
	var tall := size * randf_range(1.6, 3.2)
	var x := normal.cross(Vector3.DOWN).normalized()
	var t := Transform3D(Basis(x * wide, normal, Vector3.DOWN * tall), at + Vector3.DOWN * tall * 0.9 + _lift(normal))
	var slot := _put(t, RUN * 4 + randi() % 4)
	_growing.append([slot, t, 0.0, randf_range(2.5, 6.0)])


func pool(at: Vector3, size: float, seconds := 6.0) -> void:
	for i in 3:
		var off := Vector3(randfn(0, size * 0.3), 0, randfn(0, size * 0.3)) if i else Vector3.ZERO
		var s := size * (1.0 if i == 0 else randf_range(0.45, 0.7))
		var t := Transform3D(Basis(Vector3.UP, randf() * TAU).scaled_local(Vector3(s, 1, s)),
			Vector3(at.x, 0.0, at.z) + off + _lift(Vector3.UP))
		_growing.append([_put(t, POOL * 4 + randi() % 4), t, 0.0, seconds * randf_range(0.8, 1.2)])


## The floor or wall that a moving point has just gone through: [where, normal], or empty.
func _met(p: Vector3) -> Array:
	if met.is_valid():
		return met.call(p)
	if p.y < 0.0:
		return [Vector3(p.x, 0.0, p.z), Vector3.UP]
	if p.z < wall_z and p.y < 3.0:
		return [Vector3(p.x, p.y, wall_z), Vector3.BACK]
	if absf(p.x) > wall_x and p.y < 3.0 and p.z < wall_z + 2.3:
		return [Vector3(signf(p.x) * wall_x, p.y, p.z), Vector3(-signf(p.x), 0, 0)]
	return []


func _process(delta: float) -> void:
	_time += delta
	_splat_material.set_shader_parameter("now", _time)
	for g in _growing:
		g[2] += delta
		var k := clampf(g[2] / g[3], 0.0, 1.0)
		var full: Transform3D = g[1]
		var slot: int = g[0]
		if splats[slot][1] >= RUN * 4:  # runs creep downward from their top
			var tall := full.basis.z.length()
			var now_ := 0.15 + 0.85 * sin(k * PI * 0.5)
			var t := Transform3D(Basis(full.basis.x, full.basis.y, full.basis.z * now_), full.origin - full.basis.z.normalized() * tall * 0.9 * (1.0 - now_))
			_splat_multi.set_instance_transform(slot, t)
		else:
			var s := 0.25 + 0.75 * sin(k * PI * 0.5)
			_splat_multi.set_instance_transform(slot, Transform3D(full.basis.scaled_local(Vector3(s, 1, s)), full.origin))
	_growing = _growing.filter(func(g): return g[2] < g[3])
	_fly(delta)
	_tumble(delta)
	_drift(delta)


func _fly(delta: float) -> void:
	var kept: Array = []
	for d in _drops:
		d[1].y -= 9.8 * delta
		d[0] += d[1] * delta
		var hit := _met(d[0])
		if hit.is_empty():
			kept.append(d)
			continue
		var size: float = d[2]
		var v: Vector3 = d[1]
		var speed := v.length()
		if size > 0.0085 and randf() < 0.7:
			if speed > 2.2 and randf() < 0.75:
				streak(hit[0], size * randf_range(4.0, 8.0), hit[1], v)
			else:
				splat(hit[0], size * randf_range(4.0, 9.0), 0.0, hit[1])
		elif randf() < 0.3:
			streak(hit[0], size * 4.5, hit[1], v)
	_drops = kept
	_drop_multi.visible_instance_count = _drops.size()
	for i in _drops.size():
		var v: Vector3 = _drops[i][1]
		var way := v.normalized()
		var b := Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
		b = b.scaled_local(Vector3(1, 1, 1.0 + v.length() * 0.9) * _drops[i][2] * scale_bits)
		_drop_multi.set_instance_transform(i, Transform3D(b, _drops[i][0]))


func _tumble(delta: float) -> void:
	var count := [0, 0, 0, 0, 0, 0]
	for l in _lumps:
		if not l.rest:
			if l.stuck > 0.0:  # slapped on a wall: hang, then creep down leaving a trail
				l.stuck -= delta
				if l.stuck < 1.4:
					l.p += Vector3.DOWN * 0.22 * delta
					l.marked -= delta
					if l.marked <= 0.0:
						l.marked = 0.12
						splat(l.p - l.wall * l.size * 0.4 + Vector3.UP * l.size, l.size * 0.9, 0.0, l.wall)
				if l.stuck <= 0.0 or l.p.y < l.size:
					l.stuck = 0.0
					l.v = l.wall * 0.3
			else:
				l.v.y -= 9.8 * delta
				l.p += l.v * delta
				l.turn = (Basis.from_euler(l.spin * delta) * l.turn).orthonormalized()
				var hit := _met(l.p - Vector3.UP * l.size * 0.6)
				if not hit.is_empty():
					var n: Vector3 = hit[1]
					var speed: float = l.v.length()
					if n.y > 0.5:
						l.p.y = l.size * 0.6
						if speed > 1.2 and l.marked <= 0.0:
							streak(hit[0], l.size * 2.2, n, l.v)
							l.marked = 0.2
						l.v = Vector3(l.v.x * 0.5, absf(l.v.y) * 0.22, l.v.z * 0.5)
						l.spin *= 0.5
						if l.v.length() < 0.35:
							l.rest = true
							splat(hit[0], l.size * 2.0, 2.0, n)
					else:
						l.p += n * (n.dot(hit[0] - l.p) + l.size * 0.5)
						splat(hit[0], l.size * 3.0, 0.0, n)
						if speed > 2.0 and randf() < 0.7:
							l.stuck = randf_range(1.8, 4.0)
							l.wall = n
							l.v = Vector3.ZERO
						else:
							l.v = (l.v as Vector3).bounce(n) * 0.25
				l.marked = maxf(0.0, l.marked - delta)
		var k: int = l.kind
		var squash := Vector3(1.25, 0.6, 1.25) if l.rest and k < 4 else Vector3.ONE
		var basis: Basis = (l.turn as Basis).scaled(squash * float(l.size) * scale_bits)
		_lump_multis[k].set_instance_transform(count[k], Transform3D(basis, l.p))
		count[k] += 1
	for k in 6:
		_lump_multis[k].visible_instance_count = count[k]


func _drift(delta: float) -> void:
	for m in _mists:
		m[3] += delta
		m[1] *= 1.0 - delta * 3.0
		m[1].y -= 0.9 * delta
		m[0] += m[1] * delta
	_mists = _mists.filter(func(m): return m[3] < m[4])
	_mist_multi.visible_instance_count = _mists.size()
	for i in _mists.size():
		var m: Array = _mists[i]
		var age: float = m[3] / m[4]
		var s: float = m[2] * (0.5 + age * 1.6)
		_mist_multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), m[0]))
		_mist_multi.set_instance_custom_data(i, Color((1.0 - age) * 0.75, i % 17, 0, 0))
