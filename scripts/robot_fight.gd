extends RefCounted
# How the robots fight at close quarters: their blows and the strings they run them in, blocking,
# hopping out of the way of a swing, and breaking out when he keeps hitting them. enemy.gd calls
# step() every frame; while it says true the robot is busy with one of these and does nothing else.
#
# Every blow is shown first ("tell": eyes flare, a red fan on the floor, the "!" from fight.gd), so
# it can be blocked, parried or dashed out of. Then "swing", when it lands, then "recover", when the
# robot is open. People (person.gd) do not use any of this.
const T := preload("res://scripts/tune.gd")

const STATES := ["tell", "swing", "recover", "guard", "hop"]

# tell, swing, rec: seconds. reach: metres past its own radius. wide: half angle it covers, radians
# (PI is all round). dmg. lunge: speed it comes forward at. push: extra shove. next: what may follow.
# pose: how machine.gd holds itself. low: a jump clears it.
const MOVES := {
	"butt": {"tell": 0.42, "swing": 0.14, "rec": 0.2, "reach": 1.1, "wide": 1.1, "dmg": 12.0, "lunge": 6.0, "next": "sweep", "pose": "right"},
	"sweep": {"tell": 0.3, "swing": 0.16, "rec": 0.6, "reach": 1.3, "wide": 1.8, "dmg": 13.0, "lunge": 4.0, "pose": "left"},
	"kick": {"tell": 0.38, "swing": 0.14, "rec": 0.45, "reach": 1.1, "wide": 1.0, "dmg": 9.0, "lunge": 3.0, "push": 12.0, "pose": "kick"},

	"slash": {"tell": 0.36, "swing": 0.14, "rec": 0.18, "reach": 1.2, "wide": 1.2, "dmg": 11.0, "lunge": 7.0, "next": "slash2", "pose": "right"},
	"slash2": {"tell": 0.26, "swing": 0.14, "rec": 0.55, "reach": 1.3, "wide": 1.3, "dmg": 12.0, "lunge": 7.0, "pose": "left"},
	"slam": {"tell": 0.55, "swing": 0.16, "rec": 0.7, "reach": 1.5, "wide": 1.0, "dmg": 19.0, "lunge": 5.0, "pose": "over"},
	"spin": {"tell": 0.5, "swing": 0.42, "rec": 0.7, "reach": 1.3, "wide": PI, "dmg": 14.0, "lunge": 3.0, "push": 6.0, "pose": "spin", "low": true},

	"swipe": {"tell": 0.55, "swing": 0.18, "rec": 0.25, "reach": 1.9, "wide": 1.5, "dmg": 18.0, "lunge": 5.0, "push": 6.0, "next": "backswipe", "pose": "right"},
	"backswipe": {"tell": 0.36, "swing": 0.18, "rec": 0.75, "reach": 1.9, "wide": 1.6, "dmg": 18.0, "lunge": 5.0, "push": 8.0, "pose": "left"},
	"pound": {"tell": 0.85, "swing": 0.16, "rec": 1.0, "reach": 2.5, "wide": PI, "dmg": 24.0, "lunge": 2.0, "push": 12.0, "pose": "over", "low": true},
	"shove": {"tell": 0.42, "swing": 0.16, "rec": 0.55, "reach": 1.3, "wide": PI, "dmg": 9.0, "lunge": 0.0, "push": 16.0, "pose": "over", "low": true},

	"reap": {"tell": 0.75, "swing": 0.4, "rec": 0.9, "reach": 1.9, "wide": PI, "dmg": 16.0, "lunge": 0.0, "push": 14.0, "pose": "spin", "low": true},
	"flail": {"tell": 0.75, "swing": 0.42, "rec": 0.95, "reach": 2.5, "wide": PI, "dmg": 16.0, "lunge": 2.0, "push": 10.0, "pose": "right", "low": true},

	"dive": {"tell": 0.5, "swing": 0.34, "rec": 0.6, "reach": 0.5, "wide": 1.4, "dmg": 12.0, "lunge": 14.0, "pose": "dive"},
}

# What each robot does when it has had enough of being hit.
const BREAKOUT := {"gunner": "kick", "loader": "shove", "scrapper": "spin"}

static func hardness() -> float:
	return float(T.v.foe_fight)

static func busy(e: Node) -> bool:
	return e.state in STATES

static func mine(e: Node) -> bool:
	return e.who == "" and e.type in ["gunner", "loader", "scrapper", "drone", "assembler"] and hardness() > 0.0

