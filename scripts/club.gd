extends Node3D
# The melee weapon: the end of your own cable folded in half and gripped like a club.
# It is animated by hand, not simulated: the poses in _pose() lead, and the far end follows the same
# path a moment later, so it drags behind the swing and whips through.
# Tap for a three-blow combo: across, back across, and a slam. Keep holding and it goes up over
# your head; let go to bring it down harder. Falling with it from a jump hits hardest.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const N := 19
const BANDS := [0.1, 0.2, 0.44, 0.68]

var game: Node
# off, strike, slam, wind, rest
var phase := "off"
var clock := 0.0
var blow := 0
var side := 1.0
var queued := false
var held := 0.0
var charge := 0.0
# This blow began in the air.
var falling := false
var landed := false
var struck := []
var p := PackedVector3Array()
var v := PackedVector3Array()
var was := PackedVector3Array()
var hand := Vector3.ZERO
# Where the fist has pointed lately, newest first, as [clock, direction]. The fold runs LAG seconds late.
var _led: Array = []
var _now := 0.0
const LAG := 0.055
var _strands: MultiMesh
var _bands: Array[Node3D] = []
var _head: Node3D
var _lamp: OmniLight3D
var _glow: StandardMaterial3D
var _trail: ImmediateMesh
var _past: Array = []

func _ready() -> void:
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.024, 0.024, 0.027)
	rubber.roughness = 0.34
	rubber.metallic_specular = 0.7
	rubber.rim_enabled = true
	rubber.rim = 0.6
	var hose := CylinderMesh.new()
	hose.top_radius = 1.0
	hose.bottom_radius = 1.0
	hose.height = 1.0
	hose.radial_segments = 10
	hose.rings = 1
	hose.material = rubber
	_strands = MultiMesh.new()
	_strands.transform_format = MultiMesh.TRANSFORM_3D
	_strands.mesh = hose
	_strands.instance_count = N - 1
	var n := MultiMeshInstance3D.new()
	n.multimesh = _strands
	n.custom_aabb = AABB(Vector3(-40, -6, -40), Vector3(80, 16, 80))
	add_child(n)
	var iron := S.worn("club_iron", Color(0.3, 0.3, 0.3), 0.8, 0.35, {"rust": 0.5, "scuffs": 1.0, "scale": 3.0, "carried": true})
	_glow = B.mat(Color(0.2, 0.08, 0.02), 0, 1, Color(1.0, 0.45, 0.1), 2.0)
	# Clamps lash the two halves together, closer near the grip.
	for i in BANDS.size():
		var band := Node3D.new()
		add_child(band)
		B.box(band, Vector3(0.24, 0.07, 0.13), iron)
		for x in [-0.095, 0.095]:
			B.tube(band, 0.018, 0.018, 0.155, iron, Vector3(x, 0, 0), Vector3(PI / 2, 0, 0), 6)
		B.box(band, Vector3(0.08, 0.025, 0.14), _glow)
		_bands.append(band)
	# The plug at the fold is the weight.
	_head = Node3D.new()
	add_child(_head)
	B.box(_head, Vector3(0.28, 0.17, 0.17), iron)
	B.box(_head, Vector3(0.2, 0.09, 0.22), iron, Vector3(0, 0.05, 0))
	for x in [-0.09, 0.0, 0.09]:
		B.tube(_head, 0.024, 0.024, 0.14, iron, Vector3(x, 0.15, 0), Vector3.ZERO, 6)
	B.box(_head, Vector3(0.22, 0.022, 0.18), _glow, Vector3(0, -0.06, 0))
	_lamp = B.lamp(self, Color(1.0, 0.5, 0.2), 0.0, 2.6, Vector3.ZERO)
	_trail = ImmediateMesh.new()
	var m := B.unshaded(Color(1, 1, 1, 0.99), true)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var t := B.node(self, _trail, m)
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false

func busy() -> bool:
	return phase != "off"

# In the air or on its way down: hands are full.
func striking() -> bool:
	return phase in ["strike", "slam", "wind"]

func live() -> bool:
	return game.cord_on and game.cord.live

func stow() -> void:
	phase = "off"
	visible = false
	queued = false
	charge = 0.0
	_past.clear()
	_trail.clear_surfaces()

