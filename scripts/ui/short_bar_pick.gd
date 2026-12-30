extends Control








const OSk: = preload("res://scripts/ui/orig_skin.gd")
const COLS: = 6
const CELL: = 44.0
const W: = 2.0 * 16.0 + COLS * CELL
const TITLE_H: = 30.0
const TAB_H: = 26.0
const PAD: = 12.0

var bar = null
var slot: = 0
var mode: = "pick"
var tab: = "skills"
var menu_at: = Vector2.ZERO
var _rows: Array = []
var _scroll: = 0.0
var _press: = {}
var _down: = ""
var k: = 1.0

func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_STOP
	position = Vector2.ZERO
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(_on_resize)
	k = UiTheme.k(get_viewport())
	_build()

func _on_resize() -> void :
	size = get_viewport_rect().size
	k = UiTheme.k(get_viewport())
	queue_redraw()

func _main():
	return bar._main() if bar != null else null


func _build() -> void :
	_rows = []
	_scroll = 0.0
	var m = _main()
	if m == null:
		return
	var sc = m.get_script()
	var sg: Dictionary = sc.SKILLG if sc != null else {}
	if sg.is_empty() and m.has_method("_refresh_slots"):
		m._refresh_slots()
		sg = sc.SKILLG
	var ic: Dictionary = sc.ITEMIC if sc != null else {}
	if tab == "skills":
		var best: = {}
		var info = m.get("self_info")
		for kk in (info.get("knownSkills", []) if info is Dictionary and info.get("knownSkills") is Array else []):
			var kid: = str(kk.get("id", "")) if kk is Dictionary else str(kk)
			var g: = str(m.p68_group_of(kid)) if m.has_method("p68_group_of") else kid
			var row: Dictionary = sg.get(g, {}) if sg.get(g) is Dictionary else {}
			if row.is_empty() or str(row.get("kind", "")) == "passive" or str(row.get("icon", "")) == "":
				continue
			best[g] = row
		var keys: = best.keys()
		keys.sort()
		for g in keys:
			_rows.append([{"kind": "skill", "groupId": g}, str(best[g].get("icon", "")), str(best[g].get("name", g))])
	else:
		var Db = load("res://scripts/ui/item_db.gd")
		var Inv = load("res://scripts/ui/inventory_window.gd")
		var seen: = {}
		for st in (m.get("bag") if m.get("bag") is Array else []):
			if not (st is Dictionary) or st.get("itemId") == null:
				continue
			var iid: = str(st.itemId)
			if seen.has(iid):
				continue
			var d: Dictionary = Db.def(iid)
			if d.is_empty() or not Inv.hotbar_ok(d) or Db.is_equippable(d):
				continue
			seen[iid] = true
			_rows.append([{"kind": "item", "itemDefId": iid}, str(ic.get(iid, {}).get("icon", "")), str(d.get("name", iid))])
	queue_redraw()


func _win() -> Rect2:
	var vp: = get_viewport_rect().size
	var w: = W * k
	var h: = minf(vp.y - 24.0 * k, (TITLE_H + TAB_H + PAD * 2.0 + 10.0 + 4.0 * CELL + 6.0) * k)
	return Rect2(((vp - Vector2(w, h)) * 0.5).floor(), Vector2(w, h).floor())

func _close_r() -> Rect2:
	var R: = _win()
	return Rect2(R.end.x - 28.0 * k, R.position.y + 8.0 * k, 17.0 * k, 17.0 * k)

func _tab_r(j: int) -> Rect2:
	var R: = _win()
	var tw: = (R.size.x - 2.0 * PAD * k - 6.0 * k) * 0.5
	return Rect2(R.position + Vector2(PAD * k + j * (tw + 6.0 * k), (TITLE_H + 2.0) * k), Vector2(tw, TAB_H * k))

func _panel_r() -> Rect2:
	var R: = _win()
	var y0: = (TITLE_H + TAB_H + 8.0) * k
	return Rect2(R.position + Vector2(PAD * k - 4.0 * k, y0), Vector2(R.size.x - 2.0 * PAD * k + 8.0 * k, R.size.y - y0 - PAD * k + 4.0 * k))

func _grid_r() -> Rect2:
	return _panel_r().grow(-5.0 * k)

func _cell(i: int) -> Rect2:
	var g: = _grid_r()
	var pitch: = g.size.x / COLS
	return Rect2(g.position + Vector2((i % COLS) * pitch, (i / COLS) * pitch - _scroll), Vector2(pitch, pitch)).grow(-2.0 * k)

func _max_scroll() -> float:
	var g: = _grid_r()
	var rows: = ceili(float(_rows.size()) / COLS)
	return maxf(0.0, rows * (g.size.x / COLS) - g.size.y)

func _menu_rects() -> Array:
	var w: = 96.0 * k
	var h: = 28.0 * k
	var vp: = get_viewport_rect().size
	var p: = Vector2(clampf(menu_at.x - w * 0.5, 4.0, vp.x - w - 4.0), clampf(menu_at.y - h * 2.0 - 40.0 * k, 4.0, vp.y - h * 2.0 - 8.0))
	return [[Rect2(p, Vector2(w, h)), "change"], [Rect2(p + Vector2(0, h + 4.0 * k), Vector2(w, h)), "clear"]]


func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.pressed and _press.is_empty():
			_press = {"pos": ev.position, "idx": ev.index, "moved": false}
			_down = _hit(ev.position)
			queue_redraw()
		elif not ev.pressed and not _press.is_empty() and int(_press.idx) == ev.index:
			var p: = _press
			_press = {}
			_down = ""
			if not bool(p.moved):
				_tap(ev.position)
			queue_redraw()
	elif ev is InputEventScreenDrag:
		accept_event()
		if not _press.is_empty() and int(_press.idx) == ev.index and mode == "pick":
			if (ev.position - (_press.pos as Vector2)).length() > 10.0 * k:
				_press["moved"] = true
				_down = ""
			_scroll = clampf(_scroll - ev.relative.y, 0.0, _max_scroll())
			queue_redraw()

