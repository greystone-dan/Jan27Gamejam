extends RefCounted
# Whole-body club combos as keyframes. Pure logic: it draws nothing and moves nothing.
#
#   var combo = Combo.new()
#   var ev = combo.step(delta, light_tapped, heavy_tapped, heavy_down, jump, dash)
#   robot.drive(delta, vel, aim, {"rig": combo.rig(), "rig_w": combo.weight, "face": yaw})
#   ev.travel  metres to move forward this frame     combo.lift()  metres off the floor
#   ev.hit     the blow can land this frame          ev.kind  cut, launch, slam, spin, ram, thrust
#   ev.slam    the club has just met the floor       ev.again  the same move may hit again
#
# Every value is right, up, forward from the way the robot faces, in model units:
#   hip (Vector3; y is hip height)   hip_turn, chest_turn (+ is to its right)   lean   roll   nod
#   footR, footL (x is out from the middle, y lifts off the floor, z ahead)
#   hand (grip, measured from the right shoulder)   elbow (which way it bends)
#   club (Vector2: turn, height angle)   gun (Vector2: same)   gunarm (Vector2: swing, out)
#   spin (whole body)   adv (ground covered)   lift (height off the floor)
const GUARD := {
	"hip": Vector3(0.0, 0.69, 0.0), "hip_turn": 0.15, "chest_turn": 0.2, "lean": 0.08, "roll": 0.0, "nod": 0.0,
	"footR": Vector3(0.23, 0.0, -0.02), "footL": Vector3(0.22, 0.0, 0.24),
	"hand": Vector3(0.18, -0.52, 0.38), "elbow": Vector3(0.9, -0.5, -0.7), "club": Vector2(0.45, 0.35),
	"gun": Vector2(-0.05, 0.0), "gunarm": Vector2(-0.15, 0.08), "spin": 0.0, "adv": 0.0, "lift": 0.0}

