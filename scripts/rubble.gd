extends Node3D
# Broken concrete that falls: real pieces (fracture.gd) thrown, tumbled, bounced off the floor and
# walls, and left lying. Once a batch is still it is joined into one mesh, so a wrecked level costs
# little more to draw than a whole one.
const Fracture := preload("res://scripts/fracture.gd")
const Concrete := preload("res://scripts/concrete.gd")
const Weld := preload("res://scripts/weld.gd")
const T := preload("res://scripts/tune.gd")

# Pieces in the air at once, and heaps kept before the oldest goes.
const FLYING := 260
const HEAPS := 30
const FALL := 16.0

var level: Node3D
var _moving: Array = []
var _still: Node3D
var _still_count := 0
var _heaps: Array = []

# Breaks a box standing at `where` into `many` pieces and throws them along `push` (metres a second).
func shatter(where: Transform3D, size: Vector3, many: int, push: Vector3, burst := 2.5) -> void:
	many = clampi(roundi(many * float(T.v.debris)), 2, 24)
	if _moving.size() + many > FLYING:
		many = maxi(2, FLYING - _moving.size())
		if many < 3:
			return
	var skin := Concrete.mat(1.0, 0.0)
	var raw := Concrete.mat(1.16, 0.0)
	for c: Dictionary in Fracture.box(size, many, randi()):
		var n := MeshInstance3D.new()
		n.mesh = c.mesh
		if c.skin:
			n.set_surface_override_material(0, skin)
			if c.mesh.get_surface_count() > 1:
				n.set_surface_override_material(1, raw)
		else:
			n.set_surface_override_material(0, raw)
		add_child(n)
		n.transform = where * Transform3D(Basis(), c.at)
		var out: Vector3 = (where.basis * (c.at as Vector3))
		var v := push * randf_range(0.35, 1.25) + out.normalized() * burst * randf_range(0.3, 1.3) + Vector3(0, randf_range(0.2, burst), 0)
		var big := maxf(c.size.x, maxf(c.size.y, c.size.z))
		_moving.append({"n": n, "v": v, "spin": Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized(),
			"turn": randf_range(2.0, 9.0) * clampf(0.3 / maxf(big, 0.1), 0.4, 2.0), "rest": 0.0, "age": 0.0, "half": c.size / 2.0})

# Blasts kick what is still in the air.
func shove(from: Vector3, speed: float, reach: float) -> void:
	for p: Dictionary in _moving:
		var d: Vector3 = p.n.position - from
		if d.length() < reach:
			p.v += (d.normalized() + Vector3.UP * 0.6) * speed * (1.0 - d.length() / reach)

# How far below the middle of a turned box its lowest corner sits.
static func _low(b: Basis, half: Vector3) -> float:
	return absf(b.x.y) * half.x + absf(b.y.y) * half.y + absf(b.z.y) * half.z

func _physics_process(delta: float) -> void:
	for i in range(_moving.size() - 1, -1, -1):
		var p: Dictionary = _moving[i]
		var n: MeshInstance3D = p.n
		p.age += delta
		p.v.y -= FALL * delta
		var at := n.position
		var to: Vector3 = at + p.v * delta
		var flat := Vector2(to.x, to.z)
		var over_drop := false
		if level:
			for g: Rect2 in level.gaps:
				if g.has_point(flat):
					over_drop = true
					break
			if not over_drop and to.y < 1.6:
				for r: Rect2 in level.walls:
					if r.size.x < 30.0 and r.has_point(flat) and not r.has_point(Vector2(at.x, at.z)):
						# Bounce back off the face it came at.
						if at.x < r.position.x or at.x > r.end.x:
							p.v.x *= -0.35
							to.x = at.x
						else:
							p.v.z *= -0.35
							to.z = at.z
						break
		var b := n.basis.rotated(p.spin, p.turn * delta).orthonormalized()
		var low := _low(b, p.half)
		if not over_drop and to.y - low < 0.0 and at.y > -0.5:
			to.y = low
			if p.v.y < -2.2:
				p.v.y *= -0.24
				p.v.x *= 0.6
				p.v.z *= 0.6
				p.turn *= 0.55
			else:
				p.v.y = 0.0
				var slow := exp(-7.0 * delta)
				p.v.x *= slow
				p.v.z *= slow
				p.turn *= slow
				# Roll over onto the flattest side.
				var axes := [b.x, b.y, b.z]
				var thin := 0 if p.half.x <= p.half.y and p.half.x <= p.half.z else (1 if p.half.y <= p.half.z else 2)
				var up: Vector3 = axes[thin] * (1.0 if axes[thin].y >= 0.0 else -1.0)
				var tip := up.cross(Vector3.UP)
				if tip.length() > 0.02:
					b = b.rotated(tip.normalized(), minf(tip.length(), 5.0 * delta)).orthonormalized()
				p.rest += delta
		n.transform = Transform3D(b, to)
		if to.y < -7.0:
			n.queue_free()
			_moving.remove_at(i)
		elif (p.rest > 0.45 and Vector2(p.v.x, p.v.z).length() < 0.25) or p.age > 6.0:
			_moving.remove_at(i)
			_lie(n)

# Done moving: it waits in a batch to be joined up.
func _lie(n: MeshInstance3D) -> void:
	if _still == null:
		_still = Node3D.new()
		add_child(_still)
		_still_count = 0
	n.reparent(_still)
	_still_count += 1
	if _still_count >= 24:
		_join()

func _join() -> void:
	Weld.under(_still, [], false, 40.0)
	_heaps.append(_still)
	_still = null
	if _heaps.size() > HEAPS:
		_heaps.pop_front().queue_free()

func _process(_delta: float) -> void:
	if _still and _moving.is_empty():
		_join()

func clear() -> void:
	for c in get_children():
		c.queue_free()
	_moving.clear()
	_heaps.clear()
	_still = null
