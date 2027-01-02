extends RefCounted
# Our own concrete kit for the robot factory. Every piece is built here from numbers, so there
# are no model files. A piece is a Node3D standing on the floor at its middle; its meta "size"
# is the ground rectangle it fills (x by z, before turning), for level.walls.
#
#   var p := Concrete.piece("pillar", self, Vector3(3, 0, 2))
#   Concrete.piece("wall", self, Vector3(0, 0, -4), 90.0, {"long": 6.0, "high": 3.0})
#
# KINDS lists every piece with the options it takes. Triangle counts stay in the low hundreds.
const S := preload("res://scripts/surface.gd")
const SHADER := preload("res://shaders/concrete.gdshader")
const MASK := preload("res://assets/concrete/concrete_mask.png")
const RELIEF := preload("res://assets/concrete/concrete_normal.png")
const TINT := Color(0.42, 0.41, 0.39)

const KINDS := {
	"pillar": "square column with a foot and a head (wide, high)",
	"pillar_round": "round column with steel bands (wide, high)",
	"pillar_broken": "snapped column, bare rebar, rubble at its foot (wide, high)",
	"wall": "wall panel with a kerb and a capping (long, high, thick)",
	"wall_broken": "wall with its top torn away (long, high, thick)",
	"corner": "two walls meeting at a right angle (long, high, thick)",
	"doorway": "two piers and a lintel with a gap to walk through (long, high, gap)",
	"buttress": "sloped support leaning against a wall (wide, high, deep)",
	"ramp": "wedge of concrete (long, high, wide)",
	"barrier": "road barrier, waist high (long)",
	"block": "one cast block with lifting eyes (long)",
	"blocks": "three blocks stacked (long)",
	"steps": "a short flight (wide, high, deep)",
	"slab": "floor slab, top at ground level (long, wide)",
	"slab_cracked": "floor slab broken in pieces (long, wide)",
	"beam": "overhead beam, cracked (long, high)",
	"pipe": "big drain pipe lying down (long, wide)",
	"fallen": "a slab come down, leaning on its own rubble (long, wide)",
	"rubble": "heap of broken lumps (wide)",
	"wall_angle": "wall meant for odd angles such as 45 degrees, posts at both ends (long, high, thick)",
	"gantry": "steel crane frame on two concrete feet, chain and hook (long, high)",
	"conveyor": "dead assembly line on concrete blocks (long)",
	"plinth": "machine bed with anchor bolts (long, wide)",
	"great_pillar": "the huge column for the middle of a hub, with buttresses and cable trays (wide, high)",
	"door_frame": "heavy frame round an opening in a wall, hazard-lamp housing on top (gap, high, thick)",
	"pilaster": "flat rib standing against a long wall, to break up a hall (wide, high, deep)",
	"wall_breach": "wall with a hole blown through it, steel hanging across (long, high, thick)",
	"arch": "round-headed opening to walk through (gap, high, thick)",
	"pillar_ribbed": "H-section column with steel straps (wide, high)",
	"slab_stack": "floor slabs stacked on timbers, waiting to be laid (long, wide)",
	"teeth": "a row of tank teeth, waist high (long)",
	"parapet": "waist-high wall with a coping and drain slots (long)",
}

static var _mats := {}
static var _meshes := {}
static var style := {}
# Lumps as ordinary meshes, so that scenery can be joined up with everything else.
static var solid_strew := false

# ---------------- materials ----------------

# shade: lighter or darker pour. forms: board seams and tie holes. floor: trodden surfaces.
static func mat(shade := 1.0, forms := 1.0) -> ShaderMaterial:
	# A few tones are enough, and pieces of one tone can be joined into one mesh.
	shade = snappedf(shade, 0.08)
	var key := "concrete_%.2f_%.1f" % [shade, forms]
	if _mats.has(key):
		return _mats[key]
	var m := S.worn(key, TINT, 0.0, 0.9, {})
	m.set_meta("full", SHADER)
	if not S.simple and not S.bare:
		m.shader = SHADER
	m.set_shader_parameter("mask", MASK)
	m.set_shader_parameter("relief", RELIEF)
	m.set_shader_parameter("tint", TINT * Color(shade, shade, shade))
	m.set_shader_parameter("shade", 1.0)
	m.set_shader_parameter("forms", forms)
	m.set_meta("forms", forms)
	for k: String in style:
		_apply(m, k, style[k])
	m.set_meta("shade", shade)
	_mats[key] = m
	return m

static func rebar() -> ShaderMaterial:
	return S.worn("rebar", Color(0.2, 0.11, 0.07), 0.6, 0.6, {"rust": 1.0, "scale": 4.0})

static func steel() -> ShaderMaterial:
	return S.worn("conc_steel", Color(0.14, 0.14, 0.14), 0.75, 0.45, {"rust": 0.75, "scale": 2.0})

# The Style sliders. Keys: tone, warm, grime, wet, cracks, streaks, forms, bumps.
static func restyle(values: Dictionary) -> void:
	style = values
	for m: ShaderMaterial in _mats.values():
		for k: String in values:
			_apply(m, k, values[k])

static func _apply(m: ShaderMaterial, key: String, value: Variant) -> void:
	if key == "tone":
		var shade: float = m.get_meta("shade", 1.0)
		var c := TINT * (float(value) * shade)
		m.set_shader_parameter("tint", Color(c.r, c.g, c.b))
	elif key == "forms":
		m.set_shader_parameter("forms", float(value) * float(m.get_meta("forms", 1.0)))
	else:
		m.set_shader_parameter(key, value)

