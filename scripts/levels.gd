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
const ORDER := ["wake", "drop", "dark", "hold", "shift", "crossing", "round"]
const AMBER := Color(1.0, 0.56, 0.2)
const COLD := Color(0.24, 0.66, 0.85)
const WHITE := Color(0.85, 0.92, 1.0)
const RED := Color(1.0, 0.12, 0.05)
const GREEN := Color(0.3, 1.0, 0.6)

const ROOMS := {
	"wake": {
		"name": "Level 1: Wake up", "goal": "", "cable": 72.0, "loop": true,
		"bulkheads": [Rect2(-19, -3.8, 23.5, 0.6), Rect2(7.5, -3.8, 11.5, 0.6), Rect2(-19, 5.4, 4, 0.6), Rect2(-12, 5.4, 31, 0.6)],
		"gates": [{"r": Rect2(4.5, -3.8, 3, 0.6), "step": 1}, {"r": Rect2(-15, 5.4, 3, 0.6), "step": 4}],
		"blocks": [Vector2(0.5, 10)], "plates": [Vector2(-5.5, 10)], "pad": Vector2(15, 11),
		"covers": [["metal", Vector2(4.5, -9), Vector2(0.7, 3.0)], ["wood", Vector2(9.5, -6.2), Vector2(2.72, 0.5)],
			["concrete", Vector2(1.5, 1.2), Vector2(3.0, 0.7)], ["metal", Vector2(-10.5, 0.8), Vector2(0.7, 3.0)], ["wood", Vector2(-5, -1.6), Vector2(2.72, 0.5)],
			["concrete", Vector2(6.5, 10.2), Vector2(0.7, 2.5)], ["metal", Vector2(11.5, 12), Vector2(0.7, 2.5)]],
		"foes": [["barrel", Vector2(14, 2)], ["barrel", Vector2(9, 12)]],
		"steps": [
			{"say": "You run on the cable behind you. Walk to the light   (WASD)", "near": Vector2(2, -8)},
			{"say": "Rogue robots. Shoot them   (hold the right button, R reloads)", "kill": true, "foes": [["scrapper", Vector2(12, -9)], ["scrapper", Vector2(15, -6.5)]]},
			{"say": "The door is open. Go through", "near": Vector2(6, -1.8)},
			{"say": "Close work. Club them   (click the left button, or hold it, drag and let go for a heavy blow)", "kill": true, "foes": [["scrapper", Vector2(-1, 3)], ["scrapper", Vector2(-4, 1)], ["scrapper", Vector2(-7, 3)]]},
			{"say": "A gunner in cover. Throw the loop at it   (hold E, point, let go)   and hit what you caught", "kill": true, "foes": [["gunner", Vector2(-13, 0.5)]]},
			{"say": "Through the next door. Mind what your cable catches on", "near": Vector2(-13.5, 8)},
			{"say": "Stand past the plate, throw the loop round the battery, then hold E to drag it onto the plate", "live": 1},
			{"say": "The lift has power, and they noticed. Get to it", "pad": true, "foes": [["gunner", Vector2(13, 9)], ["scrapper", Vector2(8, 8)], ["scrapper", Vector2(16, 7.5)]]}],
		"mood": {"pit": Color(1.0, 0.3, 0.06),
			"spots": [[AMBER, 13.0, Vector3(4, 10, -15), Vector3(3, 0, -8), 26.0], [AMBER, 9.0, Vector3(12, 9, -12), Vector3(13, 0, -7), 22.0],
				[COLD, 9.0, Vector3(-3, 10, -6), Vector3(-3, 0, 1.5), 26.0], [RED, 9.0, Vector3(-18, 7, -2), Vector3(-12, 0, 1), 26.0],
				[AMBER, 12.0, Vector3(-5, 10, 16), Vector3(-4, 0, 10), 25.0]],
			"lamps": [[Vector3(6, 2.6, -3.0), AMBER, 2.2, 5.0, 3.0], [Vector3(-13.5, 2.6, 6.4), AMBER, 2.2, 5.0, 5.0], [Vector3(15, 2.8, 11), GREEN, 2.0, 5.0, -1.0]]}},
	"drop": {
		"name": "Level 2: The drop", "goal": "", "cable": 25.0,
		"gaps": [Rect2(-20, -5, 40, 5), Rect2(-20, 5.5, 40, 4)],
		"rings": [Vector2(-5, 1.6), Vector2(6, 10.8)], "sockets": [Vector2(1, 2.8)], "pad": Vector2(-13.5, 11.8),
		"covers": [["concrete", Vector2(3, -8.5), Vector2(2.5, 0.7)], ["metal", Vector2(5.5, 2.7), Vector2(0.7, 3.0)], ["concrete", Vector2(-9, 2.7), Vector2(0.7, 2.5)], ["glass", Vector2(-2, 3.6), Vector2(3.0, 0.14)],
			["concrete", Vector2(0.5, 11.9), Vector2(0.7, 2.5)], ["metal", Vector2(-7, 12.3), Vector2(0.7, 2.2)]],
		"foes": [["barrel", Vector2(11.5, 1.6)], ["barrel", Vector2(-3.5, 12.5)]],
		"steps": [
			{"say": "The floor is gone. Throw the loop round the hook ring, then hold E to fly across", "near": Vector2(-5, 2.6), "r": 2.6},
			{"say": "Clear the ledge. Cover is C", "kill": true, "foes": [["gunner", Vector2(8.5, 2.6)], ["scrapper", Vector2(-13, 3)], ["scrapper", Vector2(14, 3)]]},
			{"say": "Your cable is too short to go on. Plug in at the socket   (E beside it)", "plug": Vector2(1, 2.8)},
			{"say": "One more jump. Loop the far ring and fly", "near": Vector2(6, 11.4), "r": 2.6, "foes": [["drone", Vector2(-2, 12)], ["drone", Vector2(13, 11)]]},
			{"say": "Clear the way to the lift", "kill": true, "foes": [["gunner", Vector2(-9.5, 11.6)], ["scrapper", Vector2(-4, 11)], ["scrapper", Vector2(14, 12)]]},
			{"say": "The lift has power", "pad": true}],
		"mood": {"pit": Color(0.05, 0.6, 0.8),
			"spots": [[COLD, 14.0, Vector3(-3, 12, -18), Vector3(-2, 0, -8), 28.0], [COLD, 12.0, Vector3(-9, 11, -6), Vector3(-5, 0, 2), 22.0],
				[WHITE, 8.0, Vector3(14, 10, -4), Vector3(8, 0, 2.5), 22.0], [COLD, 11.0, Vector3(8, 10, 3), Vector3(6, 0, 11), 22.0], [RED, 9.0, Vector3(-19, 7, 6), Vector3(-9, 0, 11.5), 24.0]],
			"lamps": [[Vector3(1, 2.2, 2.8), AMBER, 1.6, 4.0, -1.0], [Vector3(-13.5, 2.8, 11.8), GREEN, 2.0, 5.0, -1.0]]}},
	"dark": {
		"name": "Level 3: Lights out", "goal": "", "cable": 74.0,
		"bulkheads": [Rect2(-19, 0, 13, 0.6), Rect2(-3, 0, 22, 0.6)],
		"gates": [{"r": Rect2(-6, 0, 3, 0.6), "by": [0]}],
		"cleats": [Vector2(6, -6), Vector2(-9, 7.6), Vector2(4, 7.6)], "pairs": [[1, 2]], "pad": Vector2(14.5, 11),
		"covers": [["concrete", Vector2(1, -5.5), Vector2(0.7, 2.5)], ["metal", Vector2(11, -7), Vector2(0.7, 3.0)], ["wood", Vector2(-6, -7.5), Vector2(2.72, 0.5)],
			["metal", Vector2(-2.5, 4), Vector2(3.0, 0.7)], ["concrete", Vector2(-3, 11), Vector2(3.0, 0.7)], ["pillar", Vector2(9.5, 9), Vector2(0.9, 0.9)], ["concrete", Vector2(-13.5, 5), Vector2(0.7, 2.5)]],
		"foes": [["barrel", Vector2(-14, 11)], ["barrel", Vector2(13, 4)]],
		"steps": [
			{"say": "The power is out. Take your cable round the back of the floor cleat", "fast": 0, "foes": [["scrapper", Vector2(13, -10)]]},
			{"say": "Now send power down the cable   (G)", "live": 1},
			{"say": "The lights woke them. Hold them off", "kill": true, "foes": [["scrapper", Vector2(-13, -8)], ["scrapper", Vector2(14, -4)], ["gunner", Vector2(-4.5, 3)]]},
			{"say": "Take the cable round both cleats through the door, then power it   (G)", "live": 3, "foes": [["scrapper", Vector2(1, 11.5)], ["drone", Vector2(8, 4)]]},
			{"say": "A loader. Dash aside when it charges, or trip it on a tight cable   (hold Z)", "kill": true, "foes": [["loader", Vector2(11, 6.5)], ["scrapper", Vector2(-14, 9)]]},
			{"say": "The lift has power", "pad": true}],
		"mood": {"pit": RED, "mains": [0.06, 0.06, 0.5, 0.5, 1.0],
			"spots": [[WHITE, 14.0, Vector3(3, 12, -17), Vector3(3, 0, -7), 30.0], [WHITE, 12.0, Vector3(-4, 10, -4), Vector3(-4.5, 0, 3), 24.0],
				[COLD, 12.0, Vector3(5, 11, 17), Vector3(3, 0, 8), 30.0], [WHITE, 10.0, Vector3(-16, 9, 2), Vector3(-9, 0, 8), 24.0]],
			"lamps": [[Vector3(14.5, 2.8, 11), GREEN, 2.0, 5.0, -1.0], [Vector3(12, 2.4, -2), WHITE, 2.0, 6.0, 4.0]]}},
	"hold": {
		"name": "Level 4: Hold the lift", "goal": "", "toys": true, "cable": 34.0,
		"sockets": [Vector2(0, 4)], "pad": Vector2(0, 7.5), "rings": [Vector2(-14, 1), Vector2(14, 0)], "cleats": [Vector2(-6, 9.5), Vector2(6, 9.5)],
		"covers": [["concrete", Vector2(-4, 1.5), Vector2(3.0, 0.7)], ["metal", Vector2(4, 1.5), Vector2(3.0, 0.7)], ["concrete", Vector2(-7.5, 6), Vector2(0.7, 3.0)], ["wood", Vector2(5.8, 6), Vector2(0.5, 2.72)],
			["metal", Vector2(0, 11.5), Vector2(3.0, 0.7)], ["pillar", Vector2(-3, -5), Vector2(0.9, 0.9)], ["pillar", Vector2(4, -6), Vector2(0.9, 0.9)], ["wood", Vector2(12, -7), Vector2(2.72, 0.5)], ["glass", Vector2(-13, 7), Vector2(0.14, 3.0)]],
		"foes": [["barrel", Vector2(-10, 2)], ["barrel", Vector2(10, -1)], ["barrel", Vector2(-3, 9.5)], ["barrel", Vector2(3.5, 10)]],
		"steps": [
			{"say": "The last lift runs off your cable. Plug in beside it   (E)", "plug": Vector2(0, 4)},
			{"say": "It is charging. Hold them off", "kill": true, "foes": [["scrapper", Vector2(-15, -5)], ["scrapper", Vector2(15, -5)], ["scrapper", Vector2(-14, 11)], ["scrapper", Vector2(14, 11)]]},
			{"say": "Halfway. Gunners", "kill": true, "foes": [["gunner", Vector2(-13, -3)], ["gunner", Vector2(13, -4)], ["drone", Vector2(-8, -9)], ["drone", Vector2(8, -10)], ["scrapper", Vector2(16, 4)]]},
			{"say": "Nearly there. A loader, and everything else they have", "kill": true, "foes": [["loader", Vector2(0, -8)], ["scrapper", Vector2(-15, 2)], ["scrapper", Vector2(15, 2)], ["gunner", Vector2(-14, 11)]]},
			{"say": "The lift is up, and your winch lets out more cable. Go", "pad": true, "more": 16.0}],
		"mood": {"pit": RED, "mains": [0.5, 0.6, 0.7, 0.8, 1.2],
			"spots": [[GREEN, 9.0, Vector3(0, 12, 14), Vector3(0, 0, 6.5), 24.0], [RED, 13.0, Vector3(-20, 9, -10), Vector3(-10, 0, -3), 32.0], [RED, 13.0, Vector3(21, 9, -12), Vector3(11, 0, -3), 32.0],
				[COLD, 9.0, Vector3(-1, 11, -18), Vector3(0, 0, -7), 28.0], [AMBER, 8.0, Vector3(16, 9, 15), Vector3(11, 0, 9), 26.0]],
			"lamps": [[Vector3(-13, 2.4, 9), RED, 2.0, 6.0, 2.0], [Vector3(13, 2.4, -10), RED, 2.0, 6.0, 6.0]]}},
	"shift": {
		"name": "Level 5: Night shift", "goal": "", "cable": 92.0,
		"bulkheads": [Rect2(-19, -4, 6, 0.6), Rect2(-10, -4, 29, 0.6), Rect2(-19, 5, 31, 0.6), Rect2(15, 5, 4, 0.6)],
		"blocks": [Vector2(1, 9.5)], "sockets": [Vector2(-7, -1.8), Vector2(13.5, 8.5)], "pad": Vector2(15.5, 11.5),
		"items": [["crank", Vector2(7, -7.5), 1], ["door", Rect2(-13, -4, 3, 0.6), 1],
			["target", Vector2(-16.5, 2.5), 2], ["fence", Rect2(12, 5, 3, 0.6), 2],
			["button", Vector2(-4, 9.5), 4], ["reel", Vector2(-2, 2), 10.0]],
		"covers": [["concrete", Vector2(3, -9.5), Vector2(0.7, 2.5)], ["wood", Vector2(12.5, -8), Vector2(2.72, 0.5)],
			["metal", Vector2(-6, -0.5), Vector2(0.7, 3.0)], ["concrete", Vector2(2.5, 1.5), Vector2(3.0, 0.7)], ["wood", Vector2(8, -0.5), Vector2(0.5, 2.72)],
			["concrete", Vector2(-14.5, 2.5), Vector2(0.7, 2.5)], ["metal", Vector2(7, 10), Vector2(0.7, 2.5)], ["concrete", Vector2(-2, 12), Vector2(2.5, 0.7)]],
		"foes": [["barrel", Vector2(11, -11)], ["barrel", Vector2(-9, 2.5)], ["barrel", Vector2(11, 12)]],
		"steps": [
			{"say": "The shift door is on a spring. Throw the loop on the crank (hold E), then hold E to wind it", "on": 1, "at": Vector2(7, -7.5)},
			{"say": "It runs down by itself. Get through the door", "near": Vector2(-11.5, -2), "foes": [["scrapper", Vector2(14, -10)]]},
			{"say": "Plug in at the socket, so you start from here if you are hauled back   (E)", "plug": Vector2(-7, -1.8)},
			{"say": "The night shift is still working. Clear the hall", "kill": true, "foes": [["scrapper", Vector2(-2, -2)], ["scrapper", Vector2(6, 3)], ["gunner", Vector2(13, 0)]]},
			{"say": "The fence would haul you home. Find its red eye and shoot it", "on": 2, "at": Vector2(-16.5, 2.5)},
			{"say": "The fence is off. Go through", "near": Vector2(13.5, 7.5), "foes": [["scrapper", Vector2(-14, 10)], ["gunner", Vector2(-11, 12)]]},
			{"say": "Plug in again   (E)", "plug": Vector2(13.5, 8.5)},
			{"say": "The lift wants weight on its button. Loop the battery (E), then hold Q to drag it on", "on": 4, "at": Vector2(1, 9.5), "more": 12.0},
			{"say": "The lift is waking up, and so are they", "kill": true, "more": 12.0, "foes": [["loader", Vector2(-13, 11)], ["drone", Vector2(-4, 8)], ["drone", Vector2(6, 13)]]},
			{"say": "Get to the lift", "pad": true, "more": 16.0}],
		"mood": {"pit": Color(1.0, 0.4, 0.08), "mains": [0.6, 0.6, 0.6, 0.8, 0.8, 0.9, 0.9, 0.9, 1.2, 1.0],
			"spots": [[AMBER, 13.0, Vector3(6, 11, -16), Vector3(6, 0, -8), 28.0], [COLD, 9.0, Vector3(-14, 10, -12), Vector3(-11, 0, -5), 24.0],
				[WHITE, 9.0, Vector3(3, 11, -6), Vector3(1, 0, 1), 28.0], [RED, 8.0, Vector3(-19, 7, -1), Vector3(-14, 0, 2.5), 24.0],
				[AMBER, 11.0, Vector3(-6, 11, 17), Vector3(-4, 0, 9.5), 30.0], [GREEN, 7.0, Vector3(19, 9, 16), Vector3(14, 0, 10), 22.0]],
			"lamps": [[Vector3(-11.5, 2.8, -3.2), AMBER, 2.2, 5.0, 3.0], [Vector3(13.5, 2.8, 5.8), RED, 2.0, 5.0, 5.0], [Vector3(15.5, 2.8, 11.5), GREEN, 2.0, 5.0, -1.0],
				[Vector3(7, 3.2, -6.5), AMBER, 2.0, 6.0, -1.0], [Vector3(-16.5, 2.4, 2.5), RED, 1.6, 4.0, -1.0], [Vector3(-2, 2.6, 2), AMBER, 1.4, 5.0, 2.0], [Vector3(-1.5, 3.0, 9.5), WHITE, 2.0, 7.0, -1.0]]}},
	"crossing": {
		"name": "Level 6: The crossing", "goal": "", "cable": 88.0,
		"gaps": [Rect2(-20, -6, 40, 4), Rect2(-20, 3, 40, 6)],
		"cleats": [Vector2(9, 0.5)], "sockets": [Vector2(-11, 0.8), Vector2(-1.5, 11.2)], "pad": Vector2(13, 11.8), "light": true,
		"items": [["lever", Vector2(6, -8.5), 1], ["bridge", Rect2(-7, -6.2, 3, 4.4), 1],
			["cleat", Vector2(9, 0.5), 2], ["ferry", Vector2(-1.5, 4.5), 2, Vector2(0, 3)]],
		"covers": [["concrete", Vector2(1, -9), Vector2(0.7, 2.5)], ["metal", Vector2(11, -9), Vector2(3.0, 0.7)],
			["concrete", Vector2(-6.5, 0.5), Vector2(0.7, 2.5)], ["wood", Vector2(2.5, 0.5), Vector2(0.5, 2.72)], ["metal", Vector2(14, 1), Vector2(0.7, 2.5)],
			["concrete", Vector2(-6, 11.5), Vector2(3.0, 0.7)], ["metal", Vector2(5.5, 11.5), Vector2(0.7, 2.5)]],
		"foes": [["barrel", Vector2(13, -11)], ["barrel", Vector2(-14, 1)], ["barrel", Vector2(9, 12)]],
		"steps": [
			{"say": "The bridge is drawn back. Loop the lever and hold E to pull it", "on": 1, "at": Vector2(6, -8.5), "foes": [["scrapper", Vector2(15, -10)]]},
			{"say": "Cross the bridge", "near": Vector2(-5.5, -0.5), "foes": [["drone", Vector2(-2, 5)]]},
			{"say": "Clear the middle deck", "kill": true, "foes": [["scrapper", Vector2(14, -0.5)], ["scrapper", Vector2(-15, 0)], ["gunner", Vector2(6, 11)]]},
			{"say": "Plug in at the socket. A fall brings you back here now   (E beside it)", "plug": Vector2(-11, 0.8)},
			{"say": "The ferry has no power. Take your cable round the back of the cleat, then send power down it (G)", "on": 2, "at": Vector2(9, 0.5), "more": 8.0},
			{"say": "Step on the ferry and ride it over", "near": Vector2(-1.5, 10.5), "more": 8.0, "foes": [["drone", Vector2(-12, 6)], ["drone", Vector2(8, 6)]]},
			{"say": "Plug in again before you go on   (E)", "plug": Vector2(-1.5, 11.2), "more": 8.0},
			{"say": "They hold the far deck. Take it", "kill": true, "more": 8.0, "foes": [["gunner", Vector2(-13, 12)], ["scrapper", Vector2(3, 12)], ["scrapper", Vector2(-9, 10.5)], ["scrapper", Vector2(16, 11)]]},
			{"say": "The lift has power", "pad": true, "more": 16.0}],
		"mood": {"pit": Color(0.05, 0.6, 0.8),
			"spots": [[COLD, 13.0, Vector3(5, 12, -18), Vector3(4, 0, -8.5), 30.0], [WHITE, 9.0, Vector3(-9, 11, -8), Vector3(-5.5, 0, -2), 24.0],
				[COLD, 11.0, Vector3(13, 10, -5), Vector3(8, 0, 1), 26.0], [AMBER, 9.0, Vector3(-6, 10, 12), Vector3(-1.5, 0, 5), 24.0], [RED, 11.0, Vector3(-19, 8, 7), Vector3(-9, 0, 12), 30.0]],
			"lamps": [[Vector3(-5.5, 1.6, -1.6), AMBER, 1.6, 4.0, -1.0], [Vector3(-1.5, 1.4, 2.4), COLD, 1.6, 4.0, 4.0], [Vector3(13, 2.8, 11.8), GREEN, 2.0, 5.0, -1.0]]}},
	"round": {
		"name": "Level 7: The long way round", "goal": "", "cable": 70.0, "light": true,
		"bulkheads": [Rect2(-19, 3, 27, 0.6), Rect2(11, 3, 8, 0.6), Rect2(-9.6, 3.6, 0.6, 6.2), Rect2(-9.6, 13.2, 0.6, 0.8)],
		"posts": [Vector2(-13, -8), Vector2(-13, -1), Vector2(13, -8)], "sockets": [Vector2(13, 5.5)], "pad": Vector2(-14, 10.5),
		"items": [["post", Vector2(-13, -8), 6], ["far", Vector2(5, 0.5), 1, 30.0], ["latch", Rect2(8, 3, 3, 0.6), 1],
			["coil", Vector2(-1, 9), 2], ["latch", Rect2(-9.6, 9.8, 0.6, 3.4), 2]],
		"covers": [["concrete", Vector2(-5, -7), Vector2(3.0, 0.7)], ["metal", Vector2(0, -2), Vector2(0.7, 3.0)], ["wood", Vector2(8, -5), Vector2(2.72, 0.5)],
			["concrete", Vector2(4, 8), Vector2(0.7, 2.5)], ["metal", Vector2(12, 9.5), Vector2(3.0, 0.7)], ["concrete", Vector2(-5, 7), Vector2(2.5, 0.7)]],
		"foes": [["barrel", Vector2(14, -2)], ["barrel", Vector2(-4, 12)], ["barrel", Vector2(15, 7)]],
		"steps": [
			{"say": "The door opens on 30 m of cable. Take the long way, round the far posts", "on": 1, "at": Vector2(-13, -8), "foes": [["scrapper", Vector2(-15, 1)], ["scrapper", Vector2(15, -11)]]},
			{"say": "The door stays open now. Go through", "near": Vector2(9.5, 5.5), "more": 6.0},
			{"say": "Plug in at the socket   (E)", "plug": Vector2(13, 5.5), "more": 10.0},
			{"say": "Clear them out", "kill": true, "more": 10.0, "foes": [["scrapper", Vector2(15, 12)], ["scrapper", Vector2(-6, 11)], ["gunner", Vector2(-3, 6)]]},
			{"say": "Drag your cable across the round contact, then power it   (G)", "on": 2, "at": Vector2(-1, 9), "more": 14.0},
			{"say": "What was behind that door?", "kill": true, "more": 14.0, "foes": [["loader", Vector2(-15, 11)], ["gunner", Vector2(-13, 6)], ["drone", Vector2(2, 12)]]},
			{"say": "The lift has power", "pad": true, "more": 20.0}],
		"mood": {"pit": RED, "mains": [0.6, 0.6, 0.7, 0.7, 0.7, 1.0, 1.0],
			"spots": [[RED, 11.0, Vector3(-18, 9, -14), Vector3(-12, 0, -6), 30.0], [WHITE, 10.0, Vector3(5, 11, -10), Vector3(5, 0, 0.5), 26.0],
				[AMBER, 11.0, Vector3(13, 11, -4), Vector3(10, 0, 5), 24.0], [COLD, 11.0, Vector3(0, 11, 18), Vector3(0, 0, 9), 30.0], [GREEN, 8.0, Vector3(-20, 9, 13), Vector3(-14, 0, 10.5), 24.0]],
			"lamps": [[Vector3(9.5, 2.8, 3.8), AMBER, 2.2, 5.0, 3.0], [Vector3(5, 2.4, 0.5), WHITE, 1.4, 4.0, -1.0], [Vector3(-14, 2.8, 10.5), GREEN, 2.0, 5.0, -1.0]]}}}
