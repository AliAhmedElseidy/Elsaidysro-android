extends "res://scripts/ui/party_kit.gd"









const Txt: = preload("res://scripts/ui/login/login_text.gd")
const ART_DIR: = "res://assets/ui/screens/"
const PANEL_BG: = Color(0.031, 0.035, 0.047, 0.975)
const PANEL_LINE: = Color(1, 1, 1, 0.28)

var kb_override: = -1.0
var _kb: = 0.0
var _lift: = 0.0
var _has_vk: = false
var error_text: = ""
var info_text: = ""
var busy: = false
var preview = null

static var _italic: Font = null

func _ready() -> void :
	super._ready()
	modal = true
	_has_vk = DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)
	set_process(false)

func open(_arg = null) -> void :
	visible = true
	_relayout()

func close() -> void :
	if not visible:
		return
	super.release_edits()
	visible = false
	set_process(false)


func _relayout() -> void :
	if not visible or not is_inside_tree():
		return
	k = UiTheme.k(get_viewport())
	_css = get_viewport_rect().size / k
	W = _css.x
	H = _css.y
	_win = Rect2(Vector2.ZERO, _css * k)
	_layout()
	_lift = 0.0
	var fe: = _focused_edit()
	if fe != null and _kb > 0.0:
		var bottom: = (fe.position.y + fe.size.y) / k
		_lift = maxf(0.0, bottom + 8.0 - (_css.y - _kb))
		if _lift > 0.0:
			_win.position.y = - _lift * k
			_layout()
	if list != null:
		list.position = _win.position + list_rect.position * k
		list.size = list_rect.size * k
		scroll = clampf(scroll, 0.0, max_scroll())
	set_process(fe != null)
	redraw()

func _focused_edit() -> LineEdit:
	for e in _edits:
		if e.visible and e.has_focus():
			return e
	return null

func _process(_dt: float) -> void :
	if not visible or _focused_edit() == null:
		set_process(false)
		_set_kb(0.0)
		return
	var c: = 0.0
	if kb_override >= 0.0:
		c = kb_override
	elif _has_vk:
		var px: = float(DisplayServer.virtual_keyboard_get_height())
		if px > 0.0:
			var win_h: = float(DisplayServer.window_get_size().y)
			var scr_h: = float(DisplayServer.screen_get_size().y)
			var covered: = maxf(0.0, px - maxf(0.0, scr_h - win_h))
			c = covered * _css.y / maxf(1.0, win_h)
	_set_kb(c)

func _set_kb(c: float) -> void :
	if absf(c - _kb) < 1.0:
		return
	_kb = c
	_relayout()



func release_edits() -> void :
	pass

func release_now() -> void :
	super.release_edits()

func _on_tap(id: String) -> void :
	if not id.begins_with("x:"):
		release_now()
	_tap(id)

func _tap(_id: String) -> void :
	pass

func _has_point(_pt: Vector2) -> bool:
	return visible


func _draw() -> void :
	_hits.clear()
	_ci = self
	_o = _win.position
	_draw_bg()
	_draw_window()

func _draw_bg() -> void :
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.02, 0.02, 0.024))

func art_tex(name: String) -> Texture2D:
	var p: = ART_DIR + name + ".webp"
	return load(p) if ResourceLoader.exists(p) else null


func art(tex: Texture2D, r: Rect2, mod: = Color.WHITE) -> void :
	if tex != null:
		_ci.draw_texture_rect(tex, _rc(r), false, mod)

func panel(r: Rect2, opaque: = false) -> void :
	box(Rect2(r.position + Vector2(0, 3), r.size), 8.0, Color(0, 0, 0, 0.35))
	box(r, 8.0, Color(PANEL_BG, 1.0) if opaque else PANEL_BG, PANEL_LINE, 0.6)

static func italic_font() -> Font:
	if _italic == null:
		var f: = SystemFont.new()
		f.font_names = PackedStringArray(["Roboto", "Arial", "sans-serif"])
		f.font_italic = true
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_italic = f
	return _italic

