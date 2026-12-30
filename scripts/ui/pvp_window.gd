extends Control

signal closed

const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const PvpCapeScript: = preload("res://scripts/pvp_cape.gd")

const CAPES: = [
	{"id": "blue", "label": "Blue", "ar": "أزرق", "tex": "res://assets/ui/pvp/frpvp_blue.png", "col": Color8(68, 128, 255), "bg": Color8(20, 40, 88)},
	{"id": "red", "label": "Red", "ar": "أحمر", "tex": "res://assets/ui/pvp/frpvp_red.png", "col": Color8(240, 74, 62), "bg": Color8(88, 22, 22)},
	{"id": "white", "label": "White", "ar": "أبيض", "tex": "", "col": Color8(245, 245, 248), "bg": Color8(110, 114, 124)},
	{"id": "yellow", "label": "Yellow", "ar": "أصفر", "tex": "res://assets/ui/pvp/frpvp_yellow.png", "col": Color8(248, 200, 56), "bg": Color8(88, 66, 16)},
	{"id": "gray", "label": "Grey", "ar": "رمادي", "tex": "res://assets/ui/pvp/frpvp_gray.png", "col": Color8(152, 158, 168), "bg": Color8(52, 56, 62)},
]

const SWORDS_SVG: = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\" width=\"24\" height=\"24\"><path d=\"M4 4l11 11M15 4L4 15M18 14l2 2-4 4-2-2M6 14l-2 2 4 4 2-2\" fill=\"none\" stroke=\"#FFFFFF\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>"

const WIN_W: = 436.0
const WIN_H: = 332.0
const HEAD_H: = 38.0
const TAB_H: = 28.0
const BTN_H: = 36.0
const PK_PURPLE: = Color("#FF58FE")

var root = null
var k: = 2.0
var _selected: = "blue"
var _down: = ""
var _hits: Array = []
var _tex_cache: = {}
var _swords_tex: Texture2D = null
var _hooked: = false
var _timer: Timer = null

func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_timer = Timer.new()
	_timer.wait_time = 0.1
	_timer.timeout.connect(_tick)
	add_child(_timer)
	_hook_cape()

func _pc():
	return PvpCapeScript.instance

func _lang() -> String:
	var pc = _pc()
	return str(pc.ui_lang) if pc != null and pc.get("ui_lang") != null else "en"

func _tab() -> String:
	var pc = _pc()
	return str(pc.ui_tab) if pc != null and pc.get("ui_tab") != null else "cape"

func _t(en: String, ar: String) -> String:
	return ar if _lang() == "ar" else en

func _hook_cape() -> void :
	var pc = _pc()
	if pc != null and not _hooked:
		_hooked = true
		pc.changed.connect(_on_cape_changed)

func _on_cape_changed() -> void :
	var pc = _pc()
	if pc != null and pc.on and str(pc.colour) != "":
		var ak: = PvpCapeScript.art_key(str(pc.colour))
		if ak in ["blue", "red", "white", "yellow", "gray"]:
			_selected = ak
	if visible:
		queue_redraw()

func _tick() -> void :
	if not visible:
		if _timer != null:
			_timer.stop()
		return
	var pc = _pc()
	if pc != null and (pc.cooldown_left_s() > 0.0 or pc.pk_cooldown_left_s() > 0.0 or not pc.bar.is_empty()):
		queue_redraw()

func open(_arg = null) -> void :
	_hook_cape()
	k = UiTheme.k(get_viewport())
	var pc = _pc()
	if pc != null:
		if pc.on and str(pc.colour) != "":
			_selected = PvpCapeScript.art_key(str(pc.colour))
		elif _selected == "":
			_selected = "blue"
	Net.send("pvp.cape.state", {})
	Net.send("pvp.pk.state", {})
	visible = true
	if _timer != null:
		_timer.start()
	queue_redraw()

func close() -> void :
	if not visible:
		return
	visible = false
	if _timer != null:
		_timer.stop()
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func _has_point(_pt: Vector2) -> bool:
	return visible

