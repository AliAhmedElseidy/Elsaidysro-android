class_name SkillFx
extends RefCounted
























const S6: = 0.15
const D6: = 1200.0
const HIT_MS: = 700.0
const HIT_H_DEFAULT: = 1.2
const ARROW_NORMAL: = "fx/projectiles/cha_arrow_normal.glb"


const AUTO_SWING: = {
	"bow": {"releaseMs": 445.0, "speedU": 67.5, "bone": "Bip01 R HandMid", "model": "cha_arrow"}, 
	"eu_crossbow": {"releaseMs": 600.0, "speedU": 450.0 * 0.15, "bone": "Bip01 R Hand", "model": "cha_arrow"}, 
	"eu_staff": {"releaseMs": 800.0, "speedU": 200.0 * 0.15, "bone": "Bip01 R Hand", "flightFx": "fx/effects/skill/europe/skill_staff_base.json"}, 
	"eu_darkstaff": {"releaseMs": 800.0, "speedU": 200.0 * 0.15, "bone": "Bip01 R Hand", "flightFx": "fx/effects/skill/europe/skill_staff_base.json"}, 
	"eu_tstaff": {"releaseMs": 800.0, "speedU": 200.0 * 0.15, "bone": "Bip01 L Hand", "flightFx": "fx/effects/skill/europe/skill_staff_base.json"}, 
	"eu_harp": {"releaseMs": 1000.0, "speedU": 200.0 * 0.15, "bone": "Bip01 L Hand", "flightFx": "fx/effects/skill/europe/skill_harp_base.json", 
		"worldSpaceTrail": true, "aimOffset": [0, 11, 2]}, 
}

static var _skill: Dictionary = {}
static var _monster: Dictionary = {}
static var _misc: Dictionary = {}
static var _mon_defs: = {}
static var trails_enabled: = true
static var _w3d: Node3D

static var _rec: = false
static var _rec_models: = {}

static func data() -> Dictionary:
	if _skill.is_empty():
		_skill = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_fx.json"))
	return _skill

static func monster_data() -> Dictionary:
	if _monster.is_empty():
		_monster = JSON.parse_string(FileAccess.get_file_as_string("res://data/monster_skill_fx.json")).fx
	return _monster

static func misc() -> Dictionary:
	if _misc.is_empty():
		_misc = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx_misc.json"))
	return _misc

static func group(gid: String) -> Dictionary:
	return data().groups.get(gid, {})

static func group_of_skill(skill_id: String) -> String:
	var i: = skill_id.rfind("_")
	if i > 0 and skill_id.substr(i + 1).is_valid_int():
		return skill_id.substr(0, i)
	return skill_id


static func _ok(n) -> bool:
	return n != null and is_instance_valid(n) and (n as Node).is_inside_tree()

static func anchor_height(ent: Node3D) -> float:
	return float(ent.get("height")) + 0.35 if ent.get("height") != null else 2.15


static func hit_height(ent: Node3D) -> float:
	var t: = anchor_height(ent)
	return t * 0.55 if t > 0.6 else HIT_H_DEFAULT


static func model_scale(ent: Node3D) -> float:
	var q: Array = ent.get_children()
	var depth: = 0
	while not q.is_empty() and depth < 3:
		var nx: Array = []
		for c in q:
			if c is Node3D:
				var s: = absf((c as Node3D).scale.y)
				if s > 0.0 and absf(s - 1.0) > 0.001:
					return s
				nx.append_array(c.get_children())
		q = nx
		depth += 1
	return 1.0

static func _skeleton(ent: Node3D) -> Skeleton3D:
	var chr = ent.get("chr")
	if chr != null and chr.get("skel") != null:
		return chr.skel
	return ent.find_child("Skeleton3D", true, false) as Skeleton3D


static func attach(ent: Node3D, bone) -> Array:
	if bone == null or str(bone) == "":
		return [ent, FxPlayer.Frame.ENTITY, 0.0]
	var b: = str(bone).trim_prefix("@")
	if b == "*":
		return [ent, FxPlayer.Frame.ENTITY, anchor_height(ent)]
	var sk: = _skeleton(ent)
	if sk:
		var name: = b
		if b == "Bip01 L HandMid" and sk.find_bone("Bip01 L HandMid2") >= 0:
			name = "Bip01 L HandMid2"
		if sk.find_bone(name) >= 0:
			var key: = "fxb_" + name.replace(" ", "_")
			var ba: = sk.get_node_or_null(key) as BoneAttachment3D
			if ba == null:
				ba = BoneAttachment3D.new()
				ba.name = key
				ba.bone_name = name
				sk.add_child(ba)
			return [ba, FxPlayer.Frame.BONE, 0.0]
	var wn: = ent.find_child(b, true, false) as Node3D
	if wn:
		return [wn, FxPlayer.Frame.BONE, 0.0]
	return [ent, FxPlayer.Frame.ENTITY, 0.0]


static func _attach_pos(at: Array) -> Vector3:
	return (at[0] as Node3D).global_position + Vector3(0, float(at[2]), 0)


static func face_dir(src: Node3D, dst: Node3D) -> Vector3:
	if _ok(src) and _ok(dst):
		var d: = dst.global_position - src.global_position
		d.y = 0.0
		if d.length_squared() > 1e-06:
			return d.normalized()
	if _ok(src) and src.get("rot_y") != null:
		var r: float = src.rot_y
		return Vector3(sin(r), 0.0, - cos(r))
	return Vector3(0, 0, -1)

static func _post_rot(row: Dictionary):
	if p253_on and str(row.get("actType", "")) == "AT_DMG_POS":
		return p253_dmg_rot(row)
	if p255_on:
		return p255_rot(row)

	var t: = float(row.get("rotate", 0))
	var sc: = str(row.get("script", ""))
	if sc.begins_with("SCT_RUT"):
		var parts: = sc.split(",")
		if parts.size() > 1 and parts[1].is_valid_float():
			t += float(parts[1])
	t = fmod(t, 360.0)
	return Vector3(0, 0, deg_to_rad(t)) if t != 0.0 else null

static func _vec(a, k: = S6) -> Vector3:
	return Vector3(float(a[0]) * k, float(a[1]) * k, float(a[2]) * k) if a is Array and a.size() >= 3 else Vector3.ZERO


static func _gw(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, - v.z)

static func _fx_ms(row: Dictionary) -> float:
	var a = row.get("effectMs")
	var b = row.get("effect2Ms")
	return maxf(float(a) if a != null else 0.0, float(b) if b != null else 0.0)

static func m6(row: Dictionary) -> float:
	var v: = _fx_ms(row)
	return v if v > 0.0 else D6

static func p6(g: Dictionary, row: Dictionary) -> float:
	var v: = _fx_ms(row)
	if v > 0.0:
		return v
	return minf(2000.0, maxf(500.0, float(g.get("castMs", 0)) + float(g.get("actionMs", 0)) - float(row.get("atMs", 0))))

static func _gate(g, crit: bool) -> bool:
	return g == null or str(g) == "" or str(g).contains("CRI" if crit else "NOR")

static func _mv_type(row: Dictionary) -> String:
	var mv = row.get("movement")
	return str(mv.get("type", "")) if mv is Dictionary else ""

static func _mv_p2(row: Dictionary) -> float:
	var mv = row.get("movement")
	return float(mv.get("p2", 0)) if mv is Dictionary and mv.get("p2") != null else 0.0


static func world_parent(n: Node) -> Node:
	var cs: = n.get_tree().current_scene
	return cs if cs != null else n.get_tree().root


static func world3d(n) -> Node3D:
	if _w3d == null or not is_instance_valid(_w3d) or not _w3d.is_inside_tree():
		_w3d = Node3D.new()
		_w3d.name = "FxWorld"
		_tree_of(n).root.add_child(_w3d)
	return _w3d

static func _n(id: int) -> Node3D:
	var o = instance_from_id(id) if id != 0 else null
	return o as Node3D if o != null and is_instance_valid(o) and (o as Node).is_inside_tree() else null

static func _id(n) -> int:
	return n.get_instance_id() if n != null and is_instance_valid(n) else 0

static func _timer(node, ms: float, cb: Callable) -> void :
	if ms <= 0.0 or _rec:
		cb.call()
		return



	_tree_of(node).create_timer(ms / 1000.0, false).timeout.connect(cb)




static func _stop_later(node, ms: float, h: FxPlayer.Handle, what: String) -> void :
	if log_timing:
		print("JOBSRO fxloop %s stops in %d ms" % [what.get_file(), ms])
	_timer(node, ms, func() -> void : h.stop())

static func _model(path, parent: Node3D) -> Node3D:
	if path == null or str(path) == "":
		return null
	if _rec:
		_rec_models[str(path)] = true
		return null
	return FxModel.spawn(str(path), parent)



static func spawn_row(caster: Node3D, target: Node3D, row: Dictionary, o: Dictionary, state: Dictionary) -> void :
	if not _ok(caster):
		return
	var act: = str(row.get("actType", ""))
	if p253_on and act == "AT_DMG_POS" and not str(row.get("script", "")).begins_with("SCT_RUT"):
		return
	var on_target: = act.begins_with("AT_TARGET") or act == "AT_DMG_POS" or str(row.get("path", "")).contains("/cleric_resurrection_")
	var at: Array
	var off: Vector3
	if on_target and _ok(target):
		at = attach(target, row.get("targetBone"))
		var tb = row.get("targetBone")
		if tb != null and str(tb) == "*":
			off = Vector3.ZERO
			if p160_root(row):
				off = _vec(row.get("targetOffset")) if row.get("targetOffset") is Array else Vector3.ZERO
				at[2] = 0.0
		elif row.get("targetOffset") is Array:
			off = _vec(row.targetOffset)
		else:
			off = Vector3.ZERO if tb != null else Vector3(0, hit_height(target), 0)
	else:
		at = attach(caster, row.get("bone"))
		off = _vec(row.get("offset"))
		if p160_root(row) and row.get("bone") != null and str(row.get("bone")) == "*":
			at[2] = 0.0
	off.y += at[2]
	var parent: Node3D = at[0]
	var frame: int = at[1]
	var scale_u: = 1.0
	var mob_base: = str(row.get("scale", "")) == "MOB_BASE"
	p232_note(caster, row)
	if mob_base:
		var s: = parent.global_transform.basis.y.length()
		scale_u = s if absf(s - 1.0) > 0.001 else model_scale(target if (on_target and _ok(target)) else caster)
		if p30b_status_row(row):
			scale_u = scale_u / FxPlayer.ROOT_SCALE
		scale_u *= p232_scale(caster)
	var loop: bool = o.get("loop", false)
	var life: float = float(o.stop_after_ms) if o.get("stop_after_ms") != null else (INF if loop else float(o.get("duration_ms", D6)))
	if row.get("aimed", false) and not on_target:

		var aim: Vector3 = o.get("aim_dir", Vector3.ZERO)
		var mv: FxMover = null
		if not _rec:
			mv = FxMover.attach(parent, FxPlayer._frame_basis(parent, frame), off, aim, life)
			state.get_or_add("handles", []).append(mv.handle())
		for key in ["path", "path2"]:
			var p = row.get(key)
			if p == null:
				continue
			var ao: = {"duration_ms": o.get("duration_ms", D6), "loop": loop, "frame": FxPlayer.Frame.WORLD}
			if mob_base:
				ao.scale_u = scale_u
			var h: = FxPlayer.play(str(p), mv, ao)
			state.get_or_add("handles", []).append(h)
			if mv:
				mv.handles.append(h)
			if loop and o.get("stop_after_ms") != null:
				_stop_later(caster, float(o.stop_after_ms), h, str(p))
		if mv or _rec:
			var md: = _model(row.get("model"), mv)
			if mv:
				mv.model = md
				p246_on_hand(mv, row, state)
		return
	var fd = o.get("face_dir")


	var follows: = act == "AT_ONE_FOLLOW" or act == "AT_LOOP"
	if fd != null and not on_target and parent != caster and not follows:

		var wp: = _world_point(parent, frame, off)
		parent = caster
		frame = FxPlayer.Frame.ENTITY
		off = _local_point(caster, frame, wp)
	var pr = _post_rot(row)
	var pid: = _id(parent)
	var model = row.get("model") if not act.begins_with("AT_MOV") else null
	var play_once: = func() -> void :
		var parent_n: = _n(pid)
		if parent_n == null:
			return
		for key in ["path", "path2"]:
			var p = row.get(key)
			if p == null:
				continue
			var opts: = {"offset": off, "duration_ms": o.get("duration_ms", D6), "loop": loop, "hold_ms": _fx_ms(row) if not loop else 0.0, 
				"frame": frame, "scale_u": scale_u, "p_cast_rigid": not on_target and not bool(o.get("p_no_rigid", false))}
			_fade_opts(row, opts)
			if fd != null:
				opts.face_dir = fd
			if pr != null:
				opts.post_rot = pr
			var h: = FxPlayer.play(str(p), parent_n, opts)
			state.get_or_add("handles", []).append(h)
			if log_timing and h != null and h.root() != null:
				print("JOBSRO fxpos ", str(p).get_file(), " act ", act, " caster ", (caster.global_position if _ok(caster) else null), " target ", (target.global_position if _ok(target) else null), " parent ", parent_n.name, " root ", h.root().global_position, " off ", off, " frame ", frame)
			if loop and o.get("stop_after_ms") != null:
				_stop_later(caster, float(o.stop_after_ms), h, str(p))
		if model != null:

			if _rec:
				_model(model, null)
			else:
				var mv2: = FxMover.attach(parent_n, FxPlayer._frame_basis(parent_n, frame), off, o.get("aim_dir", Vector3.ZERO), life)
				mv2.model = FxModel.spawn(str(model), mv2)
				state.get_or_add("handles", []).append(mv2.handle())
				p246_on_hand(mv2, row, state)
	play_once.call()
	for e in range(1, int(row.get("repeat", 1))):
		_timer(caster, e * m6(row), play_once)