# The ground rectangles a placed piece fills, in its parent's x and z, for level.walls.
# At odd angles it comes back as a run of small squares along the piece.
static func rects(n: Node3D) -> Array[Rect2]:
	var found: Array[Rect2] = []
	var size: Vector2 = n.get_meta("size")
	var parts: Array = n.get_meta("rects", [Rect2(-size / 2.0, size)])
	var at := Vector2(n.position.x, n.position.z)
	var turn := -n.rotation.y
	var square := absf(fposmod(turn + PI / 4, PI / 2) - PI / 4) < 0.02
	for r: Rect2 in parts:
		var mid := at + r.get_center().rotated(turn)
		if square:
			var s := r.size if absf(cos(turn)) > 0.7 else Vector2(r.size.y, r.size.x)
			found.append(Rect2(mid - s / 2.0, s))
		else:
			var count := maxi(1, ceili(r.size.x / r.size.y))
			for i in count:
				var c := mid + Vector2(-r.size.x / 2.0 + r.size.x / count * (i + 0.5), 0).rotated(turn)
				found.append(Rect2(c - Vector2.ONE * r.size.y / 2.0, Vector2.ONE * r.size.y))
	return found

# ---------------- shapes ----------------

# A flat polygon (x, y) pushed out along z, with its two faces chamfered. Flat shaded, so the
# edges stay crisp and catch the light.
static func extrude(poly: PackedVector2Array, depth: float, bevel := 0.04) -> ArrayMesh:
	var key := "%s|%.3f|%.3f" % [poly, depth, bevel]
	if _meshes.has(key):
		return _meshes[key]
	var p := poly.duplicate()
	if Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	var count := p.size()
	bevel = minf(bevel, depth * 0.3)
	var inner := PackedVector2Array()
	for i in count:
		var a := (p[i] - p[(i - 1 + count) % count]).normalized()
		var b := (p[(i + 1) % count] - p[i]).normalized()
		var na := Vector2(-a.y, a.x)
		var nb := Vector2(-b.y, b.x)
		var mid := (na + nb).normalized()
		inner.append(p[i] + mid * (bevel / maxf(0.5, mid.dot(na))))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front := depth / 2.0
	var side := front - bevel
	var tris := Geometry2D.triangulate_polygon(inner)
	if tris.is_empty():
		inner = p
		side = front
		tris = Geometry2D.triangulate_polygon(inner)
	for s in [1.0, -1.0]:
		for i in range(0, tris.size(), 3):
			var t: Array = [inner[tris[i]], inner[tris[i + 1]], inner[tris[i + 2]]]
			_tri(st, Vector3(t[0].x, t[0].y, front * s), Vector3(t[1].x, t[1].y, front * s), Vector3(t[2].x, t[2].y, front * s), Vector3(0, 0, s))
	for i in count:
		var j := (i + 1) % count
		var edge := (p[j] - p[i]).normalized()
		var out := Vector3(edge.y, -edge.x, 0)
		_quad(st, Vector3(p[i].x, p[i].y, -side), Vector3(p[j].x, p[j].y, -side), Vector3(p[j].x, p[j].y, side), Vector3(p[i].x, p[i].y, side), out)
		if side < front:
			for s in [1.0, -1.0]:
				_quad(st, Vector3(p[i].x, p[i].y, side * s), Vector3(p[j].x, p[j].y, side * s), Vector3(inner[j].x, inner[j].y, front * s), Vector3(inner[i].x, inner[i].y, front * s), out + Vector3(0, 0, s))
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.0000001:
		return
	if n.dot(out) < 0.0:
		var keep := b
		b = c
		c = keep
		n = -n
	st.set_normal(n.normalized())
	for v in [a, b, c]:
		st.add_vertex(v)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	_tri(st, a, b, c, out)
	_tri(st, a, c, d, out)

static func _node(parent: Node, mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

# A chamfered box.
static func box(parent: Node, size: Vector3, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, bevel := 0.04) -> MeshInstance3D:
	var h := Vector2(size.x, size.y) / 2.0
	var k := minf(bevel, minf(h.x, h.y) * 0.5)
	var poly := PackedVector2Array([Vector2(-h.x + k, -h.y), Vector2(h.x - k, -h.y), Vector2(h.x, -h.y + k), Vector2(h.x, h.y - k),
		Vector2(h.x - k, h.y), Vector2(-h.x + k, h.y), Vector2(-h.x, h.y - k), Vector2(-h.x, -h.y + k)])
	return _node(parent, extrude(poly, size.z, k), m, pos, rot)

# An upright prism from a ground plan.
static func prism(parent: Node, plan: PackedVector2Array, y0: float, y1: float, m: Material, bevel := 0.05) -> MeshInstance3D:
	return _node(parent, extrude(plan, y1 - y0, bevel), m, Vector3(0, (y0 + y1) / 2.0, 0), Vector3(-PI / 2, 0, 0))

static func _octagon(w: float, d: float, cut: float) -> PackedVector2Array:
	var x := w / 2.0
	var z := d / 2.0
	return PackedVector2Array([Vector2(-x + cut, -z), Vector2(x - cut, -z), Vector2(x, -z + cut), Vector2(x, z - cut), Vector2(x - cut, z), Vector2(-x + cut, z), Vector2(-x, z - cut), Vector2(-x, -z + cut)])

static func _ring(r: float, sides: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in sides:
		p.append(Vector2.from_angle(i * TAU / sides) * r)
	return p

# A lump of broken concrete, 1 across.
static func lump(kind: int) -> ArrayMesh:
	var key := "lump%d" % kind
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + kind
	var pts: Array[Vector3] = []
	for y in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			for x in [-1.0, 1.0]:
				pts.append(Vector3(x * rng.randf_range(0.22, 0.5), y * rng.randf_range(0.15, 0.4), z * rng.randf_range(0.22, 0.5)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		var c: Vector3 = (pts[f[0]] + pts[f[1]] + pts[f[2]] + pts[f[3]]) / 4.0
		_quad(st, pts[f[0]], pts[f[1]], pts[f[2]], pts[f[3]], c)
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh

# Broken lumps scattered round a spot, bigger in the middle. One draw call a shape.
static func strew(parent: Node, at: Vector3, spread: float, count: int, size: float, seed_ := 1, m: Material = null) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var spots := [[], [], []]
	for i in count:
		var far := pow(rng.randf(), 0.8)
		var off := Vector2.from_angle(rng.randf() * TAU) * far * spread
		var big := size * rng.randf_range(0.35, 1.0) * (1.25 - far * 0.7)
		var turned := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))).scaled(Vector3.ONE * big)
		spots[i % 3].append(Transform3D(turned, at + Vector3(off.x, big * 0.22, off.y)))
	if solid_strew:
		for k in 3:
			for t: Transform3D in spots[k]:
				_node(parent, lump(k), m if m else mat(0.92)).transform = t
		return
	for k in 3:
		if spots[k].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = lump(k)
		mm.instance_count = spots[k].size()
		for i in spots[k].size():
			mm.set_instance_transform(i, spots[k][i])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m if m else mat(0.9, 0.0)
		parent.add_child(n)

# A bent, rusty reinforcing bar sticking out of a break.
static func bar(parent: Node, from: Vector3, lean: Vector3, long: float, seed_ := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var at := from
	var dir := lean.normalized()
	for i in 3:
		var step := long / 3.0
		var next := at + dir * step
		var tube := CylinderMesh.new()
		tube.top_radius = 0.018
		tube.bottom_radius = 0.018
		tube.height = step + 0.015
		tube.radial_segments = 5
		tube.rings = 0
		var n := _node(parent, tube, rebar(), (at + next) / 2.0)
		var side := dir.cross(Vector3.UP) if absf(dir.y) < 0.98 else Vector3.RIGHT
		side = side.normalized()
		n.basis = Basis(side, dir, side.cross(dir).normalized())
		at = next
		dir = (dir + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.55, 0.2), rng.randf_range(-0.6, 0.6))).normalized()

