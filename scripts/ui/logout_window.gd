extends Control





































signal closed

const BOOT_SCENE: = "res://scenes/boot.tscn"
const W: = 320.0
const H: = 150.0
const SHIELD: = Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.5)

var root = null
var k: = 2.0
var busy: = false
var sent_log: Array = []
var steps: Array = []
var reload_hook: = Callable()
var close_wait_s: = 1.5
var _win: = Rect2()
var _down: = ""
var _down_idx: = -1

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	get_viewport().size_changed.connect(_relayout)


func open(_arg = null) -> void :
	if visible:
		return
	busy = false
	visible = true
	_relayout()

func close() -> void :
	if not visible or busy:
		return
	if p97_counting():
		return
	visible = false
	_down = ""
	closed.emit()

func covers(_pos: Vector2) -> bool:
	if visible and p97_counting():
		return _win.has_point(_pos)
	return visible

func hides_hud() -> Array:
	if p97_counting():
		return []
	return ["chat"]

func _has_point(_pt: Vector2) -> bool:
	if visible and p97_counting():
		return _win.has_point(_pt)
	return visible


func logout() -> void :
	if busy:
		return
	busy = true
	queue_redraw()
	var net: = get_node_or_null("/root/Net")
	if net != null and bool(net.get("bridge_mode")) and net.get("overlay") != null and net.overlay.has_method("eval_js"):
		steps.append("web_logout")
		net.overlay.eval_js("window.__mmoMobile && window.__mmoMobile.doMobileLogout && window.__mmoMobile.doMobileLogout()")
		busy = false
		visible = false
		closed.emit()
		return

	if root != null and float(root.get("_hotbar_save_at") if root.get("_hotbar_save_at") != null else 0.0) > 0.0 and root.has_method("_hotbar_save"):
		root.set("_hotbar_save_at", 0.0)
		root._hotbar_save()
		steps.append("hotbar.save")
	_send("world.logout", {})


	if net != null and not p97_hooked:
		p97_hooked = true
		net.frame.connect(p97_frame)
	p97_answer = ""
	var w0: = Time.get_ticks_msec()
	while net != null and net.get("ws") is WebSocketPeer and net.ws.get_ready_state() == WebSocketPeer.STATE_OPEN\
	and p97_answer == "" and Time.get_ticks_msec() - w0 < 1500:
		await get_tree().process_frame
	if p97_answer == "refused":
		busy = false
		visible = false
		closed.emit()
		return
	if p97_answer == "counting":
		steps.append("countdown %d s" % int(p97_secs))
		queue_redraw()
		while net != null and net.get("ws") is WebSocketPeer and net.ws.get_ready_state() == WebSocketPeer.STATE_OPEN\
		and p97_answer == "counting" and Time.get_ticks_msec() < p97_end_ms + 5000:
			await get_tree().process_frame
		if p97_answer == "cancelled":
			p97_end_ms = 0.0
			busy = false
			visible = false
			closed.emit()
			return
	p97_end_ms = 0.0
	if net != null:
		net.set_meta("mm_logged_out", true)
		var ws = net.get("ws")
		if ws is WebSocketPeer and ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
			ws.close(1000, "logout")
			steps.append("ws.close 1000 logout")

		var t0: = Time.get_ticks_msec()
		while ws is WebSocketPeer and ws.get_ready_state() != WebSocketPeer.STATE_CLOSED and Time.get_ticks_msec() - t0 < close_wait_s * 1000.0:
			await get_tree().process_frame
	steps.append("reload " + BOOT_SCENE)
	if reload_hook.is_valid():
		reload_hook.call(BOOT_SCENE)
	elif Net.has_method("p_swap_to"):
		Net.p_swap_to.call_deferred(BOOT_SCENE)
	else:
		get_tree().change_scene_to_file(BOOT_SCENE)

func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d.duplicate()])
	steps.append(t)
	var net: = get_node_or_null("/root/Net")
	if net:
		net.send(t, d)


func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var css: = get_viewport_rect().size / k
	_win = Rect2(roundf((css.x - W) * 0.5) * k, roundf((css.y - H) * 0.5) * k, W * k, H * k)
	queue_redraw()

func btn_rect(i: int) -> Rect2:
	var bw: = (W - 32.0 - 10.0) * 0.5
	return Rect2(16.0 + i * (bw + 10.0), H - 14.0 - 38.0, bw, 38.0)

func _hit(pos: Vector2) -> String:
	if not _win.has_point(pos):
		return "backdrop"
	var p: = (pos - _win.position) / k
	if btn_rect(0).has_point(p):
		return "cancel"
	if btn_rect(1).has_point(p):
		return "logout"
	return "panel"

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouse or ev is InputEventScreenDrag:
		accept_event()
		return
	if not (ev is InputEventScreenTouch):
		return
	accept_event()
	if p97_counting():
		if not ev.pressed and p97_cancel_rect().has_point((ev.position - _win.position) / k):
			_send("world.logout.cancel", {})
			steps.append("cancel sent")
		return
	if busy:
		return
	if ev.pressed:
		if _down_idx != -1:
			return
		_down_idx = ev.index
		_down = _hit(ev.position)
		queue_redraw()
	elif ev.index == _down_idx:
		var h: = _hit(ev.position)
		var was: = _down
		_down = ""
		_down_idx = -1
		queue_redraw()
		if h != was:
			return
		match h:
			"backdrop", "cancel": close()
			"logout": logout()

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and not busy and ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
		elif ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
			logout()
			get_viewport().set_input_as_handled()


