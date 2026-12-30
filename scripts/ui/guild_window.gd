extends "res://scripts/ui/party_kit.gd"






















































const PromptScript: = preload("res://scripts/ui/guild_prompt.gd")
const Db: = preload("res://scripts/ui/item_db.gd")

const PERM: = {"INVITE": 1, "KICK": 2, "BANK_WITHDRAW": 4, "NOTICE": 8, "PROMOTE": 16}
const RANKS: = ["master", "officer", "member", "recruit"]
const RANK_LABEL: = {"master": "Master", "officer": "Officer", "member": "Member", "recruit": "Recruit"}
const PERM_ROWS: = [[1, "Invite"], [2, "Kick"], [4, "Bank withdraw"], [8, "Edit notice"]]
const LOG_TEXT: = {"create": "founded the guild", "join": "joined", "leave": "left", "kick": "kicked a member", 
	"promote": "promoted a member", "demote": "demoted a member", "perms": "changed permissions", 
	"notice": "updated the notice", "transfer": "transferred leadership", "level_up": "guild level up!", 
	"deposit_gold": "deposited gold:", "withdraw_gold": "withdrew gold:", "deposit_item": "deposited", 
	"withdraw_item": "withdrew", "disband": "disbanded the guild"}
const LOG_PAGE: = 10
const ROW_H: = 22.0
const ROW_GAP: = 2.0
const LOG_ROW_H: = 26.0
const BTN_H: = 22.0
const SM_H: = 20.0
const CT: = 58.0


var guild = null
var members: Array = []
var my_perms: = 0
var applications: Array = []
var invite = null
var log_state = null
var directory = null
var penalty_until: = 0.0


var tab: = "info"
var selected: = ""
var editing: = false
var log_page: = 0
var prompt: Control = null
var create_edit: LineEdit
var name_edit: LineEdit
var notice_edit: TextEdit

func _ready() -> void :
	super._ready()
	modal = false
	make_list()
	create_edit = make_edit(16, "Guild name")
	create_edit.text_changed.connect( func(_t): redraw())
	create_edit.text_submitted.connect( func(_t): _create_pressed())
	name_edit = make_edit(16, "Character name")
	name_edit.text_changed.connect( func(_t): redraw())
	name_edit.text_submitted.connect( func(_t): _invite_pressed())
	notice_edit = TextEdit.new()
	notice_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	notice_edit.virtual_keyboard_enabled = true
	notice_edit.visible = false
	notice_edit.mouse_filter = Control.MOUSE_FILTER_STOP
	notice_edit.text_changed.connect(_on_notice_typed)
	notice_edit.focus_entered.connect( func(): _relayout.call_deferred())
	notice_edit.focus_exited.connect( func(): _relayout.call_deferred())
	add_child(notice_edit)
	prompt = PromptScript.new()
	prompt.set("gw", self)
	prompt.set("root", root)
	var host: Node = root if root is Node else get_parent()
	if host != null:
		( func(): host.add_child(prompt)).call_deferred()
	_gw_ready()


func open(_arg = null) -> void :
	if visible:
		return
	visible = true
	disarm_all()
	selected = ""
	editing = false
	_relayout()
	if tab == "log" and guild != null:
		_query_log()
	if guild == null:
		_gw_query_all()

func close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	release_edits()
	notice_edit.release_focus()
	for e in [create_edit, name_edit]:
		e.visible = false
	notice_edit.visible = false
	editing = false
	_gw_hide_edits()
	closed.emit()

func covers(pos: Vector2) -> bool:
	return visible and _win.has_point(pos)

func hides_hud() -> Array:
	return ["chat"]


func overlay_covers(pos: Vector2) -> bool:
	return prompt != null and prompt.covers_point(pos)

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			var s = d.get("self")
			if s is Dictionary and s.has("guildPenaltyUntil"):
				penalty_until = float(s.guildPenaltyUntil) if s.guildPenaltyUntil != null else 0.0
			return
		"guild.state":
			set_state(d)
		"guild.invited":
			invite = d
		"guild.left":
			set_state({"guild": null})
			var r: = str(d.get("reason", ""))
			_sys("sys.guild.you_were_kicked" if r == "kicked" else ("sys.guild.was_disbanded" if r == "disbanded" else "sys.guild.you_left"))
			if d.get("penaltyUntil") != null:
				penalty_until = float(d.penaltyUntil)
		"guild.log":
			log_state = d
		"guild.directory":
			directory = d
			if d.get("maxPending") != null:
				gw_mine_max = int(d.maxPending)
		"guild.applications":
			gw_mine = d.get("mine", []) if d.get("mine") is Array else []
			if d.get("max") != null:
				gw_mine_max = int(d.max)
		"sys.notice":
			var nk: = str(d.get("key", ""))
			if visible and (nk.begins_with("sys.guild.apply_") or nk == "sys.guild.recruit_saved" or nk == "sys.guild.too_fast"):
				var pp = d.get("params")
				var pt: = str(pp.get("text", "")) if pp is Dictionary and pp.get("text") != null else ""
				if pt != "":
					_toast(pt)
				if nk in ["sys.guild.apply_sent", "sys.guild.apply_cancelled", "sys.guild.apply_limit", "sys.guild.apply_exists", "sys.guild.apply_closed", "sys.guild.apply_full"] and guild == null:
					_gw_query_all()
			return
		_:
			return
	_state_changed()


func set_state(d: Dictionary) -> void :
	guild = d.get("guild") if d.get("guild") is Dictionary else null
	var has: = guild != null
	members = d.get("members", []) if has and d.get("members") is Array else []
	my_perms = int(d.get("myPerms", 0)) if has and d.get("myPerms") != null else 0
	applications = d.get("applications", []) if has and d.get("applications") is Array else []
	if not has:
		log_state = null
		editing = false
	if selected != "" and member(selected).is_empty():
		selected = ""

func _state_changed() -> void :
	if visible:
		_relayout()
	if prompt != null:
		prompt.call("refresh")

func _sys(key: String, params: = {}) -> void :
	if root != null and root.get("windows") is Dictionary and root.windows.has("chat"):
		var d: = {"key": key}
		if not params.is_empty():
			d.params = params
		root.windows.chat.on_frame("sys.notice", d)


func self_char_id() -> String:
	var m = main_node()
	if m != null and m.get("self_info") is Dictionary:
		return str(m.self_info.get("charId", ""))
	return ""

func member(cid: String) -> Dictionary:
	for m in members:
		if m is Dictionary and str(m.get("charId", "")) == cid:
			return m
	return {}

func me() -> Dictionary:
	return member(self_char_id())

func is_master() -> bool:
	return str(me().get("rank", "")) == "master"

func has_perm(bit: int) -> bool:
	return (my_perms & bit) != 0

func can_invite() -> bool:
	return guild != null and (is_master() or has_perm(PERM.INVITE))

func penalty_active() -> bool:
	return penalty_until > Time.get_unix_time_from_system() * 1000.0

static func rank_idx(r: String) -> int:
	var i: = RANKS.find(r)
	return i if i >= 0 else RANKS.size() - 1