# key: [seconds, easing into it, what changes]. "in" speeds up (blows), "out" settles, "io" both.
# next: what a light or heavy press leads to once past `cancel`.
static var MOVES := {
	"l1": {"name": "Forehand", "kind": "cut", "dmg": 22.0, "shove": 6.0, "hit": [0.15, 0.31], "cancel": 0.34, "end": 0.66,
		"next": {"l": "l2", "h": "ram"}, "keys": [
		[0.13, "out", {"hip": Vector3(0.08, 0.64, -0.08), "hip_turn": 0.55, "chest_turn": 0.9, "lean": 0.02, "footR": Vector3(0.3, 0.0, -0.18), "footL": Vector3(0.2, 0.08, 0.34),
			"hand": Vector3(0.38, -0.12, -0.32), "elbow": Vector3(1.0, -0.2, -0.4), "club": Vector2(2.35, 0.25), "gunarm": Vector2(-1.15, 0.15), "gun": Vector2(-0.35, 0.1)}],
		[0.21, "in", {"hip": Vector3(0.0, 0.6, 0.26), "hip_turn": -0.1, "chest_turn": 0.0, "lean": 0.24, "footL": Vector3(0.24, 0.0, 0.62), "adv": 0.28,
			"hand": Vector3(0.1, -0.24, 0.66), "club": Vector2(0.15, -0.06), "gunarm": Vector2(-0.3, 0.3)}],
		[0.31, "out", {"hip": Vector3(-0.06, 0.6, 0.38), "hip_turn": -0.55, "chest_turn": -0.85, "roll": -0.08, "footR": Vector3(0.28, 0.0, 0.02), "adv": 0.36,
			"hand": Vector3(-0.44, -0.3, 0.3), "elbow": Vector3(0.4, -0.8, 0.3), "club": Vector2(-2.1, -0.08), "gunarm": Vector2(0.75, 0.55), "gun": Vector2(-0.9, -0.2)}],
		[0.46, "out", {"chest_turn": -0.95, "club": Vector2(-2.45, -0.15)}]]},

	"l2": {"name": "Backhand", "kind": "cut", "dmg": 24.0, "shove": 7.0, "hit": [0.14, 0.31], "cancel": 0.34, "end": 0.68,
		"next": {"l": "l3", "h": "whirl"}, "keys": [
		[0.12, "out", {"hip": Vector3(-0.08, 0.62, 0.02), "hip_turn": -0.65, "chest_turn": -0.95, "lean": 0.12, "roll": 0.0, "footR": Vector3(0.22, 0.1, 0.3),
			"hand": Vector3(-0.48, -0.12, 0.12), "elbow": Vector3(0.2, -1.0, 0.4), "club": Vector2(-2.5, 0.22), "gunarm": Vector2(0.4, 0.5), "gun": Vector2(-0.6, 0.0)}],
		[0.21, "in", {"hip": Vector3(0.0, 0.59, 0.32), "hip_turn": 0.0, "chest_turn": -0.05, "lean": 0.26, "footR": Vector3(0.28, 0.0, 0.72), "adv": 0.34,
			"hand": Vector3(0.14, -0.2, 0.68), "elbow": Vector3(0.6, -0.8, -0.3), "club": Vector2(-0.1, 0.0), "gunarm": Vector2(-0.4, 0.4)}],
		[0.32, "out", {"hip": Vector3(0.08, 0.61, 0.46), "hip_turn": 0.55, "chest_turn": 0.9, "roll": 0.08, "footL": Vector3(0.26, 0.0, 0.16), "adv": 0.44,
			"hand": Vector3(0.6, -0.16, 0.06), "elbow": Vector3(0.9, -0.5, -0.7), "club": Vector2(2.15, 0.12), "gunarm": Vector2(-1.2, 0.35), "gun": Vector2(-0.15, 0.25)}],
		[0.48, "out", {"chest_turn": 1.0, "club": Vector2(2.5, 0.2)}]]},

	"l3": {"name": "Rising uppercut", "kind": "launch", "dmg": 30.0, "shove": 4.0, "hit": [0.2, 0.36], "cancel": 0.44, "end": 0.92,
		"next": {"l": "l4", "h": "l4"}, "keys": [
		[0.18, "io", {"hip": Vector3(0.04, 0.4, 0.04), "hip_turn": 0.5, "chest_turn": 0.8, "lean": 0.5, "roll": 0.18, "footR": Vector3(0.32, 0.0, -0.18), "footL": Vector3(0.28, 0.0, 0.5),
			"hand": Vector3(0.34, -0.62, -0.22), "elbow": Vector3(1.0, 0.0, -0.5), "club": Vector2(2.55, -0.55), "gunarm": Vector2(-1.3, 0.2), "gun": Vector2(-0.2, -0.2)}],
		[0.27, "in", {"hip": Vector3(0.0, 0.66, 0.28), "hip_turn": 0.0, "chest_turn": 0.1, "lean": 0.16, "roll": 0.0, "adv": 0.24,
			"hand": Vector3(0.16, -0.22, 0.62), "elbow": Vector3(0.8, -0.6, -0.4), "club": Vector2(0.45, -0.05), "gunarm": Vector2(0.1, 0.4)}],
		[0.38, "out", {"hip": Vector3(0.0, 0.8, 0.4), "hip_turn": -0.35, "chest_turn": -0.45, "lean": -0.32, "footR": Vector3(0.24, 0.16, 0.28), "footL": Vector3(0.22, 0.06, 0.56), "adv": 0.38, "lift": 0.34, "nod": -0.35,
			"hand": Vector3(0.02, 0.5, 0.3), "elbow": Vector3(1.0, 0.0, 0.2), "club": Vector2(-0.15, 1.85), "gunarm": Vector2(0.9, 0.5), "gun": Vector2(-0.7, -0.5)}],
		[0.62, "io", {"hip": Vector3(0.0, 0.56, 0.44), "lean": 0.05, "footR": Vector3(0.3, 0.0, 0.18), "footL": Vector3(0.26, 0.0, 0.62), "lift": 0.0, "nod": 0.0, "club": Vector2(-0.3, 2.1)}]]},

	"l4": {"name": "Leaping smash", "kind": "slam", "dmg": 55.0, "shove": 9.0, "hit": [0.4, 0.52], "slam": 0.48, "cancel": 0.72, "end": 1.15,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.16, "io", {"hip": Vector3(0.0, 0.46, -0.04), "hip_turn": 0.1, "chest_turn": 0.25, "lean": 0.45, "footR": Vector3(0.3, 0.0, -0.1), "footL": Vector3(0.28, 0.0, 0.3),
			"hand": Vector3(0.2, -0.3, -0.2), "elbow": Vector3(1.0, 0.0, -0.3), "club": Vector2(0.4, 2.6), "gunarm": Vector2(0.4, 0.3)}],
		[0.34, "out", {"hip": Vector3(0.0, 0.76, 0.46), "hip_turn": 0.0, "chest_turn": 0.1, "lean": -0.42, "footR": Vector3(0.26, 0.34, 0.16), "footL": Vector3(0.24, 0.22, 0.7), "adv": 0.5, "lift": 0.8, "nod": 0.25,
			"hand": Vector3(-0.04, 0.5, -0.12), "elbow": Vector3(1.0, 0.2, 0.2), "club": Vector2(0.0, 2.75), "gunarm": Vector2(-2.5, 0.35), "gun": Vector2(-0.3, 0.8)}],
		[0.47, "in", {"hip": Vector3(0.0, 0.4, 1.0), "lean": 0.68, "footR": Vector3(0.36, 0.0, 0.6), "footL": Vector3(0.3, 0.0, 1.38), "adv": 0.98, "lift": 0.0, "nod": -0.3,
			"hand": Vector3(0.06, -0.44, 0.58), "elbow": Vector3(0.8, -0.4, -0.5), "club": Vector2(0.0, -0.52), "gunarm": Vector2(0.9, 0.7), "gun": Vector2(-0.8, -0.5)}],
		[0.72, "out", {"hip": Vector3(0.0, 0.43, 1.02), "lean": 0.62}]]},

	"heavy": {"name": "Wrecking blow (hold)", "kind": "slam", "dmg": 60.0, "shove": 13.0, "hit": [0.4, 0.56], "slam": 0.53, "hold": 0.34, "cancel": 0.78, "end": 1.2,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.34, "io", {"hip": Vector3(0.12, 0.52, -0.16), "hip_turn": 0.85, "chest_turn": 1.15, "lean": 0.1, "roll": -0.1, "footR": Vector3(0.34, 0.0, -0.36), "footL": Vector3(0.24, 0.0, 0.34),
			"hand": Vector3(0.36, 0.06, -0.36), "elbow": Vector3(1.0, -0.3, -0.2), "club": Vector2(2.85, 0.3), "gunarm": Vector2(-1.4, 0.1), "gun": Vector2(-0.1, 0.1)}],
		[0.45, "io", {"hip": Vector3(0.0, 0.78, 0.16), "hip_turn": 0.15, "chest_turn": 0.25, "lean": -0.28, "roll": 0.0, "footL": Vector3(0.24, 0.16, 0.7), "adv": 0.2,
			"hand": Vector3(0.1, 0.52, 0.04), "elbow": Vector3(1.0, 0.1, 0.0), "club": Vector2(0.3, 1.9), "gunarm": Vector2(-0.8, 0.5)}],
		[0.53, "in", {"hip": Vector3(-0.04, 0.42, 0.66), "hip_turn": -0.35, "chest_turn": -0.4, "lean": 0.66, "footL": Vector3(0.3, 0.0, 1.08), "footR": Vector3(0.36, 0.0, 0.08), "adv": 0.6,
			"hand": Vector3(-0.06, -0.42, 0.6), "elbow": Vector3(0.8, -0.4, -0.5), "club": Vector2(-0.12, -0.5), "gunarm": Vector2(1.0, 0.6), "gun": Vector2(-0.9, -0.4)}],
		[0.8, "out", {"hip": Vector3(-0.04, 0.45, 0.68), "lean": 0.58}]]},

	"ram": {"name": "Shoulder ram", "kind": "ram", "dmg": 20.0, "shove": 11.0, "hit": [0.14, 0.42], "cancel": 0.44, "end": 0.78,
		"next": {"l": "l3", "h": "heavy"}, "keys": [
		[0.12, "out", {"hip": Vector3(0.0, 0.5, -0.05), "hip_turn": 0.75, "chest_turn": 0.6, "lean": 0.5, "roll": 0.2, "footR": Vector3(0.28, 0.0, -0.28), "footL": Vector3(0.22, 0.14, 0.4),
			"hand": Vector3(0.36, -0.4, -0.34), "elbow": Vector3(1.0, 0.0, -0.3), "club": Vector2(2.7, -0.25), "gunarm": Vector2(-0.5, -0.35), "gun": Vector2(0.9, -0.4)}],
		[0.26, "in", {"hip": Vector3(0.0, 0.54, 0.72), "lean": 0.62, "footL": Vector3(0.24, 0.0, 1.04), "footR": Vector3(0.28, 0.12, 0.42), "adv": 0.72}],
		[0.42, "out", {"hip": Vector3(0.0, 0.52, 1.26), "lean": 0.52, "footR": Vector3(0.3, 0.0, 0.92), "footL": Vector3(0.24, 0.0, 1.5), "adv": 1.24}]]},

	"whirl": {"name": "Whirlwind (hold)", "kind": "spin", "dmg": 28.0, "shove": 9.0, "hit": [0.17, 0.6], "loop": [0.14, 0.52], "cancel": 0.68, "end": 1.1,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.14, "out", {"hip": Vector3(0.04, 0.52, 0.0), "hip_turn": 0.6, "chest_turn": 0.9, "lean": 0.18, "roll": 0.0, "footR": Vector3(0.32, 0.0, -0.1), "footL": Vector3(0.26, 0.0, 0.26),
			"hand": Vector3(0.62, -0.18, -0.12), "elbow": Vector3(0.3, -1.0, -0.3), "club": Vector2(2.1, 0.08), "gunarm": Vector2(-1.2, 0.2)}],
		[0.33, "lin", {"hip": Vector3(0.0, 0.62, 0.22), "hip_turn": -0.1, "chest_turn": 0.2, "footL": Vector3(0.3, 0.1, 0.34), "footR": Vector3(0.24, 0.0, 0.2), "spin": -PI, "adv": 0.2,
			"hand": Vector3(0.7, -0.1, 0.16), "club": Vector2(1.35, 0.06), "gunarm": Vector2(-0.2, 1.2), "gun": Vector2(-1.4, 0.0)}],
		[0.52, "lin", {"hip": Vector3(0.0, 0.52, 0.42), "footL": Vector3(0.26, 0.0, 0.66), "footR": Vector3(0.34, 0.1, 0.3), "spin": -TAU, "adv": 0.4, "club": Vector2(1.35, -0.04)}],
		[0.68, "out", {"hip": Vector3(-0.08, 0.5, 0.46), "hip_turn": -0.55, "chest_turn": -0.85, "lean": 0.28, "footR": Vector3(0.34, 0.0, 0.16), "spin": -TAU - 0.2,
			"hand": Vector3(-0.36, -0.3, 0.38), "elbow": Vector3(0.4, -0.8, 0.3), "club": Vector2(-1.9, -0.18), "gunarm": Vector2(0.7, 0.6)}]]},

	"lunge": {"name": "Lunge thrust", "kind": "thrust", "dmg": 34.0, "shove": 10.0, "hit": [0.16, 0.36], "cancel": 0.46, "end": 0.86,
		"next": {"l": "l2", "h": "whirl"}, "keys": [
		[0.14, "out", {"hip": Vector3(0.02, 0.48, 0.1), "hip_turn": 0.7, "chest_turn": 0.75, "lean": 0.34, "footR": Vector3(0.28, 0.0, -0.22), "footL": Vector3(0.2, 0.12, 0.6),
			"hand": Vector3(0.32, -0.22, -0.46), "elbow": Vector3(1.0, -0.2, -0.3), "club": Vector2(0.05, 0.06), "gunarm": Vector2(-1.4, 0.15), "gun": Vector2(-0.1, 0.0)}],
		[0.27, "in", {"hip": Vector3(0.0, 0.46, 1.34), "hip_turn": -0.45, "chest_turn": -0.55, "lean": 0.56, "footL": Vector3(0.24, 0.0, 1.85), "footR": Vector3(0.3, 0.06, 0.66), "adv": 1.35,
			"hand": Vector3(-0.06, -0.14, 0.82), "elbow": Vector3(0.8, -0.6, -0.2), "club": Vector2(0.0, -0.02), "gunarm": Vector2(1.1, 0.5), "gun": Vector2(-0.6, -0.3)}],
		[0.5, "out", {"hip": Vector3(0.0, 0.48, 1.42), "footR": Vector3(0.3, 0.0, 0.8), "adv": 1.42}]]},

	"jump": {"name": "Jump", "kind": "", "dmg": 0.0, "shove": 0.0, "cancel": 0.06, "end": 0.74,
		"next": {"l": "dive", "h": "dive"}, "keys": [
		[0.09, "out", {"hip": Vector3(0.0, 0.48, 0.0), "lean": 0.4, "gunarm": Vector2(0.5, 0.2), "club": Vector2(1.6, -0.3)}],
		[0.34, "out", {"hip": Vector3(0.0, 0.74, 0.2), "lean": 0.05, "footR": Vector3(0.26, 0.3, 0.05), "footL": Vector3(0.24, 0.2, 0.4), "lift": 0.95, "adv": 0.2,
			"hand": Vector3(0.4, -0.2, 0.2), "club": Vector2(1.0, 0.9), "gunarm": Vector2(-0.8, 0.5)}],
		[0.6, "in", {"hip": Vector3(0.0, 0.5, 0.4), "lean": 0.35, "footR": Vector3(0.28, 0.0, 0.34), "footL": Vector3(0.26, 0.0, 0.62), "lift": 0.0, "adv": 0.4}]]},

	"dive": {"name": "Dive slam", "kind": "slam", "dmg": 65.0, "shove": 12.0, "hit": [0.22, 0.36], "slam": 0.33, "cancel": 0.6, "end": 1.05,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.18, "out", {"hip": Vector3(0.0, 0.76, 0.2), "hip_turn": 0.3, "chest_turn": 0.5, "lean": -0.45, "footR": Vector3(0.24, 0.42, -0.14), "footL": Vector3(0.22, 0.3, 0.46), "lift": 1.25, "adv": 0.25, "nod": 0.3,
			"hand": Vector3(0.06, 0.52, -0.18), "elbow": Vector3(1.0, 0.2, 0.2), "club": Vector2(0.15, 3.0), "gunarm": Vector2(-2.4, 0.5), "gun": Vector2(-0.4, 0.7)}],
		[0.32, "in", {"hip": Vector3(0.0, 0.34, 1.0), "hip_turn": -0.15, "chest_turn": -0.2, "lean": 0.8, "footR": Vector3(0.42, 0.0, 0.52), "footL": Vector3(0.34, 0.0, 1.4), "lift": 0.0, "adv": 0.95, "nod": -0.4,
			"hand": Vector3(0.0, -0.44, 0.58), "elbow": Vector3(0.8, -0.4, -0.5), "club": Vector2(0.0, -0.55), "gunarm": Vector2(1.1, 0.9), "gun": Vector2(-1.0, -0.5)}],
		[0.62, "out", {"hip": Vector3(0.0, 0.38, 1.02), "lean": 0.72}]]},
}

