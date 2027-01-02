extends SpotLight3D
# The next thing to do stands in light: one pale gold beam from above that travels to wherever
# the current step points. The same colour on every level, so it can be learnt.
var game: Node

func _ready() -> void:
	light_color = Color(1.0, 0.9, 0.62)
	spot_range = 11.0
	spot_angle = 19.0
	spot_attenuation = 0.4
	spot_angle_attenuation = 1.2
	light_specular = 0.2
	light_volumetric_fog_energy = 2.4
	rotation.x = -PI / 2
	light_energy = 0.0

func _process(delta: float) -> void:
	var at: Vector2 = game.puzzle.goal_at() if game.puzzle else Vector2.INF
	var on := at.is_finite()
	if on:
		var over := Vector3(at.x, 7.0, at.y)
		position = over if light_energy < 0.1 else position.lerp(over, 1.0 - exp(-6.0 * delta))
	light_energy = move_toward(light_energy, 9.0 if on else 0.0, delta * 20.0)
	visible = light_energy > 0.0
