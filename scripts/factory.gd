extends Node3D
# An old robot factory: rooms and hallways of weathered concrete, as big as a level asks for.
# A level gives "floors" (rectangles you can stand on); a wall goes up round the edge of them.
# Stands in for room.gd, so it offers the same things to the level: blocks, lamps, the base winch.
const Winch := preload("res://scripts/base_winch.gd")
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const Weld := preload("res://scripts/weld.gd")
const C := preload("res://scripts/concrete.gd")
const TILE := 4.0
const Stone := preload("res://scripts/stone.gd")
const Cover := preload("res://scripts/cover.gd")
# How far from the middle of the picture a lamp still burns.
const FAR := 27.0

var floors: Array = []
var gaps: Array = []
var mood := {}
# Where the winch stands. The level sets it.
var BASE := Vector2(-6, -5.35)

var blocks: Array[Rect2] = []
var lamps: Array = []
# Kit pieces that break: [kind, where, turn, options]. The level builds them.
var stone: Array = []
var winch: Node3D
var plain := false
var _motes: CPUParticles3D
# Wall cells, one metre each: cell -> how high it is drawn.
var _walls := {}

func _ready() -> void:
	_find_walls()
	_floor()
	_raise()
	for g: Rect2 in gaps:
		_pit(g)
	_base()
	_dress()
	_debris()
	_paint()
	_signs()
	_light()
	_dust()
	# Big squares: the factory is far larger than a room, and most of it is out of sight anyway.
	Weld.under(self, [winch], false, 18.0)

# Only what is near the picture is lit: a factory has far more lamps than a room.
func seen_from(eye: Vector3) -> void:
	var at := Vector2(eye.x, eye.z - 10.0)
	for f: Dictionary in lamps:
		f.l.visible = at.distance_to(Vector2(f.l.position.x, f.l.position.z)) < FAR and not (plain and f.l is SpotLight3D)
	if _motes:
		_motes.position = Vector3(at.x, 2.5, at.y)

func _on_floor(p: Vector2) -> bool:
	for r: Rect2 in floors:
		if r.has_point(p):
			return true
	return false

# ---------------- floor ----------------

# What is left of r with the gaps cut out.
func _cut(r: Rect2) -> Array:
	var out: Array = [r]
	for g: Rect2 in gaps:
		var left: Array = []
		for a: Rect2 in out:
			if not a.intersects(g):
				left.append(a)
				continue
			var x := a.intersection(g)
			left.append(Rect2(a.position, Vector2(a.size.x, x.position.y - a.position.y)))
			left.append(Rect2(Vector2(a.position.x, x.end.y), Vector2(a.size.x, a.end.y - x.end.y)))
			left.append(Rect2(Vector2(a.position.x, x.position.y), Vector2(x.position.x - a.position.x, x.size.y)))
			left.append(Rect2(Vector2(x.end.x, x.position.y), Vector2(a.end.x - x.end.x, x.size.y)))
		out = left.filter(func(a: Rect2) -> bool: return a.size.x > 0.05 and a.size.y > 0.05)
	return out

# Poured in slabs: no two quite the same shade.
func _floor() -> void:
	var tones: Array = [0.84, 0.84, 0.84, 0.92]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for room: Rect2 in floors:
		var x := room.position.x
		while x < room.end.x - 0.05:
			var z := room.position.y
			while z < room.end.y - 0.05:
				var tile := Rect2(x, z, minf(TILE, room.end.x - x), minf(TILE, room.end.y - z))
				var tone: float = tones[rng.randi() % tones.size()]
				for a: Rect2 in _cut(tile):
					C.floor_slab(self, a, tone)
				z += TILE
			x += TILE

# ---------------- walls ----------------

# Every square metre that is not floor but touches it.
func _find_walls() -> void:
	var all: Rect2 = floors[0]
	for r: Rect2 in floors:
		all = all.merge(r)
	all = all.grow(1.0)
	for x in range(int(floor(all.position.x)), int(ceil(all.end.x))):
		for z in range(int(floor(all.position.y)), int(ceil(all.end.y))):
			var p := Vector2(x + 0.5, z + 0.5)
			if _on_floor(p):
				continue
			var north := _on_floor(p + Vector2(0, -1)) or _on_floor(p + Vector2(-1, -1)) or _on_floor(p + Vector2(1, -1))
			var south := _on_floor(p + Vector2(0, 1)) or _on_floor(p + Vector2(-1, 1)) or _on_floor(p + Vector2(1, 1))
			var side := _on_floor(p + Vector2(-1, 0)) or _on_floor(p + Vector2(1, 0))
			if not (north or south or side):
				continue
			# The camera looks from the south: a wall with floor behind it is cut down to a kerb.
			_walls[Vector2i(x, z)] = 0.8 if north else (3.0 if south else 2.0)

