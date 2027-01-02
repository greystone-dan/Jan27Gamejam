# A short film of the kit being wrecked: shots, then blasts. Saves numbered frames; join with ffmpeg.
#   SCRIPT=wreck tools/concrete/shoot.sh out=/tmp/x      (every=2 for 15 frames a second)
extends SceneTree

var game: Node
var arg := {"out": "/tmp/wreck", "every": "2", "till": "270", "set": "cover"}
var mine: Array = []
var cam: Camera3D
var f := 0
var n := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.find("=")
		if k > 0:
			arg[a.substr(0, k)] = a.substr(k + 1)
	DirAccess.make_dir_recursive_absolute(arg.out)
	seed(5)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)

func _idle() -> Dictionary:
	return {"lean": 0.0, "crouch": false, "move": Vector2.ZERO, "aim": Vector2(0.3, -1), "fire": false, "peek": true, "cover": false, "dash": false, "reload": false, "swap": false}

# Fire from the camera's side into one of the pieces.
func _shot(c: Node, x: float) -> void:
	var at: Vector2 = c.at + Vector2(x, c.size.y / 2.0)
	for i in game.level.walls.size():
		if game.level.owners[i] == c and game.level.walls[i].grow(0.02).has_point(at):
			game.fx.chip(Vector3(at.x, randf_range(0.5, 1.6 if not bool(c.data.low) else 0.9), at.y), Vector3(0, 0.2, 1), c.data.debris, true)
			game.level.damage(i, at, 55.0, Vector2(0, -1), Vector2(0, 1))
			game.sfx.play("crumble", -12.0, 1.4, 0.1, 40)
			return

func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		game.connect_link()
		game.bot = _idle
		game.go_to_room("arena")
		game.clear_all()
		game.still = true
		game.simple = false
		game.graphics = 0
		game.apply_graphics()
		game.vhs.spare(true)
		var L = game.level
		for c in L.covers:
			for i in c.pieces:
				L.walls[i] = L.GONE
			c.queue_free()
		L.covers.clear()
		for p in [] if arg.set != "cover" else [["pillar", Vector2(-4.0, 0), {"high": 3.0}], ["wall", Vector2(0.2, -1.2), {"long": 5.0, "high": 2.4}], ["pillar_round", Vector2(4.2, 0), {"high": 3.0}],
				["barrier", Vector2(-2.0, 2.0), {}], ["block", Vector2(2.2, 2.0), {"long": 2.0}]]:
			L.add_stone(p[0], p[1], 0.0, p[2])
			if arg.set == "cover":
				mine.append(L.covers.back())
		if arg.set != "cover":
			for s in L.covers + L.stones:
				for i in s.pieces:
					L.walls[i] = L.GONE
				s.queue_free()
			L.covers.clear()
			L.stones.clear()
			for p in [["wall_breach", Vector2(-3.6, -1.6), 0.0, {"long": 4.0, "high": 2.6}], ["arch", Vector2(1.2, -1.8), 0.0, {}], ["pillar_ribbed", Vector2(4.6, -0.8), 20.0, {"high": 3.0}],
					["corner", Vector2(-4.6, 1.6), 0.0, {"long": 1.8, "high": 1.6}], ["pipe", Vector2(-1.0, 1.4), 30.0, {}], ["steps", Vector2(2.0, 2.2), 0.0, {}], ["slab_stack", Vector2(4.6, 2.2), -20.0, {}]]:
				L.add_stone(p[0], p[1], p[2], p[3])
				mine.append(L.stones.back())
		cam = Camera3D.new()
		cam.fov = 45.0
		game.add_child(cam)
		var lamp := OmniLight3D.new()
		lamp.light_energy = 4.0
		lamp.omni_range = 14.0
		lamp.position = Vector3(-2, 6, 5)
		game.add_child(lamp)
		game.player.pos2 = Vector2(-14, 10)
		game.cord.reset(game.player.pos2)
	if f < 5:
		return false
	game.hud.visible = false
	cam.look_at_from_position(Vector3(0.4, 5.6, 8.4), Vector3(0, 0.8, 0))
	cam.current = true
	if is_instance_valid(game.air):
		game.air.camera = cam
	if f == 6:
		print("saved air ", is_instance_valid(game.air))
	# Shots chew the near pieces, then three blasts take the lot.
	if arg.set != "cover" and f > 40 and f < 130 and f % 3 == 0:
		var s: Node = mine[[4, 3, 5][(f / 30) % 3]]
		if not s.gone:
			var r: Rect2 = s.runs()[0]
			var at := Vector2(r.position.x + randf() * r.size.x, r.end.y)
			game.fx.chip(Vector3(at.x, randf_range(0.3, 0.9), at.y), Vector3(0, 0.2, 1), s.data.get("debris", Color(0.5, 0.49, 0.46)), true)
			game.level.damage(s.pieces[0], at, 30.0, Vector2(0, -1), Vector2(0, 1))
	if arg.set == "cover" and f > 40 and f < 130 and f % 3 == 0:
		var which: Node = mine[[3, 3, 0, 4][(f / 24) % 4]]
		_shot(which, randf_range(-0.4, 0.4) * which.size.x)
	if f == 140:
		game._blast(Vector3(0.6, 0.6, 0.2), 3.6, 260.0, 0.0)
	if f == 178:
		game._blast(Vector3(-3.4, 0.5, 1.0), 2.8, 300.0, 0.0)
	if f == 200:
		game._blast(Vector3(3.6, 0.5, 1.0), 2.8, 300.0, 0.0)
	RenderingServer.render_loop_enabled = f >= 30
	if f >= 32 and f % int(arg.every) == 0:
		root.get_texture().get_image().save_png("%s/%04d.png" % [arg.out, n])
		n += 1
	if f >= int(arg.till):
		print("saved ", n, " frames")
		return true
	return false