func control(tapped: bool, down: bool, delta: float) -> void:
	held = held + delta if down else 0.0
	if tapped:
		if phase in ["off", "rest"]:
			_next()
		else:
			queued = true
	if phase == "off":
		return
	clock += delta
	match phase:
		"strike":
			if clock > _time() + 0.16:
				if held > 0.3:
					_go("wind")
				elif queued:
					_next()
				else:
					_go("rest")
		"wind":
			charge = clampf(clock / 0.55, 0.0, 1.0)
			if not down:
				_go("slam")
		"slam":
			if clock > 0.5:
				charge = 0.0
				if queued:
					blow = 2
					_next()
				else:
					_go("rest")
		"rest":
			if held > 0.3:
				_go("wind")
			elif clock > 0.55:
				stow()
				return
	_move(delta)

func _time() -> float:
	return float(T.v.whip_time)

func _next() -> void:
	queued = false
	var air: bool = game.player.air
	blow = (blow + 1) % 3 if phase != "off" else 0
	if air:
		blow = 2
	side = -side
	_go("slam" if blow == 2 else "strike")

func _go(to: String) -> void:
	var fresh := phase == "off"
	phase = to
	clock = 0.0
	landed = false
	falling = game.player.air
	struck = []
	if fresh:
		visible = true
		p.resize(0)
	var a: Vector2 = game.player.aim
	if to == "strike" or to == "slam":
		game.player.fire_wait = maxf(game.player.fire_wait, 0.25)
		# Its weight carries you into the blow.
		if not game.player.air:
			game.player.push += a * (5.0 if to == "strike" else 7.0) * float(T.v.club_step)
		game.sfx.play("dash", -3.0, 0.85 if to == "strike" else 0.55, 0.08)
		game.sfx.play("cord", -9.0, 0.8, 0.1)
	elif to == "wind":
		game.sfx.play("cord", -6.0, 0.6)

# Which way it points, as [turn from your aim, height angle].
func _pose() -> Array:
	match phase:
		"strike":
			var k := clampf((clock - 0.05) / _time(), 0.0, 1.0)
			k = k * k * (3.0 - 2.0 * k)
			return [lerpf(-2.1, 2.1, k) * side, lerpf(0.3, -0.12, sin(k * PI))]
		"wind":
			var k := clampf(clock / 0.3, 0.0, 1.0)
			return [lerpf(1.2 * side, 0.25 * side, k), lerpf(0.2, 2.0, k) + 0.03 * charge * sin(clock * 60.0)]
		"slam":
			var k := clampf((clock - 0.07) / 0.16, 0.0, 1.0)
			return [0.0, lerpf(2.3, -0.5, k * k)]
	return [1.2 * side, 0.1]

func pointing() -> Vector3:
	var pose := _pose()
	var f: Vector2 = game.player.aim.rotated(pose[0])
	return Vector3(f.x * cos(pose[1]), sin(pose[1]), f.y * cos(pose[1]))

# How far the body twists with the blow.
func twist() -> float:
	return clampf(_pose()[0], -1.4, 1.4) * 0.45 if phase in ["strike", "wind"] else 0.0

# The club is the cable folded in half, so it is exactly as thick as the cable. The clamps and plug grow to fit.
func _fat() -> float:
	return float(T.v.cord_thick) / 0.042

func reach() -> float:
	return float(T.v.whip_length)

# 0 at the fist, 1 at the fold.
func _out(i: int) -> float:
	return 1.0 - absf(float(i) / (N - 1) * 2.0 - 1.0)

func _place(i: int, dir: Vector3) -> Vector3:
	var a := _out(i)
	var across := dir.cross(Vector3.UP)
	across = across.normalized() if across.length() > 0.05 else Vector3(-game.player.aim.y, 0, game.player.aim.x)
	var wide := 0.085 * _fat() * sqrt(maxf(0.0, 1.0 - pow(a, 8.0))) * (0.6 + 0.5 * a)
	return hand + dir * (a * reach() - 0.12) + across * wide * (-1.0 if i < N / 2 else 1.0)

func _move(delta: float) -> void:
	var who: Node3D = game.player
	var dir := pointing()
	var turn: float = _pose()[0]
	var f: Vector2 = who.aim.rotated(clampf(turn, -1.5, 1.5) * 0.6)
	var right := Vector2(-who.aim.y, who.aim.x) * 0.16
	var lift := 1.15 + (0.45 * clampf(_pose()[1], 0.0, 1.0))
	hand = Vector3(who.position.x + f.x * 0.42 + right.x, who.position.y + lift - who.duck * 0.3, who.position.z + f.y * 0.42 + right.y)
	_now += delta
	if p.size() == 0 or p[0].distance_to(hand) > 3.0:
		_led.clear()
		p.resize(N)
		v.resize(N)
		for i in N:
			p[i] = _place(i, dir)
	_led.push_front([_now, dir])
	while _led.size() > 2 and _now - _led[-2][0] > LAG * 1.5:
		_led.pop_back()
	was = p.duplicate()
	for i in N:
		var far := _out(i)
		var at := _place(i, _late(far * far * LAG))
		# It lies on whatever it comes down on.
		at.y = maxf(at.y, game.level.top_at(Vector2(at.x, at.z)) + float(T.v.cord_thick))
		p[i] = at
		v[i] = (at - was[i]) / maxf(delta, 0.001)
	if phase == "strike" or phase == "slam":
		_hit()
	_remember(delta)

