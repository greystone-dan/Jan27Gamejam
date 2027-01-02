extends RefCounted
const More := preload("res://scripts/more_moves.gd")
# Whole-body club combos as keyframes. Pure logic: it draws nothing and moves nothing.
#
#   var combo = Combo.new()
#   var ev = combo.step(delta, light_tapped, heavy_tapped, heavy_down, jump, dash)
#   robot.drive(delta, vel, aim, {"rig": combo.rig(), "rig_w": combo.weight, "face": yaw})
#   ev.travel  metres to move forward this frame     combo.lift()  metres off the floor
#   ev.hit     the blow can land this frame          ev.kind  cut, jab (the gun arm), launch, slam, spin, ram, thrust
#   ev.slam    the club has just met the floor       ev.again  the same move may hit again
#
# Every value is right, up, forward from the way the robot faces, in model units:
#   hip (Vector3; y is hip height)   hip_turn, chest_turn (+ is to its right)   lean   roll   nod
#   footR, footL (x is out from the middle, y lifts off the floor, z ahead)
#   hand (grip, measured from the right shoulder)   elbow (which way it bends)
#   club (Vector2: turn, height angle)   gun (Vector2: same)   gunarm (Vector2: swing, out)
#   spin (whole body)   adv (ground covered)   lift (height off the floor)
#   bow (back rounded out)   rise (spine stretched, or squashed below 0)
#   shoulder_r, shoulder_l (how far each shoulder is moved from its socket)
#
# The keys are joined by one smooth curve per value, so the body only stops where it changes
# direction. The hips and feet run a little ahead and the club a little behind, so each blow
# travels up from the floor. Set hold_guard to keep the fighting stance for a while afterwards
# (only while standing still, or the legs will slide).
# How far ahead (+) or behind (-) each value is read, in seconds.
const LEAD := {"hip": 0.032, "hip_turn": 0.04, "footR": 0.028, "footL": 0.028, "adv": 0.028,
	"shoulder_r": 0.016, "shoulder_l": 0.016, "bow": -0.01, "rise": -0.01, "chest_turn": 0.014, "lean": 0.01, "roll": 0.01, "club": -0.022, "gunarm": -0.03, "gun": -0.03, "nod": -0.04}
const GUARD := {
	"hip": Vector3(0.0, 0.69, 0.0), "hip_turn": 0.15, "chest_turn": 0.2, "lean": 0.08, "roll": 0.0, "nod": 0.0,
	"footR": Vector3(0.23, 0.0, -0.02), "footL": Vector3(0.22, 0.0, 0.24),
	"hand": Vector3(0.18, -0.52, 0.38), "elbow": Vector3(0.9, -0.5, -0.7), "club": Vector2(0.45, 0.35),
	"gun": Vector2(-0.05, 0.0), "gunarm": Vector2(-0.15, 0.08), "spin": 0.0, "adv": 0.0, "lift": 0.0,
	"bow": 0.0, "rise": 0.0, "shoulder_r": Vector3.ZERO, "shoulder_l": Vector3.ZERO}

# How much further than written the body goes. 1.0 plays the keys as they are.
const BIG := 0.6
# How fast the end of the club may travel while winding up, in metres a second.
const QUICK := 24.0
# A foot that has to move along the floor steps: this much of the distance, in height.
const STEP := 0.3

