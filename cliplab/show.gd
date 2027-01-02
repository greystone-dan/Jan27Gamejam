extends Node3D
# Three loops hooked to his belt, step by step. Drag to turn him, pinch or wheel to come closer.
#   -- held=1 play                start with that many loops clipped, and play
#   -- shots=/tmp/x every=0.5     a picture every half second (needs --fixed-fps 60)
#   -- jumps=0.07 play / monkey=/tmp/m    checks: cables that jump between frames, and random presses
const Arm := preload("clip_arm.gd")
const Robot := preload("robot_body.gd")
const POSTS := [Vector3(1.15, 0, 2.15), Vector3(0.0, 0, 2.55), Vector3(-1.15, 0, 2.15)]
const HIGH := 0.72
# The fist beside a clip, and where it rests: Y along the cable, pointing to his left.
const STEPS := ["ready", "throw", "clip", "grab", "feed"]
const WORDS := {
	"ready": ["Ready to throw", "Base, back, right arm, left hand, chest, head."],
	"throw": ["1. Throw", "The loop catches the object."],
	"clip": ["2. Hook it on his belt", "Hook %d shuts on the loop. The belt holds it now, not his hands."],
	"grab": ["3. Left hand grabs behind", "It lets go, takes the cable behind the hook and pulls more through the right arm, off the back reel."],
	"feed": ["Ready again", "Back, right arm, left hand, hook, object, hook, chest, head."],
	"feed_more": ["Ready again", "Left hand, hook, object %d, hook, object %d, hook, chest, head."],
	"end": ["Three hooked, one in hand", "Each new loop joins just before the last. The last one on comes off first."]}

var arm: Node3D
var robot: Node3D
var k := 0                       # which loop we are on
var step := 0
var s := 0.0                     # seconds into this step
var done := false                # this step has finished moving
var playing := false
var slow := false
var wait := 0.0
var camera: Camera3D
var turn := 0.45
var tilt := 0.16
var far := 3.3
var look := Vector3(0, 0.85, 0.25)
var hands_on := 0.0              # the person turned the camera
var _args := {}
var _face := 0.0
var _turning := 0.0
var _from := Vector3.ZERO
var _flown := 0.0
var _was := ""
var _caught := 0.0
var _handed := false
var _f := 0
var _clock := 0.0
var _touch := {}
var _big: Label
var _small: Label
var _text: VBoxContainer
var _tags: Array = []
var _last: Array = []
var _count: Label
var _ui := {}
var _bar: Control

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var b := a.split("=")
		_args[b[0]] = b[1] if b.size() > 1 else "1"
	for a in OS.get_environment("W").split(",", false):
		var b := a.split(":")
		_args[b[0]] = b[1] if b.size() > 1 else "1"
	_room()
	robot = Robot.make(false, true)
	add_child(robot)
	arm = Arm.on(robot)
	arm.base = Vector3(-0.6, 0.16, -2.6)
	for q in POSTS:
		arm.posts.append(_post(q))
	camera = Camera3D.new()
	camera.near = 0.05
	add_child(camera)
	_make_ui()
	get_window().size_changed.connect(_fit)
	_fit()
	for i in 60:
		_hands("ready", 1.0)
		robot.drive(0.02, Vector2.ZERO, Vector2(0, 1), arm.pose(0.0))
		arm.drive(0.02)
	_jump(int(_args.get("held", "0")))
	playing = _args.has("play") or _args.has("shots")
	if _args.has("step"):
		step = STEPS.find(_args.step)
	_camera(1.0)
	if _args.has("reel"):
		playing = true
		for id in _ui:
			_ui[id].hide()
		if _args.has("rough"):
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED

func _post(at: Vector3) -> Node3D:
	var iron := _paint(Color(0.16, 0.155, 0.15), 0.6, 0.5)
	var rust := _paint(Color(0.30, 0.13, 0.055), 0.25, 0.75)
	_wheel(at + Vector3(0, 0.03, 0), 0.24, 0.06, iron)
	_wheel(at + Vector3(0, 0.45, 0), 0.062, 0.9, rust)
	_wheel(at + Vector3(0, HIGH - 0.10, 0), 0.11, 0.03, iron)
	_wheel(at + Vector3(0, 0.91, 0), 0.10, 0.05, iron)
	var n := Node3D.new()
	add_child(n)
	n.position = at + Vector3(0, HIGH, 0)
	return n

