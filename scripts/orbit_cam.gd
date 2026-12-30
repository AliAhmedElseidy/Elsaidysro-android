extends Camera3D



var target: Node3D
var yaw: = 0.0
var pitch: = 0.55
var dist: = 14.0
var min_dist: = 6.0
var max_dist: = 36.0
var zoom_step: = 1.5






const CHAR_H: = 2.7
const PIVOT_NEAR: = 0.65
const PIVOT_FAR: = 0.6
const DEFAULT_DIST: = 12.5
const DEFAULT_PITCH: = 0.1675

func pivot_height() -> float:
	var t: = clampf((dist - min_dist) / maxf(0.01, DEFAULT_DIST - min_dist), 0.0, 1.0)
	return CHAR_H * lerpf(PIVOT_NEAR, PIVOT_FAR, t)

var _touches: = {}


static func dp_scale() -> float:
	if not (OS.get_name() in ["Android", "iOS"]):
		return 3.0
	return maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
var _pinch_d: = 0.0

func _unhandled_input(ev: InputEvent) -> void :
	var gate: UiRoot = UiRoot.instance
	if gate != null and (ev is InputEventScreenTouch or ev is InputEventScreenDrag) and gate.owns(ev.index):
		_touches.erase(ev.index)
		return
	if ev is InputEventScreenTouch:


		if ev.pressed and not (gate != null and gate.captures(ev.position)):
			_touches[ev.index] = ev.position
			p_cam_start[ev.index] = ev.position
			p_cam_live.erase(ev.index)
		elif not ev.pressed:
			_touches.erase(ev.index)
			p_cam_start.erase(ev.index)
			p_cam_live.erase(ev.index)
		_pinch_d = 0.0
	elif ev is InputEventScreenDrag and _touches.has(ev.index):
		if _touches.size() == 1 and not p_cam_dragging(ev.index, ev.position):
			pass
		elif _touches.size() == 1:

			var s: = 3.0 / dp_scale()
			yaw -= ev.relative.x * 0.006 * s
			pitch = clampf(pitch + ev.relative.y * 0.004 * s, P408_PITCH_MIN, 1.35)
		elif _touches.size() == 2:
			_touches[ev.index] = ev.position
			var k: Array = _touches.keys()
			var d: float = (_touches[k[0]] as Vector2).distance_to(_touches[k[1]])
			if _pinch_d > 0.0:
				dist = clampf(dist * pow(_pinch_d / maxf(d, 1.0), zoom_step / 1.5), min_dist, max_dist)
			_pinch_d = d
		_touches[ev.index] = ev.position
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT:
		p_cam_right = ev.pressed and p_cam_pc() and not (gate != null and gate.captures(ev.position))
	elif ev is InputEventMouseMotion and p_cam_right:
		if (ev.button_mask & MOUSE_BUTTON_MASK_RIGHT) == 0:
			p_cam_right = false
		else:
			yaw -= ev.relative.x * 0.006
			pitch = clampf(pitch + ev.relative.y * 0.004, P408_PITCH_MIN, 1.35)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(min_dist, dist * pow(0.9, zoom_step / 1.5))
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(max_dist, dist * pow(1.1, zoom_step / 1.5))

func _process(dt: float) -> void :
	if target == null:
		return
	var c: = target.global_position + Vector3(0, p408_pivot() if p408_on else pivot_height(), 0)
	var off: = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * (p408_boom(c, dt) if p408_on else dist)
	global_position = c + off
	if p408_on:
		p408_lift(c)
	look_at(c, Vector3.UP)
	if _shake_left > 0.0:

		_shake_left -= dt * 1000.0
		_shake_step -= dt * 1000.0
		if _shake_step <= 0.0:
			_shake_step = 33.0
			var k: = clampf(_shake_left / maxf(1.0, _shake_ms), 0.0, 1.0)
			_shake_off = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake_amp * k
		global_position += global_basis * _shake_off



var _shake_amp: = 0.0
var _shake_ms: = 0.0
var _shake_left: = 0.0
var _shake_step: = 0.0
var _shake_off: = Vector3.ZERO
func shake(amp: float, ms: float) -> void :
	if _shake_left > 0.0 and amp < _shake_amp * (_shake_left / maxf(1.0, _shake_ms)):
		return
	_shake_amp = amp
	_shake_ms = ms
	_shake_left = ms
	_shake_step = 0.0


func ground_basis() -> Array:
	var fwd: = Vector3( - sin(yaw), 0, - cos(yaw))
	var right: = Vector3(cos(yaw), 0, - sin(yaw))
	return [fwd, right]






const P408_Ent: = preload("res://scripts/entity.gd")
const P408_PITCH_MIN: = -1.0708
static var p408_on: = true
const P408_CLEAR: = 0.25
const P408_BACK: = 0.75
const P408_MIN_BOOM: = 1.2
const P408_OUT_RATE: = 6.0
var _p408_boom: = -1.0

func p408_ground(p: Vector3) -> float:
	if p.is_equal_approx(_p408_gp):
		return _p408_gv
	_p408_gp = p
	_p408_gv = _p408_ground_raw(p)
	return _p408_gv

func _p408_ground_raw(p: Vector3) -> float:
	var bx: = p.x
	var bz: = - p.z
	var sy: float = target.global_position.y if target != null else NAN
	var nv = P408_Ent.nav
	if nv != null and nv.has_method("sample_y"):
		return float(nv.sample_y(bx, bz, sy))
	var tr = target.get("terrain") if target != null else null
	if tr != null and tr.has_method("height_at"):
		return float(tr.height_at(bx, bz))
	return - INF





