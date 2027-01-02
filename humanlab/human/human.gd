class_name Human
extends Node3D
## A human enemy that comes apart.
##
##   var h := Human.make("raider")      # raider, gunner or brute
##   add_child(h)
##   h.play("Pistol_Idle_Loop")         # any animation of the Universal Animation Library
##   h.hit(point, direction)            # blood soaks out where it was hit
##   h.sever("elbow_L", push)           # waist, neck, shoulder_L/R, elbow_L/R, thigh_L/R, knee_L/R
##   h.burst_head(push)
##   h.die(push)
##   h.nearest_cut(point)               # which cut a hit at this point should open
##
## It faces +Z. Severed pieces are added beside it as rigid bodies (group "gore").
## Blood spray and floor splats are left to the effects code: connect `bled`.

signal bled(at: Vector3, direction: Vector3, amount: float)
signal died

const DIR := "res://human/"
const TREE := {  # segment: the segments hanging from it
	"pelvis": ["torso", "thigh_L", "thigh_R"], "torso": ["head", "upperarm_L", "upperarm_R"],
	"head": [], "upperarm_L": ["forearm_L"], "upperarm_R": ["forearm_R"], "forearm_L": [], "forearm_R": [],
	"thigh_L": ["shin_L"], "thigh_R": ["shin_R"], "shin_L": [], "shin_R": []}

static var _anims := {}

var model: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var info: Dictionary
var material: ShaderMaterial
var parts := {}           # name: MeshInstance3D
var gone := {}            # segments no longer on the body
var cut := {}             # cuts already opened
var dead := false
var head_burst := false
var _wounds := PackedVector4Array()
var _wound_at := 0
var _flash := 0.0
var _spurts: Array = []   # [bone, local point, local direction, seconds left]
var _tick := 0.0


## lite: the lighter model, for the web and for crowds.
static func make(who: String, lite := false) -> Human:
	var h := Human.new()
	h._build(who + "_lite" if lite else who)
	return h


func _build(who: String) -> void:
	model = (load(DIR + who + ".glb") as PackedScene).instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	material = ShaderMaterial.new()
	material.shader = load(DIR + "human.gdshader")
	_wounds.resize(16)
	material.set_shader_parameter("wounds", _wounds)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		parts[String(m.name)] = m
		m.material_override = material
		m.visible = m.name.begins_with("seg_") or m.name == &"gun"
	info = _read_extras(who)
	player = AnimationPlayer.new()
	model.add_child(player)
	player.root_node = player.get_path_to(model)
	player.add_animation_library("", _library(who))


func _read_extras(who: String) -> Dictionary:
	var f := FileAccess.open(DIR + who + ".json", FileAccess.READ)
	return JSON.parse_string(f.get_as_text())


## The library's animations, pointed at this skeleton: rotations as they are, hips height scaled,
## every other bone keeps this body's own proportions.
func _library(who: String) -> AnimationLibrary:
	if _anims.has(who):
		return _anims[who]
	var source: Node = (load(DIR + "anims.glb") as PackedScene).instantiate()
	var from: AnimationPlayer = source.find_children("*", "AnimationPlayer", true, false)[0]
	var path := String(model.get_path_to(skeleton))
	var scale_hips: float = info.hips / info.ual_hips
	var out := AnimationLibrary.new()
	for n in from.get_animation_list():
		var a: Animation = from.get_animation(n).duplicate(true)
		for t in range(a.get_track_count() - 1, -1, -1):
			var bone := a.track_get_path(t).get_concatenated_subnames()
			var type := a.track_get_type(t)
			var hips := bone.contains("hips")
			if skeleton.find_bone(bone) < 0 or type == Animation.TYPE_SCALE_3D or (type == Animation.TYPE_POSITION_3D and not hips):
				a.remove_track(t)
				continue
			a.track_set_path(t, NodePath(path + ":" + bone))
			if type == Animation.TYPE_POSITION_3D:
				for k in a.track_get_key_count(t):
					a.track_set_key_value(t, k, a.track_get_key_value(t, k) * scale_hips)
		if String(n).ends_with("_Loop") or String(n).ends_with("Idle"):
			a.loop_mode = Animation.LOOP_LINEAR
		out.add_animation(String(n).trim_suffix("_Loop"), a)
	source.free()
	_anims[who] = out
	return out


