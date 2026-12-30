extends "res://scripts/ui/party_kit.gd"














const ROW_H: = 44.0
const ROW_GAP: = 4.0
const BTN_H: = 32.0
const LIST_W: = 190.0
const CTF_PATH: = "res://scripts/event_ctf.gd"

var view: = "list"
var npc_id: = ""
var sel: = ""
var _hooked: = false

func _ready() -> void :
	super._ready()
	modal = false
	make_list()

func ctf():
	return load(CTF_PATH).instance

func S():
	return load(CTF_PATH)

func T(id: String, args: Array = []) -> String:
	return S().text(id, args)


func open(arg = null) -> void :
	var c = ctf()
	if c != null and not _hooked:
		c.changed.connect(_on_changed)
		_hooked = true
	view = "list"
	npc_id = ""
	if arg is Dictionary:
		view = str(arg.get("view", "list"))
		npc_id = str(arg.get("npcId", ""))
	if view == "result" and (c == null or c.result.is_empty()):
		view = "list"
	if view == "sook":
		sel = str(S().data().get("sook", {}).get("eventId", "sook_ctf"))
		if c != null:
			c.gift = {}
	if c != null and view != "result":
		c.request_list()
	if visible:
		_relayout()
		return
	visible = true
	disarm_all()
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	p_ev_free()
	_p21e_sync()
	_down = ""
	_want_tick(false)
	closed.emit()

func covers(pos: Vector2) -> bool:
	return visible and _win.has_point(pos)

func hides_hud() -> Array:
	return ["chat"]


func overlay_covers(pos: Vector2) -> bool:
	var c = ctf()
	return c != null and c.hud != null and c.hud.covers_touch(pos)

func _on_changed(what: String) -> void :
	if visible:
		if what == "result" and view != "result":
			view = "result"
		_relayout()


func _events() -> Array:
	var c = ctf()
	var ev: Array = (c.events if c != null else []).duplicate()
	var p413_srv: = ev.duplicate()
	ev = ev.filter( func(e): return not (e is Dictionary and (bool(e.get("hidden", false)) or e.get("enabled", true) == false)))
	ev = ev.filter( func(e): return not (e is Dictionary and (str(e.get("type", "")) == "zealot" or str(e.get("id", "")) == "zealot_hideout")))
	if view == "list":
		var at: = ev.size()
		for i in ev.size():
			if ev[i] is Dictionary and str(ev[i].get("type", "")) == "survival":
				at = i + 1
		ev.insert(at, P21E_PAGE)
		if p413_listed(p413_srv, ["pvp_mode", "pvp"]):
			ev.insert(at + 1, P22G_PAGE)
		if p413_listed(p413_srv, ["zealot", "zealot_hideout", "job_unique"]):
			ev.insert(at + 1 + int(p413_listed(p413_srv, ["pvp_mode", "pvp"])), P143_PAGE)
	if view == "list":
		ev = p_arena_rows(ev)
		ev = p_ev_sorted(ev)
	if ev.is_empty() and view == "sook":

		var sid: = str(S().data().get("sook", {}).get("eventId", "sook_ctf"))
		return [{"id": sid, "type": "sook_ctf", "name": "", "enabled": true, "state": "idle", "starts_at": 0.0, "next_at": 0.0, 
			"count": 0, "me": false, "min_level": 0, "max_level": 0, "max_players": 0, "fee_type": "", "fee_amount": 0, 
			"premium_only": false, "party": "", "arena": "", "match_sec": 0, "captures_to_win": 0}]
	return ev

func _selected() -> Dictionary:
	var ev: = _events()
	if ev.is_empty():
		return {}
	for e in ev:
		if str(e.id) == sel:
			return e
	sel = str(ev[0].id)
	return ev[0]

func _name(e: Dictionary) -> String:
	if str(e.get("name", "")) != "":
		return str(e.name)
	return str(S().type_name(str(e.get("type", ""))))

func _left_ms(at: float) -> float:
	var c = ctf()
	return at - (c.now_ms() if c != null else Time.get_unix_time_from_system() * 1000.0)

func _in_this_match(e: Dictionary) -> bool:
	var c = ctf()
	return c != null and c.in_match and str(c.game.get("event_id", "")) == str(e.get("id", ""))


func _state_line(e: Dictionary) -> String:
	if str(e.get("type", "")) == "unique_status":
		return _p21e_state_line()
	if str(e.get("type", "")) == "pvp_mode":
		return _p22g_state_line()
	if str(e.get("type", "")) == "job_unique":
		return p143_state_line()
	if _in_this_match(e):
		return "You are in the match"
	if not bool(e.get("enabled", true)):
		return "Disabled"
	var st: = str(e.get("state", ""))
	match st:
		"registration":
			var left: = _left_ms(float(e.get("starts_at", 0.0))) if float(e.get("starts_at", 0.0)) > 0.0 else -1.0
			var s: = "Registered" if bool(e.get("me", false)) else "Registration open"
			return s + ((" · starts in " + _fmt(left)) if left > 0.0 else "")
		"running":
			return "Match in progress"
		_:
			var nx: = float(e.get("next_at", 0.0))
			if nx > 0.0 and _left_ms(nx) > 0.0:
				return "Next in " + _fmt(_left_ms(nx))
			return "Not running"

static func _fmt(ms: float) -> String:
	var s: = maxi(0, int(ceil(ms / 1000.0)))
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]

static func _num(n: int) -> String:
	var s: = str(absi(n))
	var out: = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

func _level_ok(e: Dictionary) -> bool:
	var c = ctf()
	var lv: int = c.self_level() if c != null else 0
	if lv <= 0:
		return true
	var lo: = int(e.get("min_level", 0))
	var hi: = int(e.get("max_level", 0))
	return (lo <= 0 or lv >= lo) and (hi <= 0 or lv <= hi)

func _is_sook(e: Dictionary) -> bool:
	return str(e.get("type", "")) == "sook_ctf"


func _size() -> Vector2:
	return Vector2(minf(620.0, _css.x - 8.0), clampf(_css.y - 16.0, 240.0, 330.0))

func _body_top() -> float:
	return 76.0 if view == "sook" else (P_EV_TOP if view == "list" else 56.0)

func _footer_top() -> float:
	return H - 12.0 - BTN_H

func _layout() -> void :
	if view == "result":
		list.visible = false
		content_h = 0.0
		list_rect = Rect2(12, 56, 10, 10)
	else:
		list.visible = visible
		var top: = _body_top()
		list_rect = Rect2(12, top, LIST_W, maxf(ROW_H, p_ev_list_bottom() - top))
		var n: = _events().size()
		content_h = maxf(40.0, n * ROW_H + maxi(0, n - 1) * ROW_GAP)
	_want_tick(_needs_tick(), 1.0)

func _needs_tick() -> bool:
	if not visible:
		return false
	if str(_selected().get("type", "")) == "unique_status":
		return true
	_p22g_hook()
	if view == "result":
		return true
	var jc4 = _p143_jc()
	if jc4 != null and jc4.has_method("next_start_ms") and not p143_open() and jc4.next_start_ms("zealot") > 0.0:
		for e4 in _events():
			if str(e4.get("type", "")) == "job_unique":
				return true
	for e in _events():
		for k2 in ["starts_at", "next_at"]:
			if float(e.get(k2, 0.0)) > 0.0 and _left_ms(float(e.get(k2))) > -1000.0:
				return true
	return false

func _on_tick() -> void :
	if not visible:
		_want_tick(false)
		return
	redraw()
	_want_tick(_needs_tick(), 1.0)


func _draw_window() -> void :
	match view:
		"result":
			var c = ctf()
			chrome(_name({"type": str(c.result.get("type", "")) if c != null else ""}) if c != null and str(c.result.get("type", "")) != "" else "Event")
			_draw_result()
			return
		"sook":
			chrome(T("SN_NPC_CH_EVENT_KISAENG1"))
			txt(Vector2(20, 66), fit(T("SN_NPC_CH_EVENT_KISAENG1_BS"), 12.0, 400, W - 40.0), 12.0, UiTheme.TEXT_DIM)
		_:
			chrome("Events")
	if not p_ev_new(_selected()):
		hline(12, _footer_top() - 6.0, W - 24)
	var c2 = ctf()
	if _events().is_empty():
		var msg: = "The event server is offline." if c2 != null and c2.offline else "Loading…"
		txt(Vector2(12, _body_top() + 30.0), msg, 12.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, W - 24.0)
		return
	_draw_details()
	_draw_footer()

