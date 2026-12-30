extends Control









signal closed

const SHIELD: = Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.38)
const K_OK: = Color("#5dbb63")
const DANGER: = Color("#c9484f")
const DANGER_BG: = Color(0.42, 0.1, 0.12, 0.92)
const TAP_SLOP: = 8.0
const CONFIRM_MS: = 3000
const PANEL_BORDER: = Color(1, 1, 1, 0.3)

var root = null
var k: = 2.0
var sent_log: Array = []
var _css: = Vector2(820, 360)
var _win: = Rect2()
var W: = 400.0
var H: = 300.0
var modal: = false

var _hits: Array = []
var _lhits: Array = []
var _down: = ""
var _down_idx: = -1
var _down_at: = Vector2.ZERO
var _down_in_list: = false
var _dragging: = false
var _scroll0: = 0.0
var _armed: = {}
var _arm_seq: = 0
var _edits: Array = []


var list: Control = null
var list_rect: = Rect2()
var scroll: = 0.0
var content_h: = 0.0


var _ci: CanvasItem = null
var _o: = Vector2.ZERO

var _tick: Timer = null

static var _race_tex: = {}

func _init() -> void :
	_ci = self

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_tick = Timer.new()
	_tick.one_shot = false
	_tick.timeout.connect(_on_tick)
	add_child(_tick)
	get_viewport().size_changed.connect(_relayout)


func _size() -> Vector2:
	return Vector2(W, H)

func _layout() -> void :
	pass

func _draw_window() -> void :
	pass

func _draw_list() -> void :
	pass

func _on_tap(_id: String) -> void :
	pass

func _on_tick() -> void :
	pass


func main_node():
	return root.main if root != null and root.get("main") != null else null

func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d])
	if sent_log.size() > 64:
		sent_log.pop_front()
	var net: = get_node_or_null("/root/Net")
	if net:
		net.send(t, d)

func _toast(msg: String) -> void :
	if root != null and root.has_method("toast"):
		root.toast(msg)

func _want_tick(on: bool, secs: = 1.0) -> void :
	if _tick == null:
		return
	if on:
		if _tick.is_stopped() or absf(_tick.wait_time - secs) > 0.001:
			_tick.wait_time = secs
			_tick.start()
	elif not _tick.is_stopped():
		_tick.stop()

func redraw() -> void :
	queue_redraw()
	if list != null:
		list.queue_redraw()

func now_ms() -> float:
	var net: = get_node_or_null("/root/Net")
	if net != null and net.has_method("server_now"):
		var t: = float(net.server_now())
		if t > 1000000000000.0:
			return t
	return Time.get_unix_time_from_system() * 1000.0


func _relayout() -> void :
	if not visible or not is_inside_tree():
		return
	k = UiTheme.k(get_viewport())
	_css = get_viewport_rect().size / k
	var s: = _size()
	W = s.x
	H = s.y
	var x: = maxf(4.0, roundf((_css.x - W) * 0.5))
	var y: = maxf(4.0, roundf((_css.y - H) * 0.5))
	if _edit_focus():
		y = 4.0
	_win = Rect2(x * k, y * k, W * k, H * k)
	_layout()


	if _pk_kb > 0.0:
		for e in _edits:
			if e.visible and e.has_focus():
				var over: float = (e.position.y + e.size.y) - (get_viewport_rect().size.y - _pk_kb * k - 6.0 * k)
				if over > 0.0:
					_win.position.y -= over
					_layout()
				break
	if list != null:
		list.position = _win.position + list_rect.position * k
		list.size = list_rect.size * k
		scroll = clampf(scroll, 0.0, max_scroll())
	redraw()

var _pk_kb: = 0.0

func _process(_dt: float) -> void :
	if not visible or not _edit_focus():
		set_process(false)
		if _pk_kb != 0.0:
			_pk_kb = 0.0
			_relayout()
		return
	var c: = 0.0
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var px: = float(DisplayServer.virtual_keyboard_get_height())
		if px > 0.0:
			var win_h: = float(DisplayServer.window_get_size().y)
			var scr_h: = float(DisplayServer.screen_get_size().y)
			var covered: = maxf(0.0, px - maxf(0.0, scr_h - win_h))
			c = covered * _css.y / maxf(1.0, win_h)
	if absf(c - _pk_kb) >= 1.0:
		_pk_kb = c
		_relayout()

