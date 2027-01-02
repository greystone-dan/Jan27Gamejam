extends Node3D
# Fighting with the rope: the folded club and its long swing, and the rope gun with its tips.
# The cable is the loop in his hand, folded double in his right fist. Everything past the fist is the
# simulation's (src/cable_sim.cpp): this only moves the fist, lets cable in and out, and says what a hit does.
#   left click: swing. Hold it and let go: cable is fired out through the arm in mid swing.
#   right: aim the tip, left: shoot it. Right again winds in what it bit. mouse.gd reads the buttons.
const Combo := preload("res://scripts/combo.gd")
const Bang := preload("res://bang.gd")
const Arm := preload("res://cable_arm.gd")

const LN := 72                   # points in the loop, as in main.gd
const CLUB := 2.5                # cable in the folded club, both strands
const LONG := 6.6                # and at the far end of a full long swing
const GUN := 1.15                # folded short, the tip sits just past his fist
const HELD := 0.20               # the fist and its clamp hold this much of each strand
const RANGE := 10.0
const SPEED := 44.0              # the tip leaves at this, m/s
const TIPS := ["ram", "magnet", "charge", "grab"]
const MODELS := {"ram": "Ram", "magnet": "Magnet", "charge": "Charge", "grab": "Grab"}
const NAMES := {"ram": "Ram: punches", "magnet": "Magnet: sticks to steel and pulls it in", "charge": "Charge: blows up where it lands", "grab": "Grabber: locks on and yanks"}
const KILOS := {"ram": 10.0, "magnet": 4.0, "charge": 3.0, "grab": 3.5}
const TWIST := 0.9               # turns a metre: in the air the two strands are wound round each other
const YANK := 0.10               # the grabber holds this long before it pulls

# Right arm out straight at what he aims at, feet set.
const AIM := {"hip": Vector3(0.03, 0.62, -0.02), "hip_turn": 0.35, "chest_turn": 0.45, "lean": 0.06, "roll": 0.0, "nod": 0.0,
	"footR": Vector3(0.28, 0.0, -0.22), "footL": Vector3(0.22, 0.0, 0.32), "hand": Vector3(0.10, -0.06, 0.56), "elbow": Vector3(1.0, -0.6, -0.4),
	"club": Vector2(0.0, 0.0), "gunarm": Vector2(-0.2, 0.15), "gun": Vector2(-0.2, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}
# The shot throws his arm back and up.
const KICK := {"hip": Vector3(0.07, 0.55, -0.24), "hip_turn": 0.6, "chest_turn": 0.95, "lean": -0.22, "roll": 0.08, "footR": Vector3(0.32, 0.0, -0.40), "hand": Vector3(0.26, 0.12, 0.20), "club": Vector2(0.0, 0.24)}
# Coiled behind the shot while he aims.
const LOAD := {"hip": Vector3(0.04, 0.56, -0.10), "hip_turn": 0.45, "chest_turn": 0.62, "lean": 0.02, "footR": Vector3(0.30, 0.0, -0.32), "footL": Vector3(0.22, 0.0, 0.40), "hand": Vector3(0.16, -0.05, 0.44)}
# Winding in something heavy.
const HAUL := {"hip": Vector3(0.04, 0.54, -0.16), "hip_turn": 0.4, "chest_turn": 0.45, "lean": -0.16, "hand": Vector3(0.14, -0.22, 0.44)}
# On his feet with the club out.
const CARRY := {"hip": Vector3(0.0, 0.67, 0.0), "hip_turn": 0.12, "chest_turn": 0.2, "lean": 0.07, "roll": 0.0, "nod": 0.0,
	"footR": Vector3(0.24, 0.0, -0.1), "footL": Vector3(0.22, 0.0, 0.24), "hand": Vector3(0.24, -0.40, 0.40), "elbow": Vector3(0.9, -0.5, -0.7),
	"club": Vector2(0.35, 0.75), "gunarm": Vector2(-0.15, 0.1), "gun": Vector2(-0.1, 0.0), "spin": 0.0, "adv": 0.0, "lift": 0.0}

var room: Node3D                 # main.gd
var mode := ""                   # "", "club", "shoot", "fly", "stuck", "back"
var tip := 0
var combo := Combo.new()
var bang: Node3D
var hits := 0                    # blows landed, for the tests
var swing_speed := 0.0           # how fast the end of the club goes, m/s

var _kit := {}
var _tip_at := Transform3D()
var _pos := Vector3.ZERO         # the tip in the air
var _way := Vector3.FORWARD
var _speed := Vector3.ZERO
var _stuck := {}                 # {body, off} or {at}
var _t := 0.0
var _idle := 0.0
var _rig := {}
var _rig_v := {}
var _w := 0.0
var _l_was := false
var _r_was := false
var _wheel_was := false
var _held_for := 0.0
var _charge := 0.0
var _long := false
var _firm := 60.0
var _dt := 0.016
var _foe := -1                   # the one he last hit in this string of blows
var _stop := 0.0               # his arm checks for a moment as a blow lands; the cable runs on round it
var _reach := CLUB
var _struck := {}
var _before := PackedVector3Array()
var _fit := 1.0                  # a fresh tip being clamped on, 0 to 1
var _aim := Vector3.ZERO
var _kick := 0.0
var _coil := 0.0                 # how long he has been braced to shoot, 0 to 1
var _turns := 0.0                # how often the strands go round each other, fist to fold
var _inp := {}
var _jaws: Array = []
var _jaw := 1.0                  # 1 open, 0 shut
var _swing_next := false
var _yank := 0.0
var _ev := {"travel": 0.0}
var _wind := 0.0
var _past: Array = []
var _ages: Array = []
var _air: ShaderMaterial
var _trail := MeshInstance3D.new()
var _ring := MeshInstance3D.new()

static func on(room_: Node3D) -> Node3D:
	var me: Node3D = load("res://moves.gd").new()
	me.room = room_
	me.combo.hold_guard = 1.1
	me.bang = Bang.new()
	me.add_child(me.bang)
	var kit: Node = (load("res://assets/tips/tips.glb") as PackedScene).instantiate()
	for what in TIPS:
		var n := MeshInstance3D.new()
		n.mesh = (kit.get_node(MODELS[what]) as MeshInstance3D).mesh
		n.visible = false
		me.add_child(n)
		me._kit[what] = n
	for i in 3:
		var n := MeshInstance3D.new()
		n.mesh = (kit.get_node("Jaw") as MeshInstance3D).mesh
		me._kit["grab"].add_child(n)
		me._jaws.append(n)
	kit.free()
	return me

func _ready() -> void:
	_trail.mesh = _grid()
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/streak.gdshader")
	_trail.material_override = m
	_air = m
	_trail.custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 12, 60))
	add_child(_trail)
	var tor := TorusMesh.new()
	tor.inner_radius = 0.43
	tor.outer_radius = 0.47
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1.0, 0.45, 0.12, 0.75)
	_ring.mesh = tor
	_ring.material_override = glow
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)