static func _world_point(n: Node3D, frame: int, off: Vector3) -> Vector3:
	var C: = FxPlayer._frame_basis(n, frame)
	return n.global_transform * (C * Vector3(off.x, off.y, - off.z))

static func _local_point(n: Node3D, frame: int, wp: Vector3) -> Vector3:
	var C: = FxPlayer._frame_basis(n, frame)
	var l: = C.inverse() * (n.global_transform.affine_inverse() * wp)
	return Vector3(l.x, l.y, - l.z)




static func windup(caster: Node3D, group_id: String, target: Node3D = null) -> Dictionary:
	var g0: = group(group_id)
	var hw: = p89_hide_weapon(caster, group_id, float(g0.get("castMs", 0)) + float(g0.get("actionMs", 0)))
	if p23g_skip(caster, "windup"):
		return {"p89hw": hw}
	var st: = {"handles": [], "cast": [], "p89hw": hw}
	var g: = group(group_id)
	if g.is_empty() or not _ok(caster):
		return st
	var p420_fx2: = ( not _rec) and P420_FX2SKILL.enabled(group_id)
	if p420_fx2:
		st["fx2"] = P420_FX2SKILL.windup(caster, group_id, target, st)
	var cast_ms: = float(g.get("castMs", 0))
	var act_ms: = float(g.get("actionMs", 0))
	var cid: = _id(caster)
	var tid: = _id(target)
	var aim: = face_dir(caster, target)


	var ready_end: = float(g.get("readyMs", 0)) if cast_ms > float(g.get("readyMs", 0)) + 120.0 and p160_on("ready_end", group_id) else 0.0
	for row in (g.effects if not p420_fx2 else []):
		match str(row.phase):
			"READY", "WAIT":
				var delay: = float(g.get("readyMs", 0)) if row.phase == "WAIT" else 0.0
				var r: Dictionary = row
				_timer(caster, delay, func() -> void :
					if st.get("done", false):
						return
					var tmp: = {"handles": [], "p246_key": p24a_key_of(g)}
					spawn_row(_n(cid), _n(tid), r, {"loop": true, "duration_ms": m6(r), "aim_dir": aim}, tmp)
					p93_reg_add(st, r, tmp.handles)
					st.cast.append_array(tmp.handles)
					if r.phase == "READY" and ready_end > 0.0 and not _rec:
						var hs: Array = (tmp.handles as Array).duplicate()
						var fa: = p161_fade_a(r)
						_timer(_n(cid), ready_end, func() -> void :
							for h in hs:
								p161_fade(h, fa, 20)))
			"ACT_S", "ACT_OS":
				if g.has("shotEvents"):
					continue
				if str(row.phase) == "ACT_S" and load("res://scripts/fx/buff_fx.gd").p258_efta(group_id):
					continue
				p229_init()
				if row.get("p229_aura", false):
					continue
				var r2: Dictionary = row
				var on_t: = p103_on_target(group_id, caster, target) and p103_row(r2)
				_timer(caster, float(row.atMs), func() -> void :
					if st.get("cut", false):
						return
					if on_t:
						spawn_row(_n(tid), _n(cid), r2, {"loop": false, "duration_ms": p6(g, r2)}, st)
					else:
						spawn_row(_n(cid), _n(tid), r2, {"loop": false, "duration_ms": p6(g, r2)}, st))
			"ACT_L", "ACT_OL":
				if g.has("shotEvents"):
					continue
				var r3: Dictionary = row
				_timer(caster, float(row.atMs), func() -> void :
					if st.get("cut", false):
						return
					spawn_row(_n(cid), _n(tid), r3, {"loop": true, "duration_ms": m6(r3), "stop_after_ms": maxf(600.0, cast_ms + act_ms)}, st))
	if (P240_ROW_GROUPS.has(group_id) or FxGraph.p240_all) and not p420_fx2:
		p238_windup(caster, target, g, st)
	var tr = g.get("trail")
	if trails_enabled and tr is Dictionary and g.get("clip") != null:
		if _rec:
			FxTrail.warm_material(p160_trail_op(group_id, str(tr.op)), str(tr.texture))
		else:


			var t_on: = 0.0 if (FxTrail.p256_on and float(g.get("readyMs", 0) or 0) > 0.0) else cast_ms
			var t_len: = (cast_ms + act_ms - t_on) if FxTrail.p256_on else act_ms
			_timer(caster, t_on, func() -> void :
				if st.get("cut", false):
					return
				var c: = _n(cid)
				if c == null:
					return
				var a: = c.find_child("ai_start", true, false) as Node3D
				var b: = c.find_child("ai_end", true, false) as Node3D
				if a and b:
					FxTrail.start(a, b, str(tr.texture), tr.color, t_len, float(tr.lengthMs), p160_trail_op(group_id, str(tr.op))))
	return st


static func fire(caster: Node3D, skill_id_or_group: String, target: Node3D = null, windup_state = null) -> Dictionary:
	if p23g_skip(caster, "fire"):
		return {}
	if not (windup_state is Dictionary and bool(windup_state.get("p89hw", false))):
		var gh: = group(group_of_skill(skill_id_or_group))
		p89_hide_weapon(caster, group_of_skill(skill_id_or_group), float(gh.get("actionMs", 0)))
	var gid: = group_of_skill(skill_id_or_group)
	var g: = group(gid)
	var p93_keep: Array = []
	if windup_state is Dictionary:
		var killed: = p93_killed_ids(g)
		var wr: Dictionary = windup_state.get("p93reg", {})
		for id in wr:
			if killed.has(int(id)):
				p93_keep.append_array(wr[id])
		for h in windup_state.get("cast", []):
			if not p93_keep.has(h):
				h.stop()
		if not p93_keep.is_empty():
			p93_safety_stop(caster, p93_keep, g)
		windup_state.cast = []
		windup_state["p238_fired"] = true
		windup_state.done = true
	var st: = {"handles": [], "p93reg": windup_state.get("p93reg", {}) if windup_state is Dictionary else {}}
	if windup_state is Dictionary:
		st["p238"] = windup_state.get("p238", {})
	if g.is_empty() or not _ok(caster):
		return st
	st["p103"] = p103_on_target(gid, caster, target)
	if ( not _rec) and P420_FX2SKILL.enabled(gid):
		st["fx2"] = P420_FX2SKILL.fire(caster, gid, target, windup_state.get("fx2") if windup_state is Dictionary else null, shot_timing(caster, gid))
		return st
	if not (windup_state is Dictionary) and float(g.get("castMs", 0)) <= 0.0 and not _rec and p160_on("instant_ready", gid):
		for row0 in g.get("effects", []):
			if str(row0.get("phase", "")) == "READY":
				var n0: = (st.handles as Array).size()
				spawn_row(caster, target, row0, {"loop": true, "duration_ms": m6(row0)}, st)
				for h0 in (st.handles as Array).slice(n0):
					p161_fade(h0, p161_fade_a(row0), 20)
	if g.has("shotEvents"):
		_fire_rows_v(caster, target, g, st, shot_timing(caster, gid))
	else:
		_fire_rows(caster, target, g, data().hitPlans.get(skill_id_or_group, []), st)
	p70_blink_rows(caster, target, g, st)
	return st



static func _fire_rows(caster: Node3D, target: Node3D, g: Dictionary, plan: Array, st: Dictionary) -> void :
	var fd: = face_dir(caster, target)
	var cid: = _id(caster)
	var tid: = _id(target)
	var mov_i: = 0
	for row in g.effects:
		var ph: = str(row.phase)
		var act: = str(row.actType)
		if (ph != "SHOT" and ph != "S_RETURN") or act == "AT_DMG_POS":
			continue
		if act.begins_with("AT_MOV") and _ok(target):
			var delay: = float(plan[mov_i]) if mov_i < plan.size() else 0.0
			mov_i += 1
			var r: Dictionary = row
			_timer(caster, delay, func() -> void : _projectile(_n(cid), _n(tid), g, r, st))
			continue
		var se: = int(row.get("startEvent", 1))
		var t: = float(plan[se - 1]) if se > 1 and se - 1 < plan.size() else 0.0
		if _mv_type(row) == "MOV_STRAIGHT" and target != null:
			var rf: Dictionary = row
			_timer(caster, t, func() -> void : _fall(_n(tid), rf, st))
			continue
		var r2: Dictionary = row
		var o: = {"loop": false, "duration_ms": p6(g, row), "face_dir": fd}
		if act == "AT_LOOP":
			var u: = float(g.get("actionMs", 0))
			o = {"loop": true, "duration_ms": m6(row), "stop_after_ms": maxf(600.0, u - t), "face_dir": fd}
		_timer(caster, t, func() -> void : spawn_row(_n(cid), _n(tid), r2, o, st))























const SHAKE: = {"0": [0.12, 280.0], "1": [0.2, 400.0], "2": [0.3, 520.0]}
const ARC_K: = 0.25
const PIERCE_U: = 30.0
const COPY_GAP_MS: = 80.0

static func _female(e) -> bool:
	if e == null or not is_instance_valid(e):
		return false
	var c = e.get("chr")
	return c != null and bool(c.get("female"))


static func ev_ms(row: Dictionary, caster) -> float:
	var ev = row.get("evMs")
	if ev is Dictionary:
		return float(ev.get("w", ev.get("m", 0))) if _female(caster) else float(ev.get("m", 0))
	return 0.0

static func _mv(row: Dictionary) -> Dictionary:
	var mv = row.get("movement")
	return mv if mv is Dictionary else {}


static func flight_of(row: Dictionary, d_sro: float) -> float:
	if _moving(row):
		return d_sro / maxf(1.0, p93_speed(row, false)) * 1000.0
	var mv: = _mv(row)
	var v0: = float(mv.get("p2", 0))
	var v1: = float(mv.get("p3", 0))
	if v0 <= 0.0:
		v0 = v1 if v1 > 0.0 else 400.0
	if v1 <= 0.0:
		v1 = v0
	if absf(v1 - v0) < 0.001:
		return d_sro / v0 * 1000.0
	return d_sro / (v1 - v0) * log(v1 / v0) * 1000.0


static func _fade_opts(row: Dictionary, opts: Dictionary) -> void :
	var f = row.get("fade")
	if f is Array and f.size() >= 2 and float(f[1]) >= 0.0:
		opts.fade_in_ms = float(f[0])
		opts.fade_out_ms = float(f[1])


static func _yaw(e: Node3D) -> float:
	var r = e.get("rot_draw")
	if r == null or is_nan(float(r)):
		r = e.get("rot_y")
	return float(r) if r != null else 0.0



static func _frame_off(e: Node3D, off_ours) -> Vector3:
	if not (off_ours is Array) or off_ours.size() < 3:
		return Vector3.ZERO
	var r: = _yaw(e)
	var f: = Vector3(sin(r), 0.0, cos(r))
	var side: = Vector3(f.z, 0.0, - f.x)
	var raw_z: = - float(off_ours[2])
	var b: = side * float(off_ours[0]) + Vector3.UP * float(off_ours[1]) - f * raw_z
	return Vector3(b.x, b.y, - b.z) * S6

static func _is_player_view(a, b) -> bool:
	return (a != null and is_instance_valid(a) and bool(a.get("is_self"))) or (b != null and is_instance_valid(b) and bool(b.get("is_self")))