func _draw_list() -> void :
	var ev: = _events()
	var cur: = _selected()
	for i in ev.size():
		var e: Dictionary = ev[i]
		var y: = list_rect.position.y + i * (ROW_H + ROW_GAP)
		var on: = str(e.id) == str(cur.get("id", ""))
		var rr: = Rect2(list_rect.position.x, y, list_rect.size.x - 8.0, ROW_H)
		if view == "list":
			p_ev_row(rr, e, on)
			hit_add(rr, "ev:" + str(e.id))
			continue
		if not p153_bar(rr, on):
			box(rr, 5.0, Color(1, 1, 1, 0.1 if on else 0.035), Color(1, 1, 1, 0.55 if on else 0.14))
		txt(Vector2(rr.position.x + 8.0, y + 18.0), fit(_name(e), 12.0, 700, rr.size.x - 16.0), 12.0, UiTheme.TEXT, 700)
		txt(Vector2(rr.position.x + 8.0, y + 35.0), fit(_state_line(e), 10.0, 400, rr.size.x - 16.0), 10.0, 
			UiTheme.TEXT if bool(e.get("me", false)) or _in_this_match(e) else UiTheme.TEXT_DIM)
		hit_add(rr, "ev:" + str(e.id))

func _draw_details() -> void :
	var e: = _selected()
	if not p_ev_new(e) and not (str(e.get("type", "")) in ["job_unique", "unique_status"]):
		p_ev_free()
	if str(e.get("type", "")) != "unique_status":
		p_ub_free()
	_p21e_sync()
	if str(e.get("type", "")) == "unique_status":
		_p21e_draw_page()
		return
	if str(e.get("type", "")) == "pvp_mode":
		_p22g_draw_page()
		return
	if str(e.get("type", "")) == "job_unique":
		p143_draw_page()
		return
	if p_ev_new(e):
		p_ev_panel(e)
		return
	var c = ctf()
	var x: = 12.0 + LIST_W + 10.0
	var w: = W - x - 12.0
	var y: = _body_top()
	var bottom: = _footer_top() - 12.0
	box(Rect2(x, y, w, bottom + 2.0 - y), 6.0, Color(1, 1, 1, 0.025), Color(1, 1, 1, 0.12))
	x += 10.0
	w -= 20.0
	y += 20.0
	txt(Vector2(x, y), fit(_name(e), 14.0, 700, w), 14.0, UiTheme.TEXT, 700)
	y += 18.0
	txt(Vector2(x, y), fit(_state_line(e), 11.0, 400, w), 11.0, UiTheme.TEXT_DIM)
	y += 16.0

	var facts: Array = []
	var cnt: = int(e.get("count", 0))
	var mx: = int(e.get("max_players", 0))
	if cnt > 0 or mx > 0:
		facts.append("Registered %d" % cnt)
	var lo: = int(e.get("min_level", 0))
	var hi: = int(e.get("max_level", 0))
	if lo > 0 or hi > 0:
		facts.append("Level %d–%d" % [lo, hi] if hi > 0 else "Level %d+" % lo)
	if int(e.get("fee_amount", 0)) > 0:
		facts.append("Fee %s %s" % [_num(int(e.fee_amount)), str(e.get("fee_type", "gold"))])
	if int(e.get("match_sec", 0)) > 0:
		facts.append("%d min" % int(int(e.match_sec) / 60))
	if int(e.get("captures_to_win", 0)) > 0 and not p_gb_row(e):
		facts.append("First to %d" % int(e.captures_to_win))
	if bool(e.get("premium_only", false)):
		facts.append("Premium only")
	if str(e.get("party", "")) != "" and not p_gb_row(e):
		facts.append("Parties allowed" if str(e.party) == "allowed" else "Solo")
	for ln in wrap_text(" · ".join(PackedStringArray(facts.map( func(f): return str(f)))), 10.5, 400, w, 2):
		txt(Vector2(x, y), ln, 10.5, UiTheme.TEXT_DIM)
		y += 14.0
	var p413_room: = p413_room_line(e)
	if p413_room != "":
		txt(Vector2(x, y + 2.0), fit(p413_room, 11.0, 700, w), 11.0, Color8(255, 217, 83), 700)
		y += 16.0
	if bool(e.get("me", false)):
		txt(Vector2(x, y + 2.0), fit(T("UIIT_MSG_FLAGWAR_GAME_JOIN_SUCCES"), 11.0, 700, w), 11.0, UiTheme.TEXT, 700)
		y += 16.0
	y += 6.0

	var lines: Array = []
	if view == "sook" and c != null and not c.gift.is_empty():
		if bool(c.gift.get("ok", false)):
			lines.append(T("SN_TALK_QEV_CH_EVENT_KISAENG_070919_C"))
		elif str(c.gift.get("error", "")) != "":
			lines.append(str(S().error_text(str(c.gift.error), {"need": c.gift.get("need"), "have": c.gift.get("have")})))
	elif _is_sook(e):

		var notice: = T("SN_NOTICE_EVENT_KISAENG_070919").split("\n", false)
		for i in range(1, mini(notice.size(), 4)):
			lines.append(str(notice[i]))
		lines.append(T("UIIT_MSG_FLAGWAR_GAME_JOIN_LEVEL_ERORR").get_slice("(", 1).trim_suffix(")"))
	for ln2 in lines:
		for wl in wrap_text(ln2, 10.5, 400, w, 4):
			if y + 13.0 > bottom:
				return
			txt(Vector2(x, y), wl, 10.5, UiTheme.TEXT_DIM)
			y += 14.0
		y += 2.0

func _draw_footer() -> void :
	var e: = _selected()
	var fy: = p_ev_btn_y(e)
	if str(e.get("type", "")) in ["unique_status", "pvp_mode", "job_unique"]:
		return
	var c = ctf()
	var x: = p_ev_btn_right(e)
	if _in_this_match(e):
		var ll: = "Leave the match"
		var bw0: = tw(ll, 12.0, 700) + 24.0
		x -= bw0
		confirm_button(Rect2(x, fy, bw0, BTN_H), "leave", ll, "Leave? (no reward)", "danger")
		if p_gb_row(e) and p_gb_can_enter(e):
			button(Rect2(x - 8.0 - 110.0, fy, 110.0, BTN_H), "gb:enter", "Enter room", "primary")
		return
	var sook: = _is_sook(e)
	if bool(e.get("me", false)):
		var lbl: = T("UIIT_MSG_FLAGWAR_GAME_JOIN_REQ_CANCEL") if sook else ("Cancel queue" if p_is_arena(e) else "Cancel registration")
		var bw: = minf(tw(lbl, 12.0, 700) + 24.0, W * 0.6)
		x -= bw
		confirm_button(Rect2(x, fy, bw, BTN_H), "cancel", lbl, "Cancel?", "danger")
		x -= 8.0
	else:
		var lbl2: = T("UIIT_MSG_FLAGWAR_GAME_JOIN_REQ") if sook else ("Start queue" if p_is_arena(e) else "Register")
		var bw2: = minf(tw(lbl2, 12.0, 700) + 24.0, W * 0.6)
		x -= bw2
		var can: = str(e.get("state", "")) == "registration" and bool(e.get("enabled", true)) and _level_ok(e)
		if p_is_arena(e):
			can = bool(e.get("enabled", true)) and str(e.get("state", "")) != "closed"
		button(Rect2(x, fy, bw2, BTN_H), "register", lbl2, "primary", not can)
		x -= 8.0
	if p_gb_row(e) and p_gb_can_enter(e):
		x -= 110.0
		button(Rect2(x, fy, 110.0, BTN_H), "gb:enter", "Enter room", "primary")
		x -= 8.0
	if view == "sook":
		var n: int = c.ticket_count() if c != null else 0
		var need: = int(S().data().get("tickets", {}).get("giftCount", 10))
		var glbl: = T("SN_TALK_QEV_CH_EVENT_KISAENG_070919_B")
		var gw: = minf(tw(glbl, 12.0, 700) + 24.0, x - 12.0 - 64.0)
		if gw > 80.0:
			x -= gw
			button(Rect2(x, fy, gw, BTN_H), "gift", glbl)
			var tex: = _ticket_tex()
			var tx: = 14.0
			if tex != null:
				_ci.draw_texture_rect(tex, _rc(Rect2(tx, fy + 6.0, 20.0, 20.0)), false)
				tx += 24.0
			txt(Vector2(tx, UiTheme.baseline(fy, BTN_H, 11.0)), "%d/%d" % [n, need], 11.0, UiTheme.TEXT if n >= need else UiTheme.TEXT_DIM, 700)

func _ticket_tex() -> Texture2D:
	var tk: Dictionary = S().data().get("tickets", {})
	var p: = str(tk.get("icons", {}).get(str(tk.get("ticket", "sook_ticket")), ""))
	return load(p) if p != "" and ResourceLoader.exists(p) else null

