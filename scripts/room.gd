extends Node3D
# What the test room looks like: a dead machine deck on a station. Nothing here decides the
# rules of the room; solid props are reported to the level through blocks.
const Winch := preload("res://scripts/base_winch.gd")
const B := preload("res://scripts/build.gd")
const S := preload("res://scripts/surface.gd")
const C := preload("res://scripts/concrete.gd")
const T := preload("res://scripts/tune.gd")
const Weld := preload("res://scripts/weld.gd")
const HALF := Vector2(19.0, 14.0)

# Floor openings: centre of each 4 x 4 grate, and the colour burning underneath.
const PITS := [[Vector2(-14, -6), Color(1.0, 0.1, 0.04)], [Vector2(-14, -2), Color(1.0, 0.1, 0.04)], [Vector2(2, 2), Color(1.0, 0.22, 0.05)], [Vector2(6, 2), Color(1.0, 0.22, 0.05)], [Vector2(14, -6), Color(0.05, 0.75, 0.8)], [Vector2(-6, 10), Color(1.0, 0.1, 0.04)]]

var blocks: Array[Rect2] = []
# The robot factory: poured concrete rather than the old deck plates.
var concrete := true
# Lamps: {"l": light, "e": energy, "seed": flicker, or -2 for steady}
var lamps: Array = []
var gaps: Array = []
var mood := {}
var fans: Array = []
var dark: Material

func _ready() -> void:
	concrete = float(T.v.style_concrete) >= 0.5
	dark = S.worn("void", Color(0.05, 0.055, 0.06), 0.6, 0.6, {"grime": 0.8})
	_floor()
	_walls()
	_edges()
	_props()
	_base()
	_light()
	_motes()
	if gaps.is_empty():
		_hoses()
		_debris()
		_steam()
	# None of this ever moves. The far walls stay apart, because they drop out of sight by themselves.
	Weld.under(north)
	Weld.under(west)
	Weld.under(self, [north, west, winch])

func _floor() -> void:
	var kinds := ["Platform_DarkPlates", "Platform_Metal", "Platform_Squares", "Platform_DarkPlates", "Platform_X", "Platform_Metal2"]
	for x in range(-5, 5):
		for z in range(-4, 4):
			var at := Vector2(x * 4 + 2, z * 4 + 2)
			var pit := false
			for p in PITS:
				pit = pit or p[0].distance_to(at) < 1.0
			if pit or _in_gap(at):
				continue
			if concrete:
				var pick := absi(x * 7 + z * 13 + x * z)
				# The lane down the middle is a darker, harder pour.
				var tone: float = 0.74 if z == -1 or z == 0 else [0.9, 0.96, 1.02][pick % 3]
				C.piece("slab_cracked" if pick % 7 == 3 else "slab", self, Vector3(at.x, 0, at.y), 90.0 * (pick % 4), {"shade": tone, "seed": pick + 5})
				continue
			# A clear lane down the middle, mixed plates either side.
			var kind: String = kinds[absi(x * 7 + z * 13 + x * z) % kinds.size()]
			var turn := 90.0 * (absi(x * 3 + z) % 4)
			if z == -1 or z == 0:
				kind = "Platform_CenterPlate"
				turn = 90.0
			S.piece(self, kind, Vector3(at.x, 0, at.y), turn, Vector3.ONE, 1.0)
	for p in PITS:
		if not _in_gap(p[0]):
			_grate(p[0], mood.get("pit", p[1]))
	for g: Rect2 in gaps:
		_chasm(g)

func _in_gap(at: Vector2) -> bool:
	for g: Rect2 in gaps:
		if g.has_point(at):
			return true
	return false

