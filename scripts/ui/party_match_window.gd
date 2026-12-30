extends "res://scripts/ui/party_kit.gd"











































const MAX_LEVEL: = 80
const TITLE_MAX: = 40
const ROW_H: = 18.0
const ROW_GAP: = 1.0
const BTN_H: = 26.0

var board = null
var applied_id = null
var form_open: = false
var f_race: = "both"
var f_min: = 1
var f_max: = MAX_LEVEL
var level: = 1
var race: = "chinese"
var title_edit: LineEdit
var min_edit: LineEdit
var max_edit: LineEdit

func _ready() -> void :
	super._ready()
	modal = false
	make_list()
	title_edit = make_edit(TITLE_MAX, "Party title (goal, hunting spot…)")
	title_edit.text_changed.connect( func(_t): redraw())
	min_edit = make_edit(3, "", true)
	max_edit = make_edit(3, "", true)
	min_edit.text_changed.connect( func(t): f_min = _num_of(t);redraw())
	max_edit.text_changed.connect( func(t): f_max = _num_of(t);redraw())
	_seed_from_main()
	pm_ready()

static func _num_of(t: String) -> int:
	var s: = t.strip_edges()
	return int(s) if s.is_valid_int() else 0


func open(_arg = null) -> void :
	if visible:
		return
	_seed_from_main()
	visible = true
	disarm_all()
	_send("party.match", {"op": "sub"})
	_check_form()
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	release_edits()
	for e in [title_edit, min_edit, max_edit, pm_edit]:
		e.visible = false
	pm_drag = {}
	_send("party.match", {"op": "unsub"})
	closed.emit()

func covers(pos: Vector2) -> bool:
	return visible and _win.has_point(pos)

func hides_hud() -> Array:
	return ["chat"]

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"party.matchBoard":
			var rows: Array = (d.rows as Array).duplicate() if d.get("rows") is Array else []
			rows.sort_custom( func(a, b): return int(a.get("matchId", 0)) < int(b.get("matchId", 0)))
			board = rows
			pm_page = clampi(pm_page, 0, pm_pages() - 1)
			applied_id = int(d.appliedMatchId) if d.get("appliedMatchId") != null else null
			p176_msg = ""
		"auth.ok":
			board = null
			applied_id = null
		"zone.init":
			if d.get("self") is Dictionary:
				_seed(d.self)
		"progress.levelUp":
			if d.get("level") != null:
				level = int(d.level)
		"party.update", "party.left":
			pass
		"err":
			if not p176_err(d):
				return
		_:
			return
	_check_form()
	if visible:
		_relayout()

func _seed_from_main() -> void :
	var m = main_node()
	if m == null:
		return
	if m.get("self_info") is Dictionary:
		_seed(m.self_info)
	if m.get("hud") != null and m.hud.get("level") != null and int(m.hud.level) > 0:
		level = int(m.hud.level)

func _seed(s: Dictionary) -> void :
	if s.get("level") != null:
		level = int(s.level)
	if s.get("race") != null:
		race = str(s.race)


func pw():
	if root != null and root.get("windows") is Dictionary and root.windows.has("party"):
		return root.windows.party
	if root != null and root.has_method("win"):
		return root.win("party")
	return null

func party():
	var p = pw()
	return p.party if p != null else null

func is_leader() -> bool:
	var p = pw()
	return p != null and p.is_leader()

func my_match_id():
	var pa = party()
	if pa is Dictionary and pa.get("matchId") != null:
		return int(pa.matchId)
	return null


func _check_form() -> void :
	if form_open and (my_match_id() != null or not is_leader()):
		form_open = false


func blocked_reason(row: Dictionary) -> String:
	if party() != null:
		return "You are already in a party."
	var jr: = p154_job_reason(row)
	if jr != "":
		return jr
	if applied_id != null and int(applied_id) != int(row.get("matchId", 0)):
		return "You already have a pending application."
	if int(row.get("memberCount", 0)) >= int(row.get("maxMembers", 0)):
		return "This party is full."
	if level < int(row.get("minLevel", 1)) or level > int(row.get("maxLevel", 999)):
		return "Your level is outside this party's range."
	var rq: = str(row.get("raceReq", "both"))
	if rq != "both" and rq != race:
		return "This party recruits the other race."
	return ""

func form_levels_ok() -> bool:
	return f_min >= 1 and f_min <= f_max and f_max <= MAX_LEVEL

func form_ok() -> bool:
	var t: = title_edit.text if title_edit != null else ""
	return t.strip_edges().length() >= 1 and t.length() <= TITLE_MAX and form_levels_ok()


func apply_to(match_id: int) -> void :
	_send("party.match", {"op": "apply", "matchId": match_id})

func apply_cancel() -> void :
	_send("party.match", {"op": "applyCancel"})

func unregister() -> void :
	_send("party.match", {"op": "unregister"})

func open_form() -> void :
	pm_form_ensure()
	form_open = true
	title_edit.text = ""
	f_race = "both"
	f_min = 1
	f_max = MAX_LEVEL
	min_edit.text = str(f_min)
	max_edit.text = str(f_max)
	_relayout()

