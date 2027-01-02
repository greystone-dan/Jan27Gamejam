# Checks when a slow machine lowers the smoke quality: between blasts, never in the middle of one.
#   godot --headless --path . --script tools/effects/slow.gd
extends SceneTree

class Slow extends "res://scripts/wind.gd":
	var drops: Array = []
	func _process(_d: float) -> void:
		pass
	func set_quality(q: int) -> void:
		quality = q
		_until = -1.0      # as the real one does: the air is clean again
		drops.append(clock)

func _initialize() -> void:
	Engine.max_fps = 20

# Plays `long` seconds with a blast at each of these times. Returns when the quality dropped.
func _play(blasts: Array, long: float) -> Array:
	var w := Slow.new()
	w.quality = 2
	while w.clock < long:
		w.clock += 0.05
		for b: float in blasts:
			if w.clock >= b and w.clock < b + 0.6:
				w._until = w.clock + w.LINGER
		w._keep_up(0.05)
	var out := w.drops
	w.free()
	return out

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() < 2500:
		return false
	var fps := Engine.get_frames_per_second()
	var one := _play([1.0], 12.0)
	var many := _play([1.0, 4.0, 7.0, 10.0, 13.0, 16.0], 16.0)
	var calm := _play([], 30.0)
	print("at %d FPS. one blast at 1 s: %s. a blast every 3 s: %s. nothing burning: %s" % [fps, one, many, calm])
	var good: bool = fps < 50.0 and one.size() == 1 and one[0] > 6.0 and many.size() == 1 and many[0] > 12.0 and calm.is_empty()
	print("SLOW PASS" if good else "SLOW FAIL")
	return true
