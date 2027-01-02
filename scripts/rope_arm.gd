extends Node3D
# The rope arm: one cable from the base, through the back winch, over the sprung pulley, round
# the elbow wheel, between the forearm's drive rollers, out of the fist as a loop, back into the
# fist, up the inside of the arm and into his head. There is no free end: he throws a loop.
# It hangs on the robot's own skeleton, so the walk and the melee combos still move it.
#
#   var arm = RopeArm.fit(robot, light, small)     hides the robot's old right arm and cable
#   arm.base = Vector3                      where the cable starts, in the world
#   robot.drive(delta, vel, aim, pose)      with arm.pose(face) merged into pose
#   arm.drive(delta)                        straight after
#   arm.draw_back(power)   arm.let_go(point, what)   arm.cancel()
#       the slingshot: call draw_back every frame with 0 to 1 while he pulls, then let go.
#       arm.throw_range() is how far the cable lets him throw right now.
#   arm.throw_at(point, what)   the same throw in one call   arm.set_club(on)   arm.reel()
#   arm.busy()   arm.action   arm.reach()   how far he may be from the base right now, metres
#   arm.p   arm.v   arm.tip()               the loop past the fist, for hits
#   arm.behind = false    the game draws and simulates the cable behind him itself: end it at
#       arm.clamp(), and set arm.base_out to its length each frame (the base winch reads it)
# The back winch is a reel that stores the loop's cable, like an extension lead's. The cable from
# the base is clamped to its frame and goes in through the hollow axle, so taking the loop in
# fills the back reel and never moves the cable behind him. Only walking moves that side, and only
# the base winch feeds it. So there are two lengths: `total` from the base to his back, which is
# how far he may go, and `back` on the reel and in the loop, which is how far he can throw.
# The thumb locks the head side, so the loop is fed from the reel side only and a yank never
# reaches his head.
const ROBOT := preload("robot_body.gd")   # beside this file, so both can move to any folder
const K := 1.08                  # the robot's scale
const RC := 0.0333               # cable radius in model units: 0.036 m
const RS := 0.115
const UP_L := 0.365
const SR := 0.100
const WR := 0.115
const WD := 0.140                # half the back reel's width
const RISE := 0.060              # each layer on it sits this much further out
const PER := 4.0                 # turns in a layer
const LAY := 0.0685              # one turn sideways
const FIRST := 0.103             # where the first turn starts, by the hollow axle
const EY := 0.262                # the sliding eye it leaves through
const EZ := -0.150
const RIM := Vector2(60.0, 9.0)  # teeth on the rim and on the motor's pinion
const PA := 42.4                 # where the motor sits, degrees up from straight ahead
const PR := 0.2484
const KR := 0.030
const KP := Vector2(-0.250, 0.060)  # keeper arm pivot (y, z), and its length
const KL := 0.285
const CLAMP := Vector3(0.290, -0.200, -0.060)
const YF := 0.235
const GA := -0.0435
const GB := 0.1035
const IH := 0.060
const FOLD := 0.037
const CARRY := 0.85              # metres in the loop when nothing is going on
const CLUB := 3.0
const FARTHEST := 6.5            # the longest throw he has the strength for
const LONGEST := 4.4              # a stiff loop longer than this would be too heavy to hold
const TWISTS := 3.0              # turns in a full charge
const POST := 0.112              # the loop's radius pulled tight round a post
const KEEP := 0.5                # always left on the base reel
const KEEP_BACK := 0.25          # and on the back reel
const N := 48                    # points in the loop
const NH := 36                   # points from the fist to his head
const MID := 8                   # points each side of the loop's far end
const NB := 32                   # points to the base
const NC := 26                   # half the points from the clamp into the axle
const NA := 52                   # points from the winch to the fist
const ALL := 220
const HIDE := ["UpperArmR", "ForearmR", "Fore", "Fist", "Hand", "Club", "Hook", "RamBody0", "RamRod0", "RamBody1", "RamRod1"]
const SEG := [0.074, 0.072, 0.064]
const GRIPS := {"pair": [-2.0, 57.0, 97.0], "one": [6.0, 78.0, 130.0], "loose": [-14.0, 34.0, 66.0], "open": [-42.0, -16.0, 12.0]}
const THUMB := {"pair": [2.0, 62.0], "one": [6.0, 84.0], "loose": [2.0, 62.0], "open": [2.0, 62.0]}

signal event(what: String)

static var _meshes := {}

var total := 13.0                # base winch to his back
var back := 8.7                  # back reel and loop
var base := Vector3(0, 0.3, -5)
var light := false
var small := false
var behind := true               # false: the cable from the base is not ours
var robot: Node3D
var skel: Skeleton3D
var bones: Skeleton3D
var mat: ShaderMaterial
var cable_mat: ShaderMaterial
var mesh: MeshInstance3D
var cable: MeshInstance3D
var _coil: MeshInstance3D

# What the mechanism is doing, for labels and sound.
var action := ""
var t := 0.0
var out := CARRY                 # metres past the fist
var base_out := 3.0              # metres from the winch to the base
var flow := 0.0                  # metres a second leaving the fist
var base_flow := 0.0
var clutch := 0.0                # 1 = rollers open, the cable runs free
var tension := 0.0
var base_tension := 0.0
var ring := 0.0                  # how far the loop is opened into a lasso
var ring_r := 0.1
var grip := "pair"
var rigid := 1.0
var is_club := false
var feed := 0.0                  # set to 1 or -1 to run the loop out or in
var _feed := 0.0
var hooked := false
var twist := 0.0                 # turns wound into the loop
var _spear := 0.0
# How the club hangs: it is heavy cable, so held out it droops, and it bends and swings on after every move.
# sag is the droop in metres of a club one metre long (it grows with the square of its length); whippy is how
# much of each move the far end is left behind by.
var sag := 0.34
var whippy := 0.2
var droop := Vector3.ZERO        # where that has the tip now, from where a stiff club's would be
var _droop_v := Vector3.ZERO
var _tip_was := Vector3.INF
var nose := Vector3.ZERO         # which way the open loop points in the air; zero for flat
var _hang: Array = []            # the bent middle line: [along, off, angle] at each step
const HANG := 12
var _spin := 0.0
var _loose := 0.0
var _sparks: CPUParticles3D
var base_mark := 0.0             # where the stripes are at the base, for the base winch to carry on
var power := 0.0                 # how far the slingshot is pulled back, 0 to 1
var _auto := false

# Corners the loop runs round on its way to what it holds, on the floor plan.
var bends: Array[Vector2] = []

var _hand_was := Vector3.INF
var p := PackedVector3Array()
var v := PackedVector3Array()
var was := PackedVector3Array()
var spots := {}                  # where each part is, in the world
var _bp := PackedVector3Array()
var _bv := PackedVector3Array()
var _b := {}
var _axis := Vector3.RIGHT
var _cuff := 0.0
var _turn := {"elbow": 0.0, "top": 0.0, "drum": 0.0, "drive": 0.0, "free": 0.0}
var _fingers: Array = []
var _tight := Vector2.ZERO
var _sag: Array = []
var _rig := {}
var _rig_v := {}
var _rig_w := 0.0
var _head := Vector3.ZERO
var _head_v := Vector3.ZERO
var _fly := 0.0
var _goal := Vector3.ZERO
var _target: Node3D
var _next := ""
var _clock := 0.0
var _clicks := 0
var _pawl := 0.0
var _still := 0.0
var _keep := 0.115
var _reel: ShaderMaterial
var _pts := PackedVector4Array()
var _side := PackedVector4Array()
var _curve := Curve3D.new()
var _flip := 1.0
var _ready_ := false

# small: the game model (19k triangles), for a camera that stays back
static func fit(to: Node3D, cheap := false, small := false) -> Node3D:
	var me: Node3D = new()
	me.small = small
	me.robot = to
	me.light = cheap
	me.skel = to.skel
	me._build()
	return me

