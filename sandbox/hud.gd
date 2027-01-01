extends Control
# Buttons and controls, for mouse and keys or for a touch screen.

var game: Node
var touch := false
var tuning := false
var helping := true

# finger (-1 is the mouse) -> {"role", "from", "at"}
var _down := {}
var _buttons: Array = []
var _aim_drag := Vector2.ZERO
var _message := ""
var _message_left := 0.0
var _press_mouse := Vector2.ZERO

# Slingshot aim: hold the right button, pull back, let go.
const FULL_PULL := 240.0 # screen pixels for the longest throw
var slinging := false
var _sling_from := Vector2.ZERO
var _sling_to := Vector2.ZERO
var _sling_style := 0

func pull() -> Vector2:
	return _sling_to - _sling_from

# The distance the pull asks for, before the cable has its say.
func sling_wants() -> float:
	return clampf(pull().length() / FULL_PULL, 0.0, 1.0) * float(game.tune.reach[1])

func sling_spot() -> Vector2:
	var back := pull()
	if back.length() < 1.0:
		return game.pos + game.face
	return game.pos - back.normalized() * clampf(sling_wants(), 0.0, game.throw_reach())

func _sling_start(at: Vector2) -> void:
	if game.tool == 2 or slinging:
		return
	if game.hands.state != "stowed":
		game.hands.stow()
	slinging = true
	_sling_from = at
	_sling_to = at
	# Swing and flick have their own controls, so a pull casts instead.
	_sling_style = game.hands.style
	if _sling_style in [game.hands.SWING, game.hands.FLICK]:
		game.hands.style = game.hands.CAST
	game.hands.sling = true
	helping = false
	game.press()

func _sling_end(at: Vector2) -> void:
	if not slinging:
		return
	_sling_to = at
	var spot := sling_spot()
	# Barely pulled, or no cable to spare: call it off.
	if pull().length() < 20.0 or game.throw_reach() < 1.0 or game.hands.state != "held":
		game.hands.stow()
	else:
		game.aim_point = spot
		game.release()
	slinging = false
	game.hands.style = _sling_style

# The cone and target on the floor, and the band you are pulling.
func _draw_sling(font: Font) -> void:
	var reach: float = game.throw_reach()
	var spot := sling_spot()
	var to: Vector2 = spot - game.pos
	var far := to.length()
	var short_of_cable: bool = sling_wants() > reach + 0.05
	var help: float = game.tune.assist[1]
	var snapped_to := Vector2.INF
	var best := help
	for c in game.targets():
		var off: float = c.p.distance_to(spot)
		if off < best and c.p.distance_to(game.pos) <= reach + 0.5:
			best = off
			snapped_to = c.p
	var colour := Color(1.0, 0.25, 0.15) if short_of_cable else Color(1.0, 0.75, 0.2)
	if snapped_to != Vector2.INF:
		colour = Color(0.3, 1.0, 0.55)
	# How far you could throw at all.
	_floor_ring(game.pos, reach, Color(1, 1, 1, 0.18), 2.0)
	if pull().length() >= 20.0 and far > 0.2:
		var half := atan2(maxf(0.35, help * 0.6), far)
		var cone := PackedVector2Array([_screen(game.pos)])
		for i in 9:
			cone.append(_screen(game.pos + to.rotated(lerpf(-half, half, i / 8.0))))
		draw_colored_polygon(cone, Color(colour, 0.18))
		cone.append(cone[0])
		draw_polyline(cone, Color(colour, 0.7), 2.0, true)
		# The arc it will fly.
		for i in range(1, 14):
			var k := i / 14.0
			draw_circle(_screen(game.pos + to * k, 1.0 + sin(k * PI) * far * 0.18), 4.0, colour)
		var mark := snapped_to if snapped_to != Vector2.INF else spot
		_floor_ring(mark, 0.6, colour, 4.0)
		_floor_ring(mark, 0.15, colour, 4.0)
		var text := "%.1f m  (%.1f m of cable)" % [far, far * 2.0]
		if short_of_cable:
			text += "  NO MORE SLACK"
		# Beside the target, and below the buttons at the top.
		var at := _screen(mark) + Vector2(-250, -30)
		at.y = maxf(at.y, 130.0)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 500, 20, 6, Color.BLACK)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 500, 20, colour)
	draw_line(_sling_from, _sling_to, Color(1, 1, 1, 0.6), 3.0, true)
	draw_circle(_sling_from, 7.0, Color(1, 1, 1, 0.6))
	draw_circle(_sling_to, 14.0, colour)

