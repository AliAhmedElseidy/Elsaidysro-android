extends "res://scripts/ui/party_kit.gd"













const CATS: = [["gameplay", "Gameplay"], ["graphics", "Graphics"], ["ui", "Interface"], ["connection", "Connection"], ["other", "Other"]]
const SEVS: = [["low", "Low"], ["medium", "Medium"], ["high", "High"], ["critical", "Critical"]]
const FREQS: = [["once", "Once"], ["sometimes", "Sometimes"], ["always", "Always"]]
const SHOT_MAX: = 700 * 1024
const FEAT_TITLE_MIN: = 8
const FEAT_DESC_MIN: = 100

static var _cool_until: = {"bug": 0, "feat": 0}

var tab: = "bug"
var cat: = "gameplay"
var sev: = "medium"
var freq: = "sometimes"
var attach: = true
var status: = ""
var status_ok: = false
var busy: = false
var shot_url: = ""
var shot_kb: = 0

var e_subject: LineEdit
var e_title: LineEdit
var e_desc: TextEdit
var f_title: LineEdit
var f_desc: TextEdit

func _ready() -> void :
	super._ready()
	modal = true
	e_subject = make_edit(40, "What is it about? (skill, NPC, item, place...)")
	e_title = make_edit(200, "Short title")
	f_title = make_edit(200, "Title (at least 8 characters)")
	e_desc = _make_text("What happened, and how can we see it again?")
	f_desc = _make_text("Describe the idea: what, where, why (at least 100 characters)")
	for le in [f_title, e_title, e_subject]:
		le.text_changed.connect( func(_t): redraw())

func covers(_pos: Vector2) -> bool:
	return visible

func open(_arg = null) -> void :
	if visible:
		return
	_capture()
	var m = main_node()
	if m != null and m.get("hud") != null:
		m.hud.joy_vec = Vector2.ZERO
	status = ""
	visible = true
	_relayout()
	_want_tick(_cool_left() > 0, 1.0)

func close() -> void :
	if not visible:
		return
	release_edits()
	visible = false
	for e in _edits:
		e.visible = false
	_want_tick(false)
	closed.emit()

func _size() -> Vector2:
	return Vector2(minf(640.0, _css.x - 8.0), minf(344.0, _css.y - 8.0))

func _layout() -> void :
	var bug: = tab == "bug"
	for e in [e_subject, e_title, e_desc]:
		e.visible = bug
	for e in [f_title, f_desc]:
		e.visible = not bug
	if bug:
		place_edit(e_subject, Rect2(16, 176, (W - 40) * 0.4, 32))
		place_edit(e_title, Rect2(24 + (W - 40) * 0.4, 176, (W - 40) * 0.6, 32))
		_place_text(e_desc, Rect2(16, 214, W - 32, H - 214 - 52))
	else:
		place_edit(f_title, Rect2(16, 88, W - 32, 32))
		_place_text(f_desc, Rect2(16, 128, W - 32, H - 128 - 52))

func _draw_window() -> void :
	chrome("Report a Bug")
	tabs(Rect2(16, 40, 320, 30), [["bug", "Bug report"], ["feat", "Feature request"]], tab, 12.0)
	var y: = 80.0
	if tab == "bug":
		_chips(y, "Category", CATS, cat, "cat")
		_chips(y + 32, "Severity", SEVS, sev, "sev")
		_chips(y + 64, "Frequency", FREQS, freq, "freq")
		check(Rect2(16, H - 42, 250, 30), "attach", "Attach screenshot" + ((" (%d KB)" % shot_kb) if shot_url != "" else " (none)"), attach and shot_url != "", 12.0)
	else:
		txt(Vector2(16, UiTheme.baseline(y - 2.0, 10.0, 11.0)), "Tell us what you would like to see in the game.", 11.0, UiTheme.TEXT_DIM)
		var n: = f_desc.text.strip_edges().length()
		txt(Vector2(16, UiTheme.baseline(H - 42, 30, 11.0)), "%d / %d characters" % [n, FEAT_DESC_MIN], 11.0, UiTheme.TEXT if n >= FEAT_DESC_MIN else UiTheme.TEXT_DIM)
	var left: = _cool_left()
	var br: = Rect2(W - 16 - 150, H - 44, 150, 34)
	var label: = "Sending…" if busy else (("Wait %d s" % left) if left > 0 else "Send")
	button(br, "send", label, "primary", busy or left > 0, 13.0)
	if status != "":
		var sx: = 280.0 if tab == "bug" else 200.0
		txt(Vector2(sx, UiTheme.baseline(H - 44, 34, 12.0)), fit(status, 12.0, 700, br.position.x - sx - 8.0), 12.0, UiTheme.TEXT if status_ok else Color8(255, 150, 140), 700)