# key: [seconds, easing into it, what changes]. "in" speeds up (blows), "out" settles, "io" both.
# next: what a light or heavy press leads to once past `cancel`.
static var MOVES := {
	# The hits you get by mashing: wind up, snap, follow through. Right, left, then a big finisher.
	"l1": {"name": "Slash from the right", "kind": "cut", "dmg": 16.0, "pause": "whirl", "shove": 7.0, "hit": [0.26, 0.38], "cancel": 0.5, "end": 0.98,
		"next": {"l": "l2", "h": "ram"}, "keys": [
		[0.18, "out", {"hip": Vector3(0.07, 0.65, -0.06), "hip_turn": 0.35, "chest_turn": 0.62, "lean": -0.04, "roll": 0.10, "footL": Vector3(0.24, 0.08, 0.34),
			"hand": Vector3(0.40, 0.28, 0.06), "elbow": Vector3(1.0, -0.1, -0.5), "club": Vector2(1.40, 1.30), "gunarm": Vector2(-0.35, 0.25), "gun": Vector2(-0.05, 0.05)}],
		[0.25, "io", {"hip": Vector3(0.08, 0.64, -0.08), "chest_turn": 0.72, "lean": -0.07, "hand": Vector3(0.43, 0.33, 0.0), "club": Vector2(1.58, 1.42)}],
		[0.30, "lin", {"hip": Vector3(0.0, 0.6, 0.14), "hip_turn": 0.0, "chest_turn": 0.0, "lean": 0.2, "roll": 0.0, "adv": 0.14, "footL": Vector3(0.24, 0.0, 0.48),
			"hand": Vector3(0.14, -0.14, 0.68), "elbow": Vector3(0.8, -0.6, -0.4), "club": Vector2(0.0, 0.25), "gunarm": Vector2(-0.1, 0.3), "gun": Vector2(-0.3, 0.0)}],
		[0.36, "lin", {"hip": Vector3(-0.06, 0.56, 0.17), "hip_turn": -0.40, "chest_turn": -0.70, "lean": 0.3, "roll": -0.10, "adv": 0.15,
			"hand": Vector3(-0.36, -0.46, 0.38), "elbow": Vector3(0.4, -0.9, 0.2), "club": Vector2(-1.40, -0.46), "gunarm": Vector2(0.25, 0.35), "gun": Vector2(-0.55, -0.1)}],
		[0.58, "out", {"hip": Vector3(-0.07, 0.57, 0.17), "chest_turn": -0.78, "lean": 0.27, "hand": Vector3(-0.43, -0.49, 0.26), "club": Vector2(-1.60, -0.50)}]]},

	"l2": {"name": "Slash from the left", "kind": "cut", "dmg": 16.0, "pause": "upper", "shove": 7.0, "hit": [0.26, 0.38], "cancel": 0.5, "end": 0.98,
		"next": {"l": "a3", "h": "whirl"}, "keys": [
		[0.18, "out", {"hip": Vector3(-0.07, 0.65, -0.06), "hip_turn": -0.35, "chest_turn": -0.62, "lean": -0.04, "roll": -0.10, "footR": Vector3(0.28, 0.08, 0.34),
			"hand": Vector3(-0.42, 0.28, 0.24), "elbow": Vector3(0.2, -1.0, 0.3), "club": Vector2(-1.40, 1.30), "gunarm": Vector2(-0.35, 0.25), "gun": Vector2(-0.05, 0.05)}],
		[0.25, "io", {"hip": Vector3(-0.08, 0.64, -0.08), "chest_turn": -0.72, "lean": -0.07, "hand": Vector3(-0.45, 0.33, 0.18), "club": Vector2(-1.58, 1.42)}],
		[0.30, "lin", {"hip": Vector3(0.0, 0.6, 0.14), "hip_turn": 0.0, "chest_turn": 0.0, "lean": 0.2, "roll": 0.0, "adv": 0.14, "footR": Vector3(0.28, 0.0, 0.48),
			"hand": Vector3(0.08, -0.12, 0.70), "elbow": Vector3(0.6, -0.8, -0.3), "club": Vector2(0.0, 0.25), "gunarm": Vector2(-0.1, 0.3), "gun": Vector2(-0.3, 0.0)}],
		[0.36, "lin", {"hip": Vector3(0.06, 0.56, 0.17), "hip_turn": 0.40, "chest_turn": 0.70, "lean": 0.3, "roll": 0.10, "adv": 0.15,
			"hand": Vector3(0.56, -0.44, 0.24), "elbow": Vector3(0.9, -0.5, -0.7), "club": Vector2(1.40, -0.46), "gunarm": Vector2(0.25, 0.35), "gun": Vector2(-0.55, -0.1)}],
		[0.58, "out", {"hip": Vector3(0.07, 0.57, 0.17), "chest_turn": 0.78, "lean": 0.27, "hand": Vector3(0.62, -0.48, 0.12), "club": Vector2(1.60, -0.50)}]]},

	# The fifth hit ends the string: reared right back, then everything comes down through them.
	"a5": {"name": "Felling cut", "kind": "cut", "dmg": 42.0, "ender": true, "shove": 12.0, "hit": [0.42, 0.56], "cancel": 0.86, "end": 1.34,
		"next": {"l": "m1", "h": "upper"}, "keys": [
		[0.28, "out", {"hip": Vector3(0.08, 0.70, -0.10), "hip_turn": 0.45, "chest_turn": 0.75, "lean": -0.2, "roll": 0.1, "footR": Vector3(0.28, 0.0, -0.14), "footL": Vector3(0.24, 0.12, 0.34),
			"hand": Vector3(0.30, 0.46, -0.04), "elbow": Vector3(1.0, 0.1, -0.2), "club": Vector2(0.9, 2.1), "gunarm": Vector2(-0.9, 0.35), "gun": Vector2(-0.1, 0.1)}],
		[0.40, "io", {"hip": Vector3(0.09, 0.73, -0.13), "lean": -0.27, "hand": Vector3(0.31, 0.50, -0.11), "club": Vector2(1.05, 2.38)}],
		[0.47, "lin", {"hip": Vector3(0.0, 0.54, 0.3), "hip_turn": 0.0, "chest_turn": 0.0, "lean": 0.32, "roll": 0.0, "adv": 0.3, "footL": Vector3(0.26, 0.0, 0.74),
			"hand": Vector3(0.08, -0.08, 0.70), "elbow": Vector3(0.8, -0.6, -0.4), "club": Vector2(-0.05, 0.35), "gunarm": Vector2(0.2, 0.4), "gun": Vector2(-0.4, 0.0)}],
		[0.54, "lin", {"hip": Vector3(-0.08, 0.44, 0.36), "hip_turn": -0.45, "chest_turn": -0.75, "lean": 0.55, "roll": -0.12, "adv": 0.32,
			"hand": Vector3(-0.34, -0.50, 0.40), "elbow": Vector3(0.4, -0.9, 0.2), "club": Vector2(-1.3, -0.55), "gunarm": Vector2(0.6, 0.5), "gun": Vector2(-0.9, -0.2)}],
		[0.86, "out", {"hip": Vector3(-0.09, 0.45, 0.37), "lean": 0.5, "hand": Vector3(-0.40, -0.52, 0.30), "club": Vector2(-1.5, -0.58)}]]},

	# Drag sideways: wound right round one side, then swept through a wide arc at chest height.
	"sweep_r": {"name": "Sweep to the right", "kind": "spin", "dmg": 48.0, "shove": 12.0, "hit": [0.34, 0.54], "hold": 0.28, "cancel": 0.78, "end": 1.22,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.28, "out", {"hip": Vector3(-0.08, 0.56, -0.08), "hip_turn": -0.60, "chest_turn": -1.10, "lean": 0.1, "roll": -0.10, "footR": Vector3(0.32, 0.0, -0.2), "footL": Vector3(0.26, 0.0, 0.34),
			"hand": Vector3(-0.46, -0.02, 0.22), "elbow": Vector3(0.5, -0.9, 0.0), "club": Vector2(-2.30, 0.25), "gunarm": Vector2(-0.5, 0.4), "gun": Vector2(-0.1, 0.0)}],
		[0.42, "lin", {"hip": Vector3(0.0, 0.52, 0.18), "hip_turn": 0.0, "chest_turn": 0.0, "lean": 0.24, "roll": 0.0, "adv": 0.2, "footL": Vector3(0.28, 0.0, 0.54),
			"hand": Vector3(0.10, -0.12, 0.70), "elbow": Vector3(0.7, -0.7, -0.3), "club": Vector2(0.0, 0.02), "gunarm": Vector2(0.0, 0.6)}],
		[0.54, "lin", {"hip": Vector3(0.08, 0.54, 0.22), "hip_turn": 0.55, "chest_turn": 1.00, "lean": 0.22, "roll": 0.10, "adv": 0.24,
			"hand": Vector3(0.66, -0.16, -0.10), "elbow": Vector3(0.8, -0.6, -0.5), "club": Vector2(2.10, 0.05), "gunarm": Vector2(0.4, 0.7), "gun": Vector2(-0.6, 0.0)}],
		[0.8, "out", {"chest_turn": 1.15, "lean": 0.18, "club": Vector2(2.50, -0.15)}]]},

	# Drag sideways: wound right round one side, then swept through a wide arc at chest height.
	"sweep_l": {"name": "Sweep to the left", "kind": "spin", "dmg": 48.0, "shove": 12.0, "hit": [0.34, 0.54], "hold": 0.28, "cancel": 0.78, "end": 1.22,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.28, "out", {"hip": Vector3(0.08, 0.56, -0.08), "hip_turn": 0.60, "chest_turn": 1.10, "lean": 0.1, "roll": 0.10, "footL": Vector3(0.32, 0.0, -0.2), "footR": Vector3(0.26, 0.0, 0.34),
			"hand": Vector3(0.50, -0.02, -0.14), "elbow": Vector3(0.5, -0.9, 0.0), "club": Vector2(2.30, 0.25), "gunarm": Vector2(-0.5, 0.4), "gun": Vector2(-0.1, 0.0)}],
		[0.42, "lin", {"hip": Vector3(0.0, 0.52, 0.18), "hip_turn": 0.0, "chest_turn": 0.0, "lean": 0.24, "roll": 0.0, "adv": 0.2, "footR": Vector3(0.28, 0.0, 0.54),
			"hand": Vector3(0.10, -0.12, 0.70), "elbow": Vector3(0.7, -0.7, -0.3), "club": Vector2(0.0, 0.02), "gunarm": Vector2(0.0, 0.6)}],
		[0.54, "lin", {"hip": Vector3(-0.08, 0.54, 0.22), "hip_turn": -0.55, "chest_turn": -1.00, "lean": 0.22, "roll": -0.10, "adv": 0.24,
			"hand": Vector3(-0.48, -0.20, 0.20), "elbow": Vector3(0.8, -0.6, -0.5), "club": Vector2(-2.10, 0.05), "gunarm": Vector2(0.4, 0.7), "gun": Vector2(-0.6, 0.0)}],
		[0.8, "out", {"chest_turn": -1.15, "lean": 0.18, "club": Vector2(-2.50, -0.15)}]]},

	# Held up across the body. It stays there as long as you hold block.
	"block": {"name": "Block", "kind": "", "dmg": 0.0, "shove": 0.0, "hold": 0.12, "cancel": 0.06, "end": 0.34,
		"next": {"l": "ram", "h": "heavy"}, "keys": [
		[0.1, "out", {"hip": Vector3(0.0, 0.58, -0.05), "hip_turn": 0.25, "chest_turn": 0.1, "lean": 0.16, "footR": Vector3(0.3, 0.0, -0.18), "footL": Vector3(0.26, 0.0, 0.3),
			"hand": Vector3(0.22, -0.12, 0.46), "elbow": Vector3(1.0, -0.5, -0.2), "club": Vector2(-1.45, 0.45), "nod": -0.1, "gunarm": Vector2(-0.9, 0.2), "gun": Vector2(0.5, 0.1)}],
		[0.16, "io", {"hip": Vector3(0.0, 0.57, -0.05)}]]},

	"parry": {"name": "Parry", "kind": "", "dmg": 0.0, "shove": 0.0, "cancel": 0.12, "end": 0.5,
		"next": {"l": "ram", "h": "upper"}, "keys": [
		[0.07, "out", {"hip": Vector3(0.0, 0.66, 0.08), "chest_turn": -0.35, "lean": 0.0, "hand": Vector3(0.3, 0.1, 0.62), "club": Vector2(0.4, 1.2), "gunarm": Vector2(-0.3, 0.7)}],
		[0.24, "io", {"chest_turn": -0.45, "hand": Vector3(0.42, 0.14, 0.5), "club": Vector2(0.9, 1.1)}]]},

	"dodge_f": {"name": "Dodge", "kind": "", "dmg": 0.0, "shove": 0.0, "cancel": 0.14, "end": 0.36,
		"next": {"l": "lunge", "h": "heavy"}, "keys": [
		[0.08, "out", {"hip": Vector3(0.0, 0.44, 0.16), "lean": 0.5, "roll": 0.0, "footR": Vector3(0.34, 0.06, 0.06), "footL": Vector3(0.34, 0.0, 0.36), "nod": -0.15, "club": Vector2(1.2, -0.2), "gunarm": Vector2(-0.5, 0.5)}],
		[0.22, "io", {"hip": Vector3(0.0, 0.5, 0.096)}]]},

	"dodge_b": {"name": "Dodge", "kind": "", "dmg": 0.0, "shove": 0.0, "cancel": 0.14, "end": 0.36,
		"next": {"l": "lunge", "h": "heavy"}, "keys": [
		[0.08, "out", {"hip": Vector3(0.0, 0.44, -0.18), "lean": -0.28, "roll": 0.0, "footR": Vector3(0.34, 0.06, -0.28), "footL": Vector3(0.34, 0.0, 0.020000000000000018), "nod": -0.15, "club": Vector2(1.2, -0.2), "gunarm": Vector2(-0.5, 0.5)}],
		[0.22, "io", {"hip": Vector3(0.0, 0.5, -0.108)}]]},

	"dodge_r": {"name": "Dodge", "kind": "", "dmg": 0.0, "shove": 0.0, "cancel": 0.14, "end": 0.36,
		"next": {"l": "lunge", "h": "heavy"}, "keys": [
		[0.08, "out", {"hip": Vector3(0.16, 0.44, 0.0), "lean": 0.18, "roll": 0.34, "footR": Vector3(0.34, 0.06, -0.1), "footL": Vector3(0.34, 0.0, 0.2), "nod": -0.15, "club": Vector2(1.2, -0.2), "gunarm": Vector2(-0.5, 0.5)}],
		[0.22, "io", {"hip": Vector3(0.096, 0.5, 0.0)}]]},

	"dodge_l": {"name": "Dodge", "kind": "", "dmg": 0.0, "shove": 0.0, "cancel": 0.14, "end": 0.36,
		"next": {"l": "lunge", "h": "heavy"}, "keys": [
		[0.08, "out", {"hip": Vector3(-0.16, 0.44, 0.0), "lean": 0.18, "roll": -0.34, "footR": Vector3(0.34, 0.06, -0.1), "footL": Vector3(0.34, 0.0, 0.2), "nod": -0.15, "club": Vector2(1.2, -0.2), "gunarm": Vector2(-0.5, 0.5)}],
		[0.22, "io", {"hip": Vector3(-0.096, 0.5, 0.0)}]]},

	"upper": {"name": "Rising uppercut", "kind": "launch", "dmg": 32.0, "shove": 2.0, "pop": 7.2, "hit": [0.22, 0.4], "hold": 0.18, "cancel": 0.46, "end": 0.98,
		"next": {"l": "l1", "h": "smash"}, "keys": [
		[0.16, "out", {"hip": Vector3(0.05, 0.42, 0.02), "hip_turn": 0.5, "chest_turn": 0.8, "lean": 0.48, "roll": 0.18, "footR": Vector3(0.32, 0.0, -0.18), "footL": Vector3(0.28, 0.03, 0.48),
			"hand": Vector3(0.36, -0.6, -0.2), "elbow": Vector3(1.0, 0.0, -0.5), "club": Vector2(2.5, -0.5), "gunarm": Vector2(-0.85, 0.3), "gun": Vector2(-0.2, -1.1)}],
		[0.2, "io", {"hip": Vector3(0.06, 0.39, 0.02), "lean": 0.53, "chest_turn": 0.9, "hand": Vector3(0.38, -0.62, -0.26), "club": Vector2(2.65, -0.55), "footL": Vector3(0.28, 0.0, 0.5)}],
		[0.28, "lin", {"hip": Vector3(0.0, 0.64, 0.28), "hip_turn": 0.0, "chest_turn": 0.12, "lean": 0.16, "roll": 0.0, "adv": 0.24,
			"hand": Vector3(0.18, -0.26, 0.64), "elbow": Vector3(0.8, -0.6, -0.4), "club": Vector2(0.6, -0.05), "gunarm": Vector2(0.5, 0.5), "gun": Vector2(-1.4, -0.9)}],
		[0.39, "lin", {"hip": Vector3(0.0, 0.8, 0.4), "hip_turn": -0.35, "chest_turn": -0.42, "lean": -0.3, "footR": Vector3(0.24, 0.16, 0.28), "footL": Vector3(0.22, 0.07, 0.56), "adv": 0.38, "lift": 0.34, "nod": -0.35,
			"hand": Vector3(0.04, 0.46, 0.34), "elbow": Vector3(1.0, 0.0, 0.2), "club": Vector2(-0.1, 1.6), "gunarm": Vector2(1.45, 0.5), "gun": Vector2(-2.7, -0.7)}],
		[0.52, "out", {"hip": Vector3(0.0, 0.74, 0.43), "chest_turn": -0.5, "lean": -0.36, "lift": 0.4,
			"hand": Vector3(0.02, 0.54, 0.16), "club": Vector2(-0.3, 2.15), "gunarm": Vector2(0.2, 1.45), "gun": Vector2(-1.6, -0.1)}],
		[0.68, "io", {"hip": Vector3(0.0, 0.55, 0.44), "lean": 0.08, "footR": Vector3(0.3, 0.0, 0.18), "footL": Vector3(0.26, 0.0, 0.62), "lift": 0.0, "nod": 0.0,
			"hand": Vector3(0.1, 0.4, 0.2), "club": Vector2(-0.15, 1.9)}]]},

	"smash": {"name": "Leaping smash", "kind": "slam", "dmg": 55.0, "shove": 9.0, "hit": [0.41, 0.53], "slam": 0.5, "cancel": 0.76, "end": 1.22,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.16, "io", {"hip": Vector3(0.0, 0.46, -0.04), "hip_turn": 0.1, "chest_turn": 0.25, "lean": 0.42, "footR": Vector3(0.3, 0.0, -0.1), "footL": Vector3(0.28, 0.0, 0.3),
			"hand": Vector3(0.24, -0.16, -0.2), "elbow": Vector3(1.0, 0.0, -0.3), "club": Vector2(0.4, 2.35), "gunarm": Vector2(1.15, 0.4), "gun": Vector2(-2.9, -0.5)}],
		[0.33, "lin", {"hip": Vector3(0.0, 0.76, 0.44), "hip_turn": 0.0, "chest_turn": 0.1, "lean": -0.36, "footR": Vector3(0.26, 0.34, 0.16), "footL": Vector3(0.24, 0.22, 0.68), "adv": 0.5, "lift": 0.76, "nod": 0.25,
			"hand": Vector3(-0.02, 0.5, -0.08), "elbow": Vector3(1.0, 0.2, 0.2), "club": Vector2(0.05, 2.65), "gunarm": Vector2(-2.9, 0.2), "gun": Vector2(-0.1, 1.15)}],
		[0.39, "io", {"hip": Vector3(0.0, 0.77, 0.56), "lean": -0.44, "lift": 0.84, "adv": 0.62, "hand": Vector3(-0.04, 0.5, -0.16), "club": Vector2(0.0, 2.85)}],
		[0.49, "in", {"hip": Vector3(0.0, 0.4, 1.0), "lean": 0.66, "footR": Vector3(0.36, 0.0, 0.6), "footL": Vector3(0.3, 0.0, 1.38), "adv": 0.98, "lift": 0.0, "nod": -0.3,
			"hand": Vector3(0.06, -0.44, 0.58), "elbow": Vector3(0.8, -0.4, -0.5), "club": Vector2(0.0, -0.52), "gunarm": Vector2(-0.95, 0.35), "gun": Vector2(-0.15, -1.15)}],
		[0.57, "out", {"hip": Vector3(0.0, 0.36, 1.03), "lean": 0.74, "nod": -0.4, "hand": Vector3(0.04, -0.5, 0.52), "gunarm": Vector2(-0.8, 0.35)}],
		[0.78, "io", {"hip": Vector3(0.0, 0.43, 1.02), "lean": 0.6, "nod": -0.2, "hand": Vector3(0.08, -0.46, 0.54), "gunarm": Vector2(-0.7, 0.4), "gun": Vector2(-0.2, -1.0)}]]},

	"heavy": {"name": "Wrecking blow", "kind": "slam", "dmg": 60.0, "shove": 13.0, "hit": [0.4, 0.56], "slam": 0.53, "hold": 0.34, "cancel": 0.78, "end": 1.2,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.34, "io", {"hip": Vector3(0.12, 0.52, -0.16), "hip_turn": 0.85, "chest_turn": 1.15, "lean": 0.1, "roll": -0.1, "footR": Vector3(0.34, 0.0, -0.36), "footL": Vector3(0.24, 0.0, 0.34),
			"hand": Vector3(0.36, 0.06, -0.36), "elbow": Vector3(1.0, -0.3, -0.2), "club": Vector2(2.85, 0.3), "gunarm": Vector2(-1.6, -0.05), "gun": Vector2(0.25, 0.0)}],
		[0.45, "io", {"hip": Vector3(0.0, 0.78, 0.16), "hip_turn": 0.15, "chest_turn": 0.25, "lean": -0.28, "roll": 0.0, "footL": Vector3(0.24, 0.16, 0.7), "adv": 0.2,
			"hand": Vector3(0.1, 0.52, 0.04), "elbow": Vector3(1.0, 0.1, 0.0), "club": Vector2(0.3, 1.9), "gunarm": Vector2(-2.7, 0.45), "gun": Vector2(-0.3, 1.1)}],
		[0.53, "in", {"hip": Vector3(-0.04, 0.42, 0.66), "hip_turn": -0.35, "chest_turn": -0.4, "lean": 0.66, "footL": Vector3(0.3, 0.0, 1.08), "footR": Vector3(0.36, 0.0, 0.08), "adv": 0.6,
			"hand": Vector3(-0.06, -0.42, 0.6), "elbow": Vector3(0.8, -0.4, -0.5), "club": Vector2(-0.12, -0.5), "gunarm": Vector2(1.2, 0.85), "gun": Vector2(-2.35, -0.3)}],
		[0.8, "out", {"hip": Vector3(-0.04, 0.45, 0.68), "lean": 0.58}]]},

	"ram": {"name": "Shoulder ram", "kind": "ram", "dmg": 20.0, "shove": 11.0, "hit": [0.14, 0.42], "cancel": 0.44, "end": 0.78,
		"next": {"l": "upper", "h": "heavy"}, "keys": [
		[0.12, "out", {"hip": Vector3(0.0, 0.5, -0.05), "hip_turn": 0.75, "chest_turn": 0.6, "lean": 0.5, "roll": 0.2, "footR": Vector3(0.28, 0.0, -0.28), "footL": Vector3(0.22, 0.14, 0.4),
			"hand": Vector3(0.36, -0.4, -0.34), "elbow": Vector3(1.0, 0.0, -0.3), "club": Vector2(2.7, -0.25), "gunarm": Vector2(-1.35, -0.45), "gun": Vector2(1.5, 0.1)}],
		[0.26, "in", {"hip": Vector3(0.0, 0.54, 0.72), "lean": 0.62, "footL": Vector3(0.24, 0.0, 1.04), "footR": Vector3(0.28, 0.12, 0.42), "adv": 0.72}],
		[0.42, "out", {"hip": Vector3(0.0, 0.52, 1.26), "lean": 0.52, "footR": Vector3(0.3, 0.0, 0.92), "footL": Vector3(0.24, 0.0, 1.5), "adv": 1.24}]]},

	"whirl": {"name": "Whirlwind", "kind": "spin", "dmg": 28.0, "shove": 9.0, "hit": [0.17, 0.6], "loop": [0.14, 0.52], "cancel": 0.68, "end": 1.1,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.14, "out", {"hip": Vector3(0.04, 0.52, 0.0), "hip_turn": 0.6, "chest_turn": 0.9, "lean": 0.18, "roll": 0.0, "footR": Vector3(0.32, 0.0, -0.1), "footL": Vector3(0.26, 0.0, 0.26),
			"hand": Vector3(0.62, -0.18, -0.12), "elbow": Vector3(0.3, -1.0, -0.3), "club": Vector2(2.1, 0.08), "gunarm": Vector2(-1.4, -0.3), "gun": Vector2(0.9, 0.0)}],
		[0.33, "lin", {"hip": Vector3(0.0, 0.62, 0.22), "hip_turn": -0.1, "chest_turn": 0.2, "footL": Vector3(0.3, 0.1, 0.34), "footR": Vector3(0.24, 0.0, 0.2), "spin": -PI, "adv": 0.2,
			"hand": Vector3(0.7, -0.1, 0.16), "club": Vector2(1.35, 0.06), "gunarm": Vector2(-0.1, 1.55), "gun": Vector2(-1.65, 0.05)}],
		[0.52, "lin", {"hip": Vector3(0.0, 0.52, 0.42), "footL": Vector3(0.26, 0.0, 0.66), "footR": Vector3(0.34, 0.1, 0.3), "spin": -TAU, "adv": 0.4, "club": Vector2(1.35, -0.04)}],
		[0.68, "out", {"hip": Vector3(-0.08, 0.5, 0.46), "hip_turn": -0.55, "chest_turn": -0.85, "lean": 0.28, "footR": Vector3(0.34, 0.0, 0.16), "spin": -TAU - 0.2,
			"hand": Vector3(-0.36, -0.3, 0.38), "elbow": Vector3(0.4, -0.8, 0.3), "club": Vector2(-1.9, -0.18), "gunarm": Vector2(1.1, 0.85), "gun": Vector2(-2.4, 0.1)}]]},

	"lunge": {"name": "Lunge thrust", "kind": "thrust", "dmg": 45.0, "shove": 10.0, "hit": [0.16, 0.36], "hold": 0.13, "cancel": 0.46, "end": 0.86,
		"next": {"l": "l2", "h": "whirl"}, "keys": [
		[0.14, "out", {"hip": Vector3(0.02, 0.48, 0.1), "hip_turn": 0.7, "chest_turn": 0.75, "lean": 0.34, "footR": Vector3(0.28, 0.0, -0.22), "footL": Vector3(0.2, 0.12, 0.6),
			"hand": Vector3(0.32, -0.22, -0.46), "elbow": Vector3(1.0, -0.2, -0.3), "club": Vector2(0.05, 0.06), "gunarm": Vector2(-1.55, 0.0), "gun": Vector2(0.0, 0.0)}],
		[0.27, "in", {"hip": Vector3(0.0, 0.46, 1.34), "hip_turn": -0.45, "chest_turn": -0.55, "lean": 0.56, "footL": Vector3(0.24, 0.0, 1.85), "footR": Vector3(0.3, 0.06, 0.66), "adv": 1.35,
			"hand": Vector3(-0.06, -0.14, 0.82), "elbow": Vector3(0.8, -0.6, -0.2), "club": Vector2(0.0, -0.02), "gunarm": Vector2(1.5, 0.35), "gun": Vector2(-3.0, 0.15)}],
		[0.5, "out", {"hip": Vector3(0.0, 0.48, 1.42), "footR": Vector3(0.3, 0.0, 0.8), "adv": 1.42}]]},

	"jump": {"name": "Jump", "kind": "", "dmg": 0.0, "shove": 0.0, "cancel": 0.06, "end": 0.74,
		"next": {"l": "dive", "h": "dive"}, "keys": [
		[0.09, "out", {"hip": Vector3(0.0, 0.48, 0.0), "lean": 0.4, "gunarm": Vector2(0.5, 0.2), "club": Vector2(1.6, -0.3)}],
		[0.34, "out", {"hip": Vector3(0.0, 0.74, 0.2), "lean": 0.05, "footR": Vector3(0.26, 0.3, 0.05), "footL": Vector3(0.24, 0.2, 0.4), "lift": 0.95, "adv": 0.2,
			"hand": Vector3(0.4, -0.2, 0.2), "club": Vector2(1.0, 0.9), "gunarm": Vector2(-1.0, 1.0), "gun": Vector2(-1.4, 0.2)}],
		[0.6, "in", {"hip": Vector3(0.0, 0.5, 0.4), "lean": 0.35, "footR": Vector3(0.28, 0.0, 0.34), "footL": Vector3(0.26, 0.0, 0.62), "lift": 0.0, "adv": 0.4}]]},

	"dive": {"name": "Dive slam", "kind": "slam", "dmg": 65.0, "shove": 12.0, "hit": [0.22, 0.36], "slam": 0.33, "cancel": 0.6, "end": 1.05,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.18, "out", {"hip": Vector3(0.0, 0.76, 0.2), "hip_turn": 0.3, "chest_turn": 0.5, "lean": -0.45, "footR": Vector3(0.24, 0.42, -0.14), "footL": Vector3(0.22, 0.3, 0.46), "lift": 1.25, "adv": 0.25, "nod": 0.3,
			"hand": Vector3(0.06, 0.52, -0.18), "elbow": Vector3(1.0, 0.2, 0.2), "club": Vector2(0.15, 3.0), "gunarm": Vector2(-2.9, 0.35), "gun": Vector2(0.0, 1.15)}],
		[0.32, "in", {"hip": Vector3(0.0, 0.34, 1.0), "hip_turn": -0.15, "chest_turn": -0.2, "lean": 0.8, "footR": Vector3(0.42, 0.0, 0.52), "footL": Vector3(0.34, 0.0, 1.4), "lift": 0.0, "adv": 0.95, "nod": -0.4,
			"hand": Vector3(0.0, -0.44, 0.58), "elbow": Vector3(0.8, -0.4, -0.5), "club": Vector2(0.0, -0.55), "gunarm": Vector2(-0.8, 0.85), "gun": Vector2(-0.6, -1.15)}],
		[0.62, "out", {"hip": Vector3(0.0, 0.38, 1.02), "lean": 0.72}]]},
}

