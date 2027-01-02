# Pictures of the doors and hub pieces for review: each one alone under the same lamps (doors
# shut and open), then the home hub put together.
#   SCRIPT=photos tools/hubkit/shoot.sh out=/tmp/x [only=blast_door,hatch] [hub=1]
extends SceneTree
const C := preload("res://scripts/concrete.gd")
var H: GDScript

const DOORS := ["blast_door", "shutter", "drop_gate", "crank_door", "cage_gate", "hatch", "freight_lift", "call_post"]
# name -> the two states worth showing.
const STATES := {"blast_door": [0.0, 0.75], "shutter": [0.0, 0.65], "drop_gate": [0.0, 0.9], "crank_door": [0.0, 0.7],
	"cage_gate": [0.0, 0.75], "hatch": [0.0, 0.8], "freight_lift": [0.0, 1.0], "call_post": [0.0, 1.0],
	"winch_station": [0.15], "console": [0.6], "repair_bay": [0.0, 1.0], "breaker_board": [0.0, 1.0],
	"lamp_hanging": [0.0], "lamp_wall": [0.0], "lamp_flood": [0.0], "lamp_beacon": [0.0], "lamp_tubes": [0.0]}

var out := "/tmp/hub"
var jobs: Array = []
var f := 0
var cam: Camera3D
var world: Node3D
var bot: Node3D
const FPS := 15.0
var movers: Array[Node3D] = []

func _initialize() -> void:
	H = load("res://scripts/hubkit.gd")
	var only: Array = []
	var hub := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		if a == "hub=0":
			hub = false
	DirAccess.make_dir_recursive_absolute(out)
	for kind: String in H.KINDS:
		if not only.is_empty() and not kind in only:
			continue
		for i in STATES[kind].size():
			jobs.append([kind, STATES[kind][i], i])
	if hub and (only.is_empty() or "hub" in only):
		jobs.append(["hub", 0.0, 0])
	if "film" in only:
		jobs = [["film", 0.0, 0]]

func _studio(bright: float) -> void:
	if world:
		world.free()
	world = Node3D.new()
	root.add_child(world)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.012, 0.014, 0.018)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.4, 0.46, 0.55)
	e.ambient_light_energy = 0.45 * bright
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ssao_enabled = true
	e.ssao_intensity = 3.0
	e.glow_enabled = true
	var w := WorldEnvironment.new()
	w.environment = e
	world.add_child(w)
	for s in [[Color(1.0, 0.93, 0.83), 1.35, Vector3(-0.8, 0.5, 0)], [Color(0.45, 0.65, 1.0), 0.6, Vector3(-0.45, -1.9, 0)]]:
		var l := DirectionalLight3D.new()
		l.light_color = s[0]
		l.light_energy = s[1] * bright
		l.rotation = s[2]
		l.shadow_enabled = true
		l.directional_shadow_max_distance = 50.0
		world.add_child(l)
	cam = Camera3D.new()
	world.add_child(cam)

func _floor(half: int) -> void:
	for x in range(-half, half + 1):
		for z in range(-half, half + 1):
			C.piece("slab", world, Vector3(x * 4, 0, z * 4), 0.0, {"shade": 0.72 + ((x * 3 + z + 99) % 3) * 0.05})

# Every corner of everything under n, to frame it.
func _bounds(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for m: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.is_visible_in_tree():
			continue
		var b := mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func _frame(box: AABB, dir: Vector3, margin := 1.06) -> void:
	cam.fov = 30.0
	var mid := box.get_center()
	dir = dir.normalized()
	var right := Vector3.UP.cross(dir).normalized()
	var up := dir.cross(right)
	var size := root.get_visible_rect().size
	var ty := tan(deg_to_rad(cam.fov / 2.0))
	var tx := ty * size.x / size.y
	var far := 1.0
	for i in 8:
		var p := box.get_endpoint(i) - mid
		far = maxf(far, p.dot(dir) + maxf(absf(p.dot(right)) / tx, absf(p.dot(up)) / ty) * margin)
	cam.look_at_from_position(mid + dir * far, mid)

func _set_up(job: Array) -> void:
	var kind: String = job[0]
	if kind == "hub":
		_hub()
		return
	_studio(1.0)
	_floor(3)
	var n: Node3D = H.piece(kind, world, Vector3.ZERO)
	H.pose(n, job[1])
	var dir := Vector3(0.42, 0.52, 1.0)
	if kind.begins_with("lamp_"):
		# A stretch of wall for the light to fall on.
		C.piece("wall", world, Vector3(0, 0, -0.45 if kind == "lamp_wall" else -1.6), 0.0, {"long": 5.0, "high": 3.4, "thick": 0.6 if kind != "lamp_wall" else 0.8})
		if kind == "lamp_wall":
			n.position.z = -0.05
		dir = Vector3(0.45, 0.28, 1.0)
	if kind == "winch_station" or kind == "freight_lift" or kind == "repair_bay":
		dir = Vector3(0.62, 0.62, 1.0)
	var box := _bounds(n)
	if kind in DOORS and kind != "call_post" and kind != "freight_lift":
		# Room beyond the opening, so an open door shows something behind it.
		C.piece("wall", world, Vector3(0.6, 0, -3.2), 0.0, {"long": 6.0, "high": 2.6})
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.65, 0.35)
		l.light_energy = 2.0
		l.omni_range = 5.0
		l.position = Vector3(0, 2.0, -1.8)
		world.add_child(l)
	if kind.begins_with("lamp_"):
		box = box.merge(AABB(Vector3(-1.2, 0, -0.3), Vector3(2.4, 0.2, 1.2)))
		if kind == "lamp_hanging" or kind == "lamp_tubes":
			box = box.merge(AABB(Vector3(-1.2, 0, 0), Vector3(2.4, 3.6, 0.1)))
	_frame(box, dir)

