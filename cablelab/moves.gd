extends Node3D
# Fighting with the rope: the folded club and its long swing, and the rope gun with its tips.
# The cable is the loop in his hand, folded double in his right fist. Everything past the fist is the
# simulation's (src/cable_sim.cpp): this only moves the fist, lets cable in and out, and says what a hit does.
#   left click: swing. Hold it and let go: one big blow.
#   right held and let go: shoot the tip. Again, to fling what it bit. mouse.gd reads the buttons.
const Combo := preload("res://scripts/combo.gd")
const Bang := preload("res://bang.gd")
const Arm := preload("res://cable_arm.gd")
const Show := preload("res://gear_show.gd")

const LN := 72                   # points in the loop, as in main.gd
const CLUB := 2.5                # cable in the folded club, both strands
const LONG := 6.6                # and at the far end of a full long swing
const GUN := 1.15                # folded short, the tip sits just past his fist
const HELD := 0.20               # the fist and its clamp hold this much of each strand
const RANGE := 10.0
const SPEED := 60.0              # the tip leaves at this from a full pull, m/s
const SLOW := 34.0               # and from none
const TIPS := ["ram", "magnet", "charge"]
const NAMES := {"ram": "Ram: punches", "magnet": "Magnet: sticks to steel and pulls it in", "charge": "Charge: blows up where it lands"}
const KILOS := {"ram": 10.0, "magnet": 4.0, "charge": 3.0}
const TWIST := 1.6               # turns a metre: in the air the two strands are wound round each other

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
var blows: Array = []            # the last few he started, for the tests
var club := CLUB                 # cable in the club now: he can wind it short and quick, or let it out
var _then := ""                  # the blow a click has asked for, and how long that still counts
var _then_for := 0.0
var _press := Vector2.DOWN       # the way he faced when left went down
var _press_open := false         # that press may still turn into a heavy blow
var _juggle := 0.0               # above 0, whoever he threw in the air can be followed up
var _string_b := false
var _slipped := 0.0
var _dash := Vector2.ZERO
var _dash_t := 0.0
var _space_was := false
var swing_speed := 0.0           # how fast the end of the club goes, m/s

var show_: Node3D                # the launcher and the tips, drawn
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
var _reach := CLUB
var _struck := {}
var _before := PackedVector3Array()
var _fit := 1.0                  # a fresh tip being clamped on, 0 to 1
var _aim := Vector3.ZERO
var _kick := 0.0
var _coil := 0.0                 # how long he has been braced to shoot, 0 to 1
var _turns := 0.0                # how often the strands go round each other, fist to fold
var _inp := {}
var _power := 0.5                # how hard the slingshot was pulled, 0 to 1
var _swing_next := false
var _flung := false              # what the magnet holds has been flung, so the two strands came untwisted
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
	me.show_ = Show.on(room_, me)
	me.add_child(me.show_)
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
	_foe = -1
	_stuck = {}
	_w = 0.0
	_rig = {}
	_reach = club
	_then = ""
	_slam_in = 0.0
	_juggle = 0.0
	_dash_t = 0.0
	_before = PackedVector3Array()
	_fit = 1.0

# True while the loop is folded in his fist, so main.gd leaves it alone.
func busy() -> bool:
	return mode != ""

# Something that will not move holds him by the cable.
func anchored() -> bool:
	return mode == "stuck" and not _stuck.has("body")

# What the tip has hold of, as main.gd's caught() says it.
func caught() -> Dictionary:
	if mode != "stuck":
		return {}
	return {"i": _stuck.i} if _stuck.has("i") else {"at": Vector2(_stuck.at.x, _stuck.at.z)}

func let_go() -> void:
	if mode == "stuck":
		_let_fall(Vector3.UP * 1.5)

func hauls() -> bool:
	return mode == "stuck" and _stuck.has("body")

# Clamp another tip on. Out of his hand, the new one shows once the cable is back.
func fit(k: int) -> void:
	tip = k
	_fit = 0.0

# Is he free to look where he likes?
func locks_aim() -> bool:
	return combo.busy() and (combo.t > 0.2 or combo.waiting) and mode == "club"

# While a string of blows runs he keeps square to the one he just hit, which the blow has knocked
# about, unless the pointer is plainly on something else.
func _off(i: int) -> float:
	var q: Vector3 = room.sim.body_pos(room.crates[i].body)
	return _pointer.distance_to(Vector2(q.x, q.z))

