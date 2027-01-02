extends Node3D
# What the rope gun looks like at work: the launcher on his hand and the tip on the fold. moves.gd says
# what is going on; nothing here changes what happens.
const Gear := preload("res://gear.gd")
const Launcher := preload("res://launcher.gd")
const Fx := preload("res://throw_fx.gd")
const TIPS := {"ram": ["Ram", "RamHead"], "magnet": ["Magnet", "MagnetGlow"], "charge": ["Charge", "ChargeGlow"]}
const GLOW := {"magnet": Gear.ICE, "charge": Gear.HOT}
const HEAD_Z := 0.160            # where the ram's head sits on its spring

var gun: Node3D                  # launcher.gd
var fx: Node3D                   # throw_fx.gd
var _tips := {}
var _part := {}
var _open := 0.0
var _draw := Vector2.ZERO        # the sled: where it is and how fast, as a spring
var _head := Vector2.ZERO        # the ram's head, pushed back, the same
var _crack := Vector2.ZERO      # the ring springs open a little as it fires
var _was := ""
var _blink := 0.0
var _heat := 0.0
var _hits := 0

static func on(room: Node3D, moves: Node3D) -> Node3D:
	var me: Node3D = load("res://gear_show.gd").new()
	me.gun = room.arm.gun
	me.fx = Fx.on(room, moves)
	me.add_child(me.fx)
	var kit := Gear.parts("res://assets/gear/tips.glb")
	for what in TIPS:
		var n := Node3D.new()
		n.visible = false
		me.add_child(n)
		for p in TIPS[what]:
			n.add_child(kit[p])
			me._part[p] = kit[p]
		if GLOW.has(what):
			kit[TIPS[what][1]].material_override = Gear.lamp(GLOW[what])
		me._tips[what] = n
	return me

# How long the folded loop is with its tip sitting on the sled, metres.
static func loop_for(coil: float) -> float:
	return 2.0 * ((Launcher.sled_at(coil) + Launcher.TIP) * 1.08 + 0.06)

static func _spring(x: Vector2, to: float, quick: float, damp: float, dt: float) -> Vector2:
	# In small steps, so it is the same at any frame rate.
	var n := maxi(1, ceili(dt * 240.0))
	for i in n:
		x.y += ((to - x.x) * quick * quick - 2.0 * damp * quick * x.y) * dt / n
		x.x += x.y * dt / n
	return x

# mode: moves.gd's. coil: how far the slingshot is drawn, 0 to 1. shown: is the tip on the fold, and where.
# fit: 0 to 1 as a fresh tip is clamped on. hits: blows landed so far.
func step(mode: String, what: String, coil: float, shown: bool, at: Transform3D, fit: float, hits: int, delta: float) -> void:
	var out := mode in ["shoot", "fly", "stuck", "back"]
	_open = move_toward(_open, 1.0 if out else 0.0, delta / (0.16 if out else 0.30))
	if mode == "fly" and _was == "shoot":
		_draw.y = -30.0          # let go, it slams forward and shivers
		_crack = Vector2(0.0, 14.0)
	_draw = _spring(_draw, coil if mode == "shoot" else 0.0, 30.0 if mode == "shoot" else 75.0, 0.9 if mode == "shoot" else 0.16, delta)
	_draw.x = clampf(_draw.x, -0.22, 1.05)
	_crack = _spring(_crack, 0.0, 40.0, 0.35, delta)
	gun.crack = maxf(0.0, _crack.x)
	gun.pose(_open, _draw.x)
	gun.lamps(coil if mode == "shoot" else 0.0, delta)
	if hits > _hits and what == "ram" and _was == "fly":
		_head.y = -3.2
	_hits = hits
	_head = _spring(_head, 0.0, 46.0, 0.22, delta)
	_head.x = clampf(_head.x, -0.042, 0.01)
	_part.RamHead.position.z = HEAD_Z + _head.x
	# The magnet hums up as he draws and burns while it holds. The charge blinks faster the harder he pulls.
	_blink += delta * (1.5 + 5.0 * coil if mode == "shoot" else 14.0 if mode == "fly" else 1.0)
	_heat = lerpf(_heat, 2.0 if mode == "stuck" else 1.3 if mode == "fly" else 0.6 + 0.8 * coil if mode == "shoot" else 0.1, 1.0 - exp(-delta * 16.0))
	Gear.shine(_part.MagnetGlow, _heat * (0.9 + 0.1 * sin(_blink * 40.0)))
	Gear.shine(_part.ChargeGlow, 0.15 + 1.9 * pow(0.5 + 0.5 * cos(TAU * _blink), 3.0))
	for n in _tips:
		_tips[n].visible = shown and n == what
	if shown:
		# It is pushed on over the fold and locked with a quarter turn.
		var u := smoothstep(0.0, 1.0, fit)
		_tips[what].global_transform = at * Transform3D(Basis(Vector3.BACK, (1.0 - u) * 1.5).scaled(Vector3.ONE * lerpf(0.55, 1.0, minf(1.0, u * 1.6))), Vector3(0, 0, 0.10 * (1.0 - u)))
	fx.step(delta)
	_was = mode
