extends "res://scripts/ui/party_kit.gd"























































const OverlayScript: = preload("res://scripts/ui/party_overlay.gd")
const PARTY_MAX: = 8
const LTP_MAX: = 4
const SHARE_RANGE: = 150.0
const ROW_H: = 40.0
const ROW_GAP: = 3.0
const BTN_H: = 32.0


var party = null
var invite = null
var create_dialog = null
var application = null
var selected: = ""
var frames: Control = null
var prompts: Control = null
var name_edit: LineEdit
var _sig: = ""
static var _portraits: = {}

func _ready() -> void :
	super._ready()
	modal = false
	make_list()
	name_edit = make_edit(16, "Player name")
	name_edit.text_changed.connect( func(_t): redraw())
	name_edit.text_submitted.connect( func(_t): _invite_pressed())
	frames = OverlayScript.new()
	frames.set("part", "frames")
	frames.set("pw", self)
	frames.set("root", root)
	prompts = OverlayScript.new()
	prompts.set("part", "prompts")
	prompts.set("pw", self)
	prompts.set("root", root)
	var host: Node = root if root is Node else get_parent()
	if host != null:
		( func():
			host.add_child(frames)
			host.move_child(frames, 0)
			host.add_child(prompts)).call_deferred()


func open(_arg = null) -> void :
	if visible:
		return
	visible = true
	disarm_all()
	_relayout()
	_want_tick(true, 0.25)

func close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	release_edits()
	name_edit.visible = false
	_want_tick(false)
	closed.emit()

func covers(pos: Vector2) -> bool:
	return visible and _win.has_point(pos)

func hides_hud() -> Array:
	return ["chat"]


func overlay_covers(pos: Vector2) -> bool:
	return (frames != null and frames.covers_point(pos)) or (prompts != null and prompts.covers_point(pos))

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"party.update":
			p348_fill(d)
			party = d
			p_seq = int(d.seq) if d.get("seq") != null else -1
			p104_log(d)
			Engine.set_meta(&"p208_party", {"d": d, "at": Time.get_ticks_msec(), "char": self_char_id()})
			if str(d.get("leaderCharId", "")) != self_char_id():
				application = null
			if selected != "" and member(selected).is_empty():
				selected = ""
		"party.left":
			party = null
			Engine.remove_meta(&"p208_party")
			application = null
			selected = ""
			var r: = str(d.get("reason", ""))
			_sys("sys.party.kicked" if r == "kicked" else ("sys.party.disband" if r == "disband" or r == "dissolved" else "sys.party.left"))
		"party.invited":
			invite = d
			var st = load("res://scripts/settings_store.gd").instance
			if st != null and is_instance_valid(st) and bool(st.get_value("refuse_party")):
				invite = null
				_state_changed()
				return
		"party.inviteExpired":
			if invite is Dictionary and (str(d.get("fromCharId", "")) == "" or str(d.get("fromCharId", "")) == str(invite.get("fromCharId", ""))):
				invite = null
				_state_changed()
		"party.matchApplication":
			var a = d.get("applicant")
			if a is Dictionary:
				application = {"applicantCharId": str(a.get("charId", "")), "name": str(a.get("name", "")), 
					"level": int(a.get("level", 1)), "race": str(a.get("race", "chinese")), "expiresAt": float(a.get("expiresAt", 0))}
			else:
				application = null
		"auth.ok":


			var pk = Engine.get_meta(&"p208_party") if Engine.has_meta(&"p208_party") else null
			party = pk.d if pk is Dictionary and Time.get_ticks_msec() - int(pk.at) < 60000 else null
			p_seq = -1
			invite = null
			create_dialog = null
			application = null
			selected = ""
		"zone.init":
			var pk2 = Engine.get_meta(&"p208_party") if Engine.has_meta(&"p208_party") else null
			if party != null and pk2 is Dictionary and str(pk2.char) != "" and str(pk2.char) != self_char_id():
				party = null
				Engine.remove_meta(&"p208_party")
			else:
				return
		"party.delta":
			if not p_delta(d):
				return
		"party.buffs":
			if not p_buffs(d):
				return
		_:
			return
	_sync_root()
	_state_changed()

