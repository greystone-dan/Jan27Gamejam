extends Node3D
# The test lab: the sandbox, one big hall with a zone for each thing worth trying.
#   hub          the winch, and switches for the whole lab
#   puzzle yard  north: one door per mechanic, and three ways over a drop
#   gun range    west: lanes with targets at marked distances
#   fight pit    east: press a console to send in any enemy
#   scrap yard   south: every kind of cover, loose things and hanging blocks to wreck
#   asset yard   far south: every piece of the concrete kit, and whatever is in lab/shelf/
# Walk up to a console and press E to use it. The room's plan is room() below, in the same
# shape as puzzle.gd's rooms.
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const C := preload("res://scripts/concrete.gd")
const FONT := preload("res://assets/fonts/chakra_petch_600.woff2")

# New pieces to look at go in here. See lab/shelf/README.md.
const SHELF := "res://lab/shelf/"
# The asset yard lays its pieces out in rows of this many, this far apart.
const ROW := 12
const CELL := Vector2(5.8, 6.0)
const ASSETS_FROM := 27.0

# Where each zone is: its name, where you arrive, and the socket you are plugged into there.
const ZONES := [
	["Hub", Vector2(0, 4.4), Vector2(0, 2.0)],
	["Puzzle yard", Vector2(-2, -4.6), Vector2(1, -5.2)],
	["Gun range", Vector2(-12.4, 7.5), Vector2(-10.6, 6.0)],
	["Fight pit", Vector2(8.0, 8.0), Vector2(8.0, 5.4)],
	["Scrap yard", Vector2(-3, 12.6), Vector2(-5.5, 12.0)],
	["Asset yard", Vector2(0, 26.0), Vector2(3, 25.4)]]

const LANES := [0.0, 5.0, 10.0, 15.0]
const FIRING_LINE := -14.0
# [lane, metres from the firing line, what]
const TARGETS := [[0, 5, "dummy"], [1, 10, "dummy"], [2, 15, "dummy"], [3, 20, "dummy"], [2, 7, "mover"], [0, 18, "mover"]]
# Where enemies are sent in.
const PIT := Rect2(17, 0, 17, 19)
const HOW_MANY := [1, 3, 6]

static var _room := {}

var game: Node
var stations: Array = []
var how_many := 0
var _targets: Array = []

# ---------------- the plan ----------------

# Everything there is to show in the asset yard: [name, maker]. The maker is called with a parent
# and a place and returns the node it put there.
static func shelf() -> Array:
	var out := []
	for kind: String in C.KINDS:
		out.append([kind.replace("_", " "), func(parent: Node, at: Vector3) -> Node3D: return C.piece(kind, parent, at)])
	var files := Array(ResourceLoader.list_directory(SHELF))
	files.sort()
	for file: String in files:
		var path := SHELF + file
		match file.get_extension():
			"gd":
				var script: GDScript = load(path)
				var kinds: Variant = script.get_script_constant_map().get("KINDS") if script else null
				if kinds == null:
					push_warning("lab shelf: %s has no KINDS" % file)
					continue
				for kind: String in kinds:
					out.append([kind.replace("_", " "), func(parent: Node, at: Vector3) -> Node3D: return script.call("piece", kind, parent, at, 0.0, {})])
			"glb", "gltf", "tscn", "scn":
				out.append([file.get_basename().replace("_", " "), func(parent: Node, at: Vector3) -> Node3D:
					var n: Node3D = load(path).instantiate()
					n.position = at
					parent.add_child(n)
					return n])
	return out

