extends "res://tools/film/combat.gd"
# Smoke and what goes through it. Uses the combat film's stage, with smoke standing in the room.
func _initialize() -> void:
	SHOTS.merge({
		"cuts": ["SWIPES", "arena", 5.0, 0.6, [], [[0.3, "whip"], [0.75, "whip"], [1.25, "whip"], [1.7, "whip"], [2.9, "whip"], [3.3, "whip"]], {"fog": [[1.2, 0.0], [2.3, 1.0], [2.3, -0.8], [0.6, 1.4], [0.6, -1.5], [3.2, 0.2], [1.6, 2.2], [1.5, -2.0]]}],
		"heavy": ["HEAVY HIT", "hold", 3.4, 0.68, [["scrapper", 1.5, 0.0, 900]], [[0.4, "whip"], ["whip_held", 0.4, 0.95, true], ["drag", 0.45, 0.95, Vector2(200, 0)]], {"fog": [[2.4, 0.4], [3.1, 0.7], [3.8, 1.0], [2.8, 1.4], [3.6, 0.0], [4.5, 1.2]]}],
		"after": ["AFTER A BLAST", "hold", 4.6, 0.62, [["barrel", 2.7, 0.0, 0]], [["fire", 0.3, 0.8, true], ["peek", 0.2, 0.9, true], [1.5, "whip"], [1.95, "whip"], [2.45, "whip"], [2.9, "whip"], [3.6, "whip"]], {}],
		"walk": ["ROBOTS IN SMOKE", "arena", 5.0, 0.62, [["scrapper", 5.4, 0.4, 9000], ["scrapper", 5.2, -1.4, 9000]], [], {"live": true, "fog": [[1.6, 0.0], [2.6, 0.9], [2.8, -0.9], [3.8, 0.2], [4.2, -1.2], [3.6, 1.4]]}],
		"throw": ["THROWN LOOP", "hold", 4.0, 0.62, [["gunner", 5.2, 0.0, 0]], [["throw", 0.3, 1.0, true], ["pull", 0.4, 1.0, Vector2(6.5, 0)]], {"fog": [[1.5, 0.0], [2.1, 0.35], [2.7, -0.3], [3.3, 0.3], [3.9, -0.2]], "far": 5.2, "high": 0.8}],
	}, true)
	if OS.has_environment("LABEL"): SHOTS[w][0] = OS.get_environment("LABEL")
	if OS.has_environment("SECS"): SHOTS[w][2] = OS.get_environment("SECS").to_float()
	super()
func _process(d: float) -> bool:
	var r: bool = super(d)
	if OS.has_environment("STIR"): g.T.v.smoke_stir = OS.get_environment("STIR").to_float()
	var opt: Dictionary = SHOTS[w][6]
	# Smoke leaks in for the whole shot, a third as much once it is running.
	var feed := 1.0 if n < 1 else 0.3
	if n > -23 and n % 2 == 0:
		for q in opt.get("fog", []):
			var at3 := Vector3(at.x + q[0] + randf_range(-0.3, 0.3), randf_range(0.3, 1.1) + opt.get("high", 0.0), at.y + q[1] + randf_range(-0.3, 0.3))
			if g.air:
				g.air.puff(at3, at3 + Vector3.UP * 0.3, 0.8, Vector4(0.10, 0, 0, 0.12) * feed, {"vel": Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)), "mix": 0.3 if n < 1 else 0.0, "rag": 0.9})
			elif n % (4 if n < 1 else 14) == 0:
				g.fx.puffs.add(at3, Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), 1.3, 7.0, Color(0.5, 0.49, 0.47, 0.5), 1.3, 0.0, 3.0, 0.03)
	if n in [0, 1] : g.T.v.air_dust_fade = 0.12
	return r
