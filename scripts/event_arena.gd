extends Node






























const MatFix: = preload("res://scripts/matfix.gd")
const WAVE_SHADER: = "shader_type spatial;\nrender_mode cull_disabled, depth_draw_opaque;\nuniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;\nuniform vec4 albedo : source_color = vec4(1.0);\nuniform float scissor = 0.5;\nuniform float amp = 1.2;\nuniform float wave_len = 6.0;\nuniform float speed = 3.2;\nuniform float x0 = 1.0;\nuniform float x1 = 13.6;\nvoid vertex() {\n\tfloat w = clamp((VERTEX.x - x0) / max(0.001, x1 - x0), 0.0, 1.0);\n\tVERTEX.z += sin(TIME * speed - VERTEX.x * 6.2831853 / wave_len) * amp * w;\n}\nvoid fragment() {\n\tvec4 c = texture(albedo_tex, UV) * albedo;\n\tALBEDO = c.rgb;\n\tALPHA = c.a;\n\tALPHA_SCISSOR_THRESHOLD = scissor;\n\tMETALLIC = 0.0;\n\tROUGHNESS = 1.0;\n\tSPECULAR = 0.5;\n}\n"
























var ctf = null
var main: Node = null
var cfg: = {}
var in_zone: = false
var room: = -1
var _tick: Timer
var _env_hooked: = false
var _wave_shader: Shader = null
var _wave_mats: = {}
var _scenes: = {}
var _root3d: Node3D = null
var _objs: = {}
var _dropped: = {}
var _carry: = {}
var _helm: = {}

func _ready() -> void :
	cfg = ctf.data()
	_tick = Timer.new()
	_tick.wait_time = 0.5
	_tick.one_shot = false
	_tick.timeout.connect(reconcile)
	add_child(_tick)
	_tick.start()
	ctf.changed.connect(_on_changed)

func _exit_tree() -> void :
	if _root3d != null and is_instance_valid(_root3d):
		_root3d.queue_free()

func _on_changed(what: String) -> void :
	if what in ["match", "result"]:
		reconcile()

func _arena() -> Dictionary:
	return cfg.get("arena", {})

func _env() -> Dictionary:
	return _arena().get("env", {})

func _zone() -> String:
	return str(main.get("zone_loaded")) if main != null else ""


func reconcile() -> void :
	if main == null or not is_instance_valid(main):
		return
	var z: = _zone()
	var dungeon: = z == str(cfg.get("zone", "sook_ctf"))
	if dungeon != in_zone:
		in_zone = dungeon
		if dungeon:
			_enter_dungeon()
		else:
			_leave_dungeon()
	if in_zone:
		if bool(_env().get("hideTerrain", true)) and main.terrain != null and main.terrain.visible:
			main.terrain.visible = false
		_update_room()
	_first_looks()
	var arena_zone: bool = z in _arena().get("zones", ["sook_ctf", "ctf_arena"])
	var g: Dictionary = ctf.game
	if arena_zone and not g.is_empty():
		_place_objects(g)
		_update_flags(g)
		if ctf.in_match and ctf.team_games():
			_update_helmets(g)
		elif not _helm.is_empty():
			_restore_helmets()
		p213_update_suits(g)
	else:
		_clear_objects()
		if not _helm.is_empty():
			_restore_helmets()
		p213_suits_off()


func _model_path(model: String) -> String:
	var oc: Dictionary = cfg.get("objects", {})
	var pre: = str(oc.get("prefix", "npc_ctf_"))
	var nm: = model.substr(pre.length()) if model.begins_with(pre) else model
	return str(oc.get("dir", "res://assets/event/sook/models/")) + nm + ".glb"

func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[path]

func _ground_y(x: float, z: float) -> float:
	var se = main.get("self_ent")
	var seed: = NAN
	if se != null and se.get("by") != null and is_finite(float(se.by)):
		seed = float(se.by)
	if main.get("nav") != null:
		return main.nav.sample_y(x, z, seed)
	if main.get("terrain") != null:
		return main.terrain.height_at(x, z)
	return 0.0

func _container() -> Node3D:
	if _root3d == null or not is_instance_valid(_root3d):
		_root3d = Node3D.new()
		_root3d.name = "EventObjects"
		main.add_child(_root3d)
	return _root3d

func _instance(model: String) -> Node3D:
	var ps: = _scene(_model_path(model))
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	MatFix.apply(n, 1.0)
	n.scale = Vector3.ONE * 0.15
	var base: = _model_path(model).get_file().get_basename()
	if base in cfg.get("flagWave", {}).get("models", []):
		_wave(n)
	return n

func _place(n: Node3D, x: float, z: float, kind: String) -> void :
	var ry: = float(cfg.get("objects", {}).get("rotY", {}).get(kind, 0.0))
	n.rotation.y = PI - ry
	n.position = Vector3(x, _ground_y(x, z), - z)

