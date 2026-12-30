extends RefCounted









const LAYER: = 1 << 19
const RADIUS: = 44.0
const HYST: = 8.0
const SCAN_MS: = 200.0

var cam: Camera3D
var _statics: Node = null
var _zone: = ""
var _idx: = {}
var _big: = PackedInt32Array()
const BIG: = 60.0
const GRID: = 128.0
const PER_FRAME: = 24
var _cand: = PackedInt32Array()
var _ci: = 0
var _krad: = {}
var _bytes: = PackedByteArray()
var _load_task: = -1
var _load_out: Array = []
var _shapes: = {}
var _build: = {}
var _want: Array = []
var _bodies: = {}
var _next: = 0.0
var stats: = {"bodies": 0, "shapes": 0, "build_ms": 0.0, "ray_us": 0, "zone_ms": 0.0}

func tick(center: Vector3) -> void :
	var host: Node = cam.get_parent() if cam != null else null
	var st: Node = host.get("statics") if host != null else null
	if st != _statics:
		clear()
		_statics = st
		if st != null and host.has_method("_zone_def"):
			_zone_start(str(host._zone_def(str(host.get("zone_loaded"))).get("dir", "")), st)
	if st == null:
		return
	if _load_task >= 0:
		if not WorkerThreadPool.is_task_completed(_load_task):
			return
		WorkerThreadPool.wait_for_task_completion(_load_task)
		_load_task = -1
		if _load_out.size() == 3:
			_bytes = _load_out[0]
			_idx = _load_out[1]
			_big = _load_out[2]
		_load_out = []
	_build_poll()
	_build_next(st)


	var live: Dictionary = st.get("_live")
	var ekey: PackedInt32Array = st.get("_ekey")
	var esc: PackedFloat32Array = st.get("_escale")
	var ex: PackedFloat64Array = st.get("_ex")
	var ez: PackedFloat64Array = st.get("_ez")
	var keys: PackedStringArray = st.get("_keys")
	var bx: = center.x
	var bz: = - center.z
	if _ci >= _cand.size():
		var now: = float(Time.get_ticks_msec())
		if now < _next:
			return
		_next = now + SCAN_MS
		for i in _bodies.keys():
			var b: Array = _bodies[i]
			var n = b[1]
			if not live.has(i) or live[i] != n or not is_instance_valid(n) or not (n as Node3D).is_visible_in_tree() or _far(int(i), bx, bz, RADIUS + HYST, ekey, esc, ex, ez, keys):
				PhysicsServer3D.free_rid(b[0])
				_bodies.erase(i)
		var grid: Dictionary = st.get("_grid")
		var reach: = RADIUS + BIG
		var g0: = Vector2i(floori((bx - reach) / GRID), floori((bz - reach) / GRID))
		var g1: = Vector2i(floori((bx + reach) / GRID), floori((bz + reach) / GRID))
		_cand = _big.duplicate()
		for gx in range(g0.x, g1.x + 1):
			for gz in range(g0.y, g1.y + 1):
				var cell = grid.get(Vector2i(gx, gz))
				if cell != null:
					_cand.append_array(cell)
		_ci = 0
	var end: = mini(_ci + PER_FRAME, _cand.size())
	_consider(_cand, _ci, end, live, bx, bz, ekey, esc, ex, ez, keys)
	_ci = end
	stats.bodies = _bodies.size()

func _consider(list: PackedInt32Array, from: int, to: int, live: Dictionary, bx: float, bz: float, ekey: PackedInt32Array, 
		esc: PackedFloat32Array, ex: PackedFloat64Array, ez: PackedFloat64Array, keys: PackedStringArray) -> void :
	for j in range(from, to):
		var i: = list[j]
		if _bodies.has(i) or not live.has(i):
			continue
		var n: Node3D = live[i]
		if not is_instance_valid(n) or not n.is_visible_in_tree() or _far(i, bx, bz, RADIUS, ekey, esc, ex, ez, keys):
			continue
		var k: = int(ekey[i])
		if not _shapes.has(k):
			if not _want.has(k) and int(_build.get("k", -1)) != k:
				_want.append(k)
			continue
		var sh: RID = _shapes[k]
		if sh.is_valid():
			_bodies[i] = [_body(sh, n.global_transform), n]

