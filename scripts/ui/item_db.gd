class_name UiItemDb
extends RefCounted













const EQUIP_SLOTS: = ["weapon", "shield", "head", "shoulder", "chest", "gloves", "pants", "boots", 
	"avatarDress", "avatarHat", "avatarAttach", "earring", "necklace", "ringL", "ringR", "avatarDevil"]
const TWO_HANDED: = ["spear", "glavie", "bow", "eu_tsword", "eu_axe", "eu_dagger", "eu_crossbow", 
	"eu_tstaff", "eu_harp", "profession_axe", "profession_pickaxe"]
const TOOL_PROFESSION: = {"profession_axe": "lumberjack", "profession_pickaxe": "miner"}


const SEAL_BY_SUFFIX: = {"bronze": ["star", "Seal of Star"], "silver": ["moon", "Seal of Moon"], "gold": ["sun", "Seal of Sun"]}
const SEAL_COLOR: = {"sun": Color("#e3261c"), "moon": Color("#ffc400"), "star": Color("#ff8a1a"), 
	"gold": Color("#e3261c"), "silver": Color("#ffc400"), "bronze": Color("#ff8a1a")}
const MMI_WEAPON: = {"sword": "Sword", "blade": "Blade", "glavie": "Glaive", "spear": "Spear", "bow": "Bow", 
	"eu_sword": "One-handed Sword", "eu_tsword": "Two-handed Sword", "eu_axe": "Dual Axe", "eu_dagger": "Dagger", 
	"eu_crossbow": "Crossbow", "eu_darkstaff": "Dark Staff", "eu_tstaff": "Two-handed Staff", "eu_staff": "Cleric Rod", "eu_harp": "Harp", 
	"profession_axe": "Axe", "profession_pickaxe": "Pickaxe"}
const MMI_PART: = {"head": "Head", "shoulder": "Shoulder", "chest": "Chest", "pants": "Legs", "gloves": "Hands", "boots": "Foot", 
	"earring": "Earring", "necklace": "Necklace", "ring": "Ring"}
const MMI_CLASS: = {"heavy": "Armor", "light": "Protector", "clothes": "Garment"}
const MMI_BLUE: = {"str": "Strength {n} increase", "int": "Intelligence {n} increase", "hp": "HP {n} increase", "mp": "MP {n} increase", 
	"duru": "Durability {n}% increase", "dura": "Durability {n}% decrease", "hr": "Attack rate {n}% increase", "er": "Parry rate {n}% increase", 
	"luck": "Lucky ({n} Time/times)", "astr": "Astral ({n} Time/times)", "ape": "Preservation {n} increase", 
	"atha": "Immortal ({n} Time/times)", "soli": "Steady ({n} Time/times)", 


	"evbl": "Block parry ratio {n}% increase", "evcr": "Critical parry ratio {n}% increase", 
	"rep": "Available Repair Limit ({n} Time/times)", "cri": "Critical {n}% increase", "bri": "Block ratio {n}% increase", 
	"rsti": "Stun resistance {n}% increase", "hpmp": "HP/MP recovery rate {n}% increase", "rcsi": "Combustion resistance {n}% increase", 
	"rdii": "Disease resistance {n}% increase", "rsli": "Sleep resistance {n}% increase", "rfei": "Fear resistance {n}% increase", 
	"fz": "Frostbite resistance {n}% increase", "es": "Electric shock resistance {n}% increase", "bu": "Burn resistance {n}% increase", 
	"ps": "Poison resistance {n}% increase", "zb": "Zombie resistance {n}% increase", 

	"umdu": "Damage to unique monsters {n}% increase", 
	"stra": "Strength {n} increase", "inta": "Intelligence {n} increase", "hra": "Attack rate {n}% increase", 
	"era": "Parry rate {n}% increase", "hpa": "HP {n} increase", "mpa": "MP {n} increase", 
	"drua": "Damage {n}% increase", "dara": "Damage absorption {n}% increase", 
	"mdia": "Ignore monster defense {n}% probability", "hprg": "HP recovery {n}% increase", 
	"mprg": "MP recovery {n}% increase", "luca": "Luck {n} increase", "strv": "Strength {n} increase", 
	"intv": "Intelligence {n} increase"}

const ROLL_GROUPS: = {
	"weapon": [["durability"], ["physReinforceMinPct", "physReinforceMaxPct"], ["magReinforceMinPct", "magReinforceMaxPct"], ["attackRate"], ["physAtkMin", "physAtkMax"], ["magAtkMin", "magAtkMax"], ["critRating"]], 
	"armor": [["durability"], ["physReinforcePct"], ["magReinforcePct"], ["physDef"], ["magDef"], ["parryRatio"]], 
	"shield": [["durability"], ["physReinforcePct"], ["magReinforcePct"], ["blockRatio"], ["physDef"], ["magDef"]], 
	"accessory": [["physAbsorb"], ["magAbsorb"]]}
const INT_STATS: = ["durability", "attackRate", "critRating", "blockRatio", "parryRatio"]
const FLAT_BY_EFFECT: = {"str": "strFlat", "int": "intFlat", "hp": "hpFlat", "mp": "mpFlat"}

const QUICK_GROUPS: = ["hp", "mp", "vigor", "pill", "purification", "speed"]

static var _items: = {}
static var _magic: = {}
static var max_plus: = 10
static var _tex: = {}

static func _load() -> void :
	if not _items.is_empty():
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/item_defs.json"))
	if j is Dictionary:
		_items = j.get("items", {})
		_magic = j.get("magic", {})
		max_plus = int(j.get("maxPlus", 10))
		p183_merge()
		p212_alch_merge()
		p208_merge_beta()
		p391_merge_stones()
		p_d8_sell_flat()
		p_kit_desc()

static func def(item_id) -> Dictionary:
	_load()
	if item_id == null:
		return {}
	var hit = _items.get(str(item_id))
	if P_ADV.has(str(item_id)) and not (hit is Dictionary and bool(hit.get("p_adv", false))):
		hit = p_adv_def(str(item_id))
	if hit == null and load("res://scripts/kit/kit_p9h323.gd").is_gold(str(item_id)):
		hit = load("res://scripts/kit/kit_p9h323.gd").gold_def(str(item_id))
		_items[str(item_id)] = hit
	if hit == null and str(item_id).begins_with("gift_"):
		return p288_gift_def(str(item_id))
	if hit == null and abyss_alias(str(item_id)) != "":
		return _items.get(abyss_alias(str(item_id)), {})
	if hit == null:
		return _p23w_guess(str(item_id))
	return hit

