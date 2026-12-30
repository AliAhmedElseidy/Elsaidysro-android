extends Node




























signal changed(what: String)

const Db: = preload("res://scripts/ui/item_db.gd")

const TICK_S: = 0.25

const AUTO_REISSUE: = 1500.0
const MOVE_REISSUE: = 500.0
const RETURN_SLACK: = 5.0
const ATTACKER_REACH: = 50.0
const CHASE_SLACK: = 50.0
const RETURN_SCAN: = 15.0
const NO_HP_CHANGE: = 15000.0
const BL_SHORT: = 10000.0
const BL_LONG: = 30000.0
const CONTACT_REACH: = 8.0
const REACH_SLACK: = 0.0
const ARRIVE: = 2.0
const RECOVER_TRIES: = 3
const RECOVER_GAP: = 1500.0
const RECOVER_MOVED: = 1.5
const FAIL_WINDOW: = 60000.0
const FAIL_COUNT: = 4
const NOTICE_GAP: = 10000.0
const RETURN_AFTER: = 8000.0
const ROAM_AFTER: = 14000.0
const SWAP_WAIT: = 750.0
const SWAP_TRIES: = 3
const LO_PENDING_MS: = 3500.0
const LO_FAIL_BACKOFF_MS: = 15000.0
const BUF_REFRESH_MS: = 3000.0
const BUF_RETRY_MS: = 1200.0
const BUF_REVIVE_WAIT_MS: = 30000.0
const SAVE_MS: = 1.5

const CONDS: = ["champion", "giant", "unique", "special"]
const ATTACK_KINDS: = ["attack", "nuke", "debuff"]
const TOOLS: = ["profession_axe", "profession_pickaxe"]
const TWO_HANDED: = ["spear", "glavie", "bow", "eu_tsword", "eu_axe", "eu_dagger", "eu_crossbow", "eu_tstaff", "eu_harp", "profession_axe", "profession_pickaxe"]
const EQUIP_SLOTS: = ["weapon", "shield", "head", "shoulder", "chest", "gloves", "pants", "boots", 
	"avatarDress", "avatarHat", "avatarAttach", "earring", "necklace", "ringL", "ringR"]

const ST_CC: = ["fz", "st", "se", "stns"]
const ST_ITEM: = ["se", "stns"]
const ST_HEAL_INV: = ["zb"]
const BUF_HOSTILE: = ["attack", "nuke", "debuff", "imbue", "stealth", "passive"]
const BUF_ORDER: = {"revive": 0, "heal": 1, "mp": 2, "party": 3, "self": 4, "other": 5}
const BUF_ACT_STATUS: = {"revive": "reviving", "heal": "healing", "mp": "restoring", "party": "buffering", "self": "buffering", "other": "buffering"}


const SYS: = {
	"sys.macro.start": "Macro started.", 
	"sys.macro.end": "Macro stopped.", 
	"sys.macro.stall": "Macro can't run while your stall is open.", 
	"sys.macro.mounted": "Macro can't run while riding — dismount first.", 
	"sys.macro.nothing_to_do": "Macro: add attack skills or enable auto-attack first.", 
	"sys.macro.rr_limit": "Macro: died 3 times in 10 minutes at this spot - stopped (Return & resume).", 
	"sys.macro.no_targets": "Macro: no valid targets in the hunt area.", 
	"sys.macro.rebase": "Macro: path blocked — staying in the hunt area.", 
	"sys.macro.skill_dropped": "Macro: {name} cannot be cast with your current setup — trying again shortly.", 
	"sys.macro.buff_needs_weapon": "Macro: {name} needs a {weapon} — drag one into the buff list, above the skill.", 
	"sys.macro.buff_would_strip": "Macro: {name} would fade when switching back — skipped.", 
	"sys.macro.p376_party_off": "Macro: party buffs are ticked in Party Buff, but \"Buff party\" is off in Macro Options — nothing is cast on party members.", 
	"sys.macro.p376_link": "Macro: {name} for {member} is a link — it breaks when the macro switches back to {back}. It is given only while the {weapon} is in hand (fight with it to keep the link).", 
	"sys.macro.p372_hold": "Macro: {name} lasts only while a {weapon} is held — it ends when the macro switches back to {back}. To keep it, put the {weapon} in your Attack Loadout. Skipped.", 
	"sys.macro.weapon_missing": "Macro: {name} is not in your bag — trying again shortly.", 
	"sys.macro.weapon_failed": "Macro: could not equip {name} — trying again shortly.", 
	"sys.macro.speed_missing": "Macro: no {name} left in your bag — speed buff paused.", 
	"err.premium.required": "Requires an active premium subscription.", 
	"err.taction.no_mark": "You have no such point recorded yet.", 
}

var main: Node = null


var char_id = null
var cfg: = _macro_defaults()
var running: = false
var status: = "idle"
var target_name: = ""


var ap: = _ap_defaults()


var known: = {}
var cooldowns: = {}
var item_cd: = {}
var buffs: Array = []
var statuses: Array = []
var bag: Array = []
var equip: = {}
var premium_tier = null
var premium_exp: = 0.0
var stall_own: = false
var returning: = false
var self_mount = null
var gpet = null
var party = null
var zone_id: = ""
var cast_until: = 0.0
var attackers: = {}
var e = null
var fight_weapon = null


var lo_cfg = null
var lo_by_uid: = {}
var lo_pending = null
var lo_failed: = {}
var lo_warned: = {}
var lo_bot_block = null
var buf_tries: = {}
var buf_last_status: = ""


static var SK: = {}
static var GROUPS: = {}
static var WRANGE: = {}
static var AUTO_RANGE: = 2.5
static var SKG: = {}
var _sk_cache: = {}


var sent_log: Array = []
var sys_log: Array = []
var fake_ms: = -1.0
var net_enabled: = true
var _timer: Timer
var _save_gen: = {"macro": 0, "ap": 0}
var _save_pending: = {"macro": false, "ap": false}
var _last_hold: = 0.0
var _net: Node = null

func _ready() -> void :
	_load_data()
	_timer = Timer.new()
	_timer.wait_time = TICK_S
	_timer.one_shot = false
	_timer.timeout.connect(_tick)
	add_child(_timer)
	_net = get_node_or_null("/root/Net")
	if _net and net_enabled:
		_net.frame.connect(_on_frame)
	load("res://scripts/ui/item_cd.gd").ready = item_cd

static func _load_data() -> void :
	if not SK.is_empty():
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/macro_skills.json"))
	if j is Dictionary:
		SK = j.get("skills", {})
		GROUPS = j.get("groups", {})
		WRANGE = j.get("weaponRange", {})
		AUTO_RANGE = float(j.get("autoRangeU", 2.5))
	var g = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_groups.json"))
	if g is Dictionary:
		SKG = g

func _now() -> float:
	return fake_ms if fake_ms >= 0.0 else float(Time.get_ticks_msec())

func _snow() -> float:
	return fake_ms if fake_ms >= 0.0 or _net == null else float(_net.server_now())

func _send(t: String, d: Dictionary) -> void :
	if _p19r_dead_block(t):
		return


	if UiRoot.instance != null and UiRoot.instance.stall_frozen():
		if has_method("stop") and bool(get("running")):
			call_deferred("stop")
		return
	sent_log.append([t, d])
	p24q_sent(t, d)
	if sent_log.size() > 256:
		sent_log.pop_front()
	if net_enabled and _net != null:
		if (t == "move.click" or t == "move.stop") and not d.has("s") and main != null and main.has_method("mv_stamp"):
			d = main.mv_stamp(t, d)
		_net.send(t, d)
		p24t_mark_sent()

func _sys(key: String, params: = {}) -> void :
	if key == "":
		return
	var s: String = SYS.get(key, key)
	for p in params:
		s = s.replace("{%s}" % p, str(params[p]))
	sys_log.append(s)
	if main and main.get("hud") != null and main.hud.get("chat_lines") is Array:
		main.hud.chat_lines.append(["system", s])
		if main.hud.chat_lines.size() > 50:
			main.hud.chat_lines.pop_front()
		main.hud.queue_redraw()


static func _macro_defaults() -> Dictionary:
	return {"attack": [], "buffs": [], "radiusU": 30, "skipChampions": false, "skipGiants": false, "skipUniques": true, 
		"autoAttackFiller": true, "roam": true, "noLimit": false, "speedItem": null, "returnResume": false, "ammoRebuy": false, 
		"autoBerserk": false, "autoDevil": false, "dontAttack": false, "autoAcceptRes": false, "autoRes": false, "useResScroll": false}

static func _k0(v) -> bool:
	return v is String and v.length() > 0 and v.length() <= 64

static func _entry(v):
	if not (v is Dictionary):
		return null
	var c = v.get("cond")
	var cond = c if c in CONDS else null
	var t: = str(v.get("t", ""))
	var out = null
	if t == "auto":
		out = {"t": "auto"}
	elif (t == "skill" or t == "weapon") and _k0(v.get("id")):
		out = {"t": t, "id": str(v.id)}
	if out != null and cond != null:
		out.cond = cond
	return out

static func _entries(v) -> Array:
	var out: Array = []
	if v is Array:
		for x in v:
			var en = _entry(x)
			if en != null and out.size() < 12:
				out.append(en)
	return out

static func _legacy_ids(v) -> Array:
	var out: Array = []
	if v is Array:
		for x in v:
			if _k0(x) and out.size() < 12:
				out.append({"t": "auto"} if x == "__auto" else {"t": "skill", "id": x})
	return out

static func _parse_macro(v) -> Dictionary:
	var d: = _macro_defaults()
	if not (v is Dictionary):
		return d
	var r: = 30
	if (v.get("radiusU") is float or v.get("radiusU") is int) and is_finite(float(v.radiusU)):
		r = clampi(int(round(float(v.radiusU))), 10, 150)
	d.attack = _entries(v.attack2) if v.get("attack2") is Array else _legacy_ids(v.get("attack"))
	d.buffs = _entries(v.buffs2) if v.get("buffs2") is Array else _legacy_ids(v.get("buffs"))
	d.radiusU = r
	d.skipChampions = v.get("skipChampions") == true
	d.skipGiants = v.get("skipGiants") == true
	d.skipUniques = v.get("skipUniques") != false
	d.autoAttackFiller = v.get("autoAttackFiller") != false
	d.roam = false
	d.noLimit = v.get("noLimit") == true
	d.returnResume = false
	d.ammoRebuy = false
	d.autoBerserk = v.get("autoBerserk") == true
	d.autoDevil = v.get("autoDevil") == true
	d.autoPick = v.get("autoPick") != false
	d.petAttack = v.get("petAttack") != false
	d.speedItem = null
	for kk in P20P_KEYS:
		d[kk] = v.get(kk) == true
	return d

func hydrate_macro(cid, raw) -> void :
	char_id = cid
	cfg = _parse_macro(raw)
	_p20p_local_merge(cid, raw)
	if p85_normalize():
		_save_later("macro")
	if raw is Dictionary and (_k0(raw.get("speedItem")) or raw.get("returnResume") == true or raw.get("ammoRebuy") == true):
		_save_later("macro")
	changed.emit("cfg")

static func _ids_of(list: Array) -> Array:
	var out: Array = []
	for n in list:
		if n.t == "skill":
			out.append(n.id)
		elif n.t == "auto":
			out.append("__auto")
	return out

func serialize_macro() -> Dictionary:
	var o: = {"v": 1, "attack": _ids_of(cfg.attack), "buffs": _ids_of(cfg.buffs), "attack2": cfg.attack.duplicate(true), 
		"buffs2": cfg.buffs.duplicate(true), "radiusU": cfg.radiusU, "skipChampions": cfg.skipChampions, "skipGiants": cfg.skipGiants, 
		"skipUniques": cfg.skipUniques, "autoAttackFiller": cfg.autoAttackFiller, "roam": cfg.roam, "noLimit": cfg.noLimit, 
		"returnResume": false, "ammoRebuy": false, 
		"autoBerserk": cfg.get("autoBerserk", false), "autoDevil": cfg.get("autoDevil", false), 
		"autoPick": bool(cfg.get("autoPick", true)), "petAttack": bool(cfg.get("petAttack", true))}
	for kk in P20P_KEYS:
		o[kk] = bool(cfg.get(kk, false))
	return o

func set_list(which: String, list: Array) -> void :
	cfg[which] = _entries(list)
	changed.emit("cfg")
	_save_later("macro")

func set_config(patch: Dictionary) -> void :
	var m: = cfg.duplicate(true)
	m.merge(patch, true)
	m.attack2 = []
	m.buffs2 = []
	var r: = _parse_macro(m)
	for kk in ["radiusU", "skipChampions", "skipGiants", "skipUniques", "autoAttackFiller", "roam", "noLimit", "speedItem", "returnResume", "ammoRebuy", 
			"autoBerserk", "autoDevil", "autoPick", "petAttack"] + P20P_KEYS:
		cfg[kk] = r[kk]
	_p20p_local_save()
	changed.emit("cfg")
	_save_later("macro")


static func _ap_defaults() -> Dictionary:
	return {"hp": {"itemDefId": null, "enabled": false, "thresholdPct": 50}, "mp": {"itemDefId": null, "enabled": false, "thresholdPct": 50}, 
		"pill": {"itemDefId": null, "enabled": true}, "pillPur": {"itemDefId": null, "enabled": true}, "petHp": {"itemDefId": null, "enabled": false, "thresholdPct": 50, "target": "growth"}, 
		"petHgp": {"itemDefId": null, "enabled": false, "thresholdPct": 30}, 
		"petRevive": {"itemDefId": null, "enabled": true}, 
		"petCure": {"enabled": true}, 
		"vigor": {"itemDefId": null, "hpEnabled": true, "hpThresholdPct": 30, "mpEnabled": true, "mpThresholdPct": 30}}

static func _pct(v, dflt: int) -> int:
	return clampi(int(round(float(v))), 10, 90) if (v is float or v is int) and is_finite(float(v)) else dflt

static func _v2(v):
	if not (v is Dictionary):
		return null
	return {"itemDefId": str(v.itemDefId) if v.get("itemDefId") is String else null, "enabled": v.get("enabled") == true, 
		"thresholdPct": _pct(v.get("thresholdPct"), 50)}

func hydrate_ap(cid, raw) -> void :
	var d: = _ap_defaults()
	if raw is Dictionary:
		for kk in ["hp", "mp"]:
			var s = _v2(raw.get(kk))
			if s != null:
				d[kk] = s
		if raw.get("pill") is Dictionary:
			d.pill = {"itemDefId": str(raw.pill.itemDefId) if raw.pill.get("itemDefId") is String else null, "enabled": raw.pill.get("enabled") == true}
			if raw.pill.get("userSet") == true:
				d.pill.userSet = true
			elif d.pill.itemDefId == null:
				d.pill.enabled = true
		var ph = _v2(raw.get("petHp"))
		if ph != null:
			ph.target = str(raw.petHp.get("target")) if str(raw.petHp.get("target")) in ["mount", "trans"] else "growth"
			d.petHp = ph
		var pg = _v2(raw.get("petHgp"))
		if pg != null:
			d.petHgp = pg
		if raw.get("petCure") is Dictionary:
			d.petCure = {"enabled": raw.petCure.get("enabled") != false}
		if raw.get("petRevive") is Dictionary:
			d.petRevive = {"itemDefId": str(raw.petRevive.itemDefId) if raw.petRevive.get("itemDefId") is String else null, 
				"enabled": raw.petRevive.get("enabled") != false}
		var vg = raw.get("vigor")
		if vg is Dictionary:
			d.vigor = {"itemDefId": str(vg.itemDefId) if vg.get("itemDefId") is String else null, "hpEnabled": vg.get("hpEnabled") == true, 
				"hpThresholdPct": _pct(vg.get("hpThresholdPct"), 30), "mpEnabled": vg.get("mpEnabled") == true, 
				"mpThresholdPct": _pct(vg.get("mpThresholdPct"), 30)}
	p157_hydrate(d, raw)
	print("JOBSRO p22b ap.pill raw %s -> %s" % [JSON.stringify(raw.get("pill")) if raw is Dictionary else "none", JSON.stringify(d.pill)])
	d["enabled"] = not (raw is Dictionary and raw.get("enabled") == false)
	ap = d
	changed.emit("ap")
	_update_timer()

func serialize_ap() -> Dictionary:
	return {"v": 1, "enabled": ap.get("enabled", true) != false, "hp": ap.hp.duplicate(), "mp": ap.mp.duplicate(), "pill": ap.pill.duplicate(), "pillPur": ap.get("pillPur", {"itemDefId": null, "enabled": true}).duplicate(), "petHp": ap.petHp.duplicate(), 
		"petHgp": ap.petHgp.duplicate(), "vigor": ap.vigor.duplicate(), "petRevive": ap.get("petRevive", {"itemDefId": null, "enabled": true}).duplicate(), "petCure": ap.get("petCure", {"enabled": true}).duplicate()}


func set_ap(slot: String, patch: Dictionary) -> void :
	var cur: Dictionary = ap[slot].duplicate()
	cur.merge(patch, true)
	ap[slot] = cur
	changed.emit("ap")
	_save_later("ap")
	_update_timer()

func _ap_any() -> bool:
	if ap.get("enabled", true) == false:
		return false
	return (ap.hp.enabled and ap.hp.itemDefId != null) or (ap.mp.enabled and ap.mp.itemDefId != null)\
	or (ap.vigor.itemDefId != null and (ap.vigor.hpEnabled or ap.vigor.mpEnabled)) or ap.pill.enabled or bool(ap.get("pillPur", {}).get("enabled", false))\
	or (ap.petHp.enabled and ap.petHp.itemDefId != null) or (ap.petHgp.enabled and ap.petHgp.itemDefId != null)\
	or p_cure_on()


func _save_later(which: String) -> void :
	_p23b_device_save()
	_save_gen[which] += 1
	_save_pending[which] = true
	var g: int = _save_gen[which]
	if not is_inside_tree():
		return
	await get_tree().create_timer(SAVE_MS).timeout
	if _save_gen[which] == g and _save_pending[which]:
		_flush_save(which)

func _flush_save(which: String) -> void :
	_save_pending[which] = false
	if char_id == null:
		return
	if which == "macro":
		_send("macro.save", serialize_macro())
	else:
		_send("autopotion.save", serialize_ap())

func flush_saves() -> void :
	for w in ["macro", "ap"]:
		if _save_pending[w]:
			_flush_save(w)


func _on_frame(t: String, d) -> void :
	if d is Dictionary:
		p24x_frame(t, d)
	if not (d is Dictionary):
		return
	_p19u_vitals(t, d)
	_p19v_frame(t)
	p20p_on_frame(t, d)
	_p23b_frame(t)
	p_relog_frame(t, d)
	if t == "auto.stop" and _is_self(d.get("id")) and e is Dictionary:
		e.lastAttackIssue = 0.0
	match t:
		"zone.init":
			_dead_seen.clear()
			p24y_reset()
			var s = d.get("self")
			var zid: = str(d.get("zoneId", ""))
			if s is Dictionary:
				if running and char_id != null and s.get("charId") != null and str(s.charId) != str(char_id):
					_stop_silent()
				elif running and zone_id != "" and zid != zone_id and not _rr_active():
					e.p361_reanchor = true
				zone_id = zid
				known.clear()
				for kk in s.get("knownSkills", []):
					known[str(kk)] = true
				_sk_cache.clear()
				cooldowns.clear()
				for c in s.get("cooldowns", []):
					if c is Dictionary:
						p23y_cd(str(c.get("groupId", "")), float(c.get("readyAt", 0)))
				buffs = s.buffs if s.get("buffs") is Array else []
				statuses = s.statuses if s.get("statuses") is Array else []
				premium_tier = s.get("premiumTier")
				premium_exp = float(s.get("premiumExpiresAt", 0)) if s.get("premiumExpiresAt") != null else 0.0
				var inv = s.get("inventory")
				if inv is Dictionary:
					bag = inv.get("bag", []) if inv.get("bag") is Array else []
					equip = inv.get("equip", {}) if inv.get("equip") is Dictionary else {}
				_potion_cd_hydrate(s.get("potionCooldowns"))

				if _save_pending.ap:
					_flush_save("ap")
				else:
					hydrate_ap(s.get("charId"), s.get("autoPotion"))
				if _save_pending.macro:
					_flush_save("macro")
				else:
					hydrate_macro(s.get("charId"), s.get("macro"))
				if not Net.k8_active:
					_p23b_device_load(s.get("charId"), s.get("macro"), s.get("autoPotion"))
				char_id = s.get("charId")

				lo_pending = null
				lo_failed.clear()
				lo_bot_block = null
				_lo_inv()
				if is_inside_tree():
					get_tree().create_timer(0.6).timeout.connect( func(): _send("loadout.get", {}))
				if running and e != null and main and main.get("self_ent") != null:
					_rebase(e)

			_update_timer.call_deferred()
		"skills.update":
			known.clear()
			for kk in d.get("known", []):
				known[str(kk)] = true
			_sk_cache.clear()
			if d.get("maxTargetLevel") is Dictionary:
				_p20p_mtl = d.maxTargetLevel
		"cast.ok":
			p23y_cd(str(d.get("groupId", "")), float(d.get("readyAt", 0)))
			if not bool(d.get("shared", false)):
				_p21h_last_ok = {"gid": str(d.get("groupId", "")), "at": _now()}
		"buffs.update":
			if _is_self(d.get("id")) and d.get("buffs") is Array:
				_p20zi_track(int(main.self_id) if main else -1, buffs, d.buffs)
				buffs = d.buffs
			elif d.get("id") != null and d.get("buffs") is Array and _in_party(int(d.id)):
				_p20zi_track(int(d.id), _p20p_mbuffs.get(int(d.id), []), d.buffs)
				_p20p_mbuffs[int(d.id)] = d.buffs
		"statuses.update":
			if _is_self(d.get("id")) and not (d.get("statuses") is Array) and d.get("removed") is Array:
				var p212_rm: = {}
				for x in d.removed:
					if x is Dictionary and x.get("code") != null:
						p212_rm[str(x.code)] = true
				statuses = statuses.filter( func(st): return not (st is Dictionary and p212_rm.has(str(st.get("code", "")))))
			if _is_self(d.get("id")) and d.get("statuses") is Array:
				statuses = d.statuses
				_p22b_seen()
				if _in_world() and _gameplay_ready() and not _self_dead() and not _item_locked():
					_p22b_pills()
		"potion.cooldown":
			_cd_from_server(d)
		"inv.update":
			if d.get("bag") is Array:
				_potion_used_from(bag, d.bag)
				bag = d.bag
			if d.get("equip") is Dictionary:
				equip = d.equip
				p371_swap_done()
				_p18h_swap_landed()
			_lo_inv()
			changed.emit("inv")
			_ammo_after_inv()
		"ammo.low":
			if running:
				var aq: = int(d.get("qty", 0))
				_sys_text("Macro: %s running low (%d left)." % ["bolts" if str(d.get("itemId", "")).begins_with("bolt") else "arrows", aq])
		"premium.update":
			premium_tier = d.get("tier")
			premium_exp = float(d.get("expiresAt", 0)) if d.get("expiresAt") != null else 0.0
		"stall.own":
			stall_own = d.get("stall") is Dictionary
		"return.begin":
			returning = true
		"return.end":
			returning = false
		"mount.update":
			if _is_self(d.get("id")):
				self_mount = d.get("mount")
				p_ride_line_reset()
		"gpet.state":
			gpet = d
		"pet.state":
			_p24y_pick = d
			p_pet_note(d)
		"party.update":
			party = d
			p_party_seen = true
			p_party_prune()
			p354_party_rows(d)
			changed.emit("party")
		"party.left":
			party = null
			p_party_seen = true
			p_party_prune()
			changed.emit("party")
		"cast.start":
			if _is_self(d.get("id")):


				if d.get("lockUntil") != null:
					cast_until = p24x_local(float(d.lockUntil))
				else:
					cast_until = maxf(cast_until, _now() + float(d.get("castMs", 0)) + float(sk(d.get("groupId", "")).get("a", 0)))
					p24t_lock(d, float(d.get("castMs", 0)) + float(sk(d.get("groupId", "")).get("a", 0)))
				p24q_ev("castStart", "gid %s tid %s castMs %s" % [str(d.get("groupId")), str(d.get("targetId")), str(d.get("castMs"))])
		"cast.cancel":
			if _is_self(d.get("id")):
				cast_until = 0.0
		"combat.event":

			if d.get("dstHp") != null and float(d.dstHp) <= 0.0 and d.get("dst") != null and not _is_self(d.get("dst")):
				_dead_seen[int(d.dst)] = _now()
				p24q_kill(d)
				p24r_kill_seen(int(d.dst))
				if _dead_seen.size() > 256:
					_dead_seen.clear()

			if _is_self(d.get("dst")) and str(d.get("kind", "")) != "heal":
				var src = _ent(d.get("src"))
				if src != null and str(src.kind) == "monster":
					attackers[int(d.src)] = _now()
		"combat.monsterAction":
			if _is_self(d.get("targetId")):
				attackers[int(d.get("id", d.get("src", -1)))] = _now()
		"state.delta":

			for added in d.get("add", []):
				if added is Dictionary and added.get("id") != null and not bool(added.get("dead", false)) and float(added.get("hp", 0)) > 0.0:
					_dead_seen.erase(int(added.id))
			for id in d.get("rem", []):
				attackers.erase(int(id))
				_p20p_mbuffs.erase(int(id))
		"buff.ended":
			p354_buff_ended(d)
		"cast.queued":
			_on_queued(d)
		"err":
			p25b_refused(d)
			p24y_err(d)
			p212_pill_refused(d)
			_potion_backoff(d)
			_busy_backoff(d)
			_p18h_weapon_refusal(d)
			_p19c_equip_refusal(d)
			p383_refusal(d)
			p368_refusal(d)
			if str(d.get("key", "")) == "err.ammo.empty" or (_ammo != null and str(_ammo.phase) == "buy" and str(d.get("code", "")) in ["ERR_RANGE", "ERR_NO_GOLD", "ERR_BAG_FULL", "ERR_NOT_FOUND", "ERR_VALIDATION"]):
				if _ammo_err(d):
					return
			_p20p_err(d)
			_p20zm_cooldown_refusal(d)
			p37_busy_refusal(d)
			_p21e_speed_refusal(d)
			if str(d.get("key", "")) == "err.event.protected":
				var pp = d.get("params") if d.get("params") is Dictionary else {}
				_p20zr_hold_until = _now() + maxf(1.0, float(pp.get("secs", 1))) * 1000.0 + 300.0
			if not _rr_reject(d):
				_on_reject(d)
		"inv.loadout.result":
			_lo_on_result(d)
		"loadout.cfg":
			lo_cfg = d.get("cfg") if d.get("cfg") is Dictionary else null
			if lo_cfg is Dictionary and lo_cfg.get("bot") is Dictionary and str(lo_cfg.bot.get("mode", "")) == "buffer":
				lo_cfg.bot.mode = "attack"
				lo_save()
			_lo_settle()
			changed.emit("loadout")

func _is_self(id) -> bool:
	return id != null and main != null and int(id) == int(main.self_id)


func _ent(id):
	if id == null or main == null:
		return null
	return main.ents.get(int(id))

func _self():
	return main.self_ent if main != null else null

func _self_pos() -> Vector2:
	var se = _self()
	return Vector2(se.bx, se.bz) if se != null else Vector2.ZERO

static func _dist(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b)

func _in_world() -> bool:
	return main != null and bool(main.online) and main.self_ent != null

func _gameplay_ready() -> bool:
	return _in_world() and not bool(main.get("_loading"))

func _self_dead() -> bool:
	var se = _self()
	return se == null or bool(se.dead)

func _mounted() -> bool:
	return self_mount != null

func _premium() -> bool:
	var ms: = Time.get_unix_time_from_system() * 1000.0 if fake_ms < 0.0 else fake_ms
	return premium_tier != null and str(premium_tier) != "" and premium_exp > ms

func _status_on(codes: Array) -> bool:
	var t: = _snow()
	for s in statuses:
		if s is Dictionary and float(s.get("expiresAt", 0)) > t and str(s.get("code", "")) in codes:
			return true
	return false

func _cc_locked() -> bool:
	return _status_on(ST_CC) or p49_cc_open()

func _item_locked() -> bool:
	return _status_on(ST_ITEM)

func _heal_inverted() -> bool:
	return _status_on(ST_HEAL_INV)

func _casting() -> bool:
	return _now() < cast_until

func _rooted() -> bool:
	for b in buffs:
		if b is Dictionary and b.get("pool") != null:
			return true
	return false

func _target_ui() -> int:
	if main == null:
		return -1
	if main.has_method("_live_target"):
		return int(main._live_target())
	return int(main.target_id)

func _set_target(id) -> void :
	if main != null:
		main.target_id = -1 if id == null else int(id)

func _face(id: int) -> void :
	if main != null and main.has_method("_face") and main.self_ent != null:
		main._face(main.self_ent, id)


static func _idef(item_id) -> Dictionary:
	return Db.def(str(item_id)) if item_id != null else {}

static func _wtype(item_id):
	var d: = _idef(item_id)
	return str(d.weaponType) if str(d.get("type", "")) == "weapon" and d.get("weaponType") != null else null

func _cur_wtype():
	var w = equip.get("weapon")
	return _wtype(w.itemId) if w is Dictionary else null

func _has_shield() -> bool:
	var s = equip.get("shield")
	return s is Dictionary and str(_idef(s.itemId).get("type", "")) == "shield"

func _stack_of(item_id):
	var w = equip.get("weapon")
	if w is Dictionary and str(w.itemId) == str(item_id):
		return w
	for st in bag:
		if st is Dictionary and str(st.get("itemId", "")) == str(item_id):
			return st
	return null

