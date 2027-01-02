extends Node3D
# Switches, and the things they work, for levels that list "items" (see levels.gd). Brought over from
# the rope puzzle sandbox (puzzlekit/). Each has a colour: a thing is on while every switch of its
# colour is on, and a line on the floor runs from the one to the other.
#  ["button", at, colour]        on while you or a robot stands on it; a battery drops in and stays
#  ["target", at, colour]        shoot it and it stays on
#  ["coil", at, colour]          lay the cable on it
#  ["far", at, colour, metres]   a meter: on while that much cable is out
#  ["post"/"cleat", at, colour]  the post or cleat already listed at that spot
#  ["lever", at, colour]         throw the loop on it and hold E: flips on or off
#  ["crank", at, colour]         wind it with the loop: stays on while it unwinds
#  ["door", rect, colour]        open while on; the cable, a robot or you can wedge it
#  ["latch", rect, colour]       once open, stays open
#  ["shutter", rect, colour]     open until switched on
#  ["bridge", rect, colour]      slides across a drop while on
#  ["fence", rect, colour]       hauls you home if you walk in; switched on, it is off
#  ["ferry", at, colour, way]    a 3 m platform that carries you "way" and back while on
#  ["reel", at, metres]          walk over it for more cable
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const COLOURS := [Color(1.0, 0.62, 0.1), Color(0.15, 0.85, 1.0), Color(1.0, 0.25, 0.75), Color(0.35, 1.0, 0.3), Color(0.35, 0.45, 1.0), Color(0.95, 0.95, 0.95)]
const HOLD := 10.0 # how long a wound crank lasts

var z: Node3D # the puzzle this is part of
var game: Node
var level: Node3D
var switches: Array = []
var works: Array = []
var pickups: Array = []
var on_colour := {}
var wires := {} # colour -> the material of its floor wiring
var extra := 0.0 # cable picked up in this level

func build(of: Node3D) -> void:
	z = of
	game = z.game
	level = z.level
	var steel := S.worn("post", Color(0.3, 0.3, 0.3), 0.7, 0.45, {"rust": 0.6, "scale": 2.0})
	var black := S.worn("post_dark", Color(0.08, 0.08, 0.08), 0.4, 0.5, {"scale": 2.0})
	var tape := S.worn("post_tape", Color(0.6, 0.36, 0.05), 0.0, 0.75, {"grime": 0.8, "scuffs": 1.0, "scale": 2.5})
	for d: Array in z.info.items:
		match d[0]:
			"post", "cleat":
				var of_them: Array = z.posts if d[0] == "post" else z.cleats
				for o: Dictionary in of_them:
					if o.p.distance_to(d[1]) < 0.1:
						switches.append({"t": d[0], "c": d[2], "p": d[1], "of": o})
						_tag(d[1], d[2], 1.3 if d[0] == "cleat" else 2.2, "CLEAT" if d[0] == "cleat" else "POST")
			"lever", "crank":
				var q := _build_winder(d[0], d[1], d[2], steel, black, tape)
				z.pulleys.append(q)
				switches.append({"t": d[0], "c": d[2], "p": d[1], "of": q})
				_tag(d[1], d[2], 2.6, str(d[0]).to_upper())
			"button", "target", "coil", "far":
				switches.append(_switch(d, steel, black))
			"door", "latch", "shutter", "bridge", "fence", "ferry":
				works.append(_work(d, steel, black))
			"reel":
				var n := _spot(d[1])
				B.tube(n, 0.35, 0.35, 0.3, steel, Vector3(0, 0.4, 0), Vector3(0, 0, PI / 2), 12)
				B.tube(n, 0.22, 0.22, 0.36, black, Vector3(0, 0.4, 0), Vector3(0, 0, PI / 2), 12)
				_text(n, "+%d m CABLE" % int(d[2]), Vector3(0, 1.1, 0), Color(1.0, 0.8, 0.3))
				pickups.append({"n": n, "p": d[1], "m": float(d[2])})
	_wire_up()
	# A small pool of its own colour over every switch and everything it works, so they read in the dark.
	for s: Dictionary in switches + works:
		B.lamp(self, _tint(s.c), 0.9, 3.6, Vector3(s.p.x, 2.0, s.p.y))
	# A pale cap, so walls stand out from the floor from above.
	var cap := B.mat(Color(0.3, 0.33, 0.35), 0.2, 0.7, Color(0.3, 0.33, 0.35), 0.18)
	for r: Rect2 in z.info.get("bulkheads", []):
		var c := r.get_center()
		B.box(self, Vector3(r.size.x - 0.1, 0.04, r.size.y - 0.1), cap, Vector3(c.x, 2.39, c.y))

