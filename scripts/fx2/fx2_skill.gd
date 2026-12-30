extends RefCounted















const FX2: = preload("res://scripts/fx2/fx2_effect.gd")
const U: = 0.15

static var _on: = {}
static var _loaded: = false
static var _blood: = {}
static var _seed: = {}

static func enabled(gid: String) -> bool:
	if not _loaded:
		_loaded = true
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx2_skills.json")) if FileAccess.file_exists("res://data/fx2_skills.json") else null
		if j is Dictionary and j.get("groups") is Array:
			for g in j.groups:
				_on[str(g)] = true
		var b = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx2_blood.json")) if FileAccess.file_exists("res://data/fx2_blood.json") else null
		_blood = b if b is Dictionary else {}
	return _on.has(gid) and not dev_off and not FxPlayer.fx2_route

static func _ok(n) -> bool:
	return n != null and is_instance_valid(n) and (n as Node).is_inside_tree()

static func efp_of(p) -> String:
	if p == null or str(p) == "":
		return ""
	return str(p).trim_prefix("res://assets/fx/effects/").get_basename() + ".efp"

static func _v(a) -> Vector3:
	if a is Array and a.size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO

static func _s(v) -> String:
	return "" if v == null else str(v)


static func _facing(e: Node3D, other: Node3D) -> Vector3:
	if _ok(e) and _ok(other):
		var d: = other.global_position - e.global_position
		d.y = 0.0
		if d.length_squared() > 1e-06:
			return d.normalized()
	var r = e.get("rot_draw") if _ok(e) else null
	if r == null or is_nan(float(r)):
		r = e.get("rot_y") if _ok(e) else null
	var y: = float(r) if r != null else 0.0
	return Vector3(sin(y), 0.0, - cos(y))


static func _basis(f: Vector3) -> Basis:
	return Basis.looking_at( - f, Vector3.UP)

static func _bone(n: Node3D, bone: String):
	if not _ok(n) or bone == "" or bone == "*":
		return null
	for sk in n.find_children("*", "Skeleton3D", true, false):
		var i: int = (sk as Skeleton3D).find_bone(bone)
		if i >= 0:
			return (sk as Skeleton3D).global_transform * (sk as Skeleton3D).get_bone_global_pose(i).origin
	return null

static func anchor(actor: Node3D, other: Node3D, bone: String, off: Vector3, caster_basis: Basis) -> Transform3D:
	var ab: = _basis(_facing(actor, other))
	var d: = ab * (off * U)
	var bp = _bone(actor, bone)
	if bp != null:
		return Transform3D(caster_basis, bp + d)
	return Transform3D(ab, (actor.global_position if _ok(actor) else Vector3.ZERO) + d)


static func dmg_pos(dst: Node3D) -> Vector3:
	var r = load("res://scripts/fx/skill_fx.gd").p127_row(dst)
	if r is Array and r.size() >= 2:
		return Vector3(0.0, float(r[0]), - float(r[1]))

	var h = dst.get("height") if _ok(dst) else null
	return Vector3(0.0, 0.6 * (float(h) / U) if h != null and float(h) > 0.0 else 10.0, 0.0)

static func blood_efp(gid: String, dst: Node3D) -> String:
	var g: Dictionary = load("res://scripts/fx/skill_fx.gd").group(gid)
	var key: = str(g.get("source", "")).trim_prefix("vsro:")
	if key in (_blood.get("no_blood", []) as Array) or not _ok(dst):
		return ""
	var types: Dictionary = _blood.get("types", {})
	var mk: = str(dst.get("model_key")).to_lower()
	var bt = types.get(mk) if mk != "" and mk != "<null>" else null
	if bt == null and str(dst.get("kind")) == "player":
		bt = "hit_2_redblood"
	if bt == null:
		var mm = JSON.parse_string(FileAccess.get_file_as_string("res://data/modelmap.json"))
		var e = (mm.get("models", mm) if mm is Dictionary else {}).get(str(dst.get("model_key")))
		if e is Dictionary:
			bt = types.get("mob_" + str(e.get("file", "")).to_lower())
	return "hiteffect/%s.efp" % str(bt) if bt != null else ""