func _bag_index(item_id) -> int:
	for i in bag.size():
		if bag[i] is Dictionary and str(bag[i].get("itemId", "")) == str(item_id):
			return i
	return -1

func item_count(item_id) -> int:
	var n: = 0
	for st in bag:
		if st is Dictionary and str(st.get("itemId", "")) == str(item_id):
			n += int(st.get("qty", 1))
	return n

func sk(gid) -> Dictionary:
	_load_data()
	var g: = str(gid)
	if _sk_cache.has(g):
		return _sk_cache[g]
	var out: = {}
	var ids: Array = GROUPS.get(g, [])
	for i in range(ids.size() - 1, -1, -1):
		if known.has(ids[i]):
			out = SK.get(ids[i], {})
			break
	_sk_cache[g] = out
	return out

static func skill_name(gid) -> String:
	return str(SKG.get(str(gid), {}).get("name", gid))

static func skill_icon(gid) -> String:
	return str(SKG.get(str(gid), {}).get("icon", ""))

static func _wok(d: Dictionary, wt) -> bool:
	if not d.has("w"):
		return true
	return wt != null and wt in d.w

func _mp_cost(d: Dictionary) -> float:
	var disc: = 0.0
	if main != null and main.get("self_info") is Dictionary and main.self_info.get("derived") is Dictionary:
		disc = float(main.self_info.derived.get("mpDiscountPct", 0))
	return float(d.get("mp", 0)) * maxf(0.0, 1.0 - disc / 100.0)

func _hp_cost(d: Dictionary) -> float:
	var n: = float(d.get("hc", 0))
	var r: = float(d.get("hcp", 0))
	return n if r <= 0.0 else n + floor(float(main.max_hp) * r / 100.0)




static var _song_area: = {}

func _song_near() -> bool:
	_load_data()
	if _song_area.is_empty():
		for k in SK:
			var r: Dictionary = SK[k]
			if int(r.get("isong", 0)) == 1:
				_song_area[str(r.g)] = maxf(float(_song_area.get(str(r.g), 0.0)), _buf_area(r))
	var bf = load("res://scripts/fx/buff_fx.gd").instance
	if bf == null or main == null or main.self_ent == null:
		return false
	var me = main.self_ent
	for id in bf.buffs:
		var e = _ent(id)
		if e == null or bool(e.get("dead")):
			continue
		for g in bf.buffs[id]:
			if not _song_area.has(str(g)):
				continue
			if int(id) == int(main.self_id):
				return true
			var area: = float(_song_area[str(g)])
			if area <= 0.0 or Vector2(float(e.bx) - float(me.bx), float(e.bz) - float(me.bz)).length() <= area:
				return true
	return false

func _r1(d: Dictionary, tid) -> bool:
	if str(d.get("t", "")) != "ally":
		return true
	if tid != null and int(tid) >= 0 and int(tid) != int(main.self_id):
		var n = _ent(tid)
		if n != null and str(n.kind) == "player" and not bool(n.dead) and (int(d.get("tfa", -1)) == 1 or _in_party(int(tid))):
			return true
	return int(d.get("tfs", -1)) != 0

func _in_party(eid: int) -> bool:
	if party is Dictionary and party.get("members") is Array:
		for m in party.members:
			if m is Dictionary and int(m.get("entityId", -1)) == eid:
				return true
	return false

const CUR: = "@cur"


func _ready_skill(gid, wt = CUR) -> bool:
	if _self_dead() or _cc_locked() or _mounted():
		return false
	var r: = sk(gid)
	if r.is_empty() or str(r.k) == "passive" or (_casting() and str(r.k) != "imbue") or _snow() < float(cooldowns.get(str(gid), 0)) + P25B_READY_PAD:
		return false
	var i = _cur_wtype() if typeof(wt) == TYPE_STRING and wt == CUR else wt
	if (i != null and i in TOOLS) or not _wok(r, i) or (r.has("sh") and not _has_shield()) or r.has("dis") or stall_own\
	or float(main.hp) < _hp_cost(r) or not _r1(r, _target_ui() if _target_ui() >= 0 else null) or (r.has("song") and not _song_near()):
		return false
	return float(main.mp) >= _mp_cost(r)


func _cannot(gid, weapon_item) -> bool:
	var n: = sk(gid)
	if n.is_empty() or str(n.k) == "passive" or n.has("dis") or not _wok(n, _wtype(weapon_item) if weapon_item != null else _cur_wtype()):
		return true
	if n.has("w"):
		var st = _stack_of(weapon_item) if weapon_item != null else equip.get("weapon")
		if st is Dictionary and float(st.get("dur", 1)) <= 0.0:
			return true
	return n.has("sh") and not _has_shield()

func _intrinsic(gid) -> bool:
	var t: = sk(gid)
	return t.is_empty() or str(t.k) == "passive" or t.has("dis")


func _needs_weapon_text(gid, weapon_item):
	if weapon_item != null:
		return null
	var n: = sk(gid)
	if n.is_empty() or not n.has("w") or _wok(n, _cur_wtype()):
		return null
	for st in bag:
		var t = _wtype(st.itemId) if st is Dictionary else null
		if t != null and t in n.w:
			var names: Array = []
			for w in n.w:
				names.append(str(Db.MMI_WEAPON.get(w, w)))
			return " / ".join(names)
	return null

func _drop_skill(gid, key: = "sys.macro.skill_dropped", params: = {}) -> void :
	if e.dropped.has(gid):
		return
	e.dropped[gid] = _snow() + P366_RETRY_MS
	if p366_told.has("sk:" + str(gid)):
		return
	p366_told["sk:" + str(gid)] = true
	var p: = {"name": skill_name(gid)}
	p.merge(params, true)
	_sys(key, p)

func _drop_weapon(item_id, key: String) -> void :
	if p366_dropped(item_id):
		return
	e.droppedWeapons[item_id] = _snow() + P366_RETRY_MS
	if not p366_told.has(item_id):
		p366_told[item_id] = true
		_sys(key, {"name": str(_idef(item_id).get("name", item_id))})

func _w2(item_id) -> bool:
	return not p366_dropped(item_id) and _stack_of(item_id) != null


func _cast(gid, tid = null) -> void :
	if _self_dead():
		return
	if main != null and main.has_method("p355_world_wait") and main.p355_world_wait():
		return
	if _cc_locked():
		return
	if e != null and _p18j_blocked(str(gid)):
		return
	var r: = sk(gid)
	if r.is_empty() or str(r.k) == "passive":
		return
	if _snow() < float(cooldowns.get(str(gid), 0)):
		return
	if float(main.mp) < _mp_cost(r) or float(main.hp) < _hp_cost(r):
		return
	var cw = _cur_wtype()
	if cw != null and cw in TOOLS:
		return
	if not _wok(r, cw) or (r.has("sh") and not _has_shield()) or r.has("dis"):
		return
	var d: = {"groupId": str(gid)}
	if tid != null:
		d.targetId = int(tid)
	if str(r.k) != "imbue" and running and e != null:
		var has_auto: = false
		for x in cfg.attack:
			if x.t == "auto":
				has_auto = true
		if not has_auto:
			d.noAuto = true
	var p25b_prev: = cast_until
	if tid != null:
		p360_cast_at = _now()
	if _buf_area(r) > 0.0:
		p354_area_cast[str(gid)] = _snow()
	_send("skill.cast", d)

	var lock: = float(r.get("c", 0)) + float(r.get("a", 0))
	cast_until = maxf(cast_until, _now() + lock)
	p25b_mark(p25b_prev)
	if str(r.t) != "self" and tid != null:
		_face(int(tid))

func _attack_core(id: int) -> void :
	_send("combat.attack", {"id": id})
	if not _casting():
		_face(id)


func _use_item(i: int) -> bool:
	var st = bag[i] if i >= 0 and i < bag.size() else null
	var n: = _idef(st.itemId) if st is Dictionary else {}
	if str(n.get("type", "")) != "consumable":
		return false
	return potion_send(i, true) == "sent"

func _use_pet_item(i: int, target: String) -> bool:
	var st = bag[i] if i >= 0 and i < bag.size() else null
	var r: = _idef(st.itemId) if st is Dictionary else {}
	if str(r.get("type", "")) != "petConsumable":
		return false
	var key: = "gpet.%s" % str(r.get("action", ""))
	if _snow() < float(item_cd.get(key, 0)):
		return false
	_send("inv.use", {"bagSlot": i, "petTarget": target})
	item_cd[key] = _snow() + float(r.get("cooldownMs", 0))
	return true


func _equip_from_bag(i: int) -> bool:
	var st = bag[i] if i >= 0 and i < bag.size() else null
	if not (st is Dictionary):
		return false
	var r: = _idef(st.itemId)
	if not Db.is_equippable(r):
		return false
	var wt = r.get("weaponType")
	if str(r.get("type", "")) == "weapon" and wt in TOOLS:
		return false
	var slot: = str(r.get("slot", ""))
	if slot == "ring":
		slot = "ringL" if not (equip.get("ringL") is Dictionary) or equip.get("ringR") is Dictionary else "ringR"
	var si: = EQUIP_SLOTS.find(slot)
	if si < 0:
		return false
	_send("inv.move", {"from": {"c": "bag", "i": i}, "to": {"c": "equip", "i": si}})
	return true


func _update_timer() -> void :
	if _timer == null:
		return
	var want: = _in_world() and (running or _ap_any() or lo_pending != null)
	if want and _timer.is_stopped():
		_timer.start()
	elif not want and not _timer.is_stopped():
		_timer.stop()

func _tick() -> void :
	p366_expire()
	if not _in_world():
		if running and not _rr_active():
			p361_pause("offline")
		_update_timer()
		return
	_potion_tick()
	if running:
		p_relog_beat()
	_p20zj_radius_log()
	p_party_solo_check()
	if running:

		var hud = main.get("hud")
		if hud != null and hud.get("joy_vec") is Vector2 and (hud.joy_vec as Vector2).length() > 0.15:
			if _now() - _last_hold > 250.0:
				_last_hold = _now()
				hold()
		_engine_tick()
	_lo_settle()


func _potion_tick() -> void :
	if ap.get("enabled", true) == false:
		return
	var blocked: = ""
	if not _gameplay_ready(): blocked = "not_ready"
	elif _self_dead(): blocked = "dead"
	elif _item_locked(): blocked = "locked"
	if blocked != "":
		for slot in ["hp", "mp", "vigor", "pill", "petHp", "petHgp"]:
			_pot_trace(slot, "skipped", blocked)
		return
	var inv: = _heal_inverted()
	for slot in ["hp", "mp", "vigor", "pill"]:
		if slot == "pill":
			continue
		if p158_bar():
			_pot_trace(slot, "skipped", "cast_bar")
			continue
		var rule: Dictionary = ap[slot]
		if slot == "vigor":
			_p18h_vigor_resolve()
			rule = ap.vigor
		var reason: = ""
		if rule.itemDefId == null: reason = "no_item_selected"
		elif slot == "vigor" and not (rule.hpEnabled or rule.mpEnabled): reason = "disabled"
		elif slot != "vigor" and not rule.enabled: reason = "disabled"
		elif inv and slot in ["hp", "vigor"]: reason = "heal_inverted"
		elif slot in ["hp", "mp"]:
			var cur: = _p19u_cur(slot)
			var mx: = _p19u_max(slot)
			if mx <= 0.0: reason = "invalid_max"
			elif cur / mx * 100.0 >= float(rule.thresholdPct): reason = "above_threshold"
		elif slot == "vigor":
			var low_h: bool = rule.hpEnabled and _p19u_max("hp") > 0 and _p19u_cur("hp") / _p19u_max("hp") * 100 < float(rule.hpThresholdPct)
			var low_m: bool = rule.mpEnabled and _p19u_max("mp") > 0 and _p19u_cur("mp") / _p19u_max("mp") * 100 < float(rule.mpThresholdPct)
			if not low_h and not low_m: reason = "above_threshold"
		elif not _pill_would_act(): reason = "nothing_to_cure"
		var i: = _bag_index(rule.itemDefId) if reason == "" else -1
		if reason == "" and i < 0: reason = "missing_in_bag"
		if reason != "":
			_pot_trace(slot, "skipped", reason)
			continue
		var group: = str(_idef(rule.itemDefId).get("cooldownGroup", ""))
		if _snow() < float(item_cd.get(group, 0)):
			_pot_trace(slot, "skipped", "cooldown")
			continue
		var down: = self_downed()
		var result: = potion_send(i, true)
		_pot_trace(slot, "sent" if result == "sent" else "skipped", "request" if result == "sent" else ("downed" if down else result))
	_p22b_pills()
	var pet_ok: bool = gpet is Dictionary and bool(gpet.get("active", false)) and not bool(gpet.get("dead", false))
	var ph: Dictionary = ap.petHp
	if p_cure_on():
		var tcc = load("res://scripts/trade/trade_client.gd").instance
		if tcc != null and tcc.has_method("has_transport") and tcc.has_transport():
			p_trans_cure(tcc)
	if ph.enabled and ph.itemDefId != null:
		var cur2: = -1.0
		var mx2: = 0.0
		if ph.target == "trans":
			p_trans_kit(ph)
		elif ph.target == "mount":
			if self_mount is Dictionary:
				cur2 = float(self_mount.get("hp", 0))
				mx2 = float(self_mount.get("maxHp", 0))
		elif pet_ok:
			cur2 = float(gpet.get("hp", 0))
			mx2 = float(gpet.get("maxHp", 0))
		if mx2 > 0.0 and cur2 / mx2 * 100.0 < float(ph.thresholdPct):
			var i4: = _bag_index(ph.itemDefId)
			if i4 >= 0:
				_use_pet_item(i4, str(ph.target))
	var pg: Dictionary = ap.petHgp
	if pg.enabled and pg.itemDefId != null and pet_ok:
		var hm: = float(gpet.get("hgpMax", 0))
		if hm > 0.0 and float(gpet.get("hgp", 0)) / hm * 100.0 < float(pg.thresholdPct):
			var i5: = _bag_index(pg.itemDefId)
			if i5 >= 0:
				_use_pet_item(i5, "growth")

func _pill_would_act() -> bool:


	var t: = _snow()
	for s in statuses:
		if s is Dictionary and float(s.get("expiresAt", 0)) > t and not (str(s.get("code", "")) in ["tb", "ft"]):
			return true
	return false


func start() -> void :
	p24y_reset(true)
	if e != null:
		return
	if load("res://scripts/events/solo_unique.gd").blocked("macro"):
		_toast_p413()
		return
	if p_arena_no_macro():
		p_arena_note()
		return
	if not _gameplay_ready() or _self_dead():
		return
	if stall_own:
		_sys("sys.macro.stall")
		return
	if _mounted():
		p_mounted_line()
		return
	if p141_job_mode():
		_sys("Macro can't run in job mode (auto potion and the pick pet still work).")
		return
	var any: = false
	for x in cfg.attack:
		if x.t != "weapon":
			any = true
	if not any and not _buf_active() and not bool(cfg.get("dontAttack", false)):
		_sys("sys.macro.nothing_to_do")
		return
	var w = equip.get("weapon")
	var r = str(w.itemId) if w is Dictionary else null
	var i = _mxt(cfg.attack, cfg.buffs, r, fight_weapon)
	if p373_buff_only():
		i = null
	if i != null:
		fight_weapon = i
	if main != null:
		main.auto_attack = false
		if main.get("_pending") is Dictionary:
			main._pending = {}
	attackers.clear()
	var se: = _self_pos()
	e = {"huntStart": se, "huntZone": zone_id, "patrolPoint": null, "resumeWalk": false, "anchor": se, "phase": "acquire", "targetId": null, "seqIdx": 0, "blacklist": {}, "dropped": {}, "lastAttackIssue": 0.0, 
		"lastMoveIssue": 0.0, "lastTargetHp": null, "lastHpChangeAt": 0.0, "stuck": [], "recoverAttempts": 0, "recoverPos": null, 
		"failures": [], "lastKillAt": 0.0, "lastNoTargetsNotice": -1000000000000.0, "noTargetSince": 0.0, "roamWalk": false, "roamFrom": null, 
		"autosArmed": false, "rebaseNoticed": false, "droppedWeapons": {}, "swap": null, "swapGiveUps": {}, "restoreWeaponItemId": null, 
		"fightWeaponItemId": i, "speedOutNotified": false, "paused": false, "wasDead": false, "manualUntil": 0.0, "queuedUntil": 0.0, 
		"lastHitAt": 0.0, "gateWas": null, "status2": null, "bufIn": false, "buffTries": {}}
	var a: = false
	if r != null:
		for x in cfg.buffs:
			if x.t == "weapon" and x.id == r:
				a = true
	if i != null and a and i != r and not _hst(cfg.attack):
		e.restoreWeaponItemId = i
	_p18h_seed()
	_p20zi_removed.clear()
	_p20zo_last.clear()
	_status("hunting")
	_sys("sys.macro.start")
	_update_timer()
	p_relog_beat(true)

func stop(reason: = "sys.macro.end") -> void :
	if e == null:
		return
	if e.phase == "engage":
		_send("combat.stop", {})
	var t = e.restoreWeaponItemId
	if t != null and not _self_dead() and not _lo_stop_restore():
		var w = equip.get("weapon")
		if not (w is Dictionary and str(w.itemId) == str(t)):
			var bi: = _bag_index(t)
			if bi >= 0:
				_equip_from_bag(bi)
	e = null
	attackers.clear()
	_status("idle")
	_sys(reason)
	_update_timer()
	p_relog_clear()

func _stop_silent() -> void :
	if e == null:
		return
	p_relog_clear()
	e = null
	attackers.clear()
	_status("idle")
	_update_timer()

func toggle() -> void :
	if e != null:
		stop("sys.macro.end")
	else:
		start()


func hold() -> void :
	if e == null:
		return
	e.manualUntil = _now() + 1500.0
	if _self() != null:
		e.anchor = _self_pos()
		e.patrolPoint = null
	if e.phase == "return" or e.phase == "recover":
		e.phase = "acquire"
		e.stuck.clear()

func _rebase(x: Dictionary) -> void :
	x.anchor = x.get("huntStart", _self_pos())
	x.patrolPoint = null
	x.targetId = null
	x.phase = "acquire"
	x.blacklist.clear()
	x.stuck.clear()
	x.noTargetSince = 0.0
	x.recoverAttempts = 0
	x.recoverPos = null
	x.roamWalk = false
	x.roamFrom = null
	x.failures = []
	x.autosArmed = false
	x.gateWas = null
	x.status2 = null
	_status("hunting")

func _status(s: String, name = null) -> void :
	var nr: = e != null
	var nn: = "" if name == null else str(name)
	if nr == running and s == status and nn == target_name:
		return
	running = nr
	status = s
	target_name = nn
	changed.emit("status")

func anchor():
	return e.get("huntStart", e.anchor) if e != null else null


func _mxt(attack: Array, bufl: Array, cur, last):
	for x in attack:
		if x.t == "weapon" and _stack_of(x.id) != null:
			return x.id
	if cur != null:
		for x in bufl:
			if x.t == "weapon" and x.id == cur:
				return last
		return cur
	return last

func _hst(attack: Array) -> bool:
	for x in attack:
		if x.t == "weapon" and _w2(x.id):
			return true
	return false

static func _cond_ok(cond, rarity) -> bool:
	if cond == null:
		return true
	if rarity == null or str(rarity) == "":
		return false
	if cond == "special":
		return rarity in ["champion", "giant", "unique"]
	return str(cond) == str(rarity)

func _rarity_ok(rarity) -> bool:
	match str(rarity):
		"champion": return not cfg.skipChampions
		"giant": return not cfg.skipGiants
		"unique": return not cfg.skipUniques
	return true

func _attacking_me(id: int) -> bool:
	if not attackers.has(id):
		return false
	if _now() - float(attackers[id]) > 8000.0:
		attackers.erase(id)
		return false
	return true

func _monsters() -> Array:
	var out: Array = []
	for id in main.ents:
		var n = main.ents[id]
		if n == null or str(n.kind) != "monster" or bool(n.dead) or int(id) == int(main.self_id):
			continue
		if _dead_seen.has(int(id)):
			continue
		var r: = str(n.get("rarity")) if n.get("rarity") != null else ""
		out.append({"id": int(id), "p": Vector2(n.bx, n.bz), "rarity": r, "atk": _attacking_me(int(id))})
	return out


func _pick(list: Array, me: Vector2, max_d: float, bl: Dictionary, now: float, opt: Dictionary):
	for id in bl.keys():
		if float(bl[id].retryAt) <= now:
			bl.erase(id)
	var s: = float(opt.get("contact", 0.0))
	if s > 0.0:
		for n in list:
			if not n.atk:
				continue
			var en = bl.get(n.id)
			if en == null or str(en.reason) == "ineffective":
				continue
			if _dist(me, n.p) <= s:
				bl.erase(n.id)
	var c: = maxf(max_d, float(opt.get("attacker", 0.0)))
	var rejected: = {}
	while true:
		var best = null
		var bd: = INF
		var best_atk: = false
		for o in list:

			if bl.has(o.id) or rejected.has(o.id) or not _inside_hunt(o.p):
				continue
			var atk: bool = o.atk
			if not atk and not _rarity_ok(o.rarity):
				continue
			var d: = _dist(me, o.p)
			if d > (c if atk else max_d):
				continue
			var take: = false
			if atk == best_atk:
				take = d < bd or (d == bd and best != null and o.id < best.id)
			else:
				take = atk
			if take:
				best = o
				bd = d
				best_atk = atk
		if best == null:
			return null
		if opt.has("reachable") and not (opt.reachable as Callable).call(best):
			rejected[best.id] = true
			continue
		return best.id
	return null

func _stuck_sample(x: Dictionary, p: Vector2, now: float, moving: bool) -> void :
	var s: Array = x.stuck
	if not moving:
		s.clear()
		return
	s.append([p, now])
	while s.size() > 2 and float(s[1][1]) <= now - 2000.0:
		s.pop_front()

static func _is_stuck(s: Array) -> bool:
	if s.size() < 2:
		return false
	var a: Array = s[0]
	var b: Array = s[s.size() - 1]
	if float(b[1]) - float(a[1]) < 2000.0:
		return false
	for q in s:
		if (a[0] as Vector2).distance_to(q[0]) >= 0.6:
			return false
	return true

func _weapon_reach() -> float:
	var n: = 0.0
	var ids: Array = []
	var w = equip.get("weapon")
	ids.append(str(w.itemId) if w is Dictionary else null)
	for x in cfg.attack:
		if x.t == "weapon" and _w2(x.id):
			ids.append(x.id)
	for id in ids:
		var d: = _idef(id) if id != null else {}
		var r: = float(WRANGE.get(str(d.get("weaponType", "")), AUTO_RANGE)) if str(d.get("type", "")) == "weapon" else AUTO_RANGE
		if _p24t_range > 0.0 and id == ids[0]:
			r = _p24t_range
		n = maxf(n, r)
	return n

func _entry_reach(en: Dictionary) -> float:
	var r: = _weapon_reach()
	if en.t != "skill":
		return r
	var i: = sk(en.id)
	return float(i.r) + P24T_SKILL_PAD if not i.is_empty() and float(i.get("r", 0)) > 0.0 else r

func _max_reach() -> float:
	var n: = 0.0
	var skills: Array = []
	var has_auto: = false
	for x in cfg.attack:
		if x.t == "skill" and not e.dropped.has(x.id):
			skills.append(x)
		if x.t == "auto":
			has_auto = true
	var i: = _weapon_reach()
	if has_auto or skills.is_empty():
		n = i
	for x in skills:
		var t: = sk(x.id)
		if t.is_empty():
			continue
		n = maxf(n, float(t.r) + P24T_SKILL_PAD if float(t.get("r", 0)) > 0.0 else i)
	return n

func _fail(now: float) -> bool:
	e.failures.append(now)
	while not e.failures.is_empty() and float(e.failures[0]) < now - FAIL_WINDOW:
		e.failures.pop_front()
	var recent_kill: bool = float(e.lastKillAt) != 0.0 and now - float(e.lastKillAt) <= FAIL_WINDOW
	return e.failures.size() >= FAIL_COUNT and not recent_kill

func _move(p: Vector2, now: float) -> void :
	if main != null:
		main.self_target = p
		main.self_moving = true
	_send("move.click", {"x": snappedf(p.x, 0.01), "z": snappedf(p.y, 0.01)})
	e.lastMoveIssue = now

func _engage(id: int, now: float) -> void :
	e.noTargetSince = 0.0
	e.targetId = id
	e.seqIdx = 0
	e.lastTargetHp = null
	e.lastHpChangeAt = now
	e.stuck.clear()
	e.autosArmed = false
	e.phase = "engage"
	p24q_engage(id)
	_set_target(id)
	var n = _ent(id)
	_status("hunting", n.ename if n != null else null)

func _scan_return(me: Vector2, now: float) -> bool:
	var i = _pick(_monsters(), me, RETURN_SCAN, e.blacklist, now, {"attacker": ATTACKER_REACH, "contact": CONTACT_REACH})
	if i == null:
		return false
	_engage(int(i), now)
	return true

func _path_clear(a: Vector2, b: Vector2, n: float) -> bool:
	var nav = main.get("nav") if main != null else null
	var r: = _dist(a, b)
	if nav == null or r <= n:
		return true
	var se = _self()
	var y0: float = se.by if se != null and se.get("by") != null and not is_nan(float(se.by)) else nav.sample_y(a.x, a.y)
	nav.move_circle_xz(a.x, a.y, b.x, b.y, r, y0)
	return Vector2(nav.out_x, nav.out_z).distance_to(b) <= n

func _walk_target(x: float, z: float) -> Vector2:
	var nav = main.get("nav") if main != null else null
	if nav == null:
		return Vector2(x, z)
	var se = _self()
	var y0: float = se.by if se != null and se.get("by") != null and not is_nan(float(se.by)) else 0.0
	return nav.resolve_point(Vector2(x, z), y0)

static func _probe(me: Vector2, anchor_p: Vector2, n: int) -> Vector2:
	var r: = me.distance_to(anchor_p)
	var i: = (anchor_p.x - me.x) / r if r > 0.01 else 1.0
	var a: = (anchor_p.y - me.y) / r if r > 0.01 else 0.0
	var o: = 1.0 if n % 2 == 0 else -1.0
	var s: = (3.0 + n * 3.0) * o
	var c: = minf(6.0, maxf(2.0, r / 2.0))
	return Vector2(me.x + i * c - a * s, me.y + a * c + i * s)






const RR_REVIVE_DELAY: = 3000.0
const RR_SETTLE: = 2500.0
const RR_LIMIT_N: = 3
const RR_LIMIT_MS: = 600000.0
const RR_CHANNEL_MAX: = 20000.0
func _rr_tick(x) -> bool:
	var st: = str(x.get("rr", ""))
	if st == "":
		return false
	var now: = _now()
	match st:
		"revive", "revived":
			x.rr = "settle"
			x.rrAt = now + RR_SETTLE
		"settle":
			if now >= float(x.rrAt):
				x.rr = "channel"
				x.rrAt = now + RR_CHANNEL_MAX
				x.rrSeen = false
				x.rrFrom = _self_pos()
				x.rrZone = zone_id
				_send("taction.teleport", {"presetId": "last_death"})
				_status("rr_teleport")
		"channel":


			var moved: bool = zone_id != str(x.get("rrZone", zone_id)) or _dist(_self_pos(), x.get("rrFrom", _self_pos())) > 40.0
			if returning:
				x.rrSeen = true
			elif moved or bool(x.get("rrSeen", false)) or now >= float(x.rrAt):
				_rr_done(x)
		"cooldown":
			if now >= float(x.rrAt):
				x.rr = "settle"
				x.rrAt = now
	return str(x.get("rr", "")) != ""


func _rr_active() -> bool:
	return false

func _rr_done(x) -> void :
	x.rr = ""
	if zone_id != str(x.get("huntZone", zone_id)):
		stop_text("Macro: could not return to the hunt zone - stopped.")
		return
	_rebase(x)
	x.wasDead = false
	x.resumeWalk = true
	x.phase = "return"
	_send("combat.stop", {})
	_status("returning")
	print("JOBSRO_HUNT resume start=", x.anchor, " from=", _self_pos())


func _rr_reject(d: Dictionary) -> bool:
	if e == null or str(e.get("rr", "")) != "channel":
		return false
	var key: = str(d.get("key", ""))
	if key == "err.teleport.cooldown":
		e.rr = "cooldown"
		e.rrAt = _now() + 1000.0 * (float(d.get("params", {}).get("secs", d.get("secs", 10))) + 1.0)
		_status("rr_wait")
		return true
	if key == "err.taction.no_mark":
		_sys(key)
	if key.begins_with("err.taction") or key.begins_with("err.teleport") or key == "err.premium.required" or key.begins_with("err.busy"):
		_rr_done(e)
		return true
	return false