func _place_objects(g: Dictionary) -> void :
	var has_nav: bool = main.get("nav") != null
	var seen: = {}
	for o in p213_objs_dedup(p213_objs(g)):
		var id: = str(o.id)
		var kind: = str(o.kind)
		if kind == "camp" or id == "":
			continue
		seen[id] = true
		var want: = str(o.model)
		if kind == "flagpole":
			want = _pole_model(o, g)
		elif kind == "key" and want == "":
			want = "npc_ctf_" + str(cfg.get("objects", {}).get("keyStand", "masterkey"))
		if want == "":
			continue
		var st: Dictionary = _objs.get(id, {})
		if st.is_empty() or str(st.model) != want or ( not bool(st.nav) and has_nav):
			if not st.is_empty() and is_instance_valid(st.node):
				st.node.queue_free()
			var n: = _instance(want)
			if n == null:
				_objs.erase(id)
				continue
			_container().add_child(n)
			_place(n, float(o.x), float(o.z), kind)
			var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
			st = {"node": n, "model": want, "kind": kind, "team": str(o.team), "open": null, "ap": ap, "nav": has_nav}
			_objs[id] = st
			if kind == "key":
				p213_key_look(n)
			elif kind == "flagpole":
				p213_label(n, p213_pole_name(o, g))
			p213_lit(n)
			if kind != "gate" and ap != null and not ap.get_animation_list().is_empty():
				var clip: = String(ap.get_animation_list()[0])
				ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
				ap.play(clip)
		if kind == "gate":
			_gate(st, _gate_open(o, g))
	for id in _objs.keys():
		if not seen.has(id):
			if is_instance_valid(_objs[id].node):
				_objs[id].node.queue_free()
			_objs.erase(id)

func _clear_objects() -> void :
	for id in _objs:
		if is_instance_valid(_objs[id].node):
			_objs[id].node.queue_free()
	_objs.clear()
	for k in _dropped:
		if is_instance_valid(_dropped[k]):
			_dropped[k].queue_free()
	_dropped.clear()
	for id in _carry.keys():
		_drop_carry(id)


func _pole_has_flag(o: Dictionary, g: Dictionary) -> bool:
	var flags: Array = g.get("flags", [])
	var team: = str(o.team)
	var neutral_pole: = team in ["", "neutral", "white"] or str(o.id).contains("white")
	for f in flags:
		var ft: = str(f.team)
		if ft in ["neutral", ""]:
			if neutral_pole:
				return str(f.state) == "white" or (str(f.state) == "pole" and str(f.get("pole", "")) in ["white", "neutral", ""])
			if str(f.state) == "pole" and str(f.pole) == team:
				return true
		elif ft == team and not neutral_pole:
			return str(f.state) == "home"
	return false

func _pole_model(o: Dictionary, g: Dictionary) -> String:
	var m: = str(o.model)
	var with_flag: = str(o.model_with_flag) if str(o.model_with_flag) != "" else (m if m.contains("flap_") else m.replace("flagpole_", "flap_flagpole_"))
	var empty: = str(o.model_empty) if str(o.model_empty) != "" else (m.replace("flap_", "") if m.contains("flap_") else m)
	return with_flag if _pole_has_flag(o, g) else empty

func _gate_open(o: Dictionary, g: Dictionary) -> bool:
	var by_team: = false
	for gt in g.get("gates", []):
		if str(gt.get("id", "")) != "" and str(gt.id) == str(o.id):
			return bool(gt.open)
		if str(gt.team) == str(o.team):
			by_team = bool(gt.open)
	return by_team


func _gate(st: Dictionary, open: bool) -> void :
	var ap: AnimationPlayer = st.get("ap")
	if ap == null:
		return
	var prev = st.get("open")
	if prev != null and bool(prev) == open:
		return
	st["open"] = open
	var loop: = "event_door_open" if open else "event_door_close"
	for c in ["event_door_open", "event_door_close"]:
		if ap.has_animation(c):
			ap.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	var tr: = "event_door_opening" if open else "event_door_closing"
	if prev == null or not ap.has_animation(tr):
		ap.play(loop)
		return
	ap.get_animation(tr).loop_mode = Animation.LOOP_NONE
	ap.play(tr)
	ap.queue(loop)


func _update_flags(g: Dictionary) -> void :
	var want_drop: = {}
	var want_carry: = {}
	for i in (g.get("flags", []) as Array).size():
		var f: Dictionary = g.flags[i]
		var key: = "%s_%d" % [str(f.team), i]
		match str(f.state):
			"dropped":
				want_drop[key] = f
			"carried":
				var eid: int = ctf.entity_of_char(str(f.carrier))
				if eid >= 0:
					want_carry[eid] = true
	for key in _dropped.keys():
		if not want_drop.has(key):
			if is_instance_valid(_dropped[key]):
				_dropped[key].queue_free()
			_dropped.erase(key)
	for key in want_drop:
		var f2: Dictionary = want_drop[key]
		if _dropped.has(key) and is_instance_valid(_dropped[key]):
			_place(_dropped[key], float(f2.x), float(f2.z), "flag")
			continue
		var n: = _instance("npc_ctf_" + str(cfg.get("objects", {}).get("dropped", "flag")))
		if n != null:
			_container().add_child(n)
			_place(n, float(f2.x), float(f2.z), "flag")
			_dropped[key] = n
			p213_label(n, "Flag")
			p213_lit(n)
	p398_carriers = want_carry.duplicate()
	for eid in _carry.keys():
		if not want_carry.has(eid) or not is_instance_valid(_carry[eid]):
			_drop_carry(eid)
	for eid in want_carry:
		if not _carry.has(eid):
			_attach_carry(eid)

