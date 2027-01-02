extends CanvasLayer
# Crosshair, readouts, title card, and the sandbox panel.
const T := preload("res://scripts/tune.gd")
const Hook := preload("res://scripts/hook.gd")
const MENU := "res://scripts/menu.gd"
const PANEL_WIDTH := 640.0
const CYAN := Color(0.4, 1.0, 0.92)
const AMBER := Color(1.0, 0.72, 0.25)
const WHITE := Color(0.85, 0.88, 0.88)
const GREY := Color(0.55, 0.65, 0.66)
const SWITCHES := [["still", "Freeze enemies  (H)"], ["slow", "Slow motion  (J)"], ["god", "Cannot die  (K)"], ["endless_ammo", "Endless ammo"], ["drag_throw", "Throw by dragging back (E)"], ["waves_on", "Enemy waves"], ["cord_on", "Power cable"], ["simple", "Graphics level  (L)"]]

# Enough to start with. The rest is taught as you play, and on the controls page.
const KEYS := [
	["WASD  +  mouse", "move and look"],
	["Right button", "hold to aim and shoot"],
	["Left button", "club: click for a string, drag and let go for a heavy blow"],
	["E", "throw the cable: hold, point, let go. Hold again to wind in"],
	["F", "block"],
	["Space     Shift", "jump     dash"]]

var game: Node
var draw: Control
var _open := Callable()
var lab_switches: Array = []
var lab_costs: Array = []
var screen: ShaderMaterial
var screen_rect: Control
var title: Control
var menu: Control
var healed := 0.0
var panel: PanelContainer
var hurt := 0.0
var hit_mark := 0.0
var kill_mark := 0.0
var banner := ""
var banner_time := 0.0
var sliders := []
var switches := {}
# Counts down to writing the settings file, so a drag saves once.
var save_wait := 0.0

func _ready() -> void:
	var rect := ColorRect.new()
	screen_rect = rect
	screen = ShaderMaterial.new()
	screen.shader = preload("res://shaders/screen.gdshader")
	rect.material = screen
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)

	draw = Control.new()
	draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.draw.connect(_paint)
	add_child(draw)
	_build_title()
	_build_panel()
	_build_view()
	menu = load(MENU).new()
	menu.game = game
	add_child(menu)

