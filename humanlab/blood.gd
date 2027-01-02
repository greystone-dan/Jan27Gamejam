extends Node3D
## Stand-in blood for this lab only: thrown drops that leave splats, and pools that spread.
## In the game, connect Human.bled to the effects code instead (the effects lab's Fx.splash and Fx.decal).

var drops: Array = []   # [position, velocity, size]
var multi := MultiMesh.new()
var splats: Array = []
var splat_shader := Shader.new()
const MAX := 900
var wall_z := -100.0


func _ready() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.11, 0.002, 0.002)
	m.roughness = 0.12
	mesh.material = m
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = MAX
	multi.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = multi
	mi.custom_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 20, 100))
	add_child(mi)
	splat_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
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
	ALBEDO = mix(vec3(0.09, 0.002, 0.002), vec3(0.17, 0.006, 0.004), smoothstep(0.3, 0.8, d));
	ROUGHNESS = 0.07;
	SPECULAR = 0.6;
	ALPHA = max(smoothstep(0.75, 0.68, d), spot) * 0.96;
}
"""


func spray(at: Vector3, direction: Vector3, amount: float) -> void:
	for i in int(amount * 12.0):
		var v := direction * randf_range(0.8, 3.2) + Vector3(randfn(0, 0.5), randfn(0.3, 0.5), randfn(0, 0.5))
		drops.append([at, v, randf_range(0.004, 0.012)])
	while drops.size() > MAX:
		drops.pop_front()


## A splat on whatever faces `normal`; on a wall it also runs down.
func splat(at: Vector3, size: float, grow := 0.0, normal := Vector3.UP) -> void:
	var mi := _quad(size)
	mi.position = at + normal * (0.003 + (splats.size() % 200) * 0.00003)
	mi.basis = Basis(Quaternion(Vector3.UP, normal.normalized())) * Basis(Vector3.UP, randf() * TAU)
	if grow > 0.0:
		var full := mi.basis
		mi.scale = Vector3.ONE * 0.2
		create_tween().tween_property(mi, "basis", full, grow).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	if absf(normal.y) < 0.5 and size > 0.12:
		var side := normal.cross(Vector3.UP).normalized()
		for i in int(size * 12.0):
			_run(at + side * randf_range(-0.6, 0.6) * size - Vector3.UP * randf_range(0.0, 0.4) * size, normal)


func _run(from: Vector3, normal: Vector3) -> void:
	var long := randf_range(0.15, 0.7)
	var wide := randf_range(0.012, 0.03)
	var mi := _quad(1.0)
	var side := normal.cross(Vector3.UP).normalized()
	var face := Basis(side, normal, side.cross(normal))
	mi.basis = face.scaled_local(Vector3(wide, 1.0, 0.02))
	mi.position = from + normal * 0.005
	var t := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	var seconds := randf_range(2.0, 5.0)
	t.tween_property(mi, "basis", face.scaled_local(Vector3(wide, 1.0, long * 0.5)), seconds)
	t.tween_property(mi, "position", mi.position - Vector3.UP * long * 0.5, seconds)


func _quad(size: float) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * size * 2.0
	var m := ShaderMaterial.new()
	m.shader = splat_shader
	m.set_shader_parameter("seed", randf() * 100.0)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	add_child(mi)
	splats.append(mi)
	if splats.size() > 320:
		splats.pop_front().queue_free()
	return mi


func _process(delta: float) -> void:
	var kept: Array = []
	for d in drops:
		d[1].y -= 9.8 * delta
		d[0] += d[1] * delta
		if d[0].z < wall_z:
			if randf() < 0.35:
				splat(Vector3(d[0].x, d[0].y, wall_z), d[2] * randf_range(4.0, 11.0), 0.0, Vector3.BACK)
		elif d[0].y > 0.0:
			kept.append(d)
		elif randf() < 0.3:
			splat(d[0], d[2] * randf_range(4.0, 13.0))
	drops = kept
	multi.visible_instance_count = drops.size()
	for i in drops.size():
		var v: Vector3 = drops[i][1]
		var b := Basis.looking_at(v.normalized(), Vector3.UP if absf(v.normalized().y) < 0.98 else Vector3.RIGHT)
		b = b.scaled_local(Vector3(1, 1, 1.0 + v.length() * 1.1) * drops[i][2])
		multi.set_instance_transform(i, Transform3D(b, drops[i][0]))
