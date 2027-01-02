extends "res://scripts/puzzle.gd"
# The demo's cable rooms, plus the sandbox's switches and the things they work. Each switch and
# each thing it works has a colour: a thing is on when every switch of its colour is on.
const P := preload("res://scripts/bench/pieces.gd")
const FAR := 28.0
const NEAR := 12.0
const HOLD := 8.0 # how long a wound crank lasts

var switches: Array = []
var machines: Array = []
var pickups: Array = []
var on_colour := {}
var ran := 0.0
var labels: Array[Label3D] = []
var stands: Array[Node3D] = []
var wires := {} # colour -> the material of its floor wiring
var solved := 0.0

func build(name: String, of: Node3D, game_: Node) -> void:
	super.build(name, of, game_)
	var steel := S.worn("post", Color(0.3, 0.3, 0.3), 0.7, 0.45, {"rust": 0.6, "scale": 2.0})
	var black := S.worn("post_dark", Color(0.08, 0.08, 0.08), 0.4, 0.5, {"scale": 2.0})
	var n_post := 0
	var n_cleat := 0
	var n_pulley := 0
	for d: Dictionary in info.items:
		var c := int(d.get("c", 1))
		var at := Vector2(d.x, d.y)
		match d.t:
			"post":
				switches.append({"t": "post", "c": c, "p": at, "of": posts[n_post]})
				_tag(at, c, 2.2, "POST")
				n_post += 1
			"cleat":
				switches.append({"t": "cleat", "c": c, "p": at, "of": cleats[n_cleat]})
				_tag(at, c, 1.3, "CLEAT")
				n_cleat += 1
			"lever", "crank":
				switches.append({"t": d.t, "c": c, "p": at, "of": pulleys[n_pulley]})
				_tag(at, c, 2.6, str(d.t).to_upper())
				n_pulley += 1
			"button", "target", "wire", "coil", "far", "near":
				switches.append(_switch(d, steel, black))
			"door", "latch", "shutter", "bridge", "ferry", "fence", "exit":
				machines.append(_work(d, steel, black))
			"load":
				# Only while building: in play the chain says what it is, and it does not stay up there.
				_text(self, "BLOCK", Vector3(at.x, 4.6, at.y), Color(0.85, 0.9, 0.9), 48).name = "block_name%d" % labels.size()
				labels[-1].visible = false
				# The block itself is only hung once you play, so stand something in for it.
				var stand := _spot(at)
				B.box(stand, Vector3(1.3, 0.6, 1.1), B.mat(Color(0.55, 0.53, 0.48), 0.0, 0.9), Vector3(0, 0.3, 0))
				var ring := TorusMesh.new()
				ring.inner_radius = 0.85
				ring.outer_radius = 0.95
				B.node(stand, ring, B.mat(Color(0.3, 0.16, 0.02), 0.0, 0.8, Color(1.0, 0.6, 0.1), 0.7), Vector3(0, 0.03, 0))
				stand.visible = false
				stands.append(stand)
			"battery", "socket", "ring":
				_text(self, str(d.t).to_upper(), Vector3(at.x, 2.4 if d.t == "ring" else 1.7, at.y), Color(0.85, 0.9, 0.9), 48)
			"reel":
				var n := _spot(at)
				B.tube(n, 0.35, 0.35, 0.3, steel, Vector3(0, 0.4, 0), Vector3(0, 0, PI / 2), 12)
				B.tube(n, 0.22, 0.22, 0.36, black, Vector3(0, 0.4, 0), Vector3(0, 0, PI / 2), 12)
				_text(n, "+8 m", Vector3(0, 1.1, 0), Color(1.0, 0.8, 0.3))
				pickups.append({"n": n, "p": at})
	_wire_up()
	# A pale cap, so walls stand out from the floor from above.
	var cap := B.mat(Color(0.6, 0.64, 0.66), 0.2, 0.7, Color(0.6, 0.64, 0.66), 0.25)
	for r: Rect2 in info.bulkheads:
		var c := r.get_center()
		B.box(self, Vector3(r.size.x - 0.1, 0.06, r.size.y - 0.1), cap, Vector3(c.x, 2.4, c.y))

# Seen from high up while building, the names need to be bigger.
func big_names() -> void:
	for s in stands:
		s.visible = true
	for l in labels:
		l.visible = true
		l.pixel_size = 0.014