func _paint(c: Color, metal := 0.0, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

func _wheel(at: Vector3, r: float, tall: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = tall
	mesh.radial_segments = 32
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = at
	add_child(n)

func _room() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.18, 0.205)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.60, 0.66, 0.74)
	env.ambient_light_energy = 1.35
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.3
	env.fog_enabled = true
	env.fog_light_color = env.background_color
	env.fog_density = 0.025
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for l in [[Vector3(-0.9, -0.7, 0), Color(1, 0.95, 0.88), 2.6, true], [Vector3(-0.45, 2.5, 0), Color(0.72, 0.85, 1.0), 1.6, false], [Vector3(-0.2, 0.5, 0), Color(1, 0.9, 0.8), 0.8, false]]:
		var d := DirectionalLight3D.new()
		d.rotation = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		d.shadow_enabled = l[3]
		d.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		d.directional_shadow_max_distance = 9.0
		add_child(d)
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	_wheel(Vector3(-0.6, 0.06, -2.6), 0.16, 0.12, _paint(Color(0.16, 0.155, 0.15), 0.6, 0.5))
	floor_.mesh = plane
	var ground := _paint(Color(0.10, 0.11, 0.125), 0.0, 1.0)
	ground.metallic_specular = 0.0
	floor_.material_override = ground
	add_child(floor_)

# ---------------- the steps ----------------

func _name() -> String:
	return "end" if k >= 3 else STEPS[step]

func _jump(n: int) -> void:
	k = clampi(n, 0, 3)
	step = 0
	s = 0.0
	done = false
	wait = 0.0
	arm.set_held(k)
	_was = ""
	_caught = 0.0
	_hands("ready", 1.0)

func _next() -> void:
	if k >= 3:
		return
	var now := _name()
	if now == "feed":
		arm.live()
		k += 1
		step = 0
	else:
		step += 1
	s = 0.0
	done = false
	wait = 0.0
	if _name() == "ready":
		done = k > 0
	_handed = false
	if _name() == "throw":
		_was = ""
		_caught = 0.0

static func _grip(at: Vector3, along: Vector3) -> Transform3D:
	along = along.normalized()
	var x := along.cross(Vector3.BACK)
	x = x.normalized() if x.length() > 0.1 else Vector3.LEFT
	return Transform3D(Basis(x, along, x.cross(along)), at)

# Where both hands want to be, from his hips.
func _hands(what: String, blend: float) -> void:
	var c: Vector3 = Arm.PLACES[mini(k, 2)]
	var r := _grip(Vector3(-0.30, 0.16, 0.46), Vector3(0.75, -0.15, 0.55))
	var l := Vector3(0.20, 0.20, 0.50)
	var hooked := k + (1 if what in ["grab", "feed"] else 0)
	if hooked > 0:
		# High enough to keep the hooks in sight, and over the last one used.
		l = Vector3(Arm.PLACES[mini(hooked, 3) - 1].x * 0.6 + 0.12, 0.40, 0.50)
	var near := _grip(c + Vector3(-0.235, 0.0, 0.16), Vector3(1, -0.06, -0.15))
	var apart := _grip(Vector3(minf(-0.30, c.x - 0.20), c.y - 0.06, 0.46), Vector3(0.9, 0.0, 0.1))
	match what:
		"throw":
			l = Vector3(0.24, 0.26, 0.44)
		"clip":
			r = near
			l = c + Vector3(0.20, 0.03, 0.22)
		"grab":
			r = apart
			# Let go, out to the side, then take the new cable and pull.
			var mid := (r.origin + c) * 0.5 + Vector3(0.05, 0.0, 0.11)
			l = Vector3(0.30, 0.16, 0.46) if s < 0.6 else mid if s < 1.5 else l + Vector3(0.04, 0.02, 0.06)
	arm.right_at = arm.right_at.interpolate_with(r, blend)
	arm.left_at = arm.left_at.lerp(l, blend)

