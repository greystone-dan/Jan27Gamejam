extends Node3D
# The cable test room. One simulated cable (src/cable_sim.cpp) does everything: it runs from the
# base winch to the robot's back, and the loop he throws is the same cable out of his fist. What you
# see is what holds him, what wraps round the posts and what drags the crate.

const Robot := preload("res://scripts/robot_body.gd")
const Winch := preload("res://scripts/base_winch.gd")
const Arm := preload("res://cable_arm.gd")
const Sound := preload("res://sound.gd")
const Tube := preload("res://loop_tube.gd")
const Mouse := preload("res://mouse.gd")
const Shield := preload("res://shield.gd")
const Bullets := preload("res://bullets.gd")
const Waves := preload("res://waves.gd")
const Screen := preload("res://ui.gd")
const Things := preload("res://things.gd")
const Volt := preload("res://scripts/volt.gd")
const Moves := preload("res://moves.gd")   # the club, the rope gun and its tips

const R := 0.036                 # cable radius
const SEG := 0.17                # link length behind him
const LN := 72                   # points in the thrown loop
const REST := 1.25               # how much of it hangs between his hands when nothing is going on
const REACH := 8.0               # farthest throw
const START := Vector2(-8.6, 0.0)
const PIT := Rect2(2.2, -8.0, 2.8, 16.0)
const BODY_Y := 0.5
const FIST := 0.15                # his fist with the cable in it: this much room from a wall
const OVER_POST := 1.72          # how high the loop comes in
const OVER_CRATE := 0.92
const DUMMIES := [Vector2(-5.6, -5.9), Vector2(-3.6, -6.6), Vector2(-1.4, -5.6)]
const GRAB := 0.62               # seconds for his left hand to pull out the next loop after a hook shuts
const HAND_OVER := 0.44          # and for his right fist to take both strands
const HEAVE := 0.13             # seconds from the click to the loop leaving his hand
const SN := 24                   # points in the slack between his hands then
const CINCH := 0.24              # seconds to drop round it and close

# What can be tuned from the panel (Tab).
var tune := {"weight": 0.22, "stiffness": 0.25, "floor_grip": 10.0, "wrap_grip": 0.06, "walk": 4.3,
	"throw_time": 1.0, "reel": 3.2, "length": 26.0, "heavy_from": 90.0, "pack": 30.0, "club_stiff": 60.0,
	"look": 1.0, "cam_far": 4.4, "cam_up": 0.25, "cam_side": 0.85, "cam_fov": 58.0, "shake": 1.0}
const RANGES := {"look": [0.2, 3.0, "Camera: mouse speed"], "cam_far": [2.4, 10.0, "Camera: how far back"], "cam_up": [-0.3, 1.5, "Camera: how high"],
	"cam_side": [-1.2, 1.2, "Camera: over which shoulder"], "cam_fov": [40.0, 85.0, "Camera: field of view"], "shake": [0.0, 2.0, "Camera: shake on hits"], "weight": [0.06, 0.8, "Cable weight"], "stiffness": [0.0, 1.0, "Stiffness"], "floor_grip": [0.0, 20.0, "Floor drag"],
	"wrap_grip": [0.0, 0.4, "Grip on posts and corners"], "walk": [2.0, 6.0, "Walk speed"], "throw_time": [0.5, 2.0, "Throw: time in the air"],
	"reel": [1.0, 7.0, "Winch speed"], "length": [8.0, 40.0, "Cable on the base winch (m)"],
	"club_stiff": [5.0, 200.0, "Club: how little it sags"],
	"pack": [10.0, 50.0, "Cable in his pack, for loops (m)"]}

var sim: RefCounted
var me := 0                      # his body in the sim
var main_c := 0                  # the cable from the base
var loop_c := 1                  # the loop in his hand
const LOOPS := 4                 # one in his hand and up to three hooked to his belt
# Loops hooked to his belt, oldest first: {c: its cable in the sim, h: what it holds, len, open, t}.
# The last one on is the first one off, because it is all one cable.
var clips: Array = []
var crates: Array = []           # {body, node, home, y} and more, see things.gd
var things: Node3D               # targets and what can be thrown
var volt: Node3D                 # the current through the cable
var charged := false             # it is on
var tight := 0.0                 # above 0 he is tightening the cable, below it letting it out
var _eased := false              # what he let out stays out until he tightens again
var _room_env: Environment
var _squeeze := 0.0

var moves: Node3D
var shield: Node3D
var bullets: Node3D
var waves: Node
var robot: Node3D
var arm: Node3D
var winch: Node3D
var cam: Camera3D
var snd: Node
var posts: Array = []            # {p, r, top, ring}
var boxes: Array = []            # {rect, top}
var door := -1
var door_node: Node3D
var tubes: Array = []            # the clipped loops, drawn
var plate := Rect2(-9.6, 4.2, 2.0, 2.0)
var ring_mark: MeshInstance3D
var links: MultiMesh
var label: Label
var goals := {"wrap": false, "crate": false, "cross": false, "haul": false}

var state := ""                  # "", "draw", "fly", "hooked", "clip", "lie", "home"
var loop_len := REST
var hooked := {}                 # what the loop is round
var aim_dir := Vector2(1, 0)
var aim_at := Vector2(-6, 0)
var _e_was := false
var _e_down := 0.0
var _e_caught := false           # this press threw it, so letting go does not drop it
var _fly_t := 0.0
var _fly_time := 0.4
var _fly_from := Vector3.ZERO
var _fly_to := Vector3.ZERO
var _head := Vector3.ZERO
var _lie := 0.0
var _settle := 0.0
var _vel := Vector2.ZERO
var _turn := 0.0
var _wind := 0.0
var _spooling := 0.0 # how fast a clip's own spool is turning, m/s
var _haul := 0.0 # and what the reel in his arm is pulling
var _motor := 0.0 # what the base's winch is pulling, newtons, smoothed
var _drift := Vector2.ZERO        # the same, slower: where he goes over a second, not how he is tugged about
var _pace := 0.0 # his speed, smoothed
var _planted := true
var _stance := 1.0
var _open := 0.0                 # which way the loop's open side faces
var _slide := 0.0                # how far the cable has run round what it holds
var _clock := 0.0
var _dt := 1.0 / 60.0
var _load := 0.0                 # how hard the cable holds him back, newtons, smoothed
var _lug := Vector2.ZERO         # the pull on him, smoothed, for how he leans
var _near := 0.84
var _knock := 0.0                # a small jolt of the picture when something bites
var _was_out := 0.0
var _was_loop := 0.0
var _reel_speed := 0.0
var _strain := 0.0               # the hardest pull on either cable, newtons, smoothed
var _was_q := false
var _beat := 0
var _c_was := false
var _from := [Vector3.ZERO, Vector3.ZERO]  # where a loop taken off a clip was, from his feet
var _from_t := 1.0
var _grab := 1.0                 # below 1, his left hand is getting hold of the cable for the next loop
var _e_next := false             # he was told to throw before it was ready
# For melee. Set it, and his right fist takes both strands of the loop while the left hand draws back,
# holding the slack in between like the other half of a nunchuck. At in_one_hand 1 the folded loop is
# a club: two strands side by side, out of his right fist. Any normal throw needs both hands again.
var one_hand := false
var in_one_hand := 0.0
var slack_c := 0                 # that slack, in the sim
var slack_len := 0.9
var _hung := PackedVector3Array() # how the loop hung as it was thrown
var _clip_t := 0.0
var _drawn := 0.0                # how far back he has coiled for the throw, 0 to 1
var _power := 0.5                # how hard it is thrown, 0 to 1
var _free := 0.0                 # seconds his reel still runs free behind something he flung away
var _sling := {}                 # what was caught being flung, or him to a post: {i or at, v, t}
var _heave := 0.0                # above 0, he is throwing and the loop has not left yet
var mouse: RefCounted
var keys_shown := false
var screen: Control
var _ring_now := {}              # the points of the loop in the air, for its streaks
var _cinch := 0.0                # 0 as the loop drops over what it caught, 1 once it has closed

# A test can drive it: {"move": Vector2, "aim": Vector2 (a spot on the floor), "e": bool, "q": bool, "z": bool}
var bot = null

func _ready() -> void:
	sim = ClassDB.instantiate("CableSim")
	snd = Sound.new()
	add_child(snd)
	_room()
	_robot()
	mouse = Mouse.new()
	mouse.room = self
	_reset()
	_hud()

# ---------------- the room ----------------

