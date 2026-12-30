extends RefCounted

















const LABEL: = {"local": "Local", "global": "World", "party": "Party", "guild": "Guild", 
	"system": "System", "pm": "PM", "all": "All", "notice": "Notice"}
const COLOR: = {
	"local": Color(0.94, 0.94, 0.95), 
	"global": Color8(236, 150, 220), 

	"party": Color("#FFF79C"), 
	"guild": Color("#FFC573"), 
	"union": Color("#C5F773"), 
	"ally": Color("#C5F773"), 
	"pm": Color("#b9a4ff"), 
	"system": Color("#ff8a7a"), 
	"notice": Color("#ffaec3"), 
}

const TIER: = {"bronze": Color("#e09a5b"), "silver": Color("#dfe4ef"), "gold": Color("#ffd94a")}

static var _dict: = {}

static func label(ch) -> String:
	var c: = str(ch) if ch != null else "local"
	return str(LABEL.get(c, c.capitalize() if c != "" else "Local"))

static func color(ch) -> Color:
	return COLOR.get(str(ch), COLOR.local)

static func tier_color(tier) -> Color:
	return TIER.get(str(tier), Color(0, 0, 0, 0))


static func line(ch, name: String, text: String) -> String:
	return "[%s] %s%s" % [label(ch), (name + ": ") if name != "" else "", text]

static func _load() -> void :
	if not _dict.is_empty():
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/chat_i18n_en.json"))
	_dict = j if j is Dictionary else {"_": ""}

static func has_key(key: String) -> bool:
	_load()
	return _dict.has(key)



static func tr_key(key: String, params = null) -> String:
	_load()
	var tpl = _dict.get(key)
	if tpl is Dictionary:
		var n: = int(params.get("count", 0)) if params is Dictionary else 0
		tpl = tpl.get("one" if n == 1 else "other", tpl.get("other", ""))
	if not (tpl is String):
		var p_kit: String = load("res://scripts/kit/kit_p9h323.gd").notice_text(key)
		if p_kit == "":
			return ""
		tpl = p_kit
	var s: String = tpl
	if key.begins_with("sys.cure.") and params is Dictionary and P205_STATUS.has(str(params.get("code", ""))):
		params = (params as Dictionary).duplicate()
		params["code"] = P205_STATUS[str(params.code)]
	if params is Dictionary and s.contains("{"):
		for pk in params:
			var v = params[pk]
			var vs: = _num(v) if (v is float or v is int) else str(v)
			s = s.replace("{%s}" % pk, vs)
	return s



static func resolve(params) -> Dictionary:
	if not (params is Dictionary):
		return {}
	var p: Dictionary = (params as Dictionary).duplicate()
	if not p.has("pet"):
		p["pet"] = "Your pet"
	var Db = load("res://scripts/ui/item_db.gd")
	if params.get("itemId") is String:
		p["item"] = str(Db.def(params.itemId).get("name", params.itemId))
	if params.get("stoneId") is String:
		p["stone"] = str(Db.def(params.stoneId).get("name", params.stoneId))
	if params.get("petId") is String:
		p["pet"] = str(params.petId)
	if params.get("skillId") is String:
		p["skill"] = str(params.skillId)
	if params.get("masteryId") is String:
		p["mastery"] = str(params.masteryId)
	if params.get("monsterId") is String and not params.has("name"):
		p["name"] = str(params.monsterId)
	return p


static func sys_text(d: Dictionary) -> String:
	var key: = str(d.get("key", ""))
	if key == "raw":
		var pr = d.get("params")
		return str(pr.get("text", d.get("text", ""))) if pr is Dictionary else str(d.get("text", ""))
	if key == "":
		return str(d.get("text", ""))
	var t: = tr_key(key, resolve(d.get("params")))
	if t == "":
		var pr = d.get("params")
		t = str(pr.get("text", "")) if pr is Dictionary else ""
		if t == "":
			t = str(d.get("text", d.get("msg", "")))
	return t

static func _num(v) -> String:
	if v is float and not is_equal_approx(v, round(v)):
		return str(snappedf(v, 0.01))
	var n: = int(round(float(v)))
	var neg: = n < 0
	var s: = str(absi(n))
	var out: = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + s + out


const P205_STATUS: = {"bl": "Bleed", "bu": "Burn", "ca": "Confusion", "cshp": "Curse (HP)", "csit": "Curse (INT)", "csmd": "Curse (Mag. defence)", 
	"csmp": "Curse (MP)", "cspd": "Curse (Phy. defence)", "cssr": "Curse (STR)", "dn": "Dull", "ds": "Disease", "es": "Electric shock", 
	"fb": "Frostbite", "fe": "Fear", "ft": "Scorn", "fz": "Freeze", "my": "Short sight", "ps": "Poison", "rt": "Root", "se": "Sleep", 
	"sl": "Slow", "st": "Stun", "stns": "Stone", "tb": "Time bomb", "zb": "Zombie"}







const MAX_MARKS: = 2
const MAX_CHARS: = 300

static func is_mark(c: int) -> bool:
	return (c >= 768 and c <= 879) or (c >= 1155 and c <= 1161) or (c >= 1425 and c <= 1479)\
	or (c >= 1552 and c <= 1562) or (c >= 1611 and c <= 1631) or c == 1648 or (c >= 1750 and c <= 1773)\
	or (c >= 3633 and c <= 3642 and c != 3634 and c != 3635) or (c >= 3655 and c <= 3662)\
	or (c >= 6832 and c <= 6911) or (c >= 7616 and c <= 7679) or (c >= 8400 and c <= 8447)\
	or (c >= 65056 and c <= 65071)

static func is_invisible(c: int) -> bool:
	return (c >= 8203 and c <= 8207) or (c >= 8234 and c <= 8238) or (c >= 8288 and c <= 8303)\
	or c == 65279 or c == 173 or c == 1564 or (c >= 65529 and c <= 65531)

static func clean(t: String) -> String:
	var out: = PackedInt32Array()
	var marks: = 0
	var n: = t.length()
	for i in n:
		var c: = t.unicode_at(i)
		if c < 32 or (c >= 127 and c < 160) or c == 8232 or c == 8233:
			c = 32
		if c == 32 and (out.is_empty() or out[out.size() - 1] == 32):
			continue
		if is_invisible(c):
			continue
		if is_mark(c):
			marks += 1
			if marks > MAX_MARKS:
				continue
		else:
			marks = 0
		out.append(c)
		if out.size() >= MAX_CHARS:
			break
	var s: = ""
	for c in out:
		s += String.chr(c)
	return s.strip_edges()
