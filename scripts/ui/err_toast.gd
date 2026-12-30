extends RefCounted











const Fmt: = preload("res://scripts/ui/chat_format.gd")
const RATE_MS: = 2000


const EXTRA: = {
	"ERR_DEAD": "You cannot do that while dead.", 
	"err.busy.event_locked": "You cannot do that during this event.", 
	"ERR_PET_COMBAT": "You cannot summon a pet during combat.", 
	"err.alchemy.disabled": "Alchemy is closed for now.", 
	"err.alchemy.unequip_first": "Take the item off first.", 
	"err.alchemy.max_plus": "The item is already at the maximum plus (+10).", 
	"err.alchemy.adv_active": "Unable to use an advanced elixir. Advanced elixir is already applied.", 
	"err.alchemy.adv_degree": "You have to match Advanced elixir and equipment's grade.", 
	"err.alchemy.adv_kind": "This Advanced Elixir does not fit this weapon (normal / Seal).", 
	"err.alchemy.adv_weapon": "The Advanced Elixir works on weapons only.", 
	"err.alchemy.adv_alone": "The Advanced Elixir is used alone.", 
	"ERR_PET_STATE": "Your pet is dead. Revive it with Grass of Life first.", 
	"ERR_NO_JADE": "Not enough Silk.", 
	"ERR_NO_STAT_POINTS": "No stat points left.", 
	"ERR_OWNER_LOCK": "That item is locked to its owner.", 
	"ERR_PARTY_MATCH_STATE": "That party entry is no longer available.", 
	"ERR_QUEST_LIMIT": "You cannot take more quests.", 
	"ERR_QUEST_PREREQ": "Quest requirements are not met.", 
	"ERR_QUEST_STATE": "That quest cannot be done now.", 
	"err.item.not_tradable": "That item cannot be traded.", 
	"err.pvp.disabled": "PvP is disabled.", 
	"err.pvp.duel_busy": "That player is busy.", 
	"err.pvp.gold": "Not enough gold.", 
	"err.pvp.in_combat": "Not while in combat.", 
	"err.pvp.level": "Level requirement not met.", 
	"err.pvp.murderer_portal": "A murderer cannot use teleports.", 
	"err.pvp.murderer_stall": "A murderer cannot open a stall.", 
	"err.pvp.murderer_transport": "A murderer cannot use transport.", 
	"err.pvp.no_invite": "The invitation is no longer valid.", 
	"err.pvp.no_target": "No target selected.", 
	"err.pvp.not_murderer": "That player is not a murderer.", 
	"err.pvp.rearm_wait": "Wait before changing PvP mode again.", 
	"err.pvp.too_far": "You are too far away.", 
	"err.pvp.town": "Not allowed in town.", 
	"err.trade.far": "You are too far from the trader.", 
	"err.trade.no_transport": "Summon a transport first.", 
	"err.trade.not_enemy": "You cannot attack that transport.", 
	"err.trade.td_refused": "Only thieves may enter the Thief Village.", 
}


const SKIP: = ["ERR_AUTH", "ERR_VERSION", "err.ammo.empty", "ERR_COOLDOWN"]
const SKIP_PREFIX: = ["err.event."]

static var _last: = {}


