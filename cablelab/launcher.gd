extends Node3D
# The launcher on the back of his right hand: a crossbow that folds. At rest its guide ring sits at his
# knuckles, round the cable, with the limbs swept back. To shoot it slides out, the limbs swing forward
# and catch, and the sled draws the tip back against them as the slingshot is pulled.
# Everything is in the grip's own axes: +Z out of the fist, the back of his hand is -Y. Model: tools/gear.
const Gear := preload("res://gear.gd")
const RZ := 0.285                # the guide ring out, and how far it slides in
const IN := 0.170
const HX := 0.034
const HY := -0.118
const LY := 0.140
const LZ := 0.300
const LONG := 0.263              # hinge to pulley
const REST := 0.365              # the sled, limbs at ease
const DRAWN := 0.185             # and at full draw
const TIP := 0.105               # from the sled to the middle of the tip's fold

var open := 0.0                  # 0 folded, 1 out and shut
var draw := 0.0                  # 0 to 1
var crack := 0.0                 # the two jaws apart, radians: a kick of the shot
var _p := {}
var _wires: Array = []
var _limbs: Array = []

func build(parts: Dictionary) -> void:
	_p = parts
	for n in parts:
		if n != "Limb":
			add_child(parts[n])
	for i in 2:
		var l := MeshInstance3D.new()
		l.mesh = parts.Limb.mesh
		l.material_override = parts.Limb.material_override
		add_child(l)
		_limbs.append(l)
		var w := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.0060; c.bottom_radius = 0.0060; c.height = 1.0; c.radial_segments = 6; c.rings = 1
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.5, 0.5, 0.5); steel.metallic = 0.9; steel.roughness = 0.35
		c.material = steel
		w.mesh = c
		add_child(w)
		_wires.append(w)
	parts.Limb.free()
	for i in 3:
		parts["Lamp%d" % i].material_override = Gear.lamp(Gear.AMBER if i < 2 else Gear.HOT)
	pose(0.0, 0.0)

# Three lamps light one after another as he draws.
func lamps(much: float, delta: float) -> void:
	for i in 3:
		_lit[i] = lerpf(_lit[i], 3.0 if much > [0.12, 0.5, 0.9][i] else 0.06, 1.0 - exp(-delta * 30.0))
		Gear.shine(_p["Lamp%d" % i], _lit[i])
var _lit := [0.0, 0.0, 0.0]

# Where the sled is, out of the fist, at this draw.
static func sled_at(d: float) -> float:
	return lerpf(REST, DRAWN, d)

func pose(o: float, d: float) -> void:
	open = o
	draw = d
	# Out it slides, and its limbs swing forward and catch. Folded, they lie swept back along his fist.
	var out := smoothstep(0.0, 0.6, o)
	var wide := smoothstep(0.35, 1.0, o)
	var slide := -IN * (1.0 - out)
	_p.Slide.position.z = slide
	_p.Mid.position.z = slide * 0.46
	var jaw: Array = []
	for s in [1, -1]:
		var n: MeshInstance3D = _p.JawA if s > 0 else _p.JawB
		n.position = Vector3(s * HX, HY, RZ + slide)
		n.rotation.z = -s * crack
		jaw.append(n.transform)
	var bend := lerpf(lerpf(-1.12, 0.30, wide), -0.34, d * wide)
	var far: Array = []
	for i in 2:
		var l: MeshInstance3D = _limbs[i]
		var b := Basis(Vector3.RIGHT, bend)
		if i == 0:
			var hinge := Vector3(-HX, LY - HY, LZ - RZ)
			l.transform = jaw[0] * Transform3D(b, hinge)
		else:
			l.transform = Transform3D(Basis(Vector3.BACK, PI) * b, Vector3(0, -LY, LZ + slide))
		far.append(l.transform * Vector3(0, LONG, 0.050))
	_p.Sled.position = Vector3(0, 0, lerpf(RZ - IN + 0.038, sled_at(d), out))
	for i in 2:
		var a: Vector3 = far[i]
		var q: Vector3 = _p.Sled.position + (Vector3(0.065, 0.096, 0) if i == 0 else Vector3(0, -0.140, 0))
		var y := q - a
		var w: MeshInstance3D = _wires[i]
		var n := y.normalized()
		var x := n.cross(Vector3.RIGHT).normalized()
		w.transform = Transform3D(Basis(x, y, x.cross(n)), (a + q) * 0.5)
