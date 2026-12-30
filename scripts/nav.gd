extends RefCounted
class_name SroNav





















const NAV_MAGIC: = 1447972173
const HEIGHTS_MAGIC: = 1179143501
const HEIGHT_SCALE: = 0.01
const CELL: = 8.0
const EPSILON: = 0.001
const PUSH_ROUNDS: = 4
const ESCAPE_RADII: Array[float] = [1.0, 2.0, 4.0, 8.0, 16.0]
const ESCAPE_ANGLES: = 16
const SLOPE_DEFAULT: = 1.2
const HEAD_CLEARANCE: = 0.75
const SURF_EPS: = 1e-06
const SURF_CELL: = 16.0
const FLOOR_UP_CAP: = 4.0
const FALSE_FLOOR_EPS: = 0.5
const HIGH_FLOOR_MARGIN: = 1.0
const WATER_SINK: = 1.5
const WATER_DEEP: = 4.5
const WALL_HALF: = 0.15
const WALL_CAP: = 4.0
const WALL_FLOOR_PAD: = 0.3
const PROTECT_PAD: = 0.1
const AABB_MARGIN: = 1e-07





const SURF_SUB: = 2
const TRI_BBOX_MARGIN: = 0.0001




const BS: = 10


var radius: = 0.5
var slope_up: = SLOPE_DEFAULT
var slope_down: = SLOPE_DEFAULT
var file_derived_flag: = 0
var derived_generated: = 0
var blocker_count: = 0
var file_blocker_count: = 0

var _b: = PackedFloat64Array()
var _circ: = PackedByteArray()

var _g_minx: = 0
var _g_minz: = 0
var _g_w: = 0
var _g_h: = 0
var _g_start: = PackedInt32Array()
var _g_items: = PackedInt32Array()

var _q: = PackedInt32Array()
var _qn: = 0
var _seen: = PackedInt32Array()
var _stamp: = 0


var _h_ox: = 0.0
var _h_oz: = 0.0
var _h_cell: = 3.0
var _h_cols: = 0
var _h_rows: = 0
var _heights: = PackedInt32Array()



const ST: = 13
var _st: = PackedFloat64Array()
var _s_cell: = SURF_CELL / SURF_SUB
var _st_patch: = PackedInt32Array()
var _s_ox: = 0.0
var _s_oz: = 0.0
var _s_cols: = 0
var _s_rows: = 0
var _s_start: = PackedInt32Array()
var _s_items: = PackedInt32Array()
var _has_surfaces: = false
var last_surface_id: = -1
var _last_terr: = 0.0


var _ovr: = PackedFloat64Array()

var _water: = PackedFloat64Array()
var _water_class: = PackedByteArray()


const WATER_CELL: = 64.0
var _w_minx: = 0
var _w_minz: = 0
var _w_w: = 0
var _w_h: = 0
var _w_start: = PackedInt32Array()
var _w_items: = PackedInt32Array()


var _surf_verts: Array[PackedFloat32Array] = []
var _surf_tris: Array[PackedInt32Array] = []
var _protect: = PackedFloat64Array()
var _derived_terrain_floor: = false


var out_x: = 0.0
var out_z: = 0.0
var out_y: = 0.0
var out_blocked: = false
var _px: = 0.0
var _pz: = 0.0
var _py: = 0.0
var _su: = 0.0
var _sd: = 0.0
var _f32: = PackedFloat32Array([0.0])








func load_zone(zone_dir: String, terrain: Object = null, keep_surfaces: = false) -> bool:
	_load_move_cfg(zone_dir + "/move.json")
	p213_load_hfix(zone_dir)
	if terrain != null and terrain.get("heights") != null and (terrain.heights as PackedInt32Array).size() > 0:
		_h_ox = terrain.origin_x
		_h_oz = terrain.origin_z
		_h_cell = terrain.cell
		_h_cols = terrain.cols
		_h_rows = terrain.rows
		_heights = terrain.heights
	elif not _load_heights(zone_dir + "/heights.bin"):
		push_error("nav: heights.bin missing/invalid in " + zone_dir)
		return false
	p_loaded_path = p24f_nav_path(zone_dir)
	return _load_nav(p_loaded_path, keep_surfaces)


func _load_move_cfg(path: String) -> void :
	if not FileAccess.file_exists(path):
		return
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(j) != TYPE_DICTIONARY:
		return
	var d: Dictionary = j
	radius = float(d.get("radius", 0.5))
	slope_up = float(d.get("slope_up", SLOPE_DEFAULT))
	slope_down = float(d.get("slope_down", SLOPE_DEFAULT))
	_ovr = PackedFloat64Array()
	for o in d.get("slope_overrides", []):
		for k in 6:
			_ovr.append(float(o[k]))
	_water = PackedFloat64Array()
	for w in d.get("water", []):
		for k in 5:
			_water.append(float(w[k]))
	_water_class = PackedByteArray()
	_water_class.resize(_water.size() / 5)
	_build_water_grid()
	_protect = PackedFloat64Array()
	for p in d.get("protect", []):
		_protect.append(float(p[0]))
		_protect.append(float(p[1]))
	_derived_terrain_floor = bool(d.get("derived_terrain_floor", false))



func _load_heights(path: String) -> bool:
	var bytes: = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 32 or bytes.decode_u32(0) != HEIGHTS_MAGIC or bytes.decode_u16(4) != 1:
		return false
	_h_ox = float(bytes.decode_s32(8))
	_h_oz = float(bytes.decode_s32(12))
	_h_cell = float(bytes.decode_u32(16))
	_h_cols = bytes.decode_u32(20)
	_h_rows = bytes.decode_u32(24)
	var count: = (_h_cols + 1) * (_h_rows + 1)
	if bytes.size() != 32 + count * 4:
		return false
	_heights = bytes.slice(32).to_int32_array()
	return true



