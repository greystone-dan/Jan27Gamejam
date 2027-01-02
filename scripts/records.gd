extends RefCounted
# Which levels have been finished and how well, kept between runs.
const Levels := preload("res://scripts/levels.gd")

static var path := "user://records.json"
static var _best := {}
static var _read := false

static func _all() -> Dictionary:
	if not _read:
		_read = true
		if FileAccess.file_exists(path):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if data is Dictionary:
				for id in data:
					if data[id] is float or data[id] is int:
						_best[id] = float(data[id])
	return _best

# Fastest time on a level in seconds, or -1 if it has not been finished.
static func best(id: String) -> float:
	return float(_all().get(id, -1.0))

# Returns the time it beat, or -1 if there was none.
static func finish(id: String, seconds: float) -> float:
	var was := best(id)
	if was < 0.0 or seconds < was:
		_all()[id] = seconds
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(_best))
	return was

# The first level not yet finished after one that has been, or "" if there is nothing to carry on.
static func carry_on() -> String:
	var started := false
	for id: String in Levels.ORDER:
		if best(id) >= 0.0:
			started = true
		elif started:
			return id
	return ""

static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
