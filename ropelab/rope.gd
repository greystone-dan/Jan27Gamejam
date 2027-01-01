extends RefCounted
# A cable as a chain of points joined by links. The whole length is simulated: nothing is faked.
# It is stepped many small times a frame, which is what stops it stretching like elastic.
# Point 0 is the start (winch or hand). The last point is the far end.

const RADIUS := 0.07

var p := PackedVector3Array()
var q := PackedVector3Array() # where each point was one step ago
var seg := 0.22 # rest length of a link
var first := 0.22 # rest length of link 0, which the winch changes
var pin_start := true
var pin_end := false
var start := Vector3.ZERO # where a pinned start is held
var end := Vector3.ZERO # where a pinned end is held
var end_mass := 1.0 # how much heavier the far end is than a link

# Feel. Per second, so they mean the same at any number of steps.
var gravity := 17.0
var drag := 0.5
var friction := 7.0 # how fast sliding on the floor dies
var grip := 0.35 # floor holds a nearly still point: this times gravity
var bend := 0.25 # 0 folds like string, 1 is springy cable
var steps := 40

var _h := 1.0 / 2400.0
var _near := PackedInt64Array() # which boxes are close to each point, as bits
var _lo := PackedVector2Array()
var _hi := PackedVector2Array()
var _top := PackedFloat32Array()

func lay(from: Vector3, to: Vector3, length: float) -> void:
	var links := maxi(2, ceili(length / seg))
	first = length - (links - 1) * seg
	p.resize(links + 1)
	var side := (to - from).cross(Vector3.UP).normalized()
	for i in p.size():
		var t := float(i) / links
		# Spare length starts as a loose zigzag, not a knot.
		p[i] = from.lerp(to, t) + side * sin(i * 0.55) * minf(0.9, maxf(0.0, length - from.distance_to(to)) * 0.05)
	q = p.duplicate()
	start = p[0]
	end = p[p.size() - 1]

func length() -> float:
	return first + (p.size() - 2) * seg

# Positive pays out, negative reels in. Points come and go at the start.
func wind(metres: float) -> void:
	first += metres
	while first > seg * 1.5:
		var at := p[0].lerp(p[1], seg / first)
		first -= seg
		p.insert(1, at)
		q.insert(1, at)
	while first < seg * 0.5 and p.size() > 3:
		p.remove_at(1)
		q.remove_at(1)
		first += seg
	first = maxf(first, seg * 0.5)

# How much longer the links are than they should be, added up.
func excess() -> float:
	var sum := maxf(0.0, p[0].distance_to(p[1]) - first)
	for i in range(1, p.size() - 1):
		sum += maxf(0.0, p[i].distance_to(p[i + 1]) - seg)
	return sum

func actual_length() -> float:
	var sum := 0.0
	for i in p.size() - 1:
		sum += p[i].distance_to(p[i + 1])
	return sum

func push(i: int, v: Vector3) -> void:
	q[i] = p[i] - v * _h

func velocity(i: int) -> Vector3:
	return (p[i] - q[i]) / _h

