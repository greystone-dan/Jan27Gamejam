extends Node3D
# Dresses a human enemy for the game. It stands in for machine.gd: enemy.gd does the thinking and
# calls the same things on either one.
const Human := preload("res://scripts/human/human.gd")

# What each one is: the thinking it borrows, and its numbers.
const KINDS := {
	"raider": {"mind": "gunner", "body": "raider", "hp": 42.0, "r": 0.42, "speed": 5.0, "mass": 0.8, "flank": 1.0},
	"trooper": {"mind": "gunner", "body": "gunner", "hp": 52.0, "r": 0.42, "speed": 4.4, "mass": 0.8, "flank": 0.3},
	"brute": {"mind": "loader", "body": "brute", "hp": 190.0, "r": 0.55, "speed": 3.0, "mass": 1.7, "flank": 0.0}}

var game: Node
var h: Human
var low := 0.0
var downed := 0.0
# Only machines use these, but the thinking sets them.
var wound := 0.0
var struck := 0.0
var glow := 0.0
var grown := 99
var _torch: SpotLight3D
var _kick := 0.0
var _jolt := 0.0
var _last := 0.0
var _anim := ""

# The browser build leaves the bodies out, to stay small.
static func here() -> bool:
	return ResourceLoader.exists("res://assets/humans/raider_lite.glb")

func build(kind: String, _eyes: Material) -> void:
	h = Human.make(KINDS[kind].body, true)
	# It lives beside the blood from the start, and is only carried along: a body that changes parents
	# on its last frame loses its skin.
	game.gore().add_child(h)
	_carry()
	h.bled.connect(game.gore().spray)
	# A torch taped to the gun, so you see them come and where they look.
	_torch = SpotLight3D.new()
	_torch.light_color = Color(1.0, 0.86, 0.62)
	_torch.light_energy = 9.0
	_torch.spot_range = 7.5
	_torch.spot_angle = 24.0
	_torch.light_volumetric_fog_energy = 1.5
	_torch.position = Vector3(0.12, 1.35, -0.45)
	_torch.rotation.x = -0.28
	add_child(_torch)
	var near := OmniLight3D.new()
	near.light_color = Color(1.0, 0.7, 0.45)
	near.light_energy = 3.0
	near.omni_range = 2.6
	near.position = Vector3(0, 2.0, -0.6)
	near.light_volumetric_fog_energy = 0.0
	add_child(near)

# They were modelled facing the other way.
func _carry() -> void:
	h.global_transform = global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)

func _process(_delta: float) -> void:
	if h and is_inside_tree():
		_carry()

func _exit_tree() -> void:
	if is_instance_valid(h):
		h.queue_free()
	h = null

func _play(anim: String, blend := 0.18, speed := 1.0) -> void:
	if _anim != anim:
		_anim = anim
		h.play(anim, blend)
	h.player.speed_scale = speed

func move(delta: float, _here: Vector3, vel: Vector2, state: String, _turn := 0.0, _face := Vector2.ZERO) -> void:
	_kick -= delta
	_jolt -= delta
	if delta <= 0.0:
		if _anim == "":
			_play("Pistol_Idle", 0.0)
			h.player.advance(0.4)
		h.player.speed_scale = 0.0
		return
	var fast := vel.length()
	_torch.position.y = 1.35 - 0.5 * low
	_torch.visible = downed < 0.05
	if downed > 0.05:
		_play("Jump", 0.12, 1.3)
	elif _kick > 0.0:
		pass
	elif state == "butt":
		_play("Punch_Cross", 0.1, 1.4)
	elif state == "windup":
		_play("Crouch_Idle", 0.15, 2.0)
	elif state == "charge":
		_play("Sprint", 0.1, 1.5)
	elif state in ["peek", "fire"]:
		_play("Pistol_Aim_Neutral", 0.12)
	elif _jolt > 0.0:
		_play("Hit_Chest", 0.06, 1.5)
	elif low > 0.5:
		_play("Crouch_Fwd" if fast > 0.6 else "Crouch_Idle", 0.2, maxf(1.0, fast / 1.6) if fast > 0.6 else 1.0)
	elif fast > 2.4:
		_play("Jog_Fwd", 0.2, clampf(fast / 3.6, 0.7, 1.6))
	elif fast > 0.35:
		_play("Walk", 0.2, clampf(fast / 1.3, 0.6, 1.8))
	else:
		_play("Pistol_Idle", 0.25)

# It fired.
func kick() -> void:
	_kick = 0.16
	_anim = "shot"
	h.player.stop(true)
	h.play("Pistol_Shoot", 0.03)
	h.player.speed_scale = 1.6

