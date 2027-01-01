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
var _reel_key := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch = DisplayServer.is_touchscreen_available()

func _process(_delta: float) -> void:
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
			["WASD: walk. 1 2 3: pick tool", "Hold left mouse, let go to throw", "Click again: let go. R: reset"])
		lines += ["BLADE: tap = strike, hold = lash", "BLADE + REEL: strike snares", "Circle a dummy to tie it",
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
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION:
		if _down.has(-1):
			_down[-1].at = e.position
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1: game.pick(0)
			KEY_2: game.pick(1)
			KEY_3: game.pick(2)
			KEY_C: game.lock()
			KEY_F: game.shake()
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
		game.shake()
	elif id.begins_with("minus:") or id.begins_with("plus:"):
		var t: Array = game.tune[id.get_slice(":", 1)]
		t[1] = clampf(t[1] + t[2] * (-1.0 if id.begins_with("minus:") else 1.0), t[3], t[4])