static func start(e: Node, game: Node, name: String, dir: Vector2) -> void:
	e.state = "tell"
	e.act = name
	e.act_hit = false
	e.act_dir = dir
	e.timer = float(MOVES[name].tell) / clampf(0.6 + hardness() * 0.4, 0.5, 1.4) * e.ponder
	e.act_whole = e.timer
	e.crouched = false
	if e.type == "gunner":
		e.cover = -1
	game.sfx.play("servo", -5.0, 0.7 if e.type == "loader" else 1.5)

# Back to its own business.
static func stop(e: Node, wait := 0.5) -> void:
	e.state = "move"
	e.act = ""
	e.cooldown = maxf(e.cooldown, wait)
	e.eye_mat.emission_energy_multiplier = 3.0
	show_fan(e, null, false)

# Which blow to open with from here, or "" to leave it to the robot's other tricks.
static func _opener(e: Node, dist: float) -> String:
	var gap: float = dist - e.radius
	match e.type:
		"gunner":
			if gap < 1.6:
				return "butt"
		"scrapper":
			if gap < 1.6:
				var body: String = e.rig.made.get("body", "spider")
				if body == "wheel":
					return "spin" if randf() < 0.4 else "slash"
				if body == "hauler":
					return "slam" if randf() < 0.55 else "slash"
				return "slash"
		"loader":
			# A ball on a chain swings right round; forks throw you.
			if gap < 2.6 and e.rig.made.get("arm", "") == "ball" and randf() < 0.5:
				return "flail"
			if gap < 2.4:
				return "pound" if randf() < 0.35 or gap < 0.6 else "swipe"
	return ""

# Runs the robot's blow, guard or hop, or starts one. True if that is what it is doing now.
static func step(e: Node, delta: float, game: Node, dir: Vector2, dist: float, sees: bool, wait: bool) -> bool:
	e.pressure = maxf(0.0, e.pressure - delta * 1.1)
	e.evade_wait -= delta
	if busy(e):
		_run(e, delta, game, dir, dist)
		return true
	if not mine(e) or e.state not in ["move", "hide", "peek", "aim"]:
		return false
	var p: Node = game.player
	if p.hp <= 0.0 or game.fight.finishing():
		return false
	# Had enough: something quick to get him off.
	if e.pressure >= 3.0 and BREAKOUT.has(e.type) and dist < e.radius + 2.0:
		e.pressure = 0.0
		if randf() < 0.65 * hardness():
			start(e, game, BREAKOUT[e.type], dir)
			return true
	if _read_swing(e, game, dir, dist):
		return true
	if e.cooldown > 0.0 or e.stagger > 0.0 or not sees or p.above():
		return false
	if e.type == "drone":
		var saw: bool = e.rig.made.get("frame", "") == "quad"
		if dist < 7.5 and randf() < delta * (1.3 if saw else 0.3) * hardness():
			start(e, game, "dive", dir)
			return true
		return false
	# The rest wait their turn, but not for ever: left circling long enough, it goes in anyway.
	if wait:
		e.patience += delta * float(dist < e.radius + 4.0)
		if e.patience < 3.0 / maxf(0.5, hardness()):
			return false
	var name := _opener(e, dist)
	if name == "":
		return false
	e.patience = 0.0
	start(e, game, name, dir)
	return true

# He has started a blow at this one: sometimes it gets its guard up or jumps back.
static func _read_swing(e: Node, game: Node, dir: Vector2, dist: float) -> bool:
	var combo: Object = game.club.combo
	if not combo.busy() or not combo.MOVES[combo.move].has("hit") or game.club.mark != e or dist > e.radius + 2.8:
		return false
	# Once for each blow.
	var t: float = combo.t
	var fresh: bool = combo.move != e.read_move or t < e.read_at
	e.read_move = combo.move
	e.read_at = t
	if not fresh or e.evade_wait > 0.0 or t > float(combo.MOVES[combo.move].hit[0]):
		return false
	var roll := randf() / maxf(0.01, float(T.v.foe_guard) * hardness())
	var blocks: float = {"gunner": 0.2, "loader": 0.3, "scrapper": 0.0}.get(e.type, 0.0)
	var hops: float = {"gunner": 0.18, "loader": 0.0, "scrapper": 0.28, "drone": 0.45}.get(e.type, 0.0)
	# One with a shield uses it; one on tracks cannot jump.
	if e.type == "gunner":
		if e.rig.made.get("back", "") == "shield":
			blocks = 0.45
		if e.rig.made.get("legs", "") == "track":
			hops = 0.0
	if roll < blocks:
		e.state = "guard"
		e.act = "guard"
		e.timer = 0.75
		e.act_dir = dir
		e.crouched = false
		e.cover = -1 if e.type == "gunner" else e.cover
		return true
	if roll < blocks + hops:
		e.state = "hop"
		e.act = "hop"
		e.timer = 0.3
		e.act_dir = (-dir + Vector2(-dir.y, dir.x) * randf_range(-0.6, 0.6)).normalized()
		e.vel = e.act_dir * 10.0
		e.evade_wait = 1.8
		e.crouched = false
		e.cover = -1 if e.type == "gunner" else e.cover
		game.sfx.play("dash", -10.0, 1.5)
		game.fx.smoke(Vector3(e.pos2.x, 0.15, e.pos2.y), 0.4, 0.4)
		return true
	return false

