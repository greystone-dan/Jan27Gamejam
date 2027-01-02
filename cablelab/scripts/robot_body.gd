extends Node3D
# The player robot's body: an old hunched machine with a gun for a left arm and a rope arm on
# the right. It only looks the part. Movement, aiming and shooting stay with the player.
#
#   var robot = RobotBody.make(light)       light: the cheap model, for phones
#   var robot = RobotBody.make(false, true) the game model: a third of the triangles, and no right
#                                           arm of its own, so fit rope_arm.gd to it
#   robot.drive(delta, vel, aim, pose)      once a frame; vel and aim are flat (x, z)
#   robot.set_gun(0 or 1)                   autocannon or scattergun
#   robot.set_hand("club" / "fist" / "hook")
#   robot.muzzle()  robot.winch()  robot.hand()  robot.lamp()    global transforms
#   robot.set_armor(on, which)              panels on or off, all or one from PLATES
#   robot.show_plug(on)                     the cable socket on his head
#   robot.wear(node)                        replaces the backpack
#   robot.fallen = true                     collapses; false gets it back up
#
# pose, all optional:
#   duck 0-1, blind 0-1 (gun held up over cover), kick 0-1 (recoil), reload 0-1 (how far through)
#   aiming (bool), air (bool), lean (radians, + is its right), shift (Vector2, upper body, metres)
#   hand (global Transform3D: where the fist grips, Y along the club)
#   rig, rig_w (a whole-body attack pose from combo.gd, and how much of it to use 0-1)
const FULL := "res://assets/robot/plated.glb"
const GAME := "res://assets/robot/plated.glb"
const LIGHT := "res://assets/robot/operator_lite.glb"
const SIZE := 1.08
# Standing height of the hips, and how far ahead of them the feet sit.
const STAND := 0.83
const AHEAD := 0.12
# How far the joint above the ankle opens when the leg is at full stretch.
const OPEN := 1.0
# From the ankle to the ball of the foot.
const TOES := 0.11
const SIDES := ["R", "L"]
const PLATES := ["ArmorChest", "ArmorArm", "ArmorThighR", "ArmorThighL", "ArmorShinR", "ArmorShinL", "ArmorHockR", "ArmorHockL"]
# The last two run up either side of the spine.
const RAMS := 10
const BONES_BACK := 5
# Colour, metal, roughness. The order is fixed by the model.
const PALETTE := [
	["8a857c", 0.82, 0.6], ["3b3936", 0.78, 0.62], ["262524", 0.55, 0.7], ["b9b6ae", 1.0, 0.26],
	["6b4a33", 0.35, 0.8], ["08201d", 0.3, 0.1], ["ffb454", 0.0, 0.3], ["141312", 0.0, 0.55],
	["5f5e5a", 0.35, 0.62], ["474643", 0.35, 0.65], ["47443e", 0.5, 0.6], ["171615", 0.0, 0.9],
	["756f60", 0.0, 0.82], ["5c3316", 0.0, 0.8]]

static var _wear: Texture2D

var light := false
var armless := false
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
var _scan := 0.0
var _last_aim := 0.0
var _thigh := 0.0
var _sole := 0.0
var _leg := 0.0
var _jointed := false
# Springs: x is the value, y its speed.
var _tip := Vector2.ZERO
var _roll := Vector2.ZERO
var _rock := Vector2.ZERO
var _hip := Vector2(STAND, 0)
var _chest := Vector2.ZERO
var _look := Vector2.ZERO
var _yaw_speed := 0.0
var _trail := Vector2.ZERO
var _fast := 0.0
var _glide := 0.0
var _steady := 0.0
var _room := 0.8
var _aloft := 0.0
var _back := false
# Gun arm springs: upper arm swing and spread, barrel heading (from the chest), dip, roll, and push back.
var _g_swing := Vector2.ZERO
var _g_out := Vector2.ZERO
var _g_yaw := Vector2.ZERO
var _g_chest := 0.0
var _g_dip := Vector2.ZERO
var _g_roll := Vector2.ZERO
var _g_back := Vector2.ZERO
# Chest turn from holding the gun, its roll with the step, and the shift of weight while standing.
var _blade := Vector2.ZERO
var _heave := Vector2.ZERO
var _lean_on := Vector2.ZERO
var _nod := Vector2.ZERO
# Spine: how far it is bent over (less than 0 is drawn up tall), bowed out behind, stretched,
# and bent to the side.
var _hunch := Vector2.ZERO
var _bow := Vector2.ZERO
var _rise := Vector2.ZERO
var _side := Vector2.ZERO
var _posture := 0.0
# What is left to blend after the stride restarts on the other foot.
var _skip := 0.0
# How much of a stride each foot spends on the floor, and how far the walk is forwards (-1 back).
var _duty := 0.6
var _along := 1.0
var _hot := 0.0
var _kicked := 0.0
var _stood := 0.0
# What he does when nothing is happening: where he looks, which leg he rests on, fidgets.
var _glance := Vector2.ZERO
var _glance_wait := 1.0
var _hip_side := 1.0
var _hip_wait := 2.0
var _fidget := -1
var _fidget_t := 0.0
var _fidget_wait := 3.5
var _turning := false
var _was_moving := false
var _ready_to_go := false
var _last_root := Vector3.ZERO
var _feet: Array = []
var _hand_goal := Transform3D()
var hand_room := Callable()      # given where his right hand would be and the time step, where it can be
var _rope: MultiMesh
var _rope_node: MultiMeshInstance3D

static func make(cheap := false, for_rope_arm := false) -> Node3D:
	var me: Node3D = load("res://scripts/robot_body.gd").new()
	me.light = cheap
	me.armless = for_rope_arm and not cheap
	me._build()
	return me

