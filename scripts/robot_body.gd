extends Node3D
# The player robot's body: an old hunched machine with a gun for a left arm and a rope arm on
# the right. It only looks the part. Movement, aiming and shooting stay with the player.
#
#   var robot = RobotBody.make(light)       light: the cheap model, for phones
#   robot.drive(delta, vel, aim, pose)      once a frame; vel and aim are flat (x, z)
#   robot.set_gun(0 or 1)                   autocannon or scattergun
#   robot.set_hand("club" / "fist" / "hook")
#   robot.muzzle()  robot.winch()  robot.hand()  robot.lamp()    global transforms
#   robot.wear(node)                        replaces the backpack
#   robot.fallen = true                     collapses; false gets it back up
#
# pose, all optional:
#   duck 0-1, blind 0-1 (gun held up over cover), kick 0-1 (recoil), reload 0-1 (how far through)
#   aiming (bool), air (bool), lean (radians, + is its right), shift (Vector2, upper body, metres)
#   hand (global Transform3D: where the fist grips, Y along the club)
#   rig, rig_w (a whole-body attack pose from combo.gd, and how much of it to use 0-1)
const FULL := "res://assets/robot/operator.glb"
const LIGHT := "res://assets/robot/operator_lite.glb"
const SIZE := 1.08
# Standing height of the hips, and how far ahead of them the feet sit.
const STAND := 0.726
const AHEAD := 0.12
const RAMS := 8
# Colour, metal, roughness. The order is fixed by the model.
const PALETTE := [
	["8a857c", 0.82, 0.6], ["3b3936", 0.78, 0.62], ["262524", 0.55, 0.7], ["b9b6ae", 1.0, 0.26],
	["6b4a33", 0.35, 0.8], ["08201d", 0.3, 0.1], ["ffb454", 0.0, 0.3], ["141312", 0.0, 0.55],
	["968d7a", 0.25, 0.7], ["6f685c", 0.25, 0.7], ["47443e", 0.5, 0.6], ["171615", 0.0, 0.9]]

static var _wear: Texture2D

var light := false
var fallen := false
# The cable from the winch to the hand.
var rope_radius := 0.016
var rope_on := true
var skel: Skeleton3D
var model: Node3D
var mat: ShaderMaterial
var yaw := 0.0
var phase := 0.0
var time := 0.0
var gun := 0
var held := "club"
var _b := {}
var _go := 0.0
var _down := 0.0
var _air := 0.0
var _reach := 0.0
var _lean_run := 0.0
var _scan := 0.0
var _last_aim := 0.0
var _thigh := 0.0
var _shin := 0.0
var _sole := 0.0
var _hand_goal := Transform3D()
var _rope: MultiMesh
var _rope_node: MultiMeshInstance3D

static func make(cheap := false) -> Node3D:
	var me: Node3D = load("res://scripts/robot_body.gd").new()
	me.light = cheap
	me._build()
	return me

func _build() -> void:
	model = (load(LIGHT if light else FULL) as PackedScene).instantiate()
	model.scale = Vector3.ONE * SIZE
	add_child(model)
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in skel.get_bone_count():
		_b[skel.get_bone_name(i)] = i
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/robot_simple.gdshader" if light else "res://shaders/robot.gdshader")
	var colors := PackedColorArray()
	var metal := PackedVector2Array()
	for i in 16:
		var p: Array = PALETTE[mini(i, PALETTE.size() - 1)]
		colors.append(Color(p[0]))
		metal.append(Vector2(p[1], p[2]))
	mat.set_shader_parameter("colors", colors)
	if not light:
		mat.set_shader_parameter("metal_rough", metal)
		mat.set_shader_parameter("wear", _wear_map())
	var mesh: MeshInstance3D = skel.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.material_override = mat
	# The bones move it well outside the box it was saved with.
	mesh.extra_cull_margin = 1.5
	_thigh = _flat(_rest("LowerLegR"))
	_shin = _flat(_rest("FootR"))
	_sole = -_rest("SoleR").y
	var hose := CylinderMesh.new()
	hose.top_radius = 1.0
	hose.bottom_radius = 1.0
	hose.height = 1.0
	hose.radial_segments = 6 if light else 10
	hose.rings = 1
	hose.cap_top = false
	hose.cap_bottom = false
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.022, 0.022, 0.025)
	rubber.roughness = 0.4
	hose.material = rubber
	_rope = MultiMesh.new()
	_rope.transform_format = MultiMesh.TRANSFORM_3D
	_rope.mesh = hose
	_rope.instance_count = 22 if light else 44
	_rope_node = MultiMeshInstance3D.new()
	_rope_node.multimesh = _rope
	_rope_node.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	skel.add_child(_rope_node)
	set_gun(0)
	set_hand("club")

