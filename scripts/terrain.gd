extends Node3D
const StreamProf: = preload("res://scripts/stream_prof.gd")
















const CHUNK: = 64
const FOCUS_STEP: = 48.0
const CAM_REACH: = 40.0
const LEAD: = 64.0
const KEEP_HYST: = 64.0
const MAX_JOBS: = 4
const UPLOAD_BUDGET_US: = 700
var origin_x: = 0.0
var origin_z: = 0.0
var cell: = 3.0
var cols: = 0
var rows: = 0
var heights: PackedInt32Array
var view_radius: = 700.0
var stream_async: = true
var stream_trim: = true
var _mat: ShaderMaterial
var _chunks: = {}
var _free_mi: Array = []
var _last_focus: = Vector2(INF, INF)
var _far_seen: = -1.0
var _reach_used: = CAM_REACH
var _jobs: = {}
var _done: Array = []
var _idx_cache: = {}
var _idx_mutex: = Mutex.new()
var _dead_meshes: Array = []



const DEFAULT_TILES: = "res://assets/terrain/tiles_grid.png"
static var _splat_shader: Shader

func load_zone(dir: String, tiles_path: = DEFAULT_TILES) -> void :
	_read_switches()
	var f: = FileAccess.open(dir + "/heights.bin", FileAccess.READ)
	if f == null:
		push_error("terrain: heights.bin missing in " + dir)
		return
	f.get_32()
	f.get_32()
	origin_x = float(_s32(f.get_32()))
	origin_z = float(_s32(f.get_32()))
	cell = float(f.get_32())
	cols = f.get_32()
	rows = f.get_32()
	f.seek(32)
	heights = f.get_buffer((cols + 1) * (rows + 1) * 4).to_int32_array()

	var sb: = FileAccess.get_file_as_bytes(dir + "/splat.bin")
	var nv: = (cols + 1) * (rows + 1)
	var bpv: = sb.size() / nv
	var rg: = PackedByteArray()
	if bpv == 2:
		rg = sb.slice(0, nv * 2)
	else:
		rg.resize(nv * 2)
		for i in nv:
			rg[i * 2] = sb[i * bpv]
			rg[i * 2 + 1] = sb[i * bpv + 1]
	var img: = Image.create_from_data(cols + 1, rows + 1, false, Image.FORMAT_RG8, rg)
	if _splat_shader == null:
		_splat_shader = load("res://scripts/splat.gdshader")
	_mat = ShaderMaterial.new()
	_mat.shader = _splat_shader
	_mat.set_shader_parameter("splat_meta", ImageTexture.create_from_image(img))
	_mat.set_shader_parameter("tiles", load(tiles_path))
	_mat.set_shader_parameter("u_origin", Vector2(origin_x, origin_z))
	_mat.set_shader_parameter("u_cell", cell)
	_mat.set_shader_parameter("u_grid_max", Vector2(cols, rows))
	_mat.set_shader_parameter("u_tile_span", 8.0)
	p241_lightmap(dir)
	_mat.set_shader_parameter("u_linear_out", RenderingServer.get_current_rendering_method() != "gl_compatibility")


func _read_switches() -> void :
	var cf: = ConfigFile.new()
	if cf.load("user://settings.cfg") == OK:
		stream_async = bool(cf.get_value("perf", "stream_async", stream_async))
		stream_trim = bool(cf.get_value("perf", "stream_trim", stream_trim))




	if DisplayServer.get_name() == "headless":
		stream_async = false

func pending() -> int:
	return _todo.size() + _jobs.size() + _done.size()

func material() -> ShaderMaterial:
	return _mat

static func _s32(v: int) -> int:
	return v - 4294967296 if v >= 2147483648 else v

func _h(ci: int, ri: int) -> float:
	if heights.is_empty():
		return 0.0
	ci = clampi(ci, 0, cols)
	ri = clampi(ri, 0, rows)
	return heights[ri * (cols + 1) + ci] * 0.01