func _engine_tick() -> void :
	var x = e
	if x == null:
		return
	if not _in_world():
		if not _rr_active():
			p361_pause("offline")
		return
	if p_arena_no_macro():
		p361_pause("arena")
		return
	if _ammo != null:
		if _now() - float(_ammo.at) > 15000.0:
			_ammo = null
			stop_text("Macro: ammo re-buy timed out - stopped.")
		return
	if not _gameplay_ready():
		if not x.paused:
			x.paused = true
			_status("paused")
		return
	if _self_dead():
		if not x.wasDead:
			x.wasDead = true
			x.targetId = null
			x.phase = "acquire"
			x.p20pDeadAt = _now()
			buffs = []
			_status("dead")
		_p20p_dead_tick(x)
		return
	if stall_own or _mounted():
		if not x.paused:
			x.paused = true
			_status("paused")
		return
	if p141_job_mode():
		p361_pause("job")
		return
	_p19v_auto(x)
	if p24y_pets(_now()):
		return
	var me: = _self_pos()
	var now: = _now()
	if bool(x.get("p361_reanchor", false)):
		x.p361_reanchor = false
		x.huntStart = me
		x.paused = true
	if x.paused or x.wasDead:
		if x.wasDead:
			x.buffTries = {}
			p130_rev_at = now
			print("JOBSRO macro p130 revived: buffs will be cast again")
		x.paused = false
		x.wasDead = false
		x.p18jBack = null
		x.p18jArmed = false
		_rebase(x)
	if float(x.manualUntil) > 0.0 and now < float(x.manualUntil):
		_stuck_sample(x, me, now, false)
		return
	if _casting() or _cc_locked() or returning:
		_stuck_sample(x, me, now, false)
		if _casting() and not _cc_locked() and not returning:
			p24r_during_lock(x, me, now)
		return
	if p87_bot_swap_wait(now):
		return
	if _p18j_restore(x, now) == "wait":
		return
	if _p20p_auto_res(x, now):
		return
	if bool(cfg.get("dontAttack", false)):
		_p20p_passive(x, now)
		return
	var rooted: = _rooted()
	var a: = cfg
	if not _inside_hunt(me) and x.phase not in ["return", "recover"]:
		x.targetId = null
		x.phase = "return"
		x.roamWalk = false
		x.patrolPoint = null
		x.stuck.clear()
		_send("combat.stop", {})
		_status("returning")
		return
	var o = _ent(x.targetId) if x.phase == "engage" and x.targetId != null else null
	if _buf_active():
		_buf_tick(x, now)
		return
	if x.bufIn:
		x.bufIn = false
		x.anchor = x.get("huntStart", me)
		x.phase = "acquire"
		x.targetId = null
		x.stuck.clear()
		_status("hunting")
	var rar = (str(o.get("rarity")) if o.get("rarity") != null and str(o.get("rarity")) != "" else null) if o != null and not bool(o.dead) else null
	_p18h_trace(x, now)
	if _p18h_emergency(x, now):
		return
	if _buff_phase(x, a, rar, now) or _attack_gate(x, now):
		return
	p24s_fresh_pick(x)
	match str(x.phase):
		"acquire":
			var mons: = _monsters()
			var reach: = _max_reach() + REACH_SLACK
			var bl: Dictionary = x.blacklist
			var reachable: = func(t) -> bool:
				if _dist(me, t.p) <= reach:
					return true
				if rooted:
					return false
				if _path_clear(me, t.p, reach):
					return true
				bl[t.id] = {"retryAt": now + BL_LONG, "reason": "approach"}
				return false
			var s = _pick(mons, me, reach if rooted else INF, bl, now, {"contact": CONTACT_REACH, "reachable": reachable})
			if s == null:
				if rooted:
					x.noTargetSince = 0.0
					_p18h_no_targets(x, now, mons, me, true)
					return
				if float(x.noTargetSince) == 0.0:
					x.noTargetSince = now
				if not _inside_hunt(me):
					x.noTargetSince = 0.0
					x.phase = "return"
					x.roamWalk = false
					x.stuck.clear()
					x.lastMoveIssue = 0.0
					_status("returning")
					return
				if now - float(x.noTargetSince) > RETURN_AFTER and _dist(me, x.anchor) > ARRIVE * 2.0:
					x.noTargetSince = 0.0
					x.phase = "return"
					x.roamWalk = false
					x.stuck.clear()
					x.lastMoveIssue = 0.0
					_status("returning")
					return
				if a.roam and now - float(x.noTargetSince) > ROAM_AFTER:
					x.noTargetSince = 0.0
					var ang: = randf() * TAU
					var center: Vector2 = x.huntStart
					var point: = _walk_target(center.x + sin(ang) * float(a.radiusU) * 0.8, center.y + cos(ang) * float(a.radiusU) * 0.8)
					x.patrolPoint = point if _inside_hunt(point) else center
					x.phase = "return"
					x.roamWalk = true
					x.stuck.clear()
					x.lastMoveIssue = 0.0
					_status("roaming")
					return
				_p18h_no_targets(x, now, mons, me, false)
				return
			_engage(int(s), now)
			p24r_again()
		"engage":
			var t = _ent(x.targetId) if x.targetId != null else null

			if t == null or bool(t.dead) or (x.targetId != null and _dead_seen.has(int(x.targetId))):
				p24q_ev("drop", "id %s why %s" % [str(x.targetId), "gone" if t == null else ("dead" if bool(t.dead) else "dstHp0")])
				if t != null:
					x.lastKillAt = now
				x.targetId = null
				x.phase = "acquire"
				_status("hunting")
				p24r_again()
				return
			var tp: = Vector2(t.bx, t.bz)
			if not _inside_hunt(tp):
				x.blacklist[int(x.targetId)] = {"retryAt": now + BL_SHORT, "reason": "chase"}
				x.targetId = null
				x.phase = "acquire"
				return
			if x.lastTargetHp == null or float(t.hp) != float(x.lastTargetHp):
				x.lastTargetHp = float(t.hp)
				x.lastHpChangeAt = now
			var far: = _dist(me, tp) > _max_reach() + REACH_SLACK
			if rooted:
				_stuck_sample(x, me, now, false)
				if far:
					x.targetId = null
					x.stuck.clear()
					x.phase = "acquire"
					return
			else:
				_stuck_sample(x, me, now, far)
			if _is_stuck(x.stuck) or now - float(x.lastHpChangeAt) > NO_HP_CHANGE:
				x.blacklist[int(x.targetId)] = {"retryAt": now + (BL_SHORT if rooted else BL_LONG), "reason": "ineffective"}
				x.targetId = null
				x.stuck.clear()
				x.phase = "acquire"
				if not rooted and _fail(now):
					x.failures = []
					x.anchor = x.get("huntStart", me)
					if not x.rebaseNoticed:
						x.rebaseNoticed = true
						_sys("sys.macro.rebase")
				return
			var srar = str(t.get("rarity")) if t.get("rarity") != null and str(t.get("rarity")) != "" else null
			var lx: = _weapons_per_index(a.attack)
			var l: = _seq(a.attack, int(x.seqIdx), srar, lx, rooted, me, tp)
			match str(l.kind):
				"weapon":
					x.seqIdx = l.nextIdx
					_d2(l.itemId, now, "attack")
				"auto":
					x.seqIdx = l.nextIdx
					if now - float(x.lastAttackIssue) >= AUTO_REISSUE:
						_attack_core(int(t.id))
						x.lastAttackIssue = now
						x.autosArmed = true
				"cast":
					if float(x.queuedUntil) > 0.0 and now < float(x.queuedUntil):
						return
					x.seqIdx = l.nextIdx
					_cast(l.groupId, int(t.id))
					x.autosArmed = true
					x.lastHitAt = now
				"empty":
					if x.status2 != "waiting":
						x.status2 = "waiting"
						_status("waiting")
				_:
					x.status2 = null

					if x.autosArmed:
						_send("combat.stop", {})
						x.autosArmed = false
		"return":
			if rooted:
				x.phase = "acquire"
				x.roamWalk = false
				x.stuck.clear()
				x.lastMoveIssue = 0.0
				_status("hunting")
				return
			var destination: Vector2 = x.patrolPoint if x.roamWalk and x.patrolPoint != null else x.huntStart
			if _dist(me, destination) <= ARRIVE:
				x.phase = "acquire"
				x.roamWalk = false
				x.roamFrom = null
				x.patrolPoint = null
				x.resumeWalk = false
				x.stuck.clear()
				_status("hunting")
				return
			if not bool(x.get("resumeWalk", false)) and _scan_return(me, now):
				return
			_stuck_sample(x, me, now, true)
			if _is_stuck(x.stuck):
				if x.roamWalk:
					x.anchor = x.huntStart
					x.patrolPoint = null
					x.roamFrom = null
					x.roamWalk = false
					x.stuck.clear()
					x.lastMoveIssue = 0.0
					_status("returning")
					return
				x.phase = "recover"
				x.stuck.clear()
				x.recoverAttempts = 0
				x.recoverPos = null
				x.lastMoveIssue = 0.0
				_status("recovering")
				return
			if now - float(x.lastMoveIssue) >= MOVE_REISSUE:
				_move(destination, now)
		"recover":
			if rooted:
				x.phase = "acquire"
				x.stuck.clear()
				x.lastMoveIssue = 0.0
				x.recoverAttempts = 0
				x.recoverPos = null
				_status("hunting")
				return
			if not bool(x.get("resumeWalk", false)) and _scan_return(me, now):
				return
			if x.recoverPos != null and _dist(me, x.recoverPos) > RECOVER_MOVED:
				x.phase = "return"
				x.stuck.clear()
				x.lastMoveIssue = 0.0
				_status("returning")
				return
			if now - float(x.lastMoveIssue) < RECOVER_GAP:
				return
			if int(x.recoverAttempts) >= RECOVER_TRIES:
				x.huntStart = me
				_rebase(x)
				_sys_text("Macro: the hunt start is unreachable - hunting from here.")
				return
			var p: = _probe(me, x.anchor, int(x.recoverAttempts))
			x.recoverAttempts = int(x.recoverAttempts) + 1
			x.recoverPos = me
			_move(p if _inside_hunt(p) else x.huntStart, now)


func _weapons_per_index(list: Array) -> Array:
	var out: Array = []
	var r = null
	for x in list:
		if x.t == "weapon" and _w2(x.id):
			r = x.id
		out.append(r)
	return out


func _seq(list: Array, start_i: int, rarity, per_idx: Array, rooted: bool, me: Vector2, tp: Vector2) -> Dictionary:
	if list.is_empty():
		return {"kind": "empty"}
	if p_target_down():
		for s0 in list.size():
			var c0: = (start_i + s0) % list.size()
			var en0: Dictionary = list[c0]
			if en0.t == "skill" and p_is_down_attack(str(en0.id)) and _check_entry(en0, c0, rarity, per_idx, rooted, me, tp) == "ready":
				var d0 = per_idx[c0]
				if d0 != null and not _weapon_worn(d0):
					return {"kind": "weapon", "itemId": d0, "nextIdx": c0}
				return {"kind": "cast", "groupId": en0.id, "nextIdx": (c0 + 1) % list.size()}
	var waited: = false
	var skipped: = false
	for s in list.size():
		var c: = (start_i + s) % list.size()
		var en: Dictionary = list[c]
		if en.t == "weapon":
			continue
		var u: = _check_entry(en, c, rarity, per_idx, rooted, me, tp)
		if u == "wait":
			waited = true
			continue
		if u == "skip":
			skipped = true
			continue
		if u == "never":
			continue
		var d = per_idx[c]
		if d != null and not _weapon_worn(d):
			return {"kind": "weapon", "itemId": d, "nextIdx": c}
		if en.t == "auto":
			return {"kind": "auto", "nextIdx": (c + 1) % list.size()}
		return {"kind": "cast", "groupId": en.id, "nextIdx": (c + 1) % list.size()}
	return {"kind": "wait"} if waited or skipped else {"kind": "empty"}

func _weapon_worn(item_id) -> bool:
	var w = equip.get("weapon")
	return w is Dictionary and str(w.itemId) == str(item_id)

func _check_entry(en: Dictionary, idx: int, rarity, per_idx: Array, rooted: bool, me: Vector2, tp: Vector2) -> String:
	if not _cond_ok(en.get("cond"), rarity):
		return "skip"
	if en.t == "weapon":
		return "never"
	if rooted and _dist(me, tp) > _entry_reach(en) + REACH_SLACK:
		return "skip"
	if en.t == "auto":
		return "ready"
	if e.dropped.has(en.id):
		return "never"
	if p_is_down_attack(str(en.id)) and not p_target_down():
		return "skip"
	var l = per_idx[idx]
	if _cannot(en.id, l):
		if _intrinsic(en.id):
			_drop_skill(en.id)
			return "never"
		return "wait"
	if p38_other_imbue(str(en.id)):
		return "never"
	if p37_imbue_up(str(en.id)):
		return "skip"
	return "ready" if _ready_skill(en.id, _wtype(l) if l != null else CUR) else "wait"


func _buff_phase(x: Dictionary, a: Dictionary, rarity, now: float) -> bool:
	var sn: = _snow()
	var s: Array = []
	var c = null
	var ai = _lo_item_of("attack")
	for n2 in a.buffs:
		if n2.t == "weapon":
			if _w2(n2.id):
				c = n2.id
			continue
		if n2.t != "skill" or x.dropped.has(n2.id):
			continue
		var it: = {"gid": n2.id, "weaponItemId": c if c != null else ai, "set": "attack" if c == null else "buff", "marker": c != null}
		if c == null:
			p375_buff_weapon(it)
		if n2.get("cond") != null:
			it.cond = n2.cond
		s.append(it)
	_p21e_one_song(s)
	_p18h_inject_sustain(s)
	var skip: = {}
	var p24u_w = p24u_cur_weapon(x)
	while true:
		var cand = null
		for it in p358_order(p24u_order(s, p24u_w)):
			if x.dropped.has(it.gid) or skip.has(it.gid) or not _cond_ok(it.get("cond"), rarity):
				continue
			if float((x.get("p361back", {}) as Dictionary).get(str(it.gid), 0.0)) > now:
				continue
			if float(p383_hold.get(str(it.gid), 0.0)) > _now():
				continue
			if p358_imbue_wait(x, str(it.gid)):
				continue
			if _p20za_others_only(it.gid):
				continue
			if _p20zp_round_on(str(it.gid)):
				continue
			if p34_self_skip(str(it.gid)):
				continue
			if p38_other_imbue(str(it.gid)):
				continue
			if main and not p38_first_imbue(str(it.gid)) and _p20zi_blocked(str(it.gid), int(main.self_id)):
				_p20zo_why(str(it.gid), "same-family buff on me")
				continue
			if pch_instant(sk(str(it.gid))):
				if pch_needed(str(it.gid)):
					cand = it
					break
				continue
			var have = null
			for b in buffs:
				if b is Dictionary and str(b.get("groupId", "")) == str(it.gid):
					have = b
					break
			if have == null or (_p21e_timed(have) and float(have.get("expiresAt", 0)) - sn <= _p18h_lead(it.gid)) or p354_area_due(str(it.gid)):
				cand = it
				break
		if cand == null:
			break
		if _p18h_is_sustain(cand.gid):
			var step: = _p18h_sustain_cast(x, cand, now)
			if step == "wait" or step == "done":
				return true
			skip[cand.gid] = true
			continue
		if _cannot(cand.gid, cand.weaponItemId) and p354_swap_ok(str(cand.gid)):


			if not p354_area_due(str(cand.gid)):
				skip[cand.gid] = true
				continue
			var p354_g: = sk(cand.gid)
			var p354_r2: = _p18j_cast(x, str(cand.gid), now, str(cand.gid), int(main.self_id) if str(p354_g.get("t", "")) == "ally" else null)
			if p354_r2 == "wait" or p354_r2 == "done":
				return true
			skip[cand.gid] = true
			continue
		if _cannot(cand.gid, cand.weaponItemId):
			var wt = _needs_weapon_text(cand.gid, cand.weaponItemId)
			if wt != null:
				_drop_skill(cand.gid, "sys.macro.buff_needs_weapon", {"weapon": wt})
			else:
				_drop_skill(cand.gid)
			continue
		if _would_strip(a, cand) and not p354_area_due(str(cand.gid)):
			if _buf_area(sk(cand.gid)) > 0.0 and bool(cfg.get("buffParty", false)):
				skip[cand.gid] = true
				continue
			p372_strip_drop(str(cand.gid))
			continue
		var l = _wtype(cand.weaponItemId) if cand.weaponItemId != null else CUR


		if not _ready_skill(cand.gid, l) or _snow() < float(cooldowns.get(str(cand.gid), 0)) + 600.0:
			_p20zo_why(str(cand.gid), "not ready (cooldown %.1f s, mp %d/%d)" % [maxf(0.0, (float(cooldowns.get(str(cand.gid), 0)) - _snow()) / 1000.0), int(main.mp) if main else -1, int(_mp_cost(sk(cand.gid)))])
			skip[cand.gid] = true
			continue
		if cand.weaponItemId != null:


			var mk: = bool(cand.get("marker", false))
			var worn: bool = _weapon_worn(cand.weaponItemId) if mk or not _lo_hooked() else (_lo_worn(cand.set) == true)
			if not worn:
				if x.restoreWeaponItemId == null and not _hst(a.attack):
					var w = equip.get("weapon")
					x.restoreWeaponItemId = x.fightWeaponItemId if x.fightWeaponItemId != null else (str(w.itemId) if w is Dictionary else null)
				var r: = _d2(cand.weaponItemId, now, cand.set, not mk)
				if r == "pending":
					return true
				if r == "failed":
					break
		var z: = Time.get_ticks_msec() if fake_ms < 0.0 else int(fake_ms)
		var tries: Array = []
		for tt in x.buffTries.get(cand.gid, []):
			if z - int(tt) < 10000:
				tries.append(tt)
		tries.append(z)
		x.buffTries[cand.gid] = tries
		if tries.size() > 8:
			skip[cand.gid] = true
			x.buffTries[cand.gid] = []
			var p361_b: Dictionary = x.get("p361back", {})
			p361_b[str(cand.gid)] = now + P361_BACKOFF_MS
			x.p361back = p361_b
			continue
		var g: = sk(cand.gid)
		if str(g.get("t", "")) == "ally" and int(g.get("tfs", 1)) == 0:
			skip[cand.gid] = true
			continue
		var p20zo_have = null
		for b in buffs:
			if b is Dictionary and str(b.get("groupId", "")) == str(cand.gid):
				p20zo_have = b
		print("JOBSRO macro buff %s: cast (%s)" % [cand.gid, "missing" if p20zo_have == null else "%.1f s left" % ((float(p20zo_have.get("expiresAt", 0)) - _snow()) / 1000.0)])
		_p20zo_last.erase(str(cand.gid))
		p383_last = {"gid": str(cand.gid), "at": _now()}
		_cast(cand.gid, int(main.self_id) if str(g.get("t", "")) == "ally" else null)
		return true
	if _p20p_party_buff(x, a, now):
		return true
	if _p20zp_cycle_round(a, now, x):
		return true
	if x.restoreWeaponItemId != null and p373_buff_only():
		x.restoreWeaponItemId = null
	if x.restoreWeaponItemId != null:
		if _p18h_hold_blocks(x.restoreWeaponItemId):
			return false
		var worn2: bool = (_lo_worn("restore") == true) if _lo_hooked() else _weapon_worn(x.restoreWeaponItemId)
		if worn2:
			x.restoreWeaponItemId = null
			return false
		if _d2(x.restoreWeaponItemId, now, "restore") == "pending":
			return true
		x.restoreWeaponItemId = null
	return false

func _speed_due(item_id: String, sn: float) -> bool:
	var key: = "item:%s" % item_id
	for b in buffs:
		if b is Dictionary and str(b.get("groupId", "")) == key and float(b.get("expiresAt", 0)) > sn:
			return false
	return true


func _would_strip(a: Dictionary, c: Dictionary) -> bool:
	if _p18h_is_sustain(c.gid):
		return false
	if p373_buff_only():
		return false
	if _lo_keeps_buffs() and str(sk(c.gid).get("bc", "")) != "imbue":
		return _p20zd_fades_back(c)
	var r: = sk(c.gid)
	if r.is_empty() or not r.has("kw"):
		return false
	var o: Array = []
	for x in a.attack:
		if x.t == "weapon" and _w2(x.id):
			o.append(_wtype(x.id))
	var s: Array = o.duplicate()
	for x in a.buffs:
		if x.t == "weapon" and _w2(x.id) and not p358_is_imbue(str(c.gid)):
			s.append(_wtype(x.id))
	if o.is_empty():
		var t = e.restoreWeaponItemId
		if t == null and p358_is_imbue(str(c.gid)):
			t = _lo_item_of("attack")
		if t == null:
			t = p372_back_weapon()
		s.append(_wtype(t) if t != null else null)
	for t2 in s:
		if t2 == null or not (t2 in r.kw):
			return true
	return false


func _d2(item_id, now: float, kind: = "attack", hook: = true) -> String:
	if hook and _lo_hooked():
		var v = _lo_ensure(item_id, now, kind)
		if v != null:
			return str(v)
	var w = equip.get("weapon")
	if w is Dictionary and str(w.itemId) == str(item_id):
		if e.swap != null and str(e.swap.itemId) == str(item_id):
			p368_log("done", item_id, -1, int(e.swap.attempts), now, now - float(e.swap.sentAt))
			e.swap = null
		e.swapGiveUps.erase(item_id)
		return "worn"
	if p366_dropped(item_id):
		return "failed"
	var i: = _bag_index(item_id)
	if i < 0:
		_drop_weapon(item_id, "sys.macro.weapon_missing")
		return "failed"
	if e.autosArmed:
		_send("combat.stop", {})
		e.autosArmed = false
		return "pending"
	if p368_cast_busy(now):
		return "pending"
	var a = e.swap if e.swap != null and str(e.swap.itemId) == str(item_id) and now - float(e.swap.sentAt) < P371_TRIP_MS else null
	if a != null and (now - float(a.sentAt) < SWAP_WAIT or now < float(a.get("lockEnd", 0.0)) + SWAP_WAIT):
		return "pending"
	var o: = int(a.attempts) if a != null else 0
	if o >= SWAP_TRIES:
		p368_log("gave up", item_id, i, o, now)
		e.swap = null
		var n: = int(e.swapGiveUps.get(item_id, 0)) + 1
		e.swapGiveUps[item_id] = n
		if n >= 2:
			_drop_weapon(item_id, "sys.macro.weapon_failed")
		return "failed"
	if _equip_from_bag(i):
		_p18h_log_swap(item_id, kind, "bag")
		e.swap = {"itemId": item_id, "sentAt": now, "attempts": o + 1, "lockEnd": cast_until}
		p368_log("sent", item_id, i, o + 1, now)
		return "pending"
	_drop_weapon(item_id, "sys.macro.weapon_failed")
	return "failed"


func _attack_gate(x: Dictionary, now: float) -> bool:
	if now < _p20zr_hold_until:
		return true
	var r = _lo_attack_gate(x)
	if r == "pending" or r == "blocked":
		if x.gateWas != r:
			x.gateWas = r
			_status("switching" if r == "pending" else "blocked")
		return true
	if x.gateWas != null:
		x.gateWas = null
		_status("hunting")
	return false


func _on_queued(d: Dictionary) -> void :
	if e == null or e.phase != "engage" or e.targetId == null or str(d.get("state", "")) != "queued" or d.get("targetId") == null or int(d.targetId) != int(e.targetId):
		return
	var n: = _now()
	if _rooted():
		e.blacklist[int(e.targetId)] = {"retryAt": n + BL_SHORT, "reason": "range"}
		e.targetId = null
		e.phase = "acquire"
		e.stuck.clear()
		_status("hunting")
		return
	e.queuedUntil = n + 1200.0







const SMITHS: = {"jangan_province": ["npc_ch_smith", 9553.91, 1651.005, 15.25, ["arrow_01"]], 
	"donwhang_province": ["npc_wc_smith", 5363.654, 3062.655, 15.25, ["arrow_01"]], 
	"hotan_province": ["npc_kt_smith", 75.237, 114.941, 15.0, ["arrow_01", "bolt_01"]], 
	"europe_province": ["npc_eu_smith", -16010.296, 3973.906, 15.0, ["bolt_01"]], 
	"samarkand_province": ["npc_ca_smith", -7799.608, 4441.467, 15.0, ["bolt_01"]]}
const AMMO_OF: = {"bow": "arrow_01", "eu_crossbow": "bolt_01"}
const AMMO_STACK: = 250
var _ammo = null

func _sys_text(s: String) -> void :
	sys_log.append(s)
	if main and main.get("hud") != null and main.hud.get("chat_lines") is Array:
		main.hud.chat_lines.append(["system", s])
		if main.hud.chat_lines.size() > 50:
			main.hud.chat_lines.pop_front()
		main.hud.queue_redraw()

func _ammo_need() -> String:
	var w = equip.get("weapon")
	return str(AMMO_OF.get(_wtype(str(w.itemId)) if w is Dictionary else "", ""))


func _ammo_err(d: Dictionary) -> bool:
	if _ammo != null and str(d.get("key", "")) == "err.ammo.empty":
		return true
	if _ammo != null:
		var code: = str(d.get("code", ""))
		var why: String = {"ERR_RANGE": "too far from the blacksmith", "ERR_NO_GOLD": "not enough gold", "ERR_BAG_FULL": "the bag is full", 
			"ERR_NOT_FOUND": "the blacksmith does not sell it"}.get(code, str(d.get("key", code)))
		_ammo = null
		stop_text("Macro: ammo re-buy failed (%s) - stopped." % why)
		return true
	if not running:
		return false
	var item: = _ammo_need()
	if item == "":
		item = "bolt_01" if str(d.get("params", {}).get("ammo", "")) == "bolt" else "arrow_01"
	var amg = load("res://scripts/ammo.gd").instance
	if amg != null and amg.has_method("_p19e_bag_slot") and amg._p19e_bag_slot() >= 0:
		return true
	var msg: = str(d.get("msg", ""))
	stop_text("Macro: %s" % (msg if msg != "" else "out of ammo - stopped."))
	return true

func _ammo_rebuy(item: String) -> bool:
	var sm = SMITHS.get(zone_id)
	if sm == null or not ((sm[4] as Array).has(item)):
		return false
	var me: = _self_pos()
	if Vector2(me.x - float(sm[1]), me.y - float(sm[2])).length() > float(sm[3]):
		return false
	var have: = 0
	for st in bag:
		if st is Dictionary and str(st.get("itemId", "")) == item:
			have += int(st.get("qty", 1))
	if have > 0:
		_ammo = {"itemId": item, "phase": "equip", "at": _now()}
		_ammo_after_inv()
		return true
	_ammo = {"itemId": item, "phase": "buy", "at": _now()}
	_status("ammo_buy")
	_send("shop.buy", {"npcId": str(sm[0]), "itemId": item, "qty": AMMO_STACK})
	return true

func _ammo_after_inv() -> void :
	if _ammo == null:
		return
	var item: = str(_ammo.itemId)
	var sh = equip.get("shield")
	if sh is Dictionary and str(sh.get("itemId", "")) == item and int(sh.get("qty", 0)) > 0:
		_ammo = null
		_sys_text("Macro: %s equipped - hunting again." % ("bolts" if item.begins_with("bolt") else "arrows"))
		_status("hunting")
		return
	for i in bag.size():
		var st = bag[i]
		if st is Dictionary and str(st.get("itemId", "")) == item:
			_ammo.phase = "equip"
			return

func stop_text(s: String) -> void :
	_sys_text(s)
	stop("")

func _on_reject(d: Dictionary) -> void :
	if e == null or e.phase != "engage" or e.targetId == null:
		return
	if str(d.get("code", "")) != "ERR_NOT_FOUND" and str(d.get("key", "")) != "err.combat.target_returning" and str(d.get("key", "")) != "err.skill.obstacle":
		return
	var n: = _now()
	if n - maxf(maxf(float(e.lastHitAt), float(e.lastAttackIssue)), p360_cast_at) > 2000.0:
		return
	e.blacklist[int(e.targetId)] = {"retryAt": n + (BL_SHORT if d.get("key") != null and str(d.key) != "" else BL_LONG), "reason": "rejected"}
	e.targetId = null
	e.phase = "acquire"
	e.stuck.clear()
	if e.autosArmed:
		_send("combat.stop", {})
		e.autosArmed = false
	_status("hunting")


func _lo_set(kind):
	if not (lo_cfg is Dictionary) or not (lo_cfg.get("bot") is Dictionary):
		return null
	return lo_cfg.bot.get("buff") if kind == "buff" else lo_cfg.bot.get("attack")

static func _lo_key(s) -> String:
	var w = s.get("weapon") if s is Dictionary else null
	var sh = s.get("shield") if s is Dictionary else null
	return "%s/%s" % [w if w != null else "-", sh if sh != null else "-"]

static func _lo_bound(s) -> bool:
	return s is Dictionary and (s.get("weapon") != null or s.get("shield") != null)

func _lo_hooked() -> bool:
	return true

func _lo_inv() -> void :
	lo_by_uid.clear()
	for i in bag.size():
		var st = bag[i]
		if st is Dictionary and st.get("uid") != null:
			lo_by_uid[str(st.uid)] = {"ref": {"c": "bag", "i": i}, "stack": st}
	for i in EQUIP_SLOTS.size():
		var st2 = equip.get(EQUIP_SLOTS[i])
		if st2 is Dictionary and st2.get("uid") != null:
			lo_by_uid[str(st2.uid)] = {"ref": {"c": "equip", "i": i}, "stack": st2}
	for kk in lo_failed.keys():
		if str(lo_failed[kk].code) == "MISSING":
			lo_failed.erase(kk)
	lo_pending = null
	p24v_lo_remap()
	_lo_settle()

func _lo_equipped(slot: String):
	var st = equip.get(slot)
	return str(st.uid) if st is Dictionary and st.get("uid") != null else null

func _lo_is_worn(s) -> bool:
	if not _lo_bound(s):
		return false
	if s.get("weapon") != null and _lo_equipped("weapon") != str(s.weapon):
		return false
	if s.get("shield") != null and _lo_equipped("shield") != str(s.shield):
		return false
	return true

func lo_status(s) -> String:
	if not _lo_bound(s):
		return "unbound"
	if (s.get("weapon") != null and not lo_by_uid.has(str(s.weapon))) or (s.get("shield") != null and not lo_by_uid.has(str(s.shield))):
		return "missing"
	return "worn" if _lo_is_worn(s) else "ready"

func _lo_warn(key: String, text: String, ms: = 6000.0) -> void :
	var now: = _now()
	if now - float(lo_warned.get(key, -1000000000000.0)) < ms:
		return
	lo_warned[key] = now
	sys_log.append(text)
	if main and main.get("hud") != null and main.hud.get("chat_lines") is Array:
		main.hud.chat_lines.append(["system", text])
		main.hud.queue_redraw()

