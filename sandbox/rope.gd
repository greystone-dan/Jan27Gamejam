extends RefCounted
# Rope made of points joined by links, stepped many small times a frame.
# The first `count` points are the line from the hand. A lasso adds a ring of points on its end.

enum {SEG, RING, BEND, SPOKE, TAIL}
const TAIL_LENGTH := 0.65

var p := PackedVector3Array()
var q := PackedVector3Array() # where each point was one step ago
var w := PackedFloat32Array() # how easily each is moved: 1 normal, small is heavy, 0 pinned
var count := 28
var ring := 0
var balls := 0 # weights on short tails, for the bolas
var seg := 0.1 # rest length of a line link
var ring_r := 0.8
var shape := 0.0 # how strongly the lasso loop holds itself open

# The feel, set from a preset.
var gravity := 17.0
var drag := 0.6
var bend := 0.5 # 0 = folds like string, 0.95 = springy cable
var grip := 0.25 # friction on floor and walls
var steps := 10
var h := 1.0 / 600.0

var _a := PackedInt32Array()
var _b := PackedInt32Array()
var _k := PackedInt32Array()

func lay(at: Vector3, points: int, loop: int, head_weight: float, weights := 0) -> void:
	count = points
	ring = loop
	balls = weights
	p.resize(count + ring + balls)
	w.resize(count + ring + balls)
	for i in count + ring + balls:
		p[i] = at + Vector3(sin(i * 0.9) * 0.08, -0.01 * i, cos(i * 0.9) * 0.08)
		w[i] = 1.0
	q = p.duplicate()
	if ring == 0:
		w[count - 1] = head_weight
	# The loop is the heavy end of a lasso, so it leads the line.
	for i in ring:
		w[count + i] = 0.25
	for i in balls:
		w[count + ring + i] = head_weight
	_a.clear()
	_b.clear()
	_k.clear()
	for i in count - 1:
		_link(i, i + 1, SEG)
	for i in count - 2:
		_link(i, i + 2, BEND)
	for i in ring:
		_link(count + i, count + (i + 1) % ring, RING)
		_link(count + i, count + (i + 2) % ring, BEND)
		if i < ring / 2:
			_link(count + i, count + i + ring / 2, SPOKE)
	if ring:
		_link(count - 1, count, SEG)
	for i in balls:
		_link(count - 1, count + ring + i, TAIL)

func _link(a: int, b: int, kind: int) -> void:
	_a.append(a)
	_b.append(b)
	_k.append(kind)

func head() -> int:
	return count - 1

func ring_centre() -> Vector3:
	var c := Vector3.ZERO
	for i in ring:
		c += p[count + i]
	return c / maxi(1, ring)

func velocity(i: int) -> Vector3:
	return (p[i] - q[i]) / h

func push(i: int, v: Vector3) -> void:
	q[i] = p[i] - v * h

# Move a point part of the way to a spot, as the hand would. `delta` is the frame time, so
# the speed it picks up is the speed it really moved at, whatever the frame rate.
func lead(i: int, want: Vector3, t: float, delta: float) -> void:
	var move := (want - p[i]) * t
	p[i] += move
	push(i, move / maxf(delta, 0.001))

# boxes: [Rect2, top]. posts: [centre, radius, top].
func step(delta: float, hand: Vector3, boxes: Array, posts: Array) -> void:
	var was := h
	h = clampf(delta, 0.004, 0.034) / steps
	# Keep speeds the same if the frame time changed.
	if absf(h - was) > 0.00001:
		for i in p.size():
			q[i] = p[i] - (p[i] - q[i]) * (h / was)
	# Only test against things near the rope.
	var box := AABB(hand, Vector3.ZERO)
	for v in p:
		box = box.expand(v)
	box = box.grow(0.8)
	var near := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	var walls: Array = boxes.filter(func(b): return near.intersects(b[0].grow(0.1)))
	var round_: Array = posts.filter(func(c): return near.grow(c[1]).has_point(c[0]))
	var keep := exp(-drag * h)
	var fall := Vector3(0, -gravity * h * h, 0)
	var sag := bend * 0.98
	for s in steps:
		for i in range(1, p.size()):
			if w[i] == 0.0:
				continue
			var now := p[i]
			# Heavy points feel less air. Nothing goes faster than 40 m/s.
			p[i] = now + ((now - q[i]) * lerpf(1.0, keep, minf(1.0, w[i]))).limit_length(40.0 * h) + fall
			q[i] = now
		p[0] = hand
		for n in _a.size():
			var a := _a[n]
			var b := _b[n]
			var kind := _k[n]
			var d := p[b] - p[a]
			var far := d.length()
			if far < 0.0001:
				continue
			var rest := seg
			var stiff := 1.0
			var in_ring := ring > 0 and a >= count
			match kind:
				RING:
					rest = TAU * ring_r / ring
				BEND:
					rest = (TAU * ring_r / ring if in_ring else seg) * (1.2 + 0.8 * sag)
					if far >= rest:
						continue
					stiff = 0.5 * bend
				SPOKE:
					if shape <= 0.0:
						continue
					rest = ring_r * 2.0
					stiff = shape
				TAIL:
					rest = TAIL_LENGTH
				SEG:
					# A rope pushes back far less than it pulls.
					if far < rest:
						stiff = 0.25
			var wa := 0.0 if a == 0 else w[a]
			var wb := w[b]
			if wa + wb <= 0.0:
				continue
			var fix := d * ((far - rest) / far * stiff / (wa + wb))
			p[a] += fix * wa
			p[b] -= fix * wb
		for i in range(1, p.size()):
			if w[i] > 0.0:
				_collide(i, walls, round_)
	p[0] = hand

func _collide(i: int, walls: Array, posts: Array) -> void:
	var v := p[i]
	var hit := false
	if v.y < 0.06:
		v.y = 0.06
		hit = true
	for b in walls:
		var g: Rect2 = b[0]
		var top: float = b[1]
		if v.y >= top or v.x <= g.position.x - 0.07 or v.x >= g.end.x + 0.07 or v.z <= g.position.y - 0.07 or v.z >= g.end.y + 0.07:
			continue
		var gaps := [v.x - g.position.x + 0.07, g.end.x + 0.07 - v.x, v.z - g.position.y + 0.07, g.end.y + 0.07 - v.z, top - v.y]
		match gaps.find(gaps.min()):
			0: v.x = g.position.x - 0.07
			1: v.x = g.end.x + 0.07
			2: v.z = g.position.y - 0.07
			3: v.z = g.end.y + 0.07
			4: v.y = top
		hit = true
	for c in posts:
		if v.y >= c[2]:
			continue
		var dx: float = v.x - c[0].x
		var dz: float = v.z - c[0].y
		var r: float = c[1] + 0.07
		var d2 := dx * dx + dz * dz
		if d2 >= r * r or d2 < 0.000001:
			continue
		var k := r / sqrt(d2)
		v.x = c[0].x + dx * k
		v.z = c[0].y + dz * k
		hit = true
	if hit:
		p[i] = v
		q[i] = q[i].lerp(v, grip * 0.2)

# How far the line goes round something, in radians.
func winding(centre: Vector2, radius: float) -> float:
	var total := 0.0
	var last := 0.0
	var have := false
	for i in p.size():
		var d := Vector2(p[i].x, p[i].z) - centre
		if d.length() > radius + 0.45:
			have = false
			continue
		if have:
			total += angle_difference(last, d.angle())
		last = d.angle()
		have = true
	return total