# Runs of cells made into as few rectangles as will cover them.
func _rects(cells: Array) -> Array[Rect2]:
	var left := {}
	for c: Vector2i in cells:
		left[c] = true
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var out: Array[Rect2] = []
	for c: Vector2i in cells:
		if not left.has(c):
			continue
		var w := 1
		while left.has(c + Vector2i(w, 0)):
			w += 1
		var h := 1
		while range(w).all(func(i: int) -> bool: return left.has(c + Vector2i(i, h))):
			h += 1
		for i in w:
			for k in h:
				left.erase(c + Vector2i(i, k))
		out.append(Rect2(c.x, c.y, w, h))
	return out

func _raise() -> void:
	blocks.append_array(_rects(_walls.keys()))
	# Poured from the concrete kit, a few metres to a pour so each is its own shade.
	for high in [0.8, 2.0, 3.0]:
		for r: Rect2 in _rects(_walls.keys().filter(func(c: Vector2i) -> bool: return _walls[c] == high)):
			var along := r.size.x >= r.size.y
			var count := ceili(maxf(r.size.x, r.size.y) / 4.0)
			for i in count:
				var part := r.size / Vector2(count, 1) if along else r.size / Vector2(1, count)
				var at := r.position + (Vector2(part.x * i, 0) if along else Vector2(0, part.y * i))
				# Only two tones, so that neighbouring pours weld into one mesh.
				var shade := 0.92 + 0.16 * posmod(int(at.x * 3.0 + at.y * 7.0), 2)
				C.wall_block(self, Rect2(at, part), high, shade)
	# Piers up the tall walls, and rusted conduit along them.
	var pipe := S.worn("pipe", Color(0.3, 0.2, 0.14), 0.7, 0.5, {"rust": 0.9})
	for c: Vector2i in _walls:
		if _walls[c] == 3.0 and posmod(c.x, 7) == 3:
			C.piece("pilaster", self, Vector3(c.x + 0.5, 0, c.y + 1.15), 0.0, {"high": 3.3})
	for r: Rect2 in _rects(_walls.keys().filter(func(c: Vector2i) -> bool: return _walls[c] == 3.0)):
		if r.size.x > 2.0:
			for k in 2:
				B.tube(self, 0.09 - k * 0.03, 0.09 - k * 0.03, r.size.x, pipe, Vector3(r.get_center().x, 2.45 - k * 0.28, r.end.y + 0.16), Vector3(0, 0, PI / 2), 8)

# A drop with something hot or cold far below.
func _pit(g: Rect2) -> void:
	var dark := S.worn("void", Color(0.05, 0.055, 0.06), 0.6, 0.6, {"grime": 0.8})
	var lip := S.worn("pipe", Color(0.3, 0.2, 0.14), 0.7, 0.5, {"rust": 0.9})
	var c := g.get_center()
	var hot: Color = mood.get("pit", Color(1.0, 0.28, 0.05))
	for s in [-1.0, 1.0]:
		var z: float = c.y + s * g.size.y / 2.0
		B.box(self, Vector3(g.size.x, 6.0, 0.2), dark, Vector3(c.x, -3.05, z + s * 0.1))
		B.box(self, Vector3(g.size.x, 0.12, 0.14), lip, Vector3(c.x, -0.07, z))
	var molten := ShaderMaterial.new()
	molten.shader = preload("res://shaders/molten.gdshader")
	var slab := PlaneMesh.new()
	slab.size = g.size
	B.node(self, slab, molten, Vector3(c.x, -1.9, c.y))
	for i in int(g.size.x / 6.0):
		var l := B.lamp(self, hot, 3.0, 7.0, Vector3(g.position.x + 3.0 + i * 6.0, -0.4, c.y))
		l.light_volumetric_fog_energy = 3.0
		lamps.append({"l": l, "e": 3.0, "seed": -1.0})

