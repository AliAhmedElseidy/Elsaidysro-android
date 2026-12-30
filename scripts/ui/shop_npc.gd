extends RefCounted













const Db: = preload("res://scripts/ui/item_db.gd")

static var _npcs: = {}
static var _prices: = {}
static var _range: = 25.0
static var _by_model: = {}

static func _load() -> void :
	if not _npcs.is_empty():
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/shop_data.json"))
	if j is Dictionary:
		_npcs = j.get("npcs", {})
		_prices = j.get("prices", {})
		_range = float(j.get("npcInteractRangeU", 25))
	for id in _npcs:
		var mk: = str(_npcs[id].get("modelKey", ""))
		if mk != "" and not _by_model.has(mk):
			_by_model[mk] = id

static func npc(id) -> Dictionary:
	_load()
	if id == null:
		return {}
	if _p191.has(str(id)):
		return _p191[str(id)].npc
	return _npcs.get(str(id), {})


static func npc_for(npc_id: String, model_key: = "") -> Dictionary:
	_load()
	if npc_id != "" and _npcs.has(npc_id):
		return _npcs[npc_id]
	if model_key != "" and _by_model.has(model_key):
		return _npcs[_by_model[model_key]]
	return {}





static func route(npc_id: String, model_key: = "") -> Dictionary:
	_load()
	var tcl = load("res://scripts/trade/trade_client.gd").instance
	if tcl != null and (tcl.known_npc(npc_id) or p_trade_npc_for_job(tcl, npc_id)):
		return {"window": "trade_shop", "arg": {"npc": npc_id, "request": true}, "range": P212_NPC_RANGE - 0.1}
	if npc_id.ends_with("_guild"):
		return {"window": "guild", "arg": {}, "range": P212_NPC_RANGE - 0.1}
	if p106_caravan_npc(npc_id):
		return {"window": "caravan", "arg": {"npcId": npc_id}, "range": P212_NPC_RANGE - 0.1}
	if npc_id == P191_JOB_SHOP:
		return {"window": "npc_dialog", "arg": {"npcId": npc_id, "kind": "jobshop", "name": "JOB SHOP"}, "range": P212_NPC_RANGE - 0.1}
	if npc_id == P288_GIFT_SHOP:
		return {"window": "npc_dialog", "arg": {"npcId": npc_id, "kind": "jobshop", "name": "Gift Shop"}, "range": P212_NPC_RANGE - 0.1}
	if npc_id.begins_with("npc_beta_"):
		return {"window": "npc_dialog", "arg": {"npcId": npc_id, "kind": "jobshop", "name": "EUR ITEMS BETA" if npc_id.ends_with("_eu") else "CHN ITEMS BETA"}, "range": P212_NPC_RANGE - 0.1}
	var n: = npc_for(npc_id, model_key)
	if n.is_empty() or not (n.get("shop") or n.get("bank") or n.get("trainer")):
		return {}
	var id: = str(n.id)


	var r: = minf(_range, float(n.get("interactRangeU", _range))) - 0.1
	if n.get("shop") and id.ends_with("_smith"):
		return {"window": "npc_dialog", "arg": {"npcId": id, "kind": "smith"}, "range": r}
	if n.get("shop"):
		return {"window": "shop", "arg": {"npcId": id}, "range": r}
	if n.get("bank"):
		return {"window": "storage", "arg": {"npcId": id, "menu": true}, "range": r}
	return {"window": "", "arg": {"npcId": id}, "range": r}

static func buy_price(item_id: String):
	_load()
	if p191_cur != "" and _p191.has(p191_cur) and (_p191[p191_cur].prices as Dictionary).has(item_id):
		return _p191[p191_cur].prices[item_id]
	var p = _prices.get(item_id)
	return p[0] if p is Array and p.size() > 0 else null

static func cost_repair(item_id: String) -> float:
	_load()
	var p = _prices.get(item_id)
	return float(p[1]) if p is Array and p.size() > 1 and p[1] != null else 0.0

static func cost_revive(item_id: String) -> float:
	_load()
	var p = _prices.get(item_id)
	return float(p[2]) if p is Array and p.size() > 2 and p[2] != null else 0.0


