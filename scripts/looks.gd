extends RefCounted
# A look of its own for every level: light colour, haze, the cast of the concrete, what kind of
# wear it has, and the scenery round it. Layouts stay in levels.gd; this only dresses them.
const T := preload("res://scripts/tune.gd")
const C := preload("res://scripts/concrete.gd")
const B := preload("res://scripts/build.gd")
const Weld := preload("res://scripts/weld.gd")

# key/second: the big lamps. bulb: the wall lamps. amb: what lights the shadows. haze: the air.
# cast: colour of the concrete itself. wet/grime/cracks/streaks multiply the Style sliders.
# dust/burn/rust: wear that only some levels have. hue: tint in the darkest parts of the picture.
# fill: how strong the soft extra pools are (POOLS) where a floor would otherwise go black.
const ALL := {
	# Warm first morning: tan dust, amber light.
	"wake": {"fill": 0.75, "lift": 2.2, "key": Color(1.0, 0.84, 0.58), "second": Color(1.0, 0.94, 0.82), "bulb": Color(1.0, 0.72, 0.4), "amb": Color(0.38, 0.33, 0.27), "haze": Color(0.72, 0.66, 0.54), "cast": Color(1.14, 1.05, 0.9), "hue": 0.62,
		"wet": 0.2, "grime": 0.8, "cracks": 1.0, "streaks": 0.7, "dust": 0.8, "burn": 0.0, "rust": 0.0},
	# Open to the cold over the drop: wet, pale, ice blue.
	"drop": {"lift": 1.5, "key": Color(0.5, 0.75, 1.0), "second": Color(0.88, 0.94, 1.0), "bulb": Color(0.75, 0.87, 1.0), "amb": Color(0.24, 0.34, 0.55), "haze": Color(0.55, 0.68, 0.9), "cast": Color(0.9, 1.0, 1.16), "hue": 0.6,
		"wet": 2.0, "grime": 0.6, "cracks": 0.8, "streaks": 1.5, "dust": 0.0, "burn": 0.0, "rust": 0.0},
	# Power cut: sick green emergency light, mould and damp.
	"dark": {"fill": 0.8, "lift": 2.4, "key": Color(0.62, 1.0, 0.62), "second": Color(0.9, 1.0, 0.85), "bulb": Color(0.7, 1.0, 0.6), "amb": Color(0.4, 0.62, 0.42), "haze": Color(0.5, 0.68, 0.42), "cast": Color(0.88, 1.05, 0.82), "hue": 0.33,
		"wet": 1.0, "grime": 1.5, "cracks": 1.2, "streaks": 1.4, "dust": 0.0, "burn": 0.0, "rust": 0.15},
	# The last stand: scorched black, fire-orange.
	"hold": {"fill": 1.6, "lift": 2.2, "key": Color(1.0, 0.45, 0.16), "second": Color(1.0, 0.8, 0.55), "bulb": Color(1.0, 0.45, 0.2), "amb": Color(0.3, 0.26, 0.25), "haze": Color(0.72, 0.55, 0.44), "cast": Color(1.08, 0.9, 0.82), "hue": 0.98,
		"wet": 0.15, "grime": 1.2, "cracks": 1.5, "streaks": 0.8, "dust": 0.0, "burn": 0.55, "rust": 0.0},
	# Night shift: sodium yellow over rusted works.
	"shift": {"lift": 2.7, "key": Color(0.88, 0.94, 0.2), "second": Color(0.96, 1.0, 0.65), "bulb": Color(0.9, 0.92, 0.25), "amb": Color(0.25, 0.28, 0.07), "haze": Color(0.58, 0.62, 0.2), "cast": Color(1.04, 1.0, 0.68), "hue": 0.11,
		"wet": 0.5, "grime": 1.1, "cracks": 1.0, "streaks": 1.2, "dust": 0.0, "burn": 0.0, "rust": 1.0, "fill": 1.0},
	# The crossing: flooded, teal.
	"crossing": {"lift": 1.6, "key": Color(0.25, 0.95, 0.88), "second": Color(0.8, 1.0, 0.96), "bulb": Color(0.6, 1.0, 0.9), "amb": Color(0.08, 0.34, 0.34), "haze": Color(0.35, 0.72, 0.7), "cast": Color(0.82, 1.06, 1.03), "hue": 0.5,
		"wet": 2.3, "grime": 1.0, "cracks": 0.7, "streaks": 1.6, "dust": 0.0, "burn": 0.0, "rust": 0.25},
	# The long way round: dry bone-pale ash under a violet evening.
	"round": {"fill": 0.8, "lift": 2.2, "key": Color(0.72, 0.6, 1.0), "second": Color(1.0, 0.9, 0.86), "bulb": Color(1.0, 0.82, 0.72), "amb": Color(0.3, 0.23, 0.44), "haze": Color(0.62, 0.55, 0.82), "cast": Color(1.08, 1.03, 1.08), "hue": 0.76,
		"wet": 0.0, "grime": 0.7, "cracks": 1.4, "streaks": 0.6, "dust": 1.0, "burn": 0.25, "rust": 0.0},
	# The factory keeps its own many lamps; only a little of everything.
	"factory": {"lift": 1.0, "key": Color(0.85, 0.9, 1.0), "second": Color(1.0, 0.85, 0.65), "bulb": Color(1.0, 0.74, 0.46), "amb": Color(0.27, 0.31, 0.34), "haze": Color(0.62, 0.66, 0.68), "cast": Color(1.02, 1.0, 0.96), "hue": 0.56,
		"wet": 0.9, "grime": 1.1, "cracks": 1.1, "streaks": 1.0, "dust": 0.3, "burn": 0.15, "rust": 0.35},
}