var _pointer := Vector2.ZERO
func face_at(pointer: Vector2) -> Vector2:
	_pointer = pointer
	if mode != "club" or not combo.busy() or _long:
		return pointer
	if _foe < 0:
		# Nobody hit yet: if the pointer is on one within reach, or on himself, that is who he means.
		var mine := -1
		var near := 2.2
		for i in room.crates.size():
			var c: Dictionary = room.crates[i]
			if c.has("small") or c.get("dead", 0.0) > 0.0:
				continue
			var b: Vector3 = room.sim.body_pos(c.body)
			var far := Vector2(b.x, b.z).distance_to(room.pos())
			if far < near and (_off(i) < 1.5 or _ahead(i, 0.9)):
				near = far
				mine = i
		if mine < 0:
			return pointer
		var p: Vector3 = room.sim.body_pos(room.crates[mine].body)
		return Vector2(p.x, p.z)
	var q: Vector3 = room.sim.body_pos(room.crates[_foe].body)
	var it := Vector2(q.x, q.z)
	var here: Vector2 = room.pos()
	if it.distance_to(here) > 3.0 or q.y < -1.0 or pointer.distance_to(it) > 2.4 and pointer.distance_to(here) > 1.6 and not _ahead(_foe, 1.0):
		return pointer
	return it

# Where he looks, a body close by and roughly ahead is who he means.
func _ahead(i: int, wide: float) -> bool:
	var q: Vector3 = room.sim.body_pos(room.crates[i].body)
	var here: Vector2 = room.pos()
	return _pointer.distance_to(here) > 0.3 and absf((_pointer - here).angle_to(Vector2(q.x, q.z) - here)) < wide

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
	_dash_t -= delta
	var space: bool = inp.get("dodge", false)
	var jump: bool = space and not _space_was
	_space_was = space
	# A dash breaks off whatever he was at, and one pressed a little early waits its turn.
	_hop_for = 0.18 if jump else _hop_for - delta
	if _hop_for <= 0.0 or _dash_t > -0.10 or anchored():
		pass
	elif room.state != "" or room._grab < 1.0 or not mode in ["", "club"]:
		# His hands are full: only his feet go.
		_hop_for = 0.0
		_leap(inp.get("move", Vector2.ZERO))
	else:
		_hop_for = 0.0
		break_off()
		if mode == "":
			_go("club")
			combo.stop()
			room.one_hand = true
			room.sim.set_gentle(room.loop_c, true)
		_dodge(inp.get("move", Vector2.ZERO))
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
	_caught = _caught + delta if over > (0.4 if combo.busy() else 0.16) and not mode in ["fly", "stuck"] else 0.0
	# The tip feels its own way through the air, so the line behind it is clear, and rubs on nothing.
	if _caught > 0.05 or mode == "fly" or mode == "shoot" and room.loop_len > GUN + 0.3:
		_free = true
	elif mode == "stuck" or over < 0.05 and room.loop_len <= club + 0.05:
		_free = false
	room.sim.set_ghost(room.loop_c, _free)
	if _caught > 0.0 and is_finite(over):
		room.loop_len = minf(room.sim.get_length(room.loop_c) + over * 0.5, RANGE * 2.2)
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
	_big = false
	_loosen()
	_ask("set_pair", [room.loop_c, 0, 0, 0.0, 0.0])
	_ask("set_fast", [room.loop_c, 0.0])
	_ask("set_stiff", [room.loop_c, -1.0])
	_twist(0.0)
	room.sim.set_ghost(room.loop_c, false)

func _loosen() -> void:
	for i in range(1, LN - 1):
		room.sim.free_point(room.loop_c, i)
		_ask("set_point_weight", [room.loop_c, i, 0.0])

# ---------------- the club ----------------