func _txt(pos: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(self, _win.position + pos * k, s, size * k, col, weight, align, width * k if width > 0.0 else -1.0)

func _box(r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0)) -> void :
	UiTheme.rrect(self, Rect2(_win.position + r.position * k, r.size * k), radius * k, fill, border, maxf(1.0, 0.5 * k) if border.a > 0.0 else 0.0)

func _draw() -> void :
	if p97_counting():
		p97_draw()
		return
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), SHIELD)
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, Rect2(_win.position, Vector2(W, H) * k), k):
		_box(Rect2(0, 0, W, H), 10.0, UiTheme.BG, Color(1, 1, 1, 0.3))
	var ic: Texture2D = load("res://scripts/ui/orig_skin.gd").small("res://assets/ui/menu/log_out.png", int(round(22.0 * k)))
	if ic:
		draw_texture_rect(ic, Rect2(_win.position + Vector2(18, 16) * k, Vector2(22, 22) * k), false)
	_txt(Vector2(48, 16 + 11.0 + 15.0 * 0.36), "Log out", 15.0, UiTheme.TEXT, 700)
	_txt(Vector2(18, 62), "Leave the world and return to the start screen?", 12.5, UiTheme.TEXT)
	_txt(Vector2(18, 80), "Your character is saved. You stay signed in on this device.", 11.0, UiTheme.TEXT_DIM)
	for i in 2:
		var r: = btn_rect(i)
		var id: = "cancel" if i == 0 else "logout"
		var dn: = _down == id
		var fill: = Color(0.24, 0.245, 0.26) if dn else Color(0.16, 0.165, 0.18)
		var border: = Color(1, 1, 1, 0.55)
		var tc: = UiTheme.TEXT
		if i == 1:
			fill = Color(1, 1, 1) if dn else Color(0.88, 0.885, 0.9)
			border = Color(1, 1, 1, 0.95)
			tc = Color(0.06, 0.065, 0.075)
		if busy:
			fill.a *= 0.5;border.a *= 0.5;tc.a *= 0.6
		_box(r, 4.0, fill, border)
		var lbl: = "Cancel" if i == 0 else ("Logging out…" if busy else "Log out")
		_txt(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 13.0 * 0.36), lbl, 13.0, tc, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)







var p97_hooked: = false
var p97_answer: = ""
var p97_secs: = 0.0
var p97_end_ms: = 0.0
var _p97_shown: = -1

func p97_counting() -> bool:
	return p97_answer == "counting" and p97_end_ms > 0.0

func p97_frame(t: String, d) -> void :
	if not (d is Dictionary) or not busy:
		return
	if t == "logout.state":
		if bool(d.get("active", false)):
			p97_secs = float(d.get("secs", d.get("seconds", 5)))
			if d.get("remainingMs") != null:
				p97_secs = float(d.remainingMs) / 1000.0
			p97_end_ms = Time.get_ticks_msec() + p97_secs * 1000.0
			p97_answer = "counting"
			set_process(true)
			queue_redraw()
		elif p97_answer == "counting":
			p97_answer = "cancelled"
	elif t == "err":
		var key: = str(d.get("key", "")) if d.get("key") != null else ""
		var net: = get_node_or_null("/root/Net")
		var req: String = net.request_of(d.get("q")) if net != null else ""
		if key in ["err.pvp.in_combat", "err.busy.returning", "err.trade.logout_combat"] or req.begins_with("world.logout"):
			if p97_answer != "counting":
				p97_answer = "refused"

func _process(_dt: float) -> void :
	if not p97_counting():
		set_process(false)
		return
	var left: = maxi(0, int(ceil((p97_end_ms - Time.get_ticks_msec()) / 1000.0)))
	if left != _p97_shown:
		_p97_shown = left
		queue_redraw()

func p97_draw() -> void :
	var left: = maxi(0, int(ceil((p97_end_ms - Time.get_ticks_msec()) / 1000.0)))
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, Rect2(_win.position, Vector2(W, H) * k), k):
		_box(Rect2(0, 0, W, H), 10.0, UiTheme.BG, Color(1, 1, 1, 0.3))
	_txt(Vector2(18, 16 + 11.0 + 15.0 * 0.36), "Log out", 15.0, UiTheme.TEXT, 700)
	_txt(Vector2(18, 66), "Logging out in %d s" % left, 15.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, W - 36.0)
	_txt(Vector2(18, 86), "Your character stays in the world until then.", 11.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, W - 36.0)
	var r: = p97_cancel_rect()
	_box(r, 4.0, Color(0.16, 0.165, 0.18), Color(1, 1, 1, 0.55))
	_txt(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 13.0 * 0.36), "Cancel", 13.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func p97_cancel_rect() -> Rect2:
	var bw: = (W - 32.0 - 10.0) * 0.5
	return Rect2((W - bw) * 0.5, H - 14.0 - 38.0, bw, 38.0)
