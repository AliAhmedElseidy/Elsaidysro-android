extends Node






const PATH: = "user://touch_log.txt"
const KEEP: = 4000
var main: Node
var lines: PackedStringArray = []
var _t: = 0.0
var on: = false

func set_on(v: bool) -> void :
	on = v
	set_process_input(v)
	set_process(v)
	if v:
		lines.append("# touchlog start %d dpi %d screen %s" % [Time.get_ticks_msec(), DisplayServer.screen_get_dpi(), str(DisplayServer.window_get_size())])

func _ready() -> void :
	set_process_input(on)
	set_process(on)

func _input(ev: InputEvent) -> void :
	var hud = main.get("hud") if main != null else null
	var joy: = "joy %d %.2f,%.2f" % [int(hud.get("_joy_idx")), hud.joy_vec.x, hud.joy_vec.y] if hud != null else "joy -"
	if ev is InputEventScreenTouch:
		if ev.pressed:
			p_diag(ev.position)
		lines.append("%d T i%d %s%s %.0f,%.0f %s" % [Time.get_ticks_msec(), ev.index, "DOWN" if ev.pressed else "UP", 
			" CANCEL" if ev.canceled else "", ev.position.x, ev.position.y, joy])
	elif ev is InputEventScreenDrag:
		lines.append("%d D i%d %.0f,%.0f r%.1f,%.1f %s" % [Time.get_ticks_msec(), ev.index, ev.position.x, ev.position.y, 
			ev.relative.x, ev.relative.y, joy])

func _process(dt: float) -> void :
	_t += dt
	if _t >= 2.0:
		_t = 0.0
		flush()

func flush() -> void :
	if lines.size() > KEEP:
		lines = lines.slice(lines.size() - KEEP)
	var f: = FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines))



func p_diag(pos: Vector2) -> void :
	var ur = load("res://scripts/ui/ui_root.gd").get("instance")
	var hud = main.get("hud") if main != null else null
	var out: PackedStringArray = []
	for c in get_tree().root.find_children("*", "Control", true, false):
		var ct: = c as Control
		if ct == null or not ct.is_visible_in_tree() or ct.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if not ct.get_global_rect().has_point(pos):
			continue
		var local: = ct.get_global_transform_with_canvas().affine_inverse() * pos
		out.append("%s[%s %s hit=%s]" % [str(ct.get_path()).right(60), ct.get_class(), "STOP" if ct.mouse_filter == Control.MOUSE_FILTER_STOP else "PASS", 
			str(ct._has_point(local)) if p_own_hit(ct) else "rect"])
	print("JOBSRO touchdiag %.0f,%.0f captures %s p23c %s | %s" % [pos.x, pos.y, str(ur.captures(pos)) if ur != null else "-", 
		str(hud.p23c_consumes(pos)) if hud != null and hud.has_method("p23c_consumes") else "-", " ".join(out)])

func p_own_hit(ct: Control) -> bool:
	var sc = ct.get_script()
	if sc == null:
		return false
	for mth in (sc as Script).get_script_method_list():
		if str(mth.name) == "_has_point":
			return true
	return false
