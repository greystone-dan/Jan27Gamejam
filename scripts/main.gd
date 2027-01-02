extends Node
# Runs the sandbox: world, camera, bullets, spawning, optional waves and input.
const T := preload("res://scripts/tune.gd")
const B := preload("res://scripts/build.gd")
const Music := preload("res://scripts/music.gd")
const Gore := preload("res://scripts/gore.gd")
const Repair := preload("res://scripts/repair.gd")
const Tips := preload("res://scripts/tips.gd")
const Level := preload("res://scripts/level.gd")
const Player := preload("res://scripts/player.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Fx := preload("res://scripts/fx.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Cover := preload("res://scripts/cover.gd")
const Hud := preload("res://scripts/hud.gd")
const Records := preload("res://scripts/records.gd")
const Touch := preload("res://scripts/touch.gd")


const Cord := preload("res://scripts/cord.gd")
const Puzzle := preload("res://scripts/puzzle.gd")
const Machine := preload("res://scripts/machine.gd")
const Bare := preload("res://scripts/bare.gd")
const Club := preload("res://scripts/club.gd")
const Fight := preload("res://scripts/fight.gd")
const Hook := preload("res://scripts/hook.gd")
const HOME := Vector2(-2, -11.4)
const Surface := preload("res://scripts/surface.gd")
const Vhs := preload("res://scripts/vhs.gd")
const Style := preload("res://scripts/style.gd")
const Looks := preload("res://scripts/looks.gd")
const WayLight := preload("res://scripts/way_light.gd")
const Props := preload("res://scripts/props.gd")
const Coil := preload("res://scripts/coil.gd")
const Stir := preload("res://scripts/stir.gd")
const Nades := preload("res://scripts/nades.gd")
const Lab := preload("res://scripts/lab.gd")

var world: Node3D
var level: Node3D
var player: Node3D
var fx: Node3D
var sfx: Node
var touch: CanvasLayer
var hud: CanvasLayer
var camera: Camera3D

var enemies: Array = []
var bullets: Array = []
var bolts: Array = []
var grenades: Array = []
var grenade_wait := 6.0
var queue: Array = []
var mode := "title"
var wave := 0
var kills := 0
var spawn_wait := 0.0
var wave_wait := 1.0
var trauma := 0.0
var kick := Vector2.ZERO
var kick_vel := Vector2.ZERO
var look := Vector2.ZERO
var freeze_until := 0
var last_freeze := 0
var using_pad := false
var pad_aim := Vector2(0, -1)
var pressed := {}
var bot: Callable
var env: Environment
var vhs: CanvasLayer
var surround: WorldEnvironment
# The simulated air, the coil's shield and his grenades. air stays null where the graphics card cannot run it.
var air: Node3D
var coil: Node3D
var stir: Stir
var nades: Node3D
var plasmas: Array = []

# Sandbox switches, set from the panel or the keyboard.
var still := false
var god := false
var endless_ammo := false
var slow := false
var waves_on := false
var panel_open := true
# What B puts down.
var material := "concrete"
var panel_tab := 0
var cord: Node3D
var cord_on := true
var hurry := false
var pulled_back := 0
var puzzle: Node3D
# The consoles and targets of the test lab, in that room only.
var lab: Node3D
var room_name := "arena"
var home_at := HOME
# Cable won by clearing rooms, and which rooms have paid out.
var spool := 0.0
var cleared := {}
var mouse_moved := Vector2.ZERO
var mouse_speed := Vector2.ZERO
# Flat surfaces, plain lights, no shadows, fog or glow. Remembered between runs.
# Pieces of robot lying about, for scrappers to use.
var scraps: Array = []
# Loose objects with real weight.
var props: Node3D
# 0 is everything, 1 flat surfaces and plain light, 2 bare shapes for phones and the browser.
var graphics := 0
var simple := false
var bare: Node3D
var fill_light: DirectionalLight3D
var stick_was := Vector2.ZERO
# The slingshot: where the mouse was when you took hold, and how far you have pulled since.
var FULL_PULL: float:
	get:
		return float(T.v.throw_pull)
# Off: the loop goes where the mouse points. On: drag back from him, like a slingshot.
var drag_throw := false
var pull_age := 0
var pressed_at := Vector2.ZERO
var far_kept := 7.0
var aim_pressed := Vector2.ZERO
var pull_from := Vector2.ZERO
var pulled := Vector2.ZERO
var pulling_back := false
# The cable button did something else this time, such as plugging in.
var cable_spent := false
# After a throw you go on facing that way until the mouse moves again.
var aim_kept := Vector2.ZERO
var aim_moved := 0.0
var room_clock := 0.0
var hook: Node3D
var repairs: Node3D
var _gore: Node3D
# What he has been told and has used, kept from room to room.
var tips := Tips.new()
var club: Node3D
var slow_time := 0.0
# A press that began on the panel never fires the gun.
var held_by_panel := false
const SLOW_SPEED := 0.25
# Number keys 3 to 9 and then 0, in order.
const SPAWNS := [["gunner", "Gunner"], ["scrapper", "Scrapper"], ["drone", "Drone"], ["loader", "Loader"], ["dummy", "Dummy"], ["mover", "Mover"], ["barrel", "Barrel"], ["assembler", "Assembler"], ["boss", "The Foreman"]]
# People, where this build has them.
const PEOPLE := [["raider", "Raider"], ["trooper", "Trooper"], ["brute", "Brute"]]

var tracer_mesh: BoxMesh
var tracer_mat: ShaderMaterial
var bolt_mat: ShaderMaterial

func _ready() -> void:
	tips.game = self
	T.restore()
	sfx = Sfx.new()
	add_child(sfx)
	var tune := Music.new()
	tune.game = self
	add_child(tune)
	tracer_mesh = BoxMesh.new()
	tracer_mesh.size = Vector3(0.014, 0.014, 1.0)
	tracer_mat = ShaderMaterial.new()
	tracer_mat.shader = preload("res://shaders/tracer.gdshader")
	bolt_mat = tracer_mat.duplicate()
	bolt_mat.set_shader_parameter("tint", Vector3(1.0, 0.16, 0.06))
	bolt_mat.set_shader_parameter("bright", 1.5)
	tracer_mat.render_priority = 26
	bolt_mat.render_priority = 26
	var saved := ConfigFile.new()
	graphics = 2 if OS.has_feature("web") else 0
	if saved.load("user://graphics.cfg") == OK:
		graphics = saved.get_value("graphics", "level", graphics)
		# One step better than last time, in case something else was slowing the computer down.
		eased = clampi(int(saved.get_value("graphics", "eased", 0)) - 1, 0, EASE.size())
	simple = graphics > 0
	Surface.simplify(simple, graphics == 2)
	B.lamps_off = graphics == 2
	_environment()
	touch = Touch.new()
	touch.game = self
	add_child(touch)
	vhs = Vhs.new()
	add_child(vhs)
	_start()
	_warm()
	# "Explosion lab.bat" starts the game straight in the lab.
	if "lab" in OS.get_cmdline_user_args():
		start_lab.call_deferred()

# Reads in every enemy behind the start screen, one a frame. Otherwise the first of each kind
# would stall the game for a moment in the middle of a fight.
func _warm() -> void:
	for kind: String in Machine.PAINT:
		await get_tree().process_frame
		Machine._load(kind)
	if Enemy.Person.here():
		for kind: String in Enemy.Person.KINDS:
			await get_tree().process_frame
			Enemy.Person.Human.make(Enemy.Person.KINDS[kind].body, true).free()

func _environment() -> void:
	var e := Environment.new()
	env = e
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.002, 0.003, 0.006)
	# A faint made-up sky, seen only as reflections, so bare metal has something to catch.
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/reflected.gdshader")
	e.sky = Sky.new()
	e.sky.sky_material = sky_mat
	e.sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.2, 0.36, 0.42)
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.glow_strength = 1.0
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 0.85
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# The browser cannot do volumetric fog, so it gets plain haze.
		e.fog_enabled = true
		e.fog_light_color = Color(0.05, 0.07, 0.1)
		e.fog_density = 0.025
	else:
		e.ssao_enabled = true
		e.ssao_intensity = 4.0
		e.ssao_radius = 1.2
		e.ssr_enabled = true
		e.volumetric_fog_enabled = true
		e.volumetric_fog_albedo = Color(0.62, 0.68, 0.7)
		e.volumetric_fog_length = 48.0
		e.volumetric_fog_anisotropy = 0.35
		e.volumetric_fog_ambient_inject = 0.25
	var w := WorldEnvironment.new()
	w.environment = e
	surround = w
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 0.95
	add_child(w)
	# A dim cold fill from above, so shapes read even in the dark corners.
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.55, 0.65, 0.9)
	fill.light_energy = 0.035
	fill.rotation = Vector3(-1.0, 0.6, 0.0)
	add_child(fill)
	fill_light = fill

func apply_graphics() -> void:
	if simple != (graphics > 0):
		graphics = 1 if simple else 0
	var plain := graphics == 2
	Surface.simplify(simple, plain)
	Machine.simplify(plain, world)
	player.dress(simple)
	B.lamps_off = plain
	# The last level, and its bare room, may still be waiting to be freed.
	if is_instance_valid(bare) and bare.get_parent() != level:
		bare = null
	if plain and not is_instance_valid(bare):
		bare = Bare.new()
		level.add_child(bare)
		bare.setup(level)
	if is_instance_valid(bare):
		bare.visible = plain
	for n in level.room.get_children() + level.covers + level.stones:
		if n is Node3D and n != level.room.winch:
			n.visible = not plain
	level.room.plain = plain
	vhs.spare(plain)
	hud.screen_rect.visible = not plain
	env.adjustment_enabled = not plain
	# On a sharp phone screen the 3D picture is drawn smaller and stretched.
	# Worked out first and put in place once, below: each change makes the card build all its pictures again, and
	# turning everything up and straight back down between two levels crashed a real one.
	var want := {"scale": clampf(620.0 / maxf(1.0, get_window().size.y), 0.35, 1.0) if plain else 1.0}
	var full := not simple
	var desktop := RenderingServer.get_current_rendering_method() != "gl_compatibility"
	env.glow_enabled = full
	want.ssao = full and desktop
	want.ssr = full and desktop
	env.volumetric_fog_enabled = full and desktop
	env.fog_enabled = full and not desktop
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if full else Environment.REFLECTION_SOURCE_DISABLED
	want.msaa = int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")) if full else int(Viewport.MSAA_DISABLED)
	want.soft = int(Viewport.SCREEN_SPACE_AA_DISABLED)
	_wind()
	for f in level.fogs:
		f.visible = full
	for l in world.find_children("*", "Light3D", true, false):
		if l.has_meta("fire"):
			continue
		if not l.has_meta("shadow"):
			l.set_meta("shadow", l.shadow_enabled)
		l.shadow_enabled = full and l.get_meta("shadow")
		if l != player.torch and l != player.halo and not fx.is_ancestor_of(l) and not (is_instance_valid(air) and air.is_ancestor_of(l)):
			if not l.has_meta("lit"):
				l.set_meta("lit", l.visible)
			l.visible = l.get_meta("lit") and not plain
	player.halo.visible = not plain
	fx.dark = plain
	fill_light.light_energy = 0.035 if full else (1.5 if plain else 0.45)
	fill_light.light_color = Color(0.9, 0.9, 0.95) if plain else Color(0.55, 0.65, 0.9)
	apply_look()
	_ease(want)

