extends Control







signal closed

const OSk: = preload("res://scripts/ui/orig_skin.gd")
const W: = 330.0
const SHIELD: = Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.5)
const JOBS: = [["trader", "Trader", "tw/tw_job_merchant", "Carries goods to trade"], ["hunter", "Hunter", "tw/tw_job_hunter", "Protects the trade caravan"], 
	["thief", "Thief", "tw/tw_job_thief", "Attacks the trade caravan"]]

var root = null
var k: = 2.0
var _win: = Rect2()
var _h: = 260.0
var _down: = ""
var _hits: Array = []
var _pick: = ""
var _name: LineEdit = null
var _hooked: = false
var _sent_at: = 0.0
var _ps: = 1.0
const PICK_ART: = "res://assets/ui/job/"
var _art: = {}

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	get_viewport().size_changed.connect(_relayout)
	_name = LineEdit.new()
	_name.placeholder_text = "Job name"
	_name.max_length = 12
	_name.virtual_keyboard_enabled = true
	_name.visible = false
	_name.text_changed.connect( func(_t): queue_redraw())
	_name.focus_entered.connect( func(): _relayout.call_deferred())
	_name.focus_exited.connect( func(): _relayout.call_deferred())
	add_child(_name)

func _jc():
	var c = load("res://scripts/jobs/job_client.gd").instance
	if c != null and not _hooked:
		_hooked = true
		c.changed.connect( func(w): if visible and w == "job": _relayout())
	return c


func open(_arg = null) -> void :
	if visible:
		return
	visible = true
	_pick = ""
	_name.text = ""
	p_err = ""
	p_hook_err()
	var jc0 = _jc()
	if jc0 != null:
		jc0.refresh_job()
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_name.visible = false
	_name.release_focus()
	_down = ""
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["chat"]

func _has_point(_pt: Vector2) -> bool:
	return visible

func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var jc = _jc()
	var has: bool = jc != null and jc.has_job()
	_h = 276.0 if has else 284.0
	var css: = get_viewport_rect().size / k
	var ww: = W
	if not has:
		_ps = minf(1.0, (css.y - 12.0) / 468.0)
		ww = 392.0 * _ps
		_h = 468.0 * _ps
	var top: = maxf(6.0, (css.y - _h) * 0.5)
	if _name.has_focus():
		top = 6.0
	_win = Rect2(roundf((css.x - ww) * 0.5) * k, roundf(top) * k, ww * k, _h * k)
	_name.visible = not has
	if not has:
		var r: = _pr(Rect2(60.0, 314.0, 266.0, 22.0))
		_name.position = r.position
		_name.size = r.size
		_name.add_theme_font_size_override("font_size", int(maxf(11.0, 15.0 * _ps) * k))
		var sb: = StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 1)
		sb.content_margin_left = 6.0 * k
		_name.add_theme_stylebox_override("normal", sb)
		_name.add_theme_stylebox_override("focus", sb)
	queue_redraw()

func _css_rect(r: Rect2) -> Rect2:
	return Rect2(_win.position + r.position * k, r.size * k)