static func _spawn(caster: Node3D, gid: String, path: String, xf: Transform3D):
	var k: = caster.get_instance_id() if _ok(caster) else 0
	var sd: = int(_seed.get(k, 2))
	_seed[k] = sd + 1
	var root: = (caster if _ok(caster) else null)
	var parent: Node = root.get_tree().current_scene if root != null else null
	if parent == null:
		stat["no_parent"] = int(stat.get("no_parent", 0)) + 1
		return null
	var n = FX2.play(parent, path, xf, 1.0, sd, gid)
	if n != null:
		n.owner_ent = caster
		if FxPlayer.p_fx_on: FxPlayer._p_fx_note(path, n, parent)
	stat["spawn" if n != null else "spawn_null"] = int(stat.get("spawn" if n != null else "spawn_null", 0)) + 1
	return n



static func windup(caster: Node3D, gid: String, target: Node3D, sf_st = null) -> Dictionary:
	var st: = {"gid": gid, "caster": caster, "target": target, "live": [], "t0": Time.get_ticks_msec(), "fired": false, 
		"sf": sf_st, "scheduled": true}
	stat["windup"] = int(stat.get("windup", 0)) + 1
	if not _ok(caster):
		stat["windup_no_caster"] = int(stat.get("windup_no_caster", 0)) + 1
		return st
	_seed[caster.get_instance_id()] = 2
	var g: Dictionary = load("res://scripts/fx/skill_fx.gd").group(gid)
	var ready: = float(g.get("readyMs", 0))
	var waits: = ready > 0.0 and float(g.get("castMs", 0)) > ready + 120.0
	for row in g.get("effects", []):
		var ph: = str(row.get("phase", ""))
		var act: = str(row.get("actType", ""))
		if ph == "READY" or ph == "WAIT":
			_at(st, float(row.get("atMs", 0)) if ph == "READY" else ready, row, act == "AT_LOOP", HOLD_TO_FIRE if (waits and ph == "WAIT") else ready)
		elif ph == "SHOT":
			if act == "AT_DMG_POS":
				continue
			var se: = int(row.get("startEvent", 0))
			var shot_end: = ready + float((g.get("shotMs", {}) as Dictionary).get("m", 0))
			var mvd = row.get("movement")
			_at(st, ready + (float((row.get("evMs", {}) as Dictionary).get("m", 0)) if se > 0 else 0.0)
				+ (float(mvd.get("p1", 0)) if mvd is Dictionary else 0.0), row, act == "AT_LOOP", shot_end)
		elif (ph == "ACT_S" or ph == "ACT_OS") and not g.has("shotEvents") and not _aura_row(row):
			_at(st, float(g.get("castMs", 0)), row, false, -1.0)
	_drive(st)
	return st


static func _at(st: Dictionary, ms: float, row: Dictionary, loop: bool, hold_ms: float) -> void :
	var caster: Node3D = st.caster
	var go: = func():
		var sfs = st.get("sf")
		if not _ok(caster) or (sfs is Dictionary and bool(sfs.get("done", false)) and not bool(st.fired)):
			return
		var is_shot: = str(row.get("phase", "")) == "SHOT"
		if is_shot and (_spawned(st).has(row) or ( not bool(st.fired) and _uses_wait(caster, str(st.gid)))):
			return
		if is_shot:
			_spawned(st)[row] = true
		var n0: = (st.live as Array).size()
		_row(st, row, loop and hold_ms > ms)
		if loop and hold_ms >= 0.0 and (st.live as Array).size() > n0:
			var l: Dictionary = st.live[-1]
			l["hold_until"] = int(st.t0) + int(hold_ms)
			if hold_ms >= HOLD_TO_FIRE:
				l["to_fire"] = true
			if hold_ms <= ms and l.n != null and is_instance_valid(l.n):
				l.n.hold_until_ms = 0.0
		_drive(st)
	var wait_ms: = ms - float(Time.get_ticks_msec() - int(st.t0))
	if wait_ms <= 1.0:
		go.call()
	else:
		caster.get_tree().create_timer(wait_ms / 1000.0).timeout.connect(go)


