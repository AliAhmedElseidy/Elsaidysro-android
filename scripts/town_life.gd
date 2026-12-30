extends Node






















const Statics: = preload("res://scripts/statics.gd")
const DATA: = "res://data/town_life.json"
const SH_SCISSOR: = "res://assets/shaders/town_sway.gdshader"
const SH_OPAQUE: = "res://assets/shaders/town_sway_opaque.gdshader"
const SRO_U: = 0.15

var main: Node
var mode: = "auto"
var on: = false
var cfg: = {}
var L: = {}
var zone_dir: = ""
var zdef: = {}
var _zone_of: = {}
var _st = null


static var _shaders: = {}
var _sway_todo: Array = []
var _kidx: = {}
var _swapped: Array = []
var _aabbs: Array = []
var _smat: = {}
var _sway_models: = 0


var _cc_ent: = PackedInt32Array()
var _cc_x: = PackedFloat32Array()
var _cc_z: = PackedFloat32Array()
var _cc_key: Array = []
var _cc_r2: = PackedFloat32Array()
var _cc_bones: = PackedInt32Array()
var _cc_max: = PackedInt32Array()
var _cc_grid: = {}
var _cc_far: = PackedInt32Array()
var _cf_grid: = {}
var _cc_bmin: = 1 << 30
var _cf_ent: = PackedInt32Array()
var _cf_x: = PackedFloat32Array()
var _cf_z: = PackedFloat32Array()
var _cf_key: Array = []
var _cf_n: = PackedInt32Array()
var _cf_parts: = PackedInt32Array()


var _clip_on: = {}
var _clip_ps: = {}
var _clip_loading: = {}
var _clip_pool: = {}
var _aps: Array = []
var _anim_acc: = 0.0
var _inst_task: = -1
var _inst_out: Array = [null]
var _inst_key: = ""


var _fx_on: = {}


var _snd_set: = ""
var _snd_next: = {}
var _rng: = RandomNumberGenerator.new()

var _tick_acc: = 0.0
var _warm: Array = []
var _warmed: = false
var _auto_t: = 0.0
var _auto_frames: = 0
var _auto_done: = false
var st: = {"tick_us": 0, "tick_us_max": 0, "clips": 0, "bones": 0, "fx": 0, "particles": 0, "new_inst": 0}


func setup(m: Node, start_mode: = "auto") -> void :
	main = m
	_rng.randomize()
	var j = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	cfg = j if j is Dictionary else {}
	L = cfg.get("limits", {})
	for k in cfg.get("zones", {}):
		_zone_of[str(cfg.zones[k].get("zone_id", ""))] = k
	_shader(SH_SCISSOR)
	_shader(SH_OPAQUE)
	set_mode(start_mode)

func set_mode(m: String) -> void :
	mode = m if m in ["auto", "on", "off"] else "auto"
	if mode == "auto":
		_auto_done = false
		_auto_t = 0.0
		_auto_frames = 0
		set_enabled(false)
		set_process(true)
	else:
		set_enabled(mode == "on")

func set_enabled(v: bool) -> void :
	if v == on:
		_update_process()
		return
	on = v
	if on:
		_activate()
	else:
		_deactivate()
	_update_process()


func zone_loaded(zone_id: String) -> void :
	zone_released()
	st.tick_us_max = 0
	zone_dir = str(_zone_of.get(zone_id, ""))
	zdef = cfg.get("zones", {}).get(zone_dir, {})
	_st = main.get("statics") if main != null else null
	if zone_dir == "" or _st == null:
		zone_dir = ""
		return
	_build_candidates()
	if on:
		_activate()


func zone_released() -> void :


	if _inst_task >= 0:
		_drain.append([_inst_task, _inst_out, ""])
		_inst_task = -1
		_inst_out = [null]
	_deactivate()
	for k in _clip_loading:
		_drain.append([-1, null, _clip_loading[k]])
	_clip_loading.clear()
	set_process(true)
	for k in _clip_pool:
		for n in _clip_pool[k]:
			if is_instance_valid(n):
				(n as Node).free()
	_clip_pool.clear()
	_clip_ps.clear()
	_clear_candidates()
	_st = null
	zone_dir = ""
	zdef = {}

