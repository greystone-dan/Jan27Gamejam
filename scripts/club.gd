extends Node3D
# The melee weapon: the end of your own cable folded in half and gripped like a club.
# The blows are whole-body keyframes in combo.gd: no physics. The far end of the club follows the
# fist's path a moment later, so it drags behind the swing and whips through.
# One button. Tap for the chain: forehand, backhand, uppercut, leaping smash. Hold instead for the
# heavy blow at that point in the chain: a charged wrecking blow, a shoulder ram, a whirlwind that
# keeps turning while you hold. Tap out of a dash to lunge, and in the air to dive.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const Combo := preload("res://scripts/combo.gd")
# Held this long, a press becomes the heavy blow.
const HOLD := 0.17
const N := 33
const BANDS := [0.14, 0.55]

var game: Node
var combo := Combo.new()
# The way this blow goes. It turns to whoever is nearest your aim, then stays put.
var face := Vector2(0, -1)
# Ground to cover this frame, for player.gd to walk.
var travel := 0.0
# This frame's blow, from combo.step().
var ev := {}
var held := 0.0
var charge := 0.0
# This blow began in the air.
var falling := false
var landed := false
var _before := ""
var _pressed := false
var _swung := false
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
var _hand_was := Vector3.ZERO
var _bands: Array[Node3D] = []
var _head: Node3D
var _lamp: OmniLight3D
var _glow: StandardMaterial3D
var _trail: ImmediateMesh
var _past: Array = []

func _ready() -> void:
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.022, 0.022, 0.025)
	rubber.roughness = 0.32
	rubber.metallic_specular = 0.75
	rubber.rim_enabled = true
	rubber.rim = 0.5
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
	# Two thin straps keep the halves together. Nothing on it is wider than the cable needs.
	for i in BANDS.size():
		var band := Node3D.new()
		add_child(band)
		B.box(band, Vector3(0.18, 0.03, 0.1), iron)
		_bands.append(band)
	# The same lit collar the cable has, round the fold.
	_head = Node3D.new()
	add_child(_head)
	B.tube(_head, 0.055, 0.055, 0.05, _glow, Vector3.ZERO, Vector3(0, 0, PI / 2), 10)
	_lamp = B.lamp(self, Color(1.0, 0.5, 0.2), 0.0, 2.6, Vector3.ZERO)
	_trail = ImmediateMesh.new()
	var m := B.unshaded(Color(1, 1, 1, 0.99), true)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var t := B.node(self, _trail, m)
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false

func busy() -> bool:
	return combo.move != ""

# In the middle of a blow: hands and feet are spoken for.
func striking() -> bool:
	return busy() and not combo.ready_for_more()

func live() -> bool:
	return game.cord_on and game.cord.live

func stow() -> void:
	combo.stop()
	visible = false
	charge = 0.0
	travel = 0.0
	ev = {}
	_pressed = false
	p.resize(0)
	_past.clear()
	_trail.clear_surfaces()

func control(tapped: bool, down: bool, delta: float) -> void:
	travel = 0.0
	held = held + delta if down else 0.0
	var who: Node3D = game.player
	if not busy() and not tapped:
		return
	delta *= 0.2 / maxf(0.05, float(T.v.whip_time))
	if tapped:
		_before = combo.move if combo.busy() else ""
		_pressed = true
		if who.air:
			_begin("dive")
			tapped = false
	# A press that is still down was meant as the heavy blow.
	if _pressed and held > HOLD and not who.air:
		_pressed = false
		var heavy: String = combo.MOVES[_before].next.get("h", "heavy") if _before != "" else "heavy"
		if combo.move == _before and _before != "":
			combo.step(0.0, false, true, true)
		elif combo.move != heavy:
			_begin(heavy)
	if not down:
		_pressed = false
	# A dive waits for the floor.
	if combo.move == "dive" and who.air and combo.t + delta > 0.27:
		combo.t = 0.27 - delta
	combo.hold_guard = 0.9 if who.vel.length() < 0.5 and not who.air else 0.0
	ev = combo.step(delta, tapped, false, down, false, tapped and who.dash_time > 0.0)
	if ev.started != "":
		_started(ev.started)
	if ev.again:
		struck = []
		_swung = false
	charge = combo.charge
	if combo.move == "":
		stow()
		return
	visible = true
	if ev.hit and not _swung:
		_swung = true
		game.sfx.play("dash", -3.0, 0.55 if ev.kind in ["slam", "spin"] else 0.85, 0.08)
		game.sfx.play("cord", -9.0, 0.8, 0.1)
	if not who.air:
		travel = _room_ahead(float(ev.travel) * float(T.v.club_step))

