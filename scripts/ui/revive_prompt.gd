extends Control

















const RETRY_MS: = 6000.0
const EVENT_CTF: = "res://scripts/event_ctf.gd"

static var offer: = {}
static var instance = null

var main = null
var k: = 1.0
var _hits: Array = []
var _panels: Array = []
var _down: = ""
var _revive_sent: = -1000000000000.0
var _timer: Timer
var _shown: = ""

static func offer_pending() -> bool:
	if offer.is_empty() or bool(offer.get("answered", false)):
		return false
	var net = Engine.get_main_loop().root.get_node_or_null("Net") if Engine.get_main_loop() is SceneTree else null
	var now: float = net.server_now() if net != null and net.has_method("server_now") else 0.0
	return now <= 0.0 or float(offer.get("expiresAt", 0)) > now

func _ready() -> void :
	instance = self
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_timer = Timer.new()
	_timer.wait_time = 0.5
	_timer.timeout.connect(_tick)
	add_child(_timer)
	_timer.start()
	var net = get_node_or_null("/root/Net")
	if net != null:
		net.frame.connect(on_frame)
	get_viewport().size_changed.connect(queue_redraw)

func _self_id() -> int:
	return int(main.self_id) if main != null and main.get("self_id") != null else -1

func _dead() -> bool:
	return main != null and main.get("self_ent") != null and main.self_ent != null and bool(main.self_ent.dead)

func _in_event() -> bool:
	var c = load(EVENT_CTF).instance
	return c != null and (bool(c.in_arena) or bool(c.in_match))

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"revive.offer":
			if not offer.is_empty() and not bool(offer.get("answered", false)) and str(offer.get("kind", "")) == "skill"\
			and (str(d.get("kind", "")) == "system" or str(d.get("skillId", "")).begins_with("system_")):
				return
			offer = d.duplicate()
			offer["answered"] = false
			print("JOBSRO revive.offer %s from %s (%s) hp %s mp %s" % [str(d.get("offerId")), str(d.get("casterName")), 
				str(d.get("skillId")), str(d.get("hp")), str(d.get("mp"))])
			_refresh()
		"revive.result":
			var id: = int(d.get("id", -1)) if d.get("id") != null else -1
			if id < 0 or id == _self_id():
				print("JOBSRO revive.result self ok %s reason %s" % [str(d.get("ok")), str(d.get("reason", ""))])
				offer = {}
				_revive_sent = -1000000000000.0
				_refresh()
		"combat.death":
			if d.get("id") != null and int(d.id) == _self_id():
				_p47_dead_at = float(Time.get_ticks_msec())
		"zone.init":
			offer = {}
			_revive_sent = -1000000000000.0
			_refresh()


func _mode() -> String:
	if main == null or bool(main.get("_loading")) or not _dead():
		_p47_dead_at = -1.0
		return ""
	if p47_wait():
		return ""
	if offer_pending() and not p55_system_offer():
		return "offer"
	if _p22g_offer():
		return "cape"
	if _in_event() and p_gate_auto():
		return ""
	if _in_event() or not p68_ev().is_empty():
		if not p68_ev().is_empty() or float(Time.get_ticks_msec()) - _revive_sent >= RETRY_MS:
			return "event"
		return ""
	if float(Time.get_ticks_msec()) - _revive_sent >= RETRY_MS:
		return "death"
	return ""

func _refresh() -> void :
	var m: = _mode()
	if not _dead() and not offer.is_empty() and not bool(offer.get("answered", false)):
		offer = {}
	visible = m != ""
	_shown = m
	queue_redraw()

func _tick() -> void :
	var m: = _mode()
	if m != _shown or m == "offer" or m == "death" or m == "event":
		_refresh()

func _has_point(p: Vector2) -> bool:
	for r in _panels:
		if (r as Rect2).has_point(p):
			return true
	return false

func _gui_input(ev: InputEvent) -> void :
	var pressed: = false
	var pos: = Vector2.ZERO
	if ev is InputEventScreenTouch:
		pressed = ev.pressed
		pos = ev.position
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		pressed = ev.pressed
		pos = ev.position
	else:
		return
	accept_event()
	var h: = ""
	for x in _hits:
		if (x[0] as Rect2).has_point(pos):
			h = str(x[1])
	if pressed:
		_down = h
		queue_redraw()
		return
	var was: = _down
	_down = ""
	queue_redraw()
	if h != "" and h == was:
		_act(h)

