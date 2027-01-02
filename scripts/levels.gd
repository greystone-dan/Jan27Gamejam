extends RefCounted
# The demo's levels, in order. Each is a room for puzzle.gd (see there for posts, cleats, rings and
# so on) with two more things:
#  steps: what to do, one after another. "say" is shown at the top. A step is done when you are
#         "near" a place, have to "kill" everything it sent ("foes"), "plug" into a socket, take the
#         cable round a cleat ("fast"), have "live" circuits, or have a colour of switches "on" (with
#         "at" for the marker). Gates with a "step" open once that step is done.
#  items: switches and what they work, by colour. See works.gd.
#  mood:  the light. "spots" are big lamps [colour, strength, from, to, width], "lamps" small pools
#         [place, colour, strength, reach, flicker], "pit" the glow under the grates, and "mains"
#         how much of it all has power from which step on.
const ORDER := ["wake", "drop", "dark", "hold", "shift", "crossing", "round", "factory"]
const PAINT_LANE := Color(0.42, 0.33, 0.07)
const PAINT_RED := Color(0.34, 0.07, 0.04)
const PAINT_TEAL := Color(0.05, 0.24, 0.24)
const AMBER := Color(1.0, 0.56, 0.2)
const COLD := Color(0.24, 0.66, 0.85)
const WHITE := Color(0.85, 0.92, 1.0)
const RED := Color(1.0, 0.12, 0.05)
const GREEN := Color(0.3, 1.0, 0.6)

