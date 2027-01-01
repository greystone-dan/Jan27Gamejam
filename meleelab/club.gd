extends Node3D
# The cable folded in half and held like a club, drawn as the demo draws it (scripts/club.gd on
# the demo branch): the far end follows the fist a moment later, so it drags and whips through.
const N := 33
const BANDS := [0.14, 0.55]
const LAG := 0.035
const BEND := 0.4
const THICK := 0.048
const REACH := 1.44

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
var _led: Array = []
var _now := 0.0
var _since := 0.0
var _was_hand := Vector3.ZERO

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
	# Two thin straps, and the same lit collar the cable has round the fold.
	for i in BANDS.size():
		var band := Node3D.new()
		add_child(band)
		block(band, Vector3(0.18, 0.03, 0.1), iron)
		_bands.append(band)
	_head = Node3D.new()
	add_child(_head)
	var collar := CylinderMesh.new()
	collar.top_radius = 0.055
	collar.bottom_radius = 0.055
	collar.height = 0.05
	collar.radial_segments = 10
	var ring := MeshInstance3D.new()
	ring.mesh = collar
	ring.material_override = _glow
	ring.rotation.z = PI / 2
	_head.add_child(ring)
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
	var wide := THICK * (1.04 + 0.35 * smoothstep(0.7, 0.9, a)) * sqrt(maxf(0.0, 1.0 - pow(a, 12.0)))
	return hand + dir * (a * REACH - 0.12) + across * wide * (-1.0 if i < N / 2 else 1.0)

# swinging: the blow is live, so leave a streak. charge: 0 to 1.
func drive(delta: float, hand: Vector3, dir: Vector3, swinging: bool, charge: float) -> void:
	_now += delta
	if p.size() == 0 or p[0].distance_to(hand) > 3.0:
		_led.clear()
		p.resize(N)
		v.resize(N)
		for i in N:
			p[i] = _place(i, hand, dir)
	_led.push_front([_now, dir])
	while _led.size() > 2 and _now - _led[-2][0] > 0.15:
		_led.pop_back()
	was = p.duplicate()
	for i in N:
		var far := _out(i)
		# It is heavy cable, not string: the fold never trails the fist by more than BEND.
		var trail := _late(far * far * LAG)
		var bent := trail.angle_to(dir)
		if bent > BEND * far:
			trail = dir.slerp(trail, BEND * far / bent)
		var at := _place(i, hand, trail)
		at.y = maxf(at.y, THICK)
		p[i] = at
		v[i] = (at - was[i]) / maxf(delta, 0.001)
	# The streak starts once the wind-up has passed, so it only draws the cut itself.
	_since = _since + delta if swinging else 0.0
	if _since > 0.06 and v[N / 2].length() > 7.0:
		for k in range(3, -1, -1):
			var d := _late(LAG + delta * k / 4.0)
			var from := hand.lerp(_was_hand, k / 4.0)
			_past.push_front([from + d * REACH * 0.8, from + d * (REACH - 0.05)])
		while _past.size() > 32:
			_past.pop_back()
	elif _past.size():
		_past.resize(maxi(0, _past.size() - 6))
	_was_hand = hand
	_draw(charge)

# Which way it pointed this long ago.
func _late(ago: float) -> Vector3:
	var then := _now - ago
	for i in range(1, _led.size()):
		if _led[i][0] <= then:
			var a: Array = _led[i]
			var b: Array = _led[i - 1]
			var k: float = (then - a[0]) / maxf(b[0] - a[0], 0.0001)
			return (a[1] as Vector3).slerp(b[1], clampf(k, 0.0, 1.0))
	return _led[-1][1]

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
			_trail.surface_set_color(Color(1.0, 0.55, 0.2, 0.3 * fade))
			_trail.surface_add_vertex(_past[i][1])
		_trail.surface_end()

static func _frame(at: Vector3, across: Vector3, along: Vector3) -> Transform3D:
	var y := along.normalized()
	var x := (across - y * across.dot(y)).normalized()
	if x.length() < 0.5:
		x = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)