# Set by the caller: stay wound up at the hold point for as long as the button is down.
var waiting := false
var move := ""
var t := 0.0
var weight := 0.0
var charge := 0.0
var loops := 0
# Keep the stance this long after a move ends, before standing easy.
var hold_guard := 0.0
# A move that starts with the club far away gets a longer wind-up, so the change-over is never
# faster than the blow. _rate is how fast time runs until _ready_at.
var _rate := 1.0
var _ready_at := 0.0
var _speed := {}
var _keys := []
var _now: Dictionary = GUARD.duplicate()
var _queued := ""
var _queued_for := 0.0
var _slammed := false

static func _static_init() -> void:
	MOVES.merge(More.MOVES, true)

func busy() -> bool:
	return move != "" and t < float(MOVES[move].end)

func title() -> String:
	return "" if move == "" else String(MOVES[move].name)

# True once a new press would start something straight away.
func ready_for_more() -> bool:
	return not busy() or t >= float(MOVES[move].cancel)

# This blow has landed or missed; only the follow-through is left.
# The blow itself is in the air: nothing can interrupt it.
func swinging() -> bool:
	if not busy() or not MOVES[move].has("hit"):
		return false
	return t >= float(MOVES[move].hit[0]) and t <= float(MOVES[move].hit[1])

