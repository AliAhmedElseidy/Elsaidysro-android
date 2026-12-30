extends RefCounted











const Db: = preload("res://scripts/ui/item_db.gd")

static var _d: = {}
static var _opt_by_id: = {}

static func data() -> Dictionary:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/alchemy_data.json"))
		_d = j if j is Dictionary else {"enhance": {}, "stones": {}, "opts": []}
		p391_server_opts()
		p389_add_immortal()
		for o in _d.get("opts", []):
			_opt_by_id[int(o[0])] = o
	return _d

static func enhance_cfg() -> Dictionary:
	return data().get("enhance", {})

static func stones_cfg() -> Dictionary:
	return data().get("stones", {})

static func max_plus() -> int:
	return int(enhance_cfg().get("maxPlus", 10))


static func enhance_rate(plus: int, use_powder: bool) -> float:
	var cfg: = enhance_cfg()
	var r: = float((cfg.get("successByPlus", {}) as Dictionary).get(str(plus), 0.0))
	return minf(1.0, r * float(cfg.get("powderBonusMult", 1.5)) if use_powder else r)

static func opt_effect(id) -> String:
	data()
	var o = _opt_by_id.get(int(id))
	if not (o is Array):
		return Db.p389_effect(id)
	return str(o[1])


static func blue_index(blues: Array, effect: String) -> int:
	for i in blues.size():
		if blues[i] is Dictionary and opt_effect(blues[i].get("id", -1)) == effect:
			return i
	return -1

static func counter_value(blues: Array, effect: String) -> float:
	var i: = blue_index(blues, effect)
	return float(blues[i].get("value", 0)) if i >= 0 else 0.0


static func _group_ok(group: String, g: Dictionary) -> bool:
	var t: = str(g.get("type", ""))
	match group:
		"weapon": return t == "weapon"
		"shield": return t == "shield"
		"armor": return t == "armor"
		"helm": return t == "armor" and str(g.get("slot", "")) == "head"
		"mail": return t == "armor" and str(g.get("slot", "")) == "chest"
		"pants": return t == "armor" and str(g.get("slot", "")) == "pants"
		"accessory": return t == "accessory"
		"necklace": return t == "accessory" and str(g.get("slot", "")) == "necklace"
		"earring": return t == "accessory" and str(g.get("slot", "")) == "earring"
		"ring": return t == "accessory" and str(g.get("slot", "")) == "ring"
	return false


static func stone_check(stone: Dictionary, gear: Dictionary, blues: Array) -> Dictionary:
	if str(stone.get("type", "")) == "attrstone":
		return p212_attr_check(stone, gear)
	if str(stone.get("effect", "")) == "umdu" or Db.is_devil(gear):
		if str(stone.get("effect", "")) != "umdu" or not Db.is_devil(gear):
			return {"ok": false, "err": "target"}
		return {"ok": true, "opt": [353, "umdu", 1, []], "mode": "replace" if blue_index(blues, "umdu") >= 0 else "append"}
	if not Db.is_gear(gear):
		return {"ok": false, "err": "target"}
	if int(gear.get("degree", 0)) != int(stone.get("degree", -1)):
		return {"ok": false, "err": "degree"}
	var eff: = str(stone.get("effect", ""))
	var opt = null
	for o in data().get("opts", []):
		if str(o[1]) == eff and int(o[2]) == int(stone.get("degree", 0)):
			opt = o
			break
	if opt == null:
		return {"ok": false, "err": "unknown_opt"}
	var fits: = false
	for g in opt[3]:
		if _group_ok(str(g), gear):
			fits = true
	if not fits:
		return {"ok": false, "err": "target"}
	var cap: = int(stones_cfg().get("maxBlueLines", 9))
	var s: = blue_index(blues, eff)
	if stone_kind(stone) == "counter":
		if eff == "astr":
			var ai: = blue_index(blues, "atha")
			var imm: = float(blues[ai].get("value", 0)) if ai >= 0 else 0.0
			var ast: = float(blues[s].get("value", 0)) if s >= 0 else 0.0
			if ast >= imm:
				return {"ok": false, "err": "astral_gate"}
		if s >= 0:
			if float(blues[s].get("value", 0)) >= 6.0:
				return {"ok": false, "err": "counter_cap"}
			return {"ok": true, "opt": opt, "mode": "counter"}
		if psl_full(blues, eff, cap):
			return {"ok": false, "err": "capacity"}
		return {"ok": true, "opt": opt, "mode": "counter"}
	if s >= 0:
		return {"ok": true, "opt": opt, "mode": "replace"}
	if psl_full(blues, eff, cap):
		return {"ok": false, "err": "capacity"}
	return {"ok": true, "opt": opt, "mode": "append"}


static func stone_kind(stone: Dictionary) -> String:
	if stone.get("stoneKind") != null:
		return str(stone.stoneKind)
	return str((stones_cfg().get("kind", {}) as Dictionary).get(str(stone.get("effect", "")), "stat"))

static func stone_chance(stone: Dictionary) -> int:
	if str(stone.get("type", "")) == "attrstone":
		return 100
	if str(stone.get("effect", "")) == "umdu":
		return 100
	return int((stones_cfg().get("baseChancePct", {}) as Dictionary).get(str(stone.get("effect", "")), 50))


static func eligible(bag: Array, equip: Dictionary) -> Array:
	var out: Array = []
	equip = {}
	for i in Db.EQUIP_SLOTS.size():
		var s = equip.get(Db.EQUIP_SLOTS[i])
		if s is Dictionary and (Db.is_gear(Db.def(str(s.get("itemId", "")))) or Db.is_devil(Db.def(str(s.get("itemId", ""))), str(s.get("itemId", "")))):
			out.append({"ref": {"c": "equip", "i": i}, "stack": s})
	for i in bag.size():
		var s = bag[i]
		if s is Dictionary and (Db.is_gear(Db.def(str(s.get("itemId", "")))) or Db.is_devil(Db.def(str(s.get("itemId", ""))), str(s.get("itemId", "")))):
			out.append({"ref": {"c": "bag", "i": i}, "stack": s})
	return out