# ---------------- what stands in it ----------------

func _solid(at: Vector2, size: Vector2) -> void:
	blocks.append(Rect2(at - size / 2, size))

func _base() -> void:
	winch = Winch.fit(null, false, true)
	winch.position = Vector3(BASE.x, 0, BASE.y - 0.8)
	add_child(winch)
	_solid(Vector2(BASE.x, BASE.y - 0.85), Vector2(2.2, 1.0))
	var glow := B.lamp(self, Color(1.0, 0.55, 0.18), 2.4, 5.0, Vector3(BASE.x, 2.3, BASE.y))
	lamps.append({"l": glow, "e": 2.4, "seed": -1.0})

# "props" in the mood: [model or concrete piece, where, turn, size of the solid floor it takes (or zero)].
func _dress() -> void:
	for d: Array in mood.get("props", []):
		var at: Vector2 = d[1]
		# Loose cables on the floor read as the player's own.
		if String(d[0]).begins_with("Prop_Cable"):
			continue
		if Stone.takes(d[0]):
			stone.append([d[0], at, d[2], d[4] if d.size() > 4 else {}])
			continue
		if C.KINDS.has(d[0]):
			C.piece(d[0], self, Vector3(at.x, 0, at.y), d[2], d[4] if d.size() > 4 else {})
		else:
			# The vent's face is at its own zero: a little proud of the floor, or the two flicker.
			S.piece(self, d[0], Vector3(at.x, 0.04 if d[0] == "Prop_Vent_Big" else 0.0, at.y), d[2])
		var size: Vector2 = d[3] if d.size() > 3 else Vector2.ZERO
		if size != Vector2.ZERO:
			_solid(at, size)

# "signs" in the mood: [words, where, which way the arrow points]. Stencilled on the floor, worn.
func _signs() -> void:
	var paint := Color(0.86, 0.72, 0.38, 0.85)
	var flat := B.mat(Color(0.5, 0.4, 0.17), 0.0, 0.9, Color(0.5, 0.4, 0.17), 0.25)
	for d: Array in mood.get("signs", []):
		var at: Vector2 = d[1]
		var way: Vector2 = d[2]
		var l := Label3D.new()
		l.text = d[0]
		l.font = preload("res://assets/fonts/chakra_petch_600.woff2")
		l.font_size = 120
		l.pixel_size = 0.0048
		l.modulate = paint
		l.shaded = true
		l.outline_size = 0
		l.position = Vector3(at.x, 0.02, at.y)
		l.rotation_degrees.x = -90.0
		add_child(l)
		# A chevron past the words, on the side it points to.
		var reach := 1.0 if way.y != 0.0 else 0.85 + str(d[0]).length() * 0.17
		var tip := at + way * reach
		for s in [-1.0, 1.0]:
			var arm := (-way).rotated(s * 0.7)
			var mid := tip + arm * 0.3
			B.box(self, Vector3(0.6, 0.012, 0.13), flat, Vector3(mid.x, 0.008, mid.y), Vector3(0, -arm.angle(), 0))

# Old floor paint: lanes, bay markings and spills, so each hall reads as its own place.
# "paint" in the mood: [rectangle, colour].
func _paint() -> void:
	var made := {}
	for d: Array in mood.get("paint", []):
		var r: Rect2 = d[0]
		var c: Color = d[1]
		if not made.has(c):
			made[c] = B.mat(Color(c.r, c.g, c.b), 0.0, 0.85, Color(c.r, c.g, c.b), 0.12)
		var c2 := r.get_center()
		# Broken into worn lengths: no painted line in this place is whole any more.
		var along := r.size.x >= r.size.y
		var long := maxf(r.size.x, r.size.y)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(absf(c2.x * 31.0 + c2.y * 17.0)) + 5
		# A patch that is not a line is a spill: blots run into each other, not a neat square.
		if long < minf(r.size.x, r.size.y) * 2.5:
			for i in 14:
				var out := rng.randf()
				var wide := lerpf(0.5, 0.08, out) * minf(r.size.x, r.size.y)
				var off := Vector2.from_angle(rng.randf() * TAU) * out * long * 0.8
				B.tube(self, wide, wide, 0.006 + i * 0.0003, made[c], Vector3(c2.x + off.x, 0.003, c2.y + off.y), Vector3.ZERO, 11)
			continue
		var at := 0.0
		while at < long - 0.1:
			var bit := minf(rng.randf_range(1.2, 3.4), long - at)
			var size := Vector3(bit, 0.008, r.size.y) if along else Vector3(r.size.x, 0.008, bit)
			var pos := Vector3(r.position.x + at + bit / 2.0, 0.004, c2.y) if along else Vector3(c2.x, 0.004, r.position.y + at + bit / 2.0)
			B.box(self, size, made[c], pos)
			at += bit + rng.randf_range(0.1, 0.5)

