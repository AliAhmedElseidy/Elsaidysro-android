extends "res://scripts/ui/party_kit.gd"













































const UNIT: = 720720.0
const ROW_GAP: = 8.0
const PAD: = 8.0
const BTN_H: = 30.0
const BTN_W: = 92.0

var catalog: Array = []
var mine: Array = []
var tab: = "mine"
var level: = 1
var claiming: = {}
var _rows: Array = []
var _row_w: = 0.0

func _ready() -> void :
	super._ready()
	modal = true
	make_list()
	_seed_from_main()


func open(_arg = null) -> void :
	if visible:
		return
	_seed_from_main()
	if mine_count() == 0:
		tab = "available"
	visible = true
	disarm_all()
	_relayout()
	_want_tick(true, 30.0)

func close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	_want_tick(false)
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["chat"]

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			if d.get("self") is Dictionary and d.self.get("level") != null:
				level = int(d.self.level)
			return
		"progress.levelUp":
			if d.get("level") != null:
				level = int(d.level)
		"quest.catalog":
			catalog = d.available if d.get("available") is Array else []
		"quest.state":
			mine = d.mine if d.get("mine") is Array else []
			claiming.clear()
			_sync_dot()
		"quest.progress":
			apply_progress(str(d.get("questId", "")), int(d.get("units", 0)), str(d.get("state", "active")))
		"auth.ok":
			catalog = []
			mine = []
			claiming.clear()
			_sync_dot()
		_:
			return
	_changed()

func apply_progress(qid: String, units: int, state: String) -> void :
	var out: Array = []
	for e in mine:
		if e is Dictionary and str(e.get("def", {}).get("id", "")) == qid:
			var n: Dictionary = (e as Dictionary).duplicate()
			n.units = units
			n.state = state
			out.append(n)
			claiming.erase(qid)
		else:
			out.append(e)
	mine = out
	_sync_dot()

func _seed_from_main() -> void :
	var m = main_node()
	if m == null:
		return
	if m.get("hud") != null and m.hud.get("level") != null and int(m.hud.level) > 0:
		level = int(m.hud.level)
	elif m.get("self_info") is Dictionary and m.self_info.get("level") != null:
		level = int(m.self_info.level)

func mine_count() -> int:
	var n: = 0
	for e in mine:
		if e is Dictionary and str(e.get("state", "")) != "claimed":
			n += 1
	return n

func any_completed() -> bool:
	for e in mine:
		if e is Dictionary and str(e.get("state", "")) == "completed":
			return true
	return false

func _sync_dot() -> void :
	if root != null and root.get("minimap") != null and root.minimap.has_method("set_quest_dot"):
		root.minimap.set_quest_dot(any_completed())

func _changed() -> void :
	if visible:
		_layout_rows()
		redraw()

func _on_tick() -> void :
	if visible:
		redraw()


func accept_quest(qid: String) -> void :
	_send("quest.accept", {"questId": qid})

func claim(qid: String) -> void :
	claiming[qid] = true
	_send("quest.claim", {"questId": qid})
	redraw()

func abandon(qid: String) -> void :
	_send("quest.abandon", {"questId": qid})


static func mob_label(def: Dictionary) -> String:
	var n: = str(def.get("mobName", def.get("mobId", "")))
	if def.get("mobLevel") != null:
		return "%s (Lv %d)" % [n, int(def.mobLevel)]
	return n

static func objective(def: Dictionary) -> String:
	if def.get("mobId") == null and def.get("mobName") == null:
		return p213_band_text(def)
	return "Hunt %d × %s" % [int(def.get("count", 0)), mob_label(def)]

static func repeat_text(def: Dictionary) -> String:
	var r = def.get("repeat")
	if r is Dictionary:
		if str(r.get("type", "")) == "cooldown":
			return " · repeatable (%sh)" % _numtxt(r.get("hours", 0))
		if str(r.get("type", "")) == "unlimited":
			return " · repeatable"
	return ""

static func progress_text(units: float, count: int) -> String:
	var n: = units / UNIT
	var ks: = str(int(n)) if is_equal_approx(n, roundf(n)) else "%.2f" % n
	return "%s / %d" % [ks, count]

static func dur_text(ms: float) -> String:
	if ms <= 0.0:
		return "Expired"
	var t: = int(floor(ms / 60000.0))
	var d: = int(floor(t / 1440.0))
	var h: = int(floor((t % 1440) / 60.0))
	if d > 0:
		return "%dd %dh" % [d, h]
	if h > 0:
		return "%dh %dm" % [h, t % 60]
	return "%dm" % maxi(t, 1)

