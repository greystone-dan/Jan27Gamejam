extends Node
# All sounds are made from noise and sine waves at startup, so there are no audio files.
const T := preload("res://scripts/tune.gd")
const RATE := 22050

var sounds := {}
var players: Array[AudioStreamPlayer] = []
var next := 0
var last_played := {}
# A blast close by leaves his ears ringing: everything but the music goes dull for a moment, under a thin whine.
var dull := 0.0
var _wait := 0.0
var _bus := -1
var _low: AudioEffectLowPassFilter
var _whine: AudioStreamPlayer

func _ready() -> void:
	seed(7)
	# length, noise, noise decay, low-pass, tone start Hz, tone end Hz, tone level, tone decay
	sounds["shot"] = _make(0.22, 0.9, 26.0, 0.55, 190.0, 45.0, 0.9, 18.0, 2.2)
	sounds["scatter"] = _make(0.5, 1.0, 11.0, 0.32, 120.0, 30.0, 1.0, 8.0, 2.8)
	sounds["hit"] = _make(0.07, 0.6, 70.0, 0.8, 900.0, 300.0, 0.35, 60.0, 1.2)
	sounds["clank"] = _make(0.16, 0.25, 40.0, 0.9, 1350.0, 1150.0, 0.5, 30.0, 1.0)
	sounds["servo"] = _make(0.42, 0.12, 6.0, 0.5, 170.0, 430.0, 0.3, 4.5, 2.4)
	sounds["wrench"] = _make(0.4, 0.9, 13.0, 0.5, 620.0, 190.0, 0.55, 12.0, 2.6)
	sounds["boom"] = _make(0.9, 1.0, 5.5, 0.12, 90.0, 24.0, 1.2, 4.5, 2.6)
	sounds["click"] = _make(0.05, 0.7, 120.0, 0.9, 2200.0, 1800.0, 0.3, 90.0, 1.0)
	sounds["reload"] = _make(0.14, 0.5, 35.0, 0.5, 420.0, 700.0, 0.4, 25.0, 1.0)
	sounds["dash"] = _make(0.25, 0.8, 12.0, 0.2, 320.0, 90.0, 0.25, 10.0, 1.0)
	sounds["bolt"] = _make(0.22, 0.15, 20.0, 0.6, 620.0, 180.0, 0.6, 13.0, 1.4)
	sounds["hurt"] = _make(0.35, 0.7, 11.0, 0.35, 240.0, 70.0, 0.9, 8.0, 2.4)
	sounds["spawn"] = _make(0.6, 0.25, 3.0, 0.1, 60.0, 240.0, 0.45, 2.5, 1.0)
	sounds["stone"] = _make(0.13, 1.0, 38.0, 0.3, 260.0, 120.0, 0.35, 45.0, 1.8)
	sounds["crumble"] = _make(0.7, 1.0, 6.5, 0.14, 110.0, 40.0, 0.6, 9.0, 2.6)
	sounds["wood"] = _make(0.12, 0.6, 50.0, 0.4, 420.0, 210.0, 0.8, 42.0, 1.6)
	sounds["splinter"] = _make(0.32, 1.0, 15.0, 0.45, 360.0, 110.0, 0.7, 20.0, 2.0)
	sounds["glass_tick"] = _make(0.12, 0.4, 60.0, 0.95, 3900.0, 3300.0, 0.5, 40.0, 1.0)
	sounds["glass"] = _shatter()
	sounds["zap"] = _make(0.38, 0.85, 9.0, 0.85, 1900.0, 110.0, 0.5, 9.0, 1.9)
	sounds["thump"] = _make(0.24, 0.5, 24.0, 0.18, 210.0, 52.0, 1.0, 15.0, 2.0)
	sounds["ping"] = _make(0.4, 0.12, 60.0, 0.9, 2900.0, 1250.0, 0.4, 9.0, 1.0)
	# Gunshots are layered: a sharp crack, a body, a low thump and a tail off the walls.
	for i in 3:
		sounds["shot%d" % i] = _gun(0.5, 1.0, 0.85, 150.0 - i * 9.0, 0.8, 0.3)
	sounds["scatter"] = _gun(0.9, 1.0, 1.3, 95.0, 1.3, 0.5)
	sounds["enemy_shot"] = _gun(0.4, 0.7, 0.6, 120.0, 0.6, 0.25)
	# A real blast, made by tools/effects/blast_sound.py: crack, thump, the walls answering, stones coming down.
	for i in 3:
		sounds["blast%d" % i] = load("res://assets/audio/blast%d.ogg" % i)
	# The cord snapping tight.
	sounds["cord"] = _make(0.5, 0.35, 16.0, 0.35, 160.0, 62.0, 1.0, 7.0, 2.2)
	# Loose things: a hollow drum, a steel flask, metal dragged over concrete, and concrete over concrete.
	sounds["drum"] = _make(0.5, 0.4, 32.0, 0.3, 196.0, 168.0, 0.75, 9.0, 1.7)
	sounds["flask"] = _make(0.5, 0.1, 60.0, 0.9, 905.0, 880.0, 0.45, 9.0, 1.3)
	sounds["scrape"] = _make(0.2, 0.7, 9.0, 0.9, 2150.0, 1800.0, 0.1, 9.0, 1.2)
	sounds["grind"] = _make(0.22, 1.0, 11.0, 0.24, 120.0, 90.0, 0.2, 12.0, 2.0)
	randomize()
	# Browsers play sounds without effects, so there it is left out.
	if not OS.has_feature("web"):
		_bus = AudioServer.get_bus_index("World")
		if _bus < 0:
			_bus = AudioServer.bus_count
			AudioServer.add_bus(_bus)
			AudioServer.set_bus_name(_bus, "World")
			AudioServer.add_bus_effect(_bus, AudioEffectLowPassFilter.new())
		_low = AudioServer.get_bus_effect(_bus, 0)
		AudioServer.set_bus_effect_enabled(_bus, 0, false)
		_whine = AudioStreamPlayer.new()
		_whine.stream = _ringing()
		add_child(_whine)
	for i in 24:
		var p := AudioStreamPlayer.new()
		if _bus >= 0:
			p.bus = "World"
		add_child(p)
		players.append(p)

