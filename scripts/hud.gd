extends CanvasLayer
# Crosshair, readouts, title card, and the sandbox panel.
const T := preload("res://scripts/tune.gd")
const Hook := preload("res://scripts/hook.gd")
const UI := preload("res://scripts/ui.gd")
const MENU := "res://scripts/menu.gd"
const PANEL_WIDTH := 814.0
# Under the hull and cable readout.
const PANEL_TOP := 150.0
const CYAN := UI.CYAN
const AMBER := UI.AMBER
const WHITE := UI.WHITE
const GREY := UI.GREY
const SWITCHES := [["still", "Freeze enemies  (H)"], ["slow", "Slow motion  (J)"], ["god", "Cannot die  (K)"], ["endless_ammo", "Endless ammo"], ["drag_throw", "Throw by dragging back (E)"], ["waves_on", "Enemy waves"], ["cord_on", "Power cable"], ["simple", "Graphics level  (L)"]]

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
# The corner readouts, which step back in a fight.
var corner: Control
var fighting := false
# Seconds the health bar stays at the robot, and the slice just lost.
var _hp_show := 0.0
var _hp_was := 100.0
var _hp_ghost := 1.0
var _task := ""
var banner_small := false
var _task_new := 0.0
# Seconds left before the prompts for things on the floor come back after a fight.
var _hands_full := 0.0
var best_hits := 0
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

	corner = Control.new()
	corner.set_anchors_preset(Control.PRESET_FULL_RECT)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.draw.connect(_paint_corners)
	add_child(corner)
	draw = Control.new()
	draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.draw.connect(_paint)
	add_child(draw)
	_build_panel()
	_build_view()
	menu = load(MENU).new()
	menu.game = game
	add_child(menu)
	title = menu.title

