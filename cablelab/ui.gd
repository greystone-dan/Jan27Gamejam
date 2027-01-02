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
const NAMES := {"loop": "Loop", "ram": "Ram", "magnet": "Magnet", "charge": "Explosive"}
const SAYS := {"loop": "throw it round something", "ram": "hits hard", "magnet": "sticks to steel, then fling it", "charge": "blows up where it lands"}

var plain := false                # for filming: no line of prompts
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
	_turn = lerpf(_turn, _turn + angle_difference(_turn * TAU / 4.0, m.pick * TAU / 4.0) * 4.0 / TAU, 1.0 - exp(-delta * 18.0))
	# Gone again at once when he sends something, so it never hides what he is aiming at.
	var open: bool = m.rolled < 0.8 and room.state in ["", "draw", "home"] and not room.moves.mode in ["fly", "stuck"]
	_show = move_toward(_show, 1.0 if open else 0.0, delta * (9.0 if open else 5.0))
	_aim = move_toward(_aim, 1.0 if m.aiming or m.tugging else 0.0, delta * 12.0)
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
		if room.bot.has("at"):
			return room.mouse.at
		return room.cam.unproject_position(Vector3(room.aim_at.x, 0.8, room.aim_at.y))
	return get_local_mouse_position()

func _draw() -> void:
	var at := _pointer()
	if not get_rect().grow(300.0).has_point(at):
		return
	if not plain:
		_prompts()
	_health()
	if room.mouse.aiming:
		_line_of_fire(at)
	elif room.mouse.tugging:
		_tug()
	if room.mouse.aiming and room.mouse._dragged or room.mouse.tugging:
		_band(at)
	_reticle(at)
	if _show > 0.0:
		_picker(at)

# What is left in whatever he has just hurt, and the numbers that come off it.
func _health() -> void:
	for c in room.crates:
		var see := minf(1.0, float(c.get("seen", 0.0)))
		if see <= 0.0 or not c.has("hp") or not room.things.alive(c):
			continue
		var p: Vector2 = room.cam.unproject_position(c.node.position + Vector3.UP * (float(c.tall) + 0.25))
		var left := clampf(float(c.hp) / float(c.full), 0.0, 1.0)
		var wide := 74.0 if c.has("armor") else 56.0
		draw_rect(Rect2(p - Vector2(wide * 0.5 + 2, 5), Vector2(wide + 4, 10)), Color(0, 0, 0, 0.7 * see))
		draw_rect(Rect2(p - Vector2(wide * 0.5, 3), Vector2(wide * left, 6)), Color(AMBER if float(c.get("stun", 0.0)) <= 0.0 else Color(0.35, 0.85, 1.0), see))
		for k in c.get("plates", []).size():
			draw_rect(Rect2(p + Vector2(-wide * 0.5 + k * 13.0, -14), Vector2(10, 6)), Color(0.75, 0.78, 0.82, see))
	for w in room.things.words:
		var u: float = w[2] / 0.8
		_words(HEAD, room.cam.unproject_position(w[0] + Vector3.UP * (0.1 + 0.7 * u)), w[1], 30 if w[3] else 21, Color(AMBER.lerp(Color(1.0, 0.4, 0.15), float(w[3])), 1.0 - u * u))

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
	var col: Color = PALE if not good else _hot(room.mouse.pull) if room.mouse._dragged else AMBER
	var wide: float = 2.6 + 2.0 * room.mouse.pull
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
				draw_line(p.lerp(q, s / long), p.lerp(q, minf(1.0, (s + step) / long)), Color(0, 0, 0, 0.45 * col.a * fade), wide + 3.5)
				draw_line(p.lerp(q, s / long), p.lerp(q, minf(1.0, (s + step) / long)), Color(col, col.a * fade), wide, true)
			s += step
		run += long
	# The handle at the far end, as on a drawn curve, or brackets round what it is locked on.
	var hit := pts[-1]
	if room.mouse.locked != Vector2.INF:
		_brackets(room.cam.unproject_position(Vector3(room.mouse.locked.x, 0.7, room.mouse.locked.y)), 34.0 - 6.0 * room.mouse.pull, AMBER)
	elif out or not good:
		draw_arc(hit, 8.0, 0, TAU, 24, Color(PALE, 0.7 * _aim), 2.0, true)

func _brackets(c: Vector2, r: float, col: Color) -> void:
	for i in 4:
		var s := Vector2(1 if i in [0, 3] else -1, 1 if i < 2 else -1)
		for pass_ in 2:
			draw_polyline([c + s * Vector2(r, r * 0.5), c + s * r, c + s * Vector2(r * 0.5, r)], Color(0, 0, 0, 0.6) if pass_ == 0 else col, 6.0 if pass_ == 0 else 3.0, true)

# A small square where a line is anchored, a dot where it is held.
func _handle(c: Vector2, col: Color, dot: bool) -> void:
	if dot:
		draw_circle(c, 8.0, Color(0, 0, 0, 0.65), true, -1.0, true)
		draw_circle(c, 6.0, col, true, -1.0, true)
	else:
		draw_rect(Rect2(c - Vector2(7, 7), Vector2(14, 14)), Color(0, 0, 0, 0.65))
		draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), col, false, 2.4)

func _hot(pull: float) -> Color:
	return PALE.lerp(AMBER, minf(1.0, pull * 2.0)).lerp(Color(1.0, 0.28, 0.08), maxf(0.0, pull * 2.0 - 1.0))

