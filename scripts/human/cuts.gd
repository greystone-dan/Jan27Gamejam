extends RefCounted
## The arithmetic of slicing: which part of the body a point belongs to, which side of a cut it is on,
## and the raw end that fills the opening. The shader repeats region() and side() pixel by pixel.

const TRUNK := 0
const ARM_L := 1
const ARM_R := 2
const LEG_L := 3
const LEG_R := 4
const HEAD := 5
const SKIN := 0.0
const CLOTH := 1.0
const FLESH := 4.0
const BONE := 5.0

var arm: Vector3    # left shoulder joint, rest pose
var leg: Vector3
var neck: Vector3


func setup(info: Dictionary) -> void:
	arm = Vector3(info.arm[0], info.arm[1], info.arm[2])
	leg = Vector3(info.leg[0], info.leg[1], info.leg[2])
	neck = Vector3(info.neck[0], info.neck[1], info.neck[2])


## (arm starts beyond this x, and above this y; head above this y; legs below this y)
func limits() -> Vector4:
	return Vector4(arm.x - 0.01, arm.y - 0.18, neck.y - 0.015, leg.y - 0.09)


func region(q: Vector3) -> int:
	var l := limits()
	if absf(q.x) > l.x and q.y > l.y:
		return ARM_L if q.x > 0.0 else ARM_R
	if q.y > l.z:
		return HEAD
	if q.y < l.w and absf(q.x) < 0.34:
		return LEG_L if q.x > 0.0 else LEG_R
	return TRUNK


func attach(r: int) -> Vector3:
	match r:
		ARM_L, ARM_R:
			return Vector3(arm.x if r == ARM_L else -arm.x, arm.y, arm.z)
		LEG_L, LEG_R:
			return Vector3(leg.x if r == LEG_L else -leg.x, leg.y, leg.z)
		_:
			return neck


static func _hash(p: Vector3) -> float:
	p = (p * 0.3183099 + Vector3(0.1, 0.2, 0.3))
	p = (p - p.floor()) * 17.0
	var h := p.x * p.y * p.z * (p.x + p.y + p.z)
	return h - floorf(h)


static func vnoise(x: Vector3) -> float:
	var i := x.floor()
	var f := x - i
	f = f * f * (Vector3.ONE * 3.0 - 2.0 * f)
	var a := lerpf(_hash(i), _hash(i + Vector3(1, 0, 0)), f.x)
	var b := lerpf(_hash(i + Vector3(0, 1, 0)), _hash(i + Vector3(1, 1, 0)), f.x)
	var c := lerpf(_hash(i + Vector3(0, 0, 1)), _hash(i + Vector3(1, 0, 1)), f.x)
	var d := lerpf(_hash(i + Vector3(0, 1, 1)), _hash(i + Vector3(1, 1, 1)), f.x)
	return lerpf(lerpf(a, b, f.y), lerpf(c, d, f.y), f.z)


## How far the edge of a cut wanders: a blade leaves it nearly straight, anything else tears it.
static func ragged(q: Vector3, burnt: bool) -> float:
	var amp := 0.004 if burnt else 0.02
	return (vnoise(q * 34.0) - 0.5) * 2.0 * amp + (vnoise(q * 95.0) - 0.5) * amp


## A cut is {n, d, scope, far, burnt}. True if point q (in region r) is on the side that `far` names.
func keeps(c: Dictionary, q: Vector3, r: int) -> bool:
	var beyond := false
	var n: Vector3 = c.n
	if c.scope == TRUNK:
		var at := q if r == TRUNK else attach(r)
		beyond = n.dot(at) - c.d + ragged(q, c.burnt) > 0.0
	elif r == c.scope:
		beyond = n.dot(q) - c.d + ragged(q, c.burnt) > 0.0
	return beyond == (c.far > 0)


func kept(cuts: Array, q: Vector3) -> bool:
	var r := region(q)
	for c in cuts:
		if not keeps(c, q, r):
			return false
	return true


