extends CanvasLayer
# Phone controls: a move stick under the left thumb, an aim stick under the right
# (push it far to fire) and a few big buttons. It stays hidden until the screen
# is touched, and goes away again as soon as a mouse or keyboard is used.

const REACH := 150.0
const DEAD := 0.18
const FIRE_AT := 0.6
const CYAN := Color(0.4, 1.0, 0.92)
# Name, label, distance in from the right edge, up from the bottom, radius.
const BUTTONS := [
	["low", "COVER", 130.0, 560.0, 92.0],
	["dash", "DASH", 345.0, 600.0, 80.0],
	["aim", "AIM", 130.0, 770.0, 80.0],
	["reload", "RELOAD", 540.0, 600.0, 68.0],
	["swap", "SWAP", 720.0, 600.0, 68.0],
	["jump", "JUMP", 345.0, 790.0, 80.0],
	["whip", "CLUB", 720.0, 410.0, 70.0],
	["block", "BLOCK", 890.0, 540.0, 70.0],
	["target", "TARGET", 890.0, 370.0, 64.0],
	["throw", "THROW", 540.0, 790.0, 76.0],
	["reel", "REEL IN", 720.0, 790.0, 76.0],
	["brace", "LOCK", 890.0, 710.0, 70.0],
	["power", "POWER", 540.0, 410.0, 70.0],
]

var game: Node
var active := false
var move := Vector2.ZERO
# Where the right stick points, on screen. Keeps its last direction.
var aim := Vector2(0, -1)
var fire := false
var aiming := false
var draw: Control
# Finger index to {"from", "at"} for the two sticks.
var sticks := {}
# Finger index to the cable button it is holding. Hold THROW, pull back and let go.
var holds := {}
var flick := Vector2.ZERO
var moved := Vector2.ZERO
# How far the thumb has pulled THROW back.
var pull_from := Vector2.ZERO
var pulled := Vector2.ZERO

func _ready() -> void:
	layer = 5
	draw = Control.new()
	draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw.draw.connect(_paint)
	add_child(draw)

func release() -> void:
	sticks.clear()
	holds.clear()
	flick = Vector2.ZERO
	move = Vector2.ZERO
	fire = false
	aiming = false

func _process(delta: float) -> void:
	flick = flick.lerp(moved / _size().y / maxf(delta, 0.001), minf(1.0, delta * 22.0))
	moved = Vector2.ZERO
	draw.queue_redraw()

func held(what: String) -> bool:
	return holds.values().has(what)

func _shown(what: String) -> bool:
	return game.cord_on or not what in ["reel", "brace", "power"]

func _size() -> Vector2:
	return draw.get_viewport_rect().size

func _centre(b: Array) -> Vector2:
	return _size() - Vector2(b[2], b[3])

func _top_buttons() -> Array:
	var x := _size().x / 2.0
	return [["pause", "PAUSE", Vector2(x + 200.0, 64.0), 52.0], ["menu", "MENU", Vector2(x + 340.0, 64.0), 52.0], ["camera", "CAMERA", Vector2(x + 480.0, 64.0), 52.0]]

func _input(event: InputEvent) -> void:
	# A real click or key puts the ordinary controls back. Mouse movement alone
	# does not, since some browsers report it for fingers too.
	var click: bool = event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION
	if (click or event is InputEventKey) and sticks.is_empty() and holds.is_empty():
		if active:
			active = false
			release()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			active = true
			if game.mode != "title":
				_down(event.index, event.position)
		else:
			sticks.erase(event.index)
			holds.erase(event.index)
			_read()
	elif event is InputEventScreenDrag and holds.has(event.index):
		moved += event.relative
		if holds[event.index] == "throw":
			pulled = pull_from - event.position
	elif event is InputEventScreenDrag and sticks.has(event.index):
		var s: Dictionary = sticks[event.index]
		s.at = event.position
		# The stick follows a thumb that slides past its edge.
		var off: Vector2 = s.at - s.from
		if off.length() > REACH:
			s.from = s.at - off.limit_length(REACH)
		_read()

func _down(index: int, at: Vector2) -> void:
	for b in _top_buttons():
		if at.distance_to(b[2]) < b[3] + 16.0:
			game.touch_button(b[0])
			return
	if game.hud.panel_has(at):
		return
	if game.mode == "paused":
		game.mode = "play"
		return
	if game.mode != "play":
		return
	for b in BUTTONS:
		if _shown(b[0]) and at.distance_to(_centre(b)) < b[4] + 12.0:
			if b[0] == "aim":
				aiming = not aiming
			elif b[0] == "whip":
				holds[index] = "whip"
				game.pressed["whip"] = true
			elif b[0] in ["throw", "reel", "brace", "block"]:
				holds[index] = b[0]
				if b[0] == "throw":
					pull_from = at
					pulled = Vector2.ZERO
					game.use_line()
			elif b[0] == "target":
				game.fight.toggle()
			elif b[0] == "power":
				game.cord.power()
			else:
				game.pressed[b[0]] = true
			return
	var left := at.x < _size().x / 2.0
	for i in sticks:
		if sticks[i].left == left:
			return
	sticks[index] = {"from": at, "at": at, "left": left}

func _read() -> void:
	move = Vector2.ZERO
	fire = false
	for i in sticks:
		var s: Dictionary = sticks[i]
		var v: Vector2 = ((s.at - s.from) / REACH).limit_length(1.0)
		if v.length() < DEAD:
			continue
		if s.left:
			move = v
		else:
			aim = v.normalized()
			fire = v.length() > FIRE_AT

func _paint() -> void:
	var size := _size()
	var font: Font = preload("res://scripts/ui.gd").HEAD
	# Held upright, the game is far too small to play.
	if size.y > size.x and DisplayServer.is_touchscreen_available():
		draw.draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.02, 0.03, 0.95))
		draw.draw_string(font, Vector2(0, size.y / 2.0), "TURN YOUR PHONE SIDEWAYS", HORIZONTAL_ALIGNMENT_CENTER, size.x, 88, CYAN)
		return
	if not active or game.mode == "title":
		return
	for b in _top_buttons():
		_ring(font, b[2], b[3], b[1], false)
	if game.mode != "play":
		return
	for b in BUTTONS:
		if _shown(b[0]):
			_ring(font, _centre(b), b[4], b[1], (b[0] == "aim" and aiming) or held(b[0]))
	for i in sticks:
		var s: Dictionary = sticks[i]
		draw.draw_arc(s.from, REACH, 0.0, TAU, 48, Color(CYAN, 0.3), 4.0)
		if not s.left:
			draw.draw_arc(s.from, REACH * FIRE_AT, 0.0, TAU, 48, Color(1.0, 0.45, 0.25, 0.5), 3.0)
		draw.draw_circle(s.from + (s.at - s.from).limit_length(REACH), 54.0, Color(CYAN, 0.35))

func _ring(font: Font, at: Vector2, radius: float, text: String, lit: bool) -> void:
	draw.draw_circle(at, radius, Color(CYAN, 0.45) if lit else Color(0.02, 0.06, 0.07, 0.45))
	draw.draw_arc(at, radius, 0.0, TAU, 40, Color(CYAN, 0.6), 3.0)
	draw.draw_string(font, at + Vector2(-radius, 9.0), text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 24 if text.length() > 5 and radius < 60.0 else 26, Color(0.9, 0.95, 0.95, 0.85))
