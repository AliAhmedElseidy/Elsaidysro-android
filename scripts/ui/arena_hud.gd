extends Control




const OSkin: = preload("res://scripts/ui/orig_skin.gd")
var arena = null
var k: = 2.0
var _cancel_r: = Rect2()
var _fight_until: = 0
var _last: = -1
var _t: Timer = null

func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_t = Timer.new()
	_t.wait_time = 0.25
	_t.autostart = true
	_t.timeout.connect(_tick)
	add_child(_t)

func _tick() -> void :
	if arena == null:
		return
	var sig: = "%s|%d|%d" % [arena.state, arena.count_left(), arena.queue_secs()]
	if arena.state == "fight" and _last != -2:
		_fight_until = Time.get_ticks_msec() + 1200
		_last = -2
	elif arena.state != "fight":
		_last = 0
	if sig != str(get_meta(&"sig", "")) or Time.get_ticks_msec() < _fight_until + 300:
		set_meta(&"sig", sig)
		queue_redraw()

func _has_point(p: Vector2) -> bool:
	return visible and _cancel_r.size.x > 0.0 and _cancel_r.has_point(p)

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventScreenTouch and not ev.pressed and _cancel_r.has_point(ev.position) and arena != null:
		arena.on_button("cancel")
		accept_event()
	elif ev is InputEventMouseButton and not ev.pressed and _cancel_r.has_point(ev.position) and arena != null:
		arena.on_button("cancel")
		accept_event()

func _draw() -> void :
	_cancel_r = Rect2()
	if arena == null:
		return
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	if arena.state == "queued":
		var w: = 230.0 * k
		var h: = 30.0 * k
		var r: = Rect2((vs.x - w) * 0.5, 64.0 * k, w, h)
		if not OSkin.frame9(self, r, "frame/msgbox2_window_", k * 0.35, "common/com_bg_tile_b"):
			draw_rect(r, Color(0, 0, 0, 0.75))
		var s: int = arena.queue_secs()
		UiTheme.text(self, Vector2(r.position.x + 12.0 * k, r.position.y + h * 0.5 + 11.0 * k * 0.36), "Arena queue %d:%02d" % [s / 60, s % 60], 
			11.0 * k, Color.WHITE, 700)
		_cancel_r = Rect2(r.end.x - 78.0 * k, r.position.y + 3.0 * k, 72.0 * k, h - 6.0 * k)
		if not OSkin.button(self, _cancel_r, "Cancel", "", 11.0 * k):
			draw_rect(_cancel_r, Color(0.3, 0.25, 0.18))
			UiTheme.text(self, Vector2(_cancel_r.position.x, _cancel_r.position.y + _cancel_r.size.y * 0.5 + 11.0 * k * 0.36), "Cancel", 11.0 * k, 
				Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, _cancel_r.size.x)
		return
	var n: int = arena.count_left()
	var now: = Time.get_ticks_msec()
	if n > 0:
		if n != p_shown_n:
			p_shown_n = n
			p_pop_at = now
			p_sfx("common/iron_click.ogg", 0.9)
			set_process(true)
		var t: = clampf(float(now - p_pop_at) / 220.0, 0.0, 1.0)
		var sc: = 1.0 + 0.6 * (1.0 - t) * (1.0 - t)
		var al: = clampf(float(now - p_pop_at) / 120.0, 0.0, 1.0)
		var fs: = 72.0 * k * sc
		UiTheme.text(self, Vector2(0.0, vs.y * 0.36 + fs * 0.36), str(n), fs, Color(1.0, 0.92, 0.6, al), 800, HORIZONTAL_ALIGNMENT_CENTER, vs.x, true)
		UiTheme.text(self, Vector2(0.0, vs.y * 0.36 + 72.0 * k * 0.36 + 30.0 * k), "Prepare - no attacks yet", 12.0 * k, Color.WHITE, 600, 
			HORIZONTAL_ALIGNMENT_CENTER, vs.x, true)
	elif arena.state == "fight" and now < _fight_until:
		if p_fight_at < 0:
			p_fight_at = now
			p_sfx("ui/gatein.ogg", 1.0)
			set_process(true)
		var ft: = float(now - p_fight_at)
		if ft < 350.0:
			draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 1, 1, 0.55 * (1.0 - ft / 350.0)))
		var t2: = clampf(ft / 300.0, 0.0, 1.0)
		var fs2: = 64.0 * k * (1.0 + 0.8 * (1.0 - t2) * (1.0 - t2))
		UiTheme.text(self, Vector2(0.0, vs.y * 0.36 + fs2 * 0.36), "FIGHT!", fs2, Color(1.0, 0.45, 0.35, clampf(ft / 100.0, 0.0, 1.0)), 800, 
			HORIZONTAL_ALIGNMENT_CENTER, vs.x, true)
	if n <= 0:
		p_shown_n = -1
	if arena.state != "fight":
		p_fight_at = -1




var p_shown_n: = -1
var p_pop_at: = 0
var p_fight_at: = -1

func _process(_dt: float) -> void :
	var now: = Time.get_ticks_msec()
	if now - p_pop_at < 260 or (p_fight_at >= 0 and now - p_fight_at < 1300):
		queue_redraw()
	else:
		set_process(false)

func p_sfx(file: String, gain: float) -> void :
	if SroAudio.instance != null:
		SroAudio.instance.play(file, gain)
