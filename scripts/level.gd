extends Node3D
# A small test arena: a dead machine hall that something fleshy is growing into.
# Collision is flat: walls are rectangles on the ground plane.
const B := preload("res://scripts/build.gd")
const HALF := Vector2(19.0, 14.0)

var walls: Array[Rect2] = []
var pulsers: Array = []
var flickers: Array = []
var time := 0.0

func _ready() -> void:
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = preload("res://shaders/floor.gdshader")
	# Floor in tiles, so each tile can pick its own nearby lights.
	var tile := PlaneMesh.new()
	tile.size = Vector2(6, 6)
	for x in range(-4, 4):
		for z in range(-3, 3):
			B.node(self, tile, floor_mat, Vector3(x * 6 + 3, 0, z * 6 + 3))

	var wall_mat := B.mat(Color(0.34, 0.38, 0.44), 0.15, 0.7)
	var trim := B.mat(Color(0.05, 0.2, 0.2), 0.0, 1.0, Color(0.1, 0.9, 0.85), 1.6)
	for i in range(-18, 19, 4):
		for z in [-HALF.y - 0.5, HALF.y + 0.5]:
			var h := 2.4 if z < 0 else 0.7
			B.box(self, Vector3(3.9, h, 1.0), wall_mat, Vector3(i, h / 2, z))
			if z < 0:
				B.box(self, Vector3(1.6, 0.12, 0.1), trim, Vector3(i, 1.7, z + 0.53))
	for i in range(-12, 13, 4):
		for x in [-HALF.x - 0.5, HALF.x + 0.5]:
			B.box(self, Vector3(1.0, 1.6, 3.9), wall_mat, Vector3(x, 0.8, i))

	_pillar(Vector2(-9, -5))
	_pillar(Vector2(9, 5))
	_crate(Vector2(5, -6), Vector2(3.0, 1.6))
	_crate(Vector2(-6, 6), Vector2(1.8, 2.8))
	_crate(Vector2(13, -2), Vector2(1.6, 1.6))
	_crate(Vector2(-13.5, 1), Vector2(1.6, 3.2))

	# Pipes along the back wall.
	var pipe := B.mat(Color(0.28, 0.2, 0.15), 0.7, 0.45)
	B.tube(self, 0.18, 0.18, 38.0, pipe, Vector3(0, 0.5, -HALF.y + 0.2), Vector3(0, 0, PI / 2))
	B.tube(self, 0.1, 0.1, 38.0, pipe, Vector3(0, 1.05, -HALF.y + 0.12), Vector3(0, 0, PI / 2))

	_growth(Vector2(-18, -13), 2.4)
	_growth(Vector2(18, 13), 2.0)
	_growth(Vector2(17.5, -13), 1.5)
	_growth(Vector2(-17.5, 12.5), 1.2)

	# Cool work lamps against the warm flesh glow.
	for spot in [Vector3(-9, 3.2, 4), Vector3(8, 3.2, -6), Vector3(0, 3.4, 0)]:
		var l := B.lamp(self, Color(0.25, 0.75, 1.0), 2.4, 13.0, spot)
		flickers.append({"l": l, "e": 2.4, "seed": randf() * 10.0})
	B.lamp(self, Color(1.0, 0.6, 0.25), 1.2, 8.0, Vector3(13, 2.2, -2))
	B.lamp(self, Color(1.0, 0.6, 0.25), 1.2, 8.0, Vector3(-13.5, 2.2, 1))

func _pillar(at: Vector2) -> void:
	var m := B.mat(Color(0.4, 0.42, 0.48), 0.15, 0.6)
	B.box(self, Vector3(2.0, 3.0, 2.0), m, Vector3(at.x, 1.5, at.y))
	B.box(self, Vector3(2.15, 0.14, 2.15), B.mat(Color(0.2, 0.12, 0.02), 0, 1, Color(1.0, 0.6, 0.1), 1.4), Vector3(at.x, 2.4, at.y))
	walls.append(Rect2(at - Vector2(1, 1), Vector2(2, 2)))

