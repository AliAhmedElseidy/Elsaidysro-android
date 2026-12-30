extends Control































signal closed

const Scroll: = preload("res://scripts/ui/mall_scroll.gd")
const W: = 460.0
const MAX_H: = 340.0
const TITLE_H: = 40.0
const ROW: = 24.0
const TABS: = [["player", "Player"], ["unique", "Unique"], ["job", "Job"], ["guild", "Guild"], ["rich", "Rich"], ["arena", "Arena"]]

const PROFESSIONS: = [["thief", "Thief"], ["hunter", "Hunter"], ["trader", "Trader"]]
const EMPTY: = {"level": "No characters ranked yet", "unique": "No unique points earned yet", "player": "No characters ranked yet", 
	"guild": "No guilds ranked yet", "job": "No one ranked in this job yet", "rich": "No one ranked yet", "arena": "No arena matches yet"}
const SHIELD: = Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.38)

var root = null
var k: = 2.0
var tab: = "player"
var prof: = "thief"
var boards: = {"level": null, "unique": null, "player": null, "guild": null, "rich": null, "arena": null, "profession": {}}
var _asked: = {"level": false, "unique": false, "player": false, "guild": false, "rich": false, "arena": false, "profession": {}}
var sent_log: Array = []
var me_name: = ""
var _css: = Vector2(820, 360)
var _h: = MAX_H
var _win: = Rect2()
var _scroll: Scroll = Scroll.new()
var _press: = {}
var _down: = ""
var _list_view: Control

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_list_view = Control.new()
	_list_view.clip_contents = true
	_list_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_list_view)
	_list_view.draw.connect(_draw_list)
	set_process(false)
	get_viewport().size_changed.connect(_relayout)


func open(arg = null) -> void :
	if arg is String and TABS.any( func(t): return t[0] == arg):
		tab = arg
	if visible:
		_request()
		_relayout()
		return
	var m = root.main if root != null and root.get("main") != null else null
	if m != null and m.get("self_info") is Dictionary and m.self_info.get("name") != null:
		me_name = str(m.self_info.name)
	visible = true
	_scroll.reset()
	_request()
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_asked = {"level": false, "unique": false, "player": false, "guild": false, "rich": false, "arena": false, "profession": {}}
	_press = {}
	_down = ""
	set_process(false)
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["chat"]

func _has_point(_pt: Vector2) -> bool:
	return visible

func on_frame(t: String, d) -> void :
	match t:
		"unique.board":
			if not (d is Dictionary):
				return
			match str(d.get("kind", "")):
				"unique":
					boards.unique = d
					var ur = (d.rows as Array)[0] if d.get("rows") is Array and not (d.rows as Array).is_empty() else null
					print("JOBSRO rank unique rows %d first %s me %s" % [(d.rows as Array).size() if d.get("rows") is Array else 0, JSON.stringify(ur), JSON.stringify(d.get("me"))])
				"level": boards.level = d
				"player": boards.player = d
				"guild": boards.guild = d
				"job": boards.profession[str(d.get("job", d.get("jobType", "")))] = d
				_: return
			if visible:
				_relayout()
		"rank.list":
			if not (d is Dictionary):
				return
			var ty: = str(d.get("type", ""))
			if ty.begins_with("job_"):
				boards.profession[ty.substr(4)] = d
			elif ty == "player" or ty == "guild" or ty == "rich" or ty == "arena":
				boards[ty] = d
			else:
				return
			if visible:
				_relayout()
		"zone.init":
			if d is Dictionary and d.get("self") is Dictionary and d.self.get("name") != null:
				me_name = str(d.self.name)


func _request() -> void :
	if not visible:
		return
	p_nlr_fix()
	if tab == "job":
		if bool(_asked.profession.get(prof, false)):
			return
		_asked.profession[prof] = true
		p151_rank("job_" + prof)
		return
	if bool(_asked[tab]):
		return
	_asked[tab] = true
	if tab == "player" or tab == "guild" or tab == "rich" or tab == "arena":
		p151_rank(tab)
		return
	if tab != "unique":
		return
	_send("unique.op", {"op": "board"})

func set_tab(id: String) -> void :
	if tab == id or not TABS.any( func(t): return t[0] == id):
		return
	tab = id
	_scroll.reset()
	_request()
	_relayout()