# A thin line on the floor from each switch to each thing it works, in their colour.
func _wire_up() -> void:
	for g: Dictionary in works:
		for s: Dictionary in switches:
			if s.c != g.c:
				continue
			if not wires.has(g.c):
				wires[g.c] = _glow(_tint(g.c) * 0.5, 0.12)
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
	B.box(self, Vector3(maxf(d.x, 0.07), 0.02, maxf(d.y, 0.07)), m, Vector3(mid.x, y, mid.y))

func _tint(c: int) -> Color:
	return COLOURS[(c - 1) % COLOURS.size()]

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
	l.no_depth_test = false
	l.outline_size = 14
	parent.add_child(l)
	return l

# What a piece is, floating over it in its colour.
func _tag(at: Vector2, c: int, high: float, word: String) -> Label3D:
	return _text(self, word, Vector3(at.x, high, at.y), _tint(c))

func _switch(d: Array, steel: Material, black: Material) -> Dictionary:
	var at: Vector2 = d[1]
	var c: int = d[2]
	var s := {"t": d[0], "c": c, "p": at, "live": false, "hold": 0.0, "m": _glow(_tint(c), 0.15)}
	var n := _spot(at)
	s.n = n
	match s.t:
		"button":
			B.tube(n, 0.8, 0.85, 0.08, black, Vector3(0, 0.04, 0), Vector3.ZERO, 16)
			s.cap = B.tube(n, 0.55, 0.55, 0.1, s.m, Vector3(0, 0.12, 0), Vector3.ZERO, 16)
			_tag(at, c, 1.0, "BUTTON")
		"target":
			z._solid(Rect2(at - Vector2(0.25, 0.25), Vector2(0.5, 0.5)), true)
			B.tube(n, 0.08, 0.12, 0.9, steel, Vector3(0, 0.45, 0))
			B.ball(n, 0.32, s.m, Vector3(0, 1.0, 0))
			_tag(at, c, 1.8, "SHOOT")
		"coil":
			B.tube(n, 0.95, 1.0, 0.07, black, Vector3(0, 0.035, 0), Vector3.ZERO, 12)
			for r in [0.25, 0.55, 0.85]:
				var ring := TorusMesh.new()
				ring.inner_radius = r - 0.04
				ring.outer_radius = r
				B.node(n, ring, s.m, Vector3(0, 0.08, 0))
			_tag(at, c, 0.9, "CONTACT")
		"far":
			s.need = float(d[3])
			B.box(n, Vector3(0.9, 0.9, 0.5), steel, Vector3(0, 0.45, 0))
			z._solid(Rect2(at - Vector2(0.45, 0.25), Vector2(0.9, 0.5)), true)
			B.box(n, Vector3(0.7, 0.4, 0.06), s.m, Vector3(0, 0.55, 0.26))
			s.read = _tag(at, c, 1.5, "")
	return s

