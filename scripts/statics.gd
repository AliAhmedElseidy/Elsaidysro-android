extends Node3D
const MatFix: = preload("res://scripts/matfix.gd")
const StreamProf: = preload("res://scripts/stream_prof.gd")


















const GRID: = 128.0
const FOCUS_STEP: = 32.0
const CAM_REACH: = 40.0
const LEAD: = 48.0
const KEEP_HYST: = 24.0
const BUDGET_US: = 1200
const POOL_CAP: = 48
const PER_FRAME: = 40
const MAX_LOADS: = 3



var terrain: Node3D
var view_radius: = 450.0
var stream_async: = true
var stream_trim: = true
var _entries: Array = []
var _ex: = PackedFloat64Array()
var _ez: = PackedFloat64Array()
var _ekey: = PackedInt32Array()
var _escale: = PackedFloat32Array()
var _keys: = PackedStringArray()
var _kstate: = PackedByteArray()
var _kscene: Array = []
var _krad: = PackedFloat32Array()
var _kpool: Array = []
var _grid: = {}
var _live: = {}
var _loading: = {}
var _load_q: Array = []
var _wait: = {}
var _nwait: = 0
var _last_focus: = Vector2(INF, INF)
var _far_seen: = -1.0
var _reach_used: = CAM_REACH
var _todo_dirty: = false
var missing: = {}

func load_zone(dir: String, t: Node3D) -> void :
	terrain = t
	var cf: = ConfigFile.new()
	if cf.load("user://settings.cfg") == OK:
		stream_async = bool(cf.get_value("perf", "stream_async", stream_async))
		stream_trim = bool(cf.get_value("perf", "stream_trim", stream_trim))




	if DisplayServer.get_name() == "headless":
		stream_async = false
	var _sp: = dir + "/statics.json"
	if not FileAccess.file_exists(_sp):
		push_warning("statics: missing " + _sp)
		_entries = []
		return
	var _parsed = JSON.parse_string(FileAccess.get_file_as_string(_sp))
	_entries = _parsed if _parsed is Array else []
	var n: = _entries.size()
	_ex.resize(n);_ez.resize(n);_ekey.resize(n);_escale.resize(n)
	var kidx: = {}
	for i in n:
		var e: Dictionary = _entries[i]
		_ex[i] = e.x
		_ez[i] = e.z
		var key: String = e.modelKey
		if not kidx.has(key):
			kidx[key] = _keys.size()
			_keys.append(key)
		_ekey[i] = kidx[key]
		var s: Array = e.get("scale", [1, 1, 1])
		_escale[i] = maxf(absf(float(s[0])), absf(float(s[2])))
		var g: = Vector2i(floori(float(e.x) / GRID), floori(float(e.z) / GRID))
		if not _grid.has(g):
			_grid[g] = PackedInt32Array()
		_grid[g].append(i)
	var nk: = _keys.size()
	_kstate.resize(nk)
	_kscene.resize(nk)
	_krad.resize(nk)
	_kpool.resize(nk)
	for k in nk:
		_kpool[k] = []

func pending() -> int:
	return _todo.size() + _drop.size() + _nwait + (1 if _scanning else 0)

var _todo: Array = []
var _drop: Array = []

func _cam_state(fx: float, fz: float) -> Array:
	var vp: = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp else null
	if cam == null:
		return [INF, CAM_REACH]
	var p: = cam.global_position
	return [cam.far, maxf(CAM_REACH, Vector2(p.x - fx, - p.z - fz).length())]

func update_focus(x: float, z: float) -> void :
	var moved: = Vector2(x, z).distance_to(_last_focus) >= FOCUS_STEP
	if not moved and stream_trim:
		var cs: = _cam_state(x, z)
		moved = cs[0] != _far_seen or cs[1] > _reach_used
	if not moved:
		return
	var _tf: = Time.get_ticks_usec()
	_update_focus_real(x, z)
	StreamProf.add("s.focus", Time.get_ticks_usec() - _tf)


var _bound_base: = INF
func _limit(i: int) -> float:
	var r: float = _krad[_ekey[i]]
	return minf(view_radius, _bound_base + r * _escale[i])