func _text(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _build_title() -> void:
	title = ColorRect.new()
	title.color = Color(0.0, 0.02, 0.03, 0.72)
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	title.add_child(box)
	_text(box, "REMOTE OPERATOR LINK", 72, Color(0.4, 1.0, 0.92))
	_text(box, "an old analog robot, wired to the wall by one long cable", 30, Color(0.6, 0.7, 0.72))
	_menu(box)
	if DisplayServer.is_touchscreen_available():
		_text(box, "Left thumb moves      Right thumb aims, push past the orange ring to fire\nTHROW: hold, pull back and let go to throw a loop of cable. Hold it again to wind in, tap to let go\nCLUB: tap for slashes, hold for a heavy blow\nREEL IN pulls you home along the cable      LOCK holds it tight      CAMERA and MENU have the settings", 34, Color(0.88, 0.9, 0.9))
		return
	var keys := GridContainer.new()
	keys.columns = 2
	keys.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	keys.add_theme_constant_override("h_separation", 40)
	keys.add_theme_constant_override("v_separation", 10)
	box.add_child(keys)
	for row in KEYS:
		for i in 2:
			var l := _text(keys, row[i], 30, AMBER if i == 0 else Color(0.88, 0.9, 0.9))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if i == 0 else HORIZONTAL_ALIGNMENT_LEFT
	var more := _button(box, "ALL CONTROLS AND GAMEPAD", func() -> void: menu.show_page(title))
	more.add_theme_font_size_override("font_size", 26)
	more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	more.custom_minimum_size = Vector2(460, 60)
	_text(box, "Esc pauses, with sound and graphics settings", 22, GREY)

# Where to begin.
func _menu(box: Node) -> void:
	var rows := HBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override("separation", 20)
	box.add_child(rows)
	for pick in [["wake", "START   (Enter)"], ["drop", "LEVEL 2"], ["dark", "LEVEL 3"], ["hold", "LEVEL 4"], ["arena", "SANDBOX   (0)"]]:
		var b := _button(rows, pick[1], func() -> void: game.start_at(pick[0]))
		b.add_theme_font_size_override("font_size", 34)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if pick[0] == "wake":
			b.add_theme_color_override("font_color", AMBER)
		if pick[0] == "arena" and game.can_simulate():
			var lab := _button(rows, "EXPLOSION LAB   (5)", func() -> void: game.start_lab())
			lab.add_theme_font_size_override("font_size", 34)
			lab.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			lab.custom_minimum_size = Vector2(380, 84)
		b.custom_minimum_size = Vector2(300 if pick[0] in ["wake", "arena"] else 170, 84)
	var more := HBoxContainer.new()
	more.alignment = BoxContainer.ALIGNMENT_CENTER
	more.add_theme_constant_override("separation", 20)
	box.add_child(more)
	for pick in [["shift", "LEVEL 5"], ["crossing", "LEVEL 6"], ["round", "LEVEL 7"]]:
		var b := _button(more, pick[1], func() -> void: game.start_at(pick[0]))
		b.add_theme_font_size_override("font_size", 34)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = Vector2(170, 84)

func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(24, 92)
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.06, 0.9)
	style.set_content_margin_all(16)
	style.set_border_width_all(2)
	style.border_color = Color(0.25, 0.8, 0.75)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_text(box, "SANDBOX   (Tab to close)", 24, CYAN)

	var tabs := _grid(box, 6)
	var pages: Array[Control] = []
	var heads: Array[Button] = []
	var one_lit := ButtonGroup.new()
	var names := ["Spawn"]
	for group in T.GROUPS:
		names.append(group[0])
	for i in names.size():
		heads.append(_button(tabs, names[i], func() -> void: _show_tab(i, pages, heads), true))
		heads[i].button_group = one_lit
	var holder := VBoxContainer.new()
	# Tall enough for the longest page, so the buttons below stay put.
	holder.custom_minimum_size.y = 512
	box.add_child(holder)
	pages.append(_sandbox_page(holder))
	for group in T.GROUPS:
		if group[0] in ["Explosions", "Smoke + fire", "Grenades"]:
			pages.append(_lab_page(holder, group))
			continue
		pages.append(_slider_page(holder, group[1]))
		if group[0] == "Electric":
			# Whole looks for the electric club, above its sliders' numbers.
			_text(pages[-1], "Ready-made looks", 18, GREY)
			var looks := _grid(pages[-1], 3)
			var kinds: Array = preload("res://scripts/volt.gd").PRESETS
			for i in kinds.size():
				_button(looks, kinds[i][0].capitalize(), func() -> void:
					T.volt_look(i)
					_refresh("%s club" % kinds[i][0].capitalize()))
	_show_tab(game.panel_tab, pages, heads)
	_open = func(i: int) -> void: _show_tab(i, pages, heads)

	_text(box, "Feel presets", 18, GREY)
	var presets := _grid(box, 4)
	for name in T.PRESETS:
		_button(presets, name, func() -> void:
			T.use_preset(name)
			_refresh("%s feel" % name))
	_text(box, "My own settings", 18, GREY)
	var mine := _grid(box, 6)
	for i in range(1, T.SLOTS + 1):
		var slot := str(i)
		var load_button := _button(mine, "Load " + slot, func() -> void:
			if T.slots.has(slot):
				T.use(T.slots[slot])
				_refresh("Loaded " + slot))
		load_button.disabled = not T.slots.has(slot)
		_button(mine, "Save " + slot, func() -> void:
			T.slots[slot] = T.v.duplicate()
			load_button.disabled = false
			_refresh("Saved as " + slot))
	var tools := _grid(box, 4)
	_button(tools, "Undo", func() -> void:
		if not T.before.is_empty():
			T.use(T.before.duplicate())
			_refresh("Undone"))
	_button(tools, "Reset all", func() -> void:
		T.use({})
		_refresh("All settings reset"))
	_button(tools, "Copy to share", func() -> void:
		DisplayServer.clipboard_set(JSON.stringify(T.altered()))
		say("Settings copied", 1.2))
	_button(tools, "Paste", func() -> void:
		var found: Variant = JSON.parse_string(DisplayServer.clipboard_get())
		if found is Dictionary and (found.is_empty() or not T.clean(found).is_empty()):
			T.use(T.clean(found))
			_refresh("Settings pasted")
		else:
			say("No settings on the clipboard", 1.5))

