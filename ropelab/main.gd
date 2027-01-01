extends Node3D
# Rope lab: a robot on one physical cable, with a weighted end to swing and throw.
const Rope := preload("res://rope.gd")
const Club := preload("res://club.gd")

const HALF := Vector2(18, 13)
const BASE := Vector3(0, 0.6, 11.0)
const HAND_MIN := 1.4
const HAND_MAX := 8.0
# How thick the cable looks, to compare. It still bumps into things at its old size (Rope.RADIUS).
const THICK := [0.02, 0.03, 0.048, 0.055, 0.07] # radius of each look, thinnest first
const VIEW := Vector3(0, 10.0, 6.2) # where the camera sits from the robot

# name, value, step, lowest, highest
var tune := {
	"max": ["Cable length (m)", 34.0, 2.0, 10.0, 50.0],
	"steps": ["Physics steps per frame", 40.0, 2.0, 8.0, 60.0],
	"bend": ["Cable stiffness", 0.25, 0.05, 0.0, 1.0],
	"gravity": ["Gravity on cable", 17.0, 1.0, 6.0, 30.0],
	"friction": ["Floor drag", 7.0, 0.5, 0.0, 20.0],
	"grip": ["Floor stick", 0.35, 0.05, 0.0, 1.5],
	"air": ["Air drag", 0.5, 0.1, 0.0, 4.0],
	"weight": ["End weight", 6.0, 1.0, 1.0, 30.0],
	"pull": ["Cable tug on robot", 0.6, 0.05, 0.1, 1.0],
	"speed": ["Walk speed", 5.5, 0.5, 2.0, 10.0],
}

var cable := Rope.new() # winch to backpack
var line := Rope.new() # hand to weighted end: the last stretch of the same cable
var boxes: Array = [] # [Rect2, top]
var barrels: Array = [] # {p, v, node}
var held: Dictionary = {}

var pos := Vector2(0, 8.0)
var vel := Vector2.ZERO
var face := Vector2(0, -1)
var line_len := HAND_MIN
var line_want := HAND_MIN

# Inputs, filled from the keyboard and mouse, or by the test script.
var auto := false
var move := Vector2.ZERO
var aim := Vector2(0, 0)
var reel_home := false
var lock := false
var reel_line := false

# The end of the same cable folded double and gripped, as a baton.
var club := Club.new()
var folded := false
var swing := 1.0 # 0 to 1 through a swing; 1 is at rest
var swing_side := 1.0

var solve_ms := 0.0
var stretch := 0.0

# Phones get lighter settings and on-screen controls.
var phone := OS.has_feature("web_android") or OS.has_feature("web_ios")
var touch := false
var _stick := -1
var _stick_at := Vector2.ZERO
var _look := -1
var _look_at := Vector2.ZERO
var _held_keys := {} # finger -> button name
var _locked := false
var _pad: Control
const BUTTONS := ["THROW", "PULL", "GRAB", "FOLD", "LOCK", "HOME", "THICK", "RESET"]

var camera: Camera3D
var robot: Node3D
var _hand_node: MeshInstance3D
var _tip: MeshInstance3D
var _drum: MeshInstance3D
var thick := 2
var _cable_mm: MultiMesh
var _line_mm: MultiMesh
var _info: Label
var _panel: PanelContainer

func _ready() -> void:
	if phone:
		tune.steps[1] = 24.0
		tune.max[1] = 26.0
	cable.seg = 0.32 if phone else 0.22
	line.seg = 0.26 if phone else 0.18
	_room()
	_ui()
	if phone:
		_use_touch()
	reset()

func _use_touch() -> void:
	touch = true
	_pad.visible = true
	_info.add_theme_font_size_override("font_size", 24)

func reset() -> void:
	pos = Vector2(0, 8.0)
	vel = Vector2.ZERO
	held = {}
	line_len = HAND_MIN
	line_want = HAND_MIN
	cable.lay(BASE, _back(), BASE.distance_to(_back()) + 2.5)
	cable.pin_end = true
	line.lay(_hand(), _hand() + Vector3(0, -0.9, -0.9), line_len)
	folded = false
	swing = 1.0
	var spots := [Vector2(5, 3), Vector2(6.2, 3.4), Vector2(-9, -6), Vector2(2, -8)]
	for i in barrels.size():
		barrels[i].p = spots[i]
		barrels[i].v = Vector2.ZERO