func itxt(pos: Vector2, s: String, size: float, col: Color, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	_ci.draw_string(italic_font(), _p(pos), s, align, width * k if width > 0.0 else -1.0, maxi(6, int(round(size * k))), col)


func link(r: Rect2, id: String, label: String, fs: = 11.0) -> void :
	var col: = UiTheme.TEXT if _down == id else UiTheme.TEXT_DIM
	txt(Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), label, fs, col, 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var w: = tw(label, fs)
	hline(r.position.x + (r.size.x - w) * 0.5, UiTheme.baseline(r.position.y, r.size.y, fs) + 2.0, w, Color(col, 0.5))
	hit_add(r, id)


func msg(pos: Vector2, w: float, s: String, col: Color, fs: = 11.0, max_lines: = 3) -> float:
	if s == "":
		return 0.0
	var lines: = wrap_text(s, fs, 400, w, max_lines)
	var y: = pos.y
	for ln in lines:
		txt(Vector2(pos.x, y + fs), ln, fs, col, 400, HORIZONTAL_ALIGNMENT_CENTER, w)
		y += fs + 3.0
	return y - pos.y

func msg_h(s: String, w: float, fs: = 11.0, max_lines: = 3) -> float:
	if s == "":
		return 0.0
	return wrap_text(s, fs, 400, w, max_lines).size() * (fs + 3.0)


func arrow_selector(r: Rect2, id: String, label: String, value: String, fs: = 11.0) -> void :
	txt(Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), label, fs, UiTheme.TEXT_DIM, 400)
	var bw: = r.size.y
	var ctl: = Rect2(r.position.x + r.size.x * 0.34, r.position.y, r.size.x * 0.66, r.size.y)
	var pr: = Rect2(ctl.position, Vector2(bw, bw))
	var nr: = Rect2(ctl.end.x - bw, ctl.position.y, bw, bw)
	for pair in [[pr, id + ":prev", "‹"], [nr, id + ":next", "›"]]:
		var down: bool = _down == pair[1]
		box(pair[0], 4.0, Color(1, 1, 1, 0.16) if down else Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.35))
		txt(Vector2(pair[0].position.x, UiTheme.baseline(pair[0].position.y, pair[0].size.y, fs + 5.0) - 1.0), pair[2], fs + 5.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, pair[0].size.x)
		hit_add(pair[0], pair[1])
	var vw: = ctl.size.x - bw * 2.0 - 8.0
	txt(Vector2(pr.end.x + 4.0, UiTheme.baseline(r.position.y, r.size.y, fs)), fit(value, fs, 700, vw), fs, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, vw)


func toggle(r: Rect2, id: String, items: Array, cur: String, fs: = 11.0) -> void :
	var n: = items.size()
	var gap: = 4.0
	var w: = (r.size.x - gap * (n - 1)) / float(n)
	for i in n:
		var iid: = str(items[i][0])
		var tr: = Rect2(r.position.x + i * (w + gap), r.position.y, w, r.size.y)
		var on: = iid == cur
		var down: = _down == id + ":" + iid
		box(tr, 4.0, Color(1, 1, 1, 0.9) if on else (Color(1, 1, 1, 0.12) if down else Color(1, 1, 1, 0.04)), Color(1, 1, 1, 0.9) if on else Color(1, 1, 1, 0.3))
		txt(Vector2(tr.position.x, UiTheme.baseline(tr.position.y, tr.size.y, fs)), str(items[i][1]), fs, Color(0.06, 0.065, 0.075) if on else UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
		hit_add(tr, id + ":" + iid)


func draw_preview(r: Rect2) -> void :
	if preview == null:
		return
	var tex: Texture2D = preview.texture()
	if tex != null and preview.has_image:
		_ci.draw_texture_rect(tex, _rc(r), false)
	if preview.busy:
		txt(Vector2(r.position.x, r.end.y - 14.0), Txt.t("cs.preview_loading"), 10.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func preview_px(r: Rect2) -> Vector2i:
	var vr: = get_viewport().get_visible_rect().size
	var ws: = Vector2(DisplayServer.window_get_size())
	var phys: = maxf(1.0, ws.x / maxf(1.0, vr.x)) if ws.x > 0.0 else 1.0
	var s: = minf(k * phys, 4.0)
	return Vector2i(int(r.size.x * s), int(r.size.y * s))


func tap_id(id: String) -> bool:
	var c: = hit_center(id)
	if c.x < 0.0:
		return false
	tap(c)
	return true






const CS_DIR: = "res://assets/ui/login/charsel/"
const GOLD: = Color8(233, 203, 138)
const GOLD_DIM: = Color8(178, 150, 96)
const BTN_TEXT: = Color(0.97, 0.95, 0.88)
var _cs_tex: = {}

func cs_tex(name: String) -> Texture2D:
	if not _cs_tex.has(name):
		var p: = CS_DIR + name + ".png"
		var hd: Texture2D = load("res://scripts/ui/hd_ui.gd").file(p)
		_cs_tex[name] = hd if hd != null else (load(p) if ResourceLoader.exists(p) else null)
	return _cs_tex[name]



func nine(tex: Texture2D, r: Rect2, m: float, dm: float, mod: = Color.WHITE, center_fill: = Color(0, 0, 0, 0)) -> void :
	if tex == null or r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var R: = _rc(r)
	var ts: = tex.get_size()
	var d: = minf(dm * k, minf(R.size.x, R.size.y) * 0.5)
	var mx: = minf(m, ts.x * 0.5)
	var my: = minf(m, ts.y * 0.5)
	var xs: = [0.0, mx, ts.x - mx, ts.x]
	var ys: = [0.0, my, ts.y - my, ts.y]
	var xd: = [R.position.x, R.position.x + d, R.end.x - d, R.end.x]
	var yd: = [R.position.y, R.position.y + d, R.end.y - d, R.end.y]
	for i in 3:
		for j in 3:
			var dst: = Rect2(xd[i], yd[j], xd[i + 1] - xd[i], yd[j + 1] - yd[j])
			if dst.size.x <= 0.0 or dst.size.y <= 0.0:
				continue
			if i == 1 and j == 1 and center_fill.a > 0.0:
				_ci.draw_rect(dst, center_fill)
				continue
			_ci.draw_texture_rect_region(tex, dst, Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j]), mod)




