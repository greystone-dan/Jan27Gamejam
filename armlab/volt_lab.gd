extends "res://main.gd"
# The electric club, with a slider for everything. The robot swings by himself, or on a tap.
#   On the web: the lab's page with #volt at the end. On the desktop: godot --path armlab volt.tscn
#   Filming: godot --path armlab volt.tscn --fixed-fps 30 -- still film out=/folder preset=0 moves=l1,l2,l3
#   slow=0.4 from=30 frames=200 eye=-2.5,0.8,3.2 (add at=10,40 for stills, ui to keep the panel)
const Volt := preload("res://volt.gd")
const ThrowArm := preload("res://throw_arm.gd")
var moves := ["l1", "l2", "l3", "", "upper", "", "sweep_r", "sweep_l", "", "whirl", ""]
const WARM := Color(1.0, 0.62, 0.25)

var volt: Node3D
var target: Node3D
var auto := true
var calm := false                # slow motion
var aimed := true                # the steel post is there to be hit
var group := 0
var look := 0
var _next := 0
var _wait := 1.0
var _stop := 0.0
var _struck := false
var _ui_root: Control
var _panel: PanelContainer
var _rows: VBoxContainer
var _tabs: HFlowContainer
var _looks: HFlowContainer
var _keys: HFlowContainer
var _note: Label
var _note_left := 0.0
var _env: Environment
var _lamps_of_room: Array = []
var _over_ui := false
# Filming.
var _out := ""
var _only: Array = []
var _from := 0
var _frames := 0
var _f := 0
var _pace := 1.0
var _stills := false
var _from_eye := Vector3(-2.6, 0.75, 3.1)
var _caption: Label

func _fit(cheap: bool, little: bool) -> Node3D:
	return ThrowArm.on(robot, cheap, little)

func _ready() -> void:
	super()
	_end_show()
	_over.get_parent().hide()
	near_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_dim()
	pos = Vector2.ZERO
	face = 0.0
	crate.hide()
	crate.position = Vector3(40, 0, 40)
	volt = Volt.new()
	add_child(volt)
	volt.cable = arm.cable_mat
	volt.environment = _env
	_post()
	arm.set_club(true)
	var words := ""
	for a in OS.get_cmdline_user_args():
		var s := a.split("=")
		match s[0]:
			"out": _out = s[1]
			"at":
				_only = Array(s[1].split(",")).map(func(x): return int(x))
				_stills = true
			"from": _from = int(s[1])
			"frames": _frames = int(s[1])
			"preset": look = int(s[1])
			"slow": _pace = float(s[1])
			"eye": _from_eye = Vector3(float(s[1].get_slice(",", 0)), float(s[1].get_slice(",", 1)), float(s[1].get_slice(",", 2)))
			"words": words = s[1].replace("_", " ")
			"notarget": aimed = false
			"moves": moves = Array(s[1].split(","))
			"group": group = int(s[1])
	volt.preset(look)
	for i in 100:
		_step(1.0 / 60.0)
	_build_ui()
	if _out != "" and not "ui" in OS.get_cmdline_user_args():
		_ui_root.hide()
	if words != "":
		_caption = _label(words, 34, WARM)
		_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		_caption.position += Vector2(48, -84)
		_ui_root.get_parent().add_child(_caption)

# Night in the lab, so the neon has something to light.
func _dim() -> void:
	for c in get_children():
		if c is WorldEnvironment:
			_env = c.environment
		elif c is Light3D:
			c.light_energy *= 0.42
	_env.background_color = Color(0.012, 0.014, 0.02)
	_env.fog_depth_begin = 6.0
	_env.fog_light_color = Color(0.012, 0.014, 0.02)
	_env.fog_density = 0.1
	_env.ambient_light_energy = 0.5
	_env.glow_enabled = true
	_env.glow_strength = 1.0
	_env.glow_bloom = 0.05
	_env.glow_hdr_threshold = 0.9
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	_block(self, Vector3(200, 0.1, 200), _paint(Color(0.05, 0.055, 0.062), 0.35, 0.42), Vector3(0, -0.055, 0))

