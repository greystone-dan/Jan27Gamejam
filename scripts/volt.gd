extends Node3D
# Electricity for the club: the loop is a circuit. Current leaves the fist along one strand, goes round the
# fold and comes back along the other. Drop-in, needs only the points of the loop:
#   var volt := preload("res://volt.gd").new(); add_child(volt)
#   volt.drive(delta, points, swinging, camera)     every frame, after the arm has moved. points: world places
#                                                   along the loop, fist to fold to fist. Empty hides it.
#   volt.burst(at, way, size)                       when it hits something
#   volt.v.glow = 2.0                               any number in GROUPS; volt.preset(n); volt.code() to share
# volt.power is how hard it is running now, 0 to 1. Its light and the cable's own glow follow it.

# Group name, then rows of: name, starting value, label, min, max, step
const GROUPS := [
	["Power", [
		["power", 1.0, "Overall power", 0.0, 2.0, 0.05],
		["idle", 0.5, "Power when he just holds it", 0.0, 1.0, 0.05],
		["rise", 0.08, "Time to charge up (seconds)", 0.01, 0.6, 0.01],
		["fade", 0.45, "Time to die down (seconds)", 0.05, 2.0, 0.05],
		["flicker", 0.35, "Flicker", 0.0, 1.0, 0.05],
		["buzz", 24.0, "Jumps per second", 4.0, 60.0, 1.0],
	]],
	["Color", [
		["hue", 0.53, "Neon color", 0.0, 1.0, 0.01],
		["hue2", 0.72, "Second color (arcs and trail)", 0.0, 1.0, 0.01],
		["rich", 0.95, "How strong the color is", 0.0, 1.0, 0.05],
		["white", 0.7, "White-hot middle", 0.0, 1.0, 0.05],
	]],
	["Current", [
		["speed", 7.0, "Speed round the loop (metres a second)", 0.0, 30.0, 0.5],
		["pulses", 3.0, "Pulses on the loop", 1.0, 12.0, 1.0],
		["pulse_long", 0.3, "Length of a pulse", 0.05, 1.0, 0.05],
		["steady", 0.25, "Glow between the pulses", 0.0, 1.0, 0.05],
		["climb", 2.0, "Arcs climbing between the strands", 0.0, 8.0, 1.0],
		["stripes", 0.85, "Yellow stripes turn to neon", 0.0, 1.0, 0.05],
		["through", 0.7, "Current along the whole cable", 0.0, 2.0, 0.05],
	]],
	["Neon", [
		["glow", 1.0, "Brightness", 0.0, 4.0, 0.05],
		["halo", 1.0, "Soft glow round it", 0.0, 4.0, 0.05],
		["wide", 0.26, "Width of the glow (metres)", 0.05, 1.0, 0.01],
		["bloom", 0.7, "Screen glow", 0.0, 3.0, 0.05],
		["light", 2.0, "Light on the room", 0.0, 10.0, 0.1],
		["light_far", 4.0, "How far that light reaches", 1.0, 12.0, 0.25],
	]],
	["Arcs", [
		["crawl", 5.0, "Arcs crawling along it", 0.0, 16.0, 1.0],
		["cross", 3.0, "Arcs across the loop", 0.0, 12.0, 1.0],
		["ground", 1.5, "Arcs to the floor and metal", 0.0, 8.0, 0.25],
		["reach", 0.9, "How far those jump (metres)", 0.2, 3.0, 0.05],
		["jump", 0.10, "How far arcs stand off", 0.02, 0.5, 0.01],
		["jag", 1.0, "Jaggedness", 0.0, 3.0, 0.05],
		["fork", 0.35, "Forks", 0.0, 1.0, 0.05],
		["cling", 0.5, "Arcs left on what he hits (seconds)", 0.0, 3.0, 0.1],
		["thick", 0.07, "Arc thickness", 0.02, 0.3, 0.01],
	]],
	["Sparks", [
		["sparks", 70.0, "Sparks a second in a swing", 0.0, 400.0, 5.0],
		["drip", 6.0, "Sparks a second when held", 0.0, 100.0, 1.0],
		["hit_sparks", 60.0, "Sparks on a hit", 0.0, 200.0, 5.0],
		["spark_speed", 3.5, "Spark speed", 0.5, 14.0, 0.25],
		["spark_life", 0.5, "Spark life (seconds)", 0.1, 2.0, 0.05],
		["spark_size", 1.0, "Spark size", 0.3, 4.0, 0.1],
		["spark_fall", 9.0, "Spark gravity", -5.0, 25.0, 0.5],
		["spark_bounce", 0.45, "Spark bounce", 0.0, 0.95, 0.05],
	]],
	["Blur", [
		["blur", 1.0, "Motion blur", 0.0, 1.0, 0.05],
		["shutter", 0.03, "Blur length (seconds)", 0.005, 0.12, 0.005],
		["trail", 1.0, "Light trail", 0.0, 4.0, 0.05],
		["trail_long", 0.16, "Trail length (seconds)", 0.03, 0.8, 0.01],
		["streaks", 0.6, "Streaks in the trail", 0.0, 1.0, 0.05],
		["hit_flash", 1.0, "Flash on a hit", 0.0, 3.0, 0.1],
	]],
]
# What each look changes from the starting values.
const PRESETS := [
	["BLUE ARC", {}],
	["NEON PINK", {"hue": 0.9, "hue2": 0.55, "halo": 1.6, "glow": 1.3, "steady": 0.8, "crawl": 2.0, "cross": 1.0, "flicker": 0.1, "trail": 1.6, "sparks": 30.0}],
	["TOXIC", {"hue": 0.33, "hue2": 0.2, "pulses": 6.0, "speed": 4.0, "halo": 1.3, "spark_fall": 3.0, "spark_life": 0.9, "trail_long": 0.28}],
	["HOT WIRE", {"hue": 0.07, "hue2": 0.01, "white": 1.0, "steady": 0.9, "pulses": 1.0, "crawl": 1.0, "cross": 0.0, "ground": 0.5, "sparks": 180.0, "hit_sparks": 120.0, "drip": 20.0}],
	["OVERLOAD", {"power": 1.4, "crawl": 12.0, "cross": 8.0, "ground": 5.0, "reach": 1.6, "jump": 0.2, "jag": 1.8, "fork": 0.7, "sparks": 220.0, "flicker": 0.7, "buzz": 34.0, "light": 4.5, "hue2": 0.6}],
	["CLEAN NEON", {"hue": 0.5, "hue2": 0.5, "steady": 1.0, "pulse_long": 1.0, "flicker": 0.0, "crawl": 0.0, "cross": 0.0, "ground": 0.0, "sparks": 0.0, "drip": 0.0, "halo": 2.0, "cling": 0.0, "climb": 0.0, "hit_flash": 0.6, "trail": 1.8, "streaks": 0.1}],
]
const ROWS := 9                  # places along the club the sweep is built from
const MOST := 320                # sparks alive at once
const RC := 0.036                # cable radius

