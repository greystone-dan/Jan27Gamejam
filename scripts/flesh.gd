extends Node3D
# The look and limbs of the flesh enemies, after Daniel's sketch.
#  stump: a squat, flat-topped, lopsided body melting into a skirt, with five stubby limbs it drags itself by
#  clump: three thick club-tipped tentacles and thinner ones weaving out of a rooted base
#  scrap: a limb that has been shot off, thrashing on the floor
# Each limb is one tube bent in the shader by four points. Everything here is in world axes.
const T := preload("res://scripts/tune.gd")
const LIMB := preload("res://shaders/limb.gdshader")
const BODY := preload("res://shaders/flesh_body.gdshader")

static var tube: ArrayMesh
static var limb_mat: ShaderMaterial
static var body_mat: ShaderMaterial
static var shapes := {}

var kind := "stump"
# Each: node, p (four points), shape, gone, hp, and how it likes to sit
var limbs: Array = []
var trunk: MeshInstance3D
var time := 0.0
var flash := 0.0
var glow := 0.0
var squash := 1.0
var yaw := 0.0
var tip := Vector2.ZERO
# The clump's striking limb: which, where it is going, and how far along it is.
var striker := -1
var wound := 0.0
var struck := 0.0
var target := Vector3.ZERO
var fade := 0.0
var fling := Vector3.ZERO

# ---------------- meshes ----------------

static func _materials() -> void:
	if limb_mat:
		return
	var noise := FastNoiseLite.new()
	noise.frequency = 0.014
	noise.fractal_octaves = 4
	var grain := NoiseTexture2D.new()
	grain.width = 256
	grain.height = 256
	grain.seamless = true
	grain.noise = noise
	var rough := FastNoiseLite.new()
	rough.frequency = 0.035
	rough.seed = 4
	var bumps := NoiseTexture2D.new()
	bumps.width = 256
	bumps.height = 256
	bumps.seamless = true
	bumps.as_normal_map = true
	bumps.bump_strength = 5.0
	bumps.noise = rough
	limb_mat = ShaderMaterial.new()
	limb_mat.shader = LIMB
	body_mat = ShaderMaterial.new()
	body_mat.shader = BODY
	for m in [limb_mat, body_mat]:
		m.set_shader_parameter("grain", grain)
		m.set_shader_parameter("bumps", bumps)
	# The tube, with rings packed toward the rounded end.
	var rows := PackedFloat32Array()
	for i in 23:
		rows.append(i / 22.0 * 0.86)
	for i in range(1, 11):
		rows.append(0.86 + 0.14 * sin(i / 10.0 * PI / 2))
	tube = _skin(rows.size(), 14, func(j: int, u: float) -> Array:
		return [Vector3(cos(u * TAU), rows[j], sin(u * TAU)), Vector2(u, rows[j])])

# A closed sheet of rings; at(ring, 0..1 round) gives position and UV.
static func _skin(rings: int, around: int, at: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rings:
		for i in around + 1:
			var v: Array = at.call(j, float(i) / around)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	for j in rings - 1:
		for i in around:
			var a := j * (around + 1) + i
			var b := a + around + 1
			for k in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

# A body as rings of [height, radius], with lobes near the floor and a leaning top.
static func _mound(name: String, profile: Array, lobes: int, lobe: float, lean: Vector3) -> ArrayMesh:
	if not shapes.has(name):
		var tall: float = profile[-1][0]
		shapes[name] = _skin(profile.size(), 48, func(j: int, u: float) -> Array:
			var h: float = profile[j][0]
			var r: float = profile[j][1]
			var a := u * TAU
			var low := pow(clampf(1.0 - h / (tall * 0.55), 0.0, 1.0), 1.5)
			r *= 1.0 + lobe * low * cos(a * lobes) + 0.07 * sin(a * 2.0 + 1.0 + h * 2.0) + 0.045 * sin(a * 3.0 + h * 5.0)
			var k := h / tall
			# The flat top slopes, so one side stands higher.
			var y := h + (cos(a) * r * lean.y if k > 0.6 else 0.0) * (k - 0.6) / 0.4
			return [Vector3(cos(a) * r + lean.x * k * k, y, sin(a) * r + lean.z * k * k), Vector2(u, h)])
	return shapes[name]

func _limb(shape: Vector4, extra: Dictionary) -> Dictionary:
	var m := MeshInstance3D.new()
	m.mesh = tube
	m.material_override = limb_mat
	m.custom_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 7, 18))
	add_child(m)
	var d := {"node": m, "p": [Vector3.ZERO, Vector3.UP, Vector3.UP, Vector3.UP], "shape": shape, "gone": false, "hurt": 0.0, "seed": randf() * 10.0, "flash": 0.0}
	d.merge(extra)
	limbs.append(d)
	return d