# Each click is the next blow of a string, as in the demo. Two strings by turns, 1: two cuts, a rising cut,
# a turning cut, the felling cut. 2: chop, ankle hook, stab, windmill. What changes them:
#   walking as he clicks    the first blow goes that way: forward, back or to a side
#   a beat's wait           the string branches: whirlwind, uppercut, flurry, hook, ram, lunge
#   held and dragged        a heavy blow: up throws them in the air, down slams, sideways sweeps long
#   held still              one big blow: the longer it is held, the harder and wider it lands
#   out of a dodge          a lunge, or a low turning cut if they are close
#   after an uppercut       three blows in the air
func _club(down: bool, hit: bool, delta: float) -> void:
	_held_for = _held_for + delta if down else 0.0
	_then_for -= delta
	_juggle -= delta
	if hit:
		_press = room.aim_dir
		_press_open = true
		_then = _next_blow()
		_then_for = 0.5
	if not down:
		_press_open = false
	if hit or not down:
		_mine = false
	if room.in_one_hand < 0.55 and not combo.move.begins_with("dodge"):
		_then_for = maxf(_then_for, 0.3)
		_reach = minf(_reach, club)
		room.loop_len = move_toward(room.loop_len, club, delta * 7.0)
		return
	if _then != "" and (_may() or combo.move.begins_with("dodge") and combo.t > 0.16):
		if _then_for > 0.0:
			_begin(_then)
			_mine = down
		_then = ""
	var slow := 1.0
	# Still held: a drag picks a heavy blow, and holding still loads the long swing.
	if down and _press_open and not combo.swinging():
		var drag: Vector2 = _inp.get("drag", Vector2.ZERO)
		if drag.length() > 0.075:
			_press_open = false
			_heavy(drag)
		elif _held_for > 0.19 and not _big and (not combo.busy() or combo.t < float(combo.MOVES[combo.move].get("hit", [0.0])[0])):
			_big_one()
	if _long and combo.t <= 0.28:
		_charge = minf(0.5, _charge + delta / 0.7) if down else maxf(_charge, 0.25)
	if _long and combo.t > 0.28:
		slow = 0.8 if combo.t < 0.56 else 1.0
	if _big and combo.waiting and down:
		var was := _charge
		_charge = minf(1.0, _charge + delta / 0.85)
		# The cable shakes as he gathers himself, and it clanks home when he has it all.
		room._knock = maxf(room._knock, 0.35 * _charge)
		if _charge >= 1.0 and was < 1.0:
			room.snd.once("bite", -5.0, 1.5)
			bang.sparks(room.arm.fist(), Vector3.UP, 0.8)
			bang.flash(room.arm.fist(), Color(1.0, 0.6, 0.25), 3.0, 3.0, 0.3)
	# A tap comes straight down. Still pressed, he waits wound up until it is clear whether he is holding.
	if _mine and _press_open and combo.busy() and _held_for < 0.2 and combo.MOVES[combo.move].has("hit"):
		slow = minf(slow, maxf(0.0, (float(combo.MOVES[combo.move].hit[0]) - 0.03 - combo.t) / (delta * 1.9)))
	_ev = combo.step(delta * slow * _pace(), false, false, down and (_long or combo.waiting))
	if _ev.again:
		_struck = {}
	# The cable comes down a moment behind his hand.
	if _ev.slam:
		_slam_in = 0.09
	if _slam_in > 0.0:
		_slam_in -= delta
		if _slam_in <= 0.0 and combo.move != "":
			_slam()
	# Cable out through the arm as the long one comes round, and back in after it.
	var want := club
	var quick := 9.0
	if _long and combo.busy():
		if combo.t > 0.33 and combo.t < 0.86:
			if _reach <= club + 0.01:
				room.snd.once("throw", -5.0, 0.7)
			want = lerpf(club + 1.0, club + LONG - CLUB, _charge)
			quick = 30.0
		elif combo.t >= 0.86:
			quick = 11.0
	if _big and combo.busy() and not combo.waiting and combo.t < 0.6:
		want = club + 0.7 * _charge
		quick = 12.0
	if combo.move == "step_b" and combo.busy() and combo.t < 0.4:
		# Going away from them, he lets some out to reach.
		want = club + 1.5
		quick = 20.0
	_reach = move_toward(_reach, want, quick * delta)
	room.loop_len = move_toward(room.loop_len, _reach, 32.0 * delta)
	if not combo.busy():
		_long = false
		_big = false
		_foe = -1
		_idle += delta
		if _idle > 4.0:
			_away()
	else:
		_idle = 0.0

# He winds up in a hurry, strikes at full speed, and once it has landed the next click can have him.
func _pace() -> float:
	if not combo.busy():
		return 1.0
	var m: Dictionary = combo.MOVES[combo.move]
	if not m.has("hit"):
		return 1.0
	if combo.t < float(m.hit[0]) - 0.03:
		return 1.0 if _juggle > 0.0 else 1.9
	if combo.t < float(m.hit[1]):
		return 1.2
	return 1.9 if combo.t < float(m.cancel) else 1.25

# The next blow may start: as soon as this one has landed and swung through.
func _may() -> bool:
	if not combo.busy() or combo.ready_for_more():
		return true
	var m: Dictionary = combo.MOVES[combo.move]
	return not _struck.is_empty() and m.has("hit") and combo.t > float(m.hit[1]) + 0.02

func _begin(to: String) -> void:
	combo._start(to, _ev)
	_long = false
	_big = false
	_struck = {}
	_slipped = float(combo.MOVES[to].get("slip", 0.0))
	blows.append(to)
	if blows.size() > 12:
		blows.pop_front()
	if combo.MOVES[to].has("hit"):
		room.snd.once("swish", -4.0, 0.8 if combo.MOVES[to].kind in ["slam", "spin"] else 0.95)

# Further round, and the whole of him behind it.
func _sweep(to: String) -> void:
	_begin(to)
	combo.waiting = true
	_long = true
	_charge = 0.0