# Big sliders for the camera, made for a thumb. The robot stays in sight above them.
var view_panel: PanelContainer
func _build_view() -> void:
	view_panel = PanelContainer.new()
	view_panel.visible = false
	view_panel.add_theme_stylebox_override("panel", panel.get_theme_stylebox("panel"))
	add_child(view_panel)
	view_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	view_panel.offset_left = -620.0
	view_panel.offset_right = 620.0
	view_panel.offset_bottom = -24.0
	view_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	view_panel.add_child(box)
	var shows := []
	# Zoom counts up as you come closer, so it is the distance turned over.
	for s in [["cam_zoom", "Zoom", 56.0, 250.0], ["cam_turn", "Turn", -180.0, 180.0], ["cam_tilt", "Height", 35.0, 80.0]]:
		var key: String = s[0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		box.add_child(row)
		var name := _text(row, s[1], 32, WHITE)
		name.custom_minimum_size.x = 130
		var slider := HSlider.new()
		slider.min_value = s[2]
		slider.max_value = s[3]
		slider.step = 1.0
		slider.custom_minimum_size.y = 76
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.focus_mode = Control.FOCUS_NONE
		slider.scrollable = false
		slider.add_theme_icon_override("grabber", _knob(CYAN))
		slider.add_theme_icon_override("grabber_highlight", _knob(Color.WHITE))
		row.add_child(slider)
		var value := _text(row, "", 32, CYAN)
		value.custom_minimum_size.x = 120
		var show := func() -> void:
			var now: float = 100.0 / float(T.v[key]) if key == "cam_zoom" else float(T.v[key])
			slider.set_value_no_signal(now)
			value.text = "%d" % roundi(now)
		slider.value_changed.connect(func(x: float) -> void:
			T.v[key] = 100.0 / x if key == "cam_zoom" else x
			value.text = "%d" % roundi(x)
			save_wait = 0.5)
		shows.append(show)
	view_panel.visibility_changed.connect(func() -> void:
		for show in shows:
			show.call()
		for s in sliders:
			s[0].set_value_no_signal(T.v[s[1]])
			s[2].call())
	var row := _grid(box, 3)
	for b in [
		_button(row, "ORIGINAL VIEW", func() -> void:
			T.first_view()
			for show in shows:
				show.call()),
		_button(row, "SAVE AS MY DEFAULT", func() -> void:
			T.keep_view()
			game.set_view()
			say("YOUR DEFAULT VIEW", 1.5)),
		_button(row, "DONE", func() -> void: game.set_view())]:
		b.custom_minimum_size.y = 76
		b.add_theme_font_size_override("font_size", 28)

func _knob(color: Color) -> Texture2D:
	var g := GradientTexture2D.new()
	g.width = 64
	g.height = 64
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.88, 0.98])
	g.gradient.colors = PackedColorArray([color, Color(color, 0.0)])
	return g

func _grid(parent: Node, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	parent.add_child(g)
	return g

func _button(parent: Node, text: String, action: Callable, toggles := false) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = toggles
	# Never takes the keyboard, so Space and Tab stay with the game.
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_pressed_color", Color(0.02, 0.05, 0.06))
	var on := StyleBoxFlat.new()
	on.bg_color = CYAN
	on.set_corner_radius_all(3)
	on.set_content_margin_all(4)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_color_override("font_hover_pressed_color", Color(0.02, 0.05, 0.06))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

# Opens a slider page by its name.
func open_page(name: String) -> void:
	for i in T.GROUPS.size():
		if T.GROUPS[i][0] == name:
			_open.call(i + 1)

func _show_tab(at: int, pages: Array[Control], heads: Array[Button]) -> void:
	game.panel_tab = at
	for i in pages.size():
		pages[i].visible = i == at
	heads[at].button_pressed = true

func _sandbox_page(parent: Node) -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	parent.add_child(page)
	_text(page, "Click to add one nearby, or press the key to place it at the crosshair", 18, GREY)
	var spawns := _grid(page, 4)
	for i in game.SPAWNS.size():
		var row: Array = game.SPAWNS[i]
		_button(spawns, "%s  (%d)" % [row[1], (i + 3) % 10], func() -> void: game.spawn_near(row[0]))
	if game.Enemy.Person.here():
		for row in game.PEOPLE:
			_button(spawns, row[1], func() -> void: game.spawn_near(row[0]))
		_button(spawns, "Human squad", func() -> void:
			for who in ["raider", "raider", "trooper", "trooper", "brute"]:
				game.spawn_near(who))
	_button(spawns, "5 gunners", func() -> void:
		for i in 5:
			game.spawn_near("gunner"))
	_button(spawns, "10 scrappers", func() -> void:
		for i in 10:
			game.spawn_near("scrapper"))
	_text(page, "Cover: click to add, B puts the last one at the crosshair", 18, GREY)
	var kinds := _grid(page, 4)
	for kind in game.Cover.KINDS:
		_button(kinds, game.Cover.KINDS[kind].name, func() -> void: game.build_near(kind))
	_text(page, "Switches", 18, GREY)
	var flips := _grid(page, 2)
	for row in SWITCHES:
		switches[row[0]] = _button(flips, row[1], func() -> void: game.toggle(row[0]), true)
	_text(page, "Levels and cable rooms (N for the next one)", 18, GREY)
	var rooms := _grid(page, 4)
	for name in game.Puzzle.ORDER:
		_button(rooms, game.Puzzle.data(name).name, func() -> void: game.go_to_room(name))
	_button(page, "Set the camera view  (O)", func() -> void: game.set_view())
	_text(page, "Clean up", 18, GREY)
	var clean := _grid(page, 2)
	_button(clean, "Clear enemies  (Backspace)", func() -> void: game.clear_all())
	_button(clean, "Mend all cover  (M)", func() -> void: game.level.mend())
	_button(clean, "Restart the room", func() -> void: game.rebuild())
	return page

# The explosion lab: set one off, or have it go off again and again while the sliders move.
func _lab_page(parent: Node, group: Array) -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 4)
	parent.add_child(page)
	lab_costs.append(_text(page, "", 15, GREY))
	var row := _grid(page, 6)
	_button(row, "Blast", func() -> void: game.lab_blast("blast"))
	_button(row, "Plasma", func() -> void: game.lab_blast("plasma"))
	_button(row, "Robot dies", func() -> void: game.lab_blast("robot"))
	for what in [["lab_repeat", "Repeat"], ["lab_robots", "Robots"], ["slow", "Slow"]]:
		var b := _button(row, what[1], func() -> void: game.toggle(what[0]), true)
		lab_switches.append([what[0], b])
	if group[0] != "Grenades":
		var looks := _grid(page, 6)
		for name in T.BOOMS:
			_button(looks, name.to_upper(), func() -> void:
				T.boom_look(name)
				_refresh(name)
				game.lab_blast(game.lab_kind))
	var rows := _slider_page(page, group[1])
	rows.add_theme_constant_override("separation", 1)
	return page