func _load_nav(path: String, keep_surfaces: bool) -> bool:
	var bytes: = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 16 or bytes.decode_u32(0) != NAV_MAGIC or bytes.decode_u16(4) != 1:
		push_error("nav: bad nav.bin " + path)
		return false
	file_derived_flag = bytes.decode_u16(6)
	var nb: = bytes.decode_u32(8)
	var ns: = bytes.decode_u32(12)
	if bytes.size() < 16 + nb * 40:
		return false

	var rec: = bytes.slice(16, 16 + nb * 40)
	var fl: = rec.to_float32_array()
	var iv: = rec.to_int32_array()
	var b: = PackedFloat64Array()
	b.resize(nb * BS)
	var circ: = PackedByteArray()
	circ.resize(nb)
	for i in nb:
		var s: = i * 10
		var word: = iv[s + 3]
		var kind: = word & 255
		var flag: = (word >> 8) & 255
		var x: float = fl[s]
		var z: float = fl[s + 1]
		var rot: float = fl[s + 2]
		var hx: float = fl[s + 4]
		var hz: float = fl[s + 5]
		var ox: float = fl[s + 6]
		var oz: float = fl[s + 7]
		var co: = cos(rot)
		var si: = sin(rot)
		var o: = i * BS
		b[o] = x + ox * co + oz * si
		b[o + 1] = z - ox * si + oz * co
		b[o + 2] = co
		b[o + 3] = si
		b[o + 4] = hx
		b[o + 5] = hz
		b[o + 6] = fl[s + 8] if (flag & 1) else - INF
		b[o + 7] = fl[s + 9] if (flag & 2) else INF
		circ[i] = 1 if kind == 1 else 0

	var off: = 16 + nb * 40
	var verts_list: Array[PackedFloat32Array] = []
	var tris_list: Array[PackedInt32Array] = []
	for si in ns:
		if bytes.size() < off + 8:
			break
		var vc: = bytes.decode_u32(off)
		var tc: = bytes.decode_u32(off + 4)
		off += 8
		var vb: = vc * 12
		var tb: = tc * 12
		if bytes.size() < off + vb + tb:
			break
		verts_list.append(bytes.slice(off, off + vb).to_float32_array())
		tris_list.append(bytes.slice(off + vb, off + vb + tb).to_int32_array())
		off += vb + tb
	_surf_verts = verts_list
	_surf_tris = tris_list
	_b = b
	_circ = circ
	file_blocker_count = nb

	derived_generated = 0
	if file_derived_flag == 0 and not verts_list.is_empty():
		var w: = generate_derived_walls()
		var n: = w.size() / 7
		var nb2: = nb + n
		_b.resize(nb2 * BS)
		_circ.resize(nb2)
		for k in n:
			var o: = (nb + k) * BS
			var rot2: = w[k * 7 + 2]
			_b[o] = w[k * 7]
			_b[o + 1] = w[k * 7 + 1]
			_b[o + 2] = cos(rot2)
			_b[o + 3] = sin(rot2)
			_b[o + 4] = w[k * 7 + 3]
			_b[o + 5] = w[k * 7 + 4]
			_b[o + 6] = w[k * 7 + 5]
			_b[o + 7] = w[k * 7 + 6]
			_circ[nb + k] = 0
		derived_generated = n
	blocker_count = _circ.size()
	_build_grid()
	_build_surface_index()
	if not keep_surfaces:
		_surf_verts = []
		_surf_tris = []
	return true



func _build_grid() -> void :
	var b: = _b
	var n: = blocker_count
	var rng: = PackedInt32Array()
	rng.resize(n * 4)
	var mnx: = 1 << 30
	var mnz: = 1 << 30
	var mxx: = - (1 << 30)
	var mxz: = - (1 << 30)
	for i in n:
		var o: = i * BS
		var co: = b[o + 2]
		var si: = b[o + 3]
		var hx: = b[o + 4]
		var hz: = b[o + 5]
		var ax: float
		var az: float
		if _circ[i] == 1:
			ax = hx
			az = hx
		else:
			ax = absf(hx * co) + absf(hz * si)
			az = absf(hx * si) + absf(hz * co)
		b[o + 8] = ax
		b[o + 9] = az
		var x0: = floori((b[o] - ax) / CELL)
		var x1: = floori((b[o] + ax) / CELL)
		var z0: = floori((b[o + 1] - az) / CELL)
		var z1: = floori((b[o + 1] + az) / CELL)
		rng[i * 4] = x0
		rng[i * 4 + 1] = x1
		rng[i * 4 + 2] = z0
		rng[i * 4 + 3] = z1
		mnx = mini(mnx, x0)
		mxx = maxi(mxx, x1)
		mnz = mini(mnz, z0)
		mxz = maxi(mxz, z1)
	_b = b
	if n == 0:
		_g_w = 0
		_g_h = 0
		return
	_g_minx = mnx
	_g_minz = mnz
	_g_w = mxx - mnx + 1
	_g_h = mxz - mnz + 1
	var cnt: = PackedInt32Array()
	cnt.resize(_g_w * _g_h + 1)
	for i in n:
		for cx in range(rng[i * 4], rng[i * 4 + 1] + 1):
			var base: = (cx - mnx) * _g_h - mnz
			for cz in range(rng[i * 4 + 2], rng[i * 4 + 3] + 1):
				cnt[base + cz + 1] += 1
	for c in _g_w * _g_h:
		cnt[c + 1] += cnt[c]
	var fill: = cnt.duplicate()
	var items: = PackedInt32Array()
	items.resize(cnt[_g_w * _g_h])
	for i in n:
		for cx in range(rng[i * 4], rng[i * 4 + 1] + 1):
			var base: = (cx - mnx) * _g_h - mnz
			for cz in range(rng[i * 4 + 2], rng[i * 4 + 3] + 1):
				var c: = base + cz
				items[fill[c]] = i
				fill[c] += 1
	_g_start = cnt
	_g_items = items
	_seen = PackedInt32Array()
	_seen.resize(n)
	_stamp = 0
	_q.resize(1024)



