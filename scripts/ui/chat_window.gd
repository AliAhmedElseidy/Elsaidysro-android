extends Control








































signal closed

const Fmt: = preload("res://scripts/ui/chat_format.gd")

const TABS: = ["all", "local", "global", "party", "guild", "pm", "system"]
const SAY: = ["local", "global", "party", "guild"]
const MAX_SOCIAL: = 200
const MAX_SYSTEM: = 150
const RATE_N: = 30
const RATE_WIN_MS: = 10000
const INLINE_KEYS: = ["sys.party.not_in_party"]
const PM_SYS: = {"sys.whisper.offline": "{name} is not online.", "sys.whisper.self": "You cannot whisper yourself."}

const TAB_W: = 72.0
const TAB_H: = 30.0
const TAB_GAP: = 3.0
const TAB_PAD: = 8.0
const COMPOSE_H: = 48.0
const INPUT_H: = 34.0
const CHIP_W: = 58.0
const TO_W: = 104.0
const SEND_W: = 60.0
const CLOSE_S: = 30.0
const FS: = 12.0
const FS_TIME: = 10.0
const FS_TAB: = 11.0
const FS_INPUT: = 13.0
const LH: = 16.2
const LGAP: = 4.0
const PAD_L: = 10.0
const PAD_R: = 38.0
const PAD_T: = 8.0
const PAD_B: = 6.0

const BG_PANEL: = Color(0.035, 0.043, 0.06, 0.9)
const BG_TABS: = Color(0, 0, 0, 0.28)
const BG_COMPOSE: = Color(0, 0, 0, 0.25)
const TEXT_COL: = Color(0.86, 0.87, 0.89)
const NAME_COL: = Color(0.98, 0.98, 0.99)
const SYS_COL: = Color(0.74, 0.75, 0.78)
const TIME_COL: = Color(0.78, 0.78, 0.8, 0.55)

var root = null
var main: Node = null
var k: = 2.0
var tab: = "all"
var say: = "local"
var panel: Control
var hist: Control
var over: Control
var input: LineEdit
var to_edit: LineEdit
var sent_log: Array = []
var kb_override: = -1.0

var _social: Array = []
var _system: Array = []
var _view: Array = []
var _tops: = PackedFloat32Array()
var _content_h: = 0.0
var _scroll: = 0.0
var _stick: = true
var _new_below: = false
var _unread_pm: = 0
var _sent_ms: Array = []
var _kb: = 0.0
var _peer: = ""
var _re: = RegEx.new()
var _press: = {}
var _down: = ""
var _win: = Rect2()
var _w: = 460.0
var _h: = 254.0
var _lay_w: = -1.0
var _fs: = 24
var _fs_t: = 20
var _lh: = 32.4
var _base: = 0.0
var _base_t: = 0.0
var _seeded: = false
var _has_vk: = false
var _last_line: = {}
var _r_chip: = Rect2()
var _r_send: = Rect2()
var _r_close: = Rect2()
var _r_new: = Rect2()

func _ready() -> void :
	call_deferred("p68_restore")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_re.compile("(?i)^/(?:w|whisper|pm)\\s+(\\S{1,16})\\s+([\\s\\S]+)$")
	panel = Control.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.draw.connect(_draw_panel)
	panel.gui_input.connect(_panel_input)
	add_child(panel)
	hist = Control.new()
	hist.clip_contents = true
	hist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hist.draw.connect(_draw_hist)
	panel.add_child(hist)
	over = Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_over)
	panel.add_child(over)
	to_edit = _mk_edit(16, "name…", false)
	input = _mk_edit(200, "Enter message...", true)
	input.text_submitted.connect( func(_t): _submit())
	to_edit.text_submitted.connect( func(_t): _edit(input))
	to_edit.text_changed.connect( func(_t): _update_placeholder())
	_has_vk = DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD)
	set_process(false)
	get_viewport().size_changed.connect(_relayout)
	_bind()

func _mk_edit(maxlen: int, ph: String, keep: bool) -> LineEdit:
	var e: = LineEdit.new()
	e.max_length = maxlen
	e.placeholder_text = ph
	e.virtual_keyboard_enabled = true
	e.virtual_keyboard_show_on_focus = true
	e.keep_editing_on_text_submit = keep
	e.select_all_on_focus = false
	e.caret_blink = true
	e.mouse_filter = Control.MOUSE_FILTER_STOP
	e.focus_entered.connect(_on_focus)
	e.focus_exited.connect( func(): _on_focus.call_deferred())
	panel.add_child(e)
	return e

func _bind() -> void :
	if root != null and main == null:
		main = root.get("main")
	if _seeded:
		return
	_seeded = true


	var h = main.get("hud") if main else null
	if h != null and h.get("chat_lines") is Array:
		for l in h.chat_lines:
			if not (l is Array) or l.size() < 2:
				continue
			var ch: = str(l[0])
			var s: = str(l[1])
			var cut: = s.find(": ")
			var nm: = s.substr(0, cut) if cut >= 0 else ""
			var tx: = s.substr(cut + 2) if cut >= 0 else s
			if nm != "" and ch != "system" and load("res://scripts/ui/social_window.gd").is_blocked(nm):
				continue
			_add({"ch": ch, "name": nm, "text": tx, "time": ""}, "y" if ch == "system" else "s")


func covers(pos: Vector2) -> bool:
	return visible and (_win.has_point(pos) or _p409_covers(pos))



func hides_hud() -> Array:
	return ["joy", "combat", "chat"]