func _update_focus_real(x: float, z: float) -> void :
	_last_focus = Vector2(x, z)
	_bound_base = INF
	if stream_trim:
		var cs: = _cam_state(x, z)
		_far_seen = cs[0]
		_reach_used = cs[1] + 8.0
		_bound_base = _far_seen + _reach_used + FOCUS_STEP + LEAD
	var r2: = view_radius * view_radius

	_drop.clear()
	_scan_live = _live.keys()
	_scan_li = 0


	_scan_cells.clear()
	_scan_add.clear()
	var g0: = Vector2i(floori((x - view_radius) / GRID), floori((z - view_radius) / GRID))
	var g1: = Vector2i(floori((x + view_radius) / GRID), floori((z + view_radius) / GRID))
	var cells: Array = []
	for gz in range(g0.y, g1.y + 1):
		for gx in range(g0.x, g1.x + 1):
			var g: = Vector2i(gx, gz)
			if not _grid.has(g):
				continue
			var nx: = clampf(x, gx * GRID, (gx + 1) * GRID) - x
			var nz: = clampf(z, gz * GRID, (gz + 1) * GRID) - z
			var n2: = nx * nx + nz * nz
			if n2 < r2:
				cells.append(Vector3(n2, gx, gz))
	cells.sort()
	for c in cells:
		_scan_cells.append(Vector2i(int(c.y), int(c.z)))
	_scan_ci = 0
	_scan_ei = 0
	_scanning = true
	if not stream_async:
		_scan_step(1 << 62)

var _scan_cells: Array = []
var _scan_ci: = 0
var _scan_ei: = 0
var _scan_add: Array = []
var _scan_live: Array = []
var _scan_li: = 0
var _scanning: = false


func _scan_step(until_us: int) -> void :
	var x: = _last_focus.x
	var z: = _last_focus.y
	var r2: = view_radius * view_radius
	while _scan_li < _scan_live.size():
		var i: int = _scan_live[_scan_li]
		_scan_li += 1
		if not _live.has(i):
			continue
		var dx: float = _ex[i] - x
		var dz: float = _ez[i] - z
		var d2: = dx * dx + dz * dz
		if d2 >= r2:
			_drop.append(i)
		elif _bound_base < INF and _kstate[_ekey[i]] == 2:
			var lim: = minf(view_radius, _bound_base + KEEP_HYST + _krad[_ekey[i]] * _escale[i])
			if d2 >= lim * lim:
				_drop.append(i)
		if (_scan_li & 63) == 0 and Time.get_ticks_usec() >= until_us:
			return
	while _scan_ci < _scan_cells.size():
		var cellv: PackedInt32Array = _grid[_scan_cells[_scan_ci]]
		var n: = cellv.size()
		while _scan_ei < n:
			var i: int = cellv[_scan_ei]
			_scan_ei += 1
			if (_scan_ei & 31) == 0 and Time.get_ticks_usec() >= until_us:
				_scan_ei -= 1
				return
			if _live.has(i):
				continue
			var dx: float = _ex[i] - x
			var dz: float = _ez[i] - z
			var d2: = dx * dx + dz * dz
			if d2 >= r2:
				continue
			var k: = _ekey[i]
			var st: = _kstate[k]
			if st == 3:
				continue
			if st == 2 and _bound_base < INF:
				var lim: = _limit(i)
				if d2 >= lim * lim:
					continue
			_scan_add.append(Vector2(d2, i))
		_scan_ci += 1
		_scan_ei = 0
		if Time.get_ticks_usec() >= until_us:
			return
	_scanning = false
	_scan_live = []
	_scan_add.sort()
	_todo = _scan_add.map( func(v): return int(v.y))
	_scan_add = []
	if stream_async:

		for k in _load_q:
			_kstate[k] = 0
		_load_q.clear()
		for i in _todo:
			if _kstate[_ekey[i]] == 0:
				_request(_ekey[i])

	_wait.clear()
	_nwait = 0
	_todo_dirty = false

func _model_path(k: int) -> String:
	return "res://assets/static/%s.glb" % _keys[k]

func _request(k: int) -> void :
	if not ResourceLoader.exists(_model_path(k)):
		_kstate[k] = 3
		missing[_keys[k]] = true
		return
	if stream_async:
		_kstate[k] = 1
		_load_q.append(k)
	else:
		var ps: PackedScene = load(_model_path(k))
		var n: Node3D = ps.instantiate() if ps else null
		if n:
			MatFix.apply(n, 0.9)
			p219_apply_node(n, _model_path(k).get_file().get_basename())
		_ready_model(k, ps, n, _hradius(n) if n else INF)







static var _keep: Array = []
static var _keep_mx: = Mutex.new()






static var _keep_sig: = {}

static func _sig(mat: Material) -> String:
	var s: = PackedStringArray()
	for pr in mat.get_property_list():
		if (int(pr.usage) & PROPERTY_USAGE_STORAGE) and (int(pr.type) == TYPE_INT or int(pr.type) == TYPE_BOOL):
			s.append(str(mat.get(pr.name)))
	return ",".join(s)

