extends Node

















const STATUS_PARAM: = {"bl": "PARAM_BLOOD", "bu": "PARAM_BU", "ca": "PARAM_CHAOS", "cshp": "PARAM_CURSE_HP", 
	"csit": "PARAM_CURSE_INT", "csmd": "PARAM_CURSE_MD", "csmp": "PARAM_CURSIE_MP", "cspd": "PARAM_CURSE_PD", 
	"cssr": "PARAM_CURSE_STR", "dn": "PARAM_DN", "ds": "PARAM_DISEASE", "es": "PARAM_ES", "fb": "PARAM_FB", 
	"fe": "PARAM_FEAR", "ft": "PARAM_HITM", "fz": "PARAM_FZ", "my": "PARAM_MYOPIA", "ps": "PARAM_PS", 
	"rt": "PARAM_ROOT", "se": "PARAM_SLEEP", "sl": "PARAM_SLOW", "st": "PARAM_STUN", "stns": "PARAM_STONE", 
	"tb": "PARAM_TIME_BOMB", "zb": "PARAM_ZB"}

const STATUS_SND: = {"PARAM_CHAOS": "skill2/usk_bard_confusion_a.ogg", "PARAM_ROOT": "common/restriction_root.ogg"}

static var instance: Node = null
static var logging: = false
var main: Node
var buffs: = {}
var stats: = {}
var _timer: Timer

func _ready() -> void :
	instance = self
	if main == null:
		main = get_parent()
	_timer = Timer.new()
	_timer.wait_time = 2.0
	_timer.timeout.connect(reconcile)
	add_child(_timer)
	var net = get_node_or_null("/root/Net")
	if net and net.has_signal("frame"):
		net.frame.connect(_on_frame)

func _exit_tree() -> void :
	clear()
	if instance == self:
		instance = null

func _ent(id: int):
	if main == null or not (main.get("ents") is Dictionary):
		return null
	var e = main.ents.get(id)
	if e != null and is_instance_valid(e) and bool(e.get("p398_lite")):
		return null
	return e if e != null and is_instance_valid(e) and e.is_inside_tree() and not e.is_queued_for_deletion() else null

func _on_frame(t: String, d) -> void :
	if (t == "cast.start" or t == "skill.fire") and d is Dictionary:
		p101_note_cast(d)
	match t:
		"zone.init", "zone.transfer":
			clear()


			var sf = d.get("self") if d is Dictionary else null
			if sf is Dictionary:
				_apply_self.call_deferred(sf.get("buffs", []), sf.get("statuses", []))
			if d is Dictionary and d.get("entities") is Array:
				p403_take(d.entities)
		"state.delta":
			if d is Dictionary and d.get("add") is Array:
				p403_take(d.add)
		"buffs.update":
			if d is Dictionary and d.get("buffs") is Array:
				set_buffs(int(d.get("id", -1)), d.buffs)
		"statuses.update":
			if d is Dictionary:
				set_statuses(int(d.get("id", -1)), d.get("statuses", []), d.get("removed", []))
		"combat.death":
			if d is Dictionary:
				_stop_entity(int(d.get("id", -1)))
		"buff.ended":
			if d is Dictionary:
				p79_end(int(d.get("id", -1)), str(d.get("groupId", "")), str(d.get("reason", "")))

func _apply_self(b, st) -> void :
	var sid: = int(main.get("self_id")) if main != null and main.get("self_id") != null else -1
	if sid < 0:
		return
	if b is Array:
		set_buffs(sid, b, false)
	if st is Array:
		set_statuses(sid, st, [])

static func _stop(handles) -> void :
	if handles is Array:
		for h in handles:
			if h != null:
				h.stop()

static func _alive(handles) -> bool:
	if not (handles is Array) or handles.is_empty():
		return false
	for h in handles:
		if h != null and h.is_alive():
			return true
	return false

func clear() -> void :
	for id in buffs:
		for g in buffs[id]:
			_stop(buffs[id][g].handles)
	for id in stats:
		for p in stats[id]:
			_stop(stats[id][p])
	buffs.clear()
	stats.clear()
	p_fx_lists.clear()
	if _timer:
		_timer.stop()