# A drop right across the room, with machinery and a cold glow far below.
func _chasm(g: Rect2) -> void:
	var tape := ShaderMaterial.new()
	tape.shader = preload("res://shaders/hazard.gdshader")
	tape.set_shader_parameter("wear", S.WEAR)
	var strip := PlaneMesh.new()
	strip.size = Vector2.ONE
	var c := g.get_center()
	var wall: Material = C.mat(0.6) if concrete else S.worn("chasm", Color(0.16, 0.16, 0.17), 0.5, 0.6, {"rust": 0.8})
	for s in [-1.0, 1.0]:
		var z: float = c.y + s * g.size.y / 2.0
		var n := B.node(self, strip, tape, Vector3(c.x, 0.012, z + s * 0.2))
		n.scale = Vector3(g.size.x, 1, 0.3)
		B.box(self, Vector3(g.size.x, 12.0, 0.2), wall, Vector3(c.x, -6.04, z + s * 0.1))
		for i in 9:
			B.box(self, Vector3(0.25, 12.0, 0.3), dark, Vector3(c.x - 18.0 + i * 4.5, -6.1, z + s * 0.02))
	B.box(self, Vector3(g.size.x, 0.2, g.size.y), dark, Vector3(c.x, -12.5, c.y))
	var pipe := S.worn("pipe", Color(0.3, 0.2, 0.14), 0.7, 0.5, {"rust": 0.9})
	for i in 3:
		B.tube(self, 0.3, 0.3, g.size.x, pipe, Vector3(c.x, -3.6 - i * 0.9, c.y - 1.0 + i * 0.9), Vector3(0, 0, PI / 2))
	for x in [-12.0, 0.0, 12.0]:
		var l := B.lamp(self, Color(0.05, 0.55, 0.7) if x != 0.0 else Color(1.0, 0.2, 0.05), 5.0, 8.0, Vector3(c.x + x, -4.2, c.y))
		l.light_volumetric_fog_energy = 3.0
		lamps.append({"l": l, "e": 5.0, "seed": -2.0})

