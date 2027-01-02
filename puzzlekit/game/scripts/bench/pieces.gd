extends RefCounted
# Every piece the sandbox offers, how big it is, and how a list of placed pieces becomes a room.
# A layout is {"cable": metres, "items": [{"t": kind, "x": .., "y": .., "c": colour 1-10, "r": 0 or 1}]}.

const COLOURS := [Color(1.0, 0.62, 0.1), Color(0.15, 0.85, 1.0), Color(1.0, 0.25, 0.75), Color(0.35, 1.0, 0.3), Color(0.35, 0.45, 1.0), Color(0.95, 0.95, 0.95),
	Color(1.0, 0.25, 0.15), Color(0.75, 0.9, 0.2), Color(0.65, 0.4, 1.0), Color(0.1, 0.8, 0.6)]
const GROUPS := ["Switches", "Moves when switched on", "Cable", "Room"]

# kind: [group, name, footprint, colour matters, what it does]
const KINDS := {
	"post": [0, "Post", Vector2(0.8, 0.8), true, "On while the cable is bent round it."],
	"cleat": [0, "Cleat", Vector2(1.5, 1.5), true, "Take the cable round the back of it, or press E beside it. Stays on."],
	"button": [0, "Floor button", Vector2(1.6, 1.6), true, "On while you or a robot is on it. A battery drops in and stays."],
	"lever": [0, "Pull lever", Vector2(1.8, 0.8), true, "Throw the loop on it (E), hold E to pull. Flips on or off."],
	"crank": [0, "Spring crank", Vector2(1.8, 0.8), true, "Wind it fully with the loop. Stays on 8 seconds while it unwinds."],
	"target": [0, "Shot target", Vector2(0.8, 0.8), true, "Shoot it to flip it on or off."],
	"wire": [0, "Trip wire", Vector2(3.0, 0.6), true, "On while your cable lies across it."],
	"coil": [0, "Live contact", Vector2(1.2, 1.2), true, "Lay the cable on it. On while it lies there."],
	"far": [0, "Long-cable meter", Vector2(1.2, 1.2), true, "On while at least 28 m of cable is out. Wind round things to use it up."],
	"near": [0, "Short-cable meter", Vector2(1.2, 1.2), true, "On while no more than 12 m of cable is out. Take the short way."],
	"door": [1, "Door", Vector2(3.0, 0.6), true, "Open while its colour is on. The cable can wedge it open."],
	"latch": [1, "Shortcut door", Vector2(3.0, 0.6), true, "Once opened it stays open."],
	"shutter": [1, "Reverse door", Vector2(3.0, 0.6), true, "Open until its colour comes on, then shuts."],
	"bridge": [1, "Bridge", Vector2(3.0, 4.6), true, "Slides out over a pit while on."],
	"ferry": [1, "Ferry platform", Vector2(3.0, 3.0), true, "Carries you 5 m back and forth while on. R turns it."],
	"fence": [1, "Shock fence", Vector2(3.0, 0.4), true, "Hauls you home if you walk in. Off while its colour is on."],
	"exit": [1, "Exit lift", Vector2(2.4, 2.4), true, "Stand on it to solve the puzzle. Needs its colour on."],
	"socket": [2, "Socket", Vector2(1.4, 1.4), false, "Press E to plug in: your cable starts afresh from here."],
	"reel": [2, "Cable reel", Vector2(1.0, 1.0), false, "Walk over it for 8 m more cable."],
	"ring": [2, "Hook ring", Vector2(0.8, 0.8), false, "Loop it and hold E to winch across to it."],
	"battery": [2, "Battery", Vector2(1.5, 1.5), false, "Heavy. Loop the cable round it and hold Q to drag it."],
	"load": [2, "Hanging block", Vector2(1.8, 1.8), false, "Loop it, wait for robots to walk under, hold E to drop it on them."],
	"wall": [3, "Wall", Vector2(3.0, 0.6), false, "Tall. The cable snags on it and throws stop at it."],
	"rail": [3, "Low wall", Vector2(3.0, 0.7), false, "Waist high: throw over it, or jump it."],
	"pit": [3, "Pit", Vector2(4.0, 4.0), false, "A drop. Fall in and the cable hauls you home."],
	"scrapper": [3, "Scrapper", Vector2(1.2, 1.2), false, "A robot that comes at you."],
	"gunner": [3, "Gunner", Vector2(1.2, 1.2), false, "A robot that shoots."],
}
const TURNS := ["door", "latch", "shutter", "wall", "rail", "wire", "fence", "bridge", "ferry"]
const BASE_KEEP := Rect2(-4.5, -14.0, 5.0, 3.5) # the winch and where you start