# Held still: wound right back for as long as he is told to, and then all of it comes down at once.
func _big_one() -> void:
	_press_open = false
	_then = ""
	_begin("heavy")
	combo.waiting = true
	_big = true
	_charge = 0.0
var _big := false

# He takes the club out, without a blow.
func take_out() -> void:
	_idle = 0.0
	if mode == "" and room.state == "" and room._grab >= 1.0:
		_go("club")
		combo.stop()
		room.one_hand = true
		room.sim.set_gentle(room.loop_c, true)

# What this click means.
func _next_blow() -> String:
	var now: String = combo.move
	if now.begins_with("dodge") and combo.busy():
		var near := _prey()
		return "phantom" if near != Vector2.INF and near.distance_to(room.pos()) < 2.0 else "lunge"
	if _juggle > 0.0:
		_juggle = 0.0
		return "j1"
	if combo.busy():
		var m: Dictionary = combo.MOVES[now]
		if m.has("pause") and combo.t > float(m.cancel) + 0.2:
			return m.pause
		return m.next.l
	var go: Vector2 = _inp.get("move", Vector2.ZERO)
	if go.length() > 0.4:
		var turn: float = (room.aim_dir as Vector2).angle_to(go)
		if absf(turn) > PI * 0.72:
			return "step_b"
		if absf(turn) > PI * 0.28:
			return "step_r" if turn > 0.0 else "step_l"
		var near := _prey()
		if near == Vector2.INF or near.distance_to(room.pos()) > 1.7:
			return "step_f"
	_string_b = not _string_b
	return "l1" if _string_b else "m1"

func _heavy(drag: Vector2) -> void:
	_then = ""
	if absf(drag.y) >= absf(drag.x):
		_begin("upper" if drag.y < 0.0 else "heavy")
		combo.waiting = true
		return
	_sweep("sweep_r" if drag.x > 0.0 else "sweep_l")

# Space: a quick step out of the way, whichever way he is walking, or back.
var _hop_for := 0.0
func _leap(way: Vector2) -> void:
	_dash = way.normalized() if way.length() > 0.2 else -(room.aim_dir as Vector2)
	_dash_t = 0.20
	room.snd.once("throw", -12.0, 1.3)
	var here: Vector2 = room.pos()
	bang.dust(Vector3(here.x, 0.08, here.y), 0.45, 8, Vector3(-_dash.x, 0.2, -_dash.y))

# Lets go of the blow he is in the middle of.
func break_off() -> void:
	combo.stop()
	combo.waiting = false
	_big = false
	_then = ""
	_slam_in = 0.0

func _dodge(way: Vector2) -> void:
	_leap(way)
	var turn: float = (room.aim_dir as Vector2).angle_to(_dash)
	_begin("dodge_b" if absf(turn) > PI * 0.75 else "dodge_f" if absf(turn) < PI * 0.25 else "dodge_r" if turn > 0.0 else "dodge_l")
	_then = ""

# The club comes down on the floor: it shakes, and so does whoever stands close.
func _slam() -> void:
	var line: PackedVector3Array = room.sim.points(room.loop_c)
	var at := Vector3(line[35].x, 0.05, line[35].z)
	var more := _charge if _big else 0.0
	room.stop(0.07 + 0.06 * more)
	room.jolt(room.aim_dir, 0.6 + 0.4 * more)
	room.snd.once("thump", 0.0, 0.7)
	room.snd.once("boom", -7.0 + 6.0 * more, 1.2 - 0.4 * more)
	bang.dust(at, 0.7, 14)
	bang.sparks(at, Vector3.UP, 0.8 + 1.4 * more)
	if more > 0.3:
		# It rolls out along the floor.
		bang.flash(at + Vector3.UP * 0.4, Color(1.0, 0.6, 0.28), 6.0 * more, 6.0, 0.3)
		for k in 12:
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 12.0)
			bang.dust(Vector3(at.x, 0.12, at.z) + out * (0.5 + 0.7 * more), 0.6, 3, out)
	if room.charged:
		room.volt.burst(at, Vector3.UP, 1.3)
	if _big and room.power >= room.FULL:
		room.let_loose(at)
	for i in room.crates.size():
		var c: Dictionary = room.crates[i]
		var p: Vector3 = room.sim.body_pos(c.body)
		var d := Vector3(p.x - at.x, 0, p.z - at.z)
		if _struck.has(i) or d.length() > 1.5 + 1.5 * more + c.wide:
			continue
		_struck[i] = true
		hits += 1
		var k := (1.0 - 0.6 * smoothstep(0.7, 1.9 + 1.5 * more, d.length())) * (1.0 + more)
		_shove(c, d.normalized(), 150.0 * k, p)
		room.things.pop(c, 2.6 * k)
		if more > 0.5:
			room.things.trip(i, Vector2(d.x, d.z).normalized())
		room.things.hurt(i, float(combo.MOVES[combo.move].dmg) * 0.9 * k * room.chained(), d.normalized(), Vector3(p.x, 0.5, p.z))