# Where the extra pools hang in the hand-built levels, as [x, z, strength, reach].
const POOLS := [[-13.0, -9.0, 2.2, 9.0], [-5.0, -9.0, 2.0, 9.0], [13.5, -8.0, 2.4, 9.0], [-10.0, 1.0, 2.8, 10.0], [2.0, 0.5, 3.2, 11.0],
	[13.5, 1.0, 3.2, 10.0], [-11.0, 10.0, 2.8, 10.0], [6.0, 10.5, 2.8, 10.0]]

static var current := {}

static func choose(room: String) -> void:
	current = ALL.get("factory" if room == "lab" else room, {}) if float(T.v.style_level_looks) > 0.0 else {}

# A value from the level's look, faded toward the plain one by the Style slider.
static func num(key: String, plain: float) -> float:
	return lerpf(plain, current.get(key, plain), float(T.v.style_level_looks))

static func colour(key: String, plain: Color) -> Color:
	return plain.lerp(current.get(key, plain), float(T.v.style_level_looks))

# The shadow light on the browser's renderer. It has no lit haze and drops most of the extra pools,
# so each level's shadow colour is paled to match what the PC shows.
static func shadows(plain: Color) -> Color:
	var pale := plain.lerp(Color(0.95, 0.97, 1.0), 0.2) * 1.6
	pale.a = 1.0
	return plain.lerp(current.get("gl_amb", pale), float(T.v.style_level_looks))

# The level's lamps in its own colours. Red (danger) and green (the way out) are left alone.
static func mood(from: Dictionary) -> Dictionary:
	if current.is_empty() or current == ALL.factory or from.is_empty():
		return from
	var out := from.duplicate(true)
	var n := 0
	for d: Array in out.get("spots", []):
		if _keeps(d[0]):
			continue
		d[0] = colour("key" if n % 3 != 2 else "second", d[0])
		# Two strong pools, and the rest held back so they stand out.
		d[1] = float(d[1]) * (1.3 if n < 2 else 0.75)
		n += 1
	for d: Array in out.get("lamps", []):
		if not _keeps(d[1]):
			d[1] = colour("bulb", d[1])
	return out

static func _keeps(c: Color) -> bool:
	return c.s > 0.6 and (c.h < 0.05 or c.h > 0.93 or (c.h > 0.28 and c.h < 0.45))

# ---------------- scenery ----------------
# Pillars, beams, fallen slabs and bare rebar. None of it is solid: it stands outside the floor,
# against the walls, or on top of walls that are already there. It is joined into a few meshes.

static func dress(level: Node3D) -> void:
	var room: Node3D = level.room
	if current.is_empty() or not (float(T.v.style_concrete) >= 0.5):
		return
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level.layout)
	C.solid_strew = true
	if "floors" in room and not room.floors.is_empty():
		_factory(root, room, rng)
	else:
		_fill(room)
		_outside(root, level.HALF, rng)
		_glows(room, level.HALF)
		_against(root, level.HALF, rng)
		_crowns(root, level, rng)
	C.solid_strew = false
	room.add_child(root)
	# One mesh for each material, however far apart the pieces stand.
	# And none of it casts a shadow, so the shadowed lamps do not have to draw it again.
	for n in Weld.under(root, [], false, 200.0):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# They hang well up, so each reads as a wide soft pool, and they dim with the mains like the rest.
