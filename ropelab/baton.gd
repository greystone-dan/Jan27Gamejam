extends RefCounted
# The base attack: cable folded in half and gripped in the fist, moved by animation, not physics.
# A three-hit combo: sweep, backhand, overhead slam.

const N := 17
const REACH := 1.35

# Each hit: how long, then yaw and pitch at the wind-up and at the end of the strike (radians).
const HITS := [
	{"time": 0.34, "from": Vector2(-1.9, 0.25), "to": Vector2(1.5, -0.05), "push": 7.0},
	{"time": 0.32, "from": Vector2(1.8, 0.1), "to": Vector2(-1.6, 0.15), "push": 7.0},
	{"time": 0.52, "from": Vector2(0.25, 1.75), "to": Vector2(0.0, -0.55), "push": 13.0},
]
const REST := Vector2(-0.35, 0.12)
const GAP := 0.35 # how long after a hit the next click still continues the combo

var hit := -1 # which hit is playing; -1 is none
var t := 0.0
var queued := false
var idle := 9.0
var last := -1
var pose := REST
var bend := 0.0 # the far end trails behind the swing
var lunge := 0.0 # the fist reaches forward
var landed := false # true for the one frame the strike connects

func reset() -> void:
	hit = -1
	last = -1
	queued = false
	idle = 9.0
	pose = REST
	bend = 0.0
	lunge = 0.0

func attack() -> void:
	if hit >= 0:
		queued = true
		return
	hit = (last + 1) % HITS.size() if idle < GAP else 0
	t = 0.0

func step(delta: float) -> void:
	landed = false
	var was := pose
	if hit < 0:
		idle += delta
		pose = pose.lerp(REST, minf(1.0, delta * 9.0))
		lunge = move_toward(lunge, 0.0, delta * 2.0)
	else:
		var h: Dictionary = HITS[hit]
		var before := t
		t += delta / h.time
		# Wind up, snap through, settle.
		if t < 0.3:
			pose = pose.lerp(h.from, minf(1.0, delta * 25.0))
		else:
			var k := clampf((t - 0.3) / 0.32, 0.0, 1.0)
			pose = (h.from as Vector2).lerp(h.to, 1.0 - pow(1.0 - k, 3.0))
		lunge = sin(clampf((t - 0.25) / 0.6, 0.0, 1.0) * PI) * 0.35
		landed = before < 0.55 and t >= 0.55
		# A queued click cuts the settle short.
		if t >= 1.0 or (queued and t >= 0.72):
			last = hit
			hit = -1
			idle = 0.0
			if queued:
				queued = false
				attack()
	var turned := clampf((pose.x - was.x) / maxf(delta, 0.001) * 0.035, -0.5, 0.5)
	bend = lerpf(bend, turned, minf(1.0, delta * 14.0))

# The two strands from the fist round the fold and back.
func points(hand: Vector3, face: Vector2) -> PackedVector3Array:
	var p := PackedVector3Array()
	var flat := face.rotated(pose.x)
	for i in N:
		var a := 1.0 - absf(float(i) / (N - 1) * 2.0 - 1.0)
		var lag := face.rotated(pose.x - bend * a * a)
		var dir := Vector3(lag.x * cos(pose.y), sin(pose.y), lag.y * cos(pose.y))
		var side := Vector3(-flat.y, 0, flat.x)
		var wide := 0.2 * sqrt(maxf(0.0, 1.0 - pow(a, 6.0))) * (0.3 + 0.7 * a)
		var v := hand + dir * a * REACH + side * wide * (-1.0 if i < N / 2 else 1.0)
		v.y = maxf(v.y, 0.1)
		p.append(v)
	return p