static func _numtxt(v) -> String:
	var f: = float(v)
	return str(int(f)) if is_equal_approx(f, roundf(f)) else str(f)

static func num(v) -> String:
	var n: = int(round(float(v)))
	var s: = str(absi(n))
	var out: = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func rewards(def: Dictionary) -> Array:
	var r: Dictionary = def.get("rewards", {}) if def.get("rewards") is Dictionary else {}
	var out: Array = []
	if r.get("gold") != null:
		out.append(["%sg" % num(r.gold), ""])
	if r.get("xp") != null:
		out.append(["%s XP" % num(r.xp), ""])
	if r.get("sp") != null:
		out.append(["%s SP" % num(r.sp), ""])
	for it in (r.get("items", []) if r.get("items") is Array else []):
		if not (it is Dictionary):
			continue
		var Db = load("res://scripts/ui/item_db.gd")
		var d: Dictionary = Db.def(str(it.get("itemDefId", "")))
		var nm: = str(d.get("name", it.get("name", it.get("itemDefId", ""))))
		out.append(["%s ×%d" % [nm, int(it.get("qty", 1))], str(it.get("itemDefId", ""))])
	return out

func title_of(def: Dictionary) -> String:
	return str(def.get("title", def.get("id", "")))


func _size() -> Vector2:
	return Vector2(minf(600.0, _css.x - 8.0), clampf(_css.y - 16.0, 220.0, 360.0))

func _layout() -> void :
	list_rect = Rect2(12, 92, W - 24, H - 92 - 10)
	_layout_rows()

func _layout_rows() -> void :
	_rows.clear()
	_row_w = list_rect.size.x - 8.0
	var y: = list_rect.position.y
	var src: Array = catalog if tab == "available" else mine
	for e in src:
		if not (e is Dictionary):
			continue
		var h: = _row_h(e)
		_rows.append({"y": y, "h": h, "e": e})
		y += h + ROW_GAP
	content_h = maxf(0.0, y - list_rect.position.y - ROW_GAP)
	if _rows.is_empty():
		content_h = 40.0
	scroll = clampf(scroll, 0.0, max_scroll())

func _desc_lines(def: Dictionary) -> PackedStringArray:
	return wrap_text(str(def.get("description", "")), 11.0, 400, _row_w - 2.0 * PAD, 2)

func _row_h(e: Dictionary) -> float:
	if tab == "available":
		var n: = _desc_lines(e).size()
		return PAD + 18.0 + n * 14.0 + 20.0 + BTN_H + PAD
	if str(e.get("state", "")) == "claimed":
		return PAD + 18.0 + 18.0 + PAD - 2.0
	return PAD + 18.0 + 18.0 + 14.0 + BTN_H + PAD


func _draw_window() -> void :
	chrome("Quests")
	tabs(Rect2(12, 54, W - 24, 30), [["mine", "My Quests (%d)" % mine_count()], ["available", "Available (%d)" % catalog.size()]], tab)

func _draw_list() -> void :
	if _rows.is_empty():
		var msg: = "Nothing here at your level — come back after you've grown a little." if tab == "available" else "No quests yet — check the Available tab."
		txt(Vector2(list_rect.position.x + 4.0, list_rect.position.y + 20.0), fit(msg, 12.0, 400, list_rect.size.x - 8.0), 12.0, UiTheme.TEXT_DIM)
		return
	var top: = list_rect.position.y + scroll
	var bot: = top + list_rect.size.y
	for r in _rows:
		if float(r.y) + float(r.h) < top or float(r.y) > bot:
			continue
		if tab == "available":
			_draw_available(r)
		elif str(r.e.get("state", "")) == "claimed":
			_draw_claimed(r)
		else:
			_draw_mine(r)

func _row_box(r: Dictionary, dim: = false) -> Rect2:
	var rr: = Rect2(list_rect.position.x, float(r.y), _row_w, float(r.h))
	if p155_row(rr, dim):
		return rr
	box(rr, 8.0, Color(1, 1, 1, 0.02 if dim else 0.035), Color(1, 1, 1, 0.14 if dim else 0.24))
	return rr

func _head(rr: Rect2, title: String, right: String, right_col: Color, dim: = false) -> void :
	var x: = rr.position.x + PAD
	var y: = rr.position.y + PAD
	var rw: = tw(right, 11.0) if right != "" else 0.0
	var tc: = UiTheme.TEXT if not dim else UiTheme.TEXT_DIM
	var ft: = fit(title, 13.0, 700, rr.size.x - 2.0 * PAD - rw - 12.0)
	p155_title_bar(Rect2(x - 4.0, rr.position.y + 4.0, minf(tw(ft, 13.0, 700) + 18.0, rr.size.x - 2.0 * PAD - rw - 4.0), 20.0))
	txt(Vector2(x, y + 13.0), ft, 13.0, tc, 700)
	if right != "":
		txt(Vector2(rr.position.x, y + 13.0), right, 11.0, right_col, 400, HORIZONTAL_ALIGNMENT_RIGHT, rr.size.x - PAD)

