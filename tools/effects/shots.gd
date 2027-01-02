# Plays one staged moment (boom, nade, plasma, shoot, wall, scatter, coil, hold, barrel, break or lab) of the effects in the real game, for pictures and film.
#   godot --path . --script tools/effects/shots.gd --fixed-fps 30 -- shot=nade at=40,60,80 out=/tmp/x
# film=1 last=120 saves every frame as a JPG instead: fps= must match --fixed-fps, hold= seconds of calm first,
# room=factory plays it in another room, from=x,y stands him elsewhere.
# mid=x,y keeps the camera on one spot, looks=Dust,Napalm steps through the lab's looks. vhs=0 leaves the tape look off.
extends SceneTree

const ROOM := "arena"
var game: Node
var arg := {"shot": "nade", "at": "", "out": "/tmp/shots", "last": "", "vhs": "1", "zoom": "", "seed": "5"}
var stops: Array = []
var n := 0
var t := 0.0
var wait := 0.0
var inp := {}
var aim := Vector2(1, 0)
var aim0 := aim
var did := {}
var cost := []

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.split("=")
		if k.size() == 2:
			arg[k[0]] = k[1]
	stops = Array(arg.at.split(",", false)).map(func(s: String) -> int: return int(s))
	DirAccess.make_dir_recursive_absolute(arg.out)
	Engine.set_meta("film", true)
	seed(int(arg.seed))
	wait = float(arg.get("hold", "0"))
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)

func bot() -> Dictionary:
	var d := {"lean": 0.0, "crouch": false, "move": Vector2.ZERO, "aim": aim, "fire": false, "peek": false, "cover": false, "dash": false, "reload": false, "swap": false, "jump": false, "low": false, "launch": false, "whip": false, "block": false}
	d.merge(inp, true)
	inp = {}
	return d

func foe(kind: String, at: Vector2, hp := 0.0) -> Node:
	var e: Node = game._spawn(kind, at)
	e.born = 0.0
	if hp > 0.0:
		e.hp = hp
	return e

func once(key: String, when: float) -> bool:
	if t >= when and not did.has(key):
		did[key] = true
		return true
	return false

