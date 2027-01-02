# Pictures of the concrete kit and the dressed rooms.
#   godot --path . --script tools/concrete/shots.gd --fixed-fps 30 -- room=arena out=/tmp/x
# views="name:px,py:ex,ey,ez:tx,ty,tz;..." player spot, then a free camera (left out = the game's camera).
# look=<name> applies one of the Style looks first. hud=1 keeps the screen text.
extends SceneTree

var game: Node
var arg := {"room": "arena", "out": "/tmp/shots", "views": "start:0,6", "look": "", "hud": "0", "vhs": "0", "wait": "30", "set": ""}
var views: Array = []
var cam: Camera3D
var f := 0
var i := 0
var since := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var k := a.find("=")
		if k > 0:
			arg[a.substr(0, k)] = a.substr(k + 1)
	DirAccess.make_dir_recursive_absolute(arg.out)
	seed(7)
	for v: String in arg.views.split(";", false):
		var p := v.split(":")
		var d := {"name": p[0], "at": _v2(p[1])}
		if p.size() > 3:
			d["eye"] = _v3(p[2])
			d["to"] = _v3(p[3])
		views.append(d)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)

func _v2(s: String) -> Vector2:
	var n := s.split_floats(",")
	return Vector2(n[0], n[1])

func _v3(s: String) -> Vector3:
	var n := s.split_floats(",")
	return Vector3(n[0], n[1], n[2])

func _idle() -> Dictionary:
	return {"lean": 0.0, "crouch": false, "move": Vector2.ZERO, "aim": Vector2(0.3, -1), "fire": false, "peek": true, "cover": false, "dash": false, "reload": false, "swap": false}

func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		var T: GDScript = load("res://scripts/tune.gd")
		T.v = T.defaults.duplicate()
		# Settings go in first: some are only read when a room is built.
		for pair: String in arg.set.split(",", false):
			var kv := pair.split(":")
			T.v[kv[0]] = float(kv[1])
		game.connect_link()
		game.bot = _idle
		if arg.room != "arena":
			game.go_to_room(arg.room)
		game.clear_all()
		game.still = true
		game.simple = false
		game.graphics = 0
		game.apply_graphics()
		if arg.look != "":
			T.call("style_look", arg.look)
		game.apply_look()
		if arg.vhs == "0":
			game.vhs.spare(true)
		cam = Camera3D.new()
		cam.fov = 55.0
		game.add_child(cam)
		_place()
	if f < 5:
		return false
	game.hud.panel.visible = false
	if arg.hud == "0":
		game.hud.visible = false
	var v: Dictionary = views[i]
	if v.has("eye"):
		cam.look_at_from_position(v.eye, v.to)
		cam.current = true
	since += 1
	# Only the last few frames before a picture are drawn: this needs --fixed-fps, and is slow without it.
	RenderingServer.render_loop_enabled = since > int(arg.wait) - 8
	if since >= int(arg.wait):
		root.get_texture().get_image().save_png("%s/%s.png" % [arg.out, v.name])
		print("saved ", v.name, "  draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		i += 1
		since = 0
		if i >= views.size():
			return true
		_place()
	return false

func _place() -> void:
	var v: Dictionary = views[i]
	# A view named like "x@Flooded" wears that look.
	var label := String(v.name)
	if "@" in label:
		var T: GDScript = load("res://scripts/tune.gd")
		T.call("style_look", label.get_slice("@", 1).replace("_", " "))
		game.apply_look()
	game.player.pos2 = v.at
	game.cord.reset(v.at)
	cam.current = false
	if not v.has("eye"):
		game.camera.current = true
