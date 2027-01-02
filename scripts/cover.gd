extends Node3D
# One breakable piece of cover, split along its length into sections that fail on their own.
# The level holds the matching rectangles for collision and asks this for damage.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const Weld := preload("res://scripts/weld.gd")
const Concrete := preload("res://scripts/concrete.gd")

# hp:     damage one section takes before it goes
# length: how long a section is
# pass:   share of a bullet's damage left after going through (0 stops it)
# bounce: shallowest hits, in degrees from the surface, that glance off
# blast:  how hard explosions hit it
# low:    you can shoot and lean over it; tall pieces are see-through glass
# thick, high, span: size of a piece placed from the sandbox
const KINDS := {
	"concrete": {"name": "Concrete", "hp": 170.0, "length": 0.5, "pass": 0.0, "bounce": 6.0, "blast": 2.6, "low": true, "thick": 0.7, "high": 1.12, "span": 3.0, "debris": Color(0.5, 0.49, 0.46), "sound": "stone", "breaks": "crumble"},
	"pillar": {"name": "Pillar", "hp": 420.0, "length": 0.9, "pass": 0.0, "bounce": 6.0, "blast": 1.6, "low": false, "thick": 0.9, "high": 2.5, "span": 0.9, "debris": Color(0.5, 0.49, 0.46), "sound": "stone", "breaks": "crumble"},
	"wood": {"name": "Wood", "hp": 48.0, "length": 0.34, "pass": 0.55, "bounce": 0.0, "blast": 3.0, "low": true, "thick": 0.5, "high": 1.08, "span": 2.72, "debris": Color(0.62, 0.4, 0.2), "sound": "wood", "breaks": "splinter"},
	"glass": {"name": "Glass", "hp": 15.0, "length": 0.6, "pass": 0.92, "bounce": 0.0, "blast": 6.0, "low": false, "thick": 0.14, "high": 1.9, "span": 3.0, "debris": Color(0.75, 1.0, 1.1), "sound": "glass_tick", "breaks": "glass"},
	"metal": {"name": "Metal", "hp": 1500.0, "length": 1.0, "pass": 0.0, "bounce": 28.0, "blast": 1.2, "low": true, "thick": 0.7, "high": 1.14, "span": 3.0, "debris": Color(0.4, 0.42, 0.47), "sound": "clank", "breaks": "boom"},
}
const MARKS_EACH := 7

static var shared := {}

var kind := "concrete"
var data: Dictionary
var at := Vector2.ZERO
var size := Vector2.ONE
# True when it runs left to right.
var wide := true
var sections: Array = []
# Indexes into the level's list of rectangles, one for each unbroken run.
var pieces: Array[int] = []
var fx: Node3D
# While it is whole it is drawn as a few joined meshes, and its blocks are hidden.
var whole: Array[MeshInstance3D] = []
# A piece of the concrete kit that breaks like cover: "pillar", "pillar_round", "wall",
# "barrier" or "block". Empty for the plain kinds. It takes its effects and sounds from kind.
var form := ""
var option := {}

# What each kit form changes, and the kind it behaves as.
const FORMS := {
	"pillar": {"kind": "pillar", "length": 9.0, "high": 3.6, "low": false},
	"pillar_round": {"kind": "pillar", "length": 9.0, "high": 3.6, "low": false},
	"wall": {"kind": "concrete", "length": 1.0, "high": 3.2, "low": false, "hp": 300.0},
	"barrier": {"kind": "concrete", "length": 0.8, "high": 1.05, "low": true},
	"block": {"kind": "concrete", "length": 0.75, "high": 0.72, "low": true, "hp": 260.0},
}

# Can this kit piece break? Only the free-standing kinds, and only when it stands square or nearly.
static func breaks(piece: String, turn: float) -> bool:
	return FORMS.has(piece) and float(T.v.style_concrete) >= 0.5 and absf(fposmod(turn + 45.0, 90.0) - 45.0) <= 12.0

static func _shared(name: String, make: Callable) -> Variant:
	if not shared.has(name):
		shared[name] = make.call()
	return shared[name]