static func _wear_map() -> Texture2D:
	if _wear == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.012
		noise.fractal_octaves = 5
		var tex := NoiseTexture2D.new()
		tex.width = 256
		tex.height = 256
		tex.seamless = true
		tex.generate_mipmaps = true
		tex.noise = noise
		_wear = tex
	return _wear

func set_gun(i: int) -> void:
	gun = i
	_show("Gun0", i == 0)
	_show("Gun1", i == 1)

func set_hand(what: String) -> void:
	# The light model has no hook; it keeps its fist.
	var hook := what == "hook" and _b.has("Hook")
	held = "hook" if hook else what
	_show("Fore", not hook)
	_show("Fist", not hook)
	_show("Club", what == "club")
	if _b.has("Hook"):
		_show("Hook", hook)

# Swap the built-in pack for another model, drawn in the pack's own space (+Z towards the chest).
func wear(pack: Node3D) -> void:
	_show("PackShell", false)
	var peg := BoneAttachment3D.new()
	peg.bone_name = "Pack"
	skel.add_child(peg)
	peg.add_child(pack)

func muzzle() -> Transform3D:
	return _at("Muzzle%d" % gun)

func winch() -> Transform3D:
	return _at("Winch")

func hand() -> Transform3D:
	return _at("Grip")

func lamp() -> Transform3D:
	return _at("Lamp")

func hurt(color: Color) -> void:
	mat.set_shader_parameter("hurt", color)

# ---------------- every frame ----------------