# The torn top edge of something that broke, left to right.
static func _torn(half: float, high: float, bite: float, steps: int, seed_: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var p := PackedVector2Array([Vector2(-half, 0), Vector2(half, 0)])
	var lean := rng.randf_range(-0.5, 0.5)
	for i in steps + 1:
		var f := 1.0 - float(i) / steps
		var y := high - bite * (rng.randf() * 0.7 + 0.5 * absf(f - 0.5 - lean))
		p.append(Vector2(lerpf(-half, half, f), maxf(0.25, y)))
	return p

# ---------------- for maps built out of rectangles ----------------

# A stretch of wall filling a ground rectangle, with a capping and, if tall, a kerb.
static func wall_block(parent: Node, r: Rect2, high: float, shade := 1.0) -> void:
	var c := r.get_center()
	box(parent, Vector3(r.size.x, high, r.size.y), mat(shade), Vector3(c.x, high / 2.0, c.y), Vector3.ZERO, 0.03)
	box(parent, Vector3(r.size.x + 0.1, 0.16, r.size.y + 0.1), mat(1.12, 0.0), Vector3(c.x, high + 0.04, c.y), Vector3.ZERO, 0.05)
	if high > 1.0:
		box(parent, Vector3(r.size.x + 0.16, 0.3, r.size.y + 0.16), mat(0.8, 0.0), Vector3(c.x, 0.15, c.y), Vector3.ZERO, 0.07)

# One floor slab filling a ground rectangle, its top at ground level, with an open joint round it.
static func floor_slab(parent: Node, r: Rect2, shade := 1.0) -> void:
	var c := r.get_center()
	box(parent, Vector3(r.size.x - 0.035, 0.3, r.size.y - 0.035), mat(shade, 0.0), Vector3(c.x, -0.15, c.y), Vector3.ZERO, 0.025)

# ---------------- the pieces ----------------

static func piece(kind: String, parent: Node, at: Vector3, turn := 0.0, o := {}) -> Node3D:
	var n := Node3D.new()
	n.name = kind
	n.position = at
	n.rotation.y = deg_to_rad(turn)
	parent.add_child(n)
	var seed_: int = o.get("seed", absi(int(at.x * 13.0 + at.z * 57.0)) + 3)
	var size := Vector2.ONE
	match kind:
		"pillar":
			var w: float = o.get("wide", 1.0)
			var h: float = o.get("high", 3.6)
			prism(n, _octagon(w, w, w * 0.14), 0.22, h - 0.4, mat(1.0), 0.03)
			prism(n, _octagon(w * 1.3, w * 1.3, w * 0.12), 0.0, 0.24, mat(0.82, 0.0), 0.06)
			prism(n, _octagon(w * 1.14, w * 1.14, w * 0.1), h - 0.46, h - 0.24, mat(0.9, 0.0))
			prism(n, _octagon(w * 1.34, w * 1.34, w * 0.1), h - 0.26, h, mat(1.08, 0.0), 0.06)
			size = Vector2.ONE * w * 1.2
		"pillar_round":
			var w: float = o.get("wide", 1.1)
			var h: float = o.get("high", 3.6)
			prism(n, _ring(w / 2.0, 18), 0.2, h - 0.25, mat(1.0, 0.0), 0.03)
			prism(n, _octagon(w * 1.25, w * 1.25, w * 0.2), 0.0, 0.22, mat(0.82, 0.0), 0.06)
			prism(n, _octagon(w * 1.25, w * 1.25, w * 0.2), h - 0.27, h, mat(1.05, 0.0), 0.06)
			for y in [0.55, h - 0.7]:
				prism(n, _ring(w / 2.0 + 0.035, 18), y, y + 0.12, steel(), 0.015)
			size = Vector2.ONE * w * 1.15
		"pillar_broken":
			var w: float = o.get("wide", 1.0)
			var h: float = o.get("high", 1.9)
			_node(n, extrude(_torn(w / 2.0, h, h * 0.4, 5, seed_), w, 0.05), mat(1.0))
			prism(n, _octagon(w * 1.3, w * 1.3, w * 0.12), 0.0, 0.24, mat(0.82, 0.0), 0.06)
			for i in 6:
				var x := (i % 3 - 1) * w * 0.34
				var z := (-1.0 if i < 3 else 1.0) * w * 0.32
				bar(n, Vector3(x, h * 0.55, z), Vector3(x * 0.5, 1.0, z * 0.5), h * 0.55 + (i % 2) * 0.25, seed_ + i)
			strew(n, Vector3.ZERO, w * 1.5, 16, 0.36, seed_)
			size = Vector2.ONE * w * 1.2
		"wall":
			var long: float = o.get("long", 4.0)
			var h: float = o.get("high", 3.2)
			var t: float = o.get("thick", 0.6)
			box(n, Vector3(long - 0.015, h - 0.42, t), mat(o.get("shade", 1.0)), Vector3(0, (h - 0.42) / 2.0 + 0.22, 0))
			box(n, Vector3(long, 0.26, t + 0.16), mat(0.8, 0.0), Vector3(0, 0.13, 0), Vector3.ZERO, 0.07)
			box(n, Vector3(long - 0.03, 0.22, t + 0.14), mat(1.12, 0.0), Vector3(0, h - 0.11, 0), Vector3.ZERO, 0.06)
			size = Vector2(long, t + 0.16)
		"wall_broken":
			var long: float = o.get("long", 4.0)
			var h: float = o.get("high", 2.4)
			var t: float = o.get("thick", 0.6)
			_node(n, extrude(_torn(long / 2.0, h, h * 0.55, maxi(5, int(long * 2.5)), seed_), t, 0.05), mat(1.0))
			box(n, Vector3(long, 0.26, t + 0.16), mat(0.8, 0.0), Vector3(0, 0.13, 0), Vector3.ZERO, 0.07)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_
			for i in int(long * 1.6):
				var x := rng.randf_range(-long / 2.0 + 0.2, long / 2.0 - 0.2)
				bar(n, Vector3(x, h * 0.3, rng.randf_range(-0.15, 0.15)), Vector3(rng.randf_range(-0.3, 0.3), 1.0, 0), h * 0.45 + rng.randf() * h * 0.35, seed_ + i)
			for s in [-1.0, 1.0]:
				strew(n, Vector3(0, 0, s * (t * 0.5 + 0.35)), 0.7, 9, 0.34, seed_ + int(s) + 5)
			size = Vector2(long, t + 0.16)
		"corner":
			var long: float = o.get("long", 3.0)
			var h: float = o.get("high", 3.2)
			var t: float = o.get("thick", 0.6)
			piece("wall", n, Vector3(t / 2.0, 0, -long / 2.0 + t / 2.0), 0.0, {"long": long - t, "high": h, "thick": t})
			piece("wall", n, Vector3(-long / 2.0 + t / 2.0, 0, t / 2.0), 90.0, {"long": long - t, "high": h, "thick": t})
			prism(n, _octagon(t + 0.24, t + 0.24, 0.1), 0.0, h + 0.08, mat(0.9, 0.0)).position += Vector3(-long / 2.0 + t / 2.0, 0, -long / 2.0 + t / 2.0)
			size = Vector2(long, long)
		"doorway":
			var long: float = o.get("long", 5.0)
			var h: float = o.get("high", 3.4)
			var gap: float = o.get("gap", 2.6)
			var t: float = o.get("thick", 0.7)
			var side := (long - gap) / 2.0
			for s in [-1.0, 1.0]:
				var x: float = s * (gap + side) / 2.0
				box(n, Vector3(side, h - 0.5, t), mat(1.0), Vector3(x, (h - 0.5) / 2.0, 0))
				box(n, Vector3(0.34, h - 0.5, t + 0.2), mat(0.86, 0.0), Vector3(s * (gap / 2.0 + 0.17), (h - 0.5) / 2.0, 0), Vector3.ZERO, 0.08)
				box(n, Vector3(0.09, 1.1, t + 0.24), steel(), Vector3(s * (gap / 2.0 + 0.03), 0.6, 0))
			box(n, Vector3(long, 0.5, t + 0.24), mat(1.1, 0.0), Vector3(0, h - 0.25, 0), Vector3.ZERO, 0.09)
			size = Vector2(long, t + 0.2)
		"buttress":
			var w: float = o.get("wide", 0.8)
			var h: float = o.get("high", 3.0)
			var d: float = o.get("deep", 1.1)
			var poly := PackedVector2Array([Vector2(-d / 2.0, 0), Vector2(d / 2.0, 0), Vector2(d / 2.0, 0.35), Vector2(-d / 2.0 + 0.35, h), Vector2(-d / 2.0, h)])
			_node(n, extrude(poly, w, 0.06), mat(0.9, 0.0), Vector3.ZERO, Vector3(0, -PI / 2, 0))
			size = Vector2(w, d)
		"ramp":
			var long: float = o.get("long", 3.0)
			var h: float = o.get("high", 1.0)
			var w: float = o.get("wide", 2.0)
			_node(n, extrude(PackedVector2Array([Vector2(-long / 2.0, 0), Vector2(long / 2.0, 0), Vector2(long / 2.0, h), Vector2(-long / 2.0, 0.08)]), w, 0.05), mat(0.95, 0.0))
			size = Vector2(long, w)
		"barrier":
			var long: float = o.get("long", 2.4)
			var poly := PackedVector2Array([Vector2(-0.38, 0), Vector2(0.38, 0), Vector2(0.38, 0.18), Vector2(0.18, 0.42), Vector2(0.13, 1.05), Vector2(-0.13, 1.05), Vector2(-0.18, 0.42), Vector2(-0.38, 0.18)])
			_node(n, extrude(poly, long - 0.03, 0.05), mat(1.1, 0.0), Vector3.ZERO, Vector3(0, PI / 2, 0))
			size = Vector2(long, 0.76)
		"block":
			var long: float = o.get("long", 1.5)
			box(n, Vector3(long, 0.72, 0.75), mat(1.0, 0.0), Vector3(0, 0.36, 0), Vector3.ZERO, 0.07)
			for x in [-long * 0.28, long * 0.28]:
				for d in [[-0.08, 0.0], [0.08, 0.0]]:
					box(n, Vector3(0.035, 0.14, 0.035), rebar(), Vector3(x + d[0], 0.76, 0))
				box(n, Vector3(0.2, 0.035, 0.035), rebar(), Vector3(x, 0.83, 0))
			size = Vector2(long, 0.75)
		"blocks":
			var long: float = o.get("long", 1.5)
			box(n, Vector3(long, 0.68, 0.75), mat(0.9, 0.0), Vector3(-long * 0.52, 0.34, 0), Vector3(0, 0.03, 0), 0.07)
			box(n, Vector3(long, 0.68, 0.75), mat(1.05, 0.0), Vector3(long * 0.52, 0.34, 0.04), Vector3(0, -0.05, 0), 0.07)
			box(n, Vector3(long, 0.68, 0.75), mat(1.0, 0.0), Vector3(0.06, 1.02, -0.02), Vector3(0, 0.09, 0.006), 0.07)
			size = Vector2(long * 2.05, 0.8)
		"steps":
			var w: float = o.get("wide", 2.0)
			var h: float = o.get("high", 0.9)
			var d: float = o.get("deep", 1.5)
			for i in 4:
				var high := h * (i + 1) / 4.0
				box(n, Vector3(w, high, d / 4.0 + 0.02), mat(1.0 + (i % 2) * 0.08, 0.0), Vector3(0, high / 2.0, d / 2.0 - d / 4.0 * (i + 0.5)))
			size = Vector2(w, d)
		"slab":
			var long: float = o.get("long", 4.0)
			var w: float = o.get("wide", 4.0)
			box(n, Vector3(long - 0.03, 0.3, w - 0.03), mat(o.get("shade", 1.0), 0.0), Vector3(0, -0.15 + o.get("lift", 0.0), 0), Vector3.ZERO, 0.025)
			size = Vector2(long, w)
		"slab_cracked":
			var long: float = o.get("long", 4.0)
			var w: float = o.get("wide", 4.0)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_
			var x := long / 2.0 - 0.015
			var z := w / 2.0 - 0.015
			# Three pieces parted along two wandering cracks from a point near the middle.
			var mid := Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
			var a := Vector2(-x, rng.randf_range(-1.0, 1.0))
			var b := Vector2(x, rng.randf_range(-1.0, 1.0))
			var c := Vector2(rng.randf_range(-1.0, 1.0), z)
			var kink := func(p: Vector2, q: Vector2) -> Vector2: return p.lerp(q, 0.5) + (q - p).orthogonal().normalized() * rng.randf_range(-0.2, 0.2)
			var am: Vector2 = kink.call(a, mid)
			var bm: Vector2 = kink.call(b, mid)
			var cm: Vector2 = kink.call(c, mid)
			for poly in [[Vector2(-x, -z), Vector2(x, -z), b, bm, mid, am, a], [a, am, mid, cm, c, Vector2(-x, z)], [mid, bm, b, Vector2(x, z), c, cm]]:
				var part := PackedVector2Array()
				var centre := Vector2.ZERO
				for q: Vector2 in poly:
					centre += q / poly.size()
				for q: Vector2 in poly:
					part.append(q.move_toward(centre, 0.035))
				var drop := rng.randf_range(-0.045, 0.0)
				# The ground plan is turned over by the turn upright, so flip z going in.
				var flipped := PackedVector2Array()
				for q in part:
					flipped.append(Vector2(q.x, -q.y))
				prism(n, flipped, -0.3 + drop, drop, mat(rng.randf_range(0.88, 1.05), 0.0), 0.02)
			box(n, Vector3(long, 0.05, w), mat(0.25, 0.0), Vector3(0, -0.34, 0))
			size = Vector2(long, w)
		"beam":
			var long: float = o.get("long", 8.0)
			var h: float = o.get("high", 4.0)
			box(n, Vector3(long, 0.5, 0.55), mat(0.95, 0.0), Vector3(0, h, 0), Vector3.ZERO, 0.07)
			for i in int(long / 2.0):
				box(n, Vector3(0.14, 0.58, 0.62), steel(), Vector3(-long / 2.0 + 1.0 + i * 2.0, h, 0))
			size = Vector2(long, 0.6)
		"pipe":
			var long: float = o.get("long", 3.0)
			var w: float = o.get("wide", 1.3)
			var outer := _ring(w / 2.0, 16)
			var inner := _ring(w / 2.0 - 0.14, 16)
			# Two halves, so each is a plain polygon with no hole in it.
			for half in 2:
				var poly := PackedVector2Array()
				for i in 9:
					poly.append(outer[(half * 8 + i) % 16])
				for i in 9:
					poly.append(inner[(half * 8 + 8 - i) % 16])
				_node(n, extrude(poly, long, 0.02), mat(0.9, 0.0), Vector3(0, w / 2.0, 0), Vector3(0, PI / 2, 0))
			size = Vector2(long, w)
		"fallen":
			var long: float = o.get("long", 3.4)
			var w: float = o.get("wide", 2.4)
			var lean := atan2(0.95, long)
			box(n, Vector3(long, 0.28, w), mat(0.95, 0.0), Vector3(0, 0.62, 0), Vector3(0.05, 0, lean), 0.05)
			strew(n, Vector3(long * 0.3, 0, 0), w * 0.55, 18, 0.75, seed_)
			strew(n, Vector3(-long * 0.4, 0, 0), w * 0.6, 12, 0.3, seed_ + 1)
			for i in 4:
				bar(n, Vector3(long * 0.47, 1.1, (i - 1.5) * w * 0.24), Vector3(1.0, 0.3, 0), 0.7, seed_ + i)
			size = Vector2(long, w)
		"rubble":
			var w: float = o.get("wide", 2.0)
			strew(n, Vector3.ZERO, w / 2.0, int(w * 14), w * 0.3, seed_)
			strew(n, Vector3.ZERO, w * 0.85, int(w * 14), 0.16, seed_ + 1)
			for i in 3:
				bar(n, Vector3((i - 1) * w * 0.18, 0.1, 0), Vector3(i - 1.0, 0.7, 0.4 - i * 0.3), 0.7, seed_ + i)
			size = Vector2(w * 0.7, w * 0.7)
		"wall_angle":
			var long: float = o.get("long", 4.0)
			var h: float = o.get("high", 3.2)
			var t: float = o.get("thick", 0.6)
			box(n, Vector3(long, h - 0.2, t), mat(0.97), Vector3(0, (h - 0.2) / 2.0, 0))
			box(n, Vector3(long, 0.2, t + 0.12), mat(1.1, 0.0), Vector3(0, h - 0.1, 0), Vector3.ZERO, 0.05)
			for x in [-long / 2.0, long / 2.0]:
				prism(n, _octagon(t + 0.22, t + 0.22, (t + 0.22) * 0.29), 0.0, h + 0.1, mat(0.86, 0.0)).position += Vector3(x, 0, 0)
			size = Vector2(long + t, t + 0.22)
		"gantry":
			var long: float = o.get("long", 6.0)
			var h: float = o.get("high", 3.8)
			for x in [-long / 2.0, long / 2.0]:
				box(n, Vector3(0.7, 0.5, 0.7), mat(0.85, 0.0), Vector3(x, 0.25, 0), Vector3.ZERO, 0.08)
				box(n, Vector3(0.22, h - 0.4, 0.22), steel(), Vector3(x, 0.45 + (h - 0.4) / 2.0, 0))
			# An I beam: two flanges and a web.
			for y in [h, h + 0.34]:
				box(n, Vector3(long + 0.4, 0.06, 0.34), steel(), Vector3(0, y, 0), Vector3.ZERO, 0.01)
			box(n, Vector3(long + 0.4, 0.3, 0.06), steel(), Vector3(0, h + 0.17, 0), Vector3.ZERO, 0.01)
			var hang := long * 0.14
			box(n, Vector3(0.42, 0.24, 0.42), steel(), Vector3(hang, h - 0.15, 0))
			for i in 11:
				box(n, Vector3(0.09, 0.14, 0.035), steel(), Vector3(hang, h - 0.32 - i * 0.12, 0), Vector3(0, (i % 2) * PI / 2, 0), 0.015)
			for d in [[0.0, 0.0, 0.08, 0.3], [0.09, -0.17, 0.26, 0.08], [0.2, -0.07, 0.08, 0.16]]:
				box(n, Vector3(d[2], d[3], 0.08), steel(), Vector3(hang + d[0], h - 1.72 + d[1], 0), Vector3.ZERO, 0.02)
			# Only the feet are solid.
			n.set_meta("rects", [Rect2(-long / 2.0 - 0.35, -0.35, 0.7, 0.7), Rect2(long / 2.0 - 0.35, -0.35, 0.7, 0.7)])
			size = Vector2(long + 0.7, 0.7)
		"conveyor":
			var long: float = o.get("long", 5.0)
			for x in [-long / 2.0 + 0.4, 0.0, long / 2.0 - 0.4]:
				box(n, Vector3(0.45, 0.5, 1.0), mat(0.86, 0.0), Vector3(x, 0.25, 0), Vector3.ZERO, 0.07)
			for z in [-0.56, 0.56]:
				box(n, Vector3(long, 0.24, 0.09), steel(), Vector3(0, 0.66, z), Vector3.ZERO, 0.02)
			var roller := CylinderMesh.new()
			roller.top_radius = 0.085
			roller.bottom_radius = 0.085
			roller.height = 1.05
			roller.radial_segments = 8
			roller.rings = 0
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_
			for i in int(long / 0.24):
				# A few rollers have dropped out.
				if rng.randf() < 0.12:
					continue
				_node(n, roller, steel(), Vector3(-long / 2.0 + 0.16 + i * 0.24, 0.68, 0), Vector3(PI / 2, 0, 0))
			size = Vector2(long, 1.22)
		"great_pillar":
			var w: float = o.get("wide", 3.2)
			var h: float = o.get("high", 5.0)
			prism(n, _octagon(w * 1.25, w * 1.25, w * 0.36), 0.0, 0.34, mat(0.8, 0.0), 0.08)
			prism(n, _octagon(w, w, w * 0.29), 0.34, h - 0.7, mat(1.0), 0.04)
			prism(n, _octagon(w * 1.1, w * 1.1, w * 0.32), h * 0.46, h * 0.46 + 0.3, mat(0.88, 0.0), 0.06)
			prism(n, _octagon(w * 1.16, w * 1.16, w * 0.34), h - 0.72, h - 0.34, mat(0.9, 0.0), 0.08)
			prism(n, _octagon(w * 1.3, w * 1.3, w * 0.38), h - 0.36, h, mat(1.08, 0.0), 0.1)
			for i in 4:
				var holder := Node3D.new()
				holder.rotation.y = i * PI / 2.0
				n.add_child(holder)
				# A sloped foot on each face, and a cable tray climbing above it.
				var foot := PackedVector2Array([Vector2(0, 0), Vector2(0.75, 0), Vector2(0.75, 0.3), Vector2(0.12, 2.0), Vector2(0, 2.0)])
				_node(holder, extrude(foot, w * 0.28, 0.06), mat(0.9, 0.0), Vector3(0, 0, w * 0.48), Vector3(0, -PI / 2, 0))
				for x in [-0.14, 0.14]:
					box(holder, Vector3(0.05, h - 2.7, 0.09), steel(), Vector3(x, 2.0 + (h - 2.7) / 2.0, w * 0.52), Vector3.ZERO, 0.01)
				for k in int((h - 2.7) / 0.3):
					box(holder, Vector3(0.32, 0.035, 0.035), steel(), Vector3(0, 2.15 + k * 0.3, w * 0.52), Vector3.ZERO, 0.008)
			size = Vector2.ONE * w * 1.2
		"door_frame":
			var gap: float = o.get("gap", 3.0)
			var h: float = o.get("high", 3.2)
			var t: float = o.get("thick", 1.1)
			for s in [-1.0, 1.0]:
				box(n, Vector3(0.6, h, t), mat(0.86, 0.0), Vector3(s * (gap / 2.0 + 0.3), h / 2.0, 0), Vector3.ZERO, 0.12)
				box(n, Vector3(0.07, h - 0.3, t * 0.55), steel(), Vector3(s * (gap / 2.0 - 0.01), (h - 0.3) / 2.0, 0), Vector3.ZERO, 0.01)
				box(n, Vector3(0.74, 0.34, t + 0.16), mat(0.75, 0.0), Vector3(s * (gap / 2.0 + 0.3), 0.17, 0), Vector3.ZERO, 0.08)
			box(n, Vector3(gap + 1.5, 0.5, t + 0.12), mat(1.08, 0.0), Vector3(0, h + 0.22, 0), Vector3.ZERO, 0.13)
			box(n, Vector3(0.7, 0.22, t + 0.2), steel(), Vector3(0, h + 0.2, 0))
			# Only the two posts are solid; walk through the middle.
			n.set_meta("rects", [Rect2(-gap / 2.0 - 0.6, -t / 2.0, 0.6, t), Rect2(gap / 2.0, -t / 2.0, 0.6, t)])
			size = Vector2(gap + 1.2, t)
		"pilaster":
			var w: float = o.get("wide", 0.7)
			var h: float = o.get("high", 3.2)
			var d: float = o.get("deep", 0.35)
			box(n, Vector3(w, h, d), mat(0.94), Vector3(0, h / 2.0, 0), Vector3.ZERO, 0.08)
			box(n, Vector3(w + 0.2, 0.3, d + 0.14), mat(0.8, 0.0), Vector3(0, 0.15, 0), Vector3.ZERO, 0.08)
			box(n, Vector3(w + 0.16, 0.2, d + 0.12), mat(1.08, 0.0), Vector3(0, h + 0.05, 0), Vector3.ZERO, 0.06)
			size = Vector2(w + 0.2, d + 0.14)
		"plinth":
			var long: float = o.get("long", 2.6)
			var w: float = o.get("wide", 1.8)
			box(n, Vector3(long, 0.3, w), mat(0.9, 0.0), Vector3(0, 0.15, 0), Vector3.ZERO, 0.07)
			box(n, Vector3(long - 0.4, 0.12, w - 0.4), mat(0.75, 0.0), Vector3(0, 0.36, 0))
			for x in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					box(n, Vector3(0.22, 0.03, 0.22), steel(), Vector3(x * (long / 2.0 - 0.34), 0.43, z * (w / 2.0 - 0.34)))
					box(n, Vector3(0.07, 0.16, 0.07), rebar(), Vector3(x * (long / 2.0 - 0.34), 0.5, z * (w / 2.0 - 0.34)))
			size = Vector2(long, w)
		"wall_breach":
			var long: float = o.get("long", 5.0)
			var h: float = o.get("high", 3.2)
			var t: float = o.get("thick", 0.6)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_
			var half := long / 2.0
			var hole := minf(1.1, half - 0.6)
			# One outline: up the left stub, round a ragged hole, and down the right.
			var poly := PackedVector2Array([Vector2(-half, 0), Vector2(-hole * 0.5, 0), Vector2(-hole * 0.8, h * 0.18), Vector2(-hole * 0.55, h * 0.24), Vector2(-hole, h * 0.46),
				Vector2(-hole * 0.72, h * 0.6), Vector2(-hole * 0.35, h * 0.64), Vector2(-hole * 0.1, h * 0.76), Vector2(hole * 0.3, h * 0.66), Vector2(hole * 0.75, h * 0.7),
				Vector2(hole * 0.68, h * 0.5), Vector2(hole, h * 0.34), Vector2(hole * 0.62, h * 0.2), Vector2(hole * 0.7, 0), Vector2(half, 0), Vector2(half, h), Vector2(-half, h)])
			_node(n, extrude(poly, t, 0.04), mat(1.0))
			box(n, Vector3(long, 0.22, t + 0.14), mat(1.12, 0.0), Vector3(0, h + 0.08, 0), Vector3.ZERO, 0.06)
			for i in 4:
				bar(n, Vector3(-hole * 0.7 + i * 0.12, h * (0.22 + i * 0.11), 0), Vector3(1.0, rng.randf_range(-0.2, 0.2), 0), hole * rng.randf_range(0.6, 1.3), seed_ + i)
			for s in [-1.0, 1.0]:
				strew(n, Vector3(0, 0, s * (t * 0.5 + 0.4)), 0.9, 14, 0.4, seed_ + int(s) + 9)
			# The hole is too low and strewn to walk through: both stubs and the gap stay solid.
			size = Vector2(long, t + 0.14)
		"arch":
			var gap: float = o.get("gap", 2.8)
			var h: float = o.get("high", 3.6)
			var t: float = o.get("thick", 0.8)
			var r := gap / 2.0
			var spring := h - r - 0.45
			var poly := PackedVector2Array([Vector2(-r - 0.7, 0), Vector2(-r, 0)])
			for i in 11:
				var a := PI - PI * i / 10.0
				poly.append(Vector2(cos(a) * r, spring + sin(a) * r))
			poly.append_array([Vector2(r, 0), Vector2(r + 0.7, 0), Vector2(r + 0.7, h), Vector2(-r - 0.7, h)])
			_node(n, extrude(poly, t, 0.05), mat(1.0))
			for s in [-1.0, 1.0]:
				box(n, Vector3(0.84, 0.3, t + 0.18), mat(0.8, 0.0), Vector3(s * (r + 0.35), 0.15, 0), Vector3.ZERO, 0.08)
				box(n, Vector3(0.76, 0.16, t + 0.12), mat(0.88, 0.0), Vector3(s * (r + 0.33), spring, 0), Vector3.ZERO, 0.04)
			box(n, Vector3(gap + 1.6, 0.26, t + 0.16), mat(1.12, 0.0), Vector3(0, h + 0.1, 0), Vector3.ZERO, 0.07)
			n.set_meta("rects", [Rect2(-r - 0.7, -t / 2.0, 0.7, t), Rect2(r, -t / 2.0, 0.7, t)])
			size = Vector2(gap + 1.4, t)
		"pillar_ribbed":
			var w: float = o.get("wide", 1.0)
			var h: float = o.get("high", 3.6)
			for z in [-w * 0.38, w * 0.38]:
				box(n, Vector3(w, h - 0.5, w * 0.24), mat(1.0), Vector3(0, h / 2.0, z), Vector3.ZERO, 0.04)
			box(n, Vector3(w * 0.34, h - 0.5, w * 0.6), mat(0.9, 0.0), Vector3(0, h / 2.0, 0))
			prism(n, _octagon(w * 1.3, w * 1.3, w * 0.12), 0.0, 0.26, mat(0.82, 0.0), 0.06)
			prism(n, _octagon(w * 1.3, w * 1.3, w * 0.12), h - 0.26, h, mat(1.08, 0.0), 0.06)
			for y in [h * 0.3, h * 0.68]:
				box(n, Vector3(w + 0.07, 0.11, w + 0.07), steel(), Vector3(0, y, 0), Vector3.ZERO, 0.012)
			size = Vector2.ONE * w * 1.2
		"slab_stack":
			var long: float = o.get("long", 2.6)
			var w: float = o.get("wide", 1.5)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_
			var timber: Material = S.worn("timber", Color(0.16, 0.1, 0.06), 0.0, 0.9, {"grime": 0.8, "rust": 0.0, "grain_line": 0.9, "scale": 1.6})
			var y := 0.0
			for i in 3:
				for x in [-long * 0.3, long * 0.3]:
					box(n, Vector3(0.14, 0.11, w * 0.96), timber, Vector3(x + rng.randf_range(-0.06, 0.06), y + 0.055, 0), Vector3.ZERO, 0.012)
				box(n, Vector3(long, 0.2, w), mat(0.9 + i * 0.08, 0.0), Vector3(rng.randf_range(-0.09, 0.09), y + 0.21, rng.randf_range(-0.07, 0.07)), Vector3(0, rng.randf_range(-0.06, 0.06), 0), 0.035)
				y += 0.31
			size = Vector2(long + 0.1, w + 0.1)
		"teeth":
			var long: float = o.get("long", 3.6)
			var count := maxi(2, roundi(long / 1.2))
			for i in count:
				var holder := Node3D.new()
				holder.position.x = -long / 2.0 + long / count * (i + 0.5)
				holder.rotation.y = [0.08, -0.12, 0.03, 0.15][(i + seed_) % 4]
				n.add_child(holder)
				var tooth := PackedVector2Array([Vector2(-0.46, 0), Vector2(0.46, 0), Vector2(0.17, 0.95), Vector2(-0.17, 0.95)])
				_node(holder, extrude(tooth, 0.62, 0.07), mat(1.04, 0.0))
				box(holder, Vector3(0.98, 0.14, 0.8), mat(0.82, 0.0), Vector3(0, 0.07, 0), Vector3.ZERO, 0.05)
				box(holder, Vector3(0.2, 0.05, 0.05), rebar(), Vector3(0, 0.99, 0))
			size = Vector2(long, 0.8)
		"parapet":
			var long: float = o.get("long", 3.0)
			var count := maxi(1, roundi(long / 1.0))
			var w := long / count
			for i in count:
				var x := -long / 2.0 + w * (i + 0.5)
				box(n, Vector3(w - 0.02, 0.62, 0.42), mat(1.0, 0.0), Vector3(x, 0.43, 0), Vector3.ZERO, 0.03)
				box(n, Vector3(w - 0.03, 0.14, 0.58), mat(1.12, 0.0), Vector3(x, 0.81, 0), Vector3.ZERO, 0.05)
				# Two short feet leave a slot under the middle for water.
				for s in [-0.33, 0.33]:
					box(n, Vector3(w * 0.3, 0.13, 0.5), mat(0.8, 0.0), Vector3(x + s * w, 0.065, 0), Vector3.ZERO, 0.02)
			size = Vector2(long, 0.58)
		_:
			push_error("No concrete piece called " + kind)
	n.set_meta("size", size)
	return n