func _item_row(rx: float, ry: float, iid: String, qty: int) -> void :
	var Db = load("res://scripts/ui/item_db.gd")
	var d: Dictionary = S().data()
	var tk: Dictionary = d.get("tickets", {})
	var tex: Texture2D = null
	var nm: = str(Db.def(iid).get("name", ""))
	var ip: = str(tk.get("icons", {}).get(iid, ""))
	if ip != "" and ResourceLoader.exists(ip):
		tex = load(ip)
		if nm == "":
			nm = T("SN_ITEM_ETC_E070919_TROPHY") if iid == str(tk.get("ticket", "")) else T("SN_ITEM_ETC_E070919_TICKET")
	else:
		tex = Db.icon_tex(iid)
	if nm == "" and d.get("items", {}).has(iid):
		nm = str(d.items[iid].get("name", iid))
	if nm == "":
		nm = iid
	box(Rect2(rx, ry, 26, 26), 4.0, Color(0, 0, 0, 0.4), Color(1, 1, 1, 0.25))
	if tex != null:
		_ci.draw_texture_rect(plain_tex(tex), _rc(Rect2(rx + 1, ry + 1, 24, 24)), false)
	txt(Vector2(rx + 32.0, ry + 17.0), fit("%s ×%d" % [nm, qty], 11.0, 400, 132.0), 11.0, UiTheme.TEXT)

func _draw_result() -> void :
	var c = ctf()
	var r: Dictionary = c.result if c != null else {}
	var y: = 70.0
	var you: = str(r.get("you", ""))
	var head: String = {"win": "Victory", "loss": "Defeat", "draw": "Draw", "left": "Left", "cancelled": "Cancelled", "eliminated": "Eliminated"}.get(you, "")
	if head != "":
		txt(Vector2(12, y + 8.0), head, 20.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, W - 24.0)
		y += 28.0
	var line: = ""
	if you == "eliminated":
		line = str(S().event_text("eliminated", [str(r.get("rank", "?"))]))
	elif you in ["win", "loss", "draw", "cancelled", "left"]:
		line = str(S().event_text(you))
	if str(r.get("type", "")) in S().P_SCORE_TYPES and you in ["win", "loss", "draw"]:
		var p_coins: = false
		for it in r.get("items", []):
			p_coins = p_coins or str(it.get("item_id", "")) == "arena_coin"
		line = ("Gold has been added. " if int(r.get("gold", 0)) > 0 else "") + ("Arena Coins have been sent to your chest." if p_coins else "")
	for ln in wrap_text(line, 12.0, 400, W - 48.0, 3):
		txt(Vector2(24, y), ln, 12.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, W - 48.0)
		y += 16.0
	y += 6.0
	var cx: = W * 0.5
	if not (str(r.get("type", "")) in ["survival", "guild_survival"]):
		var cols: Dictionary = S().data().get("teamColors", {})
		var sc: Dictionary = r.get("scores", {})
		var p_sc: bool = str(r.get("type", "")) in S().P_SCORE_TYPES
		var lt: = "blue" if p_sc else "red"
		var rt: = "red" if p_sc else "blue"
		var tn: = {"red": "TIGER" if p_sc else "RED", "blue": "DRAGON" if p_sc else "BLUE"}
		txt(Vector2(cx - 120.0, y + 14.0), str(tn[lt]), 12.0, Color(str(cols.get(lt, "#ff6a5c" if lt == "red" else "#6aa8ff"))), 700, HORIZONTAL_ALIGNMENT_RIGHT, 70.0)
		txt(Vector2(cx - 44.0, y + 16.0), "%d : %d" % [int(sc.get(lt, 0)), int(sc.get(rt, 0))], 18.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, 88.0)
		txt(Vector2(cx + 50.0, y + 14.0), str(tn[rt]), 12.0, Color(str(cols.get(rt, "#6aa8ff" if rt == "blue" else "#ff6a5c"))), 700, HORIZONTAL_ALIGNMENT_LEFT, 70.0)
		y += 26.0
	elif r.get("rank") != null:
		txt(Vector2(12, y + 14.0), ("Guild rank %s" if bool(r.get("guild_mode", false)) else "Rank %s") % str(r.rank), 14.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, W - 24.0)
		y += 22.0
	var st: Dictionary = r.get("stats", {})
	txt(Vector2(12, y + 10.0), ("Kills %d · Deaths %d" % [int(st.get("kills", 0)), int(st.get("deaths", 0))]) if str(r.get("type", "")) in S().P_SCORE_TYPES
		else "Kills %d · Deaths %d · Captures %d" % [int(st.get("kills", 0)), int(st.get("deaths", 0)), int(st.get("captures", 0))], 
		11.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, W - 24.0)
	y += 18.0
	var items: Array = r.get("items", [])
	var extra: Array = []
	if int(r.get("gold", 0)) > 0:
		extra.append("%s gold" % _num(int(r.gold)))
	if int(r.get("silk", 0)) > 0:
		extra.append("%s silk" % _num(int(r.silk)))
	if int(r.get("gift_silk", 0)) > 0:
		extra.append("%s Gift Silk" % _num(int(r.gift_silk)))
	if r.get("refund") != null:
		extra.append("Entry fee refunded")
	if bool(r.get("to_chest", false)) and ( not items.is_empty() or int(r.get("gold", 0)) > 0 or int(r.get("silk", 0)) > 0):
		extra.append("The reward has been sent to your chest.")
	if not items.is_empty() or not extra.is_empty():
		hline(24, y, W - 48)
		y += 8.0
		var per_row: = maxi(1, int((W - 48.0) / 170.0))
		for i in items.size():
			var ry: = y + (i / per_row) * 30.0
			if ry + 26.0 > _footer_top() - 10.0:
				break
			_item_row(24.0 + (i % per_row) * 170.0, ry, str(items[i].get("item_id", "")), int(items[i].get("qty", 1)))
		y += ceil(items.size() / float(per_row)) * 30.0
		if not extra.is_empty() and y + 14.0 < _footer_top() - 8.0:
			txt(Vector2(24, y + 12.0), " · ".join(PackedStringArray(extra)), 11.0, UiTheme.TEXT, 400)
	var fy: = _footer_top()
	hline(12, fy - 6.0, W - 24)
	var left: = float(r.get("home_at", 0.0)) - Time.get_ticks_msec()
	txt(Vector2(14, UiTheme.baseline(fy, BTN_H, 11.0)), ("Returning to your channel in " + _fmt(left)) if left > 0.0 else "Returning to your channel…", 11.0, UiTheme.TEXT_DIM)
	button(Rect2(W - 12.0 - 110.0, fy, 110.0, BTN_H), "close", "Close", "primary")


func _on_tap(id: String) -> void :
	var c = ctf()
	match id:
		"close":
			close()
			return
		"register":
			if p_is_arena(_selected()) and p_arena_win() != null:
				p_arena_win().on_button("start")
				queue_redraw()
				return
			if c != null:
				c.register(str(_selected().get("id", "")), false)
			return
		"x:register":
			var e2: = _selected()
			if not _level_ok(e2):
				_toast(str(S().error_text("err.event.level")))
			else:
				_toast(str(S().error_text("err.event.closed")))
			return
		"cancel":
			if p_is_arena(_selected()) and p_arena_win() != null:
				if confirm_tap(id):
					p_arena_win().on_button("cancel")
					queue_redraw()
				return
			if confirm_tap(id) and c != null:
				c.register(str(_selected().get("id", "")), true)
			return
		"leave":
			if confirm_tap(id) and c != null:
				c.leave_match()
			return
		"gift":
			if c != null:
				c.ask_gift(str(_selected().get("id", S().data().get("sook", {}).get("eventId", "sook_ctf"))))
			return
	if id.begins_with("pvp:"):
		_p22g_tap(id.substr(4))
	elif id == "p143:tp":
		p143_teleport()
		return
	elif id == "gb:enter":
		p_gb_enter()
		return
	if id.begins_with("tab:") and str(_selected().get("type", "")) == "unique_status":
		p_ut = id.substr(4)
		p_u_scroll = 0.0
		redraw()
		return
	if id.begins_with("ugo:"):
		Net.send("unique.goActivity", {})
		return
	if id.begins_with("ev:"):
		sel = id.substr(3)
		_p21e_sync()
		_layout()
		redraw()

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()






const P21E_PAGE: = {"id": "unique_status", "type": "unique_status", "name": "Unique Event", "enabled": true, "state": "", 
	"starts_at": 0.0, "next_at": 0.0, "count": 0, "me": false}
static var p21e_status: = {}
static var p21e_offset: = 0.0
var _p21e_open: = false

func on_frame(t: String, d) -> void :
	if t == "zone.init" and _p21e_open:
		return
	if t != "unique.status" or not (d is Dictionary):
		return
	p21e_status = d
	if d.get("serverNow") != null:
		p21e_offset = float(d.serverNow) - Time.get_unix_time_from_system() * 1000.0
	if visible:
		redraw()

func _p21e_sync() -> void :
	var want: bool = visible and view == "list" and str(_selected().get("type", "")) == "unique_status"
	if want == _p21e_open:
		return
	_p21e_open = want
	load("res://scripts/ui/unique_marks.gd").hold("panel", want)

func _p21e_state_line() -> String:
	var u: Array = p21e_status.get("uniques", []) if p21e_status.get("uniques") is Array else []
	if u.is_empty():
		return "Uniques - alive / respawn"
	var alive: = u.filter( func(x): return x is Dictionary and bool(x.get("alive", false))).size()
	return "%d alive · %d dead" % [alive, u.size() - alive]