# A thin line on the floor from each switch to each thing it works, in their colour.
func _wire_up() -> void:
	for g: Dictionary in machines:
		for s: Dictionary in switches:
			if s.c != g.c:
				continue
			if not wires.has(g.c):
				wires[g.c] = B.mat(_tint(g.c) * 0.45, 0.0, 0.8, _tint(g.c), 0.3)
			var from: Vector2 = s.p
			var to: Vector2 = g.p
			# Each colour runs a little to one side, so two can share a way.
			var side := (int(g.c) - 5) * 0.09
			var bend := Vector2(to.x + side, from.y + side)
			_run_wire(Vector2(from.x, bend.y), bend, wires[g.c])
			_run_wire(bend, Vector2(bend.x, to.y), wires[g.c])

func _run_wire(a: Vector2, b: Vector2, m: Material) -> void:
	var d := (b - a).abs()
	if d.length() < 0.1:
		return
	var mid := (a + b) / 2.0
	var y := 0.015
	B.box(self, Vector3(maxf(d.x, 0.14), 0.02, maxf(d.y, 0.14)), m, Vector3(mid.x, y, mid.y))

func _tint(c: int) -> Color:
	return P.COLOURS[(c - 1) % P.COLOURS.size()]

func _glow(c: Color, energy := 1.0) -> StandardMaterial3D:
	return B.mat(c * 0.25, 0.0, 0.6, c, energy)

func _text(parent: Node, text: String, at: Vector3, colour: Color, size := 64) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = at
	l.modulate = colour
	l.font_size = size
	l.pixel_size = 0.004
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 14
	parent.add_child(l)
	labels.append(l)
	return l

# The colour's number floating over a piece, with what it is.
func _tag(at: Vector2, c: int, high: float, word: String) -> Label3D:
	return _text(self, ("%d  %s" % [c, word]).strip_edges(), Vector3(at.x, high, at.y), _tint(c))

func _switch(d: Dictionary, steel: Material, black: Material) -> Dictionary:
	var at := Vector2(d.x, d.y)
	var c := int(d.get("c", 1))
	var s := {"t": d.t, "c": c, "p": at, "live": false, "hold": 0.0, "m": _glow(_tint(c), 0.15)}
	var n := _spot(at)
	s.n = n
	match d.t:
		"button":
			B.tube(n, 0.8, 0.85, 0.08, black, Vector3(0, 0.04, 0), Vector3.ZERO, 16)
			s.cap = B.tube(n, 0.55, 0.55, 0.1, s.m, Vector3(0, 0.12, 0), Vector3.ZERO, 16)
			_tag(at, c, 1.0, "BUTTON")
		"target":
			_solid(Rect2(at - Vector2(0.25, 0.25), Vector2(0.5, 0.5)), true)
			B.tube(n, 0.08, 0.12, 0.9, steel, Vector3(0, 0.45, 0))
			B.ball(n, 0.32, s.m, Vector3(0, 1.0, 0))
			_tag(at, c, 1.8, "SHOOT")
		"wire":
			var along := Vector2(1.5, 0) if int(d.get("r", 0)) % 2 == 0 else Vector2(0, 1.5)
			s.a = at - along
			s.b = at + along
			B.box(n, Vector3(maxf(along.x * 2.0, 0.07), 0.03, maxf(along.y * 2.0, 0.07)), s.m, Vector3(0, 0.03, 0))
			for e in [-1.0, 1.0]:
				B.box(n, Vector3(0.22, 0.18, 0.22), black, Vector3(along.x * e, 0.09, along.y * e))
			_tag(at, c, 0.8, "WIRE")
		"coil":
			B.tube(n, 0.6, 0.65, 0.07, black, Vector3(0, 0.035, 0), Vector3.ZERO, 12)
			for r in [0.18, 0.36, 0.52]:
				var ring := TorusMesh.new()
				ring.inner_radius = r - 0.04
				ring.outer_radius = r
				B.node(n, ring, s.m, Vector3(0, 0.08, 0))
			_tag(at, c, 0.9, "CONTACT")
		"far", "near":
			B.box(n, Vector3(0.9, 0.9, 0.5), steel, Vector3(0, 0.45, 0))
			_solid(Rect2(at - Vector2(0.45, 0.25), Vector2(0.9, 0.5)), true)
			B.box(n, Vector3(0.7, 0.4, 0.06), s.m, Vector3(0, 0.55, 0.26))
			s.read = _tag(at, c, 1.5, "")
	return s