func _do(dt: float) -> void:
	s += dt
	var now := _name()
	_hands(now, 1.0 - exp(-dt * 5.0))
	var aim := 0.0
	arm.grip = "pair"
	_steady()
	match now:
		"ready", "end":
			done = done or s > 0.6
		"throw":
			aim = atan2(POSTS[k].x, POSTS[k].z)
			_throw(dt)
		"clip":
			if arm.action != "posed":
				arm.action = "posed"
			if not _handed:
				arm.phase_ = "dock"
				arm.jaw[k] = smoothstep(0.0, 0.5, s)
				arm.dock = smoothstep(0.5, 1.9, s)
				if s > 2.1:
					arm.hand_over()
					_handed = true
			else:
				arm.jaw[k] = 1.0 - 0.8 * smoothstep(2.1, 2.45, s)
			done = s > 2.7
		"grab":
			arm.drop_l = smoothstep(0.1, 0.7, s)
			arm.slack_l = 1.0 - smoothstep(0.65, 1.3, s)
			arm.took = smoothstep(1.2, 1.5, s)
			arm.laid = smoothstep(1.5, 2.4, s)
			# The reel has pulled the slack through the clip; now it bites.
			arm.jaw[k] = 0.2 * (1.0 - smoothstep(1.3, 1.45, s))
			done = s > 2.7
		"feed":
			arm.fresh = smoothstep(0.1, 1.1, s)
			done = s > 1.4
	_turning = (_turning + (aim * 0.8 - _face) * 30.0 * dt) / pow(1.0 + 5.5 * dt, 2.0)
	_face += _turning * dt
	robot.drive(dt, Vector2.ZERO, Vector2(sin(_face), cos(_face)), arm.pose(_face))
	arm.drive(dt)

# The demo's throw: one speed, gravity, down from above, then the loop is drawn shut round the post.
func _throw(dt: float) -> void:
	var post: Node3D = arm.posts[k]
	if s < 0.3:
		return
	if arm.action == "" and _was == "":
		arm.feel.wave = 0.5
		arm.throw_at(post.global_position, post)
		_was = "draw"
	elif arm.action == "fly":
		if _was != "fly":
			_was = "fly"
			_from = arm._head
			_flown = 0.0
		_flown += dt
		var goal := post.global_position
		var takes := 0.44 + 0.05 * Vector2(goal.x - _from.x, goal.z - _from.z).length()
		var u := minf(1.0, _flown / takes)
		arm.along_way = u
		arm.fly_to(_from.lerp(goal + Vector3.UP * 0.45, u) + Vector3.UP * 12.0 * takes * takes * u * (1.0 - u))
		if u >= 1.0:
			arm.bite(post, goal + Vector3.UP * 0.45)
	elif arm.hooked:
		var was := _caught
		_caught += dt
		if was < arm.feel.latch and _caught >= arm.feel.latch:
			arm.snap()
		done = _caught > 1.5

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05) * (0.35 if slow else 0.8 if _args.has("reel") else 1.0)
	var n := ceili(dt * 45.0)
	for i in n:
		if playing or not done:
			_do(dt / n)
		else:
			_hold(dt / n)
	if playing and done:
		wait += dt
		if k >= int(_args.get("to", "3")) and _args.has("reel"):
			if wait > 3.0:
				get_tree().quit()
				return
		elif k >= 3:
			playing = false
		elif wait > float(_args.get("rest", "1.0")):
			_next()
	_clock += dt
	_camera(delta)
	_show()
	_save()

# He stands up straight and doesn't fidget, so the belt can be seen.
func _steady() -> void:
	robot._posture = -0.5
	robot._hip_side = 0.0
	robot._hip_wait = 9.0
	robot._fidget_wait = 9.0
	robot._glance_wait = 9.0
	robot._glance = Vector2(0.0, 0.1)

# Nothing moves but his breath.
func _hold(dt: float) -> void:
	_steady()
	robot.drive(dt, Vector2.ZERO, Vector2(sin(_face), cos(_face)), arm.pose(_face))
	arm.drive(dt)

func _save() -> void:
	_f += 1
	if _args.has("shots"):
		var every := int(float(_args.get("every", "0.5")) * 60.0)
		RenderingServer.render_loop_enabled = _f % every > every - 3 or _f % every == 0
		if _f % every == 0 and _clock >= float(_args.get("from", "0")):
			get_viewport().get_texture().get_image().save_png("%s_%04d.png" % [_args.shots, _f])
		if _clock > float(_args.get("until", "6")):
			get_tree().quit()
	if _args.has("jumps"):
		RenderingServer.render_loop_enabled = false   # needs --fixed-fps
		# Plays it through and reports any cable that jumps between two frames.
		var all: Array = [arm._line_now] + arm._held_now
		if _last.size() == all.size():
			for i in all.size():
				var a: PackedVector3Array = arm._even(_last[i], 40)
				var b: PackedVector3Array = arm._even(all[i], 40)
				var most := 0.0
				for j in 40:
					most = maxf(most, a[j].distance_to(b[j]))
				if most > float(_args.jumps) and _name() != "throw":
					print("JUMP %s %d cable %d at %.2f s: %.2f m" % [_name(), k + 1, i, s, most])
		_last = all.duplicate()
		if k >= 3 and done:
			print("played through")
			get_tree().quit()
	if _args.has("monkey"):
		# Presses anything, anywhere, and looks for a cable that has gone wild.
		RenderingServer.render_loop_enabled = _f % 300 > 297
		if _f % 300 == 299:
			get_viewport().get_texture().get_image().save_png("%s_%04d.png" % [_args.monkey, _f])
		if randf() < 0.03:
			_press(["next", "next", "next", "next", "back", "play", "slow"].pick_random())
		for l in arm._held_now + [arm._line_now]:
			for q in l:
				if not q.is_finite() or q.length() > 6.0:
					print("WILD ", _name(), " ", s, " ", q)
					get_tree().quit()
					return
		if _f > 2400:
			print("monkey done")
			get_tree().quit()

