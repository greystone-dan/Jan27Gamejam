# Checks the rules behind the effects without drawing anything: the coil, ricochets, grenades and the lab.
#   godot --headless --path . --script tools/effects/rules.gd --fixed-fps 60        (-- 7 starts at part 7)
extends SceneTree

var game: Node
var n := 0
var t := 0.0
var stage := 0
var began := 0.0
var inp := {}
var aim := Vector2(1, 0)
var seen := {}
var bad := 0

func _initialize() -> void:
	seed(3)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)

func bot() -> Dictionary:
	var d := {"lean": 0.0, "crouch": false, "move": Vector2.ZERO, "aim": aim, "fire": false, "peek": false, "cover": false, "dash": false, "reload": false, "swap": false, "jump": false, "low": false, "launch": false, "whip": false, "block": false}
	d.merge(inp, true)
	inp = {}
	return d

func _foe(kind: String, at: Vector2, hp: float) -> Node:
	var e: Node = game._spawn(kind, at)
	e.born = 0.0
	e.hp = hp
	return e

func _fresh() -> void:
	game.clear_all()
	game.still = true
	game.endless_ammo = true
	game.cord_on = false
	game.player.pos2 = Vector2(-1.5, 0.6)
	game.player.hp = 100.0
	game.player.invuln = 0.0
	game.player.gun = 0
	game.coil.charge = 1.0
	game.coil.spent = false
	game.nades.left = 3.0
	aim = Vector2(1, 0)
	began = t
	seen = {}