func _work(d: Dictionary, steel: Material, black: Material) -> Dictionary:
	var at := Vector2(d.x, d.y)
	var c := int(d.get("c", 1))
	var r := P.rect(d)
	var turned := int(d.get("r", 0)) % 2 == 1
	var tint := _tint(c)
	var g := {"t": d.t, "c": c, "p": at, "r": r, "k": 0.0, "on": false, "m": _glow(tint, 0.15)}
	var n := _spot(at)
	g.n = n
	match d.t:
		"door", "latch", "shutter":
			g.i = _solid(r)
			g.slab = Node3D.new()
			n.add_child(g.slab)
			var thin := Vector3(r.size.x, 2.1, r.size.y * 0.6) if not turned else Vector3(r.size.x * 0.6, 2.1, r.size.y)
			B.box(g.slab, thin, S.worn("gate", Color(0.3, 0.3, 0.31), 0.7, 0.45, {"rust": 0.7, "scale": 1.4}), Vector3(0, 1.05, 0))
			var band := thin + Vector3(0.0 if not turned else 0.14, 0, 0.14 if not turned else 0.0)
			band.y = 0.18
			for y in [0.35, 1.85]:
				B.box(g.slab, band, g.m, Vector3(0, y, 0))
			for e in [-1.0, 1.0]:
				var side := Vector3(e * (r.size.x / 2.0 + 0.1), 1.25, 0) if not turned else Vector3(0, 1.25, e * (r.size.y / 2.0 + 0.1))
				B.box(n, Vector3(0.28, 2.5, 0.75) if not turned else Vector3(0.75, 2.5, 0.28), black, side)
			if d.t == "shutter":
				g.k = 1.0
				g.slab.position.y = -2.2
				level.walls[g.i] = level.GONE
			_tag(at, c, 2.8, {"door": "DOOR", "latch": "SHORTCUT", "shutter": "REVERSE"}[d.t])
		"bridge":
			g.slab = Node3D.new()
			n.add_child(g.slab)
			B.box(g.slab, Vector3(r.size.x, 0.16, r.size.y), S.worn("bridge", Color(0.3, 0.3, 0.3), 0.6, 0.5, {"rust": 0.6, "scale": 1.5}), Vector3(0, -0.09, 0))
			var along := Vector2(0, 1) if not turned else Vector2(1, 0)
			for e in [-1.0, 1.0]:
				var rail := Vector3(e * (r.size.x / 2.0 - 0.1), 0.02, 0) if not turned else Vector3(0, 0.02, e * (r.size.y / 2.0 - 0.1))
				B.box(g.slab, Vector3(0.14, 0.06, r.size.y) if not turned else Vector3(r.size.x, 0.06, 0.14), g.m, rail)
			g.slide = Vector3(along.x * r.size.x, 0, along.y * r.size.y)
			_tag(at, c, 1.0, "BRIDGE")
		"ferry":
			g.slab = Node3D.new()
			n.add_child(g.slab)
			B.box(g.slab, Vector3(3.0, 0.16, 3.0), S.worn("bridge", Color(0.3, 0.3, 0.3), 0.6, 0.5, {"rust": 0.6, "scale": 1.5}), Vector3(0, -0.07, 0))
			for e in [-1.4, 1.4]:
				B.box(g.slab, Vector3(0.14, 0.06, 3.0), g.m, Vector3(e, 0.03, 0))
				B.box(g.slab, Vector3(3.0, 0.06, 0.14), g.m, Vector3(0, 0.03, e))
			g.way = [Vector2(5, 0), Vector2(0, 5), Vector2(-5, 0), Vector2(0, -5)][int(d.get("r", 0)) % 4]
			g.t_go = 0.0
			g.off = Vector2.ZERO
			g.bridge = level.bridges.size()
			level.bridges.append(r)
			B.box(n, Vector3(maxf(absf(g.way.x), 0.1), 0.02, maxf(absf(g.way.y), 0.1)), g.m, Vector3(g.way.x / 2.0, -0.2, g.way.y / 2.0))
			_tag(at, c, 1.0, "FERRY")
		"fence":
			for e in [-1.0, 1.0]:
				var end := Vector3(e * r.size.x / 2.0, 0.6, 0) if not turned else Vector3(0, 0.6, e * r.size.y / 2.0)
				B.box(n, Vector3(0.3, 1.2, 0.3), black, end)
			g.beams = Node3D.new()
			n.add_child(g.beams)
			var zap := _glow(Color(1.0, 0.15, 0.05), 2.5)
			for y in [0.35, 0.7, 1.05]:
				B.box(g.beams, Vector3(r.size.x, 0.05, 0.05) if not turned else Vector3(0.05, 0.05, r.size.y), zap, Vector3(0, y, 0))
			_tag(at, c, 1.8, "FENCE")
		"exit":
			B.tube(n, 1.2, 1.3, 0.1, black, Vector3(0, 0.05, 0), Vector3.ZERO, 8)
			B.tube(n, 0.95, 0.95, 0.12, steel, Vector3(0, 0.06, 0), Vector3.ZERO, 8)
			B.tube(n, 0.5, 0.5, 0.14, g.m, Vector3(0, 0.07, 0), Vector3.ZERO, 8)
			_tag(at, c, 1.4, "EXIT")
	return g