func setup(kind_: String, at_: Vector2, size_: Vector2, form_ := "", option_ := {}) -> void:
	kind = kind_
	form = form_
	option = option_
	data = KINDS[kind].duplicate()
	if form != "":
		data.merge(FORMS[form], true)
		data.high = option.get("high", data.high)
	at = at_
	size = size_
	wide = size.x > size.y
	position = Vector3(at.x, 0, at.y)
	rotation.y = 0.0 if wide else PI / 2
	build()

func span() -> float:
	return size.x if wide else size.y

func thick() -> float:
	return size.y if wide else size.x

func build() -> void:
	for c in get_children():
		c.queue_free()
	sections.clear()
	var count := maxi(1, roundi(span() / float(data.length)))
	var step := span() / count
	for i in count:
		var holder := Node3D.new()
		holder.position.x = -span() / 2 + step * (i + 0.5)
		add_child(holder)
		var s := {"node": holder, "worn": 0.0, "gone": false, "parts": [], "marks": [], "stage": 0, "end": i == 0 or i == count - 1}
		sections.append(s)
		call("_build_" + ("kit_" + form if form != "" else kind), s, step)
	if kind == "glass":
		# The rail is left behind when the panes go.
		var rail: Material = _shared("rail", func() -> Material: return S.worn("rail", Color(0.12, 0.12, 0.12), 0.8, 0.4, {"scale": 1.5}))
		B.box(self, Vector3(span() + 0.1, 0.1, 0.24), rail, Vector3(0, 0.05, 0))
	whole = Weld.under(self, [], true)

func _loosen() -> void:
	for n in whole:
		n.queue_free()
	whole.clear()
	for s in sections:
		for p in s.parts:
			if is_instance_valid(p):
				_show(p)

# The welder hid every mesh, including those gathered under one chunk.
static func _show(n: Node) -> void:
	if n is Node3D:
		n.visible = true
	for c in n.get_children():
		_show(c)

# Broken stone and sawn wood have hard edges, unlike the rounded metal.
static func _slab(dims: Vector3) -> BoxMesh:
	return _shared("slab%s" % dims, func() -> BoxMesh:
		var mesh := BoxMesh.new()
		mesh.size = dims
		return mesh)

func _build_concrete(s: Dictionary, w: float) -> void:
	var m := Concrete.mat([1.0, 1.04, 1.08][randi() % 3], 0.0)
	var t := thick()
	# Listed in the order they fall off.
	for p in [[Vector3(w * 0.5, 0.36, t), Vector3(w * 0.25, 0.94, 0)], [Vector3(w * 0.5, 0.36, t), Vector3(-w * 0.25, 0.94, 0)], [Vector3(w, 0.4, t * 1.04), Vector3(0, 0.57, 0)], [Vector3(w, 0.38, t * 1.12), Vector3(0, 0.19, 0)]]:
		var nudge := Vector3(0, 0, randf_range(-0.012, 0.012))
		# Barely chamfered and a hair long, so whole cover reads as one casting.
		s.parts.append(Concrete.box(s.node, p[0] + Vector3(0.008, 0, 0), m, p[1] + nudge, Vector3.ZERO, 0.007))

# Tall enough to stand behind: you fight round its corners.
func _build_pillar(s: Dictionary, w: float) -> void:
	var m := Concrete.mat(0.95)
	var t := thick()
	for y in [2.2, 1.55, 0.95]:
		s.parts.append(Concrete.box(s.node, Vector3(w * 0.9, 0.645, t * 0.9), m, Vector3(randf_range(-0.01, 0.01), y, 0)))
	s.parts.append(Concrete.box(s.node, Vector3(w, 0.66, t), Concrete.mat(0.82, 0.0), Vector3(0, 0.33, 0), Vector3.ZERO, 0.07))
	for y in [0.7, 1.9]:
		s.parts.append(Concrete.box(s.node, Vector3(w * 1.02, 0.1, t * 1.02), Concrete.steel(), Vector3(0, y, 0), Vector3.ZERO, 0.015))

# ---------------- kit pieces ----------------
# Each is a few chunks listed from the top down, since the first three come away as it wears.

static func _chunk(s: Dictionary, y: float) -> Node3D:
	var c := Node3D.new()
	c.position.y = y
	s.node.add_child(c)
	s.parts.append(c)
	return c