func drive(delta: float, vel: Vector2, aim: Vector2, pose := {}) -> void:
	time += delta
	var ease_ := func(rate: float) -> float: return 1.0 - exp(-delta * rate)
	_down = lerpf(_down, 1.0 if fallen else 0.0, ease_.call(7.0))
	_air = lerpf(_air, 1.0 if pose.get("air", false) and not fallen else 0.0, ease_.call(14.0))
	var alive := 1.0 - _down
	var duck: float = float(pose.get("duck", 0.0)) * alive
	var kick: float = pose.get("kick", 0.0)
	var blind: float = float(pose.get("blind", 0.0)) * alive
	var lean: float = pose.get("lean", 0.0)
	var shift: Vector2 = pose.get("shift", Vector2.ZERO)
	var speed := 0.0 if fallen else vel.length()
	var aim_yaw := _last_aim if fallen or aim.length() < 0.01 else atan2(aim.x, aim.y)
	_last_aim = aim_yaw

	# Hips go where it walks; it backs up rather than twisting right round.
	var want := aim_yaw
	var way := 1.0
	if speed > 0.4:
		want = atan2(vel.x, vel.y)
		if absf(angle_difference(aim_yaw, want)) > deg_to_rad(100.0):
			want += PI
			way = -1.0
	if not fallen:
		yaw = lerp_angle(yaw, want, ease_.call(14.0 if speed > 0.4 else 8.0))
	var rig: Dictionary = pose.get("rig", {})
	var rig_w: float = 0.0 if fallen or rig.is_empty() else float(pose.get("rig_w", 0.0))
	model.rotation.y = yaw
	if rig_w > 0.001:
		# The attack decides which way the whole body faces, spins included.
		model.rotation.y = lerp_angle(yaw, float(pose.face) - float(rig.spin), rig_w)
		yaw = lerp_angle(yaw, float(pose.face), rig_w)
	_go = lerpf(_go, clampf(speed / 1.5, 0.0, 1.0), ease_.call(12.0))
	var fast := clampf(speed / 6.5, 0.0, 1.0)

	# Gait. The planted foot moves back exactly as fast as the floor does.
	var half := lerpf(0.14, 0.36, fast) * (1.0 - duck * 0.25)
	var duty := lerpf(0.62, 0.38, fast)
	phase = fposmod(phase + delta * speed / SIZE * way * duty / (2.0 * half), 1.0)
	var beat := phase * TAU
	var bob := _go * (0.012 + 0.03 * fast) * cos(beat * 2.0) + sin(time * 1.5) * 0.004 * (1.0 - _go)
	var sway := _go * 0.022 * sin(beat)
	var hips := (STAND - duck * 0.27 - _go * (0.02 + 0.05 * fast)) * alive + 0.2 * _down + bob * alive
	var place := model.basis.orthonormalized().inverse() * Vector3(shift.x, 0, shift.y) / SIZE * 0.55
	_move("Pelvis", Vector3(sway + place.x, hips + _sole, place.z - duck * 0.05))
	_turn("Pelvis", Basis.from_euler(Vector3(0.0, _go * 0.07 * cos(beat), -sway * 0.9 + _down * 0.35)))
	for i in 2:
		var s: String = ["R", "L"][i]
		var p := fposmod(phase + 0.5 * i, 1.0)
		var z := 0.0
		var up := 0.0
		if p < duty:
			z = half * (1.0 - 2.0 * p / duty)
		else:
			var q := (p - duty) / (1.0 - duty)
			z = -half * cos(PI * q)
			up = sin(PI * q) * (0.09 + 0.1 * fast)
		z = z * _go
		up *= _go
		var h := lerpf(hips - up, 0.5 + 0.07 * i, _air)
		var ahead := lerpf(AHEAD + duck * 0.05 + z - place.z, 0.2 - 0.26 * i, _air) + _down * (0.12 if i == 0 else 0.42)
		_step(s, h, ahead, up * 1.6 + _air * 0.5)

	# Chest: turns to the aim, leans into a run, rocks with the gun.
	var off := angle_difference(yaw, aim_yaw)
	var twist := clampf(off, -1.7, 1.7)
	_lean_run = lerpf(_lean_run, fast * 0.2 * way, ease_.call(8.0))
	var pitch := _lean_run + duck * 0.22 + _down * 0.85 + _air * 0.12 + sin(time * 1.5) * 0.008 * alive
	var rock := kick * (0.1 if gun == 1 else 0.03)
	_turn("Chest", Basis(Vector3.RIGHT, pitch) * Basis(Vector3.UP, twist * alive - _go * 0.06 * cos(beat)) * Basis(Vector3.BACK, lean + _down * 0.25) * Basis(Vector3.RIGHT, -rock))

	# Head: looks down the aim, glancing about when nothing is happening.
	_scan = lerpf(_scan, 0.0 if speed > 0.4 or pose.get("aiming", false) else 1.0, ease_.call(2.0))
	var look := (off - twist) * 0.6 + _scan * 0.28 * sin(time * 0.55) * alive
	_turn("Neck", Basis(Vector3.RIGHT, -pitch * 0.6 * alive + 0.35 * _down))
	_turn("Head", Basis.from_euler(Vector3(-pitch * 0.25 * alive + sin(time * 0.9) * 0.03 * alive, look, -lean * 0.5)))
	_turn("Core", Basis(Vector3.BACK, time * 0.5))

	# Gun arm: the barrel points down the aim whatever the body is doing.
	var reload: float = pose.get("reload", 0.0)
	var dip := sin(clampf(reload, 0.0, 1.0) * PI)
	_turn("UpperArmL", Basis.from_euler(Vector3(-2.1 * blind - 0.25 * duck * (1.0 - blind) + kick * 0.16 + 0.35 * _down, 0, 0.25 * blind)))
	var flat := Vector3(sin(off), 0, cos(off))
	var across := Vector3.UP.cross(flat)
	var level := flat.rotated(across, dip * 0.85 - kick * (0.1 if gun == 1 else 0.045) + 0.75 * _down + (0.0 if pose.get("aiming", false) else 0.03 * sin(time * 1.2)))
	_point("ForearmL", _rest("Muzzle0"), level, Vector3.UP.rotated(flat, dip * 0.5))

	# Rope arm: hangs and swings, or reaches for the grip it is given.
	var swing := -cos(beat) * _go
	_turn("UpperArmR", Basis.from_euler(Vector3(swing * (0.25 + 0.2 * fast) - 0.35 * duck - 0.5 * _air + 0.3 * _down, 0, -0.12 * _go)))
	_turn("ForearmR", Basis.from_euler(Vector3(-0.1 * _go - 0.35 * duck - 0.5 * _air - maxf(0.0, swing) * 0.3, 0, 0)))
	_turn("Hand", Basis())
	if pose.has("hand") and not fallen:
		_hand_goal = pose.hand
		_reach = lerpf(_reach, 1.0, ease_.call(30.0))
	else:
		_reach = lerpf(_reach, 0.0, ease_.call(10.0))
	if _reach > 0.01:
		_grab(skel.global_transform.affine_inverse() * _hand_goal, _reach)

	if rig_w > 0.001:
		_rig(rig, rig_w)
	_pistons()
	_cable()
	mat.set_shader_parameter("power", 1.0 - _down * 0.92)

