extends CompositorEffect
# The graphics card's half of the simulated air (see wind.gd, which feeds it). Runs once a frame, after the
# solid things are drawn and before anything see-through: it moves the air, lights the smoke, moves the
# sparks, and draws the smoke on a small picture that shaders/wind/show.gdshader lays over the screen.
const LAMPS := 16
const SHAPES := 96
const MOST_BITS := 12288
const UBO := 16 * 14 + 64 + 48 * LAMPS

# Written by wind.gd before the frame is drawn.
var dims := Vector3i(120, 28, 96)
var cell := 0.15
var bits := 12288
var passes := 9
var shrink := 2                       # the smoke picture is this many times smaller than the screen
var grid := PackedByteArray()         # the Grid block, all but the camera, in the order of grid.glslinc
var shapes := PackedByteArray()
var sources: Array[PackedByteArray] = []
var throws: Array[PackedByteArray] = []
var fronts: Array[PackedByteArray] = []
var step_now := false                 # the air moves this frame
var fly_now := false                  # the sparks move this frame (not while the game is paused)
var awake := false
var into := Transform3D()              # from the world to the air's own turned frame
var since := 0.0                      # seconds since the air last moved
var wipe := true
var sweep := false                    # every spark in flight goes too
var glows := false                    # there is fire or electricity about, so its light is worth spreading
var spread_out := false               # there is a frame between two steps to light the smoke in
var all_bricks := false               # work out every brick, smoke or not: slow, to compare pictures with
var shown := RID()                    # the picture of the sparks' multimesh
var on_lamps := Callable()
# Where the player is, and how far smoke in front of them thins out.
var hero := Vector4.ZERO
var cost := {}                        # thousandths of a second each part took on the card, a few frames ago

var share := 0.0                      # how much of the room's air is being worked out, 0 to 1

# Read by wind.gd: what the other shaders look at.
var tex := {}
var picture := RID()
var picture_depth := RID()
var picture_size := Vector2i.ZERO

var rd: RenderingDevice
var _made := Vector3i.ZERO
var _kernels := {}
var _ubo := RID()
var _shape_buf := RID()
var _lamp_buf := RID()
var _bit_buf := RID()
var _brick_buf := RID()               # the bricks of air to work out, see bricks.glslinc
var _rest_buf := RID()                # and those to empty
var _brick_go := RID()                # how many there are of each, by itself, for the card to start that many
var _rest_go := RID()
var _glowed := false
var _unlit := false                   # the air has moved and its smoke is not lit yet
var _counting := false
var _smooth := RID()
var _tile := RID()
var _point := RID()
var _turn := 0
var _full := Vector2i.ZERO
var _asked := 0
var _uniforms := {}
var _old: Array = []

func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	access_resolved_depth = true
	access_resolved_color = false
	needs_normal_roughness = false

# Gives everything back. wind.gd calls this as the game closes.
func let_go() -> void:
	grid = PackedByteArray()
	if rd:
		for r: RID in _everything():
			if r.is_valid():
				rd.free_rid(r)
	_old.clear()
	_kernels.clear()
	tex.clear()

func _everything() -> Array:
	var all := _old.map(func(o: Array) -> RID: return o[0])
	for k in _kernels:
		all.append(_kernels[k][0])
	all.append_array(tex.values())
	all.append_array([_ubo, _shape_buf, _lamp_buf, _bit_buf, _brick_buf, _rest_buf, _brick_go, _rest_go, _smooth, _tile, _point, picture, picture_depth])
	return all

func _kernel(name: String) -> Array:
	if not _kernels.has(name):
		var file: RDShaderFile = load("res://shaders/wind/%s.glsl" % name)
		var shader := rd.shader_create_from_spirv(file.get_spirv())
		_kernels[name] = [shader, rd.compute_pipeline_create(shader)]
	return _kernels[name]

func _texture(size: Vector3i, format: RenderingDevice.DataFormat) -> RID:
	var f := RDTextureFormat.new()
	f.texture_type = RenderingDevice.TEXTURE_TYPE_3D if size.z > 0 else RenderingDevice.TEXTURE_TYPE_2D
	f.width = size.x
	f.height = size.y
	f.depth = maxi(1, size.z)
	f.format = format
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	var t := rd.texture_create(f, RDTextureView.new())
	rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1)
	return t