# Air torn by a fast club: a thin sheet between where its outer half is and where it just was.
func _streak(line: PackedVector3Array, delta: float) -> void:
	_past.push_front([line[20], line[26], line[31], line[35]])
	_ages.push_front(clampf((swing_speed - 7.0) / 16.0, 0.0, 1.0) if mode == "club" and combo.busy() else 0.0)
	while _past.size() > 2 and _past.size() * delta > 0.5:
		_past.pop_back()
		_ages.pop_back()
	_trail.visible = _ages.max() > 0.01
	if not _trail.visible:
		return
	var pts := PackedVector4Array()
	for i in 8:
		# Evenly over the last ninth of a second, whatever the frame rate.
		var f := minf(i / 7.0 * 0.11 / delta, _past.size() - 1.0)
		var k := mini(int(f), _past.size() - 1)
		var k1 := mini(k + 1, _past.size() - 1)
		var lit: float = lerpf(_ages[k], _ages[k1], f - k) * pow(1.0 - i / 7.0, 1.5)
		for c in 4:
			var q: Vector3 = (_past[k][c] as Vector3).lerp(_past[k1][c], f - k)
			pts.append(Vector4(q.x, q.y, q.z, lit * [0.0, 0.07, 0.16, 0.34][c]))
	_air.set_shader_parameter("pts", pts)

static func _grid() -> ArrayMesh:
	var uv := PackedVector2Array()
	var at := PackedVector3Array()
	var ix := PackedInt32Array()
	for i in 32:
		uv.append(Vector2(i / 31.0, 0))
		at.append(Vector3(i % 4, i / 4, 0))
	for r in 7:
		for c in 3:
			var q := r * 4 + c
			ix.append_array([q, q + 1, q + 4, q + 4, q + 1, q + 5])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

# A ring on the floor under what the shot would hit.
func _mark_target() -> void:
	var at := Vector2.INF
	if mode in ["", "club", "shoot"] and room.state == "":
		var t := _target()
		for c in room.crates:
			var p: Vector3 = room.sim.body_pos(c.body)
			if absf(p.x - t.x) + absf(p.z - t.z) < 0.01:
				at = Vector2(p.x, p.z)
		for p in room.posts:
			if p.p.distance_to(Vector2(t.x, t.z)) < 0.01:
				at = p.p
	_ring.visible = at != Vector2.INF and at.distance_to(room.pos()) < RANGE
	if _ring.visible:
		_ring.position = Vector3(at.x, 0.05, at.y)

func reset() -> void:
	mode = ""
	combo.stop()
	_stop = 0.0
	_foe = -1
	_stuck = {}
	_w = 0.0
	_rig = {}
	_reach = CLUB
	_before = PackedVector3Array()
	_fit = 1.0

# True while the loop is folded in his fist, so main.gd leaves it alone.
func busy() -> bool:
	return mode != ""

# Something that will not move holds him by the cable.
func anchored() -> bool:
	return mode == "stuck" and not _stuck.has("body")

func hauls() -> bool:
	return mode == "stuck" and _stuck.has("body")

# Clamp another tip on. Out of his hand, the new one shows once the cable is back.
func fit(k: int) -> void:
	tip = k
	_fit = 0.0

# Is he free to look where he likes?
func locks_aim() -> bool:
	return combo.busy() and combo.t > 0.2 and mode == "club"

# While a string of blows runs he keeps square to the one he just hit, which the blow has knocked
# about, unless the pointer is plainly on something else.
func face_at(pointer: Vector2) -> Vector2:
	if _foe < 0 or mode != "club" or not combo.busy() or _long:
		return pointer
	var q: Vector3 = room.sim.body_pos(room.crates[_foe].body)
	var it := Vector2(q.x, q.z)
	var here: Vector2 = room.pos()
	if it.distance_to(here) > 3.0 or q.y < -1.0 or pointer.distance_to(it) > 2.4 and pointer.distance_to(here) > 1.6:
		return pointer
	return it

func bend_speed() -> float:
	return 0.15 if combo.busy() else 0.6 if mode in ["shoot", "fly", "stuck"] else 0.9