func _r(r: Rect2) -> Rect2:
	return Rect2(_win.position + r.position * k, r.size * k)

func make_list() -> void :
	list = Control.new()
	list.clip_contents = true
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.draw.connect(_list_draw)
	add_child(list)

func max_scroll() -> float:
	return maxf(0.0, content_h - list_rect.size.y)

func scroll_to(v: float) -> void :
	var nv: = clampf(v, 0.0, max_scroll())
	if absf(nv - scroll) > 0.01:
		scroll = nv
		if list != null:
			list.queue_redraw()

func _list_draw() -> void :
	_lhits.clear()
	_ci = list
	_o = ( - list_rect.position - Vector2(0, scroll)) * k
	_draw_list()
	_ci = self
	_o = _win.position

	if content_h > list_rect.size.y + 1.0:
		var track: = list_rect.size.y
		var th: = maxf(18.0, track * track / content_h)
		var ty: = (track - th) * (scroll / maxf(1.0, max_scroll()))
		UiTheme.rrect(list, Rect2((list_rect.size.x - 4.0) * k, ty * k, 3.0 * k, th * k), 1.5 * k, Color(1, 1, 1, 0.28))

func _draw() -> void :
	_hits.clear()
	_ci = self
	_o = _win.position
	if modal:
		draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), SHIELD)
	_draw_window()
	if _P409_OSK.p409_debug:
		_p409_dbg()


func _p(v: Vector2) -> Vector2:
	return _o + v * k

func _rc(r: Rect2) -> Rect2:
	return Rect2(_o + r.position * k, r.size * k)

func hit_add(r: Rect2, id: String) -> void :
	var cr: = _rc(r)
	if _ci == list and list != null:
		cr.position += list.position
		cr = cr.intersection(Rect2(list.position, list.size))
		if cr.size.x <= 0.0 or cr.size.y <= 0.0:
			return
		_lhits.append([cr, id])
	else:
		_hits.append([cr, id])

func txt(pos: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(_ci, _o + pos * k, s, size * k, col, weight, align, width * k if width > 0.0 else -1.0)

func tw(s: String, size: float, weight: = 400) -> float:
	return UiTheme.text_w(s, size * k, weight) / k

func box(r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0), bw: = 0.5) -> void :
	UiTheme.rrect(_ci, _rc(r), radius * k, fill, border, maxf(1.0, bw * k) if border.a > 0.0 else 0.0)

func hline(x: float, y: float, w: float, col: = UiTheme.LINE_SOFT) -> void :
	_ci.draw_rect(Rect2(_p(Vector2(x, y)), Vector2(w * k, maxf(1.0, 0.5 * k))), col)


func fit(s: String, size: float, weight: int, maxw: float) -> String:
	if tw(s, size, weight) <= maxw:
		return s
	var t: = s
	while t.length() > 1 and tw(t + "…", size, weight) > maxw:
		t = t.substr(0, t.length() - 1)
	return t.strip_edges() + "…"


func wrap_text(s: String, size: float, weight: int, maxw: float, max_lines: = 99) -> PackedStringArray:
	var out: = PackedStringArray()
	var cur: = ""
	var words: = s.split(" ", false)
	var i: = 0
	while i < words.size():
		var w: String = words[i]
		var cand: = w if cur == "" else cur + " " + w
		if tw(cand, size, weight) <= maxw or cur == "":
			cur = cand
			i += 1
			continue
		out.append(cur)
		cur = ""
		if out.size() >= max_lines:
			break
	if cur != "" and out.size() < max_lines:
		out.append(cur)
	if i < words.size() and out.size() > 0:
		var rest: = out[out.size() - 1]
		while i < words.size():
			rest += " " + words[i]
			i += 1
		out[out.size() - 1] = fit(rest, size, weight, maxw)
	return out

