extends "base.gd"

func run() -> void:
	# Clip a post, then the line holds him.
	await clean(Vector2(-3, 2))
	await throw_at(Vector2(-6, 2))
	check(g.hook.state == "stuck" and g.hook.what.kind == "ring", "loop catches a post (%s)" % g.hook.state)
	g.rig.carabiner()
	await frames(20)
	check(g.rig.ties.size() == 1 and g.hook.state == "off", "right click clips it to the hip")
	var most: float = g.rig.ties[0].len
	want = {"move": Vector2(1, 0), "aim": Vector2(1, 0)}
	await frames(120)
	check(g.player.pos2.distance_to(Vector2(-6, 2)) < most + 0.4, "clipped post holds him: %.1f of %.1f m" % [g.player.pos2.distance_to(Vector2(-6, 2)), most])
	g.fake_reel = true
	await frames(90)
	g.fake_reel = false
	check(g.player.pos2.distance_to(Vector2(-6, 2)) < 2.2, "Q reels him to the post: %.1f" % g.player.pos2.distance_to(Vector2(-6, 2)))
	want = {}
	await frames(30)
	g.rig.carabiner()
	check(g.rig.ties.is_empty(), "right click unclips")

	# Robot clipped, post thrown at, wind: robot slammed into the post.
	await clean(Vector2(0, 2))
	var a := foe("scrapper", Vector2(-3, 2))
	await frames(5)
	await throw_at(a.pos2)
	check(g.hook.state == "stuck" and g.hook.what.kind == "foe", "loop catches a scrapper")
	g.rig.carabiner()
	await frames(40)
	check(g.rig.ties.size() == 1, "scrapper clipped")
	var hp: float = a.hp
	await throw_at(Vector2(6, 2))
	check(g.hook.state == "stuck" and g.hook.what.kind == "ring", "second throw catches the other post (%s %s)" % [g.hook.state, g.hook.what.get("kind", "")])
	await hold(1.5)
	check(g.rig.ties.is_empty() and (not is_instance_valid(a) or a.hp < hp), "winding slams the scrapper into the post: hp %.0f -> %s" % [hp, str(a.hp) if is_instance_valid(a) else "dead"])

	# Two robots into each other.
	await clean(Vector2(0, 2))
	a = foe("scrapper", Vector2(-4, -1))
	var b := foe("scrapper", Vector2(4, -1))
	await frames(5)
	await throw_at(a.pos2)
	g.rig.carabiner()
	await frames(40)
	await throw_at(b.pos2)
	g.rig.carabiner()
	await frames(40)
	check(g.rig.ties.size() == 2, "both carabiners hold a robot")
	hp = a.hp
	g.fake_reel = true
	await frames(90)
	g.fake_reel = false
	check(g.rig.ties.is_empty() and (not is_instance_valid(a) or a.hp < hp), "Q slams the two together")

	# A crate into a robot.
	await clean(Vector2(0, 2))
	g.still = true
	a = foe("loader", Vector2(5, -2))
	var crate: RigidBody3D = g.props.add("crate", Vector3(-4, 0.3, -1))
	await frames(20)
	await throw_at(Vector2(-4, -1))
	check(g.hook.state == "stuck" and g.hook.what.kind == "loose", "loop catches a crate (%s)" % g.hook.what.get("kind", ""))
	g.rig.carabiner()
	await frames(40)
	hp = a.hp
	await throw_at(a.pos2)
	await hold(1.6)
	check(g.rig.ties.is_empty() and (not is_instance_valid(a) or a.hp < hp), "crate is slammed into the loader")
	g.still = false

	# Crane hook.
	await clean(Vector2(0, 2))
	g.rig.select(1)
	a = foe("loader", Vector2(0, -3))
	await frames(5)
	hp = a.hp
	await throw_at(a.pos2)
	var before: int = g.props.live().size()
	await hold(0.6)
	check(g.props.live().size() > before and a.hp < hp, "crane hook tears a piece off")

	# Magnet.
	await clean(Vector2(0, 2))
	g.rig.select(2)
	for i in 3:
		g.props.add("drum", Vector3(-1 + i, 0.5, -3))
	await frames(30)
	await throw_at(Vector2(0, -3))
	check(g.rig.load.size() >= 2, "magnet picks up %d" % g.rig.load.size())
	a = foe("scrapper", Vector2(0, -4))
	hp = a.hp
	await frames(30)
	want = {"aim": (a.pos2 - g.player.pos2).normalized()}
	await frames(10)
	want.throw = true
	await frames(5)
	want.throw = false
	await frames(2)
	await frames(60)
	check(g.rig.load.is_empty() and (not is_instance_valid(a) or a.hp < hp), "flung scrap hurts")

	# Drop weight, thrown and swung.
	await clean(Vector2(0, 2))
	g.rig.select(3)
	a = foe("scrapper", Vector2(0, -3))
	await frames(5)
	hp = a.hp
	await throw_at(a.pos2)
	check(not is_instance_valid(a) or a.hp < hp, "drop weight slams")
	g.rig.select(0)
	var plain: float = g.T.v.whip_hurt
	g.rig.select(3)
	check(g.T.v.whip_hurt > plain * 1.5, "melee hits harder with the weight")
	g.rig.select(0)
	check(is_equal_approx(g.T.v.whip_hurt, plain), "and back to normal without it")

	# Trip line: scrapper walking into a taut line falls.
	await clean(Vector2(-1, 2))
	await throw_at(Vector2(-6, 2))
	g.rig.carabiner()
	await frames(20)
	a = foe("scrapper", Vector2(-3, 2.9))
	want = {"move": Vector2(0, 1), "aim": Vector2(0, 1)}
	var down := 0.0
	for i in 60:
		await process_frame
		if is_instance_valid(a):
			down = maxf(down, a.stagger)
	check(down > 0.9, "a sweeping line trips a robot (stagger %.1f)" % down)

	# Right click while the loop is still flying.
	await clean(Vector2(-2, 2))
	want = {"aim": Vector2(-1, 0), "pull": Vector2(-4, 0), "far": 4.0, "throw": true}
	await frames(25)
	want.throw = false
	await frames(12)
	g.rig.carabiner()
	await frames(100)
	check(g.rig.ties.size() == 1, "an early right click still clips")

	# A clipped robot with slack can still walk at you.
	await clean(Vector2(0, 2))
	a = foe("scrapper", Vector2(-5, 2))
	await frames(5)
	await throw_at(a.pos2)
	g.rig.carabiner()
	var from: Vector2 = a.pos2
	await frames(60)
	check(a.pos2.distance_to(from) > 0.5, "a clipped robot with slack keeps coming (%.1f m)" % a.pos2.distance_to(from))
