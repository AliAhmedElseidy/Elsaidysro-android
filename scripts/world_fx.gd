extends Node

















const DATA: = "res://data/jangan_ambient.json"
const PER_EFP: = "res://data/jangan_ambient_perefp.json"
const TOWN_LIFE: = "res://data/town_life.json"
const MatFix: = preload("res://scripts/matfix.gd")
const CELL: = 64.0
const WATER_SHOW_U: = 450.0

var main: Node
var on: = false
var active: = false
var zone: = ""
var limits: = {}
var att: Array = []
var add: Array = []
var uvs: = {}
var parts: = {}

var _ax: = PackedFloat32Array()
var _az: = PackedFloat32Array()
var _grid: = {}
var _root: Node3D = null
var _fx_on: = {}
var _hpool: Array = []
var _tick_acc: = 0.0
var _plan_at: = Vector2(INF, INF)
var _plan_ms: = 0
var _night: = false

var _req: = {}
var _water: Array = []
var _water_nodes: Array = []
var _water_near: = false
var st: = {"fx": 0, "particles": 0, "night": false, "statics": 0, "water_mats": 0, "tick_us": 0}

func setup(m: Node) -> void :
	main = m
	var t = JSON.parse_string(FileAccess.get_file_as_string(TOWN_LIFE)) if FileAccess.file_exists(TOWN_LIFE) else null
	limits = t.get("limits", {}) if t is Dictionary else {}
	set_process(false)

func set_enabled(v: bool) -> void :
	on = v
	_refresh()

func zone_loaded(zid: String) -> void :
	_refresh()
	_p22e_drop_optional()

func zone_released() -> void :
	_deactivate()

func _zone_dir() -> String:
	if main == null or not main.has_method("_zone_def"):
		return ""
	var zl = main.get("zone_loaded")
	var d = main._zone_def(str(zl)) if zl != null else {}
	return str(d.get("dir", "")).trim_suffix("/").get_file() if d is Dictionary else ""

func _refresh() -> void :
	var d: = _zone_dir()
	if d != zone:
		if active:
			_deactivate()
		_load_zone(d)
	var want: = (on or zone == "zealot_hideout" or zone == "sook_ctf" or zone == "battle_arena_random" or zone == "kalia_hideout" or zone == "arena_score_8") and not att.is_empty()
	if want and not active:
		_activate()
	elif not want and active:
		_deactivate()

func _activate() -> void :
	active = true
	_root = Node3D.new()
	_root.name = "WorldFx"
	main.add_child(_root)
	_plan_at = Vector2(INF, INF)
	_tick_acc = INF
	_town_life_fx(false)
	for e in add:
		var k: = str(e.modelKey)
		if not _req.has(k):
			var path: = "res://assets/static/%s.glb" % k
			if ResourceLoader.exists(path):
				ResourceLoader.load_threaded_request(path)
				_req[k] = path
	set_process(true)

func _deactivate() -> void :
	for i in _fx_on.keys():
		_release(i)
	for h in _hpool:
		if is_instance_valid(h):
			(h as Node).queue_free()
	_hpool.clear()
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_water.clear()
	_water_nodes.clear()
	_req.clear()
	active = false
	_town_life_fx(true)
	_unhook_existing()
	st.fx = 0;st.particles = 0;st.statics = 0;st.water_mats = 0
	set_process(false)


func _town_life_fx(allow: bool) -> void :
	var tl = main.get("town_life") if main != null else null
	if tl != null and "p_wfx_off" in tl:
		tl.p_wfx_off = not allow
		tl._plan_dirty = true

func _process(dt: float) -> void :
	var t0: = Time.get_ticks_usec()
	if not _req.is_empty():
		_poll_loads()
	_tick_acc += dt
	if _tick_acc >= float(limits.get("tick_s", 0.25)):
		_tick_acc = 0.0
		_tick()
		st.tick_us = Time.get_ticks_usec() - t0
	if _water_near:
		var t: = Time.get_ticks_msec() / 1000.0
		for w in _water:
			var m: BaseMaterial3D = w[0]
			m.uv1_offset = Vector3(fposmod(float(w[2]) * t, 1.0) if w.size() > 2 else 0.0, fposmod(float(w[1]) * t, 1.0), 0.0)
	Bench.padd("worldfx", Time.get_ticks_usec() - t0)

