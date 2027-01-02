extends "res://scripts/enemy.gd"
# The Foreman: the machine that holds the factory's lift. A loader built up to twice the size.
#  1. Armor. Three great plates. Only a heavy club blow, a blast or a thrown drum shifts them.
#  2. Core. Bare, but it shrugs almost everything off while it stands. Put the loop round it (E) or trip
#     it on a tight cable and it goes down, core up: that is when to hit it.
#  3. At half strength it calls two scrappers and comes faster.
# Stand off and it charges down a marked lane; lead it into something solid and it knocks itself down.
# It fights as a loader does (robot_fight.gd), with the same lamps and floor warnings, only bigger.
const UI := preload("res://scripts/ui.gd")
const BIG := 1.9
const PLATE_HP := 90.0
const CORE_HP := 1100.0
# A blow has to be this hard to move a plate: a light cut is not, a heavy one is.
const HEAVY := 34.0
const DOWN_FOR := 3.8
# It stays by what it is guarding.
const LEASH := 6.0
# It sleeps until he comes this close, then takes a moment to wake.
const NOTICE := 8.5
const WAKE := 2.0
const CHARGE_TELL := 1.0
const CHARGE_TIME := 0.75
const CHARGE_SPEED := 13.0

var stage := 1
var plates: Array = []          # [mesh, hp]
var core: MeshInstance3D
var helpers: Array = []
var _said := 0.0
var _cleared := false
var _post := Vector2.ZERO
var _pulled := 0.0
var _call := 2.0
var _layer: CanvasLayer
var _bar: ColorRect
var _hint: Label
var _mark: Control
var _asleep := true
var _woken := 0.0
var _charge_wait := 5.0
var _hit_him := false
var _lane: MeshInstance3D
var _puff := 0.0
var _told := false
var _glow: OmniLight3D

func setup(_kind: String, at: Vector2) -> void:
	Machine.forced = {"legs": "treads", "torso": "torso_furnace", "head": "head_cab", "arm": "ball", "hand": "saw", "coat": "1"}
	super.setup("loader", at)
	Machine.forced = {}
	hp = CORE_HP
	hp_full = CORE_HP
	radius = 1.7
	mass = 2000.0
	speed = 2.1
	might = 0.7
	ponder = 1.25
	_post = at
	rig.scale = Vector3.ONE * BIG
	_armor()
	_screen()
	tree_exiting.connect(_ending)

func _armor() -> void:
	var torso: Node3D = rig.part.torso
	var paint := B.mat(Color(0.5, 0.3, 0.04), 0.45, 0.55)
	var dark := B.mat(Color(0.05, 0.05, 0.055), 0.7, 0.4)
	# Where, how big, how it is turned. Front is -Z.
	for d in [[Vector3(0, 0.36, -0.62), Vector3(0.86, 0.62, 0.12), Vector3(0.08, 0, 0)],
			[Vector3(0.72, 0.86, -0.06), Vector3(0.52, 0.14, 0.66), Vector3(0, 0, -0.32)],
			[Vector3(-0.72, 0.86, -0.06), Vector3(0.52, 0.14, 0.66), Vector3(0, 0, 0.32)]]:
		var plate := B.box(torso, d[1], paint, d[0], d[2])
		var thin: int = d[1].min_axis_index()
		var wide := Vector3(d[1].x, d[1].y, d[1].z)
		wide[thin] = 0.02
		# Black bars across the outer face, and a bolt at each corner.
		var out := Vector3.ZERO
		out[thin] = -d[1][thin] * 0.5 if thin == 2 else d[1][thin] * 0.5
		var along: int = 0 if thin != 0 else 1
		var other: int = 3 - thin - along
		for i in [-0.25, 0.25]:
			var bar := Vector3.ZERO
			bar[along] = d[1][along] * 0.12
			bar[other] = d[1][other] * 0.98
			bar[thin] = 0.02
			var at := out
			at[along] = d[1][along] * i
			B.box(plate, bar, dark, at)
		for x in [-0.42, 0.42]:
			for z in [-0.4, 0.4]:
				var at := out
				at[along] = d[1][along] * x
				at[other] = d[1][other] * z
				B.ball(plate, 0.045, dark, at)
		plates.append([plate, PLATE_HP])
	core = B.ball(torso, 0.16, B.mat(Color(0.3, 0.05, 0.0), 0.0, 0.4, Color(1.0, 0.45, 0.1), 1.3), Vector3(0, 0.34, -0.5))
	_collect(body)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.5, 0.22)
	_glow.omni_range = 7.0
	_glow.light_energy = 0.15
	_glow.position = Vector3(0, 2.6, -1.9)
	add_child(_glow)

