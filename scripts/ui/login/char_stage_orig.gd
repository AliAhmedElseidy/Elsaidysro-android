extends "res://scripts/ui/login/char_stage.gd"











const O_ZONE: = "charsel_select"
const O_START: = Vector3(-15537.75, -4.14, 3842.1)
const O_END: = Vector3(-15547.65, -4.14, 3840.6)
const O_YAW0: = 3.2
const O_YAW1: = 3.35
const O_CAM: = Vector3(-15543.0, -2.25, 3843.0)
const O_FOV: = 40.0
const O_PROPS: = [["res://assets/charsel/box.glb", Vector3(-15528.75, -3.0, 3841.8), 3.0], 
	["res://assets/charsel/interface_idol_europe.glb", Vector3(-15528.45, -3.0, 3842.16), 3.31], 
	["res://assets/charsel/interface_idol_china.glb", Vector3(-15528.57, -3.0, 3841.74), 3.03], 
	["res://assets/charsel/interface_lizard.glb", Vector3(-15528.66, -3.0, 3841.74), 3.0]]

var _o_props: Array = []
var p56_t0: = 0.0
var p56_ready_ms: = -1.0

func start(m: Node) -> void :
	p56_t0 = float(Time.get_ticks_msec())
	p213r_state = ""
	if m != null and p213_near_saved < 0.0:
		p213_near_saved = float(m.cam.near)
		m.cam.near = P213_NEAR
	p56_ready_ms = -1.0
	super.start(m)
	if main != null and str(main.get("zone_loaded")) != O_ZONE and main.has_method("_zone_begin"):
		main._zone_begin(O_ZONE, Callable(), true)
	elif main != null and main.get("_zsw") is Dictionary and not (main._zsw as Dictionary).is_empty():
		main._zone_begin(O_ZONE)


func stop() -> void :
	for p in _o_props:
		if is_instance_valid(p):
			p.queue_free()
	_o_props.clear()
	if p213_near_saved > 0.0 and main != null:
		main.cam.near = p213_near_saved
		p213_near_saved = -1.0
	super.stop()

func _zone_ok() -> bool:
	var ok: bool = main != null and str(main.get("zone_loaded")) == O_ZONE and main.get("terrain") != null\
	and main.get("_zsw") is Dictionary and (main._zsw as Dictionary).is_empty()
	if not ok:
		return false


	var st = main.get("statics")
	var now: = float(Time.get_ticks_msec())
	if st != null and st.has_method("pending") and now - p56_t0 < 2500.0:
		if p213_pend_t0 != p56_t0:
			p213_pend_t0 = p56_t0
			p213_pend_max = 0
			p213_pend_n = -1
		var pn: = int(st.pending())
		if pn != p213_pend_n:
			p213_pend_n = pn
			p213_pend_at = now
		p213_pend_max = maxi(p213_pend_max, pn)
		if p213_pend_max == 0 or (pn > 0 and now - p213_pend_at < 400.0 and pn > p213_pend_max / 2):
			var mid: = (O_START + O_END) * 0.5
			if main.get("self_ent") != null:
				main.self_ent.bx = mid.x
				main.self_ent.bz = mid.z
			return false
	return true