func _build() -> void:
	model = (load(LIGHT if light else (GAME if armless else FULL)) as PackedScene).instantiate()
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
	_jointed = _b.has("HockR")
	_leg = _rest("LowerLegR").length() + _shank("R", OPEN).length()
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
	_rope.instance_count = 30 if light else 60
	_rope_node = MultiMeshInstance3D.new()
	_rope_node.multimesh = _rope
	_rope_node.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	skel.add_child(_rope_node)
	set_gun(0)
	set_hand("club")
	show_plug(false)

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

# The socket on his head for the far end of the cable. Off until the cable really goes there.
func show_plug(on: bool) -> void:
	_show("Plug", on)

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

# Armor panels on or off, all of them or one from PLATES.
func set_armor(on: bool, which := "") -> void:
	for n in PLATES:
		if which == "" or which == n:
			if _b.has(n):
				_show(n, on)

# Swap the built-in pack for another model, drawn in the pack's own space (+Z towards the chest).
func wear(pack: Node3D) -> void:
	_show("PackShell", false)
	_show("MiniWinch", false)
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
	# A hitch must not fling the springs about.
	var dt := minf(delta, 0.05)
	_down = lerpf(_down, 1.0 if fallen else 0.0, _ease(7.0, dt))
	var up_there: bool = pose.get("air", false) and not fallen
	_air = lerpf(_air, 1.0 if up_there else 0.0, _ease(14.0, dt))
	var alive := 1.0 - _down
	var duck: float = float(pose.get("duck", 0.0)) * alive
	var kick: float = pose.get("kick", 0.0)
	var blind: float = float(pose.get("blind", 0.0)) * alive
	var lean: float = pose.get("lean", 0.0)
	var shift: Vector2 = pose.get("shift", Vector2.ZERO)
	var aiming: bool = pose.get("aiming", false)
	if fallen:
		vel = Vector2.ZERO
	var speed := vel.length()
	var aim_yaw := _last_aim if fallen or aim.length() < 0.01 else atan2(aim.x, aim.y)
	_last_aim = aim_yaw
	if not _ready_to_go:
		_ready_to_go = true
		yaw = aim_yaw
		_g_chest = aim_yaw

	# Hips go where it walks, a little toward the aim; it backs up rather than twisting right
	# round. Standing, they only follow once the chest has turned a good way.
	var off_aim := absf(angle_difference(yaw, aim_yaw))
	var want := yaw
	var moving := speed > 0.4
	if moving:
		want = atan2(vel.x, vel.y)
		var apart := absf(angle_difference(aim_yaw, want))
		_back = apart > deg_to_rad(82.0 if _back else 112.0)
		if _back:
			want += PI
		want = lerp_angle(want, aim_yaw, 0.25)
		_turning = true
	elif _turning or off_aim > (0.3 if aiming else 0.6):
		_turning = off_aim > 0.06
		want = aim_yaw
	if not fallen:
		var turn := _spring(Vector2(0, _yaw_speed), angle_difference(yaw, want), 15.0 if moving else 11.0, 1.0, dt)
		yaw = wrapf(yaw + turn.x, -PI, PI)
		_chest.x -= turn.x
		_yaw_speed = turn.y
	var rig: Dictionary = pose.get("rig", {})
	var rig_w: float = 0.0 if fallen or rig.is_empty() else float(pose.get("rig_w", 0.0))
	model.rotation.y = yaw
	if rig_w > 0.001:
		# The attack decides which way the whole body faces, spins included.
		model.rotation.y = lerp_angle(yaw, float(pose.face) - float(rig.spin), rig_w)
		yaw = lerp_angle(yaw, float(pose.face), rig_w)
		_yaw_speed = 0.0
	_go = lerpf(_go, clampf(speed / 1.5, 0.0, 1.0), _ease(10.0, dt))
	_fast = lerpf(_fast, clampf(speed / 6.5, 0.0, 1.0), _ease(12.0, dt))
	_glide = lerpf(_glide, clampf((speed - 11.0) / 4.0, 0.0, 1.0) * alive, _ease(18.0, dt))
	var fast := _fast

	# The body's weight: it lags behind every start, stop and turn, then settles.
	_trail = _trail.lerp(vel, _ease(6.5, dt))
	var push := (vel - _trail).limit_length(7.0)
	var local := Vector2(vel.x * cos(yaw) - vel.y * sin(yaw), vel.x * sin(yaw) + vel.y * cos(yaw))
	var shove := Vector2(push.x * cos(yaw) - push.y * sin(yaw), push.x * sin(yaw) + push.y * cos(yaw))
	var run := local / 6.5
	run = run.limit_length(1.0)
	_tip = _spring(_tip, run.y * 0.17 + shove.y * 0.03 + _glide * 0.22, 13.0, 0.7, dt)
	_roll = _spring(_roll, -run.x * 0.11 - shove.x * 0.028, 13.0, 0.7, dt)

	# Feet: each stays exactly where it lands until it takes its next step.
	# Long steps, and few of them: about two a second strolling, four flat out.
	var rate := 1.72 * pow(maxf(speed, 0.5), 0.45) * (1.0 + duck * 0.25)
	var longest := minf(0.52, 0.28 + 0.095 * speed) * (1.0 - duck * 0.3)
	# Shorter steps to the side, so his legs don't tangle.
	longest *= 1.0 - 0.28 * absf(local.x) / maxf(speed, 0.5)
	var duty := clampf(longest * SIZE * rate / maxf(speed, 0.5), 0.25, 0.62)
	var half := duty * speed / rate / SIZE
	_duty = lerpf(_duty, duty, _ease(10.0, dt))
	_along = lerpf(_along, clampf(local.y / maxf(speed, 0.5), -1.0, 1.0) if moving else 1.0, _ease(10.0, dt))
	var setting_off := moving and not _was_moving
	var old := phase
	_walk(dt, vel, speed, moving, half, duty, 2.0 / rate, up_there or _glide > 0.5 or fallen)
	_skip = lerpf(_skip, 0.0, _ease(9.0, dt))
	if setting_off and _was_moving:
		_skip = wrapf(_skip + old - phase, -0.5, 0.5)

	# Hips: a spring, so crouching, landing and stopping have weight.
	if up_there:
		_aloft += dt
	elif _aloft > 0.0:
		_hip.y -= clampf(_aloft * 5.0, 0.4, 2.6)
		_hunch.y += clampf(_aloft * 6.0, 0.5, 3.2)
		_rise.y -= clampf(_aloft * 1.2, 0.1, 0.6)
		_aloft = 0.0
	# Walking he comes right up over a straight leg. Running he gives at the knee and springs off.
	var upright := lerpf(_leg * 0.975, _leg * 0.93, fast) - 0.03 * _steady
	var tall := (lerpf(STAND, upright, _go) - duck * lerpf(0.36, 0.42, _go) - _glide * 0.12) * alive + 0.2 * _down
	_hip = _spring(_hip, tall, 17.0, 0.72, dt)
	var beat := (phase + _skip) * TAU
	var still := 1.0 - _go
	_idle(dt, moving or aiming or duck > 0.3 or fallen)
	_shots(kick, dt)
	# 1 with all his weight on the right foot, -1 on the left.
	var over := cos(beat - _duty * PI)
	var bob := (_go * -0.05 * smoothstep(0.35, 1.0, fast) * cos(beat * 2.0 - _duty * TAU) * (1.0 - _air) * (1.0 - _glide) + sin(time * 1.7) * 0.006 * still) * alive
	# Weight rides over whichever foot is down, and standing he rests on one leg, then the other.
	_lean_on = _spring(_lean_on, _hip_side * (1.0 - _steady * 0.7) * still * alive, 5.5, 0.85, dt)
	var sway := -_go * (1.0 - _glide) * lerpf(0.05, 0.032, fast) * over + _lean_on.x * 0.05
	var place := model.basis.orthonormalized().inverse() * Vector3(shift.x, 0, shift.y) / SIZE * 0.55
	var inv := skel.global_transform.affine_inverse()
	var hips := _hip.x + bob
	# Never so high that a planted foot is pulled off the floor.
	var room := 2.0
	if _air < 0.5 and _glide < 0.5 and not fallen:
		for i in 2:
			if _feet[i].q >= 1.0:
				var d := _ankle(inv, i)
				var away := Vector2(d.x - _rest("UpperLeg" + SIDES[i]).x - place.x, d.z - place.z + _tip.x * 0.12).length()
				room = minf(room, sqrt(maxf(0.1, _leg * _leg * 0.96 - away * away)) + d.y - _sole)
	_room = lerpf(_room, clampf(room, 0.48, 1.0), _ease(28.0, dt))
	hips = clampf(minf(hips, _room) - absf(_lean_on.x) * 0.012, 0.16, 0.95)
	_move("Pelvis", Vector3(sway + place.x, hips + _sole, place.z - duck * 0.05 - _tip.x * 0.12))
	# The hip goes forward with its leg, and the side with no weight on it drops.
	var hip_turn := _go * (1.0 - _glide) * lerpf(0.24, 0.32, fast) * cos(beat) * _along
	_turn("Pelvis", Basis.from_euler(Vector3(_tip.x * 0.25, hip_turn, sway * 2.2 + _roll.x * 0.4 + _down * 0.35)))
	_legs(inv, duck)

	# Chest: swings round to the aim, leans into the run, rocks with the gun.
	var off := angle_difference(yaw, aim_yaw)
	_chest = _spring(_chest, clampf(off, -1.7, 1.7), 24.0, 0.9, dt)
	var twist := clampf(_chest.x, -1.9, 1.9)
	_flex(dt, duck, fast, beat, float(pose.get("reload", 0.0)), up_there, shove)
	var pitch := _hunch.x + _tip.x * 0.8 + duck * 0.22 + _down * 0.85 + _air * 0.12 + sin(time * 1.5) * 0.01 * alive + _hip.y * -0.05
	_rock = _spring(_rock, 0.0, 19.0, 0.55, dt)
	# Gun shoulder forward when he means it; shoulders swing against the hips when he walks.
	var ready := maxf(_steady, _hot)
	_blade = _spring(_blade, (-0.3 * ready + _lean_on.x * 0.1 * (1.0 - ready)) * (1.0 - duck * 0.5) * (1.0 - blind) * alive, 15.0, 0.75, dt)
	_heave = _spring(_heave, (sway * -2.6 + 0.05 * ready) * alive, 14.0, 0.7, dt)
	var swing := -_go * (1.0 - 0.6 * ready) * lerpf(0.2, 0.3, fast) * cos(beat) * _along - hip_turn
	var turned := twist * alive + swing * (1.0 - _glide) + _blade.x
	_bend(Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, lean + _roll.x + _heave.x + _side.x + _down * 0.25) * Basis(Vector3.UP, turned) * Basis(Vector3.RIGHT, -_rock.x))
	# Head: gets to the aim first and stays level; tucks down to the gun when he aims.
	_scan = lerpf(_scan, 0.0 if moving or aiming or _hot > 0.1 else 1.0, _ease(4.0, dt))
	_look = _spring(_look, clampf(off - turned - hip_turn, -1.1, 1.1) * (1.0 - _scan * 0.5) + _glance.x * _scan * alive, 26.0, 0.8, dt)
	_nod = _spring(_nod, (_glance.y * _scan + 0.1 * ready + _hip.y * 0.05) * alive - _rock.x * 0.7, 24.0, 0.7, dt)
	_turn("Neck", Basis(Vector3.RIGHT, -pitch * 0.6 * alive + 0.35 * _down))
	_turn("Head", Basis.from_euler(Vector3(-pitch * 0.3 * alive - bob * 1.6 + _nod.x, _look.x, -(lean + _roll.x + _heave.x + _side.x) * 0.7 + (0.16 * ready - _glance.x * 0.2 * _scan) * alive)))
	_turn("Core", Basis(Vector3.BACK, time * 0.5))

	_steady = lerpf(_steady, 1.0 if aiming else 0.0, _ease(13.0, dt))
	_gun_arm(dt, wrapf(yaw + hip_turn + turned, -PI, PI), aim_yaw, float(pose.get("reload", 0.0)), duck, blind, shove, beat)

	_rope_arm(dt, pose, duck, fast, beat)
	if rig_w > 0.001:
		_rig(rig, rig_w)
		# Step off from wherever the attack left the feet.
		for i in 2:
			var s: Vector3 = _at("Sole" + SIDES[i]).origin
			s.y = global_position.y
			_feet[i].at = (_feet[i].at as Vector3).lerp(s, rig_w)
			_feet[i].q = 1.0
	if hand_room.is_valid() and not fallen:
		# His arm stops at a wall: the elbow gives.
		var g := _at("Grip")
		var ok: Vector3 = hand_room.call(g.origin, dt)
		if ok.distance_squared_to(g.origin) > 0.000001:
			_grab(skel.global_transform.affine_inverse() * Transform3D(g.basis, ok), 1.0, _ruf(rig.elbow) if rig_w > 0.5 else Vector3(-0.9, -0.5, -0.7))
	else:
		_move("UpperArmR", _rest("UpperArmR"))
	_bend(Basis(_quat("Chest")))
	_pistons()
	_cable()
	mat.set_shader_parameter("power", 1.0 - _down * 0.92)