func _lo_missing_text(s, label: String) -> String:
	var w: = "weapon" if s.get("weapon") != null and not lo_by_uid.has(str(s.weapon)) else "shield"
	return "%s: bound %s is no longer available. Bind another item." % [label, w]

func _lo_request(s: Dictionary, kind: String) -> String:
	if not lo_by_uid.is_empty() and lo_status(s) == "missing":
		_lo_warn("p334miss:%s" % _lo_key(s), _lo_missing_text(s, "Weapon switch"), 15000.0)
		return "failed"
	var key: = _lo_key(s)
	var now: = _now()
	var manual: = kind in P87_MANUAL
	if not manual:
		if lo_pending != null and now - float(lo_pending.sentAt) < P87_BOT_PENDING_MS:
			return "pending"
		var f = lo_failed.get(key)
		if f != null and (str(f.code) == "MISSING" or now - float(f.at) < LO_FAIL_BACKOFF_MS):
			return "failed"
	var nonce: = "lo%s%s" % [_b36(int(Time.get_unix_time_from_system() * 1000.0)), _b36(randi() % 60466176).lpad(5, "0")]
	_p18h_log_swap(s.get("weapon"), kind, "loadout")
	_send("inv.loadout", {"weapon": s.get("weapon"), "shield": s.get("shield"), "nonce": nonce})
	lo_pending = {"nonce": nonce, "key": key, "set": s.duplicate(), "kind": kind, "sentAt": now, "manual": manual}
	changed.emit("loadout")
	_update_timer()
	return "pending"

static func _b36(n: int) -> String:
	const D: = "0123456789abcdefghijklmnopqrstuvwxyz"
	if n <= 0:
		return "0"
	var s: = ""
	while n > 0:
		s = D[n % 36] + s
		n /= 36
	return s

func _lo_on_result(d: Dictionary) -> void :
	var p = lo_pending
	lo_pending = null
	if p == null or str(d.get("nonce", "")) != str(p.nonce):
		_lo_settle()
		changed.emit("loadout")
		return
	if bool(d.get("ok", false)):
		lo_failed.erase(p.key)
	if not bool(d.get("ok", false)):
		var code: = str(d.get("code", "ERR")) if d.get("code") != null else "ERR"
		if not (code in P87_PERMANENT) or str(d.get("which", "")) in ["state", "replaced"]:
			print("JOBSRO p87 loadout refused for now (%s, which %s) - no lock, the next press goes" % [code, str(d.get("which", ""))])
			_lo_settle()
			changed.emit("loadout")
			return
		lo_failed[p.key] = {"code": code, "which": d.get("which"), "at": _now()}
		var why: = "refused"
		match code:
			"MISSING": why = "bound %s is no longer available" % str(d.get("which", "item") if d.get("which") != null else "item")
			"ERR_BAG_FULL": why = "no free bag slot for the removed item"
			"ERR_TWO_HANDED": why = "a two-handed weapon cannot take a shield"
			"ERR_DEAD": why = "you are dead"
			"ERR_BUSY": why = "busy (trade / stall open)"
			_: why = str(d.get("key", code)) if d.get("key") != null else code
		_lo_warn("fail:%s:%s" % [p.key, code], "Weapon switch failed: %s" % why, 8000.0)
	_lo_settle()
	changed.emit("loadout")

func _lo_settle() -> void :
	if lo_pending != null and _lo_is_worn(lo_pending.set):
		lo_pending = null
		changed.emit("loadout")
	if lo_pending != null and _now() - float(lo_pending.sentAt) > P87_BOT_PENDING_MS:
		lo_pending = null
		changed.emit("loadout")

func _lo_worn(kind):
	var s = _lo_set(kind)
	return _lo_is_worn(s) if _lo_bound(s) else null

func _lo_ensure(_item, _now_ms: float, kind: String):
	var s = _lo_set(kind)
	if not _lo_bound(s):
		return null
	var bk: = "buff" if kind == "buff" else "attack"
	if _lo_is_worn(s):
		if lo_bot_block == bk:
			lo_bot_block = null
		return "worn"
	var st: = lo_status(s)
	if st == "missing":
		lo_bot_block = bk
		_lo_warn("miss:%s" % kind, _lo_missing_text(s, "Buff loadout" if kind == "buff" else "Attack loadout"), 20000.0)
		return "failed"
	if e != null and e.autosArmed:
		_send("combat.stop", {})
		e.autosArmed = false
		return "pending"
	return _lo_request(s, bk)

func _lo_attack_gate(x: Dictionary):
	var s = _lo_set("attack")
	if not _lo_bound(s):
		return null
	if _lo_is_worn(s):
		if lo_bot_block == "attack":
			lo_bot_block = null
		return "worn"
	var r = _lo_ensure(null, 0.0, "attack")
	if r == "failed":
		lo_bot_block = "attack"
		return "blocked"
	return "worn" if r == "worn" else "pending"

func _lo_item_of(kind):
	var s = _lo_set(kind)
	if not (s is Dictionary) or s.get("weapon") == null:
		return null
	var en = lo_by_uid.get(str(s.weapon))
	return str(en.stack.itemId) if en != null else null

func _lo_keeps_buffs() -> bool:
	return _lo_bound(_lo_set("buff"))

func _lo_stop_restore() -> bool:
	if _buf_mode() == "buffer":
		return true
	var s = _lo_set("attack")
	if not _lo_bound(s):
		return false
	if lo_status(s) == "ready":
		_lo_request(s, "stop")
	return true


func _buf_mode() -> String:
	return "attack"

func _buf_active() -> bool:
	return _buf_mode() == "buffer"

func _buf_rules() -> Array:
	if lo_cfg is Dictionary and lo_cfg.get("bot") is Dictionary and lo_cfg.bot.get("party") is Dictionary and lo_cfg.bot.party.get("rules") is Array:
		return lo_cfg.bot.party.rules
	return []

static func _buf_area(d: Dictionary) -> float:
	return float(d.get("ba", 0))

func _buf_cat(d: Dictionary):
	if d.is_empty() or d.has("dis") or str(d.k) in BUF_HOSTILE or str(d.t) == "enemy":
		return null
	var kd: = str(d.k)
	if kd == "revive":
		return "revive"
	if kd == "heal":
		var h: Dictionary = d.get("heal", {})
		if float(h.get("hf", 0)) > 0.0 or float(h.get("hp", 0)) > 0.0:
			return "heal"
		return "mp" if float(h.get("mf", 0)) > 0.0 or float(h.get("mp", 0)) > 0.0 else null
	if kd == "buff" or kd == "dance":
		if str(d.get("bc", "")) == "imbue":
			return null
		return "party" if str(d.t) == "ally" or kd == "dance" or _buf_area(d) > 0.0 else "self"
	return "other" if kd == "cure" else null

static func _buf_targeted(d: Dictionary) -> bool:
	return not d.is_empty() and (str(d.t) == "ally" or str(d.t) == "corpse") and not (str(d.k) == "revive" and _buf_area(d) > 0.0)

func _buf_members() -> Array:
	var se = _self()
	if se == null:
		return []
	var list: Array = []
	var me_cid: = id_str(char_id)
	if party is Dictionary and party.get("members") is Array and not (party.members as Array).is_empty():
		list = party.members
	else:
		list = [{"charId": me_cid, "name": str(main.hud.cname) if main.get("hud") != null else "", "entityId": int(main.self_id)}]
	var out: Array = []
	for i in list.size():
		var m: Dictionary = list[i]
		var is_self: = id_str(m.get("charId", "")) == me_cid
		var en = se if is_self else _ent(m.get("entityId"))
		var hpv: = float(main.hp) if is_self else (float(en.hp) if en != null else float(m.get("hp", 0)))
		var mh: = float(main.max_hp) if is_self else (float(en.max_hp) if en != null else float(m.get("maxHp", 0)))
		var mpv: = float(main.mp) if is_self else float(m.get("mp", 0))
		var mm: = float(main.max_mp) if is_self else float(m.get("maxMp", 0))
		out.append({"slot": i + 1, "charId": id_str(m.get("charId", "")), "name": str(m.get("name", "")), "isSelf": is_self, 
			"entityId": int(main.self_id) if is_self else int(m.get("entityId", -1)), "inView": is_self or en != null, 
			"linkdead": bool(m.get("linkdead", false)), "dead": bool(se.dead) if is_self else ((en != null and bool(en.dead)) or bool(m.get("dead", false))), 
			"hpPct": hpv / mh * 100.0 if mh > 0.0 else 100.0, "mpPct": mpv / mm * 100.0 if mm > 0.0 else 100.0, 
			"buffs": buffs if is_self else (m.get("buffs", []) if m.get("buffs") is Array else []), 
			"statuses": statuses if is_self else (m.get("statuses", []) if m.get("statuses") is Array else []), 
			"dist": 0.0 if is_self else (_dist(Vector2(en.bx, en.bz), Vector2(se.bx, se.bz)) if en != null else INF)})
	return out

static func _buf_left(m: Dictionary, gid, now: float) -> float:
	for b in m.buffs:
		if b is Dictionary and str(b.get("groupId", "")) == str(gid):
			return INF if bool(b.get("maintained", false)) or float(b.get("expiresAt", 0)) == 0.0 else float(b.expiresAt) - now
	return -1.0

func _buf_pick(rule: Dictionary, mems: Array) -> Array:
	var usable: = func(m): return m.inView and not m.linkdead and not m.dead
	match str(rule.get("t", "")):
		"self", "area": return mems.filter( func(m): return m.isSelf)
		"member": return mems.filter( func(m): return str(m.charId) == id_str(rule.get("id")))
		"slot": return mems.filter( func(m): return int(m.slot) == int(rule.get("s", -1) if rule.get("s") != null else -1))
		"all": return mems.filter(usable)
		"lowhp":
			var l: = mems.filter( func(m): return m.inView and not m.linkdead and ((m.dead and not m.isSelf) if str(rule.get("c", "")) == "revive" else not m.dead))
			l.sort_custom( func(a, b): return a.hpPct < b.hpPct)
			return l.slice(0, 1)
		"lowmp":
			var l2: = mems.filter(usable)
			l2.sort_custom( func(a, b): return a.mpPct < b.mpPct)
			return l2.slice(0, 1)
	return []

func _buf_needs(rule: Dictionary, d: Dictionary, m: Dictionary, mems: Array, now: float) -> bool:
	var area: = _buf_area(d)
	var c: = str(rule.get("c", ""))
	var pct: = float(rule.get("p")) if rule.get("p") != null and float(rule.get("p")) != 0.0 else (50.0 if c == "mp" else 70.0)
	var near: = func(x): return x.inView and not x.linkdead and float(x.dist) <= area
	if c == "revive":
		if area > 0.0:
			for x in mems:
				if not x.isSelf and x.dead and near.call(x):
					return true
			return false
		return m.dead and not m.isSelf and m.inView
	if m.dead or not m.inView or m.linkdead:
		return false
	if c == "heal" or c == "mp":
		var key: = "hpPct" if c == "heal" else "mpPct"
		var low: = false
		if area > 0.0 and str(rule.get("t", "")) == "area":
			for x in mems:
				if not x.dead and (x.isSelf or near.call(x)) and float(x[key]) < pct:
					low = true
		else:
			low = float(m[key]) < pct
		var hot: = bool(d.get("heal", {}).get("ot", 0))
		return low and ( not hot or _buf_left(m, rule.get("g"), now) <= 0.0)
	if c == "other":
		return not (m.statuses as Array).is_empty()
	if str(rule.get("t", "")) == "area" and area > 0.0:
		for x in mems:
			if not x.dead and (x.isSelf or near.call(x)) and _buf_left(x, rule.get("g"), now) < BUF_REFRESH_MS:
				return true
		return false
	return _buf_left(m, rule.get("g"), now) < BUF_REFRESH_MS

func _buf_ready(gid, wt = CUR) -> bool:
	if _self_dead() or _cc_locked() or _mounted():
		return false
	var r: = sk(gid)
	if r.is_empty() or str(r.k) == "passive" or _casting() or _snow() < float(cooldowns.get(str(gid), 0)):
		return false
	var i = _cur_wtype() if typeof(wt) == TYPE_STRING and wt == CUR else wt
	if (i != null and i in TOOLS) or not _wok(r, i) or (r.has("sh") and not _has_shield()) or r.has("dis") or stall_own\
	or float(main.hp) < _hp_cost(r) or (r.has("song") and not _song_near()):
		return false
	return float(main.mp) >= _mp_cost(r)

func _buf_status(s: String, name = null) -> void :
	var kk: = "%s|%s" % [s, name if name != null else ""]
	if buf_last_status == kk:
		return
	buf_last_status = kk
	_status(s, name)

func _buf_tick(x: Dictionary, now: float) -> void :
	if not x.bufIn:
		x.bufIn = true
		x.targetId = null
		x.phase = "acquire"
		x.autosArmed = false
		_send("combat.stop", {})
		var te = _ent(_target_ui()) if _target_ui() >= 0 else null
		if te != null and str(te.kind) != "player":
			_set_target(null)
		buf_last_status = ""
	var rules: = _buf_rules()
	if rules.is_empty():
		_buf_status("waiting")
		return
	var mems: = _buf_members()
	var t: = _snow()
	var order: Array = []
	for i in rules.size():
		order.append([rules[i], i])
	order.sort_custom( func(a, b):
		var oa: int = BUF_ORDER.get(str(a[0].get("c", "")), 9)
		var ob: int = BUF_ORDER.get(str(b[0].get("c", "")), 9)
		return oa < ob or (oa == ob and int(a[1]) < int(b[1])))
	var waiting: = false
	for pr in order:
		var r: Dictionary = pr[0]
		var d: = sk(r.get("g"))
		if d.is_empty() or _buf_cat(d) == null:
			continue
		for m in _buf_pick(r, mems):
			if not _buf_needs(r, d, m, mems, t):
				continue
			var res: = _buf_act(x, now, r, d, m)
			if res == "cast":
				_buf_status(BUF_ACT_STATUS.get(str(r.get("c", "")), "buffering"), null if m.isSelf else m.name)
				return
			if res == "switch":
				_buf_status("switching_support")
				return
			waiting = true
	_buf_status("waiting" if waiting else "checking")

func _buf_act(x: Dictionary, now: float, r: Dictionary, d: Dictionary, m: Dictionary) -> String:
	var tid = m.entityId if _buf_targeted(d) else null
	var key: = "%s|%s" % [str(r.get("g")), "self" if tid == null else str(tid)]
	var t0: = _now()
	if t0 - float(buf_tries.get(key, -1000000000000.0)) < (BUF_REVIVE_WAIT_MS if str(d.k) == "revive" else BUF_RETRY_MS):
		return "wait"
	if not _buf_ready(r.get("g")):
		var item = _lo_item_of("buff")
		var wt = _wtype(item) if item != null else null
		if wt != null and _buf_ready(r.get("g"), wt):
			var res = _lo_ensure(item, now, "buff")
			if res == "pending" or res == "worn":
				return "switch"
		return "wait"
	buf_tries[key] = t0
	_cast(r.get("g"), tid)
	return "cast"





const NA_GID: = "__normal_attack"
const BUF_CATS: = ["self", "party", "heal", "mp", "revive", "other"]
const BUF_CAT_LABEL: = {"self": "Self buffs", "party": "Party buffs", "heal": "Heals", "mp": "MP support", "revive": "Resurrection", "other": "Other"}
const BUF_TGT_LABEL: = {"self": "Self", "area": "Self · area", "member": "Member", "lowhp": "Lowest HP", "lowmp": "Lowest MP", "slot": "Slot", "all": "All members"}
const BUF_MAX_RULES: = 1 << 30

const BOT_STATUS: = {"ammo_buy": "Buying ammo", "rr_revive": "Dead — reviving in town", "rr_teleport": "Teleporting to the death point", 
	"rr_wait": "Waiting for the teleport cooldown", "idle": "Idle", "hunting": "Searching", "returning": "Returning to hunt area", "recovering": "Finding a path", 
	"roaming": "Roaming", "waiting": "Waiting for a skill", "dead": "Waiting to revive", "paused": "Paused (mounted / stall)", 
	"switching": "Switching weapon", "blocked": "Attack weapon missing"}
const BUF_STATUS: = {"idle": "Idle", "hunting": "Buffering", "buffering": "Buffering", "checking": "Checking party buffs", "healing": "Healing", 
	"restoring": "Restoring MP", "switching_support": "Switching support weapon", "switching": "Switching support weapon", 
	"waiting": "Waiting", "reviving": "Reviving", "dead": "Waiting to revive", "paused": "Paused (mounted / stall)"}


static func id_str(v) -> String:
	if v == null:
		return ""
	if (v is float) and is_finite(v) and v == floorf(v):
		return str(int(v))
	return str(v)

func lo_save() -> void :
	if not (lo_cfg is Dictionary):
		return
	_send("loadout.save", {"cfg": lo_cfg})
	changed.emit("loadout")

func _lo_bot() -> Dictionary:
	if not (lo_cfg.get("bot") is Dictionary):
		lo_cfg.bot = {"attack": {"weapon": null, "shield": null}, "buff": {"weapon": null, "shield": null}, "mode": "attack", "party": {"rules": []}}
	return lo_cfg.bot

func lo_set_ref(ref: String):
	if not (lo_cfg is Dictionary):
		return null
	var p: = ref.split(":")
	if p[0] == "style":
		var st = lo_cfg.get("styles")
		var i: = int(p[1]) if p.size() > 1 else 0
		return st[i] if st is Array and i >= 0 and i < (st as Array).size() and st[i] is Dictionary else null
	if p[0] == "attack" or p[0] == "buff":
		var b: = _lo_bot()
		if not (b.get(p[0]) is Dictionary):
			b[p[0]] = {"weapon": null, "shield": null}
		return b[p[0]]
	return null

func lo_weapon_type(uid):
	var en = lo_by_uid.get(str(uid)) if uid != null else null
	return _wtype(en.stack.itemId) if en != null else null

func lo_pending_for(s) -> bool:
	return lo_pending != null and s is Dictionary and str(lo_pending.key) == _lo_key(s)

func lo_bind(ref: String, which: String, uid: String) -> void :
	var s = lo_set_ref(ref)
	if not (s is Dictionary):
		return
	s[which] = uid
	if which == "weapon" and lo_weapon_type(s.get("weapon")) in TWO_HANDED:
		s.shield = null
	lo_failed.erase(_lo_key(s))
	lo_save()
	if ref == "buff":
		var sp: = buff_split(cfg.buffs)
		buff_write(sp.pre, sp.post)

func lo_unbind(ref: String, which: String) -> void :
	var s = lo_set_ref(ref)
	if s is Dictionary:
		s[which] = null
		lo_save()

func lo_rename(i: int, name: String) -> void :
	var s = lo_set_ref("style:%d" % i)
	if not (s is Dictionary):
		return
	var n: = name.replace("<", "").replace(">", "").strip_edges().substr(0, 16)
	if n != "":
		s.name = n
		lo_save()


func skill_role(gid) -> String:
	var d: = sk(gid)
	if d.is_empty() or str(d.get("k", "")) == "passive":
		return ""
	var kd: = str(d.k)
	if kd in ATTACK_KINDS:
		return "attack"
	var self_ok: = str(d.get("t", "")) == "self" or int(d.get("tfs", -1)) == 1
	if _p20za_for_others(str(gid), d):
		return "buffs"
	var h = d.get("heal")
	if self_ok and (kd == "buff" or kd == "imbue" or kd == "dance"\
	or (kd == "heal" and h is Dictionary and (int(h.get("ot", 0)) == 1 or pch_instant(d)))):
		return "buffs"
	return "other"


func learned(role: = "any") -> Array:
	_load_data()
	var out: Array = []
	for gid in GROUPS:
		var r: = skill_role(gid)
		if r == "" or (role != "any" and r != role):
			continue
		var w = sk(gid).get("w")
		out.append({"gid": str(gid), "name": skill_name(gid), "icon": skill_icon(gid), "role": r, "w": w if w is Array else []})
	return out

func attack_skills() -> Array:
	return (cfg.attack as Array).filter( func(x): return str(x.t) == "skill" or str(x.t) == "auto")

static func buff_split(list: Array) -> Dictionary:
	var pre: Array = []
	var post: Array = []
	var after: = false
	for x in list:
		if x is Dictionary and str(x.get("t", "")) == "weapon":
			after = true
			continue
		if after:
			post.append(x)
		else:
			pre.append(x)
	return {"pre": pre, "post": post}

func buff_write(pre: Array, post: Array) -> void :
	var s = _lo_set("buff")
	var en = lo_by_uid.get(str(s.weapon)) if s is Dictionary and s.get("weapon") != null else null
	var list: Array = pre.slice(0, 11)
	if not post.is_empty() and en != null:
		list.append({"t": "weapon", "id": str(en.stack.itemId)})
		list.append_array(post)
	set_list("buffs", list.slice(0, 12))


func bot_pick(target: String, part: String, i: int, gid) -> void :
	if target == "attack":
		var skills: = attack_skills()
		var weapons: Array = (cfg.attack as Array).filter( func(x): return str(x.t) == "weapon")
		if gid != null:
			var en: = {"t": "auto"} if str(gid) == NA_GID else {"t": "skill", "id": str(gid)}
			if i < skills.size():
				skills[i] = en
			else:
				skills.append(en)
		elif i < skills.size():
			skills.remove_at(i)
		set_list("attack", (weapons + skills).slice(0, 12))
		return
	var sp: = buff_split(cfg.buffs)
	var arr: Array = sp.post if part == "post" else sp.pre
	if gid != null:
		if i < arr.size():
			arr[i] = {"t": "skill", "id": str(gid)}
		else:
			arr.append({"t": "skill", "id": str(gid)})
	elif i < arr.size():
		arr.remove_at(i)
	buff_write(sp.pre, sp.post)

func bot_mode() -> String:
	return _buf_mode()

func buf_set_mode(m: String) -> void :
	if not (lo_cfg is Dictionary):
		return
	_lo_bot().mode = "attack"
	lo_save()

func _buf_rules_mut() -> Array:
	var b: = _lo_bot()
	if not (b.get("party") is Dictionary) or not (b.party.get("rules") is Array):
		b.party = {"rules": []}
	return b.party.rules

func buf_cat(gid):
	var d: = sk(gid)
	return null if d.is_empty() else _buf_cat(d)

func buf_targets_for(d: Dictionary, cat) -> Array:
	if not _buf_targeted(d):
		return ["area" if ( not d.is_empty() and (_buf_area(d) > 0.0 or str(d.get("k", "")) == "dance")) else "self"]
	match str(cat):
		"revive": return ["lowhp", "member", "slot"]
		"heal": return ["lowhp", "member", "slot", "self"]
		"mp": return ["lowmp", "member", "slot", "self"]
	return ["member", "all", "slot", "self", "lowhp", "lowmp"]

func buf_skills(cat: String) -> Array:
	return learned("any").filter( func(x): return buf_cat(x.gid) == cat)

func buf_add(cat: String, gid: String) -> bool:
	if not (lo_cfg is Dictionary):
		return false
	var rules: = _buf_rules_mut()
	var d: = sk(gid)
	if d.is_empty() or rules.size() >= BUF_MAX_RULES:
		return false
	var tg: = buf_targets_for(d, cat)
	var t: String = "all" if cat == "party" and "all" in tg else str(tg[0])
	rules.append({"g": gid, "c": cat, "t": t, "id": null, "nm": null, "s": null, "p": 70 if cat == "heal" else (50 if cat == "mp" else null)})
	lo_save()
	return true

func buf_set_target(i: int, t: String, id = null, nm = null, s = null) -> void :
	var rules: = _buf_rules_mut()
	if i < 0 or i >= rules.size():
		return
	var r: Dictionary = rules[i]
	r.t = t
	r.id = null
	r.nm = null
	r.s = null
	if t == "member":
		r.id = id_str(id)
		r.nm = str(nm) if nm != null else null
	if t == "slot":
		r.s = maxi(1, int(s) if s != null else 1)
	lo_save()

func buf_step(i: int, delta: int) -> void :
	var rules: = _buf_rules_mut()
	if i < 0 or i >= rules.size():
		return
	var r: Dictionary = rules[i]
	var cur: = int(r.get("p")) if r.get("p") != null and int(r.get("p")) != 0 else (50 if str(r.get("c", "")) == "mp" else 70)
	r.p = clampi(cur + delta, 5, 100)
	lo_save()

func buf_del(i: int) -> void :
	var rules: = _buf_rules_mut()
	if i >= 0 and i < rules.size():
		rules.remove_at(i)
		lo_save()

func buf_party_list() -> Array:
	return party.members if party is Dictionary and party.get("members") is Array else []

static func buf_target_text(r: Dictionary, members: Array) -> Array:
	var t: = str(r.get("t", ""))
	if t == "member":
		for m in members:
			if m is Dictionary and id_str(m.get("charId")) == id_str(r.get("id")):
				return [str(m.get("name", "")), false]
		return ["Missing · %s" % (str(r.nm) if r.get("nm") != null and str(r.nm) != "" else "member"), true]
	if t == "slot":
		var s: = int(r.get("s")) if r.get("s") != null else 0
		if s >= 1 and s <= members.size() and members[s - 1] is Dictionary:
			return ["Slot %d · %s" % [s, str(members[s - 1].get("name", ""))], false]
		return ["Slot %d · empty" % s, true]
	return [str(BUF_TGT_LABEL.get(t, t)), false]


func bot_live() -> Array:
	var buf: = _buf_active()
	var block: = ""
	if running:
		if lo_bot_block == "buff":
			block = " · Buff weapon missing"
		elif lo_bot_block == "attack" and status != "blocked":
			block = " · Attack weapon missing"
	var text: = ""
	if running:
		var label: = str(BUF_STATUS.get(status, "Buffering")) if buf else str(BOT_STATUS.get(status, status))
		text = "Running · %s%s%s%s" % ["BUFFER · " if buf else "", label, (" · " + target_name) if target_name != "" else "", "" if buf else block]
	else:
		text = "Stopped" + (" · BUFFER mode" if buf else "")
	var sw: = ""
	if lo_pending != null:
		sw = "Weapon switch: %s…" % ("to BUFF loadout" if str(lo_pending.kind) == "buff" else "to ATTACK loadout")
	return [text, sw]


func start_bot() -> void :
	if load("res://scripts/events/solo_unique.gd").blocked("autoHunt") or load("res://scripts/events/solo_unique.gd").blocked("macro"):
		_toast_p413()
		return
	if p_arena_no_macro():
		p_arena_note()
		return
	var s = _lo_set("attack")
	if lo_status(s) == "missing":
		_lo_warn("botstart-miss", _lo_missing_text(s, "Attack loadout"), 2000.0)
	if not _gameplay_ready():
		_lo_warn("botstart-wait", "World is still loading", 1500.0)
		return
	start()









func _potion_used_from(old_bag, new_bag) -> void :
	if not (old_bag is Array) or not (new_bag is Array):
		return
	var had: = {}
	for st in old_bag:
		if st is Dictionary and st.get("itemId") != null:
			had[str(st.itemId)] = int(had.get(str(st.itemId), 0)) + int(st.get("qty", 1))
	if had.is_empty():
		return
	var now_q: = {}
	for st in new_bag:
		if st is Dictionary and st.get("itemId") != null:
			now_q[str(st.itemId)] = int(now_q.get(str(st.itemId), 0)) + int(st.get("qty", 1))
	var sn: = _snow()
	for id in had:
		if int(now_q.get(id, 0)) >= int(had[id]):
			continue
		var n: = _idef(id)
		if str(n.get("type", "")) != "consumable":
			continue
		var g: = str(n.get("cooldownGroup", ""))
		if g == "":
			continue
		_pot_ok[g] = sn
		_pot_prev.erase(g)
		var IC = load("res://scripts/ui/item_cd.gd")
		if IC.server_fresh(g):
			continue
		var du: = float(IC.dur.get(g, n.get("cooldownMs", 0)))
		item_cd[g] = maxf(float(item_cd.get(g, 0)), sn + du)
		IC.dur[g] = du
		IC.wake()

func _potion_cd_hydrate(list) -> void :
	if not (list is Array):
		return
	for c in list:
		if c is Dictionary and str(c.get("group", "")) != "":
			item_cd[str(c.group)] = maxf(float(item_cd.get(str(c.group), 0)), float(c.get("readyAt", 0)))
			if float(c.get("durationMs", 0)) > 0.0:
				load("res://scripts/ui/item_cd.gd").dur[str(c.group)] = float(c.durationMs)

func _potion_backoff(d: Dictionary) -> void :
	if _net == null or not _net.has_method("request_of"):
		return
	if str(d.get("code", "")) != "ERR_COOLDOWN":
		_potion_refused(d)
		return
	var req: = str(_net.request_of(d.get("q")))
	if not req.begins_with("inv.use "):
		return
	var body = JSON.parse_string(req.substr(8))
	if not (body is Dictionary) or body.get("bagSlot") == null:
		return
	var i: = int(body.bagSlot)
	var st = bag[i] if i >= 0 and i < bag.size() else null
	if not (st is Dictionary):
		return
	var n: = _idef(st.get("itemId"))
	var g: = str(n.get("cooldownGroup", ""))
	if g != "":


		var IC = load("res://scripts/ui/item_cd.gd")
		var pr = d.get("params")
		if pr is Dictionary and pr.get("remainingMs") != null:

			IC.set_server(g, _snow() + float(pr.remainingMs), float(pr.get("durationMs", 0)))
			_pot_prev.erase(g)
			return
		var est: = float(_pot_ok.get(g, 0.0)) + float(IC.dur.get(g, n.get("cooldownMs", 0)))
		var sn: = _snow()
		var ready: = est + 80.0 if est > sn else sn + maxf(400.0, float(n.get("cooldownMs", 0)) * 0.5)
		item_cd[g] = maxf(float(item_cd.get(g, 0)), ready)
		_pot_prev.erase(g)


