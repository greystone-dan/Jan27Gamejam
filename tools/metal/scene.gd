# One corner of a hall dressed with the steel kit, under dim lamps as in a level.
#   SCRIPT=scene tools/metal/shoot.sh out=/tmp/x
extends SceneTree
const C := preload("res://scripts/concrete.gd")
const M := preload("res://scripts/metalworks.gd")

var out := "/tmp/scene"
var f := 0
var cam: Camera3D
var world := Node3D.new()

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	root.add_child(world)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.008, 0.01, 0.013)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.3, 0.4, 0.55)
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ssao_enabled = true
	e.ssao_intensity = 3.0
	e.glow_enabled = true
	var w := WorldEnvironment.new()
	w.environment = e
	world.add_child(w)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.45, 0.62, 1.0)
	sun.light_energy = 0.5
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	for l in [[Vector3(-4.5, 3.6, -2.5), Color(1.0, 0.72, 0.38), 5.0], [Vector3(3.5, 4.2, -2.0), Color(1.0, 0.82, 0.55), 4.5],
			[Vector3(7.0, 2.5, 3.0), Color(0.4, 0.7, 1.0), 2.5], [Vector3(-1.0, 3.0, 3.5), Color(1.0, 0.6, 0.3), 2.0]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = 8.5
		o.shadow_enabled = true
		world.add_child(o)
	for x in range(-5, 6):
		for z in range(-3, 4):
			C.piece("slab", world, Vector3(x * 3, 0, z * 3), 0.0, {"long": 3.0, "wide": 3.0, "shade": 0.8 + ((x * 3 + z) % 3) * 0.05})
	for x in [-7.5, -2.5, 2.5, 7.5]:
		C.piece("wall", world, Vector3(x, 0, -5.3), 0.0, {"long": 5.0, "high": 3.4})
	var p := func(kind: String, x: float, z: float, turn := 0.0, o := {}) -> void: M.piece(kind, world, Vector3(x, 0, z), turn, o)
	p.call("fan", -7.8, -5.0, 0.0, {"lift": 1.2, "wide": 1.7})
	p.call("pipe_run", -4.2, -5.0, 0.0, {"long": 4.6})
	p.call("pipe_riser", -0.9, -5.0)
	p.call("duct_bend", 2.4, -5.0, 0.0, {"long": 4.0, "high": 2.8})
	p.call("ladder", 8.6, -5.0, 0.0, {"high": 3.4})
	p.call("vent", 6.2, -5.0)
	p.call("manifold", -6.4, -2.6)
	p.call("catwalk", 5.9, -2.3, 0.0, {"long": 3.6, "high": 1.7})
	p.call("stairs", 2.95, -2.3, 0.0, {"high": 1.7})
	p.call("frame", -1.8, -0.8, 90.0, {"long": 4.0, "high": 3.2})
	p.call("grate_open", 1.4, 0.4, 0.0, {"long": 3.2, "wide": 1.2})
	p.call("valve", -5.4, 0.7, 20.0)
	p.call("pipe_burst", -2.8, 2.9, -12.0)
	p.call("duct_fallen", 5.4, 1.0, 25.0)
	p.call("rail_bent", 2.4, 3.2, -6.0)
	p.call("cowl", 8.0, -0.2)
	cam = Camera3D.new()
	cam.fov = 40.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0.4, 10.0, 11.0), Vector3(0, 0.6, -1.4))

func _process(_d: float) -> bool:
	f += 1
	if f < 10:
		return false
	root.get_texture().get_image().save_png(out + "/together.png")
	print("saved together")
	return true