func _begin(to: String) -> void:
	var fresh := {"started": ""}
	combo._start(to, fresh)
	_started(to)

func _started(to: String) -> void:
	struck = []
	_swung = false
	landed = false
	falling = game.player.air
	face = _toward()
	if to in ["heavy", "whirl"]:
		game.sfx.play("servo", -8.0, 0.7)
		game.sfx.play("cord", -6.0, 0.6)

# Your aim, or the enemy close to it.
func _toward() -> Vector2:
	var aim: Vector2 = game.player.aim
	var best := 0.9
	var found := aim
	for e in game.enemies:
		var to: Vector2 = e.pos2 - game.player.pos2
		if e.dead or e.grabbed or to.length() > 4.2 or to.length() < 0.1:
			continue
		var score := absf(aim.angle_to(to)) + to.length() * 0.1
		if score < best:
			best = score
			found = to.normalized()
	return found

# A swing stops short of walking through someone. A ram carries on into them.
func _room_ahead(far: float) -> float:
	if far <= 0.0 or ev.kind == "ram":
		return far
	for e in game.enemies:
		var to: Vector2 = e.pos2 - game.player.pos2
		if not e.dead and absf(face.angle_to(to)) < 0.7:
			far = minf(far, maxf(0.0, to.length() - e.radius - 0.6))
	return far

# The pose for robot_body.gd.
func pose() -> Dictionary:
	return {"rig": combo.rig(), "rig_w": combo.weight, "face": atan2(face.x, face.y)}

func lift() -> float:
	return 0.0 if game.player.air else combo.lift()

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
	across = across.normalized() if across.length() > 0.05 else Vector3(-face.y, 0, face.x)
	# The halves lie side by side, touching, and open a little just before the fold.
	var wide := float(T.v.cord_thick) * (1.04 + 0.35 * smoothstep(0.7, 0.9, a)) * sqrt(maxf(0.0, 1.0 - pow(a, 12.0)))
	return hand + dir * (a * reach() - 0.12) + across * wide * (-1.0 if i < N / 2 else 1.0)

# Put the club in the fist, once the body has been posed.
func follow(delta: float, body: Node3D) -> void:
	if not busy():
		return
	hand = body.hand().origin
	var dir := Vector3(face.x * 0.75 - face.y * 0.35, -0.55, face.y * 0.75 + face.x * 0.35).normalized()
	var swung: Vector3 = body.club_dir(combo.rig(), body.model.global_rotation.y)
	dir = dir.slerp(swung, combo.weight) if dir.dot(swung) > -0.99 else swung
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
		var trail := _late(far * far * LAG)
		# It drags behind, but never so far that it bows into a hoop.
		var off := trail.angle_to(dir)
		if off > 0.9 * far and off < 3.1:
			trail = dir.slerp(trail, 0.9 * far / off)
		var at := _place(i, trail)
		# It lies on whatever it comes down on.
		at.y = maxf(at.y, game.level.top_at(Vector2(at.x, at.z)) + float(T.v.cord_thick))
		p[i] = at
		v[i] = (at - was[i]) / maxf(delta, 0.001)
	if ev.get("hit", false):
		_hit()
	if ev.get("slam", false):
		var end := tip()
		_slam(Vector2(end.x, end.z), face)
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

