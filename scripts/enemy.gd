extends Node3D
# Four enemy types, an explosive barrel and practice targets.
#  gunner:  a rifle robot that runs to cover, ducks, pops up and fires bursts
#  drone:   a floating robot that keeps its distance and fires slow bolts
#  stump:   drags itself along on five limbs and lunges
#  clump:   rooted tentacles that slam down over cover, and drag you out of it if you hide
#  brute:   flesh fused into a machine frame; winds up, then charges
#  barrel:  does not move; explodes
#  dummy:   a practice target that cannot die and shows the damage you deal
#  mover:   the same, sliding from side to side
const S := preload("res://scripts/surface.gd")
const T := preload("res://scripts/tune.gd")
const Flesh := preload("res://scripts/flesh.gd")
const B := preload("res://scripts/build.gd")

const STATS := {
	"gunner": {"hp": 60.0, "r": 0.48, "speed": 4.6, "mass": 1.4, "y": 0.9},
	"drone": {"hp": 55.0, "r": 0.5, "speed": 4.0, "mass": 1.0, "y": 1.0},
	"stump": {"hp": 90.0, "r": 0.5, "speed": 3.4, "mass": 1.6, "y": 0.0},
	"clump": {"hp": 280.0, "r": 0.75, "speed": 0.0, "mass": 200.0, "y": 0.0},
	"brute": {"hp": 320.0, "r": 0.95, "speed": 2.6, "mass": 4.5, "y": 1.1},
	"barrel": {"hp": 30.0, "r": 0.5, "speed": 0.0, "mass": 100.0, "y": 0.7},
	"dummy": {"hp": 1.0, "r": 0.48, "speed": 0.0, "mass": 4.0, "y": 0.9},
	"mover": {"hp": 1.0, "r": 0.48, "speed": 3.5, "mass": 4.0, "y": 0.9},
}

# Held off for a moment after touching a tight cable.
var shocked := 0.0
# Goes for the cable instead of the robot.
var chews := false
var type := "drone"
var hp := 1.0
var radius := 0.5
var speed := 3.0
var mass := 1.0
var height := 1.0
var vel := Vector2.ZERO
var push := Vector2.ZERO
var state := "move"
var timer := 0.0
var cooldown := 1.5
var hit_flash := 0.0
var stagger := 0.0
var born := 0.6
var strafe := 1.0
var time := 0.0
var dead := false
var crouched := false
var cover := -1
var spot := Vector2.ZERO
var burst := 0
var upper: Node3D
var flanker := false
# Damage taken while ducked: bullets are coming through the cover.
var rattled := 0.0
var flesh: Node3D
var line: MeshInstance3D
var grabbing := false
var avoid := -1
# Practice targets: where they stand, how far they have been knocked, and damage taken.
var home := Vector2.ZERO
var start := Vector2.ZERO
var knocked := Vector2.ZERO
var taken := 0.0
var taken_time := 0.0
var quiet := 9.0

var body: Node3D
var legs: Array[Node3D] = []
var flash_mat: StandardMaterial3D
var meshes: Array[MeshInstance3D] = []
var eye_mat: StandardMaterial3D

var pos2: Vector2:
	get:
		return Vector2(position.x, position.z)
	set(v):
		position.x = v.x
		position.z = v.y

func setup(kind: String, at: Vector2) -> void:
	type = kind
	var s: Dictionary = STATS[kind]
	hp = s.hp
	chews = kind == "stump" and randf() < float(T.v.chewers)
	if kind == "stump" or kind == "clump":
		hp = T.v[kind + "_health"]
	radius = s.r
	speed = s.speed * randf_range(0.9, 1.1)
	mass = s.mass
	height = s.y
	pos2 = at
	strafe = 1.0 if randf() < 0.5 else -1.0
	time = randf() * 10.0
	cooldown = randf_range(0.8, 2.2)
	flanker = randf() < float(T.v.enemy_flank)
	home = at
	start = at
	if kind == "barrel":
		born = 0.0
	body = Node3D.new()
	add_child(body)
	flash_mat = B.unshaded(Color(1.6, 1.5, 1.4))
	if is_flesh():
		_build_flesh()
	else:
		call("_build_" + ("dummy" if practice() else kind))
		_collect(body)

