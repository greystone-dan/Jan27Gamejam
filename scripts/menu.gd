extends Control
# The start screen, level picker, pause menu, settings and controls page.
# Everything works with the mouse, the arrows and Enter, a gamepad or a finger.
const T := preload("res://scripts/tune.gd")
const UI := preload("res://scripts/ui.gd")
const Levels := preload("res://scripts/levels.gd")
const Records := preload("res://scripts/records.gd")
const GRAPHICS := ["Full", "Simple", "Bare"]
const DONE := Color(0.45, 1.0, 0.65)

# One line under each level's name on the picker.
const ABOUT := {
	"wake": "Walk, shoot, club and throw the cable.",
	"drop": "The floor is gone. Swing across, then plug in.",
	"dark": "No power. Tie off at the cleats to bring it back.",
	"hold": "Plug in, charge the lift and hold them off.",
	"shift": "Cranks, a live fence and a lift button.",
	"crossing": "A bridge, a lever and a powered ferry.",
	"round": "One door, thirty metres of cable away.",
	"factory": "A whole factory. Wake three breakers, then leave."}

# The controls, a card at a time: what it does, keyboard and mouse, gamepad.
const GROUPS := [
	["MOVE", [
		["Walk", "W A S D", "Left stick"],
		["Jump", "Space", "A"],
		["Dash", "Shift", "B"],
		["Take cover", "C", "Press right stick"],
		["Lean", "Alt + A / D", ""],
		["Set the camera", "O", ""]]],
	["CLUB", [
		["Light string", "Left click", "RB"],
		["Heavy blow", "Hold, drag, let go", "Hold RB + right stick"],
		["Thrust", "Hold still, let go", "Hold RB, let go"],
		["Finish a stunned robot", "Click beside it", "RB"],
		["Block and parry", "F", "LT + RB"],
		["Bash", "Hold F, click", ""],
		["Overload (white bar full)", "Hold F, hold click", ""],
		["Lock on (wheel swaps)", "X", "Press left stick"]]],
	["SHOOT", [
		["Aim and fire", "Hold right button", "LT aims, RT fires"],
		["Reload", "R", "X"],
		["Change gun", "1 / 2 / wheel", "Y"],
		["Grenade", "Tap V", "D-pad right"],
		["Plasma grenade", "Hold V, let go", "Hold D-pad right"]]],
	["CABLE", [
		["Throw the loop", "Hold E, point, let go", "Hold LB, aim, let go"],
		["Wind in what it caught", "Hold E again", "Hold LB again"],
		["Let go of it", "Tap E", "Tap LB"],
		["Pull down a hung block", "Loop it, hold E", "Loop it, hold LB"],
		["Work a lever, crank or cleat", "E beside it", "LB beside it"],
		["Reel yourself home", "Hold Q", "D-pad down"],
		["Lock it tight to trip robots", "Hold Z", "D-pad left"],
		["Send power down it", "G", "D-pad up"]]]]

# Shown on the start screen. The rest is taught as you play.
const FIRST := [
	["W A S D", "Move"],
	["Right button", "Hold to aim and shoot"],
	["Left button", "Club. Drag for a heavy blow"],
	["E", "Throw the cable"],
	["F", "Block"],
	["Space", "Jump"],
	["Shift", "Dash"]]

const TOUCH_HELP := "Left thumb moves. Right thumb aims; push past the orange ring to fire.\nTHROW: hold, pull back and let go. Hold it again to wind in, tap to let go.\nCLUB: tap for slashes, hold for a heavy blow.\nREEL IN pulls you home. LOCK holds the cable tight."

var game: Node
var title: Control
var pause: Control
var page: Control
var levels: Control
var options: Control
var result: Control
var _result_box: VBoxContainer
var _first: Button
var _start: Button
var _from: Control = null
var _was: Control = null
var _pad_page := false
var _keys_tab: Button
var _pad_tab: Button
var _cards: GridContainer
var _where: Label
var _also: Label
var _goal: Label
var _names: Array[Callable] = []
# No ticking while the menus build themselves.
var _settled := false