# Settings that are not read every frame. Called when a slider moves.
func apply_look() -> void:
	env.ambient_light_energy = float(T.v.ambient) + (1.0 if graphics == 2 else (0.55 if simple else 0.0))
	Style.apply(env, level)
	if graphics == 0:
		fill_light.light_energy = T.v.style_skylight
		fill_light.light_color = Looks.colour("haze", Color(0.55, 0.65, 0.9))
	Surface.detail(float(T.v.detail))
	env.tonemap_exposure = T.v.exposure
	env.glow_intensity = T.v.glow
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		env.volumetric_fog_density = T.v.fog
	else:
		env.fog_density = float(T.v.fog) * 1.14
	for f in level.fogs:
		f.material.density = T.v.ground_fog
	player.torch.light_energy = T.v.torch
	player.halo.light_energy = T.v.halo
	player.torch.spot_angle = T.v.torch_wide
	player.torch.light_volumetric_fog_energy = T.v.torch_beam
	hud.screen.set_shader_parameter("edges", T.v.edges)
	# The liminal look wants flat, sickly light and a haze, not deep black.
	var washed: bool = vhs.repaints_room()
	env.ambient_light_color = Color(0.62, 0.56, 0.32) if washed else Looks.colour("amb", Color(0.2, 0.36, 0.42))
	env.ambient_light_energy += 0.5 if washed else 0.0
	# A level with a look of its own gets a bit more in the shadows, so its colour reads.
	env.ambient_light_energy *= Looks.num("lift", 1.0)
	# The plain renderer has no lit haze to fill the dark, so its shadows get more light.
	if graphics == 0 and RenderingServer.get_current_rendering_method() == "gl_compatibility":
		env.ambient_light_energy += 0.3
		env.ambient_light_color = Looks.shadows(env.ambient_light_color)
	env.volumetric_fog_albedo = Color(0.75, 0.7, 0.45) if washed else Style.haze(Color(0.62, 0.68, 0.7))
	env.fog_light_color = Color(0.16, 0.14, 0.07) if washed else Style.haze(Color(0.62, 0.68, 0.7)) * 0.11  # plain fog glows by itself, so it has to be dark

func _start() -> void:
	if world:
		world.queue_free()
	if hud:
		hud.queue_free()
	Engine.time_scale = 1.0
	enemies.clear()
	scraps.clear()
	Machine.host = self
	bullets.clear()
	bolts.clear()
	grenades.clear()
	plasmas.clear()
	grenade_wait = 6.0
	queue.clear()
	wave = 0
	kills = 0
	wave_wait = 1.0
	trauma = 0.0
	kick = Vector2.ZERO
	kick_vel = Vector2.ZERO
	world = Node3D.new()
	add_child(world)
	fx = Fx.new()
	fx.sfx = sfx
	world.add_child(fx)
	level = Level.new()
	level.fx = fx
	level.layout = room_name
	level.HALF = Puzzle.data(room_name).get("half", Vector2(19.0, 14.0))
	Looks.choose(room_name)
	level.mood = Looks.mood(Puzzle.data(room_name).get("mood", {}))
	level.gaps = Puzzle.data(room_name).get("gaps", [])
	level.extra = Puzzle.data(room_name).get("covers", [])
	level.floors = Puzzle.data(room_name).get("floors", [])
	level.base_at = Puzzle.data(room_name).get("base", Vector2(-6, -5.35))
	world.add_child(level)
	fx.ground = level
	fx.on_front = _front
	player = Player.new()
	player.game = self
	world.add_child(player)
	fx.puffs.hero = player
	home_at = Puzzle.data(room_name).get("home", HOME)
	cord = null
	puzzle = Puzzle.new()
	world.add_child(puzzle)
	puzzle.build(room_name, level, self)
	hook = Hook.new()
	hook.game = self
	world.add_child(hook)
	fight = Fight.new()
	fight.game = self
	world.add_child(fight)
	club = Club.new()
	club.game = self
	world.add_child(club)
	stir = Stir.new()
	stir.game = self
	coil = Coil.new()
	coil.game = self
	world.add_child(coil)
	repairs = Repair.new()
	repairs.game = self
	world.add_child(repairs)
	nades = Nades.new()
	nades.game = self
	world.add_child(nades)
	cord = Cord.new()
	cord.game = self
	cord.socket = level.room.BASE
	cord.winch = level.room.winch
	world.add_child(cord)
	props = Props.new()
	props.game = self
	world.add_child(props)
	props.scatter(Puzzle.data(room_name), room_name)
	player.pos2 = home_at
	cord.reset(home_at)
	look = home_at
	pulled_back = 0
	room_clock = 0.0
	camera = Camera3D.new()
	camera.fov = 38.0
	world.add_child(camera)
	camera.position = _cam_offset()
	camera.current = true
	_wind(true)
	Looks.dress(level)
	var way := WayLight.new()
	way.game = self
	world.add_child(way)
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	apply_graphics()
	lab = null
	if room_name == "lab":
		lab = Lab.new()
		world.add_child(lab)
		lab.build(self)
	for foe in Puzzle.data(room_name).get("foes", []):
		_spawn(foe[0], foe[1])
	if room_name != "arena":
		return
	for at in [Vector2(-3, -7), Vector2(-2, -8), Vector2(11, 1), Vector2(-11, 8), Vector2(2, 9)]:
		_spawn("barrel", at)
	# Something to shoot straight away.
	_spawn("dummy", Vector2(2.0, -3.2))
	_spawn("dummy", Vector2(7.5, -3.0))
	_spawn("mover", Vector2(1.5, -8.0))

# Whether this machine can simulate smoke. The browser version of the engine lacks what wind.gd is built
# on and cannot even read the script, so nothing may preload it.
static func can_simulate() -> bool:
	return RenderingServer.has_method("get_rendering_device") and RenderingServer.get_current_rendering_method() == "forward_plus" \
		and RenderingServer.call("get_rendering_device") != null

# Turns the simulated air on or off to suit the graphics level. One lasts through every level: throwing away
# and making again everything it keeps on the graphics card, in the middle of a frame, is asking for trouble.
func _wind(fresh := false) -> void:
	var wanted: bool = graphics == 0 and can_simulate()
	if is_instance_valid(air) and (not wanted or air.is_queued_for_deletion()):
		air.queue_free()
		air = null
	if wanted:
		if not is_instance_valid(air):
			air = load("res://scripts/wind.gd").new()
			air.quality = int(T.v.air_quality)
			add_child(air)
			air.setup(camera, surround)
			air.movers = _stirring
		elif fresh:
			air.stop()
		air.camera = camera
		air.hero = player
	fx.air = air

# What shoves the air about: everyone on their feet, and how fast they are going.
func _stirring() -> Array:
	air.still = []
	for i in level.walls.size():
		var w: Rect2 = level.walls[i]
		if w.position.x < 500.0:
			var high := 1.15 if level.low[i] else 3.4
			air.still.append([Vector3(w.get_center().x, high * 0.5, w.get_center().y), Vector3(w.size.x * 0.5, high * 0.5, w.size.y * 0.5), 0.0])
	for side in [-1.0, 1.0]:
		air.still.append([Vector3(side * (level.HALF.x + 0.5), 2.0, 0), Vector3(0.5, 2.0, level.HALF.y + 1.0), 0.0])
		air.still.append([Vector3(0, 2.0, side * (level.HALF.y + 0.5)), Vector3(level.HALF.x + 1.0, 2.0, 0.5), 0.0])
	var out := []
	for who in [player] + enemies:
		var at := Vector3(who.pos2.x, 0.0, who.pos2.y)
		var was: Vector3 = who.get_meta("stood", at)
		var now: float = air.clock
		var gap: float = maxf(0.008, now - float(who.get_meta("stood_at", now - 1.0)))
		who.set_meta("stood", at)
		who.set_meta("stood_at", now)
		out.append([at, 0.34, 1.6, ((at - was) / gap).limit_length(14.0)])
	return out

# ---------------- explosion lab ----------------

var lab_repeat := false
var lab_robots := true
var lab_kind := "blast"
var lab_wait := 0.0

# An empty, harmless arena with the sliders open and a blast going off again and again.
func start_lab() -> void:
	if can_simulate() and graphics != 0:
		graphics = 0
		simple = false
		apply_graphics()
	start_at("arena")
	clear_all()
	set_waves(false)
	still = true
	god = true
	endless_ammo = true
	lab_repeat = true
	lab_wait = 0.8
	panel_open = true
	hud.panel.visible = true
	hud.open_page("Explosions")
	_cursor()
	hud.say("EXPLOSION LAB", 2.0)

# Up the screen from him and a little to the right, clear of the panel, wherever he walks.
func _lab_spot() -> Vector2:
	var at: Vector2 = player.pos2 + Vector2(3.4, -0.6).rotated(-_turn())
	return at.clamp(-level.HALF + Vector2(2, 2), level.HALF - Vector2(2, 2))

func lab_blast(kind: String) -> void:
	if mode != "play":
		return
	lab_kind = kind
	lab_wait = 3.2
	var at := _lab_spot()
	if lab_robots or kind == "robot":
		var near := enemies.filter(func(e: Node) -> bool: return not e.dead and e.pos2.distance_to(at) < 3.5)
		for i in range(near.size(), 1 if kind == "robot" else 3):
			var e := _spawn(["gunner", "scrapper", "gunner"][i], at + Vector2.from_angle(i * TAU / 3.0 + 0.6) * (0.3 if kind == "robot" else 1.7))
			e.born = 0.0
	match kind:
		"blast":
			_blast(Vector3(at.x, 0.4, at.y), float(T.v.nade_size), float(T.v.nade_hurt), 0.0)
		"plasma":
			plasma_blast(Vector3(at.x, 0.4, at.y), float(T.v.plasma_size))
		"robot":
			for e in enemies.duplicate():
				if not e.dead and e.pos2.distance_to(at) < 2.0:
					_kill(e, Vector2.from_angle(randf() * TAU))

func _lab(delta: float) -> void:
	if lab_repeat:
		lab_wait -= delta
		if lab_wait <= 0.0:
			lab_blast(lab_kind)
			level.mend()

func connect_link() -> void:
	mode = "play"
	hud.title.visible = false
	hud.menu.open(false)
	if touch.active:
		# The panel covers too much of a phone to start open.
		panel_open = false
	hud.panel.visible = panel_open
	_cursor()
	sfx.play("spawn", -4.0, 1.4)

func _cursor() -> void:
	var free: bool = hud.panel.visible or mode != "play"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free else Input.MOUSE_MODE_HIDDEN

# ---------------- cable rooms ----------------

func go_to_room(name: String) -> void:
	room_name = name
	set_waves(false)
	rebuild()
	hud.say(Puzzle.data(name).name.to_upper(), 2.0)

# The lift carries you on. The first time through a room, the base winch gets more cable.
func clear_room() -> void:
	var won := not cleared.has(room_name)
	cleared[room_name] = true
	if won:
		spool += float(T.v.cord_prize)
	var how := "%d:%02d     %d KILLS     %s" % [int(room_clock) / 60, int(room_clock) % 60, kills,
		"NEVER PULLED BACK" if pulled_back == 0 else "PULLED BACK %d TIME%s" % [pulled_back, "" if pulled_back == 1 else "S"]]
	var name: String = Puzzle.data(room_name).name.to_upper()
	# A level ends on its own screen, with the next one built behind it. Bots play straight on.
	var tally := {}
	if room_name in Puzzle.Levels.ORDER and not bot.is_valid():
		tally = {"id": room_name, "name": name, "time": room_clock, "kills": kills, "run": hud.best_hits, "pulled": pulled_back,
			"cable": int(T.v.cord_prize) if won else 0}
	# Saved before the next room is built, so the menus there know about it.
	if not tally.is_empty():
		tally.was = Records.finish(tally.id, tally.time)
	next_room()
	if not tally.is_empty():
		tally.next = room_name if room_name != "lab" else ""
		show_result(tally)
	elif room_name != "arena":
		hud.say("%s CLEARED\n%s%s" % [name, how, "\n+%d M OF CABLE" % int(T.v.cord_prize) if won and T.v.cord_prize > 0.0 else ""], 4.5)