func height_at(x: float, z: float) -> float:
	var fx: = clampf((x - origin_x) / cell, 0.0, cols)
	var fz: = clampf((z - origin_z) / cell, 0.0, rows)
	var ci: = mini(int(fx), cols - 1)
	var ri: = mini(int(fz), rows - 1)
	var p: = fx - ci
	var m: = fz - ri
	var g: = _h(ci, ri)
	var a: = _h(ci + 1, ri)
	var v: = _h(ci, ri + 1)
	var y: = _h(ci + 1, ri + 1)
	if p + m <= 1.0:
		return g + (a - g) * p + (v - g) * m
	return y + (v - y) * (1.0 - p) + (a - y) * (1.0 - m)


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
	StreamProf.add("t.focus", Time.get_ticks_usec() - _tf)

func _update_focus_real(x: float, z: float) -> void :
	_last_focus = Vector2(x, z)
	_todo.clear()
	var span: = CHUNK * cell
	var rad: = view_radius
	var keep: = view_radius
	if stream_trim:
		var cs: = _cam_state(x, z)
		_far_seen = cs[0]
		_reach_used = cs[1] + 8.0


		var need: float = _far_seen + _reach_used + span * 0.7072 + FOCUS_STEP + LEAD - span * 0.75
		rad = minf(view_radius, need)
		keep = minf(view_radius, need + KEEP_HYST)
	var want: = {}
	var r: = int(ceil((keep + span) / span))
	var cx: = int(floor((x - origin_x) / span))
	var cz: = int(floor((z - origin_z) / span))
	for dz in range( - r, r + 1):
		for dx in range( - r, r + 1):
			var k: = Vector2i(cx + dx, cz + dz)
			if k.x < 0 or k.y < 0 or k.x * CHUNK >= cols or k.y * CHUNK >= rows:
				continue
			var ccx: = origin_x + (k.x + 0.5) * span
			var ccz: = origin_z + (k.y + 0.5) * span
			var d: = Vector2(ccx, ccz).distance_to(Vector2(x, z))
			if d > keep + span * 0.75:
				continue
			if d > rad + span * 0.75:
				if _chunks.has(k):
					want[k] = true
				continue
			want[k] = true
			if not _chunks.has(k):
				_todo.append([d, k])
	_todo.sort_custom( func(a, b): return a[0] < b[0])
	for k in _chunks.keys():
		if not want.has(k):
			_release(_chunks[k])
			_chunks.erase(k)
	_want = want

var _todo: Array = []
var _want: = {}

func _release(mi: MeshInstance3D) -> void :
	if stream_async:
		mi.visible = false
		_dead_meshes.append(mi.mesh)
		mi.mesh = null
		_free_mi.append(mi)
	else:
		mi.queue_free()

func _process(_dt: float) -> void :
	var _t0: = Time.get_ticks_usec()
	_process_real(_dt)
	Bench.padd("terrain", Time.get_ticks_usec() - _t0)