func _stop_entity(id: int) -> void :
	for g in buffs.get(id, {}):
		_stop(buffs[id][g].handles)
	for p in stats.get(id, {}):
		_stop(stats[id][p])
	buffs.erase(id)
	stats.erase(id)
	p_fx_lists.erase(id)


func set_buffs(id: int, list: Array, snd: = true) -> void :
	p_fx_lists[id] = list
	var want: = {}
	for b in list:
		if b is Dictionary and str(b.get("groupId", "")) != "":
			want[str(b.groupId)] = b
	var have: Dictionary = buffs.get_or_add(id, {})
	for g in have.keys():
		if not want.has(g):
			if logging:
				print("JOBSRO bufffx t=%d stop %d %s" % [Time.get_ticks_msec(), id, g])
			_stop(have[g].handles)
			have.erase(g)
			if p101_dancers.has(id):
				(p101_dancers[id] as Dictionary).erase(g)
	for g in want:
		if have.has(g) and p258_efta(g) and (have[g].handles as Array).is_empty() and p101_shows(id, g, want[g]):
			have.erase(g)
		p79_note_exp(id, g, want[g])
		if have.has(g) and (_alive(have[g].handles) or have[g].get("none", false)):
			continue
		var p_new: = not have.has(g)
		if have.has(g):
			_stop(have[g].handles)
		elif snd and main != null and main.get("audio") != null and _ent(id) != null:
			main.audio.buff_start(_ent(id), g)
		var p_own: = p101_shows(id, g, want[g])
		if p_new and not p_own and p258_efta(g):
			p_efta_apply(id, g)
		have[g] = {"handles": _aura(id, g) if p_own else [], "row": want[g]}
		have[g].none = ((have[g].handles as Array).is_empty() and _ent(id) != null) or not p_own
		p79_note_exp(id, g, want[g])
		if logging:
			var ex: = float(want[g].get("expiresAt", 0))
			print("JOBSRO bufffx t=%d start %d %s handles %d expires in %s" % [Time.get_ticks_msec(), id, g, have[g].handles.size(), 
				"maintained" if want[g].get("maintained", false) or ex <= 0.0 else "%d ms" % int(ex - Time.get_unix_time_from_system() * 1000.0)])
	if have.is_empty():
		buffs.erase(id)
	_arm()

func _aura(id: int, gid: String) -> Array:
	var e = _ent(id)
	if e == null:
		return []
	if not SkillFx.p_fx_ok(e):
		return []
	return SkillFx.aura(e, gid)


func set_statuses(id: int, list, removed) -> void :
	var e = _ent(id)
	var on: = {}
	if list is Array:
		for s in list:
			if s is Dictionary:
				var p: = str(STATUS_PARAM.get(str(s.get("code", "")), ""))
				if p != "":
					on[p] = true
	var have: Dictionary = stats.get_or_add(id, {})
	if removed is Array:
		for r in removed:
			if not (r is Dictionary):
				continue
			var p: = str(STATUS_PARAM.get(str(r.get("code", "")), ""))
			if p == "" or on.has(p):
				continue
			if have.has(p):
				_stop(have[p])
				have.erase(p)
			if e != null:
				_status_end(e, p, str(r.get("reason", "")))
	for p in have.keys():
		if not on.has(p):
			_stop(have[p])
			have.erase(p)
	for p in on:
		if have.has(p) and _alive(have[p]):
			continue
		if have.has(p):
			_stop(have[p])
		have[p] = _status_on(e, p) if e != null else []
	if have.is_empty():
		stats.erase(id)
	_arm()

func _rows(p: String) -> Array:
	var r = SkillFx.misc().get("statusFx", {}).get(p, [])
	return r if r is Array else []

func _status_on(e: Node3D, p: String) -> Array:
	var st: = {"handles": []}
	for row in _rows(p):
		if row.phase == "ACT_L" or row.phase == "ACT_OL":
			SkillFx.spawn_row(e, null, row, {"loop": true, "duration_ms": SkillFx.m6(row), "p_no_rigid": true}, st)
	if STATUS_SND.has(p) and SroAudio.instance != null:
		SroAudio.instance.play(STATUS_SND[p], SroAudio.instance.gain_of(e))
	return st.handles