func is_flesh() -> bool:
	return type == "stump" or type == "clump"

func practice() -> bool:
	return type == "dummy" or type == "mover"

func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			meshes.append(c)
			c.set_meta("mat", c.material_override)
		_collect(c)

func _build_gunner() -> void:
	var shell := B.mat(Color(0.42, 0.4, 0.42), 0.55, 0.32, Color(0.12, 0.01, 0.01), 0.6)
	var dark := B.mat(Color(0.06, 0.065, 0.075), 0.7, 0.4)
	eye_mat = B.mat(Color(0.2, 0.0, 0.0), 0, 1, Color(1.0, 0.12, 0.08), 3.0)
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0.2 * side, -0.3, 0)
		body.add_child(leg)
		B.box(leg, Vector3(0.2, 0.55, 0.24), dark, Vector3(0, -0.24, 0))
		B.box(leg, Vector3(0.25, 0.12, 0.4), shell, Vector3(0, -0.54, -0.05))
		legs.append(leg)
	upper = Node3D.new()
	body.add_child(upper)
	B.box(upper, Vector3(0.66, 0.6, 0.44), shell, Vector3(0, 0.02, 0))
	B.ball(upper, 0.23, shell, Vector3(0, 0.52, 0))
	B.box(upper, Vector3(0.3, 0.07, 0.08), eye_mat, Vector3(0, 0.54, -0.2))
	B.box(upper, Vector3(0.16, 0.18, 0.8), dark, Vector3(0.36, 0.02, -0.35))
	B.tube(upper, 0.045, 0.045, 0.4, dark, Vector3(0.36, 0.05, -0.9), Vector3(PI / 2, 0, 0))
	for side in [-1.0, 1.0]:
		B.ball(upper, 0.17, dark, Vector3(0.43 * side, 0.22, 0))
	B.box(upper, Vector3(0.34, 0.08, 0.06), eye_mat, Vector3(0, 0.16, 0.23))
	# A red glow that marks it out in the dark, even ducked.
	B.lamp(body, Color(1.0, 0.15, 0.1), 0.9, 2.6, Vector3(0, 1.0, 0))

# Pick free cover that faces the player from a useful distance.
func _find_cover(game: Node) -> void:
	var level: Node = game.level
	var taken := []
	for e in game.enemies:
		if e != self and e.type == "gunner" and e.cover >= 0:
			taken.append(e.cover)
	var best := -1
	var best_score := INF
	var threat: Vector2 = game.player.pos2
	for i in level.walls.size():
		if not level.low[i] or taken.has(i) or i == cover or i == avoid:
			continue
		var at: Vector2 = level.cover_spot(i, threat, radius)
		var range_ := at.distance_to(threat)
		if range_ < 5.5 or range_ > 15.0 or level.resolve(at, radius).distance_to(at) > 0.1:
			continue
		var score := pos2.distance_to(at) + absf(range_ - 9.0) * 0.6 + randf() * 3.0
		# Wood stops less than it seems to.
		score += {"wood": 2.5, "metal": -1.0}.get(level.kind_of(i), 0.0)
		# A flanker hunts for an angle your cover does not block.
		if flanker and level.ray(at, threat, level.near_cover(at)) > 1.0:
			score -= 6.0
		if score < best_score:
			best_score = score
			best = i
	cover = best
	if best >= 0:
		spot = level.cover_spot(best, threat, radius, randf_range(-0.8, 0.8))
		state = "move"
		timer = 5.0