func _panel() -> Rect2:
	var vs: = get_viewport_rect().size
	var max_w: = maxf(290.0, vs.x / k - 24.0)
	var max_h: = maxf(240.0, vs.y / k - 16.0)
	var w: = minf(WIN_W, max_w) * k
	var h: = minf(WIN_H, max_h) * k
	return Rect2((vs.x - w) * 0.5, (vs.y - h) * 0.5, w, h)

func _cape_info(id: String) -> Dictionary:
	var ak: = PvpCapeScript.art_key(id)
	for c in CAPES:
		if str(c.id) == ak:
			return c
	return CAPES[0]

func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]

func _swords() -> Texture2D:
	if _swords_tex == null:
		var img: = Image.new()
		if img.load_svg_from_string(SWORDS_SVG, 1.5) == OK:
			_swords_tex = ImageTexture.create_from_image(img)
	return _swords_tex

func _draw() -> void :
	_hits.clear()
	var vs: = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.45))

	var p: = _panel()
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, p, k):
		UiTheme.rrect(self, p, 8.0 * k, UiTheme.BG, UiTheme.LINE, maxf(1.0, k))

	# Header
	var head: = Rect2(p.position.x, p.position.y, p.size.x, HEAD_H * k)
	UiTheme.rrect(self, head, 6.0 * k, UiTheme.BG_HEAD, UiTheme.LINE_SOFT, maxf(1.0, 0.6 * k))
	var sw: = _swords()
	if sw != null:
		draw_texture_rect(sw, Rect2(head.position.x + 12.0 * k, head.position.y + 9.0 * k, 20.0 * k, 20.0 * k), false)
	UiTheme.text(self, Vector2(head.position.x + 38.0 * k, UiTheme.baseline(head.position.y, head.size.y, 14.0 * k)), _t("PvP & PK Mode", "وضع PvP و PK"), 14.0 * k, UiTheme.TEXT, 700)

	# Language toggle pill (EN / AR)
	var lr: = Rect2(head.end.x - 84.0 * k, head.position.y + 7.0 * k, 42.0 * k, 24.0 * k)
	UiTheme.rrect(self, lr, 5.0 * k, Color(1, 1, 1, 0.14 if _down == "lang" else 0.08), UiTheme.LINE_SOFT, maxf(1.0, 0.8 * k))
	UiTheme.text(self, Vector2(lr.position.x, UiTheme.baseline(lr.position.y, lr.size.y, 10.5 * k)), "EN" if _lang() == "ar" else "AR", 10.5 * k, Color8(255, 224, 140), 700, HORIZONTAL_ALIGNMENT_CENTER, lr.size.x)
	_hits.append([lr, "lang"])

	# Close X
	var cr: = Rect2(head.end.x - 36.0 * k, head.position.y + 2.0 * k, 32.0 * k, 32.0 * k)
	UiTheme.text(self, Vector2(cr.position.x, UiTheme.baseline(cr.position.y, cr.size.y, 16.0 * k)), "×", 16.0 * k, Color.WHITE if _down == "close" else UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
	_hits.append([cr, "close"])

	var pad: = 14.0 * k
	var x: = p.position.x + pad
	var w: = p.size.x - pad * 2.0
	var y: = head.end.y + 8.0 * k

	# Tabs: Cape | PK & Karma
	var tab_gap: = 8.0 * k
	var tw: = (w - tab_gap) * 0.5
	var cur_tab: = _tab()
	var t1: = Rect2(x, y, tw, TAB_H * k)
	var t2: = Rect2(x + tw + tab_gap, y, tw, TAB_H * k)
	_draw_tab(t1, "tab:cape", _t("PvP Cape", "وشاح PvP"), cur_tab == "cape", Color8(70, 140, 235))
	var pc = _pc()
	var pk_accent: Color = PK_PURPLE if (pc != null and (pc.pk_mode or pc.pk_murderer)) else Color8(210, 90, 220)
	var pk_lbl: = _t("PK & Karma", "PK والكارما")
	if pc != null and pc.pk_murderer:
		pk_lbl += " •"
	_draw_tab(t2, "tab:pk", pk_lbl, cur_tab == "pk", pk_accent)
	y += TAB_H * k + 8.0 * k

	if cur_tab == "pk":
		_draw_pk_tab(p, x, y, w, pad)
	else:
		_draw_cape_tab(p, x, y, w, pad, sw)

func _draw_tab(r: Rect2, id: String, label: String, active: bool, accent: Color) -> void :
	var pressed: = _down == id
	var fill: Color = Color(accent.r, accent.g, accent.b, 0.30 if active else (0.18 if pressed else 0.06))
	var border: Color = accent if active else UiTheme.LINE_SOFT
	UiTheme.rrect(self, r, 5.0 * k, fill, border, maxf(1.0, (1.6 if active else 0.8) * k))
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 11.0 * k)), label, 11.0 * k, Color.WHITE if active else UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_hits.append([r, id])

