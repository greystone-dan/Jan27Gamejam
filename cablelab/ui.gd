extends Control
# What the player sees of the controls, all of it round the mouse: the pointer and what it will send,
# the line it will take, the picker the wheel turns, and what each button does just now.
const Mouse := preload("res://mouse.gd")
const HEAD := preload("res://assets/fonts/chakra_petch_600.woff2")
const BODY := preload("res://assets/fonts/barlow_500.woff2")
const AMBER := Color(1.0, 0.66, 0.16)
const PALE := Color(0.93, 0.91, 0.85)
const DIM := Color(0.93, 0.91, 0.85, 0.45)
const INK := Color(0.03, 0.03, 0.035, 0.78)
const NAMES := {"loop": "Loop", "ram": "Ram", "magnet": "Magnet", "charge": "Explosive", "grab": "Grabber"}
const SAYS := {"loop": "throw it round something", "ram": "hits hard", "magnet": "sticks to steel, wind it in", "charge": "blows up where it lands", "grab": "locks on and yanks"}

var room: Node3D
var _turn := 0.0                 # where the picker is, eased
var _show := 0.0                 # how much of it is showing
var _aim := 0.0
var _kick := 0.0
var _spin := 0.0
var _used := {}                  # how often each prompt has been acted on
var _was := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	var m: RefCounted = room.mouse
	_turn = lerpf(_turn, _turn + angle_difference(_turn * TAU / 5.0, m.pick * TAU / 5.0) * 5.0 / TAU, 1.0 - exp(-delta * 18.0))
	# Gone again at once when he sends something, so it never hides what he is aiming at.
	var open: bool = m.rolled < 0.8 and room.state in ["", "draw", "home"] and not room.moves.mode in ["fly", "stuck"]
	_show = move_toward(_show, 1.0 if open else 0.0, delta * (9.0 if open else 5.0))
	_aim = move_toward(_aim, 1.0 if m.aiming else 0.0, delta * 8.0)
	_kick = move_toward(_kick, 0.0, delta * 5.0)
	if room.moves.mode != _was:
		if room.moves.mode == "fly":
			_kick = 1.0
		_was = room.moves.mode
	_spin += delta * (1.0 + 7.0 * _aim)
	var hide: bool = get_viewport().gui_get_hovered_control() == null and not room.panel.visible
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if hide and room.bot == null else Input.MOUSE_MODE_VISIBLE
	queue_redraw()

# Where the pointer is. A test has no mouse, so there it is the spot he aims at.
func _pointer() -> Vector2:
	if room.bot != null:
		return room.cam.unproject_position(Vector3(room.aim_at.x, 0.8, room.aim_at.y))
	return get_local_mouse_position()

func _draw() -> void:
	var at := _pointer()
	if not get_rect().grow(300.0).has_point(at):
		return
	_prompts()
	if _aim > 0.0:
		_line_of_fire(at)
	_reticle(at)
	if _show > 0.0:
		_picker(at)

# ---------------- the line it will take ----------------

func _line_of_fire(at: Vector2) -> void:
	var what: String = Mouse.PICKS[room.mouse.pick]
	var a: Vector3 = room.arm.fist()
	var pts := PackedVector2Array()
	var end := Vector3.ZERO
	var good := true
	var out := false
	if what == "loop":
		var to: Dictionary = room._mark()
		good = to.kind != ""
		end = Vector3(to.p.x, 1.55 if to.kind == "post" else float(to.get("over", 0.1)), to.p.y)
		for i in 33:
			var u := i / 32.0
			var q := a.lerp(end, u)
			q.y += sin(PI * u) * minf(1.5, a.distance_to(end) * 0.22)
			pts.append(room.cam.unproject_position(q))
	else:
		var aim: Dictionary = room.moves.path()
		end = aim.at
		good = aim.good
		out = aim.out
		for i in 33:
			pts.append(room.cam.unproject_position(a.lerp(end, i / 32.0)))
	var col := AMBER if good else PALE
	col.a = _aim * (0.95 if good else 0.5)
	# Dashes that run toward the target.
	var run := 0.0
	var phase := fposmod(-_spin * 14.0, 20.0)
	for i in pts.size() - 1:
		var p := pts[i]
		var q := pts[i + 1]
		var long := p.distance_to(q)
		var s := 0.0
		while s < long:
			var k := fposmod(run + s + phase, 20.0)
			var step := minf(long - s, (11.0 - k) if k < 11.0 else (20.0 - k))
			step = maxf(step, 0.5)
			if k < 11.0:
				var fade := smoothstep(0.0, 0.18, (i + s / maxf(long, 0.01)) / 32.0)
				draw_line(p.lerp(q, s / long), p.lerp(q, minf(1.0, (s + step) / long)), Color(0, 0, 0, 0.45 * col.a * fade), 6.0)
				draw_line(p.lerp(q, s / long), p.lerp(q, minf(1.0, (s + step) / long)), Color(col, col.a * fade), 2.6, true)
			s += step
		run += long
	# Where it ends up, when that is not under the pointer.
	var hit := pts[-1]
	if what != "loop" and hit.distance_to(at) > 26.0:
		if out:
			draw_arc(hit, 9.0, 0, TAU, 24, Color(PALE, 0.6 * _aim), 2.0, true)
		else:
			for s in [-1.0, 1.0]:
				draw_line(hit + Vector2(-7, -7 * s), hit + Vector2(7, 7 * s), Color(col, _aim), 3.0, true)

