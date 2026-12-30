extends RefCounted
















const DIR: = "res://assets/ui/orig/"
const P8: = ["left_up", "mid_up", "right_up", "left_side", "right_side", "left_down", "mid_down", "right_down"]

const BTN_TEXT: = Color(0.96, 0.96, 0.97)
const TITLE_TEXT: = Color(0.95, 0.95, 0.96)
const LABEL_TEXT: = Color(0.93, 0.93, 0.95)
const TIP_FILL: = Color(0, 0, 0, 0.8)
const DIGIT_ADV: = 5.0

static var _tex: = {}

static func tex(name: String) -> Texture2D:
	if _tex.has(name):
		return _tex[name]
	var p: = DIR + name + ".png"
	var t: Texture2D = null
	var hd_ui = load("res://scripts/ui/hd_ui.gd")
	if hd_ui.skin_mapped(name):
		t = hd_ui.skin(name)
		_tex[name] = t
		return t
	if ResourceLoader.exists(p):
		print("JOBSRO hd_ui: '%s' is not in HD_UI_PACK - drawn from the old file (listed in the p0013 audit)" % name)
		t = load(p)
	elif FileAccess.file_exists(p):
		var b: = FileAccess.get_file_as_bytes(p)
		var img: = Image.new()
		if b.size() > 0 and img.load_png_from_buffer(b) == OK:
			t = ImageTexture.create_from_image(img)
	_tex[name] = t
	return t


static func art_ok() -> bool:
	return tex("frame/mframe_wnd_left_up") != null


static func tile(ci: CanvasItem, r: Rect2, t: Texture2D, s: float, mod: = Color.WHITE) -> void :
	if t == null or r.size.x <= 0.5 or r.size.y <= 0.5 or s <= 0.0:
		return
	var ts: = t.get_size()
	var step: = ts * s
	if (r.size.x / step.x) * (r.size.y / step.y) > 600.0:
		ci.draw_texture_rect(t, r, false, mod)
		return
	var y: = 0.0
	while y < r.size.y - 0.01:
		var h: = minf(step.y, r.size.y - y)
		var x: = 0.0
		while x < r.size.x - 0.01:
			var w: = minf(step.x, r.size.x - x)
			ci.draw_texture_rect_region(t, Rect2(r.position + Vector2(x, y), Vector2(w, h)), Rect2(0, 0, w / s, h / s), mod)
			x += step.x
		y += step.y


static func frame9(ci: CanvasItem, r: Rect2, prefix: String, s: float, centre_tile: = "", centre_col: = Color(0, 0, 0, 0), mod: = Color.WHITE) -> bool:
	var lu: = tex(prefix + "left_up")
	var ru: = tex(prefix + "right_up")
	var ld: = tex(prefix + "left_down")
	var rd: = tex(prefix + "right_down")
	if lu == null or ru == null or ld == null or rd == null:
		return false
	var mu: = tex(prefix + "mid_up")
	var md: = tex(prefix + "mid_down")
	var ls: = tex(prefix + "left_side")
	var rs: = tex(prefix + "right_side")
	if mu == null: mu = lu
	if md == null: md = ld
	var slu: = lu.get_size() * s
	var sru: = ru.get_size() * s
	var sld: = ld.get_size() * s
	var srd: = rd.get_size() * s
	var lw: = (ls.get_width() if ls else lu.get_width()) * s
	var rw: = (rs.get_width() if rs else ru.get_width()) * s
	var th: = mu.get_height() * s
	var bh: = md.get_height() * s

	var inner: = Rect2(r.position + Vector2(lw, th), r.size - Vector2(lw + rw, th + bh))
	if centre_tile != "":
		var ct: = tex(centre_tile)
		if ct != null:
			tile(ci, inner.grow(1.0), ct, s, mod)
	elif centre_col.a > 0.0:
		ci.draw_rect(inner.grow(1.0), centre_col)

	tile(ci, Rect2(r.position.x + slu.x, r.position.y, r.size.x - slu.x - sru.x, th), mu, s, mod)
	tile(ci, Rect2(r.position.x + sld.x, r.end.y - bh, r.size.x - sld.x - srd.x, bh), md, s, mod)
	tile(ci, Rect2(r.position.x, r.position.y + slu.y, lw, r.size.y - slu.y - sld.y), ls if ls else lu, s, mod)
	tile(ci, Rect2(r.end.x - rw, r.position.y + sru.y, rw, r.size.y - sru.y - srd.y), rs if rs else ru, s, mod)

	ci.draw_texture_rect(lu, Rect2(r.position, slu), false, mod)
	ci.draw_texture_rect(ru, Rect2(Vector2(r.end.x - sru.x, r.position.y), sru), false, mod)
	ci.draw_texture_rect(ld, Rect2(Vector2(r.position.x, r.end.y - sld.y), sld), false, mod)
	ci.draw_texture_rect(rd, Rect2(r.end - srd, srd), false, mod)
	return true