func _work(d: Array, steel: Material, black: Material) -> Dictionary:
	var kind: String = d[0]
	var r: Rect2 = d[1] if d[1] is Rect2 else Rect2(d[1] - Vector2(1.5, 1.5), Vector2(3, 3))
	var at := r.get_center()
	var c: int = d[2]
	var turned := r.size.y > r.size.x
	var tint := _tint(c)
	var g := {"t": kind, "c": c, "p": at, "r": r, "k": 0.0, "on": false, "m": _glow(tint, 0.15)}
	var n := _spot(at)
	g.n = n
	match kind:
		"door", "latch", "shutter":
			g.i = z._solid(r)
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
			if kind == "shutter":
				g.k = 1.0
				g.slab.position.y = -2.2
				level.walls[g.i] = level.GONE
			_tag(at, c, 2.8, {"door": "DOOR", "latch": "DOOR", "shutter": "SHUTTER"}[kind])
		"bridge":
			g.slab = Node3D.new()
			n.add_child(g.slab)
			B.box(g.slab, Vector3(r.size.x, 0.16, r.size.y), S.worn("bridge", Color(0.3, 0.3, 0.3), 0.6, 0.5, {"rust": 0.6, "scale": 1.5}), Vector3(0, -0.09, 0))
			var along := Vector2(0, 1) if r.size.y >= r.size.x else Vector2(1, 0)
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
			g.way = d[3]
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
			var zap := _glow(Color(1.0, 0.06, 0.02), 1.3)
			for y in [0.35, 0.7, 1.05]:
				B.box(g.beams, Vector3(r.size.x, 0.05, 0.05) if not turned else Vector3(0.05, 0.05, r.size.y), zap, Vector3(0, y, 0))
			_tag(at, c, 1.8, "FENCE")
	return g

# ---------------- levers and cranks, worked by the loop ----------------

func _build_winder(kind: String, at: Vector2, c: int, steel: Material, black: Material, tape: Material) -> Dictionary:
	var n := _spot(at)
	var q := {"p": at, "kind": kind, "c": c, "r": Rect2(at, Vector2.ONE), "n": n, "k": 0.0, "pull": 0.0, "live": false, "armed": true, "out": Vector2(0, 1.3)}
	for x in [-0.75, 0.75]:
		B.box(n, Vector3(0.14, 1.5, 0.14), steel, Vector3(x, 0.75, -0.5))
	B.box(n, Vector3(1.8, 0.2, 0.25), black, Vector3(0, 1.45, -0.5))
	var tint := _glow(_tint(c), 0.6)
	q.arm = Node3D.new()
	q.arm.position = Vector3(0, 1.45, -0.5)
	n.add_child(q.arm)
	if kind == "lever":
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
	return z._lit(q, n, Vector3(0, 1.75, -0.5), 0.12)

# Where the handle is: it comes toward whoever is pulling it.
# Worked with one press, standing beside it.
func by_hand(q: Dictionary) -> void:
	if q.kind == "lever":
		q.live = not q.live
	else:
		q.k = 1.0
		q.live = true
	q.out = Vector2.ZERO

func wind(q: Dictionary, delta: float) -> void:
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

func run_winder(q: Dictionary, delta: float) -> void:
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

func _run_switch(s: Dictionary, delta: float) -> bool:
	match s.t:
		"post", "cleat", "lever", "crank":
			return s.of.live
		"button":
			var down: bool = game.player.pos2.distance_to(s.p) < 0.85 and game.player.position.y < 0.5
			down = down or game.enemies.any(func(e: Node) -> bool: return not e.dead and e.pos2.distance_to(s.p) < 0.85)
			# A battery dragged over it drops in and stays.
			for b: Dictionary in z.blocks:
				if not b.held and b.p.distance_to(s.p) < 0.9:
					z._shift(b, s.p - b.p)
					b.held = true
					z._colour(b, _tint(s.c))
					game.sfx.play("clank", 0.0, 0.5)
				down = down or b.p.distance_to(s.p) < 0.9
			s.cap.position.y = 0.09 if down else 0.13
			return down
		"target":
			var now: bool = s.live
			for b: Dictionary in game.bullets:
				var to: Vector2 = b.p + b.d * b.s * delta
				if Geometry2D.get_closest_point_to_segment(s.p, b.p, to).distance_to(s.p) < 0.55:
					# It stays on once hit.
					if not now:
						now = true
						game.sfx.play("ping", -2.0, 0.8)
			return now
		"coil":
			if game.cord_on and game.cord._touching(s.p, 1.0) != Vector2.INF:
				s.hold = 3.0
				if randf() < delta * 14.0:
					var at := Vector3(s.p.x, 0.15, s.p.y)
					game.fx.arc(at, at + Vector3(randf_range(-0.5, 0.5), 0.7, randf_range(-0.5, 0.5)), 0.06, 0.02)
			s.hold = maxf(0.0, s.hold - delta)
			return s.hold > 0.0
		"far":
			var out: float = game.cord.used() if game.cord_on else 0.0
			s.read.text = "CABLE OUT  %.0f / %.0f m" % [out, s.need]
			return game.cord_on and out >= s.need
	return false