var v := {}
var power := 0.0
var floor_at := 0.0
# Metal close enough to arc to, as world places. The owner keeps this up to date, or leaves it empty.
var metal: Array = []
var cable: ShaderMaterial        # the whole cable's material, if it should carry current too
var environment: Environment     # the room's, if Screen glow should work

var _ribbon := ArrayMesh.new()
var _sweep := ArrayMesh.new()
var _rm: ShaderMaterial
var _sm: ShaderMaterial
var _bm: ShaderMaterial
var _sheet: MeshInstance3D
var _smear: MeshInstance3D
var _lamps: Array[OmniLight3D] = []
var _flash: OmniLight3D
var _flash_left := 0.0
var _clock := 0.0
var _flow := 0.0
var out := 0.0                  # the loop's length in the cable shader's own metres, for the stripes
var _beat := 0.0
var _flick := 1.0
var _bolts: Array = []           # [points, color, strength]
var _clings: Array = []          # [places, seconds left, seconds in all]
var _hits: Array = []            # [points, color, strength, seconds left, seconds in all]
var _sparks: Array = []          # [place, speed, seconds left, seconds in all, white]
var _owed := 0.0
var _past: Array = []            # [clock, row of places], newest first
var _was_on := false
# The ribbons being built this frame.
var _vs := PackedVector3Array()
var _cs := PackedColorArray()
var _us := PackedVector2Array()
var _is := PackedInt32Array()
var _eye := Vector3.ZERO