func _build_kit_pillar(s: Dictionary, _w: float) -> void:
	var w: float = option.get("wide", 1.0)
	var h := float(data.high)
	var third := (h - 0.62) / 3.0
	for i in 3:
		var c := _chunk(s, 0.22 + third * (2.5 - i))
		Concrete.prism(c, Concrete._octagon(w, w, w * 0.14), -third / 2.0, third / 2.0, Concrete.mat(1.0), 0.03)
		if i == 0:
			Concrete.prism(c, Concrete._octagon(w * 1.14, w * 1.14, w * 0.1), third / 2.0 - 0.06, third / 2.0 + 0.16, Concrete.mat(0.9, 0.0))
			Concrete.prism(c, Concrete._octagon(w * 1.34, w * 1.34, w * 0.1), third / 2.0 + 0.14, third / 2.0 + 0.4, Concrete.mat(1.08, 0.0), 0.06)
	Concrete.prism(_chunk(s, 0.0), Concrete._octagon(w * 1.3, w * 1.3, w * 0.12), 0.0, 0.24, Concrete.mat(0.82, 0.0), 0.06)

func _build_kit_pillar_round(s: Dictionary, _w: float) -> void:
	var w: float = option.get("wide", 1.1)
	var h := float(data.high)
	var third := (h - 0.47) / 3.0
	for i in 3:
		var c := _chunk(s, 0.2 + third * (2.5 - i))
		Concrete.prism(c, Concrete._ring(w / 2.0, 18), -third / 2.0, third / 2.0, Concrete.mat(1.0, 0.0), 0.02)
		if i != 1:
			Concrete.prism(c, Concrete._ring(w / 2.0 + 0.035, 18), -0.06, 0.06, Concrete.steel(), 0.015)
		if i == 0:
			Concrete.prism(c, Concrete._octagon(w * 1.25, w * 1.25, w * 0.2), third / 2.0, third / 2.0 + 0.27, Concrete.mat(1.05, 0.0), 0.06)
	Concrete.prism(_chunk(s, 0.0), Concrete._octagon(w * 1.25, w * 1.25, w * 0.2), 0.0, 0.22, Concrete.mat(0.82, 0.0), 0.06)

func _build_kit_wall(s: Dictionary, w: float) -> void:
	var h := float(data.high)
	var t: float = option.get("thick", 0.6)
	var third := (h - 0.42) / 3.0
	for i in 3:
		var c := _chunk(s, 0.22 + third * (2.5 - i))
		Concrete.box(c, Vector3(w + 0.008, third + 0.008, t), Concrete.mat(1.0), Vector3.ZERO, Vector3.ZERO, 0.006)
		if i == 0:
			Concrete.box(c, Vector3(w + 0.004, 0.22, t + 0.14), Concrete.mat(1.12, 0.0), Vector3(0, third / 2.0 + 0.09, 0), Vector3.ZERO, 0.02)
	Concrete.box(_chunk(s, 0.13), Vector3(w + 0.004, 0.26, t + 0.16), Concrete.mat(0.8, 0.0), Vector3.ZERO, Vector3.ZERO, 0.02)

func _build_kit_barrier(s: Dictionary, w: float) -> void:
	# The road-barrier outline, cut across into four courses.
	for course: Array in [[0.72, 1.05, 0.147, 0.13], [0.42, 0.72, 0.18, 0.147], [0.18, 0.42, 0.38, 0.18], [0.0, 0.18, 0.38, 0.38]]:
		var mid: float = (course[0] + course[1]) / 2.0
		var low: float = course[0] - mid
		var high: float = course[1] - mid
		var poly := PackedVector2Array([Vector2(-course[2], low), Vector2(course[2], low), Vector2(course[3], high), Vector2(-course[3], high)])
		Concrete._node(_chunk(s, mid), Concrete.extrude(poly, w + 0.006, 0.012), Concrete.mat(1.08, 0.0), Vector3.ZERO, Vector3(0, PI / 2, 0))

func _build_kit_block(s: Dictionary, w: float) -> void:
	var t := thick()
	var m := Concrete.mat(1.0, 0.0)
	for x in [0.25, -0.25]:
		Concrete.box(_chunk(s, 0.54), Vector3(w * 0.5 + 0.006, 0.36, t), m, Vector3(w * x, 0, 0), Vector3.ZERO, 0.02)
	for x in [0.25, -0.25]:
		Concrete.box(_chunk(s, 0.18), Vector3(w * 0.5 + 0.006, 0.36, t), m, Vector3(w * x, 0, 0), Vector3.ZERO, 0.02)

