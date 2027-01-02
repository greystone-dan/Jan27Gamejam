extends RefCounted
# What makes a robot readable on a dark floor: a wedge of light ahead of it, in its own colour, that
# turns white and wide just before it does something to you. Two materials a type and one mesh, shared
# by all of them, so a crowd costs next to nothing.

const TONES := {"gunner": Color(1.0, 0.16, 0.08), "scrapper": Color(0.75, 0.8, 0.2),
	"loader": Color(1.0, 0.5, 0.08), "drone": Color(0.85, 0.25, 0.65)}
const HOT := Color(1.0, 0.92, 0.75)
# The states that mean something is coming.
const ABOUT_TO := ["tell", "swing", "peek", "fire", "coil", "lunge", "windup", "charge", "aim", "cook", "butt"]

static var _mesh: ArrayMesh
static var _looks := {}

static func make() -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = _wedge()
	n.top_level = true
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func look(type: String, hot: bool) -> StandardMaterial3D:
	var key := "hot" if hot else type
	if not _looks.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color(HOT, 0.7) if hot else Color(TONES.get(type, Color.RED), 0.55)
		_looks[key] = m
	return _looks[key]

# One metre long, pointing the way a robot faces (-Z): bright at its feet, gone at the far end.
static func _wedge() -> ArrayMesh:
	if _mesh:
		return _mesh
	var at := PackedVector3Array()
	var tone := PackedColorArray()
	var steps := 8
	for i in steps:
		var a := lerpf(-0.36, 0.36, float(i) / steps)
		var b := lerpf(-0.36, 0.36, float(i + 1) / steps)
		var na := Vector3(sin(a), 0, -cos(a))
		var nb := Vector3(sin(b), 0, -cos(b))
		for v in [[na * 0.22, 0.75], [na, 0.0], [nb, 0.0], [na * 0.22, 0.75], [nb, 0.0], [nb * 0.22, 0.75]]:
			at.append(v[0])
			tone.append(Color(1, 1, 1, v[1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_COLOR] = tone
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _mesh