static func size_of(d: Dictionary) -> Vector2:
	var s: Vector2 = KINDS[d.t][2]
	return Vector2(s.y, s.x) if int(d.get("r", 0)) % 2 == 1 and d.t != "ferry" else s

static func rect(d: Dictionary) -> Rect2:
	var s := size_of(d)
	return Rect2(Vector2(d.x, d.y) - s / 2.0, s)

static func snap(kind: String, at: Vector2) -> Vector2:
	if kind == "pit":
		return Vector2(floorf(at.x / 4.0) * 4.0 + 2.0, floorf(at.y / 4.0) * 4.0 + 2.0).clamp(Vector2(-18, -14), Vector2(18, 14))
	return at.snapped(Vector2(0.5, 0.5)).clamp(Vector2(-18, -13), Vector2(18, 13))

# Neighbouring pit squares become one drop, so no edges are drawn across the middle of it.
static func _pits(items: Array) -> Array:
	var rows := {}
	for d in items:
		if d.t == "pit":
			if not rows.has(d.y):
				rows[d.y] = []
			rows[d.y].append(float(d.x))
	var out: Array = []
	var ys := rows.keys()
	ys.sort()
	for y in ys:
		var xs: Array = rows[y]
		xs.sort()
		var from: float = xs[0]
		for i in xs.size():
			if i == xs.size() - 1 or xs[i + 1] - xs[i] > 4.1:
				var r := Rect2(from - 2.0, float(y) - 2.0, xs[i] - from + 4.0, 4.0)
				var joined := false
				for k in out.size():
					var o: Rect2 = out[k]
					if absf(o.position.x - r.position.x) < 0.1 and absf(o.size.x - r.size.x) < 0.1 and absf(o.end.y - r.position.y) < 0.1:
						out[k] = o.merge(r)
						joined = true
						break
				if not joined:
					out.append(r)
				if i < xs.size() - 1:
					from = xs[i + 1]
	return out

static func to_room(layout: Dictionary) -> Dictionary:
	var room := {"name": "Puzzle sandbox", "goal": str(layout.get("goal", "")), "cable": float(layout.get("cable", 40.0)),
		"light": true, "gaps": _pits(layout.items), "posts": [], "cleats": [], "blocks": [], "sockets": [], "rings": [],
		"pulleys": [], "bulkheads": [], "covers": [], "foes": [], "loads": [], "items": layout.items}
	for d: Dictionary in layout.items:
		var at := Vector2(d.x, d.y)
		match d.t:
			"post": room.posts.append(at)
			"cleat": room.cleats.append(at)
			"battery": room.blocks.append(at)
			"socket": room.sockets.append(at)
			"ring": room.rings.append(at)
			"load": room.loads.append(at)
			"lever", "crank": room.pulleys.append({"p": at, "kind": d.t, "c": int(d.get("c", 1)), "r": Rect2(at, Vector2.ONE), "label": "LEVER" if d.t == "lever" else "CRANK"})
			"wall": room.bulkheads.append(rect(d))
			"rail": room.covers.append(["concrete", at, size_of(d)])
			"scrapper", "gunner": room.foes.append([d.t, at])
	return room

# ---------------- ready-made layouts ----------------

static func _i(t: String, x: float, y: float, c := 1, r := 0) -> Dictionary:
	return {"t": t, "x": x, "y": y, "c": c, "r": r}