static func fire(caster: Node3D, gid: String, target: Node3D, st, shot: Array) -> Dictionary:
	var no_windup: = not (st is Dictionary)
	if no_windup:
		st = {"gid": gid, "caster": caster, "target": target, "live": [], "t0": Time.get_ticks_msec(), "fired": false}
		if _ok(caster):
			_seed[caster.get_instance_id()] = 2
	st.fired = true
	var kill_at: = {}
	var SF0 = load("res://scripts/fx/skill_fx.gd")
	for kr in SF0.group(gid).get("effects", []):
		if str(kr.get("phase", "")) == "SHOT" and kr.get("kill") != null:
			kill_at[int(kr.kill)] = SF0._start_ms(kr, caster, shot)
	for l0 in st.live:
		if l0.get("to_fire", false):
			l0["hold_until"] = Time.get_ticks_msec() + int(kill_at.get(int(l0.get("id", -1)), 0.0))
	if no_windup and _ok(caster):
		for row0 in load("res://scripts/fx/skill_fx.gd").group(gid).get("effects", []):
			if str(row0.get("phase", "")) == "READY":
				var n0: = (st.live as Array).size()
				_row(st, row0, false)
				if str(row0.get("actType", "")) == "AT_LOOP" and (st.live as Array).size() > n0:
					var l0: Dictionary = st.live[-1]
					l0["hold_until"] = Time.get_ticks_msec()
					if l0.n != null and is_instance_valid(l0.n):
						l0.n.hold_until_ms = 0.0
	var SF = load("res://scripts/fx/skill_fx.gd")
	var g: Dictionary = SF.group(gid)
	for row in g.get("effects", []):
		var ph: = str(row.get("phase", ""))
		if ph != "SHOT" and ph != "S_RETURN" and not ((ph == "ACT_S" or ph == "ACT_OS") and g.has("shotEvents")):
			continue
		if _aura_row(row):
			continue
		if str(row.get("actType", "")) == "AT_DMG_POS":
			continue
		if ph == "SHOT":
			if _spawned(st).has(row):
				continue
			_spawned(st)[row] = true
		var at: float = SF._start_ms(row, caster, shot)
		var r: Dictionary = row
		var loop_end: = _loop_end(g, caster, shot)
		if at <= 1.0:
			var n0: = (st.live as Array).size()
			_row(st, r, str(row.get("actType", "")) == "AT_LOOP")
			_hold_until(st, r, loop_end, n0)
		else:
			caster.get_tree().create_timer(at / 1000.0).timeout.connect( func():
				if _ok(caster):
					var n1: = (st.live as Array).size()
					_row(st, r, str(r.get("actType", "")) == "AT_LOOP")
					_hold_until(st, r, loop_end, n1)
					_drive(st))
	_drive(st)
	return st


static func hit(dst: Node3D, gid: String, crit: bool, hit_index: int, src: Node3D) -> void :
	if not _ok(dst):
		return
	var SF = load("res://scripts/fx/skill_fx.gd")
	var g: Dictionary = SF.group(gid)
	var cb: = _basis(_facing(src, dst)) if _ok(src) else Basis.IDENTITY
	var dmg: = dmg_pos(dst)
	var rows: Array = []
	for row in g.get("effects", []):
		if str(row.get("phase", "")) == "SHOT" and str(row.get("actType", "")) == "AT_DMG_POS" and SF._gate(row.get("gate"), crit):
			rows.append(row)
	var spawner: Node3D = src if _ok(src) else dst
	if not rows.is_empty():
		var row: Dictionary = rows[mini(hit_index, rows.size() - 1)]
		for key in ["path", "path2"]:
			var p: = efp_of(row.get(key))
			if p != "":
				_spawn(spawner, gid, p, anchor(dst, src, "", dmg + _v(row.get("targetOffset")), cb))
	var he = g.get("hitEffectCritical") if crit and g.get("hitEffectCritical") != null else g.get("hitEffect")
	var hp: = efp_of(he)
	if hp != "":
		_spawn(spawner, gid, hp, anchor(dst, src, "", dmg, cb))
	var bp: = blood_efp(gid, dst)
	if bp != "":
		_spawn(spawner, gid, bp, anchor(dst, src, "", dmg, cb))

