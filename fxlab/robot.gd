class_name FxRobot
extends Node3D
# A stand-in combat robot built from separate metal parts, so every one can be hit and torn off.
# The game's own enemies can replace it: anything made of FxPart pieces gets the same damage.

const PAINTS := [Color(0.09, 0.115, 0.095), Color(0.22, 0.12, 0.02), Color(0.05, 0.07, 0.11)]
var parts: Array[FxPart] = []
var eye: MeshInstance3D
var eye_mat := StandardMaterial3D.new()
var eye_light := OmniLight3D.new()
var dead := false
var core: FxPart
var head: FxPart
var home := Vector3.ZERO
var lean := Vector2.ZERO
var lean_vel := Vector2.ZERO
var time := randf() * 10.0

func _init(paint_index := 0) -> void:
	var paint: Color = PAINTS[paint_index % PAINTS.size()]
	var dark := Color(0.04, 0.04, 0.042)
	var pelvis := _part(null, Vector3(0.38, 0.18, 0.24), 0.06, Vector3(0, 0.95, 0), dark, 0.4, 130)
	var spine := _part(pelvis, Vector3(0.13, 0.24, 0.13), 0.06, Vector3(0, 1.14, -0.02), dark, 0.0, 90)
	core = _part(spine, Vector3(0.56, 0.42, 0.3), 0.07, Vector3(0, 1.45, 0), paint, 0.55, 190)
	_armor(core, Vector3(0.24, 0.32, 0.035), Vector3(-0.135, 1.47, 0.18), paint, 110)
	_armor(core, Vector3(0.24, 0.32, 0.035), Vector3(0.135, 1.47, 0.18), paint, 110)
	_armor(core, Vector3(0.4, 0.34, 0.035), Vector3(0, 1.46, -0.18), paint, 90)
	var neck := _part(core, Vector3(0.1, 0.12, 0.1), 0.045, Vector3(0, 1.71, 0), dark, 0.0, 40)
	head = _part(neck, Vector3(0.24, 0.2, 0.26), 0.08, Vector3(0, 1.85, 0.02), paint, 1.0, 55)
	_armor(head, Vector3(0.27, 0.06, 0.2), Vector3(0, 1.965, 0.03), paint, 40)
	for s in [-1.0, 1.0]:
		var shoulder := _part(core, Vector3(0.17, 0.17, 0.17), 0.085, Vector3(0.38 * s, 1.58, 0), dark, 0.0, 70)
		_armor(shoulder, Vector3(0.22, 0.09, 0.25), Vector3(0.4 * s, 1.7, 0), paint, 60)
		var upper := _part(shoulder, Vector3(0.12, 0.3, 0.12), 0.05, Vector3(0.43 * s, 1.34, 0), dark, 0.2, 45)
		_armor(upper, Vector3(0.05, 0.22, 0.15), Vector3(0.515 * s, 1.36, 0), paint, 50)
		var fore := _part(upper, Vector3(0.15, 0.34, 0.15), 0.05, Vector3(0.47 * s, 1.01, 0.05), paint, 0.8, 55)
		var hand := _part(fore, Vector3(0.1, 0.13, 0.12), 0.035, Vector3(0.48 * s, 0.76, 0.07), dark, 0.2, 30)
		if s > 0.0:
			_part(hand, Vector3(0.09, 0.09, 0.46), 0.03, Vector3(0.48, 0.74, 0.34), dark, 0.0, 60)
		var thigh := _part(pelvis, Vector3(0.15, 0.4, 0.15), 0.06, Vector3(0.16 * s, 0.69, 0), dark, 0.1, 75)
		_armor(thigh, Vector3(0.16, 0.27, 0.05), Vector3(0.16 * s, 0.7, 0.1), paint, 65)
		var shin := _part(thigh, Vector3(0.13, 0.4, 0.13), 0.05, Vector3(0.17 * s, 0.27, -0.01), dark, 0.1, 70)
		_armor(shin, Vector3(0.14, 0.3, 0.05), Vector3(0.17 * s, 0.28, 0.08), paint, 60)
		_part(shin, Vector3(0.17, 0.07, 0.3), 0.025, Vector3(0.17 * s, 0.04, 0.05), paint, 1.0, 60)
		# Pistons and loose cables: something to spark and snap.
		_part(spine, Vector3(0.035, 0.34, 0.035), 0.017, Vector3(0.11 * s, 1.14, 0.06), Color.BLACK, 0.0, 12)
		_part(thigh, Vector3(0.035, 0.34, 0.035), 0.017, Vector3(0.16 * s, 0.68, -0.11), Color.BLACK, 0.0, 12)
		_part(upper, Vector3(0.03, 0.3, 0.03), 0.015, Vector3(0.43 * s, 1.2, -0.09), Color.BLACK, 0.0, 10)
	_detail()
	eye_mat.albedo_color = Color.BLACK
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.06, 0.02)
	eye_mat.emission_energy_multiplier = 6.0
	eye = MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.14, 0.028, 0.02)
	eye.mesh = bar
	eye.material_override = eye_mat
	eye.position = Vector3(0, 0.01, 0.132)
	head.add_child(eye)
	eye_light.light_color = Color(1.0, 0.1, 0.05)
	eye_light.light_energy = 0.25
	eye_light.omni_range = 1.2
	eye_light.position = Vector3(0, 0, 0.22)
	head.add_child(eye_light)