# Before the step. Says whether it has the loop this frame.
func step(inp: Dictionary, delta: float) -> bool:
	_inp = inp
	var by_mouse := inp.has("wait")
	var l: bool = inp.get("l", false)
	var r: bool = inp.get("r", false)
	var l_hit := l and not _l_was
	var r_hit := r and not _r_was
	_l_was = l
	_r_was = r
	if inp.get("tip", 0) != 0 and not _wheel_was and mode in ["", "club"]:
		tip = posmod(tip + int(inp.tip), TIPS.size())
		room.snd.once("clip_on", -14.0, 1.4)
		_fit = 0.0
	_wheel_was = inp.get("tip", 0) != 0
	_t += delta
	_dt = delta
	_ev = {"travel": 0.0}
	if mode == "":
		if room.state != "" or room._grab < 1.0:
			return false
		if l_hit:
			_go("club")
			combo.stop()
		elif r_hit or r and by_mouse:
			_go("shoot")
		else:
			return false
		room.one_hand = true
		room.sim.set_gentle(room.loop_c, true)
	# A spent charge is replaced once the fold is back at his hand.
	if mode != "back":
		_fit = minf(1.0, _fit + delta * 3.5)
	match mode:
		"club":
			_club(l, l_hit, delta)
			if (r_hit or r and by_mouse) and not combo.swinging():
				combo.stop()
				_go("shoot")
			elif inp.get("e", false) and not combo.busy():
				_away()
		"shoot":
			if inp.get("cancel", false) or by_mouse and not r:
				_go("back")
			else:
				_ready_shot(delta)
		"fly":
			_fly(r, delta)
		"stuck":
			_hold(r, l_hit, delta)
		"back":
			_back(r_hit, l_hit, delta)
			if inp.get("e", false) and room.loop_len <= GUN + 0.02:
				_away()
	if mode == "":
		return false
	_slip(delta)
	room.one_hand = true
	room.sim.set_length(room.loop_c, room.loop_len)
	return true

# Caught on a corner, the cable does not stretch: his spool gives. Truly snagged, it comes loose and
# winds home free of everything, as a thrown loop does.
func _slip(delta: float) -> void:
	var over: float = room.sim.real_length(room.loop_c) - room.sim.get_length(room.loop_c)
	_caught = _caught + delta if over > (0.4 if combo.busy() else 0.16) and mode != "stuck" else 0.0
	if _caught > 0.05 and mode != "fly" or mode == "shoot" and room.loop_len > GUN + 0.3:
		_free = true
	elif mode in ["fly", "stuck"] or over < 0.05 and room.loop_len <= CLUB + 0.05:
		_free = false
	room.sim.set_ghost(room.loop_c, _free)
	if _caught > 0.0 and is_finite(over):
		room.loop_len = minf(room.sim.get_length(room.loop_c) + over * (1.0 if mode == "fly" else 0.5), RANGE * 2.2)
		_reach = maxf(_reach, room.loop_len)
var _caught := 0.0
var _free := false

# Calls the library has only since round 7.
func _ask(what: String, with: Array) -> void:
	if room.sim.has_method(what):
		room.sim.callv(what, with)

func _go(to: String) -> void:
	mode = to
	_t = 0.0
	_idle = 0.0
	if to == "shoot":
		_coil = 0.0

# Both hands again.
func _away() -> void:
	mode = ""
	combo.stop()
	room.one_hand = false
	_loosen()
	_ask("set_pair", [room.loop_c, 0, 0, 0.0, 0.0])
	_ask("set_fast", [room.loop_c, 0.0])
	_ask("set_stiff", [room.loop_c, -1.0])
	_ask("set_twist", [room.loop_c, 0.0])
	_turns = 0.0
	room.sim.set_ghost(room.loop_c, false)

func _loosen() -> void:
	for i in range(1, LN - 1):
		room.sim.free_point(room.loop_c, i)
		_ask("set_point_weight", [room.loop_c, i, 0.0])

# ---------------- the club ----------------

func _club(down: bool, hit: bool, delta: float) -> void:
	# A tap is a swing. Held, he stays wound up, and the long one loads.
	_held_for = _held_for + delta if down else 0.0
	if hit:
		combo._queued = "l"
		combo._queued_for = 0.5
	if room.in_one_hand < 0.55:
		combo._queued_for = 0.5
		_reach = minf(_reach, CLUB)
		room.loop_len = move_toward(room.loop_len, CLUB, delta * 7.0)
		return
	var slow := 1.0
	if down and _held_for > 0.24 and combo.busy() and not _long and combo.t < float(combo.MOVES[combo.move].hit[0]):
		# Further round, and the whole of him behind it.
		combo._start("sweep_l" if combo.move != "l2" else "sweep_r", _ev)
		combo.waiting = true
		_long = true
		_charge = 0.0
	elif down and _held_for > 0.24 and not combo.busy() and not _long:
		combo._start("sweep_l", _ev)
		combo.waiting = true
		_long = true
		_charge = 0.0
	if _long and combo.t <= 0.28:
		_charge = minf(1.0, _charge + delta / 0.7) if down else maxf(_charge, 0.35)
	if _long and combo.t > 0.28:
		slow = 0.5 if combo.t < 0.56 else 0.8 # the longer it is, the slower it comes round
	if _stop > 0.0:
		_stop -= delta
		slow *= 0.12
	_ev = combo.step(delta * slow, false, false, down and _long)
	if _ev.started != "":
		_struck = {}
		if not _ev.started.begins_with("sweep"):
			_long = false
			room.snd.once("throw", -14.0, 0.9)
	# Cable out through the arm as the long one comes round, and back in after it.
	var want := CLUB
	var quick := 9.0
	if _long and combo.busy():
		if combo.t > 0.33 and combo.t < 0.86:
			if _reach <= CLUB + 0.01:
				room.snd.once("throw", -5.0, 0.7)
			want = lerpf(CLUB + 1.0, LONG, _charge)
			quick = 30.0
		elif combo.t >= 0.86:
			quick = 11.0
	_reach = move_toward(_reach, want, quick * delta)
	room.loop_len = move_toward(room.loop_len, _reach, 32.0 * delta)
	if not combo.busy():
		_long = false
		_foe = -1
		_idle += delta
		if _idle > 1.6:
			_away()
	else:
		_idle = 0.0

