extends RefCounted
# Puts the Style sliders onto the concrete, the lamps and the colour of the picture.
const T := preload("res://scripts/tune.gd")
const C := preload("res://scripts/concrete.gd")
const Looks := preload("res://scripts/looks.gd")

static var _grade: GradientTexture1D
static var _graded := ""

static func apply(env: Environment, level: Node) -> void:
	C.restyle({"tone": T.v.style_tone, "warm": T.v.style_warm, "forms": T.v.style_forms, "bumps": T.v.style_bumps,
		"grime": float(T.v.style_grime) * Looks.num("grime", 1.0), "wet": float(T.v.style_wet) * Looks.num("wet", 1.0),
		"cracks": float(T.v.style_cracks) * Looks.num("cracks", 1.0), "streaks": float(T.v.style_streaks) * Looks.num("streaks", 1.0),
		"cast_colour": _vec(Looks.colour("cast", Color.WHITE)), "dust_over": Looks.num("dust", 0.0), "burn": Looks.num("burn", 0.0), "rust_over": Looks.num("rust", 0.0)})
	env.adjustment_contrast = T.v.style_contrast
	env.adjustment_saturation = T.v.style_colour
	env.adjustment_color_correction = _shadows(Looks.num("hue", float(T.v.style_shadow_hue)), float(T.v.style_shadow_tint))
	if level:
		var lean := float(T.v.style_lamp_warm)
		var to := Color(1.0, 0.56, 0.2) if lean > 0.0 else Color(0.28, 0.62, 1.0)
		for f: Dictionary in level.flickers:
			var l: Light3D = f.l
			if not l.has_meta("tone"):
				l.set_meta("tone", l.light_color)
			var was: Color = l.get_meta("tone")
			# Red means danger, and stays red.
			var red := was.s > 0.75 and (was.h < 0.08 or was.h > 0.92)
			l.light_color = was if red else was.lerp(Color(to.r * was.v, to.g * was.v, to.b * was.v), absf(lean) * 0.85)

static func _vec(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

static func haze(cold: Color) -> Color:
	return Looks.colour("haze", cold) * _lean(float(T.v.style_haze_warm))

# Multiplier that leans a colour toward orange (1) or blue (-1), about as bright as before.
static func _lean(amount: float) -> Color:
	var to := Color(1.22, 0.93, 0.62) if amount > 0.0 else Color(0.72, 0.98, 1.3)
	return Color.WHITE.lerp(to, absf(amount))

# A colour ramp that tints the dark end of the picture and leaves the bright end true.
static func _shadows(hue: float, amount: float) -> GradientTexture1D:
	var key := "%.3f %.3f" % [hue, amount]
	if key == _graded:
		return _grade
	_graded = key
	var tone := Color.from_hsv(hue, 0.8, 1.0)
	var light := tone.get_luminance()
	var ramp := Gradient.new()
	var offsets := PackedFloat32Array()
	var colours := PackedColorArray()
	for i in 9:
		var x := i / 8.0
		var pull := amount * 0.22 * x * pow(1.0 - x, 2.0) * 2.6
		offsets.append(x)
		colours.append(Color(clampf(x + (tone.r - light) * pull, 0, 1), clampf(x + (tone.g - light) * pull, 0, 1), clampf(x + (tone.b - light) * pull, 0, 1)))
	ramp.offsets = offsets
	ramp.colors = colours
	_grade = GradientTexture1D.new()
	_grade.gradient = ramp
	_grade.width = 64
	return _grade
