extends Node3D
# Rope arm lab: watch the arm's machinery work, or drive it yourself. Made for a phone as well as a PC.
const Robot := preload("res://robot_body.gd")
const RopeArm := preload("res://rope_arm.gd")
const Combo := preload("res://combo.gd")
const Sfx := preload("res://sfx.gd")
const BASE := Vector3(0.9, 0.29, -7.2)
const REEL := 0.336
const CRATE := Vector3(0.6, 0.0, 3.0)
const VIEWS := ["arm", "drum", "winch", "all", "game"]
# part: label, and what it says while it is working
const PARTS := ["line_in", "drum", "line_out", "keep", "motor", "ratchet", "spring", "elbow", "rollers", "hand", "loop", "head"]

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
var reel: Node3D
var wraps: Array = []
var _on_reel := -1.0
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

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var cheap := OS.has_feature("web") or "light" in args
	sfx = Sfx.new()
	add_child(sfx)
	_room(cheap)
	robot = Robot.make(cheap)
	add_child(robot)
	arm = RopeArm.fit(robot, cheap)
	arm.base = BASE
	arm.event.connect(_heard)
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
	# The base reel: every metre that is not in use is wound on here.
	var iron := _paint(Color(0.13, 0.125, 0.12), 0.6, 0.55)
	var rusty := _paint(Color(0.2, 0.09, 0.045), 0.2, 0.8)
	var at := Vector3(BASE.x + 0.1, BASE.y + REEL, BASE.z)
	reel = Node3D.new()
	add_child(reel)
	reel.position = at
	for s in [-1, 1]:
		_wheel(reel, 0.5, 0.05, rusty, Vector3(s * 0.42, 0, 0))
		for i in 6:
			_wheel(reel, 0.07, 0.056, iron, Vector3(s * 0.42, sin(i * PI / 3) * 0.33, cos(i * PI / 3) * 0.33))
		_block(self, Vector3(0.08, 0.7, 0.16), iron, at + Vector3(s * 0.52, -0.28, 0))
	_wheel(reel, 0.3, 0.8, iron)
	var tape := ShaderMaterial.new()
	var code2 := Shader.new()
	code2.code = "shader_type spatial;\nvoid fragment() {\n\tfloat s = fract(UV.x * 14.0 + UV.y);\n\tALBEDO = mix(vec3(0.014), vec3(0.72, 0.43, 0.015), smoothstep(0.0, 0.05, s) * smoothstep(0.55, 0.5, s));\n\tROUGHNESS = 0.58;\n}"
	tape.shader = code2
	for i in 8:
		var t := TorusMesh.new()
		t.inner_radius = 0.3
		t.outer_radius = 0.372
		t.rings = 40
		t.ring_segments = 10
		var n := MeshInstance3D.new()
		n.mesh = t
		n.material_override = tape
		n.position = Vector3((i - 3.5) * 0.09, 0, 0)
		n.rotation.z = PI / 2
		reel.add_child(n)
		wraps.append(n)
	_block(self, Vector3(1.5, 0.08, 1.2), iron, Vector3(at.x, 0.04, at.z))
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
		return {"line_in": "1  In from the base", "drum": "2  Back drum: 3 wraps grip the cable", "line_out": "3  Out to the arm", "spring": "4  Back pulley on a spring",
			"elbow": "5  Elbow wheel", "rollers": "6  Feed rollers", "hand": "7  Hand", "loop": "8  The loop", "head": "9  Plugged into his head"}.get(part, "")
	var near: bool = view == "drum"
	if near and not part in ["line_in", "line_out", "drum", "keep", "motor", "ratchet"]:
		return ""
	if not near and view != "winch" and part in ["line_in", "line_out"] and arm.base_tension < 0.6:
		return ""
	match part:
		"line_in":
			if f > 0.15: return "IN from the base"
			if f < -0.15: return "BACK OUT to the base"
			if arm.base_tension > 0.6: return "Base reel empty: this is the limit"
		"line_out":
			if f > 0.15: return "OUT to the arm"
			if f < -0.15: return "IN from the arm"
		"drum":
			if f > 0.15: return "Drum turns forward"
			if f < -0.15: return "Drum turns back"
			if near or arm.base_flow > 0.15: return "Drum locked"
		"keep":
			if near: return "Spring roller presses the cable on"
		"motor":
			if near and absf(f) > 0.15: return "Motor and gears turn the drum"
		"ratchet":
			if arm.tension > 0.6 and not near: return "Ratchet holds the pull"
		"spring":
			if arm.tension > 0.45: return "Back pulley: spring squashed by the pull"
		"elbow":
			if absf(f) > 0.15: return "Elbow wheel: turns with the cable"
		"rollers":
			if arm.clutch > 0.4: return "Feed rollers: open, cable runs free"
			if f > 0.15: return "Feed rollers: pushing cable out"
			if f < -0.15: return "Feed rollers: pulling cable in"
		"hand":
			if arm.grip == "open": return "Hand: fingers open, thumb holds the head side"
			if arm.action == "push_out": return "Thumb: locks the head side"
			if arm.tension > 0.6: return "Hand: clamps, so his head feels nothing"
		"loop":
			if arm.action == "fly": return "Loop: opens in the air"
			if arm.action == "bite": return "Loop: drops over the post"
			if arm.action == "haul": return "Loop: tight, the post works as a pulley"
			if arm.action == "off": return "Loop: slackens and lifts off"
	return ""