func past_blow() -> bool:
	return busy() and MOVES[move].has("hit") and t > float(MOVES[move].hit[1])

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
	_speed = {}

func step(delta: float, light: bool, heavy: bool, heavy_down: bool, jump := false, dash := false) -> Dictionary:
	var ev := {"travel": 0.0, "hit": false, "kind": "", "slam": false, "again": false, "started": "", "dmg": 0.0, "shove": 0.0, "final": false}
	if jump and (not busy() or (ready_for_more() and move != "jump")):
		_start("jump", ev)
	elif dash and (not busy() or ready_for_more()):
		_queued = "dash"
		_queued_for = 0.3
	if light or heavy:
		_queued = "h" if heavy else ("dash" if _queued == "dash" else "l")
		_queued_for = 0.5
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
	t += delta * _pace()
	# A held heavy stays wound up; a held whirlwind goes round again.
	if m.has("hold") and heavy_down and was <= float(m.hold) and t > float(m.hold) and (waiting or charge < 1.0):
		t = m.hold
		charge = minf(1.0, charge + delta / 0.8)
	if m.has("loop") and heavy_down and was < float(m.loop[1]) and t >= float(m.loop[1]) and loops < 2:
		loops += 1
		t = float(m.loop[0]) + (t - float(m.loop[1]))
		ev.again = true
		before = _sample(m.loop[0]).adv
		# The ground already covered stays covered.
		var gain: float = _at(m.loop[1]).adv - _at(m.loop[0]).adv
		for k in _keys:
			k[2].adv += gain
			k[2].hip.z += gain
			k[2].footR.z += gain
			k[2].footL.z += gain
		before += gain
	var old := _now
	_now = _sample(t)
	if delta > 0.0:
		for name in _now:
			var d = _now[name] - old[name]
			if name == "spin":
				d = wrapf(d, -PI, PI)
			_speed[name] = d / delta
	ev.travel = (float(_now.adv) - before) * 1.08
	var up := t < float(m.end) + hold_guard
	weight = move_toward(weight, 1.0 if up else 0.0, delta * (12.0 if up else 3.5))
	if m.kind != "":
		ev.kind = m.kind
		ev.dmg = float(m.dmg) * (1.0 + 0.8 * charge)
		ev.shove = float(m.shove) * (1.0 + 0.5 * charge)
		ev.hit = t >= float(m.hit[0]) and t <= float(m.hit[1])
	for b in m.get("beats", []):
		if was < b and t >= b:
			ev.again = true
	if m.has("final") and was < float(m.final) and t >= float(m.final):
		ev.final = true
	if m.has("slam") and not _slammed and t >= float(m.slam):
		_slammed = true
		ev.slam = true
	# Breathing on guard.
	if t > float(m.end):
		var breath := sin((t - float(m.end)) * 5.0)
		_now.hip += Vector3(0, breath * 0.012, 0)
		_now.lean += breath * 0.015
	if t >= float(m.end) and weight <= 0.0:
		stop()
	return ev

