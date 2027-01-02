extends Node3D
# The plainest graphics, for phones and the browser: the room becomes a floor and one box for
# each solid thing, all drawn in a few calls. It reads the same rectangles the game collides
# with, so what you see is what you hit.
const B := preload("res://scripts/build.gd")
const TONES := {"concrete": Color(0.5, 0.49, 0.45), "pillar": Color(0.42, 0.41, 0.38), "wood": Color(0.42, 0.26, 0.13), "glass": Color(0.3, 0.55, 0.6), "metal": Color(0.34, 0.37, 0.4), "room": Color(0.13, 0.15, 0.17)}

# The base winch is drawn as itself.

var level: Node3D
var _boxes: MultiMesh
var _seen: Array = []
var _wait := 0.0

func setup(of: Node3D) -> void:
	level = of
	var half: Vector2 = of.HALF + Vector2(0.6, 0.6)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = preload("res://shaders/bare_floor.gdshader")
	# The floor runs in strips from one drop's edge to the next, each cut where a drop lies in it.
	var edges: Array = [-half.y, half.y]
	for g: Rect2 in of.gaps:
		edges.append_array([clampf(g.position.y, -half.y, half.y), clampf(g.end.y, -half.y, half.y)])
	edges.sort()
	for i in edges.size() - 1:
		var high: float = edges[i + 1] - edges[i]
		if high < 0.01:
			continue
		var mid: float = (edges[i] + edges[i + 1]) / 2.0
		var drops: Array = of.gaps.filter(func(g: Rect2) -> bool: return g.position.y < mid and g.end.y > mid)
		drops.sort_custom(func(c: Rect2, d: Rect2) -> bool: return c.position.x < d.position.x)
		var from := -half.x
		for g: Rect2 in drops + [Rect2(half.x, 0, 0, 0)]:
			if g.position.x - from > 0.01:
				var plane := PlaneMesh.new()
				plane.size = Vector2(g.position.x - from, high)
				plane.subdivide_width = int(plane.size.x / 2.0)
				plane.subdivide_depth = int(high / 2.0)
				B.node(self, plane, floor_mat, Vector3((from + g.position.x) / 2.0, 0, mid))
			from = maxf(from, g.end.x)
	var cube := BoxMesh.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/bare.gdshader")
	cube.material = paint
	_boxes = MultiMesh.new()
	_boxes.transform_format = MultiMesh.TRANSFORM_3D
	_boxes.use_colors = true
	_boxes.mesh = cube
	_boxes.instance_count = 160
	_boxes.visible_instance_count = 0
	var n := MultiMeshInstance3D.new()
	n.multimesh = _boxes
	n.custom_aabb = AABB(Vector3(-half.x - 11, -2, -half.y - 16), Vector3(half.x * 2 + 22, 10, half.y * 2 + 32))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	# Walls round the edge.
	for s in [[Vector3(half.x * 2.0, 2.6, 0.5), Vector3(0, 1.3, -half.y - 0.2)], [Vector3(0.5, 1.6, half.y * 2.0), Vector3(-half.x - 0.2, 0.8, 0)], [Vector3(0.5, 0.5, half.y * 2.0), Vector3(half.x + 0.2, 0.25, 0)], [Vector3(half.x * 2.0, 0.3, 0.5), Vector3(0, 0.15, half.y + 0.2)]]:
		var wall := BoxMesh.new()
		wall.size = s[0]
		var m := paint.duplicate()
		m.set_shader_parameter("tint", TONES.room)
		B.node(self, wall, m, s[1])

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not visible or level.walls == _seen:
		return
	_wait = 0.1
	_seen = level.walls.duplicate()
	var k := 0
	for i in _seen.size():
		var w: Rect2 = _seen[i]
		var owner_: Node = level.owners[i]
		if w == level.GONE or k >= 160 or w.has_point(level.room.BASE + Vector2(0, -0.85)) or (owner_ == null and not level.room.blocks.has(w)):
			continue
		var high: float = owner_.data.high if owner_ else 1.7
		var tone: Color = TONES[owner_.kind if owner_ else "room"]
		var c := w.get_center()
		_boxes.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(w.size.x, high, w.size.y)), Vector3(c.x, high / 2.0, c.y)))
		_boxes.set_instance_color(k, tone)
		k += 1
	_boxes.visible_instance_count = k
