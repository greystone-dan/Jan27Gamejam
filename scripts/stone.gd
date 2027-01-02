extends Node3D
# A piece of the concrete kit that can be broken, whatever its shape or angle: shots and blows bite
# bits out of it, and when it has had enough it all comes apart into fragments. The level holds its
# rectangles for collision, and treats it like cover (see cover.gd, which splits straight walls).
const C := preload("res://scripts/concrete.gd")
const T := preload("res://scripts/tune.gd")
const Weld := preload("res://scripts/weld.gd")

# Floors, the overhead beam, door frames, steel gear and the great pillar stay as they are.
const KINDS := ["pillar", "pillar_round", "pillar_broken", "pillar_ribbed", "wall", "wall_broken", "wall_breach", "wall_angle", "corner", "doorway",
	"arch", "buttress", "ramp", "barrier", "block", "blocks", "steps", "pipe", "fallen", "slab_stack", "teeth", "parapet"]
const LOW := ["barrier", "block", "steps", "ramp", "pipe", "wall_broken", "slab_stack", "teeth", "parapet"]

# What level.gd and the others read off a piece of cover.
var kind := "concrete"
var data := {"high": 1.1, "low": true}
var pieces: Array[int] = []
var fx: Node3D
var gone := false
var worn := 0.0

var _made: Array = []
var _rects: Array[Rect2] = []
var _hp := 200.0
var _chips := 0
var _whole: Array = []

static func takes(piece: String) -> bool:
	return KINDS.has(piece) and float(T.v.style_concrete) >= 0.5

# clip, if given, trims the floor it takes up.
func setup(piece: String, at: Vector2, turn := 0.0, options := {}, clip := Rect2()) -> void:
	_made = [piece, at, turn, options, clip]
	kind = "pillar" if piece.begins_with("pillar") else "concrete"
	build()

func build() -> void:
	for c in get_children():
		c.queue_free()
	gone = false
	worn = 0.0
	_chips = 0
	var n := C.piece(_made[0], self, Vector3(_made[1].x, 0, _made[1].y), _made[2], _made[3])
	var box := _bounds()
	data = {"high": maxf(0.5, box.end.y), "low": LOW.has(_made[0])}
	_rects.clear()
	var area := 0.0
	for r: Rect2 in C.rects(n):
		var cut: Rect2 = r if _made[4] == Rect2() else r.intersection(_made[4])
		if cut.has_area():
			_rects.append(cut)
			area += cut.get_area()
	# Bigger pieces take more, but nothing takes all day.
	_hp = clampf(150.0 + area * float(data.high) * 110.0, 170.0, 520.0)
	_whole = Weld.under(self, [], true)

func runs() -> Array:
	return [] if gone else _rects

# Called by level.gd: its rectangles are all there or all gone.
func match_walls(level: Node) -> void:
	if pieces.is_empty():
		for r in _rects:
			pieces.append(level.walls.size())
			level.walls.append(r)
			level.low.append(data.low)
			level.owners.append(self)
	for k in pieces.size():
		level.walls[pieces[k]] = level.GONE if gone or k >= _rects.size() else _rects[k]

# A bullet or a blow at p. Returns true if that finished it.
func strike(p: Vector2, damage: float, dir: Vector2, _normal: Vector2) -> bool:
	if gone:
		return false
	var at := Vector3(p.x, randf_range(0.4, float(data.high) * 0.8), p.y)
	return _wear(damage, Vector3(dir.x, 0, dir.y), at)

func blast(centre: Vector2, radius: float, damage: float) -> bool:
	if gone:
		return false
	var near := centre
	var d := INF
	for r in _rects:
		var q := centre.clamp(r.position, r.end)
		if centre.distance_to(q) < d:
			d = centre.distance_to(q)
			near = q
	if d >= radius:
		return false
	var way := (near - centre).normalized()
	var hit := damage * 2.4 * float(T.v.blast_cover) * (1.0 - 0.6 * d / radius)
	return _wear(hit, Vector3(way.x, 0, way.y), Vector3(near.x, float(data.high) * 0.5, near.y))

func _wear(damage: float, d3: Vector3, at: Vector3) -> bool:
	worn += damage / (_hp * maxf(float(T.v["tough_" + kind]), 0.01))
	var hard := clampf(damage / 250.0, 0.0, 1.0)
	if worn >= 1.0:
		_break(d3, hard)
		return true
	# Twice on the way it loses a good mouthful where it was hit.
	while _chips < 2 and worn > (_chips + 1) / 3.0:
		_chips += 1
		var out := -d3 if d3 != Vector3.ZERO else Vector3.FORWARD
		var bite := Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)), at + out * 0.2)
		fx.rubble.shatter(bite, Vector3(0.42, 0.34, 0.24), 7, out * 2.0 + Vector3.UP, 1.4)
		fx.concrete_dust(at + out * 0.2, out, 0.6, 0.7)
		fx.debris(at, out, Color(0.5, 0.49, 0.46), 6, 4.5, 0.8)
		fx.sfx.play("crumble", -8.0, 1.3, 0.1, 60)
	return false

func _break(d3: Vector3, hard: float) -> void:
	gone = true
	# The biggest meshes become falling pieces; anything tiny just goes.
	var parts: Array = []
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not _whole.has(m) and m.mesh and not m.is_queued_for_deletion():
			var s := m.mesh.get_aabb().size * m.global_basis.get_scale()
			if s.x * s.y * s.z > 0.012:
				parts.append([s.x * s.y * s.z, m, s])
	parts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var box := _bounds()
	var mid := box.get_center()
	var budget := 80
	for i in mini(parts.size(), 16):
		var m: MeshInstance3D = parts[i][1]
		var size: Vector3 = parts[i][2]
		var many := mini(4 + roundi(parts[i][0] * 12.0), mini(16, budget))
		if many < 3:
			break
		budget -= many
		var basis_ := m.global_basis.orthonormalized()
		var where := m.global_transform * m.mesh.get_aabb().get_center()
		fx.rubble.shatter(Transform3D(basis_, where), size, many, d3 * (1.5 + hard * 4.5), 1.6 + hard * 2.0)
	for c in get_children():
		c.queue_free()
	_whole.clear()
	var wide_ := clampf(maxf(box.size.x, box.size.z), 0.8, 3.0)
	fx.clear_pits(box.grow(0.15))
	fx.crumble(mid, d3)
	fx.concrete_dust(mid, d3, wide_, 1.0 + hard * 0.5)
	if box.size.x + box.size.z > 3.0:
		for side in [-0.3, 0.3]:
			fx.concrete_dust(mid + Vector3(box.size.x * side, -mid.y * 0.4, box.size.z * side), d3, wide_ * 0.6, 0.7)
	# Lumps and grit where it stood, too low to hide behind.
	for r in _rects:
		var heap := Node3D.new()
		heap.position = Vector3(r.get_center().x, 0, r.get_center().y)
		add_child(heap)
		C.strew(heap, Vector3.ZERO, clampf(maxf(r.size.x, r.size.y) * 0.5, 0.4, 1.4), 9, 0.24, randi())
	fx.sfx.play("crumble", -3.0, 0.85, 0.12, 45)

func _bounds() -> AABB:
	var out := AABB()
	var started := false
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if m.mesh and not m.is_queued_for_deletion():
			var b := m.global_transform * m.mesh.get_aabb()
			out = out.merge(b) if started else b
			started = true
	return out