func _mat(color: Color, rough := 0.85, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

func _mesh(mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = at
	n.material_override = mat
	add_child(n)
	return n

func _slab(rect: Rect2, top: float, bottom: float, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = Vector3(rect.size.x, top - bottom, rect.size.y)
	var c := rect.get_center()
	return _mesh(b, Vector3(c.x, (top + bottom) * 0.5, c.y), mat)

func _wall(rect: Rect2, top: float, mat: Material) -> MeshInstance3D:
	boxes.append({"rect": rect, "top": top})
	return _slab(rect, top, 0.0, mat)

func _room() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.030, 0.034, 0.044)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.47, 0.56)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_room_env = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, 34, 0)
	sun.light_energy = 0.4
	sun.light_color = Color(0.72, 0.79, 0.95)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	var floor_ := _mat(Color(0.17, 0.165, 0.155), 0.9)
	var wall := _mat(Color(0.2, 0.19, 0.18), 0.85)
	var steel := _mat(Color(0.32, 0.31, 0.3), 0.45, 0.8)
	# The floor, with the drop cut out of it. Tiles seams make distance easy to read.
	for part in [Rect2(-12, -8, PIT.position.x + 12, 16), Rect2(PIT.end.x, -8, 12 - PIT.end.x, 16)]:
		_slab(part, 0.0, -0.5, floor_)
	var seam := _mat(Color(0.09, 0.088, 0.085))
	for x in range(-12, 13, 2):
		if x < PIT.position.x or x > PIT.end.x:
			_slab(Rect2(x - 0.01, -8, 0.02, 16), 0.003, -0.01, seam)
	for z in range(-8, 9, 2):
		_slab(Rect2(-12, z - 0.01, PIT.position.x + 12, 0.02), 0.003, -0.01, seam)
		_slab(Rect2(PIT.end.x, z - 0.01, 12 - PIT.end.x, 0.02), 0.003, -0.01, seam)
	_slab(PIT, -3.2, -3.4, _mat(Color(0.03, 0.01, 0.005)))
	var warn := _mat(Color(0.75, 0.5, 0.05), 0.6, 0.0, 0.35)
	_slab(Rect2(PIT.position.x - 0.12, -8, 0.1, 16), 0.012, -0.05, warn)
	_slab(Rect2(PIT.end.x + 0.02, -8, 0.1, 16), 0.012, -0.05, warn)
	# Outer walls: low at the front so they never hide him.
	_wall(Rect2(-12.5, -8.5, 25, 0.5), 2.2, wall)
	_wall(Rect2(-12.5, 8.0, 25, 0.5), 0.5, wall)
	_wall(Rect2(-12.5, -8.0, 0.5, 16), 1.4, wall)
	_wall(Rect2(12.0, -8.0, 0.5, 16), 1.4, wall)
	# However low they look, neither he nor the cable goes over them.
	for b in boxes:
		b.top = 4.0
	# A wall end to wrap round, and low cover the cable rides over.
	_wall(Rect2(-5.4, 2.4, 0.5, 5.6), 1.6, wall)
	_wall(Rect2(-2.4, -4.6, 2.4, 0.6), 0.55, steel)
	# The locked bay: the plate opens it.
	_wall(Rect2(-12.0, -4.6, 2.6, 0.4), 1.8, wall)
	_wall(Rect2(-7.8, -8.0, 0.4, 3.8), 1.8, wall)
	boxes.append({"rect": Rect2(-9.4, -4.55, 1.6, 0.3), "top": 1.8})
	door = boxes.size() - 1
	door_node = _slab(boxes[door].rect, 1.8, 0.0, _mat(Color(0.35, 0.18, 0.08), 0.5, 0.6))
	_slab(plate, 0.05, -0.02, _mat(Color(0.05, 0.26, 0.18), 0.5, 0.3, 0.25))
	for p in [[Vector2(-6.6, -2.6), 0.22], [Vector2(-3.4, -1.0), 0.22], [Vector2(-2.8, 2.6), 0.22], [Vector2(0.9, -3.0), 0.22],
			[Vector2(7.4, 0.2), 0.24], [Vector2(8.6, -5.0), 0.24]]:
		var cyl := CylinderMesh.new()
		cyl.top_radius = p[1]
		cyl.bottom_radius = p[1] * 1.15
		cyl.height = 1.5
		var stem := _mesh(cyl, Vector3(p[0].x, 0.75, p[0].y), steel)
		var cap := CylinderMesh.new()
		cap.top_radius = p[1] * 1.5
		cap.bottom_radius = p[1] * 1.5
		cap.height = 0.07
		var ring := _mesh(cap, Vector3(p[0].x, 1.52, p[0].y), _mat(Color(0.5, 0.29, 0.05), 0.5, 0.3, 0.25))
		posts.append({"p": p[0], "r": p[1], "top": 1.55, "ring": ring, "see": [stem, ring]})
	for l in [[Vector3(-9, 3.4, 0), Color(1.0, 0.72, 0.4), 2.2], [Vector3(-3.5, 3.6, -3), Color(0.55, 0.7, 1.0), 1.5],
			[Vector3(-3, 3.2, 5), Color(0.4, 1.0, 0.75), 1.0], [Vector3(3.6, 0.2, 0), Color(1.0, 0.25, 0.08), 2.4],
			[Vector3(8.5, 3.2, 0), Color(1.0, 0.75, 0.45), 2.6], [Vector3(-10, 2.4, -6.4), Color(1.0, 0.9, 0.3), 1.6]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = 8.0
		add_child(o)
	var box := BoxMesh.new()
	box.size = Vector3(0.75, 0.6, 0.75)
	var band := BoxMesh.new()
	band.size = Vector3(0.78, 0.09, 0.78)
	for home in [Vector2(-1.2, 4.6), Vector2(0.6, -6.2)]:
		var n := _mesh(box, Vector3.ZERO, _mat(Color(0.34, 0.24, 0.12), 0.7, 0.2))
		var b := MeshInstance3D.new()
		b.mesh = band
		b.material_override = steel
		b.position.y = 0.14
		n.add_child(b)
		crates.append({"node": n, "home": home, "body": crates.size() + 1, "y": 0.0, "stand": 0.3, "kilos": 40.0, "tall": 0.62, "wide": 0.46, "over": OVER_CRATE, "round": 0.52, "open": 0.72})
	# Practice robots: they rock on their stands when hit. They are caught and dragged like the crates.
	var kit: Node = (load("res://assets/tips/dummy.glb") as PackedScene).instantiate()
	for home in DUMMIES:
		var n := Node3D.new()
		for part in ["Base", "Body"]:
			var b := MeshInstance3D.new()
			b.mesh = (kit.get_node(part) as MeshInstance3D).mesh
			b.position.y = 0.2 if part == "Body" else 0.0
			n.add_child(b)
		add_child(n)
		crates.append({"node": n, "home": home, "body": crates.size() + 1, "y": 0.0, "stand": 0.0, "kilos": 34.0, "tall": 1.32, "wide": 0.30, "over": 1.5, "round": 0.36, "open": 0.55, "push": 30.0, "tip": Vector2.ZERO, "tip_v": Vector2.ZERO})
	things = Things.new()
	things.room = self
	add_child(things)
	things.make((kit.get_node("Base") as MeshInstance3D).mesh, (kit.get_node("Body") as MeshInstance3D).mesh)
	kit.free()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.36
	tor.outer_radius = 0.42
	ring_mark = _mesh(tor, Vector3.ZERO, _mat(Color(1.0, 0.8, 0.2), 1.0, 0.0, 1.5))
	ring_mark.visible = false
	for i in LOOPS - 1:
		var tube := Tube.new(LN + 3 + Arm.TAIL)
		tube.visible = false
		add_child(tube)
		tubes.append(tube)

# ---------------- the robot and his cable ----------------

func _robot() -> void:
	robot = Robot.make(false, true)
	add_child(robot)
	robot.position = Vector3(START.x, 0, START.y)
	arm = Arm.on(robot)
	arm.total = tune.length
	arm.behind = true
	robot.hand_room = _hand_room
	winch = Winch.fit(arm, false, true)
	winch.position = Vector3(-11.2, 0, 0)
	winch.rotation.y = PI / 2.0
	add_child(winch)
	moves = Moves.on(self)
	add_child(moves)
	shield = Shield.on(self)
	add_child(shield)
	bullets = Bullets.new()
	bullets.room = self
	add_child(bullets)
	waves = Waves.new()
	waves.room = self
	add_child(waves)
	volt = Volt.new()
	volt.cable = arm.cable_mat
	add_child(volt)
	cam = Camera3D.new()
	cam.fov = 44.0
	add_child(cam)
	var lamp := SpotLight3D.new()
	lamp.name = "Lamp"
	lamp.spot_range = 11.0
	lamp.spot_angle = 34.0
	lamp.light_energy = 2.6
	lamp.light_color = Color(1.0, 0.85, 0.62)
	lamp.shadow_enabled = true
	add_child(lamp)
	links = MultiMesh.new()
	links.transform_format = MultiMesh.TRANSFORM_3D
	links.use_custom_data = true
	var hose := CylinderMesh.new()
	hose.top_radius = R
	hose.bottom_radius = R
	hose.height = 1.0
	hose.radial_segments = 8
	hose.rings = 1
	hose.cap_top = false
	hose.cap_bottom = false
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/cord.gdshader")
	hose.material = skin
	links.mesh = hose
	links.instance_count = 520
	links.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.multimesh = links
	n.custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 12, 60))
	add_child(n)

# He fell down the drop: hauled back to the base, and the room is as he left it.
func _fell() -> void:
	_reset(true)
	wound(30.0)
	snd.once("thump", 0.0, 0.8)

func _reset(keep := false) -> void:
	var was := crates.map(func(c: Dictionary) -> Vector3: return sim.body_pos(c.body)) if keep else []
	sim.clear()
	sim.add_hole(PIT)
	for b in boxes:
		sim.add_box(b.rect, b.top)
	for p in posts:
		sim.add_post(p.p, p.r, p.top)
	me = sim.add_body(Vector3(START.x, BODY_Y, START.y), 60.0, 0.34, 40.0)
	for i in crates.size():
		var c: Dictionary = crates[i]
		c.body = sim.add_body(was[i] if keep else Vector3(c.home.x, 0.35, c.home.y), c.kilos, c.wide, 12.0)
		c.y = 0.0
		sim.set_body_limits(c.body, 4000.0, 4.5 if not c.has("tip") else 7.0)
		sim.set_body_solid(c.body, c.tall)
	bullets.reset()
	if not keep:
		power = 0
		things.reset()
		waves.reset()
		hull = HULL
	_down = 0.0
	robot.fallen = false
	sim.set_body_torso(me, 0.35, 1.5, 0.24)
	sim.set_body_limits(me, 8000.0, 6.0)
	robot.position = Vector3(START.x, 0, START.y)
	robot.drive(0.016, Vector2.ZERO, aim_dir)
	arm.strands = PackedVector3Array()
	arm.tail = PackedVector3Array()
	arm.loop_len = arm.CARRY
	arm.set_mode("")
	arm.drive(0.0)
	arm.total = float(tune.length)
	arm.base_out = 2.5
	winch.drive(0.0)
	# The cable starts laid from the base to his back, with a lazy curve of slack.
	var from: Vector3 = arm.base
	var to: Vector3 = arm.clamp_at()
	var length := from.distance_to(to) * 1.08 + 0.5
	var count := ceili(length / SEG)
	var line := PackedVector3Array()
	for i in count + 1:
		var u := float(i) / count
		var q := from.lerp(to, u)
		q.z += sin(u * PI * 2.0) * 0.3
		q.y = maxf(R, lerpf(from.y, to.y, u) - sin(u * PI) * 1.1)
		line.append(q)
	main_c = sim.add_chain(line, length, SEG, true)
	sim.pin(main_c, 0, from)
	sim.tie(main_c, -1, me, to - Vector3(START.x, BODY_Y, START.y))
	line.resize(LN)
	for i in LN:
		line[i] = Vector3(START.x, 1.0, START.y)
	clips.clear()
	for i in LOOPS:
		loop_c = sim.add_chain(line, 1.0, 1.0 / (LN - 1), false)
		sim.set_active(loop_c, false)
	line.resize(SN)
	slack_c = sim.add_chain(line, 1.0, 1.0 / (SN - 1), false)
	sim.set_active(slack_c, false)
	_feel()
	moves.reset()
	_grab = 1.0
	_e_next = false
	one_hand = false
	in_one_hand = 0.0
	arm.one = 0.0
	arm.slack = PackedVector3Array()
	arm.grab = 1.0
	_new_loop()
	_vel = Vector2.ZERO
	_drift = Vector2.ZERO
	# Let everything hang and settle before he can be seen or moved.
	for i in 50:
		sim.tie(main_c, -1, me, arm.clamp_at() - Vector3(START.x, BODY_Y, START.y))
		sim.pin(main_c, 0, arm.base)
		_in_hand(Vector2(START.x, START.y), Vector3.ZERO)
		sim.step(1.0 / 60.0)
		sim.set_body(me, Vector3(START.x, BODY_Y, START.y))
		arm.base_out = sim.get_length(main_c)
		robot.drive(1.0 / 60.0, Vector2.ZERO, aim_dir)
		winch.drive(1.0 / 60.0)
		arm.strands = sim.points(loop_c)
		arm.drive(1.0 / 60.0)

func _feel() -> void:
	sim.set_feel(14.0, 4.0, tune.floor_grip, tune.wrap_grip, tune.stiffness, tune.weight)

# ---------------- every step ----------------

func _input_now() -> Dictionary:
	if bot != null:
		if not bot.has("L"):
			if _tapped:
				bot = bot.duplicate()
				bot["l"] = true
				_tapped = false
			return bot
		# A test holding the mouse: L, R, M (the wheel pressed), wheel, and moved, in pixels this frame.
		var b: Dictionary = bot.duplicate()
		b.merge(mouse.read(b.L or _tapped, b.R, b.get("M", false), b.get("wheel", 0), b.get("moved", Vector2.ZERO), b.aim, _dt), true)
		if not b.has("tight"):
			b["tight"] = mouse.winding
		b["wheel"] = 0
		bot["wheel"] = 0
		b["dodge"] = b.get("dodge", false) or _hopped
		_tapped = false
		_hopped = false
		return b
	var move := Vector2(
		float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)) - float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)),
		float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)))
	# Forward is the way he looks.
	move = move.rotated(-look_yaw)
	var have: bool = has_mouse()
	var out: Dictionary = mouse.read(have and not _took and (_tapped or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)), have and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),
		have and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE), _wheel, _moved, _looks_at(), _dt)
	_wheel = 0
	_tapped = false
	_moved = Vector2.ZERO
	out.merge({"move": move.limit_length(1.0), "q": Input.is_physical_key_pressed(KEY_Q), "z": Input.is_physical_key_pressed(KEY_Z), "spool": _spool_keys()})
	# The keys for the loop still work beside the mouse.
	out["tight"] = float(Input.is_physical_key_pressed(KEY_R)) - float(Input.is_physical_key_pressed(KEY_T))
	if out.tight == 0.0:
		out["tight"] = mouse.winding
	out["guard"] = Input.is_physical_key_pressed(KEY_F) or have and (Input.is_mouse_button_pressed(MOUSE_BUTTON_XBUTTON1) or Input.is_mouse_button_pressed(MOUSE_BUTTON_XBUTTON2))
	out["volt"] = Input.is_physical_key_pressed(KEY_V)
	out["run"] = Input.is_physical_key_pressed(KEY_SHIFT)
	out["dodge"] = Input.is_physical_key_pressed(KEY_SPACE)
	out.e = out.e or Input.is_physical_key_pressed(KEY_E)
	out.c = out.c or Input.is_physical_key_pressed(KEY_B)
	return out

var _wheel := 0
var _moved := Vector2.ZERO
var _free_mouse := false         # Esc gave it back to the player
var _took := false               # the click that took it again is not a swing
func has_mouse() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

