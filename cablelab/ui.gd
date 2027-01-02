extends Control
# What the player sees of the controls: the cross in the middle and what it will send, the line it will
# take, the picker that the pressed wheel opens, his hull, and what each button does just now.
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
	# Gone again at once when he sends something, so it never hides what he is aiming at.
	var open: bool = m.choosing or m.rolled < 0.8 and not m.aiming
	_show = move_toward(_show, 1.0 if open else 0.0, delta * (9.0 if open else 5.0))
	_aim = move_toward(_aim, 1.0 if m.aiming or m.tugging else 0.0, delta * 12.0)
	_kick = move_toward(_kick, 0.0, delta * 5.0)
	if room.moves.mode != _was:
		if room.moves.mode == "fly":
			_kick = 1.0
		_was = room.moves.mode
	_spin += delta * (1.0 + 7.0 * _aim)
	queue_redraw()

# The cross. A test has no mouse, so there it is the spot he aims at.
func _pointer() -> Vector2:
	if room.bot != null:
		return room.cam.unproject_position(Vector3(room.aim_at.x, 0.8, room.aim_at.y))
	return size * room.CROSS

func _draw() -> void:
	var at := _pointer()
	if not get_rect().grow(300.0).has_point(at):
		return
	if not plain:
		_prompts()
		if room.bot == null and not room.has_mouse() and not room.panel.visible:
			_words(HEAD, size * Vector2(0.5, 0.3), "Click to take control", 34, AMBER)
			_words(BODY, size * Vector2(0.5, 0.3) + Vector2(0, 30), "Esc gives you the mouse back", 20, PALE)
	_hull()
	_health()
	_fight()
	if room.mouse.aiming:
		_line_of_fire(at)
	elif room.mouse.tugging:
		_tug()
	if room.shield.up > 0.05:
		# The shield: how much of the way round him it covers, and a flash when it takes one.
		var wide: float = 1.15 * room.shield.up
		var hit: float = room.shield._glow
		draw_arc(at, 46.0 + 5.0 * hit, -PI / 2.0 - wide, -PI / 2.0 + wide, 32, Color(0, 0, 0, 0.5), 9.0, true)
		draw_arc(at, 46.0 + 5.0 * hit, -PI / 2.0 - wide, -PI / 2.0 + wide, 32, PALE.lerp(AMBER, hit), 5.0 + 3.0 * hit, true)
	if room.mouse.aiming or room.mouse.tugging:
		_band(at)
	_reticle(at)
	if _show > 0.0:
		_picker(at)

# The fight: which wave, the score, blows in a row, and words across the screen.
func _fight() -> void:
	var w: Node = room.waves
	if w.on:
		_words(HEAD, Vector2(size.x * 0.5, 46), "Wave %d" % maxi(1, w.wave), 30, AMBER)
		_words(BODY, Vector2(size.x * 0.5, 72), "%d points      %d left" % [w.score, w.left], 20, PALE)
	if w.said_t > 0.0:
		var k := minf(1.0, w.said_t * 2.5)
		_words(HEAD, size * Vector2(0.5, 0.25), w.said, 58, Color(AMBER, k))
		_words(BODY, size * Vector2(0.5, 0.25) + Vector2(0, 34), w.under, 24, Color(PALE, k))
	if room.chain != _chain_was:
		_pop = 1.0 if room.chain > _chain_was else 0.0
		_chain_was = room.chain
	_pop = move_toward(_pop, 0.0, 0.07)
	if room.chain >= 3:
		var at := Vector2(size.x - 130.0, size.y * 0.42)
		var see := minf(1.0, room.chain_t * 2.0)
		_words(HEAD, at, str(room.chain), int(54 + 26 * _pop), Color(AMBER.lerp(Color(1.0, 0.35, 0.1), clampf(room.chain / 20.0, 0, 1)), see))
		_words(BODY, at + Vector2(0, 28), "hits", 22, Color(PALE, see))
	if room.edge > 0.0:
		draw_arc(_pointer(), 34.0, -PI / 2.0, -PI / 2.0 + TAU * minf(1.0, room.edge / 1.8), 32, Color(1.0, 0.75, 0.3, 0.9), 4.0, true)
	if room.power > 0:
		var full: bool = room.power >= room.FULL
		var beat := 0.75 + 0.25 * sin(room._clock * 12.0)
		var p := _pointer() + Vector2(-30, 42)
		for k in room.FULL:
			draw_rect(Rect2(p + Vector2(k * 5.0, 0), Vector2(3.5, 6)), Color(0.55, 0.85, 1.0, beat) if full else Color(AMBER, 0.95) if k < room.power else Color(PALE, 0.2))
		if full:
			_words(HEAD, p + Vector2(30, 28), "HOLD", 24, Color(0.6, 0.87, 1.0, beat))
	_behind()
	# Hurt, the edges of the picture go red.
	var hurt: float = clampf(1.0 - (room._clock - room._hurt_at) * 2.6, 0.0, 1.0)
	if hurt > 0.0:
		for k in 10:
			draw_rect(Rect2(Vector2.ONE * k * 9.0, size - Vector2.ONE * k * 18.0), Color(0.9, 0.08, 0.02, 0.30 * hurt * (1.0 - k / 10.0)), false, 9.5)