func _trunk(mesh: ArrayMesh) -> void:
	trunk = MeshInstance3D.new()
	trunk.mesh = mesh
	trunk.material_override = body_mat
	yaw = randf() * TAU
	trunk.rotation.y = yaw
	trunk.set_instance_shader_parameter("look", Vector4(randf() * 10.0, 0, 0, 0))
	add_child(trunk)

func build(kind_: String) -> void:
	kind = kind_
	_materials()
	time = randf() * 20.0
	if kind == "stump":
		_trunk(_mound("stump", [[0.0, 0.8], [0.05, 0.76], [0.13, 0.67], [0.24, 0.56], [0.38, 0.465], [0.54, 0.41], [0.74, 0.385], [0.96, 0.385], [1.14, 0.375], [1.26, 0.335], [1.33, 0.24], [1.355, 0.12], [1.36, 0.0]], 5, 0.34, Vector3(0.1, 0.34, 0.05)))
		for i in 5:
			var a := TAU * i / 5.0 + -yaw + randf_range(-0.12, 0.12)
			var fat := randf_range(0.9, 1.15)
			_limb(Vector4(0.3 * fat, 0.125 * fat, 0.045, 1.1), {"dir": Vector2.from_angle(a), "long": randf_range(1.1, 1.35), "foot": Vector2.INF, "step": 1.0, "from": Vector2.ZERO, "to": Vector2.ZERO})
	elif kind == "clump":
		_trunk(_mound("clump", [[0.0, 1.05], [0.06, 0.92], [0.15, 0.74], [0.3, 0.58], [0.48, 0.47], [0.62, 0.38], [0.72, 0.24], [0.76, 0.0]], 7, 0.13, Vector3(0.0, 0.05, 0.0)))
		var spin := randf() * TAU
		# Three thick ones that cross each other on the way up.
		for i in 3:
			var a := spin + TAU * i / 3.0
			_limb(Vector4(0.25, 0.145, 0.035, 2.9), {"thick": true, "a": a, "base": 0.24, "cross": 0.8, "out": 0.85, "tall": [3.0, 2.55, 2.35][i]})
		# Thin ones looping between them.
		for i in 4:
			var a := spin + TAU * (i + 0.4) / 4.0
			_limb(Vector4(0.1, 0.05, 0.015, 2.4), {"thick": false, "a": a, "base": 0.4, "cross": -0.35 if i % 2 else 1.0, "out": 0.85, "tall": [1.9, 1.45, 2.15, 1.3][i], "loop": i % 2 == 0})
		# One juts out sideways.
		_limb(Vector4(0.15, 0.09, 0.05, 1.7), {"thick": false, "a": spin + 0.9, "base": 0.3, "cross": 0.0, "out": 1.65, "tall": 0.95, "jut": true})
		# Roots, which cannot be shot off.
		for i in 9:
			var a := spin + TAU * i / 9.0 + randf_range(-0.2, 0.2)
			var far := randf_range(1.35, 2.0)
			var d := _limb(Vector4(randf_range(0.13, 0.2), 0.025, 0.0, far), {"root": true})
			var bend := Vector2.from_angle(a + randf_range(-0.5, 0.5)) * far
			var out := Vector2.from_angle(a)
			d.p = [Vector3(out.x * 0.4, 0.22, out.y * 0.4), Vector3(out.x * 0.9, 0.12, out.y * 0.9), Vector3(out.x * far * 0.8, 0.02, out.y * far * 0.8), Vector3(bend.x, -0.01, bend.y)]
			_send(d)