static func text_of(code: String, key: String, params = null) -> String:
	var p_kit: String = load("res://scripts/kit/kit_p9h323.gd").err_text(key, params)
	if p_kit != "":
		return p_kit
	var ptr: = p_trade_text(key, params)
	if ptr != "":
		return ptr
	if key == "err.unique.class_blocked":
		return p_ucb_text(params)
	var p208: = p208_text(code, key, params)
	if p208 != "":
		return p208
	var p19r: = _p19r_text(code, key)
	if p19r != "":
		return p19r
	if key == "err.item.buff_active" or code == "ERR_BUFF_ACTIVE":
		return _p19i_buff_text(params)
	if key == "err.buff.not_cancellable":
		return "That buff can't be cancelled."
	if key.begins_with("err.mount."):
		var mp: Dictionary = params if params is Dictionary else {}
		match key:
			"err.mount.mounted": return "You are already riding."
			"err.mount.no_scroll": return "You have no mount scroll in your bag."
			"err.mount.not_mount_item": return "That item can't be ridden."
			"err.mount.level": return ("You need level %d to ride this." % int(mp.need)) if mp.get("need") != null else ("You need level %d to ride this." % int(mp.level)) if mp.get("level") != null else "Your level is too low to ride this."
			"err.mount.combat": return "You can't mount during combat - wait 20 seconds after fighting."
			"err.mount.not_mounted": return "You are not riding."
	if key == "err.party.invite_cooldown":
		var ip: Dictionary = params if params is Dictionary else {}
		var isec: = maxi(1, int(ceil(float(ip.get("inMs", 1000)) / 1000.0)))
		return ("You can invite %s again in %d s." % [str(ip.name), isec]) if str(ip.get("name", "")) != "" else ("You can invite again in %d s." % isec)
	if key == "err.devil.scroll_blocked":
		return "This scroll can't be used while the Devil's Spirit is active."
	if key == "err.devil.scroll_active":
		var dp: Dictionary = params if params is Dictionary else {}
		return ("A scroll effect is still active (%d min left)." % int(dp.minutesLeft)) if dp.get("minutesLeft") != null else "A scroll effect is still active."
	if key == "err.busy.in_combat":
		var cp: Dictionary = params if params is Dictionary else {}
		if str(cp.get("who", "self")) == "target":
			return "That player is in combat right now."
		return "You cannot do this while in combat."
	if key == "err.event.protected":
		var pp: Dictionary = params if params is Dictionary else {}
		return "Protected - wait %d s" % maxi(1, int(pp.get("secs", 1)))
	if key != "":
		if Fmt.has_key(key):
			var t: = Fmt.tr_key(key, Fmt.resolve(params))
			if t != "":
				return t
		if EXTRA.has(key):
			return str(EXTRA[key])
		var own: = _module_text(key)
		if own != "":
			return own
	if code != "":
		if Fmt.has_key("err." + code):
			var t2: = Fmt.tr_key("err." + code, Fmt.resolve(params))
			if t2 != "":
				return t2
		if EXTRA.has(code):
			return str(EXTRA[code])
	return ""


static func _module_text(key: String) -> String:
	if key.begins_with("err.devil."):
		var dt: Dictionary = load("res://scripts/devil.gd").DEVIL_TEXT
		return str(dt.get(key, ""))
	if key.begins_with("err.hwan."):
		var ht: Dictionary = load("res://scripts/berserk.gd").MHW_TEXT
		return str(ht.get(key, ""))
	return ""


static func skipped(code: String, key: String, req: String, ui) -> bool:
	if code in SKIP or key in SKIP:
		return true
	if key == "err.trade.kit_cooldown" or key == "err.trade.transport_locked":
		return true
	if ui != null and ("macro" in ui) and ui.macro != null and ui.macro.has_method("p24t_bot_q") and ui.macro.p24t_bot_q(_p24t_q):
		return true


	if ui != null and ("macro" in ui) and ui.macro != null and bool(ui.macro.running)\
	and (req.begins_with("skill.cast") or req.begins_with("combat.attack"))\
	and (code == "ERR_NOT_FOUND" or (code == "ERR_BUSY" and key == "")):
		return true
	if ui != null and ("macro" in ui) and ui.macro != null and bool(ui.macro.running)\
	and req.begins_with("inv.use") and code == "ERR_BUSY" and key == "":
		return true
	for p in SKIP_PREFIX:
		if key.begins_with(p):
			return true

	if key.begins_with("err.devil.") and load("res://scripts/ui/devil_spirit.gd").ERR_TEXT.has(key):
		return true
	return skip_context(code, key, req, ui)


static func skip_context(code: String, key: String, req: String, ui) -> bool:
	if ui == null or not ("windows" in ui):
		return false
	var w: Dictionary = ui.windows
	if _vis(w, "stall") and (code.begins_with("ERR_STALL") or code in ["ERR_NO_GOLD", "ERR_BAG_FULL", "ERR_VALIDATION"]):
		return true
	if _vis(w, "auctions") and (key.begins_with("err.auction.") or key.begins_with("err.market.")):
		return true
	if _vis(w, "alchemy") and (req.begins_with("item.enhance") or req.begins_with("stone.apply")):
		return true
	if _vis(w, "item_mall") and (req.begins_with("exch.") or req.begins_with("premium.buy")):
		return true
	if _vis(w, "party_match") and req.begins_with("party.match") and not (w.party_match.board is Array and not (w.party_match.board as Array).is_empty()):
		return true
	return false

static func _vis(w: Dictionary, id: String) -> bool:
	var x = w.get(id)
	return x != null and is_instance_valid(x) and bool(x.visible)