func _rad(key: String) -> float:
	var e = _idx.get(key, _idx.get(key.trim_suffix("_lm"), null))
	return float(e[5]) if e != null else 200.0

func _far(i: int, bx: float, bz: float, r: float, ekey: PackedInt32Array, esc: PackedFloat32Array, ex: PackedFloat64Array, 
		ez: PackedFloat64Array, keys: PackedStringArray) -> bool:
	var k: = int(ekey[i])
	var rad: float = _krad.get(k, -1.0)
	if rad < 0.0:
		rad = _rad(keys[k] if k < keys.size() else "")
		if not _idx.is_empty():
			_krad[k] = rad
	var sc: float = esc[i] if i < esc.size() else 1.0
	return Vector2(float(ex[i]) - bx, float(ez[i]) - bz).length() > r + rad * sc


func _zone_start(dir: String, st: Node) -> void :
	_zone = dir
	var path: = dir.path_join("camtri.bin")
	if dir == "" or not FileAccess.file_exists(path):
		return
	_load_out = []
	_load_task = WorkerThreadPool.add_task(_zone_job.bind(path, _load_out, st.get("_ekey"), st.get("_escale"), st.get("_keys")), false, "camtri load")

static func _zone_job(path: String, out: Array, ekey: = PackedInt32Array(), esc: = PackedFloat32Array(), keys: = PackedStringArray()) -> void :
	var t0: = Time.get_ticks_usec()
	var raw: = FileAccess.get_file_as_bytes(path)
	var b: = raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if b.size() < 8 or b.slice(0, 4).get_string_from_ascii() != "CTZ2":
		return
	var idx: = {}
	var n: = b.decode_u32(4)
	var p: = 8
	for m in n:
		var kl: = b.decode_u16(p)
		var key: = b.slice(p + 2, p + 2 + kl).get_string_from_utf8()
		p += 2 + kl
		var nv: = b.decode_u32(p)
		var nt: = b.decode_u32(p + 4)
		var cell: = b.decode_float(p + 8)
		var mn: = Vector3(b.decode_float(p + 12), b.decode_float(p + 16), b.decode_float(p + 20))
		var hr: = b.decode_float(p + 24)
		p += 28
		idx[key] = [p, nv, nt, cell, mn, hr]
		p += nv * 6 + nt * 3 * (4 if nv >= 65536 else 2)
	var big: = PackedInt32Array()
	for i in ekey.size():
		var k: = ekey[i]
		var key: = keys[k] if k < keys.size() else ""
		var e = idx.get(key, idx.get(key.trim_suffix("_lm"), null))
		if e != null and float(e[5]) * (esc[i] if i < esc.size() else 1.0) > BIG:
			big.append(i)
	out.append(b)
	out.append(idx)
	out.append(big)
	print("JOBSRO p408c camtri %s: %d models, %d big placements, %.1f ms" % [path, idx.size(), big.size(), (Time.get_ticks_usec() - t0) / 1000.0])


func _build_next(st: Node) -> void :
	if not _build.is_empty() or _want.is_empty() or _idx.is_empty():
		return
	var keys: PackedStringArray = st.get("_keys")
	while not _want.is_empty():
		var k: int = _want.pop_front()
		var key: = keys[k] if k < keys.size() else ""
		var e = _idx.get(key, _idx.get(key.trim_suffix("_lm"), null))
		if e == null:
			_shapes[k] = RID()
			continue
		var out: Array = []
		_build = {"k": k, "out": out, "t0": Time.get_ticks_usec(), 
			"task": WorkerThreadPool.add_task(_shape_job.bind(_bytes, e, out), false, "camtri shape")}
		return