func _act(h: String) -> void :
	var net = get_node_or_null("/root/Net")
	match h:
		"accept", "decline":
			if net != null and not offer.is_empty():
				net.send("revive.respond", {"offerId": int(offer.get("offerId", -1)), "accept": h == "accept"})
				print("JOBSRO revive.respond %s %s" % [str(offer.get("offerId")), h])
				if h == "accept" and (str(offer.get("kind", "")) == "system" or str(offer.get("skillId", "")).begins_with("system_")):
					_p21f_stop_macro()
			offer["answered"] = true
		"pc_here", "pc_town":
			var pc = load("res://scripts/pvp_cape.gd").instance
			if pc != null:
				pc.revive("here" if h == "pc_here" else "town")
		"revive", "p55_town":
			if net != null:
				net.send("respawn.request", {})
			_revive_sent = float(Time.get_ticks_msec())
		"ev_revive":
			var c = load(EVENT_CTF).instance
			if c != null:
				c.p20zw_press()
		"p55_here" when p108_job_mode():
			pass
		"p55_here":
			if net != null and p55_system_offer():
				net.send("revive.respond", {"offerId": int(offer.get("offerId", -1)), "accept": true})
				print("JOBSRO revive.respond %s accept (present point)" % str(offer.get("offerId")))
				offer["answered"] = true
	_refresh()

func _draw() -> void :
	_hits.clear()
	_panels.clear()
	k = UiTheme.k(get_viewport())
	var css: = get_viewport_rect().size / k
	match _shown:
		"death":
			p55_draw_death(css)
		"offer":
			p55_draw_offer(css)
		"event":
			p68_draw_event(css)
		"cape":
			p68_draw_cape(css)

func _r(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(x * k, y * k, w * k, h * k)


func _p21f_stop_macro() -> void :
	var ur = UiRoot.instance
	var mb = ur.macro if ur != null else null
	if mb != null and bool(mb.get("running")):
		print("JOBSRO macro keeps running: town revive taken (p361 - it pauses while dead / loading and resumes)")


func _p22g_offer() -> bool:
	var pc = load("res://scripts/pvp_cape.gd").instance
	return pc != null and not (pc.revive_options as Array).is_empty()




const P47_WAIT_MS: = 3000.0
var _p47_dead_at: = -1.0

func p47_wait() -> bool:
	var now: = float(Time.get_ticks_msec())
	if _p47_dead_at < 0.0:
		_p47_dead_at = now
	return now - _p47_dead_at < P47_WAIT_MS









const P55_OSKIN: = preload("res://scripts/ui/orig_skin.gd")
const P55_BTN_M: = Rect2(8, 8, 8, 8)

func p55_system_offer() -> bool:
	return offer_pending() and (str(offer.get("kind", "")) == "system" or str(offer.get("skillId", "")).begins_with("system_"))

func _p55_mobile() -> bool:
	return false


func _p55_s() -> float:
	return 1.25 if _p55_mobile() else 0.775

func _p55_btn_h() -> float:
	var s: = _p55_s()
	var h: = 24.0 * s
	if _p55_mobile():
		h = maxf(h, 48.0 * float(load("res://scripts/orbit_cam.gd").dp_scale()) / k)
	return h

func _p55_frame(r: Rect2) -> void :
	draw_rect(r.grow(-6.0 * k), Color(0.05, 0.05, 0.05, 0.92))
	P55_OSKIN.frame9(self, r, "frame/msgbox2_window_", _p55_s() * k)
	_panels.append(r)

func _p55_button(r: Rect2, id: String, label: String, enabled: = true) -> void :
	var st: = "_press" if _down == id else ""
	var t: Texture2D = P55_OSKIN.tex("msgbox/msgbox_rebirth_button" + st)
	if t == null:
		t = P55_OSKIN.tex("msgbox/msgbox_rebirth_button")
	var mod: = Color(1, 1, 1) if enabled else Color(0.45, 0.45, 0.45)
	P55_OSKIN.nine(self, r, t, P55_BTN_M, _p55_s() * k, mod)
	var fs: = _p55_fit(label, r.size.y * 0.52, r.size.x - 14.0 * k)
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), label, fs, 
		Color(1, 1, 1) if enabled else Color(0.75, 0.75, 0.75), 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)
	if enabled:
		_hits.append([r, id])

func _p55_title(r: Rect2, text: String) -> float:
	var band: = P55_OSKIN.top_h("frame/msgbox2_window_", _p55_s() * k)
	var fs: = _p55_fit(text, minf(band * 0.34, 12.0 * k), r.size.x - 20.0 * k)
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y + 2.0 * k, band - 4.0 * k, fs)), text, fs, 
		UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)
	return band

func p55_draw_death(css: Vector2) -> void :
	if p108_job_mode():
		p68_window(css, "You have died", [["p55_town", "Resurrect at the specified point", true]])
		return
	p68_window(css, "You have died", [["p55_town", "Resurrect at the specified point", true], 
		["p55_here", "Resurrect at the present point", p55_system_offer()]])