func _screen(p: Vector2, y := 0.08) -> Vector2:
	return game.camera.unproject_position(Vector3(p.x, y, p.y))

func _floor_ring(centre: Vector2, radius: float, colour: Color, width: float) -> void:
	if radius < 0.05:
		return
	var line := PackedVector2Array()
	for i in 49:
		line.append(_screen(centre + Vector2.from_angle(i * TAU / 48.0) * radius))
	draw_polyline(line, colour, width, true)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch = DisplayServer.is_touchscreen_available()

func say(text: String, time: float) -> void:
	_message = text
	_message_left = time

# The drag of the throwing finger or mouse, in metres on the floor.
func drag_now() -> Vector2:
	for f in _down.values():
		if f.role == "aim":
			return (f.at - f.from) / (60.0 if touch else 90.0)
	return Vector2.ZERO

func _process(delta: float) -> void:
	_message_left -= delta
	size = get_viewport_rect().size
	_layout()
	queue_redraw()

func move() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1
	for f in _down.values():
		if f.role == "stick":
			v += ((f.at - f.from) / 70.0).limit_length(1.0)
	return v.limit_length(1.0)

func reeling() -> bool:
	for f in _down.values():
		if f.role == "reel":
			return true
	return Input.is_physical_key_pressed(KEY_X) or Input.is_physical_key_pressed(KEY_SPACE)

# Where on the floor you are aiming.
func aim_at(pos: Vector2, face: Vector2) -> Vector2:
	if slinging:
		return sling_spot()
	if not touch:
		var m := get_viewport().get_mouse_position()
		var from: Vector3 = game.camera.project_ray_origin(m)
		var dir: Vector3 = game.camera.project_ray_normal(m)
		if dir.y < -0.01:
			var hit := from - dir * (from.y / dir.y)
			return Vector2(hit.x, hit.z)
		return pos + face
	for f in _down.values():
		if f.role == "aim":
			_aim_drag = f.at - f.from
	if _aim_drag.length() > 14.0:
		return pos + _aim_drag / 22.0
	var walk := move()
	return pos + (walk.normalized() if walk.length() > 0.2 else face) * 5.0

func _layout() -> void:
	var w := size.x
	var h := size.y
	_buttons = []
	for i in 3:
		_add(Rect2(w / 2 - 225 + i * 152, 12, 146, 64), game.TOOLS[i], "tool%d" % i, game.tool == i)
	_add(Rect2(12, 12, 110, 52), "RESET", "reset", false)
	_add(Rect2(12, 72, 110, 52), "TUNE", "tune", tuning)
	_add(Rect2(12, 132, 110, 52), "HELP", "help", helping)
	_add(Rect2(w / 2 - 232, h - 76, 228, 64), "THROW: " + game.hands.STYLES[game.hands.style], "style", false)
	_add(Rect2(w / 2 + 4, h - 76, 228, 64), game.hands.FEELS[game.hands.feel][0], "feel", false)
	_add(Rect2(w - 150, h - 150, 136, 136), "REEL\n(hold X)", "reel", reeling())
	_add(Rect2(w - 150, h - 246, 136, 84), "LOCK (C)", "lock", game.locked)
	_add(Rect2(w - 150, h - 342, 136, 84), "SHAKE (F)", "shake", false)
	if tuning:
		var y := 200.0
		for k in game.tune:
			_add(Rect2(330, y, 60, 50), "-", "minus:" + k, false)
			_add(Rect2(396, y, 60, 50), "+", "plus:" + k, false)
			y += 58

func _add(r: Rect2, text: String, id: String, lit: bool) -> void:
	_buttons.append({"r": r, "text": text, "id": id, "lit": lit})