var _hopped := false             # the same for Space
var _tapped := false             # left went down since the last frame, however briefly
func _unhandled_input(event: InputEvent) -> void:
	if bot != null:
		return
	if event is InputEventMouseMotion and has_mouse():
		_moved += event.relative
		var by: Vector2 = 0.0023 * float(tune.look) * mouse.looks()
		look_yaw = wrapf(look_yaw - event.relative.x * by.x, -PI, PI)
		look_pitch = clampf(look_pitch + event.relative.y * by.y * (-0.8 if flipped else 0.8), 0.10, 1.25)
	elif event is InputEventMouseButton and event.pressed:
		if not has_mouse():
			if event.button_index == MOUSE_BUTTON_LEFT and not panel.visible:
				_free_mouse = false
				_took = true
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_tapped = true
		elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			var way := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			if event.ctrl_pressed or event.alt_pressed:
				tune.cam_far = clampf(tune.cam_far + 0.4 * way, 2.4, 10.0)
			else:
				_wheel += way

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_free_mouse = true

# The game has the mouse unless the panel is open, or he pressed Esc. A browser gives it only on a click.
func _keep_mouse() -> void:
	if bot != null or DisplayServer.get_name() == "headless":
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_took = false
	var want := not _free_mouse and not panel.visible
	if want and not has_mouse() and not OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif not want and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# What the cross in the middle of the screen is on, on the floor.
const CROSS := Vector2(0.5, 0.42)
func _looks_at() -> Vector2:
	var m := get_viewport().get_visible_rect().size * CROSS
	var o := cam.project_ray_origin(m)
	var d := cam.project_ray_normal(m)
	var here := pos()
	var ahead := Vector2(sin(look_yaw), cos(look_yaw))
	if d.y < -0.03:
		var hit := o + d * (o.y - 0.6) / -d.y
		var at := Vector2(hit.x, hit.z)
		if (at - here).dot(ahead) > 0.9:
			return here + (at - here).limit_length(14.0)
		return here + ahead * 0.9
	return here + ahead * 14.0

func sim_gravity() -> float:
	return 14.0

# Each clip has its own spool: hold its number to wind that loop in, with Shift to let it out.
func _spool_keys() -> Array:
	var way := -1.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	return [KEY_1, KEY_2, KEY_3].map(func(k): return way if Input.is_physical_key_pressed(k) else 0.0)

func pos() -> Vector2:
	var p: Vector3 = sim.body_pos(me)
	return Vector2(p.x, p.z)

# Every drawn frame, not 60 times a second, so it is as smooth as the screen it is on.
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_keep_mouse()
	if _still > 0.0:
		# A blow has just landed: the world holds its breath, only the picture shakes.
		_still -= delta
		if bot != null:
			_tapped = _tapped or bot.get("L", bot.get("l", false))
			_hopped = _hopped or bot.get("dodge", false)
		else:
			_hopped = _hopped or Input.is_physical_key_pressed(KEY_SPACE)
		things.shudder()
		_shake(delta)
		return
	_clock += delta
	_dt = delta
	var inp := _input_now()
	aim_at = inp.aim
	tight = inp.get("tight", 0.0)
	if inp.get("volt", false) and not _v_was:
		charge_up(not charged)
	_v_was = inp.get("volt", false)
	if _down > 0.0:
		# On the floor he can only hold on.
		_down -= delta
		if inp.get("dodge", false) and _down < 0.75 and _down > 0.25:
			_down = 0.25 # Space, and he rolls to his feet
		_reel_in = _reel_in.lerp(Vector2.ZERO, 1.0 - exp(-delta * 4.5))
		if _down <= 0.25:
			robot.fallen = false
		for k in ["l", "r", "e", "c", "dodge", "haul", "drop", "guard"]:
			inp[k] = false
		inp.erase("fling")
		inp["move"] = Vector2.ZERO
	_tighten(inp, delta)
	var here := pos()
	if not moves.locks_aim():
		_face(here, delta)
	shield.step(inp, delta)
	if not moves.step(inp, delta):
		_throwing(inp, delta)
	_change_over(delta)

	# What the cable pulls back with, he feels: dragging a lot of it, or a crate, he slows and leans.
	var drag: float = sim.body_pull(me) * maxf(0.0, -Vector2(sim.body_pull_dir(me).x, sim.body_pull_dir(me).z).dot(inp.move))
	_load = lerpf(_load, drag, 1.0 - exp(-delta * 4.0))
	var slow := lerpf(1.0, 0.55, smoothstep(float(tune.heavy_from), float(tune.heavy_from) * 6.0, _load))
	_running = inp.get("run", false) and inp.move.length() > 0.3 and not moves.busy() and _down <= 0.0
	_pelt = move_toward(_pelt, 1.0 if _running and state in ["", "hooked", "lie", "home"] else 0.0, delta * 6.0)
	var walk: Vector2 = inp.move * float(tune.walk) * lerpf(1.0, 1.7, _pelt) * slow * (0.15 if _heave > 0.0 or state == "fly" and _fly_t < 0.16 else 0.8 if state == "draw" else 1.0)
	# Held fast, he strains and creeps instead of charging and bouncing off the end of the cable.
	if walk.length() > 0.1:
		var gains := maxf(0.0, _drift.dot(walk.normalized())) * 1.3 + 0.25
		walk = walk.limit_length(lerpf(walk.length(), minf(walk.length(), gains), smoothstep(float(tune.heavy_from) * 4.0, float(tune.heavy_from) * 12.0, _load)))
	walk = moves.walk(walk * lerpf(1.0, 0.6, shield.up), delta)
	if inp.has("fling"):
		_fling(inp.fling)
	walk = _slung(walk, delta)
	if _down > 0.0:
		walk = _reel_in
	sim.drive_body(me, walk)
	# Hauling something loose, he digs his heels in.
	# Over the drop his feet have nothing to push on.
	sim.set_body_push(me, 260.0 if _sling.has("at") else 4.0 if PIT.grow(-0.15).has_point(here) else 260.0 if moves._dash_t > 0.0 else 150.0 if moves.busy() else 110.0 if _hauls_crate() else 40.0 if inp.q else 75.0)
	_base_winch(inp, delta)
	_was_q = inp.q

	# Tie the cable to where his hand and back are now.
	var at := Vector3(here.x, BODY_Y, here.y)
	var shift := Vector3(here.x - robot.position.x, 0, here.y - robot.position.z)
	sim.tie(main_c, -1, me, _clear(here, arm.clamp_at() + shift) - at)
	sim.pin(main_c, 0, arm.base)
	_in_hand(here, shift)
	if arm.slack.size() > 0:
		sim.tie(slack_c, 0, me, _clear(here, arm.fist_back() + shift) - at)
		sim.tie(slack_c, -1, me, _clear(here, arm.left() + shift) - at)
	_hold_clips(here, at, shift, inp.get("spool", [0.0, 0.0, 0.0]), delta)
	if moves.busy():
		moves.hold(at, shift)
	sim.step(delta)
	_after(delta, walk)

var _v_was := false
var _pelt := 0.0                 # how much of a run he is at

var _still := 0.0                # above 0, all of it stands still

func stop(long: float) -> void:
	_still = maxf(_still, long)

# ---------------- run, trip, fall ----------------

var _down := 0.0                 # above 0, he lies on the floor
var _reel_in := Vector2.ZERO     # the speed he fell with
var _running := false
var _was_quick := Vector2.ZERO
var falls := 0

func is_down() -> bool:
	return _down > 0.0

func _dash_left() -> float:
	return moves._dash_t

# A tight cable at his shins, or the end of his own at a run, has his feet from under him.
func _watch_your_step(here: Vector2, delta: float) -> void:
	var v := _vel
	if _down <= 0.0 and _pelt > 0.5 and v.length() > 3.1 and not moves.anchored() and _sling.is_empty() and robot.position.y > -0.05 and not PIT.has_point(here):
		var over: Vector2 = things._snag(-1, here, v)
		if over != Vector2.ZERO:
			fall(over, v)
	# Run out of cable: it pulls him back off his feet.
	if _down <= 0.0 and _was_quick.length() > 4.1 and sim.get_length(main_c) >= float(tune.length) - 0.1 and sim.tension_at(main_c, false) > 900.0 and v.length() < _was_quick.length() * 0.72:
		fall(-_was_quick.normalized(), -_was_quick * 0.25)
	_was_quick = v if v.length() > _was_quick.length() else _was_quick.lerp(v, 1.0 - exp(-delta * 6.0))

func fall(way: Vector2, speed: Vector2) -> void:
	if _down > 0.0:
		return
	falls += 1
	_down = 1.15
	_reel_in = speed.limit_length(6.0)
	_was_quick = Vector2.ZERO
	robot.fallen = true
	robot._tip.y += way.dot(Vector2(sin(robot.yaw), cos(robot.yaw))) * 5.0
	if moves.mode in ["club", "shoot"]:
		moves._away()
	if state == "draw":
		_stow()
	_knock = 1.5
	snd.once("bite", -3.0, 0.5)
	snd.once("boom", -12.0, 1.2)
	moves.bang.dust(robot.position + Vector3(way.x, 0.1, way.y) * 0.5, 0.6, 12)
	moves.bang.sparks(robot.position + Vector3(way.x, 0.2, way.y) * 0.6, Vector3(way.x, 0.5, way.y), 0.7)

# A runner's blow: it knocks him back, and over if he was running.
func struck(way: Vector2, by := -1, hard := 14.0) -> void:
	if _down > 0.0:
		return
	if shield.stops(-way):
		shield.take(-way, 1.0)
		jolt(way, 0.35)
		if by >= 0:
			things.stagger(by, -way)
			if shield.fresh():
				# Just in time: it goes right back up its arm.
				stop(0.13)
				jolt(-way, 0.5)
				things.say_at(shield.middle() + Vector3.UP * 0.5, "PARRY")
				snd.once("ring", 2.0, 1.0)
				moves.bang.hit(shield.middle(), Vector3(-way.x, 0.2, -way.y), true)
				things.trip(by, -way)
				things.hurt(by, 15.0, Vector3(-way.x, 0, -way.y), shield.middle(), false)
				give_edge()
		return
	wound(hard)
	stop(0.05)
	jolt(way, 0.5)
	snd.once("thump", 0.0, 0.9)
	snd.once("crunch", -5.0, 1.1)
	_knock = 1.3
	snd.once("bite", -2.0, 0.6)
	moves.bang.sparks(robot.position + Vector3(-way.x * 0.3, 1.0, -way.y * 0.3), Vector3(-way.x, 0.4, -way.y), 1.0)
	if _vel.length() > 4.3 or hard > 20.0:
		fall(way, way * 5.0)
	else:
		sim.kick_body(me, Vector3(way.x, 0, way.y) * 5.5)
		robot._tip.y -= way.dot(Vector2(sin(robot.yaw), cos(robot.yaw))) * -3.0

# What he can take. It comes back when he is left alone, and with none left he goes down.
const HULL := 100.0
var hull := HULL
var _hurt_at := -9.0
func wound(much: float) -> void:
	_hurt_at = _clock
	hull -= much
	if hull <= 0.0 and _down <= 0.0:
		hull = HULL
		chain = 0
		waves.beaten()
		fall(-aim_dir, -aim_dir * 3.0)
		_down = 2.2

# After a parry, or a dash out from under a blow, his next ones hit harder for a moment.
var edge := 0.0
func give_edge() -> void:
	edge = 1.8

func dodged() -> void:
	if edge > 1.3:
		return
	stop(0.09)
	things.say_at(robot.position + Vector3.UP * 2.0, "DODGED")
	snd.once("ring", -4.0, 1.4)
	give_edge()

# Blows landed one after another. Each makes the next a little harder, up to half as much again.
var chain := 0
var chain_t := 0.0
# Every hit winds him up. Full, his next big blow (held) lets it all out at once.
const FULL := 12
const BLAST := 4.2               # how far that reaches
var power := 0
func let_loose(at: Vector3) -> void:
	power = 0
	stop(0.2)
	jolt(aim_dir, 1.2)
	snd.once("boom", 2.0, 0.6)
	snd.once("zap", 0.0, 0.6)
	moves.bang.flash(at + Vector3.UP * 0.6, Color(0.5, 0.75, 1.0), 10.0, 9.0, 0.45)
	for k in 10:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 10.0)
		volt.burst(at + out * 0.9 + Vector3.UP * 0.1, out, 1.0)
		moves.bang.dust(Vector3(at.x, 0.12, at.z) + out * 1.6, 0.9, 4, out * 1.5)
	for i in crates.size():
		var c: Dictionary = crates[i]
		if not things.alive(c):
			continue
		var p: Vector3 = sim.body_pos(c.body)
		var d := Vector3(p.x - at.x, 0, p.z - at.z)
		if d.length() > BLAST:
			continue
		var way := d.normalized() if d.length() > 0.05 else Vector3(aim_dir.x, 0, aim_dir.y)
		var k := 1.0 - 0.5 * d.length() / BLAST
		knock_loose(c)
		sim.kick_body(c.body, way * 9.0 * k)
		things.pop(c, 3.6 * k)
		things.trip(i, Vector2(way.x, way.z))
		things.hurt(i, 130.0 * k, way, Vector3(p.x, 0.7, p.z), false)

