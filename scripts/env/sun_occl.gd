extends RefCounted








const TEST_S: = 0.25
const FADE_S: = 0.2
const RAY_U: = 600.0
const STATIC_U: = 300.0

static var _vis: = 1.0
static var _f: = 1.0
static var _acc: = 1000000000.0
static var _frame: = -1
static var _ms: = 0

static func factor(any: Node, cam: Camera3D, sun_pos: Vector3) -> float:
	var fr: = Engine.get_process_frames()
	if fr == _frame:
		return _f * _horizon(sun_pos)
	_frame = fr
	var now: = Time.get_ticks_msec()
	var dt: = clampf((now - _ms) / 1000.0, 0.0, 0.1)
	_ms = now
	_acc += dt
	if _scan_i < 0 and _acc >= TEST_S and cam != null:
		_acc = 0.0
		_o = cam.global_position
		_d = Vector3(sun_pos.x, sun_pos.y, - sun_pos.z).normalized()
		if _hidden(any, _o, _d):
			_vis = 0.0
		else:
			_scan_i = 0
	if _scan_i >= 0:
		_scan_step()
	_f = move_toward(_f, _vis, dt / FADE_S)
	return _f * _horizon(sun_pos)

static func _horizon(sp: Vector3) -> float:
	return smoothstep(-0.02, 0.1, sp.y)

static func _hidden(any: Node, o: Vector3, d: Vector3) -> bool:
	var main = any.get_tree().root.get_node_or_null("Main") if any != null and any.is_inside_tree() else null
	if main == null:
		return false
	var terrain = main.get("terrain")
	if terrain != null and terrain.has_method("height_at"):
		var t: = 3.0
		while t < RAY_U:
			var p: = o + d * t
			if float(terrain.height_at(p.x, - p.z)) > p.y:
				return true
			t *= 1.25
	var st = main.get("statics")
	var live = st.get("_live") if st != null else null
	if live is Dictionary:
		var lver: int = int(st.get("p_live_ver")) if st.get("p_live_ver") != null else (live as Dictionary).size()
		if lver != _bb_n:
			_bb_n = lver
			_bb.clear()
			var budget: = NEW_PER_TEST
			for k in live:
				var n = live[k]
				if n == null or not is_instance_valid(n):
					continue
				var bb: = AABB()
				if (n as Node).has_meta("p21x_aabb") and (n as Node).get_meta("p21x_at", Vector3.INF) == (n as Node3D).global_position:
					bb = (n as Node).get_meta("p21x_aabb")
				elif budget > 0:
					budget -= 1
					bb = _bounds(n)
				else:
					_bb_n = -1
					continue
				if bb.size != Vector3.ZERO:
					_bb.append(bb)
	return false


static func _scan_step() -> void :
	var to: = _o + _d * RAY_U
	var r2: = STATIC_U * STATIC_U
	var end: = mini(_scan_i + SLICE, _bb.size())
	for i in range(_scan_i, end):
		var bb: AABB = _bb[i]
		if bb.get_center().distance_squared_to(_o) < r2 and bb.intersects_segment(_o, to):
			_vis = 0.0
			_scan_i = -1
			return
	_scan_i = end
	if _scan_i >= _bb.size():
		_vis = 1.0
		_scan_i = -1

static func _bounds(n: Node3D) -> AABB:
	var out: = AABB()
	var first: = true
	for c in n.find_children("*", "VisualInstance3D", true, false):
		var b: AABB = (c as VisualInstance3D).global_transform * (c as VisualInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	if not first:
		var g: = out.size * 0.15
		out = AABB(out.position + Vector3(g.x, 0.0, g.z), out.size - Vector3(g.x * 2.0, g.y, g.z * 2.0))
	n.set_meta("p21x_aabb", out)
	n.set_meta("p21x_at", n.global_position)
	return out

static var _bb: Array = []
static var _bb_n: = -1
const SLICE: = 100
const NEW_PER_TEST: = 24
static var _scan_i: = -1
static var _o: = Vector3.ZERO
static var _d: = Vector3.UP
