extends Node3D
# Melee lab: try the club combos on some practice robots. Built for a phone as well as a PC.
const Robot := preload("res://robot_body.gd")
const Club := preload("res://club.gd")
const Combo := preload("res://combo.gd")
const Sfx := preload("res://sfx.gd")
const ARENA := 6.5
const SPOTS := [Vector2(0, 2.04), Vector2(1.44, 1.27), Vector2(-1.44, 1.27), Vector2(0.34, 3.4), Vector2(-2.04, -0.51), Vector2(2.04, -0.68)]
# What "SHOW ALL" plays: a title starts a fresh group, the rest are presses.
const SHOW := [
	["Mash HIT: diagonal cuts, one way then the other"], ["l"], ["l"], ["l"], ["l"], ["l"], ["l"], ["l"], ["l"],
	["HIT, HIT, HIT, HEAVY: rising uppercut, then the leaping smash"], ["l"], ["l"], ["l"], ["h"], ["h"],
	["Heavy, held to charge"], ["h", 1.0],
	["Light, light, HEAVY held: whirlwind"], ["l"], ["l"], ["h", 1.3],
	["Light, HEAVY: ram, then light"], ["l"], ["h"], ["l"],
	["Dash, then light: lunge"], ["dash"],
	["Jump, then light: dive slam"], ["jump"], ["l"]]
# The video of the mashed hits: real speed, half speed, then the game's camera.
const FILM := [
	["Mashing HIT"], ["l"], ["l"], ["l"], ["l"], ["l"], ["l"], ["l"], ["l"],
	["Half speed"], ["l"], ["l"], ["l"], ["l"],
	["Game camera"], ["l"], ["l"], ["l"], ["l"], ["l"], ["l"], ["l"], ["l"]]

var robot: Node3D
var club: Node3D
var combo := Combo.new()
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var face := 0.0
var camera: Camera3D
var close_view := false
var slow := false
var freeze := 0.0
var shake := 0.0
var dummies := []
var struck := []
var show_at := -1
var show_wait := 0.0
var show_hold := 0.0
# Set from the command line to record a video: play FILM, then quit.
var filming := false
var _look := Vector3.ZERO
var _cam_yaw := 0.6
var _move_label: Label
var _hint: Label
var _stick_from := Vector2.ZERO
var _stick := Vector2.ZERO
var _stick_id := -1
var _press := {}
var _down := {}
var _buttons := {}
var _sparks: Array = []
var _spark_mat := Club.paint(Color(1, 0.7, 0.3), 0, 1, Color(1.0, 0.65, 0.25), 3.0)
var sfx: Node
var _swung := false
var _key: OmniLight3D

func _ready() -> void:
	sfx = Sfx.new()
	add_child(sfx)
	_room()
	robot = Robot.make(false)
	add_child(robot)
	robot.mat.set_shader_parameter("edge", 0.75)
	robot.set_hand("fist")
	club = Club.new()
	add_child(club)
	for at in SPOTS:
		_dummy(at)
	# A soft lamp that goes with you, so the whole body can be read.
	_key = OmniLight3D.new()
	_key.light_color = Color(0.85, 0.9, 1.0)
	_key.light_energy = 1.6
	_key.omni_range = 5.5
	add_child(_key)
	camera = Camera3D.new()
	camera.fov = 38.0
	add_child(camera)
	camera.current = true
	_ui()
	if "film" in OS.get_cmdline_user_args():
		filming = true
		close_view = true
		for id in _buttons:
			_buttons[id].hide()
		_start_show()

