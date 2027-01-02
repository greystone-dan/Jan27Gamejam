# Carabiners on his hips and clip-ons for the loop.
#   Carabiner: with the loop on something, right click clips it to his hip and frees his hand.
#   Clip-on: a tool snapped onto the far bend of the loop (the cable has no free end).
extends Node3D

const BARE := 0
const HOOK := 1
const MAGNET := 2
const WEIGHT := 3
const CLIPS := [
	["BARE LOOP", "catches, pulls, throws"],
	["CRANE HOOK", "catch a robot and wind: rips a piece off"],
	["LIFTING MAGNET", "throw into scrap to pick it all up, E again flings it"],
	["DROP WEIGHT", "throws slam the floor, melee hits harder and slower"],
]
const MINE := 5.0          # his weight, as the throw has it
const HURL := 17.0

var game: Node
var clip := BARE
var ties: Array = []       # {"hold", "len", "pull", "speed", "stuck"}
var load: Array = []       # loose things on the magnet
var flying: Array = []     # the ones just flung
var _mesh := ImmediateMesh.new()
var _paint := StandardMaterial3D.new()
var _tool: Node3D
var _base_hurt := 0.0
var _base_time := 0.0
var _tripped := {}
var _refill := 0.0
var _load_for := 0.0
var _clip_soon := 0.0     # right click while the loop is still in the air

func _ready() -> void:
	var m := MeshInstance3D.new()
	m.mesh = _mesh
	add_child(m)
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.vertex_color_use_as_albedo = true
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tool = Node3D.new()
	add_child(_tool)
	_base_hurt = float(game.T.v.whip_hurt)
	_base_time = float(game.T.v.whip_time)

func _exit_tree() -> void:
	game.T.v.whip_hurt = _base_hurt
	game.T.v.whip_time = _base_time

# ---------------- clip-ons ----------------

func select(i: int) -> void:
	if i == clip:
		return
	if game.hook.state != "off":
		game.hook.drop()
	drop_load()
	clip = i
	game.T.v.whip_hurt = _base_hurt * (1.9 if i == WEIGHT else 1.0)
	game.T.v.whip_time = _base_time * (1.35 if i == WEIGHT else 1.0)
	for n in _tool.get_children():
		n.queue_free()
	var steel := _flat(Color(0.55, 0.57, 0.6))
	var yellow := _flat(Color(0.95, 0.65, 0.05))
	var black := _flat(Color(0.08, 0.08, 0.08))
	match i:
		HOOK:
			_box(Vector3(0.09, 0.36, 0.09), steel, Vector3(0, -0.1, 0))
			_box(Vector3(0.24, 0.09, 0.09), steel, Vector3(0.08, -0.3, 0))
			_box(Vector3(0.09, 0.2, 0.09), yellow, Vector3(0.18, -0.22, 0))
		MAGNET:
			_box(Vector3(0.48, 0.14, 0.48), yellow, Vector3.ZERO)
			_box(Vector3(0.34, 0.06, 0.34), black, Vector3(0, -0.1, 0))
		WEIGHT:
			_box(Vector3(0.42, 0.42, 0.42), black, Vector3.ZERO)
			_box(Vector3(0.44, 0.09, 0.44), yellow, Vector3.ZERO)
	game.sfx.play("clank", -6.0, 1.4)
	game.hud.say("%s\n%s" % [CLIPS[i][0], CLIPS[i][1].to_upper()], 1.8)

func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c * 0.25
	return m