# ---------------- spine ----------------

# What the back is doing. He stoops by habit, but he can draw himself up to look about, drop into
# a crouch to shoot, work his back with every stride, and whip straight when something hits it.
func _flex(dt: float, duck: float, fast: float, beat: float, reload: float, up_there: bool, shove: Vector2) -> void:
	var alive := 1.0 - _down
	var still := 1.0 - _go
	var ready := maxf(_steady, _hot)
	var ground := (1.0 - _air) * (1.0 - _glide)
	var breath := sin(time * 1.7)
	var stride := cos(beat * 2.0 - _duty * TAU + 0.5) * _go * ground
	var hunch := still * (_posture + 0.045 * breath) * (1.0 - ready) + 0.14 * ready + _go * lerpf(-0.3, -0.1, fast) * (1.0 - 0.6 * ready) + stride * lerpf(0.03, 0.07, fast)
	var bow := 0.015 * ready + still * (maxf(_posture, 0.0) * 0.2 + 0.008 * breath) + stride * 0.014 + duck * 0.03
	var rise := still * (-0.1 * _posture + 0.01 * breath) - 0.012 * ready - duck * 0.025 - stride * 0.014
	var side := -_lean_on.x * 0.15 - clampf(_yaw_speed, -6.0, 6.0) * 0.022 + _go * ground * 0.04 * cos(beat - _duty * PI)
	hunch += shove.y * 0.022
	if _fidget == 3:
		# Straightens right up to see over things, then settles back down.
		var up := _bump(_fidget_t, 0.0, 0.22, 0.72, 1.0)
		hunch -= 0.42 * up
		rise += 0.05 * up
		bow -= 0.02 * up
	elif _fidget >= 0:
		hunch += 0.1 * sin(_fidget_t * PI)
	if reload > 0.0 and reload < 1.0:
		# Back arched as the gun goes up, then folds down over it to drive the magazine home.
		hunch += -0.2 * _bump(reload, 0.0, 0.18, 0.42, 0.56) + 0.3 * _bump(reload, 0.48, 0.64, 0.76, 0.94)
		side += 0.14 * _bump(reload, 0.0, 0.2, 0.4, 0.6) - 0.12 * _bump(reload, 0.48, 0.64, 0.76, 0.94)
		bow += 0.03 * _bump(reload, 0.48, 0.64, 0.76, 0.94)
	if up_there:
		# Long on the way up, gathered on the way down.
		var k := smoothstep(0.08, 0.42, _aloft)
		hunch = lerpf(-0.3, 0.24, k)
		rise = lerpf(0.05, -0.015, k)
		bow = 0.035 * k
	hunch = lerpf(hunch, -0.12, _glide)
	rise = lerpf(rise, 0.035, _glide)
	_hunch = _spring(_hunch, hunch * alive, 15.0, 0.55, dt)
	_bow = _spring(_bow, bow * alive, 17.0, 0.55, dt)
	_rise = _spring(_rise, rise * alive, 18.0, 0.55, dt)
	_side = _spring(_side, side * alive, 12.0, 0.6, dt)

