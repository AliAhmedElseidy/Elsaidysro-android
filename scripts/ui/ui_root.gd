class_name UiRoot
extends CanvasLayer





const TopHudScript: = preload("res://scripts/ui/top_hud.gd")
const MainMenuScript: = preload("res://scripts/ui/main_menu.gd")
const InventoryScript: = preload("res://scripts/ui/inventory_window.gd")
const MacroScript: = preload("res://scripts/macro.gd")
const BerserkScript: = preload("res://scripts/berserk.gd")
const PremiumChip: = preload("res://scripts/ui/premium_chip.gd")
const ConnOverlay: = preload("res://scripts/ui/conn_overlay.gd")

var main: Node
static var instance: UiRoot = null




var _owned: = {}
var top: UiTopHud
var menu: UiMainMenu
var minimap: Control = null
var inventory: Control = null
var macro: Node = null
var devil: Node = null
var berserk: Node = null
var premium_chip: Control = null
var conn: Control = null
var _hud_vis_saved: = {}
var _hotbar_save_at: = 0.0
var _toast: = ""
var _toast_until: = 0.0
var _toast_lbl: Label

var spawn: = {}
var self_buffs: Array = []
var hwan: = {"count": 0, "max": 5, "on": false}
var party_id: = ""
var party_members: Array = []
var _skill_icons: = {}
var _skillg: = {}
var _rewards: = {}
var _next_ui: = 0.0
var _next_chan: = 0.0
var _chan_busy: = false
var _minimap_feed: = 0.0
static var PORTRAITS: = {}

func _ready() -> void :
	var p_t: = Time.get_ticks_msec()
	instance = self
	layer = 5
	if OS.get_name() == "Windows":
		DisplayServer.window_set_title("JOB SRO")
	top = TopHudScript.new()
	top.visible = false
	p212_short_bar_apply.call_deferred()
	add_child(top)
	if ClassDB.class_exists("UiMinimap") or ResourceLoader.exists("res://scripts/ui/minimap.gd"):
		var ms = load("res://scripts/ui/minimap.gd")
		if ms:
			minimap = ms.new()
			top.add_child(minimap)
			if minimap.has_signal("quick_pressed"):
				minimap.quick_pressed.connect(_on_quick)
			if minimap.has_signal("world_map_pressed"):
				minimap.world_map_pressed.connect( func(): open_window("world_map"))
	p106_setup.call_deferred()
	menu = MainMenuScript.new()
	add_child(menu)
	inventory = InventoryScript.new()
	inventory.main = main
	print("JOBSRO BOOTSTEP ui: top / minimap / menu %d ms" % (Time.get_ticks_msec() - p_t))
	p_t = Time.get_ticks_msec()
	add_child(inventory)
	print("JOBSRO BOOTSTEP ui: inventory %d ms" % (Time.get_ticks_msec() - p_t))
	p_t = Time.get_ticks_msec()
	inventory.closed.connect(_on_window_closed)
	inventory.hotbar_drop.connect(_on_hotbar_drop)
	macro = MacroScript.new()
	macro.main = main
	add_child(macro)
	macro.changed.connect(_on_macro_changed)
	var am = load("res://scripts/ammo.gd").new()
	am.root = self
	add_child(am)

	berserk = BerserkScript.new()
	berserk.main = main
	add_child(berserk)
	devil = load("res://scripts/devil.gd").new()
	devil.main = main
	add_child(devil)
	var ev = load("res://scripts/event_ctf.gd").new()
	ev.root = self
	ev.main = main
	add_child(ev)
	var p413_su = load("res://scripts/events/solo_unique.gd").new()
	p413_su.root = self
	p413_su.main = main
	add_child(p413_su)
	var gboss = load("res://scripts/events/guild_boss.gd").new()
	gboss.root = self
	gboss.main = main
	add_child(gboss)
	move_child(gboss, 1)
	var gsurv = load("res://scripts/events/guild_survival.gd").new()
	gsurv.root = self
	gsurv.main = main
	add_child(gsurv)
	move_child(gsurv, 1)
	var styria = load("res://scripts/events/styria_clash.gd").new()
	styria.root = self
	styria.main = main
	add_child(styria)
	move_child(styria, 1)
	premium_chip = PremiumChip.new()
	top.add_child(premium_chip)
	premium_chip.pressed.connect( func(): _open("item_mall"))
	var conn_layer: = CanvasLayer.new()
	conn_layer.layer = 70
	add_child(conn_layer)
	conn = ConnOverlay.new()
	conn.root = self
	conn_layer.add_child(conn)
	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_color_override("font_color", UiTheme.TEXT)
	_toast_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast_lbl.add_theme_constant_override("outline_size", 6)
	_toast_lbl.add_theme_font_override("font", UiTheme.font(700))
	_toast_lbl.visible = false
	add_child(_toast_lbl)
	top.menu_pressed.connect( func():
		move_child(menu, -1)
		menu.open())
	top.p55_button.connect( func(id: String): _open(id))

	( func():
		if main and main.get("hud") and main.hud.has_signal("chat_pressed") and not Net.bridge_mode:
			main.hud.chat_pressed.connect( func(): _open("chat"))).call_deferred()


	top.char_pressed.connect( func():
		if main != null and main.has_method("select_self"):
			main.select_self())
	top.channel_pick.connect(_p22g_channel_pick)
	top.target_action.connect(_on_target_action)
	menu.item_pressed.connect(_on_menu_item)
	Net.frame.connect(_on_frame)
	_skillg = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_groups.json"))
	_rewards = JSON.parse_string(FileAccess.get_file_as_string("res://data/monster_rewards.json"))
	if PORTRAITS.is_empty():
		PORTRAITS = JSON.parse_string(FileAccess.get_file_as_string("res://data/portraits.json"))
	get_viewport().size_changed.connect(_relayout)
	_relayout()

	print("JOBSRO BOOTSTEP ui: macro / hud parts / events / toasts %d ms" % (Time.get_ticks_msec() - p_t))



	p_pre_q = PRECREATE.duplicate()
	p_precreate_next.call_deferred()

func _exit_tree() -> void :
	if instance == self:
		instance = null









const WINDOWS: = {
	"characteristic": "res://scripts/ui/char_window_orig.gd", 
	"mastery": "res://scripts/ui/skills_window.gd", 
	"weapon_pick": "res://scripts/ui/weapon_pick.gd", 
	"settings": "res://scripts/ui/settings_window.gd", 
	"chat": "res://scripts/ui/chat_window.gd", 
	"macro": "res://scripts/ui/macro_orig.gd", 
	"macro_main": "res://scripts/ui/macro_main.gd", 
	"quests": "res://scripts/ui/quests_window.gd", 
	"party": "res://scripts/ui/party_window.gd", 
	"party_match": "res://scripts/ui/party_match_window.gd", 
	"guild": "res://scripts/ui/guild_window.gd", 
	"whispers": "res://scripts/ui/whispers_window.gd", 
	"actions": "res://scripts/ui/actions_window.gd", 
	"item_mall": "res://scripts/ui/mall_window.gd", 
	"auctions": "res://scripts/ui/market_window.gd", 
	"ranking": "res://scripts/ui/rankings_window.gd", 
	"changelog": "res://scripts/ui/changelog_window.gd", 

	"log_out": "res://scripts/ui/logout_window.gd", 
	"sleep_mode": "res://scripts/ui/sleep_window.gd", 
	"job": "res://scripts/ui/job_window.gd", 
	"caravan": "res://scripts/ui/caravan_window.gd", 
	"alchemy": "res://scripts/ui/alchemy_window.gd", 
	"world_map": "res://scripts/ui/world_map.gd", 
	"teleport_pick": "res://scripts/ui/teleport_pick.gd", 
	"chest": "res://scripts/ui/chest_window.gd", 
	"secret_code": "res://scripts/ui/secret_code_dialog.gd", 
	"silk_confirm": "res://scripts/ui/silk_confirm.gd", 
	"gold_confirm": "res://scripts/ui/gold_confirm.gd", 
	"mastery_confirm": "res://scripts/ui/mastery_confirm.gd", 
	"devil_awaken": "res://scripts/ui/devil_awaken_confirm.gd", 
	"buff_cancel": "res://scripts/ui/buff_cancel.gd", 
	"return_confirm": "res://scripts/ui/return_confirm.gd", 
	"solo_room_pick": "res://scripts/ui/solo_room_pick.gd", 
	"solo_result": "res://scripts/ui/solo_result.gd", 
	"arena": "res://scripts/ui/arena_window.gd", 
	"arena_result": "res://scripts/ui/arena_result.gd", 
	"social": "res://scripts/ui/social_window.gd", 
	"shop": "res://scripts/ui/shop_window.gd", 
	"storage": "res://scripts/ui/storage_window.gd", 
	"trade": "res://scripts/ui/trade_window.gd", 
	"pet": "res://scripts/ui/pet_window.gd", 
	"stall": "res://scripts/ui/stall_window.gd", 
	"event": "res://scripts/ui/event_window.gd", 
	"pvp": "res://scripts/ui/pvp_window.gd", 
	"bug_report": "res://scripts/ui/bug_report_window.gd", 
	"avatar_bless": "res://scripts/ui/avatar_bless_window.gd", 
	"npc_dialog": "res://scripts/ui/npc_dialog_window.gd", 
	"trade_cart": "res://scripts/ui/trade_cart_window.gd", 
	"trade_deal": "res://scripts/ui/trade_deal_window.gd", 
	"trade_shop": "res://scripts/ui/trade_shop_window.gd", 
}
const PRECREATE: = ["characteristic", "chat", "mastery", "quests", "party", "changelog", "guild", "trade", "pet", "teleport_pick", "stall", "arena"]
var windows: = {}
var _win_hud_saved: = {}