static func _run(e: Node, delta: float, game: Node, dir: Vector2, dist: float) -> void:
	match e.state:
		"guard":
			e.vel = e.vel.lerp(dir * 0.6, minf(1.0, delta * 10.0))
			e.act_dir = dir
			if e.timer <= 0.0:
				e.evade_wait = 1.2
				stop(e, 0.15)
		"hop":
			e.vel = e.vel.lerp(Vector2.ZERO, minf(1.0, delta * 6.0))
			if e.timer <= 0.0:
				# Straight back in.
				stop(e, 0.0)
				e.cooldown = minf(e.cooldown, 0.25)
		"tell":
			var m: Dictionary = MOVES[e.act]
			var k: float = clampf(1.0 - e.timer / e.act_whole, 0.0, 1.0)
			# It turns with him, then commits for the last moment.
			if e.timer > 0.12:
				e.act_dir = dir
			var back: float = -1.2 if e.act == "dive" else (-0.5 if dist < e.radius + 0.9 else 1.6 * float(dist > e.radius + float(m.reach)))
			e.vel = e.vel.lerp(e.act_dir * back, minf(1.0, delta * 10.0))
			e.eye_mat.emission_energy_multiplier = 3.0 + 9.0 * k
			show_fan(e, game, true, m, k)
			if e.timer <= 0.0:
				e.state = "swing"
				e.timer = float(m.swing)
				e.act_whole = e.timer
				var far: float = maxf(0.0, dist - e.radius - 0.7)
				e.vel = e.act_dir * minf(float(m.lunge), far / float(m.swing) + 1.0)
				game.sfx.play("dash", -8.0, 0.8 if e.type == "loader" else 1.3)
				if e.act in ["pound", "slam", "shove"]:
					_slam_down(e, game, m)
		"swing":
			var m: Dictionary = MOVES[e.act]
			if e.act == "dive":
				e.vel = e.act_dir * float(m.lunge)
			if not e.act_hit:
				var to: Vector2 = game.player.pos2 - e.pos2
				var off := absf(e.act_dir.angle_to(to))
				var high: bool = game.player.above() and (m.get("low", false) or e.type == "scrapper")
				if to.length() < e.radius + float(m.reach) and (off < float(m.wide) or float(m.wide) >= PI) and not high and game.level.ray(e.pos2, game.player.pos2, game.level.all_low()) > 1.0:
					e.act_hit = true
					var way := to.normalized()
					var before: float = game.player.hp
					game.hurt_player(float(m.dmg) * e.might, way)
					if game.player.hp < before:
						var throw := float(m.get("push", 0.0))
						if e.type == "loader" and e.rig.made.get("arm", "") == "fork":
							throw += 10.0
						game.player.push += way * throw
			if e.timer <= 0.0:
				e.state = "recover"
				e.timer = float(m.rec)
				e.act_whole = e.timer
				show_fan(e, game, false)
				e.eye_mat.emission_energy_multiplier = 3.0
		"recover":
			# Open for a moment, and giving ground if it is right on top of him.
			e.vel = e.vel.lerp(-dir * (1.6 if dist < e.radius + 0.9 else 0.0), minf(1.0, delta * 9.0))
			var m: Dictionary = MOVES[e.act]
			# On to the next of the string while he is still there.
			if m.has("next") and e.timer < float(m.rec) * 0.6 and dist < e.radius + float(MOVES[m.next].reach) + 1.2 and randf() < 0.7 * hardness():
				start(e, game, m.next, dir)
			elif e.timer <= 0.0:
				stop(e, randf_range(0.7, 1.3) / maxf(0.5, hardness()))