# What is on screen now may still be looking at an old texture, so it goes a few frames later.
func _drop(r: RID) -> void:
	if r.is_valid():
		_old.append([r, Engine.get_process_frames() + 6])

func _tidy() -> void:
	while not _old.is_empty() and Engine.get_process_frames() > _old[0][1]:
		rd.free_rid(_old.pop_front()[0])

func _sampler(linear: bool, tile: bool) -> RID:
	var s := RDSamplerState.new()
	if linear:
		s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	var mode := RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT if tile else RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	s.repeat_u = mode
	s.repeat_v = mode
	s.repeat_w = mode
	return rd.sampler_create(s)

func _zeros(size: int) -> PackedByteArray:
	var none := PackedByteArray()
	none.resize(size)
	return none

func _make() -> void:
	if _made == Vector3i.ZERO:
		_smooth = _sampler(true, false)
		_tile = _sampler(true, true)
		_point = _sampler(false, false)
		_ubo = rd.uniform_buffer_create(UBO)
		# A card hands out memory with leftovers in it, so each of these starts out empty.
		_shape_buf = rd.storage_buffer_create(SHAPES * 48, _zeros(SHAPES * 48))
		_lamp_buf = rd.storage_buffer_create(12 * 32, _zeros(12 * 32))
		var none := PackedByteArray()
		none.resize(MOST_BITS * 64)
		_bit_buf = rd.storage_buffer_create(none.size(), none)
		var most := 30 * 8 * 24 * 4
		_brick_buf = rd.storage_buffer_create(48 + most, _zeros(48 + most))
		_rest_buf = rd.storage_buffer_create(16 + most, _zeros(16 + most))
		_brick_go = rd.storage_buffer_create(16, _zeros(16), RenderingDevice.STORAGE_BUFFER_USAGE_DISPATCH_INDIRECT)
		_rest_go = rd.storage_buffer_create(16, _zeros(16), RenderingDevice.STORAGE_BUFFER_USAGE_DISPATCH_INDIRECT)
		tex.noise = _texture(Vector3i(64, 64, 64), RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM)
		_run("noise", [_image(0, "noise")], Vector3i(16, 16, 16))
	for name in ["vel0", "vel1", "matter0", "matter1", "matter2", "aux0", "aux1", "solid", "curl", "lit", "gas", "press", "diverge", "glow0", "glow1", "stir", "busy"]:
		if tex.has(name):
			_drop(tex[name])
		var thin: bool = name in ["gas", "press"]
		tex[name] = _texture(dims / 2 if name.begins_with("glow") else (dims / 4 if name in ["stir", "busy"] else dims), RenderingDevice.DATA_FORMAT_R32_SFLOAT if thin else RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
	_made = dims
	_uniforms.clear()
	_clear()

func _clear() -> void:
	for name in tex:
		if name != "noise":
			# Where nothing is worked out there is no smoke overhead, so no shadow.
			rd.texture_clear(tex[name], Color(0, 0, 0, 1 if name == "lit" else 0), 0, 1, 0, 1)
	wipe = false

# ---------------- what a kernel is given ----------------

func _image(at: int, name: String) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = at
	u.add_id(tex[name])
	return u

func _look(at: int, name: String, sampler := RID()) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = at
	u.add_id(sampler if sampler.is_valid() else _smooth)
	u.add_id(tex[name])
	return u

func _buffer(at: int, id: RID, type := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = type
	u.binding = at
	u.add_id(id)
	return u

func _grid() -> RDUniform:
	return _buffer(0, _ubo, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER)

# The same few lists of textures come round again every second step, so they are only put together once.
func _kept(key: String, build: Callable) -> Array:
	var name := "%s%d" % [key, _turn]
	if not _uniforms.has(name):
		_uniforms[name] = build.call()
	return _uniforms[name]

func _run(name: String, uniforms: Array, groups: Vector3i, push := PackedByteArray()) -> void:
	var k := _kernel(name)
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, k[1])
	rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(k[0], 0, uniforms), 0)
	if not push.is_empty():
		rd.compute_list_set_push_constant(list, push, push.size())
	rd.compute_list_dispatch(list, groups.x, groups.y, groups.z)
	rd.compute_list_end()

