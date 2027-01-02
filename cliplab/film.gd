extends SceneTree
# Films the whole run, for tools/film/branch.ps1:
#   ... -Script res://film.gd -Folder cliplab -Name three-clips -Set "W=reel" -Width 1920 -Height 1080
func _initialize() -> void:
	OS.set_environment("W", "reel")
	change_scene_to_file("res://main.tscn")