var move := ""
var t := 0.0
var weight := 0.0
var charge := 0.0
var loops := 0
var _keys := []
var _now: Dictionary = GUARD.duplicate()
var _queued := ""
var _queued_for := 0.0
var _slammed := false

func busy() -> bool:
	return move != "" and t < float(MOVES[move].end)

func title() -> String:
	return "" if move == "" else String(MOVES[move].name)

# True once a new press would start something straight away.
func ready_for_more() -> bool:
	return not busy() or t >= float(MOVES[move].cancel)

# The pose for the robot: ground covered is taken back out, so it is all measured from the feet.
func rig() -> Dictionary:
	var out := _now.duplicate()
	var back := Vector3(0, 0, out.adv)
	out.hip -= back
	out.footR -= back
	out.footL -= back
	return out

func lift() -> float:
	return float(_now.lift) * 1.08 * weight

func stop() -> void:
	move = ""
	weight = 0.0
	_now = GUARD.duplicate()
	_queued = ""

func step(delta: float, light: bool, heavy: bool, heavy_down: bool, jump := false, dash := false) -> Dictionary:
	var ev := {"travel": 0.0, "hit": false, "kind": "", "slam": false, "again": false, "started": "", "dmg": 0.0, "shove": 0.0}
	if jump and (not busy() or (ready_for_more() and move != "jump")):
		_start("jump", ev)
	elif dash and (not busy() or ready_for_more()):
		_queued = "dash"
		_queued_for = 0.3
	if light or heavy:
		_queued = "h" if heavy else ("dash" if _queued == "dash" else "l")
		_queued_for = 0.4
	_queued_for -= delta
	if _queued_for <= 0.0:
		_queued = ""
	if _queued != "" and ready_for_more():
		var to := "l1" if _queued == "l" else "heavy"
		if _queued == "dash":
			to = "lunge"
		elif busy():
			to = MOVES[move].next[_queued]
		elif move == "jump" and weight > 0.5:
			to = "l1"
		_queued = ""
		_start(to, ev)
	if move == "":
		weight = move_toward(weight, 0.0, delta * 4.0)
		return ev

	var m: Dictionary = MOVES[move]
	var before: float = _now.adv
	var was := t
	t += delta
	# A held heavy stays wound up; a held whirlwind goes round again.
	if m.has("hold") and heavy_down and was <= float(m.hold) and t > float(m.hold) and charge < 1.0:
		t = m.hold
		charge = minf(1.0, charge + delta / 0.8)
	var spun := 0.0
	if m.has("loop") and heavy_down and was < float(m.loop[1]) and t >= float(m.loop[1]) and loops < 2:
		loops += 1
		t = float(m.loop[0]) + (t - float(m.loop[1]))
		ev.again = true
		before = _at(m.loop[0]).adv
		# The ground already covered stays covered.
		var gain: float = _at(m.loop[1]).adv - before
		for k in _keys:
			k[2].adv += gain
			k[2].hip.z += gain
			k[2].footR.z += gain
			k[2].footL.z += gain
		before += gain
	_now = _at(t)
	ev.travel = maxf(0.0, float(_now.adv) - before) * 1.08
	weight = move_toward(weight, 1.0 if t < float(m.end) else 0.0, delta * (14.0 if t < float(m.end) else 4.0))
	if m.kind != "":
		ev.kind = m.kind
		ev.dmg = float(m.dmg) * (1.0 + 0.8 * charge)
		ev.shove = float(m.shove) * (1.0 + 0.5 * charge)
		ev.hit = t >= float(m.hit[0]) and t <= float(m.hit[1])
	if m.has("slam") and not _slammed and t >= float(m.slam):
		_slammed = true
		ev.slam = true
	if t >= float(m.end) and weight <= 0.0:
		stop()
	return ev

