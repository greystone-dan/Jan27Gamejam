extends Node3D
# Bullets of the enemies that shoot: slow enough to see and step aside from. The shield sends them back to
# what he looks at, and then they hurt whoever they hit.
const SPEED := 11.0
const BACK := 21.0               # and off the shield
const HURT := 11.0
const HARD := 34.0               # what one does that he sent back

var room: Node3D
var hits := 0                    # on him, for the tests
var back := 0                    # on them, off the shield
var _all: Array = []             # {n, p, v, t, mine, by}
var _mesh: Mesh
var _hot := {}

func _ready() -> void:
	var c := CapsuleMesh.new()
	c.radius = 0.05
	c.height = 0.34
	c.radial_segments = 8
	c.rings = 3
	_mesh = c
	for mine in [false, true]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(2.4, 1.9, 0.9) if mine else Color(2.6, 0.55, 0.16)
		_hot[mine] = m

func reset() -> void:
	for b in _all:
		b.n.queue_free()
	_all.clear()

func fire(from: Vector3, way: Vector3, by: int) -> void:
	var n := MeshInstance3D.new()
	n.mesh = _mesh
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override = _hot[false]
	add_child(n)
	_all.append({"n": n, "p": from, "v": way.normalized() * SPEED, "t": 0.0, "mine": false, "by": by})
	_lay(_all[-1])
	room.moves.bang.flash(from, Color(1.0, 0.5, 0.2), 2.5, 3.0, 0.1)
	room.snd.once("step_3", -4.0, 2.2)
	room.snd.once("boom", -17.0, 2.6)

func _lay(b: Dictionary) -> void:
	var y: Vector3 = b.v.normalized()
	var x := y.cross(Vector3.UP).normalized()
	b.n.global_transform = Transform3D(Basis(x, y, x.cross(y)), b.p)

# Where one off the shield goes: to whoever is closest to where he looks, or else just there.
func _aim_from(at: Vector3) -> Vector3:
	var here: Vector2 = room.pos()
	var look: Vector2 = room.look_to()
	var best := 0.30
	var to := Vector3(look.x, 0.9, look.y)
	if look.distance_to(here) < 2.0:
		var d: Vector2 = room.aim_dir
		to = Vector3(here.x + d.x * 8.0, 0.9, here.y + d.y * 8.0)
	var way := Vector2(to.x, to.z) - here
	for c in room.crates:
		if not c.has("hp") or not room.things.alive(c):
			continue
		var q: Vector3 = room.sim.body_pos(c.body)
		var v := Vector2(q.x, q.z) - here
		var off := absf(v.angle_to(way))
		if v.length() > 0.8 and off < best:
			best = off
			to = Vector3(q.x, c.y + float(c.tall) * 0.6, q.z)
	return (to - at).normalized()

func step(delta: float) -> void:
	var keep: Array = []
	var here: Vector3 = room.robot.position
	for b in _all:
		b.t += delta
		var a: Vector3 = b.p
		var e: Vector3 = a + b.v * delta
		var gone: bool = b.t > 3.0
		if not b.mine and not gone:
			var d := Vector2(here.x - a.x, here.z - a.z)
			var v := Vector2(b.v.x, b.v.z).normalized()
			var past := absf(d.cross(v))
			var along := d.dot(v)
			var reach: float = b.v.length() * delta
			if room.shield.stops(-v) and along > 0.0 and along < 0.62 + reach and past < 0.62:
				# Off it goes, to where he looks.
				var at: Vector3 = room.shield.middle()
				at = Vector3(at.x, clampf(a.y, at.y - 0.3, at.y + 0.3), at.z)
				room.shield.take(-v, 0.35)
				room.shield.caught += 1
				b.v = _aim_from(at) * BACK
				b.mine = true
				b.t = 0.0
				b.n.material_override = _hot[true]
				b.p = at + b.v.normalized() * 0.2
				_lay(b)
				keep.append(b)
				continue
			if along > 0.0 and along < 0.3 + reach and past < 0.34 and a.y < 1.9 + here.y and a.y > here.y:
				if room._dash_left() <= 0.0 and not room.is_down():
					hits += 1
					room.hit_by(v, a)
					gone = true
		elif not gone:
			for i in room.crates.size():
				var c: Dictionary = room.crates[i]
				if not room.things.alive(c):
					continue
				var q: Vector3 = room.sim.body_pos(c.body)
				var near := Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.z), Vector2(a.x, a.z), Vector2(e.x, e.z))
				if near.distance_to(Vector2(q.x, q.z)) < float(c.wide) + 0.06 and a.y < c.y + float(c.tall) + 0.15:
					var at := Vector3(near.x, a.y, near.y)
					back += int(c.has("hp"))
					room.moves._shove(c, b.v.normalized(), 45.0, at)
					room.moves.bang.sparks(at, -b.v.normalized(), 0.8)
					room.snd.once("bite", -6.0, 1.3)
					room.things.hurt(i, HARD, b.v.normalized(), at, false)
					room.things.stagger(i, Vector2(b.v.x, b.v.z).normalized())
					gone = true
					break
		if not gone and _blocked(a, e):
			room.moves.bang.sparks(a, -b.v.normalized(), 0.35)
			room.snd.once("step_1", -14.0, 2.4)
			gone = true
		if gone:
			b.n.queue_free()
			continue
		b.p = e
		_lay(b)
		keep.append(b)
	_all = keep

# A wall or a post is in the way.
func _blocked(a: Vector3, e: Vector3) -> bool:
	for i in room.boxes.size():
		if i == room.door and room.door_node.position.y < 0.0:
			continue
		if e.y < room.boxes[i].top and (room.boxes[i].rect as Rect2).has_point(Vector2(e.x, e.z)):
			return true
	for p in room.posts:
		if e.y < p.top and Geometry2D.get_closest_point_to_segment(p.p, Vector2(a.x, a.z), Vector2(e.x, e.z)).distance_to(p.p) < p.r + 0.02:
			return true
	return e.y < 0.0

# Could a shot from here reach him?
func clear(from: Vector3, to: Vector3) -> bool:
	var n := ceili(from.distance_to(to) / 0.25)
	for i in range(1, n):
		if _blocked(from.lerp(to, float(i - 1) / n), from.lerp(to, float(i) / n)):
			return false
	return true