func _state_changed() -> void :
	if visible:
		_layout()
		if list != null:
			list.position = _win.position + list_rect.position * k
			list.size = list_rect.size * k
		redraw()
	if frames != null:
		frames.call("refresh")
	if prompts != null:
		prompts.call("refresh")


func _sync_root() -> void :
	if root == null:
		return
	root.set("party_id", str(party.get("partyId", "")) if party is Dictionary else "")
	var others: Array = []
	if party is Dictionary:
		var me: = self_char_id()
		for m in party.get("members", []):
			if m is Dictionary and str(m.get("charId", "")) != me:
				others.append(m)
	root.set("party_members", others)

func _sys(key: String) -> void :

	if root != null and root.get("windows") is Dictionary and root.windows.has("chat"):
		root.windows.chat.on_frame("sys.notice", {"key": key})


func self_char_id() -> String:
	var m = main_node()
	if m != null and m.get("self_info") is Dictionary:
		return str(m.self_info.get("charId", ""))
	return ""

func self_entity_id() -> int:
	var m = main_node()
	return int(m.self_id) if m != null and m.get("self_id") != null else -1

func entity(id: int):
	var m = main_node()
	if m != null and m.get("ents") is Dictionary and m.ents.has(id):
		return m.ents[id]
	return null

func target_id() -> int:
	var m = main_node()
	return int(m.target_id) if m != null and m.get("target_id") != null else -1

func is_leader() -> bool:
	return party is Dictionary and str(party.get("leaderCharId", "")) == self_char_id() and self_char_id() != ""

func members() -> Array:
	return party.get("members", []) if party is Dictionary and party.get("members") is Array else []

func member(cid: String) -> Dictionary:
	for m in members():
		if m is Dictionary and str(m.get("charId", "")) == cid:
			return m
	return {}

func cap() -> int:
	if party is Dictionary and party.get("expShare") == false and party.get("itemShare") == false:
		return LTP_MAX
	return PARTY_MAX

func leader_name() -> String:
	var l: = member(str(party.get("leaderCharId", ""))) if party is Dictionary else {}
	return str(l.get("name", "—")) if not l.is_empty() else "—"


func member_vitals(m: Dictionary) -> Dictionary:
	var e = p104_entity(m)
	var hp: = p104_num(m, ["hp", "curHp", "currentHp"], 0.0)
	var mhp: = p104_num(m, ["maxHp", "hpMax", "mhp"], 0.0)
	var p311_src: = "party"
	if e != null and float(e.max_hp) > 1.0:
		hp = float(e.hp)
		mhp = float(e.max_hp)
		p311_src = "entity"
	elif mhp <= 0.0 and e != null:
		mhp = float(e.max_hp)
	p311_log(m, e, p311_src, hp, mhp)
	if mhp > 1.0:
		p348_last[str(m.get("charId", m.get("name", "")))] = {"hp": hp, "maxHp": mhp}
	var dead: = bool(e.dead) if e != null else bool(m.get("dead", false))
	var mn = main_node()
	if mn != null and int(m.get("entityId", -1)) == self_entity_id() and mn.get("hp") != null:
		hp = float(mn.hp)
		mhp = maxf(mhp, float(mn.max_hp)) if mn.get("max_hp") != null else mhp
		dead = hp <= 0.0
	var p348_unk: = mhp <= 1.0 and not dead
	var mp_pct: = 0.0
	if m.get("maxMp") != null and float(m.maxMp) > 0.0:
		mp_pct = clampf(float(m.get("mp", 0)) / float(m.maxMp) * 100.0, 0.0, 100.0)
	return {"hp_pct": 100.0 if p348_unk else (clampf(hp / mhp * 100.0, 0.0, 100.0) if mhp > 0.0 else 0.0), "mp_pct": mp_pct, 
		"has_mp": m.get("mp") != null, "dead": dead, "visible": e != null, "unknown": p348_unk}