func _start(to: String, ev: Dictionary) -> void:
	# Carry on from wherever the body is now.
	var from: Dictionary = rig() if weight > 0.3 else GUARD.duplicate()
	var lifted: float = from.lift
	from.adv = 0.0
	from.spin = wrapf(from.spin, -PI, PI)
	move = to
	t = 0.0
	charge = 0.0
	loops = 0
	_slammed = false
	_keys = [[0.0, "lin", from]]
	var last := from
	for k in MOVES[to].keys:
		var next := last.duplicate()
		next.merge(k[2], true)
		if to == "dive" and next.lift > 0.0:
			next.lift = maxf(next.lift, lifted)
		_keys.append([k[0], k[1], next])
		last = next
	# And back on guard, wherever that has left it.
	var home := GUARD.duplicate()
	var far := Vector3(0, 0, last.adv)
	home.adv = last.adv
	home.hip += far
	home.footR += far
	home.footL += far
	home.spin = roundf(float(last.spin) / TAU) * TAU
	_keys.append([float(MOVES[to].end), "io", home])
	_now = from.duplicate()
	ev.started = to

func _at(when: float) -> Dictionary:
	var i := 1
	while i < _keys.size() - 1 and _keys[i][0] < when:
		i += 1
	var a: Array = _keys[i - 1]
	var b: Array = _keys[i]
	var k := clampf((when - a[0]) / maxf(0.001, b[0] - a[0]), 0.0, 1.0)
	match b[1]:
		"in":
			k = k * k
		"out":
			k = 1.0 - pow(1.0 - k, 3.0)
		"io":
			k = k * k * (3.0 - 2.0 * k)
	var out := {}
	for name in b[2]:
		out[name] = lerp(a[2][name], b[2][name], k)
	return out