func _text(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := UI.label(parent, text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

# Which pages sit under which heading down the side. A new group in tune.gd lands under the last.
const SECTIONS := [
	["PLAY", ["Spawn", "Guns", "Recoil", "Move", "Cable", "Aim + lean", "Cover"]],
	["ELECTRIC CLUB", ["Electric", "Current", "Arcs", "Sparks"]],
	["WORLD", ["Enemies", "Robots", "Materials"]],
	["EFFECTS", ["Explosions", "Blast parts", "Smoke + fire", "Grenades"]],
	["PICTURE", ["Look", "Style"]]]

func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.theme = UI.theme()
	panel.position = Vector2(20, PANEL_TOP)
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	panel.visible = false
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var top := HBoxContainer.new()
	box.add_child(top)
	UI.label(top, "SANDBOX", 30, CYAN, UI.HEAD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shut := _button(top, "CLOSE  (Tab)", func() -> void: game.touch_button("menu"))
	shut.size_flags_horizontal = Control.SIZE_SHRINK_END

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	# The names scroll too, so new pages never push the panel off the screen.
	var rail := ScrollContainer.new()
	rail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	rail.custom_minimum_size.x = 170
	body.add_child(rail)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 2)
	rail.add_child(side)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 660
	body.add_child(scroll)
	var holder := MarginContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_theme_constant_override("margin_right", 12)
	scroll.add_child(holder)

	var names := ["Spawn"]
	for group in T.GROUPS:
		names.append(group[0])
	var pages: Array[Control] = []
	var heads: Array[Button] = []
	heads.resize(names.size())
	var one_lit := ButtonGroup.new()
	var left_over := names.duplicate()
	for s in SECTIONS.size():
		var shown: Array = SECTIONS[s][1].filter(func(n: String) -> bool: return n in names)
		for n: String in shown:
			left_over.erase(n)
		if s == SECTIONS.size() - 1:
			shown += left_over
		UI.label(side, SECTIONS[s][0], 16, GREY, UI.HEAD).custom_minimum_size.y = 26
		for n: String in shown:
			var i: int = names.find(n)
			var head := _button(side, n, func() -> void:
				_show_tab(i, pages, heads)
				scroll.scroll_vertical = 0, true)
			head.button_group = one_lit
			head.alignment = HORIZONTAL_ALIGNMENT_LEFT
			heads[i] = head

	pages.append(_sandbox_page(holder))
	for group in T.GROUPS:
		if group[0] in ["Explosions", "Blast parts", "Smoke + fire", "Grenades"]:
			pages.append(_lab_page(holder, group))
			continue
		pages.append(_slider_page(holder, group[1]))
		if group[0] == "Style":
			pages[-1].add_theme_constant_override("separation", 1)
			_caption(pages[-1], "READY-MADE LOOKS")
			var moods := _grid(pages[-1], 5)
			for name in T.STYLES:
				_button(moods, name, func() -> void:
					T.style_look(name)
					_refresh(name))
		if group[0] == "Electric":
			# Whole looks for the electric club, above its sliders' numbers.
			_caption(pages[-1], "READY-MADE LOOKS")
			var looks := _grid(pages[-1], 3)
			var kinds: Array = preload("res://scripts/volt.gd").PRESETS
			for i in kinds.size():
				_button(looks, kinds[i][0].capitalize(), func() -> void:
					T.volt_look(i)
					_refresh("%s club" % kinds[i][0].capitalize()))
	_show_tab(game.panel_tab, pages, heads)
	_open = func(i: int) -> void:
		_show_tab(i, pages, heads)
		scroll.scroll_vertical = 0

	box.add_child(HSeparator.new())
	var presets := _grid(box, 5)
	_caption(presets, "FEEL")
	for name in T.PRESETS:
		_button(presets, name, func() -> void:
			T.use_preset(name)
			_refresh("%s feel" % name))
	var mine := _grid(box, 7)
	_caption(mine, "MINE")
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

func _caption(parent: Node, text: String) -> void:
	var l := UI.label(parent, text, 17, GREY, UI.HEAD)
	l.custom_minimum_size = Vector2(58, 26)

# Big sliders for the camera, made for a thumb. The robot stays in sight above them.
var view_panel: PanelContainer
func _build_view() -> void:
	view_panel = PanelContainer.new()
	view_panel.visible = false
	view_panel.theme = UI.theme()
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
		slider.add_theme_icon_override("grabber", UI.knob(CYAN, 64))
		slider.add_theme_icon_override("grabber_highlight", UI.knob(Color.WHITE, 64))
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
	b.add_theme_font_override("font", UI.BODY)
	b.add_theme_font_size_override("font_size", 20)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var s: StyleBoxFlat = UI.theme().get_stylebox(state, "Button").duplicate()
		s.border_width_left = 3
		s.content_margin_left = 10.0
		s.content_margin_right = 8.0
		s.content_margin_top = 2.0
		s.content_margin_bottom = 2.0
		b.add_theme_stylebox_override(state, s)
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
	_caption(page, "TEST LAB: GO TO")
	var zones := _grid(page, 3)
	for i in game.Lab.ZONES.size():
		_button(zones, game.Lab.ZONES[i][0], func() -> void: game.lab_go(i))
	_button(page, "Reset the lab (targets, puzzles, cover, loose things)", func() -> void:
		if game.room_name == "lab":
			game.lab_reset()
		else:
			game.lab_go(0))
	_caption(page, "CLICK TO ADD NEARBY, OR PRESS ITS KEY TO PUT IT AT THE CROSSHAIR")
	var spawns := _grid(page, 3)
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
	_caption(page, "COVER  (B PUTS THE LAST ONE AT THE CROSSHAIR)")
	var kinds := _grid(page, 3)
	for kind in game.Cover.KINDS:
		_button(kinds, game.Cover.KINDS[kind].name, func() -> void: game.build_near(kind))
	_caption(page, "SWITCHES")
	var flips := _grid(page, 2)
	for row in SWITCHES:
		switches[row[0]] = _button(flips, row[1], func() -> void: game.toggle(row[0]), true)
	_caption(page, "LEVELS AND CABLE ROOMS  (N FOR THE NEXT)")
	var rooms := _grid(page, 2)
	for name in game.Puzzle.ORDER:
		_button(rooms, game.Puzzle.data(name).name, func() -> void: game.go_to_room(name))
	_button(page, "Set the camera view  (O)", func() -> void: game.set_view())
	_caption(page, "CLEAN UP")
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
	var row := _grid(page, 3)
	_button(row, "Blast", func() -> void: game.lab_blast("blast"))
	_button(row, "Plasma", func() -> void: game.lab_blast("plasma"))
	_button(row, "Robot dies", func() -> void: game.lab_blast("robot"))
	for what in [["lab_repeat", "Repeat"], ["lab_robots", "Robots"], ["slow", "Slow"]]:
		var b := _button(row, what[1], func() -> void: game.toggle(what[0]), true)
		lab_switches.append([what[0], b])
	if group[0] != "Grenades":
		var looks := _grid(page, 3)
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
		label.custom_minimum_size.x = 250
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var slider := HSlider.new()
		slider.min_value = s[3]
		slider.max_value = s[4]
		slider.step = s[5]
		slider.custom_minimum_size = Vector2(170, 30)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.focus_mode = Control.FOCUS_NONE
		slider.scrollable = false
		row.add_child(slider)
		var value := UI.label(row, "", 19, WHITE, UI.MONO, HORIZONTAL_ALIGNMENT_RIGHT)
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
	# A passing notice is a small line; a title or a result gets the full card.
	banner_small = seconds <= 1.7 and not "\n" in text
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
	_watch(delta)
	corner.queue_redraw()
	draw.queue_redraw()

# What the fight is doing, for how loud each readout should be.
func _watch(delta: float) -> void:
	var p: Node = game.player
	best_hits = maxi(best_hits, game.fight.hits)
	if p.gun != 0:
		game.tips.used["swap"] = true
	fighting = false
	for e in game.enemies:
		if not e.dead and e.type != "barrel" and not e.practice() and e.pos2.distance_to(p.pos2) < 13.0:
			fighting = true
			break
	var real := delta / maxf(Engine.time_scale, 0.01)
	# Nothing to pick up or hook while he is swinging or a robot is on him.
	if game.club.striking() or game.club.busy() or game.fight.around(4.0) > 0:
		_hands_full = 1.0
	else:
		_hands_full -= delta
	if not is_equal_approx(p.hp, _hp_was):
		_hp_show = 3.0
		_hp_was = p.hp
	_hp_show -= real
	var now := clampf(p.hp / 100.0, 0.0, 1.0)
	_hp_ghost = maxf(now, _hp_ghost - real * 0.45)
	_task_new -= real
	corner.modulate.a = move_toward(corner.modulate.a, 0.5 if fighting else 1.0, real * 2.5)

func _paint() -> void:
	if title.visible or menu.covering():
		return
	var font: Font = UI.BODY
	var size := draw.size
	# Centred messages keep clear of the panel.
	var left := PANEL_WIDTH + 24.0 if panel.visible else 0.0
	var room := size.x - left
	var p: Node = game.player
	var cyan := CYAN
	var amber := AMBER
	game.fight.paint(draw, font)
	if game.mode == "dead":
		draw.draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0, 0, 0.25))
		var band := Rect2(left, size.y * 0.16, room, 190)
		draw.draw_rect(band, Color(0.04, 0.0, 0.0, 0.72))
		draw.draw_rect(Rect2(band.position, Vector2(room, 3)), UI.RED)
		draw.draw_rect(Rect2(band.position + Vector2(0, band.size.y - 3), Vector2(room, 3)), UI.RED)
		UI.text(draw, band.position + Vector2(0, 104), "SIGNAL LOST", 90, UI.RED, UI.HEAD, room, HORIZONTAL_ALIGNMENT_CENTER)
		UI.text(draw, band.position + Vector2(0, 158), "Pulling you back to base. %s to speed it up." % ("Press A" if game.using_pad else ("Tap" if game.touch.active else "Click")), 30, WHITE, UI.BODY, room, HORIZONTAL_ALIGNMENT_CENTER)
	elif banner_time > 0.0:
		_paint_banner(left, room)

	if game.mode == "play":
		_paint_cover(font, p, cyan)
		_paint_puzzle(UI.HEAD, left, room)
		_paint_damage(font)
		_paint_self(p)
		# Not through the middle of a title card.
		if not panel.visible and (banner_time <= 0.0 or banner_small):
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
		UI.text(draw, at + Vector2(-100, -40), "RELOADING", 19, AMBER, UI.HEAD, 200, HORIZONTAL_ALIGNMENT_CENTER)
	elif game.mode == "play" and p.ammo[p.gun] <= p.mag[p.gun] / 4:
		# Running dry, said where the eyes are.
		var left_in: int = p.ammo[p.gun]
		UI.text(draw, at + Vector2(-100, -34), str(left_in) if left_in > 0 else "EMPTY", 22, UI.RED, UI.MONO, 200, HORIZONTAL_ALIGNMENT_CENTER)
	if kill_mark > 0.0 or hit_mark > 0.0:
		var c := Color(1.0, 0.25, 0.2) if kill_mark > 0.0 else Color.WHITE
		var len_ := 16.0 if kill_mark > 0.0 else 10.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw.draw_line(at + d * 8.0, at + d * (8.0 + len_), c, 4.0)