# Turn the chest on the hips through the whole spine: each vertebra takes its share, and the
# chest rides on the top one. Measured against the pelvis.
func _bend(chest: Basis) -> void:
	var full := chest.get_rotation_quaternion()
	var bow := clampf(_bow.x, -0.04, 0.08)
	var long := 1.0 + clampf(_rise.x, -0.06, 0.07) / 0.2
	var at := Vector3(0, 0.05, -0.008)
	var from := at
	for i in BONES_BACK + 1:
		var top := i == BONES_BACK
		var u := 1.0 if top else (i + 0.5) / BONES_BACK
		var name := "SpineCup" if top else "Spine%d" % i
		var rest := _rest(name)
		at += Quaternion.IDENTITY.slerp(full, u - 0.5 / BONES_BACK) * (rest - from) * long
		from = rest
		var out := Vector3(0, 0, -bow * sin(u * PI))
		_move(name, at + out)
		skel.set_bone_pose_rotation(_b[name], Quaternion.IDENTITY.slerp(full, u) * Quaternion(Vector3.RIGHT, -bow * 9.0 * cos(u * PI) * (0.0 if top else 1.0)))
	_move("Chest", at)
	skel.set_bone_pose_rotation(_b["Chest"], full)

# ---------------- gun arm ----------------