static func bag_matches(bag: Array, pred: Callable) -> Array:
	var out: Array = []
	for i in bag.size():
		var s = bag[i]
		if not (s is Dictionary):
			continue
		var d: = Db.def(str(s.get("itemId", "")))
		if not d.is_empty() and pred.call(d, s):
			out.append({"i": i, "stack": s, "def": d, "id": str(s.get("itemId", ""))})
	return out

static func elixirs_for(bag: Array, gear_type: String) -> Array:
	if gear_type == "devil":
		return bag_matches(bag, func(d, _s): return str(d.get("type", "")) == "elixir" and str(d.get("appliesTo", "")) == "devil")
	return bag_matches(bag, func(d, _s): return str(d.get("type", "")) == "elixir" and str(d.get("appliesTo", "")) != "devil" and (d.get("appliesTo") == null or str(d.appliesTo) == "" or str(d.appliesTo) == gear_type))

static func powders_for(bag: Array, degree: int) -> Array:
	var must: = bool(enhance_cfg().get("powderTierMustMatchDegree", true))
	return bag_matches(bag, func(d, _s): return str(d.get("type", "")) == "powder" and ( not must or int(d.get("luckTier", 0)) == degree))

static func stones_in(bag: Array) -> Array:
	return bag_matches(bag, func(d, _s): return str(d.get("type", "")) in ["magicstone", "attrstone"])

static func qty_sum(list: Array) -> int:
	var n: = 0
	for e in list:
		n += maxi(1, int(e.stack.get("qty", 1)))
	return n




const P212_ATTR_FITS: = {"weapon": ["pa", "pastr", "ma", "maint", "hr", "critical"], "armor": ["pd", "pdstr", "md", "mdint", "er"], 
	"shield": ["pd", "pdstr", "md", "mdint", "br"], "accessory": ["par", "mar"]}

static func p212_attr_fam(stone: Dictionary) -> String:
	var code: = str(stone.get("code", ""))
	if code.begins_with("ITEM_ETC_ARCHEMY_ATTRSTONE_"):
		return code.trim_prefix("ITEM_ETC_ARCHEMY_ATTRSTONE_").left(-3).to_lower()
	return ""

static func p212_attr_check(stone: Dictionary, gear: Dictionary) -> Dictionary:
	if Db.is_devil(gear) or not Db.is_gear(gear):
		return {"ok": false, "err": "target"}
	if int(gear.get("degree", 0)) != int(stone.get("degree", -1)):
		return {"ok": false, "err": "degree"}
	var fits: Array = P212_ATTR_FITS.get(str(gear.get("type", "")), [])
	if not (p212_attr_fam(stone) in fits):
		return {"ok": false, "err": "target"}
	return {"ok": true, "mode": "attr"}





static func p389_add_immortal() -> void :
	var opts: Array = _d.get("opts", [])
	for o in opts:
		if str(o[1]) == "atha":
			return
	var astr: = {}
	for o in opts:
		if str(o[1]) == "astr":
			astr[int(o[2])] = o
	for lv in range(1, 13):
		var src = astr.get(lv)
		if not (src is Array):
			continue
		var row: Array = (src as Array).duplicate(true)
		row[0] = (46 + lv) if lv <= 6 else (187 + lv)
		row[1] = "atha"
		opts.append(row)
	_d["opts"] = opts




const P391_FAMS: = ["atha", "soli", "evbl", "evcr", "rep", "cri", "bri", "rsti", "hpmp", "rcsi", "rdii", "rsli", "rfei"]

static func p391_server_opts() -> void :
	if not FileAccess.file_exists("res://data/stone_13_families.json"):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/stone_13_families.json"))
	if not (j is Dictionary) or not (j.get("opts") is Array):
		return
	var keep: Array = []
	for o in _d.get("opts", []):
		if not (str(o[1]) in P391_FAMS):
			keep.append(o)
	for r in j.opts:
		if r is Dictionary and str(r.get("effect", "")) in P391_FAMS:
			keep.append([int(r.id), str(r.effect), int(r.level), (r.get("groups", []) as Array).duplicate()])
	_d["opts"] = keep






const PSL_SPECIAL_DEFAULT: = ["atha", "astr", "luck"]
static var psl_caps: = {}

static func psl_take(d: Dictionary) -> void :
	var c: = {}
	if d.get("maxBlueLines") != null:
		c["normal"] = int(d.maxBlueLines)
	if d.get("maxSpecialLines") != null:
		c["special"] = int(d.maxSpecialLines)
	if d.get("specialEffects") is Array:
		var e: Array = []
		for x in d.specialEffects:
			e.append(str(x))
		c["effects"] = e
	psl_caps = c

static func psl_on() -> bool:
	return int(psl_caps.get("special", 0)) > 0

static func psl_is_special(eff: String) -> bool:
	return eff in (psl_caps.get("effects", PSL_SPECIAL_DEFAULT) as Array)


static func psl_full(blues: Array, eff: String, cap: int) -> bool:
	var normal_cap: = int(psl_caps.get("normal", cap))
	if not psl_on():
		return blues.size() >= normal_cap
	var sp: = 0
	var no: = 0
	for b in blues:
		if not (b is Dictionary):
			continue
		if psl_is_special(opt_effect(b.get("id", -1))):
			sp += 1
		else:
			no += 1
	if psl_is_special(eff):
		return sp >= int(psl_caps.special)
	return no >= normal_cap