func open(arg = null) -> void :
	_bind()
	if p_phc_block():
		return
	var focus_to: = false
	if arg is String and TABS.has(arg):
		_set_tab(arg, false)
	elif arg is Dictionary and arg.has("whisper"):
		_set_tab("pm", false)
		var nm: = str(arg.whisper).strip_edges()
		if nm != "":
			to_edit.text = nm.substr(0, 16)
		focus_to = to_edit.text == ""
	if not visible:
		visible = true
		_release_joystick()
	_relayout()
	_rebuild_view()
	_scroll_bottom()
	if tab == "pm" or tab == "all":
		_unread_pm = 0
	if arg is Dictionary:
		_edit(to_edit if focus_to else input)
	_redraw()

func close() -> void :
	if not visible:
		return
	visible = false
	input.release_focus()
	to_edit.release_focus()
	_kb = 0.0
	_press = {}
	_down = ""
	set_process(false)
	closed.emit()

func toggle() -> void :
	if visible:
		close()
	else:
		open()



func _release_joystick() -> void :
	var h = main.get("hud") if main else null
	if h != null and h.get("_joy_idx") != null and int(h._joy_idx) >= 0:
		h._joy_idx = -1
		h.joy_vec = Vector2.ZERO
		h.queue_redraw()


func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	if t.begins_with("block.") or t.begins_with("friend."):
		load("res://scripts/ui/social_window.gd").note_frame(t, d)
	match t:
		"chat.recv":
			var ch: = str(d.get("ch", d.get("channel", "local")))
			var text: = str(d.get("text", d.get("msg", "")))
			var from: = str(d.get("from", d.get("name", "")))
			if ch == "system" and from.strip_edges().to_lower() == "notice" and text != "":


				load("res://scripts/ui/orig_notice.gd").say(text, "notice")
				if not _dupe(p_nd_line(text), P_ND_LINE_MS):
					_add({"ch": "notice", "name": "", "text": text, "time": _hhmm()}, "b")
				return
			if ch == "system":
				if text != "" and _dupe(p_nd_line(text), P_ND_LINE_MS):
					return
				if text != "":
					_add({"ch": "system", "name": from, "text": text, "time": _hhmm()}, "y")
				return
			if ch == "notice":
				if text != "" and not _dupe(p_nd_line(text), P_ND_LINE_MS):
					_add({"ch": "notice", "name": from, "text": text, "time": _hhmm()}, "b")
				return
			if text == "" or _dupe("%s|%s|%s" % [ch, from, text], 2000):
				return
			if load("res://scripts/ui/social_window.gd").is_blocked(from):
				return
			var tier = d.get("fromTier")
			if d.get("channel") is float or d.get("channel") is int:
				text = "[CH%d] %s" % [int(d.channel), text]
			_add({"ch": ch, "name": from, "text": text, "time": _hhmm(), "tier": str(tier) if tier != null else ""}, "s")
		"chat.pm":
			var kind: = str(d.get("kind", ""))
			var peer: = str(d.get("peer", ""))
			var key: = str(d.get("key", "")) if d.get("key") != null else ""
			var text: = str(d.get("text", ""))
			if kind == "in" and load("res://scripts/ui/social_window.gd").is_blocked(peer):
				return
			if kind == "in" and (d.get("channel") is float or d.get("channel") is int):
				text = "[CH%d] %s" % [int(d.channel), text]
			if kind == "system":
				if PM_SYS.has(key):
					var p = d.get("params")
					text = str(PM_SYS[key]).replace("{name}", str(p.get("name", peer)) if p is Dictionary else peer)
				elif key != "" and key != "raw" and Fmt.has_key(key):
					text = Fmt.tr_key(key, Fmt.resolve(d.get("params")))
				_add({"ch": "pm", "name": "", "text": text, "time": _hhmm(), "kind": "sys", "inline": true}, "b")
				return
			if kind == "in" or kind == "out":
				_peer = peer
				if to_edit.text.strip_edges() == "":
					to_edit.text = peer
					_update_placeholder()
			_add({"ch": "pm", "name": peer, "text": text, "time": _hhmm(), "kind": kind}, "s")
			if kind == "in" and not (visible and (tab == "pm" or tab == "all")):
				_unread_pm += 1
				if visible:
					_redraw_chrome()
		"auction.notice":
			var at: String = load("res://scripts/ui/market_window.gd").notice_text(d)
			if at.strip_edges() != "":
				_add({"ch": "system", "name": "", "text": at, "time": _hhmm(), "kind": "sys"}, "y")
		"sys.notice":
			var key: = str(d.get("key", ""))
			if key == "sys.guild.level_up":
				return
			var text: = Fmt.sys_text(d)
			if text.strip_edges() == "" or _dupe(p_nd_line(text), P_ND_LINE_MS):
				return
			_add({"ch": "system", "name": "", "text": text, "time": _hhmm(), "kind": "sys"}, "b" if INLINE_KEYS.has(key) else "y")
		"err":


			var key: = str(d.get("key", "")) if d.get("key") != null else ""
			var n0: = get_node_or_null("/root/Net")
			if key == "err.chat.cooldown":
				p33_chat_cooldown(d)
				return
			if str(d.get("code", "")) == "ERR_COOLDOWN":
				return
			if str(d.get("code", "")) == "ERR_NOT_FOUND" and n0 != null and d.get("q") != null:
				var rq: = str(n0.request_of(d.q))
				if rq.begins_with("combat.attack") or rq.begins_with("skill.cast") or rq.begins_with("target.set"):
					return
			var text: = ""
			if key != "" and Fmt.has_key(key):
				text = Fmt.tr_key(key, Fmt.resolve(d.get("params")))
			elif Fmt.has_key("err.%s" % str(d.get("code", ""))):
				text = Fmt.tr_key("err.%s" % str(d.get("code", "")), Fmt.resolve(d.get("params")))
			if text == "":
				return
			var chat_req: = false
			var net: = get_node_or_null("/root/Net")
			if d.get("q") != null and net != null and not bool(net.bridge_mode):
				chat_req = str(net.request_of(d.q)).begins_with("chat.")
			_add({"ch": "system", "name": "", "text": text, "time": _hhmm(), "kind": "sys"}, "b" if chat_req else "y")

