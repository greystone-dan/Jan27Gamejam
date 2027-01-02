extends Node3D
# Rogue robots, an explosive barrel and practice targets.
#  gunner:    a rifle robot that runs to cover, ducks, pops up and fires bursts
#  drone:     keeps its distance and fires slow bolts
#  scrapper:  crawls on five stolen limbs and lunges; picks up loose scrap to rebuild itself and grow
#  assembler: factory arms bolted to the floor that slam over cover, and drag you out if you hide
#  loader:    a heavy lifter; winds up, then charges
#  barrel:    does not move; explodes
#  raider, trooper, brute: people, see person.gd. They think as gunners and a loader
#  dummy:     a practice target that cannot die and shows the damage you deal
#  mover:     the same, sliding from side to side
const S := preload("res://scripts/surface.gd")
const T := preload("res://scripts/tune.gd")
const Machine := preload("res://scripts/machine.gd")
const B := preload("res://scripts/build.gd")
const Person := preload("res://scripts/person.gd")
const Brawl := preload("res://scripts/robot_fight.gd")
const Tells := preload("res://scripts/tells.gd")

const STATS := {
	"gunner": {"hp": 60.0, "r": 0.48, "speed": 4.6, "mass": 1.4, "y": 0.9},
	"drone": {"hp": 55.0, "r": 0.5, "speed": 4.0, "mass": 1.0, "y": 1.0},
	"scrapper": {"hp": 90.0, "r": 0.5, "speed": 3.4, "mass": 1.6, "y": 0.0},
	"assembler": {"hp": 280.0, "r": 0.75, "speed": 0.0, "mass": 200.0, "y": 0.0},
	"loader": {"hp": 320.0, "r": 0.95, "speed": 2.6, "mass": 4.5, "y": 1.1},
	"barrel": {"hp": 30.0, "r": 0.5, "speed": 0.0, "mass": 100.0, "y": 0.7},
	"dummy": {"hp": 1.0, "r": 0.48, "speed": 0.0, "mass": 4.0, "y": 0.9},
	"mover": {"hp": 1.0, "r": 0.48, "speed": 3.5, "mass": 4.0, "y": 0.9},
}

# Held off for a moment after touching a tight cable.
var shocked := 0.0
# On the ground after catching its feet on the cable: seconds left, out of how many, and which way it went over.
var down := 0.0
var down_all := 1.0
var down_way := Vector2.ZERO
var down_hit := false
# It steps over the cable for a while after it has got up.
var wary := 0.0
# Goes for the cable instead of the robot.
var chews := false
var type := "drone"
# Which person this is, if it is one.
var who := ""
var game: Node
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
# Rocked over by a club blow, the way the blow went.
var flinch := Vector2.ZERO
var born := 0.6
var strafe := 1.0
var time := 0.0
var dead := false
var crouched := false
var cover := -1
var spot := Vector2.ZERO
var burst := 0
var flanker := false
# Damage taken while ducked: bullets are coming through the cover.
var rattled := 0.0
var rig: Node3D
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
var flash_mat: StandardMaterial3D
var meshes: Array[MeshInstance3D] = []
var eye_mat: StandardMaterial3D
var was_lit := false
# The piece of scrap it is after.
var find: Node3D
var hunt := 0.0

# Close fighting, see robot_fight.gd: the blow it is on, how it is going, and what it has read of him.
var act := ""
var act_whole := 1.0
var act_hit := false
var act_dir := Vector2(0, 1)
var pressure := 0.0
var evade_wait := 0.0
var patience := 0.0
var read_move := ""
var read_at := 0.0
var fan: MeshInstance3D
# The wedge of light that shows where it looks, and the lamp it carries: white when something is coming.
var beam: MeshInstance3D
var glint: OmniLight3D
# How hard its blows land and how long it takes to throw them (the boss hits softer for its size and shows it longer).
static var cut_told := -20000
var might := 1.0
var spit := 0.0
var ponder := 1.0
var glint_was := 0.0
var hot_shown := false

var pos2: Vector2:
	get:
		return Vector2(position.x, position.z)
	set(v):
		position.x = v.x
		position.z = v.y

func setup(kind: String, at: Vector2) -> void:
	var s: Dictionary = STATS.get(kind, {})
	if Person.KINDS.has(kind):
		who = kind if Person.here() else ""
		s = Person.KINDS[kind].duplicate()
		kind = s.mind
		s["y"] = STATS[kind].y
	type = kind
	hp = s.hp
	chews = kind == "scrapper" and randf() < float(T.v.chewers)
	if kind == "scrapper" or kind == "assembler":
		hp = T.v["scrapper_health" if kind == "scrapper" else "arm_health"]
	hp_full = hp
	radius = s.r
	speed = s.speed * randf_range(0.9, 1.1)
	mass = s.mass
	height = s.y
	pos2 = at
	strafe = 1.0 if randf() < 0.5 else -1.0
	time = randf() * 10.0
	cooldown = randf_range(0.8, 2.2)
	flanker = randf() < (float(s.flank) if s.has("flank") else float(T.v.enemy_flank))
	home = at
	start = at
	if kind == "barrel":
		born = 0.0
	body = Node3D.new()
	add_child(body)
	flash_mat = B.unshaded(Color(1.0, 0.75, 0.5, 0.07), true)
	if kind == "barrel" or practice():
		call("_build_" + ("dummy" if practice() else kind))
	else:
		_build_rig()
	_collect(body)

