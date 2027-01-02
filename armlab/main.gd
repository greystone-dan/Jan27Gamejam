extends Node3D
# Rope arm lab: watch the arm's machinery work, or drive it yourself. Made for a phone as well as a PC.
const Robot := preload("res://robot_body.gd")
const RopeArm := preload("res://rope_arm.gd")
const BaseWinch := preload("res://base_winch.gd")
const Combo := preload("res://combo.gd")
const Sfx := preload("res://sfx.gd")
const WINCH := Vector3(0.9, 0, -8.0)
const BASE := Vector3(0.9, 0.72, -7.2)
const FULL_PULL := 240.0          # screen pixels for the longest throw
const CATCH := 1.0                # the loop is wide: anything this close to where it lands is caught
const CRATE := Vector3(0.6, 0.0, 3.0)
const VIEWS := ["arm", "drum", "winch", "all", "game"]
# part: label, and what it says while it is working
const PARTS := ["line_in", "axle", "drum", "line_out", "keep", "motor", "ratchet", "spring", "elbow", "rollers", "hand", "loop", "head",
	"w_drum", "w_motor", "w_brake", "w_chain", "w_guide"]

var robot: Node3D
var arm: Node3D
var combo := Combo.new()
var sfx: Node
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var face := 0.0
var camera: Camera3D
var key: OmniLight3D
var crate: Node3D
var ring: Node3D
var winch: Node3D
var near_cam: Camera3D           # the small picture of the base winch
var near_view: SubViewport
# The slingshot: pull back, let go.
var pulling := false
var pull_power := 0.0
var pull_way := Vector2.ZERO     # where the loop will go, on the floor
var _pull_from := Vector2.ZERO
var _pull_to := Vector2.ZERO
var _pull_basis := Basis()
var _pull_id := -9
var view := "arm"
var slow := false
var labels := true
var orbit := Vector2(0, 0)
var show_at := -1
var show_t := 0.0
var caption := ""
var wish := Vector2.ZERO
var filming := false
var at_limit := false
var _eye := Vector3(0, 1, 0)
var _off := Vector3(-3, 1, 0)
var _stick_id := -1
var _stick_from := Vector2.ZERO
var _stick := Vector2.ZERO
var _turn_id := -1
var _press := {}
var _held := {}
var _buttons := {}
var _down := {}
var _over: Control
var _title: Label
var _font: Font
var _seen := {}
var _march := 0.0
var _was_limit := false
var _last_hum := 0.0
var _kick := 0.0
var _near_on := 0

func _ready() -> void:
	# The same build holds the electric club: on the web at #volt, on the PC when the program is called ElectricClub.
	var wanted := str(JavaScriptBridge.eval("location.hash")) == "#volt" if OS.has_feature("web") else OS.get_executable_path().get_file().begins_with("ElectricClub")
	if wanted and (get_script() as Script).resource_path.ends_with("/main.gd"):
		set_process(false)
		set_process_input(false)
		get_tree().change_scene_to_file.call_deferred("res://volt.tscn")
		return
	var args := OS.get_cmdline_user_args()
	var cheap := OS.has_feature("web") or "light" in args
	sfx = Sfx.new()
	add_child(sfx)
	_room(cheap)
	robot = Robot.make(cheap and not "small" in args, "small" in args)
	add_child(robot)
	arm = _fit(cheap, "small" in args)
	arm.base = BASE
	arm.event.connect(_heard)
	winch = BaseWinch.fit(arm, cheap, "small" in args)
	add_child(winch)
	winch.position = WINCH
	camera = Camera3D.new()
	camera.fov = 36.0
	camera.near = 0.05
	add_child(camera)
	camera.current = true
	_ui()
	get_window().size_changed.connect(_fit_screen)
	_fit_screen()
	filming = "film" in args
	if "clean" in args:
		_over.get_parent().hide()
	for a in args:
		if a.begins_with("view="):
			view = a.substr(5)
	if filming:
		for id in _buttons:
			_buttons[id].hide()
	if not "still" in args:
		_start_show()
	# Filming in parts: play this many frames unseen first.
	for a in args:
		if a.begins_with("skip="):
			for i in int(a.substr(5)):
				_process(1.0 / 30)

func _fit(cheap: bool, little: bool) -> Node3D:
	return RopeArm.fit(robot, cheap, little)

