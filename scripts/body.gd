extends SkeletonModifier3D
# The player's animated body. The library's clips drive the legs and hips; on top of that the
# spine turns to the aim, the arms reach for the gun, and the feet stay planted in a crouch.
# It only follows the player's rig, so aiming, shooting and hitboxes are untouched.
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const SCENE := preload("res://assets/animations/universal_animation_library/AnimationLibrary_Godot_Standard.glb")
const SIZE := 0.92
const GUN_SIZE := 0.8
# Where the gun sits on this body, compared with the robot.
const GUN_SHIFT := Vector3(-0.2, 0.13, 0.2)
# Ground speed of each clip at normal rate, measured from the planted foot.
const STRIDE := {"Walk": 1.09, "Jog_Fwd": 5.95, "Sprint": 8.87}
# The left shoulder leads, as when shouldering a rifle.
const BLADE := 0.5

var player: Node3D
var model: Node3D
var anim: AnimationPlayer
var skel: Skeleton3D
var clip := ""
var leg_yaw := 0.0
var drop := 0.0
var bones := {}
var grips: Array = []
var fingers := {}
var dead := false
var lunge := 0.0

static func make(owner_: Node3D) -> Node:
	var me: Node = load("res://scripts/body.gd").new()
	me.player = owner_
	me._setup()
	return me

func _setup() -> void:
	model = SCENE.instantiate()
	model.scale = Vector3.ONE * SIZE
	player.add_child(model)
	anim = model.get_node("AnimationPlayer")
	skel = model.find_child("Skeleton3D")
	for name in ["hips", "spine.001", "spine.002", "spine.003", "head", "upper_arm.L", "forearm.L", "hand.L", "upper_arm.R", "forearm.R", "hand.R", "thigh.L", "shin.L", "foot.L", "thigh.R", "shin.R", "foot.R"]:
		bones[name] = skel.find_bone("DEF-" + name)
	# Borrow the closed hands from the pistol clip.
	var hold := anim.get_animation("Pistol_Idle")
	for i in hold.get_track_count():
		var bone := String(hold.track_get_path(i).get_concatenated_subnames())
		if hold.track_get_type(i) == Animation.TYPE_ROTATION_3D and (bone.contains("DEF-f_") or bone.contains("thumb")):
			fingers[skel.find_bone(bone)] = hold.rotation_track_interpolate(i, 0.0)
	var mesh: MeshInstance3D = skel.get_node("Mannequin")
	mesh.set_surface_override_material(0, S.worn("suit", Color(0.17, 0.175, 0.17), 0.55, 0.55, {"carried": true, "scale": 3.0, "rust": 0.3, "scuffs": 0.9}))
	mesh.set_surface_override_material(1, S.worn("joints", Color(0.05, 0.05, 0.05), 0.3, 0.6, {"carried": true, "scale": 3.0, "glow": Color(1.0, 0.35, 0.06), "glow_power": 0.25}))
	# Left and right hand on each gun: where, which way the fingers point, which way the palm faces.
	grips = [
		[[Vector3(-0.01, -0.07, -0.44), Vector3(0.75, 0.25, -0.6), Vector3(-0.15, 1, 0)], [Vector3(0.0, -0.13, 0.07), Vector3(-0.1, -0.3, -1), Vector3(-1, 0, 0.1)]],
		[[Vector3(-0.01, -0.11, -0.5), Vector3(0.75, 0.25, -0.6), Vector3(-0.15, 1, 0)], [Vector3(0.0, -0.13, 0.09), Vector3(-0.1, -0.3, -1), Vector3(-1, 0, 0.1)]]]
	skel.add_child(self)

# Hang something on a bone. at is in the body's own axes: X left, Y up, Z forward.
func carry(bone: String, what: Node3D, at: Vector3) -> void:
	var hook := BoneAttachment3D.new()
	hook.bone_name = "DEF-" + bone
	skel.add_child(hook)
	hook.add_child(what)
	var rest := skel.get_bone_global_rest(bones[bone])
	what.transform = rest.affine_inverse() * Transform3D(Basis(), rest.origin + at)

func die() -> void:
	dead = true
	anim.speed_scale = 1.0
	anim.play("Death01", 0.1)

func revive() -> void:
	dead = false
	clip = ""

func _play(name: String, rate: float, blend := 0.16) -> void:
	if clip != name:
		clip = name
		anim.play(name, blend)
	anim.speed_scale = rate

