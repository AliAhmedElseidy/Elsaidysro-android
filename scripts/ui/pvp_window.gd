extends Control

signal closed

const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const PvpCapeScript: = preload("res://scripts/pvp_cape.gd")

const CAPES: = [
	{"id": "blue", "label": "Blue", "tex": "res://assets/ui/pvp/frpvp_blue.png", "col": Color8(68, 128, 255), "bg": Color8(20, 40, 88)},
	{"id": "red", "label": "Red", "tex": "res://assets/ui/pvp/frpvp_red.png", "col": Color8(240, 74, 62), "bg": Color8(88, 22, 22)},
	{"id": "white", "label": "White", "tex": "", "col": Color8(245, 245, 248), "bg": Color8(110, 114, 124)},
	{"id": "yellow", "label": "Yellow", "tex": "res://assets/ui/pvp/frpvp_yellow.png", "col": Color8(248, 200, 56), "bg": Color8(88, 66, 16)},
	{"id": "gray", "label": "Grey", "tex": "res://assets/ui/pvp/frpvp_gray.png", "col": Color8(152, 158, 168), "bg": Color8(52, 56, 62)},
]

const SWORDS_SVG: = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\" width=\"24\" height=\"24\"><path d=\"M4 4l11 11M15 4L4 15M18 14l2 2-4 4-2-2M6 14l-2 2 4 4 2-2\" fill=\"none\" stroke=\"#FFFFFF\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>"