func _build_surface_index() -> void :
	var st: = PackedFloat64Array()
	var patch: = PackedInt32Array()
	var mnx: = INF
	var mxx: = - INF
	var mnz: = INF
	var mxz: = - INF
	for pid in _surf_verts.size():
		var v: = _surf_verts[pid]
		var idx: = _surf_tris[pid]
		var i: = 0
		while i + 2 < idx.size():
			var a: = idx[i] * 3
			var bb: = idx[i + 1] * 3
			var c: = idx[i + 2] * 3
			i += 3
			var ax: float = v[a]
			var ay: float = v[a + 1]
			var az: float = v[a + 2]
			var bx: float = v[bb]
			var by: float = v[bb + 1]
			var bz: float = v[bb + 2]
			var cx: float = v[c]
			var cy: float = v[c + 1]
			var cz: float = v[c + 2]
			var det: = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
			if det > -1e-09 and det < 1e-09:
				continue
			var pa: = ((by - cy) * (az - cz) - (ay - cy) * (bz - cz)) / - det
			var pb: = ((by - cy) * (ax - cx) - (ay - cy) * (bx - cx)) / det
			var pc: = ay - pa * ax - pb * az
			var tminx: = minf(ax, minf(bx, cx))
			var tmaxx: = maxf(ax, maxf(bx, cx))
			var tminz: = minf(az, minf(bz, cz))
			var tmaxz: = maxf(az, maxf(bz, cz))
			st.append_array([ax, az, bx, bz, cx, cz, pa, pb, pc, tminx, tmaxx, tminz, tmaxz])
			patch.append(pid)
			mnx = minf(mnx, tminx)
			mxx = maxf(mxx, tmaxx)
			mnz = minf(mnz, tminz)
			mxz = maxf(mxz, tmaxz)
	_st = st
	_st_patch = patch
	var nt: = patch.size()
	_has_surfaces = nt > 0
	if not _has_surfaces:
		return

	_s_ox = floorf(mnx / SURF_CELL) * SURF_CELL
	_s_oz = floorf(mnz / SURF_CELL) * SURF_CELL
	_s_cols = maxi(1, ceili((mxx - _s_ox) / SURF_CELL)) * SURF_SUB
	_s_rows = maxi(1, ceili((mxz - _s_oz) / SURF_CELL)) * SURF_SUB
	var sc: = _s_cell
	var cnt: = PackedInt32Array()
	cnt.resize(_s_cols * _s_rows + 1)
	var rng: = PackedInt32Array()
	rng.resize(nt * 4)
	for t in nt:
		var o: = t * ST
		var x0: = maxi(0, floori((st[o + 9] - _s_ox) / sc))
		var x1: = mini(_s_cols - 1, floori((st[o + 10] - _s_ox) / sc))
		var z0: = maxi(0, floori((st[o + 11] - _s_oz) / sc))
		var z1: = mini(_s_rows - 1, floori((st[o + 12] - _s_oz) / sc))
		rng[t * 4] = x0
		rng[t * 4 + 1] = x1
		rng[t * 4 + 2] = z0
		rng[t * 4 + 3] = z1
		for cz in range(z0, z1 + 1):
			for cx in range(x0, x1 + 1):
				cnt[cz * _s_cols + cx + 1] += 1
	for c in _s_cols * _s_rows:
		cnt[c + 1] += cnt[c]
	var fill: = cnt.duplicate()
	var items: = PackedInt32Array()
	items.resize(cnt[_s_cols * _s_rows])
	for t in nt:
		for cz in range(rng[t * 4 + 2], rng[t * 4 + 3] + 1):
			for cx in range(rng[t * 4], rng[t * 4 + 1] + 1):
				var c: = cz * _s_cols + cx
				items[fill[c]] = t
				fill[c] += 1
	_s_start = cnt
	_s_items = items






