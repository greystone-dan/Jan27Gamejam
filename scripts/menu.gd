extends Control
# The pause menu and the page that lists every control. The start screen opens the same page.
const T := preload("res://scripts/tune.gd")
const Hud := preload("res://scripts/hud.gd")
const GRAPHICS := ["Full", "Simple", "Bare"]

# What it does, on keyboard and mouse, on a gamepad. One word alone starts a group.
const LEFT := [
	["MOVE"],
	["Walk", "W A S D", "left stick"],
	["Jump", "Space", "A"],
	["Dash", "Shift", "B"],
	["Cover (stands or crouches by it)", "C", "press right stick"],
	["SHOOT"],
	["Aim and fire", "hold right button", "LT aims, RT fires"],
	["Reload", "R", "X"],
	["Change gun", "1  2  or wheel", "Y"],
	["Grenade", "tap V", "D-pad right"],
	["Plasma grenade", "hold V, let go", "hold D-pad right"]]
const RIGHT := [
	["CLUB"],
	["Light string", "click left", "RB"],
	["Heavy, in the way you drag", "hold left, drag, let go", "hold RB, push right stick"],
	["Thrust", "hold left still, let go", "hold RB, let go"],
	["Finish a stunned robot", "click left beside it", "RB"],
	["Block, parry, send shots back", "F", "LT and RB"],
	["Lock on", "X   (wheel changes target)", "press left stick"],
	["CABLE"],
	["Throw the loop", "hold E, point, let go", "hold LB, aim, let go"],
	["Wind in what it caught", "hold E again", "hold LB again"],
	["Let go of it", "tap E", "tap LB"],
	["Reel yourself home", "hold Q", "D-pad down"],
	["Lock it tight, to trip robots", "hold Z", "D-pad left"],
	["Send power down it", "G", "D-pad up"]]

var game: Node
var pause: Control
var page: Control
var _first: Button
var _back: Button
var _gfx: Button
var _tape: Button
var _from: Control = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_pause()
	_build_page()

func _sheet() -> VBoxContainer:
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.015, 0.02, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.visible = false
	add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	shade.add_child(box)
	return box

func _word(parent: Node, text: String, size_: int, color: Color, side := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = side
	parent.add_child(l)
	return l

func _choice(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(560, 68)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_focus_color", Hud.CYAN)
	b.add_theme_color_override("font_hover_color", Hud.CYAN)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.set_border_width_all(3)
	ring.border_color = Hud.CYAN
	ring.set_corner_radius_all(4)
	b.add_theme_stylebox_override("focus", ring)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _build_pause() -> void:
	var box := _sheet()
	pause = box.get_parent()
	_word(box, "PAUSED", 72, Hud.CYAN)
	_word(box, "", 10, Hud.GREY)
	_first = _choice(box, "RESUME", func() -> void: game.set_paused(false))
	_choice(box, "RESTART THIS LEVEL", func() -> void: game.restart_level())
	_choice(box, "CONTROLS", func() -> void: show_page(pause))
	_gfx = _choice(box, "", func() -> void:
		game.toggle("simple")
		_names())
	_tape = _choice(box, "", func() -> void:
		game.next_tape()
		_names())
	_choice(box, "FULL SCREEN ON OR OFF", flip_screen)
	_slider(box, "Volume", "volume")
	_slider(box, "Music", "music")
	_choice(box, "BACK TO THE START SCREEN", func() -> void: game.to_title())
	_word(box, "Tab opens the sandbox panel, with every slider      O sets the camera", 22, Hud.GREY)

func _slider(box: Node, name_: String, what: String) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	_word(row, name_, 30, Hud.WHITE).custom_minimum_size.x = 130
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(T.v[what])
	s.custom_minimum_size = Vector2(410, 52)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(to: float) -> void:
		T.v[what] = to
		T.save()
		if what == "volume":
			game.sfx.play("click", 0.0, 1.0, 0.0, 60))
	row.add_child(s)

func _build_page() -> void:
	var box := _sheet()
	page = box.get_parent()
	_word(box, "CONTROLS", 56, Hud.CYAN)
	var halves := HBoxContainer.new()
	halves.alignment = BoxContainer.ALIGNMENT_CENTER
	halves.add_theme_constant_override("separation", 70)
	box.add_child(halves)
	for half in [LEFT, RIGHT]:
		var g := GridContainer.new()
		g.columns = 3
		g.add_theme_constant_override("h_separation", 26)
		g.add_theme_constant_override("v_separation", 9)
		halves.add_child(g)
		for row in half:
			if row.size() == 1:
				_word(g, row[0], 24, Hud.CYAN, HORIZONTAL_ALIGNMENT_LEFT)
				_word(g, "keys and mouse", 18, Hud.GREY, HORIZONTAL_ALIGNMENT_LEFT)
				_word(g, "gamepad", 18, Hud.GREY, HORIZONTAL_ALIGNMENT_LEFT)
				continue
			_word(g, row[0], 23, Hud.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
			_word(g, row[1], 23, Hud.AMBER, HORIZONTAL_ALIGNMENT_LEFT)
			_word(g, row[2], 20, Hud.GREY, HORIZONTAL_ALIGNMENT_LEFT)
	_word(box, "More: hold F then click to bash      hold F then hold click when the white bar is full for an overload\nAlt with A or D leans      L graphics      P tape look      Y throw feel      O camera      N next room      Tab sandbox panel      Esc pause", 21, Hud.GREY)
	_back = _choice(box, "BACK", close_page)

func _names() -> void:
	_gfx.text = "GRAPHICS:  " + GRAPHICS[game.graphics].to_upper()
	_tape.text = "TAPE LOOK:  " + game.vhs.title().to_upper()

func open(on: bool) -> void:
	pause.visible = on
	page.visible = false
	if on:
		_names()
		_first.grab_focus()

func show_page(from: Control) -> void:
	_from = from
	from.visible = false
	page.visible = true
	_back.grab_focus()

func close_page() -> void:
	page.visible = false
	if _from:
		_from.visible = true
	if _from == pause:
		_first.grab_focus()

static func flip_screen() -> void:
	var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