func _txt(p: Vector2, s: String, fs: float, col: Color, w: = 700, al: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(self, _win.position + p * k, s, fs * k, col, w, al, width * k if width > 0.0 else -1.0, true)

func _btn(id: String, r: Rect2, label: String, enabled: = true) -> void :
	var rr: = _css_rect(r)
	OSk.button(self, rr, label, "disable" if not enabled else ("press" if _down == id else ""), 12.0 * k)
	if enabled:
		_hits.append([rr, id])

func _draw() -> void :
	if not visible:
		return
	_hits = []
	p409_tap = Rect2()
	draw_rect(Rect2(Vector2.ZERO, size), SHIELD)
	var jc0 = _jc()
	if not (jc0 != null and jc0.has_job()) and _tex("job_choice_window") != null:
		_draw_pick_orig()
		return
	var sc: = k * 0.5
	if not OSk.frame9(self, _win, "frame/mframe_wnd_", sc, "common/com_bg_tile_b"):
		draw_rect(_win, Color(0.03, 0.035, 0.045, 0.97))
	OSk.tile(self, _css_rect(Rect2(12.0, 7.0, W - 24.0, 20.0)), OSk.tex("common/com_bg_tile_d"), sc)
	UiTheme.text(self, Vector2(_win.position.x, UiTheme.baseline(_win.position.y + 5.0 * k, 24.0 * k, 12.5 * k)), "Job", 12.5 * k, 
		OSk.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, _win.size.x, true)
	var xr: = _css_rect(Rect2(W - 28.0, 8.0, 17.0, 17.0))
	OSk.art_button(self, xr, "common/com_windowclose", _down == "close")
	_hits.append([xr, "close"])
	p409_set(xr)
	var jc = _jc()
	if jc != null and jc.has_job():
		_draw_job(jc)
	else:
		_draw_pick()

func _draw_pick() -> void :
	var sc: = k * 0.5
	OSk.frame9(self, _css_rect(Rect2(12.0, 34.0, W - 24.0, 126.0)), "frame/int_window_", sc, "", Color(0.02, 0.02, 0.025, 0.85))
	_txt(Vector2(20, 52), "Choose your job", 12.0, OSk.LABEL_TEXT)
	for i in JOBS.size():
		var j: Array = JOBS[i]
		var r: = Rect2(20.0 + i * 98.0, 60.0, 94.0, 92.0)
		var rr: = _css_rect(r)
		var on: = _pick == str(j[0])
		draw_rect(rr, Color(1, 1, 1, 0.1) if on else Color(0, 0, 0, 0.35))
		draw_rect(rr, Color(1, 1, 1, 0.85) if on else Color(1, 1, 1, 0.22), false, maxf(1.0, k * (1.5 if on else 0.75)))
		var ic: = OSk.tex(str(j[2]))
		if ic != null:
			draw_texture_rect(ic, _css_rect(Rect2(r.position.x + 31.0, 68.0, 32.0, 32.0)), false)
		_txt(Vector2(r.position.x, 120), str(j[1]), 13.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_txt(Vector2(r.position.x, 138), str(j[3]), 9.5, OSk.LABEL_TEXT, 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		_hits.append([rr, "pick:" + str(j[0])])
	_txt(Vector2(20, 172), "Job name (shown in job mode)", 10.5, OSk.LABEL_TEXT, 400)
	OSk.frame9(self, _css_rect(Rect2(16.0, 174.0, W - 32.0, 34.0)), "frame/int_window_", sc, "", Color(0, 0, 0, 0.75))
	var ok: = _pick != "" and _name_ok(_name.text)
	_btn("confirm", Rect2((W - 120.0) * 0.5, _h - 14.0 - 26.0 - 22.0, 120.0, 26.0), "Confirm", ok)
	_txt(Vector2(20, _h - 18.0), "3-12 letters or digits. Your job is level 1.", 9.5, OSk.LABEL_TEXT, 400, HORIZONTAL_ALIGNMENT_CENTER, W - 40.0)

func _draw_job(jc) -> void :
	var sc: = k * 0.5
	OSk.frame9(self, _css_rect(Rect2(12.0, 34.0, W - 24.0, 148.0)), "frame/int_window_", sc, "", Color(0.02, 0.02, 0.025, 0.85))
	var kind: String = jc.job_kind()
	var ic: = OSk.tex("tw/tw_job_%s" % ("merchant" if kind == "trader" else kind))
	if ic != null:
		draw_texture_rect(ic, _css_rect(Rect2(22.0, 44.0, 30.0, 30.0)), false)
	_txt(Vector2(60, 64), jc.job_title(), 15.0, Color.WHITE)
	var active: = bool(jc.job.get("active", false))
	_txt(Vector2(W - 120.0, 64), "Active" if active else "Inactive", 12.0, Color.WHITE if active else OSk.LABEL_TEXT, 700, HORIZONTAL_ALIGNMENT_RIGHT, 98.0)
	var rows: = [["Job name", str(jc.job.get("name", ""))], ["Job level", str(int(jc.job.get("level", 1)))], ["Suit bonus", jc.bonus_text()]]
	var y: = 92.0
	for r in rows:
		_txt(Vector2(24, y), str(r[0]), 11.5, OSk.LABEL_TEXT, 400)
		_txt(Vector2(120, y), str(r[1]), 12.0, Color.WHITE, 700)
		y += 24.0
	var note: = "Suit + bonus: channel 1 (Activity) and the Zealot event."
	if not jc.channel_ok():
		note = "Activate moves you to channel 1 (Activity)."
	_txt(Vector2(20, 172), note, 10.0, OSk.LABEL_TEXT, 400, HORIZONTAL_ALIGNMENT_CENTER, W - 40.0)
	var busy: = Time.get_ticks_msec() - _sent_at < 1500.0
	_btn("toggle", Rect2((W - 140.0) * 0.5, _h - 54.0 - 28.0, 140.0, 28.0), "Deactivate" if active else "Activate", not busy)


	var wait: float = jc.leave_wait_ms()
	var can: = wait <= 0.0 and not active
	var label: = "Leave job" if Time.get_ticks_msec() - _p141_arm > 4000.0 else "Tap again to leave"
	_btn("leave", Rect2(20.0, _h - 14.0 - 26.0, 120.0, 26.0), label, can and not busy)
	var hint: = ""
	if wait > 0.0:
		hint = "Available in %dh %02dm" % [int(wait / 3600000.0), int(fmod(wait, 3600000.0) / 60000.0)]
	elif active:
		hint = "Deactivate first"
	elif wait < 0.0:
		hint = "24 h after registration"
	_txt(Vector2(150.0, _h - 22.0), hint, 10.0, OSk.LABEL_TEXT, 400, HORIZONTAL_ALIGNMENT_LEFT, W - 170.0)


func _tex(n: String) -> Texture2D:
	if not _art.has(n):
		var pth: = PICK_ART + n + ".png"
		_art[n] = load(pth) if ResourceLoader.exists(pth) else null
	return _art[n]

func _pr(r: Rect2) -> Rect2:
	return Rect2(_win.position + r.position * _ps * k, r.size * _ps * k)

func _ptxt(p: Vector2, t: String, fs: float, col: Color, w: = 700, al: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(self, _win.position + p * _ps * k, t, fs * _ps * k, col, w, al, width * _ps * k if width > 0.0 else -1.0, true)

func _draw_pick_orig() -> void :
	draw_texture_rect(_tex("job_choice_window"), _win, false)
	UiTheme.text(self, Vector2(_win.position.x, UiTheme.baseline(_win.position.y, 24.0 * _ps * k, 14.0 * _ps * k)), "Job", 14.0 * _ps * k, 
		OSk.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, _win.size.x, true)
	var xr: = _pr(Rect2(364.0, 3.0, 20.0, 20.0))
	OSk.art_button(self, xr, "common/com_windowclose", _down == "close")
	_hits.append([xr, "close"])
	p409_set(xr)


	for by in [81.0, 181.0]:
		draw_rect(_pr(Rect2(29.0, by, 18.0, 18.0)), Color8(23, 19, 11))
	var rows: = [["trader", "Trader", "", "Carries goods between towns.", 46.0, 0.0], 
		["hunter", "Hunter", "job_hunter_icon", "Protects the trade caravan.", 110.0, 96.0], 
		["thief", "Thief", "job_teaf_icon", "Attacks the trade caravan.", 174.0, 84.0]]
	for rw in rows:
		var y0: float = rw[4]
		var row: = Rect2(20.0, y0, 344.0, 62.0)
		var on: = _pick == str(rw[0])
		if on:
			draw_rect(_pr(row), Color(1, 1, 1, 0.08))
		var cb: Texture2D = OSk.tex("common/com_checkbutton_on" if on else "common/com_checkbutton_off")
		if cb == null:
			cb = _tex("com_checkbutton_off")
		var cr: = _pr(Rect2(30.0, y0 + 23.0, 16.0, 16.0))
		if cb != null:
			draw_texture_rect(cb, cr, false)
		if str(rw[2]) != "":
			var ic: = _tex(str(rw[2]))
			if ic != null:
				var ih: float = minf(58.0, rw[5] * 0.6)
				draw_texture_rect(ic, _pr(Rect2(70.0, y0 + (62.0 - ih) * 0.5, ih * 80.0 / rw[5], ih)), false)
		else:
			var mi: Texture2D = p_trader_emblem()
			if mi != null:
				draw_texture_rect(mi, _pr(Rect2(75.0, y0 + 13.0, 36.0, 36.0)), false)
		_ptxt(Vector2(140.0, y0 + 28.0), str(rw[1]), 17.0, Color.WHITE)
		_ptxt(Vector2(140.0, y0 + 48.0), str(rw[3]), 12.5, OSk.LABEL_TEXT, 400)
		_hits.append([_pr(row), "pick:" + str(rw[0])])
	_ptxt(Vector2(28.0, 268.0), "Job name (shown in job mode)", 13.0, OSk.LABEL_TEXT, 400)
	_ptxt(Vector2(64.0, 348.0), "3-12 letters or digits. Your job starts at level 1.", 11.0, OSk.LABEL_TEXT, 400)
	if p_err != "":
		_ptxt(Vector2(20.0, 380.0), p_err, 12.0, Color8(255, 110, 100), 700, HORIZONTAL_ALIGNMENT_CENTER, 344.0)
	var ok: = _pick != "" and _name_ok(_name.text)
	var br: = _pr(Rect2(150.0, 392.0, 92.0, 32.0))
	var st: = "disable" if not ok else ("press" if _down == "confirm" else "")
	draw_texture_rect(_tex("job_button" + ("_" + st if st != "" else "")), br, false)
	UiTheme.text(self, Vector2(br.position.x, UiTheme.baseline(br.position.y, br.size.y, 13.0 * _ps * k)), "Confirm", 13.0 * _ps * k, 
		Color(1.0, 0.97, 0.79) if ok else OSk.LABEL_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, br.size.x, true)
	if ok:
		_hits.append([br, "confirm"])

static func _name_ok(s: String) -> bool:
	var t: = s.strip_edges()
	if t.length() < 3 or t.length() > 12:
		return false
	for c in t:
		if not ((c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9")):
			return false
	return true


func _hit(pos: Vector2) -> String:
	for h in _hits:
		if (h[0] as Rect2).has_point(pos):
			return str(h[1])
	if p409_tap.has_point(pos):
		return "close"
	return "panel" if _win.has_point(pos) else "backdrop"

func _gui_input(ev: InputEvent) -> void :
	if not visible:
		return
	var pressed: = false
	var released: = false
	var pos: = Vector2.ZERO
	if ev is InputEventScreenTouch:
		pos = ev.position
		pressed = ev.pressed
		released = not ev.pressed
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position
		pressed = ev.pressed
		released = not ev.pressed
	else:
		return
	accept_event()
	var h: = _hit(pos)
	if pressed:
		_down = h
		queue_redraw()
		return
	if not released:
		return
	var was: = _down
	_down = ""
	queue_redraw()
	if h != was:
		return
	var jc = _jc()
	if h == "close" or h == "backdrop":
		close()
	elif h.begins_with("pick:"):
		_pick = h.substr(5)
		p_err = ""
	elif h == "confirm" and jc != null and _pick != "" and _name_ok(_name.text):
		p_err = ""
		p_sent_pick = _pick
		jc.register(_pick, _name.text.strip_edges())
		_name.release_focus()
	elif h == "leave" and jc != null:
		if Time.get_ticks_msec() - _p141_arm > 4000.0:
			_p141_arm = Time.get_ticks_msec()
			get_tree().create_timer(4.1).timeout.connect(queue_redraw)
		else:
			_p141_arm = -100000.0
			_sent_at = Time.get_ticks_msec()
			jc.leave()
		queue_redraw()
	elif h == "toggle" and jc != null:
		_sent_at = Time.get_ticks_msec()
		jc.activate( not bool(jc.job.get("active", false)))
		close()
	elif h == "panel":
		_name.release_focus()

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

var _p141_arm: = -100000.0






var p409_tap: = Rect2()

func p409_set(xr: Rect2) -> void :
	p409_tap = OSk.close_tap(xr, k)
	if OSk.p409_debug:
		OSk.dash_rect(self, p409_tap, k)





const P_TRADER_EMBLEM: = "res://assets/ui/menu/job_trader.png"
var p_err: = ""
var p_sent_pick: = ""
var p_err_hooked: = false
var _p_emblem: Texture2D = null

func p_trader_emblem() -> Texture2D:
	if _p_emblem == null:
		_p_emblem = load(P_TRADER_EMBLEM) if ResourceLoader.exists(P_TRADER_EMBLEM) else OSk.tex("common/com_job_merchant")
	return _p_emblem

func p_hook_err() -> void :
	if p_err_hooked:
		return
	var net = get_node_or_null("/root/Net")
	if net != null and net.has_signal("frame"):
		net.frame.connect(p_on_frame)
		p_err_hooked = true

func p_on_frame(t: String, d) -> void :
	if not visible or t != "err" or not (d is Dictionary):
		return
	var key: = str(d.get("key", ""))
	if not key.begins_with("err.job."):
		return
	if key == "err.job.bad_job" and p_sent_pick == "trader":
		p_err = "Trader is only on Channel 1."
	else:
		p_err = load("res://scripts/ui/err_toast.gd").text_of(str(d.get("code", "")), key, d.get("params"))
		if p_err == "":
			p_err = "The job was refused."
	queue_redraw()
