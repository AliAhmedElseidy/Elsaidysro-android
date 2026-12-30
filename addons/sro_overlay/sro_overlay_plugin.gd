@tool
extends EditorPlugin




var _export_plugin: EditorExportPlugin

func _enter_tree() -> void :
	_export_plugin = SroOverlayExport.new()
	add_export_plugin(_export_plugin)

func _exit_tree() -> void :
	remove_export_plugin(_export_plugin)
	_export_plugin = null


class SroOverlayExport extends EditorExportPlugin:
	const PLUGIN_NAME: = "SroOverlay"
	const WEBKIT: = "androidx.webkit:webkit:1.11.0"

	func _get_name() -> String:
		return PLUGIN_NAME

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_export_options(platform: EditorExportPlatform) -> Array[Dictionary]:
		return [
			{
				"option": {"name": "sro_overlay/enabled", "type": TYPE_BOOL}, 
				"default_value": true, 
			}, 
			{
				"option": {"name": "sro_overlay/autoload", "type": TYPE_BOOL}, 
				"default_value": true, 
			}, 
		]



	func _active() -> bool:
		var en = get_option("sro_overlay/enabled")
		var gradle = get_option("gradle_build/use_gradle_build")
		return (en == null or bool(en)) and gradle != null and bool(gradle)

	func _get_android_libraries(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if not _active():
			return PackedStringArray()

		if debug:
			return PackedStringArray(["sro_overlay/bin/debug/SroOverlay-debug.aar"])
		return PackedStringArray(["sro_overlay/bin/release/SroOverlay-release.aar"])

	func _get_android_dependencies(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if not _active():
			return PackedStringArray()
		return PackedStringArray([WEBKIT])

	func _get_android_manifest_application_element_contents(platform: EditorExportPlatform, debug: bool) -> String:
		if not _active():
			return ""
		var auto = get_option("sro_overlay/autoload")
		var on: = auto == null or bool(auto)
		return "<meta-data android:name=\"com.jobsro.overlay.AUTOLOAD\" android:value=\"%s\" />\n" % ("true" if on else "false")