# All the doors in two rows, for a short clip of them working.
func _film_set() -> void:
	_studio(0.85)
	_floor(4)
	var spots := {"blast_door": Vector3(-6.6, 0, -4.2), "shutter": Vector3(0.6, 0, -4.2), "drop_gate": Vector3(6.6, 0, -4.2),
		"crank_door": Vector3(-7.4, 0, 2.6), "cage_gate": Vector3(0.6, 0, 2.6), "hatch": Vector3(5.6, 0, 2.6), "call_post": Vector3(8.8, 0, 3.4)}
	var names := {"blast_door": "1  BLAST DOOR", "shutter": "2  ROLLER SHUTTER", "drop_gate": "3  DROP GATE", "crank_door": "4  CRANK DOOR", "cage_gate": "5  CAGE GATE", "hatch": "6  HATCH", "call_post": "8  CALL POST"}
	for kind: String in spots:
		movers.append(H.piece(kind, world, spots[kind]))
		var l: Label3D = H.text(world, names[kind], spots[kind] + Vector3(0, 0.34, 1.9), 0.42, Color(0.95, 0.9, 0.75), H.BOLD, true)
		l.rotation_degrees.x = -50.0
	cam.fov = 36.0
	cam.look_at_from_position(Vector3(0.2, 15.0, 17.0), Vector3(0.2, 0.9, -0.6))

# Shut, opening, held open, closing.
func _film() -> bool:
	if f == 0:
		_film_set()
	var t := f / FPS
	var k := smoothstep(0.7, 2.7, t) * (1.0 - smoothstep(4.2, 5.8, t))
	for n: Node3D in movers:
		H.pose(n, k * 0.92)
	# Pictures lag a frame or two behind, so the first few are thrown away.
	if f >= 4:
		root.get_texture().get_image().save_png("%s/film_%03d.png" % [out, f - 4])
	f += 1
	if f % 15 == 0:
		print("saved frame ", f)
	return t > 6.3

# The home hub put together, seen from about where the game looks.
func _hub() -> void:
	_studio(0.62)
	_floor(4)
	C.wall_block(world, Rect2(-10.0, -7.6, 7.0, 1.0), 3.4)
	C.wall_block(world, Rect2(3.0, -7.6, 7.0, 1.0), 3.4)
	C.wall_block(world, Rect2(-10.9, -7.6, 1.0, 12.0), 2.0)
	C.wall_block(world, Rect2(9.9, -7.6, 1.0, 12.0), 2.0)
	var put := func(kind: String, x: float, z: float, turn := 0.0, k := 0.0) -> Node3D:
		var n: Node3D = H.piece(kind, world, Vector3(x, 0, z), turn)
		H.pose(n, k)
		return n
	put.call("blast_door", 0.0, -7.1, 0.0, 0.35)
	put.call("winch_station", -3.6, -3.8, 0.0, 0.15)
	put.call("console", -7.6, -5.6, 0.0, 0.6)
	put.call("breaker_board", 5.4, -6.2, 0.0, 0.34)
	put.call("repair_bay", 5.6, -1.4, -20.0, 0.25)
	put.call("freight_lift", -6.2, 0.6, 0.0, 0.0)
	put.call("call_post", -4.0, 2.2, 0.0, 1.0)
	put.call("cage_gate", 2.6, 4.2, 0.0, 0.5)
	put.call("lamp_flood", 8.4, -4.6, -30.0)
	put.call("lamp_beacon", 2.9, -5.9)
	put.call("lamp_beacon", -2.9, -5.9)
	put.call("lamp_wall", -5.4, -6.6)
	put.call("lamp_wall", 8.2, -6.6)
	put.call("lamp_hanging", 1.6, -0.6)
	# The player's robot, for size.
	var body: GDScript = load("res://scripts/robot_body.gd")
	bot = body.make(false, false)
	world.add_child(bot)
	bot.position = Vector3(-1.7, 0, -1.0)
	cam.fov = 42.0
	cam.look_at_from_position(Vector3(0, 16.0, 13.5), Vector3(0, 0.4, -1.4))

func _process(_d: float) -> bool:
	if jobs[0][0] == "film":
		return _film()
	if is_instance_valid(bot):
		bot.drive(1.0 / 30.0, Vector2.ZERO, Vector2(0.5, 1.0).normalized(), {})
	var i := f / 5
	if i >= jobs.size():
		return true
	if f % 5 == 0:
		_set_up(jobs[i])
	elif f % 5 == 4:
		var j: Array = jobs[i]
		var path := "%s/%s_%d.png" % [out, j[0], j[2]]
		root.get_texture().get_image().save_png(path)
		print("saved ", path.get_file())
	f += 1
	return false
