extends RefCounted
# Cuts a block of concrete into broken pieces (Voronoi cells: each point of the block goes to the
# nearest of a scatter of seeds). The same idea as the free fracture add-ons, such as the MIT
# VoronoiShatter, written here for plain boxes so it is quick enough to run mid-fight.
const VARIANTS := 4

static var _made := {}

# The pieces of a box of this size, round its middle: [{mesh, at, size}]. Kept and reused.
# Surface 0 is the old outer skin, surface 1 the fresh break.
static func box(size: Vector3, count: int, variant := 0) -> Array:
	var s := (size * 20.0).round().max(Vector3.ONE * 2.0) / 20.0
	var key := [s, count, variant % VARIANTS]
	if not _made.has(key):
		_made[key] = _cut(s, count, hash(key))
	return _made[key]

static func _cut(size: Vector3, count: int, seed_: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var half := size / 2.0
	var seeds: Array[Vector3] = []
	# A few are spread out (the farthest of a handful from those already there) and make the big slabs;
	# the rest crowd round one spot and make the small bits, as a blow breaks things.
	var big := maxi(2, ceili(count * 0.45))
	for i in big:
		var best := Vector3.ZERO
		var far := -1.0
		for k in 5:
			var p := Vector3(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y), rng.randf_range(-half.z, half.z))
			var near := INF
			for q in seeds:
				near = minf(near, p.distance_squared_to(q))
			if near > far:
				far = near
				best = p
		seeds.append(best)
	var hit := Vector3(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y), rng.randf_range(-half.z, half.z))
	var reach := minf(half.x, minf(half.y, half.z)) + 0.12
	for i in count - big:
		var p := hit + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * reach * 0.6
		seeds.append(p.clamp(-half, half))
	var out := []
	for i in count:
		var faces := _faces(half)
		for j in count:
			if i != j and not faces.is_empty():
				var n := (seeds[j] - seeds[i]).normalized()
				faces = _clip(faces, n, n.dot((seeds[i] + seeds[j]) / 2.0))
		if faces.size() >= 4:
			out.append(_solid(faces))
	return out

# The six faces of the box, each {pts, outer}.
static func _faces(h: Vector3) -> Array:
	var c: Array[Vector3] = []
	for i in 8:
		c.append(Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	var found := []
	for f in [[0, 2, 6, 4], [1, 5, 7, 3], [0, 4, 5, 1], [2, 3, 7, 6], [0, 1, 3, 2], [4, 6, 7, 5]]:
		found.append({"pts": [c[f[0]], c[f[1]], c[f[2]], c[f[3]]], "outer": true})
	return found

# Keeps what lies on the near side of the plane n.p = d, and closes the cut.
static func _clip(faces: Array, n: Vector3, d: float) -> Array:
	var kept := []
	var rim: Array[Vector3] = []
	var cut := false
	for f: Dictionary in faces:
		var pts: Array = f.pts
		var left := []
		for i in pts.size():
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[(i + 1) % pts.size()]
			var da := n.dot(a) - d
			var db := n.dot(b) - d
			if da <= 0.0:
				left.append(a)
			else:
				cut = true
			if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
				var p := a.lerp(b, da / (da - db))
				left.append(p)
				if not rim.any(func(q: Vector3) -> bool: return q.distance_squared_to(p) < 0.000004):
					rim.append(p)
		if left.size() >= 3:
			kept.append({"pts": left, "outer": f.outer})
	if not cut:
		return faces
	if rim.size() >= 3:
		var mid := Vector3.ZERO
		for p in rim:
			mid += p / rim.size()
		var u := (rim[0] - mid).normalized()
		var v := n.cross(u)
		rim.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2((a - mid).dot(v), (a - mid).dot(u)) < atan2((b - mid).dot(v), (b - mid).dot(u)))
		kept.append({"pts": rim, "outer": false})
	return kept

static func _solid(faces: Array) -> Dictionary:
	var mid := Vector3.ZERO
	var count := 0
	for f: Dictionary in faces:
		for p: Vector3 in f.pts:
			mid += p
			count += 1
	mid /= count
	var low := Vector3.ONE * INF
	var high := -low
	var tools := [SurfaceTool.new(), SurfaceTool.new()]
	for st: SurfaceTool in tools:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var used := [false, false]
	for f: Dictionary in faces:
		var pts: Array = f.pts
		var centre := Vector3.ZERO
		for p: Vector3 in pts:
			centre += p / pts.size()
		var which := 0 if f.outer else 1
		used[which] = true
		for i in pts.size():
			var a: Vector3 = pts[i] - mid
			var b: Vector3 = pts[(i + 1) % pts.size()] - mid
			var c: Vector3 = centre - mid
			var n := (b - a).cross(c - a)
			if n.length_squared() < 0.000000001:
				continue
			if n.dot(c) < 0.0:
				n = -n
			# Godot draws the side whose corners run clockwise.
			if (b - a).cross(c - a).dot(n) > 0.0:
				var keep := a
				a = b
				b = keep
			tools[which].set_normal(n.normalized())
			for p: Vector3 in [a, b, c]:
				tools[which].add_vertex(p)
				low = low.min(p)
				high = high.max(p)
	var mesh := ArrayMesh.new()
	for which in 2:
		if used[which]:
			tools[which].commit(mesh)
	return {"mesh": mesh, "at": mid, "size": high - low, "skin": used[0]}
