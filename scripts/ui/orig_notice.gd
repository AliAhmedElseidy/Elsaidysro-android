extends CanvasLayer











const TYPES: = {
	"notice": {"y": 100.0, "col": Color8(128, 45, 67), "tex": "com_notice"}, 
	"warning": {"y": 130.0, "col": Color8(0, 52, 92), "tex": "com_warning"}, 
	"quest": {"y": 160.0, "col": Color8(0, 91, 66), "tex": "com_quest"}, 
}
const LIFE_MS: = 7000.0
const FADE_MS: = 2000.0
const FONT_PX: = 12.0
const P307_MAX_W: = 640.0

static var instance: CanvasLayer = null

var _slots: = {}
var _tex: = {}
var _ci: Control

func _ready() -> void :
	instance = self
	layer = 6
	for t in TYPES:
		var b: = str(TYPES[t].tex)
		var c: Texture2D = load("res://assets/ui/notice/%s_corner.png" % b)
		var e: Texture2D = load("res://assets/ui/notice/%s_edge.png" % b)
		var e2: Texture2D = load("res://assets/ui/notice/%s_edge2.png" % b)


		_tex[t] = {"tl": c, "tr": _flip(c, true, false), "bl": _flip(c, false, true), "br": _flip(c, true, true), 
			"top": e, "bottom": _flip(e, false, true), "left": e2, "right": _flip(e2, true, false)}
	p405_make_tex()
	_tex["event"] = _tex["quest"]
	_ci = Control.new()
	_ci.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ci.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ci.draw.connect(_draw_all)
	add_child(_ci)
	set_process(false)

static func _flip(t: Texture2D, fx: bool, fy: bool) -> Texture2D:
	if t == null:
		return null
	var img: = t.get_image()
	if img == null:
		return t
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	if fx:
		img.flip_x()
	if fy:
		img.flip_y()
	return ImageTexture.create_from_image(img)

func _exit_tree() -> void :
	if instance == self:
		instance = null


static func say(text: String, type: = "notice") -> bool:
	if instance == null or not is_instance_valid(instance):
		return false
	instance.push(text, type)
	return true

func push(text: String, type: = "notice") -> void :
	var s: = text.strip_edges()
	if s == "":
		return
	if p_nd_dupe(s):
		return
	if type == "achieve":
		p405_push(s)
		return
	if type == "event":
		p_ev_push(s, 3000.0)
		return
	if not TYPES.has(type):
		type = "notice"
	var p318_now: = float(Time.get_ticks_msec())
	for t0 in _slots:
		if str(_slots[t0].text) == s and p318_now - float(_slots[t0].at) < 2000.0:
			return
	_slots[type] = {"text": s, "at": float(Time.get_ticks_msec())}
	set_process(true)
	_ci.queue_redraw()

func _process(_dt: float) -> void :
	var now: = float(Time.get_ticks_msec())
	for t in _slots.keys():
		if now - float(_slots[t].at) >= p_slot_life(t, _slots[t]):
			_slots.erase(t)
	if not _slots.has("achieve") and not _p405_q.is_empty():
		_slots["achieve"] = {"text": str(_p405_q.pop_front()), "at": now}
	if _slots.is_empty() and _p405_q.is_empty():
		set_process(false)
	_ci.queue_redraw()

func _lines(f: Font, s: String, fs: int, max_w: float) -> PackedStringArray:
	var out: = PackedStringArray()
	var cur: = ""
	for w in s.split(" ", false):
		var t: = w if cur == "" else cur + " " + w
		if cur != "" and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
			out.append(cur)
			cur = w
		else:
			cur = t
	if cur != "":
		out.append(cur)
	return out