# The tuning sets a plain blow; each move is heavier or lighter than that.
func _hurt() -> float:
	return float(T.v.whip_hurt) * float(ev.dmg) / 30.0

# Whatever the moving cable touches gets hit, once a blow.
func _hit() -> void:
	var mine: Vector2 = game.player.pos2
	for e in game.enemies.duplicate():
		if e.dead or e.grabbed or e in struck or e.pos2.distance_to(mine) > reach() + e.radius + 1.0:
			continue
		if ev.kind == "ram":
			if e.pos2.distance_to(mine) < e.radius + 0.75:
				_club(e, ((e.pos2 - mine).normalized() * 0.5 + face).normalized(), Vector3(e.pos2.x, 1.0, e.pos2.y))
			continue
		# A punch with the gun arm: only what is right in front of you.
		if ev.kind == "jab":
			if e.pos2.distance_to(mine) < e.radius + 1.1 and absf(face.angle_to(e.pos2 - mine)) < 0.6 and not game.level._tall_between(mine, e.pos2, -1):
				var front: Vector2 = e.pos2 - (e.pos2 - mine).normalized() * e.radius
				_club(e, face, Vector3(front.x, 1.1, front.y))
			continue
		for i in range(5, N - 5):
			if v[i].length() < 3.0 or p[i].y > e.height + 1.7:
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
	if v[N / 2].length() > 6.0:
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
	game.camera_kick(face * 0.35, 0.4 + 0.2 * charge + 0.2 * fallen)
	game._freeze(70)
	game.level.smash(at, 0.7, ["glass", "wood", "concrete", "pillar"], 90.0 * (1.0 + charge), (at - game.player.pos2).normalized())
	for e in game.enemies.duplicate():
		if not e.dead and not e in struck and not e.grabbed and e.pos2.distance_to(at) < e.radius + wide and not game.level._tall_between(at, e.pos2, -1):
			_club(e, (e.pos2 - at).normalized() if e.pos2.distance_to(at) > 0.05 else heading, Vector3(e.pos2.x, 0.8, e.pos2.y))

func _club(e: Node, way: Vector2, at: Vector3) -> void:
	struck.append(e)
	var heavy: bool = ev.kind in ["slam", "launch", "ram", "spin"] or charge > 0.5
	game._hit_enemy(e, {"d": way, "dmg": _hurt(), "f": float(T.v.whip_shove) * (0.6 + float(ev.shove) / 15.0)}, -1, at)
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
	if live() and ev.kind != "jab":
		game.arc_from(e, _hurt() * 0.5)

# ---------------- looks ----------------

func _remember(_delta: float) -> void:
	if ev.get("hit", false) and ev.kind != "jab" and v[N / 2].length() > 7.0:
		# A few spots a frame, so a fast swing still draws a smooth curve. Only the outer end leaves a streak.
		for k in range(3, -1, -1):
			var dir := _late(LAG + _delta * k / 4.0)
			var from := hand.lerp(_hand_was, k / 4.0)
			_past.push_front([from + dir * reach() * 0.8, from + dir * (reach() - 0.05)])
		while _past.size() > 32:
			_past.pop_back()
	elif _past.size():
		_past.resize(maxi(0, _past.size() - 6))
	_hand_was = hand

func draw() -> void:
	if not busy() or p.size() == 0:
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
	_head.transform = _frame(tip(), p[end + 3] - p[end - 3], tip() - (p[end - 3] + p[end + 3]) / 2.0).scaled_local(fat)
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
			_trail.surface_set_color(Color(tone.r, tone.g, tone.b) * 0.13 * fade)
			_trail.surface_add_vertex(_past[i][1])
		_trail.surface_end()

static func _frame(at: Vector3, across: Vector3, along: Vector3) -> Transform3D:
	var y := along.normalized()
	var x := (across - y * across.dot(y)).normalized()
	if x.length() < 0.5:
		x = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)