static func on_err(d: Dictionary, req: String, ui, now_ms: int) -> String:
	_p24t_q = d.get("q")
	var code: = str(d.get("code", "")) if d.get("code") != null else ""
	var key: = str(d.get("key", "")) if d.get("key") != null else ""
	if key.begins_with("err.job.") and ui != null and ("windows" in ui) and _vis(ui.windows, "job"):
		return ""
	if key in P_SRV_TEXT_KEYS and p_srv_text(d) != "":
		return p45_show(key, p_srv_text(d), ui, now_ms)
	if key in P_SAFE_ERR:
		return p45_show(key, p_safe_err_text(key, d), ui, now_ms)
	var p69: = p69_text(code, key, req)
	if p69 != "":
		return p45_show(key if key != "" else code, p69, ui, now_ms)
	if key == "err.revive.wait" and req == "skill.cast":
		var p343_p = d.get("params")
		var p343_s = p343_p.get("secs") if p343_p is Dictionary else null
		var p343_t: = ("The target just died. Try again in %d s." % maxi(1, int(ceil(float(p343_s))))) if (p343_s is int or p343_s is float) else "The target just died. Try again in a moment."
		return p45_show(key, p343_t, ui, now_ms)
	var p47: = p47_text(key, d.get("params") if d.get("params") is Dictionary else {})
	if p47 != "":
		return p45_show(key, p47, ui, now_ms)
	var p45: = p45_reset_text(code, key, req, d)
	if p45 != "":
		return p45_show(key if key != "" else "err.reset", p45, ui, now_ms)
	if skipped(code, key, req, ui):
		return ""
	var text: = text_of(code, key, d.get("params") if d.get("params") is Dictionary else d)
	if key == "" and req.begins_with("item.reset"):
		text = "The server refused the reset scroll - nothing was changed."
	if (key == "" or key == "err.potion.nothing_to_cure") and code == "ERR_BUSY" and req.begins_with("inv.use") and p24p_cure_item(req, ui):
		text = "Nothing to cure"
	if text == "":
		return ""
	var rk: = key if key != "" else code
	if key == "err.speed.active":
		if now_ms < _p21e_speed_quiet:
			return ""
		_p21e_speed_quiet = now_ms + int(_p21e_speed_left(d.get("params")))
	if now_ms - int(_last.get(rk, -100000)) < RATE_MS:
		return ""
	if _last.size() > 128:
		_last.clear()
	_last[rk] = now_ms
	if ui != null and ui.has_method("toast"):
		ui.toast(text)
	return text


static func _p19i_buff_text(params) -> String:
	var p: Dictionary = params if params is Dictionary else {}
	var id: = str(p.get("activeItemId", p.get("itemId", "")))
	var nm: = str(load("res://scripts/ui/item_db.gd").def(id).get("name", "")) if id != "" else ""
	if nm == "":
		nm = "That scroll"
	var mins: = int(p.get("minutesLeft", 0))
	if mins <= 0 and p.get("remainingMs") != null:
		mins = int(ceil(float(p.remainingMs) / 60000.0))
	return "%s is already in effect - %d min left" % [nm, maxi(1, mins)]