func _back() -> Vector3:
	return Vector3(pos.x - face.x * 0.4, 1.05, pos.y - face.y * 0.4)

func _hand() -> Vector3:
	return Vector3(pos.x + face.x * 0.65, 1.15, pos.y + face.y * 0.65)

# ---------------- simulation ----------------

func sim(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)
	for r in [cable, line]:
		r.steps = int(tune.steps[1])
		r.bend = tune.bend[1]
		r.gravity = tune.gravity[1]
		r.friction = tune.friction[1]
		r.grip = tune.grip[1]
		r.drag = tune.air[1]
	line.end_mass = tune.weight[1] + (10.0 if not held.is_empty() else 0.0)

	var to_aim := aim - pos
	if to_aim.length() > 0.2:
		face = face.slerp(to_aim.normalized(), minf(1.0, delta * 18.0)).normalized()
	var want: Vector2 = move.limit_length(1.0) * tune.speed[1]
	vel = vel.move_toward(want, delta * 40.0)
	pos = _walls(pos + vel * delta, 0.45)

	# The line from the hand pays out or comes back.
	if reel_line:
		line_want = HAND_MIN
	var change := clampf(line_want - line_len, -9.0 * delta, 20.0 * delta)
	line_len += change
	line.wind(change)
	line.start = _hand()

	# Walking home or winching in.
	if reel_home:
		cable.wind(-minf(9.0 * delta, maxf(0.0, cable.length() - 1.5)))
	cable.end = _back()

	var t := Time.get_ticks_usec()
	var solids := boxes.duplicate()
	for b in barrels:
		if b != held:
			solids.append([Rect2(b.p - Vector2(0.42, 0.42), Vector2(0.84, 0.84)), 1.1])
	cable.step(delta, solids)
	if folded:
		_swing_club(delta)
	else:
		line.step(delta, solids)
	solve_ms = lerpf(solve_ms, (Time.get_ticks_usec() - t) / 1000.0, 0.05)

	_tension(delta)
	_barrels(delta)

# A tight cable first draws more off the winch; when none is left it drags the robot.
func _tension(delta: float) -> void:
	var over := cable.excess() - (0.05 + cable.length() * 0.004)
	stretch = maxf(0.0, cable.actual_length() / cable.length() - 1.0) * 100.0
	if over <= 0.0:
		return
	if not lock and not reel_home and cable.length() < tune.max[1]:
		cable.wind(minf(over + 0.02, minf(14.0 * delta, tune.max[1] - cable.length())))
		return
	var n := cable.p.size()
	var back := cable.p[maxi(0, n - 5)] - cable.p[n - 1]
	var dir := Vector2(back.x, back.z).normalized()
	var drag_by := minf(over * tune.pull[1], 12.0 * delta)
	pos = _walls(pos + dir * drag_by, 0.45)
	var away := vel.dot(-dir)
	if away > 0.0:
		vel += dir * away * minf(1.0, over * 4.0)
	cable.end = _back()

func _walls(at: Vector2, radius: float) -> Vector2:
	at = at.clamp(-HALF + Vector2(radius, radius), HALF - Vector2(radius, radius))
	for b in boxes:
		var g: Rect2 = b[0]
		var near := at.clamp(g.position, g.end)
		var d := at - near
		if d.length() >= radius:
			continue
		if d.length() > 0.001:
			at = near + d.normalized() * radius
		else:
			var c := g.get_center()
			var half := g.size / 2.0 + Vector2(radius, radius)
			var off := at - c
			if half.x - absf(off.x) < half.y - absf(off.y):
				at.x = c.x + half.x * signf(off.x)
			else:
				at.y = c.y + half.y * signf(off.y)
	return at