func _slider_page(parent: Node, rows: Array) -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 5)
	parent.add_child(page)
	for s in rows:
		var key: String = s[0]
		var row := HBoxContainer.new()
		page.add_child(row)
		var label := _text(row, s[2], 19, WHITE)
		label.custom_minimum_size.x = 288
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var slider := HSlider.new()
		slider.min_value = s[3]
		slider.max_value = s[4]
		slider.step = s[5]
		slider.custom_minimum_size = Vector2(180, 26)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.focus_mode = Control.FOCUS_NONE
		slider.scrollable = false
		row.add_child(slider)
		var value := _text(row, "", 19, WHITE)
		value.custom_minimum_size.x = 62
		var back := Button.new()
		back.text = "x"
		back.flat = true
		back.tooltip_text = "Put this one back"
		back.focus_mode = Control.FOCUS_NONE
		back.custom_minimum_size.x = 26
		back.pressed.connect(func() -> void: slider.value = T.defaults[key])
		row.add_child(back)
		# Anything moved from its starting value shows in amber, with an x to put it back.
		var show := func() -> void:
			var moved := not is_equal_approx(float(T.v[key]), float(T.defaults[key]))
			value.text = String.num(T.v[key], 3)
			label.add_theme_color_override("font_color", AMBER if moved else WHITE)
			back.modulate.a = 1.0 if moved else 0.0
			back.disabled = not moved
		slider.set_value_no_signal(T.v[key])
		show.call()
		slider.value_changed.connect(func(x: float) -> void:
			T.v[key] = x
			show.call()
			game.apply_look()
			save_wait = 0.5)
		sliders.append([slider, key, show])
	return page

# After a preset, load, paste, undo or reset: move every slider to match.
func _refresh(text: String) -> void:
	for s in sliders:
		s[0].set_value_no_signal(T.v[s[1]])
		s[2].call()
	game.apply_look()
	save_wait = 0.01
	say(text, 1.2)

func _exit_tree() -> void:
	if save_wait > 0.0:
		T.save()

func over_panel() -> bool:
	return panel_has(draw.get_global_mouse_position())

func panel_has(at: Vector2) -> bool:
	return panel.visible and panel.get_global_rect().has_point(at) or view_panel.visible and view_panel.get_global_rect().has_point(at)

func say(text: String, seconds := 2.0) -> void:
	banner = text
	banner_time = seconds

func _process(delta: float) -> void:
	hurt = maxf(0.0, hurt - delta * 3.5)
	healed = maxf(0.0, healed - delta * 1.5)
	hit_mark -= delta
	kill_mark -= delta
	banner_time -= delta
	if save_wait > 0.0:
		save_wait -= delta / maxf(Engine.time_scale, 0.01)
		if save_wait <= 0.0:
			T.save()
	for what in switches:
		switches[what].set_pressed_no_signal(game.get(what))
	for s in lab_switches:
		s[1].set_pressed_no_signal(game.get(s[0]))
	for l in lab_costs:
		if l.is_visible_in_tree():
			l.text = game.air.report() if is_instance_valid(game.air) else "Smoke and fire need full graphics (L) on a PC"
	screen.set_shader_parameter("hurt", hurt)
	screen.set_shader_parameter("low", 1.0 if game.player.hp <= 30.0 and game.player.hp > 0.0 else 0.0)
	draw.queue_redraw()