func stats() -> Dictionary:
	var s: = st.duplicate()
	s.merge({"on": on, "mode": mode, "zone": zone_dir, "sway_models": _sway_models, "sway_surfaces": _swapped.size(), 
		"sway_waiting": _sway_todo.size(), "candidates": _cc_ent.size() + _cf_ent.size(), "clip_scenes": _clip_ps.size(), 
		"pooled": _clip_pool.values().reduce( func(a, p): return a + (p as Array).size(), 0)}, true)
	return s


func dev(a: PackedStringArray) -> void :
	if a.size() > 1 and a[1] in ["on", "off", "auto"]:
		set_mode(a[1])
	print("JOBSRO townlife ", JSON.stringify(stats()))


func _update_process() -> void :
	set_process(on or (mode == "auto" and not _auto_done))

var _drain: Array = []

func _drain_step() -> void :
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
			var n = (d[1] as Array)[0]
			if n is Node and not (n as Node).is_inside_tree():
				(n as Node).free()
	_drain = keep
	if _drain.is_empty():
		_update_process()

func _process(dt: float) -> void :
	if not _drain.is_empty():
		_drain_step()
	var t0: = Time.get_ticks_usec()
	if mode == "auto" and not _auto_done:
		_auto_step(dt)
	if on:
		if not _warm.is_empty():
			_warm_step()
		if not _aps.is_empty():
			_anim_acc += dt
			var step: = 1.0 / maxf(1.0, float(L.get("anim_hz", 30.0)))
			if _anim_acc >= step:
				for ap in _aps:
					if is_instance_valid(ap):
						(ap as AnimationPlayer).advance(_anim_acc)
				_anim_acc = 0.0
		_tick_acc += dt
		if _tick_acc >= float(L.get("tick_s", 0.25)):
			_tick_acc = 0.0
			var t1: = Time.get_ticks_usec()
			_tick()
			st.tick_us = Time.get_ticks_usec() - t1
			st.tick_us_max = maxi(int(st.tick_us_max), int(st.tick_us))
			if int(st.tick_us) > 4000:
				print("JOBSRO townlife slow tick %d us (clips %d fx %d)" % [st.tick_us, st.clips, st.fx])
	Bench.padd("townlife", Time.get_ticks_usec() - t0)


func _auto_step(dt: float) -> void :
	if main == null or not bool(main.get("online")) or bool(main.get("_loading")):
		return
	var vv = main.get("vivid")
	if vv != null and str(vv.get("mode")) == "auto" and not bool(vv.get("_auto_done")):
		return
	_auto_t += dt
	_auto_frames += 1
	var secs: = float(L.get("auto_secs", 20.0))
	if _auto_t >= secs:
		_auto_done = true
		var fps: = _auto_frames / _auto_t
		var yes: = fps >= float(L.get("auto_fps", 45.0))
		print("JOBSRO townlife auto: %.1f fps over %.0f s -> %s" % [fps, _auto_t, "ON" if yes else "OFF"])
		set_enabled(yes)
		_update_process()


func _activate() -> void :
	if zone_dir == "" or _st == null or not is_instance_valid(_st):
		return
	_sway_todo = (zdef.get("sway", []) as Array).duplicate()
	_plan_dirty = true
	_tick_acc = INF
	if not _warmed:
		_warm_start()

func _deactivate() -> void :
	for i in _fx_on.keys():
		_fx_release(i)
	for i in _clip_on.keys():
		_clip_release(i)
	_aps.clear()
	_sway_restore()
	_sway_todo.clear()
	_snd_set = ""
	_snd_next.clear()
	for w in _warm:
		if is_instance_valid(w[0]):
			(w[0] as Node).queue_free()
	_warm.clear()
	st.clips = 0;st.bones = 0;st.fx = 0;st.particles = 0


func _tick() -> void :
	if _st == null or not is_instance_valid(_st):
		return
	if not _sway_todo.is_empty():
		_sway_step()
	if not _clip_loading.is_empty():
		_poll_loads()
	if _inst_task >= 0:
		_inst_poll()
	var cam: = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return
	var p: = cam.global_position
	var f: = Vector2(p.x, - p.z)
	var live: Dictionary = _st._live


	var now: = Time.get_ticks_msec()
	var lost: = _check_active(live)
	if lost or _plan_dirty or f.distance_squared_to(_plan_at) >= 36.0 or now - _plan_ms >= 1000:
		_plan_at = f
		_plan_ms = now
		_plan_dirty = false
		var margin: = float(L.get("keep_margin", 1.15))
		_plan_clips(f.x, f.y, live, margin)
		_plan_fx(f.x, f.y, live, margin)
	_sounds_tick()