func _paint_over() -> void:
	var size := _over.size
	if _title.text != "":
		_over.draw_rect(Rect2(_title.position - Vector2(8, 6), _title.size + Vector2(16, 12)), Color(0.03, 0.035, 0.04, 0.6))
	# The length bar: one cable, shared three ways.
	var wide := minf(size.x - 48.0, 760.0)
	var x := (size.x - wide) * 0.5
	var y := size.y - 74.0
	var parts := [["To base", arm.base_out, Color(0.38, 0.52, 0.66)], ["On base reel", maxf(0.0, arm.total - arm.base_out - arm.out), Color(0.62, 0.34, 0.16)], ["In the loop", arm.out, Color(0.95, 0.62, 0.24)]]
	_over.draw_rect(Rect2(x - 10, y - 38, wide + 20, 100), Color(0.03, 0.035, 0.04, 0.72))
	_over.draw_string(_font, Vector2(x, y - 12), "One cable, %d m to share" % int(arm.total), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.9))
	if at_limit:
		_over.draw_string(_font, Vector2(x, y - 12), "AT THE LIMIT", HORIZONTAL_ALIGNMENT_RIGHT, wide, 22, Color(1.0, 0.4, 0.25))
	var at := x
	for i in 3:
		var w: float = wide * parts[i][1] / arm.total
		_over.draw_rect(Rect2(at, y, maxf(0.0, w - 3), 24), parts[i][2])
		at += w
	for i in 3:
		var text := "%s %.1f m" % [parts[i][0], parts[i][1]]
		_over.draw_rect(Rect2(x + wide * i / 3.0, y + 35, 12, 12), parts[i][2])
		_over.draw_string(_font, Vector2(x + wide * i / 3.0 + 18, y + 48), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.9))
	if not labels or view == "game":
		return
	# Arrows that run the way the cable is running.
	if view in ["drum", "winch"]:
		for e in [["line_in", Vector3(0, -0.2, -0.05), Vector3(0, 0.12, 0)], ["line_out", Vector3(0, 0.02, 0), Vector3.ZERO]]:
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
	for part in PARTS:
		var text := _doing(part)
		if text == "" or not arm.spots.has(part):
			continue
		var spot: Vector3 = arm.spots[part]
		if camera.is_position_behind(spot):
			continue
		var s := camera.unproject_position(spot)
		if s.x < -40 or s.y < -40 or s.x > size.x + 40 or s.y > size.y - 60:
			continue
		# Names keep their side and order through small movements, so they stay readable.
		var was: Vector3 = _seen.get(part, Vector3(s.x, s.y, 0.0 if s.x < size.x * 0.5 else 1.0))
		if absf(s.x / size.x - 0.5) > 0.1:
			was.z = 0.0 if s.x < size.x * 0.5 else 1.0
		was.y = lerpf(was.y, s.y, 0.06)
		_seen[part] = was
		sides[int(was.z)].append([s, text, was.y])
	var tall := size.y > size.x
	for side in 2:
		sides[side].sort_custom(func(a, b): return a[2] < b[2])
		var last := 215.0 if tall else 170.0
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
			if event.index == _stick_id:
				_stick_id = -1
				_stick = Vector2.ZERO
			if event.index == _turn_id:
				_turn_id = -1
	elif event is InputEventScreenDrag:
		if event.index == _stick_id:
			_stick = ((event.position - _stick_from) / 90.0).limit_length(1.0)
		elif event.index == _turn_id:
			orbit += Vector2(-event.relative.x, event.relative.y) * 0.006
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if not event.pressed:
			_held.erase(-1)
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			for id in _buttons:
				if _buttons[id].visible and _buttons[id].get_global_rect().has_point(event.position):
					_tap(id)
					_held[-1] = id
					return
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_mask:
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
	["One cable: base reel, back drum, arm, loop, head.", "side", "parts", 1.0],
	["LOOP OUT: in from the base, round the drum, out to the arm.", "drum", "club", 0.5],
	["LOOP IN: the drum turns back. In from the arm, out to the base.", "drum", "in", 0.5],
	["The same thing from the side.", "arm", "club", 0.7],
	["", "arm", "in", 0.7],
	["WALKING: the drum is locked. The base reel gives him the slack.", "winch", "walk", 1.0],
	["THROW: the drum spins free and the loop flies.", "throw", "throw", 0.45],
	["HAUL: the drum winds back, the ratchet holds between heaves.", "haul", "haul", 0.55],
	["CLUB: the same loop, held stiff.", "arm", "club", 0.9],
	["", "all", "hits", 1.0],
	["THE LIMIT: the base reel is empty.", "all", "limit", 1.0],
	["Take the loop in, and that length is his to walk with.", "all", "unclub", 1.0],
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
		show_at = -1
		wish = Vector2.ZERO
		if view in ["throw", "side", "haul"]:
			view = "arm"