func _init() -> void:
	for g in GROUPS:
		for r in g[1]:
			v[r[0]] = r[1]

func _ready() -> void:
	top_level = true
	_rm = _mat("volt_ribbon", 2)
	_sm = _mat("volt_sweep", 1)
	_bm = _mat("volt_blur", 0)
	_add(_ribbon, _rm)
	_sheet = _add(_sweep, _sm)
	_smear = _add(_sweep, _bm)
	for i in 3:
		var l := OmniLight3D.new()
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.omni_attenuation = 1.4
		add_child(l)
		if i < 2:
			_lamps.append(l)
		else:
			_flash = l

func _mat(file: String, order: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load((get_script() as Script).resource_path.get_base_dir().replace("scripts", "").trim_suffix("/") + "/shaders/%s.gdshader" % file)
	m.render_priority = order
	return m

func _add(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)
	add_child(n)
	return n

# ---------------- looks to choose from ----------------

func reset() -> void:
	for g in GROUPS:
		for r in g[1]:
			v[r[0]] = r[1]

func preset(n: int) -> void:
	reset()
	for k in PRESETS[n][1]:
		v[k] = PRESETS[n][1][k]

func shuffle() -> void:
	for g in GROUPS:
		for r in g[1]:
			if r[0] in ["power", "rise", "fade", "blur", "bloom", "buzz"]:
				continue
			# Mostly the low half, so it is not all a white-out.
			var u := randf() if g[0] == "Color" else pow(randf(), 1.8)
			v[r[0]] = snappedf(lerpf(r[3], r[4], u), r[5])

# Only what differs from the starting values, short enough to send in a message.
func code() -> String:
	var out := PackedStringArray()
	for g in GROUPS:
		for r in g[1]:
			if not is_equal_approx(v[r[0]], r[1]):
				out.append("%s=%s" % [r[0], String.num(v[r[0]], 3)])
	return "volt " + " ".join(out) if out.size() else "volt (starting values)"

func color(second := false) -> Color:
	return Color.from_hsv(fposmod(v.hue2 if second else v.hue, 1.0), v.rich, 1.0)

# ---------------- every frame ----------------

func drive(dt: float, p: PackedVector3Array, swinging: bool, camera: Camera3D) -> void:
	_clock += dt
	_eye = camera.global_position
	var on := p.size() > 8
	var goal := 0.0 if not on else (1.0 if swinging else float(v.idle))
	power = move_toward(power, goal, dt / maxf(0.01, v.rise if goal > power else v.fade))
	var run := power * float(v.power)
	_flow += dt * float(v.speed)
	_beat += dt * float(v.buzz)
	_past_one(dt, p if on else PackedVector3Array())
	if _beat >= 1.0:
		_beat = fmod(_beat, 1.0)
		_flick = 1.0 - float(v.flicker) * pow(randf(), 2.0)
		_bolts.clear()
		if on and run > 0.02:
			_strike(p, run)
		for h in _clings:
			for k in 3:
				var a: Vector3 = h[0].pick_random()
				var b: Vector3 = h[0].pick_random()
				if a.distance_to(b) > 0.05:
					_keep(_bolt(a, b, (_eye - a).normalized() * float(v.jump), 0.08), color(k == 0), 1.3 * h[1] / h[2])
	_vs.clear(); _cs.clear(); _us.clear(); _is.clear()
	if on and run > 0.005:
		_current(p, run * _flick)
		_shed(p, run, swinging, dt)
	if on and run > 0.02:
		_climb(p, run)
	for b in _bolts:
		_strip(b[0], b[1], b[2] * maxf(run, 0.9 if _clings.size() else 0.0), v.thick, v.white)
	_clings = _clings.filter(func(h: Array) -> bool: h[1] -= dt; return h[1] > 0.0)
	_hits = _hits.filter(func(h: Array) -> bool: h[3] -= dt; return h[3] > 0.0)
	for h in _hits:
		_strip(h[0], h[1], h[2] * h[3] / h[4], float(v.thick) * 1.4, v.white)
	_fly_sparks(dt)
	_ribbon.clear_surfaces()
	if _vs.size():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _vs
		a[Mesh.ARRAY_COLOR] = _cs
		a[Mesh.ARRAY_TEX_UV] = _us
		a[Mesh.ARRAY_INDEX] = _is
		_ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_rm.set_shader_parameter("halo", v.halo)
	_sheets(run)
	_lights(p if on else PackedVector3Array(), run, dt)

func _lights(p: PackedVector3Array, run: float, dt: float) -> void:
	for i in 2:
		_lamps[i].visible = p.size() > 0 and run > 0.02 and v.light > 0.0
		if p.size():
			var at := p[p.size() / 2] if i == 0 else p[p.size() / 5].lerp(p[p.size() * 4 / 5], 0.5)
			_lamps[i].position = at + (_eye - at).normalized() * 0.15 + Vector3.UP * 0.55
			_lamps[i].light_color = color(i == 1).lerp(Color.WHITE, 0.15)
			_lamps[i].light_energy = float(v.light) * run * _flick * (1.0 if i == 0 else 0.5)
			_lamps[i].omni_range = v.light_far
	_flash_left = maxf(0.0, _flash_left - dt)
	_flash.visible = _flash_left > 0.0
	_flash.light_color = color().lerp(Color.WHITE, 0.5)
	_flash.light_energy = 4.0 * float(v.hit_flash) * pow(_flash_left / 0.18, 2.0)
	_flash.omni_range = float(v.light_far) * 1.6
	if cable:
		var c := color()
		cable.set_shader_parameter("volt", run * _flick * float(v.through))
		cable.set_shader_parameter("volt_color", Vector3(c.r, c.g, c.b))
		cable.set_shader_parameter("volt_run", _flow)
		cable.set_shader_parameter("volt_loop", clampf(run * 1.15, 0.0, 1.3) * _flick * float(v.stripes) if p.size() else 0.0)
		cable.set_shader_parameter("volt_out", out)
	if environment:
		environment.glow_enabled = v.bloom > 0.0
		environment.glow_intensity = v.bloom

# How bright the current is at `s` metres along a loop `all` metres long.
func _pulse(s: float, all: float) -> float:
	var n := float(v.pulses)
	var q := fposmod((s - _flow) / all * n, 1.0)
	# A sharp front with a tail behind it.
	var tail := maxf(0.02, v.pulse_long)
	return maxf(float(v.steady), pow(clampf(1.0 - (1.0 - q) / tail, 0.0, 1.0), 1.5) * 1.35 if v.pulse_long < 1.0 else 1.0)

func _current(p: PackedVector3Array, run: float) -> void:
	var all := 0.0
	var at := PackedFloat32Array([0.0])
	for i in range(1, p.size()):
		all += p[i].distance_to(p[i - 1])
		at.append(all)
	var c := color()
	var line := PackedVector3Array()
	var lit := PackedFloat32Array()
	for i in p.size():
		# In front of the cable as the camera sees it, so the cable never cuts the glow in half.
		line.append(p[i] + (_eye - p[i]).normalized() * RC * 2.6)
		# The ends fade into the fist.
		var ends := smoothstep(0.0, 0.12, minf(at[i], all - at[i]))
		lit.append(_pulse(at[i], all) * run * float(v.glow) * (0.25 + 0.75 * ends))
	_strip(line, c, 1.0, v.wide, v.white, lit)

# A strip of neon along a line, always turned to the camera.
func _strip(line: PackedVector3Array, c: Color, bright: float, wide: float, white: float, lit := PackedFloat32Array()) -> void:
	var n := line.size()
	if n < 2 or bright <= 0.002:
		return
	var base := _vs.size()
	for i in n:
		var way := line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]
		var side := way.cross(_eye - line[i]).normalized() * wide * 0.5
		var tip := 1.0 if lit.size() else 0.35 + 0.65 * sin(PI * clampf((i + 0.3) / n, 0.0, 1.0))
		var k := c
		k.a = bright * (lit[i] if lit.size() else 1.0)
		_vs.append(line[i] - side * tip)
		_vs.append(line[i] + side * tip)
		_cs.append(k)
		_cs.append(k)
		_us.append(Vector2(0.0, white))
		_us.append(Vector2(1.0, white))
		if i:
			var j := base + i * 2
			_is.append_array(PackedInt32Array([j - 2, j - 1, j, j, j - 1, j + 1]))