# ---------------- levers and cranks, worked by the loop ----------------

func _build_pulley(d: Dictionary, steel: Material, black: Material, tape: Material) -> Dictionary:
	if not d.kind in ["lever", "crank"]:
		return super._build_pulley(d, steel, black, tape)
	var n := _spot(d.p)
	var q := d.duplicate()
	q.merge({"n": n, "k": 0.0, "pull": 0.0, "live": false, "armed": true, "out": Vector2(0, 1.3)})
	for x in [-0.75, 0.75]:
		B.box(n, Vector3(0.14, 1.5, 0.14), steel, Vector3(x, 0.75, -0.5))
	B.box(n, Vector3(1.8, 0.2, 0.25), black, Vector3(0, 1.45, -0.5))
	var tint := _glow(_tint(int(d.c)), 0.6)
	q.arm = Node3D.new()
	q.arm.position = Vector3(0, 1.45, -0.5)
	n.add_child(q.arm)
	if d.kind == "lever":
		B.box(q.arm, Vector3(0.12, 0.9, 0.12), tint, Vector3(0, 0.45, 0))
		B.ball(q.arm, 0.14, tint, Vector3(0, 0.95, 0))
	else:
		B.tube(q.arm, 0.4, 0.4, 0.14, steel, Vector3(0, 0, 0.18), Vector3(PI / 2, 0, 0), 12)
		for i in 3:
			B.box(q.arm, Vector3(0.1, 0.75, 0.08), tint, Vector3(0, 0, 0.28), Vector3(0, 0, i * PI / 3.0))
	q.grip = Node3D.new()
	n.add_child(q.grip)
	var loop := TorusMesh.new()
	loop.inner_radius = 0.16
	loop.outer_radius = 0.24
	B.node(q.grip, loop, tape, Vector3.ZERO, Vector3(PI / 2, 0.6, 0))
	q.grip.position = Vector3(0, 1.45, 0)
	return _lit(q, n, Vector3(0, 1.75, -0.5), 0.12)

func wind(q: Dictionary, delta: float) -> void:
	if not q.kind in ["lever", "crank"]:
		super.wind(q, delta)
		return
	if q.pull <= 0.0 and q.k < 0.05:
		q.out = (game.player.pos2 - q.p).normalized() * 1.2
	q.pull = 0.12
	if q.kind == "lever":
		if not q.armed:
			return
		q.k = minf(1.0, q.k + delta / 0.5)
		if q.k >= 1.0:
			q.armed = false
			q.live = not q.live
			game.sfx.play("clank", 0.0, 0.6)
			game.camera_kick(Vector2.ZERO, 0.2)
	else:
		q.k = minf(1.0, q.k + delta / 1.2)
		game.sfx.play("click", -9.0, 0.5 + q.k * 0.4, 0.05, 80)
		if q.k >= 1.0 and not q.live:
			q.live = true
			game.sfx.play("clank", 0.0, 0.5)

