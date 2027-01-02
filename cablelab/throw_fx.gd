extends Node3D
# The air and light of a throw or a shot: a corkscrew behind the tip, rings of air where it leaves and
# where the loop snaps shut, and streaks off the flying loop. It only watches; it changes nothing.
const Gear := preload("res://gear.gd")
const WARM := Color(1.0, 0.72, 0.42)
const TINT := {"ram": Color(1.0, 0.72, 0.42), "magnet": Color(0.25, 0.55, 1.0), "charge": Color(1.0, 0.30, 0.10)}
const AGE := 0.17                # seconds a streak lasts
const DOTS := 16                 # points along a streak, two edges each, as streak.gdshader wants them

var room: Node3D
var moves: Node3D
var _cork: MeshInstance3D
var _paint: ShaderMaterial
var _from := Vector3.ZERO
var _far := 0.0
var _speed := 30.0
var _age := 9.0
var _rings: Array = []           # {n, m, t, life}
var _flat: ArrayMesh
var _trails: Array = []          # {n, m, pts}
var _mode := ""
var _state := ""
var _cinched := 1.0
var _spit := 0.0

static func on(room_: Node3D, moves_: Node3D) -> Node3D:
	var me: Node3D = load("res://throw_fx.gd").new()
	me.room = room_
	me.moves = moves_
	return me

func _ready() -> void:
	# The corkscrew: two strands, one strip each.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		for i in 220:
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				st.set_uv(Vector2(c[0], (i + c[1]) / 220.0))
				st.set_uv2(Vector2(k, 0))
				st.add_vertex(Vector3.ZERO)
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/corkscrew.gdshader")
	_cork = _put(st.commit(), _paint)
	_cork.visible = false
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			st.set_uv(Vector2((i + c[0]) / 48.0, c[1]))
			st.add_vertex(Vector3.ZERO)
	_flat = st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in DOTS - 1:
		for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			st.set_uv(Vector2((2 * (i + c[1]) + c[0]) / 31.0, 0))
			st.add_vertex(Vector3.ZERO)
	var strip := st.commit()
	for k in 3:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/streak.gdshader")
		var n := _put(strip, m)
		n.visible = false
		_trails.append({"n": n, "m": m, "pts": []})

func _put(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 30, 80))
	add_child(n)
	return n

# A ring of air at a spot, facing `way`.
func ring(at: Vector3, way: Vector3, big: float, life: float, tint: Color, power := 1.0) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/air_ring.gdshader")
	m.set_shader_parameter("big", big)
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	m.set_shader_parameter("power", power)
	var n := _put(_flat, m)
	var up := Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT
	n.transform = Transform3D(Basis.looking_at(way, up), at)
	_rings.append({"n": n, "m": m, "t": 0.0, "life": life})

func step(delta: float) -> void:
	_shot(delta)
	_loop(delta)
	for i in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[i]
		r.t += delta
		r.m.set_shader_parameter("age", minf(1.0, r.t / r.life))
		if r.t >= r.life:
			r.n.queue_free()
			_rings.remove_at(i)
	_mode = moves.mode
	_state = room.state