func play(anim: String, blend := 0.15, speed := 1.0) -> void:
	anim = anim.trim_suffix("_Loop")
	if player.has_animation(anim):
		player.play(anim, blend, speed)


func bone(contains: String) -> int:
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).contains(contains):
			return i
	return -1


func _bone_for_cut(c: String) -> int:
	var side := "_L" if c.ends_with("_L") else "_R"
	var names := {"waist": "spine", "neck": "neck", "shoulder": "upper_arm", "elbow": "forearm", "thigh": "thigh", "knee": "shin"}
	var want: String = names[c.get_slice("_", 0)]
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		if n.contains(want) and (c in ["waist", "neck"] or n.replace(".", "_").ends_with(side)):
			return i
	return 0


## Where a rest-pose point of the body is now, in the world.
func posed(rest_point: Vector3, b: int) -> Vector3:
	var now := skeleton.get_bone_global_pose(b) * skeleton.get_bone_global_rest(b).affine_inverse()
	return skeleton.global_transform * (now * rest_point)


func nearest_cut(point: Vector3) -> String:
	var best := ""
	var far := INF
	for c: String in info.cuts:
		if cut.has(c) or gone.has(info.cuts[c].far):
			continue
		var d := posed(_v(info.cuts[c].at), _bone_for_cut(c)).distance_to(point)
		if d < far:
			far = d
			best = c
	return best


func hit(point: Vector3, direction := Vector3.ZERO, size := 0.075) -> void:
	var local := skeleton.global_transform.affine_inverse() * point
	var b := 0
	var far := INF
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		if n.contains("f_") or n.contains("thumb") or n == "root":
			continue
		var d := skeleton.get_bone_global_pose(i).origin.distance_to(local)
		if d < far:
			far = d
			b = i
	var rest_point := skeleton.get_bone_global_rest(b) * (skeleton.get_bone_global_pose(b).affine_inverse() * local)
	_wound(rest_point, size)
	_flash = 1.0
	bled.emit(point, direction, 1.0)


func _wound(rest_point: Vector3, size: float) -> void:
	_wounds[_wound_at] = Vector4(rest_point.x, rest_point.y, rest_point.z, size)
	_wound_at = (_wound_at + 1) % _wounds.size()
	material.set_shader_parameter("wounds", _wounds)


func sever(c: String, push := Vector3.ZERO) -> RigidBody3D:
	if not info.cuts.has(c) or cut.has(c):
		return null
	var far: String = info.cuts[c].far
	if gone.has(far):
		return null
	var meshes: Array[MeshInstance3D] = []
	var going := _collect(far)
	for s: String in going:
		if s == "head" and head_burst:
			meshes.append(parts["gib_jaw"])
		else:
			meshes.append(parts.get("seg_" + s))
		# wounds already opened further out travel with the piece
		for other: String in info.cuts:
			if cut.has(other) and info.cuts[other].near == s:
				meshes.append(parts["cap_%s_a" % other])
	meshes.append(parts["cap_%s_b" % c])
	if ("forearm_R" in going) and parts["gun"].visible:
		drop_gun(push * 0.5)
	var piece := _piece(meshes, push, c)
	for s: String in going:
		gone[s] = true
		_hide("seg_" + s)
		if s == "head":
			_hide("gib_jaw")
		for other: String in info.cuts:
			if info.cuts[other].near == s:
				_hide("cap_%s_a" % other)
	cut[c] = true
	parts["cap_%s_a" % c].visible = not gone.has(info.cuts[c].near)
	var at := _v(info.cuts[c].at)
	var out := _v(info.cuts[c].out)
	_wound(at, 0.2 if c != "waist" else 0.3)
	var b := _bone_for_cut(c)
	# the bone before the cut carries the stump
	var stump := skeleton.get_bone_parent(b) if c.begins_with("elbow") or c.begins_with("knee") else b
	var to_bone := skeleton.get_bone_global_rest(stump).affine_inverse()
	_spurts.append([stump, to_bone * at, to_bone.basis * out, 3.5])
	var world := posed(at, stump)
	bled.emit(world, (push.normalized() + Vector3.UP * 0.4).normalized(), 4.0)
	if c in ["neck", "waist"] or c.begins_with("thigh") or c.begins_with("knee"):
		die(push * 0.4)
	return piece