func _start(to: String, ev: Dictionary) -> void:
	# Carry on from wherever the body is now.
	var from: Dictionary = rig() if weight > 0.3 else GUARD.duplicate()
	var lifted: float = from.lift
	var speed: Dictionary = _speed.duplicate() if weight > 0.3 else {}
	from.adv = 0.0
	from.spin = wrapf(from.spin, -PI, PI)
	from.club = Vector2(wrapf(from.club.x, -PI, PI), wrapf(from.club.y, -PI, PI))
	# The short way round to where it is going.
	var aim: Dictionary = MOVES[to].keys[0][2]
	if aim.has("club"):
		from.club.x = aim.club.x + wrapf(from.club.x - aim.club.x, -PI, PI)
	move = to
	t = 0.0
	charge = 0.0
	waiting = false
	loops = 0
	_slammed = false
	_keys = [[0.0, "lin", from]]
	var last := from
	var written := {}
	for k in MOVES[to].keys:
		var next := last.duplicate()
		next.merge(k[2], true)
		written.merge(k[2], true)
		if to == "dive" and next.lift > 0.0:
			next.lift = maxf(next.lift, lifted)
		var strikes: bool = MOVES[to].has("hit") and k[0] >= float(MOVES[to].hit[0])
		_keys.append([k[0], k[1], _bigger(next, written, strikes)])
		last = next
	last = _keys[-1][2]
	# And back on guard, wherever that has left it.
	var home := GUARD.duplicate()
	var far := Vector3(0, 0, last.adv)
	home.adv = last.adv
	home.hip += far
	home.footR += far
	home.footL += far
	home.club.y += roundf(float(last.club.y) / TAU) * TAU
	home.spin = roundf(float(last.spin) / TAU) * TAU
	_keys.append([float(MOVES[to].end), "io", home])
	_curve(MOVES[to], speed)
	_rate = 1.0
	if MOVES[to].has("hit") and not to in ["dive", "riposte"]:
		_ready_at = _keys[1][0]
		for k in _keys:
			if k[0] <= float(MOVES[to].hit[0]) - 0.04:
				_ready_at = maxf(_ready_at, k[0])
		var fast := 0.0
		var n := 12
		var was := _tip(_at(0.0))
		for i in range(1, n + 1):
			var at := _tip(_at(_ready_at * i / n))
			fast = maxf(fast, was.distance_to(at) * n / _ready_at)
			was = at
		_rate = clampf(QUICK / maxf(fast, 0.1), 0.5, 1.0)
		if _rate < 1.0:
			for name in speed:
				speed[name] = speed[name] / _rate
			_curve(MOVES[to], speed)
	_now = from.duplicate()
	ev.started = to

