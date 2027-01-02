extends Node3D
# Things that work with the cable, and the rooms built out of them.
#  post:   goes live while the cable is bent round it
#  block:  a heavy battery you drag by looping the cable round it and reeling in
#  plate:  goes live when a block sits on it, and holds it there
#  socket: plug in here to start the cable afresh; a dead robot is hauled to the last one used
#  ring:   a hook point on a pole; throw the line at it and winch yourself over
#  pulley: hook its handle and reel in: pulls a bridge across, or lifts a gate that sinks again
#          when you stop. A gate cannot close on the cable, so once you are through it stays open.
#  cleat:  a horned hook in the floor, like a boat's. Take the cable round the back of it and it is made
#          fast: pulled tight from there on, so a cable between two cleats trips whatever crosses it.
#          Send power down the cable and the circuit behind the cleat comes on.
#  gate with "by": opens once those cleats have been powered
#  pad:    takes you to the next room once everything in this one is live
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const T := preload("res://scripts/tune.gd")
const Levels := preload("res://scripts/levels.gd")
const Works := preload("res://scripts/works.gd")
const Guide := preload("res://scripts/guide.gd")
const C := preload("res://scripts/concrete.gd")
const Weld := preload("res://scripts/weld.gd")
const Stone := preload("res://scripts/stone.gd")
const Cover := preload("res://scripts/cover.gd")
const Lab := preload("res://scripts/lab.gd")
# The sandbox (the test lab, lab.gd), the levels, then the practice rooms. "arena" is the old
# sandbox: it stays behind the title screen and under the explosion lab.
const ORDER := ["lab", "wake", "drop", "dark", "hold", "shift", "crossing", "round", "factory", "posts", "battery", "sockets", "gap", "pulleys", "wire"]
const LIVE := Color(0.25, 1.0, 0.75)
const DEAD := Color(1.0, 0.16, 0.05)
const WARM := Color(1.0, 0.6, 0.2)

static func data(name: String) -> Dictionary:
	if name == "lab":
		return Lab.room()
	return ROOMS[name] if ROOMS.has(name) else Levels.ROOMS[name]

const ROOMS := {
	"arena": {
		"name": "Sandbox", "goal": "",
		"sockets": [Vector2(13.5, 2.5), Vector2(-14.5, 5.0)], "blocks": [Vector2(9.0, 10.5)], "light": true, "rings": [Vector2(16.5, -3.0), Vector2(-4.0, 12.0)], "cleats": [Vector2(-9.0, -11.3), Vector2(-15.2, -2.4), Vector2(3.6, 1.2)],
		"pad": Vector2(4.6, -11.2)},
	"posts": {
		"name": "1. Posts", "goal": "Bend the cable round every post, then reach the lift", "cable": 57.0,
		"posts": [Vector2(-10, 3), Vector2(2, 7), Vector2(10, -4)], "pad": Vector2(15.5, 1),
		"covers": [["concrete", Vector2(-4, -3), Vector2(3.0, 0.7)], ["wood", Vector2(-3.5, 10), Vector2(2.72, 0.5)], ["metal", Vector2(5.5, 0.5), Vector2(0.7, 3.0)], ["concrete", Vector2(-13.5, -2.5), Vector2(2.5, 0.7)]],
		"foes": [["scrapper", Vector2(-13, 8)], ["scrapper", Vector2(8, 10)], ["gunner", Vector2(13, 7)]]},
	"battery": {
		"name": "2. Battery", "goal": "Loop the cable round the battery and reel in (Q) to drag it onto the plate", "cable": 46.0,
		"blocks": [Vector2(5, 2)], "plates": [Vector2(5, -6.0)], "pad": Vector2(-13, 8.5),
		"covers": [["concrete", Vector2(-5, 1), Vector2(0.7, 3.0)], ["metal", Vector2(-3, 8), Vector2(3.0, 0.7)], ["wood", Vector2(14, 0), Vector2(0.5, 2.72)]],
		"foes": [["scrapper", Vector2(-12, 6)], ["gunner", Vector2(-9, 11)]]},
	"sockets": {
		"name": "3. Sockets", "goal": "The cable is short here. Plug in (press E) along the way to reach the lift", "cable": 19.0,
		"sockets": [Vector2(4, -5), Vector2(-6, 1.5), Vector2(1.5, 9.5)], "pad": Vector2(15, 10),
		"bulkheads": [Rect2(-19, -2.3, 25, 0.6), Rect2(-8, 4.7, 27, 0.6)],
		"covers": [["concrete", Vector2(11.5, 0.5), Vector2(0.7, 3.0)], ["metal", Vector2(0, 2.8), Vector2(3.0, 0.7)], ["wood", Vector2(-12, 8.5), Vector2(0.5, 2.72)], ["concrete", Vector2(7.5, 10), Vector2(0.7, 2.5)]],
		"foes": [["scrapper", Vector2(14, 2.5)], ["scrapper", Vector2(-13, 2)], ["scrapper", Vector2(-14, 11)], ["gunner", Vector2(10, 11.5)]]},
	"gap": {
		"name": "4. The gap", "goal": "Hold E, point, let go to loop a hook ring. Then hold E to winch across", "cable": 50.0,
		"gaps": [Rect2(-20, -4, 40, 4), Rect2(-20, 4, 40, 4)], "posts": [Vector2(-10, 2)],
		"rings": [Vector2(0, 1.2), Vector2(-3, 9.2)], "pad": Vector2(13, 11),
		"covers": [["concrete", Vector2(5, 2), Vector2(0.7, 2.5)], ["metal", Vector2(4.5, 10.5), Vector2(0.7, 3.0)]],
		"foes": [["drone", Vector2(8, 2)], ["gunner", Vector2(12, 9)], ["drone", Vector2(-12, 11)]]},
	"pulleys": {
		"name": "5. Pulleys", "goal": "Throw a loop round a pulley handle, then hold E to wind it. The gate sinks when you let go, so be quick", "cable": 46.0,
		"gaps": [Rect2(-20, -5, 40, 3.6)],
		"bulkheads": [Rect2(-19, 4, 21, 0.6), Rect2(5, 4, 14, 0.6)],
		"pulleys": [{"p": Vector2(-7, -7), "kind": "bridge", "r": Rect2(2.2, -5, 2.6, 3.6), "up": 1.8},
			{"p": Vector2(-7.5, 1.5), "kind": "gate", "r": Rect2(2, 4, 3, 0.6), "up": 1.5, "down": 4.0}],
		"pad": Vector2(-12, 10),
		"covers": [["metal", Vector2(9, 1), Vector2(0.7, 3.0)], ["concrete", Vector2(-3, 8), Vector2(0.7, 2.5)], ["concrete", Vector2(6, 9), Vector2(2.5, 0.7)]],
		"foes": [["barrel", Vector2(1, -8)], ["barrel", Vector2(7, 2.6)], ["scrapper", Vector2(12, 1)], ["gunner", Vector2(-9, 11)], ["scrapper", Vector2(-6, 10)], ["scrapper", Vector2(0, 11)]]},
	"wire": {
		"name": "6. Live wire", "goal": "Tie your cable off at the cleats (E) to switch their circuits on", "cable": 68.0,
		"gaps": [Rect2(-20, -7, 40, 2.2)],
		"bulkheads": [Rect2(-19, 1, 16, 0.6), Rect2(0, 1, 19, 0.6)],
		"cleats": [Vector2(-9, -2), Vector2(-9, 6.5), Vector2(6, 7.6)], "pairs": [[1, 2]],
		"gates": [{"r": Rect2(-3, 1, 3, 0.6), "by": [0]}],
		"pad": Vector2(0.5, 11.5),
		"covers": [["concrete", Vector2(4, -2), Vector2(3.0, 0.7)], ["pillar", Vector2(-4.5, -3), Vector2(0.9, 0.9)], ["metal", Vector2(-0.5, 5.0), Vector2(3.0, 0.7)], ["concrete", Vector2(-4, 9), Vector2(0.7, 2.5)], ["wood", Vector2(13, 9), Vector2(0.5, 2.72)]],
		"foes": [["scrapper", Vector2(10, -2)], ["gunner", Vector2(13, 11)], ["scrapper", Vector2(-14, 9)], ["scrapper", Vector2(3, 9)], ["scrapper", Vector2(13, 4)]]}}