func generate_derived_walls() -> PackedFloat64Array:
	var outw: = PackedFloat64Array()
	var pay: = radius + PROTECT_PAD

	var pg: = {}
	for i in _protect.size() / 2:
		var k: = Vector2i(floori(_protect[i * 2] / CELL), floori(_protect[i * 2 + 1] / CELL))
		if not pg.has(k):
			pg[k] = PackedInt32Array()
		var arr: PackedInt32Array = pg[k]
		arr.append(i)
		pg[k] = arr
	var hx32: = _fround(WALL_HALF)
	for pid in _surf_verts.size():
		var V: = _surf_verts[pid]
		var T: = _surf_tris[pid]
		if T.is_empty():
			continue
		var min_y: = INF
		var vi: = 1
		while vi < V.size():
			if V[vi] < min_y:
				min_y = V[vi]
			vi += 3

		var slot: = {}
		var en: = PackedInt32Array()
		var ep: = PackedInt32Array()
		var eq: = PackedInt32Array()
		var i: = 0
		while i + 2 < T.size():
			var tri: = [T[i], T[i + 1], T[i + 2]]
			for j in 3:
				var p: int = tri[j]
				var q: int = tri[(j + 1) % 3]
				var key: = p * 4294967296 + q if p < q else q * 4294967296 + p
				var s: Variant = slot.get(key)
				if s == null:
					slot[key] = en.size()
					en.append(1)
					ep.append(p)
					eq.append(q)
				else:
					en[s] += 1
			i += 3
		for e in en.size():
			if en[e] != 1:
				continue
			var a: = ep[e] * 3
			var bb: = eq[e] * 3
			var ax: float = V[a]
			var ay: float = V[a + 1]
			var az: float = V[a + 2]
			var bx: float = V[bb]
			var by: float = V[bb + 1]
			var bz: float = V[bb + 2]
			var ex: = bx - ax
			var ez: = bz - az
			var L: = _hypot(ex, ez)
			if L < 0.0001:
				continue
			var ky: = (ay + by) / 2.0
			var ymax: = _fround(ky - HEAD_CLEARANCE)
			var alt_y: = min_y
			if _derived_terrain_floor:
				alt_y = minf(minf(min_y, terrain_at(ax, az)), minf(terrain_at(bx, bz), 
					terrain_at((ax + bx) / 2.0, (az + bz) / 2.0)))
			var ymin: = _fround(maxf(alt_y, ky - WALL_CAP) - WALL_FLOOR_PAD)
			if not (ymax > ymin):
				continue
			var cx: = _fround((ax + bx) / 2.0)
			var cz: = _fround((az + bz) / 2.0)
			var rot: = _fround(atan2(ex, ez))
			var hz: = _fround(L / 2.0)
			if not (hz > 0.0):
				continue
			if not pg.is_empty() and _protect_hit(pg, cx, cz, cos(rot), sin(rot), hx32, hz, pay):
				continue
			outw.append_array([cx, cz, rot, hx32, hz, ymin, ymax])
	return outw



func _protect_hit(pg: Dictionary, cx: float, cz: float, co: float, si: float, hx: float, hz: float, pay: float) -> bool:
	var rx: = hx + pay
	var rz: = hz + pay
	var yari: = maxf(rx, rz)
	for gx in range(floori((cx - yari) / CELL), floori((cx + yari) / CELL) + 1):
		for gz in range(floori((cz - yari) / CELL), floori((cz + yari) / CELL) + 1):
			var arr: Variant = pg.get(Vector2i(gx, gz))
			if arr == null:
				continue
			for i in (arr as PackedInt32Array):
				var dx: = _protect[i * 2] - cx
				var dz: = _protect[i * 2 + 1] - cz
				var lx: = dx * co - dz * si
				var lz: = dx * si + dz * co
				if absf(lx) <= rx and absf(lz) <= rz:
					return true
	return false




func terrain_at(x: float, z: float) -> float:
	var cols: = _h_cols
	var rows: = _h_rows
	var d: = cols + 1
	var fx: = (x - _h_ox) / _h_cell
	var fz: = (z - _h_oz) / _h_cell
	if fx < 0.0:
		fx = 0.0
	elif fx > cols:
		fx = cols
	if fz < 0.0:
		fz = 0.0
	elif fz > rows:
		fz = rows
	var ci: = floori(fx)
	var ri: = floori(fz)
	if ci > cols - 1:
		ci = cols - 1
	if ri > rows - 1:
		ri = rows - 1
	var p: = fx - ci
	var m: = fz - ri
	var h: = ri * d + ci
	var g: = _heights[h]
	var a: = _heights[h + 1]
	var v: = _heights[h + d]
	var y: = _heights[h + d + 1]
	if p + m <= 1.0:
		return (g + (a - g) * p + (v - g) * m) * HEIGHT_SCALE
	return (y + (v - y) * (1.0 - p) + (a - y) * (1.0 - m)) * HEIGHT_SCALE






func sample_y(x: float, z: float, prev_y: float = NAN) -> float:
	if not _has_surfaces:
		last_surface_id = -1
		_last_terr = terrain_at(x, z)
		return _last_terr
	var terr: = terrain_at(x, z)
	_last_terr = terr
	if not is_nan(p218_floor) and (is_nan(prev_y) or prev_y < p218_floor - 2.0):
		prev_y = p218_floor
	var seed: = terr if is_nan(prev_y) else prev_y
	if seed == 0.0 and absf(terr) > 0.001:
		seed = terr
	return p218_clamp(_sample_y_seed(x, z, seed, terr))



func sample_y_raw(x: float, z: float, seed: float) -> float:
	return _sample_y_seed(x, z, seed, terrain_at(x, z))


func _sample_y_seed(x: float, z: float, prev: float, terr: float) -> float:
	if p213_top_floor:
		prev = maxf(prev, terr) + P213_TOP_SEED
	var tavan: = prev + HEAD_CLEARANCE
	var cik_cap: = prev + FLOOR_UP_CAP
	var best: = terr
	var best_id: = -1
	var has_floor: = best <= tavan
	var top: = - INF
	var top_id: = -1
	if _has_surfaces:
		var cx: = floori((x - _s_ox) / _s_cell)
		var cz: = floori((z - _s_oz) / _s_cell)
		if cx >= 0 and cx < _s_cols and cz >= 0 and cz < _s_rows:
			var c: = cz * _s_cols + cx
			var st: = _st
			var items: = _s_items
			var xm: = x + TRI_BBOX_MARGIN
			var xp: = x - TRI_BBOX_MARGIN
			var zm: = z + TRI_BBOX_MARGIN
			var zp: = z - TRI_BBOX_MARGIN
			for k in range(_s_start[c], _s_start[c + 1]):
				var t: = items[k]
				var o: = t * ST

				if xm < st[o + 9] or xp > st[o + 10] or zm < st[o + 11] or zp > st[o + 12]:
					continue
				var tax: = st[o]
				var taz: = st[o + 1]
				var tbx: = st[o + 2]
				var tbz: = st[o + 3]
				var tcx: = st[o + 4]
				var tcz: = st[o + 5]
				var s1: = (tbx - tax) * (z - taz) - (tbz - taz) * (x - tax)
				var s2: = (tcx - tbx) * (z - tbz) - (tcz - tbz) * (x - tbx)
				var s3: = (tax - tcx) * (z - tcz) - (taz - tcz) * (x - tcx)
				if (s1 < 0.0 or s2 < 0.0 or s3 < 0.0) and (s1 > 0.0 or s2 > 0.0 or s3 > 0.0):
					continue

				var cand: = st[o + 6] * x + st[o + 7] * z + st[o + 8]
				var pid: = _st_patch[t]
				var take: = false
				if cand <= tavan:
					take = ( not has_floor) or cand > best + SURF_EPS\
					or (absf(cand - best) <= SURF_EPS and best_id == -1)
					has_floor = true
				elif not has_floor:
					take = absf(cand - prev) < absf(best - prev) - SURF_EPS
				if take:
					best = cand
					best_id = pid
				if cand <= cik_cap + SURF_EPS and cand > top:
					top = cand
					top_id = pid

	if best_id >= 0 and top > best + HEAD_CLEARANCE and absf(best - terr) <= FALSE_FLOOR_EPS:
		best = top
		best_id = top_id
	last_surface_id = best_id
	if not p213_hfix.is_empty() and best_id >= 0:
		return best + p213_hfix_at(x, z, best)
	return best