func _enter() -> void:
	show_t = 0.0
	wish = Vector2.ZERO
	view = SCRIPT[show_at][1]
	match SCRIPT[show_at][2]:
		"throw":
			arm.throw_at(ring.global_position, ring)
		"club":
			arm.set_club(true)
		"unclub", "in":
			arm.set_club(false)

func _run_show(real: float) -> void:
	show_t += real
	var done := false
	match SCRIPT[show_at][2]:
		"parts":
			done = show_t > 6.0
		"walk":
			wish = Vector2(0, 0.42) if pos.y < -1.0 else Vector2.ZERO
			done = pos.y >= -1.0 and vel.length() < 0.1 and show_t > 3.0
		"throw":
			done = arm.action in ["bite", "haul"]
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
	_title.text = SCRIPT[show_at][0] if show_at >= 0 else ("" if filming else "Drag left to walk, drag right to look round" if not arm.busy() and not arm.is_club else "")
	for id in ["hit", "club", "throw", "out", "in"]:
		_buttons[id].visible = show_at < 0 and not filming
	_buttons["show"].get_child(0).text = "TRY IT" if show_at >= 0 else "SHOW ME"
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
	var root := Vector2(BASE.x, BASE.z)
	# Measured at the winch, where the cable really leaves him.
	var winch: Vector3 = arm.spots.get("line_in", Vector3(pos.x, 1, pos.y))
	var far: float = pos.distance_to(root) + arm.reach() * 0.995 - winch.distance_to(BASE)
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
	# The reel gives or takes whatever the drum and his walking don't account for.
	var spare: float = arm.spare()
	if _on_reel >= 0.0:
		reel.rotation.x += (spare - _on_reel) / REEL
	_on_reel = spare
	for i in wraps.size():
		wraps[i].visible = i < ceili(spare / (TAU * REEL))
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
			sfx.play("dash", -2.0, 0.7)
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
	camera.position.y = maxf(camera.position.y, 0.15)
	camera.basis = Basis.looking_at(_eye - camera.position, Vector3.UP)
	key.light_energy = 3.2 if view == "drum" else 1.3
	key.position = _eye + _off.normalized() * 1.6 + Vector3(0, 1.0, 0)
