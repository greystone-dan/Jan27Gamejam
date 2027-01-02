# A plain room to try the rope in: posts to clip to, a little cover, loose things to throw, a few robots.
const ROOM := {
	"name": "Rope room", "goal": "", "cable": 60.0, "light": true, "home": Vector2(0, 0),
	"posts": [Vector2(-6, 2), Vector2(6, 2), Vector2(0, -6)],
	"covers": [["concrete", Vector2(-11, 7), Vector2(3.0, 0.7)], ["concrete", Vector2(11, -6), Vector2(0.7, 3.0)], ["pillar", Vector2(9, 8), Vector2(0.9, 0.9)]],
	"foes": []}
# Who is in the room, put back when they are all down.
const FOES := [["scrapper", Vector2(-9, -3)], ["scrapper", Vector2(9, -2)], ["loader", Vector2(1, 10)], ["gunner", Vector2(12, 8)]]
# Things to grab, pull and throw.
const THINGS := [["crate", Vector2(-3, 3)], ["drum", Vector2(3, 3.5)], ["crate", Vector2(-2, -3.5)], ["block", Vector2(2.5, -3)],
	["lump", Vector2(-8, 4)], ["pipe", Vector2(4, -1)], ["drum", Vector2(7, 5)], ["case", Vector2(-4, 6)], ["bottle", Vector2(5, 6.5)], ["block", Vector2(-5, -5)]]