var game: Node
var level: Node3D
var which := "arena"
var info: Dictionary
var posts: Array = []
var blocks: Array = []
# A pool of light over wherever the step wants you next, so the way on is lit in a dark room.
var beacon: OmniLight3D
# A level's floodlight switch ("floodlights": where it stands): walk up to it once and the hall lights come on.
var floods := false
var _flood_lamp: OmniLight3D
var plates: Array = []
var sockets: Array = []
var rings: Array = []
var pulleys: Array = []
var cleats: Array = []
var gates: Array = []
var pad := {}
var near_socket := {}
# Places in "mends" whose repair cell has been put out.
var _mended := {}
var _loosed := false
# Pieces of the concrete kit you can shoot and shove things over; the rest stop everything.
const FLOOD := 1.45
const WAIST := ["barrier", "block", "steps", "ramp", "rubble", "pipe", "conveyor", "plinth", "wall_broken", "slab_stack", "teeth", "parapet"]
var towing := 0.0
var was_done := false
# How far you are through a level's steps, and the robots this step sent.
var stage := -1
var brood: Array = []
# Switches and what they work, in levels that have "items".
var works: Node3D

func build(name: String, of: Node3D, game_: Node) -> void:
	which = name
	level = of
	game = game_
	info = data(name)
	var steel := S.worn("post", Color(0.3, 0.3, 0.3), 0.7, 0.45, {"rust": 0.6, "scale": 2.0})
	var black := S.worn("post_dark", Color(0.08, 0.08, 0.08), 0.4, 0.5, {"scale": 2.0})
	var tape := S.worn("post_tape", Color(0.6, 0.36, 0.05), 0.0, 0.75, {"grime": 0.8, "scuffs": 1.0, "scale": 2.5})
	# The winch at the base is the first socket.
	sockets.append({"p": level.room.BASE, "home": game.home_at, "base": true})
	_scenery(info.get("concrete", []))
	if info.has("floodlights"):
		_build_floods(info.floodlights, steel, black)
	var poured := Node3D.new()
	add_child(poured)
	for r: Rect2 in info.get("bulkheads", []):
		_solid(r)
		var c := r.get_center()
		if float(T.v.style_concrete) >= 0.5:
			_cast_wall(poured, r)
			continue
		if r.size.y > r.size.x:
			# One running the other way.
			B.box(self, Vector3(r.size.x * 0.7, 2.2, r.size.y), S.worn("bulkhead", Color(0.24, 0.25, 0.26), 0.6, 0.5, {"rust": 0.6, "scale": 1.2}), Vector3(c.x, 1.1, c.y))
			B.box(self, Vector3(r.size.x, 0.22, r.size.y), steel, Vector3(c.x, 2.25, c.y))
			B.box(self, Vector3(r.size.x, 0.3, r.size.y), black, Vector3(c.x, 0.15, c.y))
			for i in int(r.size.y / 2.5):
				B.box(self, Vector3(r.size.x, 2.2, 0.2), steel, Vector3(c.x, 1.1, r.position.y + 1.2 + i * 2.5))
			continue
		B.box(self, Vector3(r.size.x, 2.2, r.size.y * 0.7), S.worn("bulkhead", Color(0.24, 0.25, 0.26), 0.6, 0.5, {"rust": 0.6, "scale": 1.2}), Vector3(c.x, 1.1, c.y))
		B.box(self, Vector3(r.size.x, 0.22, r.size.y), steel, Vector3(c.x, 2.25, c.y))
		B.box(self, Vector3(r.size.x, 0.3, r.size.y), black, Vector3(c.x, 0.15, c.y))
		for i in int(r.size.x / 2.5):
			B.box(self, Vector3(0.2, 2.2, r.size.y), steel, Vector3(r.position.x + 1.2 + i * 2.5, 1.1, c.y))
	Weld.under(poured)
	for at: Vector2 in info.get("posts", []):
		_solid(Rect2(at - Vector2(0.35, 0.35), Vector2(0.7, 0.7)))
		var n := _spot(at)
		B.box(n, Vector3(0.8, 0.2, 0.8), black, Vector3(0, 0.1, 0))
		B.tube(n, 0.2, 0.26, 1.7, steel, Vector3(0, 0.9, 0))
		for y in [0.35, 0.6, 0.85]:
			B.tube(n, 0.36, 0.36, 0.08, black, Vector3(0, y, 0))
		posts.append(_lit({"n": n, "p": at, "live": false}, n, Vector3(0, 1.85, 0), 0.19))
	for at: Vector2 in info.get("plates", []):
		var n := _spot(at)
		B.box(n, Vector3(2.0, 0.06, 2.0), black, Vector3(0, 0.03, 0))
		for x in [-0.95, 0.95]:
			B.box(n, Vector3(0.1, 0.08, 2.0), tape, Vector3(x, 0.04, 0))
			B.box(n, Vector3(2.0, 0.08, 0.1), tape, Vector3(0, 0.04, x))
		plates.append(_lit({"n": n, "p": at, "live": false}, n, Vector3(0, 0.12, 0), 0.3))
	for at: Vector2 in info.get("blocks", []):
		var half := Vector2(0.75, 0.75)
		var i := _solid(Rect2(at - half, half * 2.0), true)
		# Walking into it means shoving it, never taking cover behind it.
		level.shoved[i] = true
		var n := _spot(at)
		B.box(n, Vector3(1.5, 1.0, 1.5), steel, Vector3(0, 0.55, 0))
		B.box(n, Vector3(1.56, 0.16, 1.56), black, Vector3(0, 0.12, 0))
		B.box(n, Vector3(1.54, 0.12, 1.54), tape, Vector3(0, 0.95, 0))
		for x in [-0.4, 0.4]:
			B.tube(n, 0.16, 0.2, 0.2, black, Vector3(x, 1.12, 0))
		blocks.append(_lit({"n": n, "p": at, "i": i, "held": false}, n, Vector3(0, 1.1, 0.45), 0.09, WARM))
	for at: Vector2 in info.get("sockets", []):
		var n := _spot(at)
		B.tube(n, 0.62, 0.7, 0.08, black, Vector3(0, 0.04, 0))
		B.tube(n, 0.3, 0.38, 0.34, steel, Vector3(0, 0.2, 0))
		B.tube(n, 0.34, 0.34, 0.06, tape, Vector3(0, 0.3, 0))
		sockets.append(_lit({"n": n, "p": at, "home": at}, n, Vector3(0, 0.42, 0), 0.13, WARM))
	for at: Vector2 in info.get("rings", []):
		var n := _spot(at)
		B.tube(n, 0.05, 0.09, 1.5, steel, Vector3(0, 0.75, 0))
		B.tube(n, 0.3, 0.36, 0.1, black, Vector3(0, 0.05, 0))
		var loop := TorusMesh.new()
		loop.inner_radius = 0.2
		loop.outer_radius = 0.29
		B.node(n, loop, tape, Vector3(0, 1.72, 0), Vector3(PI / 2, 0.6, 0))
		rings.append(_lit({"n": n, "p": at}, n, Vector3(0, 1.72, 0), 0.07, Color(0.4, 0.85, 1.0)))
	for d: Dictionary in info.get("pulleys", []):
		pulleys.append(_build_pulley(d, steel, black, tape))
	for at: Vector2 in info.get("cleats", []):
		cleats.append(_build_cleat(at, steel, black, tape))
	for d: Dictionary in info.get("gates", []):
		gates.append(_build_gate(d, black, tape))
	if info.has("pad"):
		var n := _spot(info.pad)
		B.tube(n, 1.25, 1.35, 0.1, black, Vector3(0, 0.05, 0), Vector3.ZERO, 8)
		B.tube(n, 1.05, 1.05, 0.12, steel, Vector3(0, 0.06, 0), Vector3.ZERO, 8)
		pad = _lit({"n": n, "p": info.pad, "live": false, "k": 0.0}, n, Vector3(0, 0.1, 0), 0.34)
	if info.has("items"):
		works = Works.new()
		add_child(works)
		works.build(self)
	# A level with floors of its own is big enough to get lost in.
	if info.has("floors"):
		var guide := Guide.new()
		add_child(guide)
		guide.build(self)
	_recolour()