func _draw_all() -> void :
	p_bottom = 0.0
	if _slots.is_empty():
		return
	var vsz: = get_viewport().get_visible_rect().size
	var vw: = vsz.x
	var k: = UiTheme.k(get_viewport())

	var p319_mob: bool = p319_mobile_test or OS.get_name() in ["Android", "iOS"]
	if p319_mob:
		k *= P319_PHONE_K
	var f: = UiTheme.font(400)
	var fs: = maxi(6, int(round(FONT_PX * k)))
	var lh: = f.get_height(fs)
	var now: = float(Time.get_ticks_msec())
	for t in ["notice", "warning", "quest", "achieve", "event"]:
		if not _slots.has(t):
			continue
		var sl: Dictionary = _slots[t]
		if t == "achieve":
			p_top_draw(sl, now, vsz, k, f)
			continue
		var rem: = p_slot_life(t, sl) - (now - float(sl.at))
		var a: = clampf(rem * 255.0 / p_slot_fade(t, sl), 0.0, 255.0)
		var p402_w: = (vw * P402_WRAP if p319_mob else minf(P307_MAX_W * k, vw * P402_WRAP)) if p402_on else (vw * P319_PHONE_W if p319_mob else minf(P307_MAX_W * k, vw * 0.8))
		var lines: = _lines(f, str(sl.text), fs, p402_w)
		var tw: = 0.0
		for ln in lines:
			tw = maxf(tw, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		var th: = lh * lines.size()
		var x0: = roundf(vw * 0.5 - tw * 0.5)
		var y0: = roundf(float(p405_type(t).y) / P402_REF_H * vsz.y) if p402_on else roundf(float(p405_type(t).y) * k)
		if p402_on:


			var p405_band: = lh + 2.0 * 8.0 * k + 4.0
			var p405_step: = maxf(30.0 / P402_REF_H * vsz.y, p405_band)
			y0 = roundf(100.0 / P402_REF_H * vsz.y + float(["notice", "warning", "quest", "event"].find(t)) * p405_step)
		var cw: = 40.0 * k
		var eh: = 8.0 * k
		p_bottom = maxf(p_bottom, y0 + th + eh)
		var col: Color = p405_type(t).col
		col.a = (128.0 - (255.0 - a) * 0.5) / 255.0
		_ci.draw_rect(Rect2(x0, y0, tw, th), col)
		var m: = Color(1, 1, 1, a / 255.0)
		var tx: Dictionary = _tex[t]

		_ci.draw_texture_rect(tx.tl, Rect2(x0 - cw, y0 - eh, cw, eh), false, m)
		_ci.draw_texture_rect(tx.tr, Rect2(x0 + tw, y0 - eh, cw, eh), false, m)
		_ci.draw_texture_rect(tx.bl, Rect2(x0 - cw, y0 + th, cw, eh), false, m)
		_ci.draw_texture_rect(tx.br, Rect2(x0 + tw, y0 + th, cw, eh), false, m)
		_ci.draw_texture_rect(tx.top, Rect2(x0, y0 - eh, tw, eh), false, m)
		_ci.draw_texture_rect(tx.bottom, Rect2(x0, y0 + th, tw, eh), false, m)
		_ci.draw_texture_rect(tx.left, Rect2(x0 - cw, y0, cw, th), false, m)
		_ci.draw_texture_rect(tx.right, Rect2(x0 + tw, y0, cw, th), false, m)
		var tc: = Color(1, 1, 1, a / 255.0)
		var oc: = Color(0, 0, 0, a / 255.0)
		for i in lines.size():
			var lw: = f.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var p: = Vector2(roundf(vw * 0.5 - lw * 0.5), y0 + lh * i + f.get_ascent(fs))
			_ci.draw_string_outline(f, p, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, int(round(3.0 * k))), oc)
			_ci.draw_string(f, p, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)



const P319_PHONE_K: = 0.78
const P319_PHONE_W: = 0.58
static var p319_mobile_test: = false






const P402_REF_H: = 768.0
const P402_WRAP: = 0.5
static var p402_on: = true






const P405_TYPE: = {"y": 190.0, "col": Color(0.588, 0.431, 0.078), "tex": "com_quest"}
var _p405_q: Array = []

static func p405_type(t: String) -> Dictionary:
	if t == "event":
		return P_EV_TYPE
	return TYPES[t] if TYPES.has(t) else P405_TYPE

func p405_make_tex() -> void :
	var gold: = Color8(150, 110, 20)
	var src: Dictionary = _tex.get("quest", {})
	var out: = {}
	for key in src:
		var tx: Texture2D = src[key]
		if tx == null:
			continue
		var _raw_im: Image = tx.get_image()
		if _raw_im == null:
			out[key] = tx
			continue
		var img: Image = _raw_im.duplicate()
		if img.is_compressed() and img.decompress() != OK:
			out[key] = tx
			continue
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var c: Color = img.get_pixel(x, y)
				var lum: float = (c.r + c.g + c.b) / 3.0 / maxf(0.001, (91.0 + 66.0) / (3.0 * 255.0))
				img.set_pixel(x, y, Color(clampf(gold.r * lum, 0, 1), clampf(gold.g * lum, 0, 1), clampf(gold.b * lum, 0, 1), c.a))
		out[key] = ImageTexture.create_from_image(img)
	_tex["achieve"] = out

func p405_push(text: String) -> void :
	if _slots.has("achieve") and float(Time.get_ticks_msec()) - float(_slots.achieve.at) < p_life("achieve"):
		if not _p405_q.has(text) and str(_slots.achieve.text) != text:
			_p405_q.append(text)
	else:
		_slots["achieve"] = {"text": text, "at": float(Time.get_ticks_msec())}
	set_process(true)
	_ci.queue_redraw()






const P_TOP_HOLD: = 3000.0
const P_TOP_FADE: = 600.0
const P_TOP_FS: = 0.8

func p_life(t: String) -> float:
	return P_TOP_HOLD + P_TOP_FADE if t == "achieve" else LIFE_MS