func has_member_entity(eid: int) -> bool:
	for m in members():
		if int(m.get("entityId", -2)) == eid:
			return true
	return false


func can_invite_target() -> bool:
	var tid: = target_id()
	if tid < 0:
		return false
	var e = entity(tid)
	if e == null or str(e.kind) != "player" or tid == self_entity_id():
		return false
	for m in members():
		if int(m.get("entityId", -2)) == tid:
			return false
	return party == null or (is_leader() and members().size() < cap())


func player_by_name(nm: String) -> int:
	var m = main_node()
	var want: = nm.strip_edges().to_lower()
	if m == null or want == "" or not (m.get("ents") is Dictionary):
		return -1
	for id in m.ents:
		var e = m.ents[id]
		if e != null and str(e.kind) == "player" and int(id) != self_entity_id() and str(e.ename).to_lower() == want:
			return int(id)
	return -1



func invite_target(tid: int) -> void :
	if party != null:
		_send("party.invite", {"targetId": tid})
	else:
		open_create_dialog(tid)

func open_create_dialog(pending = null) -> void :
	create_dialog = {"pendingInviteTargetId": pending}
	if prompts != null:
		prompts.call("reset_create")
	_state_changed()


func create_party(exp_share: bool, item_share: bool) -> void :
	p211_save(exp_share, item_share)
	var pend = create_dialog.get("pendingInviteTargetId") if create_dialog is Dictionary else null
	if pend != null:


		var e = entity(int(pend))
		if e != null and str(e.kind) == "player":
			_send("party.invite", {"targetId": int(pend), "expShare": exp_share, "itemShare": item_share, "membersCanInvite": members_invite})
	else:
		_send("party.create", {"expShare": exp_share, "itemShare": item_share, "membersCanInvite": members_invite})
	create_dialog = null
	_state_changed()

func cancel_create() -> void :
	create_dialog = null
	_state_changed()

func respond_invite(accept: bool) -> void :
	_send("party.respond", {"accept": accept})
	invite = null
	_state_changed()

func respond_application(accept: bool) -> void :
	if not (application is Dictionary):
		return
	_send("party.match", {"op": "applyRespond", "applicantCharId": str(application.applicantCharId), "accept": accept})
	application = null
	_state_changed()

func expire_invite() -> void :
	invite = null
	_state_changed()

func expire_application() -> void :
	application = null
	_state_changed()

func leave() -> void :
	_send("party.leave", {})

func kick(cid: String) -> void :
	_send("party.kick", {"charId": cid})
	selected = ""
	redraw()

func make_leader(cid: String) -> void :
	_send("party.lead", {"charId": cid})

func _invite_pressed() -> void :
	var nm: = name_edit.text.strip_edges()
	if nm != "":
		var id: = player_by_name(nm)
		if id < 0:
			_toast("%s is not nearby." % nm)
			return
		if party != null and not is_leader():
			_toast("Only the party leader can invite.")
			return
		if party != null and members().size() >= cap():
			_toast("This party is full.")
			return
		for m in members():
			if int(m.get("entityId", -2)) == id:
				_toast("%s is already in your party." % nm)
				return
		name_edit.text = ""
		invite_target(id)
		return
	var tid: = target_id()
	if can_invite_target():
		invite_target(tid)
	else:
		_toast("Select a nearby player to invite.")


func _size() -> Vector2:
	return Vector2(minf(440.0, _css.x - 8.0), clampf(_css.y - 16.0, 240.0, 340.0))

func _footer_y() -> float:
	return H - 12.0 - BTN_H