static func name_ok(n: String) -> bool:
	if n.length() < 3 or n.length() > 16 or n.ends_with(" ") or n.contains("  "):
		return false
	return RegEx.create_from_string("^[A-Za-z][A-Za-z0-9 ]*$").search(n) != null

func sorted_members() -> Array:
	var a: = members.duplicate()
	a.sort_custom( func(p, q):
		var dr: = rank_idx(str(p.get("rank", ""))) - rank_idx(str(q.get("rank", "")))
		if dr != 0:
			return dr < 0
		return int(p.get("level", 0)) > int(q.get("level", 0)))
	return a


func sel_actions() -> Dictionary:
	var l: = member(selected)
	var mine: = me()
	var out: = {"any": false, "kick": false, "master": false, "promote": "", "demote": ""}
	if l.is_empty() or selected == self_char_id():
		return out
	var lr: = str(l.get("rank", "recruit"))
	out.kick = has_perm(PERM.KICK) and not mine.is_empty() and rank_idx(lr) > rank_idx(str(mine.get("rank", "recruit")))
	out.master = is_master() and lr != "master"
	out.promote = "member" if lr == "recruit" else ("officer" if lr == "member" else "")
	out.demote = "member" if lr == "officer" else ("recruit" if lr == "member" else "")
	out.any = out.kick or out.master
	return out


func _create_pressed() -> void :
	var n: = create_edit.text.strip_edges()
	if not name_ok(n):
		_toast("3–16 letters or digits, starting with a letter.")
		return
	_send("guild.create", {"name": n})


func _invite_pressed() -> void :
	var n: = name_edit.text.strip_edges()
	if n.length() < 2:
		_toast("Type a character name.")
		return
	_send("guild.manage", {"op": "invite", "name": n})
	name_edit.text = ""
	redraw()


func invite_target(eid: int) -> void :
	if can_invite():
		_send("guild.manage", {"op": "invite", "targetId": eid})

func respond_invite(accept: bool) -> void :
	_send("guild.manage", {"op": "respond", "accept": accept})
	invite = null
	_state_changed()

func expire_invite() -> void :
	invite = null
	_state_changed()

func _query_log() -> void :
	_send("guild.query", {"op": "log", "page": log_page})

func _set_tab(t: String) -> void :
	if t == tab:
		return
	tab = t
	selected = ""
	editing = false
	disarm_all()
	scroll = 0.0
	if t == "log":
		log_page = 0
		_query_log()
	_relayout()

func _on_notice_typed() -> void :
	if notice_edit.text.length() > 500:
		notice_edit.text = notice_edit.text.substr(0, 500)
		notice_edit.set_caret_line(notice_edit.get_line_count() - 1)
		notice_edit.set_caret_column(notice_edit.get_line(notice_edit.get_line_count() - 1).length())


func _size() -> Vector2:
	var w: = minf(GW_W, _css.x - 8.0)
	return Vector2(w, clampf(_css.y - 40.0, 220.0, GW_H))

func _footer_y() -> float:
	return H - 10.0 - BTN_H

func _actions_h() -> float:
	if tab != "members" or selected == "":
		return 0.0
	var a: = sel_actions()
	if not a.any:
		return 0.0
	return SM_H + 6.0 + (26.0 if a.master else 0.0)

func _layout() -> void :
	_gw_place()
	if tab == "apps" and not can_invite():
		tab = "info"
	var in_g: = guild != null and visible
	create_edit.visible = visible and guild == null and gw_tab == "create" and not penalty_active()
	name_edit.visible = in_g and tab == "members" and can_invite()
	notice_edit.visible = in_g and tab == "info" and editing
	list.visible = in_g and not (tab == "info" and editing)
	if create_edit.visible:
		place_edit(create_edit, Rect2(12, CT + 16.0, W - 24 - 110, BTN_H), 13.0)
	_gw_layout_edits(in_g)
	if not in_g:
		list_rect = Rect2(12, 0, W - 24, 0)
		content_h = 0.0
		_gw_layout_noguild()
		return
	var fy: = _footer_y()
	if name_edit.visible:
		place_edit(name_edit, Rect2(12, fy, 110, BTN_H), 12.0)
	match tab:
		"info":
			var top: = CT + 84.0
			var bottom: = fy - 12.0
			if editing:
				var er: = Rect2(12, top, W - 24, bottom - top - SM_H - 6.0)
				_place_text(notice_edit, er)
				list_rect = Rect2(12, top, W - 24, 0)
			else:
				list_rect = Rect2(12, top, W - 24, maxf(20.0, bottom - top))
				content_h = _notice_lines().size() * 17.0 + 12.0
		"members":
			var bottom2: = fy - 10.0 - _actions_h()
			list_rect = Rect2(12, CT, W - 24, maxf(ROW_H, bottom2 - CT))
			var n: = members.size()
			content_h = n * ROW_H + maxi(0, n - 1) * ROW_GAP
		"log":
			var bottom3: = fy - 10.0 - (SM_H + 6.0 if _log_pages() > 1 else 0.0)
			list_rect = Rect2(12, CT, W - 24, maxf(LOG_ROW_H, bottom3 - CT))
			content_h = maxf(1.0, _log_entries().size()) * LOG_ROW_H
		"apps":
			_gw_layout_apps(fy)
	if list != null:
		scroll = clampf(scroll, 0.0, max_scroll())

func _place_text(e: TextEdit, r: Rect2) -> void :
	e.position = _win.position + r.position * k
	e.size = r.size * k
	e.add_theme_font_override("font", UiTheme.font(400))
	e.add_theme_font_size_override("font_size", int(round(12.0 * k)))
	e.add_theme_color_override("font_color", UiTheme.TEXT)
	e.add_theme_color_override("caret_color", UiTheme.TEXT)
	e.add_theme_color_override("selection_color", Color(1, 1, 1, 0.25))
	for st in ["normal", "read_only"]:
		e.add_theme_stylebox_override(st, _edit_box(UiTheme.LINE_SOFT, true))
	e.add_theme_stylebox_override("focus", _edit_box(UiTheme.LINE, false))

func _edit_focus() -> bool:
	return super._edit_focus() or (notice_edit != null and notice_edit.visible and notice_edit.has_focus())


func _draw_window() -> void :
	chrome(("Guild — %s" % str(guild.get("name", ""))) if guild != null else "Guild")
	if guild == null:
		_gw_draw_noguild()
		return
	var gt: = _gw_tabs()
	tabs(Rect2(12, 32, W - 24, 20), gt, tab, 12.0 if gt.size() < 4 else 11.0)
	_gw_tab_badge()
	match tab:
		"info": _draw_info()
		"members": _draw_member_actions()
		"log": _draw_pager()
		"apps": _gw_draw_apps()

	var fy: = _footer_y()
	hline(12, fy - 7.0, W - 24)
	if tab == "members" and can_invite():
		var typed: = name_edit.text.strip_edges().length() >= 2
		button(Rect2(128, fy, 60, BTN_H), "invite", "Invite", "primary", not typed)
	var bw: = 100.0
	var br: = Rect2(W - 12.0 - bw, fy, bw, BTN_H)
	if is_master():
		var alone: = members.size() <= 1
		if not alone and tab != "members":
			var hint: = "All other members must leave first."
			txt(Vector2(14, UiTheme.baseline(fy, BTN_H, 11.0)), fit(hint, 11.0, 400, W - 24.0 - bw - 10.0), 11.0, UiTheme.TEXT_OFF)
		confirm_button(br, "disband", "Disband Guild", "Really disband?", "danger", not alone)
	else:
		confirm_button(br, "leave", "Leave Guild", "Leave? (24h penalty)", "danger")