func _gunner(game: Node, delta: float, dir: Vector2, dist: float) -> Vector2:
	var want := Vector2.ZERO
	crouched = false
	if cover >= 0:
		var level: Node = game.level
		var lost: bool = not level.shelters(cover, spot if state == "move" else pos2, radius + 0.7)
		if lost or rattled > 14.0:
			# The cover broke, or bullets come through it: run for another.
			avoid = cover
			rattled = 0.0
			cover = -1
			eye_mat.emission_energy_multiplier = 3.0
			state = "move"
			_find_cover(game)
	match state:
		"move":
			if cover < 0:
				_find_cover(game)
				if cover < 0:
					# Nothing free: stand and fight.
					if cooldown <= 0.0 and dist < 14.0:
						state = "peek"
						timer = float(T.v.enemy_warn)
					return dir if dist > 9.0 else Vector2.ZERO
			if pos2.distance_to(spot) < 0.35 or timer <= 0.0:
				state = "hide"
				timer = randf_range(0.6, 1.6)
			else:
				want = game.level.steer(pos2, spot, radius)
		"hide":
			crouched = cover >= 0
			# Move if the player has got round the cover.
			var flanked: bool = cover < 0 or game.level.ray(game.player.pos2, pos2, game.level.near_cover(game.player.pos2)) > 1.0
			if flanked or dist < 3.0:
				cover = -1
				_find_cover(game)
				state = "move"
			elif timer <= 0.0:
				if game.player.hidden_time > 3.5 and game.grenade_wait <= 0.0 and dist < 15.0:
					game.throw_grenade(pos2)
					timer = 1.2
					return want
				# No more than two fire at once, so the others can be answered.
				var firing := 0
				for e in game.enemies:
					if e != self and e.type == "gunner" and (e.state == "peek" or e.state == "fire"):
						firing += 1
				if firing >= int(T.v.enemy_guns):
					timer = 0.3
					return want
				state = "peek"
				timer = float(T.v.enemy_warn)
				game.sfx.play("click", -8.0, 1.8)
		"peek":
			eye_mat.emission_energy_multiplier = 3.0 + (1.0 - timer / float(T.v.enemy_warn)) * 7.7
			if timer <= 0.0:
				state = "fire"
				burst = int(T.v.enemy_burst)
				timer = 0.0
		"fire":
			if timer <= 0.0:
				if burst > 0:
					burst -= 1
					timer = float(T.v.enemy_gap)
					# Lead a moving target.
					var ahead: Vector2 = game.player.pos2 + game.player.vel * (dist / float(T.v.enemy_bullet)) * 0.8
					var at_you := (ahead - pos2).normalized()
					game.enemy_shot(pos2 + at_you * 0.7, at_you.rotated(deg_to_rad(float(T.v.enemy_miss)) * randf_range(-1.0, 1.0)), game.level.near_cover(pos2))
				else:
					eye_mat.emission_energy_multiplier = 3.0
					cooldown = randf_range(1.0, 2.0)
					if cover < 0 or randf() < 0.3:
						_find_cover(game)
						state = "move"
					else:
						state = "hide"
						timer = randf_range(0.8, 1.8)
	return want

func _build_drone() -> void:
	var shell := B.mat(Color(0.62, 0.66, 0.74), 0.25, 0.4)
	var dark := B.mat(Color(0.12, 0.13, 0.15), 0.6, 0.5)
	eye_mat = B.mat(Color(0.2, 0.05, 0.02), 0, 1, Color(1.0, 0.35, 0.05), 3.0)
	B.box(body, Vector3(0.75, 0.42, 0.8), shell)
	B.box(body, Vector3(0.5, 0.2, 0.5), dark, Vector3(0, 0.3, 0.05))
	B.ball(body, 0.15, eye_mat, Vector3(0, 0, -0.42))
	for side in [-1.0, 1.0]:
		B.tube(body, 0.28, 0.28, 0.12, dark, Vector3(0.62 * side, 0.05, 0))
		B.box(body, Vector3(0.14, 0.14, 0.7), dark, Vector3(0.3 * side, -0.2, -0.25))

# The flesh enemies draw themselves: see flesh.gd.
func _build_flesh() -> void:
	flesh = Flesh.new()
	body.add_child(flesh)
	flesh.build(type)