## Where the plane of cut c goes through the body's surface: a list of closed outlines.
func outlines(c: Dictionary, verts: PackedVector3Array, index: PackedInt32Array, tri_region: PackedByteArray, before: Array) -> Array:
	var n: Vector3 = c.n
	var d: float = c.d
	var points := {}   # edge: where the plane crosses it
	var links := {}    # edge: the edges it joins to
	for t in tri_region.size():
		if tri_region[t] != c.scope:
			continue
		var i0 := index[t * 3]
		var i1 := index[t * 3 + 1]
		var i2 := index[t * 3 + 2]
		var s0 := n.dot(verts[i0]) - d
		var s1 := n.dot(verts[i1]) - d
		var s2 := n.dot(verts[i2]) - d
		if (s0 > 0.0) == (s1 > 0.0) and (s1 > 0.0) == (s2 > 0.0):
			continue
		var ends: Array[int] = []
		for e in [[i0, i1, s0, s1], [i1, i2, s1, s2], [i2, i0, s2, s0]]:
			if (e[2] > 0.0) != (e[3] > 0.0):
				var key: int = mini(e[0], e[1]) * 100000 + maxi(e[0], e[1])
				if not points.has(key):
					points[key] = verts[e[0]].lerp(verts[e[1]], e[2] / (e[2] - e[3]))
					links[key] = []
				ends.append(key)
		if ends.size() == 2:
			links[ends[0]].append(ends[1])
			links[ends[1]].append(ends[0])
	var out := []
	var seen := {}
	for start: int in links:
		if seen.has(start):
			continue
		var loop := PackedVector3Array()
		var at := start
		while at >= 0:
			seen[at] = true
			loop.append(points[at])
			var next := -1
			for o: int in links[at]:
				if not seen.has(o):
					next = o
					break
			at = next
		if loop.size() < 6:
			continue
		var mid := Vector3.ZERO
		for p in loop:
			mid += p / loop.size()
		# not the part that an earlier cut already took away
		if before.is_empty() or kept(before, mid.lerp(loop[0], 0.7)):
			out.append(loop)
	return out


static func _even(loop: PackedVector3Array, count: int) -> PackedVector3Array:
	var lengths := PackedFloat32Array([0.0])
	for i in loop.size():
		lengths.append(lengths[i] + loop[i].distance_to(loop[(i + 1) % loop.size()]))
	var out := PackedVector3Array()
	var j := 0
	for k in count:
		var want := lengths[loop.size()] * k / count
		while lengths[j + 1] < want:
			j += 1
		var span := maxf(lengths[j + 1] - lengths[j], 0.00001)
		out.append(loop[j].lerp(loop[(j + 1) % loop.size()], (want - lengths[j]) / span))
	return out