func practice() -> bool:
	return type == "dummy" or type == "mover"

func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			meshes.append(c)
		_collect(c)

# Every robot draws itself: see machine.gd.
func _build_rig() -> void:
	eye_mat = B.mat(Color(0.2, 0.0, 0.0), 0, 1, Color(1.0, 0.035, 0.015), 2.2 if type == "drone" else 3.0)
	if who != "":
		rig = Person.new()
		rig.game = game
		body.add_child(rig)
		rig.position.y = -height
		rig.build(who, eye_mat)
		return
	rig = Machine.new()
	body.add_child(rig)
	rig.position.y = 0.0 if type == "drone" else -height
	rig.build(type, eye_mat)
	if Tells.TONES.has(type):
		# A glow in its own colour that marks it out in the dark, even ducked.
		glint = B.lamp(body, Tells.TONES[type], 0.6 if type != "drone" else 0.4, 2.6, Vector3(0, 1.0 if type != "drone" else 0.0, 0))
		glint_was = glint.light_energy
		beam = Tells.make()
		beam.material_override = Tells.look(type, false)
		add_child(beam)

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

# How long it has gone without a clear line to you, and whether it has got up to do something about it.
var unseen := 0.0
var stalking := false

func _gunner(game: Node, delta: float, dir: Vector2, dist: float) -> Vector2:
	var want := Vector2.ZERO
	crouched = false
	var clear: bool = game.level.ray(pos2, game.player.pos2, game.level.near_cover(pos2)) > 1.0
	unseen = 0.0 if clear else unseen + delta
	if stalking:
		if clear and dist < 12.0:
			# There you are: it shoots from where it stands, then looks for cover again.
			stalking = false
			cover = -1
			state = "peek"
			timer = _warn()
		else:
			return game.level.steer(pos2, game.player.pos2, radius)
	elif unseen > 10.0 and state in ["move", "hide"] and not game.enemies.any(func(e: Node) -> bool: return e != self and not e.dead and e.stalking):
		stalking = true
		avoid = cover
		cover = -1
		state = "move"
	if cover >= 0 and state != "cook":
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
						timer = _warn()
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
				# Nowhere better to go than here, and he can see it: shoot, don't dither.
				if (cover < 0 or spot.distance_to(pos2) < 0.8) and dist < 14.0 and cooldown <= 0.0:
					state = "peek"
					timer = _warn()
			elif _gun() == "gun_scatter" and dist > 7.0:
				# No use from here: it breaks cover to get close.
				cover = -1
				state = "move"
				timer = 0.0
				return game.level.steer(pos2, game.player.pos2, radius)
			elif timer <= 0.0:
				if game.player.hidden_time > 3.5 and game.grenade_wait <= 0.0 and dist < 15.0:
					# Arm back and lit up before it goes, so you can see who and move.
					game.grenade_wait = float(T.v.enemy_grenade)
					game.sfx.play("click", -2.0, 0.6)
					game.hud.say("GRENADE", 0.9)
					crouched = false
					state = "cook"
					timer = 0.8
					return want
				# Sat behind cover too long: it gets up and comes round the side of you.
				if game.player.hidden_time > 2.5 and randf() < 0.25:
					flanker = true
					avoid = cover
					cover = -1
					_find_cover(game)
					state = "move"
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
				timer = _warn()
				game.sfx.play("click", -8.0, 1.8 if _gun() != "gun_cannon" else 0.7)
		"cook":
			eye_mat.emission_energy_multiplier = 3.0 + 9.0 * float(int(timer * 12.0) % 2)
			if timer <= 0.0:
				game.throw_grenade(pos2)
				eye_mat.emission_energy_multiplier = 3.0
				state = "hide"
				timer = 1.2
		"peek":
			eye_mat.emission_energy_multiplier = 3.0 + (1.0 - timer / _warn()) * 7.7
			if timer <= 0.0:
				state = "fire"
				burst = int(T.v.enemy_burst) if _gun() == "gun" or who != "" else 1
				timer = 0.0
		"fire":
			if timer <= 0.0:
				if burst > 0:
					burst -= 1
					timer = float(T.v.enemy_gap)
					# Lead a moving target.
					var ahead: Vector2 = game.player.pos2 + game.player.vel * (dist / float(T.v.enemy_bullet)) * 0.8
					var at_you := (ahead - pos2).normalized()
					rig.kick()
					_shoot(game, at_you)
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
	push = push.lerp(Vector2.ZERO, minf(1.0, delta * (4.5 if hurled > 0.0 else 9.0)))
	knocked = knocked.lerp(Vector2.ZERO, minf(1.0, delta * 5.0)) + push * delta
	pos2 = game.level.resolve(home + knocked, radius)
	position.y = height
	# Rock back when hit.
	var flat: Vector2 = (-knocked).rotated(rotation.y)
	body.rotation.x = clampf(-flat.y * 0.9, -0.5, 0.5)
	body.rotation.z = clampf(flat.x * 0.9, -0.5, 0.5)
	var to: Vector2 = game.player.pos2 - pos2
	rotation.y = atan2(-to.x, -to.y)