func _paint() -> void:
	if title.visible or menu.page.visible or menu.pause.visible:
		return
	var font := ThemeDB.fallback_font
	var size := draw.size
	# Centred messages keep clear of the panel.
	var left := PANEL_WIDTH + 24.0 if panel.visible else 0.0
	var room := size.x - left
	var p: Node = game.player
	var cyan := Color(0.45, 1.0, 0.92)
	var amber := Color(1.0, 0.72, 0.25)
	if game.graphics > 0:
		draw.draw_string(font, Vector2(size.x - 130, size.y - 24), "%d FPS" % Engine.get_frames_per_second(), HORIZONTAL_ALIGNMENT_RIGHT, 110, 20, Color(cyan, 0.5))

	draw.draw_string(font, Vector2(36, 52), "HULL" + ("   CANNOT DIE" if game.god else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, cyan)
	draw.draw_rect(Rect2(36, 64, 364, 22), Color(0, 0, 0, 0.55))
	game.fight.paint(draw, font)
	var frac := clampf(p.hp / 100.0, 0.0, 1.0)
	draw.draw_rect(Rect2(38, 66, 360 * frac, 18), (cyan if frac > 0.3 else Color(1.0, 0.25, 0.2)).lerp(Color(0.25, 1.0, 0.55), healed))
	draw.draw_string(font, Vector2(size.x - 760, 52), ("WAVE %d    KILLS %d" % [game.wave, game.kills]) if game.waves_on else "%s    KILLS %d" % [game.puzzle.info.name.to_upper(), game.kills], HORIZONTAL_ALIGNMENT_RIGHT, 724, 28, cyan)

	if game.cord_on:
		_paint_cord(font)

	var base := Vector2(36, size.y - 40)
	var name: String = ["CARBINE", "SCATTERGUN"][p.gun]
	draw.draw_string(font, base + Vector2(0, -44), name + "   (1 / 2)", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, amber)
	var width := minf(10.0 if p.gun == 0 else 34.0, 420.0 / float(p.mag[p.gun]) - 3.0)
	width = maxf(width, 1.5)
	for i in p.mag[p.gun]:
		var c := amber if i < p.ammo[p.gun] else Color(0.25, 0.2, 0.12, 0.8)
		draw.draw_rect(Rect2(base.x + i * (width + 3), base.y - 28, width, 28), c)
	# Grenades left, and the next one filling.
	for i in game.nades.most():
		var c: Vector2 = base + Vector2(452 + i * 34, -14)
		draw.draw_circle(c, 11.0, Color(0, 0, 0, 0.55))
		draw.draw_circle(c, 9.0 * clampf(game.nades.left - i, 0.0, 1.0), amber if game.nades.left >= i + 1 else Color(amber, 0.35))
	draw.draw_string(font, base + Vector2(440, -44), "V", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, amber)
	if p.reload_time > 0.0:
		draw.draw_string(font, base + Vector2(0, 30), "RELOADING", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)

	if banner_time > 0.0:
		var a := minf(1.0, banner_time * 2.0)
		draw.draw_multiline_string(font, Vector2(left, size.y * 0.22), banner, HORIZONTAL_ALIGNMENT_CENTER, room, 56, -1, Color(amber, a))
	if game.mode == "dead":
		draw.draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0, 0, 0.25))
		draw.draw_string(font, Vector2(left, size.y * 0.16), "SIGNAL LOST", HORIZONTAL_ALIGNMENT_CENTER, room, 84, Color(1.0, 0.3, 0.25))
		draw.draw_string(font, Vector2(left, size.y * 0.21), "Pulling you back to base. Hold on, or click or tap to speed it up.", HORIZONTAL_ALIGNMENT_CENTER, room, 32, Color.WHITE)

	if game.mode == "play":
		_paint_cover(font, p, cyan)
		_paint_puzzle(font, left, room)
		_paint_damage(font)
		game.tips.paint(draw, font)

	if game.mode == "play" and game.hook.state == "ready" and game.hook.power > 0.06:
		_paint_sling(font, p)
		return
	if game.mode == "play" and game.hook.state == "out":
		# Where it is coming down, until it does.
		_ring(game.hook.spot, float(T.v.throw_catch), Color(1, 1, 1, 0.35), 4.0)
	# Crosshair: opens up as the gun blooms and kicks on each shot.
	var at: Vector2 = game.crosshair()
	var gap: float = 10.0 - p.aim_blend * 6.0 + p.bloom * 16.0 + p.gun_kick * 9.0 + (18.0 if p.gun == 1 else 0.0)
	var col := Color.WHITE if p.reload_time <= 0.0 else Color(1, 1, 1, 0.35)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw.draw_line(at + d * gap, at + d * (gap + 12.0), col, 3.0)
	draw.draw_circle(at, 2.5, col)
	if p.reload_time > 0.0:
		var total: float = p.reload_length()
		draw.draw_arc(at, 26.0, -PI / 2, -PI / 2 + TAU * (1.0 - p.reload_time / total), 32, amber, 4.0)
	if kill_mark > 0.0 or hit_mark > 0.0:
		var c := Color(1.0, 0.25, 0.2) if kill_mark > 0.0 else Color.WHITE
		var len_ := 16.0 if kill_mark > 0.0 else 10.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw.draw_line(at + d * 8.0, at + d * (8.0 + len_), c, 4.0)