# An open floor grate with slanted bars, over a lit shaft of pipes.
func _grate(at: Vector2, color: Color) -> void:
	var steel := S.worn("grate", Color(0.2, 0.19, 0.18), 0.85, 0.5, {"grime": 0.5, "rust": 0.7, "scuffs": 0.9, "scale": 2.0})
	var bar := BoxMesh.new()
	bar.size = Vector3(0.1, 0.09, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bar
	var spots: Array[Transform3D] = []
	for panel in 2:
		var lean := 1.0 if panel == 0 else -1.0
		var mid := Vector2(-0.95 if panel == 0 else 0.95, 0)
		for i in range(-10, 11):
			# Clip each slanted bar to its panel.
			var o := Vector2(0, i * 0.34)
			var d := Vector2(1, lean).normalized()
			var lo := -9.0
			var hi := 9.0
			for axis in 2:
				var lim := 0.88 if axis == 0 else 1.85
				var a := (-lim - o[axis]) / d[axis]
				var b := (lim - o[axis]) / d[axis]
				lo = maxf(lo, minf(a, b))
				hi = minf(hi, maxf(a, b))
			if hi - lo < 0.15:
				continue
			var c := mid + o + d * (lo + hi) / 2.0
			var basis := Basis(Vector3.UP, atan2(d.x, d.y)).scaled_local(Vector3(1, 1, hi - lo))
			spots.append(Transform3D(basis, Vector3(at.x + c.x, -0.045, at.y + c.y)))
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = steel
	add_child(inst)
	var at3 := Vector3(at.x, 0, at.y)
	for x in [-1.93, 0.0, 1.93]:
		B.box(self, Vector3(0.16, 0.12, 4.0), steel, at3 + Vector3(x, -0.05, 0))
	for z in [-1.93, 1.93]:
		B.box(self, Vector3(4.0, 0.12, 0.16), steel, at3 + Vector3(0, -0.051, z))
	# The shaft.
	B.box(self, Vector3(4.2, 0.1, 4.2), dark, at3 + Vector3(0, -2.6, 0))
	for s in [-1.0, 1.0]:
		B.box(self, Vector3(0.1, 2.6, 4.2), dark, at3 + Vector3(2.1 * s, -1.35, 0))
		B.box(self, Vector3(4.2, 2.6, 0.1), dark, at3 + Vector3(0, -1.35, 2.1 * s))
	var pipe := S.worn("pipe", Color(0.3, 0.2, 0.14), 0.7, 0.5, {"rust": 0.9})
	for i in 3:
		B.tube(self, 0.16 + i * 0.07, 0.16 + i * 0.07, 4.2, pipe, at3 + Vector3(-1.2 + i * 1.1, -1.1 - i * 0.35, 0), Vector3(PI / 2, 0, 0), 16)
	var l := B.lamp(self, color, 3.2, 5.0, at3 + Vector3(0.3, -1.3, 0.4))
	l.light_volumetric_fog_energy = 3.0
	l.light_size = 0.2
	lamps.append({"l": l, "e": 3.2, "seed": -1.0 if color.r > 0.5 else -2.0})

var north := Node3D.new()
var west := Node3D.new()
# Bare graphics draw their own walls.
var plain := false

# A wall drops out of sight when the camera is turned round behind it.
func seen_from(eye: Vector3) -> void:
	north.visible = not plain and eye.z > -11.5
	west.visible = not plain and eye.x > -16.5

# Poured walls with piers, pipe runs and broken patches. Faces sit where the old ones did.
func _concrete_walls() -> void:
	for i in 10:
		var x := -18.0 + i * 4.0
		if i == 4:
			S.piece(north, "Door_Frame_A", Vector3(x, 0, -14.1))
			S.piece(north, "Door_DarkMetal", Vector3(x + 0.35, 0, -14.3))
			S.piece(north, "Door_DarkMetal", Vector3(x - 0.35, 0, -14.3), 180.0)
			C.box(north, Vector3(4.0, 1.5, 0.8), C.mat(1.0), Vector3(x, 4.7, -14.45))
			for s in [-1.75, 1.75]:
				C.box(north, Vector3(0.5, 4.0, 0.8), C.mat(0.95), Vector3(x + s, 2.0, -14.45))
			continue
		C.piece("wall", north, Vector3(x, 0, -14.45), 0.0, {"long": 4.0, "high": 5.4, "thick": 0.8, "shade": 0.92 + (i % 3) * 0.06})
	for i in 7:
		var z := -12.0 + i * 4.0
		C.piece("wall", west, Vector3(-19.45, 0, z), 90.0, {"long": 4.0, "high": 5.4, "thick": 0.8, "shade": 0.9 + (i % 3) * 0.06})
	for i in 6:
		var x := -20.0 + i * 8.0
		C.piece("pillar", north, Vector3(x, 0, -14.4), 0.0, {"wide": 0.95, "high": 5.8})
	for i in 4:
		C.piece("pillar", west, Vector3(-19.4, 0, -14.0 + i * 8.0 + (2.0 if i > 0 else 0.0)), 0.0, {"wide": 0.95, "high": 5.8})
	var pipe := S.worn("pipe", Color(0.3, 0.2, 0.14), 0.7, 0.5, {"rust": 0.9})
	for run in [[3.7, 0.16], [4.15, 0.09]]:
		B.tube(north, run[1], run[1], 39.0, pipe, Vector3(0, run[0], -13.88), Vector3(0, 0, PI / 2), 10)
		B.tube(west, run[1], run[1], 28.0, pipe, Vector3(-18.88, run[0] - 0.5, 0), Vector3(PI / 2, 0, 0), 10)
	for i in 12:
		C.box(north, Vector3(0.12, 0.75, 0.3), C.steel(), Vector3(-19.0 + i * 3.4, 3.9, -13.95))
	# Caged work lamps bolted to the walls, so the concrete has something to catch.
	var bulb := B.mat(Color(1.0, 0.8, 0.55), 0.0, 0.5, Color(1.0, 0.72, 0.4), 4.0)
	for spot in [[Vector3(-14.0, 2.7, -13.9), 2.4, -2.0], [Vector3(-6.0, 2.7, -13.9), 2.0, 5.0], [Vector3(4.0, 2.7, -13.9), 2.4, -2.0], [Vector3(14.0, 2.7, -13.9), 1.8, -1.0],
			[Vector3(-18.9, 2.6, -6.0), 2.2, 2.0], [Vector3(-18.9, 2.6, 8.0), 2.0, -2.0]]:
		var side: Node3D = west if spot[0].x < -18.0 else north
		var out := Vector3(0.14, 0, 0) if side == west else Vector3(0, 0, 0.14)
		C.box(side, Vector3(0.34, 0.3, 0.34), C.steel(), spot[0] - out * 0.6 + Vector3(0, 0.2, 0))
		B.ball(side, 0.09, bulb, spot[0] + out * 0.3)
		var l := B.lamp(self, Color(1.0, 0.74, 0.46), spot[1], 6.5, spot[0] + out * 2.6)
		lamps.append({"l": l, "e": spot[1], "seed": spot[2]})
	# Where it has come away: lumps at the foot of the walls.
	for spot in [Vector3(-12.5, 0, -13.5), Vector3(3.0, 0, -13.6), Vector3(12.5, 0, -13.4), Vector3(-18.4, 0, -7.0), Vector3(-18.5, 0, 9.5)]:
		C.strew(north if spot.z < -13.0 else west, spot, 0.9, 14, 0.38, int(spot.x * 3.0 + spot.z) + 100)

func _walls() -> void:
	add_child(north)
	add_child(west)
	if concrete:
		_concrete_walls()
		return
	# The two far sides stand tall. North, then west.
	var faces := ["WallAstra_Straight", "WallBand_Straight", "WallAstra_Straight_Divided", "WallWindow_Straight", "WallBand_Straight", "WallAstra_Straight_Broken", "WallBand_Straight", "WallAstra_Straight", "WallBand_Straight_Broken", "WallAstra_Straight_Divided"]
	var tops := ["TopCables_Straight", "TopSimple_Straight", "TopCables_Straight_Hanging", "TopAstra_Straight"]
	for i in 10:
		var x := -18.0 + i * 4.0
		if i == 4:
			S.piece(north, "Door_Frame_A", Vector3(x, 0, -14.1))
			S.piece(north, "Door_DarkMetal", Vector3(x + 0.35, 0, -14.3))
			S.piece(north, "Door_DarkMetal", Vector3(x - 0.35, 0, -14.3), 180.0)
			continue
		S.piece(north, faces[i], Vector3(x, 0, -12.0), -90.0)
		S.piece(north, tops[i % 4], Vector3(x, 0, -12.0), -90.0)
	for i in 7:
		var z := -12.0 + i * 4.0
		S.piece(west, faces[(i * 3 + 1) % 10], Vector3(-17.0, 0, z), 0.0)
		S.piece(west, tops[(i + 1) % 4], Vector3(-17.0, 0, z), 0.0)
	for i in 5:
		S.piece(north, "Column_Large_Straight", Vector3(-20 + i * 8.0, -2.0, -14.7), 90.0, Vector3(1, 0.85, 1))
	for i in 3:
		S.piece(west, "Column_Large_Straight", Vector3(-19.6, -2.0, -10 + i * 8.0), 180.0, Vector3(1, 0.85, 1))

# The two near sides are open: a railing, then a drop into the machinery.
func _edges() -> void:
	for i in 10:
		S.piece(self, "Prop_Rail_4", Vector3(-18 + i * 4.0 - 2.0, 0, 14.3), -90.0)
		if concrete:
			C.box(self, Vector3(3.98, 1.3, 0.55), C.mat(0.8), Vector3(-18 + i * 4.0, -0.66, 14.35))
		else:
			S.piece(self, "ShortWall_MetalPlates_Straight", Vector3(-18 + i * 4.0, -1.0, 12.35), -90.0)
	for i in 7:
		S.piece(self, "Prop_Rail_4", Vector3(19.3, 0, -10 + i * 4.0), 0.0)
	var pipe := S.worn("big_pipe", Color(0.16, 0.17, 0.18), 0.7, 0.45, {"rust": 0.6})
	for i in 4:
		B.tube(self, 0.5 - i * 0.07, 0.5 - i * 0.07, 60.0, pipe, Vector3(0, -1.6 - i * 1.1, 16.2 + i * 1.5), Vector3(0, 0, PI / 2))
		B.tube(self, 0.5 - i * 0.07, 0.5 - i * 0.07, 60.0, pipe, Vector3(21.0 + i * 1.5, -1.9 - i * 1.1, 0), Vector3(PI / 2, 0, 0))
	for i in 6:
		S.piece(self, "Column_Pipes", Vector3(-20 + i * 8.0, -7.0, 17.6), 0.0, Vector3(1.5, 1.25, 1.5))
		S.piece(self, "Column_Pipes", Vector3(22.4, -7.0, -14 + i * 6.0), 0.0, Vector3(1.5, 1.25, 1.5))
	for spot in [Vector3(-8, -3.0, 18), Vector3(12, -3.0, 18), Vector3(23, -3.0, 2)]:
		var l := B.lamp(self, Color(0.05, 0.6, 0.7), 4.0, 9.0, spot)
		l.light_volumetric_fog_energy = 3.0
		lamps.append({"l": l, "e": 4.0, "seed": -2.0})

func _solid(at: Vector2, size: Vector2) -> void:
	blocks.append(Rect2(at - size / 2, size))

# Where the cord is plugged in: a winch in front of the door.
const BASE := Vector2(-2, -12.65)
var winch: Node3D

func _base() -> void:
	winch = Winch.fit(null, false, true)
	winch.position = Vector3(BASE.x, 0, -13.45)
	add_child(winch)
	_solid(Vector2(BASE.x, -13.5), Vector2(2.2, 1.0))
	var glow := B.lamp(self, Color(1.0, 0.55, 0.18), 2.4, 5.0, Vector3(BASE.x, 2.3, -12.6))
	lamps.append({"l": glow, "e": 2.4, "seed": -1.0})

func _props() -> void:
	# Two pillars of pipework.
	for at in [Vector2(-9, -5), Vector2(9, 5)]:
		if concrete:
			C.piece("pillar", self, Vector3(at.x, 0, at.y), 0.0, {"wide": 1.55, "high": 3.4})
		else:
			S.piece(self, "Column_Pipes", Vector3(at.x, 0, at.y), 0.0, Vector3(2.15, 0.68, 2.15))
			B.box(self, Vector3(2.15, 0.3, 2.15), S.worn("plinth", Color(0.2, 0.2, 0.2), 0.7, 0.5), Vector3(at.x, 0.15, at.y))
		_solid(at, Vector2(2, 2))
	# A bank of consoles along the north wall, screens glowing amber.
	for x in [-9.2, -8.2, -7.2, 7.0, 8.0]:
		S.piece(self, "Prop_Computer", Vector3(x, 0, -13.1), 0.0)
	_solid(Vector2(-8.2, -13.3), Vector2(3.0, 1.2))
	_solid(Vector2(7.5, -13.3), Vector2(2.0, 1.2))
	for z in [5.0, 6.0]:
		S.piece(self, "Prop_Computer", Vector3(-18.0, 0, z), 90.0)
	_solid(Vector2(-18.3, 5.5), Vector2(1.2, 2.0))
	# Stacked freight.
	for c in [[Vector3(15.8, 0.5, -12.6), 4.0], [Vector3(17.1, 0.5, -12.5), -7.0], [Vector3(16.5, 1.5, -12.6), 12.0], [Vector3(-17.6, 0.5, -12.6), 9.0], [Vector3(-16.4, 0.5, -12.8), -3.0], [Vector3(17.9, 0.5, 11.4), 15.0]]:
		S.piece(self, "Prop_Crate3" if c[1] > 0 else "Prop_Crate4", c[0] + Vector3(0, 0.0 if c[1] > 0 else 0.06, 0), c[1])
	_solid(Vector2(16.6, -13.0), Vector2(2.6, 2.0))
	_solid(Vector2(-17.0, -13.0), Vector2(2.6, 2.0))
	_solid(Vector2(18.2, 11.4), Vector2(1.6, 1.4))
	S.piece(self, "Prop_Chest", Vector3(-3.6, 0, -13.2), 0.0)
	_solid(Vector2(-3.6, -13.4), Vector2(1.5, 1.1))
	# Cables and hatches lie flat, so you walk over them.
	for c in [["Prop_Cable_3", Vector3(-6, 0.03, -11), 70.0], ["Prop_Cable_3", Vector3(9.5, 0.03, -10.5), -40.0], ["Prop_Cable_1", Vector3(-11, 0.03, 4.5), 20.0], ["Prop_Cable_3", Vector3(-16.6, 0.03, 1.5), 8.0], ["Prop_Cable_1", Vector3(11.5, 0.03, 7), 120.0], ["Prop_Cable_3", Vector3(3, 0.03, 11.4), 95.0], ["Prop_Clamp", Vector3(-1.5, 0.01, 6.8), 40.0]]:
		S.piece(self, c[0], c[1], c[2], Vector3.ONE * 1.25)
	for c in [["Prop_Vent_Big", Vector3(-2, 0.07, -11.4), 0.0], ["Prop_Vent_Small", Vector3(10.2, 0.01, 11), 90.0], ["Prop_Vent_Wide", Vector3(-10.5, 0.01, -11.0), 0.0]]:
		S.piece(self, c[0], c[1], c[2])
	if gaps.is_empty():
		_hazard()

# Worn hazard tape around the grates and along the lane.
func _hazard() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/hazard.gdshader")
	m.set_shader_parameter("wear", S.WEAR)
	var strip := PlaneMesh.new()
	strip.size = Vector2(1, 1)
	for s in [[Vector2(4, -0.2), Vector2(8.2, 0.26)], [Vector2(4, 4.2), Vector2(8.2, 0.26)], [Vector2(-11.8, -4), Vector2(0.26, 8.2)], [Vector2(11.8, -6), Vector2(0.26, 4.2)], [Vector2(-2, -12.4), Vector2(5.4, 0.3)], [Vector2(-6, 7.8), Vector2(4.2, 0.26)], [Vector2(0, 13.5), Vector2(37, 0.22)], [Vector2(18.5, 0), Vector2(0.22, 27)]]:
		var n := B.node(self, strip, m, Vector3(s[0].x, 0.008, s[0].y))
		n.scale = Vector3(s[1].x, 1, s[1].y)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _spot(color: Color, energy: float, from: Vector3, to: Vector3, angle: float, haze: float, seed_ := -2.0) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.spot_range = from.distance_to(to) * 1.5
	l.spot_angle = angle
	l.spot_attenuation = 0.7
	l.spot_angle_attenuation = 1.4
	l.shadow_enabled = true
	l.shadow_blur = 1.4
	B.browser_shadows(l)
	l.light_size = 0.15
	l.light_specular = 0.25
	l.light_volumetric_fog_energy = haze
	add_child(l)
	l.look_at_from_position(from, to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	lamps.append({"l": l, "e": energy, "seed": seed_})
	return l

func _light() -> void:
	for d in mood.get("lamps", []):
		lamps.append({"l": B.lamp(self, d[1], d[2], d[3], d[0]), "e": d[2], "seed": d[4]})
	for d in mood.get("spots", []):
		_spot(d[0], d[1], d[2], d[3], d[4], 2.2)
	if mood.size():
		return
	# Cold light pours in over the north wall; everything else is a small pool.
	_spot(Color(0.2, 0.78, 0.82), 11.0, Vector3(-1, 11, -18), Vector3(1, 0, -6), 34.0, 2.6)
	_spot(Color(0.22, 0.58, 0.8), 10.0, Vector3(21, 11, -15), Vector3(11, 0, -2), 27.0, 2.4)
	# One dying work lamp overhead.
	_spot(Color(1.0, 0.72, 0.42), 14.0, Vector3(-7, 9.5, 7.5), Vector3(-5.5, 0, 5.5), 24.0, 2.0, 3.0)
	_spot(Color(1.0, 0.16, 0.07), 14.0, Vector3(-20, 7, -9), Vector3(-13, 0, -5), 30.0, 1.6)
	for c in [Vector3(-8.2, 1.7, -12.2), Vector3(7.5, 1.7, -12.2), Vector3(-17.1, 1.7, 5.5)]:
		var l := B.lamp(self, Color(1.0, 0.5, 0.13), 1.6, 3.6, c)
		lamps.append({"l": l, "e": 1.6, "seed": randf() * 9.0})
	var door := B.lamp(self, Color(1.0, 0.1, 0.05), 2.2, 5.0, Vector3(-2, 4.3, -13.0))
	lamps.append({"l": door, "e": 2.2, "seed": -1.0})

# Ash and embers hanging in the air.
func _motes() -> void:
	for kind in [[150, Color(0.6, 0.75, 0.8), 0.018, 0.5], [55, Color(1.0, 0.42, 0.1), 0.03, 5.0]]:
		var p := CPUParticles3D.new()
		p.amount = kind[0]
		p.lifetime = 9.0
		p.preprocess = 9.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(20, 2.5, 15)
		p.position.y = 2.5
		p.gravity = Vector3(0, 0.03, 0)
		p.direction = Vector3(1, 0.2, 0.4)
		p.spread = 70.0
		p.initial_velocity_min = 0.1
		p.initial_velocity_max = 0.5
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.5
		var dot := QuadMesh.new()
		dot.size = Vector2.ONE * float(kind[2]) * 2.0
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = kind[1]
		m.albedo_color.a = 0.55
		m.albedo_texture = B.blob(0.2)
		m.emission_enabled = true
		m.emission = kind[1]
		m.emission_energy_multiplier = kind[3]
		dot.material = m
		p.mesh = dot
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)

# Fat hoses snaking over the floor.
func _hoses() -> void:
	var rubber := S.worn("rubber", Color(0.07, 0.07, 0.075), 0.1, 0.5, {"rust": 0.0, "scale": 2.0})
	var paths := [
		[Vector2(-16.8, -10), Vector2(-15, -8.6), Vector2(-16, -4), Vector2(-16.4, 1), Vector2(-14.5, 4), Vector2(-16.5, 8), Vector2(-15, 12.6)],
		[Vector2(-7, -12.4), Vector2(-5.5, -10), Vector2(-2, -9.2), Vector2(2, -10.6), Vector2(5.5, -9.6), Vector2(7.2, -12.4)],
		[Vector2(9, 6.2), Vector2(7.5, 8), Vector2(9, 10), Vector2(6, 11.5), Vector2(2, 10.4), Vector2(-2, 11.8), Vector2(-3.5, 13.6)],
		[Vector2(10.2, 5), Vector2(13, 5.8), Vector2(14.5, 3), Vector2(16.6, 4), Vector2(18.4, 2.5)],
		[Vector2(-9, -3.8), Vector2(-8, -1.8), Vector2(-9.4, 0.6), Vector2(-7.4, 2.2), Vector2(-9, 4.4), Vector2(-11, 5.4), Vector2(-13.5, 11)],
	]
	for i in paths.size():
		for k in 2:
			_hose(paths[i], Vector2(0.16, 0.13) * k * (1.0 + 0.3 * i), 0.075 - k * 0.025, rubber)

func _hose(path: Array, shift: Vector2, r: float, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spots: Array[Vector3] = []
	for i in path.size() - 1:
		for k in 8:
			var p: Vector2 = path[i].cubic_interpolate(path[i + 1], path[maxi(i - 1, 0)], path[mini(i + 2, path.size() - 1)], k / 8.0)
			p += shift * (1.0 + sin((i + k / 8.0) * 2.3))
			spots.append(Vector3(p.x, r + 0.01, p.y))
	for i in spots.size():
		var ahead := spots[mini(i + 1, spots.size() - 1)] - spots[maxi(i - 1, 0)]
		var side := ahead.normalized().cross(Vector3.UP)
		for k in 8:
			var n := side * cos(k * TAU / 8) + Vector3.UP * sin(k * TAU / 8)
			st.set_normal(n)
			st.set_uv(Vector2(k / 8.0, i * 0.2))
			st.add_vertex(spots[i] + n * r)
	for i in spots.size() - 1:
		for k in 8:
			var a := i * 8 + k
			var b := i * 8 + (k + 1) % 8
			for v in [a, b, a + 8, b, b + 8, a + 8]:
				st.add_index(v)
	B.node(self, st.commit(), m, Vector3.ZERO)

# Chips, bolts and scraps, drawn in one go. Thicker near walls and grates.
func _debris() -> void:
	if concrete:
		var grit := RandomNumberGenerator.new()
		grit.seed = 27
		for i in 70:
			var at := Vector2(grit.randf_range(-18, 18), grit.randf_range(-13, 13))
			if i % 3 > 0:
				# Most of it lies along the edges.
				if i % 3 == 1:
					at.x = signf(at.x) * grit.randf_range(16.5, 18.6)
				else:
					at.y = signf(at.y) * grit.randf_range(11.8, 13.6)
			var pit := false
			for p in PITS:
				pit = pit or (absf(p[0].x - at.x) < 2.3 and absf(p[0].y - at.y) < 2.3)
			if not pit:
				C.strew(self, Vector3(at.x, 0, at.y), 0.6, 6, 0.17, i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 27
	var steel := S.worn("scrap", Color(0.3, 0.29, 0.27), 0.5, 0.6, {"scale": 3.0})
	var paper := S.worn("paper", Color(0.42, 0.4, 0.34), 0.0, 0.95, {"rust": 0.15, "grime": 0.9, "scale": 2.0})
	for kind in [[steel, 150, Vector3(0.11, 0.05, 0.08)], [paper, 18, Vector3(0.3, 0.006, 0.22)]]:
		var box := BoxMesh.new()
		box.size = kind[2]
		box.material = kind[0]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = box
		many.instance_count = kind[1]
		for i in int(kind[1]):
			var at := Vector2.ZERO
			for tries in 9:
				at = Vector2(rng.randf_range(-18, 18), rng.randf_range(-12.5, 13))
				var pit := false
				for p in PITS:
					pit = pit or (absf(p[0].x - at.x) < 2.1 and absf(p[0].y - at.y) < 2.1)
				var rim := maxf(absf(at.x) / 18.0, absf(at.y) / 13.0)
				if not pit and rng.randf() < 0.15 + rim * rim:
					break
				at = Vector2(rng.randf_range(-18, 18), 13.2)
			var size := rng.randf_range(0.3, 1.5) if kind[0] == steel else rng.randf_range(0.7, 1.1)
			var turned := Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, 0)).scaled(Vector3.ONE * size)
			many.set_instance_transform(i, Transform3D(turned, Vector3(at.x, 0.02, at.y)))
		var n := MultiMeshInstance3D.new()
		n.multimesh = many
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)

# Steam leaking up through some of the grates.
func _steam() -> void:
	for i in [0, 2, 4]:
		var pit: Array = PITS[i]
		var p := CPUParticles3D.new()
		p.amount = 14
		p.lifetime = 5.0
		p.preprocess = 5.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(1.5, 0.1, 1.5)
		p.position = Vector3(pit[0].x, 0.2, pit[0].y)
		p.direction = Vector3(0.3, 1, 0)
		p.spread = 14.0
		p.gravity = Vector3(0.05, 0.05, 0)
		p.initial_velocity_min = 0.3
		p.initial_velocity_max = 0.7
		p.scale_amount_min = 1.2
		p.scale_amount_max = 3.0
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0))
		fade.add_point(0.3, Color(1, 1, 1, 1))
		fade.set_color(2, Color(1, 1, 1, 0))
		p.color_ramp = fade
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		var c: Color = pit[1]
		m.albedo_color = Color(c.r * 0.3 + 0.05, c.g * 0.3 + 0.05, c.b * 0.3 + 0.05, 0.1)
		m.albedo_texture = B.blob(0.0)
		var puff := QuadMesh.new()
		puff.material = m
		p.mesh = puff
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