static func keep_key(mat: BaseMaterial3D) -> void :
	var sig: = _sig(mat)
	_keep_mx.lock()
	var have: = _keep_sig.has(sig)
	_keep_sig[sig] = true
	_keep_mx.unlock()
	if have:
		return
	var keep: BaseMaterial3D = mat.duplicate()
	for t in BaseMaterial3D.TEXTURE_MAX:
		keep.set_texture(t, null)
	keep.get_rid()
	_keep_mx.lock()
	_keep.append(keep)
	_keep_mx.unlock()








static func _wfix(ps: PackedScene, out: Array) -> void :
	if ps == null:
		return
	var n: Node3D = ps.instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: = mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat: = m.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:




				keep_key(mat)
				mat.metallic = 0.0
				mat.metallic_specular = 0.5
				p324_reg(mat, ps.resource_path.get_file().get_basename(), String(m.name), (m.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_TEX_UV2) != 0)
				if p301_no_spec:
					mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				if p304_on and (m.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_TEX_UV2) != 0:
					p304_lightmap(mat, ps.resource_path.get_file().get_basename(), String(m.name), out[3] if out.size() > 3 else {})
				mat.roughness = 0.9
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				p219_rule(mat, ps.resource_path.get_file().get_basename(), String(m.name))
				var p219r = p219_replace(mat, ps.resource_path.get_file().get_basename(), String(m.name))
				if p219r != null:
					m.mesh.surface_set_material(i, p219r)
				if ps.resource_path.contains("/event/arena/") and mat.ao_texture == null and mat.resource_name.to_lower().contains("cloth"):
					mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					mat.disable_fog = true
				if mat.resource_name.ends_with("_lm") and mat.ao_texture != null:
					var shell: = p123_shell(mat, ps.resource_path)
					if shell != null:
						m.mesh.surface_set_material(i, shell)
					else:
						_p_lm_mat(mat)
				mat.get_rid()
				keep_key(mat)
	out[0] = ps
	out[1] = n
	out[2] = _hradius(n)


func _ready_model(k: int, ps: PackedScene, n: Node3D, rad: float) -> void :
	if ps == null or n == null:
		_kstate[k] = 3
		missing[_keys[k]] = true
		return
	_kscene[k] = ps
	_kstate[k] = 2
	_krad[k] = rad
	n.visible = false
	add_child(n)
	(_kpool[k] as Array).append(n)

static func _hradius(root: Node3D) -> float:
	var r: = 0.0
	for c in root.find_children("*", "VisualInstance3D", true, false):
		var mi: = c as MeshInstance3D
		if mi == null or mi.skin != null:
			return INF
		if mi.mesh == null:
			continue
		var t: = mi.transform
		var p: = mi.get_parent()
		while p != null and p != root:
			if p is Node3D:
				t = (p as Node3D).transform * t
			p = p.get_parent()
		var ab: = t * mi.get_aabb()
		for j in 8:
			var e: = ab.get_endpoint(j)
			r = maxf(r, Vector2(e.x, e.z).length())
	if not root.find_children("*", "Skeleton3D", true, false).is_empty():
		return INF
	return r





static var _drain: Array = []

func _exit_tree() -> void :
	for k in _loading:
		var j: Array = _loading[k]
		_drain.append([int(j[0]), j[1], _model_path(k)])
		if int(j[0]) < 0 and j.size() > 2:
			for lp in j[2]:
				_drain.append([-1, [null], str(lp)])
	_loading.clear()




static func draining(path: String) -> bool:
	for d in _drain:
		if str(d[2]) == path:
			return true
	return false