func _draw_create() -> void :
	if penalty_active():
		var t: = "You recently left a guild — you can join or found one in %s." % dur_text(penalty_until - Time.get_unix_time_from_system() * 1000.0)
		var y: = CT + 16.0
		for ln in wrap_text(t, 12.0, 400, W - 28.0, 3):
			txt(Vector2(14, y), ln, 12.0, Color("#e06a70"))
			y += 17.0
		return
	txt(Vector2(14, CT + 9.0), "Create Guild", 11.0, UiTheme.TEXT_DIM, 700)
	button(Rect2(W - 12.0 - 104.0, CT + 16.0, 104, BTN_H), "create", "Create Guild", "primary", not name_ok(create_edit.text.strip_edges()))
	txt(Vector2(14, CT + 52.0), "3–16 letters or digits, starting with a letter.", 11.0, UiTheme.TEXT_OFF)
	txt(Vector2(14, CT + 64.0), "Creating a guild is currently free.", 11.0, UiTheme.TEXT_OFF)


static func dur_text(ms: float) -> String:
	var t: = maxi(0, int(ceil(ms / 60000.0)))
	var h: = t / 60
	var m: = t % 60
	return "%dh %dm" % [h, m] if h > 0 else "%dm" % m

func _draw_info() -> void :
	var master_m: = member(str(guild.get("masterId", "")))
	var rows: = [["Rating", str(int(guild.get("rating", 0)))], 
		["Members", "%d / %d" % [members.size(), int(guild.get("memberCap", 0))]], 
		["Guild master", str(master_m.get("name", "—")) if not master_m.is_empty() else "—"]]
	var y: = CT
	for r in rows:
		box(Rect2(12, y, W - 24, 18), 3.0, Color(1, 1, 1, 0.03))
		txt(Vector2(20, UiTheme.baseline(y, 18, 12.0)), str(r[0]), 12.0, UiTheme.TEXT_DIM)
		txt(Vector2(20, UiTheme.baseline(y, 18, 12.0)), str(r[1]), 12.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_RIGHT, W - 40.0)
		y += 20.0
	hline(12, CT + 62.0, W - 24)
	txt(Vector2(14, CT + 77.0), "Notice", 11.0, UiTheme.TEXT_DIM, 700)
	if has_perm(PERM.NOTICE) and not editing:
		button(Rect2(W - 12.0 - 52.0, CT + 65.0, 52, 18), "notice_edit", "Edit", "", false, 11.0)
	if editing:
		var by: = _footer_y() - 12.0 - SM_H
		button(Rect2(W - 12.0 - 72.0 - 6.0 - 72.0, by, 72, SM_H), "notice_cancel", "Cancel", "", false, 11.0)
		button(Rect2(W - 12.0 - 72.0, by, 72, SM_H), "notice_save", "Save", "primary", false, 11.0)
	else:
		box(list_rect, 5.0, Color(0, 0, 0, 0.25), Color(1, 1, 1, 0.12))

func _notice_lines() -> PackedStringArray:
	var out: = PackedStringArray()
	var n: = str(guild.get("notice", "")) if guild != null else ""
	for para in n.split("\n"):
		if para.strip_edges() == "":
			out.append("")
			continue
		out.append_array(wrap_text(para, 12.0, 400, W - 24.0 - 20.0))
	return out

func _draw_member_actions() -> void :
	var ah: = _actions_h()
	if ah <= 0.0:
		return
	var a: = sel_actions()
	var y: = list_rect.end.y + 6.0
	var x: = 12.0
	var items: Array = []
	if a.master and a.promote != "":
		items.append(["promote", "Promote", "", ""])
	if a.master and a.demote != "":
		items.append(["demote", "Demote", "", ""])
	if a.master:
		items.append(["transfer", "Make Master", "Hand over leadership?", ""])
	if a.kick:
		items.append(["kick", "Kick", "Really kick?", "danger"])
	for it in items:
		var lbl: String = it[2] if is_armed(str(it[0])) and it[2] != "" else it[1]
		var bw: = maxf(48.0, tw(lbl, 11.0, 700) + 16.0)
		var r: = Rect2(x, y, bw, SM_H)
		if it[2] != "":
			confirm_button(r, str(it[0]), str(it[1]), str(it[2]), str(it[3]), false, 11.0)
		else:
			button(r, str(it[0]), str(it[1]), str(it[3]), false, 11.0)
		x += bw + 6.0
	if a.master:
		var l: = member(selected)
		var px: = 12.0
		var py: = y + SM_H + 4.0
		for pr in PERM_ROWS:
			var w: = 12.0 + 6.0 + tw(str(pr[1]), 11.0) + 12.0
			check(Rect2(px, py, w, 22.0), "perm:%d" % int(pr[0]), str(pr[1]), (int(l.get("perms", 0)) & int(pr[0])) != 0, 11.0)
			px += w

func _log_entries() -> Array:
	var out: Array = []
	if log_state is Dictionary and log_state.get("entries") is Array:
		for e in log_state.entries:
			if e is Dictionary and str(e.get("action", "")) != "level_up":
				out.append(e)
	return out

func _log_pages() -> int:
	var total: = int(log_state.get("total", 0)) if log_state is Dictionary else 0
	return maxi(1, int(ceil(total / float(LOG_PAGE))))

func _draw_pager() -> void :
	var pages: = _log_pages()
	if pages <= 1:
		return
	var y: = list_rect.end.y + 6.0
	var cx: = W * 0.5
	button(Rect2(cx - 110.0, y, 64, SM_H), "log_prev", "‹ Prev", "", log_page <= 0, 11.0)
	txt(Vector2(cx - 40.0, UiTheme.baseline(y, SM_H, 12.0)), "%d / %d" % [log_page + 1, pages], 12.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, 80.0)
	button(Rect2(cx + 46.0, y, 64, SM_H), "log_next", "Next ›", "", log_page >= pages - 1, 11.0)

func _draw_list() -> void :
	if guild == null:
		_gw_draw_noguild_list()
		return
	match tab:
		"apps": _gw_draw_app_rows()
		"info": _draw_notice()
		"members": _draw_members()
		"log": _draw_log()

func _draw_notice() -> void :
	var n: = str(guild.get("notice", "")) if guild != null else ""
	var y: = list_rect.position.y + 6.0 + 12.0
	if n == "":
		txt(Vector2(list_rect.position.x + 10.0, y), "No notice set.", 12.0, UiTheme.TEXT_OFF)
		return
	for ln in _notice_lines():
		txt(Vector2(list_rect.position.x + 10.0, y), ln, 12.0, UiTheme.TEXT)
		y += 17.0

