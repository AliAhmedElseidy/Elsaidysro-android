extends Control








signal closed

const OSk: = preload("res://scripts/ui/orig_skin.gd")
const W: = 300.0
const ROW: = 40.0
const SHIELD: = Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.35)

var root = null
var tc = null
var deal_win = null
var k: = 2.0
var _win: = Rect2()
var _h: = 200.0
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
		_relayout()

func open(arg = null) -> void :
	visible = true
	if arg is Dictionary and bool(arg.get("request", false)) and tc != null:
		tc.open_shop(str(arg.get("npc", "")))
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


func rows() -> Array:
	var out: Array = []
	if tc == null:
		return out
	for g in tc.shop.get("goods", []):
		if g is Dictionary:
			out.append(["good", str(g.get("id", "")), int(g.get("price", 0)), int(g.get("max", tc.max_goods())), int(g.get("sellPrice", -1))])

	var its = tc.shop.get("items", [])
	for it in (its if its is Array else []):
		if it is Dictionary:
			out.append(["item", str(it.get("id", it.get("code", ""))), int(it.get("price", 0)), 1])
	return out

func npc_name() -> String:
	var n: = str(tc.shop.get("npc", "")) if tc != null else ""
	var nd = tc.data.get("npcs", {}).get(n) if tc != null else null
	if nd is Dictionary:
		return str(nd.get("name", n))
	return str(tc.shop.get("npcName", n.replace("_", " ").capitalize())) if tc != null else ""


func can_sell() -> bool:
	if tc == null or tc.cargo_count() <= 0:
		return false
	if bool(tc.shop.get("retired", false)) or not (tc.shop.get("goods", []) as Array).is_empty():
		return false
	var here: = {}
	for g in tc.shop.get("goods", []):
		if g is Dictionary:
			here[str(g.get("id", ""))] = true
	for s in tc.cargo.get("slots", []):
		if s is Dictionary and not here.has(str(s.get("id", ""))):
			return true
	return false

func can_sell_stolen() -> bool:
	return tc != null and not (tc.deliver as Dictionary).is_empty() and str(tc.deliver.get("npc", "")) == str(tc.shop.get("npc", ""))

func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var css: = get_viewport_rect().size / k
	var n: = rows().size()
	_h = 74.0 + maxf(1.0, float(n)) * ROW + (34.0 if can_sell() or can_sell_stolen() else 0.0) + 14.0
	_h = minf(_h, css.y - 12.0)
	_win = Rect2(roundf((css.x - W) * 0.5) * k, roundf(maxf(6.0, (css.y - _h) * 0.5)) * k, W * k, _h * k)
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
	var p: = f if f.begins_with("res://") else "res://assets/icons/trade/" + f
	_tex[id] = load(p) if f != "" and ResourceLoader.exists(p) else null
	return _tex[id]

func _gold(n: int) -> String:
	var s: = str(absi(n))
	var out: = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

func _draw() -> void :
	if not visible:
		return
	_hits = []
	draw_rect(Rect2(Vector2.ZERO, size), SHIELD)
	var sc: = k * 0.5
	if not OSk.frame9(self, _win, "frame/mframe_wnd_", sc, "common/com_bg_tile_b"):
		draw_rect(_win, Color(0.03, 0.035, 0.045, 0.97))
	_txt(Vector2(0, 24), npc_name(), 12.5, OSk.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, W)
	if tc != null and tc.shop.get("trips") is Dictionary:
		var trp: Dictionary = tc.shop.trips
		_txt(Vector2(0, 37), ("Trade limit %d/%d" % [int(trp.used), int(trp.get("max", 15))]) if trp.get("used") != null else "Trade limit %d a day" % int(trp.get("max", 15)), 9.5, OSk.LABEL_TEXT, 400, HORIZONTAL_ALIGNMENT_CENTER, W)
	var xr: = _r(Rect2(W - 28.0, 8.0, 17.0, 17.0))
	OSk.art_button(self, xr, "common/com_windowclose", _down == "close")
	_hits.append([xr, "close"])
	if tc == null:
		return
	var rs: = rows()
	OSk.frame9(self, _r(Rect2(12.0, 40.0, W - 24.0, maxf(1.0, float(rs.size())) * ROW + 12.0)), "frame/int_window_", sc, "", Color(0, 0, 0, 0.55))
	if rs.is_empty():
		_txt(Vector2(0, 68), "Sell your stolen goods here." if can_sell_stolen() else ("Trade goods are sold in Donwhang now." if bool(tc.shop.get("retired", false)) else "Nothing for sale here."), 11.0, OSk.LABEL_TEXT, 400, HORIZONTAL_ALIGNMENT_CENTER, W)
	var y: = 46.0
	if rs.is_empty():
		y += ROW
	for i in rs.size():
		var rw: Array = rs[i]
		var ir: = _r(Rect2(20.0, y + 4.0, 32.0, 32.0))
		var t: = icon(str(rw[1]))
		if t != null:
			draw_texture_rect(t, ir, false)
		else:
			draw_rect(ir, Color(0.35, 0.3, 0.2, 0.9))
		_txt(Vector2(60.0, y + 18.0), tc.label(str(rw[1])), 11.5, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_LEFT, 150.0)
		var price_s: = "Free" if int(rw[2]) <= 0 else "%s gold" % _gold(int(rw[2]))
		_txt(Vector2(60.0, y + 33.0), price_s, 10.5, Color8(240, 210, 120) if int(rw[2]) > 0 else Color8(150, 230, 150), 400)
		var br: = _r(Rect2(W - 82.0, y + 8.0, 62.0, 24.0))
		var id: = "buy:%d" % i
		OSk.button(self, br, "Buy", "press" if _down == id else "", 11.5 * k)
		_hits.append([br, id])
		y += ROW
	if can_sell() or can_sell_stolen():
		var lbl: = "Sell stolen goods" if can_sell_stolen() else "Sell goods (%d)" % tc.cargo_count()
		var sr: = _r(Rect2((W - 150.0) * 0.5, y + 18.0, 150.0, 26.0))
		OSk.button(self, sr, lbl, "press" if _down == "sell" else "", 12.0 * k)
		_hits.append([sr, "sell"])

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
	var hit: = id != "" and id == _down
	_down = ""
	if hit:
		tap(id)
	queue_redraw()

func tap(id: String) -> void :
	if id == "close":
		close()
		return
	if id == "sell":
		tc.sell_all(str(tc.shop.get("npc", "")))
		return
	if id.begins_with("buy:"):
		var rs: = rows()
		var i: = int(id.substr(4))
		if i < 0 or i >= rs.size():
			return
		var rw: Array = rs[i]
		var arg: = {"id": str(rw[1]), "price": int(rw[2]), "max": int(rw[3]), "kind": str(rw[0]), "name": tc.label(str(rw[1])), "sellPrice": int(rw[4]) if rw.size() > 4 else -1}
		var ur = UiRoot.instance
		var dw = deal_win if deal_win != null else (ur.win("trade_deal") if ur != null and ur.has_method("win") else null)
		if dw != null:
			dw.open(arg)
			if deal_win == null and ur != null:
				ur.move_child(dw, ur.get_child_count() - 1)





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