func high_drop(prev_y: float, new_y: float, terr_new: float, terr_prev: float = NAN) -> bool:
	if not is_finite(prev_y) or not is_finite(new_y) or not is_finite(terr_new):
		return false
	if is_finite(terr_prev) and prev_y <= terr_prev + HIGH_FLOOR_MARGIN:
		return false
	return prev_y > terr_new + HIGH_FLOOR_MARGIN and new_y <= terr_new + FALSE_FLOOR_EPS\
	and prev_y - new_y > HEAD_CLEARANCE


func _build_water_grid() -> void :
	var n: = _water_class.size()
	_w_w = 0
	_w_h = 0
	if n == 0:
		return
	var mnx: = 1 << 30
	var mnz: = 1 << 30
	var mxx: = - (1 << 30)
	var mxz: = - (1 << 30)
	for i in n:
		mnx = mini(mnx, floori(_water[i * 5] / WATER_CELL))
		mnz = mini(mnz, floori(_water[i * 5 + 1] / WATER_CELL))
		mxx = maxi(mxx, floori(_water[i * 5 + 2] / WATER_CELL))
		mxz = maxi(mxz, floori(_water[i * 5 + 3] / WATER_CELL))
	_w_minx = mnx
	_w_minz = mnz
	_w_w = mxx - mnx + 1
	_w_h = mxz - mnz + 1
	var lists: Array[PackedInt32Array] = []
	lists.resize(_w_w * _w_h)
	for i in n:
		for gx in range(floori(_water[i * 5] / WATER_CELL), floori(_water[i * 5 + 2] / WATER_CELL) + 1):
			for gz in range(floori(_water[i * 5 + 1] / WATER_CELL), floori(_water[i * 5 + 3] / WATER_CELL) + 1):
				lists[(gx - mnx) * _w_h + (gz - mnz)].append(i)
	_w_start = PackedInt32Array()
	_w_start.resize(_w_w * _w_h + 1)
	_w_items = PackedInt32Array()
	for c in lists.size():
		_w_items.append_array(lists[c])
		_w_start[c + 1] = _w_items.size()



func water_floor(x: float, z: float) -> float:
	var en: = - INF
	var w: = _water
	if _w_w == 0:
		return en
	var gx: = floori(x / WATER_CELL) - _w_minx
	var gz: = floori(z / WATER_CELL) - _w_minz
	if gx < 0 or gx >= _w_w or gz < 0 or gz >= _w_h:
		return en
	var c: = gx * _w_h + gz
	for k in range(_w_start[c], _w_start[c + 1]):
		var i: = _w_items[k]
		var o: = i * 5
		if x < w[o] or x > w[o + 2] or z < w[o + 1] or z > w[o + 3]:
			continue
		if _water_classify(i) == 1:
			continue
		var t: = w[o + 4] - WATER_SINK
		if t > en:
			en = t
	return en



func _water_classify(i: int) -> int:
	if _water_class[i] != 0:
		return _water_class[i]
	var o: = i * 5
	var x0: = _water[o]
	var z0: = _water[o + 1]
	var x1: = _water[o + 2]
	var z1: = _water[o + 3]
	var nx: = maxi(1, ceili((x1 - x0) / _h_cell))
	var nz: = maxi(1, ceili((z1 - z0) / _h_cell))
	var esik: = _water[o + 4] - WATER_DEEP
	var res: = 1
	for a in nx + 1:
		var x: = x0 + (x1 - x0) * a / nx
		for bb in nz + 1:
			var z: = z0 + (z1 - z0) * bb / nz
			if terrain_at(x, z) < esik:
				res = 2
				break
		if res == 2:
			break
	_water_class[i] = res
	return res



func _slope_at(x: float, z: float) -> void :
	var o: = 0
	while o < _ovr.size():
		if x >= _ovr[o] and x <= _ovr[o + 2] and z >= _ovr[o + 1] and z <= _ovr[o + 3]:
			_su = _ovr[o + 4]
			_sd = _ovr[o + 5]
			return
		o += 6
	_su = slope_up
	_sd = slope_down



func _override_at(x: float, z: float) -> bool:
	var o: = 0
	while o < _ovr.size():
		if x >= _ovr[o] and x <= _ovr[o + 2] and z >= _ovr[o + 1] and z <= _ovr[o + 3]:
			return true
		o += 6
	return false