func _status_end(e: Node3D, p: String, reason: String) -> void :
	var st: = {"handles": []}
	var rows: Array = _rows("PARAM_CURE_ALL") if reason == "cured" else _rows(p)
	for row in rows:
		if (reason == "cured" and row.phase == "ACT_S") or (reason != "cured" and row.phase == "DEACT"):
			SkillFx.spawn_row(e, null, row, {"loop": false, "duration_ms": SkillFx.m6(row), "p_no_rigid": true}, st)


func _arm() -> void :
	if buffs.is_empty() and stats.is_empty():
		_timer.stop()
	elif _timer.is_stopped() and _timer.is_inside_tree():
		_timer.start()

func reconcile() -> void :
	p79_expire()
	for id in buffs.keys():
		if _ent(id) == null:
			if main == null or not main.ents.has(id):
				_stop_entity(id)
			continue
		for g in buffs[id]:
			if not _alive(buffs[id][g].handles) and not buffs[id][g].get("none", false) and p101_shows(id, g, buffs[id][g].get("row")):
				buffs[id][g].handles = _aura(id, g)
	for id in stats.keys():
		var e = _ent(id)
		if e == null:
			if main == null or not main.ents.has(id):
				_stop_entity(id)
			continue
		for p in stats[id]:
			if not _alive(stats[id][p]) and not _rows(p).is_empty():
				stats[id][p] = _status_on(e, p)
	_arm()

func snapshot() -> Dictionary:
	var out: = {}
	for id in buffs:
		out[str(id)] = buffs[id].keys()
	return {"buffs": out, "statuses": stats.keys().map( func(i): return [i, stats[i].keys()])}







static func imbue_trail(e: Node3D, active_ms: float) -> void :
	if instance == null or e == null or not SkillFx.trails_enabled:
		return
	if not SkillFx.p_fx_ok(e):
		return
	var have: Dictionary = instance.buffs.get(int(e.get("id")), {})
	for g in have:
		var tr = SkillFx.group(str(g)).get("trail")
		if tr is Dictionary and float(tr.get("lengthMs", 0)) > 0.0:
			var a: = e.find_child("ai_start", true, false) as Node3D
			var b: = e.find_child("ai_end", true, false) as Node3D
			if a and b:
				FxTrail.start(a, b, str(tr.texture), tr.color, active_ms, float(tr.lengthMs), str(tr.op))
			return









func p79_end(id: int, gid: String, reason: String) -> void :
	var have: Dictionary = buffs.get(id, {})
	if gid == "" or not have.has(gid):
		return
	if logging:
		print("JOBSRO bufffx t=%d ended %d %s (%s)" % [Time.get_ticks_msec(), id, gid, reason])
	_stop(have[gid].handles)
	have.erase(gid)
	if have.is_empty():
		buffs.erase(id)
	_arm()

func p79_note_exp(id: int, gid: String, b) -> void :
	var have: Dictionary = buffs.get(id, {})
	if not have.has(gid) or not (b is Dictionary):
		return
	var ex: = float(b.get("expiresAt", 0.0)) if b.get("expiresAt") != null else 0.0
	have[gid]["exp"] = 0.0 if bool(b.get("maintained", false)) else ex

func p79_expire() -> void :
	var net = get_node_or_null("/root/Net")
	if net == null or not net.has_method("server_now"):
		return
	var now: = float(net.server_now())
	for id in buffs.keys():
		for g in (buffs[id] as Dictionary).keys():
			var ex: = float(buffs[id][g].get("exp", 0.0))
			if ex > 0.0 and now > ex + 1000.0:
				p79_end(int(id), str(g), "expired")






const P101_PREFIX: = "bard_dance"
var p101_dancers: = {}