func _pace() -> float:
	return 1.0 if _rate >= 1.0 else lerpf(_rate, 1.0, smoothstep(_ready_at - 0.02, _ready_at + 0.03, t))

# Where the end of the club is, measured from the right shoulder.
static func _tip(pose: Dictionary) -> Vector3:
	var c: Vector2 = pose.club
	return pose.hand + Vector3(sin(c.x) * cos(c.y), sin(c.y), cos(c.x) * cos(c.y)) * 1.3

# Push a written pose further: more twist, lean and drop, a wider stance, and the spine and
# shoulders loading before the blow and folding into it. Only what the move itself wrote is
# stretched, never what was carried in from the move before.
func _bigger(pose: Dictionary, written: Dictionary, strikes: bool) -> Dictionary:
	var out := pose.duplicate()
	var far := 1.0 + 0.22 * BIG
	if written.has("chest_turn"):
		out.chest_turn = clampf(GUARD.chest_turn + (pose.chest_turn - GUARD.chest_turn) * (1.0 + 0.28 * BIG), -1.55, 1.55)
	if written.has("hip_turn"):
		out.hip_turn = clampf(GUARD.hip_turn + (pose.hip_turn - GUARD.hip_turn) * far, -0.95, 0.95)
	if written.has("lean"):
		out.lean = clampf(GUARD.lean + (pose.lean - GUARD.lean) * (1.0 + 0.4 * BIG), -0.65, 1.0)
	if written.has("roll"):
		out.roll = pose.roll * (1.0 + 1.0 * BIG)
	if written.has("hip"):
		var hip: Vector3 = pose.hip
		var drop: float = (hip.y - GUARD.hip.y) * (1.0 + 0.4 * BIG) - (0.05 * BIG if strikes else 0.0)
		out.hip = Vector3(hip.x * (1.0 + 0.6 * BIG), maxf(0.34, GUARD.hip.y + drop), hip.z * far)
	for name in ["footR", "footL"]:
		if written.has(name):
			var foot: Vector3 = pose[name]
			out[name] = Vector3(GUARD[name].x + (foot.x - GUARD[name].x) * (1.0 + 0.5 * BIG) + 0.03 * BIG, foot.y * (1.0 + 0.3 * BIG), foot.z * far)
	if written.has("adv"):
		out.adv = pose.adv * far
	if written.has("hand"):
		out.hand = GUARD.hand + (pose.hand - GUARD.hand) * (1.0 + 0.1 * BIG)
	# Stretch and arch to wind up; squash and round over on the blow.
	out.rise = (-0.055 if strikes else 0.06) * BIG
	out.bow = (0.07 if strikes else -0.038) * BIG
	out.shoulder_r = (Vector3(0.0, -0.02, 0.09) if strikes else Vector3(0.02, 0.05, -0.075)) * BIG
	out.shoulder_l = (Vector3(0.0, 0.0, -0.06) if strikes else Vector3(0.0, 0.025, 0.06)) * BIG
	return out