# A dividing wall poured like the rest of the place: panel, kerb, capping, and a rib every few metres.
func _cast_wall(parent: Node3D, r: Rect2) -> void:
	C.wall_block(parent, r, 2.25)
	var long := maxf(r.size.x, r.size.y)
	var flat := r.size.x > r.size.y
	for i in int(long / 2.5):
		var p := r.position + (Vector2(1.2 + i * 2.5, r.size.y / 2.0) if flat else Vector2(r.size.x / 2.0, 1.2 + i * 2.5))
		C.box(parent, Vector3(0.34, 2.2, r.size.y + 0.16) if flat else Vector3(r.size.x + 0.16, 2.2, 0.34), C.mat(0.84), Vector3(p.x, 1.1, p.y), Vector3.ZERO, 0.06)

# "concrete": [kind, where, turn, options] from the kit (concrete.gd), each as solid as it looks.
func _scenery(list: Array) -> void:
	if list.is_empty():
		return
	var holder := Node3D.new()
	add_child(holder)
	for d: Array in list:
		var at: Vector2 = d[1]
		var turn: float = d[2] if d.size() > 2 else 0.0
		if Stone.takes(d[0]):
			level.add_stone(d[0], at, turn, d[3] if d.size() > 3 else {})
			continue
		var n := C.piece(d[0], holder, Vector3(at.x, 0, at.y), d[2] if d.size() > 2 else 0.0, d[3] if d.size() > 3 else {})
		for r: Rect2 in C.rects(n):
			_solid(r, d[0] in WAIST)
	Weld.under(holder)

