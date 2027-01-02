extends Node
# A fight, when he asks for one (G): they drop into his side of the room in waves, each with more in it
# than the last. Lying down with nothing left ends it. Blows he lands one after another, parries and
# quick finishes all score.
const LIST := [["run", "run"], ["run", "run", "gun"], ["brute"], ["run", "run", "run", "gun"], ["brute", "run", "run"], ["gun", "gun", "run", "run"], ["brute", "gun", "run", "run", "run"], ["brute", "brute", "gun"]]
const WORTH := {"run": 100, "gun": 120, "brute": 350}
const REST := 2.6                # seconds between waves

var room: Node3D
var on := false
var wave := 0
var left := 0
var score := 0
var best := 0
var said := ""                   # across the screen
var under := ""
var said_t := 0.0
var _wait := 0.0
var _due: Array = []             # [who, seconds]

func _ready() -> void:
	var f := ConfigFile.new()
	if room.bot == null and f.load("user://best.cfg") == OK:
		best = f.get_value("waves", "best", 0)

func go() -> void:
	if on:
		_end()
		_say("Called off", "G starts again", 1.5)
		return
	on = true
	wave = 0
	score = 0
	left = 0
	_due.clear()
	room.hull = room.HULL
	# The ones that stand about the room wait until it is over.
	for c in room.crates:
		if c.has("rig"):
			_off(c)
	_wait = 1.0
	_say("Get ready", "", 1.0)

func _off(c: Dictionary) -> void:
	if room.things.alive(c):
		room.things._let_go(room.crates.find(c))
	room.things.park(c)

func reset() -> void:
	on = false
	_due.clear()
	said_t = 0.0

func _say(what: String, more: String, long: float) -> void:
	said = what
	under = more
	said_t = long

func step(delta: float) -> void:
	said_t -= delta
	if not on:
		return
	for d in _due:
		d[1] -= delta
		if d[1] <= 0.0:
			_drop(d[0])
	_due = _due.filter(func(d: Array) -> bool: return d[1] > 0.0)
	if left > 0:
		return
	_wait -= delta
	if _wait <= 0.0:
		_next()

func _next() -> void:
	wave += 1
	var who: Array = LIST[mini(wave, LIST.size()) - 1].duplicate()
	# Past the end of the list, the last ones again with one more each time, as far as there are bodies.
	for k in maxi(0, wave - LIST.size()):
		who.append(["run", "gun", "run"][k % 3])
	for w in ["run", "gun", "brute"]:
		while who.count(w) > _bodies(w):
			who.erase(w)
	left = who.size()
	for k in who.size():
		_due.append([who[k], 0.4 + 0.45 * k])
	_say("Wave %d" % wave, "", 1.4)
	room.snd.once("ring", 0.0, 0.5)
	room.snd.once("boom", -8.0, 0.8)

func _kind(c: Dictionary) -> String:
	return "brute" if c.has("brute") else "gun" if c.has("gun") else "run"

func _bodies(w: String) -> int:
	return room.crates.filter(func(c: Dictionary) -> bool: return c.has("rig") and _kind(c) == w).size()

func _drop(w: String) -> void:
	for c in room.crates:
		if c.has("rig") and _kind(c) == w and not room.things.alive(c):
			room.things.call_in(c, _spot())
			return
	left -= 1

# Somewhere on his side, off to the side of him or ahead, clear of posts, boxes and the others.
func _spot() -> Vector2:
	var here: Vector2 = room.pos()
	var west: bool = here.x < room.PIT.get_center().x
	var best_ := Vector2(-4, 2) if west else Vector2(8, 2)
	var worth := -INF
	for k in 24:
		var p := Vector2(randf_range(-10.8, 1.2) if west else randf_range(6.0, 11.2), randf_range(-7.0, 7.0))
		var d := p.distance_to(here)
		var good := -absf(d - 5.0) - 0.8 * absf((room.aim_dir as Vector2).angle_to(p - here)) + randf()
		for b in room.boxes:
			if (b.rect as Rect2).grow(0.7).has_point(p):
				good -= 50.0
		for q in room.posts:
			if q.p.distance_to(p) < 0.9:
				good -= 50.0
		for c in room.crates:
			if room.things.alive(c) and Vector2(c.node.position.x, c.node.position.z).distance_to(p) < 1.1:
				good -= 20.0
		if d < 2.5:
			good -= 30.0
		if good > worth:
			worth = good
			best_ = p
	return best_

func lost_one(c: Dictionary) -> void:
	if not on or not c.has("rig"):
		return
	left -= 1
	var much := int(WORTH[_kind(c)] * room.chained())
	score += much
	room.things.say_at(c.node.position + Vector3.UP * 2.3, "+%d" % much)
	if left <= 0 and _due.is_empty():
		_wait = REST
		room.hull = minf(room.HULL, room.hull + 35.0)
		score += 50 * wave
		_say("Wave %d down" % wave, "%d points" % score, 2.0)
		room.stop(0.2)

# He lies on the floor with nothing left.
func beaten() -> void:
	if not on:
		return
	var record := score > best
	_end()
	_say("Down in wave %d" % wave, "%d points%s.  G: again" % [score, ", your best" if record else ", best %d" % best], 7.0)

func _end() -> void:
	on = false
	_due.clear()
	if score > best:
		best = score
		if room.bot == null:
			var f := ConfigFile.new()
			f.set_value("waves", "best", best)
			f.save("user://best.cfg")
	for c in room.crates:
		if c.has("rig"):
			if c.has("pool"):
				_off(c)
			elif not room.things.alive(c):
				c["dead"] = 5.0