func landed() -> void:
	chain += 1
	chain_t = 2.2
	if power < FULL:
		power += 1
		if power == FULL:
			snd.once("zap", -2.0, 0.8)
			volt.burst(arm.fist(), Vector3.UP, 1.0)
			things.say_at(robot.position + Vector3.UP * 2.1, "FULL")

func chained() -> float:
	return 1.0 + 0.025 * minf(20.0, chain) + (0.5 if edge > 0.0 else 0.0)

# One of them is done for.
func killed(c: Dictionary, at: Vector3) -> void:
	stop(0.12)
	jolt(aim_dir, 0.45)
	if c.has("rig"):
		hull = minf(HULL, hull + 10.0)
	waves.lost_one(c)

# A bullet: a knock, not enough to throw him.
func hit_by(way: Vector2, at: Vector3) -> void:
	wound(Bullets.HURT)
	_knock = maxf(_knock, 0.7)
	snd.once("bite", -7.0, 1.1)
	moves.bang.sparks(at, Vector3(-way.x, 0.3, -way.y), 0.5)
	sim.kick_body(me, Vector3(way.x, 0, way.y) * 0.8)
	robot._tip.y += way.dot(Vector2(sin(robot.yaw), cos(robot.yaw))) * 0.9

# The spot on the floor he looks at.
func look_to() -> Vector2:
	return aim_at if bot != null else _looks_at()

func charge_up(on: bool) -> void:
	charged = on
	snd.once("zap", -4.0 if on else -12.0, 1.0 if on else 0.6)
	if on:
		volt.burst(arm.fist(), Vector3.UP, 0.7)

# R takes cable in, T lets it out, whatever it is round just now: what he caught, what hangs from his
# belt, or with neither the loop in his hands and the club made of it.
func _tighten(inp: Dictionary, delta: float) -> void:
	_squeeze = maxf(0.0, _squeeze - delta * 3.0)
	if tight > 0.0:
		_eased = false
	if caught().is_empty():
		_eased = false
	if tight == 0.0:
		return
	if state == "hooked":
		if tight > 0.0:
			inp["haul"] = true
			_crush(delta)
		else:
			_eased = true
			loop_len = minf(loop_len + 1.6 * float(tune.reel) * delta, float(tune.pack) - _clipped_out())
	elif moves.mode == "stuck":
		if tight > 0.0:
			inp["r"] = true
	elif moves.mode in ["", "club"] and state == "" and clips.is_empty():
		# With nothing on it he takes the club out, so it is seen to get longer or shorter.
		moves.take_out()
		moves.club = clampf(moves.club - tight * 1.8 * delta, 1.7, 5.2)
	elif not clips.is_empty():
		var s: Array = inp.get("spool", [0.0, 0.0, 0.0])
		inp["spool"] = s.map(func(k): return k if k != 0.0 else tight)

# Wound in as far as it goes, the loop bites into what it holds.
func _crush(delta: float) -> void:
	if hooked.get("kind", "") != "crate" or _cinch < 1.0:
		return
	_squeeze = minf(1.0, _squeeze + delta * 4.5)
	var c: Dictionary = crates[hooked.i]
	if c.has("tip_v"):
		c.tip_v += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 2.5 * _squeeze
	_bite += delta
	if _bite > 0.3:
		_bite = 0.0
		var p := _spot(hooked)
		moves.bang.sparks(p + Vector3(randf_range(-0.3, 0.3), 0.3, 0.3), Vector3.UP, 0.25)
		things.hurt(hooked.i, 9.0, Vector3.UP, p + Vector3.UP * 0.3, false)
var _bite := 0.0