# ---------------- the rope gun ----------------

func _ready_shot(delta: float) -> void:
	room.loop_len = move_toward(room.loop_len, GUN, delta * 9.0)
	_reach = CLUB
	_coil = minf(1.0, _coil + delta / 0.45)
	# The fist winds the two strands round each other, and that is what makes the shot fly straight.
	_turns = move_toward(_turns, 0.8 * _coil, delta * 5.0)
	# It goes as soon as his arm is up and the tip is clamped on.
	if not _inp.get("wait", false) and room.in_one_hand >= 0.99 and _w > 0.93 and _t > 0.16 and _fit >= 1.0 and room.loop_len < GUN + 0.12:
		_shoot()

func _shoot() -> void:
	var h := _muzzle()
	_pos = h.origin
	var to: Vector3 = _target()
	var d := to - _pos
	var far := Vector2(d.x, d.z).length()
	# Aimed a touch high, for the drop on the way.
	var time := maxf(0.03, far / SPEED)
	_speed = Vector3(d.x / maxf(far, 0.01) * SPEED, d.y / time + 0.5 * room.sim_gravity() * time, d.z / maxf(far, 0.01) * SPEED)
	_way = _speed.normalized()
	_kick = 1.0
	_jaw = 1.0
	_go("fly")
	room._knock = 0.9
	room.snd.once("throw", 1.0, 1.5)
	room.snd.once("boom", -15.0, 2.1)
	bang.dust(_pos, 0.25, 7, _way)
	bang.sparks(_pos, _way, 0.45)
	_ask("set_fast", [room.loop_c, SPEED + 10.0])

# Twisted together the strands hold each other straight. Both are led toward the line from fist to tip.
func _straight(how: float) -> void:
	var a: Vector3 = room.arm.fist()
	var x := Transform3D(_looking((_pos - a).normalized()), a)
	var far := a.distance_to(_pos)
	var half: float = room.loop_len * 0.5
	var seg: float = room.loop_len / (LN - 1)
	for i in range(1, 34):
		var s := i * seg
		if s < HELD + 0.05:
			continue
		for e in 2:
			var w := TAU * _turns * s / half + PI * e
			var q := x * Vector3(-cos(w) * Arm.FOLD, -sin(w) * Arm.FOLD, minf(s / half, 1.0) * far)
			room.sim.lead_point(room.loop_c, i if e == 0 else LN - 1 - i, q, how)

# What the pointer is on: the middle of a body near it, or the spot itself at chest height.
func _target() -> Vector3:
	var at: Vector2 = room.aim_at
	var here: Vector2 = room.pos()
	var best := Vector3(at.x, 0.95, at.y)
	var near := 0.9
	for c in room.crates:
		var p: Vector3 = room.sim.body_pos(c.body)
		var d := Vector2(p.x, p.z).distance_to(at)
		if d < near:
			near = d
			best = Vector3(p.x, c.get("tall", 0.6) * 0.62 + c.y, p.z)
	for p in room.posts:
		var d: float = p.p.distance_to(at)
		if d < near:
			near = d
			best = Vector3(p.p.x, 1.0, p.p.y)
	if Vector2(best.x, best.z).distance_to(here) < 1.0:
		var way: Vector2 = (at - here).normalized() if at.distance_to(here) > 0.1 else room.aim_dir
		best = Vector3(here.x + way.x, 1.0, here.y + way.y)
	return best

func _fly(r: bool, delta: float) -> void:
	# The first frame is checked from his chest, in case the muzzle already pokes past something.
	var from: Vector3 = _pos if _t > delta * 1.5 else Vector3(room.pos().x, _pos.y, room.pos().y)
	_speed.y -= room.sim_gravity() * delta
	_pos += _speed * delta
	_way = _way.slerp(_speed.normalized(), 1.0 - exp(-delta * 20.0))
	var hit := _meets(from, _pos)
	if not hit.is_empty():
		_pos = hit.at
	_feed_to(_pos)
	_turns = maxf(_turns, TWIST * room.loop_len * 0.5)
	_carry(Transform3D(_spun(), _pos))
	_straight(0.55)
	if not hit.is_empty():
		_land(hit, r)
	elif _pos.distance_to(room.arm.fist()) > RANGE:
		# The end of the cable: it snaps tight and drops.
		room._knock = 0.35
		_speed *= 0.1
		_let_fall(_speed)

# The line the shot would take, for the screen: where it ends, whether that is something it works on,
# and whether the cable is too short to get to the pointer.
func path() -> Dictionary:
	var a: Vector3 = room.arm.fist()
	var to := _target()
	var d := to - a
	# On through the target a little, so that its near side is found.
	var far := minf(d.length() + 0.5, RANGE)
	var b := a + d.normalized() * far
	var from := Vector3(room.pos().x, a.y, room.pos().y)
	var hit := _meets(from, a)
	if hit.is_empty():
		hit = _meets(a, b)
	var what: String = TIPS[tip]
	if hit.is_empty():
		return {"at": a + d.limit_length(RANGE), "good": false, "out": d.length() > RANGE}
	return {"at": hit.at, "out": false, "good": hit.what in ["body", "post"] if what == "magnet" else hit.what != "floor" if what == "grab" else hit.what == "body"}

