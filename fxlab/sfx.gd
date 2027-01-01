extends Node3D
# Every sound made from noise and sine waves when the lab starts.

const RATE := 32000
var bank := {}
var players: Array[AudioStreamPlayer3D] = []
var next := 0

func _ready() -> void:
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 8.0
		p.max_db = 3.0
		add_child(p)
		players.append(p)
	bank.rifle = _make(0.28, func(t: float, n: float, low: float) -> float: return low * 2.2 * exp(-t * 26.0) + n * exp(-t * 90.0) * 0.8 + sin(TAU * (130.0 * t - 160.0 * t * t)) * exp(-t * 18.0) * 0.8)
	bank.slug = _make(0.9, func(t: float, n: float, low: float) -> float: return low * 3.0 * exp(-t * 7.0) + n * exp(-t * 50.0) + sin(TAU * (75.0 * t - 25.0 * t * t)) * exp(-t * 6.0) * 1.1)
	bank.lance = _make(0.8, func(t: float, n: float, low: float) -> float: return sin(TAU * (2400.0 * t - 1300.0 * t * t)) * exp(-t * 7.0) * 0.5 + n * exp(-t * 14.0) * 0.6 + sin(TAU * 55.0 * t) * exp(-t * 4.0) * 0.8)
	bank.clank = _make(0.5, func(t: float, n: float, _low: float) -> float: return (sin(TAU * 587.0 * t) + sin(TAU * 1571.0 * t) * 0.7 + sin(TAU * 2903.0 * t) * 0.5) * exp(-t * 13.0) * 0.35 + n * exp(-t * 70.0) * 0.7)
	bank.ping = _make(0.55, func(t: float, n: float, _low: float) -> float: return sin(TAU * (3300.0 * t - 2000.0 * t * t)) * exp(-t * 6.0) * 0.45 + n * exp(-t * 120.0))
	bank.boom = _make(2.2, func(t: float, n: float, low: float) -> float: return low * 4.0 * exp(-t * 2.4) + sin(TAU * (52.0 * t - 11.0 * t * t)) * exp(-t * 2.0) * 1.2 + n * exp(-t * 16.0) * 0.8)
	bank.zap = _make(0.6, func(t: float, n: float, _low: float) -> float: return n * signf(sin(TAU * 97.0 * t)) * exp(-t * 6.0) * 0.4 * (1.0 if fmod(t * 43.0, 1.0) < 0.55 else 0.15))

func _make(seconds: float, wave: Callable) -> AudioStreamWAV:
	var data := PackedByteArray()
	var count := int(seconds * RATE)
	data.resize(count * 2)
	var low := 0.0
	for i in count:
		var n := randf_range(-1.0, 1.0)
		low += (n - low) * 0.08
		var v: float = tanh(wave.call(float(i) / RATE, n, low) * 1.4) * minf(1.0, (count - i) / 400.0)
		data.encode_s16(i * 2, int(v * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s

func play(sound: String, at: Vector3, db := 0.0, pitch := 1.0) -> void:
	var p := players[next]
	next = (next + 1) % players.size()
	p.stream = bank[sound]
	p.position = at
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.92, 1.08) * clampf(Engine.time_scale, 0.35, 1.0)
	p.play()
