extends MeshInstance3D
# A smooth cable through a few dozen points: one clipped loop, drawn like the cable in his hand.
const Arm := preload("res://scripts/rope_arm.gd")
const LONG := 220                # points the shader takes
var _mat := ShaderMaterial.new()
var _pts := PackedVector4Array()
var _side := PackedVector4Array()

func _init(points: int) -> void:
	# Only the first `points` of the shader's line are used, so the tube stops there.
	var a: Array = Arm._tube(points * 2, 8).surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	for i in uv.size():
		uv[i].y *= float(points - 1) / (LONG - 1)
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh = m
	_mat.shader = preload("res://shaders/cable.gdshader")
	_mat.set_shader_parameter("radius", 0.036)
	material_override = _mat
	custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 12, 60))
	_pts.resize(LONG)
	_side.resize(LONG)

# The stripes are fixed to the cable. `zero` is how far along it they are counted from: wound in from
# both ends, that is the middle. Past point `cut` the cable does not run, so they stay where they are.
func draw(line: PackedVector3Array, zero := 0.0, cut := -1) -> void:
	var n := Vector3.UP
	var run := -zero / Arm.K
	var last := line.size() - 1
	for i in LONG:
		var k := mini(i, last)
		if i <= last:
			var d := (line[mini(i + 1, last)] - line[maxi(i - 1, 0)]).normalized()
			n = n - d * n.dot(d)
			n = n.normalized() if n.length() > 0.01 else d.cross(Vector3.RIGHT).normalized()
			if i > 0:
				run = 0.0 if i == cut else run + line[i].distance_to(line[i - 1]) / Arm.K
		# Where the count starts over, two points share one spot, or a whole run of stripes would be squeezed between them.
		var at := line[k - 1] if k == cut and k > 0 else line[k]
		_pts[i] = Vector4(at.x, at.y, at.z, run)
		_side[i] = Vector4(n.x, n.y, n.z, 0.0)
	_mat.set_shader_parameter("pts", _pts)
	_mat.set_shader_parameter("side", _side)

# The same with the stripes' place given at every point.
func lay(line: PackedVector3Array, marks: PackedFloat32Array) -> void:
	var n := Vector3.UP
	var last := line.size() - 1
	for i in LONG:
		var k := mini(i, last)
		if i <= last:
			var d := (line[mini(i + 1, last)] - line[maxi(i - 1, 0)]).normalized()
			n = n - d * n.dot(d)
			n = n.normalized() if n.length() > 0.01 else d.cross(Vector3.RIGHT).normalized()
		_pts[i] = Vector4(line[k].x, line[k].y, line[k].z, marks[k])
		_side[i] = Vector4(n.x, n.y, n.z, 0.0)
	_mat.set_shader_parameter("pts", _pts)
	_mat.set_shader_parameter("side", _side)
