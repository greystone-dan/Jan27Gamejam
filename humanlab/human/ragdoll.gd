extends RefCounted
## A limp body: physical bones built for one Human, so it falls, flies and folds against walls.

# bone, the bone it points to, radius, mass, swing and twist limits in degrees
const PARTS := [["hips", "spine.002", 0.13, 14.0, 0.0, 0.0], ["spine.002", "neck", 0.14, 18.0, 35.0, 25.0],
	["head", "", 0.1, 5.0, 40.0, 30.0],
	["upper_arm.L", "forearm.L", 0.055, 3.0, 85.0, 40.0], ["forearm.L", "hand.L", 0.045, 2.0, 75.0, 20.0],
	["upper_arm.R", "forearm.R", 0.055, 3.0, 85.0, 40.0], ["forearm.R", "hand.R", 0.045, 2.0, 75.0, 20.0],
	["thigh.L", "shin.L", 0.085, 9.0, 60.0, 20.0], ["shin.L", "foot.L", 0.065, 5.0, 65.0, 10.0],
	["thigh.R", "shin.R", 0.085, 9.0, 60.0, 20.0], ["shin.R", "foot.R", 0.065, 5.0, 65.0, 10.0]]

var simulator: PhysicalBoneSimulator3D
var bones := {}   # name: PhysicalBone3D
var by_bone := {}   # skeleton bone index: PhysicalBone3D


func start(h, velocity: Vector3) -> void:
	var sk: Skeleton3D = h.skeleton
	simulator = PhysicalBoneSimulator3D.new()
	sk.add_child(simulator)
	for p in PARTS:
		var i: int = h._named(p[0])
		var pose := sk.get_bone_global_pose(i)
		var end := pose.origin + pose.basis.y.normalized() * 0.18
		if p[1] != "":
			end = sk.get_bone_global_pose(h._named(p[1])).origin
		var along: Vector3 = pose.basis.orthonormalized().inverse() * (end - pose.origin)
		var length := maxf(along.length(), 0.08)
		var y := along.normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		var body := PhysicalBone3D.new()
		body.bone_name = sk.get_bone_name(i)
		body.collision_layer = 0
		body.collision_mask = 1
		body.mass = p[3]
		body.friction = 0.8
		body.bounce = 0.05
		body.linear_damp = 0.1
		body.angular_damp = 2.5
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = p[2]
		capsule.height = maxf(length + p[2], p[2] * 2.0)
		shape.shape = capsule
		body.add_child(shape)
		body.body_offset = Transform3D(Basis(x, y, x.cross(y)), along * 0.5)
		if p[4] > 0.0:
			body.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			# the joint sits at the bone's head, its twist axis along the bone
			body.joint_offset = Transform3D(Basis(Vector3.UP, -Vector3.RIGHT, Vector3.BACK), Vector3(0, -length * 0.5, 0))
		simulator.add_child(body)
		if p[4] > 0.0:
			body.set("joint_constraints/swing_span", p[4])
			body.set("joint_constraints/twist_span", p[5])
		bones[p[0]] = body
		by_bone[i] = body
	trim(h)
	simulator.physical_bones_start_simulation()
	for n: String in bones:
		bones[n].linear_velocity = velocity + Vector3(randf_range(-0.4, 0.4), randf_range(-0.3, 0.6), randf_range(-0.4, 0.4))


## Bones of parts that have been cut away no longer touch anything or weigh anything.
func trim(h) -> void:
	for p in PARTS:
		var body: PhysicalBone3D = bones.get(p[0])
		if body == null:
			continue
		var sk: Skeleton3D = h.skeleton
		var mid := sk.get_bone_global_rest(h._named(p[0])).origin
		if p[1] != "":
			mid = mid.lerp(sk.get_bone_global_rest(h._named(p[1])).origin, 0.6)
		else:
			mid += Vector3.UP * 0.08
		if not h._math.kept(h.cuts, mid) or (p[0] == "head" and h.head_burst):
			body.collision_mask = 0
			body.gravity_scale = 0.0
			body.mass = 0.05


## The physical bone nearest a world point.
func nearest(at: Vector3) -> PhysicalBone3D:
	var best: PhysicalBone3D = null
	for b: PhysicalBone3D in bones.values():
		if b.collision_mask and (best == null or b.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = b
	return best