# A steel post to hit.
func _post() -> void:
	target = Node3D.new()
	add_child(target)
	target.position = Vector3(0.15, 0, 1.55)
	var steel := _paint(Color(0.32, 0.33, 0.35), 0.9, 0.38)
	var dark := _paint(Color(0.09, 0.09, 0.10), 0.7, 0.5)
	_wheel(target, 0.13, 1.5, steel, Vector3(0, 0.75, 0), Vector3.UP)
	for y in [0.06, 0.55, 1.1, 1.5]:
		_wheel(target, 0.17, 0.07, dark, Vector3(0, y, 0), Vector3.UP)
	_wheel(target, 0.34, 0.05, dark, Vector3(0, 0.025, 0), Vector3.UP)

func _step(delta: float) -> void:
	target.visible = aimed
	volt.metal = [target.position + Vector3.UP * 0.4, target.position + Vector3.UP * 0.8, target.position + Vector3.UP * 1.2] if aimed else []
	# A blow stops dead for an instant where it lands.
	if _stop > 0.0:
		_stop -= delta
		delta *= 0.06
	if auto and arm.is_club:
		_wait -= delta
		if _wait <= 0.0 and (not combo.busy() or combo.ready_for_more()):
			_go(moves[_next])
			_next = (_next + 1) % moves.size()
	wish = Vector2.ZERO
	vel = Vector2.ZERO
	_held.clear()
	_press.clear()
	show_at = 99 if show_at < 0 else show_at   # main.gd's own steering stays out of it
	super(delta)
	# Steps he takes into a blow come back to him between blows, so he stays in the picture.
	if not combo.busy():
		pos = pos.lerp(Vector2.ZERO, 1.0 - exp(-delta * 5.0))
	pos = pos.limit_length(0.35)
	var hitting: bool = combo.swinging()
	if not hitting:
		_struck = false
	elif aimed and not _struck:
		for i in range(8, arm.p.size() - 8):
			var q: Vector3 = arm.p[i]
			if Vector2(q.x - target.position.x, q.z - target.position.z).length() < 0.24 and q.y < 1.6:
				_struck = true
				_stop = 0.07
				volt.burst(q, (q - target.position) * Vector3(1, 0, 1) + Vector3(0, 0.1, -0.2), 1.0 if combo.move != "l3" else 1.6)
				var skin: Array = []
				for k in 14:
					var a := randf() * TAU
					skin.append(target.position + Vector3(cos(a) * 0.15, randf_range(0.2, 1.55), sin(a) * 0.15))
				volt.cling(skin)
				break
	volt.out = arm.out / arm.K
	volt.drive(delta, arm.p if arm.is_club or arm.rigid > 0.5 else PackedVector3Array(), combo.busy() and not combo.past_blow() or hitting, camera)

func _go(move: String) -> void:
	if move == "":
		_wait = 1.5
		return
	combo._start(move, {})
	_wait = 0.1

func _camera(real: float) -> void:
	var size := get_viewport().get_visible_rect().size
	var tall := size.y > size.x
	var off := Basis(Vector3.UP, orbit.x) * _from_eye
	off = off.rotated(off.cross(Vector3.UP).normalized(), clampf(orbit.y, -0.25, 1.2))
	var open: bool = _panel != null and _ui_root.visible and _panel.visible
	camera.fov = 42.0 if not tall else 50.0
	_eye = _eye.lerp(Vector3(pos.x * 0.5, 0.98, pos.y * 0.5 + 0.35), 1.0 - exp(-real * 5.0))
	if tall:
		off *= 1.75
	camera.position = _eye + off * zoomed
	camera.look_at(_eye)
	# Make room for the panel.
	camera.h_offset = (0.75 if open and not tall else 0.0) * zoomed
	camera.v_offset = (-1.25 if open and tall else 0.0) * zoomed

var zoomed := 1.0

func _process(real: float) -> void:
	if _out != "":
		_film()
		return
	real = minf(real, 0.05)
	_step(real * (0.25 if calm else 1.0))
	_camera(real)
	_note_left -= real
	_note.modulate.a = clampf(_note_left, 0.0, 1.0)

func _film() -> void:
	var n := _f - 1
	if n >= _from and (n in _only if _stills else true):
		get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [_out, n], 0.94)
	var last: int = _only.max() if _stills else _from + _frames - 1
	if n >= last:
		get_tree().quit()
		return
	var dt := _pace / 30.0
	var k := ceili(dt * 60.0)
	for i in k:
		_step(dt / k)
	_camera(1.0 / 30.0)
	_f += 1
	# Only what is kept gets drawn.
	RenderingServer.render_loop_enabled = _f >= _from and (not _stills or _only.any(func(x): return x - _f >= -1 and x - _f < 2))