func _rewards_line(def: Dictionary, x: float, y: float, maxw: float, dim: = false) -> void :
	var col: = Color(0.82, 0.83, 0.86) if not dim else UiTheme.TEXT_OFF
	var cx: = x
	var Db = load("res://scripts/ui/item_db.gd")
	for rw in rewards(def):
		var s: String = rw[0]
		var iid: String = rw[1]
		var need: = tw(s, 12.0) + (22.0 if iid != "" else 0.0)
		if cx + need > x + maxw:
			var room: = x + maxw - cx - (22.0 if iid != "" else 0.0)
			if room < 56.0:
				txt(Vector2(cx, y), "…", 12.0, col)
				return
			var cut: = s.rfind(" ×")
			if iid != "" and cut > 0:
				var q: = s.substr(cut)
				s = fit(s.substr(0, cut), 12.0, 400, room - tw(q, 12.0)) + q
			else:
				s = fit(s, 12.0, 400, room)
		if iid != "":
			var tex: Texture2D = plain_tex(Db.icon_tex(iid))
			if tex != null:
				_ci.draw_texture_rect(tex, _rc(Rect2(cx, y - 14.0, 18.0, 18.0)), false)
			else:
				box(Rect2(cx, y - 14.0, 18.0, 18.0), 3.0, Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.2))
			cx += 22.0
		txt(Vector2(cx, y), s, 12.0, col)
		cx += tw(s, 12.0) + 12.0

func _draw_available(r: Dictionary) -> void :
	var def: Dictionary = r.e
	var rr: = _row_box(r)
	var qid: = str(def.get("id", ""))
	p155_key = "lightgreen"
	_head(rr, title_of(def), "Lv %d–%d" % [int(def.get("minLevel", 1)), int(def.get("maxLevel", 1))], UiTheme.TEXT_DIM)
	var x: = rr.position.x + PAD
	var y: = rr.position.y + PAD + 18.0
	for ln in _desc_lines(def):
		txt(Vector2(x, y + 11.0), ln, 11.0, UiTheme.TEXT_DIM)
		y += 14.0
	var obj: = objective(def)
	txt(Vector2(x, y + 14.0), obj, 12.0, UiTheme.TEXT)
	var rep: = repeat_text(def)
	if rep != "":
		txt(Vector2(x + tw(obj, 12.0), y + 14.0), rep, 12.0, UiTheme.TEXT_OFF)
	y += 20.0
	var br: = Rect2(rr.end.x - PAD - BTN_W, y, BTN_W, BTN_H)
	var ok: = level >= int(def.get("minLevel", 1)) and level <= int(def.get("maxLevel", 999))
	_rewards_line(def, x, y + BTN_H * 0.5 + 12.0 * 0.36, br.position.x - x - 8.0)
	button(br, "accept:" + qid, "Accept", "", not ok)

func _draw_mine(r: Dictionary) -> void :
	var e: Dictionary = r.e
	var def: Dictionary = e.get("def", {}) if e.get("def") is Dictionary else {}
	var qid: = str(def.get("id", ""))
	var done: = str(e.get("state", "")) == "completed"
	var rr: = _row_box(r)
	var right: = "complete!" if done else progress_text(float(e.get("units", 0)), int(def.get("count", 0)))
	p155_key = "green" if done else "blue"
	_head(rr, title_of(def), right, K_OK if done else UiTheme.TEXT_DIM)
	var x: = rr.position.x + PAD
	var y: = rr.position.y + PAD + 18.0
	txt(Vector2(x, y + 13.0), objective(def), 12.0, UiTheme.TEXT)
	y += 18.0
	var pct: = minf(100.0, float(e.get("units", 0)) / maxf(1.0, float(e.get("targetUnits", 1))) * 100.0)
	if not p155_progress(Rect2(x, y - 1.0, rr.size.x - 2.0 * PAD, 12.0), pct, done):
		bar(Rect2(x, y + 1.0, rr.size.x - 2.0 * PAD, 8.0), pct, K_OK if done else Color(0.84, 0.85, 0.88, 0.9))
	y += 14.0
	var ab: = Rect2(rr.end.x - PAD - BTN_W, y, BTN_W, BTN_H)
	var cl: = Rect2(ab.position.x - 8.0 - BTN_W, y, BTN_W, BTN_H)
	_rewards_line(def, x, y + BTN_H * 0.5 + 12.0 * 0.36, cl.position.x - x - 8.0)
	button(cl, "claim:" + qid, "Claim", "primary", not done or claiming.has(qid))
	confirm_button(ab, "abandon:" + qid, "Abandon", "Really abandon?", "", false, 12.0 if not is_armed("abandon:" + qid) else 10.5)

