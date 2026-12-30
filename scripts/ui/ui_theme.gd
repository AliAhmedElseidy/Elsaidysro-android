class_name UiTheme
extends RefCounted












const TEXT: = Color(0.93, 0.93, 0.94)
const TEXT_DIM: = Color(0.72, 0.73, 0.76)
const TEXT_OFF: = Color(0.48, 0.49, 0.52)
const LINE: = Color(1, 1, 1, 0.55)
const LINE_SOFT: = Color(1, 1, 1, 0.22)
const LINE_STRONG: = Color(1, 1, 1, 0.82)
const BG: = Color(0.031, 0.039, 0.055, 0.96)
const BG_HEAD: = Color(0.055, 0.058, 0.066, 0.94)
const BG_SOFT: = Color(0.039, 0.047, 0.063, 0.42)
const BG_BTN: = Color(0.047, 0.05, 0.058, 0.85)
const BG_RING: = Color(0.047, 0.047, 0.055, 0.92)
const HP_A: = Color8(216, 106, 106)
const HP_B: = Color8(138, 32, 40)
const MP_A: = Color8(106, 150, 232)
const MP_B: = Color8(35, 69, 138)
const EXP: = Color8(3, 154, 31)
const RED_WARN: = Color("#c9484f")

const RARITY: = {"champion": Color("#e4d06a"), "giant": Color("#e8973a"), "unique": Color("#e85a5a")}

static var _font_cache: = {}
static var _icon_cache: = {}
static var _icons: = {}

static func font(weight: = 400) -> Font:
	if not _font_cache.has(weight):
		var f: = SystemFont.new()
		f.font_names = PackedStringArray(["Roboto", "Arial", "sans-serif"])
		f.font_weight = weight
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		_font_cache[weight] = f
	return _font_cache[weight]


static var k_override: = 0.0

static func k(vp: Viewport) -> float:
	if p40_tablet(vp):
		return p40_fit_k(vp)
	if k_override > 0.0:
		return k_override
	var win: = DisplayServer.window_get_size()
	var dpr: = maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	var css_h: = maxf(200.0, float(win.y) / dpr)
	return vp.get_visible_rect().size.y / css_h


static var insets_override: = Rect2(-1, -1, -1, -1)

static func insets_css(vp: Viewport) -> Rect2:
	if insets_override.position.x >= 0.0:
		return insets_override
	var win: = Vector2(DisplayServer.window_get_size())
	var sa: = Rect2(DisplayServer.get_display_safe_area())
	if sa.size.x <= 0.0 or sa.size.y <= 0.0:
		return Rect2()
	var dpr: = maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	var l: = maxf(0.0, sa.position.x) / dpr
	var t: = maxf(0.0, sa.position.y) / dpr
	var r: = maxf(0.0, win.x - sa.end.x) / dpr
	var b: = maxf(0.0, win.y - sa.end.y) / dpr
	return Rect2(l, t, r, b)





static var cutouts_override: Array = []

static func cutouts_css(_vp: Viewport) -> Array:
	if not cutouts_override.is_empty():
		return cutouts_override
	var dpr: = maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	var out: Array = []
	for r in DisplayServer.get_display_cutouts():
		var rr: = Rect2(r)
		if rr.size.x > 0.0 and rr.size.y > 0.0:
			out.append(Rect2(rr.position / dpr, rr.size / dpr))
	return out

static func side_inset_css(vp: Viewport, right: bool, y0: float, y1: float) -> float:
	var ins: = insets_css(vp)
	var cs: = cutouts_css(vp)
	if cs.is_empty() and insets_override.position.x < 0.0 and OS.get_name() == "iOS":
		return p212_ios_side(vp, ins, right, y0, y1)
	if cs.is_empty() or insets_override.position.x >= 0.0:
		return ins.size.x if right else ins.position.x
	var dpr: = maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	var w: = float(DisplayServer.window_get_size().x) / dpr
	var best: = 0.0
	for r: Rect2 in cs:
		if r.end.y + 4.0 < y0 or r.position.y - 4.0 > y1:
			continue
		if right and r.get_center().x > w * 0.5:
			best = maxf(best, w - r.position.x)
		elif not right and r.get_center().x <= w * 0.5:
			best = maxf(best, r.end.x)
	return best


static func icon(key: String, px: float, col: = TEXT) -> Texture2D:
	var ck: = "%s|%d|%s" % [key, int(px), col.to_html()]
	if _icon_cache.has(ck):
		return _icon_cache[ck]
	if _icons.is_empty():
		_icons = JSON.parse_string(FileAccess.get_file_as_string("res://data/ui_icons.json")).icons
	var d: Dictionary = _icons.get(key, {})
	if d.is_empty():
		return null
	var hex: = "#" + col.to_html(false)
	var body: String = str(d.body)
	var svg: = ""
	if str(d.get("mode", "stroke")) == "stroke":
		body = body.replace("class=\"a\"", "fill=\"none\" stroke=\"%s\" stroke-width=\"%s\" stroke-linecap=\"round\" stroke-linejoin=\"round\"" % [hex, str(d.get("strokeWidth", 1.6))])
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"%s\" width=\"24\" height=\"24\">%s</svg>" % [d.viewBox, body]
	else:
		svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"%s\" width=\"24\" height=\"24\" fill=\"%s\" stroke=\"%s\">%s</svg>" % [d.viewBox, hex, hex, body]
	var img: = Image.new()
	var err: = img.load_svg_from_string(svg, maxf(0.25, px / 24.0))
	if err != OK:
		return null
	var tex: = ImageTexture.create_from_image(img)
	_icon_cache[ck] = tex
	return tex


