extends Control





signal closed

const OSk: = preload("res://scripts/ui/orig_skin.gd")
const W: = 320.0
const H: = 286.0
const SHIELD: = Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.5)
const PHASE_TEXT: = {"waiting": "Waiting in Jangan", "running": "On the road to Hotan", "moving": "On the road to Hotan", 
	"arrived": "Arrived in Hotan", "destroyed": "Destroyed", "idle": "No caravan right now", "": "No caravan right now"}

var root = null
var k: = 2.0
var _win: = Rect2()
var _down: = ""
var _hits: Array = []
var _amount: LineEdit = null
var _confirm: = 0
var _tick: Timer = null
var _hooked: = false
var _npc: = ""

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	get_viewport().size_changed.connect(_relayout)
	_amount = LineEdit.new()
	_amount.placeholder_text = "Gold amount"
	_amount.max_length = 12
	_amount.virtual_keyboard_enabled = true
	_amount.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_amount.visible = false
	_amount.text_changed.connect( func(_t):
		_confirm = 0
		queue_redraw())
	_amount.focus_entered.connect( func(): _relayout.call_deferred())
	_amount.focus_exited.connect( func(): _relayout.call_deferred())
	add_child(_amount)
	_tick = Timer.new()
	_tick.wait_time = 1.0
	_tick.timeout.connect( func(): if visible: queue_redraw())
	add_child(_tick)

func _jc():
	var c = load("res://scripts/jobs/job_client.gd").instance
	if c != null and not _hooked:
		_hooked = true
		c.changed.connect( func(_w): if visible: _relayout())
	return c


func open(arg = null) -> void :
	_npc = str(arg.get("npcId", "")) if arg is Dictionary else ""
	if visible:
		return
	visible = true
	_confirm = 0
	var jc0 = _jc()
	if jc0 != null:
		jc0.refresh_caravan()
	_amount.text = ""
	_tick.start()
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_amount.visible = false
	_amount.release_focus()
	_tick.stop()
	_down = ""
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["chat"]

func _has_point(_pt: Vector2) -> bool:
	return visible



const DEF_MIN: = 500000
const DEF_MAX: = 10000000
const DEF_MULT: = 2.0

func lim_min() -> int:
	var jc = _jc()
	var v = jc.trade_num(["minDeposit"]) if jc != null else null
	return int(v) if v != null and float(v) > 0.0 else DEF_MIN

func lim_max() -> int:
	var jc = _jc()
	var v = jc.trade_num(["maxDeposit"]) if jc != null else null
	return int(v) if v != null and float(v) > 0.0 else DEF_MAX

func mult() -> float:
	var jc = _jc()
	var v = jc.trade_num(["multiplier"]) if jc != null else null
	return float(v) if v != null and float(v) > 0.0 else DEF_MULT


func amount_problem(a: int) -> String:
	if a <= 0:
		return ""
	var jc = _jc()
	var mine: = int(jc.num(jc.trade.get("myDeposit", 0))) if jc != null else 0
	if a < lim_min():
		return "At least %s gold." % jc.gold_text(lim_min())
	if mine + a > lim_max():
		return "At most %s gold per run (you added %s)." % [jc.gold_text(lim_max()), jc.gold_text(mine)]
	return ""

func _can_deposit() -> bool:
	var jc = _jc()
	return jc != null and jc.job_kind() == "hunter" and bool(jc.job.get("active", false)) and jc.trade_phase() == "waiting"

func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var css: = get_viewport_rect().size / k
	var top: = maxf(6.0, (css.y - H) * 0.5)
	if _amount.has_focus():
		top = 6.0
	_win = Rect2(roundf((css.x - W) * 0.5) * k, roundf(top) * k, W * k, H * k)
	_amount.visible = _can_deposit() and _confirm == 0
	if _amount.visible:
		var r: = _css_rect(Rect2(20.0, 196.0, 160.0, 30.0))
		_amount.position = r.position
		_amount.size = r.size
		_amount.add_theme_font_size_override("font_size", int(13.0 * k))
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

