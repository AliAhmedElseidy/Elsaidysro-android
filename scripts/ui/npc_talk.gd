extends RefCounted







const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const ROW: = 30.0
const GAP: = 4.0


static func draw(ci: CanvasItem, r: Rect2, k: float, title: String, greeting: String, choices: Array, down_id: = "") -> Array:
	if not OSkin.frame9(ci, r, "orig2/npc_conversation_window_", 0.8 * k, "orig2/com_bg_tile_d"):
		ci.draw_rect(r, Color(0.05, 0.052, 0.058, 0.97))
	var pad: = 18.0 * k
	var x: = r.position.x + pad
	var w: = r.size.x - pad * 2.0
	var y: = r.position.y + 16.0 * k
	UiTheme.text(ci, Vector2(x, UiTheme.baseline(y, 22.0 * k, 14.0 * k)), title, 14.0 * k, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, w, true)
	y += 28.0 * k
	ci.draw_rect(Rect2(x, y, w, maxf(1.0, k * 0.5)), Color(1, 1, 1, 0.25))
	y += 8.0 * k
	for ln in wrap_lines(greeting, 12.5 * k, w):
		UiTheme.text(ci, Vector2(x, y + 12.5 * k), ln, 12.5 * k, Color(0.86, 0.86, 0.88), 400)
		y += 17.0 * k
	y += 10.0 * k
	var hits: Array = []
	for c in choices:
		var cr: = Rect2(x, y, w, ROW * k)
		bar(ci, cr, str(c[1]) == down_id)
		UiTheme.text(ci, Vector2(cr.position.x + 12.0 * k, UiTheme.baseline(cr.position.y, cr.size.y, 13.0 * k)), str(c[0]), 13.0 * k, Color.WHITE, 700)
		hits.append([cr, str(c[1])])
		y += (ROW + GAP) * k
	return hits

static func height_css(greeting: String, n: int, w_css: float) -> float:
	var lines: = 0 if greeting.strip_edges() == "" else int(ceil(UiTheme.text_w(greeting, 12.5) / maxf(40.0, w_css - 36.0))) + 1
	return 16.0 + 28.0 + 8.0 + lines * 17.0 + 10.0 + n * (ROW + GAP) + 16.0

static func bar(ci: CanvasItem, r: Rect2, sel: bool) -> void :
	var nm: = "com_bar01select" if sel else "com_bar01"
	var l: Texture2D = OSkin.tex("orig2/%s_left" % nm)
	var m: Texture2D = OSkin.tex("orig2/%s_mid" % nm)
	var rt: Texture2D = OSkin.tex("orig2/%s_right" % nm)
	if l == null or m == null or rt == null:
		ci.draw_rect(r, Color(0, 0, 0, 0.6))
		return
	var sh: = r.size.y / l.get_size().y
	var lw: = l.get_size().x * sh
	var rw: = rt.get_size().x * sh
	ci.draw_texture_rect(l, Rect2(r.position, Vector2(lw, r.size.y)), false)
	ci.draw_texture_rect(m, Rect2(r.position + Vector2(lw, 0), Vector2(maxf(0.0, r.size.x - lw - rw), r.size.y)), false)
	ci.draw_texture_rect(rt, Rect2(Vector2(r.end.x - rw, r.position.y), Vector2(rw, r.size.y)), false)

static func wrap_lines(s: String, fs: float, w: float) -> PackedStringArray:
	var out: = PackedStringArray()
	var cur: = ""
	for word in s.split(" ", false):
		var t: = word if cur == "" else cur + " " + word
		if UiTheme.text_w(t, fs) > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = t
	if cur != "":
		out.append(cur)
	return out