func _p21e_draw_page() -> void :
	var x: = 12.0 + LIST_W + 10.0
	var w: = W - x - 12.0
	var y: = maxf(_body_top(), 56.0)
	var bottom: = H - 12.0
	box(Rect2(x, y, w, bottom - y), 6.0, Color(1, 1, 1, 0.025), Color(1, 1, 1, 0.12))
	var p_ub_h: = p_ub_header(Rect2(x, y, w, bottom - y))
	x += 10.0
	w -= 20.0
	y += 20.0
	if p_ub_h > 0.0:
		y += p_ub_h - 30.0
	else:
		txt(Vector2(x, y), "Unique Event", 14.0, UiTheme.TEXT, 700)
	y += 8.0
	var u: Array = p21e_status.get("uniques", []) if p21e_status.get("uniques") is Array else []
	p_ut_draw(u)
	u = p_ut_rows(u)
	if u.is_empty():
		txt(Vector2(x, y + 22.0), "Loading…" if p21e_status.is_empty() else "No uniques.", 11.0, UiTheme.TEXT_DIM)
		return
	var now: = Time.get_unix_time_from_system() * 1000.0 + p21e_offset
	var rh: = 24.0
	var p_ub_th: = p_ub_has_thumbs(u)
	if p_ub_th:
		rh = 28.0
	var go_w: = 34.0

	var name_w: = w * 0.16
	for r0 in u:
		if r0 is Dictionary:
			name_w = maxf(name_w, tw(p_ut_name(r0), 10.0, 700))
	name_w = minf(name_w, w * 0.3)
	var st_w: = maxf(tw("ALIVE  100%", 10.0, 700), tw("DEAD  9:59:59", 10.0, 700))


	var fit_n: = maxi(1, int(floor((bottom - 6.0 - (y + 8.0)) / rh)))
	p_u_rect = Rect2(x, y + 8.0, w, fit_n * rh)
	p_u_max = maxf(0.0, (u.size() - fit_n) * rh)
	p_u_scroll = clampf(p_u_scroll, 0.0, p_u_max)
	var first: = clampi(int(round(p_u_scroll / rh)), 0, maxi(0, u.size() - fit_n))
	if p_u_max > 0.0:
		w -= 5.0
		var th: = maxf(18.0, p_u_rect.size.y * fit_n / float(u.size()))
		var ty: = (p_u_rect.size.y - th) * (p_u_scroll / p_u_max)
		UiTheme.rrect(_ci, _rc(Rect2(p_u_rect.end.x - 3.0, p_u_rect.position.y + ty, 3.0, th)), 1.5 * k, Color(1, 1, 1, 0.28))
	for i in range(first, mini(u.size(), first + fit_n)):
		var r = u[i]
		if not (r is Dictionary):
			continue
		var ry: = y + 8.0 + (i - first) * rh
		var alive: = bool(r.get("alive", false))
		if not p153_bar(Rect2(x, ry, w, rh - 4.0)):
			box(Rect2(x, ry, w, rh - 4.0), 4.0, Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.1))

		var by: = UiTheme.baseline(ry, rh - 4.0, 10.0)
		var p_ub_dx: = p_ub_thumb(r, Rect2(x + 3.0, ry + 2.0, rh - 8.0, rh - 8.0), alive) if p_ub_th else 0.0
		txt(Vector2(x + 6.0 + p_ub_dx, by), fit(p_ut_name(r), 10.0, 700, name_w), 10.0, UiTheme.TEXT, 700)
		var st: = ""
		if alive:
			st = "ALIVE  %d%%" % int(r.get("hpPct", 100))
		else:
			var at: = float(r.get("nextSpawnAt", 0)) if r.get("nextSpawnAt") != null else 0.0
			st = ("DEAD  " + _fmt(at - now)) if at > now else "DEAD"
		var sx: = x + 6.0 + (rh - 4.0 if p_ub_th else 0.0) + name_w + 6.0
		txt(Vector2(sx, by), fit(st, 10.0, 700, st_w), 10.0, UiTheme.TEXT if alive else UiTheme.TEXT_DIM, 700 if alive else 400)
		if r.get("lastKiller") != null and str(r.lastKiller) != "":
			var kx: = sx + st_w + 6.0
			var kw: = (x + w - go_w - 7.0 if alive else x + w - 4.0) - kx
			if kw > 40.0:


				var kt: = "Last Killed: " + str(r.lastKiller)
				var kf: = clampf(10.0 * kw / maxf(1.0, tw(kt, 10.0, 400)), 7.5, 10.0)
				txt(Vector2(kx, by), fit(kt, kf, 400, kw), kf, UiTheme.TEXT_DIM, 400)
		if alive:
			button(Rect2(x + w - go_w - 4.0, ry + 3.0, go_w, rh - 10.0), "ugo:" + str(r.get("monsterId", i)), "Go", "primary", false, 11.0)





const P22G_PAGE: = {"id": "pvp_mode", "type": "pvp_mode", "name": "PvP Mode", "enabled": true, "state": "", 
	"starts_at": 0.0, "next_at": 0.0, "count": 0, "me": false}
const P22G_PATH: = "res://scripts/pvp_cape.gd"
var _p22g_pick: = ""
var _p22g_hooked: = false

func _p22g():
	return load(P22G_PATH).instance

func _p22g_hook() -> void :
	var m = _p22g()
	if m != null and not _p22g_hooked:
		_p22g_hooked = true
		m.changed.connect(_p22g_changed)

func _p22g_state_line() -> String:
	var m = _p22g()
	if m == null:
		return "Off"
	if not m.bar.is_empty():
		return "Turning on…" if str(m.bar.get("action", "")) == "on" else "Turning off…"
	return ("ON (%s)" % load(P22G_PATH).colour_name(str(m.colour))) if m.on else "Off"