# Where a chunk came away the break is ragged, with its steel showing, not a clean course.
func _torn_top(s: Dictionary, y: float) -> void:
	if s.has("torn") and is_instance_valid(s.torn):
		s.torn.queue_free()
	var crown := Node3D.new()
	crown.position.y = y - 0.06
	s.node.add_child(crown)
	s.torn = crown
	var w := span() / sections.size()
	var t: float = minf(thick(), option.get("thick", thick()))
	if form.begins_with("pillar"):
		w = minf(w, t) * 0.74
		t = w
	var seed_ := randi()
	# Broken lumps still sitting on the break.
	for i in 7:
		var lump := Concrete._node(crown, Concrete.lump(i % 3), Concrete.mat(1.0, 0.0), Vector3(randf_range(-0.42, 0.42) * w, 0.1, randf_range(-0.36, 0.36) * t),
			Vector3(randf_range(-0.6, 0.6), randf() * TAU, randf_range(-0.6, 0.6)))
		lump.scale = Vector3.ONE * minf(w, t) * randf_range(0.3, 0.62)
	var rise: float = 0.16 if bool(data.low) else 0.36
	Concrete._node(crown, Concrete.extrude(Concrete._torn(w / 2.0, rise, rise * 0.75, 6, seed_), t * 0.86, 0.02), Concrete.mat(1.08, 0.0))
	for i in 3:
		var x := (i - 1) * w * 0.28
		Concrete.bar(crown, Vector3(x, 0.05, randf_range(-0.25, 0.25) * t), Vector3(x * 0.6, 1.0, randf_range(-0.3, 0.3)), rise + randf_range(0.1, 0.3), seed_ + i)

# What is left standing of a kit piece: a ragged butt, low enough to walk over, and its steel.
func _stump(s: Dictionary, w: float, d3: Vector3) -> void:
	var t: float = minf(thick(), option.get("thick", thick()))
	var seed_ := randi()
	var wide_ := minf(w, t * 1.3) if form.begins_with("pillar") else w
	Concrete._node(s.node, Concrete.extrude(Concrete._torn(wide_ / 2.0, 0.46, 0.3, 6, seed_), t * 0.9, 0.03), Concrete.mat(0.92))
	for i in 4:
		var x := (i / 3.0 - 0.5) * wide_ * 0.7
		Concrete.bar(s.node, Vector3(x, 0.15, randf_range(-0.2, 0.2) * t), Vector3(d3.x * 0.4 + x * 0.3, 1.0, d3.z * 0.4), randf_range(0.25, 0.65), seed_ + i)

func _build_wood(s: Dictionary, w: float) -> void:
	var tone := randi() % 3
	var m: Material = _shared("wood%d" % tone, func() -> Material: return S.worn("wood%d" % tone, Color(0.34, 0.2, 0.11) * (0.8 + tone * 0.2), 0.0, 0.85, {"grime": 0.7, "rust": 0.0, "scuffs": 0.5, "grain_line": 0.9, "bumps": 0.5, "scale": 1.6}))
	var rail: Material = _shared("wood_rail", func() -> Material: return S.worn("wood_rail", Color(0.11, 0.065, 0.035), 0.0, 0.9, {"rust": 0.0, "scale": 1.5}))
	var t := thick()
	for side in [-1.0, 1.0]:
		var h := 1.02 + (randi() % 3) * 0.05
		var plank := B.node(s.node, _slab(Vector3(w * 0.94, h, 0.08)), m, Vector3(0, h / 2, (t / 2 - 0.05) * side), Vector3(0, 0, randf_range(-0.02, 0.02)))
		s.parts.append(plank)
	for y in [0.3, 0.85]:
		s.parts.append(B.box(s.node, Vector3(w, 0.13, t - 0.16), rail, Vector3(0, y, 0)))