func _draw_members() -> void :
	var ms: = sorted_members()
	var top: = list_rect.position.y + scroll
	var bot: = top + list_rect.size.y
	for i in ms.size():
		var m: Dictionary = ms[i]
		var y: = list_rect.position.y + i * (ROW_H + ROW_GAP)
		if y + ROW_H < top or y > bot:
			continue
		var cid: = str(m.get("charId", ""))
		var rr: = Rect2(list_rect.position.x, y, list_rect.size.x - 8.0, ROW_H)
		var sel: = cid == selected
		var down: = _down == "row:" + cid
		box(rr, 4.0, Color(1, 1, 1, 0.1 if (sel or down) else 0.035), Color(1, 1, 1, 0.8) if sel else Color(1, 1, 1, 0.1), 0.8 if sel else 0.5)
		var cy: = y + ROW_H * 0.5
		var on: = bool(m.get("online", false))
		_ci.draw_circle(_p(Vector2(rr.position.x + 10.0, cy)), 4.0 * k, K_OK if on else Color(0.43, 0.4, 0.35, 0.5))
		var x: = rr.position.x + 20.0
		if m.get("race") != null and str(m.race) != "":
			race_icon(Vector2(x, cy - 6.0), 12.0, str(m.race))
		x += 20.0
		var rank: = str(m.get("rank", "recruit"))
		var bl: = str(RANK_LABEL.get(rank, "Recruit"))
		var bw: = tw(bl, 10.0, 700) + 12.0
		var bx: = rr.end.x - 8.0 - bw
		_rank_badge(Vector2(bx, cy - 7.0), bl, rank)
		var lv: = "Lv %d" % int(m.get("level", 1))
		var lw: = tw(lv, 11.0)
		txt(Vector2(bx - 10.0 - lw, cy + 4.0), lv, 11.0, UiTheme.TEXT_DIM)
		var nm: = fit(str(m.get("name", "")), 12.0, 700, bx - 18.0 - lw - x)
		txt(Vector2(x, cy + 4.5), nm, 12.0, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700)
		hit_add(rr, "row:" + cid)



func _rank_badge(pos: Vector2, label: String, rank: String) -> void :
	var w: = tw(label, 10.0, 700) + 12.0
	var r: = Rect2(pos, Vector2(w, 14.0))
	var fill: = Color(1, 1, 1, 0.04)
	var border: = Color(1, 1, 1, 0.22)
	var tc: = UiTheme.TEXT_OFF
	match rank:
		"master":
			fill = Color(1, 1, 1, 0.14);border = Color(1, 1, 1, 0.9);tc = UiTheme.TEXT
		"officer":
			fill = Color(1, 1, 1, 0.08);border = Color(0.8, 0.82, 0.86, 0.65);tc = Color(0.86, 0.87, 0.9)
		"member":
			fill = Color(1, 1, 1, 0.05);border = Color(1, 1, 1, 0.32);tc = UiTheme.TEXT_DIM
	box(r, 3.0, fill, border)
	txt(Vector2(pos.x, UiTheme.baseline(pos.y, 14.0, 10.0)), label, 10.0, tc, 700, HORIZONTAL_ALIGNMENT_CENTER, w)

func _draw_log() -> void :
	var es: = _log_entries()
	var x: = list_rect.position.x + 4.0
	var mw: = list_rect.size.x - 16.0
	if es.is_empty():
		if log_state is Dictionary:
			txt(Vector2(x, list_rect.position.y + 16.0), "Nothing logged yet.", 11.0, UiTheme.TEXT_OFF)
		return
	var top: = list_rect.position.y + scroll
	var bot: = top + list_rect.size.y
	for i in es.size():
		var e: Dictionary = es[i]
		var y: = list_rect.position.y + i * LOG_ROW_H
		if y + LOG_ROW_H < top or y > bot:
			continue
		txt(Vector2(x, y + 9.0), date_text(float(e.get("at", 0))), 10.0, UiTheme.TEXT_OFF)
		var actor: = str(e.get("actorName", ""))
		var aw: = tw(actor, 12.0, 700)
		txt(Vector2(x, y + 21.0), fit(actor, 12.0, 700, mw * 0.5), 12.0, UiTheme.TEXT, 700)
		txt(Vector2(x + minf(aw, mw * 0.5) + 5.0, y + 21.0), fit(log_line(e), 12.0, 400, mw - minf(aw, mw * 0.5) - 5.0), 12.0, UiTheme.TEXT_DIM)
		if i < es.size() - 1:
			hline(x, y + LOG_ROW_H - 1.0, mw, Color(1, 1, 1, 0.07))


static func log_line(e: Dictionary) -> String:
	var a: = str(e.get("action", ""))
	var s: String = LOG_TEXT.get(a, a)
	if e.get("itemDefId") != null and str(e.itemDefId) != "":
		var nm: = str(Db.def(str(e.itemDefId)).get("name", str(e.itemDefId)))
		s += " " + nm
		if e.get("quantity") != null and int(e.quantity) > 1:
			s += " ×%d" % int(e.quantity)
	if e.get("gold") != null:
		s += " %s" % Db.num(float(e.gold))
	return s


static func date_text(at_ms: float) -> String:
	var bias: = int(Time.get_time_zone_from_system().get("bias", 0))
	var dt: = Time.get_datetime_dict_from_unix_time(int(at_ms / 1000.0) + bias * 60)
	var h: = int(dt.hour)
	var ap: = "AM" if h < 12 else "PM"
	var h12: = h % 12
	if h12 == 0:
		h12 = 12
	return "%d/%d/%d, %d:%02d:%02d %s" % [int(dt.month), int(dt.day), int(dt.year), h12, int(dt.minute), int(dt.second), ap]


func _on_tap(id: String) -> void :
	if _gw_tap(id):
		return
	match id:
		"close":
			close()
			return
		"create", "x:create":
			_create_pressed()
			return
		"invite", "x:invite":
			_invite_pressed()
			return
		"leave":
			if confirm_tap(id):
				_send("guild.manage", {"op": "leave"})
			return
		"disband":
			if confirm_tap(id):
				_send("guild.manage", {"op": "disband"})
			return
		"x:disband":
			_toast("All other members must leave first.")
			return
		"notice_edit":
			editing = true
			notice_edit.text = str(guild.get("notice", "")) if guild != null else ""
			_relayout()
			notice_edit.grab_focus.call_deferred()
			return
		"notice_cancel":
			editing = false
			notice_edit.release_focus()
			_relayout()
			return
		"notice_save":
			_send("guild.manage", {"op": "notice", "text": notice_edit.text.substr(0, 500)})
			editing = false
			notice_edit.release_focus()
			_relayout()
			return
		"promote", "demote":
			var a: = sel_actions()
			var to: String = a.promote if id == "promote" else a.demote
			if a.master and to != "":
				_send("guild.manage", {"op": "setRank", "charId": selected, "rank": to})
			return
		"transfer":
			if confirm_tap(id):
				_send("guild.manage", {"op": "transfer", "charId": selected})
			return
		"kick":
			if confirm_tap(id):
				_send("guild.manage", {"op": "kick", "charId": selected})
				selected = ""
				_relayout()
			return
		"log_prev", "log_next":
			log_page = clampi(log_page + (-1 if id == "log_prev" else 1), 0, _log_pages() - 1)
			scroll = 0.0
			_query_log()
			_relayout()
			return
	if id.begins_with("tab:"):
		_set_tab(id.substr(4))
	elif id.begins_with("row:"):
		var cid: = id.substr(4)
		selected = "" if cid == selected else cid
		disarm_all()
		_relayout()
	elif id.begins_with("perm:"):
		var bit: = int(id.substr(5))
		var l: = member(selected)
		if l.is_empty() or not is_master():
			return
		var p: = int(l.get("perms", 0))
		var on: = (p & bit) == 0
		_send("guild.manage", {"op": "setPerms", "charId": selected, "perms": (p | bit) if on else (p & ~ bit)})


