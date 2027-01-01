extends RefCounted
# The power cable as the game sees it: a socket, the corners it is bent round, and the robot's end.
# Same wrap method as the demo's scripts/cord.gd (demo branch).
const GAP := 0.1

var socket := Vector2.ZERO
var corners: Array[Vector2] = []
var end := Vector2.ZERO
var solids: Array[Rect2] = []

func reset(p: Vector2) -> void:
	corners.clear()
	end = p

func path() -> Array[Vector2]:
	var found: Array[Vector2] = [socket]
	found.append_array(corners)
	found.append(end)
	return found

func last() -> Vector2:
	return corners[-1] if corners.size() else socket

# Length up to the last bend.
func fixed() -> float:
	var sum := 0.0
	var from := socket
	for c in corners:
		sum += from.distance_to(c)
		from = c
	return sum

func used() -> float:
	return fixed() + last().distance_to(end)

# The point this far along the cable from the robot.
func point_back(far: float) -> Vector2:
	var p := path()
	for i in range(p.size() - 1, 0, -1):
		var d := p[i].distance_to(p[i - 1])
		if far <= d:
			return p[i].move_toward(p[i - 1], far)
		far -= d
	return socket

# Move the robot's end, catching on any corner the cable sweeps over.
func follow(p: Vector2) -> void:
	var full := path()
	if p.distance_to(end) > 0.0005:
		full.append(p)
		end = p
	corners = _tighten(full)

func _tighten(p: Array[Vector2]) -> Array[Vector2]:
	for turn in 6:
		var changed := false
		var i := p.size() - 2
		while i >= 1:
			var b := p[i]
			if _holds(p[i - 1], b, p[i + 1]):
				i -= 1
				continue
			var round_: Array[Vector2] = _round(p[i - 1], b, p[i + 1])
			p.remove_at(i)
			for k in round_.size():
				p.insert(i + k, round_[k])
			changed = true
			i -= 1
		if not changed:
			break
	return p.slice(1, p.size() - 1)

# Is b a corner that the cable is really bent round?
func _holds(a: Vector2, b: Vector2, c: Vector2) -> bool:
	var to_a := (a - b).normalized()
	var to_c := (c - b).normalized()
	var inner := to_a + to_c
	if to_a == Vector2.ZERO or to_c == Vector2.ZERO:
		return false
	var straight := inner.length() < 0.002
	inner = inner.normalized() * 0.03
	for w in solids:
		var g: Rect2 = w.grow(GAP)
		if g.grow(0.01).has_point(b) and (straight or g.has_point(b + inner)) and _is_corner(g, b):
			return true
	return false

func _is_corner(g: Rect2, p: Vector2) -> bool:
	return (absf(p.x - g.position.x) < 0.005 or absf(p.x - g.end.x) < 0.005) and (absf(p.y - g.position.y) < 0.005 or absf(p.y - g.end.y) < 0.005)

# The way from a to c once b lets go: round any corner inside the triangle.
func _round(a: Vector2, b: Vector2, c: Vector2) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var area := (b - a).cross(c - a)
	if absf(area) < 0.00001:
		return found
	var toward := (b - (a + c) / 2.0)
	var across := (c - a).orthogonal().normalized() if a.distance_to(c) > 0.001 else toward.normalized()
	if across.dot(toward) < 0.0:
		across = -across
	var box := Rect2(a, Vector2.ZERO).expand(b).expand(c)
	for w in solids:
		var g: Rect2 = w.grow(GAP)
		if not g.intersects(box, true):
			continue
		for p: Vector2 in [g.position, g.end, Vector2(g.position.x, g.end.y), Vector2(g.end.x, g.position.y)]:
			if p.distance_to(a) < 0.002 or p.distance_to(c) < 0.002 or p.distance_to(b) < 0.002:
				continue
			if Geometry2D.point_is_inside_triangle(p, a, b, c) and not g.has_point(p + across * 0.03):
				found.append(p)
	if found.is_empty():
		return found
	var hull := PackedVector2Array(found)
	hull.append(a)
	hull.append(c)
	hull = Geometry2D.convex_hull(hull)
	hull.remove_at(hull.size() - 1)
	var n := hull.size()
	var at := hull.find(a)
	var to := hull.find(c)
	if at < 0 or to < 0:
		return found if found.size() == 1 else [] as Array[Vector2]
	for way in [1, -1]:
		var chain: Array[Vector2] = []
		var k := posmod(at + way, n)
		while k != to:
			chain.append(hull[k])
			k = posmod(k + way, n)
		if chain.size():
			return chain
	return [] as Array[Vector2]

# Places where the cable runs over itself.
func crossings() -> Array[Vector2]:
	var p := path()
	var found: Array[Vector2] = []
	for i in p.size() - 1:
		for j in range(i + 2, p.size() - 1):
			var hit = Geometry2D.segment_intersects_segment(p[i], p[i + 1], p[j], p[j + 1])
			if hit != null and hit.distance_to(p[i + 1]) > 0.05 and hit.distance_to(p[j]) > 0.05:
				found.append(hit)
	return found
