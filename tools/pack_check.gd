extends SceneTree
## Loads every character that comes with the app, the way the game does.
## godot --headless --main-pack <pack> -s tools/pack_check.gd, or --path . for the project.


func _initialize() -> void:
	var bad := 0
	for id: String in DirAccess.get_directories_at(Rig.PACKED.path_join("friends")):
		var c := Character.read(Rig.PACKED.path_join("friends").path_join(id))
		var rig := Rig.load_character(c) if c != null else null
		var ok := rig != null and rig.has_bare and Rig.last_error == ""
		print("%s %s (%s) %s" % ["ok   " if ok else "FAIL ", id, c.title if c != null else "?", Rig.last_error])
		bad += int(not ok)
		if rig != null:
			rig.free()
	# Your own body: single files, or one for each outfit in a folder.
	for folder: String in [Rig.PACKED, Rig.PACKED.path_join("player")]:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() != "glb":
				continue
			var own := Rig.open(folder.path_join(file))
			print("%s %s %s" % ["ok   " if own != null else "FAIL ", file, Rig.last_error])
			bad += int(own == null)
			if own != null:
				own.free()
	quit(bad)