func _paint(color: Color, metal := 0.0, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	return m

func _block(parent: Node, size: Vector3, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	parent.add_child(node)
	return node

func _wheel(parent: Node, r: float, wide: float, mat: Material, at := Vector3.ZERO, along := Vector3.RIGHT) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = wide
	mesh.radial_segments = 32
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	node.basis = Basis(Quaternion(Vector3.UP, along))
	parent.add_child(node)
	return node

func _room(cheap: bool) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.17, 0.19, 0.215)
	# Soft boxes overhead, seen only as reflections in the metal.
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	var code := Shader.new()
	code.code = "shader_type sky;\nvoid sky() {\n\tvec3 d = EYEDIR;\n\tfloat top = smoothstep(0.55, 0.7, d.y) * step(0.0, sin(d.x * 9.0 + 1.0));\n\tfloat wall = smoothstep(0.02, 0.06, 0.16 - abs(d.y - 0.22)) * smoothstep(0.1, 0.0, abs(fract(atan(d.x, d.z) / TAU * 3.0) - 0.5) - 0.2);\n\tCOLOR = mix(vec3(0.02, 0.022, 0.025), vec3(0.13, 0.15, 0.17), smoothstep(-0.2, 0.6, d.y)) + vec3(1.0, 0.95, 0.88) * top * 1.6 + vec3(1.0, 0.72, 0.45) * wall * 0.9;\n}"
	sm.shader = code
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64 if cheap else Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.58, 0.66)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.25
	env.fog_enabled = true
	env.fog_light_color = Color(0.17, 0.19, 0.215)
	env.fog_density = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, -0.75, 0)
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.light_energy = 2.5
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 16.0
	add_child(sun)
	# A cool light from behind picks the black cable out of the dark.
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(-0.5, 2.3, 0)
	rim.light_color = Color(0.72, 0.85, 1.0)
	rim.light_energy = 1.5
	add_child(rim)
	var floor_ := _paint(Color(0.085, 0.092, 0.10), 0.0, 0.9)
	var lines := _paint(Color(0.045, 0.049, 0.054), 0.0, 0.95)
	_block(self, Vector3(40, 0.2, 40), floor_, Vector3(0, -0.1, 0))
	for i in range(-8, 9):
		_block(self, Vector3(0.025, 0.004, 24), lines, Vector3(i, 0.002, 0))
		_block(self, Vector3(24, 0.004, 0.025), lines, Vector3(0, 0.002, i))
	key = OmniLight3D.new()
	key.light_color = Color(1.0, 0.72, 0.45)
	key.light_energy = 1.3
	key.omni_range = 5.0
	add_child(key)
	var iron := _paint(Color(0.13, 0.125, 0.12), 0.6, 0.55)
	var rusty := _paint(Color(0.2, 0.09, 0.045), 0.2, 0.8)
	# A work light over the base winch.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.8, 0.58)
	lamp.light_energy = 2.6
	lamp.omni_range = 4.5
	add_child(lamp)
	lamp.position = WINCH + Vector3(-1.3, 2.2, 1.5)
	# Something heavy to hook.
	crate = Node3D.new()
	add_child(crate)
	crate.position = CRATE
	_block(crate, Vector3(0.62, 0.5, 0.62), _paint(Color(0.16, 0.16, 0.15), 0.3, 0.7), Vector3(0, 0.27, 0))
	for s in [-1, 1]:
		_block(crate, Vector3(0.66, 0.05, 0.66), iron, Vector3(0, 0.27 + s * 0.235, 0))
		for z in [-1, 1]:
			_block(crate, Vector3(0.06, 0.5, 0.06), iron, Vector3(s * 0.3, 0.27, z * 0.3))
	# A mooring post to drop the loop over.
	_wheel(crate, 0.06, 0.30, rusty, Vector3(0, 0.67, 0), Vector3.UP)
	_wheel(crate, 0.095, 0.04, rusty, Vector3(0, 0.83, 0), Vector3.UP)
	_wheel(crate, 0.11, 0.025, iron, Vector3(0, 0.53, 0), Vector3.UP)
	ring = Node3D.new()
	crate.add_child(ring)
	ring.position = Vector3(0, 0.65, 0)

# ---------------- buttons, labels and the length bar ----------------

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_font = ThemeDB.fallback_font
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_paint_over)
	layer.add_child(_over)
	# The same world through a second camera, so both ends of the cable can be watched at once.
	near_view = SubViewport.new()
	near_view.world_3d = get_viewport().world_3d
	near_view.size = Vector2i(704, 440)
	near_view.msaa_3d = Viewport.MSAA_2X
	add_child(near_view)
	near_cam = Camera3D.new()
	near_cam.fov = 34.0
	near_view.add_child(near_cam)
	near_cam.look_at_from_position(WINCH + Vector3(-1.9, 1.4, 2.1), WINCH + Vector3(-0.1, 0.66, 0.16))
	_title = Label.new()
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 88
	_title.offset_left = 24
	_title.offset_right = -24
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	layer.add_child(_title)
	_button(layer, "throw", "THROW", Vector2(-176, -296), Vector2(160, 110), Control.PRESET_BOTTOM_RIGHT)
	_button(layer, "club", "CLUB", Vector2(-346, -296), Vector2(160, 110), Control.PRESET_BOTTOM_RIGHT)
	_button(layer, "hit", "HIT", Vector2(-176, -416), Vector2(160, 110), Control.PRESET_BOTTOM_RIGHT)
	_button(layer, "out", "LOOP +", Vector2(-346, -536), Vector2(160, 110), Control.PRESET_BOTTOM_RIGHT)
	_button(layer, "in", "LOOP -", Vector2(-176, -536), Vector2(160, 110), Control.PRESET_BOTTOM_RIGHT)
	_button(layer, "show", "SHOW ME", Vector2(16, 12), Vector2(180, 64), Control.PRESET_TOP_LEFT)
	_button(layer, "view", "VIEW", Vector2(-136, 12), Vector2(120, 64), Control.PRESET_TOP_RIGHT)
	_button(layer, "slow", "SLOW", Vector2(-266, 12), Vector2(120, 64), Control.PRESET_TOP_RIGHT)
	_button(layer, "names", "NAMES", Vector2(-406, 12), Vector2(130, 64), Control.PRESET_TOP_RIGHT)