func _build_brute() -> void:
	var steel := B.mat(Color(0.48, 0.5, 0.55), 0.25, 0.45)
	var flesh := B.mat(Color(0.48, 0.1, 0.11), 0.0, 0.28, Color(0.35, 0.02, 0.03), 0.7)
	eye_mat = B.mat(Color(0.2, 0.0, 0.0), 0, 1, Color(1.0, 0.08, 0.05), 3.0)
	B.box(body, Vector3(1.3, 0.9, 1.1), steel)
	B.ball(body, 0.72, flesh, Vector3(0, 0.45, 0.15))
	B.ball(body, 0.42, flesh, Vector3(0.55, 0.65, -0.1))
	B.box(body, Vector3(0.7, 0.18, 0.1), eye_mat, Vector3(0, 0.15, -0.58))
	B.box(body, Vector3(0.38, 0.38, 1.3), steel, Vector3(-0.86, -0.1, -0.2))
	for j in 6:
		B.ball(body, 0.24 - j * 0.022, flesh, Vector3(0.82 + sin(j * 0.9) * 0.15, -j * 0.12, -j * 0.18))
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0.45 * side, -0.55, 0)
		body.add_child(leg)
		B.box(leg, Vector3(0.36, 0.7, 0.5), steel, Vector3(0, -0.2, 0))
		legs.append(leg)

func _build_barrel() -> void:
	var red := S.worn("barrel", Color(0.5, 0.07, 0.04), 0.4, 0.5, {"rust": 0.9, "scuffs": 1.0, "scale": 2.0, "carried": true})
	B.tube(body, 0.45, 0.45, 1.3, red)
	B.tube(body, 0.48, 0.48, 0.14, S.worn("barrel_band", Color(0.65, 0.42, 0.06), 0.0, 0.7, {"grime": 0.8, "scale": 2.5, "carried": true}), Vector3(0, 0.25, 0))
	B.tube(body, 0.47, 0.47, 0.1, B.mat(Color(0.1, 0.1, 0.1), 0.6, 0.4), Vector3(0, -0.4, 0))

# A round target on a post, with a head.
func _build_dummy() -> void:
	var pale := S.worn("target", Color(0.55, 0.51, 0.43), 0.0, 0.8, {"grime": 0.8, "scale": 2.0, "carried": true})
	var ring := B.mat(Color(0.55, 0.05, 0.03), 0.0, 0.7, Color(0.8, 0.08, 0.03), 0.25)
	var dark := B.mat(Color(0.1, 0.1, 0.11), 0.6, 0.45)
	B.tube(body, 0.36, 0.42, 0.1, dark, Vector3(0, -0.84, 0))
	B.tube(body, 0.06, 0.06, 0.9, dark, Vector3(0, -0.45, 0))
	B.box(body, Vector3(0.74, 0.78, 0.26), pale, Vector3(0, 0.1, 0))
	B.ball(body, 0.21, pale, Vector3(0, 0.7, 0))
	for side in [-1.0, 1.0]:
		B.tube(body, 0.22, 0.22, 0.02, ring, Vector3(0, 0.12, 0.14 * side), Vector3(PI / 2, 0, 0))
		B.tube(body, 0.12, 0.12, 0.03, pale, Vector3(0, 0.12, 0.14 * side), Vector3(PI / 2, 0, 0))
	if type == "mover":
		B.box(body, Vector3(0.9, 0.1, 0.3), ring, Vector3(0, -0.72, 0))

func _practice(delta: float, game: Node) -> void:
	quiet += delta
	taken_time += delta if quiet < 1.0 else 0.0
	if type == "mover" and not game.still:
		var ahead := home + Vector2(strafe * speed * float(T.v.enemy_speed) * delta, 0)
		if absf(ahead.x - start.x) > 3.5 or game.level.resolve(ahead, radius).distance_to(ahead) > 0.01:
			strafe = -strafe
		else:
			home = ahead
	push = push.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))
	knocked = knocked.lerp(Vector2.ZERO, minf(1.0, delta * 5.0)) + push * delta
	pos2 = game.level.resolve(home + knocked, radius)
	position.y = height
	# Rock back when hit.
	var flat: Vector2 = (-knocked).rotated(rotation.y)
	body.rotation.x = clampf(-flat.y * 0.9, -0.5, 0.5)
	body.rotation.z = clampf(flat.x * 0.9, -0.5, 0.5)
	var to: Vector2 = game.player.pos2 - pos2
	rotation.y = atan2(-to.x, -to.y)

