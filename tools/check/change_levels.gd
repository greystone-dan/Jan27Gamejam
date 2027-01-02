extends SceneTree
# Plays nothing, but changes level ten times the way a player does, with a blast in the air each time, and says
# how fast each ran. For a real graphics card: it is the only place where too much work at once shows.
# Settings and best times are put back at the end.
const KEEP := ["user://records.json", "user://graphics.cfg", "user://sandbox.json", "user://tape.cfg"]
var game; var clock := 0.0; var made := 0; var phase := 0; var frames := 0; var worst := 0.0; var saved := {}; var since := 0.0
func _initialize() -> void:
	for p: String in KEEP:
		saved[p] = FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else null
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	AudioServer.set_bus_mute(0, true)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
func say(t: String) -> void:
	print("[%.1f s] %s" % [Time.get_ticks_msec() / 1000.0, t])
func back() -> void:
	for p: String in KEEP:
		if saved[p] != null:
			FileAccess.open(p, FileAccess.WRITE).store_buffer(saved[p])
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
func _process(delta: float) -> bool:
	clock += delta; since += delta; frames += 1
	worst = maxf(worst, delta)
	game.player.invuln = 5.0
	match phase:
		0:
			if clock > 2.0:
				say("card %s, graphics %d, steps down %d" % [RenderingServer.get_video_adapter_name(), game.graphics, game.eased])
				# STEPS=7 starts with the graphics stepped down that far, as on a card that has to work to keep up.
				if OS.get_environment("STEPS") != "":
					game.eased = int(OS.get_environment("STEPS")); game.apply_graphics()
				game.start_at("wake"); phase = 1; clock = 0.0
		1:
			if clock > 4.0:
				game._blast(Vector3(game.player.pos2.x + 2.5, 0.4, game.player.pos2.y + 1.0), 2.0, 10.0, 0.0)
				if made % 2: game.plasma_blast(Vector3(game.player.pos2.x - 2.5, 0.4, game.player.pos2.y), 2.0)
				phase = 2; clock = 0.0
		2:
			if clock > 0.4:
				say("%s: %.0f fps, longest frame %.0f ms, steps down %d, scale %.2f, video memory %d MB" % [game.room_name, frames / since, worst * 1000.0, game.eased, root.scaling_3d_scale, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6])
				since = 0.0; frames = 0; worst = 0.0
				# As a finished level, as a restart, and from the menu.
				if game.room_name == "arena": game.start_at("wake")
				elif made % 4 == 3: game.restart_level(); game.clear_room()
				else: game.clear_room()
				made += 1
				say("now in %s (%s)" % [game.room_name, game.mode]); phase = 3; clock = 0.0
		3:
			if clock > 2.0:
				if game.mode == "result": game.end_result()
				phase = 1; clock = 0.0
				if made >= 11:
					back(); say("FINISHED, %d changes" % made); return true
	return false