func show_result(tally: Dictionary) -> void:
	mode = "result"
	pressed.clear()
	hud.banner_time = 0.0
	hud.menu.show_result(tally)
	touch.release()
	_cursor()

# On from the result screen into the level that is waiting.
func end_result() -> void:
	mode = "play"
	pressed.clear()
	hud.menu.open(false)
	if room_name != "arena":
		hud.say(Puzzle.data(room_name).name.to_upper(), 2.0)
	_cursor()

func next_room() -> void:
	var was := room_name
	var i: int = Puzzle.ORDER.find(room_name) + 1
	if was == Puzzle.Levels.ORDER[-1]:
		go_to_room("lab")
		hud.say("THAT IS THE DEMO\nTHANKS FOR PLAYING", 7.0)
		return
	go_to_room(Puzzle.ORDER[i % Puzzle.ORDER.size()])
	if i == Puzzle.ORDER.size():
		hud.say("ALL CABLE ROOMS DONE", 3.0)

# From the title card.
func start_at(name: String) -> void:
	if name != room_name:
		panel_open = false
		go_to_room(name)
	connect_link()
	if name == "lab":
		hud.say("TEST LAB\nE USES A CONSOLE     TAB JUMPS BETWEEN ZONES", 4.5)

# The tight cable catches something: trips it, burns it, and can take a limb off.
func zap(e: Node, at: Vector2) -> void:
	var away: Vector2 = (e.pos2 - at).normalized() if e.pos2.distance_to(at) > 0.01 else Vector2.from_angle(randf() * TAU)
	var spot := Vector3(at.x, 0.5, at.y)
	fx.spray(spot, Vector3(away.x, 0.5, away.y), Color(0.55, 0.8, 1.0), 22, 11.0, 0.9, 0.3)
	fx.light(spot, Color(0.5, 0.8, 1.0), 5.0, 6.0, 0.16)
	sfx.play("glass_tick", -4.0, 0.5, 0.2)
	sfx.play("clank", -6.0, 0.7)
	camera_kick(away * 0.1, 0.12)
	e.trip()
	var hit := float(T.v.cord_shock)
	if e.rig:
		var limb: int = e.rig.facing(-away)
		if limb >= 0:
			e.rig.wound_limb(limb, hit, away, world)
	if e.damage(hit, away, 5.0):
		_kill(e, away)

# Current jumps from one robot to the next, two or three times.
func arc_from(from: Node, hurt: float) -> void:
	var at: Vector2 = from.pos2
	var hit := [from]
	for jump in 3:
		var next: Node = null
		var near := 4.5
		for e in enemies:
			if not e.dead and not e in hit and e.type != "barrel" and e.pos2.distance_to(at) < near:
				near = e.pos2.distance_to(at)
				next = e
		if next == null:
			return
		hit.append(next)
		fx.arc(Vector3(at.x, 0.9, at.y), Vector3(next.pos2.x, 0.9, next.pos2.y), 0.16)
		var way: Vector2 = (next.pos2 - at).normalized()
		at = next.pos2
		next.trip()
		if next.damage(hurt, way, 3.0):
			_kill(next, way)

# Made when the first person turns up.
func gore() -> Node3D:
	if not is_instance_valid(_gore) or _gore.get_parent() != world:
		_gore = Gore.new()
		_gore.game = self
		world.add_child(_gore)
	return _gore

# ---------------- sandbox ----------------

func rebuild() -> void:
	_start()
	connect_link()

# Sent out again from the base, leaving everything else as it was.
func respawn() -> void:
	player.hp = 100.0
	player.pos2 = home_at
	cord.reset(home_at)
	hurry = false
	player.vel = Vector2.ZERO
	player.push = Vector2.ZERO
	player.invuln = 2.5
	player.cover = -1
	player.travel = {}
	player.rise()
	connect_link()

func clear_all(type := "") -> void:
	for e in enemies.duplicate():
		if type == "" or e.type == type:
			e.dead = true
			enemies.erase(e)
			e.queue_free()
	for list in [bolts, grenades]:
		for b in list:
			b.n.queue_free()
			if b.has("ring"):
				b.ring.queue_free()
		list.clear()
	queue.clear()
	wave_wait = 2.5

func set_waves(on: bool) -> void:
	waves_on = on
	queue.clear()
	wave = 0
	wave_wait = 1.0

func toggle(what: String) -> void:
	if what == "waves_on":
		set_waves(not waves_on)
	else:
		set(what, not get(what))
	if what == "simple":
		graphics = (graphics + 1) % 3
		eased = 0
		simple = graphics > 0
		apply_graphics()
		_save_graphics()
		hud.say(["FULL GRAPHICS", "SIMPLE GRAPHICS", "BARE GRAPHICS"][graphics], 1.2)
	if what == "cord_on":
		cord.reset(player.pos2)

# From the panel: somewhere near that you can see, clear of the panel and of you.
func spawn_near(type: String) -> void:
	spawn_at(type, _near_spot(1.0))

# To one of the test lab's zones, plugged in at its socket so the cable is short and clear.
func lab_go(zone: int) -> void:
	if room_name != "lab":
		go_to_room("lab")
	var z: Array = Lab.ZONES[zone]
	dangle = 0.0
	player.pos2 = z[1]
	player.vel = Vector2.ZERO
	player.push = Vector2.ZERO
	cord.socket = z[2]
	home_at = z[1]
	cord.reset(z[1])
	hook.drop()
	look = z[1]
	hud.say(str(z[0]).to_upper(), 1.5)

# Everything in the lab as it was, with him left where he stands.
func lab_reset() -> void:
	var at: Vector2 = player.pos2
	var socket: Vector2 = cord.socket
	var home := home_at
	var waves := waves_on
	go_to_room("lab")
	player.pos2 = at
	cord.socket = socket
	home_at = home
	cord.reset(at)
	look = at
	if waves:
		set_waves(true)
	hud.say("LAB RESET", 1.5)

func _near_spot(gap: float) -> Vector2:
	var view := get_viewport().get_visible_rect().grow(-90.0)
	var at := _spawn_point()
	for i in 80:
		var p: Vector2 = player.pos2 + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 11.0)
		var on_screen := camera.unproject_position(Vector3(p.x, 0.5, p.y))
		if view.has_point(on_screen) and not (hud.panel.visible and hud.panel.get_global_rect().grow(40.0).has_point(on_screen)) and _clear(p, gap):
			at = p
			break
	return at

# Put down a piece of cover, across the way you are facing.
func build_at(kind: String, at: Vector2) -> void:
	material = kind
	if level.covers.size() >= 50:
		hud.say("Too much cover. Restart the room first", 1.5)
		return
	var size: Vector2 = level.size_for(kind, at - player.pos2)
	var room: Vector2 = level.HALF - size / 2 - Vector2(0.2, 0.2)
	at = at.clamp(-room, room)
	var area := Rect2(at - size / 2, size)
	if area.grow(Player.RADIUS).has_point(player.pos2):
		return
	for w in level.walls:
		if w.intersects(area):
			hud.say("Something is in the way", 0.9)
			return
	level.add_cover(kind, at, size)
	fx.smoke(Vector3(at.x, 0.3, at.y), 2.0, 0.6)
	sfx.play("clank", -6.0, 0.5)

func build_near(kind: String) -> void:
	build_at(kind, _near_spot(1.9))

func build_at_cursor() -> void:
	var at: Variant = _ground_at_cursor()
	if at != null:
		build_at(material, at)

func _clear(p: Vector2, gap := 1.0) -> bool:
	if level.resolve(p, gap).distance_to(p) > 0.05:
		return false
	for e in enemies:
		if e.pos2.distance_to(p) < e.radius + 0.9:
			return false
	return true

# From the keyboard: where the crosshair is.
func spawn_at_cursor(type: String) -> void:
	if hud.over_panel():
		spawn_near(type)
		return
	var at: Variant = _ground_at_cursor()
	if at != null:
		spawn_at(type, level.resolve(at, 1.0))

func _ground_at_cursor() -> Variant:
	var on := crosshair()
	var from := camera.project_ray_origin(on)
	var dir := camera.project_ray_normal(on)
	if dir.y < -0.01:
		var hit := from + dir * (-from.y / dir.y)
		return Vector2(hit.x, hit.z)
	return null

func spawn_at(type: String, at: Vector2) -> void:
	if enemies.size() >= 60:
		hud.say("Too many. Clear some first", 1.2)
		return
	_spawn(type, at)
	_spawn_flare(at)

# ---------------- input ----------------

func next_tape() -> void:
	vhs.next()
	apply_look()

func set_paused(on: bool) -> void:
	mode = "paused" if on else "play"
	# Keys pressed in the menu do nothing in the room.
	pressed.clear()
	hud.menu.open(on)
	_cursor()

func restart_level() -> void:
	var waves := waves_on
	go_to_room(room_name)
	if waves:
		set_waves(true)

func to_title() -> void:
	set_waves(false)
	panel_open = false
	room_name = "arena"
	_start()
	mode = "title"
	_cursor()

# The two buttons at the top of a touch screen.
func use_line() -> void:
	var near: Dictionary = puzzle.near_socket
	if near.size() and (near.get("use", "") == "station" or (cord_on and hook.state != "held")):
		puzzle.plug()
	else:
		return
	cable_spent = true

# The next way the throw can feel.
func next_feel() -> void:
	T.v.throw_feel = fmod(float(T.v.throw_feel), float(Hook.FEELS.size())) + 1.0
	T.save()
	var now: Dictionary = hook.feel()
	hud.say("THROW: %s\n%s" % [now.name, now.about], 2.2)
	sfx.play("click", -4.0, 1.2)

func _cable_down() -> bool:
	var down: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_XBUTTON1) or Input.is_mouse_button_pressed(MOUSE_BUTTON_XBUTTON2) or Input.is_physical_key_pressed(KEY_E) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER) or touch.held("throw")
	if not down:
		cable_spent = false
	return down and not cable_spent

func touch_button(what: String) -> void:
	if what == "menu":
		panel_open = not panel_open
		hud.panel.visible = panel_open
		if mode == "paused":
			set_paused(false)
		touch.release()
	elif what == "camera":
		set_view()
	elif what == "pause" and mode != "dead":
		set_paused(mode == "play")
		touch.release()