# Its name, what is left of it, and what to do about it.
func _screen() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	_mark = Control.new()
	_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.draw.connect(_paint_mark)
	_layer.add_child(_mark)
	var box := VBoxContainer.new()
	# Along the bottom, clear of the step line at the top.
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -380.0
	box.offset_right = 380.0
	box.offset_top = -150.0
	box.offset_bottom = -30.0
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_layer.add_child(box)
	var name_ := Label.new()
	name_.text = "THE FOREMAN"
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_.add_theme_font_size_override("font_size", 34)
	name_.add_theme_font_override("font", UI.HEAD)
	name_.add_theme_color_override("font_outline_color", Color.BLACK)
	name_.add_theme_constant_override("outline_size", 6)
	box.add_child(name_)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.65)
	back.custom_minimum_size = Vector2(760, 16)
	box.add_child(back)
	_bar = ColorRect.new()
	_bar.position = Vector2(2, 2)
	_bar.size = Vector2(756, 12)
	back.add_child(_bar)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 30)
	_hint.add_theme_font_override("font", UI.BODY)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 6)
	box.add_child(_hint)

# Not over the death screen or the menus.
func _process(_delta: float) -> void:
	if _layer and is_instance_valid(game):
		_layer.visible = game.mode == "play" and not _asleep
		_mark.queue_redraw()

# When it stands between you and the camera, a ring shows where you are.
func _paint_mark() -> void:
	var cam: Camera3D = game.camera
	var me := Vector3(game.player.pos2.x, 1.1, game.player.pos2.y)
	var at := cam.unproject_position(me)
	# The line from your chest to the camera, where it passes the machine.
	var to := cam.global_position - me
	var flat := Vector2(to.x, to.z)
	var k: float = (pos2 - game.player.pos2).dot(flat) / flat.length_squared()
	if k <= 0.0 or game.player.pos2.lerp(Vector2(cam.global_position.x, cam.global_position.z), k).distance_to(pos2) > radius or 1.1 + to.y * k > (2.0 if down > 0.0 else 4.2):
		return
	_mark.draw_arc(at, 34.0, 0.0, TAU, 40, Color(0.35, 0.95, 0.9, 0.9), 4.0, true)
	_mark.draw_circle(at, 5.0, Color(0.35, 0.95, 0.9, 0.9))

func _draw_bar() -> void:
	if stage == 1:
		var left := 0.0
		for p in plates:
			left += maxf(0.0, p[1])
		_bar.size.x = 756.0 * left / (PLATE_HP * 3.0)
		_bar.color = Color(0.95, 0.7, 0.15)
		_hint.text = "Armor: heavy blows, blasts or a thrown drum"
	else:
		_bar.size.x = 756.0 * clampf(hp / CORE_HP, 0.0, 1.0)
		_bar.color = Color(1.0, 0.25, 0.1)
		_hint.text = "HIT THE CORE" if down > 0.0 else game.hud.device_words("Bring it down: loop it (E) or trip it on a tight cable")

# ---------------- what it shrugs off ----------------

# Only a parry breaks into what it is doing.
func trip() -> void:
	if game and game.club.parried == Engine.get_process_frames() and Brawl.busy(self):
		Brawl.stop(self, 1.2)
		stagger = 1.0

func toss(_fast: float) -> void:
	pass

# Only the cable brings it down, and only once the armor is off.
func fall(way: Vector2, seconds: float) -> void:
	if seconds >= 1.5 and game.cord_on and game.cord._touching(pos2, radius + 0.8) != Vector2.INF:
		topple(way)

func topple(way: Vector2) -> void:
	if down > 0.0 or stage == 1 or _asleep:
		return
	if Brawl.busy(self):
		Brawl.stop(self, 1.0)
	if state in ["ready", "rush"]:
		_charge_over(0.0)
	down = DOWN_FOR
	down_all = DOWN_FOR
	down_way = way.normalized() if way.length() > 0.1 else -Vector2.from_angle(randf() * TAU)
	down_hit = false
	wary = DOWN_FOR + 3.0
	state = "move"
	vel = Vector2.ZERO
	game.hud.say("IT IS DOWN", 1.2)
	game.sfx.play("boom", -2.0, 0.6)
	game.camera_kick(down_way * 0.4, 0.6)

