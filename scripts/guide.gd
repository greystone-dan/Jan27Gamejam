extends Node3D
# Finding your way round a big level: a run of lights along the floor toward wherever the step
# wants you, and a board of lamps that shows which breakers are live.
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const FONT := preload("res://assets/fonts/chakra_petch_600.woff2")
const EVERY := 1.6 # metres between lights
const MOST := 14
const NEAR := 2.5 # none this close to your feet
const LIT := Color(0.3, 0.9, 1.0)

var z: Node # the puzzle
var _lights: MultiMesh
var _path := PackedVector2Array()
var _wait := 0.0
var _time := 0.0
var _board: Array = []

func build(of: Node) -> void:
	z = of
	var dash := PlaneMesh.new()
	dash.size = Vector2(0.14, 0.42)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	dash.material = m
	_lights = MultiMesh.new()
	_lights.transform_format = MultiMesh.TRANSFORM_3D
	_lights.use_colors = true
	_lights.mesh = dash
	_lights.instance_count = MOST
	_lights.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.multimesh = _lights
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	if z.info.has("board"):
		_build_board(z.info.board)

# One lamp for each breaker, on a plate by the winch.
func _build_board(at: Vector2) -> void:
	var steel := S.worn("post_dark", Color(0.08, 0.08, 0.08), 0.4, 0.5, {"scale": 2.0})
	var wide: float = z.cleats.size() * 0.8
	B.box(self, Vector3(wide + 0.3, 1.5, 0.18), steel, Vector3(at.x, 0.75, at.y))
	z._solid(Rect2(at - Vector2(wide / 2.0 + 0.15, 0.1), Vector2(wide + 0.3, 0.2)))
	for i in z.cleats.size():
		var x: float = at.x - wide / 2.0 + 0.4 + i * 0.8
		var glow := B.mat(Color(0.05, 0.01, 0.01), 0.0, 0.5, Color(1.0, 0.12, 0.05), 2.0)
		B.ball(self, 0.17, glow, Vector3(x, 1.22, at.y + 0.12))
		_word(str(i + 1), Vector3(x, 0.72, at.y + 0.1), 96)
		var l := B.lamp(self, Color(1.0, 0.12, 0.05), 0.5, 2.0, Vector3(x, 1.3, at.y + 0.5))
		_board.append({"m": glow, "l": l, "on": false})
	_word("BREAKERS", Vector3(at.x, 1.75, at.y), 64)

func _word(text: String, at: Vector3, size: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = FONT
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = Color(0.85, 0.82, 0.72)
	l.position = at
	add_child(l)

func _process(delta: float) -> void:
	_time += delta
	for i in _board.size():
		var on: bool = z.cleats[i].fast
		if on != _board[i].on:
			_board[i].on = on
			var c := Color(0.2, 1.0, 0.45) if on else Color(1.0, 0.12, 0.05)
			_board[i].m.emission = c
			_board[i].l.light_color = c
	var game: Node = z.game
	var goal: Vector2 = z.goal_at() if game.mode == "play" else Vector2.INF
	_wait -= delta
	if goal == Vector2.INF:
		_path = PackedVector2Array()
	elif _wait <= 0.0:
		_wait = 0.3
		_path = z.level.route(game.player.pos2, goal, 0.45)
	_draw_lights()

func _draw_lights() -> void:
	var count := 0
	var along := 0.0
	var next := NEAR
	for i in _path.size() - 1:
		var a := _path[i]
		var b := _path[i + 1]
		var length := a.distance_to(b)
		while length > 0.01 and next <= along + length and count < MOST:
			var p := a.lerp(b, (next - along) / length)
			# Each points the way along; a pulse runs toward the goal, and the far ones fade.
			var way := _path[mini(i + 3, _path.size() - 1)] - _path[maxi(i - 2, 0)]
			var turn := Basis(Vector3.UP, atan2(way.x, way.y))
			_lights.set_instance_transform(count, Transform3D(turn, Vector3(p.x, 0.03, p.y)))
			var pulse := pow(0.5 + 0.5 * sin(next * 1.4 - _time * 6.0), 3.0)
			var c := LIT
			c.a = (0.3 + 0.7 * pulse) * (1.0 - float(count) / MOST * 0.7)
			_lights.set_instance_color(count, c)
			count += 1
			next += EVERY
		along += length
	_lights.visible_instance_count = count
