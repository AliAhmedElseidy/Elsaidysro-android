extends Node













const STATE: = "user://renderer.cfg"
const BOOT: = "user://render_boot.txt"
const AUTO: = "user://render_auto_compat.txt"
const REASON: = "user://render_reason.txt"
const OLD_OVERRIDE: = "user://renderer_override.cfg"
const OK_FRAMES: = 60
const MODES: = ["auto", "vulkan", "compatibility"]

static var instance: Node = null

var _f0: = 0

static func driver() -> String:
	return RenderingServer.get_current_rendering_driver_name()

static func is_vulkan() -> bool:
	return driver().begins_with("vulkan")

static func mode() -> String:
	var cf: = ConfigFile.new()
	cf.load(STATE)
	var m: = str(cf.get_value("render", "mode", "auto"))
	return m if MODES.has(m) else "auto"

static func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path).strip_edges() if FileAccess.file_exists(path) else ""

static func info() -> Dictionary:
	return {"driver": driver(), "method": RenderingServer.get_current_rendering_method(), 
		"adapter": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_video_adapter_api_version(), 
		"mode": mode(), "reason": "" if is_vulkan() else _read(REASON), "auto_fallback": FileAccess.file_exists(AUTO)}


static func label() -> String:
	return "Vulkan (Forward Mobile)" if is_vulkan() else "Compatibility (OpenGL ES 3)"



static func set_mode(m: String) -> void :
	if not MODES.has(m):
		return
	var cf: = ConfigFile.new()
	cf.load(STATE)
	cf.set_value("render", "mode", m)
	cf.save(STATE)
	if m == "auto":
		DirAccess.remove_absolute(AUTO)
	DirAccess.remove_absolute(BOOT)


static func pending_change() -> bool:
	var m: = mode()
	if m == "vulkan":
		return not is_vulkan()
	if m == "compatibility":
		return is_vulkan()
	return not is_vulkan() and not FileAccess.file_exists(AUTO) and _read(REASON).begins_with("chosen")

func _ready() -> void :
	instance = self
	print("JOBSRO renderer ", info())
	if FileAccess.file_exists(OLD_OVERRIDE):
		DirAccess.remove_absolute(OLD_OVERRIDE)
	if OS.get_name() != "Android" or not is_vulkan():
		set_process(false)
		return
	_f0 = Engine.get_frames_drawn()

func _process(_dt: float) -> void :
	if Engine.get_frames_drawn() - _f0 < OK_FRAMES:
		return
	set_process(false)
	DirAccess.remove_absolute(BOOT)
	print("JOBSRO renderer: Vulkan drew %d frames - start confirmed" % OK_FRAMES)