func _draw() -> void:
	var font := ThemeDB.fallback_font
	if slinging:
		_draw_sling(font)
	for b in _buttons:
		draw_rect(b.r, Color(1.0, 0.65, 0.1, 0.85) if b.lit else Color(0.0, 0.0, 0.0, 0.55))
		draw_rect(b.r, Color(1, 1, 1, 0.5), false, 2.0)
		var lines: PackedStringArray = b.text.split("\n")
		for i in lines.size():
			var y: float = b.r.position.y + b.r.size.y / 2 + 7 + (i - (lines.size() - 1) / 2.0) * 24
			draw_string(font, Vector2(b.r.position.x, y), lines[i], HORIZONTAL_ALIGNMENT_CENTER, b.r.size.x, 20)
	var info := "Cable %d m   out %d m   in hand %.1f m" % [int(game.tune.cable[1]), int(round(game.cable.used())), game.in_hand()]
	draw_string_outline(font, Vector2(0, 104), info, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, 6, Color.BLACK)
	draw_string(font, Vector2(0, 104), info, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22)
	if _message_left > 0.0:
		draw_string_outline(font, Vector2(0, 146), _message, HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, 8, Color.BLACK)
		draw_string(font, Vector2(0, 146), _message, HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color(1.0, 0.85, 0.35))
	if tuning:
		var y := 233.0
		for k in game.tune:
			var t: Array = game.tune[k]
			draw_rect(Rect2(12, y - 33, 312, 50), Color(0, 0, 0, 0.65))
			draw_string(font, Vector2(22, y), "%s: %s" % [t[0], str(snappedf(t[1], 0.5))], HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
			y += 58
	elif helping:
		var lines := (["Left side: drag to walk", "Right side: drag to aim, let go to throw",
			"Tap again: let go of what you hold"] if touch else
			["WASD: walk. 1 2 3: pick tool", "RIGHT mouse: pull back like a slingshot, let go", "Hold left mouse, let go to throw", "Click again: let go. R: reset", "Q: throw style. E: rope feel"])
		lines += ["Holding a dummy: drag to swing it, let go to fling", "CLUB: tap = heavy swing, hold = overhead slam", "CLUB + REEL: a hit snares", "Circle a dummy to tie it",
			"REEL with cable round the battery drags it"]
		draw_rect(Rect2(12, 196, 420, 14 + lines.size() * 26), Color(0, 0, 0, 0.6))
		for i in lines.size():
			draw_string(font, Vector2(22, 224 + i * 26), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
	for f in _down.values():
		if f.role == "stick":
			draw_arc(f.from, 70, 0, TAU, 32, Color(1, 1, 1, 0.35), 3)
			draw_circle(f.from + (f.at - f.from).limit_length(70), 28, Color(1, 1, 1, 0.35))

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch = true
		_pointer(e.index, e.position, e.pressed)
	elif e is InputEventScreenDrag:
		if _down.has(e.index):
			_down[e.index].at = e.position
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.button_index == MOUSE_BUTTON_LEFT:
			touch = false
			_pointer(-1, e.position, e.pressed)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			touch = false
			if e.pressed:
				_sling_start(e.position)
			else:
				_sling_end(e.position)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION:
		if _down.has(-1):
			_down[-1].at = e.position
		if slinging:
			_sling_to = e.position
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1: game.pick(0)
			KEY_2: game.pick(1)
			KEY_3: game.pick(2)
			KEY_C: game.lock()
			KEY_F: game.jolt()
			KEY_Q: game.hands.pick_style((game.hands.style + 1) % game.hands.STYLES.size())
			KEY_E: game.hands.pick_feel((game.hands.feel + 1) % game.hands.FEELS.size())
			KEY_R: game.reset()
			KEY_TAB: tuning = not tuning
			KEY_H: helping = not helping

func _pointer(id: int, at: Vector2, pressed: bool) -> void:
	if not pressed:
		var f: Dictionary = _down.get(id, {})
		if f.get("role") == "aim":
			f.at = at
			game.aim_point = aim_at(game.pos, game.face)
			game.release()
			_aim_drag = Vector2.ZERO
		_down.erase(id)
		return
	for b in _buttons:
		if b.r.has_point(at):
			_down[id] = {"role": b.id, "from": at, "at": at}
			_click(b.id)
			return
	var role := "stick" if touch and at.x < size.x * 0.4 else "aim"
	# The help gets out of the way once you start playing.
	helping = false
	_down[id] = {"role": role, "from": at, "at": at}
	if role == "aim":
		_aim_drag = Vector2.ZERO
		game.press()

func _click(id: String) -> void:
	if id.begins_with("tool"):
		game.pick(int(id.substr(4)))
	elif id == "reset":
		game.reset()
	elif id == "tune":
		tuning = not tuning
	elif id == "help":
		helping = not helping
	elif id == "lock":
		game.lock()
	elif id == "shake":
		game.jolt()
	elif id == "style":
		game.hands.pick_style((game.hands.style + 1) % game.hands.STYLES.size())
	elif id == "feel":
		game.hands.pick_feel((game.hands.feel + 1) % game.hands.FEELS.size())
	elif id.begins_with("minus:") or id.begins_with("plus:"):
		var t: Array = game.tune[id.get_slice(":", 1)]
		t[1] = clampf(t[1] + t[2] * (-1.0 if id.begins_with("minus:") else 1.0), t[3], t[4])
