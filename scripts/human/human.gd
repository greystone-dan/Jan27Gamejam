class_name Human
extends Node3D
## A human enemy that comes apart, and can be sliced anywhere.
##
##   var h := Human.make("raider")      # raider, gunner or brute
##   add_child(h)
##   h.play("Pistol_Idle_Loop")         # any animation of the Universal Animation Library
##   h.sweep(was, now)                  # every frame of a melee swing: the blade's points last frame and
##                                      # this one (the club's loop). Slices what it passes through.
##   h.slice(point, normal, push, true) # one cut along any plane (true: by the electric blade)
##   h.sever("elbow_L", push)           # torn off at a set place: waist, neck, shoulder_L/R, elbow_L/R,
##                                      # thigh_L/R, knee_L/R
##   h.burst_head(push)
##   h.hit(point, direction)            # blood soaks out where it was hit
##   h.impact(point, velocity, power)   # a heavy blow: power 1 sends the body flying limp,
##                                      # 2 also breaks something open, 3 tears it in half
##   h.ragdoll(velocity)                # goes limp and is thrown
##   h.die(push)
##   h.nearest_cut(point)               # which set cut a shot at this point should open
##
## It faces +Z. Severed parts are added beside it as limp bodies of their own (group "gore").
## Blood spray, floor and wall splats are left to the effects code: connect `bled`, `splattered` (and
## `sliced`). Walls and floors are whatever is on physics layer 1.

signal bled(at: Vector3, direction: Vector3, amount: float)
signal sliced(at: Vector3, direction: Vector3, burnt: bool)
signal died
signal splattered(at: Vector3, normal: Vector3, speed: float)   # something hit a wall or the floor hard
signal burst(at: Vector3, direction: Vector3, count: int, speed: float)   # meat and bone thrown off

const DIR := "res://assets/humans/"
const Cuts := preload("res://scripts/human/cuts.gd")
const Ragdoll := preload("res://scripts/human/ragdoll.gd")
const Guts := preload("res://scripts/human/guts.gd")
const MOST_CUTS := 8
## What a blade can meet: a bone from its joint to the next one, how thick, and which part it is.
const CAPSULES := [["head", "", 0.11, Cuts.HEAD], ["neck", "head", 0.07, Cuts.HEAD],
	["hips", "spine.002", 0.17, Cuts.TRUNK], ["spine.002", "neck", 0.18, Cuts.TRUNK],
	["upper_arm.L", "forearm.L", 0.065, Cuts.ARM_L], ["forearm.L", "hand.L", 0.05, Cuts.ARM_L],
	["upper_arm.R", "forearm.R", 0.065, Cuts.ARM_R], ["forearm.R", "hand.R", 0.05, Cuts.ARM_R],
	["thigh.L", "shin.L", 0.095, Cuts.LEG_L], ["shin.L", "foot.L", 0.07, Cuts.LEG_L],
	["thigh.R", "shin.R", 0.095, Cuts.LEG_R], ["shin.R", "foot.R", 0.07, Cuts.LEG_R]]

static var _kept := {}    # who: the loaded model, held so that the next one of a kind comes at once
static var _anims := {}
static var _cores := {}   # who: the bare body, ready for slicing

var model: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var info: Dictionary
var material: ShaderMaterial
var parts := {}           # name: MeshInstance3D
var cuts: Array = []      # the cuts made in what is still standing
var dead := false
var head_burst := false
var who_ := ""
var _math := Cuts.new()
var _caps: Array = []     # [MeshInstance3D, ShaderMaterial, its cut]
var _heat: Array = []     # seconds of glow left, per cut
var _wounds := PackedVector4Array()
var _wound_at := 0
var _flash := 0.0
var _holes := PackedVector4Array()   # pieces blown out: rest position, radius
var _owed: Array = []    # a wound still to be built: [cut, outlines, its number, the other half]
var _spurts: Array = []   # [bone, local point, local direction, seconds left]
var _tick := 0.0
var _blade_rest := 0.0
var limp: Ragdoll
var _last_piece: Human
var _near_cut := PackedInt32Array()   # vertices beside the cut being made
var _flying: Array = []   # [body, velocity last step, rest before it can splat again]


## lite: the lighter model, for the web and for crowds.
static func make(who: String, lite := false) -> Human:
	var h := Human.new()
	h._build(who + "_lite" if lite else who)
	return h


func _build(who: String) -> void:
	who_ = who
	if not _kept.has(who):
		_kept[who] = load(DIR + who + ".glb")
	model = _kept[who].instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	info = _read_extras(who)
	_math.setup(info)
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/human.gdshader")
	_wounds.resize(16)
	_holes.resize(3)
	material.set_shader_parameter("wounds", _wounds)
	material.set_shader_parameter("limits", _math.limits())
	material.set_shader_parameter("arm_at", _math.arm)
	material.set_shader_parameter("leg_at", _math.leg)
	material.set_shader_parameter("neck_at", _math.neck)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		parts[String(m.name)] = m
		m.material_override = material
		m.visible = m.name.begins_with("seg_") or m.name == &"gun"
	_read_core()
	player = AnimationPlayer.new()
	model.add_child(player)
	player.root_node = player.get_path_to(model)
	player.add_animation_library("", _library(who))