static func _fill(room: Node3D) -> void:
	var much: float = current.get("fill", 0.0)
	if much <= 0.0:
		return
	for f: Array in POOLS:
		var l := B.lamp(room, colour("second", Color.WHITE), f[2] * much, f[3], Vector3(f[0], 4.2, f[1]))
		room.lamps.append({"l": l, "e": f[2] * much, "seed": -2.0})

# Low light down in the drop, so the broken columns show as shapes.
static func _glows(room: Node3D, half: Vector2) -> void:
	for at in [Vector3(-half.x * 0.55, -1.0, half.y + 1.8), Vector3(half.x * 0.5, -1.0, half.y + 1.8), Vector3(half.x + 1.8, -0.5, -half.y * 0.4), Vector3(half.x + 1.8, -0.5, half.y * 0.5)]:
		var l := B.lamp(room, colour("key", Color.WHITE), 2.6, 8.0, at)
		room.lamps.append({"l": l, "e": 2.6, "seed": -2.0})

# Broken columns rising out of the drop on the two open sides, with beams still hung between.
static func _outside(root: Node3D, half: Vector2, rng: RandomNumberGenerator) -> void:
	var m := C.mat(0.84)
	var tops: Array[Vector3] = []
	var x := -half.x + 2.0
	while x < half.x:
		# Low on the near side, so nothing stands between the camera and him.
		tops.append(_stub(root, Vector3(x, -7.0, half.y + rng.randf_range(2.2, 4.0)), rng.randf_range(5.0, 7.4), rng, m))
		x += rng.randf_range(4.0, 6.5)
	for i in tops.size() - 1:
		if rng.randf() < 0.6:
			_beam(root, tops[i] - Vector3(0, 0.5, 0), tops[i + 1] - Vector3(0, 0.5, 0), rng, m)
	var z := -half.y
	tops = []
	while z < half.y:
		tops.append(_stub(root, Vector3(half.x + rng.randf_range(2.0, 4.5), -7.0, z), rng.randf_range(6.0, 11.0), rng, m))
		z += rng.randf_range(3.5, 5.5)
	for i in tops.size() - 1:
		if rng.randf() < 0.6:
			_beam(root, tops[i] - Vector3(0, 0.6, 0), tops[i + 1] - Vector3(0, 0.6, 0), rng, m)

static func _stub(root: Node3D, at: Vector3, high: float, rng: RandomNumberGenerator, m: Material) -> Vector3:
	var w := rng.randf_range(0.7, 1.2)
	C.box(root, Vector3(w, high, w), m, at + Vector3(0, high / 2.0, 0), Vector3.ZERO, 0.12)
	var top := at + Vector3(0, high, 0)
	if rng.randf() < 0.65:
		for i in rng.randi_range(3, 5):
			var off := Vector3(rng.randf_range(-0.35, 0.35) * w, -0.05, rng.randf_range(-0.35, 0.35) * w)
			C.bar(root, top + off, Vector3(off.x, 1.0, off.z), rng.randf_range(0.5, 1.3), rng.randi())
	else:
		C.box(root, Vector3(w * 1.35, 0.3, w * 1.35), m, top + Vector3(0, 0.15, 0), Vector3.ZERO, 0.08)
	return top

static func _beam(root: Node3D, a: Vector3, b: Vector3, rng: RandomNumberGenerator, m: Material) -> void:
	var d := b - a
	var long := d.length()
	var n := C.box(root, Vector3(long, 0.4, 0.4), m, (a + b) / 2.0)
	n.basis = Basis(d / long, d.cross(Vector3.BACK if absf(d.z) < absf(d.x) else Vector3.RIGHT).normalized(), Vector3.ZERO)
	var y := n.basis.y
	if y.y < 0.0:
		y = -y
	n.basis = Basis(d / long, y, (d / long).cross(y))
	if rng.randf() < 0.5:
		C.bar(root, (a + b) / 2.0, Vector3(0.1, -1.0, 0.1), rng.randf_range(0.6, 1.4), rng.randi())