const P19R_TEXT: = {
	"err.speed.active": "Another speed effect is already active.", 
	"err.unique.already_activity": "You are already on the Activity channel.", 
	"err.revive.no_target": "Select a dead player to resurrect.", 
	"err.skill.needs_ally": "Select a party member", 
	"err.event.job_required": "Choose a job first (JOB in the menu).", 
	"err.job.event_room": "Job mode cannot be turned off inside the event room.", 
	"err.job.event_registered": "You cannot switch on job mode while registered for an event.", 
	"err.job.channel": "Job mode works only on channel 1 (Activity).", 
	"err.job.not_registered": "Choose a job first (JOB in the menu).", 
	"err.job.already_registered": "You already have a job.", 
	"err.job.bad_job": "That job is not available here.", 
	"err.job.bad_name": "Job name: 3-12 letters, digits or _.", 
	"err.job.name_taken": "That job name is already taken.", 
	"err.job.level": "Your level is too low for a job.", 
	"err.job.dead": "Not while dead.", 
	"err.job.cape": "Take off the PvP cape first.", 
	"err.job.cooldown": "Wait a moment before switching job mode again.", 
	"err.job.in_combat": "Not during combat.", 
	"err.job.active": "Turn job mode off first.", 
	"err.job.unavailable": "Job mode is not available now.", 
	"err.job.no_self_revive": "In job mode you cannot revive yourself.", 
	"err.job.town": "No job fights inside a town.", 
	"err.job.not_enemy": "That player is not your job enemy.", 
	"err.job.casting": "Please wait - job mode is already changing.", 
	"err.potion.casting": "Potions cannot be used while the bar is running.", 
	"err.busy.in_combat": "You cannot do this while in combat.", 
	"err.shop.max_qty": "You can buy up to 50 at a time.", 
	"err.shop.not_sellable": "Cannot be sold to an NPC.", 
	"err.premium.pause_in_battle": "Cancellation is not possible during battle for 20 seconds.", 
	"err.premium.not_active": "Premium is not active.", 
	"err.unique.int_blocked": "INT characters cannot attack this unique.", 
	"err.premium.already_paused": "Gold Time is already OFF.", 
	"err.premium.not_paused": "Gold Time is already ON.", 
	"err.premium.removed": "This item is no longer sold.", 
	"err.job.enemy_target": "You cannot support a player of the other side.", 
	"err.avatar.need_smith": "Talk to a blacksmith to add magic options to your avatar.", 
	"err.devil.ignore_plus": "The Devil's Spirit must be +3 or more.", 
	"err.devil.ignore_cooldown": "Ignore Monster's defense is not ready yet.", 
	"err.devil.ignore_active": "Ignore Monster's defense is already active.", 
	"err.devil.ignore_not_worn": "Wear a Devil's Spirit first.", 
	"err.devil.ignore_not_awakened": "Awaken the Devil's Spirit first.", 
	"err.devil.jewel_only": "Only Sabakun's Jewel can reinforce the Devil's Spirit.", 
	"err.devil.jewel_target": "Sabakun's Jewel can only reinforce the Devil's Spirit.", 
	"err.devil.not_reinforceable": "This Devil's Spirit cannot be reinforced.", 
	"err.devil.max_plus": "The Devil's Spirit is already at its maximum.", 
	"err.devil.powder_degree": "Use Lucky Powder (1st) with the Devil's Spirit.", 
	"err.devil.stone_target": "This magicstone is for the Devil's Spirit only.", 
	"err.devil.gender": "This Devil's Spirit is for the other gender.", 
	"err.stone.target": "This stone cannot be used on that item.", 
	"err.avatar.no_item": "No avatar there.", 
	"err.avatar.bad_option": "That option is not allowed on this avatar.", 
	"err.avatar.full": "This avatar has no free magic option slot.", 
	"err.avatar.no_blue_slot": "This avatar has no free magic option slot.", 
	"err.avatar.not_avatar": "Only avatars can get a magic option here.", 
	"err.avatar.busy": "Please try again in a moment.", 
	"err.avatar.save": "Please try again in a moment.", 
	"err.avatar.bad_slot": "No avatar in that slot.", 
	"err.avatar.need_dress": "Wear an avatar dress first.", 
	"err.avatar.bag_full": "Free two bag slots first.", 
	"err.job.channel_switch": "You cannot change channel in job mode.", 
	"err.job.no_bot": "The bot cannot be used in job mode.", 
	"err.job.party_mixed": "Job parties are only for players of the same job.", 
	"err.zealot.closed": "The Zealot event is not open now.", 
	"err.zealot.job_mode": "Turn job mode on first (JOB in the menu).", 
	"err.zealot.channel": "The Zealot event is not open on this channel.", 
	"err.zealot.inside": "You are already inside the hideout.", 
	"err.zealot.dead": "Not while dead.", 
	"err.zealot.busy": "Please try again in a moment.", 
	"err.zealot.reverse_inside": "You cannot use a reverse scroll into the hideout.", 
	"err.caravan.not_open": "The caravan does not take gold now.", 
	"err.caravan.not_hunter": "Only an active Hunter can add gold.", 
	"err.caravan.far": "Go closer to Specialty Trader Jodaesan.", 
	"err.caravan.bad_amount": "Enter a valid amount of gold.", 
	"err.caravan.gold": "Not enough gold.", 
	"err.caravan.busy": "Please try again in a moment.", 
	"err.caravan.save": "Please try again in a moment.", 
	"err.caravan.not_running": "The caravan is not on the road.", 
	"err.caravan.not_thief": "Only an active Thief can attack the caravan.", 
	"err.caravan.town": "No attacks on the caravan inside a town.", 
	"err.caravan.off": "The caravan event runs on channel 1 (Activity).", 
	"err.busy.returning": "You cannot log out while returning.", 
	"err.revive.target_alive": "The target is not dead.", 
	"err.revive.already_offered": "This player already has a resurrection offer waiting.", 
	"err.spawn.protected": "Spawn protection is active - no attacks yet.", 

	"err.reset.not_scroll": "That item is not a reset scroll.", 
	"err.reset.no_scroll": "The reset scroll is no longer in your bag.", 
	"err.reset.busy": "Finish what you are doing first, then use the reset scroll.", 
}