# A switch cabinet with a lamp on it: red until thrown.
func _build_floods(at: Vector2, steel: Material, black: Material) -> void:
	_solid(Rect2(at - Vector2(0.35, 0.25), Vector2(0.7, 0.5)), true)
	var n := _spot(at)
	B.box(n, Vector3(0.7, 1.1, 0.5), steel, Vector3(0, 0.55, 0))
	B.box(n, Vector3(0.5, 0.35, 0.06), black, Vector3(0, 0.75, 0.27))
	B.box(n, Vector3(0.08, 0.3, 0.08), black, Vector3(0.18, 1.2, 0))
	_flood_lamp = B.lamp(n, Color(1.0, 0.2, 0.1), 1.6, 4.0, Vector3(0, 1.6, 0.2))

func _floodlights() -> void:
	if floods or not info.has("floodlights") or game.player.pos2.distance_to(info.floodlights) > 1.3:
		return
	floods = true
	_flood_lamp.light_color = Color(0.3, 1.0, 0.5)
	level.mains_goal *= FLOOD
	game.hud.say("FLOODLIGHTS ON", 1.6)
	game.sfx.play("clank", -1.0, 0.6)
	game.sfx.play("spawn", -6.0, 0.7)

# Two stubs and a bar with horns, bolted to a plate.
func _build_cleat(at: Vector2, steel: Material, black: Material, tape: Material) -> Dictionary:
	_solid(Rect2(at - Vector2(0.26, 0.26), Vector2(0.52, 0.52)), true)
	var n := _spot(at)
	B.tube(n, 0.72, 0.78, 0.07, black, Vector3(0, 0.035, 0), Vector3.ZERO, 10)
	B.tube(n, 0.6, 0.6, 0.08, tape, Vector3(0, 0.035, 0), Vector3.ZERO, 10)
	B.box(n, Vector3(0.62, 0.1, 0.4), steel, Vector3(0, 0.1, 0))
	for x in [-0.15, 0.15]:
		B.tube(n, 0.085, 0.12, 0.42, steel, Vector3(x, 0.32, 0), Vector3.ZERO, 10)
	B.tube(n, 0.1, 0.1, 0.6, steel, Vector3(0, 0.55, 0), Vector3(0, 0, PI / 2), 10)
	for x in [-1.0, 1.0]:
		B.tube(n, 0.045, 0.1, 0.34, steel, Vector3(x * 0.44, 0.6, 0), Vector3(0, 0, -x * 1.2), 10)
	return _lit({"n": n, "p": at, "live": false, "fast": false, "k": 0.0}, n, Vector3(0, 0.68, 0), 0.08, WARM)

# A slab that sinks into the floor when its circuit comes on. A cable along the floor shows which.
func _build_gate(d: Dictionary, black: Material, tape: Material) -> Dictionary:
	var g := d.duplicate()
	var r: Rect2 = d.r
	var c := r.get_center()
	g.merge({"i": _solid(r), "k": 0.0, "slab": Node3D.new(), "wire": B.mat(Color(0.02, 0.02, 0.02), 0.0, 0.5, DEAD, 1.2)})
	g.slab.position = Vector3(c.x, 0, c.y)
	add_child(g.slab)
	B.box(g.slab, Vector3(r.size.x, 2.1, r.size.y * 0.6), S.worn("gate", Color(0.3, 0.3, 0.31), 0.7, 0.45, {"rust": 0.7, "scale": 1.4}), Vector3(0, 1.05, 0))
	for y in [0.3, 1.9]:
		B.box(g.slab, Vector3(r.size.x, 0.22, r.size.y * 0.7), tape, Vector3(0, y, 0))
	for x in [-1.0, 1.0]:
		B.box(self, Vector3(0.35, 2.5, r.size.y * 1.3), black, Vector3(c.x + x * (r.size.x / 2.0 + 0.1), 1.25, c.y))
	for i: int in d.get("by", []):
		var from: Vector2 = cleats[i].p
		var bend := Vector2(c.x, from.y)
		B.box(self, Vector3(absf(bend.x - from.x), 0.03, 0.07), g.wire, Vector3((from.x + bend.x) / 2.0, 0.02, from.y))
		B.box(self, Vector3(0.07, 0.03, absf(c.y - bend.y)), g.wire, Vector3(c.x, 0.02, (c.y + bend.y) / 2.0))
	return g

# How far round this cleat the cable goes, in radians.
func wrapped(d: Dictionary) -> float:
	var c: Node = game.cord
	var turn := 0.0
	for k in c.corners.size():
		var here: Vector2 = c.corners[k]
		if here.distance_to(d.p) > 0.62:
			continue
		var prev: Vector2 = c.corners[k - 1] if k > 0 else c.socket
		var next: Vector2 = c.corners[k + 1] if k + 1 < c.corners.size() else c.end
		turn += (here - prev).angle_to(next - here)
	return absf(turn)