func _button(layer: Node, id: String, text: String, at: Vector2, size: Vector2, corner: int) -> void:
	var b := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.1, 0.12, 0.72)
	style.border_color = Color(1.0, 0.62, 0.25, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	b.add_theme_stylebox_override("panel", style)
	b.set_anchors_preset(corner)
	b.offset_left = at.x
	b.offset_top = at.y
	b.offset_right = at.x + size.x
	b.offset_bottom = at.y + size.y
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 27)
	b.add_child(l)
	layer.add_child(b)
	_buttons[id] = b

func _fit_screen() -> void:
	var s := Vector2(get_window().size)
	get_window().content_scale_size = Vector2i(720, 1280) if s.y > s.x else Vector2i(1280, 720)

# What each part is doing right now. An empty answer means it is idle.
func _doing(part: String) -> String:
	var f: float = arm.flow
	if show_at >= 0 and SCRIPT[show_at][2] == "parts":
		return {"line_in": "1  From the base, clamped here", "drum": "2  Back reel: stores the loop's cable", "line_out": "3  Out to the arm", "spring": "4  Back pulley on a spring",
			"elbow": "5  Elbow wheel", "rollers": "6  Feed rollers", "hand": "7  Hand", "loop": "8  The loop", "head": "9  Plugged into his head"}.get(part, "")
	if view == "base":
		return {"w_drum": "Drum: all the spare cable, one groove per turn", "w_motor": "Motor and gears: wind it back in", "w_brake": "Brake: open while it turns" if absf(winch.rate) > 0.04 else "Brake: clamped, so nothing slips",
			"w_chain": "Chain: turns the guide's screw", "w_guide": "Guide: slides across to lay the cable"}.get(part, "")
	if part.begins_with("w_"):
		return ""
	var near: bool = view == "drum"
	if near and not part in ["line_in", "axle", "line_out", "drum", "keep", "motor", "ratchet"] or near and f < -0.15 and part == "motor":
		return ""
	if not near and view != "winch" and part in ["line_in", "axle", "line_out"] and arm.base_tension < 0.6:
		return ""
	# Only the parts that matter to what he is doing.
	if arm.action == "haul" and part in ["spring", "rollers", "elbow"]:
		return ""
	if arm.action == "draw" and not part in ["drum", "rollers", "loop"]:
		return ""
	match part:
		"line_in":
			if arm.base_tension > 0.6: return "Base winch empty: this is the limit"
			if arm.base_flow > 0.15: return "Base cable: paid out as he walks"
			return "Base cable: clamped, stays still"
		"axle":
			if near: return "Goes in through the hollow axle"
		"line_out":
			if f > 0.15: return "OUT to the arm"
			if f < -0.15: return "IN from the arm"
		"drum":
			if arm.action == "draw" and arm.power > 0.2 and absf(f) < 0.15: return ""
			if arm.action == "draw" and arm.power > 0.1: return "Back reel: lets cable out as he pulls"
			if arm.action == "fly": return "Back reel: runs free, flat out"
			if f > 0.15: return "Back reel empties into the loop"
			if f < -0.15: return "Back reel fills up again"
			if near or arm.base_flow > 0.15: return "Back reel locked"
		"keep":
			if near and f < -0.15: return "Sprung roller packs the cable down"
		"motor":
			if near and absf(f) > 0.15: return "Motor and gears turn the drum"
		"ratchet":
			if arm.tension > 0.6 and not near: return "Ratchet holds the pull"
		"spring":
			if arm.action == "draw" and arm.power > 0.2: return "Back spring: squashed, it stores the pull"
			if arm.tension > 0.45: return "Back pulley: spring squashed by the pull"
		"elbow":
			if arm.action == "draw" and arm.power > 0.2: return ""
			if absf(f) > 0.15: return "Elbow wheel: turns with the cable"
		"rollers":
			if arm.action == "draw": return "Rollers: spinning up"
			if arm.action == "fly": return "Rollers: clamp and shoot it out"
			if f > 0.15: return "Feed rollers: pushing cable out"
			if f < -0.15: return "Feed rollers: pulling cable in"
		"hand":
			if arm.grip == "open": return "Hand: fingers open, thumb holds the head side"
			if arm.action == "push_out": return "Thumb: locks the head side"
			if arm.tension > 0.6: return "Hand: clamps, so his head feels nothing"
		"loop":
			if arm.action == "fly": return "Loop: shot out straight"
			if arm.action == "draw": return "Loop: twisted tight, like a wound-up rubber band"
			if arm.action == "lie": return "Loop: untwists and snaps open"
			if arm.action == "bite": return "Loop: snaps open over the post"
			if arm.action == "haul": return "Loop: tight, the post works as a pulley"
			if arm.action == "off": return "Loop: slackens and lifts off"
	return ""

