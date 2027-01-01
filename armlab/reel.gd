extends "res://main.gd"
# A film of the rope arm, shot by shot, in the lab: no buttons, no bars, close to the machinery.
#   godot --path armlab reel.tscn --fixed-fps 30 -- shot=route out=/folder     every frame as a jpg
#   add at=10,40 to save only those frames (stills), or part=100-200 for that stretch
# A shot is [seconds, speed, camera keys, captions]. A camera key is [second, what it looks at, from where
# (right, up, forward of him), lens]. What it looks at: a part in arm.spots or winch.spots, or a place on him.
const ThrowArm := preload("res://throw_arm.gd")
const SHOTS := {
	"hero": [6.0, 1.0, [[0.0, Vector3(-0.2, 1.1, 0.05), Vector3(-2.3, 0.35, 1.9), 34.0], [6.0, Vector3(-0.25, 1.15, 0.0), Vector3(-2.5, 0.75, -0.9), 34.0]],
		[[0.0, "THE ROPE ARM", "One cable, from the base winch to his head. It is always a loop"]]],
	"route": [18.3, 1.0, [[0.0, "line_in", Vector3(-0.75, 0.0, -0.8), 34.0], [1.9, "line_in", Vector3(-0.75, 0.0, -0.8), 34.0], [2.9, "ratchet", Vector3(-0.85, 0.5, -0.75), 34.0], [4.8, "ratchet", Vector3(-0.85, 0.5, -0.75), 34.0], [5.8, "top", Vector3(-0.95, 0.15, 0.1), 32.0], [7.7, "top", Vector3(-0.95, 0.15, 0.1), 32.0], [8.7, "elbow", Vector3(-0.95, 0.12, 0.0), 32.0], [10.6, "elbow", Vector3(-0.95, 0.12, 0.0), 32.0], [11.6, "rollers", Vector3(-0.78, 0.15, 0.3), 32.0], [13.5, "rollers", Vector3(-0.78, 0.15, 0.3), 32.0], [14.5, "hand", Vector3(-0.95, 0.2, 0.65), 34.0], [16.4, "hand", Vector3(-0.95, 0.2, 0.65), 34.0], [17.4, "head", Vector3(-0.75, 0.45, 0.5), 32.0]],
		[[0.0, "FROM THE BASE", "Clamped to his back, so a pull stops here and not at the arm"], [2.5, "BACK WINCH", "Stores the cable that makes the loop"], [5.5, "SPRUNG PULLEY", "Sits on springs and gives when the cable is yanked"], [8.3, "ELBOW WHEEL", "Carries the cable round the bend of his arm"], [11.2, "FEED ROLLERS", "Grip the cable and drive it in or out"], [14.2, "FIST", "The loop comes out here, and its other side goes back in"], [17.0, "HEAD PLUG", "The other end of the cable. He is plugged in"]]],
	"gears": [7.0, 0.6, [[0.0, "ratchet", Vector3(-0.95, 0.12, -0.15), 32.0], [7.0, "ratchet", Vector3(-0.9, 0.35, -0.45), 32.0]],
		[[0.0, "GEARS", "The motor drives the toothed rim, and the rim turns the drum"]]],
	"drum": [8.6, 0.7, [[0.0, "winch", Vector3(-0.85, 0.35, -1.25), 36.0], [8.6, "winch", Vector3(-1.05, 0.3, -1.1), 36.0]],
		[[0.0, "LOOP OUT", "The drum lets cable out to the arm"], [4.5, "LOOP IN", "It winds back on in layers. The cable behind him does not move"]]],
	"rollers": [5.0, 0.5, [[0.0, "rollers", Vector3(-0.72, 0.1, 0.42), 32.0], [5.0, "rollers", Vector3(-0.66, 0.15, 0.1), 32.0]],
		[[0.0, "ROLLERS", "Geared wheels squeeze the cable and push it through"]]],
	"base": [5.5, 0.8, [[0.0, "winch_mid", Vector3(-2.3, 1.1, 2.0), 36.0], [5.5, "winch_mid", Vector3(-2.3, 1.0, 1.7), 36.0]],
		[[0.0, "BASE WINCH", "Feeds the cable behind him as he walks. When it runs out, he stops"]]],
	"club": [5.5, 0.7, [[0.0, Vector3(-0.25, 0.85, 0.35), Vector3(-1.9, 0.4, 1.2), 36.0], [1.4, Vector3(-0.25, 0.85, 0.35), Vector3(-1.9, 0.4, 1.2), 36.0], [5.5, Vector3(-0.25, 1.05, 0.5), Vector3(-2.7, 0.5, 1.5), 36.0]],
		[[0.0, "MELEE WEAPON", "The rollers run the same loop out, the thumb locks it, and it sags like heavy cable"]]],
	"swing1": [2.6, 0.45, [[0.0, Vector3(0, 1.15, 0.5), Vector3(-2.5, 0.8, 3.4), 35.0], [2.6, Vector3(0, 1.15, 0.5), Vector3(-2.7, 0.8, 3.2), 35.0]],
		[[0.0, "SWING 1", "From the right. Hips turn first, then the arm, then the cable"]]],
	"swing2": [2.6, 0.45, [[0.0, Vector3(0, 1.15, 0.5), Vector3(-2.5, 0.8, 3.4), 35.0], [2.6, Vector3(0, 1.15, 0.5), Vector3(-2.7, 0.8, 3.2), 35.0]],
		[[0.0, "SWING 2", "Back across from the left"]]],
	"swing3": [3.4, 0.45, [[0.0, Vector3(0, 1.15, 0.5), Vector3(-2.5, 0.8, 3.4), 35.0], [3.4, Vector3(0, 1.15, 0.5), Vector3(-2.7, 0.8, 3.2), 35.0]],
		[[0.0, "SWING 3", "The finisher. All his weight goes into it"]]],
	"swings": [2.9, 1.0, [[0.0, Vector3(0, 1.15, 0.5), Vector3(-3.1, 0.8, 2.9), 36.0], [2.9, Vector3(0, 1.1, 0.8), Vector3(-3.2, 0.8, 2.8), 36.0]],
		[[0.0, "ALL THREE", "Full speed"]]],
	"throw_slow": [14.0, 0.35, [[0.0, Vector3(-0.1, 1.3, 0.2), Vector3(-3.9, 0.4, -0.5), 38.0], [3.2, Vector3(-0.1, 1.35, 0.4), Vector3(-4.2, 0.4, -0.2), 38.0], [5.4, Vector3(0, 1.15, 1.7), Vector3(-5.9, 0.6, 0.0), 35.0], [9.4, Vector3(0, 1.05, 1.7), Vector3(-5.7, 0.6, 0.0), 35.0], [14.0, Vector3(0, 0.9, 1.0), Vector3(-4.4, 0.7, 0.2), 35.0]],
		[[0.0, "WIND UP", "Fist up beside his head, the loop hanging back over his shoulder"], [3.4, "OVERHAND", "His arm comes over the top and the wave rolls down the cable"], [6.2, "LATCH", "It drops over, the slack falls, the loop pulls shut"], [8.2, "REEL IN", "He sets his feet, then the back winch hauls"]]],
	"throw": [5.1, 1.0, [[0.0, Vector3(0, 1.15, 1.65), Vector3(-5.9, 0.7, -0.2), 35.0], [5.1, Vector3(0, 1.1, 1.6), Vector3(-5.8, 0.7, -0.4), 35.0]],
		[[0.0, "THE THROW", "Full speed"]]],
	"sag": [7.0, 0.6, [[0.0, Vector3(-0.15, 1.0, 0.45), Vector3(-2.1, 0.55, 2.7), 35.0], [7.0, Vector3(-0.15, 1.0, 0.45), Vector3(-2.3, 0.5, 2.5), 35.0]],
		[[0.0, "MELEE WEAPON", "Heavy cable held at one end: it sags, and the far end lags behind his hand"]]],
}
const LEAD := 1.3                # he stands still this long before the move, and after it
const TAIL := 1.1
var shot := "hero"
var folder := ""
var only: Array = []
var f := 0
var now := -LEAD
var clock := 0.0                 # seconds of action, at the shot's speed
var feeding := 0.0
var _look := Vector3.INF
var _way := Vector3.ZERO
var _big: Label
var _small: Label
# The loop in the air.
var _from := Vector3.ZERO
var _flown := 0.0
var _last_act := ""
var _gone := 0.0
var _pulled := 0.0