# Aiming a throw, drawn on the floor so it lies in the room: arrows running the way it will go, the
# arc of the loop through the air, a ring the size of the loop where it comes down, and what it will do.
func _paint_sling(font: Font, p: Node) -> void:
	var h: Node = game.hook
	var got: Dictionary = h.caught_by_spot
	var short_of_it: bool = h.pull.length() > h.reach_now() - 0.02 and got.is_empty()
	var tone := Color(0.3, 1.0, 0.55) if not got.is_empty() else (Color(1.0, 0.3, 0.2) if h.blocked else AMBER)
	var cam: Camera3D = game.camera
	var end: Vector2 = got.get("p", h.spot)
	var far: float = end.distance_to(p.pos2)
	var wide := float(T.v.throw_catch)
	if far > 0.4:
		var dir: Vector2 = (end - p.pos2) / far
		var side := Vector2(-dir.y, dir.x)
		# As far as the cable goes.
		var edge := PackedVector2Array()
		for i in 17:
			var e: Vector2 = p.pos2 + dir.rotated(lerpf(-0.45, 0.45, i / 16.0)) * h.reach_now()
			edge.append(cam.unproject_position(Vector3(e.x, 0.05, e.y)))
		draw.draw_polyline(edge, Color(tone, 0.9 if short_of_it else 0.25), 3.0, true)
		# Arrows running towards it, faster the harder he pulls.
		var last := far - wide * 0.75
		var run := fmod(Time.get_ticks_msec() * 0.001 * (1.2 + 2.6 * h.power), 0.75)
		var d := 0.8 + run
		while d < last:
			var fade := smoothstep(0.7, 1.3, d) * smoothstep(last, last - 0.4, d)
			_chevron(p.pos2 + dir * d, dir, side, 0.2 + 0.12 * d / far, 0.17, Color(tone, 0.85 * fade))
			d += 0.75
		# The loop's way through the air.
		var from: Vector3 = p.hand()
		var to := Vector3(end.x, 0.5 if got.is_empty() else float(got.get("high", 0.8)), end.y)
		if not got.is_empty():
			to.y += Hook.OVER
		var way := PackedVector2Array()
		for i in 25:
			var u := i / 24.0
			way.append(cam.unproject_position(from.lerp(to, u) + Vector3.UP * h.lift(far, u)))
		draw.draw_polyline(way, Color(0, 0, 0, 0.5), 9.0, true)
		draw.draw_polyline(way, Color(1, 1, 1, 0.9), 4.0, true)
		# Where it comes down.
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		var ring := _ring(end, wide, tone, 6.0)
		if Geometry2D.triangulate_polygon(ring).size():
			draw.draw_colored_polygon(ring, Color(tone, 0.16))
		if not got.is_empty():
			_ring(end, wide * (0.5 + 0.12 * beat), tone, 4.0)
			_sign(font, end, 2.0, _what_for(h, got), tone)
		elif h.blocked:
			for k in [1.0, -1.0]:
				var x: Vector2 = (dir + side * k) * 0.35
				draw.draw_line(cam.unproject_position(Vector3(end.x + x.x, 0.1, end.y + x.y)), cam.unproject_position(Vector3(end.x - x.x, 0.1, end.y - x.y)), tone, 7.0, true)
			_sign(font, end, 1.1, "WALL IN THE WAY", tone)
		elif short_of_it:
			_sign(font, end, 1.1, "ALL THE CABLE", tone)
	if game.drag_throw and not game.using_pad and not game.touch.active and game.pulled.length() > 20.0:
		# The band runs from him, whatever corner the mouse was in.
		var him: Vector2 = cam.unproject_position(p.position + Vector3.UP * 0.9)
		var grip: Vector2 = him - game.pulled.limit_length(game.FULL_PULL) * 0.5
		draw.draw_line(him, grip, Color(1, 1, 1, 0.45), 3.0, true)
		draw.draw_circle(grip, 12.0, tone)

func _ring(at: Vector2, wide: float, tone: Color, thick: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in 37:
		var o: Vector2 = at + Vector2.from_angle(TAU * i / 36.0) * wide
		line.append(game.camera.unproject_position(Vector3(o.x, 0.07, o.y)))
	draw.draw_polyline(line, tone, thick, true)
	line.resize(36)
	return line

# An arrowhead lying on the floor.
func _chevron(at: Vector2, dir: Vector2, side: Vector2, wide: float, deep: float, tone: Color) -> void:
	var shape := PackedVector2Array()
	for q in [[0.0, 1.0], [1.0, 0.0], [0.0, -1.0], [-1.0, -1.0], [0.0, 0.0], [-1.0, 1.0]]:
		var o: Vector2 = at + dir * deep * float(q[0]) + side * wide * float(q[1])
		shape.append(game.camera.unproject_position(Vector3(o.x, 0.06, o.y)))
	if tone.a > 0.02 and Geometry2D.triangulate_polygon(shape).size():
		draw.draw_colored_polygon(shape, tone)

# Big enough to read at a glance, with a dark edge so it shows on any floor.
func _sign(font: Font, at: Vector2, high: float, text: String, tone: Color) -> void:
	var spot: Vector2 = game.camera.unproject_position(Vector3(at.x, high, at.y)) - Vector2(220, 30)
	var room: Vector2 = draw.get_viewport_rect().size
	spot = Vector2(clampf(spot.x, 20.0, room.x - 460.0), clampf(spot.y, 120.0, room.y - 60.0))
	draw.draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_CENTER, 440, 34, 10, Color(0, 0, 0, 0.75))
	draw.draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_CENTER, 440, 34, tone)