static func top_h(prefix: String, s: float) -> float:
	var t: = tex(prefix + "mid_up")
	return t.get_height() * s if t != null else 0.0


static func nine(ci: CanvasItem, r: Rect2, t: Texture2D, m: Rect2, s: float, mod: = Color.WHITE) -> bool:
	if t == null:
		return false
	var ts: = t.get_size()
	var l: = m.position.x
	var tp: = m.position.y
	var rr: = m.size.x
	var bt: = m.size.y

	var fx: = minf(1.0, r.size.x / maxf(1.0, (l + rr) * s))
	var fy: = minf(1.0, r.size.y / maxf(1.0, (tp + bt) * s))
	var xs: = [0.0, l, ts.x - rr, ts.x]
	var ys: = [0.0, tp, ts.y - bt, ts.y]
	var dx: = [r.position.x, r.position.x + l * s * fx, r.end.x - rr * s * fx, r.end.x]
	var dy: = [r.position.y, r.position.y + tp * s * fy, r.end.y - bt * s * fy, r.end.y]
	for j in 3:
		for i in 3:
			var src: = Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			var dst: = Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if src.size.x > 0.0 and src.size.y > 0.0 and dst.size.x > 0.0 and dst.size.y > 0.0:
				ci.draw_texture_rect_region(t, dst, src, mod)
	return true


static func button(ci: CanvasItem, r: Rect2, label: String, state: = "", fs: = 12.0, mod: = Color.WHITE) -> bool:
	var t: = tex("common/com_button" + ("_" + state if state != "" else ""))
	if t == null:
		t = tex("common/com_button")
	var s: = r.size.y / 24.0
	if not nine(ci, r, t, Rect2(6, 6, 6, 6), s, mod):
		return false
	if label != "":
		var col: = BTN_TEXT if state != "disable" else Color(BTN_TEXT, 0.45)
		var off: = Vector2(0, s) if state == "press" else Vector2.ZERO
		UiTheme.text(ci, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)) + off, label, fs, col, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)
	return true


static func art_button(ci: CanvasItem, r: Rect2, name: String, pressed: = false, mod: = Color.WHITE) -> bool:
	var t: = tex(name + ("_press" if pressed else ""))
	if t == null:
		t = tex(name)
	if t == null:
		return false
	ci.draw_texture_rect(t, r, false, mod)
	return true





static func badge_key(item_id: String, st: Dictionary, d: Dictionary) -> String:
	var seal: = str(d.get("seal", "")) if d.get("seal") != null else ""
	if seal != "":
		return "item/com_itemsign_rare"
	var plus: = int(st.get("plus", 0)) if st.get("plus") != null else 0
	var avatar: = str(d.get("type", "")) == "avatar" or item_id.begins_with("avatar")
	if plus > 0 and not avatar:
		return "item/com_itemsign_plus"
	if st.get("blues") is Array and not (st.blues as Array).is_empty():
		return "item/com_itemsign_magic"
	return ""

static func item_marks(ci: CanvasItem, ir: Rect2, item_id: String, st: Dictionary, d: Dictionary, show_qty: = true) -> void :
	var s: = ir.size.x / 32.0

	var plus: = int(st.get("plus", 0)) if st.get("plus") != null else 0
	var avatar: = str(d.get("type", "")) == "avatar" or item_id.begins_with("avatar")
	if plus > 0 and not avatar:
		plus_n(ci, Vector2(ir.end.x, ir.position.y), plus, s)
	var qty: = int(st.get("qty", 1)) if st.get("qty") != null else 1
	if show_qty and qty > 1:
		digits(ci, ir.end, qty, s)