static func drain_step() -> void :
	if _drain.is_empty():
		return
	var keep: Array = []
	for d in _drain:
		if int(d[0]) < 0:
			if ResourceLoader.load_threaded_get_status(d[2]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				keep.append(d)
				continue
			ResourceLoader.load_threaded_get(d[2])
		else:
			if not WorkerThreadPool.is_task_completed(d[0]):
				keep.append(d)
				continue
			WorkerThreadPool.wait_for_task_completion(d[0])
		var n = d[1][1] if (d[1] as Array).size() > 1 else null
		if n is Node and not (n as Node).is_inside_tree():
			(n as Node).free()
		d[1][0] = null
	_drain = keep

func _process(_dt: float) -> void :
	var _t0: = Time.get_ticks_usec()
	_process_real(_dt)
	Bench.padd("statics", Time.get_ticks_usec() - _t0)

func _burst() -> int:
	var p: = get_parent()
	return 8 if p != null and p.get("_loading") == true else 1

func _process_real(_dt: float) -> void :
	drain_step()
	if not stream_async:
		_process_sync()
		return
	var t0: = Time.get_ticks_usec()
	var budget: = BUDGET_US * _burst()

	if _scanning:
		_scan_step(t0 + budget / 2)
		StreamProf.add("s.scan", Time.get_ticks_usec() - t0)

	var deferred: Array = []
	while _loading.size() < MAX_LOADS and not _load_q.is_empty():
		var k: int = _load_q.pop_front()
		var lps: = p_lm_paths(_keys[k])
		if draining(_model_path(k)) or lps.any( func(x): return draining(x)):
			deferred.append(k)
			continue
		var out: = [null, null, INF, {}]
		ResourceLoader.load_threaded_request(_model_path(k))
		for lp in lps:
			ResourceLoader.load_threaded_request(lp, "", false, ResourceLoader.CACHE_MODE_IGNORE)
		_loading[k] = [-1, out, lps]
	_load_q.append_array(deferred)
	if not _loading.is_empty():
		var ready: Array = []
		for k in _loading:
			var j: Array = _loading[k]
			if int(j[0]) < 0:
				var p: = _model_path(k)
				var stt: = ResourceLoader.load_threaded_get_status(p)
				if stt != ResourceLoader.THREAD_LOAD_IN_PROGRESS and not p_lm_got(j):
					continue
				if stt == ResourceLoader.THREAD_LOAD_LOADED:
					j[0] = WorkerThreadPool.add_task(_wfix.bind(ResourceLoader.load_threaded_get(p) as PackedScene, j[1]), true, "static model")
				elif stt != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					j[0] = WorkerThreadPool.add_task(_wfix.bind(ResourceLoader.load_threaded_get(p) as PackedScene, j[1]), true, "static model")
			elif WorkerThreadPool.is_task_completed(j[0]):
				ready.append(k)
		StreamProf.add("s.poll", Time.get_ticks_usec() - t0)
		for k in ready:
			var t1: = Time.get_ticks_usec()
			var j: Array = _loading[k]
			_loading.erase(k)
			WorkerThreadPool.wait_for_task_completion(j[0])
			var out: Array = j[1]
			_ready_model(k, out[0], out[1], out[2])
			if _wait.has(k):
				var w: Array = _wait[k]
				_nwait -= w.size()
				_wait.erase(k)
				if _kstate[k] == 2:
					_todo.append_array(w)
					_todo_dirty = true
			StreamProf.add("s.ready", Time.get_ticks_usec() - t1)
			if Time.get_ticks_usec() - t0 >= budget:
				break

	if not _drop.is_empty():
		var t2: = Time.get_ticks_usec()
		while not _drop.is_empty():
			var i: int = _drop.pop_back()
			var n: Node3D = _live.get(i)
			if n == null:
				continue
			_live.erase(i)
			p_live_ver += 1
			var pool: Array = _kpool[_ekey[i]]
			if pool.size() < POOL_CAP:
				n.visible = false
				pool.append(n)
			else:
				n.queue_free()
			if Time.get_ticks_usec() - t0 >= budget:
				break
		StreamProf.add("s.drop", Time.get_ticks_usec() - t2)

	if not _todo.is_empty():
		var t3: = Time.get_ticks_usec()
		if _todo_dirty:
			_todo_dirty = false
			var fx: = _last_focus.x
			var fz: = _last_focus.y
			var ex: = _ex
			var ez: = _ez
			_todo.sort_custom( func(a, b):
				return (ex[a] - fx) * (ex[a] - fx) + (ez[a] - fz) * (ez[a] - fz) < (ex[b] - fx) * (ex[b] - fx) + (ez[b] - fz) * (ez[b] - fz))
		var did: = 0
		while not _todo.is_empty():
			if did > 0 and Time.get_ticks_usec() - t0 >= budget:
				break
			var i: int = _todo.pop_front()
			if _live.has(i):
				continue
			var k: = _ekey[i]
			if _kstate[k] == 0:
				_request(k)
			if _kstate[k] == 1:
				if not _wait.has(k):
					_wait[k] = []
				_wait[k].append(i)
				_nwait += 1
				continue
			if _kstate[k] != 2:
				continue
			if _bound_base < INF:
				var dx: float = _ex[i] - _last_focus.x
				var dz: float = _ez[i] - _last_focus.y
				var lim: = _limit(i)
				if dx * dx + dz * dz >= lim * lim:
					continue
			_instance(i, k)
			did += 1
		StreamProf.add("s.add", Time.get_ticks_usec() - t3)

func _place(n: Node3D, i: int) -> void :
	var e: Dictionary = _entries[i]
	var s: Array = e.get("scale", [1, 1, 1])
	var y: float = terrain.height_at(e.x, e.z) + float(e.get("yOffset", 0.0))
	n.transform = Transform3D(
		Basis(Vector3.UP, PI - float(e.get("rotY", 0.0))).scaled(Vector3(s[0], s[1], s[2])), 
		Vector3(e.x, y, - e.z))

func _instance(i: int, k: int) -> void :
	var pool: Array = _kpool[k]
	var n: Node3D
	if not pool.is_empty():
		n = pool.pop_back()
		_place(n, i)
		n.visible = true
	else:
		n = (_kscene[k] as PackedScene).instantiate()
		if not stream_async:
			MatFix.apply(n, 0.9)
		_place(n, i)
		add_child(n)
	_live[i] = n
	p_live_ver += 1
	if not p117_allow.is_empty() and not p117_allow.has(str((_entries[i] as Dictionary).get("block", ""))):
		n.visible = false


func _process_sync() -> void :
	var budget: = PER_FRAME
	while budget > 0 and not _drop.is_empty():
		var i: int = _drop.pop_back()
		if _live.has(i):
			var _t1: = Time.get_ticks_usec()
			_live[i].queue_free()
			_live.erase(i)
			p_live_ver += 1
			StreamProf.add("s.drop", Time.get_ticks_usec() - _t1)
		budget -= 1
	while budget > 0 and not _todo.is_empty():
		var i: int = _todo.pop_front()
		budget -= 1
		if _live.has(i):
			continue
		var k: = _ekey[i]
		var _t1: = Time.get_ticks_usec()
		if _kstate[k] == 0:
			_request(k)
		StreamProf.add("s.load", Time.get_ticks_usec() - _t1)
		if _kstate[k] != 2:
			continue
		var _t2: = Time.get_ticks_usec()
		_instance(i, k)
		StreamProf.add("s.add", Time.get_ticks_usec() - _t2)





static func _p_lm_mat(mat: BaseMaterial3D) -> void :
	mat.detail_enabled = true
	mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	mat.detail_albedo = mat.ao_texture
	mat.ao_enabled = false


	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	if p119_lm_gain != 1.0:
		mat.albedo_color = Color(p119_lm_gain, p119_lm_gain, p119_lm_gain, mat.albedo_color.a)

var p_lm: = {}



func p_lm_apply(map: Dictionary) -> void :
	var dirty: = {}
	for i in p_lm.keys():
		if not map.has(i):
			_p_lm_set(int(i), int(p_lm[i]))
			p_lm.erase(i)
			dirty[i] = true
	for i in map:
		var e: int = int(i)
		if e < 0 or e >= _entries.size():
			continue
		var k: = _keys.find(str(map[i]))
		if k < 0:
			k = _keys.size()
			_keys.append(str(map[i]))
			_kstate.append(0)
			_kscene.append(null)
			_krad.append(0.0)
			_kpool.append([])
		if _ekey[e] != k:
			if not p_lm.has(e):
				p_lm[e] = _ekey[e]
			_p_lm_set(e, k)
			dirty[e] = true
	for k in _keys.size():
		if not _keys[k].ends_with("_lm") or _kstate[k] != 2:
			continue
		var used: = false
		for e in p_lm:
			if _ekey[e] == k:
				used = true
				break
		if not used:
			for n in _kpool[k]:
				if is_instance_valid(n):
					(n as Node).queue_free()
			_kpool[k] = []
			_kscene[k] = null
			_kstate[k] = 0
	if not dirty.is_empty() and is_finite(_last_focus.x):
		_update_focus_real(_last_focus.x, _last_focus.y)

func _p_lm_set(e: int, k: int) -> void :
	_ekey[e] = k
	if _live.has(e):
		var n = _live[e]
		_live.erase(e)
		p_live_ver += 1
		if is_instance_valid(n):
			(n as Node).queue_free()




var p117_allow: = {}

func p117_set_allow(allow: Dictionary) -> void :
	p117_allow = allow
	for i in _live:
		var n: Node3D = _live[i]
		if is_instance_valid(n):
			n.visible = allow.is_empty() or allow.has(str((_entries[i] as Dictionary).get("block", "")))

static var p119_lm_gain: = 2.0





static var p123_lift: = 0.25
static var _p123_shaders: = {}
static var _p123_mats: Array = []
static var _p123_mx: = Mutex.new()

static func _p123_shader(cull: bool, scissor: bool) -> Shader:
	var key: = "%s%s" % [cull, scissor]
	if _p123_shaders.has(key):
		return _p123_shaders[key]
	var sh: = Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, fog_disabled, %s;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lm_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float gain = 2.0;
uniform float lift = 0.35;
uniform float cutoff = 0.5;
uniform vec3 tint = vec3(1.0);
void fragment() {
	vec4 t = texture(albedo_tex, UV);
	vec3 lm = texture(lm_tex, UV2).rgb;
	lm = lm + lift * tint * (vec3(1.0) - lm);
	ALBEDO = t.rgb * lm * gain;
	%s
}
""" %["cull_back" if cull else "cull_disabled", "ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = cutoff;" if scissor else ""]
	_p123_shaders[key] = sh
	return sh


const P123_TINT: = {"hide01": Color(0.565, 1.0, 0.92), "hide02": Color(0.54, 0.9, 1.0), "hide03": Color(0.74, 0.715, 1.0), 
	"hide_center": Color(0.72, 1.0, 0.97)}

static func p123_shell(mat: BaseMaterial3D, res_path: = "") -> ShaderMaterial:
	if mat.albedo_texture == null:
		return null
	var scissor: = mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var sook: = res_path.contains("/event/sook/")
	if res_path.contains("/event/kalia/"):
		return p411_shell(mat)
	var sm: = ShaderMaterial.new()
	_p123_mx.lock()
	sm.shader = _p123_shader(mat.cull_mode == BaseMaterial3D.CULL_BACK, scissor)
	if sook:
		_p_sook_mats.append(weakref(sm))
	else:
		_p123_mats.append(weakref(sm))
	_p123_mx.unlock()
	sm.resource_name = mat.resource_name
	sm.set_shader_parameter("albedo_tex", mat.albedo_texture)
	sm.set_shader_parameter("lm_tex", mat.ao_texture)
	sm.set_shader_parameter("gain", p_sook_gain if sook else p119_lm_gain)
	sm.set_shader_parameter("lift", p_sook_lift if sook else p123_lift)
	sm.set_shader_parameter("cutoff", mat.alpha_scissor_threshold)
	var tint: = Color.WHITE
	var f: = res_path.get_file()
	for kk in P123_TINT:
		if f.begins_with(kk):
			tint = P123_TINT[kk]
	sm.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	return sm

static func p123_set_lift(k: float) -> void :
	p123_lift = k
	_p123_mx.lock()
	var keep: Array = []
	for w in _p123_mats:
		var sm = w.get_ref()
		if sm != null:
			sm.set_shader_parameter("lift", k)
			keep.append(w)
	_p123_mats = keep
	_p123_mx.unlock()








static var p_sook_lift: = 0.0
static var p_sook_gain: = 4.59
static var _p_sook_mats: Array = []

static func p_sook_set(k: float, gain: float) -> void :
	_p123_mx.lock()
	var changed: = p_sook_lift != k or p_sook_gain != gain
	p_sook_lift = k
	p_sook_gain = gain
	var keep: Array = []
	for w in _p_sook_mats:
		var sm = w.get_ref()
		if sm != null:
			if changed:
				sm.set_shader_parameter("lift", k)
				sm.set_shader_parameter("gain", gain)
			keep.append(w)
	_p_sook_mats = keep
	_p123_mx.unlock()







static var _p219: Dictionary = {}
static var _p219_loaded: = false
static var _p219_mx: = Mutex.new()

static func p219_rules() -> Dictionary:
	_p219_mx.lock()
	if not _p219_loaded:
		_p219_loaded = true
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/static_draw_rules.json"))
		if j is Dictionary and j.get("rules") is Dictionary:
			_p219 = j.rules
	_p219_mx.unlock()
	return _p219

static func p219_rule(mat: Material, model: String, mesh: String) -> bool:
	if not (mat is BaseMaterial3D):
		return false
	var r = p219_rules().get(model.replace("-", "_") + "|" + mesh)
	if not (r is Dictionary) or r.has("shader"):
		return false
	var bm: = mat as BaseMaterial3D
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if str(r.get("blend", "mix")) == "add" else BaseMaterial3D.BLEND_MODE_MIX
	bm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS if bool(r.get("zwrite", false)) else BaseMaterial3D.DEPTH_DRAW_DISABLED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED if bool(r.get("cullNone", false)) else BaseMaterial3D.CULL_BACK
	var c: = float(r.get("color", 1.0))
	bm.albedo_color = Color(c, c, c, 1.0)
	bm.set_meta("p219_rule", true)
	return true

static func p219_apply_node(n: Node, model: String) -> void :
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: = mi as MeshInstance3D
		if m.mesh != null:
			for i in m.mesh.get_surface_count():
				p219_rule(m.mesh.surface_get_material(i), model, String(m.name))
				var rep = p219_replace(m.mesh.surface_get_material(i), model, String(m.name))
				if rep != null:
					m.mesh.surface_set_material(i, rep)





const P219_ATB: = "shader_type spatial;\nrender_mode blend_mix, depth_draw_always, cull_disabled;\nuniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;\nuniform vec4 color : source_color = vec4(1.0);\nuniform float alpha_ref = 0.50196;\nvoid fragment() {\n\tvec4 t = texture(tex, UV);\n\tif (t.a < alpha_ref) {\n\t\tdiscard;\n\t}\n\tALBEDO = t.rgb * color.rgb;\n\tALPHA = t.a;\n\tROUGHNESS = 0.9;\n\tSPECULAR = 0.5;\n\tMETALLIC = 0.0;\n}\n"
















static var _p219_shader: Shader = null

static func p219_replace(mat: Material, model: String, mesh: String) -> Material:
	if not (mat is BaseMaterial3D):
		return null
	var r = p219_rules().get(model.replace("-", "_") + "|" + mesh)
	if not (r is Dictionary) or str(r.get("shader", "")) != "alpha_test_blend":
		return null
	_p219_mx.lock()
	if _p219_shader == null:
		_p219_shader = Shader.new()
		_p219_shader.code = P219_ATB
	_p219_mx.unlock()
	var sm: = ShaderMaterial.new()
	sm.shader = _p219_shader
	sm.set_shader_parameter("tex", (mat as BaseMaterial3D).albedo_texture)
	var c: = float(r.get("color", 1.0))
	sm.set_shader_parameter("color", Color(c, c, c, 1.0))
	sm.set_shader_parameter("alpha_ref", float(r.get("alphaRef", 128)) / 255.0)
	sm.set_meta("p219_rule", true)
	return sm


static var p301_no_spec: = true







static var p304_on: = true
static var _p304: Dictionary = {}
static var _p304_loaded: = false
static var _p304_mx: = Mutex.new()

static func p304_lightmap(mat: BaseMaterial3D, model: String, mesh: String, lm: = {}) -> void :
	_p304_data()
	var e = _p304.get(model)
	if not (e is Dictionary):
		return
	var path = e.get(mesh, e.get(mat.resource_name))
	if path == null or not ResourceLoader.exists(str(path)):
		return




	var again: bool = mat.detail_albedo != null and str(mat.get_meta("p304_path", "")) == str(path)
	var tex = mat.detail_albedo if again else (lm[str(path)] if lm.has(str(path)) else ResourceLoader.load(str(path), "", ResourceLoader.CACHE_MODE_IGNORE))
	if not (tex is Texture2D):
		return
	mat.set_meta("p304_path", str(path))
	mat.detail_enabled = true
	mat.detail_albedo = tex
	mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	if again:
		return
	_p304_mx.lock()
	p305_mats.append(weakref(mat))
	if p305_mats.size() % 2048 == 0:
		p305_mats = p305_mats.filter( func(w): return w.get_ref() != null)
	_p304_mx.unlock()


static var p305_mats: Array = []

static func p305_set(on: bool) -> int:
	var n: = 0
	_p304_mx.lock()
	var keep: Array = []
	for w in p305_mats:
		var m = w.get_ref()
		if m is BaseMaterial3D:
			m.detail_enabled = on
			keep.append(w)
			n += 1
	p305_mats = keep
	_p304_mx.unlock()
	return n





static var p324_mats: Array = []

static func p324_reg(mat: BaseMaterial3D, model: String, mesh: String, uv2: bool) -> void :
	if mat.has_meta("p324_spec"):
		return
	mat.set_meta("p324_spec", mat.specular_mode)
	_p304_mx.lock()
	p324_mats.append([weakref(mat), model, mesh, uv2])
	if p324_mats.size() % 2048 == 0:
		p324_mats = p324_mats.filter( func(e): return e[0].get_ref() != null)
	_p304_mx.unlock()

static func p324_set(classic: bool) -> int:
	p301_no_spec = not classic
	p304_on = not classic
	_p304_mx.lock()
	var live: Array = p324_mats.filter( func(e): return e[0].get_ref() != null)
	p324_mats = live.duplicate()
	_p304_mx.unlock()
	for e in live:
		var m = e[0].get_ref()
		if not (m is BaseMaterial3D):
			continue
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED if p301_no_spec else int(m.get_meta("p324_spec", m.specular_mode))
		if not e[3]:
			continue
		if p304_on and m.detail_albedo == null:
			p304_lightmap(m, e[1], e[2])
		m.detail_enabled = p304_on and m.detail_albedo != null
	return live.size()






static var p411_gain: = 2.0
static var p411_lift: = 0.0
static var _p411_shaders: = {}
static var _p411_mats: Array = []

static func _p411_shader(cull: bool, scissor: bool) -> Shader:
	var key: = "%s%s" % [cull, scissor]
	if _p411_shaders.has(key):
		return _p411_shaders[key]
	var sh: = Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, fog_disabled, %s;
uniform sampler2D albedo_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lm_tex : filter_linear_mipmap, repeat_enable;
uniform float gain = 2.0;
uniform float lift = 0.0;
uniform float cutoff = 0.5;
vec3 to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
void fragment() {
	vec4 t = texture(albedo_tex, UV);
	vec3 lm = texture(lm_tex, UV2).rgb;
	lm = lm + lift * (vec3(1.0) - lm);
	ALBEDO = to_lin(clamp(t.rgb * lm * gain, vec3(0.0), vec3(1.0)));
	%s
}
""" %["cull_back" if cull else "cull_disabled", "ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = cutoff;" if scissor else ""]
	_p411_shaders[key] = sh
	return sh

static func p411_shell(mat: BaseMaterial3D) -> ShaderMaterial:
	var sm: = ShaderMaterial.new()
	_p123_mx.lock()
	sm.shader = _p411_shader(mat.cull_mode == BaseMaterial3D.CULL_BACK, mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
	_p411_mats.append(weakref(sm))
	_p123_mx.unlock()
	sm.resource_name = mat.resource_name
	sm.set_shader_parameter("albedo_tex", mat.albedo_texture)
	sm.set_shader_parameter("lm_tex", mat.ao_texture)
	sm.set_shader_parameter("gain", p411_gain)
	sm.set_shader_parameter("lift", p411_lift)
	sm.set_shader_parameter("cutoff", mat.alpha_scissor_threshold)
	return sm

static func p411_set(lift: float, gain: float) -> void :
	_p123_mx.lock()
	p411_lift = lift
	p411_gain = gain
	var keep: Array = []
	for w in _p411_mats:
		var sm = w.get_ref()
		if sm != null:
			sm.set_shader_parameter("lift", lift)
			sm.set_shader_parameter("gain", gain)
			keep.append(w)
	_p411_mats = keep
	_p123_mx.unlock()



func p_pending_near(r: float) -> int:
	if _scanning:
		return 1
	var fx: = _last_focus.x
	var fz: = _last_focus.y
	var r2: = r * r
	var n: = 0
	for i in _todo:
		var dx: float = _ex[i] - fx
		var dz: float = _ez[i] - fz
		if dx * dx + dz * dz < r2:
			n += 1
	for k in _wait:
		for i in _wait[k]:
			var dx2: float = _ex[i] - fx
			var dz2: float = _ez[i] - fz
			if dx2 * dx2 + dz2 * dz2 < r2:
				n += 1
	return n







static func _p304_data() -> void :
	_p304_mx.lock()
	if not _p304_loaded:
		_p304_loaded = true
		if FileAccess.file_exists("res://data/static_lightmaps.json"):
			var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/static_lightmaps.json"))
			if j is Dictionary:
				_p304 = j
	_p304_mx.unlock()

static func p_lm_paths(model: String) -> Array:
	if not p304_on:
		return []
	_p304_data()
	var e = _p304.get(model)
	var out: Array = []
	if e is Dictionary:
		for kk in e:
			var lp: = str(e[kk])
			if not out.has(lp) and ResourceLoader.exists(lp):
				out.append(lp)
	return out


static func p_lm_got(j: Array) -> bool:
	if j.size() < 3 or (j[2] as Array).is_empty():
		return true
	for lp in j[2]:
		if ResourceLoader.load_threaded_get_status(lp) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	var got: Dictionary = j[1][3]
	for lp in j[2]:
		var t = ResourceLoader.load_threaded_get(lp)
		if t is Texture2D:
			got[str(lp)] = t
	j[2] = []
	return true



var p_live_ver: = 0
