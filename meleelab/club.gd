extends Node3D
# The cable folded in half and held like a club: the demo's club (scripts/club.gd on the demo
# branch) with the swing logic taken out. Give it a grip and a direction every frame.
const N := 19
const BANDS := [0.1, 0.2, 0.44, 0.68]
const THICK := 0.048
const REACH := 1.65

var p := PackedVector3Array()
var v := PackedVector3Array()
var was := PackedVector3Array()
var _strands: MultiMesh
var _bands: Array[Node3D] = []
var _head: Node3D
var _lamp: OmniLight3D
var _glow: StandardMaterial3D
var _trail: ImmediateMesh
var _past: Array = []

static func paint(color: Color, metal := 0.0, rough := 0.6, glow := Color(0, 0, 0), power := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	if power > 0.0:
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = power
	return m

static func block(parent: Node, size: Vector3, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	parent.add_child(node)
	return node

func _ready() -> void:
	var rubber := paint(Color(0.03, 0.03, 0.034), 0.0, 0.32)
	rubber.rim_enabled = true
	rubber.rim = 0.6
	var hose := CylinderMesh.new()
	hose.top_radius = 1.0
	hose.bottom_radius = 1.0
	hose.height = 1.0
	hose.radial_segments = 8
	hose.rings = 1
	hose.material = rubber
	_strands = MultiMesh.new()
	_strands.transform_format = MultiMesh.TRANSFORM_3D
	_strands.mesh = hose
	_strands.instance_count = N - 1
	var n := MultiMeshInstance3D.new()
	n.multimesh = _strands
	n.custom_aabb = AABB(Vector3(-40, -6, -40), Vector3(80, 16, 80))
	add_child(n)
	var iron := paint(Color(0.3, 0.28, 0.26), 0.7, 0.4)
	_glow = paint(Color(0.2, 0.08, 0.02), 0.0, 1.0, Color(1.0, 0.45, 0.1), 2.0)
	for i in BANDS.size():
		var band := Node3D.new()
		add_child(band)
		block(band, Vector3(0.24, 0.07, 0.13), iron)
		block(band, Vector3(0.08, 0.025, 0.14), _glow)
		_bands.append(band)
	_head = Node3D.new()
	add_child(_head)
	block(_head, Vector3(0.28, 0.17, 0.17), iron)
	block(_head, Vector3(0.2, 0.09, 0.22), iron, Vector3(0, 0.05, 0))
	block(_head, Vector3(0.22, 0.022, 0.18), _glow, Vector3(0, -0.06, 0))
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.5, 0.2)
	_lamp.omni_range = 2.6
	add_child(_lamp)
	_trail = ImmediateMesh.new()
	var m := paint(Color(1, 1, 1))
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var t := MeshInstance3D.new()
	t.mesh = _trail
	t.material_override = m
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(t)

func _fat() -> float:
	return THICK / 0.042

func _out(i: int) -> float:
	return 1.0 - absf(float(i) / (N - 1) * 2.0 - 1.0)

func _place(i: int, hand: Vector3, dir: Vector3) -> Vector3:
	var a := _out(i)
	var across := dir.cross(Vector3.UP)
	across = across.normalized() if across.length() > 0.05 else Vector3.RIGHT
	var wide := 0.085 * _fat() * sqrt(maxf(0.0, 1.0 - pow(a, 8.0))) * (0.6 + 0.5 * a)
	return hand + dir * (a * REACH - 0.12) + across * wide * (-1.0 if i < N / 2 else 1.0)

# swinging: the blow is live, so leave a streak. charge: 0 to 1.
func drive(delta: float, hand: Vector3, dir: Vector3, swinging: bool, charge: float) -> void:
	if p.size() == 0 or p[0].distance_to(hand) > 3.0:
		p.resize(N)
		v.resize(N)
		for i in N:
			p[i] = _place(i, hand, dir)
			v[i] = Vector3.ZERO
	was = p.duplicate()
	if delta > 0.0:
		var steps := maxi(1, int(ceil(delta * 240.0)))
		var h := delta / steps
		for s in steps:
			for i in N:
				var far := _out(i)
				if far < 0.06:
					p[i] = _place(i, hand, dir)
					v[i] = Vector3.ZERO
					continue
				var k := lerpf(4200.0, 1700.0, far)
				v[i] += ((_place(i, hand, dir) - p[i]) * k - v[i] * sqrt(k) * 0.9) * h
				v[i].y -= 12.0 * far * h
				p[i] += v[i] * h
				if p[i].y < 0.07:
					p[i].y = 0.07
					v[i] *= 0.9
					v[i].y = maxf(0.0, v[i].y)
		if swinging and v[N / 2].length() > 5.0:
			_past.push_front([p[5].lerp(p[N - 6], 0.5), p[N / 2]])
			if _past.size() > 10:
				_past.pop_back()
		else:
			for k in 2:
				if _past.size():
					_past.pop_back()
	_draw(charge)

func tip() -> Vector3:
	return p[N / 2]

func _draw(charge: float) -> void:
	var fat := Vector3(_fat(), 1.0, _fat())
	for i in N - 1:
		var d := p[i + 1] - p[i]
		var far := maxf(d.length(), 0.01)
		d /= far
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		_strands.set_instance_transform(i, Transform3D(Basis(x * THICK, d * far * 1.15, -d.cross(x) * THICK), p[i] + d * far * 0.5))
	for k in BANDS.size():
		var at: float = BANDS[k] * (N / 2)
		var i := int(at)
		var a := p[i].lerp(p[i + 1], at - i)
		var b := p[N - 1 - i].lerp(p[N - 2 - i], at - i)
		_bands[k].transform = _frame((a + b) / 2.0, b - a, p[i + 1] - p[i]).scaled_local(fat)
	var end := N / 2
	_head.transform = _frame(tip(), p[end + 2] - p[end - 2], tip() - (p[end - 2] + p[end + 2]) / 2.0).scaled_local(fat)
	_glow.emission_energy_multiplier = 2.0 + charge * 8.0
	_lamp.position = tip() + Vector3.UP * 0.15
	_lamp.light_energy = 0.5 + charge * 2.0
	_trail.clear_surfaces()
	if _past.size() > 2:
		_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _past.size():
			var fade := pow(1.0 - float(i) / _past.size(), 2.0)
			_trail.surface_set_color(Color(0, 0, 0, 0))
			_trail.surface_add_vertex(_past[i][0])
			_trail.surface_set_color(Color(1.0, 0.55, 0.2, 0.55 * fade))
			_trail.surface_add_vertex(_past[i][1])
		_trail.surface_end()

static func _frame(at: Vector3, across: Vector3, along: Vector3) -> Transform3D:
	var y := along.normalized()
	var x := (across - y * across.dot(y)).normalized()
	if x.length() < 0.5:
		x = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)