func _room() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.018, 0.022)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.4, 0.5)
	env.ambient_light_energy = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.light_color = Color(0.9, 0.92, 1.0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	var floor_ := Club.paint(Color(0.16, 0.17, 0.18), 0.1, 0.85)
	var line := Club.paint(Color(0.07, 0.075, 0.08), 0.1, 0.9)
	var wall := Club.paint(Color(0.12, 0.12, 0.13), 0.2, 0.8)
	Club.block(self, Vector3(40, 0.2, 40), floor_, Vector3(0, -0.1, 0))
	for i in range(-12, 13):
		Club.block(self, Vector3(0.04, 0.005, 40), line, Vector3(i * 1.5, 0.003, 0))
		Club.block(self, Vector3(40, 0.005, 0.04), line, Vector3(0, 0.003, i * 1.5))
	for spot in [Vector3(-8, 0, -6), Vector3(8, 0, -6), Vector3(-8, 0, 7), Vector3(8, 0, 7)]:
		Club.block(self, Vector3(1.2, 3.0, 1.2), wall, spot + Vector3(0, 1.5, 0))
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.6, 0.3)
		lamp.light_energy = 2.0
		lamp.omni_range = 9.0
		lamp.position = spot * 0.75 + Vector3(0, 2.2, 0)
		add_child(lamp)

func _dummy(at: Vector2) -> void:
	var body: Node3D = Robot.make(true)
	add_child(body)
	body.rope_on = false
	body.set_hand("fist")
	var tones := PackedColorArray()
	for i in Robot.PALETTE.size():
		var c := Color(Robot.PALETTE[i][0])
		tones.append(Color(c.r * 1.25, c.g * 0.55, c.b * 0.45) if i != 6 else Color(1.0, 0.15, 0.08))
	while tones.size() < 16:
		tones.append(tones[tones.size() - 1])
	body.mat.set_shader_parameter("colors", tones)
	body.scale = Vector3.ONE * 0.9
	dummies.append({"body": body, "home": at, "pos": at, "vel": Vector2.ZERO, "y": 0.0, "vy": 0.0, "down": 0.0, "hurt": 0.0, "tip": Vector2.ZERO, "idle": 0.0})

# ---------------- input ----------------

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_move_label = Label.new()
	_move_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_move_label.offset_top = 76
	_move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_move_label.add_theme_font_size_override("font_size", 40)
	layer.add_child(_move_label)
	_hint = Label.new()
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_top = -44
	_hint.offset_left = 16
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.modulate = Color(1, 1, 1, 0.6)
	_hint.text = "Drag left side to move   |   PC: WASD, J or click = hit, K or right click = heavy, Space jump, Shift dash, 1 show all, V view, T slow"
	layer.add_child(_hint)
	_button(layer, "hit", "HIT", Vector2(-190, -200), Vector2(160, 160), Control.PRESET_BOTTOM_RIGHT)
	_button(layer, "heavy", "HEAVY", Vector2(-370, -170), Vector2(160, 130), Control.PRESET_BOTTOM_RIGHT)
	_button(layer, "jump", "JUMP", Vector2(-170, -340), Vector2(140, 110), Control.PRESET_BOTTOM_RIGHT)
	_button(layer, "dash", "DASH", Vector2(-340, -310), Vector2(140, 110), Control.PRESET_BOTTOM_RIGHT)
	_button(layer, "show", "SHOW ALL", Vector2(16, 12), Vector2(190, 60), Control.PRESET_TOP_LEFT)
	_button(layer, "view", "VIEW", Vector2(-300, 12), Vector2(130, 60), Control.PRESET_TOP_RIGHT)
	_button(layer, "slow", "SLOW", Vector2(-154, 12), Vector2(130, 60), Control.PRESET_TOP_RIGHT)

func _button(layer: Node, id: String, text: String, at: Vector2, size: Vector2, corner: int) -> void:
	var b := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.12, 0.15, 0.65)
	style.border_color = Color(1.0, 0.6, 0.25, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	b.add_theme_stylebox_override("panel", style)
	b.set_anchors_preset(corner)
	b.offset_left = at.x
	b.offset_top = at.y
	b.offset_right = at.x + size.x
	b.offset_bottom = at.y + size.y
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 28)
	b.add_child(l)
	layer.add_child(b)
	_buttons[id] = b