const ROOMS := {
	"wake": {
		"name": "Level 1: Wake up", "goal": "", "cable": 72.0, "loop": true,
		"loads": [Vector2(-5.5, 3.4)],
		"bulkheads": [Rect2(-19, -3.8, 23.5, 0.6), Rect2(7.5, -3.8, 11.5, 0.6), Rect2(-19, 5.4, 4, 0.6), Rect2(-12, 5.4, 31, 0.6)],
		"gates": [{"r": Rect2(4.5, -3.8, 3, 0.6), "step": 1}, {"r": Rect2(-15, 5.4, 3, 0.6), "step": 4}],
		"blocks": [Vector2(0.5, 10)], "plates": [Vector2(-5.5, 10)], "pad": Vector2(15, 11),
		# Top: a storeroom off to the west, a gatehouse at the door. Middle: a wall that splits the floor into
		# two lanes, so the gunner can be come at from either side. Bottom: the battery bay and the lift.
		"concrete": [["wall", Vector2(-11, -11), 90.0, {"long": 6.0, "high": 2.6}], ["pillar", Vector2(3.6, -4.8)], ["pillar", Vector2(8.4, -4.8)],
			["barrier", Vector2(8, -9.6), 90.0], ["fallen", Vector2(16.4, -12.4), 10.0], ["rubble", Vector2(-17.5, -12.5)],
			["wall", Vector2(-3.5, 1.1), 0.0, {"long": 7.0, "high": 2.4, "thick": 0.8}], ["pillar_broken", Vector2(9.5, 1.6)], ["pipe", Vector2(15.5, 2.6)], ["rubble", Vector2(18, -2)],
			["pillar_round", Vector2(3.5, 7.2)], ["pillar_round", Vector2(3.5, 12.8)], ["wall_broken", Vector2(-9.5, 13), 0.0], ["gantry", Vector2(15, 11), 0.0, {"long": 6.4}]],
		"loose": [["crate", Vector2(-16.5, -8)], ["crate", Vector2(-15.8, -8.3)], ["drum", Vector2(-12.6, -2)], ["drum", Vector2(-12, -2.5)], ["lump", Vector2(-1.5, -1.6)],
			["drum", Vector2(1.5, 4.2)], ["pipe", Vector2(-8, 4.4)], ["crate", Vector2(13, -11.5)], ["drum", Vector2(13.6, -11)]],
		"mends": [Vector2(-15, -10.5)],
		"covers": [["metal", Vector2(4.5, -9), Vector2(0.7, 3.0)], ["wood", Vector2(9.5, -6.2), Vector2(2.72, 0.5)],
			["concrete", Vector2(3.8, 0.9), Vector2(3.0, 0.7)], ["metal", Vector2(-10.5, 0.8), Vector2(0.7, 3.0)], ["wood", Vector2(-5, -1.6), Vector2(2.72, 0.5)],
			["concrete", Vector2(6.5, 10.2), Vector2(0.7, 2.5)], ["metal", Vector2(9.5, 12.4), Vector2(0.7, 2.5)]],
		"foes": [["barrel", Vector2(13, 0.5)], ["barrel", Vector2(7.8, 12.6)], ["barrel", Vector2(-14.8, 2.4)]],
		"steps": [
			{"say": "You run on the cable behind you. Walk to the light   (WASD)", "near": Vector2(2, -8)},
			{"say": "Rogue robots. Shoot them   (hold the right button, R reloads)", "kill": true, "foes": [["scrapper", Vector2(12, -9)], ["scrapper", Vector2(15, -6.5)]]},
			{"say": "The door is open. Go through", "near": Vector2(6, -1.8)},
			{"say": "Close work. Club them   (click the left button, or hold it, drag and let go for a heavy blow)", "kill": true, "foes": [["scrapper", Vector2(-1, 3.6)], ["scrapper", Vector2(-4, 3.4)], ["scrapper", Vector2(-7, -1.4)]]},
			{"say": "A gunner in cover. Throw the loop at it   (hold E, point, let go)   and hit what you caught", "kill": true, "foes": [["gunner", Vector2(-13, 0.5)]]},
			{"say": "Through the next door. Mind what your cable catches on", "near": Vector2(-13.5, 8)},
			{"say": "Walk into the battery and shove it onto the plate", "live": 1},
			{"say": "The lift has power, and they noticed. Get to it", "pad": true, "foes": [["gunner", Vector2(13, 9)], ["scrapper", Vector2(8, 8)], ["scrapper", Vector2(16, 7.5)]]}],
		"mood": {"grates": [Vector2(-14, -10), Vector2(14, 2), Vector2(-2, 6), Vector2(-18, 2)], "pit": Color(1.0, 0.3, 0.06), "mains": [0.55, 0.6, 0.6, 0.65, 0.65, 0.7, 0.7, 1.35],
			"spots": [[AMBER, 13.0, Vector3(4, 10, -15), Vector3(3, 0, -8), 26.0], [AMBER, 9.0, Vector3(12, 9, -12), Vector3(13, 0, -7), 22.0],
				[COLD, 9.0, Vector3(-3, 10, -6), Vector3(-3, 0, 1.5), 26.0], [RED, 9.0, Vector3(-18, 7, -2), Vector3(-12, 0, 1), 26.0],
				[AMBER, 12.0, Vector3(-5, 10, 16), Vector3(-4, 0, 10), 25.0]],
			"lamps": [[Vector3(6, 2.6, -3.0), AMBER, 2.2, 5.0, 3.0], [Vector3(-13.5, 2.6, 6.4), AMBER, 2.2, 5.0, 5.0], [Vector3(15, 2.8, 11), GREEN, 2.0, 5.0, -1.0], [Vector3(-15.5, 2.4, -10), AMBER, 1.8, 6.0, 4.0], [Vector3(-3.5, 2.8, 1.8), COLD, 1.6, 6.0, -2.0], [Vector3(-5.5, 2.8, 10), AMBER, 1.6, 5.0, -1.0]]}},
	"drop": {
		"name": "Level 2: The drop", "goal": "", "cable": 25.0,
		"loads": [Vector2(10, 3.4)],
		"gaps": [Rect2(-20, -5, 40, 5), Rect2(-20, 5.5, 40, 4)],
		"rings": [Vector2(-5, 1.6), Vector2(6, 10.8)], "sockets": [Vector2(1, 2.8)], "pad": Vector2(-13.5, 11.8),
		# Three decks over two drops. The middle one is narrow with no rail: anything knocked hard enough goes over.
		"concrete": [["pillar", Vector2(-8.6, -6)], ["pillar", Vector2(-1.4, -6)], ["wall", Vector2(6.5, -9.6), 0.0, {"long": 5.0, "high": 2.4}],
			["fallen", Vector2(-16, -11.5), 25.0], ["rubble", Vector2(16.5, -12)], ["barrier", Vector2(-11.5, -8.4)],
			["pillar_broken", Vector2(11.8, 4.6)], ["rubble", Vector2(-17.8, 4.4)],
			["gantry", Vector2(-13.5, 11.8), 0.0, {"long": 5.4}], ["barrier", Vector2(1.6, 13), 0.0, {"long": 2.4}], ["block", Vector2(10.5, 13)]],
		"loose": [["drum", Vector2(10.2, 0.9)], ["drum", Vector2(10.9, 1.2)], ["crate", Vector2(-6.4, 0.8)], ["crate", Vector2(-12, 4.6)], ["lump", Vector2(4, 4.8)],
			["drum", Vector2(-2, 10.4)], ["pipe", Vector2(8, 13)], ["crate", Vector2(-11.5, -11.5)], ["case", Vector2(13, -8)]],
		"mends": [Vector2(15.5, 1), Vector2(-17, 13)],
		"covers": [["concrete", Vector2(3, -8.5), Vector2(2.5, 0.7)], ["metal", Vector2(5.5, 2.7), Vector2(0.7, 3.0)], ["concrete", Vector2(-9, 2.7), Vector2(0.7, 2.5)], ["glass", Vector2(-2, 3.6), Vector2(3.0, 0.14)],
			["concrete", Vector2(0.5, 11.9), Vector2(0.7, 2.5)], ["metal", Vector2(-7, 12.3), Vector2(0.7, 2.2)]],
		"foes": [["barrel", Vector2(11.5, 1.6)], ["barrel", Vector2(-3.5, 12.5)]],
		"steps": [
			{"say": "The floor is gone. Throw the loop round the hook ring, then hold E to fly across", "near": Vector2(-5, 2.6), "r": 2.6},
			{"say": "Clear the ledge. Cover is C. A hard enough blow sends them over the edge", "kill": true, "more": 6.0, "foes": [["gunner", Vector2(8.5, 2.6)], ["scrapper", Vector2(-13, 3)], ["scrapper", Vector2(14, 3)]]},
			{"say": "Your cable is too short to go on. Walk over the socket to plug in", "plug": Vector2(1, 2.8), "more": 6.0},
			{"say": "One more jump. Loop the far ring and fly", "near": Vector2(6, 11.4), "r": 2.6, "foes": [["drone", Vector2(-2, 12)], ["drone", Vector2(13, 11)]]},
			{"say": "Clear the way to the lift", "kill": true, "foes": [["gunner", Vector2(-9.5, 11.6)], ["scrapper", Vector2(-4, 11)], ["scrapper", Vector2(14, 12)]]},
			{"say": "The lift has power", "pad": true}],
		"mood": {"grates": [Vector2(-10, -10), Vector2(10, -10), Vector2(14, 2), Vector2(-10, 10)], "pit": Color(0.05, 0.6, 0.8),
			# A pool of light at each place you jump from.
			"spots": [[COLD, 14.0, Vector3(-3, 12, -18), Vector3(-2, 0, -8), 28.0], [COLD, 12.0, Vector3(-9, 11, -6), Vector3(-5, 0, 2), 22.0],
				[WHITE, 8.0, Vector3(14, 10, -4), Vector3(8, 0, 2.5), 22.0], [COLD, 11.0, Vector3(8, 10, 3), Vector3(6, 0, 11), 22.0], [RED, 9.0, Vector3(-19, 7, 6), Vector3(-9, 0, 11.5), 24.0]],
			"lamps": [[Vector3(1, 2.2, 2.8), AMBER, 1.6, 4.0, -1.0], [Vector3(-13.5, 2.8, 11.8), GREEN, 2.0, 5.0, -1.0], [Vector3(-5, 2.6, -6), COLD, 2.0, 5.0, -1.0], [Vector3(6, 2.6, 5), COLD, 1.8, 5.0, 3.0]]}},
	"dark": {
		"name": "Level 3: Lights out", "goal": "", "cable": 74.0,
		"loads": [Vector2(5, 6)],
		"bulkheads": [Rect2(-19, 0, 13, 0.6), Rect2(-3, 0, 22, 0.6)],
		"gates": [{"r": Rect2(-6, 0, 3, 0.6), "by": [0]}],
		"cleats": [Vector2(6, -6), Vector2(-9, 7.6), Vector2(4, 7.6)], "pairs": [[1, 2]], "pad": Vector2(14.5, 11),
		# The top floor is a dead assembly line, the bottom a loader bay with columns he can be led into.
		"concrete": [["conveyor", Vector2(6.5, -11.8), 0.0, {"long": 6.0}], ["wall", Vector2(-11, -5), 90.0, {"long": 5.0, "high": 2.4}],
			["fallen", Vector2(-16.5, -12), -15.0], ["rubble", Vector2(17, -2)], ["pipe", Vector2(-15.5, -2.2)],
			["wall", Vector2(12, 2.6), 90.0, {"long": 4.0, "high": 2.4}], ["pillar", Vector2(-0.6, 10.2)], ["pillar", Vector2(13.4, 8.2)],
			["pillar_broken", Vector2(-16.5, 4)], ["rubble", Vector2(17.5, 7)], ["barrier", Vector2(7.5, 12.6)]],
		"loose": [["drum", Vector2(-9.6, -3)], ["crate", Vector2(-14.5, -6)], ["case", Vector2(11.5, -12)], ["crate", Vector2(1.5, -12)], ["drum", Vector2(14.5, 2)],
			["drum", Vector2(15.2, 2.6)], ["lump", Vector2(-1.5, 5)], ["pipe", Vector2(-12, 12.5)], ["lump", Vector2(5.5, 12.4)]],
		"mends": [Vector2(-14, -4), Vector2(16, 2)],
		"covers": [["concrete", Vector2(1, -5.5), Vector2(0.7, 2.5)], ["metal", Vector2(11, -7), Vector2(0.7, 3.0)], ["wood", Vector2(-6, -7.5), Vector2(2.72, 0.5)],
			["metal", Vector2(-2.5, 4), Vector2(3.0, 0.7)], ["concrete", Vector2(-3, 11), Vector2(3.0, 0.7)], ["pillar", Vector2(9.5, 9), Vector2(0.9, 0.9)], ["concrete", Vector2(-13.5, 5), Vector2(0.7, 2.5)]],
		"foes": [["barrel", Vector2(-14, 11)], ["barrel", Vector2(13, 4)]],
		"steps": [
			{"say": "The power is out. Tie your cable off at the floor cleat   (E)", "live": 1, "foes": [["scrapper", Vector2(13, -10)]]},
			{"say": "The lights woke them. Hold them off", "kill": true, "foes": [["scrapper", Vector2(-13, -8)], ["scrapper", Vector2(14, -4)], ["gunner", Vector2(-4.5, 3)]]},
			{"say": "Through the door, tie off at both cleats   (E)", "live": 3, "foes": [["scrapper", Vector2(1, 11.5)], ["drone", Vector2(8, 4)]]},
			{"say": "A loader. Dash aside when it charges, or trip it on a tight cable   (hold Z)", "kill": true, "foes": [["loader", Vector2(11, 6.5)], ["scrapper", Vector2(-14, 9)]]},
			{"say": "The lift has power", "pad": true}],
		"mood": {"grates": [Vector2(-14, 2), Vector2(-10, 2), Vector2(14, -10), Vector2(2, 10), Vector2(6, 10)], "pit": RED, "mains": [0.06, 0.5, 0.5, 0.5, 1.0],
			"spots": [[WHITE, 14.0, Vector3(3, 12, -17), Vector3(3, 0, -7), 30.0], [WHITE, 12.0, Vector3(-4, 10, -4), Vector3(-4.5, 0, 3), 24.0],
				[COLD, 12.0, Vector3(5, 11, 17), Vector3(3, 0, 8), 30.0], [WHITE, 10.0, Vector3(-16, 9, 2), Vector3(-9, 0, 8), 24.0]],
			"lamps": [[Vector3(14.5, 2.8, 11), GREEN, 2.0, 5.0, -1.0], [Vector3(12, 2.4, -2), WHITE, 2.0, 6.0, 4.0]]}},
	"hold": {
		"name": "Level 4: Hold the lift", "goal": "", "toys": true, "cable": 34.0,
		"loads": [Vector2(0, -4.5)],
		"sockets": [Vector2(0, 4)], "pad": Vector2(0, 7.5), "rings": [Vector2(-14, 1), Vector2(14, 0)], "cleats": [Vector2(-6, 9.5), Vector2(6, 9.5)],
		# A gantry over the lift and a broken ring of barriers round it, a walled side lane east and west,
		# and two dead assembly lines to fall back along from the north.
		"concrete": [["gantry", Vector2(0, 7.5), 0.0, {"long": 6.4}], ["barrier", Vector2(-3.4, 13), 0.0, {"long": 2.4}], ["barrier", Vector2(3.4, 13), 0.0, {"long": 2.4}],
			["wall", Vector2(-11, 7), 90.0, {"long": 4.4, "high": 2.4}], ["wall", Vector2(11.4, -1.6), 90.0, {"long": 4.4, "high": 2.4}],
			["conveyor", Vector2(-9, -10), 0.0, {"long": 6.0}], ["conveyor", Vector2(9, -10), 0.0, {"long": 6.0}],
			["pillar_broken", Vector2(-16, -9)], ["pillar_broken", Vector2(16.5, 7.5)], ["rubble", Vector2(-17.5, 12.5)], ["fallen", Vector2(17, -12.5), 200.0]],
		"loose": [["drum", Vector2(-12.5, 2.5)], ["drum", Vector2(-12, 3.2)], ["drum", Vector2(12.8, 2.5)], ["lump", Vector2(-2, -2)], ["lump", Vector2(2.5, -2.5)],
			["crate", Vector2(-13, 10)], ["crate", Vector2(13, 9)], ["pipe", Vector2(-6.5, 13)], ["pipe", Vector2(8, 11)], ["case", Vector2(0, -8)]],
		"mends": [Vector2(-13.5, 6), Vector2(13.5, -2)],
		"covers": [["concrete", Vector2(-4, 1.5), Vector2(3.0, 0.7)], ["metal", Vector2(4, 1.5), Vector2(3.0, 0.7)], ["concrete", Vector2(-7.5, 6), Vector2(0.7, 3.0)], ["wood", Vector2(5.8, 6), Vector2(0.5, 2.72)],
			["metal", Vector2(0, 11.5), Vector2(3.0, 0.7)], ["pillar", Vector2(-3, -5), Vector2(0.9, 0.9)], ["pillar", Vector2(4, -6), Vector2(0.9, 0.9)], ["wood", Vector2(12, -7), Vector2(2.72, 0.5)], ["glass", Vector2(-13, 7), Vector2(0.14, 3.0)]],
		"foes": [["barrel", Vector2(-10, 2)], ["barrel", Vector2(10, -1)], ["barrel", Vector2(-3, 9.5)], ["barrel", Vector2(3.5, 10)]],
		"steps": [
			{"say": "The last lift runs off your cable. Walk onto the socket beside it", "plug": Vector2(0, 4)},
			{"say": "It is charging. Hold them off", "kill": true, "foes": [["scrapper", Vector2(-15, -5)], ["scrapper", Vector2(15, -5)], ["scrapper", Vector2(-14, 11)], ["scrapper", Vector2(14, 11)]]},
			{"say": "Halfway. Gunners", "kill": true, "foes": [["gunner", Vector2(-13, -3)], ["gunner", Vector2(13, -4)], ["drone", Vector2(-8, -9)], ["drone", Vector2(8, -10)], ["scrapper", Vector2(16, 4)]]},
			{"say": "Nearly there. A loader, and everything else they have", "kill": true, "foes": [["loader", Vector2(0, -8)], ["scrapper", Vector2(-15, 2)], ["scrapper", Vector2(15, 2)], ["gunner", Vector2(-14, 11)]]},
			{"say": "The lift is up, and your winch lets out more cable. Go", "pad": true, "more": 16.0}],
		"mood": {"grates": [Vector2(-10, 2), Vector2(10, 2), Vector2(-2, -10), Vector2(2, -10)], "pit": RED, "mains": [0.5, 0.6, 0.7, 0.8, 1.2],
			"spots": [[GREEN, 9.0, Vector3(0, 12, 14), Vector3(0, 0, 6.5), 24.0], [RED, 13.0, Vector3(-20, 9, -10), Vector3(-10, 0, -3), 32.0], [RED, 13.0, Vector3(21, 9, -12), Vector3(11, 0, -3), 32.0],
				[COLD, 9.0, Vector3(-1, 11, -18), Vector3(0, 0, -7), 28.0], [AMBER, 8.0, Vector3(16, 9, 15), Vector3(11, 0, 9), 26.0]],
			"lamps": [[Vector3(-13, 2.4, 9), RED, 2.0, 6.0, 2.0], [Vector3(13, 2.4, -10), RED, 2.0, 6.0, 6.0]]}},
	"shift": {
		"name": "Level 5: Night shift", "goal": "", "cable": 92.0,
		"loads": [Vector2(5, 1.8)],
		"bulkheads": [Rect2(-19, -4, 6, 0.6), Rect2(-10, -4, 29, 0.6), Rect2(-19, 5, 31, 0.6), Rect2(15, 5, 4, 0.6)],
		"blocks": [Vector2(1, 9.5)], "sockets": [Vector2(-11.5, -2.2), Vector2(13.5, 7.0)], "pad": Vector2(15.5, 11.5),
		"items": [["crank", Vector2(7, -7.5), 1], ["door", Rect2(-13, -4, 3, 0.6), 1],
			["target", Vector2(-16.5, 2.5), 2], ["fence", Rect2(12, 5, 3, 0.6), 2],
			["button", Vector2(-4, 9.5), 4], ["reel", Vector2(-2, 2), 10.0]],
		# Three bands of a working hall: the dead assembly line, the machine floor, and the lift bay under its gantry.
		"concrete": [["conveyor", Vector2(-9, -11.4), 0.0, {"long": 5.0}], ["rubble", Vector2(-18, -9)],
			["pillar", Vector2(-0.8, -7.6)], ["pillar", Vector2(-15.2, -7.8)], ["fallen", Vector2(-16, -12), 20.0], ["rubble", Vector2(17.4, -5.4)],
			["plinth", Vector2(16.4, -12.4)], ["pillar_broken", Vector2(-17.6, -1.8)], ["pipe", Vector2(16.6, -2.6)], ["wall", Vector2(9.6, 1.6), 90.0, {"long": 3.0, "high": 2.4}],
			["rubble", Vector2(17.6, 3.6)], ["block", Vector2(-9.8, 1.2)], ["gantry", Vector2(15.5, 11.5), 0.0, {"long": 4.6}],
			["barrier", Vector2(-1.5, 4.0), 0.0, {"long": 2.0}], ["pillar", Vector2(-7, 12.8)], ["pillar", Vector2(4.6, 12.6)], ["pillar_broken", Vector2(-16.6, 6.8)], ["rubble", Vector2(17.4, 6.6)]],
		"loose": [["drum", Vector2(-13.5, -10)], ["crate", Vector2(1.5, -10)], ["case", Vector2(9.5, -12)], ["crate", Vector2(15.5, -9.5)], ["drum", Vector2(-3.5, -1.8)],
			["drum", Vector2(-2.7, -1.4)], ["lump", Vector2(6, -2)], ["crate", Vector2(-15, -0.5)], ["pipe", Vector2(-7, 7.4)], ["drum", Vector2(9.5, 13)],
			["crate", Vector2(-17.5, 11)]],
		"mends": [Vector2(16.8, -8.5), Vector2(-17.2, 12.6)],
		"covers": [["concrete", Vector2(3, -9.5), Vector2(0.7, 2.5)], ["wood", Vector2(12.5, -8), Vector2(2.72, 0.5)],
			["metal", Vector2(-6, -0.5), Vector2(0.7, 3.0)], ["concrete", Vector2(2.5, 1.5), Vector2(3.0, 0.7)], ["wood", Vector2(8, -0.5), Vector2(0.5, 2.72)],
			["concrete", Vector2(-14.5, 2.5), Vector2(0.7, 2.5)], ["metal", Vector2(7, 10), Vector2(0.7, 2.5)], ["concrete", Vector2(-2, 12), Vector2(2.5, 0.7)]],
		"foes": [["barrel", Vector2(11, -11)], ["barrel", Vector2(-9, 2.5)], ["barrel", Vector2(11, 12)]],
		"steps": [
			{"say": "The door is on a spring. Throw the loop on the crank (E), or walk up and press E", "on": 1, "at": Vector2(7, -7.5)},
			{"say": "It runs down by itself. Get through the door", "near": Vector2(-11.5, -2.2), "r": 1.0, "foes": [["scrapper", Vector2(14, -10)]]},
			{"say": "The night shift is still working. Clear the hall", "kill": true, "foes": [["scrapper", Vector2(-2, -2)], ["scrapper", Vector2(6, 3)], ["gunner", Vector2(13, 0)]]},
			{"say": "The fence would haul you home. Find its red eye and shoot it", "on": 2, "at": Vector2(-16.5, 2.5)},
			{"say": "The fence is off. Go through", "near": Vector2(13.5, 7.0), "r": 1.0, "foes": [["scrapper", Vector2(-14, 10)], ["gunner", Vector2(-11, 12)]]},
			{"say": "The lift wants weight on its button. Walk into the battery and shove it on", "on": 4, "at": Vector2(1, 9.5), "more": 12.0},
			{"say": "The lift is waking up, and so are they", "kill": true, "more": 12.0, "foes": [["loader", Vector2(-13, 11)], ["drone", Vector2(-4, 8)], ["drone", Vector2(6, 13)]]},
			{"say": "Get to the lift", "pad": true, "more": 16.0}],
		"mood": {"pit": Color(1.0, 0.4, 0.08), "mains": [0.6, 0.6, 0.8, 0.8, 0.9, 0.9, 1.2, 1.0],
			"spots": [[AMBER, 13.0, Vector3(6, 11, -16), Vector3(6, 0, -8), 28.0], [COLD, 9.0, Vector3(-14, 10, -12), Vector3(-11, 0, -5), 24.0],
				[WHITE, 9.0, Vector3(3, 11, -6), Vector3(1, 0, 1), 28.0], [RED, 8.0, Vector3(-19, 7, -1), Vector3(-14, 0, 2.5), 24.0],
				[AMBER, 11.0, Vector3(-6, 11, 17), Vector3(-4, 0, 9.5), 30.0], [GREEN, 7.0, Vector3(19, 9, 16), Vector3(14, 0, 10), 22.0]],
			"lamps": [[Vector3(-11.5, 2.8, -3.2), AMBER, 2.2, 5.0, 3.0], [Vector3(13.5, 2.8, 5.8), RED, 2.0, 5.0, 5.0], [Vector3(15.5, 2.8, 11.5), GREEN, 2.0, 5.0, -1.0],
				[Vector3(7, 3.2, -6.5), AMBER, 2.0, 6.0, -1.0], [Vector3(-16.5, 2.4, 2.5), RED, 1.6, 4.0, -1.0], [Vector3(-2, 2.6, 2), AMBER, 1.4, 5.0, 2.0], [Vector3(-1.5, 3.0, 9.5), WHITE, 2.0, 7.0, -1.0], [Vector3(-9, 3.0, -10), AMBER, 1.6, 6.0, 2.0], [Vector3(-10, 3.0, 1.5), COLD, 1.5, 7.0, -1.0], [Vector3(7, 3.0, 10), COLD, 1.4, 7.0, -1.0]]}},
	"crossing": {
		"name": "Level 6: The crossing", "goal": "", "cable": 88.0,
		"loads": [Vector2(3, 10.8)],
		"gaps": [Rect2(-20, -6, 40, 4), Rect2(-20, 3, 40, 6)],
		"cleats": [Vector2(9, 0.5)], "sockets": [Vector2(-5.5, -0.9), Vector2(-1.5, 10.3)], "pad": Vector2(13, 11.8), "light": true,
		"items": [["lever", Vector2(6, -8.5), 1], ["bridge", Rect2(-7, -6.2, 3, 4.4), 1],
			["cleat", Vector2(9, 0.5), 2], ["ferry", Vector2(-1.5, 4.5), 2, Vector2(0, 3)]],
		# Three decks over water: the store the lever is in, the stone middle deck, and the far deck under the lift's gantry.
		"concrete": [["pillar", Vector2(-13, -9.5)], ["wall", Vector2(-9.5, -12), 90.0, {"long": 3.0, "high": 2.4}], ["pillar_broken", Vector2(16.5, -8)],
			["fallen", Vector2(-16.5, -8), 25.0], ["rubble", Vector2(17.4, -12.4)], ["conveyor", Vector2(7.5, -12.4), 0.0, {"long": 4.0}],
			["pillar", Vector2(-11, 0.4)], ["block", Vector2(6, 1.6)], ["rubble", Vector2(17.6, 1.4)], ["pipe", Vector2(-17, -0.6)],
			["gantry", Vector2(13, 11.8), 0.0, {"long": 4.6}], ["pillar", Vector2(-10.5, 12.4)], ["pillar_broken", Vector2(-17, 10)],
			["barrier", Vector2(2, 13.2), 0.0, {"long": 2.4}], ["rubble", Vector2(17.6, 12.8)]],
		"loose": [["crate", Vector2(-7.5, -10)], ["drum", Vector2(2.5, -11.8)], ["case", Vector2(14, -7)], ["drum", Vector2(-9, 1.4)], ["crate", Vector2(-9.4, -0.6)],
			["lump", Vector2(5, -0.4)], ["drum", Vector2(12, -0.9)], ["pipe", Vector2(-8, 10)], ["crate", Vector2(8, 13)], ["drum", Vector2(-14.5, 13)]],
		"mends": [Vector2(-17, 1.6), Vector2(16.8, 9.6)],
		"covers": [["concrete", Vector2(1, -9), Vector2(0.7, 2.5)], ["metal", Vector2(11, -9), Vector2(3.0, 0.7)],
			["concrete", Vector2(-6.5, 0.5), Vector2(0.7, 2.5)], ["wood", Vector2(2.5, 0.5), Vector2(0.5, 2.72)], ["metal", Vector2(14, 1), Vector2(0.7, 2.5)],
			["concrete", Vector2(-6, 11.5), Vector2(3.0, 0.7)], ["metal", Vector2(5.5, 11.5), Vector2(0.7, 2.5)]],
		"foes": [["barrel", Vector2(13, -11)], ["barrel", Vector2(-14, 1)], ["barrel", Vector2(9, 12)]],
		"steps": [
			{"say": "The bridge is drawn back. Loop the lever (E), or walk up and press E", "on": 1, "at": Vector2(6, -8.5), "foes": [["scrapper", Vector2(15, -10)]]},
			{"say": "Cross the bridge", "near": Vector2(-5.5, -0.9), "r": 1.0, "foes": [["drone", Vector2(-2, 5)]]},
			{"say": "Clear the middle deck", "kill": true, "foes": [["scrapper", Vector2(14, -0.5)], ["scrapper", Vector2(-15, 0)]]},
			{"say": "The ferry has no power. Tie your cable to the cleat   (E beside it)", "on": 2, "at": Vector2(9, 0.5), "more": 8.0},
			{"say": "Step on the ferry and ride it over", "near": Vector2(-1.5, 10.3), "r": 1.28, "more": 8.0, "foes": [["drone", Vector2(8, 6)]]},
			{"say": "They hold the far deck. Take it", "kill": true, "more": 8.0, "foes": [["gunner", Vector2(-13, 12)], ["scrapper", Vector2(3, 12)], ["scrapper", Vector2(16, 11)]]},
			{"say": "The lift has power", "pad": true, "more": 16.0}],
		"mood": {"grates": [Vector2(14, -10), Vector2(-14, -10), Vector2(10, 2), Vector2(-10, 10)], "pit": Color(0.05, 0.6, 0.8),
			"spots": [[COLD, 13.0, Vector3(5, 12, -18), Vector3(4, 0, -8.5), 30.0], [WHITE, 9.0, Vector3(-9, 11, -8), Vector3(-5.5, 0, -2), 24.0],
				[COLD, 11.0, Vector3(13, 10, -5), Vector3(8, 0, 1), 26.0], [AMBER, 9.0, Vector3(-6, 10, 12), Vector3(-1.5, 0, 5), 24.0], [RED, 11.0, Vector3(-19, 8, 7), Vector3(-9, 0, 12), 30.0]],
			"lamps": [[Vector3(-5.5, 1.6, -1.6), AMBER, 1.6, 4.0, -1.0], [Vector3(-1.5, 1.4, 2.4), COLD, 1.6, 4.0, 4.0], [Vector3(13, 2.8, 11.8), GREEN, 2.0, 5.0, -1.0]]}},
	"round": {
		"name": "Level 7: The long way round", "goal": "", "cable": 70.0, "light": true,
		"loads": [Vector2(1.5, 5.5)],
		"bulkheads": [Rect2(-19, 3, 30, 0.6), Rect2(14, 3, 5, 0.6), Rect2(-9.6, 3.6, 0.6, 6.2), Rect2(-9.6, 13.2, 0.6, 0.8)],
		"posts": [Vector2(-13, -8), Vector2(-13, -1), Vector2(13, -8)], "sockets": [Vector2(12.5, 5.0)], "pad": Vector2(-14, 10.5),
		"items": [["post", Vector2(-13, -8), 6], ["far", Vector2(5, 0.5), 1, 30.0], ["latch", Rect2(11, 3, 3, 0.6), 1],
			["coil", Vector2(-1, 9), 2], ["latch", Rect2(-9.6, 9.8, 0.6, 3.4), 2]],
		# A long yard of broken roof supports to walk the cable round, and a walled pen below the spring doors.
		"concrete": [["pillar", Vector2(-4, -11)], ["pillar", Vector2(4.5, -11)], ["pillar_broken", Vector2(-2.5, -4)], ["wall", Vector2(-17.4, -11), 90.0, {"long": 3.0, "high": 2.4}],
			["fallen", Vector2(-7.5, -2), 30.0], ["rubble", Vector2(17.5, -12)], ["block", Vector2(17, -4)], ["pipe", Vector2(-17.6, -3)],
			["conveyor", Vector2(-2, 1.6), 0.0, {"long": 4.0}], ["pillar", Vector2(0.5, 12.8)], ["pillar_broken", Vector2(8, 12.6)], ["rubble", Vector2(17.6, 12.6)],
			["rubble", Vector2(-18, 13)], ["gantry", Vector2(-14, 10.5), 0.0, {"long": 4.6}], ["barrier", Vector2(9, 5.4), 90.0, {"long": 2.4}]],
		"loose": [["drum", Vector2(-8.5, -10.5)], ["crate", Vector2(-6.5, -4.4)], ["case", Vector2(10, -11)], ["crate", Vector2(15.5, -5)], ["lump", Vector2(2.5, -5)],
			["drum", Vector2(16.5, 1)], ["crate", Vector2(-2, 5)], ["drum", Vector2(7, 7.5)], ["pipe", Vector2(-4, 10)], ["lump", Vector2(-16.5, 6)]],
		"mends": [Vector2(17, 13), Vector2(-17.4, 1)],
		"covers": [["concrete", Vector2(-5, -7), Vector2(3.0, 0.7)], ["metal", Vector2(0, -2), Vector2(0.7, 3.0)], ["wood", Vector2(8, -5), Vector2(2.72, 0.5)],
			["concrete", Vector2(4, 8), Vector2(0.7, 2.5)], ["metal", Vector2(12, 9.5), Vector2(3.0, 0.7)], ["concrete", Vector2(-5, 7), Vector2(2.5, 0.7)]],
		"foes": [["barrel", Vector2(14, -2)], ["barrel", Vector2(-4, 12)], ["barrel", Vector2(15, 7)]],
		"steps": [
			{"say": "The door opens on 30 m of cable. Take the long way, round the far posts", "on": 1, "at": Vector2(-13, -8), "foes": [["scrapper", Vector2(-15, 1)], ["scrapper", Vector2(15, -11)]]},
			{"say": "The door stays open now. Go through", "near": Vector2(12.5, 5.0), "r": 1.0, "more": 6.0},
			{"say": "Clear them out", "kill": true, "more": 10.0, "foes": [["scrapper", Vector2(15, 12)], ["scrapper", Vector2(-6, 11)], ["gunner", Vector2(-3, 6)]]},
			{"say": "Drag your cable across the round contact", "on": 2, "at": Vector2(-1, 9), "more": 14.0},
			{"say": "What was behind that door?", "kill": true, "more": 14.0, "foes": [["loader", Vector2(-15, 11)], ["gunner", Vector2(-13, 6)], ["drone", Vector2(2, 12)]]},
			{"say": "The lift has power", "pad": true, "more": 20.0}],
		"mood": {"grates": [Vector2(-6, -6), Vector2(-2, -6), Vector2(10, 10), Vector2(14, 10), Vector2(14, -6)], "pit": RED, "mains": [0.6, 0.6, 0.7, 0.7, 0.7, 1.0, 1.0],
			"spots": [[RED, 11.0, Vector3(-18, 9, -14), Vector3(-12, 0, -6), 30.0], [WHITE, 10.0, Vector3(5, 11, -10), Vector3(5, 0, 0.5), 26.0],
				[AMBER, 11.0, Vector3(13, 11, -4), Vector3(10, 0, 5), 24.0], [COLD, 11.0, Vector3(0, 11, 18), Vector3(0, 0, 9), 30.0], [GREEN, 8.0, Vector3(-20, 9, 13), Vector3(-14, 0, 10.5), 24.0]],
			"lamps": [[Vector3(12.5, 2.8, 3.8), AMBER, 2.2, 5.0, 3.0], [Vector3(5, 2.4, 0.5), WHITE, 1.4, 4.0, -1.0], [Vector3(-14, 2.8, 10.5), GREEN, 2.0, 5.0, -1.0]]}},
	"factory": {
		"name": "Level 8: The factory", "goal": "", "cable": 55.0,
		"loads": [Vector2(7, -23), Vector2(29, -12)],
		# 80 x 60 m: a home hub, four wings off it and side rooms off those. North is up.
		"half": Vector2(40, 30), "home": Vector2(-6, -4), "base": Vector2(-6, -5.35),
		"floors": [
			Rect2(-10, -7, 20, 14), # home
			Rect2(-16, -28, 32, 13), Rect2(20, -14, 18, 22), Rect2(-38, -14, 18, 22), Rect2(-14, 15, 28, 13), # assembly, foundry, stores, dock
			Rect2(20, -28, 14, 9), Rect2(-34, 14, 12, 11), Rect2(22, 14, 13, 10), # paint bay, workshop, control room
			Rect2(-3, -15, 6, 8), Rect2(10, -3, 10, 6), Rect2(-20, -3, 10, 6), Rect2(-3, 7, 6, 8), # the four halls off home
			Rect2(16, -26, 4, 5), Rect2(-32, 8, 5, 6), Rect2(14, 18, 8, 5), Rect2(26, 8, 5, 6), # to the side rooms
			Rect2(-30, -24, 14, 5), Rect2(-30, -19, 5, 5)], # the way round from assembly to stores
		"gaps": [Rect2(19.5, -7, 19, 4)],
		"gates": [{"r": Rect2(-30, -15, 5, 1), "step": 6}, {"r": Rect2(-32, 13, 5, 1), "step": 6},
			{"r": Rect2(26, 8, 5, 1), "step": 11}, {"r": Rect2(-3, 8, 6, 1), "step": 11}],
		"cleats": [Vector2(8, -24), Vector2(-33, -9), Vector2(32, -11), Vector2(-6, 17.5), Vector2(6, 17.5)],
		# The doorway of every hall has a socket wide enough that walking through plugs you in.
		"sockets": [Vector2(0, -11), Vector2(-18.5, 0), Vector2(15, 0), Vector2(0, 12)], "snap": 3.0, "pad": Vector2(0, 24), "light": true, "board": Vector2(-8.4, -6.4),
		"mends": [Vector2(25, -24), Vector2(29, -24), Vector2(-30, 21), Vector2(-26, 21), Vector2(26, 21), Vector2(31, 19)],
		"items": [["crank", Vector2(-8, 3.5), 1], ["door", Rect2(-16, -3, 1, 6), 1],
			["lever", Vector2(33, -0.5), 3], ["bridge", Rect2(26.5, -7.2, 4, 4.4), 3],
			["reel", Vector2(-28, 20), 8.0], ["reel", Vector2(29, 20), 8.0]],
		# What each hall is for: lines in assembly, stacks in stores, plant in the foundry, crates round the dock,
		# a bench in the workshop and desks in the control room. The control room's switch lights the place up.
		"concrete": [["conveyor", Vector2(-7.5, -17.6), 0.0, {"long": 5.0}], ["conveyor", Vector2(8, -17.6), 0.0, {"long": 5.0}], ["plinth", Vector2(-15, -20)],
			["pipe", Vector2(-2, -27.2)], ["block", Vector2(14.6, -17)],
			["blocks", Vector2(-36.6, -6), 90.0, {"long": 2.4}], ["block", Vector2(-36.8, 1.5), 90.0, {"long": 2.2}], ["block", Vector2(-21.4, -6.5), 90.0, {"long": 2.2}],
			["plinth", Vector2(36.5, 0.2)], ["pipe", Vector2(21.4, 4.5), 90.0], ["pipe", Vector2(36.8, 2.5), 90.0], ["block", Vector2(22, -10), 90.0, {"long": 2.0}],
			["blocks", Vector2(-12.6, 20), 90.0, {"long": 2.4}], ["block", Vector2(12.8, 21), 90.0, {"long": 2.4}],
			["block", Vector2(-32.5, 22.5), 0.0, {"long": 2.6}], ["plinth", Vector2(-23.5, 15.5)],
			["barrier", Vector2(24.5, 22.6), 0.0, {"long": 2.4}]],
		"loose": [["crate", Vector2(-35.4, -10)], ["crate", Vector2(-35.3, -1.6)], ["crate", Vector2(-35.6, -2.6)], ["case", Vector2(-27, 6.6)], ["crate", Vector2(-21.5, -9)], ["drum", Vector2(-21.3, 6)],
			["pipe", Vector2(-6, -16.2)], ["lump", Vector2(6, -27)], ["case", Vector2(-10.5, -27)], ["drum", Vector2(12.6, -27.2)],
			["drum", Vector2(36.5, -8)], ["drum", Vector2(36.6, -9)], ["lump", Vector2(22, 1.5)],
			["drum", Vector2(22, -27)], ["drum", Vector2(22.9, -27.1)], ["drum", Vector2(22.2, -26)], ["drum", Vector2(33, -20.4)], ["drum", Vector2(32.2, -20.2)],
			["crate", Vector2(-12.8, 23.5)], ["crate", Vector2(12.8, 24)], ["pipe", Vector2(-12, 16.4)],
			["case", Vector2(-33, 24)], ["pipe", Vector2(-24, 23.6)], ["crate", Vector2(23.5, 15.5)]],
		"floodlights": Vector2(23.4, 21.5),
		"covers": [
			# home
			["concrete", Vector2(3, -2.5), Vector2(2.5, 0.7)],
			# conveyor lines down the assembly hall
			["metal", Vector2(-9, -22), Vector2(3.0, 0.7)], ["metal", Vector2(-3, -22), Vector2(3.0, 0.7)], ["metal", Vector2(4, -20), Vector2(3.0, 0.7)],
			["concrete", Vector2(11, -20), Vector2(3.0, 0.7)], ["pillar", Vector2(-12, -19), Vector2(0.9, 0.9)], ["pillar", Vector2(12, -25), Vector2(0.9, 0.9)], ["glass", Vector2(3, -25.5), Vector2(0.14, 3.0)],
			# stores: rows of shelving
			["wood", Vector2(-33, -3), Vector2(0.5, 2.72)], ["wood", Vector2(-29, -3), Vector2(0.5, 2.72)], ["wood", Vector2(-25, -3), Vector2(0.5, 2.72)],
			["wood", Vector2(-29, 3.5), Vector2(0.5, 2.72)], ["wood", Vector2(-33, 3.5), Vector2(0.5, 2.72)], ["metal", Vector2(-27, -10), Vector2(0.7, 3.0)],
			# foundry
			["concrete", Vector2(25, 4), Vector2(3.0, 0.7)], ["concrete", Vector2(31, 2), Vector2(0.7, 2.5)], ["metal", Vector2(25, -10), Vector2(3.0, 0.7)], ["pillar", Vector2(34, -8.5), Vector2(0.9, 0.9)],
			# loading dock
			["concrete", Vector2(-7, 20), Vector2(3.0, 0.7)], ["concrete", Vector2(7, 20), Vector2(3.0, 0.7)], ["metal", Vector2(-3.5, 23.5), Vector2(0.7, 2.5)], ["wood", Vector2(8, 25), Vector2(2.72, 0.5)],
			# side rooms
			["metal", Vector2(26, -23), Vector2(0.7, 3.0)], ["wood", Vector2(-28, 17), Vector2(2.72, 0.5)], ["metal", Vector2(27, 19), Vector2(0.7, 2.5)]],
		"foes": [["barrel", Vector2(-13, -25)], ["barrel", Vector2(13, -17)], ["barrel", Vector2(-35, 5)], ["barrel", Vector2(-23, -12)],
			["barrel", Vector2(35, 5)], ["barrel", Vector2(-11, 25)], ["barrel", Vector2(11, 17)]],
		"steps": [
			{"say": "The factory is dead. Three breakers, then the lift. Start north: the assembly hall", "near": Vector2(0, -16.5), "r": 3.0},
			{"say": "They are still building down here. Clear the hall", "kill": true, "foes": [["scrapper", Vector2(-13, -23)], ["scrapper", Vector2(13, -22)], ["gunner", Vector2(-6, -26)]]},
			{"say": "Breaker one. Walk your cable round it, or press E beside it to tie it", "fast": 0},
			{"say": "West is shut. Its door runs off the crank at home: walk up to it and press E", "on": 1, "at": Vector2(-8, 3.5), "foes": [["drone", Vector2(0, -2)]]},
			{"say": "Get through before it drops", "near": Vector2(-22.5, 0), "r": 2.5},
			{"say": "Stores. They were waiting", "kill": true, "more": 4.0, "foes": [["scrapper", Vector2(-35, -12)], ["scrapper", Vector2(-23, 5)], ["gunner", Vector2(-31, 0.5)], ["drone", Vector2(-30, -8)]]},
			{"say": "Breaker two, at the back of the stores", "fast": 1, "more": 4.0},
			{"say": "Doors north and south are open. Breaker three is east, in the foundry", "near": Vector2(23, 0), "r": 3.0, "more": 10.0},
			{"say": "The floor is a furnace. A lever runs the bridge out: walk up to it and press E", "on": 3, "at": Vector2(33, -0.5), "more": 10.0, "foes": [["gunner", Vector2(35, -10)], ["scrapper", Vector2(23, 6)]]},
			{"say": "Cross", "near": Vector2(28.5, -9), "more": 10.0},
			{"say": "Clear the casting floor", "kill": true, "more": 10.0, "foes": [["scrapper", Vector2(22, -12)], ["scrapper", Vector2(36, -12)], ["drone", Vector2(27, -12)]]},
			{"say": "Breaker three", "fast": 2, "more": 14.0},
			{"say": "All three are live. The dock door is open: south of home", "near": Vector2(0, 18), "r": 3.0, "more": 20.0},
			{"say": "The Foreman has the lift. Take it apart", "kill": true, "more": 20.0, "foes": [["boss", Vector2(1, 24)]]},
			{"say": "The lift has power", "pad": true, "more": 24.0}],
		"mood": {"pit": Color(1.0, 0.3, 0.05), "mains": [1.0, 1.0, 1.0, 1.1, 1.1, 1.1, 1.1, 1.2, 1.2, 1.2, 1.2, 1.2, 1.35, 1.35, 1.35],
			"paint": [
				# yellow lanes from home into the halls, bay lines round the dock and stores, red round the furnace, spills in the paint bay
				[Rect2(-2.6, -15, 0.16, 8), PAINT_LANE], [Rect2(2.44, -15, 0.16, 8), PAINT_LANE], [Rect2(-2.6, 7, 0.16, 8), PAINT_LANE], [Rect2(2.44, 7, 0.16, 8), PAINT_LANE],
				[Rect2(-20, -2.6, 10, 0.16), PAINT_LANE], [Rect2(-20, 2.44, 10, 0.16), PAINT_LANE], [Rect2(10, -2.6, 10, 0.16), PAINT_LANE], [Rect2(10, 2.44, 10, 0.16), PAINT_LANE],
				[Rect2(-15, -24.6, 30, 0.16), PAINT_LANE], [Rect2(-15, -18.9, 30, 0.16), PAINT_LANE],
				[Rect2(-35.4, -12, 0.16, 18), PAINT_LANE], [Rect2(-31.1, -8, 0.16, 14), PAINT_LANE], [Rect2(-23.2, -8, 0.16, 14), PAINT_LANE],
				[Rect2(-10, 17, 20, 0.2), PAINT_LANE], [Rect2(-10, 27, 20, 0.2), PAINT_LANE], [Rect2(-10, 17, 0.2, 10), PAINT_LANE], [Rect2(9.8, 17, 0.2, 10), PAINT_LANE],
				[Rect2(20.5, -7.8, 5.6, 0.34), PAINT_RED], [Rect2(31, -7.8, 6.5, 0.34), PAINT_RED], [Rect2(20.5, -2.9, 5.6, 0.34), PAINT_RED], [Rect2(31, -2.9, 6.5, 0.34), PAINT_RED],
				[Rect2(23, -25.6, 1.4, 1.1), PAINT_RED], [Rect2(29.5, -22.4, 1.8, 0.9), PAINT_TEAL], [Rect2(31, -26, 0.9, 1.6), PAINT_LANE], [Rect2(22.5, -21.5, 1.2, 1.5), PAINT_TEAL]],
			"signs": [["ASSEMBLY", Vector2(0, -4.6), Vector2.UP], ["STORES", Vector2(-6.8, 0.4), Vector2.LEFT], ["FOUNDRY", Vector2(5.6, 0.4), Vector2.RIGHT],
				["LIFT", Vector2(0, 4.6), Vector2.DOWN], ["PAINT", Vector2(13, -23.5), Vector2.RIGHT], ["WORKSHOP", Vector2(-29.5, 5.6), Vector2.DOWN], ["CONTROL", Vector2(28.5, 5.6), Vector2.DOWN]],
			"props": [
				# broken columns, heaps of what came down, and dead assembly lines
				["pillar_broken", Vector2(-12, -6), 0.0, Vector2(1.2, 1.2)], ["rubble", Vector2(-36, -2), 0.0], ["rubble", Vector2(13, -27), 40.0], ["rubble", Vector2(36.5, -1), 0.0], ["rubble", Vector2(-12.5, 16.5), 70.0],
				["pillar_broken", Vector2(22, -12), 0.0, Vector2(1.2, 1.2)], ["fallen", Vector2(-35, 6.4), 8.0], ["slab_cracked", Vector2(12, 17), 10.0], ["gantry", Vector2(0, 26), 0.0],
				["great_pillar", Vector2(8.2, 5.2), 0.0, Vector2(3.0, 3.0), {"high": 2.7, "wide": 2.4}],
				["door_frame", Vector2(0, -7), 0.0, Vector2.ZERO, {"gap": 6.0}], ["door_frame", Vector2(0, 7), 0.0, Vector2.ZERO, {"gap": 6.0}], ["door_frame", Vector2(-10, 0), 90.0, Vector2.ZERO, {"gap": 6.0}], ["door_frame", Vector2(10, 0), 90.0, Vector2.ZERO, {"gap": 6.0}],
				["Prop_Computer", Vector2(4, -6.3), 0.0, Vector2(1.0, 1.0)], ["Prop_Computer", Vector2(5, -6.3), 0.0, Vector2(1.0, 1.0)], ["Prop_Chest", Vector2(-3, -6.3), 0.0, Vector2(1.5, 1.1)],
				["Prop_Crate3", Vector2(8.8, -6), 8.0, Vector2(1.2, 1.2)], ["Prop_Cable_3", Vector2(-4, -1), 60.0], ["Prop_Cable_1", Vector2(1, -11), 10.0], ["Prop_Vent_Big", Vector2(0, 2), 0.0],
				["pillar", Vector2(-14.5, -26.5), 0.0, Vector2(1.2, 1.2)], ["pillar", Vector2(14.5, -26.5), 0.0, Vector2(1.2, 1.2)],
				["Prop_Computer", Vector2(-1, -27.3), 0.0, Vector2(1.0, 1.0)], ["Prop_Computer", Vector2(0, -27.3), 0.0, Vector2(1.0, 1.0)], ["Prop_Computer", Vector2(1, -27.3), 0.0, Vector2(1.0, 1.0)],
				["Prop_Crate3", Vector2(-36.5, -12.5), 5.0, Vector2(1.2, 1.2)], ["Prop_Crate4", Vector2(-35.2, -12.6), -6.0, Vector2(1.2, 1.2)], ["Prop_Crate3", Vector2(-36.6, 6.5), 12.0, Vector2(1.2, 1.2)], ["Prop_Crate4", Vector2(-21.5, -12.5), 3.0, Vector2(1.2, 1.2)],
				["pillar", Vector2(36.5, -12.5), 0.0, Vector2(1.2, 1.2)], ["pillar", Vector2(36.5, 6.5), 0.0, Vector2(1.2, 1.2)],
				["Prop_Crate3", Vector2(-12.5, 26.5), 9.0, Vector2(1.2, 1.2)], ["Prop_Crate4", Vector2(-11.2, 26.6), -4.0, Vector2(1.2, 1.2)], ["Prop_Crate3", Vector2(12.5, 26.5), 14.0, Vector2(1.2, 1.2)], ["Prop_Cable_3", Vector2(3, 22), 100.0],
				["Prop_Computer", Vector2(32, 15), 0.0, Vector2(1.0, 1.0)], ["Prop_Computer", Vector2(33, 15), 0.0, Vector2(1.0, 1.0)], ["Prop_Chest", Vector2(-32, 15.5), 0.0, Vector2(1.5, 1.1)], ["Prop_Crate3", Vector2(32, -26.5), 7.0, Vector2(1.2, 1.2)]],
			"spots": [[AMBER, 11.0, Vector3(1, 11, -9), Vector3(-3, 0, -3), 32.0], [COLD, 13.0, Vector3(4, 12, -31), Vector3(2, 0, -22), 34.0],
				[COLD, 12.0, Vector3(-36, 11, -14), Vector3(-30, 0, -4), 30.0], [RED, 12.0, Vector3(36, 10, -17), Vector3(29, 0, -9), 34.0],
				[WHITE, 11.0, Vector3(-6, 12, 14), Vector3(0, 0, 22), 32.0]],
			"lamps": [
				[Vector3(5, 2.8, -6.4), AMBER, 3.2, 8.4, -1.0], [Vector3(-9, 2.6, 5), AMBER, 2.9, 8.4, 4.0], [Vector3(7, 2.8, 4), WHITE, 2.2, 9.6, -2.0],
				[Vector3(0, 2.6, -11), WHITE, 2.5, 7.2, 3.0], [Vector3(15, 2.6, 0), AMBER, 2.5, 7.2, -2.0], [Vector3(-15, 2.6, 0), AMBER, 2.5, 7.2, 5.0], [Vector3(0, 2.6, 11), COLD, 2.5, 7.2, -2.0],
				[Vector3(-11, 2.8, -23), WHITE, 3.2, 10.8, -2.0], [Vector3(11, 2.8, -23), WHITE, 3.2, 10.8, 2.0], [Vector3(8, 2.2, -24), AMBER, 2.9, 4.8, -1.0],
				[Vector3(-31, 2.8, 0), WHITE, 2.9, 10.8, 6.0], [Vector3(-25, 2.8, -10), WHITE, 2.5, 9.6, -2.0], [Vector3(-33, 2.2, -9), AMBER, 2.9, 4.8, -1.0],
				[Vector3(24, 2.8, 5), AMBER, 2.9, 9.6, -2.0], [Vector3(32, 2.2, -11), AMBER, 2.9, 4.8, -1.0],
				[Vector3(-23, 2.6, -21.5), RED, 2.2, 7.2, -1.0], [Vector3(-27.5, 2.6, 11), RED, 1.8, 6.0, -1.0], [Vector3(28.5, 2.6, 11), RED, 1.8, 6.0, -1.0], [Vector3(18, 2.6, -23.5), WHITE, 1.8, 6.0, 4.0], [Vector3(18, 2.6, 20.5), WHITE, 1.8, 6.0, -2.0],
				[Vector3(27, 2.8, -24), GREEN, 2.5, 9.6, -2.0], [Vector3(-28, 2.8, 19), AMBER, 2.5, 9.6, 3.0], [Vector3(29, 2.8, 18), COLD, 2.5, 9.6, -2.0],
				[Vector3(-9, 2.8, 24), AMBER, 2.9, 10.8, -2.0], [Vector3(9, 2.8, 24), AMBER, 2.9, 10.8, 2.0], [Vector3(0, 3.0, 24), GREEN, 3.6, 6.0, -1.0]]}}}