# ---------------- motion ----------------

func _send(d: Dictionary) -> void:
	var n: MeshInstance3D = d.node
	var p: Array = d.p
	n.set_instance_shader_parameter("p0", p[0])
	n.set_instance_shader_parameter("p1", p[1])
	n.set_instance_shader_parameter("p2", p[2])
	n.set_instance_shader_parameter("p3", p[3])
	var s: Vector4 = d.shape
	s.w = p[0].distance_to(p[1]) * 0.35 + p[1].distance_to(p[2]) * 0.65 + p[2].distance_to(p[3]) * 0.9
	n.set_instance_shader_parameter("shape", s)
	n.set_instance_shader_parameter("look", Vector4(d.seed, maxf(flash, d.flash), glow if not d.has("root") else 0.0, 0))

# The first part of a curve, up to t.
static func _cut(p: Array, t: float) -> Array:
	var a: Vector3 = p[0].lerp(p[1], t)
	var b: Vector3 = p[1].lerp(p[2], t)
	var c: Vector3 = p[2].lerp(p[3], t)
	var ab := a.lerp(b, t)
	return [p[0], a, ab, ab.lerp(b.lerp(c, t), t)]

static func _rest(p: Array, t: float) -> Array:
	var back := p.duplicate()
	back.reverse()
	var q := _cut(back, 1.0 - t)
	q.reverse()
	return q

func _put(d: Dictionary, p: Array) -> void:
	d.p = _cut(p, 0.3) if d.gone else p
	_send(d)

func move(delta: float, here: Vector3, vel: Vector2, state: String) -> void:
	time += delta
	for d in limbs:
		d.flash = maxf(0.0, d.flash - delta * 8.0)
	trunk.set_instance_shader_parameter("look", Vector4(limbs[0].seed, flash, glow, 0))
	if kind == "stump":
		_move_stump(delta, here, vel, state)
	else:
		_move_clump(delta)

func _move_stump(delta: float, here: Vector3, vel: Vector2, state: String) -> void:
	var at := Vector2(here.x, here.z)
	squash = lerpf(squash, 0.62 if state == "coil" else (1.22 if state == "lunge" else 1.0 + 0.06 * sin(time * 5.0)), minf(1.0, delta * 14.0))
	# Tip into the direction of travel.
	tip = tip.lerp(vel * 0.05, minf(1.0, delta * 6.0))
	var tilt := Basis(Vector3(1, 0, 0), clampf(tip.y, -0.45, 0.45)) * Basis(Vector3(0, 0, 1), clampf(-tip.x, -0.45, 0.45))
	var wide := 1.0 / sqrt(squash)
	trunk.basis = tilt * Basis.from_scale(Vector3(wide, squash, wide)) * Basis(Vector3.UP, yaw)
	var wriggle := float(T.v.writhe)
	for i in limbs.size():
		var d: Dictionary = limbs[i]
		var dir: Vector2 = d.dir
		var ideal: Vector2 = at + dir * d.long + vel * 0.16
		if d.foot == Vector2.INF:
			d.foot = ideal
		# A planted limb stays put while the body drags past, then swings forward.
		if d.step >= 1.0 and (d.foot.distance_to(ideal) > 0.5 + 0.06 * i or state == "lunge"):
			d.step = 0.0
			d.from = d.foot
		var lift := 0.0
		if d.step < 1.0:
			d.step = minf(1.0, d.step + delta * 5.0)
			d.foot = d.from.lerp(ideal + vel * 0.08, smoothstep(0.0, 1.0, d.step))
			lift = sin(d.step * PI) * 0.34
		var end: Vector2 = d.foot - at
		if end.length() > 1.65:
			end = end.normalized() * 1.65
			d.foot = at + end
		var curl := Vector2(-dir.y, dir.x) * sin(time * 3.0 + d.seed) * 0.12 * wriggle
		var high := here.y
		_put(d, [
			Vector3(dir.x * 0.1, 0.5, dir.y * 0.1),
			Vector3(dir.x * 0.55, 0.4 + lift * 0.6, dir.y * 0.55),
			Vector3(end.x * 0.78 + curl.x, 0.17 + lift, end.y * 0.78 + curl.y),
			Vector3(end.x, 0.12 + lift * 0.7 - high * 0.4, end.y)])