func _p22g_draw_page() -> void :
	_p22g_hook()
	var m = _p22g()
	var x: = 12.0 + LIST_W + 10.0
	var w: = W - x - 12.0
	var y: = _body_top()
	var bottom: = H - 12.0
	box(Rect2(x, y, w, bottom - y), 6.0, Color(1, 1, 1, 0.025), Color(1, 1, 1, 0.12))
	x += 10.0
	w -= 20.0
	y += 20.0
	var p22h_ic: = "res://assets/ui/pvp/icon_%s@2x.png" % ("on" if m != null and m.on else "off")
	if ResourceLoader.exists(p22h_ic):
		_ci.draw_texture_rect(plain_tex(load(p22h_ic)), _rc(Rect2(x, y - 15.0, 22.0, 22.0)), false)
	txt(Vector2(x + 28.0, y), "PvP Mode" + ((": ON (%s)" % load(P22G_PATH).colour_name(str(m.colour))) if m != null and m.on else ""), 14.0, UiTheme.TEXT, 700)
	y += 16.0
	txt(Vector2(x, y), fit("Channel 1 only · same colour = team, white = free for all · towns are safe", 10.0, 400, w), 10.0, UiTheme.TEXT_DIM)
	y += 12.0
	if m == null:
		return
	var running: bool = not m.bar.is_empty()
	if not m.on and not running:
		if _p22g_pick == "" or not (_p22g_pick in m.colours):
			_p22g_pick = str(m.colours[0]) if not m.colours.is_empty() else "white"
		var n: int = m.colours.size()
		var cell: = minf(56.0, w / maxf(1.0, n))
		var ix: = x + (w - cell * n) * 0.5
		for i in n:
			var c: = str(m.colours[i])
			var r: = Rect2(ix + i * cell + (cell - 40.0) * 0.5, y + 6.0, 40.0, 40.0)
			var sel: = c == _p22g_pick
			if not p153_bar(r, sel):
				box(r, 5.0, Color(1, 1, 1, 0.1 if sel else 0.03), Color(1, 1, 1, 0.7 if sel else 0.15))
			var tp: = "res://assets/ui/pvp/icon_%s@2x.png" % load(P22G_PATH).art_key(c)
			if ResourceLoader.exists(tp):
				_ci.draw_texture_rect(plain_tex(load(tp)), _rc(Rect2(r.position + Vector2(4, 4), Vector2(32, 32))), false)
			if sel:
				txt(Vector2(r.position.x, r.end.y + 13.0), "✓", 13.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			hit_add(Rect2(r.position.x, r.position.y, r.size.x, r.size.y + 16.0), "pvp:c:%d" % i)
		y += 66.0
	if str(m.last_reason) != "" and not running:
		txt(Vector2(x, y), fit("Last bar cancelled: " + str(m.last_reason), 10.0, 400, w), 10.0, UiTheme.TEXT_DIM)
	var fy: = _footer_top()
	if running:
		var lbl: = "Turning PvP mode on…" if str(m.bar.get("action", "")) == "on" else "Turning PvP mode off…"
		var bw: = w - 100.0
		txt(Vector2(x, fy - 2.0), lbl, 10.5, UiTheme.TEXT, 700)
		box(Rect2(x, fy + 6.0, bw, 8.0), 4.0, Color(1, 1, 1, 0.12))
		box(Rect2(x, fy + 6.0, bw * float(m.bar_frac()), 8.0), 4.0, Color(0.92, 0.92, 0.94))
		button(Rect2(x + w - 88.0, fy, 88.0, BTN_H), "pvp:cancel", "Cancel")
	elif m.on:
		button(Rect2(x + w - 110.0, fy, 110.0, BTN_H), "pvp:off", "Cancel", "danger")
	else:
		button(Rect2(x + w - 110.0, fy, 110.0, BTN_H), "pvp:start", "Start", "primary", not m.channel_ok)

func _p22g_tap(what: String) -> void :
	var m = _p22g()
	if m == null:
		return
	if what.begins_with("c:"):
		var ci: = int(what.substr(2))
		if ci >= 0 and ci < m.colours.size():
			_p22g_pick = str(m.colours[ci])
	elif what == "start":
		if not m.channel_ok:
			_toast("PvP mode works on channel 1 only.")
		else:
			m.turn_on(_p22g_pick)
	elif what == "off":
		m.turn_off()
	elif what == "cancel":
		m.cancel_bar()
	redraw()

func _p22g_changed() -> void :
	if visible and str(_selected().get("type", "")) == "pvp_mode":
		redraw()





const P143_PAGE: = {"id": "job_unique", "type": "job_unique", "name": "JOB UNIQUE", "enabled": true, "state": "", 
	"starts_at": 0.0, "next_at": 0.0, "count": 0, "me": false}

func _p143_jc():
	return load("res://scripts/jobs/job_client.gd").instance

func p143_open() -> bool:
	var jc = _p143_jc()
	if jc == null:
		return false
	var ph: = str(jc.zealot.get("phase", "")) if jc.zealot.get("phase") != null else ""
	return ph in ["camp", "running", "countdown", "fight", "waiting", "open"]

func p143_job_on() -> bool:
	var jc = _p143_jc()
	return jc != null and jc.has_job() and bool(jc.job.get("active", false))

func p143_state_line() -> String:
	var jc = _p143_jc()
	if not p143_open():
		var nx: float = jc.next_start_ms("zealot") if jc != null and jc.has_method("next_start_ms") else -1.0
		return ("Closed - next in %s" % jc.hms(nx)) if nx > 0.0 else "Closed"
	var ph: = str(jc.zealot.get("phase", ""))
	if ph in ["running", "fight"]:
		return "Running: %s" % str(jc.zealot.get("name", jc.zealot.get("uniqueName", "unique")))
	var ms: float = jc.ms_until("nextAt", jc.zealot)
	return ("Open - first unique in %s" % jc.clock(ms)) if ms >= 0.0 else "Open"

func p143_draw_page() -> void :
	p143_panel()

func p143_teleport() -> void :
	var net = get_node_or_null("/root/Net")
	if net != null:
		net.send("event.enter", {"id": "zealot_hideout"})
	close()




func p413_listed(srv: Array, keys: Array) -> bool:
	for e in srv:
		if e is Dictionary and (str(e.get("type", "")) in keys or str(e.get("id", "")) in keys) and not bool(e.get("hidden", false)) and e.get("enabled", true) != false:
			return true
	return false



func p413_room_line(e: Dictionary) -> String:
	if not (str(e.get("type", "")) == "solo_unique" or str(e.get("id", "")) == "solo_unique"):
		return ""
	var su = load("res://scripts/events/solo_unique.gd").instance
	var b: Array = su.build() if su != null else [0, 0]
	var s: = int(b[0])
	var i: = int(b[1])
	if s == i:
		return "Your room: you choose STR or INT when you join (STR %d = INT %d)" % [s, i]
	return "Your room: %s room (STR %d / INT %d)" % ["STR" if s > i else "INT", s, i]






const P_ARENA_ROW: = {"id": "arena_1v1", "type": "arena", "name": "Arena 1v1", "enabled": true, "state": "open", "starts_at": 0.0, 
	"next_at": 0.0, "count": 0, "me": false, "min_level": 0, "max_level": 0, "max_players": 0, "fee_type": "", "fee_amount": 0, 
	"premium_only": false, "party": "", "arena": "", "match_sec": 0, "captures_to_win": 0}

static func p_is_arena(e) -> bool:
	return e is Dictionary and (str(e.get("id", "")) == "arena_1v1" or str(e.get("type", "")) == "arena")

func p_arena_win():
	return load("res://scripts/ui/arena_window.gd").instance

func p_arena_rows(ev: Array) -> Array:
	var out: Array = []
	var have: = false
	var aw = p_arena_win()
	var queued: bool = aw != null and str(aw.state) in ["queued", "found", "countdown", "fight"]
	for e in ev:
		if p_is_arena(e):
			have = true
			var d: Dictionary = (e as Dictionary).duplicate()
			if str(d.get("name", "")) == "":
				d["name"] = "Arena 1v1"
			d["me"] = queued or bool(d.get("me", false))
			out.append(d)
		else:
			out.append(e)
	if not have:
		var r: = P_ARENA_ROW.duplicate()
		r["me"] = queued
		out.append(r)
	return out


var p_u_rect: = Rect2()
var p_u_scroll: = 0.0
var p_u_max: = 0.0
var p_u_drag: = false
var p_u_down: = false
var p_u_at: = Vector2.ZERO
var p_u_s0: = 0.0

func p_u_hit(pos: Vector2) -> bool:
	return p_u_max > 0.0 and str(get("sel")) == "unique_status" and _r(p_u_rect).has_point(pos)

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouseMotion and not p_touch_dev():
		p_ev_hover_at(ev.position)
	if ev is InputEventMouseButton and ev.pressed and p_u_hit(ev.position) and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		p_u_scroll = clampf(p_u_scroll + (-24.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 24.0), 0.0, p_u_max)
		accept_event()
		redraw()
		return
	if ev is InputEventScreenTouch:
		if ev.pressed and p_u_hit(ev.position):
			p_u_down = true
			p_u_drag = false
			p_u_at = ev.position
			p_u_s0 = p_u_scroll
		elif not ev.pressed and p_u_drag:
			p_u_down = false
			p_u_drag = false
			accept_event()
			super._gui_input(_p_u_cancel(ev))
			return
		elif not ev.pressed:
			p_u_down = false
	elif ev is InputEventScreenDrag and p_u_down:
		if not p_u_drag and absf(ev.position.y - p_u_at.y) > TAP_SLOP * k:
			p_u_drag = true
		if p_u_drag:
			p_u_scroll = clampf(p_u_s0 - (ev.position.y - p_u_at.y) / k, 0.0, p_u_max)
			accept_event()
			redraw()
			return
	super._gui_input(ev)

func _p_u_cancel(ev: InputEventScreenTouch) -> InputEventScreenTouch:
	var c: = ev.duplicate() as InputEventScreenTouch
	c.canceled = true
	return c






const P_UT_TABS: = [["orig", "Original"], ["CHN INT", "CHN INT"], ["CHN STR", "CHN STR"], ["EUR INT", "EUR INT"], ["EUR STR", "EUR STR"]]
var p_ut: = "orig"

func p_ut_class(r: Dictionary) -> String:
	for f in ["class", "classTag", "cls"]:
		if r.get(f) != null and str(r.get(f)).strip_edges() != "":
			var c: = str(r.get(f)).strip_edges().to_upper().replace("CHINA", "CHN").replace("CH ", "CHN ").replace("EUROPE", "EUR").replace("EU ", "EUR ")
			for t in P_UT_TABS:
				if c == str(t[0]):
					return c
	var nm: = str(r.get("name", "")).strip_edges().to_upper()
	for t in P_UT_TABS:
		if str(t[0]) != "orig" and nm.begins_with(str(t[0]) + " "):
			return str(t[0])
	return "orig"

func p_ut_name(r: Dictionary) -> String:
	var nm: = str(r.get("name", "")).strip_edges()
	var c: = p_ut_class(r)
	if c != "orig" and nm.to_upper().begins_with(c + " "):
		return nm.substr(c.length() + 1).strip_edges()
	return nm

func p_ut_rows(u: Array) -> Array:
	return u.filter( func(r): return r is Dictionary and p_ut_class(r) == p_ut)

func p_ut_draw(u: Array) -> void :
	var x: = 12.0 + LIST_W + 10.0
	var items: Array = []
	for t in P_UT_TABS:
		var n: = 0
		for r in u:
			if r is Dictionary and bool(r.get("alive", false)) and p_ut_class(r) == str(t[0]):
				n += 1
		items.append([t[0], str(t[1]) + ((" (%d)" % n) if n > 0 else "")])
	var tw_: = (W - x - 12.0 - 4.0 * (items.size() - 1)) / float(items.size()) - 18.0
	var fs: = 11.0
	for it in items:
		fs = minf(fs, 11.0 * tw_ / maxf(1.0, tw(str(it[1]), 11.0, 700)))
	tabs(Rect2(x, 28.0, W - x - 12.0, 24.0), items, p_ut, maxf(8.0, fs))






func p_gb_row(e: Dictionary) -> bool:
	return str(e.get("id", "")) == "guild_boss" or str(e.get("type", "")) == "guild_boss"

func p_gb_can_enter(e: Dictionary) -> bool:
	var m = main_node()
	if m != null and str(m.get("zone_loaded")) == "guild_boss_room":
		return false
	var gb = load("res://scripts/events/guild_boss.gd").instance
	if gb != null and is_instance_valid(gb) and not gb.st.is_empty():
		return gb.boss_alive() and str(gb.st.get("state", "")) != "in_room"
	return str(e.get("state", "")) in ["running", "boss_alive", "started"]

func p_gb_enter() -> void :
	var gb = load("res://scripts/events/guild_boss.gd").instance
	var id: = "guild_boss"
	if gb != null and is_instance_valid(gb) and gb.st.get("eventId") != null and str(gb.st.eventId) != "":
		id = str(gb.st.eventId)
	var net = get_node_or_null("/root/Net")
	if net != null:
		net.send("guildboss.join", {"id": id})
	close()











const P_EV_DIR: = "res://assets/ui/events/"
const P_EV_NAME: = Color(0.914, 0.863, 0.761)
const P_EV_SUB: = Color(0.612, 0.549, 0.439)
const P_EV_SEL_NAME: = Color(1.0, 0.89, 0.64)
const P_EV_GOLD: = Color(0.89, 0.698, 0.353)
const P_EV_HOV_BG: = Color(0.165, 0.125, 0.086)
const P_EV_HOV_LINE: = Color(0.42, 0.322, 0.149)
const P_EV_SEL_BG: = Color(0.235, 0.17, 0.08)
const P_EV_CHIP_BG: = Color(0.078, 0.055, 0.031, 0.78)
const P_EV_ICON: = 34.0
const P_EV_TOP: = 32.0

const P_EV_INFO: = {
	"guild_boss": {"sub": "Guilds vs the Flame Cow King", "entry": "Guild only", "dur": "30 min", "reward": "6,000 Silk"}, 
	"arena_1v1": {"sub": "One on one in the arena", "entry": "Free", "reward": "See details"}, 
	"battle_arena_score": {"sub": "Two teams, the most points win", "entry": "Free", "reward": "See details"}, 
	"defend_tower": {"sub": "Guard your tower, break theirs", "entry": "Free", "reward": "10M per winner"}, 
	"solo_unique": {"sub": "Face the unique alone", "entry": "Free", "reward": "See details"}, 
	"ctf": {"sub": "Capture the enemy flag", "entry": "Free", "reward": "See details"}, 
	"survival": {"sub": "The last one standing wins", "entry": "Free", "reward": "See details"}, 
	"guild_survival": {"sub": "The guild with the most kills wins", "entry": "Guild only", "dur": "10 min", "reward": "150 / 100 / 50 / 25 Silk"}, 
	"zealot": {"sub": "Thieves against Hunters", "entry": "Job mode", "reward": "By damage"}, 
	"styria_clash": {"sub": "Red against Blue at sea", "entry": "Free", "reward": "10M + 10 Coins"}, 
	"daily": {"sub": "The world uniques - alive / respawn", "entry": "Free", "reward": "Unique drops"}}
static var _p_ev_tex: = {}
static var _p_ev_grad: Texture2D = null
static var _p_ev_glow: Texture2D = null
var p_ev_hover: = ""

func p_ev_key(e: Dictionary) -> String:
	var ty: = str(e.get("type", ""))
	var id: = str(e.get("id", ""))
	if ty == "arena" or id == "arena_1v1":
		return "arena_1v1"
	if ty in ["arena_score", "score", "battle_arena_score"] or id.begins_with("battle_arena_score") or id.begins_with("arena_score"):
		return "battle_arena_score"
	if ty in ["sook_ctf", "ctf"]:
		return "ctf"
	if ty in ["solo_unique", "solo"]:
		return "solo_unique"
	if ty == "job_unique" or id == "zealot_hideout":
		return "zealot"
	if id == "guild_survival" or bool(e.get("guildMode", false)):
		return "guild_survival"
	if ty in ["defend_tower", "survival", "guild_boss", "styria_clash", "guild_survival"]:
		return ty
	if id in ["guild_boss", "styria_clash", "defend_tower", "survival", "guild_survival"]:
		return id
	return "daily"

static func p_ev_tex(path: String) -> Texture2D:
	if _p_ev_tex.has(path):
		return _p_ev_tex[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_p_ev_tex[path] = t
	return t


func p_ev_new(e: Dictionary) -> bool:
	return view == "list" and not e.is_empty() and not (str(e.get("type", "")) in ["unique_status", "pvp_mode", "job_unique"])

func p_ev_list_bottom() -> float:
	return H - 12.0 if view == "list" else _footer_top() - 10.0

func p_ev_panel_rect() -> Rect2:
	var x: = 12.0 + LIST_W + 10.0
	var y: = _body_top()
	return Rect2(x, y, W - 12.0 - x, H - 12.0 - y)

func p_ev_btn_y(e: Dictionary) -> float:
	return p_ev_panel_rect().end.y - 10.0 - BTN_H if p_ev_new(e) else _footer_top()

func p_ev_btn_right(e: Dictionary) -> float:
	return p_ev_panel_rect().end.x - 10.0 if p_ev_new(e) else W - 12.0

func p_ev_hover_at(pos: Vector2) -> void :
	var h: = hit_at(pos)
	var nh: = h if h.begins_with("ev:") else ""
	if nh != p_ev_hover:
		p_ev_hover = nh
		redraw()

static func _p_ev_textures() -> void :
	if _p_ev_grad == null:
		var g: = Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.04, 0.027, 0.016, 0.78), Color(0.04, 0.027, 0.016, 0.95)])
		var gt: = GradientTexture2D.new()
		gt.gradient = g
		gt.width = 4
		gt.height = 128
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		_p_ev_grad = gt
	if _p_ev_glow == null:
		var g2: = Gradient.new()
		g2.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g2.colors = PackedColorArray([Color(1.0, 0.75, 0.32, 0.55), Color(1.0, 0.7, 0.25, 0.18), Color(1.0, 0.7, 0.25, 0.0)])
		var rt: = GradientTexture2D.new()
		rt.gradient = g2
		rt.width = 64
		rt.height = 64
		rt.fill = GradientTexture2D.FILL_RADIAL
		rt.fill_from = Vector2(0.5, 0.5)
		rt.fill_to = Vector2(1.0, 0.5)
		_p_ev_glow = rt