func _tap(id: String) -> void:
	match id:
		"show":
			if show_at >= 0:
				show_at = -1
			else:
				_start_show()
		"view":
			close_view = not close_view
		"slow":
			slow = not slow
		_:
			show_at = -1
			_press[id] = true

func _input(event: InputEvent) -> void:
	# Touches drive the buttons and stick; the mouse a phone fakes from them is ignored.
	if event is InputEventScreenTouch:
		if event.pressed:
			for id in _buttons:
				if _buttons[id].get_global_rect().has_point(event.position):
					_down[event.index] = id
					_tap(id)
					return
			if event.position.x < get_viewport().get_visible_rect().size.x * 0.5:
				_stick_id = event.index
				_stick_from = event.position
				_stick = Vector2.ZERO
		else:
			_down.erase(event.index)
			if event.index == _stick_id:
				_stick_id = -1
				_stick = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == _stick_id:
		_stick = ((event.position - _stick_from) / 90.0).limit_length(1.0)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var id := ""
		for name in _buttons:
			if _buttons[name].get_global_rect().has_point(event.position):
				id = name
		if id == "":
			id = "heavy" if event.button_index == MOUSE_BUTTON_RIGHT else "hit"
		if event.button_index > MOUSE_BUTTON_RIGHT:
			return
		if event.pressed:
			_down["mouse%d" % event.button_index] = id
			_tap(id)
		else:
			_down.erase("mouse%d" % event.button_index)
	elif event is InputEventKey and not event.echo:
		var id: String = {KEY_J: "hit", KEY_K: "heavy", KEY_SPACE: "jump", KEY_SHIFT: "dash", KEY_1: "show", KEY_V: "view", KEY_T: "slow"}.get(event.physical_keycode, "")
		if id == "":
			return
		if event.pressed:
			_down["key" + id] = id
			_tap(id)
		else:
			_down.erase("key" + id)

# Where the player wants to go, on the floor, as the camera sees it.
func _wish() -> Vector2:
	var s := _stick
	if Input.is_physical_key_pressed(KEY_A): s.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): s.x += 1.0
	if Input.is_physical_key_pressed(KEY_W): s.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S): s.y += 1.0
	s = s.limit_length(1.0)
	var right := camera.global_transform.basis.x
	var back := camera.global_transform.basis.z
	return Vector2(right.x, right.z).normalized() * s.x + Vector2(back.x, back.z).normalized() * s.y

# ---------------- the show ----------------

func _start_show() -> void:
	show_at = 0
	show_wait = 0.0
	show_hold = 0.0

func _fresh() -> void:
	pos = Vector2(0, -0.4)
	vel = Vector2.ZERO
	face = 0.0
	combo.stop()
	club.p.resize(0)
	for d in dummies:
		d.pos = d.home
		d.vel = Vector2.ZERO
		d.down = 0.0
		d.y = 0.0
		d.vy = 0.0
		d.tip = Vector2.ZERO
		d.body.fallen = false

func _run_show(delta: float) -> void:
	show_hold -= delta
	if show_hold > 0.0:
		_down["show"] = "heavy"
	else:
		_down.erase("show")
	if show_wait > 0.0:
		show_wait -= delta
		return
	var list: Array = FILM if filming else SHOW
	if show_at >= list.size():
		if combo.busy():
			return
		show_at = -1
		_hint.text = ""
		if filming:
			get_tree().quit()
		return
	var step: Array = list[show_at]
	if String(step[0]).length() > 4:
		if combo.busy():
			return
		_fresh()
		_hint.text = String(step[0])
		if filming:
			slow = step[0] == "Half speed"
			close_view = step[0] != "Game camera"
		show_wait = 0.6
		show_at += 1
		return
	# Press just before the last move can be cancelled, as a player would.
	var ready_ := combo.ready_for_more() and (combo.move != "jump" or combo.t > 0.22)
	if not ready_:
		return
	var id: String = step[0]
	_press["hit" if id == "l" else ("heavy" if id == "h" else id)] = true
	if step.size() > 1:
		show_hold = step[1]
	show_at += 1