func _fit(cheap: bool, little: bool) -> Node3D:
	return ThrowArm.on(robot, cheap, little)

func _ready() -> void:
	super()
	_end_show()
	_over.get_parent().hide()
	near_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shot="): shot = a.substr(5)
		if a.begins_with("out="): folder = a.substr(4)
		if a.begins_with("part="): only = range(int(a.substr(5).get_slice("-", 0)), int(a.get_slice("-", 1)))
		if a.begins_with("at="): only = Array(a.substr(3).split(",")).map(func(x): return int(x))
	var layer := CanvasLayer.new()
	add_child(layer)
	var dusk := TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(0.02, 0.025, 0.03, 0.0), Color(0.02, 0.025, 0.03, 0.85)])
	fade.fill_to = Vector2(0, 1)
	dusk.texture = fade
	dusk.stretch_mode = TextureRect.STRETCH_SCALE
	dusk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dusk.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dusk.offset_top = -190
	layer.add_child(dusk)
	_big = _line_of(layer, 38, -118, Color(1.0, 0.76, 0.2))
	_small = _line_of(layer, 24, -68, Color(0.92, 0.94, 0.95))
	# A floor with no edge, fading into the dark.
	_block(self, Vector3(200, 0.1, 200), _paint(Color(0.085, 0.092, 0.10), 0.0, 0.9), Vector3(0, -0.06, 0))
	for i in range(-40, 41):
		if absi(i) > 8:
			_block(self, Vector3(0.025, 0.004, 80), _paint(Color(0.045, 0.049, 0.054), 0.0, 0.95), Vector3(i, 0.002, 0))
			_block(self, Vector3(80, 0.004, 0.025), _paint(Color(0.045, 0.049, 0.054), 0.0, 0.95), Vector3(0, 0.002, i))
	for side in [-1, 1]:
		for i in range(-8, 9):
			_block(self, Vector3(0.025, 0.004, 28), _paint(Color(0.045, 0.049, 0.054), 0.0, 0.95), Vector3(i, 0.002, side * 26))
			_block(self, Vector3(28, 0.004, 0.025), _paint(Color(0.045, 0.049, 0.054), 0.0, 0.95), Vector3(side * 26, 0.002, i))
	for c in get_children():
		if c is WorldEnvironment:
			c.environment.background_color = Color(0.05, 0.056, 0.066)
			c.environment.fog_light_color = Color(0.05, 0.056, 0.066)
			c.environment.fog_density = 0.055
	crate.visible = shot.begins_with("throw")
	winch.visible = true
	pos = Vector2(0, -3.0)
	face = 0.0
	crate.position = Vector3(0, 0, 1.3)
	if shot.begins_with("swing") or shot == "sag":
		arm.set_club(true)
	# Let the cable settle first.
	for i in 90:
		_act(1.0 / 60.0)
	clock = 0.0