func letterbox(tex: Texture2D, y: float, h: float, ornament_left: bool) -> void :
	if tex == null:
		return
	var ts: = tex.get_size()
	var s: = h / ts.y
	var aw: = ts.x * s
	var hw: = ts.x * 0.5 * s
	var W_: = _css.x
	if ornament_left:
		art(tex, Rect2(0.0, y, aw, h))
		var x: = aw
		while x < W_:
			_ci.draw_texture_rect_region(tex, _rc(Rect2(x, y, hw, h)), Rect2(ts.x * 0.5, 0.0, ts.x * 0.5, ts.y))
			x += hw
	else:
		var x0: = W_ - aw
		art(tex, Rect2(x0, y, aw, h))
		var x: = x0
		while x > 0.0:
			x -= hw
			_ci.draw_texture_rect_region(tex, _rc(Rect2(x, y, hw, h)), Rect2(0.0, 0.0, ts.x * 0.5, ts.y))


func stxt(pos: Vector2, s: String, size: float, col: Color, weight: = 700, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(_ci, _o + pos * k, s, size * k, col, weight, align, width * k if width > 0.0 else -1.0, true)


func gold_title(pos: Vector2, s: String, size: float, width: = -1.0, align: = HORIZONTAL_ALIGNMENT_LEFT) -> void :
	UiTheme.text(_ci, _o + (pos + Vector2(0.0, maxf(1.0, size * 0.09))) * k, s, size * k, Color(0, 0, 0, 0.9), 800, align, width * k if width > 0.0 else -1.0)
	UiTheme.text(_ci, _o + pos * k, s, size * k, GOLD, 800, align, width * k if width > 0.0 else -1.0)



func art_button(r: Rect2, id: String, label: String, base: = "button_europe", disabled: = false, fs: = 12.5) -> void :
	var down: = _down == id and not disabled
	var tex: = cs_tex(base + "_press") if down else null
	if tex == null:
		tex = cs_tex(base)
	nine(tex, r, 7.0, 5.0, Color(0.62, 0.62, 0.62, 0.85) if disabled else Color.WHITE)
	var col: = Color(BTN_TEXT, 0.45) if disabled else BTN_TEXT
	stxt(Vector2(r.position.x + 4.0, UiTheme.baseline(r.position.y, r.size.y, fs)), fit(label, fs, 700, r.size.x - 10.0), fs, col, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)
	hit_add(r, ("x:" + id) if disabled else id)



func art_pic(r: Rect2, id: String, base: String, pic: Rect2, disabled: = false) -> void :
	var down: = _down == id and not disabled
	var tex: = cs_tex(base + "_press") if down else null
	if tex == null:
		tex = cs_tex(base)
	if tex != null:
		art(tex, pic, Color(0.55, 0.55, 0.55, 0.8) if disabled else Color.WHITE)
	hit_add(r, ("x:" + id) if disabled else id)


static func pic_in(tex: Texture2D, r: Rect2, h: float) -> Rect2:
	if tex == null:
		return r
	var w: = tex.get_width() * h / maxf(1.0, float(tex.get_height()))
	return Rect2(r.get_center() - Vector2(w, h) * 0.5, Vector2(w, h))


func wrap_para(s: String, fs: float, weight: int, w: float, max_lines: = 99) -> PackedStringArray:
	var out: = PackedStringArray()
	for para in s.split("\n"):
		var p: = para.strip_edges()
		if p == "":
			continue
		for ln in wrap_text(p, fs, weight, w, max_lines - out.size()):
			out.append(ln)
		if out.size() >= max_lines:
			break
	return out