func _paint_over() -> void:
	var size := _over.size
	if _title.text != "":
		_over.draw_rect(Rect2(_title.position - Vector2(8, 6), _title.size + Vector2(16, 12)), Color(0.03, 0.035, 0.04, 0.6))
	# The base winch, always in sight.
	if _inset():
		var box := _inset_rect()
		_over.draw_rect(box.grow(3), Color(1.0, 0.66, 0.3, 0.9), false, 3.0)
		if _near_on > 2:   # its first frames are still empty
			_over.draw_texture_rect(near_view.get_texture(), box, false)
		_over.draw_rect(Rect2(box.position, Vector2(box.size.x, 30)), Color(0.03, 0.035, 0.04, 0.78))
		_over.draw_string(_font, box.position + Vector2(10, 22), "BASE WINCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1.0, 0.72, 0.4))
		_over.draw_string(_font, box.position + Vector2(0, 22), winch.text(), HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 10, 18, Color(1, 1, 1))
	if pulling:
		_paint_pull()
	# The length bar: one cable, shared three ways.
	var wide := minf(size.x - 48.0, 900.0)
	var x := (size.x - wide) * 0.5
	var y := size.y - 74.0
	_over.draw_rect(Rect2(x - 10, y - 38, wide + 20, 100), Color(0.03, 0.035, 0.04, 0.72))
	var gap := 24.0
	var bars := [["Behind him: how far he can go", arm.total, [["To base", arm.base_out, Color(0.38, 0.52, 0.66)], ["On base winch", arm.spare(), Color(0.62, 0.34, 0.16)]]],
		["In front: how far he can throw", arm.back, [["On his back", arm.store(), Color(0.45, 0.62, 0.42)], ["In the loop", arm.out, Color(0.95, 0.62, 0.24)]]]]
	var full := wide - gap
	for b in bars:
		var long: float = full * b[1] / (arm.total + arm.back)
		if size.y > size.x:
			long = full * 0.5
		_over.draw_string(_font, Vector2(x, y - 12), b[0], HORIZONTAL_ALIGNMENT_LEFT, long, 19, Color(1, 1, 1, 0.9))
		if at_limit and b == bars[0]:
			_over.draw_string(_font, Vector2(x, y - 12), "LIMIT", HORIZONTAL_ALIGNMENT_RIGHT, long, 20, Color(1.0, 0.4, 0.25))
		var at := x
		for i in 2:
			var w: float = long * b[2][i][1] / b[1]
			_over.draw_rect(Rect2(at, y, maxf(0.0, w - 3), 24), b[2][i][2])
			at += w
			_over.draw_rect(Rect2(x + long * i * 0.5, y + 35, 12, 12), b[2][i][2])
			_over.draw_string(_font, Vector2(x + long * i * 0.5 + 17, y + 48), "%s %.1f m" % [b[2][i][0], b[2][i][1]], HORIZONTAL_ALIGNMENT_LEFT, long * 0.5 - 18, 17, Color(1, 1, 1, 0.9))
		x += long + gap
	if not labels or view == "game" or (pulling and show_at < 0):
		return
	# Arrows that run the way the cable is running.
	if view in ["drum", "winch"]:
		for e in [["line_out", Vector3(0, 0.02, 0), Vector3.ZERO]]:
			if absf(arm.flow) < 0.1 or not arm.spots.has(e[0]):
				continue
			var a3: Vector3 = arm.spots[e[0]] + Basis(Vector3.UP, face) * (e[1] + Vector3(0, 0, -0.1))
			var b3: Vector3 = arm.spots[e[0]] + Basis(Vector3.UP, face) * (e[2] + Vector3(0, 0, -0.1))
			if e[0] == "line_out":
				b3 = a3.lerp(arm.spots.top + Basis(Vector3.UP, face) * Vector3(0.05, 0.05, -0.2), 0.95)
			var a2 := camera.unproject_position(a3 if arm.flow > 0 else b3)
			var b2 := camera.unproject_position(b3 if arm.flow > 0 else a3)
			var d := (b2 - a2).normalized()
			var o := d.orthogonal() * 13.0
			for i in 3:
				var q := a2.lerp(b2, fposmod(_march + i / 3.0, 1.0))
				var fade := sin(PI * fposmod(_march + i / 3.0, 1.0))
				_over.draw_polyline([q - d * 13.0 + o, q, q - d * 13.0 - o], Color(0, 0, 0, fade * 0.7), 11.0, true)
				_over.draw_polyline([q - d * 13.0 + o, q, q - d * 13.0 - o], Color(0.45, 0.95, 1.0, fade), 6.0, true)
	# Names with a line to the part, only for what is working. Two columns, sorted by height.
	var sides := [[], []]
	var spots: Dictionary = arm.spots.merged(winch.spots)
	for part in PARTS:
		var text := _doing(part)
		if text == "" or not spots.has(part):
			continue
		var spot: Vector3 = spots[part]
		if camera.is_position_behind(spot):
			continue
		var s := camera.unproject_position(spot)
		if s.x < -40 or s.y < -40 or s.x > size.x + 40 or s.y > size.y - 60:
			continue
		# Names keep their side and order through small movements, so they stay readable.
		var was: Vector3 = _seen.get(part, Vector3(s.x, s.y, 0.0 if s.x < size.x * 0.5 else 1.0))
		if absf(s.x / size.x - 0.5) > 0.1:
			was.z = 0.0 if s.x < size.x * 0.5 else 1.0
		if part == "loop":
			was.z = 1.0
		elif view == "shot":
			was.z = 0.0
		if view == "drum":
			was.z = 0.0 if part in ["line_in", "axle", "drum", "keep"] else 1.0
		was.y = lerpf(was.y, s.y, 0.06)
		_seen[part] = was
		sides[int(was.z)].append([s, text, was.y])
	var tall := size.y > size.x
	for side in 2:
		sides[side].sort_custom(func(a, b): return a[2] < b[2])
		var last := 215.0 if tall else 170.0
		if side == (1 if show_at >= 0 or tall else 0) and _inset():
			last = _inset_rect().end.y + 24.0
		for e in sides[side]:
			var big := 22
			var room := size.x * (0.42 if tall else 0.33)
			var box := _font.get_multiline_string_size(e[1], HORIZONTAL_ALIGNMENT_LEFT, room, big)
			var ty := clampf(e[0].y - box.y * 0.5, last, size.y - (560.0 if side == 1 and show_at < 0 else 190.0))
			if tall:
				ty = last   # the empty sky above him is the place for names on a phone
			var tx := 22.0 if side == 0 else size.x - box.x - 22.0
			if e[0].x > tx - 14 and e[0].x < tx + box.x + 14 and absf(e[0].y - ty - box.y * 0.5) < box.y * 0.5 + 16.0:
				ty = maxf(last, e[0].y - box.y - 30.0)
				if ty + box.y + 14.0 > e[0].y:
					ty = e[0].y + 24.0
			last = ty + box.y + 20.0
			_over.draw_rect(Rect2(tx - 10, ty - 6, box.x + 20, box.y + 12), Color(0.03, 0.035, 0.04, 0.78))
			var edge := Vector2(tx + box.x + 10 if side == 0 else tx - 10, ty + box.y * 0.5)
			_over.draw_line(edge, e[0], Color(1.0, 0.66, 0.3, 0.9), 2.5, true)
			_over.draw_circle(e[0], 6.0, Color(1.0, 0.66, 0.3))
			_over.draw_multiline_string(_font, Vector2(tx, ty + _font.get_ascent(big)), e[1], HORIZONTAL_ALIGNMENT_LEFT, room, big, -1, Color(1, 1, 1))

func _inset() -> bool:
	return view != "base" and view != "both" and view != "shot" and view != "game" and not pulling

func _inset_rect() -> Rect2:
	var size := _over.size
	if size.y > size.x:
		return Rect2(size.x - 316, 215, 300, 188)
	if show_at < 0:
		return Rect2(20, 90, 352, 220)   # the buttons are on the right
	return Rect2(size.x - 372, 150, 352, 220)

# Where a pull would land: the spot, and whether the cable cut it short.
func _pull_spot() -> Array:
	var wants := pull_power * RopeArm.FARTHEST
	var gets: float = minf(wants, arm.throw_range())
	return [pos + pull_way * gets, wants > gets + 0.05]

func _caught(at: Vector2) -> bool:
	return at.distance_to(Vector2(ring.global_position.x, ring.global_position.z)) < CATCH

# Plain on purpose, like the rope sandbox: a wide circle the size of the loop, and the pull.
func _paint_pull() -> void:
	var q := _pull_spot()
	var colour := Color(1.0, 0.25, 0.15) if q[1] else Color(1.0, 0.75, 0.2)
	if _caught(q[0]):
		colour = Color(0.3, 1.0, 0.55)
	if pull_power > 0.08:
		var line := PackedVector2Array()
		for i in 49:
			var on: Vector2 = q[0] + Vector2.from_angle(i * TAU / 48.0) * CATCH
			line.append(camera.unproject_position(Vector3(on.x, 0.05, on.y)))
		_over.draw_colored_polygon(line.slice(0, 48), Color(colour, 0.2))
		_over.draw_polyline(line, colour, 4.0, true)
		if q[1] and not _caught(q[0]):
			var at := camera.unproject_position(Vector3(q[0].x, 0.05, q[0].y)) + Vector2(-150, 8)
			_over.draw_string_outline(_font, at, "NO MORE CABLE", HORIZONTAL_ALIGNMENT_CENTER, 300, 20, 6, Color.BLACK)
			_over.draw_string(_font, at, "NO MORE CABLE", HORIZONTAL_ALIGNMENT_CENTER, 300, 20, colour)
	var from := _pull_from
	var to := _pull_to
	if show_at >= 0:
		from = camera.unproject_position(Vector3(pos.x, 0.05, pos.y))
		var back := pos - pull_way * pull_power * 2.6
		to = camera.unproject_position(Vector3(back.x, 0.05, back.y))
	_over.draw_line(from, to, Color(1, 1, 1, 0.7), 3.0, true)
	_over.draw_circle(to, 13.0, colour)

func _pull_start(at: Vector2, id: int) -> void:
	if pulling or arm.busy() or combo.busy():
		return
	_end_show()
	pulling = true
	_pull_id = id
	_pull_from = at
	_pull_to = at
	pull_power = 0.0
	view = "aim"
	orbit = Vector2.ZERO
	_pull_basis = Basis(Vector3.UP, face)
	pull_way = Vector2(sin(face), cos(face))

func _pull_move(at: Vector2) -> void:
	_pull_to = at
	var d := _pull_to - _pull_from
	pull_power = clampf(d.length() / FULL_PULL, 0.0, 1.0)
	if d.length() > 8.0:
		var right := camera.global_transform.basis.x
		var back := camera.global_transform.basis.z
		var w := Vector2(right.x, right.z).normalized() * d.x + Vector2(back.x, back.z).normalized() * d.y
		pull_way = -w.normalized()

func _pull_end() -> void:
	pulling = false
	_pull_id = -9
	# Barely pulled, or no cable to spare: call it off.
	if pull_power < 0.08 or arm.throw_range() < 0.8:
		arm.cancel()
		view = "arm"
		return
	_sling()

func _sling() -> void:
	var at: Vector2 = _pull_spot()[0]
	if _caught(at):
		arm.let_go(ring.global_position, ring)
	else:
		arm.let_go(Vector3(at.x, 0.05, at.y))

# ---------------- input ----------------

func _tap(id: String) -> void:
	match id:
		"show":
			if show_at >= 0:
				_end_show()
			else:
				_start_show()
		"view":
			view = VIEWS[(VIEWS.find(view) + 1) % VIEWS.size()]
			orbit = Vector2.ZERO
		"slow":
			slow = not slow
		"names":
			labels = not labels

		_:
			_end_show()
			_press[id] = true

func _input(event: InputEvent) -> void:
	var half := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			for id in _buttons:
				if _buttons[id].visible and _buttons[id].get_global_rect().has_point(event.position):
					if id == "throw":
						_pull_start(event.position, event.index)
					else:
						_tap(id)
					_held[event.index] = id
					return
			if event.position.x < half.x * 0.4 and event.position.y > half.y * 0.5:
				_stick_id = event.index
				_stick_from = event.position
				_end_show()
			else:
				_turn_id = event.index
		else:
			_held.erase(event.index)
			if event.index == _pull_id:
				_pull_end()
			if event.index == _stick_id:
				_stick_id = -1
				_stick = Vector2.ZERO
			if event.index == _turn_id:
				_turn_id = -1
	elif event is InputEventScreenDrag:
		if event.index == _pull_id:
			_pull_move(event.position)
		elif event.index == _stick_id:
			_stick = ((event.position - _stick_from) / 90.0).limit_length(1.0)
		elif event.index == _turn_id:
			orbit += Vector2(-event.relative.x, event.relative.y) * 0.006
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if not event.pressed:
			_held.erase(-1)
			if pulling and _pull_id == -event.button_index:
				_pull_end()
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_pull_start(event.position, -MOUSE_BUTTON_MIDDLE)
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			for id in _buttons:
				if _buttons[id].visible and _buttons[id].get_global_rect().has_point(event.position):
					if id == "throw":
						_pull_start(event.position, -1)
					else:
						_tap(id)
					_held[-1] = id
					return
			if show_at < 0:
				_tap("hit")   # the same buttons as the demo: left clubs, wheel throws
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_mask:
		if pulling:
			_pull_move(event.position)
			return
		if not event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			return
		orbit += Vector2(-event.relative.x, event.relative.y) * 0.006
	elif event is InputEventKey and event.pressed and not event.echo:
		var id: String = {KEY_E: "throw", KEY_F: "club", KEY_J: "hit", KEY_1: "show", KEY_R: "out", KEY_Q: "in", KEY_V: "view", KEY_T: "slow", KEY_N: "names"}.get(event.physical_keycode, "")
		if id != "":
			_tap(id)
		elif event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D]:
			_end_show()