func _run_pulley(q: Dictionary, delta: float) -> void:
	if not q.kind in ["lever", "crank"]:
		super._run_pulley(q, delta)
		return
	q.pull = maxf(0.0, q.pull - delta)
	if q.pull <= 0.0:
		if q.kind == "lever":
			q.armed = true
			q.k = maxf(0.0, q.k - delta * 4.0)
		elif q.k > 0.0:
			q.k = maxf(0.0, q.k - delta / HOLD)
			if q.k <= 0.0:
				q.live = false
				game.sfx.play("clank", -3.0, 0.4)
	if q.kind == "lever":
		q.arm.rotation.z = lerpf(q.arm.rotation.z, -0.9 if q.live else 0.9, minf(1.0, delta * 10.0))
	else:
		q.arm.rotation.z = q.k * 9.0
	q.grip.position = Vector3(q.out.x * q.k, 1.45, q.out.y * q.k)

# A battery that has dropped into a button stays there, whatever is still pulling.
func drag(b: Dictionary, by: Vector2) -> void:
	if not b.held:
		super.drag(b, by)

# ---------------- running ----------------

# The demo's own counters would talk over the sandbox's.
# E beside a lever or crank works it: the demo's own way, on the sandbox's pieces.
func plug() -> void:
	if near_socket.get("use", "") != "winder":
		super.plug()
		return
	if not game.cord_on:
		return
	var q: Dictionary = near_socket.o
	if q.kind == "lever":
		q.live = not q.live
	else:
		q.k = 1.0
		q.live = true
	q.out = Vector2.ZERO
	game.sfx.play("clank", -1.0, 0.7)
	near_socket = {}

func live() -> int:
	return 0

func total() -> int:
	return 0

# The cable lies across this line?
func _crossed(a: Vector2, b: Vector2) -> bool:
	var p: PackedVector3Array = game.cord.cable.p
	for i in range(1, p.size()):
		if p[i].y < 0.8 and Geometry2D.segment_intersects_segment(a, b, Vector2(p[i - 1].x, p[i - 1].z), Vector2(p[i].x, p[i].z)) != null:
			return true
	return false

func _run_switch(s: Dictionary, delta: float) -> bool:
	match s.t:
		"post", "cleat", "lever", "crank":
			return s.of.live
		"button":
			var down: bool = game.player.pos2.distance_to(s.p) < 0.85 and game.player.position.y < 0.5
			down = down or game.enemies.any(func(e: Node) -> bool: return not e.dead and e.pos2.distance_to(s.p) < 0.85)
			# A battery dragged over it drops in and stays.
			for b: Dictionary in blocks:
				if not b.held and b.p.distance_to(s.p) < 0.9:
					_shift(b, s.p - b.p)
					b.held = true
					_colour(b, _tint(s.c))
					game.sfx.play("clank", 0.0, 0.5)
				down = down or b.p.distance_to(s.p) < 0.9
			s.cap.position.y = 0.09 if down else 0.13
			return down
		"target":
			s.hold = maxf(0.0, s.hold - delta)
			var now: bool = s.live
			for b: Dictionary in game.bullets:
				var to: Vector2 = b.p + b.d * b.s * delta
				if Geometry2D.get_closest_point_to_segment(s.p, b.p, to).distance_to(s.p) < 0.55:
					# One burst flips it once.
					if s.hold <= 0.0:
						now = not s.live
						game.sfx.play("ping", -2.0, 0.8)
					s.hold = 0.5
			return now
		"wire":
			return game.cord_on and _crossed(s.a, s.b)
		"coil":
			if game.cord_on and game.cord._touching(s.p, 0.65) != Vector2.INF:
				s.hold = 3.0
				if randf() < delta * 14.0:
					var at := Vector3(s.p.x, 0.15, s.p.y)
					game.fx.arc(at, at + Vector3(randf_range(-0.5, 0.5), 0.7, randf_range(-0.5, 0.5)), 0.06, 0.02)
			s.hold = maxf(0.0, s.hold - delta)
			return s.hold > 0.0
		"far", "near":
			var out: float = game.cord.used() if game.cord_on else 0.0
			s.read.text = "%d  %.0f m %s %.0f" % [s.c, out, ">=" if s.t == "far" else "<=", FAR if s.t == "far" else NEAR]
			return game.cord_on and (out >= FAR if s.t == "far" else out <= NEAR)
	return false

func _under(r: Rect2) -> bool:
	return _jammed(r) or blocks.any(func(b: Dictionary) -> bool: return r.intersects(level.walls[b.i]))