func bar(r: Rect2, pct: float, fill: Color, track: = Color(1, 1, 1, 0.08)) -> void :
	box(r, minf(3.0, r.size.y * 0.5), track, Color(0, 0, 0, 0.55))
	var p: = clampf(pct, 0.0, 100.0)
	if p > 0.0:
		var fr: = Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * p / 100.0), r.size.y))
		box(fr, minf(3.0, r.size.y * 0.5), fill)

func hp_bar(r: Rect2, pct: float, a: = 1.0) -> void :
	box(r, minf(2.0, r.size.y * 0.5), Color(0, 0, 0, 0.55))
	var p: = clampf(pct, 0.0, 100.0)
	if p > 0.0:
		UiTheme.vgrad_bar(_ci, _rc(Rect2(r.position, Vector2(r.size.x * p / 100.0, r.size.y))), Color(UiTheme.HP_A, a), Color(UiTheme.HP_B, a), 0.0)

func mp_bar(r: Rect2, pct: float) -> void :
	box(r, minf(2.0, r.size.y * 0.5), Color(0, 0, 0, 0.55))
	var p: = clampf(pct, 0.0, 100.0)
	if p > 0.0:
		UiTheme.vgrad_bar(_ci, _rc(Rect2(r.position, Vector2(r.size.x * p / 100.0, r.size.y))), UiTheme.MP_A, UiTheme.MP_B, 0.0)


func button(r: Rect2, id: String, label: String, variant: = "", disabled: = false, fs: = 12.0) -> void :
	var down: = _down == id and not disabled
	if p153_button(r, id, label, variant, disabled, down, fs):
		return
	var fill: = Color(0.24, 0.245, 0.26) if down else Color(0.14, 0.145, 0.16, 0.96)
	var border: = Color(1, 1, 1, 0.5)
	var tc: = UiTheme.TEXT
	match variant:
		"primary":
			fill = Color(1, 1, 1) if down else Color(0.88, 0.885, 0.9)
			border = Color(1, 1, 1, 0.95)
			tc = Color(0.06, 0.065, 0.075)
		"danger":
			fill = Color(0.55, 0.14, 0.16, 0.98) if down else DANGER_BG
			border = Color(0.9, 0.42, 0.45, 0.9)
			tc = Color(1, 0.93, 0.93)
	if disabled:
		fill.a *= 0.45
		border.a *= 0.4
		tc.a *= 0.42
	box(r, 4.0, fill, border)
	txt(Vector2(r.position.x + 4.0, UiTheme.baseline(r.position.y, r.size.y, fs)), fit(label, fs, 700, r.size.x - 8.0), fs, tc, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)
	hit_add(r, ("x:" + id) if disabled else id)


func confirm_button(r: Rect2, id: String, label: String, confirm_label: String, variant: = "", disabled: = false, fs: = 12.0) -> void :
	var armed: = _armed.has(id)
	button(r, id, confirm_label if armed else label, "danger" if armed else variant, disabled, fs)

func is_armed(id: String) -> bool:
	return _armed.has(id)


func confirm_tap(id: String) -> bool:
	if _armed.has(id):
		_armed.erase(id)
		redraw()
		return true
	_arm_seq += 1
	var tok: = _arm_seq
	_armed[id] = tok
	redraw()
	if is_inside_tree():
		get_tree().create_timer(CONFIRM_MS / 1000.0).timeout.connect( func():
			if _armed.get(id, -1) == tok:
				_armed.erase(id)
				redraw())
	return false

func disarm_all() -> void :
	_armed.clear()


