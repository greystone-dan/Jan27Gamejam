# The demo, opened straight into a plain room, with no guns: the rope does everything.
extends "res://scripts/main.gd"

const Rig := preload("res://scripts/rig/rig.gd")
const RigHook := preload("res://scripts/rig/rig_hook.gd")
const RoomData := preload("res://scripts/rig/room_data.gd")

var rig: Node3D
var fake_reel := false      # for the tests
var _help: Label
var _state: Label

func _new_hook() -> Node3D:
	return RigHook.new()

func _ready() -> void:
	super._ready()
	_screen()
	# Plain shapes: how it feels is what is being tried.
	graphics = 2
	simple = true
	room_name = ""
	start_at("rig")
	panel_open = false
	hud.panel.visible = false
	T.v.cam_zoom = 0.72
	god = true
	# They stand and wait while you try things; H wakes them.
	still = true
	hud.say("ROPE ROOM\nE THROW     RIGHT CLICK CARABINER     H WAKES THE ROBOTS", 6.0)

func _start() -> void:
	super._start()
	rig = Rig.new()
	rig.game = self
	world.add_child(rig)
	if room_name == "rig":
		for t in RoomData.THINGS:
			var kind: String = t[0]
			var up: float = props.KINDS[kind].size.y * 0.5
			props.add(kind, Vector3(t[1].x, up + 0.01, t[1].y))
		put_foes()

# Brighter than the demo's plain look: this room is for seeing what the rope does.
func apply_graphics() -> void:
	super.apply_graphics()
	fill_light.light_energy = 2.8

# The menu's way out starts the room afresh; there is no title screen in here.
func to_title() -> void:
	set_paused(false)
	restart_level()

func put_foes() -> void:
	for foe in RoomData.FOES:
		_spawn(foe[0], foe[1])

# The demo keeps its own saved graphics choice; this room leaves it alone.
func _save_graphics() -> void:
	pass

func _keep_smooth(_real: float) -> void:
	pass

func _input(event: InputEvent) -> void:
	if mode == "play" and is_instance_valid(rig):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				rig.carabiner()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and not Fight.foe(fight.target):
			rig.select(posmod(rig.clip + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 4))
			return
		if event is InputEventKey:
			var key: int = event.physical_keycode
			if key >= KEY_1 and key <= KEY_9 or key in [KEY_ENTER, KEY_R, KEY_V, KEY_N]:
				if event.pressed and not event.echo:
					if key <= KEY_4 and key >= KEY_1:
						rig.select(key - KEY_1)
					elif key >= KEY_5 and key <= KEY_9:
						spawn_at_cursor(["scrapper", "loader", "gunner", "drone", "dummy"][key - KEY_5])
					elif key == KEY_ENTER:
						restart_level()
				return
	super._input(event)

# Right button and the gun keys do nothing to the robot.
func _read_input() -> Dictionary:
	var d := super._read_input()
	d.fire = false
	d.peek = false
	d.nade = false
	d.reload = false
	d.swap = false
	if is_instance_valid(rig) and not rig.ties.is_empty():
		d.reel = false
	return d

func _process(delta: float) -> void:
	super._process(delta)
	if mode == "play" and is_instance_valid(rig) and is_instance_valid(player):
		rig.step(delta)
		_update_screen()
	_help.visible = mode == "play"
	_state.visible = mode == "play"

func _screen() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_help = _label(layer, 24, -104, -16)
	_help.text = "E  throw (hold, point, let go)     hold E  wind in     tap E  let go     LEFT CLICK  melee\nRIGHT CLICK  clip to hip / unclip     hold Q  reel in what is clipped (two clipped: slam them together)\n1-4 clip-ons     5-9 add a robot     ENTER reset     H robots wake / freeze     K cannot die     SPACE jump     SHIFT dash     F block"
	_help.anchor_top = 1.0
	_help.anchor_bottom = 1.0
	_state = _label(layer, 30, 128, 220)

func _label(layer: CanvasLayer, size: int, top: float, bottom: float) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.anchor_right = 1.0
	l.offset_top = top
	l.offset_bottom = bottom
	layer.add_child(l)
	return l

func _update_screen() -> void:
	var tools := PackedStringArray()
	for i in Rig.CLIPS.size():
		tools.append(("[ %d %s ]" if i == rig.clip else "%d %s") % [i + 1, Rig.CLIPS[i][0]])
	var hips := PackedStringArray()
	for i in 2:
		var what := "empty"
		if i < rig.ties.size():
			var h: Dictionary = rig.ties[i].hold
			what = str(h.e.type) if h.kind == "foe" and is_instance_valid(h.e) else str(h.body.kind) if h.kind == "loose" and is_instance_valid(h.body) else "post"
		hips.append("%s carabiner: %s" % ["Left" if i == 0 else "Right", what])
	_state.text = "     ".join(tools) + "\n" + "          ".join(hips) + ("\nROBOTS WAITING: H wakes them" if still else "")
