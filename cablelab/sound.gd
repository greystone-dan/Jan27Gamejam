extends Node
# What the cable sounds like. Everything follows the simulation: how fast each reel turns, how hard
# the cable is pulled, when the loop bites. Clips are Daniel's picks; credits in docs/JAM_RULES.md.
var _p := {}
var _level := {}                 # how loud each loop is now, 0 to 1
var _step := 0
var on := true

func _ready() -> void:
	for n in ["reel_loop", "haul_loop", "creak_loop", "throw", "bite", "bite_soft", "let_go", "clip_on", "step_1", "step_2", "step_3"]:
		var s: AudioStreamWAV = load("res://assets/sound/%s.wav" % n)
		if n.ends_with("_loop"):
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
			_level[n] = 0.0
		var a := AudioStreamPlayer.new()
		a.stream = s
		a.max_polyphony = 3
		add_child(a)
		_p[n] = a
	var b := AudioStreamPlayer.new()
	b.stream = _boom()
	add_child(b)
	_p["boom"] = b
	var z := AudioStreamPlayer.new()
	z.stream = _zap(0.28, false)
	add_child(z)
	_p["zap"] = z
	var h := AudioStreamPlayer.new()
	h.stream = _zap(1.0, true)
	add_child(h)
	_p["buzz_loop"] = h
	_level["buzz_loop"] = 0.0

	# The blows: the older demo's recipes, steel on steel over a thump you feel. Numbers as in _make().
	for it in [["clank", 0.20, 0.35, 34.0, 0.9, 1350.0, 1120.0, 0.55, 22.0, 1.3], ["thump", 0.24, 0.55, 24.0, 0.18, 210.0, 52.0, 1.0, 15.0, 2.2],
			["crunch", 0.34, 1.0, 15.0, 0.4, 330.0, 90.0, 0.7, 17.0, 2.4], ["swish", 0.22, 0.9, 15.0, 0.16, 260.0, 90.0, 0.12, 12.0, 1.3], ["ring", 0.6, 0.06, 60.0, 0.9, 2350.0, 2290.0, 0.3, 8.0, 1.0]]:
		var w := AudioStreamPlayer.new()
		w.stream = _make(it[1], it[2], it[3], it[4], it[5], it[6], it[7], it[8], it[9])
		w.max_polyphony = 4
		add_child(w)
		_p[it[0]] = w

# A burst of noise through a low-pass, and a falling tone: length, noise, its decay, low-pass, tone from, to, level, decay, drive.
func _make(length: float, noise: float, noise_decay: float, lowpass: float, f0: float, f1: float, tone: float, tone_decay: float, drive: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(length * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / rate
		low += (randf_range(-1.0, 1.0) - low) * lowpass
		phase += TAU * (f1 + (f0 - f1) * exp(-t * 7.0 / length)) / rate
		var s := tanh((low * noise * exp(-t * noise_decay) + sin(phase) * tone * exp(-t * tone_decay)) * drive) * 0.75 * minf(1.0, float(n - i) / 200.0)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

# A blow lands.
func hit(big: bool) -> void:
	once("clank", -3.0 if big else -5.0, 0.5 if big else 0.66)
	once("thump", 2.0 if big else -3.0, 0.75 if big else 1.0)
	once("bite", -6.0, 0.75)
	if big:
		once("crunch", -4.0, 0.9)
		once("boom", -10.0, 1.7)

# Current, also made here: a mains buzz with crackle in it.
func _zap(long: float, loop: bool) -> AudioStreamWAV:
	var rate := 22050
	var n := int(long * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var crack := 0.0
	for i in n:
		var t := float(i) / rate
		if randf() < (0.004 if loop else 0.02):
			crack = randf_range(0.3, 1.0)
		crack *= 0.985
		var saw := fposmod(t * 100.0, 1.0) * 2.0 - 1.0
		var s := (saw * 0.25 + signf(sin(TAU * 200.0 * t)) * 0.12) + randf_range(-1.0, 1.0) * crack * 0.7
		if not loop:
			s *= exp(-t * 11.0) * 1.8
		data.encode_s16(i * 2, int(clampf(s * 0.6, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w

# A blast, made from noise, so there is no file for it.
func _boom() -> AudioStreamWAV:
	var rate := 22050
	var n := int(1.1 * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / rate
		low += (randf_range(-1.0, 1.0) - low) * lerpf(0.5, 0.06, minf(1.0, t * 6.0))
		phase += TAU * (28.0 + 75.0 * exp(-t * 12.0)) / rate
		var s := low * 1.6 * exp(-t * 5.0) + sin(phase) * 1.1 * exp(-t * 5.5)
		data.encode_s16(i * 2, int(tanh(s * 2.2) * 0.8 * minf(1.0, float(n - i) / 400.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

func once(n: String, db := 0.0, pitch := 1.0) -> void:
	if on:
		_p[n].volume_db = db
		_p[n].pitch_scale = pitch * randf_range(0.95, 1.05)
		_p[n].play()

func step(hard: float) -> void:
	_step = (_step + 1 + randi() % 2) % 3
	once("step_%d" % (_step + 1), lerpf(-20.0, -14.0, hard), 0.85)

# Called every frame: `level` 0 to 1 is how loud, eased so nothing clicks on or off.
func hum(n: String, level: float, pitch: float, db: float, delta: float) -> void:
	_level[n] = lerpf(_level[n], level if on else 0.0, 1.0 - exp(-delta * 12.0))
	var a: AudioStreamPlayer = _p[n]
	if _level[n] < 0.02:
		if a.playing:
			a.stop()
		return
	a.volume_db = db + linear_to_db(_level[n])
	a.pitch_scale = clampf(pitch, 0.3, 3.0)
	if not a.playing:
		a.play()