func _build() -> void :
	if p217_building:
		return
	var tok: = p217_tok + 1
	await super._build()
	if p217_tok != tok or not ready_ or not active:
		return
	var n: = chars.size()
	var per: int = mini(4, maxi(1, n))
	for i in n:
		var k: = (i % 4) + 1
		var f: = float(k) / float(per + 1)
		var p: = O_START.lerp(O_END, f)
		var e: Dictionary = chars[i]
		e.home = Vector2(p.x, p.z)
		e.pos = e.home
		e.to = e.home
		e.heading = lerpf(O_YAW0, O_YAW1, f) + PI
		e["p56h"] = e.heading
		e["p213_yaw"] = lerpf(O_YAW0, O_YAW1, f)
		(e.node as Node3D).visible = i < 4
		_place(e)
	if _o_props.is_empty():
		for pr in O_PROPS:
			if ResourceLoader.exists(str(pr[0])):
				var ps = load(str(pr[0]))
				var node: Node3D = ps.instantiate() if ps is PackedScene else null
				if node != null:
					main.add_child(node)
					var v: Vector3 = pr[1]



					node.position = Vector3(v.x, v.y, - v.z)
					node.rotation.y = float(pr[2])
					node.scale = Vector3(-0.15, 0.15, 0.15)
					_o_props.append(node)
					p217_step("select prop %s" % str(pr[0]).get_file())
	p56_ready_ms = float(Time.get_ticks_msec()) - p56_t0
	var p213_ll = main.get("load_layer")
	if p213_ll != null:
		p213_ll.visible = false
	print("JOBSRO p56 original select stage ready in %d ms (zone %s, %d characters, %d props)" % [int(p56_ready_ms), O_ZONE, n, _o_props.size()])
	p217_step("select stage ready")
	p217_rebuild_if_needed()

func _frame_cam() -> void :
	var cam: Camera3D = main.cam
	cam.target = null
	cam.fov = O_FOV
	if p56_free.size() == 6:
		cam.global_position = Vector3(p56_free[0], p56_free[1], - p56_free[2])
		cam.look_at(Vector3(p56_free[3], p56_free[4], - p56_free[5]), Vector3.UP)
		return
	if p213r_frame(cam):
		return
	if p213_frame(cam):
		return
	if p56d_frame(cam):
		return
	var mid: = (O_START + O_END) * 0.5
	if main.get("self_ent") != null:
		main.self_ent.bx = mid.x
		main.self_ent.bz = mid.z


	var g: = _ground(mid.x, mid.z)
	var f: = Vector3(cos(P56_PITCH) * sin(P56_YAW), - sin(P56_PITCH), cos(P56_PITCH) * cos(P56_YAW))
	var tgt: = Vector3(O_CAM.x, g + P56_TGT_UP, O_CAM.z)
	var eye: = tgt - f * P56_DIST
	cam.global_position = Vector3(eye.x, eye.y, - eye.z)
	cam.look_at(Vector3(tgt.x, tgt.y, - tgt.z), Vector3.UP)
	var vp: = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(16, 9)
	var hf: = p56d_hfov(eye, f)
	cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(hf * 0.5)) * vp.y / maxf(1.0, vp.x)))


func select(i: int, instant: = false) -> void :
	p213_select(i, instant)
	p56d_select(i, instant)
	sel = i
	for e in chars:
		e.to = e.home
	set_process(true)
	moved.emit()


const P56_PITCH: = 0.1
const P56_YAW: = 3.0
const P56_DIST: = 4.5
const P56_TGT_UP: = 1.89
const P56_HFOV: = 70.0
var p56_free: Array = []



const P56D_HALF_W: = 1.0
const P56D_MARGIN: = 6.0

func p56d_hfov(eye: Vector3, f: Vector3) -> float:
	var fh: = Vector2(f.x, f.z).normalized()
	var worst: = deg_to_rad(P56_HFOV * 0.5)
	for e in chars:
		if not (e is Dictionary) or not (e.get("node") is Node3D) or not (e.node as Node3D).visible:
			continue
		var v: Vector2 = Vector2(float(e.home.x), float(e.home.y)) - Vector2(eye.x, eye.z)
		var depth: = v.dot(fh)
		if depth <= 0.1:
			continue
		var lat: = absf(fh.x * v.y - fh.y * v.x)
		worst = maxf(worst, atan((lat + P56D_HALF_W) / depth))
	return clampf(rad_to_deg(worst) * 2.0 + P56D_MARGIN, 40.0, 110.0)







const P56D_VFOV: = 42.0
const P56D_SAFE: = Rect2(0.05, 0.16, 0.9, 0.68)
const P56D_MOVE_MS: = 900.0
var p56d_focus: = -1
var _p56d_t0: = 0.0
var _p56d_from: = {}
var _p56d_last: = {}
var _p56d_over: = {}
var _p56d_over_key: = ""