# Which way it pointed this long ago.
func _late(ago: float) -> Vector3:
	var then := _now - ago
	for i in range(1, _led.size()):
		if _led[i][0] <= then:
			var a: Array = _led[i]
			var b: Array = _led[i - 1]
			var k: float = (then - a[0]) / maxf(b[0] - a[0], 0.0001)
			return (a[1] as Vector3).slerp(b[1], clampf(k, 0.0, 1.0))
	return _led[-1][1]

func tip() -> Vector3:
	return p[N / 2]

func _hurt() -> float:
	return float(T.v.whip_hurt) * ((1.7 + 0.8 * charge) if phase == "slam" else 1.0)

# Whatever the moving cable touches gets hit, once a blow.
func _hit() -> void:
	var mine: Vector2 = game.player.pos2
	for e in game.enemies.duplicate():
		if e.dead or e.grabbed or e in struck or e.pos2.distance_to(mine) > reach() + e.radius + 1.0:
			continue
		for i in range(3, N - 3):
			if v[i].length() < 5.0 or p[i].y > e.height + 1.7:
				continue
			var at := Vector2(p[i].x, p[i].z)
			var near := Geometry2D.get_closest_point_to_segment(e.pos2, Vector2(was[i].x, was[i].z), at)
			if near.distance_to(e.pos2) < e.radius + 0.2 and not game.level._tall_between(mine, e.pos2, -1):
				var way: Vector2 = Vector2(v[i].x, v[i].z).normalized() * 0.7 + (e.pos2 - mine).normalized() * 0.5
				_club(e, way.normalized(), Vector3(near.x, clampf(p[i].y, 0.5, 1.3), near.y))
				break
	var end := tip()
	var flat := Vector2(end.x, end.z)
	var heading := Vector2(v[N / 2].x, v[N / 2].z).normalized()
	if phase == "strike" and v[N / 2].length() > 6.0:
		game.level.smash(flat, 0.3, ["glass"], 1000.0, heading)
	# It bats shots back where they came from.
	for i in range(game.bolts.size() - 1, -1, -1):
		var b: Dictionary = game.bolts[i]
		if b.p.distance_to(Geometry2D.get_closest_point_to_segment(b.p, mine, flat)) < 0.7:
			game.bullet(b.p, -b.d, 60.0, 24.0, 4.0, 0.6, false)
			game.fx.spray(b.n.position, Vector3(-b.d.x, 0.3, -b.d.y), Color(1.0, 0.8, 0.5), 10, 9.0, 0.8, 0.2)
			game.sfx.play("clank", -4.0, 1.5)
			b.n.queue_free()
			game.bolts.remove_at(i)
	if phase == "slam" and not landed and clock > 0.1 and end.y < game.level.top_at(flat) + 0.3:
		_slam(flat, heading)

func _slam(at: Vector2, heading: Vector2) -> void:
	landed = true
	var fallen: float = game.player.fell if falling else 0.0
	var wide := float(T.v.slam_wide) * (1.0 + 0.35 * charge + 0.4 * fallen)
	var spot := Vector3(at.x, game.level.top_at(at) + 0.05, at.y)
	for i in 14:
		var d := Vector2.from_angle(i * TAU / 14.0)
		game.fx.smoke(spot + Vector3(d.x, 0.1, d.y) * 0.5 * wide, 0.9, 0.6, Color(0.3, 0.29, 0.27, 0.3))
		game.fx.spray(spot, Vector3(d.x, 0.25, d.y), Color(1.0, 0.75, 0.4), 2, 11.0, 0.25, 0.25)
	game.fx.debris(spot, Vector3.UP, Color(0.3, 0.3, 0.3), 10, 6.0, 0.7)
	game.fx.mark(spot, Color(0.02, 0.02, 0.02, 0.8), wide * 1.3)
	game.fx.light(spot + Vector3.UP * 0.4, Color(1.0, 0.7, 0.4), 4.0, 6.0, 0.1)
	game.sfx.play("boom", -7.0, 1.5)
	game.sfx.play("clank", 0.0, 0.45)
	game.sfx.play("crumble", -5.0, 0.9)
	game.camera_kick(game.player.aim * 0.35, 0.4 + 0.2 * charge + 0.2 * fallen)
	game._freeze(70)
	game.level.smash(at, 0.7, ["glass", "wood", "concrete", "pillar"], 90.0 * (1.0 + charge), (at - game.player.pos2).normalized())
	for e in game.enemies.duplicate():
		if not e.dead and not e in struck and not e.grabbed and e.pos2.distance_to(at) < e.radius + wide and not game.level._tall_between(at, e.pos2, -1):
			_club(e, (e.pos2 - at).normalized() if e.pos2.distance_to(at) > 0.05 else heading, Vector3(e.pos2.x, 0.8, e.pos2.y))