# Barrels are shoved by any part of the cable, and dragged by the end when hooked.
func _barrels(delta: float) -> void:
	for b in barrels:
		if b == held:
			var tip := line.p[line.p.size() - 1]
			var next := _walls(Vector2(tip.x, tip.z), 0.42)
			b.v = (next - b.p) / delta
			b.p = next
			continue
		var shove := Vector2.ZERO
		for r in ([cable] if folded else [cable, line]):
			for v in r.p:
				if v.y > 1.2:
					continue
				var d: Vector2 = b.p - Vector2(v.x, v.z)
				if absf(d.x) < 0.52 and absf(d.y) < 0.52 and d.length_squared() < 0.27:
					shove += d.normalized() * (0.52 - d.length())
		b.v += shove.limit_length(0.5) * 22.0 * delta
		b.v *= exp(-3.0 * delta)
		b.p = _walls(b.p + b.v * delta, 0.42)

# ---------------- actions ----------------

func fold() -> void:
	held = {}
	folded = not folded
	swing = 1.0
	if folded:
		club.lay(_hand(), Vector3(face.x, 0, face.y))
	else:
		line_len = HAND_MIN
		line_want = HAND_MIN
		line.lay(_hand(), _hand() + Vector3(face.x, -0.8, face.y), line_len)

func _swing_club(delta: float) -> void:
	swing = minf(1.0, swing + delta / 0.28)
	# At rest it points ahead; a swing sweeps it across, one way then the other.
	var turn := 0.0 if swing >= 1.0 else lerpf(-2.0, 2.0, smoothstep(0.0, 1.0, swing)) * swing_side
	var dir := face.rotated(turn)
	club.step(delta, _hand(), Vector3(dir.x, 0.05, dir.y).normalized())
	if swing >= 1.0:
		return
	var tip := club.tip()
	for b in barrels:
		if b.p.distance_to(Vector2(tip.x, tip.z)) < 0.7:
			b.v = (b.p - pos).normalized() * 9.0

func set_thick(i: int) -> void:
	thick = i
	for mm in [_cable_mm, _line_mm]:
		mm.mesh.top_radius = THICK[i]
		mm.mesh.bottom_radius = THICK[i]

func throw_end() -> void:
	if folded:
		if swing >= 1.0:
			swing = 0.0
			swing_side = -swing_side
		return
	var to := aim - pos
	var reach := clampf(to.length(), 2.5, HAND_MAX)
	line_want = reach
	var dir := to.normalized()
	var n := line.p.size()
	for i in range(1, n):
		var t := float(i) / (n - 1)
		line.push(i, Vector3(dir.x, 0.18, dir.y) * (reach * 2.6 + 6.0) * t)

func grab() -> void:
	if folded:
		return
	if not held.is_empty():
		held = {}
		return
	var tip := line.p[line.p.size() - 1]
	for b in barrels:
		if Vector2(tip.x, tip.z).distance_to(b.p) < 1.0:
			held = b
			return

# ---------------- input and drawing ----------------

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		_finger(e)
		return
	# A finger also sends a pretend mouse click: ignore those.
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			throw_end()
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
			line_want = minf(HAND_MAX, line_want + 0.4)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			line_want = maxf(HAND_MIN, line_want - 0.4)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E: grab()
			KEY_F: fold()
			KEY_TAB: _panel.visible = not _panel.visible
			KEY_BACKSPACE: reset()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5: set_thick(e.physical_keycode - KEY_1)

func _button_rect(i: int) -> Rect2:
	var view := get_viewport().get_visible_rect().size
	var size := Vector2(100, 84)
	return Rect2(Vector2(view.x - (BUTTONS.size() - i) * (size.x + 8), view.y - size.y - 10), size)