func _attach_carry(eid: int) -> void :
	if not main.ents.has(eid):
		return
	var chr = main.ents[eid].get("chr")
	if chr == null or chr.skel == null:
		return
	var c: Dictionary = cfg.get("carry", {})
	var bone: = str(c.get("bone", "Bip01 Spine"))
	var sk: Skeleton3D = chr.skel
	if sk.find_bone(bone) < 0:
		return
	var ps: = _scene(str(c.get("model", "res://assets/event/sook/models/getflag.glb")))
	if ps == null:
		return
	var ba: = BoneAttachment3D.new()
	ba.bone_name = bone
	sk.add_child(ba)
	var n: Node3D = ps.instantiate()
	MatFix.apply(n, 1.0)
	var off: Array = c.get("offset", [0, 0, 1.5])
	var rot: Array = c.get("rotDeg", [0, 0, 0])
	n.position = Vector3(float(off[0]), float(off[1]), float(off[2]))
	n.rotation_degrees = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
	ba.add_child(n)
	_carry[eid] = ba

func _drop_carry(eid) -> void :
	var ba = _carry.get(eid)
	if ba != null and is_instance_valid(ba):
		ba.queue_free()
	_carry.erase(eid)


func flag_action() -> String:
	return str(p213_action(P213_SHOW_R).get("label", ""))

func p213_flag_action_old() -> String:
	if not ctf.in_match or not ctf.team_games():
		return ""
	if ctf.carrying():
		return p213_attach_action()
	var g: Dictionary = ctf.game
	if not (str(g.get("state", "")) in ["running", "sudden_death"]):
		return ""
	var se = main.get("self_ent") if main != null else null
	if se == null or bool(se.dead):
		return ""
	var r: = float(cfg.get("rules", {}).get("flagRangeU", 6.0))
	var mine: String = ctf.my_team()
	for kk in g.get("keys", []):
		if kk is Dictionary and str(kk.get("state", "")) == "ground" and _near(se, float(kk.get("x", 0)), float(kk.get("z", 0)), P213_KEY_R):
			return ctf.P213_KEY_LABEL
	for o in g.get("objects", []):
		if o is Dictionary and str(o.get("kind", "")) == "key" and _near(se, float(o.get("x", 0)), float(o.get("z", 0)), P213_KEY_R):
			return ctf.P213_KEY_LABEL
	for f in g.get("flags", []):
		var ft: = str(f.team)
		var st: = str(f.state)
		if st == "dropped" and _near(se, float(f.x), float(f.z), r):
			return "Pick up the flag"
		if ft in ["neutral", ""]:
			if st == "white" and _near_pole(se, "white", r):
				return "Take the flag"
			if st == "pole" and str(f.pole) != mine and _near_pole(se, str(f.pole), r):
				return "Take the flag"
		elif ft != mine and st == "home" and _near_pole(se, ft, r):
			for gt in g.get("gates", []):
				if str(gt.team) == ft and bool(gt.open):
					return "Take the flag"
	return ""

func _near(se, x: float, z: float, r: float) -> bool:
	return Vector2(float(se.bx) - x, float(se.bz) - z).length() <= r

func _near_pole(se, team: String, r: float) -> bool:
	for o in ctf.game.get("objects", []):
		if str(o.kind) != "flagpole":
			continue
		var t: = str(o.team)
		var is_white: = t in ["", "neutral", "white"] or str(o.id).contains("white")
		if (team == "white" and is_white) or (team != "white" and t == team and not is_white):
			if _near(se, float(o.x), float(o.z), r):
				return true
	return false


func _update_helmets(g: Dictionary) -> void :
	var teams: Dictionary = g.get("teams", {})
	for id in main.ents:
		var e = main.ents[id]
		if not is_instance_valid(e) or e.kind != "player":
			continue
		var t: String = ctf.team_of_entity(int(id))
		var hm: = str(teams.get(t, {}).get("helmet", {}).get("m", "")) if t != "" else ""
		_helmet(e, hm)

func _helmet(e, want: String) -> void :
	var chr = e.get("chr")
	if chr == null:
		return
	if str(chr.style).begins_with("europe"):
		want = ""
	var id: = int(e.id)
	var cur: = str(chr._equipped.get("avatarHat", ""))
	if want == "":
		if _helm.has(id):
			_restore_one(e, str(_helm[id]))
			_helm.erase(id)
		return
	if cur == want:
		return
	if not _helm.has(id):
		_helm[id] = cur
	chr.equip_item("avatarHat", want)

func _restore_one(e, prev: String) -> void :
	var chr = e.get("chr")
	if chr == null:
		return
	if prev != "":
		chr.equip_item("avatarHat", prev)
	else:
		chr.unequip("avatarHat")

func _restore_helmets() -> void :
	if main != null:
		for id in _helm:
			if main.ents.has(id) and is_instance_valid(main.ents[id]):
				_restore_one(main.ents[id], str(_helm[id]))
	_helm.clear()


func _wave(n: Node) -> void :
	var w: Dictionary = cfg.get("flagWave", {})
	if not bool(w.get("enabled", true)):
		return
	var matname: = str(w.get("material", "event_flag_070919")).to_lower()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: = mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var src: = m.mesh.surface_get_material(i)
			if src is BaseMaterial3D and src.resource_name.to_lower().contains(matname):
				m.set_surface_override_material(i, _wave_mat(src, w))