func _run_work(g: Dictionary, delta: float) -> void:
	var wired: bool = switches.any(func(s: Dictionary) -> bool: return s.c == g.c)
	var sig: bool = on_colour.get(g.c, false)
	g.m.emission_energy_multiplier = 2.5 if sig else 0.15
	match g.t:
		"door", "latch", "shutter":
			var open := sig
			if g.t == "latch":
				g.on = g.on or sig
				open = g.on
			elif g.t == "shutter":
				open = not sig
			# It will not close on the cable, a robot or you.
			if not open and g.k > 0.5 and _under(g.r):
				open = true
			var was: float = g.k
			g.k = move_toward(g.k, 1.0 if open else 0.0, delta / 0.8)
			if (was == 0.0 and g.k > 0.0) or (was == 1.0 and g.k < 1.0):
				game.sfx.play("clank", -3.0, 0.45)
			g.slab.position.y = -2.2 * smoothstep(0.0, 1.0, g.k)
			level.walls[g.i] = level.GONE if g.k > 0.6 else g.r
		"bridge":
			g.k = move_toward(g.k, 1.0 if sig else 0.0, delta / 1.2)
			g.slab.position = -g.slide * (1.0 - g.k)
			g.slab.visible = g.k > 0.01
			var grown: Rect2 = g.r.grow(0.15)
			if g.k >= 1.0 and not grown in level.bridges:
				level.bridges.append(grown)
			elif g.k < 1.0 and grown in level.bridges:
				# Emptied, not removed: ferries keep their place in the list.
				level.bridges[level.bridges.find(grown)] = level.GONE
		"ferry":
			if sig:
				g.t_go += delta
			var k := 0.5 - 0.5 * cos(g.t_go * 0.9)
			var off: Vector2 = g.way * k
			var move: Vector2 = off - g.off
			var under: Rect2 = level.bridges[g.bridge]
			if move != Vector2.ZERO:
				if under.has_point(game.player.pos2) and game.player.position.y < 0.5:
					game.player.pos2 += move
				for b: Dictionary in blocks:
					if under.has_point(b.p):
						_shift(b, move)
			g.off = off
			g.slab.position = Vector3(off.x, 0, off.y)
			level.bridges[g.bridge] = Rect2(g.r.position + off, g.r.size)
		"fence":
			var on := not sig
			g.beams.visible = on
			var p: Vector2 = game.player.pos2
			if on and game.player.position.y < 1.0 and p.distance_to(p.clamp(g.r.position, g.r.end)) < 0.45:
				game.fx.spray(Vector3(p.x, 0.8, p.y), Vector3.UP, Color(0.5, 0.8, 1.0), 24, 9.0, 1.0, 0.3)
				game.sfx.play("glass_tick", 0.0, 0.4)
				game.fall_in()
		"exit":
			var ready: bool = sig or not wired
			g.m.emission_energy_multiplier = 2.5 if ready else 0.15
			if ready and solved == 0.0 and game.player.pos2.distance_to(g.p) < 1.1:
				g.k += delta
				if g.k > 0.6:
					solved = ran
					game.sfx.play("spawn", -2.0, 1.3)
					game.hud.say("SOLVED IN %d SECONDS\nEnter to play it again, B to change it" % roundi(ran), 6.0)
			else:
				g.k = 0.0

func step(delta: float) -> void:
	super.step(delta)
	ran += delta
	var all := {}
	for s: Dictionary in switches:
		var now := _run_switch(s, delta)
		if s.has("live"):
			if now != s.live:
				game.sfx.play("click", -5.0, 1.3 if now else 0.8)
			s.live = now
			s.m.emission_energy_multiplier = 3.0 if now else 0.15
		all[s.c] = all.get(s.c, true) and now
	on_colour = all
	# Let go of a battery once it has dropped in, or the winch goes on complaining about it.
	var line: Node = game.hook
	if line.state == "stuck" and line.what.get("kind", "") == "block" and line.what.b.held:
		line.drop()
	for c: int in wires:
		wires[c].emission_energy_multiplier = 1.4 if all.get(c, false) else 0.25
	for g: Dictionary in machines:
		_run_work(g, delta)
	for i in range(pickups.size() - 1, -1, -1):
		if game.player.pos2.distance_to(pickups[i].p) < 0.9:
			pickups[i].n.queue_free()
			pickups.remove_at(i)
			game.spool += 8.0
			game.sfx.play("clank", -2.0, 1.4)
			game.hud.say("+8 M OF CABLE", 1.5)