# Hull and cable top left, the place top right, the gun bottom left.
func _paint_corners() -> void:
	if title.visible or menu.covering():
		return
	var size := corner.size
	var p: Node = game.player
	UI.plate(corner, Rect2(20, 20, 730 if game.cord_on else 400, 92))
	var frac := clampf(p.hp / 100.0, 0.0, 1.0)
	var blood := (CYAN if frac > 0.3 else UI.RED).lerp(Color(0.25, 1.0, 0.55), healed)
	UI.text(corner, Vector2(38, 55), "HULL" + ("  CANNOT DIE" if game.god else ""), 24, CYAN if frac > 0.3 else UI.RED, UI.HEAD)
	UI.text(corner, Vector2(38, 55), "%d" % ceili(p.hp), 28, WHITE, UI.MONO, 360, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.bar(corner, Rect2(36, 64, 364, 22), frac, blood, 10)
	if game.cord_on:
		_paint_cord()

	var place: String = "Wave %d" % game.wave if game.waves_on else str(game.puzzle.info.name)
	var number := ""
	if place.begins_with("Level "):
		number = place.get_slice(": ", 0).to_upper()
		place = place.get_slice(": ", 1)
	var clock: float = game.room_clock
	var tally := "KILLS %d   %d:%02d" % [game.kills, int(clock) / 60, int(clock) % 60]
	if number != "":
		tally = number + "   " + tally
	var wide := maxf(UI.wide_of(tally, 25, UI.MONO), UI.wide_of(place.to_upper(), 28, UI.HEAD)) + 48.0
	wide = maxf(wide, 300.0)
	var x := size.x - wide - 20.0
	UI.plate(corner, Rect2(x, 20, wide, 92), AMBER)
	UI.text(corner, Vector2(x, 55), place.to_upper(), 28, WHITE, UI.HEAD, wide - 20.0, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.text(corner, Vector2(x, 94), tally, 25, WHITE, UI.MONO, wide - 20.0, HORIZONTAL_ALIGNMENT_RIGHT)
	if game.graphics > 0:
		UI.text(corner, Vector2(size.x - 220, 134), "%d FPS" % Engine.get_frames_per_second(), 18, Color(GREY, 0.7), UI.MONO, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	# The sandbox panel and the camera sliders sit over the bottom of the screen.
	if not panel.visible and not view_panel.visible:
		_paint_arms(p)

# Health at the robot itself, while it is changing or nearly gone.
func _paint_self(p: Node) -> void:
	var low: bool = p.hp <= 30.0
	if p.hp <= 0.0 or not (low or _hp_show > 0.0):
		return
	var a := 1.0 if low else clampf(_hp_show * 2.0, 0.0, 1.0)
	if low:
		a = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.01)
	var at: Vector2 = game.camera.unproject_position(p.position) + Vector2(0, 40)
	var r := Rect2(at + Vector2(-66, 0), Vector2(132, 12))
	var frac := clampf(p.hp / 100.0, 0.0, 1.0)
	draw.draw_rect(r, Color(0, 0, 0, 0.7 * a))
	draw.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(128 * _hp_ghost, 8)), Color(1, 1, 1, 0.85 * a))
	draw.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(128 * frac, 8)), Color(UI.RED if low else CYAN, a))
	if low:
		UI.text(draw, at + Vector2(-80, 34), "HULL %d" % ceili(p.hp), 20, Color(UI.RED, a), UI.HEAD, 160, HORIZONTAL_ALIGNMENT_CENTER)