func _actions_visible() -> bool:
	return is_leader() and selected != "" and selected != self_char_id() and not member(selected).is_empty()

func _layout() -> void :
	var top: = 98.0 if party != null else 54.0
	var bottom: = _footer_y() - (20.0 if not can_invite_target() else 8.0)
	if _actions_visible():
		bottom -= BTN_H + 8.0
	if party == null:
		list_rect = Rect2(12, top, W - 24, 0)
	else:
		list_rect = Rect2(12, top, W - 24, maxf(ROW_H, bottom - top - 6.0))
	var n: = members().size()
	content_h = n * ROW_H + maxi(0, n - 1) * ROW_GAP
	list.visible = party != null and visible
	name_edit.visible = visible
	place_edit(name_edit, Rect2(12, _footer_y(), 128, BTN_H), 12.0)


func _draw_window() -> void :
	chrome("Party")
	if party != null:
		var ms: = members()
		txt(Vector2(14, 54 + 14), "Members: %d / %d" % [ms.size(), cap()], 12.0, UiTheme.TEXT)
		txt(Vector2(14, 54 + 14), "Leader: %s" % leader_name(), 12.0, UiTheme.TEXT, 400, HORIZONTAL_ALIGNMENT_RIGHT, W - 28.0)
		if party.get("expShare") != null and party.get("itemShare") != null:
			share_badges(Vector2(14, 74), bool(party.expShare), bool(party.itemShare))
		if _actions_visible():
			var ay: = list_rect.end.y + 6.0
			var bw: = 120.0
			confirm_button(Rect2(W - 12.0 - bw * 2.0 - 8.0, ay, bw, BTN_H), "lead", "Make leader", "Transfer?")
			confirm_button(Rect2(W - 12.0 - bw, ay, bw, BTN_H), "kick", "Kick", "Kick?", "danger")
			var sm: = member(selected)
			txt(Vector2(14, UiTheme.baseline(ay, BTN_H, 11.0)), fit(str(sm.get("name", "")), 11.0, 700, W - 24.0 - bw * 2.0 - 16.0), 11.0, UiTheme.TEXT_DIM, 700)
	else:
		txt(Vector2(14, 54 + 14), "You are not in a party.", 12.0, UiTheme.TEXT_DIM)
		button(Rect2(12, 80, 130, BTN_H), "create", "Create party", "primary")
		button(Rect2(150, 80, 130, BTN_H), "match", "Party Match")

	var fy: = _footer_y()
	var can: = can_invite_target()
	hline(12, fy - (20.0 if not can else 8.0) - 2.0, W - 24)
	if not can:
		txt(Vector2(14, fy - 6.0), "Select a nearby player to invite.", 11.0, UiTheme.TEXT_OFF)
	var typed: = name_edit != null and name_edit.text.strip_edges() != ""
	var iw: = 132.0
	button(Rect2(146, fy, iw, BTN_H), "invite", "Invite to Party", "primary", not (can or typed))
	if party != null:
		confirm_button(Rect2(W - 12.0 - 118.0, fy, 118.0, BTN_H), "leave", "Leave party", "Leave?", "danger")