# A red strip on the floor shows where the blow will land.
func _warn_line(game: Node, show: bool, at := Vector2.ZERO) -> void:
	if not line:
		line = B.node(game.world, PlaneMesh.new(), B.unshaded(Color(1.0, 0.1, 0.05, 0.3), true))
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tree_exiting.connect(line.queue_free)
	line.visible = show
	if show:
		var to := at - pos2
		line.position = Vector3(pos2.x + to.x / 2, 0.05, pos2.y + to.y / 2)
		line.rotation.y = atan2(to.x, to.y)
		line.scale = Vector3(0.45 if grabbing else 0.3, 1, to.length() / 2)

func _clump(delta: float, game: Node, dir: Vector2, dist: float) -> void:
	var reach := float(T.v.clump_reach)
	match state:
		"move":
			flesh.wound = move_toward(flesh.wound, 0.0, delta * 3.0)
			flesh.struck = move_toward(flesh.struck, 0.0, delta * 2.2)
			flesh.glow = move_toward(flesh.glow, 0.0, delta * 2.0)
			if cooldown <= 0.0 and dist < reach and flesh.struck <= 0.0 and game.player.hp > 0.0:
				var arm: int = flesh.pick_striker(dir)
				# Tall walls stop it; low cover does not.
				if arm < 0 or game.level.ray(pos2, game.player.pos2, game.level.all_low()) <= 1.0:
					cooldown = 0.4
					return
				flesh.striker = arm
				grabbing = game.player.hidden_time > float(T.v.clump_grab)
				state = "rear"
				timer = float(T.v.clump_warn) * (1.25 if grabbing else 1.0)
				game.sfx.play("squelch", -2.0, 0.5)
				game.sfx.play("spawn", -10.0, 0.5)
		"rear":
			var whole: float = float(T.v.clump_warn) * (1.25 if grabbing else 1.0)
			var k := clampf(1.0 - timer / whole, 0.0, 1.0)
			flesh.wound = k
			flesh.glow = k * 0.9
			# It follows you, then commits for the last moment.
			if timer > 0.22:
				spot = game.player.pos2 + dir * 0.4
				if spot.distance_to(pos2) > reach:
					spot = pos2 + (spot - pos2).normalized() * reach
			flesh.target = Vector3(spot.x - pos2.x, 0, spot.y - pos2.y)
			_warn_line(game, true, spot)
			if timer <= 0.0:
				state = "slam"
				timer = 0.13
		"slam":
			flesh.struck = clampf(1.0 - timer / 0.13, 0.0, 1.0)
			if timer <= 0.0:
				flesh.struck = 1.0
				state = "hold"
				timer = 0.45
				_warn_line(game, false)
				_land(game, dir)
		"hold":
			if timer <= 0.0:
				state = "move"
				cooldown = float(T.v.clump_wait) * randf_range(0.8, 1.2) * (1.0 + 0.12 * flesh.lost())

func _land(game: Node, dir: Vector2) -> void:
	var at := Vector3(spot.x, 0.2, spot.y)
	game.fx.smoke(at, 1.6, 0.9, Color(0.3, 0.24, 0.24, 0.35))
	game.fx.gibs(at, Vector3.UP * 0.4, Color(0.25, 0.02, 0.03), 5, 4.0)
	game.fx.mark(at, Color(0.14, 0.0, 0.01, 0.7), 1.5)
	game.sfx.play("squelch", 1.0, 0.7)
	game.sfx.play("crumble", -8.0, 0.8)
	game.camera_kick(Vector2.ZERO, 0.3)
	if not grabbing:
		# Only the last stretch comes down on the floor; the rest arches over.
		game.level.blast(spot, 0.9, 45.0)
	var p: Node = game.player
	var along := Geometry2D.get_closest_point_to_segment(p.pos2, spot - dir * 1.2, spot)
	if p.pos2.distance_to(along) > 0.75 or p.invuln > 0.0:
		return
	if grabbing:
		game.hurt_player(float(T.v.clump_hit) * 0.5, -dir)
		# Over the cover and toward it, but never into it.
		var pull := minf(float(T.v.clump_pull), maxf(0.0, p.pos2.distance_to(pos2) - radius - 0.9))
		p.grab(game.level.resolve(p.pos2 - dir * pull, p.RADIUS))
		game.hud.say("GRABBED", 0.8)
	else:
		game.hurt_player(float(T.v.clump_hit), dir)

# Knocked off its stride.
# In the robot's grip, or flying through the air.
var grabbed := false

