extends "res://tests/new_controls.gd"
# A short clip of fighting from the player's own view. Used as new_controls.gd is: -- out=/folder part=combo
func near() -> int:
	var best := -1
	for i in m.crates.size():
		if m.crates[i].has("rig") and m.things.alive(m.crates[i]) and (best < 0 or spot(i).distance_to(m.pos()) < spot(best).distance_to(m.pos())): best = i
	return best
func spot(i: int) -> Vector2:
	var q: Vector3 = m.sim.body_pos(m.crates[i].body)
	return Vector2(q.x, q.z)
func bring(kind: String, n: int, at: Array) -> void:
	for c in m.crates:
		if c.has("rig"): m.things.park(c)
	var k := 0
	for c in m.crates:
		if c.has("pool") and c.pool == kind and k < n:
			m.things.call_in(c, at[k]); k += 1

func _play() -> void:
	m.label.visible = false
	var part := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("part="): part = a.substr(5)
	RenderingServer.render_loop_enabled = false
	await walk(Vector2(-4.0, 0.5))
	var ahead := Vector2(1, 0.4)
	match part:
		"combo":
			bring("run", 3, [Vector2(-0.4, -0.4), Vector2(0.6, 1.0), Vector2(0.2, 2.4)])
			await look(ahead, 20, {}, false)
			for k in 290:
				var i := near()
				var to := spot(i) if i >= 0 else ahead
				await look(to, 1, {"L": i >= 0 and k > 45 and to.distance_to(m.pos()) < 3.0 and k % 8 < 4})
		"parry":
			bring("brute", 1, [Vector2(0.8, 1.0)])
			await look(ahead, 20, {}, false)
			var after := 0
			for k in 420:
				var i := near()
				var to := spot(i) if i >= 0 else ahead
				var c: Dictionary = m.crates[i] if i >= 0 else {"mood": ""}
				if m.edge > 0.0 and after == 0: after = 1
				after += 1 if after > 0 else 0
				await look(to, 1, {"guard": after < 25 and c.mood == "charge" and to.distance_to(m.pos()) < 2.9, "L": after > 30 and k % 8 < 4})
				if after > 150: break
		"wave":
			bring("run", 3, [Vector2(-1.9, -0.6), Vector2(-1.6, 0.9), Vector2(-2.4, 2.2)])
			m.power = m.FULL
			await look(ahead, 20, {}, false)
			await look(ahead, 30)
			await look(ahead, 40, {"L": true})
			await look(ahead, 90)
	print("still ", _still)
	quit()