# ---------------- bones ----------------

func _rest(name: String) -> Vector3:
	return skel.get_bone_rest(_b[name]).origin

func _flat(v: Vector3) -> float:
	return Vector2(v.y, v.z).length()

func _at(name: String) -> Transform3D:
	var t := skel.global_transform * skel.get_bone_global_pose(_b[name])
	return t.orthonormalized()

func _in(name: String, v := Vector3.ZERO) -> Vector3:
	return skel.get_bone_global_pose(_b[name]) * v

func _move(name: String, v: Vector3) -> void:
	skel.set_bone_pose_position(_b[name], v)

func _turn(name: String, basis_: Basis) -> void:
	skel.set_bone_pose_rotation(_b[name], basis_.get_rotation_quaternion())

func _show(name: String, on: bool) -> void:
	skel.set_bone_pose_scale(_b[name], Vector3.ONE if on else Vector3.ONE * 0.0001)

# Set a bone's rotation from one measured against the whole body.
func _turn_global(name: String, basis_: Basis) -> void:
	var parent := skel.get_bone_global_pose(skel.get_bone_parent(_b[name])).basis.orthonormalized()
	_turn(name, parent.inverse() * basis_)

static func _frame(forward: Vector3, up: Vector3) -> Basis:
	var z := forward.normalized()
	var x := up.cross(z)
	if x.length_squared() < 0.0001:
		x = Vector3.BACK.cross(z) if absf(z.z) < 0.9 else Vector3.RIGHT.cross(z)
	x = x.normalized()
	return Basis(x, z.cross(x), z)

# Turn a bone so that `axis`, in its own space, points along `to`.
func _point(name: String, axis: Vector3, to: Vector3, up: Vector3) -> void:
	_turn_global(name, _frame(to, up) * _frame(axis, Vector3.UP).inverse())

# One leg, in the plane it swings in: hip height above the sole, and how far ahead it lands.
func _step(s: String, h: float, ahead: float, toe: float) -> void:
	var d := clampf(Vector2(h, ahead).length(), absf(_thigh - _shin) * 1.02, (_thigh + _shin) * 0.997)
	var lean := atan2(ahead, h)
	var up := lean + acos(clampf((_thigh * _thigh + d * d - _shin * _shin) / (2.0 * _thigh * d), -1.0, 1.0))
	var low := lean - acos(clampf((_shin * _shin + d * d - _thigh * _thigh) / (2.0 * _shin * d), -1.0, 1.0))
	var knee := _rest("LowerLeg" + s)
	var ankle := _rest("Foot" + s)
	var a := -(up - atan2(knee.z, -knee.y))
	var b := -(low - atan2(ankle.z, -ankle.y))
	_turn("UpperLeg" + s, Basis(Vector3.RIGHT, a))
	_turn("LowerLeg" + s, Basis(Vector3.RIGHT, b - a))
	_turn("Foot" + s, Basis(Vector3.RIGHT, -b + toe))