func close_form() -> void :
	form_open = false
	release_edits()
	_relayout()

func submit_form() -> void :
	if not form_ok():
		return
	_send("party.match", {"op": "register", "title": title_edit.text.strip_edges(), "raceReq": f_race, "minLevel": f_min, "maxLevel": f_max})
	close_form()


func _size() -> Vector2:
	return pm_win_size()

func _form_h() -> float:
	return PMF_Y_BTN + (14.0 if not form_levels_ok() else 0.0) + BTN_H + 14.0

func _footer_top() -> float:
	return H - 12.0 - BTN_H

func _layout() -> void :
	var top: = PM_LIST_TOP
	var lh: = PM_PER_PAGE * ROW_H + (PM_PER_PAGE - 1) * ROW_GAP
	list_rect = Rect2(12, top, W - 24, clampf(_footer_top() - 8.0 - PM_PAGER_H - 4.0 - top, ROW_H, lh))
	var n: int = pm_rows().size()
	content_h = maxf(40.0, n * ROW_H + maxi(0, n - 1) * ROW_GAP)
	for e in [title_edit, min_edit, max_edit]:
		e.visible = visible and form_open
	pm_layout()
	pm_form_layout()

func _levels_x() -> float:
	return 12.0


func _draw_window() -> void :
	chrome("Party Match")
	pm_draw_top()
	pm_draw_pager()
	p154_head()
	hline(12, _footer_top() - 6.0, W - 24)
	_draw_footer()

func _draw_footer() -> void :
	var fy: = _footer_top()
	var jw: = p154_join(fy)
	var pa = party()
	var lead: = is_leader()
	var x: = W - 12.0
	var hint: = ""
	if pa != null and not lead:
		hint = "Only the party leader can register the party."
	if pa == null and applied_id == null:
		hint = "Create a party first — the leader can then register it here."
		x -= 104.0
		button(Rect2(x, fy, 104.0, BTN_H), "create", "Create party", "primary", false, 11.0)
		x -= 8.0
	if applied_id != null:
		x -= 130.0
		button(Rect2(x, fy, 130.0, BTN_H), "apply_cancel", "Cancel application", "", false, 11.0)
		x -= 8.0
	if lead and my_match_id() == null:
		x -= 112.0
		button(Rect2(x, fy, 112.0, BTN_H), "register", "Register party", "primary", false, 11.0)
		x -= 8.0
	if lead and my_match_id() != null:
		x -= 100.0
		confirm_button(Rect2(x, fy, 100.0, BTN_H), "unregister", "Unregister", "Unregister?", "danger", false, 11.0)
		x -= 8.0
	if hint != "":
		var lines: = wrap_text(hint, 10.0, 400, x - 16.0 - jw, 2)
		var ly: = fy + BTN_H * 0.5 - (lines.size() * 12.0) * 0.5 + 9.5
		for ln in lines:
			txt(Vector2(14 + jw, ly), ln, 10.0, UiTheme.TEXT_OFF)
			ly += 12.0

func _draw_form() -> void :
	var fw: = PMF_W
	var OS_ = load("res://scripts/ui/orig_skin.gd")
	if not OS_.frame9(_ci, _rc(Rect2(0, 0, fw, _form_h())), "frame/mframe_wnd_", HD_FRAME_S * k, "common/com_bg_tile_a"):
		box(Rect2(0, 0, fw, _form_h()), 6.0, UiTheme.BG, PANEL_BORDER)
	var sc: = 16.5 * HD_FRAME_S
	txt(Vector2(16.0, sc + 12.0 * 0.36), "Register party", 12.0, UiTheme.TEXT, 700)
	var cr: = Rect2(fw - 34.0, sc - 10.0, 20.0, 20.0)
	OS_.art_button(_ci, _rc(cr), "common/com_windowclose", _down == "form_cancel")
	hit_add(Rect2(fw - 44.0, 0.0, 40.0, 30.0), "form_cancel")
	txt(Vector2(12, UiTheme.baseline(PMF_Y_TITLE, BTN_H, 10.0)), "Title", 10.0, UiTheme.TEXT_DIM)

	var y2: = PMF_Y_RACE
	txt(Vector2(12, UiTheme.baseline(y2, BTN_H, 10.0)), "Race", 10.0, UiTheme.TEXT_DIM)
	var opts: = ["chinese", "european", "both"]
	var isz: = 14.0
	for i in 3:
		var r: = Rect2(PMF_X_FIELD + i * 50.0, y2, 46.0, BTN_H)
		var id: = str(opts[i])
		var on: = f_race == id
		box(r, 4.0, Color(1, 1, 1, 0.14) if on else Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.9) if on else Color(1, 1, 1, 0.25), 0.8 if on else 0.5)
		var iy: = r.position.y + (BTN_H - isz) * 0.5
		if id == "both":
			race_icon(Vector2(r.position.x + 7.0, iy), isz, "chinese")
			race_icon(Vector2(r.position.x + 25.0, iy), isz, "european")
		else:
			race_icon(Vector2(r.position.x + 16.0, iy), isz, id)
		hit_add(r, "race:" + id)

	for which in ["min", "max"]:
		var y3: = PMF_Y_MIN if which == "min" else PMF_Y_MAX
		txt(Vector2(12, UiTheme.baseline(y3, BTN_H, 10.0)), "Min level" if which == "min" else "Max level", 10.0, UiTheme.TEXT_DIM)
		button(Rect2(PMF_X_FIELD, y3 + 1.0, 24.0, BTN_H - 2.0), "dec_" + which, "−", "", false, 13.0)
		button(Rect2(PMF_X_FIELD + 26.0 + PMF_EW + 2.0, y3 + 1.0, 24.0, BTN_H - 2.0), "inc_" + which, "+", "", false, 13.0)
	var y4: = PMF_Y_BTN
	if not form_levels_ok():
		txt(Vector2(12, y4 + 10.0), "Max level must be at least the min level.", 10.0, Color(0.9, 0.55, 0.55))
		y4 += 14.0
	var bw: = 96.0
	button(Rect2(fw * 0.5 - bw - 4.0, y4, bw, BTN_H), "submit", "Register", "primary", not form_ok(), 11.0)
	button(Rect2(fw * 0.5 + 4.0, y4, bw, BTN_H), "form_cancel", "Cancel", "", false, 11.0)