func badge(pos: Vector2, label: String, tone: String, fs: = 10.0) -> float:
	var w: = tw(label, fs, 700) + 10.0
	var h: = fs + 6.0
	var r: = Rect2(pos, Vector2(w, h))
	if p153_badge(r, label, tone, fs):
		return w
	match tone:
		"ok":
			box(r, 3.0, Color(0.36, 0.73, 0.39, 0.18), Color(0.36, 0.73, 0.39, 0.75))
			txt(Vector2(pos.x, UiTheme.baseline(pos.y, h, fs)), label, fs, Color(0.62, 0.9, 0.64), 700, HORIZONTAL_ALIGNMENT_CENTER, w)
		"strong":
			box(r, 3.0, Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.85))
			txt(Vector2(pos.x, UiTheme.baseline(pos.y, h, fs)), label, fs, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, w)
		_:
			box(r, 3.0, Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.22))
			txt(Vector2(pos.x, UiTheme.baseline(pos.y, h, fs)), label, fs, UiTheme.TEXT_OFF, 700, HORIZONTAL_ALIGNMENT_CENTER, w)
	return w

func badge_w(label: String, fs: = 10.0) -> float:
	return tw(label, fs, 700) + 10.0


func share_badges(pos: Vector2, exp_share: bool, item_share: bool, fs: = 10.0) -> float:
	var x: = pos.x
	x += badge(Vector2(x, pos.y), "EXP share", "ok" if exp_share else "muted", fs) + 4.0
	x += badge(Vector2(x, pos.y), "Item share", "ok" if item_share else "muted", fs) + 4.0
	if not exp_share and not item_share:
		x += badge(Vector2(x, pos.y), "LTP", "strong", fs) + 4.0
	return x - pos.x - 4.0


func check(r: Rect2, id: String, label: String, on: bool, fs: = 12.0) -> void :
	var s: = 16.0
	var b: = Rect2(r.position.x, r.position.y + (r.size.y - s) * 0.5, s, s)
	box(b, 3.0, Color(1, 1, 1, 0.9) if on else Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.75))
	if on:
		var a: = _p(b.position + Vector2(3.5, 8.0))
		var m: = _p(b.position + Vector2(6.8, 11.5))
		var c: = _p(b.position + Vector2(12.5, 4.5))
		_ci.draw_polyline(PackedVector2Array([a, m, c]), Color(0.06, 0.065, 0.075), maxf(1.5, 2.0 * k), true)
	txt(Vector2(b.end.x + 8.0, UiTheme.baseline(r.position.y, r.size.y, fs)), label, fs, UiTheme.TEXT, 400)
	hit_add(r, id)


func crown(pos: Vector2, s: float, col: = UiTheme.TEXT) -> void :
	var p: = PackedVector2Array([
		_p(pos + Vector2(0.0, s * 0.85)), _p(pos + Vector2(0.0, s * 0.25)), _p(pos + Vector2(s * 0.28, s * 0.55)), 
		_p(pos + Vector2(s * 0.5, s * 0.1)), _p(pos + Vector2(s * 0.72, s * 0.55)), _p(pos + Vector2(s, s * 0.25)), 
		_p(pos + Vector2(s, s * 0.85))])
	_ci.draw_colored_polygon(p, col)