static func shake_for(row: Dictionary, caster, target) -> void :
	var sc: = str(row.get("script", ""))
	if not sc.begins_with("SCT_SHAKECAM") or _rec or not _is_player_view(caster, target):
		return
	var lv: Array = SHAKE.get(sc.right(1), SHAKE["1"])
	var n: Node = caster if caster != null and is_instance_valid(caster) else target
	var cam = n.get_viewport().get_camera_3d() if n != null and is_instance_valid(n) else null
	if cam != null and cam.has_method("shake"):
		cam.shake(float(lv[0]), float(lv[1]))

static func _moving(row: Dictionary) -> bool:
	var t: = str(_mv(row).get("type", ""))
	return t != "" and t != "MOV_NONE"


static func _start_ms(row: Dictionary, caster, shot: Array = [0.0, 1.0]) -> float:

	return maxf(0.0, float(shot[0]) + ev_ms(row, caster) / maxf(0.05, float(shot[1])))




static func shot_timing(caster, gid: String) -> Array:
	var g: = group(gid)
	var cast: = float(g.get("castMs", 0))
	var ready: = float(g.get("readyMs", 0))
	var off: = - cast
	if ready > 0.0:
		off = 0.0 if cast > ready + 120.0 else ready - cast
	var f: = 1.0
	var an = caster.get("anim") if caster != null and is_instance_valid(caster) else null
	var sk = an.get("_sk") if an != null else null
	if sk is Dictionary and str(sk.get("group", "")) == gid and sk.has("shot_at"):
		var now: = float(Time.get_ticks_msec())
		var d: = float(sk.shot_at) - now
		if d <= 0.0 and d > - (cast + 1500.0):
			off = d
		f = float(sk.get("shot_f", 1.0))
	return [minf(0.0, off), f]


static func row_flight(row: Dictionary, caster: Node3D, target: Node3D) -> float:
	if not _moving(row) or not _ok(caster):
		return 0.0
	var act: = str(row.actType)
	if act.begins_with("AT_TARGET"):
		var a: Array = row.get("offset", [0, 0, 0])
		var b: Array = row.get("targetOffset", [0, 0, 0])
		return flight_of(row, Vector3(float(a[0]) - float(b[0]), float(a[1]) - float(b[1]), float(a[2]) - float(b[2])).length())
	if act == "AT_MOV_OPTION":
		var ao = row.get("actOption")
		return flight_of(row, float(ao[2]) if ao is Array and ao.size() > 2 else 50.0)
	if not _ok(target):
		return 0.0
	return flight_of(row, caster.global_position.distance_to(target.global_position) / S6)


static func impact_plan(caster: Node3D, skill_id: String, target: Node3D) -> Array:
	var gid: = group_of_skill(skill_id)
	var g: = group(gid)
	if not g.has("shotEvents"):
		return []
	var shot: = shot_timing(caster, gid)

	var out: Array = []
	var seen: = {}
	for row in g.effects:
		if (row.phase == "SHOT" or row.phase == "S_RETURN") and row.get("dmgEvent", false):
			var k: = "%d|%s" % [int(row.get("startEvent", 0)), str(_mv(row).get("p1", 0))] if not _moving(row) else str(seen.size()) + "m"
			if seen.has(k):
				continue
			seen[k] = true
			out.append(_start_ms(row, caster, shot) + row_flight(row, caster, target))
	out.sort()
	return out


static var log_timing: = false
static func _tlog(t0: float, what: String) -> void :
	if log_timing:
		print("JOBSRO fxrow +%d ms %s" % [Time.get_ticks_msec() - int(t0), what])



static var _frame_no: = -1
static var _frame_ms: = 0.0
static func _at(node, t0: float, ms: float, cb: Callable) -> void :



	var f: = Engine.get_process_frames()
	if f != _frame_no:
		_frame_no = f
		_frame_ms = float(Time.get_ticks_msec())
	var d: = ms - (float(Time.get_ticks_msec()) - t0)
	if d <= 0.0:
		_timer(node, d, cb)
		return
	var pdt: = (node as Node).get_process_delta_time() if node != null and is_instance_valid(node) else 0.0
	_timer(node, ms - maxf(0.0, _frame_ms - t0) + pdt * 1000.0, cb)

static func _fire_rows_v(caster: Node3D, target: Node3D, g: Dictionary, st: Dictionary, shot: Array = [0.0, 1.0]) -> void :
	var t0: = float(Time.get_ticks_msec())
	_tlog(t0, "shot start %+d ms, speed %.2f" % [shot[0], shot[1]])
	var fd: = face_dir(caster, target)
	var cid: = _id(caster)
	var tid: = _id(target)
	var first_arrival: = -1.0


	var sm = g.get("shotMs")
	var clip_ms: = 0.0
	if sm is Dictionary:
		clip_ms = float(sm.get("w", sm.get("m", 0))) if _female(caster) else float(sm.get("m", 0))
	var loop_end: = maxf(float(g.get("actionMs", 0)), float(shot[0]) + clip_ms / maxf(0.05, float(shot[1])))
	for row in g.effects:
		if (row.phase == "SHOT" or row.phase == "S_RETURN") and _moving(row):
			var fa: = _start_ms(row, caster, shot) + row_flight(row, caster, target)
			first_arrival = fa if first_arrival < 0.0 else minf(first_arrival, fa)
	var p238_i: = -1
	for row in g.effects:
		p238_i += 1
		if (st.get("p238", {}) as Dictionary).has(p238_i):
			continue
		var ph: = str(row.phase)
		var act: = str(row.actType)
		var r: Dictionary = row
		var t: = _start_ms(row, caster, shot)
		if ph.begins_with("ACT"):


			if ph == "ACT_L" or ph == "ACT_OL":
				continue
			p229_init()
			if r.get("p229_aura", false):
				continue
			var o: = {"loop": false, "duration_ms": p6(g, row)}
			var on_t: = bool(st.get("p103", false)) and p103_row(r)
			_at(caster, t0, t, func() -> void :
				_tlog(t0, "%s %s %s (plan %d)" % [r.phase, r.actType, str(r.get("path", "")).get_file(), t])
				if on_t:
					spawn_row(_n(tid), _n(cid), r, o, st)
				else:
					spawn_row(_n(cid), _n(tid), r, o, st))
			continue
		if (ph != "SHOT" and ph != "S_RETURN") or act == "AT_DMG_POS":
			continue
		var sc: = str(row.get("script", ""))
		if sc.begins_with("SCT_SHAKECAM"):
			var at_ms: = t
			if sc.begins_with("SCT_SHAKECAM_MOV"):
				if _moving(row):
					at_ms = t + row_flight(row, caster, target)
				elif first_arrival >= 0.0:
					at_ms = first_arrival
			_at(caster, t0, at_ms, func() -> void :
				_tlog(t0, "shake %s (plan %d)" % [sc, at_ms])
				shake_for(r, _n(cid), _n(tid)))
		if int(row.get("kill", 0)) > 0:
			_at(caster, t0, t, func() -> void : p93_kill(st, int(r.kill), g))
		var n: = maxi(1, int(row.get("createCnt", 1)))
		for k in n:
			var tk: = t + k * COPY_GAP_MS
			if act.begins_with("AT_MOV") and act != "AT_MOV_OPTION":
				if _ok(target):
					_at(caster, t0, tk, func() -> void :
						_tlog(t0, "%s %s projectile (plan %d, flight %d)" % [r.phase, r.actType, tk, row_flight(r, _n(cid), _n(tid))])
						_projectile_v(_n(cid), _n(tid), r, st, g))
			elif act == "AT_MOV_OPTION":
				_at(caster, t0, tk, func() -> void : _option_shard(_n(cid), r, st))
			elif act.begins_with("AT_TARGET") and _moving(row):
				if target != null:
					_at(caster, t0, tk, func() -> void :
						_tlog(t0, "%s %s fall (plan %d, flight %d)" % [r.phase, r.actType, tk, row_flight(r, _n(cid), _n(tid))])
						_fall_v(_n(tid), r, st))
			elif act == "AT_STOP":
				_at(caster, t0, tk, func() -> void : _stop_row(_n(cid), r, st))
			else:
				var o2: = {"loop": false, "duration_ms": p6(g, row), "face_dir": fd}
				if act == "AT_LOOP":
					o2 = {"loop": true, "duration_ms": m6(row), "stop_after_ms": maxf(600.0, loop_end - t), "face_dir": fd}
				_at(caster, t0, tk, func() -> void :
					_tlog(t0, "%s %s %s (plan %d)" % [r.phase, r.actType, str(r.get("path", "")).get_file(), tk])
					var n0: int = (st.handles as Array).size()
					spawn_row(_n(cid), _n(tid), r, o2, st)
					p93_reg_add(st, r, (st.handles as Array).slice(n0)))




static func _projectile_v(caster: Node3D, target: Node3D, row: Dictionary, st: Dictionary, g: Dictionary = {}) -> void :
	if not _ok(caster) or not _ok(target):
		return
	var typ: = _mv_type(row)
	if typ == "MOV_HWAN":
		_projectile(caster, target, {"projectileSpeed": 0, "effects": []}, row, st)
		return
	var v0: = p93_speed(row, true)
	var dur: = m6(row)
	var at2: = attach(caster, row.get("bone"))
	var bn: Node3D = at2[0]
	var start: = _attach_pos(at2)
	var so: = _vec(row.get("offset"), 1.0)
	if so != Vector3.ZERO:
		var C: = FxPlayer._frame_basis(bn, at2[1])
		var sc: = bn.global_transform.basis.y.length()
		start += (bn.global_transform.basis * (C * _gw(so))) * (S6 / (sc if sc > 1e-06 else 1.0))
	var goal: = p93_target_point(target, row)
	var heading: = (goal - start).normalized() if (goal - start).length_squared() > 1e-08 else face_dir(caster, target)
	var model = row.get("model")
	var weapon: = model != null and str(model).ends_with("/weapon.glb")
	var mode: = FxMover.Mode.PIERCE if (typ == "MOV_PIERCE" and not p262_on) else FxMover.Mode.HOMING
	var m: FxMover = null
	if not _rec:
		m = FxMover.launch(world3d(caster), start, v0 * S6, mode, false, heading, func(x: FxMover) -> void :
			x.target_point(goal))
		m.set_meta("p93_tid", _id(target))
		m.p93_set_fade(row.get("fade"))
		if typ == "MOV_PIERCE" and not p262_on:
			m.overshoot = PIERCE_U * S6
		else:
			m.p93_setup(p93_arc_a(row), p93_roll(row))
		st.handles.append(m.handle())
		p246_on_flying(m, g, row, st)
		if weapon:
			_clone_weapon(caster, m)
		var impact = row.get("path2")
		if impact != null:
			var wid: = _id(world3d(caster))
			var ims: = float(row.effect2Ms) if row.get("effect2Ms") != null else dur
			var mid: = _id(m)
			var p51_tid: = _id(target)
			m.on_arrive = func() -> void :
				var wn: = _n(wid)
				var mm: = _n(mid)
				if wn and mm:
					p51_impact(str(impact), p51_tid, row, true, wn, mm.global_position, ims, st)
	if model != null and not weapon:
		var mh: = _model(model, m)
		if m:
			m.model = mh
	if row.get("path") != null:
		var co: = {"duration_ms": dur, "loop": true, "frame": FxPlayer.Frame.WORLD}
		_fade_opts(row, co)
		_carry(m, str(row.path), co, st)



static func _fall_v(target: Node3D, row: Dictionary, st: Dictionary) -> void :
	if not _ok(target):
		return
	var r: = target.global_position
	var from: = r + (p292_fall_off(_vec(row.get("offset"))) if p279_on else _frame_off(target, row.get("offset")))
	var goal: = r + ((p292_fall_off(_vec(row.targetOffset)) if p279_on else _frame_off(target, row.targetOffset)) if row.get("targetOffset") is Array else Vector3.ZERO)
	var v0: = p93_speed(row, true, 200.0)
	var dur: = m6(row)
	var impact = row.get("path2")
	var impact_ms: = float(row.effect2Ms) if row.get("effect2Ms") != null else dur
	var m: FxMover = null
	if not _rec:
		var w: = world3d(target)
		m = FxMover.launch(w, from, v0 * S6, FxMover.Mode.HOMING, false, Vector3.ZERO, func(x: FxMover) -> void :
			x.target_point(goal))
		var yaw: = _yaw(target)
		m.global_basis = FxMover.look_basis(Vector3(sin(yaw), 0.0, - cos(yaw)))
		if _fall_along(row) and (goal - from).length_squared() > 1e-06:
			m.global_basis = FxMover.look_basis((goal - from).normalized())
		m.keep_basis = true
		var kb: = m.global_basis
		m.p93_set_fade(row.get("fade"))
		m.p93_setup(p93_arc_a(row), p93_roll(row))
		m.global_basis = kb
		if impact != null:
			var wid: = _id(w)
			var p51_tid: = _id(target)
			var mid: = _id(m)
			m.on_arrive = func() -> void :
				var wn: = _n(wid)
				var mm: = _n(mid)
				if wn:
					p51_impact(str(impact), p51_tid, row, false, wn, mm.global_position if mm else goal, impact_ms, st)
		st.handles.append(m.handle())
	elif impact != null:
		FxPlayer.play(str(impact), null, {"duration_ms": impact_ms, "loop": false})
	var mh: = _model(row.get("model"), m)
	if m:
		m.model = mh
	if row.get("path") != null:
		var co: = {"duration_ms": dur, "loop": true, "frame": FxPlayer.Frame.WORLD}
		_fade_opts(row, co)
		_carry(m, str(row.path), co, st)