func _hit(p: Vector2) -> String:
	if mode == "menu":
		for mr in _menu_rects():
			if (mr[0] as Rect2).has_point(p):
				return str(mr[1])
		return ""
	if _p409_close_tap().has_point(p):
		return "close"
	for j in 2:
		if _tab_r(j).has_point(p):
			return "tab:%d" % j
	if _grid_r().has_point(p):
		for i in _rows.size():
			if _cell(i).has_point(p):
				return "cell:%d" % i
	return "out" if not _win().has_point(p) else ""

func _tap(p: Vector2) -> void :
	var h: = _hit(p)
	if mode == "menu":
		match h:
			"clear":
				bar.set_entry(slot, null)
				queue_free()
			"change":
				mode = "pick"
				_build()
			_:
				queue_free()
		return
	if h == "close" or h == "out":
		queue_free()
	elif h.begins_with("tab:"):
		tab = ["skills", "items"][int(h.substr(4))]
		_build()
	elif h.begins_with("cell:"):
		var i: = int(h.substr(5))
		bar.set_entry(slot, _rows[i][0])
		if bar.root != null and bar.root.has_method("toast"):
			bar.root.toast("%s → short bar slot %d" % [str(_rows[i][2]), slot + 1])
		queue_free()


func _draw() -> void :
	var m = _main()
	var sc: = k * 0.5
	if mode == "menu":
		for mr in _menu_rects():
			OSk.button(self, mr[0], "Change" if mr[1] == "change" else "Clear", "press" if _down == str(mr[1]) else "", 12.0 * k)
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
	var R: = _win()
	if not OSk.frame9(self, R, "frame/mframe_wnd_", sc, "common/com_bg_tile_b"):
		draw_rect(R, Color(0.03, 0.035, 0.045, 0.97))
	OSk.tile(self, Rect2(R.position + Vector2(12.0 * k, 7.0 * k), Vector2(R.size.x - 24.0 * k, 20.0 * k)), OSk.tex("common/com_bg_tile_d"), sc)
	UiTheme.text(self, Vector2(R.position.x, UiTheme.baseline(R.position.y + 5.0 * k, 24.0 * k, 12.5 * k)), "Short Bar - Slot %d" % (slot + 1), 12.5 * k, 
		OSk.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, R.size.x, true)
	OSk.art_button(self, _close_r(), "common/com_windowclose", _down == "close")
	if OSk.p409_debug:
		OSk.dash_rect(self, _p409_close_tap(), k)
	for j in 2:
		var tr: = _tab_r(j)
		var on: bool = tab == ["skills", "items"][j]
		var t2: = OSk.tex("common/com_tab_on" if on else "common/com_tab_off")
		if t2 != null:
			draw_texture_rect(t2, tr, false)
		else:
			draw_rect(tr, Color(1, 1, 1, 0.12 if on else 0.05))
		UiTheme.text(self, Vector2(tr.position.x, UiTheme.baseline(tr.position.y + 1.0 * k, tr.size.y, 11.5 * k)), ["Skills", "Items"][j], 11.5 * k, 
			Color.WHITE if on else Color(1, 1, 1, 0.6), 700, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
	var P: = _panel_r()
	OSk.frame9(self, P, "frame/int_window_", sc, "", Color(0.02, 0.02, 0.025, 0.85))
	var g: = _grid_r()
	if _rows.is_empty():
		UiTheme.text(self, Vector2(g.position.x, g.position.y + 30.0 * k), "No learned skills" if tab == "skills" else "No usable items in your bag", 12.0 * k, 
			Color(1, 1, 1, 0.6), 400, HORIZONTAL_ALIGNMENT_CENTER, g.size.x)
		return
	var cell_art: = OSk.tex("common/p55_slot_cell")
	for i in _rows.size():
		var cr: = _cell(i)
		if cr.position.y < g.position.y - 1.0 or cr.end.y > g.end.y + 1.0:
			continue
		if cell_art != null:
			draw_texture_rect(cell_art, cr, false)
		else:
			draw_rect(cr, Color(0.05, 0.05, 0.06))
		var tex: Texture2D = m._icon(str(_rows[i][1])) if m != null and m.has_method("_icon") and str(_rows[i][1]) != "" else null
		if tex == null and str(_rows[i][0].get("kind", "")) == "item":
			tex = load("res://scripts/ui/item_db.gd").icon_tex(str(_rows[i][0].get("itemDefId", "")))
		if tex != null:
			draw_texture_rect(tex, cr.grow(-2.0 * k), false)
		if _down == "cell:%d" % i:
			draw_rect(cr, Color(1, 1, 1, 0.18))
	var mx: = _max_scroll()
	if mx > 0.0:
		var tr2: = Rect2(P.end.x - 5.0 * k, g.position.y, 3.0 * k, g.size.y)
		draw_rect(tr2, Color(1, 1, 1, 0.12))
		var hh: = maxf(18.0 * k, g.size.y * g.size.y / (g.size.y + mx))
		draw_rect(Rect2(tr2.position.x, g.position.y + (g.size.y - hh) * (_scroll / mx), tr2.size.x, hh), Color(1, 1, 1, 0.55))





func _p409_close_tap() -> Rect2:
	var r: = _close_r().grow(6.0 * k).merge(OSk.close_tap(_close_r(), k))
	var tab_y: = _tab_r(0).position.y
	return Rect2(r.position, Vector2(r.size.x, minf(r.end.y, tab_y) - r.position.y))
