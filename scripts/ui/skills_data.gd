extends RefCounted












const DIR: = "res://data/skill_tree/"

static var _index: = {}
static var _trees: = {}
static var _mastery: = {}

static func index() -> Dictionary:
	if _index.is_empty():
		var p: = DIR + "index.json"
		if FileAccess.file_exists(p):
			var j = JSON.parse_string(FileAccess.get_file_as_string(p))
			if j is Dictionary:
				_index = j
				for m in _index.get("masteries", []):
					_mastery[str(m.id)] = m
	return _index

static func mastery(mid: String) -> Dictionary:
	index()
	return _mastery.get(mid, {})


static func tabs(race: String) -> Array:
	var t: Dictionary = index().get("tabs", {})
	var out: Array = []
	for grp in t.get("european" if race == "european" else "chinese", []):
		out.append([t_(str(grp[0])), grp[1]])
	return out


static func first_mastery(race: String) -> String:
	for m in index().get("masteries", []):
		if str(m.race) == ("european" if race == "european" else "chinese"):
			return str(m.id)
	return ""

static func cells(mid: String) -> Array:
	if _trees.has(mid):
		return _trees[mid]
	var out: Array = []
	var p: = DIR + "%s.json" % mid
	if FileAccess.file_exists(p):
		var j = JSON.parse_string(FileAccess.get_file_as_string(p))
		if j is Dictionary and j.get("cells") is Array:
			out = j.cells
			for c in out:
				c.row = int(c.row)
				c.col = int(c.col)
				for e in c.lv:
					e.l = int(e.l)
					e.rm = int(e.rm)
					e.sp = int(e.sp)
	_trees[mid] = out
	return out

static func group(gid: String) -> Array:
	var g = index().get("groups", {}).get(gid)
	return g if g is Array else []


static func split_id(id: String) -> Array:
	var i: = id.rfind("_")
	if i <= 0 or not id.substr(i + 1).is_valid_int():
		return [id, 0]
	return [id.substr(0, i), int(id.substr(i + 1))]

static func glv_of(known: Dictionary) -> Dictionary:
	var out: = {}
	for id in known:
		var s: = split_id(str(id))
		if int(s[1]) > int(out.get(s[0], 0)):
			out[s[0]] = int(s[1])
	return out


static func t_(key: String, p: = {}) -> String:
	var s = index().get("i18n", {}).get(key)
	if s == null:
		return key
	var out: = str(s)
	for k in p:
		var v = p[k]
		out = out.replace("{%s}" % k, num(v) if (v is int or v is float) else str(v))
	return out


static func num(v) -> String:
	var f: = float(v)
	var neg: = f < 0.0
	f = absf(f)
	var ip: = int(floor(f))
	var frac: = f - ip
	var s: = str(ip)
	var o: = ""
	var n: = s.length()
	for i in n:
		o += s[i]
		var left: = n - 1 - i
		if left > 0 and left % 3 == 0:
			o += ","
	if frac > 0.0005:
		var d: = ("%.3f" % frac).substr(1).rstrip("0")
		if d == ".":
			d = ""
		o += d
	return ("-" if neg else "") + o


static func sec(ms: float) -> String:
	var v: = roundf(ms / 100.0) / 10.0
	return (str(int(v)) if is_equal_approx(v, roundf(v)) else str(v)) + "s"

static func cap_first(s: String) -> String:
	return s if s == "" else s.substr(0, 1).to_upper() + s.substr(1)


static func cost_to(level: int) -> int:
	var c = index().get("cost", {}).get(str(level))
	return -1 if c == null else int(c)

static func cap_mult(race: String) -> int:
	return int(index().get("cap", {}).get("european" if race == "european" else "chinese", 3))

static func mastery_sum(me: Dictionary) -> int:
	var s: = 0
	for m in me.levels:
		s += int(me.levels[m])
	return s


static func zxt(cell: Dictionary, me: Dictionary) -> Dictionary:
	var lv: Array = cell.lv
	var n = null
	for r in range(lv.size() - 1, -1, -1):
		if me.known.has(str(lv[r].id)):
			n = lv[r]
			break
	var kl: = int(n.l) if n != null else 0
	return {"known": n, "level": kl, "max": lv.size(), "next": lv[kl] if kl < lv.size() else null}


static func raise_check(mid: String, me: Dictionary) -> Dictionary:
	var m: = mastery(mid)
	if m.is_empty():
		return {"ok": false, "code": "ERR_NOT_FOUND"}
	if str(m.race) != str(me.race):
		return {"ok": false, "code": "ERR_RACE"}
	var a: = int(me.levels.get(mid, 0)) + 1
	var o: = cost_to(a)
	if o < 0 or a > int(index().get("maxLevel", 80)):
		return {"ok": false, "code": "ERR_MASTERY_CAP"}
	if a > int(me.level):
		return {"ok": false, "code": "ERR_REQ_LEVEL"}
	if mastery_sum(me) + 1 > p47_total_cap(me):
		return {"ok": false, "code": "ERR_MASTERY_CAP"}
	if int(me.sp) < o:
		return {"ok": false, "code": "ERR_NO_SP"}
	return {"ok": true, "cost": o}


static func learn_check(e: Dictionary, mid: String, me: Dictionary) -> Dictionary:
	if e.is_empty():
		return {"ok": false, "code": "ERR_UNKNOWN_SKILL"}
	if bool(e.get("dis", false)):
		return {"ok": false, "code": "ERR_SKILL_DISABLED"}
	if bool(e.get("gat", false)):
		return {"ok": false, "code": "ERR_SKILL_GATED"}
	if str(mastery(mid).get("race", "")) != str(me.race):
		return {"ok": false, "code": "ERR_RACE"}
	var id: = str(e.id)
	if me.known.has(id):
		return {"ok": false, "code": "ERR_VALIDATION"}
	if int(me.levels.get(mid, 0)) < int(e.rm):
		return {"ok": false, "code": "ERR_REQ_MASTERY"}
	var s: = split_id(id)
	if int(e.l) > 1 and not me.known.has("%s_%d" % [s[0], int(e.l) - 1]):
		return {"ok": false, "code": "ERR_REQ_MASTERY"}
	for r in e.get("rs", []):
		if int(me.glv.get(str(r[0]), 0)) < int(r[1]):
			return {"ok": false, "code": "ERR_REQ_SKILL"}
	if int(me.sp) < int(e.sp):
		return {"ok": false, "code": "ERR_NO_SP"}
	return {"ok": true, "cost": int(e.sp)}


static func err_text(code: String, race: String) -> String:
	match code:
		"ERR_NO_SP": return t_("err.ERR_NO_SP")
		"ERR_REQ_LEVEL": return t_("err.ERR_REQ_LEVEL")
		"ERR_RACE": return t_("err.ERR_RACE")
		"ERR_MASTERY_CAP": return "Mastery limit reached (2 x level, at most 240)" if race == "european" else "Mastery limit reached: 330 points in total"
		"ERR_REQ_MASTERY": return t_("err.ERR_REQ_MASTERY_GENERIC")
		"ERR_REQ_WEAPON": return t_("err.ERR_REQ_WEAPON")
		"ERR_REQ_SKILL": return t_("err.ERR_REQ_SKILL")
		"ERR_SKILL_DISABLED": return t_("err.skill.disabled")
		"ERR_SKILL_GATED": return t_("err.skill.experiment_gated")
	return code



static func p47_total_cap(me: Dictionary) -> int:
	if str(me.get("race", "")) == "european":
		return mini(2 * int(me.level), 240)
	return 330
