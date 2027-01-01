extends CanvasLayer
# Crosshair, readouts, title card, and the live tuning panel.
const T := preload("res://scripts/tune.gd")

var game: Node
var draw: Control
var screen: ShaderMaterial
var title: Control
var panel: PanelContainer
var hurt := 0.0
var hit_mark := 0.0
var kill_mark := 0.0
var banner := ""
var banner_time := 0.0

func _ready() -> void:
	var rect := ColorRect.new()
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
	box.add_theme_constant_override("separation", 18)
	title.add_child(box)
	_text(box, "REMOTE OPERATOR LINK", 72, Color(0.4, 1.0, 0.92))
	_text(box, "cover shooter test  -  concept demo", 30, Color(0.6, 0.7, 0.72))
	_text(box, "WASD move      Mouse aim      Left button fire      Right button aim      Q and E lean      C crouch\nIn cover, fire without aiming to shoot blind\nSpace take cover (hold a direction to jump to the next)      Shift dash      1, 2 or wheel swap gun      R reload\nTab or T tuning panel      Esc pause\nGamepad: sticks to move and aim, RT fire, LT aim, A cover, B crouch, D-pad lean, LB dash, Y swap, X reload", 30, Color(0.88, 0.9, 0.9))
	_text(box, "Click or press A to connect", 40, Color(1.0, 0.72, 0.25))

func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(24, 120)
	panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.05, 0.06, 0.92)
	style.set_content_margin_all(18)
	style.set_border_width_all(2)
	style.border_color = Color(0.25, 0.8, 0.75)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	_text(box, "TUNING (Tab to close)", 26, Color(0.4, 1.0, 0.92))
	var defaults: Dictionary = T.v.duplicate()
	var sliders := []
	for s in T.SLIDERS:
		var key: String = s[0]
		var row := HBoxContainer.new()
		box.add_child(row)
		var name_label := _text(row, s[1], 20, Color(0.85, 0.88, 0.88))
		name_label.custom_minimum_size.x = 300
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var slider := HSlider.new()
		slider.min_value = s[2]
		slider.max_value = s[3]
		slider.step = s[4]
		slider.value = T.v[key]
		slider.custom_minimum_size = Vector2(240, 26)
		slider.focus_mode = Control.FOCUS_NONE
		row.add_child(slider)
		var value := _text(row, String.num(T.v[key], 2), 20, Color.WHITE)
		value.custom_minimum_size.x = 70
		slider.value_changed.connect(func(x: float) -> void:
			T.v[key] = x
			value.text = String.num(x, 2))
		sliders.append([slider, key])
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	var copy := Button.new()
	copy.text = "Copy settings to share"
	copy.focus_mode = Control.FOCUS_NONE
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(JSON.stringify(T.v))
		copy.text = "Copied")
	buttons.add_child(copy)
	var reset := Button.new()
	reset.text = "Reset"
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(func() -> void:
		copy.text = "Copy settings to share"
		for pair in sliders:
			pair[0].value = defaults[pair[1]])
	buttons.add_child(reset)

func over_panel() -> bool:
	return panel.visible and panel.get_global_rect().has_point(draw.get_global_mouse_position())

func say(text: String, seconds := 2.0) -> void:
	banner = text
	banner_time = seconds

func _process(delta: float) -> void:
	hurt = maxf(0.0, hurt - delta * 2.2)
	hit_mark -= delta
	kill_mark -= delta
	banner_time -= delta
	screen.set_shader_parameter("hurt", hurt)
	screen.set_shader_parameter("low", 1.0 if game.player.hp <= 30.0 and game.player.hp > 0.0 else 0.0)
	draw.queue_redraw()

