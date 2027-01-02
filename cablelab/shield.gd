extends Node3D
# The shield on his left forearm: three steel leaves and two tongues. Folded, they lie stacked along the arm.
# Hold F and his arm comes up across him, the leaves swing out and the tongues slide. What hits it from in
# front is stopped, and bullets go off it to what he looks at. Model: tools/gear (shield).
const Gear := preload("res://gear.gd")
const HINGE := 0.128             # the wings' hinges, out from the middle
const WIDE := 1.15               # radians to either side of where he faces that it covers
const RAISE := 0.13              # seconds to get it up
const BRACE := {"hip": Vector3(0.0, 0.57, -0.06), "lean": 0.20, "hip_turn": 0.0, "chest_turn": 0.28, "footR": Vector3(0.28, 0.0, -0.26), "footL": Vector3(0.24, 0.0, 0.28)}

var room: Node3D
var up := 0.0                    # 0 folded, 1 up
var held := false
var caught := 0                  # bullets sent back, for the tests
var _jolt := 0.0
var _p := {}
var _glow := 0.0
var _w := 0.0

static func on(room_: Node3D) -> Node3D:
	var me: Node3D = load("res://shield.gd").new()
	me.room = room_
	me._p = Gear.parts("res://assets/gear/shield.glb")
	for n in me._p:
		me.add_child(me._p[n])
	me._p.Slit.material_override = Gear.lamp()
	return me

func step(inp: Dictionary, delta: float) -> void:
	var can: bool = not room.is_down() and not (room.moves.mode == "club" and room.moves.combo.swinging()) and not room.state in ["draw", "fly"] and room._heave <= 0.0
	var asks: bool = inp.get("guard", false)
	if asks and not _asked and not can and room.moves.mode == "club" and not room.is_down():
		# He drops the swing to get it up in time.
		room.moves.break_off()
		can = true
	_asked = asks
	var was := held
	held = inp.get("guard", false) and can
	_since = 0.0 if held and not was else _since + delta
	if held and not was:
		room.snd.once("clip_on", -6.0, 0.7)
		room.snd.once("step_2", -10.0, 1.6)
	up = move_toward(up, 1.0 if held else 0.0, delta / (RAISE if held else 0.22))
	_jolt = move_toward(_jolt, 0.0, delta * 6.0)
	room.arm.guard = up
	room.arm.jolt = _jolt

# It went up only just now: a blow that meets it is parried.
var _asked := false
var _since := 9.0
func fresh() -> bool:
	return _since < 0.32

# Does it stop something that comes from this side? `from` is the way to where it came from, on the floor.
func stops(from: Vector2) -> bool:
	return (up > 0.6 or held and _since < 0.1) and absf((room.aim_dir as Vector2).angle_to(from)) < WIDE

# The middle of it, in the world.
func middle() -> Vector3:
	return global_transform * Vector3(0, 0, 0.03)

# It took a blow from that side.
func take(from: Vector2, hard: float) -> void:
	_jolt = 1.0
	_glow = 1.0
	var at := middle()
	var way := Vector3(from.x, 0.3, from.y)
	room.moves.bang.sparks(at + Vector3(from.x, 0, from.y) * 0.08, way, 0.5 + hard * 0.7)
	room.snd.once("bite", -6.0 + 4.0 * hard, 1.5 - 0.5 * hard)
	room._knock = maxf(room._knock, 0.4 + 0.6 * hard)
	room.robot._tip.y -= from.dot(Vector2(sin(room.robot.yaw), cos(room.robot.yaw))) * 1.6 * hard

# He sets his feet behind it, unless his body is doing something else.
func pose(to: Dictionary) -> Dictionary:
	if up <= 0.0 or room.moves.combo.busy() and room.moves.mode == "club":
		return to
	var k := smoothstep(0.0, 1.0, up)
	if to.has("rig") and not to.rig.is_empty():
		var rig: Dictionary = to.rig.duplicate()
		for n in BRACE:
			if rig.has(n):
				rig[n] = lerp(rig[n], BRACE[n], k)
		to["rig"] = rig
	return to

# After his arm has been posed.
func after(delta: float) -> void:
	var k := smoothstep(0.0, 1.0, up)
	var wide := smoothstep(0.35, 1.0, up)
	# Folded, it lies along the back of his forearm. Up, it stands upright in front of it, facing where he faces.
	var f: Transform3D = room.arm.left_arm()
	var b := f.basis.orthonormalized()
	var off := b.x.cross(b.z).normalized()
	var d := Vector3(room.aim_dir.x, 0, room.aim_dir.y)
	# Out on the side of the arm away from his body.
	if off.dot(f.origin - room.robot.global_position) < 0.0:
		off = -off
	var flat := Transform3D(Basis((b.z).cross(off).normalized(), b.z, off), f.origin + b.z * 0.24 + off * 0.085)
	var tall := Vector3.UP.slerp(-d, 0.10 + 0.10 * _jolt).normalized()
	var z := d.slerp(Vector3.UP, 0.10 + 0.10 * _jolt).normalized()
	var x := tall.cross(z).normalized()
	var at := f.origin + b.z * 0.30 + d * (0.22 - 0.07 * _jolt) + Vector3(d.z, 0, -d.x) * 0.10
	at.y = maxf(at.y, room.robot.position.y + 0.80)
	var stand := Transform3D(Basis(x, z.cross(x), z), at)
	global_transform = Transform3D(Basis(flat.basis.get_rotation_quaternion().slerp(stand.basis.get_rotation_quaternion(), k)).scaled(Vector3.ONE * lerpf(0.72, 1.28, k)), flat.origin.lerp(stand.origin, k))
	# The wings swing round from behind, the tongues slide out.
	for s in [1, -1]:
		var n: Node3D = _p.WingA if s > 0 else _p.WingB
		n.position = Vector3(s * HINGE, 0, -0.004 if s > 0 else -0.012)
		n.rotation.y = s * lerpf(2.95, 0.42, wide)
	_p.Top.position.y = -0.20 * (1.0 - wide)
	_p.Foot.position.y = 0.24 * (1.0 - wide)
	_glow = move_toward(_glow, 0.0, delta * 3.0)
	Gear.shine(_p.Slit, 0.05 + 1.3 * k + 4.0 * _glow)