# The key to show for what is in the player's hands.
func _key(keys: String, pad: String) -> String:
	if game.touch.active:
		return ""
	return pad if game.using_pad else keys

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
			_sign(end, 2.0, _what_for(h, got), tone)
		elif h.blocked:
			for k in [1.0, -1.0]:
				var x: Vector2 = (dir + side * k) * 0.35
				draw.draw_line(cam.unproject_position(Vector3(end.x + x.x, 0.1, end.y + x.y)), cam.unproject_position(Vector3(end.x - x.x, 0.1, end.y - x.y)), tone, 7.0, true)
			_sign(end, 1.1, "WALL IN THE WAY", tone)
		elif short_of_it:
			_sign(end, 1.1, "ALL THE CABLE", tone)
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

# What the throw will do, in the same mark as every other prompt.
func _sign(at: Vector2, high: float, text: String, tone: Color) -> void:
	var spot: Vector2 = game.camera.unproject_position(Vector3(at.x, high, at.y))
	var room: Vector2 = draw.get_viewport_rect().size
	spot = Vector2(clampf(spot.x, 180.0, room.x - 180.0), clampf(spot.y, 160.0, room.y - 30.0))
	UI.mark(draw, spot, "", text, tone, 28)

# What winding in will do with it.
func _what_for(h: Node, got: Dictionary) -> String:
	match got.kind:
		"foe":
			if got.e.has_method("topple"):
				return "BREAK ITS ARMOR FIRST" if got.e.get("stage") == 1 else "BRING IT DOWN"
			var heavy: float = h.weight(got.e)
			return "PULL IT IN" if heavy < 3.0 else ("PULL YOU IN" if heavy > 1000.0 else "PULL TOGETHER")
		"block":
			return "DRAG IT"
		"loose":
			return "DROP IT" if h._hung(got) else "YANK IT"
		"pulley":
			return "WIND IT"
	return "PULL YOU IN"