# The game holds still while you set the camera with its sliders.
func set_view() -> void:
	if mode == "view":
		mode = "play"
	elif mode == "play" or mode == "paused":
		hud.menu.open(false)
		mode = "view"
		panel_open = false
		hud.panel.visible = false
	hud.view_panel.visible = mode == "view"
	touch.release()
	_cursor()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_moved += event.relative
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		using_pad = true
	elif event is InputEventMouseMotion or event is InputEventKey:
		using_pad = false

	var key: int = event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else 0
	var click: bool = event is InputEventMouseButton and event.pressed
	var pad: int = event.button_index if event is InputEventJoypadButton and event.pressed else -1

	if key == KEY_L:
		toggle("simple")
	if key == KEY_Y:
		next_feel()
	if key == KEY_P:
		next_tape()
	if mode == "result":
		if pad == JOY_BUTTON_A:
			get_viewport().set_input_as_handled()
			hud.menu.press_lit()
		return
	# Pads press whatever the menus have lit.
	if pad == JOY_BUTTON_A and (mode in ["title", "paused"] or hud.menu.sheet_up()):
		get_viewport().set_input_as_handled()
		hud.menu.press_lit()
		return
	if hud.menu.sheet_up():
		if key == KEY_ESCAPE or pad in [JOY_BUTTON_B, JOY_BUTTON_START]:
			hud.menu.close_page()
		return
	if mode == "title":
		if click and event.device == InputEvent.DEVICE_ID_EMULATION:
			touch.active = true
		if key == KEY_1:
			start_at(Puzzle.Levels.ORDER[0])
		elif key >= KEY_2 and key <= KEY_4:
			start_at(Puzzle.Levels.ORDER[key - KEY_1])
		elif key == KEY_0:
			start_at("lab")
		elif key == KEY_5 and can_simulate():
			start_lab()
		return
	if key == KEY_O or mode == "view" and (key in [KEY_ESCAPE, KEY_TAB, KEY_T] or pad in [JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_BACK]):
		set_view()
		return
	if mode == "view":
		return
	if key == KEY_TAB or key == KEY_T or pad == JOY_BUTTON_BACK:
		panel_open = not panel_open
		hud.panel.visible = panel_open
		_cursor()
	# A finger also arrives as a mouse click. In play the sticks handle it instead.
	if touch.active and event is InputEventMouse and (mode == "play" or mode == "paused"):
		return
	if event is InputEventMouseButton:
		if event.pressed:
			var on_panel: bool = hud.panel_has(event.position)
			if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				held_by_panel = on_panel
			if on_panel:
				return
	if mode == "dead":
		if key == KEY_R or pad == JOY_BUTTON_A or (click and event.button_index == MOUSE_BUTTON_LEFT):
			hurry = true
		return
	if key == KEY_ESCAPE or pad == JOY_BUTTON_START:
		set_paused(mode == "play")
	if mode == "paused":
		if pad == JOY_BUTTON_B:
			set_paused(false)
		return
	if mode == "play":
		if key >= KEY_3 and key <= KEY_9:
			spawn_at_cursor(SPAWNS[key - KEY_3][0])
		elif key == KEY_0:
			spawn_at_cursor(SPAWNS[7][0])
		elif key == KEY_B:
			build_at_cursor()
		elif key == KEY_M:
			level.mend()
		elif key == KEY_BACKSPACE:
			clear_all()
		elif pad == JOY_BUTTON_DPAD_UP:
			cord.power()
		elif key == KEY_N:
			next_room()
		elif key == KEY_H:
			toggle("still")
		elif key == KEY_E:
			use_line()
		elif key == KEY_J:
			toggle("slow")
		elif key == KEY_K:
			toggle("god")
		elif key == KEY_G:
			cord.power()
	var rolled: bool = click and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	if mode == "play" and (key == KEY_X or pad == JOY_BUTTON_LEFT_STICK):
		fight.toggle()
	if mode == "play" and rolled and Fight.foe(fight.target):
		# Locked on, the wheel goes round the targets.
		fight.cycle(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif pad == JOY_BUTTON_Y or rolled:
		pressed["swap"] = true
	if key == KEY_1 and player.gun != 0 or key == KEY_2 and player.gun != 1:
		pressed["swap"] = true
	if mode == "play" and (click and event.button_index in [MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2] or pad == JOY_BUTTON_LEFT_SHOULDER):
		use_line()
	if mode == "play" and click and event.button_index == MOUSE_BUTTON_LEFT:
		pressed["whip"] = true
	if mode == "play" and key == KEY_Q:
		pressed["drop"] = true
	if pad == JOY_BUTTON_RIGHT_SHOULDER and Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) <= 0.35:
		pressed["whip"] = true
	if key == KEY_R or pad == JOY_BUTTON_X:
		pressed["reload"] = true
	if key == KEY_SHIFT or pad == JOY_BUTTON_B:
		pressed["dash"] = true
	if key == KEY_SPACE or pad == JOY_BUTTON_A:
		pressed["jump"] = true
	if key == KEY_C or key == KEY_CTRL or pad == JOY_BUTTON_RIGHT_STICK:
		pressed["low"] = true
	_cursor()

# How far the mouse has been pulled since the melee button went down.
var _melee_from := Vector2.ZERO
func _melee_drag() -> Vector2:
	var size := get_viewport().get_visible_rect().size
	if Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER):
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		return stick * size.y * 0.2 if stick.length() > 0.6 else Vector2.ZERO
	var at := get_viewport().get_mouse_position()
	if pressed.has("whip"):
		_melee_from = at
	return at - _melee_from if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else Vector2.ZERO

func _read_input() -> Dictionary:
	var move := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		move.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		move.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		move.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		move.y += 1
	move = move.normalized()
	var aim := Vector2.ZERO
	var fire := false
	var peek := false
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.2:
		move = stick.limit_length(1.0)
	if using_pad:
		var right := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if right.length() > 0.3:
			pad_aim = _assist(right.normalized().rotated(-_turn()))
		aim = pad_aim
		peek = Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.35
		fire = Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.35
	else:
		var mouse := get_viewport().get_mouse_position()
		var from := camera.project_ray_origin(mouse)
		var dir := camera.project_ray_normal(mouse)
		if dir.y < -0.01:
			var hit := from + dir * ((Player.GUN_Y - from.y) / dir.y)
			aim = Vector2(hit.x, hit.z) - player.pos2
		# The right button aims and shoots, the left one clubs, E throws.
		peek = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not held_by_panel
		fire = peek
	var lean := 0.0
	# Alt makes A and D lean instead of walk.
	var leaning := Input.is_physical_key_pressed(KEY_ALT)
	if leaning and move.x != 0.0 and not using_pad:
		lean = signf(move.x)
		move.x = 0.0
	# On a gamepad, the club button blocks while you aim.
	var pad_club := Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)
	var pad_block := pad_club and Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.35
	if touch.active:
		move = touch.move
		pad_aim = _assist(touch.aim.rotated(-_turn()))
		aim = pad_aim
		fire = touch.fire
		peek = touch.aiming
		lean = 0.0
	# Up on the stick means up on the screen, however the camera is turned.
	move = move.rotated(-_turn())
	# How the mouse or right stick is moving, turned to match the floor, in screen heights a second.
	var step := maxf(0.001, get_process_delta_time())
	mouse_speed = mouse_speed.lerp(mouse_moved / get_viewport().get_visible_rect().size.y / step, minf(1.0, step * 22.0))
	mouse_moved = Vector2.ZERO
	var flick := mouse_speed
	if using_pad:
		var stick_now := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		flick = (stick_now - stick_was) / maxf(0.001, get_process_delta_time()) * 0.25 + stick_now * 2.5
		stick_was = stick_now
	if touch.active:
		flick = touch.flick
	flick = flick.rotated(-_turn()).limit_length(8.0)
	var far := aim.length() if aim.length() > 1.01 else 7.0
	var throwing: bool = _cable_down()
	var pull := Vector2.ZERO
	var mouse_at := get_viewport().get_mouse_position()
	var by_mouse: bool = not using_pad and not touch.active
	var by_drag: bool = by_mouse and drag_throw
	var can_put: bool = by_drag and get_window().has_focus() and not OS.has_feature("web")
	# The loop goes where you point, unless the switch for dragging back is on.
	var pointing: bool = by_mouse and not drag_throw
	if throwing and not pulling_back:
		pull_age = 0
		pressed_at = mouse_at
		far_kept = far
		aim_pressed = aim
		if can_put and hook.state in ["off", "out"]:
			# Start from the middle, so there is room to pull every way.
			get_viewport().warp_mouse(get_viewport().get_visible_rect().size / 2.0)
	pull_age += 1
	if throwing and pull_age < 4:
		pull_from = mouse_at
	if pointing:
		pulled = Vector2.ZERO
		aim_kept = Vector2.ZERO
		if throwing and hook.state == "ready":
			pull = aim.normalized() * clampf(far, 1.2, hook.reach_now())
	elif throwing and hook.state == "ready":
		if using_pad:
			pulled = Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)) * FULL_PULL
		else:
			pulled = touch.pulled * FULL_PULL / 260.0 if touch.active else pull_from - mouse_at
		if pulled.length() > Hook.SIDE * (2.5 if using_pad else 1.0):
			# The floor is seen at a slant. Allow for it, so the throw goes exactly opposite your pull.
			var flat := pulled / Vector2(1.0, sin(deg_to_rad(float(T.v.cam_tilt)))) if not using_pad else pulled
			pull = flat.rotated(-_turn()) / FULL_PULL * hook.reach_now()
			aim = pull.normalized()
			far = minf(pull.length(), hook.reach_now())
			aim_kept = Vector2.ZERO if using_pad or touch.active else aim
			aim_moved = -30.0
		elif aim_kept == Vector2.ZERO and not using_pad and not touch.active:
			aim_kept = aim_pressed
			aim_moved = 0.0
		if pull == Vector2.ZERO and by_mouse:
			aim = aim_kept
			far = far_kept
	elif pulling_back and not throwing and aim_kept != Vector2.ZERO:
		# The mouse is behind you after a pull. Put it where the loop is going.
		if can_put and hook.state == "ready" and hook.power <= 0.06:
			far = far_kept
			get_viewport().warp_mouse(pressed_at)
		elif can_put and hook.state == "ready":
			get_viewport().warp_mouse(camera.unproject_position(Vector3(hook.spot.x, Player.GUN_Y, hook.spot.y)))
	if not pulling_back or hook.state != "ready":
		if aim_kept != Vector2.ZERO:
			aim_moved += mouse_speed.length() * get_viewport().get_visible_rect().size.y * step
			aim = aim_kept
			if aim_moved > 20.0:
				aim_kept = Vector2.ZERO
	pulling_back = throwing
	return {"nade": Input.is_physical_key_pressed(KEY_V) or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT), "lean": lean, "crouch": pressed.has("crouch"), "move": move, "aim": aim, "fire": fire, "peek": peek, "cover": pressed.has("cover"), "jump": pressed.has("jump"), "low": pressed.has("low"), "dash": pressed.has("dash"), "reload": pressed.has("reload"), "swap": pressed.has("swap"), "launch": pressed.has("launch"), "whip": pressed.has("whip"), "drag": _melee_drag(), "block": Input.is_physical_key_pressed(KEY_F) or pad_block or touch.held("block"), "whip_held": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not held_by_panel and not touch.active or pad_club and not pad_block or touch.held("whip"), "reel": Input.is_physical_key_pressed(KEY_Q) or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN) or touch.held("reel"), "brace": Input.is_physical_key_pressed(KEY_Z) or Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT) or touch.held("brace"), "throw": throwing, "pull": pull, "far": far, "drop": pressed.has("drop"), "flick": flick}

# A gentle pull toward enemies close to where the right stick points.
func _assist(dir: Vector2) -> Vector2:
	var best := dir
	var best_angle := deg_to_rad(float(T.v.pad_assist))
	for e in enemies:
		var to: Vector2 = e.pos2 - player.pos2
		var a := absf(dir.angle_to(to))
		if a < best_angle and to.length() < 16.0 and e.type != "barrel":
			best_angle = a
			best = dir.slerp(to.normalized(), 0.7)
	return best

func crosshair() -> Vector2:
	if using_pad or touch.active or bot.is_valid():
		var p: Vector2 = player.pos2 + player.aim * 6.0
		return camera.unproject_position(Vector3(p.x, Player.GUN_Y, p.y))
	return hud.draw.get_local_mouse_position()