func win(id: String) -> Control:
	if windows.has(id):
		return windows[id]
	var path: String = WINDOWS.get(id, "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	var sc = load(path)
	if sc == null:
		return null
	var w: Control = sc.new()
	w.set("root", self)
	add_child(w)
	if w.has_signal("closed"):
		w.closed.connect( func(): _on_registry_closed(id))
	windows[id] = w
	return w





const STALL_BLOCKED: = ["inventory", "alchemy", "macro", "item_mall", "auctions", "teleport_pick", "shop", "storage", 
	"trade", "pet"]
var _stall_toast_ms: = 0



func on_link_lost() -> void :
	var sw = windows.get("stall")
	if sw != null:
		sw.own = null
		sw.view = null
		sw.boards.clear()
		if sw.visible and sw.has_method("_finish_close"):
			sw._finish_close()
	for id in ["trade", "event"]:
		var w = windows.get(id)
		if w != null and w.visible and w.has_method("close"):
			w.close()
	print("JOBSRO link lost: stall / trade / event windows reset")

func stall_frozen() -> bool:
	var sw = windows.get("stall")
	return sw != null and sw.get("own") is Dictionary

func stall_block() -> bool:
	if not stall_frozen():
		return false
	var t: = Time.get_ticks_msec()

	if t - _stall_toast_ms > 1500:
		_stall_toast_ms = t
		var sw = windows.get("stall")
		print("JOBSRO stall_block (own mode %s)" % str((sw.own as Dictionary).get("mode", "?")) if sw != null and sw.own is Dictionary else "-")
		toast("Close your stall first")
	return true

func open_window(id: String, arg = null) -> bool:
	if id in STALL_BLOCKED and stall_block():
		return false
	var p20zf_b = get_node_or_null("/root/Bench")
	if p20zf_b != null and p20zf_b.has_method("p20zf_crumb"):
		p20zf_b.p20zf_crumb("win " + id)
	var w: = win(id)
	if w == null:
		return false
	if w.visible:
		_p18z_apply()
		return true
	menu.close()
	var p282_free: bool = id in P282_FREE
	for other in windows:
		if other != id and windows[other].visible and windows[other].has_method("close") and not (p282_free and other in P282_FREE):
			windows[other].close()
	if inventory != null and inventory.visible and id != "world_map" and not p282_free:
		inventory.close()
	w.open(arg)
	if id in P282_FREE:
		p282_raise(w)
	_p18z_apply()
	if SroAudio.instance != null:
		SroAudio.instance.ui_open()
	return true

func _on_registry_closed(_id: String) -> void :
	if SroAudio.instance != null:
		SroAudio.instance.ui_close()
	_win_hud_saved = {}
	_p18z_apply()

func window_open() -> bool:
	if menu.visible or (inventory != null and inventory.visible):
		return true
	for id in windows:
		if windows[id].visible:
			return true
	return false


func captures(pos: Vector2) -> bool:
	if conn != null and conn.visible:
		return true
	if premium_chip != null and premium_chip.is_visible_in_tree() and premium_chip.covers(pos):
		return true
	if menu.visible:
		return true
	if p60_mini != null and is_instance_valid(p60_mini) and p60_mini.visible and p60_mini.covers(pos):
		return true
	for id in windows:
		var w: Control = windows[id]
		if w.visible and w.has_method("covers") and w.covers(pos):
			return true
	for id in windows:
		var ow = windows[id]
		if ow.has_method("overlay_covers") and ow.overlay_covers(pos):
			return true
	if inventory != null and inventory.visible:
		if inventory.detail != null and inventory.detail.visible and inventory.detail._has_point(pos):
			return true
		if inventory.panel != null and inventory.panel.get_global_rect().has_point(pos):
			return true
	if top.visible and top._has_point(pos):
		return true
	if minimap != null and minimap.visible and top.visible and minimap.get_global_rect().has_point(pos):
		return true
	if p_trade_hud != null and p_trade_hud._has_point(pos):
		return true
	if load("res://scripts/events/guild_boss.gd").covers_at(pos):
		return true
	if load("res://scripts/events/guild_survival.gd").covers_at(pos):
		return true
	return false

func owns(idx: int) -> bool:
	return _owned.has(idx)

func _input(ev: InputEvent) -> void :
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if captures(ev.position):
				_owned[ev.index] = true
				p282_raise_at(ev.position)
			else:
				_owned.erase(ev.index)
		elif _owned.has(ev.index):
			( func(): _owned.erase(ev.index)).call_deferred()

func _relayout() -> void :
	top.relayout()
	var k: = top.k
	_place_premium()
	if minimap:
		minimap.set("k", k)
		var r: = top.minimap_rect()
		minimap.position = r.position
		minimap.size = r.size
		minimap.queue_redraw()
	_toast_lbl.add_theme_font_size_override("font_size", int(11.0 * k))

func set_visible_in_world(v: bool) -> void :
	top.visible = v
	if not v:
		menu.close()
		inventory.close()
		for id in windows:
			if windows[id].visible and windows[id].has_method("close"):
				windows[id].close()
		_p18z_apply()

func toast(msg: String, secs: = 2.2) -> void :
	if msg == _toast and _toast_lbl.visible and Time.get_ticks_msec() - p214_toast_at < 1500.0:
		return
	var p214_ev = load("res://scripts/event_ctf.gd").instance
	if p214_ev != null and p214_ev.get("hud") != null and is_instance_valid(p214_ev.hud) and p214_ev.hud.has_method("p214_recent"):
		if p214_ev.hud.p214_recent(msg):
			return
	p214_toast_at = Time.get_ticks_msec()
	_toast = msg
	_toast_until = Time.get_ticks_msec() + secs * 1000.0
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	move_child(_toast_lbl, -1)
	var vs: = get_viewport().get_visible_rect().size
	_toast_lbl.size = Vector2(vs.x, 30.0 * top.k)
	_toast_lbl.position = Vector2(0, vs.y * 0.3)
	p_toast_y()


func _on_frame(t: String, d) -> void :
	if t == "zone.init" and not p_pre_q.is_empty():
		p_precreate_all()
	if not (d is Dictionary):
		return
	if t == "alchemy.rates" and d is Dictionary:
		load("res://scripts/ui/alchemy_window.gd").p181_rates = d.duplicate(true)
		load("res://scripts/ui/alchemy_rules.gd").psl_take(d)
	if t == "return.confirm":
		open_window("return_confirm", d)
		return
	if t == "return.begin" or t == "zone.init":
		var rcw = windows.get("return_confirm")
		if rcw != null and is_instance_valid(rcw) and rcw.visible and rcw.has_method("close"):
			rcw.close()
	if t == "ui.close":
		p175_ui_close(d)
	if t == "unique.damage":
		_p21e_damage(d)
	if t == "unique.status" or t == "zone.init":
		load("res://scripts/ui/unique_marks.gd").take(t, d)
	if t == "statuses.update" and d.get("id") != null:
		p23j_st[int(d.id)] = d.get("statuses") if d.get("statuses") is Array else []
	p288_frame(t, d)
	if t == "teleport.points" or t.begins_with("autowalk."):
		load("res://scripts/ui/autowalk.gd").on_frame(t, d, self)
	if t == "zone.init":
		p23j_st.clear()
		p68_dot.clear()
	if t == "combat.event" and str(d.get("kind", "")) == "dot":
		p68_dot_tick(d)
	if (t == "inv.update" or t == "appearance.update") and p78_sync_allowed():
		call_deferred("_p23a_sync_page")
	for id in windows:
		if windows[id].has_method("on_frame"):
			windows[id].on_frame(t, d)
	if berserk != null:
		berserk.on_frame(t, d)
	if devil != null:
		devil.on_frame(t, d)
	if premium_chip != null:
		premium_chip.on_frame(t, d)
	if t == "premium.update" and d is Dictionary:
		prem_raw = {}
		for kk in PREM_FIELDS:
			if d.get(kk) != null:
				prem_raw[kk] = d[kk]
	elif t == "entity.premium" and d is Dictionary:
		if d.get("tier") != null and str(d.tier) != "":
			ent_premium[int(d.get("id", -1))] = str(d.tier)
		else:
			ent_premium.erase(int(d.get("id", -1)))
	match t:
		"zone.init":
			spawn.clear()
			ent_premium.clear()
			if d.get("self") is Dictionary:
				prem_raw = {}
				for kk in PREM_FIELDS:
					if d.self.get(kk) != null:
						prem_raw[kk] = d.self[kk]
			for e in d.get("entities", []):
				if e is Dictionary:
					_cache(e)
			SkillFx.p20y_clear()
			_p20za_links.clear()
			var s = d.get("self")


			self_buffs = s.buffs if s is Dictionary and s.get("buffs") is Array else []
			p310_raw.clear()
			if s is Dictionary:
				var c = s.get("remainHwanCount", s.get("hwanCount", s.get("count")))
				if c != null:
					hwan.count = int(c)
				if s.get("zoneId") != null and minimap and minimap.has_method("set_zone"):
					minimap.set_zone(str(s.zoneId))
			if d.get("zoneId") != null and minimap and minimap.has_method("set_zone"):
				minimap.set_zone(str(d.zoneId))
			_load_quick(d.get("self"))
			_load_wset(d.get("self"))
			for p403_e in (d.get("entities") if d.get("entities") is Array else []):
				if p403_e is Dictionary and p403_e.get("buffs") is Array and p403_e.get("id") != null:
					p310_raw[int(p403_e.id)] = p403_e.buffs
		"state.delta":
			for e in d.get("add", []):
				if e is Dictionary:
					_cache(e)
					if e.get("buffs") is Array and e.get("id") != null:
						p310_raw[int(e.id)] = e.buffs
			for id in d.get("rem", []):
				spawn.erase(int(id))
		"buffs.update":
			if d.get("buffs") is Array:
				p310_raw[int(d.get("id", -1))] = d.buffs
			if main and int(d.get("id", -1)) == main.self_id and d.get("buffs") is Array:
				self_buffs = d.buffs
			if main != null:
				SkillFx.p20y_buffs(main, d.get("buffs"))
		"inv.update":
			_p20v_weapon_switch(d)
		"skill.fire":
			_p20za_on_fire(d)
		"hwan.update":
			for kk in ["count", "max", "on"]:
				if d.has(kk):
					hwan[kk] = d[kk]
		"progress.update", "stats.update":
			pass

func _cache(e: Dictionary) -> void :
	if e.get("premiumTier") != null and str(e.premiumTier) != "":
		ent_premium[int(e.get("id", -1))] = str(e.premiumTier)
	spawn[int(e.get("id", -1))] = {"level": e.get("level"), "rarity": str(e.get("rarity", "")) if e.get("rarity") != null else "", 
		"name": str(e.get("name", "")), "kind": str(e.get("kind", "")), "stall": e.get("stall") != null, 
		"party": bool(e.get("party", false)), "mobType": int(e.get("mobType", 0)) if e.get("mobType") != null else 0}


func _process(_dt: float) -> void :
	var _t0: = Time.get_ticks_usec()
	_process_real(_dt)
	Bench.padd("ui_root", Time.get_ticks_usec() - _t0)

func _process_real(_dt: float) -> void :
	_p18z_watch()
	var now: = Time.get_ticks_msec()
	if _toast_lbl.visible and now > _toast_until:
		_toast_lbl.visible = false
	if _toast_lbl.visible:
		p_toast_y()
	if main == null or not main.online or main.self_ent == null or main._loading:
		if top.visible:
			top.visible = false
		if inventory.visible and not p281_test:
			inventory.close()
		return
	if _hotbar_save_at > 0.0 and now >= _hotbar_save_at:
		_hotbar_save_at = 0.0
		_hotbar_save()
	if not top.visible and not p85_hide_top:
		top.visible = true
		_relayout()
	if now >= _next_ui:
		_next_ui = now + 100.0
		_feed_top()


	var p21e_open: bool = top != null and bool(top.get("_chan_open"))
	if (p21e_open and not _p21e_chan_was_open) or (now >= _next_chan and (p21e_open or not _p21e_chan_once)):
		_next_chan = now + 5000.0
		_p21e_chan_once = true
		_fetch_channels()
	_p21e_chan_was_open = p21e_open
	if minimap and now >= _minimap_feed:
		_minimap_feed = now + 200.0
		_feed_minimap()

func _has_stall_board(id: int) -> bool:
	var sw = windows.get("stall")
	return sw != null and sw.has_method("has_board") and sw.has_board(id)

func _feed_top() -> void :
	var t: = top
	var ch: = false
	var h: Control = main.hud
	var nm: = str(h.cname)
	var lv: = int(h.level)
	if t.cname != nm or t.level != lv:
		t.cname = nm;t.level = lv;ch = true
	if t.hp != main.hp or t.max_hp != main.max_hp or t.mp != main.mp or t.max_mp != main.max_mp:
		t.hp = main.hp;t.max_hp = main.max_hp;t.mp = main.mp;t.max_mp = main.max_mp;ch = true
	if berserk != null:
		hwan = {"count": int(berserk.count), "max": int(berserk.max_n), "on": bool(berserk.on)}
	var hw: = p28_hwan_lit()
	if t.hwan != hw:
		t.hwan = hw;ch = true
	if main.self_ent.chr and (t.portrait == null or str(main.self_ent.chr.style) != _p52_style):
		_p52_style = str(main.self_ent.chr.style)
		var key: = p52_face(_p52_style)
		t.portrait = UiTheme.circle_tex("res://assets/icons/%s.png" % key) if key != "" else null
		ch = true

	var nb: Array = []
	var sn: float = Net.server_now()


	if premium_chip != null and premium_chip.active() and premium_chip.p185.is_empty():
		var pexp: = float(premium_chip.expires_at)
		var pleft: = maxf(0.0, (pexp - premium_chip._now_ms()) / 1000.0) if pexp > 0.0 else 0.0
		if pleft > 3600.0:
			pleft = ceilf(pleft / 60.0) * 60.0
		var pb: = prem_buff(str(premium_chip.tier), prem_raw)
		pb.left_s = pleft
		pb.maintained = pexp <= 0.0
		nb.append(pb)
	var p164: = p164_balance_entry()
	if not p164.is_empty():
		nb.append(p164)
	for b in self_buffs:
		if not (b is Dictionary):
			continue
		var g: = str(b.get("groupId", ""))
		var exp: = float(b.get("expiresAt", 0)) if b.get("expiresAt") != null else 0.0
		var maint: = bool(b.get("maintained", false)) or exp <= 0.0
		var left: = maxf(0.0, (exp - sn) / 1000.0) if not maint else 0.0
		if not maint and left <= 0.0:
			continue
		if str(b.get("source", "")) == "devil":
			nb.append(_p19m_devil(b, sn))
			continue
		if g == "ch_balance":
			if not p309_hide_balance:
				nb.append(p205_balance(b))
			continue
		if g == "item:premium" or g == "item:premium_goldtime":
			nb.append(p185_entry(g, b, sn))
			continue
		var p166i = p166_icon(b, false)
		if p208_item_buff(b):
			nb.append(p208_item_entry(b, p166i, left, maint))
			continue
		nb.append({"icon": p166i if p166i != null else _buff_icon(g), "left_s": left, "maintained": maint, "tip": {"name": _p18p_buff_name(g), "lines": []}, 
			"gid": g, "cancellable": bool(b.get("cancellable", false)), "lock": b.has("cancellable") and not bool(b.get("cancellable"))})
	nb.append_array(_p23j_entries(main.self_id, sn))
	nb = _p19n_order(nb)
	if nb.size() != t.buffs.size() or _buff_sig(nb) != _buff_sig(t.buffs):
		ch = true
	t.buffs = nb

	var tg: = {}
	var tid: int = main.target_id
	if tid >= 0 and tid == main.self_id:

		tg = {"id": tid, "name": str(h.cname), "kind": "self", "hp": main.hp, "max_hp": main.max_hp, "dead": false, 
			"level": int(h.level), "rarity": "", "stall": false}
	elif tid >= 0 and main.ents.has(tid) and tid != main.self_id:
		var e: Node3D = main.ents[tid]
		var sp: Dictionary = spawn.get(tid, {})
		tg = {"id": tid, "name": e.ename, "kind": e.kind, "hp": e.hp, "max_hp": e.max_hp, "dead": e.dead, 
			"level": sp.get("level"), "rarity": str(sp.get("rarity", e.get("rarity") if e.get("rarity") else "")), "stall": bool(sp.get("stall", false)) or _has_stall_board(tid), 
			"party": bool(sp.get("party", false))}
		tg["p_cos"] = p_cos_window(e)
		if tg.p_cos != "":
			tg.name = p_cos_name(str(e.ename))
		if e.kind == "player" and str(e.get("p208_title")) != "" and e.get("p208_title") != null:
			tg["title"] = str(e.p208_title)
			tg["titleColor"] = e.p208_title_color()
		if e.kind == "player":
			tg.race = "china" if str(e.get("model_key")).begins_with("china") else ("europe" if str(e.get("model_key")).begins_with("europe") else "")
		var pwin = windows.get("party")
		if pwin != null and pwin.has_method("has_member_entity"):
			tg.in_party = pwin.has_member_entity(tid)
		var evc = load("res://scripts/event_ctf.gd").instance
		if evc != null and evc.in_event_zone():
			tg.no_actions = true
		var gwin = windows.get("guild")
		tg.can_guild = gwin != null and gwin.has_method("can_invite") and gwin.can_invite()
		if e.kind == "monster" and sp.get("level") != null:
			var delta: = lv - int(sp.level)
			if delta >= int(_rewards.get("noDropDeltaMin", 9)):
				tg.gap = "nodrop"
			elif delta > 0 and float(_rewards.get("xpSpFactorByDelta", {}).get(str(delta), 1.0)) < 1.0:
				tg.gap = "reduced"

	if not tg.is_empty() and _BuffFxS.instance != null and _BuffFxS.instance.buffs.has(int(tg.id)):
		tg.buffs = _BuffFxS.instance.buffs[int(tg.id)].keys()
	if not tg.is_empty():
		var dots: = p68_dots(int(tg.id))
		if not dots.is_empty():
			var bl: Array = (tg.get("buffs", []) as Array).duplicate()
			for g in dots:
				if not (g in bl):
					bl.append(g)
			tg.buffs = bl
	if not tg.is_empty():
		var p23j_c: Array = []
		for x in _p23j_entries(int(tg.id), sn):
			p23j_c.append(str(x.gid))
		if not p23j_c.is_empty():
			tg.statuses = p23j_c

	if not tg.is_empty() and str(tg.get("kind", "")) in ["player", "self"]:
		var ptier: = str(premium_chip.tier) if str(tg.kind) == "self" and premium_chip != null and premium_chip.active() else str(ent_premium.get(int(tg.id), ""))
		if ptier != "":
			tg.premium = ptier
	if not tg.is_empty() and str(tg.get("kind", "")) == "player" and str(tg.get("name", "")) == "":
		tg.name = "Enemy"
	if JSON.stringify(tg) != JSON.stringify(t.target):
		t.target = tg;ch = true
		var ti: Array = []
		if tg.get("premium") != null:
			ti.append(prem_buff(str(tg.premium), {}).icon)
		for g in tg.get("buffs", []):
			ti.append(_buff_icon(str(g)))
		for sc in tg.get("statuses", []):
			ti.append(_p23j_icon(str(sc).trim_prefix("status:")))
		t.target_icons = ti
		p27_rows(t, tg)
	if _p20za_feed(t):
		ch = true
	if ch:
		t.queue_redraw()

func _buff_sig(a: Array) -> String:
	var s: = ""
	for b in a:
		s += "%s|%d|%s|%s;" % [str(b.get("icon")), int(ceil(float(b.get("left_s", 0.0)))), str(b.get("dim", false)), str((b.get("tip", {}) as Dictionary).get("lines", []))]
	return s

func _buff_icon(group: String) -> Texture2D:
	if group == "revive_protection":
		group = P47_PROT_ICON
	if _skill_icons.has(group):
		return _skill_icons[group]
	if group.begins_with("item:"):
		var itex: = _p18p_item_icon(group)
		_skill_icons[group] = itex
		return itex
	var ic: = str(_skillg.get(group, {}).get("icon", ""))
	var tex: Texture2D = null
	if ic != "" and main.has_method("_icon"):
		tex = main._icon(ic)
	_skill_icons[group] = tex
	return tex

func _feed_minimap() -> void :
	if not minimap.has_method("set_self"):
		return
	var se: Node3D = main.self_ent
	minimap.set_self(se.bx, se.bz, se.rot_y)
	if minimap.has_method("set_entities"):
		var list: Array = []
		var pids: = {}
		for pm in party_members:
			pids[int(pm.get("entityId", -1))] = true
		for id in main.ents:
			var e: Node3D = main.ents[id]
			if e == se:
				continue
			list.append({"id": id, "kind": e.kind, "x": e.bx, "z": e.bz, "rarity": str(e.get("rarity") if e.get("rarity") else ""), 
				"npc_id": str(e.get("npc_id") if e.get("npc_id") else ""), "party": pids.has(id)})

		var p211_i: = 0
		for pm in party_members:
			p211_i += 1
			if not (pm is Dictionary) or main.ents.has(int(pm.get("entityId", -1))) or pm.get("x") == null or pm.get("z") == null:
				continue
			if str(pm.get("zoneId", main.zone_id)) != str(main.zone_id) or load("res://scripts/ui/party_window.gd").p211_other_channel(pm) >= 0:
				continue
			list.append({"id": -900000 - p211_i, "kind": "player", "x": float(pm.x), "z": float(pm.z), "rarity": "", "npc_id": "", "party": true})
		minimap.set_entities(list)


func _fetch_channels() -> void :
	if _chan_busy:
		return
	_chan_busy = true
	var r: Dictionary = await Net._http(HTTPClient.METHOD_GET, "/api/v1/channels", null, false)
	_chan_busy = false
	if int(r.get("code", 0)) != 200 or not (r.get("body") is Dictionary):
		return
	var info: Dictionary = r.body
	var list: Array = info.get("kanallar", []) if info.get("kanallar") is Array else []

	var p418_gm: bool = load("res://scripts/ui/teleport_pick.gd").is_gm()
	list = list.filter( func(k): return k is Dictionary and ((int(k.get("id", 0)) != 10 and str(k.get("kind", "")) != "event") or (p418_gm and int(k.get("id", 0)) == 10)))
	list.sort_custom( func(a, b): return int(a.get("id", 0)) < int(b.get("id", 0)))
	var live: = list.filter( func(k): return k is Dictionary)
	var cur: = int(Net.channel)
	top.channels = list
	top.channel_cur = cur
	top.p_oneri = int(info.get("oneri", 0)) if info.get("oneri") != null else 0
	if live.size() < 2:
		top.channel_text = ""
	else:
		var c: Dictionary = live[0]
		var p_found: = false
		for k in list:
			if k is Dictionary and int(k.get("id", 0)) == cur:
				c = k
				p_found = true
		top.channel_text = "CH %d · %s" % [int(c.get("id", cur)), str(c.get("name", ""))]
		if not p_found:
			top.channel_text = ""
	top.queue_redraw()
	_place_premium()


func _place_premium() -> void :
	if premium_chip == null:
		return
	var pr: = top.pill_rect()
	var y: = pr.end.y + 4.0 * top.k if top.channel_text != "" else pr.position.y
	premium_chip.relayout(top.k, Vector2(pr.position.x, y), (top.css_w() - top.R()) * top.k)



func _switch_channel(ch: int) -> void :
	if ch != 1 and p_job_mode_on():
		toast("Job mode: you enter Channel 1.")
		return
	print("JOBSRO switch channel -> %d (start)" % ch)
	Net.p212_switch_watch(ch)
	if macro != null and macro.has_method("p23b_mark_running"):
		macro.p23b_mark_running()
		macro.flush_saves()
	p68_flush_before_switch()
	await get_tree().create_timer(0.25).timeout
	Net.channel = ch
	if FileAccess.file_exists(Net.SESSION_FILE) or (Net.has_method("_p19l_sess") and FileAccess.file_exists(Net._p19l_sess())):
		Net._save_session()

	load("res://scripts/ui/login/login_flow.gd").mark_switching(ch, _p19r_name())
	Net.intentional = true
	Net.ws.close(1000, "channel switch")
	await get_tree().create_timer(0.6).timeout
	var p394_m = get_tree().current_scene
	if p394_m != null and p394_m.has_method("p394_switch_release"):
		p394_m.p394_switch_release()
	print("JOBSRO switch channel -> %d (reload)" % ch)
	Net.p212_switch_done()
	Net.p212_reload_scene()


func _on_menu_item(id: String) -> void :
	menu.close()
	_open(id)

func _open(id: String) -> void :
	if id in STALL_BLOCKED and stall_block():
		return
	match id:
		"inventory":
			_toggle_inventory()
		"whispers":
			open_window("chat", {"whisper": ""})
		_:
			if open_window(id):
				return
			var label: = id
			for it in UiMainMenu.ITEMS:
				if it[0] == id:
					label = it[1]
			toast("%s is not in the native client yet" % label)

func _on_quick(which: String) -> void :
	match which:
		"quests": _open("quests")
		"macro": _open("macro_main")
		_: _open("bug_report")

func _on_target_action(action: String, id: int) -> void :
	match action:
		"trade": Net.send("trade.request", {"targetId": id})
		"whisper", "friend", "block", "trace":
			p208_social_action(action, id)
		"guild":
			var gw: = win("guild")
			if gw != null and gw.has_method("invite_target"):
				gw.invite_target(id)
		"party":
			if load("res://scripts/events/solo_unique.gd").blocked("party"):
				toast("You cannot invite to a party in this event.", 3.0)
				return
			var pw: = win("party")
			if pw != null and pw.has_method("invite_target"):
				pw.invite_target(id)
			elif party_id != "":
				Net.send("party.invite", {"targetId": id})
		"stall":
			var sw: = win("stall")
			if sw != null and sw.has_method("browse"):
				sw.browse(id)
			else:
				toast("Stall browsing is not in the native client yet")
		_: toast("Stall browsing is not in the native client yet")





func _toggle_inventory() -> void :
	if inventory.visible:
		inventory.close()
	else:
		inventory.open()
		p282_raise(inventory)
	_p18z_apply()






func _on_macro_changed(what: String) -> void :
	if what == "status" and minimap != null and minimap.has_method("set_macro_dot"):
		minimap.set_macro_dot(macro.running)

func _on_window_closed() -> void :
	_hud_vis_saved = {}
	_p18z_apply()



func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		close_topmost()


	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _hotbar_save_at > 0.0 and main != null and main.online:
			_hotbar_save_at = 0.0
			_hotbar_save()

	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_p18z_apply()

func close_topmost() -> bool:
	if menu.visible:
		menu.close()
		return true
	var best: Control = null
	for c in get_children():
		if c is Control and c != top and c != menu and c.visible and c.has_method("close") and c.get_index() >= (best.get_index() if best else -1):
			best = c
	if best != null:
		if best == inventory and inventory.detail != null and inventory.detail.visible:
			inventory.detail.close()
		else:
			best.close()
		_p18z_apply()
		return true
	_p18z_apply()
	return false

func _unhandled_key_input(ev: InputEvent) -> void :
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == KEY_ESCAPE or ev.keycode == KEY_BACK):
		if close_topmost():
			get_viewport().set_input_as_handled()
			return

	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_C and top.visible and not window_open():
		_open("characteristic")
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_I and top.visible:
		_toggle_inventory()
		get_viewport().set_input_as_handled()