func trip() -> void:
	stagger = maxf(stagger, 1.1)
	if type == "brute":
		stagger = 2.2
		if state in ["charge", "windup"]:
			state = "move"
			vel *= 0.15
			cooldown = 3.0
	elif type == "stump" and state != "move":
		state = "move"
		cooldown = 1.2
	vel *= 0.2

# A stump crawling to the cable and gnawing on it.
func _chew(game: Node, delta: float) -> Vector2:
	var at: Vector2 = game.cord.nearest(pos2)
	if at == Vector2.INF:
		return Vector2.ZERO
	if at.distance_to(pos2) > 0.65:
		return game.level.steer(pos2, at, radius)
	if stagger <= 0.0:
		if game.cord.sick <= 0.0:
			game.hud.say("SOMETHING IS CHEWING THE CABLE", 1.4)
			game.sfx.play("squelch", -3.0, 0.8)
		game.cord.sick = 0.3
		if randf() < delta * 9.0:
			game.fx.spray(Vector3(at.x, 0.2, at.y), Vector3.UP, Color(0.55, 0.8, 1.0), 6, 6.0, 1.0, 0.25)
			game.fx.light(Vector3(at.x, 0.5, at.y), Color(0.5, 0.8, 1.0), 3.0, 4.0, 0.08)
	return Vector2.ZERO

func damage(amount: float, dir: Vector2, force: float) -> bool:
	if practice():
		if quiet > 1.5:
			taken = 0.0
			taken_time = 0.0
		quiet = 0.0
		taken += amount
		hit_flash = 0.07
		push += dir * force / mass * 1.5
		return false
	if crouched:
		rattled += amount
	hp -= amount / (1.0 if type == "barrel" else float(T.v.enemy_health))
	hit_flash = 0.07
	push += dir * force / mass
	if type != "barrel" and type != "clump" and (type != "brute" or amount > 30.0):
		stagger = maxf(stagger, 0.08)
	return hp <= 0.0