var _dead_seen: = {}



func _busy_backoff(d: Dictionary) -> void :
	if str(d.get("code", "")) != "ERR_BUSY" or (d.get("key") != null and str(d.key) != ""):
		return
	if _net == null or not _net.has_method("request_of") or not str(_net.request_of(d.get("q"))).begins_with("skill.cast"):
		return
	cast_until = maxf(cast_until, _now() + 350.0)
	p24t_busy()




var _pot_prev: = {}
var _pot_ok: = {}
var _pot_wait: = {}
var _down_until: = 0.0
var _standup_armed: = false


func potion_send(i: int, auto: = false) -> String:
	var st = bag[i] if i >= 0 and i < bag.size() else null
	var n: = _idef(st.itemId) if st is Dictionary else {}
	if str(n.get("type", "")) != "consumable":
		return "na"
	var g: = str(n.get("cooldownGroup", ""))
	if auto and _p19i_held(g):
		return "wait"
	if g != "" and _snow() < float(item_cd.get(g, 0)):
		return "wait"


	_send("inv.use", {"bagSlot": i})
	if g != "":
		_pot_prev[g] = float(item_cd.get(g, 0))

		var IC = load("res://scripts/ui/item_cd.gd")
		var du: = float(IC.dur.get(g, n.get("cooldownMs", 0)))
		item_cd[g] = _snow() + du
		IC.dur[g] = du
		IC.wake()
	return "sent"

func self_downed() -> bool:
	var se = _self()
	var a = se.get("anim") if se != null else null
	if a != null and bool(a.get("down")):
		return true
	return _now() < _down_until

func _arm_standup() -> void :
	if _standup_armed or not is_inside_tree():
		return
	_standup_armed = true
	get_tree().create_timer(0.05).timeout.connect(_standup_poll)

func _standup_poll() -> void :
	_standup_armed = false
	if _pot_wait.is_empty():
		return
	if _self_dead():
		_pot_wait.clear()
		return
	if self_downed():
		_arm_standup()
		return
	var w: = _pot_wait.duplicate()
	_pot_wait.clear()
	for g in w:
		potion_send(int(w[g]))


func _potion_refused(d: Dictionary) -> void :
	var code: = str(d.get("code", ""))
	if code == "ERR_VALIDATION":
		return
	var req: = str(_net.request_of(d.get("q")))
	if not req.begins_with("inv.use "):
		return
	var body = JSON.parse_string(req.substr(8))
	if not (body is Dictionary) or body.get("bagSlot") == null:
		return
	var i: = int(body.bagSlot)
	var st = bag[i] if i >= 0 and i < bag.size() else null
	if not (st is Dictionary):
		return
	var g: = str(_idef(st.get("itemId")).get("cooldownGroup", ""))
	if g == "":
		return
	if code == "ERR_BUFF_ACTIVE":
		_p19i_hold(g, d.get("params"))
		return
	var n: = _idef(st.get("itemId"))
	if p91_potion_full(g, n, code, d):
		return
	if code == "ERR_BUSY" and (d.get("key") == null or str(d.key) == "") and (n.get("cure") or n.get("buff")):


		_pot_prev.erase(g)
		item_cd[g] = maxf(float(item_cd.get(g, 0)), _snow() + 3000.0)
		return
	if _pot_prev.has(g):
		item_cd[g] = float(_pot_prev[g])
		_pot_prev.erase(g)
	if str(d.get("key", "")) == "err.busy.downed":
		_down_until = _now() + 1500.0
		_pot_wait[g] = i
		_arm_standup()


func _cd_from_server(d: Dictionary) -> void :
	var g: = str(d.get("group", ""))
	if g == "":
		return
	var du: = float(d.get("durationMs", 0))
	var ra: = 0.0
	if d.get("readyAt") != null:
		ra = float(d.readyAt)
	elif d.get("startAt") != null and du > 0.0:
		ra = float(d.startAt) + du
	elif d.get("remainingMs") != null:
		ra = _snow() + float(d.remainingMs)
	else:
		return
	load("res://scripts/ui/item_cd.gd").set_server(g, ra, du)
	_pot_prev.erase(g)


func _inside_hunt(p: Vector2) -> bool:
	return e == null or p.distance_to(e.get("huntStart", e.anchor)) <= float(cfg.radiusU)

func _pot_trace(slot: String, decision: String, reason: String) -> void :
	var stamp: = _now()
	var key: = slot + ":" + decision + ":" + reason
	var sample: Dictionary = _pot_trace_state.get(key, {})

	var idle: = reason.get_slice(" ", 0) in ["above_threshold", "disabled", "no_item_selected", "cooldown", "missing_in_bag", "dead", "not_ready", "locked", "cast_bar"]
	if decision != "sent" and idle and str(sample.get("key", "")) == key and stamp - float(sample.get("at", 0)) < 5000.0:
		sample["suppressed"] = int(sample.get("suppressed", 0)) + 1
		return
	var rl = ap.get(slot) if ap is Dictionary else null
	var pb = get_node_or_null("/root/Bench")
	if pb != null and not bool(pb.get("p_verbose")):
		return
	print("JOBSRO_POTION slot=", slot, " decision=", decision, " reason=", reason, 
		" srvHp=", int(_p19u_cur("hp")), "/", int(_p19u_max("hp")), " srvMp=", int(_p19u_cur("mp")), "/", int(_p19u_max("mp")), 
		" thr=", rl.get("thresholdPct", "-") if rl is Dictionary else "-", " downed=", self_downed(), 
		" hp=", main.hp if main != null else -1, " mp=", main.mp if main != null else -1, 
		" remainingMs=", maxi(0, int(float(item_cd.get(slot, 0)) - _snow())), 
		" suppressed=", int(sample.get("suppressed", 0)))
	_pot_trace_state[key] = {"key": key, "at": stamp, "suppressed": 0}


var _pot_trace_state: = {}





const P18H_BLESS: = "cleric_recoverya_healshield_a"
const P18H_FENCE: = "wizard_eartha_guard_b"
const P18H_CYCLE: = "cleric_heala_cycle_a"
const P18H_SUSTAIN: = [P18H_BLESS, P18H_FENCE, P18H_CYCLE]
const P18H_DUR: = {P18H_BLESS: 45000.0, P18H_FENCE: 20000.0}

const P18H_INSTANT: = ["cleric_recoverya_target_b", "cleric_recoverya_target_a", "cleric_heala_target_b", "cleric_heala_target_a"]
const P18H_VIGOR: = ["vigor_potion_05", "vigor_potion_04", "vigor_potion_03", "vigor_potion_02", "vigor_grain_01", "vigor_potion_01"]

func _p18h_is_sustain(gid) -> bool:
	return str(gid) in P18H_SUSTAIN

func _p18h_lead(gid) -> float:
	if str(gid) == P18H_BLESS or str(gid) == P18H_FENCE:
		return 5000.0
	if str(gid) == P18H_CYCLE:
		return 3000.0
	return 1500.0

func _p18h_buff_live(gid: String) -> bool:
	var sn: = _snow()
	for b in buffs:
		if b is Dictionary and str(b.get("groupId", "")) == gid:
			var ex: = float(b.get("expiresAt", 0))
			if ex <= 0.0 or ex > sn:
				return true
	return false

func _p18h_buff_up(gid: String) -> bool:
	var sn: = _snow()
	var lead: = _p18h_lead(gid)
	for b in buffs:
		if not (b is Dictionary) or str(b.get("groupId", "")) != gid:
			continue
		var ex: = float(b.get("expiresAt", 0))
		if ex <= 0.0 or ex - sn > lead:
			return true
	return false

func _p18h_usable_weapon(item_id) -> bool:
	var st = _stack_of(item_id)
	return st is Dictionary and float(st.get("dur", 1)) > 0.0 and _p19c_wearable(item_id)

func _p18h_fit_weapon(gid: String):
	var d: = sk(gid)
	if d.is_empty():
		return null
	return _p31_fit(_p18j_req(gid))
	var curw = equip.get("weapon")
	if curw is Dictionary and _p18h_usable_weapon(curw.itemId) and _wok(d, _wtype(curw.itemId)):
		return str(curw.itemId)
	for list in [cfg.buffs, cfg.attack]:
		for x in list:
			if str(x.get("t", "")) == "weapon" and _p18h_usable_weapon(x.id) and _wok(d, _wtype(x.id)):
				return str(x.id)
	for st in bag:
		if st is Dictionary and _p18h_usable_weapon(st.itemId) and _wok(d, _wtype(st.itemId)):
			return str(st.itemId)
	return null

func _p18h_hold_blocks(_item_id) -> bool:
	return false

func _p18h_log_swap(item_id, kind, _via: String) -> void :
	if e == null:
		return
	var frm: = ""
	var w = equip.get("weapon")
	if w is Dictionary:
		frm = str(w.itemId)
	var skill: = _p18h_swap_skill(kind)
	e.p18hPend = {"from": frm, "to": str(item_id), "skill": skill}

func _p18h_swap_skill(kind) -> String:
	var s: = str(kind)
	if s.begins_with("heal:"):
		s = s.substr(5)
	if s.begins_with("back:"):
		s = s.substr(5)
	var n: = skill_name(s)
	return n if n != "" else s

func _p18h_swap_landed() -> void :
	if e == null:
		return
	var p = e.get("p18hPend")
	if not (p is Dictionary):
		return
	var w = equip.get("weapon")
	if not (w is Dictionary) or str(w.itemId) != str(p.get("to", "")):
		return
	var names: Array = []
	for b in buffs:
		if b is Dictionary and str(b.get("groupId", "")) != "":
			names.append(skill_name(str(b.groupId)))
	var listed: = "none" if names.is_empty() else ", ".join(names)
	print("swap %s -> %s for %s; buffs after swap: %s" % [str(p.get("from", "")), str(p.to), str(p.get("skill", "")), listed])
	e.p18hPend = null

func _p18h_swap_to(item_id, now: float, why: String) -> String:
	if e == null:
		return "failed"
	if _weapon_worn(item_id):
		if e.swap != null and str(e.swap.itemId) == str(item_id):
			e.swap = null
		return "worn"
	if p366_dropped(item_id):
		return "failed"
	var i: = _bag_index(item_id)
	if i < 0:
		return "failed"
	if e.autosArmed:
		_send("combat.stop", {})
		e.autosArmed = false
		return "pending"
	if p368_cast_busy(now):
		return "pending"
	var a = e.swap if e.swap != null and str(e.swap.itemId) == str(item_id) and now - float(e.swap.sentAt) < P371_TRIP_MS else null
	if a != null and (now - float(a.sentAt) < SWAP_WAIT or now < float(a.get("lockEnd", 0.0)) + SWAP_WAIT):
		return "pending"
	var o: = int(a.attempts) if a != null else 0
	if o >= SWAP_TRIES:
		e.swap = null
		print("JOBSRO_SWAP failed to=", item_id, " why=", why, " attempts=", o)
		return "failed"
	if _equip_from_bag(i):
		_p18h_log_swap(item_id, why, "bag")
		e.swap = {"itemId": item_id, "sentAt": now, "attempts": o + 1, "lockEnd": cast_until}
		p368_log("sent", item_id, i, o + 1, now)
		return "pending"
	return "failed"

func _p18h_banned(x: Dictionary, gid: String, now: float) -> bool:
	var bans = x.get("weaponBan", {})
	return bans is Dictionary and float(bans.get(gid, 0)) > now

func _p18h_sustain_cast(x: Dictionary, cand: Dictionary, now: float) -> String:
	var gid: = str(cand.gid)
	if x.dropped.has(gid) or (_p18h_buff_up(gid) and not p354_area_due(gid)) or _p18h_banned(x, gid, now) or _p18j_blocked(gid):
		return "skip"
	var g: = sk(gid)
	if g.is_empty():
		return "skip"
	var tid = int(main.self_id) if str(g.get("t", "")) == "ally" else null
	return _p18j_cast(x, gid, now, gid, tid)

func _p18h_inject_sustain(s: Array) -> void :
	var keep: Array = []
	var have: = {}
	for it in s:
		var g: = str(it.get("gid", ""))
		if _p18h_is_sustain(g):
			have[g] = it
		else:
			keep.append(it)
	var front: Array = []
	for gid in P18H_SUSTAIN:
		if have.has(gid):
			front.append(have[gid])
	s.clear()
	s.append_array(front)
	s.append_array(keep)

func _p18h_seed() -> void :


	return
	var list: Array = cfg.buffs.duplicate(true)
	var changed_list: = false
	for gid in P18H_SUSTAIN:
		if sk(gid).is_empty():
			continue
		var has: = false
		for x in list:
			if str(x.get("t", "")) == "skill" and str(x.get("id", "")) == gid:
				has = true
		if has:
			continue
		if list.size() >= 12:
			break
		list.append({"t": "skill", "id": gid})
		changed_list = true
	if changed_list:
		set_list("buffs", list)
		print("JOBSRO_BUFF seeded eu sustain")

func _p18h_best_instant() -> String:
	for gid in P18H_INSTANT:
		if sk(gid).is_empty() or not _p19c_placed(gid):
			continue
		var fit = _p18h_fit_weapon(gid)
		var wt = _wtype(fit) if fit != null else null
		if _ready_skill(gid, wt if wt != null else CUR):
			return gid
	return ""

func _p18h_emergency(x: Dictionary, now: float) -> bool:
	if main == null or float(main.max_hp) <= 0.0 or _self_dead():
		return false
	var low: bool = float(main.hp) / float(main.max_hp) < 0.5
	var want_cycle: bool = bool(x.get("cycleAfterHeal", false)) or low
	if not low and not want_cycle:
		return false
	var gid: = ""
	if low:
		gid = _p18h_best_instant()
	if gid == "" and want_cycle and not sk(P18H_CYCLE).is_empty() and _p19c_placed(P18H_CYCLE) and not _p18h_buff_up(P18H_CYCLE):
		var cfit = _p18h_fit_weapon(P18H_CYCLE)
		var cwt = _wtype(cfit) if cfit != null else null
		if _ready_skill(P18H_CYCLE, cwt if cwt != null else CUR):
			gid = P18H_CYCLE
	if gid == "":
		if not low:
			x.cycleAfterHeal = false
		return false
	var step: = _p18j_cast(x, gid, now, "heal:" + gid, int(main.self_id))
	if step == "skip":
		if _p18j_find_weapon(_p18j_req(gid)) == null and not _p18j_req(gid).is_empty():
			_p18h_once(x, "nowep:" + gid, "Macro: %s needs a %s in your Attack or Buff Loadout - skipped." % [skill_name(gid), _p31_types(_p18j_req(gid))])
		return false
	if step == "wait" or step == "done":
		if gid != P18H_CYCLE and not sk(P18H_CYCLE).is_empty() and not _p18h_buff_live(P18H_CYCLE):
			x.cycleAfterHeal = true
		elif gid == P18H_CYCLE:
			x.cycleAfterHeal = false
		return true
	return false

func _p18h_once(x: Dictionary, key: String, text: String) -> void :
	var seen = x.get("p18hOnce", {})
	if not (seen is Dictionary):
		seen = {}
	if seen.has(key):
		return
	seen[key] = true
	x.p18hOnce = seen
	_p18h_toast(text)

func _p18h_toast(msg: String) -> void :
	_sys_text(msg)
	if main != null and main.get("ui_root") != null and main.ui_root.has_method("toast"):
		main.ui_root.toast(msg, 3.2)

func _p18h_vigor_resolve() -> void :
	if _p18h_vigor_done:
		return
	if bag.is_empty():
		return
	var rule: Dictionary = ap.vigor
	var on: bool = bool(rule.get("hpEnabled")) or bool(rule.get("mpEnabled"))
	if not on or rule.get("itemDefId") != null:
		_p18h_vigor_done = true
		return
	var pick: = ""
	for id in P18H_VIGOR:
		if _bag_index(id) >= 0:
			pick = id
			break
	_p18h_vigor_done = true
	if pick != "":
		ap.vigor.itemDefId = pick
		changed.emit("ap")
		_save_later("ap")
		_p18h_toast("Vigor: using %s." % str(_idef(pick).get("name", pick)))
		print("JOBSRO_VIGOR pick=", pick)
	else:
		ap.vigor.hpEnabled = false
		ap.vigor.mpEnabled = false
		changed.emit("ap")
		_save_later("ap")
		_p18h_toast("Vigor is on but no Vigor potion is in your bag. Vigor turned off.")
		print("JOBSRO_VIGOR off reason=no_item")

func _p18h_area_empty(mons: Array, _me: Vector2) -> bool:
	for n in mons:
		if bool(n.get("atk", false)) or _inside_hunt(n.p):
			return false
	return true

func _p18h_no_targets(x: Dictionary, now: float, mons: Array, me: Vector2, rooted: bool) -> void :
	if not _p18h_area_empty(mons, me):
		return
	if not rooted and (float(x.noTargetSince) <= 0.0 or now - float(x.noTargetSince) < NOTICE_GAP):
		return
	if now - float(x.lastNoTargetsNotice) < NOTICE_GAP:
		return
	x.lastNoTargetsNotice = now
	_sys("sys.macro.no_targets")

func _p18h_cast_gid(d: Dictionary) -> String:
	if _net == null or not _net.has_method("request_of"):
		return ""
	var req: = str(_net.request_of(d.get("q")))
	if not req.begins_with("skill.cast"):
		return ""
	var sp: = req.find("{")
	if sp < 0:
		return ""
	var body = JSON.parse_string(req.substr(sp))
	if not (body is Dictionary):
		return ""
	return str(body.get("groupId", ""))

func _p18h_weapon_refusal(d: Dictionary) -> void :
	if str(d.get("code", "")) != "ERR_REQ_WEAPON":
		return
	var gid: = _p18h_cast_gid(d)
	if gid == "" or e == null:
		return
	e.dropped.erase(gid)
	if e.get("buffTries") is Dictionary:
		e.buffTries.erase(gid)
	var w = equip.get("weapon")
	var wid: = str(w.itemId) if w is Dictionary else ""
	var rec = e.get("p18jRefuse")
	if not (rec is Dictionary):
		rec = {}
	var row = rec.get(gid, {})
	if not (row is Dictionary) or str(row.get("weapon", "")) != wid:
		row = {"weapon": wid, "n": 1, "logged": false}
	else:
		row["n"] = int(row.get("n", 0)) + 1
	if int(row.get("n", 0)) >= 2 and not bool(row.get("logged", false)):
		row["logged"] = true
		print("JOBSRO_SWAP skip ", skill_name(gid), " on ", wid, " ERR_REQ_WEAPON x2")
	rec[gid] = row
	e.p18jRefuse = rec

func _p18h_trace(x: Dictionary, now: float) -> void :
	if now - float(x.get("sustainTraceAt", 0)) < 10000.0:
		return
	x.sustainTraceAt = now
	var hp: = -1
	var mx: = 0
	if main != null:
		hp = int(main.hp)
		mx = int(main.max_hp)
	var worn: = ""
	var w = equip.get("weapon") if equip != null else null
	if w is Dictionary:
		worn = str(w.itemId)
	print("JOBSRO_SUSTAIN bless=", "up" if _p18h_buff_live(P18H_BLESS) else "down", 
		" fence=", "up" if _p18h_buff_live(P18H_FENCE) else "down", 
		" cycle=", "up" if _p18h_buff_live(P18H_CYCLE) else "down", 
		" hp=", hp, "/", mx, " weapon=", worn)

func _p18h_is_rod(item_id) -> bool:
	return str(_wtype(item_id)) == "eu_staff"

func _p18h_remember_staff(x: Dictionary) -> void :
	var w = equip.get("weapon")
	if not (w is Dictionary) or _p18h_is_rod(w.itemId):
		return
	x.p18hBack = str(w.itemId)

func _p18h_staff_back(x: Dictionary) -> String:
	var back: = str(x.get("p18hBack", ""))
	if back != "" and not _p18h_is_rod(back) and (_weapon_worn(back) or _bag_index(back) >= 0):
		return back
	return ""

func _p18h_back_to_staff(x: Dictionary, now: float) -> String:
	return "skip"
	var back: = _p18h_staff_back(x)
	if back == "":
		return "skip"
	if _weapon_worn(back):
		x.p18hBack = ""
		return "done"
	var r: = _p18h_swap_to(back, now, "back:" + str(x.get("p18hFor", "back")))
	if r == "worn":
		x.p18hBack = ""
		return "done"
	if r == "pending":
		return "wait"
	return "skip"

func _p18h_can_pay(gid) -> bool:
	if main == null or _self_dead() or _cc_locked() or _mounted() or _casting():
		return false
	var r: = sk(gid)
	if r.is_empty() or str(r.k) == "passive":
		return false
	if _snow() < float(cooldowns.get(str(gid), 0)):
		return false
	if float(main.mp) < _mp_cost(r) or float(main.hp) < _hp_cost(r):
		return false
	var cw = _cur_wtype()
	if cw != null and cw in TOOLS:
		return false
	if r.has("sh") and not _has_shield():
		return false
	if r.has("dis"):
		return false
	return true

func _p18h_send_cast(gid, tid = null) -> void :
	var r: = sk(gid)
	if r.is_empty():
		return
	if _snow() < float(cooldowns.get(str(gid), 0)):
		return
	var d: = {"groupId": str(gid)}
	if tid != null:
		d.targetId = int(tid)
	if str(r.k) != "imbue" and running and e != null:
		var has_auto: = false
		for x in cfg.attack:
			if x.t == "auto":
				has_auto = true
		if not has_auto:
			d.noAuto = true
	var p25b_prev2: = cast_until
	_send("skill.cast", d)
	cast_until = maxf(cast_until, _now() + float(r.get("c", 0)) + float(r.get("a", 0)))
	p25b_mark(p25b_prev2)
	if str(r.t) != "self" and tid != null:
		_face(int(tid))

func _p18j_req(gid) -> Array:
	var w = sk(gid).get("w")
	return w if w is Array else []

func _p18j_find_weapon(req: Array):
	if req.is_empty():
		return null
	return _p31_fit(req)
	var curw = equip.get("weapon")
	if curw is Dictionary and _p18h_usable_weapon(curw.itemId) and _wtype(curw.itemId) in req:
		return str(curw.itemId)
	for st in bag:
		if st is Dictionary and _p18h_usable_weapon(st.itemId) and _wtype(st.itemId) in req:
			return str(st.itemId)
	return null

func _p18j_blocked(gid: String) -> bool:
	if e == null:
		return false
	var rec = e.get("p18jRefuse")
	if not (rec is Dictionary) or not (rec.get(gid) is Dictionary):
		return false
	var row: Dictionary = rec[gid]
	if int(row.get("n", 0)) < 2:
		return false
	var w = equip.get("weapon")
	var wid: = str(w.itemId) if w is Dictionary else ""
	return wid != "" and wid == str(row.get("weapon", ""))

func _p18j_remember(x: Dictionary) -> void :
	if x.get("p18jBack") is Dictionary and str(x.p18jBack.get("weapon", "")) != "":
		return
	var w = equip.get("weapon")
	var s = equip.get("shield")
	x.p18jBack = {
		"weapon": str(w.itemId) if w is Dictionary else "", 
		"shield": str(s.itemId) if s is Dictionary else ""
	}

func _p18j_shield_worn(item_id: String) -> bool:
	if item_id == "":
		return true
	var s = equip.get("shield")
	return s is Dictionary and str(s.itemId) == item_id

func _p18j_restore(x: Dictionary, now: float) -> String:
	x.p18jArmed = false
	if true:
		return "skip"
	if not bool(x.get("p18jArmed", false)):
		return "skip"
	var back = x.get("p18jBack")
	if not (back is Dictionary):
		x.p18jArmed = false
		return "skip"
	if _casting():
		return "wait"
	var want_w: = str(back.get("weapon", ""))
	var want_s: = str(back.get("shield", ""))
	if want_w != "" and _wtype(want_w) in TWO_HANDED:
		want_s = ""
	if want_w != "" and not _weapon_worn(want_w):
		var r: = _p18h_swap_to(want_w, now, "back:" + str(x.get("p18hFor", "")))
		if r == "pending":
			return "wait"
		if r != "worn":
			x.p18jBack = null
			x.p18jArmed = false
			return "skip"
	if want_s != "" and not _p18j_shield_worn(want_s):
		var i: = _bag_index(want_s)
		if i >= 0:
			_equip_from_bag(i)
			return "wait"
	x.p18jBack = null
	x.p18jArmed = false
	return "done"

func _p18j_cast(x: Dictionary, gid: String, now: float, why: String, tid) -> String:
	if _p18j_blocked(gid):
		return "skip"
	var req: = _p18j_req(gid)
	var cur_t = _cur_wtype()
	var needs: bool = false
	if not req.is_empty():
		needs = cur_t == null or not (cur_t in req)
	if needs:


		var item = _p31_fit(req)
		if item == null:
			_p18h_once(x, "nowep:" + gid, "Macro: %s needs a %s in your Attack or Buff Loadout - skipped." % [skill_name(gid), _p31_types(req)])
			return "skip"
		var why_not: = _p31_why_not(item)
		if why_not != "":
			_p18h_once(x, "cant:" + gid + ":" + str(item), "Macro: %s skipped - %s" % [skill_name(gid), why_not])
			return "skip"
		if not _ready_skill(gid, _wtype(item)):
			return "skip"
		x.p18hFor = _p18h_swap_skill(why)
		if not _weapon_worn(item):
			var kind: = _p31_kind_of(item)
			var r = _lo_ensure(null, now, kind)
			if r == "pending":
				return "wait"
			if r != "worn":
				_p18h_once(x, "swapfail:" + kind, "Macro: could not switch to your %s Loadout - %s skipped." % [kind.capitalize(), skill_name(gid)])
				return "skip"
	elif not _ready_skill(gid):
		return "skip"
	if not _wok(sk(gid), _cur_wtype()) or _p18j_blocked(gid):
		return "skip"
	if str(why).begins_with("heal:"):
		print("JOBSRO_HEAL gid=", gid, " hp=", int(main.hp) if main != null else -1, "/", int(main.max_hp) if main != null else 0)
	else:
		var worn = equip.get("weapon")
		print("JOBSRO_BUFF gid=", gid, " weapon=", str(worn.itemId) if worn is Dictionary else "")
	var swapped: = x.get("p18jBack") is Dictionary and str(x.p18jBack.get("weapon", "")) != "" and not _weapon_worn(str(x.p18jBack.weapon))
	_cast(gid, tid)
	if swapped:
		x.p18jArmed = true
	return "done"


var _p18h_vigor_done: = false
var _p18h_swap_log: = {}

var _p18h_hold_weapon: = false


func _p19c_placed(gid: String) -> bool:
	for list in [cfg.attack, cfg.buffs]:
		for x in list:
			if x is Dictionary and str(x.get("t", "")) == "skill" and str(x.get("id", "")) == gid:
				return true
	return false






var _p19c_unwearable: = {}

func _p19c_level() -> int:
	if main != null and main.get("self_info") is Dictionary:
		return int(main.self_info.get("level", 0))
	return 0

func _p19c_wearable(item_id) -> bool:
	if item_id == null or _p19c_unwearable.has(str(item_id)):
		return false
	var d: = _idef(item_id)
	var lv: = _p19c_level()
	if lv > 0 and d.get("reqLevel") != null and int(d.reqLevel) > lv:
		return false
	var race = main.self_info.get("race") if main != null and main.get("self_info") is Dictionary else null
	if race != null and d.get("race") != null and str(d.race) != "" and str(race) != "" and str(d.race) != str(race):
		return false
	return true

func _p19c_equip_refusal(d: Dictionary) -> void :
	if not (str(d.get("code", "")) in ["ERR_REQ_LEVEL", "ERR_REQ_MASTERY", "ERR_RACE"]) or _net == null or not _net.has_method("request_of"):
		return
	var req: = str(_net.request_of(d.get("q")))
	if not req.begins_with("inv.move "):
		return
	var body = JSON.parse_string(req.substr(9))
	if not (body is Dictionary) or not (body.get("from") is Dictionary) or str(body.from.get("c", "")) != "bag":
		return
	var i: = int(body.from.get("i", -1))
	var st = bag[i] if i >= 0 and i < bag.size() else null
	if st is Dictionary and st.get("itemId") != null:
		_p19c_unwearable[str(st.itemId)] = true
		if e != null:
			e.swap = null



func _p31_placed() -> Array:
	var out: Array = []
	for kind in ["buff", "attack"]:
		var s = _lo_set(kind)
		if s is Dictionary and s.get("weapon") != null:
			var en = lo_by_uid.get(str(s.weapon))
			if en != null and en.stack is Dictionary and en.stack.get("itemId") != null:
				out.append([str(en.stack.itemId), kind])
	return out


func _p31_fit(req: Array):
	if req.is_empty():
		var w0 = equip.get("weapon")
		return str(w0.itemId) if w0 is Dictionary else null
	var curw = equip.get("weapon")
	if curw is Dictionary and _wtype(curw.itemId) in req and float(curw.get("dur", 1)) > 0.0:
		return str(curw.itemId)
	for p in _p31_placed():
		if _wtype(p[0]) in req:
			return p[0]
	var fw = null if p373_buff_only() else p372_back_weapon()
	if fw != null and _wtype(fw) in req and (_weapon_worn(fw) or _bag_index(fw) >= 0):
		return str(fw)
	return null

func _p31_kind_of(item_id) -> String:
	for p in _p31_placed():
		if str(p[0]) == str(item_id):
			return str(p[1])
	return "buff"