# ---------------- shooting ----------------

func bullet(from: Vector2, dir: Vector2, speed: float, dmg: float, force: float, life: float, pellet: bool, barrel := Vector3.INF) -> void:
	var n := B.node(world, tracer_mesh, tracer_mat, Vector3(from.x, Player.GUN_Y, from.y))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.rotation.y = atan2(-dir.x, -dir.y)
	n.visible = false
	# It is drawn leaving the barrel, and eases over to the line it really flies along.
	var ahead := 1.2
	var off := Vector3.ZERO
	if barrel != Vector3.INF:
		off = barrel - n.position
		var along := off.dot(Vector3(dir.x, 0, dir.y))
		ahead = maxf(0.0, along)
		off -= Vector3(dir.x, 0, dir.y) * along
	bullets.append({"off": off, "ahead": ahead, "skip": level.near_cover(player.pos2), "n": n, "p": from, "d": dir, "s": speed, "dmg": dmg, "f": force, "life": life, "gone": 0.0, "pellet": pellet, "full": dmg})

# Carry a shot forward, through or off whatever it meets.
# find(from, to) gives {"t", "who"} for the nearest body in the way, or {}.
# Returns {} while it is still flying, {"who", "at"} on a body, or {"at"} where it stopped.
func _fly(b: Dictionary, delta: float, skip: Array, find: Callable) -> Dictionary:
	var left: float = b.s * delta
	for n in 8:
		var from: Vector2 = b.p
		var to: Vector2 = from + b.d * left
		var wall: Dictionary = level.strike(from, to, skip)
		var body: Dictionary = find.call(from, to)
		if not body.is_empty() and (wall.is_empty() or body.t <= wall.t):
			b.p = from.lerp(to, body.t)
			b.gone += from.distance_to(b.p)
			return {"who": body.who, "at": b.p, "limb": body.get("limb", -1), "off": body.get("off", b.p), "wide": body.get("wide", 1.0)}
		if wall.is_empty():
			b.p = to
			b.gone += left
			return {}
		var at: Vector2 = from.lerp(to, wall.t)
		var gone: float = from.distance_to(at)
		b.gone += gone
		b.p = at
		left = maxf(0.0, left - gone)
		var kind: String = level.kind_of(wall.i)
		var k: Dictionary = Cover.KINDS[kind]
		_wall_effect(kind, at, b.d, wall.n, b.get("pellet", false))
		level.damage(wall.i, at, b.dmg, b.d, wall.n)
		var through: float = clampf(k.pass * float(T.v.pierce), 0.0, 1.0)
		var angle := rad_to_deg(asin(clampf(-b.d.dot(wall.n), 0.0, 1.0)))
		if wall.i >= 0 and through > 0.0 and b.dmg * through > b.full * 0.15:
			b.dmg *= through
			b.p = wall.out + b.d * 0.02
			left = maxf(0.0, left - at.distance_to(wall.out))
		elif angle < float(k.bounce) * float(T.v.ricochet):
			b.d = b.d.bounce(wall.n).rotated(randf_range(-0.07, 0.07))
			if b.d.dot(wall.n) < 0.05:
				b.d = (b.d + wall.n * 0.1).normalized()
			b.dmg *= 0.65
			b.p = at + wall.n * 0.03
			b.gone = 0.0
			b.n.rotation.y = atan2(-b.d.x, -b.d.y)
			sfx.play("ping", -9.0, 1.0, 0.25, 40)
			fx.spray(Vector3(at.x, Player.GUN_Y, at.y), Vector3(b.d.x, 0.1, b.d.y), Color(1.0, 0.85, 0.5), 12, 17.0, 0.25, 0.3)
		else:
			return {"at": at}
	return {"at": b.p}

func _wall_effect(kind: String, at2: Vector2, dir: Vector2, normal: Vector2, pellet: bool) -> void:
	var at := Vector3(at2.x, Player.GUN_Y, at2.y)
	var back := Vector3(normal.x, 0.25, normal.y)
	var few := 0.4 if pellet else 1.0
	var k: Dictionary = Cover.KINDS[kind]
	match kind:
		"metal":
			fx.impact(at, back, not pellet)
			fx.spray(at, back, Color(1.0, 0.9, 0.7), int(10 * few), 17.0, 0.8, 0.25)
		"concrete", "pillar":
			fx.chip(at, back, k.debris, not pellet)
		"wood":
			fx.shards.splinters(at, back, int(12 * few), k.debris, 5.5)
			if not pellet or randf() < 0.3:
				fx.smoke(at + back * 0.2, 0.45, 0.7, Color(0.4, 0.29, 0.18, 0.3))
		"glass":
			for i in int(10 * few):
				fx.shards.add(at, Vector3(dir.x, 0.1, dir.y) * randf_range(1.0, 5.0) + Vector3(randf_range(-1, 1), randf_range(-0.5, 1.5), randf_range(-1, 1)), 4.0, randf_range(0.02, 0.06), randf_range(0.01, 0.04), Color(0.035, 0.07, 0.08, 1.0))
	sfx.play(k.sound, -9.0, 1.0, 0.15, 40)

func _move_bullets(delta: float) -> void:
	# Cover beside anything standing tall does not protect it.
	var open := []
	for e in enemies:
		if e.type == "drone" or e.type == "loader" or e.type == "assembler" or e.practice() or (e.type == "gunner" and not e.crouched):
			open.append_array(level.near_cover(e.pos2))
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		b.life -= delta
		var was: Vector2 = b.p
		var hit := _fly(b, delta, b.skip + open, _enemy_between.bind(b.get("spare")))
		props.shot(was, b.p, b.d, b)
		if b.p.distance_to(was) < 4.0:
			fx.wake(Vector3(was.x, Player.GUN_Y, was.y), Vector3(b.p.x, Player.GUN_Y, b.p.y), 0.16 if b.pellet else 0.22)
		if hit.has("who") and _glance(hit, b):
			hit = {}
		var end: Vector2 = b.p
		var n: MeshInstance3D = b.n
		var length := minf(b.gone, 0.5 if b.pellet else float(T.v.tracer_length))
		length = minf(length, b.gone - b.ahead)
		n.visible = length > 0.05
		var nose := _seen(b, b.gone)
		var back := _seen(b, b.gone - maxf(length, 0.05))
		n.position = (nose + back) * 0.5
		if n.visible:
			n.basis = Basis.looking_at(nose - back)
		var thick := float(T.v.tracer_width)
		n.scale = Vector3((0.8 if b.pellet else 1.0) * thick, thick, maxf(length, 0.05))
		if hit.has("who"):
			_hit_enemy(hit.who, b, hit.limb, Vector3(end.x, Player.GUN_Y, end.y))
		if not hit.is_empty() or b.life <= 0.0:
			n.queue_free()
			bullets.remove_at(i)

# Where a shot is drawn once it has gone this far.
func _seen(b: Dictionary, gone: float) -> Vector3:
	var at: Vector2 = b.p - b.d * (b.gone - gone)
	return Vector3(at.x, Player.GUN_Y, at.y) + b.off * (1.0 - smoothstep(b.ahead, b.ahead + 7.0, gone))

# skipped is someone the shot has just glanced off.
func _enemy_between(from: Vector2, to: Vector2, skipped: Variant = null) -> Dictionary:
	var best := {}
	for e in enemies:
		if e.born > 0.2 or is_same(e, skipped):
			continue
		var close := Geometry2D.get_closest_point_to_segment(e.pos2, from, to)
		if close.distance_to(e.pos2) < e.radius + 0.12:
			var t := from.distance_to(close) / maxf(from.distance_to(to), 0.001)
			if best.is_empty() or t < best.t:
				best = {"t": t, "who": e, "off": e.pos2, "wide": e.radius + 0.12}
		if e.rig:
			for part in e.rig.targets(e.pos2):
				var pair := Geometry2D.get_closest_points_between_segments(from, to, part[0], part[1])
				if pair[0].distance_to(pair[1]) < part[2] + 0.06:
					var t := from.distance_to(pair[0]) / maxf(from.distance_to(to), 0.001)
					if best.is_empty() or t < best.t:
						best = {"t": t, "who": e, "limb": part[3], "off": pair[1], "wide": part[2] + 0.06}
	return best

func _player_between(from: Vector2, to: Vector2) -> Dictionary:
	var close := Geometry2D.get_closest_point_to_segment(player.hit_point(), from, to)
	if player.invuln <= 0.0 and close.distance_to(player.hit_point()) < player.hit_radius() + 0.1:
		return {"t": from.distance_to(close) / maxf(from.distance_to(to), 0.001), "who": player}
	return {}

# A shot that only catches the edge of a robot skips off its armour, leaves a groove and flies on.
func _glance(hit: Dictionary, b: Dictionary) -> bool:
	var e: Node = hit.who
	if e.type in ["barrel", "dummy", "mover"] or e.who != "" or float(T.v.armor) <= 0.0:
		return false
	var off: Vector2 = b.p - hit.off
	var edge := absf(off.cross(b.d)) / maxf(0.05, hit.wide)
	if edge < 1.0 - 0.34 * float(T.v.armor):
		return false
	var n: Vector2 = (off - b.d * off.dot(b.d)).normalized()
	if n == Vector2.ZERO:
		return false
	var at := Vector3(b.p.x, Player.GUN_Y, b.p.y) + Vector3(n.x, 0, n.y) * 0.02
	var d: Vector2 = b.d
	# The further out it caught, the less it turns.
	b.d = (d + n * lerpf(1.0, 0.25, clampf((edge - 0.5) * 2.0, 0.0, 1.0)) * randf_range(0.7, 1.2)).normalized()
	b.p += n * 0.12
	b.off = Vector3.ZERO
	b.gone = 0.0
	b.ahead = 0.0
	b["spare"] = e
	b.n.rotation.y = atan2(-b.d.x, -b.d.y)
	if e.rig:
		at = e.rig.scar(at, Vector3(d.x, 0, d.y), 0.8, true, Vector3(-n.x, 0, -n.y))
	fx.glance(at, Vector3(n.x, 0.0, n.y), Vector3(b.d.x, 0, b.d.y), not b.pellet)
	sfx.play("ping", -6.0, 1.0, 0.25, 35)
	hud.hit_mark = 0.05
	if e.damage(b.dmg * 0.35, d, b.f * 0.4 * float(T.v.knockback)):
		_kill(e, d)
	b.dmg *= 0.6
	return true

func _hit_enemy(e: Node, b: Dictionary, limb: int, at: Vector3) -> void:
	var dir: Vector2 = b.d
	var d3 := Vector3(dir.x, 0, dir.y)
	var died: bool = e.damage(b.dmg, dir, b.f * float(T.v.knockback))
	if e.rig:
		at = e.rig.scar(at, d3, 0.7 if b.get("pellet", false) else 1.0, false)
	if e.who != "":
		sfx.play("thump", -5.0, 1.5, 0.15, 45)
		hud.hit_mark = 0.08
		if died:
			_kill(e, dir)
		else:
			_freeze(12)
		return
	# The club hits through here too, and it is no pellet.
	# Sparks leave by the side of the body that was hit, not always straight back at him.
	var out: Vector2 = (Vector2(at.x, at.z) - e.pos2).normalized()
	if out.dot(dir) > -0.15:
		out = -dir
	out = (dir.bounce(out) + out).normalized()
	fx.impact(at, Vector3(out.x, 0.12, out.y), not b.get("pellet", false))
	if not e.practice() and e.type != "barrel":
		fx.oil(at, d3, 4, 7.0, 0.6)
	sfx.play("clank", -11.0, 1.0, 0.15, 45)
	sfx.play("hit", -7.0, 1.0, 0.12, 30)
	hud.hit_mark = 0.08
	if e.rig and not died:
		if limb < 0:
			limb = e.rig.facing(dir)
		if limb >= 0 and e.rig.wound_limb(limb, b.dmg, dir, world):
			# It comes off.
			fx.gibs(at, d3, Color(0.2, 0.2, 0.2), 8, 6.0)
			fx.oil(at, d3, 18, 8.0, 1.0)
			fx.spray(at, d3, Color(1.0, 0.75, 0.35), 20, 12.0, 1.1, 0.35)
			fx.mark(at, Color(0.01, 0.01, 0.012, 0.8), 1.3)
			sfx.play("wrench", 0.0, 1.0, 0.1)
			_freeze(50)
	if died:
		_kill(e, dir)
	else:
		_freeze(12)