# ---------------- the panel ----------------

func _label(text: String, size: int, tone := Color(0.9, 0.93, 0.96)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", tone)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _box(tone: Color, line := Color.TRANSPARENT, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = tone
	s.border_color = line
	s.set_border_width_all(2 if line.a > 0.0 else 0)
	s.set_corner_radius_all(9)
	s.set_content_margin_all(pad)
	return s

func _knob(into: Node, text: String, what: Callable, on := false, size := 19) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(0.06, 0.05, 0.04) if on else Color(0.9, 0.93, 0.96))
	b.add_theme_color_override("font_hover_color", Color(0.06, 0.05, 0.04) if on else Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _box(WARM if on else Color(0.10, 0.115, 0.14, 0.92), Color(1, 1, 1, 0.12)))
	b.add_theme_stylebox_override("hover", _box(WARM.lightened(0.2) if on else Color(0.17, 0.19, 0.23, 0.95), Color(1, 1, 1, 0.25)))
	b.add_theme_stylebox_override("pressed", _box(Color(0.4, 0.28, 0.14), WARM))
	b.pressed.connect(what)
	into.add_child(b)
	return b

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui_root)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _box(Color(0.03, 0.036, 0.048, 0.86), Color(1, 1, 1, 0.1), 14))
	_ui_root.add_child(_panel)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 10)
	_panel.add_child(all)
	_tabs = HFlowContainer.new()
	_tabs.add_theme_constant_override("h_separation", 3)
	all.add_child(_tabs)
	_rows = VBoxContainer.new()
	_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 2)
	all.add_child(_rows)
	_looks = HFlowContainer.new()
	_ui_root.add_child(_looks)
	_keys = HFlowContainer.new()
	_ui_root.add_child(_keys)
	_note = _label("", 22, WARM)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ui_root.add_child(_note)
	_fill()
	_lay_out()
	get_window().size_changed.connect(_lay_out.call_deferred)

func _lay_out() -> void:
	if _panel == null:
		return
	var s := get_viewport().get_visible_rect().size
	if s.y > s.x:
		_panel.size = Vector2(s.x - 20, 0)
		_panel.position = Vector2(10, s.y - _panel.get_combined_minimum_size().y - 10)
		_looks.position = Vector2(12, 12)
		_looks.size = Vector2(s.x - 24, 100)
		_keys.position = Vector2(12, _panel.position.y - 54)
		_keys.size = Vector2(s.x - 24, 54)
	else:
		_panel.position = Vector2(s.x - 474, 10)
		_panel.size = Vector2(464, s.y - 20)
		_looks.position = Vector2(14, 12)
		_looks.size = Vector2(s.x - 500, 100)
		_keys.position = Vector2(14, s.y - 62)
		_keys.size = Vector2(s.x - 500, 54)
	_note.position = Vector2(_looks.position.x, _keys.position.y - 44)
	_note.size = Vector2(_keys.size.x, 30)

func _say(text: String) -> void:
	_note.text = text
	_note_left = 3.5

func _fill() -> void:
	for c in [_tabs, _rows, _looks, _keys]:
		for k in c.get_children():
			c.remove_child(k)
			k.queue_free()
	for i in Volt.PRESETS.size():
		_knob(_looks, Volt.PRESETS[i][0], func() -> void:
			look = i
			volt.preset(i)
			_fill(), i == look)
	_knob(_looks, "SURPRISE ME", func() -> void:
		look = -1
		volt.shuffle()
		_fill())
	_knob(_keys, "AUTO", func() -> void: auto = not auto; _next = 0; _wait = 0.0; _fill(), auto)
	_knob(_keys, "SWING", _swing)
	_knob(_keys, "SLOW", func() -> void: calm = not calm; _fill(), calm)
	_knob(_keys, "POST", func() -> void: aimed = not aimed; _fill(), aimed)
	_knob(_keys, "COPY", func() -> void:
		DisplayServer.clipboard_set(volt.code())
		_say("Copied. Paste it in the chat to keep this look."))
	_knob(_keys, "SLIDERS", func() -> void: _panel.visible = not _panel.visible; _fill(), _panel.visible)
	for i in Volt.GROUPS.size():
		_knob(_tabs, Volt.GROUPS[i][0], func() -> void: group = i; _fill(), i == group, 15)
	for r in Volt.GROUPS[group][1]:
		_row(r)
	_lay_out.call_deferred()