func _p31_why_not(item_id) -> String:
	var d: = _idef(item_id)
	var nm: = str(d.get("name", item_id))
	var lv: = _p19c_level()
	if lv > 0 and d.get("reqLevel") != null and int(d.reqLevel) > lv:
		return "%s needs level %d (you are level %d)." % [nm, int(d.reqLevel), lv]
	var race = main.self_info.get("race") if main != null and main.get("self_info") is Dictionary else null
	if race != null and d.get("race") != null and str(d.race) != "" and str(race) != "" and str(d.race) != str(race):
		return "%s is for %s characters only." % [nm, str(d.race).capitalize()]
	if _p19c_unwearable.has(str(item_id)):
		return "the server refused to equip %s." % nm
	var st = _stack_of(item_id)
	if st is Dictionary and float(st.get("dur", 1)) <= 0.0:
		return "%s is broken - repair it." % nm
	return ""

func _p31_types(req: Array) -> String:
	var Db = load("res://scripts/ui/item_db.gd")
	var names: Array = []
	for t in req:
		names.append(str(Db.MMI_WEAPON.get(str(t), str(t))))
	return " or ".join(names)





var _p19i_holds: = {}

func _p19i_hold(g: String, params) -> void :
	var p: Dictionary = params if params is Dictionary else {}
	var ms: = float(p.get("remainingMs", 0)) if p.get("remainingMs") != null else float(p.get("minutesLeft", 1)) * 60000.0
	_p19i_holds[g] = {"until": _now() + maxf(5000.0, ms), "buff": str(p.get("groupId", ""))}
	_pot_prev.erase(g)

func _p19i_held(g: String) -> bool:
	if not _p19i_holds.has(g):
		return false
	var h: Dictionary = _p19i_holds[g]
	if _now() >= float(h.until):
		_p19i_holds.erase(g)
		return false
	var bg: = str(h.get("buff", ""))
	if bg != "":
		var on: = false
		for b in buffs:
			if b is Dictionary and str(b.get("groupId", "")) == bg:
				on = true
		if not on:
			_p19i_holds.erase(g)
			return false
	return true





var _p19r_dead_drops: = 0

func _p19r_hold_town() -> bool:
	if load("res://scripts/ui/revive_prompt.gd").offer_pending():
		return true
	var c = load("res://scripts/event_ctf.gd").instance
	return c != null and c.in_event_zone()

func _p19r_dead_block(t: String) -> bool:
	if t == "respawn.request" or t == "revive.respond":
		return false
	if t == "inv.use" and _p20p_scroll_sending:
		return false
	var se = _self()
	if se == null or not bool(se.dead):
		return false
	_p19r_dead_drops += 1
	if _p19r_dead_drops == 1 or _p19r_dead_drops % 50 == 0:
		print("JOBSRO macro: %s not sent while dead (%d)" % [t, _p19r_dead_drops])
	return true







var _p19u: = {"hp": -1.0, "mhp": -1.0, "mp": -1.0, "mmp": -1.0}

func _p19u_vitals(t: String, d: Dictionary) -> void :
	var sid: = int(main.self_id) if main != null and main.get("self_id") != null else -1
	match t:
		"zone.init":
			var s = d.get("self")
			if s is Dictionary:
				_p19u_take(s, s.get("derived") if s.get("derived") is Dictionary else {})
				p24t_take(s.get("derived"))
		"vitals.update", "stats.update", "progress.update", "xp.update":
			_p19u_take(d, d.get("derived") if d.get("derived") is Dictionary else {})
			p24t_take(d.get("derived"))
		"entity.hp":
			if sid >= 0 and int(d.get("id", -1)) == sid and d.get("hp") != null:
				_p19u.hp = float(d.hp)
				if d.get("maxHp") != null:
					_p19u.mhp = float(d.maxHp)
		"combat.event":
			if sid >= 0 and int(d.get("dst", -1)) == sid and d.get("dstHp") != null:
				_p19u.hp = float(d.dstHp)
		"revive.result":
			if (d.get("id") == null or int(d.id) == sid) and (d.get("ok") == null or bool(d.ok)):
				_p19u_take(d, {})

func _p19u_take(s: Dictionary, der: Dictionary) -> void :
	if s.get("hp") != null:
		_p19u.hp = float(s.hp)
	if s.get("mp") != null:
		_p19u.mp = float(s.mp)
	for src in [s, der]:
		if src.get("maxHp") != null:
			_p19u.mhp = float(src.maxHp)
		if src.get("maxMp") != null:
			_p19u.mmp = float(src.maxMp)

func _p19u_cur(slot: String) -> float:
	var v: = float(_p19u.hp if slot == "hp" else _p19u.mp)
	if v >= 0.0:
		return v
	return float(main.hp if slot == "hp" else main.mp) if main != null else 0.0

func _p19u_max(slot: String) -> float:
	var m: = float(main.max_hp if slot == "hp" else main.max_mp) if main != null else 0.0
	if m > 0.0:
		return m
	return maxf(0.0, float(_p19u.mhp if slot == "hp" else _p19u.mmp))







var _p19v_hw_wait: = false
var _p19v_dv_wait: = false

func _p19v_frame(t: String) -> void :
	match t:
		"hwan.update":
			_p19v_hw_wait = false
		"devil.update":
			_p19v_dv_wait = false
		"zone.init":
			_p19v_hw_wait = false
			_p19v_dv_wait = false

func _p19v_auto(x) -> void :
	if _casting() or _self_dead():
		return
	var now: = Time.get_ticks_msec()
	if bool(cfg.get("autoBerserk", false)) and not _p19v_hw_wait:
		var b = load("res://scripts/berserk.gd").instance
		var fighting: bool = str(x.get("phase", "")) == "engage" and x.get("targetId") != null
		if b != null and fighting and not bool(b.on) and int(b.max_n) > 0 and int(b.count) >= int(b.max_n):
			_p19v_hw_wait = true
			b.set("_p19v_quiet_until", now + 5000)
			b.set("_p19r_tap_at", now)
			_send("hwan.activate", {})
			print("JOBSRO macro auto berserk (gauge %d/%d)" % [int(b.count), int(b.max_n)])
	if bool(cfg.get("autoDevil", false)) and not _p19v_dv_wait:
		var dv = load("res://scripts/devil.gd").instance
		if dv != null and dv.mode() == "available":
			_p19v_dv_wait = true
			dv.set("_p19v_quiet_until", now + 5000)
			dv.set("_p19r_tap_at", now)
			_send("devil.activate", {})
			print("JOBSRO macro auto devil")


const P20P_KEYS: = ["dontAttack", "autoAcceptRes", "autoRes", "useResScroll", "buffParty", "autoRelog"]
const P20P_RES_RANGE: = 50.0
const P20P_BUFF_RANGE: = 35.0
const P20P_RES_WAIT_MS: = 30000.0
const P20P_BUFF_WAIT_MS: = 8000.0
const P20P_SCROLL_DELAY_MS: = 3000.0
const RES_SCROLL: = "res_scroll"
var _p20p_mtl: = {}
var _p20p_mbuffs: = {}
var _p20p_res_tries: = {}
var _p20p_res_refused: = {}
var _p20p_last_cast: = {}
var _p20p_pbuff_tries: = {}
var _p20p_pbuff_block: = {}
var _p20p_scroll_sending: = false
var _p20p_scroll_next: = 0.0
var _p20p_scroll_block: = ""
var _p20p_pvp_death: = false
var _p20p_scroll_missing: = false

func _p20p_local_path(cid) -> String:
	return "user://macro_p20p_%s.json" % str(cid)


func _p20p_local_merge(cid, raw) -> void :
	if cid == null or not FileAccess.file_exists(_p20p_local_path(cid)):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(_p20p_local_path(cid)))
	if not (j is Dictionary):
		return
	for kk in P20P_KEYS:
		if not (raw is Dictionary and raw.has(kk)) and j.has(kk):
			cfg[kk] = j[kk] == true

func _p20p_local_save() -> void :
	if char_id == null:
		return
	var o: = {}
	for kk in P20P_KEYS:
		o[kk] = bool(cfg.get(kk, false))
	var f: = FileAccess.open(_p20p_local_path(char_id), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(o))

func p20p_on_frame(t: String, d: Dictionary) -> void :
	match t:
		"zone.init":
			var s = d.get("self")
			if s is Dictionary and s.get("maxTargetLevel") is Dictionary:
				_p20p_mtl = s.maxTargetLevel
			_p20p_mbuffs.clear()
			_p20p_dead_reset()
		"revive.offer":

			var p21f_ev = load("res://scripts/event_ctf.gd").instance
			if p21f_ev != null and p21f_ev.in_event_zone():
				pass
			elif bool(cfg.get("autoAcceptRes", false)) and str(d.get("kind", "")) == "skill" and d.get("offerId") != null:
				_send("revive.respond", {"offerId": int(d.offerId), "accept": true})
				print("JOBSRO macro auto accept res offer %s from %s" % [str(d.offerId), str(d.get("casterName", ""))])
				_p20p_answered.call_deferred(int(d.offerId))
		"revive.result":
			var rid: = int(d.get("id", -1)) if d.get("id") != null else -1
			if rid < 0 or _is_self(rid):
				if d.get("ok") == null or bool(d.get("ok")):
					_p20p_dead_reset()
			elif rid >= 0:
				_p20p_res_refused.erase(rid)
		"combat.death":
			if _is_self(d.get("id")):
				var kl = _ent(d.get("killerId"))
				_p20p_pvp_death = kl != null and str(kl.kind) == "player" and not _is_self(d.get("killerId"))

func _p20p_answered(offer_id: int) -> void :
	var rp = load("res://scripts/ui/revive_prompt.gd")
	if rp.offer is Dictionary and int(rp.offer.get("offerId", -1)) == offer_id:
		rp.offer["answered"] = true
		if rp.instance != null and is_instance_valid(rp.instance):
			rp.instance._refresh()

func _p20p_dead_reset() -> void :
	_p20p_scroll_block = ""
	_p20p_scroll_next = 0.0
	_p20p_pvp_death = false
	_p20p_scroll_missing = false


func _p20p_dead_tick(x) -> void :
	if not bool(cfg.get("useResScroll", false)) or _p20p_scroll_block != "":
		return
	var now: = _now()
	if now - float(x.get("p20pDeadAt", now)) < P20P_SCROLL_DELAY_MS or now < _p20p_scroll_next:
		return
	var rp = load("res://scripts/ui/revive_prompt.gd")
	if rp.offer_pending() and str(rp.offer.get("kind", "")) != "system" and not str(rp.offer.get("skillId", "")).begins_with("system_"):
		return
	var c = load("res://scripts/event_ctf.gd").instance
	if (c != null and c.in_event_zone()) or _p20p_pvp_death or p359_scroll_blocked() != "":
		return
	var i: = _bag_index(RES_SCROLL)
	if i < 0:
		if not _p20p_scroll_missing:
			_p20p_scroll_missing = true
			_sys_text("Macro: no Resurrection Scroll in the bag.")
		return
	_p20p_scroll_missing = false
	_p20p_scroll_sending = true
	_send("inv.use", {"bagSlot": i})
	_p20p_scroll_sending = false
	_p20p_scroll_next = now + 8000.0
	print("JOBSRO macro res scroll (bag %d)" % i)

func _p20p_err(d: Dictionary) -> void :
	var key: = str(d.get("key", ""))
	if key.begins_with("err.res_scroll."):
		if key == "err.res_scroll.cooldown":
			_p20p_scroll_next = _now() + float(d.get("remainingMs", d.get("params", {}).get("remainingMs", 10000))) + 500.0
		elif key.contains("event") or key.contains("pvp") or key.contains("not_dead") or key.contains("alive"):
			_p20p_scroll_block = key
		else:
			_p20p_scroll_next = _now() + 3000.0
		return
	if _p20p_last_cast.is_empty() or _now() - float(_p20p_last_cast.at) > 3000.0:
		return
	if str(d.get("key", "")) == "err.speed.active":
		return
	var gid: = _p18h_cast_gid(d)
	if gid != "" and gid != str(_p20p_last_cast.gid):
		return
	var tid: = int(_p20p_last_cast.tid)
	if str(d.get("code", "")) == "ERR_RANGE":
		p387_range_refused(tid, str(_p20p_last_cast.gid), str(_p20p_last_cast.kind))
	elif str(_p20p_last_cast.kind) == "res" and str(d.get("key", "")) == "err.revive.already_offered":
		p377_offer_until[tid] = _now() + P20P_RES_WAIT_MS
		print("JOBSRO macro res on %d: an offer is waiting - again in %.0f s if he is still dead" % [tid, P20P_RES_WAIT_MS / 1000.0])
	elif str(_p20p_last_cast.kind) == "res" and p370_res_temporary(d):
		p370_res_hold(tid, d, str(_p20p_last_cast.gid))
		p377_offer_until.erase(tid)
	elif str(_p20p_last_cast.kind) == "res":
		_p20p_res_refused[tid] = true
		print("JOBSRO macro res refused on %d (%s) - not retried" % [tid, key])
	else:
		_p20p_pbuff_block["%s|%d" % [str(_p20p_last_cast.gid), tid]] = _now() + 60000.0
	_p20p_last_cast = {}

func _p20p_member_level(m: Dictionary) -> int:
	return int(m.get("level", 0)) if m.get("level") != null else 0

func _p20p_level_id(gid) -> String:
	_load_data()
	var ids: Array = GROUPS.get(str(gid), [])
	for i in range(ids.size() - 1, -1, -1):
		if known.has(ids[i]):
			return str(ids[i])
	return ""


func _p20p_auto_res(x, now: float) -> bool:
	if not bool(cfg.get("autoRes", false)) or not (party is Dictionary) or not (party.get("members") is Array):
		return false
	var gids: Array = []
	for it in learned():
		var g = it.gid
		var d: = sk(g)
		if not d.is_empty() and str(d.get("k", "")) == "revive" and str(d.get("t", "")) == "corpse" and _buf_area(d) <= 0.0 and not d.has("dis"):
			gids.append(g)
	if gids.is_empty():
		return false
	var me: = _self_pos()
	for m in party.members:
		if not (m is Dictionary) or _is_self(m.get("entityId")):
			continue
		var en = p381_member_ent(m)
		var eid: = int(en.id) if en != null and en.get("id") != null else int(m.get("entityId", -1))
		if en == null or not bool(en.dead):
			_p20p_res_refused.erase(eid)
			p370_res_wait.erase(eid)
			p377_offer_until.erase(eid)
			continue
		if now < float(p377_offer_until.get(eid, 0.0)):
			continue
		if _p20p_res_refused.has(eid) or _dist(me, Vector2(en.bx, en.bz)) > p386_reach():
			p370_res_wait.erase(eid)
			continue
		if now < float(p370_res_wait.get(eid, 0.0)):
			_status("reviving", str(m.get("name", "")))
			return true
		for g in gids:
			var mtl = _p20p_mtl.get(_p20p_level_id(g))
			if mtl != null and _p20p_member_level(m) > int(mtl):
				continue
			var key: = "%s|%d" % [str(g), eid]
			if now - float(_p20p_res_tries.get(key, -1000000000000.0)) < P20P_RES_WAIT_MS:
				continue
			if not _buf_ready(g):
				var item = _lo_item_of("buff")
				var wt = _wtype(item) if item != null else null
				if wt != null and _buf_ready(g, wt):
					var res = _lo_ensure(item, now, "buff")
					if res == "pending" or res == "worn":
						_status("switching")
						return true


				var lw = _p21g_list_weapon(g)
				if lw != null:
					if x.restoreWeaponItemId == null:
						var w0 = equip.get("weapon")
						x.restoreWeaponItemId = x.fightWeaponItemId if x.fightWeaponItemId != null else (str(w0.itemId) if w0 is Dictionary else null)
					var r2: = _d2(lw, now, "buff", false)
					if r2 == "pending":
						_status("switching")
						return true
				continue
			var p356_d: = _dist(me, Vector2(en.bx, en.bz))
			if p356_d > p387_reach(eid) or p387_settling():
				var p356_to: = Vector2(en.bx, en.bz)
				if p356_d > p387_reach(eid):
					_move(p356_to + (me - p356_to).normalized() * (p387_reach(eid) * 0.6), now)
				_status("moving", str(m.get("name", "")))
				return true
			_p20p_res_tries[key] = now
			p377_offer_until[eid] = now + P20P_RES_WAIT_MS
			_p20p_last_cast = {"gid": str(g), "tid": eid, "at": now, "kind": "res"}
			_cast(g, eid)
			_status("reviving", str(m.get("name", "")))
			print("JOBSRO macro auto res %s -> %s (%d)" % [str(g), str(m.get("name", "")), eid])
			return true
	return false


func _p20p_passive(x, now: float) -> void :
	if x.phase == "engage" or x.targetId != null or bool(x.get("autosArmed", false)):
		_send("combat.stop", {})
		x.targetId = null
		x.phase = "acquire"
		x.autosArmed = false
	if _p18h_emergency(x, now):
		return
	if _buff_phase(x, cfg, null, now):
		return
	_status("idle")


func _p20p_party_buff(x, a: Dictionary, now: float) -> bool:
	if not bool(cfg.get("buffParty", false)):
		p376_party_off_hint()
		return false
	if not (party is Dictionary) or not (party.get("members") is Array) or (party.members as Array).size() < 2:
		return false
	var gids: Array = []
	for n2 in a.buffs:
		if n2.t != "skill" or x.dropped.has(n2.id):
			continue
		var d: = sk(n2.id)
		if not d.is_empty() and str(d.get("k", "")) == "buff" and str(d.get("t", "")) == "ally"\
		and (int(d.get("tfa", 0)) == 1 or _p20v_family(str(n2.id)) == "warrior_guarda_divide_")\
		and _buf_area(d) <= 0.0 and not d.has("dis"):
			gids.append(n2.id)
	var p83_as: = p83_member_buffs()
	if p83_as.is_empty():
		return false
	var me: = _self_pos()
	var mems: Array = []
	for m in party.members:
		if m is Dictionary and not _is_self(m.get("entityId")):
			var en = _ent(int(m.get("entityId", -1)))
			if en != null and not bool(en.dead) and str(en.kind) == "player" and _dist(me, Vector2(en.bx, en.bz)) <= p386_reach():
				mems.append(int(en.id) if en.get("id") != null else int(m.entityId))
	if mems.is_empty():
		return false
	mems.shuffle()
	var sn: = _snow()
	for eid in mems:
		var p83_g: Array = p83_as.get(p83_cid_of(eid), [])
		for g in p83_g:
			if P20ZP_CYCLES.has(str(g)):
				continue
			var key: = "%s|%d" % [str(g), eid]
			if now < float(_p20p_pbuff_block.get(key, 0.0)) or now - float(_p20p_pbuff_tries.get(key, -1000000000000.0)) < P20P_BUFF_WAIT_MS:
				continue
			var have: = false
			for b in _p20p_mbuffs.get(eid, []):
				if b is Dictionary and str(b.get("groupId", "")) == str(g) and ( not _p21e_timed(b) or float(b.expiresAt) - sn > 3000.0 or (pwb_link(str(g)) and float(b.expiresAt) > sn)):
					have = true
			if have or _p20v_full(str(g), mems, now, eid) or _p20zi_blocked(str(g), eid):
				continue
			if p385_walk(eid, now):
				return true
			if not _buf_ready(g):
				if not p354_swap_ok(str(g)):
					p376_link_hint(str(g), eid)
					continue
				var p354_r: = _p18j_cast(x, str(g), now, str(g), eid)
				if p354_r == "wait":
					return true
				if p354_r != "done":
					continue
				_p20p_pbuff_tries[key] = now
				_p20p_last_cast = {"gid": str(g), "tid": eid, "at": now, "kind": "buff"}
				return true
			_p20p_pbuff_tries[key] = now
			_p20p_last_cast = {"gid": str(g), "tid": eid, "at": now, "kind": "buff"}
			_cast(g, eid)
			return true
	return false





const P20V_LIMIT: = {"cleric_blessa_str_": 4, "cleric_blessa_int_": 4, "warrior_guarda_divide_": 2, 
	"warrior_guarda_physical_": 2, "warrior_guarda_magic_a": 2, "warrior_guarda_magic_b": 2, "warrior_guarda_aggro_": 2, 
	"warrior_guarda_intercept_": 2, "warrior_guarda_magic_block": 2}

static func _p20v_family(gid: String) -> String:
	if gid.begins_with("warrior_guarda_magic_block"):
		return "warrior_guarda_magic_block"
	for f in P20V_LIMIT:
		if gid.begins_with(f):
			return "warrior_guarda_magic_" if f.begins_with("warrior_guarda_magic_") else f
	return ""

func _p20v_has(list, fam: String) -> bool:
	if not (list is Array):
		return false
	for b in list:
		if b is Dictionary and _p20v_family(str(b.get("groupId", ""))) == fam:
			return true
	return false

func _p20v_full(gid: String, mems: Array, now: float, p354_for: = -1) -> bool:
	var fam: = _p20v_family(gid)
	if fam == "" or pwb_screen(gid):
		return false
	var lim: = 2
	for f in P20V_LIMIT:
		if _p20v_family(f + "x") == fam:
			lim = int(P20V_LIMIT[f])
	var n: = 1 if p354_mine_has(buffs, fam) and not pwb_link(gid) else 0
	for eid in _p20p_mbuffs:
		if int(eid) == p354_for:
			continue
		if _in_party(int(eid)) and p354_mine_has(_p20p_mbuffs[eid], fam):
			n += 1
	for key in _p20p_pbuff_tries:
		var parts: = str(key).split("|")
		if parts.size() == 2 and _p20v_family(parts[0]) == fam and now - float(_p20p_pbuff_tries[key]) < 3000.0\
		and not _p20v_has(_p20p_mbuffs.get(int(parts[1]), []), fam):
			n += 1
	return n >= lim


func _p20za_for_others(gid: String, d: Dictionary) -> bool:
	return str(d.get("k", "")) == "buff" and str(d.get("t", "")) == "ally"\
	and (int(d.get("tfa", 0)) == 1 or _p20v_family(gid) == "warrior_guarda_divide_")\
	and _buf_area(d) <= 0.0 and not d.has("dis")

func _p20za_others_only(gid) -> bool:
	var d: = sk(gid)
	return str(d.get("t", "")) == "ally" and int(d.get("tfs", 1)) == 0



const P20ZD_SERVER_KEEPS: = ["cleric_blessa_physical_", "cleric_blessa_magical_"]

func _p20zd_fades_back(c: Dictionary) -> bool:
	if str(c.get("set", "")) != "buff":
		return false
	var g: = str(c.gid)
	for p in P20ZD_SERVER_KEEPS:
		if g.begins_with(p):
			return false
	var r: = sk(c.gid)
	if r.is_empty() or not (r.get("kw") is Array) or (r.kw as Array).is_empty():
		return false
	var back = p372_back_weapon()
	var bt = _wtype(back) if back != null else null
	return bt == null or not (bt in r.kw)


const P20ZI_BACKOFF_MS: = 3000.0
const P20ZI_EARLY_MS: = 3000.0
static var P20ZI_FAM = null
var _p20zi_removed: = {}

static func p20zi_family(gid: String) -> String:
	if P20ZK_SEEN.has(gid):
		return str(P20ZK_SEEN[gid])
	if P20ZI_FAM == null:
		P20ZI_FAM = {}
		if FileAccess.file_exists("res://data/buff_families.json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/buff_families.json"))
			if d is Dictionary:
				P20ZI_FAM = d
	if P20ZI_FAM.has(gid):
		return str(P20ZI_FAM[gid])
	if P_RX_FAM == null:
		P_RX_FAM = RegEx.create_from_string("_[a-z]$")
	var m: = P_RX_FAM.search(gid)
	return gid.left(m.get_start()) if m != null else gid

func _p20zi_now() -> float:
	return float(Time.get_ticks_msec()) if fake_ms < 0.0 else fake_ms



func _p20zi_blocked(gid: String, eid: int) -> bool:
	var fam: = p20zi_family(gid)
	var is_self: bool = main != null and eid == int(main.self_id)
	if not is_self and _p20zi_now() - float(_p20zi_removed.get("%d|%s" % [eid, fam], -1000000000000.0)) < P20ZI_BACKOFF_MS:
		return true
	var list = buffs if main != null and eid == int(main.self_id) else _p20p_mbuffs.get(eid, [])
	if gid.begins_with("warrior_guarda_"):
		return false
	if list is Array:
		for b in list:
			if b is Dictionary:
				var g: = str(b.get("groupId", ""))
				var bf: = str(b.family) if b.get("family") != null else p20zi_family(g)
				if g != gid and g != "" and bf == fam:
					return true
	return false

func _p20zi_track(eid: int, old, now_list) -> void :
	if eid < 0 or not (old is Array) or not (now_list is Array):
		return
	var still: = {}
	for b in now_list:
		if b is Dictionary:
			still[str(b.get("groupId", ""))] = true
			if b.get("family") != null and str(b.get("groupId", "")) != "":
				P20ZK_SEEN[str(b.groupId)] = str(b.family)
	var sn: = _snow()
	for b in old:
		if not (b is Dictionary):
			continue
		var g: = str(b.get("groupId", ""))
		if g == "" or still.has(g) or g.begins_with("item:"):
			continue
		var ex: = float(b.get("expiresAt", 0)) if b.get("expiresAt") != null else 0.0
		if bool(b.get("maintained", false)) or ex <= 0.0 or ex - sn > P20ZI_EARLY_MS:
			_p20zi_removed["%d|%s" % [eid, p20zi_family(g)]] = _p20zi_now()
			print("JOBSRO macro: %s removed early from %d - no re-cast for 2 min" % [g, eid])


var _p20zj_next: = 0.0

func _p20zj_radius_log() -> void :
	if e == null or not running or _self() == null:
		return
	var d: = _self_pos().distance_to(e.get("huntStart", e.anchor))
	e["p20zjMax"] = maxf(float(e.get("p20zjMax", 0.0)), d)
	var now: = _now()
	if now >= _p20zj_next:
		_p20zj_next = now + 60000.0
		print("JOBSRO macro circle: now %.1f u, largest %.1f u from the centre (radius %d)" % [d, float(e.p20zjMax), int(cfg.radiusU)])


static var P20ZK_SEEN: = {}






func _p20zm_cooldown_refusal(d: Dictionary) -> void :
	var code: = str(d.get("code", ""))
	var key: = str(d.get("key", ""))
	if code != "ERR_COOLDOWN" and not key.contains("cooldown") and not key.contains("not_ready"):
		return
	var gid: = _p18h_cast_gid(d)
	if gid == "":
		return
	var p = d.get("params") if d.get("params") is Dictionary else {}
	var rem: = clampf(float(d.get("remainingMs", p.get("remainingMs", 2000))), 250.0, 30000.0)
	cooldowns[gid] = _snow() + rem
	print("JOBSRO macro: %s not ready - retry in %.1f s" % [gid, rem / 1000.0])
	if e != null and e.get("buffTries") is Dictionary and e.buffTries.get(gid) is Array and not (e.buffTries[gid] as Array).is_empty():
		(e.buffTries[gid] as Array).pop_back()
	if e != null and e.get("dropped") is Dictionary:
		e.dropped.erase(gid)


var _p20zo_last: = {}

func _p20zo_why(gid: String, why: String) -> void :
	var kind: = why.get_slice(" (", 0)
	if str(_p20zo_last.get(gid, "")) == kind:
		return
	_p20zo_last[gid] = kind
	print("JOBSRO macro buff %s: %s" % [gid, why])






const P20ZP_CYCLES: = {"bard_recovera_mpheal_a": "mpPct", "cleric_heala_cycle_a": "hpPct"}
var _p20zp_served: = {}

func _p20zp_round_on(gid: String) -> bool:
	return P20ZP_CYCLES.has(gid) and bool(cfg.get("buffParty", false)) and party is Dictionary and party.get("members") is Array and (party.members as Array).size() >= 2

func _p20zp_cycle_round(a: Dictionary, now: float, x = null) -> bool:
	var gids: Array = []
	for n2 in a.buffs:
		if n2.t == "skill" and _p20zp_round_on(str(n2.id)) and not sk(n2.id).is_empty():
			gids.append(str(n2.id))
	if gids.is_empty():
		return false
	var mems: = _buf_members()
	var p352_w: = p352_cycle_weapons(a)
	for g in gids:
		var p352_swap: = false
		if not _buf_ready(g):
			var wi = p352_w.get(g, {}).get("item")
			if x == null or wi == null or not _buf_ready(g, _wtype(wi)):
				continue
			p352_swap = true
		var key: String = P20ZP_CYCLES[g]
		var best = null
		for m in mems:
			if bool(m.dead) or bool(m.linkdead) or not bool(m.inView) or float(m.dist) > P20P_BUFF_RANGE:
				continue
			if not _is_self(m.get("entityId")) and not p369_ticked(int(m.entityId), g):
				continue
			if _buf_left(m, g, _snow()) > 3000.0 or _buf_left(m, g, _snow()) == INF:
				continue
			var served: = float(_p20zp_served.get("%s|%d" % [g, int(m.entityId)], -1000000000000.0))
			if now - served < 2500.0:
				continue
			if best == null or float(m[key]) < float(best[key]) - 0.5 or (absf(float(m[key]) - float(best[key])) <= 0.5 and served < float(_p20zp_served.get("%s|%d" % [g, int(best.entityId)], -1000000000000.0))):
				best = m
		if best == null:
			continue
		if p352_swap:
			var p352_r: = p352_swap_for(x, a, p352_w[g], now)
			if p352_r == "pending":
				return true
			if p352_r == "failed" or not _buf_ready(g):
				continue
		_p20zp_served["%s|%d" % [g, int(best.entityId)]] = now
		print("JOBSRO macro cycle %s -> %s (%s %.0f%%)" % [g, str(best.name), key, float(best[key])])
		_cast(g, int(best.entityId))
		return true
	return false


var _p20zr_hold_until: = 0.0