func _shot(delta: float) -> void:
	_age += delta
	var what: String = moves.TIPS[moves.tip]
	if moves.mode == "fly" and _mode != "fly":
		var way: Vector3 = moves._way
		var tint: Color = TINT[what]
		_from = moves._pos
		_speed = maxf(5.0, moves._speed.length())
		_age = 0.0
		_far = 0.0
		var side := way.cross(Vector3.UP).normalized()
		_paint.set_shader_parameter("side", side)
		_paint.set_shader_parameter("speed", _speed)
		_paint.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		_paint.set_shader_parameter("power", 0.5 + 0.7 * moves._power)
		ring(_from + way * 0.10, way, 0.26 + 0.20 * moves._power, 0.20, WARM, 1.3)
		ring(_from + way * 0.45, way, 0.16 + 0.12 * moves._power, 0.26, WARM, 0.8)
		# The spent air goes out to both sides of the launcher.
		for s: float in [-1.0, 1.0]:
			moves.bang.dust(_from - way * 0.2, 0.16, 4, (side * s - way * 0.5 + Vector3.UP * 0.2).normalized())
	if moves.mode == "fly":
		_far = maxf(_far, _from.distance_to(moves._pos))
		if what == "charge":
			_spit -= delta
			if _spit <= 0.0:
				_spit = 0.05
				moves.bang.sparks(moves._pos, -moves._way, 0.0)
	elif _mode == "fly":
		ring(moves._pos - moves._way * 0.05, moves._way, 0.5, 0.22, TINT[what], 1.2)
	_cork.visible = _age < _far / _speed + 0.34 and _far > 0.05
	if _cork.visible:
		_paint.set_shader_parameter("from", _from)
		_paint.set_shader_parameter("way", (moves._pos - _from).normalized() if moves.mode == "fly" else _paint.get_shader_parameter("way"))
		_paint.set_shader_parameter("far", _far)
		_paint.set_shader_parameter("age", _age)

func _loop(delta: float) -> void:
	var flying: bool = room.state == "fly"
	if flying and _state != "fly":
		for t in _trails:
			t.pts.clear()
		var way: Vector3 = (room._fly_to - room._fly_from).normalized()
		ring(room._fly_from + way * 0.15, way, 0.34, 0.20, WARM, 0.9)
	var at: Array = []
	if flying:
		# The front of the loop and its two sides.
		var ring_: Dictionary = room._ring_now
		var keys := ring_.keys()
		if keys.size() > 4:
			for f: float in [0.5, 0.22, 0.78]:
				at.append(ring_[keys[int(f * (keys.size() - 1))]])
	var eye: Vector3 = room.cam.global_position
	for k in _trails.size():
		var t: Dictionary = _trails[k]
		for p in t.pts:
			p.t += delta
		if at.size() > k:
			t.pts.push_front({"p": at[k], "t": 0.0})
		while t.pts.size() > 0 and (t.pts[-1].t > AGE or t.pts.size() > 40):
			t.pts.pop_back()
		t.n.visible = t.pts.size() > 2
		if not t.n.visible:
			continue
		var out: Array = []
		for i in DOTS:
			var x: float = i * (t.pts.size() - 1) / (DOTS - 1.0)
			var a: Dictionary = t.pts[int(x)]
			var b: Dictionary = t.pts[mini(int(x) + 1, t.pts.size() - 1)]
			var p: Vector3 = a.p.lerp(b.p, x - int(x))
			var old := clampf(lerpf(a.t, b.t, x - int(x)) / AGE, 0.0, 1.0)
			var along: Vector3 = t.pts[maxi(0, int(x) - 1)].p - t.pts[mini(int(x) + 1, t.pts.size() - 1)].p
			var across := along.cross(eye - p).normalized() * 0.032 * (1.0 - old)
			var lit := (0.85 if k == 0 else 0.6) * pow(1.0 - old, 1.6)
			out.append(Vector4(p.x + across.x, p.y + across.y, p.z + across.z, lit))
			out.append(Vector4(p.x - across.x, p.y - across.y, p.z - across.z, lit))
		t.m.set_shader_parameter("pts", out)
	# It snaps shut.
	if room.state == "hooked" and _cinched < 1.0 and room._cinch >= 1.0:
		var spot: Vector3 = room._spot(room.hooked)
		ring(spot, Vector3.UP, 1.0 * room._wide() + 0.55, 0.26, WARM, 1.3)
		for s in 3:
			var out_ := Vector3.RIGHT.rotated(Vector3.UP, TAU * s / 3.0 + 0.5)
			moves.bang.sparks(spot + out_ * room._wide(), out_, 0.12)
		moves.bang.dust(spot, 0.28, 7)
	_cinched = room._cinch if room.state == "hooked" else 0.0
