extends RefCounted












const KEEP_PREFIX: = ["login", "autologin", "session", "switching", "server", "render", "updater", "display", 
	"p20zf_", "blackbox", "touch_log"]
const SET_ASIDE: = ["settings.cfg", "macro_run.json"]
const SET_ASIDE_PREFIX: = ["macro_full_", "macro_p20p_", "mm_cbar_"]

static func run() -> String:
	var bench = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("/root/Bench") if Engine.get_main_loop() is SceneTree else null

	var prev: = "user://blackbox_prev.log" if (bench != null and bench.get("_bb") != null) else "user://blackbox.log"
	if not FileAccess.file_exists(prev):
		return ""
	var why: = died_entering_world(FileAccess.get_file_as_string(prev))
	if why == "":
		return ""


	var ev: = FileAccess.get_md5(prev)
	if ev != "" and FileAccess.file_exists(P_DONE) and FileAccess.get_file_as_string(P_DONE).strip_edges() == ev:
		return ""
	var done: Array = []
	if bench != null and bench.has_method("p20zf_crumb"):
		bench.p20zf_crumb("SAFE RESET start: %s" % why)
	for d in ["user://vulkan", "user://shader_cache", "user://optional"]:
		if DirAccess.dir_exists_absolute(d):
			if d == "user://optional":
				_rm_tree(d)
			else:
				_rm_files(d)
			done.append(d.get_file())
	for f in DirAccess.get_files_at("user://"):
		if f.ends_with(".bad"):
			continue
		var hit: = SET_ASIDE.has(f)
		for p in SET_ASIDE_PREFIX:
			if f.begins_with(p):
				hit = true
		if hit:
			DirAccess.remove_absolute("user://" + f + ".bad")
			DirAccess.rename_absolute("user://" + f, "user://" + f + ".bad")
			done.append(f)
	if ev != "":
		var mf: = FileAccess.open(P_DONE, FileAccess.WRITE)
		if mf != null:
			mf.store_string(ev)
	var msg: = "SAFE RESET %s: %s" % [why, ", ".join(PackedStringArray(done))]
	print("JOBSRO p24b ", msg)
	if bench != null and bench.has_method("p20zf_crumb"):
		bench.p20zf_crumb(msg)
	return msg


static func died_entering_world(text: String) -> String:
	var last_world: = -1
	var last_ready: = -1
	var last_real: = ""
	var crash: = false
	var last_any: = ""
	var i: = 0
	for ln in text.split("\n", false):
		var at: = ln.find("CRUMB ")
		if at < 0:
			continue
		var c: = ln.substr(at + 6)
		var cut: = c.find(" frames=")
		c = (c.left(cut) if cut >= 0 else c).strip_edges()
		i += 1
		last_any = c
		if c.begins_with("world ready") or c.begins_with("zone ready"):
			last_ready = i
		elif c.begins_with("world ") and not c.begins_with("world frame"):
			last_world = i
		elif c == "ENGINE CRASH":
			crash = true
		if c == "PAUSED" or c == "RESUMED" or c.begins_with("LOW MEMORY") or c.begins_with("TRIM") or c.begins_with("OS MEMORY") or c == "ENGINE CRASH":
			continue
		last_real = c
	if last_any == "PAUSED":
		return ""
	if last_real.begins_with("EXIT") or last_real.begins_with("UPDATE") or last_real.begins_with("SAFE RESET"):
		return ""
	if last_world > 0 and last_world > last_ready:
		return "died entering the world" + (" (engine crash)" if crash else "")
	return ""

static func _rm_tree(path: String) -> void :
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + f)
	for d in DirAccess.get_directories_at(path):
		_rm_tree(path + "/" + d)
	DirAccess.remove_absolute(path)


const P_DONE: = "user://p24b_last.txt"

static func _rm_files(path: String) -> void :
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + f)
	for d in DirAccess.get_directories_at(path):
		_rm_files(path + "/" + d)
