extends "res://scripts/enemy.gd"
# The Foreman: the machine that holds the factory's lift. A loader built up to twice the size.
#  1. Armor. Three great plates. Only a heavy club blow, a blast or a thrown drum shifts them.
#  2. Core. Bare, but it shrugs almost everything off while it stands. Put the loop round it (E) or trip
#     it on a tight cable and it goes down, core up: that is when to hit it.
#  3. At half strength it calls two scrappers and comes faster.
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
		_layer.visible = game.mode == "play"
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
	if down > 0.0 or stage == 1:
		return
	if Brawl.busy(self):
		Brawl.stop(self, 1.0)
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
	super.think(delta, game_)
	var off := pos2 - _post
	if off.length() > LEASH:
		pos2 = _post + off.limit_length(LEASH)
		position.x = pos2.x
		position.z = pos2.y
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

# Stragglers from earlier rooms do not join this fight: any far off are gone.
func _send_off(game_: Node) -> void:
	for e in game_.enemies.duplicate():
		if e != self and not e.dead and not e.practice() and e.type != "barrel" and e.pos2.distance_to(pos2) > 12.0:
			game_.enemies.erase(e)
			e.queue_free()

# It comes apart in stages: blasts up its body, its helpers die with it, and the room shakes.
func _ending() -> void:
	if not dead or not is_instance_valid(game):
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
