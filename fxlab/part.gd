class_name FxPart
extends MeshInstance3D
# One rigid piece of metal: a rounded box that can be shot, dented, holed and torn off.
# Wounds live in the metal shader; FxPart.add_wound() is all another script needs to mark it.

const METAL := preload("res://shaders/metal.gdshader")
const MAX_WOUNDS := 32
static var meshes := {}

var size := Vector3.ONE
var bevel := 0.03
var hp := 40.0
var full_hp := 40.0
var kind := "frame"          # "armor" shears off, "frame" takes its children with it
var thin := false            # rounds punch clean through
var children_parts: Array = []
var owner_bot: Node = null
var body: RigidBody3D = null # set once it has come loose
var mat := ShaderMaterial.new()
var _pos := PackedVector4Array()
var _nrm := PackedVector4Array()
var _dir := PackedVector4Array()
var _next := 0
var _used := 0

static func make(dims: Vector3, round_by: float, paint: Color, painted := 1.0, holes_show_through := false) -> FxPart:
	var p := FxPart.new()
	p.size = dims
	p.bevel = minf(round_by, minf(dims.x, minf(dims.y, dims.z)) * 0.5)
	p.mesh = rounded_box(dims, p.bevel)
	p.mat.shader = METAL
	p.mat.set_shader_parameter("paint", paint)
	p.mat.set_shader_parameter("painted", painted)
	p.mat.set_shader_parameter("half_size", dims * 0.5)
	p.mat.set_shader_parameter("see_through", holes_show_through)
	p.mat.set_shader_parameter("seed", randf() * 20.0)
	p._pos.resize(MAX_WOUNDS)
	p._nrm.resize(MAX_WOUNDS)
	p._dir.resize(MAX_WOUNDS)
	p.material_override = p.mat
	p.thin = holes_show_through
	return p

# A box fine enough to dent, with its edges and corners rounded off.
static func rounded_box(dims: Vector3, r: float) -> ArrayMesh:
	var key := [dims, r]
	if meshes.has(key):
		return meshes[key]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	var h := dims * 0.5
	var inner := h - Vector3.ONE * r
	for face in 6:
		var axis := face / 2
		var s := 1.0 if face % 2 == 0 else -1.0
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var lu := _lines(h[u], r, dims[u])
		var lv := _lines(h[v], r, dims[v])
		var base := verts.size()
		for b in lv:
			for a in lu:
				var q := Vector3.ZERO
				q[axis] = h[axis] * s
				q[u] = a
				q[v] = b
				var c := q.clamp(-inner, inner)
				var n := (q - c).normalized()
				verts.append(c + n * r)
				normals.append(n)
		var w := lu.size()
		for j in lv.size() - 1:
			for i in w - 1:
				var k := base + j * w + i
				if s > 0.0:
					idx.append_array([k, k + w + 1, k + 1, k, k + w, k + w + 1])
				else:
					idx.append_array([k, k + 1, k + w + 1, k, k + w + 1, k + w])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	meshes[key] = m
	return m

static func _lines(h: float, r: float, span: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in 4:
		out.append(-h + r * i / 4.0)
	var flat := 2.0 * (h - r)
	var n := clampi(int(flat / 0.014), 1, 90)
	for i in n + 1:
		out.append(-(h - r) + flat * i / n)
	for i in range(1, 5):
		out.append(h - r + r * i / 4.0)
	return out

func _sdf(p: Vector3) -> float:
	var q := p.abs() - (size * 0.5 - Vector3.ONE * bevel)
	return q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0) - bevel

# Where a ray (in world space) meets this piece. Empty if it misses.
func trace(from: Vector3, dir: Vector3, max_t: float) -> Dictionary:
	var inv := global_transform.affine_inverse()
	var o := inv * from
	var d := inv.basis * dir
	var h := size * 0.5
	var t0 := 0.0
	var t1 := max_t
	for a in 3:
		if absf(d[a]) < 1e-6:
			if absf(o[a]) > h[a]:
				return {}
			continue
		var x := (-h[a] - o[a]) / d[a]
		var y := (h[a] - o[a]) / d[a]
		t0 = maxf(t0, minf(x, y))
		t1 = minf(t1, maxf(x, y))
	if t0 > t1:
		return {}
	var t := t0
	for i in 24:
		var dist := _sdf(o + d * t)
		if dist < 0.002:
			var lp := o + d * t
			var e := 0.003
			var n := Vector3(
				_sdf(lp + Vector3(e, 0, 0)) - _sdf(lp - Vector3(e, 0, 0)),
				_sdf(lp + Vector3(0, e, 0)) - _sdf(lp - Vector3(0, e, 0)),
				_sdf(lp + Vector3(0, 0, e)) - _sdf(lp - Vector3(0, 0, e))).normalized()
			# The far side, for rounds that go through.
			var out_t := t1
			for j in 24:
				var back := _sdf(o + d * out_t)
				if back < 0.002:
					break
				out_t -= back
			return {"part": self, "t": t, "local": lp, "normal": n, "pos": global_transform * lp,
				"world_normal": (global_transform.basis * n).normalized(), "exit": global_transform * (o + d * out_t), "exit_local": o + d * out_t}
		t += dist
		if t > t1:
			break
	return {}

# kind: 0 hole, 1 dent, 2 gouge, 3 scorch, 4 exit wound, 5 lance burn. run is a gouge's line, local.
func add_wound(local: Vector3, normal: Vector3, radius: float, wound: int, now: float, run := Vector3.ZERO) -> void:
	_pos[_next] = Vector4(local.x, local.y, local.z, radius)
	_nrm[_next] = Vector4(normal.x, normal.y, normal.z, wound)
	_dir[_next] = Vector4(run.x, run.y, run.z, now)
	_next = (_next + 1) % MAX_WOUNDS
	_used = mini(_used + 1, MAX_WOUNDS)
	mat.set_shader_parameter("w_pos", _pos)
	mat.set_shader_parameter("w_nrm", _nrm)
	mat.set_shader_parameter("w_dir", _dir)
	mat.set_shader_parameter("count", _used)

# Comes loose and becomes a tumbling body.
func come_loose(into: Node, push: Vector3, at: Vector3) -> void:
	if body != null:
		return
	var b := RigidBody3D.new()
	b.mass = clampf(size.x * size.y * size.z * 400.0, 0.4, 25.0)
	b.continuous_cd = true
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.25
	phys.friction = 0.7
	b.physics_material_override = phys
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size.max(Vector3.ONE * 0.05) * 0.94
	shape.shape = box
	b.add_child(shape)
	into.add_child(b)
	b.global_transform = global_transform.orthonormalized()
	reparent(b)
	transform = Transform3D.IDENTITY
	body = b
	b.apply_impulse(push * b.mass, (at - b.global_position).limit_length(0.3))
	b.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