func _wave_mat(src: BaseMaterial3D, w: Dictionary) -> ShaderMaterial:
	var key: = src.get_instance_id()
	if _wave_mats.has(key):
		return _wave_mats[key]
	if _wave_shader == null:
		_wave_shader = Shader.new()
		_wave_shader.code = WAVE_SHADER
	var sm: = ShaderMaterial.new()
	sm.shader = _wave_shader
	sm.set_shader_parameter("albedo_tex", src.albedo_texture)
	sm.set_shader_parameter("albedo", src.albedo_color)
	sm.set_shader_parameter("scissor", src.alpha_scissor_threshold if src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.5)
	sm.set_shader_parameter("amp", float(w.get("ampNative", 1.2)))
	sm.set_shader_parameter("wave_len", float(w.get("waveLen", 6.0)))
	sm.set_shader_parameter("speed", float(w.get("speed", 3.2)))
	sm.set_shader_parameter("x0", float(w.get("x0", 1.0)))
	sm.set_shader_parameter("x1", float(w.get("x1", 13.6)))
	_wave_mats[key] = sm
	return sm


func _first_looks() -> void :
	var fixes: Dictionary = cfg.get("idleFix", {})
	if fixes.is_empty():
		return
	for id in main.ents:
		var e = main.ents[id]
		if not is_instance_valid(e) or e.kind != "npc" or e.has_meta("ev_look"):
			continue
		e.set_meta("ev_look", true)
		var fix: = str(fixes.get(str(e.model_key), ""))
		var an = e.get("anim")
		if fix != "" and an != null and an.ap != null and an.m_idle == "" and an.ap.has_animation(fix):
			an.m_idle = fix
			an._play(fix, true)


func _enter_dungeon() -> void :
	room = -1
	var ec = main.get("env_ctl")
	if ec != null and not _env_hooked and ec.has_signal("env_updated"):
		ec.env_updated.connect( func(_c): _apply_env())
		_env_hooked = true
	if ec != null and ec.get("sky") != null and bool(_env().get("hideSky", true)):
		ec.sky.visible = false
	p_sook_enter()
	_apply_env()

func _leave_dungeon() -> void :
	room = -1
	p_sook_leave()
	var ec = main.get("env_ctl")
	if ec != null:
		if ec.get("sky") != null:
			ec.sky.visible = true
		if ec.has_method("force_next"):
			ec.force_next()

func _update_room() -> void :
	var se = main.get("self_ent")
	if se == null:
		return
	var rooms: Array = _arena().get("rooms", [])
	var best: = -1
	var best_a: = INF
	for i in rooms.size():
		var b: Array = rooms[i].get("box", [])
		if b.size() < 4:
			continue
		if se.bx >= float(b[0]) and se.bx <= float(b[2]) and se.bz >= float(b[1]) and se.bz <= float(b[3]):
			var a: = (float(b[2]) - float(b[0])) * (float(b[3]) - float(b[1]))
			if a < best_a:
				best_a = a
				best = i
	if best >= 0 and best != room:
		room = best
		_apply_env()
	p_sook_tick()

func _apply_env() -> void :
	if not in_zone:
		return
	var rooms: Array = _arena().get("rooms", [])
	if rooms.is_empty():
		return
	var r: Dictionary = rooms[room if room >= 0 else 0]
	if p_sook_look(str(r.get("block", ""))):
		return
	var env: = _env()
	var we: Environment = main.get("world_env")
	if we != null:


		var fog: = Color(str(r.get("fog", "#303b3b"))).lerp(Color(str(env.get("fogWarm", "#241f18"))), float(env.get("fogMix", 0.0)))
		we.fog_light_color = fog
		we.background_color = fog
		var far_u: float = main.cam.far if main.get("cam") != null else 525.0
		var fe: = minf(float(r.get("fogFarU", 240.0)), far_u)
		we.fog_depth_end = fe
		we.fog_depth_begin = minf(float(env.get("fogBeginU", 90.0)), fe - 20.0)
		var amb: = Color(str(env.get("ambientBase", r.get("ambient", "#2c2306")))).lerp(Color(str(r.get("ambient", "#2c2306"))), float(env.get("teamTint", 1.0)))

		we.ambient_light_color = amb.linear_to_srgb() if bool(env.get("ambientRaw", true)) else amb
		we.ambient_light_energy = float(env.get("ambientEnergy", 1.0))
	var sun = main.get("sun")
	if sun != null:
		sun.light_energy = float(env.get("sunEnergy", 0.35))















const P_SOOK_LIGHTS: = "res://data/sook_ctf_lights.json"
const P_SOOK_MAT_DIFFUSE: = 0.588
var p_sook_blocks: = {}
var p_sook_lights: = {}
var p_sook_ok: = -1
var p_sook_block: = ""
var p_sook_light = null
var p_sook_allow: = ""
var p_sook_st: = 0
var p_sook_curve: = -1.0
var p_sook_set: = -2
var p_sook_held: = false
var p_sook_sky: = 0.0

