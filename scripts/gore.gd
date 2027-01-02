extends Node3D
# Blood, limp bodies and the solid shapes they fall on. Only rooms with people in them have one.
# Blood drops and splats began as the stand-in from the human enemy lab.
const SPLATS := 170
const DROPS := 420
const BODIES := 14

var game: Node
var drops: Array = []            # [position, velocity, size]
var splats: Array = []
var multi := MultiMesh.new()
var _shader := Shader.new()
var _solid: StaticBody3D
var _solid_of := 0
var _check := 0.0

func _ready() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.12, 0.002, 0.002)
	m.roughness = 0.5
	m.metallic_specular = 0.15
	mesh.material = m
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = DROPS
	multi.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = multi
	mi.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 20, 100))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = noise(p * 3.0 + seed) * 0.5 + noise(p * 8.0 + seed * 2.0) * 0.28;
	float d = length(p) + n - 0.38;
	float spot = step(0.74, noise(p * 11.0 + seed * 3.0)) * step(length(p), 0.98);
	ALBEDO = mix(vec3(0.05, 0.001, 0.001), vec3(0.11, 0.002, 0.002), smoothstep(0.3, 0.8, d));
	ROUGHNESS = 0.3;
	SPECULAR = 0.3;
	ALPHA = max(smoothstep(0.75, 0.68, d), spot) * 0.96;
}
"""
	_solidify()

# ---------------- what bodies fall on ----------------

# The game itself is flat, so its walls and floor become real boxes only for limp bodies.
func _solidify() -> void:
	var level: Node = game.level
	var key := hash([level.walls, level.gaps])
	if _solid and key == _solid_of:
		return
	_solid_of = key
	if _solid:
		_solid.queue_free()
	_solid = StaticBody3D.new()
	_solid.collision_layer = 1
	_solid.collision_mask = 0
	add_child(_solid)
	var half: Vector2 = level.HALF
	# The floor, with the gaps cut out of it.
	var floor_: Array = [Rect2(-half - Vector2(2, 2), half * 2.0 + Vector2(4, 4))]
	for g: Rect2 in level.gaps:
		var left: Array = []
		for r: Rect2 in floor_:
			if not r.intersects(g):
				left.append(r)
				continue
			var x := r.intersection(g)
			left.append(Rect2(r.position, Vector2(r.size.x, x.position.y - r.position.y)))
			left.append(Rect2(Vector2(r.position.x, x.end.y), Vector2(r.size.x, r.end.y - x.end.y)))
			left.append(Rect2(Vector2(r.position.x, x.position.y), Vector2(x.position.x - r.position.x, x.size.y)))
			left.append(Rect2(Vector2(x.end.x, x.position.y), Vector2(r.end.x - x.end.x, x.size.y)))
		floor_ = left.filter(func(r: Rect2) -> bool: return r.size.x > 0.01 and r.size.y > 0.01)
	for r: Rect2 in floor_:
		_box(r, -1.0, 0.0)
	for i in level.walls.size():
		if level.walls[i].position.x < 500.0:
			_box(level.walls[i], 0.0, 1.15 if level.low[i] else 3.4)
	_box(Rect2(-half.x - 1.0, -half.y - 1.0, half.x * 2.0 + 2.0, 1.0), 0.0, 4.0)
	_box(Rect2(-half.x - 1.0, half.y, half.x * 2.0 + 2.0, 1.0), 0.0, 4.0)
	_box(Rect2(-half.x - 1.0, -half.y, 1.0, half.y * 2.0), 0.0, 4.0)
	_box(Rect2(half.x, -half.y, 1.0, half.y * 2.0), 0.0, 4.0)

func _box(r: Rect2, from: float, to: float) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(r.size.x, to - from, r.size.y)
	c.shape = b
	c.position = Vector3(r.get_center().x, (from + to) * 0.5, r.get_center().y)
	_solid.add_child(c)

# ---------------- bodies ----------------

# Takes over someone who has died, or is about to be cut up.
func take(h: Node3D) -> void:
	_solidify()
	h.scale = Vector3.ONE
	h.splattered.connect(splatter)
	h.add_to_group("gore")

func pool(h: Node3D) -> void:
	get_tree().create_timer(1.6, false).timeout.connect(_pool_now.bind(h.get_instance_id()))

func _pool_now(id: int) -> void:
	var h: Object = instance_from_id(id)
	if h and h.is_inside_tree():
		var at: Vector3 = h.skeleton.global_transform * h._pose(h.bone("hips")).origin
		if at.y < 1.0 and at.y > -0.5:
			splat(Vector3(at.x, 0.0, at.z), 0.8, 5.0)

# The oldest remains go first.
func _clear_old() -> void:
	var all := get_children().filter(func(n: Node) -> bool: return n.is_in_group("gore") and not n.is_queued_for_deletion())
	for i in all.size():
		if i < all.size() - BODIES or all[i].global_position.y < -12.0:
			all[i].queue_free()

# ---------------- blood ----------------

func spray(at: Vector3, direction: Vector3, amount: float) -> void:
	for i in int(amount * 11.0):
		var v := direction * randf_range(0.8, 4.0) + Vector3(randfn(0, 0.6), randfn(0.4, 0.6), randfn(0, 0.6))
		drops.append([at, v, randf_range(0.006, 0.02)])
	while drops.size() > DROPS:
		drops.pop_front()

func splatter(at: Vector3, normal: Vector3, speed: float) -> void:
	if speed <= 0.0:
		return
	splat(at, clampf(speed * 0.075, 0.18, 0.8), 0.15, normal)
	for i in mini(5, int(speed * 0.6)):
		var side := Vector3(randfn(0, 0.3), randfn(0, 0.3), randfn(0, 0.3))
		side -= normal * side.dot(normal)
		splat(at + side, randf_range(0.03, 0.1), 0.0, normal)

# On whatever faces `normal`. On a wall it also runs down.
func splat(at: Vector3, size: float, grow := 0.0, normal := Vector3.UP) -> void:
	if normal.y > 0.7 and game.level.gap_at(Vector2(at.x, at.z)):
		return
	var mi := _quad(size)
	mi.position = at + normal * (0.014 + (splats.size() % 200) * 0.00004)
	mi.basis = Basis(Quaternion(Vector3.UP, normal.normalized())) * Basis(Vector3.UP, randf() * TAU)
	if grow > 0.0:
		var full := mi.basis
		mi.scale = Vector3.ONE * 0.2
		mi.create_tween().tween_property(mi, "basis", full, grow).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	if absf(normal.y) < 0.5 and size > 0.15:
		var side := normal.cross(Vector3.UP).normalized()
		for i in int(size * 8.0):
			_run(at + side * randf_range(-0.6, 0.6) * size - Vector3.UP * randf_range(0.0, 0.4) * size, normal)

func _run(from: Vector3, normal: Vector3) -> void:
	var long := randf_range(0.2, 0.9)
	var wide := randf_range(0.015, 0.035)
	var mi := _quad(1.0)
	var side := normal.cross(Vector3.UP).normalized()
	var face := Basis(side, normal, side.cross(normal))
	mi.basis = face.scaled_local(Vector3(wide, 1.0, 0.02))
	mi.position = from + normal * 0.016
	var t := mi.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	var seconds := randf_range(2.0, 5.0)
	t.tween_property(mi, "basis", face.scaled_local(Vector3(wide, 1.0, long * 0.5)), seconds)
	t.tween_property(mi, "position", mi.position - Vector3.UP * long * 0.5, seconds)

func _quad(size: float) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * size * 2.0
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("seed", randf() * 100.0)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	splats.append(mi)
	if splats.size() > SPLATS:
		splats.pop_front().queue_free()
	return mi

func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		_solidify()
		_clear_old()
	var kept: Array = []
	for d in drops:
		d[1].y -= 9.8 * delta
		d[0] += d[1] * delta
		if d[0].y > 0.0:
			if _in_wall(d[0]):
				if randf() < 0.3:
					var n := Vector3(-signf(d[1].x), 0, 0) if absf(d[1].x) > absf(d[1].z) else Vector3(0, 0, -signf(d[1].z))
					splat(d[0] - d[1] * delta, d[2] * randf_range(4.0, 9.0), 0.0, n)
			else:
				kept.append(d)
		elif d[0].y > -3.0 and game.level.gap_at(Vector2(d[0].x, d[0].z)):
			kept.append(d)
		elif randf() < 0.25:
			splat(Vector3(d[0].x, 0.0, d[0].z), d[2] * randf_range(4.0, 11.0))
	drops = kept
	multi.visible_instance_count = drops.size()
	for i in drops.size():
		var v: Vector3 = drops[i][1]
		var b := Basis.looking_at(v.normalized(), Vector3.UP if absf(v.normalized().y) < 0.98 else Vector3.RIGHT)
		multi.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(1, 1, 1.0 + v.length() * 1.1) * drops[i][2]), drops[i][0]))

func _in_wall(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	for i in game.level.walls.size():
		if game.level.walls[i].has_point(q) and p.y < (1.15 if game.level.low[i] else 3.4):
			return true
	return false