# Called once the player has moved and aimed.
func follow(delta: float) -> void:
	var vel: Vector2 = player.vel
	var aim_yaw := atan2(player.aim.x, player.aim.y)
	var speed := vel.length()
	var low: float = player.duck
	var back := false
	var want := aim_yaw + BLADE * 0.5
	if speed > 0.4:
		want = atan2(vel.x, vel.y)
		# Run backward rather than twist right round.
		if absf(angle_difference(aim_yaw, want)) > deg_to_rad(95.0):
			back = true
			want += PI
	leg_yaw = lerp_angle(leg_yaw, want, minf(1.0, delta * (16.0 if speed > 0.4 else 9.0)))
	lunge = lerpf(lunge, 1.0 if player.dash_time > 0.0 or not player.travel.is_empty() else 0.0, minf(1.0, delta * 24.0))
	if player.air:
		_play("Jump", 1.0, 0.09)
		drop = lerpf(drop, 0.0, minf(1.0, delta * 14.0))
	elif speed < 0.4:
		_play("Crouch_Idle" if low > 0.5 else "Idle", 1.0)
		drop = lerpf(drop, 0.0, minf(1.0, delta * 14.0))
	else:
		var gait := "Walk" if speed < 2.2 and low < 0.5 else ("Sprint" if speed > 6.9 and low < 0.5 and not back else "Jog_Fwd")
		_play(gait, clampf(speed / (float(STRIDE[gait]) * SIZE), 0.3, 2.4) * (-1.0 if back else 1.0))
		drop = lerpf(drop, low * 0.36, minf(1.0, delta * 14.0))
	model.rotation.y = leg_yaw
	# Step a little way out into a lean; the spine does the rest.
	var side := Vector2(-player.aim.y, player.aim.x)
	var out: float = player.reach.dot(side) * 0.55
	model.position = Vector3(side.x * out, 0, side.y * out)

# ---------------- bones ----------------

func _process_modification_with_delta(_delta: float) -> void:
	if dead or not player:
		return
	var to_skel := skel.global_transform.affine_inverse()
	var turn := to_skel.basis.orthonormalized()
	var aim3 := (turn * Vector3(player.aim.x, 0, player.aim.y)).normalized()
	var right3 := aim3.cross(Vector3.UP)

	# Crouched run: hips down, feet where the clip put them.
	if drop > 0.01:
		var feet := [skel.get_bone_global_pose(bones["foot.L"]), skel.get_bone_global_pose(bones["foot.R"])]
		var hips := skel.get_bone_global_pose(bones["hips"])
		hips.origin.y -= drop
		skel.set_bone_global_pose(bones["hips"], hips)
		for i in 2:
			var s: String = [".L", ".R"][i]
			_reach("thigh" + s, "shin" + s, "foot" + s, feet[i].origin, Vector3(0, 0.1, 1), feet[i].basis)

	# Spine: face the aim, lean, and pitch into a dash or a crouched run.
	var chest := _facing()
	var want := aim3.rotated(Vector3.UP, -BLADE)
	# The legs go where you go; past a point the arms make up the rest of the turn.
	var twist := clampf(chest.signed_angle_to(want, Vector3.UP), -1.6, 1.6)
	var lean: float = player.tilt * float(player.T.v.lean_tilt) * 1.3
	var run := Vector3(player.vel.x, 0, player.vel.y)
	var pitch_axis := Vector3.UP.cross(turn * run.normalized()).normalized() if run.length() > 0.5 else Vector3.RIGHT
	var pitch: float = lunge * 0.6 + drop * 0.8
	var kick: float = player.gun_kick * float(player.T.v.gun_kick) * (0.14 if player.gun == 1 else 0.04)
	for name in ["spine.001", "spine.002", "spine.003"]:
		var pose := skel.get_bone_global_pose(bones[name])
		var spin := Basis(Vector3.UP, twist / 3.0)
		spin = Basis(aim3, lean / 3.0) * spin
		spin = Basis(pitch_axis, pitch / 3.0) * spin
		spin = Basis(right3, kick / 3.0) * spin
		pose.basis = spin * pose.basis
		skel.set_bone_global_pose(bones[name], pose)

	# Head: eyes down the sights, whatever the spine is doing.
	var head := skel.get_bone_global_pose(bones["head"])
	var rest := skel.get_bone_global_rest(bones["head"]).basis
	var look := Basis.looking_at(-aim3) * rest
	head.basis = head.basis.orthonormalized().slerp((Basis(aim3, lean * 0.5) * look).orthonormalized(), 0.85)
	skel.set_bone_global_pose(bones["head"], head)

	# Hands on the gun.
	var gun: Node3D = player.gun_nodes[player.gun]
	var held := to_skel * gun.global_transform
	var away := 0.0
	if player.reload_time > 0.0:
		# The left hand drops to the belt and comes back with a magazine.
		away = sin(clampf(player.reload_time / player.reload_length(), 0.0, 1.0) * PI)
	for i in 2:
		var s: String = [".L", ".R"][i]
		var grip: Array = grips[player.gun][i]
		if i == 1 and player.club_blend > 0.3 and player.game.club.busy() and player.game.club.p.size():
			_hold_club(to_skel, aim3, right3)
			continue
		var finger: Vector3 = (held.basis * grip[1]).normalized()
		var palm: Vector3 = (held.basis * grip[2]).normalized()
		palm = (palm - finger * palm.dot(finger)).normalized()
		# In the hand bone, Y runs along the fingers and X is the palm (mirrored on the right).
		var x: Vector3 = palm if i == 0 else -palm
		var hand := Basis(x, finger, x.cross(finger))
		# The wrist sits behind the palm.
		var at: Vector3 = held * grip[0] - finger * 0.09 - palm * 0.025
		if i == 0 and away > 0.0:
			at = at.lerp(skel.get_bone_global_pose(bones["hips"]).origin - right3 * 0.16 + aim3 * 0.2, away * 0.85)
		var pole := Vector3.DOWN + right3 * (0.7 if i == 1 else -0.35) - aim3 * (0.3 if i == 1 else 0.0)
		_reach("upper_arm" + s, "forearm" + s, "hand" + s, at, pole, hand)
	for bone in fingers:
		skel.set_bone_pose_rotation(bone, fingers[bone])