func _build_poll() -> void :
	if not p_grave.is_empty():
		p_drain()
	if _build.is_empty() or not WorkerThreadPool.is_task_completed(int(_build.task)):
		return
	WorkerThreadPool.wait_for_task_completion(int(_build.task))
	var out: Array = _build.out
	_shapes[int(_build.k)] = out[0] if not out.is_empty() else RID()
	stats.shapes = _shapes.size()
	stats.build_ms = float(Time.get_ticks_usec() - int(_build.t0)) / 1000.0
	_build = {}

static func _shape_job(b: PackedByteArray, e: Array, out: Array) -> void :
	var p: int = e[0]
	var nv: int = e[1]
	var nt: int = e[2]
	var cell: float = e[3]
	var mn: Vector3 = e[4]
	var v: = PackedVector3Array()
	v.resize(nv)
	for i in nv:
		var q: = p + i * 6
		v[i] = mn + Vector3(b.decode_u16(q), b.decode_u16(q + 2), b.decode_u16(q + 4)) * cell
	var ip: = p + nv * 6
	var wide: = nv >= 65536
	var faces: = PackedVector3Array()
	faces.resize(nt * 3)
	for i in nt * 3:
		faces[i] = v[b.decode_u32(ip + i * 4) if wide else b.decode_u16(ip + i * 2)]
	var sh: = PhysicsServer3D.concave_polygon_shape_create()
	PhysicsServer3D.shape_set_data(sh, {"faces": faces, "backface_collision": true})
	out.append(sh)

func _body(sh: RID, xf: Transform3D) -> RID:
	var b: = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(b, sh)
	PhysicsServer3D.body_set_collision_layer(b, LAYER)
	PhysicsServer3D.body_set_collision_mask(b, 0)
	PhysicsServer3D.body_set_state(b, PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
	PhysicsServer3D.body_set_space(b, cam.get_world_3d().space)
	return b


func ray(from: Vector3, to: Vector3) -> float:
	if _bodies.is_empty():
		return -1.0
	var t0: = Time.get_ticks_usec()
	var q: = PhysicsRayQueryParameters3D.create(from, to, LAYER)
	q.hit_back_faces = true
	var r: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
	stats.ray_us = Time.get_ticks_usec() - t0
	return from.distance_to(r.position) if not r.is_empty() else -1.0

func clear() -> void :



	if _load_task >= 0:
		if WorkerThreadPool.is_task_completed(_load_task):
			WorkerThreadPool.wait_for_task_completion(_load_task)
		else:
			p_grave.append([_load_task, null])
		_load_task = -1
	if not _build.is_empty():
		var out: Array = _build.out
		if WorkerThreadPool.is_task_completed(int(_build.task)):
			WorkerThreadPool.wait_for_task_completion(int(_build.task))
			if not out.is_empty():
				PhysicsServer3D.free_rid(out[0])
		else:
			p_grave.append([int(_build.task), out])
		_build = {}
	for i in _bodies:
		PhysicsServer3D.free_rid(_bodies[i][0])
	_bodies.clear()
	for k in _shapes:
		if (_shapes[k] as RID).is_valid():
			PhysicsServer3D.free_rid(_shapes[k])
	_shapes.clear()
	_want.clear()
	_idx = {}
	_big = PackedInt32Array()
	_cand = PackedInt32Array()
	_ci = 0
	_krad.clear()
	_bytes = PackedByteArray()


static var p_grave: Array = []

static func p_drain() -> void :
	for i in range(p_grave.size() - 1, -1, -1):
		var g: Array = p_grave[i]
		if WorkerThreadPool.is_task_completed(int(g[0])):
			WorkerThreadPool.wait_for_task_completion(int(g[0]))
			if g[1] is Array and not (g[1] as Array).is_empty():
				PhysicsServer3D.free_rid(g[1][0])
			p_grave.remove_at(i)