func _run_cleats(delta: float) -> void:
	var c: Node = game.cord
	for d in cleats:
		var was: bool = d.fast
		d.turn = wrapped(d) if game.cord_on else 0.0
		d.fast = d.get("tied", false) or d.turn > deg_to_rad(float(T.v.cleat_turn))
		if d.fast and not was:
			game.sfx.play("clank", -1.0, 0.7)
			game.sfx.play("cord", -4.0, 1.2)
			game.fx.spray(Vector3(d.p.x, 0.4, d.p.y), Vector3.UP, Color(1.0, 0.75, 0.4), 10, 5.0, 1.2, 0.25)
			game.hud.say("MADE FAST", 1.0)
			c.strain = 1.0
	for i in cleats.size():
		var d: Dictionary = cleats[i]
		if d.live:
			continue
		var ready: bool = d.fast
		for pair in info.get("pairs", []):
			if pair.has(i):
				ready = ready and pair.all(func(j: int) -> bool: return cleats[j].fast)
		d.k = clampf(d.k + (delta / float(T.v.circuit_time) if ready else -delta * 0.5), 0.0, 1.0)
		if ready:
			if randf() < delta * 16.0:
				var at := Vector3(d.p.x, 0.6, d.p.y)
				game.fx.arc(at + Vector3(randf_range(-0.5, 0.5), 0.1, randf_range(-0.5, 0.5)), at + Vector3(randf_range(-0.3, 0.3), randf_range(0.2, 0.9), randf_range(-0.3, 0.3)), 0.06, 0.02)
			if d.k >= 1.0:
				d.live = true
				game.sfx.play("spawn", -2.0, 0.8)
				game.camera_kick(Vector2.ZERO, 0.2)
		_colour(d, LIVE if d.live else (Color(0.5, 0.8, 1.0) if c.live and d.fast else (Color(1.0, 0.9, 0.5) if d.fast else DEAD)), 1.0 + d.k * 2.0)
	for g in gates:
		var open: bool = g.get("by", []).all(func(i: int) -> bool: return cleats[i].live) and stage > int(g.get("step", -2))
		if open and g.k == 0.0:
			game.sfx.play("clank", 0.0, 0.4)
		if open and g.k < 1.0:
			g.k = minf(1.0, g.k + delta / 1.2)
			g.slab.position.y = -2.2 * smoothstep(0.0, 1.0, g.k)
			game.trauma = maxf(game.trauma, 0.12)
			if g.k > 0.6:
				level.walls[g.i] = level.GONE
			g.wire.emission = LIVE

# A gantry with a wheel: the handle hangs on one side, a weight on the other.
func _build_pulley(d: Dictionary, steel: Material, black: Material, tape: Material) -> Dictionary:
	var n := _spot(d.p)
	var q := d.duplicate()
	q.merge({"n": n, "k": 0.0, "pull": 0.0, "live": false, "out": Vector2.ZERO})
	for x in [-0.75, 0.75]:
		B.box(n, Vector3(0.14, 2.9, 0.14), steel, Vector3(x, 1.45, -0.5))
		B.box(n, Vector3(0.3, 0.1, 0.9), black, Vector3(x, 0.05, -0.5))
	B.box(n, Vector3(1.8, 0.2, 0.2), black, Vector3(0, 2.9, -0.5))
	q.wheel = Node3D.new()
	q.wheel.position = Vector3(0, 2.55, -0.3)
	n.add_child(q.wheel)
	B.tube(q.wheel, 0.34, 0.34, 0.1, steel, Vector3.ZERO, Vector3(0, 0, PI / 2))
	for i in 3:
		B.box(q.wheel, Vector3(0.12, 0.6, 0.07), tape, Vector3.ZERO, Vector3(i * PI / 3.0, 0, 0))
	q.weight = Node3D.new()
	n.add_child(q.weight)
	B.box(q.weight, Vector3(0.6, 0.55, 0.3), steel, Vector3(0, 0.3, -0.62))
	B.box(q.weight, Vector3(0.62, 0.1, 0.32), tape, Vector3(0, 0.3, -0.62))
	q.rope = B.tube(n, 0.025, 0.025, 1.0, black)
	q.rope2 = B.tube(n, 0.025, 0.025, 1.0, black)
	q.grip = Node3D.new()
	n.add_child(q.grip)
	var loop := TorusMesh.new()
	loop.inner_radius = 0.16
	loop.outer_radius = 0.24
	B.node(q.grip, loop, tape, Vector3.ZERO, Vector3(PI / 2, 0.6, 0))
	_lit(q, n, Vector3(0, 3.1, -0.5), 0.12)
	var r: Rect2 = d.r
	var c := r.get_center()
	q.door = Node3D.new()
	q.door.position = Vector3(c.x, 0, c.y)
	add_child(q.door)
	if d.kind == "gate":
		q.i = _solid(r)
		q.slab = Node3D.new()
		q.door.add_child(q.slab)
		B.box(q.slab, Vector3(r.size.x, 2.1, r.size.y * 0.6), S.worn("gate", Color(0.3, 0.3, 0.31), 0.7, 0.45, {"rust": 0.7, "scale": 1.4}), Vector3(0, 1.05, 0))
		for y in [0.15, 1.95]:
			B.box(q.slab, Vector3(r.size.x, 0.25, r.size.y * 0.7), tape, Vector3(0, y, 0))
		for x in [-1.0, 1.0]:
			B.box(q.door, Vector3(0.35, 4.2, r.size.y * 1.3), black, Vector3(x * (r.size.x / 2.0 + 0.1), 2.1, 0))
	else:
		q.slab = Node3D.new()
		q.door.add_child(q.slab)
		B.box(q.slab, Vector3(r.size.x, 0.16, r.size.y + 0.3), S.worn("bridge", Color(0.3, 0.3, 0.3), 0.6, 0.5, {"rust": 0.6, "scale": 1.5}), Vector3(0, -0.1, 0))
		for x in [-1.0, 1.0]:
			B.box(q.slab, Vector3(0.16, 0.1, r.size.y + 0.3), tape, Vector3(x * (r.size.x / 2.0 - 0.08), 0.0, 0))
	_pose(q)
	return q

# Where the handle is: it comes toward whoever is pulling it.
func handle(q: Dictionary) -> Vector3:
	return q.n.position + Vector3(q.out.x * q.k, 1.45, q.out.y * q.k)

func wind(q: Dictionary, delta: float) -> void:
	if q.kind in ["lever", "crank"]:
		works.wind(q, delta)
		return
	if q.pull <= 0.0 and q.k < 0.05:
		q.out = (game.player.pos2 - q.p).normalized() * 1.3
	q.pull = 0.12
	if q.k < 1.0:
		q.k = minf(1.0, q.k + delta / q.up)
		game.sfx.play("click", -9.0, 0.5 + q.k * 0.3, 0.05, 80)
		game.trauma = maxf(game.trauma, 0.12)
		if q.k >= 1.0:
			game.sfx.play("clank", 1.0, 0.5)
			game.camera_kick(Vector2.ZERO, 0.3)