static func _row(st: Dictionary, row: Dictionary, held: bool) -> void :
	var caster: Node3D = st.caster
	var target: Node3D = st.target
	if not _ok(caster):
		return
	var path: = efp_of(row.get("path"))
	if path == "":
		return
	var gid: String = st.gid
	var act: = str(row.get("actType", ""))
	var cb: = _basis(_facing(caster, target))
	if str(row.get("script", "")).begins_with("SCT_MAT"):
		var ph0: = str(row.get("phase", ""))
		tint(target if (_ok(target) and ph0.begins_with("ACT_") and not ph0.begins_with("ACT_O")) else caster, str(row.script))
	var mv = row.get("movement")
	var speed: = 0.0
	if mv is Dictionary:
		speed = (float(mv.get("p2", 0)) + float(mv.get("p3", 0))) * 0.5
	if speed > 1.0 and _ok(target):
		var a0: = anchor(caster, target, _s(row.get("bone")), _v(row.get("offset")), cb)
		var tb: = _s(row.get("targetBone"))
		var to_off: = _v(row.get("targetOffset"))
		if tb == "":
			to_off += Vector3(0, dmg_pos(target).y, 0)
		var a1: = anchor(target, caster, tb, to_off, cb)
		var ts: = act in ["AT_TARGET", "AT_TARGET_F", "AT_DMG_POS"]
		if ts:
			a0 = anchor(target, caster, "", _v(row.get("offset")), cb)
			a1 = anchor(target, caster, "", _v(row.get("targetOffset")), cb)
			to_off = _v(row.get("targetOffset"))
		var over: = 0.8 if act == "AT_MOV_PIERCE" else 0.0
		var fdir: = (a1.origin - a0.origin).normalized()
		var n = _spawn(caster, gid, path, Transform3D(Basis.looking_at( - fdir, Vector3.UP) if fdir.length() > 0.5 else cb, a0.origin))
		if n == null:
			return
		_fade(n, row)
		st.live.append({"n": n, "kind": "proj", "from": a0.origin, "row": row, "over": over, "speed": speed, "t": Time.get_ticks_msec(), 
			"tb": tb, "to_off": to_off, "dist": a0.origin.distance_to(a1.origin), "ts_to": a1.origin if ts else null})
		return
	var kind: = "follow"
	var actor: = caster
	var other: = target
	var bone: = _s(row.get("bone"))
	var off: = _v(row.get("offset"))
	match act:
		"AT_SOURCE", "AT_STOP":
			kind = "fixed"
		"AT_TARGET":
			kind = "fixed"
			actor = target
			other = caster
			bone = _s(row.get("targetBone"))
			off = _v(row.get("targetOffset"))
		"AT_TARGET_F":
			actor = target
			other = caster
			bone = _s(row.get("targetBone"))
			off = _v(row.get("targetOffset"))
		"AT_MOV_1TAR", "AT_MOV_SPLASH", "AT_MOV_OPTION", "AT_MOV_PIERCE":
			kind = "fixed"
			actor = target
			other = caster
			bone = ""
			off = dmg_pos(target) + _v(row.get("targetOffset"))
	var ph1: = str(row.get("phase", ""))
	if (ph1 == "ACT_S" or ph1 == "ACT_OS") and actor == caster:
		var SF1 = load("res://scripts/fx/skill_fx.gd")
		if SF1.p103_on_target(gid, caster, target) and SF1.p103_row(row):
			actor = target
			other = caster
	if not _ok(actor):
		return
	var n2 = _spawn(caster, gid, path, anchor(actor, other, bone, off, cb))
	if n2 == null:
		return
	_fade(n2, row)
	if held or act == "AT_LOOP":
		n2.set_hold(true)
	st.live.append({"n": n2, "kind": "loop" if (held or act == "AT_LOOP") else kind, "actor": actor, "other": other, "bone": bone, "off": off})
	var kill = row.get("kill")
	if kill != null:
		for l in st.live:
			if l.get("id", -1) == int(kill) and l.n != null and is_instance_valid(l.n):
				l["hold_until"] = Time.get_ticks_msec()
				if l.n.fx != null and l.n.fx.hold:
					l.n.set_hold(false)
	if row.get("id") != null:
		st.live[-1]["id"] = int(row.id)

