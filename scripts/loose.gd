extends RigidBody3D
# One loose object: a crate, a drum, a lump of concrete. props.gd makes and minds them.
var kind := ""
var r := 0.3                     # about how wide it is, half across
var high := 0.5
var hp := INF
var props: Node3D
var life := INF                  # rubble goes in the end
var hot := 0.0                   # seconds left in which it hurts whoever it flies into
var struck: Array = []
var rider: Node3D                # a robot part that goes where this goes
var _was := Vector3.ZERO
var _quiet := 0.0
var _rest := 0.0
var _drag := 0.0
var thin := 0.3                  # radius of a round one: it may turn fast and still hardly move
var _mark := Vector3.ZERO        # where it was a moment ago
var _since := 0.0

# Lying still it costs nothing: no script runs until something wakes it.
func _ready() -> void:
	sleeping_state_changed.connect(func() -> void:
		props.stir()
		set_physics_process(not sleeping or life < 900.0 or kind == "part"))

# Setting `sleeping` by hand tells nobody, so these do.
func wake() -> void:
	if sleeping or not is_physics_processing():
		sleeping = false
		_was = linear_velocity
		_rest = 0.0
		set_physics_process(true)
		props.stir()

func _settle() -> void:
	_rest = 0.0
	sleeping = true
	set_physics_process(life < 900.0 or kind == "part")
	props.stir()

# Thrown away from a point, a bit upwards. `speed` is for something of 10 kg.
func shove(from: Vector3, speed: float) -> void:
	var to := global_position - from
	to.y = 0.0
	if to.length() < 0.05:
		to = Vector3(randf() - 0.5, 0, randf() - 0.5)
	knock(to.normalized() + Vector3.UP * randf_range(0.25, 0.6), speed)

func knock(way: Vector3, speed: float, off := Vector3.INF) -> void:
	var go := speed * pow(10.0 / mass, 0.45)
	wake()
	linear_velocity = (linear_velocity * 0.3 + way * go).limit_length(26.0)
	# Struck off its middle, it spins.
	var turn := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * go * 0.8
	if off != Vector3.INF:
		turn += (off - global_position).cross(way) * go * 2.0
	angular_velocity = (angular_velocity + turn / maxf(r, 0.15) * 0.5).limit_length(22.0)
	# The knock itself is heard here. Only what it then runs into can break it.
	_was = linear_velocity
	if go > 2.2 and _quiet <= 0.0:
		_quiet = 0.12
		props.sound(self, go)
	if speed > 5.0:
		hot = 1.2
		struck = []
		if not self in props._hot:
			props._hot.append(self)

func _physics_process(delta: float) -> void:
	life -= delta
	if life < 1.0:
		if life <= 0.0:
			queue_free()
			return
		for c in get_children():
			if c is MeshInstance3D:
				c.scale = Vector3.ONE * maxf(0.02, life)
	if kind == "part":
		if not is_instance_valid(rider) or rider.is_queued_for_deletion():
			queue_free()
			return
		rider.global_transform = global_transform
		if rider.fade > float(props.T.v.scrap_time):
			# Its time is up: it sinks through the floor.
			collision_mask = 0
			sleeping = false
			linear_velocity = Vector3(0, -0.35, 0)
			return
	if sleeping:
		_was = Vector3.ZERO
		return
	# The engine is slow to call a wobbling thing still.
	_rest = _rest + delta if linear_velocity.length() < 0.22 and angular_velocity.length() < maxf(0.7, 0.22 / thin) else 0.0
	# Or it only rocks on the spot, or creeps.
	_since += delta
	if _since > 0.8:
		_since = 0.0
		if global_position.distance_to(_mark) < 0.12 and linear_velocity.length() < 0.5:
			_rest = 1.0
		_mark = global_position
	if _rest > 0.35 and collision_mask != 0:
		_settle()
		return
	hot -= delta
	_quiet -= delta
	# A knock shows as a sudden change of speed.
	var jolt := (linear_velocity - _was).length()
	var fell := minf(_was.y, 0.0)
	_was = linear_velocity
	if jolt > 2.2 and _quiet <= 0.0:
		_quiet = 0.12
		props.sound(self, jolt)
		if fell < -3.0 and linear_velocity.y > fell * 0.5:
			props.land(self, -fell)
		if jolt > 7.0:
			props.hurt(self, (jolt - 7.0) * 6.0, linear_velocity.normalized())
			if is_queued_for_deletion():
				return
	_drag -= delta
	if _drag <= 0.0 and life > 1.0 and absf(linear_velocity.y) < 1.2 and global_position.y < maxf(r, high * 0.5) + 0.05:
		_drag = 0.05
		props.slide(self)
	if global_position.y < -5.0:
		queue_free()