# Every shot is a shove: into the elbow, through the shoulder, and down to the hips.
func _shots(kick: float, dt: float) -> void:
	if kick > _kicked + 0.25 and not fallen:
		var big := gun == 1
		var hard := clampf(kick, 0.6, 1.8)
		var side := randf_range(-1.0, 1.0)
		_hot = 1.0
		_stood = 0.9
		_g_back.y += (2.8 if big else 2.0) * hard
		_g_dip.y -= (9.0 if big else 2.0) * hard
		_g_roll.y += (5.0 if big else 1.8) * side * hard
		_g_swing.y += (5.0 if big else 1.3) * hard
		_g_yaw.y += (1.6 if big else 0.9) * side
		_rock.y += (3.0 if big else 1.0) * hard
		_blade.y += (4.2 if big else 1.4) * hard
		_hunch.y -= (4.8 if big else 1.3) * hard
		_bow.y += (0.9 if big else 0.16) * hard
		_tip.y -= (1.5 if big else 0.12) * hard
		_hip.y -= (0.5 if big else 0.05) * hard
	_kicked = kick
	_stood -= dt
	if _stood <= 0.0:
		_hot = lerpf(_hot, 0.0, _ease(3.5, dt))

# Standing about: he looks round in quick stops, changes legs, and fusses with the gun.
func _idle(dt: float, busy: bool) -> void:
	_glance_wait -= dt
	if _glance_wait <= 0.0:
		_glance_wait = randf_range(0.6, 2.4)
		_glance = Vector2(randf_range(-0.75, 0.75), randf_range(-0.16, 0.2)) if randf() < 0.75 else Vector2.ZERO
	_hip_wait -= dt
	if _hip_wait <= 0.0:
		_hip_wait = randf_range(2.6, 5.0)
		_hip_side = -signf(_hip_side) * randf_range(0.7, 1.0)
		# Each time he settles he sits differently on his spine: drawn up, or slumped.
		_posture = randf_range(-0.3, -0.12) if _posture > -0.05 else randf_range(0.02, 0.16)
	if busy or _hot > 0.1:
		_fidget = -1
		_fidget_wait = maxf(_fidget_wait, 2.0)
	elif _fidget >= 0:
		_fidget_t += dt / 1.9
		if _fidget_t >= 1.0:
			_fidget = -1
			_fidget_wait = randf_range(3.0, 6.0)
	else:
		_fidget_wait -= dt
		if _fidget_wait <= 0.0:
			_fidget = randi() % 4
			_fidget_t = 0.0

static func _bump(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))

# Carried low and swinging while he moves, up and braced to shoot. The arm has weight: it is
# late into every turn and stop, and bounces back from each shot. Once he is shooting the barrel
# is on the aim, whatever the rest of him is doing.
func _gun_arm(dt: float, chest_yaw: float, aim_yaw: float, reload: float, duck: float, blind: float, shove: Vector2, beat: float) -> void:
	var alive := 1.0 - _down
	var ready := maxf(maxf(_steady, _hot), blind)
	var loose := 1.0 - ready
	var fast := _fast
	# Carry. It swings with the opposite leg, and the barrel drops a little late.
	var step := -cos(beat) * _go * (1.0 - _glide) * _along
	var late := -cos(beat - 0.7) * _go * (1.0 - _glide) * _along
	var breath := sin(time * 1.7)
	var swing := loose * (0.1 + lerpf(0.3, 0.62, fast) * step + 0.03 * breath) - ready * 0.5
	var out := loose * (0.08 + 0.12 * _go + 0.05 * sin(beat)) + ready * 0.04
	var dip := loose * (0.5 - 0.1 * fast + lerpf(0.16, 0.34, fast) * late + 0.03 * sin(time * 1.7 - 0.8))
	var across := loose * (-0.22 - 0.2 * fast - 0.1 * late)
	var roll := loose * (0.15 + 0.15 * late)
	var back := loose * 0.02 * breath
	# Thrown forward by a stop, left behind by a start.
	swing += loose * shove.y * 0.07
	dip += loose * shove.y * -0.05
	out += loose * shove.x * 0.05
	if _fidget >= 0:
		var t := _fidget_t
		if _fidget == 0:
			# Lifts it and turns it over for a look.
			var up := _bump(t, 0.0, 0.25, 0.75, 1.0)
			swing -= 0.75 * up
			dip -= 0.95 * up
			across -= 0.5 * up
			roll += up * (0.5 + 0.8 * sin(t * 9.0))
		elif _fidget == 1:
			# Shakes something loose.
			var up := _bump(t, 0.0, 0.2, 0.7, 1.0)
			swing -= 0.3 * up
			dip += up * 0.35 * sin(t * 44.0)
			roll += up * 0.3 * sin(t * 37.0)
			back += up * 0.02 * sin(t * 44.0)
		elif _fidget == 2:
			# Rolls the shoulder.
			swing += 0.45 * sin(t * TAU) * sin(t * PI)
			out += 0.35 * sin(t * PI) * sin(t * PI)
			back += 0.05 * sin(t * TAU + 0.8) * sin(t * PI)
	# Airborne it goes up and out for balance; in a dash it is pulled in tight.
	swing = lerpf(swing, -0.35 - 0.3 * ready, _air * 0.9)
	out = lerpf(out, 0.6, _air * (1.0 - 0.6 * ready))
	dip = lerpf(dip, -0.15, _air * loose)
	swing = lerpf(swing, 0.75, _glide * loose)
	dip = lerpf(dip, 0.3, _glide * loose)
	swing -= duck * 0.25 * (1.0 - blind) + 1.6 * blind
	out += 0.25 * blind
	dip -= loose * duck * 0.25
	dip += loose * _hip.y * -0.1
	# Reload: swings the gun up and rolls it over, jolts the empty out, slams the new one home low
	# down, and throws it back up to the aim.
	if reload > 0.0 and reload < 1.0:
		var up := _bump(reload, 0.0, 0.18, 0.42, 0.56)
		var shake := _bump(reload, 0.2, 0.24, 0.3, 0.38)
		var down := _bump(reload, 0.48, 0.62, 0.78, 0.94)
		var slam := _bump(reload, 0.64, 0.68, 0.7, 0.78)
		swing = lerpf(lerpf(swing, -0.85, up), 0.35, down) + 0.3 * shake + 0.3 * slam
		dip = lerpf(lerpf(dip, -0.95, up), 0.75, down) + 0.4 * shake + 0.25 * slam
		across = lerpf(lerpf(across, -0.35, up), -0.6, down)
		roll = lerpf(lerpf(roll, 1.3, up), -0.5, down)
		out = lerpf(out, 0.3, up)
		back += 0.07 * slam - 0.03 * shake
		_rock.y += (slam * 9.0 - shake * 6.0) * dt
	swing = lerpf(swing, 0.35, _down)
	dip = lerpf(dip, 0.85, _down)

	var grip := clampf(ready, 0.0, 1.0)
	_g_swing = _spring(_g_swing, swing, lerpf(13.0, 24.0, grip), lerpf(0.5, 0.62, grip), dt)
	_g_out = _spring(_g_out, out, lerpf(11.0, 22.0, grip), 0.55, dt)
	_g_dip = _spring(_g_dip, dip, lerpf(12.0, 30.0, grip), lerpf(0.5, 0.65, grip), dt)
	_g_roll = _spring(_g_roll, roll, lerpf(12.0, 24.0, grip), 0.5, dt)
	_g_back = _spring(_g_back, back, 26.0, 0.5, dt)
	# The barrel turns on the chest, and a turn of the chest leaves it behind for a moment.
	_g_yaw.x -= clampf(angle_difference(_g_chest, chest_yaw), -0.3, 0.3)
	_g_chest = chest_yaw
	var goal := clampf(angle_difference(chest_yaw, aim_yaw) + across, -1.3, 1.1)
	_g_yaw = _spring(_g_yaw, goal, lerpf(13.0, 42.0, grip), lerpf(0.55, 0.85, grip), dt)
	_g_yaw.x = clampf(_g_yaw.x, -1.5, 1.3)

	# The ball joint gives a little: the whole arm is driven back, or shrugs.
	_move("UpperArmL", _rest("UpperArmL") + Vector3(0, 0.02 * absf(_g_out.x) + 0.012 * breath * loose, -clampf(_g_back.x, -0.05, 0.09)))
	_turn("UpperArmL", Basis.from_euler(Vector3(clampf(_g_swing.x + _g_back.x * 2.0, -2.6, 1.1), 0, clampf(_g_out.x, -0.1, 0.9))))
	var flat := Vector3.BACK.rotated(Vector3.UP, angle_difference(model.rotation.y, chest_yaw) + _g_yaw.x)
	var side := Vector3.UP.cross(flat)
	var barrel := flat.rotated(side, clampf(_g_dip.x, -1.35, 1.1))
	_point("ForearmL", _rest("Muzzle0"), barrel, Vector3.UP.rotated(side, clampf(_g_dip.x, -1.35, 1.1)).rotated(barrel, clampf(_g_roll.x, -1.6, 1.6)))