func _tick() -> void :
	var cam: = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null or _root == null:
		return
	var p: = cam.global_position
	var f: = Vector2(p.x, - p.z)
	var env = SroEnvController.current
	var night: bool = env != null and (env.p296_is_night() if env.p296_on else (env.s.size() > 5 and float(env.s[5]) > 0.0))
	if not _hook_todo.is_empty():
		_hook_existing()
	_water_near = not _hooked.is_empty()
	for n in _water_nodes:
		var np: Vector3 = (n as Node3D).global_position
		if Vector2(np.x - p.x, np.z - p.z).length_squared() < WATER_SHOW_U * WATER_SHOW_U:
			_water_near = true
			break
	var now: = Time.get_ticks_msec()
	if night == _night and f.distance_squared_to(_plan_at) < 36.0 and now - _plan_ms < 1000:
		return
	_night = night
	st.night = night
	_plan_at = f
	_plan_ms = now
	_plan(f.x, f.y, night)

func _plan(fx: float, fz: float, night: bool) -> void :
	var r: = float(limits.get("fx_radius_u", 80.0))
	var margin: = float(limits.get("keep_margin", 1.15))
	var m2: = margin * margin
	var cand: Array = []
	for gz in range(floori((fz - r * margin) / CELL), floori((fz + r * margin) / CELL) + 1):
		for gx in range(floori((fx - r * margin) / CELL), floori((fx + r * margin) / CELL) + 1):
			var g = _grid.get(Vector2i(gx, gz))
			if g == null:
				continue
			var allow: Dictionary = _p119_allow()
			for i in g:
				if bool(att[i].get("night", false)) and not night:
					continue
				if not allow.is_empty() and not allow.has(str(att[i].get("block", ""))):
					continue
				var dx: = _ax[i] - fx
				var dz: = _az[i] - fz
				var d2: = dx * dx + dz * dz
				var act: = _fx_on.has(i)
				if d2 >= r * r * (m2 if act else 1.0):
					continue
				cand.append(Vector2(d2 / (m2 if act else 1.0), i))
	cand.sort()
	var want: = {}
	var n: = 0
	var pp: = 0
	var nmax: = int(limits.get("fx_max", 10))
	var pmax: = int(limits.get("fx_particles_max", 240))
	for v in cand:
		var i: = int(v.y)
		var c: = int(parts.get(str(att[i].fx), 0))
		if n + 1 > nmax or pp + c > pmax:
			continue
		want[i] = c
		n += 1
		pp += c
	for i in _fx_on.keys():
		if not want.has(i):
			_release(i)
	var fnew: = 0
	for i in want:
		if not _fx_on.has(i):
			if fnew >= int(limits.get("fx_new_per_tick", 1)):
				_plan_ms = 0
				break
			_attach(i, int(want[i]))
			fnew += 1
	var ne: = 0
	var np: = 0
	for i in _fx_on:
		ne += 1
		np += int(_fx_on[i].parts)
	st.fx = ne
	st.particles = np

func _attach(i: int, c: int) -> void :
	var a: Dictionary = att[i]
	var h: Node3D = _hpool.pop_back() if not _hpool.is_empty() else null
	if h == null or not is_instance_valid(h):
		h = Node3D.new()
		_root.add_child(h)
	var rb: = Basis(Vector3.UP, PI - float(a.get("rotY", 0.0)))
	var rr = a.get("recordRotation")
	if rr is Array and rr.size() >= 3:
		rb = rb * Basis(Vector3.UP, - float(rr[1]))
	h.transform = Transform3D(rb, Vector3(float(a.pos[0]), float(a.pos[1]), - float(a.pos[2])))
	var hd = FxPlayer.play("fx/" + str(a.fx), h, {"loop": true, "duration_ms": float(limits.get("fx_duration_ms", 4000.0)), 
		"frame": FxPlayer.Frame.WORLD})
	_fx_on[i] = {"holder": h, "h": hd, "parts": c}