const WIN_W: = 420.0
const WIN_H: = 296.0
const HEAD_H: = 38.0
const BTN_H: = 36.0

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
	if pc != null and (pc.cooldown_left_s() > 0.0 or not pc.bar.is_empty()):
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
	var max_w: = maxf(280.0, vs.x / k - 24.0)
	var max_h: = maxf(220.0, vs.y / k - 16.0)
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
	UiTheme.text(self, Vector2(head.position.x + 38.0 * k, UiTheme.baseline(head.position.y, head.size.y, 14.0 * k)), "PvP Mode", 14.0 * k, UiTheme.TEXT, 700)

	var cr: = Rect2(head.end.x - 36.0 * k, head.position.y + 2.0 * k, 34.0 * k, 34.0 * k)
	var ct: Texture2D = OSkin.tex("common/com_windowclose_press" if _down == "close" else "common/com_windowclose")
	if ct != null:
		var csz: = 20.0 * k
		draw_texture_rect(ct, Rect2(cr.get_center() - Vector2(csz, csz) * 0.5, Vector2(csz, csz)), false)
	else:
		UiTheme.text(self, Vector2(cr.position.x, UiTheme.baseline(cr.position.y, cr.size.y, 14.0 * k)), "X", 14.0 * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
	_hits.append([cr, "close"])

	var pc = _pc()
	var on: bool = pc != null and bool(pc.on)
	var cur_col: String = str(pc.colour) if pc != null else ""
	var cd_s: float = pc.cooldown_left_s() if pc != null else 0.0
	var running: bool = pc != null and not (pc.bar as Dictionary).is_empty()
	var ch_ok: bool = pc == null or bool(pc.channel_ok)
	var reason: String = str(pc.last_reason) if pc != null else ""

	var pad: = 14.0 * k
	var x: = p.position.x + pad
	var w: = p.size.x - pad * 2.0
	var y: = head.end.y + 10.0 * k

	# Status + cooldown bar
	var st_r: = Rect2(x, y, w, 32.0 * k)
	var st_info: = _cape_info(cur_col) if on and cur_col != "" else {}
	var st_fill: Color = Color(st_info.bg.r, st_info.bg.g, st_info.bg.b, 0.72) if on and not st_info.is_empty() else Color(0.08, 0.09, 0.11, 0.85)
	var st_line: Color = st_info.col if on and not st_info.is_empty() else UiTheme.LINE_SOFT
	UiTheme.rrect(self, st_r, 5.0 * k, st_fill, st_line, maxf(1.0, k))
	var st_txt: = "Status: OFF"
	if running:
		st_txt = "Turning PvP Mode ON…" if str(pc.bar.get("action", "")) == "on" else "Turning PvP Mode OFF…"
	elif on:
		st_txt = "Status: ON — %s Cape" % PvpCapeScript.colour_name(cur_col)
	UiTheme.text(self, Vector2(st_r.position.x + 10.0 * k, UiTheme.baseline(st_r.position.y, st_r.size.y, 12.0 * k)), st_txt, 12.0 * k, UiTheme.TEXT, 700)
	if cd_s > 0.0:
		var cd_txt: = "CD: %.1fs" % cd_s
		UiTheme.text(self, Vector2(st_r.position.x, UiTheme.baseline(st_r.position.y, st_r.size.y, 11.0 * k)), cd_txt, 11.0 * k, Color8(255, 214, 112), 700, HORIZONTAL_ALIGNMENT_RIGHT, st_r.size.x - 10.0 * k)
	elif not ch_ok:
		UiTheme.text(self, Vector2(st_r.position.x, UiTheme.baseline(st_r.position.y, st_r.size.y, 10.5 * k)), "Ch.1 only", 10.5 * k, Color8(245, 130, 115), 700, HORIZONTAL_ALIGNMENT_RIGHT, st_r.size.x - 10.0 * k)
	y = st_r.end.y + 10.0 * k

	# Cape color selector (5 touch-friendly cards)
	UiTheme.text(self, Vector2(x, y + 10.0 * k), "Select Cape Colour", 10.5 * k, UiTheme.TEXT_DIM, 700)
	y += 16.0 * k
	var gap: = 8.0 * k
	var cw: = (w - gap * (CAPES.size() - 1)) / float(CAPES.size())
	var ch: = 64.0 * k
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
		var icon_sz: = 32.0 * k
		var ic_r: = Rect2(r.position.x + (r.size.x - icon_sz) * 0.5, r.position.y + 6.0 * k, icon_sz, icon_sz)
		if frame_tex != null:
			draw_texture_rect(frame_tex, ic_r, false)
		var ctex: = _load_tex(str(c.tex))
		if ctex != null:
			draw_texture_rect(ctex, ic_r.grow(-3.0 * k), false)
		else:
			# Crisp colour crest fallback (used for White cape or if texture missing)
			UiTheme.rrect(self, ic_r.grow(-4.0 * k), 5.0 * k, c.col, Color(0, 0, 0, 0.45), maxf(1.0, k))
			if sw != null:
				draw_texture_rect(sw, ic_r.grow(-8.0 * k), false, Color(0.15, 0.16, 0.2) if cid == "white" else Color.WHITE)
		var lbl_col: Color = Color.WHITE if sel else UiTheme.TEXT_DIM
		UiTheme.text(self, Vector2(r.position.x, r.end.y - 8.0 * k), str(c.label), 10.5 * k, lbl_col, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if sel:
			UiTheme.text(self, Vector2(r.end.x - 15.0 * k, r.position.y + 13.0 * k), "✓", 11.0 * k, Color8(140, 255, 160), 700)
		_hits.append([r, "c:" + cid])
	y += ch + 10.0 * k

	# Rules explanation box
	var rule_r: = Rect2(x, y, w, 40.0 * k)
	UiTheme.rrect(self, rule_r, 5.0 * k, Color(1, 1, 1, 0.045), UiTheme.LINE_SOFT, maxf(1.0, 0.6 * k))
	UiTheme.text(self, Vector2(rule_r.position.x + 8.0 * k, rule_r.position.y + 16.0 * k), "Different cape colors are hostile. Same color = teammates.", 10.0 * k, UiTheme.TEXT, 400)
	UiTheme.text(self, Vector2(rule_r.position.x + 8.0 * k, rule_r.position.y + 31.0 * k), "No PvP inside town safe zones. 5s cooldown between switches.", 9.5 * k, UiTheme.TEXT_DIM, 400)
	y = rule_r.end.y + 8.0 * k

	# Active bar or rejection reason
	var msg_r: = Rect2(x, y, w, 26.0 * k)
	if running:
		UiTheme.rrect(self, msg_r, 4.0 * k, Color(1, 1, 1, 0.06))
		var bf: = clampf(float(pc.bar_frac()), 0.0, 1.0)
		UiTheme.rrect(self, Rect2(msg_r.position, Vector2(msg_r.size.x * bf, msg_r.size.y)), 4.0 * k, Color8(80, 165, 240, 175))
		UiTheme.text(self, Vector2(msg_r.position.x, UiTheme.baseline(msg_r.position.y, msg_r.size.y, 10.5 * k)), "Applying PvP state… %d%%" % int(round(bf * 100.0)), 10.5 * k, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, msg_r.size.x)
	elif reason != "":
		UiTheme.rrect(self, msg_r, 4.0 * k, Color(0.45, 0.12, 0.1, 0.55), Color8(240, 110, 95), maxf(1.0, 0.8 * k))
		UiTheme.text(self, Vector2(msg_r.position.x + 8.0 * k, UiTheme.baseline(msg_r.position.y, msg_r.size.y, 10.0 * k)), reason, 10.0 * k, Color8(255, 215, 205), 700, HORIZONTAL_ALIGNMENT_LEFT, msg_r.size.x - 16.0 * k)
	y = msg_r.end.y + 10.0 * k

	# Bottom buttons (touch-friendly height 36dp)
	var by: = p.end.y - pad - BTN_H * k
	if by < y:
		by = y
	var bgap: = 10.0 * k
	var bw: = (w - bgap * 2.0) / 3.0
	var b1: = Rect2(x, by, bw, BTN_H * k)
	var b2: = Rect2(x + bw + bgap, by, bw, BTN_H * k)
	var b3: = Rect2(x + (bw + bgap) * 2.0, by, bw, BTN_H * k)

	var is_same_on: = on and PvpCapeScript.art_key(cur_col) == _selected
	var en_label: = "Switch Cape" if (on and not is_same_on) else "Enable PvP"
	if cd_s > 0.0:
		en_label = "Wait (%.1fs)" % cd_s
	var en_dis: = running or not ch_ok or is_same_on
	_draw_btn(b1, "enable", en_label, Color8(46, 112, 196), Color8(130, 190, 255), en_dis)

	if running:
		_draw_btn(b2, "cancel", "Cancel", Color8(168, 56, 48), Color8(245, 130, 120), false)
	else:
		_draw_btn(b2, "disable", "Disable PvP", Color8(152, 46, 42), Color8(238, 118, 112), not on)

	_draw_btn(b3, "close", "Close", UiTheme.BG_BTN, UiTheme.LINE_SOFT, false)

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
				pc.last_reason = str(PvpCapeScript.TEXTS["err.pvp.cape_channel"])
				return
			pc.turn_on(_selected)
		"disable":
			pc.turn_off()
		"cancel":
			pc.cancel_bar()
