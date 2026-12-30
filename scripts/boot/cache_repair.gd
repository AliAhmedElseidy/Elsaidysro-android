extends RefCounted










const DIRS: = ["user://vulkan", "user://shader_cache"]
const BLOCKER: = "user://vulkan"
const MARKER: = "user://repair_done.txt"

static func run(tree: SceneTree, restart: = true) -> void :
	ProjectSettings.set_setting("rendering/rendering_device/pipeline_cache/save_chunk_size_mb", 1000000000.0)
	var files: = 0
	for d in DIRS:
		files += _rm_tree(d)


	for i in 20:
		if not DirAccess.dir_exists_absolute(BLOCKER):
			break
		await tree.create_timer(0.1).timeout
		files += _rm_tree(BLOCKER)
	var fb: = FileAccess.open(BLOCKER, FileAccess.WRITE) if not DirAccess.dir_exists_absolute(BLOCKER) else null
	if fb != null:
		fb.store_string("repair")
		fb.close()
	else:
		print("JOBSRO repair: user://vulkan could not be replaced - the cache files are gone, the engine may save a new one")
	var fm: = FileAccess.open(MARKER, FileAccess.WRITE)
	if fm != null:
		fm.store_string(Time.get_datetime_string_from_system())
		fm.close()
	print("JOBSRO repair: %d cache files cleared - restarting" % files)
	var b = tree.root.get_node_or_null("Bench")
	if b != null and b.has_method("p20zf_crumb"):
		b.p20zf_crumb("EXIT repair restart")
	await tree.create_timer(0.3).timeout
	if not restart:
		return
	if OS.get_name() == "Android" and Engine.has_singleton("SroDisplay"):
		Engine.get_singleton("SroDisplay").relaunch()
		return
	if OS.get_name() == "Windows" and b != null and b.has_method("p20k_exit"):
		b.p20k_exit(true)
		return
	tree.quit()


static func boot_fixup() -> bool:
	if FileAccess.file_exists(BLOCKER) and not DirAccess.dir_exists_absolute(BLOCKER):
		DirAccess.remove_absolute(BLOCKER)
	if not DirAccess.dir_exists_absolute(BLOCKER):
		DirAccess.make_dir_recursive_absolute(BLOCKER)
	return FileAccess.file_exists(MARKER)

static func take_notice() -> bool:
	if not FileAccess.file_exists(MARKER):
		return false
	DirAccess.remove_absolute(MARKER)
	return true

static func _rm_tree(p: String) -> int:
	var n: = 0
	var d: = DirAccess.open(p)
	if d == null:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
		return 0
	for f in d.get_files():
		if DirAccess.remove_absolute(p.path_join(f)) == OK:
			n += 1
	for sd in d.get_directories():
		n += _rm_tree(p.path_join(sd))
	DirAccess.remove_absolute(p)
	return n