static func is_gear(d: Dictionary) -> bool:
	var t: = str(d.get("type", ""))
	return t == "weapon" or t == "shield" or t == "armor" or t == "accessory"

static func is_equippable(d: Dictionary) -> bool:
	return is_gear(d) or str(d.get("type", "")) == "avatar" or str(d.get("type", "")) == "ammo"

static func is_avatar(item_id: String, d: Dictionary) -> bool:
	return str(d.get("type", "")) == "avatar" or item_id.begins_with("avatar_")


static func item_type(item_id: String, stack: Dictionary) -> String:
	var d: = def(item_id)
	if d.has("type"):
		return str(d.type)
	if stack.get("type") != null:
		return str(stack.type)
	var rx: = RegEx.new()
	for pair in [["^hp_potion_|^mp_potion_|^vigor_|^universal_potion_|^potion_", "consumable"], ["^pet_.+_scroll$", "petScroll"], 
			["^horse_|^mount_", "mount"], ["_flute$", "growthPetFlute"], ["petConsumable|hgp_|pet_hp_|_grain$", "petConsumable"], 
			["^profession_pickaxe$", "weapon"], ["^avatar_", "avatar"]]:
		rx.compile(pair[0])
		if rx.search(item_id):
			return pair[1]
	return ""


static func icon_name(item_id: String, gender: = "male") -> String:
	var d: = def(item_id)
	var n: = ""


	if d.has("iconM") or d.has("iconF"):
		var pick = d.get("iconF") if gender == "female" else d.get("iconM")
		if pick == null or str(pick) == "" or str(pick) == "<null>":
			pick = d.get("icon")
		n = "" if pick == null else str(pick)
	else:
		var ic = d.get("icon")
		n = "" if ic == null else str(ic)
	if n == "<null>":
		n = ""
	if n == "" and d.get("giftOf") != null:
		return icon_name(str(d.giftOf), gender)
	return n if n != "" else item_id

static func icon_tex(item_id: String, gender: = "male") -> Texture2D:
	var n: = icon_name(item_id, gender)
	if _tex.has(n):
		return _tex[n]
	var p: = "res://assets/icons/%s.png" % n
	var t: Texture2D = null
	if load("res://scripts/ui/hd_ui.gd").icon_exists(n):
		t = load("res://scripts/ui/hd_ui.gd").icon(n)
	if t == null and FileAccess.file_exists(p):
		var img: = Image.load_from_file(ProjectSettings.globalize_path(p))
		if img:
			t = ImageTexture.create_from_image(img)
	if t == null:
		print("icon missing: %s" % n)
	_tex[n] = t
	return t