func _draw_list() -> void :
	var ms: = members()
	var top: = list_rect.position.y + scroll
	var bot: = top + list_rect.size.y
	var lead: = str(party.get("leaderCharId", "")) if party is Dictionary else ""
	for i in ms.size():
		var m: Dictionary = ms[i]
		var y: = list_rect.position.y + i * (ROW_H + ROW_GAP)
		if y + ROW_H < top or y > bot:
			continue
		var cid: = str(m.get("charId", ""))
		var rr: = Rect2(list_rect.position.x, y, list_rect.size.x - 8.0, ROW_H)
		var sel: = cid == selected
		var down: = _down == "row:" + cid
		box(rr, 5.0, Color(1, 1, 1, 0.1 if (sel or down) else 0.035), Color(1, 1, 1, 0.8) if sel else Color(1, 1, 1, 0.12), 0.8 if sel else 0.5)
		var v: = member_vitals(m)

		var pc: = Vector2(rr.position.x + 6.0 + 14.0, y + ROW_H * 0.5)
		_ci.draw_circle(_p(pc), 14.0 * k, Color(0.11, 0.11, 0.12))
		var tex: = _portrait(str(m.get("style", "")))
		if tex != null:
			_ci.draw_texture_rect(tex, _rc(Rect2(pc - Vector2(13, 13), Vector2(26, 26))), false)
		else:
			txt(Vector2(pc.x - 14.0, pc.y + 5.0), str(m.get("name", "?")).substr(0, 1).to_upper(), 13.0, UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, 28.0)
		_ci.draw_arc(_p(pc), 14.0 * k - 0.5 * k, 0, TAU, 40, Color(1, 1, 1, 0.55), maxf(1.0, 0.8 * k), true)
		var x: = rr.position.x + 42.0
		race_icon(Vector2(x, y + 6.0), 14.0, p367_race(m))
		x += 18.0

		var right_w: = 46.0 + 34.0
		var nx: = x
		if cid == lead:
			crown(Vector2(nx, y + 7.0), 11.0)
			nx += 14.0
		var jk: = p141_job_kind(m)
		if jk != "":
			var jt: Texture2D = load("res://scripts/ui/orig_skin.gd").tex("tw/tw_job_" + ("merchant" if jk == "trader" else jk))
			if jt != null:
				_ci.draw_texture_rect(jt, _rc(Rect2(nx, y + 5.0, 13.0, 13.0)), false)
				nx += 15.0
		var extra: = ""
		if bool(m.get("linkdead", false)):
			extra += " (offline)"
		elif m.get("channel") is float or m.get("channel") is int:
			extra += " · CH %d" % int(m.channel)
		var nm: = fit(str(m.get("name", "")), 12.0, 700, rr.end.x - nx - right_w - tw(extra + (" (dead)" if v.dead else ""), 11.0) - 8.0)
		txt(Vector2(nx, y + 17.0), nm, 12.0, Color("#FFFF94") if not bool(m.get("linkdead", false)) else UiTheme.TEXT_OFF, 700)
		nx += tw(nm, 12.0, 700)
		var p208_e = entity(int(m.get("entityId", -1)))
		var p208_mt = m.get("title")
		var p208_t: = str(p208_mt.get("text", "")) if p208_mt is Dictionary else (str(p208_mt) if p208_mt != null else "")
		var p208_mc: = str(p208_mt.get("color", "")) if p208_mt is Dictionary and p208_mt.get("color") != null else str(m.get("titleColor", ""))
		var p208_c: = Color("#F2E38B")
		if p208_e != null and str(p208_e.get("p208_title")) != "" and p208_e.get("p208_title") != null:
			p208_t = str(p208_e.p208_title)
			p208_c = p208_e.p208_title_color()
		elif p208_mc != "" and Color.html_is_valid(p208_mc):
			p208_c = Color.html(p208_mc)
		if p208_t != "":
			txt(Vector2(nx + 5.0, y + 17.0), p208_t.to_upper(), 12.0, p208_c, 700)
			nx += 5.0 + tw(p208_t.to_upper(), 12.0, 700)
		if extra != "":
			txt(Vector2(nx, y + 17.0), extra, 11.0, UiTheme.TEXT_OFF)
			nx += tw(extra, 11.0)
		if v.dead:
			txt(Vector2(nx, y + 17.0), " (dead)", 11.0, DANGER)
		var mx: = rr.end.x - 8.0
		for mi in _top_masteries(m.get("topMasteries", [])):
			mx -= 15.0
			var mt: = _mastery_tex(str(mi))
			if mt != null:
				_ci.draw_texture_rect(mt, _rc(Rect2(mx, y + 5.0, 14.0, 14.0)), false)
		txt(Vector2(rr.position.x, y + 17.0), "Lv %d" % int(m.get("level", 1)), 11.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_RIGHT, mx - rr.position.x - 4.0)

		var bw: = rr.end.x - 8.0 - x
		hp_bar(Rect2(x, y + 23.0, bw, 5.0), v.hp_pct, 0.3 if v.unknown else 1.0)
		if v.has_mp:
			mp_bar(Rect2(x, y + 30.5, bw, 3.5), v.mp_pct)
		hit_add(rr, "row:" + cid)