static func _option_shard(caster: Node3D, row: Dictionary, st: Dictionary) -> void :
	if not _ok(caster):
		return
	var ao = row.get("actOption")
	var ang: = deg_to_rad(float(ao[1])) if ao is Array and ao.size() > 1 else 0.0
	var rad: = float(ao[2]) if ao is Array and ao.size() > 2 else 50.0
	var yaw: = _yaw(caster) + ang
	var dir: = Vector3(sin(yaw), 0.0, - cos(yaw))
	var from: = caster.global_position + Vector3(0, 0.3, 0)
	var goal: = from + dir * rad * S6
	var v0: = maxf(1.0, p93_speed(row, true, 100.0))
	if _rec:
		if row.get("path") != null:
			FxPlayer.play(str(row.path), null, {"duration_ms": m6(row), "loop": false})
		return
	var m: = FxMover.launch(world3d(caster), from, v0 * S6, FxMover.Mode.HOMING, false, dir, func(x: FxMover) -> void :
		x.target_point(goal))
	m.p93_setup(p93_arc_a(row), p93_roll(row))
	m.p93_set_fade(row.get("fade"))
	st.handles.append(m.handle())
	if row.get("path") != null:
		var co: = {"duration_ms": m6(row), "loop": true, "frame": FxPlayer.Frame.WORLD}
		_fade_opts(row, co)
		_carry(m, str(row.path), co, st)


static func _stop_row(caster: Node3D, row: Dictionary, st: Dictionary) -> void :
	if not _ok(caster) or row.get("path") == null:
		return
	var yaw: = _yaw(caster)
	var opts: = {"offset": _gw(caster.global_position + _frame_off(caster, row.get("offset"))), "duration_ms": m6(row), 
		"loop": false, "frame": FxPlayer.Frame.WORLD, "face_dir": Vector3(sin(yaw), 0.0, - cos(yaw))}
	_fade_opts(row, opts)
	st.handles.append(FxPlayer.play(str(row.path), world3d(caster), opts))


static func cast(caster: Node3D, group_id: String, target: Node3D = null) -> void :
	var g: = group(group_id)
	if g.is_empty() or not _ok(caster):
		return
	var w: = windup(caster, group_id, target)
	var cid: = _id(caster)
	var tid: = _id(target)
	_timer(caster, float(g.get("castMs", 0)), func() -> void : fire(_n(cid), group_id, _n(tid), w))



static func _heading(from: Vector3, to: Vector3, facing: Vector3) -> Vector3:
	var r: = Vector3(facing.x, 0.0, facing.z)
	r = r.normalized() if r.length_squared() > 1e-16 else Vector3(0, 0, -1)
	var i: = to - from
	var a: = Vector2(i.x, i.z).length()
	if a < 0.75:
		return r
	if (i.x * r.x + i.z * r.z) / a < 0.25:
		return Vector3(r.x, clampf(i.y / a, -0.5, 0.5), r.z).normalized()
	return i.normalized()


static func _projectile(caster: Node3D, target: Node3D, g: Dictionary, row: Dictionary, st: Dictionary) -> void :
	if not _ok(caster) or not _ok(target):
		return
	var typ: = _mv_type(row)
	var p2: = _mv_p2(row)
	var ps: = float(g.get("projectileSpeed", 0))
	var dur: = m6(row)
	var mv: FxMover = null
	if typ == "MOV_HWAN":
		var at: = attach(caster, row.get("bone"))
		var from: = target.global_position + Vector3(0, hit_height(target), 0)
		var sp: = (p2 if p2 > 0.0 else (ps if ps > 0.0 else 400.0)) * S6
		if not _rec:
			var bone: Node3D = at[0]
			var extra: float = at[2]
			mv = FxMover.launch(world3d(caster), from, sp, FxMover.Mode.HOMING, false, Vector3.ZERO, func(m: FxMover) -> void :
				if extra != 0.0 or bone == caster:
					m.target_entity(caster, Vector3(0, extra, 0))
				else:
					m.target_node(bone, caster))
			if p263_on:
				mv.p263_init(S6)
			st.handles.append(mv.handle())
		for key in ["path", "path2"]:
			if row.get(key) != null:
				_carry(mv, str(row[key]), {"duration_ms": dur, "loop": true, "frame": FxPlayer.Frame.WORLD}, st)
		var mh: = _model(row.get("model"), mv)
		if mv:
			mv.model = mh
		return
	var at2: = attach(caster, row.get("bone"))
	var bn: Node3D = at2[0]
	var start: = _attach_pos(at2)
	var so: = _vec(row.get("offset"), 1.0)
	if so != Vector3.ZERO:

		var C: = FxPlayer._frame_basis(bn, at2[1])
		var sc: = bn.global_transform.basis.y.length()
		start += (bn.global_transform.basis * (C * _gw(so))) * (S6 / (sc if sc > 1e-06 else 1.0))
	var speed: = (ps if ps > 0.0 else (p2 if p2 > 0.0 else 400.0)) * S6
	if p24l_row_speed(g, row) > 0.0:
		speed = p24l_row_speed(g, row) * S6
	var to_off: Vector3
	if row.get("targetOffset") is Array:
		var f: = _vec(row.targetOffset)
		to_off = _gw(f)
	else:
		to_off = Vector3(0, hit_height(target), 0)
	var goal: = target.global_position + to_off
	var heading: = _heading(start, goal, face_dir(caster, target))
	var model = row.get("model")
	var is_arrow: = model != null and str(model).contains("arrow")
	var arc: = typ == "MOV_UPR" and not is_arrow
	var mode: = FxMover.Mode.PIERCE if (typ == "MOV_PIERCE" and not p262_on) else FxMover.Mode.HOMING
	if not _rec:
		mv = FxMover.launch(world3d(caster), start, speed, mode, arc, heading, func(m: FxMover) -> void :
			m.target_entity(target, to_off)
			m.fallback = true)
		st.handles.append(mv.handle())
		p246_on_flying(mv, g, row, st)
		if row.get("throwWeapon", false) and model == null:
			_clone_weapon(caster, mv)
	var mh2: = _model(model, mv)
	if mv:
		mv.model = mh2
	var co: = {"duration_ms": dur, "loop": true, "frame": FxPlayer.Frame.WORLD}
	if str(row.get("scale", "")) == "MOB_BASE":
		co.scale_u = model_scale(caster)
	for key in ["path", "path2"]:
		if row.get(key) != null:
			_carry(mv, str(row[key]), co, st)

	for e in g.effects:
		if e.get("aimed", false) and e.get("path") != null:
			_carry(mv, str(e.path), {"duration_ms": m6(e), "loop": true, "frame": FxPlayer.Frame.WORLD}, st)
			break



static func _fall(target: Node3D, row: Dictionary, st: Dictionary) -> void :
	if not _ok(target):
		return
	var r: = target.global_position
	var from: = r + p292_fall_off(_vec(row.get("offset")))
	var goal: = r + (p292_fall_off(_vec(row.targetOffset)) if row.get("targetOffset") is Array else Vector3.ZERO)
	var p2: = _mv_p2(row)
	var speed: = (p2 if p2 > 0.0 else 200.0) * S6
	var dur: = m6(row)
	var impact = row.get("path2")
	var impact_ms: = float(row.effect2Ms) if row.get("effect2Ms") != null else dur
	var mv: FxMover = null
	if not _rec:
		var w: = world3d(target)
		var p51_goff: = goal - r
		mv = FxMover.launch(w, from, speed, FxMover.Mode.HOMING, false, Vector3.ZERO, func(m: FxMover) -> void :
			m.target_entity(target, p51_goff))
		if impact != null:
			var wid: = _id(w)
			var p51_tid: = _id(target)
			var mid: = _id(mv)
			mv.on_arrive = func() -> void :
				var wn: = _n(wid)
				var mm: = _n(mid)
				if wn:
					p51_impact(str(impact), p51_tid, row, false, wn, mm.global_position if mm else goal, impact_ms, st)
		st.handles.append(mv.handle())
	elif impact != null:
		FxPlayer.play(str(impact), null, {"duration_ms": impact_ms, "loop": false})
	var mh: = _model(row.get("model"), mv)
	if mv:
		mv.model = mh
	if row.get("path") != null:
		_carry(mv, str(row.path), {"duration_ms": dur, "loop": true, "frame": FxPlayer.Frame.WORLD}, st)


static func _carry(mv: FxMover, path: String, opts: Dictionary, st: Dictionary) -> void :
	if not opts.has("p270"):
		opts["p270"] = "world"
	if mv == null:
		if _rec:
			FxPlayer.play(path, null, opts)
		return
	if _fall_along_path(path, fx2_wsl_paths):
		opts["world_space_links"] = true
	var h: = FxPlayer.play(path, mv, opts)
	mv.handles.append(h)
	st.handles.append(h)



static func _clone_weapon(caster: Node3D, mv: FxMover) -> void :
	var chr = caster.get("chr")
	if chr == null:
		return
	var parts = chr.get("_parts")
	if not (parts is Dictionary) or not (parts.get("weapon") is Array):
		return
	var meshes: Array = []
	for ba in parts.weapon:
		if is_instance_valid(ba):
			for mi in (ba as Node).find_children("*", "MeshInstance3D", true, false):
				if (mi as MeshInstance3D).mesh != null:
					meshes.append(mi)
	if meshes.is_empty():
		return
	var ref: MeshInstance3D = meshes[0]
	for mi in meshes:
		if (mi as Node).find_child("*ai_start", true, false) != null:
			ref = mi
			break
	var a: = ref.find_child("*ai_start", true, false) as Node3D
	var b: = ref.find_child("*ai_end", true, false) as Node3D
	var inv: = ref.global_transform.affine_inverse()
	var c: = (inv * b.global_position - inv * a.global_position) if (a and b) else Vector3(0, 1, 0)
	if c.length_squared() < 1e-08:
		c = Vector3(0, 1, 0)
	c = c.normalized()


	var M: = Basis.from_scale(Vector3(1, 1, -1))
	var q: = Quaternion(c, Vector3(0, 0, 1))
	var sc: = ref.global_transform.basis.get_scale().abs()
	var l: = Node3D.new()
	l.name = "fx_proj_weapon"
	mv.add_child(l)
	l.transform = Transform3D(M * Basis(q) * Basis.from_scale(sc), Vector3.ZERO)
	for mi in meshes:
		var cl: = (mi as MeshInstance3D).duplicate() as MeshInstance3D
		for ch in cl.get_children():
			cl.remove_child(ch)
			ch.free()
		l.add_child(cl)
		cl.transform = inv * (mi as MeshInstance3D).global_transform
		cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func skill_hit(dst: Node3D, skill_id: String, crit: = false, hit_index: = 0, src: Node3D = null) -> void :
	if p23g_skip(src, "hit") and not (p_fx_mode == 1 and p_fx_focus(dst)):
		return
	var g: = group(group_of_skill(skill_id))
	if g.is_empty() or not _ok(dst):
		return
	if ( not _rec) and P420_FX2SKILL.enabled(group_of_skill(skill_id)):
		P420_FX2SKILL.hit(dst, group_of_skill(skill_id), crit, hit_index, src)
		return
	var fd: = face_dir(src, dst)
	var p = g.get("hitEffectCritical") if crit and g.get("hitEffectCritical") != null else g.get("hitEffect")
	var ms: = float(g.hitEffectCriticalMs) if crit and g.get("hitEffectCritical") != null else float(g.hitEffectMs)
	p93_hit(dst, src, group_of_skill(skill_id), p, ms, g)
	var rows: Array = []
	for row in g.effects:
		if row.phase == "SHOT" and row.actType == "AT_DMG_POS" and _gate(row.get("gate"), crit):
			rows.append(row)
	if not rows.is_empty():
		var row: Dictionary = rows[mini(hit_index, rows.size() - 1)]
		if p257_on and _ok(src):
			p257_dmg_pos(src, row, p6(g, row))
		else:
			for key in ["path", "path2"]:
				if row.get(key) != null:
					hit(dst, str(row[key]), p6(g, row), fd, row)






