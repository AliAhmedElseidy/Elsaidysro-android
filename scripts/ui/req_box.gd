extends RefCounted











const OrigWin: = preload("res://scripts/ui/orig_win.gd")
const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const AUTO_DECLINE_S: = 10.0
const BTN_TEXT: = Color8(254, 251, 216)

const BTN_W: = 100.0
const BTN_H: = 32.0


var kind: = "party"
var win: OrigWin
var t0: = 0
var key: = ""

func _init(p_kind: String) -> void :
	kind = p_kind
	win = OrigWin.new("req_" + kind, Vector2(300.0, 176.0) if kind == "party" else Vector2(308.0, 148.0))


func touch(req_key: String) -> void :
	if req_key != key:
		key = req_key
		t0 = Time.get_ticks_msec()

func left_s() -> float:
	return maxf(0.0, secs() - (Time.get_ticks_msec() - t0) / 1000.0)


func secs() -> float:
	return 30.0 if kind in ["exchange", "trade"] else AUTO_DECLINE_S

func expired() -> bool:
	return key != "" and left_s() <= 0.0


func rect(css: Vector2) -> Rect2:
	win._load()
	if win.pos.x >= 0.0:
		return win.rect(css)
	var s: = OrigWin.scale_for(css)
	var sz: = win.size * s
	var casc: = Vector2(20.0, 20.0) * s * float(["party", "guild", "exchange"].find(kind))
	var p: = Vector2((css.x - sz.x) * 0.5, (css.y - sz.y) * 0.32) + casc
	return Rect2(Vector2(clampf(p.x, 0.0, maxf(0.0, css.x - sz.x)), clampf(p.y, 0.0, maxf(0.0, css.y - sz.y))), sz)



func draw(ci: CanvasItem, r: Rect2, k: float, spec: Dictionary, down: = "") -> Array:
	var s: = r.size.x / win.size.x
	var rc: = Rect2(r.position * k, r.size * k)
	if not OSkin.frame9(ci, rc, "frame/msgbox2_window_", k * s * 0.5, "common/com_bg_tile_b"):
		ci.draw_rect(rc, Color(0.05, 0.05, 0.06, 0.96))
	var hits: Array = []
	var at: = func(x: float, y: float, w: float, h: float) -> Rect2:
		return Rect2(r.position + Vector2(x, y) * s, Vector2(w, h) * s)

	var cap: Rect2 = at.call(10.0, 11.0, win.size.x - 21.0, 12.0)
	_text(ci, k, cap, str(spec.get("title", "")), 11.0 * s, OSkin.TITLE_TEXT, 700)
	hits.append([at.call(0.0, 0.0, win.size.x, 38.0), "title"])
	var lines: Array = spec.get("lines", [])
	if kind == "party":
		for i in lines.size():
			_text(ci, k, at.call(16.0, 48.0 + 16.0 * i, 268.0, 12.0), str(lines[i]), 11.0 * s, Color.WHITE, 400)
		for pair in [[44.0, spec.get("exp")], [156.0, spec.get("item")]]:
			if pair[1] == null:
				continue
			var br: Rect2 = at.call(pair[0], 93.0, 100.0, 24.0)
			var brc: = Rect2(br.position * k, br.size * k)
			if not OSkin.art_button(ci, brc, "messagebox/msgbox_blackbox"):
				ci.draw_rect(brc, Color(0.0, 0.0, 0.0, 0.85))
				ci.draw_rect(brc, Color(1, 1, 1, 0.25), false, 1.0)
			_text(ci, k, br, str(pair[1]), 10.5 * s, Color.WHITE, 400)
		if bool(spec.get("members", false)):
			_text(ci, k, at.call(6.0, 121.0, 288.0, 12.0), "Invitation of party member available", 11.0 * s, Color.WHITE, 400)
		hits.append_array(_buttons(ci, k, at.call(win.size.x * 0.5 - 2.0 - BTN_W, 151.0 - BTN_H * 0.5, BTN_W, BTN_H), at.call(win.size.x * 0.5 + 2.0, 151.0 - BTN_H * 0.5, BTN_W, BTN_H), spec, down, s))
	else:
		var ys: = [52.0, 70.0]
		for i in mini(lines.size(), 2):
			_text(ci, k, at.call(4.0, ys[i], 300.0, 12.0), str(lines[i]), 11.0 * s, Color.WHITE, 400)
		hits.append_array(_buttons(ci, k, at.call(win.size.x * 0.5 - 2.0 - BTN_W, 111.0 - BTN_H * 0.5, BTN_W, BTN_H), at.call(win.size.x * 0.5 + 2.0, 111.0 - BTN_H * 0.5, BTN_W, BTN_H), spec, down, s))
	return hits

func _buttons(ci: CanvasItem, k: float, ry: Rect2, rn: Rect2, spec: Dictionary, down: String, s: float) -> Array:
	var out: Array = []
	for b in [[ry, "yes", str(spec.get("yes", "Accept"))], [rn, "no", str(spec.get("no", "Refuse"))]]:
		var br: Rect2 = b[0]
		var brc: = Rect2(br.position * k, br.size * k)
		if not OSkin.button(ci, brc, "", "press" if down == b[1] else "", 11.0 * s * k):
			ci.draw_rect(brc, Color(0.25, 0.22, 0.16, 0.95))
		_text(ci, k, Rect2(br.position + Vector2(0.0, 1.0 * s), br.size), str(b[2]), 13.0 * s, BTN_TEXT, 700)
		out.append([br.grow(6.0 * s), b[1]])
	return out

static func _text(ci: CanvasItem, k: float, r: Rect2, t: String, fs: float, col: Color, weight: int) -> void :
	UiTheme.text(ci, Vector2(r.position.x * k, (r.position.y + r.size.y * 0.5 + fs * 0.36) * k), t, fs * k, col, weight, 
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x * k, true)


func drag_begin(p_canvas: Vector2, css: Vector2) -> void :
	if win.pos.x < 0.0:
		win.pos = rect(css).position
	win.drag_begin(p_canvas, css)

func drag_move(p_canvas: Vector2, k: float, css: Vector2) -> bool:
	return win.drag_move(p_canvas, k, css)

func drag_end() -> void :
	win.drag_end()

func dragging() -> bool:
	return win.dragging()