func _dupe(key: String, ms: int) -> bool:
	var now: = Time.get_ticks_msec()
	var last: = int(_last_line.get(key, -100000))
	if _last_line.size() > 64:
		_last_line.clear()
	_last_line[key] = now
	return now - last < ms

func _hhmm() -> String:
	var t: = Time.get_time_dict_from_system()
	return "%02d:%02d" % [int(t.hour), int(t.minute)]


func _add(m: Dictionary, store: String) -> void :
	m["text"] = Fmt.clean(str(m.get("text", "")))
	if m.get("name") != null:
		m["name"] = Fmt.clean(str(m.name))
	p68_note(m, store)
	m["store"] = store
	m["tab_at"] = tab
	m["lw"] = -1.0
	if not m.has("kind"):
		m["kind"] = ""
	if store != "y":
		_social.append(m)
		if _social.size() > MAX_SOCIAL:
			_dropped(_social.pop_front())
	if store != "s":
		_system.append(m)
		if _system.size() > MAX_SYSTEM:
			_dropped(_system.pop_front())
	if not visible or not _matches(m):
		return
	_layout(m)
	_tops.append(_content_h)
	_view.append(m)
	_content_h += m.h + LGAP * k
	if _stick:
		_scroll_bottom()
	else:
		_new_below = true
		_redraw_chrome()
	hist.queue_redraw()

func _dropped(old: Dictionary) -> void :
	if not visible or _view.is_empty() or not is_same(_view[0], old):
		return
	var h: float = float(old.h) + LGAP * k
	_view.pop_front()
	_recompute_tops()
	if not _stick:
		_scroll = maxf(0.0, _scroll - h)

func _matches(m: Dictionary) -> bool:
	var st: = str(m.store)
	if tab == "system":
		return st != "s"
	if st == "y":
		return false
	if tab == "all":
		return true
	return str(m.ch) == tab or (st == "b" and str(m.get("tab_at", "")) == tab)





func _submit() -> void :
	var raw: = input.text.strip_edges()
	if raw == "":
		return
	if raw.to_lower() == "/winners" and Net.is_dev():
		input.text = ""
		_p20zs_winners_test()
		return
	if main != null and main.has_method("p21w_chat_cmd") and main.p21w_chat_cmd(raw):
		input.text = ""
		return
	var m: = _re.search(raw)
	if m != null:
		if not _rate_ok():
			return
		_peer = m.get_string(1)
		_send("chat.whisper", {"to": _peer, "text": m.get_string(2).substr(0, 200)})
		input.text = "/w %s " % _peer
		input.caret_column = input.text.length()
		return
	if tab == "pm":
		var to: = to_edit.text.strip_edges()
		if to == "":
			_edit(to_edit)
			return
		if not _rate_ok():
			return
		_peer = to.substr(0, 16)
		_send("chat.whisper", {"to": _peer, "text": raw.substr(0, 200)})
		input.text = ""
		return
	if not _rate_ok():
		return
	_send("chat.send", {"ch": say, "text": raw.substr(0, 200)})
	p33_last = raw
	input.text = ""

func _rate_ok() -> bool:
	var now: = Time.get_ticks_msec()
	while not _sent_ms.is_empty() and now - int(_sent_ms[0]) > RATE_WIN_MS:
		_sent_ms.pop_front()
	if _sent_ms.size() >= RATE_N:
		_add({"ch": "system", "name": "", "text": Fmt.tr_key("err.ERR_RATE"), "time": _hhmm(), "kind": "sys"}, "b")
		return false
	_sent_ms.append(now)
	return true

func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d])
	if sent_log.size() > 32:
		sent_log.pop_front()
	var net: = get_node_or_null("/root/Net")
	if net:
		net.send(t, d)


func _set_tab(id: String, redraw: = true) -> void :
	tab = id
	if SAY.has(id):
		say = id
	if id == "pm":
		if to_edit.text.strip_edges() == "" and _peer != "":
			to_edit.text = _peer
	if id == "pm" or id == "all":
		_unread_pm = 0
	_new_below = false
	if redraw and visible:
		_relayout()
		_rebuild_view()
		_scroll_bottom()
		_redraw()

func _cycle_say() -> void :
	say = SAY[(SAY.find(say) + 1) % SAY.size()]
	_update_placeholder()
	_redraw_chrome()

func _update_placeholder() -> void :
	if tab == "pm":
		var nm: = to_edit.text.strip_edges()
		input.placeholder_text = ("Message %s…" % nm) if nm != "" else "Enter message..."
	else:
		input.placeholder_text = "Enter message..."

func _edit(e: LineEdit) -> void :
	if not visible:
		return
	e.grab_focus()
	if e.has_method("edit"):
		e.edit()
	e.caret_column = e.text.length()