# Grit and broken concrete, thick along the foot of the walls.
func _debris() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 27
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.07, 0.11)
	box.material = C.mat(0.8, 0.0)
	var spots: Array[Transform3D] = []
	for c: Vector2i in _walls:
		for i in 3:
			var p := Vector2(c.x + rng.randf_range(-0.6, 1.6), c.y + rng.randf_range(-0.6, 1.6))
			if rng.randf() < 0.45 and _on_floor(p) and _cut(Rect2(p, Vector2(0.06, 0.06))).size() > 0:
				var turned := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, 0)).scaled(Vector3.ONE * rng.randf_range(0.3, 1.8))
				spots.append(Transform3D(turned, Vector3(p.x, 0.03, p.y)))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = box
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = many
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

func _light() -> void:
	var bulb := B.mat(Color(1.0, 0.8, 0.55), 0.0, 0.5, Color(1.0, 0.72, 0.4), 4.0)
	for c: Vector2i in _walls:
		if _walls[c] != 3.0 or posmod(c.x, 7) != 0:
			continue
		var at := Vector3(c.x + 0.5, 2.5, c.y + 1.12)
		C.box(self, Vector3(0.34, 0.3, 0.3), C.steel(), at + Vector3(0, 0.2, -0.04))
		B.ball(self, 0.09, bulb, at + Vector3(0, 0, 0.12))
		var l := B.lamp(self, Color(1.0, 0.74, 0.46), 2.6, 6.5, at + Vector3(0, 0, 1.2))
		lamps.append({"l": l, "e": 2.6, "seed": 5.0 if posmod(c.x, 5) == 0 else -2.0})
	for d: Array in mood.get("lamps", []):
		var l := B.lamp(self, d[1], d[2], d[3], d[0])
		lamps.append({"l": l, "e": d[2], "seed": d[4]})
	# A soft fill high over every part of the floor, so nowhere you can walk is pitch black.
	for r: Rect2 in floors:
		var n := Vector2i((r.size / 10.0).ceil())
		for x in n.x:
			for z in n.y:
				var at := r.position + r.size * Vector2((x + 0.5) / n.x, (z + 0.5) / n.y)
				var l := B.lamp(self, Color(0.72, 0.78, 0.82), 1.5, 11.0, Vector3(at.x, 5.0, at.y))
				l.light_volumetric_fog_energy = 0.4
				lamps.append({"l": l, "e": 1.5, "seed": -2.0})
	for d: Array in mood.get("spots", []):
		var l := SpotLight3D.new()
		l.light_color = d[0]
		l.light_energy = d[1]
		l.spot_range = (d[2] as Vector3).distance_to(d[3]) * 1.5
		l.spot_angle = d[4]
		l.spot_attenuation = 0.7
		l.spot_angle_attenuation = 1.4
		l.shadow_enabled = true
		l.shadow_blur = 1.4
		B.browser_shadows(l)
		l.light_size = 0.15
		l.light_specular = 0.25
		l.light_volumetric_fog_energy = 2.2
		add_child(l)
		l.look_at_from_position(d[2], d[3])
		lamps.append({"l": l, "e": d[1], "seed": -2.0})

# Concrete dust hanging in the light, round wherever you are looking.
func _dust() -> void:
	var p := CPUParticles3D.new()
	p.amount = 130
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(18, 2.5, 13)
	p.position = Vector3(BASE.x, 2.5, BASE.y)
	p.gravity = Vector3(0, -0.02, 0)
	p.direction = Vector3(1, 0.1, 0.4)
	p.spread = 70.0
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.3
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * 0.035
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.72, 0.62, 0.4)
	m.albedo_texture = B.blob(0.2)
	dot.material = m
	p.mesh = dot
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	_motes = p