func _unhandled_key_input(ev: InputEvent) -> void :
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	if _edit_focus():
		return
	if visible and (ev.keycode == KEY_ESCAPE or ev.keycode == KEY_G):
		close()
		get_viewport().set_input_as_handled()
		return
	if not visible and ev.keycode == KEY_G and root != null and root.get("top") != null and root.top.visible and not root.window_open():
		root.open_window("guild")
		get_viewport().set_input_as_handled()













const GW_W: = 340.0
const GW_H: = 300.0
const GW_ROW_H: = 22.0
const GW_APP_H: = 30.0
const GW_MSG_MAX: = 60
const GW_INTRO_MAX: = 100
const GW_PAGE: = 10
const GW_APPS_HEAD: = 48.0
const GW_FS: = 0.72

var gw_tab: = "find"
var gw_page: = 0
var gw_mine: Array = []
var gw_mine_max: = 3
var gw_apply_gid: = ""
var gw_intro_edit_on: = false
var gw_search: LineEdit
var gw_msg: LineEdit
var gw_intro: LineEdit
var gw_off: = Vector2.ZERO
var gw_drag: = false
var gw_drag_at: = Vector2.ZERO
var gw_pc_force: = -1
var gw_sel_gid: = ""


func txt(pos: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	super.txt(Vector2(pos.x, pos.y - size * (1.0 - GW_FS) * 0.36), s, size * GW_FS, col, weight, align, width)

func tw(s: String, size: float, weight: = 400) -> float:
	return super.tw(s, size * GW_FS, weight)

func place_edit(e: LineEdit, r: Rect2, fs: = 13.0) -> void :
	super.place_edit(e, r, fs * GW_FS)

func _gw_ready() -> void :
	gw_search = make_edit(16, "Guild name")
	ascii_only(gw_search, true)
	gw_search.text_submitted.connect( func(_t): _gw_search_now())
	gw_msg = make_edit(GW_MSG_MAX, "Message (optional)")
	gw_msg.text_submitted.connect( func(_t): _gw_send_apply())
	gw_intro = make_edit(GW_INTRO_MAX, "One line about your guild")
	gw_intro.text_submitted.connect( func(_t): _gw_save_intro())

func _gw_hide_edits() -> void :
	for e in [gw_search, gw_msg, gw_intro]:
		if e != null:
			e.visible = false
	gw_apply_gid = ""
	gw_intro_edit_on = false
	gw_drag = false

func gw_is_pc() -> bool:
	return gw_pc_force == 1 if gw_pc_force >= 0 else OS.has_feature("pc")


func _gw_query_all() -> void :
	_gw_query_dir()
	_send("guild.query", {"op": "mine"})

func _gw_query_dir() -> void :
	var d: = {"op": "directory", "page": gw_page}
	var s: = gw_search.text.strip_edges() if gw_search != null else ""
	if s != "":
		d["search"] = s
	_send("guild.query", d)

func _gw_search_now() -> void :
	gw_page = 0
	scroll = 0.0
	gw_apply_gid = ""
	gw_sel_gid = ""
	if gw_search != null:
		gw_search.release_focus()
	_gw_query_dir()
	_relayout()

func gw_rows() -> Array:
	if directory is Dictionary and directory.get("guilds") is Array:
		return directory.guilds
	return []

func gw_pages() -> int:
	var total: = int(directory.get("total", 0)) if directory is Dictionary else 0
	return maxi(1, int(ceil(total / float(GW_PAGE))))

func gw_row(gid: String) -> Dictionary:
	for g in gw_rows():
		if g is Dictionary and str(g.get("id", "")) == gid:
			return g
	return {}


func gw_applied() -> Array:
	var out: Array = []
	var seen: = {}
	for a in gw_mine:
		if a is Dictionary:
			seen[str(a.get("guildId", ""))] = true
			out.append(a)
	for g in gw_rows():
		if g is Dictionary and bool(g.get("applied", false)) and not seen.has(str(g.get("id", ""))):
			out.append({"guildId": str(g.get("id", "")), "guildName": str(g.get("name", ""))})
	return out

func gw_has_applied(gid: String) -> bool:
	for a in gw_applied():
		if str(a.get("guildId", "")) == gid:
			return true
	return false


func gw_apply_block(g: Dictionary) -> String:
	var gid: = str(g.get("id", ""))
	if gw_has_applied(gid) or bool(g.get("applied", false)):
		return "applied"
	if g.get("open") != null and not bool(g.open):
		return "closed"
	if bool(g.get("full", false)) or (int(g.get("memberCap", 0)) > 0 and int(g.get("memberCount", 0)) >= int(g.memberCap)):
		return "full"
	if penalty_active():
		return "penalty"
	if gw_applied().size() >= gw_mine_max or (directory is Dictionary and int(directory.get("pending", 0)) >= gw_mine_max):
		return "limit"
	if g.get("canApply") != null and not bool(g.canApply):
		return "closed"
	return ""

func _gw_send_apply() -> void :
	var gid: = gw_apply_gid
	if gid == "" or gw_apply_block(gw_row(gid)) != "":
		return
	var d: = {"op": "apply", "guildId": gid}
	var m: = gw_msg.text.strip_edges().substr(0, GW_MSG_MAX)
	if m != "":
		d["message"] = m
	_send("guild.manage", d)
	gw_mine.append({"guildId": gid, "guildName": str(gw_row(gid).get("name", "")), "at": now_ms()})
	gw_apply_gid = ""
	gw_msg.text = ""
	gw_msg.release_focus()
	_send("guild.query", {"op": "mine"})
	_relayout()

func _gw_cancel(gid: String) -> void :
	_send("guild.manage", {"op": "applyCancel", "guildId": gid})
	gw_mine = gw_mine.filter( func(a): return not (a is Dictionary and str(a.get("guildId", "")) == gid))
	var g: = gw_row(gid)
	if not g.is_empty():
		g["applied"] = false
	_send("guild.query", {"op": "mine"})
	_relayout()


func _gw_tabs() -> Array:
	var t: = [["info", "Info"], ["members", "Members"], ["log", "Log"]]
	if can_invite():
		t.append(["apps", "Applications"])
	return t

func gw_open() -> bool:
	return guild != null and (guild.get("applicationsOpen") == null or bool(guild.applicationsOpen))

func _gw_save_intro() -> void :
	if guild == null or not is_master():
		return
	var t: = gw_intro.text.strip_edges().substr(0, GW_INTRO_MAX)
	_send("guild.manage", {"op": "recruit", "intro": t})
	guild["intro"] = t
	gw_intro_edit_on = false
	gw_intro.release_focus()
	_relayout()

func _gw_respond(cid: String, accept: bool) -> void :
	_send("guild.manage", {"op": "applyRespond", "charId": cid, "accept": accept})
	applications = applications.filter( func(a): return not (a is Dictionary and str(a.get("charId", "")) == cid))
	_relayout()


func _gw_layout_edits(in_g: bool) -> void :
	var show: = visible
	gw_search.visible = show and not in_g and gw_tab == "find"
	gw_msg.visible = show and not in_g and gw_tab == "find" and gw_apply_gid != ""
	gw_intro.visible = show and in_g and tab == "apps" and gw_intro_edit_on and is_master()
	if not gw_intro.visible:
		gw_intro_edit_on = gw_intro_edit_on and show and in_g and tab == "apps"

func _gw_bottom_h() -> float:
	if gw_apply_gid != "":
		return 40.0
	var h: = 0.0
	if gw_sel_gid != "" and str(gw_row(gw_sel_gid).get("intro", "")).strip_edges() != "":
		h += 14.0
	if gw_pages() > 1:
		h += 26.0
	return h

func _gw_find_top() -> float:
	return CT + 40.0 + (14.0 if penalty_active() else 0.0)

func _gw_layout_noguild() -> void :
	if list != null:
		list.visible = visible and gw_tab != "create"
	match gw_tab:
		"find":
			place_edit(gw_search, Rect2(12, CT, W - 24 - 66, 22), 12.0)
			var top: = _gw_find_top()
			var bottom: = H - 10.0 - _gw_bottom_h()
			list_rect = Rect2(12, top, W - 24, maxf(GW_ROW_H, bottom - top))
			var n: = gw_rows().size()
			content_h = n * GW_ROW_H + maxi(0, n - 1) * ROW_GAP
			if gw_msg.visible:
				place_edit(gw_msg, Rect2(12, H - 10.0 - 22.0, W - 24 - 52 - 4 - 56 - 4, 22), 12.0)
		"applied":
			var top2: = CT + 16.0
			list_rect = Rect2(12, top2, W - 24, maxf(GW_ROW_H, H - 10.0 - top2))
			var n2: = gw_applied().size()
			content_h = n2 * GW_ROW_H + maxi(0, n2 - 1) * ROW_GAP
	if list != null:
		list.position = _win.position + list_rect.position * k
		list.size = list_rect.size * k

func _gw_layout_apps(fy: float) -> void :
	var top: = CT + (GW_APPS_HEAD if is_master() else 0.0)
	list_rect = Rect2(12, top, W - 24, maxf(GW_APP_H, fy - 8.0 - top))
	var n: = applications.size()
	content_h = n * GW_APP_H + maxi(0, n - 1) * ROW_GAP
	if gw_intro.visible:
		place_edit(gw_intro, Rect2(12, CT + 24.0, W - 24 - 48 - 4 - 52 - 4, 20), 12.0)


func _gw_draw_noguild() -> void :
	var n: = gw_applied().size()
	tabs(Rect2(12, 32, W - 24, 20), [["find", "Find guild"], ["applied", "Applied (%d)" % n], ["create", "Create"]], gw_tab)
	match gw_tab:
		"find":
			button(Rect2(W - 12.0 - 62.0, CT, 62, 22), "gw_search", "Search", "primary", false, 12.0)
			if penalty_active():
				var t: = "You left a guild - you can apply again in %s." % dur_text(penalty_until - Time.get_unix_time_from_system() * 1000.0)
				txt(Vector2(14, CT + 34.0), fit(t, 11.0, 400, W - 28.0), 11.0, Color("#e06a70"))

			var cols: = _gw_cols()
			var hy: = _gw_find_top() - 4.0
			for c in [["Guild", cols.name], ["Lv", cols.lv], ["Master", cols.master], ["Members", cols.mem]]:
				txt(Vector2(float(c[1]), hy), str(c[0]), 10.0, UiTheme.TEXT_OFF, 700)
			box(list_rect, 4.0, Color(0, 0, 0, 0.22), Color(1, 1, 1, 0.1))
			var ly: = list_rect.position.y + 15.0
			if directory == null:
				txt(Vector2(list_rect.position.x + 8.0, ly), "Loading guilds…", 11.0, UiTheme.TEXT_OFF)
			elif gw_rows().is_empty():
				txt(Vector2(list_rect.position.x + 8.0, ly), "No guild found.", 11.0, UiTheme.TEXT_OFF)
			_gw_draw_find_bottom()
		"applied":
			var head: = "%d / %d open applications · each one expires after 48 h" % [n, gw_mine_max]
			txt(Vector2(14, CT + 9.0), fit(head, 11.0, 400, W - 28.0), 11.0, UiTheme.TEXT_DIM)
			box(list_rect, 4.0, Color(0, 0, 0, 0.22), Color(1, 1, 1, 0.1))
			if n == 0:
				txt(Vector2(list_rect.position.x + 8.0, list_rect.position.y + 15.0), "You have no open applications.", 11.0, UiTheme.TEXT_OFF)
		"create":
			_draw_create()


func _gw_cols() -> Dictionary:
	var x0: = 12.0 + 6.0
	var right: = W - 12.0 - 8.0 - 6.0
	var apply_x: = right - 46.0
	var mem: = apply_x - 8.0 - 40.0
	var master: = mem - 6.0 - 78.0
	var lv: = master - 6.0 - 24.0
	return {"name": x0, "lv": lv, "master": master, "mem": mem, "apply": apply_x, "right": right}

func _gw_draw_find_bottom() -> void :
	var y: = H - 10.0 - 22.0
	if gw_apply_gid != "":
		var nm: = str(gw_row(gw_apply_gid).get("name", ""))
		txt(Vector2(14, y - 5.0), fit("Apply to %s" % nm, 10.5, 700, W - 28.0), 10.5, UiTheme.TEXT_DIM, 700)
		button(Rect2(W - 12.0 - 56.0 - 4.0 - 52.0, y, 52, 22), "gw_send", "Send", "primary", false, 11.0)
		button(Rect2(W - 12.0 - 56.0, y, 56, 22), "gw_unsheet", "Cancel", "", false, 11.0)
		return
	var pages: = gw_pages()
	if pages > 1:
		var cx: = W * 0.5
		var py: = H - 10.0 - 20.0
		button(Rect2(cx - 90.0, py, 52, 20), "gw_prev", "‹ Prev", "", gw_page <= 0, 10.5)
		txt(Vector2(cx - 30.0, UiTheme.baseline(py, 20.0, 11.0)), "%d / %d" % [gw_page + 1, pages], 11.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, 60.0)
		button(Rect2(cx + 38.0, py, 52, 20), "gw_next", "Next ›", "", gw_page >= pages - 1, 10.5)
	var intro: = str(gw_row(gw_sel_gid).get("intro", "")).strip_edges() if gw_sel_gid != "" else ""
	if intro != "":
		var iy: = list_rect.end.y + 11.0
		txt(Vector2(14, iy), fit("%s: %s" % [str(gw_row(gw_sel_gid).get("name", "")), intro], 10.5, 400, W - 28.0), 10.5, UiTheme.TEXT_DIM)

func _gw_draw_noguild_list() -> void :
	match gw_tab:
		"find": _gw_draw_find_rows()
		"applied": _gw_draw_applied_rows()

func _gw_row_box(i: int, sel: bool, h: = GW_ROW_H) -> Rect2:
	var y: = list_rect.position.y + i * (h + ROW_GAP)
	var rr: = Rect2(list_rect.position.x + 2.0, y + 1.0, list_rect.size.x - 10.0, h - 1.0)
	box(rr, 3.0, Color(1, 1, 1, 0.1 if sel else 0.03), Color(1, 1, 1, 0.75) if sel else Color(1, 1, 1, 0.08), 0.8 if sel else 0.5)
	return rr

func _gw_visible(i: int, h: = GW_ROW_H) -> bool:
	var y: = list_rect.position.y + i * (h + ROW_GAP)
	var top: = list_rect.position.y + scroll
	return not (y + h < top or y > top + list_rect.size.y)

func _gw_draw_find_rows() -> void :
	var rows: = gw_rows()
	var cols: = _gw_cols()
	for i in rows.size():
		if not _gw_visible(i) or not (rows[i] is Dictionary):
			continue
		var g: Dictionary = rows[i]
		var gid: = str(g.get("id", ""))
		var rr: = _gw_row_box(i, gid == gw_apply_gid or gid == gw_sel_gid)
		hit_add(rr, "gw_row:" + gid)
		var br: = Rect2(float(cols.apply), rr.position.y + (rr.size.y - 18.0) * 0.5, 46.0, 18.0)
		var block: = gw_apply_block(g)
		match block:
			"", "penalty", "limit":
				var bid: = "gw_apply:" + gid
				hit_add(Rect2(br.position.x - 6.0, rr.position.y, br.size.x + 10.0, rr.size.y), ("x:" if block != "" else "") + bid)
				button(br, bid, "Apply", "primary", block != "", 10.5)
			_:
				var lbl: = {"applied": "Applied", "closed": "Closed", "full": "Full"}.get(block, block) as String
				var w: = badge_w(lbl, 9.5)
				badge(Vector2(br.end.x - w, br.position.y + 2.0), lbl, "strong" if block == "applied" else "muted", 9.5)
		var by: = UiTheme.baseline(rr.position.y, rr.size.y, 11.5)
		txt(Vector2(float(cols.name), by), fit(str(g.get("name", "")), 11.5, 700, float(cols.lv) - float(cols.name) - 6.0), 11.5, UiTheme.TEXT, 700)
		txt(Vector2(float(cols.lv), by), str(int(g.get("level", 1))), 11.0, UiTheme.TEXT_DIM)
		txt(Vector2(float(cols.master), by), fit(str(g.get("masterName", "—")), 11.0, 400, 76.0), 11.0, UiTheme.TEXT_DIM)
		txt(Vector2(float(cols.mem), by), "%d/%d" % [int(g.get("memberCount", 0)), int(g.get("memberCap", 32))], 11.0, UiTheme.TEXT_DIM)

func _gw_draw_applied_rows() -> void :
	var rows: = gw_applied()
	for i in rows.size():
		if not _gw_visible(i):
			continue
		var a: Dictionary = rows[i]
		var gid: = str(a.get("guildId", ""))
		var rr: = _gw_row_box(i, false)
		var br: = Rect2(rr.end.x - 6.0 - 60.0, rr.position.y + (rr.size.y - 18.0) * 0.5, 60.0, 18.0)
		hit_add(Rect2(br.position.x - 6.0, rr.position.y, br.size.x + 10.0, rr.size.y), "gw_cancel:" + gid)
		confirm_button(br, "gw_cancel:" + gid, "Withdraw", "Sure?", "", false, 10.5)
		var x: = rr.position.x + 6.0
		var by: = UiTheme.baseline(rr.position.y, rr.size.y, 11.5)
		var nm: = fit(str(a.get("guildName", a.get("name", ""))), 11.5, 700, (br.position.x - x) * 0.5)
		txt(Vector2(x, by), nm, 11.5, UiTheme.TEXT, 700)
		var sub: = "waiting for the master"
		if a.get("expiresAt") != null:
			sub += " · expires in %s" % dur_text(float(a.expiresAt) - now_ms())
		var sx: = x + tw(nm, 11.5, 700) + 8.0
		txt(Vector2(sx, by), fit(sub, 10.5, 400, br.position.x - 6.0 - sx), 10.5, UiTheme.TEXT_OFF)

func _gw_tab_badge() -> void :
	var n: = applications.size()
	if n <= 0 or not can_invite():
		return
	var items: = _gw_tabs()
	var cnt: = items.size()
	var w: = (W - 24.0 - 4.0 * (cnt - 1)) / float(cnt)
	var tr: = Rect2(12.0 + (cnt - 1) * (w + 4.0), 32.0, w, 20.0)
	var lbl: = str(n) if n < 100 else "99+"
	var bw: = maxf(12.0, tw(lbl, 11.0, 700) + 6.0)
	var r: = Rect2(tr.end.x - bw - 1.0, tr.position.y - 4.0, bw, 12.0)
	box(r, 6.0, DANGER_BG, Color(0.9, 0.42, 0.45, 0.9))
	txt(Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 11.0)), lbl, 11.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _gw_draw_apps() -> void :
	if is_master():
		check(Rect2(12, CT, 200, 20), "gw_open", "Accepting applications", gw_open(), 12.0)
		var iy: = CT + 24.0
		if gw_intro_edit_on:
			button(Rect2(W - 12.0 - 52.0 - 4.0 - 48.0, iy, 48, 20), "gw_intro_save", "Save", "primary", false, 10.5)
			button(Rect2(W - 12.0 - 52.0, iy, 52, 20), "gw_intro_cancel", "Cancel", "", false, 10.5)
		else:
			var intro: = str(guild.get("intro", "")).strip_edges()
			var t: = ("Intro: " + intro) if intro != "" else "Intro: (none - players see it in Find guild)"
			txt(Vector2(14, UiTheme.baseline(iy, 20, 11.0)), fit(t, 11.0, 400, W - 28.0 - 56.0), 11.0, UiTheme.TEXT_DIM if intro != "" else UiTheme.TEXT_OFF)
			button(Rect2(W - 12.0 - 48.0, iy, 48, 20), "gw_intro_edit", "Edit", "", false, 10.5)
	box(list_rect, 4.0, Color(0, 0, 0, 0.22), Color(1, 1, 1, 0.1))
	if applications.is_empty():
		var t2: = "No applications." if gw_open() else "Applications are closed."
		txt(Vector2(list_rect.position.x + 8.0, list_rect.position.y + 15.0), t2, 11.0, UiTheme.TEXT_OFF)

