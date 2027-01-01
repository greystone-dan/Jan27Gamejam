extends Node3D
# The working end of your own cable, drawn off the small winch on your back: whatever is out
# here is not there to walk with. Throw it, fire it, or swing a doubled length of it as a whip.
# The line you throw from the small winch on your back. It is a real rope: points that fall,
# drag and pull on each other. Hold the throw button and the head hangs from your hand and swings
# with the mouse; let go and it flies the way you flicked. Once it bites, reeling (X) pulls you to
# something solid, and pulls light things to you.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const POINTS := 18

var game: Node
# off, ready, out, stuck, held (something in your grip), swing
var state := "off"
var pts := PackedVector3Array()
var old := PackedVector3Array()
var length := 1.0
var what := {}
var held := false
var zip := false
# Fired from the launcher: flies flat and fast, and reels in by itself.
var fast := false
var auto := false
var flight := 0.0
var wait := 0.0
var grip := 0.0
# Things you have thrown: {"e", "v", "t"}
var flung: Array = []
# The whip: how far through the swing, which way, which blow of the three, and who it has hit.
var swing := 0.0
var side := 1.0
var blow := 0
var since := 9.0
var whip_held := 0.0
var struck_by := {}
var whirl := false
const LIGHT := ["scrapper", "gunner", "drone", "dummy", "mover", "barrel"]
var _line: MultiMesh
var _head: Node3D
var _time := 0.0
var _hit_wait := 0.0

func _ready() -> void:
	var hose := CylinderMesh.new()
	hose.top_radius = 0.045
	hose.bottom_radius = 0.045
	hose.height = 1.0
	hose.radial_segments = 8
	hose.rings = 1
	hose.material = B.mat(Color(0.025, 0.025, 0.028), 0.1, 0.35)
	_line = MultiMesh.new()
	_line.transform_format = MultiMesh.TRANSFORM_3D
	_line.mesh = hose
	_line.instance_count = POINTS - 1
	var n := MultiMeshInstance3D.new()
	n.multimesh = _line
	n.custom_aabb = AABB(Vector3(-40, -6, -40), Vector3(80, 16, 80))
	add_child(n)
	_head = Node3D.new()
	add_child(_head)
	var iron := B.mat(Color(0.3, 0.3, 0.3), 0.75, 0.35)
	B.ball(_head, 0.11, iron)
	for i in 3:
		var a := i * TAU / 3.0
		B.box(_head, Vector3(0.05, 0.05, 0.24), iron, Vector3(sin(a), 0, cos(a)) * 0.14, Vector3(0.5, a, 0))
	B.ball(_head, 0.05, B.mat(Color(0.05, 0.1, 0.12), 0, 1, Color(0.4, 0.85, 1.0), 4.0), Vector3(0, 0.1, 0))
	visible = false

# Cable in use here, which the main run cannot use.
func taken() -> float:
	if state in ["ready", "swing"]:
		return 1.2
	return length if state in ["out", "stuck"] else 0.0

# Tap: a slash, left then right, then a long overhead crack. Hold: whirl it round you.
func whip(tapped: bool, down: bool, delta: float) -> void:
	since += delta
	whip_held = whip_held + delta if down else 0.0
	if state == "swing":
		_swing(delta, down)
		return
	if not (tapped or (whip_held > 0.35 and since > 0.1)) or not state in ["off", "ready"]:
		return
	whirl = not tapped
	blow = (blow + 1) % 3 if since < 0.6 and not whirl else 0
	side = -side
	swing = 0.0
	struck_by = {}
	state = "swing"
	visible = true
	game.player.fire_wait = maxf(game.player.fire_wait, 0.25)
	game.sfx.play("dash", -4.0, 1.3 if blow < 2 else 0.9)
	_swing(0.0, down)

func _reach() -> float:
	return float(T.v.whip_length) * (1.45 if blow == 2 else 1.0)

