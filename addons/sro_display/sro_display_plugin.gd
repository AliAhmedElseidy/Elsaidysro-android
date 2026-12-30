@tool
extends EditorPlugin





var _export_plugin: EditorExportPlugin

func _enter_tree() -> void :
	_export_plugin = SroDisplayExport.new()
	add_export_plugin(_export_plugin)

func _exit_tree() -> void :
	remove_export_plugin(_export_plugin)
	_export_plugin = null


class SroDisplayExport extends EditorExportPlugin:
	const PLUGIN_NAME: = "SroDisplay"

	func _get_name() -> String:
		return PLUGIN_NAME

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_export_options(platform: EditorExportPlatform) -> Array[Dictionary]:
		return [
			{
				"option": {"name": "sro_display/enabled", "type": TYPE_BOOL}, 
				"default_value": false, 
			}, 
		]


	func _active() -> bool:
		var en = get_option("sro_display/enabled")
		var gradle = get_option("gradle_build/use_gradle_build")
		return en != null and bool(en) and gradle != null and bool(gradle)

	func _get_android_libraries(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if not _active():
			return PackedStringArray()

		if debug:
			return PackedStringArray(["sro_display/bin/debug/SroDisplay-debug.aar"])
		return PackedStringArray(["sro_display/bin/release/SroDisplay-release.aar"])




	func _get_android_manifest_application_element_contents(platform: EditorExportPlatform, debug: bool) -> String:
		var pkg = get_option("package/unique_name")
		if OS.get_environment("JOBSRO_PROFILEABLE") != "1" or pkg == null or not str(pkg).ends_with(".staging"):
			return ""
		print("[sro_display] staging export: profileable shell=true")
		return "<profileable android:shell=\"true\" />"