func _release(i: int) -> void :
	var o: Dictionary = _fx_on[i]
	_fx_on.erase(i)
	if o.h != null and o.h.is_alive():
		o.h.stop()
	if is_instance_valid(o.holder):
		_hpool.append(o.holder)


func _poll_loads() -> void :
	for k in _req.keys():
		var path: String = _req[k]
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var ps = ResourceLoader.load_threaded_get(path)
		_req.erase(k)
		if ps is PackedScene and _root != null:
			_place_model(k, ps)
		return

func _place_model(k: String, ps: PackedScene) -> void :
	var terrain = main.get("terrain")
	var mats: = {}
	for e in add:
		if str(e.modelKey) != k:
			continue
		var n: Node3D = ps.instantiate()
		MatFix.apply(n, 0.9)
		load("res://scripts/statics.gd").p219_apply_node(n, str(k))
		var s: Array = e.get("scale", [1, 1, 1])
		var x: = float(e.x)
		var z: = float(e.z)
		var y: float = (terrain.height_at(x, z) if terrain != null else 0.0) + float(e.get("yOffset", 0.0))
		n.transform = Transform3D(Basis(Vector3.UP, PI - float(e.get("rotY", 0.0))).scaled(Vector3(s[0], s[1], s[2])), Vector3(x, y, - z))
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var gi: = mi as MeshInstance3D
			gi.visibility_range_end = WATER_SHOW_U
			for row in uvs.get(k, []):
				if str(row.get("glbMesh", "")) != str(gi.name) or gi.mesh == null:
					continue
				for si in gi.mesh.get_surface_count():
					var key: = "%s|%d" % [gi.name, si]
					if not mats.has(key):
						var om = gi.mesh.surface_get_material(si)
						if not (om is BaseMaterial3D):
							continue
						var nm: BaseMaterial3D = om.duplicate()
						var dk = row.get("diffuseKeys", [])
						if dk is Array and not dk.is_empty() and (dk[0] as Array).size() >= 5 and not nm.has_meta("p219_rule"):
							nm.albedo_color = nm.albedo_color * Color(float(dk[0][1]), float(dk[0][2]), float(dk[0][3]), float(dk[0][4]))
						mats[key] = nm
						_water.append([nm, float(row.get("vPerSecond", 0.0)), float(row.get("uPerSecond_extra", 0.0))])
					gi.set_surface_override_material(si, mats[key])
		_root.add_child(n)
		_water_nodes.append(n)
		st.statics += 1
	st.water_mats = _water.size()

func stats() -> Dictionary:
	var s: = st.duplicate()
	s.merge({"on": on, "active": active, "zone": zone, "attachments": att.size(), "statics_add": add.size(), "loading": _req.size()}, true)
	return s


func dev(a: PackedStringArray) -> void :
	if a.size() > 1 and a[1] in ["on", "off"]:
		set_enabled(a[1] == "on")
	print("JOBSRO worldfx ", JSON.stringify(stats()))





const LM_DATA: = "res://data/jangan_lightmap_statics.json"
var lm_on: = false
var lm_count: = 0

func set_lightmaps(_v: bool) -> void :
	lm_on = false

func _lm_refresh() -> void :
	var sn = main.get("statics") if main != null else null
	if sn == null or not is_instance_valid(sn) or not sn.has_method("p_lm_apply"):
		return
	var map: = {}
	var j = JSON.parse_string(FileAccess.get_file_as_string(_lm_path())) if lm_on and FileAccess.file_exists(_lm_path()) else null
	if j is Dictionary and str(j.get("zone", "")) == _zone_dir():
		var ents: Array = sn._entries
		for e in j.get("entries", []):
			var i: = int(e.get("static", -1))
			if i >= 0 and i < ents.size() and str(ents[i].get("modelKey", "")) == str(e.get("modelKey", "")):
				map[i] = str(e.get("lmModel", ""))
	lm_count = map.size()
	sn.p_lm_apply(map)
	print("JOBSRO lightmaps %s: %d entries" % ["on" if lm_on else "off", lm_count])