# The pose at a moment, with the hips ahead and the club behind.
func _sample(when: float) -> Dictionary:
	var out := _at(when)
	var end: float = _keys[-1][0]
	var ramp := minf(1.0, when / 0.1)
	var read := {}
	for name in LEAD:
		var off: float = LEAD[name]
		if not read.has(off):
			read[off] = _at(clampf(when + off * ramp, 0.0, end))
		out[name] = read[off][name]
	return out

# One smooth curve through the keys. A value stops only where it turns back, or where a key
# says so; an "in" key on the floor arrives at full speed and stops dead.
func _curve(m: Dictionary, speed: Dictionary) -> void:
	var n := _keys.size()
	for i in n:
		_keys[i].resize(3)
		_keys[i].append({})
		_keys[i].append({})
	for name in _keys[0][2]:
		var zero = _keys[0][2][name] * 0.0
		for i in n:
			var into = zero
			var out = zero
			var lands: bool = m.has("slam") and _keys[i][1] == "in" and absf(_keys[i][0] - float(m.slam)) < 0.04
			for c in (1 if zero is float else (2 if zero is Vector2 else 3)):
				var before := 0.0
				var after := 0.0
				var h0 := 0.0
				var h1 := 0.0
				if i > 0:
					h0 = _keys[i][0] - _keys[i - 1][0]
					before = (_part(_keys[i][2][name], c) - _part(_keys[i - 1][2][name], c)) / h0
				if i < n - 1:
					h1 = _keys[i + 1][0] - _keys[i][0]
					after = (_part(_keys[i + 1][2][name], c) - _part(_keys[i][2][name], c)) / h1
				var a := 0.0
				var b := 0.0
				if i == 0:
					# Carry on the way the body was already going, without flying off.
					if speed.has(name):
						var reach := maxf(absf(after) * 2.5, 0.6)
						b = clampf(_part(speed[name], c), -reach, reach)
						if after != 0.0 and b * after > 0.0:
							b = signf(after) * minf(absf(b), absf(after) * 3.0)
				elif lands:
					a = before * 2.2
				elif i < n - 1 and before * after > 0.0:
					var w0 := 2.0 * h1 + h0
					var w1 := h1 + 2.0 * h0
					a = (w0 + w1) / (w0 / before + w1 / after)
					b = a
				if zero is float:
					into = a
					out = b
				else:
					into[c] = a
					out[c] = b
			_keys[i][3][name] = into
			_keys[i][4][name] = out