func _build() -> void:
	robot.rope_on = false
	_strip()
	robot.skel.add_child(self)
	var kind := ("_game_light" if light else "_game") if small else "_lite" if light else ""
	var scene: Node = (load("res://assets/arm/rope_arm%s.glb" % kind) as PackedScene).instantiate()
	add_child(scene)
	bones = scene.find_children("*", "Skeleton3D", true, false)[0]
	for i in bones.get_bone_count():
		_b[bones.get_bone_name(i)] = i
	mesh = bones.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 6, 8))
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/arm_simple.gdshader" if light else "res://shaders/arm.gdshader")
	mat.set_shader_parameter("mask", load("res://assets/arm/rope_arm%s_mask.png" % kind))
	var colors := PackedColorArray()
	var metal := PackedVector2Array()
	for i in 16:
		var c: Array = ROBOT.PALETTE[mini(i, ROBOT.PALETTE.size() - 1)]
		colors.append(Color(c[0]))
		metal.append(Vector2(c[1], c[2]))
	mat.set_shader_parameter("colors", colors)
	if not light:
		mat.set_shader_parameter("metal_rough", metal)
		mat.set_shader_parameter("wear", ROBOT._wear_map())
	mesh.material_override = mat
	cable = MeshInstance3D.new()
	cable.mesh = _tube(ALL * 2, 8 if light or small else 14)
	cable.custom_aabb = AABB(Vector3(-20, -4, -20), Vector3(40, 12, 40))
	cable_mat = ShaderMaterial.new()
	cable_mat.shader = load("res://shaders/cable.gdshader")
	cable.material_override = cable_mat
	add_child(cable)
	# What is wound on his back. It sits on the drum's axle and never turns itself: the shader
	# moves the cable.
	_coil = MeshInstance3D.new()
	_coil.mesh = _tube(220 if light or small else 420, 8 if light or small else 12)
	_coil.custom_aabb = AABB(Vector3(-0.3, -0.3, -0.3), Vector3(0.6, 0.6, 0.6))
	_reel = ShaderMaterial.new()
	_reel.shader = load("res://shaders/reel_cable.gdshader")
	var set_up := {"all_of_it": back / K, "wind": WR, "rise": RISE, "per_layer": PER, "radius": RC, "pitch": -LAY, "first": FIRST, "guide": Vector2(EZ, EY), "straight": 0.0}
	for e in set_up:
		_reel.set_shader_parameter(e, set_up[e])
	_coil.material_override = _reel
	add_child(_coil)
	# A burst off the rollers when it fires.
	_sparks = CPUParticles3D.new()
	var bit := BoxMesh.new()
	bit.size = Vector3(0.012, 0.012, 0.07)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(1.0, 0.72, 0.3)
	bit.material = hot
	_sparks.mesh = bit
	_sparks.amount = 26
	_sparks.one_shot = true
	_sparks.emitting = false
	_sparks.explosiveness = 1.0
	_sparks.lifetime = 0.35
	_sparks.local_coords = false
	_sparks.top_level = true
	_sparks.particle_flag_align_y = false
	_sparks.direction = Vector3(0, 0.15, -1)
	_sparks.spread = 32.0
	_sparks.initial_velocity_min = 3.0
	_sparks.initial_velocity_max = 9.0
	_sparks.scale_amount_min = 0.5
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	_sparks.scale_amount_curve = fade
	add_child(_sparks)
	_pts.resize(ALL)
	_side.resize(ALL)
	for i in 4:
		_fingers.append([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	for i in 6:
		_sag.append({"p": Vector3.ZERO, "v": Vector3.ZERO, "on": false})

# The robot is one mesh with a bone per part, so its old arm comes off by dropping triangles.
func _strip() -> void:
	var node: MeshInstance3D = skel.find_children("*", "MeshInstance3D", true, false)[0]
	var key := node.mesh.resource_path
	if not _meshes.has(key):
		var gone := {}
		for i in skel.get_bone_count():
			if skel.get_bone_name(i) in HIDE:
				gone[i] = true
		# Mesh bones are numbered by the skin, which may not match the skeleton.
		var skin := node.skin
		var hit := {}
		for i in skin.get_bind_count():
			var b := skin.get_bind_bone(i)
			if b < 0:
				b = skel.find_bone(skin.get_bind_name(i))
			if gone.has(b):
				hit[i] = true
		var arrays := node.mesh.surface_get_arrays(0)
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var who: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var each := who.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var keep := PackedInt32Array()
		for i in range(0, index.size(), 3):
			if not hit.has(who[index[i] * each]):
				keep.append(index[i])
				keep.append(index[i + 1])
				keep.append(index[i + 2])
		arrays[Mesh.ARRAY_INDEX] = keep
		var less := ArrayMesh.new()
		less.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_meshes[key] = less
	node.mesh = _meshes[key]

static func _tube(rings: int, sides: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	for i in rings:
		for j in sides + 1:
			verts.append(Vector3.ZERO)
			normals.append(Vector3.UP)
			uv.append(Vector2(float(j) / sides, float(i) / (rings - 1)))
	for i in rings - 1:
		for j in sides:
			var a := i * (sides + 1) + j
			var b := a + sides + 1
			index.append_array([a, b, a + 1, b, b + 1, a + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m

# ---------------- what you can ask of it ----------------

func busy() -> bool:
	return action != ""

func spare() -> float:
	return maxf(0.0, total - base_out)

# What is wound on his back.
func store() -> float:
	return maxf(0.0, back - out)

# The limit: everything between the base and his back, less what stays on the base reel.
func reach() -> float:
	return total - KEEP

# Where the cable from the base is held on his back, in the world. It comes in from below.
func clamp() -> Vector3:
	return skel.global_transform * (_D * CLAMP)

func tip() -> Vector3:
	return p[N / 2]

# A throw takes two metres of cable for each metre of reach, plus the bend at the far end.
func throw_range() -> float:
	return clampf((back - KEEP_BACK - 1.0) / 2.1, 0.0, FARTHEST)

func draw_back(how_far: float) -> void:
	power = clampf(how_far, 0.0, 1.0)
	if action == "" and is_club:
		_next = "draw"
		_start("pull_in")
	elif action in ["", "home"] and not hooked:
		_auto = false
		_start("draw")

func let_go(point: Vector3, what: Node3D = null) -> void:
	_goal = point
	_target = what
	if action == "draw":
		_start("whip")
	elif _next == "draw":
		_auto = true

func cancel() -> void:
	_next = ""
	if action == "draw":
		_start("home")

func throw_at(point: Vector3, what: Node3D = null) -> void:
	draw_back(_hand().distance_to(point) / FARTHEST)
	_goal = point
	_target = what
	_auto = true

func set_club(on: bool) -> void:
	if action == "" and on != is_club:
		_start("push_out" if on else "pull_in")

func _start(what: String) -> void:
	action = what
	t = 0.0
	event.emit(what)

# The whole body's part in it. Merge into the pose given to robot.drive().
func pose(face: float) -> Dictionary:
	if _rig_w < 0.01 or _rig.is_empty():
		return {}
	return {"rig": _rig, "rig_w": _rig_w, "face": face}

const READY := {"hip": Vector3(0.04, 0.66, -0.02), "hip_turn": 0.3, "chest_turn": 0.45, "lean": 0.05, "roll": 0.0, "nod": 0.05,
	"footR": Vector3(0.26, 0.0, -0.16), "footL": Vector3(0.2, 0.0, 0.26), "hand": Vector3(0.3, -0.12, 0.1), "elbow": Vector3(1.0, -0.3, -0.6),
	"club": Vector2(0.15, 0.2), "gunarm": Vector2(-0.4, 0.15), "gun": Vector2(-0.2, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}
# Loading an overhand throw: fist up beside his head, the loop hanging back over his shoulder.
const DRAW := {"hip": Vector3(0.1, 0.58, -0.2), "hip_turn": 0.5, "chest_turn": 0.65, "lean": -0.12, "roll": 0.06, "nod": 0.0,
	"footR": Vector3(0.32, 0.0, -0.34), "footL": Vector3(0.18, 0.0, 0.42), "hand": Vector3(0.3, 0.4, -0.1), "elbow": Vector3(1.0, 0.0, 0.3),
	"club": Vector2(0.0, 2.3), "gunarm": Vector2(-0.4, 0.3), "gun": Vector2(-0.3, 0.1), "spin": 0.0, "adv": 0.0, "lift": 0.0}
const KICK := {"hip": Vector3(0.06, 0.58, -0.24), "hip_turn": 0.35, "chest_turn": 0.5, "lean": -0.16, "roll": 0.0, "nod": 0.0,
	"footR": Vector3(0.3, 0.0, -0.36), "footL": Vector3(0.22, 0.0, 0.44), "hand": Vector3(0.16, 0.12, 0.34), "elbow": Vector3(1.0, -0.2, -0.6),
	"club": Vector2(0.0, 0.0), "gunarm": Vector2(-0.2, 0.25), "gun": Vector2(-0.2, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}
const WHIP := {"hip": Vector3(0.0, 0.58, 0.26), "hip_turn": -0.25, "chest_turn": -0.3, "lean": 0.3, "roll": -0.05, "nod": 0.0,
	"footR": Vector3(0.28, 0.0, -0.16), "footL": Vector3(0.22, 0.0, 0.62), "hand": Vector3(0.02, 0.1, 0.76), "elbow": Vector3(0.8, -0.6, -0.2),
	"club": Vector2(0.0, 0.3), "gunarm": Vector2(0.35, 0.4), "gun": Vector2(-0.4, -0.1), "spin": 0.0, "adv": 0.0, "lift": 0.0}
const BRACE := {"hip": Vector3(0.04, 0.55, -0.16), "hip_turn": 0.35, "chest_turn": 0.4, "lean": -0.1, "roll": 0.0, "nod": 0.05,
	"footR": Vector3(0.3, 0.0, -0.32), "footL": Vector3(0.24, 0.0, 0.46), "hand": Vector3(0.14, -0.3, 0.46), "elbow": Vector3(1.0, -0.3, -0.8),
	"club": Vector2(0.0, -0.12), "gunarm": Vector2(-0.2, 0.25), "gun": Vector2(-0.2, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}
const SHOW := {"hip": Vector3(0.0, 0.69, 0.0), "hip_turn": 0.05, "chest_turn": 0.12, "lean": 0.08, "roll": 0.0, "nod": 0.12,
	"footR": Vector3(0.22, 0.0, -0.06), "footL": Vector3(0.22, 0.0, 0.2), "hand": Vector3(0.16, -0.36, 0.5), "elbow": Vector3(0.9, -0.5, -0.7),
	"club": Vector2(0.35, 0.75), "gunarm": Vector2(-0.1, 0.1), "gun": Vector2(-0.15, -0.1), "spin": 0.0, "adv": 0.0, "lift": 0.0}

func _toward(goal: Dictionary, speed: float, dt: float, w := 1.0) -> void:
	# Every value is a critically damped spring, so no pose ever snaps.
	if _rig.is_empty():
		_rig = SHOW.duplicate()
		_rig_v = {}
	for k in goal:
		var x = _rig[k]
		var vel = _rig_v.get(k, x * 0.0)
		var n := 1.0 + speed * dt
		var nv = (vel + (goal[k] - x) * speed * speed * dt) / (n * n)
		_rig[k] = x + nv * dt
		_rig_v[k] = nv
	_rig_w = move_toward(_rig_w, w, dt * 5.0)

# ---------------- every frame ----------------

func drive(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.04)
	_clock += dt
	t += dt
	var out_was := out
	var base_was := base_out
	_act(dt)
	_pose_bones(dt)
	_line(dt)
	_to_base(dt)
	if dt > 0.0:
		flow = (out - out_was) / dt
		base_flow = (base_out - base_was) / dt
	_wheels(dt, out - out_was, base_out - base_was)
	_draw()

func _act(dt: float) -> void:
	var pull := 0.0
	var tug := 0.0
	match action:
		"":
			_rig_w = move_toward(_rig_w, 0.0, dt * 3.5)
			if _rig_w <= 0.0:
				_rig = {}
			pull = 0.35 if is_club else 0.12
			grip = "pair"
			if feed != 0.0:
				# Held by the player: the rollers run the loop out or in, and stop where he lets go.
				_toward(SHOW, 9.0, dt)
				_feed = move_toward(_feed, feed * 1.9, dt * 6.0)
				grip = "loose"
				pull = 0.1 if feed > 0.0 else 0.5
			else:
				_feed = move_toward(_feed, 0.0, dt * 9.0)
			if _feed != 0.0:
				out = clampf(out + _feed * dt, CARRY, minf(LONGEST, back - KEEP_BACK))
				is_club = out > 2.0
		"push_out":
			_toward(SHOW, 9.0, dt)
			pull = 0.1
			grip = "loose" if t < 0.2 else "pair"
			out = move_toward(out, CLUB, dt * 2.6 * smoothstep(0.1, 0.4, t))
			if out >= CLUB:
				is_club = true
				event.emit("latch")
				_start("")
		"pull_in":
			is_club = false
			_toward(SHOW, 10.0, dt)
			pull = 0.5
			out = move_toward(out, CARRY, dt * (4.6 if _next != "" else 2.6) * smoothstep(0.0, 0.2, t))
			if out <= CARRY:
				_start(_next)
				_next = ""
		"draw":
			# Loading the shot. The reel lets cable out while the wrist gear twists the loop's two
			# strands round each other, like winding up a rubber band, until it is one stiff spear.
			# The rollers run up to speed without touching the cable, and the back spring is squashed.
			var far := smoothstep(0.0, 1.0, power)
			var b := {}
			for k in DRAW:
				b[k] = lerp(READY[k], DRAW[k], far)
			_toward(b, 12.0, dt)
			grip = "pair"
			pull = 0.12 + 1.0 * far + 0.05 * far * sin(_clock * 47.0)
			out = move_toward(out, lerpf(1.1, 2.5, power), dt * 3.4)
			rigid = move_toward(rigid, 1.0, dt * 6.0)
			_spear = move_toward(_spear, 1.0, dt * 4.0)
			twist = move_toward(twist, TWISTS * power, dt * 6.0)
			clutch = move_toward(clutch, 1.0, dt * 9.0)
			_spin = move_toward(_spin, 70.0 * power, dt * 160.0)
			_loose = lerpf(_loose, 0.006 * power, 1.0 - exp(-dt * 6.0))
			if _auto and t > 0.35 + 0.35 * power:
				_start("whip")
		"whip":
			# The arm punches forward for an instant to line up, and the rollers clamp on.
			_toward(WHIP, 46.0, dt)
			clutch = move_toward(clutch, 0.0, dt * 30.0)
			_spear = 1.0
			if t > 0.06:
				_release()
		"fly":
			# Shot out dead straight. It pulls two metres of cable for each metre of reach, so the
			# reel screams round, and the twist runs out of it on the way.
			_toward(KICK, 15.0, dt)
			grip = "open"
			clutch = 0.0
			pull = -0.1
			_spin = move_toward(_spin, 0.0, dt * 200.0)
			_loose = 0.022 * (0.5 + power)
			_head += _head_v * dt
			twist = move_toward(twist, TWISTS * 0.25, dt * TWISTS * 0.75 / _fly)
			if t >= _fly:
				_head = _goal_over()
				_spear = 0.0
				rigid = 0.0
				ring_r = 0.07
				hooked = _target != null
				_start("bite" if hooked else "lie")
		"lie":
			# Nothing there: the last of the twist snaps it open on the floor, then it comes home.
			_toward(BRACE, 9.0, dt)
			grip = "loose"
			_open(dt)
			_head.y = move_toward(_head.y, RC * K, dt * 3.0)
			if t > 0.5:
				_start("home")
		"bite":
			# It snaps open over the post, the fingers close and the slack is ripped out of it.
			_toward(BRACE, 13.0, dt)
			grip = "pair"
			pull = smoothstep(0.12, 0.3, t) * 1.15
			_head = _head.lerp(_post(), 1.0 - exp(-dt * 16.0))
			if t < 0.14:
				_open(dt)
			else:
				ring_r = move_toward(ring_r, POST, dt * 0.9)
				out = minf(out, maxf(_need(), out - dt * 7.0))
			if t > 0.5:
				ring_r = POST
				_start("haul")
		"haul":
			# Short heaves: the winch turns, the ratchet holds, the body leans back into it.
			# The post works as a pulley, so it comes one metre for every two wound in.
			var beat := 0.5 - 0.5 * cos(t * 5.2)
			var b := BRACE.duplicate()
			b.hand = BRACE.hand + Vector3(0.02, 0.03, -0.14) * beat
			b.hip = BRACE.hip + Vector3(0.0, -0.03, -0.07) * beat
			b.lean = -0.1 - 0.1 * beat
			_toward(b, 9.0, dt)
			pull = 0.75 + 0.25 * beat
			grip = "pair"
			out = maxf(2.5, out - dt * (0.6 + 2.6 * beat) * smoothstep(0.0, 0.3, t))
			_head = _post()
			if _target:
				var away := _target.global_position - _hand()
				away.y = 0.0
				for n in 3:
					tug = maxf(0.0, _need() - out) * 0.5
					_target.get_parent().global_position -= away.normalized() * tug
					_head = _post()
			if out <= 2.5:
				_start("off")
		"off":
			# A flick of slack opens the loop and lifts it back over the post.
			_toward(SHOW, 7.0, dt)
			pull = 0.1
			ring_r = move_toward(ring_r, 0.24, dt * 0.7)
			_head += Vector3(0, 1.5, 0) * dt
			out = maxf(out, _need() * 1.03)
			if t > 0.3:
				hooked = false
				_start("home")
		"home":
			_toward(SHOW, 8.0, dt, 0.0 if out < 1.0 else 1.0)
			grip = "loose" if out > 1.0 else "pair"
			pull = 0.3
			ring = move_toward(ring, 0.0, dt * 3.0)
			out = move_toward(out, CARRY, dt * maxf(2.6, out * 1.3) * smoothstep(0.0, 0.25, t))
			rigid = move_toward(rigid, 1.0, dt * 1.1 * smoothstep(3.0, 1.5, out))
			if out <= CARRY and rigid >= 1.0:
				_start("")
	if not action in ["draw", "whip", "fly"]:
		_spear = 0.0
		_spin = move_toward(_spin, 0.0, dt * 90.0)
		clutch = move_toward(clutch, 0.0, dt * 6.0)
		twist = move_toward(twist, 0.0, dt * 12.0)
		_loose = move_toward(_loose, 0.0, dt * 0.03)
	if action in ["", "push_out", "pull_in"]:
		rigid = move_toward(rigid, 1.0, dt * 3.0)
		ring = move_toward(ring, 0.0, dt * 5.0)
	_tight = _spring(_tight, pull, 22.0, 0.45, dt)
	tension = clampf(_tight.x, -0.1, 1.3)

# The loop springs open and takes the cable it needs to lie round.
func _open(dt: float) -> void:
	ring = move_toward(ring, 1.0, dt * 14.0)
	ring_r = move_toward(ring_r, 0.27, dt * 2.0)
	out = clampf(maxf(_need() * 1.04, out - dt * 4.0), out - dt * 4.0, minf(out + dt * 16.0, back - 0.1))

func _goal_over() -> Vector3:
	return _post() + Vector3.UP * 0.22 if _target else _goal

func _post() -> Vector3:
	return _target.global_position if _target else _goal

# How much cable a loop round _head takes, there and back.
func _need() -> float:
	var line := _way(_hand(), _head)
	var far := 0.0
	for i in line.size() - 1:
		far += line[i].distance_to(line[i + 1])
	return 2.0 * far + 2.0 * _half() * ring_r

# From a to b round the corners.
func _way(a: Vector3, b: Vector3) -> PackedVector3Array:
	var line := PackedVector3Array([a])
	for i in bends.size():
		var c := bends[i]
		line.append(Vector3(c.x, lerpf(a.y, b.y, (i + 1.0) / (bends.size() + 1.0)), c.y))
	line.append(b)
	return line

# The point a share u of the way along.
static func _on_way(line: PackedVector3Array, u: float) -> Vector3:
	if line.size() == 2:
		return line[0].lerp(line[1], u)
	var far := 0.0
	for i in line.size() - 1:
		far += line[i].distance_to(line[i + 1])
	far *= u
	for i in line.size() - 1:
		var d := line[i].distance_to(line[i + 1])
		if far <= d or i == line.size() - 2:
			return line[i].lerp(line[i + 1], minf(1.0, far / maxf(d, 0.001)))
		far -= d
	return line[-1]

func _half() -> float:
	return lerpf(1.75, 2.5, smoothstep(POST, 0.24, ring_r))

# Distance along the loop to point i. The far end gets more points, so it can bend round a post.
func _at(i: int) -> float:
	var mid := lerpf(minf(PI * FOLD * K * 1.5, out * 0.5), 2.0 * _half() * ring_r, ring)
	var side := N / 2 - MID
	var leg := (out - mid) * 0.5
	if i < side:
		return leg * i / side
	if i >= N - side:
		return out - leg * (N - 1 - i) / side
	return leg + mid * float(i - side) / (N - 1 - 2 * side)

func _release() -> void:
	_start("fly")
	ring = 0.0
	var fist := skel.global_transform * _H * Vector3(0, 0.085, 0)
	var aim := (_goal_over() - fist).normalized()
	_head = fist + aim * ((out / K - PI * FOLD) * 0.5 + FOLD) * K
	var way := _goal_over() - _head
	_fly = clampf(way.length() / lerpf(18.0, 30.0, power), 0.07, 0.3)
	_head_v = way / _fly
	# The kick goes back through the arm and into the hips.
	var hard := 0.5 + 0.5 * power
	_rig_v.hand = Vector3(0.0, 2.2, -7.0) * hard
	_rig_v.hip = Vector3(0.0, -0.6, -2.4) * hard
	_rig_v.chest_turn = 5.0 * hard
	_rig_v.lean = -2.6 * hard
	if _sparks:
		_sparks.global_position = _hand()
		_sparks.global_basis = Basis.looking_at(way.normalized(), Vector3.UP)
		_sparks.restart()

func reel() -> void:
	if action in ["fly", "bite", "haul"]:
		_start("off" if hooked else "home")

static func _spring(s: Vector2, goal: float, w: float, z: float, dt: float) -> Vector2:
	if dt <= 0.0:
		return s
	var n := 1.0 + 2.0 * z * w * dt + w * w * dt * dt
	var vel := (s.y + w * w * (goal - s.x) * dt) / n
	return Vector2(s.x + vel * dt, vel)

func _hand() -> Vector3:
	return p[0] if p.size() else global_position

func _bone(name: String) -> Transform3D:
	return skel.get_bone_global_pose(skel.find_bone(name))

func _put(name: String, x: Transform3D) -> void:
	bones.set_bone_pose(_b[name], x)

static func _rot(axis: Vector3, a: float) -> Transform3D:
	return Transform3D(Basis(axis, a), Vector3.ZERO)

static func _on(x: Vector3, y: Vector3, at: Vector3) -> Transform3D:
	# A frame whose Y is exact and X as close as it can be.
	x = (x - y * x.dot(y)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)

var _U: Transform3D
var _F: Transform3D
var _C: Transform3D
var _H: Transform3D
var _D: Transform3D
var _M: Transform3D
var _bend := 0.0

# Work out where every part of the arm sits from the robot's own bones.
func _pose_bones(dt: float) -> void:
	var chest := _bone("Chest")
	var s := _bone("UpperArmR").origin
	var e := _bone("ForearmR").origin
	var w := _bone("Hand").origin
	var g := _bone("Grip")
	var u := (e - s).normalized()
	var f := (w - e).normalized()
	# The elbow is a true hinge, so both halves share one pin.
	var pin := f.cross(u)
	if pin.length() > 0.02:
		var k := 1.0 - exp(-dt * 30.0 * clampf(pin.length() * 3.0, 0.1, 1.0)) if _ready_ else 1.0
		_axis = _axis.slerp(pin.normalized(), k) if _axis.dot(pin) > -0.98 * pin.length() else pin.normalized()
	_U = _on(_axis, u, s)
	_F = _on(_axis, f, e)
	_bend = acos(clampf(u.dot(f), -1.0, 1.0))
	var line := g.basis.y.normalized()
	var palm := g.origin - w
	palm = (palm - line * palm.dot(line)).normalized()
	_H = Transform3D(Basis(palm.cross(line), palm, line), w)
	# The cuff turns so the cable always leaves on the far side of the club.
	var c := _F.basis.inverse() * line
	if Vector2(c.x, c.z).length() > 0.15:
		_cuff = lerp_angle(_cuff, atan2(c.x, c.z), 1.0 - exp(-dt * 16.0) if _ready_ else 1.0)
	_C = _F * _rot(Vector3.UP, _cuff)
	_D = _bone("Reel") * Transform3D(Basis(), Vector3(0, -0.130, -0.200))
	_M = chest * Transform3D(Basis(), Vector3(-0.300, 0.415, -0.035))
	_put("Upper", _U)
	_put("Fore", _F)
	_put("Cover", _F)
	_put("Cuff", _C)
	_put("Palm", _H)
	_put("WMount", _D)
	_coil.transform = _D
	var drop := 0.05 * clampf(tension, 0.0, 1.2)
	_put("Posts", _M)
	_put("MFrame", _M * Transform3D(Basis(), Vector3(0, -0.285, 0)))
	_put("Yoke", _M * Transform3D(Basis(), Vector3(0, -drop, 0)))
	_put("Spring", _M * Transform3D(Basis().scaled(Vector3(1, (0.127 - drop) / 0.135, 1)), Vector3(0, -0.285, 0)))
	_ram("Ram", _U * Vector3(0, 0.109, -0.073), _F * Vector3(0, 0.1, -0.058))
	_ram("Sram", _bone("RamFrom1").origin, _U * Vector3(0.078, 0.15, -0.01))
	# Fingers, each on its own springs and a touch later than the last.
	for i in 4:
		var want: Array = THUMB[grip] if i == 3 else GRIPS[grip]
		var at := _H * Transform3D(Basis(), Vector3(-0.108 if i == 3 else 0.108, 0.034, 0.0 if i == 3 else -0.042 + 0.042 * i))
		var sum := 0.0
		for j in (2 if i == 3 else 3):
			var goal: float = want[j] + (sin(_clock * 1.3 + i * 0.9) * 1.6 - tension * 2.0 * j)
			_fingers[i][j] = _spring(_fingers[i][j], goal, 26.0 - i * 2.5, 0.75, dt) if _ready_ else Vector2(want[j], 0)
			var a := deg_to_rad(_fingers[i][j].x) * (-1.0 if i == 3 else 1.0)
			at = at * _rot(Vector3.BACK, a - sum)
			sum = a
			_put(("T" if i == 3 else "F%d" % i) + "abc"[j], at)
			at = at * Transform3D(Basis(), Vector3(0, ([0.078, 0.07][j] if i == 3 else SEG[j]), 0))

func _ram(name: String, a: Vector3, b: Vector3) -> void:
	var y := (b - a).normalized()
	_put(name + "Body", _on(_axis, y, a))
	_put(name + "Rod", _on(_axis, y, b))

# ---------------- the cable past the fist ----------------

# Where point `s` metres along should be when the loop is held stiff, in the hand's space.
func _shape(s: float, all: float) -> Vector3:
	s /= K
	all /= K
	var bow := PI * FOLD
	var a := maxf(0.02, (all - bow) * 0.5)
	var q := Vector2(-FOLD, s)
	if s > a + bow:
		q = Vector2(FOLD, all - s)
	elif s > a:
		var th := (s - a) / FOLD
		q = Vector2(-FOLD * cos(th), a + FOLD * sin(th))
	# A stiff cable bulges where it folds.
	q.x *= 1.0 + 0.75 * exp(-pow((q.y - a) / 0.13, 2.0))
	# Wound up, the strands run round each other and pinch in tight.
	var turn := twist * TAU * clampf(q.y / (a + FOLD), 0.0, 1.0)
	return Vector3(q.x * cos(turn), 0.085 + q.x * sin(turn), q.y)

# The bend in the club: a heavy spring, pulled down by its weight and left behind by every swing.
func _hangs(hand: Transform3D, dt: float) -> void:
	var z := hand.basis.z
	var size := z.length()
	z /= size
	var long := maxf(0.05, ((out / K - PI * FOLD) * 0.5 + FOLD) * size)
	var tip := hand * Vector3(0, 0.085, 0) + z * long
	var moved := tip - _tip_was if _tip_was != Vector3.INF else Vector3.ZERO
	_tip_was = tip
	if moved.length() > 1.5:
		moved = Vector3.ZERO
	if dt > 0.0:
		# Swung fast, it is thrown out straight.
		var speed := moved.length() / dt
		var rest := Vector3.DOWN * sag * long * long / (1.0 + speed * speed / 60.0)
		droop -= moved * whippy
		_droop_v += (rest - droop) * 70.0 * dt
		_droop_v /= 1.0 + 6.0 * dt + 70.0 * dt * dt
		droop += _droop_v * dt
	droop = (droop - z * droop.dot(z)).limit_length(long * 0.42)
	# It bends most near the fist, where it carries the most.
	var most := 1.5 * droop.length() / long
	_hang.resize(HANG + 1)
	var at := Vector2.ZERO
	for i in HANG + 1:
		var a := most * (1.0 - pow(1.0 - float(i) / HANG, 2.0))
		_hang[i] = [at.x, at.y, a]
		at += Vector2(cos(a), sin(a)) * long / HANG

# Where a point of the stiff shape is once the club hangs as it does, in the world.
func _hung(hand: Transform3D, q: Vector3) -> Vector3:
	if _hang.size() <= HANG or droop.length() < 0.001:
		return hand * q
	var size := hand.basis.z.length()
	var z := hand.basis.z / size
	var way := droop.normalized()
	var long := ((out / K - PI * FOLD) * 0.5 + FOLD)
	var s := clampf(q.z / long, 0.0, 1.0) * HANG
	var i := mini(int(s), HANG - 1)
	var a: Array = _hang[i]
	var b: Array = _hang[i + 1]
	var u := s - i
	var side := (hand.basis * Vector3(q.x, q.y - 0.085, 0.0)).rotated(z.cross(way).normalized(), lerpf(a[2], b[2], u))
	return hand * Vector3(0, 0.085, 0) + z * lerpf(a[0], b[0], u) + way * lerpf(a[1], b[1], u) + side

func _line(dt: float) -> void:
	var hand := skel.global_transform * _H
	if p.size() != N or p[0].distance_to(hand.origin) > 4.0:
		p.resize(N)
		v.resize(N)
		for i in N:
			p[i] = hand * _shape(_at(i), out)
			v[i] = Vector3.ZERO
		_hand_was = hand.origin
	was = p.duplicate()
	_hangs(hand, dt)
	# A stiff loop goes where his hand goes, however fast he dashes. Only the rest of it trails.
	var moved := hand.origin - _hand_was if _hand_was != Vector3.INF else Vector3.ZERO
	_hand_was = hand.origin
	if moved.length() > 1.0 or rigid > 0.02 and moved.length() > 0.02:
		for i in N:
			p[i] += moved * (1.0 if moved.length() > 1.0 else 0.95 * rigid)
	if action == "fly":
		out = minf((2.0 * (hand * Vector3(0, 0.085, 0)).distance_to(_head) / K + (PI - 2.0) * FOLD) * K, back - 0.1)
	if dt <= 0.0:
		return
	if _spear > 0.0:
		# A spear: no give in it at all. In the air it runs straight from the fist to its head.
		var from := hand
		if action == "fly":
			var z := (_head - hand * Vector3(0, 0.085, 0)).normalized()
			var x := hand.basis.x.normalized()
			x = (x - z * x.dot(z)).normalized()
			from.basis = Basis(x, z.cross(x), z) * K
			from.origin = hand * Vector3(0, 0.085, 0) - from.basis.y * 0.085
		var k := lerpf(0.3, 1.0, _spear)
		for i in N:
			var q := _shape(lerpf(_at(i), out * i / (N - 1), 0.8), out)
			p[i] = p[i].lerp(from * q if action == "fly" else _hung(hand, q), k)
			v[i] = ((p[i] - was[i]) / dt).limit_length(6.0)
		return
	var steps := (2 if dt < 0.02 else 3) if rigid > 0.3 else 3
	var h := dt / steps
	var low := RC * K
	var at := PackedFloat32Array()
	var goal := PackedVector3Array()
	for i in N:
		at.append(_at(i))
		goal.append(_hung(hand, _shape(at[i], out)))
	# The open loop: a ring round _head, its mouth towards the hand.
	var ahead := _head - _hand()
	ahead.y = 0.0
	ahead = ahead.normalized()
	if nose != Vector3.ZERO:
		ahead = nose
	# The winch side runs down the left of the post seen from the hand, like the strands in the fist.
	var across := ahead.cross(Vector3.UP).normalized()
	if across.dot(p[0] - p[N - 1]) > 0.0 and not hooked:
		_flip = -1.0
	elif not hooked:
		_flip = 1.0
	across *= _flip
	var tilt := Vector3.UP * (0.0 if hooked else 0.35)
	var first := N / 2 - MID
	var last := N - 1 - first
	for n in steps:
		var old := p.duplicate()
		for i in N:
			if i < 2 or i > N - 3:
				p[i] = goal[i]
				v[i] = Vector3.ZERO
				continue
			if rigid > 0.02:
				var far := 1.0 - absf(2.0 * i / (N - 1) - 1.0)
				var k := lerpf(4200.0, 1500.0, far) * rigid * rigid
				v[i] = (v[i] + (goal[i] - p[i]) * k * h) / (1.0 + sqrt(k) * h * 0.6 + k * h * h)
			v[i].y -= 11.0 * h * (1.0 - rigid * 0.5)
			v[i] *= 1.0 - 0.6 * h
			p[i] += v[i] * h
		if rigid < 0.6:
			for it in 10:
				if ring > 0.0 and action in ["fly", "bite", "haul", "hold", "off", "lie"]:
					for i in range(first, last + 1):
						var a := (at[i] - out * 0.5) / ring_r
						var on := _head + (ahead * cos(a) * 1.15 + across * sin(a) + tilt * cos(a)) * ring_r
						p[i] = p[i].lerp(on, ring if hooked else ring * 0.6)
				for i in range(1, N - 2):
					var d := p[i + 1] - p[i]
					var l := d.length()
					var seg := at[i + 1] - at[i]
					if l < 0.0001:
						continue
					var wa := 0.0 if i < 2 or (hooked and i >= first and i <= last) else 0.5
					var wb := 0.0 if i + 1 > N - 3 or (hooked and i + 1 >= first and i + 1 <= last) else 0.5
					if wa + wb <= 0.0:
						continue
					var fix := d * ((l - seg) / l / (wa + wb))
					p[i] += fix * wa
					p[i + 1] -= fix * wb
			if hooked and (tension > 0.3 or bends.size()):
				# Under load both strands snap straight between fist and post, or round a corner.
				var hard := clampf((tension - 0.3) * 0.5, 0.25 if bends.size() else 0.0, 0.3)
				var there := _way(p[0], p[first])
				var back_ := _way(p[N - 1], p[last])
				for i in range(2, first):
					var u := float(i) / first
					var down := Vector3.DOWN * 0.04 * sin(PI * u)
					p[i] = p[i].lerp(_on_way(there, u) + down, hard)
					p[N - 1 - i] = p[N - 1 - i].lerp(_on_way(back_, u) + down, hard)
			for i in range(2, N - 2):
				v[i] = ((p[i] - old[i]) / h).limit_length(30.0)
		for i in range(2, N - 2):
			if p[i].y < low:
				p[i].y = low
				v[i].y = maxf(0.0, v[i].y)
				v[i].x *= 0.9
				v[i].z *= 0.9

# ---------------- the cable to the base ----------------

func _to_base(dt: float) -> void:
	var inv := skel.global_transform
	var from := inv * (_D * CLAMP)
	if _bp.size() != NB:
		_bp.resize(NB)
		_bv.resize(NB)
		base_out = from.distance_to(base) + 0.35
		for i in NB:
			var q := base.lerp(from, float(i) / (NB - 1))
			_bp[i] = Vector3(q.x, maxf(RC * K, q.y - 1.2 * sin(PI * i / (NB - 1))), q.z)
			_bv[i] = Vector3.ZERO
	if not behind:
		_bp.fill(from)
		base_tension = lerpf(base_tension, smoothstep(0.3, 0.05, total - KEEP - base_out), 1.0 - exp(-dt * 10.0))
		return
	# The base winch keeps a little slack on the floor, until the one length runs out.
	var far := from.distance_to(base)
	var most := maxf(far * 0.9, total - KEEP)
	if base_out < far * 1.04 + 0.25:
		base_out = move_toward(base_out, minf(most, far * 1.04 + 0.3), dt * 4.5)
	elif base_out > far * 1.04 + 0.8:
		base_out = move_toward(base_out, far * 1.04 + 0.7, dt * 3.0)
	base_out = minf(base_out, maxf(most, far))
	base_tension = lerpf(base_tension, smoothstep(0.22, 0.05, base_out - far), 1.0 - exp(-dt * 10.0))
	if dt <= 0.0:
		return
	# Asleep: nothing has moved at either end and the cable lies still.
	if from.distance_to(_bp[NB - 1]) + base.distance_to(_bp[0]) < 0.0006 and base_tension < 0.02:
		_still += dt
		if _still > 1.5:
			return
	else:
		_still = 0.0
	var h := dt / 2.0
	var seg := base_out / (NB - 1)
	for n in 2:
		var old := _bp.duplicate()
		for i in range(1, NB - 1):
			_bv[i].y -= 11.0 * h
			_bv[i] *= 1.0 - 2.0 * h
			_bp[i] += _bv[i] * h
		for it in 14:
			_bp[0] = base
			_bp[NB - 1] = from
			for i in NB - 1:
				var d := _bp[i + 1] - _bp[i]
				var l := d.length()
				if l < 0.0001:
					continue
				var fix := d * ((l - seg) / l)
				_bp[i] += fix * 0.5
				_bp[i + 1] -= fix * 0.5
			for i in range(1, NB - 1):
				if _bp[i].y < RC * K:
					_bp[i].y = RC * K
		_bp[0] = base
		_bp[NB - 1] = from
		# A heavy cable can't fold into zigzags, so neighbours pull each other smooth.
		var even := _bp.duplicate()
		for i in range(1, NB - 1):
			_bp[i] = even[i].lerp((even[i - 1] + even[i + 1]) * 0.5, 0.35)
		for i in range(1, NB - 1):
			if base_tension > 0.02:
				# Pulled tight it lifts off the floor into a near straight line.
				var u := float(i) / (NB - 1)
				var tight := base.lerp(from, u) + Vector3.DOWN * 0.16 * sin(PI * u)
				_bp[i] = _bp[i].lerp(tight, base_tension * 0.12)
			_bv[i] = (_bp[i] - old[i]) / h
			if _bp[i].y < RC * K + 0.004:
				_bv[i].x *= 0.7
				_bv[i].z *= 0.7

# ---------------- wheels, gears and the winch ----------------

func _wheels(dt: float, gone: float, paid: float) -> void:
	gone /= K
	paid /= K
	_turn.elbow -= gone / RS
	_turn.top += gone / SR
	var lay := _lay(store() / K)
	_turn.drum = lay.x * TAU + _leave(lay.y)
	# Gripping, the rollers drive the cable. Open, only the inner one is spun by it.
	_turn.drive += gone / 0.045 + _spin * dt
	_turn.free += gone / 0.045 * (1.0 - clutch) + _spin * dt
	var x := Vector3.RIGHT
	_put("Sheave", _F * _rot(x, _turn.elbow))
	var drop := 0.05 * clampf(tension, 0.0, 1.2)
	_put("SWheel", _M * Transform3D(Basis(x, _turn.top), Vector3(0, -drop, 0)))
	_put("DriveA", _F * Transform3D(Basis(x, -_turn.drive), Vector3(0, YF, GA - 0.006 * clutch)))
	_put("DriveB", _F * Transform3D(Basis(x, _turn.free), Vector3(0, YF + 0.006 * clutch, GB + 0.026 * clutch)))
	_put("IdlerA", _F * Transform3D(Basis(x, _turn.drive * 1.7), Vector3(0, YF + IH, 0.0032)))
	_put("IdlerB", _F * Transform3D(Basis(x, -_turn.drive * 1.7), Vector3(0, YF + IH, 0.0568)))
	_put("Pinion", _F * Transform3D(Basis(Vector3.UP, -_cuff * 6.0 - twist * TAU * 2.0), Vector3(0, 0, -0.12)))
	_put("Drum", _D * _rot(x, -_turn.drum))
	var mesh_at := deg_to_rad(PA)
	var tooth_in := TAU / RIM.y
	_put("WPinion", _D * Transform3D(Basis(x, -(mesh_at + PI - tooth_in * (0.5 - (mesh_at - _turn.drum) / (TAU / RIM.x)))), Vector3(0, PR * sin(mesh_at), PR * cos(mesh_at))))
	# The eye follows the cable across, on a screw cut both ways.
	_put("Eye", _D * Transform3D(Basis(), Vector3(lay.z, EY, EZ)))
	_put("XScrew", _D * Transform3D(Basis(x, -_turn.drum * 2.0), Vector3(0, EY, EZ + RC + 0.030)))
	# The keeper rides on the cable and swings out as the reel fills.
	_keep = lerpf(_keep, lay.y, 1.0 - exp(-dt * 20.0)) if _ready_ else lay.y
	var rr := _keep + RC + KR
	var d := KP.length()
	var q := atan2(KP.x, KP.y) - acos(clampf((d * d + rr * rr - KL * KL) / (2.0 * d * rr), -1.0, 1.0))
	var roll := Vector3(0, rr * sin(q), rr * cos(q))
	var foot := Vector3(0, KP.x, KP.y)
	_put("Keeper", _D * Transform3D(Basis(x, _turn.drum * _keep / KR), roll))
	_put("KArm", _D * _on(x, (roll - foot).normalized(), foot))
	# The pawl lets the reel wind in and stops it running out. He lifts it to feed the loop.
	var tooth := TAU / 20.0
	var free := gone > 0.0004 or clutch > 0.3
	var ride := fposmod(_turn.drum, tooth) / tooth * 0.2 if gone < -0.0004 else 0.0
	_pawl = lerpf(_pawl, 0.55 if free else ride, 0.5)
	_put("PawlR", _D * Transform3D(Basis(x, -_pawl), Vector3(-WD - 0.026, 0.115, 0.004)))
	if not free and gone < -0.0004 and int(floorf(_turn.drum / tooth)) != _clicks:
		_clicks = int(floorf(_turn.drum / tooth))
		event.emit("click")
	# The cable ends in his head.
	_put("Plug", _on(_bone("Head").basis.x, -_socket().basis.y, _socket().origin + _socket().basis.y * 0.10))
	var chase := fposmod(_turn.drive * 0.35, 3.0)
	var lamps := Vector3.ONE * (0.15 + 0.85 * clampf(tension, 0.0, 1.0))
	if absf(flow) > 0.05:
		for i in 3:
			lamps[i] = 1.0 if int(chase) == i else 0.15
	if action == "draw":
		for i in 3:
			lamps[i] = 1.4 if power > (i + 0.5) / 3.0 else 0.15
	elif action == "fly":
		lamps = Vector3.ONE * 2.0
	mat.set_shader_parameter("lamps", lamps)
	mat.set_shader_parameter("lamp_color", Color(1.0, 0.62, 0.22).lerp(Color(1.0, 0.16, 0.08), clampf(tension * 1.3 - 0.6, 0.0, 1.0)))
	_ready_ = true
	var w := skel.global_transform
	spots = {"winch": w * _D.origin, "line_in": w * (_D * (CLAMP + Vector3(0, 0, -0.05))), "axle": w * (_D * Vector3(WD + 0.08, 0.03, -0.03)), "line_out": w * (_D * Vector3(lay.z, EY, EZ - RC)), "drum": w * (_D * Vector3(0, 0, -lay.y - RC)), "keep": w * (_D * roll), "motor": w * (_D * Vector3(-0.05, 0.2, 0.184)),
		"ratchet": w * (_D * Vector3(-WD - 0.03, 0.08, 0)), "top": w * (_M * Vector3(-0.06, -drop, 0)), "spring": w * (_M * Vector3(-0.05, -0.21, 0)),
		"elbow": w * (_F * Vector3(-0.1, 0, 0)), "rollers": w * (_F * Vector3(-0.13, YF, 0.03)), "hand": w * (_H * Vector3(0, 0.1, 0)), "loop": p[N / 2], "head": w * _socket().origin, "base": base}

# Where the cable plugs into his head, Y pointing out along the cable.
func _socket() -> Transform3D:
	var i := skel.find_bone("Socket")
	if i >= 0:
		return skel.get_bone_global_pose(i)
	return _bone("Head") * _on(Vector3.RIGHT, Vector3(-0.25, 0.8, -0.55).normalized(), Vector3(-0.045, 0.045, 0.035))

# ---------------- one tube from base to head ----------------

func _ease_(i: int, at: Vector3, amount: float) -> Vector3:
	# A loose stretch of cable: it hangs, and lags behind the body.
	var s: Dictionary = _sag[i]
	var w := skel.global_transform
	var goal := w * at + Vector3.DOWN * amount
	if not s.on or s.p.distance_to(goal) > 1.0:
		s.p = goal
		s.v = Vector3.ZERO
		s.on = true
	var h := get_process_delta_time()
	var dt := clampf(h, 0.0, 0.03)
	for n in 2:
		var k := 260.0 + 900.0 * clampf(tension, 0.0, 1.0)
		s.v += ((goal - s.p) * k - s.v * 15.0) * dt * 0.5
		s.p += s.v * dt * 0.5
	s.p = goal + (s.p - goal).limit_length(0.07)
	return w.affine_inverse() * s.p

func _draw() -> void:
	var slack := 1.0 - clampf(tension, 0.0, 1.0)
	var inv := skel.global_transform.affine_inverse()
	var line := PackedVector3Array()
	var mark := PackedFloat32Array()
	# 1. The base to the eye under the drum.
	for i in NB:
		line.append(inv * _bp[i])
	# 2. Held by the clamp, then up and into the hollow axle. This piece never moves on him.
	var lead := out / K
	var key := PackedVector3Array()
	for q in [CLAMP, Vector3(0.292, -0.13, -0.045), Vector3(0.288, -0.065, -0.018), Vector3(0.255, -0.012, 0.0), Vector3(0.205, 0, 0), Vector3(0.10, 0, 0)]:
		key.append(_D * q)
	var into_axle := _smooth(key)
	for i in NC * 2 - 2:
		line.append(_curve.sample_baked(into_axle * (i + 1.0) / (NC * 2 - 2), true))
	# Then it jumps, unseen, to where the cable comes off the reel.
	var lay := _lay(store() / K)
	var ang := _leave(lay.y)
	var off := _D * Vector3(lay.z, lay.y * sin(ang), lay.y * cos(ang))
	var up := _D.basis * Vector3(0, -cos(ang), sin(ang))
	line.append(off - up * 0.02)
	line.append(off - up * 0.01)
	key.clear()
	# 3. Up from the winch, over the sprung pulley, round the elbow and through the rollers.
	key.append(off)
	key.append(_D * Vector3(lay.z, EY - 0.02, EZ))
	key.append(_D * Vector3(lay.z, EY + 0.02, EZ))
	var drop := 0.05 * clampf(tension, 0.0, 1.2)
	var hub := _M * Vector3(0, -drop, 0)
	var mi := _M.affine_inverse()
	# Straight off the drum's eye to the back pulley, hanging a little when nothing pulls.
	var eye := key[2]
	key.append(_ease_(0, eye.lerp(hub + _M.basis * Vector3(0, 0.02, -SR), 0.5), 0.035 * slack))
	var a_in := _tangent(mi * eye - Vector3(0, -drop, 0), SR, -1.0)
	var saddle := _U * Vector3(0, 0.085, RS)
	var a_out := _tangent(mi * saddle - Vector3(0, -drop, 0), SR, 1.0)
	a_in = fposmod(a_in, TAU)
	a_out = wrapf(a_out, -PI * 0.75, PI * 1.25)
	a_out = minf(a_out, a_in - 0.5)
	var arcs := 7
	for i in arcs:
		var a := lerpf(a_in, a_out, float(i) / (arcs - 1))
		var r := SR + 0.022 * slack * sin(PI * i / (arcs - 1))
		key.append(_M * Vector3(0, r * sin(a) - drop, r * cos(a)))
	var gap := key[key.size() - 1]
	var shoulder := _U.origin
	var aside := (_M.basis * Vector3(-1, 0, 0)).normalized()
	for i in 2:
		var q := gap.lerp(saddle, (i + 1) / 3.0)
		var gap_ := q - shoulder
		if gap_.length() < 0.112:
			q = shoulder + (gap_ + aside * 0.06).normalized() * 0.112
		if i == 0:
			q = _ease_(1, q, 0.018 * slack)
		key.append(q)
	key.append(saddle)
	key.append(_U * Vector3(0, 0.215, RS + 0.004 * slack))
	for i in 6:
		var a := _bend * i / 5.0
		var z := (_U.basis.z).rotated(_axis, -a)
		if i == 0 and _bend < 0.3:
			continue
		key.append(_F.origin + z * (RS + 0.012 * slack * sin(PI * i / 5.0)))
	key.append(_F * Vector3(0, 0.09, 0.090 + 0.012 * slack))
	key.append(_F * Vector3(0, 0.165, 0.052))
	key.append(_F * Vector3(0, YF, 0.030 + 0.008 * clutch))
	key.append(_F * Vector3(0, 0.32, 0.006))
	key.append(_C * Vector3(0, 0.40, -0.018))
	key.append(_C * Vector3(0, 0.462, -0.050))
	var into := _shape(0.0, maxf(out, 0.1))
	var throat := _H * (into + Vector3(0, -0.012, -0.165))
	var lip := _C * Vector3(0, 0.535, -0.098)
	key.append(_ease_(2, lip.lerp(throat, 0.25), 0.012 * slack))
	key.append(throat)
	key.append(_H * (into + Vector3(0, 0, -0.10)))
	key.append(inv * p[0])
	var long := _smooth(key)
	for i in NA:
		var at := long * float(i) / NA
		line.append(_curve.sample_baked(at, true))
	# 4. The loop, out of the fist and back.
	for i in N:
		line.append(inv * p[i])
	# The stripes are painted on, so they are measured along the whole cable from the fist.
	mark.resize(NB + NC * 2 + NA)
	var run := lead
	for i in range(NB + NC * 2 + NA - 1, -1, -1):
		# The base side is measured from the axle, since that end of it stays put on him.
		run = 0.0 if i == NB + NC * 2 - 3 else run + line[i].distance_to(line[i + 1])
		mark[i] = run
	base_mark = mark[0] if behind else mark[0] + base_out / K
	_reel.set_shader_parameter("spare", store() / K)
	_reel.set_shader_parameter("loose", _loose)
	_reel.set_shader_parameter("mark", mark[NB + NC * 2])
	for i in N:
		mark.append(lead - _at(i) / K)
	# 5. Back through the fist, up the inside of the arm and into his head.
	key.clear()
	var back := _shape(out, out)
	key.append(inv * p[N - 1])
	key.append(_H * (back + Vector3(0, 0, -0.10)))
	key.append(_H * (back + Vector3(0.012, -0.020, -0.165)))
	var clip := _F * Vector3(0.150, 0.285, 0.055)
	var turn := _H * (back + Vector3(0.02, -0.07, -0.165))
	key.append(_ease_(3, turn.lerp(_F * Vector3(0.160, 0.40, 0.055), 0.5), 0.01 * slack))
	key.append(clip)
	key.append(_F * Vector3(0.168, 0.14, 0.050))
	key.append(_F.origin + _axis * 0.170)
	key.append(_U * Vector3(0.150, 0.235, 0.0))
	var sock := _socket()
	var plugged := sock * Vector3(0, 0.12, 0)
	var rear := sock * Vector3(0, 0.20, 0)
	var front := _U * Vector3(0.10, 0.06, 0.0)
	var chest := _bone("Chest")
	front = front.lerp(chest * Vector3(-0.30, 0.17, 0.43), 0.7)
	key.append(_ease_(4, front, 0.02))
	# A round arch above the shoulder, so he can turn his head without kinking it.
	var aside_ := front - rear
	aside_.y = 0.0
	aside_ = aside_.normalized()
	key.append(_ease_(5, rear + aside_ * 0.21 + Vector3(0, -0.10, 0), 0.01))
	key.append(rear + aside_ * 0.10 + Vector3(0, 0.055, 0))
	key.append(rear)
	key.append(plugged)
	long = _smooth(key)
	var way_home := PackedVector3Array()
	for i in NH:
		way_home.append(_curve.sample_baked(long * (i + 1.0) / NH, true))
	# Round off anything tighter than the cable could bend.
	for n in 6:
		for i in range(3, NH - 3):
			way_home[i] = way_home[i] * 0.5 + (way_home[i - 1] + way_home[i + 1]) * 0.25
	for i in NH:
		line.append(way_home[i])
		mark.append(-long * (i + 1.0) / NH)
	# Carry one side vector along from the fist both ways, so the stripes never spin on the spot.
	var fist := NB + NC * 2 + NA
	for way in [1, -1]:
		var n := _H.basis.x
		var i := fist if way == 1 else fist - 1
		while i >= 0 and i < ALL:
			var d := (line[mini(i + 1, ALL - 1)] - line[maxi(i - 1, 0)]).normalized()
			n = (n - d * n.dot(d)).normalized()
			_pts[i] = Vector4(line[i].x, line[i].y, line[i].z, mark[i])
			_side[i] = Vector4(n.x, n.y, n.z, 1.0 if i >= NB + NC * 2 - 4 and i < NB + NC * 2 or not behind and i < NB - 1 else 0.0)
			i += way
	cable_mat.set_shader_parameter("pts", _pts)
	cable_mat.set_shader_parameter("side", _side)
	cable_mat.set_shader_parameter("radius", RC)

# Where the cable is after `s` has been wound on the back reel: turns so far, radius, sideways.
# The same sum is in shaders/reel_cable.gdshader.
static func _lay(s: float) -> Vector3:
	var r := WR
	var turns := 0.0
	var x := FIRST
	var way := -1.0
	for k in 3:
		var t := s / (TAU * r)
		if t <= PER or k == 2:
			return Vector3(turns + t, r - (0.0 if k == 0 else RISE * (1.0 - smoothstep(0.0, 0.2, t))), x + way * t * LAY)
		s -= PER * TAU * r
		turns += PER
		x += way * PER * LAY
		way = -way
		r += RISE
	return Vector3.ZERO

# The angle round the drum where the cable leaves for the eye.
static func _leave(r: float) -> float:
	return atan2(EY, EZ) + acos(r / Vector2(EY, EZ).length())

func _smooth(key: PackedVector3Array) -> float:
	_curve.clear_points()
	_curve.bake_interval = 0.045
	for i in key.size():
		var a := key[maxi(i - 1, 0)]
		var b := key[mini(i + 1, key.size() - 1)]
		var way := (b - a).normalized()
		_curve.add_point(key[i], -way * key[i].distance_to(a) * 0.34, way * key[i].distance_to(b) * 0.34)
	return _curve.get_baked_length()

# Where a straight line from `q` just touches a wheel at the origin (in its Z, Y plane).
static func _tangent(q: Vector3, r: float, way: float) -> float:
	var d := maxf(r * 1.02, Vector2(q.z, q.y).length())
	return atan2(q.y, q.z) + way * acos(r / d)
