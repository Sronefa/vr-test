@tool
extends EditorPlugin
## Puts house_browser.aar into the Android app.

var _export := Export.new()


func _enter_tree() -> void:
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)


class Export extends EditorExportPlugin:
	const AAR := "house_browser/house_browser.aar"

	func _get_name() -> String:
		return "HouseBrowser"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		if not FileAccess.file_exists("res://addons/" + AAR):
			push_warning("No %s, so the app has no browser. Run tools/build_browser.sh." % AAR)
			return []
		return [AAR]
