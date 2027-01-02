extends Node3D
# Glowing repair cells that wrecked robots drop, more often the worse off he is. Walk near and they
# come to him.
const B := preload("res://scripts/build.gd")
const HEALS := 15.0
const LASTS := 25.0
const CHANCE := {"scrapper": 0.18, "gunner": 0.35, "drone": 0.2, "loader": 1.0, "assembler": 1.0}
const GREEN := Color(0.25, 1.0, 0.55)

var game: Node
var cells: Array = []
# Goes up with every wreck that drops nothing, so bad luck never lasts.
var _luck := 0.0

func drop(type: String, at: Vector2) -> void:
	if not CHANCE.has(type) or cells.size() >= 8:
		return
	var need: float = clampf(1.15 - game.player.hp / 100.0, 0.0, 1.0)
	_luck += float(CHANCE[type]) * (0.35 + 2.2 * need)
	if _luck < 1.0 or need <= 0.15:
		_luck = minf(_luck, 1.0)
		return
	_luck = 0.0
	put(at)

func put(at: Vector2) -> void:
	var n := Node3D.new()
	add_child(n)
	B.tube(n, 0.075, 0.075, 0.26, B.unshaded(Color(0.2, 1.15, 0.5)))
	for y in [-0.15, 0.15]:
		B.tube(n, 0.1, 0.1, 0.06, B.mat(Color(0.12, 0.13, 0.13), 0.7, 0.5), Vector3(0, y, 0))
	var lamp: OmniLight3D = B.lamp(n, GREEN, 0.8, 2.4, Vector3(0, 0.1, 0))
	lamp.shadow_enabled = false
	n.position = Vector3(at.x, 0.7, at.y)
	cells.append({"n": n, "p": at, "v": Vector2.from_angle(randf() * TAU) * 2.0, "t": 0.0})

func step(delta: float) -> void:
	var p: Node = game.player
	for i in range(cells.size() - 1, -1, -1):
		var c: Dictionary = cells[i]
		c.t += delta
		var to: Vector2 = p.pos2 - c.p
		var d := to.length()
		var wanted: bool = p.hp < 100.0 and c.t > 0.4 and game.mode == "play"
		if wanted and d < 2.8:
			c.v = c.v.lerp(to / maxf(d, 0.01) * 11.0, minf(1.0, delta * 7.0))
		else:
			c.v *= exp(-delta * 4.0)
		c.p = game.level.resolve(c.p + c.v * delta, 0.15)
		var n: Node3D = c.n
		n.position = Vector3(c.p.x, 0.45 + 0.07 * sin(c.t * 3.0), c.p.y)
		n.rotation = Vector3(0.5, c.t * 2.0, 0)
		# Blinks before it goes out.
		n.visible = c.t < LASTS - 5.0 or fmod(c.t, 0.4) < 0.25
		if wanted and d < 0.75:
			p.hp = minf(100.0, p.hp + HEALS)
			game.hud.healed = 1.0
			game.sfx.play("reload", -3.0, 1.7)
			game.fx.spray(p.position + Vector3.UP, Vector3.UP, GREEN, 12, 4.0, 0.9, 0.3)
		elif c.t < LASTS:
			continue
		n.queue_free()
		cells.remove_at(i)
