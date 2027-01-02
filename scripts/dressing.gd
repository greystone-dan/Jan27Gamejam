extends RefCounted
# Flat detail to lay over walls and floors (stains, photo wear, vents and hatches) and the factory's
# background loops. Free CC0 sources, logged in docs/JAM_RULES.md. Nothing uses this yet.
#
#   const Dressing := preload("res://scripts/dressing.gd")
#   Dressing.stain(self, Vector3(2, 0, 1), Vector3.UP, 1.8, 5)          # on the floor
#   Dressing.plate(self, Vector3(0, 1.2, -3), Vector3.BACK, 0.8, "b", 2) # on a wall facing +Z
#   Dressing.loop(self, "room_tone_1")
#
# Each piece is a quad just off the surface, so it works in the browser renderer, which has no decals.
# Pieces from one sheet share a material and can be joined with Weld.under().
const DIR := "res://assets/factory/"
const STAINS := 16  # 0-3 blots, 4-7 splats, 8-11 drips, 12-15 smears
const WEAR := 5     # 0 concrete, 1 lime runs, 2 cracked concrete, 3-4 rusty riveted steel
const PLATES := {
	"a": [Rect2(40, 20, 176, 216), Rect2(296, 20, 176, 216), Rect2(552, 20, 176, 216), Rect2(808, 20, 176, 216), Rect2(8, 264, 496, 240), Rect2(520, 264, 496, 240), Rect2(20, 532, 216, 216), Rect2(276, 532, 216, 216), Rect2(532, 532, 216, 216), Rect2(788, 532, 216, 216), Rect2(548, 772, 184, 248), Rect2(788, 780, 216, 232), Rect2(12, 796, 232, 200), Rect2(268, 820, 232, 152)],
	"b": [Rect2(56, 4, 148, 248), Rect2(260, 4, 248, 248), Rect2(524, 4, 104, 252), Rect2(652, 12, 364, 232), Rect2(532, 264, 216, 240), Rect2(776, 264, 240, 368), Rect2(16, 272, 224, 224), Rect2(264, 308, 240, 156), Rect2(260, 516, 248, 248), Rect2(516, 516, 248, 248), Rect2(8, 532, 240, 216), Rect2(776, 660, 240, 88), Rect2(8, 772, 244, 248), Rect2(784, 784, 224, 224), Rect2(276, 788, 216, 216), Rect2(520, 800, 240, 192)]}
const LOOPS := ["room_tone_1", "room_tone_2", "room_tone_3", "generator"]

static var _mats := {}

static func stain(parent: Node3D, at: Vector3, normal: Vector3, size: float, index: int, tint := Color(0.05, 0.04, 0.03, 0.75), turn := 0.0) -> MeshInstance3D:
	var i := posmod(index, STAINS)
	return _quad(parent, "stains", Rect2((i % 4) * 0.25, (i / 4) * 0.25, 0.25, 0.25), Vector2(size, size), at, normal, tint, turn, 1)

static func wear(parent: Node3D, at: Vector3, normal: Vector3, size: float, index: int, tint := Color(0.7, 0.68, 0.65, 0.9), turn := 0.0) -> MeshInstance3D:
	var i := posmod(index, WEAR)
	return _quad(parent, "wear", Rect2((i % 3) / 3.0, (i / 3) * 0.5, 1.0 / 3.0, 0.5), Vector2(size, size), at, normal, tint, turn, 0)

# The plates come clean and pale; the tint is what makes them old.
static func plate(parent: Node3D, at: Vector3, normal: Vector3, width: float, sheet: String, index: int, tint := Color(0.5, 0.41, 0.34), turn := 0.0) -> MeshInstance3D:
	var r: Rect2 = PLATES[sheet][posmod(index, PLATES[sheet].size())]
	return _quad(parent, "plates_" + sheet, Rect2(r.position / 1024.0, r.size / 1024.0), Vector2(width, width * r.size.y / r.size.x), at, normal, tint, turn, 2)

static func loop(parent: Node, sound: String, volume_db := -18.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load(DIR + sound + ".ogg")
	s.loop = true
	p.stream = s
	p.volume_db = volume_db
	parent.add_child(p)
	if DisplayServer.get_name() != "headless":
		p.play()
	return p

static func _material(sheet: String, layer: int) -> StandardMaterial3D:
	if not _mats.has(sheet):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DIR + sheet + ".png")
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.85
		m.render_priority = layer
		_mats[sheet] = m
	return _mats[sheet]

# "turn" spins the piece about the surface's normal, in degrees.
static func _quad(parent: Node3D, sheet: String, uv: Rect2, size: Vector2, at: Vector3, normal: Vector3, tint: Color, turn: float, layer: int) -> MeshInstance3D:
	var n := normal.normalized()
	var up := Vector3.FORWARD if absf(n.y) > 0.9 else Vector3.UP
	var right := up.cross(n).normalized()
	up = n.cross(right)
	right = right.rotated(n, deg_to_rad(turn))
	up = up.rotated(n, deg_to_rad(turn))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
	for c: Vector2 in corners:
		st.set_color(tint)
		st.set_normal(n)
		st.set_uv(uv.position + uv.size * c)
		st.add_vertex(right * (c.x - 0.5) * size.x + up * (0.5 - c.y) * size.y)
	st.generate_tangents()
	var q := MeshInstance3D.new()
	q.mesh = st.commit()
	q.material_override = _material(sheet, layer)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Higher layers sit a hair further out, so overlapping pieces don't fight.
	q.position = at + n * (0.008 + 0.004 * layer)
	parent.add_child(q)
	return q