func _row(y: float, label: String, value: String) -> void :
	_txt(Vector2(24, y), label, 11.5, OSk.LABEL_TEXT, 400)
	_txt(Vector2(W - 150.0, y), value, 12.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_RIGHT, 126.0)

func _draw() -> void :
	if not visible:
		return
	_hits = []
	draw_rect(Rect2(Vector2.ZERO, size), SHIELD)
	var sc: = k * 0.5
	if not OSk.frame9(self, _win, "frame/mframe_wnd_", sc, "common/com_bg_tile_b"):
		draw_rect(_win, Color(0.03, 0.035, 0.045, 0.97))
	OSk.tile(self, _css_rect(Rect2(12.0, 7.0, W - 24.0, 20.0)), OSk.tex("common/com_bg_tile_d"), sc)
	UiTheme.text(self, Vector2(_win.position.x, UiTheme.baseline(_win.position.y + 5.0 * k, 24.0 * k, 12.5 * k)), "Trade Caravan", 12.5 * k, 
		OSk.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, _win.size.x, true)
	var xr: = _css_rect(Rect2(W - 28.0, 8.0, 17.0, 17.0))
	OSk.art_button(self, xr, "common/com_windowclose", _down == "close")
	_hits.append([xr, "close"])
	p409_set(xr)
	var jc = _jc()
	if jc == null:
		return
	var tr: Dictionary = jc.trade
	var ph: String = jc.trade_phase()
	OSk.frame9(self, _css_rect(Rect2(12.0, 34.0, W - 24.0, 146.0)), "frame/int_window_", sc, "", Color(0.02, 0.02, 0.025, 0.85))
	var head: = str(PHASE_TEXT.get(ph, ph.capitalize()))
	if bool(tr.get("ferry", false)):
		head = "Crossing the river by ferry"
	_txt(Vector2(20, 54), head, 13.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, W - 40.0)
	var y: = 76.0
	if ph == "waiting":
		var ms: float = jc.ms_until("startAt", tr)
		_row(y, "Starts in", jc.clock(ms) if ms >= 0.0 else "-")
	elif ph == "" or ph == "idle":
		var nx4: float = jc.next_start_ms("caravan") if jc.has_method("next_start_ms") else -1.0
		_row(y, "Next caravan", ("in %s" % jc.hms(nx4)) if nx4 > 0.0 else "announced in chat")
	elif ph in ["arrived", "destroyed"]:
		_row(y, "Trip", "Finished")
	else:
		var mx: = maxf(1.0, jc.num(tr.get("maxHp", 1)))
		var f: = clampf(jc.num(tr.get("hp", 0)) / mx, 0.0, 1.0)
		_txt(Vector2(24, y), "Caravan HP", 11.5, OSk.LABEL_TEXT, 400)
		var br: = _css_rect(Rect2(118.0, y - 10.0, W - 142.0, 10.0))
		draw_rect(br, Color(0, 0, 0, 0.7))
		draw_rect(Rect2(br.position, Vector2(br.size.x * f, br.size.y)), Color8(200, 45, 45))
		draw_rect(br, Color(1, 1, 1, 0.3), false, maxf(1.0, k * 0.5))
	y += 24.0
	_row(y, "Pot", "%s gold" % jc.gold_text(tr.get("pot", 0)))
	y += 22.0
	_row(y, "Multiplier", "x%s" % str(snappedf(mult(), 0.1)).trim_suffix(".0"))
	y += 22.0
	_row(y, "My deposit", "%s gold" % jc.gold_text(tr.get("myDeposit", 0)))

	if _can_deposit():
		if _confirm > 0:
			OSk.frame9(self, _css_rect(Rect2(12.0, 188.0, W - 24.0, 52.0)), "frame/int_window_", sc, "", Color(0.03, 0.02, 0.02, 0.9))
			_txt(Vector2(20, 206), "Add %s gold to the caravan?" % jc.gold_text(_confirm), 12.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, W - 40.0)
			_txt(Vector2(20, 226), "Gold added cannot be taken back.", 11.0, Color8(255, 120, 110), 700, HORIZONTAL_ALIGNMENT_CENTER, W - 40.0)
			_btn("cancel", Rect2(W * 0.5 - 106.0, H - 14.0 - 26.0, 100.0, 26.0), "Cancel")
			_btn("deposit", Rect2(W * 0.5 + 6.0, H - 14.0 - 26.0, 100.0, 26.0), "Add gold")
		else:
			OSk.frame9(self, _css_rect(Rect2(16.0, 194.0, 168.0, 34.0)), "frame/int_window_", sc, "", Color(0, 0, 0, 0.75))
			var why: = amount_problem(_amount_val())
			_btn("add", Rect2(192.0, 198.0, 110.0, 26.0), "Add gold", _amount_val() > 0 and why == "")
			var p171_y: = 246.0
			if why != "":
				_txt(Vector2(20, 250), why, 11.0, Color8(255, 120, 110), 700, HORIZONTAL_ALIGNMENT_CENTER, W - 40.0)
			var hint: = "Before the start: %s - %s gold per run. Arrival pays x%s. Gold added cannot be taken back." % [jc.gold_text(lim_min()), jc.gold_text(lim_max()), str(snappedf(mult(), 0.1)).trim_suffix(".0")]
			for ln in (load("res://scripts/ui/npc_talk.gd").wrap_lines(hint, 10.0 * k, (W - 40.0) * k) if why == "" else []):
				_txt(Vector2(20, p171_y), ln, 10.0, OSk.LABEL_TEXT, 400, HORIZONTAL_ALIGNMENT_CENTER, W - 40.0)
				p171_y += 14.0
	else:
		var line: = ""
		match jc.job_kind():
			"hunter":
				line = "Activate your Hunter job to add gold." if not bool(jc.job.get("active", false)) else ("No caravan is waiting now." if ph in ["", "idle"] else "Deposits close when the caravan starts.")
			"thief":
				line = "Thieves cannot add gold. Attack the caravan on the road: your share of the pot follows your damage."
			_:
				line = "Only Hunters can add gold. Choose a job in the JOB window."
		var ly: = 210.0
		for ln in load("res://scripts/ui/npc_talk.gd").wrap_lines(line, 11.0 * k, (W - 40.0) * k):
			_txt(Vector2(20, ly), ln, 11.0, OSk.LABEL_TEXT, 400, HORIZONTAL_ALIGNMENT_CENTER, W - 40.0)
			ly += 15.0
	if jc.result_recent():
		_txt(Vector2(20, H - 20.0), "Last result: %s, %s gold" % [str(jc.last_result.get("outcome", "")), jc.gold_text(jc.last_result.get("payout", 0))], 
			10.5, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, W - 40.0)

func _amount_val() -> int:
	var t: = _amount.text.strip_edges().replace(",", "")
	return int(t) if t.is_valid_int() and int(t) > 0 else 0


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
	if h != was:
		queue_redraw()
		return
	var jc = _jc()
	match h:
		"close", "backdrop":
			close()
			return
		"add":
			if amount_problem(_amount_val()) != "":
				_relayout()
				return
			_confirm = _amount_val()
			_amount.release_focus()
		"cancel":
			_confirm = 0
		"deposit":
			if jc != null and _confirm > 0:
				jc.deposit(_confirm)
			_confirm = 0
			_amount.text = ""
		"panel":
			_amount.release_focus()
	_relayout()

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()





var p409_tap: = Rect2()

func p409_set(xr: Rect2) -> void :
	p409_tap = OSk.close_tap(xr, k)
	if OSk.p409_debug:
		OSk.dash_rect(self, p409_tap, k)