func _steer() -> Vector2:
	var s := _stick
	if Input.is_physical_key_pressed(KEY_A): s.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): s.x += 1.0
	if Input.is_physical_key_pressed(KEY_W): s.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S): s.y += 1.0
	s = s.limit_length(1.0)
	var right := camera.global_transform.basis.x
	var back := camera.global_transform.basis.z
	return Vector2(right.x, right.z).normalized() * s.x + Vector2(back.x, back.z).normalized() * s.y

# ---------------- the show: every state, one after another ----------------

const SCRIPT := [
	# caption, view, what to do, speed
	["One cable: base winch, back reel, arm, loop, head.", "side", "parts", 1.0],
	["THE BASE WINCH holds all the spare cable.", "base", "step", 0.3],
	["He walks, it lets cable out. The reel on his back stays locked.", "both", "walk", 0.8],
	["LOOP OUT: the back reel lets cable out to the arm. The base side stays still.", "drum", "club", 0.5],
	["LOOP IN: the back reel fills up. The cable behind him does not move.", "drum", "in", 0.5],
	["SLINGSHOT: drag back a little for a short shot.", "throw", "sling:0.34", 1.0],
	["The back reel winds the loop home.", "throw", "home", 1.0],
	["SLOW: pulling twists the loop tight. Let go, and the rollers fire it.", "shot", "sling:0.42", 0.3],
	["", "throw", "home", 1.0],
	["Full speed: pull further and it goes further.", "throw", "sling:0.54", 1.0],
	["HAUL: the back reel winds the loop in, and the crate comes with it.", "haul", "haul", 0.6],
	["CLUB: the same loop, held stiff.", "arm", "club", 0.9],
	["", "all", "hits", 1.0],
	["THE LIMIT: the base winch has run out.", "all", "limit", 1.0],
]