# ---------------- arcs ----------------

# A jagged line from a to b that bows out by `bow`.
func _bolt(a: Vector3, b: Vector3, bow: Vector3, rough: float) -> PackedVector3Array:
	var far := a.distance_to(b)
	var n := clampi(int(far / 0.045), 4, 22)
	var out := PackedVector3Array()
	for i in n + 1:
		var u := float(i) / n
		var body := sin(PI * u)
		var off := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * rough * float(v.jag)
		out.append(a.lerp(b, u) + bow * body + (off if i > 0 and i < n else Vector3.ZERO))
	return out

func _keep(b: PackedVector3Array, c: Color, bright: float) -> void:
	_bolts.append([b, c, bright])
	if randf() < float(v.fork) and b.size() > 5:
		var i := randi_range(2, b.size() - 3)
		var way := (b[i + 1] - b[i - 1]).normalized()
		var off := way + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 1.8
		_bolts.append([_bolt(b[i], b[i] + off.normalized() * b[0].distance_to(b[-1]) * randf_range(0.2, 0.5), Vector3.ZERO, 0.05), c, bright * 0.6])

# The two strands are the rails of a ladder: arcs start at his fist and climb to the fold, over and over.
func _climb(p: PackedVector3Array, run: float) -> void:
	var n := int(v.climb)
	var half := p.size() / 2
	for k in n:
		var u := fposmod(_flow * 0.16 + float(k) / n, 1.0)
		var i := lerpf(2.0, half - 1.0, u)
		var lo := int(i)
		var a := p[lo].lerp(p[lo + 1], i - lo)
		var b := p[p.size() - 1 - lo].lerp(p[p.size() - 2 - lo], i - lo)
		var ahead := (p[mini(lo + 2, half)] - p[lo]).normalized()
		var toward := (_eye - a).normalized() * RC * 1.8
		# It bows forward more and more until it snaps.
		var line := _bolt(a + toward, b + toward, ahead * (0.05 + 0.12 * u) + (b - a) * 0.0, 0.05)
		_strip(line, color(k % 2 == 1), run * 1.5 * smoothstep(0.0, 0.06, u) * smoothstep(1.0, 0.94, u), float(v.thick) * 1.3, v.white)