func p_top_y(kr: float) -> float:
	var y: = 4.0 * kr
	var ur = UiRoot.instance
	var top = ur.get("top") if ur != null else null
	if top != null and is_instance_valid(top) and (top as Control).is_visible_in_tree() and not (top.get("target") as Dictionary).is_empty()\
	and top.has_method("p_tm_cover_rect"):
		var r: Rect2 = (top as Control).get_global_transform_with_canvas() * (top.p_tm_cover_rect() as Rect2)
		y = maxf(y, r.end.y + 4.0 * kr)
	return roundf(y)

func p_top_draw(sl: Dictionary, now: float, vsz: Vector2, k: float, f: Font) -> void :
	var kr: = UiTheme.k(get_viewport())
	var rem: = p_life("achieve") - (now - float(sl.at))
	var a: = clampf(rem / P_TOP_FADE, 0.0, 1.0)
	var fs: = maxi(6, int(round(FONT_PX * k * P_TOP_FS)))
	var lh: = f.get_height(fs)
	var vw: = vsz.x
	var lines: = _lines(f, str(sl.text), fs, minf(P307_MAX_W * k, vw * 0.5))
	var tw: = 0.0
	for ln in lines:
		tw = maxf(tw, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var th: = lh * lines.size()
	var eh: = 3.0 * kr
	var cw: = 20.0 * kr
	var x0: = roundf(vw * 0.5 - tw * 0.5)
	var y0: = p_top_y(kr) + eh
	var col: Color = P405_TYPE.col
	col.a = 0.5 * a
	_ci.draw_rect(Rect2(x0, y0, tw, th), col)
	var m: = Color(1, 1, 1, a)
	var tx: Dictionary = _tex.get("achieve", {})
	if not tx.is_empty():
		_ci.draw_texture_rect(tx.tl, Rect2(x0 - cw, y0 - eh, cw, eh), false, m)
		_ci.draw_texture_rect(tx.tr, Rect2(x0 + tw, y0 - eh, cw, eh), false, m)
		_ci.draw_texture_rect(tx.bl, Rect2(x0 - cw, y0 + th, cw, eh), false, m)
		_ci.draw_texture_rect(tx.br, Rect2(x0 + tw, y0 + th, cw, eh), false, m)
		_ci.draw_texture_rect(tx.top, Rect2(x0, y0 - eh, tw, eh), false, m)
		_ci.draw_texture_rect(tx.bottom, Rect2(x0, y0 + th, tw, eh), false, m)
		_ci.draw_texture_rect(tx.left, Rect2(x0 - cw, y0, cw, th), false, m)
		_ci.draw_texture_rect(tx.right, Rect2(x0 + tw, y0, cw, th), false, m)
	var tc: = Color(1, 1, 1, a)
	var oc: = Color(0, 0, 0, a)
	for i in lines.size():
		var lw: = f.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p: = Vector2(roundf(vw * 0.5 - lw * 0.5), y0 + lh * i + f.get_ascent(fs))
		_ci.draw_string_outline(f, p, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(round(2.0 * kr))), oc)
		_ci.draw_string(f, p, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)





const P_ND_MS: = 5000
static var _p_nd_at: = {}
static var _p_nd_re: RegEx = null

static func p_nd_key(s: String) -> String:
	if _p_nd_re == null:
		_p_nd_re = RegEx.new()
		_p_nd_re.compile("\\[/?(color|b|i|u|url|font|outline)[^\\]]*\\]|^\\s*\\[(notice|system|event)\\]|[^a-z0-9+]+")
	return _p_nd_re.sub(s.to_lower(), "", true)

func p_nd_dupe(s: String) -> bool:
	var key: = p_nd_key(s)
	if key == "":
		return false
	var now: = Time.get_ticks_msec()
	if _p_nd_at.size() > 64:
		_p_nd_at.clear()
	var last: = int(_p_nd_at.get(key, -100000))
	_p_nd_at[key] = now
	return now - last < P_ND_MS





const P_EV_TYPE: = {"y": 190.0, "col": Color8(0, 91, 66), "tex": "com_quest"}

static func say_event(text: String, duration_ms: float = 3000.0) -> bool:
	if instance == null or not is_instance_valid(instance):
		return false
	instance.p_ev_push(text.strip_edges(), duration_ms)
	return true

func p_ev_push(s: String, duration_ms: float) -> void :
	if s == "":
		return
	_slots["event"] = {"text": s, "at": float(Time.get_ticks_msec()), "dur": clampf(duration_ms, 500.0, 30000.0)}
	set_process(true)
	_ci.queue_redraw()

func p_slot_life(t: String, sl: Dictionary) -> float:
	return float(sl.get("dur", 3000.0)) if t == "event" else p_life(t)

func p_slot_fade(t: String, sl: Dictionary) -> float:
	return minf(FADE_MS, float(sl.get("dur", 3000.0)) / 3.0) if t == "event" else FADE_MS



var p_bottom: = 0.0

static func bands_bottom() -> float:
	if instance == null or not is_instance_valid(instance) or instance._slots.is_empty():
		return 0.0
	return float(instance.p_bottom)