const OPT_DIR: = "user://optional/"
var _lm_http: HTTPRequest = null
var _lm_opt: = {}

func _lm_have() -> bool:
	var j = JSON.parse_string(FileAccess.get_file_as_string(_lm_path())) if FileAccess.file_exists(_lm_path()) else null
	var e = (j.get("entries", []) as Array)[0] if j is Dictionary and not (j.get("entries", []) as Array).is_empty() else null
	return e == null or ResourceLoader.exists("res://assets/static/%s.glb" % str(e.get("lmModel", "")))

func _lm_fetch() -> void :
	if _lm_http != null:
		return
	var man = JSON.parse_string(FileAccess.get_file_as_string("user://packs/current.json")) if FileAccess.file_exists("user://packs/current.json") else null
	var o = man.get("optional", {}).get(_lm_id()) if man is Dictionary and man.get("optional") is Dictionary else null
	if not (o is Dictionary) or str(o.get("file", "")).contains("/") or str(o.get("file", "")) == "":
		print("JOBSRO lightmaps: the manifest has no optional %s pack" % _lm_id())
		return
	_lm_opt = o
	DirAccess.make_dir_recursive_absolute(OPT_DIR)
	var path: = OPT_DIR + str(o.file)
	if _lm_ok(path):
		_lm_mount(path)
		return
	for f in DirAccess.get_files_at(OPT_DIR):
		if f.begins_with("o-" + _lm_id()) and not f.begins_with(str(o.file)):
			DirAccess.remove_absolute(OPT_DIR + f)
	_lm_http = HTTPRequest.new()
	_lm_http.download_file = path + ".part"
	_lm_http.timeout = 900.0
	_lm_http.use_threads = true
	add_child(_lm_http)
	_lm_http.request_completed.connect(_lm_done.bind(path))
	var url: = str(man.get("base", "")) + str(o.file)
	print("JOBSRO lightmaps: downloading the optional pack %s (%d MB)" % [str(o.file), int(float(o.get("size", 0)) / 1048576.0)])
	if _lm_http.request(url) != OK:
		_lm_http.queue_free()
		_lm_http = null

func _lm_done(result: int, code: int, _h, _b, path: String) -> void :
	_lm_http.queue_free()
	_lm_http = null
	var part: = path + ".part"
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or FileAccess.get_sha256(part).to_lower() != str(_lm_opt.get("sha256", "")).to_lower():
		print("JOBSRO lightmaps: optional pack download failed (result %d http %d)" % [result, code])
		DirAccess.remove_absolute(part)
		return
	DirAccess.rename_absolute(part, path)
	var m: = FileAccess.open(path + ".ok", FileAccess.WRITE)
	if m:
		m.store_string(str(_lm_opt.get("sha256", "")).to_lower())
	_lm_mount(path)