func _portrait(style: String) -> Texture2D:
	if _portraits.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/portraits.json"))
		_portraits = j if j is Dictionary else {"_": ""}
	var key: = UiRoot.p52_face(style)
	return UiTheme.circle_tex("res://assets/icons/%s.png" % key) if key != "" else null


func _top_masteries(list_in) -> Array:
	if not (list_in is Array) or (list_in as Array).is_empty():
		return []
	var Sd = load("res://scripts/ui/skills_data.gd")
	var order: = {}
	var ix: Dictionary = Sd.index()
	var i: = 0
	for mm in ix.get("masteries", []):
		order[str(mm.get("id", ""))] = i
		i += 1
	var a: Array = []
	for e in list_in:
		if e is Dictionary and int(e.get("level", 0)) > 0 and order.has(str(e.get("masteryId", ""))):
			a.append(e)
	a.sort_custom( func(p, q):
		if int(p.level) != int(q.level):
			return int(p.level) > int(q.level)
		return int(order[str(p.masteryId)]) < int(order[str(q.masteryId)]))
	var out: Array = []
	for e in a.slice(0, 2):
		out.append(str(e.masteryId))
	return out

func _mastery_tex(mid: String) -> Texture2D:
	var Sd = load("res://scripts/ui/skills_data.gd")
	var ic: = str(Sd.mastery(mid).get("icon", ""))
	var hi: Texture2D = load("res://scripts/ui/hd_ui.gd").icon(ic)
	if ic == "" or hi == null:
		return null
	return plain_tex(hi)


func _on_tick() -> void :
	if not visible:
		return
	var s: = "%d|%s|" % [target_id(), name_edit.text.strip_edges() != ""]
	for m in members():
		var v: = member_vitals(m)
		s += "%d:%d:%d:%s:%s;" % [int(m.get("entityId", 0)), int(v.hp_pct), int(v.mp_pct), v.dead, v.unknown]
	if s != _sig:
		_sig = s
		_layout()
		list.position = _win.position + list_rect.position * k
		list.size = list_rect.size * k
		redraw()


func _on_tap(id: String) -> void :
	match id:
		"close":
			close()
			return
		"create":
			open_create_dialog(null)
			return
		"match":
			if root != null and root.has_method("open_window"):
				root.open_window("party_match")
			return
		"invite", "x:invite":
			_invite_pressed()
			return
		"leave":
			if confirm_tap(id):
				leave()
			return
		"lead":
			if confirm_tap(id):
				make_leader(selected)
			return
		"kick":
			if confirm_tap(id):
				kick(selected)
			return
	if id.begins_with("row:"):
		var cid: = id.substr(4)
		selected = "" if cid == selected else cid
		disarm_all()
		_layout()
		list.position = _win.position + list_rect.position * k
		list.size = list_rect.size * k
		redraw()

func _unhandled_key_input(ev: InputEvent) -> void :
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	if visible and (ev.keycode == KEY_ESCAPE or ev.keycode == KEY_P):
		close()
		get_viewport().set_input_as_handled()
		return
	if root == null or root.get("top") == null or not root.top.visible:
		return
	if not visible and ev.keycode == KEY_P and not root.window_open():
		root.open_window("party")
		get_viewport().set_input_as_handled()
	elif ev.keycode == KEY_E and not root.window_open():
		root.open_window("party_match")
		get_viewport().set_input_as_handled()





