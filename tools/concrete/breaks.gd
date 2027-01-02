# Pictures of the kit pieces that break: whole, worn, then down.
#   SCRIPT=breaks tools/concrete/shoot.sh out=/tmp/x
extends SceneTree

var game: Node
var out := "/tmp/breaks"
var mine: Array = []
var cam: Camera3D
var f := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	DirAccess.make_dir_recursive_absolute(out)
	seed(5)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)

func _idle() -> Dictionary:
	return {"lean": 0.0, "crouch": false, "move": Vector2.ZERO, "aim": Vector2(0.3, -1), "fire": false, "peek": true, "cover": false, "dash": false, "reload": false, "swap": false}

func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		game.connect_link()
		game.bot = _idle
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
		for p in [["pillar", Vector2(-4.2, 0), {"high": 3.0}], ["wall", Vector2(0.2, -1.0), {"long": 5.0, "high": 2.4}], ["pillar_round", Vector2(4.4, 0), {"high": 3.0}],
				["barrier", Vector2(-2.0, 2.2), {}], ["block", Vector2(2.2, 2.2), {"long": 2.0}]]:
			L.add_stone(p[0], p[1], 0.0, p[2])
			mine.append(L.covers.back())
		cam = Camera3D.new()
		cam.fov = 45.0
		game.add_child(cam)
		var lamp := OmniLight3D.new()
		lamp.light_energy = 5.0
		lamp.omni_range = 14.0
		lamp.position = Vector3(-2, 6, 5)
		game.add_child(lamp)
		game.player.pos2 = Vector2(-14, 10)
		game.cord.reset(game.player.pos2)
	if f < 5:
		return false
	game.hud.visible = false
	cam.look_at_from_position(Vector3(0.5, 4.8, 6.6), Vector3(0, 0.9, -0.2))
	cam.current = true
	if f == 30:
		_save("1_whole")
	if f == 31:
		for c in mine:
			for s in c.sections.size():
				if (s % 2 == 0 or c.sections.size() < 3) and not c.sections[s].gone:
					c._wear(c.sections[s], float(c.data.hp) * (0.55 if s % 4 == 0 else 0.8), Vector2(0.4, -1))
	if f == 90:
		_save("2_worn")
	if f == 91:
		for c in mine:
			for s in c.sections.size():
				if c.sections.size() < 3 or (s > 0 and s < c.sections.size() - 1):
					c._wear(c.sections[s], 5000.0, Vector2(0.4, -1))
			game.level._match(c)
	if f == 101:
		_save("3_breaking")
	if f == 200:
		_save("4_down")
		return true
	return false

func _save(n: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("saved ", n)