func _run_pulley(q: Dictionary, delta: float) -> void:
	if q.kind in ["lever", "crank"]:
		works.run_winder(q, delta)
		return
	q.pull = maxf(0.0, q.pull - delta)
	if q.kind == "bridge":
		if q.k >= 1.0 and not q.live:
			q.live = true
			level.bridges.append(q.r.grow_individual(0.0, 0.2, 0.0, 0.2))
			game.hud.say("BRIDGE LOCKED", 1.5)
		elif q.pull <= 0.0 and not q.live:
			q.k = maxf(0.0, q.k - delta / 4.0)
	else:
		if q.k >= 0.95:
			q.live = true
		if q.pull <= 0.0 and q.k > 0.0 and not (q.k < 0.8 and _jammed(q.r)):
			q.k = maxf(0.0, q.k - delta / q.down)
			if q.k <= 0.0:
				game.sfx.play("clank", 0.0, 0.4)
				game.camera_kick(Vector2.ZERO, 0.2)
		level.walls[q.i] = level.GONE if q.k > 0.6 or (q.k > 0.0 and level.walls[q.i] == level.GONE and _jammed(q.r)) else q.r
	_pose(q)

# The cable, or anyone under it, holds a gate up.
func _jammed(r: Rect2) -> bool:
	var g := r.grow(0.5)
	if g.has_point(game.player.pos2) or game.enemies.any(func(e: Node) -> bool: return g.has_point(e.pos2)):
		return true
	for leg in game.cord.legs():
		for i in 21:
			if r.has_point(leg[0].lerp(leg[1], i / 20.0)):
				return true
		if Geometry2D.segment_intersects_segment(leg[0], leg[1], Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y)) != null:
			return true
	return false

func _pose(q: Dictionary) -> void:
	var k: float = q.k
	if q.kind == "gate":
		q.slab.position.y = k * 2.0
	else:
		q.slab.position = Vector3(0, -0.22 if k < 1.0 else 0.0, (1.0 - k) * (q.r.size.y + 0.3))
	q.weight.position.y = k * 1.5
	q.wheel.rotation.x = k * 9.0
	var at: Vector3 = handle(q) - q.n.position
	q.grip.position = at
	_stretch(q.rope, Vector3(0, 2.6, 0.02), at)
	_stretch(q.rope2, Vector3(0, 2.6, -0.62), Vector3(0, 0.55 + k * 1.5, -0.62))

func _stretch(n: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var up := d.normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis(x, d, x.cross(up)), (a + b) / 2.0)

func _spot(at: Vector2) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(at.x, 0, at.y)
	add_child(n)
	return n

func _solid(r: Rect2, low := false) -> int:
	level.walls.append(r)
	level.low.append(low)
	level.owners.append(null)
	return level.walls.size() - 1

func _lit(d: Dictionary, n: Node3D, at: Vector3, size: float, color := DEAD) -> Dictionary:
	d["m"] = B.mat(Color(0.02, 0.02, 0.02), 0.0, 0.5, color, 3.0)
	B.ball(n, size, d.m, at, 0.5)
	d["l"] = B.lamp(n, color, 1.3, 3.5, at + Vector3(0, 0.5, 0))
	return d

func _colour(d: Dictionary, c: Color, power := 1.0) -> void:
	d.m.emission = c
	d.m.emission_energy_multiplier = 3.0 * power
	d.l.light_color = c
	d.l.light_energy = 1.4 * power

func _recolour() -> void:
	for d in posts + plates + pulleys:
		_colour(d, LIVE if d.live else DEAD)
	if pad.size():
		_colour(pad, LIVE if pad.live else DEAD, 1.6 if pad.live else 0.6)
	for s in sockets:
		if not s.has("base"):
			_colour(s, LIVE if game.cord and game.cord.socket == s.p else WARM)

func steps() -> Array:
	return info.get("steps", [])

func _run_steps() -> void:
	if steps().is_empty():
		return
	if stage < 0:
		_begin(0)
	var s: Dictionary = steps()[stage]
	var done := false
	if s.has("near"):
		done = game.player.pos2.distance_to(s.near) < float(s.get("r", 2.0)) and not game.player.reeling
	elif s.has("kill"):
		done = left_alive().is_empty()
	elif s.has("plug"):
		done = game.cord.socket == s.plug
	elif s.has("fast"):
		done = cleats[s.fast].fast
	elif s.has("live"):
		done = live() >= int(s.live)
	elif s.has("on"):
		done = works.on_colour.get(int(s.on), false)
	if done:
		game.sfx.play("spawn", -5.0, 1.5)
		game.player.hp = minf(100.0, game.player.hp + 25.0)
		_begin(stage + 1)

func _begin(n: int) -> void:
	stage = n
	# A door you have been through stays open, so dying later does not shut you out.
	if works and n > 1 and steps()[n - 1].has("near") and steps()[n - 2].has("on"):
		works.keep(int(steps()[n - 2].on))
	brood = []
	for foe in steps()[n].get("foes", []):
		var at: Vector2 = foe[1]
		# Never right on top of you.
		if at.distance_to(game.player.pos2) < 3.5:
			at = level.resolve(at + (at - game.player.pos2).normalized() * 3.0, 0.8)
		brood.append(game._spawn(foe[0], at))
		game._spawn_flare(at)
	var mains: Array = info.get("mood", {}).get("mains", [])
	if mains.size():
		level.mains_goal = mains[mini(n, mains.size() - 1)] * (FLOOD if floods else 1.0)
		if n == 0:
			level.mains = level.mains_goal

func left_alive() -> Array:
	return brood.filter(func(e: Variant) -> bool: return is_instance_valid(e) and not e.dead)