var _plan_at: = Vector2(INF, INF)
var _plan_ms: = 0
var _plan_dirty: = true

func _node_ok(node) -> bool:
	return node != null and is_instance_valid(node) and (node as Node3D).visible and not (node as Node).is_queued_for_deletion()


func _check_active(live: Dictionary) -> bool:
	var lost: = false
	for i in _clip_on.keys():
		var node = _clip_on[i].node
		if live.get(i) != node or not _node_ok(node):
			_clip_release(i)
			lost = true
	for i in _fx_on.keys():
		var node = _fx_on[i].node
		if live.get(i) != node or not _node_ok(node):
			_fx_release(i)
			lost = true
	return lost


func _plan_clips(fx: float, fz: float, live: Dictionary, margin: float) -> void :
	var cand: Array = []
	var m2: = margin * margin
	for lst in _near(_cc_grid, _cc_far, fx, fz, float(L.get("anim_radius_u", 60.0)) * margin):
		for c in lst:
			var dx: = _cc_x[c] - fx
			var dz: = _cc_z[c] - fz
			var d2: = dx * dx + dz * dz
			var act: = _clip_on.has(_cc_ent[c])
			if d2 >= _cc_r2[c] * (m2 if act else 1.0):
				continue
			cand.append(Vector2(d2 / (m2 if act else 1.0), c))
	cand.sort()
	var want: = {}
	var n: = 0
	var bones: = 0
	var per_key: = {}
	var nmax: = int(L.get("anim_max", 8))
	var bmax: = int(L.get("anim_bones_max", 220))
	for v in cand:
		if n >= nmax or bmax - bones < _cc_bmin:
			break
		var c: = int(v.y)
		var b: = _cc_bones[c]
		var key: String = _cc_key[c]
		if bones + b > bmax or int(per_key.get(key, 0)) >= _cc_max[c]:
			continue
		var node = live.get(_cc_ent[c])
		if not _node_ok(node):
			continue
		want[_cc_ent[c]] = [c, node]
		n += 1
		bones += b
		per_key[key] = int(per_key.get(key, 0)) + 1
	for i in _clip_on.keys():
		if not want.has(i) or want[i][1] != _clip_on[i].node:
			_clip_release(i)
	var news: = 0
	for i in want:
		if _clip_on.has(i):
			continue
		var c: int = want[i][0]
		var key: String = _cc_key[c]
		if not _clip_ps.has(key):
			_clip_request(key)
			_plan_dirty = true
			continue
		if _clip_ps[key] == null:
			continue
		if (_clip_pool.get(key, []) as Array).is_empty():
			if news < int(L.get("anim_new_per_tick", 1)) and _inst_task < 0:
				news += 1
				_inst_start(key)
			continue
		_clip_attach(i, key, want[i][1])
	st.clips = _clip_on.size()
	var bb: = 0
	for i in _clip_on:
		bb += int(_clip_on[i].bones)
	st.bones = bb

