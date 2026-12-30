extends Control




signal closed

const OSk: = preload("res://scripts/ui/orig_skin.gd")
const W: = 331.0
const H: = 315.0
const COLS: = 7
const ROWS: = 4
const CELL: = 36.0
const SHIELD: = Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.45)
const KIT_ICONS: = "D:/Temp/trade_kit/JOB_TRADE_KIT/icons/icon/item/etc/"

var root = null
var tc = null
var at_trader: = false
var k: = 2.0
var page: = 0
var sel: = -1
var _win: = Rect2()
var _down: = ""
var _hits: Array = []
var _tex: = {}

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	get_viewport().size_changed.connect(_relayout)
	if tc == null:
		var c = load("res://scripts/trade/trade_client.gd").instance
		if c != null:
			bind(c)

func bind(client) -> void :
	tc = client
	if tc != null and not tc.changed.is_connected(_on_changed):
		tc.changed.connect(_on_changed)

func _on_changed(_w) -> void :
	if visible:
		queue_redraw()


func open(arg = null) -> void :
	at_trader = arg is Dictionary and bool(arg.get("atTrader", false))
	visible = true
	sel = -1
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["chat"]

func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var css: = get_viewport_rect().size / k
	var ww: = P_CW if p_compact() else W
	var wh: = (P_CH + p_dy()) if p_compact() else H
	_win = Rect2(roundf((css.x - ww) * 0.5) * k, roundf(maxf(6.0, (css.y - wh) * 0.5)) * k, ww * k, wh * k)
	_win = p_place(_win)
	queue_redraw()

func _r(r: Rect2) -> Rect2:
	return Rect2(_win.position + r.position * k, r.size * k)