const BLOOD_Y: = 13.0 * 0.15
const BLOOD_GAP_MS: = 200.0
static var _blood_at: = {}
static func blood(dst: Node3D, lying: = false) -> void :
	if not _ok(dst) or str(dst.get("kind")) != "player":
		return
	if not p_fx_ok(dst):
		return
	var now: = float(Time.get_ticks_msec())
	var k: = dst.get_instance_id()
	if now - float(_blood_at.get(k, -1000000000.0)) < BLOOD_GAP_MS:
		return
	_blood_at[k] = now
	if lying:
		FxPlayer.play(HE + "hit_2_redblood_down.json", dst, {"offset": Vector3(0, 0.3, 0), "duration_ms": HIT_MS, "loop": false})
	else:
		FxPlayer.play(HE + "hit_2_redblood.json", dst, {"offset": Vector3(0, BLOOD_Y, 0), "duration_ms": HIT_MS, "loop": false})


static func weapon_type_of_item(item_id: String) -> String:
	var d = load("res://scripts/character.gd").item_defs().get(item_id, {})
	return str(d.get("wt", "")) if d is Dictionary else ""



const HE: = "res://assets/fx/effects/hiteffect/"
const CH_AUTO_HIT: = {"sword": ["hit_3_normal", "hit_3_critical"], "blade": ["hit_3_normal", "hit_3_critical"], 
	"spear": ["hit_3_normal", "hit_3_critical"], "glavie": ["hit_3_normal", "hit_3_critical"], 
	"bow": ["hit_3_bow", "hit_3_bowcritical"], "": ["hit_3_hand", "hit_3_critical"], "unarmed": ["hit_3_hand", "hit_3_critical"]}

static func auto_hit(dst: Node3D, weapon_type: String, crit: = false, src: Node3D = null) -> bool:
	var e = data().autoHit.get(weapon_type)
	if e == null and CH_AUTO_HIT.has(weapon_type):
		var ch: Array = CH_AUTO_HIT[weapon_type]
		e = {"hit": HE + ch[0] + ".json", "crit": HE + ch[1] + ".json"}
	if e == null or not _ok(dst):
		return false
	var p = e.crit if crit and e.get("crit") != null else e.hit
	p93_hit(dst, src, "", p, HIT_MS, {})
	return true





static func auto_swing(src: Node3D, target: Node3D, weapon_type: String, crit: = false, release_ms: = -1.0) -> bool:
	var d = AUTO_SWING.get(weapon_type)
	if d == null or not _ok(src):
		return false
	var sid: = _id(src)
	var tid: = _id(target)
	var rel: float = release_ms if release_ms >= 0.0 else float(d.releaseMs)
	_timer(src, rel, func() -> void :
		var s: = _n(sid)
		var t: = _n(tid)
		if s == null or t == null:
			return
		var at: = attach(s, d.bone)
		var from: = _attach_pos(at)
		var ao = d.get("aimOffset")
		var off: = _gw(Vector3(float(ao[0]), float(ao[1]), float(ao[2])) * 0.15) if ao is Array else Vector3(0, hit_height(t), 0)
		var mv: FxMover = null
		if not _rec:
			mv = FxMover.launch(world3d(s), from, float(d.speedU), FxMover.Mode.HOMING, false, Vector3.ZERO, func(m: FxMover) -> void :
				m.target_entity(t, off))
		if d.get("model") != null:
			var md: = _model("fx/projectiles/%s_%s.glb" % [d.model, "critical" if crit else "normal"], mv)
			if mv:
				mv.model = md
				if not p246_on:
					p24a_on_arrow(mv, "auto:" + weapon_type, {"handles": []})

		elif d.get("flightFx") != null:
			var opts: = {"duration_ms": 2000.0, "loop": true, "frame": FxPlayer.Frame.WORLD}
			if d.get("worldSpaceTrail", false):
				opts.world_space_links = true
			_carry(mv, str(d.flightFx), opts, {"handles": []}))
	return true



static func auto_flight_ms(src: Node3D, dst: Node3D, weapon_type: String, swing_shown: = false) -> float:
	var d = AUTO_SWING.get(weapon_type)
	if d == null:
		return 0.0
	var a: = 0.0
	if _ok(src) and _ok(dst):
		var v: = dst.global_position - src.global_position
		a = minf(900.0, roundf(Vector2(v.x, v.z).length() / float(d.speedU) * 1000.0))
	return maxf(1.0, a) if swing_shown else float(d.releaseMs) + a



static func flight_ms(caster: Node3D, skill_id: String, target: Node3D) -> float:
	if not _ok(caster) or not _ok(target):
		return 0.0
	var g: = group(group_of_skill(skill_id))
	if g.is_empty():
		return 0.0
	for e in g.effects:
		if (e.phase == "SHOT" or e.phase == "S_RETURN") and str(e.actType).begins_with("AT_MOV"):
			var ps: = float(g.get("projectileSpeed", 0))
			var p2: = _mv_p2(e)
			var c: = (ps if ps > 0.0 else (p2 if p2 > 0.0 else 400.0)) * S6
			if p24l_row_speed(g, e) > 0.0:
				c = p24l_row_speed(g, e) * S6
			var v: = target.global_position - caster.global_position
			return minf(1500.0, roundf(Vector2(v.x, v.z).length() / maxf(1.0, c) * 1000.0))
	return 0.0




static func _mon_def(msk_id: String) -> Dictionary:
	if _mon_defs.has(msk_id):
		return _mon_defs[msk_id]
	var m: Dictionary = monster_data().get(msk_id, {})
	var out: = {}
	if not m.is_empty():
		var fire_rows: Array = []
		var contact: Array = []
		var hits: Array = []
		for e in m.effects:
			var act: = str(e.actType)
			if act == "AT_DMG_POS":
				hits.append(e)
			elif act.begins_with("AT_MOV"):
				if e.get("dmgEvent", false) and e.get("path2") != null:
					var o: Dictionary = (e as Dictionary).duplicate()
					o.erase("effect2Ms")
					o.erase("effectMs")
					var hr: = o.duplicate()
					hr.actType = "AT_DMG_POS"
					hr.path = e.path2
					hr.path2 = null
					if e.get("effect2Ms") != null:
						hr.effectMs = e.effect2Ms
					hits.append(hr)
					var fr: = o.duplicate()
					if e.get("effectMs") != null:
						fr.effectMs = e.effectMs
					fr.path2 = null
					fire_rows.append(fr)
				else:
					fire_rows.append(e)
			elif e.get("dmgEvent", false):
				contact.append(e)
			else:
				fire_rows.append(e)
		var has_proj: = false
		for r in fire_rows:
			if str(r.actType).begins_with("AT_MOV"):
				has_proj = true
		out = {"fire": {"castMs": 0, "actionMs": 2000, "projectileSpeed": 0, "effects": fire_rows}, 
			"contact": contact, "hit": hits, "has_proj": has_proj, "def": m}
	_mon_defs[msk_id] = out
	return out


static func monster_hit(dst: Node3D, msk_id: String, crit: = false, src: Node3D = null) -> void :
	var md: = _mon_def(msk_id)
	if md.is_empty() or not _ok(dst):
		return
	var m: Dictionary = md.def
	var fd: = face_dir(src, dst)
	var a: = model_scale(dst)
	var p = m.get("hitEffectCritical") if crit and m.get("hitEffectCritical") != null else m.get("hitEffect")
	var ms: = float(m.hitEffectCriticalMs) if crit and m.get("hitEffectCritical") != null else float(m.hitEffectMs)
	if p != null:
		hit(dst, str(p), ms, fd, {}, a)
	for r in md.hit:
		if not _gate(r.get("gate"), crit):
			continue
		for key in ["path", "path2"]:
			if r.get(key) != null:
				hit(dst, str(r[key]), p6(md.fire, r), fd, r, a if str(r.get("scale", "")) == "MOB_BASE" else 1.0)





static func monster_action(mob: Node3D, msk_id: String, target: Node3D, cast_ms: = 0.0, contact_ms: = 0.0, msg: Dictionary = {}) -> bool:
	var md: = _mon_def(msk_id)
	var has_proj: bool = md.get("has_proj", false)
	if not _ok(mob):
		return has_proj
	var mid: = _id(mob)
	var tid: = _id(target)
	if bool(msg.get("projectile", false)) and str(msg.get("school", "")) == "physical" and not has_proj:
		_timer(mob, cast_ms, func() -> void : _mob_arrow(_n(mid), _n(tid), cast_ms, contact_ms, msk_id))
	if md.is_empty():
		return has_proj
	md.fire["p24a_key"] = "mon:" + msk_id
	var fd: = face_dir(mob, target)
	_timer(mob, cast_ms, func() -> void :
		var mo: = _n(mid)
		if mo:
			_fire_rows(mo, _n(tid), md.fire, [], {"handles": []}))
	if not (md.contact as Array).is_empty():
		_timer(mob, maxf(0.0, contact_ms), func() -> void :
			for row in md.contact:
				spawn_row(_n(mid), _n(tid), row, {"loop": false, "duration_ms": p6(md.fire, row), "face_dir": p221b_fd(row, fd)}, {"handles": []}))
	return has_proj


static func _mob_arrow(mob: Node3D, target: Node3D, cast_ms: float, contact_ms: float, msk_id: = "") -> void :
	if mob == null or target == null:
		return
	var from: = mob.global_position + Vector3(0, hit_height(mob), 0)
	var o: = hit_height(target)
	var s: = maxf(120.0, contact_ms - cast_ms)
	var v: = target.global_position - mob.global_position
	var c: = Vector2(v.x, v.z).length()
	if _rec:
		_model(ARROW_NORMAL, null)
		return
	var mv: = FxMover.launch(world3d(mob), from, maxf(8.0, c / s * 1000.0), FxMover.Mode.HOMING, false, Vector3.ZERO, func(m: FxMover) -> void :
		m.target_entity(target, Vector3(0, o, 0)))
	mv.model = FxModel.spawn(ARROW_NORMAL, mv)
	p24a_on_arrow(mv, "mon:" + msk_id, {"handles": []})


static func hit(dst: Node3D, path: String, ms: float, fd: Vector3, row: Dictionary = {}, scale_u: = 1.0) -> FxPlayer.Handle:
	var tb = row.get("targetBone")
	var at: = attach(dst, tb) if tb != null else [dst, FxPlayer.Frame.ENTITY, 0.0]
	var off: Vector3
	if row.get("targetOffset") is Array:
		off = _vec(row.targetOffset)
	elif tb == null and p127_has(dst):
		off = p127_off(dst, fd, int(at[1]))
	else:
		off = Vector3.ZERO if tb != null else Vector3(0, hit_height(dst), 0)
	off.y += at[2]
	var opts: = {"offset": off, "duration_ms": ms, "loop": false, "face_dir": fd, "frame": at[1], "scale_u": scale_u}
	var pr = _post_rot(row) if not row.is_empty() else null
	if pr != null:
		opts.post_rot = pr
	return FxPlayer.play(path, at[0], opts)


static func level_up(ent: Node3D) -> FxPlayer.Handle:
	var e: Dictionary = misc().itemFx.get("levelup", {})
	if e.get("useEffect") == null:
		return FxPlayer.Handle.new()
	return FxPlayer.play(str(e.useEffect), ent, {"duration_ms": float(e.useDurationMs), "loop": false})


static func item_used(ent: Node3D, group_key: String) -> FxPlayer.Handle:
	var e: Dictionary = misc().itemFx.get(group_key, {})
	if e.get("useEffect") == null:
		return FxPlayer.Handle.new()
	return FxPlayer.play(str(e.useEffect), ent, {"duration_ms": float(e.useDurationMs), "loop": false})


static func aura(ent: Node3D, group_id: String) -> Array:
	var g: = group(group_id)
	var st: = {"handles": []}
	if g.is_empty():
		return []
	p229_init()
	for row in g.effects:
		if row.phase == "ACT_L" or row.phase == "ACT_OL" or row.get("p229_aura", false):
			spawn_row(ent, null, row, {"loop": true, "duration_ms": m6(row), "p_no_rigid": true}, st)
	if g.get("skillObject") != null and not group_id.begins_with(P20X_CIRCLE):
		var so: = FxPlayer.play(str(g.skillObject), ent, {"duration_ms": D6, "loop": true})
		st.handles.append(so)
		_p20w_pin(so, ent, 0)
	return st.handles