func _begin() -> void:
	var T: GDScript = load("res://scripts/tune.gd")
	if arg.zoom != "":
		T.v.cam_zoom = float(arg.zoom)
	if arg.has("quality"):
		T.v.air_quality = float(arg.quality)
	# set=slider:value,slider:value
	for pair in arg.get("set", "").split(",", false):
		T.v[pair.get_slice(":", 0)] = float(pair.get_slice(":", 1))
	game.bot = bot
	game.start_at(arg.get("room", ROOM))
	game.clear_all()
	game.set_waves(false)
	game.god = true
	game.endless_ammo = true
	game.panel_open = false
	if arg.has("film"):
		root.msaa_3d = Viewport.MSAA_DISABLED
	if arg.shot != "lab":
		game.hud.panel.visible = false
	game.cord_on = false
	for c in game.find_children("*", "CanvasLayer", true, false):
		if c != game.vhs or arg.vhs == "0":
			c.visible = false
	var p := Vector2(-1.5, 0.6)
	if arg.has("from"):
		p = Vector2(float(arg.from.get_slice(",", 0)), float(arg.from.get_slice(",", 1)))
	if arg.shot == "lab":
		for c in game.find_children("*", "CanvasLayer", true, false):
			c.visible = c != game.touch
		game.start_lab()
		game.hud.open_page(arg.get("page", "Explosions"))
		if arg.has("look"):
			T.boom_look(arg.look.replace("_", " "))
		if arg.has("kind"):
			game.lab_kind = arg.kind
		aim = Vector2(1, -0.6).normalized()
	match arg.shot:
		"nade":
			game.still = true
			for at in [Vector2(3.2, 1.4), Vector2(4.0, 0.2), Vector2(2.6, 2.2)]:
				foe(["gunner", "scrapper", "gunner"][randi() % 3], at)
			aim = Vector2(1, 0.15).normalized()
		"boom":
			# One blast straight away, no grenade. foes=0 leaves the robots out, spot=x,y puts it elsewhere, kind=plasma for the coil's charge,
			# things=1 stands crates, drums and lumps of concrete round it.
			game.still = true
			var mid: String = arg.get("spot", "2.9,1.2")
			if arg.has("things"):
				var kinds := ["drum", "crate", "lump", "crate", "drum", "block", "bottle", "crate", "pipe", "block"]
				for i in kinds.size():
					var out := Vector2.from_angle(TAU * (i + randf() * 0.5) / kinds.size()) * randf_range(0.9, 2.3)
					game.props.add(kinds[i], Vector3(float(mid.get_slice(",", 0)) + out.x, 0.45, float(mid.get_slice(",", 1)) + out.y), Basis(Vector3.UP, randf() * TAU))
			if arg.get("foes", "1") != "0":
				for at in [Vector2(1.0, -1.8), Vector2(-1.8, 1.7), Vector2(2.5, 1.2)]:
					foe(["gunner", "scrapper"][randi() % 2], at + Vector2(float(mid.get_slice(",", 0)), float(mid.get_slice(",", 1))), 30.0 if at.x > 2.0 else 400.0)
			aim = Vector2(1, 0.15).normalized()
		"plasma":
			game.still = true
			for at in [Vector2(2.2, 1.6), Vector2(4.1, 1.9), Vector2(3.2, -0.2), Vector2(1.8, 0.0)]:
				foe("scrapper" if randf() < 0.5 else "gunner", at, 200.0)
			aim = Vector2(1, 0.05).normalized()
		"shoot":
			game.still = true
			foe("loader", Vector2(1.7, 0.9), 4000.0)
			foe("gunner", Vector2(1.2, 2.6), 4000.0)
			aim = Vector2(1, 0.07).normalized()
		"wall":
			game.still = true
			game.build_at("concrete", Vector2(2.2, 0.95))
			aim = Vector2(1, 0.07).normalized()
		"scatter":
			game.still = true
			game.player.gun = 1
			foe("gunner", Vector2(1.4, 0.7), 400.0)
			foe("gunner", Vector2(2.3, 1.7), 400.0)
			aim = Vector2(1, 0.12).normalized()
		"break":
			# One of each kind of cover round him, shot to bits in turn with the scattergun.
			game.still = true
			game.player.gun = 1
			for i in 4:
				var to := p + Vector2.from_angle(-0.5 + i * 0.75) * 2.7
				game.build_at(["wood", "glass", "concrete", "metal"][i], to)
				load("res://scripts/tune.gd").v["tough_" + ["wood", "glass", "concrete", "metal"][i]] = [0.5, 1.0, 0.06, 0.006][i]
		"coil", "hold":
			for at in [Vector2(5.0, 0.0), Vector2(4.4, 2.6)]:
				foe("dummy", at)
			aim = Vector2(1, 0.1).normalized()
		"barrel":
			game.still = true
			foe("barrel", Vector2(3.5, 0.4))
			foe("gunner", Vector2(5.6, -0.3))
			aim = Vector2(1, -0.04).normalized()
	if arg.has("aim"):
		aim = Vector2(float(arg.aim.get_slice(",", 0)), float(arg.aim.get_slice(",", 1))).normalized()
	game.player.pos2 = p
	game.look = p
	aim0 = aim
	game.player.aim = aim