func _line_of(layer: Node, big: int, down: int, tone: Color) -> Label:
	var l := Label.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = down
	l.offset_left = 56
	l.add_theme_font_size_override("font_size", big)
	l.add_theme_color_override("font_color", tone)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_outline_size", 8)
	layer.add_child(l)
	return l

# What happens in the shot, by its own clock.
func _do(dt: float) -> void:
	var was := clock
	clock += dt
	wish = Vector2.ZERO
	feeding = 0.0
	match shot:
		"hero":
			feeding = 0.12 if clock < 2.6 else -0.12
		"route":
			feeding = 0.1 if clock < 9.0 else -0.1
		"drum":
			feeding = (0.6 if clock < 2.6 else -0.6) if clock > 0.2 else 0.0
		"gears":
			feeding = (0.5 if clock < 2.0 else -0.5) if clock < 4.0 else 0.0
		"rollers":
			feeding = 0.5 if clock < 2.4 else 0.0
		"base":
			wish = Vector2(0, 0.32)
		"club":
			if was <= 0.0:
				arm.set_club(true)
		"swing1", "swing2", "swing3":
			if was <= 0.0:
				combo._start({"swing1": "l1", "swing2": "l2", "swing3": "l3"}[shot], {})
		"sag":
			# He hefts it: turns left and right with it, held out.
			face = 0.5 * sin(clampf(clock - 0.2, 0.0, 3.14) * 4.0) * smoothstep(3.34, 2.6, clock)
		"swings":
			for k in [0.01, 0.51, 1.01]:
				if was < k and clock >= k:
					_press["hit"] = true
		"throw", "throw_slow":
			if clock < 1.2:
				pulling = true
				pull_way = Vector2(0, 1)
				pull_power = 0.85 * smoothstep(0.0, 0.8, clock)
			elif pulling:
				pulling = false
				arm.let_go(ring.global_position, ring)

func _act(dt: float) -> void:
	_step(dt)
	_fly_loop(dt)

# main.gd's step sets the feed from the keys; the film sets it here.
func _steer() -> Vector2:
	return wish