static func tabs(n: Dictionary, my_race: String, picked) -> Dictionary:
	var sh = n.get("shop")
	var all: Array = []
	if sh is Dictionary:
		if sh.get("tabs") is Array:
			all = sh.tabs
		else:
			all = [{"name": "Goods", "items": sh.get("stock", [])}]
	var races: Array = []
	for t in all:
		if t is Dictionary and t.get("race") != null and not races.has(str(t.race)):
			races.append(str(t.race))
	var mine: = "european" if my_race == "european" else "chinese"
	var race: String = str(picked) if picked != null else (mine if races.has(mine) else (str(races[0]) if not races.is_empty() else mine))
	var out: Array = all
	if races.size() > 1:
		out = all.filter( func(t): return t.get("race") == null or str(t.race) == race)
	return {"races": races, "race": race, "tabs": out if p288_shops.has(str(n.get("id", ""))) else out.map(p212_tab_named)}


static func goods(tab) -> Array:
	var out: Array = []
	if not (tab is Dictionary):
		return out
	for id in tab.get("items", []):
		var d: = Db.def(str(id))
		if d.is_empty() or buy_price(str(id)) == null:
			continue
		out.append(str(id))
	return out

static func stack_max(item_id: String) -> int:
	return maxi(1, int(Db.def(item_id).get("stackMax", 1)))


static func free_for(item_id: String, smax: int, bag: Array) -> int:
	var n: = 0
	for s in bag:
		if s is Dictionary:
			if str(s.get("itemId", "")) == item_id:
				n += maxi(0, smax - int(s.get("qty", 1)))
		else:
			n += smax
	return n


static func buy_max(item_id: String, gold: int, bag: Array) -> int:
	var bp = buy_price(item_id)
	if bp == null:
		return 0
	var smax: = stack_max(item_id)
	var p288_money: = p288_balance() if p288_gift_shop() else gold
	var by_gold: int = int(floor(float(p288_money) / float(bp))) if float(bp) > 0.0 else smax
	var p208_ac: = p208_arena(item_id)
	if p208_ac > 0 and p213_coins() >= 0:
		by_gold = mini(by_gold, p213_coins() / p208_ac)
	var cap: = smax
	if p191_cur != "" and _p191.has(p191_cur) and int(_p191[p191_cur].maxQty) > 0:
		cap = mini(smax, int(_p191[p191_cur].maxQty))
	var p288_r = p288_rows.get(p191_cur + "|" + item_id) if p288_gift_shop() else null
	if p288_r is Dictionary and int(p288_r.get("max", 0)) > 0:
		var p288_pack: = maxi(1, int(p288_r.get("pack", 1)))
		return maxi(0, mini(int(p288_r.max), mini(by_gold, free_for(item_id, smax, bag) / p288_pack)))
	return maxi(0, mini(cap, mini(by_gold, free_for(item_id, smax, bag))))


static func repair_cost(bag: Array, equip: Dictionary) -> int:
	var cost: = 0.0
	var list: Array = []
	for s in bag:
		list.append(s)
	for kk in equip:
		list.append(equip[kk])
	for s in list:
		if not (s is Dictionary) or s.get("dur") == null or s.get("maxDur") == null:
			continue
		var id: = str(s.get("itemId", ""))
		var d: = Db.def(id)
		if d.is_empty() or not Db.is_gear(d) or str(d.get("type", "")) == "accessory":
			continue
		var md: = float(s.maxDur)
		if md <= 0.0:
			continue
		var per: = maxf(1.0, cost_repair(id) / md)
		if float(s.dur) <= 0.0:
			cost += cost_revive(id) + _js_round((md - 1.0) * per)
		else:
			cost += _js_round((md - float(s.dur)) * per)
	return int(cost)

static func _js_round(x: float) -> float:
	return floor(x + 0.5)


static func sellable(i: int, s, pet: Dictionary) -> bool:
	if not (s is Dictionary):
		return false
	var d: = Db.def(str(s.get("itemId", "")))
	if d.is_empty() or not (int(d.get("sellPrice", 0)) > 0):
		return false
	if bool(pet.get("active", false)) and pet.get("bagSlot") != null and int(pet.bagSlot) == i:
		return false
	return not Db.p288_gift(s)