# ---------------- the pointer ----------------

func _reticle(at: Vector2) -> void:
	var m: RefCounted = room.mouse
	var on: bool = room.state in ["hooked", "clip"] or room.moves.mode == "stuck"
	var col := PALE.lerp(AMBER, maxf(_aim, float(on)))
	var r := lerpf(15.0, 11.0, _aim) + 12.0 * _kick
	draw_circle(at, 2.6, Color(0, 0, 0, 0.7), true, -1.0, true)
	draw_circle(at, 1.9, col, true, -1.0, true)
	for i in 4:
		var w := i * PI / 2.0 + PI / 4.0 * (1.0 - _aim) + (PI * _kick)
		for pass_ in 2:
			draw_arc(at, r, w - 0.42, w + 0.42, 8, Color(0, 0, 0, 0.6) if pass_ == 0 else col, 5.5 if pass_ == 0 else 2.6, true)
	# Ready to send: the ring closes as he braces.
	if _aim > 0.0:
		var ready: float = room._drawn if m.pick == 0 else room.moves._coil
		draw_arc(at, r + 7.0, -PI / 2.0, -PI / 2.0 + TAU * ready, 40, Color(AMBER, 0.85 * _aim), 2.6, true)
	if m.held > 0.0:
		draw_arc(at, r + 7.0, -PI / 2.0, -PI / 2.0 + TAU * m.held, 40, Color(0.5, 0.95, 0.6), 4.0, true)
	# What is picked rides beside the pointer.
	if _show < 1.0:
		var c := at + Vector2(33, 30)
		draw_circle(c, 15.0, Color(INK, 0.72 * (1.0 - _show)), true, -1.0, true)
		_icon(Mouse.PICKS[m.pick], c, 0.62, Color(col, 1.0 - _show))

# ---------------- the picker ----------------

func _picker(at: Vector2) -> void:
	# All of it stays on the screen, even with the pointer at an edge.
	at = at.clamp(Vector2(130, 185), size - Vector2(130, 130))
	var see := smoothstep(0.0, 1.0, _show)
	var n := Mouse.PICKS.size()
	# A wheel round the pointer, the picked one at the top.
	var big := 92.0 * lerpf(0.8, 1.0, see)
	draw_arc(at, big, 0, TAU, 64, Color(INK, 0.55 * see), 50.0, true)
	for i in n:
		var off := fposmod(i - _turn + n * 0.5, float(n)) - n * 0.5
		var w := -PI / 2.0 + off * TAU / n
		var near := clampf(1.0 - absf(off), 0.0, 1.0)
		var c := at + Vector2.from_angle(w) * big
		draw_circle(c, 23.0 + 9.0 * near, Color(AMBER.lerp(INK, 1.0 - near), see * lerpf(0.75, 1.0, near)), true, -1.0, true)
		_icon(Mouse.PICKS[i], c, 0.85 + 0.35 * near, Color(PALE.lerp(Color(0.05, 0.04, 0.03), near), see))
	var what: String = Mouse.PICKS[room.mouse.pick]
	_words(HEAD, at + Vector2(0, -big - 62), NAMES[what], 26, Color(AMBER, see))
	_words(BODY, at + Vector2(0, -big - 42), SAYS[what], 17, Color(PALE, see))

func _words(font: Font, at: Vector2, t: String, size_: int, col: Color, mid := true) -> float:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
	var p := at - Vector2(w * 0.5 if mid else 0.0, 0)
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, 7, Color(0, 0, 0, 0.75 * col.a))
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, col)
	return w