func _start_show() -> void:
	show_at = 0
	show_t = 0.0
	orbit = Vector2.ZERO
	pos = Vector2(0, -3.0)
	vel = Vector2.ZERO
	face = 0.0
	crate.position = CRATE
	_enter()

func _end_show() -> void:
	if show_at >= 0:
		arm.feed = 0.0
		if pulling:
			pulling = false
			arm.cancel()
		show_at = -1
		wish = Vector2.ZERO
		if view in ["shot", "throw", "side", "haul", "base", "both"]:
			view = "arm"

func _enter() -> void:
	show_t = 0.0
	wish = Vector2.ZERO
	view = SCRIPT[show_at][1]
	match SCRIPT[show_at][2]:
		"club":
			arm.set_club(true)
		"unclub", "in":
			arm.set_club(false)

func _run_show(real: float) -> void:
	show_t += real
	var done := false
	var what: String = SCRIPT[show_at][2]
	if what.begins_with("sling:"):
		# A hand pulls back, holds so the circle can be read, and lets go.
		var most := float(what.substr(6))
		if show_t < 1.9:
			pulling = show_t > 0.25
			pull_way = Vector2(sin(face), cos(face)) if most < 0.52 else (Vector2(CRATE.x, CRATE.z) - pos).normalized()
			pull_power = most * smoothstep(0.25, 1.35, show_t)
		elif pulling:
			pulling = false
			_sling()
		done = not pulling and arm.action in ["lie", "bite"]
	match what:
		"parts":
			done = show_t > 6.0
		"step":
			wish = Vector2(0, 0.3)
			done = show_t > 1.35
		"walk":
			wish = Vector2(0, 0.42) if pos.y < -1.0 else Vector2.ZERO
			done = pos.y >= -1.0 and vel.length() < 0.1 and show_t > 2.0
		"home":
			done = arm.action == ""
		"haul":
			done = arm.action == ""
		"club":
			done = arm.is_club and show_t > 1.0
		"hits":
			var n := int(show_t / 0.1)
			if combo.ready_for_more() and show_t < 2.3 and show_t > 0.3:
				_press["hit"] = true
			done = show_t > 3.0 and not combo.busy()
		"in":
			done = not arm.busy() and show_t > 1.4
		"limit":
			wish = Vector2(-0.08, 0.6)
			done = at_limit and show_t > 4.2
		"unclub":
			wish = Vector2(-0.12, 0.6) if not arm.busy() else Vector2.ZERO
			done = at_limit and not arm.busy() and show_t > 3.5
	if done and show_t > 1.2:
		show_at += 1
		if show_at >= SCRIPT.size():
			if filming:
				get_tree().quit()
			show_at = -1
			view = "arm"
			wish = Vector2.ZERO
			return
		_enter()

