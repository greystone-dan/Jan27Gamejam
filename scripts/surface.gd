extends RefCounted
# Worn materials, and pieces of the Modular SciFi MegaKit dressed in them.
const SHADER := preload("res://shaders/worn.gdshader")
const PLAIN := preload("res://shaders/simple.gdshader")
const BARE := preload("res://shaders/bare.gdshader")
const WEAR := preload("res://assets/art/surfaces/wear_noise.png")
const SCREEN := preload("res://assets/art/surfaces/screen.png")
const KIT := "res://assets/environment/modular_scifi_megakit/"

static var _plain := {}
static var _kit := {}
static var _scenes := {}
static var level_of_detail := 0.3

static var simple := false
static var bare := false

# Swap every surface between the worn look and flat colours.
static func simplify(on: bool, barest := false) -> void:
	simple = on
	bare = barest
	for m in _plain.values() + _kit.values():
		if m is ShaderMaterial:
			# Concrete has a shader of its own at full detail.
			m.shader = _shader() if simple or bare else m.get_meta("full", SHADER)

static func _shader() -> Shader:
	return BARE if bare else (PLAIN if simple else SHADER)

# How much fine detail every surface shows.
static func detail(amount: float) -> void:
	level_of_detail = amount
	for m in _plain.values() + _kit.values():
		if m is ShaderMaterial:
			m.set_shader_parameter("detail", amount)

# A plain worn surface. Anything in extra sets a shader value.
static func worn(name: String, color: Color, metal: float, rough: float, extra := {}) -> ShaderMaterial:
	if _plain.has(name):
		return _plain[name]
	var m := ShaderMaterial.new()
	m.shader = _shader()
	m.set_shader_parameter("wear", WEAR)
	m.set_shader_parameter("detail", level_of_detail)
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rough", rough)
	for k in extra:
		m.set_shader_parameter(k, extra[k])
	_plain[name] = m
	return m

# The kit's own material, darkened and aged. Floors can be wet.
static func _aged(from: BaseMaterial3D, wet: float) -> Material:
	var key := "%s%s%.1f" % [from.resource_name, from.albedo_texture.resource_path if from.albedo_texture else "", wet]
	if _kit.has(key):
		return _kit[key]
	var name := from.resource_name
	var made: Material
	if name.contains("Decal") or name.contains("Screen"):
		var d: BaseMaterial3D = from.duplicate()
		if name.contains("Screen"):
			d.emission_enabled = true
			d.albedo_texture = SCREEN
			d.emission_texture = SCREEN
			d.emission = Color(1.0, 0.5, 0.12)
			d.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			d.emission_energy_multiplier = 2.6
		else:
			d.albedo_color = Color(0.42, 0.3, 0.09)
			d.roughness = 0.8
		made = d
	elif name.contains("Light") or name.contains("Emissi"):
		made = from
	else:
		var m := ShaderMaterial.new()
		m.shader = _shader()
		m.set_shader_parameter("wear", WEAR)
		m.set_shader_parameter("detail", level_of_detail)
		m.set_shader_parameter("albedo_tex", from.albedo_texture)
		if from.roughness_texture:
			m.set_shader_parameter("orm_tex", from.roughness_texture)
		if from.normal_texture:
			m.set_shader_parameter("normal_tex", from.normal_texture)
		# The kit is clean and partly white. Pull it all down to gunmetal.
		var c := from.albedo_color
		var tone := Color(0.95, 0.97, 1.0)
		if name.contains("Trim_03") or name.contains("Padded"):
			tone = Color(0.42, 0.44, 0.46)
		m.set_shader_parameter("tint", Color(c.r * tone.r, c.g * tone.g, c.b * tone.b))
		m.set_shader_parameter("metal", 0.6 if from.roughness_texture else from.metallic)
		m.set_shader_parameter("rough", 1.15)
		m.set_shader_parameter("grime", 0.55)
		m.set_shader_parameter("rust", 0.4)
		m.set_shader_parameter("scuffs", 0.55)
		m.set_shader_parameter("wet", wet)
		m.set_shader_parameter("bumps", 0.14)
		m.set_shader_parameter("lit_trim", 1.0)
		if name.contains("Trim_01"):
			m.set_shader_parameter("glow_tex", load(KIT + "T_Trim_01_Emissive.png"))
		made = m
	_kit[key] = made
	return made

static func piece(parent: Node, name: String, pos: Vector3, turn := 0.0, size := Vector3.ONE, wet := 0.0) -> Node3D:
	if not _scenes.has(name):
		_scenes[name] = load(KIT + name + ".gltf")
	var n: Node3D = _scenes[name].instantiate()
	parent.add_child(n)
	n.position = pos
	n.rotation.y = deg_to_rad(turn)
	n.scale = size
	for mesh in n.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var from: Material = mesh.mesh.surface_get_material(i)
			if from is BaseMaterial3D:
				mesh.set_surface_override_material(i, _aged(from, wet))
	return n