func _plan_fx(fx: float, fz: float, live: Dictionary, margin: float) -> void :
	if p_wfx_off:
		for i in _fx_on.keys():
			_fx_release(i)
		st.fx = 0
		st.particles = 0
		return
	var r: = float(L.get("fx_radius_u", 80.0))
	var r2: = r * r
	var m2: = margin * margin
	var cand: Array = []
	for lst in _near(_cf_grid, PackedInt32Array(), fx, fz, r * margin):
		for c in lst:
			var dx: = _cf_x[c] - fx
			var dz: = _cf_z[c] - fz
			var d2: = dx * dx + dz * dz
			var act: = _fx_on.has(_cf_ent[c])
			if d2 >= r2 * (m2 if act else 1.0):
				continue
			cand.append(Vector2(d2 / (m2 if act else 1.0), c))
	cand.sort()
	var want: = {}
	var n: = 0
	var parts: = 0
	var nmax: = int(L.get("fx_max", 10))
	var pmax: = int(L.get("fx_particles_max", 240))
	for v in cand:
		var c: = int(v.y)
		var ne: = _cf_n[c]
		var pp: = _cf_parts[c]
		if n + ne > nmax or parts + pp > pmax:
			continue
		var node = live.get(_cf_ent[c])
		if not _node_ok(node):
			continue
		want[_cf_ent[c]] = [c, node, pp]
		n += ne
		parts += pp
	for i in _fx_on.keys():
		if not want.has(i) or want[i][1] != _fx_on[i].node:
			_fx_release(i)
	var fnew: = 0
	for i in want:
		if not _fx_on.has(i):
			if fnew >= int(L.get("fx_new_per_tick", 1)):
				break
			_fx_attach(i, _cf_key[want[i][0]], want[i][1], want[i][2])
			fnew += 1
	var ne2: = 0
	var np: = 0
	for i in _fx_on:
		ne2 += (_fx_on[i].handles as Array).size()
		np += int(_fx_on[i].particles)
	st.fx = ne2
	st.particles = np


func _build_candidates() -> void :
	var clips: Dictionary = cfg.get("clips", {})
	var fxd: Dictionary = cfg.get("fx", {})
	var keys: PackedStringArray = _st._keys
	var zc: Array = zdef.get("clips", [])
	var zf: Array = zdef.get("fx", [])
	var zs: Array = zdef.get("sway", [])
	var kc: = {}
	var kf: = {}
	_kidx.clear()
	for k in keys.size():
		var key: = keys[k]
		if key in zc and clips.has(key):
			kc[k] = key
		if key in zf and fxd.has(key):
			kf[k] = key
		if key in zs:
			_kidx[key] = k
	if kc.is_empty() and kf.is_empty():
		return
	var r0: = float(L.get("anim_radius_u", 60.0))
	var ek: PackedInt32Array = _st._ekey
	var ex: PackedFloat64Array = _st._ex
	var ez: PackedFloat64Array = _st._ez
	for i in ek.size():
		var k: = ek[i]
		if kc.has(k):
			var key: String = kc[k]
			var cl: Dictionary = clips[key]
			var r: = float(cl.get("radius", r0))
			if r > r0:
				_cc_far.append(_cc_ent.size())
			else:
				_grid_add(_cc_grid, ex[i], ez[i], _cc_ent.size())
			_cc_ent.append(i);_cc_x.append(ex[i]);_cc_z.append(ez[i]);_cc_key.append(key)
			_cc_r2.append(r * r);_cc_bones.append(int(cl.get("bones", 0)));_cc_max.append(int(cl.get("max", 99)))
			_cc_bmin = mini(_cc_bmin, int(cl.get("bones", 0)))
		if kf.has(k):
			var key2: String = kf[k]
			var pp: = 0
			for e in fxd[key2]:
				pp += int(e.get("particles", 0))
			_grid_add(_cf_grid, ex[i], ez[i], _cf_ent.size())
			_cf_ent.append(i);_cf_x.append(ex[i]);_cf_z.append(ez[i]);_cf_key.append(key2)
			_cf_n.append((fxd[key2] as Array).size());_cf_parts.append(pp)

const CELL: = 64.0


func _near(grid: Dictionary, far: PackedInt32Array, x: float, z: float, r: float) -> Array:
	var out: Array = []
	if not far.is_empty():
		out.append(far)
	for gz in range(floori((z - r) / CELL), floori((z + r) / CELL) + 1):
		for gx in range(floori((x - r) / CELL), floori((x + r) / CELL) + 1):
			var g = grid.get(Vector2i(gx, gz))
			if g != null:
				out.append(g)
	return out

static func _grid_add(grid: Dictionary, x: float, z: float, c: int) -> void :
	var g: = Vector2i(floori(x / CELL), floori(z / CELL))
	if not grid.has(g):
		grid[g] = PackedInt32Array()
	var a: PackedInt32Array = grid[g]
	a.append(c)
	grid[g] = a