func _chips(y: float, label: String, items: Array, cur: String, key: String) -> void :
	txt(Vector2(16, UiTheme.baseline(y, 28, 11.0)), label, 11.0, UiTheme.TEXT_DIM, 700)
	var x: = 100.0
	for it in items:
		var w: = tw(str(it[1]), 12.0, 700) + 26.0
		var r: = Rect2(x, y, w, 28)
		var on: = str(it[0]) == cur
		box(r, 5.0, Color(1, 1, 1, 0.18) if on else Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.8) if on else Color(1, 1, 1, 0.22))
		txt(Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 12.0)), str(it[1]), 12.0, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700 if on else 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		hit_add(r, "%s:%s" % [key, str(it[0])])
		x += w + 6.0

func _on_tap(id: String) -> void :
	if id == "close":
		close()
		return
	if id.begins_with("tab:"):
		tab = id.substr(4)
		status = ""
		release_edits()
		_relayout()
		return
	if id == "attach":
		attach = not attach
	elif id.begins_with("cat:"):
		cat = id.substr(4)
	elif id.begins_with("sev:"):
		sev = id.substr(4)
	elif id.begins_with("freq:"):
		freq = id.substr(5)
	elif id == "send":
		_submit()
	redraw()

func _on_tick() -> void :
	if _cool_left() <= 0:
		_want_tick(false)
	redraw()

func _cool_left() -> int:
	return maxi(0, int(ceil((int(_cool_until.get(tab, 0)) - Time.get_ticks_msec()) / 1000.0)))

func _can_send() -> bool:
	if tab == "bug":
		return e_title.text.strip_edges() != "" and e_desc.text.strip_edges() != ""
	return f_title.text.strip_edges().length() >= FEAT_TITLE_MIN and f_desc.text.strip_edges().length() >= FEAT_DESC_MIN


func _submit() -> void :
	if busy or _cool_left() > 0:
		return
	if not _can_send():
		status_ok = false
		status = "Please fill in the title and the description." if tab == "bug" else "Please describe in more detail."
		redraw()
		return
	release_edits()
	busy = true
	status = ""
	redraw()
	var which: = tab
	var net: = get_node_or_null("/root/Net")
	var r: Dictionary = {}
	if which == "bug":
		r = await net.api(HTTPClient.METHOD_POST, "/api/v1/bug-reports", _bug_body())
	else:
		r = await net.api(HTTPClient.METHOD_POST, "/api/v1/feature-requests", 
			{"title": f_title.text.strip_edges(), "description": f_desc.text.strip_edges(), "clientVersion": _version()})
	busy = false
	var code: = int(r.get("code", 0))
	var b = r.get("body")
	if code == 200 and b is Dictionary and str(b.get("ref", "")) != "":
		status_ok = true
		status = "Sent. Ref: %s" % str(b.ref)
		_cool_until[which] = Time.get_ticks_msec() + int(b.get("cooldownSec", 60)) * 1000
		_want_tick(true, 1.0)
		if which == "bug":
			e_title.text = "";e_desc.text = "";e_subject.text = ""
		else:
			f_title.text = "";f_desc.text = ""
	elif b is Dictionary and str(b.get("error", "")) == "request_low_effort":
		status_ok = false
		status = "Please describe in more detail."
	else:
		status_ok = false
		status = "Could not send (%s). Try again." % (str(b.get("error", code)) if b is Dictionary else str(code))
	print("JOBSRO bugreport %s -> %d %s" % [which, code, JSON.stringify(b).left(120)])
	redraw()