func damage(amount: float, dir: Vector2, force: float) -> bool:
	hit_flash = 0.07
	if _asleep:
		_woken = maxf(_woken, 0.01)
		return false
	push += dir * force / mass
	rig.hit(dir, rotation.y, amount * 0.3)
	var front := Vector3(pos2.x - dir.x * radius, 1.8, pos2.y - dir.y * radius)
	if stage == 1:
		if amount < HEAVY:
			if _said <= 0.0:
				_said = 3.0
				game.hud.say("ARMOR: HIT IT HARDER", 1.0)
			game.fx.spray(front, Vector3(-dir.x, 0.4, -dir.y), Color(1.0, 0.85, 0.5), 10, 9.0, 0.7, 0.2)
			return false
		var best: Array = []
		for p in plates:
			if p[1] > 0.0 and (best.is_empty() or p[1] < best[1]):
				best = p
		if not best.is_empty():
			best[1] -= minf(amount, PLATE_HP * 0.4)
			game.fx.spray(front, Vector3(-dir.x, 0.6, -dir.y), Color(1.0, 0.8, 0.4), 30, 12.0, 1.0, 0.4)
			game.sfx.play("clank", 0.0, 0.45)
			if best[1] <= 0.0:
				_lose_plate(best[0], dir)
		return false
	hp -= amount * (1.0 if down > 0.0 else 0.08) / float(T.v.enemy_health)
	if down > 0.0:
		game.fx.spray(position + Vector3.UP * 0.6, Vector3(dir.x, 0.8, dir.y), Color(1.0, 0.6, 0.2), 24, 11.0, 1.1, 0.4)
	if stage == 2 and hp < CORE_HP * 0.5:
		stage = 3
		speed = 2.9
		rig.tear(dir, game.world)
		game.hud.say("IT IS CALLING FOR HELP", 1.4)
		game.sfx.play("spawn", 0.0, 0.5)
	return hp <= 0.0

func _lose_plate(plate: MeshInstance3D, dir: Vector2) -> void:
	# It comes away as real wreckage, at its own size.
	rig._drop([plate], rig.global_transform.affine_inverse() * plate.global_position, Vector3.RIGHT, 0.12, dir, game.world)
	plate.visible = false
	meshes.erase(plate)
	var at := position + Vector3.UP * 0.9
	game.fx.spray(at, Vector3.UP, Color(1.0, 0.75, 0.35), 50, 14.0, 1.3, 0.5)
	game.fx.smoke(at, 1.6, 1.2)
	game.fx.light(at, Color(1.0, 0.7, 0.35), 8.0, 10.0, 0.2)
	game.sfx.play("boom", -1.0, 1.0)
	game.camera_kick(dir * 0.4, 0.55)
	stagger = 1.2
	if Brawl.busy(self):
		Brawl.stop(self, 1.2)
	if plates.all(func(p: Array) -> bool: return p[1] <= 0.0):
		stage = 2
		game.hud.say("THE CORE IS BARE", 1.6)

# ---------------- each frame ----------------