## Builds the raw end of one outline into arrays (verts, normals, colours, uv, uv2, index).
func raw_end(a: Dictionary, loop: PackedVector3Array, c: Dictionary, outward: Vector3, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var burnt: bool = c.burnt
	var count := 24   # enough from the game camera
	var rim := _even(loop, count)
	var mid := Vector3.ZERO
	for p in rim:
		mid += p / count
	var radius := 0.0
	for p in rim:
		radius += p.distance_to(mid) / count
	var n: Vector3 = c.n
	for i in count:  # follow the torn edge
		rim[i] -= n * ragged(rim[i], burnt)
	var r := region(mid)
	var head: bool = c.scope == HEAD and radius > 0.06
	var wide: bool = c.scope == TRUNK and radius > 0.08
	var depth := 1.0 if not burnt else 0.45   # a blade leaves a flatter face than a tear
	# [how far in from the skin, how far it stands out, colour, material, roughness of surface]
	var rings := [[1.0, 0.0, "2a0a06" if burnt else "8a3a30", SKIN, 0.0], [0.95, 0.003, "7a1c14", SKIN, 0.001],
		[0.88, 0.006, "c09038", FLESH, 0.006], [0.80, 0.003, "a0742c", FLESH, 0.006], [0.76, 0.002, "3c0403", FLESH, 0.003],
		[0.66, 0.012, "9c140e", FLESH, 0.012], [0.52, 0.004, "560807", FLESH, 0.014], [0.38, 0.014, "a81a12", FLESH, 0.016],
		[0.22, 0.003, "300202", FLESH, 0.012], [0.01, 0.006, "1c0101", FLESH, 0.0]]
	if head:
		rings = [[1.0, 0.0, "2a0a06" if burnt else "8a3a30", SKIN, 0.0], [0.95, 0.003, "7a1c14", SKIN, 0.001],
			[0.91, 0.005, "d8c8a0", BONE, 0.001], [0.83, 0.006, "c8b48a", BONE, 0.002], [0.80, -0.006, "3a0303", FLESH, 0.002],
			[0.72, 0.008, "b86a68", FLESH, 0.012], [0.55, 0.012, "c0807c", FLESH, 0.018], [0.38, 0.006, "a05a5a", FLESH, 0.018],
			[0.2, 0.012, "b87472", FLESH, 0.014], [0.01, 0.004, "5a1a1a", FLESH, 0.0]]
	var first: int = a.v.size()
	for k in rings.size():
		var ring: Array = rings[k]
		var col := Color(ring[2]).srgb_to_linear()
		for i in count:
			var p := mid.lerp(rim[i], ring[0])
			var bump := (vnoise(p * 90.0 + Vector3.ONE * seed_value) - 0.5) * 2.0 + (vnoise(p * 40.0) - 0.5) * 1.6
			p += outward * (ring[1] + bump * ring[4]) * depth
			var shade := 1.0 + (vnoise(p * 130.0) - 0.5) * 1.1 + (vnoise(p * 45.0) - 0.5) * 0.5
			_add(a, p, col * shade, ring[3])
		if k > 0:
			for i in count:
				var x: int = first + (k - 1) * count + i
				var y: int = first + (k - 1) * count + (i + 1) % count
				a.i.append_array([x, y, y + count, x, y + count, x + count])
	var long_bone := rng.randf_range(0.004, 0.014) if burnt else rng.randf_range(0.03, 0.07)
	if r != TRUNK and r != HEAD:
		_bone(a, mid, outward, radius * 0.26, long_bone, burnt, rng)
		if radius < 0.05:  # two bones in the forearm and shin
			var side := outward.cross(Vector3.UP if absf(outward.y) < 0.9 else Vector3.RIGHT).normalized()
			_bone(a, mid + side * radius * 0.45, outward, radius * 0.13, long_bone * 0.7, burnt, rng)
	elif not head and radius > 0.04:
		# the spine at the back, and ribs round a cut through the chest
		var back := mid
		for p in rim:
			if p.z < back.z:
				back = p
		_bone(a, mid.lerp(back, 0.62), outward, radius * 0.16, long_bone * 0.6, burnt, rng)
		if wide and mid.y > leg.y + 0.22 and mid.y < neck.y - 0.08:
			for i in range(0, count, 4):
				_bone(a, mid.lerp(rim[i], 0.74), outward, 0.007, rng.randf_range(0.004, 0.012), true, rng)
	# strings of meat and skin
	for s in (5 if burnt else 16):
		var i := rng.randi_range(0, count - 1)
		var from := mid.lerp(rim[i], rng.randf_range(0.55, 0.95))
		var col := Color(["70100c", "4a0604", "9a2a20", "8a3a30", "a87a38"][rng.randi_range(0, 4)]).srgb_to_linear()
		_strand(a, from, outward, rng.randf_range(0.03, 0.12), rng.randf_range(0.004, 0.012), col, rng)
	# the gut spills from a belly opened anywhere below the ribs
	if wide and mid.y < leg.y + 0.34:
		for g in 4:
			var from := mid + Vector3(rng.randf_range(-0.5, 0.5) * radius, 0, rng.randf_range(-0.2, 0.6) * radius)
			var col := Color(["8a3a3c", "9c5248", "6e2428"][g % 3]).srgb_to_linear()
			_gut(a, from, outward, 26 if outward.y < 0.0 else 12, radius, col, rng)


## The inside of a hole: a bowl of torn meat sunk from its rim, ribs bared across it.
func crater(loop: PackedVector3Array, middle: Vector3, radius: float, seed_value: int) -> Dictionary:
	var a := {"v": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "i": PackedInt32Array()}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var count := 28
	var rim := _even(loop, count)
	var mid := Vector3.ZERO
	for p in rim:
		mid += p / count
	var inward := Vector3(-middle.x * 0.3, 0, -signf(middle.z)).normalized()
	var deep := mid + inward * radius * 0.75
	var rings := [[1.0, 0.0, "4a0a06", SKIN], [0.9, 0.2, "b08030", FLESH], [0.8, 0.45, "4a0504", FLESH], [0.62, 0.75, "8a100a", FLESH],
		[0.4, 0.9, "2a0202", FLESH], [0.2, 1.05, "6a0a08", FLESH], [0.01, 1.0, "120000", FLESH]]
	for k in rings.size():
		var ring: Array = rings[k]
		var col := Color(ring[2]).srgb_to_linear()
		for i in count:
			var p := deep.lerp(mid, 1.0 - ring[1]) if k else rim[i]
			p += (rim[i] - mid) * (ring[0] if k else 0.0)
			if k:
				p += inward * (vnoise(p * 55.0 + Vector3.ONE * seed_value) - 0.5) * 0.045
			_add(a, p, col * (1.0 + (vnoise(p * 120.0) - 0.5) * 1.2), ring[3])
		if k > 0:
			for i in count:
				var x: int = (k - 1) * count + i
				var y: int = (k - 1) * count + (i + 1) % count
				a.i.append_array([x, y, y + count, x, y + count, x + count])
	# ribs snapped across the opening
	for r in 3:
		var y := (r - 1) * radius * 0.48 + rng.randf_range(-0.008, 0.008)
		var from := mid + Vector3(-radius * 0.9, y - 0.012, 0) + inward * radius * 0.32
		var to := mid + Vector3(radius * 0.9, y + 0.012, 0) + inward * radius * 0.32
		var broken := rng.randf_range(0.25, 0.75)
		for side in [[from, from.lerp(to, broken - 0.1)], [to, from.lerp(to, broken + 0.14)]]:
			var bend: Vector3 = (side[0] as Vector3).lerp(side[1], 0.5) - inward * 0.022
			_tube(a, PackedVector3Array([side[0], bend, side[1]]), PackedFloat32Array([0.011, 0.01, 0.006]),
				Color("d8c9a0").srgb_to_linear(), BONE, 8)
	for s in 18:
		var i := rng.randi_range(0, count - 1)
		var col := Color(["70100c", "4a0604", "9a2a20"][rng.randi_range(0, 2)]).srgb_to_linear()
		_strand(a, mid.lerp(rim[i], rng.randf_range(0.6, 0.95)) + inward * 0.01, Vector3(0, -0.7, 0) - inward * 0.5,
			rng.randf_range(0.03, 0.14), rng.randf_range(0.004, 0.011), col, rng)
	return a


static func _add(a: Dictionary, p: Vector3, col: Color, kind: float) -> void:
	a.v.append(p)
	a.c.append(col)
	a.uv.append(Vector2(p.x, p.y))
	a.uv2.append(Vector2(p.z, kind))


static func _tube(a: Dictionary, path: PackedVector3Array, radii: PackedFloat32Array, col: Color, kind: float, sides: int, squash := 1.0) -> void:
	var first: int = a.v.size()
	for k in path.size():
		var t := (path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]).normalized()
		var u := t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := t.cross(u)
		for j in sides:
			var g := TAU * j / sides
			var p := path[k] + (u * cos(g) + w * sin(g) * squash) * radii[k]
			_add(a, p, col * (1.0 + (vnoise(p * 60.0) - 0.5) * 0.8), kind)
		if k > 0:
			for j in sides:
				var x := first + (k - 1) * sides + j
				var y := first + (k - 1) * sides + (j + 1) % sides
				a.i.append_array([x, y, y + sides, x, y + sides, x + sides])