# Where the blade points at this moment, as a turn from your aim.
func _angle() -> float:
	if whirl:
		return side * swing * TAU
	var k := clampf(swing, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	return side * lerpf(-1.0, 1.0, k) * (0.35 if blow == 2 else 1.35)

func _swing(delta: float, down: bool) -> void:
	var p: Node3D = game.player
	swing += delta / (float(T.v.whip_time) * (1.7 if whirl else (1.25 if blow == 2 else 1.0)))
	p.fire_wait = maxf(p.fire_wait, 0.08)
	if swing >= 1.0:
		if whirl and down:
			swing -= 1.0
			struck_by = {}
			game.sfx.play("dash", -8.0, 1.2, 0.1)
		else:
			since = 0.0
			drop()
			return
	var at := Vector3(p.position.x, p.position.y + 1.1, p.position.z)
	var turn := _angle()
	var far := _reach()
	# The overhead blow unrolls toward its end.
	if blow == 2 and not whirl:
		far *= lerpf(0.35, 1.0, clampf(swing * 1.6, 0.0, 1.0))
	pts.resize(POINTS)
	old.resize(POINTS)
	var half := (POINTS - 1) / 2.0
	for i in POINTS:
		# Out along one side and back along the other: a loop.
		var k := 1.0 - absf(i - half) / half
		var lag := side * k * k * (0.75 if whirl else 0.9 * sin(clampf(swing, 0.0, 1.0) * PI))
		var apart := (1.0 if i < half else -1.0) * 0.1 * sin(k * PI * 0.9 + 0.3)
		var dir: Vector2 = p.aim.rotated(turn - lag)
		var spot := dir * (0.3 + far * k) + dir.orthogonal() * apart
		var up := -0.25 * k + (sin(clampf(1.0 - swing, 0.0, 1.0) * PI) * 1.1 * k if blow == 2 else 0.0)
		pts[i] = at + Vector3(spot.x, up, spot.y)
		old[i] = pts[i]
	_strike(p, p.aim.rotated(turn - side * 0.45), p.aim.rotated(turn), far + 0.3)

func _strike(p: Node3D, late: Vector2, early: Vector2, far: float) -> void:
	var hurt := float(T.v.whip_hurt) * (1.8 if blow == 2 else 1.0) * (0.85 if whirl else 1.0)
	var mine: Vector2 = p.pos2
	var heading := early.orthogonal() * -side if blow < 2 else early
	for e in game.enemies.duplicate():
		if e.dead or e.grabbed or struck_by.has(e) or e.pos2.distance_to(mine) > far + e.radius:
			continue
		var close := INF
		for d: Vector2 in [late, early]:
			close = minf(close, e.pos2.distance_to(Geometry2D.get_closest_point_to_segment(e.pos2, mine, mine + d * far)))
		if close > e.radius + 0.2 or game.level._tall_between(mine, e.pos2, -1):
			continue
		struck_by[e] = true
		var away: Vector2 = ((e.pos2 - mine).normalized() * 0.6 + heading * 0.6).normalized()
		game._hit_enemy(e, {"d": away, "dmg": hurt, "f": float(T.v.whip_shove)}, -1, Vector3(e.pos2.x, 1.0, e.pos2.y))
		if not e.dead:
			e.stagger = maxf(e.stagger, 0.35)
		game.camera_kick(away * 0.25, 0.22)
		game.sfx.play("cord", -2.0, 1.4, 0.1)
	# It breaks glass and knocks shots back where they came from.
	game.level.smash(mine + early * far * 0.7, 0.5, ["glass"], 1000.0, early)
	for i in range(game.bolts.size() - 1, -1, -1):
		var b: Dictionary = game.bolts[i]
		var near := Geometry2D.get_closest_point_to_segment(b.p, mine, mine + early * far)
		if b.p.distance_to(near) < 0.7:
			game.bullet(b.p, -b.d, 60.0, 24.0, 4.0, 0.6, false)
			game.fx.spray(b.n.position, Vector3(-b.d.x, 0.3, -b.d.y), Color(0.6, 0.85, 1.0), 10, 9.0, 0.8, 0.2)
			game.sfx.play("clank", -4.0, 1.5)
			b.n.queue_free()
			game.bolts.remove_at(i)

func _hand() -> Vector3:
	var p: Node3D = game.player
	var side := Vector2(-p.aim.y, p.aim.x) * 0.45
	return Vector3(p.position.x + side.x, p.position.y + (1.95 if state == "ready" else 1.1), p.position.z + side.y)

func _lay(at: Vector3) -> void:
	pts.resize(POINTS)
	old.resize(POINTS)
	for i in POINTS:
		pts[i] = at + Vector3.DOWN * 0.05 * i
		old[i] = pts[i]

func drop() -> void:
	if state == "held" and is_instance_valid(what.e) and not what.e.dead:
		_put_down(what.e)
	auto = false
	fast = false
	state = "off"
	what = {}
	zip = false
	visible = false

# pressed: the throw button. flick: how the mouse is moving over the floor, in screen heights a second.
func control(pressed: bool, flick: Vector2, delta: float) -> void:
	_time += delta
	_hit_wait -= delta
	wait -= delta
	flight += delta
	_move_flung(delta)
	if pressed and not held:
		if state == "held":
			fling()
		elif state == "stuck" or state == "out":
			drop()
			game.sfx.play("click", -4.0, 0.7)
		else:
			state = "ready"
			length = 1.05
			_lay(_hand())
			visible = true
	elif not pressed and held and state == "ready":
		_throw(flick)
	held = pressed
	if state in ["off", "swing"]:
		return
	if state == "held":
		_carry(delta)
		return
	_simulate(delta, flick)
	if state == "out" and fast and flight > 0.62:
		drop()
		return
	if state == "out":
		_look_for_hold()
	elif state == "stuck":
		_keep_hold()

# The launcher button: fire the line, let go of it, or fling what you are holding.
func launch() -> void:
	if state == "held":
		fling()
	elif state == "stuck" or state == "out":
		drop()
		game.sfx.play("click", -4.0, 0.7)
	elif wait <= 0.0:
		wait = float(T.v.launch_wait)
		visible = true
		state = "ready"
		length = 1.0
		_lay(_hand())
		fast = true
		_throw(Vector2.ZERO)
		var at := _hand()
		var a: Vector2 = game.player.aim
		game.fx.smoke(at, 0.5, 0.5)
		game.fx.spray(at, Vector3(a.x, 0.1, a.y), Color(0.55, 0.85, 1.0), 8, 12.0, 0.4, 0.2)
		game.camera_kick(-a * 0.25, 0.2)
		game.sfx.play("boom", -12.0, 2.2, 0.08)

func _grab(e: Node) -> void:
	state = "held"
	what = {"kind": "held", "e": e}
	auto = false
	grip = float(T.v.grip_time)
	visible = false
	e.trip()
	e.grabbed = true
	e.vel = Vector2.ZERO
	game.player.reel_spent = true
	game.sfx.play("clank", -2.0, 0.7)
	game.camera_kick(-game.player.aim * 0.2, 0.2)
	game.hud.say("GOT IT   PRESS AGAIN TO THROW" if game.touch.active else "GOT IT   F TO THROW", 1.2)

func _place(e: Node, at: Vector2) -> void:
	e.pos2 = at
	e.home = at
	e.knocked = Vector2.ZERO
	e.push = Vector2.ZERO
	e.position = Vector3(at.x, e.height + 0.3, at.y)

func _put_down(e: Node) -> void:
	e.grabbed = false
	_place(e, game.level.resolve(e.pos2, e.radius))
	e.position.y = e.height
	if game.level.gap_at(e.pos2):
		_lose(e)

# Into the drop.
func _lose(e: Node) -> void:
	if e.practice():
		_place(e, game.level.resolve(game.player.pos2 + Vector2(0.9, 0), e.radius))
		e.grabbed = false
		return
	game._kill(e, Vector2.DOWN)

func _carry(delta: float) -> void:
	var e = what.e
	grip -= delta
	if not is_instance_valid(e) or e.dead:
		state = "off"
		what = {}
		return
	if grip <= 0.0:
		drop()
		return
	var p: Node3D = game.player
	_place(e, e.pos2.lerp(p.pos2 + p.aim * (0.75 + e.radius), minf(1.0, delta * 22.0)))
	e.rotation.y = atan2(-p.aim.x, -p.aim.y) + sin(_time * 30.0) * 0.06

# What you hold takes hits from in front.
func shields(dir: Vector2) -> bool:
	return state == "held" and is_instance_valid(what.e) and not what.e.dead and dir.dot(game.player.aim) < -0.35

func fling() -> void:
	var e = what.e
	state = "off"
	what = {}
	if not is_instance_valid(e) or e.dead:
		return
	flung.append({"e": e, "v": game.player.aim * float(T.v.fling_speed), "t": 0.0})
	wait = 0.25
	game.sfx.play("dash", -2.0, 0.8)
	game.camera_kick(game.player.aim * 0.35, 0.25)

func _move_flung(delta: float) -> void:
	for i in range(flung.size() - 1, -1, -1):
		var f: Dictionary = flung[i]
		var e = f.e
		if not is_instance_valid(e) or e.dead:
			flung.remove_at(i)
			continue
		f.t += delta
		var next: Vector2 = e.pos2 + f.v * delta
		var free: Vector2 = game.level.resolve(next, e.radius * 0.8, true)
		var struck: Node = null
		for other in game.enemies:
			if other != e and not other.dead and other.pos2.distance_to(next) < other.radius + e.radius:
				struck = other
				break
		if struck or free.distance_to(next) > 0.04:
			flung.remove_at(i)
			_crash(e, struck, f.v.normalized())
			continue
		_place(e, next)
		e.position.y = e.height + 0.3 + sin(minf(f.t / 0.55, 1.0) * PI) * 0.5
		e.rotation.y += delta * 14.0
		if f.t > 0.55:
			flung.remove_at(i)
			if e.type == "barrel":
				_crash(e, null, f.v.normalized())
			else:
				_put_down(e)

func _crash(e: Node, struck: Node, dir: Vector2) -> void:
	_put_down(e)
	if e.dead:
		return
	game.sfx.play("clank", 1.0, 0.6)
	game.camera_kick(dir * 0.3, 0.35)
	game.fx.spray(Vector3(e.pos2.x, 0.8, e.pos2.y), Vector3(-dir.x, 0.5, -dir.y), Color(1.0, 0.75, 0.4), 18, 10.0, 1.0, 0.3)
	var hit := float(T.v.fling_hurt)
	if struck and struck.damage(hit, dir, 14.0):
		game._kill(struck, dir)
	elif struck:
		struck.stagger = 0.7
	if not e.dead:
		e.stagger = 0.7
		if e.damage(hit, -dir, 4.0):
			game._kill(e, dir)

func _throw(flick: Vector2) -> void:
	var hard := flick.length()
	var dir: Vector2 = flick / hard if hard > 0.5 else game.player.aim
	flight = 0.0
	var speed := 36.0 if fast else clampf(8.0 + hard * 3.2, 11.0, 24.0) * float(T.v.throw_power)
	# A throw close to something worth hooking finds it.
	var target := _target(dir)
	state = "out"
	length = reach_now()
	var from := _hand()
	var go := Vector3(dir.x * speed, 0.0 if fast else 4.2, dir.y * speed)
	if target != Vector2.INF:
		var to: Vector2 = target - Vector2(from.x, from.z)
		var time := to.length() / speed * 1.12
		dir = to.normalized()
		if fast:
			from.y = 1.4
		else:
			go.y = (1.5 - from.y) / time + 8.5 * time
		go.x = dir.x * speed
		go.z = dir.y * speed
	for i in POINTS:
		var k := float(i) / (POINTS - 1)
		pts[i] = from + go.normalized() * 0.3 * k
		old[i] = pts[i] - go * k * k / 60.0
	game.sfx.play("dash", -5.0, 1.5)
	game.sfx.play("cord", -10.0, 1.7)

func reach_now() -> float:
	var most := float(T.v.launch_reach if fast else T.v.throw_reach)
	return minf(most, maxf(3.0, game.cord.left())) if game.cord_on else most

# The best thing to hook near this direction: rings first, then a loose block, then enemies.
func _target(dir: Vector2) -> Vector2:
	var best := Vector2.INF
	var score := 1e9
	var from: Vector2 = game.player.pos2
	var found: Array = []
	for r in game.puzzle.rings + game.puzzle.pulleys:
		found.append([r.p, 0.25 if fast else 0.5, 0.0])
	if game.puzzle.info.get("light", false):
		for b in game.puzzle.blocks:
			found.append([b.p, 0.35, 3.0])
	for e in game.enemies:
		if not e.dead:
			found.append([e.pos2, 0.2 if fast else 0.3, 0.0 if fast else 5.0])
	for c in found:
		var to: Vector2 = c[0] - from
		var off := absf(dir.angle_to(to))
		if to.length() > reach_now() or to.length() < 1.2 or off > c[1]:
			continue
		var s: float = off * 14.0 + to.length() * 0.3 + c[2]
		if s < score and not game.level._tall_between(from, c[0], -1):
			score = s
			best = c[0]
	return best

# Verlet rope. The head is heavier than the line.
func _simulate(delta: float, flick: Vector2) -> void:
	var step := clampf(delta, 0.004, 0.034)
	var tip := POINTS - 1
	for i in range(1, POINTS):
		var v := (pts[i] - old[i]) * (0.992 if i == tip else 0.975)
		old[i] = pts[i]
		var heavy := 0.0 if fast and state == "out" else -17.0
		pts[i] += v + Vector3(0, heavy, 0) * step * step
	if state == "ready":
		# Waving the mouse whirls it.
		pts[tip] += Vector3(flick.x, 0.15 * flick.length(), flick.y) * 0.9 * step
	var link := length / tip
	var reach := link
	if state == "out" and not game.player.reeling:
		reach = length / tip
	for turn in 7:
		pts[0] = _hand()
		if state == "stuck":
			pts[tip] = _hold_point()
		for i in tip:
			var d := pts[i + 1] - pts[i]
			var far := d.length()
			if far <= reach or far < 0.0001:
				continue
			var fix := d * ((far - reach) / far)
			if i == 0:
				pts[1] -= fix
			elif i + 1 == tip:
				pts[i] += fix * (1.0 if state == "stuck" else 0.85)
				if state != "stuck":
					pts[tip] -= fix * 0.15
			else:
				pts[i] += fix * 0.5
				pts[i + 1] -= fix * 0.5
	for i in range(1, POINTS):
		var ground := 0.05
		if game.level.gap_at(Vector2(pts[i].x, pts[i].z)):
			ground = -6.0
		if pts[i].y < ground:
			pts[i].y = ground
			# It drags on the floor.
			old[i].x = lerpf(old[i].x, pts[i].x, 0.25)
			old[i].z = lerpf(old[i].z, pts[i].z, 0.25)
		if i < tip and state != "ready" and not zip:
			_keep_out(i)
	if state == "out":
		_bounce(tip)

# The line itself drapes over low cover and lies against tall things instead of passing through.
func _keep_out(i: int) -> void:
	var p := Vector2(pts[i].x, pts[i].z)
	for k in game.level.walls.size():
		var w: Rect2 = game.level.walls[k]
		if not w.has_point(p):
			continue
		if game.level.low[k]:
			pts[i].y = maxf(pts[i].y, 1.15)
			continue
		if pts[i].y > 2.2:
			continue
		var gaps := [p.x - w.position.x, w.end.x - p.x, p.y - w.position.y, w.end.y - p.y]
		var least: int = gaps.find(gaps.min())
		var out: Vector2 = [Vector2(-gaps[0], 0), Vector2(gaps[1], 0), Vector2(0, -gaps[2]), Vector2(0, gaps[3])][least]
		p += out * 1.05
		pts[i].x = p.x
		pts[i].z = p.y

func _bounce(tip: int) -> void:
	var p := Vector2(pts[tip].x, pts[tip].z)
	for i in game.level.walls.size():
		var w: Rect2 = game.level.walls[i]
		if w == game.level.GONE or not w.has_point(p):
			continue
		if game.level.low[i] and pts[tip].y > 1.25:
			continue
		if game.level.low[i]:
			_bite({"kind": "cover", "i": i, "at": Vector3(p.x, 1.15, p.y)})
			return
		var was := Vector2(old[tip].x, old[tip].z)
		old[tip] = pts[tip] + (pts[tip] - old[tip]) * 0.3
		pts[tip] = Vector3(was.x, pts[tip].y, was.y)
		game.sfx.play("clank", -8.0, 1.1, 0.1, 80)
		return
	if absf(p.x) > game.level.HALF.x or absf(p.y) > game.level.HALF.y:
		pts[tip] = Vector3(old[tip].x, pts[tip].y, old[tip].z)
		old[tip] = pts[tip]

func speed() -> float:
	return (pts[POINTS - 1] - old[POINTS - 1]).length() * 60.0

func _look_for_hold() -> void:
	var tip := pts[POINTS - 1]
	var p := Vector2(tip.x, tip.z)
	for r in game.puzzle.rings:
		if r.p.distance_to(p) < 1.1 and tip.y < 3.2:
			_bite({"kind": "ring", "at": Vector3(r.p.x, 1.5, r.p.y)})
			return
	for q in game.puzzle.pulleys:
		if q.p.distance_to(p) < 1.1 and tip.y < 3.2:
			_bite({"kind": "pulley", "q": q, "at": Vector3(q.p.x, 1.4, q.p.y)})
			return
	for b in game.puzzle.blocks:
		if game.puzzle.info.get("light", false) and b.p.distance_to(p) < 1.1 and not b.held:
			_bite({"kind": "block", "b": b, "at": Vector3.ZERO})
			return
	if speed() > 5.0:
		for e in game.enemies:
			if e.dead or e.pos2.distance_to(p) > e.radius + 0.3 or tip.y > 2.2:
				continue
			if e.grabbed:
				continue
			_bite({"kind": "foe", "e": e, "at": Vector3.ZERO})
			auto = fast and e.type in LIGHT
			if e.type != "barrel":
				game.zap(e, p)
			return

func _bite(hold: Dictionary) -> void:
	what = hold
	state = "stuck"
	auto = fast and hold.kind in ["ring", "cover"]
	length = clampf(pts[0].distance_to(_hold_point()) * 1.06, 1.0, reach_now() * 1.1)
	game.sfx.play("clank", -1.0, 0.9)
	var at := _hold_point()
	game.fx.spray(at, Vector3.UP, Color(1.0, 0.75, 0.35), 14, 7.0, 1.0, 0.25)
	if not auto:
		game.hud.say("HOOKED   REEL IN" if game.touch.active else "HOOKED   HOLD X", 0.9)

func _hold_point() -> Vector3:
	match what.get("kind", ""):
		"foe":
			if is_instance_valid(what.e) and not what.e.dead:
				return Vector3(what.e.pos2.x, 0.8, what.e.pos2.y)
		"pulley":
			return game.puzzle.handle(what.q)
		"block":
			return Vector3(what.b.p.x, 0.9, what.b.p.y)
		_:
			return what.get("at", pts[POINTS - 1])
	return pts[POINTS - 1]

func _keep_hold() -> void:
	if what.kind == "foe" and (not is_instance_valid(what.e) or what.e.dead):
		drop()
	elif what.kind == "cover" and game.level.walls[what.i] == game.level.GONE:
		drop()
	elif what.kind != "foe" and not zip and pts[0].distance_to(_hold_point()) > reach_now() * 1.5:
		drop()
	elif not zip:
		length = maxf(length, minf(pts[0].distance_to(_hold_point()) * 1.02, reach_now() * 1.5))

# Reeling with the line out. Returns the speed it gives you, or INF if the line is not in use.
func winch(delta: float) -> Vector2:
	if state == "out":
		length = maxf(0.6, length - 16.0 * delta)
		if length <= 0.7:
			drop()
			game.player.reel_spent = true
		return Vector2.ZERO
	if state != "stuck":
		return Vector2.INF
	var p: Node3D = game.player
	var at := _hold_point()
	var to: Vector2 = Vector2(at.x, at.z) - p.pos2
	var far := to.length()
	length = maxf(0.8, far)
	var dir := to / maxf(far, 0.01)
	if what.kind == "foe" and what.e.type in LIGHT:
		var e: Node3D = what.e
		e.stagger = 0.5
		var tug := 20.0 if auto else 12.0
		e.vel = Vector2.ZERO
		if e.type == "barrel":
			e.pos2 = game.level.resolve(e.pos2 - dir * minf(tug * delta, maxf(0.0, far - 1.3)), e.radius, true)
			e.position = Vector3(e.pos2.x, e.height, e.pos2.y)
		elif e.practice():
			e.home -= dir * minf(tug * delta, maxf(0.0, far - 1.3))
		else:
			var next: Vector2 = game.level.resolve(e.pos2 - dir * tug * delta, e.radius, true)
			e.pos2 = next
		if far < 1.5:
			_grab(e)
		return Vector2.ZERO
	if what.kind == "pulley":
		game.puzzle.wind(what.q, delta)
		if what.q.live and what.q.kind == "bridge":
			drop()
			p.reel_spent = true
		return Vector2.ZERO
	if what.kind == "block":
		if far < 1.5:
			return Vector2.ZERO
		game.puzzle.drag(what.b, -dir * float(T.v.tow_speed) * 1.3 * delta)
		return Vector2.ZERO
	zip = true
	if far < (0.9 if what.kind == "ring" else 1.25):
		# Let go at the top and carry on over the edge.
		drop()
		p.reel_spent = true
		p.hop = 0.28
		p.hop_dir = dir
		return dir * float(T.v.zip_speed) * 0.5
	return dir * float(T.v.zip_speed)

func draw() -> void:
	if state == "off" or state == "held":
		return
	for i in POINTS - 1:
		var a := pts[i]
		var d := pts[i + 1] - a
		var far := maxf(d.length(), 0.01)
		d /= far
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		_line.set_instance_transform(i, Transform3D(Basis(x, d * far * 1.1, -d.cross(x)), a + d * far * 0.5))
	_head.position = pts[POINTS / 2 if state == "swing" else POINTS - 1]
	_head.rotation.y = _time * (8.0 if state == "out" else 0.0)
