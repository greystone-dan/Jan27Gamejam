# The whole concrete kit laid out under lamps, for pictures.
#   godot --path . --script tools/concrete/yard.gd -- out=/tmp/x
extends SceneTree
const C := preload("res://scripts/concrete.gd")

var out := "/tmp/yard"
var f := 0
var cam: Camera3D
var world := Node3D.new()
# name, camera place, point looked at
const VIEWS := [["kit_all", Vector3(0, 13, 17), Vector3(0, 0.6, 0)], ["kit_pillars", Vector3(-9, 4.6, 4.5), Vector3(-7, 1.4, -5)],
	["kit_walls", Vector3(5, 5.5, 5), Vector3(6.5, 1.2, -5.5)], ["kit_blocks", Vector3(-3, 5.5, 10.5), Vector3(-2, 0.3, 2.5)],
	["kit_factory", Vector3(3, 6.5, 17), Vector3(3, 1.2, 7)],
	["kit_hub", Vector3(25, 9, 13), Vector3(23, 1.6, -2)],
	["kit_new", Vector3(-26, 8.5, 11.5), Vector3(-26, 1.0, -1.0)]]

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	root.add_child(world)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.012, 0.015)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.35, 0.42, 0.5)
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ssao_enabled = true
	e.ssao_intensity = 3.0
	e.glow_enabled = true
	var w := WorldEnvironment.new()
	w.environment = e
	world.add_child(w)
	for s in [[Color(1.0, 0.94, 0.86), 1.5, Vector3(-0.75, -0.6, 0)], [Color(0.45, 0.65, 1.0), 0.5, Vector3(-0.5, 2.3, 0)]]:
		var l := DirectionalLight3D.new()
		l.light_color = s[0]
		l.light_energy = s[1]
		l.rotation = s[2]
		l.shadow_enabled = true
		l.directional_shadow_max_distance = 60.0
		world.add_child(l)
	for x in range(-4, 5):
		for z in range(-3, 4):
			var kind := "slab_cracked" if (x * 7 + z * 5) % 6 == 0 else "slab"
			C.piece(kind, world, Vector3(x * 4, 0, z * 4), 0.0, {"shade": 0.86 + ((x * 3 + z) % 3) * 0.05})
	var p := func(kind: String, x: float, z: float, turn := 0.0, o := {}) -> void: C.piece(kind, world, Vector3(x, 0, z), turn, o)
	p.call("pillar", -11.0, -5.5)
	p.call("pillar_round", -8.5, -5.5)
	p.call("pillar_broken", -6.0, -5.0)
	p.call("buttress", -3.8, -6.0)
	p.call("wall", 0.2, -7.0, 0.0, {"long": 5.0})
	p.call("doorway", 6.0, -7.0, 0.0)
	p.call("wall_broken", 11.5, -6.5, 0.0, {"long": 4.5})
	p.call("corner", -10.0, 0.0)
	p.call("pipe", 9.5, -2.5, 20.0)
	p.call("fallen", 5.0, -2.0, -15.0)
	p.call("beam", 0.0, -3.0, 0.0, {"long": 7.0, "high": 4.6})
	p.call("barrier", -5.5, 2.0, 10.0)
	p.call("block", -2.2, 2.2, -8.0)
	p.call("blocks", 1.5, 2.6, 5.0)
	p.call("ramp", 6.0, 2.8, 180.0)
	p.call("steps", 10.0, 2.5)
	p.call("rubble", -8.5, 4.0)
	p.call("gantry", -5.0, 8.0, 12.0)
	p.call("conveyor", 2.5, 8.0, -8.0)
	p.call("plinth", 8.0, 8.5, 15.0)
	p.call("wall_angle", 12.5, 7.0, 45.0, {"long": 3.5, "high": 2.4})
	for x in range(5, 8):
		for z in range(-3, 4):
			C.floor_slab(world, Rect2(x * 4 - 2, z * 4 - 2, 4, 4), [0.88, 0.96][(x + z) & 1])
	p.call("great_pillar", 23.0, -2.0)
	p.call("door_frame", 20.0, 4.5)
	C.wall_block(world, Rect2(21.9, 4.0, 6.0, 1.0), 3.0)
	C.wall_block(world, Rect2(19.0, -9.0, 10.0, 1.0), 3.0)
	p.call("pilaster", 22.0, -7.9)
	p.call("pilaster", 26.0, -7.9)
	for x in range(-9, -4):
		for z in range(-3, 3):
			C.floor_slab(world, Rect2(x * 4 - 2, z * 4 - 2, 4, 4), [0.88, 0.96][(x + z) & 1])
	p.call("wall_breach", -29.5, -5.0, 0.0, {"long": 5.0})
	p.call("arch", -22.8, -5.0)
	p.call("pillar_ribbed", -34.0, -2.0, 20.0)
	p.call("slab_stack", -31.0, 1.0, 12.0)
	p.call("teeth", -25.5, 0.5, -8.0)
	p.call("parapet", -20.5, 2.0, 10.0, {"long": 4.0})
	cam = Camera3D.new()
	cam.fov = 45.0
	world.add_child(cam)

func _process(_d: float) -> bool:
	f += 1
	var i := (f - 1) / 6
	if i >= VIEWS.size():
		return true
	cam.look_at_from_position(VIEWS[i][1], VIEWS[i][2])
	if f % 6 == 0:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, VIEWS[i][0]])
		print("saved ", VIEWS[i][0])
	return false
