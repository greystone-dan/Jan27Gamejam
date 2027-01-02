extends Node3D
# The air of the room, simulated on the graphics card: one small box of moving air that carries smoke, fire,
# dust, electricity and every spark. Blasts, bullets, robots and the coil all push the same air, so each
# effect moves the others. scripts/wind_pass.gd runs it; this script says what goes in.
#
# Needs the Forward+ renderer. Everywhere else `can()` is false and fx.gd keeps its plain effects.
const Pass := preload("res://scripts/wind_pass.gd")
const T := preload("res://scripts/tune.gd")
const Boom := preload("res://scripts/boom.gd")

# Cells across, up and deep, their size in metres, pressure passes, steps per second, picture size divider.
const LEVELS := [
	{"dims": Vector3i(64, 24, 52), "cell": 0.28, "passes": 7, "rate": 30.0, "shrink": 3, "bits": 6144},
	{"dims": Vector3i(92, 28, 72), "cell": 0.2, "passes": 8, "rate": 36.0, "shrink": 2, "bits": 12288},
	{"dims": Vector3i(120, 32, 96), "cell": 0.15, "passes": 10, "rate": 45.0, "shrink": 2, "bits": 12288},
]
const LAMPS := 16
const SHAPES := 96
const FIRES := 5
# How long after the last puff there can still be something to see.
const LINGER := 14.0

var quality := 2
var air: Pass
var camera: Camera3D
var env: WorldEnvironment
# Solid things. `still` are boxes [middle, half size, turn]; `movers` returns [place, radius, height, speed].
var still: Array = []
var movers := Callable()
var ion_color := Color(0.25, 0.75, 1.0)
var frame := Transform3D()       # where the air's own turned box stands in the world
var into := Transform3D()        # and back
var corner := Vector3.ZERO
var clock := 0.0
var rng := RandomNumberGenerator.new()

var _show: ShaderMaterial
var _spark: ShaderMaterial
var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _sheet: MeshInstance3D
var _seen := [RID(), RID()]      # the pictures the shaders are looking at now
var _moved := Vector3i.ZERO
var _left := 0.0
var _smoked := false
var _until := -1.0
var _glow_until := -1.0
var _bits_until := -1.0
var _next_bit := 0
var _frame_no := 0
var _sources: Array[PackedByteArray] = []
var _throws: Array[PackedByteArray] = []
var _burners: Array[Dictionary] = []
var _fronts: Array[Dictionary] = []
var _fires: Array[OmniLight3D] = []
var _fire_now: Array[Dictionary] = []
var _later: Array = []
var _heard := PackedFloat32Array()
var _lamps: Array = []
# The player: smoke between them and the camera thins out.
var hero: Node3D
var _lamps_at := 0.0

func setup(cam: Camera3D, world_env: WorldEnvironment) -> void:
	camera = cam
	env = world_env
	air = Pass.new()
	air.on_lamps = func(f: PackedFloat32Array) -> void: _hear.call_deferred(f)
	var c := env.compositor if env.compositor else Compositor.new()
	c.compositor_effects = c.compositor_effects + [air]
	env.compositor = c
	_show = ShaderMaterial.new()
	_show.shader = preload("res://shaders/wind/show.gdshader")
	# After marks, grates and glass, which it covers; before tracers, flashes and sparks, which shine through.
	_show.render_priority = 20
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	sheet.material = _show
	var mi := MeshInstance3D.new()
	mi.mesh = sheet
	mi.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visible = false
	_sheet = mi
	add_child(mi)
	_spark = ShaderMaterial.new()
	_spark.shader = preload("res://shaders/wind/spark.gdshader")
	_spark.render_priority = 32
	for i in FIRES:
		var l := OmniLight3D.new()
		l.visible = false
		l.light_energy = 0.0
		l.shadow_enabled = i == 0
		l.set_meta("fire", true)
		# Lit fog round each light would hide the fire itself.
		l.light_volumetric_fog_energy = 0.12
		l.omni_attenuation = 1.3
		add_child(l)
		_fires.append(l)
		_fire_now.append({"at": Vector3.ZERO, "power": 0.0, "color": Color.ORANGE})
	set_quality(quality)

