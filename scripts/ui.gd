extends RefCounted
# The one look for every menu, panel and readout: colours, fonts, boxes and the theme.
const CYAN := Color(0.42, 0.96, 0.9)
const AMBER := Color(1.0, 0.7, 0.24)
const RED := Color(1.0, 0.3, 0.24)
const WHITE := Color(0.9, 0.93, 0.93)
const GREY := Color(0.56, 0.65, 0.67)
const INK := Color(0.02, 0.04, 0.05)
const PANEL := Color(0.035, 0.06, 0.07, 0.9)
const LINE := Color(0.42, 0.96, 0.9, 0.22)

const HEAD := preload("res://assets/fonts/chakra_petch_600.woff2")
const BODY := preload("res://assets/fonts/barlow_500.woff2")
const MONO := preload("res://assets/fonts/share_tech_mono.woff2")

static var _theme: Theme

static func box(fill: Color, edge := Color.TRANSPARENT, wide := 0, pad := 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(wide)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s

# A button's face: a bar down the left side that lights up under the mouse or the gamepad.
static func face(fill: Color, bar: Color) -> StyleBoxFlat:
	var s := box(fill, bar)
	s.border_width_left = 5
	s.content_margin_left = 16.0
	s.content_margin_right = 12.0
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = BODY
	t.default_font_size = 24
	t.set_color("font_color", "Label", WHITE)

	t.set_font("font", "Button", HEAD)
	t.set_color("font_color", "Button", WHITE)
	t.set_color("font_hover_color", "Button", CYAN)
	t.set_color("font_focus_color", "Button", CYAN)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(GREY, 0.45))
	t.set_stylebox("normal", "Button", face(Color(0.09, 0.13, 0.15, 0.85), Color(CYAN, 0.18)))
	t.set_stylebox("hover", "Button", face(Color(0.11, 0.2, 0.22, 0.95), CYAN))
	t.set_stylebox("pressed", "Button", face(CYAN, CYAN))
	t.set_stylebox("hover_pressed", "Button", face(CYAN, Color.WHITE))
	t.set_stylebox("disabled", "Button", face(Color(0.07, 0.09, 0.1, 0.6), Color(GREY, 0.12)))
	var ring := box(Color.TRANSPARENT, CYAN, 2)
	ring.draw_center = false
	t.set_stylebox("focus", "Button", ring)

	t.set_stylebox("panel", "PanelContainer", box(PANEL, LINE, 1, 18.0))

	var groove := box(Color(0.16, 0.22, 0.24), Color.TRANSPARENT, 0)
	groove.content_margin_top = 4.0
	groove.content_margin_bottom = 4.0
	var filled := box(Color(CYAN, 0.8))
	filled.content_margin_top = 4.0
	filled.content_margin_bottom = 4.0
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", knob(WHITE, 20))
	t.set_icon("grabber_highlight", "HSlider", knob(AMBER, 24))
	var held := box(Color.TRANSPARENT, Color(CYAN, 0.7), 1)
	held.draw_center = false
	held.set_expand_margin_all(6.0)
	t.set_stylebox("focus", "HSlider", held)

	t.set_stylebox("scroll", "VScrollBar", box(Color(0.1, 0.14, 0.16, 0.6), Color.TRANSPARENT, 0, 4.0))
	t.set_stylebox("grabber", "VScrollBar", box(Color(CYAN, 0.45), Color.TRANSPARENT, 0, 4.0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(CYAN, Color.TRANSPARENT, 0, 4.0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(CYAN, Color.TRANSPARENT, 0, 4.0))
	_theme = t
	return t

static func knob(color: Color, wide: int) -> Texture2D:
	var g := GradientTexture2D.new()
	g.width = wide
	g.height = wide
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.82, 0.98])
	g.gradient.colors = PackedColorArray([color, Color(color, 0.0)])
	return g

static func label(parent: Node, text: String, size: int, color: Color, font: Font = BODY, side := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = side
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

# A key or a pad button, drawn as a key cap.
static func cap(parent: Node, text: String, size := 22, color := AMBER) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(Color(0.1, 0.12, 0.13, 0.95), Color(color, 0.55), 1)
	s.border_width_bottom = 3
	s.content_margin_left = 10.0
	s.content_margin_right = 10.0
	s.content_margin_top = 0.0
	s.content_margin_bottom = 0.0
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(p)
	var l := label(p, text, size, color, HEAD, HORIZONTAL_ALIGNMENT_CENTER)
	l.custom_minimum_size.x = size * 0.9
	return p

# ---------- drawn straight onto the screen ----------

# A dark plate with one lit edge, behind a readout.
static func plate(on: CanvasItem, r: Rect2, tone := CYAN, alpha := 1.0) -> void:
	on.draw_rect(r, Color(PANEL, 0.74 * alpha))
	on.draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(tone, 0.85 * alpha))

static func text(on: CanvasItem, at: Vector2, words: String, size: int, color: Color, font: Font = BODY, wide := -1.0, side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	on.draw_string_outline(font, at, words, side, wide, size, 5, Color(0, 0, 0, 0.55 * color.a))
	on.draw_string(font, at, words, side, wide, size, color)

static func wide_of(words: String, size: int, font: Font = BODY) -> float:
	return font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

# A prompt in the world: a key cap, then what it does. Every prompt in the room is one of these.
# `at` is the middle of its bottom edge.
static func mark(on: CanvasItem, at: Vector2, key: String, words: String, tone := CYAN, size := 24, alpha := 1.0) -> void:
	var kw := 0.0 if key == "" else maxf(wide_of(key, size, HEAD) + 20.0, size + 12.0)
	var ww := 0.0 if words == "" else wide_of(words, size, HEAD)
	var wide := 12.0 + kw + (10.0 if kw > 0.0 and ww > 0.0 else 0.0) + ww
	if ww > 0.0:
		wide += 6.0
	var high := size + 20.0
	var r := Rect2((at - Vector2(wide / 2.0, high)).round(), Vector2(wide, high))
	on.draw_rect(r, Color(PANEL, 0.82 * alpha))
	on.draw_rect(Rect2(r.position + Vector2(0, high - 3), Vector2(wide, 3)), Color(tone, alpha))
	var base := r.position.y + high / 2.0 + size * 0.36
	var x := r.position.x + 6.0
	if kw > 0.0:
		on.draw_rect(Rect2(x, r.position.y + 5.0, kw, high - 12.0), Color(tone, 0.9 * alpha), false, 2.0)
		on.draw_string(HEAD, Vector2(x, base - 1.0), key, HORIZONTAL_ALIGNMENT_CENTER, kw, size, Color(tone, alpha))
		x += kw + 10.0
	if ww > 0.0:
		on.draw_string(HEAD, Vector2(x, base - 1.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(WHITE if key != "" else tone, alpha))

# A bar cut into blocks, so a glance counts it.
static func bar(on: CanvasItem, r: Rect2, part: float, tone: Color, blocks := 0) -> void:
	on.draw_rect(r, Color(0, 0, 0, 0.6))
	var inner := r.grow(-2.0)
	on.draw_rect(Rect2(inner.position, Vector2(inner.size.x * clampf(part, 0.0, 1.0), inner.size.y)), tone)
	for i in range(1, blocks):
		on.draw_rect(Rect2(r.position.x + r.size.x * i / blocks - 1.0, r.position.y, 2.0, r.size.y), Color(0, 0, 0, 0.65))