# Stunned: swaying on its feet, sparking, doing nothing.
func _reel(delta: float, game: Node) -> void:
	state = "move"
	vel = Vector2.ZERO
	stagger = maxf(stagger, 0.3)
	push = push.lerp(Vector2.ZERO, minf(1.0, delta * (4.5 if hurled > 0.0 else 9.0)))
	pos2 = game.level.resolve(pos2 + push * delta, radius)
	var sway := Vector2(sin(time * 5.0), cos(time * 3.7)) * 0.16
	rotation.x = -flinch.y + sway.y
	rotation.z = flinch.x + sway.x
	position.y = height
	eye_mat.emission_energy_multiplier = 0.4 + 5.0 * float(randf() < 0.15)
	if randf() < delta * 7.0:
		game.fx.spray(position + Vector3(randf() - 0.5, 0.9, randf() - 0.5), Vector3.UP, Color(0.6, 0.85, 1.0), 4, 4.5, 1.2, 0.3)
	if stun < delta * 2.0:
		eye_mat.emission_energy_multiplier = 3.0
		cooldown = maxf(cooldown, 0.8)

# Round him at arm's length, now one way, now the other.
func _circle(dir: Vector2, dist: float, far: float) -> Vector2:
	if randf() < 0.006:
		strafe = -strafe
	return (Vector2(-dir.y, dir.x) * strafe * 0.55 + dir * clampf((dist - far) * 1.2, -1.0, 1.0)).limit_length(1.0)

# A gunner with him in its face swings the rifle instead. True while it does.
func _butt(game: Node, dir: Vector2, dist: float) -> bool:
	if state == "butt":
		var k := clampf(1.0 - timer / 0.5, 0.0, 1.0)
		body.rotation.x = 0.35 * sin(minf(k * 1.3, 1.0) * PI * 0.5)
		eye_mat.emission_energy_multiplier = 3.0 + k * 7.0
		if timer <= 0.0:
			state = "move"
			cooldown = randf_range(1.4, 2.2)
			eye_mat.emission_energy_multiplier = 3.0
			body.rotation.x = -0.5
			push += dir * 5.0
			game.sfx.play("dash", -6.0, 1.1)
			if dist < radius + 1.3 and not game.player.above():
				game.hurt_player(float(T.v.scrapper_hit), dir)
		return true
	if dist < 2.1 and cooldown <= 0.0 and stagger <= 0.0 and game.fight.turn(self):
		state = "butt"
		timer = 0.5
		crouched = false
		cover = -1
		game.sfx.play("servo", -5.0, 1.7)
		return true
	return false

# Where it is looking, and a flash of white before it acts.
func _shine() -> void:
	if not beam:
		return
	beam.visible = born <= 0.0 and down <= 0.0 and stun <= 0.0 and alt <= 0.0 and not grabbed
	var hot: bool = state in Tells.ABOUT_TO
	if hot != hot_shown:
		hot_shown = hot
		beam.material_override = Tells.look(type, hot)
		glint.light_color = Tells.HOT if hot else Tells.TONES[type]
		glint.light_energy = glint_was * (2.6 if hot else 1.0)
	var facing: float = rig.yaw if type == "scrapper" else rotation.y
	var long := radius + (2.6 if hot else 1.9)
	beam.global_transform = Transform3D(Basis(Vector3.UP, facing) * Basis.from_scale(Vector3(long, 1.0, long)), Vector3(position.x, 0.07, position.z))

# A heavy blow: light ones are thrown further, and now and then something comes off.
func _jarred(dir: Vector2) -> void:
	push += dir * 4.0 / mass
	if hp > 0.0 and who == "" and rig and game and randf() < 0.4 and rig.tear(dir, game.world):
		var at := position + Vector3(0, 1.1 if type != "scrapper" else 0.6, 0)
		game.fx.spray(at, Vector3(dir.x, 0.7, dir.y), Color(1.0, 0.8, 0.45), 30, 12.0, 1.1, 0.4)
		game.fx.oil(at, Vector3(dir.x, 0.3, dir.y), 10, 7.0, 0.8)
		game.sfx.play("wrench", 0.0, 0.8, 0.1)