# ---------------- looking ----------------

const VIEWS := {"ready": [0.45, 0.14, 3.1, Vector3(0, 0.98, 0.2)], "throw": [0.95, 0.24, 4.9, Vector3(0, 0.85, 0.9)], "clip": [0.35, 0.12, 2.95, Vector3(0, 0.98, 0.3)],
	"grab": [0.25, 0.14, 2.95, Vector3(0, 0.98, 0.3)], "feed": [0.45, 0.13, 2.95, Vector3(0, 0.98, 0.25)], "end": [0.6, 0.28, 4.6, Vector3(0, 0.85, 0.9)]}

func _camera(dt: float) -> void:
	hands_on = maxf(0.0, hands_on - dt)
	if hands_on <= 0.0:
		var v: Array = VIEWS[_name()]
		var e := 1.0 - exp(-dt * 1.8)
		turn = lerp_angle(turn, v[0], e)
		tilt = lerpf(tilt, v[1], e)
		far = lerpf(far, v[2], e)
		look = look.lerp(v[3], e)
	var size := get_viewport().get_visible_rect().size
	var tall := size.y > size.x
	camera.fov = 52.0 if tall else 36.0
	camera.h_offset = 0.0 if tall or _args.has("clean") else -0.10 * far
	camera.position = look + Vector3(sin(turn) * cos(tilt), sin(tilt), cos(turn) * cos(tilt)) * far * (1.25 if tall else 1.15)
	camera.position.y = maxf(camera.position.y, 0.08)
	camera.look_at(look + Vector3(0, 0.09 if tall else 0.03, 0) * far)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			_touch[e.index] = e.position
		else:
			_touch.erase(e.index)
	elif e is InputEventScreenDrag:
		if _touch.size() >= 2:
			var other := Vector2.ZERO
			for i in _touch:
				if i != e.index:
					other = _touch[i]
			far = clampf(far * (_touch[e.index] as Vector2).distance_to(other) / maxf(10.0, e.position.distance_to(other)), 0.8, 9.0)
		else:
			_orbit(e.relative)
		_touch[e.index] = e.position
		hands_on = 9999.0
	elif e is InputEventMouseMotion and e.button_mask & 1 and _touch.is_empty():
		_orbit(e.relative)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		far = clampf(far * (0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.11), 0.8, 9.0)
		hands_on = 9999.0
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_RIGHT, KEY_SPACE: _press("next")
			KEY_LEFT: _press("back")
			KEY_P: _press("play")

func _orbit(by: Vector2) -> void:
	turn -= by.x * 0.008
	tilt = clampf(tilt + by.y * 0.006, -0.25, 1.45)
	hands_on = 9999.0

# ---------------- words and buttons ----------------

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_bar = Control.new()
	_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_bar)
	_text = VBoxContainer.new()
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_text)
	_count = _label(22, Color(1.0, 0.70, 0.35))
	_big = _label(35, Color.WHITE)
	_small = _label(25, Color(0.86, 0.89, 0.93))
	for b in [["back", "BACK"], ["play", "PLAY"], ["next", "NEXT"], ["slow", "SLOW"], ["view", "RESET VIEW"]]:
		var n := Button.new()
		n.text = b[1]
		n.focus_mode = Control.FOCUS_NONE
		n.add_theme_font_size_override("font_size", 25)
		for st in ["normal", "hover", "pressed"]:
			n.add_theme_stylebox_override(st, _box(st == "pressed"))
		n.pressed.connect(_press.bind(b[0]))
		_bar.add_child(n)
		_ui[b[0]] = n
	_bar.visible = not _args.has("clean")
	for i in 5:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 24)
		var b := _box(false)
		b.set_content_margin_all(5)
		b.content_margin_left = 11
		b.content_margin_right = 11
		b.border_color = Color(1, 1, 1, 0.5)
		l.add_theme_stylebox_override("normal", b)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(l)
		_bar.move_child(l, 0)
		_tags.append(l)

