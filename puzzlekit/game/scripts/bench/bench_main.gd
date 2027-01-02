extends "res://scripts/main.gd"
# The puzzle sandbox: the demo with a room you build yourself. B swaps between building and playing.
const Bench := preload("res://scripts/bench/bench.gd")
const P := preload("res://scripts/bench/pieces.gd")
const Ui := preload("res://scripts/bench/build_ui.gd")
const SAVE := "user://puzzle_layout.json"
const SLOT := "user://puzzle_slot%d.json"

var layout := {}
var ui: CanvasLayer
var tool := "door"
var colour := 1
var turn := 0
var ghost: MeshInstance3D
var _first := true

func _new_puzzle() -> Node3D:
	return Bench.new()

func _ready() -> void:
	layout = _read(SAVE)
	if layout.is_empty():
		layout = P.examples()[0].duplicate(true)
	room_name = "bench"
	Puzzle.bench_data = P.to_room(layout)
	super._ready()
	# The barest graphics cannot draw a pit part way across the room.
	if graphics == 2:
		graphics = 1
		simple = true
		_restart()
	ui = Ui.new()
	ui.game = self
	add_child(ui)
	_play()

func _start() -> void:
	Puzzle.bench_data = P.to_room(layout)
	spool = 0.0
	if _first:
		# No tape look to begin with: you need to read the pieces. P still turns it on.
		_first = false
		vhs.look = 0
		vhs._show()
	super._start()
	hud.title.visible = false
	panel_open = false
	hud.panel.visible = false
	ghost = B.box(world, Vector3(1, 0.08, 1), B.unshaded(Color(0.3, 1.0, 0.5, 0.45)), Vector3.ZERO)
	ghost.visible = false

# A workshop, not a mood: light enough to see every piece and colour.
func apply_look() -> void:
	super.apply_look()
	env.ambient_light_color = Color(0.5, 0.58, 0.66)
	env.ambient_light_energy = 1.3
	env.fog_density = 0.002
	env.volumetric_fog_density = 0.002
	fill_light.light_energy = 0.9
	fill_light.light_color = Color(0.9, 0.93, 1.0)
	for f in level.fogs:
		f.visible = false

func _restart() -> void:
	var was := mode
	_start()
	mode = was

func _play() -> void:
	_restart()
	ui.show_build(false)
	hud.visible = true
	mode = "play"
	_cursor()
	hud.say("B TO BUILD   ENTER TO START AGAIN", 2.5)

func _build() -> void:
	_restart()
	puzzle.big_names()
	mode = "build"
	ui.show_build(true)
	hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func swap_mode() -> void:
	if mode == "build":
		_play()
	else:
		_build()

# Bare graphics are left out, see above.
func toggle(what: String) -> void:
	if what == "simple":
		graphics = 1 - mini(graphics, 1)
		simple = graphics > 0
		apply_graphics()
		hud.say(["FULL GRAPHICS", "SIMPLE GRAPHICS"][graphics], 1.2)
	else:
		super.toggle(what)

func next_room() -> void:
	pass

# ---------------- saving ----------------

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	return parse(FileAccess.get_file_as_string(path))

# A layout from text, keeping only what makes sense, or nothing.
func parse(text: String) -> Dictionary:
	var got: Variant = JSON.parse_string(text)
	if not got is Dictionary or not got.get("items") is Array:
		return {}
	var items: Array = []
	for d: Variant in got.items:
		if d is Dictionary and P.KINDS.has(str(d.get("t"))) and d.has("x") and d.has("y"):
			var at := P.snap(str(d.t), Vector2(float(d.x), float(d.y)))
			items.append({"t": str(d.t), "x": at.x, "y": at.y, "c": clampi(int(d.get("c", 1)), 1, P.COLOURS.size()), "r": posmod(int(d.get("r", 0)), 4)})
	return {"name": str(got.get("name", "My puzzle")), "goal": str(got.get("goal", "")), "cable": clampf(float(got.get("cable", 40.0)), 8.0, 80.0), "items": items}

func _write(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(layout))

func load_layout(of: Dictionary) -> void:
	if of.is_empty():
		ui.tell("Nothing there yet")
		return
	layout = of.duplicate(true)
	_changed()

func save_slot(i: int) -> void:
	_write(SLOT % i)
	ui.tell("Saved to slot %d" % i)

func load_slot(i: int) -> void:
	load_layout(_read(SLOT % i))