# Flung across the room, it goes through the crates and drums on the way.
func _plough() -> void:
	var way := push.normalized()
	var at := Vector3(pos2.x, 0.5, pos2.y)
	for b in game.props.live():
		if b.global_position.distance_to(at) < radius + b.r + 0.3:
			b.knock(Vector3(way.x, 0.35, way.y).normalized(), push.length() * 0.8)
			game.props.hurt(b, 70.0, Vector3(way.x, 0.2, way.y))

# What the body does over and above standing: the wind up, the blow, the guard.
func _pose_rig() -> void:
	var k := 0.0
	var pose := ""
	if state == "cook":
		rig.pose("right", -ease(clampf(1.0 - timer / 0.8, 0.0, 1.0), 0.5), state)
		return
	if state in ["tell", "swing", "recover"] and act != "":
		pose = Brawl.MOVES[act].pose
		var along := clampf(1.0 - timer / maxf(0.01, act_whole), 0.0, 1.0)
		# -1 wound right back, 1 followed right through.
		k = -ease(along, 0.5) if state == "tell" else (lerpf(-1.0, 1.0, minf(1.0, along * 1.6)) if state == "swing" else 1.0 - along * along)
	elif state == "guard":
		pose = "guard"
		k = 1.0
	elif state == "hop":
		pose = "hop"
		k = 1.0
	rig.pose(pose, k, state)

func _gun() -> String:
	return rig.made.get("gun", "gun") if rig and who == "" else "gun"

func _warn() -> float:
	return float(T.v.enemy_warn) * {"gun_cannon": 1.8, "gun_scatter": 1.2}.get(_gun(), 1.0)

func _shoot(game: Node, at_you: Vector2) -> void:
	var from := pos2 + at_you * 0.7
	var skip: Array = game.level.near_cover(pos2)
	match _gun():
		"gun_scatter":
			# A fan of pellets: nasty close in, and wide of you further off.
			for i in 5:
				game.enemy_shot(from, at_you.rotated(deg_to_rad(9.0 * (i - 2))), skip)
				var b: Dictionary = game.bolts[-1]
				b.dmg = 11.0
				b.full = 11.0
				b.life = 0.55
				b.n.scale = Vector3(0.55, 0.55, 0.5)
		"gun_cannon":
			game.enemy_shot(from, at_you, skip)
			var b: Dictionary = game.bolts[-1]
			b.dmg = 20.0
			b.full = 20.0
			b.s *= 0.65
			b.life = 3.0
			b.n.scale = Vector3(2.2, 2.2, 1.4)
			push -= at_you * 5.0 / mass
			game.sfx.play("boom", -10.0, 1.3)
			game.camera_kick(Vector2.ZERO, 0.15)
		_:
			game.enemy_shot(from, at_you.rotated(deg_to_rad(float(T.v.enemy_miss)) * randf_range(-1.0, 1.0)), skip)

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

func _assembler(delta: float, game: Node, dir: Vector2, dist: float) -> void:
	var reach := float(T.v.arm_reach)
	match state:
		"move":
			rig.wound = move_toward(rig.wound, 0.0, delta * 3.0)
			rig.struck = move_toward(rig.struck, 0.0, delta * 2.2)
			rig.glow = move_toward(rig.glow, 0.0, delta * 2.0)
			if cooldown <= 0.0 and dist < reach and rig.struck <= 0.0 and game.player.hp > 0.0:
				var arm: int = rig.pick_striker(dir)
				# Tall walls stop it; low cover does not.
				if arm < 0 or game.level.ray(pos2, game.player.pos2, game.level.all_low()) <= 1.0:
					cooldown = 0.4
					return
				rig.striker = arm
				grabbing = game.player.hidden_time > float(T.v.arm_grab)
				state = "rear"
				timer = float(T.v.arm_warn) * (1.25 if grabbing else 1.0)
				game.sfx.play("servo", 0.0, 0.6)
				game.sfx.play("spawn", -10.0, 0.5)
		"rear":
			var whole: float = float(T.v.arm_warn) * (1.25 if grabbing else 1.0)
			var k := clampf(1.0 - timer / whole, 0.0, 1.0)
			rig.wound = k
			rig.glow = k * 0.9
			# It follows you, then commits for the last moment.
			if timer > 0.22:
				spot = game.player.pos2 + dir * 0.4
				if spot.distance_to(pos2) > reach:
					spot = pos2 + (spot - pos2).normalized() * reach
			rig.target = Vector3(spot.x - pos2.x, 0, spot.y - pos2.y)
			_warn_line(game, true, spot)
			if timer <= 0.0:
				state = "slam"
				timer = 0.13
		"slam":
			rig.struck = clampf(1.0 - timer / 0.13, 0.0, 1.0)
			if timer <= 0.0:
				rig.struck = 1.0
				state = "hold"
				timer = 0.45
				_warn_line(game, false)
				_land(game, dir)
		"hold":
			if timer <= 0.0:
				state = "move"
				cooldown = float(T.v.arm_wait) * randf_range(0.8, 1.2) * (1.0 + 0.12 * rig.lost())