func think(delta: float, game_: Node) -> void:
	# Nothing stuns it, throws it or lifts it.
	if not _cleared:
		_cleared = true
		_send_off(game_)
	daze = 0.0
	stun = 0.0
	hurled = 0.0
	alt = 0.0
	rise = 0.0
	_said -= delta
	# The loop round it: a moment's strain, and over it goes.
	var h: Node = game_.hook
	if h.state == "stuck" and h.what.get("e") == self:
		_pulled += delta
		if _pulled > 0.35:
			_pulled = 0.0
			if stage == 1:
				game_.hud.say("THE ARMOR HOLDS. BREAK IT FIRST", 1.4)
				h.drop()
			elif down <= 0.0:
				var way: Vector2 = game_.player.pos2 - pos2
				h.drop()
				topple(way)
	else:
		_pulled = 0.0
	if _asleep:
		_sleep(delta, game_)
		return
	_charge_wait -= delta
	if state in ["ready", "rush"]:
		_charge(delta, game_)
	else:
		super.think(delta, game_)
		# The small loader's own rush is not for this one: it has the marked lane.
		if state in ["windup", "charge"]:
			state = "move"
			vel = Vector2.ZERO
		var to: Vector2 = game_.player.pos2 - pos2
		if _charge_wait <= 0.0 and down <= 0.0 and born <= 0.0 and not Brawl.busy(self) and to.length() > 3.8 and game_.player.hp > 0.0 and game_.level.ray(pos2, game_.player.pos2) > 1.0:
			_wind_up(to.normalized())
		# Walked too far from its post, it drifts back.
		if pos2.distance_to(_post) > LEASH and state == "move":
			pos2 = pos2.move_toward(_post, 3.5 * delta)
			position.x = pos2.x
			position.z = pos2.y
	_wear(delta, game_)
	# Brighter when it winds up; flickering once it is failing.
	var want := 5.0 if state in ["ready", "tell"] else (2.8 if down > 0.0 else 1.6)
	if stage == 3:
		want *= 0.75 + 0.5 * absf(sin(time * 17.0) * sin(time * 5.3))
	_glow.light_energy = lerpf(_glow.light_energy, want, minf(1.0, delta * 8.0))
	if born <= 0.0:
		body.scale = Vector3.ONE
	# It goes through whatever is in its way.
	if vel.length() > 0.4:
		game_.level.smash(pos2, radius + 0.3, ["wood", "glass", "concrete"], 500.0 * delta, vel.normalized())
		game_.props.push(Vector3(pos2.x, 0.0, pos2.y), radius + 0.5, 6.0 * delta * 10.0)
	if stage == 3:
		_call -= delta
		helpers = helpers.filter(func(e: Variant) -> bool: return is_instance_valid(e) and not e.dead)
		var others: int = game_.enemies.filter(func(e: Node) -> bool: return e != self and not e.dead and not e.practice() and e.type != "barrel").size()
		if _call <= 0.0 and others < 2:
			_call = 9.0
			var at: Vector2 = game_.level.resolve(pos2 + Vector2(5.0 if helpers.is_empty() else -5.0, -1.0), 0.8)
			helpers.append(game_._spawn("scrapper", at))
			game_._spawn_flare(at)
	core.scale = Vector3.ONE * (1.1 + 0.15 * sin(time * 12.0) if down > 0.0 else 1.0)
	_draw_bar()

# Dormant at its post until he comes near: then the lamp comes up, it shakes itself and the fight is on.
func _sleep(delta: float, game_: Node) -> void:
	time += delta
	hit_flash -= delta
	born -= delta
	body.scale = Vector3.ONE
	# Slumped on its tracks until it wakes, then it heaves itself up.
	var slump := 1.0 - smoothstep(0.35, 0.9, _woken / WAKE)
	position.y = height - 0.45 * slump
	rotation.x = -0.24 * slump
	if beam:
		beam.visible = false
	rig.move(delta * 0.15, position, Vector2.ZERO, "move", rotation.y, Vector2(0, -1))
	eye_mat.emission_energy_multiplier = 0.15
	if _woken <= 0.0 and game_.player.pos2.distance_to(pos2) < NOTICE:
		_woken = 0.01
		game_.sfx.play("servo", 2.0, 0.35)
		game_.sfx.play("crumble", -4.0, 0.6)
		game_.hud.say("THE FOREMAN WAKES", WAKE)
	if _woken <= 0.0:
		return
	_woken += delta
	var k := clampf(_woken / WAKE, 0.0, 1.0)
	var to: Vector2 = game_.player.pos2 - pos2
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.y), minf(1.0, delta * 2.5))
	rotation.z = sin(time * 38.0) * 0.025 * sin(k * PI)
	eye_mat.emission_energy_multiplier = 0.15 + 11.0 * k * k
	_glow.light_energy = 0.15 + 5.0 * k * k
	game_.camera_kick(Vector2.ZERO, 0.08 + 0.2 * k)
	_puff -= delta
	if _puff <= 0.0:
		_puff = 0.28
		var d := Vector2.from_angle(randf() * TAU) * radius
		game_.fx.smoke(Vector3(pos2.x + d.x, 0.15, pos2.y + d.y), 0.9, 0.8, Color(0.3, 0.29, 0.27, 0.4))
		game_.fx.spray(position + Vector3(d.x * 0.6, 1.0, d.y * 0.6), Vector3.UP, Color(1.0, 0.75, 0.4), 6, 7.0, 0.9, 0.3)
	if k >= 1.0:
		_asleep = false
		rotation.x = 0.0
		rotation.z = 0.0
		eye_mat.emission_energy_multiplier = 3.0
		game_.sfx.play("boom", 0.0, 0.5)
		game_.camera_kick(Vector2.ZERO, 0.9)
		game_.props.push(Vector3(pos2.x, 0.0, pos2.y), radius + 4.0, 9.0)