func _icon(what: String, c: Vector2, k: float, col: Color) -> void:
	var w := 3.2 * k
	match what:
		"loop":
			draw_arc(c + Vector2(0, -3) * k, 9.0 * k, PI * 0.72, PI * 2.28, 24, col, w, true)
			draw_polyline([c + Vector2(-6.5, 4) * k, c + Vector2(-2, 12) * k], col, w, true)
			draw_polyline([c + Vector2(6.5, 4) * k, c + Vector2(2, 12) * k], col, w, true)
		"ram":
			draw_colored_polygon([c + Vector2(-5, 11) * k, c + Vector2(-8, 0) * k, c + Vector2(-5, -8) * k, c + Vector2(0, -13) * k, c + Vector2(5, -8) * k, c + Vector2(8, 0) * k, c + Vector2(5, 11) * k], col)
		"magnet":
			draw_arc(c + Vector2(0, 2) * k, 8.0 * k, 0, PI, 18, col, 6.0 * k, true)
			for s in [-1.0, 1.0]:
				draw_line(c + Vector2(8 * s, 2) * k, c + Vector2(8 * s, -4) * k, col, 6.0 * k)
				draw_line(c + Vector2(8 * s, -6.5) * k, c + Vector2(8 * s, -11) * k, col, 6.0 * k)
		"charge":
			draw_circle(c + Vector2(-1, 3) * k, 9.0 * k, col, true, -1.0, true)
			draw_polyline([c + Vector2(4, -5) * k, c + Vector2(7, -10) * k, c + Vector2(11, -9) * k], col, w, true)
			draw_circle(c + Vector2(12, -10) * k, 2.6 * k, col, true, -1.0, true)
		"grab":
			draw_line(c + Vector2(0, 12) * k, c + Vector2(0, 2) * k, col, w, true)
			for s in [-1.0, 1.0]:
				draw_polyline([c + Vector2(0, 2) * k, c + Vector2(9 * s, -2) * k, c + Vector2(9 * s, -9) * k, c + Vector2(3.5 * s, -12) * k], col, w, true)

# ---------------- what the buttons do now ----------------

func _prompts() -> void:
	var say: Array = []          # [button, words, is it held]
	var m: RefCounted = room.mouse
	var what: String = NAMES[Mouse.PICKS[m.pick]].to_lower()
	if room.state in ["hooked", "clip"]:
		say = [["R", "wind in"], ["L", "let go"], ["L", "hold: hook to belt"]]
	elif room.moves.mode == "stuck":
		say = [["R", "wind in"], ["L", "let go and swing"]] if Mouse.PICKS[m.pick] != "grab" else [["L", "let go and swing"]]
	elif m.aiming:
		say = [["L", "throw it" if m.pick == 0 else "shoot"], ["W", "change"]]
	else:
		say = [["L", "swing"], ["L", "hold: long swing"], ["R", "hold: aim the " + what], ["W", "change"]]
	var wide := 0.0
	for s in say:
		wide += 40.0 + BODY.get_string_size(s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 26.0
	var x := size.x * 0.5 - wide * 0.5 + 13.0
	var y := size.y - 34.0
	draw_style_box(_plate(), Rect2(x - 18, y - 22, wide + 10, 44))
	for s in say:
		_mouse(Vector2(x + 12, y), s[0])
		x += 40.0 + _words(BODY, Vector2(x + 32, y + 6), s[1], 19, PALE, false) + 26.0

var _box: StyleBoxFlat
func _plate() -> StyleBoxFlat:
	if _box == null:
		_box = StyleBoxFlat.new()
		_box.bg_color = Color(INK, 0.6)
		_box.set_corner_radius_all(8)
	return _box

# A small mouse with the button to use lit.
func _mouse(c: Vector2, which: String) -> void:
	var body := Rect2(c - Vector2(9, 13), Vector2(18, 26))
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color(0, 0, 0, 0)
	lit.border_color = PALE
	lit.set_border_width_all(2)
	lit.set_corner_radius_all(9)
	if which != "W":
		var half := StyleBoxFlat.new()
		half.bg_color = AMBER
		if which == "L":
			half.corner_radius_top_left = 8
			draw_style_box(half, Rect2(body.position + Vector2(1, 1), Vector2(8, 11)))
		else:
			half.corner_radius_top_right = 8
			draw_style_box(half, Rect2(body.position + Vector2(9, 1), Vector2(8, 11)))
	draw_style_box(lit, body)
	draw_line(c + Vector2(-8, -1), c + Vector2(8, -1), PALE, 1.5)
	draw_line(c + Vector2(0, -12), c + Vector2(0, -1), PALE, 1.5)
	if which == "W":
		draw_line(c + Vector2(0, -10), c + Vector2(0, -3), AMBER, 5.0)