func _kill(e: Node, dir: Vector2) -> void:
	if e.dead:
		return
	e.dead = true
	enemies.erase(e)
	fight.gone(e)
	var at: Vector3 = e.position
	var d3 := Vector3(dir.x, 0, dir.y)
	var type: String = e.type
	if e.rig:
		e.rig.burst(dir, world)
	e.queue_free()
	if type == "barrel":
		_blast(at, 3.6, 90.0, 20.0)
		return
	kills += 1
	repairs.drop(type, e.pos2)
	hud.kill_mark = 0.16
	if e.who != "":
		sfx.play("thump", 1.0, 0.8, 0.1, 30)
		sfx.play("crumble", -6.0, 1.7, 0.1, 40)
		_freeze(70)
		camera_kick(dir * 0.15, 0.2)
		return
	match type:
		"drone", "gunner":
			fx.gibs(at, d3, Color(0.35, 0.37, 0.42), 14)
			fx.pop(at, 1.25)
			fx.mark(at, Color(0.02, 0.02, 0.02, 0.7), 1.8)
			sfx.play("boom", -7.0, 1.7, 0.1, 40)
			_freeze(45)
			camera_kick(dir * 0.1, 0.18)
		"scrapper":
			at.y = 0.6
			fx.gibs(at, d3, Color(0.25, 0.25, 0.26), 12)
			fx.oil(at, d3, 20, 8.0, 1.0)
			fx.pop(at, 1.0)
			fx.mark(at, Color(0.01, 0.01, 0.012, 0.85), 2.0)
			sfx.play("wrench", 0.0, 0.8, 0.1, 30)
			sfx.play("boom", -10.0, 1.9, 0.1, 40)
			_freeze(45)
			camera_kick(dir * 0.1, 0.16)
		"assembler", "loader":
			at.y = 0.9
			fx.gibs(at, d3, Color(0.3, 0.25, 0.12), 30, 10.0)
			fx.oil(at, Vector3.UP, 50, 11.0, 1.3)
			fx.mark(at, Color(0.01, 0.01, 0.012, 0.9), 5.0)
			sfx.play("wrench", 4.0, 0.5)
			if club.striking() and player.pos2.distance_to(e.pos2) < 5.0:
				# Beaten apart rather than blown up: sparks, grit and a thump, and nothing that hides the next one.
				fx.pop(at, 1.9)
				fx.spray(at, d3 + Vector3.UP * 0.5, Color(1.0, 0.75, 0.4), 50, 17.0, 1.1, 0.5)
				fx.spray(at, Vector3.UP, Color(0.6, 0.85, 1.0), 20, 9.0, 1.4, 0.4)
				fx.wave(at, 5.5, 11.0, 0.8, 0.7)
				fx.light(at + Vector3.UP * 0.5, Color(1.0, 0.85, 0.65), 8.0, 9.0, 0.14)
				sfx.play("boom", -2.0, 0.9)
				level.shaken = maxf(level.shaken, 0.6)
				for o in enemies.duplicate():
					var far: Vector2 = o.pos2 - e.pos2
					if not o.dead and far.length() < 3.4:
						o.push += far.normalized() * 11.0 / sqrt(o.mass)
						o.fall(far.normalized(), 1.1)
			else:
				_blast(at, 3.2, 70.0, 0.0)
			_freeze(100)
			camera_kick(dir * 0.2, 0.35)

func _blast(at: Vector3, radius: float, dmg: float, player_dmg: float) -> void:
	fx.explosion(at, radius * 0.75)
	_freeze(70)
	var centre := Vector2(at.x, at.z)
	# The view is knocked back from it, harder the nearer it is.
	var from: Vector2 = look - centre
	var near := clampf(1.2 - from.length() / 16.0, 0.0, 1.0) * clampf(radius / 3.6, 0.5, 1.5) * float(T.v.boom_kick)
	camera_kick(from.limit_length(1.0) * 0.75 * near, 0.75 * near)
	level.shaken = maxf(level.shaken, clampf(radius / 3.6, 0.4, 1.0))
	level.blast(centre, radius, dmg)
	for e in enemies.duplicate():
		var to: Vector2 = e.pos2 - centre
		if not e.dead and to.length() < radius + e.radius:
			if e.damage(dmg, to.normalized(), 16.0 * float(T.v.knockback)):
				_kill(e, to.normalized())
	var to_p: Vector2 = player.pos2 - centre
	if player_dmg > 0.0 and to_p.length() < radius:
		hurt_player(player_dmg, to_p.normalized())

# The pressure front of any blast, as it passes each of them in turn: it staggers whoever the blast itself
# did not reach, sets the cable swinging and tugs at the view.
func _front(w: Dictionary, was: float, now: float) -> void:
	var centre := Vector2(w.at.x, w.at.z)
	for e in enemies:
		var d: float = e.pos2.distance_to(centre)
		if not e.dead and d > was and d <= now and e.type != "barrel":
			var hard: float = fx.force(w, Vector3(e.pos2.x, 1.0, e.pos2.y))
			if hard > 0.6:
				e.push += (e.pos2 - centre).normalized() * hard * 0.8 * float(T.v.knockback) / e.mass
				e.stagger = maxf(e.stagger, minf(0.35, hard * 0.05))
	# What is left of earlier robots is blown about too.
	for s in scraps:
		if not is_instance_valid(s) or s.is_in_group("loose"):
			continue
		var gap: float = s.position.distance_to(w.at)
		if gap > was and gap <= now:
			var hard: float = fx.force(w, s.position + Vector3.UP * 0.2)
			var out: Vector3 = s.position - w.at
			out.y = 0.0
			s.fling += (out.normalized() + Vector3.UP * randf_range(0.3, 0.7)) * hard * 0.7
			s.spin += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * hard * 2.0
	var far: float = player.pos2.distance_to(centre)
	if far > was and far <= now:
		var felt: float = fx.force(w, Vector3(player.pos2.x, 1.0, player.pos2.y))
		camera_kick((player.pos2 - centre).normalized() * felt * 0.02, 0.0)
		sfx.deafen(felt / 9.0)
	if cord_on and cord and cord.cable:
		var p: PackedVector3Array = cord.cable.p
		for i in range(2, p.size() - 2):
			var gap: float = p[i].distance_to(w.at)
			if gap > was and gap <= now:
				var hard: float = fx.force(w, p[i])
				if hard > 0.8:
					var out: Vector3 = p[i] - w.at
					out.y = 0.0
					cord.cable.wake(i - 2)
					cord.cable.push(i, (out.normalized() + Vector3.UP * 0.7) * hard * 0.6)

# The coil's charge: robots are dragged in, then lightning jumps between them. It does not hurt him.
func plasma_blast(at: Vector3, radius: float) -> void:
	var centre := Vector2(at.x, at.z)
	var near := enemies.filter(func(e: Node) -> bool: return not e.dead and e.pos2.distance_to(centre) < radius + e.radius)
	for e in near:
		e.push += (centre - e.pos2).limit_length(1.0) * 9.0 * float(T.v.plasma_pull) / e.mass
	fx.plasma(at, radius * 0.72, coil.tint, near.map(func(e: Node) -> Vector3: return Vector3(e.pos2.x, 0.9, e.pos2.y)))
	plasmas.append({"at": centre, "t": 0.14, "radius": radius})

func _move_plasmas(delta: float) -> void:
	for i in range(plasmas.size() - 1, -1, -1):
		var c: Dictionary = plasmas[i]
		c.t -= delta
		if c.t > 0.0:
			continue
		plasmas.remove_at(i)
		camera_kick(Vector2.ZERO, 0.5)
		_freeze(60)
		for e in enemies.duplicate():
			if not e.dead and e.pos2.distance_to(c.at) < c.radius + e.radius:
				var way: Vector2 = (e.pos2 - c.at).normalized()
				fx.arc(Vector3(c.at.x, 0.6, c.at.y) + Vector3(way.x, 0, way.y) * 0.5, Vector3(e.pos2.x, 0.9, e.pos2.y), 0.14, 0.03, true)
				if e.type == "barrel":
					_kill(e, way)
					continue
				e.trip()
				arc_from(e, float(T.v.plasma_hurt) * 0.3)
				if not e.dead and e.damage(float(T.v.plasma_hurt), way, 9.0):
					_kill(e, way)

func enemy_shot(from: Vector2, dir: Vector2, skip: Array = []) -> void:
	var n := B.node(world, tracer_mesh, bolt_mat, Vector3(from.x, Player.GUN_Y, from.y))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.rotation.y = atan2(-dir.x, -dir.y)
	n.scale = Vector3(0.7, 0.7, 1.0)
	bolts.append({"skip": skip, "n": n, "p": from, "d": dir, "s": float(T.v.enemy_bullet), "dmg": 8.0, "full": 8.0, "gone": 0.0, "life": 2.0})
	fx.muzzle(n.position, Vector3(dir.x, 0, dir.y), false, Color(1.0, 0.25, 0.15))
	fx.light(n.position, Color(1.0, 0.3, 0.2), 2.5, 5.0, 0.08)
	sfx.play("enemy_shot", -6.0, 1.0, 0.1)

func _move_bolts(delta: float) -> void:
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		b.life -= delta
		var held: bool = coil.bend(b, delta)
		b.n.rotation.y = atan2(-b.d.x, -b.d.y)
		if b.has("free"):
			# It belongs to him now.
			bullet(b.p, b.d, 85.0 if b.snap else 50.0, 26.0 if b.snap else 9.0, 4.0, 0.8, false)
			bullets[-1].n.material_override = coil._bolt
			b.n.queue_free()
			bolts.remove_at(i)
			continue
		if held:
			b.n.position = Vector3(b.p.x, Player.GUN_Y, b.p.y)
			continue
		var was: Vector2 = b.p
		var over: Array = [] if player.crouched else level.near_cover(player.pos2)
		var hit := _fly(b, delta, b.skip + over, _player_between)
		b.n.position = Vector3(b.p.x, Player.GUN_Y, b.p.y)
		fx.wake(Vector3(was.x, Player.GUN_Y, was.y), b.n.position, 0.2)
		if hit.has("who"):
			hurt_player(b.dmg, b.d)
			if club.parried == Engine.get_process_frames():
				# Parried: straight back at whoever is there.
				var back: Vector2 = -b.d
				for e in enemies:
					if absf(back.angle_to(e.pos2 - b.p)) < 0.3:
						back = (e.pos2 - b.p).normalized()
						break
				bullet(b.p, back, 60.0, 40.0, 6.0, 0.6, false)
		if not hit.is_empty() or b.life <= 0.0:
			fx.spray(b.n.position, Vector3(-b.d.x, 0, -b.d.y), Color(1.0, 0.55, 0.2), 8, 11.0, 1.0, 0.3)
			fx.flash(b.n.position, Color(1.0, 0.5, 0.25), 0.6, 0.08)
			b.n.queue_free()
			bolts.remove_at(i)