func _move_clump(delta: float) -> void:
	var w := float(T.v.writhe)
	for i in limbs.size():
		var d: Dictionary = limbs[i]
		if d.has("root"):
			if glow > 0.0 or flash > 0.0:
				_send(d)
			continue
		var s: float = time * (0.9 if d.thick else 1.5) + d.seed
		var base: Vector2 = Vector2.from_angle(d.a) * d.base
		# Lean across the middle on the way up, then out on the far side.
		var over: Vector2 = Vector2.from_angle(d.a + PI * d.cross + sin(s * 0.7) * 0.3 * w) * d.out
		var sway := Vector2(sin(s), cos(s * 0.83)) * 0.28 * w
		var tall: float = d.tall * (1.0 + 0.04 * sin(s * 1.3))
		var p: Array
		if d.has("jut"):
			p = [Vector3(base.x, 0.4, base.y), Vector3(base.x * 2.0, 1.0, base.y * 2.0), Vector3(over.x * 0.7, 1.15 + sway.x * 0.5, over.y * 0.7), Vector3(over.x + sway.x * 0.5, tall + sway.y * 0.8, over.y + sway.y * 0.5)]
		elif d.get("loop", false):
			# Up, over and back down between the thick ones.
			p = [Vector3(base.x, 0.4, base.y), Vector3(base.x * 2.4 + sway.x, tall * 1.2, base.y * 2.4 + sway.y), Vector3(over.x, tall * 1.35, over.y), Vector3(over.x * 0.9 + sway.y, tall * 0.55, over.y * 0.9 + sway.x)]
		else:
			p = [Vector3(base.x, 0.3, base.y), Vector3(base.x * 1.9 - over.x * 0.5, tall * 0.42, base.y * 1.9 - over.y * 0.5), Vector3(over.x * 0.25 - sway.x, tall * 0.75, over.y * 0.25 - sway.y), Vector3(over.x + sway.x, tall, over.y + sway.y)]
		if i == striker:
			p = _strike_pose(p)
		_put(d, p)

# Rear back, then come down along the floor, arching over whatever is in the way.
func _strike_pose(p: Array) -> Array:
	var flat := Vector3(target.x, 0, target.z)
	var way := flat.normalized()
	var far := flat.length()
	var back := [p[0], p[0] - way * 0.5 + Vector3.UP * 1.4, -way * 1.1 + Vector3.UP * 3.0, -way * 0.5 + Vector3.UP * (3.4 + 0.1 * sin(time * 40.0))]
	var down := [p[0], way * far * 0.15 + Vector3.UP * 2.3, way * far * 0.72 + Vector3.UP * 1.95, flat + Vector3.UP * 0.2]
	var out := []
	for i in 4:
		out.append(p[i].lerp(back[i], smoothstep(0.0, 1.0, wound)).lerp(down[i], struck))
	return out

# The best limb to strike with: thick before thin. -1 if none are left.
func pick_striker(dir: Vector2) -> int:
	var best := -1
	var most := -INF
	for i in limbs.size():
		var d: Dictionary = limbs[i]
		if d.gone or d.has("root"):
			continue
		var tip_at := Vector2(d.p[3].x, d.p[3].z)
		var score: float = tip_at.dot(dir) + (3.0 if d.thick else 0.0) + randf()
		if score > most:
			most = score
			best = i
	return best

# ---------------- losing limbs ----------------