func set_prof(id: String) -> void :
	if prof == id:
		return
	prof = id
	_scroll.reset()
	_request()
	_relayout()

func board():
	match tab:
		"level": return boards.level
		"unique": return boards.unique
		"player": return boards.player
		"guild": return boards.guild
		"rich": return boards.rich
		"arena": return boards.arena
		"job": return boards.profession.get(prof)
	return null

func rows() -> Array:
	var b = board()
	return b.rows if b is Dictionary and b.get("rows") is Array else []

func mine():
	var b = board()
	if not (b is Dictionary) or not (b.get("me") is Dictionary):
		return null
	for r in rows():
		if r is Dictionary and (str(r.get("name", "")) == me_name or (b.me.get("rank") != null and int(r.get("rank", -1)) == int(b.me.rank))):
			return null
	return b.me

func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d.duplicate()])
	if sent_log.size() > 64:
		sent_log.pop_front()
	var net: = get_node_or_null("/root/Net")
	if net:
		net.send(t, d)


func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	_css = get_viewport_rect().size / k
	_h = minf(MAX_H, _css.y - 8.0)
	var x: = maxf(4.0, roundf((_css.x - W) * 0.5))
	var y: = maxf(4.0, roundf((_css.y - _h) * 0.5))
	_win = Rect2(x * k, y * k, W * k, _h * k)
	var lr: = list_rect()
	_list_view.position = _win.position + lr.position * k
	_list_view.size = lr.size * k
	_scroll.set_extent(rows().size() * ROW + (26.0 if rows().is_empty() else 4.0), lr.size.y)
	queue_redraw()
	_list_view.queue_redraw()

func _r(r: Rect2) -> Rect2:
	return Rect2(_win.position + r.position * k, r.size * k)

func close_rect() -> Rect2:
	return Rect2(W - 8.0 - 38.0, 0.0, 38.0, 32.0)

func tab_rect(i: int) -> Rect2:
	var n: = float(TABS.size())
	var tw: = (W - 24.0 - 4.0 * (n - 1.0)) / n
	return Rect2(12.0 + i * (tw + 4.0), 40.0, tw, 30.0)

func prof_rect(i: int) -> Rect2:
	var pw: = 110.0
	return Rect2(W * 0.5 - pw - 2.0 + i * (pw + 4.0), 76.0, pw, 28.0)

func head_y() -> float:
	return 76.0 + (34.0 if tab == "job" else 0.0)

func list_rect() -> Rect2:
	var y: = head_y() + 24.0
	var bottom: = _h - 10.0 - (28.0 if mine() != null else 0.0)
	return Rect2(12.0, y, W - 24.0, maxf(20.0, bottom - y))


func cols() -> Dictionary:
	var inner: = W - 24.0 - 12.0
	if tab == "unique":
		return {"rank": 6.0, "name": 6.0 + 46.0, "lv": inner + 6.0 - 64.0 - 6.0 - 44.0, "val_r": inner + 6.0, "name_w": inner - 46.0 - 50.0 - 70.0}
	return {"rank": 6.0, "name": 6.0 + 46.0, "val_r": inner + 6.0, "name_w": inner - 46.0 - 70.0}

func _hit(pos: Vector2) -> Dictionary:
	if p409_close_tap().has_point((pos - _win.position) / k):
		return {"id": "close"}
	if not _win.has_point(pos):
		return {"id": "backdrop"}
	var p: = (pos - _win.position) / k
	for i in TABS.size():
		if tab_rect(i).has_point(p):
			return {"id": "tab", "arg": TABS[i][0]}
	if tab == "job":
		for i in PROFESSIONS.size():
			if prof_rect(i).has_point(p):
				return {"id": "prof", "arg": PROFESSIONS[i][0]}
	if list_rect().has_point(p):
		return {"id": "list"}
	return {"id": "panel"}