# The rope arm hangs and swings, or reaches for the grip it is given.
func _rope_arm(dt: float, pose: Dictionary, duck: float, fast: float, beat: float) -> void:
	var swing := cos(beat) * _go * (1.0 - _glide) * _along
	_turn("UpperArmR", Basis.from_euler(Vector3(swing * (0.25 + 0.2 * fast) - 0.35 * duck - 0.5 * _air + 0.3 * _down + 0.5 * _glide, 0, -0.12 * _go)))
	_turn("ForearmR", Basis.from_euler(Vector3(-0.1 * _go - 0.35 * duck - 0.5 * _air - (sqrt(swing * swing + 0.04) + swing) * 0.15, 0, 0)))
	_turn("Hand", Basis())
	if pose.has("hand") and not fallen:
		_hand_goal = pose.hand
		_reach = lerpf(_reach, 1.0, _ease(30.0, dt))
	else:
		_reach = lerpf(_reach, 0.0, _ease(10.0, dt))
	if _reach > 0.01:
		_grab(skel.global_transform.affine_inverse() * _hand_goal, _reach)

# ---------------- feet ----------------

# Where each foot is in the world. A step starts when the gait says so, or when standing still
# leaves a foot in an awkward place, and always lands where the body is about to be.
func _walk(dt: float, vel: Vector2, speed: float, moving: bool, half: float, duty: float, cycle: float, loose: bool) -> void:
	var root := global_position
	var facing := Basis(Vector3.UP, model.global_rotation.y)
	var reach := half * SIZE
	var dir := Vector3(vel.x, 0, vel.y) / maxf(speed, 0.01)
	var homes: Array[Vector3] = []
	for i in 2:
		homes.append(root + facing * Vector3(_rest("UpperLeg" + SIDES[i]).x * (1.0 - 0.25 * _fast), 0, AHEAD * (1.0 - _go) - 0.01 * _go) * SIZE)
	if loose and not _feet.is_empty() and root.distance_to(_last_root) <= 1.5:
		# Off the floor the feet drift back under him, from wherever the stride left them.
		for i in 2:
			var f: Dictionary = _feet[i]
			var k := _ease(14.0, dt)
			f.at = ((f.at as Vector3) + root - _last_root).lerp(homes[i], k)
			f.yaw = lerp_angle(f.yaw, yaw, k)
			f.lift = lerpf(f.lift, 0.0, k)
			f.toe = lerpf(f.toe, 0.0, k)
			f.from = f.at
			f.from_yaw = f.yaw
			f.q = 1.0
			f.wait = 0.0
		_was_moving = false
		_last_root = root
		return
	if _feet.is_empty() or root.distance_to(_last_root) > 1.5:
		if _feet.is_empty():
			_feet = [{}, {}]
		for i in 2:
			_feet[i] = {"at": homes[i], "from": homes[i], "yaw": yaw, "from_yaw": yaw, "q": 1.0, "time": 0.2, "lift": 0.0, "heel": 0.0, "toe": 0.0, "wait": 0.0}
		_was_moving = false
		_last_root = root
		return
	_last_root = root
	if moving:
		if not _was_moving:
			# Set off on whichever foot is further behind.
			var lag := [(_feet[0].at - homes[0]).dot(dir), (_feet[1].at - homes[1]).dot(dir)]
			phase = duty if lag[0] <= lag[1] else fposmod(duty + 0.5, 1.0)
		phase = fposmod(phase + dt / cycle, 1.0)
	_was_moving = moving
	for i in 2:
		var f: Dictionary = _feet[i]
		var other: Dictionary = _feet[1 - i]
		f.at.y = root.y
		f.wait += dt
		var astray: Vector3 = homes[i] - f.at
		if f.q >= 1.0:
			var go := false
			if moving:
				var p := fposmod(phase + 0.5 * i, 1.0)
				go = (p >= duty and p < duty + (1.0 - duty) * 0.6 and f.wait > cycle * 0.25) or (astray.length() > reach * 1.45 + 0.08 and (other.q >= 1.0 or other.q > 0.5))
			else:
				var crooked := absf(angle_difference(f.yaw, yaw))
				go = other.q >= 1.0 and other.wait > 0.04 and (astray.length() > 0.07 or crooked > 0.35) and astray.length() + crooked * 0.2 >= (homes[1 - i] - other.at).length() + absf(angle_difference(other.yaw, yaw)) * 0.2 - 0.02
			if go:
				f.q = 0.0
				f.from = f.at
				f.from_yaw = f.yaw
				f.time = clampf((1.0 - duty) * cycle, 0.13, 0.6) if moving else 0.24
				f.high = lerpf(0.1, 0.36, smoothstep(0.2, 1.0, _fast)) * lerpf(0.55, 1.0, maxf(_along, 0.0)) if moving else clampf(0.03 + astray.length() * 0.12, 0.03, 0.09)
		if f.q < 1.0:
			if moving:
				f.time = minf(f.time, maxf(0.1, (1.0 - duty) * cycle))
			f.q = minf(1.0, f.q + dt / f.time)
			var q: float = f.q
			var e := q * q * (3.0 - 2.0 * q)
			var target: Vector3 = homes[i]
			if moving:
				target += dir * (reach + speed * (1.0 - q) * f.time)
			f.at = (f.from as Vector3).lerp(target, e)
			f.yaw = lerp_angle(f.from_yaw, yaw, e)
			# Heel up behind him first, then the knee carries it through.
			f.lift = pow(sin(PI * pow(q, 0.75)), 1.3) * f.high
			f.wait = 0.0
			if q >= 1.0:
				f.lift = 0.0
		# Roll off the toes at the back of the stride, toes up before landing.
		var roll := 0.0
		var ahead := cos(angle_difference(f.yaw, atan2(dir.x, dir.z))) if moving else 0.0
		var much := lerpf(0.75, 1.0, _fast) * maxf(ahead, 0.0)
		if f.q < 1.0:
			roll = (1.15 * (1.0 - f.q) * (1.0 - f.q) - 0.42 * smoothstep(0.45, 0.95, f.q)) * much
		elif moving:
			var x: float = astray.dot(dir) / maxf(reach, 0.05)
			roll = (0.95 * smoothstep(0.1, 1.15, x) - 0.34 * smoothstep(-0.55, -1.0, x)) * much
		f.toe = lerpf(f.toe, roll, _ease(26.0, dt))
		f.heel = sin(maxf(f.toe, 0.0)) * TOES