func _on_focus() -> void :
	set_process(visible and (input.has_focus() or to_edit.has_focus()))
	if not is_processing():
		_set_kb(0.0)

func _process(_dt: float) -> void :
	if not visible or not (input.has_focus() or to_edit.has_focus()):
		set_process(false)
		_set_kb(0.0)
		return
	var c: = 0.0
	if kb_override >= 0.0:
		c = kb_override * k
	elif _has_vk:
		var px: = float(DisplayServer.virtual_keyboard_get_height())
		if px > 0.0:
			var win_h: = float(DisplayServer.window_get_size().y)
			var scr_h: = float(DisplayServer.screen_get_size().y)

			var covered: = maxf(0.0, px - maxf(0.0, scr_h - win_h))
			c = covered * get_viewport_rect().size.y / maxf(1.0, win_h)
	_set_kb(c)

func _set_kb(c: float) -> void :
	if absf(c - _kb) < 1.0:
		return
	_kb = c
	if visible:
		var stick: = _stick
		_relayout()
		if stick:
			_scroll_bottom()
		_redraw()


func _relayout() -> void :
	if not visible or panel == null:
		return
	var vp: = get_viewport()
	k = UiTheme.k(vp)
	var vs: = get_viewport_rect().size
	var css: = vs / k
	var ins: = UiTheme.p_ins_span(vp, css.y - 300.0, css.y)
	var left: = maxf(8.0, ins.position.x)
	var bottom: = maxf(10.0, ins.size.y + 8.0)
	_w = minf(css.x * 0.78, 460.0)
	var full: = clampf(css.y - bottom - 96.0, 150.0, 280.0)
	var h: = full
	var y: = css.y - bottom - h
	var kbc: = _kb / k
	if kbc > 0.5:
		var b2: = maxf(8.0, ins.size.y) + kbc
		h = clampf(css.y - b2 - 6.0, 96.0, full)
		y = css.y - b2 - h
	_h = h
	_w = p40_fit_w(left, y, h)
	_win = Rect2(left * k, y * k, _w * k, h * k)
	panel.position = _win.position
	panel.size = _win.size
	over.size = _win.size
	hist.position = Vector2(TAB_W * k, PAD_T * k)
	hist.size = Vector2((_w - TAB_W) * k, (h - COMPOSE_H - PAD_T - PAD_B) * k)

	var cy: = h - COMPOSE_H + (COMPOSE_H - INPUT_H) * 0.5
	var x: = TAB_W + 8.0
	var pm: = tab == "pm"
	to_edit.visible = pm
	if pm:
		_place(to_edit, Rect2(x, cy, TO_W, INPUT_H))
		_r_chip = Rect2()
		x += TO_W + 6.0
	else:
		_r_chip = Rect2(x, cy, CHIP_W, INPUT_H)
		x += CHIP_W + 6.0
	_r_send = Rect2(_w - 8.0 - SEND_W, cy, SEND_W, INPUT_H)
	_place(input, Rect2(x, cy, _r_send.position.x - 6.0 - x, INPUT_H))
	_r_close = Rect2(_w - 6.0 - CLOSE_S, 6.0, CLOSE_S, CLOSE_S)
	_p409_sync()
	_update_placeholder()

	_fs = maxi(6, int(round(FS * k)))
	_fs_t = maxi(6, int(round(FS_TIME * k)))
	_lh = LH * k
	var f: = UiTheme.font(400)
	_base = (_lh - (f.get_ascent(_fs) + f.get_descent(_fs))) * 0.5 + f.get_ascent(_fs)
	_base_t = (_lh - (f.get_ascent(_fs_t) + f.get_descent(_fs_t))) * 0.5 + f.get_ascent(_fs_t)
	var lw: = hist.size.x - (PAD_L + PAD_R) * k
	if absf(lw - _lay_w) > 0.5:
		_lay_w = lw
		_rebuild_view()
	else:
		_scroll = clampf(_scroll, 0.0, _max_scroll())

func _place(e: LineEdit, r: Rect2) -> void :
	e.position = r.position * k
	e.size = r.size * k
	var fs: = int(round(FS_INPUT * k))
	e.add_theme_font_override("font", UiTheme.font(400))
	e.add_theme_font_size_override("font_size", fs)
	e.add_theme_color_override("font_color", UiTheme.TEXT)
	e.add_theme_color_override("font_placeholder_color", UiTheme.TEXT_OFF)
	e.add_theme_color_override("caret_color", UiTheme.TEXT)
	e.add_theme_color_override("selection_color", Color(1, 1, 1, 0.25))
	e.add_theme_constant_override("caret_width", maxi(1, int(round(1.2 * k))))
	for st in ["normal", "read_only"]:
		e.add_theme_stylebox_override(st, _edit_box(UiTheme.LINE_SOFT))
	e.add_theme_stylebox_override("focus", _edit_box(UiTheme.LINE, false))

func _edit_box(border: Color, fill: = true) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.draw_center = fill
	sb.bg_color = Color(0.03, 0.04, 0.055, 0.92)
	sb.border_color = border
	sb.set_border_width_all(maxi(1, int(round(1.0 * k))))
	sb.set_corner_radius_all(int(round(8.0 * k)))
	sb.anti_aliasing = true
	sb.content_margin_left = 9.0 * k
	sb.content_margin_right = 9.0 * k
	sb.content_margin_top = 2.0 * k
	sb.content_margin_bottom = 2.0 * k
	return sb