# What winding in will do with it.
func _what_for(h: Node, got: Dictionary) -> String:
	match got.kind:
		"foe":
			var heavy: float = h.weight(got.e)
			return "PULL IT IN" if heavy < 3.0 else ("PULL YOU IN" if heavy > 1000.0 else "PULL TOGETHER")
		"block":
			return "DRAG IT"
		"pulley":
			return "WIND IT"
	return "PULL YOU IN"

# How much cord is left, and how many corners it is caught on.
func _paint_cord(font: Font) -> void:
	var left: float = game.cord.left()
	var full: float = game.cord.longest()
	var caught: int = game.cord.corners.size()
	var tone := CYAN if left > 6.0 else (AMBER if left > 2.0 else Color(1.0, 0.25, 0.2))
	var text := "CABLE   %d m" % floori(left) if left > 0.3 else "CABLE   TIGHT"
	if caught > 0:
		text += "     CAUGHT ON %d" % caught
	if game.cord.braced:
		text = "CABLE   LOCKED"
		tone = Color(0.55, 0.85, 1.0)
	elif game.player.reeling:
		text = "CABLE   DRAGGING" if game.puzzle.towing > 0.0 else "CABLE   REELING IN"
	draw.draw_string(font, Vector2(430, 52), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, tone)
	draw.draw_rect(Rect2(430, 64, 304, 22), Color(0, 0, 0, 0.55))
	draw.draw_rect(Rect2(432, 66, 300 * clampf(left / full, 0.0, 1.0), 18), tone)

# What to do in a cable room, and prompts beside things you can use.
func _paint_puzzle(font: Font, left: float, room: float) -> void:
	var z: Node = game.puzzle
	var goal: String = z.info.goal
	if z.stage >= 0:
		goal = z.steps()[z.stage].say
	if game.touch.active:
		goal = goal.replace("Hold E", "Hold THROW").replace("hold E", "hold THROW").replace("press E", "tap THROW").replace("(Q)", "(REEL IN)").replace("(G)", "(POWER)").replace("point, let go", "pull back, let go")
		for swap in [["(E", "(THROW"], ["click the left button, or hold it, drag and let go for a heavy blow", "tap CLUB"], ["(hold Z)", "(LOCK)"], ["(WASD)", "(left thumb)"], ["hold the right button, R reloads", "push the right thumb out"], ["Cover is C", "Cover is COVER"]]:
			goal = goal.replace(swap[0], swap[1])
	if goal != "":
		if z.total() > 0 and (z.stage < 0 or z.steps()[z.stage].has("live")):
			goal += "     %d / %d" % [z.live(), z.total()]
		if z.pad.live and z.total() > 0 and z.pulleys.is_empty() and z.stage < 0:
			goal = "The lift has power. Stand on it to go on"
		draw.draw_string(font, Vector2(left, 128), goal, HORIZONTAL_ALIGNMENT_CENTER, room, 30 if z.stage >= 0 else 24, WHITE)
	_paint_goal(font, z.goal_at())
	if z.near_socket.size() and game.cord_on:
		_label(font, z.near_socket.p, 1.2, "PLUG IN" if game.touch.active else "E   PLUG IN", CYAN)
	if z.pad.size() and z.pad.p.distance_to(game.player.pos2) < 5.0:
		_label(font, z.pad.p, 1.0, ("CABLE ROOMS" if z.which == "arena" else "LIFT") if z.pad.live else "LIFT   NO POWER", CYAN if z.pad.live else AMBER)
	for r in z.rings:
		if r.p.distance_to(game.player.pos2) < game.hook.reach_now() and game.hook.state in ["off", "ready"]:
			_label(font, r.p, 2.3, "HOOK", Color(0.55, 0.85, 1.0))
	for q in z.pulleys:
		if q.p.distance_to(game.player.pos2) < game.hook.reach_now() and game.hook.state in ["off", "ready"] and not (q.live and q.kind == "bridge"):
			# Levers and cranks carry their own names.
			if not q.kind in ["lever", "crank"]:
				_label(font, q.p, 3.5, "PULLEY", Color(0.55, 0.85, 1.0))
	for b in z.blocks:
		if not b.held and b.p.distance_to(game.player.pos2) < 4.5 and z._corners_on(b).size():
			_label(font, b.p, 1.8, "REEL IN TO DRAG" if game.touch.active else "HOLD Q TO DRAG", AMBER)