## The bare body's triangles, and a thinned set of points for every drawn part, shared by all of a kind.
func _read_core() -> void:
	if _cores.has(who_):
		return
	var arrays: Array = (parts.core as MeshInstance3D).mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tri := PackedByteArray()
	tri.resize(index.size() / 3)
	for t in tri.size():
		tri[t] = _math.region((v[index[t * 3]] + v[index[t * 3 + 1]] + v[index[t * 3 + 2]]) / 3.0)
	var samples := {}
	for n: String in parts:
		if n.begins_with("seg_") or n.begins_with("gib_"):
			var all: PackedVector3Array = (parts[n] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var some := PackedVector3Array()
			for i in range(0, all.size(), 29):
				some.append(all[i])
			samples[n] = some
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	_cores[who_] = {"v": v, "i": index, "tri": tri, "b": bones, "w": weights,
		"per": bones.size() / v.size(), "samples": samples}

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
	var now := _pose(b) * skeleton.get_bone_global_rest(b).affine_inverse()
	return skeleton.global_transform * (now * rest_point)


func _pose(b: int) -> Transform3D:
	return skeleton.get_bone_global_pose(b)


## The matrix that carries a rest-pose point with bone b, in the skeleton's space.
func _carry(b: int) -> Transform3D:
	return _pose(b) * skeleton.get_bone_global_rest(b).affine_inverse()


func _named(n: String) -> int:
	var i := skeleton.find_bone("DEF-" + n)
	return i if i >= 0 else skeleton.find_bone("DEF-" + n.replace(".", "_"))


func _set_cut(c: String) -> Dictionary:
	var at := _v(info.cuts[c].at)
	var out := _v(info.cuts[c].out).normalized()
	var scope: int = Cuts.TRUNK if c == "waist" else (Cuts.HEAD if c == "neck" else _math.region(at))
	return {"n": out, "d": out.dot(at), "scope": scope, "far": 1, "burnt": false, "at": at}


## True if the set cut c still has something to take off.
func _left(c: String) -> bool:
	var s := _set_cut(c)
	return _math.kept(cuts, s.at - s.n * 0.05) and _math.kept(cuts, s.at + s.n * 0.06)


func nearest_cut(point: Vector3) -> String:
	var best := ""
	var far := INF
	for c: String in info.cuts:
		if not _left(c):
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
		var d := _pose(i).origin.distance_to(local)
		if d < far:
			far = d
			b = i
	_wound(_carry(b).affine_inverse() * local, size)
	_flash = 0.4
	bled.emit(point, direction, 1.0)


func _wound(rest_point: Vector3, size: float) -> void:
	_wounds[_wound_at] = Vector4(rest_point.x, rest_point.y, rest_point.z, size)
	_wound_at = (_wound_at + 1) % _wounds.size()
	for m: ShaderMaterial in [material] + _caps.map(func(c): return c[1]):
		m.set_shader_parameter("wounds", _wounds)


## Call every frame of a swing with the blade's points (world space) last frame and now. Returns true
## on the frame it cuts. One swing cuts each body once, through at most two parts of it.
func sweep(was: PackedVector3Array, now: PackedVector3Array, push_scale := 1.0) -> bool:
	if _blade_rest > 0.0 or was.size() != now.size() or now.size() < 3:
		return false
	var to := skeleton.global_transform
	var found := {}   # scope: [score, world point, bone, axis, motion]
	for cap in CAPSULES:
		var a := _named(cap[0])
		var from: Vector3 = to * _pose(a).origin
		var tip: Vector3 = from + Vector3.UP * 0.12
		if cap[1] != "":
			tip = to * _pose(_named(cap[1])).origin
		for i in range(1, now.size()):
			var motion := now[i] - was[i]
			if motion.length() < 0.02:
				continue
			for seg in [[was[i], now[i]], [now[i - 1], now[i]]]:
				var near := Geometry3D.get_closest_points_between_segments(seg[0], seg[1], from, tip)
				var score: float = near[0].distance_to(near[1]) / cap[2]
				if score < 1.0 and (not found.has(cap[3]) or score < found[cap[3]][0]):
					found[cap[3]] = [score, near[1], a, (tip - from).normalized(), motion, from, tip]
	if found.is_empty():
		return false
	var blade := (now[now.size() / 2] - now[0]).normalized()
	var order := found.keys()
	# the trunk and head first: arms held out front must not use up the blow
	order.sort_custom(func(x, y):
		var a: bool = x == Cuts.TRUNK or x == Cuts.HEAD
		var b: bool = y == Cuts.TRUNK or y == Cuts.HEAD
		return a if a != b else found[x][0] < found[y][0])
	var done := 0
	for scope: int in order:
		var f: Array = found[scope]
		var motion: Vector3 = f[4]
		var normal := blade.cross(motion.normalized())
		if normal.length() < 0.2:
			normal = Vector3.UP
		normal = normal.normalized()
		var point: Vector3 = f[1]
		if scope != Cuts.TRUNK:
			# across a limb, never far along it, and clear of the joints
			var axis: Vector3 = f[3]
			if absf(normal.dot(axis)) < 0.7:
				normal = (normal + axis * (0.9 if normal.dot(axis) >= 0.0 else -0.9)).normalized()
			var seg: Vector3 = f[6] - f[5]
			point = f[5] + seg * clampf((point - (f[5] as Vector3)).dot(seg) / seg.length_squared(), 0.22, 0.78)
		if _slice(point, normal, motion.normalized() * 2.2 * push_scale, true, scope, f[2]):
			done += 1
			if done >= 2:
				break
	if done:
		_blade_rest = 0.3
	return done > 0


## One cut along the world plane through `point` with this normal.
func slice(point: Vector3, normal: Vector3, push := Vector3.ZERO, burnt := false) -> bool:
	var local := skeleton.global_transform.affine_inverse() * point
	var best := -1
	var scope := Cuts.TRUNK
	var far := INF
	for cap in CAPSULES:
		var a := _named(cap[0])
		var from := _pose(a).origin
		var tip := from + Vector3.UP * 0.12
		if cap[1] != "":
			tip = _pose(_named(cap[1])).origin
		var d: float = Geometry3D.get_closest_point_to_segment(local, from, tip).distance_to(local) / cap[2]
		if d < far:
			far = d
			best = a
			scope = cap[3]
	return _slice(point, normal, push, burnt, scope, best)


func _slice(point: Vector3, normal: Vector3, push: Vector3, burnt: bool, scope: int, b: int) -> bool:
	var back := (skeleton.global_transform * _carry(b)).affine_inverse()
	var at: Vector3 = back * point
	var n := (back.basis * normal).normalized()
	var c := {"n": n, "d": n.dot(at), "scope": scope, "far": 1, "burnt": burnt, "at": at}
	# the far side is the one that comes away from the body
	var anchor: Vector3 = _math.attach(scope) if scope != Cuts.TRUNK else Vector3(0, info.hips, 0)
	if n.dot(anchor) - c.d > 0.0:
		c.n = -n
		c.d = -c.d
	return _apply(c, push) != null


func sever(c: String, push := Vector3.ZERO) -> Human:
	if not info.cuts.has(c) or not _left(c):
		return null
	return _apply(_set_cut(c), push)


## Takes off what lies beyond cut c: the body keeps the near side, a loose piece gets the far one.
func _apply(c: Dictionary, push: Vector3) -> Human:
	if cuts.size() >= MOST_CUTS:
		return null
	var core: Dictionary = _cores[who_]
	var loops := _math.outlines(c, core.v, core.i, core.tri, cuts)
	if loops.size() > 3:  # a cut through the head crosses eyes, mouth and teeth too
		loops.sort_custom(func(x, y): return x.size() > y.size())
		loops.resize(3)
	_build_wound()  # one cut at a time
	var far := c.duplicate()
	var near := c.duplicate()
	near.far = -1
	var theirs := cuts + [far]
	var index := cuts.size()
	if loops.is_empty() or not _any_left(theirs):
		return null
	_near_cut = PackedInt32Array()

	# what comes away is a second body, limp, with only the far side showing
	var piece := _split(theirs, index, push)

	cuts.append(near)
	_heat.append(1.6 if c.burnt else 0.0)
	# the raw ends are built a frame later, so the cut itself never stalls the game; until then the
	# shader's meat-painted insides cover for them
	_owed = [c, loops, index, piece, _near_cut]
	if not get_tree().process_frame.is_connected(_build_wound):  # two cuts in one frame
		get_tree().process_frame.connect(_build_wound, CONNECT_ONE_SHOT)
	_push_cuts(material, cuts, -1)
	for cap in _caps:
		_push_cuts(cap[1], cuts, cap[2])
		cap[0].visible = _cap_shows(cap[3], cuts)
	for name: String in _drawn():
		parts[name].visible = _shows(name, cuts)

	if parts.gun.visible and not _math.kept(cuts, Vector3(-(_math.arm.x + 0.52), _math.arm.y, _math.arm.z)):
		drop_gun(push * 0.5)
	if limp:
		limp.trim(self)
	_last_piece = piece
	_wound(c.at, 0.09 if c.burnt else 0.2)
	_flash = 0.25
	var mid := Vector3.ZERO
	for p: Vector3 in loops[0]:
		mid += p / loops[0].size()
	var bone_at := _near_bone(mid)
	var world := skeleton.global_transform * (_carry(bone_at) * mid)
	var out: Vector3 = (skeleton.global_transform.basis * (_carry(bone_at).basis * (c.n as Vector3))).normalized()
	sliced.emit(world, out, c.burnt)
	var thick: float = 1.0 if c.scope == Cuts.TRUNK else 0.4
	burst.emit(world, out + push.normalized() * 0.5, int((10 if c.burnt else 34) * thick), 2.0 if c.burnt else 3.5)
	bled.emit(world, (out + push.normalized() * 0.5 + Vector3.UP * 0.4).normalized(), 2.0 if c.burnt else 4.0)
	if c.scope == Cuts.TRUNK and mid.y < _math.leg.y + 0.45 and mid.y > _math.leg.y - 0.05 and piece:
		_spill(piece, mid)
	var to_bone := skeleton.get_bone_global_rest(bone_at).affine_inverse()
	_spurts.append([bone_at, to_bone * mid, to_bone.basis * (c.n as Vector3), 1.8 if c.burnt else 3.5])
	# arms can go; the head, a leg or the trunk cannot
	if c.scope != Cuts.ARM_L and c.scope != Cuts.ARM_R:
		die(push * 0.4)
	return piece


## The middle has been opened: what was inside joins the halves, then trails from them.
func _spill(piece: Human, mid: Vector3) -> void:
	var up := _math.kept(cuts, Vector3(0, _math.neck.y, _math.neck.z))  # did this body keep the chest?
	var top: Human = self if up else piece
	var bottom: Human = piece if up else self
	var guts := Guts.new()
	get_parent().add_child(guts)
	var inside := mid + Vector3(0, 0, 0.02)
	guts.spill([top, _named("spine.001"), inside + Vector3(0, 0.04, 0)], [bottom, _named("hips"), inside - Vector3(0, 0.05, 0)])


## A copy of this body as it is posed now, showing only what these cuts leave, and limp.
func _split(theirs: Array, index: int, push: Vector3) -> Human:
	var other := Human.new()
	other._build(who_)
	get_parent().add_child(other)
	other.add_to_group("gore")
	other.global_transform = global_transform
	for i in skeleton.get_bone_count():
		other.skeleton.set_bone_pose_position(i, skeleton.get_bone_pose_position(i))
		other.skeleton.set_bone_pose_rotation(i, skeleton.get_bone_pose_rotation(i))
	other.dead = true
	other.head_burst = head_burst
	other.cuts = theirs.duplicate()
	other._heat = _heat.duplicate()
	other._heat.resize(index)
	other._heat.append(1.6 if theirs[index].burnt else 0.0)
	other._wounds = _wounds.duplicate()
	other._wound_at = _wound_at
	other.material.set_shader_parameter("wounds", other._wounds)
	other.material.set_shader_parameter("fill", material.get_shader_parameter("fill"))
	other._push_cuts(other.material, other.cuts, -1)
	for n: String in other.parts:
		other.parts[n].visible = n != "gun" and n != "core" and parts[n].visible and _shows(n, theirs)
	other._holes = _holes.duplicate()
	other.material.set_shader_parameter("holes", other._holes)
	for old in _caps:
		if old[0].visible and _cap_shows(old[3], theirs):
			other._add_cap(old[3], old[2])
	other.bled.connect(func(at, dir, amount): bled.emit(at, dir, amount))
	other.splattered.connect(func(at, normal, speed): splattered.emit(at, normal, speed))
	other.burst.connect(func(at, dir, count, speed): burst.emit(at, dir, count, speed))
	other.limp = Ragdoll.new()
	other.limp.start(other, push + Vector3(randf_range(-0.3, 0.3), randf_range(0.8, 1.8), randf_range(-0.3, 0.3)))
	return other


## Blows a piece clean out of the body where it was struck: a ragged hole through clothes and skin,
## and a crater of torn meat and broken ribs behind it.
func blow_out(point: Vector3, radius := 0.11) -> bool:
	var slot := -1
	for i in _holes.size():
		if _holes[i].w <= 0.0:
			slot = i
			break
	if slot < 0:
		return false
	var core: Dictionary = _cores[who_]
	var v: PackedVector3Array = core.v
	var local := skeleton.global_transform.affine_inverse() * point
	var b := 0
	var far := INF
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		if n.contains("f_") or n.contains("thumb") or n == "root":
			continue
		var d := _pose(i).origin.distance_to(local)
		if d < far:
			far = d
			b = i
	var aim := _carry(b).affine_inverse() * local
	var middle := Vector3.ZERO
	far = INF
	for i in range(0, v.size(), 3):
		var d := v[i].distance_squared_to(aim)
		if d < far and _math.region(v[i]) == Cuts.TRUNK and _math.kept(cuts, v[i]):
			far = d
			middle = v[i]
	if far == INF or far > 0.09:
		return false
	var loops := _sphere_outline(middle, radius)
	if loops.is_empty():
		return false
	_holes[slot] = Vector4(middle.x, middle.y, middle.z, radius)
	for m: ShaderMaterial in [material] + _caps.map(func(c): return c[1]):
		m.set_shader_parameter("holes", _holes)
	var loop: PackedVector3Array = loops[0]
	var a := _math.crater(loop, middle, radius, slot * 31 + 7)
	a.cut = -1
	a.side = 0
	a.at = middle
	_bind(a, [loop])
	_add_cap(a, -1)
	var bone_at := _near_bone(middle)
	var out := (skeleton.global_transform.basis * (_carry(bone_at).basis * Vector3(0, 0, 1.0 if middle.z > 0.0 else -1.0))).normalized()
	var world := skeleton.global_transform * (_carry(bone_at) * middle)
	burst.emit(world, -out, 30, 4.0)
	burst.emit(world, out, 10, 2.0)
	bled.emit(world, -out, 5.0)
	var to_bone := skeleton.get_bone_global_rest(bone_at).affine_inverse()
	_spurts.append([bone_at, to_bone * middle, to_bone.basis * Vector3(0, 0, signf(middle.z)), 2.5])
	return true


## Where a ball at `middle` meets the body's surface, longest outline first.
func _sphere_outline(middle: Vector3, radius: float) -> Array:
	var core: Dictionary = _cores[who_]
	var v: PackedVector3Array = core.v
	var index: PackedInt32Array = core.i
	_near_cut = PackedInt32Array()
	for i in v.size():
		if absf(v[i].distance_to(middle) - radius) < 0.035:
			_near_cut.append(i)
	var points := {}
	var links := {}
	for t in core.tri.size():
		if core.tri[t] != Cuts.TRUNK:
			continue
		var ids := [index[t * 3], index[t * 3 + 1], index[t * 3 + 2]]
		var s := [v[ids[0]].distance_to(middle) - radius, v[ids[1]].distance_to(middle) - radius, v[ids[2]].distance_to(middle) - radius]
		if (s[0] > 0.0) == (s[1] > 0.0) and (s[1] > 0.0) == (s[2] > 0.0):
			continue
		var ends: Array[int] = []
		for k in 3:
			var j := (k + 1) % 3
			if (s[k] > 0.0) != (s[j] > 0.0):
				var key: int = mini(ids[k], ids[j]) * 100000 + maxi(ids[k], ids[j])
				if not points.has(key):
					points[key] = v[ids[k]].lerp(v[ids[j]], s[k] / (s[k] - s[j]))
					links[key] = []
				ends.append(key)
		if ends.size() == 2:
			links[ends[0]].append(ends[1])
			links[ends[1]].append(ends[0])
	var out := []
	var seen := {}
	for start: int in links:
		if seen.has(start):
			continue
		var loop := PackedVector3Array()
		var at := start
		while at >= 0:
			seen[at] = true
			loop.append(points[at])
			var next := -1
			for o: int in links[at]:
				if not seen.has(o):
					next = o
					break
			at = next
		if loop.size() >= 6:
			out.append(loop)
	out.sort_custom(func(x, y): return x.size() > y.size())
	return out


## The bone that carries this rest-pose point (a fair guess: the nearest joint on the trunk side).
func _near_bone(q: Vector3) -> int:
	var core: Dictionary = _cores[who_]
	var best := 0
	var far := INF
	var v: PackedVector3Array = core.v
	for i in range(0, v.size(), 3):
		var d := v[i].distance_squared_to(q)
		if d < far:
			far = d
			best = i
	return _skin_bone(best)


func _skin_bone(vertex: int) -> int:
	var core: Dictionary = _cores[who_]
	var per: int = core.per
	var most := 0
	for k in per:
		if core.w[vertex * per + k] > core.w[vertex * per + most]:
			most = k
	return _bind_bone(core.b[vertex * per + most])


func _bind_bone(bind: int) -> int:
	var skin: Skin = (parts.core as MeshInstance3D).skin
	var b := skin.get_bind_bone(bind)
	return b if b >= 0 else skeleton.find_bone(skin.get_bind_name(bind))


func _drawn() -> Array:
	var out := []
	for name: String in parts:
		if name.begins_with("seg_") and not (head_burst and name == "seg_head"):
			out.append(name)
	if head_burst:
		out.append("gib_jaw")
	return out


func _shows(name: String, list: Array) -> bool:
	for q: Vector3 in _cores[who_].samples[name]:
		if _math.kept(list, q):
			return true
	return false


func _cap_shows(arrays: Dictionary, list: Array) -> bool:
	if arrays.cut < 0:  # the inside of a hole goes wherever its middle goes
		return _math.kept(list, arrays.at)
	var v: PackedVector3Array = arrays.v
	var without := list.duplicate()
	if arrays.cut < without.size():
		without.remove_at(arrays.cut)
	for i in range(0, v.size(), 5):
		if _math.kept(without, v[i]):
			# it must also still be on its own side of the cut that made it
			var mine: Dictionary = list[arrays.cut]
			return mine.far == arrays.side
	return false


## Whether these cuts leave anything worth drawing.
func _any_left(list: Array) -> bool:
	var v: PackedVector3Array = _cores[who_].v
	var count := 0
	for i in range(0, v.size(), 23):
		if _math.kept(list, v[i]):
			count += 1
			if count > 2:
				return true
	return false


## Where the part that these cuts leave is now, as a box in the skeleton's space.
func _bounds(list: Array) -> AABB:
	var core: Dictionary = _cores[who_]
	var v: PackedVector3Array = core.v
	var carry := {}
	var box := AABB()
	var count := 0
	for i in range(0, v.size(), 3):
		if not _math.kept(list, v[i]):
			continue
		var b := _skin_bone(i)
		if not carry.has(b):
			carry[b] = _carry(b)
		var p: Vector3 = carry[b] * v[i]
		box = box.expand(p) if count else AABB(p, Vector3.ZERO)
		count += 1
	return box if count > 12 else AABB()


func _raw_ends(c: Dictionary, loops: Array, outward: Vector3, seed_value: int) -> Dictionary:
	var a := {"v": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "i": PackedInt32Array()}
	for k in loops.size():
		_math.raw_end(a, loops[k], c, outward, seed_value * 13 + k)
	a.cut = cuts.size() if outward.dot(c.n) < 0.0 else cuts.size() - 1
	a.side = 1 if outward.dot(c.n) < 0.0 else -1
	_bind(a, loops)
	return a


## Ties a wound to the skin round its edge, so that it moves with it.
func _bind(a: Dictionary, loops: Array) -> void:
	var core: Dictionary = _cores[who_]
	var per: int = core.per
	var at := PackedVector3Array()
	var from := PackedInt32Array()
	var v: PackedVector3Array = core.v
	for loop: PackedVector3Array in loops:
		for j in range(0, loop.size(), maxi(1, loop.size() / 10)):
			var best := 0
			var far := INF
			for i in _near_cut:
				var d := v[i].distance_squared_to(loop[j])
				if d < far:
					far = d
					best = i
			at.append(loop[j])
			from.append(best)
	var points: PackedVector3Array = a.v
	var skin_b: PackedInt32Array = core.b
	var skin_w: PackedFloat32Array = core.w
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(points.size() * per)
	weights.resize(points.size() * per)
	var slot := 0
	for i in points.size():
		var p := points[i]
		var best := 0
		var far := p.distance_squared_to(at[0])
		for r in range(1, at.size()):
			var d := p.distance_squared_to(at[r])
			if d < far:
				far = d
				best = r
		var start := from[best] * per
		for k in per:
			bones[slot] = skin_b[start + k]
			weights[slot] = skin_w[start + k]
			slot += 1
	a.b = bones
	a.w = weights
	a.n = _normals(a.v, a.i)


## The raw ends of the last cut: on what is left, and (its mirror image) on what came away.
func _build_wound() -> void:
	if _owed.is_empty():
		return
	var owed := _owed
	_owed = []
	var c: Dictionary = owed[0]
	var index: int = owed[2]
	_near_cut = owed[4]
	var stump := _raw_ends(c, owed[1], c.n, index + 1)
	_near_cut = PackedInt32Array()
	if stump.is_empty() or (stump.v as PackedVector3Array).is_empty():
		return
	stump.cut = index
	stump.side = -1
	_add_cap(stump, index)
	_caps.back()[0].visible = _cap_shows(stump, cuts)
	var piece: Variant = owed[3]
	if is_instance_valid(piece):
		var end := _mirrored(stump, c, index)
		end.side = 1
		piece._add_cap(end, index)


## The other face of the same wound: the raw end flipped across the cut, so it is only worked out once.
func _mirrored(a: Dictionary, c: Dictionary, index: int) -> Dictionary:
	if a.is_empty() or a.v.is_empty():
		return {}
	var out := a.duplicate()
	var n: Vector3 = c.n
	var d: float = c.d
	var v: PackedVector3Array = a.v.duplicate()
	var normals: PackedVector3Array = a.n.duplicate()
	var uv: PackedVector2Array = a.uv.duplicate()
	var uv2: PackedVector2Array = a.uv2.duplicate()
	var turned: PackedInt32Array = a.i.duplicate()
	for i in v.size():
		v[i] -= n * (2.0 * (n.dot(v[i]) - d))
		normals[i] -= n * (2.0 * n.dot(normals[i]))
		uv[i] = Vector2(v[i].x, v[i].y)
		uv2[i] = Vector2(v[i].z, uv2[i].y)
	for t in range(0, turned.size(), 3):
		var swap := turned[t + 1]
		turned[t + 1] = turned[t + 2]
		turned[t + 2] = swap
	out.v = v
	out.n = normals
	out.uv = uv
	out.uv2 = uv2
	out.i = turned
	out.cut = index
	out.side = -1
	return out


static func _normals(v: PackedVector3Array, index: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(v.size())
	for t in range(0, index.size(), 3):
		var face := (v[index[t + 2]] - v[index[t]]).cross(v[index[t + 1]] - v[index[t]])
		for k in 3:
			n[index[t + k]] += face
	for i in n.size():
		n[i] = n[i].normalized()
	return n


static func _mesh(a: Dictionary, v: PackedVector3Array, n: PackedVector3Array, skinned: bool) -> ArrayMesh:
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	s[Mesh.ARRAY_NORMAL] = n
	s[Mesh.ARRAY_COLOR] = a.c
	s[Mesh.ARRAY_TEX_UV] = a.uv
	s[Mesh.ARRAY_TEX_UV2] = a.uv2
	s[Mesh.ARRAY_INDEX] = a.i
	if skinned:
		s[Mesh.ARRAY_BONES] = a.b
		s[Mesh.ARRAY_WEIGHTS] = a.w
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	return m


## A raw end frozen in the present pose, for a loose piece.
func _posed_mesh(a: Dictionary) -> ArrayMesh:
	var skin: Skin = (parts.core as MeshInstance3D).skin
	var per: int = _cores[who_].per
	var carry := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in a.v.size():
		var p := Vector3.ZERO
		var q := Vector3.ZERO
		var total := 0.0
		for k in per:
			var w: float = a.w[i * per + k]
			if w <= 0.0:
				continue
			var bind: int = a.b[i * per + k]
			if not carry.has(bind):
				carry[bind] = _pose(_bind_bone(bind)) * skin.get_bind_pose(bind)
			p += (carry[bind] as Transform3D) * (a.v[i] as Vector3) * w
			q += (carry[bind] as Transform3D).basis * (a.n[i] as Vector3) * w
			total += w
		v.append(p / total)
		n.append(q.normalized())
	return _mesh(a, v, n, false)


func _add_cap(a: Dictionary, cut_index: int) -> void:
	var core: MeshInstance3D = parts.core
	var m := MeshInstance3D.new()
	m.mesh = _mesh(a, a.v, a.n, true)
	m.skin = core.skin
	m.transform = core.transform
	var mat := _material_for(cuts, cut_index)
	mat.set_shader_parameter("crater", a.cut < 0)
	m.material_override = mat
	core.get_parent().add_child(m)
	m.skeleton = m.get_path_to(skeleton)
	_caps.append([m, mat, cut_index, a])


func _material_for(list: Array, own: int) -> ShaderMaterial:
	var m: ShaderMaterial = material.duplicate()
	m.set_shader_parameter("wounds", _wounds)
	_push_cuts(m, list, own)
	return m


func _push_cuts(m: ShaderMaterial, list: Array, own: int) -> void:
	var planes := PackedVector4Array()
	var data := PackedVector4Array()
	planes.resize(MOST_CUTS)
	data.resize(MOST_CUTS)
	for i in list.size():
		var c: Dictionary = list[i]
		planes[i] = Vector4(c.n.x, c.n.y, c.n.z, c.d)
		data[i] = Vector4(c.scope, c.far, 1.0 if c.burnt else 0.0, clampf(_heat[i] / 1.6, 0.0, 1.0) if i < _heat.size() else float(c.burnt))
	m.set_shader_parameter("cut_plane", planes)
	m.set_shader_parameter("cut_data", data)
	m.set_shader_parameter("cuts", list.size())
	m.set_shader_parameter("own", own)


func _set_heat(m: ShaderMaterial, index: int, heat: float) -> void:
	var data: PackedVector4Array = m.get_shader_parameter("cut_data")
	data[index].w = heat
	m.set_shader_parameter("cut_data", data)


func burst_head(push := Vector3.ZERO) -> void:
	var skull := Vector3(0, info.height - 0.1, 0.02)
	if head_burst or not _math.kept(cuts, skull):
		return
	var b := bone("head")
	var at := posed(skull, b)
	var mat := _material_for(cuts, -1)
	for n in ["gib_left", "gib_right", "gib_back"]:
		if not _shows(n, cuts):
			continue
		var side := Vector3(1 if n == "gib_left" else (-1 if n == "gib_right" else 0), 1.2, -1.0 if n == "gib_back" else 0.2)
		var mesh: ArrayMesh = (parts[n] as MeshInstance3D).bake_mesh_from_current_skeleton_pose()
		if mesh == null:
			continue
		if mesh == null:
			return   # no renderer, as in a test
		_piece([[mesh, mat, parts[n].transform]], push * 0.5 + global_basis * side * 1.6,
			parts[n].transform * mesh.get_aabb())
	head_burst = true
	burst.emit(at, push.normalized() + Vector3.UP * 0.8, 26, 3.2)
	_hide("seg_head")
	parts.gib_jaw.visible = _shows("gib_jaw", cuts)
	bled.emit(at, Vector3.UP, 8.0)
	_spurts.append([b, skeleton.get_bone_global_rest(b).affine_inverse() * Vector3(0, info.height - 0.13, 0.0), Vector3.UP, 2.0])
	die(push * 0.4)


func die(push := Vector3.ZERO) -> void:
	if not dead:
		ragdoll(push)


## Goes limp and is thrown at this velocity (m/s, world). Dead from here on.
func ragdoll(velocity := Vector3.ZERO, struck := Vector3.INF) -> void:
	if limp:
		limp.shove(velocity, struck)
		return
	if not dead:
		dead = true
		drop_gun(velocity * 0.4)
		died.emit()
	player.pause()
	limp = Ragdoll.new()
	limp.start(self, velocity, struck)


## The limp body met something at speed.
func _landed(at: Vector3, normal: Vector3, speed: float) -> void:
	splattered.emit(at, normal, speed)
	if speed > 6.0:
		burst.emit(at + normal * 0.08, normal, int(speed), 2.0)
	bled.emit(at + normal * 0.05, normal, clampf(speed * 0.4, 0.6, 4.0))
	if speed > 5.0:
		hit(at, normal, 0.2)
		_flash = 0.0
		material.set_shader_parameter("flash", 0.0)


## Sliding down a wall: paint it.
func _smeared(at: Vector3, normal: Vector3) -> void:
	splattered.emit(at, normal, 3.2)


## A heavy blow at a world point: `velocity` is how hard and which way (a steel arm: 8 to 14 m/s).
## power 1 throws the body limp; 2 also breaks it open where it was struck; 3 tears it in half.
func impact(point: Vector3, velocity: Vector3, power := 1.0) -> void:
	var local := skeleton.global_transform.affine_inverse() * point
	var head := _pose(_named("head")).origin
	var high := local.distance_to(head + Vector3.UP * 0.08) < 0.22
	hit(point, velocity.normalized(), 0.16)
	burst.emit(point, velocity.normalized(), int(5.0 * power * power), 2.0 + power)
	bled.emit(point, velocity.normalized(), 3.0 + power)
	splattered.emit(point, -velocity.normalized(), 0.0)
	var flung := velocity * 0.75 + Vector3.UP * velocity.length() * 0.3
	if power >= 3.0 and not high:
		var waist := skeleton.global_transform * _carry(_named("spine.001")) * _v(info.cuts.waist.at)
		slice(waist, Vector3(randf_range(-0.25, 0.25), 1.0, randf_range(-0.2, 0.2)), Vector3.ZERO, false)
		_throw_pieces(flung * 1.15)
		ragdoll(flung * 0.35)
		return
	var holed := false
	if power >= 2.0 and not high:
		holed = blow_out(point, randf_range(0.095, 0.125))
	if power >= 2.0 and not (holed and randf() < 0.5):
		if high:
			burst_head(velocity * 0.35)
		else:
			# whichever limb was struck comes off
			var c := nearest_cut(point)
			if c != "" and c != "waist" and c != "neck":
				sever(c, velocity * 0.5)
	if limp:  # a cut has already dropped it: send it on its way
		limp.shove(flung, point)
	else:
		ragdoll(flung, point)


func _throw_pieces(velocity: Vector3) -> void:
	if _last_piece and is_instance_valid(_last_piece):
		_last_piece.limp.shove(velocity)


func _physics_process(delta: float) -> void:
	if limp:
		var still := limp.asleep()
		limp.step(self, delta)
		if not still:
			limp.apply(self)
		_squash()
	var space := get_world_3d().direct_space_state
	for f in _flying:
		if not is_instance_valid(f[0]):
			continue
		var body: Node3D = f[0]
		var was: Vector3 = f[1]
		var now: Vector3 = body.linear_velocity
		f[2] -= delta
		if f[2] <= 0.0 and was.length() > 3.0:
			var ahead := was.normalized()
			var ray := PhysicsRayQueryParameters3D.create(body.global_position, body.global_position + ahead * (0.35 + was.length() * delta * 2.0), 1)
			var found := space.intersect_ray(ray)
			if found:
				splattered.emit(found.position, found.normal, was.length())
				bled.emit(found.position + found.normal * 0.05, found.normal, clampf(was.length() * 0.35, 0.5, 4.0))
				f[2] = 0.35
		f[1] = now


## Presses the drawn body flat against the wall it hit.
func _squash() -> void:
	if limp.squash <= 0.0:
		return
	for m: ShaderMaterial in [material] + _caps.map(func(c): return c[1]):
		m.set_shader_parameter("squash_wall", Vector4(limp.squash_normal.x, limp.squash_normal.y, limp.squash_normal.z, limp.squash_offset))
		m.set_shader_parameter("squash_at", limp.squash_at)
		m.set_shader_parameter("squash", limp.squash)


func drop_gun(push := Vector3.ZERO) -> void:
	if parts.gun.visible:
		var mesh: ArrayMesh = (parts.gun as MeshInstance3D).bake_mesh_from_current_skeleton_pose()
		if mesh == null:
			return   # no renderer, as in a test
		_piece([[mesh, material.duplicate(), parts.gun.transform]], push + Vector3.UP, parts.gun.transform * mesh.get_aabb())
		_hide("gun")


func _hide(n: String) -> void:
	if parts.has(n):
		parts[n].visible = false


## A loose, tumbling piece from [mesh, material, transform] lists. box: where it is, in skeleton space.
func _piece(meshes: Array, push: Vector3, box: AABB) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.add_to_group("gore")
	body.collision_layer = 0
	body.collision_mask = 1
	var centre := box.get_center()
	for m in meshes:
		if m[0] == null or m[0].get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = m[0]
		mi.transform = m[2]
		mi.position -= centre
		mi.material_override = m[1]
		body.add_child(mi)
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = (box.size * 0.7).max(Vector3.ONE * 0.06)
	shape.shape = s
	body.add_child(shape)
	body.mass = 3.0
	body.continuous_cd = true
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
	_blade_rest -= delta
	var glowing := false
	for i in _heat.size():
		if _heat[i] > 0.0:
			_heat[i] = maxf(0.0, _heat[i] - delta)
			glowing = true
	if glowing:
		_push_cuts(material, cuts, -1)
		for cap in _caps:
			_push_cuts(cap[1], cuts, cap[2])
	_tick -= delta
	if _spurts.is_empty() or _tick > 0.0:
		return
	_tick = 0.06
	for s in _spurts:
		s[3] -= 0.06
		var now := skeleton.global_transform * _pose(s[0])
		var beat := maxf(0.0, sin(s[3] * 9.0))  # it pumps
		bled.emit(now * (s[1] as Vector3), (now.basis * (s[2] as Vector3)).normalized(), beat * clampf(s[3], 0.0, 1.0))
	_spurts = _spurts.filter(func(s): return s[3] > 0.0)


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