func _ready() -> void:
	theme = UI.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_title()
	_build_levels()
	_build_options()
	_build_pause()
	_build_page()
	result = _screen(0.78)
	_result_box = _middle(result, 20)
	_light_start.call_deferred()

func _light_start() -> void:
	if _start.is_visible_in_tree():
		_start.grab_focus()
	_settled = true

# A page arrives over a few frames rather than in one jump.
func _arrive(sheet: Control) -> void:
	sheet.modulate.a = 0.0
	sheet.create_tween().set_ignore_time_scale(true).tween_property(sheet, "modulate:a", 1.0, 0.12)

# ---------------- pieces ----------------

func _screen(shade: float) -> Control:
	var s := ColorRect.new()
	s.color = Color(0.005, 0.018, 0.024, shade)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.visible = false
	add_child(s)
	return s

func _column(parent: Node, gap: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)
	return v

func _row(parent: Node, gap: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	return h

# A column in the middle of the screen.
func _middle(screen: Control, gap: int) -> VBoxContainer:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(c)
	return _column(c, gap)

func _button(parent: Node, text: String, action: Callable, wide := 460.0, high := 62.0, size := 28) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(wide, high)
	b.add_theme_font_size_override("font_size", size)
	# The mouse and the keys share one highlight.
	b.focus_entered.connect(func() -> void:
		if _settled:
			game.sfx.play("click", -20.0, 1.7, 0.0, 60))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			b.grab_focus())
	b.pressed.connect(func() -> void:
		game.sfx.play("click", -10.0, 1.1, 0.0, 60)
		action.call())
	parent.add_child(b)
	return b

func _heading(parent: Node, text: String, size := 54) -> void:
	UI.label(parent, text, size, UI.CYAN, UI.HEAD)
	var line := ColorRect.new()
	line.color = UI.AMBER
	line.custom_minimum_size = Vector2(72, 4)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(line)

func _gap(parent: Node, high: float) -> void:
	var g := Control.new()
	g.custom_minimum_size.y = high
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(g)

# ---------------- start screen ----------------