func _gw_draw_app_rows() -> void :
	for i in applications.size():
		if not _gw_visible(i, GW_APP_H) or not (applications[i] is Dictionary):
			continue
		var a: Dictionary = applications[i]
		var cid: = str(a.get("charId", ""))
		var rr: = _gw_row_box(i, false, GW_APP_H)
		var by: = rr.position.y + (rr.size.y - 18.0) * 0.5
		var rj: = Rect2(rr.end.x - 6.0 - 48.0, by, 48.0, 18.0)
		var ac: = Rect2(rj.position.x - 4.0 - 50.0, by, 50.0, 18.0)
		hit_add(Rect2(ac.position.x - 4.0, rr.position.y, ac.size.x + 6.0, rr.size.y), "gw_acc:" + cid)
		hit_add(Rect2(rj.position.x - 2.0, rr.position.y, rj.size.x + 8.0, rr.size.y), "gw_rej:" + cid)
		button(ac, "gw_acc:" + cid, "Accept", "primary", false, 10.5)
		button(rj, "gw_rej:" + cid, "Reject", "", false, 10.5)
		var x: = rr.position.x + 6.0
		if a.get("race") != null and str(a.race) != "":
			race_icon(Vector2(x, rr.position.y + 3.0), 11.0, str(a.race))
			x += 15.0
		var right: = ac.position.x - 6.0
		var lv: = "Lv %d" % int(a.get("level", 1))
		var cls: = str(a.get("className", a.get("cls", ""))).strip_edges()
		if cls != "":
			lv += " · " + cls
		var nm: = fit(str(a.get("name", "")), 11.5, 700, maxf(30.0, right - x - tw(lv, 10.5) - 6.0))
		txt(Vector2(x, rr.position.y + 12.0), nm, 11.5, UiTheme.TEXT, 700)
		txt(Vector2(x + tw(nm, 11.5, 700) + 6.0, rr.position.y + 12.0), fit(lv, 10.5, 400, maxf(10.0, right - x - tw(nm, 11.5, 700) - 6.0)), 10.5, UiTheme.TEXT_DIM)
		var msg: = str(a.get("message", "")).strip_edges()
		var mx: = rr.position.x + 6.0
		txt(Vector2(mx, rr.position.y + 24.0), fit(("\"%s\"" % msg) if msg != "" else "No message", 10.0, 400, right - mx), 10.0, UiTheme.TEXT_DIM if msg != "" else UiTheme.TEXT_OFF)