# Where a foot's ankle is, in model space, rolled over its heel or its toes.
func _ankle(inv: Transform3D, i: int) -> Vector3:
	var f: Dictionary = _feet[i]
	var turn := Basis(Vector3.UP, angle_difference(model.global_rotation.y, f.yaw))
	var pivot := Vector3(0, 0, TOES if f.toe > 0.0 else -0.05)
	return inv * f.at + Vector3(0, f.lift, 0) + turn * pivot + turn * Basis(Vector3.RIGHT, f.toe) * (Vector3(0, _sole, 0) - pivot)

func _legs(inv: Transform3D, duck: float) -> void:
	for i in 2:
		var f: Dictionary = _feet[i]
		var s: String = SIDES[i]
		var hip := _in("UpperLeg" + s)
		var turn := Basis(Vector3.UP, angle_difference(model.global_rotation.y, f.yaw))
		var tilt := turn * Basis(Vector3.RIGHT, f.toe)
		var ankle := _ankle(inv, i)
		var out := 1.0 if i == 1 else -1.0
		# In the air, sliding in a dash, and in a heap, the legs go with the body instead.
		var free := maxf(maxf(_air, _glide), _down)
		if free > 0.001:
			var tuck := Vector3(hip.x, hip.y - 0.5 - 0.08 * i, hip.z + 0.22 - 0.3 * i)
			var slide := Vector3(hip.x + out * 0.03, _sole + 0.07 * i, hip.z + 0.42 - 0.85 * i)
			var heap := Vector3(hip.x + out * 0.05, _sole, hip.z + (0.12 if i == 0 else 0.42))
			var total := _air + _glide + _down
			var to := (tuck * _air + slide * _glide + heap * _down) / total
			var w := smoothstep(0.0, 1.0, free)
			ankle = ankle.lerp(to, w)
			tilt = Basis(tilt.get_rotation_quaternion().slerp(Quaternion(Vector3.RIGHT, (0.5 * _air + (0.1 + 0.6 * i) * _glide) / total), w))
		_leg_to(s, ankle, Vector3(out * (0.12 + duck * 0.25), 0, 1))
		_turn_global("Foot" + s, tilt)