static func _p19r_text(code: String, key: String) -> String:
	if P19R_TEXT.has(key):
		return str(P19R_TEXT[key])
	if code == "ERR_DEAD" or key == "err.dead" or key == "err.self.dead" or key == "err.combat.dead":
		return "You are dead"
	return ""


static var _p21e_speed_quiet: = 0


static func _p21e_speed_left(params) -> float:
	var p: Dictionary = params if params is Dictionary else {}
	var u: = float(p.get("until", 0)) if p.get("until") != null else 0.0
	var ml = Engine.get_main_loop()
	var net = ml.root.get_node_or_null("Net") if ml is SceneTree else null
	if u > 0.0 and net != null and float(net.get("server_time0")) > 0.0:
		return clampf(u - float(net.server_now()), 2000.0, 3600000.0)
	return 60000.0



static func p24p_cure_item(req: String, ui) -> bool:
	var body = JSON.parse_string(req.substr(8))
	if not (body is Dictionary) or body.get("bagSlot") == null or ui == null or not ("macro" in ui) or ui.macro == null:
		return false
	var bag = ui.macro.get("bag")
	var i: = int(body.bagSlot)
	if not (bag is Array) or i < 0 or i >= bag.size() or not (bag[i] is Dictionary):
		return false
	var d: Dictionary = load("res://scripts/ui/item_db.gd").def(str(bag[i].get("itemId", "")))
	return d.get("cure") != null and bool(d.get("cure"))


static var _p24t_q = null







static func p45_reset_text(code: String, key: String, req: String, d: Dictionary) -> String:
	if not key.begins_with("err.reset.") and not req.begins_with("item.reset"):
		return ""
	var p: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
	match key:
		"err.reset.cooldown":
			var ms: = -1.0
			for src in [p, d]:
				if src.get("remainingMs") != null:
					ms = float(src.remainingMs)
					break
				if src.get("remainingSec") != null:
					ms = float(src.remainingSec) * 1000.0
					break
			return "You can use this scroll again in %s." % p45_left(ms) if ms > 0.0 else "This scroll is still recharging - try again later."
		"err.reset.not_in_town":
			return "Use the reset scroll in a town."
		"err.reset.in_combat":
			return "Not during combat - wait until the fight is over, then use the scroll."
		"err.reset.dead":
			return "Not while dead."
		"err.reset.in_event":
			return "Not during an event."
	var t: = text_of(code, key, d.get("params"))
	if t != "" and not (code in SKIP and key == ""):
		return t
	return "The reset scroll can't be used right now - nothing was changed."

static func p45_left(ms: float) -> String:
	var s: = int(ceil(ms / 1000.0))
	if s < 60:
		return "%d s" % maxi(1, s)
	var m: = int(ceil(s / 60.0))
	if m < 60:
		return "%d min" % m
	return "%d h %d min" % [m / 60, m % 60] if m % 60 != 0 else "%d h" % (m / 60)

static func p45_show(rk: String, text: String, ui, now_ms: int) -> String:
	if now_ms - int(_last.get(rk, -100000)) < RATE_MS:
		return ""
	if _last.size() > 128:
		_last.clear()
	_last[rk] = now_ms
	if ui != null and ui.has_method("toast"):
		ui.toast(text)
	return text