# Enough cable for the tip to be here, and never less than is already out.
func _feed_to(at: Vector3) -> void:
	room.loop_len = maxf(room.loop_len, 2.0 * room.arm.fist().distance_to(at) * 1.025 + 0.22)

# The tip turns with the strands behind it.
func _spun() -> Basis:
	return _looking(_way) * Basis(Vector3.BACK, TAU * _turns)

# The first thing on the way from one spot to another.
func _meets(a: Vector3, b: Vector3) -> Dictionary:
	var best := {}
	var first := 2.0
	var d := b - a
	var flat := Vector2(d.x, d.z)
	for i in room.crates.size():
		var c: Dictionary = room.crates[i]
		var p: Vector3 = room.sim.body_pos(c.body)
		var r: float = c.get("wide", 0.42) + 0.06
		var u := Geometry2D.segment_intersects_circle(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(p.x, p.z), r)
		if u < 0.0 and Vector2(a.x, a.z).distance_to(Vector2(p.x, p.z)) < r:
			u = 0.0
		if u >= 0.0 and u < first and a.y + d.y * u < c.get("tall", 0.6) + 0.1 + c.y:
			first = u
			best = {"what": "body", "i": i, "at": a + d * u, "out": Vector3(a.x - p.x, 0, a.z - p.z).normalized()}
	for p in room.posts:
		var u := Geometry2D.segment_intersects_circle(Vector2(a.x, a.z), Vector2(b.x, b.z), p.p, p.r + 0.06)
		if u >= 0.0 and u < first and a.y + d.y * u < p.top:
			first = u
			best = {"what": "post", "at": a + d * u, "out": Vector3(a.x - p.p.x, 0, a.z - p.p.y).normalized()}
	for i in room.boxes.size():
		var w: Dictionary = room.boxes[i]
		if i == room.door and room.door_node.position.y < 0.0:
			continue
		var rect := (w.rect as Rect2).grow(0.06)
		for k in 9:
			var u := k / 8.0
			var q := a + d * u
			if u < first and rect.has_point(Vector2(q.x, q.z)) and q.y < w.top:
				first = u
				best = {"what": "wall", "at": a + d * maxf(0.0, u - 0.125), "out": -d.normalized()}
				break
	if b.y < 0.06 and a.y > 0.06 and not room.PIT.has_point(Vector2(b.x, b.z)):
		var u := (a.y - 0.06) / maxf(a.y - b.y, 0.001)
		if u < first:
			best = {"what": "floor", "at": a + d * u, "out": Vector3.UP}
	return best

func _land(hit: Dictionary, r: bool) -> void:
	var what: String = TIPS[tip]
	var push := Vector3(_speed.x, 0, _speed.z).normalized()
	var at: Vector3 = hit.at
	room._knock = 1.4
	hits += 1
	if what == "charge":
		_blow_up(at)
		return
	bang.sparks(at, hit.out, 0.9)
	var bites: bool = hit.what in ["body", "post"] if what == "magnet" else hit.what in ["body", "post", "wall"] if what == "grab" else false
	if hit.what == "body":
		_shove(room.crates[hit.i], push, KILOS[what] * 26.0 * (1.5 if what == "ram" else 0.25), at)
	if bites:
		room.snd.once("bite", -3.0, 1.1)
		_stuck = {}
		if hit.what == "body":
			_stuck = {"body": room.crates[hit.i].body, "off": at - room.sim.body_pos(room.crates[hit.i].body), "i": hit.i}
		else:
			_stuck = {"at": at}
		_yank = 0.0
		_wind = 0.0
		if what == "grab":
			room.snd.once("clip_on", 0.0, 0.7)
		_go("stuck")
		return
	room.snd.once("bite" if what == "ram" else "bite_soft", -1.0, 0.7)
	if what == "ram":
		room.snd.once("boom", -11.0, 1.5)
		bang.sparks(at, hit.out, 1.5)
		bang.dust(at, 0.45, 9)
	# It bounces.
	var n: Vector3 = hit.out
	_let_fall((_speed - n * _speed.dot(n) * 1.25) * 0.22 + Vector3.UP * 1.0)

# A blow in newton seconds, on a crate or a practice robot.
func _shove(c: Dictionary, way: Vector3, blow: float, at: Vector3) -> void:
	var kilos: float = c.get("kilos", 40.0)
	room.sim.kick_body(c.body, way * minf(blow / kilos, 11.0))
	if c.has("tip_v"):
		c.tip_v += Vector2(way.x, way.z) * minf(blow / kilos, 7.0) * 1.5 * clampf(at.y, 0.3, 1.2)

func _blow_up(at: Vector3) -> void:
	bang.blast(at, 1.15)
	room.snd.once("boom", 0.0, 1.0)
	room._knock = 1.6
	for c in room.crates:
		var p: Vector3 = room.sim.body_pos(c.body)
		var d := Vector3(p.x - at.x, 0, p.z - at.z)
		var far := d.length()
		if far < 2.6:
			_shove(c, d.normalized() if far > 0.05 else Vector3(_speed.x, 0, _speed.z).normalized(), 420.0 * (1.0 - far / 2.9), Vector3(p.x, 0.9, p.z))
	# The tip is gone. The fold is thrown back.
	_fit = 0.0
	_let_fall(-Vector3(_speed.x, 0, _speed.z).normalized() * 5.0 + Vector3.UP * 3.0)
	for c in [room.loop_c]:
		for i in range(20, LN - 20):
			var q: Vector3 = room.sim.points(c)[i]
			var away := q - at
			if away.length() < 1.6:
				room.sim.throw_point(c, i, (away.normalized() + Vector3.UP * 0.6) * 7.0 * (1.0 - away.length() / 1.6))