static func _walls(y: float, gap_at: float) -> Array:
	# A wall right across the room, three metres left open at gap_at.
	var xs: Array = [-18.0, 18.0]
	var x := fposmod(gap_at + 18.0, 3.0) - 18.0
	while x < 18.0:
		if x > -18.0:
			xs.append(x)
		x += 3.0
	var out: Array = []
	for at: float in xs:
		if absf(at - gap_at) > 2.9:
			out.append(_i("wall", at, y))
	return out

static func examples() -> Array:
	var sampler: Array = []
	# Along the top: each switch next to something it works.
	sampler += [_i("post", -15, -7, 1), _i("door", -15, -4, 1),
		_i("cleat", -10, -7, 2), _i("door", -10, -4, 2),
		_i("lever", 4, -7, 3), _i("latch", 4, -4, 3),
		_i("crank", 9, -7, 4), _i("door", 9, -4, 4),
		_i("target", 14, -7, 5), _i("shutter", 14, -4, 5),
		_i("button", -15, 1, 6), _i("fence", -15, 4, 6),
		_i("wire", -10, 1, 7), _i("coil", -6, 1, 8),
		_i("far", -2, 1, 9), _i("near", 2, 1, 10),
		_i("door", -10, 3.5, 7), _i("door", -6, 3.5, 8), _i("door", -2, 3.5, 9), _i("door", 2, 3.5, 10),
		_i("socket", -6, 6), _i("reel", -3, 6), _i("ring", 0, 6), _i("battery", 4, 5),
		_i("rail", 8, 3.5), _i("load", 12, 2), _i("exit", 16, 2, 1)]
	for x in [-10, -6, -2, 2, 6, 10, 14, 18]:
		sampler.append(_i("pit", x, 10))
	sampler += [_i("bridge", 8, 10, 3), _i("ferry", 14, 8, 4, 1)]

	# Pull the lever over the pit to get the bridge, then open the way back for good.
	var bridge: Array = []
	for x in [-18, -14, -10, -6, -2, 2, 6, 10, 14, 18]:
		bridge.append(_i("pit", x, -2))
	bridge += [_i("lever", -8, 2.5, 1), _i("bridge", -2, -2, 1)]
	bridge += _walls(4.5, 10.0)
	bridge += [_i("latch", 10, 4.5, 2), _i("cleat", 15, 2.5, 2), _i("exit", 10, 9, 2), _i("load", 5, 9), _i("scrapper", -2, 9)]

	# The far-side door wants a lot of cable out; the posts are there to use it up.
	var long: Array = _walls(3.0, 10.0)
	long += [_i("door", 10, 3, 1), _i("far", 6, -1, 1), _i("post", -12, -6, 6), _i("post", -12, 0, 6), _i("post", 12, -8, 6),
		_i("button", -4, 9, 2), _i("battery", 1, 9), _i("exit", 10, 9, 2)]

	# Too little cable: plug in on the way, and the crank only holds the door so long.
	var relay: Array = _walls(-3.0, -11.0) + _walls(5.0, 10.0)
	relay += [_i("crank", -5, -7, 1), _i("door", -11, -3, 1), _i("socket", -11, 0), _i("target", 2, 1, 2), _i("fence", 10, 2, 2),
		_i("door", 10, 5, 3), _i("wall", 8, 3.2, 1, 1), _i("wall", 12, 3.2, 1, 1), _i("coil", 5, 1.5, 3), _i("reel", -16, 1), _i("exit", 10, 10, 4)]

	return [
		{"name": "Sampler", "cable": 60.0, "goal": "One of everything. Each floor line runs from a switch to what it works. B to build", "items": sampler},
		{"name": "Lever bridge", "cable": 55.0, "goal": "Lever across the pit brings the bridge. Then find the shortcut door's switch", "items": bridge},
		{"name": "Long way round", "cable": 60.0, "goal": "The door wants 28 m of cable out. The lift wants weight on the button", "items": long},
		{"name": "Relay", "cable": 24.0, "goal": "Wind the crank and be quick. The cable is short, so plug in past the door", "items": relay},
		{"name": "Empty room", "cable": 40.0, "goal": "", "items": [_i("exit", 12, 9, 1)]},
	]
