extends RefCounted
# Same idea as the sandbox club. Cable folded in half, both ends gripped in the fist: a heavy club. Every point is pulled toward its place in the
# shape by a spring, stiff by the hand and loose at the far end, so it lags, flexes and
# overshoots like something with weight.

const N := 17
var p := PackedVector3Array()
var v := PackedVector3Array()
var reach := 1.35 # sword length

func lay(hand: Vector3, dir: Vector3) -> void:
	p.resize(N)
	v.resize(N)
	for i in N:
		p[i] = _place(i, hand, dir)
		v[i] = Vector3.ZERO

# How far out from the grip point i sits: 0 at the fist, 1 at the fold.
func out(i: int) -> float:
	var u := float(i) / (N - 1)
	return 1.0 - absf(u * 2.0 - 1.0)

func _place(i: int, hand: Vector3, dir: Vector3) -> Vector3:
	var a := out(i)
	var side := dir.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
	# Two strands pinched at the grip, opening a little into the rounded fold.
	var wide := 0.2 * sqrt(maxf(0.0, 1.0 - pow(a, 6.0))) * (0.3 + 0.7 * a)
	return hand + dir * a * reach + side * wide * (-1.0 if i < N / 2 else 1.0)

func tip() -> Vector3:
	return p[N / 2]

func tip_speed() -> float:
	return v[N / 2].length()

func step(delta: float, hand: Vector3, dir: Vector3) -> void:
	var steps := maxi(1, int(ceil(delta * 240.0)))
	var h := delta / steps
	for s in steps:
		for i in N:
			var far := out(i)
			if far < 0.01:
				p[i] = _place(i, hand, dir)
				v[i] = Vector3.ZERO
				continue
			var k := lerpf(2000.0, 600.0, far)
			v[i] += ((_place(i, hand, dir) - p[i]) * k - v[i] * sqrt(k) * 0.8) * h
			v[i].y -= 9.0 * far * h
			p[i] += v[i] * h
			if p[i].y < 0.1:
				p[i].y = 0.1
				v[i] *= 0.9
				v[i].y = maxf(0.0, v[i].y)