func _bone(a: Dictionary, at: Vector3, out: Vector3, radius: float, length: float, clean: bool, rng: RandomNumberGenerator) -> void:
	var col := Color("cbb98e").srgb_to_linear()
	var sides := 12
	var first: int = a.v.size()
	_tube(a, PackedVector3Array([at - out * 0.03, at + out * length * 0.5, at + out * length]),
		PackedFloat32Array([radius, radius * 0.92, radius * 1.05]), col, BONE, sides)
	var top: int = first + sides * 2
	if not clean:  # snapped: a crown of splinters
		for j in sides:
			a.v[top + j] += out * pow(rng.randf_range(-0.4, 1.3), 3.0) * radius * 0.9
			a.uv[top + j] = Vector2(a.v[top + j].x, a.v[top + j].y)
			a.uv2[top + j].x = a.v[top + j].z
	# the marrow
	var centre: int = a.v.size()
	_add(a, at + out * (length * (0.9 if clean else 0.5)), Color("3a0604").srgb_to_linear(), FLESH)
	var inner: int = a.v.size()
	for j in sides:
		var p: Vector3 = (a.v[top + j] as Vector3).lerp(at + out * length, 0.38)
		_add(a, p, Color("7a1a10").srgb_to_linear(), FLESH)
	for j in sides:
		var k := (j + 1) % sides
		a.i.append_array([top + j, top + k, inner + k, top + j, inner + k, inner + j, inner + j, inner + k, centre])