func _draw_cape_tab(p: Rect2, x: float, y: float, w: float, pad: float, sw: Texture2D) -> void :
	var pc = _pc()
	var on: bool = pc != null and bool(pc.on)
	var cur_col: String = str(pc.colour) if pc != null else ""
	var running: bool = pc != null and not (pc.bar as Dictionary).is_empty()
	var ch_ok: bool = pc == null or bool(pc.channel_ok)
	var cd_s: float = pc.cooldown_left_s() if pc != null else 0.0
	var reason: String = str(pc.last_reason) if pc != null else ""

	# Status + cooldown bar
	var st_r: = Rect2(x, y, w, 32.0 * k)
	var st_info: = _cape_info(cur_col) if on and cur_col != "" else {}
	var st_fill: Color = Color(st_info.bg.r, st_info.bg.g, st_info.bg.b, 0.72) if on and not st_info.is_empty() else Color(0.08, 0.09, 0.11, 0.85)
	var st_line: Color = st_info.col if on and not st_info.is_empty() else UiTheme.LINE_SOFT
	UiTheme.rrect(self, st_r, 5.0 * k, st_fill, st_line, maxf(1.0, k))
	var st_txt: = _t("Status: OFF", "الحالة: مغلق")
	if running:
		st_txt = _t("Turning PvP Mode ON…", "جارٍ تفعيل PvP…") if str(pc.bar.get("action", "")) == "on" else _t("Turning PvP Mode OFF…", "جارٍ إيقاف PvP…")
	elif on:
		st_txt = _t("Status: ON — %s Cape", "الحالة: مفعّل — %s") % (str(st_info.ar) if _lang() == "ar" and not st_info.is_empty() else PvpCapeScript.colour_name(cur_col))
	UiTheme.text(self, Vector2(st_r.position.x + 10.0 * k, UiTheme.baseline(st_r.position.y, st_r.size.y, 12.0 * k)), st_txt, 12.0 * k, UiTheme.TEXT, 700)
	if cd_s > 0.0:
		UiTheme.text(self, Vector2(st_r.position.x, UiTheme.baseline(st_r.position.y, st_r.size.y, 11.0 * k)), "CD: %.1fs" % cd_s, 11.0 * k, Color8(255, 214, 112), 700, HORIZONTAL_ALIGNMENT_RIGHT, st_r.size.x - 10.0 * k)
	elif not ch_ok:
		UiTheme.text(self, Vector2(st_r.position.x, UiTheme.baseline(st_r.position.y, st_r.size.y, 10.5 * k)), _t("Ch.1 only", "القناة 1 فقط"), 10.5 * k, Color8(245, 130, 115), 700, HORIZONTAL_ALIGNMENT_RIGHT, st_r.size.x - 10.0 * k)
	y = st_r.end.y + 8.0 * k

	# Cape color selector (5 touch-friendly cards)
	UiTheme.text(self, Vector2(x, y + 10.0 * k), _t("Select Cape Colour", "اختر لون الوشاح"), 10.5 * k, UiTheme.TEXT_DIM, 700)
	y += 16.0 * k
	var gap: = 8.0 * k
	var cw: = (w - gap * (CAPES.size() - 1)) / float(CAPES.size())
	var ch: = 62.0 * k
	var frame_tex: = _load_tex("res://assets/ui/pvp/frpvp_frame01.png")
	for i in CAPES.size():
		var c: Dictionary = CAPES[i]
		var cid: = str(c.id)
		var r: = Rect2(x + i * (cw + gap), y, cw, ch)
		var sel: = cid == _selected
		var pressed: = _down == "c:" + cid
		var fill: Color = Color(c.bg.r, c.bg.g, c.bg.b, 0.92 if (sel or pressed) else 0.55)
		var border: Color = Color.WHITE if sel else Color(c.col.r, c.col.g, c.col.b, 0.72)
		UiTheme.rrect(self, r, 6.0 * k, fill, border, maxf(1.5, (2.2 if sel else 1.0) * k))
		var icon_sz: = 30.0 * k
		var ic_r: = Rect2(r.position.x + (r.size.x - icon_sz) * 0.5, r.position.y + 6.0 * k, icon_sz, icon_sz)
		if frame_tex != null:
			draw_texture_rect(frame_tex, ic_r, false)
		var ctex: = _load_tex(str(c.tex))
		if ctex != null:
			draw_texture_rect(ctex, ic_r.grow(-3.0 * k), false)
		else:
			UiTheme.rrect(self, ic_r.grow(-4.0 * k), 5.0 * k, c.col, Color(0, 0, 0, 0.45), maxf(1.0, k))
			if sw != null:
				draw_texture_rect(sw, ic_r.grow(-8.0 * k), false, Color(0.15, 0.16, 0.2) if cid == "white" else Color.WHITE)
		var lbl_col: Color = Color.WHITE if sel else UiTheme.TEXT_DIM
		var cname: String = str(c.ar) if _lang() == "ar" else str(c.label)
		UiTheme.text(self, Vector2(r.position.x, r.end.y - 8.0 * k), cname, 10.5 * k, lbl_col, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if sel:
			UiTheme.text(self, Vector2(r.end.x - 15.0 * k, r.position.y + 13.0 * k), "✓", 11.0 * k, Color8(140, 255, 160), 700)
		_hits.append([r, "c:" + cid])
	y += ch + 8.0 * k

	# Rules box
	var rule_r: = Rect2(x, y, w, 38.0 * k)
	UiTheme.rrect(self, rule_r, 5.0 * k, Color(1, 1, 1, 0.045), UiTheme.LINE_SOFT, maxf(1.0, 0.6 * k))
	UiTheme.text(self, Vector2(rule_r.position.x + 8.0 * k, rule_r.position.y + 15.0 * k), _t("Different cape colors are hostile. Same color = teammates.", "الألوان المختلفة معادية، ونفس اللون فريق واحد."), 10.0 * k, UiTheme.TEXT, 400)
	UiTheme.text(self, Vector2(rule_r.position.x + 8.0 * k, rule_r.position.y + 30.0 * k), _t("No PvP inside town safe zones. 5s switch cooldown.", "ممنوع القتال داخل المدينة. مهلة التبديل 5 ثوانٍ."), 9.5 * k, UiTheme.TEXT_DIM, 400)
	y = rule_r.end.y + 8.0 * k

	# Active bar or rejection reason
	var msg_r: = Rect2(x, y, w, 26.0 * k)
	if running:
		UiTheme.rrect(self, msg_r, 4.0 * k, Color(1, 1, 1, 0.06))
		var bf: = clampf(float(pc.bar_frac()), 0.0, 1.0)
		UiTheme.rrect(self, Rect2(msg_r.position, Vector2(msg_r.size.x * bf, msg_r.size.y)), 4.0 * k, Color8(80, 165, 240, 175))
		UiTheme.text(self, Vector2(msg_r.position.x, UiTheme.baseline(msg_r.position.y, msg_r.size.y, 10.5 * k)), _t("Applying PvP state… %d%%", "جارٍ التطبيق… %d%%") % int(round(bf * 100.0)), 10.5 * k, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, msg_r.size.x)
	elif reason != "":
		UiTheme.rrect(self, msg_r, 4.0 * k, Color(0.45, 0.12, 0.1, 0.55), Color8(240, 110, 95), maxf(1.0, 0.8 * k))
		UiTheme.text(self, Vector2(msg_r.position.x + 8.0 * k, UiTheme.baseline(msg_r.position.y, msg_r.size.y, 10.0 * k)), reason, 10.0 * k, Color8(255, 215, 205), 700, HORIZONTAL_ALIGNMENT_LEFT, msg_r.size.x - 16.0 * k)
	y = msg_r.end.y + 8.0 * k

	# Bottom buttons
	var by: = maxf(y, p.end.y - pad - BTN_H * k)
	var bgap: = 10.0 * k
	var bw: = (w - bgap * 2.0) / 3.0
	var b1: = Rect2(x, by, bw, BTN_H * k)
	var b2: = Rect2(x + bw + bgap, by, bw, BTN_H * k)
	var b3: = Rect2(x + (bw + bgap) * 2.0, by, bw, BTN_H * k)
	var is_same_on: = on and PvpCapeScript.art_key(cur_col) == _selected
	var en_label: = _t("Switch Cape", "تبديل اللون") if (on and not is_same_on) else _t("Enable PvP", "تفعيل PvP")
	if cd_s > 0.0:
		en_label = _t("Wait (%.1fs)", "انتظر (%.1fث)") % cd_s
	var pk_blocking: = pc != null and bool(pc.pk_mode)
	_draw_btn(b1, "enable", en_label, Color8(46, 112, 196), Color8(130, 190, 255), running or not ch_ok or is_same_on or pk_blocking)
	if running:
		_draw_btn(b2, "cancel", _t("Cancel", "إلغاء"), Color8(168, 56, 48), Color8(245, 130, 120), false)
	else:
		_draw_btn(b2, "disable", _t("Disable PvP", "إيقاف PvP"), Color8(152, 46, 42), Color8(238, 118, 112), not on)
	_draw_btn(b3, "close", _t("Close", "إغلاق"), UiTheme.BG_BTN, UiTheme.LINE_SOFT, false)

func _draw_pk_tab(p: Rect2, x: float, y: float, w: float, pad: float) -> void :
	var pc = _pc()
	var pk_on: bool = pc != null and bool(pc.pk_mode)
	var mur: bool = pc != null and bool(pc.pk_murderer)
	var daily: int = int(pc.pk_daily) if pc != null else 0
	var total: int = int(pc.pk_total) if pc != null else 0
	var karma: int = int(pc.pk_penalty) if pc != null else 0
	var min_lv: int = int(pc.pk_min_level) if pc != null else 20
	var locked: bool = pc != null and bool(pc.pk_switch_locked)
	var cape_on: bool = pc != null and bool(pc.on)
	var ch_ok: bool = pc == null or bool(pc.pk_channel_ok)
	var cd_s: float = pc.pk_cooldown_left_s() if pc != null else 0.0
	var reason: String = str(pc.pk_last_reason) if pc != null else ""

	# Status + Murderer badge row
	var st_r: = Rect2(x, y, w, 34.0 * k)
	var st_fill: Color = Color(0.32, 0.06, 0.34, 0.78) if (pk_on or mur) else Color(0.08, 0.09, 0.11, 0.85)
	var st_line: Color = PK_PURPLE if (pk_on or mur) else UiTheme.LINE_SOFT
	UiTheme.rrect(self, st_r, 5.0 * k, st_fill, st_line, maxf(1.0, k))
	var st_txt: = _t("PK Mode: ON", "وضع PK: مفعّل") if pk_on else _t("PK Mode: OFF", "وضع PK: مغلق")
	UiTheme.text(self, Vector2(st_r.position.x + 10.0 * k, UiTheme.baseline(st_r.position.y, st_r.size.y, 12.0 * k)), st_txt, 12.0 * k, PK_PURPLE if pk_on else UiTheme.TEXT, 700)
	var badge_w: = 112.0 * k
	var br: = Rect2(st_r.end.x - badge_w - 8.0 * k, st_r.position.y + 6.0 * k, badge_w, 22.0 * k)
	UiTheme.rrect(self, br, 4.0 * k, Color(0.65, 0.08, 0.42, 0.85) if mur else Color(0.10, 0.34, 0.18, 0.75), PK_PURPLE if mur else Color8(98, 220, 140), maxf(1.0, 0.8 * k))
	UiTheme.text(self, Vector2(br.position.x, UiTheme.baseline(br.position.y, br.size.y, 10.0 * k)), _t("MURDERER", "قاتل (Murderer)") if mur else _t("CLEAN", "بريء (Clean)"), 10.0 * k, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
	y = st_r.end.y + 10.0 * k

	# 3 stat cards: Karma | Daily PK | Total PK
	var gap: = 8.0 * k
	var cw: = (w - gap * 2.0) / 3.0
	var ch: = 56.0 * k
	var stats: = [
		[_t("Karma Penalty", "نقاط الكارما"), str(karma), PK_PURPLE if karma > 0 else UiTheme.TEXT],
		[_t("Daily PK", "القتل اليومي"), str(daily), Color8(255, 200, 105) if daily > 0 else UiTheme.TEXT],
		[_t("Total PK", "إجمالي القتل"), str(total), Color8(245, 130, 125) if total > 0 else UiTheme.TEXT],
	]
	for i in stats.size():
		var sr: = Rect2(x + i * (cw + gap), y, cw, ch)
		UiTheme.rrect(self, sr, 6.0 * k, Color(1, 1, 1, 0.055), UiTheme.LINE_SOFT, maxf(1.0, 0.8 * k))
		UiTheme.text(self, Vector2(sr.position.x, sr.position.y + 16.0 * k), str(stats[i][0]), 10.0 * k, UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
		UiTheme.text(self, Vector2(sr.position.x, sr.position.y + 42.0 * k), str(stats[i][1]), 18.0 * k, stats[i][2], 700, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
	y += ch + 10.0 * k

	# Rules notice
	var rule_r: = Rect2(x, y, w, 46.0 * k)
	UiTheme.rrect(self, rule_r, 5.0 * k, Color(1, 1, 1, 0.045), UiTheme.LINE_SOFT, maxf(1.0, 0.6 * k))
	UiTheme.text(self, Vector2(rule_r.position.x + 8.0 * k, rule_r.position.y + 15.0 * k), _t("Requires Lv %d+. Disabled in town safe zones, Cape, Duel & Arena.", "يتطلب مستوى %d+. ممنوع بالمدينة ومع Cape أو Duel أو Arena.") % min_lv, 9.6 * k, UiTheme.TEXT, 400)
	UiTheme.text(self, Vector2(rule_r.position.x + 8.0 * k, rule_r.position.y + 30.0 * k), _t("Murderers show purple name (#FF58FE) & cannot teleport/stall/autowalk.", "يظهر اسم القاتل بنفسجي (#FF58FE) ويُمنع من النقل والمتجر والمشي التلقائي."), 9.2 * k, UiTheme.TEXT_DIM, 400)
	if cape_on:
		UiTheme.text(self, Vector2(rule_r.position.x + 8.0 * k, rule_r.position.y + 42.0 * k), _t("Remove PvP Cape first to enable PK mode.", "أزل وشاح PvP أولًا لتفعيل PK."), 9.2 * k, Color8(255, 214, 112), 700)
	y = rule_r.end.y + 8.0 * k

	# Error / lock banner
	var msg_r: = Rect2(x, y, w, 26.0 * k)
	if reason != "":
		UiTheme.rrect(self, msg_r, 4.0 * k, Color(0.45, 0.12, 0.1, 0.55), Color8(240, 110, 95), maxf(1.0, 0.8 * k))
		UiTheme.text(self, Vector2(msg_r.position.x + 8.0 * k, UiTheme.baseline(msg_r.position.y, msg_r.size.y, 10.0 * k)), reason, 10.0 * k, Color8(255, 215, 205), 700, HORIZONTAL_ALIGNMENT_LEFT, msg_r.size.x - 16.0 * k)
	elif locked:
		UiTheme.rrect(self, msg_r, 4.0 * k, Color(0.32, 0.24, 0.06, 0.55), Color8(255, 200, 90), maxf(1.0, 0.8 * k))
		UiTheme.text(self, Vector2(msg_r.position.x + 8.0 * k, UiTheme.baseline(msg_r.position.y, msg_r.size.y, 10.0 * k)), _t("Switch locked (combat / event / dead).", "التبديل مقفول (قتال / فعالية / موت)."), 10.0 * k, Color8(255, 232, 165), 700, HORIZONTAL_ALIGNMENT_CENTER, msg_r.size.x - 16.0 * k)
	y = msg_r.end.y + 8.0 * k

	# Bottom buttons
	var by: = maxf(y, p.end.y - pad - BTN_H * k)
	var bgap: = 10.0 * k
	var bw: = (w - bgap * 2.0) / 3.0
	var b1: = Rect2(x, by, bw, BTN_H * k)
	var b2: = Rect2(x + bw + bgap, by, bw, BTN_H * k)
	var b3: = Rect2(x + (bw + bgap) * 2.0, by, bw, BTN_H * k)
	var en_lbl: = (_t("Wait (%.1fs)", "انتظر (%.1fث)") % cd_s) if cd_s > 0.0 else _t("Enable PK", "تفعيل PK")
	var en_dis: = pk_on or cape_on or locked or not ch_ok or cd_s > 0.0
	var dis_dis: = (not pk_on) or locked or cd_s > 0.0
	_draw_btn(b1, "pk_on", en_lbl, Color8(146, 40, 156), PK_PURPLE, en_dis)
	_draw_btn(b2, "pk_off", _t("Disable PK", "إيقاف PK"), Color8(152, 46, 42), Color8(238, 118, 112), dis_dis)
	_draw_btn(b3, "close", _t("Close", "إغلاق"), UiTheme.BG_BTN, UiTheme.LINE_SOFT, false)

func _draw_btn(r: Rect2, id: String, label: String, fill: Color, border: Color, disabled: bool) -> void :
	var pressed: = _down == id and not disabled
	var f: Color = Color(fill.r, fill.g, fill.b, 0.35 if disabled else (1.0 if pressed else 0.88))
	if pressed:
		f = f.lightened(0.14)
	var b: Color = Color(border.r, border.g, border.b, 0.25 if disabled else 0.9)
	UiTheme.rrect(self, r, 6.0 * k, f, b, maxf(1.0, k))
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 11.5 * k)), label, 11.5 * k, UiTheme.TEXT_OFF if disabled else Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if not disabled:
		_hits.append([r, id])

func _hit(pos: Vector2) -> String:
	for i in range(_hits.size() - 1, -1, -1):
		var h: Array = _hits[i]
		if (h[0] as Rect2).has_point(pos):
			return str(h[1])
	return "inside" if _panel().has_point(pos) else "outside"

func _gui_input(ev: InputEvent) -> void :
	var pos: = Vector2.ZERO
	var pressed: = false
	var released: = false
	if ev is InputEventScreenTouch:
		pos = ev.position;pressed = ev.pressed;released = not ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position;pressed = ev.pressed;released = not ev.pressed
	else:
		return
	accept_event()
	if pressed:
		_down = _hit(pos)
		queue_redraw()
		return
	if released:
		var was: = _down
		var now: = _hit(pos)
		_down = ""
		if was == now:
			_activate(now)
		queue_redraw()

func _activate(id: String) -> void :
	var pc = _pc()
	if id == "close" or id == "outside":
		close()
		return
	if id == "lang":
		if pc != null:
			pc.set_ui_lang("en" if _lang() == "ar" else "ar")
		return
	if id == "tab:cape":
		if pc != null:
			pc.set_ui_tab("cape")
		return
	if id == "tab:pk":
		if pc != null:
			pc.set_ui_tab("pk")
			pc.pk_refresh()
		return
	if id.begins_with("c:"):
		_selected = id.substr(2)
		if pc != null:
			pc.last_reason = ""
		return
	if pc == null:
		return
	match id:
		"enable":
			if not pc.channel_ok:
				pc.last_reason = pc.tr_key("err.pvp.cape_channel")
				return
			pc.turn_on(_selected)
		"disable":
			pc.turn_off()
		"cancel":
			pc.cancel_bar()
		"pk_on":
			if not pc.pk_channel_ok:
				pc.pk_last_reason = pc.tr_key("err.pvp.cape_channel")
				return
			pc.pk_turn_on()
		"pk_off":
			pc.pk_turn_off()