const RACE_SVG: = {
	"chinese": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 64 64\" width=\"64\" height=\"64\"><defs><linearGradient id=\"g\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#f6e29a\"/><stop offset=\"1\" stop-color=\"#b07d24\"/></linearGradient><radialGradient id=\"r\" cx=\"0.42\" cy=\"0.38\" r=\"0.78\"><stop offset=\"0\" stop-color=\"#ec4a30\"/><stop offset=\"1\" stop-color=\"#6d1210\"/></radialGradient></defs><circle cx=\"32\" cy=\"32\" r=\"28\" fill=\"url(#g)\"/><circle cx=\"32\" cy=\"32\" r=\"28\" fill=\"none\" stroke=\"#6e4d13\" stroke-width=\"1.2\"/><circle cx=\"32\" cy=\"32\" r=\"22\" fill=\"url(#r)\"/><path d=\"M23 45C15 39 17 26 28 24c8-1.4 13 4.4 11 10.4-1.6 5-8 6-10.6 2.2\" fill=\"none\" stroke=\"url(#g)\" stroke-width=\"4.6\" stroke-linecap=\"round\"/><circle cx=\"29.6\" cy=\"35.2\" r=\"3.1\" fill=\"url(#g)\"/><circle cx=\"30.6\" cy=\"34.6\" r=\"1\" fill=\"#6d1210\"/></svg>", 
	"european": "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 64 64\" width=\"64\" height=\"64\"><defs><linearGradient id=\"g\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#f6e29a\"/><stop offset=\"1\" stop-color=\"#b07d24\"/></linearGradient><linearGradient id=\"b\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#4360d8\"/><stop offset=\"1\" stop-color=\"#172a80\"/></linearGradient><clipPath id=\"s\"><path d=\"M14 11H50V30C50 44 42 52 32 56 22 52 14 44 14 30Z\"/></clipPath></defs><path d=\"M14 11H50V30C50 44 42 52 32 56 22 52 14 44 14 30Z\" fill=\"url(#b)\"/><g clip-path=\"url(#s)\" fill=\"url(#g)\"><rect x=\"28.5\" y=\"8\" width=\"7\" height=\"50\"/><rect x=\"11\" y=\"24.5\" width=\"42\" height=\"7\"/></g><g clip-path=\"url(#s)\" fill=\"url(#g)\" opacity=\"0.92\"><circle cx=\"21\" cy=\"19\" r=\"2.3\"/><circle cx=\"43\" cy=\"19\" r=\"2.3\"/><circle cx=\"21\" cy=\"41\" r=\"2.3\"/><circle cx=\"43\" cy=\"41\" r=\"2.3\"/></g><path d=\"M14 11H50V30C50 44 42 52 32 56 22 52 14 44 14 30Z\" fill=\"none\" stroke=\"url(#g)\" stroke-width=\"3\" stroke-linejoin=\"round\"/></svg>", 
}



static var _plain: = {}

static func plain_tex(src: Texture2D) -> Texture2D:
	if src == null:
		return null
	var key: = src.resource_path if src.resource_path != "" else str(src.get_instance_id())
	if _plain.has(key):
		return _plain[key]
	var img: = src.get_image()
	var out: Texture2D = src
	if img != null:
		if img.is_compressed():
			img.decompress()
		if img.has_mipmaps():
			img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		out = ImageTexture.create_from_image(img)
		if Vector2i(src.get_size()) != img.get_size():
			(out as ImageTexture).set_size_override(Vector2i(src.get_size()))
	_plain[key] = out
	return out

static func race_tex(race: String, px: float) -> Texture2D:
	var key: = "%s|%d" % [race, int(px)]
	if _race_tex.has(key):
		return _race_tex[key]
	var svg: String = RACE_SVG.get(race, RACE_SVG.chinese)
	var img: = Image.new()
	var tex: Texture2D = null
	if img.load_svg_from_string(svg, maxf(0.1, px / 64.0)) == OK:
		tex = ImageTexture.create_from_image(img)
	_race_tex[key] = tex
	return tex


static func race_of_style(style: String) -> String:
	return "european" if style.begins_with("europe") else "chinese"

func race_icon(pos: Vector2, s: float, race: String) -> void :
	var t: = race_tex(race, s * k)
	if t != null:
		_ci.draw_texture_rect(t, _rc(Rect2(pos, Vector2(s, s))), false)


func make_edit(maxlen: int, ph: String, number: = false) -> LineEdit:
	var e: = LineEdit.new()
	e.max_length = maxlen
	e.placeholder_text = ph
	e.virtual_keyboard_enabled = true
	e.virtual_keyboard_show_on_focus = true
	if number:
		e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.select_all_on_focus = number
	e.caret_blink = true
	e.mouse_filter = Control.MOUSE_FILTER_STOP
	e.focus_entered.connect( func():
		_relayout.call_deferred()
		set_process(true))
	e.focus_exited.connect( func(): _relayout.call_deferred())
	e.visible = false
	add_child(e)
	_edits.append(e)
	return e