static func p47_text(key: String, p: Dictionary) -> String:
	match key:
		"err.res_scroll.blocked_event", "err.job.no_self_revive":
			return "The Resurrection Scroll works only while leveling in the field - not in events or in Job mode."
		"err.skill.obstacle":
			return "There is an obstacle between you and the target."
		"err.event.protected":
			return "Protected for %d s - you cannot attack yet" % maxi(1, int(ceil(float(p.get("secs", 1)))))
		"err.revive.wait":
			return "You can revive in %d s" % maxi(1, int(ceil(float(p.get("secs", 1)))))
		"err.mastery.total_cap":
			return "Mastery limit reached: %d points in total" % int(p.get("cap", 330))
		"err.skill.full_int":
			return "You need %d INT (full INT build) and level %d to use Snow Shield." % [int(p.get("need", 0)), int(p.get("level", 30))]
		"err.caravan.min":
			return "The smallest deposit is %s gold." % _p113_gold(p.get("gold", 0))
		"err.caravan.max":
			return "The largest deposit is %s gold." % _p113_gold(p.get("gold", 0))
		"err.job.cooldown":
			return "Wait %d s before switching job mode again." % maxi(1, int(ceil(float(p.get("secs", 1)))))
		"err.job.in_combat":
			return "Not during combat (%d s)." % maxi(1, int(ceil(float(p.get("secs", 1)))))
		"err.job.leave_wait":
			var lw: = maxi(60, int(float(p.get("secs", 60))))
			return "You can leave your job in %d h %02d min." % [lw / 3600, (lw % 3600) / 60]
		"err.job.channel":
			return "Job mode works only on channel %d (Activity)." % int(p.get("channel", 1))
		"err.pvp.target_protected":
			return "Protected (%d s)" % maxi(1, int(ceil(float(p.get("secs", 1)))))
	return ""







static func p69_text(code: String, key: String, req: String) -> String:
	var k: = key.to_lower()
	if req.begins_with("skill.cast") and (code == "ERR_REQ_WEAPON" or k == "err.skill.weapon" or k == "err.skill.wrong_weapon"
			or k == "err.skill.equipment"):
		var net = Engine.get_main_loop().root.get_node_or_null("Net") if Engine.get_main_loop() is SceneTree else null
		if net != null and net.has_method("p69_drop_waiting"):
			net.p69_drop_waiting("0x300D")
		return "You wear equipment which prohibits you from using the selected skill."
	return ""

static func _p113_gold(v) -> String:
	var s: = str(int(float(v) if (v is float or v is int) else 0.0))
	var out: = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


static func p208_text(code: String, key: String, params) -> String:
	var p: Dictionary = params if params is Dictionary else {}
	match key:
		"err.arena_coin.short":
			if p.get("need") != null:
				return "Not enough Arena Coin (%s needed, you have %s)." % [str(int(p.need)), str(int(p.get("have", 0)))]
			return "Not enough Arena Coin."
		"err.title.none":
			return "You have no title yet. The colour scroll was not used."
		"err.title.cooldown":
			var s: = int(p.get("secs", p.get("seconds", 0)))
			return "You can change your title again in %d s." % s if s > 0 else "You can change your title again in a moment."
		"err.title.same":
			return "You already have that title."
		"err.bag.full_qty":
			var n: = int(p.get("qty", p.get("count", 0)))
			return "Your bag has no room for %d of them." % n if n > 1 else "Your bag is full."
	var t = P208_TEXTS.get(key)
	if t != null:
		return str(t)
	return ""


const P208_TEXTS: = {
	"err.shop.race": "This shop does not sell to your race.", 
	"err.item.no_destroy": "Items cannot be destroyed.", 
	"err.item.no_drop": "Items cannot be dropped.", 
	"err.arena_coin.short": "Not enough Arena Coin.", 
	"err.title.no_title": "You have no title yet. The colour scroll was not used.", 
	"err.silk.not_enough": "Not enough silk.", 
	"err.silk.no_scroll": "The silk scroll is no longer in your bag.", 
	"err.silk.bad_serial": "This silk scroll cannot be used.", 
	"err.silk.already_redeemed": "This silk scroll has already been used.", 
	"err.inventory_full": "Your inventory is full.", 
	"err.equip.armor_mix": "Cannot be worn with your current armour type.", 
	"ERR_ARMOR_MIX": "Cannot be worn with your current armour type.", 
	"err.chest.gone": "That item is no longer in your chest.", 
	"err.chest.unknown_item": "That item cannot be claimed.", 
	"err.chest.failed": "The item could not be claimed. Please try again.", 
	"err.buff.not_cancellable": "This effect cannot be cancelled.", 
	"err.friend.blocked": "You cannot add a blocked player as a friend.", 
	"err.friend.failed": "The friend list could not be changed. Please try again.", 
	"err.block.reserved": "That name cannot be blocked.", 
	"err.block.not_blocked": "That player is not on your block list.", 
	"err.block.failed": "The block list could not be changed. Please try again.", 
	"err.balloon.active": "Cannot be used with the active balloon.", 
	"err.friend.not_found": "No character with that name exists.", 
	"err.friend.full": "Your friends list is full.", 
	"err.friend.self": "You cannot add yourself.", 
	"err.friend.exists": "That character is already on your friends list.", 
	"err.block.not_found": "No character with that name exists.", 
	"err.block.self": "You cannot block yourself.", 
	"err.block.full": "Your block list is full.", 
	"err.block.exists": "That character is already blocked.", 
	"err.chat.blocked": "You cannot chat with this character.", 
}




