extends SceneTree
class_name JobsroTree













const SHELL: = 5
const MOUNT: = "user://packs/mount5.json"




const BAKED5: = ["s5r0001-cea5c2d49119bcf69e9767840d2ae82413c2921af821fea4e999f3170769e1a1.pck", 
	"s5p0002-b95feca711815685e60baefa583a0052d2335f1cac3be3199191a8fef74f2030.pck", 
	"s5p0003-7274277263014f84bc18c133cb757325e5d900ce08c5e62973109b2a86e5aec4.pck", 
	"s5p0004-bce589c72e827424a92a1e1ee76e2bd4ced85036ecdea4e0ad78586f2bb00736.pck", 
	"s5p0005-2ea9a2833754f176622f23c064bea2e0c112532da67993665346f4686006dd5e.pck"]



const LITE_SHELL: = 6
const LITE_MOUNT: = "user://packs/mount6.json"

func _init() -> void :
	var lite: = OS.has_feature("lite")
	var mount_file: = LITE_MOUNT if lite else MOUNT
	if lite:
		_p6_native()
	Engine.set_meta(&"jobsro_shell", LITE_SHELL if lite else SHELL)
	Engine.set_meta(&"jobsro_baked5", [] if lite else BAKED5)
	var mounted: PackedStringArray = []
	var todo: PackedStringArray = []
	var fails: = 0
	if FileAccess.file_exists(mount_file):
		var v = JSON.parse_string(FileAccess.get_file_as_string(mount_file))
		if v is Array:
			for e in v:
				if not (e is Dictionary):
					continue
				var path: = "user://packs/" + str(e.get("file", ""))
				if str(e.get("file", "")) == "" or not FileAccess.file_exists(path):
					fails += 1
					continue
				var f: = FileAccess.open(path, FileAccess.READ)
				if f == null or f.get_length() != int(e.get("size", -1)):
					fails += 1
					continue
				f.close()
				todo.append(path)


	var t0: = Time.get_ticks_usec()
	var batch: = ClassDB.class_has_method("ProjectSettings", "load_resource_packs")
	if batch and not todo.is_empty():
		var glob: = PackedStringArray()
		for p in todo:
			glob.append(ProjectSettings.globalize_path(p))
		var got: PackedStringArray = ProjectSettings.call("load_resource_packs", glob, true)
		for i in todo.size():
			if glob[i] in got:
				mounted.append(todo[i])
			else:
				fails += 1
	else:
		for p in todo:
			if ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(p), true):
				mounted.append(p)
			else:
				fails += 1
	Engine.set_meta(&"jobsro_early_tree", true)
	Engine.set_meta(&"jobsro_early_packs", mounted)
	print("JOBSRO early mount: %d pack(s) before the autoloads%s in %d ms (%s)" % [mounted.size(), (", %d missing / bad" % fails) if fails > 0 else "", 
		(Time.get_ticks_usec() - t0) / 1000, "one refresh" if batch else "per pack"])




func _p6_native() -> void :
	var src: = "res://native/efpnative.android.arm64.so.bin"
	if not (OS.get_name() == "Android" and OS.has_feature("arm64")) or not FileAccess.file_exists(src):
		return
	var data: = FileAccess.get_file_as_bytes(src)
	if data.is_empty():
		return
	var hc: = HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(data)
	var sha: = hc.finish().hex_encode()
	DirAccess.make_dir_recursive_absolute("user://native")
	var lib: = "user://native/apk_efpnative_%s.so" % sha.substr(0, 12)
	var have: = FileAccess.open(lib, FileAccess.READ)
	var size_ok: = have != null and have.get_length() == data.size()
	if have != null:
		have.close()
	if not size_ok:
		var fw: = FileAccess.open(lib, FileAccess.WRITE)
		if fw == null:
			return
		fw.store_buffer(data)
		fw.close()
	Engine.set_meta(&"jobsro_apk_native", {"path": lib, "sha": sha})
