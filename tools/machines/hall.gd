# The machines set out as a working hall of the factory, under the game's sort of light.
#   SCRIPT=hall tools/machines/shoot.sh out=/tmp/m      (METHOD=gl_compatibility for the browser look)
extends SceneTree
const C := preload("res://scripts/concrete.gd")
const M := preload("res://scripts/kit_machines.gd")
const Weld := preload("res://scripts/weld.gd")
const Body := preload("res://scripts/robot_body.gd")

const VIEWS := [["hall", Vector3(0, 13.5, 12.5), Vector3(0, 0.4, -1.2)],
	["hall_furnace", Vector3(-1.0, 6.0, 4.5), Vector3(-6.5, 1.3, -4.0)],
	["hall_line", Vector3(9.5, 5.5, 8.0), Vector3(1.5, 0.9, 0.0)]]

var out := "/tmp/hall"
var t := 1.4
var f := 0
var view := 0
var cam: Camera3D
var world := Node3D.new()
var machines: Array = []
var man: Node3D

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	root.add_child(world)
	root.msaa_3d = Viewport.MSAA_4X
	var plain := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.006, 0.008, 0.011)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.36, 0.45, 0.58)
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ssao_enabled = true
	e.ssao_intensity = 3.0
	e.glow_enabled = true
	e.fog_enabled = true
	e.fog_light_color = Color(0.04, 0.055, 0.07) * (0.3 if plain else 1.0)
	e.fog_density = 0.012
	var w := WorldEnvironment.new()
	w.environment = e
	world.add_child(w)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.5, 0.66, 1.0)
	moon.light_energy = 0.55
	moon.rotation = Vector3(-0.95, 0.55, 0)
	moon.shadow_enabled = true
	world.add_child(moon)
	for x in range(-5, 6):
		for z in range(-4, 5):
			C.piece("slab", world, Vector3(x * 4, 0, z * 4), 0.0, {"shade": 0.72 + (absi(x * 3 + z) % 3) * 0.08})
	C.wall_block(world, Rect2(-14, -8.6, 28, 1.0), 3.2)
	C.wall_block(world, Rect2(-14.5, -8.6, 1.0, 16), 3.2)
	for x in [-10.5, -3.0, 4.5, 11.5]:
		C.piece("pilaster", world, Vector3(x, 0, -7.4), 0.0, {"high": 3.4})
	for p in [["furnace", -8.5, -5.6, 0.0], ["ladle", -4.8, -4.4, -20.0], ["hopper", 12.2, 1.0, -30.0], ["press", -0.8, -5.6, 0.0],
			["stamp", 2.4, -5.9, 0.0], ["vat", -10.8, 0.4, 90.0], ["crane", 7.6, -2.2, 0.0],
			["conveyor", -2.4, -0.6, 0.0], ["conveyor", 2.6, -0.6, 0.0], ["turn", 6.2, -0.6, 180.0],
			["arm", -2.6, -2.4, 0.0], ["arm", 2.2, 1.4, 180.0], ["rail_arm", -6.0, 3.6, 0.0],
			["cradle", 8.0, 2.8, -25.0], ["table", -0.6, 4.4, 0.0]]:
		var o := {"tool": "weld"} if p[0] == "arm" and p[2] > 0.0 else {}
		var m := M.piece(p[0], world, Vector3(p[1], 0, p[2]), p[3], o)
		machines.append(m)
		M.run(m, t + machines.size() * 0.7)
	# Work lamps, each over one station.
	for l in [[Vector3(-0.5, 4.6, -3.6), Color(1.0, 0.82, 0.55), 5.0], [Vector3(-6.0, 4.6, 4.2), Color(1.0, 0.82, 0.55), 3.5],
			[Vector3(7.6, 5.2, -1.4), Color(0.75, 0.85, 1.0), 3.5], [Vector3(3.5, 4.2, 2.0), Color(1.0, 0.75, 0.45), 3.0],
			[Vector3(-10.5, 4.0, -0.5), Color(0.55, 1.0, 0.6), 2.0], [Vector3(-0.6, 3.6, 5.0), Color(1.0, 0.88, 0.65), 2.5],
			[Vector3(12.0, 4.6, 1.6), Color(1.0, 0.7, 0.4), 3.0]]:
		var lamp := SpotLight3D.new()
		lamp.position = l[0]
		lamp.light_color = l[1]
		lamp.light_energy = l[2] * 2.2
		lamp.spot_range = 10.0
		lamp.spot_angle = 48.0
		lamp.spot_attenuation = 0.8
		lamp.rotation.x = -PI / 2
		lamp.shadow_enabled = true
		world.add_child(lamp)
	man = Body.make(true)
	world.add_child(man)
	man.position = Vector3(0.2, 0, 2.6)
	cam = Camera3D.new()
	cam.fov = 48.0
	world.add_child(cam)

func _process(_d: float) -> bool:
	if view >= VIEWS.size():
		return true
	cam.look_at_from_position(VIEWS[view][1], VIEWS[view][2])
	f += 1
	if view == 0 and f == 2:
		for i in 3:
			man.drive(0.1, Vector2.ZERO, Vector2(-1, -0.4))
	if f == 6:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, VIEWS[view][0]])
		print("saved ", VIEWS[view][0])
		view += 1
		f = 0
	return false