static func ascii_only(e: LineEdit, allow_space: = false) -> void :
	e.text_changed.connect( func(t: String):
		var out: = ""
		for i in t.length():
			var c: = t.unicode_at(i)
			if c > 32 and c < 127 or (allow_space and c == 32):
				out += t[i]
		if out != t:
			var col: = e.caret_column - (t.length() - out.length())
			e.text = out
			e.caret_column = clampi(col, 0, out.length()))

func place_edit(e: LineEdit, r: Rect2, fs: = 13.0) -> void :
	e.position = _win.position + r.position * k
	e.size = r.size * k
	e.add_theme_font_override("font", UiTheme.font(400))
	e.add_theme_font_size_override("font_size", int(round(fs * k)))
	e.add_theme_color_override("font_color", UiTheme.TEXT)
	e.add_theme_color_override("font_placeholder_color", UiTheme.TEXT_OFF)
	e.add_theme_color_override("caret_color", UiTheme.TEXT)
	e.add_theme_color_override("selection_color", Color(1, 1, 1, 0.25))
	e.add_theme_constant_override("caret_width", maxi(1, int(round(1.2 * k))))
	e.add_theme_constant_override("minimum_character_width", 0)
	e.custom_minimum_size = Vector2.ZERO
	for st in ["normal", "read_only"]:
		e.add_theme_stylebox_override(st, _edit_box(UiTheme.LINE_SOFT, true))
	e.add_theme_stylebox_override("focus", _edit_box(UiTheme.LINE, false))

func _edit_box(border: Color, fill: bool) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.draw_center = fill
	sb.bg_color = Color(0, 0, 0, 0.35)
	sb.border_color = border
	sb.set_border_width_all(maxi(1, int(round(0.8 * k))))
	sb.set_corner_radius_all(int(round(4.0 * k)))
	sb.content_margin_left = 8.0 * k
	sb.content_margin_right = 8.0 * k
	return sb

func _edit_focus() -> bool:
	for e in _edits:
		if e.visible and e.has_focus():
			return true
	return false

func release_edits() -> void :
	for e in _edits:
		if e.has_focus():
			e.release_focus()


func _has_point(pt: Vector2) -> bool:
	return visible and (modal or _win.has_point(pt) or p409_close_at(pt))

func hit_at(pos: Vector2) -> String:
	for i in range(_hits.size() - 1, -1, -1):
		if (_hits[i][0] as Rect2).has_point(pos):
			return str(_hits[i][1])
	if list != null and list.visible and Rect2(list.position, list.size).has_point(pos):
		for i in range(_lhits.size() - 1, -1, -1):
			if (_lhits[i][0] as Rect2).has_point(pos):
				return str(_lhits[i][1])
		return "list"
	if _win.has_point(pos):
		return "panel"
	return "backdrop"

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and list != null and Rect2(list.position, list.size).has_point(ev.position):
			if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
				scroll_to(scroll - 40.0)
			elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				scroll_to(scroll + 40.0)
		accept_event()
		return
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenDrag:
		accept_event()
		if ev.index != _down_idx:
			return
		if not _dragging and _down_in_list and max_scroll() > 0.0 and absf(ev.position.y - _down_at.y) > TAP_SLOP * k:
			_dragging = true
			_down = ""
			redraw()
		if _dragging:
			scroll_to(_scroll0 - (ev.position.y - _down_at.y) / k)
		return
	if not (ev is InputEventScreenTouch):
		return
	accept_event()
	if ev.pressed:
		if _down_idx != -1:
			return
		release_edits()
		_down_idx = ev.index
		_down_at = ev.position
		_dragging = false
		_scroll0 = scroll
		_down_in_list = list != null and list.visible and Rect2(list.position, list.size).has_point(ev.position)
		_down = hit_at(ev.position)
		redraw()
	elif ev.index == _down_idx:
		var was: = _down
		var drag: = _dragging
		_down_idx = -1
		_dragging = false
		_down = ""
		redraw()
		if drag or ev.canceled:
			return
		var h: = hit_at(ev.position)
		if h != was:
			return
		_on_tap(h)


