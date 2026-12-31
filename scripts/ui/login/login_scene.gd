extends Node











const ZONE: = "login_roc"
const FOV: = 60.0
const MUSIC: = "roc_bgm_total"

var main: Node = null
var active: = false
var _data: = {}
var _keys: Array = []
var _t0: = -1.0
var _smokes: Array = []
var _spawned: = {}
var _saved: = {}
var _layers_hidden: Array = []
var music_on: = false

func start(m: Node) -> void :
	main = m
	if main == null or active:
		return
	if _data.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/login_scene.json"))
		_data = j if j is Dictionary else {}
		_keys = _data.get("camera", {}).get("keys", []) if _data.get("camera") is Dictionary else []
	if _keys.is_empty():
		return
	active = true
	_t0 = -1.0
	_spawned.clear()
	var env = main.get("env_ctl")
	_saved = {"fov": main.cam.fov, "target": main.cam.target, "self_vis": main.self_ent.visible if main.get("self_ent") != null else true, 
		"time": float(env.override_time) if env != null else -1.0}
	if env != null:
		var _wt: float = float(_data.get("worldTime", 22)) if FileAccess.file_exists("res://zones/%s/heights.bin" % ZONE) else 15.5
		env.override_time = _wt / 24.0
		env.force_next()
	_layers_hidden.clear()
	for ch in main.get_children():
		if ch is CanvasLayer and ch.visible and ch != main.get("load_layer"):
			ch.visible = false
			_layers_hidden.append(ch)
	if main.get("self_ent") != null:
		main.self_ent.visible = false
	if FileAccess.file_exists("res://zones/%s/heights.bin" % ZONE):
		if str(main.get("zone_loaded")) != ZONE and main.has_method("_zone_begin"):
			main._zone_begin(ZONE, Callable(), true)
		music(true)
		_pose(0.0)
		set_process(true)
	else:
		print("JOBSRO login_scene: optional %s pack not installed - keeping %s background" % [ZONE, str(main.get("zone_loaded"))])
		music(true)
		set_process(false)
		if main.get("terrain") != null and main.get("cam") != null:
			var sx: = 9649.35
			var sz: = 1645.35
			var sy: float = float(main.terrain.height_at(sx, sz))
			main.cam.global_position = Vector3(sx + 28.0, sy + 20.0, -(sz + 32.0))
			main.cam.look_at(Vector3(sx, sy + 4.0, -sz), Vector3.UP)

func stop() -> void :
	if not active:
		return
	active = false
	set_process(false)
	for s in _smokes:
		if s[1] != null and s[1].has_method("stop"):
			s[1].stop()
		if is_instance_valid(s[0]):
			s[0].queue_free()
	_smokes.clear()
	_spawned.clear()
	if main == null:
		return
	var env = main.get("env_ctl")
	if env != null:
		env.override_time = float(_saved.get("time", -1.0))
		env.force_next()
	if main.get("cam") != null:
		main.cam.fov = float(_saved.get("fov", main.cam.fov))
		main.cam.target = _saved.get("target", main.get("self_ent"))
	for l in _layers_hidden:
		if is_instance_valid(l):
			l.visible = true
	_layers_hidden.clear()
	if main.get("self_ent") != null:
		main.self_ent.visible = bool(_saved.get("self_vis", true))


func music(on: bool) -> void :
	var au = main.get("audio") if main != null else null
	if au == null or on == music_on:
		return
	music_on = on
	if on:
		au._zone_at = float(Time.get_ticks_msec()) + 3600000.0
		au._music_switch(MUSIC)
	else:
		au._zone_at = 0.0
		au._set_idx = -2

func _zone_ok() -> bool:
	return main != null and str(main.get("zone_loaded")) == ZONE and main.get("terrain") != null\
	and main.get("_zsw") is Dictionary and (main._zsw as Dictionary).is_empty()

func _v3(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and a.size() >= 3 else Vector3.ZERO


func _sample(t: float, field: String) -> Vector3:
	var n: = _keys.size()
	if n == 1 or t <= float(_keys[0].t):
		return _v3(_keys[0].get(field))
	if t >= float(_keys[n - 1].t):
		return _v3(_keys[n - 1].get(field))
	var i: = 0
	while i < n - 2 and t > float(_keys[i + 1].t):
		i += 1
	var t0: = float(_keys[i].t)
	var t1: = float(_keys[i + 1].t)
	var u: = clampf((t - t0) / maxf(0.001, t1 - t0), 0.0, 1.0)
	var p0: = _v3(_keys[maxi(0, i - 1)].get(field))
	var p1: = _v3(_keys[i].get(field))
	var p2: = _v3(_keys[i + 1].get(field))
	var p3: = _v3(_keys[mini(n - 1, i + 2)].get(field))
	return 0.5 * ((2.0 * p1) + ( - p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + ( - p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u)

func _pose(t: float) -> void :
	var cam: Camera3D = main.cam
	cam.target = null
	cam.fov = FOV
	var eye: = _sample(t, "eyeGame")
	var tgt: = _sample(t, "targetGame")
	cam.global_position = Vector3(eye.x, eye.y, - eye.z)
	if tgt.distance_to(eye) > 0.01:
		cam.look_at(Vector3(tgt.x, tgt.y, - tgt.z), Vector3.UP)
	if main.get("self_ent") != null:
		main.self_ent.bx = tgt.x
		main.self_ent.bz = tgt.z

func _process(_dt: float) -> void :
	if not active:
		return
	if not _zone_ok():
		_pose(0.0)
		return
	var ll = main.get("load_layer")
	if ll != null and bool(ll.visible):
		ll.visible = false
	if _t0 < 0.0:
		_t0 = float(Time.get_ticks_msec())
	var t: = (float(Time.get_ticks_msec()) - _t0) / 1000.0
	_pose(t)
	var effs: Array = _data.get("effects", [])
	for i in effs.size():
		var e: Dictionary = effs[i]
		if _spawned.has(i) or t < float(e.get("atSecond", 0.0)):
			continue
		_spawned[i] = true
		var g: = _v3(e.get("game"))
		var a: = Node3D.new()
		main.add_child(a)
		a.global_position = Vector3(g.x, g.y, - g.z)
		var h = FxPlayer.play("res://assets/fx/" + str(e.get("fx", "effects/system/roc_smoke.json")), a, 
			{"loop": true, "scale_u": float(e.get("scaleRaw", 10.0)) / 10.0, "frame": FxPlayer.Frame.WORLD, 
			"post_rot": Vector3(0.0, deg_to_rad(float(e.get("yawDeg", 0.0))), 0.0)})
		_smokes.append([a, h])