static func seal_word(item_id: String) -> String:
	for pair in [["_bronze", "Star"], ["_silver", "Moon"], ["_gold", "Sun"]]:
		if item_id.ends_with(pair[0]):
			return pair[1]
	return ""


static func free_bank_slot(items: Array, cap: int):
	var used: = {}
	for x in items:
		if x is Dictionary:
			used[int(x.get("slot", -1))] = true
	for s in cap:
		if not used.has(s):
			return s
	return null



static func p106_caravan_npc(npc_id: String) -> bool:
	var s: = npc_id.to_lower()
	return s.contains("special") or s.contains("caravan") or s.contains("trade_npc") or s.contains("jodaesan")




const P191_JOB_SHOP: = "npc_job_shop"
static var _p191: = {}
static var p191_cur: = ""

static func p191_put(d: Dictionary) -> void :
	var id: = str(d.get("npcId", ""))
	if id == "":
		return
	var tabs: Array = []
	var prices: = {}
	var arena: = {}
	if d.get("arenaCoin") != null:
		p208_arena_bal = int(d.arenaCoin)
	elif d.get("arenaCoins") != null:
		p208_arena_bal = int(d.arenaCoins)
	for t in d.get("tabs", []):
		if not (t is Dictionary):
			continue
		var ids: Array = []
		for it in t.get("items", []):
			if it is Dictionary and it.get("itemId") != null:
				ids.append(str(it.itemId))
				prices[str(it.itemId)] = int(it.get("price", it.get("priceGold", 0)))
				var p288_gp: = p288_row(id, it)
				if p288_gp > 0:
					prices[str(it.itemId)] = p288_gp
				if it.get("plus") != null or it.get("fullBlue") != null or it.get("whiteMax") != null or it.get("whitePct") != null:
					p211_rows[id + "|" + str(it.itemId)] = {"plus": int(it.get("plus", 0)), "fullBlue": bool(it.get("fullBlue", false)), "whiteMax": bool(it.get("whiteMax", false)), 
						"whitePct": int(it.get("whitePct", -1)) if it.get("whitePct") != null else -1}
				var p208_c = it.get("priceArena", it.get("arenaCoin", it.get("coin", it.get("coinPrice", it.get("coins")))))
				if p208_c != null and int(p208_c) > 0:
					arena[str(it.itemId)] = int(p208_c)
		tabs.append({"name": str(t.get("name", "")), "items": ids})
	if str(d.get("currency", "")) == "giftSilk":
		p288_shops[id] = true
		if d.get("giftSilk") != null and UiRoot.instance != null:
			UiRoot.instance.p288_set(int(d.giftSilk))
	_p191[id] = {"npc": {"id": id, "name": str(d.get("name", "")), "shop": {"tabs": tabs}, "interactRangeU": P212_NPC_RANGE}, 
		"prices": prices, "buyQty": d.get("buyQty") if d.get("buyQty") is Array else [], "maxQty": int(d.maxQty) if d.get("maxQty") != null else 0, "arena": arena}

static func p191_known(id: String) -> bool:
	_load()
	return _p191.has(id) or _npcs.has(id)

static func p191_qty(id: String) -> Array:
	return _p191[id].buyQty if _p191.has(id) else []




static var p208_arena_bal: = -1

static func p208_arena(item_id: String) -> int:
	if p191_cur == "" or not _p191.has(p191_cur):
		return 0
	return int((_p191[p191_cur].get("arena", {}) as Dictionary).get(item_id, 0))

static func p208_has_arena() -> bool:
	return p191_cur != "" and _p191.has(p191_cur) and not (_p191[p191_cur].get("arena", {}) as Dictionary).is_empty()


static var p211_rows: = {}

static func p211_row(item_id: String) -> Dictionary:
	return p211_rows.get(p191_cur + "|" + item_id, {})




const P212_NPC_RANGE: = 15.0