# The right hand grips the folded cable like a sword.
func _hold_club(to_skel: Transform3D, aim3: Vector3, right3: Vector3) -> void:
	var club: Node3D = player.game.club
	var up: Vector3 = (to_skel.basis.orthonormalized() * club.pointing()).normalized()
	var finger := aim3 - up * aim3.dot(up)
	if finger.length() < 0.25:
		finger = Vector3.DOWN - up * Vector3.DOWN.dot(up)
	finger = finger.normalized()
	var palm := up.cross(finger)
	_reach("upper_arm.R", "forearm.R", "hand.R", to_skel * club.hand - finger * 0.09, Vector3.DOWN + right3 * 0.7, Basis(-palm, finger, (-palm).cross(finger)))

# Which way the chest points, from the line between the shoulders.
func _facing() -> Vector3:
	var across := skel.get_bone_global_pose(bones["upper_arm.L"]).origin - skel.get_bone_global_pose(bones["upper_arm.R"]).origin
	across.y = 0.0
	return across.cross(Vector3.UP).normalized()

# Bend two bones so the third lands on the target, with the joint toward pole.
func _reach(upper: String, lower: String, tip: String, target: Vector3, pole: Vector3, tip_basis: Basis) -> void:
	var a := skel.get_bone_global_pose(bones[upper])
	var b := skel.get_bone_global_pose(bones[lower])
	var c := skel.get_bone_global_pose(bones[tip])
	var l1 := a.origin.distance_to(b.origin)
	var l2 := b.origin.distance_to(c.origin)
	var to := target - a.origin
	var d := clampf(to.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.995)
	to = to.normalized()
	var bend := (pole - to * pole.dot(to)).normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var joint := a.origin + to * along + bend * sqrt(maxf(0.0, l1 * l1 - along * along))
	var end := a.origin + to * d
	a.basis = Basis(Quaternion((b.origin - a.origin).normalized(), (joint - a.origin).normalized())) * a.basis
	skel.set_bone_global_pose(bones[upper], a)
	b = skel.get_bone_global_pose(bones[lower])
	c = skel.get_bone_global_pose(bones[tip])
	b.basis = Basis(Quaternion((c.origin - b.origin).normalized(), (end - b.origin).normalized())) * b.basis
	skel.set_bone_global_pose(bones[lower], b)
	c = skel.get_bone_global_pose(bones[tip])
	c.basis = tip_basis
	skel.set_bone_global_pose(bones[tip], c)