func p_sook_load() -> bool:
	if p_sook_ok < 0:
		p_sook_ok = 0
		var j = JSON.parse_string(FileAccess.get_file_as_string(P_SOOK_LIGHTS)) if FileAccess.file_exists(P_SOOK_LIGHTS) else null
		if j is Dictionary:
			for bk in j.get("blocks", []):
				p_sook_blocks[str(bk.block)] = bk
			for l in j.get("lights", []):
				if not p_sook_lights.has(str(l.block)):
					p_sook_lights[str(l.block)] = []
				p_sook_lights[str(l.block)].append(l)
			p_sook_ok = 1 if not p_sook_blocks.is_empty() else 0
	return p_sook_ok == 1

func p_sook_enter() -> void :
	p_sook_block = ""
	p_sook_light = null
	p_sook_allow = ""
	p_sook_st = 0
	var we: Environment = main.get("world_env")
	if we != null and p_sook_curve < 0.0:
		p_sook_curve = we.fog_depth_curve
		p_sook_sky = we.fog_sky_affect
	load("res://scripts/statics.gd").p_sook_set(clampf(float(_env().get("lift", 0.0)), 0.0, 0.9), pow(float(_env().get("lmGain", 2.0)), 2.2))

func p_sook_leave() -> void :
	var we: Environment = main.get("world_env") if main != null else null
	if we != null and p_sook_curve >= 0.0:
		we.fog_depth_curve = p_sook_curve
		we.fog_sky_affect = p_sook_sky
	p_sook_curve = -1.0
	p_sook_block = ""
	p_sook_light = null
	p_sook_allow = ""
	p_sook_st = 0
	p_sook_audio(false)

func _p_sook_nearest(block: String):
	var se = main.get("self_ent") if main != null else null
	var best = null
	var bd: = INF
	for l in p_sook_lights.get(block, []):
		var pu: Array = l.get("posU", [0, 0, 0])
		var d: = 0.0
		if se != null:
			var sy: float = float(se.by) if se.get("by") != null and is_finite(float(se.by)) else 0.0
			d = Vector3(float(pu[0]) - float(se.bx), float(pu[1]) - sy, float(pu[2]) - float(se.bz)).length_squared()
		if d < bd:
			bd = d
			best = l
	return best


func p_sook_look(block: String) -> bool:
	if not p_sook_load() or not p_sook_blocks.has(block):
		return false
	var bk: Dictionary = p_sook_blocks[block]
	var env: = _env()
	p_sook_block = block
	var l = _p_sook_nearest(block)
	p_sook_light = l
	var lift: = clampf(float(env.get("lift", 0.0)), 0.0, 0.9)
	var fogc: = Color(str(bk.get("fogColor", "#2c2306")))
	var fa: = Color(str(bk.get("ambientColor", "#303b3b")))
	var dens: = float(bk.get("fogDensity", 0.002))
	var amb: = Color(0.6 * fa.r, 0.6 * fa.g, 0.6 * fa.b)
	var sun_c: = Color.WHITE
	var sun_e: = 0.0
	if l == null:
		amb = Color(0.24, 0.24, 0.24)
		sun_e = 0.8 * P_SOOK_MAT_DIFFUSE * 2.0
	else:
		var la: Array = l.get("ambient", [0, 0, 0])
		amb += Color(float(la[0]) / 1.67, float(la[1]) / 1.67, float(la[2]) / 1.67)
		var ld: Array = l.get("diffuse", [1, 1, 1])
		sun_c = Color(float(ld[0]), float(ld[1]), float(ld[2]))
		var a0: = float(l.get("att0", 1.0))
		var a1: = float(l.get("att1", 0.008))
		var a2: = float(l.get("att2", 0.0))
		sun_e = P_SOOK_MAT_DIFFUSE * 2.0 / maxf(0.05, a0 + a1 * 100.0 + a2 * 10000.0)
	amb = Color(minf(1.0, amb.r * 2.0), minf(1.0, amb.g * 2.0), minf(1.0, amb.b * 2.0))
	amb = amb + (Color.WHITE - amb) * lift
	amb.a = 1.0
	var we: Environment = main.get("world_env")
	if we != null:
		we.background_color = fogc
		we.fog_light_color = fogc


		we.fog_sky_affect = 1.0
		we.fog_depth_begin = 0.0
		var fe: = 1.82 * 0.15 / maxf(0.0001, dens)
		if main.get("cam") != null and main.cam.far > 20.0:
			fe = minf(fe, main.cam.far)
		we.fog_depth_end = fe
		we.fog_depth_curve = float(env.get("fogCurve", 1.2))
		we.ambient_light_color = amb
		we.ambient_light_energy = 1.0
	var sun = main.get("sun")
	if sun != null:
		sun.light_color = sun_c
		sun.light_energy = sun_e
		sun.global_transform = Transform3D(Basis.looking_at(Vector3(-1, -1, 1).normalized(), Vector3.UP), sun.global_position)
	return true