var _slam_in := 0.0
var _mine := false                # the press that started this blow is still down

func lift() -> float:
	return combo.lift() if mode == "club" else 0.0

# ---------------- the rope gun ----------------

func _ready_shot(delta: float) -> void:
	_reach = club
	# The cable is drawn back as far as the slingshot is.
	_coil = move_toward(_coil, maxf(0.25, _inp.pull), delta / 0.14) if _inp.has("pull") else minf(1.0, _coil + delta / 0.45)
	# The sled draws the tip back with it.
	var gun := Show.loop_for(_coil)
	room.loop_len = move_toward(room.loop_len, gun, delta * 9.0)
	# The fist winds the two strands round each other, and that is what makes the shot fly straight.
	_twist(move_toward(_turns, 0.8 * _coil, delta * 5.0))
	# It goes as soon as his arm is up and the tip is clamped on.
	if not _inp.get("wait", false) and room.in_one_hand >= 0.99 and _w > 0.93 and _t > 0.16 and _fit >= 1.0 and room.loop_len < gun + 0.12:
		_shoot()

func _shoot() -> void:
	_power = _inp.get("pull", 0.5)
	var quick := lerpf(SLOW, SPEED, _power)
	var h := _muzzle()
	_pos = h.origin
	var to: Vector3 = _target()
	var d := to - _pos
	var far := Vector2(d.x, d.z).length()
	# Aimed a touch high, for the drop on the way.
	var time := maxf(0.03, far / quick)
	_speed = Vector3(d.x / maxf(far, 0.01) * quick, d.y / time + 0.5 * room.sim_gravity() * time, d.z / maxf(far, 0.01) * quick)
	_way = _speed.normalized()
	_kick = 1.0
	_go("fly")
	room._knock = 0.5 + 0.8 * _power
	room.snd.once("throw", 1.0, 1.3 + 0.4 * _power)
	room.snd.once("boom", -15.0, 2.1)
	bang.dust(_pos, 0.25, 7, _way)
	bang.sparks(_pos, _way, 0.45)
	_ask("set_fast", [room.loop_c, quick + 10.0])

# Wound round each other the two strands are one stiff rope. The sim does it and the arm draws it.
func _twist(turns: float) -> void:
	_turns = turns
	room.sim.set_twist(room.loop_c, turns)
	room.arm.wound = turns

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
	_carry(_spun())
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
	return {"at": hit.at, "out": false, "good": hit.what in ["body", "post"] if what == "magnet" else hit.what == "body"}

# Enough cable for the tip to be here, and never less than is already out.
func _feed_to(at: Vector3) -> void:
	# Two per cent short of what it needs, it flies taut and hardly waves.
	var d: float = room.arm.fist().distance_to(at)
	_twist(maxf(_turns, TWIST * d))
	room.loop_len = maxf(room.loop_len, room.sim.pair_length(room.loop_c, 34, maxf(0.1, d - 0.045)) * 0.98)

# The tip turns with the strands behind it.
func _spun() -> Transform3D:
	var w: Vector3 = room.sim.pair_dir(room.loop_c, 34)
	w -= _way * w.dot(_way)
	if w.length() < 0.1:
		return Transform3D(_looking(_way), _pos)
	w = w.normalized()
	return Transform3D(Basis(w, _way.cross(w), _way), _pos)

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
	var bites: bool = hit.what in ["body", "post"] if what == "magnet" else false
	if hit.what == "body":
		_shove(room.crates[hit.i], push, KILOS[what] * 26.0 * (lerpf(0.9, 2.1, _power) if what == "ram" else 0.25), at)
		room.things.hurt(hit.i, lerpf(35.0, 75.0, _power) if what == "ram" else 6.0, push, at)
	if bites:
		room.snd.once("bite", -3.0, 1.1)
		_stuck = {}
		if hit.what == "body":
			_stuck = {"body": room.crates[hit.i].body, "off": at - room.sim.body_pos(room.crates[hit.i].body), "i": hit.i}
		else:
			_stuck = {"at": at}
		_yank = 0.0
		_flung = false
		_wind = 0.0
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
	if blow > 250.0:
		room.knock_loose(c)
	room.sim.kick_body(c.body, way * minf(blow / kilos, 13.0))
	if c.has("tip_v"):
		c.tip_v += Vector2(way.x, way.z) * minf(blow / kilos, 7.0) * 1.5 * clampf(at.y, 0.3, 1.2)