# Once for each brick on a list, which list.glsl made on the card.
func _each(name: String, uniforms: Array, which: RID, turns: Array[PackedByteArray] = []) -> void:
	var k := _kernel(name)
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, k[1])
	rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(k[0], 0, uniforms), 0)
	if turns.is_empty():
		rd.compute_list_dispatch_indirect(list, which, 0)
	for push in turns:
		rd.compute_list_set_push_constant(list, push, push.size())
		rd.compute_list_dispatch_indirect(list, which, 0)
		rd.compute_list_add_barrier(list)
	rd.compute_list_end()

func _bricks() -> RDUniform:
	return _buffer(9, _brick_buf)

func _images(at: int, names: Array) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = at
	for name: String in names:
		u.add_id(tex[name])
	return u

func _ints(a: int, b := 0) -> PackedByteArray:
	return PackedInt32Array([a, b, 0, 0]).to_byte_array()

# ---------------- the frame ----------------

func _render_callback(_type: int, data: RenderData) -> void:
	if grid.is_empty():
		return
	rd = RenderingServer.get_rendering_device()
	if not rd:
		return
	_tidy()
	if _made != dims:
		_make()
	elif wipe:
		_clear()
	if sweep:
		sweep = false
		rd.buffer_clear(_bit_buf, 0, MOST_BITS * 64)
	_read_cost()
	rd.capture_timestamp("air:start")
	var buffers: RenderSceneBuffersRD = data.get_render_scene_buffers()
	var scene := data.get_render_scene_data()
	_screen(buffers.get_internal_size())
	_send_grid(scene)
	if _unlit:
		_shine()
	if step_now:
		step_now = false
		_step()
		_unlit = true
		if not spread_out:
			_shine()
	rd.capture_timestamp("air:moved")
	if fly_now and (awake or not throws.is_empty()):
		_sparks()
	fly_now = false
	rd.capture_timestamp("air:sparks")
	if awake:
		_march(buffers.get_depth_layer(0))
	rd.capture_timestamp("air:drawn")

func _read_cost() -> void:
	var was := 0
	for i in rd.get_captured_timestamps_count():
		var name := rd.get_captured_timestamp_name(i)
		if name.begins_with("air:"):
			var now := rd.get_captured_timestamp_gpu_time(i)
			if name != "air:start":
				cost[name.substr(4)] = (now - was) / 1000000.0
			was = now

