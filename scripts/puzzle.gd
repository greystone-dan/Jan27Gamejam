extends Node3D
# Things that work with the cable, and the rooms built out of them.
#  post:   goes live while the cable is bent round it
#  block:  a heavy battery you drag by looping the cable round it and reeling in
#  plate:  goes live when a block sits on it, and holds it there
#  socket: plug in here to start the cable afresh; a dead robot is hauled to the last one used
#  ring:   a hook point on a pole; throw the line at it and winch yourself over
#  pad:    takes you to the next room once everything in this one is live
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const T := preload("res://scripts/tune.gd")
const ORDER := ["arena", "posts", "battery", "sockets", "gap"]
const LIVE := Color(0.25, 1.0, 0.75)
const DEAD := Color(1.0, 0.16, 0.05)
const WARM := Color(1.0, 0.6, 0.2)

const ROOMS := {
	"arena": {
		"name": "Sandbox", "goal": "",
		"sockets": [Vector2(13.5, 2.5), Vector2(-14.5, 5.0)], "blocks": [Vector2(9.0, 10.5)], "light": true, "rings": [Vector2(16.5, -3.0), Vector2(-4.0, 12.0)],
		"pad": Vector2(4.6, -11.2)},
	"posts": {
		"name": "1. Posts", "goal": "Bend the cable round every post, then reach the lift", "cable": 57.0,
		"posts": [Vector2(-10, 3), Vector2(2, 7), Vector2(10, -4)], "pad": Vector2(15.5, 1),
		"covers": [["concrete", Vector2(-4, -3), Vector2(3.0, 0.7)], ["wood", Vector2(-3.5, 10), Vector2(2.72, 0.5)], ["metal", Vector2(5.5, 0.5), Vector2(0.7, 3.0)], ["concrete", Vector2(-13.5, -2.5), Vector2(2.5, 0.7)]],
		"foes": [["stump", Vector2(-13, 8)], ["stump", Vector2(8, 10)], ["gunner", Vector2(13, 7)]]},
	"battery": {
		"name": "2. Battery", "goal": "Loop the cable round the battery and reel in (X) to drag it onto the plate", "cable": 46.0,
		"blocks": [Vector2(5, 2)], "plates": [Vector2(5, -6.0)], "pad": Vector2(-13, 8.5),
		"covers": [["concrete", Vector2(-5, 1), Vector2(0.7, 3.0)], ["metal", Vector2(-3, 8), Vector2(3.0, 0.7)], ["wood", Vector2(14, 0), Vector2(0.5, 2.72)]],
		"foes": [["stump", Vector2(-12, 6)], ["gunner", Vector2(-9, 11)]]},
	"sockets": {
		"name": "3. Sockets", "goal": "The cable is short here. Plug in (F) along the way to reach the lift", "cable": 19.0,
		"sockets": [Vector2(4, -5), Vector2(-6, 1.5), Vector2(1.5, 9.5)], "pad": Vector2(15, 10),
		"bulkheads": [Rect2(-19, -2.3, 25, 0.6), Rect2(-8, 4.7, 27, 0.6)],
		"covers": [["concrete", Vector2(11.5, 0.5), Vector2(0.7, 3.0)], ["metal", Vector2(0, 2.8), Vector2(3.0, 0.7)], ["wood", Vector2(-12, 8.5), Vector2(0.5, 2.72)], ["concrete", Vector2(7.5, 10), Vector2(0.7, 2.5)]],
		"foes": [["stump", Vector2(14, 2.5)], ["stump", Vector2(-13, 2)], ["stump", Vector2(-14, 11)], ["gunner", Vector2(10, 11.5)]]},
	"gap": {
		"name": "4. The gap", "goal": "Hold middle mouse or Alt, flick at a hook ring and let go. Then hold X to winch across", "cable": 50.0,
		"gaps": [Rect2(-20, -4, 40, 4), Rect2(-20, 4, 40, 4)], "posts": [Vector2(-10, 2)],
		"rings": [Vector2(0, 1.2), Vector2(-3, 9.2)], "pad": Vector2(13, 11),
		"covers": [["concrete", Vector2(5, 2), Vector2(0.7, 2.5)], ["metal", Vector2(4.5, 10.5), Vector2(0.7, 3.0)]],
		"foes": [["drone", Vector2(8, 2)], ["gunner", Vector2(12, 9)], ["drone", Vector2(-12, 11)]]}}

var game: Node
var level: Node3D
var which := "arena"
var info: Dictionary
var posts: Array = []
var blocks: Array = []
var plates: Array = []
var sockets: Array = []
var rings: Array = []
var pad := {}
var near_socket := {}
var towing := 0.0
var was_done := false

