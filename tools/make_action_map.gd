extends SceneTree
## Rebuilds openxr_action_map.tres from the engine defaults, which include Pico 4.
## Run: godot --headless --path . -s tools/make_action_map.gd


func _init() -> void:
	var map := OpenXRActionMap.new()
	map.create_default_action_sets()
	print("saved: ", error_string(ResourceSaver.save(map, "res://openxr_action_map.tres")))
	quit()