static func p_ucb_text(params) -> String:
	var c: = str((params as Dictionary).get("class", "")).strip_edges() if params is Dictionary else ""
	if c != "":
		var words: Array = []
		for w in c.split(" ", false):
			words.append(str({"CHN": "Chinese", "CH": "Chinese", "EUR": "European", "EU": "European"}.get(w.to_upper(), w)))
		return "Only %s characters can attack this unique." % " ".join(words)
	var srv: = str((params as Dictionary).get("text", (params as Dictionary).get("msg", ""))).strip_edges() if params is Dictionary else ""
	if srv != "":
		return srv
	return "Only characters of this unique’s class can attack it."






const P_TRADE_TEXT: = {
	"err.trade.channel1": "Trade is only on Channel 1.", 
	"err.trade.kit_large_only": "Only a Recovery Kit (Large) heals your transport.", 
	"err.trade.kit_only": "Only a Recovery Kit heals your transport.", 
	"err.trade.transport_full": "Your transport's HP is already full.", 
	"err.trade.no_other_mount": "You cannot ride another mount while your trade transport is out.", 
	"err.trade.ride_combat": "You were in combat - you can ride again shortly.", 
	"err.trade.channel_only": "Trade is only on Channel 1.", 
	"err.trade.daily_cap": "Trade limit reached.", 
	"err.trade.thief_cap": "Trade limit reached.", 
	"err.trade.full": "The transport is full.", 
	"err.trade.returning": "You cannot pick up trade goods while returning. Cancel the return first.", 
	"err.trade.transport_far": "Bring your transport within 3 m of the trader to sell.", 
	"err.trade.leash": "Your transport is too far behind - wait for it to catch up.", 
	"err.trade.no_teleport": "You cannot teleport while your transport is out.", 
	"err.trade.transport_out": "Your transport is still out.", 
	"err.trade.transport_zone": "You cannot summon your transport here.", 
	"err.trade.transport_job": "Only traders and thieves in job mode can summon a transport.", 
	"err.trade.cargo_aboard": "Unload the goods before dismissing the transport.", 
	"err.trade.mounted": "You are already riding your transport.", 
	"err.trade.mounted_other": "Get off your other mount first.", 
	"err.trade.not_mounted": "You are not riding your transport.", 
	"err.trade.pick_owner_only": "Only the trader who owns these goods can pick them up.", 
	"err.trade.pick_hunter": "Hunters cannot pick up trade goods.", 
	"err.trade.pick_job": "You need an active job to pick up trade goods.", 
	"err.trade.pick_not_own": "A trader can only pick up his own goods.", 
	"err.trade.pick_own": "You cannot steal your own goods.", 
	"err.trade.no_stolen": "You carry no stolen goods.", 
	"err.trade.td_here": "You are already at the Thief Village.", 
	"err.trade.stolen_aboard": "Sell your stolen goods first.", 
	"err.trade.stolen_special": "Stolen goods are sold at the Stolen Goods Dealer.", 
	"err.trade.bad_good": "That item is not sold here.", 
	"err.trade.no_trade_town": "Trade goods are sold in Donwhang now.", 
	"err.trade.wrong_town": "Trade goods sell only in Hotan (Specialty Trader Sanmok).", 
	"err.trade.bad_npc": "This NPC does not trade.", 
	"err.trade.bad_op": "That action is not possible.", 
	"err.trade.bad_qty": "Invalid amount.", 
	"err.trade.bad_slot": "That cargo slot is empty.", 
	"err.trade.busy": "Please try again.", 
	"err.trade.dead": "You cannot do that while dead.", 
	"err.trade.empty": "You have nothing to sell.", 
	"err.trade.no_drop": "Those goods are gone.", 
	"err.trade.not_thief": "Only thieves in job mode can do that.", 
	"err.trade.not_trader": "Only traders in job mode can sell here.", 
	"err.trade.off": "Trade is not available right now.", 
	"err.trade.gold": "Not enough gold.", 
	"err.trade.no_transport": "Summon your transport first.", 
	"err.busy.returning": "You are already returning to the Thief Village.", 
	"err.cos.no_transport": "Summon a transport first.", 
}