func _build_glass(s: Dictionary, w: float) -> void:
	var m: Material = _shared("glass", func() -> Material:
		var g := B.mat(Color(0.3, 0.5, 0.55, 0.1), 0.1, 0.24, Color(0.05, 0.2, 0.24), 0.15)
		# A lamp under the floor showed in it as a blinding ball.
		g.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		return g)
	var frame: Material = _shared("frame", func() -> Material: return B.mat(Color(0.3, 0.55, 0.6, 0.75), 0.2, 0.2, Color(0.2, 0.6, 0.65), 0.35))
	var pane := B.box(s.node, Vector3(w * 0.97, data.high, 0.06), m, Vector3(0, float(data.high) / 2 + 0.06, 0))
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.parts.append(pane)
	# A lit top edge, so the pane can be seen from above.
	var edge := B.box(s.node, Vector3(w * 0.97, 0.035, 0.07), frame, Vector3(0, float(data.high) + 0.07, 0))
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.parts.append(edge)

func _build_metal(s: Dictionary, w: float) -> void:
	var plate: Material = _shared("plate", func() -> Material: return S.worn("plate", Color(0.36, 0.37, 0.37), 0.6, 0.42, {"grime": 0.7, "rust": 0.75, "scuffs": 1.0, "scale": 1.5}))
	var dark: Material = _shared("dark", func() -> Material: return S.worn("dark", Color(0.17, 0.17, 0.17), 0.6, 0.4, {"grime": 0.6, "rust": 0.5, "scuffs": 1.0, "scale": 1.5}))
	var mark: Material = _shared("mark", func() -> Material: return S.worn("mark", Color(0.62, 0.36, 0.05), 0.0, 0.75, {"grime": 0.8, "scuffs": 1.0, "scale": 2.5}))
	var t := thick()
	s.parts.append(B.box(s.node, Vector3(w * 0.985, 1.05, t), plate, Vector3(0, 0.55, 0)))
	s.parts.append(B.box(s.node, Vector3(w, 0.16, t + 0.14), dark, Vector3(0, 1.08, 0)))
	s.parts.append(B.box(s.node, Vector3(w, 0.2, t + 0.1), dark, Vector3(0, 0.1, 0)))
	# Ribs, a recessed panel, and on some sections a live readout.
	for side in [-1.0, 1.0]:
		for x in [-0.36, 0.36]:
			s.parts.append(B.box(s.node, Vector3(0.09, 0.78, 0.07), dark, Vector3(w * x, 0.6, (t / 2 + 0.03) * side)))
		s.parts.append(B.box(s.node, Vector3(w * 0.5, 0.34, 0.03), dark, Vector3(0, 0.62, (t / 2 + 0.01) * side)))
	if not s.end:
		var screen: Material = _shared("readout", func() -> Material:
			var g := B.mat(Color(0.05, 0.03, 0.01), 0.0, 0.3, Color(1.0, 0.5, 0.12), 1.7)
			g.emission_texture = S.SCREEN
			g.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			return g)
		var quad: Mesh = _shared("readout_quad", func() -> Mesh:
			var q := PlaneMesh.new()
			q.size = Vector2(0.42, 0.28)
			return q)
		s.parts.append(B.node(s.node, quad, screen, Vector3(0, 1.166, 0)))
	if s.end:
		s.parts.append(B.box(s.node, Vector3(0.14, 0.05, t + 0.16), mark, Vector3(0, 1.18, 0)))

# The unbroken runs, as [from, to] along the length.
func runs() -> Array:
	var found := []
	var step := span() / sections.size()
	var from := -1
	for i in sections.size() + 1:
		var whole: bool = i < sections.size() and not sections[i].gone
		if whole and from < 0:
			from = i
		elif not whole and from >= 0:
			found.append([-span() / 2 + from * step, -span() / 2 + i * step])
			from = -1
	return found

# PI / 2 about Y turns local +X to world -Z.
func along(p: Vector2) -> float:
	return p.x - at.x if wide else at.y - p.y

func rect(run: Array) -> Rect2:
	var t := thick()
	if wide:
		return Rect2(at.x + run[0], at.y - t / 2, run[1] - run[0], t)
	return Rect2(at.x - t / 2, at.y - run[1], t, run[1] - run[0])

# A bullet strikes at p. Returns true if a section broke.
func strike(p: Vector2, damage: float, dir: Vector2, normal: Vector2) -> bool:
	var step := span() / sections.size()
	var i := clampi(int((along(p) + span() / 2) / step), 0, sections.size() - 1)
	if sections[i].gone:
		# On the seam beside a broken section.
		var best := 99.0
		for j in sections.size():
			if not sections[j].gone and absf(j + 0.5 - (along(p) + span() / 2) / step) < best:
				best = absf(j + 0.5 - (along(p) + span() / 2) / step)
				i = j
		if best > 90.0:
			return false
	_mark(sections[i], p, normal)
	return _wear(sections[i], damage, dir)