func _exit_tree() -> void:
	if _bus >= 0:
		AudioServer.set_bus_effect_enabled(_bus, 0, false)

func deafen(much: float) -> void:
	much = minf(1.0, much) * float(T.v.boom_ears)
	if _bus < 0 or much < 0.08 or much < dull:
		return
	if dull <= 0.0:
		# The bang itself is heard whole.
		_wait = 0.1
	dull = much
	_whine.volume_db = -30.0 + 12.0 * much + linear_to_db(maxf(T.v.volume, 0.001))
	_whine.play()

func _process(delta: float) -> void:
	if dull <= 0.0:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	dull = maxf(0.0, dull - delta * 0.55)
	AudioServer.set_bus_effect_enabled(_bus, 0, dull > 0.0)
	_low.cutoff_hz = 16000.0 * pow(0.035, minf(1.0, dull * 1.15))

# Two close high notes that beat against each other and die away.
func _ringing() -> AudioStreamWAV:
	var n := int(2.2 * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var s := (sin(TAU * 4150.0 * t) + 0.6 * sin(TAU * 4157.0 * t)) * 0.4 * exp(-t * 1.9) * minf(1.0, t * 8.0) * minf(1.0, float(n - i) / 900.0)
		data.encode_s16(i * 2, int(s * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w

func _make(length: float, noise: float, noise_decay: float, lowpass: float, f0: float, f1: float, tone: float, tone_decay: float, drive: float) -> AudioStreamWAV:
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		low += (randf_range(-1.0, 1.0) - low) * lowpass
		var f := f1 + (f0 - f1) * exp(-t * 14.0 / maxf(length * 2.0, 0.1))
		phase += TAU * f / RATE
		var s := low * noise * exp(-t * noise_decay) + sin(phase) * tone * exp(-t * tone_decay)
		s = tanh(s * drive) * 0.7
		s *= minf(1.0, float(n - i) / 200.0)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w

# A burst of bright noise, then many small pieces ringing as they land.
func _shatter() -> AudioStreamWAV:
	var n := int(0.8 * RATE)
	var mix := PackedFloat32Array()
	mix.resize(n)
	for i in n:
		mix[i] = randf_range(-1.0, 1.0) * exp(-float(i) / RATE * 32.0) * 0.7
	for k in 26:
		var start := int(pow(randf(), 1.8) * 0.5 * RATE)
		var hz := randf_range(2200.0, 7000.0)
		var loud := randf_range(0.08, 0.3)
		for i in mini(int(0.12 * RATE), n - start):
			var t := float(i) / RATE
			mix[start + i] += sin(TAU * hz * t) * loud * exp(-t * 45.0)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(tanh(mix[i] * 1.4) * 0.7 * minf(1.0, float(n - i) / 400.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w

func _gun(length: float, crack: float, body: float, thump_hz: float, thump: float, tail: float) -> AudioStreamWAV:
	var rate := 44100
	var n := int(length * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var mid := 0.0
	var deep := 0.0
	var last := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / rate
		var white := randf_range(-1.0, 1.0)
		mid += (white - mid) * 0.22
		deep += (white - deep) * 0.035
		var sharp := white - last
		last = white
		phase += TAU * (42.0 + thump_hz * exp(-t * 45.0)) / rate
		var s := sharp * crack * exp(-t * 260.0) * 1.4
		s += mid * body * exp(-t * 38.0) * 2.2
		s += sin(phase) * thump * exp(-t * 20.0)
		s += deep * tail * exp(-t * 6.0) * 3.0 * minf(1.0, t * 60.0)
		s = tanh(s * 1.7) * 0.75
		s *= minf(1.0, float(n - i) / 900.0)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

func play(name: String, vol_db := 0.0, pitch := 1.0, vary := 0.08, gap_ms := 0) -> void:
	var now := Time.get_ticks_msec()
	if gap_ms > 0 and now - int(last_played.get(name, -10000)) < gap_ms:
		return
	last_played[name] = now
	var p := players[next]
	next = (next + 1) % players.size()
	p.stream = sounds[name]
	p.volume_db = vol_db + linear_to_db(maxf(T.v.volume, 0.001))
	p.pitch_scale = pitch * randf_range(1.0 - vary, 1.0 + vary)
	p.play()
