# Pictures of the props in scripts/clutter.gd, under the same lamps as the concrete kit.
#   tools/props/shoot.sh out=/tmp/props [only=crate,drum] [scene=1]
# One picture a prop (whole on the left, broken on the right), or a dressed corner with scene=1.
extends SceneTree
const C := preload("res://scripts/concrete.gd")
const P := preload("res://scripts/clutter.gd")

var out := "/tmp/props"
var only: PackedStringArray
var scene := false
var f := 0
var cam: Camera3D
var world := Node3D.new()
var shown := Node3D.new()
var views := []

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("only="):
			only = a.substr(5).split(",")
		if a == "scene=1":
			scene = true
	DirAccess.make_dir_recursive_absolute(out)
	root.add_child(world)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.015, 0.018, 0.022)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.4, 0.48, 0.58)
	e.ambient_light_energy = 0.3 if scene else 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ssao_enabled = true
	e.ssao_intensity = 3.0
	e.glow_enabled = true
	var w := WorldEnvironment.new()
	w.environment = e
	world.add_child(w)
	var suns := [[Color(1.0, 0.92, 0.82), 0.55 if scene else 1.6, Vector3(-0.8, -0.55, 0)], [Color(0.45, 0.65, 1.0), 0.35 if scene else 0.7, Vector3(-0.45, 2.3, 0)]]
	for s in suns:
		var l := DirectionalLight3D.new()
		l.light_color = s[0]
		l.light_energy = s[1]
		l.rotation = s[2]
		l.shadow_enabled = true
		l.directional_shadow_max_distance = 30.0
		world.add_child(l)
	world.add_child(shown)
	cam = Camera3D.new()
	cam.fov = 40.0
	world.add_child(cam)
	for x in range(-5, 6):
		for z in range(-4, 5):
			C.piece("slab_cracked" if (x * 7 + z * 5) % 6 == 0 else "slab", world, Vector3(x * 4, 0, z * 4), 0.0, {"shade": 0.72 + ((x * 3 + z + 30) % 3) * 0.05})
	if scene:
		_scene()
	else:
		for k: String in P.KINDS:
			if only.is_empty() or k in only:
				views.append(k)