func blast(centre: Vector2, radius: float, damage: float) -> bool:
	var broke := false
	var step := span() / sections.size()
	for i in sections.size():
		var s: Dictionary = sections[i]
		if s.gone:
			continue
		var x := -span() / 2 + step * (i + 0.5)
		var p := at + (Vector2(x, 0) if wide else Vector2(0, -x))
		var d := p.distance_to(centre)
		if d < radius:
			var hit := damage * float(data.blast) * float(T.v.blast_cover) * (1.0 - 0.6 * d / radius)
			broke = _wear(s, hit, (p - centre).normalized()) or broke
	return broke

func _wear(s: Dictionary, damage: float, dir: Vector2) -> bool:
	s.worn += damage / (float(data.hp) * maxf(float(T.v["tough_" + kind]), 0.01))
	# The first block goes at a quarter worn.
	if s.worn > 0.25 and whole.size():
		_loosen()
	var where: Vector3 = s.node.global_position
	var d3 := Vector3(dir.x, 0, dir.y)
	# How violent: a single shot is nothing, a blast or a slam throws it.
	var hard := clampf(damage / 250.0, 0.0, 1.0)
	if s.worn >= 1.0:
		_break(s, where, d3, hard)
		return true
	match kind:
		"concrete", "pillar":
			# Lose blocks from the top as it wears.
			while s.stage < 3 and s.worn > float(s.stage + 1) / 4.0:
				var part: Node3D = s.parts[s.stage]
				var size := _crush(part, d3 * (2.0 + hard * 3.0))
				fx.debris(part.global_position, d3, data.debris, 5, 4.5, 0.9)
				fx.concrete_dust(part.global_position, d3, size, 0.75)
				fx.sfx.play("crumble", -8.0, 1.3, 0.1, 60)
				_drop_marks(s, part.position.y - 0.25)
				part.queue_free()
				s.stage += 1
				if form != "":
					_torn_top(s, (part.position.y + s.parts[s.stage].position.y) / 2.0)
		"wood":
			if s.stage == 0 and s.worn > 0.5:
				s.stage = 1
				_drop_marks(s)
				s.parts[2].queue_free()
				s.node.rotation = Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.14, 0.14))
				fx.debris(where + Vector3.UP * 0.8, d3, data.debris, 3, 4.0, 0.9, 4.0)
				fx.shards.splinters(where + Vector3.UP * 0.8, d3, int(16 * float(T.v.debris)), data.debris, 4.5)
		"metal":
			if s.stage == 0 and s.worn > 0.5:
				s.stage = 1
				_drop_marks(s)
				s.node.rotation.x = 0.1 * (-1.0 if randf() < 0.5 else 1.0)
	return false

func _break(s: Dictionary, where: Vector3, d3: Vector3, hard := 0.5) -> void:
	s.gone = true
	s.node.rotation = Vector3.ZERO
	if s.has("torn") and is_instance_valid(s.torn):
		s.torn.queue_free()
	var stone := kind == "concrete" or kind == "pillar"
	for p in s.parts:
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			if stone:
				_crush(p, d3 * (1.5 + hard * 4.5))
			p.queue_free()
	_drop_marks(s)
	var mid := where + Vector3.UP * 0.6
	get_tree().call_group("props", "crumble", kind, where, d3, span() / sections.size())
	match kind:
		"concrete", "pillar":
			fx.debris(mid, d3, data.debris, 12, 6.0, 1.2)
			fx.crumble(mid, d3)
			var wide_ := maxf(span() / sections.size(), thick())
			fx.concrete_dust(mid + Vector3.UP * (0.5 if kind == "pillar" else 0.0), d3, wide_ * (1.7 if kind == "pillar" else 1.1), 1.0 + hard * 0.5)
			if form != "":
				_stump(s, span() / sections.size(), s.node.global_basis.inverse() * d3)
			# What stays where it stood, too low to hide behind.
			Concrete.strew(s.node, Vector3.ZERO, 0.7, 10, 0.26, randi())
		"wood":
			fx.debris(mid, d3, data.debris, 7, 6.5, 1.1, 5.0)
			fx.shards.splinters(mid, d3, int(38 * float(T.v.debris)), data.debris, 6.5)
			fx.smoke(mid, 0.9, 0.9, Color(0.35, 0.25, 0.16, 0.3))
			var m: Material = shared["wood0"]
			B.box(s.node, Vector3(0.2, 0.2, 0.09), m, Vector3(0, 0.08, thick() / 2 - 0.05), Vector3(0, 0, randf_range(-0.3, 0.3)))
			B.box(s.node, Vector3(0.09, 0.05, 0.6), m, Vector3(randf_range(-0.2, 0.2), 0.03, randf_range(-0.5, 0.5)), Vector3(0, randf() * 3, 0))
		"glass":
			fx.shards.pane(where, s.node.global_basis.x * span() / sections.size() * 0.48, float(data.high), d3, int(95 * float(T.v.debris)))
			fx.spray(mid, d3, Color(0.6, 0.9, 1.0), 10, 6.0, 1.0, 0.35)
		"metal":
			fx.debris(mid, d3, data.debris, 16, 8.0, 1.8, 1.8)
			fx.impact(mid, Vector3.UP)
	fx.sfx.play(data.breaks, -3.0 if kind != "metal" else -8.0, 1.0, 0.12, 45)