func _some(n: float) -> int:
	return int(n) + int(randf() < fposmod(n, 1.0))

func _strike(p: PackedVector3Array, run: float) -> void:
	var n := p.size()
	var eager := clampf(power, 0.0, 1.0)
	for k in _some(float(v.crawl) * eager):
		var i := randi_range(1, n - 8)
		var j := mini(n - 2, i + randi_range(4, 11))
		var off := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized() * float(v.jump)
		# Follows the cable, standing off it.
		var b := PackedVector3Array()
		var m := (j - i) * 2
		for q in m + 1:
			var at := i + q * 0.5
			var lo := int(at)
			var u := float(q) / m
			var rough := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.07 * float(v.jag)
			b.append(p[lo].lerp(p[mini(lo + 1, n - 1)], at - lo) + off * sin(PI * u) + off.normalized() * RC * 1.2 + (rough if q > 0 and q < m else Vector3.ZERO))
		_keep(b, color(randf() < 0.6), randf_range(0.5, 1.1))
	for k in _some(float(v.cross) * eager):
		# From one strand to the other, closing the circuit early.
		var i := randi_range(3, n / 2 - 2)
		var j := clampi(n - 1 - i + randi_range(-4, 4), n / 2, n - 2)
		var off := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * float(v.jump) * 1.6
		_keep(_bolt(p[i], p[j], off, 0.06), color(true), randf_range(0.6, 1.2))
	for k in _some(float(v.ground) * eager):
		var from := p[randi_range(n / 4, n * 3 / 4)]
		var to := Vector3(from.x + randf_range(-0.4, 0.4), floor_at + 0.01, from.z + randf_range(-0.4, 0.4))
		for q in metal:
			if from.distance_to(q) < from.distance_to(to):
				to = q + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.25
		if from.distance_to(to) < float(v.reach):
			_keep(_bolt(from, to, Vector3.ZERO, 0.12), color(randf() < 0.5), randf_range(0.9, 1.4))
			_spark(to, (from - to).normalized() + Vector3.UP * 0.5, 3)