static func digits(ci: CanvasItem, br: Vector2, n: int, s: float) -> float:
	var str_n: = str(maxi(0, n))
	var w: = (DIGIT_ADV * str_n.length() + 2.0) * s
	var x: = br.x - w
	var y: = br.y - 8.0 * s
	for ch in str_n:
		var t: = tex("item/item_number_" + ch)
		if t != null:
			ci.draw_texture_rect(t, Rect2(Vector2(x, y), Vector2(8, 8) * s), false)
		x += DIGIT_ADV * s
	return w


static func plus_n(ci: CanvasItem, tr: Vector2, n: int, s: float) -> void :
	var dw: = (DIGIT_ADV * str(n).length() + 2.0) * s
	var right: = tr.x
	digits(ci, Vector2(right, tr.y + 8.0 * s), n, s)
	var c: = Vector2(right - dw - 2.0 * s, tr.y + 4.0 * s)
	var a: = 2.5 * s
	var th: = maxf(1.0, 1.1 * s)
	ci.draw_rect(Rect2(c - Vector2(a + th * 0.5 + s * 0.6, th * 0.5 + s * 0.6), Vector2(a * 2.0 + th + s * 1.2, th + s * 1.2)), Color(0, 0, 0, 0.9))
	ci.draw_rect(Rect2(c - Vector2(th * 0.5 + s * 0.6, a + th * 0.5 + s * 0.6), Vector2(th + s * 1.2, a * 2.0 + th + s * 1.2)), Color(0, 0, 0, 0.9))
	ci.draw_rect(Rect2(c - Vector2(a + th * 0.5, th * 0.5), Vector2(a * 2.0 + th, th)), Color.WHITE)
	ci.draw_rect(Rect2(c - Vector2(th * 0.5, a + th * 0.5), Vector2(th, a * 2.0 + th)), Color.WHITE)


static func lattice_cell(ci: CanvasItem, r: Rect2, col: int, row: int) -> bool:
	var names: = ["common/com_lattice_left_up", "common/com_lattice_right_up", "common/com_lattice_left_down", "common/com_lattice_right_down"]
	var t: = tex(names[(row % 2) * 2 + (col % 2)])
	if t == null:
		return false
	ci.draw_texture_rect(t, r, false)
	return true


static func select_frame(ci: CanvasItem, r: Rect2, alpha: = 1.0) -> bool:
	var t: = tex("common/com_item_select")
	if t == null:
		return false
	ci.draw_texture_rect(t, r, false, Color(1, 1, 1, alpha))
	return true




static var _p170: = {}

static func small(path: String, px: int) -> Texture2D:
	var key: = "%s|%d" % [path, px]
	if _p170.has(key):
		return _p170[key]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		var src = load(path)
		var im: Image = src.get_image() if src != null else null
		if im != null:
			im = im.duplicate()
			if im.is_compressed():
				im.decompress()
			im.clear_mipmaps()
			im.resize(maxi(1, px), maxi(1, px), Image.INTERPOLATE_LANCZOS)
			t = ImageTexture.create_from_image(im)
	_p170[key] = t
	return t






const P409_TAP: = 33.0
static var p409_debug: = false


static func close_tap(x_rect: Rect2, k: float) -> Rect2:
	var hz: = P409_TAP * k
	var c: = x_rect.get_center() + Vector2(3.0, -3.0) * k
	return Rect2(c - Vector2(hz, hz) * 0.5, Vector2(hz, hz))


static func dash_rect(ci: CanvasItem, r: Rect2, k: float, col: = Color(1, 0.3, 0.3, 0.95)) -> void :
	var wdt: = maxf(1.0, k * 0.75)
	var seg: = 6.0 * wdt
	for e in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var n: = int(a.distance_to(b) / (seg * 2.0)) + 1
		for i in n:
			var t0: = float(i) / n
			ci.draw_line(a.lerp(b, t0), a.lerp(b, minf(1.0, t0 + 0.5 / n)), col, wdt)
