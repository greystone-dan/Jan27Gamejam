extends Node3D
# The base winch: every spare metre of the robot's cable is wound on here, one groove per turn.
# A chain from the drum turns a screw that walks the guide sideways, so the cable always leaves
# straight. The disc brake holds the drum whenever nothing moves.
#
#   var winch = BaseWinch.fit(arm, light, small)   add it to the scene; it faces +Z
#   winch.drive(delta)                      before arm.drive(); sets arm.base to the guide
#   winch.rate    metres a second going out (negative: coming in)
#   winch.text()  what it is doing, in words
const ROBOT := preload("robot_body.gd")
const ARM := preload("rope_arm.gd")
const H := 0.72
const R := 0.336
const PITCH := 0.084
const TURNS := 8.0
const GZ := 0.80
const SY := -0.155
const RX := 0.066
const RATIO := 6.0               # ring gear to motor pinion
const PINION := Vector3(0, 0.3854, 0.4778)
const DISC := -1.086             # where the brake disc sits on the motor shaft
const S1 := 17.0
const S2 := 9.0
const LINK := 0.034
const CHAIN_X := -0.551

var arm: Node3D
var light := false
var small := false
var rate := 0.0
var full := 18.0                 # longest cable the drum could show
var turned := 0.0                # the drum's angle
var mat: ShaderMaterial
var spots := {}                  # where each part is, in the world
var _bones: Skeleton3D
var _b := {}
var _cable: ShaderMaterial
var _chain: MultiMesh
var _path := 0.0
var _spare := -1.0
var _brake := 1.0
var _roll := 0.0
var _clock := 0.0

static func fit(to: Node3D, cheap := false, small := false) -> Node3D:
	var me: Node3D = new()
	me.small = small
	me.arm = to
	me.light = cheap
	return me

func _ready() -> void:
	var kind := "_game" if small else "_lite" if light else ""
	var scene: Node = (load("res://assets/arm/base_winch%s.glb" % kind) as PackedScene).instantiate()
	add_child(scene)
	_bones = scene.find_children("*", "Skeleton3D", true, false)[0]
	for i in _bones.get_bone_count():
		_b[_bones.get_bone_name(i)] = i
	var mesh: MeshInstance3D = _bones.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.custom_aabb = AABB(Vector3(-2, -0.2, -1.2), Vector3(4, 2, 2.6))
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/arm_simple.gdshader" if light else "res://shaders/arm.gdshader")
	mat.set_shader_parameter("mask", load("res://assets/arm/base_winch%s_mask.png" % kind))
	var colors := PackedColorArray()
	var metal := PackedVector2Array()
	for i in 16:
		var c: Array = ROBOT.PALETTE[mini(i, ROBOT.PALETTE.size() - 1)]
		# Shop paint: dull green on the motor and guide, oxide red on the frame and drum.
		if i == 9: c = ["4f6157", 0.3, 0.6]
		if i == 4: c = ["6e3d2c", 0.3, 0.65]
		if i == 8: c = ["b0a98f", 0.2, 0.6]
		colors.append(Color(c[0]))
		metal.append(Vector2(c[1], c[2]))
	mat.set_shader_parameter("colors", colors)
	if not light:
		mat.set_shader_parameter("metal_rough", metal)
		mat.set_shader_parameter("wear", ROBOT._wear_map())
	mesh.material_override = mat
	# The cable, from the drum to the guide.
	var tube := MeshInstance3D.new()
	tube.mesh = ARM._tube(240 if light or small else 420, 8 if light or small else 12)
	tube.custom_aabb = AABB(Vector3(-0.6, -0.6, -0.6), Vector3(1.2, 1.2, 1.6))
	tube.position.y = H
	_cable = ShaderMaterial.new()
	_cable.shader = load("res://shaders/reel_cable.gdshader")
	_cable.set_shader_parameter("all_of_it", full)
	_cable.set_shader_parameter("first", -PITCH * TURNS / 2.0 + PITCH * 0.25)
	_cable.set_shader_parameter("guide", Vector2(GZ, 0.0))
	_cable.set_shader_parameter("unit", 1.0 / ARM.K)
	tube.material_override = _cable
	add_child(tube)
	_make_chain()

func exit_x(spare: float) -> float:
	return -PITCH * TURNS / 2.0 + PITCH * 0.25 + spare / (TAU * R) * PITCH