func p408_cap(want: float) -> float:
	if pitch >= 0.0:
		return want
	var l: = 40.0 + 110.0 * (1.0 - sin(PI * 0.5 * ( - pitch) / 0.9))
	return minf(want, maxf(min_dist, max_dist * l / 150.0))

func _p408_under(q: Vector3) -> bool:
	return q.y < p408_ground(q)

func p408_boom(c: Vector3, dt: float) -> float:
	var p408_t0: = Time.get_ticks_usec()
	var dir: = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var want: = p408_cap(dist)
	if p408_reuse(c):
		want = _p408_kw
		return _p408_ease(want, dt, p408_t0)
	var t: = P408_BACK
	var prev: = t
	var hit: = -1.0
	if p408_coarse_clear(c, dir, want):
		t = want
	while t < want:
		t = minf(want, t + 0.5)
		if _p408_under(c + dir * t):
			var lo: = prev
			var hi: = t
			for i in 8:
				var mid: = (lo + hi) * 0.5
				if _p408_under(c + dir * mid):
					hi = mid
				else:
					lo = mid
			hit = lo
			break
		prev = t
	if hit >= 0.0:
		want = maxf(P408_MIN_BOOM, hit - P408_BACK)
	want = p408c_objects(c, dir, want)
	p408_keep(c, want)
	if _p408_boom < 0.0 or want < _p408_boom:
		_p408_boom = want
	else:
		_p408_boom = minf(want, _p408_boom + (want - _p408_boom) * minf(1.0, dt * P408_OUT_RATE))
	p408_us += Time.get_ticks_usec() - p408_t0
	p408_n += 1
	return _p408_boom


func p408_lift(c: Vector3) -> void :
	var g: = p408_ground(global_position)
	if is_finite(g) and global_position.y < g + P408_CLEAR:
		global_position.y = g + P408_CLEAR



func p408_pivot() -> float:
	var d: = dist if _p408_boom < 0.0 else minf(dist, _p408_boom)
	var t: = clampf((d - min_dist) / maxf(0.01, DEFAULT_DIST - min_dist), 0.0, 1.0)
	return CHAR_H * lerpf(PIVOT_NEAR, PIVOT_FAR, t)



const P408C: = preload("res://scripts/cam_collide.gd")
const P408C_BACK: = 1.5
static var p408c_on: = true
var _p408c = null

func p408c_objects(c: Vector3, dir: Vector3, want: float) -> float:
	if not p408c_on or target == null or not is_inside_tree():
		return want
	if _p408c == null:
		_p408c = P408C.new()
		_p408c.cam = self
	_p408c.tick(target.global_position)
	var h: float = _p408c.ray(c + dir * P408_BACK, c + dir * want)
	if h >= 0.0:
		return maxf(P408_MIN_BOOM, minf(want, P408_BACK + h - P408C_BACK))
	return want

func _exit_tree() -> void :
	if _p408c != null:
		_p408c.clear()



func p408_coarse_clear(c: Vector3, dir: Vector3, want: float) -> bool:
	for f in [0.33, 0.66, 1.0]:
		var q: Vector3 = c + dir * want * f
		if q.y < p408_ground(q) + 0.6:
			return false
	return true


var p408_us: = 0
var p408_n: = 0

func p408_stat() -> String:
	var s: = "JOBSRO p408stat camera %.1f us/frame over %d frames, collision %s" % [float(p408_us) / maxf(1.0, p408_n), p408_n, 
		str(_p408c.stats) if _p408c != null else "off"]
	p408_us = 0
	p408_n = 0
	return s





var _p408_gp: = Vector3(INF, INF, INF)
var _p408_gv: = 0.0
var _p408_kc: = Vector3(INF, INF, INF)
var _p408_kyaw: = INF
var _p408_kpitch: = INF
var _p408_kdist: = INF
var _p408_kbodies: = -1
var _p408_kw: = 0.0
var _p408_skip: = 0

func p408_reuse(c: Vector3) -> bool:
	if _p408c != null and target != null and p408c_on:
		_p408c.tick(target.global_position)
	var bodies: int = int(_p408c.stats.bodies) if _p408c != null else 0
	if yaw != _p408_kyaw or pitch != _p408_kpitch or dist != _p408_kdist or bodies != _p408_kbodies:
		return false
	if c.is_equal_approx(_p408_kc):
		return true
	_p408_skip += 1
	return _p408_skip % 3 != 0

func p408_keep(c: Vector3, want: float) -> void :
	_p408_kc = c
	_p408_kyaw = yaw
	_p408_kpitch = pitch
	_p408_kdist = dist
	_p408_kbodies = int(_p408c.stats.bodies) if _p408c != null else 0
	_p408_kw = want
	_p408_skip = 0

func _p408_ease(want: float, dt: float, t0: int) -> float:
	if _p408_boom < 0.0 or want < _p408_boom:
		_p408_boom = want
	else:
		_p408_boom = minf(want, _p408_boom + (want - _p408_boom) * minf(1.0, dt * P408_OUT_RATE))
	p408_us += Time.get_ticks_usec() - t0
	p408_n += 1
	return _p408_boom






const P_CAM_DRAG_PX: = 8.0
var p_cam_start: = {}
var p_cam_live: = {}
var p_cam_right: = false
var _p_cam_pc: = -1

func p_cam_pc() -> bool:
	if _p_cam_pc < 0:
		_p_cam_pc = 1 if get_node_or_null("/root/PcLayer") != null and OS.get_name() == "Windows" else 0
	return _p_cam_pc == 1

func p_cam_dragging(idx: int, pos: Vector2) -> bool:
	if p_cam_pc():
		return false
	if p_cam_live.has(idx):
		return true
	if (p_cam_start.get(idx, pos) as Vector2).distance_to(pos) > P_CAM_DRAG_PX:
		p_cam_live[idx] = true
		return true
	return false