func _exit_tree() -> void:
	if air:
		air.enabled = false
		if is_instance_valid(env) and env.compositor:
			env.compositor.compositor_effects = env.compositor.compositor_effects.filter(func(e: CompositorEffect) -> bool: return e != air)
		_sheet.visible = false
		_mmi.visible = false
		for m: ShaderMaterial in [_show, _spark]:
			m.set_shader_parameter("picture", null)
			m.set_shader_parameter("picture_depth", null)
		_show.set_shader_parameter("lit", null)
		RenderingServer.call_on_render_thread(air.let_go)

func set_quality(q: int) -> void:
	quality = clampi(q, 0, LEVELS.size() - 1)
	var l: Dictionary = LEVELS[quality]
	air.dims = l.dims
	air.cell = l.cell
	air.passes = l.passes
	air.shrink = l.shrink
	air.grid = PackedByteArray()
	_until = -1.0
	if _mm == null or _mm.instance_count != l.bits:
		if _mmi:
			_mmi.queue_free()
		_mm = MultiMesh.new()
		_mm.transform_format = MultiMesh.TRANSFORM_3D
		_mm.use_colors = true
		_mm.use_custom_data = true
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		quad.material = _spark
		_mm.mesh = quad
		_mm.instance_count = l.bits
		_mmi = MultiMeshInstance3D.new()
		_mmi.multimesh = _mm
		_mmi.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))
		_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_mmi.visible = false
		add_child(_mmi)
		air.bits = l.bits
		_next_bit = 0
		air.shown = RenderingServer.multimesh_get_buffer_rd_rid(_mm.get_rid())

# ---------------- what goes in ----------------

# Everything along the line a to b, out to `radius`. `add` is smoke, heat, fuel and dust. `more` may hold:
# vel (speed it is given) and mix (how firmly), out (outward speed), ions, swell, swirl, rag (0 to 1, how uneven),
# brief (it only disturbs what is there, and keeps nothing going).
func puff(a: Vector3, b: Vector3, radius: float, add: Vector4, more := {}) -> void:
	var p := into * a
	var q := into * b
	var cell: float = air.cell
	radius = maxf(radius, cell * 1.3)
	var reach := radius * (1.0 + 0.5 * float(more.get("rag", 0.0)))
	var low := Vector3i(((p.min(q) - Vector3.ONE * reach - corner) / cell).floor())
	var high := Vector3i(((p.max(q) + Vector3.ONE * reach - corner) / cell).ceil())
	low = low.clamp(Vector3i.ZERO, air.dims)
	high = high.clamp(Vector3i.ZERO, air.dims)
	var groups := (high - low + Vector3i(3, 3, 3)) / 4
	if high.x <= low.x or high.y <= low.y or high.z <= low.z or _sources.size() > 90:
		return
	var vel: Vector3 = into.basis * (more.get("vel", Vector3.ZERO) as Vector3)
	var s := PackedInt32Array([low.x, low.y, low.z, int(float(more.get("rag", 0.0)) * 100.0)]).to_byte_array()
	s.append_array(PackedFloat32Array([p.x, p.y, p.z, radius, q.x, q.y, q.z, more.get("mix", 0.0), vel.x, vel.y, vel.z, more.get("out", 0.0),
		add.x, add.y, add.z, add.w, more.get("ions", 0.0), more.get("swell", 0.0), more.get("swirl", 0.0), rng.randf() * 7.0]).to_byte_array())
	s.append_array(PackedInt32Array([groups.x, groups.y, groups.z]).to_byte_array())
	_sources.append(s)
	if add.y > 0.0 or add.z > 0.0 or more.get("ions", 0.0) > 0.0:
		_glow_until = clock + 4.0
	if not more.get("brief", false) and (add != Vector4.ZERO or more.get("ions", 0.0) > 0.0):
		_until = maxf(_until, clock + LINGER)

# A pressure front: `reach` metres in `seconds`, throwing the air at up to `speed` and lifting `dust`.
func front(at: Vector3, reach: float, seconds: float, speed: float, dust: float) -> void:
	_fronts.append({"at": at, "reach": reach, "all": seconds, "speed": speed, "dust": dust, "from": clock, "was": 0.0, "seed": rng.randf() * 5.0})
	_until = maxf(_until, clock + (LINGER if dust > 0.0 else seconds + 0.5))