# ---------------- every frame ----------------

func _process(real: float) -> void:
	real = minf(real, 0.05)
	var rate := 0.3 if slow else 1.0
	if show_at >= 0:
		rate *= SCRIPT[show_at][3]
		_run_show(real * rate)
	_step(real * rate)
	_march += real * clampf(absf(arm.flow), 0.0, 3.0) * 0.5
	_camera(real)
	_title.text = SCRIPT[show_at][0] if show_at >= 0 else ("" if filming else "Press the mouse wheel, or THROW: drag back, let go. Left click clubs, right drag looks round." if not arm.busy() and not arm.is_club else "")
	for id in ["hit", "club", "throw", "out", "in"]:
		_buttons[id].visible = show_at < 0 and not filming and not pulling
	_buttons["show"].get_child(0).text = "TRY IT" if show_at >= 0 else "SHOW ME"
	_near_on = _near_on + 1 if _inset() else 0
	near_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _inset() and _over.get_parent().visible else SubViewport.UPDATE_DISABLED
	_over.queue_redraw()

func _step(delta: float) -> void:
	if show_at < 0:
		wish = _steer()
	if _press.has("throw") and not arm.busy() and not combo.busy():
		var to := ring.global_position
		if Vector2(to.x - pos.x, to.z - pos.y).length() < 2.2 or Vector2(to.x - pos.x, to.z - pos.y).length() > 5.0:
			crate.position = Vector3(pos.x + sin(face) * 3.6, 0, pos.y + cos(face) * 3.6)
			to = ring.global_position
		face = atan2(to.x - pos.x, to.z - pos.y)
		arm.throw_at(to, ring)
	if pulling:
		face = lerp_angle(face, atan2(pull_way.x, pull_way.y), 1.0 - exp(-delta * 10.0))
		arm.draw_back(pull_power)
	elif view == "aim" and not arm.busy():
		view = "arm"
	if _press.has("club"):
		arm.set_club(not arm.is_club)
	var ev: Dictionary = combo.step(delta, _press.has("hit") and arm.is_club and not arm.busy(), false, false)
	if _press.has("hit") and not arm.is_club and not arm.busy():
		arm.set_club(true)
	if show_at < 0:
		arm.feed = 0.0
	if show_at < 0 and not combo.busy():
		arm.feed = float("out" in _held.values() or Input.is_physical_key_pressed(KEY_R)) - float("in" in _held.values() or Input.is_physical_key_pressed(KEY_Q))
	_press.clear()
	if ev.started != "":
		sfx.play("dash", -6.0, 0.8)
	var go := wish * (4.2 if not arm.busy() else 0.0)
	if combo.busy():
		go = Vector2.ZERO
	vel = vel.move_toward(go, delta * 14.0)
	if wish.length() > 0.15 and not combo.busy() and not arm.busy():
		face = lerp_angle(face, atan2(wish.x, wish.y), 1.0 - exp(-delta * 9.0))
	var next := pos + vel * delta + Vector2(sin(face), cos(face)) * float(ev.travel)
	# The limit: what is out of the hand comes off how far he can go.
	var root := Vector2(arm.base.x, arm.base.z)
	# Measured at the winch, where the cable really leaves him.
	var on_back: Vector3 = arm.spots.get("line_in", Vector3(pos.x, 1, pos.y))
	var far: float = pos.distance_to(root) + arm.reach() * 0.995 - on_back.distance_to(arm.base)
	at_limit = false
	if next.distance_to(root) > far:
		at_limit = true
		var back := (root - next).normalized()
		next = root - back * maxf(far, next.distance_to(root) - delta * 2.0)
		vel = vel.slide(back) if vel.dot(back) < 0.0 else vel
	if at_limit and not _was_limit:
		sfx.play("cord", -6.0, 0.9)
	_was_limit = at_limit
	# He can't walk through the crate.
	var box := Vector2(crate.position.x, crate.position.z)
	if next.distance_to(box) < 0.8 and next != box:
		next = box + (next - box).normalized() * 0.8
	pos = next
	robot.position = Vector3(pos.x, combo.lift(), pos.y)
	var pose := {"rig": combo.rig(), "rig_w": combo.weight, "face": face}
	var mine: Dictionary = arm.pose(face)
	if combo.weight < 0.01 and not mine.is_empty():
		pose = mine
	if at_limit and wish.length() > 0.2:
		pose["lean"] = sin(Time.get_ticks_msec() * 0.03) * 0.015
		pose["shift"] = wish.normalized() * 0.12
	robot.drive(delta, vel, Vector2(sin(face), cos(face)), pose)
	arm.drive(delta)
	winch.drive(delta)
	_last_hum -= delta
	if _last_hum <= 0.0 and absf(arm.flow) > 0.3 and arm.clutch < 0.3:
		_last_hum = 0.3
		sfx.play("servo", -18.0, 0.8 if arm.flow > 0 else 0.6)