# Ribs, high beams, slabs come to rest and heaps along the two tall walls. All behind the line
# the player is held to, or lying flat.
static func _against(root: Node3D, half: Vector2, rng: RandomNumberGenerator) -> void:
	var x := -half.x + 3.0
	while x < half.x - 2.0:
		if absf(x + 2.0) > 3.5:
			match rng.randi() % 4:
				0:
					C.piece("pilaster", root, Vector3(x, 0, -half.y - 0.05), 0.0, {"high": rng.randf_range(3.6, 4.8), "deep": 0.4})
				1:
					var n := C.box(root, Vector3(rng.randf_range(1.6, 2.8), rng.randf_range(2.0, 3.2), 0.22), C.mat(0.92), Vector3(x, 1.0, -half.y + 0.05),
						Vector3(-0.22, 0, rng.randf_range(-0.5, 0.5)))
					C.bar(root, n.position + Vector3(0.5, 1.1, 0), Vector3(0.4, 1.0, 0.2), 0.9, rng.randi())
				2:
					C.strew(root, Vector3(x, 0, -half.y + 0.3), 0.9, 12, 0.5, rng.randi())
					for i in 3:
						C.bar(root, Vector3(x + i * 0.35 - 0.3, 0.1, -half.y + 0.25), Vector3(i - 1.0, 1.0, 0.2), 0.8, rng.randi())
				_:
					C.strew(root, Vector3(x, 0, -half.y + 0.25), 0.6, 6, 0.3, rng.randi())
		x += rng.randf_range(2.6, 4.2)
	# Beams high along both walls, sagging here and there.
	for i in int(half.x * 2.0 / 7.0):
		var at := -half.x + 3.5 + i * 7.0
		C.box(root, Vector3(6.2, 0.36, 0.5), C.mat(0.84), Vector3(at, 4.75 - (0.25 if i % 3 == 1 else 0.0), -half.y + 0.1), Vector3(0, 0, 0.07 if i % 3 == 1 else 0.0))
	var z := -half.y + 3.0
	while z < half.y - 3.0:
		if rng.randf() < 0.5:
			C.piece("pilaster", root, Vector3(-half.x - 0.05, 0, z), 90.0, {"high": rng.randf_range(3.4, 4.8), "deep": 0.4})
		else:
			C.strew(root, Vector3(-half.x + 0.3, 0, z), 0.8, 9, 0.42, rng.randi())
		z += rng.randf_range(3.0, 4.5)

# On the walls inside a level: posts at their ends and bare steel out of their tops.
static func _crowns(root: Node3D, level: Node3D, rng: RandomNumberGenerator) -> void:
	for i in level.walls.size():
		var r: Rect2 = level.walls[i]
		var long := maxf(r.size.x, r.size.y)
		if level.low[i] or level.owners[i] or minf(r.size.x, r.size.y) > 0.8 or long < 3.0:
			continue
		var flat := r.size.x > r.size.y
		var thick := minf(r.size.x, r.size.y)
		for end in 2:
			var along := (thick / 2.0 if end == 0 else long - thick / 2.0)
			var p := r.position + (Vector2(along, thick / 2.0) if flat else Vector2(thick / 2.0, along))
			C.box(root, Vector3(thick + 0.12, 2.9, thick + 0.12), C.mat(0.92), Vector3(p.x, 1.45, p.y), Vector3.ZERO, 0.1)
			C.bar(root, Vector3(p.x, 2.85, p.y), Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.3, 0.3)), 0.6, rng.randi())
		for k in int(long / 2.2):
			var along := rng.randf_range(0.6, long - 0.6)
			var p := r.position + (Vector2(along, thick / 2.0) if flat else Vector2(thick / 2.0, along))
			C.bar(root, Vector3(p.x, 2.3, p.y), Vector3(rng.randf_range(-0.4, 0.4), 1.0, rng.randf_range(-0.4, 0.4)), rng.randf_range(0.35, 0.8), rng.randi())

# The factory: ribs and steel along its tall walls, and what has come down at their feet.
static func _factory(root: Node3D, room: Node3D, rng: RandomNumberGenerator) -> void:
	for cell: Vector2i in room._walls:
		var high: float = room._walls[cell]
		var at := Vector3(cell.x + 0.5, 0, cell.y + 0.5)
		if high >= 2.0 and rng.randf() < 0.09:
			for i in 3:
				C.bar(root, at + Vector3(rng.randf_range(-0.35, 0.35), high, rng.randf_range(-0.35, 0.35)), Vector3(rng.randf_range(-0.4, 0.4), 1.0, rng.randf_range(-0.4, 0.4)), rng.randf_range(0.4, 1.0), rng.randi())
		# Only a wall with floor in front of it gets a heap or a leaning slab.
		if high >= 2.0 and room._on_floor(Vector2(at.x, at.z + 1.0)):
			var roll := rng.randf()
			if roll < 0.05:
				C.strew(root, at + Vector3(0, 0, 0.7), 0.6, 8, 0.4, rng.randi())
			elif roll < 0.075:
				C.box(root, Vector3(1.6, 2.2, 0.2), C.mat(0.92), at + Vector3(0, 0.75, 0.72), Vector3(-0.3, 0, rng.randf_range(-0.6, 0.6)))