func _advance() -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	var cell: float = air.cell
	for i in range(_fronts.size() - 1, -1, -1):
		var f := _fronts[i]
		var k: float = (clock - f.from + 0.012) / f.all
		var now: float = f.reach * Boom.front_at(k)
		var p: Vector3 = into * (f.at as Vector3)
		var low := Vector3i(((p - Vector3.ONE * (now + cell) - corner) / cell).floor()).clamp(Vector3i.ZERO, air.dims)
		var high := Vector3i(((p + Vector3.ONE * (now + cell) - corner) / cell).ceil()).clamp(Vector3i.ZERO, air.dims)
		if high.x > low.x and high.y > low.y and high.z > low.z:
			var s := PackedInt32Array([low.x, low.y, low.z, 0]).to_byte_array()
			# The wind behind it dies down as the front slows.
			s.append_array(PackedFloat32Array([p.x, p.y, p.z, f.was, now, f.speed * (1.0 - 0.8 * minf(k, 1.0)), f.dust, f.seed, 0.35 + now * 0.3, f.reach, 0.0, 0.0]).to_byte_array())
			var groups := (high - low + Vector3i(3, 3, 3)) / 4
			s.append_array(PackedInt32Array([groups.x, groups.y, groups.z]).to_byte_array())
			out.append(s)
		f.was = now
		if k >= 1.0:
			_fronts.remove_at(i)
	return out

# Sparks. A spread below 0 throws them out flat all round `dir`, like a splash. `more` may hold: wind (how much the air carries them), size, vel (added to all), bounce, radius.
func sparks(at: Vector3, dir: Vector3, count: int, speed: float, spread: float, life: float, heat := 1.3, tint := Color(1, 1, 1), more := {}) -> void:
	count = mini(roundi(count * float(T.v.sparks)) * 3, 4096)
	if count <= 0 or _throws.size() > 90:
		return
	var p := into * at
	var d := into.basis * dir
	var v: Vector3 = into.basis * (more.get("vel", Vector3.ZERO) as Vector3)
	var s := PackedInt32Array([_next_bit, count, air.bits, rng.randi() & 0xffffff]).to_byte_array()
	s.append_array(PackedFloat32Array([p.x, p.y, p.z, more.get("radius", 0.02), d.x, d.y, d.z, speed, spread, life * float(T.v.spark_life), heat, more.get("wind", 1.2),
		tint.r, tint.g, tint.b, float(more.get("size", 1.0)) * float(T.v.spark_size), v.x, v.y, v.z, more.get("bounce", 0.45)]).to_byte_array())
	_throws.append(s)
	_next_bit = (_next_bit + count) % air.bits
	_bits_until = maxf(_bits_until, clock + life * 2.0 + 0.5)

# Something that goes on burning or smoking for a while: a jet out of a blast, a smoking wreck, a flying lump.
# `where` may be a place or a function giving one (or null once it is gone).
func burner(where: Variant, seconds: float, radius: float, add: Vector4, more := {}) -> Dictionary:
	var b := {"where": where, "left": seconds, "all": maxf(seconds, 0.01), "radius": radius, "add": add, "more": more, "was": null}
	_burners.append(b)
	if _burners.size() > 60:
		_burners.pop_front()
	return b

func v_clear() -> float:
	return clampf(float(T.v.get("air_clear", 0.8)), 0.0, 1.0)

# Whether there may be anything in the air to see.
func smoky() -> bool:
	return clock < _until

# Calls `what` after a moment of game time.
func later(seconds: float, what: Callable) -> void:
	_later.append([clock + seconds, what])

func _burn(delta: float) -> void:
	for i in range(_burners.size() - 1, -1, -1):
		var b := _burners[i]
		b.left -= delta
		var at: Variant = b.where.call() if b.where is Callable else b.where
		if b.left <= 0.0 or at == null:
			_burners.remove_at(i)
			continue
		var k: float = b.left / b.all
		var more: Dictionary = b.more
		if more.has("run"):
			b.where = at + more.run * delta
			more.run = more.run * exp(-delta * float(more.get("slow", 0.0))) + Vector3.DOWN * float(more.get("fall", 0.0)) * delta
			if (b.where as Vector3).y < 0.1:
				b.where.y = 0.1
				more.run.y = absf(more.run.y) * 0.3
		var from: Vector3 = at if b.was == null else b.was
		if from.distance_to(at) > 2.5:
			from = at
		b.was = at
		# Amounts are per second, and die away.
		var fade := k if more.get("fade", true) else 1.0
		var m := more.duplicate()
		for key in ["ions", "swell"]:
			if m.has(key):
				m[key] = float(m[key]) * delta * fade
		puff(from, at, b.radius * (0.6 + 0.4 * k), b.add * delta * fade, m)

