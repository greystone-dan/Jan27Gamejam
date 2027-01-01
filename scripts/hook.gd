extends Node3D
# The line you throw from the small winch on your back. It is a real rope: points that fall,
# drag and pull on each other. Hold the throw button and the head hangs from your hand and swings
# with the mouse; let go and it flies the way you flicked. Once it bites, reeling (X) pulls you to
# something solid, and pulls light things to you.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const POINTS := 18

var game: Node
# off, ready, out, stuck
var state := "off"
var pts := PackedVector3Array()
var old := PackedVector3Array()
var length := 1.0
var what := {}
var held := false
var zip := false
var _line: MultiMesh
var _head: Node3D
var _time := 0.0
var _hit_wait := 0.0

func _ready() -> void:
	var hose := CylinderMesh.new()
	hose.top_radius = 0.035
	hose.bottom_radius = 0.035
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
	state = "off"
	what = {}
	zip = false
	visible = false

# pressed: the throw button. flick: how the mouse is moving over the floor, in screen heights a second.
func control(pressed: bool, flick: Vector2, delta: float) -> void:
	_time += delta
	_hit_wait -= delta
	if pressed and not held:
		if state == "stuck" or state == "out":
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
	if state == "off":
		return
	_simulate(delta, flick)
	if state == "out":
		_look_for_hold()
	elif state == "stuck":
		_keep_hold()

func _throw(flick: Vector2) -> void:
	var hard := flick.length()
	var dir: Vector2 = flick / hard if hard > 0.5 else game.player.aim
	var speed := clampf(8.0 + hard * 3.2, 11.0, 24.0) * float(T.v.throw_power)
	# A throw close to something worth hooking finds it.
	var target := _target(dir)
	state = "out"
	length = float(T.v.throw_reach)
	var from := _hand()
	var go := Vector3(dir.x * speed, 4.2, dir.y * speed)
	if target != Vector2.INF:
		var to: Vector2 = target - Vector2(from.x, from.z)
		var time := to.length() / speed * 1.12
		dir = to.normalized()
		go = Vector3(dir.x * speed, (1.5 - from.y) / time + 8.5 * time, dir.y * speed)
	for i in POINTS:
		var k := float(i) / (POINTS - 1)
		pts[i] = from + go.normalized() * 0.3 * k
		old[i] = pts[i] - go * k * k / 60.0
	game.sfx.play("dash", -5.0, 1.5)
	game.sfx.play("cord", -10.0, 1.7)

# The best thing to hook near this direction: rings first, then a loose block, then enemies.
func _target(dir: Vector2) -> Vector2:
	var best := Vector2.INF
	var score := 1e9
	var from: Vector2 = game.player.pos2
	var found: Array = []
	for r in game.puzzle.rings:
		found.append([r.p, 0.5, 0.0])
	if game.puzzle.info.get("light", false):
		for b in game.puzzle.blocks:
			found.append([b.p, 0.35, 3.0])
	for e in game.enemies:
		if not e.dead and e.type != "barrel":
			found.append([e.pos2, 0.3, 5.0])
	for c in found:
		var to: Vector2 = c[0] - from
		var off := absf(dir.angle_to(to))
		if to.length() > float(T.v.throw_reach) or to.length() < 1.2 or off > c[1]:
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
		pts[i] += v + Vector3(0, -17.0, 0) * step * step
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
	if state == "out":
		_bounce(tip)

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
	for b in game.puzzle.blocks:
		if game.puzzle.info.get("light", false) and b.p.distance_to(p) < 1.1 and not b.held:
			_bite({"kind": "block", "b": b, "at": Vector3.ZERO})
			return
	if speed() > 5.0:
		for e in game.enemies:
			if e.dead or e.pos2.distance_to(p) > e.radius + 0.3 or tip.y > 2.2:
				continue
			if e.type == "barrel":
				continue
			_bite({"kind": "foe", "e": e, "at": Vector3.ZERO})
			game.zap(e, p)
			return

func _bite(hold: Dictionary) -> void:
	what = hold
	state = "stuck"
	length = clampf(pts[0].distance_to(_hold_point()) * 1.06, 1.0, float(T.v.throw_reach) * 1.1)
	game.sfx.play("clank", -1.0, 0.9)
	var at := _hold_point()
	game.fx.spray(at, Vector3.UP, Color(1.0, 0.75, 0.35), 14, 7.0, 1.0, 0.25)
	game.hud.say("HOOKED   REEL IN" if game.touch.active else "HOOKED   HOLD X", 0.9)

func _hold_point() -> Vector3:
	match what.get("kind", ""):
		"foe":
			if is_instance_valid(what.e) and not what.e.dead:
				return Vector3(what.e.pos2.x, 0.8, what.e.pos2.y)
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
	elif what.kind != "foe" and not zip and pts[0].distance_to(_hold_point()) > float(T.v.throw_reach) * 1.5:
		drop()
	elif not zip:
		length = maxf(length, minf(pts[0].distance_to(_hold_point()) * 1.02, float(T.v.throw_reach) * 1.5))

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
	if what.kind == "foe" and what.e.type in ["stump", "gunner", "drone", "dummy", "mover"]:
		var e: Node3D = what.e
		e.stagger = 0.5
		e.vel = Vector2.ZERO
		if e.practice():
			e.home -= dir * minf(12.0 * delta, maxf(0.0, far - 1.3))
		else:
			var next: Vector2 = game.level.resolve(e.pos2 - dir * 12.0 * delta, e.radius)
			if not game.level.gap_at(next):
				e.pos2 = next
		if far < 1.5:
			game.zap(e, p.pos2)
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
	if state == "off":
		return
	for i in POINTS - 1:
		var a := pts[i]
		var d := pts[i + 1] - a
		var far := maxf(d.length(), 0.01)
		d /= far
		var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		_line.set_instance_transform(i, Transform3D(Basis(x, d * far * 1.1, -d.cross(x)), a + d * far * 0.5))
	_head.position = pts[POINTS - 1]
	_head.rotation.y = _time * (8.0 if state == "out" else 0.0)