const P212_TAB_ANY: = {"Potions": "Potion", "Special": "Goods", "Weapons": "Weapon", "Shields": "Shield", "Arrows": "Arrow", 
	"Bolts": "Bolt", "Accessories": "Accessory", "Horses": "Vehicle", "Pets": "Pet", "Cures": "Pill potion"}
const P212_TAB_CH: = {"Heavy Armor": "Armor", "Light Armor": "Protector", "Garments": "Garment", "Garment": "Garment", "Robe": "Garment"}
const P212_TAB_EU: = {"Heavy Armor": "Heavy Armor", "Light Armor": "Light Armor", "Garments": "Robe", "Garment": "Robe", 
	"Armor": "Heavy Armor", "Protector": "Light Armor"}

static func p212_tab_named(t):
	if not (t is Dictionary):
		return t
	var nm: = str(t.get("name", ""))
	var to: = str(P212_TAB_ANY.get(nm, ""))
	if to == "" and (P212_TAB_CH.has(nm) or P212_TAB_EU.has(nm)):
		var race: = str(t.get("race", "")) if t.get("race") != null else ""
		if race == "":
			var its: Array = t.get("items", []) if t.get("items") is Array else []
			if not its.is_empty():
				var d0: Dictionary = Db.def(str(its[0]))
				race = str(d0.get("race", "")) if d0.get("race") != null else ""
		if race == "european":
			to = str(P212_TAB_EU.get(nm, ""))
		elif race == "chinese":
			to = str(P212_TAB_CH.get(nm, ""))
	if to == "" or to == nm:
		return t
	var c: Dictionary = t.duplicate()
	c["name"] = to
	return c



static func p212_white_variance(pct: int) -> float:
	var roll: = clampi(int(round(float(pct) / 100.0 * 31.0)), 0, 31)
	var v: = 0.0
	for g in 6:
		v += float(roll) * pow(32.0, float(g))
	return v



const P213_COIN_ID: = "arena_coin"

static func p213_coins() -> int:
	var ur = UiRoot.instance
	var inv = ur.get("inventory") if ur != null else null
	var bag = inv.get("bag") if inv != null else null
	if not (bag is Array):
		return p208_arena_bal
	var n: = 0
	for st in bag:
		if st is Dictionary and str(st.get("itemId", "")) == P213_COIN_ID:
			n += int(st.get("qty", 1))
	return n





const P288_GIFT_SHOP: = "npc_gift_shop"
static var p288_shops: = {}
static var p288_rows: = {}

static func p288_row(shop_id: String, it: Dictionary) -> int:
	var gp: = -1
	var gs = it.get("giftSilk")
	if str(it.get("currency", "")) == "giftSilk" and gs != null and int(gs) > 0:
		gp = int(gs)
	var b = it.get("bundle")
	var lb: = str(it.get("label", "")) if it.get("label") != null else ""
	p288_rows[shop_id + "|" + str(it.itemId)] = {"bundle": b if b is Array else [], "label": lb, 
		"max": int(it.get("maxQty", 0)) if it.get("maxQty") != null else 0, "pack": int(it.get("pack", 1)) if it.get("pack") != null else 1, 
		"gender": p_gender_norm(it.get("gender")) if it.has("gender") else "?"}
	Db.p288_learn(str(it.itemId), it.get("giftOf"), it.get("name"))
	return gp

static func p288_gift_shop() -> bool:
	return p191_cur != "" and p288_shops.has(p191_cur)

static func p288_balance() -> int:
	var ur = UiRoot.instance
	return maxi(0, int(ur.get("p288_gift"))) if ur != null and ur.get("p288_gift") != null else 0

static func p288_info(item_id: String) -> Dictionary:
	return p288_rows.get(p191_cur + "|" + item_id, {})




static func p_trade_npc_for_job(tcl, npc_id: String) -> bool:
	if not (str(tcl.job_kind()) in ["trader", "thief"]):
		return false
	return (tcl.data.get("npcs", {}) as Dictionary).has(npc_id)




static func p_gender_norm(g) -> String:
	var s: = str(g).strip_edges().to_lower() if g != null else ""
	if s in ["m", "male", "man"]:
		return "male"
	if s in ["f", "w", "female", "woman"]:
		return "female"
	return ""