# Bend the rope arm so the fist closes on a grip, then turn the wrist to line up with it.
func _grab(goal: Transform3D, amount: float, elbow_to := Vector3(-0.9, -0.5, -0.7)) -> void:
	var was := [_quat("UpperArmR"), _quat("ForearmR"), _quat("Hand")]
	var line := goal.basis.y.normalized()
	# The palm sits behind the grip, on the side facing the elbow.
	var palm := _rest("Grip").length()
	var shoulder := _in("UpperArmR")
	var upper := _rest("ForearmR")
	var lower := _rest("Hand")
	var back := shoulder - goal.origin
	back = (back - line * back.dot(line)).normalized() if back.cross(line).length() > 0.01 else Vector3.UP
	var target := goal.origin + back * palm
	var l1 := upper.length()
	var l2 := lower.length()
	var to := target - shoulder
	var d := clampf(to.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.995)
	to = to.normalized()
	var chest := skel.get_bone_global_pose(_b["Chest"]).basis.orthonormalized()
	var pole := chest * elbow_to
	var bend := (pole - to * pole.dot(to)).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var elbow := shoulder + to * along + bend * sqrt(maxf(0.0, l1 * l1 - along * along))
	var wrist := shoulder + to * d
	_point("UpperArmR", upper, elbow - shoulder, chest * Vector3.BACK)
	_point("ForearmR", lower, wrist - elbow, chest * Vector3.BACK)
	# Grip: Y along the club, and the palm behind it.
	var grip := skel.get_bone_rest(_b["Grip"])
	var own_y := grip.basis.y.normalized()
	var own_z := -grip.origin.normalized()
	var mine := _frame(own_y, own_z)
	_turn_global("Hand", _frame(line, back) * mine.inverse())
	if amount < 0.99:
		var names := ["UpperArmR", "ForearmR", "Hand"]
		for i in 3:
			skel.set_bone_pose_rotation(_b[names[i]], was[i].slerp(_quat(names[i]), amount))

func _quat(name: String) -> Quaternion:
	return skel.get_bone_pose_rotation(_b[name])

# Each piston is pinned to two parts and slides to fit.
func _pistons() -> void:
	for i in RAMS:
		var from := _in("RamFrom%d" % i)
		var to := _in("RamTo%d" % i)
		var l := from.distance_to(to)
		var turn := Quaternion(Vector3.UP, (to - from) / maxf(l, 0.001))
		for part in [["RamBody%d" % i, from, l], ["RamRod%d" % i, from.lerp(to, 0.45), l * 0.55]]:
			var b: int = _b[part[0]]
			skel.set_bone_pose_position(b, part[1])
			skel.set_bone_pose_rotation(b, turn)
			skel.set_bone_pose_scale(b, Vector3(1, part[2], 1))

# The working end of the cable: off the winch, round the elbow, down the arm, into the fist.
func _cable() -> void:
	_rope_node.visible = rope_on
	if not rope_on:
		return
	var elbow := _rest("ForearmR")
	var pts := [_in("Reel", Vector3(-0.03, 0.036, 0)), _in("Reel", Vector3(-0.13, 0.03, -0.01)), _in("Reel", Vector3(-0.24, 0.1, 0.06)),
		_in("UpperArmR", elbow * 0.5 + Vector3(-0.075, -0.03, -0.06)), _in("UpperArmR", elbow + Vector3(-0.095, -0.01, -0.085))]
	for i in (5 if held == "hook" else 7):
		pts.append(_in("Rope%d" % i))
	var n := _rope.instance_count
	var before: Vector3 = pts[0]
	for i in n:
		var u := float(i + 1) / n * (pts.size() - 1)
		var k := mini(int(u), pts.size() - 2)
		var p: Vector3 = pts[k].cubic_interpolate(pts[k + 1], pts[maxi(k - 1, 0)], pts[mini(k + 2, pts.size() - 1)], u - k)
		var l := before.distance_to(p)
		var dir := (p - before) / maxf(l, 0.0001)
		var turn := Basis(Quaternion(Vector3.UP, dir)) if dir.y > -0.999 else Basis(Vector3.RIGHT, PI)
		_rope.set_instance_transform(i, Transform3D(turn.scaled_local(Vector3(rope_radius, l * 1.12, rope_radius)), (before + p) * 0.5))
		before = p

# ---------------- whole-body attacks ----------------
# The rig (see combo.gd) is written as right, up and forward from the robot's own facing.

const RIGGED := ["Pelvis", "Chest", "Neck", "Head", "UpperArmL", "ForearmL", "UpperArmR", "ForearmR", "Hand",
	"UpperLegR", "LowerLegR", "FootR", "UpperLegL", "LowerLegL", "FootL"]