func _build_title() -> void:
	title = Control.new()
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	# Dark on the left for the words, clear on the right for the room.
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.34, 0.72, 1.0])
	fade.colors = PackedColorArray([Color(0.004, 0.014, 0.02, 0.97), Color(0.004, 0.014, 0.02, 0.9), Color(0.004, 0.014, 0.02, 0.25), Color(0.004, 0.014, 0.02, 0.35)])
	var ramp := GradientTexture2D.new()
	ramp.gradient = fade
	ramp.width = 256
	ramp.height = 4
	var shade := TextureRect.new()
	shade.texture = ramp
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(shade)

	var box := _column(title, 10)
	box.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	box.offset_left = 120.0
	box.offset_right = 720.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var big := UI.label(box, "REMOTE\nOPERATOR LINK", 76, UI.WHITE, UI.HEAD)
	big.add_theme_constant_override("line_spacing", -12)
	var line := ColorRect.new()
	line.color = UI.AMBER
	line.custom_minimum_size = Vector2(120, 6)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(line)
	UI.label(box, "An old analog robot, wired to the wall by one long cable.", 26, UI.GREY)
	_gap(box, 26)
	var on := Records.carry_on()
	var first: String = on if on != "" else Levels.ORDER[0]
	_start = _button(box, "CONTINUE" if on != "" else "START", func() -> void: game.start_at(first), 460, 78, 40)
	_start.add_theme_color_override("font_color", UI.AMBER)
	if on != "":
		# Which level that is, at the far end of the button.
		var which := UI.label(_start, "%d  %s" % [Levels.ORDER.find(on) + 1, _short(on).to_upper()], 22, UI.GREY, UI.HEAD, HORIZONTAL_ALIGNMENT_RIGHT)
		which.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		which.offset_left = 250.0
		which.offset_right = -18.0
		which.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		which.clip_text = true
		which.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_button(box, "START FROM THE BEGINNING", func() -> void: game.start_at(Levels.ORDER[0]))
	_button(box, "CHOOSE A LEVEL", func() -> void: show_sheet(levels, title))
	_button(box, "SANDBOX", func() -> void: game.start_at("lab"))
	if game.can_simulate():
		_button(box, "EXPLOSION LAB", func() -> void: game.start_lab())
	_button(box, "CONTROLS", func() -> void: show_page(title))
	_button(box, "SETTINGS", func() -> void: show_sheet(options, title))
	if not OS.has_feature("web") and not DisplayServer.is_touchscreen_available():
		_button(box, "QUIT", func() -> void: get_tree().quit())

	# The few keys worth knowing before the first step.
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_left = -80.0
	card.offset_right = -80.0
	card.offset_top = -80.0
	card.offset_bottom = -80.0
	title.add_child(card)
	var list := _column(card, 10)
	if DisplayServer.is_touchscreen_available():
		UI.label(list, "TOUCH", 28, UI.CYAN, UI.HEAD)
		var help := UI.label(list, TOUCH_HELP, 26, UI.WHITE)
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		help.custom_minimum_size.x = 520
		return
	UI.label(list, "FIRST THINGS", 28, UI.CYAN, UI.HEAD)
	for row in FIRST:
		var h := _row(list, 16)
		var slot := _row(h, 0)
		slot.custom_minimum_size.x = 190
		slot.alignment = BoxContainer.ALIGNMENT_END
		UI.cap(slot, row[0])
		UI.label(h, row[1], 24, UI.WHITE)
	UI.label(list, "Gamepads work too. Esc pauses.", 20, UI.GREY)

# ---------------- level picker ----------------

func _build_levels() -> void:
	levels = _screen(0.9)
	var box := _middle(levels, 18)
	_heading(box, "CHOOSE A LEVEL")
	# Scrolls once there are more levels than fit.
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(1630, mini(3, ceili(Levels.ORDER.size() / 4.0)) * 228 - 12)
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	scroll.add_child(grid)
	for i in Levels.ORDER.size():
		var id: String = Levels.ORDER[i]
		var name_: String = Levels.ROOMS[id].name
		var card := _button(grid, "", func() -> void: game.start_at(id), 390, 210)
		var inside := _column(card, 4)
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inside.offset_left = 22.0
		inside.offset_right = -18.0
		inside.offset_top = 16.0
		UI.label(inside, "%02d" % (i + 1), 46, UI.AMBER, UI.MONO)
		UI.label(inside, name_.get_slice(": ", 1).to_upper(), 29, UI.WHITE, UI.HEAD).clip_text = true
		var about := UI.label(inside, ABOUT.get(id, ""), 24, UI.GREY)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var quick := Records.best(id)
		if quick >= 0.0:
			card.add_theme_stylebox_override("normal", UI.face(Color(0.07, 0.15, 0.12, 0.9), Color(DONE, 0.75)))
			var done := UI.label(card, "DONE  " + Records.clock(quick), 24, DONE, UI.MONO, HORIZONTAL_ALIGNMENT_RIGHT)
			done.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			done.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			done.offset_left = -200.0
			done.offset_right = -18.0
			done.offset_top = 22.0
			done.offset_bottom = 54.0
			done.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for c in [inside] + inside.get_children():
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gap(box, 8)
	_button(box, "BACK", close_page, 240).size_flags_horizontal = Control.SIZE_SHRINK_CENTER

# ---------------- after a level ----------------