func hit(_dir: Vector2, _turn: float, amount: float) -> void:
	_last = amount
	# The club does little harm with some of its blows, but every one of them should draw blood.
	var club: bool = game.club.busy() and h.global_position.distance_to(game.player.position) < 3.6
	if amount > 6.0 or club:
		_jolt = 0.25
		var way := Vector3(_dir.x, 0, _dir.y)
		var at := h.global_position + Vector3.UP * randf_range(1.0, 1.35)
		game.gore().struck(at, way, maxf(amount, 20.0) if club else amount)
		h.hit(at - way * 0.16, way, 0.09)

# Blood where a shot went in.
func scar(at: Vector3, way: Vector3, strength: float, _groove: bool, _inward := Vector3.ZERO) -> Vector3:
	h.hit(at, (way * 0.7 + Vector3.UP * 0.2).normalized(), 0.05 + 0.05 * strength)
	return at

func targets(_here: Vector2) -> Array:
	return []

func facing(_dir: Vector2) -> int:
	return -1

func wound_limb(_i: int, _amount: float, _dir: Vector2, _world: Node3D) -> bool:
	return false

func lost() -> int:
	return 0

func attach() -> bool:
	return false

# Thrown by something real: the cable, a crane load.
func e_flung() -> bool:
	return get_parent().get_parent().push.length() > 9.0 and game.fight.victim == null and not game.club.busy()

# Dead. How it goes depends on what did it: the club cuts or smashes, a blast throws it to pieces, and
# shots drop it, sometimes without a limb.
func burst(dir: Vector2, _world: Node3D) -> void:
	_carry()
	game.gore().take(h)
	h.player.speed_scale = 1.0
	var d := Vector3(dir.x, 0, dir.y)
	var at := h.global_position
	var chest := at + Vector3.UP * randf_range(1.0, 1.35)
	var clubbed: bool = (game.club.busy() or game.fight.victim != null) and Vector2(at.x, at.z).distance_to(game.player.pos2) < 3.6
	# With a wall near enough behind, the blow is made to carry them into it: that is the thing to see.
	var wall: Dictionary = game.level.strike(Vector2(at.x, at.z), Vector2(at.x, at.z) + dir.normalized() * 5.0, []) if clubbed else {}
	var reach: bool = not wall.is_empty() and (wall.i < 0 or not game.level.low[wall.i])
	game.gore().leash = (wall.t * 5.0 + 0.6) if reach else 2.8
	if e_flung():
		game.gore().leash = 9.0
	if clubbed:
		game.gore().lamp(at + d * (wall.t * 5.0 - 0.6 if reach else 1.0))
	if clubbed and (game.club.was_heavy or game.fight.victim != null):
		h.impact(chest - d * 0.1, d * (14.0 if reach else 4.5), 3.0 if randf() < 0.5 else 2.0)
	elif clubbed:
		# The live loop goes through: across the body, or through the neck or an arm on the way.
		var side := Vector3(-d.z, 0, d.x)
		var tilt := (Vector3.UP + side * randf_range(-0.6, 0.6) + d * randf_range(-0.25, 0.25)).normalized()
		h.slice(at + Vector3.UP * ([1.1, 1.25, 1.58].pick_random() as float), tilt, d * (9.0 if reach else 3.0) + Vector3.UP * 1.5, true)
		h.ragdoll(d * (10.0 if reach else 4.5) + Vector3.UP * (2.0 if reach else 1.0))
	elif _last >= 40.0:
		# A blast, or something as big: it comes apart, and paints the floor all round.
		h.impact(chest, d * 5.5, 3.0)
		if randf() < 0.6:
			h.burst_head(d * 4.0)
		game.gore().blown(chest)
	else:
		if not clubbed:
			game.gore().lamp(chest + d * 0.9)  # lit at once, or the first second of it is lost in the dark
		var roll := randf()
		if roll < 0.18:
			h.burst_head(d * 4.0)
		elif roll < 0.45:
			h.sever(["elbow_L", "elbow_R", "knee_L", "knee_R", "shoulder_L"].pick_random(), d * 3.0)
		elif roll < 0.75:
			h.blow_out(chest - d * 0.12, randf_range(0.095, 0.125))
		# Flung by the cable or into a wall, it keeps the speed it had.
		var e: Node = get_parent().get_parent()
		# Only a real throw carries it far. Shot dead, it drops close by, where you can see what was done.
		var flung: bool = e.push.length() > 9.0
		var flying: Vector2 = e.push if flung else dir * (2.2 + minf(_last * 0.05, 1.8))
		h.ragdoll(Vector3(flying.x, 0.6 + flying.length() * 0.12, flying.y).limit_length(13.0 if flung else 5.0), chest)
		game.gore().through(chest, d)
	game.gore().pool(h)
	h = null