# The step to show. When the way has shut again before you got through, that is how to open it.
func shown() -> Dictionary:
	var s: Dictionary = steps()[stage]
	if works and stage > 0 and s.has("near") and steps()[stage - 1].has("on") and works.shut(int(steps()[stage - 1].on)):
		return steps()[stage - 1]
	# Dying takes the cable off its cleat.
	if stage > 0 and s.has("live") and steps()[stage - 1].has("fast") and not cleats[steps()[stage - 1].fast].fast:
		return steps()[stage - 1]
	return s

# Where to go next, or INF.
func goal_at() -> Vector2:
	if steps().is_empty() or stage < 0:
		return Vector2.INF
	var s := shown()
	if s.has("at"):
		return s.at
	if s.has("near"):
		return s.near
	if s.has("plug"):
		return s.plug
	if s.has("fast"):
		return cleats[s.fast].p
	if s.has("pad"):
		return pad.p
	if s.has("live"):
		for d in plates + cleats:
			if not d.live:
				return d.p
	if s.has("kill"):
		var some := left_alive()
		return some[0].pos2 if some.size() == 1 else Vector2.INF
	return Vector2.INF

func cable() -> float:
	var out := float(info.get("cable", 0.0))
	# A step can let more out, so a cable wound round everything in a fight never strands you.
	if out > 0.0 and info.has("steps") and stage >= 0 and stage < steps().size():
		out += float(steps()[stage].get("more", 0.0))
	if out > 0.0 and works:
		out += works.extra
	return out

func live() -> int:
	# In a level of switches, the floor wiring shows what is on instead of a count.
	if info.has("items"):
		return 0
	return (posts + plates + pulleys + _counted()).filter(func(d: Dictionary) -> bool: return d.live).size()

func total() -> int:
	if info.has("items"):
		return 0
	return posts.size() + plates.size() + pulleys.size() + _counted().size()

# Some cleats are only there to play with.
func _counted() -> Array:
	return [] if info.get("light", false) or info.get("toys", false) else cleats

func step(delta: float) -> void:
	var p: Vector2 = game.player.pos2
	var before := live()
	towing = maxf(0.0, towing - delta)
	_run_steps()
	if works:
		works.step(delta)
	for d in posts:
		d.live = game.cord_on and game.cord.corners.any(func(c: Vector2) -> bool: return c.distance_to(d.p) < 0.75)
	for d in plates:
		for b in blocks:
			if not b.held and b.p.distance_to(d.p) < 0.8:
				_shift(b, d.p - b.p)
				b.held = true
				d.live = true
				_colour(b, LIVE)
				game.sfx.play("clank", 0.0, 0.5)
				game.camera_kick(Vector2.ZERO, 0.3)
	for q in pulleys:
		_run_pulley(q, delta)
	_run_cleats(delta)
	var now := live()
	if now > before:
		game.sfx.play("spawn", -5.0, 1.5)
		game.hud.say("%d OF %d LIVE" % [now, total()], 1.2)
	elif now < before:
		game.sfx.play("click", -2.0, 0.5)
	if pad.size():
		var done: bool = now == total() and (steps().is_empty() or steps()[mini(stage, steps().size() - 1)].has("pad"))
		if done != was_done and (total() > 0 or steps().size()):
			was_done = done
			if done:
				game.hud.say("LIFT POWERED", 1.6)
		pad.live = done
		pad.k = pad.k + delta if done and p.distance_to(pad.p) < 1.15 and game.mode == "play" else 0.0
		if pad.k > 0.9:
			game.clear_room()
			return
	if now != before or Engine.get_process_frames() % 15 == 0:
		_recolour()
	_push_blocks(delta)
	_light_goal(delta)
	_floodlights()
	# "loose": things the level puts where they can be used, on top of what lies about by chance.
	if not _loosed and game.props:
		_loosed = true
		for d: Array in info.get("loose", []):
			var size: Variant = game.props.KINDS[d[0]].size
			game.props.add(d[0], Vector3(d[1].x, size.y * 0.5 + 0.01, d[1].y), Basis(Vector3.UP, d[1].x * 7.0))
	# Repair cells left lying in side rooms: put out as he comes up to them, once each.
	for at: Vector2 in info.get("mends", []):
		if not _mended.has(at) and game.player.hp < 100.0 and at.distance_to(p) < 3.5:
			_mended[at] = true
			game.repairs.put(at)
	near_socket = {}
	for s in sockets:
		var reach := 1.9 if s.has("base") else maxf(1.5, float(info.get("snap", 0.0)))
		if s.p.distance_to(p) < reach and s.p != game.cord.socket:
			near_socket = s
	# Walking over a socket is enough. The winch at the base still asks, so nobody loses a far plug by passing it.
	if near_socket.size() and not near_socket.has("base") and near_socket.p.distance_to(p) < float(info.get("snap", 0.9)) and game.cord_on and game.hook.state != "held":
		plug()
	if near_socket.is_empty():
		near_socket = _by_hand(p)

# A lever, crank or cleat he is standing beside can be worked by hand, with one press.
func _by_hand(p: Vector2) -> Dictionary:
	if is_instance_valid(game.lab):
		var console: Dictionary = game.lab.beside(p)
		if console.size():
			return console
	for q in pulleys:
		if q.kind in ["lever", "crank"] and q.p.distance_to(p) < 1.9 and not (q.kind == "crank" and q.live):
			return {"p": q.p, "use": "winder", "o": q, "label": "PULL" if q.kind == "lever" else "WIND"}
	for d in cleats:
		if not d.fast and not d.live and d.p.distance_to(p) < 1.6:
			return {"p": d.p, "use": "cleat", "o": d, "label": "TIE THE CABLE"}
	return {}

func _light_goal(delta: float) -> void:
	if not beacon:
		beacon = OmniLight3D.new()
		beacon.light_color = Color(0.75, 0.92, 1.0)
		beacon.omni_range = 6.5
		beacon.omni_attenuation = 1.2
		beacon.light_energy = 0.0
		add_child(beacon)
	var at := goal_at()
	var want := 0.0
	if at != Vector2.INF:
		var to := Vector3(at.x, 3.2, at.y)
		# A new goal fades up where it is instead of sliding across the room.
		if beacon.position.distance_to(to) > 2.5 and beacon.light_energy > 0.05:
			want = 0.0
		else:
			beacon.position = to
			want = 1.5
	beacon.light_energy = move_toward(beacon.light_energy, want, delta * 7.0)
	beacon.visible = beacon.light_energy > 0.01

