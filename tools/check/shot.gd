# Plays the main scene with scripted input and saves screenshots. Run through tools/shot.sh.
extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await process_frame
	# Drawing is slow without a graphics card, so only draw just before a screenshot.
	# This needs --fixed-fps (set in shot.sh). Remove it if the game gets GPU particles.
	RenderingServer.render_loop_enabled = false
	for step in _split(args[1]):
		var what: String = step.get_slice(":", 0)
		var value: String = step.substr(what.length() + 1)
		if what == "shot":
			await _save(value)
		elif what == "wait":
			await _frames(value.to_int())
		elif what.begins_with("mouse@"):
			var xy := what.trim_prefix("mouse@").split(",")
			var at := Vector2(xy[0].to_float(), xy[1].to_float())
			_mouse(at, true)
			await _frames(value.to_int())
			_mouse(at, false)
		else:
			for key in what.split("+"):
				_key(key, true)
			await _frames(value.to_int())
			for key in what.split("+"):
				_key(key, false)
	await _save(args[0])
	quit()

# Splits on commas, keeping the comma inside mouse@x,y together.
func _split(text: String) -> Array:
	var steps := []
	var held := ""
	for part in text.split(",", false):
		if part.begins_with("mouse@"):
			held = part
		elif held != "":
			steps.append(held + "," + part)
			held = ""
		else:
			steps.append(part)
	return steps

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _key(name: String, down: bool) -> void:
	var code := OS.find_keycode_from_string(name)
	if code == KEY_NONE:
		printerr("ERROR: unknown key " + name)
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func _mouse(at: Vector2, down: bool) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	Input.parse_input_event(move)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = at
	click.global_position = at
	click.pressed = down
	Input.parse_input_event(click)

func _save(path: String) -> void:
	RenderingServer.render_loop_enabled = true
	await _frames(5)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