func _land(game: Node, dir: Vector2) -> void:
	var at := Vector3(spot.x, 0.2, spot.y)
	game.fx.smoke(at, 1.6, 0.9, Color(0.3, 0.24, 0.24, 0.35))
	game.fx.spray(at, Vector3.UP, Color(1.0, 0.7, 0.3), 16, 9.0, 1.3, 0.3)
	game.fx.mark(at, Color(0.01, 0.01, 0.01, 0.6), 1.5)
	game.sfx.play("wrench", 2.0, 0.6)
	game.sfx.play("crumble", -8.0, 0.8)
	game.camera_kick(Vector2.ZERO, 0.3)
	if not grabbing:
		# Only the last stretch comes down on the floor; the rest arches over.
		game.level.blast(spot, 0.9, 45.0)
	var p: Node = game.player
	var along := Geometry2D.get_closest_point_to_segment(p.pos2, spot - dir * 1.2, spot)
	# Jump and it passes under you.
	if p.pos2.distance_to(along) > 0.75 or p.invuln > 0.0 or p.above():
		return
	if grabbing:
		game.hurt_player(float(T.v.arm_hit) * 0.5, -dir)
		# Over the cover and toward it, but never into it.
		var pull := minf(float(T.v.arm_pull), maxf(0.0, p.pos2.distance_to(pos2) - radius - 0.9))
		p.grab(game.level.resolve(p.pos2 - dir * pull, p.RADIUS))
		game.hud.say("GRABBED", 0.8)
	else:
		game.hurt_player(float(T.v.arm_hit), dir)

# Knocked off its stride.
# In the robot's grip, or flying through the air.
var grabbed := false

# Worn down by blows: at 1 it is stunned, and can be finished off.
var daze := 0.0
var stun := 0.0
var hp_full := 1.0
# Off the ground, and how fast it is rising.
var alt := 0.0
var rise := 0.0
# Sent flying by a heavy blow, for this long. Whoever it meets goes over too.
var hurled := 0.0
var bowled := []

func trip() -> void:
	if state == "cook":
		state = "move"
	if Brawl.busy(self):
		Brawl.stop(self, 0.9)
	stagger = maxf(stagger, 1.1)
	if type == "loader":
		stagger = 2.2
		if state in ["charge", "windup"]:
			state = "move"
			vel *= 0.15
			cooldown = 3.0
	elif type == "scrapper" and state != "move":
		state = "move"
		cooldown = 1.2
	vel *= 0.2

# Its feet catch on the cable and it goes over the way it was heading.
func fall(way: Vector2, seconds: float) -> void:
	if down > 0.0 or type in ["drone", "barrel", "assembler"] or practice() or grabbed:
		return
	trip()
	down = seconds
	down_all = seconds
	down_way = way.normalized()
	down_hit = false
	wary = seconds + 2.5
	crouched = false
	cover = -1 if type == "gunner" else cover
	state = "move"
	eye_mat.emission_energy_multiplier = 1.0
	vel = way.limit_length(5.0) * 0.7

# Up into the air. Heavy ones barely leave the ground.
func toss(fast: float) -> void:
	if type in ["barrel", "assembler"] or practice() or grabbed:
		return
	if type == "loader":
		fast *= 0.45
	trip()
	down = 0.0
	crouched = false
	cover = -1 if type == "gunner" else cover
	state = "move"
	vel = Vector2.ZERO
	rise = fast
	alt = maxf(alt, 0.01)

# Tumbling. It lands on its back.
func _tumble(delta: float, game: Node) -> void:
	rise -= 13.0 * delta
	alt += rise * delta
	push = push.lerp(Vector2.ZERO, minf(1.0, delta * 4.0))
	var was := pos2
	pos2 = game.level.resolve(pos2 + push * delta, radius)
	if type != "drone" and game.level.gap_at(pos2):
		pos2 = was
	var way: Vector2 = push.normalized() if push.length() > 0.5 else (pos2 - game.player.pos2).normalized()
	var tip: Vector2 = (-way * minf(1.25, alt * 1.3) - flinch).rotated(rotation.y)
	rotation.x = -tip.y
	rotation.z = tip.x
	position.y = height + alt
	if rig:
		rig.downed = minf(1.0, alt * 1.5)
	if alt <= 0.0 and rise < 0.0:
		var hard := rise < -7.0
		alt = 0.0
		rise = 0.0
		position.y = height
		if type == "drone":
			game.sfx.play("clank", -4.0, 0.9)
			stagger = 1.2
		else:
			fall(way, 1.7 if hard else 1.3)
		if hard:
			game.camera_kick(way * 0.15, 0.25)