static func _fade(n, row: Dictionary) -> void :
	if row.get("fade") is Array and (row.fade as Array).size() >= 2:
		n.set_fade(float(row.fade[0]), float(row.fade[1]))


static func _drive(st: Dictionary) -> void :
	for l in st.live:
		if l.n == null or not is_instance_valid(l.n) or l.get("driven", false):
			continue
		l["driven"] = true
		l.n.driver = func(node):
			_step(st, l, node)

static func _step(st: Dictionary, l: Dictionary, node) -> void :
	var caster: Node3D = st.caster
	var target: Node3D = st.target
	if l.kind == "proj":
		if l.get("arrived", false):
			return
		var to: Vector3 = l.get("last_to", l.from)
		if l.get("ts_to") != null:
			to = l.ts_to
		elif _ok(target):
			var a1: = anchor(target, caster, l.tb, l.to_off, Basis.IDENTITY)
			to = a1.origin
			l["last_to"] = to
		var flight: = maxf(50.0, l.from.distance_to(to) / U * (1.0 + float(l.over)) / float(l.speed) * 1000.0)
		var u: float = float(Time.get_ticks_msec() - int(l.t)) / flight
		if u >= 1.0:
			l["arrived"] = true
			var at: Vector3 = (l.from as Vector3).lerp(to, 1.0 + float(l.over))
			var p2: = efp_of(l.row.get("path2"))
			if p2 != "" and _ok(caster):
				_spawn(caster, st.gid, p2, Transform3D(_basis(_facing(target, caster)) if _ok(target) else Basis.IDENTITY, at))
			node.kill()
			return
		node.set_world_pos((l.from as Vector3).lerp(to, u * (1.0 + float(l.over))))
		return
	if l.kind == "loop":
		var sfs = st.get("sf")
		if sfs is Dictionary and bool(sfs.get("done", false)) and not bool(st.fired):
			node.kill()
			return
		if l.has("hold_until") and Time.get_ticks_msec() >= int(l.hold_until) and node.fx != null and node.fx.hold:
			node.set_hold(false)
	if l.kind == "follow" or l.kind == "loop":
		if _ok(l.actor):
			var hb: = _basis(_heading(l.actor))
			var ax: = anchor(l.actor, l.other, l.bone, l.off, hb)
			if l.bone == "" or l.bone == "*":
				ax = Transform3D(hb, (l.actor as Node3D).global_position + hb * (l.off * U))
			node.set_world_xform(ax)


static func efps_of(gid: String) -> Array:
	var g: Dictionary = load("res://scripts/fx/skill_fx.gd").group(gid)
	var out: = {}
	for row in g.get("effects", []):
		for key in ["path", "path2"]:
			var p: = efp_of(row.get(key))
			if p != "":
				out[p] = true
	for key in ["hitEffect", "hitEffectCritical"]:
		var p2: = efp_of(g.get(key))
		if p2 != "":
			out[p2] = true
	if g.get("hitEffect") != null:
		for b in ["hiteffect/hit_2_redblood.efp", "hiteffect/hit_2_greenblood.efp", "hiteffect/hit_2_stone.efp", "hiteffect/hit_2_wood.efp"]:
			out[b] = true
	return out.keys()