# Left half walks, right half aims and swings, buttons along the bottom.
func _finger(e: InputEvent) -> void:
	if not touch:
		_use_touch()
	if e is InputEventScreenTouch:
		if e.pressed:
			for i in BUTTONS.size():
				if _button_rect(i).has_point(e.position):
					_press(BUTTONS[i], e.index)
					return
			if e.position.x < get_viewport().get_visible_rect().size.x * 0.45:
				_stick = e.index
				_stick_at = e.position
			else:
				_look = e.index
				_look_at = e.position
		else:
			if e.index == _stick:
				_stick = -1
				move = Vector2.ZERO
			if e.index == _look:
				_look = -1
			_held_keys.erase(e.index)
	elif e.index == _stick:
		move = ((e.position - _stick_at) / 60.0).limit_length(1.0)
	elif e.index == _look:
		var d: Vector2 = e.position - _look_at
		if d.length() > 15.0:
			aim = pos + (d / 30.0).limit_length(HAND_MAX)

func _press(what: String, finger: int) -> void:
	match what:
		"THROW":
			if (aim - pos).length() < 2.5:
				aim = pos + face * 6.0
			throw_end()
		"GRAB": grab()
		"FOLD": fold()
		"LOCK": _locked = not _locked
		"RESET": reset()
		"THICK": set_thick((thick + 1) % THICK.size())
		_: _held_keys[finger] = what

func _draw_pad() -> void:
	var font := ThemeDB.fallback_font
	for i in BUTTONS.size():
		var r := _button_rect(i)
		var text: String = "SWING" if BUTTONS[i] == "THROW" and folded else BUTTONS[i]
		var on: bool = BUTTONS[i] in _held_keys.values() or (BUTTONS[i] == "LOCK" and _locked)
		_pad.draw_rect(r, Color(1, 0.75, 0.2, 0.55) if on else Color(0, 0, 0, 0.45))
		_pad.draw_string(font, r.position + Vector2(0, 50), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22)
	if _stick >= 0:
		_pad.draw_circle(_stick_at, 60.0, Color(1, 1, 1, 0.12))
		_pad.draw_circle(_stick_at + move * 60.0, 24.0, Color(1, 1, 1, 0.35))

func _process(delta: float) -> void:
	if not auto:
		if touch:
			reel_home = "HOME" in _held_keys.values()
			reel_line = "PULL" in _held_keys.values()
			lock = _locked
			if _look < 0 and move.length() > 0.2:
				aim = pos + move * 4.0
			_pad.queue_redraw()
		else:
			var k := func(code: Key) -> float: return 1.0 if Input.is_physical_key_pressed(code) else 0.0
			move = Vector2(k.call(KEY_D) - k.call(KEY_A), k.call(KEY_S) - k.call(KEY_W))
			reel_home = Input.is_physical_key_pressed(KEY_R)
			lock = Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_SPACE)
			reel_line = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			var m := get_viewport().get_mouse_position()
			var o := camera.project_ray_origin(m)
			var d := camera.project_ray_normal(m)
			if d.y < -0.05:
				var hit := o + d * ((1.0 - o.y) / d.y)
				aim = Vector2(hit.x, hit.z)
		sim(delta)
	_draw_all(delta)

func _draw_all(delta: float) -> void:
	robot.position = Vector3(pos.x, 0, pos.y)
	robot.rotation.y = atan2(-face.x, -face.y)
	_drum.rotation.y = cable.length() * 2.0
	_draw_rope(_cable_mm, cable)
	_draw_end()
	_tip.visible = not folded
	_tip.position = line.p[line.p.size() - 1]
	_tip.scale = Vector3.ONE * (0.7 + sqrt(tune.weight[1]) * 0.16)
	for b in barrels:
		b.node.position = Vector3(b.p.x, 0.55, b.p.y)
	var target := Vector3(pos.x, 0, pos.y - 0.5)
	camera.position = camera.position.lerp(target + VIEW, minf(1.0, delta * 6.0))
	camera.look_at(camera.position - VIEW)
	_info.text = "Cable out %.1f of %.0f m   stretch %.1f%%   rope physics %.1f ms a frame   %d fps\n" % [
		cable.length(), tune.max[1], stretch, solve_ms, Engine.get_frames_per_second()]
	if touch:
		_info.text += "Cable thickness %d of 5 (THICK button changes it)\n" % (thick + 1)
		_info.text += "Left thumb walks, right thumb aims and swings. Turn the phone sideways."
	else:
		_info.text += "Cable thickness %d of 5 (keys 1 to 5)\n" % (thick + 1)
		_info.text += "WASD move   mouse aim and swing   left click throw   right hold pull back   wheel line length\nF fold into baton (click swings)   E hook/drop a barrel   Q hold winch lock   R hold winch home   Tab tuning   Backspace reset"