# Over in a quarter of a second, flat for a while, then up again.
func _lie(delta: float, game: Node) -> void:
	down -= delta
	var gone := down_all - down
	var k := minf(1.0, pow(gone / 0.26, 2.0)) * smoothstep(0.0, 0.55, down)
	if gone >= 0.26 and not down_hit:
		down_hit = true
		k = 1.0
		var heavy := type == "loader"
		game.sfx.play("clank", -1.0 if heavy else -6.0, 0.45 if heavy else 0.75, 0.1)
		game.fx.smoke(Vector3(pos2.x + down_way.x * 0.7, 0.15, pos2.y + down_way.y * 0.7), 0.8 if heavy else 0.5, 0.7)
		game.fx.spray(Vector3(pos2.x + down_way.x * 0.7, 0.1, pos2.y + down_way.y * 0.7), Vector3(down_way.x, 0.6, down_way.y), Color(1.0, 0.7, 0.35), 14 if heavy else 7, 5.0, 1.1, 0.25)
		if heavy:
			game.camera_kick(down_way * 0.2, 0.3)
	if rig:
		rig.downed = k if down > 0.0 else 0.0
	vel = vel.lerp(Vector2.ZERO, minf(1.0, delta * (3.0 if gone < 0.26 else 10.0)))
	push = push.lerp(Vector2.ZERO, minf(1.0, delta * (4.5 if hurled > 0.0 else 9.0)))
	var was := pos2
	pos2 = game.level.resolve(pos2 + (vel + push) * delta, radius)
	if game.level.gap_at(pos2):
		pos2 = was
	# A low crawler only pitches onto its face; the tall ones go right down.
	var most: float = {"scrapper": 0.5, "loader": 1.15}.get(type, 1.4)
	var tip := (-flinch - down_way * most * k).rotated(rotation.y)
	rotation.x = -tip.y
	rotation.z = tip.x
	position.y = height * (1.0 - k * (0.62 if type == "gunner" else 0.4))
	if down <= 0.0:
		down = 0.0
		cooldown = maxf(cooldown, 0.7)
		eye_mat.emission_energy_multiplier = 3.0

# A piece of scrap worth going for: any, when it has lost limbs; only a close one otherwise.
func _look_for_scrap(game: Node, dist: float) -> void:
	find = null
	var needy: bool = rig.lost() > 0
	if not needy and (rig.grown >= int(T.v.grow_most) or dist < 4.0):
		return
	var best: float = float(T.v.scrap_sight) * (1.0 if needy else 0.5)
	for s in game.scraps:
		if not is_instance_valid(s) or not s.usable() or (is_instance_valid(s.wanted) and s.wanted != self):
			continue
		var at := Vector2(s.position.x, s.position.z)
		var far := at.distance_to(pos2)
		# Not the bits that lie under something or down a hole.
		if far < best and not game.level.gap_at(at) and game.level.resolve(at, radius).distance_to(at) < 0.6:
			best = far
			find = s
	if find:
		if find.wanted != self:
			hunt = 0.0
		find.wanted = self

# Bolt it on. Trip it, or destroy it, before it finishes.
func _build(game: Node) -> void:
	if not is_instance_valid(find) or not find.usable():
		state = "move"
		cooldown = 0.5
		return
	if randf() < 0.3:
		var at := position + Vector3(randf_range(-0.4, 0.4), 0.6, randf_range(-0.4, 0.4))
		game.fx.spray(at, Vector3.UP, Color(0.6, 0.8, 1.0), 4, 5.0, 1.2, 0.3)
		game.fx.light(at, Color(0.5, 0.75, 1.0), 3.0, 4.0, 0.07)
	if timer <= 0.0:
		if rig.attach():
			hp += float(T.v.scrap_heal)
			meshes.clear()
			_collect(body)
			game.sfx.play("wrench", -2.0, 1.1)
			game.fx.spray(position + Vector3.UP * 0.6, Vector3.UP, Color(0.6, 0.8, 1.0), 14, 7.0, 1.3, 0.35)
		find.queue_free()
		find = null
		state = "move"
		cooldown = 0.8

# A scrapper crawling to the cable and cutting into it.
func _chew(game: Node, delta: float) -> Vector2:
	var at: Vector2 = game.cord.nearest(pos2)
	if at == Vector2.INF:
		return Vector2.ZERO
	if at.distance_to(pos2) > 0.65:
		return game.level.steer(pos2, at, radius)
	if stagger <= 0.0:
		if game.cord.sick <= 0.0:
			# A pack of them lets go and bites again all fight long: said at most every 20 seconds.
			var now := Time.get_ticks_msec()
			if now - cut_told >= 20000:
				cut_told = now
				game.hud.say("SOMETHING IS CUTTING THE CABLE", 1.4)
			game.sfx.play("wrench", -4.0, 1.2)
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
	if amount > 4.0:
		pressure += 1.0
	if amount >= 25.0 and type in ["gunner", "scrapper", "loader", "drone"]:
		_jarred(dir)
	hit_flash = 0.07
	push += dir * force / mass
	if rig:
		rig.hit(dir, rotation.y, amount)
	if type != "barrel" and type != "assembler" and (type != "loader" or amount > 30.0):
		stagger = maxf(stagger, 0.08)
	return hp <= 0.0