func _process_real(_dt: float) -> void :
	StreamProf.frame_begin()
	if not stream_async:

		var n: = 0
		while n < 3 and not _todo.is_empty():
			var k: Vector2i = _todo.pop_front()[1]
			if _want.has(k) and not _chunks.has(k):
				var _tb: = Time.get_ticks_usec()
				var mi: = MeshInstance3D.new()
				mi.mesh = _build_mesh(k)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
				_chunks[k] = mi
				StreamProf.add("t.build", Time.get_ticks_usec() - _tb)
				n += 1
		return
	if not _dead_meshes.is_empty():
		var _tr: = Time.get_ticks_usec()
		_dead_meshes.pop_back()
		StreamProf.add("t.free", Time.get_ticks_usec() - _tr)

	if not _jobs.is_empty():
		var _ts: = Time.get_ticks_usec()
		for k in _jobs.keys():
			var j: Array = _jobs[k]
			if WorkerThreadPool.is_task_completed(j[0]):
				WorkerThreadPool.wait_for_task_completion(j[0])
				_jobs.erase(k)
				_done.append([k, j[1][0]])
		StreamProf.add("t.sync", Time.get_ticks_usec() - _ts)

	if not _done.is_empty():
		var _tu: = Time.get_ticks_usec()
		if _done.size() > 1:
			var fx: = _last_focus
			var span: = CHUNK * cell
			var ox: = origin_x
			var oz: = origin_z
			_done.sort_custom( func(a, b):
				return fx.distance_squared_to(Vector2(ox + (a[0].x + 0.5) * span, oz + (a[0].y + 0.5) * span))\
				< fx.distance_squared_to(Vector2(ox + (b[0].x + 0.5) * span, oz + (b[0].y + 0.5) * span)))
		var budget: = UPLOAD_BUDGET_US * _burst()
		while not _done.is_empty():
			var d: Array = _done.pop_front()
			var k: Vector2i = d[0]
			if _want.has(k) and not _chunks.has(k):
				var mi: MeshInstance3D
				if _free_mi.is_empty():
					mi = MeshInstance3D.new()
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.mesh = p_mesh(d[1])
					add_child(mi)
				else:
					mi = _free_mi.pop_back()
					mi.mesh = p_mesh(d[1])
					mi.visible = true
				_chunks[k] = mi
			if Time.get_ticks_usec() - _tu >= budget:
				break
		StreamProf.add("t.upload", Time.get_ticks_usec() - _tu)

	while _jobs.size() < MAX_JOBS and not _todo.is_empty():
		var k: Vector2i = _todo.pop_front()[1]
		if not _want.has(k) or _chunks.has(k) or _jobs.has(k):
			continue
		var out: = [null]
		var par: = p_par()
		var sc = get_script()
		_jobs[k] = [WorkerThreadPool.add_task( func(): out[0] = sc.p_arrays(par, k), true, "terrain chunk"), out]



func _burst() -> int:
	var p: = get_parent()
	return 8 if p != null and p.get("_loading") == true else 1


func _job(k: Vector2i, out: Array) -> void :
	out[0] = _build_mesh(k)

func _indices(nc: int, nr: int) -> PackedInt32Array:
	var key: = Vector2i(nc, nr)
	_idx_mutex.lock()
	var cached = _idx_cache.get(key)
	_idx_mutex.unlock()
	if cached != null:
		return cached
	var w: = nc + 1
	var idx: = PackedInt32Array()
	idx.resize(nc * nr * 6)
	var n: = 0
	for j in nr:
		for i in nc:
			var a: = j * w + i
			var b: = a + 1
			var c: = a + w
			var d: = c + 1

			idx[n] = a;idx[n + 1] = c;idx[n + 2] = b
			idx[n + 3] = d;idx[n + 4] = b;idx[n + 5] = c
			n += 6
	_idx_mutex.lock()
	_idx_cache[key] = idx
	_idx_mutex.unlock()
	return idx



func _build_mesh(k: Vector2i) -> ArrayMesh:
	return p_mesh(p_arrays(p_par(), k))


func _exit_tree() -> void :
	if p23q_defer:
		return
	if not p23q_jobs_done():
		var tb = get_node_or_null("/root/Bench")
		if tb != null and tb.has_method("p20zf_crumb"):
			tb.p20zf_crumb("EXIT terrain waits %d chunk jobs" % _jobs.size())
	var tb2 = get_node_or_null("/root/Bench")
	for k in _jobs:
		if tb2 != null and tb2.has_method("p_orphan"):
			tb2.p_orphan(int(_jobs[k][0]))
		else:
			WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()






var p23q_defer: = false

func p23q_jobs_done() -> bool:
	for k in _jobs:
		if not WorkerThreadPool.is_task_completed(_jobs[k][0]):
			return false
	return true