# ---------------- the charge ----------------

func _wind_up(dir: Vector2) -> void:
	state = "ready"
	act_dir = dir
	timer = CHARGE_TELL
	_hit_him = false
	vel = Vector2.ZERO
	game.sfx.play("servo", 0.0, 0.45)
	if not _told:
		_told = true
		game.hud.say("IT CHARGES. GET OUT OF THE LANE", 1.4)

func _charge(delta: float, game_: Node) -> void:
	time += delta
	timer -= delta
	hit_flash -= delta
	_shine()
	var lit := hit_flash > 0.0
	if lit != was_lit:
		was_lit = lit
		for m in meshes:
			m.material_overlay = flash_mat if lit else null
	var to: Vector2 = game_.player.pos2 - pos2
	if state == "ready":
		var k := clampf(1.0 - timer / CHARGE_TELL, 0.0, 1.0)
		# It lines up with him, then holds that line for the last third.
		if timer > CHARGE_TELL * 0.35:
			act_dir = act_dir.slerp(to.normalized(), minf(1.0, delta * 6.0)).normalized()
		eye_mat.emission_energy_multiplier = 3.0 + 9.0 * k
		_show_lane(game_, k)
		_puff -= delta
		if _puff <= 0.0:
			_puff = 0.2
			var back := pos2 - act_dir * radius
			game_.fx.smoke(Vector3(back.x, 0.3, back.y), 0.7, 0.6, Color(0.1, 0.1, 0.1, 0.25))
			game_.fx.spray(Vector3(back.x, 0.15, back.y), Vector3(-act_dir.x, 0.25, -act_dir.y), Color(1.0, 0.6, 0.25), 8, 11.0, 0.35, 0.25)
		rig.move(delta * 3.0 * k, position, act_dir * 0.8, "move", rotation.y, to.normalized())
		if timer <= 0.0:
			state = "rush"
			timer = CHARGE_TIME
			_lane.visible = false
			game_.sfx.play("dash", 2.0, 0.4)
	else:
		# (vel, so that a tight cable across the lane catches its feet)
		vel = act_dir * CHARGE_SPEED
		var next := pos2 + vel * delta
		game_.level.smash(next, radius + 0.3, ["wood", "glass", "concrete"], 60.0, act_dir)
		game_.props.push(Vector3(next.x, 0.0, next.y), radius + 0.8, 14.0)
		var held: Vector2 = game_.level.resolve(next, radius * 0.85)
		pos2 = held
		rig.move(delta, position, vel, "move", rotation.y, act_dir)
		game_.fx.spray(Vector3(pos2.x - act_dir.x * radius, 0.1, pos2.y - act_dir.y * radius), Vector3(-act_dir.x, 0.4, -act_dir.y), Color(1.0, 0.7, 0.3), 4, 9.0, 0.6, 0.25)
		if not _hit_him and game_.player.pos2.distance_to(pos2) < radius + 0.5 and not game_.player.above():
			_hit_him = true
			game_.hurt_player(24.0 * might, act_dir)
			game_.player.push += act_dir * 16.0
		if held.distance_to(next) > 0.12:
			_crash(game_)
		elif timer <= 0.0 or pos2.distance_to(_post) > LEASH + 5.0:
			_charge_over(0.6)
	position = Vector3(pos2.x, height, pos2.y)
	rotation.y = lerp_angle(rotation.y, atan2(-act_dir.x, -act_dir.y), minf(1.0, delta * 10.0))
	_draw_bar()

func _charge_over(rest: float) -> void:
	state = "move"
	vel = Vector2.ZERO
	stagger = rest
	cooldown = maxf(cooldown, rest)
	_charge_wait = 6.0 if stage == 3 else 9.0
	eye_mat.emission_energy_multiplier = 3.0
	if _lane:
		_lane.visible = false

# Into something solid at full speed: that costs it a plate's worth, or puts it on its back.
func _crash(game_: Node) -> void:
	var at := position + Vector3(act_dir.x * radius, 0.4, act_dir.y * radius)
	game_.fx.spray(at, Vector3(-act_dir.x, 0.7, -act_dir.y), Color(1.0, 0.8, 0.4), 60, 14.0, 1.2, 0.5)
	game_.fx.debris(at, Vector3(-act_dir.x, 0.8, -act_dir.y), Color(0.32, 0.31, 0.29), 16, 7.0, 0.8)
	game_.fx.smoke(at, 2.0, 1.2, Color(0.3, 0.29, 0.27, 0.45))
	game_.sfx.play("boom", 2.0, 0.8)
	game_.camera_kick(act_dir * 0.6, 0.9)
	_charge_over(2.0)
	if stage == 1:
		damage(PLATE_HP, -act_dir, 0.0)
		stagger = 2.0
	else:
		topple(-act_dir)
		down = 2.6
		down_all = 2.6

