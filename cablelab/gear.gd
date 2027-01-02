extends RefCounted
# The material for what he carries: the launcher, the tips, the belt hooks and the plug in his chest.
# It is his body's own shader and palette with three colours of its own: copper, red and yellow.
# Models: tools/gear.
const Robot := preload("res://scripts/robot_body.gd")
const COPPER := ["a85a2c", 0.9, 0.38]
const RED := ["7a1a10", 0.0, 0.72]
const YELLOW := ["a5740f", 0.0, 0.75]
const AMBER := Color("ffb454")
const ICE := Color("1f86ff")
const HOT := Color("ff2206")

static var _base: ShaderMaterial

static func material() -> ShaderMaterial:
	if _base == null:
		var colors := PackedColorArray()
		var metal := PackedVector2Array()
		for i in 16:
			var p: Array = COPPER if i == 5 else RED if i == 14 else YELLOW if i == 15 else Robot.PALETTE[mini(i, Robot.PALETTE.size() - 1)]
			colors.append(Color(p[0]))
			metal.append(Vector2(p[1], p[2]))
		_base = ShaderMaterial.new()
		_base.shader = load("res://shaders/robot.gdshader")
		_base.set_shader_parameter("colors", colors)
		_base.set_shader_parameter("metal_rough", metal)
		_base.set_shader_parameter("wear", Robot._wear_map())
	return _base

# A lamp of its own, whose brightness can be set: shine(node, 0 to about 4).
static func lamp(color := AMBER) -> ShaderMaterial:
	var m: ShaderMaterial = material().duplicate()
	# A copy: changing the one it has would change it everywhere, and not be noticed.
	var colors: PackedColorArray = m.get_shader_parameter("colors").duplicate()
	colors[6] = color
	m.set_shader_parameter("colors", colors)
	m.set_shader_parameter("power", 0.0)
	return m

static func shine(n: MeshInstance3D, much: float) -> void:
	(n.material_override as ShaderMaterial).set_shader_parameter("power", much)

# Every mesh in a model, by name, ready to place.
static func parts(path: String) -> Dictionary:
	var kit: Node = (load(path) as PackedScene).instantiate()
	var out := {}
	for c in kit.get_children():
		if c is MeshInstance3D:
			var n := MeshInstance3D.new()
			n.name = c.name
			n.mesh = c.mesh
			n.position = c.position
			n.material_override = material()
			out[String(c.name)] = n
	kit.free()
	return out