func p23q_collect() -> void :
	for k in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()



func p241_lightmap(dir: String) -> void :
	_mat.set_shader_parameter("u_lm_on", false)
	p324_lm_ok = false
	var jp: = dir + "/lightmap.json"
	if not FileAccess.file_exists(jp) or not ResourceLoader.exists(dir + "/lightmap.png"):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(jp))
	if not (j is Dictionary):
		return
	var tex = load(dir + "/lightmap.png")
	if tex == null:
		return
	_mat.set_shader_parameter("u_lightmap", tex)
	_mat.set_shader_parameter("u_lm_rect", Vector4(float(j.x), float(j.z), float(j.w), float(j.h)))
	p324_lm_ok = true
	_mat.set_shader_parameter("u_lm_on", not load("res://scripts/env/light_mode.gd").classic)
	print("JOBSRO p241 lightmap ", dir)


var p324_lm_ok: = false

func p324_apply(classic: bool) -> void :
	if _mat != null:
		_mat.set_shader_parameter("u_lm_on", p324_lm_ok and not classic)






static var _p_idx: = {}
static var _p_idx_mx: = Mutex.new()

func p_par() -> Array:
	return [heights, origin_x, origin_z, cell, cols, rows]

static func p_arrays(par: Array, k: Vector2i) -> Array:
	var hs: PackedInt32Array = par[0]
	var ox: float = par[1]
	var oz: float = par[2]
	var ce: float = par[3]
	var cs: int = par[4]
	var rs: int = par[5]
	var c0: = k.x * CHUNK
	var r0: = k.y * CHUNK
	var nc: = mini(CHUNK, cs - c0)
	var nr: = mini(CHUNK, rs - r0)
	var w: = nc + 1
	var ww: = nc + 3
	var wh: = nr + 3
	var hw: = PackedFloat64Array()
	hw.resize(ww * wh)
	var stride: = cs + 1
	for j in wh:
		var row: = clampi(r0 + j - 1, 0, rs) * stride
		var o: = j * ww
		for i in ww:
			hw[o + i] = hs[row + clampi(c0 + i - 1, 0, cs)] * 0.01
	var verts: = PackedVector3Array()
	var norms: = PackedVector3Array()
	verts.resize(w * (nr + 1))
	norms.resize(w * (nr + 1))
	var inv: = 2.0 * ce
	for j in nr + 1:
		var bz: = oz + (r0 + j) * ce
		var o: = (j + 1) * ww + 1
		for i in w:
			var c: = o + i
			verts[j * w + i] = Vector3(ox + (c0 + i) * ce, hw[c], - bz)

			var dx: = (hw[c + 1] - hw[c - 1]) / inv
			var dz: = (hw[c + ww] - hw[c - ww]) / inv
			norms[j * w + i] = Vector3( - dx, 1.0, dz).normalized()
	var arr: = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = p_indices(nc, nr)
	return arr

static func p_indices(nc: int, nr: int) -> PackedInt32Array:
	var key: = Vector2i(nc, nr)
	_p_idx_mx.lock()
	var cached = _p_idx.get(key)
	_p_idx_mx.unlock()
	if cached != null:
		return cached
	var w: = nc + 1
	var idx: = PackedInt32Array()
	idx.resize(nc * nr * 6)
	var n: = 0
	for j in nr:
		for i in nc:
			var a: = j * w + i
			var b: = a + 1
			var c: = a + w
			var d: = c + 1

			idx[n] = a;idx[n + 1] = c;idx[n + 2] = b
			idx[n + 3] = d;idx[n + 4] = b;idx[n + 5] = c
			n += 6
	_p_idx_mx.lock()
	_p_idx[key] = idx
	_p_idx_mx.unlock()
	return idx

func p_mesh(arr) -> ArrayMesh:
	if not (arr is Array) or (arr as Array).size() != Mesh.ARRAY_MAX:
		return null
	var mesh: = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _mat)
	return mesh