# Nothing holds the tip now but the cable. Its weight is on the fold.
func _let_fall(v: Vector3) -> void:
	_stuck = {}
	for i in range(1, LN - 1):
		room.sim.free_point(room.loop_c, i)
	for i in _fold():
		_ask("set_point_weight", [room.loop_c, i, KILOS[TIPS[tip]] * 0.25 if _fit > 0.5 else 0.0])
		room.sim.throw_point(room.loop_c, i, v)
	room.sim.set_gentle(room.loop_c, true)
	_go("back")

static func _fold() -> Array:
	return [34, 35, 36, 37]

# Put the fold in the tip's clamp.
func _carry(x: Transform3D) -> void:
	_tip_at = x
	var off := [Vector3(-0.045, 0, -0.045), Vector3(-0.022, 0, 0.0), Vector3(0.022, 0, 0.0), Vector3(0.045, 0, -0.045)]
	for k in 4:
		room.sim.pin(room.loop_c, _fold()[k], x * off[k])

func _hold(r: bool, l_hit: bool, delta: float) -> void:
	var body: int = _stuck.get("body", -1)
	var at: Vector3 = _stuck.at if body < 0 else room.sim.body_pos(body) + _stuck.off
	var fist: Vector3 = room.arm.fist()
	var flat := Vector3(at.x - fist.x, 0, at.z - fist.z)
	_way = _way.slerp((at - fist).normalized(), 1.0 - exp(-delta * 10.0)) if flat.length() > 0.5 else _way
	_turns = minf(_turns, maxf(1.0, TWIST * room.loop_len * 0.5))
	var x := Transform3D(_spun(), at)
	_tip_at = x
	_pos = at
	if _t < 0.16:
		_straight(0.5 * (1.0 - _t / 0.16))
	var off := [Vector3(-0.045, 0, -0.045), Vector3(-0.022, 0, 0.0), Vector3(0.022, 0, 0.0), Vector3(0.045, 0, -0.045)]
	for k in 4:
		var q: Vector3 = x * off[k]
		if body >= 0:
			room.sim.tie(room.loop_c, _fold()[k], body, q - room.sim.body_pos(body))
		else:
			room.sim.pin(room.loop_c, _fold()[k], q)
	room.sim.set_gentle(room.loop_c, _t < 0.05)
	# A click gives it one good tug. Held, it winds in.
	_yank += delta
	var grab: bool = TIPS[tip] == "grab"
	# The grabber does it by itself: the jaws shut, the cable snaps tight, and in it comes.
	_jaw = move_toward(_jaw, 0.0, delta / 0.06)
	var pulling := r or _yank < 0.28 or grab
	if grab:
		pulling = _yank > YANK
		if _yank > YANK and _yank - delta <= YANK:
			room._knock = 1.1
			room.snd.once("throw", -3.0, 0.8)
	var tight: float = room.sim.real_length(room.loop_c) - room.loop_len
	var least := 2.0 * (1.35 if body >= 0 else 0.85) + 0.2
	if pulling:
		var pull: float = maxf(room.sim.tension_at(room.loop_c, false), room.sim.tension_at(room.loop_c, true))
		_wind = lerpf(_wind, 1.0 - smoothstep(4000.0, 9000.0, pull), 1.0 - exp(-delta * 14.0))
		room.loop_len = maxf(least, room.loop_len - 2.0 * room.tune.reel * (4.2 if grab else 1.9) * _wind * clampf(1.0 - tight / 0.2, 0.0, 1.0) * delta)
		# What hangs loose comes in at once.
		room.loop_len = maxf(least, minf(room.loop_len, move_toward(room.loop_len, 2.0 * fist.distance_to(at) * 1.02 + 0.2, 22.0 * delta)))
		if body >= 0 and flat.length() < (1.9 if grab else 1.5):
			# Caught: it stops in front of him.
			var v: Vector3 = room.sim.body_velocity(body)
			room.sim.kick_body(body, -v * (1.0 - exp(-delta * 14.0)))
	room.arm.hauling = pulling
	if tight > 0.12:
		room.loop_len += minf(tight - 0.12, 0.4)
	# A test without the mouse lets go by letting go. With it, a magnet holds on until he clicks.
	var done := not pulling and not _inp.has("wait") and not grab
	if grab:
		done = _yank > 2.2 or _yank > YANK + 0.1 and (flat.length() < 1.45 if body >= 0 else room.pos().distance_to(Vector2(at.x, at.z)) < 1.25)
	if done or l_hit or tight > 1.5:
		_swing_next = l_hit
		if grab and body >= 0 and not l_hit:
			_shove(room.crates[_stuck.i], -_way, 20.0, at) # it arrives reeling
		room.snd.once("let_go", -8.0)
		_let_fall(Vector3.UP * 1.5)

func _back(r_hit: bool, l_hit: bool, delta: float) -> void:
	# In it comes, faster the more there is, with a moment to drop first.
	var quick: float = smoothstep(0.02, 0.22, _t) * (11.0 + room.loop_len * 2.2)
	room.loop_len = move_toward(room.loop_len, GUN, quick * delta)
	_kick = 0.0
	_turns = move_toward(_turns, 0.0, delta * 9.0)
	if l_hit and not _inp.get("r", false):
		_swing_next = true
	if _swing_next and room.loop_len <= CLUB + 0.3:
		_swing_next = false
		_unload()
		_go("club")
		combo.stop()
		combo._queued = "l"
		combo._queued_for = 0.5
		return
	if room.loop_len <= GUN + 0.02:
		_unload()
		_idle += delta
		if r_hit or _queue_shot or _inp.has("wait") and _inp.get("r", false):
			_queue_shot = false
			_go("shoot")
		elif _idle > 0.6:
			_away()
	elif r_hit:
		_queue_shot = true