# One of his blows on its guard. True if it was stopped.
func blocks(way: Vector2, move: Dictionary, charge: float) -> bool:
	return Brawl.blocks(self, game, way, move, charge)

func think(delta: float, game: Node) -> void:
	time += delta
	if rig and who == "":
		_shine()
	if hurled > 0.0 and push.length() > 4.0:
		_plough()
	hit_flash -= delta
	var lit := hit_flash > 0.0
	if lit != was_lit:
		was_lit = lit
		for m in meshes:
			m.material_overlay = flash_mat if lit else null
	# Badly hurt, a machine spits sparks and smokes.
	if rig and who == "" and born <= 0.0 and hp < hp_full * 0.45 and not practice():
		spit -= delta
		if spit <= 0.0:
			spit = randf_range(0.25, 0.8) * (0.4 + hp / hp_full)
			var at := position + Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.5), randf_range(-0.3, 0.3))
			game.fx.spray(at, Vector3.UP, Color(1.0, 0.75, 0.35), 5, 5.0, 1.2, 0.25)
			if hp < hp_full * 0.25 and randf() < 0.25:
				game.fx.smoke(at, 0.3, 0.7, Color(0.08, 0.08, 0.08, 0.22))
	if rig:
		var look: Vector2 = (game.player.pos2 - pos2).normalized()
		rig.low = move_toward(rig.low, 1.0 if crouched else 0.0, delta * 7.0)
		rig.move(0.0 if game.still and not grabbed else delta, position, vel, state, rotation.y, look)

	if Brawl.busy(self) and (grabbed or stun > 0.0 or down > 0.0 or alt > 0.0 or game.still):
		Brawl.stop(self)
	if rig and who == "":
		_pose_rig()
	if grabbed:
		down = 0.0
		if rig:
			rig.downed = 1.0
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
	if rig and down <= 0.0:
		rig.downed = 0.0
	# It snaps over with the blow, then rights itself.
	flinch = flinch.lerp(Vector2.ZERO, minf(1.0, delta * 6.0))
	var tip := (-flinch).rotated(rotation.y)
	rotation.x = -tip.y
	rotation.z = tip.x
	wary -= delta
	shocked -= delta
	if alt > 0.0 or rise > 0.0:
		_tumble(delta, game)
		return
	if down > 0.0:
		_lie(delta, game)
		return
	if stun > 0.0:
		_reel(delta, game)
		return
	if game.still:
		# Frozen from the sandbox panel: still gets shoved about, does nothing.
		push = push.lerp(Vector2.ZERO, minf(1.0, delta * (4.5 if hurled > 0.0 else 9.0)))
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

	# Close up, whoever's turn it is not hangs back and circles.
	var wait: bool = game.fight.crowded() and not game.fight.turn(self) and not game.fight.attacking(self)
	var brawling: bool = Brawl.step(self, delta, game, dir, dist, sees, wait)
	match "" if brawling else type:
		"gunner":
			want = _gunner(game, delta, dir, dist) if who == "" and Brawl.mine(self) or not _butt(game, dir, dist) else Vector2.ZERO
		"drone":
			if state == "move":
				var side := Vector2(-dir.y, dir.x) * strafe
				if not sees:
					want = game.level.steer(pos2, game.player.pos2, radius)
				elif dist > 9.5:
					want = dir + side * 0.35
				elif dist < 6.0:
					want = -dir + side * 0.6
				else:
					want = side * 0.75
				if rig.made.get("frame", "") == "quad":
					# No gun: it hangs close and dives.
					if sees and dist > 4.0:
						want = dir + side * 0.5
				elif cooldown <= 0.0 and sees and dist < 13.0:
					state = "aim"
					timer = 0.45
			else:
				eye_mat.emission_energy_multiplier = 3.0 + (0.45 - timer) * 16.0
				if timer <= 0.0:
					state = "move"
					cooldown = randf_range(1.6, 2.6)
					strafe = -strafe
					eye_mat.emission_energy_multiplier = 3.0
					rig.kick()
					for a in ([-0.22, 0.0, 0.22] if rig.made.get("frame", "") == "halo" else [0.0]):
						game.enemy_shot(pos2 + dir * 0.7, dir.rotated(a))
		"scrapper":
			# Scuttles in bursts, and is slower with every limb it loses.
			var pull := 0.35 + 1.3 * maxf(0.0, sin(time * 5.0))
			speed = float(T.v.scrapper_speed) * pull * (1.0 - 0.13 * rig.lost())
			if state == "move":
				if chews and game.cord_on and dist > 3.5 and game.mode == "play" and game.cord.nearest(pos2) != Vector2.INF:
					want = _chew(game, delta)
				else:
					want = (game.level.steer(pos2, game.player.pos2, radius) + Vector2(-dir.y, dir.x) * sin(time * 2.0) * 0.2).normalized()
				if Engine.get_process_frames() % 12 == 0 or not is_instance_valid(find):
					_look_for_scrap(game, dist)
				if is_instance_valid(find):
					var at := Vector2(find.position.x, find.position.z)
					want = game.level.steer(pos2, at, radius)
					hunt += delta
					if hunt > 3.0:
						find.useless = true
					if at.distance_to(pos2) < 0.95 and stagger <= 0.0:
						state = "build"
						timer = float(T.v.rebuild)
						game.sfx.play("servo", -5.0, 1.2)
				if state == "move" and not is_instance_valid(find) and dist < 3.6 and (dist > 2.3 or not Brawl.mine(self)) and cooldown <= 0.0 and sees and rig.lost() < 4 and not wait:
					state = "coil"
					timer = 0.42
					game.sfx.play("servo", -4.0, 1.5)
			elif state == "build":
				_build(game)
			elif state == "coil":
				if timer <= 0.0:
					state = "lunge"
					timer = 0.3
					vel = dir * float(T.v.scrapper_lunge)
			elif timer <= 0.0:
				state = "move"
				cooldown = 1.3
				game.fx.spray(position, Vector3.UP, Color(1.0, 0.7, 0.3), 6, 5.0, 1.2, 0.2)
				game.sfx.play("clank", -10.0, 0.6)
			if state == "move" and wait and not is_instance_valid(find) and dist < 4.8:
				want = _circle(dir, dist, 3.4)
			if dist < radius + 0.55 and not game.player.above() and (state == "lunge" or (not Brawl.mine(self) and stagger <= 0.0 and not wait)):
				game.hurt_player(float(T.v.scrapper_hit), dir)
		"assembler":
			if state == "move" and dist < radius + 1.7 and cooldown <= 0.0 and Brawl.mine(self):
				Brawl.start(self, game, "reap", dir)
			else:
				_assembler(delta, game, dir, dist)
		"loader":
			if state == "move":
				want = game.level.steer(pos2, game.player.pos2, radius)
				if wait and dist < 5.5:
					want = _circle(dir, dist, 4.6)
				if dist < 9.0 and (dist > radius + 3.0 or not Brawl.mine(self)) and cooldown <= 0.0 and sees and not wait:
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
				game.level.smash(pos2, radius + 0.35, ["concrete", "pillar"], 900.0 * delta, ahead)
			if dist < radius + 0.65 and (state == "charge" or (not Brawl.mine(self) and stagger <= 0.0 and not wait)):
				game.hurt_player(22.0 if state == "charge" else 12.0, dir)

	if state == "move":
		var target := want * speed * float(T.v.enemy_speed) * (0.15 if stagger > 0.0 else 1.0)
		vel = vel.lerp(target, minf(1.0, delta * 8.0))
	else:
		if type == "gunner":
			vel = vel.lerp(Vector2.ZERO, minf(1.0, delta * 14.0))
	if state == "aim" or state == "coil" or state == "build":
		vel = vel.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))

	push = push.lerp(Vector2.ZERO, minf(1.0, delta * (4.5 if hurled > 0.0 else 9.0)))
	if type == "assembler":
		pos2 = home
		return
	var was := pos2
	pos2 = game.level.resolve(pos2 + (vel + push) * delta, radius)
	if hurled > 0.0 and push.length() > 5.0 and pos2.distance_to(was + (vel + push) * delta) > push.length() * delta * 0.6:
		game.fight.splat(self, push.normalized())
	if type != "drone" and game.level.gap_at(pos2):
		pos2 = was
	var face := act_dir if Brawl.busy(self) else (dir if state != "charge" else vel.normalized())
	if type != "scrapper":
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.y), minf(1.0, delta * 10.0))

	match type:
		"gunner":
			position.y = height
			# The rifle kicks the frame back.
			body.rotation.x = lerpf(body.rotation.x, 0.09 if state == "fire" and timer > float(T.v.enemy_gap) * 0.5 else 0.0, minf(1.0, delta * 22.0))
		"drone":
			position.y = height + sin(time * 3.0) * 0.12
			body.rotation.x = -0.25 * clampf(vel.length() / speed, 0.0, 1.0)
		"scrapper":
			position.y = sin(clampf(1.0 - timer / 0.3, 0.0, 1.0) * PI) * 0.45 if state in ["lunge", "hop"] else 0.0
		"loader":
			position.y = height
			body.rotation.x = lerpf(body.rotation.x, 0.16 if state == "windup" else (-0.3 if state == "charge" else 0.0), minf(1.0, delta * 9.0))
	if state == "tell" or state == "swing":
		var lean := 0.18 * clampf(1.0 - timer / act_whole, 0.0, 1.0) if state == "tell" else -0.3
		body.rotation.x = lerpf(body.rotation.x, lean, minf(1.0, delta * 20.0))
	if type == "drone" and state == "swing":
		position.y = height - sin(clampf(1.0 - timer / act_whole, 0.0, 1.0) * PI) * 0.5
	body.rotation.y = (1.0 - timer / act_whole) * TAU if state == "swing" and act == "spin" else 0.0