# boxes: [Rect2, top]. A post is a small box.
func step(delta: float, boxes: Array) -> void:
	var was := _h
	_h = clampf(delta, 0.004, 0.034) / steps
	var n := p.size()
	if absf(_h - was) > 0.000001:
		for i in n:
			q[i] = p[i] - (p[i] - q[i]) * (_h / was)
	_sort_boxes(boxes)
	var h := _h
	var keep := exp(-drag * h)
	var slide := exp(-friction * h)
	var still := grip * gravity * h * h
	var fall := Vector3(0, -gravity * h * h, 0)
	var limit := 40.0 * h
	var from := p[0]
	var to := p[n - 1]
	var last_w := 1.0 / maxf(0.05, end_mass)
	var lo := 1 if pin_start else 0
	var hi := n - 1 if pin_end else n
	for s in steps:
		for i in range(lo, hi):
			var now := p[i]
			var v := (now - q[i]) * keep
			if v.length_squared() > limit * limit:
				v = v.limit_length(limit)
			p[i] = now + v + fall
			q[i] = now
		# Pinned ends glide to their new spot over the frame, not in one jump.
		var t := float(s + 1) / steps
		if pin_start:
			p[0] = from.lerp(start, t)
		if pin_end:
			p[n - 1] = to.lerp(end, t)
		# Sweep one way, then the other, so pull travels evenly from both ends.
		var forward := s % 2 == 0
		for k in n - 1:
			var i := k if forward else n - 2 - k
			var a := p[i]
			var d := p[i + 1] - a
			var far := d.length()
			var rest := first if i == 0 else seg
			if far < 0.00001:
				continue
			var wa := 0.0 if (i == 0 and pin_start) else 1.0
			var wb := 1.0
			if i == n - 2:
				wb = 0.0 if pin_end else last_w
			if wa + wb <= 0.0:
				continue
			# A cable pushes back far less than it pulls.
			var c := (far - rest) / far * (1.0 if far > rest else 0.15) / (wa + wb)
			p[i] = a + d * (c * wa)
			p[i + 1] -= d * (c * wb)
		if bend > 0.0 and s % 4 == 0:
			var reach := seg * (1.6 + 0.38 * bend)
			for i in n - 2:
				var d := p[i + 2] - p[i]
				var far := d.length()
				if far >= reach or far < 0.00001:
					continue
				var c := d * ((far - reach) / far * 0.22 * bend)
				if i > 0 or not pin_start:
					p[i] += c
				if i + 2 < n - 1 or not pin_end:
					p[i + 2] -= c
		for i in range(lo, hi):
			var v := p[i]
			if v.y < RADIUS:
				v.y = RADIUS
				var mx := v.x - q[i].x
				var mz := v.z - q[i].z
				var moved := sqrt(mx * mx + mz * mz)
				if moved < still:
					v.x = q[i].x
					v.z = q[i].z
				else:
					var k := (moved - still) / moved * slide
					v.x = q[i].x + mx * k
					v.z = q[i].z + mz * k
				p[i] = v
			if _near[i] != 0:
				_out(i, _near[i])
		# Middles of links too, so the cable cannot slip through a corner.
		if s % 2 == 1:
			for i in n - 1:
				var mask := _near[i] | _near[i + 1]
				if mask != 0:
					_middle(i, mask, lo, hi)

func _sort_boxes(boxes: Array) -> void:
	_lo.resize(boxes.size())
	_hi.resize(boxes.size())
	_top.resize(boxes.size())
	var grow := Vector2(RADIUS, RADIUS)
	for b in boxes.size():
		var g: Rect2 = boxes[b][0]
		_lo[b] = g.position - grow
		_hi[b] = g.end + grow
		_top[b] = boxes[b][1]
	_near.resize(p.size())
	var reach := seg + 0.4
	for i in p.size():
		var x := p[i].x
		var z := p[i].z
		var mask := 0
		for b in boxes.size():
			if x > _lo[b].x - reach and x < _hi[b].x + reach and z > _lo[b].y - reach and z < _hi[b].y + reach:
				mask |= 1 << b
		_near[i] = mask

# Move a spot out of a box by the nearest side (or over the top). Returns the shift.
func _shift(v: Vector3, mask: int) -> Vector3:
	var total := Vector3.ZERO
	var b := 0
	while mask != 0:
		if mask & 1:
			var lo := _lo[b]
			var hi := _hi[b]
			if v.y < _top[b] and v.x > lo.x and v.x < hi.x and v.z > lo.y and v.z < hi.y:
				var out := Vector3(lo.x - v.x, 0, 0)
				if hi.x - v.x < absf(out.x):
					out = Vector3(hi.x - v.x, 0, 0)
				if v.z - lo.y < out.length():
					out = Vector3(0, 0, lo.y - v.z)
				if hi.y - v.z < out.length():
					out = Vector3(0, 0, hi.y - v.z)
				if _top[b] - v.y < out.length():
					out = Vector3(0, _top[b] - v.y, 0)
				v += out
				total += out
		mask >>= 1
		b += 1
	return total

func _out(i: int, mask: int) -> void:
	var s := _shift(p[i], mask)
	if s != Vector3.ZERO:
		p[i] += s
		q[i] = q[i].lerp(p[i], 0.01)

func _middle(i: int, mask: int, lo: int, hi: int) -> void:
	var s := _shift((p[i] + p[i + 1]) * 0.5, mask)
	if s == Vector3.ZERO:
		return
	if i >= lo:
		p[i] += s
	if i + 1 < hi:
		p[i + 1] += s