func _tab_h() -> float:
	var n: = TABS.size()
	return clampf((_h - 2.0 * TAB_PAD - (n - 1) * TAB_GAP) / n, 18.0, TAB_H)

func _tab_rect(i: int) -> Rect2:
	var th: = _tab_h()
	return Rect2(6.0, TAB_PAD + i * (th + TAB_GAP), TAB_W - 12.0, th)

func _view_h() -> float:
	return hist.size.y

func _max_scroll() -> float:
	return maxf(0.0, _content_h - LGAP * k - _view_h())

func _scroll_bottom() -> void :
	_scroll = _max_scroll()
	_stick = true
	_new_below = false
	hist.queue_redraw()
	_redraw_chrome()

func _rebuild_view() -> void :
	_view.clear()
	var src: Array = _system if tab == "system" else _social
	for m in src:
		if _matches(m):
			_view.append(m)
	_recompute_tops()

func _recompute_tops() -> void :
	_tops.resize(_view.size())
	var y: = 0.0
	for i in _view.size():
		var m: Dictionary = _view[i]
		if float(m.lw) != _lay_w:
			_layout(m)
		_tops[i] = y
		y += float(m.h) + LGAP * k
	_content_h = y
	_scroll = clampf(_scroll, 0.0, _max_scroll())



func _layout(m: Dictionary) -> void :
	var maxw: = maxf(40.0, _lay_w)
	var tw: = 0.0
	m["tw"] = 0.0
	if str(m.get("time", "")) != "":
		m["tw"] = UiTheme.text_w(str(m.time), FS_TIME * k)
		tw = float(m.tw) + 8.0 * k
	var segs: Array = [["[%s]" % Fmt.label(m.ch), Fmt.color(m.ch), 700, false], [" ", TEXT_COL, 400, false]]
	var kind: = str(m.kind)
	var sys: = kind == "sys" or str(m.ch) == "system" and str(m.name) == ""
	if kind == "out":
		segs.append(["→ ", TEXT_COL, 400, false])
	elif kind == "in":
		segs.append(["← ", TEXT_COL, 400, false])
	if str(m.name) != "":
		var tc: = Fmt.tier_color(m.get("tier", ""))
		segs.append([str(m.name), tc if tc.a > 0.0 else NAME_COL, 700 if tc.a > 0.0 else 600, true])
		segs.append([": ", TEXT_COL, 400, false])
	segs.append([str(m.text), SYS_COL if sys else TEXT_COL, 400, false])
	var runs: Array = []
	var x: = 0.0
	var line: = 0
	var lim: = maxw - tw
	var nr: = Rect2()
	for seg in segs:
		var col: Color = seg[1]
		var wt: int = seg[2]
		var f: = UiTheme.font(wt)
		var x0: = x
		var l0: = line
		var words: PackedStringArray = str(seg[0]).split(" ")
		for wi in words.size():
			if wi > 0:
				var sw: = f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, _fs).x
				if x > 0.0:
					if x + sw > lim:
						line += 1
						x = 0.0
						lim = maxw
					else:
						_push(runs, x, line, " ", col, wt)
						x += sw
			var word: String = words[wi]
			if word == "":
				continue
			var ww: = f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs).x
			if x + ww <= lim:
				_push(runs, x, line, word, col, wt)
				x += ww
				continue
			if x > 0.0 and ww <= maxw:
				line += 1
				x = 0.0
				lim = maxw
				_push(runs, x, line, word, col, wt)
				x += ww
				continue
			var rest: = word
			while rest != "":
				var n: = _fit(f, rest, lim - x)
				if n == 0:
					if x > 0.0:
						line += 1
						x = 0.0
						lim = maxw
						continue
					n = 1
				var part: = rest.substr(0, n)
				_push(runs, x, line, part, col, wt)
				x += f.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs).x
				rest = rest.substr(n)
				if rest != "":
					line += 1
					x = 0.0
					lim = maxw
		if seg[3]:
			nr = Rect2(x0 if line == l0 else 0.0, l0 * _lh, (x - x0) if line == l0 else maxw, _lh * (line - l0 + 1))
	m["runs"] = runs
	m["h"] = (line + 1) * _lh
	m["lw"] = _lay_w
	m["nr"] = nr

func _push(runs: Array, x: float, line: int, s: String, col: Color, wt: int) -> void :
	if not runs.is_empty():
		var last: Array = runs[-1]
		if int(last[5]) == line and last[3] == col and int(last[4]) == wt:
			last[2] = str(last[2]) + s
			return
	runs.append([x, line * _lh, s, col, wt, line])

func _fit(f: Font, s: String, avail: float) -> int:
	var lo: = 0
	var hi: = s.length()
	while lo < hi:
		var mid: = (lo + hi + 1) >> 1
		if f.get_string_size(s.substr(0, mid), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs).x <= avail:
			lo = mid
		else:
			hi = mid - 1
	return lo


func _redraw() -> void :
	_redraw_chrome()
	hist.queue_redraw()

func _redraw_chrome() -> void :
	panel.queue_redraw()
	over.queue_redraw()

func _cr(r: Rect2) -> Rect2:
	return Rect2(r.position * k, r.size * k)