func _draw_claimed(r: Dictionary) -> void :
	var e: Dictionary = r.e
	var def: Dictionary = e.get("def", {}) if e.get("def") is Dictionary else {}
	var rr: = _row_box(r, true)
	p155_key = "red"
	_head(rr, title_of(def), "claimed", UiTheme.TEXT_OFF, true)
	if e.get("cooldownUntil") != null:
		txt(Vector2(rr.position.x + PAD, rr.position.y + PAD + 18.0 + 12.0), "Available again in %s" % dur_text(float(e.cooldownUntil) - now_ms()), 11.0, UiTheme.TEXT_OFF)


func _on_tap(id: String) -> void :
	if id == "close" or id == "backdrop":
		close()
		return
	if id.begins_with("tab:"):
		var t: = id.substr(4)
		if t != tab:
			tab = t
			scroll = 0.0
			disarm_all()
			_layout_rows()
			redraw()
		return
	if id.begins_with("accept:"):
		accept_quest(id.substr(7))
		return
	if id.begins_with("x:accept:"):
		_toast("level requirement not met")
		return
	if id.begins_with("claim:"):
		claim(id.substr(6))
		return
	if id.begins_with("abandon:"):
		if confirm_tap(id):
			abandon(id.substr(8))
		return

func _unhandled_key_input(ev: InputEvent) -> void :
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	if visible and (ev.keycode == KEY_ESCAPE or ev.keycode == KEY_L):
		close()
		get_viewport().set_input_as_handled()
	elif not visible and ev.keycode == KEY_L and root != null and root.get("top") != null and root.top.visible and not root.window_open():
		root.open_window("quests")
		get_viewport().set_input_as_handled()







var p155_key: = "blue"

func p155_tex(k2: String) -> Texture2D:
	return load("res://scripts/ui/orig_skin.gd").tex("orig2/" + k2)

func p155_row(rr: Rect2, dim: bool) -> bool:
	var body: = p155_tex("qst_sub_window")
	var head: = p155_tex("qst_subjectwindo")
	if body == null or head == null:
		return false
	var m: = Color(1, 1, 1, 0.75 if dim else 1.0)
	_ci.draw_texture_rect(body, _rc(rr), false, m)
	_ci.draw_texture_rect(head, _rc(Rect2(rr.position, Vector2(rr.size.x, minf(28.0, rr.size.y)))), false, m)
	return true

func p155_title_bar(r: Rect2) -> void :
	var t: = p155_tex("qst_colorbar_" + p155_key)
	if t != null and r.size.x > 8.0:
		_ci.draw_texture_rect(t, _rc(r), false)

func p155_progress(r: Rect2, pct: float, done: bool) -> bool:
	var track: = p155_tex("qst_box02")
	var fill: = p155_tex("qst_colorbar_green" if done else "qst_colorbar_blue")
	if track == null or fill == null:
		return false
	_ci.draw_texture_rect(track, _rc(r), false)
	var f: = clampf(pct / 100.0, 0.0, 1.0)
	if f > 0.0:
		var fr: = Rect2(r.position + Vector2(1.0, 1.0), Vector2((r.size.x - 2.0) * f, r.size.y - 2.0))
		var ts: = fill.get_size()
		_ci.draw_texture_rect_region(fill, _rc(fr), Rect2(Vector2.ZERO, Vector2(ts.x * f, ts.y)))
	return true




static func p213_band_text(def: Dictionary) -> String:
	for kk in ["text", "objective"]:
		if def.get(kk) != null and str(def.get(kk)) != "":
			return str(def.get(kk))
	var n: = int(def.get("count", 0))
	var a = def.get("bandMin", def.get("minMobLevel", def.get("minLevel")))
	var b = def.get("bandMax", def.get("maxMobLevel", def.get("maxLevel")))
	var m: = RegEx.create_from_string("^band_([0-9]+)_([0-9]+)$").search(str(def.get("id", "")))
	if m != null:
		a = int(m.get_string(1))
		b = int(m.get_string(2))
	if a != null and b != null:
		return "Hunt %d monsters of level %d-%d" % [n, int(a), int(b)]
	return "Hunt %d monsters" % n