# The floor jumps where a heavy blow comes down.
static func _slam_down(e: Node, game: Node, m: Dictionary) -> void:
	var wide: float = e.radius + float(m.reach)
	var at := Vector2(e.pos2)
	if float(m.wide) < PI:
		at += e.act_dir * (e.radius + 0.7)
		wide = 1.0
	var spot := Vector3(at.x, 0.1, at.y)
	for i in 18:
		var d := Vector2.from_angle(i * TAU / 18.0)
		game.fx.smoke(spot + Vector3(d.x, 0.05, d.y) * wide * 0.7, 0.7, 0.5, Color(0.3, 0.29, 0.27, 0.35))
		game.fx.spray(spot, Vector3(d.x, 0.2, d.y), Color(1.0, 0.7, 0.35), 2, wide * 5.0, 0.2, 0.22)
	game.fx.mark(spot, Color(0.02, 0.02, 0.02, 0.7), wide)
	game.fx.light(spot + Vector3.UP * 0.4, Color(1.0, 0.5, 0.25), 4.0, 6.0, 0.12)
	game.sfx.play("boom", -8.0, 1.2)
	game.camera_kick(Vector2.ZERO, 0.35)

# A blow of his meets its guard. True if it stopped it.
static func blocks(e: Node, game: Node, way: Vector2, move: Dictionary, charge: float) -> bool:
	if e.state != "guard" or e.down > 0.0 or e.stun > 0.0 or e.alt > 0.0:
		return false
	var front: Vector2 = e.act_dir
	if front.dot(-way) < -0.2:
		return false
	# A heavy one goes through, and leaves it rattled.
	var heavy: bool = move.has("ender") or move.get("kind", "") in ["slam", "launch", "ram", "spin"] or charge > 0.5 or float(move.get("dmg", 0.0)) >= 30.0
	if heavy:
		stop(e, 0.8)
		game.fight.daze(e, 0.3)
		game.hud.say("GUARD SMASHED", 0.6)
		return false
	var at: Vector3 = e.position + Vector3(front.x * e.radius, 0.2 if e.type != "scrapper" else 0.8, front.y * e.radius)
	game.fx.spray(at, Vector3(front.x, 0.5, front.y), Color(1.0, 0.9, 0.6), 18, 10.0, 0.9, 0.25)
	game.fx.light(at, Color(1.0, 0.85, 0.6), 3.5, 4.0, 0.08)
	game.sfx.play("clank", 0.0, 1.5)
	game.camera_kick(-way * 0.15, 0.2)
	game._freeze(70)
	e.push += way * 2.0 / e.mass
	game.player.push -= way * 4.0
	# Off the guard and straight into its own.
	if randf() < 0.6 * hardness():
		var answer: String = {"gunner": "butt", "loader": "swipe"}.get(e.type, "slash")
		start(e, game, answer, -way)
		e.timer *= 0.8
		e.act_whole = e.timer
	return true

# A red fan on the floor: where the blow will come, filling as it winds up.
static func show_fan(e: Node, game: Node, on: bool, m := {}, k := 0.0) -> void:
	if not on:
		if is_instance_valid(e.fan):
			e.fan.visible = false
		return
	if e.type == "drone":
		return
	var wide := minf(PI, float(m.wide))
	if not is_instance_valid(e.fan):
		e.fan = MeshInstance3D.new()
		e.fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		e.fan.material_override = mat
		e.fan.mesh = ImmediateMesh.new()
		game.world.add_child(e.fan)
		e.tree_exiting.connect(e.fan.queue_free)
	e.fan.visible = true
	e.fan.position = Vector3(e.pos2.x, 0.06, e.pos2.y)
	e.fan.rotation.y = atan2(e.act_dir.x, e.act_dir.y)
	var mesh: ImmediateMesh = e.fan.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var far: float = e.radius + float(m.reach)
	var steps := 24
	for i in steps:
		var a := Vector3(sin(lerpf(-wide, wide, float(i) / steps)), 0, cos(lerpf(-wide, wide, float(i) / steps)))
		var b := Vector3(sin(lerpf(-wide, wide, float(i + 1) / steps)), 0, cos(lerpf(-wide, wide, float(i + 1) / steps)))
		# Faint all over, and a brighter rim that closes in on the edge as the blow comes due.
		for band in [[0.25, far, 0.02, 0.1 + 0.1 * k], [far * k * 0.9, far * k * 0.9 + 0.09, 0.4 * k, 0.4 * k], [far - 0.07, far, 0.5, 0.5]]:
			var inner := Color(1.0, 0.12, 0.04, band[2])
			var outer := Color(1.0, 0.12, 0.04, band[3])
			for v in [[a * band[0], inner], [a * band[1], outer], [b * band[1], outer], [a * band[0], inner], [b * band[1], outer], [b * band[0], inner]]:
				mesh.surface_set_color(v[1])
				mesh.surface_add_vertex(v[0])
	mesh.surface_end()