func _heard(what: String) -> void:
	match what:
		"click":
			sfx.play("click", -14.0, 0.8, 0.02)
		"latch":
			sfx.play("clank", -8.0, 1.2)
		"fly":
			sfx.play("bolt", 0.0, 0.6)
			sfx.play("dash", 0.0, 1.1)
			_kick = 1.0
		"bite":
			sfx.play("clank", -2.0, 0.7)
			sfx.play("cord", -8.0, 1.0)

func _camera(real: float) -> void:
	var at := Vector3(pos.x, 0, pos.y)
	var turn := Basis(Vector3.UP, face)
	var look := at + Vector3(0, 0.95, 0)
	var off := Vector3(-3.0, 1.0, -0.6)
	match view:
		"arm":
			look = at + turn * Vector3(-0.3, 1.16, 0.3)
			off = turn * Vector3(-3.2, 0.75, -1.15)
		"side":
			look = at + turn * Vector3(-0.2, 1.08, 0.1)
			off = turn * Vector3(-2.9, 0.85, -1.9)
		"haul":
			look = at + turn * Vector3(-0.2, 1.05, 0.55)
			off = turn * Vector3(-4.1, 1.1, -1.5)
		"drum":
			look = arm.spots.get("winch", at + Vector3(0, 0.9, 0)) + Vector3(0, 0.13, 0)
			off = turn * Vector3(-0.62, 0.34, -1.5)
		"throw":
			look = at + turn * Vector3(-0.2, 1.1, 1.0)
			off = turn * Vector3(-5.4, 1.4, -1.9)
		"aim":
			look = at + _pull_basis * Vector3(0, 0.4, 1.7)
			off = _pull_basis * Vector3(-1.3, 4.6, -5.0)
		"shot":
			look = at + turn * Vector3(-0.3, 0.95, 0.75)
			off = turn * Vector3(-4.3, 1.0, 0.1)
		"base":
			look = WINCH + Vector3(-0.1, 0.72, 0.45)
			off = Vector3(-2.9, 1.3, 1.9)
		"both":
			look = Vector3(0.5, 0.75, (WINCH.z + pos.y) * 0.5)
			off = Vector3(-6.6, 1.9, -3.4)
		"winch":
			look = at + turn * Vector3(-0.1, 1.15, -0.3)
			off = turn * Vector3(-1.5, 0.7, -2.7)
		"all":
			look = at + turn * Vector3(-0.1, 0.95, 0.0)
			off = turn * Vector3(-4.6, 1.5, -2.3)
		"game":
			off = Vector3(5.6, 8.4, 7.2)
	var size := get_viewport().get_visible_rect().size
	var tall := size.x / size.y
	off *= maxf(1.0, 1.15 / maxf(0.46, tall))
	off = Basis(Vector3.UP, orbit.x) * off
	var side := off.cross(Vector3.UP).normalized()
	off = off.rotated(side, clampf(orbit.y, -0.5, 1.1))
	var k := 1.0 - exp(-real * 4.0)
	if real <= 0.0 or _eye == Vector3(0, 1, 0):
		k = 1.0
	_eye = _eye.lerp(look, k)
	_off = _off.lerp(off, k) if _off.normalized().dot(off.normalized()) > -0.5 else off
	camera.position = _eye + _off
	# A shot kicks the camera back for an instant.
	_kick = move_toward(_kick, 0.0, real * 5.0)
	camera.position += _off.normalized() * 0.16 * _kick * _kick + Vector3.UP * 0.03 * sin(_kick * 30.0) * _kick
	camera.position.y = maxf(camera.position.y, 0.15)
	camera.basis = Basis.looking_at(_eye - camera.position, Vector3.UP)
	key.light_energy = 3.2 if view == "drum" else 1.3
	key.position = _eye + _off.normalized() * 1.6 + Vector3(0, 1.0, 0)
