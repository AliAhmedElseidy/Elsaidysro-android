extends RefCounted


















const BODY_R: = 0.5
const REFUSE_TEXT: = "You cannot attack into a base."

static var bases: Array = []
static var stop_u: = 0.55
static var allowed: = false
static var team: = ""
static var out_x: = 0.0
static var out_z: = 0.0
static var _note_at: = 0
static var no_macro: = false

static func take(t: String, d: Dictionary) -> void :
	match t:
		"event.zone":
			no_macro = bool(d.get("inEvent", d.has("mode"))) and (bool(d.get("noMacro", false)) or d.get("macro") == false or d.get("autoHunt") == false)
			if not bool(d.get("inEvent", d.has("mode"))) or not (d.get("arenaBases") is Array):
				clear()
				return
			bases = []
			for b in d.arenaBases:
				if b is Dictionary:
					bases.append(_parse(b))
			stop_u = float(d.get("baseStopU", 0.55))
			if d.get("inBaseAllowed") != null:
				allowed = bool(d.inBaseAllowed)
			if d.get("team") != null:
				team = str(d.team)
			print("JOBSRO arena bases %d (stop %.2f, inBaseAllowed %s, team %s)" % [bases.size(), stop_u, str(allowed), team])
		"event.base":
			if d.get("inBaseAllowed") != null:
				allowed = bool(d.inBaseAllowed)
			if d.get("team") != null and str(d.team) != "":
				team = str(d.team)
			print("JOBSRO arena base state inBaseAllowed %s team %s%s" % [str(allowed), team, " (corrected)" if bool(d.get("corrected", false)) else ""])
		"event.match":
			var y = d.get("you")
			if y is Dictionary:
				if y.get("inBaseAllowed") != null:
					allowed = bool(y.inBaseAllowed)
				if y.get("team") != null and str(y.team) != "":
					team = str(y.team)

static func clear() -> void :
	bases = []
	allowed = false

static func _parse(b: Dictionary) -> Dictionary:
	var rects: = []
	for r in (b.get("area") if b.get("area") is Array else []):
		if r is Dictionary:
			rects.append([float(r.get("minX", 0)), float(r.get("maxX", 0)), float(r.get("minZ", 0)), float(r.get("maxZ", 0))])
	var doors: = []
	for dr in (b.get("doors") if b.get("doors") is Array else []):
		if not (dr is Dictionary) or not (dr.get("a") is Array) or not (dr.get("b") is Array) or not (dr.get("inside") is Array):
			continue
		var ax: = float(dr.a[0])
		var az: = float(dr.a[1])
		var bx: = float(dr.b[0])
		var bz: = float(dr.b[1])
		var nx: = float(dr.inside[0])
		var nz: = float(dr.inside[1])
		var nl: = sqrt(nx * nx + nz * nz)
		var ln: = sqrt((bx - ax) * (bx - ax) + (bz - az) * (bz - az))
		if nl < 1e-09 or ln < 1e-09:
			continue
		doors.append([ax, az, bx, bz, nx / nl, nz / nl, ln])
	return {"team": str(b.get("team", "")), "safe": bool(b.get("safe", true)), "rects": rects, "doors": doors}

static func active() -> bool:
	return not bases.is_empty()

static func my_team() -> String:
	if team != "":
		return team
	var evc = load("res://scripts/event_ctf.gd").instance
	return str(evc.my_team()) if evc != null and evc.has_method("my_team") else ""

static func in_rects(b: Dictionary, x: float, z: float) -> bool:
	for r in b.rects:
		if x >= float(r[0]) and x <= float(r[1]) and z >= float(r[2]) and z <= float(r[3]):
			return true
	return false


static func safe_base_at(x: float, z: float) -> Dictionary:
	for b in bases:
		if bool(b.safe) and in_rects(b, x, z):
			return b
	return {}


static func clamp_move(px: float, pz: float, ox: float, oz: float) -> void :
	out_x = ox
	out_z = oz
	if bases.is_empty():
		return
	var mine: = my_team()
	if allowed:
		var own: = false
		for b in bases:
			if str(b.team) == mine and in_rects(b, px, pz):
				own = true
		if not own:
			allowed = false
	for b in bases:
		if allowed and str(b.team) == mine:
			continue
		for dr in b.doors:
			_door(dr, px, pz)

static func _door(dr: Array, px: float, pz: float) -> void :
	var ax: float = dr[0]
	var az: float = dr[1]
	var nx: float = dr[4]
	var nz: float = dr[5]
	var ln: float = dr[6]
	var sp: = (px - ax) * nx + (pz - az) * nz
	if sp >= 0.0:
		return
	var so: = (out_x - ax) * nx + (out_z - az) * nz
	var lim: = - stop_u if sp <= - stop_u else sp
	if so <= lim:
		return
	var ux: = (float(dr[2]) - ax) / ln
	var uz: = (float(dr[3]) - az) / ln
	var to: = (out_x - ax) * ux + (out_z - az) * uz
	var tp: = (px - ax) * ux + (pz - az) * uz
	if (to < - BODY_R or to > ln + BODY_R) and (tp < - BODY_R or tp > ln + BODY_R):
		return
	out_x -= (so - lim) * nx
	out_z -= (so - lim) * nz



static func refuse(t: String, d: Dictionary, main) -> String:
	if bases.is_empty() or main == null or main.get("self_ent") == null:
		return ""
	var tid: = -1
	var gx = null
	match t:
		"combat.attack":
			tid = int(d.get("id", -1)) if d.get("id") != null else -1
		"gpet.command":
			if str(d.get("op", "")) != "attack":
				return ""
			tid = int(d.get("targetId", -1)) if d.get("targetId") != null else -1
		"skill.cast":
			if not offensive(str(d.get("groupId", "")), main):
				return ""
			tid = int(d.get("targetId", -1)) if d.get("targetId") != null else -1
			gx = d.get("gx")
			if gx != null and not safe_base_at(float(gx), float(d.get("gz", 0.0))).is_empty():
				return REFUSE_TEXT
		_:
			return ""


	if tid >= 0 and main.ents.has(tid):
		var e = main.ents[tid]
		if is_instance_valid(e) and not safe_base_at(float(e.bx), float(e.bz)).is_empty():
			return REFUSE_TEXT
	return ""

static func offensive(gid: String, main) -> bool:
	var g: Dictionary = main._skg().get(gid, {}) if main.has_method("_skg") else {}
	if g.is_empty():
		return true
	return str(g.get("target", "")) == "enemy" or str(g.get("kind", "")) in ["attack", "nuke", "debuff"]


static func note(text: String) -> void :
	var now: = Time.get_ticks_msec()
	if now - _note_at < 1500:
		return
	_note_at = now
	var ur = UiRoot.instance
	if ur != null and ur.has_method("toast"):
		ur.toast(text)