func _say(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	bad += 0 if ok else 1

func _marks() -> int:
	var near := 0
	for p: Variant in game.fx._pits:
		if p != null and absf(p.x) < 1.7 and absf(p.z - 3.2) < 0.6:
			near += 1
	return near

func _next() -> void:
	stage += 1
	_fresh()

func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		game.bot = bot
		game.start_at("arena")
		for a in OS.get_cmdline_user_args():
			stage = int(a)
		_fresh()
	if n < 4:
		return false
	t += 1.0 / 60.0
	var k := t - began
	var p: Node = game.player
	match stage:
		0: # a shot caught just in time goes back and hurts whoever fired it
			if not seen.has("e"):
				seen.e = _foe("gunner", Vector2(3.3, 0.6), 60.0)
			inp.block = k > 0.5
			if k > 0.5 and not seen.has("s"):
				seen.s = true
				game.enemy_shot(Vector2(2.6, 0.6), Vector2(-1, 0))
			if OS.has_environment("TRACE") and seen.has("s") and k < 1.1:
				print(snappedf(k, 0.01), " held ", snappedf(game.coil.held, 0.01), " power ", snappedf(game.coil.power, 0.01), " bolts ", game.bolts.map(func(b: Dictionary) -> Array: return [b.p, b.d, b.get("snap")]), " bullets ", game.bullets.map(func(b: Dictionary) -> Array: return [b.p, b.d]), " hp ", seen.e.hp if is_instance_valid(seen.e) else "gone")
			if k > 1.6:
				_say(p.hp == 100.0, "caught in time: hull untouched (%.1f)" % p.hp)
				_say(not is_instance_valid(seen.e) or seen.e.dead or seen.e.hp < 60.0, "caught in time: the shooter was hit")
				_next()
		1: # held up, shots slide past; the coil drains and breaks
			inp.block = k > 0.1
			if k > 0.8 and k < 2.4 and int(k * 60) % 8 == 0:
				game.enemy_shot(Vector2(3.5, 0.6 + randf_range(-0.3, 0.3)), Vector2(-1, 0))
			if k > 0.8:
				seen.low = minf(seen.get("low", 1.0), game.coil.charge)
				seen.broke = seen.get("broke", false) or game.coil.spent
			if k > 3.0:
				_say(seen.low < 0.3, "held: each shot drains the coil (down to %.2f)" % seen.low)
				_say(seen.broke, "held: it breaks when empty")
				_say(p.hp > 40.0, "held: block still softens what gets through (%.1f)" % p.hp)
				_next()
		2: # ricochets
			if not seen.has("e"):
				seen.e = _foe("loader", Vector2(4.0, 0.6), 99999.0)
				seen.n = 0
				seen.all = 0
			inp.peek = true
			inp.fire = k > 0.4
			aim = (Vector2(4.0, 0.6 + sin(k * 3.0) * 0.9) - p.pos2).normalized()
			for b in game.bullets:
				if b.has("spare") and not b.has("counted"):
					b["counted"] = true
					seen.n += 1
			if k > 4.0:
				_say(seen.n > 3 and seen.n < 40, "ricochets off armour in 3.6 s of fire: %d" % seen.n)
				_say(seen.e.hp < 99900.0, "and most shots still bite (%d damage)" % roundi(99999.0 - seen.e.hp))
				_next()
		3: # grenade
			if not seen.has("e"):
				seen.e = _foe("gunner", Vector2(3.6, 0.6), 60.0)
				seen.f = _foe("gunner", Vector2(9.5, 0.6), 60.0)
			inp.nade = k > 0.3 and k < 0.36
			inp.far = 5.0
			if k > 2.5:
				_say(not is_instance_valid(seen.e) or seen.e.dead, "grenade kills a robot it lands by")
				_say(is_instance_valid(seen.f) and not seen.f.dead, "and not one 6 m further on")
				_say(game.nades.left < 2.9, "one grenade used (%.1f left)" % game.nades.left)
				_next()
		4: # plasma
			if not seen.has("e"):
				seen.e = _foe("gunner", Vector2(3.0, 0.2), 400.0)
				seen.f = _foe("scrapper", Vector2(4.6, 1.4), 400.0)
				seen.gap = seen.e.pos2.distance_to(seen.f.pos2)
			inp.nade = k > 0.3 and k < 1.0
			inp.far = 5.0
			if k > 3.0:
				_say(seen.e.hp < 400.0 and seen.f.hp < 400.0, "plasma hurts both robots (%d, %d)" % [400 - seen.e.hp, 400 - seen.f.hp])
				_say(p.hp == 100.0, "and not him")
				_next()
		5: # the lab
			if not seen.has("s"):
				seen.s = true
				game.start_lab()
				seen.kills = game.kills
			if k > 8.0:
				_say(game.kills - seen.kills >= 4, "lab: repeated blasts keep wrecking fresh robots (%d)" % (game.kills - seen.kills))
				_say(game.hud.panel.visible and game.hud.T.GROUPS[game.panel_tab - 1][0] == "Explosions", "lab: opens on the explosion sliders")
				for what in ["Black smoke", "Fireball", "As built"]:
					game.hud.T.boom_look(what)
				game.lab_blast("plasma")
				game.lab_blast("robot")
				_next()
		6: # the pressure front: staggers robots the blast did not reach, throws loose things, and cover shelters
			if not seen.has("e"):
				game.fx.waves.clear() # fronts left over from the step before
				seen.e = _foe("gunner", Vector2(1.6, 5.4), 400.0)
				seen.loose = Loose.new()
				seen.hid = Loose.new()
				for l in [seen.loose, seen.hid]:
					game.world.add_child(l)
					l.add_to_group("loose")
				seen.loose.position = Vector3(1.6, 0.3, 3.6)
				game.fx.sweep()
				# A wall between the blast and the second one.
				game.build_at("concrete", Vector2(1.6, -1.4))
				seen.hid.position = Vector3(1.6, 0.3, -2.7)
				game.fx._tops_at = -1.0
			if k > 0.2 and not seen.has("b"):
				seen.b = true
				game._blast(Vector3(1.6, 0.4, 0.6), 3.0, 50.0, 0.0)
			if k > 0.2:
				seen.most = maxf(seen.get("most", 0.0), game.fx.rocks.size())
				seen.stag = maxf(seen.get("stag", 0.0), seen.e.stagger)
			if k > 5.0:
				_say(seen.e.hp > 399.0 and seen.stag > 0.05, "front staggers a robot out of the blast's reach without hurting it (%.2f)" % seen.stag)
				_say(seen.loose.hits == 1 and seen.loose.speed > 1.5, "front throws a loose thing once (%d, %.1f m/s)" % [seen.loose.hits, seen.loose.speed])
				_say(seen.hid.speed < seen.loose.speed * 0.5, "a wall shelters what is behind it (%.1f m/s)" % seen.hid.speed)
				var lying: int = game.fx.litter.filter(func(l: Variant) -> bool: return l != null).size()
				_say(seen.most > 20 and lying > 15, "broken concrete flies (%d) and then lies still (%d)" % [seen.most, lying])
				var stuck: Array = game.fx.litter.filter(func(l: Variant) -> bool: return l != null and game.fx._top(l.p.x, l.p.z) > 0.0 and l.p.y < 0.3)
				_say(stuck.size() < lying / 10.0, "next to none of it lies inside a wall (%d)" % stuck.size())
				_next()
		7:
			if not seen.has("a"):
				seen.a = true
				game.level.mend()
				game.level.damage(game.level.covers[0].pieces[0], Vector2(0.2, 3.55), 5.0, Vector2(0, -1), Vector2(0, 1))
				_say(_marks() == 1, "a bullet leaves a hole in concrete")
				game._blast(Vector3(0.0, 0.4, 4.5), 3.0, 0.0, 0.0)
			if k > 0.5 and not seen.has("b"):
				seen.b = _marks()
				_say(seen.b > 3, "a blast peppers the cover beside it (%d marks)" % seen.b)
				game.level.blast(Vector2(0.0, 3.2), 3.0, 9999.0)
				_say(_marks() == 0, "broken cover takes its marks with it (%d left)" % _marks())
				game.sfx.dull = 0.0
				game._blast(Vector3(game.player.pos2.x + 1.5, 0.4, game.player.pos2.y), 3.0, 0.0, 0.0)
			if seen.has("b"):
				seen.dull = maxf(seen.get("dull", 0.0), game.sfx.dull)
			if k > 3.0:
				_say(seen.dull > 0.2 and game.sfx.dull == 0.0, "a close blast dulls his hearing (%.2f) and it comes back" % seen.dull)
				_next()
		8:
			# Smoke hangs where the swing passes and behind him, out of its reach.
			if not seen.has("a"):
				seen.a = true
				game.fx.puffs.list.clear()
				for i in 12:
					var far := Vector3(1.3, 1.0, 0.0) if i < 6 else Vector3(-5.0, 1.0, 0.0)
					game.fx.puffs.add(Vector3(p.pos2.x, 0.0, p.pos2.y) + far + Vector3(0, 0, i % 6 * 0.3 - 0.75), Vector3.ZERO, 1.0, 20.0, Color(0.5, 0.5, 0.5, 0.5), 1.0, 0.0, 1.0, 0.0)
				seen.was = game.fx.puffs.list.map(func(q: Dictionary) -> Vector3: return q.p)
				seen.cards = game.fx.puffs.list.duplicate()
			if k > 0.2 and k < 0.24:
				inp = {"whip": true}
			if k > 1.5:
				var near := 0.0
				var away := 0.0
				for i in 12:
					var moved: float = (seen.cards[i].p as Vector3).distance_to(seen.was[i])
					if i < 6: near = maxf(near, moved)
					else: away = maxf(away, moved)
				_say(near > 0.25, "a swing drags the smoke it passes through (%.2f m)" % near)
				_say(away < near * 0.3, "and leaves smoke out of its reach alone (%.2f m)" % away)
				_next()
		9:
			if k > 2.0:
				print("RULES ", "PASS" if bad == 0 else "FAILED")
				quit(1 if bad else 0)
				return true
	return false

class Loose extends Node3D:
	var hits := 0
	var speed := 0.0
	func shove(_from: Vector3, fast: float) -> void:
		hits += 1
		speed = fast