func drive(delta: float) -> void:
	_clock += delta
	var spare: float = arm.spare()
	if _spare < 0.0:
		_spare = spare
	var gone := _spare - spare
	_spare = spare
	if delta > 0.0:
		rate = lerpf(rate, gone / delta, 1.0 - exp(-delta * 18.0))
	_roll += gone / 0.028
	turned = acos(R / GZ) + PI / 2.0 + spare / R
	var x := exit_x(spare)
	_cable.set_shader_parameter("spare", spare)
	_cable.set_shader_parameter("mark", arm.base_mark + sqrt(GZ * GZ - R * R) / ARM.K)
	var turn := Vector3.RIGHT
	_put("Frame", Transform3D.IDENTITY)
	_put("WDrum", Transform3D(Basis(turn, -turned), Vector3(0, H, 0)))
	_put("Pinion", Transform3D(Basis(turn, turned * RATIO + deg_to_rad(92.0)), PINION))
	_put("Screw", Transform3D(Basis(turn, -turned * S1 / S2), Vector3(0, H + SY, GZ)))
	var at := Vector3(x, H, GZ)
	_put("Carriage", Transform3D(Basis(), at))
	_put("RollA", Transform3D(Basis(Vector3.UP, -_roll), at + Vector3(-RX, 0, 0.03)))
	_put("RollB", Transform3D(Basis(Vector3.UP, _roll), at + Vector3(RX, 0, 0.03)))
	_put("RollC", Transform3D(Basis(turn, _roll), at + Vector3(0, -RX, -0.03)))
	_put("RollD", Transform3D(Basis(turn, -_roll), at + Vector3(0, RX, -0.03)))
	_brake = move_toward(_brake, 0.0 if absf(rate) > 0.04 else 1.0, delta * 9.0)
	for s in [-1.0, 1.0]:
		_put("PadA" if s < 0 else "PadB", Transform3D(Basis(), PINION + Vector3(DISC + s * 0.012 * (1.0 - _brake), 0, 0)))
	# Amber while it turns, red when he is at the end of it.
	var end: bool = arm.base_tension > 0.6
	mat.set_shader_parameter("lamp_color", Color(1.0, 0.13, 0.06) if end else Color(1.0, 0.6, 0.2))
	mat.set_shader_parameter("lamps", Vector3.ONE * (1.6 if end else (0.5 + 0.5 * sin(_clock * 9.0) if absf(rate) > 0.04 else 0.06)))
	_move_chain()
	arm.base = global_transform * at
	spots = {"w_drum": global_transform * Vector3(0.05, H + R, 0.1), "w_motor": global_transform * (PINION + Vector3(-0.8, 0.1, 0)), "w_brake": global_transform * (PINION + Vector3(DISC, 0, 0)),
		"w_chain": global_transform * Vector3(CHAIN_X, H + 0.0, 0.42), "w_guide": global_transform * (at + Vector3(0, 0.2, 0))}

func text() -> String:
	if arm.base_tension > 0.6 and absf(rate) < 0.1:
		return "Run out: this is the limit"
	if rate > 0.25:
		return "Letting cable out"
	if rate < -0.25:
		return "Winding cable in"
	return "Brake on"

func _put(name: String, x: Transform3D) -> void:
	_bones.set_bone_pose(_b[name], x)

# ---------------- the chain from the drum to the screw ----------------

func _make_chain() -> void:
	var tool := SurfaceTool.new()
	var plate := BoxMesh.new()
	plate.size = Vector3(0.004, 0.022, LINK * 1.25)
	var pin := CylinderMesh.new()
	pin.top_radius = 0.008
	pin.bottom_radius = 0.008
	pin.height = 0.03
	pin.radial_segments = 5
	pin.rings = 0
	for s in [-1, 1]:
		tool.append_from(plate, 0, Transform3D(Basis(), Vector3(s * 0.011, 0, 0)))
		tool.append_from(pin, 0, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, 0, s * LINK * 0.5)))
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.2, 0.19, 0.175)
	steel.metallic = 0.7
	steel.roughness = 0.45
	_chain = MultiMesh.new()
	_chain.transform_format = MultiMesh.TRANSFORM_3D
	_chain.mesh = tool.commit()
	_walk_chain(0.0)
	_chain.instance_count = int(round(_path / LINK / 2.0)) * 2
	var node := MultiMeshInstance3D.new()
	node.multimesh = _chain
	node.material_override = steel
	add_child(node)

# A point on the chain, `s` metres round it, in the plane of the sprockets: x is z, y is y.
func _walk_chain(s: float) -> Array:
	var r1 := S1 * LINK / TAU
	var r2 := S2 * LINK / TAU
	var a := Vector2(0, H)
	var b := Vector2(GZ, H + SY)
	var d := a.distance_to(b)
	var lean := (b - a).angle()
	var k := acos((r1 - r2) / d)     # where the straights touch, from the line between the axles
	var run := sqrt(d * d - (r1 - r2) * (r1 - r2))
	var big := (TAU - 2.0 * k) * r1
	var small := 2.0 * k * r2
	_path = 2.0 * run + big + small
	s = fposmod(s, _path)
	var up := Vector2.from_angle(lean + k)
	var low := Vector2.from_angle(lean - k)
	if s < big:
		var n := up.rotated(s / r1)
		return [a + n * r1, n.orthogonal() * -1.0]
	s -= big
	if s < run:
		return [(a + low * r1).lerp(b + low * r2, s / run), (b + low * r2 - a - low * r1) / run]
	s -= run
	if s < small:
		var n := low.rotated(s / r2)
		return [b + n * r2, n.orthogonal() * -1.0]
	s -= small
	return [(b + up * r2).lerp(a + up * r1, s / run), (a + up * r1 - b - up * r2) / run]

func _move_chain() -> void:
	var n := _chain.instance_count
	var step := _path / n
	var shift := fposmod(turned * S1 * LINK / TAU, step * 2.0)
	for i in n:
		var q: Array = _walk_chain(i * step + shift)
		var way := Vector3(0, q[1].y, q[1].x)
		var b := Basis(Vector3.RIGHT, way.cross(Vector3.RIGHT), way)
		if i % 2 == 1:
			b.x *= 0.72
		_chain.set_instance_transform(i, Transform3D(b, Vector3(CHAIN_X, q[0].y, q[0].x)))