func stop() -> void:
	_burners.clear()
	_later.clear()
	_fronts.clear()
	_sources.clear()
	_throws.clear()
	_until = -1.0
	_bits_until = -1.0
	_glow_until = -1.0
	_lamps.clear()
	_heard = PackedFloat32Array()
	air.throws.clear()
	air.sources.clear()
	air.step_now = false
	air.awake = false
	air.wipe = true
	air.sweep = true
	_sheet.visible = false
	_mmi.visible = false

# What it costs, for the lab page: thousandths of a second on the graphics card.
func report() -> String:
	var c: Dictionary = air.cost
	var sum := 0.0
	for k in c:
		sum += c[k]
	var l: Dictionary = LEVELS[quality]
	return "Smoke and sparks cost %.1f ms a frame on this card (moving air %.1f, sparks %.1f, drawing %.1f), %d%% of the room in use. %d FPS, quality %d%s" % [
		sum, c.get("moved", 0.0), c.get("sparks", 0.0), c.get("drawn", 0.0), roundi(air.share * 100.0), Engine.get_frames_per_second(), quality, ", lowered to keep up" if lowered else ""]

# Steps down a level when the card cannot keep up while there is smoke about. Never by itself back up.
var lowered := false
var _slow := 0.0
func _keep_up(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	# A film renders slower than it plays, which says nothing about the machine.
	if Engine.has_meta("film") or quality == 0:
		return
	_slow = maxf(0.0, _slow + (real if smoky() and Engine.get_frames_per_second() < 50.0 else -real * 0.1))
	# The change clears the air, so it waits for five seconds without new smoke, unless the fight never lets up.
	if _slow > 1.5 and clock > _until - LINGER + 5.0 or _slow > 12.0:
		_slow = 0.0
		lowered = true
		set_quality(quality - 1)

# ---------------- every frame ----------------

func _process(delta: float) -> void:
	clock += delta
	if int(T.v.air_quality) != _asked_quality:
		_asked_quality = int(T.v.air_quality)
		lowered = false
		set_quality(_asked_quality)
	_frame_no += 1
	_follow()
	for i in range(_later.size() - 1, -1, -1):
		if clock >= _later[i][0]:
			_later.pop_at(i)[1].call()
	_burn(delta)
	var smoking := clock < _until
	if smoking and not _smoked:
		# Nothing has been seen for a while: start from still, clean air.
		air.wipe = true
		_moved = Vector3i.ZERO
	_smoked = smoking
	var flying := clock < _bits_until or not _throws.is_empty()
	var ready := _look_up()
	_sheet.visible = ready and smoking
	_mmi.visible = ready and flying
	# With smoke all over the room the air moves in fewer steps, and the pressure is worked out a little less finely.
	var rate: float = LEVELS[quality].rate * lerpf(1.0, 0.68, smoothstep(0.25, 0.6, air.share))
	air.passes = roundi(lerpf(LEVELS[quality].passes, 6.0, smoothstep(0.4, 0.75, air.share)))
	air.spread_out = Engine.get_frames_per_second() > rate * 1.2 and not Engine.has_meta("film")
	_left += delta
	air.since = 0.0
	if (smoking or flying) and _left >= 1.0 / rate - 0.002:
		air.step_now = true
		air.glows = clock < _glow_until
		air.shapes = _solids()
		air.sources = _sources
		_sources = []
		air.fronts = _advance()
		_send(minf(_left, 1.0 / 28.0), delta)
		_left = 0.0
		_moved = Vector3i.ZERO
	else:
		if not (smoking or flying):
			_sources.clear()
			_left = 0.0
		air.since = minf(_left, 0.05)
		_send(0.0, delta)
	air.awake = smoking or flying
	air.throws = _throws
	air.fly_now = true
	_throws = []
	air.into = into
	if is_instance_valid(hero):
		var h := into * (hero.global_position + Vector3.UP * 0.9)
		air.hero = Vector4(h.x, h.y, h.z, v_clear())
	_show.set_shader_parameter("to_air", Projection(into))
	_show.set_shader_parameter("corner", corner)
	_show.set_shader_parameter("span", Vector3(air.dims) * air.cell)
	_light_fires(delta)
	_keep_up(delta)

# The pictures are made on the graphics card and made again when the window changes size.
func _look_up() -> bool:
	if not air.picture.is_valid() or not air.tex.has("lit"):
		return false
	if _seen[0] != air.picture or _seen[1] != air.tex.lit:
		_seen = [air.picture, air.tex.lit]
		var a := Texture2DRD.new()
		a.texture_rd_rid = air.picture
		var b := Texture2DRD.new()
		b.texture_rd_rid = air.picture_depth
		var c := Texture3DRD.new()
		c.texture_rd_rid = air.tex.lit
		for m: ShaderMaterial in [_show, _spark]:
			m.set_shader_parameter("picture", a)
			m.set_shader_parameter("picture_depth", b)
		_show.set_shader_parameter("lit", c)
	return true

# The box of air stays round what the camera looks at, moving by whole cells so nothing in it is disturbed.
func _follow() -> void:
	var yaw := camera.global_rotation.y
	frame = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	into = frame.affine_inverse()
	_mmi.transform = frame
	var way := -camera.global_basis.z
	var eye := camera.global_position
	var at := eye + way * (eye.y / maxf(0.1, -way.y)) if way.y < -0.1 else eye + way * 8.0
	var p := into * at
	var size := Vector3(air.dims) * air.cell
	var want := Vector3(p.x - size.x * 0.5, -0.0, p.z - size.z * 0.5)
	var cells := Vector3i(((want - corner) / air.cell).round())
	# A little slack, so it does not step back and forth.
	cells.x = 0 if absi(cells.x) < 3 else cells.x
	cells.z = 0 if absi(cells.z) < 3 else cells.z
	corner += Vector3(cells) * air.cell
	_moved += cells

func _solids() -> PackedByteArray:
	var f := PackedFloat32Array()
	var size := Vector3(air.dims) * air.cell
	var mid := corner + size * 0.5
	var yaw := frame.basis.get_euler().y
	var count := 0
	var all: Array = movers.call() if movers.is_valid() else []
	for m in all:
		var p := into * (m[0] as Vector3)
		if absf(p.x - mid.x) > size.x * 0.5 + 1.0 or absf(p.z - mid.z) > size.z * 0.5 + 1.0 or count >= SHAPES:
			continue
		var v := into.basis * (m[3] as Vector3)
		f.append_array([p.x, p.y + m[2] * 0.5, p.z, 0.0, m[1], m[2] * 0.5, m[1], 1.0, v.x, v.y, v.z, 0.0])
		count += 1
	for s in still:
		var p := into * (s[0] as Vector3)
		var h: Vector3 = s[1]
		var far := Vector2(h.x, h.z).length()
		if absf(p.x - mid.x) > size.x * 0.5 + far or absf(p.z - mid.z) > size.z * 0.5 + far or count >= SHAPES:
			continue
		f.append_array([p.x, p.y, p.z, yaw - float(s[2]), h.x, h.y, h.z, 0.0, 0.0, 0.0, 0.0, 0.0])
		count += 1
	_shape_count = count
	return f.to_byte_array()

var _shape_count := 0
var _asked_quality := -1

var _watching := false

func _new_lamp(n: Node) -> void:
	if n is Light3D and not _lamps.has(n):
		_lamps.append(n)

# The lights of the room that matter most here, so smoke takes their colour.
func _find_lamps() -> Array:
	if not _watching:
		# Every lamp there is, once, and from then on each new one as it arrives: looking through the whole
		# room again took three thousandths of a second.
		_watching = true
		_lamps = get_tree().root.find_children("*", "Light3D", true, false)
		get_tree().node_added.connect(_new_lamp)
	if clock >= _lamps_at:
		_lamps_at = clock + 2.0
		_lamps = _lamps.filter(func(l: Variant) -> bool:
			return is_instance_valid(l) and not l is DirectionalLight3D and not l.has_meta("fire"))
	var size := Vector3(air.dims) * air.cell
	var mid := corner + size * 0.5
	var best := []
	for l: Variant in _lamps:
		if not is_instance_valid(l) or not l.is_inside_tree() or not l.is_visible_in_tree() or l.light_energy < 0.02 or l.has_meta("fire"):
			continue
		var reach: float = l.omni_range if l is OmniLight3D else l.spot_range
		var p := into * (l.global_position as Vector3)
		var gap := ((p - mid).abs() - size * 0.5).max(Vector3.ZERO).length()
		if gap >= reach:
			continue
		best.append([l.light_energy * (1.0 - gap / reach) * reach, l, p, reach])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return best.slice(0, LAMPS)

func _send(dt: float, delta: float) -> void:
	var d: Vector3i = air.dims
	var lamps := _find_lamps() if clock < _until else []
	var v := T.v
	var b := PackedInt32Array([d.x, d.y, d.z, lamps.size()]).to_byte_array()
	var f := PackedFloat32Array([corner.x, corner.y, corner.z, air.cell,
		_moved.x, _moved.y, _moved.z, _shape_count,
		dt, clock, _frame_no % 1024, delta,
		v.get("air_rise", 7.0), v.get("air_weight", 0.06), v.get("air_curl", 9.0), v.get("air_cool", 1.7),
		v.get("air_burn", 9.0), v.get("air_burn_heat", 1.1), v.get("air_soot", 0.75), v.get("air_swell", 1.0),
		v.get("air_smoke_fade", 0.7), v.get("air_dust_fade", 0.6), v.get("air_ion_fade", 2.2), v.get("air_drag", 0.12),
		v.get("air_thick", 6.0) * float(v.smoke), v.get("air_detail", 0.5), v.get("air_fire", 3.0), v.get("air_ions", 1.0),
		ion_color.r, ion_color.g, ion_color.b, 0.6,
		_ambient.r, _ambient.g, _ambient.b, v.get("air_glow", 0.35)])
	for l in lamps:
		var n: Light3D = l[1]
		# Held down when strong, or a torch turns every puff of dust into a white wall.
		var glare := n.light_energy * n.light_volumetric_fog_energy
		var c := n.light_color * minf(2.4, glare / (1.0 + glare * 0.16))
		var way := into.basis * -n.global_basis.z if n is SpotLight3D else Vector3.ZERO
		f.append_array([l[2].x, l[2].y, l[2].z, l[3], c.r, c.g, c.b, 1.0, way.x, way.y, way.z, cos(deg_to_rad(n.spot_angle)) if n is SpotLight3D else -2.0])
	b.append_array(f.to_byte_array())
	air.grid = b

var _ambient := Color(0.22, 0.24, 0.28)

# ---------------- the fire lights the room ----------------

func _hear(f: PackedFloat32Array) -> void:
	_heard = f

func _light_fires(delta: float) -> void:
	var found := []
	for i in _heard.size() / 8:
		var power := _heard[i * 8 + 3]
		if power > 0.02:
			found.append([power, Vector3(_heard[i * 8 + 4], _heard[i * 8 + 5], _heard[i * 8 + 6]), Color(_heard[i * 8], _heard[i * 8 + 1], _heard[i * 8 + 2])])
	_heard = PackedFloat32Array() if clock > _until else _heard
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in FIRES:
		var now := _fire_now[i]
		var want := 0.0
		if i < found.size():
			var sum: Color = found[i][2]
			var top := maxf(0.0001, maxf(sum.r, maxf(sum.g, sum.b)))
			want = minf(5.0, sqrt(top) * 0.9 * float(T.v.get("air_light", 1.0)))
			var at: Vector3 = frame * (found[i][1] as Vector3)
			now.at = at if now.power < 0.05 else (now.at as Vector3).lerp(at, minf(1.0, delta * 14.0))
			now.color = Color(sum.r / top, sum.g / top, sum.b / top)
		now.power = lerpf(now.power, want, minf(1.0, delta * (40.0 if want > now.power else 12.0)))
		var l := _fires[i]
		l.visible = now.power > 0.03
		if l.visible:
			l.position = now.at + Vector3.UP * 0.35
			l.light_color = (now.color as Color).lerp(Color(1.0, 0.5, 0.18), 0.65)
			# Fire never burns evenly.
			l.light_energy = now.power * (0.86 + 0.14 * sin(clock * 31.0 + i * 2.0) * sin(clock * 17.3 + i))
			l.omni_range = clampf(3.5 + now.power * 1.5, 3.5, 11.0)