# ---------------- every frame ----------------

func _process(real: float) -> void:
	real = minf(real, 0.05)
	if show_at >= 0:
		_run_show(real)
	var delta := real * (0.3 if slow else 1.0)
	if freeze > 0.0:
		freeze -= real
		delta = 0.0
	if delta > 0.0:
		_play(delta)
		_dummies(delta)
	_effects(delta)
	_camera(real)

func _play(delta: float) -> void:
	var wish := _wish() if show_at < 0 else Vector2.ZERO
	var held: bool = "heavy" in _down.values()
	# Stay on guard for a moment after a blow, unless walking off.
	combo.hold_guard = 0.0 if wish.length() > 0.2 else 0.9
	var ev := combo.step(delta, _press.has("hit"), _press.has("heavy"), held, _press.has("jump"), _press.has("dash"))
	_press.clear()
	if ev.started != "":
		struck = []
		var want := Vector2(sin(face), cos(face)) if wish.length() < 0.2 else wish.normalized()
		# Turn to whoever is nearest the way you are pushing.
		var best := 1.9
		for d in dummies:
			var to: Vector2 = d.pos - pos
			if d.down <= 0.0 and to.length() < 4.5:
				var score := absf(want.angle_to(to)) + to.length() * 0.15
				if score < best:
					best = score
					face = atan2(to.x, to.y)
		if best >= 1.9:
			face = atan2(want.x, want.y)
		_move_label.text = combo.title()
		_swung = false
		if combo.move == "heavy" or combo.move == "whirl":
			sfx.play("servo", -8.0, 0.7)
	elif combo.move == "":
		_move_label.text = ""
	if ev.again:
		struck = []
		_swung = false
	if ev.hit and not _swung:
		_swung = true
		if ev.kind == "jab":
			# The muzzle is driven home: a burst off the end of the gun.
			_burst(robot.muzzle().origin, Vector3(sin(face), 0.1, cos(face)), 7)
		sfx.play("dash", -4.0, 0.6 if ev.kind in ["slam", "spin"] else 0.9)
	var ahead := Vector2(sin(face), cos(face))
	if combo.busy():
		vel = vel.move_toward(wish * 1.2 if combo.move == "jump" else Vector2.ZERO, delta * 40.0)
	else:
		vel = vel.move_toward(wish * 5.0, delta * 40.0)
		if wish.length() > 0.2:
			face = lerp_angle(face, atan2(wish.x, wish.y), 1.0 - exp(-delta * 12.0))
	var step: float = ev.travel
	# A thrust or a swing stops short of walking through someone; a ram carries on into them.
	if ev.kind != "ram":
		for d in dummies:
			var to: Vector2 = d.pos - pos
			if d.down <= 0.0 and d.y < 0.3 and absf(ahead.angle_to(to)) < 0.7:
				step = minf(step, maxf(0.0, to.length() - 0.8))
	pos = (pos + vel * delta + ahead * step).limit_length(ARENA)
	for d in dummies:
		var away: Vector2 = pos - d.pos
		if d.down <= 0.0 and d.y < 0.3 and combo.lift() < 0.3 and away.length() < 0.7 and away.length() > 0.01:
			pos = d.pos + away.normalized() * 0.7
	robot.position = Vector3(pos.x, combo.lift(), pos.y)
	robot.rope_radius = Club.THICK / Robot.SIZE
	var aim := Vector2(sin(face), cos(face))
	# A walk away from an attack drops it sooner.
	if not combo.busy() and wish.length() > 0.2:
		combo.weight = move_toward(combo.weight, 0.0, delta * 8.0)
	robot.drive(delta, vel, aim, {"rig": combo.rig(), "rig_w": combo.weight, "face": face, "air": false})

	# The club follows the fist, and points where the move says, or trails low when walking.
	var grip: Vector3 = robot.hand().origin
	var loose: Vector3 = Vector3(aim.x * 0.75 - aim.y * 0.35, -0.55, aim.y * 0.75 + aim.x * 0.35).normalized()
	var dir := loose
	if combo.weight > 0.01:
		var swung := Robot.club_dir(combo.rig(), robot.model.global_rotation.y)
		dir = loose.slerp(swung, combo.weight) if loose.dot(swung) > -0.99 else swung
	club.drive(delta, grip, dir, ev.hit, combo.charge)
	if ev.hit:
		_hit(ev, ahead)
	if ev.slam:
		var end: Vector3 = club.tip()
		var at := Vector2(end.x, end.z)
		_ring(Vector3(at.x, 0.06, at.y), 2.0 + combo.charge)
		sfx.play("boom", -4.0, 1.4)
		sfx.play("crumble", -6.0, 0.9)
		shake = 0.22
		freeze = 0.07
		for d in dummies:
			if not d in struck and d.pos.distance_to(at) < 1.7 + 0.6 * combo.charge:
				_strike(d, ev, (d.pos - at).normalized(), Vector3(d.pos.x, 0.8, d.pos.y))

