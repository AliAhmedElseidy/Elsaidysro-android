extends RefCounted










const GOLD_TYPE: = "goldScroll"
const GOLD_IDS: = {"gold_scroll_100m": 100000000, "gold_scroll_250m": 250000000, "gold_scroll_500m": 500000000, "gold_scroll_1b": 1000000000}
const GOLD_ICON: = {"gold_scroll_100m": "sd_token_gold_100m", "gold_scroll_250m": "sd_token_gold_250m", "gold_scroll_500m": "sd_token_gold_500m", 
	"gold_scroll_1b": "sd_token_gold_1b"}
const GOLD_NAME: = {"gold_scroll_100m": "Gold Scroll (100M)", "gold_scroll_250m": "Gold Scroll (250M)", "gold_scroll_500m": "Gold Scroll (500M)", 
	"gold_scroll_1b": "Gold Scroll (1B)"}
const F_GOLD_CONFIRM: = "gold.confirm"
const F_GOLD_REDEEM: = "gold.redeem"
const F_GOLD_REDEEMED: = "gold.redeemed"
const GOLD_AMOUNT_FIELDS: = ["gold", "amount", "goldAmount"]


const ADV_SHIELD: = {"adv_elixir_shield": false, "adv_elixir_shield_seal": true}










const GS_TYPE: = "guild_survival"
const GS_ID: = "guild_survival"
const F_GS_ZONE: = "event.zone"
const F_GS_STATE: = "event.match"
const F_GS_RESULT: = "event.end"
const GS_FLAG: = "guildMode"


const ERR: = {
	"err.gold_cap": "This would take your gold over the limit (999,999,999,999). The scroll stays in your bag.", 
	"err.gold.no_scroll": "That Gold Scroll is no longer in your bag.", 
	"err.gold.bad_serial": "This Gold Scroll can't be used.", 
	"err.gold.already_redeemed": "That Gold Scroll was already used.", 
	"err.gold.failed": "The Gold Scroll could not be used. It stays in your bag.", 
	"err.scroll.cooldown": "Wait a moment before using another scroll.", 
	"err.item.bag_only": "Silk and Gold Scrolls stay in your bag: they cannot be stored.", 

	"err.event.guild_required": "Only guild members can join Guild Survival.", 
	"err.event.gs.party_guild": "Guild Survival: you can only party with members of your own guild.", 
	"err.event.gs.no_pets": "Pets cannot be summoned in Guild Survival.", 

	"err.alchemy.adv_weapon": "This Advanced Elixir can only be used on a shield.", 
}
const COOLDOWN_KEYS: = ["err.scroll.cooldown"]
const TEXT_KEYS: = ["err.gold_cap", "err.gold.no_scroll", "err.gold.bad_serial", "err.gold.already_redeemed", "err.gold.failed", 
	"err.scroll.cooldown", "err.item.bag_only", "err.item.gift_locked", "err.market.not_allowed", "err.inventory_full", 
	"err.shop.max_qty", "err.shop.not_sellable", "err.alchemy.adv_weapon", "err.alchemy.adv_degree", "err.alchemy.adv_kind", 
	"err.alchemy.adv_active", "err.alchemy.adv_alone"]



const F_SAFE_NOTICE: = "trade.safe_notice"
const WARRIOR_KEY: = "trade.safe.warrior"
const WARRIOR_LOCK_FIELD: = "warriorLockUntil"
const NOTICE: = {
	"trade.safe.warrior": "Warrior: you buffed another player, so your 1-star trade protection is off while your buff is on them and for 3 minutes after it ends.", 
}


const MARKET_TYPE_NAMES: = {"silk_scroll": "Silk Scroll", "gold_scroll": "Gold Scroll", "adv_shield": "Advanced Elixir (Shield)"}

static func is_gold(item_id: String) -> bool:
	return GOLD_IDS.has(item_id)

static func gold_of(d) -> int:
	if d is Dictionary:
		for f in GOLD_AMOUNT_FIELDS:
			if d.get(f) != null:
				return int(d.get(f))
	return 0

static func gold_def(id: String) -> Dictionary:
	var g: = int(GOLD_IDS.get(id, 0))
	return {"name": str(GOLD_NAME.get(id, id)), "type": GOLD_TYPE, "gold": g, "stackMax": 1, "sellPrice": 0, "reqLevel": 0, 
		"icon": str(GOLD_ICON.get(id, "sd_token_gold_100m")), "kit_gold": true, "kindLabel": "Scroll", 
		"desc": "Adds %s gold to your character when used. Bag only - it can be traded, sold on the Market or in a stall." % _num(g)}

static func err_text(key: String, params = null) -> String:
	var p: Dictionary = params if params is Dictionary else {}
	if key in TEXT_KEYS or ERR.has(key):
		var srv: = str(p.get("text", "")).strip_edges()
		if srv != "" and srv != "<null>":
			return srv
	if key in COOLDOWN_KEYS and (p.get("secs") is int or p.get("secs") is float):
		return "You can use another scroll in %d s." % maxi(1, int(ceil(float(p.get("secs")))))
	if key == "err.gold_cap" and (p.get("cap") is int or p.get("cap") is float):
		return "This would take your gold over the limit (%s). The scroll stays in your bag." % _num(int(p.get("cap")))
	return str(ERR.get(key, ""))

static func notice_text(key: String) -> String:
	return str(NOTICE.get(key, ""))

static func _num(n: int) -> String:
	var s: = str(absi(n))
	var out: = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