func p_ev_row(rr: Rect2, e: Dictionary, on: bool) -> void :
	_p_ev_textures()
	var id: = "ev:" + str(e.get("id", ""))
	var hov: = not on and not p_touch_dev() and (p_ev_hover == id or _down == id)
	var r: = rr
	if hov:
		r.position.x += 2.0
	if on:
		box(r.grow(1.5), 6.0, Color(0, 0, 0, 0), Color(P_EV_GOLD.r, P_EV_GOLD.g, P_EV_GOLD.b, 0.35), 1.5)
		box(r, 5.0, P_EV_SEL_BG, P_EV_GOLD, 0.8)
	elif hov:
		box(r, 5.0, P_EV_HOV_BG, P_EV_HOV_LINE, 0.6)
	var isz: = P_EV_ICON * (1.08 if on else 1.0)
	var ic: = Rect2(r.position.x + 5.0 - (isz - P_EV_ICON) * 0.5, r.position.y + (r.size.y - isz) * 0.5, isz, isz)
	if on or hov:
		_ci.draw_texture_rect(_p_ev_glow, _rc(ic.grow(isz * (0.32 if on else 0.24))), false)
	var tex: = p_ev_tex(P_EV_DIR + "icon_%s.png" % p_ev_key(e))
	if tex != null:
		_ci.draw_texture_rect(tex, _rc(ic), false)
	var tx: = r.position.x + 5.0 + P_EV_ICON + 7.0
	var tw_: = r.end.x - 5.0 - tx
	txt(Vector2(tx, r.position.y + 19.0), fit(_name(e), 11.5, 700, tw_), 11.5, P_EV_SEL_NAME if on else P_EV_NAME, 700)
	var live: = bool(e.get("me", false)) or _in_this_match(e)
	txt(Vector2(tx, r.position.y + 33.0), fit(_state_line(e), 9.0, 400, tw_), 9.0, P_EV_NAME if live else P_EV_SUB)

func _p_ev_cover(tex: Texture2D, r: Rect2, fx: float, fy: float) -> void :
	var ts: = tex.get_size()
	var ra: = r.size.x / maxf(1.0, r.size.y)
	var src: = Rect2(Vector2.ZERO, ts)
	if ts.x / ts.y > ra:
		var sw: = ts.y * ra
		src = Rect2((ts.x - sw) * fx, 0.0, sw, ts.y)
	else:
		var sh: = ts.x / ra
		src = Rect2(0.0, (ts.y - sh) * fy, ts.x, sh)
	_ci.draw_texture_rect_region(tex, _rc(r), src)

