extends Node










const PACK_DIR: = "res://native/anim/"
const FLAG_LOOP_A: = 1
const FLAG_LOOP_B: = 2
const FLAG_GODOT_BLEND: = 4

static var enabled: = false
static var ok: = -1
static var _runner: Node = null
static var _bodies: = {}
static var _packs: = {}
static var _skels: = {}
static var _clips: = {}
static var stats: = {"bodies": 0, "native": 0, "fallback": 0, "us": 0}
static var _fb_logged: = {}

static func available() -> bool:
	if ok < 0:
		var EF = load("res://scripts/fx2/fx2_effect.gd")
		if not bool(EF.get("_nat_tried")):
			EF._native_boot()
		ok = 1 if ClassDB.class_exists("SroAnimNative") and FileAccess.file_exists(PACK_DIR + "characters/chinaman_warrior/base.sanm") else 0
		print("JOBSRO native anim: %s" % ("ready (api %d)" % int(ClassDB.class_call_static("SroAnimNative", "api_version")) if ok == 1 else "off (no library / packs) - AnimationPlayer path"))
	return ok == 1 and enabled


static func set_enabled(on: bool) -> void :
	enabled = on
	for id in _bodies:
		for m in _bodies[id].mutes:
			if is_instance_valid(m[0]) and is_instance_valid(m[2]):
				(m[0] as AnimationMixer).root_node = (m[0] as Node).get_path_to(m[2]) if on else m[1]

static func sanm_of(res_glb: String) -> String:
	return PACK_DIR + res_glb.trim_prefix("res://assets/").get_basename() + ".sanm"

static func _pack(path: String) -> int:
	if not _packs.has(path):
		var id: = -1
		if FileAccess.file_exists(path):
			id = int(ClassDB.class_call_static("SroAnimNative", "load_pack", path))
		_packs[path] = id
	return int(_packs[path])


static func register(an) -> void :
	if not enabled or an == null or an.ap == null or not an.is_player or not available():
		return
	var style: String = str(an.body)
	var glb: = "res://assets/characters/%s/base.glb" % style
	if not ResourceLoader.exists(glb):
		var PB = load("res://scripts/ui/login/preset_body.gd")
		glb = "res://assets/characters/%s/base.glb" % str(PB.base_style(style))
	var bpath: = sanm_of(glb)
	var pk: = _pack(bpath)
	if pk < 0:
		return
	if not _skels.has(bpath):
		_skels[bpath] = int(ClassDB.class_call_static("SroAnimNative", "make_skel", pk))
	var skel: = int(_skels[bpath])
	if skel < 0:
		return
	var ap: AnimationPlayer = an.ap
	var sk: = _skeleton_of(ap)
	if sk == null:
		return
	var libs: = {"": bpath}
	for ln in an.p_nat_libs:
		libs[ln] = sanm_of(str(an.p_nat_libs[ln]))
	var b: = {"an": weakref(an), "ap": ap, "sk": sk.get_instance_id(), "skel": skel, "libs": libs, 
		"last": "", "last_t": 0.0, "last_spd": 1.0, "pend": null, 
		"bc": -1, "bt": 0.0, "bleft": 0.0, "btime": 0.0, "bspd": 1.0, "bloop": false, "mutes": []}
	_mute(b, ap)
	_bodies[an.get_instance_id()] = b
	stats.bodies = _bodies.size()
	_ensure_runner(ap)

static func _skeleton_of(ap: AnimationPlayer) -> Skeleton3D:
	var root: = ap.get_node_or_null(ap.root_node)
	if root == null:
		return null
	for n in ap.get_animation_list():
		var a: = ap.get_animation(n)
		if a.get_track_count() > 0:
			var sk: = root.get_node_or_null(NodePath(String(a.track_get_path(0)).get_slice(":", 0))) as Skeleton3D
			if sk != null:
				return sk
	return null


static func lib_added(an, libname: String, res: String) -> void :
	var b = _bodies.get(an.get_instance_id())
	if b != null:
		b.libs[libname] = sanm_of(res)


static func note_play(an, blend: float) -> void :
	var b = _bodies.get(an.get_instance_id())
	if b == null or not is_instance_valid(b.ap):
		return
	var ap: AnimationPlayer = b.ap
	var cur: = String(ap.current_animation)
	b.pend = {"blend": blend, "clip": cur, "t": ap.current_animation_position if ap.is_playing() else 0.0, 
		"spd": float(b.last_spd), "loop": cur != "" and ap.has_animation(cur) and ap.get_animation(cur).loop_mode != Animation.LOOP_NONE}


static func hov_created(an) -> void :
	var b = _bodies.get(an.get_instance_id())
	if b != null and an._hov != null:
		_mute(b, an._hov)

static func _mute(b: Dictionary, ap: AnimationPlayer) -> void :
	var dummy: = Node.new()
	dummy.name = "p_native_mute"
	ap.add_child(dummy)
	b.mutes.append([ap, ap.root_node, dummy])
	ap.root_node = ap.get_path_to(dummy)

