extends Control













var root = null
var k: = 2.0
var mode: = ""
var title: = ""
var sub: = ""
var retry_pressed: = 0
var _spin: = 0.0
var _tick: Timer
var _safety: Timer
var _down: = false

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_tick = Timer.new()
	_tick.wait_time = 0.125
	_tick.timeout.connect( func(): _spin = fmod(_spin + TAU * 0.125 / 0.9, TAU);queue_redraw())
	add_child(_tick)
	_safety = Timer.new()
	_safety.one_shot = true
	_safety.wait_time = 20.0
	_safety.timeout.connect( func():
		if mode == "reconnecting":
			show_state(""))
	add_child(_safety)
	var net: = get_node_or_null("/root/Net")
	if net != null and net.has_signal("resume_state"):
		net.resume_state.connect(show_state)
	get_viewport().size_changed.connect(queue_redraw)

func covers(_pos: Vector2) -> bool:
	return visible and not _hint()

func _has_point(_p: Vector2) -> bool:
	return visible and not _hint()



func _hint() -> bool:
	if mode != "reconnecting":
		return false
	var nt: = get_node_or_null("/root/Net")
	if nt == null:
		return false
	var d: = int(nt.get("_rc_drop_ms"))
	return d > 0 and Time.get_ticks_msec() - d < int(nt.get("RC_RESUME_MS"))

func show_state(s: String) -> void :
	match s:
		"reconnecting":
			title = "Reconnecting…";sub = ""
		"restarting":
			title = "Server restarting…";sub = "You will be taken back in automatically."
		"reentering":
			title = "Server restarting…" if mode == "restarting" else "Reconnecting…"
			sub = "Taking you back in." if mode == "restarting" else ""
		"lost":
			title = "Connection lost"
			sub = "The server is taking longer than expected." if mode == "restarting" else "The server connection dropped."
		_:
			s = ""
	mode = s
	visible = s != ""
	if visible and s != "lost":
		_tick.start()
	else:
		_tick.stop()
	k = UiTheme.k(get_viewport())
	queue_redraw()

func retry_rect() -> Rect2:
	var c: = get_viewport_rect().size * 0.5
	return Rect2(c.x - 70.0 * k, c.y + 34.0 * k, 140.0 * k, 40.0 * k)

func _gui_input(ev: InputEvent) -> void :
	if not visible:
		return
	accept_event()
	var pos: = Vector2.ZERO
	var pressed: = false
	if ev is InputEventScreenTouch:
		pos = ev.position;pressed = ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position;pressed = ev.pressed
	else:
		return
	if mode != "lost" and mode != "reconnecting":
		return
	var hit: = retry_rect().has_point(pos)
	if pressed:
		_down = hit
		queue_redraw()
		return
	var was: = _down
	_down = false
	queue_redraw()
	if hit and was:
		retry_pressed += 1
		var net: = get_node_or_null("/root/Net")
		if net != null and net.has_method("retry_now"):
			net.retry_now()
		elif net != null and net.has_method("reenter_same_character"):
			net.reenter_same_character()

func _draw() -> void :
	if not visible:
		return
	var vs: = get_viewport_rect().size
	var c: = vs * 0.5
	if _hint():
		var hr: = Rect2(c.x - 70.0 * k, vs.y * 0.22, 140.0 * k, 26.0 * k)
		UiTheme.rrect(self, hr, 13.0 * k, Color(0.03, 0.035, 0.045, 0.8), Color(1, 1, 1, 0.25), maxf(1.0, 0.5 * k))
		var hc: = Vector2(hr.position.x + 16.0 * k, hr.get_center().y)
		draw_arc(hc, 6.0 * k, 0, TAU, 24, Color(1, 1, 1, 0.25), 2.0 * k, true)
		draw_arc(hc, 6.0 * k, _spin - PI * 0.5, _spin, 10, Color(1, 1, 1, 0.9), 2.0 * k, true)
		UiTheme.text(self, Vector2(hr.position.x + 28.0 * k, UiTheme.baseline(hr.position.y, hr.size.y, 12.0 * k)), "Reconnecting…", 12.0 * k, UiTheme.TEXT, 600)
		return
	if mode == "reconnecting":
		draw_rect(Rect2(Vector2.ZERO, vs), Color(6 / 255.0, 8 / 255.0, 12 / 255.0, 0.86))
	else:
		draw_rect(Rect2(Vector2.ZERO, vs), Color8(8, 7, 6))
	var ty: = c.y
	if mode != "lost":

		var sc: = Vector2(c.x, c.y - 22.0 * k)
		draw_arc(sc, 11.5 * k, 0, TAU, 40, Color(1, 1, 1, 0.25), 3.0 * k, true)
		draw_arc(sc, 11.5 * k, _spin - PI * 0.5, _spin, 16, Color(1, 1, 1, 0.9), 3.0 * k, true)
		ty = c.y + 10.0 * k
	else:
		ty = c.y - 18.0 * k
	if mode == "reconnecting":
		var nt: = get_node_or_null("/root/Net")
		if nt != null and int(nt.get("rc_attempt")) > 0:
			title = "Reconnecting… (%d)" % int(nt.rc_attempt)
			var left: = (int(nt.rc_next_ms) - Time.get_ticks_msec()) / 1000.0
			sub = ("Next try in %d s" % ceili(left)) if left > 0.0 else "Trying…"
	UiTheme.text(self, Vector2(0, ty), title, 16.0 * k, UiTheme.TEXT, 600, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if sub != "":
		UiTheme.text(self, Vector2(0, ty + 20.0 * k), sub, 12.0 * k, Color(UiTheme.TEXT, 0.75), 400, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if mode == "lost" or mode == "reconnecting":
		var r: = retry_rect()
		UiTheme.rrect(self, r, 8.0 * k, Color(1, 1, 1) if _down else Color(0.88, 0.885, 0.9), Color(1, 1, 1, 0.95), k)
		UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 14.0 * k)), "Retry", 14.0 * k, Color(0.06, 0.065, 0.075), 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