# A marker on the place to go, or at the edge of the picture when it is out of sight.
func _paint_goal(font: Font, at: Vector2) -> void:
	if at == Vector2.INF or at.distance_to(game.player.pos2) < 1.6:
		return
	var spot: Vector2 = game.camera.unproject_position(Vector3(at.x, 0.1, at.y))
	var edge := Rect2(Vector2(90, 170), draw.size - Vector2(180, 290))
	var tone := Color(CYAN, 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.006))
	if edge.has_point(spot):
		spot.y -= 46.0 + 6.0 * sin(Time.get_ticks_msec() * 0.006)
		draw.draw_colored_polygon(PackedVector2Array([spot, spot + Vector2(-15, -24), spot + Vector2(15, -24)]), tone)
		return
	var mid := edge.get_center()
	var way := spot - mid
	var k := minf(edge.size.x / 2.0 / maxf(absf(way.x), 0.01), edge.size.y / 2.0 / maxf(absf(way.y), 0.01))
	var tip := mid + way * k
	var d := way.normalized()
	var side := Vector2(-d.y, d.x)
	draw.draw_colored_polygon(PackedVector2Array([tip, tip - d * 34.0 + side * 20.0, tip - d * 34.0 - side * 20.0]), tone)
	draw.draw_string(font, tip - d * 62.0 + Vector2(-60, 8), "%d m" % roundi(at.distance_to(game.player.pos2)), HORIZONTAL_ALIGNMENT_CENTER, 120, 22, tone)

func _label(font: Font, at: Vector2, high: float, text: String, color: Color) -> void:
	var spot: Vector2 = game.camera.unproject_position(Vector3(at.x, high, at.y))
	draw.draw_string(font, spot + Vector2(-150, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 300, 22, color)

# Damage dealt to each practice target in this burst, and how fast.
func _paint_damage(font: Font) -> void:
	for e in game.enemies:
		if e.practice() and e.quiet < 2.5 and e.taken > 0.0:
			var at: Vector2 = game.camera.unproject_position(e.position + Vector3(0, 1.3, 0))
			var text := "%d" % roundi(e.taken)
			if e.taken_time > 0.3:
				text += "   (%d a second)" % roundi(e.taken / e.taken_time)
			draw.draw_string(font, at + Vector2(-150, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 300, 24, AMBER)

# Where C will take you, who can hit you, and whether the cover is holding.
func _paint_cover(font: Font, p: Node, cyan: Color) -> void:
	var cam: Camera3D = game.camera
	var red := Color(1.0, 0.3, 0.22)
	if not p.offer.is_empty():
		var spot: Vector2 = p.offer.p
		var along := Vector2(absf(p.offer.n.y), absf(p.offer.n.x)) * 0.6
		var tone := Color(cyan, 0.9) if p.offer.open == 0 else Color(1.0, 0.75, 0.25, 0.9)
		var ends := [spot - along, spot + along]
		var pts := []
		for e in ends:
			pts.append(cam.unproject_position(Vector3(e.x, 0.05, e.y)))
		draw.draw_line(pts[0], pts[1], tone, 5.0)
		for i in 2:
			var tip: Vector2 = ends[i] + p.offer.n * 0.4
			draw.draw_line(pts[i], cam.unproject_position(Vector3(tip.x, 0.05, tip.y)), tone, 5.0)
		var label := cam.unproject_position(Vector3(spot.x, 0.05, spot.y))
		draw.draw_string(font, label + Vector2(-60, 30), "COVER" if game.touch.active else "C", HORIZONTAL_ALIGNMENT_CENTER, 120, 18, tone)

	var level: Node = game.level
	var mine: Array = [] if p.crouched else level.near_cover(p.pos2)
	var target: Vector2 = p.hit_point()
	var centre: Vector2 = cam.unproject_position(p.position + Vector3(0, 0.9, 0))
	var hit := 0
	for e in game.enemies:
		if e.type != "gunner" and e.type != "drone":
			continue
		if p.pos2.distance_to(e.pos2) > 17.0 or level.ray(e.pos2, target, level.near_cover(e.pos2) + mine) <= 1.0:
			continue
		hit += 1
		var to: Vector2 = cam.unproject_position(e.position) - centre
		var dir := to.normalized()
		var side := Vector2(-dir.y, dir.x)
		var tip := centre + dir * 170.0
		var hot: float = 1.0 if e.state == "peek" or e.state == "fire" or e.state == "aim" else 0.7
		draw.draw_colored_polygon(PackedVector2Array([tip, tip - dir * 20.0 + side * 12.0, tip - dir * 20.0 - side * 12.0]), Color(red, hot))
	if p.cover >= 0:
		var text := "EXPOSED"
		if p.crouched:
			text = "IN COVER" if hit == 0 else "FLANKED"
			if p.blind > 0.5 and hit == 0:
				text = "BLIND FIRE"
		elif absf(p.tilt) > 0.5:
			text = "LEANING"
		draw.draw_string(font, centre + Vector2(-150, 74), text, HORIZONTAL_ALIGNMENT_CENTER, 300, 22, red if text == "EXPOSED" or text == "FLANKED" else cyan)