func _draw_panel() -> void :
	var W: = _w * k
	var H: = _h * k
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(panel, Rect2(0, 0, W, H), k):
		UiTheme.rrect(panel, Rect2(0, 0, W, H), 10.0 * k, BG_PANEL, UiTheme.LINE_SOFT, 1.0)

	var sb: = StyleBoxFlat.new()
	sb.bg_color = BG_TABS
	sb.corner_radius_top_left = int(round(10.0 * k))
	sb.corner_radius_bottom_left = int(round(10.0 * k))
	sb.anti_aliasing = true
	sb.draw(panel.get_canvas_item(), Rect2(1, 1, TAB_W * k - 1, H - 2))
	panel.draw_line(Vector2(TAB_W * k, 0), Vector2(TAB_W * k, H), UiTheme.LINE_SOFT, 1.0)
	var fs_tab: = FS_TAB * k
	for i in TABS.size():
		var id: String = TABS[i]
		var r: = _cr(_tab_rect(i))
		var on: = id == tab
		var pressed: = _down == "tab:" + id
		if on or pressed:
			if not _p169_tab(r, on, pressed):
				UiTheme.rrect(panel, r, 6.0 * k, Color(1, 1, 1, 0.13 if on else 0.07), UiTheme.LINE if on else Color(0, 0, 0, 0), 1.0)
		if id != "all":
			var bh: = r.size.y * 0.46
			panel.draw_rect(Rect2(r.position.x + 5.0 * k, r.get_center().y - bh * 0.5, maxf(2.0, 2.5 * k), bh), Fmt.color(id))
		UiTheme.text(panel, Vector2(r.position.x + 3.0 * k, UiTheme.baseline(r.position.y, r.size.y, fs_tab)), Fmt.label(id), 
			fs_tab, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700 if on else 500, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 3.0 * k)
		if id == "pm" and _unread_pm > 0:
			var c: = Vector2(r.end.x - 4.0 * k, r.position.y + 4.0 * k)
			var s: = str(mini(_unread_pm, 99))
			var br: = 7.0 * k
			panel.draw_circle(c, br, Fmt.color("pm"))
			UiTheme.text(panel, Vector2(c.x - br, c.y + 3.3 * k), s, 9.0 * k, Color(0.05, 0.05, 0.08), 700, HORIZONTAL_ALIGNMENT_CENTER, br * 2.0)

	var cy: = H - COMPOSE_H * k
	var crect: = Rect2(TAB_W * k, cy, W - TAB_W * k, COMPOSE_H * k)
	var sb2: = StyleBoxFlat.new()
	sb2.bg_color = BG_COMPOSE
	sb2.corner_radius_bottom_right = int(round(10.0 * k))
	sb2.anti_aliasing = true
	sb2.draw(panel.get_canvas_item(), crect.grow_side(SIDE_RIGHT, -1).grow_side(SIDE_BOTTOM, -1))
	panel.draw_line(Vector2(TAB_W * k, cy), Vector2(W, cy), UiTheme.LINE_SOFT, 1.0)
	if tab != "pm":
		var r: = _cr(_r_chip)
		var col: = Fmt.color(say)
		if _p169_btn(r, "", _down == "chip"):
			UiTheme.text(panel, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 12.0 * k)), Fmt.label(say), 12.0 * k, col, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)
		else:
			UiTheme.rrect(panel, r, 8.0 * k, Color(1, 1, 1, 0.12 if _down == "chip" else 0.05), Color(col, 0.7), 1.0)
			UiTheme.text(panel, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 12.0 * k)), Fmt.label(say), 12.0 * k, col, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var rs: = _cr(_r_send)
	if not _p169_btn(rs, "Send", _down == "send"):
		UiTheme.rrect(panel, rs, 8.0 * k, Color(1, 1, 1, 0.24 if _down == "send" else 0.12), UiTheme.LINE, 1.0)
		UiTheme.text(panel, Vector2(rs.position.x, UiTheme.baseline(rs.position.y, rs.size.y, 13.0 * k)), "Send", 13.0 * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, rs.size.x)


func _draw_over() -> void :
	var W: = _w * k

	var rc: = _cr(_r_close)
	var cs: = minf(rc.size.x, rc.size.y) * 0.62
	if not load("res://scripts/ui/orig_skin.gd").art_button(over, Rect2(rc.get_center() - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), "common/com_windowclose", _down == "close"):
		UiTheme.rrect(over, rc, 8.0 * k, Color(1, 1, 1, 0.18) if _down == "close" else Color(0, 0, 0, 0.35))
		var cc: = rc.get_center()
		var e: = 5.5 * k
		over.draw_line(cc + Vector2( - e, - e), cc + Vector2(e, e), UiTheme.TEXT, maxf(1.0, 1.6 * k), true)
		over.draw_line(cc + Vector2( - e, e), cc + Vector2(e, - e), UiTheme.TEXT, maxf(1.0, 1.6 * k), true)
	if _P409_OSK.p409_debug:
		_P409_OSK.dash_rect(over, _cr(_p409_close_css()), k)

	var vh: = _view_h()
	if _content_h - LGAP * k > vh + 1.0:
		var track_y: = PAD_T * k
		var th: = maxf(18.0 * k, vh * vh / (_content_h - LGAP * k))
		var ty: = track_y + (vh - th) * (_scroll / maxf(1.0, _max_scroll()))
		var tx: = W - 4.0 * k
		UiTheme.rrect(over, Rect2(tx, ty, 2.5 * k, th), 1.25 * k, Color(1, 1, 1, 0.28))

	_r_new = Rect2()
	if _new_below:
		var label: = "New messages ↓"
		var pw: = UiTheme.text_w(label, 11.0 * k, 700) / k + 24.0
		var hx: = TAB_W + (_w - TAB_W - pw) * 0.5
		_r_new = Rect2(hx, _h - COMPOSE_H - 26.0, pw, 20.0)
		var rn: = _cr(_r_new)
		UiTheme.rrect(over, rn, 10.0 * k, Color(0.12, 0.13, 0.16, 0.97), UiTheme.LINE, 1.0)
		UiTheme.text(over, Vector2(rn.position.x, UiTheme.baseline(rn.position.y, rn.size.y, 11.0 * k)), label, 11.0 * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, rn.size.x)