static func groups_from_self(self_info: Dictionary) -> Array:
	var out: = {}
	for s in self_info.get("knownSkills", []):
		var gid: = str(s.get("groupId", s.get("id", ""))) if s is Dictionary else str(s)
		gid = group_of_skill(gid)
		if gid != "" and data().groups.has(gid):
			out[gid] = true
	var hb = self_info.get("hotbar", {})
	if hb is Dictionary:
		for pg in hb.get("pages", []):
			if pg is Array:
				for e in pg:
					if e is Dictionary and str(e.get("kind", "")) == "skill" and data().groups.has(str(e.get("groupId", ""))):
						out[str(e.groupId)] = true
	return out.keys()








static func warmup(ent: Node3D, groups: Array, weapon_types: Array = [], monster_skills: Array = [], p_scope: = 0) -> int:
	if not _ok(ent):
		return 0
	var t0: = Time.get_ticks_usec()
	data()
	monster_data()
	misc()

	var p_key: = p_warm_key(groups, weapon_types, monster_skills, p_scope)
	var p_hit = p_warm_cached(p_key)
	if p_hit is Array:
		var nc: = FxPlayer.warmup(p_hit, ent)
		if p_scope != 1:
			p_warm_fx2(ent)
		print("[fx] warmup queued %d entries (cached list, scope %d) in %.1f ms" % [nc, p_scope, (Time.get_ticks_usec() - t0) / 1000.0])
		return nc
	FxPlayer.recording = []
	_rec = true
	_rec_models = {}
	for gid in (groups if p_scope != 2 else []):
		var g: = group(str(gid))
		if g.is_empty():
			continue
		var w: = windup(ent, str(gid), ent)
		fire(ent, str(gid), ent, w)
		skill_hit(ent, str(gid) + "_1", false, 0, ent)
		skill_hit(ent, str(gid) + "_1", true, 0, ent)
		aura(ent, str(gid))
	for wt in (weapon_types if p_scope != 2 else []):
		auto_hit(ent, str(wt), false, ent)
		auto_hit(ent, str(wt), true, ent)
		auto_swing(ent, ent, str(wt), false)
		auto_swing(ent, ent, str(wt), true)
	var mons: Array = monster_skills if not monster_skills.is_empty() else monster_data().keys()
	if p_scope == 1:
		mons = []
	for msk in mons:
		monster_hit(ent, str(msk), false, ent)
		monster_hit(ent, str(msk), true, ent)
		if not monster_skills.is_empty():
			monster_action(ent, str(msk), ent, 0.0, 0.0, {"projectile": true, "school": "physical"})
	if p_scope != 2:
		level_up(ent)
		for k in ["hp", "mp", "vigor", "pill", "speed"]:
			item_used(ent, k)
	var rec: Array = FxPlayer.recording
	FxPlayer.recording = null
	_rec = false
	var entries: Array = [{"kind": "variants"}]

	var count: = {}
	for r in rec:
		var k: = "%s|%s|%s|%s|%s|%s" % [r.path, r.duration_ms, r.wsl, r.lpo, r.get("lk", false), r.get("loop", false)]
		count[k] = int(count.get(k, 0)) + 1
	for r in rec:
		var k2: = "%s|%s|%s|%s|%s|%s" % [r.path, r.duration_ms, r.wsl, r.lpo, r.get("lk", false), r.get("loop", false)]
		if count.has(k2):
			entries.append({"kind": "fx", "path": r.path, "duration_ms": r.duration_ms, "wsl": r.wsl, "lpo": r.lpo, "lk": r.get("lk", false), "loop": r.get("loop", false), 
				"copies": clampi(int(count[k2]), 1, 3)})
			count.erase(k2)
	for mp in _rec_models:
		entries.append({"kind": "model", "path": mp})


	var p275_seen: = {}
	for gid2 in groups:
		var te = p24a_data().get("groups", {}).get(p24a_key_of(group(str(gid2))))
		if not (te is Dictionary):
			continue
		for pair in [[te.get("force"), false], [te.get("tail"), true]]:
			if pair[0] == null or p275_seen.has(str(pair[0])):
				continue
			p275_seen[str(pair[0])] = true
			for lp in [false, true]:
				entries.append({"kind": "fx", "path": FxPlayer.res_path(str(pair[0])), "duration_ms": 1000.0, "wsl": pair[1], "lpo": false, "lk": false, "loop": lp, "copies": 2})
	var n: = FxPlayer.warmup(entries, ent)
	p_warm_store(p_key, entries)
	if p_scope != 1:
		p_warm_fx2(ent)
	print("[fx] warmup queued %d entries (%d groups, %d plays recorded, %d models) in %.1f ms" % [n, groups.size(), 
		rec.size(), _rec_models.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	return n



static func _p20w_pin(h: FxPlayer.Handle, ent: Node3D, tries: int) -> void :
	if h == null or not _ok(ent):
		return
	if h.inst == null:
		if h.pend != null and tries < 40 and ent.is_inside_tree():
			ent.get_tree().create_timer(0.1).timeout.connect( func(): _p20w_pin(h, ent, tries + 1))
		return
	var r: Node3D = h.inst.root
	if r == null or not is_instance_valid(r) or not r.is_inside_tree():
		return
	var local: = r.transform
	r.top_level = false
	var gt: = (r.get_parent() as Node3D).global_transform * local
	r.top_level = true
	r.global_transform = gt


const P20X_CIRCLE: = "water_harmony_"
const P20X_LIFE_MS: = 300000.0
static var _p20x_circles: = {}

static func p20x_circle(ent: Node3D, gid: String) -> void :
	if not gid.begins_with(P20X_CIRCLE) or not _ok(ent):
		return
	var g: = group(gid)
	if g.get("skillObject") == null:
		return
	var key: = ent.get_instance_id()
	var old = _p20x_circles.get(key)
	if old is FxPlayer.Handle:
		old.stop()
	var h: = FxPlayer.play(str(g.skillObject), ent, {"duration_ms": D6, "loop": true})
	_p20x_circles[key] = h
	_p20w_pin(h, ent, 0)
	ent.get_tree().create_timer(P20X_LIFE_MS / 1000.0).timeout.connect( func():
		if _p20x_circles.get(key) == h:
			_p20x_circles.erase(key)
			h.stop())


static var _p20y: = {}

static func p20y_buffs(main: Node, buffs) -> void :
	if not (buffs is Array) or main == null or not main.is_inside_tree():
		return
	for b in buffs:
		if not (b is Dictionary) or not str(b.get("groupId", "")).begins_with(P20X_CIRCLE) or not (b.get("anchor") is Dictionary):
			continue
		var an: Dictionary = b.anchor
		var until: = float(b.get("expiresAt", 0.0))
		if until <= 0.0:
			until = Net.server_now() + P20X_LIFE_MS
		p20y_draw(main, str(b.groupId), float(an.get("x", 0.0)), float(an.get("z", 0.0)), until)

static func _p20y_watch(main: Node, key: String) -> void :
	var e = _p20y.get(key)
	if e == null:
		return
	var left: = float(e.until) - float(Net.server_now())
	if left > 0.0 and _ok(e.holder):
		_tree_of(main).create_timer(minf(left / 1000.0 + 0.2, 30.0)).timeout.connect( func(): _p20y_watch(main, key))
		return
	_p20y.erase(key)
	if e.h is FxPlayer.Handle:
		e.h.stop()
	if e.holder != null and is_instance_valid(e.holder):
		e.holder.queue_free()

static func p20y_clear() -> void :
	for key in _p20y.keys():
		var e = _p20y[key]
		if e.h is FxPlayer.Handle:
			e.h.stop()
		if e.holder != null and is_instance_valid(e.holder):
			e.holder.queue_free()
	_p20y.clear()
	_p20x_circles.clear()


static func p20y_draw(main: Node, gid: String, x: float, z: float, until: float) -> void :
	if main == null or not main.is_inside_tree():
		return
	var key: = "%d|%d" % [roundi(x * 10.0), roundi(z * 10.0)]
	if _p20y.has(key) and _ok(_p20y[key].holder):
		_p20y[key].until = maxf(float(_p20y[key].until), until)
		return
	var g: = group(gid)
	if g.get("skillObject") == null:
		return
	var y: = 0.0
	if main.get("nav") != null:
		y = main.nav.sample_y(x, z, NAN)
	elif main.get("terrain") != null:
		y = main.terrain.height_at(x, z)
	var holder: = Node3D.new()
	holder.name = "therapy_circle"
	var world: Node = main.get("ents_root") if main.get("ents_root") != null else main
	world.add_child(holder)
	holder.global_position = Vector3(x, y, - z)
	var h: = FxPlayer.play(str(g.skillObject), holder, {"duration_ms": D6, "loop": true, "frame": FxPlayer.Frame.WORLD})
	_p20y[key] = {"h": h, "holder": holder, "until": until}
	for ck in _p20x_circles.keys():
		var ch = _p20x_circles[ck]
		if ch is FxPlayer.Handle and ch.root() != null and Vector2(ch.root().global_position.x, - ch.root().global_position.z).distance_to(Vector2(x, z)) < 3.0:
			ch.stop()
			_p20x_circles.erase(ck)
	_p20y_watch(main, key)




static var fx2_fall_paths: Array = ["/skill/china/cold_", "/skill/china/fire_"]

static func _fall_along(row: Dictionary) -> bool:
	var p: = str(row.get("path", ""))
	for k in fx2_fall_paths:
		if p.contains(str(k)):
			return true
	return false




static var fx2_wsl_paths: Array = ["/skill/china/cold_", "/skill/china/lightning_", "/skill/china/fire_"]

static func _fall_along_path(p: String, paths: Array) -> bool:
	for k in paths:
		if p.contains(str(k)):
			return true
	return false




static var p23g_others: = 0

static func p23g_skip(ent, phase: String) -> bool:
	if ent != null and is_instance_valid(ent) and bool(ent.get("p398_lite")):
		return true
	if not p_fx_ok(ent):
		return true
	if p23g_others == 0 or ent == null or not is_instance_valid(ent):
		return false
	if str(ent.get("kind")) != "player":
		return false
	var ml = Engine.get_main_loop()
	var m = (ml as SceneTree).root.get_node_or_null("Main") if ml is SceneTree else null
	if m != null and m.get("self_ent") == ent:
		return false
	return p23g_others == 2 or phase == "windup"








static var _p24a: = {}

static func p24a_data() -> Dictionary:
	if _p24a.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/projectile_tail_force.json")) if FileAccess.file_exists("res://data/projectile_tail_force.json") else null
		_p24a = j if j is Dictionary else {"groups": {}, "monsters": {}, "auto": {}}
	return _p24a


static func p24a_key_of(g: Dictionary) -> String:
	if g.get("p24a_key") != null:
		return str(g.p24a_key)
	var src: = str(g.get("source", ""))
	if src.begins_with("vsro:SKILL_"):
		var parts: = src.substr(11).split("_", true, 1)
		if parts.size() == 2:
			return parts[1].to_lower()
	return ""

static func p24a_on_arrow(mv: FxMover, key: String, st: Dictionary, loop: = false) -> void :
	if key == "" or (mv == null and not _rec):
		return
	var d: = p24a_data()
	var ent = null
	if key.begins_with("auto:"):
		ent = d.get("auto", {}).get(key.substr(5))
	elif key.begins_with("mon:"):
		ent = d.get("monsters", {}).get(key.substr(4))
	else:
		ent = d.get("groups", {}).get(key)
	if not (ent is Dictionary):
		return
	if ent.get("force") != null:
		_carry(mv, str(ent.force), {"duration_ms": 1000.0, "loop": loop, "frame": FxPlayer.Frame.WORLD, "p270": "arrow"}, st)
	if ent.get("tail") != null:
		_carry(mv, str(ent.tail), {"duration_ms": 1000.0, "loop": loop, "frame": FxPlayer.Frame.WORLD, "world_space_links": true, "p270": "arrow"}, st)






static func p24l_row_speed(g: Dictionary, row: Dictionary) -> float:
	if not str(g.get("source", "")).contains("SKILL_CH_BOW"):
		return 0.0
	var m = row.get("model")
	if m == null or not str(m).contains("arrow"):
		return 0.0
	return _mv_p2(row)






static func p30b_status_row(row: Dictionary) -> bool:
	for key in ["path", "path2"]:
		var p = row.get(key)
		if p != null and str(p).contains("/battle/status_bad_"):
			return true
	return false







static func p51_impact(path: String, tid: int, row: Dictionary, at_hit_height: bool, wn: Node3D, world_point: Vector3, 
		ms: float, st: Dictionary) -> void :
	var t: = _n(tid)
	if _ok(t) and t.get("dead") != true:
		var off: Vector3
		if row.get("targetOffset") is Array:
			off = _vec(row.targetOffset)
		else:
			off = Vector3(0, hit_height(t), 0) if at_hit_height else Vector3.ZERO
		st.get_or_add("handles", []).append(FxPlayer.play(path, t, {"offset": off, "duration_ms": ms, "loop": false, 
			"frame": FxPlayer.Frame.ENTITY}))
		return
	st.get_or_add("handles", []).append(FxPlayer.play(path, wn, {"offset": _gw(world_point), "duration_ms": ms, 
		"loop": false, "frame": FxPlayer.Frame.WORLD}))






static func p70_blink_rows(caster: Node3D, target: Node3D, g: Dictionary, st: Dictionary) -> void :
	if float(g.get("castMs", 0)) > 0.0 or not _ok(caster):
		return
	var waits: Array = []
	for row in g.get("effects", []):
		if str(row.phase) == "SHOT" or str(row.phase) == "S_RETURN":
			return
		if str(row.phase) == "WAIT" and row.get("path") != null:
			waits.append(row)
	for row in waits:
		var ms: = float(row.get("effectMs", 850))
		spawn_row(caster, target, row, {"loop": true, "duration_ms": m6(row), "stop_after_ms": ms, "face_dir": face_dir(caster, target)}, st)



static func p70_trial_copies(caster: Node3D, row: Dictionary, st: Dictionary) -> void :
	var ao = row.get("actOption")
	if not (ao is Array) or ao.size() < 5 or not bool(ao[0]) or float(ao[3]) <= 0.0:
		return
	var n: = int(ao[3])
	var span: = float(ao[4])
	var cid: = _id(caster)
	for k in n:
		_timer(caster, span * k / n, func() -> void :
			var c: = _n(cid)
			if c != null:
				_stop_row(c, row, st))







static func p89_vec_world(n: Node3D, local_u: Vector3) -> Vector3:
	var b: = n.global_transform.basis
	var s: = b.y.length()
	return (b * local_u) / (s if s > 1e-06 else 1.0)

static func p89_world_vec(n: Node3D, a) -> Vector3:
	return p89_vec_world(n, _vec(a)) if a is Array else Vector3.ZERO





static var _p89_hw: Dictionary = {}

static func p89_hide_groups() -> Dictionary:
	if _p89_hw.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx_hide_weapon.json")) if FileAccess.file_exists("res://data/fx_hide_weapon.json") else null
		_p89_hw["_"] = true
		if j is Dictionary and j.get("groups") is Array:
			for gid in j.groups:
				_p89_hw[str(gid)] = true
	return _p89_hw

static func p89_hide_weapon(caster: Node3D, gid: String, ms: float) -> bool:
	if _rec or not _ok(caster) or not p89_hide_groups().has(gid):
		return false
	var chr = caster.get("chr")
	if chr == null or not (chr.get("_parts") is Dictionary):
		return false
	var until: = float(Time.get_ticks_msec()) + maxf(600.0, ms)
	var prev: = float(chr.get_meta("p89_hw_until", 0.0))
	chr.set_meta("p89_hw_until", maxf(prev, until))
	for n in (chr._parts as Dictionary).get("weapon", []):
		if is_instance_valid(n) and n is Node3D:
			(n as Node3D).visible = false
	p89_arm_show(caster, _id(chr), maxf(600.0, ms) + 20.0)
	return true


static func p89_arm_show(node: Node, cid: int, ms: float) -> void :
	_timer(node, ms, func() -> void :
		var c: = instance_from_id(cid) if cid != 0 else null
		if c == null or not is_instance_valid(c):
			return
		var left: = float(c.get_meta("p89_hw_until", 0.0)) - float(Time.get_ticks_msec())
		if left > 0.0:
			if is_instance_valid(node) and (node as Node).is_inside_tree():
				p89_arm_show(node, cid, left + 20.0)
			return
		var show: = not bool(c.get("riding"))
		for n in (c.get("_parts") as Dictionary).get("weapon", []):
			if is_instance_valid(n) and n is Node3D:
				(n as Node3D).visible = show)






static func p93_head_top(ent: Node3D) -> float:
	var inv: = ent.global_transform.affine_inverse()
	var top: = - INF
	var q: Array = ent.get_children()
	while not q.is_empty():
		var n = q.pop_back()
		if not (n is Node3D) or not (n as Node3D).visible:
			continue
		var nm: = str((n as Node).name)
		if nm.contains("fx") or nm.begins_with("p89_link"):
			continue
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var bb: AABB = (inv * (n as MeshInstance3D).global_transform) * (n as MeshInstance3D).get_aabb()
			top = maxf(top, bb.end.y)
		q.append_array((n as Node).get_children())
	return top if is_finite(top) and top > 0.3 else anchor_height(ent)





static var _p93_rolls: = {}
static var _p93_next: = 0

static func p93_speed(row: Dictionary, take: bool, dflt: = 400.0) -> float:
	var mv: = _mv(row)
	var v0: = int(mv.get("p2", 0)) if mv.get("p2") != null else 0
	var v1: = int(mv.get("p3", 0)) if mv.get("p3") != null else 0
	if v0 <= 0:
		v0 = v1 if v1 > 0 else int(dflt)
	if v1 <= v0:
		return float(v0)
	if not row.has("_p93k"):
		_p93_next += 1
		row["_p93k"] = _p93_next
	var k: = int(row["_p93k"])
	var e = _p93_rolls.get(k)
	if e == null or bool(e.used):
		e = {"v": float(randi_range(v0, v1)), "used": false}
		_p93_rolls[k] = e
	if take:
		e.used = true
	return float(e.v)


static func p93_arc_a(row: Dictionary) -> float:
	var t: = _mv_type(row)
	if t != "MOV_UP" and t != "MOV_UPR":
		return 0.0
	var p = row.get("param")
	return float(p[0]) / 1000.0 if p is Array and p.size() > 0 and p[0] != null else 0.0


static func p93_roll(row: Dictionary) -> float:
	if _mv_type(row) != "MOV_UPR":
		return 0.0
	var p = row.get("param")
	if not (p is Array) or p.size() < 3:
		return 0.0
	var b: = float(p[1])
	var c: = float(p[2])
	return deg_to_rad(randf_range(minf(b, c), maxf(b, c))) if absf(c - b) > 1e-06 else deg_to_rad(b)



static func p93_target_point(target: Node3D, row: Dictionary) -> Vector3:
	if not (row.get("targetOffset") is Array):
		return target.global_position + Vector3(0, hit_height(target), 0)
	var tat: = attach(target, row.get("targetBone"))
	return _attach_pos(tat) + p89_world_vec(tat[0], row.get("targetOffset"))








static var _p93_prio: = {}

static func p93_prio(gid: String) -> int:
	if _p93_prio.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx_hit_priority.json")) if FileAccess.file_exists("res://data/fx_hit_priority.json") else null
		_p93_prio = j.groups if j is Dictionary and j.get("groups") is Dictionary else {"_": 0}
	return int(_p93_prio.get(gid, 0))

static func p93_active_groups(ent: Node3D) -> Array:
	var bfi = load("res://scripts/fx/buff_fx.gd").instance if _ok(ent) else null
	if bfi == null or ent.get("id") == null:
		return []
	var have = bfi.buffs.get(int(ent.id))
	return (have as Dictionary).keys() if have is Dictionary else []

static func p93_hit(dst: Node3D, src: Node3D, own_gid: String, own_path, own_ms: float, g: Dictionary) -> void :
	if not _ok(dst):
		return
	var path = null
	var ms: = own_ms
	var best: = -1
	for gid in p93_active_groups(dst):
		var gg: = group(str(gid))
		if gg.get("defenseEfp") != null and p93_prio(str(gid)) > best:
			best = p93_prio(str(gid))
			path = gg.defenseEfp
			ms = float(gg.get("defenseEfpMs", 700))
	if path == null:
		path = own_path
		best = p93_prio(own_gid) if own_path != null else -1
		for gid in p93_active_groups(src):
			var gg: = group(str(gid))
			if gg.get("hitEffect") != null and p93_prio(str(gid)) > best:
				best = p93_prio(str(gid))
				path = gg.hitEffect
				ms = float(gg.get("hitEffectMs", own_ms))
	if path == null:
		return
	var yaw: = _yaw(dst)
	var fd: = Vector3(sin(yaw), 0.0, - cos(yaw))
	var at = p93_arrival(dst, g)
	if at != null:
		FxPlayer.play(str(path), world3d(dst), {"offset": FxPlayer.p89_world_offset(at), "duration_ms": ms, "loop": false, 
			"frame": FxPlayer.Frame.WORLD, "face_dir": fd})
		return
	FxPlayer.play(str(path), dst, {"offset": Vector3.ZERO, "duration_ms": ms, "loop": false, "frame": FxPlayer.Frame.ENTITY})


static func p93_arrival(dst: Node3D, g: Dictionary):
	if g.is_empty():
		return null
	var proj: = false
	for row in g.get("effects", []):
		if _moving(row) and str(row.get("actType", "")).begins_with("AT_MOV"):
			proj = true
			break
	if not proj:
		return null
	var a = FxMover.p93_arrivals.get(_id(dst))
	if a is Array and Time.get_ticks_msec() - int(a[1]) < 1500:
		return a[0]
	return null







static func p93_reg_add(st: Dictionary, row: Dictionary, hs: Array) -> void :
	var id: = int(row.get("id", 0))
	if id <= 0 or hs.is_empty():
		return
	var reg: Dictionary = st.get_or_add("p93reg", {})
	(reg.get_or_add(id, []) as Array).append_array(hs)

static func p93_killed_ids(g: Dictionary) -> Dictionary:
	var out: = {}
	for row in g.get("effects", []):
		if (str(row.phase) == "SHOT" or str(row.phase) == "S_RETURN") and int(row.get("kill", 0)) > 0:
			out[int(row.kill)] = true
	return out

static func p93_fade_a(g: Dictionary, id: int) -> float:
	for row in g.get("effects", []):
		if int(row.get("id", 0)) == id:
			var f = row.get("fade")
			return float(f[0]) if f is Array and f.size() > 0 else 0.0
	return 0.0

static func p93_kill(st: Dictionary, id: int, g: Dictionary) -> void :
	var reg: Dictionary = st.get("p93reg", {})
	var hs = reg.get(id)
	if not (hs is Array):
		return
	var ms: = p93_fade_a(g, id)
	for h in hs:
		if h != null and h.has_method("p93_kill_fade"):
			h.p93_kill_fade(ms)
		elif h != null and h.has_method("stop"):
			h.stop()
	reg.erase(id)

static func p93_safety_stop(caster: Node3D, hs: Array, g: Dictionary) -> void :
	var keep: = hs.duplicate()
	_timer(caster, maxf(3000.0, float(g.get("actionMs", 0)) + 1500.0), func() -> void :
		for h in keep:
			if h != null and h.has_method("stop"):
				h.stop())







static var _p103_sg: = {}

static func p103_on_target(gid: String, caster: Node3D, target: Node3D) -> bool:
	if not _ok(target) or target == caster:
		return false
	if _p103_sg.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_groups.json")) if FileAccess.file_exists("res://data/skill_groups.json") else null
		_p103_sg = j if j is Dictionary else {"_": {}}
	var row = _p103_sg.get(gid, _p103_sg.get(group_of_skill(gid)))
	return row is Dictionary and str(row.get("target", "")) in ["enemy", "ally", "corpse"]


static func p103_row(r: Dictionary) -> bool:
	var act: = str(r.get("actType", ""))
	return not (act.begins_with("AT_TARGET") or act == "AT_DMG_POS" or str(r.get("path", "")).contains("/cleric_resurrection_"))






static var _p127: = {}
static var _p127_mm: = {}

static func p127_row(dst: Node3D):
	if _p127.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/damage_pos.json")) if FileAccess.file_exists("res://data/damage_pos.json") else null
		_p127 = j.get("rows", {}) if j is Dictionary else {"_none": [0, 0]}
	if dst == null or not is_instance_valid(dst):
		return null
	if str(dst.get("kind")) == "player":
		return [13.0, -2.0]
	var mk: = str(dst.get("model_key")).to_lower()
	for k in [mk, mk.trim_suffix("_champ"), mk.get_slice("_clon", 0)]:
		if _p127.has(k):
			return _p127[k]
	if _p127_mm.is_empty():
		var m = JSON.parse_string(FileAccess.get_file_as_string("res://data/modelmap.json"))
		_p127_mm = m.get("models", m) if m is Dictionary else {"_none": true}
	var e = _p127_mm.get(str(dst.get("model_key")))
	if e is Dictionary:
		var fk: = "mob_" + str(e.get("file", "")).to_lower()
		if _p127.has(fk):
			return _p127[fk]
	return null

static func p127_has(dst: Node3D) -> bool:
	return p127_row(dst) != null


static func p127_off(dst: Node3D, fd: Vector3, frame: int) -> Vector3:
	var r: Array = p127_row(dst)
	var tow: = Vector3( - fd.x, 0.0, - fd.z)
	tow = tow.normalized() if tow.length_squared() > 1e-06 else Vector3.ZERO
	var w: = tow * (-0.15 * float(r[1])) + Vector3(0.0, 0.15 * float(r[0]), 0.0)
	var pg: = dst.global_transform
	var a: = pg.basis.y.length()
	if a < 1e-06:
		a = 1.0
	var C: = FxPlayer._frame_basis(dst, frame)
	var v: = (pg.basis * C).inverse() * w
	return Vector3(v.x, v.y, - v.z) * a





static func p221b_fd(row: Dictionary, fd):
	if str(row.get("actType", "")) == "AT_ONE_FOLLOW":
		return null
	return fd







static var p229_done: = false

static func p229_init() -> void :
	if p229_done:
		return
	p229_done = true
	if not p229_on:
		return
	var sg = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_groups.json")) if FileAccess.file_exists("res://data/skill_groups.json") else null
	if not (sg is Dictionary):
		return
	var gs: Dictionary = data().groups
	for gid in gs:
		var info = sg.get(gid)
		if not (info is Dictionary) or not (str(info.get("kind", "")) in ["buff", "heal"]):
			continue
		for row in gs[gid].get("effects", []):
			if (str(row.phase) == "ACT_S" or str(row.phase) == "ACT_OS") and str(row.get("actType", "")) == "AT_LOOP":
				row["p229_aura"] = true




static func p232_note(caster: Node3D, row: Dictionary) -> void :
	var sc: = str(row.get("script", ""))
	if sc.begins_with("SCT_EFFECT_SCALE") and _ok(caster):
		var v: = float(sc.get_slice(",", 1))
		if v > 0.0:
			caster.set_meta(&"p232_es", v)

static func p232_scale(caster: Node3D) -> float:
	if caster == null or not is_instance_valid(caster):
		return 1.0
	return float(caster.get_meta(&"p232_es", 1.0))



static var p229_on: = true







static var p238_on: = true

static func p238_windup(caster: Node3D, target: Node3D, g: Dictionary, st: Dictionary) -> void :
	if not p238_on or not g.has("shotEvents") or not _ok(caster):
		return
	var cast: = float(g.get("castMs", 0))
	var ready: = float(g.get("readyMs", 0))
	if cast <= 0.0:
		return
	var base: = 0.0
	if ready > 0.0:
		if cast > ready + 120.0:
			return
		base = ready
	var done: = {}
	var fd: = face_dir(caster, target)
	var cid: = _id(caster)
	var tid: = _id(target)
	var i: = -1
	for row in g.effects:
		i += 1
		if str(row.phase) != "SHOT":
			continue
		var act: = str(row.actType)
		if not (act == "AT_ONE_FOLLOW" or act == "AT_LOOP") or _moving(row) or row.get("dmgEvent", false):
			continue
		if int(row.get("kill", 0)) > 0 or str(row.get("script", "")) != "" or int(row.get("createCnt", 1)) > 1:
			continue
		var t: = base + ev_ms(row, caster)
		if t >= cast - 50.0:
			continue
		done[i] = true
		var r: Dictionary = row
		var o: = {"loop": false, "duration_ms": p6(g, r), "face_dir": fd}
		if act == "AT_LOOP":
			o = {"loop": true, "duration_ms": m6(r), "stop_after_ms": maxf(600.0, float(g.get("actionMs", 0)) + cast - t), "face_dir": fd}
		_timer(caster, t, func() -> void :
			if st.get("done", false) and not st.get("p238_fired", false):
				return
			spawn_row(_n(cid), _n(tid), r, o, st))
	if not done.is_empty():
		st["p238"] = done


const P240_ROW_GROUPS: = ["warrior_twohanda_cry_b"]








static var p246_on: = true

static func p246_sct_arrow(row: Dictionary) -> bool:
	return str(row.get("script", "")) == "SCT_ARROW"

static func p246_on_flying(mv: FxMover, g: Dictionary, row: Dictionary, st: Dictionary) -> void :
	if p160_on("bow_force_hand", p24a_key_of(g)):
		p161_force_hand(mv, p24a_key_of(g), st)
		return
	if not p246_on:
		p24a_on_arrow(mv, p24a_key_of(g), st)
	elif p246_sct_arrow(row):
		p24a_on_arrow(mv, p24a_key_of(g), st, true)

static func p246_on_hand(mv: FxMover, row: Dictionary, state: Dictionary) -> void :
	if p246_on and (mv != null or _rec) and p246_sct_arrow(row) and state.get("p246_key") != null and not p160_on("bow_force_hand", str(state.get("p246_key"))):
		p24a_on_arrow(mv, str(state.p246_key), state, true)




static var p253_on: = true

static func p253_dmg_rot(row: Dictionary):
	var sc: = str(row.get("script", ""))
	var parts: = sc.split(",")
	if parts.size() < 2 or not parts[1].is_valid_float():
		return null
	var d: = float(parts[1])
	if d >= 360.0:
		var x: = d - 360.0
		return Vector3(deg_to_rad(x), 0, 0) if x != 0.0 else null
	return Vector3(0, 0, deg_to_rad(d)) if d != 0.0 else null




static var p255_on: = true

static func p255_rot(row: Dictionary):
	var r: = int(float(row.get("rotate", 0)))
	if r <= 0:
		return null
	if r <= 360:
		return Vector3(0, - deg_to_rad(r), 0)
	if r <= 720:
		return Vector3(deg_to_rad(r - 360), 0, 0)
	return Vector3(0, 0, deg_to_rad(r - 720))





static var p257_on: = true

static func p257_dmg_pos(caster: Node3D, row: Dictionary, ms: float) -> void :
	if p253_on and not str(row.get("script", "")).begins_with("SCT_RUT"):
		return
	var yaw: = _yaw(caster)
	for key in ["path", "path2"]:
		if row.get(key) == null:
			continue
		var opts: = {"offset": _gw(caster.global_position), "duration_ms": ms, "loop": false, "frame": FxPlayer.Frame.WORLD, 
			"face_dir": Vector3(sin(yaw), 0.0, - cos(yaw))}
		var pr = _post_rot(row)
		if pr != null:
			opts.post_rot = pr
		FxPlayer.play(str(row[key]), world3d(caster), opts)



static var p262_on: = true


static var p263_on: = true


static var p279_on: = true








static func p292_fall_off(v: Vector3) -> Vector3:
	return v




const P420_FX2SKILL: = preload("res://scripts/fx2/fx2_skill.gd")







const P_WARM_FILE: = "user://fx_warm_cache.json"
const P_WARM_KEEP: = 8
static var p_warm_mem: = {}
static var p_warm_disk_loaded: = false

static func p_warm_key(groups: Array, weapon_types: Array, monster_skills: Array, scope: int) -> String:
	var g: = groups.map( func(x): return str(x))
	g.sort()
	var ms: = monster_skills.map( func(x): return str(x))
	ms.sort()
	var ver: = str(Engine.get_meta(&"jobsro_version", "dev"))
	return "%s|%d|%s|%s|%s" % [ver, scope, ",".join(g), ",".join(weapon_types.map( func(x): return str(x))), ",".join(ms) if not ms.is_empty() else "ALL"]

static func p_warm_cached(key: String):
	if not p_warm_disk_loaded:
		p_warm_disk_loaded = true
		if FileAccess.file_exists(P_WARM_FILE):
			var j = JSON.parse_string(FileAccess.get_file_as_string(P_WARM_FILE))
			if j is Dictionary:
				p_warm_mem = j
	var e = p_warm_mem.get(key)
	return e if e is Array and not (e as Array).is_empty() else null

static func p_warm_store(key: String, entries: Array) -> void :
	p_warm_mem[key] = entries
	while p_warm_mem.size() > P_WARM_KEEP:
		p_warm_mem.erase(p_warm_mem.keys()[0])
	var f: = FileAccess.open(P_WARM_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(p_warm_mem))
		f.close()



static func p_warm_fx2(ent: Node3D) -> void :
	var p420_paths: Array = []
	P420_FX2SKILL.enabled("")
	for gid3 in P420_FX2SKILL._on.keys():
		p420_paths.append_array(P420_FX2SKILL.efps_of(str(gid3)))
	for wp in ["a", "b", "bow_a", "staff_a", "harp_a", "shield_a"]:
		p420_paths.append("system/system_enchant%s_01.efp" % ("_" + wp if wp.length() == 1 else wp))
	if not p420_paths.is_empty():
		load("res://scripts/fx2/fx2_effect.gd").warm(p420_paths, ent)







static var p_fx_mode: = 1

static func p_fx_main():
	var ml = Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null("Main") if ml is SceneTree else null


static func p_fx_focus(ent) -> bool:
	if ent == null or not is_instance_valid(ent):
		return false
	var m = p_fx_main()
	if m == null:
		return false
	return m.get("self_ent") == ent or (ent.get("id") != null and int(ent.id) == int(m.get("target_id")))

static func p_fx_ok(ent) -> bool:
	if p_fx_mode >= 2:
		return true
	if p_fx_mode <= 0:
		return false
	if ent == null or not is_instance_valid(ent):
		return true
	if p_fx_focus(ent):
		return true
	return ent.get("id") != null and float(FxPlayer.p99_attackers.get(int(ent.id), 0.0)) > Time.get_ticks_msec()



static func _tree_of(n) -> SceneTree:
	if n != null and is_instance_valid(n) and (n as Node).is_inside_tree():
		return (n as Node).get_tree()
	return Engine.get_main_loop() as SceneTree



static var _p160: Dictionary = {}

static func p160_on(kind: String, gid: String) -> bool:
	if _p160.is_empty():
		_p160 = {"_": {}}
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/p160_fx.json")) if FileAccess.file_exists("res://data/p160_fx.json") else null
		if j is Dictionary:
			for k in j:
				if j[k] is Array:
					var on: = {}
					for x in j[k]:
						on[str(x)] = true
					_p160[str(k)] = on
		for g0 in (_p160.get("star_root", {}) as Dictionary):
			for row in group(str(g0)).get("effects", []):
				if str(row.get("bone", "")) == "*" or str(row.get("targetBone", "")) == "*":
					row["p160_root"] = true
	return (_p160.get(kind, {}) as Dictionary).has(gid)

static func p160_trail_op(gid: String, op: String) -> String:
	return "SA_ONE" if op == "ONE" and p160_on("trail_alpha", gid) else op

static func p160_root(row: Dictionary) -> bool:
	p160_on("_", "")
	return bool(row.get("p160_root", false))


static func p161_fade_a(row: Dictionary) -> float:
	var f = row.get("fade")
	return float(f[0]) if f is Array and f.size() > 0 else 0.0


static func p161_fade(h, ms: float, tries: int) -> void :
	if h == null or not (h is FxPlayer.Handle):
		return
	if (h as FxPlayer.Handle).pend != null and not (h as FxPlayer.Handle).pend.cancelled and tries > 0:
		_timer(null, 50.0, func() -> void : p161_fade(h, ms, tries - 1))
		return
	(h as FxPlayer.Handle).p93_kill_fade(ms)




static func p161_force_hand(mv: FxMover, key: String, st: Dictionary) -> void :
	var ent = p24a_data().get("groups", {}).get(key)
	if not (ent is Dictionary):
		return
	if ent.get("tail") != null:
		_carry(mv, str(ent.tail), {"duration_ms": 1000.0, "loop": true, "frame": FxPlayer.Frame.WORLD, "world_space_links": true, "p270": "arrow"}, st)
	if ent.get("force") == null:
		return
	if mv == null:
		if _rec:
			FxPlayer.play(str(ent.force), null, {"duration_ms": 1000.0, "loop": false, "frame": FxPlayer.Frame.WORLD, "p270": "arrow"})
		return
	var par: = mv.get_parent() as Node3D
	if par == null:
		return
	var anchor: = Node3D.new()
	par.add_child(anchor)
	anchor.global_transform = mv.global_transform
	var h: = FxPlayer.play(str(ent.force), anchor, {"duration_ms": 1000.0, "loop": false, "frame": FxPlayer.Frame.WORLD, "p270": "arrow"})
	st.handles.append(h)
	_tree_of(par).create_timer(3.0, false).timeout.connect( func() -> void :
		if is_instance_valid(anchor):
			anchor.queue_free())




static func p_efta_apply(ent: Node3D, gid: String) -> void :
	var g: = group(gid)
	if g.is_empty() or not _ok(ent):
		return
	var st: = {"handles": []}
	for row in g.effects:
		if str(row.get("phase", "")) == "ACT_S":
			spawn_row(ent, null, row, {"loop": false, "duration_ms": p6(g, row)}, st)