func _part(parent: FxPart, dims: Vector3, r: float, at: Vector3, paint: Color, painted: float, hp: float, kind := "frame", thin := false) -> FxPart:
	var p := FxPart.make(dims, r * 0.5, paint, painted, thin)
	p.position = at
	p.hp = hp
	p.full_hp = hp
	p.kind = kind
	p.owner_bot = self
	add_child(p)
	parts.append(p)
	if parent != null:
		parent.children_parts.append(p)
	return p

func _armor(parent: FxPart, dims: Vector3, at: Vector3, paint: Color, hp: float) -> FxPart:
	return _part(parent, dims, 0.014, at, paint, 1.0, hp, "armor", true)

# A hit rocks the whole machine on its feet.
func shove(push: Vector3) -> void:
	var local := global_transform.basis.inverse() * push
	lean_vel += Vector2(local.x, local.z)

func _process(delta: float) -> void:
	if dead:
		return
	time += delta
	lean_vel += (-lean * 90.0 - lean_vel * 9.0) * delta
	lean += lean_vel * delta
	lean = lean.limit_length(0.25)
	rotation.x = lean.y
	rotation.z = -lean.x
	position = home + Vector3(0, sin(time * 2.2) * 0.008, 0)
	var hurt := 1.0 - clampf(core.hp / core.full_hp, 0.0, 1.0)
	var on := 1.0 if hurt < 0.4 or randf() > hurt * 0.5 else 0.1
	eye_mat.emission_energy_multiplier = 6.0 * on
	eye_light.light_energy = 0.25 * on

# Returns the pieces that came away.
func sever(p: FxPart, world: Node, push: Vector3, at: Vector3) -> Array:
	var gone: Array = []
	_drop(p, world, push, at, gone)
	if p == core or p == head or p.full_hp >= 130.0:
		die(world, push * 0.5)
	return gone

func _drop(p: FxPart, world: Node, push: Vector3, at: Vector3, gone: Array) -> void:
	if p.body != null:
		return
	p.come_loose(world, push * randf_range(0.5, 1.1), at)
	gone.append(p)
	for c: FxPart in p.children_parts:
		_drop(c, world, push * 0.7, at, gone)

# Power lost: it falls apart where it stands.
func die(world: Node, push: Vector3) -> void:
	if dead:
		return
	dead = true
	eye_mat.emission_energy_multiplier = 0.0
	eye_light.light_energy = 0.0
	for p: FxPart in parts:
		if p.body == null:
			p.come_loose(world, push * randf_range(0.1, 0.8) + Vector3(randf_range(-0.4, 0.4), randf_range(0, 0.6), randf_range(-0.4, 0.4)), p.global_position)

# Bolts, ribs and stencils: they sell the scale, and ride along when a piece tears off.
func _detail() -> void:
	for p: FxPart in parts:
		var h := p.size * 0.5
		if p.kind == "armor" and h.z < 0.03:
			for x in [-1.0, 1.0]:
				for y in [-1.0, 1.0]:
					_trim(p, Vector3(0.022, 0.022, 0.014), Vector3((h.x - 0.028) * x, (h.y - 0.028) * y, h.z * signf(p.position.z)), 0.007, Color(0.2, 0.19, 0.17))
			if p.size.y > 0.25:
				_trim(p, Vector3(p.size.x * 0.6, 0.016, 0.012), Vector3(0, -h.y * 0.45, h.z * signf(p.position.z)), 0.004, Color(0.02, 0.02, 0.02))
				_trim(p, Vector3(p.size.x * 0.6, 0.016, 0.012), Vector3(0, -h.y * 0.6, h.z * signf(p.position.z)), 0.004, Color(0.02, 0.02, 0.02))
		elif p.kind == "frame" and p.size.y > 0.25 and p.size.x > 0.1:
			for y in [-0.75, 0.75]:
				_trim(p, Vector3(p.size.x + 0.022, 0.035, p.size.z + 0.022), Vector3(0, h.y * y, 0), 0.012, Color(0.16, 0.15, 0.14))
	_trim(core, Vector3(0.42, 0.05, 0.33), Vector3(0, -0.2, 0), 0.01, Color(0.4, 0.27, 0.02))
	for x in [-1.0, 1.0]:
		_trim(head, Vector3(0.035, 0.09, 0.09), Vector3(0.125 * x, 0, -0.01), 0.015, Color(0.03, 0.03, 0.03))
	_trim(head, Vector3(0.012, 0.2, 0.012), Vector3(-0.1, 0.17, -0.06), 0.005, Color(0.03, 0.03, 0.03))

func _trim(on: Node3D, dims: Vector3, at: Vector3, round_by: float, paint: Color) -> void:
	var t := FxPart.make(dims, round_by, paint, 0.8)
	t.position = at
	on.add_child(t)