func _on_hotbar_drop(row: int, idx: int, item_id: String) -> void :
	if main == null:
		return
	if idx >= 200 and p_pcbar_drop(idx, {"kind": "item", "itemDefId": item_id}):
		return
	if Db.is_equippable(Db.def(item_id)):
		toast(P_NO_GEAR_TEXT)
		return
	if row == 0 and idx >= 101 and p212_sbar != null:
		var p212_e: = {"kind": "item", "itemDefId": item_id}
		if inventory != null and str(inventory.get("p24v_last_uid")) != "" and Db.is_equippable(Db.def(item_id)):
			p212_e["uid"] = str(inventory.p24v_last_uid)
		p212_sbar.set_entry(idx - 101, p212_e)
		return
	if row == 1:
		if idx >= 0 and idx < 4:

			var p280_e: = {"kind": "item", "itemDefId": item_id}
			if inventory != null and str(inventory.get("p24v_last_uid")) != "" and Db.is_equippable(Db.def(item_id)):
				p280_e["uid"] = str(inventory.p24v_last_uid)
			main.quick_ids[idx] = p280_e
			_save_quick()
			main._refresh_slots()
		return
	var hb: Dictionary = main.hotbar if main.hotbar is Dictionary else {}
	var pages: Array = hb.get("pages", []) if hb.get("pages") is Array else []
	while pages.size() < 4:
		pages.append([])
	for pi in 4:
		if not (pages[pi] is Array):
			pages[pi] = []
		while (pages[pi] as Array).size() < 10:
			pages[pi].append(null)
	var page: = int(main.hud.page) if main.get("hud") else 0
	var slot: = idx - 1
	if slot < 0 or slot >= 10:
		return
	pages[page][slot] = {"kind": "item", "itemDefId": item_id}
	if inventory != null and str(inventory.get("p24v_last_uid")) != "" and Db.is_equippable(Db.def(item_id)):
		pages[page][slot]["uid"] = str(inventory.p24v_last_uid)
	hb.pages = pages
	main.hotbar = hb
	main._refresh_slots()
	_hotbar_save_at = Time.get_ticks_msec() + 1500.0