# Right, up, forward as a direction in the model's space (+Z forward, -X its right).
static func _ruf(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)

func _rig(rig: Dictionary, w: float) -> void:
	var was := {}
	for n in RIGGED:
		was[n] = skel.get_bone_pose_rotation(_b[n])
	var hip_was := skel.get_bone_pose_position(_b["Pelvis"])

	# Hips: height above the ankles, shifted and turned. Positive turns are to its right.
	var hip: Vector3 = rig.hip
	var turn: float = -float(rig.hip_turn)
	_move("Pelvis", _ruf(Vector3(hip.x, hip.y + _sole, hip.z)))
	_turn("Pelvis", Basis(Vector3.UP, turn))
	var back := Basis(Vector3.UP, -turn)
	for i in 2:
		var s: String = ["R", "L"][i]
		var foot: Vector3 = rig["foot" + s]
		var out := 1.0 if s == "R" else -1.0
		# The feet stay where they are put while the hips turn over them.
		var socket := Vector3(-0.145 * out, 0, 0)
		var at: Vector3 = back * (_ruf(Vector3(out * foot.x, 0, foot.z)) - _ruf(Vector3(hip.x, 0, hip.z))) - socket
		var h := maxf(0.2, hip.y - foot.y)
		var side := at.x + 0.05 * out
		_step(s, Vector2(h, side).length(), at.z, 0.0)
		_turn("UpperLeg" + s, Basis(Vector3.BACK, atan2(side, h)) * Basis(_quat("UpperLeg" + s)))
		_turn("Foot" + s, Basis(_quat("Foot" + s)) * Basis(Vector3.BACK, -atan2(side, h)))

	# Chest over the hips, and the head holding its eye on the enemy.
	var lean: float = rig.lean
	var coil: float = -float(rig.chest_turn)
	_turn("Chest", Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, coil) * Basis(Vector3.BACK, float(rig.roll)))
	var look := clampf(-(coil + turn) - float(rig.spin) * 0.0, -1.2, 1.2)
	_turn("Neck", Basis(Vector3.RIGHT, -lean * 0.55))
	_turn("Head", Basis.from_euler(Vector3(-lean * 0.25 + float(rig.nod), look, 0)))

	# Gun arm swings for balance, and the barrel goes with it.
	var arm: Vector2 = rig.gunarm
	_turn("UpperArmL", Basis.from_euler(Vector3(arm.x, 0, arm.y)))
	var aim_: Vector2 = rig.gun
	var body := model.global_transform.basis.orthonormalized()
	var flat := Vector3(-sin(aim_.x) * cos(aim_.y), sin(aim_.y), cos(aim_.x) * cos(aim_.y))
	var into := (skel.global_transform.basis.orthonormalized().inverse() * body * flat).normalized()
	_point("ForearmL", _rest("Muzzle0"), into, Vector3.UP if absf(into.y) < 0.95 else Vector3.BACK)

	# Club arm: the grip is placed from the shoulder, so it is always within reach.
	var dir := club_dir(rig, model.global_rotation.y)
	var shoulder := skel.global_transform * _in("UpperArmR")
	var at_ := shoulder + body * _ruf(rig.hand) * SIZE
	at_.y = maxf(at_.y, global_position.y + 0.2)
	var x := dir.cross(body * Vector3.BACK)
	x = x.normalized() if x.length() > 0.1 else body * Vector3.LEFT
	var goal := skel.global_transform.affine_inverse() * Transform3D(Basis(x, dir, x.cross(dir)), at_)
	_grab(goal, 1.0, _ruf(rig.elbow))

	if w < 0.999:
		for n in RIGGED:
			skel.set_bone_pose_rotation(_b[n], was[n].slerp(skel.get_bone_pose_rotation(_b[n]), w))
		skel.set_bone_pose_position(_b["Pelvis"], hip_was.lerp(skel.get_bone_pose_position(_b["Pelvis"]), w))

# Which way the club points, in the world, for a body facing `face_yaw`.
static func club_dir(rig: Dictionary, face_yaw: float) -> Vector3:
	var c: Vector2 = rig.club
	return Basis(Vector3.UP, face_yaw) * Vector3(-sin(c.x) * cos(c.y), sin(c.y), cos(c.x) * cos(c.y))