func p_sook_tick() -> void :
	if not p_sook_load():
		return
	p_sook_audio(true)
	var se = main.get("self_ent")
	var rooms: Array = _arena().get("rooms", [])
	if se == null or room < 0 or room >= rooms.size():
		return
	var cur: = str(rooms[room].get("block", ""))
	var links: Dictionary = _arena().get("links", {})
	var st = main.get("statics")
	if not links.is_empty() and st != null and is_instance_valid(st) and st.has_method("p117_set_allow"):
		var second: = ""
		var sd: = INF
		for r in rooms:
			var b: Array = r.get("box", [])
			if b.size() < 4 or str(r.get("block", "")) == cur:
				continue
			var dx: = maxf(0.0, maxf(float(b[0]) - float(se.bx), float(se.bx) - float(b[2])))
			var dz: = maxf(0.0, maxf(float(b[1]) - float(se.bz), float(se.bz) - float(b[3])))
			if dx * dx + dz * dz < sd:
				sd = dx * dx + dz * dz
				second = str(r.get("block", ""))
		var allow: = {}
		for k in [cur, second]:
			if k == "":
				continue
			allow[k] = true
			for n in links.get(k, []):
				allow[str(n)] = true
		var names: = PackedStringArray(allow.keys())
		names.sort()
		var key: = ",".join(names)
		if key != p_sook_allow or (st as Object).get_instance_id() != p_sook_st:
			p_sook_allow = key
			p_sook_st = (st as Object).get_instance_id()
			st.p117_set_allow(allow)
	if p_sook_block != "" and _p_sook_nearest(p_sook_block) != p_sook_light:
		_apply_env()


func p_sook_audio(inside: bool) -> void :
	var au = main.get("audio") if main != null else null
	if au == null:
		return
	if not inside or not bool(au.enabled):
		if p_sook_held:
			p_sook_held = false
			au._zone_at = 0.0
			au._set_idx = -2
		return
	if p_sook_set == -2:
		p_sook_set = -1
		var zs = au.v.get("zones", []) if au.v is Dictionary else []
		for i in (zs as Array).size():
			if str(zs[i].get("name", "")) == str(_env().get("soundSet", "Donwhang Dungeon")):
				p_sook_set = i
				break
	if p_sook_set < 0:
		return
	p_sook_held = true
	au._zone_at = au._now() + 3600000.0
	if au._set_idx != p_sook_set:
		au._set_idx = p_sook_set
		au._set_name = str(au.v.zones[p_sook_set].name)
		au._music_switch(str(au.v.zones[p_sook_set].music).get_basename())
		au._amb_restart()



func p213_objs(g: Dictionary) -> Array:
	var out: Array = (g.get("objects", []) as Array).duplicate()
	for kk in g.get("keys", []):
		if kk is Dictionary and str(kk.get("state", "")) == "ground":
			out.append({"id": "p213_key_" + str(kk.get("side", "")), "kind": "key", "model": "", "team": str(kk.get("side", "")), 
				"x": float(kk.get("x", 0)), "z": float(kk.get("z", 0))})
	return out


const P213_KEY_R: = 4.0
const P213_ATTACH_LABEL: = "Attach the flag"
const P213_GATE_R: = 2.6


func p213_objs_dedup(out: Array) -> Array:
	var has_obj_key: = {}
	for o in out:
		if o is Dictionary and str(o.get("kind", "")) == "key" and not str(o.get("id", "")).begins_with("p213_key_"):
			has_obj_key[str(o.get("team", o.get("id", "")))] = true
	return out.filter( func(o): return not (o is Dictionary and str(o.get("id", "")).begins_with("p213_key_") and not has_obj_key.is_empty()))

func p213_key_look(n: Node3D) -> void :
	n.scale = Vector3.ONE * 0.15 * 2.2
	var lb: = Label3D.new()
	lb.text = "Key"
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.fixed_size = true
	lb.pixel_size = 0.0022
	lb.font_size = 28
	lb.outline_size = 8
	lb.modulate = Color(1.0, 0.9, 0.45)
	lb.position = Vector3(0, 2.2 / (0.15 * 2.2), 0)
	n.add_child(lb)


func p213_lit(n: Node3D) -> void :
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: = mi as MeshInstance3D
		m.visibility_range_end = 0.0
		m.lod_bias = 4.0
		for i in m.get_surface_override_material_count():
			var mat = m.get_active_material(i)
			if mat is StandardMaterial3D:
				var c: StandardMaterial3D = (mat as StandardMaterial3D).duplicate()
				c.emission_enabled = true
				c.emission = Color(0.35, 0.35, 0.35)
				c.emission_texture = c.albedo_texture
				m.set_surface_override_material(i, c)

func p213_attach_action() -> String:
	var g: Dictionary = ctf.game
	var se = main.get("self_ent") if main != null else null
	if se == null or bool(se.dead):
		return ""
	var r: = float(cfg.get("rules", {}).get("flagRangeU", 6.0))
	if _near_pole(se, ctf.my_team(), r):
		return P213_ATTACH_LABEL
	return ""


func p213_gate_clamp(from: Vector2, to: Vector2) -> Vector2:
	if not ctf.in_match:
		return to
	var g: Dictionary = ctf.game
	var best: = to
	var best_t: = 2.0
	for o in g.get("objects", []):
		if not (o is Dictionary) or str(o.get("kind", "")) != "gate":
			continue
		if _gate_open(o, g):
			continue
		var c: = Vector2(float(o.get("x", 0)), float(o.get("z", 0)))
		if from.distance_to(c) <= P213_GATE_R:
			if to.distance_to(c) < from.distance_to(c):
				return from
			continue
		var d: = to - from
		var f: = from - c
		var a: = d.dot(d)
		if a < 1e-06:
			continue
		var b: = 2.0 * f.dot(d)
		var cc: = f.dot(f) - P213_GATE_R * P213_GATE_R
		var disc: = b * b - 4.0 * a * cc
		if disc < 0.0:
			continue
		var t: = ( - b - sqrt(disc)) / (2.0 * a)
		if t >= 0.0 and t <= 1.0 and t < best_t:
			best_t = t
			best = from + d * maxf(0.0, t - 0.02)
	return best