func _clear_candidates() -> void :
	_cc_ent = PackedInt32Array();_cc_x = PackedFloat32Array();_cc_z = PackedFloat32Array();_cc_key = []
	_cc_r2 = PackedFloat32Array();_cc_bones = PackedInt32Array();_cc_max = PackedInt32Array()
	_cc_grid = {};_cc_far = PackedInt32Array();_cf_grid = {};_cc_bmin = 1 << 30
	_cf_ent = PackedInt32Array();_cf_x = PackedFloat32Array();_cf_z = PackedFloat32Array();_cf_key = []
	_cf_n = PackedInt32Array();_cf_parts = PackedInt32Array()
	_kidx.clear()
	_plan_at = Vector2(INF, INF)
	_plan_dirty = true


func _sway_step() -> void :
	var kstate: PackedByteArray = _st._kstate
	var kscene: Array = _st._kscene
	var rest: Array = []
	var budget: = int(L.get("sway_new_per_tick", 4))
	for key in _sway_todo:
		if budget <= 0:
			rest.append(key)
			continue
		var k: = int(_kidx.get(key, -1))
		if k < 0 or kstate[k] == 3:
			continue
		if kstate[k] != 2:
			rest.append(key)
			continue
		var ps: PackedScene = kscene[k]
		if ps != null:
			_sway_model(ps, cfg.sway[key])
			budget -= 1
	_sway_todo = rest

func _sway_model(ps: PackedScene, sp: Dictionary) -> void :
	var ss: = ps.get_state()
	var amp: = float(sp.amp) * float(L.get("sway_gain", 1.0))
	if float(sp.exp) > 0.0:
		amp = minf(amp, float(L.get("sway_max_rel", 0.15)) * (maxf(0.0, float(sp.y0)) + float(sp.h)))
	var done: = false
	for ni in ss.get_node_count():
		for pi in ss.get_node_property_count(ni):
			if ss.get_node_property_name(ni, pi) != &"mesh":
				continue
			var m = ss.get_node_property_value(ni, pi)
			if not (m is ArrayMesh):
				continue
			var am: = m as ArrayMesh
			var any: = false
			for s in am.get_surface_count():
				var om: = am.surface_get_material(s)
				if not (om is BaseMaterial3D):
					continue
				var nm: = _sway_mat(om as BaseMaterial3D, sp, amp)
				if nm == null:
					continue
				_swapped.append([am, s, om])
				am.surface_set_material(s, nm)
				any = true
			if any:
				_aabbs.append([am, am.custom_aabb])
				am.custom_aabb = am.get_aabb().grow(amp + 0.5)
				done = true
	if done:
		_sway_models += 1

func _shader(path: String) -> Shader:
	if not _shaders.has(path):
		_shaders[path] = load(path)
	return _shaders[path]

func _sway_mat(om: BaseMaterial3D, sp: Dictionary, amp: float) -> ShaderMaterial:
	var id: = om.get_instance_id()
	if _smat.has(id):
		return _smat[id]
	var scissor: = om.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	if not scissor and om.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return null
	var sm: = ShaderMaterial.new()
	sm.shader = _shader(SH_SCISSOR if scissor else SH_OPAQUE)
	sm.set_shader_parameter("albedo_tex", om.albedo_texture)
	sm.set_shader_parameter("albedo_color", om.albedo_color)
	sm.set_shader_parameter("uv1_scale", om.uv1_scale)
	sm.set_shader_parameter("uv1_offset", om.uv1_offset)
	sm.set_shader_parameter("metallic_v", om.metallic)
	sm.set_shader_parameter("specular_v", om.metallic_specular)
	sm.set_shader_parameter("roughness_v", om.roughness)
	sm.set_shader_parameter("alpha_scissor", om.alpha_scissor_threshold)
	var dir: Array = sp.get("dir", [1.0, 0.0])
	var dv: = Vector2(float(dir[0]), float(dir[1]))
	sm.set_shader_parameter("sway_amp", amp)
	sm.set_shader_parameter("sway_y0", float(sp.y0))
	sm.set_shader_parameter("sway_h", float(sp.h))
	sm.set_shader_parameter("sway_exp", float(sp.exp))
	sm.set_shader_parameter("sway_dir", dv.normalized() if dv.length() > 0.01 else Vector2(1, 0))
	sm.set_shader_parameter("sway_period", float(sp.get("period_s", 10.0)))
	sm.set_shader_parameter("sway_far", float(L.get("sway_far_u", 110.0)))
	sm.render_priority = om.render_priority
	_smat[id] = sm
	return sm