# What can be hit away from the body: [from, to, radius, limb], flat on the ground plane.
func targets(here: Vector2) -> Array:
	var found := []
	for i in limbs.size():
		var d: Dictionary = limbs[i]
		if d.gone or d.has("root"):
			continue
		if kind == "stump" or d.has("jut") or (i == striker and struck > 0.3):
			var p: Array = d.p
			found.append([here + Vector2(p[0].x, p[0].z), here + Vector2(p[3].x, p[3].z), 0.15 if kind == "stump" else 0.24, i])
	return found

# The limb a shot into the body would tear: one on the side it came from.
func facing(dir: Vector2) -> int:
	var best := -1
	var most := -2.0
	for i in limbs.size():
		var d: Dictionary = limbs[i]
		if d.gone or d.has("root"):
			continue
		var score := randf() * 1.2 if kind == "clump" else -Vector2(d.dir).dot(dir)
		if score > most:
			most = score
			best = i
	return best

# Returns true when the limb comes off.
func wound_limb(i: int, amount: float, dir: Vector2, world: Node3D) -> bool:
	var d: Dictionary = limbs[i]
	d.hurt += amount
	d.flash = 0.6
	if d.hurt < float(T.v.limb_tough) * (2.2 if d.get("thick", false) else 1.0):
		return false
	_detach(d, dir, world)
	return true

func _detach(d: Dictionary, dir: Vector2, world: Node3D) -> void:
	var piece: Node3D = load("res://scripts/flesh.gd").new()
	piece.kind = "scrap"
	world.add_child(piece)
	piece.global_position = global_position
	var shape: Vector4 = d.shape
	shape.x = lerpf(shape.x, shape.y, 0.3)
	var e: Dictionary = piece._limb(shape, {})
	e.p = _rest(d.p, 0.3)
	# Move the origin to the middle of the piece, so it tumbles about itself.
	var mid: Vector3 = (e.p[0] + e.p[3]) / 2.0
	for k in 4:
		e.p[k] -= mid
	e["still"] = e.p.duplicate()
	piece.global_position += mid
	piece.fling = Vector3(dir.x, 0, dir.y) * randf_range(2.0, 4.5) + Vector3(randf_range(-1, 1), randf_range(2.0, 4.0), randf_range(-1, 1))
	piece._send(e)
	d.gone = true
	d.shape = Vector4(d.shape.x, d.shape.x * 0.75, 0.0, 1.0)

func lost() -> int:
	return limbs.filter(func(d: Dictionary) -> bool: return d.gone).size()

func burst(dir: Vector2, world: Node3D) -> void:
	for d in limbs:
		if not d.gone and not d.has("root"):
			_detach(d, (dir + Vector2.from_angle(randf() * TAU)).normalized(), world)

# A shot-off limb: falls, thrashes, goes limp and sinks away.
func _process(delta: float) -> void:
	if kind != "scrap":
		return
	fade += delta
	fling.y -= 16.0 * delta
	position += fling * delta
	var e: Dictionary = limbs[0]
	var thick: float = e.shape.y + e.shape.z
	if position.y < thick * 0.9:
		position.y = thick * 0.9
		fling = Vector3(fling.x * 0.7, maxf(0.0, -fling.y * 0.3), fling.z * 0.7)
		# Lie flat.
		for k in 4:
			e.still[k].y = lerpf(e.still[k].y, 0.0, minf(1.0, delta * 9.0))
	var life := clampf(1.0 - fade / 4.5, 0.0, 1.0) * float(T.v.writhe)
	var f := time + fade * 13.0
	var side: Vector3 = (e.still[3] - e.still[0]).cross(Vector3.UP).normalized()
	for k in 4:
		e.p[k] = e.still[k] + side * sin(f + k * 1.9) * 0.3 * life + Vector3.UP * maxf(0.0, sin(f * 1.3 + k * 2.6)) * 0.35 * life
	if fade > 9.0:
		position.y = thick * 0.9 - (fade - 9.0) * 0.25
		if fade > 11.0:
			queue_free()
			return
	_send(e)