# The pull itself: a band stretched from where he pressed to the pointer, thinner the farther it is
# drawn, and the same handle mirrored the other way, where it will go.
func _band(at: Vector2) -> void:
	var m: RefCounted = room.mouse
	var a: Vector2 = m.from
	var d := at - a
	if d.length() < 2.0:
		return
	var col := _hot(m.pull)
	var side := d.normalized().orthogonal() * lerpf(15.0, 11.0, m.pull)
	var thick := lerpf(6.0, 2.6, m.pull)
	var shake := Vector2(sin(_spin * 9.0), cos(_spin * 11.0)) * maxf(0.0, m.pull - 0.85) * 9.0
	for pass_ in 2:
		for s in [-1.0, 1.0]:
			draw_line(a + side * s, at + shake, Color(0, 0, 0, 0.55) if pass_ == 0 else col, thick + (3.5 if pass_ == 0 else 0.0), true)
	if not m.tugging:
		var b := a - d * 0.55
		draw_line(a, b, Color(0, 0, 0, 0.45), 4.5, true)
		draw_line(a, b, Color(col, 0.75), 1.8, true)
		_handle(b, col, true)
	_handle(a, col, false)
	_handle(at + shake, col, true)

# What he has caught, and where this pull will send it.
func _tug() -> void:
	var it: Dictionary = room.caught()
	if it.is_empty():
		return
	var m: RefCounted = room.mouse
	var col := _hot(m.pull)
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	if it.has("at"):
		a = Vector3(room.pos().x, 0.5, room.pos().y)
		b = Vector3(it.at.x, 0.5, it.at.y)
	else:
		a = room.sim.body_pos(room.crates[it.i].body)
		b = a + Vector3(m.way.x, 0, m.way.y) * lerpf(0.8, 4.4, m.pull)
	var p: Vector2 = room.cam.unproject_position(a)
	var q: Vector2 = room.cam.unproject_position(b)
	var d := (q - p).normalized()
	for pass_ in 2:
		var c := Color(0, 0, 0, 0.55) if pass_ == 0 else col
		var w := 12.0 if pass_ == 0 else 7.0
		draw_line(p + d * 30.0, q, c, w, true)
		draw_polyline([q - d * 20.0 + d.orthogonal() * 18.0, q + d * 5.0, q - d * 20.0 - d.orthogonal() * 18.0], c, w, true)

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

# ---------------- what the buttons do now ----------------

func _prompts() -> void:
	var say: Array = []          # [button, words, is it held]
	var m: RefCounted = room.mouse
	var what: String = NAMES[Mouse.PICKS[m.pick]].to_lower()
	var fling := "go to it" if room.caught().has("at") else "fling it"
	if m.tugging:
		say = [["R", "let go: " + fling]]
	elif room.state in ["hooked", "clip"]:
		say = [["R", "drag and let go: " + fling], ["L", "let go"], ["L", "hold: hook to belt"], ["R T", "tighten, loosen"]]
	elif room.moves.mode == "stuck":
		say = [["R", "drag and let go: " + fling], ["L", "let go and swing"], ["R T", "tighten, loosen"]]
	elif m.aiming:
		say = [["R", "pull back, let go: " + ("throw" if m.pick == 0 else "shoot")], ["L", "put it away"], ["W", "change"]]
	else:
		say = [["L", "swing"], ["L", "drag: heavy blow"], ["R", "drag back: " + what], ["W", "change"], ["SHIFT", "run"], ["SPACE", "dash"], ["R T", "rope"], ["V", "current " + ("off" if room.charged else "on")]]
	var wide: float = 0.0
	for s in say:
		wide += maxf(0.0, HEAD.get_string_size(s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x - 8.0) if s[0].length() > 3 else 0.0
		wide += 40.0 + BODY.get_string_size(s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 26.0
	var x := size.x * 0.5 - wide * 0.5 + 13.0
	var y := size.y - 34.0
	draw_style_box(_plate(), Rect2(x - 18, y - 22, wide + 10, 44))
	for s in say:
		if s[0] in ["R T", "V", "SHIFT", "SPACE"]:
			_key(Vector2(x + 12, y), s[0])
		else:
			_mouse(Vector2(x + 12, y), s[0])
		var key: float = maxf(0.0, HEAD.get_string_size(s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x - 8.0) if s[0].length() > 3 else 0.0
		x += key
		x += 40.0 + _words(BODY, Vector2(x + 32, y + 6), s[1], 19, PALE, false) + 26.0

var _box: StyleBoxFlat
func _plate() -> StyleBoxFlat:
	if _box == null:
		_box = StyleBoxFlat.new()
		_box.bg_color = Color(INK, 0.6)
		_box.set_corner_radius_all(8)
	return _box

# A key cap, or two of them.
func _key(c: Vector2, which: String) -> void:
	var all := which.split(" ")
	for i in all.size():
		var at := c + Vector2((i - (all.size() - 1) * 0.5) * 21.0 - (3.0 if all.size() > 1 else 0.0), 0)
		var wide := maxf(9.0, HEAD.get_string_size(all[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5 + 5.0)
		if all.size() == 1:
			at.x += wide - 9.0
		draw_rect(Rect2(at - Vector2(wide, 11), Vector2(wide * 2.0, 22)), PALE, false, 2.0)
		_words(HEAD, at + Vector2(0, 6), all[i], 16, AMBER)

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