var _p104_keys: = ""

func p104_entity(m: Dictionary):
	var e = entity(int(m.get("entityId", m.get("eid", m.get("entId", -1)))))
	if e != null:
		return e
	var nm: = str(m.get("name", ""))
	var mn = main_node()
	if nm == "" or mn == null or not (mn.get("ents") is Dictionary):
		return null
	for x in mn.ents.values():
		if is_instance_valid(x) and str(x.get("kind")) == "player" and str(x.get("ename")) == nm:
			return x
	return null

static func p104_num(m: Dictionary, keys: Array, dflt: float) -> float:
	for k in keys:
		if m.get(k) != null and (m[k] is float or m[k] is int):
			return float(m[k])
	return dflt

func p104_log(d) -> void :
	if not (d is Dictionary) or not (d.get("members") is Array) or (d.members as Array).is_empty():
		return
	var m0 = d.members[0]
	var ks: = ",".join((m0 as Dictionary).keys()) if m0 is Dictionary else ""
	if ks != _p104_keys:
		_p104_keys = ks
		var ids: = []
		for m in d.members:
			if m is Dictionary:
				ids.append("%s:%s:%s" % [str(m.get("name", "")), str(m.get("entityId", "-")), "seen" if entity(int(m.get("entityId", -1))) != null else "not seen"])
		print("JOBSRO p104 party member keys [%s] ids %s" % [ks, str(ids)])


func p141_job_kind(m: Dictionary) -> String:
	var j = m.get("job")
	if j is Dictionary and bool(j.get("active", j.get("on", true))):
		return str(j.get("type", j.get("job", j.get("kind", "")))).to_lower()
	if j is String:
		return str(j).to_lower()
	var jc = load("res://scripts/jobs/job_client.gd").instance
	var ur = UiRoot.instance
	if jc != null and ur != null and ur.main != null and m.get("entityId") != null:
		var o: Dictionary = jc.job_of(int(m.entityId), int(ur.main.self_id))
		return str(o.get("kind", "")) if not o.is_empty() else ""
	return ""



const P211_FILE: = "user://party_last.cfg"

func p211_last() -> Array:
	var cf: = ConfigFile.new()
	var cid: = self_char_id()
	if cid == "" or cf.load(P211_FILE) != OK:
		return [true, true]
	return [bool(cf.get_value(cid, "exp", true)), bool(cf.get_value(cid, "item", true))]

func p211_save(exp_share: bool, item_share: bool) -> void :
	var cid: = self_char_id()
	if cid == "":
		return
	var cf: = ConfigFile.new()
	cf.load(P211_FILE)
	cf.set_value(cid, "exp", exp_share)
	cf.set_value(cid, "item", item_share)
	cf.save(P211_FILE)




static func p211_other_channel(pm) -> int:
	if not (pm is Dictionary):
		return -1
	var ch = pm.get("channel", pm.get("ch"))
	if ch == null or not (ch is int or ch is float):
		return -1
	var net = Engine.get_main_loop().root.get_node_or_null("/root/Net") if Engine.get_main_loop() is SceneTree else null
	var mine: = int(net.channel) if net != null and net.get("channel") != null else -1
	return int(ch) if int(ch) != mine else -1