func _lm_ok(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var mk: = path + ".ok"
	if FileAccess.file_exists(mk) and FileAccess.get_file_as_string(mk).strip_edges() == str(_lm_opt.get("sha256", "")).to_lower():
		return true
	return FileAccess.get_sha256(path).to_lower() == str(_lm_opt.get("sha256", "")).to_lower()

func _lm_mount(path: String) -> void :
	var ok: = ProjectSettings.load_resource_pack(path, true)
	print("JOBSRO lightmaps: optional pack mounted %s" % str(ok))
	if ok and lm_on:
		_lm_refresh()





var _hook_todo: Array = []
var _hooked: Array = []

func _lm_path() -> String:
	return "res://data/%s_lightmap_statics.json" % zone

func _lm_id() -> String:
	return "%s_lm" % zone

func _load_zone(d: String) -> void :
	zone = d
	att = []
	add = []
	uvs = {}
	parts = {}
	_grid = {}
	var path: = "res://data/%s_ambient.json" % d
	var j = JSON.parse_string(FileAccess.get_file_as_string(path)) if d != "" and FileAccess.file_exists(path) else null
	if p119_base.is_empty():
		p119_base = limits.duplicate()
	limits = p119_base
	if j is Dictionary:
		att = j.get("attachments", [])
		add = j.get("statics_add", [])
		uvs = j.get("uv_scroll", {})
		if j.get("limits") is Dictionary:
			limits = p119_base.merged(j.limits, true)
	var pp: = "res://data/%s_ambient_perefp.json" % d
	var p = JSON.parse_string(FileAccess.get_file_as_string(pp)) if d != "" and FileAccess.file_exists(pp) else null
	if p is Dictionary:
		for k in p.get("perEfp", {}):
			parts[k] = int(p.perEfp[k].get("liveParticlesEach", 0))
	_ax.resize(att.size())
	_az.resize(att.size())
	for i in att.size():
		var a: Dictionary = att[i]
		_ax[i] = float(a.pos[0])
		_az[i] = float(a.pos[2])
		var g: = Vector2i(floori(_ax[i] / CELL), floori(_az[i] / CELL))
		if not _grid.has(g):
			_grid[g] = PackedInt32Array()
		_grid[g].append(i)
	_hook_todo.clear()
	var added: = {}
	for e in add:
		added[str(e.modelKey)] = true
	for k in uvs:
		if not added.has(k):
			_hook_todo.append(k)


func _hook_existing() -> void :
	var sn = main.get("statics") if main != null else null
	if sn == null or not is_instance_valid(sn):
		return
	for k in _hook_todo.duplicate():
		var ki: int = (sn._keys as PackedStringArray).find(str(k))
		if ki < 0:
			_hook_todo.erase(k)
			continue
		if int(sn._kstate[ki]) != 2:
			continue
		_hook_todo.erase(k)
		var ps: PackedScene = sn._kscene[ki]
		if ps == null:
			continue
		var tmp: Node = ps.instantiate()
		for mi in tmp.find_children("*", "MeshInstance3D", true, false):
			var gi: = mi as MeshInstance3D
			for row in uvs.get(k, []):
				if str(row.get("glbMesh", "")) != str(gi.name) or gi.mesh == null:
					continue
				for si in gi.mesh.get_surface_count():
					var m = gi.mesh.surface_get_material(si)
					if not (m is BaseMaterial3D):
						continue
					var dk = row.get("diffuseKeys", [])
					var orig: Color = (m as BaseMaterial3D).albedo_color
					if dk is Array and not dk.is_empty() and (dk[0] as Array).size() >= 5 and not m.has_meta("p219_rule"):
						(m as BaseMaterial3D).albedo_color = orig * Color(float(dk[0][1]), float(dk[0][2]), float(dk[0][3]), float(dk[0][4]))
					_hooked.append([m, float(row.get("vPerSecond", 0.0)), orig, (m as BaseMaterial3D).uv1_offset])
					_water.append([m, float(row.get("vPerSecond", 0.0)), float(row.get("uPerSecond_extra", 0.0))])
		tmp.free()
	st.water_mats = _water.size()

func _unhook_existing() -> void :
	for h in _hooked:
		var m: BaseMaterial3D = h[0]
		if is_instance_valid(m):
			m.albedo_color = h[2]
			m.uv1_offset = h[3]
	_hooked.clear()
	var d: = {}
	for k in uvs:
		d[k] = true
	_hook_todo.clear()
	for e in add:
		d.erase(str(e.modelKey))
	for k in d:
		_hook_todo.append(k)




var _p22e_dropped: = false

func _p22e_drop_optional() -> void :
	if _p22e_dropped:
		return
	_p22e_dropped = true
	var d: = DirAccess.open(OPT_DIR)
	if d == null:
		return
	var n: = 0
	for f in d.get_files():
		if f.begins_with("o-") and "_lm" in f:
			d.remove(f)
			n += 1
	if n > 0:
		print("JOBSRO p22e: %d cached lightmap pack files deleted" % n)


var p119_base: = {}

func _p119_allow() -> Dictionary:
	var sn = main.get("statics") if main != null else null
	if sn != null and is_instance_valid(sn) and "p117_allow" in sn:
		return sn.p117_allow
	return {}