# What he holds on a live cable takes the current all the time.
func _current(delta: float) -> void:
	var line: PackedVector3Array = sim.points(loop_c)
	volt.out = loop_len
	volt.floor_at = 0.0
	var metal := []
	for c in crates:
		if things.alive(c) and c.node.position.distance_to(robot.position) < 4.0:
			metal.append(c.node.position + Vector3.UP * float(c.tall) * 0.5)
	volt.metal = metal
	volt.drive(delta, line if charged else PackedVector3Array(), moves.mode == "club" and moves.combo.busy() or state == "fly", cam)
	_room_env.glow_enabled = volt.power > 0.01
	_room_env.glow_intensity = 0.7 * volt.power
	for t in tubes:
		t._mat.set_shader_parameter("volt", volt.power * 0.9)
		t._mat.set_shader_parameter("volt_run", volt._flow)
	(links.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("volt", volt.power)
	(links.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("volt_run", volt._flow)
	snd.hum("buzz_loop", volt.power * (1.0 if moves.combo.busy() else 0.5), 1.0, -17.0, delta)
	if not charged:
		return
	_shock_t -= delta
	if _shock_t > 0.0:
		return
	_shock_t = 0.45
	var on := []
	if caught().has("i"):
		on.append(caught().i)
	for k in clips:
		if k.h.kind == "crate":
			on.append(k.h.i)
	for i in on:
		var p: Vector3 = sim.body_pos(crates[i].body)
		things.hurt(i, 7.0, Vector3.UP, Vector3(p.x, crates[i].y + float(crates[i].tall) * 0.6, p.z))
var _shock_t := 0.0

# A loop off his belt, wherever it is in the row, because what it held is gone.
func unhook(kind: String, i: int) -> void:
	for n in range(clips.size() - 1, -1, -1):
		if clips[n].h.kind == kind and clips[n].h.i == i:
			sim.set_active(clips[n].c, false)
			clips.remove_at(n)
			arm.clipped = clips.size()
			snd.once("let_go", -8.0)

# Hit or flung hard, a thing may go faster than the cable would ever drag it, and slides on a little.
func knock_loose(c: Dictionary) -> void:
	c["loose"] = 0.55 if not c.has("small") else 1.1
	sim.set_body_limits(c.body, 4000.0, 16.0 if not c.has("small") else 24.0)

# What is on his cable: {"i": which crate or robot} or {"at": a spot that will not move}, or nothing.
func caught() -> Dictionary:
	if state in ["hooked", "clip"]:
		return {"i": hooked.i} if hooked.kind == "crate" else {"at": posts[hooked.i].p}
	return moves.caught()

# He puts his back into it. What he holds goes the way he pulls, as far as the cable lets it.
# Something that will not move, he goes to it instead.
func _fling(by: Vector2) -> void:
	var it := caught()
	if it.is_empty():
		return
	var hard := by.length()
	_knock = 0.6 + hard
	snd.once("throw", -2.0, 1.1 - 0.3 * hard)
	if it.has("at"):
		var far: float = pos().distance_to(it.at)
		var quick := lerpf(9.0, 20.0, hard)
		_sling = {"at": it.at, "v": quick, "t": far / quick + 0.25}
		return
	var c: Dictionary = crates[it.i]
	if c.has("small"):
		_hurl(it.i, by, hard)
		return
	_sling = {"i": it.i, "v": by.normalized() * lerpf(5.0, 15.0, hard), "t": 0.24 + 0.1 * hard}
	var b: Vector3 = sim.body_pos(c.body)
	_free = 0.8 if by.dot(pos() - Vector2(b.x, b.z)) < 0.3 * hard * pos().distance_to(Vector2(b.x, b.z)) else 0.0
	if c.has("tip_v"):
		c.tip_v -= by.normalized() * 7.0 * hard

# Small things leave the cable: he whips them round and the loop opens. What stands close to that line is
# what he means.
func _hurl(i: int, by: Vector2, hard: float) -> void:
	var c: Dictionary = crates[i]
	var b: Vector3 = sim.body_pos(c.body)
	var from := Vector2(b.x, b.z)
	var way := by.normalized()
	var best := 0.24
	var far := 6.0
	for k in crates.size():
		if k == i or not crates[k].has("hp") or not things.alive(crates[k]):
			continue
		var q: Vector3 = sim.body_pos(crates[k].body)
		var d := Vector2(q.x, q.z) - from
		var off := absf(d.angle_to(by.normalized()))
		if off < best and d.length() > 0.6 and d.length() < 12.0:
			best = off
			way = d.normalized()
			far = d.length()
	var quick := lerpf(11.0, 23.0, hard)
	_sling = {"i": i, "v": way * quick, "t": 0.11, "free": clampf(14.0 * far / quick * 0.5 - 0.3, 1.6, 4.2)}
	_free = 0.5

func _slung(walk: Vector2, delta: float) -> Vector2:
	_free = maxf(0.0, _free - delta)
	if _sling.is_empty():
		return walk
	_sling.t -= delta
	if _sling.has("free") and _sling.t <= 0.0 and not caught().is_empty():
		var c: Dictionary = crates[_sling.i]
		var v: Vector2 = _sling.v
		var now: Vector3 = sim.body_velocity(c.body)
		if state == "hooked":
			_drop()
		else:
			moves.let_go()
		sim.set_ghost(loop_c, true) # the loop opens clear of it
		knock_loose(c)
		sim.kick_body(c.body, Vector3(v.x - now.x, 0, v.y - now.z))
		things.pop(c, _sling.free)
		c["last_t"] = 0.0
		_knock = 0.9
		snd.once("throw", 0.0, 0.8)
		_sling = {}
		return walk
	if caught().is_empty() or _sling.t <= 0.0:
		_sling = {}
		return walk
	if _sling.has("at"):
		var to: Vector2 = _sling.at - pos()
		if to.length() < 1.2:
			# There. The cable comes off and he carries on a little.
			_sling = {}
			if state == "hooked":
				_drop()
			else:
				moves.let_go()
			return to.normalized() * 3.0
		return to.normalized() * float(_sling.v)
	var c: Dictionary = crates[_sling.i]
	var b: Vector3 = sim.body_pos(c.body)
	var off := pos() - Vector2(b.x, b.z)
	var v: Vector2 = _sling.v
	if off.length() < 1.5 and v.dot(off) > 0.0 and not _sling.has("free"):
		# It stops in front of him, where the club can reach it.
		_sling = {}
		v = Vector2.ZERO
	knock_loose(c)
	var now: Vector3 = sim.body_velocity(c.body)
	sim.kick_body(c.body, Vector3(v.x - now.x, 0, v.y - now.z))
	return walk

# He turns like something heavy: the mouse says where, his hips take a moment to get there.
# With something on the loop he still goes where he looks, and it trails off his arm. He turns to it to
# tug or fling it, and while the loop goes onto his belt.
func _face(here: Vector2, delta: float) -> void:
	var to: Vector2 = moves.face_at(aim_at)
	if state == "clip" or state == "hooked" and (mouse.tugging or not _sling.is_empty()):
		to = Vector2(_spot(hooked).x, _spot(hooked).z)
	if to.distance_to(here) < 0.3:
		return
	var off := aim_dir.angle_to(to - here)
	# Pulling out a new loop he goes round slower, or he would whip it about.
	var most := 14.0 if _grab >= 1.0 else 6.0
	_turn = move_toward(_turn, clampf(off * 20.0, -most, most), 200.0 * delta)
	aim_dir = aim_dir.rotated(clampf(_turn * delta, -absf(off), absf(off))).normalized()

func _base_winch(inp: Dictionary, delta: float) -> void:
	var length: float = sim.get_length(main_c)
	var far := Vector2(arm.base.x, arm.base.z).distance_to(pos())
	# The brake gives at a light pull, so walking draws cable off the drum without a jerk.
	# Winding in, or with the brake on, it holds far harder, but it still gives before the cable stretches.
	sim.set_slip(main_c, 3000.0 if inp.q or inp.z else 45.0, float(tune.length))
	if inp.q:
		# Wind him home. The motor slows as the load grows, and stalls against something that will not move.
		_motor = lerpf(_motor, sim.tension_at(main_c, true), 1.0 - exp(-delta * 10.0))
		var ease_off := (1.0 - smoothstep(1500.0, 3500.0, _motor)) * clampf(1.0 - _strained() / 0.08, 0.0, 1.0)
		length -= float(tune.reel) * ease_off * delta
	elif not inp.z:
		# Spare cable comes back in, slowly, and only while he is on the move. Standing, it lies still.
		var spare := length - far * 1.08 - 1.2
		var loose: bool = _vel.length() > 0.5 and sim.tension_at(main_c, false) < 12.0
		_wind = move_toward(_wind, clampf(spare * 0.8, 0.0, 1.6) if loose else 0.0, delta * 2.0)
		length -= _wind * delta
		# Walking away, the drum feeds a little ahead of him, so the cable trails on the floor.
		if _vel.length() > 0.5:
			length += clampf((far * 1.06 + 0.5 - length) * 3.0, 0.0, _vel.length() * 1.15) * delta
	# The brake slips before the cable does.
	var over: float = sim.real_length(main_c) - sim.get_length(main_c)
	if over > 0.15:
		length = maxf(length, sim.get_length(main_c) + minf(over, 0.5))
	sim.set_length(main_c, clampf(length, 1.6, maxf(float(tune.length), 1.6)))

# His fist may reach into a wall he stands against. The cable must not.
func _clear(here: Vector2, fist: Vector3) -> Vector3:
	# As far out as it can be before a wall, also where it would come out on the far side of one.
	var from := Vector3(here.x, fist.y, here.y)
	var most := 1.0
	for i in boxes.size():
		if not (i == door and door_node.position.y < 0.0):
			most = minf(most, _enters(from, fist, boxes[i].rect, boxes[i].top, 0.08))
	return from.lerp(fist, most)

# His arms do not go through walls or posts: a fist on the far side of one would drag the cable
# through it. This is how far out from his body a fist can go towards `to`.
func _hand_room(to: Vector3, dt: float, left := 0) -> Vector3:
	var from := Vector3(robot.position.x, robot.position.y + (0.5 if robot.fallen else 1.35), robot.position.z)
	var most := 1.0
	for i in boxes.size():
		if not (i == door and door_node.position.y < 0.0):
			most = minf(most, _enters(from, to, boxes[i].rect, boxes[i].top, FIST))
	for p in posts:
		most = minf(most, _enters(from, to, Rect2(p.p - Vector2.ONE * p.r * 0.85, Vector2.ONE * p.r * 1.7), p.top, FIST))
	_arm_out[left] = lerpf(_arm_out[left], most, 1.0 - exp(-dt * (90.0 if most < _arm_out[left] else 14.0)))
	return from.lerp(to, _arm_out[left]) if _arm_out[left] < 0.999 else to
var _arm_out := PackedFloat32Array([1.0, 1.0])   # right, left

# How far along the way from one point to another it runs into a wall, 0 to 1. 1 is all the way.
func _enters(from: Vector3, to: Vector3, rect: Rect2, top: float, room: float) -> float:
	var r := rect.grow(room)
	var way := to - from
	var least := Vector3(r.position.x, -1.0, r.position.y)
	var most := Vector3(r.end.x, top + room, r.end.y)
	var first := 0.0
	var last := 1.0
	for k in 3:
		if absf(way[k]) < 0.0001:
			if from[k] < least[k] or from[k] > most[k]: return 1.0
			continue
		var a := (least[k] - from[k]) / way[k]
		var b := (most[k] - from[k]) / way[k]
		first = maxf(first, minf(a, b))
		last = minf(last, maxf(a, b))
	return first if first < last and first > 0.0 else 1.0

# ---------------- the loop ----------------

func _throwing(inp: Dictionary, delta: float) -> void:
	var e: bool = inp.e
	var pressed := e and not _e_was
	var released := _e_was and not e
	_e_was = e
	_e_down = _e_down + delta if e else _e_down
	if pressed:
		_e_down = 0.0
		_e_caught = false
		_e_next = state == "" and (_grab < 1.0 or in_one_hand > 0.0)
		one_hand = false
		if state in ["", "lie", "home"] and not _e_next:
			_stow()
			_from_t = 1.0
			state = "draw"
			_e_caught = true
	var clip: bool = inp.get("c", false)
	if clip and not _c_was:
		if state == "hooked" and clips.size() < LOOPS - 1:
			state = "clip"
			_clip_t = 0.0
		elif state in ["", "draw"] and not clips.is_empty():
			_unclip()
	_c_was = clip
	if inp.get("cancel", false) and _heave <= 0.0:
		_e_next = false
		if state == "draw":
			_stow()
	if inp.get("drop", false) and state == "hooked":
		_drop()
	var haul: bool = inp.get("haul", false)
	if state == "draw":
		var to := _mark()
		ring_mark.visible = true
		ring_mark.position = Vector3(to.p.x, 0.06 if to.kind == "" else 1.62 if to.kind == "post" else float(to.over) - 0.2, to.p.y)
		_drawn = move_toward(_drawn, maxf(0.3, inp.pull), delta / 0.16) if inp.has("pull") else minf(1.0, _drawn + delta / 0.55)
		if _heave <= 0.0 and (released or _e_next and not e):
			_heave = 0.001
			_power = inp.get("pull", 0.5)
		if _heave > 0.0:
			# His hips go first, then his chest, then the arm. The loop leaves at the top of it.
			_heave += delta
			if _heave >= HEAVE:
				_throw(to)
	else:
		ring_mark.visible = false
		_drawn = 0.0
		_heave = 0.0
	match state:
		"fly":
			_flight(delta)
		"hooked":
			# While he swings back from the throw into his stance, the reel takes up or gives what that needs.
			if _settle > 0.0:
				loop_len = maxf(_takes(), loop_len - 9.0 * delta)
			if _free > 0.0:
				arm.hauling = false
				loop_len = maxf(loop_len, _takes() + 0.3)
			elif not _sling.is_empty():
				# The reel screams in whatever hangs loose.
				loop_len = move_toward(loop_len, maxf(_takes(), TAU * _wide() + 1.6), 34.0 * delta) if loop_len > _takes() else loop_len
				arm.hauling = true
			elif haul or e and not _e_caught and _e_down > 0.22:
				_haul = lerpf(_haul, maxf(sim.tension_at(loop_c, false), sim.tension_at(loop_c, true)), 1.0 - exp(-delta * 10.0))
				var tight: float = sim.real_length(loop_c) - sim.get_length(loop_c)
				var ease_off := (1.0 - smoothstep(4000.0, 9000.0, _haul)) * clampf(1.0 - tight / 0.12, 0.0, 1.0)
				# Two strands come in at once.
				loop_len = minf(loop_len, maxf(TAU * _wide() + 1.6, loop_len - 2.0 * float(tune.reel) * ease_off * delta))
				arm.hauling = true
			else:
				arm.hauling = false
				# The arm's reel quietly takes up what hangs loose, so the strands stay neat.
				if _settle <= 0.0 and not _eased and maxf(sim.tension_at(loop_c, false), sim.tension_at(loop_c, true)) < 25.0:
					var spare: float = loop_len - _takes() - 0.15
					loop_len -= clampf(spare * 3.0, 0.0, 2.5) * delta
			if released and not _e_caught and _e_down <= 0.22:
				_drop()
			else:
				_round()
		"clip":
			# His hand takes the two strands to a hook on his belt, and they stay there.
			_clip_t += delta
			arm.hauling = false
			_round()
			if _clip_t > 0.24:
				_clip_on()
		"lie":
			_lie += delta
			if _lie > 0.3:
				state = "home"
		"home":
			loop_len = move_toward(loop_len, _slack(), delta * (15.0 + 2.0 * loop_len))
			if loop_len <= _slack() + 0.01:
				_stow()
		"", "draw":
			if _grab < 1.0:
				_grab = minf(1.0, _grab + delta / GRAB)
				# Short while he reaches for it, then the reel lets out a loop as he pulls.
				var bare: float = arm.fist().distance_to(arm.held()) * 1.04 + 0.03
				loop_len = lerpf(bare, maxf(bare, _slack()), smoothstep(0.44, 1.0, _grab))
			else:
				loop_len = move_toward(loop_len, _slack(), delta * (4.0 if loop_len < REST + 1.0 else 40.0))
			if _e_next and state == "" and _grab >= 1.0 and in_one_hand <= 0.0:
				state = "draw"
				_e_caught = true
	# Pulled harder than it can hold, the reel slips instead of the cable stretching.
	var over: float = sim.real_length(loop_c) - sim.get_length(loop_c)
	if state != "fly" and over > (0.1 if state != "" else 0.02):
		loop_len = maxf(loop_len, sim.get_length(loop_c) + minf(over, 0.5))
		if over > 1.2 and state in ["hooked", "clip", "lie"]:
			_drop() # hopelessly snagged: flick it loose
	sim.set_length(loop_c, loop_len)
	# Wound home, it is flipped clear of whatever it lay round.
	sim.set_ghost(loop_c, state == "home" or state == "draw" and loop_len > REST + 1.0)
	# He sets his feet for the throw, and the flung cable has a moment to settle before it bites.
	_settle = 0.45 if state == "fly" else maxf(0.0, _settle - delta)
	sim.set_gentle(loop_c, _settle > 0.0 or state in ["", "draw"])
	sim.set_air(loop_c, Vector3(_vel.x, 0, _vel.y) if state in ["", "draw", "home"] else Vector3.ZERO)
	# Flying it swings freely. Holding something it soon hangs still.
	sim.set_thick(loop_c, 8.0 if state in ["", "draw"] else 1.0 if not state in ["hooked", "clip"] else 14.0 if arm.hauling or _settle > 0.0 else 6.0)

# His right fist takes both strands, or gives the left hand its own back.
func _change_over(delta: float) -> void:
	var was := in_one_hand
	var can: bool = _grab >= 1.0 and _from_t >= 1.0 and not state in ["draw", "fly", "hooked", "clip", "lie", "home"]
	in_one_hand = move_toward(in_one_hand, 1.0 if one_hand and can else 0.0, delta / (0.10 if moves.busy() else HAND_OVER))
	arm.one = in_one_hand
	if in_one_hand < 0.5:
		if was >= 0.5:
			arm.slack = PackedVector3Array()
			sim.set_active(slack_c, false)
			sim.set_pair(loop_c, 0, 0, 0.08, 0.0)
		return
	var a: Vector3 = arm.fist_back()
	var b: Vector3 = arm.left()
	if was < 0.5:
		var line := PackedVector3Array()
		for i in SN:
			var u := float(i) / (SN - 1)
			line.append(a.lerp(b, u) + Vector3.DOWN * 0.02 * sin(PI * u))
		sim.reset_chain(slack_c, line)
		sim.set_active(slack_c, true)
		sim.set_thick(slack_c, 8.0)
		sim.set_gentle(slack_c, true)
		arm.slack = line
	# The strands draw together over that time too. Once he has them, the moves may set this themselves.
	if was < 1.0 or in_one_hand < 1.0:
		var shut := smoothstep(0.5, 1.0, in_one_hand)
		sim.set_pair(loop_c, 1, LN / 2, 0.08, 0.6 * shut * shut)
	# The reel feeds it as the hand draws back, and whenever his hands are farther apart than it is long.
	var bare := a.distance_to(b) * 1.04 + lerpf(0.02, 0.1, smoothstep(0.5, 1.0, in_one_hand))
	sim.set_length(slack_c, maxf(bare, lerpf(bare, slack_len, smoothstep(0.5, 1.0, in_one_hand))))
	sim.set_air(slack_c, Vector3(_vel.x, 0, _vel.y))

# What hangs between his hands at rest, and never less than it takes to reach from one to the other.
func _slack() -> float:
	return maxf(REST + maxf(0.0, moves.club - moves.CLUB) * 0.8, arm.fist().distance_to(arm.held()) * 1.06 + 0.25)

func _stow() -> void:
	state = ""
	hooked = {}
	for i in range(1, LN - 1):
		sim.free_point(loop_c, i)

# A fresh length of cable between his hands.
func _new_loop() -> void:
	var a: Vector3 = arm.fist()
	var b: Vector3 = arm.held()
	var line := PackedVector3Array()
	for i in LN:
		var u := float(i) / (LN - 1)
		line.append(a.lerp(b, u) + Vector3.DOWN * (0.15 if _grab >= 1.0 else 0.03) * sin(PI * u))
	sim.reset_chain(loop_c, line)
	sim.set_active(loop_c, true)
	_stow()
	loop_len = sim.real_length(loop_c)
	sim.set_length(loop_c, loop_len)
	_from_t = 1.0

# The reel's side of the loop leaves his right fist. The other side is in his left hand.
func _in_hand(here: Vector2, shift: Vector3) -> void:
	var at := Vector3(here.x, BODY_Y, here.y)
	var a: Vector3 = arm.fist() + shift
	var b: Vector3 = arm.held() + shift
	if _from_t < 1.0:
		# Just taken off a clip, it comes across to his hands.
		_from_t = minf(1.0, _from_t + _dt / 0.16)
		var u := smoothstep(0.0, 1.0, _from_t)
		a = (robot.position + shift + _from[0]).lerp(a, u)
		b = (robot.position + shift + _from[1]).lerp(b, u)
	sim.tie(loop_c, 0, me, _clear(here, a) - at)
	sim.tie(loop_c, -1, me, _clear(here, b) - at)

# How much cable it takes from his two hands to a spot and back.
func _both(to: Vector3, less: float) -> float:
	return maxf(0.0, arm.fist().distance_to(to) - less) + maxf(0.0, arm.left().distance_to(to) - less)

# ---------------- loops hooked to his belt ----------------

# What a loop holds: where its middle is.
func _spot(h: Dictionary) -> Vector3:
	if h.kind == "post":
		return Vector3(posts[h.i].p.x, 1.05, posts[h.i].p.y)
	var c: Dictionary = crates[h.i]
	var at: Vector3 = sim.body_pos(c.body)
	return Vector3(at.x, c.mid + c.y, at.z) if c.has("mid") else at + Vector3(0, c.y, 0)

func _hauls_crate() -> bool:
	if moves.hauls() or state in ["hooked", "clip"] and hooked.kind == "crate":
		return true
	for k in clips:
		if k.h.kind == "crate":
			return true
	return false

func _held(kind: String, i: int) -> bool:
	for k in clips:
		if k.h.kind == kind and k.h.i == i:
			return true
	return false

# How far over its length the tightest clipped loop is: the base's winch eases off before it stretches.
func _strained() -> float:
	var most := 0.0
	for k in clips:
		most = maxf(most, sim.real_length(k.c) - sim.get_length(k.c))
	return most

func _clipped_out() -> float:
	var sum := 0.0
	for k in clips:
		sum += k.len
	return sum

func _clip_on() -> void:
	clips.append({"c": loop_c, "h": hooked, "len": loop_len, "open": _open, "slide": _slide, "calm": [null, null], "t": 0.0, "fed": false, "pull": 0.0, "from": [arm.fist() - robot.position, arm.left() - robot.position]})
	sim.set_thick(loop_c, 6.0)
	sim.set_gentle(loop_c, false)
	for c in range(1, LOOPS + 1):
		var used := false
		for k in clips:
			used = used or k.c == c
		if not used:
			loop_c = c
			break
	_knock = 0.6
	snd.once("clip_on", -6.0)
	arm.clipped = clips.size()
	_grab = 0.0
	arm.grab = 0.0
	_new_loop()

# The last one on comes back into his hand, still holding what it holds.
func _unclip() -> void:
	var k: Dictionary = clips.pop_back()
	var ends: Array = arm.loop_ends(clips.size())
	_from = [ends[0] - robot.position, ends[1] - robot.position]
	_from_t = 0.0
	arm.clipped = clips.size()
	_grab = 1.0
	_e_next = false
	arm.grab = 1.0
	sim.set_active(loop_c, false) # what hung between his hands goes back on the reel
	loop_c = k.c
	hooked = k.h
	loop_len = k.len
	_open = k.open
	_slide = k.slide
	_cinch = 1.0
	_settle = 0.2
	state = "hooked"
	snd.once("let_go", -8.0)

func _hold_clips(here: Vector2, at: Vector3, shift: Vector3, spool: Array, delta: float) -> void:
	_spooling = 0.0
	for i in range(clips.size() - 1, -1, -1):
		var k: Dictionary = clips[i]
		k.t += delta
		# Both ends go from his hands into the clip.
		# They turn with him, but his hips swaying as he walks must not tug at a tight cable.
		var ends: Array = arm.loop_ends(i)
		var turn := Basis(Vector3.UP, robot.yaw)
		for e in 2:
			var on_him: Vector3 = turn.inverse() * ((ends[e] as Vector3) - robot.position)
			k.calm[e] = on_him if k.calm[e] == null else (k.calm[e] as Vector3).lerp(on_him, 1.0 - exp(-delta * 2.5))
			var spot: Vector3 = ((k.from[e] as Vector3) + robot.position).lerp(robot.position + turn * k.calm[e], smoothstep(0.0, 0.16, k.t))
			sim.tie(k.c, -e, me, _clear(here, spot + shift) - at)
		var over: float = sim.real_length(k.c) - sim.get_length(k.c)
		# The pack gives a little while it is being clipped on. After that the clip bites, but pulled
		# harder than it can hold (strung tight between two posts, say) the cable slips through it.
		if k.t < 0.5:
			if over > 0.03:
				k.len += minf(over, 0.3)
		else:
			k.len += maxf(0.0, over - 0.06) * (1.0 - exp(-delta * 15.0))
			# Yanked away by something stronger, a grapple winding him in for one, it runs out as fast as it must.
			k.len += maxf(0.0, over - 0.25) * 0.8
			# Nearly in line between two posts, a small push makes a huge pull, more than a hook can hold.
			if spool[i] <= 0.0:
				k.len += 0.6 * smoothstep(8000.0, 16000.0, k.pull) * delta
		k.open = _swivel(k.open, _spot(k.h))
		var was: float = k.len
		if spool[i] != 0.0:
			k.fed = true
		k.pull = lerpf(k.pull, maxf(sim.tension_at(k.c, false), sim.tension_at(k.c, true)), 1.0 - exp(-delta * 10.0))
		if spool[i] > 0.0:
			# Like the one in his hand, two strands at once, and slower the harder it pulls.
			var ease_off := (1.0 - smoothstep(4000.0, 9000.0, k.pull)) * clampf(1.0 - over / 0.12, 0.0, 1.0)
			k.len = minf(k.len, maxf(_leash(k.h) if k.h.kind == "crate" else TAU * _wide(k.h) + 2.2, k.len - 2.0 * float(tune.reel) * ease_off * delta))
		elif spool[i] < 0.0:
			k.len += minf(2.0 * float(tune.reel) * delta, maxf(0.0, float(tune.pack) - _clipped_out() - loop_len))
		elif not k.fed:
			k.len = maxf(k.len, move_toward(k.len, _leash(k.h), 3.0 * delta))
			k.fed = k.len >= _leash(k.h)
		if spool[i] != 0.0:
			_spooling = maxf(_spooling, absf(k.len - was) / maxf(delta, 0.001))
			arm.hook_run[i] += (k.len - was) * 0.5
		sim.set_thick(k.c, 14.0 if spool[i] > 0.0 else 6.0)
		sim.set_length(k.c, k.len)
		k.slide = _grip(k.c, k.h, k.len, k.open, 1.0, k.slide)

# The shortest a clipped loop may be. Caught close in, the reel feeds it out to this, so what it holds
# trails clear of his back instead of being jammed against it.
func _leash(h: Dictionary) -> float:
	return TAU * _wide(h) + 2.9

# The side of a loop that is open follows him round, but it drags: it does not spin on what it holds.
func _swivel(open: float, at: Vector3) -> float:
	var off := angle_difference(open, atan2(robot.position.z - at.z, robot.position.x - at.x))
	return open + clampf(off * 7.0, -3.0, 3.0) * _dt

# Where a throw would go, and what it would catch: the thing nearest the pointer.
# How far he can throw the loop, with what is left in the pack.
func reach_now() -> float:
	return clampf((float(tune.pack) - _clipped_out() - 2.6) / 2.14, 0.8, REACH)

func _mark() -> Dictionary:
	var here := pos()
	# What is out on the clips cannot be thrown.
	var reach := reach_now()
	var to := here + (aim_at - here).limit_length(reach)
	var best := {"kind": "", "p": to}
	var near := 1.2
	for i in posts.size():
		var d: float = posts[i].p.distance_to(to)
		if d < near and posts[i].p.distance_to(here) < reach + 0.4 and not _held("post", i):
			near = d
			best = {"kind": "post", "i": i, "p": posts[i].p}
	for i in crates.size():
		var c: Vector3 = sim.body_pos(crates[i].body)
		var cp := Vector2(c.x, c.z)
		if cp.distance_to(to) < near and cp.distance_to(here) < reach + 0.4 and not _held("crate", i):
			near = cp.distance_to(to)
			best = {"kind": "crate", "i": i, "p": cp, "over": crates[i].over}
	return best

func _throw(to: Dictionary) -> void:
	var from: Vector3 = _clear(pos(), arm.fist())
	_hung = sim.points(loop_c)
	sim.set_length(loop_c, loop_len)
	state = "fly"
	snd.once("throw", -8.0, 0.75)
	hooked = to
	_fly_t = 0.0
	_e_next = false
	_slide = 0.0
	_fly_from = from
	_head = from
	# It comes in over the top, then drops round and closes.
	var high := OVER_POST if to.kind == "post" else float(to.over) if to.kind == "crate" else R
	if to.kind == "":
		# Thrown at low cover, it lands on top.
		for b in boxes:
			if b.top < 1.2 and (b.rect as Rect2).grow(0.45).has_point(to.p):
				high = maxf(high, b.top + R + 0.04)
	_fly_to = Vector3(to.p.x, high, to.p.y)
	_fly_time = (0.16 + from.distance_to(_fly_to) * 0.05) * float(tune.throw_time) * lerpf(1.2, 0.62, _power)

# The points that make the open loop, and where each goes round a circle.
# `slide` is how far the cable has run round it, from his right strand's side to the left's.
func _circle(at: Vector3, radius: float, length: float, toward: float, slide := 0.0) -> Dictionary:
	var seg := length / (LN - 1)
	var count := clampi(roundi(TAU * radius / maxf(seg, 0.02)), 6, LN - 16)
	var room := (LN - count) / 2
	var first := room + clampf(slide / maxf(seg, 0.001), 6.0 - room, room - 6.0)
	var out := {}
	for i in range(ceili(first - 0.001), floori(first + count - 1 + 0.001) + 1):
		var a := toward + 0.35 + (TAU - 0.7) * (i - first) / (count - 1)
		out[i] = at + Vector3(cos(a), 0, sin(a)) * radius
	return out

# Pulled on, a cable runs round what it holds until both its strands carry the same.
func _even(slide: float, c: int, at: Vector3, radius: float, toward: float) -> float:
	var line: PackedVector3Array = sim.points(c)
	var right := line[0].distance_to(at + Vector3(cos(toward + 0.35), 0, sin(toward + 0.35)) * radius)
	var left := line[-1].distance_to(at + Vector3(cos(toward - 0.35), 0, sin(toward - 0.35)) * radius)
	return lerpf(slide, (right - left) * 0.5, 1.0 - exp(-_dt * 8.0))

func _flight(delta: float) -> void:
	_fly_t += delta
	var u := minf(1.0, _fly_t / _fly_time)
	var was := _head
	_head = _fly_from.lerp(_fly_to, u)
	var far := _fly_from.distance_to(_fly_to)
	_head.y += sin(PI * u) * minf(1.5, far * 0.22)
	# A wall stops it.
	for i in boxes.size():
		var b: Dictionary = boxes[i]
		if b.top > _head.y - 0.1 and b.top > 1.0 and (b.rect as Rect2).grow(0.15).has_point(Vector2(_head.x, _head.z)) and not (i == door and door_node.position.y < 0.0):
			_head = was
			_miss()
			return
	var radius := lerpf(0.14, _open_wide(), smoothstep(0.0, 0.5, u))
	# Always a little more than it needs, or the flying loop would tow him along.
	loop_len = maxf(loop_len, _both(_head, radius) * 1.07 + TAU * radius + 0.5)
	# Only the loop itself is carried. The two strands behind it are just cable.
	_open = atan2(_fly_from.z - _head.z, _fly_from.x - _head.x)
	var ring := _sail(_circle(Vector3.ZERO, radius, loop_len, _open), _head, u)
	_let_out(loop_c, ring)
	_ring_now.clear()
	for i in ring:
		# It gathers itself into a ring as it leaves his hands.
		var to: Vector3 = (_hung[i] as Vector3).lerp(ring[i], smoothstep(0.0, 0.3, u))
		to = _clear(Vector2(_head.x, _head.z), to)
		sim.pin(loop_c, i, to)
		_ring_now[i] = to
	if u >= 1.0:
		if hooked.kind == "post" or (hooked.kind == "crate" and Vector2(_head.x, _head.z).distance_to(Vector2(_spot(hooked).x, _spot(hooked).z)) < 0.9):
			state = "hooked"
			_cinch = 0.0
			_round()
			loop_len = maxf(loop_len, _takes())
		else:
			_miss()

# The loop in the air. It leaves standing up, front edge high, and whips over flat as it gets there:
# drawn out long by its speed on the way, then sprung wide just before it drops.
func _sail(ring: Dictionary, at: Vector3, u: float) -> Dictionary:
	var way := Vector3(-cos(_open), 0, -sin(_open))
	var side := Vector3(-way.z, 0, way.x)
	var up := deg_to_rad(74.0) * (1.0 - smoothstep(0.25, 0.95, u))
	var bank := 0.35 * sin(PI * u)
	var fast := sin(PI * minf(1.0, u / 0.8))
	var pop := 0.14 * sin(PI * clampf((u - 0.72) / 0.28, 0.0, 1.0))
	var ahead := (way * cos(up) + Vector3.UP * sin(up)) * (1.0 + 0.30 * fast + pop)
	var across := (side * cos(bank) + Vector3.UP * sin(bank)) * (1.0 - 0.24 * fast + pop)
	var out := {}
	for i in ring:
		var p: Vector3 = ring[i]
		out[i] = at + ahead * p.dot(way) + across * p.dot(side)
	return out

# The least cable that goes from his fist, round what it caught, and back.
func _takes() -> float:
	return _both(_spot(hooked), _wide()) * 1.02 + TAU * _wide() + 0.2

# The radius of the loop in the air: wide enough to go over what it is thrown at.
func _open_wide() -> float:
	return float(crates[hooked.i].open) if hooked.get("kind", "") == "crate" else 0.42

# The radius of the loop once it has closed on what it caught.
func _wide(h := hooked) -> float:
	return float(crates[h.i].round) if h.kind == "crate" else float(posts[h.i].r) + R + 0.03

# Every point not in the ring is loose cable.
func _let_out(c: int, ring: Dictionary) -> void:
	for i in range(1, LN - 1):
		if not ring.has(i):
			sim.free_point(c, i)

func _miss() -> void:
	for i in range(1, LN - 1):
		sim.free_point(loop_c, i)
	hooked = {}
	state = "lie"
	_lie = 0.0

# Drop the loop round what it caught, pull it shut, and keep it there.
func _round() -> void:
	var was := _cinch
	_cinch = minf(1.0, _cinch + _dt / CINCH)
	if was < 1.0 and _cinch >= 1.0:
		_shut()
	_open = _swivel(_open, _spot(hooked))
	_slide = _grip(loop_c, hooked, loop_len, _open, _cinch, _slide)

# Holds a loop round what it caught, and says how far the cable has run round it.
func _grip(c: int, h: Dictionary, length: float, open: float, shut: float, slide: float) -> float:
	var at := _spot(h)
	var wide: float = 0.42 if h.kind == "post" else crates[h.i].open
	var radius := lerpf(wide, _wide(h), smoothstep(0.35, 1.0, shut))
	# Held a little above a crate's middle.
	var low := at.y if h.kind == "post" else at.y if crates[h.i].has("mid") else at.y + (0.1 if crates[h.i].stand > 0.0 else 0.35)
	at.y = lerpf(OVER_POST if h.kind == "post" else float(crates[h.i].over), low, shut * shut)
	slide = _even(slide, c, at, radius, open)
	var ring := _circle(at, radius, length, open, slide)
	_let_out(c, ring)
	if h.kind == "post":
		for i in ring:
			sim.pin(c, i, ring[i])
	else:
		var b: int = crates[h.i].body
		var mid: Vector3 = sim.body_pos(b)
		for i in ring:
			sim.tie(c, i, b, ring[i] - mid)
	return slide

# The moment it bites.
func _shut() -> void:
	_knock = 1.0
	snd.once("bite" if hooked.kind == "post" else "bite_soft", -6.0, 0.8)

func _drop() -> void:
	snd.once("let_go", -10.0)
	for i in range(1, LN - 1):
		sim.free_point(loop_c, i)
	hooked = {}
	state = "home"

# ---------------- after the step: move what you see ----------------

func _after(delta: float, walk: Vector2) -> void:
	var p: Vector3 = sim.body_pos(me)
	var was := Vector2(robot.position.x, robot.position.z)
	var here := Vector2(p.x, p.z)
	var v := (here - was) / maxf(delta, 0.001)
	_vel = _vel.lerp(v, 1.0 - exp(-delta * 14.0))
	robot.position = Vector3(p.x, robot.position.y, p.z)
	# Over the drop he only stays up if the loop has something to hold him.
	var over := PIT.grow(-0.15).has_point(here)
	var hung: bool = moves.anchored() or state == "hooked" or state == "clip" or clips.any(func(k): return k.h.kind == "post")
	if over and not hung:
		robot.position.y -= (1.5 - minf(robot.position.y, 0.0) * 6.0) * delta
		if robot.position.y < -2.5:
			_fell()
			return
	else:
		robot.position.y = move_toward(robot.position.y, 0.0, delta * 6.0) if robot.position.y < 0.0 else moves.lift()

	_crates(delta)
	things.step(delta)
	if _clock - _hurt_at > 4.0:
		hull = minf(HULL, hull + 22.0 * delta)
	_watch_your_step(here, delta)
	waves.step(delta)
	edge -= delta
	chain_t -= delta
	if chain_t <= 0.0:
		chain = 0
	var open := false
	for c in crates:
		open = open or plate.has_point(Vector2(c.node.position.x, c.node.position.z))
	sim.set_box(door, not open)
	door_node.position.y = move_toward(door_node.position.y, -1.0 if open else 0.9, delta * 2.0)

	arm.total = float(tune.length)
	arm.base_out = sim.get_length(main_c)
	arm.base_tension = lerpf(arm.base_tension, smoothstep(30.0, 600.0, sim.tension_at(main_c, false)), 1.0 - exp(-delta * 8.0))
	arm.loop_len = loop_len
	arm.in_pack = (float(tune.pack) - _clipped_out() - loop_len) / float(tune.pack)
	arm.clipped = clips.size()
	arm.grab = _grab
	arm.opening = move_toward(arm.opening, 1.0 if state == "clip" else 0.0, delta * 8.0)
	arm.open_len = loop_len * 0.5 if state in ["", "draw"] else TAU * (_wide() if state in ["hooked", "clip"] else _open_wide())
	arm.drawn = _drawn
	arm.set_mode(moves.mode if moves.busy() else "heave" if _heave > 0.0 else state)
	arm.strands = sim.points(loop_c)
	if in_one_hand >= 0.5:
		arm.slack = sim.points(slack_c)
	_draw_cable()

	var d := Vector3(aim_dir.x, 0, aim_dir.y)
	var pose := {"aiming": false}
	arm.hauling = arm.hauling and (state == "hooked" or moves.mode == "stuck")
	# He goes in and out of his braced stance over a moment, never in one frame.
	_pace = lerpf(_pace, _vel.length(), 1.0 - exp(-delta * 10.0))
	_planted = _pace < (1.2 if _planted else 0.5)
	_stance = move_toward(_stance, 1.0 if _planted else 0.0, delta * (3.5 if _planted else 5.0))
	if _stance > 0.01:
		pose.merge(arm.pose(atan2(aim_dir.x, aim_dir.y)), true)
		if pose.has("rig_w"):
			pose.rig_w *= smoothstep(0.0, 1.0, _stance)
	elif state in ["draw", "fly"]:
		var side := Vector3(-aim_dir.y, 0, aim_dir.x)
		var fist := Vector3(0.45, 1.15, 0.0) if state == "draw" else Vector3(0.2, 1.25, 0.75)
		pose["hand"] = Transform3D(Basis(side, Vector3.UP, d), robot.position + side * fist.x + Vector3.UP * fist.y + d * fist.z)
	if state == "":
		pose["hand"] = arm.rest_hand()
	pose.merge(moves.pose(delta), true)
	pose = shield.pose(pose)
	# He leans against whatever pulls on him.
	var tug := Vector2(sim.body_pull_dir(me).x, sim.body_pull_dir(me).z) * smoothstep(40.0, 900.0, sim.body_pull(me))
	_lug = _lug.lerp(tug, 1.0 - exp(-delta * 7.0))
	var face := Vector2(sin(robot.yaw), cos(robot.yaw))
	robot._tip.y -= _lug.dot(face) * 95.0 * delta
	robot._roll.y += _lug.dot(Vector2(face.y, -face.x)) * 60.0 * delta
	# Held back by a cable he faces the way he pushes. The little he is tugged about does not turn him,
	# or his hips would swing the clips, the clips would tug him, and round it goes.
	_drift = _drift.lerp(v, 1.0 - exp(-delta * 2.5))
	var going := _drift.limit_length(_vel.length())
	if walk.length() > 0.1:
		var ahead := walk.normalized()
		going = ahead * maxf(0.4, _vel.dot(ahead)) + going - ahead * going.dot(ahead)
	elif not clips.is_empty():
		# Towed about between hooked loops, he shuffles along and keeps facing the same way: each turn
		# of his hips swings the hooks, and that tows him again. Below 0.4 they do not follow.
		going = going.limit_length(0.38)
	robot.drive(delta, going, aim_dir, pose)
	winch.drive(delta)
	arm.drive(delta)
	moves.after(delta)
	shield.after(delta)
	bullets.step(delta)
	_current(delta)
	_sounds(delta)
	_goals(here)
	_camera(delta, here)

func _sounds(delta: float) -> void:
	var base: float = absf(sim.get_length(main_c) - _was_out) / maxf(delta, 0.001)
	_was_out = sim.get_length(main_c)
	var loop: float = absf(loop_len - _was_loop) / maxf(delta, 0.001) if state != "" or _grab < 1.0 else 0.0
	_was_loop = loop_len
	_reel_speed = lerpf(_reel_speed, maxf(maxf(base, loop * 0.5), _spooling * 0.5), 1.0 - exp(-delta * 10.0))
	var motor: bool = arm.hauling or (_was_q and base > 0.3) or _spooling > 0.3
	snd.hum("reel_loop", smoothstep(0.15, 3.0, _reel_speed), 0.55 + _reel_speed * 0.12, -17.0, delta)
	snd.hum("haul_loop", 1.0 if motor else 0.0, 0.7 + minf(_reel_speed, 4.0) * 0.08, -12.0, delta)
	var pull: float = maxf(sim.tension_at(main_c, true), sim.tension_at(loop_c, false) if state == "hooked" else 0.0)
	for k in clips:
		pull = maxf(pull, sim.tension_at(k.c, false))
	_strain = lerpf(_strain, pull, 1.0 - exp(-delta * 5.0))
	snd.hum("creak_loop", smoothstep(350.0, 2200.0, _strain), 0.6 + minf(_strain, 3000.0) / 9000.0, -13.0, delta)
	# A foot lands twice in each walk cycle.
	var beat: int = int(robot.phase * 2.0)
	if beat != _beat and _vel.length() > 0.6:
		snd.step(clampf(_load / 600.0, 0.0, 1.0))
	_beat = beat

# A crate over the drop hangs if a loop has it, and is lost if not.
func _crates(delta: float) -> void:
	for i in crates.size():
		var c: Dictionary = crates[i]
		if not things.alive(c):
			continue
		var at: Vector3 = sim.body_pos(c.body)
		var inside := PIT.grow(-0.42).has_point(Vector2(at.x, at.z))
		var held: bool = _held("crate", i) or state in ["hooked", "clip"] and (hooked.kind == "crate" and hooked.i == i)
		if c.has("up") and not (inside and c.y <= 0.0):
			things.height(c, delta)
		elif inside and not held:
			c.y -= (2.0 - c.y * 5.0) * delta
			if c.y < -3.0:
				c.y = 0.0
				sim.set_body(c.body, Vector3(c.home.x, 0.35, c.home.y))
				at = sim.body_pos(c.body)
		else:
			c.y = lerpf(c.y, -0.45 if inside else 0.0, 1.0 - exp(-delta * 9.0))
		# On the floor it drags. Hanging, nothing slows it.
		var loose: float = c.get("loose", 0.0)
		if loose > 0.0:
			c.loose = loose - delta
			if c.loose <= 0.0:
				sim.set_body_limits(c.body, 4000.0, 7.0 if c.has("tip") or c.has("small") else 4.5)
		sim.set_body_push(c.body, 1.5 if inside else (0.5 if c.has("small") or loose > 0.0 else 22.0) if c.has("up") else float(c.get("push", 12.0)) * (0.6 if loose > 0.0 else 1.0))
		c.node.position = Vector3(at.x, float(c.stand) + c.y, at.z)
		if c.has("tip"):
			_rock(c, delta)
		elif c.has("small"):
			things.turn(c, delta)

# A practice robot leans the way it was hit and swings back up on its spring.
func _rock(c: Dictionary, delta: float) -> void:
	c.tip_v += (-c.tip * 90.0 - c.tip_v * 5.5) * delta
	c.tip = (c.tip + c.tip_v * delta).limit_length(0.85)
	var body: Node3D = c.node.get_child(1)
	var lean: Vector2 = c.tip
	body.basis = (Basis(Vector3(lean.y, 0, -lean.x).normalized(), lean.length()) if lean.length() > 0.001 else Basis()).scaled(Vector3.ONE * float(c.get("big", 1.0)))

# The cable behind him: all but its last two metres, which the arm draws into his back.
func _draw_cable() -> void:
	var line: PackedVector3Array = sim.points(main_c)
	var split := line.size() - 1
	var left := 1.8
	while split > 1 and left > 0.0:
		left -= line[split].distance_to(line[split - 1])
		split -= 1
	arm.tail = line.slice(split)
	for k in tubes.size():
		tubes[k].visible = k < clips.size()
		if k < clips.size():
			# Each spool takes both strands in at once, so the stripes are counted from its middle.
			var it: PackedVector3Array = arm.dress(k, sim.points(clips[k].c))
			tubes[k].draw(it, clips[k].len * 0.5, arm.cut)
	var run := 0.0
	var count := 0
	for i in range(split, 0, -1):
		if count >= links.instance_count:
			break
		var a := line[i]
		var b := line[i - 1]
		var l := a.distance_to(b)
		if l > 0.0001:
			var y := (b - a) / l
			var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
			links.set_instance_transform(count, Transform3D(Basis(x, y * l * 1.12, x.cross(y)), (a + b) * 0.5))
			links.set_instance_custom_data(count, Color(run, l, 0, 0))
			run += l
			count += 1
	links.visible_instance_count = count

func _goals(here: Vector2) -> void:
	for i in posts.size():
		if absf(sim.turns_about(main_c, posts[i].p, posts[i].r + 0.9)) > 0.75:
			goals.wrap = true
	if door_node.position.y < 0.0:
		goals.crate = true
	if here.x > PIT.end.x + 0.3:
		goals.cross = true
	for c in crates:
		if c.home.x < PIT.position.x and c.node.position.x > PIT.end.x + 0.3:
			goals.haul = true
	var t := ""
	if keys_shown:
		t = "Mouse: turns him and the camera\n   left: swing, click again for the next blow    left held still: one big blow, let go to bring it down\n   click while walking: a blow that way    wait a beat between clicks: another string\n   left held and pushed: up throws it in the air, down slams, sideways sweeps\n   right held, mouse pulled back toward him: draws the slingshot, let go and it shoots away    left first: put it away\n   on a catch    the same pull flings it where you look, or him to a post\n                      left: let go    left held: hook it on his belt\n   wheel pressed: push the mouse to pick what he fires    wheel up: let cable out    down: take it in\nKeys\n   WASD: walk    Shift: run    Space: dash, then click    F: shield, bounces bullets to where you look\n   V: current on or off    R, T: tighten, loosen, as the wheel\n   C: camera near, far, high    Ctrl and wheel: zoom    Tab: camera and cable settings    Esc: free the mouse\n   Q: wind him home    Z: lock the base winch    1 2 3: wind that hook in    with Shift: let it out\n   E: throw the loop    B: belt hook    Enter: restart    M: sound\n"
	else:
		t = "H: all controls\n"
	t += "\n%s Wrap the cable right round a post\n%s Drag the crate onto the green plate\n%s Cross the drop: catch the far post and winch over\n%s Bring a crate across: hook it on first\n" % [_tick(goals.wrap), _tick(goals.crate), _tick(goals.cross), _tick(goals.haul)]
	t += "\nCable out %.1f of %.0f m%s" % [sim.get_length(main_c), tune.length, "   END OF THE CABLE" if sim.get_length(main_c) >= float(tune.length) - 0.05 else ""]
	t += "\n%d frames a second" % Engine.get_frames_per_second()
	t += "\nIn his pack %.0f of %.0f m    Hooks: %d of %d" % [maxf(0.0, float(tune.pack) - _clipped_out() - loop_len), tune.pack, clips.size(), LOOPS - 1]
	for i in clips.size():
		t += "\n   %d: %s, %.1f m" % [i + 1, clips[i].h.kind, clips[i].len]
	label.text = t

func _tick(done: bool) -> String:
	return "[done]" if done else "[    ]"

# Behind him, and turned with him: the mouse turns both. C steps it nearer, farther and high above, and
# the panel (Tab) has the rest.
const VIEWS := [[3.3, 0.1, 0.55, 0.42], [4.9, 0.25, 0.5, 0.50], [7.4, 0.5, 0.0, 0.80], [9.6, 0.5, 0.0, 1.12]]   # back, up, side, tilt
var look_yaw := PI / 2.0         # the way the camera looks, and he with it
var look_pitch := 0.50           # and how far down
var flipped := false             # the mouse up and down the other way round
var _view := 1
var _eye := Vector3.INF          # what it looks past: his shoulders, eased
var _back := 1.0                 # how much of the way back there is room for

# A blow shoves the picture its way and it springs back, with a rattle on top.
var _shove := Vector2.ZERO
var _shove_v := Vector2.ZERO
var _rattle := 0.0
var _seat := Transform3D()       # where the camera is without it
func jolt(way: Vector2, hard: float) -> void:
	_shove_v += way.limit_length(1.0) * hard * 7.0
	_rattle = minf(1.0, _rattle + hard)

func _shake(delta: float) -> void:
	_knock = move_toward(_knock, 0.0, delta * 5.0)
	_shove_v += (-_shove * 260.0 - _shove_v * 20.0) * delta
	_shove += _shove_v * delta
	_rattle = maxf(0.0, _rattle - delta * 3.2)
	var much := _rattle * _rattle * float(tune.shake)
	cam.v_offset = -0.03 * _knock * _knock * sin(_knock * 9.0) + randf_range(-1, 1) * much * 0.05
	cam.h_offset = randf_range(-1, 1) * much * 0.05
	cam.global_transform = Transform3D(_seat.basis * Basis(Vector3.BACK, randf_range(-1, 1) * much * 0.022), _seat.origin + Vector3(_shove.x, 0, _shove.y) * float(tune.shake))

var _rush := 0.0                 # the view opens up as he darts

func _camera(delta: float, here: Vector2) -> void:
	if bot != null:
		# A test gives the spot he looks at, and the camera follows that.
		look_yaw = lerp_angle(look_yaw, atan2(aim_dir.x, aim_dir.y), 1.0 - exp(-delta * 7.0))
	var at := Vector3(here.x, 1.25 + 0.5 * robot.position.y, here.y)
	_eye = at if _eye == Vector3.INF or _eye.distance_to(at) > 4.0 else _eye.lerp(at, 1.0 - exp(-delta * 22.0))
	var turned := Basis(Vector3.UP, look_yaw + PI)   # its -Z is the way he looks
	var tilted := turned * Basis(Vector3.RIGHT, -look_pitch)
	# A little closer while he aims.
	_near = lerpf(_near, 0.82 if mouse.aiming or mouse.tugging else 1.0, 1.0 - exp(-delta * 6.0))
	var from := _eye + Vector3.UP * float(tune.cam_up)
	var off: Vector3 = tilted.z * float(tune.cam_far) * _near + turned.x * float(tune.cam_side) * minf(1.0, _near)
	var most := 1.0
	for i in boxes.size():
		if not (i == door and door_node.position.y < 0.0):
			most = minf(most, _enters(from, from + off, boxes[i].rect, 2.25 if boxes[i].top > 3.0 else boxes[i].top, 0.16))
	_back = lerpf(_back, maxf(most, 0.22), 1.0 - exp(-delta * (30.0 if most < _back else 4.0)))
	_rush = lerpf(_rush, 9.0 if moves._dash_t > 0.0 or _sling.has("at") else 0.0, 1.0 - exp(-delta * 14.0))
	cam.fov = float(tune.cam_fov) - 5.0 * mouse.pull * float(mouse.aiming) + 5.0 * _pelt + _rush
	cam.global_transform = Transform3D(tilted, from + off * _back)
	_seat = cam.global_transform
	# A post right in front of the camera, or between it and him, is only its shadow.
	var eye := cam.global_position
	for p in posts:
		var near := Geometry2D.get_closest_point_to_segment(p.p, Vector2(eye.x, eye.z), here)
		var hides: bool = near.distance_to(p.p) < p.r + 0.35 and p.p.distance_to(here) > 0.9 and (p.p - here).dot(Vector2(eye.x, eye.z) - here) > 0.0
		for n in p.see:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hides else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_shake(delta)
	var lamp: SpotLight3D = get_node("Lamp")
	var bulb: Vector3 = robot.lamp().origin
	var d := Vector3(aim_dir.x, -0.28, aim_dir.y).normalized()
	lamp.position = bulb + Vector3(aim_dir.x, 0, aim_dir.y) * 0.12
	lamp.look_at(lamp.position + d, Vector3.UP)

# ---------------- words and sliders ----------------

var panel: PanelContainer

func _hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	label = Label.new()
	label.position = Vector2(18, 12)
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	layer.add_child(label)
	screen = Screen.new()
	screen.room = self
	layer.add_child(screen)
	panel = PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -360
	panel.offset_right = -14
	panel.offset_top = 14
	panel.visible = false
	layer.add_child(panel)
	var list := VBoxContainer.new()
	panel.add_child(list)
	var flip := CheckButton.new()
	flip.text = "Camera: flip up and down"
	flip.focus_mode = Control.FOCUS_NONE
	flip.toggled.connect(func(on: bool): flipped = on; _save_look())
	list.add_child(flip)
	_load_look()
	flip.set_pressed_no_signal(flipped)
	for key in RANGES:
		var range_: Array = RANGES[key]
		var name_ := Label.new()
		list.add_child(name_)
		var s := HSlider.new()
		s.min_value = range_[0]
		s.max_value = range_[1]
		s.step = (range_[1] - range_[0]) / 100.0
		s.value = tune[key]
		s.focus_mode = Control.FOCUS_NONE
		list.add_child(s)
		name_.text = "%s: %.2f" % [range_[2], tune[key]]
		s.value_changed.connect(func(v: float):
			tune[key] = v
			name_.text = "%s: %.2f" % [range_[2], v]
			_feel()
			if key == "look" or key.begins_with("cam_"):
				_save_look())

# His camera settings are kept from one game to the next.
const LOOKS := ["look", "cam_far", "cam_up", "cam_side", "cam_fov", "shake"]
func _save_look() -> void:
	var f := ConfigFile.new()
	for k in LOOKS:
		f.set_value("camera", k, tune[k])
	f.set_value("camera", "flipped", flipped)
	f.save("user://camera.cfg")

func _load_look() -> void:
	var f := ConfigFile.new()
	if DisplayServer.get_name() == "headless" or f.load("user://camera.cfg") != OK:
		return
	for k in LOOKS:
		tune[k] = clampf(float(f.get_value("camera", k, tune[k])), RANGES[k][0], RANGES[k][1])
	flipped = f.get_value("camera", "flipped", false)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo:
		if event.physical_keycode == KEY_TAB:
			panel.visible = not panel.visible
			_free_mouse = false
		elif event.physical_keycode == KEY_ESCAPE:
			_free_mouse = true
			panel.visible = false
		elif event.physical_keycode == KEY_C:
			_view = (_view + 1) % VIEWS.size()
			var v: Array = VIEWS[_view]
			tune.cam_far = v[0]; tune.cam_up = v[1]; tune.cam_side = v[2]
			look_pitch = v[3]
		elif event.physical_keycode == KEY_M:
			snd.on = not snd.on
		elif event.physical_keycode == KEY_H:
			keys_shown = not keys_shown
		elif event.physical_keycode == KEY_G:
			waves.go()
		elif event.physical_keycode == KEY_ENTER:
			_reset()
