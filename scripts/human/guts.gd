extends Node3D
## What spills from a body cut through the middle: lengths of gut that hang, stretch between the two
## halves, drag across the floor and tear when pulled too far.

const GRAVITY := 9.8
const SIDES := 7

var ropes: Array = []      # {p, q, ends: [[body, bone, rest point] or null, ...], step, fat, tint, still}
var _mesh := ArrayMesh.new()
var _draw := MeshInstance3D.new()
var _quiet := 0.0
var _age := 0.0

static var _skin: StandardMaterial3D


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.vertex_color_use_as_albedo = true
		_skin.roughness = 0.2
		_skin.emission_enabled = true
		_skin.emission = Color(0.05, 0.004, 0.004)
	_draw.mesh = _mesh
	_draw.material_override = _skin
	add_child(_draw)
	add_to_group("gore")


## upper and lower are [human, bone index, rest point]: where the two halves were one.
func spill(upper: Array, lower: Array) -> void:
	# one long loop still joining the halves, and loose lengths out of each
	_rope([upper, lower], 24, 0.04, 0.028, Color(0.3, 0.085, 0.08))
	_rope([lower, null], 17, 0.035, 0.027, Color(0.25, 0.062, 0.06))
	_rope([upper, null], 11, 0.035, 0.024, Color(0.27, 0.075, 0.062))
	_rope([upper, null], 7, 0.034, 0.012, Color(0.14, 0.01, 0.008))
	_rope([lower, null], 6, 0.034, 0.036, Color(0.17, 0.014, 0.012))


func _anchor(end: Array) -> Vector3:
	var body = end[0]
	return body.skeleton.global_transform * (body._carry(end[1]) * (end[2] as Vector3))


func _rope(ends: Array, count: int, step: float, fat: float, tint: Color) -> void:
	var from := _anchor(ends[0])
	var p := PackedVector3Array()
	var q := PackedVector3Array()
	var turn := randf() * TAU
	for i in count:
		# starts coiled up inside, thrown out with a jolt
		var at := from + Vector3(cos(turn + i * 0.9), sin(i * 0.6) * 0.5, sin(turn + i * 0.9)) * 0.05
		p.append(at)
		q.append(at - Vector3(randfn(0, 0.5), randfn(0.6, 0.6), randfn(0, 0.5)) / 60.0)
	ropes.append({"p": p, "q": q, "ends": ends, "step": step, "fat": fat, "tint": tint})


func _physics_process(delta: float) -> void:
	_age += delta
	var alive := false
	for r in ropes:
		for k in r.ends.size():
			if r.ends[k] != null:
				if not is_instance_valid(r.ends[k][0]):
					r.ends[k] = null
				else:
					alive = true
	if not alive and _age > 20.0:
		queue_free()
		return
	var space := get_world_3d().direct_space_state
	var moved := 0.0
	for r in ropes:
		var p: PackedVector3Array = r.p
		var q: PackedVector3Array = r.q
		var fat: float = r.fat
		var step: float = r.step
		for i in p.size():
			var v := (p[i] - q[i]) * 0.985
			moved = maxf(moved, v.length())
			q[i] = p[i]
			p[i] += v + Vector3.DOWN * GRAVITY * delta * delta
		var a: Variant = _anchor(r.ends[0]) if r.ends[0] != null else null
		var b: Variant = _anchor(r.ends[1]) if r.ends[1] != null else null
		# pulled far past its length: it parts
		if a != null and b != null and (a as Vector3).distance_to(b) > step * p.size() * 1.15:
			var body = r.ends[0][0]
			body.bled.emit(a, ((b as Vector3) - (a as Vector3)).normalized(), 2.5)
			r.ends[1] = null
			b = null
		for pass_ in 6:
			if a != null:
				p[0] = a
			if b != null:
				p[p.size() - 1] = b
			for i in p.size() - 1:
				var d := p[i + 1] - p[i]
				var length := d.length()
				if length < 0.0001:
					continue
				var fix := d * (0.5 * (length - step) / length)
				p[i] += fix
				p[i + 1] -= fix
		for i in p.size():
			if p[i].y < fat:  # on the floor: it drags and stays put
				p[i].y = fat
				q[i] = q[i].lerp(p[i], 0.35)
			elif (i & 1) == 0 and q[i].distance_squared_to(p[i]) > 0.0001:
				var ray := PhysicsRayQueryParameters3D.create(q[i], p[i] + (p[i] - q[i]).normalized() * fat, 1)
				var hit := space.intersect_ray(ray)
				if hit:
					p[i] = hit.position + hit.normal * fat
					q[i] = p[i]
		r.p = p
		r.q = q
	_quiet = _quiet + delta if moved < 0.002 and _age > 1.0 else 0.0
	if _quiet < 0.6:
		_rebuild()


func _rebuild() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var index := PackedInt32Array()
	for r in ropes:
		var p: PackedVector3Array = r.p
		var first := v.size()
		var u := Vector3.RIGHT
		for i in p.size():
			var t := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
			if t.length() < 0.5:
				t = Vector3.UP
			u = u - t * u.dot(t)
			if u.length() < 0.01:
				u = t.cross(Vector3.FORWARD if absf(t.z) < 0.9 else Vector3.RIGHT)
			u = u.normalized()
			var w := t.cross(u)
			# pinched and swollen along its length, closed at the loose ends
			var wide: float = r.fat * (0.72 + 0.5 * absf(sin(i * 1.15)) + 0.12 * sin(i * 5.3))  # in knotted lengths
			if i == 0 or i == p.size() - 1:
				wide *= 0.35
			var tint: Color = r.tint
			tint = tint.lerp(Color(0.07, 0.0, 0.0), clampf(0.5 + 0.6 * sin(i * 1.3 + p.size()), 0.0, 1.0) * 0.55)
			for j in SIDES:
				var a := TAU * j / SIDES
				var out := u * cos(a) + w * sin(a)
				v.append(p[i] + out * wide)
				n.append(out)
				c.append(tint if (j + i) % 5 else tint.darkened(0.25))
		for i in p.size() - 1:
			for j in SIDES:
				var x := first + i * SIDES + j
				var y := first + i * SIDES + (j + 1) % SIDES
				index.append_array([x, y + SIDES, y, x, x + SIDES, y + SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = index
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