func _blow_up(at: Vector3) -> void:
	blast(at)
	for i in room.crates.size():
		var p: Vector3 = room.sim.body_pos(room.crates[i].body)
		var far := Vector2(p.x - at.x, p.z - at.z).length()
		if far < 2.6:
			room.things.hurt(i, 110.0 * (1.0 - far / 3.4), Vector3(p.x - at.x, 0, p.z - at.z).normalized(), Vector3(p.x, 0.8, p.z), false)
			room.things.pop(room.crates[i], 3.2 * (1.0 - far / 3.0))
	# The tip is gone. The fold is thrown back.
	_fit = 0.0
	_let_fall(-Vector3(_speed.x, 0, _speed.z).normalized() * 5.0 + Vector3.UP * 3.0)
	_scatter(at)

func blast(at: Vector3) -> void:
	bang.blast(at, 1.15)
	room.snd.once("boom", 0.0, 1.0)
	room._knock = 1.6
	for c in room.crates:
		var p: Vector3 = room.sim.body_pos(c.body)
		var d := Vector3(p.x - at.x, 0, p.z - at.z)
		var far := d.length()
		if far < 2.6:
			_shove(c, d.normalized() if far > 0.05 else Vector3(_speed.x, 0, _speed.z).normalized(), 420.0 * (1.0 - far / 2.9), Vector3(p.x, 0.9, p.z))

func _scatter(at: Vector3) -> void:
	for c in [room.loop_c]:
		for i in range(20, LN - 20):
			var q: Vector3 = room.sim.points(c)[i]
			var away := q - at
			if away.length() < 1.6:
				room.sim.throw_point(c, i, (away.normalized() + Vector3.UP * 0.6) * 7.0 * (1.0 - away.length() / 1.6))

# Nothing holds the tip now but the cable. Its weight is on the fold.
func _let_fall(v: Vector3) -> void:
	_stuck = {}
	# His reel gives first, or the cable would whip back at him with all that was stretched into it.
	room.loop_len = maxf(room.loop_len, room.sim.pair_length(room.loop_c, 34, maxf(0.1, room.arm.fist().distance_to(_pos) - 0.045)))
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
	if body >= 0:
		_stuck.off.y += room.crates[_stuck.i].y - float(_stuck.get("y", room.crates[_stuck.i].y))
		_stuck["y"] = room.crates[_stuck.i].y
		if room.tight < 0.0:
			room.loop_len = minf(room.loop_len + 1.6 * float(room.tune.reel) * delta, RANGE * 2.0)
	var at: Vector3 = _stuck.at if body < 0 else room.sim.body_pos(body) + _stuck.off
	var fist: Vector3 = room.arm.fist()
	var flat := Vector3(at.x - fist.x, 0, at.z - fist.z)
	_way = _way.slerp((at - fist).normalized(), 1.0 - exp(-delta * 10.0)) if flat.length() > 0.5 else _way
	# Flung things take the cable with them, so it untwists and runs free.
	_flung = _flung or room._free > 0.0
	_twist(move_toward(_turns, 0.0, delta * 20.0) if _flung else TWIST * fist.distance_to(at))
	_pos = at
	var x := _spun()
	_tip_at = x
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
	var free: bool = room._free > 0.0
	var pulling: bool = not free and (r or _yank < 0.28 or not room._sling.is_empty())
	if free:
		# Flung away from him, it takes the cable with it.
		room.loop_len = clampf(2.0 * fist.distance_to(at) * 1.03 + 0.3, room.loop_len, RANGE * 2.0)
	var tight: float = room.sim.real_length(room.loop_c) - room.loop_len
	var least := 2.0 * (1.35 if body >= 0 else 0.85) + 0.2
	if pulling:
		var pull: float = maxf(room.sim.tension_at(room.loop_c, false), room.sim.tension_at(room.loop_c, true))
		_wind = lerpf(_wind, 1.0 - smoothstep(4000.0, 9000.0, pull), 1.0 - exp(-delta * 14.0))
		room.loop_len = maxf(least, room.loop_len - 2.0 * room.tune.reel * 1.9 * _wind * clampf(1.0 - tight / 0.2, 0.0, 1.0) * delta)
		# What hangs loose comes in at once.
		room.loop_len = maxf(least, minf(room.loop_len, move_toward(room.loop_len, 2.0 * fist.distance_to(at) * 1.02 + 0.2, 22.0 * delta)))
		if body >= 0 and flat.length() < 1.5:
			# Caught: it stops in front of him.
			var v: Vector3 = room.sim.body_velocity(body)
			room.sim.kick_body(body, -v * (1.0 - exp(-delta * 14.0)))
	room.arm.hauling = pulling
	if tight > 0.12:
		room.loop_len += minf(tight - 0.12, 0.4)
	# A test without the mouse lets go by letting go. With it, a magnet holds on until he clicks.
	var done := not pulling and not _inp.has("wait")
	if done or l_hit or tight > 1.5:
		_swing_next = l_hit
		room.snd.once("let_go", -8.0)
		_let_fall(Vector3.UP * 1.5)