static func art(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = load("res://scripts/ui/hd_ui.gd").file(path)
	if t != null:
		pass
	elif ResourceLoader.exists(path):
		t = load(path)
	elif FileAccess.file_exists(path):
		var img: = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img:
			t = ImageTexture.create_from_image(img)
	_tex[path] = t
	return t


static func seal(item_id: String) -> Array:
	for suf in SEAL_BY_SUFFIX:
		if item_id.ends_with("_" + suf):
			return SEAL_BY_SUFFIX[suf]
	return []


static func cell_seal(item_id: String) -> String:
	var d: = def(item_id)
	return str(d.get("seal", "")) if d.get("seal") != null else ""

static func ordinal(n: int) -> String:
	return "1st" if n == 1 else "2nd" if n == 2 else "3rd" if n == 3 else "%dth" % n

static func kind(d: Dictionary, item_id: String) -> String:
	if d.is_empty():
		return ""
	if d.get("kindLabel") != null:
		return str(d.kindLabel)
	var t: = str(d.get("type", ""))
	match t:
		"weapon":
			var wt: = str(d.get("weaponType", ""))
			return "Weapon - %s" % MMI_WEAPON.get(wt, wt)
		"shield":
			return "Shield"
		"armor":
			var cls: = "Armor"
			for c in ["heavy", "light", "clothes"]:
				if item_id.contains(c):
					cls = MMI_CLASS[c]
					break
			var sl: = str(d.get("slot", ""))
			return "%s - %s" % [cls, MMI_PART.get(sl, sl)]
		"accessory":
			var sl2: = str(d.get("slot", ""))
			return "Accessory - %s" % MMI_PART.get(sl2, sl2)
		"avatar":
			var s: = str(d.get("slot", ""))
			return "Avatar - %s" % ("Hat" if s == "avatarHat" else "Attachment" if s == "avatarAttach" else "Dress")
		"elixir":
			return "Elixir%s" % ((" - for %s" % d.appliesTo) if d.get("appliesTo") else "")
		"powder":
			return "Lucky Powder%s" % ((" - %s degree" % ordinal(int(d.luckTier))) if d.get("luckTier") else "")
		"magicstone":
			return "Magic Stone - %s degree" % ordinal(int(d.get("degree", 0)))
		"consumable":
			return "Consumable"
	return t.substr(0, 1).to_upper() + t.substr(1) if t != "" else ""


static func _roll(variance: float, group: int) -> int:
	return int(fmod(floor(variance / pow(2.0, group * 5)), 32.0))

static func _pct(e: float, t: float) -> float:
	return e if t == 0.0 else maxf(1.0, e + float(int(e * t / 100.0)))

static func stats(d: Dictionary, variance: float, plus: int, blues: Array) -> Dictionary:
	_load()
	var a: = {}
	var groups: Array = ROLL_GROUPS.get(str(d.get("type", "")), [])
	var rr: Dictionary = d.get("rollRanges", {}) if d.get("rollRanges") is Dictionary else {}
	var pp: Dictionary = d.get("perPlus", {}) if d.get("perPlus") is Dictionary else {}
	for gi in groups.size():
		var f: = _roll(variance, gi) / 31.0
		if variance > 0.0:
			for key in groups[gi]:
				var r0 = rr.get(key)
				a["_pct_" + str(key)] = 100 if (r0 is Array and r0.size() >= 2 and float(r0[0]) == float(r0[1])) else int(f * 100.0)
		for key in groups[gi]:
			var r = rr.get(key)
			if not (r is Array) or r.size() < 2:
				continue
			var c: = float(r[0]) + (float(r[1]) - float(r[0])) * f
			var l: = float(pp.get(key, 0.0))
			if key in INT_STATS:
				a[key] = float(int(c + float(int(l * plus))))
			elif key in P_ATK_KEYS:
				a[key] = c + float(int(l * plus))
			else:
				a[key] = c + l * plus

	var dur_pct: = 0.0
	var hr_pct: = 0.0
	var er_pct: = 0.0
	for b in blues:
		if not (b is Dictionary):
			continue
		var opt = _magic.get(str(int(b.get("id", -1))))
		if not (opt is Array):
			continue
		var eff: = str(opt[0])
		var v: = float(b.get("value", 0))
		if FLAT_BY_EFFECT.has(eff):
			a[FLAT_BY_EFFECT[eff]] = float(a.get(FLAT_BY_EFFECT[eff], 0.0)) + v
		elif eff == "duru":
			dur_pct += v
		elif eff == "dura":
			dur_pct -= v
		elif eff == "hr":
			hr_pct += v
		elif eff == "er":
			er_pct += v
	if a.has("durability"):
		a.durability = _pct(a.durability, dur_pct)
	if a.has("attackRate"):
		a.attackRate = _pct(a.attackRate, hr_pct)
	if a.has("parryRatio"):
		a.parryRatio = _pct(a.parryRatio, er_pct)
	return a

static func fix(n: float) -> String:
	if is_equal_approx(n, round(n)):
		return str(int(round(n)))
	return "%.1f" % (round(n * 10.0) / 10.0)

static func num(n: float) -> String:
	var v: = int(round(n))
	var neg: = v < 0
	var s: = str(absi(v))
	var out: = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + s + out


static func stat_rows(d: Dictionary, s: Dictionary) -> Array:
	var out: Array = []
	if s.is_empty() or d.is_empty():
		return out
	var rr: Dictionary = d.get("rollRanges", {}) if d.get("rollRanges") is Dictionary else {}
	var has: = func(key: String) -> bool:
		var r = rr.get(key)
		return r is Array and r.size() >= 2 and (float(r[0]) != 0.0 or float(r[1]) != 0.0)
	var rng: = func(a, b, pct: bool) -> String:
		return "%s%s ~ %s%s" % [fix(float(a)), "%" if pct else "", fix(float(b)), "%" if pct else ""]
	if has.call("physAtkMin"): out.append(["phyAtk", "Phy. atk. pow.", rng.call(s.get("physAtkMin", 0), s.get("physAtkMax", 0), false)])
	if has.call("magAtkMin"): out.append(["magAtk", "Mag. atk. pow.", rng.call(s.get("magAtkMin", 0), s.get("magAtkMax", 0), false)])
	if has.call("physDef"): out.append(["phyDef", "Phy. def. pow.", fix(float(s.get("physDef", 0)))])
	if has.call("magDef"): out.append(["magDef", "Mag. def. pow.", fix(float(s.get("magDef", 0)))])
	if has.call("attackRate"): out.append(["hr", "Attack rate", fix(float(s.get("attackRate", 0)))])
	if has.call("parryRatio"): out.append(["er", "Parry ratio", fix(float(s.get("parryRatio", 0)))])
	if has.call("blockRatio"): out.append(["blk", "Blocking ratio", "%s%%" % fix(float(s.get("blockRatio", 0)))])
	if has.call("critRating"): out.append(["cri", "Critical", fix(float(s.get("critRating", 0)))])
	if has.call("physReinforceMinPct"): out.append(["phyRein", "Phy. reinforce", rng.call(s.get("physReinforceMinPct", 0), s.get("physReinforceMaxPct", 0), true)])
	elif has.call("physReinforcePct"): out.append(["phyRein", "Phy. reinforce", "%s%%" % fix(float(s.get("physReinforcePct", 0)))])
	if has.call("magReinforceMinPct"): out.append(["magRein", "Mag. reinforce", rng.call(s.get("magReinforceMinPct", 0), s.get("magReinforceMaxPct", 0), true)])
	elif has.call("magReinforcePct"): out.append(["magRein", "Mag. reinforce", "%s%%" % fix(float(s.get("magReinforcePct", 0)))])
	if has.call("physAbsorb"): out.append(["phyAbs", "Phy. absorption", fix(float(s.get("physAbsorb", 0)))])
	if has.call("magAbsorb"): out.append(["magAbs", "Mag. absorption", fix(float(s.get("magAbsorb", 0)))])

	for row in out:
		var pk: = str(P212_WHITE_PCT.get(str(row[0]), ""))
		if str(row[0]) == "phyRein":
			pk = "physReinforceMinPct" if s.has("_pct_physReinforceMinPct") else "physReinforcePct"
		elif str(row[0]) == "magRein":
			pk = "magReinforceMinPct" if s.has("_pct_magReinforceMinPct") else "magReinforcePct"
		if pk != "" and s.has("_pct_" + pk):
			row[2] = "%s (%d%%)" % [str(row[2]), int(s["_pct_" + pk])]
	return out

static func blue_lines(stack: Dictionary) -> Array:
	_load()
	var out: Array = []
	var bl = stack.get("blues", [])
	if not (bl is Array):
		return out
	var sums: = {}
	var order: Array = []
	var p393_rng: = {}
	for b in bl:
		if not (b is Dictionary):
			continue
		var opt = _magic.get(str(int(b.get("id", -1))))
		var eff: = str(opt[0]) if opt is Array else ""
		var nm: = str(opt[1]) if opt is Array else ""
		var tpl: = str(MMI_BLUE.get(eff, ""))
		if eff == "dura" and not nm.contains("DEC"):
			tpl = MMI_BLUE.duru
		var p393_key: = "duru" if eff == "dura" and not nm.contains("DEC") else eff
		var p393_tpl: = str(P393_LINE.get(p393_key, ""))
		if p393_tpl != "":
			tpl = p393_tpl
		if tpl == "":
			var t: = nm.trim_prefix("MATTR_").trim_suffix("_SET").replace("_", " ").to_lower() if opt is Array else "option %d" % int(b.get("id", 0))
			tpl = t.substr(0, 1).to_upper() + t.substr(1) + " +{n}"
		if not sums.has(tpl):
			order.append(tpl)
			sums[tpl] = 0.0
		sums[tpl] = float(sums[tpl]) + float(b.get("value", 0))
		if p393_tpl != "":
			p393_rng[tpl] = p393_range(int(b.get("id", -1)))
			continue
		var mx: = p208_blue_max(int(b.get("id", -1)))
		var have: = float(p208_maxs.get(tpl, 0.0))
		p208_maxs[tpl] = have + mx if mx > 0.0 and have >= 0.0 else -1.0
	for tpl in order:
		if p393_rng.has(tpl):
			out.append(p393_text(str(tpl), float(sums[tpl]), p393_rng[tpl]))
			continue
		var line: = str(tpl).replace("{n}", fix(float(sums[tpl])))
		var mxs: = float(p208_maxs.get(tpl, -1.0))
		if mxs > 0.0:
			line += " (%d%%)" % int(round(absf(float(sums[tpl])) / mxs * 100.0))
		out.append(line)
	p208_maxs.clear()
	return out


static func sig(s) -> String:
	if not (s is Dictionary):
		return ""
	return "%s|%d|%d|%s" % [str(s.get("itemId", "")), int(s.get("plus", 0)), int(s.get("variance", 0)), JSON.stringify(s.get("blues", []))]



static func view(ref: Dictionary, stack: Dictionary, me: Dictionary) -> Dictionary:
	var item_id: = str(stack.get("itemId", ""))
	var d: = def(item_id)
	var type: = str(d.get("type", "")) if d.has("type") else item_type(item_id, stack)
	var avatar: = type == "avatar" or item_id.begins_with("avatar_")
	var plus: = 0 if avatar and not is_devil(d, item_id) else int(stack.get("plus", 0))
	var gear: = is_gear(d)
	var st: = stats(d, float(stack.get("variance", 0)), plus + p_adv_active(stack), stack.get("blues", []) if stack.get("blues") is Array else []) if gear and d.has("rollRanges") else {}
	var sl: = seal(item_id)
	var req: = int(d.get("reqLevel", 0))
	var race: = str(d.get("race", "")) if d.get("race") != null else ""
	var blues: Array = stack.get("blues", []) if stack.get("blues") is Array else []
	return {
		"ref": ref, "stack": stack, "def": d, "type": type, "gear": gear, "avatar": avatar, "plus": plus, 
		"adv": p_adv_active(stack), "shownPlus": plus + p_adv_active(stack), "advLeftMs": p_adv_left_ms(stack), 
		"durPct": st.get("_pct_durability"), 
		"itemId": item_id, "sig": sig(stack), "name": p183_name(d, str(me.get("gender", "")), item_id), 
		"kind": kind(d, item_id), "seal": sl, "degree": int(d.get("degree", 0)), "race": race, 
		"reqLevel": req, "reqOk": req <= 0 or int(me.get("level", 0)) >= req, 
		"reqMasteryText": str(p18l_mastery(d, me.get("levels")).get("text", "")), 
		"reqMasteryOk": bool(p18l_mastery(d, me.get("levels")).get("ok", false)), 
		"raceOk": race == "" or str(me.get("race", "")) == "" or str(me.get("race", "")) == race, 
		"qty": maxi(1, int(stack.get("qty", 1))), 
		"dur": stack.get("dur"), "maxDur": stack.get("maxDur"), 
		"rows": stat_rows(d, st), "blues": blue_lines(stack), 
		"sellPrice": 0 if p189_no_npc_sell(item_id) else maxi(0, int(d.get("sellPrice", 0))), 
		"stackMax": maxi(1, int(d.get("stackMax", 1))), 
		"valuable": not sl.is_empty() or plus >= 5 or not blues.is_empty() or (int(d.get("degree", 0)) >= 7 and gear), 
	}

const P18L_MASTERY: = {"warrior": "Warrior", "rogue": "Rogue", "cleric": "Cleric", "wizard": "Wizard", "warlock": "Warlock", "bard": "Bard"}

static func p18l_levels(s: Dictionary) -> Dictionary:
	var lv: = {}
	for m in s.get("masteries", []):
		if m is Dictionary:
			lv[str(m.get("masteryId", ""))] = int(m.get("level", 0))
	return lv

static func p18l_mastery(d: Dictionary, levels) -> Dictionary:
	var rm = d.get("reqMastery")
	if not (rm is Array) or rm.is_empty():
		return {}
	var lv: Dictionary = levels if levels is Dictionary else {}
	var text: = "Requires: "
	var first: = true
	var ok: = false
	for m in rm:
		if not (m is Dictionary):
			continue
		var id: = str(m.get("mastery", ""))
		var need: = int(m.get("level", 1))
		if not first:
			text += " or "
		first = false
		text += "%s Lv %d" % [str(P18L_MASTERY.get(id, id.capitalize())), need]
		if int(lv.get(id, 0)) >= need:
			ok = true
	if first:
		return {}
	return {"text": text, "ok": ok}






static var _p208_rare: = {}

static func p18l_glow(ci: CanvasItem, r: Rect2, item_id: String) -> bool:
	if seal(item_id).is_empty():
		return false
	var hd: = r.size.x > 40.0
	var key: = "hd" if hd else "x1"
	if not _p208_rare.has(key):
		var path: = "res://assets/ui/fx/icon_edge_rare_hd2x.png" if hd else "res://assets/ui/fx/icon_edge_rare.png"
		_p208_rare[key] = load(path) if ResourceLoader.exists(path) else null
	var t: Texture2D = _p208_rare[key]
	if t == null:
		return false
	var start: = absi(int(r.position.x * 7.0 + r.position.y * 13.0)) % 32
	var f: = (start + int(Time.get_ticks_msec() / 40)) % 32
	var cell: = t.get_size() / Vector2(8, 4)
	ci.draw_texture_rect_region(t, r, Rect2(Vector2(f % 8, f / 8) * cell, cell))
	return true




static var _p23w_seen: = {}

static func _p23w_guess(id: String) -> Dictionary:
	if not _p23w_seen.has(id):
		_p23w_seen[id] = true
		print("JOBSRO item unknown %s" % id)
	var rx: = RegEx.create_from_string("^magicstone_([a-z]+)_([0-9]+)$")
	var m: = rx.search(id)
	if m == null:
		return {}
	var eff: = m.get_string(1)
	for k in _magic:
		var o = _magic[k]
		if o is Array and str(o[0]) == eff:
			var t: = str(o[1]).trim_prefix("MATTR_").replace("_", " ").to_lower()
			var dd: = {"name": "Magic Stone (%s) (D%s)" % [t.substr(0, 1).to_upper() + t.substr(1), m.get_string(2)], "type": "magicstone", 
				"reqLevel": 1, "degree": int(m.get_string(2)), "stackMax": 10000, "effect": eff, "icon": "magicstone_" + eff}
			if P188_STONE_NAME.has(eff):
				dd.name = "Magic Stone of %s (D%s)" % [P188_STONE_NAME[eff], m.get_string(2)]
			_items[id] = dd
			return dd
	return {}


static func is_devil(d: Dictionary, item_id: = "") -> bool:
	return str(d.get("slot", "")) == "avatarDevil" or item_id.begins_with("devil_spirit_m") or item_id.begins_with("devil_spirit_w")





static func p183_merge() -> void :
	var p: = "res://data/item_texts.json"
	var j = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
	if not (j is Dictionary) or not (j.get("items") is Dictionary):
		return
	for id in j.items:
		var t = j.items[id]
		if _items.get(id) is Dictionary and t is Dictionary and str(t.get("name", "")) != "":
			if str(id).begins_with("avatar_"):
				t = (t as Dictionary).duplicate()
				t["name"] = str(t.name).trim_suffix(" (M)").trim_suffix(" (F)")
				t.erase("nameF")
			if str(id).begins_with("devil_spirit_") or str(id).begins_with("gift_devil_spirit_"):
				t = (t as Dictionary).duplicate()
				t["name"] = "Devil's Spirit Awaken Extension" if str(id).ends_with("extension") else "Devil's Spirit"
				t.erase("nameF")
				if str(id).ends_with("extension"):
					t["desc"] = ["Extends the awaken period of the worn Devil's Spirit."]
			_items[id]["name"] = str(t.name)
			_items[id]["p183"] = t

static func p183_name(d: Dictionary, gender: String, fallback: = "") -> String:
	var t = d.get("p183")
	if t is Dictionary and gender.begins_with("f") and str(t.get("nameF", "")) != "":
		return str(t.nameF)
	return str(d.get("name", fallback))

static func p183_desc(d: Dictionary, gender: String, plus: = 0) -> Array:
	var t = d.get("p183")
	if not (t is Dictionary):
		return []
	var out: Array = (t.get("descF") if gender.begins_with("f") and t.get("descF") is Array else t.get("desc", [])).duplicate()
	if plus >= 3 and t.get("descAtPlus3") is Array:
		out.append_array(t.descAtPlus3)
	if plus >= 6 and t.get("descAtPlus6") is Array:
		out.append_array(t.descAtPlus6)
	return out


const P188_STONE_NAME: = {"atha": "Immortal"}



static func p189_no_npc_sell(item_id: String) -> bool:
	return RegEx.create_from_string("^magicstone_(astr|atha|luck|soli)_[0-9]+$").search(item_id) != null




static var p208_maxs: = {}
static var _p208_blue_max: = {}

static func p208_blue_max(id: int) -> float:
	if _p208_blue_max.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/blue_max.json")) if FileAccess.file_exists("res://data/blue_max.json") else null
		_p208_blue_max = j.get("max") if j is Dictionary and j.get("max") is Dictionary else {"_": 0}
	var v = _p208_blue_max.get(str(id))
	return float(v) if v != null and str(v).is_valid_float() else 0.0




static func p208_merge_beta() -> void :
	if not FileAccess.file_exists("res://data/beta_items.json"):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/beta_items.json"))
	if not (j is Dictionary) or not (j.get("items") is Dictionary):
		return
	for id in j.items:
		if not _items.has(id):
			_items[id] = j.items[id]
	if j.get("aliases") is Dictionary:
		for sid in j.aliases:
			var bid: = str(j.aliases[sid])
			if not _items.has(str(sid)) and _items.has(bid):
				_items[str(sid)] = _items[bid]
	for id in _items:
		if str(id).begins_with("magicstone_atha_") and _items[id] is Dictionary:
			var dd: Dictionary = _items[id]
			if dd.get("effect") == null:
				dd["effect"] = "atha"
			if dd.get("stoneKind") == null:
				dd["stoneKind"] = "counter"


const P212_WHITE_PCT: = {"phyAtk": "physAtkMin", "magAtk": "magAtkMin", "phyDef": "physDef", "magDef": "magDef", 
	"hr": "attackRate", "er": "parryRatio", "blk": "blockRatio", "cri": "critRating", "phyAbs": "physAbsorb", "magAbs": "magAbsorb"}





static func p212_alch_merge() -> void :
	var p: = "res://data/alchemy_items.json"
	var j = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
	if not (j is Dictionary) or not (j.get("items") is Dictionary):
		return
	for id in j.items:
		var e = j.items[id]
		if not (e is Dictionary) or str(e.get("name", "")) == "":
			continue
		var desc: Array = e.get("desc", []) if e.get("desc") is Array else []
		if _items.get(id) is Dictionary:
			_items[id]["name"] = str(e.name)
			var t = _items[id].get("p183")
			if not (t is Dictionary):
				t = {}
			t = (t as Dictionary).duplicate()
			t["name"] = str(e.name)
			if not desc.is_empty() or not (t.get("desc") is Array):
				t["desc"] = desc
			_items[id]["p183"] = t
		elif not bool(e.get("existing", false)):
			_items[id] = {"name": str(e.name), "type": str(e.get("type", "alchemy")), "reqLevel": 1, "degree": int(e.get("degree", 0)), 
				"stackMax": maxi(1, int(e.get("stackMax", 1))), "sellPrice": int(e.get("sellPrice", 0)), "icon": str(e.get("icon", "")), 
				"p183": {"name": str(e.name), "desc": desc}, "code": str(e.get("code", "")), "kindLabel": p212_alch_label(str(e.get("category", "")))}
			var code: = str(e.get("code", ""))
			if code.begins_with("ITEM_ETC_ARCHEMY_ATTRSTONE_") and code.substr(code.length() - 2).is_valid_int():

				var fam: = code.trim_prefix("ITEM_ETC_ARCHEMY_ATTRSTONE_").left(-3).to_lower()
				var mid: = "attrstone_%s_%d" % [fam, int(code.substr(code.length() - 2))]
				if not _items.has(mid):
					var md: Dictionary = (_items[id] as Dictionary).duplicate(true)
					md["type"] = "attrstone"
					md["stackMax"] = 10000
					md["kindLabel"] = "Attribute Stone"
					_items[mid] = md


static func p212_alch_label(cat: String) -> String:
	var c: = cat.get_slice("(", 0).strip_edges()
	var out: PackedStringArray = []
	for w in c.split(" ", false):
		out.append(w.substr(0, 1).to_upper() + w.substr(1))
	return " ".join(out) if not out.is_empty() else "Alchemy"





static func p212_cannot(item_id: String) -> bool:
	if item_id == "":
		return false
	var d: = def(item_id)
	if d.is_empty():
		return false
	var ur = UiRoot.instance
	var inv = ur.get("inventory") if ur != null else null
	var me = inv.get("me") if inv != null else null
	if not (me is Dictionary):
		return false
	var lv: = int(me.get("level", 0))
	var req: = int(d.get("reqLevel", 0))
	if lv > 0 and req > lv:
		return true
	var race: = str(d.get("race", "")) if d.get("race") != null else ""
	var my_race: = str(me.get("race", ""))
	if race != "" and my_race != "" and race != my_race:
		return true
	var g: = str(d.get("gender", "")) if d.get("gender") != null else ""
	var my_g: = str(me.get("gender", ""))
	if g != "" and my_g != "" and not my_g.begins_with(g.left(1)):
		return true
	var mr: = p18l_mastery(d, me.get("levels"))
	if not mr.is_empty() and not bool(mr.get("ok", true)):
		return true
	return p212_armor_mix(d, item_id, inv.get("equip"))

static func p212_red(ci: CanvasItem, r: Rect2, item_id: String) -> void :
	if p212_cannot(item_id):
		ci.draw_rect(r, Color(0.85, 0.04, 0.04, 0.4))





static func p212_armor_class(item_id: String, d: Dictionary) -> String:
	if str(d.get("type", "")) != "armor":
		return ""
	var id: = item_id.trim_prefix("eu_")
	for c in ["clothes", "light", "heavy"]:
		if id.begins_with(c):
			return c
	return ""

static func p212_armor_mix(d: Dictionary, item_id: String, equip) -> bool:
	var cls: = p212_armor_class(item_id, d)
	if cls == "" or not (equip is Dictionary):
		return false


	var my_slot: = str(d.get("slot", ""))
	var first: = ""
	var n: = 0
	var only_slot: = ""
	for s in ["head", "chest", "shoulder", "gloves", "pants", "boots"]:
		var st = equip.get(s)
		if not (st is Dictionary):
			continue
		var wid: = str(st.get("itemId", ""))
		var wc: = p212_armor_class(wid, def(wid))
		if wc == "":
			continue
		n += 1
		only_slot = s
		if first == "":
			first = wc
	if first == "" or (n == 1 and only_slot == my_slot):
		return false
	return first != cls and (first == "clothes" or cls == "clothes")




static func p288_gift(stack) -> bool:
	if not (stack is Dictionary):
		return false
	return str(stack.get("itemId", "")).begins_with("gift_")



const P288_GIFT_OF: = {
	"gift_avatar_halloween_dress": "avatar_halloween_dress", "gift_avatar_halloween_hat": "avatar_halloween_hat", 
	"gift_avatar_halloween_attach": "avatar_halloween_attach", "gift_premium_28d": "premium_28d", 
	"gift_devil_spirit_m_premium": "devil_spirit_m_premium", "gift_devil_spirit_w_premium": "devil_spirit_w_premium", 
	"gift_speed_105": "speed_105", "gift_magicstone_atha_8": "magicstone_atha_8", "gift_magicstone_astr_8": "magicstone_astr_8", 
	"gift_pet_wolf_white_flute": "pet_wolf_white_flute", "gift_hp_potion_05": "hp_potion_05", "gift_mp_potion_05": "mp_potion_05", 
	"gift_vigor_potion_05": "vigor_potion_05", "gift_pill_universal_05": "pill_universal_05", 
	"gift_speed_100_3d": "item_mall_move_speed_up_100", "gift_pet_monkey_scroll": "pet_monkey_scroll", 
}
static var p288_learned: = {}

static func p288_base(id: String) -> String:
	if p288_learned.get(id) is Dictionary and str(p288_learned[id].get("base", "")) != "":
		return str(p288_learned[id].base)
	return str(P288_GIFT_OF.get(id, id.trim_prefix("gift_")))

static func p288_gift_def(id: String) -> Dictionary:
	var base: = p288_base(id)
	var b: Dictionary = def(base).duplicate(true) if base != id else {}
	if b.is_empty():
		return _p23w_guess(id)
	var nm: = str(p288_learned.get(id, {}).get("name", "")) if p288_learned.get(id) is Dictionary else ""
	b.name = nm if nm != "" else str(b.get("name", base)) + " (Gift)"
	if base.begins_with("devil_spirit_") or id.begins_with("gift_devil_spirit_"):
		b.name = p_no_time(str(b.name))
		b.erase("durationDays")
	b.gift = true
	b.giftOf = base
	b.sellPrice = 0
	_items[id] = b
	return b

static func p288_learn(id: String, base, nm) -> void :
	if not id.begins_with("gift_"):
		return
	var e: = {"base": str(base) if base != null else "", "name": str(nm) if nm != null else ""}
	p288_learned[id] = e
	_load()
	_items.erase(id)
	var C = load("res://scripts/character.gd")
	if C != null and C.has_method("p288_alias"):
		C.p288_alias(id, p288_base(id))





static func p389_effect(id) -> String:
	_load()
	var opt = _magic.get(str(int(id)))
	return str(opt[0]) if opt is Array else ""






static func p391_merge_stones() -> void :
	if not FileAccess.file_exists("res://data/stone_13_families.json"):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/stone_13_families.json"))
	if not (j is Dictionary) or not (j.get("items") is Array):
		return
	for r in j.items:
		if not (r is Dictionary) or r.get("id") == null:
			continue
		var id: = str(r.id)
		var d: Dictionary = (_items.get(id) as Dictionary).duplicate() if _items.get(id) is Dictionary else {}
		for k in ["name", "type", "degree", "effect", "stoneKind", "icon", "sellPrice", "baseChancePct"]:
			if r.get(k) != null:
				d[k] = r[k]
		if r.get("npcSell") == false:
			d["npcSell"] = false
		if not d.has("stackMax"):
			d["stackMax"] = 10000
		_items[id] = d
	for g in ["atha", "astr"]:
		var gid: = "gift_magicstone_%s_8" % g
		var src: = "magicstone_%s_8" % g
		if _items.has(src):
			var gd: Dictionary = (_items.get(gid) as Dictionary).duplicate() if _items.get(gid) is Dictionary else {}
			for k in ["type", "degree", "effect", "stoneKind", "icon"]:
				if (_items[src] as Dictionary).get(k) != null and gd.get(k) == null:
					gd[k] = _items[src][k]
			if gd.get("name") == null:
				gd["name"] = _items[src].get("name")
			_items[gid] = gd




const P393_LINE: = {
	"evbl": "Blocking rate {n} (+{p}%)", "evcr": "Parry Critical Attack {n} (+{p}%)", 
	"rep": "Available Number of Repair ({r}Time/times)", "cri": "Critical {n} Increase (+{p}%)", 
	"bri": "Blocking rate {n} Increase (+{p}%)", "hpmp": "HP recovery/MP recovery {n}% Increase (+{p}%)", 
	"rsti": "StunProbability {n}% Reduce (+{p}%)", "rcsi": "CombustionProbability {n}% Reduce (+{p}%)", 
	"rdii": "DiseaseProbability {n}% Reduce (+{p}%)", "rsli": "SleepProbability {n}% Reduce (+{p}%)", 
	"rfei": "FearProbability {n}% Reduce (+{p}%)", 
	"atha": "Immortal({n}Time/times)", "soli": "Steady({n}Time/times)", "luck": "Lucky({n}Time/times)", 
	"astr": "Astral {n} Time/times", 

	"str": "Str {n} Increase (+{p}%)", "int": "Int {n} Increase (+{p}%)", "hr": "Attack rate {n}% Increase (+{p}%)", 
	"duru": "Durability {n}% Increase (+{p}%)", "dura": "Maximum durability {n}% Reduce"}
static var _p393_range: = {}

static func p393_range(id: int) -> Array:
	if _p393_range.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/blue_range.json")) if FileAccess.file_exists("res://data/blue_range.json") else null
		_p393_range = j.get("range") if j is Dictionary and j.get("range") is Dictionary else {"_": 0}
	var r = _p393_range.get(str(id))
	return r if r is Array and r.size() == 2 else []

static func p393_text(tpl: String, v: float, rng) -> String:
	var n: = int(v)
	var line: = tpl.replace("{n}", str(n)).replace("{r}", str(maxi(n - 1, 0)))
	if line.contains("{p}"):
		var p: = 0
		if rng is Array and rng.size() == 2 and float(rng[1]) > float(rng[0]):
			p = maxi(int((v - float(rng[0])) / (float(rng[1]) - float(rng[0])) * 100.0), 0)
		line = line.replace("{p}", str(p))
	return line




static func abyss_alias(id: String) -> String:
	var l: = id.to_lower()
	if not l.contains("abyss") or l.begins_with("avatar_abyss_king_"):
		return ""
	if l.contains("dress"):
		return "avatar_abyss_king_dress"
	if l.contains("crown") or l.contains("hat") or l.contains("head"):
		return "avatar_abyss_king_hat"
	if l.contains("halo") or l.contains("attach") or l.contains("acc") or l.contains("back"):
		return "avatar_abyss_king_attach"
	return ""


const P_ATK_KEYS: = ["physAtkMin", "physAtkMax", "magAtkMin", "magAtkMax"]






const P_D8_SELL: = 250000
const P_D8_TYPES: = ["weapon", "shield", "armor", "accessory"]

static func p_d8_sell_flat() -> void :
	for k in _items:
		var d = _items[k]
		if not (d is Dictionary) or int(d.get("degree", 0) if d.get("degree") != null else 0) != 8:
			continue
		var id: = str(k)
		var stone: = RegEx.create_from_string("^(magicstone|attrstone)_[a-z]+_8$").search(id) != null
		if not stone and not (str(d.get("type", "")) in P_D8_TYPES):
			continue
		if id.ends_with("_bronze") or id.ends_with("_silver") or id.ends_with("_gold"):
			continue
		if int(d.get("sellPrice", 0)) <= 0 or p189_no_npc_sell(id) or id.begins_with("gift_"):
			continue
		d["sellPrice"] = P_D8_SELL




const P_KIT_TICKS: = 3
const P_KIT_TICK_MS: = 500
const P_KIT_HEAL: = {"cos_hp_potion_01": 180, "cos_hp_potion_02": 330, "cos_hp_potion_03": 555}

static func p_kit_desc() -> void :
	for id in P_KIT_HEAL:
		var d = _items.get(id)
		if not (d is Dictionary):
			continue
		var line: = "Heals %s HP x%d to your trade transport (over %s s)." % [num(int(P_KIT_HEAL[id])), P_KIT_TICKS, str(snappedf((P_KIT_TICKS - 1) * P_KIT_TICK_MS / 1000.0, 0.1))]
		if d.get("p183") is Dictionary:
			var t: Dictionary = (d.p183 as Dictionary).duplicate()
			t["desc"] = [line]
			t.erase("descF")
			d["p183"] = t
		d["desc"] = line




static var _p_nt_re: RegEx = null

static func p_no_time(s: String) -> String:
	if _p_nt_re == null:
		_p_nt_re = RegEx.new()
		_p_nt_re.compile("(?i)\\s*[\\(\\[]?\\s*[-,:]?\\s*\\d+\\s*(days?|weeks?|hours?|d|w|h)\\b\\s*[\\)\\]]?")
	var o: = _p_nt_re.sub(s, " ", true).replace("( ", "(").replace(" )", ")").replace("  ", " ").strip_edges()
	while o.ends_with("-") or o.ends_with(",") or o.ends_with(":") or o.ends_with("(") or o.ends_with("()"):
		o = o.trim_suffix("()").trim_suffix("-").trim_suffix(",").trim_suffix(":").trim_suffix("(").strip_edges()
	return o.replace("()", "").replace("  ", " ").strip_edges() if o != "" else s







const P_ADV: = {"adv_elixir_weapon": false, "adv_elixir_weapon_seal": true, 
	"adv_elixir_armor": false, "adv_elixir_armor_seal": true, "adv_elixir_accessory": false, "adv_elixir_accessory_seal": true, 
	"adv_elixir_shield": false, "adv_elixir_shield_seal": true}
const P_ADV_APPLIES: = {"adv_elixir_armor": "armor", "adv_elixir_armor_seal": "armor", "adv_elixir_accessory": "accessory", "adv_elixir_accessory_seal": "accessory", 
	"adv_elixir_shield": "shield", "adv_elixir_shield_seal": "shield"}
const P_ADV_DESC: = "Adds +2 to your weapon's plus for 14 days. Degree 8 weapons only. %s Applied in the alchemy window. Only one at a time. Does not change the alchemy success rate."

static func p_adv_def(id: String) -> Dictionary:
	var seal: bool = bool(P_ADV.get(id, false))
	if P_ADV_APPLIES.has(id):
		return p_adv_def2(id, str(P_ADV_APPLIES[id]), seal)
	var d: = {"name": "Advanced Elixir (Seal Weapon)" if seal else "Advanced Elixir (Weapon)", "type": "advElixir", "appliesTo": "weapon", 
		"degree": 8, "advPlus": 2, "forSeal": seal, "stackMax": 1, "sellPrice": 0, "reqLevel": 0, 
		"icon": "sro_item_archemy_upper_reinforce_weapon2_seal" if seal else "sro_item_archemy_upper_reinforce_weapon2", 
		"desc": P_ADV_DESC % ("Seal weapons only." if seal else "Normal weapons only."), "p_adv": true, "kindLabel": "Advanced Elixir"}
	_items[id] = d
	return d

static func p_adv_now_ms() -> float:
	return Time.get_unix_time_from_system() * 1000.0


static func p_adv_active(stack) -> int:
	var src: = p_adv_src(stack)
	if src.is_empty() or int(src.get("advPlus", 0)) <= 0:
		return 0
	var ex = src.get("advExpiresAt")
	if ex != null and float(ex) > 0.0 and float(ex) <= p_adv_now_ms():
		return 0
	return int(src.advPlus)



static func p_adv_src(stack) -> Dictionary:
	if not (stack is Dictionary):
		return {}
	if stack.get("advPlus") != null:
		return stack
	if stack.get("rolls") is Dictionary and (stack.rolls as Dictionary).get("advPlus") != null:
		return stack.rolls
	return {}

static func p_adv_left_ms(stack) -> float:
	var src: = p_adv_src(stack)
	if p_adv_active(stack) <= 0 or src.get("advExpiresAt") == null:
		return 0.0
	return maxf(0.0, float(src.advExpiresAt) - p_adv_now_ms())

static func p_shown_plus(stack) -> int:
	return (int(stack.get("plus", 0)) + p_adv_active(stack)) if stack is Dictionary else 0


static func p_adv_left_text(ms: float) -> String:
	var m: = int(ceil(ms / 60000.0))
	if m <= 0:
		return ""
	if m >= 1440:
		return "%dd %dh left" % [m / 1440, (m % 1440) / 60]
	if m >= 60:
		return "%dh %dm left" % [m / 60, m % 60]
	return "%dm left" % m





static func p_adv_def2(id: String, applies: String, seal: bool) -> Dictionary:
	var what: = "Set" if applies == "armor" else ("Shield" if applies == "shield" else "Accessory")
	var piece: = "a Set piece (head, shoulders, chest, legs, hands or feet - not shields)" if applies == "armor" else ("a shield" if applies == "shield" else "an accessory (earring, necklace or ring)")
	var d: = {"name": "Advanced Elixir (%s%s)" % ["Seal " if seal else "", what], "type": "advElixir", "appliesTo": applies, 
		"degree": 8, "advPlus": 2, "forSeal": seal, "stackMax": 1, "sellPrice": 0, "reqLevel": 0, 
		"icon": "sro_item_archemy_upper_reinforce_%s%s" % ["armor2" if applies == "armor" else ("shield2" if applies == "shield" else "accessary2"), "_seal" if seal else ""], 
		"desc": "Adds +2 to %s for 14 days. Degree 8 only. %s Applied in the alchemy window, one per piece. Does not change the alchemy success rate." % [piece, "Seal items only." if seal else "Normal items only."], 
		"p_adv": true, "kindLabel": "Advanced Elixir"}
	_items[id] = d
	return d




static func p_gift_pet(stack) -> bool:
	if not p288_gift(stack):
		return false
	var t: = str(def(p288_base(str(stack.get("itemId", "")))).get("type", ""))
	return t == "petScroll" or t.begins_with("growthPet")




static func p_bag_only(stack) -> bool:
	if not (stack is Dictionary):
		return false
	var id: = p288_base(str(stack.get("itemId", "")))
	var t: = str(def(id).get("type", ""))
	return t == "silkScroll" or t.begins_with("goldScroll") or t.begins_with("goldCoin") or id.begins_with("silk_scroll") or id.begins_with("gold_scroll") or id.begins_with("gold_coin")