# The lane it is about to come down, filling as it winds up.
func _show_lane(game_: Node, k: float) -> void:
	if not is_instance_valid(_lane):
		_lane = MeshInstance3D.new()
		_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		_lane.material_override = mat
		_lane.mesh = ImmediateMesh.new()
		game_.world.add_child(_lane)
		tree_exiting.connect(_lane.queue_free)
	_lane.visible = true
	_lane.position = Vector3(pos2.x, 0.07, pos2.y)
	_lane.rotation.y = atan2(act_dir.x, act_dir.y)
	var wide := radius + 0.4
	var far := minf(CHARGE_SPEED * CHARGE_TIME, (game_.level.ray(pos2, pos2 + act_dir * 12.0)) * 12.0) + radius
	var mesh: ImmediateMesh = _lane.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# [left, right, near, far end, strength]: a faint bed, two bright sides and a bar running up it.
	for q in [[-wide, wide, 0.0, far, 0.09 + 0.1 * k], [-wide, -wide + 0.09, 0.0, far, 0.5], [wide - 0.09, wide, 0.0, far, 0.5], [-wide, wide, far * k - 0.2, far * k, 0.5 * k]]:
		var c := Color(1.0, 0.12, 0.04, q[4])
		var a := Vector3(q[0], 0, q[2])
		var b := Vector3(q[1], 0, q[2])
		var d := Vector3(q[1], 0, q[3])
		var e := Vector3(q[0], 0, q[3])
		for v in [a, b, d, a, d, e]:
			mesh.surface_set_color(c)
			mesh.surface_add_vertex(v)
	mesh.surface_end()

# The harder it has been hit, the more it shows.
func _wear(delta: float, game_: Node) -> void:
	_puff -= delta
	if stage < 2 or _puff > 0.0 or state == "ready":
		return
	_puff = 0.35 if stage == 2 else 0.16
	var at := position + Vector3(randf_range(-0.9, 0.9), randf_range(0.5, 1.6) * (0.4 if down > 0.0 else 1.0), randf_range(-0.9, 0.9))
	game_.fx.spray(at, Vector3.UP, Color(1.0, 0.7, 0.3), 5 if stage == 2 else 9, 6.0, 1.3, 0.35)
	# Smoke hangs for seconds, so only now and then.
	if stage == 3 and randf() < 0.22:
		game_.fx.smoke(at, 0.5, 0.8, Color(0.07, 0.07, 0.07, 0.25))

# Stragglers from earlier rooms do not join this fight: any far off are gone.
func _send_off(game_: Node) -> void:
	# In the test lab whatever was sent in stays.
	if is_instance_valid(game_.lab):
		return
	for e in game_.enemies.duplicate():
		if e != self and not e.dead and not e.practice() and e.type != "barrel" and e.pos2.distance_to(pos2) > 12.0:
			game_.enemies.erase(e)
			e.queue_free()

# It comes apart in stages: blasts up its body, its helpers die with it, and the room shakes.
func _ending() -> void:
	# Only when it was beaten: a restart or a cleared room takes it away quietly.
	if hp > 0.0 or not is_instance_valid(game):
		return
	var g: Node = game
	var at := position
	g.fight.slow = 0.9
	g.level.shaken = 1.0
	for e in helpers:
		if is_instance_valid(e) and not e.dead:
			g._kill.call_deferred(e, Vector2(0, 1))
	for i in 6:
		var where := at + Vector3(randf_range(-1.4, 1.4), randf_range(-0.4, 1.8), randf_range(-1.4, 1.4))
		g.get_tree().create_timer(i * 0.14, false, false, true).timeout.connect(func() -> void:
			if not is_instance_valid(g):
				return
			g.fx.explosion(where, 1.4 if i < 5 else 3.2)
			g.fx.spray(where, Vector3.UP, Color(1.0, 0.75, 0.35), 60, 16.0, 1.4, 0.7)
			g.camera_kick(Vector2.ZERO, 0.6 if i < 5 else 1.0))