static func _part(v, c: int) -> float:
	return v if v is float else v[c]

func _at(when: float) -> Dictionary:
	var i := 1
	while i < _keys.size() - 1 and _keys[i][0] < when:
		i += 1
	var a: Array = _keys[i - 1]
	var b: Array = _keys[i]
	var h: float = maxf(0.001, b[0] - a[0])
	var k := clampf((when - a[0]) / h, 0.0, 1.0)
	var k2 := k * k
	var k3 := k2 * k
	var out := {}
	for name in b[2]:
		out[name] = a[2][name] * (2.0 * k3 - 3.0 * k2 + 1.0) + a[4][name] * (h * (k3 - 2.0 * k2 + k)) \
			+ b[2][name] * (-2.0 * k3 + 3.0 * k2) + b[3][name] * (h * (k3 - k2))
	for name in ["footR", "footL"]:
		var p: Vector3 = a[2][name]
		var q: Vector3 = b[2][name]
		var far := Vector2(q.x - p.x, q.z - p.z).length()
		if far > 0.1 and maxf(p.y, q.y) < 0.05 and h > 0.05:
			out[name].y += 16.0 * k2 * (1.0 - k) * (1.0 - k) * minf(0.13, far * STEP)
	# Feet and body never sink through the floor.
	out.footR.y = maxf(0.0, out.footR.y)
	out.footL.y = maxf(0.0, out.footL.y)
	out.lift = maxf(0.0, out.lift)
	return out