# Lobbed at a player who stays ducked too long.
func throw_grenade(from: Vector2) -> void:
	grenade_wait = float(T.v.enemy_grenade)
	var target: Vector2 = player.pos2
	var n := Node3D.new()
	world.add_child(n)
	B.ball(n, 0.18, B.mat(Color(0.2, 0.2, 0.2), 0.7, 0.3, Color(1.0, 0.2, 0.05), 3.0))
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.45
	ring_mesh.outer_radius = 2.6
	var ring := B.node(world, ring_mesh, B.unshaded(Color(1.0, 0.2, 0.08, 0.8), true), Vector3(target.x, 0.06, target.y))
	ring.scale.y = 0.1
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grenades.append({"n": n, "ring": ring, "from": from, "to": target, "t": 0.0})
	hud.say("GRENADE", 1.0)
	sfx.play("spawn", -2.0, 2.2)

func _move_grenades(delta: float) -> void:
	for i in range(grenades.size() - 1, -1, -1):
		var g: Dictionary = grenades[i]
		g.t += delta / 1.4
		var k := minf(1.0, g.t)
		var p: Vector2 = g.from.lerp(g.to, minf(1.0, k * 1.4))
		g.n.position = Vector3(p.x, 0.2 + maxf(0.0, sin(minf(1.0, k * 1.4) * PI)) * 3.2, p.y)
		g.ring.scale = Vector3(1, 0.1, 1) * (1.0 + 0.04 * sin(g.t * 40.0))
		g.ring.scale.y = 0.1
		if coil.up() and k * 1.4 > 0.5 and g.n.position.y < 2.0:
			var to: Vector2 = p - player.pos2
			if to.length() < coil.reach() + 0.5 and coil.face.dot(to) > 0.0:
				# The field slings it back the way it came.
				var back: Vector2 = (g.from - player.pos2).limit_length(13.0) / 0.7
				nades.launch(g.n.position, Vector3(back.x, 4.5, back.y), false, 0.85)
				fx.spray(g.n.position, Vector3(to.x, 0.5, to.y).normalized(), coil.tint, 30, 9.0, 1.0, 0.4)
				fx.arc(g.n.position, coil.global_position, 0.12, 0.03)
				sfx.play("zap", 0.0, 1.0)
				g.n.queue_free()
				g.ring.queue_free()
				grenades.remove_at(i)
				continue
		if g.t >= 1.0:
			g.n.queue_free()
			g.ring.queue_free()
			grenades.remove_at(i)
			_blast(Vector3(g.to.x, 0.5, g.to.y), 2.6, 60.0, 28.0)

func hurt_player(amount: float, dir: Vector2) -> void:
	if player.invuln > 0.0 or mode != "play":
		if mode == "play" and player.dash_time > 0.0:
			club.dodged()
		return
	if club.guard(amount, dir):
		return
	if hook.shields(dir):
		var held: Node = hook.what.e
		sfx.play("clank", -3.0, 0.9)
		camera_kick(dir * 0.2, 0.2)
		player.invuln = 0.1
		if held.damage(amount, dir, 0.0):
			_kill(held, dir)
		return
	if not god:
		player.hp -= amount * float(T.v.enemy_damage)
	player.invuln = 0.6
	player.push += dir * 9.0
	fight.hurt()
	if amount >= 9.0:
		club.flinch(dir)
	hud.hurt = 1.0
	camera_kick(dir * 0.5, 0.5)
	_freeze(60)
	sfx.play("hurt")
	fx.spray(player.position + Vector3.UP, Vector3(dir.x, 0.5, dir.y), Color(0.4, 0.8, 1.0), 16, 8.0, 0.9, 0.3)
	if player.hp <= 0.0:
		player.hp = 0.0
		mode = "dead"
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		fx.explosion(player.position + Vector3.UP, 2.0)
		player.fall()
		pulled_back += 1
		cord.pull_in()

# The wreck reaches the base and a repaired robot goes back out.
func _home() -> void:
	var at := Vector3(home_at.x, 1.0, home_at.y)
	fx.light(at, Color(1.0, 0.6, 0.25), 6.0, 9.0, 0.5)
	fx.spray(at, Vector3.UP, Color(1.0, 0.7, 0.3), 30, 9.0, 1.2, 0.5)
	fx.smoke(at, 2.0, 1.4)
	sfx.play("clank", 0.0, 0.5)
	respawn()

# Over the edge. The cable catches you: it costs some hull, and the winch sets you back where you stood.
# With too little hull left, it brings you home instead.
const FALL_COST := 20.0
const DANGLE := 1.15
var dangle := 0.0
var _fell_at := Vector2.ZERO
var _firm := Vector2.INF
var _firm_in: Node

# The last ground that will still be there: not a bridge or a ferry, and not the very edge.
func _firm_ground() -> void:
	if _firm_in != level:
		_firm_in = level
		_firm = Vector2.INF
		dangle = 0.0
	var p: Vector2 = player.pos2
	if player.air or player.reeling or player.hop > 0.0 or player.position.y > 0.1 or dangle > 0.0:
		return
	for d in [Vector2.ZERO, Vector2(0.5, 0), Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0, -0.5)]:
		if level.gap_at(p + d):
			return
	for b: Rect2 in level.bridges:
		if b.has_point(p):
			return
	_firm = p

# Hanging there, then up and over. True while it goes on.
func dangling(delta: float) -> bool:
	if dangle <= 0.0:
		return false
	dangle -= delta
	var k := 1.0 - clampf(dangle / DANGLE, 0.0, 1.0)
	# Down on a stretching cable, a moment's hang, and a swing back to the edge.
	var back := smoothstep(0.42, 0.95, k)
	player.pos2 = cord.hold(_fell_at.lerp(_firm, back), Vector2.ZERO)
	player.position = Vector3(player.pos2.x, lerpf(-1.9 * sin(minf(1.0, k / 0.3) * PI * 0.5), 0.0, smoothstep(0.38, 0.72, k)) + 0.5 * sin(back * PI), player.pos2.y)
	player.vel = Vector2.ZERO
	player.push = Vector2.ZERO
	player.invuln = 0.7
	player.reeling = true # drawn tight while it holds his weight
	player.limp(delta)
	if dangle <= 0.0:
		player.reeling = false
		player.rise()
		sfx.play("clank", -6.0, 0.6)
		fx.smoke(player.position + Vector3.UP * 0.1, 0.8, 0.5)
		camera_kick(Vector2.ZERO, 0.15)
	return true

func fall_in() -> void:
	if mode != "play" or dangle > 0.0:
		return
	if cord_on and _firm_in == level and _firm != Vector2.INF and (god or player.hp > FALL_COST):
		dangle = DANGLE
		_fell_at = player.pos2
		if not god:
			player.hp -= FALL_COST
		player.fall()
		hud.hurt = 0.6
		hud.say("THE CABLE CAUGHT YOU", 1.0)
		sfx.play("hurt", -5.0, 0.8)
		sfx.play("dash", 0.0, 0.5)
		cord.strain = 1.0
		camera_kick(Vector2(0, 0.2), 0.35)
		return
	mode = "dead"
	player.hp = 0.0
	player.fall()
	hud.hurt = 0.6
	sfx.play("hurt", -2.0, 0.7)
	sfx.play("dash", 0.0, 0.5)
	pulled_back += 1
	cord.pull_in()

# ---------------- feel ----------------

func camera_kick(push: Vector2, shake: float) -> void:
	kick_vel += push * 16.0 * float(T.v.cam_kick)
	trauma = minf(1.0, trauma + shake * (1.0 if trauma < 0.5 else 0.4))

# Briefly slow time so a hit lands with weight. Spaced out so full auto never stutters.
func _freeze(ms: int) -> void:
	var now := Time.get_ticks_msec()
	var length := int(ms * float(T.v.hitstop))
	if length <= 0 or (ms < 40 and now - last_freeze < 140):
		return
	last_freeze = now
	freeze_until = maxi(freeze_until, now + mini(length, 220))

func _turn() -> float:
	return deg_to_rad(float(T.v.cam_turn))

func _cam_offset() -> Vector3:
	var tilt := deg_to_rad(float(T.v.cam_tilt))
	return Vector3(0, sin(tilt), cos(tilt)).rotated(Vector3.UP, _turn()) * 18.5 * float(T.v.cam_zoom)

var fight: Node
var _fight_view := 0.0
var _big_view := 0.0
var _lock_lead := Vector2.ZERO
var _close_work := 0.0
var _near_view := 0.0
func _camera(delta: float, real: float) -> void:
	kick_vel += (-kick * 220.0 - kick_vel * 22.0) * real
	kick += kick_vel * real
	trauma = maxf(0.0, trauma - real * 2.4)
	var lead: Vector2 = Vector2.ZERO
	if using_pad or touch.active or bot.is_valid():
		lead = player.aim * 2.5
	else:
		var size := get_viewport().get_visible_rect().size
		var m := (get_viewport().get_mouse_position() - size / 2) / (size.y / 2)
		lead = m.limit_length(1.0) * float(T.v.cam_lead)
		if hud.panel.visible:
			# Keep you in the middle of what the panel leaves free.
			lead = ((get_viewport().get_mouse_position() - size / 2 - Vector2(hud.PANEL_WIDTH / 2, 0)) / (size.y / 2)).limit_length(1.0) * float(T.v.cam_lead)
	if not (using_pad or touch.active or bot.is_valid()):
		lead = lead.rotated(-_turn())
	# While you pull back, look where the throw is going, not where the mouse went.
	# Pointing with the mouse already moves the camera, so leave that alone.
	var steered: bool = drag_throw or using_pad or touch.active or bot.is_valid()
	var throwing: bool = steered and (hook.state == "ready" and hook.power > 0.06 or hook.state == "out")
	if drag_throw and hook.state == "ready" and not throwing and not using_pad and not touch.active:
		lead = look - player.pos2
	if mode == "view":
		lead = Vector2.ZERO
	if lab_repeat:
		lead = (_lab_spot() - player.pos2) * 0.75
	# Clubbing is close work: the camera comes back to you and whoever you hit.
	_close_work = lerpf(_close_work, 1.0 if club.busy() and player.aim_blend < 0.3 else 0.0, minf(1.0, real * (6.0 if club.busy() else 1.2)))
	lead *= lerpf(1.0, 0.45, _close_work)
	# Aiming looks further down the barrel and closes in a little.
	lead *= 1.0 + player.aim_blend * float(T.v.aim_look)
	# However close the camera is, you stay well inside the picture.
	# Looking down the screen moves you up, under the words at the top, so lead less that way.
	var seen := lead.rotated(_turn())
	lead = Vector2(seen.x, seen.y * (0.85 if seen.y > 0.0 else 1.0) - (0.15 if mode == "play" else 0.0)).rotated(-_turn())
	lead = (lead * float(T.v.cam_zoom)).limit_length(3.4 * float(T.v.cam_zoom))
	# Locked on, you see both of you. A crowd backs the camera off, a finisher brings it in.
	if Fight.foe(fight.target) and mode == "play" and not throwing:
		_lock_lead = _lock_lead.lerp(((fight.target.pos2 - player.pos2) * 0.45).limit_length(3.6 * float(T.v.cam_zoom)), minf(1.0, real * 4.0))
		lead = _lock_lead
	else:
		_lock_lead = lead
	_fight_view = lerpf(_fight_view, (-6.5 if fight.finishing() else 0.0) + (3.5 if fight.around(9.0) > 2 and not fight.finishing() else 0.0) * float(T.v.crowd_view), minf(1.0, real * 4.0))
	# Trading blows brings it in a little, unless there are many of them.
	_near_view = lerpf(_near_view, 1.0 if club.busy() and fight.around(9.0) <= 2 and not fight.finishing() and fight.around(4.5) > 0 else 0.0, minf(1.0, real * (3.5 if club.busy() else 1.0)))
	# The Foreman is twice anyone's size: step back, and look a little his way, to get him all in.
	var big: Node = null
	for e in enemies:
		if e.type == "loader" and e.has_method("topple") and not e.dead and e.pos2.distance_to(player.pos2) < 16.0:
			big = e
	_big_view = lerpf(_big_view, 1.0 if big and mode == "play" else 0.0, minf(1.0, real * 1.6))
	if big and not throwing:
		# His head is well above his feet, so look past him up the screen.
		lead = lead.lerp((big.pos2 - player.pos2) * 0.45 + Vector2(0, -1.3).rotated(-_turn()), 0.7 * _big_view).limit_length(4.6)
	camera.fov = 38.0 - player.aim_blend * float(T.v.aim_zoom) + _fight_view - _near_view * float(T.v.club_view) * (1.0 - _big_view) + 8.0 * _big_view
	camera.h_offset = lerpf(camera.h_offset, -3.4 * float(T.v.cam_zoom) if hud.panel.visible else 0.0, minf(1.0, real * 8.0))
	if throwing:
		lead = ((hook.spot - player.pos2) * 0.45).limit_length(4.6 * float(T.v.cam_zoom))
	look = look.lerp(player.pos2 + lead, minf(1.0, delta * float(T.v.cam_follow)))
	var amount := trauma * trauma * float(T.v.shake)
	var jitter := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * amount * 0.55
	var eye := Vector3(look.x, 0, look.y) + _cam_offset()
	if level:
		level.room.seen_from(eye)
	camera.position = eye + Vector3(kick.x, 0, kick.y) + jitter
	camera.rotation = Vector3(-deg_to_rad(float(T.v.cam_tilt)), _turn(), randf_range(-1, 1) * amount * 0.02)

