extends CanvasLayer
# A blast as the lens sees it: the front bending the picture, a blink of glare, and a moment stopped down.
# One copy of the screen and one pass over it, and only while there is something to show.
const T := preload("res://scripts/tune.gd")
const MOST := 4

var waves: Array[Dictionary] = []
var glare := 0.0
var dip := 0.0
var split := 0.0
var _paint := ShaderMaterial.new()
var _rect := ColorRect.new()

func _ready() -> void:
	# Over the room, under the readouts and the tape.
	layer = 0
	_paint.shader = preload("res://shaders/blast_view.gdshader")
	_rect.material = _paint
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	visible = false

# A front running out from `at`. `radius` is asked for the distance it has reached, and how far along it is (0 to 1).
func wave(at: Vector3, radius: Callable, strong: float) -> void:
	waves.append({"at": at, "radius": radius, "strong": strong, "seed": randf()})
	if waves.size() > MOST:
		waves.pop_front()

# The first instant: `much` from 0 to 1.
func blink(much: float) -> void:
	glare = maxf(glare, much * float(T.v.boom_glare))
	dip = maxf(dip, minf(0.8, much * float(T.v.boom_dip)))
	split = maxf(split, 0.006 * much * float(T.v.boom_glare))

func _process(delta: float) -> void:
	# Gone in about three frames; the dip takes half a second to open up again.
	glare = maxf(0.0, glare - delta * 9.0) if glare > 0.02 else 0.0
	split = split * exp(-delta * 11.0) if split > 0.0002 else 0.0
	dip = maxf(0.0, dip - delta * (0.4 + dip * 2.0))
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		visible = false
		return
	var at: Array[Vector4] = []
	var how: Array[Vector4] = []
	var mid := PackedFloat32Array()
	var size := get_viewport().get_visible_rect().size
	for i in range(waves.size() - 1, -1, -1):
		var w := waves[i]
		var r: Vector2 = w.radius.call()
		if r.y >= 1.0:
			waves.remove_at(i)
			continue
		var p: Vector3 = w.at
		var on := cam.unproject_position(p) / size
		at.append(Vector4(p.x, p.y, p.z, r.x))
		how.append(Vector4(w.strong * pow(1.0 - r.y, 1.3), 0.22 + r.x * 0.17, w.seed, on.x))
		mid.append(on.y)
	visible = not at.is_empty() or glare > 0.0 or dip > 0.01 or split > 0.0
	if not visible:
		return
	var n := at.size()
	at.resize(MOST)
	how.resize(MOST)
	mid.resize(MOST)
	var tall := tan(deg_to_rad(cam.fov) * 0.5)
	var b := cam.global_basis.orthonormalized()
	_paint.set_shader_parameter("eye", cam.global_position)
	_paint.set_shader_parameter("facing", Basis(b.x * tall * size.x / size.y, b.y * tall, b.z))
	_paint.set_shader_parameter("waves", n)
	_paint.set_shader_parameter("wave_at", at)
	_paint.set_shader_parameter("wave_how", how)
	_paint.set_shader_parameter("wave_y", mid)
	_paint.set_shader_parameter("glare", glare)
	_paint.set_shader_parameter("dip", dip)
	_paint.set_shader_parameter("split", split)