# ---------------- sparks ----------------

func _spark(at: Vector3, way: Vector3, many: int, hard := 1.0) -> void:
	for i in many:
		if _sparks.size() >= MOST:
			return
		var to := (way.normalized() + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 1.7) * float(v.spark_speed) * randf_range(0.3, 1.3) * hard
		var life := float(v.spark_life) * randf_range(0.4, 1.3)
		_sparks.append([at, to, life, life, randf()])

func _shed(p: PackedVector3Array, run: float, swinging: bool, dt: float) -> void:
	_owed += dt * (float(v.sparks) if swinging else float(v.drip)) * run
	while _owed >= 1.0:
		_owed -= 1.0
		# More from the far end, thrown the way it is going.
		var u := 1.0 - absf(randf() - randf()) * 0.9
		var i := clampi(int(p.size() * 0.5 * u) if randf() < 0.5 else int(p.size() * (1.0 - 0.5 * u)), 1, p.size() - 2)
		var way := Vector3.UP * 0.3
		if _past.size() > 1:
			var r := clampi(int(u * (ROWS - 1)), 0, ROWS - 1)
			way += (_past[0][1][r] - _past[1][1][r]) / maxf(dt, 0.004) * 0.12
		_spark(p[i], way, 1)

func _fly_sparks(dt: float) -> void:
	var keep: Array = []
	var c := color()
	var hot := c.lerp(Color.WHITE, 0.5)
	for s in _sparks:
		s[2] -= dt
		if s[2] <= 0.0:
			continue
		s[1].y -= float(v.spark_fall) * dt
		s[1] *= 1.0 - 0.8 * dt
		s[0] += s[1] * dt
		if s[0].y < floor_at + 0.01:
			s[0].y = floor_at + 0.01
			s[1].y = absf(s[1].y) * float(v.spark_bounce)
			s[1].x *= 0.75
			s[1].z *= 0.75
		keep.append(s)
		var left: float = s[2] / s[3]
		var long: Vector3 = s[1] * 0.022
		if long.length() < 0.012:
			long = Vector3.UP * 0.012
		_strip(PackedVector3Array([s[0] - long, s[0]]), hot if s[4] < 0.5 else c, 1.6 * left * (0.6 + 0.4 * randf()), 0.035 * float(v.spark_size), v.white)
	_sparks = keep

# Current stays on something he has hit, running between these places (world) until it dies away.
func cling(places: Array) -> void:
	if v.cling > 0.0 and places.size() > 1:
		_clings.append([places, float(v.cling), float(v.cling)])
		if _clings.size() > 6:
			_clings.pop_front()

# It hits something: a burst of sparks and a ring of arcs over whatever it struck.
func burst(at: Vector3, way := Vector3.UP, size := 1.0) -> void:
	_spark(at, way + Vector3.UP * 0.4, int(float(v.hit_sparks) * size), 1.5)
	for i in int(5.0 * size) + 2:
		var to := at + Vector3(randf() - 0.5, randf() - 0.35, randf() - 0.5).normalized() * randf_range(0.3, 0.8) * size
		var life := randf_range(0.08, 0.28)
		_hits.append([_bolt(at, to, Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.25, 0.12), color(randf() < 0.5), 1.8 * float(v.hit_flash), life, life])
	# Held well above, so it lights the room and not one white spot on the floor.
	_flash.position = at - way.normalized() * 0.3 + Vector3.UP * 0.9
	_flash_left = 0.18