func _back(r_hit: bool, l_hit: bool, delta: float) -> void:
	# In it comes, faster the more there is, with a moment to drop first.
	var quick: float = smoothstep(0.0, 0.12, _t) * (20.0 + room.loop_len * 3.5)
	room.loop_len = move_toward(room.loop_len, GUN, quick * delta)
	_kick = 0.0
	# It untwists as it is wound in: at more than two turns a metre it would crumple up.
	_twist(minf(move_toward(_turns, 0.0, delta * 14.0), room.loop_len))
	if l_hit and not _inp.get("r", false):
		_swing_next = true
	if _swing_next and room.loop_len <= club + 0.3:
		_swing_next = false
		_unload()
		_go("club")
		combo.stop()
		_then = "l1"
		_then_for = 0.5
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
	_twist(0.0)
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
				if _turns > 0.0 and mode == "shoot":
					var w := TAU * _turns * s / maxf(0.1, room.loop_len * 0.5)
					var side := (h.affine_inverse() * q).x
					q = h * Vector3(side * cos(w), side * sin(w), s / Arm.K)
				room.sim.tie(c, k, room.me, now[k].lerp(q, u) - at if u < 1.0 else q - at)
			elif k != 0 and k != LN - 1 and not (mode in ["fly", "stuck"] and k in _fold()):
				room.sim.free_point(c, k)
	# Past the clamp the two strands stay side by side, like a cable folded on itself.
	_ask("set_pair", [c, 2, 36, 2.0 * Arm.FOLD * Arm.K, 1.0 if u > 0.0 else 0.0])
	room.sim.set_thick(c, 1.0 if combo.busy() or mode != "club" else 5.0)
	room.sim.set_air(c, Vector3.ZERO)
	match mode:
		"club":
			# Firm while it is swung, and it hangs by its own weight once the blow is spent.
			var spent: bool = not combo.busy() or combo.t > float(combo.MOVES[combo.move].cancel) + 0.1
			_firm = lerpf(_firm, room.tune.club_stiff * 0.1 if spent else room.tune.club_stiff, 1.0 - exp(-_dt * (6.0 if spent else 30.0)))
			_ask("set_stiff", [c, _firm * (5.0 if combo.busy() and combo.MOVES[combo.move].kind == "thrust" else 1.0)])
			_ask("set_fast", [c, 24.0 if combo.busy() else 0.0])
		"shoot", "fly":
			_ask("set_stiff", [c, -1.0])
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
	var near := 4.0
	for c in room.crates:
		if c.has("small") or c.get("dead", 0.0) > 0.0:
			continue
		var p: Vector3 = room.sim.body_pos(c.body)
		var d := Vector2(p.x, p.z) - (room.pos() as Vector2)
		if d.length() < near and absf(room.aim_dir.angle_to(d)) < 0.9:
			near = d.length()
			best = Vector2(p.x, p.z)
	return best

# How he moves while he fights: the swing carries him forward.
func walk(wish: Vector2, delta: float) -> Vector2:
	if _dash_t > 0.0:
		return _dash * 14.0 * smoothstep(0.0, 0.07, _dash_t)
	if mode == "club" and combo.busy():
		var m: Dictionary = combo.MOVES[combo.move]
		var ahead: Vector2 = room.aim_dir
		var go: Vector2 = ahead * float(_ev.travel) / maxf(delta, 0.001)
		if m.has("slip") and combo.t < 0.3:
			go += Vector2(-ahead.y, ahead.x) * float(m.slip) / 0.3
		# And the last step to whatever is in front of him.
		var to := _prey()
		if to != Vector2.INF and m.has("hit") and combo.t > 0.04 and combo.t < float(m.hit[1]) and not _long and combo.move != "step_b":
			var far: float = (to - room.pos() as Vector2).length() - (1.05 if combo.move == "l2" else 1.35) - (club - CLUB) * 0.35
			go = (to - room.pos() as Vector2).normalized() * clampf(far * 16.0, 0.0 if m.kind != "thrust" else -3.0, 13.0)
		# A blow never carries him over the edge.
		var here: Vector2 = room.pos()
		if room.PIT.grow(0.15).has_point(here + go * 0.2) and not room.PIT.has_point(here):
			go.x = 0.0
		return wish * 0.45 + go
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
	if shown and mode in ["shoot", "back"]:
		var mid := (line[35] + line[36]) * 0.5
		var way := mid - (line[31] + line[40]) * 0.5
		if way.length() > 0.02:
			_way = way.normalized() if mode == "shoot" else _way.slerp(way.normalized(), 1.0 - exp(-delta * 18.0))
		_pos = mid - _way * 0.02
		_tip_at = _spun()
	show_.step(mode, what, _coil, shown, _tip_at, _fit, hits, delta)