func _query(x: float, z: float, r: float) -> void :
	_qn = 0
	_stamp += 1
	var stamp: = _stamp
	var x0: = maxi(floori((x - r) / CELL), _g_minx)
	var x1: = mini(floori((x + r) / CELL), _g_minx + _g_w - 1)
	var z0: = maxi(floori((z - r) / CELL), _g_minz)
	var z1: = mini(floori((z + r) / CELL), _g_minz + _g_h - 1)
	for cx in range(x0, x1 + 1):
		var base: = (cx - _g_minx) * _g_h - _g_minz
		for cz in range(z0, z1 + 1):
			var c: = base + cz
			for k in range(_g_start[c], _g_start[c + 1]):
				var i: = _g_items[k]
				if _seen[i] == stamp:
					continue
				_seen[i] = stamp
				if _qn >= _q.size():
					_q.resize(_q.size() * 2)
				_q[_qn] = i
				_qn += 1




func _touches(i: int, x: float, z: float, y: float, r: float) -> bool:
	var o: = i * BS
	var b: = _b
	if y < b[o + 6] or y > b[o + 7]:
		return false
	var dx: = x - b[o]
	var dz: = z - b[o + 1]
	if absf(dx) >= b[o + 8] + r + AABB_MARGIN or absf(dz) >= b[o + 9] + r + AABB_MARGIN:
		return false
	return _hit(i, dx, dz, r)



func _hit(i: int, dx: float, dz: float, r: float) -> bool:
	var o: = i * BS
	var b: = _b
	if _circ[i] == 1:
		var t: = b[o + 4] + r
		return dx * dx + dz * dz < t * t
	var co: = b[o + 2]
	var si: = b[o + 3]
	var hx: = b[o + 4]
	var hz: = b[o + 5]
	var lx: = dx * co - dz * si
	var lz: = dx * si + dz * co
	var qx: = lx
	if qx > hx:
		qx = hx
	if qx < - hx:
		qx = - hx
	var qz: = lz
	if qz > hz:
		qz = hz
	if qz < - hz:
		qz = - hz
	var ex: = lx - qx
	var ez: = lz - qz
	return ex * ex + ez * ez < r * r



func is_blocked(x: float, z: float, y: float, r: float = -1.0) -> bool:
	if r < 0.0:
		r = radius
	if _g_w == 0:
		return false
	var x0: = maxi(floori((x - r) / CELL), _g_minx)
	var x1: = mini(floori((x + r) / CELL), _g_minx + _g_w - 1)
	var z0: = maxi(floori((z - r) / CELL), _g_minz)
	var z1: = mini(floori((z + r) / CELL), _g_minz + _g_h - 1)
	var b: = _b
	var items: = _g_items
	var start: = _g_start
	var rm: = r + AABB_MARGIN
	for cx in range(x0, x1 + 1):
		var base: = (cx - _g_minx) * _g_h - _g_minz
		for cz in range(z0, z1 + 1):
			var c: = base + cz
			for k in range(start[c], start[c + 1]):
				var i: = items[k]
				var o: = i * BS
				if y < b[o + 6] or y > b[o + 7]:
					continue
				var dx: = x - b[o]
				if absf(dx) >= b[o + 8] + rm:
					continue
				var dz: = z - b[o + 1]
				if absf(dz) >= b[o + 9] + rm:
					continue
				if _hit(i, dx, dz, r):
					return true
	return false



func _push_out(i: int, px: float, pz: float, r: float) -> void :
	var o: = i * BS
	var b: = _b
	var bcx: = b[o]
	var bcz: = b[o + 1]
	var hx: = b[o + 4]
	_px = px
	_pz = pz
	if _circ[i] == 1:
		var dx: = px - bcx
		var dz: = pz - bcz
		var d: = sqrt(dx * dx + dz * dz)
		var R: = hx + r
		if d >= R:
			return
		if d == 0.0:
			_px = bcx + R + EPSILON
			_pz = bcz
			return
		var k: = (R + EPSILON) / d
		_px = bcx + dx * k
		_pz = bcz + dz * k
		return
	var co: = b[o + 2]
	var si: = b[o + 3]
	var hz: = b[o + 5]
	var ddx: = px - bcx
	var ddz: = pz - bcz
	var lx: = ddx * co - ddz * si
	var lz: = ddx * si + ddz * co
	var wx: float
	var wz: float
	if absf(lx) <= hx and absf(lz) <= hz:
		if hx - absf(lx) <= hz - absf(lz):
			wx = (1.0 if lx >= 0.0 else -1.0) * (hx + r + EPSILON)
			wz = lz
		else:
			wx = lx
			wz = (1.0 if lz >= 0.0 else -1.0) * (hz + r + EPSILON)
	else:
		var qx: = maxf( - hx, minf(hx, lx))
		var qz: = maxf( - hz, minf(hz, lz))
		var ex: = lx - qx
		var ez: = lz - qz
		var d2: = sqrt(ex * ex + ez * ez)
		if d2 >= r:
			return
		var k2: = (r + EPSILON) / d2
		wx = qx + ex * k2
		wz = qz + ez * k2
	_px = bcx + wx * co + wz * si
	_pz = bcz - wx * si + wz * co




