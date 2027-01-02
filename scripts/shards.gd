extends MultiMeshInstance3D
# Glass shards and wood splinters, thrown here once each and flown by shaders/shard.gdshader, so they cost the
# processor nothing afterwards. One draw for all of them.
const MOST := 900

var _look: ShaderMaterial
var _next := 0
var _till := 0.0
var _clock := 0.0

func _ready() -> void:
	var face := QuadMesh.new()
	_look = ShaderMaterial.new()
	_look.shader = preload("res://shaders/shard.gdshader")
	face.material = _look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = face
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-100, -5, -100), Vector3(200, 20, 200))

func add(at: Vector3, v: Vector3, life: float, long: float, wide: float, color: Color) -> void:
	multimesh.set_instance_transform(_next, Transform3D(Basis(v, Vector3(_clock, life, long), Vector3(wide, randf() * 50.0, randf() * TAU)), at))
	multimesh.set_instance_color(_next, color)
	_next = (_next + 1) % MOST
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _next if _next else MOST)
	_till = maxf(_till, _clock + life)

# A pane giving way: `across` is half its width as a direction, `low` its foot. Most of it drops, and what was
# hit is blown out along `way`.
func pane(low: Vector3, across: Vector3, high: float, way: Vector3, many: int) -> void:
	for i in many:
		var y := randf()
		var at := low + across * randf_range(-1.0, 1.0) + Vector3.UP * y * high
		var big := randf()
		big = 0.03 + 0.17 * big * big
		var hard := randf()
		var v := way * (0.3 + 5.5 * hard * hard) + Vector3(randf_range(-0.9, 0.9), randf_range(-0.6, 1.6), randf_range(-0.9, 0.9))
		add(at, v, randf_range(4.0, 9.0), big, big * randf_range(0.35, 0.9), Color(0.035, 0.07, 0.08, 1.0))

func splinters(at: Vector3, way: Vector3, many: int, color: Color, speed := 5.0) -> void:
	for i in many:
		var d := (way + Vector3(randf_range(-0.8, 0.8), randf_range(0.0, 1.1), randf_range(-0.8, 0.8))).normalized()
		var long := randf()
		long = 0.05 + 0.26 * long * long
		add(at + Vector3(randf_range(-0.12, 0.12), randf_range(-0.15, 0.15), randf_range(-0.12, 0.12)), d * speed * randf_range(0.25, 1.2), randf_range(5.0, 10.0),
			long, randf_range(0.01, 0.04), Color(color * randf_range(0.45, 1.05), 0.0))

func _process(delta: float) -> void:
	_clock += delta
	if _next == 0 and multimesh.visible_instance_count == 0:
		return
	if _clock > _till:
		_next = 0
		multimesh.visible_instance_count = 0
		return
	_look.set_shader_parameter("now", _clock)