func p56d_select(i: int, instant: bool) -> void :
	if instant or i < 0:
		p56d_focus = -1
		_p56d_from = {}
		return
	if i == p56d_focus:
		return
	_p56d_from = _p56d_last.duplicate()
	p56d_focus = i
	_p56d_t0 = float(Time.get_ticks_msec())

func _p56d_apply(cam: Camera3D, pose: Dictionary) -> void :
	cam.fov = float(pose.fov)
	cam.global_position = pose.eye
	cam.look_at(pose.tgt, Vector3.UP)
	_p56d_last = pose

func _p56d_fits(cam: Camera3D, safe: Rect2, idx: = -1) -> bool:
	var vs: = cam.get_viewport().get_visible_rect().size
	var r: = Rect2(safe.position * vs, safe.size * vs)
	for i in chars.size():
		if idx >= 0 and i != idx:
			continue
		var e: Dictionary = chars[i]
		if not (e.node as Node3D).visible:
			continue
		var p: Vector3 = (e.node as Node3D).global_position
		var right: = cam.global_transform.basis.x * P56D_HALF_W
		for q in [p + right, p - right, p + right + Vector3(0, float(e.h), 0), p - right + Vector3(0, float(e.h), 0)]:
			if cam.is_position_behind(q) or not r.has_point(cam.unproject_position(q)):
				return false
	return true

func _p56d_overview(cam: Camera3D) -> Dictionary:
	var vs: = cam.get_viewport().get_visible_rect().size
	var key: = "%d|%d|%d" % [int(vs.x), int(vs.y), chars.size()]
	if key == _p56d_over_key and not _p56d_over.is_empty():
		return _p56d_over
	var mid: = (O_START + O_END) * 0.5
	var g: = _ground(mid.x, mid.z)
	var f: = Vector3(cos(P56_PITCH) * sin(P56_YAW), - sin(P56_PITCH), cos(P56_PITCH) * cos(P56_YAW))
	var fg: = Vector3(f.x, f.y, - f.z)
	var tgt: = Vector3(O_CAM.x, g + 1.3, - O_CAM.z)
	var pose: = {}
	var d: = P56_DIST
	while d <= 30.0:
		pose = {"eye": tgt - fg * d, "tgt": tgt, "fov": P56D_VFOV}
		_p56d_apply(cam, pose)
		if _p56d_fits(cam, P56D_SAFE):
			break
		d += 0.3
	_p56d_over = pose
	_p56d_over_key = key
	return pose

func _p56d_focus_pose(cam: Camera3D, i: int) -> Dictionary:
	var e: Dictionary = chars[i]
	var c: Vector3 = (e.node as Node3D).global_position
	var h: = float(e.get("p56h", e.heading))
	var fwd: = Vector3(sin(h), 0.0, - cos(h))
	var look: = - fwd
	var right: = look.cross(Vector3.UP).normalized()
	var vs: = cam.get_viewport().get_visible_rect().size
	var aspect: = vs.x / maxf(1.0, vs.y)
	var tan_h: = tan(deg_to_rad(P56D_VFOV * 0.5)) * aspect
	var pose: = {}
	var d: = 4.0
	while d <= 16.0:
		var off: = d * tan_h * 0.46
		var tgt: = c + Vector3(0, float(e.h) * 0.5, 0) + right * off
		pose = {"eye": tgt - look * d + Vector3(0, d * 0.08, 0), "tgt": tgt, "fov": P56D_VFOV}
		_p56d_apply(cam, pose)
		if _p56d_fits(cam, Rect2(0.04, 0.16, 0.46, 0.68), i):
			break
		d += 0.25
	return pose

