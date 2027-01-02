extends Node3D
# The plasma coil: while he holds block, the club's loop spins up a curved field in front of him.
# Shots that enter it are bent. Raise it just in time and each one whips round and goes back to whoever
# fired it; hold it and they slide past. Every shot drains it, and an empty coil has to charge again.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const HIGH := 0.95
const HITS := 6

var game: Node
var power := 0.0                 # how far it has spun up
var charge := 1.0
var spent := false
var held := 0.0
var face := Vector2(0, -1)
var tint := Color(0.2, 0.7, 1.0)
var hits: Array = []             # [direction in the field, age]
var _mat: ShaderMaterial
var _dome: MeshInstance3D
var _lamp: OmniLight3D
var _bolt: ShaderMaterial

func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/wind/coil.gdshader")
	_mat.render_priority = 30
	var ball := SphereMesh.new()
	ball.radial_segments = 48
	ball.rings = 24
	_dome = B.node(self, ball, _mat, Vector3.ZERO)
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.visible = false
	_lamp = B.lamp(self, tint, 0.0, 6.0, Vector3.ZERO)
	_bolt = ShaderMaterial.new()
	_bolt.shader = preload("res://shaders/tracer.gdshader")
	_bolt.set_shader_parameter("bright", 1.5)
	_bolt.render_priority = 26

func reach() -> float:
	return float(T.v.coil_size)

func up() -> bool:
	return power > 0.35 and not spent

func step(delta: float) -> void:
	var who: Node3D = game.player
	var on: bool = float(T.v.coil_size) > 0.1 and game.mode == "play" and game.club.combo.move in ["block", "block_hit", "parry", "parry_l"] and not spent
	held = held + delta if on else 0.0
	power = move_toward(power, 1.0 if on else 0.0, delta / (0.07 if on else 0.16))
	charge = minf(1.0, charge + delta * float(T.v.coil_refill) * (0.35 if on else 1.0))
	if spent and charge >= 0.5:
		spent = false
	tint = Color.from_hsv(float(T.v.volt_hue), 0.85, 1.0)
	_bolt.set_shader_parameter("tint", Vector3(tint.r + 0.1, tint.g + 0.1, tint.b + 0.1))
	face = game.club.face if on else face
	var at := Vector3(who.pos2.x, who.position.y + HIGH, who.pos2.y)
	global_position = at
	_dome.visible = power > 0.01 and not game.fx.dark
	for h in hits:
		h[1] += delta
	hits = hits.filter(func(h: Array) -> bool: return h[1] < 0.7)
	if not _dome.visible:
		_lamp.visible = false
		return
	rotation.y = atan2(-face.x, -face.y)
	_dome.scale = Vector3.ONE * reach() * 2.0 * (0.72 + 0.28 * ease(power, 0.3))
	var list := PackedVector4Array()
	for i in HITS:
		var h: Array = hits[i] if i < hits.size() else [Vector3.ZERO, 9.0]
		list.append(Vector4(h[0].x, h[0].y, h[0].z, h[1]))
	_mat.set_shader_parameter("hits", list)
	_mat.set_shader_parameter("tint", tint)
	_mat.set_shader_parameter("power", power)
	_mat.set_shader_parameter("charge", charge)
	_mat.set_shader_parameter("sharp", clampf(1.0 - held / maxf(0.01, window()), 0.0, 1.0) if on else 0.0)
	var d3 := Vector3(face.x, 0, face.y)
	_lamp.visible = true
	_lamp.position = Vector3(0, 0.1, -reach() * 0.8)
	_lamp.light_color = tint
	_lamp.light_energy = power * (0.5 + 1.7 * _flash()) * randf_range(0.8, 1.1)
	if on and randf() < delta * 7.0:
		# The loop feeds it: a thread of current jumps across now and then.
		var far := d3.rotated(Vector3.UP, randf_range(-1.1, 1.1)) * reach() * 0.97 + Vector3.UP * randf_range(-0.6, 0.7)
		game.fx.arc(at + d3 * 0.45, at + far, 0.07, 0.011, false, tint)
	var air: Node3D = game.fx.air
	if air and on:
		air.ion_color = tint
		# The field stirs the air into a slow wheel in front of him and lights whatever drifts through.
		var side := Vector3(-d3.z, 0, d3.x)
		var mid := at + d3 * reach() * 0.95
		air.puff(mid - side * 0.9 - d3 * 0.35, mid + side * 0.9 - d3 * 0.35, 0.3, Vector4.ZERO, {"ions": 1.3 * delta, "rag": 0.9, "swirl": 20.0 * delta, "vel": Vector3.UP * 0.6, "mix": 0.1})
		if randf() < delta * 26.0:
			var a := randf_range(-1.0, 1.0)
			air.sparks(at + d3.rotated(Vector3.UP, a) * reach() + Vector3.UP * randf_range(-0.7, 0.6), d3.rotated(Vector3.UP, a + PI * 0.5), 2, 4.0, 0.6, 0.5, 1.1, tint, {"wind": 3.0, "size": 0.7})

func _flash() -> float:
	var most := 0.0
	for h in hits:
		most = maxf(most, 1.0 - h[1] * 5.0)
	return most

# How long after raising it shots are sent straight back.
func window() -> float:
	return float(T.v.coil_snap)