# The ones out of the picture: an arrow at its edge, red and bigger when one is about to strike.
func _behind() -> void:
	var cam: Camera3D = room.cam
	var mid := size * 0.5
	for c in room.crates:
		if not c.has("rig") or not room.things.alive(c) or c.node.position.distance_to(room.robot.position) > 14.0:
			continue
		var p: Vector3 = cam.global_transform.affine_inverse() * (c.node.global_position + Vector3.UP)
		if p.z < -0.3 and Rect2(Vector2.ZERO, size).grow(-10).has_point(cam.unproject_position(cam.to_global(p)) * size / get_viewport_rect().size):
			continue
		var way := Vector2(p.x, maxf(p.z, 0.0) * 0.8 + 0.1).normalized()
		var bad: bool = c.mood in ["tell", "charge", "rear"]
		var at := mid + Vector2(way.x * (mid.x - 70.0), way.y * (mid.y - 110.0))
		var k := 1.9 + 0.25 * sin(room._clock * 18.0) if bad else 1.35
		var side := way.orthogonal()
		draw_colored_polygon([at + way * 16.0 * k, at + side * 11.0 * k, at - way * 4.0 * k, at - side * 11.0 * k], Color(1.0, 0.25, 0.1) if bad else Color(AMBER, 0.75))

var _chain_was := 0
var _pop := 0.0

# His own, while it is not whole.
func _hull() -> void:
	var left: float = clampf(room.hull / room.HULL, 0.0, 1.0)
	_hull_at = lerpf(_hull_at, left, 0.15)
	if left >= 1.0:
		return
	var at := Vector2(size.x * 0.5 - 130.0, size.y - 84.0)
	draw_rect(Rect2(at - Vector2(3, 3), Vector2(266, 16)), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(at, Vector2(260.0 * _hull_at, 10)), Color(1.0, 0.95, 0.85, 0.5))
	draw_rect(Rect2(at, Vector2(260.0 * left, 10)), Color(0.95, 0.25, 0.1).lerp(AMBER, left))
var _hull_at := 1.0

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
	var col: Color = PALE if not good else _hot(room.mouse.pull)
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

# The pull itself: a slingshot's band under the cross, drawn down as it is drawn back.
func _band(at: Vector2) -> void:
	var m: RefCounted = room.mouse
	var col := _hot(m.pull)
	var thick := lerpf(6.0, 2.8, m.pull)
	var shake := Vector2(sin(_spin * 9.0), cos(_spin * 11.0)) * maxf(0.0, m.pull - 0.85) * 9.0
	var low := at + Vector2(0, 30.0 + 62.0 * m.pull) + shake
	for pass_ in 2:
		for s in [-1.0, 1.0]:
			draw_line(at + Vector2(25.0 * s, 8.0), low, Color(0, 0, 0, 0.55) if pass_ == 0 else col, thick + (3.5 if pass_ == 0 else 0.0), true)
	for s in [-1.0, 1.0]:
		_handle(at + Vector2(25.0 * s, 8.0), col, false)
	_handle(low, col, true)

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

func _picker(_at: Vector2) -> void:
	var at := size * 0.5
	var see := smoothstep(0.0, 1.0, _show)
	var m: RefCounted = room.mouse
	# Each has its own side and stays there. He pushes the mouse toward it.
	var big := 116.0 * lerpf(0.8, 1.0, see)
	draw_arc(at, big, 0, TAU, 64, Color(INK, 0.62 * see), 84.0, true)
	for i in Mouse.PICKS.size():
		var on: bool = i == m.pick
		var c := at + Vector2.from_angle(-PI / 2.0 + i * PI / 2.0) * big
		if on:
			var w := -PI / 2.0 + i * PI / 2.0
			draw_arc(at, big, w - 0.72, w + 0.72, 24, Color(AMBER, 0.28 * see), 84.0, true)
		draw_circle(c, 32.0 if on else 25.0, Color(AMBER if on else INK, see * (1.0 if on else 0.8)), true, -1.0, true)
		_icon(Mouse.PICKS[i], c, 1.2 if on else 0.9, Color(Color(0.05, 0.04, 0.03) if on else PALE, see))
	if m.choosing:
		var to: Vector2 = at + m.turn * 0.55
		draw_line(at, to, Color(PALE, 0.7 * see), 3.0, true)
		draw_circle(to, 6.0, Color(PALE, see), true, -1.0, true)
	var what: String = Mouse.PICKS[m.pick]
	_words(HEAD, at + Vector2(0, -big - 76), NAMES[what], 30, Color(AMBER, see))
	_words(BODY, at + Vector2(0, -big - 52), SAYS[what], 19, Color(PALE, see))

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
	if m.choosing:
		say = [["W", "push the mouse toward one, let go"]]
	elif m.tugging:
		say = [["R", "let go: " + fling], ["L", "not now"]]
	elif room.state in ["hooked", "clip"]:
		say = [["R", "hold, pull back, let go: " + fling], ["L", "let go"], ["L", "hold: hook to belt"], ["W", "roll: cable out, in"]]
	elif room.moves.mode == "stuck":
		say = [["R", "hold, pull back, let go: " + fling], ["L", "let go and swing"], ["W", "roll: cable out, in"]]
	elif m.aiming:
		say = [["R", "pull back, let go: " + ("throw" if m.pick == 0 else "shoot")], ["L", "put it away"]]
	else:
		say = [["L", "swing"], ["L", "hold: big blow"], ["R", "hold, pull back: " + what], ["W", "press: change"], ["W", "roll: cable"], ["F", "shield"], ["SPACE", "dash"], ["G", "fight"], ["V", "current " + ("off" if room.charged else "on")]]
		if room.waves.on and room.waves.wave > 1:
			return # he knows by now
	var wide: float = 0.0
	for s in say:
		wide += maxf(0.0, HEAD.get_string_size(s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x - 8.0) if s[0].length() > 3 else 0.0
		wide += 40.0 + BODY.get_string_size(s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 26.0
	var x := size.x * 0.5 - wide * 0.5 + 13.0
	var y := size.y - 34.0
	draw_style_box(_plate(), Rect2(x - 18, y - 22, wide + 10, 44))
	for s in say:
		if s[0] in ["F", "G", "V", "C", "SHIFT", "SPACE"]:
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