func burst_head(push := Vector3.ZERO) -> void:
	if head_burst or gone.has("head"):
		return
	head_burst = true
	var b := bone("head")
	var at := posed(Vector3(0, info.height - 0.1, 0.02), b)
	for n in ["gib_left", "gib_right", "gib_back"]:
		var side := Vector3(1 if n == "gib_left" else (-1 if n == "gib_right" else 0), 1.2, -1.0 if n == "gib_back" else 0.2)
		var list: Array[MeshInstance3D] = [parts[n]]
		_piece(list, push * 0.5 + global_basis * side * 1.6, n)
	_hide("seg_head")
	parts["gib_jaw"].visible = true
	bled.emit(at, Vector3.UP, 8.0)
	_spurts.append([b, skeleton.get_bone_global_rest(b).affine_inverse() * Vector3(0, info.height - 0.13, 0.0), Vector3.UP, 2.0])
	die(push * 0.4)


func die(push := Vector3.ZERO) -> void:
	if dead:
		return
	dead = true
	play("Death01", 0.1)
	drop_gun(push)
	died.emit()


func drop_gun(push := Vector3.ZERO) -> void:
	if parts["gun"].visible:
		var list: Array[MeshInstance3D] = [parts["gun"]]
		_piece(list, push + Vector3.UP, "gun")
		_hide("gun")


func _collect(segment: String) -> Array:
	var out := []
	if not gone.has(segment):
		out.append(segment)
		for s: String in TREE[segment]:
			out.append_array(_collect(s))
	return out


func _hide(n: String) -> void:
	if parts.has(n):
		parts[n].visible = false


## Freezes these meshes in the pose they are in and turns them into one loose, tumbling piece.
func _piece(meshes: Array[MeshInstance3D], push: Vector3, label: String) -> RigidBody3D:
	var baked: Array = []
	var box := AABB()
	var first := true
	for m in meshes:
		if m == null:
			continue
		var mesh: ArrayMesh = m.bake_mesh_from_current_skeleton_pose()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		baked.append([mesh, m.transform])
		var b: AABB = m.transform * mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if baked.is_empty():
		return null
	var body := RigidBody3D.new()
	body.name = "gore_" + label
	body.add_to_group("gore")
	body.collision_layer = 0
	body.collision_mask = 1
	var centre := box.get_center()
	for pair in baked:
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0]
		mi.transform = pair[1]
		mi.position -= centre
		mi.material_override = material
		body.add_child(mi)
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = (box.size * 0.75).max(Vector3.ONE * 0.06)
	shape.shape = s
	body.add_child(shape)
	body.mass = 3.0
	var where := skeleton.global_transform * Transform3D(Basis.IDENTITY, centre)
	get_parent().add_child(body)
	body.global_transform = where
	body.linear_velocity = push + Vector3(randf_range(-0.3, 0.3), randf_range(0.6, 1.4), randf_range(-0.3, 0.3))
	body.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	return body


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 8.0)
		material.set_shader_parameter("flash", _flash)
	_tick -= delta
	if _spurts.is_empty() or _tick > 0.0:
		return
	_tick = 0.06
	for s in _spurts:
		s[3] -= 0.06
		var now := skeleton.global_transform * skeleton.get_bone_global_pose(s[0])
		var beat := maxf(0.0, sin(s[3] * 9.0))  # it pumps
		bled.emit(now * (s[1] as Vector3), (now.basis * (s[2] as Vector3)).normalized(), beat * clampf(s[3], 0.0, 1.0))
	_spurts = _spurts.filter(func(s): return s[3] > 0.0)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