# Bends one enemy shot. Returns true while the field has hold of it, so it cannot hurt him.
func bend(b: Dictionary, delta: float) -> bool:
	if b.has("bent"):
		_turn(b, delta)
		return true
	if not up():
		return false
	var from: Vector2 = b.p - game.player.pos2
	if from.length() > reach() + b.s * delta + 0.1 or from.length() < 0.3 or b.d.dot(from) > 0.0 or face.dot(from.normalized()) < 0.15:
		return false
	# Only those that would have come close.
	if absf(from.cross(b.d)) > reach():
		return false
	var snap := held <= window()
	var way := from.normalized()
	b.p = game.player.pos2 + way * reach()
	hits.push_front([Basis(Vector3.UP, rotation.y).inverse() * Vector3(way.x, 0.0, way.y), 0.0])
	hits = hits.slice(0, HITS)
	charge -= float(T.v.coil_cost) * (0.35 if snap else 1.0)
	var back: Vector2 = -b.d
	if snap:
		var foe := _aim_back(back)
		if foe:
			back = foe.pos2 - b.p
			b["foe"] = foe
	else:
		# It slides off to whichever side it was already going.
		back = (b.d as Vector2).rotated(signf(from.cross(b.d) + 0.0001) * randf_range(1.0, 1.7))
	b["bent"] = back.normalized()
	b["snap"] = snap
	b["turn"] = signf((b.d as Vector2).cross(back) + 0.0001)
	b.n.material_override = _bolt
	var at := Vector3(b.p.x, HIGH, b.p.y)
	var out := Vector3(way.x, 0.1, way.y)
	game.fx.arc(at, global_position + Vector3(face.x, -0.1, face.y) * 0.5, 0.09, 0.022)
	game.fx.spray(at, out, tint, 16 if snap else 8, 9.0, 1.0, 0.3)
	if game.fx.air:
		game.fx.air.puff(at, at + out * 0.2, 0.34, Vector4.ZERO, {"ions": 0.55 if snap else 0.3, "out": 6.0, "swirl": 9.0, "rag": 0.7})
	game.sfx.play("zap", -3.0 if snap else -8.0, 1.25 if snap else 0.9, 0.12, 30)
	if snap:
		game._freeze(28)
		game.camera_kick(-face * 0.12, 0.12)
	if charge <= 0.0:
		_burst()
	return true

# Whoever is nearest to the line the shot came in on.
func _aim_back(back: Vector2) -> Node:
	var best: Node = null
	var least := 0.6
	for e in game.enemies:
		if e.dead:
			continue
		var to: Vector2 = e.pos2 - game.player.pos2
		var off := absf(back.angle_to(to))
		if off < least:
			least = off
			best = e
	return best

func _turn(b: Dictionary, delta: float) -> void:
	# It swings round in a tight hook, dragging light behind it.
	if is_instance_valid(b.get("foe")):
		# The hook carries it off to one side, so it keeps lining up on them as it comes round.
		b["bent"] = ((b.foe.pos2 as Vector2) - b.p).normalized()
	var left: float = (b.d as Vector2).angle_to(b.bent)
	var step_: float = float(b.turn) * (30.0 if b.snap else 17.0) * delta
	var was: Vector2 = b.p
	if absf(left) <= absf(step_) + 0.02 or b.get("bending", 0.0) > 0.35:
		b.d = b.bent
		b["free"] = true
	else:
		b.d = (b.d as Vector2).rotated(step_)
	b["bending"] = b.get("bending", 0.0) + delta
	b.p += b.d * 24.0 * delta
	var air: Node3D = game.fx.air
	if air:
		air.puff(Vector3(was.x, HIGH, was.y), Vector3(b.p.x, HIGH, b.p.y), 0.2, Vector4.ZERO, {"ions": 9.0 * delta, "vel": Vector3(b.d.x, 0, b.d.y) * 5.0, "mix": 0.4})
		air.sparks(Vector3(b.p.x, HIGH, b.p.y), -Vector3(b.d.x, 0, b.d.y), 2, 5.0, 0.7, 0.3, 1.2, tint, {"wind": 2.0, "size": 0.8})

# Too many at once: the field breaks with a clap that throws the smoke and anyone close.
func _burst() -> void:
	charge = 0.0
	spent = true
	var at := global_position + Vector3(face.x, 0, face.y) * reach() * 0.7
	game.fx.light(at, tint, 9.0, 8.0, 0.18)
	game.fx.spray(at, Vector3(face.x, 0.4, face.y), tint, 50, 13.0, 1.1, 0.4)
	if game.fx.air:
		game.fx.air.puff(at, at, 1.1, Vector4.ZERO, {"out": 14.0, "ions": 2.0, "swirl": 10.0, "rag": 0.8})
		game.fx.wave(at, 2.6, 5.0, 0.7, 0.25)
	game.sfx.play("zap", 2.0, 0.5)
	game.hud.say("COIL EMPTY", 0.8)
	for e in game.enemies:
		var to: Vector2 = e.pos2 - game.player.pos2
		if not e.dead and to.length() < 2.8 and face.dot(to.normalized()) > 0.1:
			e.trip()
			e.push += to.normalized() * 8.0 / e.mass
