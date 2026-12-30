extends Control




signal closed

const OSk: = preload("res://scripts/ui/orig_skin.gd")
const W: = 241.0
const H: = 296.0
const SHIELD: = Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.45)

var tc = null
var gid: = ""
var selling: = false
var count: = 1
var kind: = "good"
var price: = -1
var max_n: = 0
var label: = ""
var k: = 2.0
var _win: = Rect2()
var _down: = ""
var _hits: Array = []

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

func open(arg = null) -> void :
	gid = str(arg.get("id", "")) if arg is Dictionary else ""
	selling = arg is Dictionary and bool(arg.get("sell", false))
	kind = str(arg.get("kind", "good")) if arg is Dictionary else "good"
	price = int(arg.get("price", -1)) if arg is Dictionary else -1
	max_n = int(arg.get("max", 0)) if arg is Dictionary else 0
	label = str(arg.get("name", "")) if arg is Dictionary else ""
	p_sell_price = int(arg.get("sellPrice", -1)) if arg is Dictionary else -1
	count = 1
	visible = true
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var css: = get_viewport_rect().size / k
	var hh: = _hh()
	_win = Rect2(roundf((css.x - W) * 0.5) * k, roundf(maxf(6.0, (css.y - hh) * 0.5)) * k, W * k, hh * k)
	_win = p_place(_win)
	queue_redraw()

func _r(r: Rect2) -> Rect2:
	return Rect2(_win.position + r.position * k, r.size * k)

func _txt(p: Vector2, s: String, fs: float, col: Color, w: = 700, al: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(self, _win.position + p * k, s, fs * k, col, w, al, width * k if width > 0.0 else -1.0, true)


func _hh() -> float:
	return H if kind == "good" else 180.0

func room() -> int:
	if kind != "good":
		return 1
	if tc == null:
		return 0
	var free: = maxi(0, tc.max_goods() - tc.cargo_count())
	return mini(max_n, free) if max_n > 0 else free

func sums() -> Dictionary:
	var g: Dictionary = tc.good(gid) if tc != null else {}
	var pr: = price if price >= 0 else int(g.get("price", 0))
	var q: = float(tc._quote_of(g)) if tc != null else 1.0
	var buy: = pr * count
	var sell: = (p_sell_price if p_sell_price >= 0 else int(pr * q)) * count
	return {"buy": buy, "sell": sell, "profit": sell - buy}

func _draw() -> void :
	if not visible:
		return
	_hits = []
	draw_rect(Rect2(Vector2.ZERO, size), SHIELD)
	var sc: = k * 0.5
	if not OSk.frame9(self, _win, "frame/mframe_wnd_", sc, "common/com_bg_tile_b"):
		draw_rect(_win, Color(0.03, 0.035, 0.045, 0.97))
	_txt(Vector2(0, 24), "Sell Specialty" if selling else ("Buy" if kind != "good" else "Buy Specialty"), 12.5, OSk.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, W)
	var xr: = _r(Rect2(W - 28.0, 8.0, 17.0, 17.0))
	OSk.art_button(self, xr, "common/com_windowclose", _down == "close")
	_hits.append([xr, "close"])
	if tc == null:
		return
	var g: Dictionary = tc.good(gid)
	_txt(Vector2(18, 62), label if label != "" else (tc.label(gid) if tc.has_method("label") else str(g.get("name", ""))), 12.5, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, 204.0)
	var s: = sums()
	var rows: = [["Count", ""], ["Buy sum", "Free" if s.buy <= 0 and kind != "good" else _gold(s.buy)], ["Profit sum", _gold(s.profit)], ["Sell sum", _gold(s.sell)], ["Trade grade", "Normal"]]
	if kind != "good":
		rows = [["Count", ""], ["Price", "Free" if s.buy <= 0 else _gold(s.buy)]]
	var ys: = [85.0, 121.0, 151.0, 184.0, 215.0]
	for i in rows.size():
		_txt(Vector2(13, ys[i] + 11.0), str(rows[i][0]), 11.0, OSk.LABEL_TEXT, 400)
		if not OSk.frame9(self, _r(Rect2(84, ys[i] - 3.0, 107, 20)), "ifcommon/com_blacksquare_", sc, "", Color(0, 0, 0, 0.8)):
			draw_rect(_r(Rect2(84, ys[i] - 3.0, 107, 20)), Color(0, 0, 0, 0.8))
		if i > 0:
			_txt(Vector2(91, ys[i] + 11.0), str(rows[i][1]), 11.5, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_RIGHT, 93.0)

	_txt(Vector2(91, ys[0] + 11.0), str(count), 12.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, 93.0)
	if kind == "good":
		var mr: = _r(Rect2(195, 82, 18, 18))
		var pr: = _r(Rect2(215, 82, 18, 18))
		OSk.button(self, mr, "-", "press" if _down == "dec" else "", 12.0 * k)
		OSk.button(self, pr, "+", "press" if _down == "inc" else "", 12.0 * k)
		_hits.append([mr, "dec"])
		_hits.append([pr, "inc"])
	var can: bool = ( not selling and room() > 0 and tc.has_transport()) or selling or kind != "good"
	var why: = "" if can else ("Summon a transport first." if not tc.has_transport() else ("Your transport already carries %d goods." % tc.cargo_count() if tc.cargo_count() >= tc.max_goods() else "You cannot buy more of this good now."))
	if why != "":
		_txt(Vector2(10, _hh() - 52.0), why, 10.5, Color8(255, 130, 110), 700, HORIZONTAL_ALIGNMENT_CENTER, W - 20.0)
	var ok: = _r(Rect2(85, _hh() - 40.0, 72, 24))
	OSk.button(self, ok, "Confirm", "disable" if not can else ("press" if _down == "ok" else ""), 12.0 * k)
	if can:
		_hits.append([ok, "ok"])

func _gold(n: int) -> String:
	var neg: = n < 0
	var s: = str(absi(n))
	var out: = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + s + out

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
	match id:
		"close":
			close()
		"dec":
			count = maxi(1, count - 1)
		"inc":
			count = mini(maxi(1, room()) if not selling else 99, count + 1)
		"ok":
			if selling:
				tc._send("trade.sell", {"id": gid, "qty": count})
			else:
				tc.buy(gid, count)
			close()
	queue_redraw()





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




var p_sell_price: = -1