func _changed() -> void:
	_write(SAVE)
	_restart()
	hud.visible = mode != "build"
	if mode == "build":
		puzzle.big_names()
	ui.refresh()

func cable_by(metres: float) -> void:
	layout.cable = clampf(float(layout.cable) + metres, 8.0, 80.0)
	_changed()

# ---------------- building ----------------

func mouse_ground() -> Variant:
	return _ground_at_cursor()

func _fits(d: Dictionary) -> bool:
	var r := P.rect(d)
	if r.intersects(P.BASE_KEEP):
		return false
	# Bridges and ferries belong over pits, and pits lie under whatever is on them.
	if d.t in ["pit", "bridge", "ferry"]:
		return not layout.items.any(func(o: Dictionary) -> bool: return o.t == d.t and P.rect(o).intersects(r.grow(-0.05)))
	return not layout.items.any(func(o: Dictionary) -> bool: return not o.t in ["pit", "bridge", "ferry"] and P.rect(o).intersects(r.grow(-0.05)))

func candidate() -> Dictionary:
	var at: Variant = mouse_ground()
	if at == null or tool == "erase":
		return {}
	var s := P.snap(tool, at)
	return {"t": tool, "x": s.x, "y": s.y, "c": colour, "r": turn if tool in P.TURNS else 0}

func place(d: Dictionary) -> bool:
	if d.is_empty() or not _fits(d):
		return false
	layout.items.append(d)
	sfx.play("clank", -8.0, 1.2)
	_changed()
	return true

# The piece under this spot: the smallest one, so things on a pit or bridge come off first.
func erase(at: Vector2) -> bool:
	var best := -1
	for i in layout.items.size():
		var r := P.rect(layout.items[i])
		if r.grow(0.2).has_point(at) and (best < 0 or r.get_area() <= P.rect(layout.items[best]).get_area()):
			best = i
	if best < 0:
		return false
	layout.items.remove_at(best)
	sfx.play("click", -4.0, 0.7)
	_changed()
	return true

func _input(event: InputEvent) -> void:
	var key: int = event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else 0
	if ui.typing():
		return
	if key == KEY_B:
		swap_mode()
		return
	if mode != "build":
		if key == KEY_ENTER:
			_play()
		else:
			super._input(event)
		return
	if key == KEY_R:
		turn = (turn + 1) % 4
		ui.refresh()
	elif key >= KEY_0 and key <= KEY_9:
		colour = 10 if key == KEY_0 else key - KEY_0
		ui.refresh()
	elif key == KEY_X:
		tool = "erase"
		ui.refresh()
	if event is InputEventMouseButton and event.pressed and not ui.over(event.position):
		var at: Variant = mouse_ground()
		if at == null:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			erase(at)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if tool == "erase":
				erase(at)
			elif not place(candidate()):
				ui.tell("Something is in the way")

func _camera(delta: float, real: float) -> void:
	if mode != "build":
		super._camera(delta, real)
		return
	# Nearly straight down, the whole room to the right of the palette.
	var view := get_viewport().get_visible_rect().size
	var wide := view.x / view.y
	var high := maxf(36.0, 47.0 / ((view.x - Ui.WIDTH) / view.y))
	var dist := high / (2.0 * tan(deg_to_rad(camera.fov) / 2.0))
	var shift := Ui.WIDTH / view.x * high * wide / 2.0
	var tilt := deg_to_rad(80.0)
	camera.h_offset = 0.0
	camera.position = Vector3(-shift, sin(tilt) * dist, cos(tilt) * dist)
	camera.rotation = Vector3(-tilt, 0, 0)
	level.room.seen_from(camera.position)

func _process(delta: float) -> void:
	super._process(delta)
	if not is_instance_valid(ghost):
		return
	ghost.visible = false
	if mode != "build" or ui.over(get_viewport().get_mouse_position()):
		return
	var at: Variant = mouse_ground()
	if at == null:
		return
	var d := candidate()
	var r := P.rect(d) if not d.is_empty() else Rect2(at - Vector2(0.5, 0.5), Vector2.ONE)
	ghost.visible = true
	ghost.position = Vector3(r.get_center().x, 0.15, r.get_center().y)
	ghost.scale = Vector3(r.size.x, 1, r.size.y)
	var ok: bool = not d.is_empty() and _fits(d)
	(ghost.material_override as StandardMaterial3D).albedo_color = Color(0.3, 1.0, 0.5, 0.45) if ok else Color(1.0, 0.25, 0.2, 0.45)