static func _fallback(id: int, b: Dictionary, why: String) -> void :
	for m in b.mutes:
		if is_instance_valid(m[0]):
			(m[0] as AnimationMixer).root_node = m[1]
		if is_instance_valid(m[2]):
			(m[2] as Node).queue_free()
	_bodies.erase(id)
	stats.fallback = int(stats.fallback) + 1
	stats.bodies = _bodies.size()
	if not _fb_logged.has(why):
		_fb_logged[why] = true
		print("JOBSRO native anim: a body falls back to its AnimationPlayer (%s)" % why)

static func _clip(b: Dictionary, name: String) -> int:
	var lib: = name.get_slice("/", 0) if name.contains("/") else ""
	var clip: = name.get_slice("/", 1) if name.contains("/") else name
	var path = b.libs.get(lib)
	if path == null:
		return -1
	var key: = "%d|%s|%s" % [int(b.skel), str(path), clip]
	if not _clips.has(key):
		var id: = -1
		var c0: = Time.get_ticks_usec()
		var pk: = _pack(str(path))
		if pk >= 0:
			var ci: = int(ClassDB.class_call_static("SroAnimNative", "find_clip", pk, clip))
			if ci >= 0:
				id = int(ClassDB.class_call_static("SroAnimNative", "compile_clip", int(b.skel), pk, ci))
		_clips[key] = id
		_new_us += Time.get_ticks_usec() - c0
	return int(_clips[key])

static func _ensure_runner(any: Node) -> void :
	if _runner != null and is_instance_valid(_runner):
		return
	_runner = load("res://scripts/anim_native.gd").new()
	_runner.name = "AnimNative"
	_runner.process_priority = 1000
	any.get_tree().root.add_child.call_deferred(_runner)

var _skels_arr: = PackedInt64Array()
var _ints: = PackedInt32Array()
var _floats: = PackedFloat32Array()

func _process(dt: float) -> void :
	if _bodies.is_empty():
		return
	var t0: = Time.get_ticks_usec()
	_skels_arr.resize(0)
	_ints.resize(0)
	_floats.resize(0)
	var drop: Array = []
	for id in _bodies:
		var b: Dictionary = _bodies[id]
		var an = (b.an as WeakRef).get_ref()
		var apv = b.ap
		if an == null or not is_instance_valid(apv) or not is_instance_id_valid(int(b.sk)):
			drop.append(id)
			continue
		var ap: AnimationPlayer = apv
		if not ap.is_inside_tree():
			drop.append(id)
			continue
		if not enabled:
			continue
		if not ap.active:
			continue
		var name: = String(ap.current_animation)
		if name == "":
			continue
		var ca: = _clip(b, name)
		if ca < 0:
			_fallback(id, b, "no native clip for " + name)
			continue
		var ta: = ap.current_animation_position
		var spd: = absf(ap.get_playing_speed())

		if b.pend != null:
			var p: Dictionary = b.pend
			b.pend = null
			b.bc = -1
			if float(p.blend) > 0.0 and str(p.clip) != "":
				var cb: = _clip(b, str(p.clip))
				if cb >= 0:
					b.bc = cb
					b.bt = float(p.t)
					b.bleft = 1.0
					b.btime = float(p.blend)
					b.bspd = float(p.spd)
					b.bloop = bool(p.loop)
		elif name != str(b.last):
			b.bc = -1
		if int(b.bc) >= 0:
			b.bleft = float(b.bleft) - absf(ap.speed_scale * dt) / maxf(0.001, float(b.btime))
			b.bt = float(b.bt) + dt * float(b.bspd)
			if float(b.bleft) <= 0.0:
				b.bc = -1
		var co: = -1
		var to: = 0.0
		var hov = an.get("_hov")
		if hov != null and is_instance_valid(hov) and (hov as AnimationPlayer).is_playing():
			co = _clip(b, "hitr/" + String((hov as AnimationPlayer).current_animation))
			to = (hov as AnimationPlayer).current_animation_position
		var flags: = FLAG_GODOT_BLEND
		if ap.get_animation(name).loop_mode != Animation.LOOP_NONE:
			flags |= FLAG_LOOP_A
		if bool(b.bloop):
			flags |= FLAG_LOOP_B
		_skels_arr.append(int(b.sk))
		_ints.append_array([int(b.skel), ca, int(b.bc), co, flags])
		_floats.append_array([ta, float(b.bt), to, float(b.bleft) if int(b.bc) >= 0 else 0.0])
		b.last = name
		b.last_spd = spd
	for id in drop:
		_bodies.erase(id)
	if not _skels_arr.is_empty():
		stats.native = int(ClassDB.class_call_static("SroAnimNative", "evaluate_to_skeletons", _skels_arr, _ints, _floats))
	stats.bodies = _bodies.size()
	stats.us = Time.get_ticks_usec() - t0
	Bench.padd("anim_native", int(stats.us) - _new_us)
	if _new_us > 0:
		Bench.padd("anim_native_new", _new_us)
		_new_us = 0

static var _new_us: = 0