# ---------------- motion blur and the trail ----------------

func _past_one(dt: float, p: PackedVector3Array) -> void:
	if p.size() == 0:
		_past.clear()
		return
	var row := PackedVector3Array()
	var half := p.size() / 2
	for r in ROWS:
		var i := float(r) / (ROWS - 1) * half
		var lo := mini(int(i), half - 1)
		var a := p[lo].lerp(p[lo + 1], i - lo)
		var hi := p.size() - 1
		row.append((a + p[hi - lo].lerp(p[hi - lo - 1], i - lo)) * 0.5)
	# The very end is the outside of the fold.
	row[ROWS - 1] = p[half]
	if dt > 0.0:
		if _past.size() and _past[0][1][ROWS - 1].distance_to(row[ROWS - 1]) > 2.5:
			_past.clear()
		_past.push_front([_clock, row])
	var keep := maxf(float(v.trail_long), float(v.shutter)) + 0.08
	while _past.size() > 2 and _clock - _past[-1][0] > keep:
		_past.pop_back()

func _sheets(run: float) -> void:
	_sweep.clear_surfaces()
	if _past.size() < 3:
		return
	# Between two frames a fast club turns a long way, so the gaps are filled along a smooth curve.
	var steps := 4
	var vs := PackedVector3Array()
	var us := PackedVector2Array()
	var cs := PackedColorArray()
	var go := PackedFloat32Array()
	var ids := PackedInt32Array()
	var long := float(v.trail_long)
	var rows := 0
	for i in _past.size() - 1:
		var a: Array = _past[maxi(i - 1, 0)]
		var b: Array = _past[i]
		var c: Array = _past[i + 1]
		var d: Array = _past[mini(i + 2, _past.size() - 1)]
		var took := maxf(0.001, b[0] - c[0])
		for s in steps:
			var u := float(s) / steps
			var age := (_clock - lerpf(b[0], c[0], u)) / long
			for r in ROWS:
				var at: Vector3 = b[1][r].cubic_interpolate(c[1][r], a[1][r], d[1][r], u)
				var speed: Vector3 = (b[1][r] - c[1][r]) / took
				var move := speed * float(v.shutter)
				vs.append(at)
				us.append(Vector2(float(r) / (ROWS - 1), age))
				# Nothing for a club that hangs still; all of it in a real swing.
				cs.append(Color(1, 1, 1, smoothstep(1.5, 7.0, speed.length())))
				go.append_array(PackedFloat32Array([move.x, move.y, move.z, 0.0]))
			if rows:
				for r in ROWS - 1:
					var j := rows * ROWS + r
					ids.append_array(PackedInt32Array([j - ROWS, j - ROWS + 1, j, j, j - ROWS + 1, j + 1]))
			rows += 1
	# The smear covers what the club sweeps while the shutter is open; the trail, all of it.
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_COLOR] = cs
	a[Mesh.ARRAY_TEX_UV] = us
	a[Mesh.ARRAY_CUSTOM0] = go
	a[Mesh.ARRAY_INDEX] = ids
	_sweep.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var one := color()
	var two := color(true)
	_sm.set_shader_parameter("young", Vector3(one.r, one.g, one.b))
	_sm.set_shader_parameter("old", Vector3(two.r, two.g, two.b))
	_sm.set_shader_parameter("bright", float(v.trail) * run)
	_sm.set_shader_parameter("streaks", v.streaks)
	_bm.set_shader_parameter("amount", v.blur)
	_bm.set_shader_parameter("shutter", float(v.shutter) / long)
	_sheet.visible = v.trail > 0.0 and run > 0.01
	_smear.visible = v.blur > 0.0
