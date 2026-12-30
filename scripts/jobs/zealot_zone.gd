extends Node




const ZONE: = "zealot_hideout"

var main: Node = null
var on: = false
var room: = -1
var _data: = {}
var _t: Timer = null
var _hooked: = false
var _pa: = -1
var _pb: = -1
var _blocks: = {}
var _lights: = {}
var _omni: OmniLight3D = null
var _lv2: = false
var _sun_saved = null

func _ready() -> void :
	var lp: = p411_lights
	var lj = JSON.parse_string(FileAccess.get_file_as_string(lp)) if FileAccess.file_exists(lp) else null
	if lj is Dictionary:
		_lv2 = int(lj.get("version", 1)) >= 2
		for bk in lj.get("blocks", []):
			_blocks[str(bk.block)] = bk
		for l in lj.get("lights", []):
			if not _lights.has(str(l.block)):
				_lights[str(l.block)] = []
			_lights[str(l.block)].append(l)
	var p: = p411_data
	var j = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
	_data = j if j is Dictionary else {}
	p123_set(float((_data.get("env", {}) as Dictionary).get("lift", 0.25)))
	_t = Timer.new()
	_t.wait_time = 0.5
	_t.timeout.connect(_tick)
	add_child(_t)
	_t.start()

func _tick() -> void :
	main = get_tree().current_scene if get_tree() != null else null
	if main == null or main.get("zone_loaded") == null:
		return
	var inside: = str(main.zone_loaded) == p411_zone
	if inside != on:
		on = inside
		room = -1
		var ec = main.get("env_ctl")
		if on:
			if ec != null and not _hooked and ec.has_signal("env_updated"):
				ec.env_updated.connect( func(_c): _apply())
				_hooked = true
			if ec != null and ec.get("sky") != null:
				ec.sky.visible = false
		else:
			if ec != null:
				if ec.get("sky") != null:
					ec.sky.visible = true
				if ec.has_method("force_next"):
					ec.force_next()
			_music(false)
			p119_leave()
			_pa = -1
			_pb = -1
			_portals(-1)
	if not on:
		return
	_music(true)
	if main.get("terrain") != null and main.terrain.visible:
		main.terrain.visible = false
	var se = main.get("self_ent")
	var rooms: Array = _data.get("rooms", [])
	if se == null or rooms.is_empty():
		return
	var best: = -1
	var bd: = INF
	var second: = -1
	var sd: = INF
	for i in rooms.size():
		var d: = Vector2(float(rooms[i].x) - float(se.bx), float(rooms[i].z) - float(se.bz)).length_squared()
		if d < bd:
			second = best
			sd = bd
			bd = d
			best = i
		elif d < sd:
			sd = d
			second = i
	if best != room:
		room = best
		_apply()
	if best != _pa or second != _pb:
		_pa = best
		_pb = second
		_portals(best, second)

func _apply() -> void :
	if not on or main == null:
		return
	var rooms: Array = _data.get("rooms", [])
	if rooms.is_empty():
		return
	var r: Dictionary = rooms[maxi(0, room)]
	p119_look(str(r.get("block", "")))



func _music(inside: bool) -> void :
	var au = main.get("audio") if main != null else null
	if au == null:
		return
	if inside:
		au._zone_at = float(Time.get_ticks_msec()) + 3600000.0
		au._music_switch(str(_data.get("music", "jupiter_a_boss")))
	else:
		au._zone_at = 0.0
		au._set_idx = -2


func _portals(i: int, j: = -1) -> void :
	var st = main.get("statics") if main != null else null
	if st == null or not st.has_method("p117_set_allow"):
		return
	if i < 0:
		st.p117_set_allow({})
		return
	var rooms: Array = _data.get("rooms", [])
	var allow: = {}
	for k in [i, j]:
		if k < 0:
			continue
		var b: = str(rooms[k].get("block", ""))
		allow[b] = true
		for n in (_data.get("links", {}) as Dictionary).get(b, []):
			allow[str(n)] = true
	st.p117_set_allow(allow)








const MAT_DIFFUSE: = 0.588
const FRAME_AMB: = 0.1176

func _light_of(block: String):
	var ls: Array = _lights.get(block, [])
	var se = main.get("self_ent") if main != null else null
	var best = null
	var bd: = INF
	for l in ls:
		var pu: Array = l.get("posU", [0, 0, 0])
		var d: = 0.0
		if se != null:
			d = Vector3(float(pu[0]) - float(se.bx), float(pu[1]) - float(se.get("by") if se.get("by") != null else 0.0), float(pu[2]) - float(se.bz)).length_squared()
		if d < bd:
			bd = d
			best = l
	return best