func _strand(a: Dictionary, from: Vector3, out: Vector3, length: float, width: float, col: Color, rng: RandomNumberGenerator) -> void:
	var path := PackedVector3Array([from])
	var radii := PackedFloat32Array([width])
	var d := (out + Vector3(rng.randfn(0, 0.3), rng.randfn(0, 0.3), rng.randfn(0, 0.3))).normalized()
	for i in 5:
		d = (d + Vector3(rng.randfn(0, 0.35), rng.randfn(-0.45, 0.35), rng.randfn(0, 0.35))).normalized()
		path.append(path[i] + d * length / 5.0)
		radii.append(width * (1.0 - 0.15 * (i + 1)))
	_tube(a, path, radii, col, FLESH, 6, 0.5)


func _gut(a: Dictionary, from: Vector3, out: Vector3, steps: int, radius: float, col: Color, rng: RandomNumberGenerator) -> void:
	var path := PackedVector3Array([from - out * 0.02])
	var d := out
	var fall := Vector3(0, -0.5, 0.18) if out.y < 0.0 else Vector3(0, -0.22, 0.3)
	for i in steps:
		d = (d + Vector3(rng.randfn(0, 0.75), rng.randfn(0, 0.75), rng.randfn(0, 0.75)) + fall).normalized()
		var p := path[i] + d * 0.025
		if out.y < 0.0:
			p.x = clampf(p.x, from.x - radius * 0.7, from.x + radius * 0.7)
			p.z = clampf(p.z, from.z - radius * 0.7, from.z + radius * 0.7)
		path.append(p)
	for pass_ in 2:
		for i in range(1, path.size() - 1):
			path[i] = (path[i - 1] + path[i] * 2.0 + path[i + 1]) / 4.0
	var radii := PackedFloat32Array()
	for i in path.size():
		radii.append(0.017 + 0.0025 * sin(i * 2.4))
	_tube(a, path, radii, col, FLESH, 9)