# Ammunition and grenades, bottom left.
func _paint_arms(p: Node) -> void:
	var size := corner.size
	var base := Vector2(38, size.y - 38)
	var most: int = game.nades.most()
	UI.plate(corner, Rect2(20, size.y - 136, 452.0 + most * 34.0, 116), AMBER)
	var name_: String = ["CARBINE", "SCATTERGUN"][p.gun]
	UI.text(corner, base + Vector2(0, -60), name_, 26, AMBER, UI.HEAD)
	var after := UI.wide_of(name_, 26, UI.HEAD) + 18.0
	if p.reload_time > 0.0:
		UI.text(corner, base + Vector2(after, -60), "RELOADING", 24, WHITE, UI.HEAD)
	else:
		# Said until he has changed gun once.
		if not game.tips.used.has("swap"):
			var how := _key("1 / 2 to swap", "Y to swap")
			if how != "":
				UI.text(corner, base + Vector2(after, -60), how, 22, GREY)
	var low: bool = p.ammo[p.gun] <= p.mag[p.gun] / 4
	UI.text(corner, base + Vector2(0, -58), "%d" % p.ammo[p.gun], 38, UI.RED if low else WHITE, UI.MONO, 420, HORIZONTAL_ALIGNMENT_RIGHT)
	var width := minf(10.0 if p.gun == 0 else 34.0, 420.0 / float(p.mag[p.gun]) - 3.0)
	width = maxf(width, 1.5)
	for i in p.mag[p.gun]:
		var c := AMBER if i < p.ammo[p.gun] else Color(0.25, 0.2, 0.12, 0.8)
		corner.draw_rect(Rect2(base.x + i * (width + 3), base.y - 40, width, 30), c)
	# Grenades left, and the next one filling.
	if not game.using_pad and not game.touch.active:
		UI.text(corner, base + Vector2(442, -60), "V", 24, AMBER, UI.HEAD)
	for i in most:
		var c: Vector2 = base + Vector2(452 + i * 34, -25)
		corner.draw_circle(c, 12.0, Color(0, 0, 0, 0.6))
		corner.draw_circle(c, 10.0 * clampf(game.nades.left - i, 0.0, 1.0), AMBER if game.nades.left >= i + 1 else Color(AMBER, 0.35))

