# How often flung scrap lands, over many spots.
extends "base.gd"

func run() -> void:
	var hits := 0
	var all := 16
	for i in all:
		await clean(Vector2(0, 2))
		g.rig.select(2)
		for k in 3:
			g.props.add("drum", Vector3(-1 + k, 0.5, -3))
		await frames(30)
		await throw_at(Vector2(0, -3))
		var a := foe("scrapper" if i % 2 == 0 else "loader", Vector2.from_angle(-PI / 2 + (i - 8) * 0.13) * (5.0 + i % 4) + Vector2(0, 2))
		var hp: float = a.hp
		await frames(30)
		want = {"aim": (a.pos2 - g.player.pos2).normalized()}
		await frames(10)
		var held: int = g.rig.load.size()
		want.throw = true
		await frames(5)
		want.throw = false
		await frames(60)
		var hit: bool = not is_instance_valid(a) or a.hp < hp
		if hit:
			hits += 1
		print("  %d: held %d, %s, robot %.1f m off, %s" % [i, held, "HIT" if hit else "miss", a.pos2.distance_to(g.player.pos2) if is_instance_valid(a) else 0.0, str(a.hp) if is_instance_valid(a) else "dead"])
	check(hits >= all * 0.8, "flung scrap lands %d of %d" % [hits, all])