func p101_note_cast(d: Dictionary) -> void :
	var g: = str(d.get("groupId", ""))
	if g == "" and d.get("skillId") != null:
		g = SkillFx.group_of_skill(str(d.skillId))
	if not p258_efta(g) or d.get("id") == null:
		return
	var m: Dictionary = p101_dancers.get_or_add(int(d.id), {})
	m[g] = true
	var have: Dictionary = buffs.get(int(d.id), {})
	if have.has(g) and p_efta_caster(have[g].get("row")) != null and int(p_efta_caster(have[g].get("row"))) != int(d.id):
		return
	if have.has(g) and (have[g].get("handles", []) as Array).is_empty():
		have[g] = {"handles": _aura(int(d.id), g)}
		have[g].none = (have[g].handles as Array).is_empty()

func p101_shows(id: int, g: String, row) -> bool:
	if not p258_efta(g):
		return true
	if row is Dictionary and bool(row.get("allyCast", false)):
		return false
	var p_cid = p_efta_caster(row)
	if p_cid != null:
		return int(p_cid) == id
	if (p101_dancers.get(id, {}) as Dictionary).has(g):
		return true
	if row is Dictionary and bool(row.get("maintained", false)):
		return true
	if row is Dictionary:
		if not _p101_logged:
			_p101_logged = true
			print("JOBSRO p101 dance row on %d: %s" % [id, JSON.stringify(row).left(300)])

		for k in ["casterId", "sourceId", "srcId", "caster", "from", "by", "ownerId", "sourceEntityId"]:
			if row.get(k) != null and str(row[k]).is_valid_int() and int(row[k]) == id:
				return true
	return false

var _p101_logged: = false





const P258_EFTA: = ["bard_dancea_", "bard_battlaa_guard_", "bard_speedupa_hitrate_", "cleric_recoverya_group_"]

static func p258_efta(g: String) -> bool:
	for k in P258_EFTA:
		if g.begins_with(k):
			return true
	return g.begins_with(P101_PREFIX)






func p403_take(list: Array) -> void :
	for e in list:
		if not (e is Dictionary) or e.get("id") == null:
			continue
		var id: = int(e.id)
		if main != null and id == int(main.get("self_id")):
			continue
		if e.get("buffs") is Array:
			set_buffs(id, e.buffs, false)
		if e.get("statuses") is Array:
			set_statuses(id, e.statuses, [])





var p_fx_lists: = {}
var p_fx_key: = ""
var p_fx_ids: = {}
var p_fx_next: = 0

func _process(_dt: float) -> void :
	if SkillFx.p_fx_mode >= 2 or p_fx_lists.is_empty():
		return
	var now: = Time.get_ticks_msec()
	if now < p_fx_next:
		return
	p_fx_next = now + 250
	var ids: = {}
	if main != null:
		if main.get("self_id") != null:
			ids[int(main.self_id)] = true
		if main.get("target_id") != null and int(main.target_id) >= 0:
			ids[int(main.target_id)] = true
	for k in FxPlayer.p99_attackers.keys():
		if float(FxPlayer.p99_attackers[k]) > now:
			ids[int(k)] = true
		else:
			FxPlayer.p99_attackers.erase(k)
	var key: = str(ids.keys())
	if key == p_fx_key:
		return
	p_fx_key = key
	var changed: = {}
	for id in ids:
		if not p_fx_ids.has(id):
			changed[id] = true
	for id in p_fx_ids:
		if not ids.has(id):
			changed[id] = true
	p_fx_ids = ids
	for id in changed:
		if p_fx_lists.has(id):
			p_fx_refresh(int(id))

func p_fx_refresh(id: int) -> void :
	var list = p_fx_lists.get(id)
	if not (list is Array):
		return
	for g in buffs.get(id, {}):
		_stop(buffs[id][g].handles)
	buffs.erase(id)
	set_buffs(id, list, false)

static func p_fx_refresh_all() -> void :
	if instance == null:
		return
	for id in instance.p_fx_lists.keys():
		instance.p_fx_refresh(int(id))





static func p_efta_caster(row):
	if not (row is Dictionary):
		return null
	for k in ["casterId", "sourceId", "srcId", "caster", "ownerId", "sourceEntityId"]:
		if row.get(k) != null and str(row[k]).is_valid_int():
			return int(row[k])
	return null

func p_efta_apply(id: int, g: String) -> void :
	var e = _ent(id)
	if e == null or not SkillFx.p_fx_ok(e):
		return
	SkillFx.p_efta_apply(e, g)
