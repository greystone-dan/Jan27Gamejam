# Drives the rope room for tests and pictures.
#   godot --headless --path <built> --fixed-fps 60 -s <repo>/riglab/tests/moves.gd
extends SceneTree

var g: Node
var want := {}
var tap := {}
var fails := 0

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	change_scene_to_file("res://scenes/rig.tscn")
	await frames(5)
	g = current_scene
	g.T.v.throw_feel = 1.0
	g.still = false
	g.bot = _input
	await run()
	print("FAILURES: %d" % fails)
	quit(1 if fails else 0)

func run() -> void:
	pass

func _input() -> Dictionary:
	var aim: Vector2 = want.get("aim", Vector2(0, -1))
	var d := {"nade": false, "lean": 0.0, "crouch": false, "move": want.get("move", Vector2.ZERO), "aim": aim, "fire": false, "peek": false, "cover": false, "jump": false, "low": false, "dash": false, "reload": false, "swap": false, "launch": false, "whip": tap.has("whip"), "drag": Vector2.ZERO, "block": false, "whip_held": false, "reel": false, "brace": false, "throw": want.get("throw", false), "pull": want.get("pull", Vector2.ZERO), "far": want.get("far", 6.0), "drop": false, "flick": Vector2.ZERO}
	tap.clear()
	return d

func frames(n: int) -> void:
	for i in n:
		await process_frame

# An empty room with the robot at `at`.
func clean(at := Vector2(0, 0), things := false) -> void:
	want = {}
	g.fake_reel = false
	g.restart_level()
	await frames(3)
	g.rig.select(0)
	for e in g.enemies.duplicate():
		g.enemies.erase(e)
		e.queue_free()
	if not things:
		for b in g.props.live():
			b.queue_free()
	g.player.pos2 = at
	g.cord.reset(at)
	g.rig._refill = -1000.0
	await frames(20)

func foe(type: String, at: Vector2) -> Node:
	var e: Node = g._spawn(type, at)
	e.born = 0.0
	e.cooldown = 100.0
	return e

# Points at a place and throws, then waits for the loop to land.
func throw_at(at: Vector2) -> void:
	var to: Vector2 = at - g.player.pos2
	want = {"aim": to.normalized(), "pull": to, "far": to.length(), "throw": true}
	await frames(25)
	want.throw = false
	for i in 150:
		await process_frame
		if g.hook.state == "stuck" and g.hook._cinch <= 0.0:
			break
		if i > 20 and g.hook.state == "off":
			break
	await frames(5)

func hold(seconds: float) -> void:
	want.throw = true
	want.pull = Vector2.ZERO
	await frames(int(seconds * 60))
	want.throw = false
	await frames(5)

func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1