func build(name: String, of: Node3D, game_: Node) -> void:
	which = name
	level = of
	game = game_
	info = ROOMS[name]
	var steel := S.worn("post", Color(0.3, 0.3, 0.3), 0.7, 0.45, {"rust": 0.6, "scale": 2.0})
	var black := S.worn("post_dark", Color(0.08, 0.08, 0.08), 0.4, 0.5, {"scale": 2.0})
	var tape := S.worn("post_tape", Color(0.6, 0.36, 0.05), 0.0, 0.75, {"grime": 0.8, "scuffs": 1.0, "scale": 2.5})
	# The winch at the base is the first socket.
	sockets.append({"p": level.room.BASE, "home": game.HOME, "base": true})
	for r: Rect2 in info.get("bulkheads", []):
		_solid(r)
		var c := r.get_center()
		B.box(self, Vector3(r.size.x, 2.2, r.size.y * 0.7), S.worn("bulkhead", Color(0.24, 0.25, 0.26), 0.6, 0.5, {"rust": 0.6, "scale": 1.2}), Vector3(c.x, 1.1, c.y))
		B.box(self, Vector3(r.size.x, 0.22, r.size.y), steel, Vector3(c.x, 2.25, c.y))
		B.box(self, Vector3(r.size.x, 0.3, r.size.y), black, Vector3(c.x, 0.15, c.y))
		for i in int(r.size.x / 2.5):
			B.box(self, Vector3(0.2, 2.2, r.size.y), steel, Vector3(r.position.x + 1.2 + i * 2.5, 1.1, c.y))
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
	if info.has("pad"):
		var n := _spot(info.pad)
		B.tube(n, 1.25, 1.35, 0.1, black, Vector3(0, 0.05, 0), Vector3.ZERO, 8)
		B.tube(n, 1.05, 1.05, 0.12, steel, Vector3(0, 0.06, 0), Vector3.ZERO, 8)
		pad = _lit({"n": n, "p": info.pad, "live": false, "k": 0.0}, n, Vector3(0, 0.1, 0), 0.34)
	_recolour()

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
	for d in posts + plates:
		_colour(d, LIVE if d.live else DEAD)
	if pad.size():
		_colour(pad, LIVE if pad.live else DEAD, 1.6 if pad.live else 0.6)
	for s in sockets:
		if not s.has("base"):
			_colour(s, LIVE if game.cord and game.cord.socket == s.p else WARM)

func cable() -> float:
	return float(info.get("cable", 0.0))

func live() -> int:
	return (posts + plates).filter(func(d: Dictionary) -> bool: return d.live).size()

func total() -> int:
	return posts.size() + plates.size()

func step(delta: float) -> void:
	var p: Vector2 = game.player.pos2
	var before := live()
	towing = maxf(0.0, towing - delta)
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
	var now := live()
	if now > before:
		game.sfx.play("spawn", -5.0, 1.5)
		game.hud.say("%d OF %d LIVE" % [now, total()], 1.2)
	elif now < before:
		game.sfx.play("click", -2.0, 0.5)
	if pad.size():
		var done := now == total()
		if done != was_done and total() > 0:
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
	near_socket = {}
	for s in sockets:
		var reach := 1.9 if s.has("base") else 1.5
		if s.p.distance_to(p) < reach and s.p != game.cord.socket:
			near_socket = s

func plug() -> void:
	if near_socket.is_empty() or not game.cord_on:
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
	var moved := Vector2.ZERO
	for axis in [Vector2(by.x, 0), Vector2(0, by.y)]:
		if _free(b, moved + axis):
			moved += axis
	if moved.length() > 0.0001 and _corners_on(b).is_empty():
		_shift(b, moved)
		towing = 0.15
		game.sfx.play("stone", -12.0, 0.5, 0.15, 90)

func _free(b: Dictionary, by: Vector2) -> bool:
	var r: Rect2 = level.walls[b.i]
	r.position += by
	if not Rect2(-level.HALF, level.HALF * 2.0).encloses(r):
		return false
	for i in level.walls.size():
		if i != b.i and level.walls[i] != level.GONE and level.walls[i].grow(-0.02).intersects(r):
			return false
	var p: Vector2 = game.player.pos2
	return p.distance_to(p.clamp(r.position, r.end)) > 0.42

func _shift(b: Dictionary, by: Vector2) -> void:
	b.p += by
	level.walls[b.i].position += by
	b.n.position += Vector3(by.x, 0, by.y)