# Walk into a loose battery and it slides.
func _push_blocks(delta: float) -> void:
	var p: Vector2 = game.player.pos2
	var v: Vector2 = game.player.vel
	if v.length() < 0.5:
		return
	for b in blocks:
		if b.held:
			continue
		var r: Rect2 = level.walls[b.i]
		var to := p.clamp(r.position, r.end) - p
		if to.length() > 0.6 or to.length() < 0.001 or v.normalized().dot(to.normalized()) < 0.5:
			continue
		# Along whichever way he is leaning on it most.
		var way := Vector2(signf(to.x), 0) if absf(to.x) > absf(to.y) else Vector2(0, signf(to.y))
		var by := way * float(T.v.tow_speed) * delta
		var moved := r
		moved.position += by
		if _free_of_walls(b, moved):
			for k in _corners_on(b):
				game.cord.corners[k] += by
			_shift(b, by)
			towing = 0.15
			game.sfx.play("stone", -12.0, 0.5, 0.15, 90)
		# Leaning on it to shove it must not count as taking cover behind it.
		game.player.press_time = 0.0
		return

func plug() -> void:
	if near_socket.is_empty() or (not game.cord_on and near_socket.get("use", "") != "station"):
		return
	if near_socket.get("use", "") == "station":
		# Put off a moment: one of them builds the whole room again.
		near_socket.o.run.call_deferred()
		game.sfx.play("click", -2.0, 1.1)
		near_socket = {}
		return
	if near_socket.has("use"):
		var o: Dictionary = near_socket.o
		if near_socket.use == "cleat":
			o.tied = true
		else:
			works.by_hand(o)
		game.sfx.play("clank", -1.0, 0.7)
		near_socket = {}
		return
	game.cord.socket = near_socket.p
	game.home_at = game.level.resolve(near_socket.home, 0.45)
	game.cord.reset(game.player.pos2)
	var at := Vector3(near_socket.p.x, 0.5, near_socket.p.y)
	game.fx.spray(at, Vector3.UP, Color(0.5, 0.8, 1.0), 16, 6.0, 1.0, 0.3)
	game.fx.light(at, Color(0.5, 0.85, 1.0), 4.0, 6.0, 0.25)
	game.sfx.play("clank", -2.0, 0.8)
	game.sfx.play("spawn", -6.0, 1.6)
	game.hud.say("PLUGGED IN", 1.0)
	near_socket = {}
	_recolour()

func _corners_on(b: Dictionary) -> Array:
	var g: Rect2 = level.walls[b.i].grow(game.cord.GAP)
	var found := []
	for k in game.cord.corners.size():
		if game.cord._is_corner(g, game.cord.corners[k]):
			found.append(k)
	return found

# Reeling in with the cable bent round a loose block drags it. True if one is on the line.
func tow(delta: float) -> bool:
	for b in blocks:
		if b.held:
			continue
		var on := _corners_on(b)
		if on.is_empty():
			continue
		var c: Node = game.cord
		var pull := Vector2.ZERO
		for k in on:
			var here: Vector2 = c.corners[k]
			var prev: Vector2 = c.corners[k - 1] if k > 0 else c.socket
			var next: Vector2 = c.corners[k + 1] if k + 1 < c.corners.size() else c.end
			pull += (prev - here).normalized() + (next - here).normalized()
		if pull.length() < 0.15:
			continue
		var go := pull.limit_length(1.0) * float(T.v.tow_speed) * delta
		var moved := Vector2.ZERO
		for axis in [Vector2(go.x, 0), Vector2(0, go.y)]:
			if _free(b, moved + axis):
				moved += axis
		if moved.length() < 0.0001:
			return true
		for k in on:
			c.corners[k] += moved
		_shift(b, moved)
		towing = 0.15
		if randf() < delta * 14.0:
			game.fx.spray(Vector3(b.p.x, 0.06, b.p.y) - Vector3(moved.x, 0, moved.y).normalized() * 0.7, Vector3(0, 0.4, 0), Color(1.0, 0.6, 0.25), 4, 4.0, 0.9, 0.3)
		game.sfx.play("stone", -12.0, 0.5, 0.15, 90)
		game.trauma = maxf(game.trauma, 0.16)
		return true
	return false

# Pulled straight along by the thrown line.
func drag(b: Dictionary, by: Vector2) -> void:
	if b.held:
		return
	var moved := Vector2.ZERO
	for axis in [Vector2(by.x, 0), Vector2(0, by.y)]:
		if _free(b, moved + axis):
			moved += axis
	if moved.length() > 0.0001:
		# A wrap round it goes along with it, so a wound cable never holds it fast.
		for k in _corners_on(b):
			game.cord.corners[k] += moved
		_shift(b, moved)
		towing = 0.15
		game.sfx.play("stone", -12.0, 0.5, 0.15, 90)

func _free_of_walls(b: Dictionary, r: Rect2) -> bool:
	if not Rect2(-level.HALF, level.HALF * 2.0).encloses(r):
		return false
	for i in level.walls.size():
		if i != b.i and level.walls[i] != level.GONE and level.walls[i].grow(-0.02).intersects(r):
			return false
	return true

func _free(b: Dictionary, by: Vector2) -> bool:
	var r: Rect2 = level.walls[b.i]
	r.position += by
	if not _free_of_walls(b, r):
		return false
	var p: Vector2 = game.player.pos2
	return p.distance_to(p.clamp(r.position, r.end)) > 0.42

func _shift(b: Dictionary, by: Vector2) -> void:
	b.p += by
	level.walls[b.i].position += by
	b.n.position += Vector3(by.x, 0, by.y)