func _gw_tap(id: String) -> bool:
	if guild == null and id.begins_with("tab:"):
		var t: = id.substr(4)
		if t != gw_tab:
			gw_tab = t
			gw_apply_gid = ""
			gw_sel_gid = ""
			scroll = 0.0
			disarm_all()
			release_edits()
			if t != "create":
				_gw_query_all()
			_relayout()
		return true
	if id == "gw_search" or id == "x:gw_search":
		_gw_search_now()
		return true
	if id.begins_with("gw_apply:"):
		gw_apply_gid = id.substr(9)
		gw_sel_gid = gw_apply_gid
		gw_msg.text = ""
		_relayout()
		return true
	if id.begins_with("x:gw_apply:"):
		match gw_apply_block(gw_row(id.substr(11))):
			"penalty":
				_toast("You left a guild recently - you can apply again in %s." % dur_text(penalty_until - Time.get_unix_time_from_system() * 1000.0))
			"limit":
				_toast("You can have %d open applications. Withdraw one first." % gw_mine_max)
		return true
	if id.begins_with("gw_row:"):
		var g2: = id.substr(7)
		gw_sel_gid = "" if gw_sel_gid == g2 else g2
		_relayout()
		return true
	match id:
		"gw_send":
			_gw_send_apply()
			return true
		"gw_unsheet":
			gw_apply_gid = ""
			gw_msg.release_focus()
			_relayout()
			return true
		"gw_prev", "gw_next":
			gw_page = clampi(gw_page + (-1 if id == "gw_prev" else 1), 0, gw_pages() - 1)
			scroll = 0.0
			gw_apply_gid = ""
			gw_sel_gid = ""
			_gw_query_dir()
			_relayout()
			return true
		"gw_open":
			if guild != null and is_master():
				var on: = not gw_open()
				_send("guild.manage", {"op": "recruit", "open": on})
				guild["applicationsOpen"] = on
				redraw()
			return true
		"gw_intro_edit":
			if guild != null and is_master():
				gw_intro_edit_on = true
				gw_intro.text = str(guild.get("intro", ""))
				_relayout()
				gw_intro.grab_focus.call_deferred()
			return true
		"gw_intro_save":
			_gw_save_intro()
			return true
		"gw_intro_cancel":
			gw_intro_edit_on = false
			gw_intro.release_focus()
			_relayout()
			return true
	if id.begins_with("gw_cancel:"):
		if confirm_tap(id):
			_gw_cancel(id.substr(10))
		return true
	if id.begins_with("gw_acc:") or id.begins_with("gw_rej:"):
		_gw_respond(id.substr(7), id.begins_with("gw_acc:"))
		return true
	return false