func _row(r: Array) -> void:
	var top := HBoxContainer.new()
	_rows.add_child(top)
	var name_ := _label(r[2], 18)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_)
	var digits := 0 if r[5] >= 1.0 else (1 if is_equal_approx(fposmod(r[5] * 10.0, 1.0), 0.0) else (3 if r[5] < 0.01 else 2))
	var number := _label(String.num(volt.v[r[0]], digits), 18, WARM)
	top.add_child(number)
	var bar := HSlider.new()
	bar.min_value = r[3]
	bar.max_value = r[4]
	bar.step = r[5]
	bar.value = volt.v[r[0]]
	bar.focus_mode = Control.FOCUS_NONE
	bar.custom_minimum_size = Vector2(0, 36)
	bar.add_theme_icon_override("grabber", _dot(26, WARM))
	bar.add_theme_icon_override("grabber_highlight", _dot(30, WARM.lightened(0.3)))
	var rail := _box(Color(0.2, 0.23, 0.28), Color.TRANSPARENT, 4)
	bar.add_theme_stylebox_override("slider", rail)
	bar.add_theme_stylebox_override("grabber_area", _box(WARM.darkened(0.35), Color.TRANSPARENT, 4))
	bar.add_theme_stylebox_override("grabber_area_highlight", _box(WARM.darkened(0.2), Color.TRANSPARENT, 4))
	if r[0] in ["hue", "hue2"]:
		var g := GradientTexture2D.new()
		g.gradient = Gradient.new()
		g.gradient.offsets = PackedFloat32Array([0, 0.166, 0.333, 0.5, 0.666, 0.833, 1])
		g.gradient.colors = PackedColorArray([Color.RED, Color.YELLOW, Color.GREEN, Color.CYAN, Color.BLUE, Color.MAGENTA, Color.RED])
		g.height = 10
		var s := StyleBoxTexture.new()
		s.texture = g
		s.set_content_margin_all(5)
		bar.add_theme_stylebox_override("slider", s)
		bar.add_theme_stylebox_override("grabber_area", StyleBoxEmpty.new())
		bar.add_theme_stylebox_override("grabber_area_highlight", StyleBoxEmpty.new())
	bar.value_changed.connect(func(x: float) -> void:
		volt.v[r[0]] = x
		number.text = String.num(x, digits))
	_rows.add_child(bar)

static var _dots := {}

static func _dot(size: int, tone: Color) -> Texture2D:
	var id := "%d%s" % [size, tone.to_html()]
	if not _dots.has(id):
		var im := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
		for y in size:
			for x in size:
				var d := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length()
				im.set_pixel(x, y, Color(tone, clampf(size * 0.5 - d, 0.0, 1.0)))
		_dots[id] = ImageTexture.create_from_image(im)
	return _dots[id]

func _swing() -> void:
	auto = false
	if combo.busy() and not combo.ready_for_more():
		return
	_go(["l1", "l2", "l3"][_next % 3])
	_next = (_next + 1) % 3
	if _next == 1:
		_fill()

# Dragging off the panel looks round; the wheel, or two fingers, comes closer.
var _fingers := {}
func _input(_event: InputEvent) -> void:
	pass

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_fingers[event.index] = event.position
		else:
			_fingers.erase(event.index)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		if _fingers.size() >= 2:
			var other: Vector2 = _fingers.values()[0] if _fingers.keys()[0] != event.index else _fingers.values()[1]
			var before: float = (_fingers[event.index] as Vector2).distance_to(other)
			zoomed = clampf(zoomed * before / maxf(20.0, event.position.distance_to(other)), 0.45, 2.0)
		else:
			orbit += Vector2(-event.relative.x, event.relative.y) * 0.006
		_fingers[event.index] = event.position
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_mask:
		orbit += Vector2(-event.relative.x, event.relative.y) * 0.006
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoomed = maxf(0.45, zoomed * 0.92)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoomed = minf(2.0, zoomed * 1.08)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: _swing()
			KEY_TAB: _panel.visible = not _panel.visible; _fill()
			KEY_T: calm = not calm; _fill()