static func room() -> Dictionary:
	if not _room.is_empty():
		return _room
	var rows := ceili(shelf().size() / float(ROW))
	var south := ASSETS_FROM + rows * CELL.y + 2.0
	var bulkheads: Array = []
	# The puzzle yard's doors: a wall with an opening at each bay, and dividers behind it.
	var from := -36.0
	for x in [-30.0, -22.0, -14.0, -6.0, 2.0, 10.0, 18.0]:
		bulkheads.append(Rect2(from, -17.3, x - 1.5 - from, 0.6))
		from = x + 1.5
	bulkheads.append(Rect2(from, -17.3, 23.0 - from, 0.6))
	for x in [-26.0, -18.0, -10.0, -2.0, 6.0, 14.0]:
		bulkheads.append(Rect2(x - 0.3, -24.0, 0.6, 6.7))
	# The side of the drop, and the fight pit's wall with its two openings.
	bulkheads.append(Rect2(22.7, -24.0, 0.6, 12.0))
	for r: Array in [[-2.0, 5.0], [11.0, 5.0], [19.0, 4.0]]:
		bulkheads.append(Rect2(13.7, r[0], 0.6, r[1]))
	bulkheads.append(Rect2(14.3, -2.6, 16.0, 0.6))
	_room = {
		"name": "Sandbox", "goal": "", "toys": true, "cable": 95.0,
		"half": Vector2(38.0, maxf(25.0, south + 1.0)), "floors": [Rect2(-36, -24, 72, south + 24.0)],
		"base": Vector2(0, 2.0), "home": Vector2(0, 4.4), "snap": 0.9,
		"bulkheads": bulkheads,
		"sockets": ZONES.slice(1).map(func(z: Array) -> Vector2: return z[2]),
		# Puzzle yard.
		"gaps": [Rect2(23.3, -18.0, 13.7, 4.0)],
		"rings": [Vector2(25.0, -20.2), Vector2(25.0, -11.8)],
		"posts": [Vector2(-30, -5.5), Vector2(-25, -7.5)],
		"blocks": [Vector2(-33.5, -9.0), Vector2(-14.5, -6.0)], "plates": [Vector2(-10.0, -6.0)],
		"cleats": [Vector2(2, -11.0)],
		"gates": [{"r": Rect2(0.5, -17.3, 3, 0.6), "by": [0]}],
		"pulleys": [{"p": Vector2(10, -11.5), "kind": "gate", "r": Rect2(8.5, -17.3, 3, 0.6), "up": 1.5, "down": 6.0},
			{"p": Vector2(29.0, -11.8), "kind": "bridge", "r": Rect2(27.2, -18.0, 2.4, 4.0), "up": 1.8}],
		"items": [["button", Vector2(-30, -11), 1], ["door", Rect2(-31.5, -17.3, 3, 0.6), 1],
			["target", Vector2(-22, -11), 2], ["shutter", Rect2(-23.5, -17.3, 3, 0.6), 2],
			["crank", Vector2(-14, -11.5), 4], ["door", Rect2(-15.5, -17.3, 3, 0.6), 4],
			["coil", Vector2(-6, -11), 5], ["fence", Rect2(-7.5, -17.3, 3, 0.6), 5],
			["far", Vector2(18, -11), 6, 22.0], ["door", Rect2(16.5, -17.3, 3, 0.6), 6],
			["lever", Vector2(31.0, -8.0), 3], ["ferry", Vector2(33.5, -12.5), 3, Vector2(0, -7.0)],
			["reel", Vector2(-30, -21), 5.0], ["reel", Vector2(2, -21), 5.0], ["reel", Vector2(30, -21.5), 10.0]],
		"loads": [Vector2(6.5, 18.0), Vector2(23.0, 9.0)],
		"mends": [Vector2(-22, -21), Vector2(-6, -21), Vector2(10, -21), Vector2(18, -21), Vector2(5, 5)],
		"loose": [["crate", Vector2(-14, -21)], ["crate", Vector2(-13, -20.4)], ["drum", Vector2(-5.5, 16)], ["drum", Vector2(-4.7, 16.4)], ["drum", Vector2(-5.2, 17.2)],
			["crate", Vector2(-2, 16)], ["crate", Vector2(-1.3, 16.5)], ["crate", Vector2(-2.4, 17)], ["lump", Vector2(1.5, 16.5)], ["lump", Vector2(2.4, 17)],
			["block", Vector2(-2, 20)], ["block", Vector2(-1.4, 20.1)], ["block", Vector2(-0.8, 20)], ["case", Vector2(1, 20)], ["pipe", Vector2(3, 20)], ["bottle", Vector2(4.5, 20)], ["bottle", Vector2(5.2, 20.3)]],
		# Cover: dividers and rests on the range, shelter in the pit, and one of each to break in the scrap yard.
		"covers": _covers(),
		"foes": [],
		"mood": _mood(south)}
	return _room

