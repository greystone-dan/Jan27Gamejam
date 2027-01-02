# Pictures of the machinery: each machine alone beside the player robot for size, then all of them
# set out on one floor. Renders go to out=; compose.py puts the names on.
#   SCRIPT=yard tools/machines/shoot.sh out=/tmp/m [only=press,furnace] [angle=35]
extends SceneTree
const C := preload("res://scripts/concrete.gd")
const M := preload("res://scripts/kit_machines.gd")

const ORDER := ["arm", "rail_arm", "conveyor", "turn", "hopper", "press", "stamp", "furnace", "ladle", "crane", "cradle", "table", "vat"]

var out := "/tmp/machines"
var only: Array = ORDER
var angle := 32.0
var wait := 5
var f := 0
var shot := 0
var label := ""
var cam: Camera3D
var world := Node3D.new()
var shown: Node3D
var man: Node3D

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		elif a.begins_with("angle="):
			angle = float(a.substr(6))
	DirAccess.make_dir_recursive_absolute(out)
	root.add_child(world)
	root.msaa_3d = Viewport.MSAA_4X
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.018, 0.02, 0.024)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.4, 0.46, 0.55)
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ssao_enabled = true
	e.ssao_intensity = 2.5
	e.glow_enabled = true
	var w := WorldEnvironment.new()
	w.environment = e
	world.add_child(w)
	for s in [[Color(1.0, 0.93, 0.83), 1.9, Vector3(-0.85, -0.55, 0), true], [Color(0.45, 0.65, 1.0), 0.9, Vector3(-0.45, 2.2, 0), false], [Color(1.0, 0.8, 0.6), 0.35, Vector3(-0.2, 0.9, 0), false]]:
		var l := DirectionalLight3D.new()
		l.light_color = s[0]
		l.light_energy = s[1]
		l.rotation = s[2]
		l.shadow_enabled = s[3]
		l.directional_shadow_max_distance = 60.0
		world.add_child(l)
	for x in range(-14, 15):
		for z in range(-14, 15):
			C.piece("slab", world, Vector3(x * 4, 0, z * 4), 0.0, {"shade": 0.64 + (absi(x * 3 + z) % 3) * 0.06})
	cam = Camera3D.new()
	cam.fov = 35.0
	world.add_child(cam)

# The player robot, about 1.8 m, to judge size by.
func _scale_figure(at: Vector3) -> Node3D:
	var n: Node3D = load("res://scripts/robot_body.gd").make(true)
	world.add_child(n)
	n.position = at
	for i in 3:
		n.drive(0.1, Vector2.ZERO, Vector2(0, 1))
	return n

func _bounds(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if not m.mesh:
			continue
		var b: AABB = m.global_transform * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func _look(box: AABB, turn: float, up: float, fill := 1.0) -> void:
	var mid := box.get_center()
	var back := Vector3(sin(deg_to_rad(turn)), 0, cos(deg_to_rad(turn))).rotated(Vector3(cos(deg_to_rad(turn)), 0, -sin(deg_to_rad(turn))), -deg_to_rad(up))
	var far := box.size.length() * 0.5 / tan(deg_to_rad(cam.fov * 0.5)) * 0.92 * fill
	cam.look_at_from_position(mid + back * far, mid)

func _process(_d: float) -> bool:
	f += 1
	var total := only.size() + 2
	if shot >= total:
		return true
	if f == 1:
		if shown:
			shown.queue_free()
		if man:
			man.queue_free()
			man = null
		shown = Node3D.new()
		world.add_child(shown)
		if shot < only.size():
			var m := M.piece(only[shot], shown, Vector3.ZERO)
			var size: Vector2 = m.get_meta("size")
			man = _scale_figure(Vector3(-size.x / 2.0 - 0.75, 0, size.y * 0.25))
		else:
			# Everything on one floor, in three rows.
			var spots := {"rail_arm": Vector2(-9, -5), "hopper": Vector2(-3.6, -5), "furnace": Vector2(0.6, -5), "crane": Vector2(8, -5),
				"press": Vector2(-9, 0), "stamp": Vector2(-5, 0), "cradle": Vector2(-1.2, 0), "ladle": Vector2(2.8, 0), "vat": Vector2(7.2, 0),
				"arm": Vector2(-9, 5), "conveyor": Vector2(-3.8, 5), "turn": Vector2(0.4, 5), "table": Vector2(4.4, 5)}
			for k: String in spots:
				M.piece(k, shown, Vector3(spots[k].x, 0, spots[k].y))
	if f == wait:
		if shot < only.size():
			label = only[shot]
			var box := _bounds(shown)
			box = box.merge(AABB(man.position - Vector3(0.4, 0, 0.4), Vector3(0.8, 1.9, 0.8)))
			_look(box, angle, 24.0, 1.05)
		elif shot == only.size():
			label = "all_high"
			cam.fov = 40.0
			cam.look_at_from_position(Vector3(0, 15, 17), Vector3(-0.3, 0.4, 0.3))
		else:
			label = "all_low"
			cam.fov = 40.0
			cam.look_at_from_position(Vector3(-14, 6.5, 14), Vector3(-2, 1.4, -0.5))
	# The camera moved on the frame above, so take the picture a little later.
	if f == wait * 2:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, label])
		print("saved ", label)
		if shot < only.size():
			# Where the machine and the robot sit in the picture, for compose.py to crop to.
			var box := _bounds(shown).merge(AABB(man.position - Vector3(0.4, 0, 0.4), Vector3(0.8, 1.9, 0.8)))
			var rect := Rect2(cam.unproject_position(box.get_endpoint(0)), Vector2.ZERO)
			for i in 8:
				rect = rect.expand(cam.unproject_position(box.get_endpoint(i)))
			var file := FileAccess.open("%s/%s.json" % [out, label], FileAccess.WRITE)
			file.store_string(JSON.stringify([rect.position.x, rect.position.y, rect.end.x, rect.end.y, root.get_visible_rect().size.x]))
		shot += 1
		f = 0
	return false