func tap(pos: Vector2) -> void :
	var a: = InputEventScreenTouch.new()
	a.index = 0
	a.position = pos
	a.pressed = true
	_gui_input(a)
	var b: = InputEventScreenTouch.new()
	b.index = 0
	b.position = pos
	b.pressed = false
	_gui_input(b)


func hit_center(id: String) -> Vector2:
	for h in _hits + _lhits:
		if str(h[1]) == id:
			return (h[0] as Rect2).get_center()
	return Vector2(-1, -1)

func has_hit(id: String) -> bool:
	return hit_center(id).x >= 0.0


func chrome(title: String) -> void :



	if _hd_chrome(title):
		return
	box(Rect2(0, 0, W, H), 10.0, UiTheme.BG, PANEL_BORDER)
	var tr: = Rect2(8, 6, W - 16, 40)
	box(tr, 8.0, Color(0.04, 0.043, 0.05, 0.88), PANEL_BORDER)
	txt(Vector2(20, UiTheme.baseline(tr.position.y, tr.size.y, 14.0)), title, 14.0, UiTheme.TEXT, 700)
	var cr: = Rect2(W - 52, 9, 38, 34)
	box(cr, 4.0, Color(0.2, 0.2, 0.22, 0.95) if _down == "close" else Color(0.1, 0.102, 0.11, 0.95), PANEL_BORDER)
	txt(Vector2(cr.position.x, UiTheme.baseline(cr.position.y, cr.size.y, 15.0)), "✕", 15.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
	hit_add(cr, "close")

const HD_FRAME_S: = 0.6

func _hd_chrome(title: String) -> bool:
	var OS_ = load("res://scripts/ui/orig_skin.gd")
	if not OS_.frame9(_ci, _rc(Rect2(0, 0, W, H)), "frame/mframe_wnd_", HD_FRAME_S * k, "common/com_bg_tile_a"):
		return false
	var sc: = 16.5 * HD_FRAME_S
	txt(Vector2(16.0, sc + 12.0 * 0.36), title, 13.0, UiTheme.TEXT, 700)
	var cr: = Rect2(W - 34.0, sc - 10.0, 20.0, 20.0)
	OS_.art_button(_ci, _rc(cr), "common/com_windowclose", _down == "close")
	p409_close_hit(cr, Rect2(W - 52.0, 0.0, 48.0, 36.0))
	return true


func tabs(r: Rect2, items: Array, cur: String, fs: = 12.0) -> void :
	var n: = items.size()
	var gap: = 4.0
	var w: = (r.size.x - gap * (n - 1)) / float(n)
	for i in n:
		var id: = str(items[i][0])
		var tr: = Rect2(r.position.x + i * (w + gap), r.position.y, w, r.size.y)
		var on: = id == cur
		var down: = _down == "tab:" + id
		if p153_tab(tr, on, down):
			txt(Vector2(tr.position.x, UiTheme.baseline(tr.position.y, tr.size.y, fs)), str(items[i][1]), fs, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700 if on else 400, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
			hit_add(tr, "tab:" + id)
			continue
		box(tr, 5.0, Color(1, 1, 1, 0.16) if on else (Color(1, 1, 1, 0.08) if down else Color(1, 1, 1, 0.03)), Color(1, 1, 1, 0.75) if on else Color(1, 1, 1, 0.2))
		txt(Vector2(tr.position.x, UiTheme.baseline(tr.position.y, tr.size.y, fs)), str(items[i][1]), fs, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700 if on else 400, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
		hit_add(tr, "tab:" + id)





func p153_on() -> bool:
	return not get_script().resource_path.ends_with("login_kit.gd") and load("res://scripts/ui/orig_skin.gd").tex("common/com_button") != null

func p153_button(r: Rect2, id: String, label: String, variant: String, disabled: bool, down: bool, fs: float) -> bool:
	if not p153_on():
		return false
	var OS_ = load("res://scripts/ui/orig_skin.gd")
	var st: = "disable" if disabled else ("press" if down else "")
	if not OS_.button(_ci, _rc(r), "", st, fs * k):
		return false
	var tc: Color = OS_.BTN_TEXT
	if variant == "danger":
		tc = Color(1.0, 0.62, 0.58)
	if disabled:
		tc.a *= 0.45
	var off: = 1.0 if down else 0.0
	txt(Vector2(r.position.x + 4.0, UiTheme.baseline(r.position.y, r.size.y, fs) + off), fit(label, fs, 700, r.size.x - 8.0), fs, tc, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)
	hit_add(r, ("x:" + id) if disabled else id)
	return true

func p153_tab(tr: Rect2, on: bool, down: bool) -> bool:
	if not p153_on():
		return false
	var OS_ = load("res://scripts/ui/orig_skin.gd")
	var t: Texture2D = OS_.tex("common/com_short_tab_on" if on else "common/com_short_tab_off")
	if t == null:
		return false
	return OS_.nine(_ci, _rc(tr), t, Rect2(8, 6, 8, 6), tr.size.y / 24.0 * k, Color(1.15, 1.15, 1.15) if down else Color.WHITE)

func p153_bar(r: Rect2, sel: = false, head: = false) -> bool:
	var OS_ = load("res://scripts/ui/orig_skin.gd")
	var nm: = "com_bar02" if head else ("com_bar01select" if sel else "com_bar01")
	var l: Texture2D = OS_.tex("orig2/%s_left" % nm)
	var m: Texture2D = OS_.tex("orig2/%s_mid" % nm)
	var rt: Texture2D = OS_.tex("orig2/%s_right" % nm)
	if l == null or m == null or rt == null:
		return false
	var rc: = _rc(r)
	var sh: = rc.size.y / l.get_size().y
	var lw: = l.get_size().x * sh
	var rw: = rt.get_size().x * sh
	_ci.draw_texture_rect(l, Rect2(rc.position, Vector2(lw, rc.size.y)), false)
	_ci.draw_texture_rect(m, Rect2(rc.position + Vector2(lw, 0), Vector2(maxf(0.0, rc.size.x - lw - rw), rc.size.y)), false)
	_ci.draw_texture_rect(rt, Rect2(Vector2(rc.end.x - rw, rc.position.y), Vector2(rw, rc.size.y)), false)
	return true

func p153_badge(r: Rect2, label: String, tone: String, fs: float) -> bool:
	if not p153_on() or not p153_bar(r):
		return false
	txt(Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), label, fs, UiTheme.TEXT if tone != "muted" else UiTheme.TEXT_OFF, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	return true





static func p367_race(m: Dictionary) -> String:
	var r: = str(m.get("race", "")).to_lower()
	if r == "european" or r == "chinese":
		return r
	return race_of_style(str(m.get("style", "")))






const P397_Db: = preload("res://scripts/ui/item_db.gd")
var _p397_seen: = false
var _p397_timer: Timer = null

func p397_seal(px_rect: Rect2, item_id: String) -> void :
	if _ci == null or not P397_Db.p18l_glow(_ci, px_rect, item_id):
		return
	_p397_seen = true
	if _p397_timer == null:
		_p397_timer = Timer.new()
		_p397_timer.wait_time = 0.04
		_p397_timer.timeout.connect(_p397_tick)
		add_child(_p397_timer)
	if _p397_timer.is_stopped():
		_p397_timer.start()

func _p397_tick() -> void :
	if not is_visible_in_tree() or not _p397_seen:
		_p397_timer.stop()
		return
	_p397_seen = false
	redraw()





const _P409_OSK: = preload("res://scripts/ui/orig_skin.gd")

func p409_close_hit(drawn_css: Rect2, old_css: Rect2) -> void :
	var tap: Rect2 = _P409_OSK.close_tap(drawn_css, 1.0)
	hit_add(old_css.merge(tap), "close")


func p409_close_at(pt: Vector2) -> bool:
	for h in _hits:
		if str(h[1]) == "close" and (h[0] as Rect2).has_point(pt):
			return true
	return false

func _p409_dbg() -> void :
	for h in _hits:
		if str(h[1]) == "close":
			_P409_OSK.dash_rect(self, h[0], k)





static func p_touch_dev() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios")
