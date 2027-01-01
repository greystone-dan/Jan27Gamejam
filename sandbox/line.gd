extends RefCounted
# The working end of the cable: points that fall, drag, hang and catch on walls.

var pts := PackedVector3Array()
var old := PackedVector3Array()
var count := 20
var turns := 8
var gravity := 17.0

func lay(at: Vector3) -> void:
	pts.resize(count)
	old.resize(count)
	for i in count:
		pts[i] = at + Vector3.DOWN * 0.03 * i
		old[i] = pts[i]

# solids: Rect2 on the floor. tops: how high each one stands.
# head: where the far end is pinned, or null to let it hang free.
func step(delta: float, hand: Vector3, length: float, head: Variant, solids: Array[Rect2], tops: Array[float]) -> void:
	var tip := pts.size() - 1
	var link := length / tip
	var sub := 3
	var h := clampf(delta, 0.004, 0.034) / sub
	for s in sub:
		for i in range(1, tip + 1):
			var v := (pts[i] - old[i]) * 0.992
			old[i] = pts[i]
			pts[i] += v + Vector3(0, -gravity, 0) * h * h
		for turn in turns:
			pts[0] = hand
			if head != null:
				pts[tip] = head
			for i in tip:
				var d := pts[i + 1] - pts[i]
				var far := d.length()
				if far <= link or far < 0.0001:
					continue
				var fix := d * ((far - link) / far)
				var a := 0.0 if i == 0 else 0.5
				var b := 1.0 - a
				if head != null and i + 1 == tip:
					b = 0.0
					a = 0.0 if i == 0 else 1.0
				pts[i] += fix * a
				pts[i + 1] -= fix * b
		for i in range(1, tip + (1 if head == null else 0)):
			pts[i] = _out(pts[i], solids, tops)
			if pts[i].y < 0.06:
				pts[i].y = 0.06
				old[i].x = lerpf(old[i].x, pts[i].x, 0.15)
				old[i].z = lerpf(old[i].z, pts[i].z, 0.15)
	pts[0] = hand

# Push a point out of any wall it is inside, by the nearest face.
func _out(p: Vector3, solids: Array[Rect2], tops: Array[float]) -> Vector3:
	var flat := Vector2(p.x, p.z)
	for i in solids.size():
		var g: Rect2 = solids[i].grow(0.07)
		if p.y > tops[i] or not g.has_point(flat):
			continue
		var gaps := [flat.x - g.position.x, g.end.x - flat.x, flat.y - g.position.y, g.end.y - flat.y, tops[i] - p.y]
		var least := 0
		for k in range(1, 5):
			if gaps[k] < gaps[least]:
				least = k
		match least:
			0: p.x = g.position.x
			1: p.x = g.end.x
			2: p.z = g.position.y
			3: p.z = g.end.y
			4: p.y = tops[i]
		flat = Vector2(p.x, p.z)
	return p