func _hotbar_save() -> void :
	var hb: Dictionary = main.hotbar if main and main.hotbar is Dictionary else {}
	var extra: Array = hb.get("extra", []) if hb.get("extra") is Array else []
	while extra.size() < 10:
		extra.append(null)
	Net.send("hotbar.save", {"v": 1, "page": int(main.hud.page), "pages": hb.get("pages", []), "m": hb.get("m"), "extra": extra})
	if main.has_method("p24v_device_save"):
		main.p24v_device_save()



func _quick_file(s = null) -> String:
	var me = s if s is Dictionary else (main.self_info if main and main.get("self_info") is Dictionary else {})
	var who: = str(me.get("charId", me.get("name", "x")))
	return "user://mm_cbar_%s.json" % who.validate_filename()



func pick_quick(idx: int) -> void :
	if inventory == null:
		return
	if not inventory.visible:
		_toggle_inventory()
	inventory.quick_pick = idx
	toast("Tap an item to put it on the shortcut")

func _save_quick() -> void :
	p282q_to_server()
	var f: = FileAccess.open(_quick_file(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(main.quick_ids))







const Db: = preload("res://scripts/ui/item_db.gd")
var _wset_hooked: = false

func _load_wset(_s = null) -> void :
	_hook_wset()
	p282_hook_hud()
	_wset_icons()

func _hook_wset() -> void :
	if _wset_hooked or main == null or main.get("hud") == null:
		return
	_wset_hooked = true
	main.hud.page_changed.connect(_equip_page)
	if macro != null and macro.has_signal("changed"):
		macro.changed.connect(_on_macro_loadout)

func _on_macro_loadout(what: String) -> void :
	if what == "loadout" or what == "inv":
		_wset_icons()

func _style_set(p: int):
	return macro.lo_set_ref("style:%d" % p) if macro != null and macro.has_method("lo_set_ref") else null

func _wset_icons() -> void :
	if main == null or main.get("hud") == null:
		return
	main.hud.page_weapon.clear()
	for p in 4:
		var st = _style_set(p)
		if st is Dictionary and st.get("weapon") != null:
			var en = macro.lo_by_uid.get(str(st.weapon))
			var tex = Db.icon_tex(str(en.stack.itemId)) if en != null else null
			if tex != null:
				main.hud.page_weapon[p] = tex
	main.hud.queue_redraw()

func _equip_page(p: int) -> void :
	var st = _style_set(p)
	if not (st is Dictionary) or (st.get("weapon") == null and st.get("shield") == null):
		return
	if macro._lo_is_worn(st):
		return
	macro._lo_request(st, "style")

func _load_quick(s) -> void :
	if p282q_load(s):
		return
	if main == null or not (s is Dictionary) or not FileAccess.file_exists(_quick_file(s)):
		return
	var a = JSON.parse_string(FileAccess.get_file_as_string(_quick_file(s)))
	if a is Array and a.size() == 4:
		for i in 4:
			main.quick_ids[i] = a[i]







func hotbar_set_slot(page: int, index: int, entry) -> void :
	if index >= 100 and index < 105 and p212_sbar != null:
		p212_sbar.set_entry(index - 100, entry)
		return
	if main == null or page < 0 or page > 3 or index < 0 or index > 9:
		return
	var hb: Dictionary = main.hotbar if main.hotbar is Dictionary else {}
	var pages: Array = hb.get("pages", []) if hb.get("pages") is Array else []
	while pages.size() < 4:
		pages.append([])
	for pi in 4:
		if not (pages[pi] is Array):
			pages[pi] = []
		while (pages[pi] as Array).size() < 10:
			pages[pi].append(null)
	pages[page][index] = entry
	hb.pages = pages
	main.hotbar = hb
	main._refresh_slots()
	_hotbar_save_at = Time.get_ticks_msec() + 1500.0


func _on_skill_hotbar_drop(page: int, idx: int, group_id: String) -> void :
	if idx >= 200 and p_pcbar_drop(idx, {"kind": "skill", "groupId": group_id}):
		return
	hotbar_set_slot(page, idx - 1, {"kind": "skill", "groupId": group_id})

func hotbar_set_page(page: int) -> void :
	if main == null or main.get("hud") == null or page < 0 or page > 3:
		return
	main.hud.page = page
	if main.hotbar is Dictionary:
		main.hotbar.page = page
	main.hud.page_changed.emit(page)
	main.hud.queue_redraw()
	_hotbar_save_at = Time.get_ticks_msec() + 1500.0

const _BuffFxS: = preload("res://scripts/fx/buff_fx.gd")
const HdUiR: = preload("res://scripts/ui/hd_ui.gd")





const PREM_FIELDS: = ["kind", "expPct", "spPct", "dailyMs", "todayLeftMs"]
var ent_premium: = {}
var prem_raw: = {}
static var _prem_map: = {}

func prem_buff(tier: String, raw: Dictionary) -> Dictionary:
	if _prem_map.is_empty() and FileAccess.file_exists("res://data/premium_buffs.json"):
		var v = JSON.parse_string(FileAccess.get_file_as_string("res://data/premium_buffs.json"))
		_prem_map = v if v is Dictionary else {"tiers": {}}
	var e: Dictionary = {}
	if raw.get("kind") != null and _prem_map.get("kinds", {}).has(str(raw.kind)):
		e = _prem_map.kinds[str(raw.kind)]
	else:
		e = _prem_map.get("tiers", {}).get(tier, _prem_map.get("tiers", {}).get("silver", {}))
	var lines: Array = []
	if raw.get("expPct") != null:
		var sp = raw.get("spPct", raw.expPct)
		lines.append(("+%d%% EXP & SP" % int(raw.expPct)) if int(sp) == int(raw.expPct) else ("+%d%% EXP, +%d%% SP" % [int(raw.expPct), int(sp)]))
	if raw.get("dailyMs") != null:
		lines.append("%s of battle time per day" % _hm_words(int(raw.dailyMs)))
	if raw.get("todayLeftMs") != null:
		var tl: = int(raw.todayLeftMs) / 60000
		lines.append("Remaining today: %02d:%02d" % [tl / 60, tl % 60])
	return {"icon": HdUiR.skin(str(e.get("icon", ""))), "left_s": 0.0, "maintained": false, "premium": true, 
		"tip": {"name": str(e.get("name", "Premium")), "lines": lines}}

static func _hm_words(ms: int) -> String:
	var h: = ms / 3600000
	var mn: = (ms / 60000) % 60
	return ("%d hour%s" % [h, "" if h == 1 else "s"]) + ((" %d min" % mn) if mn > 0 else "")


func _p18p_item_icon(group: String) -> Texture2D:
	var d: Dictionary = load("res://scripts/ui/item_db.gd").def(group.substr(5))
	var ic: = str(d.get("icon", ""))
	if ic != "" and main != null and main.has_method("_icon"):
		return main._icon(ic)
	return null

func _p18p_buff_name(group: String) -> String:
	if group == "revive_protection":
		return "Protection"
	if group.begins_with("item:"):
		var nm: = str(load("res://scripts/ui/item_db.gd").def(group.substr(5)).get("name", ""))
		return nm if nm != "" else group.substr(5)
	return str(_skillg.get(group, {}).get("name", ""))




const _P18Z_PARTS: = ["joy", "combat", "chat", "exp"]
var _p18z_gen: = 0
var _p18z_reveal: = false
var _p18z_watch_on: = true
var _p18z_watch_at: = 0.0

func _p18z_hide_map() -> Dictionary:
	var hide: = {}

	for id in windows:
		var w = windows[id]
		if w != null and is_instance_valid(w) and w.visible and w.has_method("hides_hud"):
			for part in w.hides_hud():
				hide[str(part)] = true
	return hide

func _p18z_open_count() -> int:
	var n: = 0
	if inventory != null and is_instance_valid(inventory) and inventory.visible:
		n += 1
	for id in windows:
		var w = windows[id]
		if w != null and is_instance_valid(w) and w.visible and w.has_method("hides_hud"):
			n += 1
	return n

func _p18z_apply() -> void :
	_p18z_gen += 1
	if main == null or main.get("hud") == null or not (main.hud.get("vis") is Dictionary):
		return
	var vis: Dictionary = main.hud.vis
	var hide: = _p18z_hide_map()
	for part in _P18Z_PARTS:
		var show: = not hide.has(part)
		if part == "combat" and _p18z_reveal:
			show = true
		vis[part] = show
	if main.hud.has_method("queue_redraw"):
		main.hud.queue_redraw()



func p18z_reveal(on: bool) -> void :
	_p18z_reveal = on
	_p18z_apply()

func p18z_from_tween(gen: int) -> void :
	if gen != _p18z_gen:
		return
	_p18z_apply()

func _p18z_watch() -> void :
	if not _p18z_watch_on:
		return
	var now: = Time.get_ticks_msec()
	if now < _p18z_watch_at:
		return
	_p18z_watch_at = now + 1000.0
	if _p18z_open_count() > 0 or _p18z_reveal:
		return
	if main == null or main.get("hud") == null or not (main.hud.get("vis") is Dictionary):
		return
	if bool(main.hud.vis.get("combat", true)):
		return
	print("HUD_STUCK")
	_p18z_apply()





func _p19m_devil(b: Dictionary, sn: float) -> Dictionary:
	var Db = load("res://scripts/ui/item_db.gd")
	var item: = str(b.get("itemId", ""))
	var gender: = "male"
	if main != null and main.get("self_info") is Dictionary:
		gender = str(main.self_info.get("gender", "male"))
	var icon: Texture2D = p166_icon(b, true)
	p173_log_row(b)
	if icon == null:
		icon = Db.icon_tex(item, gender) if item != "" else null
	if icon == null:
		icon = _buff_icon(str(b.get("groupId", "")))
	var nm: = str(Db.def(item).get("name", "")) if item != "" else ""
	var m: Dictionary = b.get("mods") if b.get("mods") is Dictionary else {}
	var lines: Array = []

	for mk in m:
		if m[mk] == null or not (m[mk] is float or m[mk] is int) or float(m[mk]) == 0.0:
			continue
		var lbl: = str(P76_MOD_NAME.get(str(mk), ""))
		if lbl == "":
			lbl = str(mk).replace("Pct", "").capitalize()
		var pct: = str(mk).ends_with("Pct") or str(mk).ends_with("Percent")
		lines.append("%s +%s%s" % [lbl, str(snappedf(float(m[mk]), 0.1)).trim_suffix(".0"), "%" if pct else ""])


	var until: = float(b.get("activeUntil", b.get("expiresAt", 0))) if (b.get("activeUntil", b.get("expiresAt")) != null) else 0.0
	if until <= 0.0 and devil != null and float(devil.get("until")) > 0.0:
		until = float(devil.until)
	var active: = bool(b.get("active", true)) or (devil != null and bool(devil.get("on"))) or until > sn
	if active:
		if until > sn:
			var left_min: = int(ceil((until - sn) / 60000.0))
			lines.append("Active - %d min left" % left_min)
		else:
			lines.append("Active")
	else:
		lines.append("Inactive")
	var p182n: = p182_skill_name(b)
	if p182n != "":
		nm = p182n
	if p173_is_ignore(b):
		nm = "Ignore Monster's defense"
		lines = ["Ignores the monster's defense."]
		if until > sn:
			lines.append("%d:%02d left" % [int(ceil((until - sn) / 1000.0)) / 60, int(ceil((until - sn) / 1000.0)) % 60])

	var p173_left: = maxf(0.0, (until - sn) / 1000.0) if until > sn else 0.0
	return {"icon": icon, "left_s": p173_left, "maintained": p173_left <= 0.0, "dim": false, "lock": false, "cancellable": b.get("cancellable", true) != false, "info": true, "devil": true, 
		"gid": str(b.get("groupId", "")), "tip": {"name": nm if nm != "" else "Devil's Spirit", "lines": lines}}



func _p19n_rank(b: Dictionary) -> int:
	if str(b.get("gid", "")) == "p164_balance":
		return 2
	if bool(b.get("premium", false)):
		return 0
	if str(b.get("gid", "")) == "item:premium_goldtime":
		return 1
	if str(b.get("gid", "")).contains("speed_105"):
		return 3
	if bool(b.get("devil", false)):
		return 4
	return 5

func _p19n_order(nb: Array) -> Array:
	var out: Array = []
	for rank in 6:
		for b in nb:
			if b is Dictionary and _p19n_rank(b) == rank:
				out.append(b)
	return out


func _p19r_name() -> String:
	if main != null and main.get("self_info") is Dictionary and str(main.self_info.get("name", "")) != "":
		return str(main.self_info.get("name", ""))
	if Net.has_meta("login_char") and Net.get_meta("login_char") is Dictionary:
		return str(Net.get_meta("login_char").get("name", ""))
	return ""


var _p20v_weapon: = "?"

func _p20v_weapon_switch(d: Dictionary) -> void :
	if not (d.get("equip") is Dictionary) or main == null:
		return
	var w = d.equip.get("weapon")
	var wid: = str(w.get("itemId", "")) if w is Dictionary else ""
	var was: = _p20v_weapon
	_p20v_weapon = wid
	if was == "?" or was == wid or self_buffs.is_empty():
		return
	var BS = load("res://scripts/macro.gd")
	BS._load_data()
	var wt = BS._wtype(wid) if wid != "" else null
	var keep: Array = []
	var dropped: Array = []
	for b in self_buffs:
		var g: = str(b.get("groupId", "")) if b is Dictionary else ""
		var ids: Array = BS.GROUPS.get(g, [])
		var kw = BS.SK.get(ids[ids.size() - 1], {}).get("kw") if not ids.is_empty() else null
		if kw is Array and not (kw as Array).is_empty() and not (wt != null and wt in kw):
			dropped.append(g)
		else:
			keep.append(b)
	if dropped.is_empty():
		return
	print("JOBSRO weapon switch %s -> %s: the server drops %s (its buffs.update decides)" % [was, wid, str(dropped)])
	return


var _p20za_links: = {}

func _p20za_on_fire(d: Dictionary) -> void :
	if main == null or macro == null or d.get("targetId") == null or int(d.get("id", -1)) != int(main.self_id):
		return
	var tid: = int(d.targetId)
	var e = main.ents.get(tid)
	if tid == int(main.self_id) or e == null or str(e.kind) != "player":
		return
	var g: = SkillFx.group_of_skill(str(d.get("skillId", "")))
	var sd: Dictionary = macro.sk(g)
	if str(sd.get("k", "")) != "buff" or str(sd.get("t", "")) != "ally":
		return
	_p20za_links["%s|%d" % [g, tid]] = {"gid": g, "eid": tid, "at": Time.get_ticks_msec()}


func _p20za_feed(t) -> bool:
	var bf = _BuffFxS.instance
	var now: = Time.get_ticks_msec()
	var rows: = {}
	var order: Array = []
	var sig: = ""
	for key in _p20za_links.keys():
		var l: Dictionary = _p20za_links[key]
		var eid: = int(l.eid)
		var e = main.ents.get(eid)
		var held: bool = bf != null and bf.buffs.has(eid) and (bf.buffs[eid] as Dictionary).has(str(l.gid))
		if e == null or bool(e.dead) or ( not held and now - int(l.at) > 4000):
			_p20za_links.erase(key)
			continue
		if not held:
			continue
		if not rows.has(eid):
			rows[eid] = {"name": str(e.ename), "icons": []}
			order.append(eid)
		rows[eid].icons.append(_buff_icon(str(l.gid)))
		sig += "%s;" % key
	var pb: = _p20ze_party_bottom(t)
	sig += "|%d" % int(pb)
	t.p20ze_top = pb
	if sig == str(t.p20za_sig):
		return false
	var out: Array = []
	for eid in order:
		out.append(rows[eid])
	t.p20za_links = out
	t.p20za_sig = sig
	return true


func _p20ze_party_bottom(t) -> float:
	var pw = windows.get("party")
	var fr = pw.get("frames") if pw != null else null
	if fr == null or not is_instance_valid(fr) or not fr.visible or not (fr.get("_panels") is Array):
		return 0.0
	var off: Vector2 = (fr as Control).global_position - (t as Control).global_position
	var pb: = 0.0
	for r in fr._panels:
		if r is Rect2:
			pb = maxf(pb, (r as Rect2).end.y + off.y)
	return pb


var _p21e_chan_was_open: = false
var _p21e_chan_once: = false


var _p21e_dmg: Control = null

func _p21e_damage(d: Dictionary) -> void :
	if _p21e_dmg == null:
		_p21e_dmg = load("res://scripts/ui/unique_damage.gd").new()
		_p21e_dmg.top = top
		top.add_child(_p21e_dmg)
	if main != null and main.get("self_ent") != null:
		_p21e_dmg.self_name = str(main.self_ent.ename)
	_p21e_dmg.on_frame(d)


func _p22g_channel_pick(ch: int) -> void :
	if p401_dead_block():
		return
	var pc = load("res://scripts/pvp_cape.gd").instance
	if pc != null and bool(pc.switch_locked):
		toast(str(load("res://scripts/pvp_cape.gd").TEXTS["err.pvp.cape_switch"]))
		return


	if ch == 10 and Net.channel != 10:
		Net.set_meta("event_home_channel", int(Net.channel))
	_switch_channel(ch)






func _p23a_sync_page() -> void :
	if main == null or main.get("hud") == null or macro == null or not macro.has_method("_lo_is_worn"):
		return
	var cur: = int(main.hud.page)
	var st = _style_set(cur)
	if st is Dictionary and (st.get("weapon") != null or st.get("shield") != null) and macro._lo_is_worn(st):
		return
	for p in 4:
		var s2 = _style_set(p)
		if s2 is Dictionary and (s2.get("weapon") != null or s2.get("shield") != null) and macro._lo_is_worn(s2):
			if p != cur:
				print("JOBSRO p23a page F%d -> F%d (the weapon in hand)" % [cur + 1, p + 1])
				main.hud.page = p
				if main.hotbar is Dictionary:
					main.hotbar.page = p
				main._refresh_slots()
				main.hud.queue_redraw()
				_hotbar_save_at = Time.get_ticks_msec() + 1500.0
			return




const P23J_ICON: = {"bl": "s_bleeding_icon", "bu": "s_burn_icon", "ca": "s_confusion_icon", "cshp": "s_panic_icon", 
	"dn": "s_dark_icon", "ds": "s_disease_icon", "es": "s_electricshock_icon", "fb": "s_frostbite_icon", 
	"fe": "s_fear_icon", "fz": "s_freeze_icon", "my": "s_myopia_icon", "ps": "s_poisoning_icon", "rt": "s_root_icon", 
	"se": "s_sleep_icon", "sl": "s_blunting_icon", "st": "s_stun_icon", "stns": "s_stonecurse_icon", "zb": "s_zombi_icon", 

	"cssr": "s_powerless_icon", "csit": "s_dissociation_icon", "cspd": "s_decay_icon", "csmd": "s_weakness_icon", 
	"csmp": "s_combustion_icon", "tb": "s_incubation_icon"}
const P23J_NAME: = {"bl": "Bleeding", "bu": "Burn", "ca": "Confusion", "cshp": "Curse", "dn": "Darkness", "ds": "Disease", 
	"es": "Electric shock", "fb": "Frostbite", "fe": "Fear", "fz": "Freeze", "my": "Myopia", "ps": "Poison", "rt": "Root", 
	"se": "Sleep", "sl": "Dull", "st": "Stun", "stns": "Stone", "zb": "Zombie", 
	"cssr": "Impotent", "csit": "Division", "cspd": "Decay", "csmd": "Weak", "csmp": "Combustion", "tb": "Time bomb"}
var p23j_st: = {}
var _p23j_tex: = {}

func _p23j_icon(code: String):
	if not _p23j_tex.has(code):
		var f: = str(P23J_ICON.get(code, ""))
		var p: = "res://assets/ui/hd/hd/icons/stateodd/%s@2x.png" % f
		_p23j_tex[code] = load(p) if f != "" and ResourceLoader.exists(p) else null
	return _p23j_tex[code]

func _p23j_entries(id: int, sn: float) -> Array:
	var out: Array = []
	for x in p23j_st.get(id, []):
		if not (x is Dictionary):
			continue
		var code: = str(x.get("code", ""))
		var exp: = float(x.get("expiresAt", 0)) if x.get("expiresAt") != null else 0.0
		var left: = maxf(0.0, (exp - sn) / 1000.0) if exp > 0.0 else 0.0
		if exp > 0.0 and left <= 0.0:
			continue
		var tex = _p23j_icon(code)
		if tex == null:
			continue
		out.append({"icon": tex, "left_s": left, "maintained": exp <= 0.0, "tip": {"name": str(P23J_NAME.get(code, code)), "lines": []}, 
			"gid": "status:" + code, "cancellable": false, "lock": false})
	return out



const P27_BAD_KINDS: = ["debuff", "attack", "nuke"]

func p27_rows(t, tg: Dictionary) -> void :
	var good: Array = []
	var bad: Array = []
	if tg.get("premium") != null:
		good.append(prem_buff(str(tg.premium), {}).icon)
	for x in p310_target_icons(int(tg.get("id", -1)), tg.get("buffs", []), tg.get("premium") != null):
		(bad if x[1] else good).append(x[0])
	for sc in tg.get("statuses", []):
		bad.append(_p23j_icon(str(sc).trim_prefix("status:")))
	var one: Array = (good + bad).filter( func(x): return x is Texture2D)
	t.set("p27_good", one)
	t.set("p27_bad", [])



const P28_HWAN_MS: = 60000.0

func p28_hwan_lit() -> int:
	var mx: = maxi(1, int(hwan.get("max", 5)))
	if not bool(hwan.get("on", false)):
		return clampi(int(hwan.get("count", 0)), 0, mx)
	var u: = float(berserk.until) if berserk != null and berserk.get("until") != null else 0.0
	if u <= 0.0:
		return mx
	var left: = u - float(Net.server_now())
	return clampi(int(ceil(left / (P28_HWAN_MS / float(mx)))), 0, mx)


const P47_PROT_ICON: = "cleric_rebirtha_target_b"






var _p52_style: = ""
static var _p52_presets: = {}

static func p52_face(style: String) -> String:
	if PORTRAITS.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/portraits.json"))
		PORTRAITS = j if j is Dictionary else {"_": ""}
	var key: = str(PORTRAITS.get(style, ""))
	if key != "" or style == "":
		return key
	if _p52_presets.is_empty():
		_p52_presets = {"_": ""}
		var cp = JSON.parse_string(FileAccess.get_file_as_string("res://data/char_presets.json"))
		if cp is Dictionary and cp.get("presets") is Array:
			for p in cp.presets:
				if p is Dictionary and p.get("key") != null and p.get("icon") != null:
					_p52_presets[str(p.key)] = str(p.icon)
	return str(_p52_presets.get(style, ""))


var p60_mini = null






const P68_DOT_HOLD_MS: = 2600.0
var p68_dot: = {}

func p68_dot_tick(d: Dictionary) -> void :
	var sk: = str(d.get("skillId", ""))
	if sk == "" or d.get("dst") == null:
		return
	var g: = sk
	var us: = sk.rfind("_")
	if us > 0 and sk.substr(us + 1).is_valid_int():
		g = sk.left(us)
	if not _skillg.has(g):
		return
	var id: = int(d.dst)
	if not p68_dot.has(id):
		p68_dot[id] = {}
	p68_dot[id][g] = float(Time.get_ticks_msec())
	if float(d.get("dstHp", 1.0)) <= 0.0:
		p68_dot.erase(id)

func p68_dots(id: int) -> Array:
	var out: Array = []
	var m = p68_dot.get(id)
	if not (m is Dictionary):
		return out
	var now: = float(Time.get_ticks_msec())
	for g in (m as Dictionary).keys():
		if now - float(m[g]) <= P68_DOT_HOLD_MS:
			out.append(g)
		else:
			m.erase(g)
	if (m as Dictionary).is_empty():
		p68_dot.erase(id)
	return out




func p68_flush_before_switch() -> void :
	if _hotbar_save_at > 0.0:
		_hotbar_save_at = 0.0
		_hotbar_save()
	elif main != null and main.has_method("p24v_device_save"):
		main.p24v_device_save()
	_save_quick()
	var cw = windows.get("chat")
	if cw != null and cw.get("p68_log") is Array:
		Net.set_meta("p68_chat", (cw.p68_log as Array).duplicate(true))
	if main != null and main.get("hud") != null and main.hud.get("chat_lines") is Array:
		Net.set_meta("p68_hud_chat", (main.hud.chat_lines as Array).duplicate(true))
	var ss = load("res://scripts/settings_store.gd").instance
	if ss != null and is_instance_valid(ss) and ss.has_method("save_cfg"):
		ss.save_cfg()


const P76_MOD_NAME: = {"physDamagePct": "Physical damage", "magDamagePct": "Magical damage", "damagePct": "Damage", 
	"moveSpeedPct": "Movement speed", "speedPct": "Movement speed", "moveSpeed": "Movement speed", "attackSpeedPct": "Attack speed"}





func p78_sync_allowed() -> bool:
	if main == null or float(main.get("p78_manual_at")) <= 0.0:
		return false
	if macro != null and bool(macro.get("running")):
		return false
	return Time.get_ticks_msec() - float(main.p78_manual_at) < 3000.0


var p85_hide_top: = false
var _p85_mm_was: = true

func p85_hide_hud_top(on: bool) -> void :
	if on == p85_hide_top:
		return
	p85_hide_top = on
	if on:
		top.visible = false
		if minimap != null:
			_p85_mm_was = minimap.visible
			minimap.visible = false
	else:
		if minimap != null:
			minimap.visible = _p85_mm_was


var p106_jobs: Node = null
var p106_hud: Control = null

func p106_setup() -> void :
	if p106_jobs != null:
		return
	p106_jobs = load("res://scripts/jobs/job_client.gd").new()
	p106_jobs.name = "JobClient"
	add_child(p106_jobs)
	p106_hud = load("res://scripts/ui/jobs_hud.gd").new()
	add_child(p106_hud)
	move_child(p106_hud, 1)
	p_trade_setup()




func p164_balance_entry() -> Dictionary:
	if p309_hide_balance or main == null or not (main.get("self_info") is Dictionary):
		return {}
	for sb in self_buffs:
		if sb is Dictionary and str(sb.get("groupId", "")) == "ch_balance":
			return {}
	var der = main.self_info.get("derived")
	var bal = der.get("balance") if der is Dictionary else null
	if not (bal is Dictionary):
		return {}
	var pct: = func(k2: String) -> int: return int(round(float(bal.get(k2, 0))))
	return {"icon": load("res://scripts/ui/orig_skin.gd").tex("orig2/com_kindred_china"), "left_s": 0.0, "maintained": true, "premium": true, "info": true, 
		"gid": "p164_balance", "tip": {"name": "Balance", "lines": ["Physical Attack +%d%%" % pct.call("physAtkPct"), "Magic Attack +%d%%" % pct.call("magAtkPct"), 
		"Physical Defence +%d%%" % pct.call("physDefPct"), "Magic Defence +%d%%" % pct.call("magDefPct")]}}




var _p166: = {}

func p166_icon(b: Dictionary, devil_row: bool):
	if _p166.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/devil_buff_icons.json")) if FileAccess.file_exists("res://data/devil_buff_icons.json") else null
		_p166 = {"ids": {}, "codes": {}}
		for r in (j.get("buffs", []) if j is Dictionary else []):
			_p166.ids[int(r.skillId)] = str(r.icon)
			_p166.codes[str(r.code).to_lower()] = str(r.icon)
	var path: = ""
	for kk in ["skillId", "skill", "refSkillId"]:
		if b.get(kk) is float or b.get(kk) is int:
			path = str(_p166.ids.get(int(b.get(kk)), ""))
	if path == "":
		var g: = str(b.get("code", b.get("groupId", ""))).to_lower()
		for code in _p166.codes:
			if g != "" and (g == code or g.contains(str(code).trim_prefix("skill_mall_").trim_suffix("_01"))):
				path = str(_p166.codes[code])
		if path == "" and p173_is_ignore(b):
			path = str(_p166.ids.get(31152 if p173_msid(b) == 2 else 31151, ""))
	if path == "" and devil_row:
		var st: = int(devil.get("stage")) if devil != null and devil.get("stage") != null else 1
		path = str(_p166.ids.get([31142, 31142, 31143, 31144][clampi(st, 0, 3)], ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path)





func p173_is_ignore(b: Dictionary) -> bool:
	for kk in ["skillId", "skill", "refSkillId"]:
		if (b.get(kk) is float or b.get(kk) is int) and int(b.get(kk)) in [31151, 31152]:
			return true
	for kk in ["code", "groupId", "kind", "id", "name"]:
		if str(b.get(kk, "")).to_lower().contains("ignore"):
			return true
	return false

func p173_msid(b: Dictionary) -> int:
	if b.get("msid") is float or b.get("msid") is int:
		return int(b.msid)
	for kk in ["skillId", "skill", "refSkillId"]:
		if (b.get(kk) is float or b.get(kk) is int) and int(b.get(kk)) == 31152:
			return 2
	if devil != null and devil.get("ignore") is Dictionary and (devil.ignore.get("msid") is float or devil.ignore.get("msid") is int):
		return int(devil.ignore.msid)
	return 2 if str(b.get("code", b.get("groupId", ""))).ends_with("02") else 1

var _p173_logged: = {}

func p173_log_row(b: Dictionary) -> void :
	var g: = str(b.get("groupId", ""))
	if not _p173_logged.has(g):
		_p173_logged[g] = true
		print("JOBSRO p173 devil row ", JSON.stringify(b))



const P175_WIN: = {"exchange": "trade", "trade": "trade", "stall": "stall", "storage": "storage", "guildStorage": "storage", "shop": "shop"}

func p175_ui_close(d: Dictionary) -> void :
	var list: Array = d.get("windows") if d.get("windows") is Array else []
	var done: = {}
	for n in list:
		var id: = str(P175_WIN.get(str(n), ""))
		if id == "" or done.has(id):
			continue
		var w = windows.get(id)
		if w != null and is_instance_valid(w) and w.visible and w.has_method("close"):
			w.close()
			done[id] = true
	if str(d.get("reason", "")) == "in_combat" and not done.is_empty():
		var ET = load("res://scripts/ui/err_toast.gd")
		if ET.has_method("text_of") and has_method("toast"):
			toast(ET.text_of("ERR_BUSY", "err.busy.in_combat", {"who": "self"}), 2.5)


var _p182_names: = {}

func p182_skill_name(b: Dictionary) -> String:
	if _p182_names.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/devil_buff_icons.json")) if FileAccess.file_exists("res://data/devil_buff_icons.json") else null
		_p182_names = {"_": ""}
		for r in (j.get("buffs", []) if j is Dictionary else []):
			_p182_names[str(int(r.skillId))] = str(r.name)
			_p182_names[str(r.code).to_lower()] = str(r.name)
	for kk in ["skillId", "skill", "refSkillId"]:
		if (b.get(kk) is float or b.get(kk) is int) and _p182_names.has(str(int(b.get(kk)))):
			return str(_p182_names[str(int(b.get(kk)))])
	var code: = str(b.get("skillCode", b.get("code", ""))).to_lower()
	return str(_p182_names.get(code, "")) if code != "" else ""





func p185_entry(g: String, b: Dictionary, sn: float) -> Dictionary:
	var HdUi = load("res://scripts/ui/hd_ui.gd")
	var pc = premium_chip
	var st: Dictionary = pc.p185 if pc != null and pc.get("p185") is Dictionary else {}
	if g == "item:premium":
		var bf: Dictionary = st.get("buff") if st.get("buff") is Dictionary else {}
		var lines: Array = []
		if bf.get("damagePct") != null: lines.append("Phy. damage/mag. damage %d%% increase" % int(bf.damagePct))
		if bf.get("damageTakenPct") != null: lines.append("Phy. damage/mag. damage %d%% absorption" % absi(int(bf.damageTakenPct)))
		if bf.get("hitPct") != null: lines.append("Hit ratio %d%% increase" % int(bf.hitPct))
		if bf.get("parryPct") != null: lines.append("Parry ratio %d%% increase" % int(bf.parryPct))
		if bf.get("reinforceLuck") != null: lines.append("Enhance success rate %d%% increase" % int(bf.reinforceLuck))
		if bf.get("stoneLuck") != null: lines.append("Magic stone success rate %d%% increase" % int(bf.stoneLuck))
		var until: = float(st.get("until", b.get("expiresAt", 0))) if st.get("until", b.get("expiresAt")) != null else 0.0
		var left: = maxf(0.0, (until - sn) / 1000.0) if until > 0.0 else 0.0
		if left > 3600.0:
			left = ceilf(left / 60.0) * 60.0
		return {"icon": HdUi.icon("premium_buff"), "left_s": left, "maintained": left <= 0.0, "premium": true, "info": true, 
			"gid": g, "cancellable": false, "tip": {"name": "Premium", "lines": lines}}
	var gt: Dictionary = st.get("goldTime") if st.get("goldTime") is Dictionary else {}
	var ms: float = pc.gold_left_ms() if pc != null and pc.has_method("gold_left_ms") else float(gt.get("msLeftToday", 0))


	var new_rule: = gt.has("enabled")
	var enabled: = bool(gt.get("enabled")) if new_rule else not bool(gt.get("paused", b.get("paused", false)))
	var on: = enabled and ms > 0.0
	var s: = int(ms / 1000.0)
	var lines2: Array = ["EXP %d%% / SP %d%% increase" % [int(gt.get("expPct", 100)), int(gt.get("spPct", 100))], 
		"Time left today: %d:%02d:%02d" % [s / 3600, (s % 3600) / 60, s % 60]]
	if ms <= 0.0:
		lines2.append("Used up today")
	elif enabled:
		lines2.append("ON - the time runs while you are in the game" if new_rule else "ON - the time runs in battle")
	else:
		lines2.append("OFF - the time is stopped")
		if new_rule and int(gt.get("minOnMs", 0)) > 0:
			lines2.append("Each switch ON uses at least %d minute%s" % [maxi(1, int(gt.minOnMs) / 60000), "" if int(gt.minOnMs) <= 60000 else "s"])

	var p_rs: = (float(gt.get("dayResetsAt", 0)) - sn) / 1000.0 if gt.get("dayResetsAt") != null else 0.0
	if p_rs > 0.0:
		var p_at: = Time.get_datetime_dict_from_unix_time(int(float(gt.dayResetsAt) / 1000.0) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
		lines2.append("Renews at %02d:%02d (in %d h %02d min)" % [int(p_at.hour), int(p_at.minute), int(p_rs / 3600.0), int(fmod(p_rs, 3600.0) / 60.0)])
	var e: = {"icon": HdUi.icon("goldtime_on" if on else "goldtime_off"), "left_s": ms / 1000.0, "maintained": ms <= 0.0, "info": true, "no_left_line": true, 
		"gid": g, "cancellable": false, "tip": {"name": "Gold Time", "lines": lines2}, "badge": "ON" if on else "OFF"}
	if ms > 0.0:

		e["action"] = {"label": "Turn OFF" if enabled else "Turn ON", "msg": "premium.goldtime", "payload": {"action": "pause" if enabled else "start"}}
	return e




const P205_LINES: = [["physDmgPct", "Physical damage"], ["magDmgPct", "Magic damage"], ["physDefPct", "Physical defence"], 
	["magDefPct", "Magic defence"], ["maxHpPct", "Max HP"], ["physAtkPct", "Physical attack"], ["magAtkPct", "Magic attack"]]

func p205_balance(b: Dictionary) -> Dictionary:
	var m: Dictionary = b.get("mods") if b.get("mods") is Dictionary else {}
	var lines: Array = []
	for pr in P205_LINES:
		var v: = float(m.get(pr[0], 0)) if (m.get(pr[0]) is float or m.get(pr[0]) is int) else 0.0
		if v > 0.0:
			lines.append("%s +%s%%" % [pr[1], str(snappedf(v, 0.1)).trim_suffix(".0")])
	return {"icon": load("res://scripts/ui/orig_skin.gd").tex("orig2/com_kindred_china"), "left_s": 0.0, "maintained": true, "premium": true, "info": true, 
		"gid": "p164_balance", "cancellable": false, "tip": {"name": "Balance", "lines": lines}}





const P208_MOD_NAME: = {"str": "STR", "strAdd": "STR", "int": "INT", "intAdd": "INT", "maxHp": "Max HP", "maxHpAdd": "Max HP", 
	"maxMp": "Max MP", "maxMpAdd": "Max MP", "hp": "Max HP", "mp": "Max MP", "physDamagePct": "Physical damage", "magDamagePct": "Magical damage", 
	"damagePct": "Damage", "damageAbsorbPct": "Damage absorption", "absorbPct": "Damage absorption", "damageTakenPct": "Damage taken", 
	"moveSpeedPct": "Movement speed", "speedPct": "Movement speed", "parryPct": "Parry rate", "parry": "Parry rate", "evasionPct": "Parry rate", 
	"hitPct": "Hit rate", "hit": "Hit rate", "accuracyPct": "Hit rate", "physDmgPct": "Physical damage", "magDmgPct": "Magical damage"}
const P208_BALLOON_RX: = "balloon_([ab])_([a-z]+)_(dmg_up|dmg_abs|str|int)"

func p208_item_buff(b: Dictionary) -> bool:
	var g: = str(b.get("groupId", ""))
	if str(b.get("source", "")) == "devil" or g == "item:premium" or g == "item:premium_goldtime":
		return false
	return str(b.get("source", "")) == "item" or g.begins_with("item:") or b.get("itemId") != null or g.to_lower().contains("balloon")


func p208_item_id(b: Dictionary) -> String:
	if b.get("itemId") != null:
		return str(b.itemId)
	var g: = str(b.get("groupId", "")).to_lower()
	var m: = p_re_balloon().search(g)
	if m != null:
		return "item_mall_balloon_%s_%s_%s" % [m.get_string(1), m.get_string(2), m.get_string(3)]
	return g.trim_prefix("item:") if g.begins_with("item:") else ""

func p208_mod_lines(b: Dictionary) -> Array:
	var out: Array = []
	var m = b.get("mods")
	if not (m is Dictionary):
		return out
	for key in m:
		var v = m[key]
		if not (v is int or v is float) or float(v) == 0.0:
			continue
		var nm: = str(P208_MOD_NAME.get(str(key), str(key).capitalize().replace(" Pct", "")))
		var num: = str(snappedf(absf(float(v)), 0.1)).trim_suffix(".0")
		out.append("%s %s%s%s" % [nm, "+" if float(v) > 0.0 else "-", num, "%" if str(key).ends_with("Pct") else ""])
	return out

func p208_item_entry(b: Dictionary, icon, left: float, maint: bool) -> Dictionary:
	var g: = str(b.get("groupId", ""))
	var iid: = p208_item_id(b)
	var d: Dictionary = Db.def(iid) if iid != "" else {}
	if icon == null and not d.is_empty():
		icon = Db.icon_tex(iid)
	var nm: = str(b.get("name", "")) if b.get("name") != null else ""
	if nm == "":
		nm = str(d.get("name", "")) if not d.is_empty() else _p18p_buff_name(g)
	var cat: = str(d.get("balloonCat", "")) if not d.is_empty() else ""
	if cat == "":
		var m: = p_re_balloon().search(g.to_lower())
		cat = m.get_string(3) if m != null else ""
	return {"icon": icon if icon != null else _buff_icon(g), "left_s": left, "maintained": maint, "tip": {"name": nm, "lines": p208_mod_lines(b)}, 
		"gid": g, "cancellable": false, "item": true, "cat": cat}




func p208_balloon_active(cat: String) -> bool:
	if cat == "" or top == null:
		return false
	var stat_grp: = cat == "str" or cat == "int"
	for e in top.buffs:
		if e is Dictionary and bool(e.get("item", false)):
			var c: = str(e.get("cat", ""))
			if c == "":
				continue
			if c == cat or (c == "str" or c == "int") != stat_grp:
				return true
	return false




func p208_social_action(action: String, id: int) -> void :
	var e = main.ents.get(id) if main != null and main.get("ents") is Dictionary else null
	var nm: = str(e.get("ename")) if e != null and e.get("ename") != null else ""
	if nm == "":
		return
	match action:
		"whisper":
			open_window("chat", {"whisper": nm})
		"friend":
			Net.send("friend.add", {"name": nm})
			toast("Friend request: %s" % nm)
		"block":
			Net.send("block.add", {"name": nm})
			toast("%s has been blocked." % nm)
		"trace":
			var fo = load("res://scripts/follow.gd").instance
			if fo != null:
				if fo.active() and int(fo.target_id) == id:
					fo.stop("stopped")
				else:
					fo.start(id)
			if top != null:
				top.queue_redraw()


var p212_sbar: Control = null

func p212_short_bar_apply() -> void :
	if p212_sbar == null or not is_instance_valid(p212_sbar):
		p212_sbar = load("res://scripts/ui/short_bar.gd").new()
		p212_sbar.root = self
		p212_sbar.visible = false
		add_child(p212_sbar)
		move_child(p212_sbar, mini(1, get_child_count() - 1))
	p212_sbar.place()
	p212_sbar.set("_acc", 1.0)


var p214_toast_at: = -100000


var p281_test: = false


const P282_FREE: = ["mastery", "weapon_pick", "characteristic", "mastery_confirm", "devil_awaken"]





const P282Q_AT: = 5

func p282q_load(s) -> bool:
	if main == null or not (s is Dictionary):
		return false
	var hb = s.get("hotbar")
	var ex: Array = hb.get("extra", []) if hb is Dictionary and hb.get("extra") is Array else []
	var any: = false
	for i in 4:
		if P282Q_AT + i < ex.size() and ex[P282Q_AT + i] is Dictionary:
			any = true
	if not any:
		( func(): p282q_migrate(s)).call_deferred()
		return false
	for i in 4:
		var e = ex[P282Q_AT + i] if P282Q_AT + i < ex.size() else null
		main.quick_ids[i] = e if e is Dictionary else null
	return true


func p282q_migrate(s) -> void :
	if main == null or not FileAccess.file_exists(_quick_file(s)):
		return
	for q in main.quick_ids:
		if q != null:
			p282q_to_server()
			return

func p282q_to_server() -> void :
	if main == null:
		return
	var hb: Dictionary = main.hotbar if main.hotbar is Dictionary else {}
	var ex: Array = hb.get("extra", []) if hb.get("extra") is Array else []
	while ex.size() < 10:
		ex.append(null)
	for i in 4:
		var q = main.quick_ids[i] if i < main.quick_ids.size() else null
		if q is String:
			q = {"kind": "item", "itemDefId": q}
		ex[P282Q_AT + i] = q if q is Dictionary else null
	hb["extra"] = ex
	main.hotbar = hb
	_hotbar_save_at = Time.get_ticks_msec() + 1500.0


func p282_open_bag() -> void :
	if inventory != null and not inventory.visible:
		_toggle_inventory()


var _p282_hooked: = false
func p282_hook_hud() -> void :
	if _p282_hooked or main == null or main.get("hud") == null:
		return
	_p282_hooked = true
	main.hud.p282_page_long.connect( func(p: int):
		var w: = win("weapon_pick")
		if w != null and w.visible:
			w.close()
		open_window("weapon_pick", p))



func p282_raise(w: Node) -> void :
	if w == null or w.get_parent() != self:
		return
	move_child(w, -1)
	if get("_toast_lbl") != null:
		move_child(_toast_lbl, -1)

func p282_raise_at(pos: Vector2) -> void :
	var ws: Array = []
	if inventory != null and inventory.visible:
		ws.append(inventory)
	for id in P282_FREE:
		var w = windows.get(id)
		if w != null and w.visible:
			ws.append(w)
	ws.sort_custom( func(a, b): return a.get_index() > b.get_index())
	for w in ws:
		var hit: bool = w.panel.get_global_rect().has_point(pos) if w == inventory else w.covers(pos)
		if hit:
			if w.get_index() < get_child_count() - 2:
				p282_raise.call_deferred(w)
			return



const p309_hide_balance: = true






var p310_raw: = {}

func p310_target_icons(id: int, groups: Array, has_prem: = true) -> Array:
	var rows: Array = self_buffs if main != null and id == int(main.self_id) else (p310_raw.get(id, []) as Array)
	var by: = {}
	for b in rows:
		if b is Dictionary:
			by[str(b.get("groupId", ""))] = b
	var out: Array = []
	var sn: float = Net.server_now()
	for g0 in groups:
		var g: = str(g0)
		if g == "item:premium_goldtime" or g == "ch_balance" or (g == "item:premium" and has_prem):
			continue
		var b: Dictionary = by.get(g, {"groupId": g})
		if g == "item:premium":
			var p310_pi = load("res://scripts/ui/hd_ui.gd").icon("premium_buff")
			if p310_pi is Texture2D:
				out.append([p310_pi, false])
			continue
		var ic = null
		if str(b.get("source", "")) == "devil":
			ic = p166_icon(b, true)
			if ic == null and main != null and id == int(main.self_id):
				ic = _p19m_devil(b, sn).get("icon")
		elif p208_item_buff(b):
			ic = p208_item_entry(b, p166_icon(b, false), 0.0, true).get("icon")
		else:
			ic = p166_icon(b, false)
			if ic == null:
				ic = _buff_icon(g)
		if ic is Texture2D:
			out.append([ic, str(_skillg.get(g, {}).get("kind", "")) in P27_BAD_KINDS])
	return out



signal p288_changed
var p288_gift: = -1

func p288_set(n: int) -> void :
	if n == p288_gift:
		return
	p288_gift = n
	p288_changed.emit()

func p288_frame(t: String, d: Dictionary) -> void :
	if t == "zone.init" and d.get("self") is Dictionary and d.self.get("giftSilk") != null:
		p288_set(int(d.self.giftSilk))
	elif t == "giftsilk.balance" and d.get("giftSilk") != null:
		p288_set(int(d.giftSilk))





const P401_TEXT: = "You cannot change channel while dead."
var p401_blocked: = 0

func p401_dead_block() -> bool:
	var se = main.get("self_ent") if main != null else null
	if se == null or not is_instance_valid(se) or not bool(se.get("dead")):
		return false
	p401_blocked += 1
	if is_inside_tree():
		toast(P401_TEXT)
	return true


var p_pre_q: Array = []

func p_precreate_next() -> void :
	while not p_pre_q.is_empty():
		await get_tree().process_frame
		if not is_inside_tree() or p_pre_q.is_empty():
			return
		var pm = get_tree().current_scene
		if pm != null and pm.get("_entering") != true and pm.get("online") != true:
			continue
		var id = p_pre_q.pop_front()
		var t0: = Time.get_ticks_msec()
		win(id)
		print("JOBSRO BOOTSTEP ui: window %s %d ms (after the boot)" % [id, Time.get_ticks_msec() - t0])

func p_precreate_all() -> void :
	while not p_pre_q.is_empty():
		win(p_pre_q.pop_front())


var p_rx_balloon: RegEx = null

func p_re_balloon() -> RegEx:
	if p_rx_balloon == null:
		p_rx_balloon = RegEx.create_from_string(P208_BALLOON_RX)
	return p_rx_balloon


func p_pcbar_drop(idx: int, e: Dictionary) -> bool:
	var bar = load("res://scripts/hud.gd").get("pcx_bar")
	if bar == null or not is_instance_valid(bar):
		return false
	if str(e.get("kind", "")) == "item" and inventory != null and str(inventory.get("p24v_last_uid")) != "":
		e["uid"] = str(inventory.p24v_last_uid)
	bar.drop(idx - 200, e)
	return true






const P_NO_GEAR_TEXT: = "Use F1-F4 for weapons"

func p_is_gear_entry(e) -> bool:
	return e is Dictionary and str(e.get("kind", "")) == "item" and Db.is_equippable(Db.def(str(e.get("itemDefId", ""))))

func p_gear_purge() -> void :
	if main == null:
		return
	var hb: Dictionary = main.hotbar if main.hotbar is Dictionary else {}
	var n: = 0
	var pages = hb.get("pages")
	if pages is Array:
		for pi in (pages as Array).size():
			if pages[pi] is Array:
				for si in (pages[pi] as Array).size():
					if p_is_gear_entry(pages[pi][si]):
						print("JOBSRO nogear dropped F%d slot %d: %s" % [pi + 1, si + 1, JSON.stringify(pages[pi][si])])
						pages[pi][si] = null
						n += 1
	var ex = hb.get("extra")
	if ex is Array:
		for i in (ex as Array).size():
			if p_is_gear_entry(ex[i]):
				print("JOBSRO nogear dropped extra %d: %s" % [i, JSON.stringify(ex[i])])
				ex[i] = null
				n += 1
	var qn: = 0
	for i in main.quick_ids.size():
		if p_is_gear_entry(main.quick_ids[i]):
			print("JOBSRO nogear dropped quick %d: %s" % [i, JSON.stringify(main.quick_ids[i])])
			main.quick_ids[i] = null
			qn += 1
	if n > 0:
		main.hotbar = hb
		_hotbar_save_at = Time.get_ticks_msec() + 1500.0
	if qn > 0:
		_save_quick()
	if n + qn > 0:
		main._refresh_slots()





var p_trade: Node = null
var p_trade_hud: Control = null

func p_trade_setup() -> void :
	if p_trade != null:
		return
	p_trade = load("res://scripts/trade/trade_client.gd").new()
	p_trade.name = "TradeClient"
	add_child(p_trade)
	p_trade_hud = load("res://scripts/ui/trade_hud.gd").new()
	p_trade_hud.set("top", top)
	add_child(p_trade_hud)
	move_child(p_trade_hud, 1)
	p_trade_hud.bind(p_trade)


func p_job_mode_on() -> bool:
	var jc = load("res://scripts/jobs/job_client.gd").instance
	return jc != null and jc.has_method("has_job") and jc.has_job() and bool(jc.job.get("active", false))




func p_cos_window(e) -> String:
	var mk: = str(e.get("model_key")).to_upper()
	var kd: = str(e.get("kind"))
	if mk.begins_with("COS_T_") or mk.begins_with("TRADE_COS") or kd in ["transport", "horse", "mount", "cos"]:
		return "transport"
	if kd in ["pet", "growth_pet"]:
		return "pet"
	return ""


func p_cos_name(n: String) -> String:
	var i: = n.find(" (")
	if i > 0 and n.ends_with(")"):
		return n.substr(0, i)
	var j: = n.find(" [")
	if j > 0 and n.ends_with("]"):
		return n.substr(0, j)
	return n




func p_toast_y() -> void :
	var vs: = get_viewport().get_visible_rect().size
	var y: = vs.y * 0.3
	var nb: float = load("res://scripts/ui/orig_notice.gd").bands_bottom()
	if nb > 0.0:
		y = maxf(y, nb + 4.0 * top.k)
	if absf(_toast_lbl.position.y - y) > 0.5:
		_toast_lbl.position.y = y