func _crate(at: Vector2, size: Vector2) -> void:
	var m := B.mat(Color(0.48, 0.4, 0.24), 0.1, 0.7)
	B.box(self, Vector3(size.x, 1.2, size.y), m, Vector3(at.x, 0.6, at.y))
	var band := B.mat(Color(0.1, 0.1, 0.11), 0.6, 0.4)
	B.box(self, Vector3(size.x + 0.08, 0.14, size.y + 0.08), band, Vector3(at.x, 0.95, at.y))
	B.box(self, Vector3(size.x + 0.08, 0.14, size.y + 0.08), band, Vector3(at.x, 0.25, at.y))
	walls.append(Rect2(at - size / 2, size))

func _growth(at: Vector2, size: float) -> void:
	var flesh := B.mat(Color(0.4, 0.07, 0.08), 0.0, 0.35, Color(0.5, 0.03, 0.04), 0.5)
	for i in int(size * 7):
		var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * size
		var r := randf_range(0.25, 0.75) * size * 0.55
		var s := B.ball(self, r, flesh, Vector3(at.x + off.x, r * 0.35, at.y + off.y), 0.8)
		pulsers.append({"n": s, "seed": randf() * TAU})
	for i in 5:
		var a := Vector2(-at.x, -at.y).angle() + randf_range(-0.8, 0.8)
		var prev := Vector3(at.x, 0.25, at.y)
		for j in 9:
			a += randf_range(-0.35, 0.35)
			prev += Vector3(cos(a), -0.02, sin(a)) * size * 0.28
			B.ball(self, 0.2 * size * (1.0 - j / 11.0) * 0.6, flesh, prev, 0.6)
	var l := B.lamp(self, Color(1.0, 0.12, 0.1), 2.2, 6.0 + size * 2.0, Vector3(at.x * 0.9, 1.6, at.y * 0.9))
	flickers.append({"l": l, "e": 2.2, "seed": -1.0})

func _process(delta: float) -> void:
	time += delta
	for p in pulsers:
		p.n.scale = Vector3.ONE * (1.0 + 0.07 * sin(time * 2.2 + p.seed))
	for f in flickers:
		if f.seed < 0.0:
			f.l.light_energy = f.e * (0.8 + 0.2 * sin(time * 2.2))
		else:
			var dip := 0.25 if sin(time * 1.3 + f.seed) + sin(time * 17.0 + f.seed * 3.0) > 1.75 else 1.0
			f.l.light_energy = f.e * dip

# Push a circle out of walls and the arena edge.
func resolve(p: Vector2, r: float) -> Vector2:
	p.x = clampf(p.x, -HALF.x + r, HALF.x - r)
	p.y = clampf(p.y, -HALF.y + r, HALF.y - r)
	for w in walls:
		var near := p.clamp(w.position, w.end)
		var d := p - near
		var dist := d.length()
		if dist < r:
			if dist > 0.001:
				p = near + d / dist * r
			else:
				var c := w.get_center()
				var s := p - c
				if absf(s.x) / w.size.x > absf(s.y) / w.size.y:
					p.x = c.x + signf(s.x) * (w.size.x / 2 + r)
				else:
					p.y = c.y + signf(s.y) * (w.size.y / 2 + r)
	return p

# How far along a->b (0..1) the segment first touches a wall, or 2.0 if it does not.
func ray(a: Vector2, b: Vector2) -> float:
	var best := 2.0
	var d := b - a
	var bounds: Array[Rect2] = walls.duplicate()
	for w in bounds:
		best = minf(best, _slab(a, d, w))
	if absf(b.x) > HALF.x and absf(d.x) > 0.0001:
		best = minf(best, (signf(d.x) * HALF.x - a.x) / d.x)
	if absf(b.y) > HALF.y and absf(d.y) > 0.0001:
		best = minf(best, (signf(d.y) * HALF.y - a.y) / d.y)
	return best

func _slab(a: Vector2, d: Vector2, w: Rect2) -> float:
	var t0 := 0.0
	var t1 := 1.0
	for i in 2:
		if absf(d[i]) < 0.00001:
			if a[i] < w.position[i] or a[i] > w.end[i]:
				return 2.0
		else:
			var u := (w.position[i] - a[i]) / d[i]
			var v := (w.end[i] - a[i]) / d[i]
			t0 = maxf(t0, minf(u, v))
			t1 = minf(t1, maxf(u, v))
			if t0 > t1:
				return 2.0
	return t0