const P213_SUIT_HIDES: = ["boots", "chest", "gloves", "head", "pants", "shoulder", "avatarDress", "avatarHat", "avatarAttach"]
var p213_suited: = {}

func p213_suit_model(chr, team: String) -> String:
	var body: = str(chr.get("style")).get_slice("_", 0)
	var race: = "eu" if body.begins_with("europe") else "ch"
	var sex: = "w" if body.ends_with("woman") else "m"
	var col: = "red" if team in ["red", "0"] else "blue"
	return "items/ctf_suit/%s_%s_ctf_%s.glb" % [race, sex, col]

func p213_update_suits(g: Dictionary) -> void :
	if not (ctf.in_match and (ctf.match_type() == ctf.TYPE_SOOK or ctf.match_type() == ctf.P216_TYPE)):
		p213_suits_off()
		return
	var list: = {}
	for id in main.ents:
		list[id] = main.ents[id]
	var se = main.get("self_ent")
	if se != null and is_instance_valid(se):
		list[int(se.id)] = se
	for id in list:
		var e = list[id]
		if not is_instance_valid(e) or e.kind != "player":
			continue
		var t: String = ctf.my_team() if e == se else ctf.team_of_entity(int(id))
		var chr = e.get("chr")
		if chr == null or not chr.has_method("set_job_suit"):
			continue
		if t == "":
			continue
		var m: = p213_suit_model(chr, t)
		var key: = "hunter:ctf_" + m.get_file().get_basename()
		e.set_meta("p213_ctf_suit", true)
		chr.set_job_suit(key, [["job_suit", m]], P213_SUIT_HIDES)
		p213_suited[int(id)] = true

func p213_suits_off() -> void :
	if p213_suited.is_empty():
		return
	for id in p213_suited.keys():
		var e = main.ents.get(id) if main != null else null
		if e == null and main != null and main.get("self_ent") != null and int(main.self_ent.id) == int(id):
			e = main.self_ent
		if e != null and is_instance_valid(e):
			e.remove_meta("p213_ctf_suit")
			var chr = e.get("chr")
			if chr != null and chr.has_method("set_job_suit"):
				chr.set_job_suit("", [], [])
	p213_suited.clear()


const P213_SHOW_R: = 8.0
const P213_ACT_R: = 3.5
const P213_STOP_R: = 2.5
const P213_WALK_MS: = 15000
const P213_TAP_PX: = 56.0
var p213_walk: = {}
var p213_walk_timer: Timer = null


func p213_label(n: Node3D, text: String, h: = 0.0) -> void :
	if n == null or text == "":
		return
	if h <= 0.0:
		h = p213_top(n) + 0.5
	var sc: = maxf(0.0001, n.scale.y)
	var lb: = Label3D.new()
	lb.name = "P213Label"
	lb.text = text
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.fixed_size = true
	lb.pixel_size = 0.0022
	lb.font_size = 28
	lb.outline_size = 8
	lb.modulate = Color(1.0, 0.9, 0.45)
	lb.position = Vector3(0, h / sc, 0)
	n.add_child(lb)


func p213_top(n: Node3D) -> float:
	var top: = - INF
	var inv: = n.global_transform.affine_inverse()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: = mi as MeshInstance3D
		if m.mesh == null:
			continue
		var bb: AABB = (inv * m.global_transform) * m.get_aabb()
		top = maxf(top, bb.end.y)
	if top == - INF:
		return 2.0
	return top * n.scale.y

func p213_pole_name(o: Dictionary, g: Dictionary) -> String:
	var t: = str(o.get("team", ""))
	var white: = t in ["", "neutral", "white"] or str(o.get("id", "")).contains("white")
	var nm: = "Flagpole" if white else ("Flagpole (Red)" if t == "red" else ("Flagpole (Blue)" if t == "blue" else "Flagpole"))
	return ("Flag\n" + nm) if _pole_has_flag(o, g) else nm


func p213_pole_xz(team: String) -> Array:
	for o in ctf.game.get("objects", []):
		if not (o is Dictionary) or str(o.get("kind", "")) != "flagpole":
			continue
		var t: = str(o.get("team", ""))
		var is_white: = t in ["", "neutral", "white"] or str(o.get("id", "")).contains("white")
		if (team == "white" and is_white) or (team != "white" and t == team and not is_white):
			return [float(o.x), float(o.z)]
	return []