static func circle_tex(path: String) -> Texture2D:
	var ck: = "circle|" + path
	if _icon_cache.has(ck):
		return _icon_cache[ck]
	if not ResourceLoader.exists(path):
		return null
	var src: Texture2D = load(path)
	var img: = src.get_image()
	if img.is_compressed():
		img.decompress()


	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var w: = img.get_width()
	var h: = img.get_height()
	var c: = Vector2(w, h) * 0.5
	var r: = minf(w, h) * 0.5
	for y in h:
		for x in w:
			var dd: = Vector2(x + 0.5, y + 0.5).distance_to(c)
			if dd > r:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif dd > r - 1.0:
				var p: = img.get_pixel(x, y)
				p.a *= r - dd
				img.set_pixel(x, y, p)
	img.generate_mipmaps()
	var tex: = ImageTexture.create_from_image(img)
	_icon_cache[ck] = tex
	return tex


static func rrect(ci: CanvasItem, r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0), bw: = 0.0) -> void :
	var sb: = StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(int(round(radius)))
	sb.corner_detail = 8
	sb.anti_aliasing = true
	if bw > 0.0 and border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(maxi(1, int(round(bw))))
	sb.draw(ci.get_canvas_item(), r)

static func vgrad_bar(ci: CanvasItem, r: Rect2, a: Color, b: Color, radius: float) -> void :

	if r.size.x <= 0.5:
		return
	var n: = 6
	for i in n:
		var t0: = float(i) / n
		var t1: = float(i + 1) / n
		var sub: = Rect2(r.position.x, r.position.y + r.size.y * t0, r.size.x, r.size.y * (t1 - t0) + 0.5)
		ci.draw_rect(sub, a.lerp(b, (t0 + t1) * 0.5))
	if radius > 0.0:
		pass

static func text(ci: CanvasItem, pos: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0, shadow: = false) -> void :
	var f: = font(weight)
	var fs: = maxi(6, int(round(size)))
	if shadow:
		ci.draw_string(f, pos + Vector2(0, maxf(1.0, size * 0.1)), s, align, width, fs, Color(0, 0, 0, 0.85))
	ci.draw_string(f, pos, s, align, width, fs, col)


static func text_ol(ci: CanvasItem, pos: Vector2, s: String, size: float, col: Color, weight: = 400) -> void :
	var f: = font(weight)
	var fs: = maxi(6, int(round(size)))
	ci.draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, maxi(2, int(round(size * 0.22))), Color.BLACK)
	ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)

static func text_w(s: String, size: float, weight: = 400) -> float:
	return font(weight).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(6, int(round(size)))).x


static func baseline(y: float, h: float, size: float) -> float:
	return y + h * 0.5 + size * 0.36








static var _p40_frame: = -1
static var _p40_val: = false
static var _p40_dpr: = 0.0

static func p40_tablet(_vp: Viewport) -> bool:
	if k_override > 0.0:
		return true
	var f: = Engine.get_process_frames()
	if f == _p40_frame:
		return _p40_val
	_p40_frame = f
	var win: = Vector2(DisplayServer.window_get_size())
	if win.x < 2.0 or win.y < 2.0:
		_p40_val = false
		return false
	if _p40_dpr <= 0.0:
		_p40_dpr = maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	var lo: = minf(win.x, win.y)
	_p40_val = lo / _p40_dpr >= 600.0 or maxf(win.x, win.y) / lo < 1.7
	return _p40_val

static func p40_fit_k(vp: Viewport) -> float:
	var s: = vp.get_visible_rect().size
	return minf(s.y / 360.0, s.x / 800.0)






const P212_IOS_BAND: = Vector2(0.28, 0.72)
const P212_IOS_CORNER: = 16.0

static func p212_ios_side(vp: Viewport, ins: Rect2, right: bool, y0: float, y1: float) -> float:
	var side: = ins.size.x if right else ins.position.x
	if side <= 0.0:
		return 0.0
	var h: = vp.get_visible_rect().size.y / maxf(0.001, k(vp))
	if y1 >= h * P212_IOS_BAND.x and y0 <= h * P212_IOS_BAND.y:
		return side
	return minf(side, P212_IOS_CORNER)





static func p_ins_span(vp: Viewport, y0: float, y1: float) -> Rect2:
	var ins: = insets_css(vp)
	if OS.get_name() != "iOS" or insets_override.position.x >= 0.0:
		return ins
	return Rect2(side_inset_css(vp, false, y0, y1), ins.position.y, side_inset_css(vp, true, y0, y1), ins.size.y)