func _box(size: Vector3, mat: Material, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = at
	_tool.add_child(m)

func slam(at: Vector3) -> void:
	var spot := Vector2(at.x, at.z)
	var floor_at := Vector3(at.x, 0.05, at.z)
	game.fx.debris(floor_at, Vector3.UP, Color(0.3, 0.3, 0.3), 14, 7.0, 0.8)
	game.fx.spray(floor_at, Vector3.UP, Color(1.0, 0.75, 0.4), 30, 10.0, 1.0, 0.4)
	game.fx.wave(floor_at, 2.6, 9.0, 0.6, 0.5)
	game.sfx.play("boom", -6.0, 1.4)
	game.sfx.play("clank", 0.0, 0.45)
	game.camera_kick(Vector2.ZERO, 0.4)
	game.props.push(Vector3(at.x, 0.0, at.z), 3.5, 10.0)
	for e in game.enemies.duplicate():
		var far: float = e.pos2.distance_to(spot) - e.radius
		if e.dead or far > 2.0:
			continue
		var way: Vector2 = (e.pos2 - spot).normalized()
		_hurt(e, lerpf(55.0, 25.0, clampf(far / 2.0, 0.0, 1.0)), way, 12.0)

func rip(e: Node) -> void:
	var way: Vector2 = (game.player.pos2 - e.pos2).normalized()
	var from := Vector3(e.pos2.x, 1.1, e.pos2.y)
	var piece: RigidBody3D = game.props.add("case", from + Vector3(way.x, 0.2, way.y) * (e.radius + 0.3))
	piece.knock(Vector3(way.x, 0.45, way.y).normalized(), 8.0)
	game.fx.spray(from, Vector3(way.x, 0.4, way.y), Color(1.0, 0.75, 0.35), 30, 11.0, 1.0, 0.3)
	game.fx.arc(from, piece.global_position, 0.25, 0.04)
	game.sfx.play("wrench", 2.0, 0.8)
	game.sfx.play("clank", 0.0, 0.7)
	game.camera_kick(way * 0.3, 0.35)
	game.hud.say("TORN OFF", 0.8)
	_hurt(e, 40.0, -way, 2.0)

# The magnet takes every loose thing close to where it lands.
func gather(at: Vector3) -> bool:
	var found: Array = game.props.live().filter(func(b: RigidBody3D) -> bool:
		return b.life >= 900.0 and b.mass <= 20.0 and not tied({"body": b}) and Vector2(b.global_position.x - at.x, b.global_position.z - at.z).length() < 2.8)
	if found.is_empty():
		return false
	load = found.slice(0, 6)
	# They ride bunched together and must not knock each other off line.
	_through(load, true)
	_load_for = 0.0
	game.sfx.play("clank", 0.0, 1.2)
	game.fx.light(at + Vector3.UP * 0.4, Color(0.4, 0.8, 1.0), 4.0, 5.0, 0.2)
	game.hud.say("GOT %d   PRESS E TO FLING" % load.size(), 1.6)
	return true

func fling() -> void:
	var aim: Vector2 = game.player.aim
	# All of it goes for the robot nearest the line you are aiming along.
	var mark: Node = null
	var best := 0.3
	for e in game.enemies:
		var off := absf(aim.angle_to(e.pos2 - game.player.pos2))
		if not e.dead and off < best and e.pos2.distance_to(game.player.pos2) < 14.0:
			best = off
			mark = e
	for i in load.size():
		var b: RigidBody3D = load[i]
		if is_instance_valid(b):
			flying.append({"b": b, "way": aim.rotated((i - (load.size() - 1) * 0.5) * 0.06), "mark": mark, "t": 0.0, "was": Vector2(b.global_position.x, b.global_position.z)})
	var flew := load
	load = []
	get_tree().create_timer(0.8, false).timeout.connect(func() -> void: _through(flew, false))
	game.sfx.play("dash", -2.0, 0.7)
	game.camera_kick(aim * 0.4, 0.3)

# Flung scrap is driven flat and fast for a moment, and the first robot in its way takes it.
func _fly_scrap(delta: float) -> void:
	for i in range(flying.size() - 1, -1, -1):
		var f: Dictionary = flying[i]
		if not is_instance_valid(f.b) or f.b.is_queued_for_deletion():
			flying.remove_at(i)
			continue
		var b: RigidBody3D = f.b
		f.t = float(f.t) + delta
		var at := Vector2(b.global_position.x, b.global_position.z)
		var struck: Node = null
		for e in game.enemies:
			if not e.dead and Geometry2D.get_closest_point_to_segment(e.pos2, f.was, at).distance_to(e.pos2) < e.radius + b.r + 0.15:
				struck = e
				break
		var way: Vector2 = f.way
		if struck:
			flying.remove_at(i)
			b.linear_velocity = Vector3(-way.x * 4.0, 3.0, -way.y * 4.0)
			game.fx.spray(b.global_position, Vector3(-way.x, 0.5, -way.y), Color(1.0, 0.75, 0.4), 18, 9.0, 1.0, 0.3)
			game.sfx.play("clank", 0.0, 0.7)
			game.camera_kick(way * 0.2, 0.25)
			_hurt(struck, 20.0 + 1.2 * b.mass, way, 10.0)
			continue
		if is_instance_valid(f.mark) and not f.mark.dead:
			way = way.slerp((f.mark.pos2 - at).normalized(), minf(1.0, delta * 12.0))
			f.way = way
		# Stopped dead: it met a wall.
		if float(f.t) > 0.7 or float(f.t) > 0.12 and at.distance_to(f.was) < 4.0 * delta:
			flying.remove_at(i)
			continue
		f.was = at
		b.wake()
		b.linear_velocity = Vector3(way.x * 19.0, (1.0 - b.global_position.y) * 8.0, way.y * 19.0)

func drop_load() -> void:
	_through(load, false)
	load = []

# Whether these pass through one another.
func _through(bodies: Array, on: bool) -> void:
	for a in bodies:
		for b in bodies:
			if is_instance_valid(a) and is_instance_valid(b) and a != b:
				if on:
					a.add_collision_exception_with(b)
				else:
					a.remove_collision_exception_with(b)

func _carry_load(delta: float) -> void:
	_load_for += delta
	var p: Node3D = game.player
	load = load.filter(func(b: Variant) -> bool: return is_instance_valid(b) and not b.is_queued_for_deletion())
	var side := Vector2(-p.aim.y, p.aim.x)
	for i in load.size():
		var b: RigidBody3D = load[i]
		var out: Vector2 = p.pos2 + p.aim * (1.5 + 0.35 * (i / 3)) + side * ((i % 3) - 1) * 0.55
		var goal := Vector3(out.x, 1.1 + sin(_load_for * 5.0 + i) * 0.08, out.y)
		b.wake()
		b.linear_velocity = (goal - b.global_position) * 9.0
		b.angular_velocity *= 0.9

# ---------------- carabiners ----------------

func tied(hold: Dictionary) -> bool:
	for t in ties:
		for k in ["e", "body", "b"]:
			if hold.has(k) and is_same(hold[k], t.hold.get(k)):
				return true
		if hold.get("kind", "") == "ring" and t.hold.kind == "ring" and hold.p == t.hold.p:
			return true
	return false

# Right click.
func carabiner() -> void:
	var h: Node3D = game.hook
	# What was on the loop may have just broken apart.
	if h.state in ["stuck", "held"] and not h.what.is_empty() and h.what.kind != "pulley" and not _alive(h.what):
		return
	if h.state == "out":
		_clip_soon = 1.2
	elif h.state in ["stuck", "held"] and not h.what.is_empty() and h.what.kind != "pulley":
		if ties.size() >= 2:
			game.hud.say("BOTH CARABINERS ARE FULL", 1.0)
			return
		var hold: Dictionary = h.what.duplicate()
		h.drop()
		var far: float = game.player.pos2.distance_to(_at(hold))
		ties.append({"hold": hold, "len": clampf(far + 0.4, 1.8, 10.0), "speed": 0.0, "stuck": 0.0})
		game.sfx.play("clank", -2.0, 1.8)
		game.hud.say("CLIPPED TO YOUR HIP\n%s" % ("HOLD Q TO SLAM THEM TOGETHER" if ties.size() == 2 else "THROW AGAIN, OR HOLD Q TO REEL IT IN"), 1.8)
	elif h.state in ["off", "ready"] and not ties.is_empty():
		ties.pop_back()
		game.sfx.play("click", -2.0, 0.8)
		game.hud.say("UNCLIPPED", 0.8)

func _alive(hold: Dictionary) -> bool:
	match hold.kind:
		"foe": return is_instance_valid(hold.e) and not hold.e.dead
		"loose": return is_instance_valid(hold.body) and not hold.body.is_queued_for_deletion()
	return true

func _at(hold: Dictionary) -> Vector2:
	match hold.kind:
		"foe": return hold.e.pos2
		"loose": return Vector2(hold.body.global_position.x, hold.body.global_position.z)
		"block": return hold.b.p
	return hold.p

func _top(hold: Dictionary) -> Vector3:
	match hold.kind:
		"foe": return Vector3(hold.e.pos2.x, 0.85, hold.e.pos2.y)
		"loose": return hold.body.global_position
	var p := _at(hold)
	return Vector3(p.x, float(hold.get("high", 0.7)), p.y)

# How much it weighs. INF will not move.
func _mass(hold: Dictionary) -> float:
	match hold.kind:
		"foe": return game.hook.weight(hold.e)
		"loose": return hold.body.mass / 10.0
	return INF

func _radius(hold: Dictionary) -> float:
	match hold.kind:
		"foe": return hold.e.radius
		"loose": return hold.body.r
	return 0.25

# Moves one end of a line by this much.
func _move(hold: Dictionary, by: Vector2, delta: float) -> void:
	match hold.kind:
		"foe":
			var e: Node = hold.e
			var to: Vector2 = game.level.resolve(e.pos2 + by, e.radius, false)
			if e.practice():
				e.home += to - e.pos2
			e.pos2 = to
			e.position = Vector3(to.x, e.position.y, to.y)
			# Dragged, it is off balance. Left slack, it can still come at you.
			if by.length() > 0.01:
				e.stagger = maxf(e.stagger, 0.2)
				e.vel = Vector2.ZERO
		"loose":
			var b: RigidBody3D = hold.body
			b.wake()
			var v := by / maxf(delta, 0.001)
			b.linear_velocity = Vector3(v.x, maxf(b.linear_velocity.y, 0.6 if v.length() > 4.0 else -1.0), v.y).limit_length(18.0)
			if v.length() > 5.0:
				b.hot = 0.4
				if not b in game.props._hot:
					b.struck = []
					game.props._hot.append(b)

func _hurt(e: Node, amount: float, way: Vector2, force: float) -> void:
	e.stagger = maxf(e.stagger, 0.8)
	if e.damage(amount, way, force):
		game._kill(e, way)
	elif not e.practice() and e.type != "assembler":
		e.fall(way, 1.0)

# Winding with the loop on one thing and another clipped: the two come together.
func crash(i: int, other: Dictionary, delta: float) -> void:
	var t: Dictionary = ties[i]
	var a: Dictionary = t.hold
	if not _alive(a) or not _alive(other):
		return
	var pa := _at(a)
	var pb := _at(other)
	var ma := _mass(a)
	var mb := _mass(other)
	if ma == INF and mb == INF:
		game.hud.say("BOTH ARE BOLTED DOWN", 0.8)
		return
	# The cable runs through him, so winding takes from both sides: the clipped length no longer holds.
	t.winding = 2
	t.speed = move_toward(float(t.speed), 15.0, 34.0 * delta)
	var share := 1.0 if mb == INF else (0.0 if ma == INF else mb / (ma + mb))
	var way := (pb - pa).normalized()
	var step := float(t.speed) * delta
	_move(a, way * step * share, delta)
	_move(other, -way * step * (1.0 - share), delta)
	var gap := _at(a).distance_to(_at(other))
	# Judged frame to frame: something loose only moves when the physics gets to it.
	var last: float = t.get("gap", INF)
	t.gap = gap
	t.stuck = float(t.stuck) + delta if last - gap < step * 0.2 else 0.0
	if gap < _radius(a) + _radius(other) + 0.35:
		_impact(a, other, float(t.speed), way)
		ties.remove_at(i)
		game.hook.drop()
		game.player.reel_spent = true
	elif float(t.stuck) > 0.6:
		game.hud.say("SNAGGED", 0.8)
		game.sfx.play("clank", -2.0, 0.6)
		t.speed = 0.0
		t.stuck = 0.0
		t.erase("gap")
		game.hook.drop()
		game.player.reel_spent = true

func _impact(a: Dictionary, b: Dictionary, speed: float, way: Vector2) -> void:
	var mid := (_top(a) + _top(b)) * 0.5
	game.fx.spray(mid, Vector3.UP, Color(1.0, 0.75, 0.4), 40, 13.0, 1.4, 0.4)
	game.fx.light(mid, Color(1.0, 0.8, 0.5), 6.0, 7.0, 0.12)
	game.sfx.play("boom", -8.0, 1.6)
	game.sfx.play("clank", 2.0, 0.6)
	game.camera_kick(way * 0.4, 0.45)
	game._freeze(60)
	var hurt := 15.0 + speed * 3.0
	for pair in [[a, b, -way], [b, a, way]]:
		var h: Dictionary = pair[0]
		var heavy := minf(_mass(pair[1]), 5.0)
		if h.kind == "foe":
			_hurt(h.e, hurt * clampf(0.6 + heavy * 0.25, 0.7, 1.6), pair[2], 5.0)
		elif h.kind == "loose":
			h.body.knock(Vector3(pair[2].x, 0.6, pair[2].y).normalized(), speed * 0.4)

# ---------------- every frame ----------------

func step(delta: float) -> void:
	if delta <= 0.0:
		return
	var p: Node3D = game.player
	if _clip_soon > 0.0:
		_clip_soon -= delta
		if game.hook.state == "stuck":
			_clip_soon = 0.0
			carabiner()
	ties = ties.filter(func(t: Dictionary) -> bool: return _alive(t.hold))
	var reel: bool = Input.is_physical_key_pressed(KEY_Q) or game.fake_reel
	if reel and ties.size() == 2:
		crash(1, ties[0].hold, delta)
		# crash() took the second one off if they met; the first goes with it.
		if ties.size() == 1:
			ties.clear()
	else:
		for t in ties:
			if int(t.get("winding", 0)) > 0:
				t.winding -= 1
				# Let go part way and it stays where it got to.
				t.len = maxf(1.8, game.player.pos2.distance_to(_at(t.hold)) + 0.2)
				t.was = _at(t.hold)
				continue
			t.speed = 0.0
			if reel:
				t.len = move_toward(float(t.len), 1.2 + _radius(t.hold), 6.0 * delta)
			_keep(t, delta)
	for t in ties:
		_trip(t, delta)
	# A drum wedged against a robot can otherwise be spat out at silly speeds.
	for b: RigidBody3D in game.props.live():
		if not b.sleeping and b.linear_velocity.length() > 24.0:
			b.linear_velocity = b.linear_velocity.limit_length(24.0)
	_fly_scrap(delta)
	_carry_load(delta)
	_refill_room(delta)

# One clipped line: as long as it was when clipped, and it holds.
func _keep(t: Dictionary, delta: float) -> void:
	var p: Node3D = game.player
	var h: Dictionary = t.hold
	var at := _at(h)
	var old: Vector2 = t.get("was", at)
	var m := _mass(h)
	var swing: Vector2 = (at - old) / delta
	# Something light on the end keeps moving, so turning and running swing it round you.
	if h.kind == "foe" and m < 3.0 and swing.length() > 3.0:
		var coast := swing.limit_length(14.0) * exp(-delta * 1.4)
		_move(h, coast * delta, delta)
		at = _at(h)
	var over: float = p.pos2.distance_to(at) - float(t.len)
	if over > 0.0:
		var out: Vector2 = (at - p.pos2).normalized()
		var his := 1.0 if m == INF else m / (m + MINE) if m >= 3.0 else 0.06
		if his > 0.0:
			p.pos2 = game.level.resolve(p.pos2 + out * over * his, 0.35)
			p.vel -= out * minf(0.0, p.vel.dot(out)) * his
		if m != INF:
			_move(h, -out * over * (1.0 - his), delta)
	t.was = _at(h)
	t.swing = swing
	# A robot swung on the end of it bowls the others over.
	if h.kind == "foe" and swing.length() > 5.0:
		for e in game.enemies.duplicate():
			if e != h.e and not e.dead and e.pos2.distance_to(h.e.pos2) < e.radius + h.e.radius + 0.1 and _ready_to_trip(e, 0.7):
				var way: Vector2 = (e.pos2 - h.e.pos2).normalized()
				game.sfx.play("clank", 0.0, 0.8)
				game.camera_kick(way * 0.2, 0.25)
				_hurt(e, swing.length() * 2.5, way, 8.0)
				_hurt(h.e, swing.length() * 1.5, -way, 2.0)
				t.was = _at(h)
				if not _alive(h):
					return

func _ready_to_trip(e: Node, wait: float) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now < float(_tripped.get(e.get_instance_id(), 0.0)):
		return false
	_tripped[e.get_instance_id()] = now + wait
	return true

# A tight line at shin height takes the legs from whatever it sweeps through.
func _trip(t: Dictionary, _delta: float) -> void:
	var p: Node3D = game.player
	var at := _at(t.hold)
	if p.pos2.distance_to(at) < float(t.len) * 0.8:
		return
	for e in game.enemies.duplicate():
		if e.dead or tied({"e": e}) or e.type in ["barrel", "assembler"] or e.born > 0.0:
			continue
		var near := Geometry2D.get_closest_point_to_segment(e.pos2, p.pos2, at)
		var moving: float = (p.vel - e.vel).length() + Vector2(t.get("swing", Vector2.ZERO)).length()
		if near.distance_to(e.pos2) < e.radius and near.distance_to(p.pos2) > 0.9 and moving > 2.5 and _ready_to_trip(e, 2.0):
			game.sfx.play("clank", -6.0, 1.1)
			e.trip()
			e.fall((p.vel - e.vel).normalized() if p.vel.length() > 0.5 else e.vel.normalized(), 1.2)

func _refill_room(delta: float) -> void:
	if game.room_name != "rig" or not game.enemies.is_empty():
		_refill = 0.0
		return
	_refill += delta
	if _refill > 3.0:
		_refill = 0.0
		game.put_foes()

# ---------------- drawing ----------------

func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	var p: Node3D = game.player
	var h: Node3D = game.hook
	var ties_now := ties.filter(func(t: Dictionary) -> bool: return _alive(t.hold))
	var lines: Array = []
	for i in ties_now.size():
		var side := Vector2(-p.aim.y, p.aim.x) * (0.32 if i == 0 else -0.32)
		var hip := Vector3(p.pos2.x + side.x, p.position.y + 0.9, p.pos2.y + side.y)
		var t: Dictionary = ties_now[i]
		var end := _top(t.hold)
		var slack := maxf(0.0, float(t.len) - p.pos2.distance_to(_at(t.hold)))
		lines.append([hip, end, minf(slack * 0.35, 0.8), _radius(t.hold)])
	for b in load:
		if is_instance_valid(b):
			lines.append([p.hand(), b.global_position, 0.0, 0.0])
	if not lines.is_empty():
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _paint)
		for l in lines:
			_line(l[0], l[1], l[2], l[3])
		_mesh.surface_end()
	# The clip-on rides the far bend of the loop.
	_tool.visible = clip != BARE
	if clip != BARE:
		var at: Vector3 = p.hand() + Vector3(0, -0.1, 0)
		if game.club.busy() and game.club.p.size() > 0:
			at = game.club.tip()
		elif h.state in ["out", "stuck", "ready"]:
			at = h.arm()._head
		_tool.global_position = at