func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			if _scroll.wheel( - ROW * 2.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else ROW * 2.0):
				_list_view.queue_redraw()
		accept_event()
		return
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.pressed:
			if not _press.is_empty():
				return
			var h: = _hit(ev.position)
			_press = {"idx": ev.index, "hit": h}
			_down = "%s|%s" % [h.id, str(h.get("arg", ""))]
			if h.id == "list":
				_scroll.press(ev.position.y / k)
			queue_redraw()
		elif not _press.is_empty() and int(_press.idx) == ev.index:
			var pr: = _press
			_press = {}
			_down = ""
			var scrolled: bool = _scroll.dragging
			_scroll.release()
			set_process(_scroll.active())
			queue_redraw()
			if scrolled:
				return
			var h: = _hit(ev.position)
			if h.id != pr.hit.id or str(h.get("arg", "")) != str(pr.hit.get("arg", "")):
				return
			match str(h.id):
				"backdrop", "close": close()
				"tab": set_tab(str(h.arg))
				"prof": set_prof(str(h.arg))
	elif ev is InputEventScreenDrag:
		accept_event()
		if _press.is_empty() or int(_press.idx) != ev.index or _press.hit.id != "list":
			return
		if _scroll.drag(ev.position.y / k):
			set_process(true)
			_list_view.queue_redraw()

func _process(dt: float) -> void :
	if _scroll.step(dt):
		_list_view.queue_redraw()
	if not _scroll.active():
		set_process(false)

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _txt(ci: CanvasItem, origin: Vector2, pos: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(ci, origin + pos * k, s, size * k, col, weight, align, width * k if width > 0.0 else -1.0)

func _tw(s: String, size: float, weight: = 400) -> float:
	return UiTheme.text_w(s, size * k, weight) / k

func _box(r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0)) -> void :
	UiTheme.rrect(self, _r(r), radius * k, fill, border, maxf(1.0, 0.5 * k) if border.a > 0.0 else 0.0)

func _fit(s: String, size: float, weight: int, w: float) -> String:
	if _tw(s, size, weight) <= w:
		return s
	var t: = s
	while t.length() > 1 and _tw(t + "…", size, weight) > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"

