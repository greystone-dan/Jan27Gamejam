# Loads every script and scene in a project. Run through tools/check.sh.
extends SceneTree

var count := 0
var bad := 0

func _initialize() -> void:
	_walk("res://")
	print("CHECKED %d scripts and scenes" % count)
	quit(1 if bad > 0 else 0)

func _walk(dir: String) -> void:
	for sub in DirAccess.get_directories_at(dir):
		var path := dir.path_join(sub)
		# Hidden folders, add-ons and projects nested inside this one are not ours to check.
		if sub.begins_with(".") or sub == "addons" or FileAccess.file_exists(path.path_join("project.godot")) \
				or FileAccess.file_exists(path.path_join(".gdignore")):
			continue
		_walk(path)
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file)
		if file.ends_with(".gd"):
			count += 1
			var script := load(path) as GDScript
			if script == null or not script.can_instantiate() and not script.is_abstract():
				_fail("%s does not compile" % path)
		elif file.ends_with(".tscn"):
			count += 1
			_check_scene(path)

# Godot silently drops a misspelled property in a scene file, so compare the file with the built nodes.
func _check_scene(path: String) -> void:
	var scene := load(path) as PackedScene
	if scene == null:
		_fail("%s does not load" % path)
		return
	var node := scene.instantiate()
	if node == null:
		_fail("%s does not instantiate" % path)
		return
	var state := scene.get_state()
	for i in state.get_node_count():
		var child := node.get_node_or_null(state.get_node_path(i))
		if child == null:
			continue  # Godot itself warns about a missing parent.
		var known := {"script": true}
		for property in child.get_property_list():
			known[property.name] = true
		for j in state.get_node_property_count(i):
			var name := String(state.get_node_property_name(i, j))
			if not known.has(name) and not name.begins_with("metadata/"):
				_fail("%s: node %s has no property '%s'" % [path, state.get_node_path(i), name])
	node.free()

func _fail(message: String) -> void:
	bad += 1
	printerr("ERROR: " + message)