# ---------------- waves ----------------

func _spawn(type: String, at: Vector2) -> Node:
	var e: Node3D = load("res://scripts/boss.gd").new() if type == "boss" else Enemy.new()
	e.game = self
	world.add_child(e)
	e.setup(type, at)
	enemies.append(e)
	return e

func _next_wave() -> void:
	wave += 1
	queue.clear()
	# Every fourth wave is people, where this build has them.
	if wave % 4 == 0 and Enemy.Person.here():
		for i in 1 + wave / 4:
			queue.append_array(["raider", "trooper"])
		for i in wave / 4:
			queue.append("brute")
		queue.shuffle()
		hud.say("WAVE %d\nPEOPLE" % wave)
		return
	for i in mini(wave, 7):
		queue.append("gunner")
	for i in wave + 1:
		queue.append("scrapper")
	for i in wave - 1:
		queue.append("drone")
	for i in (wave - 1) / 2:
		queue.append("loader")
	queue.shuffle()
	hud.say("WAVE %d" % wave)

func _spawn_point() -> Vector2:
	var at := Vector2.ZERO
	for i in 30:
		at = player.pos2 + Vector2.from_angle(randf() * TAU) * randf_range(9.0, 15.0)
		at = at.clamp(-level.HALF + Vector2(2, 2), level.HALF - Vector2(2, 2))
		if at.distance_to(player.pos2) > 7.0 and level.resolve(at, 1.0).distance_to(at) < 0.1:
			break
	return at

func _waves(delta: float) -> void:
	var living := enemies.filter(func(e: Node) -> bool: return e.type != "barrel" and not e.practice()).size()
	if queue.is_empty() and living == 0:
		wave_wait -= delta
		if wave_wait <= 0.0:
			_next_wave()
			wave_wait = 2.5
			if player.hp > 0.0:
				player.hp = minf(100.0, player.hp + 30.0)
		return
	spawn_wait -= delta
	if not queue.is_empty() and spawn_wait <= 0.0 and living < mini(6 + wave, 14):
		spawn_wait = 0.4
		var at: Vector2 = lab.pit_spot() if is_instance_valid(lab) else _spawn_point()
		_spawn(queue.pop_back(), at)
		_spawn_flare(at)

func _spawn_flare(at: Vector2) -> void:
	var p := Vector3(at.x, 0.8, at.y)
	fx.flash(p, Color(0.8, 0.1, 0.3), 3.0, 0.5)
	fx.light(p, Color(1.0, 0.15, 0.35), 2.5, 6.0, 0.6)
	fx.spray(p, Vector3.UP, Color(0.9, 0.1, 0.3), 14, 7.0, 0.8, 0.4)
	sfx.play("spawn", -14.0, 1.0, 0.2, 200)

func _separate() -> void:
	for i in enemies.size():
		var a: Node = enemies[i]
		for j in range(i + 1, enemies.size()):
			var b: Node = enemies[j]
			var d: Vector2 = b.pos2 - a.pos2
			var min_d: float = a.radius + b.radius
			var len_ := d.length()
			if len_ < min_d and len_ > 0.001:
				var fix := d / len_ * (min_d - len_)
				var share: float = a.mass / (a.mass + b.mass)
				a.pos2 -= fix * (1.0 - share)
				b.pos2 += fix * share

# What goes when the picture runs slow, cheapest to lose first. The smoke steps itself down before this.
# One step at a time, each given a few seconds to help.
const EASE := ["ssr", "scale", "msaa", "scale", "ssao", "scale", "shadows"]
var eased := 0

func _keep_smooth(real: float) -> void:
	slow_time = slow_time + real if Engine.get_frames_per_second() < 52.0 else maxf(0.0, slow_time - real * 2.0)
	if slow_time < 4.0:
		return
	slow_time = 0.0
	if graphics == 2:
		get_viewport().scaling_3d_scale = maxf(0.35, get_viewport().scaling_3d_scale - 0.13)
	elif eased < EASE.size():
		eased += 1
		_ease()
		_save_graphics()

# What the graphics level asks for, less the steps taken to keep up. Only what has changed is touched.
var _wanted := {}
func _ease(want := {}) -> void:
	if not want.is_empty():
		_wanted = want
	var w := _wanted.duplicate()
	if graphics != 2:
		for what in EASE.slice(0, eased):
			match what:
				"ssr":
					w.ssr = false
				"ssao":
					w.ssao = false
				"msaa":
					w.msaa = int(Viewport.MSAA_DISABLED)
					w.soft = int(Viewport.SCREEN_SPACE_AA_FXAA)
				"scale":
					w.scale -= 0.13
				"shadows":
					# The lamp on his head keeps its shadows, the room's lights lose theirs.
					for l in world.find_children("*", "Light3D", true, false):
						if l != player.torch:
							l.shadow_enabled = false
	var view := get_viewport()
	if env.ssr_enabled != w.ssr:
		env.ssr_enabled = w.ssr
	if env.ssao_enabled != w.ssao:
		env.ssao_enabled = w.ssao
	if view.msaa_3d != w.msaa:
		view.msaa_3d = w.msaa
	if view.screen_space_aa != w.soft:
		view.screen_space_aa = w.soft
	if graphics != 2 and w.scale < 1.0 and RenderingServer.get_current_rendering_method() == "forward_plus" and view.scaling_3d_mode != Viewport.SCALING_3D_MODE_FSR:
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	if not is_equal_approx(view.scaling_3d_scale, w.scale):
		view.scaling_3d_scale = w.scale

# A line every twenty seconds on how fast it ran, in builds/speed.log beside the project (never in git),
# so the speed on a real graphics card can be read later. Only when run from the project folder.
var _speed_for := 0.0
var _speed_frames := 0
var _speed_worst := 0.0

func _log_speed(real: float) -> void:
	_speed_for += real
	_speed_frames += 1
	_speed_worst = maxf(_speed_worst, real)
	if _speed_for < 20.0:
		return
	var path := ProjectSettings.globalize_path("res://builds")
	if OS.has_feature("editor") and not OS.has_feature("web"):
		DirAccess.make_dir_recursive_absolute(path)
		var file := path + "/speed.log"
		var f := FileAccess.open(file, FileAccess.READ_WRITE if FileAccess.file_exists(file) else FileAccess.WRITE)
		if f and f.get_length() < 200000:
			f.seek_end()
			f.store_line("%s  %s  %s  %.0f fps  longest frame %.0f ms  graphics %d  steps down %d  scale %.2f  enemies %d" % [
				Time.get_datetime_string_from_system(), RenderingServer.get_video_adapter_name(), room_name,
				_speed_frames / _speed_for, _speed_worst * 1000.0, graphics, eased, get_viewport().scaling_3d_scale, enemies.size()])
	_speed_for = 0.0
	_speed_frames = 0
	_speed_worst = 0.0

func _save_graphics() -> void:
	var saved := ConfigFile.new()
	saved.set_value("graphics", "level", graphics)
	saved.set_value("graphics", "eased", eased)
	saved.save("user://graphics.cfg")

func _process(delta: float) -> void:
	var real := minf(0.05, delta / maxf(Engine.time_scale, 0.001))
	var frozen := Time.get_ticks_msec() < freeze_until
	Engine.time_scale = 0.05 if frozen and mode == "play" else (SLOW_SPEED if slow else (0.35 if fight.slow > 0.0 and mode == "play" else 1.0))
	var running := mode == "play" or mode == "dead"
	world.process_mode = Node.PROCESS_MODE_INHERIT if not mode in ["paused", "view", "result"] else Node.PROCESS_MODE_DISABLED
	if is_instance_valid(air):
		air.process_mode = world.process_mode
	if running:
		if mode == "play":
			var input: Dictionary = bot.call() if bot.is_valid() else _read_input()
			fight.step(delta)
			fight.steer(input)
			if not dangling(delta):
				player.control(delta, input)
				_firm_ground()
			nades.control(input.get("nade", false), player.aim, input.get("far", 7.0), delta)
			if waves_on:
				_waves(delta)
		elif cord.haul(delta, hurry):
			_home()
		else:
			player.pos2 = cord.end if cord_on else player.pos2
			# It hangs in the gap until the winch lifts it out.
			var deep := -2.6 if level.gap_at(player.pos2) else 0.0
			player.position.y = lerpf(player.position.y, deep, minf(1.0, delta * 6.0))
			player.limp(delta)
		if mode == "play":
			if cord_on:
				cord.sweep()
			var here := world
			puzzle.step(delta)
			if world != here:
				return
			tips.step(delta)
			room_clock += delta
		cord.draw(delta, player.plug())
		hook.draw()
		club.draw()
		pressed.clear()
		for e in enemies.duplicate():
			if not e.dead:
				e.think(delta, self)
		_separate()
		scraps = scraps.filter(func(s: Variant) -> bool: return is_instance_valid(s) and not s.is_queued_for_deletion())
		_move_bullets(delta)
		coil.step(delta)
		stir.step(delta)
		_move_bolts(delta)
		_move_grenades(delta)
		nades.step(delta)
		repairs.step(delta)
		_move_plasmas(delta)
		_lab(delta)
		grenade_wait -= delta
		Machine.tick(delta)
	_camera(delta, real)
	if not bot.is_valid() and mode == "play" and get_window().has_focus():
		_keep_smooth(real)
		_log_speed(delta / maxf(Engine.time_scale, 0.001))