var _queue_shot := false

func _unload() -> void:
	_ask("set_fast", [room.loop_c, 0.0])
	for i in _fold():
		_ask("set_point_weight", [room.loop_c, i, 0.0])

# ---------------- his body ----------------

func _looking(way: Vector3) -> Basis:
	var x := Vector3.UP.cross(way)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	return Basis(x, way.cross(x), way)

# Where the tip sits when the cable is folded short: on the line out of his fist.
func _muzzle() -> Transform3D:
	var h: Transform3D = room.arm.grip_line()
	return Transform3D(_looking(h.basis.z.normalized()), h * Vector3(0, 0, maxf(0.12, (room.loop_len * 0.5 - 0.06) / Arm.K)))

# Ties both ends of the loop, and as much of it as the fist clamps, along the grip. Called with the
# fist where it will be at the end of this step.
func hold(at: Vector3, shift: Vector3) -> void:
	var c: int = room.loop_c
	var h: Transform3D = room.arm.grip_line()
	h.origin += shift
	var seg: float = room.loop_len / (LN - 1)
	var u: float = smoothstep(0.55, 1.0, room.in_one_hand)
	# Loaded for a shot, the clamp has all of it.
	var far := 0.9 if mode == "shoot" else HELD
	var now: PackedVector3Array = room.sim.points(c)
	for i in range(0, LN / 2):
		var s := i * seg
		var mine := s <= far
		for e in 2:
			var k := i if e == 0 else LN - 1 - i
			if mine and u > 0.0 and mode != "stuck" or mine and i < 4 and u > 0.0:
				var q := h * (Vector3(-Arm.FOLD if e == 0 else Arm.FOLD, 0, s / Arm.K))
				if mode == "shoot":
					# Round the fold.
					var edge: float = room.loop_len * 0.5 - s
					q = h * Vector3((-1.0 if e == 0 else 1.0) * Arm.FOLD * sqrt(clampf(edge / (Arm.FOLD * 1.4), 0.0, 1.0)), 0, s / Arm.K)
				if _turns > 0.0 and mode in ["shoot", "fly"]:
					var w := TAU * _turns * s / maxf(0.1, room.loop_len * 0.5)
					var side := (h.affine_inverse() * q).x
					q = h * Vector3(side * cos(w), side * sin(w), s / Arm.K)
				room.sim.tie(c, k, room.me, now[k].lerp(q, u) - at if u < 1.0 else q - at)
			elif k != 0 and k != LN - 1 and not (mode in ["fly", "stuck"] and k in _fold()):
				room.sim.free_point(c, k)
	# Past the clamp the two strands stay side by side, like a cable folded on itself.
	_ask("set_twist", [c, _turns if mode != "club" else 0.0])
	_ask("set_pair", [c, 2, 36, 2.0 * Arm.FOLD * Arm.K, 1.0 if u > 0.0 else 0.0])
	room.sim.set_thick(c, 1.0 if combo.busy() or mode != "club" else 5.0)
	room.sim.set_air(c, Vector3.ZERO)
	match mode:
		"club":
			# Firm while it is swung, and it hangs by its own weight once the blow is spent.
			var spent: bool = not combo.busy() or combo.t > float(combo.MOVES[combo.move].cancel) + 0.1
			_firm = lerpf(_firm, room.tune.club_stiff * 0.1 if spent else room.tune.club_stiff, 1.0 - exp(-_dt * (6.0 if spent else 30.0)))
			_ask("set_stiff", [c, _firm])
			_ask("set_fast", [c, 24.0 if combo.busy() else 0.0])
		"shoot", "fly":
			_ask("set_stiff", [c, 40.0])
		_:
			_ask("set_stiff", [c, -1.0])

func pose(delta: float) -> Dictionary:
	if mode == "":
		_w = move_toward(_w, 0.0, delta * 4.0)
	else:
		_w = move_toward(_w, 1.0, delta * 7.0)
	if _w <= 0.0:
		_rig = {}
		return {}
	var face := atan2(room.aim_dir.x, room.aim_dir.y)
	var out := {}
	match mode:
		"club", "":
			if combo.weight > 0.0 and mode == "club":
				_spring(CARRY, 12.0, delta)
				var k := combo.weight
				var mix := _rig.duplicate()
				var hot := combo.rig()
				for n in hot:
					mix[n] = lerp(_rig[n], hot[n], k) if _rig.has(n) else hot[n]
				_rig_v = {}
				out = mix
				if k >= 1.0:
					_rig = hot.duplicate()
			else:
				_spring(CARRY, 9.0, delta)
				out = _rig
		_:
			var goal := AIM.duplicate()
			var to: Vector3 = _stuck_at() if mode == "stuck" else _target()
			var from: Vector3 = room.arm.fist()
			goal.club = Vector2(0.0, clampf(atan2(to.y - from.y, maxf(0.6, Vector2(to.x - from.x, to.z - from.z).length())), -0.7, 0.5))
			var quick := 17.0
			if mode == "stuck":
				goal.merge(HAUL, true)
				quick = 9.0
			elif _kick > 0.0:
				_kick = maxf(0.0, _kick - delta / 0.2)
				goal.merge(KICK, true)
				quick = 38.0
			elif mode == "shoot":
				for k in LOAD:
					goal[k] = lerp(goal[k], LOAD[k], _coil)
			_spring(goal, quick, delta)
			out = _rig
	# Walking, his legs are his own.
	return {"rig": out, "rig_w": smoothstep(0.0, 1.0, _w), "face": face}