func _sway_restore() -> void :
	for e in _swapped:
		var am: ArrayMesh = e[0]
		if is_instance_valid(am) and int(e[1]) < am.get_surface_count():
			am.surface_set_material(int(e[1]), e[2])
	for e in _aabbs:
		if is_instance_valid(e[0]):
			(e[0] as ArrayMesh).custom_aabb = e[1]
	_swapped.clear()
	_aabbs.clear()
	_smat.clear()
	_sway_models = 0



func _warm_start() -> void :
	var cam: = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return
	_warmed = true
	for path in [SH_SCISSOR, SH_OPAQUE]:
		var sm: = ShaderMaterial.new()
		sm.shader = _shader(path)
		var mi: = MeshInstance3D.new()
		var q: = QuadMesh.new()
		q.size = Vector2(0.001, 0.001)
		mi.mesh = q
		mi.material_override = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(mi)
		mi.position = Vector3(0, 0, -2)
		_warm.append([mi, 3])

func _warm_step() -> void :
	var i: = _warm.size() - 1
	while i >= 0:
		_warm[i][1] -= 1
		if _warm[i][1] <= 0:
			if is_instance_valid(_warm[i][0]):
				(_warm[i][0] as Node).queue_free()
			_warm.remove_at(i)
		i -= 1


func _clip_request(key: String) -> void :
	if _clip_loading.has(key) or _clip_ps.has(key):
		return
	var path: = str(cfg.clips[key].glb)
	if not ResourceLoader.exists(path):
		_clip_ps[key] = null
		return
	ResourceLoader.load_threaded_request(path)
	_clip_loading[key] = path

func _poll_loads() -> void :
	for key in _clip_loading.keys():
		var path: String = _clip_loading[key]
		var s: = ResourceLoader.load_threaded_get_status(path)
		if s == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_clip_ps[key] = ResourceLoader.load_threaded_get(path) as PackedScene
		_clip_loading.erase(key)



func _inst_start(key: String) -> void :
	var ps: PackedScene = _clip_ps.get(key)
	if ps == null or _inst_task >= 0 or not _drain.is_empty():
		return
	_inst_out = [null]
	_inst_key = key
	_inst_task = WorkerThreadPool.add_task(_winst.bind(ps, _inst_out), false, "town life clip")

func _inst_poll(wait: = false) -> void :
	if _inst_task < 0 or ( not wait and not WorkerThreadPool.is_task_completed(_inst_task)):
		return
	WorkerThreadPool.wait_for_task_completion(_inst_task)
	_inst_task = -1
	var n = _inst_out[0]
	_inst_out = [null]
	if n == null:
		return
	if _st == null or not _clip_ps.has(_inst_key):
		(n as Node).free()
		return
	var pool: Array = _clip_pool.get(_inst_key, [])
	pool.append(n)
	_clip_pool[_inst_key] = pool
	st.new_inst = int(st.new_inst) + 1
	_plan_dirty = true

static func _winst(ps: PackedScene, out: Array) -> void :
	var n: Node3D = ps.instantiate() as Node3D
	if n == null:
		return
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: = mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat: = m.mesh.surface_get_material(i)
			if mat is BaseMaterial3D and not mat.has_meta(&"tl_fix"):
				mat.set_meta(&"tl_fix", true)
				Statics.keep_key(mat)
				mat.metallic = 0.0
				mat.metallic_specular = 0.5
				mat.roughness = 0.9
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				mat.get_rid()
				Statics.keep_key(mat)
	out[0] = n