# Knee to ankle with the hock opened this far. Older models have no joint there.
func _shank(s: String, open: float) -> Vector3:
	if not _jointed:
		return _rest("Foot" + s)
	return _rest("Hock" + s) + Basis(Vector3.RIGHT, open) * _rest("Foot" + s)

# The joint above the ankle straightens as the leg stretches and folds as it tucks up, so he
# can stand tall and reach out with a long leg. Returns how far it is open.
func _hock(s: String, d: float) -> float:
	if not _jointed:
		return 0.0
	var open := OPEN * smoothstep(0.5, 0.9, d) - 0.2 * (1.0 - smoothstep(0.3, 0.55, d))
	_turn("Hock" + s, Basis(Vector3.RIGHT, open))
	return open

# Hip and knee bend so the ankle lands on a point, knee toward `knee`. Model space.
func _leg_to(s: String, ankle: Vector3, knee: Vector3) -> void:
	var hip := _in("UpperLeg" + s)
	var a := _rest("LowerLeg" + s)
	var to := ankle - hip
	var b := _shank(s, _hock(s, to.length()))
	var l1 := a.length()
	var l2 := b.length()
	var d := maxf(to.length(), absf(l1 - l2) * 1.02)
	# Eases into full stretch, so the knee never snaps straight.
	var most := (l1 + l2) * 0.999
	var soft := most * 0.03
	if d > most - soft:
		d = most - soft * exp(-(d - most + soft) / soft)
	to = to.normalized()
	var bend := (knee - to * knee.dot(to)).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var thigh := to * along + bend * sqrt(maxf(0.0, l1 * l1 - along * along))
	# Both bones turn about the same knee pin, so nothing flips when the knee comes up high.
	var pin := bend.cross(to).normalized()
	_turn_global("UpperLeg" + s, _hinge(thigh, pin) * _hinge(a, Vector3.BACK.cross(a).normalized()).inverse())
	_turn_global("LowerLeg" + s, _hinge(to * d - thigh, pin) * _hinge(b, Vector3.BACK.cross(b).normalized()).inverse())

static func _hinge(along: Vector3, pin: Vector3) -> Basis:
	var z := along.normalized()
	return Basis(pin, z.cross(pin), z)

# ---------------- motion helpers ----------------

static func _ease(rate: float, dt: float) -> float:
	return 1.0 - exp(-dt * rate)

# A damped spring: x is where it is, y how fast it is going.
static func _spring(s: Vector2, goal: float, stiff: float, damp: float, dt: float) -> Vector2:
	var steps := maxi(1, ceili(dt * 120.0))
	var h := dt / steps
	for i in steps:
		s.y += (stiff * stiff * (goal - s.x) - 2.0 * damp * stiff * s.y) * h
		s.x += s.y * h
	return s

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
	var ankle := _shank(s, _hock(s, Vector2(h, ahead).length()))
	var shin := _flat(ankle)
	var d := clampf(Vector2(h, ahead).length(), absf(_thigh - shin) * 1.02, (_thigh + shin) * 0.997)
	var lean := atan2(ahead, h)
	var up := lean + acos(clampf((_thigh * _thigh + d * d - shin * shin) / (2.0 * _thigh * d), -1.0, 1.0))
	var low := lean - acos(clampf((shin * shin + d * d - _thigh * _thigh) / (2.0 * shin * d), -1.0, 1.0))
	var knee := _rest("LowerLeg" + s)
	var a := -(up - atan2(knee.z, -knee.y))
	var b := -(low - atan2(ankle.z, -ankle.y))
	_turn("UpperLeg" + s, Basis(Vector3.RIGHT, a))
	_turn("LowerLeg" + s, Basis(Vector3.RIGHT, b - a))
	_turn("Foot" + s, Basis(_quat("Hock" + s)).inverse() * Basis(Vector3.RIGHT, -b + toe) if _jointed else Basis(Vector3.RIGHT, -b + toe))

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

# The working end of the cable: off the winch, up beside the pack, over the shoulder, down the
# outside of the arm and into the fist. The other end leaves the winch for the base (see winch()).
func _cable() -> void:
	_rope_node.visible = rope_on
	if not rope_on:
		return
	var elbow := _rest("ForearmR")
	var top := _rest("UpperArmR")
	var pts := [_in("Reel", Vector3(-0.04, -0.036, -0.01)), _in("Reel", Vector3(-0.1, -0.03, -0.035)), _in("Reel", Vector3(-0.235, 0.05, -0.02)),
		_in("Chest", top + Vector3(0.0, -0.03, -0.2)), _in("Chest", top + Vector3(-0.01, 0.1, -0.1)), _in("Chest", top + Vector3(-0.05, 0.115, 0.0)),
		_in("UpperArmR", Vector3(-0.115, 0.0, 0.01)), _in("UpperArmR", elbow * 0.55 + Vector3(-0.085, 0.0, -0.01)), _in("UpperArmR", elbow + Vector3(-0.095, 0.0, -0.05))]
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
	# The back stretches and arches to wind up, then squashes and bows into the blow.
	_bow.x = lerpf(_bow.x, float(rig.get("bow", 0.0)), w)
	_rise.x = lerpf(_rise.x, float(rig.get("rise", 0.0)), w)
	_bend(Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, coil) * Basis(Vector3.BACK, float(rig.roll)))
	# The shoulders are thrown back and driven through.
	_move("UpperArmR", _rest("UpperArmR") + _ruf(rig.get("shoulder_r", Vector3.ZERO)) * w)
	_move("UpperArmL", skel.get_bone_pose_position(_b["UpperArmL"]) + _ruf(rig.get("shoulder_l", Vector3.ZERO)) * w)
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