func _p_ev_chip(r: Rect2, label: String, value: String) -> void :
	box(r, 5.0, P_EV_CHIP_BG, P_EV_HOV_LINE, 0.6)
	txt(Vector2(r.position.x + 6.0, r.position.y + 10.0), fit(label, 7.5, 400, r.size.x - 10.0), 7.5, P_EV_SUB)
	var p_fs: = 9.5
	while p_fs > 7.5 and tw(value, p_fs, 700) > r.size.x - 10.0:
		p_fs -= 0.5
	txt(Vector2(r.position.x + 6.0, r.position.y + 21.5), fit(value, p_fs, 700, r.size.x - 10.0), p_fs, Color(0.94, 0.886, 0.769), 700)

func p_ev_panel(e: Dictionary) -> void :
	_p_ev_textures()
	var pr: = p_ev_panel_rect()
	var key: = p_ev_key(e)
	var info: Dictionary = P_EV_INFO.get(key, {})
	box(pr, 3.0, Color(0.05, 0.04, 0.03, 1.0))
	var tex: = p_ev_banner_tex(key)
	if tex != null:
		_p_ev_cover(tex, pr, 0.5, 0.3)
	_ci.draw_texture_rect(_p_ev_grad, _rc(Rect2(pr.position.x, pr.position.y + pr.size.y * 0.4, pr.size.x, pr.size.y * 0.6)), false)
	box(pr, 3.0, Color(0, 0, 0, 0), Color(0.48, 0.48, 0.48, 0.9), 1.0)

	var x: = pr.position.x + 12.0
	var w: = pr.size.x * 0.62
	var ty: = pr.position.y + pr.size.y * 0.34
	UiTheme.text(_ci, _p(Vector2(x, ty)), fit(_name(e).to_upper(), 19.0, 800, w), 19.0 * k, Color(1.0, 0.83, 0.42), 800, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
	var p_sub: = str(e.get("subtitle", e.get("sub", info.get("sub", ""))))
	if p_sub != "" and p_sub != "<null>":
		UiTheme.text(_ci, _p(Vector2(x, ty + 15.0)), fit(p_sub, 10.5, 700, w), 10.5 * k, Color(0.95, 0.92, 0.86), 700, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
	var p413_room: = p413_room_line(e)
	var p_dy: = 29.0
	if p413_room != "":
		UiTheme.text(_ci, _p(Vector2(x, ty + 29.0)), fit(p413_room, 9.5, 700, w), 9.5 * k, Color8(255, 217, 83), 700, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
		p_dy += 12.0
	p_ev_details(e, key, x, ty + p_dy, pr)

	var lo: = int(e.get("min_level", 0))
	var hi: = int(e.get("max_level", 0))
	var lv: = "80" if key != "daily" else "-"
	if lo > 0 or hi > 0:
		lv = (str(lo) if lo == hi else "%d-%d" % [lo, hi]) if hi > 0 else "%d+" % lo
	var ms: = int(e.get("match_sec", 0))
	var dur: = ("%d min" % int(ms / 60)) if ms > 0 else str(info.get("dur", "-"))
	var fee: = int(e.get("fee_amount", 0))
	var entry: = ("%s %s" % [_num(fee), str(e.get("fee_type", "gold")).capitalize()]) if fee > 0 else str(info.get("entry", "Free"))
	if fee <= 0 and e.get("entry_text") is String and str(e.entry_text).strip_edges() != "":
		entry = str(e.entry_text)
	var reward: = p_ev_reward(e, key, info)
	var gap: = 5.0
	var cw: = (pr.size.x - 20.0 - gap * 3.0) / 4.0
	var cy: = pr.end.y - 10.0 - BTN_H - 8.0 - 27.0
	var vals: = [["Level", lv], ["Duration", dur], ["Entry", entry], ["Reward", reward]]
	for i in 4:
		_p_ev_chip(Rect2(pr.position.x + 10.0 + i * (cw + gap), cy, cw, 27.0), str(vals[i][0]), str(vals[i][1]))

	var parts: Array = []
	var cnt: = int(e.get("count", 0))
	if cnt > 0 or int(e.get("max_players", 0)) > 0 or key == "guild_boss":
		parts.append("Registered: %d" % cnt)
	var st: = _state_line(e)
	if not parts.is_empty() and st.begins_with("Registered · "):
		st = st.trim_prefix("Registered · ")
	if st != "":
		parts.append(st)
	var by: = p_ev_btn_y(e)
	txt(Vector2(pr.position.x + 10.0, UiTheme.baseline(by, BTN_H, 10.0)), fit(" · ".join(PackedStringArray(parts)), 10.0, 400, pr.size.x * 0.52), 
		10.0, Color(0.79, 0.718, 0.569))




var p_ev_banner: Texture2D = null
var p_ev_banner_key: = ""

func p_ev_banner_tex(key: String) -> Texture2D:
	if key != p_ev_banner_key:
		p_ev_banner = null
		p_ev_banner_key = key
		var path: = P_EV_DIR + "banner_%s.png" % key
		if ResourceLoader.exists(path):
			if ResourceLoader.has_cached(path):
				p_ev_banner = load(path)
			elif not p_ev_pending.has(path) and ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
				p_ev_pending[path] = true
		_p_ev_poll_soon()
	return p_ev_banner

func p_ev_free() -> void :
	p_ev_banner = null
	p_ev_banner_key = ""
	if get("p_ub_tex") is Dictionary:
		p_ub_tex.clear()




var p_ev_pending: = {}
var p_ev_polling: = false

func _p_ev_poll_soon() -> void :
	if p_ev_polling or p_ev_pending.is_empty() or not is_inside_tree():
		return
	p_ev_polling = true
	get_tree().create_timer(0.05).timeout.connect(_p_ev_poll, CONNECT_ONE_SHOT)

func _p_ev_poll() -> void :
	p_ev_polling = false
	var cur: = (P_EV_DIR + "banner_%s.png" % p_ev_banner_key) if p_ev_banner_key != "" else ""
	for path in p_ev_pending.keys():
		var st: = ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		p_ev_pending.erase(path)
		var r = ResourceLoader.load_threaded_get(path) if st == ResourceLoader.THREAD_LOAD_LOADED else null
		if path == cur and visible and r is Texture2D:
			p_ev_banner = r
			redraw()
	_p_ev_poll_soon()





func p143_panel() -> void :
	_p_ev_textures()
	var pr: = p_ev_panel_rect()
	box(pr, 3.0, Color(0.05, 0.04, 0.03, 1.0))
	var tex: = p_ev_banner_tex("zealot")
	if tex != null:
		_p_ev_cover(tex, pr, 0.5, 0.3)
	_ci.draw_texture_rect(_p_ev_grad, _rc(Rect2(pr.position.x, pr.position.y + pr.size.y * 0.4, pr.size.x, pr.size.y * 0.6)), false)
	box(pr, 3.0, Color(0, 0, 0, 0), Color(0.48, 0.48, 0.48, 0.9), 1.0)
	var x: = pr.position.x + 12.0
	var w: = pr.size.x * 0.62
	var ty: = pr.position.y + pr.size.y * 0.34
	UiTheme.text(_ci, _p(Vector2(x, ty)), fit("JOB UNIQUE", 19.0, 800, w), 19.0 * k, Color(1.0, 0.83, 0.42), 800, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
	UiTheme.text(_ci, _p(Vector2(x, ty + 15.0)), fit("Zealots Hideout: Thieves against Hunters", 10.5, 700, w), 10.5 * k, Color(0.95, 0.92, 0.86), 700, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
	UiTheme.text(_ci, _p(Vector2(x, ty + 29.0)), fit("Zielkiaxe, Babilion and Jupiter, one after another", 9.5, 700, w), 9.5 * k, Color(0.86, 0.8, 0.68), 700, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
	var gap: = 5.0
	var cw: = (pr.size.x - 20.0 - gap * 3.0) / 4.0
	var cy: = pr.end.y - 10.0 - BTN_H - 8.0 - 27.0
	var vals: = [["Uniques", "3"], ["Channels", "All"], ["Entry", "Job mode"], ["Reward", "By damage"]]
	for i in 4:
		_p_ev_chip(Rect2(pr.position.x + 10.0 + i * (cw + gap), cy, cw, 27.0), str(vals[i][0]), str(vals[i][1]))
	var by: = pr.end.y - 10.0 - BTN_H
	var bw: = 110.0
	var bx: = pr.end.x - 10.0 - bw
	txt(Vector2(pr.position.x + 10.0, UiTheme.baseline(by, BTN_H, 10.0)), fit(p143_state_line(), 10.0, 400, pr.size.x * 0.45), 
		10.0, Color(0.79, 0.718, 0.569))
	var p171_in: bool = main_node() != null and str(main_node().get("zone_loaded")) == "zealot_hideout"
	var hint: = ""
	if p171_in:
		hint = "You are inside the hideout."
	elif p143_open() and p143_job_on():
		button(Rect2(bx, by, bw, BTN_H), "p143:tp", "Teleport", "primary")
	elif p143_open():
		hint = "Turn job mode on to enter."
	if hint != "":
		var hw: = pr.size.x * 0.45
		var ht: = fit(hint, 10.0, 700, hw)
		txt(Vector2(pr.end.x - 12.0 - tw(ht, 10.0, 700), UiTheme.baseline(by, BTN_H, 10.0)), ht, 10.0, Color(0.95, 0.92, 0.86), 700)








const P_UB_DIR: = "res://assets/ui/events/uniques/"
var p_ub_tex: = {}

func p_ub_header(box_r: Rect2) -> float:
	var tex: = p_ev_banner_tex("daily")
	if tex == null and not ResourceLoader.exists(P_EV_DIR + "banner_daily.png"):
		return 0.0
	_p_ev_textures()
	var h: = minf(box_r.size.x / 4.0, box_r.size.y * 0.25)
	var r: = Rect2(box_r.position.x + 1.0, box_r.position.y + 1.0, box_r.size.x - 2.0, h)
	box(r, 5.0, Color(0.05, 0.04, 0.03, 1.0))
	if tex != null:
		_p_ev_cover(tex, r, 0.5, 0.45)
	_ci.draw_texture_rect(_p_ev_grad, _rc(Rect2(r.position.x, r.position.y + h * 0.35, r.size.x, h * 0.65)), false)
	UiTheme.text(_ci, _p(Vector2(r.position.x + 12.0, r.end.y - 9.0)), fit("UNIQUE EVENT", 17.0, 800, r.size.x * 0.7), 17.0 * k, 
		Color(1.0, 0.83, 0.42), 800, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
	box(r, 5.0, Color(0, 0, 0, 0), Color(0.48, 0.48, 0.48, 0.9), 1.0)
	return h

func p_ub_key(r: Dictionary) -> String:
	return p_ut_name(r).to_lower().strip_edges().replace("(str)", "").replace("(int)", "").strip_edges().replace(" ", "_").replace("-", "_")

func p_ub_get(path: String) -> Texture2D:
	if not p_ub_tex.has(path):
		p_ub_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return p_ub_tex[path]

func p_ub_has_thumbs(u: Array) -> bool:
	for r in u:
		if r is Dictionary and ResourceLoader.exists(P_UB_DIR + p_ub_key(r) + ".png"):
			return true
	return false


func p_ub_thumb(r: Dictionary, rr: Rect2, alive: bool) -> float:
	var key: = p_ub_key(r)
	var tex: Texture2D = null
	if not alive:
		tex = p_ub_get(P_UB_DIR + key + "_dead.png")
	if tex == null:
		tex = p_ub_get(P_UB_DIR + key + ".png")
	if tex == null:
		return 0.0
	_ci.draw_texture_rect(tex, _rc(rr), false, Color(1, 1, 1, 1) if alive else Color(0.75, 0.75, 0.75, 0.85))
	box(rr, 3.0, Color(0, 0, 0, 0), P_EV_GOLD if alive else Color(0.45, 0.45, 0.45, 0.9), 0.8)
	return rr.size.x + 4.0

func p_ub_free() -> void :
	if not p_ub_tex.is_empty():
		p_ub_tex.clear()







const P_EV_LIVE: = ["registration", "running", "started", "boss_alive", "fight", "queue", "open", "camp", "countdown"]
var p_ev_order: = {}
var p_ev_order_sig: = ""
var p_ev_order_at: = 0
var p_ev_last_call: = 0

func p_ev_left_ms(e: Dictionary) -> float:
	var ty: = str(e.get("type", ""))
	if ty == "job_unique":
		var jc = _p143_jc()
		return float(jc.next_start_ms("zealot")) if jc != null and jc.has_method("next_start_ms") else -1.0
	var c = ctf()
	var now: float = c.now_ms() if c != null and c.has_method("now_ms") else Time.get_unix_time_from_system() * 1000.0
	for f in ["next_at", "starts_at"]:
		var t: = float(e.get(f, 0.0)) if e.get(f) != null else 0.0
		if t > 0.0:
			return maxf(0.0, t - now)
	return -1.0

func p_ev_live(e: Dictionary) -> bool:
	var ty: = str(e.get("type", ""))
	if ty == "job_unique":
		return p143_open()
	if ty in ["unique_status", "pvp_mode"]:
		return false
	if p_is_arena(e) and str(e.get("state", "")) == "open":
		return bool(e.get("me", false))
	return bool(e.get("me", false)) or _in_this_match(e) or str(e.get("state", "")) in P_EV_LIVE

func p_ev_sorted(ev: Array) -> Array:
	var now: = Time.get_ticks_msec()
	var sig: = ""
	for e in ev:
		if e is Dictionary:
			sig += "%s|%s|%s|%s;" % [str(e.get("id", "")), str(e.get("state", "")), str(e.get("me", false)), str(p_ev_live(e))]
	var reopen: = now - p_ev_last_call > 2000
	p_ev_last_call = now
	if reopen or sig != p_ev_order_sig or now - p_ev_order_at > 60000 or p_ev_order.size() != ev.size():
		p_ev_order_sig = sig
		p_ev_order_at = now
		var keys: Array = []
		for i in ev.size():
			var e = ev[i]
			if not (e is Dictionary):
				continue
			var grp: = 3
			var t: = 0.0
			if str(e.get("type", "")) == "unique_status":
				grp = 0
			elif p_ev_live(e):
				grp = 1
			else:
				var lm: = p_ev_left_ms(e)
				if lm >= 0.0:
					grp = 2
					t = lm
			keys.append([grp, t, i, str(e.get("id", ""))])
		keys.sort_custom( func(a, b): return a[0] < b[0] or (a[0] == b[0] and (a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]))))
		p_ev_order = {}
		for j in keys.size():
			p_ev_order[str(keys[j][3])] = j
	var out: = ev.duplicate()
	out.sort_custom( func(a, b): return int(p_ev_order.get(str(a.get("id", "")) if a is Dictionary else "", 999)) < int(p_ev_order.get(str(b.get("id", "")) if b is Dictionary else "", 999)))
	return out




const P_EV_LINES: = {
	"styria_clash": ["Win 10,000,000 gold + 10 Arena Coins. Loss 3 Arena Coins. Draw 5 Arena Coins.", 
		"Level 80. Random Red / Blue teams in team suits.", 
		"Kill +10 (same enemy max 3). 14 boxes at 0 / 3 / 5 / 8 min, top hit +50.", 
		"Leave your base, you can't go back in. Respawn at base after 10 s.", 
		"Disconnect = rejoin the same match. No return scrolls, no mounts, no macro."], 
	"guild_boss": ["Reward: 6,000 Silk", 
		"Silk is shared by each player's damage + an extra bonus for the top 3 guilds (500 / 300 / 200 Silk).", 
		"Kill the boss within 30 minutes to get the reward."], 
	"defend_tower": ["10,000,000 gold for every player of the winning team."], 
	"guild_survival": ["1st Guild - 150 Silk per player", "2nd Guild - 100 Silk per player", 
		"3rd Guild - 50 Silk per player", "4th Guild - 25 Silk per player"]}

func p_ev_reward(e: Dictionary, key: String, info: Dictionary) -> String:
	var r = e.get("reward")
	if r is String and str(r).strip_edges() != "":
		return str(r)
	if r is Dictionary:
		for f in ["short", "text", "win"]:
			if r.get(f) != null and str(r[f]) != "":
				return str(r[f])
	return str(info.get("reward", "-"))

func p_ev_lines(e: Dictionary, key: String) -> Array:
	var dsc = e.get("desc")
	if dsc is Array and not (dsc as Array).is_empty():
		return (dsc as Array).map( func(x): return str(x))
	if dsc is String and str(dsc).strip_edges() != "":
		return Array(str(dsc).split("\n", false))
	return P_EV_LINES.get(key, [])

func p_ev_details(e: Dictionary, key: String, x: float, y: float, pr: Rect2) -> void :
	var lines: = p_ev_lines(e, key)
	var cy_top: = pr.end.y - 10.0 - BTN_H - 8.0 - 27.0 - 4.0
	var w: = pr.size.x - 24.0
	for ln in lines:
		for sub in Array(wrap_text(p_ev_keep_brackets(str(ln)), 9.0, 700, w, 2)):
			if y + 2.0 > cy_top:
				break
			UiTheme.text(_ci, _p(Vector2(x, y)), fit(str(sub), 9.0, 700, w), 9.0 * k, Color(0.93, 0.9, 0.84), 700, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
			y += 11.5


static func p_ev_keep_brackets(s: String) -> String:
	var re: = RegEx.create_from_string("[(][^()]{1,32}[)]")
	var out: = s
	for m in re.search_all(s):
		out = out.replace(m.get_string(), m.get_string().replace(" ", char(160)))
	return out