# A title card for a new room, a result, or a short notice.
func _paint_banner(left: float, room: float) -> void:
	var a := minf(1.0, banner_time * 2.0)
	var lines := banner.split("\n")
	if banner_small:
		var across := UI.wide_of(banner, 30, UI.HEAD) + 48.0
		var pill := Rect2(left + (room - across) / 2.0, draw.size.y * 0.7, across, 50)
		UI.plate(draw, pill, AMBER, a)
		UI.text(draw, pill.position + Vector2(0, 35), banner, 30, Color(AMBER, a), UI.HEAD, across, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var wide := UI.wide_of(lines[0], 56, UI.HEAD)
	for i in range(1, lines.size()):
		wide = maxf(wide, UI.wide_of(lines[i], 30))
	wide = minf(wide + 120.0, room - 40.0)
	var high := 104.0 + (lines.size() - 1) * 44.0 + (8.0 if lines.size() > 1 else 0.0)
	# A thumb's buttons fill the right side, so the card sits under them there.
	var r := Rect2(left + (room - wide) / 2.0, draw.size.y * (0.735 if game.touch.active else 0.655), wide, high)
	draw.draw_rect(r, Color(UI.PANEL, 0.8 * a))
	draw.draw_rect(Rect2(r.position, Vector2(wide, 3)), Color(AMBER, a))
	draw.draw_rect(Rect2(r.position + Vector2(0, high - 3), Vector2(wide, 3)), Color(AMBER, a))
	UI.text(draw, r.position + Vector2(0, 72), lines[0], 56, Color(AMBER, a), UI.HEAD, wide, HORIZONTAL_ALIGNMENT_CENTER)
	for i in range(1, lines.size()):
		UI.text(draw, r.position + Vector2(0, 86 + i * 44), lines[i], 30, Color(WHITE, a), UI.BODY, wide, HORIZONTAL_ALIGNMENT_CENTER)

# How much cord is left, and how many corners it is caught on.
func _paint_cord() -> void:
	var left: float = game.cord.left()
	var full: float = game.cord.longest()
	var caught: int = game.cord.corners.size()
	var tone := CYAN if left > 6.0 else (AMBER if left > 2.0 else UI.RED)
	var text := "CABLE"
	var count := "%d m" % floori(left) if left > 0.3 else "TIGHT"
	if game.cord.braced:
		text = "CABLE LOCKED"
		tone = Color(0.55, 0.85, 1.0)
	elif game.player.reeling:
		text = "DRAGGING" if game.puzzle.towing > 0.0 else "REELING IN"
	elif caught > 0:
		text = "CAUGHT ON %d" % caught
	UI.text(corner, Vector2(430, 55), text, 24, tone, UI.HEAD)
	UI.text(corner, Vector2(430, 55), count, 28, WHITE, UI.MONO, 302, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.bar(corner, Rect2(430, 64, 304, 22), left / full, tone)

var _aside := 0.0
# The task at hand, in a plate under the readouts. Keys written in brackets go on their own line.
func _paint_task(goal: String, count: String, left: float, room: float) -> void:
	if goal != _task:
		_task = goal
		_task_new = 6.0
	# New words are read in full; after that they fade while there is someone to fight.
	var a := 0.45 if fighting and _task_new <= 0.0 else 1.0
	var keys := PackedStringArray()
	var words := goal
	# A bare key like (E) stays in the sentence; a longer note in brackets goes underneath.
	var at := words.find("(")
	while at >= 0 and words.find(")", at) > 0:
		var to := words.find(")", at)
		if to - at > 3:
			keys.append(words.substr(at + 1, to - at - 1))
			words = words.substr(0, at).strip_edges() + " " + words.substr(to + 1).strip_edges()
			at = words.find("(", at)
		else:
			at = words.find("(", to)
	words = words.replace("   ", " ").strip_edges()
	if count != "":
		words += "   " + count
	var hint := "   ".join(keys)
	var most := minf(940.0, room - 80.0)
	# Two lines of about the same length read better than a long one and a stray word.
	var line := UI.BODY.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	if line > most and line < most * 1.7:
		most = line * 0.6
	var body := UI.BODY.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, most, 30)
	var under := Vector2.ZERO
	if hint != "":
		under = UI.BODY.get_multiline_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, most, 26)
	var wide := maxf(body.x, under.x) + 56.0
	var r := Rect2(left + (room - wide) / 2.0, 128.0, wide, body.y + under.y + 20.0)
	# Aiming down the screen brings him up under it: it steps to the side he is not on.
	var me: Vector2 = game.camera.unproject_position(game.player.position + Vector3.UP * 1.0)
	var aside := 0.0
	if game.mode == "play" and r.grow_individual(70, 90, 70, 75).has_point(me):
		aside = me.x + 95.0 - r.position.x if me.x < r.get_center().x + _aside * 0.2 else me.x - 95.0 - r.end.x
		aside = clampf(aside, left + 30.0 - r.position.x, left + room - 30.0 - r.end.x)
	_aside = lerpf(_aside, aside, minf(1.0, get_process_delta_time() * 7.0))
	r.position.x += _aside
	UI.plate(draw, r, CYAN, a)
	var x := left + (room - most) / 2.0 + _aside
	var y := r.position.y + 10.0 + UI.BODY.get_ascent(30)
	draw.draw_multiline_string(UI.BODY, Vector2(x, y), words, HORIZONTAL_ALIGNMENT_CENTER, most, 30, -1, Color(WHITE, a))
	if hint != "":
		y = r.position.y + 10.0 + body.y + UI.BODY.get_ascent(26)
		draw.draw_multiline_string(UI.BODY, Vector2(x, y), hint, HORIZONTAL_ALIGNMENT_CENTER, most, 26, -1, Color(AMBER, a))