static var dev_off: = false


static func _heading(e: Node3D) -> Vector3:
	var r = e.get("rot_draw") if _ok(e) else null
	if r == null or is_nan(float(r)):
		r = e.get("rot_y") if _ok(e) else null
	var y: = float(r) if r != null else 0.0
	return Vector3(sin(y), 0.0, - cos(y))

static var stat: = {}



static func _uses_wait(caster: Node3D, gid: String) -> bool:
	var a = caster.get("anim") if _ok(caster) else null
	if a == null:
		return false
	var s2 = a.get("_sk")
	return s2 is Dictionary and str(s2.get("group", "")) == gid and str(s2.get("after_ready", "")) == "wait"


static func _spawned(st: Dictionary) -> Dictionary:
	if not st.has("spawned"):
		st["spawned"] = {}
	return st.spawned



static var _tint_shader: Shader = null
static func tint(actor: Node3D, script: String) -> void :
	if not _ok(actor):
		return
	var a: = script.split(",")
	if a.size() < 7:
		return
	var rgb: = Vector3(float(a[1]), float(a[2]), float(a[3]))
	var bytes: = rgb.x > 2.0 or rgb.y > 2.0 or rgb.z > 2.0
	var c: = (rgb / 255.0 if bytes else rgb).clamp(Vector3.ZERO, Vector3(2, 2, 2))
	var ms: = maxf(50.0, float(a[7]) if a.size() > 7 else 500.0)
	if _tint_shader == null:
		_tint_shader = Shader.new()
		_tint_shader.code = "shader_type spatial;\nrender_mode unshaded, blend_mul, depth_draw_never, fog_disabled, shadows_disabled;\nuniform vec3 tint = vec3(1.0);\nvoid fragment() { ALBEDO = mix(pow((tint + vec3(0.055)) / 1.055, vec3(2.4)), tint / 12.92, lessThan(tint, vec3(0.04045))); }\n"




	var m: = ShaderMaterial.new()
	m.shader = _tint_shader
	m.set_shader_parameter("tint", c)
	var meshes: Array = actor.find_children("*", "MeshInstance3D", true, false)
	for mi in meshes:
		if (mi as MeshInstance3D).get_script() == null:
			(mi as MeshInstance3D).material_overlay = m
	actor.get_tree().create_timer(ms / 1000.0).timeout.connect( func():
		for mi in meshes:
			if is_instance_valid(mi) and (mi as MeshInstance3D).material_overlay == m:
				(mi as MeshInstance3D).material_overlay = null)



static func _aura_row(row: Dictionary) -> bool:
	var ph: = str(row.get("phase", ""))
	if ph == "ACT_L" or ph == "ACT_OL":
		return true
	load("res://scripts/fx/skill_fx.gd").p229_init()
	return bool(row.get("p229_aura", false))


static func _loop_end(g: Dictionary, caster: Node3D, shot: Array) -> float:
	var sm = g.get("shotMs")
	var clip_ms: = 0.0
	if sm is Dictionary:
		clip_ms = float(sm.get("m", 0))
	return maxf(float(g.get("actionMs", 0)), float(shot[0]) + clip_ms / maxf(0.05, float(shot[1])))

static func _hold_until(st: Dictionary, row: Dictionary, end_ms: float, n0: int) -> void :
	if str(row.get("actType", "")) != "AT_LOOP" or (st.live as Array).size() <= n0:
		return
	var l: Dictionary = st.live[-1]
	if l.get("kind") == "loop":
		l["hold_until"] = Time.get_ticks_msec() + int(maxf(0.0, end_ms))
const HOLD_TO_FIRE: = 1000000000.0