# Everything from the backpack round to the hand, then what comes out of the hand: all one
# mesh at one thickness, so it reads as the same cable.
func _draw_end() -> void:
	var back := _back()
	var hand := _hand()
	var side := Vector3(-face.y, 0, face.x)
	var bulge := Vector3(pos.x, 0.8, pos.y) + side * 0.75
	var spots := PackedVector3Array()
	for i in 9:
		var t := i / 8.0
		spots.append(back.lerp(bulge, t).lerp(bulge.lerp(hand, t), t))
	_cylinders(_line_mm, spots, 0)
	var k := spots.size() - 1
	if folded:
		var c := club.p
		var half := c.size() / 2
		k = _cylinders(_line_mm, c.slice(0, half), k)
		k = _cylinders(_line_mm, PackedVector3Array([c[half - 1], c[half]]), k)
		k = _cylinders(_line_mm, c.slice(half), k)
		_line_mm.visible_instance_count = k
	else:
		_draw_rope(_line_mm, line, k)

func _cylinders(mm: MultiMesh, spots: PackedVector3Array, from: int) -> int:
	for i in spots.size() - 1:
		if from >= mm.instance_count:
			break
		var a := spots[i]
		var d := spots[i + 1] - a
		var far := maxf(d.length(), 0.005)
		d /= far
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		mm.set_instance_transform(from, Transform3D(Basis(x, d * far * 1.15, -d.cross(x)), a + d * far * 0.5))
		from += 1
	return from

# Smooth the chain into a round cable with two short tubes per link.
func _draw_rope(mm: MultiMesh, r: RefCounted, from := 0) -> void:
	var p: PackedVector3Array = r.p
	var n := p.size()
	var spots := PackedVector3Array()
	for i in n - 1:
		spots.append(p[i])
		if not phone:
			var a := p[maxi(0, i - 1)]
			var d := p[mini(n - 1, i + 2)]
			spots.append((p[i] + p[i + 1]) * 0.5625 - (a + d) * 0.0625)
	spots.append(p[n - 1])
	mm.visible_instance_count = _cylinders(mm, spots, from)

# ---------------- building ----------------

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	# Plain flat colour: no lighting to work out, which is much cheaper on a phone.
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _mesh(parent: Node, mesh: Mesh, c: Color, at: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = _mat(c)
	n.position = at
	parent.add_child(n)
	return n

func _block(parent: Node, size: Vector3, c: Color, at: Vector3) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(parent, b, c, at)

func _tube(parent: Node, radius: float, height: float, c: Color, at: Vector3) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 10
	m.rings = 1
	return _mesh(parent, m, c, at)

func _wall(x: float, z: float, w: float, d: float, top: float) -> void:
	boxes.append([Rect2(x, z, w, d), top])
	_block(self, Vector3(w, top, d), Color(0.4, 0.42, 0.47), Vector3(x + w / 2, top / 2, z + d / 2))
	# A lighter lid, so the shape reads without lighting.
	_block(self, Vector3(w, 0.05, d), Color(0.6, 0.62, 0.68), Vector3(x + w / 2, top + 0.02, z + d / 2))

func _many(count: int, c: Color) -> MultiMesh:
	var m := CylinderMesh.new()
	m.top_radius = THICK[thick]
	m.bottom_radius = THICK[thick]
	m.height = 1.0
	m.radial_segments = 4 if phone else 6
	m.rings = 1
	m.material = _mat(c)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = count
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 15, 80))
	add_child(n)
	return mm