func show_result(tally: Dictionary) -> void:
	for c in _result_box.get_children():
		_result_box.remove_child(c)
		c.queue_free()
	var last: bool = tally.next == ""
	var head := _column(_result_box, 0)
	UI.label(head, "THAT IS THE DEMO" if last else "LEVEL CLEARED", 82, UI.AMBER, UI.HEAD, HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(head, str(tally.name).get_slice(": ", 1) if ": " in str(tally.name) else str(tally.name), 34, UI.WHITE, UI.HEAD, HORIZONTAL_ALIGNMENT_CENTER)
	var row := _row(_result_box, 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var beat: bool = tally.was >= 0.0 and tally.time < tally.was
	for stat in [["TIME", tally.time, UI.AMBER if beat else UI.CYAN], ["KILLS", tally.kills, UI.CYAN],
			["BEST HIT RUN", tally.run, UI.CYAN], ["PULLED BACK", tally.pulled, UI.CYAN if tally.pulled == 0 else UI.RED]]:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(250, 170)
		row.add_child(card)
		var inside := _column(card, 2)
		inside.alignment = BoxContainer.ALIGNMENT_CENTER
		var number := UI.label(inside, "", 76, stat[2], UI.MONO, HORIZONTAL_ALIGNMENT_CENTER)
		var clock: bool = stat[0] == "TIME"
		var write := func(x: float) -> void:
			number.text = Records.clock(x) if clock else str(roundi(x))
		write.call(0.0)
		number.create_tween().set_ignore_time_scale(true).tween_method(write, 0.0, float(stat[1]), 0.7).set_delay(0.15)
		UI.label(inside, stat[0], 24, UI.GREY, UI.HEAD, HORIZONTAL_ALIGNMENT_CENTER)
	var notes := PackedStringArray()
	if beat:
		notes.append("New best time, %s faster" % Records.clock(tally.was - tally.time))
	elif tally.was >= 0.0:
		notes.append("Your best is %s" % Records.clock(tally.was))
	if tally.pulled == 0:
		notes.append("Never pulled back")
	if tally.cable > 0:
		notes.append("+%d m of cable on your winch" % tally.cable)
	if not notes.is_empty():
		UI.label(_result_box, "     ".join(notes), 28, UI.WHITE, UI.BODY, HORIZONTAL_ALIGNMENT_CENTER)
	var foot := _column(_result_box, 10)
	var first: Button
	if last:
		first = _button(foot, "BACK TO THE START SCREEN", func() -> void: game.to_title(), 620, 74, 32)
		_button(foot, "PLAY IN THE SANDBOX", func() -> void: game.end_result(), 620)
	else:
		var id: String = tally.next
		first = _button(foot, "NEXT:  " + str(Levels.ROOMS[id].name).get_slice(": ", 1).to_upper() if id in Levels.ORDER else "GO ON", func() -> void: game.end_result(), 620, 74, 32)
		var about := UI.label(foot, ABOUT.get(id, ""), 24, UI.GREY, UI.BODY, HORIZONTAL_ALIGNMENT_CENTER)
		about.custom_minimum_size.x = 620
		var under := _row(foot, 10)
		var played: String = tally.id
		_button(under, "PLAY IT AGAIN", func() -> void: game.start_at(played), 305, 56, 24)
		_button(under, "START SCREEN", func() -> void: game.to_title(), 305, 56, 24)
	foot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	result.visible = true
	_arrive(result)
	# Buttons wake a moment later, so a finger still on Space or the mouse does not skip this.
	var buttons := result.find_children("*", "Button", true, false)
	for b: Button in buttons:
		b.disabled = true
	get_tree().create_timer(0.9, true, false, true).timeout.connect(func() -> void:
		if is_instance_valid(first) and result.visible:
			for b in buttons:
				if is_instance_valid(b):
					b.disabled = false
			first.grab_focus())

# ---------------- settings ----------------

func _settings(box: Node) -> void:
	_cycle(box, "Graphics", func() -> String: return GRAPHICS[game.graphics], func() -> void: game.toggle("simple"))
	_cycle(box, "Tape look", func() -> String: return game.vhs.title(), func() -> void: game.next_tape())
	_cycle(box, "Full screen", func() -> String: return "On" if is_full() else "Off", flip_screen)
	_slider(box, "Volume", "volume")
	_slider(box, "Music", "music")
	_slider(box, "Shake", "shake", 2.0)

# A setting that steps round its choices each time it is pressed.
func _cycle(box: Node, name_: String, value: Callable, step: Callable) -> void:
	var now: Label
	var b := _button(box, name_, func() -> void:
		step.call()
		_rename(), 560, 60, 26)
	now = UI.label(b, "", 26, UI.AMBER, UI.HEAD, HORIZONTAL_ALIGNMENT_RIGHT)
	now.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	now.offset_right = -18.0
	now.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_names.append(func() -> void: now.text = str(value.call()).to_upper())

func _slider(box: Node, name_: String, what: String, most := 1.0) -> void:
	var row := _row(box, 16)
	row.custom_minimum_size = Vector2(560, 54)
	var label := UI.label(row, name_, 26, UI.WHITE, UI.HEAD)
	label.custom_minimum_size.x = 150
	var s := HSlider.new()
	s.max_value = most
	s.step = 0.05
	s.value = float(T.v[what])
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size.y = 40
	s.scrollable = false
	row.add_child(s)
	var read := UI.label(row, "", 24, UI.AMBER, UI.MONO, HORIZONTAL_ALIGNMENT_RIGHT)
	read.custom_minimum_size.x = 70
	s.value_changed.connect(func(to: float) -> void:
		T.v[what] = to
		T.save()
		read.text = "%d%%" % roundi(to * 100.0)
		if what == "volume":
			game.sfx.play("click", 0.0, 1.0, 0.0, 60))
	_names.append(func() -> void:
		s.set_value_no_signal(float(T.v[what]))
		read.text = "%d%%" % roundi(s.value * 100.0))

func _build_options() -> void:
	options = _screen(0.9)
	var box := _middle(options, 10)
	_heading(box, "SETTINGS")
	_gap(box, 10)
	_settings(box)
	_gap(box, 14)
	_button(box, "BACK", close_page, 240).size_flags_horizontal = Control.SIZE_SHRINK_CENTER

# ---------------- pause ----------------

func _build_pause() -> void:
	pause = _screen(0.82)
	var box := _middle(pause, 22)
	var head := _column(box, 2)
	UI.label(head, "PAUSED", 66, UI.CYAN, UI.HEAD)
	_where = UI.label(head, "", 28, UI.AMBER, UI.HEAD)
	_goal = UI.label(head, "", 24, UI.GREY)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.custom_minimum_size.x = 1100
	var halves := _row(box, 44)
	var left := _column(halves, 10)
	_first = _button(left, "RESUME", func() -> void: game.set_paused(false), 460, 74, 34)
	_button(left, "RESTART THIS LEVEL", func() -> void: game.restart_level())
	_button(left, "CONTROLS", func() -> void: show_page(pause))
	_button(left, "SANDBOX PANEL", func() -> void: game.touch_button("menu"))
	_button(left, "SET THE CAMERA", func() -> void: game.set_view())
	_button(left, "BACK TO THE START SCREEN", func() -> void: game.to_title())
	var right := _column(halves, 10)
	_settings(right)

# ---------------- controls ----------------

func _build_page() -> void:
	page = _screen(0.94)
	var box := _middle(page, 14)
	var top := _row(box, 14)
	var head := _column(top, 4)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading(head, "CONTROLS", 50)
	var pick := ButtonGroup.new()
	_keys_tab = _button(top, "KEYS AND MOUSE", func() -> void: _fill(false), 300, 56, 24)
	_pad_tab = _button(top, "GAMEPAD", func() -> void: _fill(true), 220, 56, 24)
	for b in [_keys_tab, _pad_tab]:
		b.toggle_mode = true
		b.button_group = pick
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cards = GridContainer.new()
	_cards.columns = 2
	_cards.add_theme_constant_override("h_separation", 20)
	_cards.add_theme_constant_override("v_separation", 16)
	box.add_child(_cards)
	_also = UI.label(box, "Also: L graphics, P tape look, Y throw feel, N next room, Tab sandbox panel, Esc pause.", 22, UI.GREY)
	_keys_only()
	_button(box, "BACK", close_page, 240, 56).size_flags_horizontal = Control.SIZE_SHRINK_CENTER

func _fill(pad: bool) -> void:
	_pad_page = pad
	if _also:
		_keys_only()
	_keys_tab.set_pressed_no_signal(not pad)
	_pad_tab.set_pressed_no_signal(pad)
	for c in _cards.get_children():
		c.queue_free()
	for group in GROUPS:
		var card := PanelContainer.new()
		card.custom_minimum_size.x = 830
		_cards.add_child(card)
		var list := _column(card, 9)
		UI.label(list, group[0], 32, UI.CYAN, UI.HEAD)
		for row in group[1]:
			var key: String = row[2 if pad else 1]
			if key == "":
				continue
			var h := _row(list, 12)
			UI.label(h, row[0], 27, UI.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UI.cap(h, key, 24)

# The line of extra keys means nothing on a gamepad.
func _keys_only() -> void:
	_also.modulate.a = 0.0 if _pad_page else 1.0

# ---------------- showing and hiding ----------------

func _rename() -> void:
	for f in _names:
		f.call()

# True while a menu or page covers the game's readouts.
func covering() -> bool:
	return pause.visible or page.visible or levels.visible or options.visible or result.visible

# True while a page with a BACK button is up.
func sheet_up() -> bool:
	return page.visible or levels.visible or options.visible

func _short(id: String) -> String:
	return str(Levels.ROOMS[id].name).get_slice(": ", 1)

func open(on: bool) -> void:
	pause.visible = on
	result.visible = false
	page.visible = false
	options.visible = false
	levels.visible = false
	if on:
		_arrive(pause)
		_rename()
		var z: Node = game.puzzle
		_where.text = ("SANDBOX" if z.which in ["arena", "lab"] else str(z.info.name)).to_upper()
		var quick := Records.best(z.which)
		if quick >= 0.0:
			_where.text += "     BEST " + Records.clock(quick)
		var goal: String = z.shown().say if z.stage >= 0 else z.info.goal
		_goal.text = game.hud.device_words(goal).replace("   ", "  ")
		_goal.visible = goal != ""
		_first.grab_focus()

func show_page(from: Control) -> void:
	_fill(game.using_pad)
	show_sheet(page, from)
	(_pad_tab if _pad_page else _keys_tab).grab_focus()

func show_sheet(sheet: Control, from: Control) -> void:
	_was = get_viewport().gui_get_focus_owner()
	_from = from
	from.visible = false
	sheet.visible = true
	_arrive(sheet)
	_rename()
	var first := sheet.find_next_valid_focus()
	if first:
		first.grab_focus()

func close_page() -> void:
	page.visible = false
	levels.visible = false
	options.visible = false
	if _from:
		_from.visible = true
	if is_instance_valid(_was) and _was.is_visible_in_tree():
		_was.grab_focus()
	elif _from == pause:
		_first.grab_focus()
	else:
		_start.grab_focus()

# A gamepad's A presses whatever is lit.
func press_lit() -> void:
	var b := get_viewport().gui_get_focus_owner() as Button
	if b and not b.disabled:
		if b.toggle_mode:
			b.button_pressed = true
		b.pressed.emit()

static func is_full() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

static func flip_screen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_full() else DisplayServer.WINDOW_MODE_FULLSCREEN)