func _push_out_dir(i: int, px: float, pz: float, r: float, sx: float, sz: float) -> void :
	var o: = i * BS
	var b: = _b
	var bcx: = b[o]
	var bcz: = b[o + 1]
	var hx: = b[o + 4]
	_px = px
	_pz = pz
	if _circ[i] == 1:
		var dx: = px - bcx
		var dz: = pz - bcz
		var d: = sqrt(dx * dx + dz * dz)
		var R: = hx + r
		if d >= R:
			return
		var fx: = sx - bcx
		var fz: = sz - bcz
		var fl: = sqrt(fx * fx + fz * fz)
		if fl == 0.0:
			fx = 1.0
			fz = 0.0
		else:
			fx /= fl
			fz /= fl
		if d == 0.0 or dx * fx + dz * fz <= 0.0:
			_px = bcx + fx * (R + EPSILON)
			_pz = bcz + fz * (R + EPSILON)
			return
		var k: = (R + EPSILON) / d
		_px = bcx + dx * k
		_pz = bcz + dz * k
		return
	var co: = b[o + 2]
	var si: = b[o + 3]
	var hz: = b[o + 5]
	var ddx: = px - bcx
	var ddz: = pz - bcz
	var plx: = ddx * co - ddz * si
	var plz: = ddx * si + ddz * co
	var sdx: = sx - bcx
	var sdz: = sz - bcz
	var slx: = sdx * co - sdz * si
	var slz: = sdx * si + sdz * co
	var dis_x: = absf(slx) >= hx
	var dis_z: = absf(slz) >= hz
	var cX: float
	var cZ: float
	if absf(plx) <= hx and absf(plz) <= hz:
		var sgx: = 1.0 if (slx if dis_x else plx) >= 0.0 else -1.0
		var sgz: = 1.0 if (slz if dis_z else plz) >= 0.0 else -1.0
		var ux: = sgx * (hx + r + EPSILON)
		var uz: = sgz * (hz + r + EPSILON)
		if absf(ux - plx) <= absf(uz - plz):
			cX = ux
			cZ = plz
		else:
			cX = plx
			cZ = uz
	else:
		var qx: = maxf( - hx, minf(hx, plx))
		var qz: = maxf( - hz, minf(hz, plz))
		var ex: = plx - qx
		var ez: = plz - qz
		var d2: = sqrt(ex * ex + ez * ez)
		if d2 >= r:
			return
		var k2: = (r + EPSILON) / d2
		cX = qx + ex * k2
		cZ = qz + ez * k2
	if dis_x and (slx >= 0.0) != (cX >= 0.0):
		cX = (1.0 if slx >= 0.0 else -1.0) * (hx + r + EPSILON)
	if dis_z and (slz >= 0.0) != (cZ >= 0.0):
		cZ = (1.0 if slz >= 0.0 else -1.0) * (hz + r + EPSILON)
	_px = bcx + cX * co + cZ * si
	_pz = bcz - cX * si + cZ * co





func resolve_point_xz(x: float, z: float, y: float, r: float = -1.0) -> void :
	if r < 0.0:
		r = radius
	var px: = x
	var pz: = z
	for tur in PUSH_ROUNDS * 2:
		var pushed: = false
		_query(px, pz, r)
		for k in _qn:
			var i: = _q[k]
			if _touches(i, px, pz, y, r):
				_push_out(i, px, pz, r)
				px = _px
				pz = _pz
				pushed = true
		if not pushed:
			break
	out_x = px
	out_z = pz


func resolve_point(p: Vector2, y: float) -> Vector2:
	resolve_point_xz(p.x, p.y, y)
	return Vector2(out_x, out_z)





func escape_point_xz(x: float, z: float, y: float, r: float = -1.0) -> bool:
	if r < 0.0:
		r = radius
	resolve_point_xz(x, z, y, r)
	var px: = out_x
	var pz: = out_z
	var py: = sample_y(px, pz, y)
	if not is_blocked(px, pz, py, r):
		out_x = px
		out_z = pz
		out_y = py
		return true
	for R in ESCAPE_RADII:
		for i in ESCAPE_ANGLES:
			var a: = float(i) / ESCAPE_ANGLES * PI * 2.0
			var nx: = x + sin(a) * R
			var nz: = z + cos(a) * R
			var ny: = sample_y(nx, nz, y)
			if not is_blocked(nx, nz, ny, r):
				out_x = nx
				out_z = nz
				out_y = ny
				return true
	return false