func _hit(ev: Dictionary, ahead: Vector2) -> void:
	for d in dummies:
		if d in struck:
			continue
		var at: Vector2 = d.pos
		if ev.kind == "jab":
			if pos.distance_to(at) < 1.7 and absf(ahead.angle_to(at - pos)) < 0.6:
				_strike(d, ev, ahead, Vector3(at.x, 1.1, at.y))
			continue
		if ev.kind == "ram":
			if pos.distance_to(at) < 0.95:
				_strike(d, ev, (at - pos).normalized() * 0.5 + ahead, Vector3(at.x, 1.0, at.y))
			continue
		# Anything the moving cable sweeps through.
		for i in range(3, Club.N - 3):
			if club.p[i].y > 2.4 or club.v[i].length() < 2.5:
				continue
			var now := Vector2(club.p[i].x, club.p[i].z)
			var near := Geometry2D.get_closest_point_to_segment(at, Vector2(club.was[i].x, club.was[i].z), now)
			if near.distance_to(at) < 0.5:
				var way: Vector2 = Vector2(club.v[i].x, club.v[i].z).normalized() * 0.6 + (at - pos).normalized()
				_strike(d, ev, way, Vector3(near.x, clampf(club.p[i].y, 0.6, 1.3), near.y))
				break

func _strike(d: Dictionary, ev: Dictionary, way: Vector2, at: Vector3) -> void:
	struck.append(d)
	way = way.normalized()
	var heavy: bool = ev.kind in ["slam", "launch", "ram"] or combo.charge > 0.5
	d.vel = way * float(ev.shove)
	d.tip = way
	d.hurt = 0.18
	d.idle = 0.0
	if ev.kind == "launch":
		d.vy = 6.5
	elif ev.kind in ["slam", "spin", "ram"]:
		d.down = 1.5
		d.vy = maxf(d.vy, 2.5)
	if heavy or struck.size() == 1:
		freeze = maxf(freeze, 0.09 if heavy else 0.035)
	shake = maxf(shake, 0.16 if heavy else 0.08)
	_burst(at, Vector3(way.x, 0.4, way.y), 14 if heavy else 9)
	sfx.play("clank", -2.0, 0.55 if heavy else 0.75, 0.1)
	sfx.play("boom", -12.0, 2.0, 0.1)