func _step(delta: float) -> void:
	_held.clear()
	super(delta)
	arm.feed = feeding

# The demo's flight: one speed, gravity, down from above. Then the winch hauls the crate, in heaves.
func _fly_loop(dt: float) -> void:
	var goal: Vector3 = ring.global_position
	if arm.action == "fly":
		if _last_act != "fly":
			_from = arm._head
			_flown = 0.0
		_flown += dt
		var far := Vector2(goal.x - _from.x, goal.z - _from.z).length()
		var takes := 0.36 + 0.045 * far
		var u := minf(1.0, _flown / takes)
		var at := _from.lerp(goal + Vector3.UP * 0.45, u) + Vector3.UP * 24.0 * takes * takes * 0.5 * u * (1.0 - u)
		arm.along_way = u
		arm.fly_to(at)
		if u >= 1.0:
			arm.bite(ring, at)
			_gone = 0.0
			_pulled = 0.0
	elif arm.hooked:
		var was := _gone
		_gone += dt
		if was < arm.feel.latch and _gone >= arm.feel.latch:
			arm.snap()
		if _gone > arm.feel.latch + arm.feel.brace:
			arm.hauling = true
			_pulled += dt
			var speed := 2.4 * minf(1.0, _pulled / 0.6) * (0.35 + 0.9 * (0.5 - 0.5 * cos(_pulled * 9.0)))
			var to := Vector2(pos.x - crate.position.x, pos.y - crate.position.z)
			if to.length() > 1.5:
				crate.position += Vector3(to.x, 0, to.y).normalized() * speed * dt
			else:
				arm.hauling = false
	_last_act = arm.action

func _place(what: Variant) -> Vector3:
	if what is String:
		if what == "winch_mid":
			return WINCH + Vector3(0.0, 0.75, 0.6)
		return arm.spots[what] if arm.spots.has(what) else winch.spots[what]
	return Vector3(pos.x, 0, pos.y) + Basis(Vector3.UP, 0.0 if shot == "sag" else face) * (what as Vector3)

func _shoot(dt: float) -> void:
	var keys: Array = SHOTS[shot][2]
	var i := 0
	while i < keys.size() - 2 and now > keys[i + 1][0]:
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var u := smoothstep(0.0, 1.0, clampf((now - a[0]) / (b[0] - a[0]), 0.0, 1.0)) if keys.size() > 2 else smoothstep(-LEAD, b[0] + TAIL, now)
	var look: Vector3 = _place(a[1]).lerp(_place(b[1]), u)
	var from: Vector3 = (a[2] as Vector3).lerp(b[2], u)
	_look = look if _look == Vector3.INF else _look.lerp(look, 1.0 - exp(-dt * 7.0))
	camera.fov = lerpf(a[3], b[3], u)
	camera.position = _look + Basis(Vector3.UP, 0.0 if shot == "sag" else face) * from
	camera.look_at(_look)
	key.position = _look + Basis(Vector3.UP, face) * (from * 0.7 + Vector3(0, 0.7, 0))
	key.light_energy = 1.6 if from.length() < 1.8 else 0.9
	var big := ""
	var small := ""
	var start := 0.0
	var end: float = SHOTS[shot][0]
	for c in SHOTS[shot][3]:
		if now >= c[0] or c == SHOTS[shot][3][0]:
			big = c[1]
			small = c[2]
			start = c[0] if c != SHOTS[shot][3][0] else -LEAD + 0.1
		elif end == SHOTS[shot][0]:
			end = c[0]
	_big.text = big
	_small.text = small
	_big.modulate.a = smoothstep(start, start + 0.25, now)
	_small.modulate.a = smoothstep(start + 0.1, start + 0.4, now)

func _process(_real: float) -> void:
	var fps := 30.0
	if f > 0 and folder != "" and (only.is_empty() or (f - 1) in only):
		get_viewport().get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [folder, shot, f - 1], 0.94)
	if now >= SHOTS[shot][0] + TAIL:
		get_tree().quit()
		return
	var dt: float = SHOTS[shot][1] / fps
	var n := ceili(dt * 60.0)
	for k in n:
		if now >= 0.0:
			_do(dt / n)
		_act(dt / n)
	now += 1.0 / fps
	_shoot(1.0 / fps)
	# Stills need only the frames just before them. Needs --fixed-fps.
	if not only.is_empty():
		RenderingServer.render_loop_enabled = only.any(func(x): return x - f >= 0 and x - f < 3)
		if f > only[-1] + 1:
			get_tree().quit()
	f += 1