func move_circle_xz(fx: float, fz: float, tx: float, tz: float, max_dist: float, y: float, r: float = -1.0) -> bool:
	if r < 0.0:
		r = radius
	var cx: = fx
	var cz: = fz
	var has_water: = _water_class.size() > 0

	if is_blocked(cx, cz, y, r):
		if not escape_point_xz(cx, cz, y, r):
			return _done(fx, fz, y, true)
		var ny0: = out_y
		var local: = _override_at(out_x, out_z)
		if (has_water and ny0 < water_floor(out_x, out_z)) or (local and absf(ny0 - y) > 3.0):
			return _done(fx, fz, y, true)
		y = ny0
		cx = out_x
		cz = out_z

	var kalan: = minf(max_dist, _hypot(tx - cx, tz - cz))
	if kalan == 0.0:
		return _done(cx, cz, y, false)
	var adim: = maxf(r, EPSILON * 2.0)
	var b: = _b
	var rm: = r + AABB_MARGIN
	if not is_nan(p218_floor) and (is_nan(y) or y < p218_floor - 2.0):
		y = sample_y(cx, cz, p218_floor)
	var gstart: = _g_start
	var gitems: = _g_items
	var gminx: = _g_minx
	var gminz: = _g_minz
	var gmaxx: = _g_minx + _g_w - 1
	var gmaxz: = _g_minz + _g_h - 1
	var gh: = _g_h
	var no_ovr: = _ovr.is_empty()
	var terr_cur: = NAN
	while kalan > 0.0:
		var boy: = minf(kalan, adim)
		var d: = _hypot(tx - cx, tz - cz)
		if d == 0.0:
			break
		var ax: float
		var az: float
		if d <= boy:
			ax = tx
			az = tz
		else:
			ax = cx + (tx - cx) * (boy / d)
			az = cz + (tz - cz) * (boy / d)
		var clean: = false
		for tur in PUSH_ROUNDS:
			var touched: = false



			_stamp += 1
			var stamp: = _stamp
			var x0: = maxi(floori((ax - r) / CELL), gminx)
			var x1: = mini(floori((ax + r) / CELL), gmaxx)
			var z0: = maxi(floori((az - r) / CELL), gminz)
			var z1: = mini(floori((az + r) / CELL), gmaxz)
			for gx in range(x0, x1 + 1):
				var base: = (gx - gminx) * gh - gminz
				for gz in range(z0, z1 + 1):
					var c: = base + gz
					for k in range(gstart[c], gstart[c + 1]):
						var i: = gitems[k]
						if _seen[i] == stamp:
							continue
						_seen[i] = stamp
						var o: = i * BS

						if y < b[o + 6] or y > b[o + 7]:
							continue
						var dx: = ax - b[o]
						if absf(dx) >= b[o + 8] + rm:
							continue
						var dz: = az - b[o + 1]
						if absf(dz) >= b[o + 9] + rm:
							continue
						if _hit(i, dx, dz, r):
							_push_out_dir(i, ax, az, r, cx, cz)
							ax = _px
							az = _pz
							touched = true
			if not touched:
				clean = true
				break
		if not clean and is_blocked(ax, az, y, r):
			return _done(cx, cz, y, true)

		var ux: = (tx - cx) / d
		var uz: = (tz - cz) / d
		if (ax - cx) * ux + (az - cz) * uz <= boy * 0.001:
			return _done(cx, cz, y, true)

		var ny: = sample_y(ax, az, y)
		var terr_new: = _last_terr
		var delta: = ny - y
		if no_ovr:
			_su = slope_up
			_sd = slope_down
		else:
			_slope_at(ax, az)
		if delta > _su * boy + EPSILON or - delta > _sd * boy + EPSILON\
		or (has_water and ny < water_floor(ax, az)):
			return _done(cx, cz, y, true)


		if y - ny > HEAD_CLEARANCE and y > terr_new + HIGH_FLOOR_MARGIN\
		and ny <= terr_new + FALSE_FLOOR_EPS and is_finite(y) and is_finite(ny):
			if is_nan(terr_cur):
				terr_cur = terrain_at(cx, cz)
			if not (y <= terr_cur + HIGH_FLOOR_MARGIN):
				return _done(cx, cz, y, true)

		if ny != y and is_blocked(ax, az, ny, r):
			return _done(cx, cz, y, true)
		y = ny
		cx = ax
		cz = az
		terr_cur = terr_new
		kalan -= boy
		if cx == tx and cz == tz:
			break
	return _done(cx, cz, y, false)



func move_circle(from: Vector2, to: Vector2, max_dist: float, y: float) -> Vector2:
	move_circle_xz(from.x, from.y, to.x, to.y, max_dist, y)
	return Vector2(out_x, out_z)


func _done(x: float, z: float, y: float, blocked: bool) -> bool:
	out_x = x
	out_z = z
	out_y = p218_clamp(y)
	out_blocked = blocked
	return blocked





static func _hypot(a: float, b: float) -> float:
	a = absf(a)
	b = absf(b)
	var mx: = maxf(a, b)
	if mx == INF:
		return INF
	if mx == 0.0:
		return 0.0
	var n: = a / mx
	var summand: = n * n
	var s: = summand
	var comp: = (s - 0.0) - summand
	n = b / mx
	summand = n * n - comp
	s = s + summand
	return sqrt(s) * mx



func _fround(v: float) -> float:
	_f32[0] = v
	return _f32[0]







var p24f_dev: = false

func p24f_nav_path(zone_dir: String) -> String:
	var p8: = zone_dir + "/nav_p8.bin"
	if p24f_dev and FileAccess.file_exists(p8):
		return p8
	return zone_dir + "/nav.bin"







var p213_hfix: = {}

func p213_load_hfix(zone_dir: String) -> void :
	p213_hfix = {}
	p213_top_floor = false
	var path: = zone_dir + "/height_fix.json"
	if not FileAccess.file_exists(path):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (j is Dictionary):
		return
	p213_top_floor = bool(j.get("topFloor", false))
	if not (j.get("cells") is Array):
		return
	for c in j.cells:
		if c is Array and c.size() >= 3:
			var k: = str(c[0])
			if not p213_hfix.has(k):
				p213_hfix[k] = []
			(p213_hfix[k] as Array).append([float(c[1]), float(c[2])])

func _p213_hfix_cell(ix: int, iz: int, y: float) -> float:
	var arr = p213_hfix.get("%d,%d" % [ix, iz])
	if arr == null:
		return 0.0
	for e in arr:
		if absf(float(e[0]) - y) <= 0.35:
			return float(e[1])
	return 0.0

func p213_hfix_at(x: float, z: float, y: float) -> float:
	var fx: = x * 2.0
	var fz: = z * 2.0
	var ix: = floori(fx)
	var iz: = floori(fz)
	var u: = fx - ix
	var v: = fz - iz
	var a: = _p213_hfix_cell(ix, iz, y)
	var b: = _p213_hfix_cell(ix + 1, iz, y)
	var c: = _p213_hfix_cell(ix, iz + 1, y)
	var d: = _p213_hfix_cell(ix + 1, iz + 1, y)
	if a == 0.0 and b == 0.0 and c == 0.0 and d == 0.0:
		return 0.0
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)




const P213_TOP_SEED: = 30.0
var p213_top_floor: = false






var p218_floor: = NAN

func p218_clamp(y: float) -> float:
	if is_nan(p218_floor) or is_nan(y):
		return y
	return maxf(y, p218_floor - 0.3)


var p_loaded_path: = ""
