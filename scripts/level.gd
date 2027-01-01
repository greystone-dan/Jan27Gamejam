extends Node3D
# A small test arena: a dead machine hall that something fleshy is growing into.
# Collision is flat: walls are rectangles on the ground plane.
const B := preload("res://scripts/build.gd")
const HALF := Vector2(19.0, 14.0)

var walls: Array[Rect2] = []
# Low cover: {"rect", "hp", "max", "node"}. It stops shots unless the shooter leans over it.
var covers: Array = []
var cables: Array = []
var fx: Node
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
	# Cover, mirrored loosely so both sides of the hall have somewhere to hide.
	for c in [[-3.5, -3.5, 3.0, 0.8], [3.5, 3.5, 3.0, 0.8], [4.0, -4.0, 0.8, 2.6], [-4.0, 4.0, 0.8, 2.6],
			[-11.5, -8.0, 0.8, 2.8], [11.5, 8.5, 0.8, 2.8], [1.0, -9.5, 2.8, 0.8], [-1.0, 9.5, 2.8, 0.8],
			[10.5, -7.0, 2.4, 0.8], [-10.5, 2.5, 2.4, 0.8], [14.0, 1.0, 0.8, 3.0], [-15.0, -3.0, 0.8, 2.4]]:
		_cover(Vector2(c[0], c[1]), Vector2(c[2], c[3]))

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
		var l := B.lamp(self, Color(0.3, 0.7, 0.95), 1.8, 10.0, spot)
		flickers.append({"l": l, "e": 1.8, "seed": randf() * 10.0, "beam": _beam(spot, Color(0.25, 0.6, 0.9, 0.09))})
	B.lamp(self, Color(1.0, 0.5, 0.15), 1.1, 7.0, Vector3(13, 2.0, -2))
	B.lamp(self, Color(1.0, 0.5, 0.15), 1.1, 7.0, Vector3(-13.5, 2.0, 1))
	_beam(Vector3(13, 3.0, -2), Color(1.0, 0.5, 0.15, 0.06))
	_beam(Vector3(-13.5, 3.0, 1), Color(1.0, 0.5, 0.15, 0.06))

	for at in [Vector3(-9, 2.6, -5), Vector3(7, 2.4, -11), Vector3(-14, 2.4, 8), Vector3(9, 2.6, 5)]:
		B.tube(self, 0.035, 0.035, 1.6, B.mat(Color(0.03, 0.03, 0.03)), at + Vector3(0, 0.8, 0.0), Vector3(0, 0, 0.15), 6)
		cables.append({"p": at, "wait": randf_range(0.5, 4.0)})

	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = noise
	floor_mat.set_shader_parameter("grime_tex", tex)
	for layer in [[0.35, 0.2, 1.0], [1.25, 0.11, -0.7]]:
		var fog := ShaderMaterial.new()
		fog.shader = preload("res://shaders/fog.gdshader")
		fog.set_shader_parameter("noise_tex", tex)
		fog.set_shader_parameter("density", layer[1])
		fog.set_shader_parameter("drift", layer[2])
		fog.render_priority = 1
		var sheet := PlaneMesh.new()
		sheet.size = Vector2(6, 6)
		for x in range(-4, 4):
			for z in range(-3, 3):
				var f := B.node(self, sheet, fog, Vector3(x * 6 + 3, layer[0], z * 6 + 3))
				f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# A faint cone of lit air under a lamp.
func _beam(top: Vector3, color: Color) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/beam.gdshader")
	m.set_shader_parameter("tint", color)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.15
	cone.bottom_radius = 2.3
	cone.height = top.y
	cone.cap_top = false
	cone.cap_bottom = false
	var n := B.node(self, cone, m, Vector3(top.x, top.y / 2, top.z))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _pillar(at: Vector2) -> void:
	var m := B.mat(Color(0.4, 0.42, 0.48), 0.15, 0.6)
	B.box(self, Vector3(2.0, 3.0, 2.0), m, Vector3(at.x, 1.5, at.y))
	B.box(self, Vector3(2.15, 0.14, 2.15), B.mat(Color(0.2, 0.12, 0.02), 0, 1, Color(1.0, 0.6, 0.1), 1.4), Vector3(at.x, 2.4, at.y))
	walls.append(Rect2(at - Vector2(1, 1), Vector2(2, 2)))