func p56d_frame(cam: Camera3D) -> bool:
	if not ready_ or chars.is_empty():
		return false
	var over: = _p56d_overview(cam)
	if p56d_focus < 0 or p56d_focus >= chars.size():
		_p56d_apply(cam, over)
		return true
	var foc: = _p56d_focus_pose(cam, p56d_focus)
	var t: = clampf((float(Time.get_ticks_msec()) - _p56d_t0) / P56D_MOVE_MS, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var a: Dictionary = _p56d_from if not _p56d_from.is_empty() else over
	_p56d_apply(cam, {"eye": (a.eye as Vector3).lerp(foc.eye, t), "tgt": (a.tgt as Vector3).lerp(foc.tgt, t), "fov": lerpf(float(a.fov), float(foc.fov), t)})
	return true


func _process_real(dt: float) -> void :
	if not ready_:
		if not _pending.is_empty() and _zone_ok():
			_build()
		return
	_frame_cam()
	for e in chars:
		var hh: = float(e.get("p56h", e.heading))
		if float(e.heading) != hh:
			e.heading = hh
			_place(e)
		if e.anim and str(e.anim.current_animation) != str(e.idle):
			_play(e, e.idle)
	moved.emit()







const P213_FOV: = 60.0
const P213_MOVE_MS: = 2000.0
const P213_CLOSE_DIST: = 1.2
var p213_focus: = -1
var _p213_t0: = 0.0
var _p213_from: = {}
var _p213_last: = {}

func p213_overview() -> Dictionary:
	var mid: = (O_START + O_END) * 0.5
	var g: = _ground(mid.x, mid.z)
	var f: = Vector3(cos(P56_PITCH) * sin(P56_YAW), - sin(P56_PITCH), cos(P56_PITCH) * cos(P56_YAW))
	var tgt: = Vector3(O_CAM.x, g + P56_TGT_UP, O_CAM.z)
	var eye: = tgt - f * P56_DIST
	return {"eye": Vector3(eye.x, eye.y, - eye.z), "tgt": Vector3(tgt.x, tgt.y, - tgt.z)}

func p213_close(i: int) -> Dictionary:
	var e: Dictionary = chars[i]
	var home: Vector2 = e.home
	var g: = _ground(home.x, home.y)
	var sc: = (e.node as Node3D).scale.y if e.get("node") is Node3D else 1.0
	var k: = 15.0 if bool((e.node as Node3D).get("female")) else 16.0
	var h: = g + (k * sc - 28.779 + 27.6) * 0.15
	var cy: = 0.3925 - float(e.get("p213_yaw", O_YAW0))
	var fwd: = Vector3(sin(cy), 0.0, cos(cy))
	var tgt: = Vector3(home.x + 0.3, h, home.y + 0.3)
	var eye: = tgt - fwd * P213_CLOSE_DIST
	return {"eye": Vector3(eye.x, eye.y, - eye.z), "tgt": Vector3(tgt.x, tgt.y, - tgt.z)}

func p213_select(i: int, instant: bool) -> void :
	var to: = i if i >= 0 and i < chars.size() and not instant else -1
	if to == p213_focus and not instant:
		return
	_p213_from = p213_key_a() if instant else _p213_last.duplicate()
	p213_focus = to
	_p213_t0 = float(Time.get_ticks_msec())

func p213_frame(cam: Camera3D) -> bool:
	if not ready_ or chars.is_empty():
		return false
	var mid: = (O_START + O_END) * 0.5
	if main.get("self_ent") != null:
		main.self_ent.bx = mid.x
		main.self_ent.bz = mid.z
	var want: = p213_close(p213_focus) if p213_focus >= 0 and p213_focus < chars.size() else p213_overview()
	var t: = clampf((float(Time.get_ticks_msec()) - _p213_t0) / P213_MOVE_MS, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var pose: = want
	if not _p213_from.is_empty() and t < 1.0:
		pose = {"eye": (_p213_from.eye as Vector3).lerp(want.eye, t), "tgt": (_p213_from.tgt as Vector3).lerp(want.tgt, t)}
	cam.fov = P213_FOV
	cam.global_position = pose.eye
	cam.look_at(pose.tgt, Vector3.UP)
	_p213_last = pose
	return true



func p213_key_a() -> Dictionary:
	var mid: = (O_START + O_END) * 0.5
	var g: = _ground(mid.x, mid.z)
	var f: = Vector3(cos(P56_PITCH) * sin(P56_YAW), - sin(P56_PITCH), cos(P56_PITCH) * cos(P56_YAW))
	var tgt: = Vector3(O_CAM.x, g + P56_TGT_UP, O_CAM.z + 6.0)
	var eye: = tgt - f * P56_DIST
	return {"eye": Vector3(eye.x, eye.y, - eye.z), "tgt": Vector3(tgt.x, tgt.y, - tgt.z)}


var p213_pend_n: = -1
var p213_pend_at: = 0.0
var p213_pend_max: = 0
var p213_pend_t0: = -1.0






const P213R_KEYS: = [[60.0, -15.0, 660.0, 0.1, 3.0], [100.0, 0.0, 625.0, -0.1, 2.2], [150.0, -10.0, 642.0, -0.01, 1.8], 
	[165.2, -33.9, 640.3, 0.62, 2.53]]
const P213R_STEP: = 5.0 / 3.0
const P213R_IDOL: = {"european": [168.5, -34.9, 639.1], "chinese": [165.8, -35.1, 636.7]}
var p213r_state: = ""
var p213r_choice: = ""
var _p213r_keys: Array = []
var _p213r_t0: = 0.0

static func p213r_pose(lx: float, ly: float, lz: float, pitch: float, yaw: float) -> Array:
	var tgt: = Vector3(0.15 * (81.0 * 1920.0 + lx) - 38880.0, 0.15 * ly, 0.15 * (105.0 * 1920.0 + lz) - 26496.0)
	var f: = Vector3(cos(pitch) * sin(yaw), - sin(pitch), cos(pitch) * cos(yaw))
	var eye: = tgt - f * 4.5
	return [Vector3(eye.x, eye.y, - eye.z), Vector3(tgt.x, tgt.y, - tgt.z)]

func _p213r_set(keys: Array, state: String) -> void :
	_p213r_keys = keys
	_p213r_t0 = float(Time.get_ticks_msec())
	p213r_state = state
	set_process(true)

func p213r_begin() -> void :
	var ks: Array = []
	for i in P213R_KEYS.size():
		var k: Array = P213R_KEYS[i]
		var po: = p213r_pose(k[0], k[1], k[2], k[3], k[4])
		if i == 0 and not _p213_last.is_empty():
			po = [_p213_last.eye, _p213_last.tgt]
		if i == P213R_KEYS.size() - 1:
			po = p213r_close()
		ks.append([i * P213R_STEP, po[0], po[1]])
	p213r_choice = ""
	_p213r_set(ks, "fly")

func p213r_cancel() -> void :
	var ks: Array = []
	for i in P213R_KEYS.size():
		var k: Array = P213R_KEYS[P213R_KEYS.size() - 1 - i]
		var po: = p213r_pose(k[0], k[1], k[2], k[3], k[4])
		if i == 0:
			po = p213r_close()
		ks.append([i * P213R_STEP, po[0], po[1]])
	_p213r_set(ks, "back")

func p213r_choose(r: String) -> void :
	if p213r_state != "pick" or not P213R_IDOL.has(r):
		return
	var k3: Array = P213R_KEYS[3]
	var a: = p213r_close()
	var c: Array = P213R_IDOL[r]
	var b: = p213r_pose(c[0], c[1], c[2], k3[3], k3[4])
	p213r_choice = r
	_p213r_set([[0.0, a[0], a[1]], [1.0, b[0], b[1]]], "go")


func p213r_progress() -> float:
	if _p213r_keys.is_empty():
		return 0.0
	var tot: = float(_p213r_keys[-1][0])
	return clampf((float(Time.get_ticks_msec()) - _p213r_t0) / 1000.0 / maxf(0.001, tot), 0.0, 1.0)

func _p213r_sample(t: float, j: int) -> Vector3:
	var n: = _p213r_keys.size()
	if t <= float(_p213r_keys[0][0]):
		return _p213r_keys[0][j]
	if t >= float(_p213r_keys[n - 1][0]):
		return _p213r_keys[n - 1][j]
	var i: = 0
	while i < n - 2 and t > float(_p213r_keys[i + 1][0]):
		i += 1
	var u: = clampf((t - float(_p213r_keys[i][0])) / maxf(0.001, float(_p213r_keys[i + 1][0]) - float(_p213r_keys[i][0])), 0.0, 1.0)
	var p0: Vector3 = _p213r_keys[maxi(0, i - 1)][j]
	var p1: Vector3 = _p213r_keys[i][j]
	var p2: Vector3 = _p213r_keys[i + 1][j]
	var p3: Vector3 = _p213r_keys[mini(n - 1, i + 2)][j]
	return 0.5 * ((2.0 * p1) + ( - p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + ( - p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u)

func p213r_frame(cam: Camera3D) -> bool:
	if p213r_state == "" or _p213r_keys.is_empty() or not ready_:
		return false
	var t: = (float(Time.get_ticks_msec()) - _p213r_t0) / 1000.0
	var eye: = _p213r_sample(t, 1)
	var tgt: = _p213r_sample(t, 2)
	cam.fov = P213_FOV
	cam.global_position = eye
	cam.look_at(tgt, Vector3.UP)
	if t >= float(_p213r_keys[-1][0]):
		match p213r_state:
			"fly":
				p213r_state = "pick"
			"go":
				p213r_state = "done"
			"back":
				p213r_state = ""
				p213_focus = -1
				_p213_from = {}
				_p213_last = {"eye": eye, "tgt": tgt}
	return true


func p213r_idol_screen(r: String) -> Dictionary:
	var i: = 1 if r == "european" else 2
	if i >= O_PROPS.size():
		return {}
	var ab: = p213r_mesh_box(i)
	var v: Vector3 = O_PROPS[i][1]
	var p: = Vector3(v.x, _ground(v.x, v.z) + 0.35, - v.z)
	if ab.size != Vector3.ZERO:
		p = Vector3(ab.get_center().x, ab.end.y + 0.05, ab.get_center().z)
	var cam: Camera3D = main.cam
	if cam.is_position_behind(p):
		return {}
	return {"pos": cam.unproject_position(p)}


func p213r_mesh_box(i: int) -> AABB:
	if i >= _o_props.size() or not is_instance_valid(_o_props[i]):
		return AABB()
	var ab: = AABB()
	var first: = true
	for mi in (_o_props[i] as Node).find_children("*", "MeshInstance3D", true, false):
		var g: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		ab = g if first else ab.merge(g)
		first = false
	return ab


const P213R_CLOSE_DIST: = 1.15
func p213r_close() -> Array:
	var a: = p213r_mesh_box(1)
	var b: = p213r_mesh_box(2)
	var k3: Array = P213R_KEYS[3]
	if a.size == Vector3.ZERO or b.size == Vector3.ZERO:
		return p213r_pose(k3[0], k3[1], k3[2], k3[3], k3[4])
	var tgt: = (a.get_center() + b.get_center()) * 0.5
	var pitch: = float(k3[3])

	var d: = Vector3(a.get_center().x - b.get_center().x, 0.0, a.get_center().z - b.get_center().z)
	if d.length() < 0.001:
		d = Vector3(1, 0, 0)
	d = d.normalized()
	var fh: = Vector3(d.z, 0.0, - d.x)
	var f: = Vector3(cos(pitch) * fh.x, - sin(pitch), cos(pitch) * fh.z)
	return [tgt - f * P213R_CLOSE_DIST, tgt]




const P213_NEAR: = 0.15
var p213_near_saved: = -1.0