func think(delta: float, game: Node) -> void:
	time += delta
	hit_flash -= delta
	var lit := hit_flash > 0.0
	for m in meshes:
		m.material_override = flash_mat if lit else m.get_meta("mat")
	if flesh:
		flesh.flash = 0.35 if lit else 0.0
		flesh.move(0.0 if game.still else delta, position, vel, state)

	if grabbed:
		return
	if born > 0.0:
		born -= delta
		var k := clampf(1.0 - born / 0.6, 0.05, 1.0)
		body.scale = Vector3(k, k, k)
		position.y = height * k
		return
	if type == "barrel":
		position.y = height
		return
	if practice():
		_practice(delta, game)
		return
	if game.still:
		# Frozen from the sandbox panel: still gets shoved about, does nothing.
		push = push.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))
		pos2 = game.level.resolve(pos2 + push * delta, radius)
		position.y = height
		return

	var to: Vector2 = game.player.pos2 - pos2
	var dist := to.length()
	var dir := to / maxf(dist, 0.01)
	var sees: bool = game.level.ray(pos2, game.player.pos2) > 1.0
	var want := Vector2.ZERO
	cooldown -= delta
	stagger -= delta
	timer -= delta
	shocked -= delta

	match type:
		"gunner":
			want = _gunner(game, delta, dir, dist)
		"drone":
			if state == "move":
				var side := Vector2(-dir.y, dir.x) * strafe
				if not sees or dist > 9.5:
					want = dir + side * 0.35
				elif dist < 6.0:
					want = -dir + side * 0.6
				else:
					want = side * 0.75
				if cooldown <= 0.0 and sees and dist < 13.0:
					state = "aim"
					timer = 0.45
			else:
				eye_mat.emission_energy_multiplier = 3.0 + (0.45 - timer) * 16.0
				if timer <= 0.0:
					state = "move"
					cooldown = randf_range(1.6, 2.6)
					strafe = -strafe
					eye_mat.emission_energy_multiplier = 3.0
					game.enemy_shot(pos2 + dir * 0.7, dir)
		"stump":
			# Heaves itself along in pulls, and is slower with every limb it loses.
			var pull := 0.35 + 1.3 * maxf(0.0, sin(time * 5.0))
			speed = float(T.v.stump_speed) * pull * (1.0 - 0.13 * flesh.lost())
			if state == "move":
				if chews and game.cord_on and dist > 3.5 and game.mode == "play" and game.cord.nearest(pos2) != Vector2.INF:
					want = _chew(game, delta)
				else:
					want = (game.level.steer(pos2, game.player.pos2, radius) + Vector2(-dir.y, dir.x) * sin(time * 2.0) * 0.2).normalized()
				if dist < 3.6 and cooldown <= 0.0 and sees and flesh.lost() < 4:
					state = "coil"
					timer = 0.42
					game.sfx.play("squelch", -6.0, 0.6)
			elif state == "coil":
				if timer <= 0.0:
					state = "lunge"
					timer = 0.3
					vel = dir * float(T.v.stump_lunge)
			elif timer <= 0.0:
				state = "move"
				cooldown = 1.3
				game.fx.mark(position, Color(0.16, 0.0, 0.01, 0.6), 1.3)
			if dist < radius + 0.55:
				game.hurt_player(float(T.v.stump_hit), dir)
		"clump":
			_clump(delta, game, dir, dist)
		"brute":
			if state == "move":
				want = game.level.steer(pos2, game.player.pos2, radius)
				if dist < 9.0 and cooldown <= 0.0 and sees:
					state = "windup"
					timer = 0.7
					game.sfx.play("spawn", -4.0, 0.6)
			elif state == "windup":
				body.position.x = sin(time * 60.0) * 0.07
				vel = -dir * 0.6
				if timer <= 0.0:
					state = "charge"
					timer = 0.75
					vel = dir * 14.0
					body.position.x = 0.0
			elif timer <= 0.0:
				state = "move"
				cooldown = 2.4
			if state == "charge":
				# Nothing but metal stops it.
				var ahead := vel.normalized()
				game.level.smash(pos2, radius + 0.35, ["wood", "glass"], 1000.0, ahead)
				game.level.smash(pos2, radius + 0.35, ["concrete"], 900.0 * delta, ahead)
			if dist < radius + 0.65:
				game.hurt_player(22.0 if state == "charge" else 12.0, dir)

	if state == "move":
		var target := want * speed * float(T.v.enemy_speed) * (0.15 if stagger > 0.0 else 1.0)
		vel = vel.lerp(target, minf(1.0, delta * 8.0))
	else:
		if type == "gunner":
			vel = vel.lerp(Vector2.ZERO, minf(1.0, delta * 14.0))
	if state == "aim" or state == "coil":
		vel = vel.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))

	push = push.lerp(Vector2.ZERO, minf(1.0, delta * 9.0))
	if type == "clump":
		pos2 = home
		return
	var was := pos2
	pos2 = game.level.resolve(pos2 + (vel + push) * delta, radius)
	if type != "drone" and game.level.gap_at(pos2):
		pos2 = was
	if flesh:
		position.y = 0.0

	var face := dir if state != "charge" else vel.normalized()
	if not flesh:
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.y), minf(1.0, delta * 10.0))

	match type:
		"gunner":
			upper.position.y = lerpf(upper.position.y, -0.5 if crouched else 0.0, minf(1.0, delta * 14.0))
			position.y = height
			for i in legs.size():
				legs[i].rotation.x = sin(time * 11.0 + i * PI) * 0.6 * clampf(vel.length() / 3.0, 0.0, 1.0)
				legs[i].scale.y = lerpf(legs[i].scale.y, 0.55 if crouched else 1.0, minf(1.0, delta * 14.0))
		"drone":
			position.y = height + sin(time * 3.0) * 0.12
			body.rotation.x = -0.18 * clampf(vel.length() / speed, 0.0, 1.0)
		"stump":
			var air := sin(clampf(1.0 - timer / 0.3, 0.0, 1.0) * PI) * 0.45 if state == "lunge" else 0.0
			position.y = air
		"brute":
			position.y = height + absf(sin(time * 5.0)) * 0.09
			for i in legs.size():
				legs[i].rotation.x = sin(time * 5.0 + i * PI) * 0.45 * clampf(vel.length() / 2.0, 0.0, 1.0)