func p68_window(css: Vector2, title: String, btns: Array) -> void :
	var s: = _p55_s()
	var bh: = _p55_btn_h()
	var pic: Texture2D = P55_OSKIN.tex("msgbox/msgbox_rebirth")
	var w: = minf(200.0 * s, css.x - 16.0)
	var pw: = w - 28.0 * s
	var ph: = pw * pic.get_size().y / pic.get_size().x
	var band: = P55_OSKIN.top_h("frame/msgbox2_window_", s * k) / k
	var n: = maxi(1, btns.size())
	var h: = band + 8.0 * s + ph + 10.0 * s + bh * n + 8.0 * s * (n - 1) + 14.0 * s
	var x: = (css.x - w) * 0.5
	var y: = maxf(4.0, (css.y - h) * 0.5)
	var r: = _r(x, y, w, h)
	_p55_frame(r)
	_p55_title(r, title)
	var py: = y + band + 8.0 * s
	draw_texture_rect(pic, _r(x + (w - pw) * 0.5, py, pw, ph), false)
	var by: = py + ph + 10.0 * s
	var bw: = w - 24.0 * s
	for i in btns.size():
		var bt: Array = btns[i]
		_p55_button(_r(x + (w - bw) * 0.5, by + (bh + 8.0 * s) * i, bw, bh), str(bt[0]), str(bt[1]), bool(bt[2]))

func p55_draw_offer(css: Vector2) -> bool:
	var s: = _p55_s()
	var bh: = _p55_btn_h()
	var w: = minf(230.0 * s, css.x - 16.0)
	var band: = P55_OSKIN.top_h("frame/msgbox2_window_", s * k) / k
	var h: = band + 30.0 * s + bh + 16.0 * s
	var x: = (css.x - w) * 0.5
	var y: = maxf(4.0, (css.y - h) * 0.5)
	var r: = _r(x, y, w, h)
	_p55_frame(r)
	var who: = str(offer.get("casterName", "")) if str(offer.get("casterName", "")) != "" else "A player"
	_p55_title(r, "%s wants to resurrect you" % who)
	var hp: = int(offer.get("hp", 0))
	var mp: = int(offer.get("mp", 0))
	var line: = "Restores %d HP / %d MP" % [hp, mp] if hp > 0 or mp > 0 else ""
	var net = get_node_or_null("/root/Net")
	var now: float = net.server_now() if net != null and net.has_method("server_now") else 0.0
	if now > 0.0 and offer.get("expiresAt") != null:
		line += ("  -  " if line != "" else "") + "expires in %d s" % maxi(0, int(ceil((float(offer.expiresAt) - now) / 1000.0)))
	var fs: = _p55_fit(line, 10.5 * k, r.size.x - 24.0 * k)
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline((y + band + 4.0 * s) * k, 18.0 * s * k, fs)), line, fs, 
		UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var bw: = (w - 36.0 * s) * 0.5
	var by: = y + band + 30.0 * s
	_p55_button(_r(x + 12.0 * s, by, bw, bh), "accept", "Accept")
	_p55_button(_r(x + w - 12.0 * s - bw, by, bw, bh), "decline", "Decline")
	return true


func _p55_fit(t: String, start: float, w: float) -> float:
	var fs: = start
	for i in 12:
		if UiTheme.text_w(t, fs, 700) <= w:
			break
		fs *= 0.92
	return fs



func p68_ev() -> Dictionary:
	var c = load(EVENT_CTF).instance
	if c == null or not (c.get("p20zn_revive") is Dictionary):
		return {}
	return c.p20zn_revive




func p68_draw_event(css: Vector2) -> void :
	var rv: = p68_ev()
	var now: = float(Time.get_ticks_msec())
	if rv.is_empty():
		p68_window(css, "You have died", [["revive", "Resurrect", true]])
	elif not bool(rv.get("ready", false)):
		var left: = float(rv.get("at", 0.0)) - now
		p68_window(css, "You have died", [["ev_wait", "Resurrect in %d" % maxi(1, int(ceil(left / 1000.0))), false]])
	else:
		var wait: = now < float(rv.get("next_ok", 0.0)) or str(rv.get("offer", "")) == ""
		p68_window(css, "You have died", [["ev_revive", "Resurrect", not wait]])


func p68_draw_cape(css: Vector2) -> void :
	var pc = load("res://scripts/pvp_cape.gd").instance
	var opts: Array = pc.revive_options if pc != null else []
	var btns: Array = []
	if "town" in opts:
		btns.append(["pc_town", "Resurrect at the specified point", true])
	if "here" in opts:
		btns.append(["pc_here", "Resurrect at the present point", true])
	p68_window(css, "You have died", btns)




func p108_job_mode() -> bool:
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc != null and not (jc.job_death as Dictionary).is_empty():
		return true
	return jc != null and jc.has_job() and bool(jc.job.get("active", false))


func p_gate_auto() -> bool:
	var c = load(EVENT_CTF).instance
	if c == null or not (c.get("ev_zone") is Dictionary):
		return false
	return str(c.ev_zone.get("revive", "")) == "gate"
