extends RefCounted
# The rest of the club's moves, in the format combo.gd explains. combo.gd adds these to its own.
# Extra words on a move, read by club.gd:
#   beats   when the same move may hit again      pop     throws them into the air, this fast
#   sweeps  takes their legs away                 pull    drags them towards him
#   slip    ground covered to his right           ender   the last of a string: it may kill or stun
#   final   a finisher: when the killing blow lands
# Strings. A: l1 l2 a3 a4 a5.  B: m1 m2 m3 m4.  Air: j1 j2 j3.  Moving: step_f, step_b, step_r, step_l.
static var MOVES := {
	# ---------------- string A, after the two cuts ----------------
	"a3": {"name": "Rising cut", "kind": "cut", "dmg": 16.0, "shove": 4.0, "hit": [0.17, 0.3], "cancel": 0.4, "end": 0.9, "pause": "flurry",
		"next": {"l": "a4", "h": "upper"}, "keys": [
		[0.13, "out", {"hip": Vector3(0.09, 0.48, -0.02), "hip_turn": 0.5, "chest_turn": 0.85, "lean": 0.4, "roll": 0.16, "footR": Vector3(0.32, 0.0, -0.12), "footL": Vector3(0.26, 0.04, 0.36),
			"hand": Vector3(0.50, -0.56, -0.08), "elbow": Vector3(1.0, -0.2, -0.5), "club": Vector2(2.0, -0.45), "gunarm": Vector2(-0.6, 0.35), "gun": Vector2(-0.1, -0.5), "nod": -0.1}],
		[0.22, "lin", {"hip": Vector3(0.0, 0.62, 0.16), "hip_turn": 0.05, "chest_turn": 0.1, "lean": 0.12, "roll": 0.0, "adv": 0.14, "footL": Vector3(0.26, 0.0, 0.46),
			"hand": Vector3(0.18, -0.10, 0.70), "elbow": Vector3(0.9, -0.5, -0.3), "club": Vector2(0.4, 0.2), "gunarm": Vector2(0.3, 0.4), "gun": Vector2(-0.4, -0.2)}],
		[0.30, "lin", {"hip": Vector3(-0.06, 0.76, 0.2), "hip_turn": -0.38, "chest_turn": -0.62, "lean": -0.2, "roll": -0.14, "adv": 0.17, "footR": Vector3(0.28, 0.05, 0.04),
			"hand": Vector3(-0.22, 0.42, 0.44), "elbow": Vector3(0.6, -0.6, 0.4), "club": Vector2(-0.9, 1.3), "gunarm": Vector2(0.9, 0.55), "gun": Vector2(-0.9, -0.5), "nod": -0.2}],
		[0.50, "out", {"hip": Vector3(-0.07, 0.74, 0.2), "chest_turn": -0.72, "lean": -0.24, "hand": Vector3(-0.30, 0.48, 0.30), "club": Vector2(-1.25, 1.65)}]]},

	"a4": {"name": "Turning cut", "kind": "cut", "dmg": 18.0, "shove": 7.0, "hit": [0.2, 0.42], "cancel": 0.52, "end": 1.05, "pause": "whirl",
		"next": {"l": "a5", "h": "sweep_r"}, "keys": [
		[0.12, "lin", {"hip": Vector3(0.0, 0.58, 0.06), "hip_turn": -0.3, "chest_turn": 0.2, "lean": 0.1, "roll": 0.0, "footR": Vector3(0.24, 0.12, 0.16), "footL": Vector3(0.22, 0.0, 0.12), "spin": -1.5, "adv": 0.06,
			"hand": Vector3(0.38, 0.0, 0.10), "elbow": Vector3(0.9, -0.5, -0.4), "club": Vector2(1.5, 0.5), "gunarm": Vector2(-0.3, 0.9), "gun": Vector2(-0.8, 0.0), "nod": 0.0}],
		[0.25, "lin", {"hip": Vector3(0.0, 0.54, 0.2), "hip_turn": 0.1, "chest_turn": 0.55, "lean": 0.16, "footR": Vector3(0.26, 0.0, 0.1), "footL": Vector3(0.26, 0.14, 0.34), "spin": -4.3, "adv": 0.2,
			"hand": Vector3(0.58, -0.10, 0.16), "club": Vector2(1.55, 0.1), "gunarm": Vector2(-0.2, 1.2)}],
		[0.36, "lin", {"hip": Vector3(0.0, 0.52, 0.34), "hip_turn": 0.0, "chest_turn": 0.0, "lean": 0.22, "footL": Vector3(0.28, 0.0, 0.6), "spin": -6.1, "adv": 0.32,
			"hand": Vector3(0.14, -0.14, 0.68), "elbow": Vector3(0.8, -0.6, -0.4), "club": Vector2(0.2, 0.02), "gunarm": Vector2(0.1, 0.7), "gun": Vector2(-0.4, 0.0)}],
		[0.43, "lin", {"hip": Vector3(-0.06, 0.52, 0.36), "hip_turn": -0.45, "chest_turn": -0.8, "lean": 0.26, "roll": -0.1, "spin": -TAU, "adv": 0.34,
			"hand": Vector3(-0.36, -0.28, 0.38), "elbow": Vector3(0.4, -0.9, 0.2), "club": Vector2(-1.5, -0.12), "gunarm": Vector2(0.5, 0.6), "gun": Vector2(-0.8, -0.1)}],
		[0.64, "out", {"chest_turn": -0.9, "lean": 0.24, "hand": Vector3(-0.44, -0.34, 0.26), "club": Vector2(-1.75, -0.2)}]]},

	# ---------------- string B: chop, low hook, stab, windmill ----------------
	"m1": {"name": "Chop", "kind": "cut", "dmg": 15.0, "shove": 4.0, "hit": [0.25, 0.37], "cancel": 0.48, "end": 0.96, "pause": "hook",
		"next": {"l": "m2", "h": "heavy"}, "keys": [
		[0.19, "out", {"hip": Vector3(0.03, 0.73, -0.1), "hip_turn": 0.15, "chest_turn": 0.3, "lean": -0.22, "roll": 0.0, "footR": Vector3(0.26, 0.0, -0.16), "footL": Vector3(0.22, 0.14, 0.3),
			"hand": Vector3(0.14, 0.50, 0.02), "elbow": Vector3(1.0, 0.0, 0.0), "club": Vector2(0.1, 2.35), "gunarm": Vector2(0.5, 0.2), "gun": Vector2(-0.1, -0.5), "nod": 0.1}],
		[0.29, "lin", {"hip": Vector3(0.0, 0.58, 0.2), "hip_turn": -0.05, "chest_turn": 0.0, "lean": 0.24, "adv": 0.18, "footL": Vector3(0.24, 0.0, 0.56),
			"hand": Vector3(0.02, 0.0, 0.74), "elbow": Vector3(0.9, -0.4, -0.3), "club": Vector2(0.0, 0.5), "gunarm": Vector2(-0.3, 0.25), "gun": Vector2(-0.1, -0.1)}],
		[0.35, "lin", {"hip": Vector3(0.0, 0.48, 0.24), "hip_turn": -0.12, "chest_turn": -0.18, "lean": 0.56, "adv": 0.2,
			"hand": Vector3(-0.04, -0.50, 0.54), "elbow": Vector3(0.9, -0.5, -0.4), "club": Vector2(-0.1, -0.5), "gunarm": Vector2(-1.0, 0.35), "gun": Vector2(0.0, 0.2), "nod": -0.25}],
		[0.54, "out", {"hip": Vector3(0.0, 0.5, 0.24), "lean": 0.5, "hand": Vector3(-0.06, -0.54, 0.46), "club": Vector2(-0.14, -0.58)}]]},

	"m2": {"name": "Ankle hook", "kind": "cut", "dmg": 15.0, "shove": 3.0, "sweeps": true, "hit": [0.17, 0.33], "cancel": 0.44, "end": 0.92, "pause": "flurry",
		"next": {"l": "m3", "h": "sweep_l"}, "keys": [
		[0.14, "out", {"hip": Vector3(-0.1, 0.42, 0.0), "hip_turn": -0.55, "chest_turn": -0.85, "lean": 0.42, "roll": -0.2, "footR": Vector3(0.34, 0.06, 0.2), "footL": Vector3(0.34, 0.0, 0.16),
			"hand": Vector3(-0.50, -0.50, 0.24), "elbow": Vector3(0.2, -1.0, 0.3), "club": Vector2(-1.9, -0.2), "gunarm": Vector2(-0.5, 0.7), "gun": Vector2(-0.4, 0.1), "nod": 0.0}],
		[0.24, "lin", {"hip": Vector3(0.0, 0.39, 0.14), "hip_turn": 0.0, "chest_turn": 0.0, "lean": 0.5, "roll": 0.0, "adv": 0.12, "footR": Vector3(0.36, 0.0, 0.42),
			"hand": Vector3(0.10, -0.50, 0.62), "elbow": Vector3(0.7, -0.7, -0.2), "club": Vector2(0.0, -0.3), "gunarm": Vector2(-0.2, 1.0)}],
		[0.32, "lin", {"hip": Vector3(0.1, 0.42, 0.16), "hip_turn": 0.5, "chest_turn": 0.9, "lean": 0.38, "roll": 0.2, "adv": 0.14,
			"hand": Vector3(0.62, -0.46, 0.02), "elbow": Vector3(1.0, -0.4, -0.6), "club": Vector2(1.9, -0.16), "gunarm": Vector2(0.3, 1.15), "gun": Vector2(-0.9, 0.0)}],
		[0.50, "out", {"hip": Vector3(0.11, 0.45, 0.16), "chest_turn": 1.0, "hand": Vector3(0.64, -0.42, -0.08), "club": Vector2(2.2, -0.05)}]]},

	"m3": {"name": "Stab", "kind": "thrust", "dmg": 17.0, "shove": 8.0, "hit": [0.17, 0.28], "cancel": 0.42, "end": 0.88, "pause": "ram",
		"next": {"l": "m4", "h": "lunge"}, "keys": [
		[0.15, "out", {"hip": Vector3(0.05, 0.52, -0.1), "hip_turn": 0.75, "chest_turn": 0.95, "lean": 0.1, "roll": 0.0, "footR": Vector3(0.28, 0.0, -0.2), "footL": Vector3(0.2, 0.12, 0.34),
			"hand": Vector3(0.34, -0.12, -0.42), "elbow": Vector3(1.0, 0.1, -0.5), "club": Vector2(0.05, 0.08), "gunarm": Vector2(-1.35, 0.1), "gun": Vector2(0.0, 0.1), "nod": 0.0}],
		[0.24, "in", {"hip": Vector3(-0.02, 0.48, 0.42), "hip_turn": -0.4, "chest_turn": -0.7, "lean": 0.4, "footL": Vector3(0.22, 0.0, 0.82), "footR": Vector3(0.28, 0.0, -0.1), "adv": 0.34,
			"hand": Vector3(-0.08, 0.0, 0.84), "elbow": Vector3(1.0, -0.3, 0.0), "club": Vector2(0.0, 0.04), "gunarm": Vector2(1.0, 0.5), "gun": Vector2(-1.6, -0.5)}],
		[0.34, "out", {"hip": Vector3(-0.02, 0.48, 0.44), "hand": Vector3(-0.08, 0.0, 0.84)}],
		[0.50, "io", {"hip": Vector3(0.0, 0.56, 0.36), "chest_turn": -0.1, "lean": 0.24, "hand": Vector3(0.12, -0.3, 0.46), "club": Vector2(0.15, 0.2), "gunarm": Vector2(0.1, 0.35)}]]},

	"m4": {"name": "Windmill", "kind": "slam", "dmg": 40.0, "shove": 9.0, "ender": true, "hit": [0.4, 0.5], "slam": 0.48, "cancel": 0.8, "end": 1.3,
		"next": {"l": "l1", "h": "upper"}, "keys": [
		[0.13, "lin", {"hip": Vector3(0.08, 0.6, 0.02), "hip_turn": 0.45, "chest_turn": 0.75, "lean": 0.25, "roll": 0.15, "footL": Vector3(0.24, 0.06, 0.3),
			"hand": Vector3(0.42, -0.56, 0.04), "elbow": Vector3(1.0, -0.2, -0.5), "club": Vector2(0.15, -1.4), "gunarm": Vector2(-0.9, 0.5), "gun": Vector2(-0.2, 0.0)}],
		[0.24, "lin", {"hip": Vector3(0.06, 0.7, -0.04), "hip_turn": 0.5, "chest_turn": 0.8, "lean": -0.12, "footL": Vector3(0.24, 0.2, 0.36),
			"hand": Vector3(0.42, -0.04, -0.34), "elbow": Vector3(1.0, 0.2, -0.3), "club": Vector2(0.1, -3.1), "gunarm": Vector2(-1.9, 0.5), "gun": Vector2(-0.2, 0.8)}],
		[0.36, "lin", {"hip": Vector3(0.0, 0.8, 0.14), "hip_turn": 0.1, "chest_turn": 0.2, "lean": -0.24, "roll": 0.0, "footL": Vector3(0.24, 0.22, 0.66), "footR": Vector3(0.28, 0.06, -0.02), "adv": 0.16, "lift": 0.16,
			"hand": Vector3(0.10, 0.56, 0.12), "elbow": Vector3(1.0, 0.1, 0.1), "club": Vector2(0.05, -4.6), "gunarm": Vector2(-2.6, 0.4), "gun": Vector2(-0.2, 1.1)}],
		[0.48, "in", {"hip": Vector3(0.0, 0.38, 0.52), "hip_turn": -0.15, "chest_turn": -0.25, "lean": 0.72, "footL": Vector3(0.3, 0.0, 0.96), "footR": Vector3(0.36, 0.0, 0.06), "adv": 0.46, "lift": 0.0, "nod": -0.3,
			"hand": Vector3(0.0, -0.46, 0.60), "elbow": Vector3(0.8, -0.4, -0.5), "club": Vector2(0.0, -6.75), "gunarm": Vector2(0.9, 0.7), "gun": Vector2(-2.0, -0.4)}],
		[0.80, "out", {"hip": Vector3(0.0, 0.42, 0.52), "lean": 0.62}]]},

	# ---------------- a first hit that goes the way he is moving ----------------
	"step_f": {"name": "Stepping cut", "kind": "cut", "dmg": 18.0, "shove": 7.0, "hit": [0.25, 0.38], "cancel": 0.48, "end": 0.98, "pause": "ram",
		"next": {"l": "l2", "h": "lunge"}, "keys": [
		[0.16, "out", {"hip": Vector3(0.06, 0.58, 0.16), "hip_turn": 0.6, "chest_turn": 0.95, "lean": 0.3, "roll": 0.1, "footR": Vector3(0.26, 0.0, -0.1), "footL": Vector3(0.22, 0.2, 0.6), "adv": 0.22,
			"hand": Vector3(0.50, 0.14, -0.26), "elbow": Vector3(1.0, 0.0, -0.4), "club": Vector2(2.4, 0.7), "gunarm": Vector2(-1.1, 0.1), "gun": Vector2(0.1, 0.0)}],
		[0.30, "lin", {"hip": Vector3(0.0, 0.5, 0.78), "hip_turn": 0.0, "chest_turn": 0.05, "lean": 0.34, "roll": 0.0, "footL": Vector3(0.24, 0.0, 1.2), "footR": Vector3(0.28, 0.1, 0.2), "adv": 0.74,
			"hand": Vector3(0.14, -0.08, 0.72), "elbow": Vector3(0.8, -0.6, -0.4), "club": Vector2(0.1, 0.16), "gunarm": Vector2(0.1, 0.5), "gun": Vector2(-0.4, 0.0)}],
		[0.38, "lin", {"hip": Vector3(-0.06, 0.48, 0.92), "hip_turn": -0.45, "chest_turn": -0.85, "lean": 0.36, "roll": -0.1, "footR": Vector3(0.3, 0.0, 0.5), "adv": 0.88,
			"hand": Vector3(-0.38, -0.34, 0.40), "elbow": Vector3(0.4, -0.9, 0.2), "club": Vector2(-1.6, -0.3), "gunarm": Vector2(0.6, 0.6), "gun": Vector2(-0.8, -0.1)}],
		[0.58, "out", {"hip": Vector3(-0.06, 0.52, 0.94), "chest_turn": -0.92, "lean": 0.3, "adv": 0.9, "hand": Vector3(-0.45, -0.38, 0.28), "club": Vector2(-1.85, -0.36)}]]},

	# His cut lands first, then he springs back out of reach.
	"step_b": {"name": "Parting cut", "kind": "cut", "dmg": 15.0, "shove": 12.0, "hit": [0.13, 0.33], "cancel": 0.5, "end": 0.98, "pause": "lunge",
		"next": {"l": "m3", "h": "sweep_l"}, "keys": [
		[0.09, "out", {"hip": Vector3(-0.04, 0.56, 0.06), "hip_turn": -0.3, "chest_turn": -0.6, "lean": 0.22, "footL": Vector3(0.24, 0.0, 0.3), "footR": Vector3(0.28, 0.0, 0.0),
			"hand": Vector3(-0.40, -0.02, 0.34), "elbow": Vector3(0.2, -1.0, 0.3), "club": Vector2(-1.5, 0.05), "gunarm": Vector2(-0.3, 0.4)}],
		[0.20, "lin", {"hip": Vector3(0.02, 0.66, 0.0), "hip_turn": 0.1, "chest_turn": 0.2, "lean": 0.1, "footL": Vector3(0.24, 0.0, 0.3), "footR": Vector3(0.28, 0.0, -0.2), "adv": 0.0, "lift": 0.0,
			"hand": Vector3(0.18, -0.10, 0.70), "elbow": Vector3(0.6, -0.8, -0.3), "club": Vector2(0.1, -0.15), "gunarm": Vector2(0.0, 0.8), "gun": Vector2(-0.5, 0.0)}],
		[0.32, "lin", {"hip": Vector3(0.05, 0.64, -0.3), "hip_turn": 0.45, "chest_turn": 0.8, "lean": 0.2, "footL": Vector3(0.26, 0.2, -0.05), "footR": Vector3(0.3, 0.12, -0.6), "adv": -0.25, "lift": 0.1,
			"hand": Vector3(0.58, -0.20, 0.20), "elbow": Vector3(0.9, -0.5, -0.7), "club": Vector2(1.5, -0.2), "gunarm": Vector2(0.4, 1.0), "gun": Vector2(-0.9, 0.0)}],
		[0.54, "out", {"hip": Vector3(0.05, 0.5, -1.06), "lean": 0.34, "footL": Vector3(0.28, 0.0, -0.7), "footR": Vector3(0.32, 0.0, -1.26), "adv": -1.06, "lift": 0.0, "hand": Vector3(0.60, -0.30, 0.06), "club": Vector2(1.8, -0.1)}]]},

	"step_r": {"name": "Side cut", "kind": "cut", "dmg": 16.0, "shove": 5.0, "slip": 0.85, "hit": [0.21, 0.34], "cancel": 0.46, "end": 0.94, "pause": "whirl",
		"next": {"l": "l2", "h": "sweep_r"}, "keys": [
		[0.15, "out", {"hip": Vector3(0.14, 0.6, -0.02), "hip_turn": 0.25, "chest_turn": 0.6, "lean": 0.12, "roll": 0.34, "footR": Vector3(0.36, 0.2, 0.06), "footL": Vector3(0.3, 0.0, 0.1),
			"hand": Vector3(0.56, 0.10, 0.02), "elbow": Vector3(1.0, -0.1, -0.4), "club": Vector2(1.9, 0.9), "gunarm": Vector2(-0.3, 0.8), "gun": Vector2(-0.3, 0.1)}],
		[0.26, "lin", {"hip": Vector3(0.04, 0.5, 0.1), "hip_turn": -0.1, "chest_turn": 0.05, "lean": 0.26, "roll": 0.1, "footR": Vector3(0.36, 0.0, 0.16), "footL": Vector3(0.26, 0.14, 0.26), "adv": 0.1,
			"hand": Vector3(0.14, -0.16, 0.70), "elbow": Vector3(0.8, -0.6, -0.4), "club": Vector2(0.1, 0.05), "gunarm": Vector2(0.1, 0.5)}],
		[0.33, "lin", {"hip": Vector3(-0.06, 0.48, 0.12), "hip_turn": -0.5, "chest_turn": -0.85, "lean": 0.34, "roll": -0.14, "footL": Vector3(0.28, 0.0, 0.34), "adv": 0.12,
			"hand": Vector3(-0.36, -0.42, 0.40), "elbow": Vector3(0.4, -0.9, 0.2), "club": Vector2(-1.5, -0.4), "gunarm": Vector2(0.5, 0.5), "gun": Vector2(-0.8, -0.1)}],
		[0.54, "out", {"chest_turn": -0.92, "lean": 0.3, "hand": Vector3(-0.43, -0.45, 0.28), "club": Vector2(-1.75, -0.45)}]]},

	"step_l": {"name": "Side cut", "kind": "cut", "dmg": 16.0, "shove": 5.0, "slip": -0.85, "hit": [0.21, 0.34], "cancel": 0.46, "end": 0.94, "pause": "upper",
		"next": {"l": "a3", "h": "sweep_l"}, "keys": [
		[0.15, "out", {"hip": Vector3(-0.14, 0.6, -0.02), "hip_turn": -0.25, "chest_turn": -0.6, "lean": 0.12, "roll": -0.34, "footL": Vector3(0.36, 0.2, 0.1), "footR": Vector3(0.3, 0.0, 0.04),
			"hand": Vector3(-0.46, 0.14, 0.24), "elbow": Vector3(0.2, -1.0, 0.3), "club": Vector2(-1.9, 0.9), "gunarm": Vector2(-0.5, 0.5), "gun": Vector2(-0.1, 0.1)}],
		[0.26, "lin", {"hip": Vector3(-0.04, 0.5, 0.1), "hip_turn": 0.1, "chest_turn": -0.05, "lean": 0.26, "roll": -0.1, "footL": Vector3(0.36, 0.0, 0.2), "footR": Vector3(0.26, 0.14, 0.22), "adv": 0.1,
			"hand": Vector3(0.08, -0.14, 0.70), "elbow": Vector3(0.6, -0.8, -0.3), "club": Vector2(-0.1, 0.05), "gunarm": Vector2(0.0, 0.6)}],
		[0.33, "lin", {"hip": Vector3(0.06, 0.48, 0.12), "hip_turn": 0.5, "chest_turn": 0.85, "lean": 0.34, "roll": 0.14, "footR": Vector3(0.28, 0.0, 0.34), "adv": 0.12,
			"hand": Vector3(0.58, -0.40, 0.20), "elbow": Vector3(0.9, -0.5, -0.7), "club": Vector2(1.5, -0.4), "gunarm": Vector2(0.4, 0.7), "gun": Vector2(-0.7, -0.1)}],
		[0.54, "out", {"chest_turn": 0.92, "lean": 0.3, "hand": Vector3(0.62, -0.44, 0.08), "club": Vector2(1.75, -0.45)}]]},

	# ---------------- branches: a beat's wait, or the follow-up to a heavy blow ----------------
	"flurry": {"name": "Flurry", "kind": "cut", "dmg": 8.0, "shove": 1.5, "hit": [0.1, 0.72], "beats": [0.24, 0.36, 0.48, 0.6], "cancel": 0.86, "end": 1.3,
		"next": {"l": "a5", "h": "upper"}, "keys": [
		[0.10, "out", {"hip": Vector3(0.05, 0.56, 0.06), "hip_turn": 0.2, "chest_turn": 0.5, "lean": 0.18, "footL": Vector3(0.24, 0.0, 0.4), "footR": Vector3(0.28, 0.0, -0.1), "hand": Vector3(0.44, 0.10, 0.20), "elbow": Vector3(1.0, -0.3, -0.5), "club": Vector2(1.1, 0.7), "gunarm": Vector2(-0.8, 0.3)}],
		[0.20, "lin", {"hip": Vector3(-0.03, 0.54, 0.12), "chest_turn": -0.4, "hand": Vector3(-0.16, -0.22, 0.58), "elbow": Vector3(0.6, -0.8, 0.0), "club": Vector2(-0.95, -0.1), "adv": 0.06}],
		[0.32, "lin", {"hip": Vector3(0.05, 0.53, 0.18), "chest_turn": 0.5, "hand": Vector3(0.44, -0.24, 0.36), "elbow": Vector3(1.0, -0.4, -0.5), "club": Vector2(1.05, -0.15), "adv": 0.14, "footL": Vector3(0.24, 0.06, 0.5)}],
		[0.44, "lin", {"hip": Vector3(-0.03, 0.56, 0.24), "chest_turn": -0.42, "hand": Vector3(-0.14, 0.22, 0.56), "elbow": Vector3(0.7, -0.6, 0.1), "club": Vector2(-0.95, 0.75), "adv": 0.2, "footL": Vector3(0.24, 0.0, 0.58)}],
		[0.56, "lin", {"hip": Vector3(0.05, 0.54, 0.3), "chest_turn": 0.52, "hand": Vector3(0.46, -0.06, 0.32), "elbow": Vector3(1.0, -0.4, -0.5), "club": Vector2(1.15, 0.1), "adv": 0.26, "footR": Vector3(0.28, 0.06, 0.1)}],
		[0.68, "lin", {"hip": Vector3(-0.04, 0.5, 0.4), "hip_turn": -0.3, "chest_turn": -0.75, "lean": 0.34, "hand": Vector3(-0.34, -0.30, 0.44), "elbow": Vector3(0.4, -0.9, 0.2), "club": Vector2(-1.5, -0.3), "adv": 0.36, "footL": Vector3(0.24, 0.0, 0.72), "footR": Vector3(0.28, 0.0, 0.14), "gunarm": Vector2(0.5, 0.5)}],
		[0.88, "out", {"chest_turn": -0.82, "hand": Vector3(-0.42, -0.36, 0.30), "club": Vector2(-1.75, -0.38)}]]},

	"hook": {"name": "Reel hook", "kind": "cut", "dmg": 14.0, "shove": 0.0, "pull": true, "hit": [0.22, 0.44], "cancel": 0.56, "end": 1.05, "pause": "lunge",
		"next": {"l": "a3", "h": "upper"}, "keys": [
		[0.17, "out", {"hip": Vector3(-0.04, 0.54, 0.24), "hip_turn": -0.45, "chest_turn": -0.6, "lean": 0.42, "footL": Vector3(0.24, 0.0, 0.62), "footR": Vector3(0.28, 0.0, -0.06), "adv": 0.2,
			"hand": Vector3(-0.28, -0.10, 0.74), "elbow": Vector3(0.5, -0.9, 0.1), "club": Vector2(-0.75, 0.1), "gunarm": Vector2(0.4, 0.4), "gun": Vector2(-0.9, -0.1), "nod": 0.0}],
		[0.27, "lin", {"hip": Vector3(0.0, 0.5, 0.12), "hip_turn": 0.1, "chest_turn": 0.15, "lean": 0.2, "footL": Vector3(0.24, 0.06, 0.56),
			"hand": Vector3(0.20, -0.16, 0.60), "elbow": Vector3(0.9, -0.5, -0.5), "club": Vector2(0.15, -0.1), "gunarm": Vector2(0.1, 0.6)}],
		[0.40, "lin", {"hip": Vector3(0.07, 0.48, -0.06), "hip_turn": 0.65, "chest_turn": 1.0, "lean": -0.16, "roll": 0.12, "footL": Vector3(0.24, 0.0, 0.46), "footR": Vector3(0.34, 0.0, -0.2), "adv": 0.1,
			"hand": Vector3(0.48, -0.20, -0.30), "elbow": Vector3(1.0, 0.0, -0.8), "club": Vector2(1.0, -0.1), "gunarm": Vector2(-0.6, 0.9), "gun": Vector2(-0.2, 0.0)}],
		[0.60, "out", {"lean": -0.1, "hand": Vector3(0.50, -0.24, -0.34), "club": Vector2(1.3, -0.1)}]]},

	# ---------------- in the air, after a launcher ----------------
	"j1": {"name": "Air cut", "kind": "cut", "dmg": 13.0, "shove": 1.0, "pop": 4.2, "hit": [0.16, 0.3], "cancel": 0.36, "end": 0.86,
		"next": {"l": "j2", "h": "j3"}, "keys": [
		[0.12, "out", {"hip": Vector3(0.05, 0.66, 0.2), "hip_turn": 0.4, "chest_turn": 0.75, "lean": -0.1, "roll": 0.1, "footR": Vector3(0.24, 0.3, 0.0), "footL": Vector3(0.24, 0.16, 0.5), "lift": 0.85, "adv": 0.2,
			"hand": Vector3(0.46, 0.26, 0.04), "elbow": Vector3(1.0, -0.1, -0.5), "club": Vector2(1.6, 1.0), "gunarm": Vector2(-0.9, 0.6), "gun": Vector2(-0.3, 0.2), "nod": 0.15}],
		[0.21, "lin", {"hip": Vector3(0.0, 0.66, 0.34), "hip_turn": 0.0, "chest_turn": 0.0, "lean": 0.1, "roll": 0.0, "footL": Vector3(0.24, 0.3, 0.6), "lift": 1.05, "adv": 0.32,
			"hand": Vector3(0.14, 0.06, 0.70), "elbow": Vector3(0.8, -0.6, -0.4), "club": Vector2(0.05, 0.4), "gunarm": Vector2(-0.2, 0.9)}],
		[0.28, "lin", {"hip_turn": -0.45, "chest_turn": -0.8, "lean": 0.2, "lift": 1.12, "footR": Vector3(0.28, 0.42, -0.1), "hand": Vector3(-0.36, -0.16, 0.42), "elbow": Vector3(0.4, -0.9, 0.2), "club": Vector2(-1.5, 0.0), "gunarm": Vector2(0.5, 1.1), "gun": Vector2(-0.9, 0.0)}],
		[0.46, "out", {"chest_turn": -0.9, "lift": 1.08, "hand": Vector3(-0.44, -0.2, 0.28), "club": Vector2(-1.75, -0.1)}]]},

	"j2": {"name": "Air back cut", "kind": "cut", "dmg": 13.0, "shove": 1.0, "pop": 4.6, "hit": [0.14, 0.34], "cancel": 0.42, "end": 0.9,
		"next": {"l": "j3", "h": "j3"}, "keys": [
		[0.1, "out", {"hip": Vector3(0.0, 0.64, 0.02), "hip_turn": -0.4, "chest_turn": -0.9, "lean": 0.1, "roll": 0.0, "footR": Vector3(0.26, 0.36, 0.0), "footL": Vector3(0.24, 0.3, 0.3), "lift": 1.15, "spin": 0.4,
			"hand": Vector3(-0.46, 0.0, 0.24), "elbow": Vector3(0.2, -1.0, 0.3), "club": Vector2(-1.8, 0.3), "gunarm": Vector2(-0.3, 0.6)}],
		[0.22, "lin", {"hip_turn": 0.0, "chest_turn": 0.2, "lift": 1.25, "spin": 3.6, "footR": Vector3(0.24, 0.5, 0.1), "hand": Vector3(0.44, 0.0, 0.46), "elbow": Vector3(0.7, -0.8, -0.3), "club": Vector2(0.9, 0.15), "gunarm": Vector2(0.0, 1.3)}],
		[0.32, "lin", {"hip_turn": 0.4, "chest_turn": 0.85, "lift": 1.25, "spin": TAU, "hand": Vector3(0.60, -0.04, 0.10), "elbow": Vector3(0.9, -0.5, -0.7), "club": Vector2(1.7, 0.1), "gunarm": Vector2(0.3, 1.0), "gun": Vector2(-0.9, 0.0)}],
		[0.5, "out", {"chest_turn": 0.95, "lift": 1.18, "hand": Vector3(0.62, 0.0, 0.0), "club": Vector2(2.0, 0.2)}]]},

	"j3": {"name": "Spike", "kind": "slam", "dmg": 46.0, "shove": 6.0, "ender": true, "hit": [0.28, 0.44], "slam": 0.43, "cancel": 0.74, "end": 1.25,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.2, "out", {"hip": Vector3(0.0, 0.78, 0.0), "hip_turn": 0.15, "chest_turn": 0.3, "lean": -0.5, "footR": Vector3(0.24, 0.46, -0.24), "footL": Vector3(0.22, 0.34, 0.2), "lift": 1.5, "nod": 0.35, "spin": 0.0,
			"hand": Vector3(0.06, 0.54, -0.18), "elbow": Vector3(1.0, 0.2, 0.2), "club": Vector2(0.1, 2.95), "gunarm": Vector2(-2.9, 0.35), "gun": Vector2(0.0, 1.1)}],
		[0.28, "lin", {"lean": -0.56, "lift": 1.52, "club": Vector2(0.05, 3.1)}],
		[0.43, "in", {"hip": Vector3(0.0, 0.34, 0.4), "hip_turn": -0.15, "chest_turn": -0.2, "lean": 0.85, "footR": Vector3(0.42, 0.0, -0.02), "footL": Vector3(0.34, 0.0, 0.8), "lift": 0.0, "adv": 0.35, "nod": -0.4,
			"hand": Vector3(0.0, -0.44, 0.58), "elbow": Vector3(0.8, -0.4, -0.5), "club": Vector2(0.0, -0.55), "gunarm": Vector2(0.9, 0.85), "gun": Vector2(-2.0, -0.6)}],
		[0.78, "out", {"hip": Vector3(0.0, 0.4, 0.42), "lean": 0.72}]]},

	# ---------------- guard ----------------
	"block_hit": {"name": "Blocked", "kind": "", "dmg": 0.0, "shove": 0.0, "cancel": 0.12, "end": 0.42,
		"next": {"l": "bash", "h": "heavy"}, "keys": [
		[0.05, "out", {"hip": Vector3(0.0, 0.5, -0.24), "hip_turn": 0.35, "chest_turn": 0.35, "lean": -0.12, "footR": Vector3(0.32, 0.0, -0.32), "footL": Vector3(0.28, 0.0, 0.22),
			"hand": Vector3(0.24, -0.06, 0.26), "elbow": Vector3(1.0, -0.4, -0.5), "club": Vector2(-1.1, 0.75), "nod": 0.15, "gunarm": Vector2(-0.5, 0.5), "gun": Vector2(0.4, 0.3)}],
		[0.26, "io", {"hip": Vector3(0.0, 0.57, -0.08), "chest_turn": 0.1, "lean": 0.14, "hand": Vector3(0.22, -0.12, 0.46), "club": Vector2(-1.45, 0.45), "nod": -0.1}]]},

	"guard_break": {"name": "Guard broken", "kind": "", "dmg": 0.0, "shove": 0.0, "cancel": 0.8, "end": 1.0,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.1, "out", {"hip": Vector3(0.05, 0.62, -0.34), "hip_turn": 0.3, "chest_turn": 0.9, "lean": -0.5, "roll": 0.2, "footR": Vector3(0.34, 0.0, -0.5), "footL": Vector3(0.26, 0.16, 0.06), "adv": -0.3,
			"hand": Vector3(0.66, 0.26, -0.10), "elbow": Vector3(1.0, -0.3, -0.4), "club": Vector2(2.3, 1.1), "nod": 0.4, "gunarm": Vector2(-1.2, 1.2), "gun": Vector2(-0.6, 0.8)}],
		[0.38, "io", {"hip": Vector3(-0.06, 0.46, -0.44), "chest_turn": 0.3, "lean": 0.5, "roll": -0.12, "footL": Vector3(0.28, 0.0, -0.1), "adv": -0.36, "hand": Vector3(0.44, -0.6, 0.1), "club": Vector2(0.8, -0.6), "nod": -0.4, "gunarm": Vector2(0.1, 0.4), "gun": Vector2(-0.2, -0.9)}],
		[0.68, "io", {"hip": Vector3(0.0, 0.5, -0.4), "lean": 0.42, "roll": 0.04, "nod": -0.2}]]},

	"parry_l": {"name": "Parry", "kind": "", "dmg": 0.0, "shove": 0.0, "cancel": 0.12, "end": 0.52,
		"next": {"l": "riposte", "h": "upper"}, "keys": [
		[0.07, "out", {"hip": Vector3(-0.05, 0.62, 0.1), "hip_turn": -0.35, "chest_turn": -0.7, "lean": 0.05, "roll": -0.14, "footL": Vector3(0.26, 0.0, 0.36),
			"hand": Vector3(-0.30, 0.16, 0.56), "elbow": Vector3(0.6, -0.8, 0.2), "club": Vector2(-1.1, 1.0), "gunarm": Vector2(0.2, 0.6)}],
		[0.26, "io", {"chest_turn": -0.8, "hand": Vector3(-0.42, 0.14, 0.42), "club": Vector2(-1.6, 0.8)}]]},

	"bash": {"name": "Guard bash", "kind": "ram", "dmg": 12.0, "shove": 12.0, "hit": [0.1, 0.24], "cancel": 0.34, "end": 0.74, "pause": "lunge",
		"next": {"l": "l2", "h": "upper"}, "keys": [
		[0.08, "out", {"hip": Vector3(0.0, 0.5, -0.06), "hip_turn": 0.3, "chest_turn": 0.35, "lean": 0.2, "footL": Vector3(0.24, 0.1, 0.4), "hand": Vector3(0.24, -0.16, 0.24), "elbow": Vector3(1.0, -0.4, -0.6), "club": Vector2(-1.4, 0.3), "nod": -0.1}],
		[0.18, "in", {"hip": Vector3(0.0, 0.5, 0.56), "hip_turn": -0.15, "chest_turn": -0.2, "lean": 0.44, "footL": Vector3(0.24, 0.0, 0.94), "footR": Vector3(0.3, 0.0, 0.14), "adv": 0.52, "hand": Vector3(0.06, 0.02, 0.74), "elbow": Vector3(1.0, -0.5, 0.0), "club": Vector2(-1.5, 0.15), "gunarm": Vector2(-0.9, 0.2), "gun": Vector2(0.3, 0.0)}],
		[0.36, "out", {"hip": Vector3(0.0, 0.52, 0.6), "adv": 0.54, "lean": 0.34}]]},

	"riposte": {"name": "Riposte", "kind": "thrust", "dmg": 52.0, "shove": 14.0, "ender": true, "hit": [0.17, 0.34], "cancel": 0.62, "end": 1.1,
		"next": {"l": "a3", "h": "heavy"}, "keys": [
		[0.14, "out", {"hip": Vector3(0.04, 0.54, 0.06), "hip_turn": 0.8, "chest_turn": 1.1, "lean": 0.06, "footR": Vector3(0.28, 0.0, -0.12), "footL": Vector3(0.2, 0.2, 0.46), "adv": 0.1, "roll": 0.0,
			"hand": Vector3(0.28, 0.26, -0.42), "elbow": Vector3(1.0, 0.3, -0.3), "club": Vector2(0.0, -0.12), "gunarm": Vector2(-1.5, 0.1), "gun": Vector2(0.0, 0.0)}],
		[0.25, "in", {"hip": Vector3(-0.03, 0.42, 1.0), "hip_turn": -0.5, "chest_turn": -0.85, "lean": 0.5, "footL": Vector3(0.24, 0.0, 1.48), "footR": Vector3(0.3, 0.0, 0.3), "adv": 0.95,
			"hand": Vector3(-0.10, 0.02, 0.86), "elbow": Vector3(1.0, -0.2, 0.1), "club": Vector2(0.0, 0.0), "gunarm": Vector2(1.3, 0.5), "gun": Vector2(-2.0, -0.5)}],
		[0.52, "out", {"hip": Vector3(-0.03, 0.44, 1.02), "adv": 0.97}],
		[0.72, "io", {"hip": Vector3(0.0, 0.52, 0.98), "chest_turn": 0.5, "lean": 0.2, "hand": Vector3(0.44, -0.24, 0.2), "club": Vector2(1.4, -0.2), "gunarm": Vector2(-0.2, 0.5)}]]},

	# The answer to a late dodge: low past them, and a full turn with the club out.
	"phantom": {"name": "Phantom cut", "kind": "spin", "dmg": 48.0, "shove": 10.0, "ender": true, "hit": [0.14, 0.42], "cancel": 0.62, "end": 1.1,
		"next": {"l": "a3", "h": "upper"}, "keys": [
		[0.12, "out", {"hip": Vector3(-0.1, 0.42, 0.2), "hip_turn": -0.5, "chest_turn": -0.9, "lean": 0.4, "roll": -0.2, "footR": Vector3(0.3, 0.1, 0.2), "footL": Vector3(0.3, 0.0, 0.36), "adv": 0.2,
			"hand": Vector3(-0.48, -0.20, 0.26), "elbow": Vector3(0.2, -1.0, 0.3), "club": Vector2(-2.1, 0.0), "gunarm": Vector2(-0.4, 0.5)}],
		[0.26, "lin", {"hip": Vector3(0.0, 0.42, 0.56), "hip_turn": 0.1, "chest_turn": 0.1, "lean": 0.34, "roll": 0.0, "footR": Vector3(0.34, 0.0, 0.8), "footL": Vector3(0.3, 0.12, 0.5), "adv": 0.54, "spin": 2.6,
			"hand": Vector3(0.40, -0.16, 0.52), "elbow": Vector3(0.7, -0.8, -0.3), "club": Vector2(0.7, 0.0), "gunarm": Vector2(0.0, 1.3)}],
		[0.42, "lin", {"hip": Vector3(0.08, 0.46, 0.76), "hip_turn": 0.5, "chest_turn": 0.95, "lean": 0.26, "footL": Vector3(0.3, 0.0, 0.94), "footR": Vector3(0.34, 0.0, 0.6), "adv": 0.72, "spin": TAU,
			"hand": Vector3(0.64, -0.10, 0.04), "elbow": Vector3(0.9, -0.5, -0.7), "club": Vector2(2.0, 0.15), "gunarm": Vector2(0.3, 1.0), "gun": Vector2(-0.9, 0.0)}],
		[0.66, "out", {"hip": Vector3(0.08, 0.52, 0.76), "chest_turn": 1.05, "club": Vector2(2.3, 0.3)}]]},

	"hurt": {"name": "Hit", "kind": "", "dmg": 0.0, "shove": 0.0, "cancel": 0.3, "end": 0.5,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.07, "out", {"hip": Vector3(0.04, 0.6, -0.2), "hip_turn": 0.2, "chest_turn": -0.5, "lean": -0.34, "roll": 0.2, "footR": Vector3(0.3, 0.0, -0.3), "footL": Vector3(0.26, 0.1, 0.14), "hand": Vector3(0.5, -0.3, 0.2), "club": Vector2(1.2, -0.3), "nod": 0.35, "gunarm": Vector2(-0.3, 0.8), "gun": Vector2(-0.3, -0.4)}],
		[0.28, "io", {"hip": Vector3(0.0, 0.56, -0.1), "chest_turn": 0.1, "lean": 0.3, "roll": 0.0, "footL": Vector3(0.24, 0.0, 0.18), "nod": -0.2}]]},

	# ---------------- finishers ----------------
	# Hooks the legs out, goes right up, and brings it down through the head.
	"fin_1": {"name": "SKULL HAMMER", "kind": "slam", "dmg": 60.0, "shove": 6.0, "hit": [0.2, 0.34], "beats": [0.5], "final": 1.0, "slam": 1.0, "cancel": 1.42, "end": 1.9,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.16, "out", {"hip": Vector3(-0.08, 0.44, 0.0), "hip_turn": -0.5, "chest_turn": -0.85, "lean": 0.4, "roll": -0.15, "footR": Vector3(0.34, 0.06, 0.1), "footL": Vector3(0.32, 0.0, 0.2),
			"hand": Vector3(-0.48, -0.48, 0.26), "elbow": Vector3(0.2, -1.0, 0.3), "club": Vector2(-1.8, -0.2), "gunarm": Vector2(-0.5, 0.7)}],
		[0.33, "lin", {"hip": Vector3(0.1, 0.46, 0.06), "hip_turn": 0.5, "chest_turn": 0.95, "lean": 0.3, "roll": 0.18, "footR": Vector3(0.34, 0.0, 0.06),
			"hand": Vector3(0.62, -0.40, 0.0), "elbow": Vector3(1.0, -0.4, -0.6), "club": Vector2(1.9, -0.1), "gunarm": Vector2(0.3, 1.1), "gun": Vector2(-0.9, 0.0)}],
		[0.62, "io", {"hip": Vector3(0.04, 0.8, 0.1), "hip_turn": 0.1, "chest_turn": 0.3, "lean": -0.5, "roll": 0.0, "footR": Vector3(0.26, 0.4, -0.14), "footL": Vector3(0.24, 0.24, 0.4), "lift": 0.9, "adv": 0.06, "nod": 0.3,
			"hand": Vector3(0.06, 0.56, -0.14), "elbow": Vector3(1.0, 0.2, 0.2), "club": Vector2(0.1, 2.9), "gunarm": Vector2(-2.8, 0.4), "gun": Vector2(0.0, 1.1)}],
		[0.84, "out", {"hip": Vector3(0.0, 0.82, 0.12), "lean": -0.6, "lift": 1.1, "club": Vector2(0.05, 3.2), "hand": Vector3(0.04, 0.58, -0.22)}],
		[1.0, "in", {"hip": Vector3(0.0, 0.34, 0.26), "hip_turn": -0.15, "chest_turn": -0.2, "lean": 0.9, "footR": Vector3(0.42, 0.0, -0.16), "footL": Vector3(0.36, 0.0, 0.62), "lift": 0.0, "adv": 0.18, "nod": -0.4,
			"hand": Vector3(0.0, -0.46, 0.56), "elbow": Vector3(0.8, -0.4, -0.5), "club": Vector2(0.0, -0.6), "gunarm": Vector2(0.9, 0.9), "gun": Vector2(-2.0, -0.6)}],
		[1.42, "out", {"hip": Vector3(0.0, 0.38, 0.26), "lean": 0.8}]]},

	# Scoops them up, turns right round, and bats them across the room.
	"fin_2": {"name": "HOME RUN", "kind": "launch", "dmg": 60.0, "shove": 30.0, "pop": 5.7, "hit": [0.22, 0.38], "final": 0.94, "cancel": 1.34, "end": 1.85,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.18, "out", {"hip": Vector3(0.06, 0.4, 0.0), "hip_turn": 0.55, "chest_turn": 0.9, "lean": 0.5, "roll": 0.18, "footR": Vector3(0.34, 0.0, -0.18), "footL": Vector3(0.28, 0.0, 0.36),
			"hand": Vector3(0.40, -0.62, -0.2), "elbow": Vector3(1.0, 0.0, -0.5), "club": Vector2(2.4, -0.5), "gunarm": Vector2(-0.85, 0.3), "gun": Vector2(-0.2, -0.9)}],
		[0.36, "lin", {"hip": Vector3(0.0, 0.78, 0.1), "hip_turn": -0.35, "chest_turn": -0.45, "lean": -0.28, "roll": 0.0, "footR": Vector3(0.26, 0.06, -0.06), "nod": -0.35,
			"hand": Vector3(0.02, 0.48, 0.34), "elbow": Vector3(1.0, 0.0, 0.2), "club": Vector2(-0.2, 1.6), "gunarm": Vector2(1.2, 0.5), "gun": Vector2(-2.4, -0.6)}],
		[0.56, "io", {"hip": Vector3(0.02, 0.56, 0.02), "hip_turn": 0.2, "chest_turn": 0.7, "lean": 0.1, "footR": Vector3(0.28, 0.14, 0.0), "footL": Vector3(0.24, 0.0, 0.1), "spin": -2.6, "nod": 0.0,
			"hand": Vector3(0.56, 0.04, -0.04), "elbow": Vector3(1.0, -0.2, -0.4), "club": Vector2(1.9, 0.6), "gunarm": Vector2(-0.4, 1.1), "gun": Vector2(-0.6, 0.0)}],
		[0.80, "lin", {"hip": Vector3(0.1, 0.52, -0.06), "hip_turn": 0.75, "chest_turn": 1.15, "lean": 0.02, "roll": 0.12, "footR": Vector3(0.34, 0.0, -0.3), "footL": Vector3(0.24, 0.16, 0.4), "spin": -6.0,
			"hand": Vector3(0.56, 0.02, -0.30), "club": Vector2(2.7, 0.5), "gunarm": Vector2(-1.3, 0.2)}],
		[0.94, "lin", {"hip": Vector3(0.0, 0.5, 0.2), "hip_turn": -0.05, "chest_turn": 0.0, "lean": 0.2, "roll": 0.0, "footL": Vector3(0.26, 0.0, 0.72), "spin": -TAU, "adv": 0.16,
			"hand": Vector3(0.14, 0.0, 0.72), "elbow": Vector3(0.8, -0.6, -0.4), "club": Vector2(0.1, 0.2), "gunarm": Vector2(0.1, 0.6)}],
		[1.04, "lin", {"hip": Vector3(-0.08, 0.54, 0.26), "hip_turn": -0.65, "chest_turn": -1.0, "lean": 0.16, "footR": Vector3(0.3, 0.04, 0.0), "adv": 0.18,
			"hand": Vector3(-0.40, 0.10, 0.36), "elbow": Vector3(0.4, -0.9, 0.2), "club": Vector2(-2.0, 0.6), "gunarm": Vector2(0.9, 0.8), "gun": Vector2(-1.2, 0.0)}],
		[1.34, "out", {"chest_turn": -1.1, "club": Vector2(-2.4, 0.9), "hand": Vector3(-0.44, 0.2, 0.26)}]]},

	# Three quick cuts, a breath, then straight through the middle, and a twist to take it out.
	"fin_3": {"name": "SHORT CIRCUIT", "kind": "cut", "dmg": 60.0, "shove": 2.0, "hit": [0.12, 0.62], "beats": [0.28, 0.44], "final": 0.98, "cancel": 1.5, "end": 1.95,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.11, "out", {"hip": Vector3(0.05, 0.6, 0.0), "hip_turn": 0.3, "chest_turn": 0.65, "lean": 0.1, "footL": Vector3(0.24, 0.0, 0.34), "hand": Vector3(0.44, 0.22, 0.1), "elbow": Vector3(1.0, -0.2, -0.5), "club": Vector2(1.4, 1.0), "gunarm": Vector2(-0.5, 0.3)}],
		[0.25, "lin", {"hip": Vector3(-0.05, 0.54, 0.06), "hip_turn": -0.3, "chest_turn": -0.75, "lean": 0.26, "hand": Vector3(-0.36, -0.40, 0.40), "elbow": Vector3(0.4, -0.9, 0.2), "club": Vector2(-1.5, -0.3), "gunarm": Vector2(0.3, 0.4)}],
		[0.41, "lin", {"hip": Vector3(0.06, 0.56, 0.06), "hip_turn": 0.35, "chest_turn": 0.8, "hand": Vector3(0.58, -0.02, 0.16), "elbow": Vector3(0.9, -0.5, -0.7), "club": Vector2(1.6, 0.1), "gunarm": Vector2(0.0, 0.7)}],
		[0.57, "lin", {"hip": Vector3(-0.05, 0.64, 0.08), "hip_turn": -0.35, "chest_turn": -0.7, "lean": 0.0, "hand": Vector3(-0.30, 0.36, 0.40), "elbow": Vector3(0.5, -0.7, 0.3), "club": Vector2(-1.3, 1.1), "gunarm": Vector2(0.5, 0.5)}],
		[0.84, "io", {"hip": Vector3(0.05, 0.5, -0.16), "hip_turn": 0.8, "chest_turn": 1.1, "lean": 0.1, "footR": Vector3(0.3, 0.0, -0.32), "footL": Vector3(0.2, 0.14, 0.24), "hand": Vector3(0.32, 0.08, -0.46), "elbow": Vector3(1.0, 0.2, -0.4), "club": Vector2(0.0, 0.0), "gunarm": Vector2(-1.5, 0.1), "gun": Vector2(0.0, 0.0)}],
		[0.98, "in", {"hip": Vector3(-0.03, 0.44, 0.4), "hip_turn": -0.5, "chest_turn": -0.85, "lean": 0.46, "footL": Vector3(0.24, 0.0, 0.84), "footR": Vector3(0.3, 0.0, -0.22), "adv": 0.3, "hand": Vector3(-0.10, 0.04, 0.86), "elbow": Vector3(1.0, -0.2, 0.1), "club": Vector2(0.0, 0.0), "gunarm": Vector2(1.2, 0.5), "gun": Vector2(-1.9, -0.5)}],
		[1.3, "out", {"hip": Vector3(-0.03, 0.44, 0.41), "hand": Vector3(-0.10, 0.04, 0.86)}],
		[1.46, "io", {"hip": Vector3(0.05, 0.56, 0.3), "hip_turn": 0.4, "chest_turn": 0.9, "lean": 0.04, "hand": Vector3(0.56, 0.0, 0.0), "club": Vector2(1.9, 0.5), "gunarm": Vector2(-0.2, 0.7)}]]},

	# Everything he has saved up: turns with the club overhead, then puts it through the floor.
	"overload": {"name": "OVERLOAD", "kind": "slam", "dmg": 60.0, "shove": 10.0, "ender": true, "hit": [0.66, 0.74], "slam": 0.72, "cancel": 1.15, "end": 1.6,
		"next": {"l": "l1", "h": "heavy"}, "keys": [
		[0.18, "out", {"hip": Vector3(0.0, 0.42, 0.0), "hip_turn": 0.4, "chest_turn": 0.9, "lean": 0.4, "footR": Vector3(0.36, 0.0, -0.12), "footL": Vector3(0.34, 0.0, 0.22),
			"hand": Vector3(0.56, -0.3, -0.1), "elbow": Vector3(1.0, -0.2, -0.5), "club": Vector2(2.2, 0.1), "gunarm": Vector2(-0.6, 0.8), "nod": -0.2}],
		[0.40, "lin", {"hip": Vector3(0.0, 0.72, 0.0), "hip_turn": 0.0, "chest_turn": 0.3, "lean": -0.1, "footR": Vector3(0.3, 0.2, 0.0), "footL": Vector3(0.28, 0.08, 0.14), "spin": -3.6, "lift": 0.35,
			"hand": Vector3(0.34, 0.46, 0.06), "elbow": Vector3(1.0, 0.0, 0.0), "club": Vector2(1.3, 0.8), "gunarm": Vector2(0.0, 1.4)}],
		[0.58, "out", {"hip": Vector3(0.0, 0.82, 0.0), "hip_turn": 0.1, "chest_turn": 0.2, "lean": -0.5, "footR": Vector3(0.26, 0.46, -0.16), "footL": Vector3(0.24, 0.3, 0.24), "spin": -TAU, "lift": 1.3, "nod": 0.3,
			"hand": Vector3(0.05, 0.57, -0.18), "elbow": Vector3(1.0, 0.2, 0.2), "club": Vector2(0.1, 2.9), "gunarm": Vector2(-2.8, 0.4), "gun": Vector2(0.0, 1.1)}],
		[0.72, "in", {"hip": Vector3(0.0, 0.34, 0.2), "hip_turn": -0.15, "chest_turn": -0.15, "lean": 0.9, "footR": Vector3(0.42, 0.0, -0.1), "footL": Vector3(0.36, 0.0, 0.56), "lift": 0.0, "nod": -0.4,
			"hand": Vector3(0.0, -0.46, 0.56), "elbow": Vector3(0.8, -0.4, -0.5), "club": Vector2(0.0, -0.6), "gunarm": Vector2(0.9, 0.9), "gun": Vector2(-2.0, -0.6)}],
		[1.15, "out", {"hip": Vector3(0.0, 0.38, 0.2), "lean": 0.78}]]},
}
