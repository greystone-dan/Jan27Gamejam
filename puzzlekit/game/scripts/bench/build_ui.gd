extends CanvasLayer
# The build palette down the left.
const P := preload("res://scripts/bench/pieces.gd")
const WIDTH := 520.0

var game: Node
var panel: PanelContainer
var play_button: Button
var keys: Label
var help: Label
var note: Label
var cable_text: Label
var paste: TextEdit
var paste_box: Control
var tools := {}
var colours: Array[Button] = []
var _note_left := 0.0

func _ready() -> void:
	layer = 5
	panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.06, 0.94)
	style.set_content_margin_all(14)
	style.border_color = Color(0.25, 0.8, 0.75)
	style.border_width_right = 2
	panel.add_theme_stylebox_override("panel", style)
	panel.size = Vector2(WIDTH, 1080)
	panel.anchor_bottom = 1.0
	add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	scroll.add_child(box)
	_button(box, "PLAY IT   (B)", func() -> void: game.swap_mode(), 30)
	for g in P.GROUPS.size():
		_label(box, P.GROUPS[g], 19, Color(0.45, 1.0, 0.92))
		var grid := _grid(box, 3)
		for kind: String in P.KINDS:
			if P.KINDS[kind][0] == g:
				tools[kind] = _button(grid, P.KINDS[kind][1], func() -> void: _pick(kind), 17)
	var row := _grid(box, 2)
	tools["erase"] = _button(row, "Erase  (X or right click)", func() -> void: _pick("erase"), 17)
	_button(row, "Turn  (R)", func() -> void:
		game.turn = (game.turn + 1) % 4
		refresh(), 17)
	_label(box, "Colour (keys 1-9, 0): same colour = wired together", 17, Color.WHITE)
	var swatches := _grid(box, 5)
	for i in P.COLOURS.size():
		var b := _button(swatches, str(i + 1), func() -> void:
			game.colour = i + 1
			refresh(), 22)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, P.COLOURS[i])
		colours.append(b)
	help = _label(box, "", 19, Color(1.0, 0.85, 0.5))
	help.custom_minimum_size = Vector2(0, 52)
	note = _label(box, "", 17, Color(1.0, 0.5, 0.4))

	var cable := _grid(box, 3)
	_button(cable, "Cable -4 m", func() -> void: game.cable_by(-4.0), 17)
	cable_text = _label(cable, "", 20, Color.WHITE)
	_button(cable, "Cable +4 m", func() -> void: game.cable_by(4.0), 17)

	_label(box, "Start from", 19, Color(0.45, 1.0, 0.92))
	var ready_made := _grid(box, 3)
	for of: Dictionary in P.examples():
		_button(ready_made, of.name, func() -> void: game.load_layout(of), 17)
	_label(box, "Yours (kept in this browser)", 19, Color(0.45, 1.0, 0.92))
	var slots := _grid(box, 6)
	for i in [1, 2, 3]:
		_button(slots, "Save %d" % i, func() -> void: game.save_slot(i), 17)
	for i in [1, 2, 3]:
		_button(slots, "Load %d" % i, func() -> void: game.load_slot(i), 17)
	var share := _grid(box, 2)
	_button(share, "Copy as text", func() -> void:
		DisplayServer.clipboard_set(JSON.stringify(game.layout))
		paste.text = JSON.stringify(game.layout)
		paste_box.visible = true
		tell("Copied. Paste it in chat to share it"), 17)
	_button(share, "Load from text", func() -> void:
		paste_box.visible = not paste_box.visible
		paste.text = "", 17)
	paste_box = VBoxContainer.new()
	paste_box.visible = false
	box.add_child(paste_box)
	paste = TextEdit.new()
	paste.custom_minimum_size = Vector2(0, 120)
	paste.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	paste_box.add_child(paste)
	_button(paste_box, "Use this text", func() -> void:
		var got: Dictionary = game.parse(paste.text)
		if got.is_empty():
			tell("That is not a layout")
		else:
			paste_box.visible = false
			game.load_layout(got), 17)

	play_button = Button.new()
	play_button.text = "BUILD  (B)"
	play_button.focus_mode = Control.FOCUS_NONE
	play_button.add_theme_font_size_override("font_size", 24)
	play_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	play_button.position = Vector2(-340, -110)
	play_button.size = Vector2(180, 56)
	play_button.anchor_left = 1.0
	play_button.anchor_top = 1.0
	play_button.offset_left = -340
	play_button.offset_top = -110
	play_button.offset_right = -160
	play_button.offset_bottom = -54
	play_button.pressed.connect(func() -> void: game.swap_mode())
	add_child(play_button)
	keys = Label.new()
	keys.text = "WASD walk    E hold, point, let go: throw    Walk into or Q drag a battery\nE beside a lever, crank or cleat: work it    Space jump    B build\nLeft click club    Right click shoot    Enter start again    Tab settings"
	keys.add_theme_font_size_override("font_size", 19)
	keys.add_theme_color_override("font_color", Color(0.8, 0.9, 0.9))
	keys.add_theme_color_override("font_outline_color", Color.BLACK)
	keys.add_theme_constant_override("outline_size", 6)
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keys.anchor_right = 1.0
	keys.anchor_top = 1.0
	keys.anchor_bottom = 1.0
	keys.offset_left = 620
	keys.offset_right = -370
	keys.offset_top = -90
	keys.offset_bottom = -6
	add_child(keys)
	refresh()

func _grid(parent: Node, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(g)
	return g

func _button(parent: Node, text: String, action: Callable, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _label(parent: Node, text: String, size: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	parent.add_child(l)
	return l

func _pick(kind: String) -> void:
	game.tool = kind
	refresh()

func refresh() -> void:
	for kind: String in tools:
		var b: Button = tools[kind]
		b.modulate = Color(1.6, 1.4, 0.5) if kind == game.tool else Color.WHITE
	for i in colours.size():
		colours[i].text = "[%d]" % (i + 1) if i + 1 == game.colour else str(i + 1)
	if game.tool == "erase":
		help.text = "Click a piece to remove it."
	else:
		help.text = "%s: %s%s" % [P.KINDS[game.tool][1], P.KINDS[game.tool][4], "  (turned)" if game.turn % 4 and game.tool in P.TURNS else ""]
	cable_text.text = "  %d m  " % int(game.layout.cable)

func tell(text: String) -> void:
	note.text = text
	_note_left = 3.0

func show_build(on: bool) -> void:
	panel.visible = on
	play_button.visible = not on
	keys.visible = not on
	paste_box.visible = false
	refresh()

func over(at: Vector2) -> bool:
	return panel.visible and panel.get_global_rect().has_point(at) or play_button.visible and play_button.get_global_rect().has_point(at)

func typing() -> bool:
	return panel.visible and paste.has_focus()

func _process(delta: float) -> void:
	_note_left -= delta
	if _note_left <= 0.0:
		note.text = ""