func _clip_attach(i: int, key: String, node: Node3D) -> void :
	var pool: Array = _clip_pool.get(key, [])
	var inst: Node3D = null
	while inst == null and not pool.is_empty():
		var c = pool.pop_back()
		if is_instance_valid(c):
			inst = c
	if inst == null:
		return
	var fresh: = not inst.has_meta("tl_ap")

	var hidden: Array = []
	for mi in node.find_children("*", "GeometryInstance3D", true, true):
		if mi.owner == node and (mi as GeometryInstance3D).visible:
			(mi as GeometryInstance3D).visible = false
			hidden.append(mi)


	var t: Array = cfg.clips[key].get("t", [0.0, 0.0, 0.0])
	inst.transform = Transform3D(Basis.IDENTITY, Vector3(float(t[0]), float(t[1]), float(t[2])))
	node.add_child(inst)
	var ap: AnimationPlayer = null if fresh else inst.get_meta("tl_ap")
	if fresh:
		var aps: = inst.find_children("*", "AnimationPlayer", true, false)
		ap = aps[0] as AnimationPlayer if not aps.is_empty() else null
		if ap != null:
			var clip: = str(cfg.clips[key].get("clip", ""))
			if not ap.has_animation(clip):
				var lst: = ap.get_animation_list()
				clip = lst[0] if not lst.is_empty() else ""
			if clip != "":
				ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				var an: = ap.get_animation(clip)
				an.loop_mode = Animation.LOOP_LINEAR
				ap.play(clip)
				ap.seek(_rng.randf() * an.length, true)
			else:
				ap = null
		inst.set_meta("tl_ap", ap)
	if ap != null:
		_aps.append(ap)
	_clip_on[i] = {"node": node, "inst": inst, "hidden": hidden, "key": key, "ap": ap, "bones": int(cfg.clips[key].get("bones", 0))}

func _clip_release(i: int) -> void :
	var a: Dictionary = _clip_on[i]
	_clip_on.erase(i)
	if a.ap != null:
		_aps.erase(a.ap)
	for mi in a.hidden:
		if is_instance_valid(mi):
			(mi as GeometryInstance3D).visible = true
	var inst = a.inst
	if not is_instance_valid(inst):
		return
	var node = a.node
	if is_instance_valid(node) and (inst as Node).get_parent() == node:
		(node as Node).remove_child(inst)
	var pool: Array = _clip_pool.get(a.key, [])
	if pool.size() < 4:
		pool.append(inst)
		_clip_pool[a.key] = pool
	else:
		(inst as Node).free()


func _fx_attach(i: int, key: String, node: Node3D, particles: int) -> void :
	var hs: Array = []
	var fr = FxPlayer.Frame.WORLD if str(L.get("fx_frame", "world")) == "world" else FxPlayer.Frame.ENTITY
	var dur: = float(L.get("fx_duration_ms", 4000.0))
	for e in cfg.fx[key]:
		var p: Array = e.pos
		var t: Array = e.get("t", [0.0, 0.0, 0.0])




		var off: = Vector3(float(p[0]) + float(t[0]), float(p[1]) + float(t[1]), float(p[2]) - float(t[2]))
		var h = FxPlayer.play(str(e.path), node, {"loop": true, "duration_ms": dur, "frame": fr, "offset": off * SRO_U})
		if h != null:
			hs.append(h)
	_fx_on[i] = {"node": node, "handles": hs, "particles": particles}

func _fx_release(i: int) -> void :
	var a: Dictionary = _fx_on[i]
	_fx_on.erase(i)
	for h in a.handles:
		if h != null and h.is_alive():
			h.stop()


func _sounds_tick() -> void :
	var extra: Dictionary = cfg.get("sounds_extra", {})
	if extra.is_empty():
		return
	var au = main.get("audio") if main != null else null
	if au == null or not bool(au.get("enabled")):
		return
	var sname: = str(au.get("_set_name"))
	var day: = bool(au.get("_amb_day"))
	var key: = sname if (day and extra.has(sname)) else ""
	var now: = float(Time.get_ticks_msec())
	if key != _snd_set:
		_snd_set = key
		_snd_next.clear()
		if key != "":
			var lst: Array = extra[key]
			for n in lst.size():
				var ev: Array = lst[n].every
				_snd_next[n] = now + 1000.0 * _rng.randf_range(float(ev[0]), float(ev[1]))
	if _snd_set == "":
		return
	var lst2: Array = extra[_snd_set]
	for n in _snd_next.keys():
		if now < float(_snd_next[n]):
			continue
		var e: Dictionary = lst2[n]
		au.play(str(e.f), 0.6)
		var ev2: Array = e.every
		_snd_next[n] = now + 1000.0 * _rng.randf_range(float(ev2[0]), maxf(float(ev2[0]), float(ev2[1])))

func _exit_tree() -> void :
	zone_released()



var p_wfx_off: = false