func _bug_body() -> Dictionary:
	var m = main_node()
	var body: = {"category": cat, "subject": e_subject.text.strip_edges().left(40), "severity": sev, "frequency": freq, 
		"title": e_title.text.strip_edges().left(200), "description": e_desc.text.strip_edges(), "clientVersion": _version(), 
		"context": _context()}
	if m != null:
		var si = m.get("self_info")
		if si is Dictionary and si.get("charId") != null:
			body.characterId = si.charId
		body.zoneId = str(m.get("zone_id"))
		if m.get("self_ent") != null:
			body.pos = {"x": snappedf(m.self_ent.bx, 0.1), "z": snappedf(m.self_ent.bz, 0.1)}
	if attach and shot_url != "":
		body.screenshot = shot_url
	return body

func _context() -> Dictionary:
	var net: = get_node_or_null("/root/Net")
	return {"channel": int(net.get("channel")) if net != null else 0, "fps": int(Engine.get_frames_per_second()), 
		"device": "%s · %s" % [OS.get_model_name(), OS.get_name()], 
		"renderer": "%s · %s" % [RenderingServer.get_video_adapter_name(), str(ProjectSettings.get_setting("rendering/renderer/rendering_method"))], 
		"lines": _last_lines(20)}

func _last_lines(n: int) -> Array:
	var cw = root.windows.get("chat") if root != null and root.get("windows") is Dictionary else null
	if cw == null:
		return []
	var all: Array = []
	for store in ["_social", "_system"]:
		var a = cw.get(store)
		if a is Array:
			all.append_array(a)
	all.sort_custom( func(x, y): return float(x.get("time", 0)) < float(y.get("time", 0)))
	var out: Array = []
	for l in all.slice(maxi(0, all.size() - n)):
		out.append(("[%s] %s: %s" % [str(l.get("ch", "")), str(l.get("name", "")), str(l.get("text", ""))]).left(300))
	return out

func _version() -> String:
	return str(Engine.get_meta(&"jobsro_version", "unknown"))


func _capture() -> void :
	shot_url = ""
	shot_kb = 0
	var img: = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	var w: = img.get_width()
	if w > 1600:
		img.resize(1600, int(img.get_height() * 1600.0 / w), Image.INTERPOLATE_BILINEAR)
	for q in [0.72, 0.6, 0.5, 0.4]:
		for tries in 3:
			var buf: = img.save_jpg_to_buffer(q)
			var url: = "data:image/jpeg;base64," + Marshalls.raw_to_base64(buf)
			if url.length() <= SHOT_MAX:
				shot_url = url
				shot_kb = int(url.length() / 1024)
				return
			img.resize(int(img.get_width() * 0.8), int(img.get_height() * 0.8), Image.INTERPOLATE_BILINEAR)


func _make_text(ph: String) -> TextEdit:
	var e: = TextEdit.new()
	e.placeholder_text = ph
	e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	e.virtual_keyboard_enabled = true
	e.mouse_filter = Control.MOUSE_FILTER_STOP
	e.focus_entered.connect( func():
		_relayout.call_deferred()
		set_process(true))
	e.focus_exited.connect( func(): _relayout.call_deferred())
	e.text_changed.connect(redraw)
	e.visible = false
	add_child(e)
	_edits.append(e)
	return e

func _place_text(e: TextEdit, r: Rect2, fs: = 13.0) -> void :
	e.position = _win.position + r.position * k
	e.size = r.size * k
	e.add_theme_font_override("font", UiTheme.font(400))
	e.add_theme_font_size_override("font_size", int(round(fs * k)))
	e.add_theme_color_override("font_color", UiTheme.TEXT)
	e.add_theme_color_override("font_placeholder_color", UiTheme.TEXT_OFF)
	e.add_theme_color_override("caret_color", UiTheme.TEXT)
	e.add_theme_color_override("selection_color", Color(1, 1, 1, 0.25))
	for st in ["normal", "read_only"]:
		e.add_theme_stylebox_override(st, _edit_box(UiTheme.LINE_SOFT, true))
	e.add_theme_stylebox_override("focus", _edit_box(UiTheme.LINE, false))



var _press_win: = Vector2.ZERO

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_press_win = _win.position
		elif _press_win != _win.position:
			var e2: InputEventScreenTouch = ev.duplicate()
			e2.position += _win.position - _press_win
			super._gui_input(e2)
			return
	super._gui_input(ev)