# The levels are written for a keyboard. Said for what is in the player's hands.
const FOR_TOUCH := [["Hold E", "Hold THROW"], ["hold E", "hold THROW"], ["press E", "tap THROW"], ["(Q)", "(REEL IN)"], ["(G)", "(POWER)"], ["point, let go", "pull back, let go"], ["(E", "(THROW"],
	["click the left button, or hold it, drag and let go for a heavy blow", "tap CLUB"], ["(hold Z)", "(LOCK)"], ["(WASD)", "(left thumb)"], ["hold the right button, R reloads", "push the right thumb out"], ["Cover is C", "Cover is COVER"]]
const FOR_PAD := [["hold E, point, let go", "hold LB, aim, let go"], ["Hold E, point, let go", "Hold LB, aim, let go"], ["Hold E", "Hold LB"], ["hold E", "hold LB"], ["press E", "press LB"], ["(E", "(LB"], ["(Q)", "(D-pad down)"], ["(G)", "(D-pad up)"],
	["click the left button, or hold it, drag and let go for a heavy blow", "RB, or hold it and push the right stick for a heavy blow"], ["(hold Z)", "(D-pad left)"], ["(WASD)", "(left stick)"], ["hold the right button, R reloads", "LT aims, RT fires, X reloads"], ["Cover is C", "Cover is the right stick, pressed"]]