func _paint() -> void:
	if title.visible:
		return
	var font := ThemeDB.fallback_font
	var size := draw.size
	var p: Node = game.player
	var cyan := Color(0.45, 1.0, 0.92)
	var amber := Color(1.0, 0.72, 0.25)

	draw.draw_string(font, Vector2(36, 52), "HULL", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, cyan)
	draw.draw_rect(Rect2(36, 64, 364, 22), Color(0, 0, 0, 0.55))
	var frac := clampf(p.hp / 100.0, 0.0, 1.0)
	draw.draw_rect(Rect2(38, 66, 360 * frac, 18), cyan if frac > 0.3 else Color(1.0, 0.25, 0.2))
	draw.draw_string(font, Vector2(size.x - 360, 52), "WAVE %d    KILLS %d" % [game.wave, game.kills], HORIZONTAL_ALIGNMENT_RIGHT, 324, 28, cyan)

	var base := Vector2(36, size.y - 40)
	var name: String = ["CARBINE", "SCATTERGUN"][p.gun]
	draw.draw_string(font, base + Vector2(0, -44), name + "   (1 / 2)", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, amber)
	var width := 10.0 if p.gun == 0 else 34.0
	for i in p.mag[p.gun]:
		var c := amber if i < p.ammo[p.gun] else Color(0.25, 0.2, 0.12, 0.8)
		draw.draw_rect(Rect2(base.x + i * (width + 3), base.y - 28, width, 28), c)
	if p.reload_time > 0.0:
		draw.draw_string(font, base + Vector2(0, 30), "RELOADING", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)

	if banner_time > 0.0:
		var a := minf(1.0, banner_time * 2.0)
		draw.draw_string(font, Vector2(0, size.y * 0.22), banner, HORIZONTAL_ALIGNMENT_CENTER, size.x, 56, Color(amber, a))
	if game.mode == "paused":
		draw.draw_string(font, Vector2(0, size.y * 0.45), "PAUSED  -  Esc or click to resume", HORIZONTAL_ALIGNMENT_CENTER, size.x, 44, cyan)
	if game.mode == "dead":
		draw.draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0, 0, 0.6))
		draw.draw_string(font, Vector2(0, size.y * 0.42), "SIGNAL LOST", HORIZONTAL_ALIGNMENT_CENTER, size.x, 84, Color(1.0, 0.3, 0.25))
		draw.draw_string(font, Vector2(0, size.y * 0.52), "Wave %d, %d kills.  Press R, A or click to send another robot." % [game.wave, game.kills], HORIZONTAL_ALIGNMENT_CENTER, size.x, 32, Color.WHITE)

	if game.mode == "play":
		_paint_cover(font, p, cyan)

	# Crosshair: opens up as the gun blooms and kicks on each shot.
	var at: Vector2 = game.crosshair()
	var gap: float = 10.0 - p.aim_blend * 6.0 + p.bloom * 16.0 + p.gun_kick * 9.0 + (18.0 if p.gun == 1 else 0.0)
	var col := Color.WHITE if p.reload_time <= 0.0 else Color(1, 1, 1, 0.35)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw.draw_line(at + d * gap, at + d * (gap + 12.0), col, 3.0)
	draw.draw_circle(at, 2.5, col)
	if p.reload_time > 0.0:
		var total := 0.95 if p.gun == 0 else 1.15
		draw.draw_arc(at, 26.0, -PI / 2, -PI / 2 + TAU * (1.0 - p.reload_time / total), 32, amber, 4.0)
	if kill_mark > 0.0 or hit_mark > 0.0:
		var c := Color(1.0, 0.25, 0.2) if kill_mark > 0.0 else Color.WHITE
		var len_ := 16.0 if kill_mark > 0.0 else 10.0
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw.draw_line(at + d * 8.0, at + d * (8.0 + len_), c, 4.0)

# Where Space will take you, who can hit you, and whether the cover is holding.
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
		draw.draw_string(font, label + Vector2(-60, 30), "SPACE", HORIZONTAL_ALIGNMENT_CENTER, 120, 18, tone)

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
		var tip := centre + dir * 100.0
		var hot: float = 1.0 if e.state == "peek" or e.state == "fire" or e.state == "aim" else 0.7
		draw.draw_colored_polygon(PackedVector2Array([tip, tip - dir * 28.0 + side * 17.0, tip - dir * 28.0 - side * 17.0]), Color(red, hot))
	if p.cover >= 0:
		var text := "EXPOSED"
		if p.crouched:
			text = "IN COVER" if hit == 0 else "FLANKED"
			if p.blind > 0.5 and hit == 0:
				text = "BLIND FIRE"
		elif absf(p.tilt) > 0.5:
			text = "LEANING"
		draw.draw_string(font, centre + Vector2(-150, 74), text, HORIZONTAL_ALIGNMENT_CENTER, 300, 22, red if text == "EXPOSED" or text == "FLANKED" else cyan)