func _stuck_at() -> Vector3:
	return _stuck.at if _stuck.has("at") else room.sim.body_pos(_stuck.body) + _stuck.off if _stuck.has("body") else _pos

func _spring(goal: Dictionary, quick: float, dt: float) -> void:
	if _rig.is_empty():
		_rig = CARRY.duplicate()
		_rig_v = {}
	for k in goal:
		var x = _rig.get(k, goal[k])
		var v = _rig_v.get(k, x * 0.0)
		var n := 1.0 + quick * dt
		var nv = (v + (goal[k] - x) * quick * quick * dt) / (n * n)
		_rig[k] = x + nv * dt
		_rig_v[k] = nv

# What he is swinging at: the nearest one in front within a couple of steps.
func _prey() -> Vector2:
	var best := Vector2.INF
	var near := 3.6
	for c in room.crates:
		var p: Vector3 = room.sim.body_pos(c.body)
		var d := Vector2(p.x, p.z) - (room.pos() as Vector2)
		if d.length() < near and absf(room.aim_dir.angle_to(d)) < 0.9:
			near = d.length()
			best = Vector2(p.x, p.z)
	return best

# How he moves while he fights: the swing carries him forward.
func walk(wish: Vector2, delta: float) -> Vector2:
	if mode == "club" and combo.busy():
		# And the last step to whatever is in front of him.
		var to := _prey()
		var go: Vector2 = room.aim_dir * float(_ev.travel) / maxf(delta, 0.001)
		if to != Vector2.INF and combo.t > 0.1 and combo.t < float(combo.MOVES[combo.move].hit[1]) and not _long:
			var far := (to - room.pos() as Vector2).length() - (1.05 if combo.move == "l2" else 1.35)
			go = (to - room.pos() as Vector2).normalized() * clampf(far * 11.0, 0.0, 7.0)
		return wish * 0.25 + go
	if mode in ["shoot", "fly"]:
		# The shot shoves him back.
		return wish * 0.55 - (room.aim_dir as Vector2) * 5.0 * _kick * _kick
	return wish

# ---------------- after the step ----------------

func after(delta: float) -> void:
	var line: PackedVector3Array = room.sim.points(room.loop_c)
	if mode == "club":
		_strike(line, delta)
	_before = line
	_streak(line, delta)
	_mark_target()
	var what: String = TIPS[tip]
	var shown := mode in ["shoot", "fly", "stuck", "back"] and not (mode == "back" and _fit < 0.5)
	for n in _kit:
		_kit[n].visible = shown and n == what
	if not shown:
		return
	if mode in ["shoot", "back"]:
		var mid := (line[35] + line[36]) * 0.5
		var way := mid - (line[31] + line[40]) * 0.5
		if way.length() > 0.02:
			_way = way.normalized() if mode == "shoot" else _way.slerp(way.normalized(), 1.0 - exp(-delta * 18.0))
		_tip_at = Transform3D(_spun(), mid - _way * 0.02)
	if what == "grab":
		if mode in ["shoot", "back"]:
			_jaw = move_toward(_jaw, 0.25 + 0.75 * _coil if mode == "shoot" else 0.5, delta * 6.0)
		for i in 3:
			var turn := Basis(Vector3.BACK, TAU * i / 3.0 + PI * 0.5)
			_jaws[i].transform = Transform3D(turn * Basis(Vector3.UP, lerpf(-0.12, 0.95, _jaw)), turn * Vector3(0.070, 0, 0.195))
	_kit[what].global_transform = _tip_at.scaled_local(Vector3.ONE * lerpf(0.3, 1.0, smoothstep(0.0, 1.0, _fit)))

# Kilos behind the blow: the last of a string and the long one have all of him in them.
func _blow() -> float:
	return 9.0 if _long else 8.0 if combo.move == "l3" else 1.0

# What the club meets, and how hard: the speed is the cable's own.
func _strike(line: PackedVector3Array, delta: float) -> void:
	if _before.size() != line.size():
		return
	swing_speed = lerpf(swing_speed, ((line[35] - _before[35]) / delta).length(), 0.5)
	if not combo.busy() or combo.t < 0.2:
		return
	for i in room.crates.size():
		if _struck.has(i):
			continue
		var c: Dictionary = room.crates[i]
		var p: Vector3 = room.sim.body_pos(c.body)
		var r: float = c.get("wide", 0.42) + 0.11
		for k in range(10, LN - 10):
			var q := line[k]
			if q.y > c.get("tall", 0.6) + 0.05 + c.y:
				continue
			var near := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(_before[k].x, _before[k].z), Vector2(q.x, q.z))
			if near.distance_to(Vector2(p.x, p.z)) > r:
				continue
			var v := (q - _before[k]) / delta
			if v.length() < 4.0:
				continue
			# About three kilos of cable lands there, more behind a long one.
			var into := Vector3(p.x - room.pos().x, 0, p.z - room.pos().y).normalized()
			var way := (Vector3(v.x, 0, v.z).normalized() * 0.55 + into).normalized()
			if _struck.is_empty():
				_stop = 0.09 if _long or combo.move == "l3" else 0.045
			_struck[i] = true
			_foe = i
			hits += 1
			_shove(c, way, v.length() * _blow(), Vector3(near.x, q.y, near.y))
			if c.has("tip_v"):
				c.tip_v += Vector2(way.x, way.z) * v.length() * 0.14
			bang.sparks(Vector3(near.x, q.y, near.y), -way + Vector3.UP * 0.4, 0.6 + 0.5 * float(_long))
			room._knock = 0.9 if not _long else 1.3
			room.snd.once("bite", -2.0, 0.75)
			break
