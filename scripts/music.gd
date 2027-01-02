extends Node
# Bad Signal, our own track, cut into two loops on the same beat. The quiet one runs all the time; the
# heavy one comes up over it in a fight and sinks again after.
const T := preload("res://scripts/tune.gd")

var game: Node
var calm: AudioStreamPlayer
var fight: AudioStreamPlayer
var heat := 0.0
var _hush := 1.0
var _rest := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	calm = _part("res://assets/music/bad_signal_calm.ogg")
	fight = _part("res://assets/music/bad_signal_fight.ogg")

func _part(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.stream.loop = true
	p.volume_db = -80.0
	# In the browser too, so the two can fade and stay on the beat.
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(p)
	# With no screen it is a test run, and the engine grumbles if it quits in mid song.
	if DisplayServer.get_name() != "headless":
		p.play()
	return p

func _process(delta: float) -> void:
	var real := minf(0.1, delta / maxf(0.01, Engine.time_scale))
	_rest -= real
	if game.mode == "play" and _fighting():
		_rest = 3.0
	heat = move_toward(heat, 1.0 if _rest > 0.0 else 0.0, real * (0.9 if _rest > 0.0 else 0.25))
	_hush = move_toward(_hush, 1.0 if game.mode in ["play", "title"] else 0.35, real * 1.5)
	var loud := float(T.v.music) * float(T.v.volume) * _hush
	calm.volume_db = linear_to_db(maxf(0.0001, loud * (1.0 - 0.9 * heat)))
	fight.volume_db = linear_to_db(maxf(0.0001, loud * heat))

func _fighting() -> bool:
	for e in game.enemies:
		if e.type != "barrel" and not e.practice() and not e.dead and e.pos2.distance_to(game.player.pos2) < 15.0:
			return true
	return false

func _exit_tree() -> void:
	for p in [calm, fight]:
		p.stop()
		p.stream = null