func _draw() -> void :
	var o: = _win.position
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), SHIELD)
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, _r(Rect2(0, 0, W, _h)), k):
		_box(Rect2(0, 0, W, _h), 10.0, UiTheme.BG, Color(1, 1, 1, 0.3))


	var ic: Texture2D = load("res://scripts/ui/orig_skin.gd").small("res://assets/ui/menu/ranking.png", int(round(20.0 * k)))
	if ic:
		draw_texture_rect(ic, Rect2(o + Vector2(18, 6) * k, Vector2(20, 20) * k), false)
	_txt(self, o, Vector2(46, 16 + 14.0 * 0.36), "Rankings", 14.0, UiTheme.TEXT, 700)
	var upd: = p151_updated()
	if upd != "":
		_txt(self, o, Vector2(0, 16 + 10.0 * 0.36), upd, 10.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_RIGHT, W - 56.0)
	var cr: = close_rect()
	var cx: Texture2D = load("res://scripts/ui/orig_skin.gd").tex("common/com_windowclose_press" if _down == "close|" else "common/com_windowclose")
	if cx != null:
		var cs: = minf(cr.size.x, cr.size.y) * 0.66
		draw_texture_rect(cx, Rect2(o + (cr.position + cr.size * 0.5) * k - Vector2(cs, cs) * 0.5 * k, Vector2(cs, cs) * k), false)
	else:
		_box(cr, 4.0, Color(0.2, 0.2, 0.22, 0.95) if _down == "close|" else Color(0.1, 0.102, 0.11, 0.95), Color(1, 1, 1, 0.3))
		_txt(self, o, Vector2(cr.position.x, cr.position.y + cr.size.y * 0.5 + 15.0 * 0.36), "✕", 15.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
	if load("res://scripts/ui/orig_skin.gd").p409_debug:
		load("res://scripts/ui/orig_skin.gd").dash_rect(self, _r409(p409_close_tap()), k)

	for i in TABS.size():
		var r: = tab_rect(i)
		var on: bool = TABS[i][0] == tab
		var dn: = _down == "tab|%s" % TABS[i][0]
		if not p147_tab(o, r, on, dn):
			_box(r, 4.0, Color(0.2, 0.205, 0.22) if on or dn else Color(0.07, 0.073, 0.08), UiTheme.LINE_STRONG if on else UiTheme.LINE_SOFT)
		_txt(self, o, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 12.5 * 0.36), str(TABS[i][1]), 12.5, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700 if on else 500, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if tab == "job":
		for i in PROFESSIONS.size():
			var r: = prof_rect(i)
			var on: bool = PROFESSIONS[i][0] == prof
			var dn: = _down == "prof|%s" % PROFESSIONS[i][0]
			if not p147_tab(o, r, on, dn):
				_box(r, 3.0, Color(0.16, 0.165, 0.18) if on or dn else Color(0, 0, 0, 0.35), UiTheme.LINE_STRONG if on else Color(1, 1, 1, 0.14))
			_txt(self, o, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 12.0 * 0.36), str(PROFESSIONS[i][1]), 12.0, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 600 if on else 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

	var hy: = head_y()
	var c: = cols()
	var by: = hy + 11.0 + 11.0 * 0.36
	_txt(self, o, Vector2(12.0 + c.rank, by), "Rank", 11.0, UiTheme.TEXT_DIM)
	_txt(self, o, Vector2(12.0 + c.name, by), "Guild" if tab == "guild" else "Character", 11.0, UiTheme.TEXT_DIM)
	if tab == "unique":
		_txt(self, o, Vector2(12.0 + c.lv, by), "Lv", 11.0, UiTheme.TEXT_DIM)
		_txt(self, o, Vector2(12.0, by), "Points", 11.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_RIGHT, c.val_r)
	else:
		_txt(self, o, Vector2(12.0, by), "Lv" if tab == "level" else "Points", 11.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_RIGHT, c.val_r)
	draw_rect(_r(Rect2(12.0, hy + 22.0, W - 24.0, 0.0)).grow_individual(0, 0, 0, maxf(1.0, 0.5 * k)), UiTheme.LINE_SOFT)

	var m = mine()
	if m != null:
		var my: = _h - 10.0 - 26.0
		draw_rect(_r(Rect2(12.0, my, W - 24.0, 0.0)).grow_individual(0, 0, 0, maxf(1.0, 0.5 * k)), UiTheme.LINE_SOFT)
		var val: = p150_val(m)
		_row(self, o, Vector2(12.0, my + 3.0), str(int(m.get("rank", 0))), str(m.get("name", p151_my_name())), "" if tab == "unique" else "", val, false)

func _row(ci: CanvasItem, origin: Vector2, p: Vector2, rank: String, name_s: String, lv: String, val: String, hl: bool) -> void :
	var c: = cols()
	if hl:
		UiTheme.rrect(ci, Rect2(origin + p * k, Vector2(W - 24.0, ROW - 2.0) * k), 3.0 * k, Color(1, 1, 1, 0.08))
	var by: = p.y + (ROW - 2.0) * 0.5 + 12.5 * 0.36
	_txt(ci, origin, Vector2(p.x + c.rank, by), rank, 12.5, UiTheme.TEXT_DIM)
	_txt(ci, origin, Vector2(p.x + c.name, by), _fit(name_s, 12.5, 600 if hl else 400, c.name_w), 12.5, UiTheme.TEXT, 600 if hl else 400)
	if tab == "unique" and lv != "":
		_txt(ci, origin, Vector2(p.x + c.lv, by), lv, 11.5, UiTheme.TEXT_DIM)
	_txt(ci, origin, Vector2(p.x, by), val, 12.5, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_RIGHT, c.val_r)

func _draw_list() -> void :
	var lr: = list_rect()
	var list: = rows()
	if list.is_empty():
		_txt(_list_view, Vector2.ZERO, Vector2(0, 12.0 + 12.0), str(EMPTY.get(tab, "")), 12.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, lr.size.x)
		return
	var origin: = Vector2(0, - _scroll.offset * k)
	var first: = maxi(0, int(floor(_scroll.offset / ROW)))
	var last: = mini(list.size() - 1, int(floor((_scroll.offset + lr.size.y) / ROW)))
	for i in range(first, last + 1):
		var r = list[i]
		if not (r is Dictionary):
			continue
		var nm: = str(r.get("name", ""))
		var val: = p150_val(r)
		var lv: = str(int(r.get("level", 0))) if tab == "unique" else ""
		_row(_list_view, origin, Vector2(0, 2.0 + i * ROW), str(int(r.get("rank", i + 1))), nm, lv, val, nm == me_name and me_name != "")
	if _scroll.can_scroll():
		var track: = lr.size.y - 6.0
		var th: = maxf(16.0, track * lr.size.y / _scroll.content)
		var ty: = 3.0 + (track - th) * (_scroll.offset / _scroll.max_offset())
		UiTheme.rrect(_list_view, Rect2(Vector2(lr.size.x - 3.0, ty) * k, Vector2(2.5, th) * k), 1.25 * k, Color(1, 1, 1, 0.28))


func p147_tab(o: Vector2, r: Rect2, on: bool, dn: bool) -> bool:
	var OSk = load("res://scripts/ui/orig_skin.gd")
	var t: Texture2D = OSk.tex("common/com_short_tab_on" if on else "common/com_short_tab_off")
	if t == null:
		return false
	return OSk.nine(self, Rect2(o + r.position * k, r.size * k), t, Rect2(8, 6, 8, 6), r.size.y / 24.0 * k, Color(1.15, 1.15, 1.15) if dn else Color.WHITE)




func p150_val(r: Dictionary) -> String:
	if tab == "level":
		return str(int(r.get("level", 0)))
	if tab == "unique":
		for ku in ["points", "uniquePoints", "unique_points", "pts", "score", "value"]:
			if r.get(ku) != null and not (ku == "value" and r.get("level") != null and float(r.get(ku)) == float(r.get("level")) and r.get("points") == null):
				return str(int(float(r.get(ku))))
		return "0"
	if tab == "rich":
		var mul: = 1000.0 if boards.rich is Dictionary and str(boards.rich.get("unit", "")).to_upper() == "K" else 1.0
		for kr in ["value", "silk", "amount", "points"]:
			if r.get(kr) != null:
				return rich_k(float(r.get(kr)) * mul)
	for kk in ["value", "points", "score"]:
		if r.get(kk) != null:
			return str(int(float(r.get(kk))))
	return str(int(r.get("level", 0)))




var _p151_last: = -10000
var _p151_wait: = ""

func p151_rank(ty: String) -> void :
	var now: = Time.get_ticks_msec()
	if now - _p151_last >= 1100:
		_p151_last = now
		_send("rank.list", {"type": ty})
		return
	var first: = _p151_wait == ""
	_p151_wait = ty
	if first:
		get_tree().create_timer(maxf(0.05, (1100 - (now - _p151_last)) / 1000.0)).timeout.connect( func():
			var t: = _p151_wait
			_p151_wait = ""
			if t != "":
				p151_rank(t))

func p151_updated() -> String:
	var b = board()
	if not (b is Dictionary) or b.get("updatedAt") == null:
		return ""
	var sec: = int(float(b.updatedAt) / 1000.0) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var t: = Time.get_datetime_dict_from_unix_time(sec)
	return "Last update %02d:%02d" % [int(t.hour), int(t.minute)]

func p151_my_name() -> String:
	if tab == "job":
		var jc = load("res://scripts/jobs/job_client.gd").instance
		if jc != null and str(jc.job.get("name", "")) != "":
			return str(jc.job.name)
	if tab == "guild":
		return "My guild"
	return me_name

var _p170_logged: = false




func p409_close_tap() -> Rect2:
	var cr: = close_rect()
	var cs: = minf(cr.size.x, cr.size.y) * 0.66
	var xr: = Rect2(cr.get_center() - Vector2(cs, cs) * 0.5, Vector2(cs, cs))
	return cr.grow(3.0).merge(load("res://scripts/ui/orig_skin.gd").close_tap(xr, 1.0))

func _r409(r: Rect2) -> Rect2:
	return Rect2(_win.position + r.position * k, r.size * k)


static func rich_k(v: float) -> String:
	if v >= 1000000.0:
		return ("%.1fM" % (v / 1000000.0)).replace(".0M", "M")
	if v >= 1000.0:
		return ("%.1fK" % (v / 1000.0)).replace(".0K", "K") if v < 100000.0 else "%dK" % int(v / 1000.0)
	return str(int(v))




func p_nlr_fix() -> void :
	if not TABS.any( func(t): return t[0] == tab):
		tab = str(TABS[0][0])
