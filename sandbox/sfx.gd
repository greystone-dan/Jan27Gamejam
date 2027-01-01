extends Node
# Sounds made in code, so there are no files or licences to track.
var _sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_sounds.whoosh = _make(0.22, func(t, k): return rng.randf_range(-1, 1) * sin(k * PI) * 0.35)
	_sounds.throw = _make(0.35, func(t, k): return (rng.randf_range(-1, 1) * 0.4 + sin(TAU * (260.0 * t - 220.0 * t * t)) * 0.3) * sin(k * PI))
	_sounds.clank = _make(0.25, func(t, k): return (sin(TAU * 620 * t) + sin(TAU * 990 * t) * 0.6 + rng.randf_range(-1, 1) * maxf(0, 1 - k * 12)) * exp(-k * 7) * 0.4)
	_sounds.thud = _make(0.18, func(t, k): return (sin(TAU * 95 * t) + rng.randf_range(-1, 1) * 0.3) * exp(-k * 6) * 0.6)
	_sounds.twang = _make(0.4, func(t, k): return sin(TAU * 170 * t + sin(TAU * 31 * t) * 2.0) * exp(-k * 5) * 0.45)
	for i in 6:
		var a := AudioStreamPlayer.new()
		add_child(a)
		_players.append(a)

func _make(time: float, wave: Callable) -> AudioStreamWAV:
	var rate := 22050
	var n := int(time * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(wave.call(float(i) / rate, float(i) / n), -1.0, 1.0) * 30000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	return s

func play(which: String, volume := -8.0, pitch := 1.0) -> void:
	var a := _players[_next]
	_next = (_next + 1) % _players.size()
	a.stream = _sounds[which]
	a.volume_db = volume
	a.pitch_scale = pitch * randf_range(0.95, 1.05)
	a.play()