func _txt(p: Vector2, s: String, fs: float, col: Color, w: = 700, al: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(self, _win.position + p * k, s, fs * k, col, w, al, width * k if width > 0.0 else -1.0, true)

func icon(id: String) -> Texture2D:
	if _tex.has(id):
		return _tex[id]
	var f: String = tc.icon_file(id) if tc != null else ""
	var t: Texture2D = null
	var hd: = "res://assets/icons/trade/" + f.get_basename() + "@2x.png"
	if ResourceLoader.exists(hd):
		t = load(hd)
	elif f != "" and ResourceLoader.exists("res://assets/icons/trade/" + f):
		t = load("res://assets/icons/trade/" + f)
	elif f != "" and FileAccess.file_exists(KIT_ICONS + f):
		var img: = Image.load_from_file(KIT_ICONS + f)
		if img != null:
			t = ImageTexture.create_from_image(img)
	_tex[id] = t
	return t


func _draw() -> void :
	if not visible:
		return
	_hits = []
	draw_rect(Rect2(Vector2.ZERO, size), SHIELD)
	if p_compact():
		p_draw_compact()
		return
	var sc: = k * 0.5
	if not OSk.frame9(self, _win, "frame/mframe_wnd_", sc, "common/com_bg_tile_b"):
		draw_rect(_win, Color(0.03, 0.035, 0.045, 0.97))
	var xr: = _r(Rect2(W - 28.0, 8.0, 17.0, 17.0))
	OSk.art_button(self, xr, "common/com_windowclose", _down == "close")
	_hits.append([xr, "close"])
	if tc == null:
		return
	var tp: Dictionary = tc.cargo.get("transport", {})
	var title: = "%s (%d / %d goods)" % [str(tp.get("name", "No transport")), tc.cargo_count(), tc.max_goods()] if not tp.is_empty() else "No transport summoned"
	_txt(Vector2(49, 34), title, 12.0, OSk.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, 237.0)
	OSk.frame9(self, _r(Rect2(21, 44, 290, 225)), "frame/int_window_", sc, "", Color(0, 0, 0, 0.55))

	var slots: Array = tc.cargo.get("slots", [])
	var base: = page * COLS * ROWS
	for rw in ROWS:
		for cl in COLS:
			var cr: = _r(Rect2(41.0 + cl * CELL, 59.0 + rw * CELL, CELL, CELL))
			if not OSk.lattice_cell(self, cr, cl, rw):
				draw_rect(cr.grow( - k), Color(0.08, 0.08, 0.09, 0.9))
			var i: = base + rw * COLS + cl
			if i < slots.size() and slots[i] is Dictionary:
				var t: = icon(str(slots[i].get("id", "")))
				var ir: = cr.grow(-3.0 * k)
				if t != null:
					draw_texture_rect(t, ir, false)
				else:
					draw_rect(ir, Color(0.4, 0.33, 0.2))
				if int(slots[i].get("qty", 1)) > 1:
					OSk.digits(self, ir.end - Vector2(1, 1) * k, int(slots[i].qty), sc)
				if i == sel:
					OSk.select_frame(self, cr)
				_hits.append([cr, "slot:%d" % i])

	_txt(Vector2(43, 222), "Total", 11.0, OSk.LABEL_TEXT, 400)
	OSk.frame9(self, _r(Rect2(124, 211, 132, 18)), "ifcommon/com_blacksquare_", sc, "", Color(0, 0, 0, 0.8))
	_txt(Vector2(128, 224), _gold(tc.cargo_value()), 11.5, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_RIGHT, 124.0)
	_txt(Vector2(262, 222), "Gold", 11.0, OSk.LABEL_TEXT, 400)
	_txt(Vector2(43, 247), "Trade level", 11.0, OSk.LABEL_TEXT, 400)
	var lv: = clampi(ceili(float(tc.cargo_count()) * 5.0 / float(maxi(1, tc.max_goods()))), 0, 5)
	for s in 5:
		var star: = _r(Rect2(123.0 + s * 12.0, 239.0, 11.0, 11.0))
		draw_colored_polygon(_star(star), Color8(255, 200, 60) if s < lv else Color(0.25, 0.25, 0.28))

	var pages: = maxi(1, ceili(float(int(tp.get("cargo", COLS * ROWS))) / float(COLS * ROWS)))
	_txt(Vector2(238, 247), "%d / %d" % [page + 1, pages], 11.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, 44.0)
	if pages > 1:
		var pl: = _r(Rect2(222, 236, 16, 16))
		var pn: = _r(Rect2(284, 236, 16, 16))
		OSk.button(self, pl, "<", "press" if _down == "prev" else "", 10.0 * k)
		OSk.button(self, pn, ">", "press" if _down == "next" else "", 10.0 * k)
		_hits.append([pl, "prev"])
		_hits.append([pn, "next"])
	if at_trader and tc.cargo_count() > 0:
		var br: = _r(Rect2(230, 268, 72, 24))
		OSk.button(self, br, "All Sell", "press" if _down == "sell" else "", 12.0 * k)
		_hits.append([br, "sell"])
	if sel >= 0 and sel < slots.size():
		var g: Dictionary = tc.good(str(slots[sel].get("id", "")))
		var ur: = _r(Rect2(24, 268, 80, 24))
		OSk.button(self, ur, "Unload", "press" if _down == "unload" else "", 12.0 * k)
		_hits.append([ur, "unload"])
		_txt(Vector2(108, 285), tc.label(str(slots[sel].get("id", ""))), 11.0, Color.WHITE, 700)

func _star(r: Rect2) -> PackedVector2Array:
	var c: = r.get_center()
	var pts: = PackedVector2Array()
	for i in 10:
		var rad: = (r.size.x * 0.5) if i % 2 == 0 else (r.size.x * 0.22)
		var a: = - PI * 0.5 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	return pts

func _gold(n: int) -> String:
	var s: = str(n)
	var out: = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func _gui_input(ev: InputEvent) -> void :
	if p_drag_input(ev):
		return
	var pressed: bool = (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT)
	var released: bool = (ev is InputEventScreenTouch and not ev.pressed) or (ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT)
	if not (pressed or released):
		return
	var id: = ""
	for h in _hits:
		if (h[0] as Rect2).has_point(ev.position):
			id = str(h[1])
	accept_event()
	if pressed:
		_down = id
		queue_redraw()
		return
	if id == "" or id != _down:
		_down = ""
		queue_redraw()
		return
	_down = ""
	tap(id)

func tap(id: String) -> void :
	if id == "close":
		close()
		return
	if id == "prev":
		page = maxi(0, page - 1)
	elif id == "next":
		page = mini(page + 1, maxi(0, ceili(float(int(tc.cargo.get("transport", {}).get("cargo", COLS * ROWS))) / float(COLS * ROWS)) - 1))
	elif id.begins_with("slot:"):
		sel = int(id.substr(5))
	elif id.begins_with("tp:"):
		tc.transport_op(id.substr(3))
	elif id == "unload" and sel >= 0:
		if p_compact() and p_cells_mode():
			tc.unload_cell(sel)
		else:
			tc.unload(sel)
		sel = -1
	elif id == "sell":
		if tc.mock:
			tc._send("trade.sell", {"all": true})
		else:
			tc.sell_all(p_sell_npc())
	queue_redraw()





const P_SLOTS: = 10
const P_CELL: = 40.0
const P_CW: = 276.0
const P_CH: = 184.0

func p_compact() -> bool:
	return tc != null and tc.max_goods() <= P_SLOTS

func p_draw_compact() -> void :


	var sc: = k * 0.5
	if not OSk.frame9(self, _win, "frame/mframe_wnd_", sc, "common/com_bg_tile_b"):
		draw_rect(_win, Color(0.03, 0.035, 0.045, 0.97))
	var xr: = _r(Rect2(P_CW - 28.0, 8.0, 17.0, 17.0))
	OSk.art_button(self, xr, "common/com_windowclose", _down == "close")
	_hits.append([xr, "close"])
	var tp: Dictionary = tc.cargo.get("transport", {})
	var n: int = tc.max_goods()
	var title: = "%s (%d / %d goods)" % [str(tp.get("name", "")) if str(tp.get("name", "")) != "" else tc.label(str(tp.get("code", ""))), tc.cargo_count(), n] if not tp.is_empty() else "No transport summoned"
	_txt(Vector2(14, 22), title, 12.0, OSk.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, P_CW - 48.0)
	var dy: = p_dy()
	OSk.frame9(self, _r(Rect2(12, 34, P_CW - 24.0, 92 + dy)), "frame/int_window_", sc, "", Color(0, 0, 0, 0.55))
	var cl: Array = p_cell_list()
	var cols: = mini(n, P_COLS)
	var x0: float = (P_CW - cols * P_CELL) * 0.5
	for i in n:
		var cr: = _r(Rect2(x0 + (i % cols) * P_CELL, 44.0 + (i / cols) * P_CELL, P_CELL, P_CELL))
		if not OSk.lattice_cell(self, cr, i % cols, i / cols):
			draw_rect(cr.grow( - k), Color(0.08, 0.08, 0.09, 0.9))
		if i < cl.size() and cl[i] is Dictionary and str(cl[i].get("id", "")) != "":
			var t: = icon(str(cl[i].get("id", "")))
			var ir: = cr.grow(-3.0 * k)
			if t != null:
				draw_texture_rect(t, ir, false)
			else:
				draw_rect(ir, Color(0.4, 0.33, 0.2))
			if int(cl[i].get("qty", 1)) > 1:
				OSk.digits(self, ir.end - Vector2(1, 1) * k, int(cl[i].qty), sc)
			if i == sel:
				OSk.select_frame(self, cr)
			_hits.append([cr, "slot:%d" % i])
	_txt(Vector2(22, 104 + dy), "Total", 11.0, OSk.LABEL_TEXT, 400)
	OSk.frame9(self, _r(Rect2(70, 93 + dy, 120, 18)), "ifcommon/com_blacksquare_", sc, "", Color(0, 0, 0, 0.8))
	_txt(Vector2(74, 106 + dy), _gold(tc.cargo_value()), 11.5, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_RIGHT, 112.0)
	_txt(Vector2(196, 104 + dy), "Gold", 11.0, OSk.LABEL_TEXT, 400)
	if sel >= 0 and sel < cl.size() and cl[sel] is Dictionary:
		var c: Dictionary = cl[sel]
		var who: = str(c.get("ownerName", ""))
		_txt(Vector2(14, 141 + dy), "%s  %s gold%s" % [str(c.get("name", tc.label(str(c.get("id", ""))))), _gold(int(c.get("price", 0))), ("  (" + who + ")") if who != "" else ""], 
			10.5, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_LEFT, P_CW - 28.0)

	var by: = 150.0 + dy
	var bw: = 58.0
	var bx: = 12.0
	var tb: = ""
	if tp.is_empty():
		tb = "summon"
	elif tc.mounted():
		tb = "dismount"
	else:
		tb = "mount"
	var tr: = _r(Rect2(bx, by, bw, 22))
	OSk.button(self, tr, {"summon": "Summon", "mount": "Ride", "dismount": "Get off"}[tb], "press" if _down == "tp:" + tb else "", 10.5 * k)
	_hits.append([tr, "tp:" + tb])
	bx += bw + 4.0
	if not tp.is_empty() and tc.cargo_count() == 0 and not tc.mounted():
		var dr: = _r(Rect2(bx, by, bw, 22))
		OSk.button(self, dr, "Dismiss", "press" if _down == "tp:dismiss" else "", 10.5 * k)
		_hits.append([dr, "tp:dismiss"])
	bx += bw + 4.0
	if sel >= 0 and sel < cl.size() and cl[sel] is Dictionary:
		var ur: = _r(Rect2(bx, by, bw, 22))
		OSk.button(self, ur, "Unload", "press" if _down == "unload" else "", 10.5 * k)
		_hits.append([ur, "unload"])
	bx += bw + 4.0
	if at_trader and tc.cargo_count() > 0:
		var br: = _r(Rect2(bx, by, bw + 2.0, 22))
		OSk.button(self, br, "All Sell", "press" if _down == "sell" else "", 10.5 * k)
		_hits.append([br, "sell"])


func p_cell_list() -> Array:
	var cl: Array = tc.cells() if tc.has_method("cells") else []
	if not cl.is_empty():
		return cl
	return tc.cargo.get("slots", [])

func p_cells_mode() -> bool:
	return tc.has_method("cells") and not (tc.cells() as Array).is_empty()


func p_sell_npc() -> String:
	var n: = str(tc.shop.get("npc", ""))
	if n != "":
		return n
	if tc.job_kind() == "thief":
		return str(tc.deliver.get("npc", "npc_td_thief_buy"))
	return tc.dest_npc()





var p_drag: = false
var p_drag_at: = Vector2()
var p_off: = Vector2()

func _has_point(_pt: Vector2) -> bool:
	return visible

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func p_place(r: Rect2) -> Rect2:
	var vs: = get_viewport_rect().size
	r.position += p_off
	r.position.x = clampf(r.position.x, - r.size.x * 0.6, vs.x - r.size.x * 0.4)
	r.position.y = clampf(r.position.y, 0.0, vs.y - 30.0 * k)
	return r

func p_drag_input(ev: InputEvent) -> bool:
	var pos: Vector2 = ev.position if (ev is InputEventMouse or ev is InputEventScreenTouch or ev is InputEventScreenDrag) else Vector2.ZERO
	var down: bool = (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT)
	var up: bool = (ev is InputEventScreenTouch and not ev.pressed) or (ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT)
	if down:
		var title: = Rect2(_win.position, Vector2(_win.size.x, 30.0 * k))
		if title.has_point(pos):
			for h in _hits:
				if (h[0] as Rect2).has_point(pos):
					return false
			p_drag = true
			p_drag_at = pos
			accept_event()
			return true
		return false
	if p_drag and (ev is InputEventMouseMotion or ev is InputEventScreenDrag):
		p_off += pos - p_drag_at
		p_drag_at = pos
		_relayout()
		accept_event()
		return true
	if p_drag and up:
		p_drag = false
		accept_event()
		return true
	return false

const P_COLS: = 5


func p_dy() -> float:
	var n: int = tc.max_goods() if tc != null else P_COLS
	return float(maxi(0, ceili(float(n) / float(P_COLS)) - 1)) * P_CELL