func _draw_list() -> void :
	if board is Array and not (board as Array).is_empty():
		p154_list()
		return
	if board == null or (board as Array).is_empty():
		var msg: = "Loading…" if board == null else "No parties are registered right now."
		if p176_msg != "":
			msg = p176_msg
		txt(Vector2(list_rect.position.x, list_rect.position.y + 26.0), msg, 12.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, list_rect.size.x)
		return
	var top: = list_rect.position.y + scroll
	var bot: = top + list_rect.size.y
	var mine = my_match_id()
	for i in (board as Array).size():
		var row: Dictionary = board[i]
		var y: = list_rect.position.y + i * (ROW_H + ROW_GAP)
		if y + ROW_H < top or y > bot:
			continue
		var mid: = int(row.get("matchId", 0))
		var own: bool = mine != null and int(mine) == mid
		var rr: = Rect2(list_rect.position.x, y, list_rect.size.x - 8.0, ROW_H)
		box(rr, 5.0, Color(1, 1, 1, 0.1 if own else 0.035), Color(1, 1, 1, 0.55 if own else 0.14))
		var bw: = 96.0
		var br: = Rect2(rr.end.x - 8.0 - bw, y + (ROW_H - 30.0) * 0.5, bw, 30.0)
		var tx: = rr.position.x + 8.0
		var idtxt: = "#%d" % mid
		txt(Vector2(tx, y + 18.0), idtxt, 11.0, UiTheme.TEXT_OFF)
		tx += tw(idtxt, 11.0) + 8.0
		if row.get("channel") is float or row.get("channel") is int:
			var chtxt: = "CH%d" % int(row.channel)
			txt(Vector2(tx, y + 18.0), chtxt, 11.0, UiTheme.TEXT if int(row.channel) != int(Net.channel) else UiTheme.TEXT_DIM, 700)
			tx += tw(chtxt, 11.0, 700) + 8.0
		txt(Vector2(tx, y + 18.0), fit(str(row.get("title", "")), 13.0, 700, br.position.x - tx - 10.0), 13.0, UiTheme.TEXT, 700)

		var x: = rr.position.x + 8.0
		var ly: = y + 36.0
		var ld: = fit(str(row.get("leaderName", "")), 11.0, 400, 110.0)
		txt(Vector2(x, ly), ld, 11.0, UiTheme.TEXT_DIM)
		x += tw(ld, 11.0) + 8.0
		var rq: = str(row.get("raceReq", "both"))
		if rq == "both":
			race_icon(Vector2(x, ly - 11.0), 14.0, "chinese")
			race_icon(Vector2(x + 16.0, ly - 11.0), 14.0, "european")
			x += 34.0
		else:
			race_icon(Vector2(x, ly - 11.0), 14.0, rq)
			x += 18.0
		var lv: = "Lv %d–%d" % [int(row.get("minLevel", 1)), int(row.get("maxLevel", 1))]
		txt(Vector2(x, ly), lv, 11.0, UiTheme.TEXT_DIM)
		x += tw(lv, 11.0) + 10.0
		var mc: = "%d/%d" % [int(row.get("memberCount", 0)), int(row.get("maxMembers", 0))]
		txt(Vector2(x, ly), mc, 11.0, UiTheme.TEXT_DIM)
		x += tw(mc, 11.0) + 10.0
		if x + badge_w("EXP share") + badge_w("Item share") + 4.0 < br.position.x - 6.0:
			share_badges(Vector2(x, ly - 12.0), bool(row.get("expShare", false)), bool(row.get("itemShare", false)))
		if own:
			txt(Vector2(br.position.x, UiTheme.baseline(br.position.y, br.size.y, 11.0)), "Your party", 11.0, UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
		else:
			var applied: bool = applied_id != null and int(applied_id) == mid
			var reason: = blocked_reason(row)
			button(br, "apply:%d" % mid, "Applied" if applied else "Apply", "", applied or reason != "")


func _on_tap(id: String) -> void :
	if pm_tap(id):
		return
	match id:
		"close":
			close()
			return
		"create":
			var p = pw()
			if p != null:
				p.open_create_dialog(null)
			return
		"apply_cancel":
			apply_cancel()
			return
		"register":
			open_form()
			return
		"unregister":
			if confirm_tap(id):
				unregister()
			return
		"submit":
			submit_form()
			return
		"x:submit":
			if not form_levels_ok():
				_toast("Max level must be at least the min level.")
			return
		"form_cancel":
			close_form()
			return
	if id.begins_with("race:"):
		f_race = id.substr(5)
		redraw()
	elif id.begins_with("dec_") or id.begins_with("inc_"):
		var d: = -1 if id.begins_with("dec_") else 1
		if id.ends_with("min"):
			f_min = clampi(f_min + d, 1, MAX_LEVEL)
			min_edit.text = str(f_min)
		else:
			f_max = clampi(f_max + d, 1, MAX_LEVEL)
			max_edit.text = str(f_max)
		_relayout()
	elif id.begins_with("apply:"):
		apply_to(int(id.substr(6)))
	elif id.begins_with("x:apply:"):
		var mid: = int(id.substr(8))
		for row in (board if board is Array else []):
			if int(row.get("matchId", 0)) == mid:
				var reason: = blocked_reason(row)
				if reason != "":
					_toast(reason)
				return
	elif id.begins_with("row:"):
		p154_sel = int(id.substr(4))
		redraw()
	elif id == "join" and p154_sel >= 0:
		apply_to(p154_sel)
	elif id == "x:join":
		for row in (board if board is Array else []):
			if int(row.get("matchId", 0)) == p154_sel:
				var jr: = blocked_reason(row)
				_toast(jr if jr != "" else "Select a party first.")
	elif id.begins_with("type:"):
		for row in (board if board is Array else []):
			if int(row.get("matchId", 0)) == int(id.substr(5)):
				_toast("EXP: %s  -  Item: %s" % ["shared" if bool(row.get("expShare", false)) else "each one", 
					"shared" if bool(row.get("itemShare", false)) else "each one"])

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == KEY_ESCAPE or ev.keycode == KEY_E):
		if form_open:
			close_form()
		else:
			close()
		get_viewport().set_input_as_handled()