# Kilos behind the blow: the last of a string and the heavy ones have all of him in them.
func _blow() -> float:
	var m: Dictionary = combo.MOVES[combo.move]
	return 9.0 if _long else 8.0 if m.has("ender") or combo.move in ["heavy", "phantom"] else 4.0 if m.kind in ["thrust", "spin", "ram"] else 0.5 if m.kind == "launch" else 1.0

# What the club meets, and how hard: the speed is the cable's own.
func _strike(line: PackedVector3Array, delta: float) -> void:
	if _before.size() != line.size():
		return
	swing_speed = lerpf(swing_speed, ((line[35] - _before[35]) / delta).length(), 0.5)
	if not combo.busy():
		return
	var m: Dictionary = combo.MOVES[combo.move]
	if not m.has("hit") or combo.t < minf(0.2, float(m.hit[0])) or combo.waiting and combo.t <= float(m.get("hold", 0.0)):
		return
	for i in room.crates.size():
		if _struck.has(i):
			continue
		var c: Dictionary = room.crates[i]
		var p: Vector3 = room.sim.body_pos(c.body)
		var r: float = c.get("wide", 0.42) + (0.36 if m.kind == "launch" else 0.2)
		# Up against him it is inside the swing, and the near end of the club has it.
		var tight := Vector2(p.x, p.z).distance_to(room.pos()) < 0.95
		r += 0.2 * float(tight)
		for k in range(1 if tight else 5, LN - (1 if tight else 5)):
			var q := line[k]
			if q.y > c.get("tall", 0.6) + 0.28 + c.y or q.y < c.y - 0.1:
				continue
			var near := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(_before[k].x, _before[k].z), Vector2(q.x, q.z))
			if near.distance_to(Vector2(p.x, p.z)) > r:
				continue
			var v := (q - _before[k]) / delta
			if v.length() < (4.0 if m.kind != "thrust" else 2.0):
				continue
			_hit(i, c, m, v, Vector3(near.x, q.y, near.y), Vector3(p.x - room.pos().x, 0, p.z - room.pos().y).normalized())
			break

func _hit(i: int, c: Dictionary, m: Dictionary, v: Vector3, at: Vector3, into: Vector3) -> void:
	# About three kilos of cable lands there, more behind a long one.
	var way := (Vector3(v.x, 0, v.z).normalized() * 0.55 + into).normalized()
	if m.kind in ["thrust", "ram"]:
		way = into
	if m.has("pull"):
		way = -into
	var big: bool = _long or _big or _blow() >= 8.0
	var first := _struck.is_empty()
	_struck[i] = true
	# One swing can hit several: he keeps to the one nearest the pointer.
	if not c.has("small") and (_foe < 0 or not _struck.has(_foe) or _off(i) < _off(_foe)):
		_foe = i
	hits += 1
	var hard := clampf(v.length() / 16.0, 0.6, 1.3)
	_shove(c, way, maxf(v.length(), 12.0) * (5.0 if m.has("pull") else _blow()), at)
	if c.has("small"):
		# Batted away.
		_shove(c, way, 8.0 * float(c.kilos), at)
		room.things.pop(c, 2.4)
	elif m.has("pop"):
		room.things.pop(c, float(m.pop) * (0.85 if c.kilos < 50.0 else 0.35))
		_juggle = 1.0 if combo.move == "upper" and c.kilos < 50.0 else 0.0
	if m.has("sweeps") or big:
		room.things.trip(i, Vector2(way.x, way.z).normalized() * (-1.0 if m.has("sweeps") else 1.0))
	if c.has("tip_v"):
		c.tip_v += Vector2(way.x, way.z) * v.length() * 0.14
	# Everything stops dead for a moment, and the picture jumps the way the blow went.
	if first or big:
		room.stop(0.11 if big else 0.055)
	room.jolt(Vector2(way.x, way.z), 0.5 if big else 0.26)
	bang.hit(at, way, big)
	room.things.struck(i, Vector2(way.x, way.z), signf(Vector2(v.x, v.z).cross(Vector2(way.x, way.z))), big)
	room.snd.hit(big)
	if not c.has("small"):
		room.landed()
	room.things.hurt(i, float(m.dmg) * room.chained() * hard * (1.6 if _long else 1.0 + _charge if _big else 1.0) * (1.0 + 0.5 * combo.charge), way, at)