static func _covers() -> Array:
	var out := []
	for y: float in LANES:
		out.append(["concrete", Vector2(FIRING_LINE - 0.8, y), Vector2(0.7, 2.2)])
	for y in [2.5, 7.5, 12.5]:
		out.append(["metal", Vector2(-22.0, y), Vector2(6.0, 0.3)])
	out.append_array([["concrete", Vector2(20, 3), Vector2(3.0, 0.7)], ["wood", Vector2(27, 2), Vector2(2.72, 0.5)], ["metal", Vector2(31, 7), Vector2(0.7, 3.0)],
		["pillar", Vector2(23, 13), Vector2(0.9, 0.9)], ["pillar", Vector2(29, 12), Vector2(0.9, 0.9)], ["concrete", Vector2(19, 11), Vector2(0.7, 3.0)],
		["glass", Vector2(26, 7), Vector2(3.0, 0.14)], ["concrete", Vector2(30, 17), Vector2(2.5, 0.7)], ["wood", Vector2(20, 17), Vector2(0.5, 2.72)]])
	var x := -8.0
	for kind in ["concrete", "wood", "glass", "metal"]:
		out.append([kind, Vector2(x, 14.0), Vector2(3.0, 0.14 if kind == "glass" else (0.5 if kind == "wood" else 0.7))])
		x += 4.2
	out.append_array([["pillar", Vector2(8.6, 14), Vector2(0.9, 0.9)], ["pillar", Vector2(-9, 19), Vector2(0.9, 0.9)]])
	return out

static func _mood(south: float) -> Dictionary:
	var amber := Color(1.0, 0.62, 0.28)
	var cold := Color(0.55, 0.75, 0.95)
	var white := Color(0.9, 0.93, 1.0)
	var lane := Color(0.42, 0.33, 0.07)
	var paint: Array = []
	for y: float in LANES:
		paint.append([Rect2(-35, y - 2.4, 21, 0.14), lane])
	paint.append([Rect2(FIRING_LINE, -2.4, 0.2, 20.0), Color(0.34, 0.07, 0.04)])
	paint.append([Rect2(PIT.position.x, PIT.end.y + 1.4, PIT.size.x, 0.16), Color(0.34, 0.07, 0.04)])
	paint.append([Rect2(-10, 11.2, 20, 0.16), lane])
	paint.append([Rect2(-34, ASSETS_FROM - 2.6, 68, 0.2), lane])
	var spots: Array = [
		[amber, 12.0, Vector3(0, 11, 12), Vector3(0, 0, 3), 30.0],
		[white, 14.0, Vector3(-16, 12, 16), Vector3(-26, 0, 6), 34.0],
		[cold, 13.0, Vector3(16, 12, 20), Vector3(25, 0, 8), 34.0],
		[white, 11.0, Vector3(-22, 12, -1), Vector3(-22, 0, -12), 34.0],
		[white, 11.0, Vector3(6, 12, -1), Vector3(4, 0, -12), 34.0],
		[cold, 10.0, Vector3(30, 11, -4), Vector3(29, 0, -16), 30.0],
		[amber, 11.0, Vector3(0, 11, 24), Vector3(0, 0, 17), 32.0]]
	var at := ASSETS_FROM + 3.0
	while at < south:
		for x in [-24.0, 0.0, 24.0]:
			spots.append([white, 15.0, Vector3(x, 13, at + 7.0), Vector3(x, 0, at), 50.0])
		at += CELL.y * 2.0
	return {"pit": Color(1.0, 0.3, 0.06), "spots": spots, "paint": paint,
		"signs": [["PUZZLE YARD", Vector2(0, -2.6), Vector2(0, -1)], ["GUN RANGE", Vector2(-7.5, 6.6), Vector2(-1, 0)],
			["FIGHT PIT", Vector2(6.6, 10.0), Vector2(1, 0)], ["SCRAP YARD", Vector2(0, 9.4), Vector2(0, 1)],
			["ASSET YARD", Vector2(0, 23.4), Vector2(0, 1)]]}