func _under(r: Rect2) -> bool:
	return z._jammed(r) or z.blocks.any(func(b: Dictionary) -> bool: return r.intersects(level.walls[b.i]))

func _run_work(g: Dictionary, delta: float) -> void:
	var wired: bool = switches.any(func(s: Dictionary) -> bool: return s.c == g.c)
	var sig: bool = on_colour.get(g.c, false)
	g.m.emission_energy_multiplier = 0.9 if sig else 0.25
	match g.t:
		"door", "latch", "shutter":
			var open := sig
			if g.t == "latch":
				g.on = g.on or sig
				open = g.on
			elif g.t == "shutter":
				open = not sig
			open = open or g.get("kept", false)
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
			# It waits at each end long enough to step on or off.
			var k := clampf(0.5 - 0.85 * cos(g.t_go * 0.9), 0.0, 1.0)
			var off: Vector2 = g.way * k
			var move: Vector2 = off - g.off
			var under: Rect2 = level.bridges[g.bridge]
			if move != Vector2.ZERO:
				if under.has_point(game.player.pos2) and game.player.position.y < 0.5:
					game.player.pos2 += move
				for b: Dictionary in z.blocks:
					if under.has_point(b.p):
						z._shift(b, move)
			g.off = off
			g.slab.position = Vector3(off.x, 0, off.y)
			level.bridges[g.bridge] = Rect2(g.r.position + off, g.r.size).grow(0.1)
		"fence":
			var on := not sig
			g.beams.visible = on
			var p: Vector2 = game.player.pos2
			if on and game.player.position.y < 1.0 and p.distance_to(p.clamp(g.r.position, g.r.end)) < 0.45:
				game.fx.spray(Vector3(p.x, 0.8, p.y), Vector3.UP, Color(0.5, 0.8, 1.0), 24, 9.0, 1.0, 0.3)
				game.sfx.play("glass_tick", 0.0, 0.4)
				game.fall_in()

func keep(c: int) -> void:
	for g: Dictionary in works:
		if g.t == "door" and g.c == c:
			g.kept = true

func shut(c: int) -> bool:
	return works.any(func(g: Dictionary) -> bool: return g.t == "door" and g.c == c and g.k < 0.3 and not on_colour.get(c, false))

func step(delta: float) -> void:
	var all := {}
	for s: Dictionary in switches:
		var now := _run_switch(s, delta)
		if s.has("live"):
			if now != s.live:
				game.sfx.play("click", -5.0, 1.3 if now else 0.8)
			s.live = now
			s.m.emission_energy_multiplier = 3.0 if now else 0.15
		all[s.c] = all.get(s.c, true) and now
	for c: int in all:
		if all[c] and not on_colour.get(c, false):
			game.sfx.play("spawn", -6.0, 1.5)
	on_colour = all
	# Let go of a battery once it has dropped in, or the winch goes on complaining about it.
	var line: Node = game.hook
	if line.state == "stuck" and line.what.get("kind", "") == "block" and line.what.b.held:
		line.drop()
	for c: int in wires:
		wires[c].emission_energy_multiplier = 0.7 if all.get(c, false) else 0.12
	for g: Dictionary in works:
		_run_work(g, delta)
	for i in range(pickups.size() - 1, -1, -1):
		if game.player.pos2.distance_to(pickups[i].p) < 0.9:
			extra += pickups[i].m
			game.sfx.play("clank", -2.0, 1.4)
			game.hud.say("+%d M OF CABLE" % int(pickups[i].m), 1.5)
			pickups[i].n.queue_free()
			pickups.remove_at(i)

func _spot(at: Vector2) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(at.x, 0, at.y)
	add_child(n)
	return n