const P154_ROW: = {"no": 10.0, "type": 60.0, "race": 101.0, "name": 150.0, "title": 248.0, "object": 566.0, "num": 619.0, "level": 659.0}
const P154_HEAD: = [["no", 3.0, 48.0, "gil_subj_button08", "No."], ["type", 51.0, 44.0, "gil_subj_button03", "Type"], 
	["race", 92.0, 48.0, "gil_subj_button08", "Race"], ["name", 140.0, 96.0, "gil_subj_button06", "Name"], 
	["title", 236.0, 326.0, "", "Title"], ["object", 562.0, 48.0, "gil_subj_button08", "Object"], 
	["num", 610.0, 44.0, "gil_subj_button03", "Members"], ["level", 651.0, 68.0, "gil_subj_button05", "Level"]]
var p154_sel: = -1

func p154_f() -> float:
	return (list_rect.size.x - 8.0) / 715.0

func p154_head() -> void :
	var y: = PM_LIST_TOP - 20.0
	var cols: = pm_cols()
	for h in PM_HEAD:
		var c: Array = cols[str(h[0])]
		var r: = Rect2(list_rect.position.x + float(c[0]), y, float(c[1]), 18.0)
		var drawn: = false
		if str(h[1]) != "":
			var t: Texture2D = load("res://scripts/ui/orig_skin.gd").tex("orig2/" + str(h[1]))
			if t != null:
				_ci.draw_texture_rect(t, _rc(r), false)
				drawn = true
		else:
			drawn = p153_bar(r, false, true)
		if not drawn:
			box(r, 2.0, Color(0.2, 0.25, 0.35, 0.9))
		var fs: = PM_FS
		while fs > 7.5 and tw(str(h[2]), fs, 700) > r.size.x - 3.0:
			fs -= 0.5
		txt(Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), str(h[2]), fs, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func p154_join(fy: float) -> float:
	if board == null or p154_sel < 0 or party() != null:
		return 0.0
	var row = null
	for rw in (board if board is Array else []):
		if int(rw.get("matchId", 0)) == p154_sel:
			row = rw
	if row == null or (my_match_id() != null and int(my_match_id()) == p154_sel):
		return 0.0
	var applied: bool = applied_id != null and int(applied_id) == p154_sel
	button(Rect2(12.0, fy, 64.0, BTN_H), "join", "Applied" if applied else "Join", "", applied or blocked_reason(row) != "", 11.0)
	return 70.0

static func p154_row_job(row: Dictionary) -> String:
	var j = row.get("job")
	if j == null:
		j = p174_own_job(row)
	if j is Dictionary:
		j = j.get("type", j.get("job", ""))
	return str(j).to_lower() if j != null and str(j).to_lower() in ["thief", "hunter", "trader"] else ""