func _draw_hist() -> void :
	var vh: = hist.size.y
	if _view.is_empty():
		if tab == "pm":
			UiTheme.text(hist, Vector2(0, vh * 0.5), "No whispers yet — tap a name or type one below.", 11.0 * k, UiTheme.TEXT_OFF, 400, HORIZONTAL_ALIGNMENT_CENTER, hist.size.x)
		return
	var y0: = - _scroll
	var xl: = PAD_L * k
	var xr: = hist.size.x - PAD_R * k
	var f4: = UiTheme.font(400)
	var i: = maxi(0, _tops.bsearch(_scroll, true) - 1)
	while i < _view.size():
		var top: = y0 + _tops[i]
		if top > vh:
			break
		var m: Dictionary = _view[i]
		if top + float(m.h) >= 0.0:
			for r in m.runs:
				hist.draw_string(UiTheme.font(int(r[4])), Vector2(xl + float(r[0]), top + float(r[1]) + _base), str(r[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs, r[3])
			var tm: = str(m.get("time", ""))
			if tm != "":
				hist.draw_string(f4, Vector2(xr - float(m.tw), top + _base_t), tm, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs_t, TIME_COL)
		i += 1


func _input(ev: InputEvent) -> void :
	if not visible:
		return

	if ev is InputEventScreenTouch and ev.pressed and not _win.has_point(ev.position) and not (OS.has_feature("cloud") and load("res://scripts/ui/cloud_keyboard.gd").covers(ev.position)):
		if input.has_focus() or to_edit.has_focus():
			input.release_focus()
			to_edit.release_focus()
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		if input.has_focus() or to_edit.has_focus():
			input.release_focus()
			to_edit.release_focus()
		else:
			close()
		get_viewport().set_input_as_handled()

func _hit(p: Vector2) -> String:

	if _p409_close_css().has_point(p):
		return "close"
	if _r_new.size.x > 0.0 and _r_new.has_point(p):
		return "new"
	for i in TABS.size():
		if _tab_rect(i).grow_individual(0, TAB_GAP * 0.5, 0, TAB_GAP * 0.5).has_point(p):
			return "tab:" + str(TABS[i])
	if _r_chip.size.x > 0.0 and _r_chip.grow(3.0).has_point(p):
		return "chip"
	if _r_send.grow(3.0).has_point(p):
		return "send"
	if p.x >= TAB_W and p.y < _h - COMPOSE_H:
		return "hist"
	return "none"

func _panel_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_scroll_to(_scroll + (-3.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 3.0) * _lh)
		panel.accept_event()
		return
	if ev is InputEventMouse:
		panel.accept_event()
		return
	if ev is InputEventScreenTouch:
		panel.accept_event()
		var p: Vector2 = ev.position / k
		if ev.pressed:

			if not _press.is_empty() and int(_press.idx) != ev.index and Time.get_ticks_msec() - int(_press.get("t", 0)) < 1500:
				return
			var h: = _hit(p)
			_press = {"idx": ev.index, "pos": p, "hit": h, "mode": "tap", "scroll0": _scroll, "t": Time.get_ticks_msec()}
			_down = h if h != "hist" else ""
			_redraw_chrome()
		elif not _press.is_empty() and int(_press.idx) == ev.index:
			var pr: = _press
			_press = {}
			_down = ""
			if ev.canceled:
				pass
			elif pr.mode == "tap" and (_hit(p) == str(pr.hit) or (str(pr.hit) == "close" and _r_close.grow(16.0).has_point(p))):
				_tap(str(pr.hit), p)
			_redraw_chrome()
	elif ev is InputEventScreenDrag:
		panel.accept_event()
		if _press.is_empty() or int(_press.idx) != ev.index:
			return
		var p2: Vector2 = ev.position / k
		var d: Vector2 = p2 - _press.pos
		if _press.mode == "tap" and d.length() > 8.0:
			_press.mode = "scroll" if str(_press.hit) == "hist" else "none"
			if _down != "":
				_down = ""
				_redraw_chrome()
		if _press.mode == "scroll":
			_scroll_to(float(_press.scroll0) - d.y * k)

func _scroll_to(v: float) -> void :
	var mx: = _max_scroll()
	_scroll = clampf(v, 0.0, mx)
	_stick = _scroll >= mx - 40.0 * k
	if _stick:
		_new_below = false
	hist.queue_redraw()
	_redraw_chrome()

func _tap(id: String, p: Vector2) -> void :
	if id == "close":
		close()
	elif id == "new":
		_scroll_bottom()
	elif id == "chip":
		_cycle_say()
	elif id == "send":
		_submit()
	elif id.begins_with("tab:"):
		_set_tab(id.substr(4))
	elif id == "hist":
		_tap_line(Vector2((p.x - TAB_W - PAD_L) * k, p.y * k - PAD_T * k + _scroll))


func _tap_line(cp: Vector2) -> void :
	var i: = maxi(0, _tops.bsearch(cp.y, true) - 1)
	for j in range(i, mini(i + 2, _view.size())):
		var m: Dictionary = _view[j]
		var nr: Rect2 = m.get("nr", Rect2())
		if str(m.name) == "" or str(m.ch) == "system" or nr.size.x <= 0.0:
			continue
		if nr.grow(4.0 * k).has_point(cp - Vector2(0, _tops[j])):
			var me: = str(main.hud.cname) if main and main.get("hud") and main.hud.get("cname") != null else ""
			if str(m.name) == me:
				return
			to_edit.text = str(m.name)
			_set_tab("pm")
			_edit(input)
			return


func _p20zs_winners_test() -> void :
	if not Net.is_dev():
		return
	var top: = [{"rank": 1, "name": "DragonSlayer1234"}, {"rank": 2, "name": "ShadowNinjaXX777"}, 
		{"rank": 3, "name": "IceQueenOfHotan1"}, {"rank": 4, "name": "KarraHunterSupra"}]
	Net.frame.emit("notice.broadcast", {"id": "test%d" % Time.get_ticks_msec(), "kind": "arena_winners", "from": "Arena", "display": "banner", 
		"ttlMs": 8000, "top": top, "text": "Winner Arena TOP RANK 1-DragonSlayer1234 2-ShadowNinjaXX777 3-IceQueenOfHotan1 4-KarraHunterSupra"})




var p33_last: = ""

func p33_chat_cooldown(d: Dictionary) -> void :
	var p = d.get("params")
	var secs: = int(ceil(float(p.get("secondsLeft", 0)))) if p is Dictionary and p.get("secondsLeft") != null else 0
	var txt: = "Wait %d s" % secs if secs > 0 else "Wait a moment"
	_add({"ch": "system", "name": "", "text": txt, "time": _hhmm(), "kind": "sys"}, "b")
	if main != null and main.get("hud") != null and main.hud.get("chat_lines") is Array:
		main.hud.chat_lines.append(["system", txt])
		main.hud.queue_redraw()
	if p33_last != "" and input != null and input.text.strip_edges() == "":
		input.text = p33_last
		input.caret_column = input.text.length()
	p33_last = ""


func p40_fit_w(left: float, y: float, h: float) -> float:
	var hud = main.get("hud") if main != null else null
	if hud == null or not hud.has_method("p40_controls_left"):
		return _w
	var lim: float = hud.p40_controls_left(y * k, (y + h) * k)
	if lim == INF:
		return _w
	var room: = lim / k - 8.0 - left
	return clampf(room, minf(_w, 220.0), _w)




const P68_KEEP: = 150
var p68_log: Array = []

func p68_note(m: Dictionary, store: String) -> void :
	var c: = {"store": store}
	for f in ["ch", "name", "text", "time", "kind", "tier", "inline"]:
		if m.has(f):
			c[f] = m[f]
	p68_log.append(c)
	if p68_log.size() > P68_KEEP:
		p68_log.pop_front()

func p68_restore() -> void :
	if not Net.has_meta("p68_chat"):
		return
	var keep = Net.get_meta("p68_chat")
	Net.remove_meta("p68_chat")
	if not (keep is Array):
		return
	for c in keep:
		if c is Dictionary:
			var m: Dictionary = (c as Dictionary).duplicate()
			var st: = str(m.get("store", "s"))
			m.erase("store")
			_add(m, st)


func _p169_btn(r: Rect2, label: String, down: bool) -> bool:
	return load("res://scripts/ui/orig_skin.gd").button(panel, r, label, "press" if down else "", 13.0 * k)

func _p169_tab(r: Rect2, on: bool, down: bool) -> bool:
	var OSk = load("res://scripts/ui/orig_skin.gd")
	var t: Texture2D = OSk.tex("common/com_short_tab_on" if on else "common/com_short_tab_off")
	return t != null and OSk.nine(panel, r, t, Rect2(8, 6, 8, 6), r.size.y / 24.0, Color(1.15, 1.15, 1.15) if down else Color.WHITE)







const _P409_OSK: = preload("res://scripts/ui/orig_skin.gd")
var _p409_catch: Control = null

func _p409_close_css() -> Rect2:
	var cs: = minf(_r_close.size.x, _r_close.size.y) * 0.62
	var tap: Rect2 = _P409_OSK.close_tap(Rect2(_r_close.get_center() - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), 1.0)
	return _r_close.grow(8.0).merge(tap)

func _p409_sync() -> void :
	if panel == null:
		return
	if _p409_catch == null:
		_p409_catch = Control.new()
		_p409_catch.mouse_filter = Control.MOUSE_FILTER_STOP
		_p409_catch.gui_input.connect( func(ev: InputEvent): _panel_input(ev.xformed_by(Transform2D(0.0, _p409_catch.position))))
		panel.add_child(_p409_catch)
	_p409_catch.position = _p409_close_css().position * k
	_p409_catch.size = _p409_close_css().size * k

func _p409_covers(pos: Vector2) -> bool:
	return _p409_catch != null and _p409_catch.get_global_rect().has_point(pos)


func p_phc_block() -> bool:
	var h = main.get("hud") if main != null else null
	return h != null and not bool(h.get("chat_visible"))




const P_ND_LINE_MS: = 5000

func p_nd_line(text: String) -> String:
	var k2: String = load("res://scripts/ui/orig_notice.gd").p_nd_key(text)
	return "nd|" + (k2 if k2 != "" else text)