func p213_actions_all() -> Array:
	var out: Array = []
	if ctf == null or not ctf.in_match or not ctf.team_games():
		return out
	var se = main.get("self_ent") if main != null else null
	if se == null or bool(se.dead):
		return out
	var g: Dictionary = ctf.game
	var mine: String = ctf.my_team()
	if ctf.carrying():
		var p: = p213_pole_xz(mine)
		if p.size() == 2:
			out.append({"label": P213_ATTACH_LABEL, "kind": "place", "x": p[0], "z": p[1]})
		return out
	if not (str(g.get("state", "")) in ["running", "sudden_death"]):
		return out
	for kk in g.get("keys", []):
		if kk is Dictionary and str(kk.get("state", "")) == "ground":
			out.append({"label": ctf.P213_KEY_LABEL, "kind": "key", "x": float(kk.get("x", 0)), "z": float(kk.get("z", 0))})
	for o in g.get("objects", []):
		if o is Dictionary and str(o.get("kind", "")) == "key":
			out.append({"label": ctf.P213_KEY_LABEL, "kind": "key", "x": float(o.get("x", 0)), "z": float(o.get("z", 0))})
	for f in g.get("flags", []):
		var ft: = str(f.team)
		var st: = str(f.state)
		if st == "dropped":
			out.append({"label": "Pick up the flag", "kind": "take", "x": float(f.x), "z": float(f.z)})
			continue
		var pole: = ""
		if ft in ["neutral", ""]:
			if st == "white":
				pole = "white"
			elif st == "pole" and str(f.pole) != mine:
				pole = str(f.pole)
		elif ft != mine and st == "home":
			for gt in g.get("gates", []):
				if str(gt.team) == ft and bool(gt.open):
					pole = ft
		if pole != "":
			var p2: = p213_pole_xz(pole)
			if p2.size() == 2:
				out.append({"label": "Take the flag", "kind": "take", "x": p2[0], "z": p2[1]})
	return out


func p213_action(r: float) -> Dictionary:
	var se = main.get("self_ent") if main != null else null
	if se == null:
		return {}
	var best: = {}
	var bd: = r
	for a in p213_actions_all():
		var d: = Vector2(float(se.bx) - float(a.x), float(se.bz) - float(a.z)).length()
		if d <= bd:
			bd = d
			best = a
	return best


func p213_press() -> void :
	var a: = p213_action(P213_SHOW_R)
	if not a.is_empty():
		p213_go(a)


func p213_go(a: Dictionary) -> void :
	var se = main.get("self_ent") if main != null else null
	if se == null:
		return
	var d: = Vector2(float(a.x) - float(se.bx), float(a.z) - float(se.bz))
	if d.length() <= P213_ACT_R:
		p213_walk = {}
		ctf.p213_send(str(a.kind))
		return
	var tgt: = Vector2(float(a.x), float(a.z)) - d.normalized() * P213_STOP_R
	tgt = p213_gate_clamp(Vector2(float(se.bx), float(se.bz)), tgt)
	main.self_target = tgt
	main.self_moving = true
	var net: = get_node_or_null("/root/Net")
	if net != null:
		var p_v3l: = {"x": snappedf(tgt.x, 0.01), "z": snappedf(tgt.y, 0.01)}
		net.send("move.click", main.mv_stamp("move.click", p_v3l) if main.has_method("mv_stamp") else p_v3l)
	p213_walk = {"a": a, "t0": Time.get_ticks_msec()}
	if p213_walk_timer == null:
		p213_walk_timer = Timer.new()
		p213_walk_timer.wait_time = 0.1
		p213_walk_timer.timeout.connect(p213_walk_tick)
		add_child(p213_walk_timer)
	p213_walk_timer.start()

func p213_walk_tick() -> void :
	if p213_walk.is_empty():
		p213_walk_timer.stop()
		return
	var se = main.get("self_ent") if main != null else null
	var hud = main.get("hud") if main != null else null
	if se == null or bool(se.dead) or not ctf.in_match or Time.get_ticks_msec() - int(p213_walk.t0) > P213_WALK_MS\
	or (hud != null and hud.get("joy_vec") != null and (hud.joy_vec as Vector2).length() > 0.1):
		p213_walk = {}
		p213_walk_timer.stop()
		return
	var a: Dictionary = p213_walk.a
	if Vector2(float(a.x) - float(se.bx), float(a.z) - float(se.bz)).length() <= P213_ACT_R:
		p213_walk = {}
		p213_walk_timer.stop()
		for b in p213_actions_all():
			if str(b.kind) == str(a.kind) and Vector2(float(b.x) - float(a.x), float(b.z) - float(a.z)).length() < 1.0:
				ctf.p213_send(str(a.kind))
				return


func p213_tap(pos: Vector2) -> bool:
	if ctf == null or not ctf.in_match:
		return false
	var cam: Camera3D = main.get("cam") if main != null else null
	if cam == null:
		return false
	var best: = {}
	var bd: = P213_TAP_PX * maxf(1.0, float(load("res://scripts/orbit_cam.gd").dp_scale()) / 3.0) if ResourceLoader.exists("res://scripts/orbit_cam.gd") else P213_TAP_PX
	for a in p213_actions_all():
		var gy: = _ground_y(float(a.x), float(a.z))
		for h in [0.6, 1.6, 2.6]:
			var wp: = Vector3(float(a.x), gy + h, - float(a.z))
			if cam.is_position_behind(wp):
				continue
			var sd: = cam.unproject_position(wp).distance_to(pos)
			if sd < bd:
				bd = sd
				best = a
	if best.is_empty():
		return false
	p213_go(best)
	return true


static var p398_carriers: = {}