static func _p21e_timed(b: Dictionary) -> bool:
	if bool(b.get("maintained", false)):
		return false
	return b.get("expiresAt") != null and float(b.get("expiresAt", 0)) > 0.0



const P21E_SONGS: = ["bard_speedupa_hitrate_a", "bard_battlaa_guard_a", "bard_battlaa_guard_b"]

func _p21e_one_song(s: Array) -> void :
	var first: = ""
	var out: Array = []
	for it in s:
		var fam: = _p21e_song_of(str(it.get("gid", "")))
		if fam != "":
			if first == "":
				first = fam
			elif fam != first:
				continue
		out.append(it)
	if out.size() != s.size():
		s.clear()
		s.append_array(out)


static func _p21e_song_of(gid: String) -> String:
	for f in P21E_SONGS:
		if gid == f or gid.begins_with(f + "_"):
			return f
	return ""




func _p21e_speed_refusal(d: Dictionary) -> void :
	if str(d.get("key", "")) != "err.speed.active":
		return
	var p: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
	var u: = float(p.get("until", 0)) if p.get("until") != null else 0.0
	var left: = clampf(u - _snow(), 2000.0, 3600000.0) if u > 0.0 else 60000.0
	var gid: = _p18h_cast_gid(d)
	if gid == "" and d.get("q") == null and not _p21h_last_ok.is_empty() and _now() - float(_p21h_last_ok.at) < 3000.0:
		gid = str(_p21h_last_ok.gid)
	if gid != "":
		cooldowns[gid] = maxf(float(cooldowns.get(gid, 0)), _snow() + left)
		if e != null and e.get("buffTries") is Dictionary and e.buffTries.get(gid) is Array and not (e.buffTries[gid] as Array).is_empty():
			(e.buffTries[gid] as Array).pop_back()
		print("JOBSRO macro: %s refused (another speed effect) - wait %.0f s" % [gid, left / 1000.0])
		return
	var rq: = str(_net.request_of(d.get("q")))
	var req = JSON.parse_string(rq.substr(8)) if rq.begins_with("inv.use ") else null
	if req is Dictionary and req.get("bagSlot") != null:
		var i: = int(req.bagSlot)
		var st = bag[i] if i >= 0 and i < bag.size() else null
		if st is Dictionary:
			var g: = str(_idef(st.get("itemId")).get("cooldownGroup", ""))
			if g != "":
				_p19i_holds[g] = {"until": _now() + left, "buff": ""}
				_pot_prev.erase(g)
				print("JOBSRO macro: item group %s refused (another speed effect) - wait %.0f s" % [g, left / 1000.0])



func _p21g_list_weapon(gid):
	for n2 in cfg.get("buffs", []):
		if n2 is Dictionary and str(n2.get("t", "")) == "weapon" and n2.get("id") != null and _w2(n2.id):
			if _buf_ready(gid, _wtype(n2.id)):
				return n2.id
	return null


var _p21h_last_ok: = {}






const P22B_UNI: = ["zb", "ps", "bu", "fz", "fb", "es"]
const P22B_PUR: = ["se", "cshp", "csit", "csmd", "csmp", "cspd", "cssr"]
var _p22b_first: = {}

func _p22b_seen() -> void :
	var t: = _snow()
	var live: = {}
	for st in statuses:
		if st is Dictionary and float(st.get("expiresAt", 0)) > t:
			var c: = str(st.get("code", ""))
			live[c] = true
			if not _p22b_first.has(c):
				_p22b_first[c] = _now()
	for c in _p22b_first.keys():
		if not live.has(c):
			_p22b_first.erase(c)

func _p22b_on(codes: Array) -> String:
	var t: = _snow()
	for st in statuses:
		if st is Dictionary and float(st.get("expiresAt", 0)) > t and str(st.get("code", "")) in codes:
			return str(st.code)
	return ""

func _p22b_item(group: String) -> int:
	var pick = (ap.get("pillPur", {}) if group == "purification" else ap.pill).get("itemDefId")
	if pick != null and str(_idef(pick).get("cooldownGroup", "")) == group:
		var i0: = _bag_index(pick)
		if i0 >= 0:
			return i0
	for i in bag.size():
		var stk = bag[i]
		if stk is Dictionary and stk.get("itemId") != null:
			var df: Dictionary = _idef(stk.itemId)
			if str(df.get("cooldownGroup", "")) == group and df.get("cure") != null:
				return i
	return -1

func _p22b_pills() -> void :
	for k in [["pill", P22B_UNI], ["purification", P157_PUR]]:
		var slot_on: bool = bool(ap.pill.get("enabled", false)) if k[0] == "pill" else bool(ap.get("pillPur", {}).get("enabled", false))
		if not slot_on:
			_pot_trace("pill", "skipped", "disabled " + str(k[0]))
			continue
		var code: = _p22b_on(k[1])
		if code == "":
			continue
		if p212_nocure.has(p212_status_key(code)):
			continue
		if _snow() < float(item_cd.get(k[0], 0)):
			_pot_trace("pill", "skipped", "cooldown " + str(k[0]))
			continue
		var i: = _p22b_item(str(k[0]))
		if i < 0:
			_pot_trace("pill", "skipped", "missing_in_bag " + str(k[0]))
			continue
		var r: = potion_send(i, true)
		print("JOBSRO p22b pill %s for %s -> %s (%d ms after the status)" % [str(bag[i].get("itemId")), code, r, int(_now() - float(_p22b_first.get(code, _now())))])
		_pot_trace("pill", "sent" if r == "sent" else "skipped", "request" if r == "sent" else r)








const P23B_RUN_MS: = 120000.0
var _p23b_resume_until: = 0.0

static func _p23b_path(cid) -> String:
	return "user://macro_full_%s.json" % str(cid)

static func p23b_run_path() -> String:
	return "user://macro_run.json"

func _p23b_device_save() -> void :
	if char_id == null:
		return
	var f: = FileAccess.open(_p23b_path(char_id), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"macro": serialize_macro(), "ap": serialize_ap(), "at": Time.get_unix_time_from_system()}))

func _p23b_device_load(cid, srv_macro, srv_ap) -> void :
	if cid == null or not FileAccess.file_exists(_p23b_path(cid)):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(_p23b_path(cid)))
	if not (j is Dictionary):
		return
	if j.get("ap") is Dictionary:
		hydrate_ap(cid, j.ap)
		if JSON.stringify(serialize_ap()) != JSON.stringify(srv_ap):
			_save_gen["ap"] += 1
			_flush_save("ap")
	if j.get("macro") is Dictionary:
		hydrate_macro(cid, j.macro)
		if JSON.stringify(serialize_macro()) != JSON.stringify(srv_macro):
			_save_gen["macro"] += 1
			_flush_save("macro")
	print("JOBSRO p23b macro settings from the device (char %s)" % str(cid))


func p23b_mark_running() -> void :
	if running and char_id != null:
		var f: = FileAccess.open(p23b_run_path(), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"char": str(char_id), "at": Time.get_unix_time_from_system()}))

func _p23b_frame(t: String) -> void :
	if t == "world.ready" or t == "world.activate" or t == "zone.init":
		_update_timer.call_deferred()
		if t != "zone.init":
			get_tree().create_timer(1.5).timeout.connect(_update_timer)
	if t == "world.activate" or t == "world.ready":
		_p23b_try_resume()

func _p23b_try_resume() -> void :
	if not FileAccess.file_exists(p23b_run_path()):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(p23b_run_path()))
	DirAccess.remove_absolute(p23b_run_path())
	if not (j is Dictionary) or str(j.get("char", "")) != str(char_id):
		return
	if Time.get_unix_time_from_system() - float(j.get("at", 0)) > P23B_RUN_MS / 1000.0:
		return
	_p23b_resume_until = _now() + 15000.0
	_p23b_resume_from = _now()
	_p23b_resume_step()

func _p23b_resume_step() -> void :
	if running or e != null:
		return
	if _gameplay_ready() and not _self_dead():
		print("JOBSRO p23b macro resumed after the channel switch")
		start()
		return
	if _in_world() and _self_dead():
		_p23b_resume_until = maxf(_p23b_resume_until, _now() + 1000.0)
	if _now() < _p23b_resume_until and _now() - _p23b_resume_from < P362_DEAD_WAIT_MS:
		get_tree().create_timer(0.5).timeout.connect(_p23b_resume_step)


func p23y_cd(key: String, ready_at: float) -> void :
	if key == "":
		return
	for g in load("res://scripts/skill_shared.gd").lines(key):
		if g == key or ready_at > float(cooldowns.get(g, 0)):
			cooldowns[g] = ready_at




func p24q_ev(ev: String, s: String) -> void :
	if running and e != null:
		print("JOBSRO_BOT %d %s %s" % [int(_now()), ev, s])

func p24q_kill(d: Dictionary) -> void :
	if not running or e == null:
		return
	var cur: = e.get("targetId") != null and int(e.targetId) == int(d.dst)
	if cur or _is_self(d.get("src")):
		p24q_ev("kill" if cur else "killx", "id %d src %s skill %s hitMs %s" % [int(d.dst), str(d.get("src")), str(d.get("skillId", d.get("kind"))), str(d.get("hitMs"))])

func p24q_engage(id: int) -> void :
	var n = _ent(id)
	e["p24qWant"] = id
	p24q_ev("engage", "id %d dist %.1f casting %s" % [id, _dist(_self_pos(), Vector2(n.bx, n.bz)) if n != null else -1.0, str(_casting())])

func p24q_sent(t: String, d: Dictionary) -> void :
	if not running or e == null or e.get("p24qWant") == null:
		return
	if t != "skill.cast" and t != "combat.attack":
		return
	var tid = d.get("targetId", d.get("id"))
	if tid != null and int(tid) == int(e.p24qWant):
		p24q_ev("send", "%s %s tid %d" % [t, str(d.get("groupId", "")), int(tid)])
		e["p24qWant"] = null







var _p24r_depth: = 0
var _p24r_wake_at: = 0.0
var _p24r_other: = {}

func p24r_again() -> void :
	if _p24r_depth >= 2:
		return
	_p24r_depth += 1
	_engine_tick()
	_p24r_depth -= 1

func p24r_kill_seen(id: int) -> void :
	if running and e != null and e.get("targetId") != null and int(e.targetId) == id:
		call_deferred("p24r_again")

func p24r_during_lock(x: Dictionary, me: Vector2, now: float) -> void :
	if str(x.phase) == "engage" and x.targetId != null:
		var t = _ent(x.targetId)
		if t == null or bool(t.dead) or _dead_seen.has(int(x.targetId)):
			p24q_ev("drop", "id %s why %s (in lock)" % [str(x.targetId), "gone" if t == null else ("dead" if bool(t.dead) else "dstHp0")])
			if t != null:
				x.lastKillAt = now
			x.targetId = null
			x.phase = "acquire"
	if str(x.phase) == "acquire" and not _buf_active():
		var rooted: = _rooted()
		var reach: = _max_reach() + REACH_SLACK
		var bl: Dictionary = x.blacklist
		var reachable: = func(t) -> bool:
			if _dist(me, t.p) <= reach:
				return true
			if rooted:
				return false
			return _path_clear(me, t.p, reach)
		var s = _pick(_monsters(), me, reach if rooted else INF, bl, now, {"contact": CONTACT_REACH, "reachable": reachable})
		if s != null:
			_engage(int(s), now)
			x["p24sProv"] = true
	p24r_wake()

func p24r_wake() -> void :
	if cast_until <= _p24r_wake_at + 1.0 or not is_inside_tree():
		return
	_p24r_wake_at = cast_until
	var wait: = maxf(0.01, (cast_until - _now()) / 1000.0 + 0.015)
	get_tree().create_timer(wait).timeout.connect( func() -> void :
		if running and e != null and _in_world() and not _casting():
			p24r_again())






func p24s_fresh_pick(x: Dictionary) -> void :
	if not bool(x.get("p24sProv", false)) or _casting():
		return
	x["p24sProv"] = false
	if str(x.phase) == "engage":
		x.targetId = null
		x.phase = "acquire"







const P24T_SKILL_PAD: = 1.2
var _p24t_range: = 0.0
var _p24t_extra: = 0.0
var _p24t_qs: = {}

func p24t_take(dv) -> void :
	if dv is Dictionary and dv.get("attackRangeU") != null and float(dv.attackRangeU) > 0.0:
		_p24t_range = float(dv.attackRangeU)

func p24t_reach() -> float:
	return _p24t_range

func p24t_lock(d: Dictionary, dur: float) -> void :
	var mult: = 2.0 if _status_on(["fb"]) else 1.0
	var start_local: = _now()
	if d.get("at") != null and _net != null and float(_net.get("server_time0")) > 0.0:
		start_local = _now() - (float(_net.server_now()) - float(d.at))
	var end: = start_local + float(d.get("castMs", 0)) + (dur - float(d.get("castMs", 0))) * mult + _p24t_extra
	for k in ["lockUntil", "busyUntil", "actionUntil"]:
		if d.get(k) != null and _net != null:
			end = maxf(end, _now() + (float(d[k]) - float(_net.server_now())))
	cast_until = maxf(cast_until, end)
	_p24t_extra *= 0.5

func p24t_busy() -> void :
	_p24t_extra = minf(1500.0, _p24t_extra + 150.0)

func p24t_mark_sent() -> void :
	if _net == null or not running:
		return
	_p24t_qs[int(_net.get("_q"))] = _now()
	if _p24t_qs.size() > 128:
		var keys: = _p24t_qs.keys()
		keys.sort()
		for i in 64:
			_p24t_qs.erase(keys[i])

func p24t_bot_q(q) -> bool:
	return q != null and _p24t_qs.has(int(q))







func p24u_cur_weapon(x: Dictionary):
	if x.get("swap") is Dictionary and x.swap.get("itemId") != null:
		return str(x.swap.itemId)
	var w = equip.get("weapon")
	return str(w.itemId) if w is Dictionary and w.get("itemId") != null else null

func p24u_order(s: Array, w) -> Array:
	if w == null:
		return s
	var first: Array = []
	var rest: Array = []
	for it in s:
		if it.get("weaponItemId") != null and str(it.weaponItemId) == str(w):
			first.append(it)
		else:
			rest.append(it)
	return first + rest





var _p24v_sig: = {}
var _p24v_sig_loaded: = false

func p24v_sig_path() -> String:
	return "user://lo_sig_%s.json" % str(char_id if char_id != null else "x")

static func p24v_sig_of(st: Dictionary) -> String:
	return "%s|%d" % [str(st.get("itemId", "")), int(st.get("plus", 0))]

func p24v_lo_remap() -> void :
	if char_id == null:
		return
	if not _p24v_sig_loaded:
		_p24v_sig_loaded = true
		if FileAccess.file_exists(p24v_sig_path()):
			var j = JSON.parse_string(FileAccess.get_file_as_string(p24v_sig_path()))
			if j is Dictionary:
				_p24v_sig = j
	var changed_sig: = false
	for u in lo_by_uid:
		var sg: = p24v_sig_of(lo_by_uid[u].stack)
		if str(_p24v_sig.get(u, "")) != sg:
			_p24v_sig[u] = sg
			changed_sig = true
	if not (lo_cfg is Dictionary) or lo_by_uid.is_empty():
		return
	var sets: Array = []
	var b = lo_cfg.get("bot")
	if b is Dictionary:
		for k in ["attack", "buff"]:
			if b.get(k) is Dictionary:
				sets.append(b[k])
	if lo_cfg.get("styles") is Array:
		for st in lo_cfg.styles:
			if st is Dictionary:
				sets.append(st)
	var bound: = {}
	for st in sets:
		for k in ["weapon", "shield"]:
			if st.get(k) != null:
				bound[str(st[k])] = true
	var moved: = 0
	for st in sets:
		for k in ["weapon", "shield"]:
			var u0 = st.get(k)
			if u0 == null or lo_by_uid.has(str(u0)) or not _p24v_sig.has(str(u0)):
				continue
			var want: = str(_p24v_sig[str(u0)])
			var cands: Array = []
			for u in lo_by_uid:
				if not bound.has(u) and p24v_sig_of(lo_by_uid[u].stack) == want:
					cands.append(u)
			if cands.size() == 1:
				print("JOBSRO p24v loadout %s %s -> %s (%s)" % [k, str(u0), str(cands[0]), want])
				st[k] = cands[0]
				bound[str(cands[0])] = true
				moved += 1
	if changed_sig:
		var f: = FileAccess.open(p24v_sig_path(), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(_p24v_sig))
	if moved > 0:
		changed.emit("loadout")







func p24x_local(server_ms: float) -> float:
	if _net == null:
		return _now()
	return _now() + (server_ms - float(_net.server_now()))

func p24x_frame(t: String, d: Dictionary) -> void :
	match t:
		"cast.ok":
			if d.get("lockUntil") != null and not bool(d.get("shared", false)):
				cast_until = p24x_local(float(d.lockUntil))
		"skill.fire":
			if d.get("lockUntil") != null and _is_self(d.get("id")):
				cast_until = p24x_local(float(d.lockUntil))
		"combat.event":
			if _is_self(d.get("dst")):
				var ms: = maxf(float(d.get("ko", 0) if d.get("ko") != null else 0), float(d.get("kb", 0) if d.get("kb") != null else 0))
				if ms > 0.0:
					cast_until = maxf(cast_until, _now() + ms)






var _p24y_pick = null
var _p24y_wait: = {}
var _p24y_fails: = {}
var _p24y_block: = {}
var _p24y_warned: = {}
var _p24y_next: = 0.0
var _p24y_run: = -1.0

func p24y_pets(now: float) -> bool:
	if e == null:
		return false
	if float(e.get("huntStart_t", 0.0)) != _p24y_run:
		_p24y_run = float(e.get("huntStart_t", 0.0))
	if now < _p24y_next or _casting() or _cc_locked() or _mounted():
		return false
	var gp = gpet
	var g_active: bool = gp is Dictionary and bool(gp.get("active", false))
	var g_dead: bool = g_active and bool(gp.get("dead", false))
	if p24y_settle("atk", g_active and not g_dead, now):
		pass
	if p24y_settle("pick", _p24y_pick is Dictionary and bool(_p24y_pick.get("active", false)), now):
		pass
	if bool(cfg.get("petAttack", true)) and not p24y_blocked("atk", now) and not _p24y_wait.has("atk"):
		if g_dead:
			var rv = ap.get("petRevive", {})
			if rv is Dictionary and rv.get("itemDefId") != null and bool(rv.get("enabled", true)):
				var ri: = _bag_index(str(rv.itemDefId))
				if ri >= 0:
					_send("inv.use", {"bagSlot": ri, "petTarget": "growth"})
					p24y_sent("atk", now)
					return true
		elif not g_active:
			var fi: = p24y_bag_of("growthPetFlute")
			if fi >= 0:
				_send("gpet.summon", {"bagSlot": fi})
				p24y_sent("atk", now)
				return true
	if bool(cfg.get("autoPick", true)) and not p24y_blocked("pick", now) and not _p24y_wait.has("pick"):
		var p_active: bool = _p24y_pick is Dictionary and bool(_p24y_pick.get("active", false))
		if not p_active:
			var si: = p_pet_scroll_slot()
			if si >= 0:
				var st = _p24y_pick.get("settings") if _p24y_pick is Dictionary else null
				if not (st is Dictionary):
					st = {"grab": true, "scope": "own", "gold": true, "equipment": true, "other": true}
				_send("pet.summon", {"bagSlot": si, "settings": st})
				p24y_sent("pick", now)
				return true
	return false

func p24y_bag_of(t: String) -> int:
	for i in bag.size():
		var stk = bag[i]
		if stk is Dictionary and stk.get("itemId") != null and str(_idef(stk.itemId).get("type", "")) == t:
			return i
	return -1

func p24y_sent(kind: String, now: float) -> void :
	_p24y_wait[kind] = now + 8000.0
	_p24y_next = now + 1500.0


func p24y_settle(kind: String, ok_now: bool, now: float) -> bool:
	if not _p24y_wait.has(kind):
		return false
	if ok_now:
		_p24y_wait.erase(kind)
		_p24y_fails[kind] = 0
		return false
	if now >= float(_p24y_wait[kind]):
		_p24y_wait.erase(kind)
		p24y_fail(kind, now)
		return false
	return true

func p24y_fail(kind: String, now: float) -> void :
	var n: = int(_p24y_fails.get(kind, 0)) + 1
	_p24y_fails[kind] = n
	if n >= 2:
		_p24y_block[kind] = now + 300000.0
		_p24y_fails[kind] = 0
		if not bool(_p24y_warned.get(kind, false)):
			_p24y_warned[kind] = true
			_sys_text("Macro: could not %s here - trying again later." % ("summon or revive your attack pet" if kind == "atk" else "summon your pick pet"))

func p24y_blocked(kind: String, now: float) -> bool:
	return now < float(_p24y_block.get(kind, 0.0))


func p24y_reset(warned: = false) -> void :
	_p24y_block.clear()
	_p24y_fails.clear()
	_p24y_wait.clear()
	if warned:
		_p24y_warned.clear()


func p24y_err(d: Dictionary) -> void :
	if _net == null or not running:
		return
	var req: = str(_net.request_of(d.get("q")))
	if req.begins_with("gpet.summon") or (req.begins_with("inv.use") and req.contains("petTarget")):
		if _p24y_wait.has("atk"):
			_p24y_wait.erase("atk")
			p24y_fail("atk", _now())
	elif req.begins_with("pet.summon"):
		if _p24y_wait.has("pick"):
			_p24y_wait.erase("pick")
			p24y_fail("pick", _now())






const P25B_READY_PAD: = 150.0
var _p25b_prev: = {}

func p25b_mark(prev: float) -> void :
	if _net == null or not net_enabled:
		return
	_p25b_prev[int(_net.get("_q"))] = prev
	if _p25b_prev.size() > 32:
		var ks: = _p25b_prev.keys()
		ks.sort()
		for i in 16:
			_p25b_prev.erase(ks[i])

func p25b_refused(d: Dictionary) -> void :
	var q = d.get("q")
	if q == null or not _p25b_prev.has(int(q)):
		return
	var prev: = float(_p25b_prev[int(q)])
	_p25b_prev.erase(int(q))
	cast_until = maxf(prev, _now() + 0.0) if str(d.get("code", "")) != "ERR_BUSY" else maxf(prev, _now() + 350.0)
	print("JOBSRO p25b refused %s %s -> lock back (%d ms left)" % [str(d.get("code", "")), str(d.get("key", "")), int(maxf(0.0, cast_until - _now()))])







const P34_SELF_FADES: = ["cleric_blessa_physical_a", "cleric_blessa_physical_b", "cleric_blessa_magical_a"]

func p34_self_skip(gid: String) -> bool:
	if not (gid in P34_SELF_FADES):
		return false
	var back = _lo_item_of("attack")
	if back == null and e != null and e.get("fightWeaponItemId") != null:
		back = e.fightWeaponItemId
	if back == null:
		var w = equip.get("weapon")
		back = str(w.itemId) if w is Dictionary else null
	var bt = _wtype(back) if back != null else null
	var kw = sk(gid).get("kw")
	var need: Array = kw if kw is Array and not (kw as Array).is_empty() else ["eu_staff"]
	return bt == null or not (bt in need)










const P37_BUSY_WAIT_MS: = 400.0

func p37_busy_refusal(d: Dictionary) -> void :
	if str(d.get("code", "")) != "ERR_BUSY" or str(d.get("key", "")) == "err.busy.downed":
		return
	var gid: = _p18h_cast_gid(d)
	if gid == "":
		return
	var in_buffs: bool = e != null and e.get("buffTries") is Dictionary and e.buffTries.has(gid)
	if not in_buffs and str(sk(gid).get("k", "")) != "imbue":
		return
	cooldowns[gid] = maxf(float(cooldowns.get(gid, 0)), _snow() + P37_BUSY_WAIT_MS)
	if in_buffs and e.buffTries.get(gid) is Array and not (e.buffTries[gid] as Array).is_empty():
		(e.buffTries[gid] as Array).pop_back()
	if e != null and e.get("dropped") is Dictionary:
		e.dropped.erase(gid)
	print("JOBSRO macro: %s busy - retry in about 1 s (not a failed try)" % gid)

func p37_imbue_up(gid: String) -> bool:
	if str(sk(gid).get("k", "")) != "imbue":
		return false
	var sn: = _snow()
	for b in buffs:
		if b is Dictionary and str(b.get("groupId", "")) == gid:
			var ex: = float(b.get("expiresAt", 0)) if b.get("expiresAt") != null else 0.0
			return ex <= 0.0 or ex - sn > _p18h_lead(gid)
	return false







func p38_imbue_of_lists() -> String:
	for which in ["buffs", "attack"]:
		for n2 in cfg.get(which, []):
			if n2 is Dictionary and str(n2.get("t", "")) == "skill" and p38_force(str(n2.get("id", ""))):
				return str(n2.id)
	return ""

func p38_first_imbue(gid: String) -> bool:
	return gid != "" and gid == p38_imbue_of_lists()

func p38_other_imbue(gid: String) -> bool:
	if not p38_force(gid):
		return false
	return gid != p38_imbue_of_lists()

static func p38_force(gid: String) -> bool:
	return gid.contains("_gigongta_")


func p49_cc_open() -> bool:
	for s in statuses:
		if s is Dictionary and str(s.get("code", "")) in ST_CC and (s.get("expiresAt") == null or float(s.get("expiresAt", 0)) <= 0.0):
			return true
	return false




func p59_manual_weapon() -> void :
	if e == null:
		return
	e.restoreWeaponItemId = null
	e.swap = null
	print("JOBSRO p59 manual weapon change: Skills Bot stopped, nothing re-equipped")
	stop_text("Skills Bot stopped: weapon changed by hand.")





func ap_master_toggle() -> void :
	ap["enabled"] = ap.get("enabled", true) == false
	changed.emit("ap")
	_save_later("ap")
	_update_timer()
	var on: bool = ap.enabled
	print("JOBSRO p77 Auto Potion %s" % ("ON" if on else "OFF"))
	var ur = UiRoot.instance
	if ur != null and ur.has_method("toast"):
		ur.toast("Auto Potion: ON" if on else "Auto Potion: OFF")
	if main != null and main.has_method("_refresh_slots"):
		main._refresh_slots()

func ap_master_on() -> bool:
	return ap.get("enabled", true) != false






func p83_member_buffs() -> Dictionary:
	var out: = {}
	for r in _buf_rules():
		if not (r is Dictionary) or str(r.get("t", "")) != "member" or r.get("id") == null:
			continue
		var d: = sk(r.get("g"))
		if d.is_empty() or str(d.get("t", "")) != "ally" or d.has("dis"):
			continue
		var cid: = id_str(r.get("id"))
		if not out.has(cid):
			out[cid] = []
		if not (r.g in out[cid]):
			out[cid].append(r.g)
	return out

func p83_cid_of(eid: int) -> String:
	if party is Dictionary and party.get("members") is Array:
		for m in party.members:
			if m is Dictionary and int(m.get("entityId", -1)) == eid:
				return id_str(m.get("charId"))
	return ""





const P85_RANGES: = [10, 20, 50, 100, 150]
const P85_RANGE_MIN: = 10
const P85_RANGE_MAX: = 150

func p85_normalize() -> bool:
	var ch: = false
	for kk in ["skipChampions", "skipGiants"]:
		if bool(cfg.get(kk, false)):
			cfg[kk] = false
			ch = true
	var allowed: Array = P85_RANGES.filter( func(v): return v >= P85_RANGE_MIN and v <= P85_RANGE_MAX)
	var want: = float(allowed.max()) if bool(cfg.get("noLimit", false)) else float(cfg.get("radiusU", 30))
	var best: int = allowed[0]
	for v in allowed:
		if absf(float(v) - want) < absf(float(best) - want):
			best = v
	if bool(cfg.get("noLimit", false)):
		cfg.noLimit = false
		ch = true
	if int(round(float(cfg.get("radiusU", 0)))) != best:
		cfg.radiusU = best
		ch = true
	if ch:
		print("JOBSRO p85 macro settings normalised: skips off, range %d" % best)
	return ch












const P87_MANUAL: = ["style"]
const P87_PERMANENT: = ["MISSING", "ERR_BAG_FULL", "ERR_TWO_HANDED", "ERR_REQ_MASTERY", "ERR_REQ_LEVEL", "ERR_RACE", "ERR_VALIDATION", "ERR_NOT_FOUND"]
const P87_BOT_PENDING_MS: = 1500.0

func p87_bot_swap_wait(now: float) -> bool:
	if lo_pending == null or bool(lo_pending.get("manual", false)):
		return false
	if now - float(lo_pending.sentAt) >= P87_BOT_PENDING_MS:
		lo_pending = null
		changed.emit("loadout")
		return false
	return true








const P91_FULL_HOLD_MS: = 1000.0

func p91_potion_full(g: String, n: Dictionary, code: String, d: Dictionary) -> bool:
	var key: = str(d.get("key", "")) if d.get("key") != null else ""
	var hp_heal: = float(n.get("restoreHp", 0)) > 0.0 or float(n.get("restoreHpPct", 0)) > 0.0
	var mp_heal: = float(n.get("restoreMp", 0)) > 0.0 or float(n.get("restoreMpPct", 0)) > 0.0
	if not (hp_heal or mp_heal):
		return false
	if not (key == "err.potion.full" or (code == "ERR_BUSY" and key == "")):
		return false
	_pot_prev.erase(g)
	item_cd[g] = maxf(float(item_cd.get(g, 0)), _snow() + P91_FULL_HOLD_MS)
	var was_h: = _p19u_cur("hp")
	var was_m: = _p19u_cur("mp")
	if hp_heal and _p19u_max("hp") > 0.0:
		_p19u.hp = _p19u_max("hp")
	if mp_heal and _p19u_max("mp") > 0.0:
		_p19u.mp = _p19u_max("mp")
	print("JOBSRO p91 potion %s refused as full: held %d ms; view hp %d->%d mp %d->%d" % [g, int(P91_FULL_HOLD_MS), 
		int(was_h), int(_p19u_cur("hp")), int(was_m), int(_p19u_cur("mp"))])
	return true