func _act() -> void:
	match arg.shot:
		"nade":
			if t > 0.5 and t < 0.6:
				inp.nade = true
			inp.far = 5.2
		"boom":
			if once("boom", 0.1):
				var at: String = arg.get("spot", "2.9,1.2")
				if arg.get("kind", "") == "plasma":
					game.plasma_blast(Vector3(float(at.get_slice(",", 0)), 0.4, float(at.get_slice(",", 1))), float(load("res://scripts/tune.gd").v.plasma_size))
					return
				game._blast(Vector3(float(at.get_slice(",", 0)), 0.4, float(at.get_slice(",", 1))), float(load("res://scripts/tune.gd").v.nade_size), 90.0, 0.0)
		"plasma":
			if t > 0.3 and t < 1.0:
				inp.nade = true
			inp.far = 4.6
		"shoot", "barrel", "wall":
			inp.peek = t > 0.2
			inp.fire = t > 0.6 and t < float(arg.get("cease", 99.0))
			aim = aim0.rotated((0.16 if arg.shot == "shoot" else 0.13) * sin(t * 2.3)) if arg.shot != "barrel" else aim
		"break":
			var turn := mini(3, int(t / 0.8))
			aim = Vector2.from_angle(-0.5 + turn * 0.75 + 0.04 * sin(t * 30.0))
			inp.fire = fmod(t, 0.8) > 0.4 and fmod(t, 0.8) < 0.47
		"scatter":
			inp.peek = t > 0.2
			inp.fire = t > 0.6 and fmod(t, 0.9) < 0.1
		"coil", "hold":
			# They fire in bursts; he raises it just in time, or holds it up.
			if arg.shot == "hold":
				inp.block = t > 0.3
			else:
				inp.block = fmod(t, 1.2) > 0.42 and fmod(t, 1.2) < 0.95
			for i in game.enemies.size():
				if once("b%d_%d" % [i, int((t + i * 0.1) / 0.3)], 0.0) and (arg.shot == "hold" or fmod(t, 1.2) > 0.3 and fmod(t, 1.2) < 0.62):
					var e: Node = game.enemies[i]
					var d: Vector2 = (game.player.pos2 - e.pos2).normalized()
					game.enemy_shot(e.pos2 + d * 0.8, d.rotated(randf_range(-0.05, 0.05)))

func _process(_delta: float) -> bool:
	n += 1
	if arg.has("clock") and (n < 8 or n % 10 == 0):
		print("frame ", n, " at ", Time.get_ticks_msec() / 1000.0, " s")
	if n == 2:
		_begin()
	if n < 4:
		return false
	# all=1 works out the air of the whole room, smoke or not, to compare with.
	if arg.has("all") and game.air:
		game.air.air.all_bricks = true
	if arg.has("cost") and n % 6 == 0 and game.air:
		var v := root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(v, true)
		print("COST ", n, " all ", snappedf(RenderingServer.viewport_get_measured_render_time_gpu(v), 0.1), " ", game.air.air.cost, " share ", snappedf(game.air.air.share, 0.01))
	var step := 1.0 / float(arg.get("fps", "30"))
	wait -= step
	if wait <= 0.0:
		t += step
		_act()
	if arg.has("mid"):
		game.look = Vector2(float(arg.mid.get_slice(",", 0)), float(arg.mid.get_slice(",", 1)))
	if arg.has("looks"):
		var looks: PackedStringArray = arg.looks.split(",")
		var i := mini(int((t + 0.6) / 3.2), looks.size() - 1)
		if once("look%d" % i, 0.0):
			load("res://scripts/tune.gd").boom_look(looks[i].replace("_", " "))
			game.hud.open_page("Explosions")
	var k := n - 4
	# Nothing is drawn until the first frame worth having. skip=20 leaves out the first 20.
	if arg.has("close") and k == int(arg.close):
		# A look at the first enemy from arm's length, where he stands.
		var c := Camera3D.new()
		game.add_child(c)
		var e: Node = game.enemies[0]
		var from := Vector3(game.player.pos2.x, 0, game.player.pos2.y)
		var to := Vector3(e.pos2.x, 1.0, e.pos2.y)
		c.fov = 34
		c.look_at_from_position(to + (from - to).normalized().rotated(Vector3.UP, 0.35) * 3.1 + Vector3.UP * 1.0, to)
		c.current = true
		game.player.visible = false
	# switch=34:0 changes the quality at frame 34, to see that the air comes back.
	if k == int(arg.get("switch", "-1").get_slice(":", 0)):
		load("res://scripts/tune.gd").v.air_quality = float(arg.switch.get_slice(":", 1))
	RenderingServer.render_loop_enabled = k >= int(arg.get("skip", 0))
	if k in stops or arg.has("film") and k >= int(arg.get("skip", 0)):
		_save.call_deferred(k)
	var last: int = int(arg.last) if arg.last != "" else (stops.max() + 2 if stops else 0)
	return k > last

func _save(k: int) -> void:
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	if arg.has("film"):
		picture.save_jpg("%s/%04d.jpg" % [arg.out, k], 0.95)
	else:
		picture.save_png("%s/%03d.png" % [arg.out, k])