# Breaks one of its parts into real pieces that fall. Returns about how wide the part was.
func _crush(part: Node3D, push: Vector3) -> float:
	var found := _bounds(part, Transform3D.IDENTITY, AABB())
	if found.size == Vector3.ZERO:
		return 0.5
	var size := found.size
	var many := 4 + roundi(size.x * size.y * size.z * 26.0)
	fx.rubble.shatter(part.global_transform * Transform3D(Basis(), found.get_center()), size, mini(many, 16), push, 1.6 + push.length() * 0.3)
	return maxf(size.x, size.z)

static func _bounds(n: Node, at: Transform3D, box: AABB) -> AABB:
	if n is MeshInstance3D and n.mesh:
		var own: AABB = at * n.mesh.get_aabb()
		box = own if box.size == Vector3.ZERO else box.merge(own)
	for c in n.get_children():
		if c is Node3D:
			box = _bounds(c, at * c.transform, box)
	return box

# A star of cracks on glass. Holes in everything else are drawn by fx.gd.
func _mark(s: Dictionary, p: Vector2, normal: Vector2) -> void:
	if kind != "glass":
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * randf_range(0.5, 0.7)
	var m: Material = _shared("crack", func() -> Material: return B.unshaded(Color(0.85, 1.0, 1.0, 0.85), false, _crack()))
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := B.node(s.node, quad, m)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var out := Vector3(normal.x, 0, normal.y)
	n.global_position = Vector3(p.x, randf_range(0.5, 0.95), p.y) + out * 0.035
	n.global_basis = Basis.looking_at(-out) * Basis(Vector3.BACK, randf() * TAU)
	s.marks.append(n)
	if s.marks.size() > MARKS_EACH:
		s.marks.pop_front().queue_free()

func _drop_marks(s: Dictionary, above := -1.0) -> void:
	for n in s.marks:
		n.queue_free()
	s.marks.clear()
	var half := span() / sections.size() / 2 + 0.02
	var deep := thick() / 2 + 0.1
	var size := Vector3(half, 3.0, deep) if wide else Vector3(deep, 3.0, half)
	var mid: Vector3 = s.node.global_position
	fx.clear_pits(AABB(Vector3(mid.x - size.x, above, mid.z - size.z), Vector3(size.x * 2, size.y + 1, size.z * 2)))

# A star of cracks.
static func _crack() -> ImageTexture:
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for i in 11:
		var a := TAU * i / 11.0 + randf_range(-0.2, 0.2)
		var p := Vector2(48, 48)
		for j in int(randf_range(22, 46)):
			a += randf_range(-0.12, 0.12)
			p += Vector2.from_angle(a)
			img.set_pixelv(Vector2i(p.clamp(Vector2.ZERO, Vector2(95, 95))), Color(1, 1, 1, 1.0 - j / 50.0))
	for i in 60:
		var q := Vector2(48, 48) + Vector2.from_angle(randf() * TAU) * randf() * 5.0
		img.set_pixelv(Vector2i(q), Color.WHITE)
	return ImageTexture.create_from_image(img)