var p130_rev_at: = -1000000000000.0



func p141_job_mode() -> bool:
	var jc = load("res://scripts/jobs/job_client.gd").instance
	return jc != null and jc.has_job() and bool(jc.job.get("active", false))






const P157_PUR: = ["se", "cshp", "csit", "csmd", "csmp", "cspd", "cssr"]

func p157_hydrate(d: Dictionary, raw) -> void :
	var pp = raw.get("pillPur") if raw is Dictionary else null
	if pp is Dictionary:
		d["pillPur"] = {"itemDefId": str(pp.itemDefId) if pp.get("itemDefId") is String else null, "enabled": pp.get("enabled") != false}
		return
	var old_item = d.pill.get("itemDefId")
	var pur: = old_item != null and str(_idef(old_item).get("cooldownGroup", "")) == "purification"
	d["pillPur"] = {"itemDefId": old_item if pur else null, "enabled": bool(d.pill.get("enabled", true))}
	if pur:
		d.pill.itemDefId = null




func p158_bar() -> bool:
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc != null and ( not (jc.get("p148_casting") as Dictionary).is_empty() or jc.job.get("casting") is Dictionary):
		return true
	return main != null and main.get("p73_return_until") != null and _now() < float(main.p73_return_until)




var p212_nocure: = {}

func p212_status_key(code: String) -> String:
	for st in statuses:
		if st is Dictionary and str(st.get("code", "")) == code:
			return "%s@%s" % [code, str(st.get("expiresAt", ""))]
	return code

func p212_pill_refused(d: Dictionary) -> void :
	if str(d.get("key", "")) != "err.potion.nothing_to_cure" or _net == null:
		return
	if not str(_net.request_of(d.get("q"))).begins_with("inv.use"):
		return
	if p212_nocure.size() > 64:
		p212_nocure.clear()
	for st in statuses:
		if st is Dictionary and st.get("code") != null:
			p212_nocure[p212_status_key(str(st.code))] = true







func p352_cycle_weapons(a: Dictionary) -> Dictionary:
	var out: = {}
	var c = null
	var ai = _lo_item_of("attack")
	for n2 in a.buffs:
		if n2.t == "weapon":
			if _w2(n2.id):
				c = n2.id
			continue
		if n2.t == "skill" and P20ZP_CYCLES.has(str(n2.id)):
			out[str(n2.id)] = {"item": c if c != null else ai, "set": "attack" if c == null else "buff", "marker": c != null}
	return out

func p352_swap_for(x: Dictionary, a: Dictionary, w: Dictionary, now: float) -> String:
	var mk: = bool(w.get("marker", false))
	var worn: bool = _weapon_worn(w.item) if mk or not _lo_hooked() else (_lo_worn(str(w.set)) == true)
	if worn:
		return "worn"
	if x.restoreWeaponItemId == null and not _hst(a.attack):
		var cw = equip.get("weapon")
		x.restoreWeaponItemId = x.fightWeaponItemId if x.fightWeaponItemId != null else (str(cw.itemId) if cw is Dictionary else null)
	return _d2(w.item, now, str(w.set), not mk)











const P354_AREA_GUARD_MS: = 8000.0
var p354_area_last: = {}
var p354_area_cast: = {}

func p354_party_rows(d) -> void :
	if not (d is Dictionary) or not (d.get("members") is Array):
		return
	for m in d.members:
		if not (m is Dictionary) or not (m.get("buffs") is Array) or _is_self(m.get("entityId")):
			continue
		var eid: = int(m.get("entityId", 0))
		if eid <= 0:
			continue
		_p20zi_track(eid, _p20p_mbuffs.get(eid, []), m.buffs)
		_p20p_mbuffs[eid] = m.buffs

func p354_buff_ended(d) -> void :
	if not (d is Dictionary) or d.get("id") == null or _is_self(d.get("id")):
		return
	var eid: = int(d.id)
	if not _p20p_mbuffs.has(eid):
		return
	var gid: = str(d.get("groupId", ""))
	_p20p_mbuffs[eid] = (_p20p_mbuffs[eid] as Array).filter( func(b): return not (b is Dictionary and str(b.get("groupId", "")) == gid))

func p354_swap_ok(gid: String) -> bool:
	if _p20v_family(gid).begins_with("cleric_blessa_"):
		return false
	var it = _p31_fit(_p18j_req(gid))
	return it != null and _buf_ready(gid, _wtype(it))

func p354_mine_has(list, fam: String) -> bool:
	if not (list is Array):
		return false
	var me: = int(main.self_id) if main != null else -1
	for b in list:
		if b is Dictionary and _p20v_family(str(b.get("groupId", ""))) == fam:
			if b.get("casterId") == null or int(b.casterId) == me:
				return true
	return false

func p354_area_due(gid: String) -> bool:
	var d: = sk(gid)
	if d.is_empty() or _buf_area(d) <= 0.0 or not bool(cfg.get("buffParty", false)):
		return false
	if not (party is Dictionary) or not (party.get("members") is Array) or (party.members as Array).size() < 2:
		return false
	var now: = _snow()
	if now - float(p354_area_cast.get(gid, -1000000000000.0)) < P354_AREA_GUARD_MS:
		return false
	var fam: = p20zi_family(gid)
	var me: = _self_pos()
	for m in party.members:
		if not (m is Dictionary) or _is_self(m.get("entityId")):
			continue
		var en = _ent(int(m.get("entityId", -1)))
		if en == null or bool(en.dead) or str(en.kind) != "player" or _dist(me, Vector2(en.bx, en.bz)) > _buf_area(d) - 2.0:
			continue
		var has: = false
		for b in _p20p_mbuffs.get(int(en.id) if en.get("id") != null else int(m.entityId), []):
			if b is Dictionary and p20zi_family(str(b.get("groupId", ""))) == fam and ( not _p21e_timed(b) or float(b.expiresAt) - now > 3000.0):
				has = true
		if not has:
			p354_area_last[gid] = now
			print("JOBSRO macro p354 area %s: %s lacks it (%.1f u, rows %s)" % [gid, str(m.get("name", "")), _dist(me, Vector2(en.bx, en.bz)), 
				str((_p20p_mbuffs.get(int(en.id) if en.get("id") != null else int(m.entityId), []) as Array).map( func(b): return str(b.get("groupId", "")) if b is Dictionary else "?"))])
			return true
	return false



const P356_RES_REACH: = 20.0






func p358_is_imbue(gid: String) -> bool:
	return str(sk(gid).get("k", "")) == "imbue"

func p358_order(list: Array) -> Array:
	var a: Array = []
	var b: Array = []
	for it in list:
		if p358_is_imbue(str(it.get("gid", ""))):
			b.append(it)
		else:
			a.append(it)
	return a + b

func p358_imbue_wait(x: Dictionary, gid: String) -> bool:
	if not p358_is_imbue(gid):
		return false
	if x.get("restoreWeaponItemId") != null:
		return true
	if e != null and e.get("swap") != null:
		return true
	var back = x.get("p18jBack")
	return back is Dictionary and str(back.get("weapon", "")) != "" and not _weapon_worn(str(back.weapon))




const P359_TEXT: = "The Resurrection Scroll works only while leveling in the field - not in events or in Job mode."

static func p359_scroll_blocked() -> String:
	var c = load("res://scripts/event_ctf.gd").instance
	if c != null and c.in_event_zone():
		return "event"
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc != null and jc.has_job() and bool(jc.job.get("active", false)):
		return "job"
	var mn = UiRoot.instance.main if UiRoot.instance != null else null
	var z: = str(mn.get("zone_id")) if mn != null and mn.get("zone_id") != null else ""
	for k in ["arena", "colosseum", "ctf", "tower", "sook"]:
		if z.contains(k):
			return "event"
	return ""




var p360_cast_at: = -1000000000000.0









const P361_BACKOFF_MS: = 30000.0
var p361_last_pause: = ""

func p361_pause(why: String) -> void :
	if e == null:
		return
	if not bool(e.get("paused", false)):
		e.paused = true
		_status("paused")
	if why != p361_last_pause:
		p361_last_pause = why
		print("JOBSRO macro p361 paused (%s) - resumes by itself" % why)




const P362_DEAD_WAIT_MS: = 900000.0
var _p23b_resume_from: = 0.0







const P366_RETRY_MS: = 30000.0
var p366_told: = {}

func p366_dropped(item_id) -> bool:
	if e == null or not e.droppedWeapons.has(item_id):
		return false
	if _snow() < float(e.droppedWeapons[item_id]):
		return true
	e.droppedWeapons.erase(item_id)
	e.swapGiveUps.erase(item_id)
	if e.swap != null and str(e.swap.itemId) == str(item_id):
		e.swap = null
	return false



func p366_expire() -> void :
	if e == null:
		return
	var now: = _snow()
	for d in [e.get("dropped"), e.get("droppedWeapons")]:
		if not (d is Dictionary):
			continue
		for k in (d as Dictionary).keys():
			var v = d[k]
			if (v is float or v is int) and now >= float(v):
				d.erase(k)
				if is_same(d, e.get("droppedWeapons")):
					e.swapGiveUps.erase(k)






const P368_LOCK_CAP_MS: = 10000.0

func p368_cast_busy(now: float) -> bool:
	return now < cast_until and cast_until - now < P368_LOCK_CAP_MS

func p368_log(what: String, item_id, slot: int, attempt: int, now: float, took: = -1.0) -> void :
	var st: Array = []
	if now < cast_until:
		st.append("castLock %.0f ms" % (cast_until - now))
	if e != null and bool(e.get("autosArmed", false)):
		st.append("autoArmed")
	if e != null:
		st.append("phase " + str(e.get("phase", "")))
	print("JOBSRO_SWAP %s %s slot %d try %d%s state [%s]" % [what, str(item_id), slot, attempt, (" after %.0f ms" % took) if took >= 0.0 else "", ", ".join(st)])

func p368_refusal(d: Dictionary) -> void :
	if _net == null or not _net.has_method("request_of"):
		return
	var req: = str(_net.request_of(d.get("q")))
	if not req.begins_with("inv.move ") and not req.begins_with("inv.loadout "):
		return
	print("JOBSRO_SWAP refused %s %s %s castLock %.0f ms" % [str(d.get("code", "")), str(d.get("key", "")), req.left(120), maxf(0.0, cast_until - _now())])






func p369_ticked(eid: int, gid: String) -> bool:
	if not bool(cfg.get("buffParty", false)):
		return false
	var cid: = p83_cid_of(eid)
	if cid == "":
		return false
	var lst: Array = p83_member_buffs().get(cid, [])
	if gid in lst:
		return true
	var fam: = p20zi_family(gid)
	for g in lst:
		if fam != "" and p20zi_family(str(g)) == fam:
			return true
	return false






var p370_res_wait: = {}

func p370_res_temporary(d: Dictionary) -> bool:
	var key: = str(d.get("key", ""))
	return key == "err.revive.wait" or (str(d.get("code", "")) == "ERR_BUSY" and not key.begins_with("err.revive.")) or str(d.get("code", "")) == "ERR_COOLDOWN"

func p370_res_hold(tid: int, d: Dictionary, gid: String) -> void :
	var secs: = 3.0
	var pr = d.get("params")
	if pr is Dictionary and pr.get("secs") != null:
		secs = maxf(0.5, float(pr.secs))
	var until: = _now() + secs * 1000.0 + 300.0
	p370_res_wait[tid] = until
	_p20p_res_tries.erase("%s|%d" % [gid, tid])
	print("JOBSRO macro res on %d refused for now (%s) - again in %.1f s" % [tid, str(d.get("key", d.get("code", ""))), secs + 0.3])







const P371_TRIP_MS: = 8000.0

func p371_swap_done() -> void :
	if e == null or e.swap == null:
		return
	var w = equip.get("weapon")
	if w is Dictionary and str(w.itemId) == str(e.swap.itemId):
		p368_log("done", e.swap.itemId, -1, int(e.swap.attempts), _now(), _now() - float(e.swap.sentAt))
		e.swapGiveUps.erase(e.swap.itemId)
		e.swap = null








func p372_back_weapon():
	var back = _lo_item_of("attack")
	if back == null and e != null and e.get("restoreWeaponItemId") != null:
		back = e.restoreWeaponItemId
	if back == null and e != null and e.get("fightWeaponItemId") != null:
		back = e.fightWeaponItemId
	if back == null:
		var w = equip.get("weapon")
		back = str(w.itemId) if w is Dictionary else null
	return back

func p372_strip_drop(gid: String) -> void :
	var kw = sk(gid).get("kw")
	var back = p372_back_weapon()
	if not (kw is Array) or (kw as Array).is_empty() or back == null:
		_drop_skill(gid, "sys.macro.buff_would_strip")
		return
	var need: Array = []
	for w in kw:
		need.append(str(Db.MMI_WEAPON.get(w, w)))
	var bn: = str(_idef(back).get("name", back))
	_drop_skill(gid, "sys.macro.p372_hold", {"weapon": " / ".join(need), "back": bn})






func p373_buff_only() -> bool:
	for x in cfg.get("attack", []):
		if x is Dictionary and (str(x.get("t", "")) == "skill" or str(x.get("t", "")) == "weapon"):
			return false
	var s = _lo_set("attack")
	if s is Dictionary and s.get("weapon") != null:
		return false
	return true






func p375_buff_weapon(it: Dictionary) -> void :
	var bi = _lo_item_of("buff")
	if bi == null or str(bi) == str(it.get("weaponItemId", "")):
		return
	if _cannot(it.gid, it.get("weaponItemId")) and not _cannot(it.gid, bi):
		it["weaponItemId"] = bi
		it["set"] = "buff"





func p376_party_off_hint() -> void :
	if e == null or p366_told.has("p376:off") or p83_member_buffs().is_empty():
		return
	p366_told["p376:off"] = true
	_sys("sys.macro.p376_party_off")

func p376_link_hint(gid: String, eid: int) -> void :
	if e == null or not _p20v_family(gid).begins_with("cleric_blessa_"):
		return
	var key: = "p376:%s|%d" % [gid, eid]
	if p366_told.has(key):
		return
	p366_told[key] = true
	var who: = str(eid)
	if party is Dictionary and party.get("members") is Array:
		for m in party.members:
			if m is Dictionary and int(m.get("entityId", -1)) == eid:
				who = str(m.get("name", who))
	var back = p372_back_weapon()
	var need: Array = []
	for w in sk(gid).get("w", ["eu_staff"]):
		need.append(str(Db.MMI_WEAPON.get(w, w)))
	_sys("sys.macro.p376_link", {"name": skill_name(gid), "member": who, "back": str(_idef(back).get("name", back)) if back != null else "your weapon", 
		"weapon": " / ".join(need)})






var p377_offer_until: = {}









func p381_member_ent(m: Dictionary):
	var en = _ent(int(m.get("entityId", -1)))
	var nm: = str(m.get("name", ""))
	if en != null and str(en.get("kind")) == "player" and (nm == "" or str(en.get("ename")) == nm):
		return en
	if nm == "" or main == null:
		return en
	for id in main.ents:
		var o = main.ents[id]
		if o != null and is_instance_valid(o) and str(o.get("kind")) == "player" and str(o.get("ename")) == nm and int(id) != int(main.self_id):
			if en == null or not p381_told.has(nm):
				p381_told[nm] = true
				print("JOBSRO macro p381 %s: party row id %s not in view - his body is %d" % [nm, str(m.get("entityId")), int(id)])
			return o
	return en
var p381_told: = {}





func p382_prune_stale_members() -> int:
	if not (party is Dictionary) or not (party.get("members") is Array) or (party.members as Array).size() < 2:
		return 0
	var ids: = {}
	for m in party.members:
		if m is Dictionary:
			ids[id_str(m.get("charId"))] = true
	var rules: = _buf_rules_mut()
	var n: = 0
	for i in range(rules.size() - 1, -1, -1):
		var r = rules[i]
		if r is Dictionary and str(r.get("t", "")) == "member" and not ids.has(id_str(r.get("id"))):
			rules.remove_at(i)
			n += 1
	if n > 0:
		print("JOBSRO macro p382: %d Party Buff tick(s) of players no longer in the party removed" % n)
		lo_save()
	return n






const P383_KEYS: = ["err.skill.stronger_active", "err.skill.overlap_active"]
var p383_hold: = {}
var p383_last: = {}

func p383_refusal(d: Dictionary) -> void :
	if not (str(d.get("key", "")) in P383_KEYS):
		return
	var gid: = _p18h_cast_gid(d)
	if gid == "" and not p383_last.is_empty() and _now() - float(p383_last.at) < 3000.0:
		gid = str(p383_last.gid)
	if gid == "":
		return
	var until: = _now() + 60000.0
	var fam: = p20zi_family(gid)
	var sn: = _snow()
	for b in buffs:
		if b is Dictionary and str(b.get("groupId", "")) != gid and _p21e_timed(b) and float(b.get("expiresAt", 0)) > sn:
			var bf: = str(b.family) if b.get("family") != null else p20zi_family(str(b.get("groupId", "")))
			if bf == fam:
				until = _now() + (float(b.expiresAt) - sn) + 500.0
	p383_hold[gid] = until
	print("JOBSRO macro p383 %s: %s - held %.0f s" % [gid, str(d.get("key")), (until - _now()) / 1000.0])





const P385_REACH: = 50.0

func p385_walk(eid: int, now: float) -> bool:
	var en = _ent(eid)
	if en == null:
		return false
	var me: = _self_pos()
	var to: = Vector2(en.bx, en.bz)
	if _dist(me, to) <= p387_reach(eid):
		return p387_settling()
	_move(to + (me - to).normalized() * (p387_reach(eid) * 0.6), now)
	var who: = str(eid)
	if party is Dictionary and party.get("members") is Array:
		for m in party.members:
			if m is Dictionary and int(m.get("entityId", -1)) == eid:
				who = str(m.get("name", who))
	_status("moving", who)
	return true




func p386_reach() -> float:
	var r: = float(cfg.get("radiusU", 30))
	if bool(cfg.get("noLimit", false)):
		r = 150.0
	return clampf(r, 10.0, 150.0)






const P387_REACH: = 18.0
const P387_CLOSE: = 6.0
const P387_PAUSE_MS: = 3000.0
var p387_close: = {}
var p387_fails: = {}

func p387_reach(eid: int) -> float:
	return P387_CLOSE if float(p387_close.get(eid, 0.0)) > _now() else P387_REACH

func p387_settling() -> bool:
	if main == null or not bool(main.get("self_moving")) or e == null:
		return false
	return _now() - float(e.get("lastMoveIssue", 0.0)) < 2000.0

func p387_range_refused(tid: int, gid: String, kind: String) -> void :
	var now: = _now()
	if float(p387_close.get(tid, 0.0)) <= now:
		p387_close[tid] = now + 15000.0
		p387_fails[tid] = 0
		if kind == "res":
			_p20p_res_tries.erase("%s|%d" % [gid, tid])
			p377_offer_until.erase(tid)
		else:
			_p20p_pbuff_tries.erase("%s|%d" % [gid, tid])
		print("JOBSRO macro p387 %s on %d out of range - one step in" % [gid, tid])
		return
	var nf: = int(p387_fails.get(tid, 0))
	p387_fails[tid] = nf + 1
	var pause: = minf(P387_PAUSE_MS * pow(2.0, float(nf)), 60000.0)
	if kind == "res":
		p370_res_wait[tid] = now + pause
		p377_offer_until.erase(tid)
	else:
		_p20p_pbuff_block["%s|%d" % [gid, tid]] = now + pause
	print("JOBSRO macro p387 %s on %d still out of range - pause %.0f s" % [gid, tid, pause / 1000.0])


func _toast_p413() -> void :
	var ur = UiRoot.instance
	if ur != null:
		ur.toast("The macro is not allowed in this event.", 3.0)





const P_DOWN_GROUPS: = ["warrior_duala_cross_a"]
static func p_is_down_attack(gid: String) -> bool:
	var g: = gid
	var i: = g.rfind("_")
	if i > 0 and g.substr(i + 1).is_valid_int():
		g = g.substr(0, i)
	return g.begins_with("sword_downattack_") or g in P_DOWN_GROUPS

func p_target_down() -> bool:
	if e == null or e.get("targetId") == null:
		return false
	var n = _ent(int(e.targetId))
	if n == null or bool(n.get("dead")):
		return false
	var a = n.get("anim")
	return a != null and bool(a.get("down"))


static var P_RX_FAM: RegEx = null






var p_party_seen: = false
var p_party_solo_at: = 0.0

func p_party_solo_check() -> void :
	if p_party_seen:
		return
	if p_party_solo_at <= 0.0:
		p_party_solo_at = _now()
	elif _now() - p_party_solo_at > 60000.0:
		p_party_seen = true
		p_party_prune()

func p_party_prune() -> int:
	if not p_party_seen or not (lo_cfg is Dictionary):
		return 0
	var ids: = {}
	if party is Dictionary and party.get("members") is Array:
		for m in party.members:
			if m is Dictionary:
				ids[id_str(m.get("charId"))] = true
	var rules: = _buf_rules_mut()
	var n: = 0
	for i in range(rules.size() - 1, -1, -1):
		var r = rules[i]
		if r is Dictionary and str(r.get("t", "")) == "member" and not ids.has(id_str(r.get("id"))):
			rules.remove_at(i)
			n += 1
	if n > 0:
		print("JOBSRO macro party prune: %d Party Buff tick(s) of players no longer in my party removed" % n)
		lo_save()
	return n






const PWB_LINKS: = ["warrior_guarda_divide_", "warrior_guarda_physical_", "warrior_guarda_magic_a", "warrior_guarda_aggro_"]
const PWB_SCREENS: = ["warrior_guarda_intercept_", "warrior_guarda_magic_block", "warrior_guarda_all_block"]

static func pwb_link(gid: String) -> bool:
	for p in PWB_LINKS:
		if gid.begins_with(p):
			return true
	return false

static func pwb_screen(gid: String) -> bool:
	for p in PWB_SCREENS:
		if gid.begins_with(p):
			return true
	return false










const PCH_HP: = 80.0

static func pch_instant(d: Dictionary) -> bool:
	if d.is_empty() or str(d.get("k", "")) != "heal" or d.has("dis"):
		return false
	var h = d.get("heal")
	if not (h is Dictionary) or int(h.get("ot", 0)) == 1:
		return false
	if float(h.get("hf", 0)) <= 0.0 and float(h.get("hp", 0)) <= 0.0:
		return false
	return str(d.get("t", "")) == "self" or int(d.get("tfs", -1)) == 1

func pch_needed(gid: String) -> bool:
	if main == null:
		return false
	var area: = _buf_area(sk(gid))
	for m in _buf_members():
		if bool(m.dead) or bool(m.linkdead) or not bool(m.inView):
			continue
		if not bool(m.isSelf) and (area <= 0.0 or float(m.dist) > area - 1.0):
			continue
		if float(m.hpPct) <= PCH_HP:
			return true
	return false










const PAR_WINDOW_S: = 900.0
const PAR_BEAT_MS: = 20000.0
const PAR_DELAY_S: = 4.0
var par_beat_at: = -1000000000000.0
var par_until: = 0.0
var par_from: = 0.0
var par_net_hooked: = false

static func par_path(cid) -> String:
	return "user://macro_relog_%s.json" % str(cid)

func p_relog_beat(force: = false) -> void :
	if char_id == null:
		return
	par_hook()
	var now: = float(Time.get_ticks_msec())
	if not force and now - par_beat_at < PAR_BEAT_MS:
		return
	par_beat_at = now
	var f: = FileAccess.open(par_path(char_id), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"char": str(char_id), "at": Time.get_unix_time_from_system()}))

func p_relog_clear() -> void :
	par_until = 0.0
	if char_id != null and FileAccess.file_exists(par_path(char_id)):
		DirAccess.remove_absolute(par_path(char_id))

func par_hook() -> void :
	if par_net_hooked or _net == null or not _net.has_signal("closed"):
		return
	par_net_hooked = true
	_net.closed.connect( func(code: int, reason: String):
		if (_net.has_meta("mm_logged_out") and bool(_net.get_meta("mm_logged_out"))) or (code == 1000 and reason == "logout"):
			p_relog_clear())

func p_relog_frame(t: String, d) -> void :
	match t:
		"kick":
			var why: = str(d.get("reason", "")) if d is Dictionary else ""
			if not (why in ["shutdown", "restart"]):
				p_relog_clear()
		"world.ready", "world.activate":
			if not running and is_inside_tree():
				get_tree().create_timer(PAR_DELAY_S).timeout.connect(p_relog_try)

func p_relog_try() -> void :
	if running or e != null or char_id == null or not FileAccess.file_exists(par_path(char_id)):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(par_path(char_id)))
	var ok: bool = j is Dictionary and str(j.get("char", "")) == str(char_id)\
	and Time.get_unix_time_from_system() - float(j.get("at", 0)) <= PAR_WINDOW_S
	if not ok:
		p_relog_clear()
		return
	if not bool(cfg.get("autoRelog", false)):
		return
	par_from = _now()
	par_until = _now() + 15000.0
	p_relog_step()

func p_relog_step() -> void :
	if running or e != null or par_until <= 0.0:
		return
	if _gameplay_ready() and not _self_dead():
		print("JOBSRO macro par: started again after the relog (char %s)" % str(char_id))
		start()
		if e != null:
			_sys("Macro: started again after the relog.")
		par_until = 0.0
		return
	if _in_world() and _self_dead():
		par_until = maxf(par_until, _now() + 1000.0)
	if _now() < par_until and _now() - par_from < P362_DEAD_WAIT_MS and is_inside_tree():
		get_tree().create_timer(0.5).timeout.connect(p_relog_step)





const P_TRANS_KIT: = "cos_hp_potion_02"
func p_trans_kit(ph: Dictionary) -> void :
	var tc = load("res://scripts/trade/trade_client.gd").instance
	if tc == null or not tc.has_method("has_transport") or not tc.has_transport():
		return
	if p_cure_on():
		p_trans_cure(tc)
	var tp: Dictionary = tc.cargo.get("transport", {})
	var cur: = float(tp.get("hp", -1))
	var mx: = float(tp.get("maxHp", 0))
	if mx <= 0.0 or cur < 0.0 or cur / mx * 100.0 >= float(ph.thresholdPct):
		return
	var i: = -1
	for kit in P_TRANS_KITS:
		i = _bag_index(kit)
		if i >= 0:
			break
	if i < 0:
		i = _bag_index(ph.itemDefId)
	var IC = load("res://scripts/ui/item_cd.gd")
	if IC.left("trade_kit") > 0.0:
		return
	if i >= 0 and _use_pet_item(i, "mount"):
		IC.set_server("trade_kit", _snow() + 1100.0, 1100.0)

var _p_ride_line_said: = false
func p_mounted_line() -> void :
	if _p_ride_line_said:
		return
	_p_ride_line_said = true
	var tc = load("res://scripts/trade/trade_client.gd").instance
	if tc != null and tc.has_method("mounted") and tc.mounted():
		_sys_text("Riding the transport: attack and buffs wait, auto potion keeps working.")
	else:
		_sys("sys.macro.mounted")

func p_ride_line_reset() -> void :
	if self_mount == null:
		_p_ride_line_said = false
const P_TRANS_KITS: = ["cos_hp_potion_03", "cos_hp_potion_02", "cos_hp_potion_01"]




const P_CURES: = ["cos_cure_all_02", "cos_cure_all_01"]
var _p_cure_at: = -1000000000000.0

func p_trans_cure(tc) -> void :
	if not ("p_tstat" in tc) or (tc.p_tstat as Array).is_empty():
		return
	if _snow() - _p_cure_at < 700.0:
		return
	for c in P_CURES:
		var i: = _bag_index(c)
		if i >= 0:
			_send("inv.use", {"bagSlot": i, "petTarget": "mount"})
			_p_cure_at = _snow()
			return

func p_cure_on() -> bool:
	return bool((ap.get("petCure", {"enabled": true}) as Dictionary).get("enabled", true))


func p_cure_item() -> String:
	for c in P_CURES:
		if _bag_index(c) >= 0:
			return c
	return P_CURES[0]






const P_ARENA_MACRO_TEXT: = "Macro is disabled in the arena."
var _p_arena_note_at: = -1000000000000.0

func p_arena_no_macro() -> bool:
	return bool(load("res://scripts/events/arena_bases.gd").no_macro)

func p_arena_note() -> void :
	var now: = _now()
	if now - _p_arena_note_at < 1500.0:
		return
	_p_arena_note_at = now
	var ur = UiRoot.instance
	if ur != null and ur.has_method("toast"):
		ur.toast(P_ARENA_MACRO_TEXT, 3.0)





var p_pet_last_slot: = -1
var p_pet_last_item: = ""

func p_pet_note(d) -> void :
	if not (d is Dictionary) or not bool(d.get("active", false)) or d.get("bagSlot") == null:
		return
	var i: = int(d.bagSlot)
	if i >= 0 and i < bag.size() and bag[i] is Dictionary and bag[i].get("itemId") != null:
		p_pet_last_slot = i
		p_pet_last_item = str(bag[i].itemId)

func p_pet_scroll_slot() -> int:
	if p_pet_last_item != "":
		var i: = p_pet_last_slot
		if i >= 0 and i < bag.size() and bag[i] is Dictionary and str(bag[i].get("itemId", "")) == p_pet_last_item:
			return i
		for j in bag.size():
			if bag[j] is Dictionary and str(bag[j].get("itemId", "")) == p_pet_last_item:
				return j
	return p24y_bag_of("petScroll")