func _screen(full: Vector2i) -> void:
	var want := Vector2i(maxi(8, full.x / shrink), maxi(8, full.y / shrink))
	if want == picture_size and _full == full:
		return
	_full = full
	if want != picture_size:
		picture_size = want
		var old := [picture, picture_depth]
		picture = _texture(Vector3i(want.x, want.y, 0), RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
		picture_depth = _texture(Vector3i(want.x, want.y, 0), RenderingDevice.DATA_FORMAT_R16G16_SFLOAT)
		for r: RID in old:
			_drop(r)

func _send_grid(scene: RenderSceneData) -> void:
	var cam := into * scene.get_cam_transform()
	# Godot hands this projection over already turned the way the depth picture is stored.
	var to_world := Projection(cam) * scene.get_cam_projection().inverse()
	var f := PackedFloat32Array()
	for c in 4:
		var v: Vector4 = to_world[c]
		f.append_array([v.x, v.y, v.z, v.w])
	var way := -cam.basis.z
	f.append_array([cam.origin.x, cam.origin.y, cam.origin.z, share, way.x, way.y, way.z, since, picture_size.x, picture_size.y, _full.x, _full.y])
	# The camera's part sits after the ten plain rows wind.gd fills, and before the lamps.
	var all := grid.slice(0, 160)
	all.append_array(f.to_byte_array())
	all.append_array(grid.slice(160))
	all.resize(UBO)
	for i in 4:
		all.encode_float(UBO - 16 + i * 4, hero[i])
	rd.buffer_update(_ubo, 0, UBO, all)

func _step() -> void:
	# After a jump of the whole box nothing is where the list would look for it.
	var jump := maxf(absf(grid.decode_float(32)), absf(grid.decode_float(40))) > 3.5
	var g := dims / 4
	var v: Array = ["vel0", "vel1"] if _turn == 0 else ["vel1", "vel0"]
	var m: Array = ["matter0", "matter2"] if _turn == 0 else ["matter2", "matter0"]
	var x: Array = ["aux0", "aux1"] if _turn == 0 else ["aux1", "aux0"]
	if not shapes.is_empty():
		rd.buffer_update(_shape_buf, 0, mini(shapes.size(), SHAPES * 48), shapes)
	_run("solid", _kept("solid", func() -> Array: return [_grid(), _buffer(1, _shape_buf), _image(2, "solid")]), g)
	if not sources.is_empty():
		_many("source", sources, 96, _kept("source", func() -> Array:
			return [_grid(), _image(1, v[0]), _image(2, m[0]), _image(3, x[0]), _image(4, "gas"), _look(5, "noise", _tile), _image(6, "busy")]))
	# Which bricks have anything in them or near them. The rest of the room costs nothing.
	var b := Vector3i(ceili(dims.x / 16.0), ceili(dims.y / 16.0), ceili(dims.z / 16.0))
	rd.buffer_update(_brick_buf, 0, 48, PackedInt32Array([0, 1, 1, 0, 1000, 1000, 1000, 0, -1, -1, -1, 0]).to_byte_array())
	rd.buffer_update(_rest_buf, 0, 16, PackedInt32Array([0, 1, 1, 0]).to_byte_array())
	_run("find", _kept("find", func() -> Array: return [_grid(), _look(1, v[0]), _look(2, m[0]), _look(3, x[0]), _image(4, "gas"), _image(5, "stir")]), b)
	_run("list", _kept("list", func() -> Array: return [_grid(), _look(1, "stir"), _image(2, "busy"), _buffer(3, _brick_buf), _buffer(4, _rest_buf)]), b, _ints(1 if all_bricks or jump else 0))
	# A kernel may not read a list and be started by that same buffer: Godot then waits for one of the two only, and a real
	# card starts with the count from before the list was made. Thin smoke was gone after one step that way.
	rd.buffer_copy(_brick_buf, _brick_go, 0, 0, 16)
	rd.buffer_copy(_rest_buf, _rest_go, 0, 0, 16)
	_each("rest", _kept("rest", func() -> Array: return [_buffer(0, _rest_buf), _images(1, ["vel0", "vel1", "matter0", "matter1", "matter2", "aux0", "aux1", "curl", "curl"]), _images(2, ["gas", "press"]), _image(3, "lit")]), _rest_go)
	if not _counting:
		_counting = true
		rd.buffer_get_data_async(_brick_buf, func(got: PackedByteArray) -> void:
			_counting = false
			share = got.decode_u32(0) * 64.0 / (dims.x * dims.y * dims.z), 0, 16)
	_each("carry", _kept("carry", func() -> Array: return [_grid(), _look(1, v[0]), _look(2, m[0]), _look(3, x[0]), _look(4, "solid"), _image(5, v[1]), _image(6, "matter1"), _image(7, x[1]), _bricks()]), _brick_go)
	_each("curl", _kept("curl", func() -> Array: return [_grid(), _look(1, v[1]), _image(2, "curl"), _bricks()]), _brick_go)
	_each("react", _kept("react", func() -> Array: return [_grid(), _look(1, v[1]), _look(2, "curl"), _look(3, "matter1"), _look(4, m[0]), _look(5, "solid"), _image(6, v[0]), _image(7, m[1]), _image(8, "gas"), _bricks()]), _brick_go)
	_each("diverge", _kept("diverge", func() -> Array: return [_grid(), _look(1, v[0]), _image(2, "gas"), _image(3, "diverge"), _look(4, "solid"), _bricks()]), _brick_go)
	var turns: Array[PackedByteArray] = []
	for i in passes * 2:
		turns.append(_ints(i & 1))
	_each("press", _kept("press", func() -> Array: return [_grid(), _image(1, "press"), _image(2, "diverge"), _bricks()]), _brick_go, turns)
	_each("push", _kept("push", func() -> Array: return [_grid(), _look(1, v[0]), _look(2, "press"), _look(3, "solid"), _image(4, v[1]), _bricks()]), _brick_go)
	if not fronts.is_empty():
		# Pressure fronts cross the finished air, and the smoke that moves with it on the next step.
		_many("front", fronts, 64, _kept("front", func() -> Array: return [_grid(), _image(1, v[1]), _image(2, m[1]), _look(3, "solid"), _look(4, "noise", _tile), _image(5, "busy")]))
	_turn = 1 - _turn

# Lights the smoke. This takes about a third of the work, so it waits for the next frame when that one has no step.
func _shine() -> void:
	_unlit = false
	# The newest air is the first of each pair.
	var m: Array = ["matter0", "matter2"] if _turn == 0 else ["matter2", "matter0"]
	var x: Array = ["aux0", "aux1"] if _turn == 0 else ["aux1", "aux0"]
	var half := Vector3i(ceili(dims.x / 8.0), ceili(dims.y / 8.0), ceili(dims.z / 8.0))
	if glows:
		_run("glow", _kept("gather", func() -> Array: return [_grid(), _look(1, m[0]), _look(2, x[0]), _image(3, "glow0")]), half, _ints(0))
	elif _glowed:
		rd.texture_clear(tex.glow0, Color(0, 0, 0, 0), 0, 1, 0, 1)
	if glows or _glowed:
		_run("lamps", _kept("lamps", func() -> Array: return [_grid(), _look(1, "glow0"), _buffer(2, _lamp_buf)]), Vector3i(4, 1, 3))
	for i in 4 if glows else 0:
		var from := "glow%d" % (i & 1)
		var to := "glow%d" % (1 - (i & 1))
		_run("glow", _kept("spread%d" % i, func() -> Array: return [_grid(), _look(1, from), _look(2, x[0]), _image(3, to)]), half, _ints([1, 2, 4, 1][i]))
	_each("light", _kept("light", func() -> Array: return [_grid(), _look(1, m[0]), _look(2, "glow0"), _look(3, "solid"), _image(4, "lit"), _bricks()]), _brick_go)
	if (glows or _glowed) and _asked <= 0 and on_lamps.is_valid():
		_asked = 1
		rd.buffer_get_data_async(_lamp_buf, func(b: PackedByteArray) -> void:
			_asked = 0
			on_lamps.call(b.to_float32_array()))
	_glowed = glows

# The same kernel over several small boxes. What follows each push block of `bytes` says how many groups it covers.
func _many(name: String, all: Array[PackedByteArray], bytes: int, uniforms: Array) -> void:
	var k := _kernel(name)
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, k[1])
	rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(k[0], 0, uniforms), 0)
	for s in all:
		var n := s.slice(bytes, bytes + 12).to_int32_array()
		rd.compute_list_set_push_constant(list, s.slice(0, bytes), bytes)
		rd.compute_list_dispatch(list, n[0], n[1], n[2])
		rd.compute_list_add_barrier(list)
	rd.compute_list_end()
	all.clear()

func _sparks() -> void:
	for t in throws:
		_run("spawn", [_buffer(0, _bit_buf)], Vector3i(ceili(t.decode_s32(4) / 64.0), 1, 1), t)
	throws.clear()
	if shown.is_valid():
		var vel := "vel%d" % _turn
		_run("fly", [_grid(), _buffer(1, _bit_buf), _buffer(2, shown), _look(3, vel), _look(4, "solid")], Vector3i(ceili(bits / 64.0), 1, 1), _ints(bits, 20))

func _march(depth: RID) -> void:
	var m := "matter%d" % (_turn * 2)
	var x := "aux%d" % _turn
	var d := RDUniform.new()
	d.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	d.binding = 6
	d.add_id(_point)
	d.add_id(depth)
	var a := RDUniform.new()
	a.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	a.binding = 7
	a.add_id(picture)
	var b := RDUniform.new()
	b.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	b.binding = 8
	b.add_id(picture_depth)
	_run("march", [_grid(), _look(1, m), _look(2, x), _look(3, "lit"), _look(4, "noise", _tile), _look(5, "vel%d" % _turn), d, a, b, _bricks(), _look(10, "busy")],
		Vector3i(ceili(picture_size.x / 8.0), ceili(picture_size.y / 8.0), 1))