func device_words(text: String) -> String:
	var table: Array = FOR_TOUCH if game.touch.active else (FOR_PAD if game.using_pad else [])
	for swap in table:
		text = text.replace(swap[0], swap[1])
	return text

# What to do in a cable room, and prompts beside things you can use.
func _paint_puzzle(font: Font, left: float, room: float) -> void:
	var z: Node = game.puzzle
	var goal: String = z.info.goal
	if z.stage >= 0:
		goal = z.shown().say
	goal = device_words(goal)
	if goal != "":
		var count := ""
		if z.total() > 0 and (z.stage < 0 or z.steps()[z.stage].has("live")):
			count = "%d / %d" % [z.live(), z.total()]
		if z.pad.live and z.total() > 0 and z.pulleys.is_empty() and z.stage < 0:
			goal = "The lift has power. Stand on it to go on"
		_paint_task(goal, count, left, room)
	_paint_goal(font, z.goal_at())
	if _hands_full > 0.0:
		return
	if z.near_socket.size() and (game.cord_on or z.near_socket.get("use", "") == "station"):
		_label(z.near_socket.p, 1.2, _key("E", "LB"), str(z.near_socket.get("label", "PLUG IN")), CYAN)
	if z.pad.size() and z.pad.p.distance_to(game.player.pos2) < 5.0:
		_label(z.pad.p, 1.0, "", ("CABLE ROOMS" if z.which == "arena" else "LIFT") if z.pad.live else "LIFT   NO POWER", CYAN if z.pad.live else AMBER)
	for r in z.rings:
		if r.p.distance_to(game.player.pos2) < game.hook.reach_now() and game.hook.state in ["off", "ready"]:
			_label(r.p, 2.3, _key("E", "LB"), "HOOK", CYAN)
	for q in z.pulleys:
		if q.p.distance_to(game.player.pos2) < game.hook.reach_now() and game.hook.state in ["off", "ready"] and not (q.live and q.kind == "bridge"):
			# Levers and cranks carry their own names.
			if not q.kind in ["lever", "crank"]:
				_label(q.p, 3.5, _key("E", "LB"), "PULLEY", CYAN)
	for b in z.blocks:
		if not b.held and b.p.distance_to(game.player.pos2) < 4.5 and z._corners_on(b).size():
			_label(b.p, 1.8, _key("Q", "D-DOWN"), "REEL IN TO DRAG" if game.touch.active else "HOLD TO DRAG", AMBER)

# A marker on the place to go, or at the edge of the picture when it is out of sight.
func _paint_goal(font: Font, at: Vector2) -> void:
	if at == Vector2.INF or at.distance_to(game.player.pos2) < 1.6:
		return
	var spot: Vector2 = game.camera.unproject_position(Vector3(at.x, 0.1, at.y))
	var edge := Rect2(Vector2(90, 262), draw.size - Vector2(180, 382))  # clear of the hint at the top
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

func _label(at: Vector2, high: float, key: String, words: String, color: Color) -> void:
	var spot: Vector2 = game.camera.unproject_position(Vector3(at.x, high, at.y))
	# Never up among the readouts: a thing that far off has no prompt yet.
	if Rect2(Vector2(20, 180), draw.size - Vector2(40, 200)).has_point(spot):
		UI.mark(draw, spot, key, words, color, 22)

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
	if not p.offer.is_empty() and _hands_full <= 0.0:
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
		# The key is named until he has used it; after that the bracket on the floor is enough.
		if not game.tips.used.has("cover"):
			UI.mark(draw, label + Vector2(0, 46), _key("C", "RS"), "COVER" if game.touch.active else "", tone, 18)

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
		UI.text(draw, centre + Vector2(-150, 104), text, 22, red if text == "EXPOSED" or text == "FLANKED" else cyan, UI.HEAD, 300, HORIZONTAL_ALIGNMENT_CENTER)