func _scene() -> void:
	var p := func(kind: String, x: float, z: float, turn := 0.0, o := {}) -> void:
		var n := P.piece(kind, world, Vector3(x, 0, z), turn, o)
		if kind == "work_light" and not o.get("broken", false):
			var l := SpotLight3D.new()
			l.light_color = Color(1.0, 0.85, 0.6)
			l.light_energy = 7.0
			l.spot_range = 9.0
			l.spot_angle = 55.0
			l.shadow_enabled = true
			l.position = Vector3(0, 1.72, 0.15)
			l.rotation = Vector3(-0.28, PI, 0)
			n.add_child(l)
	C.wall_block(world, Rect2(-7.5, -4.6, 15.0, 0.6), 2.6, 0.8)
	C.wall_block(world, Rect2(-7.5, -4.0, 0.6, 7.0), 2.6, 0.8)
	# Workshop along the back wall.
	p.call("lockers", -5.6, -3.65)
	p.call("lockers", -4.15, -3.65, 0.0, {"broken": true, "seed": 9})
	p.call("tool_bench", -2.15, -3.5)
	p.call("tool_chest", -0.5, -3.55)
	p.call("shelving", 1.05, -3.6)
	p.call("console", 3.0, -3.45, 0.0, {"seed": 2})
	p.call("tape_cabinet", 4.25, -3.6)
	p.call("tape_cabinet", 5.15, -3.6, 0.0, {"seed": 4})
	p.call("extinguisher", 5.95, -3.75)
	# The office corner.
	p.call("desk", -5.8, -1.0, 90.0)
	p.call("chair", -5.0, -0.8, -105.0)
	p.call("terminal", -6.3, 0.9, 90.0, {"seed": 7})
	p.call("litter", -4.7, 0.3)
	# Stores on the right.
	p.call("crate_stack", 5.7, -1.4, -75.0, {"seed": 3})
	p.call("drum_group", 5.6, 0.6, 10.0)
	p.call("pallet_stack", 3.9, -1.0, 8.0)
	p.call("drum", 4.2, 1.9, 0.0, {"seed": 2, "broken": true})
	p.call("cable_spool", 2.7, 0.4, 35.0)
	p.call("gas_rack", 5.7, 2.6, -55.0)
	# The scrapping floor.
	p.call("scrap_heap", -1.3, -0.5, 20.0)
	p.call("parts_bin", 0.5, -1.4, -15.0)
	p.call("hand_cart", 1.1, 0.9, 55.0)
	p.call("work_light", -0.2, -2.2, 10.0)
	p.call("work_light", 3.4, 2.4, -55.0)
	p.call("crate_steel", -2.9, 1.2, 25.0, {"broken": true})
	p.call("crate", -3.9, 2.0, 12.0)
	p.call("robot_torso", -2.0, 2.0, -30.0, {"seed": 3})
	p.call("robot_arm", -0.9, 1.9, 40.0)
	p.call("debris", -6.0, 2.6, 0.0)
	p.call("pallet", 1.9, 2.5, -20.0, {"broken": true})
	p.call("litter", 0.6, 1.6, 40.0, {"seed": 11})
	for s in [[Vector3(-4.5, 2.4, -2.0), Color(1.0, 0.75, 0.45), 2.0], [Vector3(2.5, 2.6, -1.8), Color(0.55, 0.75, 1.0), 1.6]]:
		var l := OmniLight3D.new()
		l.position = s[0]
		l.light_color = s[1]
		l.light_energy = s[2]
		l.omni_range = 6.0
		l.shadow_enabled = true
		world.add_child(l)
	views = [["corner", Vector3(0.2, 8.2, 9.6), Vector3(-0.1, 0.2, -1.2)], ["workshop", Vector3(-1.4, 3.3, 1.4), Vector3(-2.8, 0.8, -3.3)],
		["stores", Vector3(0.8, 3.6, 4.2), Vector3(4.4, 0.5, -1.0)], ["scrap", Vector3(-1.2, 2.9, 4.0), Vector3(-0.8, 0.3, 0.2)]]

# Both states of one prop side by side, and the camera backed off until they fit.
func _show(kind: String) -> void:
	for c in shown.get_children():
		c.free()
	var pair := [P.piece(kind, shown, Vector3.ZERO, 0.0, {"seed": 7}), P.piece(kind, shown, Vector3.ZERO, 0.0, {"seed": 7, "broken": true})]
	var boxes := []
	for n: Node3D in pair:
		var box := AABB()
		var first := true
		for m in n.find_children("*", "VisualInstance3D", true, false):
			var bit: AABB = m.global_transform * m.get_aabb()
			box = bit if first else box.merge(bit)
			first = false
		boxes.append(box)
	var whole: bool = P.KINDS[kind][1] == ""
	var gap := maxf(0.25, maxf(boxes[0].size.x, boxes[1].size.x) * 0.15)
	var all: AABB = boxes[0]
	if whole:
		pair[1].free()
	else:
		pair[0].position.x = -boxes[0].end.x - gap / 2.0
		pair[1].position.x = -boxes[1].position.x + gap / 2.0
		boxes[0].position.x += pair[0].position.x
		boxes[1].position.x += pair[1].position.x
		all = boxes[0].merge(boxes[1])
	pair[0].rotation.y = 0.0
	var mid := all.get_center()
	var wide := maxf(all.size.x * 0.5625 + all.size.z * 0.3, all.size.y * 0.8 + all.size.z * 0.55)
	var far := maxf(0.95, wide / (2.0 * tan(deg_to_rad(20.0))) * 1.22)
	cam.look_at_from_position(mid + Vector3(0.22, 0.55, 0.9).normalized() * far, mid + Vector3(0, -0.02, 0))

func _process(_d: float) -> bool:
	f += 1
	var i := (f - 1) / 6
	if i >= views.size():
		return true
	if (f - 1) % 6 == 0:
		if scene:
			cam.look_at_from_position(views[i][1], views[i][2])
		else:
			_show(views[i])
	if f % 6 == 0:
		var name_: String = views[i][0] if scene else views[i]
		root.get_texture().get_image().save_png("%s/%s.png" % [out, name_])
		print("saved ", name_)
	return false