func _dummies(delta: float) -> void:
	for d in dummies:
		d.idle += delta
		d.hurt = maxf(0.0, d.hurt - delta)
		d.pos = (d.pos + d.vel * delta).limit_length(ARENA)
		d.vel = d.vel.move_toward(Vector2.ZERO, delta * (6.0 if d.y > 0.05 else 22.0))
		d.vy -= 18.0 * delta
		d.y = maxf(0.0, d.y + d.vy * delta)
		if d.y <= 0.0:
			d.vy = 0.0
		d.down = maxf(0.0, d.down - delta)
		d.tip = d.tip.move_toward(Vector2.ZERO, delta * 3.0)
		# Left alone, they walk back to their places.
		var walk := Vector2.ZERO
		if show_at < 0 and d.idle > 2.5 and d.down <= 0.0 and d.pos.distance_to(d.home) > 0.2:
			walk = (d.home - d.pos).normalized() * 1.6
			d.pos += walk * delta
		var body: Node3D = d.body
		body.fallen = d.down > 0.0
		var look: Vector2 = (pos - d.pos).normalized()
		body.position = Vector3(d.pos.x, d.y, d.pos.y)
		# Rocked back by the blow.
		var lean := Vector3(d.tip.y, 0, -d.tip.x)
		body.basis = (Basis(lean.normalized(), lean.length() * 0.45) if lean.length() > 0.01 else Basis()).scaled(Vector3.ONE * 0.9)
		body.drive(delta, walk, look, {})
		body.hurt(Color(1.0, 0.75, 0.5) * (d.hurt * 2.2))

# ---------------- effects and camera ----------------

func _burst(at: Vector3, way: Vector3, count: int) -> void:
	for i in count:
		var spark := Club.block(self, Vector3(0.022, 0.022, 0.16), _spark_mat, at)
		var v := (way.normalized() + Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1)) * 0.8) * randf_range(3.0, 8.0)
		_sparks.append({"n": spark, "v": v, "left": randf_range(0.15, 0.35), "fall": 14.0})
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color(1.0, 0.75, 0.45)
	light.light_energy = 3.0
	light.omni_range = 4.0
	add_child(light)
	_sparks.append({"n": light, "v": Vector3.ZERO, "left": 0.08, "fall": 0.0})

func _ring(at: Vector3, size: float) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.9
	mesh.outer_radius = 1.0
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = Club.paint(Color(1, 0.6, 0.25), 0, 1, Color(1.0, 0.55, 0.2), 2.0)
	ring.position = at
	ring.scale = Vector3(0.2, 0.1, 0.2)
	add_child(ring)
	_sparks.append({"n": ring, "v": Vector3.ZERO, "left": 0.28, "fall": 0.0, "grow": size * 4.0})
	_burst(at + Vector3.UP * 0.1, Vector3.UP, 16)

func _effects(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		var s: Dictionary = _sparks[i]
		s.left -= delta
		s.v.y -= s.fall * delta
		s.n.position += s.v * delta
		if s.has("grow"):
			s.n.scale += Vector3(s.grow, 0, s.grow) * delta
		elif s.v.length() > 0.5:
			s.n.basis = Basis.looking_at(s.v.normalized(), Vector3.UP if absf(s.v.normalized().y) < 0.95 else Vector3.RIGHT)
		if s.left <= 0.0:
			s.n.queue_free()
			_sparks.remove_at(i)

func _camera(real: float) -> void:
	shake = maxf(0.0, shake - real * 0.9)
	var target := Vector3(pos.x, 0.9 + combo.lift() * 0.6, pos.y)
	_look = _look.lerp(target, 1.0 - exp(-real * 7.0))
	var yaw := deg_to_rad(35.0)
	var tilt := deg_to_rad(52.0)
	var far := 10.5
	if close_view:
		# Off to the front and side, so the whole body can be read.
		yaw = _cam_yaw
		tilt = deg_to_rad(27.0)
		far = 6.4 + combo.lift() * 1.6
		_cam_yaw = lerp_angle(_cam_yaw, face - deg_to_rad(28.0 if filming else 62.0), 1.0 - exp(-real * 2.0))
	# A narrow phone screen needs to stand further back.
	var size := get_viewport().get_visible_rect().size
	far *= maxf(1.0, 1.6 / maxf(0.5, size.x / size.y))
	var off := Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt)) * far
	camera.position = _look + off + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.35
	camera.basis = Basis.looking_at(-off, Vector3.UP)
	_key.position = Vector3(pos.x, 2.6, pos.y) + Vector3(off.x, 0, off.z).normalized() * 1.6
