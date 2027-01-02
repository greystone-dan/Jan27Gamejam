# The steel and pipework kit under lamps, for review pictures, each piece numbered and named.
#   SCRIPT=yard tools/metal/shoot.sh out=/tmp/x            (only=pipes,ducts for some boards)
extends SceneTree
const C := preload("res://scripts/concrete.gd")
const M := preload("res://scripts/metalworks.gd")

var out := "/tmp/metal"
var only: PackedStringArray = []
var f := 0
var shown := -1
var cam: Camera3D
var world := Node3D.new()
var stage: Node3D

# board: title, camera height scale, then rows of [kind, name, x, z, turn, options]
const BOARDS := {
	"pipes": ["PIPES", [
		["pipe_run", "Wall pipe run", -5.6, -3.2, 0.0, {"wall": 4.6}],
		["pipe_riser", "Riser with valve", -1.0, -3.2, 0.0, {"wall": 2.4}],
		["pipe_bridge", "Overhead pipe rack", 5.2, -3.0, 0.0, {"long": 5.0, "high": 2.8}],
		["pipe_bend", "Pipe corner", -6.0, 1.0, 0.0, {}],
		["valve", "Valve station", -1.6, 0.6, 0.0, {}],
		["manifold", "Manifold", 2.6, 0.8, 0.0, {}],
		["pipe_burst", "Burst pipe", 6.6, 1.4, -8.0, {}]]],
	"ducts": ["DUCTS AND VENTS", [
		["duct", "Wall duct", -5.0, -3.0, 0.0, {"wall": 4.4}],
		["duct_bend", "Duct drop and intake", 0.0, -3.0, 0.0, {"wall": 3.4}],
		["fan", "Extractor fan", 3.6, -3.0, 0.0, {"wall": 2.4}],
		["vent", "Louvre vent", 6.6, -3.0, 0.0, {"wall": 2.4}],
		["duct_fallen", "Fallen duct", -2.6, 1.0, 15.0, {}],
		["cowl", "Air stack", 2.6, 0.8, 0.0, {}]]],
	"girders": ["GIRDERS", [
		["truss", "Lattice girder", -3.4, -3.4, 0.0, {"long": 5.6, "high": 2.4, "held": true}],
		["girder", "I beam", 4.0, -3.4, 0.0, {"long": 5.0, "high": 2.8, "held": true}],
		["column", "Steel column", -6.6, 0.2, 0.0, {"high": 3.2}],
		["frame", "Portal frame", -2.0, 0.0, 0.0, {"long": 4.6, "high": 3.0}],
		["girder_fallen", "Fallen girder", 4.6, 1.2, 12.0, {}]]],
	"walkways": ["CATWALKS, STAIRS AND LADDER", [
		["catwalk", "Catwalk", -4.6, -2.6, 0.0, {"long": 4.2, "high": 1.8}],
		["catwalk_corner", "Catwalk corner", -0.9, -2.6, 0.0, {"high": 1.8}],
		["stairs", "Stairs", 2.9, -2.4, 62.0, {"high": 1.8}],
		["ladder", "Caged ladder", 7.0, -3.0, 0.0, {"wall": 2.0, "high": 2.8}],
		["catwalk_broken", "Broken catwalk", -0.4, 2.0, 0.0, {"long": 4.8, "high": 1.8}]]],
	"rails": ["RAILINGS, FENCE AND GRATES", [
		["rail", "Handrail", -5.0, -2.4, 0.0, {}],
		["rail_bent", "Smashed handrail", -0.6, -2.4, 0.0, {}],
		["fence", "Mesh partition", 4.4, -2.6, 0.0, {"long": 4.0}],
		["grate", "Drain grating", -3.0, 1.2, 0.0, {"long": 3.4, "wide": 1.4}],
		["grate_open", "Lifted grating", 2.6, 0.8, 0.0, {"long": 3.4, "wide": 1.4}]]],
}
const WALL_PIECES := ["pipe_run", "pipe_riser", "duct", "duct_bend", "fan", "vent", "ladder"]

var names: Array = []

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		if a.begins_with("only="):
			only = a.substr(5).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	for b: String in BOARDS:
		if only.is_empty() or b in only:
			names.append(b)
	root.add_child(world)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.012, 0.014, 0.018)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.4, 0.46, 0.55)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ssao_enabled = true
	e.ssao_intensity = 2.5
	e.glow_enabled = true
	var w := WorldEnvironment.new()
	w.environment = e
	world.add_child(w)
	for s in [[Color(1.0, 0.92, 0.82), 1.8, Vector3(-0.8, -0.55, 0)], [Color(0.45, 0.65, 1.0), 0.8, Vector3(-0.45, 2.3, 0)]]:
		var l := DirectionalLight3D.new()
		l.light_color = s[0]
		l.light_energy = s[1]
		l.rotation = s[2]
		l.shadow_enabled = true
		l.directional_shadow_max_distance = 60.0
		world.add_child(l)
	for x in range(-6, 7):
		for z in range(-7, 4):
			C.piece("slab", world, Vector3(x * 4, 0, z * 4), 0.0, {"shade": 0.7 + ((x * 3 + z) % 3) * 0.04})
	cam = Camera3D.new()
	cam.fov = 34.0
	world.add_child(cam)

func _label(text: String, at: Vector3, px: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = px
	l.pixel_size = 0.005
	l.outline_size = px / 3
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.render_priority = 10
	l.outline_render_priority = 9
	l.position = at
	stage.add_child(l)

func _build(board: String) -> void:
	if stage:
		stage.free()
	stage = Node3D.new()
	world.add_child(stage)
	var number := 0
	for b: String in BOARDS:
		if b == board:
			break
		number += BOARDS[b][1].size()
	for row: Array in BOARDS[board][1]:
		number += 1
		var o: Dictionary = row[5]
		var at := Vector3(row[2], 0, row[3])
		if row[0] in WALL_PIECES:
			C.piece("wall", stage, at + Vector3(0, 0, -0.38), 0.0, {"long": o.get("wall", 3.0), "high": 3.2})
		var p := M.piece(row[0], stage, at, row[4], o)
		if o.get("held", false):
			# Overhead pieces are shown resting on two concrete pillars.
			for s in [-1.0, 1.0]:
				C.piece("pillar", stage, at + Vector3(s * (float(o.long) / 2.0 - 0.3), 0, 0), 0.0, {"high": float(o.high) - (0.23 if row[0] == "girder" else 0.06), "wide": 0.6})
		var size: Vector2 = p.get_meta("size")
		var front: float = at.z + (size.y if row[0] in WALL_PIECES else size.y / 2.0) + 0.55
		if row[0] == "grate_open":
			front = at.z + 1.8
		if row[0] == "stairs":
			front = at.z + 1.9
		if row[0] == "pipe_bend":
			front = at.z + 1.9
		_label("%d. %s" % [number, row[1]], Vector3(at.x, 0.15, front), 54)
	_label(BOARDS[board][0], Vector3(0, 0.2, 4.2), 72)

func _process(_d: float) -> bool:
	f += 1
	var i := (f - 1) / 8
	if i >= names.size():
		return true
	if i != shown:
		shown = i
		_build(names[i])
		cam.look_at_from_position(Vector3(0, 11.0, 13.5), Vector3(0, 0.6, -0.5))
	if f % 8 == 0:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, names[i]])
		print("saved ", names[i])
	return false