func p119_look(block: String) -> void :
	var we: Environment = main.get("world_env")
	var bk: Dictionary = _blocks.get(block, {})
	var fogc: = Color(str(bk.get("fogColor" if _lv2 else "ambientColor", "#07100f")))
	var dens: = float(bk.get("fogDensity", 0.0008))
	var l = _light_of(block)
	var amb: = Color(0.6 * FRAME_AMB, 0.6 * FRAME_AMB, 0.6 * FRAME_AMB)
	var sun_e: = 0.0
	if l == null:
		amb = Color(0.6 * 0.4, 0.6 * 0.4, 0.6 * 0.4)
		sun_e = 0.8 * MAT_DIFFUSE * 2.0
	else:
		var rb: Array = l.get("ambient", l.get("rgbB", [0, 0, 0]))
		amb += Color(float(rb[0]) / 1.67, float(rb[1]) / 1.67, float(rb[2]) / 1.67)
	amb = Color(minf(1.0, amb.r * 2.0), minf(1.0, amb.g * 2.0), minf(1.0, amb.b * 2.0))
	amb = amb + (Color.WHITE - amb) * lift
	amb.a = 1.0
	if we != null:
		we.background_color = fogc
		we.fog_light_color = fogc
		we.fog_depth_begin = 0.0
		we.fog_depth_end = 1.82 * 0.15 / maxf(0.0001, dens)
		we.fog_depth_curve = 2.0
		we.ambient_light_color = amb
		we.ambient_light_energy = 1.0
	p411_far(true)
	var sun = main.get("sun")
	if sun != null:
		if _sun_saved == null:
			_sun_saved = [sun.global_transform, sun.light_energy]
		sun.light_energy = sun_e
		if sun_e > 0.0:
			sun.global_transform = Transform3D(Basis.looking_at(Vector3(-1, -1, 1).normalized(), Vector3.UP), sun.global_position)
	if l == null:
		if _omni != null:
			_omni.visible = false
		return
	if _omni == null:
		_omni = OmniLight3D.new()
		_omni.shadow_enabled = false
		main.add_child(_omni)
	var pu: Array = l.get("posU", [0, 0, 0])
	var ra: Array = l.get("diffuse", l.get("rgbA", [1, 1, 1]))
	var a0: = float(l.get("att0", l.get("scalar1", 1.0)))
	var a1: = float(l.get("att1", l.get("scalar2", 0.008)))
	var a2: = float(l.get("att2", l.get("scalar3", 0.0001)))
	var att15: = 1.0 / maxf(0.05, a0 + a1 * 100.0 + a2 * 10000.0)
	_omni.visible = true
	_omni.position = Vector3(float(pu[0]), float(pu[1]), - float(pu[2]))
	_omni.light_color = Color(float(ra[0]), float(ra[1]), float(ra[2]))
	_omni.light_energy = MAT_DIFFUSE * att15 * 2.0 * 3.0
	_omni.omni_range = 60.0
	_omni.omni_attenuation = 1.0

func p119_leave() -> void :
	p411_far(false)
	if _omni != null and is_instance_valid(_omni):
		_omni.queue_free()
	_omni = null
	var sun = main.get("sun") if main != null else null
	if sun != null and _sun_saved != null:
		sun.global_transform = _sun_saved[0]
		sun.light_energy = _sun_saved[1]
	_sun_saved = null


var lift: = 0.25

func p123_set(k: float) -> void :
	lift = clampf(k, 0.0, 0.9)
	if p411_zone == ZONE:
		load("res://scripts/statics.gd").p123_set_lift(lift)
	else:
		load("res://scripts/statics.gd").p411_set(lift, float((_data.get("env", {}) as Dictionary).get("gain", 2.0)))
	if on:
		_apply()




var p411_zone: = ZONE
var p411_lights: = "res://data/zealot_hideout_lights.json"
var p411_data: = "res://data/zealot_zone.json"



func p411_far(inside: bool) -> void :
	if p411_zone == ZONE or main == null:
		return
	var ec = main.get("env_ctl")
	if ec == null or ec.get("far_override") == null:
		return
	if inside:
		var want: = float((_data.get("env", {}) as Dictionary).get("farU", 0.0))
		if want <= 0.0 or float(ec.far_override) == want:
			return
		if _p411_far_saved == null:
			_p411_far_saved = float(ec.far_override)
		ec.far_override = want
		if main.get("cam") != null:
			main.cam.far = want
	elif _p411_far_saved != null:
		ec.far_override = float(_p411_far_saved)
		_p411_far_saved = null
		if ec.has_method("force_next"):
			ec.force_next()
var _p411_far_saved = null
