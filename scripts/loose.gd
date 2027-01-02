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

# Lying still it costs nothing: no script runs until something wakes it.
func _ready() -> void:
	sleeping_state_changed.connect(func() -> void:
		props.stir()
		set_physics_process(not sleeping or life < 900.0))

# Thrown away from a point, a bit upwards. `speed` is for something of 10 kg.
func shove(from: Vector3, speed: float) -> void:
	var to := global_position - from
	to.y = 0.0
	if to.length() < 0.05:
		to = Vector3(randf() - 0.5, 0, randf() - 0.5)
	knock(to.normalized() + Vector3.UP * randf_range(0.25, 0.6), speed)

func knock(way: Vector3, speed: float, off := Vector3.INF) -> void:
	var go := speed * pow(10.0 / mass, 0.45)
	sleeping = false
	linear_velocity = (linear_velocity * 0.3 + way * go).limit_length(26.0)
	# Struck off its middle, it spins.
	var turn := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * go * 0.8
	if off != Vector3.INF:
		turn += (off - global_position).cross(way) * go * 2.0
	angular_velocity = (angular_velocity + turn / maxf(r, 0.15) * 0.5).limit_length(22.0)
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
	_rest = _rest + delta if linear_velocity.length() < 0.22 and angular_velocity.length() < 0.7 else 0.0
	if _rest > 0.35 and collision_mask != 0:
		_rest = 0.0
		sleeping = true
		return
	hot -= delta
	_quiet -= delta
	# A knock shows as a sudden change of speed.
	var jolt := (linear_velocity - _was).length()
	_was = linear_velocity
	if jolt > 2.2 and _quiet <= 0.0:
		_quiet = 0.12
		props.sound(self, jolt)
	if global_position.y < -5.0:
		queue_free()