func _gw_place() -> void :
	if not gw_is_pc():
		return
	var base: = Vector2(maxf(4.0, roundf((_css.x - W) * 0.5)), maxf(4.0, roundf((_css.y - H) * 0.5)))
	var p: = base + gw_off
	p.x = clampf(p.x, 0.0, maxf(0.0, _css.x - W))
	p.y = clampf(p.y, 0.0, maxf(0.0, _css.y - H))
	gw_off = p - base
	_win.position = p * k

func _gui_input(ev: InputEvent) -> void :
	if visible and gw_is_pc() and _gw_drag_input(ev):
		return
	super._gui_input(ev)

func _gw_drag_input(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			var title: = Rect2(_win.position, Vector2(_win.size.x, 30.0 * k))
			if title.has_point(ev.position) and hit_at(ev.position) == "panel":
				gw_drag = true
				gw_drag_at = ev.position
				accept_event()
				return true
		elif gw_drag:
			gw_drag = false
			accept_event()
			return true
		return false
	if gw_drag and ev is InputEventMouseMotion:
		gw_off += (ev.position - gw_drag_at) / k
		gw_drag_at = ev.position
		_relayout()
		accept_event()
		return true
	return false


func check(r: Rect2, id: String, label: String, on: bool, fs: = 12.0) -> void :
	var s: = 12.0
	var b: = Rect2(r.position.x, r.position.y + (r.size.y - s) * 0.5, s, s)
	box(b, 2.0, Color(1, 1, 1, 0.9) if on else Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.75))
	if on:
		var a: = _p(b.position + Vector2(2.6, 6.0))
		var m: = _p(b.position + Vector2(5.1, 8.6))
		var c: = _p(b.position + Vector2(9.4, 3.4))
		_ci.draw_polyline(PackedVector2Array([a, m, c]), Color(0.06, 0.065, 0.075), maxf(1.2, 1.5 * k), true)
	txt(Vector2(b.end.x + 6.0, UiTheme.baseline(r.position.y, r.size.y, fs)), label, fs, UiTheme.TEXT, 400)
	hit_add(r, id)