func p154_my_job() -> String:
	var jc = load("res://scripts/jobs/job_client.gd").instance
	return jc.job_kind() if jc != null and jc.has_method("is_active") and jc.is_active() else ""

func p154_job_reason(row: Dictionary) -> String:
	var jk: = p154_row_job(row)
	var me: = p154_my_job()
	var JCS = load("res://scripts/jobs/job_client.gd")
	if jk != "" and JCS.party_side(me) != JCS.party_side(jk):
		return "Only Thief players in job mode can join this party." if jk == "thief" else "Only Trader and Hunter players in job mode can join this party."
	if jk == "" and me != "":
		return "In job mode you can join only a party of your job."
	return ""

func p154_icon(key: String, r: Rect2) -> void :
	var t: Texture2D = load("res://scripts/ui/orig_skin.gd").tex(key)
	if t != null:
		_ci.draw_texture_rect(t, _rc(r), false)

func p154_list() -> void :
	var top: = list_rect.position.y + scroll
	var bot: = top + list_rect.size.y
	var mine = my_match_id()
	var cols: = pm_cols()
	var pm_r: = pm_rows()
	var fs: = pm_fs()
	var isz: = 13.0
	var OSk = load("res://scripts/ui/orig_skin.gd")
	for i in pm_r.size():
		var row: Dictionary = pm_r[i]
		var y: = list_rect.position.y + i * (ROW_H + ROW_GAP)
		if y + ROW_H < top or y > bot:
			continue
		var mid: = int(row.get("matchId", 0))
		var own: bool = mine != null and int(mine) == mid
		var rr: = Rect2(list_rect.position.x, y, list_rect.size.x, ROW_H)
		if not p153_bar(rr, p154_sel == mid):
			box(rr, 3.0, Color(0, 0, 0, 0.6), Color(1, 1, 1, 0.55 if p154_sel == mid else 0.14))
		hit_add(rr, "row:%d" % mid)
		var by: = UiTheme.baseline(y, ROW_H, fs)
		var tc: = UiTheme.TEXT if not own else Color(1, 1, 1)
		var iy: = y + (ROW_H - isz) * 0.5
		var C: = func(k2: String) -> Rect2: return Rect2(rr.position.x + float(cols[k2][0]), y, float(cols[k2][1]), ROW_H)
		var cr: Rect2 = C.call("no")
		txt(Vector2(cr.position.x, by), str(mid), fs, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)

		cr = C.call("type")
		p154_icon("orig2/pt_association" if bool(row.get("expShare", false)) else "orig2/pt_eachone", Rect2(cr.position.x + 3.0, iy, isz, isz))
		p154_icon("orig2/pt_association" if bool(row.get("itemShare", false)) else "orig2/pt_eachone", Rect2(cr.position.x + 5.0 + isz, iy, isz, isz))
		hit_add(cr, "type:%d" % mid)
		cr = C.call("race")
		var rq: = str(row.get("raceReq", "both"))
		var rx: = cr.position.x + 3.0
		if rq == "both" or rq == "chinese":
			p154_icon("orig2/com_kindred_china", Rect2(rx, iy, isz, isz))
			rx += isz + 2.0
		if rq == "both" or rq == "european":
			p154_icon("orig2/com_kindred_europe", Rect2(rx, iy, isz, isz))
		cr = C.call("name")
		txt(Vector2(cr.position.x + 3.0, by), fit(str(row.get("leaderName", "")), fs, 400, cr.size.x - 6.0), fs, tc)

		cr = C.call("title")
		var px: = cr.position.x + 3.0
		var pe: = cr.end.x - 3.0
		var jk: = p154_row_job(row)
		if jk != "":
			var jp: = "res://assets/ui/menu/job_%s.png" % (jk if jk in ["thief", "trader"] else "hunter")
			var jt0: Texture2D = OSk.small(jp, int(round(isz * k)))
			if jt0 != null:
				_ci.draw_texture_rect(jt0, _rc(Rect2(px, iy, isz, isz)), false)
			px += isz + 2.0
			var jt: = jk.capitalize()
			txt(Vector2(px, by), jt, fs, UiTheme.TEXT, 700)
			px += tw(jt, fs, 700) + 4.0
		if row.get("channel") is float or row.get("channel") is int:
			var chtxt: = "CH%d" % int(row.channel)
			txt(Vector2(px, by), chtxt, fs, UiTheme.TEXT if int(row.channel) != int(Net.channel) else UiTheme.TEXT_DIM, 700)
			px += tw(chtxt, fs, 700) + 4.0
		txt(Vector2(px, by), fit(str(row.get("title", "")), fs, 700 if own else 400, pe - px), fs, tc, 700 if own else 400)

		cr = C.call("object")
		if jk != "":
			var jp2: = "res://assets/ui/menu/job_%s.png" % (jk if jk in ["thief", "trader"] else "hunter")
			var jt1: Texture2D = OSk.small(jp2, int(round(isz * k)))
			if jt1 != null:
				_ci.draw_texture_rect(jt1, _rc(Rect2(cr.get_center().x - isz * 0.5, iy, isz, isz)), false)
		else:
			txt(Vector2(cr.position.x, by), "-", fs, UiTheme.TEXT_OFF, 400, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
		cr = C.call("num")
		txt(Vector2(cr.position.x, by), "%d/%d" % [int(row.get("memberCount", 0)), int(row.get("maxMembers", 0))], fs, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
		cr = C.call("level")
		txt(Vector2(cr.position.x, by), "%d~%d" % [int(row.get("minLevel", 1)), int(row.get("maxLevel", 1))], fs, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)



static func p174_own_job(row: Dictionary):
	var ur = UiRoot.instance
	var pw = ur.windows.get("party") if ur != null and ur.get("windows") is Dictionary else null
	var pt = pw.get("party") if pw != null else null
	if pt is Dictionary and pt.get("matchId") != null and row.get("matchId") != null and int(pt.matchId) == int(row.matchId):
		return pt.get("job")
	return null





var p176_msg: = ""

func p176_err(d: Dictionary) -> bool:
	if not visible:
		return false
	var req: = str(Net.request_of(d.get("q"))) if Net.has_method("request_of") else ""
	if not req.begins_with("party.match") or (board is Array and not (board as Array).is_empty()):
		return false
	var ET = load("res://scripts/ui/err_toast.gd")
	var t: = str(ET.text_of(str(d.get("code", "")), str(d.get("key", "")), d.get("params")))
	p176_msg = t if t != "" else "Busy - try again in a moment."
	return true











const PM_PER_PAGE: = 10
const PM_PAGER_H: = 18.0
const PM_TITLE_H: = 26.0
const PM_SLOP: = 6.0
var pm_page: = 0
var pm_edit: LineEdit
var pm_pos: = Vector2(-1.0, -1.0)
var pm_pos_loaded: = false
var pm_drag: = {}
var pm_is_pc: = -1

func pm_ready() -> void :
	pm_edit = make_edit(6, "Party No.", true)
	pm_edit.text_changed.connect( func(t: String):
		var o: = ""
		for c in t:
			if c >= "0" and c <= "9":
				o += c
		if o != t:
			pm_edit.text = o
			pm_edit.caret_column = o.length()
		redraw())
	pm_edit.text_submitted.connect( func(_t): pm_join())

func pm_pc() -> bool:
	if pm_is_pc < 0:
		pm_is_pc = 1 if get_node_or_null("/root/PcLayer") != null and OS.get_name() == "Windows" else 0
	return pm_is_pc == 1

func pm_pages() -> int:
	var n: int = (board as Array).size() if board is Array else 0
	return maxi(1, int(ceil(n / float(PM_PER_PAGE))))

func pm_rows() -> Array:
	if not (board is Array):
		return []
	var a: int = clampi(pm_page, 0, pm_pages() - 1) * PM_PER_PAGE
	return (board as Array).slice(a, a + PM_PER_PAGE)

func pm_fs() -> float:
	return PM_FS

func pm_layout() -> void :
	if pm_edit == null:
		return
	pm_edit.visible = visible
	if visible:
		place_edit(pm_edit, pm_box_rect(), 10.5)

func pm_box_rect() -> Rect2:
	return Rect2(12.0, 30.0, 84.0, 20.0)

func pm_draw_top() -> void :
	var br: = pm_box_rect()
	button(Rect2(br.end.x + 6.0, br.position.y, 56.0, br.size.y), "pm_join", "Join", "", pm_edit == null or pm_edit.text.strip_edges() == "" or party() != null, 10.5)

func pm_draw_pager() -> void :
	var y: = list_rect.end.y + 4.0
	var lbl: = "%d / %d" % [clampi(pm_page, 0, pm_pages() - 1) + 1, pm_pages()]
	var cx: = W * 0.5
	var lw: = maxf(36.0, tw(lbl, 10.0, 700) + 10.0)
	var bw: = 52.0
	button(Rect2(cx - lw * 0.5 - 4.0 - bw, y, bw, PM_PAGER_H), "pm_prev", "< Prev", "", pm_page <= 0, 10.0)
	button(Rect2(cx + lw * 0.5 + 4.0, y, bw, PM_PAGER_H), "pm_next", "Next >", "", pm_page >= pm_pages() - 1, 10.0)
	txt(Vector2(cx - lw * 0.5, UiTheme.baseline(y, PM_PAGER_H, 10.0)), lbl, 10.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, lw)

func pm_set_page(p: int) -> void :
	p = clampi(p, 0, pm_pages() - 1)
	if p == pm_page:
		return
	pm_page = p
	scroll = 0.0
	_relayout()

func pm_tap(id: String) -> bool:
	match id:
		"pm_prev":
			pm_set_page(pm_page - 1)
		"pm_next":
			pm_set_page(pm_page + 1)
		"pm_join", "x:pm_join":
			pm_join()
		_:
			return false
	return true


func pm_join() -> void :
	if pm_edit == null:
		return
	var t: = pm_edit.text.strip_edges()
	if t == "" or not t.is_valid_int():
		_toast("Enter a party number.")
		return
	var mid: = int(t)
	var row = null
	for rw in (board if board is Array else []):
		if int(rw.get("matchId", 0)) == mid:
			row = rw
	if row == null:
		_toast("There is no party with that number.")
		return
	if my_match_id() != null and int(my_match_id()) == mid:
		_toast("This is your party.")
		return
	if applied_id != null and int(applied_id) == mid:
		_toast("You already applied to this party.")
		return
	var why: = blocked_reason(row)
	if why != "":
		_toast(why)
		return
	p154_sel = mid
	release_edits()
	apply_to(mid)
	redraw()


func pm_scale() -> float:
	return float(load("res://scripts/ui/orig_win.gd").get("pcx_scale"))

func pm_pc_size() -> Vector2:
	return pm_win_size()

func _relayout() -> void :
	if not pm_pc():
		super._relayout()
		return
	if not visible or not is_inside_tree():
		return
	k = pm_pc_k()
	_css = get_viewport_rect().size / k
	var s: = _size()
	W = s.x
	H = s.y
	if not pm_pos_loaded:
		pm_pos_loaded = true
		var cf: = ConfigFile.new()
		if cf.load("user://settings.cfg") == OK and cf.has_section_key("ui", "pm_pos") and cf.get_value("ui", "pm_pos") is Vector2:
			pm_pos = cf.get_value("ui", "pm_pos")
	var p: = pm_pos
	if p.x < 0.0:
		p = ((_css - Vector2(W, H)) * 0.5).round()
	p.x = clampf(p.x, 0.0, maxf(0.0, _css.x - W))
	p.y = clampf(p.y, 0.0, maxf(0.0, _css.y - H))
	_win = Rect2(p * k, Vector2(W, H) * k)
	_layout()
	if list != null:
		list.position = _win.position + list_rect.position * k
		list.size = list_rect.size * k
		scroll = clampf(scroll, 0.0, max_scroll())
	redraw()

func _gui_input(ev: InputEvent) -> void :
	if pm_pc():
		if ev is InputEventScreenTouch:
			if ev.pressed and pm_drag.is_empty() and _down_idx == -1:
				var what: = ""
				var fr: = pm_form_px()
				if form_open and fr.has_point(ev.position) and (ev.position.y - fr.position.y) / k < PM_TITLE_H and hit_at(ev.position) == "form":
					what = "form"
				elif not form_open and _win.has_point(ev.position) and (ev.position.y - _win.position.y) / k < PM_TITLE_H and hit_at(ev.position) == "panel":
					what = "win"
				if what != "":
					release_edits()
					pm_drag = {"idx": ev.index, "at": ev.position, "what": what, 
						"p0": (fr.position if what == "form" else _win.position) / k, "moved": false}
					accept_event()
					return
			if not ev.pressed and not pm_drag.is_empty() and ev.index == int(pm_drag.idx):
				if bool(pm_drag.moved):
					var cf: = ConfigFile.new()
					cf.load("user://settings.cfg")
					if str(pm_drag.what) == "form":
						cf.set_value("ui", "pm_form_pos", pmf_pos)
					else:
						cf.set_value("ui", "pm_pos", pm_pos)
					cf.save("user://settings.cfg")
				pm_drag = {}
				accept_event()
				return
		elif ev is InputEventScreenDrag and not pm_drag.is_empty() and ev.index == int(pm_drag.idx):
			var dl: Vector2 = (ev.position - (pm_drag.at as Vector2)) / k
			accept_event()
			if not bool(pm_drag.moved) and dl.length() < PM_SLOP:
				return
			pm_drag.moved = true
			if str(pm_drag.what) == "form":
				pmf_pos = (pm_drag.p0 as Vector2) + dl
			else:
				pm_pos = (pm_drag.p0 as Vector2) + dl
			_relayout()
			return
	super._gui_input(ev)



const PM_W: = 440.0
const PM_LIST_TOP: = 76.0
const PM_FS: = 9.5
const PM_LV_W: = 138.0
const PM_COLW: = {"no": 30.0, "type": 34.0, "race": 34.0, "name": 72.0, "object": 38.0, "num": 44.0, "level": 44.0}
const PM_HEAD: = [["no", "gil_subj_button08", "No."], ["type", "gil_subj_button03", "Type"], ["race", "gil_subj_button08", "Race"], 
	["name", "gil_subj_button06", "Name"], ["title", "", "Title"], ["object", "gil_subj_button08", "Object"], 
	["num", "gil_subj_button03", "Members"], ["level", "gil_subj_button05", "Level"]]

func pm_cols() -> Dictionary:
	var fixed: = 0.0
	for kk in PM_COLW:
		fixed += float(PM_COLW[kk])
	var tw_: = maxf(60.0, list_rect.size.x - fixed)
	var out: = {}
	var x: = 0.0
	for kk in ["no", "type", "race", "name", "title", "object", "num", "level"]:
		var w: float = tw_ if kk == "title" else float(PM_COLW[kk])
		out[kk] = [x, w]
		x += w
	return out

func pm_win_size() -> Vector2:
	var lh: = PM_PER_PAGE * ROW_H + (PM_PER_PAGE - 1) * ROW_GAP
	var foot: = BTN_H + 12.0
	var w: = maxf(PM_W, roundf(_css.x * PMW_W)) if pm_pc() else PM_W
	return Vector2(minf(w, _css.x - 8.0), minf(_css.y - 16.0, PM_LIST_TOP + lh + 4.0 + PM_PAGER_H + 8.0 + foot))







const PMF_W: = 300.0
const PMF_X_FIELD: = 82.0
const PMF_Y_TITLE: = 36.0
const PMF_EW: = 52.0
const PMF_Y_RACE: = PMF_Y_TITLE + BTN_H + 8.0
const PMF_Y_MIN: = PMF_Y_RACE + BTN_H + 8.0
const PMF_Y_MAX: = PMF_Y_MIN + BTN_H + 6.0
const PMF_Y_BTN: = PMF_Y_MAX + BTN_H + 14.0
var pm_form_ci: Control = null
var pm_fhits: Array = []
var pmf_pos: = Vector2(-1.0, -1.0)
var pmf_pos_loaded: = false

func pm_form_ensure() -> void :
	if pm_form_ci != null:
		return
	pm_form_ci = Control.new()
	pm_form_ci.set_anchors_preset(Control.PRESET_FULL_RECT)
	pm_form_ci.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pm_form_ci.draw.connect(pm_form_draw)
	add_child(pm_form_ci)
	var at: = list.get_index() + 1 if list != null else 0
	move_child(pm_form_ci, at)
	if pm_edit != null:
		move_child(pm_edit, at)

func pm_form_rect() -> Rect2:
	var sz: = Vector2(minf(PMF_W, _css.x - 8.0), minf(_form_h(), _css.y - 8.0))
	if pm_pc() and not pmf_pos_loaded:
		pmf_pos_loaded = true
		var cf: = ConfigFile.new()
		if cf.load("user://settings.cfg") == OK and cf.has_section_key("ui", "pm_form_pos") and cf.get_value("ui", "pm_form_pos") is Vector2:
			pmf_pos = cf.get_value("ui", "pm_form_pos")
	var p: = pmf_pos if pm_pc() and pmf_pos.x >= 0.0 else ((_css - sz) * 0.5).round()
	if not pm_pc() and _edit_focus():
		p.y = 4.0
	p.x = clampf(p.x, 0.0, maxf(0.0, _css.x - sz.x))
	p.y = clampf(p.y, 0.0, maxf(0.0, _css.y - sz.y))
	return Rect2(p, sz)

func pm_form_px() -> Rect2:
	var r: = pm_form_rect()
	return Rect2(r.position * k, r.size * k)

func pm_form_layout() -> void :
	if pm_form_ci != null:
		pm_form_ci.visible = visible and form_open
		pm_form_ci.queue_redraw()
	if not form_open or not visible:
		return
	var o: = pm_form_px().position
	var rows: = [[title_edit, Rect2(PMF_X_FIELD, PMF_Y_TITLE, PMF_W - PMF_X_FIELD - 12.0, BTN_H)], 
		[min_edit, Rect2(PMF_X_FIELD + 26.0, PMF_Y_MIN, PMF_EW, BTN_H)], [max_edit, Rect2(PMF_X_FIELD + 26.0, PMF_Y_MAX, PMF_EW, BTN_H)]]
	for rw in rows:
		var e: LineEdit = rw[0]
		var r: Rect2 = rw[1]
		place_edit(e, r, 11.0)
		e.position = o + r.position * k

func pm_form_draw() -> void :
	pm_fhits.clear()
	if not form_open or not visible:
		return
	_ci = pm_form_ci
	_o = pm_form_px().position
	_draw_form()
	_ci = self
	_o = _win.position

func hit_add(r: Rect2, id: String) -> void :
	if pm_form_ci != null and _ci == pm_form_ci:
		pm_fhits.append([_rc(r), id])
		return
	super.hit_add(r, id)

func hit_at(pos: Vector2) -> String:
	if form_open:
		for i in range(pm_fhits.size() - 1, -1, -1):
			if (pm_fhits[i][0] as Rect2).has_point(pos):
				return str(pm_fhits[i][1])
		return "form" if pm_form_px().has_point(pos) else "backdrop"
	return super.hit_at(pos)

func _has_point(pt: Vector2) -> bool:
	return super._has_point(pt) or (visible and form_open and pm_form_px().has_point(pt))

func redraw() -> void :
	super.redraw()
	if pm_form_ci != null:
		pm_form_ci.queue_redraw()





const PMW_W: = 0.54
const PMW_H: = 0.57

func pm_pc_k() -> float:
	var lh: = PM_PER_PAGE * ROW_H + (PM_PER_PAGE - 1) * ROW_GAP
	var full: = PM_LIST_TOP + lh + 4.0 + PM_PAGER_H + 8.0 + BTN_H + 12.0
	return maxf(0.5, PMW_H * get_viewport_rect().size.y / full)