static func p_trade_text(key: String, params) -> String:
	if key.begins_with("err.mount.") and (key.contains("transport") or key.contains("trade") or key.contains("cos")):
		return "You cannot ride a horse while your trade transport is out."
	var p_rp: Dictionary = params if params is Dictionary else {}
	if key == "err.trade.kit_cooldown":
		var kt: = str(p_rp.get("text", "")).strip_edges()
		return kt if kt != "" else "Recovery kit: wait %.1f s." % maxf(0.1, float(p_rp.get("remainingMs", 1100)) / 1000.0)
	if key.begins_with("err.trade.") and key.contains("summon") and (p_rp.get("secs") != null or p_rp.get("seconds") != null or p_rp.get("leftMs") != null):
		var s0 = p_rp.get("secs", p_rp.get("seconds", null))
		if s0 == null:
			s0 = ceil(float(p_rp.leftMs) / 1000.0)
		return "You can summon your transport in %d s." % maxi(1, int(ceil(float(s0))))
	if (key.begins_with("err.trade.") or key.begins_with("err.mount.")) and (key.contains("ride") or key.contains("cooldown") or key.contains("combat")):
		var s_ = p_rp.get("secs", p_rp.get("seconds", null))
		if s_ == null and p_rp.get("leftMs", p_rp.get("inMs", null)) != null:
			s_ = ceil(float(p_rp.get("leftMs", p_rp.get("inMs"))) / 1000.0)
		if s_ != null:
			return "You can ride again in %d s." % maxi(1, int(s_))
	if not (key == "err.busy.returning" or key.begins_with("err.trade.") or key.begins_with("err.thief.") or key.begins_with("err.hunter.") or key.begins_with("err.cos.") or key.begins_with("err.transport.")):
		return ""
	var pp: Dictionary = params if params is Dictionary else {}
	match key:
		"err.trade.daily_cap", "err.trade.thief_cap":
			if pp.get("max") != null:
				return "Trade limit %d/%d" % [int(pp.get("used", pp.get("n", pp.get("count", pp.max)))), int(pp.max)]
		"err.trade.full":
			if pp.get("max") != null:
				return "The transport is full (%d goods)." % int(pp.max)
		"err.trade.transport_far":
			if pp.get("distance") != null:
				return "Bring your transport within %d m of the trader to sell (it is %.1f m away)." % [int(pp.get("max", 3)), float(pp.distance)]
		"err.trade.leash":
			if pp.get("max") != null:
				return "Your transport is more than %d m behind - wait for it to catch up." % int(pp.max)
	if P_TRADE_TEXT.has(key):
		return str(P_TRADE_TEXT[key])
	if EXTRA.has(key):
		return str(EXTRA[key])
	var p: Dictionary = params if params is Dictionary else {}
	for f in ["text", "msg", "message"]:
		var s: = str(p.get(f, "")).strip_edges()
		if s != "" and s != "<null>":
			return s
	var tail: = key.get_slice(".", key.get_slice_count(".") - 1).replace("_", " ")
	return "Trade: %s." % tail if tail != "" else ""




const P_SAFE_ERR: = {
	"err.trade.safe": "That trader is protected.", 
	"err.trade.safe_attacker": "You cannot attack while your trade is protected.", 
}

static func p_safe_err_text(key: String, d: Dictionary) -> String:
	var pp: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
	for src in [d, pp]:
		for f in ["text", "msg", "message"]:
			var s: = str(src.get(f, "")).strip_edges()
			if s != "" and s != "<null>":
				return s
	return str(P_SAFE_ERR[key])




const P_SRV_TEXT_KEYS: = ["err.res_scroll.blocked_event", "err.skill.needs_ally", "err.event.level", "err.zealot.level"]

static func p_srv_text(d: Dictionary) -> String:
	var pp: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
	for src in [pp, d]:
		for f in ["text", "msg", "message"]:
			var s: = str(src.get(f, "")).strip_edges()
			if s != "" and s != "<null>":
				return s
	return ""
