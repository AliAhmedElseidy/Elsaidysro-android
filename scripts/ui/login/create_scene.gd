extends Node










const POINTS: = {"chinese": ["charsel_create_ch", Vector3(9648.06, 7.5, 1796.74)], 
	"european": ["charsel_create_eu", Vector3(-16077.75, 21.0, 3963.0)]}
const YAW0: = 0.390955
const YAW_PER_MS: = 1.0 / 30000.0
const FOV: = 60.0

var main: Node = null
var active: = false
var race: = "chinese"
var _t0: = 0.0
var _saved: = {}
var _layers_hidden: Array = []

func start(m: Node, r: String) -> void :
	main = m
	if main == null:
		return
	if not active:
		active = true
		_t0 = float(Time.get_ticks_msec())
		_saved = {"fov": main.cam.fov, "target": main.cam.target, "self_vis": main.self_ent.visible if main.get("self_ent") != null else true}
		_layers_hidden.clear()
		for ch in main.get_children():
			if ch is CanvasLayer and ch.visible and ch != main.get("load_layer"):
				ch.visible = false
				_layers_hidden.append(ch)
		if main.get("self_ent") != null:
			main.self_ent.visible = false
		set_process(true)
	set_race(r)

func set_race(r: String) -> void :
	race = r if POINTS.has(r) else "chinese"
	if not active:
		return
	var zid: String = POINTS[race][0]
	if str(main.get("zone_loaded")) != zid and main.has_method("_zone_begin"):
		main._zone_begin(zid, Callable(), true)
	_pose()

func stop() -> void :
	if not active:
		return
	active = false
	_was_ready = false
	set_process(false)
	if main == null:
		return
	main.cam.fov = float(_saved.get("fov", main.cam.fov))
	main.cam.target = _saved.get("target", main.get("self_ent"))
	for l in _layers_hidden:
		if is_instance_valid(l):
			l.visible = true
	_layers_hidden.clear()
	if main.get("self_ent") != null:
		main.self_ent.visible = bool(_saved.get("self_vis", true))

func ready_() -> bool:
	return active and main != null and str(main.get("zone_loaded")) == str(POINTS[race][0]) and main.get("terrain") != null\
	and main.get("_zsw") is Dictionary and (main._zsw as Dictionary).is_empty()

func _pose() -> void :
	var p: Vector3 = POINTS[race][1]
	var y: = YAW0 + (float(Time.get_ticks_msec()) - _t0) * YAW_PER_MS
	var fwd: = Vector3(sin(y), 0.0, cos(y))
	var cam: Camera3D = main.cam
	cam.target = null
	cam.fov = FOV
	cam.global_position = Vector3(p.x, p.y, - p.z)
	cam.look_at(Vector3(p.x + fwd.x, p.y, - (p.z + fwd.z)), Vector3.UP)
	if main.get("self_ent") != null:
		main.self_ent.bx = p.x
		main.self_ent.bz = p.z

func _process(_dt: float) -> void :
	if active:
		_pose()
		var r: = ready_()
		if r != _was_ready:
			_was_ready = r
			if r and main.get("load_layer") != null:
				main.load_layer.visible = false
			if screen != null and is_instance_valid(screen) and screen.has_method("redraw"):
				screen.redraw()

var screen: Node = null
var _was_ready: = false