func _room() -> void:
	# Phone screens have far more dots than a plain test needs.
	if phone:
		get_viewport().scaling_3d_scale = 0.5
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.09, 0.11)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	camera = Camera3D.new()
	camera.fov = 48
	camera.position = Vector3(0, 0, 8) + VIEW
	add_child(camera)
	_block(self, Vector3(HALF.x * 2, 0.2, HALF.y * 2), Color(0.3, 0.31, 0.33), Vector3(0, -0.1, 0))
	# Posts to loop round, walls to snag on, a low block the cable can drape over.
	for at in [Vector2(-6, 4), Vector2(-10, -1), Vector2(-4, -3)]:
		boxes.append([Rect2(at - Vector2(0.3, 0.3), Vector2(0.6, 0.6)), 1.8])
		_tube(self, 0.38, 1.8, Color(0.75, 0.6, 0.2), Vector3(at.x, 0.9, at.y))
	_wall(-3, 2.0, 6, 0.7, 1.6)
	_wall(8, -4, 0.7, 6, 2.0)
	_wall(3, -4.5, 3, 1.5, 0.5)
	_wall(-15, 5, 4, 0.7, 2.0)

	_drum = _tube(self, 0.75, 0.6, Color(0.9, 0.55, 0.1), Vector3(BASE.x, 0.3, BASE.z + 0.2))
	_block(_drum, Vector3(1.3, 0.05, 0.15), Color(0.2, 0.15, 0.1), Vector3(0, 0.32, 0))

	for i in 4:
		var n := _tube(self, 0.42, 1.1, Color(0.65, 0.22, 0.16), Vector3.ZERO)
		barrels.append({"p": Vector2.ZERO, "v": Vector2.ZERO, "node": n})

	_cable_mm = _many(600, Color(0.025, 0.025, 0.03))
	_line_mm = _many(120, Color(0.025, 0.025, 0.03))

	robot = Node3D.new()
	add_child(robot)
	_block(robot, Vector3(0.7, 0.8, 0.5), Color(0.6, 0.65, 0.72), Vector3(0, 0.9, 0))
	_block(robot, Vector3(0.4, 0.3, 0.35), Color(0.45, 0.5, 0.56), Vector3(0, 1.5, -0.05))
	_block(robot, Vector3(0.28, 0.08, 0.05), Color(1.0, 0.75, 0.2), Vector3(0, 1.52, -0.24))
	_block(robot, Vector3(0.55, 0.55, 0.3), Color(0.25, 0.27, 0.3), Vector3(0, 1.0, 0.4))
	for x in [-0.22, 0.22]:
		_block(robot, Vector3(0.2, 0.5, 0.25), Color(0.35, 0.38, 0.43), Vector3(x, 0.25, 0))
	_block(robot, Vector3(0.16, 0.16, 0.6), Color(0.5, 0.55, 0.62), Vector3(0.28, 1.15, -0.4))
	var ball := SphereMesh.new()
	ball.radial_segments = 10
	ball.rings = 5
	ball.radius = 0.16
	ball.height = 0.32
	_tip = _mesh(self, ball, Color(1.0, 0.7, 0.15), Vector3.ZERO)

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_info = Label.new()
	_info.position = Vector2(12, 8)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 5)
	layer.add_child(_info)
	_pad = Control.new()
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.visible = false
	_pad.draw.connect(_draw_pad)
	layer.add_child(_pad)
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.position.y = 90
	_panel.visible = false
	layer.add_child(_panel)
	var list := VBoxContainer.new()
	_panel.add_child(list)
	for key in tune:
		var t: Array = tune[key]
		var label := Label.new()
		label.text = "%s: %s" % [t[0], str(snappedf(t[1], t[2]))]
		list.add_child(label)
		var s := HSlider.new()
		s.custom_minimum_size = Vector2(240, 16)
		s.min_value = t[3]
		s.max_value = t[4]
		s.step = t[2]
		s.value = t[1]
		s.focus_mode = Control.FOCUS_NONE
		s.value_changed.connect(func(v: float) -> void:
			t[1] = v
			label.text = "%s: %s" % [t[0], str(snappedf(v, t[2]))])
		list.add_child(s)