# ---------------- what is built on top of the plan ----------------

func build(game_: Node) -> void:
	game = game_
	_hub()
	_range()
	_pit()
	_yards()
	_labels()
	_gallery()

func _hub() -> void:
	_station(Vector2(-6.5, 1.0), "GOD MODE", func() -> void: _flip("god", "GOD MODE"))
	_station(Vector2(-4.0, 0.2), "ENDLESS AMMO", func() -> void: _flip("endless_ammo", "ENDLESS AMMO"))
	_station(Vector2(4.0, 0.2), "SLOW MOTION", func() -> void: _flip("slow", "SLOW MOTION"))
	_station(Vector2(6.5, 1.0), "FREEZE ENEMIES", func() -> void: _flip("still", "ENEMIES FROZEN"))
	_station(Vector2(-6.5, 5.0), "RESET THE LAB", func() -> void: game.lab_reset())

func _range() -> void:
	for i in [5, 10, 15, 20]:
		_paint_text("%d m" % i, Vector2(FIRING_LINE - i, 17.8), 1.0)
	_station(Vector2(-12.0, -0.8), "RESET TARGETS", func() -> void:
		targets()
		game.hud.say("TARGETS UP", 1.0))
	_station(Vector2(-12.0, 2.4), "ROBOT TARGETS", func() -> void:
		for y: float in LANES:
			game.spawn_at("gunner" if int(y) % 10 == 0 else "scrapper", Vector2(-31, y)))
	_station(Vector2(-12.0, 12.4), "ENDLESS AMMO", func() -> void: _flip("endless_ammo", "ENDLESS AMMO"))
	targets()

# Stands up any range target that has gone missing.
func targets() -> void:
	_targets = _targets.filter(func(e: Variant) -> bool: return is_instance_valid(e) and not e.dead)
	for i in TARGETS.size():
		var t: Array = TARGETS[i]
		var at := Vector2(FIRING_LINE - float(t[1]), LANES[t[0]] + (1.0 if t[2] == "mover" else -0.4))
		if not _targets.any(func(e: Node) -> bool: return e.start == at):
			_targets.append(game._spawn(t[2], at))

func _pit() -> void:
	var list := [["SCRAPPER", "scrapper"], ["GUNNER", "gunner"], ["DRONE", "drone"], ["LOADER", "loader"], ["ARM", "assembler"], ["THE FOREMAN", "boss"]]
	if game.Enemy.Person.here():
		for row in game.PEOPLE:
			list.append([str(row[1]).to_upper(), row[0]])
	var y := -1.0
	for row: Array in list:
		_station(Vector2(11.6, y), row[0], func() -> void: send(row[1]))
		y += 2.3
	var count := _station(Vector2(16.5, 21.5), "SEND 1 AT A TIME", func() -> void: pass)
	count.run = func() -> void:
		how_many = (how_many + 1) % HOW_MANY.size()
		var word := "SEND %d AT A TIME" % HOW_MANY[how_many]
		count.label = word
		count.tag.text = word
		game.hud.say(word, 1.0)
	_station(Vector2(21.0, 21.5), "WAVES", func() -> void:
		# A wave only comes once the last is gone, so the pit is emptied first.
		if not game.waves_on:
			_empty_pit()
		game.set_waves(not game.waves_on)
		game.hud.say("WAVES ON" if game.waves_on else "WAVES OFF", 1.2))
	_station(Vector2(25.5, 21.5), "CLEAR ENEMIES", func() -> void:
		game.set_waves(false)
		_empty_pit())

# Everything that fights. Targets and barrels stay.
func _empty_pit() -> void:
	game.clear_all()
	targets()