func _club(e: Node, way: Vector2, at: Vector3) -> void:
	struck.append(e)
	var heavy := phase == "slam"
	game._hit_enemy(e, {"d": way, "dmg": _hurt(), "f": float(T.v.whip_shove) * (1.3 if heavy else 1.0)}, -1, at)
	if not e.dead:
		if heavy:
			e.trip()
		else:
			e.stagger = maxf(e.stagger, 0.5)
	game.fx.spray(at, Vector3(way.x, 0.4, way.y), Color(1.0, 0.8, 0.45), 16, 13.0, 0.6, 0.25)
	game.fx.light(at, Color(1.0, 0.75, 0.45), 3.5, 5.0, 0.07)
	game.sfx.play("clank", 0.0, 0.6, 0.1)
	game.sfx.play("boom", -14.0, 2.0, 0.1)
	game.camera_kick(way * 0.3, 0.3)
	game._freeze(95 if heavy else 65)
	if live():
		game.arc_from(e, _hurt() * 0.5)

# ---------------- looks ----------------

func _remember(_delta: float) -> void:
	if phase in ["strike", "slam"] and v[N / 2].length() > 7.0:
		_past.push_front([p[5].lerp(p[N - 6], 0.5), tip()])
		if _past.size() > 9:
			_past.pop_back()
	elif _past.size():
		_past.pop_back()
		if _past.size():
			_past.pop_back()

func draw() -> void:
	if phase == "off" or p.size() == 0:
		return
	var r := float(T.v.cord_thick)
	var fat := Vector3(_fat(), 1.0, _fat())
	for i in N - 1:
		var d := p[i + 1] - p[i]
		var far := maxf(d.length(), 0.01)
		d /= far
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		_strands.set_instance_transform(i, Transform3D(Basis(x * r, d * far * 1.15, -d.cross(x) * r), p[i] + d * far * 0.5))
	for k in BANDS.size():
		var at: float = BANDS[k] * (N / 2)
		var i := int(at)
		var a := p[i].lerp(p[i + 1], at - i)
		var b := p[N - 1 - i].lerp(p[N - 2 - i], at - i)
		_bands[k].transform = _frame((a + b) / 2.0, b - a, p[i + 1] - p[i]).scaled_local(fat)
	var end := N / 2
	_head.transform = _frame(tip(), p[end + 2] - p[end - 2], tip() - (p[end - 2] + p[end + 2]) / 2.0).scaled_local(fat)
	var hot := live()
	var tone := Color(0.5, 0.8, 1.0) if hot else Color(1.0, 0.45, 0.1)
	_glow.emission = tone
	_glow.emission_energy_multiplier = 2.0 + charge * 8.0 + (5.0 if hot else 0.0)
	_lamp.position = tip() + Vector3.UP * 0.15
	_lamp.light_color = tone
	_lamp.light_energy = 0.5 + charge * 1.6 + (2.0 * randf() if hot else 0.0)
	_trail.clear_surfaces()
	if _past.size() > 2:
		_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _past.size():
			var fade := pow(1.0 - float(i) / _past.size(), 2.0) * float(T.v.club_trail)
			_trail.surface_set_color(Color(0, 0, 0))
			_trail.surface_add_vertex(_past[i][0])
			_trail.surface_set_color(Color(tone.r, tone.g, tone.b) * 0.3 * fade)
			_trail.surface_add_vertex(_past[i][1])
		_trail.surface_end()

static func _frame(at: Vector3, across: Vector3, along: Vector3) -> Transform3D:
	var y := along.normalized()
	var x := (across - y * across.dot(y)).normalized()
	if x.length() < 0.5:
		x = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)