func _box(on: bool) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(0.85, 0.48, 0.14, 0.95) if on else Color(0.08, 0.09, 0.11, 0.85)
	b.border_color = Color(1.0, 0.62, 0.25, 0.9)
	b.set_border_width_all(2)
	b.set_corner_radius_all(12)
	return b

func _label(size: int, c: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	_text.add_child(l)
	return l

func _put(n: Control, x: float, y: float, w: float, h: float) -> void:
	n.position = Vector2(x, y)
	n.size = Vector2(w, h)

func _fit() -> void:
	var size := Vector2(get_window().size)
	var tall := size.y > size.x
	get_window().content_scale_size = Vector2i(720, 1280) if tall else Vector2i(1280, 720)
	await get_tree().process_frame
	var v := get_viewport().get_visible_rect().size
	var h := 88.0 if tall else 62.0
	if tall:
		_put(_text, 24, 60, v.x - 48, 170)
		var w := (v.x - 64) / 3
		for i in 3:
			_put(_ui[["back", "play", "next"][i]], 20 + i * (w + 12), v.y - 2 * h - 62, w, h)
		_put(_ui.slow, 20, v.y - h - 46, (v.x - 52) / 2, h * 0.8)
		_put(_ui.view, 32 + (v.x - 52) / 2, v.y - h - 46, (v.x - 52) / 2, h * 0.8)
	else:
		_put(_text, 20, 230, 310, 300)
		var x := v.x - 5 * 172 - 8
		for i in 5:
			_put(_ui[["back", "play", "next", "slow", "view"][i]], (v.x - 5 * 172 + 12) / 2 + i * 172, v.y - h - 20, 160, h)

func _press(what: String) -> void:
	match what:
		"next":
			playing = false
			_finish()
			_next()
		"back":
			playing = false
			_jump(k - 1 if step == 0 and s < 99.0 and (done or k >= 3) else k)
		"play":
			if k >= 3:
				_jump(0)
			playing = not playing
		"slow":
			slow = not slow
		"view":
			hands_on = 0.0

# Run the rest of this step at once.
func _finish() -> void:
	for i in 200:
		if done:
			return
		_do(0.033)

# A number on each loop, and which side is which while it is being clipped.
func _tag(i: int, text: String, at: Vector3, on: bool) -> void:
	var l: Label = _tags[i]
	l.visible = on and not camera.is_position_behind(at)
	if l.visible:
		l.text = text
		l.reset_size()
		l.position = camera.unproject_position(at) - l.size * 0.5

func _tagged() -> void:
	var n: int = arm._held_now.size()
	for i in 3:
		_tag(i, str(i + 1), arm.posts[i].global_position + Vector3(0, 0.30, 0), i < n)
	var close := _name() in ["grab"]
	var skel: Node3D = arm.skel
	if n > 0:
		var tail: PackedVector3Array = arm._held_now[n - 1]
		_tag(3, "to his head" if n == 1 else "to loop %d" % (n - 1), skel.global_transform * (tail[mini(tail.size() - 1, 130 + 22)] + Vector3(0.20, 0.17, 0.05)), close and arm.drop_l > 0.9 and arm.took < 0.1)
		_tag(4, "to the reel", skel.global_transform * (arm._line_now[int(arm._line_now.size() * 0.35)] + Vector3(-0.19, 0.10, 0.05)), close and arm.drop_l > 0.9 and arm.took < 0.1)
	else:
		_tags[3].visible = false
		_tags[4].visible = false

func _show() -> void:
	_tagged()
	var now := _name()
	var w: Array = WORDS["feed_more" if now == "feed" and k > 0 else now]
	_big.text = w[0]
	_small.text = (w[1] % [k + 1, k] if now == "feed" and k > 0 else w[1] % (k + 1)) if "%d" in w[1] else w[1]
	if now == "ready" and k > 0:
		_small.text = "Everything hooked stays hooked while he throws the next one."
	if k == 0 and now == "ready" and not playing:
		_small.text += " Tap PLAY or NEXT. Drag to turn him."
	_count.text = "%d of 3 loops hooked" % (k + (1 if now in ["grab", "feed"] or _handed else 0)) if k < 3 else "3 of 3 loops hooked"
	_ui.play.text = "PAUSE" if playing else "PLAY"
	_ui.slow.text = "SLOW: ON" if slow else "SLOW"