# A clear place in the pit, away from the robot.
func pit_spot(gap := 1.0) -> Vector2:
	var at := PIT.get_center()
	for i in 60:
		var p := PIT.position + Vector2(randf() * PIT.size.x, randf() * PIT.size.y)
		if p.distance_to(game.player.pos2) > 5.0 and game._clear(p, gap):
			return p
	return at

func send(type: String) -> void:
	for i in (1 if type == "boss" else HOW_MANY[how_many]):
		game.spawn_at(type, pit_spot(1.8 if type == "boss" else 1.0))

func _yards() -> void:
	_station(Vector2(-10.0, 16.0), "MEND COVER", func() -> void:
		game.level.mend()
		game.hud.say("COVER MENDED", 1.0))
	_station(Vector2(10.0, 16.0), "BARRELS", func() -> void:
		for x in [-1.0, 0.0, 1.0, 2.0]:
			game.spawn_at("barrel", Vector2(x * 1.6 + 3.0, 22.0)))
	for x in [-1.0, 1.0]:
		game._spawn("barrel", Vector2(x * 7.0, 21.0))

# The names over each bay and zone, in the air where they can be read from the south.
func _labels() -> void:
	var puzzles := [["BUTTON + BATTERY", -30], ["SHOOT IT", -22], ["CRANK", -14], ["LIVE CONTACT", -6], ["CLEAT CIRCUIT", 2], ["PULLEY GATE", 10], ["CABLE LENGTH", 18]]
	for p: Array in puzzles:
		_say(p[0], Vector3(p[1], 3.6, -17.0), Color(0.6, 0.9, 1.0), 72)
	_say("3 WAYS OVER: RINGS, BRIDGE, FERRY", Vector3(29.5, 3.6, -20.0), Color(0.6, 0.9, 1.0), 72)
	_say("POSTS", Vector3(-27.5, 2.6, -6.5), Color(0.6, 0.9, 1.0), 64)
	_say("BATTERY + PLATE", Vector3(-12.0, 2.6, -6.0), Color(0.6, 0.9, 1.0), 64)
	# Zone names stand at the far side of each zone, clear of where you work.
	for z: Array in [["PUZZLE YARD", Vector3(2, 4.6, -16.0)], ["GUN RANGE", Vector3(-24, 3.4, -3.0)], ["FIGHT PIT", Vector3(23, 3.4, -2.8)],
			["SCRAP YARD", Vector3(-9, 2.4, 11.5)], ["ASSET YARD", Vector3(0, 2.6, ASSETS_FROM - 2.8)]]:
		_say(z[0], z[1], Color(1.0, 0.75, 0.3), 80)

# The pieces on show, each [node, place]. Only those near the player are drawn and kept moving: together
# they are far more than any level would hold.
var _shown: Array = []
var _next_look := 0
var _plain_lamps := false

func _process(_delta: float) -> void:
	_next_look -= 1
	if _next_look > 0:
		return
	_next_look = 10
	# The yard's lamps are there to see by. Shadows from all of them would double the work.
	if not _plain_lamps:
		_plain_lamps = true
		for l: Dictionary in game.level.room.lamps:
			if l.l is SpotLight3D and l.l.position.z > ASSETS_FROM:
				l.l.shadow_enabled = false
				l.l.set_meta("shadow", false)
	for s: Array in _shown:
		if is_instance_valid(s[0]):
			var near: bool = s[1].distance_to(game.player.pos2) < 20.0
			if s[0].visible != near:
				s[0].visible = near
				s[0].process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED

# Every piece there is, in rows, each with its name in front of it.
func _gallery() -> void:
	var list := shelf()
	for i in list.size():
		var at := Vector2((i % ROW - (ROW - 1) / 2.0) * CELL.x, ASSETS_FROM + (i / ROW + 0.5) * CELL.y)
		var n: Node3D = list[i][1].call(self, Vector3(at.x, 0, at.y))
		if n == null:
			continue
		# The concrete pieces come first on the shelf, and they break: the level puts up its own.
		var piece: String = String(list[i][0]).replace(" ", "_")
		if i < C.KINDS.size() and game.level.Stone.takes(piece) and n.has_meta("size"):
			n.queue_free()
			n = game.level.add_stone(piece, at, 0.0, {}, Rect2(at - CELL * 0.45, CELL * 0.9))
		else:
			_make_solid(n, at, list[i][0])
		_shown.append([n, at])
		_say(list[i][0].to_upper(), Vector3(at.x, 0.25, at.y + CELL.y * 0.46), Color(0.85, 0.9, 0.95), 40)

# Things you can walk into are solid; floors and overhead beams are not.
func _make_solid(n: Node3D, at: Vector2, name_: String) -> void:
	if name_ in ["slab", "slab cracked", "beam"]:
		return
	var rects: Array = []
	if n.has_meta("size"):
		rects = C.rects(n)
	else:
		var box := _bounds(n)
		if box.size.y > 0.25:
			rects = [Rect2(box.position.x, box.position.z, box.size.x, box.size.z)]
	for r: Rect2 in rects:
		# Never so big that it walls off its neighbours.
		var cut := r.intersection(Rect2(at - CELL * 0.45, CELL * 0.9))
		if cut.has_area():
			game.level.walls.append(cut)
			game.level.low.append(name_ in ["barrier", "block", "steps", "ramp", "rubble", "pipe", "conveyor", "plinth", "wall broken"])
			game.level.owners.append(null)

# The box round every mesh under n, in the world.
func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var started := false
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var b := m.global_transform * m.get_aabb()
		out = out.merge(b) if started else b
		started = true
	return out

# ---------------- consoles ----------------

# A post with a lit head and its name over it. Walk up and press E.
func _station(at: Vector2, label: String, run: Callable) -> Dictionary:
	var steel := S.worn("post", Color(0.3, 0.3, 0.3), 0.7, 0.45, {"rust": 0.6, "scale": 2.0})
	var n := Node3D.new()
	n.position = Vector3(at.x, 0, at.y)
	add_child(n)
	B.box(n, Vector3(0.42, 0.9, 0.34), steel, Vector3(0, 0.45, 0))
	B.box(n, Vector3(0.56, 0.1, 0.46), steel, Vector3(0, 0.93, 0))
	var glow := B.mat(Color(0.02, 0.1, 0.12), 0.0, 0.5, Color(0.2, 0.9, 1.0), 2.4)
	B.box(n, Vector3(0.38, 0.05, 0.28), glow, Vector3(0, 1.0, 0))
	game.level.walls.append(Rect2(at - Vector2(0.25, 0.2), Vector2(0.5, 0.4)))
	game.level.low.append(true)
	game.level.owners.append(null)
	var tag := _say(label, Vector3(at.x, 1.55, at.y), Color(0.75, 0.97, 1.0), 44)
	var s := {"p": at, "label": label, "run": run, "tag": tag}
	stations.append(s)
	return s

# The console within reach, in the shape puzzle.gd uses for things worked by hand.
func beside(p: Vector2) -> Dictionary:
	var best := {}
	var far := 1.5
	for s: Dictionary in stations:
		if s.p.distance_to(p) < far:
			far = s.p.distance_to(p)
			best = {"p": s.p, "use": "station", "o": s, "label": s.label}
	return best

func _flip(what: String, word: String) -> void:
	game.set(what, not game.get(what))
	game.hud.say("%s %s" % [word, "ON" if game.get(what) else "OFF"], 1.2)

func _say(text: String, at: Vector3, colour: Color, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = FONT
	l.position = at
	l.modulate = colour
	l.font_size = size
	l.pixel_size = 0.005
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 12
	add_child(l)
	return l

# Stencilled flat on the floor.
func _paint_text(text: String, at: Vector2, size: float) -> void:
	var l := _say(text, Vector3(at.x, 0.03, at.y), Color(0.86, 0.72, 0.38, 0.9), int(160 * size))
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.rotation_degrees.x = -90.0
	l.outline_size = 0
	l.shaded = true