const P211_LABEL: = Color(0.95, 0.95, 0.92)
static func p211_map_label(ci: CanvasItem, pos: Vector2, text: String, fs: float, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(ci, pos + Vector2(0.0, maxf(1.0, fs * 0.08)), text, fs, Color(0, 0, 0, 0.45), 400, align, width)
	UiTheme.text(ci, pos, text, fs, P211_LABEL, 400, align, width)







var _p311_seen: = {}

func p311_log(m: Dictionary, e, src: String, hp: float, mhp: float) -> void :
	var nm: = str(m.get("name", "?"))
	var band: = int(clampf(hp / mhp * 10.0, 0.0, 10.0)) if mhp > 0.0 else -1
	var sig: = "%s|%s|%s|%d" % [src, str(m.get("entityId", "-")), "seen" if e != null else "far", band]
	if str(_p311_seen.get(nm, "")) == sig:
		return
	_p311_seen[nm] = sig
	print("JOBSRO p311 party hp %s eid %s %s src %s hp %.0f / %.0f (party %s / %s, body %s / %s)" % [nm, str(m.get("entityId", "-")), 
		"seen" if e != null else "far", src, hp, mhp, str(m.get("hp", "-")), str(m.get("maxHp", "-")), 
		str(e.hp) if e != null else "-", str(e.max_hp) if e != null else "-"])





var p348_last: = {}

func p348_fill(d: Dictionary) -> void :
	if not (d.get("members") is Array):
		return
	for m in d.members:
		if not (m is Dictionary):
			continue
		var key: = str(m.get("charId", m.get("name", "")))
		var mhp: = p104_num(m, ["maxHp", "hpMax", "mhp"], 0.0)
		if mhp > 1.0:
			p348_last[key] = {"hp": p104_num(m, ["hp", "curHp", "currentHp"], 0.0), "maxHp": mhp}
			continue
		if bool(m.get("dead", false)) or not p348_last.has(key):
			continue
		m["hp"] = p348_last[key].hp
		m["maxHp"] = p348_last[key].maxHp


var members_invite: = false








var p_seq: = -1
var p_resync_at: = 0

func p_delta(d: Dictionary) -> bool:
	var sq: = int(d.seq) if d.get("seq") != null else -1
	if not (party is Dictionary) or not (d.get("members") is Array):
		p_resync("delta without a party")
		return false
	if p_seq >= 0 and sq >= 0 and sq != p_seq + 1:
		p_resync("seq gap %d -> %d" % [p_seq, sq])
		return false
	if sq >= 0:
		p_seq = sq
	for dm in d.members:
		if not (dm is Dictionary):
			continue
		var m: = member(str(dm.get("charId", "")))
		if m.is_empty():
			p_resync("delta for unknown member %s" % str(dm.get("charId", "")))
			return false
		for k in dm:
			match str(k):
				"charId":
					pass
				"hpPct":
					var mhp: = p104_num(m, ["maxHp", "hpMax", "mhp"], 0.0)
					if mhp <= 1.0:
						mhp = 100.0
						m["maxHp"] = mhp
					m["hp"] = roundf(mhp * clampf(float(dm.hpPct), 0.0, 100.0) / 100.0)
				"mpPct":
					var mmp: = p104_num(m, ["maxMp", "mpMax", "mmp"], 0.0)
					if mmp <= 1.0:
						mmp = 100.0
						m["maxMp"] = mmp
					m["mp"] = roundf(mmp * clampf(float(dm.mpPct), 0.0, 100.0) / 100.0)
				"zone":
					m["zoneId"] = dm.zone
					m["zone"] = dm.zone
				_:
					m[k] = dm[k]
	p348_fill(party)
	Engine.set_meta(&"p208_party", {"d": party, "at": Time.get_ticks_msec(), "char": self_char_id()})
	return true

func p_buffs(d: Dictionary) -> bool:
	if not (party is Dictionary):
		p_resync("buffs without a party")
		return false
	var m: = member(str(d.get("charId", "")))
	if m.is_empty():
		p_resync("buffs for unknown member %s" % str(d.get("charId", "")))
		return false
	m["buffs"] = d.get("buffs", []) if d.get("buffs") is Array else []
	return true

func p_resync(why: String) -> void :
	var now: = Time.get_ticks_msec()
	if now - p_resync_at < 2000:
		return
	p_resync_at = now
	p_seq = -1
	print("JOBSRO party resync (%s)" % why)
	_send("party.resync", {})