# A striped cable from his hip to what is clipped, with the loop round the far end.
func _line(a: Vector3, b: Vector3, sag: float, ring: float) -> void:
	var yellow := Color(0.95, 0.68, 0.05) if load.is_empty() else Color(0.35, 0.8, 1.0)
	var n := 22
	var last := a
	for i in range(1, n + 1):
		var u := float(i) / n
		var next := a.lerp(b, u) + Vector3.DOWN * sag * 4.0 * u * (1.0 - u)
		_strip(last, next, yellow if i % 2 == 0 else Color(0.07, 0.07, 0.07))
		last = next
	if ring > 0.0:
		for i in 16:
			var from := Vector2.from_angle(i * TAU / 16.0) * (ring + 0.08)
			var to := Vector2.from_angle((i + 1) * TAU / 16.0) * (ring + 0.08)
			_strip(b + Vector3(from.x, 0, from.y), b + Vector3(to.x, 0, to.y), yellow if i % 2 == 0 else Color(0.07, 0.07, 0.07))

func _strip(a: Vector3, b: Vector3, colour: Color) -> void:
	var along := (b - a).normalized()
	for side: Vector3 in [along.cross(Vector3.UP), Vector3.UP]:
		var w := side.normalized() * 0.036
		if w == Vector3.ZERO:
			continue
		for v in [a - w, a + w, b + w, a - w, b + w, b - w]:
			_mesh.surface_set_color(colour)
			_mesh.surface_add_vertex(v)
