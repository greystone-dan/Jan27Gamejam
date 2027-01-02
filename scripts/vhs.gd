extends CanvasLayer
# The old video tape look, drawn over the whole game including the screen text. P steps through
# the looks, and the choice is remembered. Everything here can be changed or thrown away.

const SAVE := "user://tape.cfg"
# The first look is what the others change from. "room" also repaints the lighting.
const LOOKS := [
	{"name": "Off"},
	{"name": "Home tape"},
	{"name": "Liminal", "soft": 2.6, "bleed": 8.0, "wobble": 0.7, "tracking": 0.2, "grain": 0.05, "lines": 0.08, "bloom": 0.6,
		"lift": 0.09, "lift_tint": Color(0.52, 0.5, 0.3), "tint": Color(1.06, 1.03, 0.8), "saturation": 0.65, "vignette": 0.25, "room": true},
	{"name": "Night camcorder", "soft": 1.6, "bleed": 4.0, "wobble": 0.4, "tracking": 0.0, "grain": 0.1, "lines": 0.16, "bloom": 0.8,
		"lift": 0.05, "lift_tint": Color(0.3, 0.6, 0.45), "tint": Color(0.82, 1.06, 0.9), "saturation": 0.35, "vignette": 0.6},
	{"name": "Worn-out copy", "soft": 4.5, "bleed": 14.0, "wobble": 2.2, "tracking": 1.0, "grain": 0.11, "lines": 0.18, "bloom": 0.5,
		"lift": 0.1, "lift_tint": Color(0.45, 0.4, 0.55), "tint": Color(1.05, 0.95, 1.0), "saturation": 0.7, "vignette": 0.45},
]
const BASE := {"soft": 2.2, "bleed": 7.0, "wobble": 1.0, "tracking": 0.45, "grain": 0.06, "lines": 0.12, "bloom": 0.4,
	"lift": 0.055, "lift_tint": Color(0.4, 0.45, 0.6), "tint": Color(1.02, 1.0, 0.96), "saturation": 0.85, "vignette": 0.35}

var look := 1
# Bare graphics are for phones: no tape there until someone asks for it with P.
var spared := false
var _paint := ShaderMaterial.new()
var _stamp := Label.new()
var _flash := Label.new()
var _flash_left := 0.0
var _clock := 0.0

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The writing goes in first, so the tape wears it like the rest of the picture.
	for l: Label in [_stamp, _flash]:
		l.add_theme_font_size_override("font_size", 34)
		l.add_theme_color_override("font_color", Color(0.92, 0.94, 0.9))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
	_stamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	_stamp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_stamp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_stamp.offset_left = -48.0
	_stamp.offset_right = -48.0
	_stamp.offset_top = -40.0
	_stamp.offset_bottom = -40.0
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_flash.position = Vector2(40, 160)
	# A fresh copy of the screen, so the tape goes over the monitor effect under it.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var rect := ColorRect.new()
	_paint.shader = preload("res://shaders/vhs.gdshader")
	rect.material = _paint
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	var saved := ConfigFile.new()
	if saved.load(SAVE) == OK:
		look = clampi(saved.get_value("tape", "look", look), 0, LOOKS.size() - 1)
	_show()

func spare(on: bool) -> void:
	spared = on
	_show()

func title() -> String:
	return "Off" if spared else String(LOOKS[look].name)

func next() -> void:
	spared = false
	look = (look + 1) % LOOKS.size()
	var saved := ConfigFile.new()
	saved.set_value("tape", "look", look)
	saved.save(SAVE)
	_show()
	_flash.text = "TAPE: %s   (P)" % String(LOOKS[look].name).to_upper()
	_flash_left = 2.5
	if look == 0:
		# With the tape off the layer stays up only long enough to say so.
		visible = true

func repaints_room() -> bool:
	return LOOKS[look].get("room", false)

func _show() -> void:
	var on := look > 0 and not spared
	visible = on
	for child in get_children():
		if child is ColorRect or child is BackBufferCopy:
			child.visible = on
	_stamp.visible = on
	for key: String in BASE:
		_paint.set_shader_parameter(key, LOOKS[look].get(key, BASE[key]))

func _process(delta: float) -> void:
	_clock += delta
	var s := int(_clock) + 7 * 60
	_stamp.text = "PLAY ▶\nAM 3:%02d:%02d\nJAN. 01 2027" % [s / 60 % 60, s % 60]
	_stamp.visible = look > 0 and not spared and get_parent().mode != "title"
	_flash_left -= delta
	_flash.visible = _flash_left > 0.0
	if (look == 0 or spared) and _flash_left <= 0.0:
		visible = false