func _cover(at: Vector2, size: Vector2) -> void:
	var n := Node3D.new()
	n.position = Vector3(at.x, 0, at.y)
	add_child(n)
	var m := B.mat(Color(0.46, 0.48, 0.5), 0.2, 0.55)
	var dark := B.mat(Color(0.08, 0.085, 0.09), 0.5, 0.45)
	var stripe := B.mat(Color(0.2, 0.12, 0.01), 0.0, 1.0, Color(1.0, 0.55, 0.08), 0.9)
	var along := size.x >= size.y
	var length := size.x if along else size.y
	var count := int(ceil(length / 0.9))
	for i in count:
		var off := -length / 2 + length / count * (i + 0.5)
		var seg := Vector3(length / count - 0.05, 0.85, size.y) if along else Vector3(size.x, 0.85, length / count - 0.05)
		B.box(n, seg, m, Vector3(off, 0.43, 0) if along else Vector3(0, 0.43, off))
	B.box(n, Vector3(size.x + 0.1, 0.16, size.y + 0.1), dark, Vector3(0, 0.08, 0))
	B.box(n, Vector3(size.x * 0.96, 0.09, size.y * 0.6), dark, Vector3(0, 0.9, 0))
	B.box(n, Vector3(size.x * 0.7, 0.03, 0.08) if along else Vector3(0.08, 0.03, size.y * 0.7), stripe, Vector3(0, 0.955, 0))
	covers.append({"rect": Rect2(at - size / 2, size), "hp": 260.0, "max": 260.0, "node": n})

func chip(c: Dictionary, amount: float) -> void:
	if c.hp <= 0.0:
		return
	c.hp -= amount
	var n: Node3D = c.node
	var at := n.position + Vector3(0, 0.6, 0)
	if c.hp <= 0.0:
		covers.erase(c)
		fx.gibs(at, Vector3.ZERO, Color(0.25, 0.27, 0.3), 26, 7.0)
		fx.spray(at, Vector3.UP, Color(1.0, 0.65, 0.2), 40, 11.0, 1.5, 0.6)
		fx.smoke(at, 2.6, 2.5)
		fx.mark(at, Color(0.01, 0.01, 0.01, 0.75), 3.0)
		fx.sfx.play("boom", -8.0, 1.4)
		n.queue_free()
	else:
		var k: float = 0.6 + 0.4 * c.hp / c.max
		n.scale.y = k

# Index of the cover a unit is pressed against, or an empty dictionary.
func cover_near(p: Vector2, reach := 1.15) -> Dictionary:
	var best := {}
	var best_d := reach
	for c in covers:
		var r: Rect2 = c.rect
		var d := p.distance_to(p.clamp(r.position, r.end))
		if d < best_d:
			best_d = d
			best = c
	return best

# First thing a segment hits: {"t": 0..1 or 2.0, "cover": Dictionary}. "skip" is leaned over.
func trace(a: Vector2, b: Vector2, skip: Dictionary) -> Dictionary:
	var best := ray(a, b)
	var hit := {}
	for c in covers:
		if is_same(c, skip):
			continue
		var t := _slab(a, b - a, c.rect)
		if t < best:
			best = t
			hit = c
	return {"t": best, "cover": hit}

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
			f.beam.visible = dip > 0.5
	for c in cables:
		c.wait -= delta
		if c.wait <= 0.0:
			c.wait = randf_range(0.08, 0.2) if randf() < 0.55 else randf_range(1.5, 5.0)
			fx.spray(c.p, Vector3.DOWN, Color(0.7, 0.85, 1.0), 14, 5.0, 1.0, 0.7)
			fx.light(c.p, Color(0.5, 0.7, 1.0), 2.5, 6.0, 0.1)

# Push a circle out of walls and the arena edge.
func resolve(p: Vector2, r: float) -> Vector2:
	p.x = clampf(p.x, -HALF.x + r, HALF.x - r)
	p.y = clampf(p.y, -HALF.y + r, HALF.y - r)
	var solid: Array[Rect2] = walls.duplicate()
	for c in covers:
		solid.append(c.rect)
	for w in solid:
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
	for w in walls:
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
