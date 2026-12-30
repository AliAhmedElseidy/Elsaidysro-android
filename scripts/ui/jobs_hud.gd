extends Control





const OSk: = preload("res://scripts/ui/orig_skin.gd")
const PW: = 236.0

var k: = 2.0
var _tick: Timer = null
var _hooked: = false

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tick = Timer.new()
	_tick.wait_time = 1.0
	_tick.timeout.connect(_on_tick)
	add_child(_tick)
	_tick.start()

func _jc():
	var c = load("res://scripts/jobs/job_client.gd").instance
	if c != null and not _hooked:
		_hooked = true
		c.changed.connect( func(_w): queue_redraw())
	return c

func _on_tick() -> void :
	var jc = _jc()
	if (jc != null and (_show_trade(jc) or _show_zealot(jc))) or not p201_damage().is_empty() or p201_rect.size.x > 0.0:
		queue_redraw()

func _show_trade(jc) -> bool:
	var ph: String = jc.trade_phase()
	return ph == "waiting" or ph == "running" or ph == "moving" or jc.result_recent()

func _show_zealot(jc) -> bool:
	var ur0 = UiRoot.instance
	if ur0 == null or ur0.main == null or str(ur0.main.get("zone_loaded")) != "zealot_hideout":
		return false
	var ph: = str(jc.zealot.get("phase", "")) if jc.zealot.get("phase") != null else ""
	if ph == "ended":
		return Time.get_ticks_msec() - float(jc.zealot.get("_rx", 0)) < 15000.0
	return ph in ["camp", "running", "countdown", "fight", "waiting"]

func _txt(p: Vector2, s: String, fs: float, col: Color, w: = 700, al: = HORIZONTAL_ALIGNMENT_CENTER, width: = PW) -> void :
	UiTheme.text(self, p * k, s, fs * k, col, w, al, width * k, true)

func _bar(r: Rect2, f: float, col: Color) -> void :
	var rr: = Rect2(r.position * k, r.size * k)
	draw_rect(rr, Color(0, 0, 0, 0.75))
	draw_rect(Rect2(rr.position, Vector2(rr.size.x * clampf(f, 0.0, 1.0), rr.size.y)), col)
	draw_rect(rr, Color(1, 1, 1, 0.3), false, maxf(1.0, k * 0.5))

func _panel(r: Rect2) -> void :
	if not OSk.frame9(self, Rect2(r.position * k, r.size * k), "frame/int_window_", k * 0.5, "", Color(0.02, 0.02, 0.025, 0.82)):
		draw_rect(Rect2(r.position * k, r.size * k), Color(0, 0, 0, 0.6))

func _draw() -> void :
	var jc = _jc()
	if jc == null:
		return
	k = UiTheme.k(get_viewport())
	var css: = get_viewport_rect().size / k
	var x: = roundf((css.x - PW) * 0.5)
	var y: = 54.0
	var ey: = -1.0
	p146_acc = []
	p146_on = true
	if _show_trade(jc):
		ey = _p140_caravan(jc, css)
	p146_on = false
	p201_draw(jc)



func _draw_zealot(jc, x: float, y: float) -> void :
	var z: Dictionary = jc.zealot
	var ph: = str(z.get("phase", ""))
	var n: = int(jc.num(z.get("uniqueCount", z.get("count", 3)))) if z.get("uniqueCount", z.get("count")) != null else 3
	var you: Dictionary = z.get("you") if z.get("you") is Dictionary else {}
	var running: = ph == "running" or ph == "fight"
	_panel(Rect2(x, y, PW, 74.0 if running else 56.0))
	var ends: float = jc.ms_until("endsAt", z)
	_txt(Vector2(x, y + 16.0), "Zealot Hideout" + ("   ends in %s" % jc.clock(ends) if ends > 0.0 and ph != "ended" else ""), 10.5, OSk.LABEL_TEXT, 700)
	if running:
		var nm: = str(z.get("name", z.get("uniqueName", "Unique")))
		var room: = int(jc.num(z.get("uniqueRoom", z.get("index", 1))))
		_txt(Vector2(x, y + 32.0), "%s  (Room %d / %d)" % [nm, room, n], 12.0, Color.WHITE, 700)
		var mx2: = maxf(1.0, jc.num(z.get("maxHp", 1)))
		_bar(Rect2(x + 12.0, y + 38.0, PW - 24.0, 8.0), jc.num(z.get("hp", mx2)) / mx2, Color8(200, 45, 45))
		_txt(Vector2(x, y + 56.0), "The next one appears when this one dies", 9.0, OSk.LABEL_TEXT, 400)
		if not you.is_empty():
			_txt(Vector2(x, y + 69.0), "My damage %s   rank %d" % [jc.gold_text(you.get("dmg", 0)), int(jc.num(you.get("rank", 0)))], 9.5, Color.WHITE, 700)
	elif ph == "ended":
		_txt(Vector2(x, y + 32.0), "Event ended  -  %d / %d uniques" % [int(jc.num(z.get("uniquesKilled", 0))), n], 12.0, Color.WHITE, 700)
		if not you.is_empty():
			_txt(Vector2(x, y + 48.0), "My damage %s   rank %d" % [jc.gold_text(you.get("dmg", 0)), int(jc.num(you.get("rank", 0)))], 10.0, Color.WHITE, 700)
	else:
		var ms2: float = jc.ms_until("nextAt", z)
		var first: = int(jc.num(z.get("index", 0))) <= 1
		_txt(Vector2(x, y + 34.0), ("First unique in %s" if first else "Next unique in %s") % (jc.clock(ms2) if ms2 >= 0.0 else "-"), 12.0, Color.WHITE, 700)
		_txt(Vector2(x, y + 50.0), "Thieves vs Hunters  -  damage decides the reward", 9.0, OSk.LABEL_TEXT, 400)






func _p140_caravan(jc, css: Vector2) -> float:
	var tr: Dictionary = jc.trade
	var ph: String = jc.trade_phase()
	var lines: Array = []
	if jc.result_recent() and not (ph in ["waiting", "running", "moving"]):
		var res: Dictionary = jc.last_result
		var oc: = str(res.get("outcome", ph))
		lines.append(["The caravan has arrived in Hotan" if oc in ["arrived", "arrive", "hunters"] else "The caravan was destroyed", true])
		var pay: float = jc.num(res.get("payout", 0))
		if pay > 0.0:
			lines.append(["Your payout: %s gold" % jc.gold_text(pay), false])
	else:
		match ph:
			"waiting":
				var ms: float = jc.ms_until("startAt", tr)
				lines.append(["Caravan starts in %s" % jc.clock(ms) if ms >= 0.0 else "Caravan waiting in Jangan", true])
			"running", "moving":
				var head: = "Caravan crossing by ferry" if bool(tr.get("ferry", false)) else "Caravan on the road"
				var since: float = jc.ms_since("startedAt" if tr.get("startedAt") != null else "startAt", tr)
				if since >= 0.0:
					head += "  -  %d min" % int(since / 60000.0)
				lines.append([head, true])
		var mx = jc.trade_num(["maxHp"])
		var hp = jc.trade_num(["hp"])
		if mx != null and hp != null and float(mx) > 0.0:
			lines.append(["Caravan HP %d%%" % int(roundf(100.0 * float(hp) / float(mx))), false])
		var pot = jc.trade_num(["pot", "totalGold"])
		if pot != null:
			lines.append(["Pot %s gold" % jc.gold_text(pot), false])
		var kind: = str(jc.job_kind()) if jc.has_job() else ""
		if kind == "thief":
			var dm = jc.trade_num(["myDamage", "myDmg", "damage"])
			if dm != null:
				var pc = jc.trade_num(["myDamagePct", "myShare", "share"])
				lines.append(["My damage %s%s" % [jc.gold_text(dm), (" (%d%%)" % int(roundf(float(pc)))) if pc != null else ""], false])
		elif kind == "hunter":
			var mk = jc.trade_num(["myKills", "kills"])
			if mk != null:
				lines.append(["My kills %d" % int(mk), false])
		var hk = jc.trade_num(["hunterKills"])
		var tk = jc.trade_num(["thiefKills"])
		if hk != null or tk != null:
			lines.append(["Kills  Hunters %d  -  Thieves %d" % [int(hk if hk != null else 0), int(tk if tk != null else 0)], false])
	var right: = css.x - 8.0
	var top: = 60.0
	var ur = UiRoot.instance
	var mm = ur.get("minimap") if ur != null else null
	if mm != null and is_instance_valid(mm) and (mm as Control).is_visible_in_tree():
		var r: Rect2 = (mm as Control).get_global_rect()
		right = r.position.x / k - 6.0
		top = (r.position.y + r.size.y * 0.55) / k
	return p143_lines(lines, css, -1.0)



func p143_lines(lines: Array, css: Vector2, y0: float) -> float:
	if p146_on:
		p146_acc.append_array(lines)
		return y0
	var right: = css.x - 8.0
	var top: = 60.0
	var ur = UiRoot.instance
	var mm = ur.get("minimap") if ur != null else null
	if mm != null and is_instance_valid(mm) and (mm as Control).is_visible_in_tree():
		var r: Rect2 = (mm as Control).get_global_rect()
		right = r.position.x / k - 6.0
		top = (r.position.y + r.size.y * 0.55) / k
	var y: = top if y0 < 0.0 else y0 + 6.0
	for ln in lines:
		var fs: = 10.5 if bool(ln[1]) else 9.5
		var w: = UiTheme.text_w(str(ln[0]), fs * k, 700) / k + 4.0
		UiTheme.text(self, Vector2(right - w, y) * k, str(ln[0]), fs * k, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_RIGHT, w * k, true)
		y += fs * 1.45
	return y



func p143_zealot(jc, css: Vector2, y0: float) -> void :


	var z: Dictionary = jc.zealot
	var ph: = str(z.get("phase", ""))
	var n: = int(jc.num(z.get("uniqueCount", z.get("count", 3)))) if z.get("uniqueCount", z.get("count")) != null else 3
	var lines: Array = []
	var ends: float = jc.ms_until("endsAt", z)
	if ends < 0.0 and z.get("startedAt") != null:
		var since: float = jc.ms_since("startedAt", z)
		if since >= 0.0:
			ends = maxf(0.0, 1800000.0 - since)
	if ph == "ended":
		lines.append(["Event ended  -  %d / %d uniques" % [int(jc.num(z.get("uniquesKilled", 0))), n], true])
	elif ends >= 0.0:
		lines.append(["Zealot event  -  started, %d min left" % int(ceilf(ends / 60000.0)), true])
	else:
		lines.append(["Zealot event  -  started", true])
	lines.append(["Uniques %d / %d" % [int(jc.num(z.get("uniquesKilled", 0))), n], false])
	p_side_line(lines, jc)
	lines.append_array(p200_unique_lines(jc, z, ph, n))
	var kd: Dictionary = z.get("kills") if z.get("kills") is Dictionary else {}
	var hk = z.get("hunterKills", kd.get("hunter"))
	var tk = z.get("thiefKills", kd.get("thief"))
	if hk != null or tk != null:
		lines.append(["Kill Hunter: %d  -  Kill Thief: %d" % [int(jc.num(hk if hk != null else 0)), int(jc.num(tk if tk != null else 0))], false])
	p143_lines(lines, css, y0)





var p146_acc: Array = []
var p146_on: = false

func p146_box() -> void :
	if p146_acc.is_empty():
		return
	var ur = UiRoot.instance
	var top = ur.get("top") if ur != null else null
	var kk: = k
	var mm: = Rect2(get_viewport_rect().size.x - 140.0 * kk, 10.0 * kk, 80.0 * kk, 138.0 * kk)
	if top != null and top.has_method("minimap_rect"):
		kk = float(top.k) if top.get("k") != null else k
		mm = top.minimap_rect()
	var org: = global_position
	var pad: = 4.0
	var row: = 11.0
	var fs: = 8.5 * kk
	var w: = 128.0
	for ln in p146_acc:
		w = maxf(w, UiTheme.text_w(str(ln[0]), fs, 700) / kk + pad * 2.0 + 2.0)
	var h: = pad * 2.0 + row * p146_acc.size()
	var y: = (mm.position.y - org.y) / kk + 2.0
	var ud = ur.get("_p21e_dmg") if ur != null else null
	if ud != null and is_instance_valid(ud) and (ud as Control).is_visible_in_tree():
		var ug: Rect2 = (ud as Control).get_global_rect()
		y = (ug.position.y + ug.size.y - org.y) / kk + 4.0
	var right: = (mm.position.x - org.x) / kk - 6.0
	if y + h > (mm.position.y - org.y) / kk + 78.0:
		right -= 36.0
	var r: = Rect2(Vector2(right - w, y) * kk, Vector2(w, h) * kk)
	UiTheme.rrect(self, r, 5.0 * kk, Color(0.03, 0.035, 0.045, 0.45))
	var yy: = r.position.y + pad * kk
	for ln in p146_acc:
		var b: = bool(ln[1])
		UiTheme.text(self, Vector2(r.position.x + pad * kk, UiTheme.baseline(yy, row * kk, fs)), str(ln[0]), fs, 
			Color(1, 1, 1, 1.0 if b else 0.92), 700 if b else 400, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - pad * 2.0 * kk)
		yy += row * kk




func p200_mmss(ms: float) -> String:
	var t: = int(ceil(maxf(0.0, ms) / 1000.0))
	return "%d:%02d" % [t / 60, t % 60]

func p200_unique_lines(jc, z: Dictionary, ph: String, _n: int) -> Array:
	var out: Array = []
	var nm: = str(z.get("name", z.get("uniqueName", z.get("nextName", ""))))
	var room = z.get("uniqueRoom", z.get("room", z.get("index")))
	var who: = nm if nm != "" else "Unique"
	if room != null:
		who += " (Room %d)" % int(jc.num(room))
	var nxt: Dictionary = z.get("next") if z.get("next") is Dictionary else {}
	if ph != "ended" and ( not nxt.is_empty() or z.get("nextName") != null):
		var nn: = str(nxt.get("name", z.get("nextName", "Unique")))
		var nr = nxt.get("room", z.get("nextRoom"))
		var nwho: = nn + ((" (Room %d)" % int(jc.num(nr))) if nr != null else "")
		var nat: float = jc.ms_until("at", nxt) if nxt.get("at") != null else jc.ms_until("nextAt", z)
		if ph != "fight" or nxt.get("at") != null:
			out.append([("Next: %s in %s" % [nwho, p200_mmss(nat)]) if nat >= 0.0 else ("Next: " + nwho), false])
			return out
	match ph:
		"countdown":
			var nx: float = jc.ms_until("nextAt", z)
			out.append([("Next: %s in %s" % [who, p200_mmss(nx)]) if nx >= 0.0 else ("Next: " + who), false])
		"fight":
			var hp: = float(jc.num(z.get("hp", 0)))
			var mx: = float(jc.num(z.get("maxHp", 0)))
			out.append(["%s  -  alive%s" % [who, ("  %d%%" % int(ceil(hp * 100.0 / mx))) if mx > 0.0 else ""], false])
		"ended":
			var lv: float = jc.ms_until("leaveAt", z)
			if lv < 0.0:
				lv = jc.ms_until("nextAt", z)
			if lv >= 0.0:
				out.append(["Leaving the hideout in %s" % p200_mmss(lv), false])
	return out








const P201_FS: = 7.5
const P201_ROW: = 9.5
const P201_PAD: = 3.0
var p201_expanded: = false
var p201_collapsed: = false
var p201_rect: = Rect2()
var _p201_toggle: = Rect2()

func p201_damage() -> Dictionary:
	var ur = UiRoot.instance
	var ud = ur.get("_p21e_dmg") if ur != null else null
	if ud != null and is_instance_valid(ud) and ud.has_method("p201_data"):
		return ud.p201_data()
	return {}

func p201_zealot_lines(jc) -> Array:
	var z: Dictionary = jc.zealot
	var ph: = str(z.get("phase", ""))
	var n: = int(jc.num(z.get("uniqueCount", z.get("count", 3)))) if z.get("uniqueCount", z.get("count")) != null else 3
	var kd: = int(jc.num(z.get("uniquesKilled", 0)))
	var ends: float = jc.ms_until("endsAt", z)
	if ends < 0.0 and z.get("startedAt") != null:
		var since: float = jc.ms_since("startedAt", z)
		if since >= 0.0:
			ends = maxf(0.0, 1800000.0 - since)
	var head: = "Zealot  ended" if ph == "ended" else ("Zealot  %s" % p200_mmss(ends) if ends >= 0.0 else "Zealot")
	var out: Array = [["%s   Uniques %d/%d" % [head, kd, n], true]]
	for ln in p200_unique_lines(jc, z, ph, n):
		out.append([str(ln[0]).replace(" in ", " "), false])
	var kdi: Dictionary = z.get("kills") if z.get("kills") is Dictionary else {}
	var hk = z.get("hunterKills", kdi.get("hunter"))
	var tk = z.get("thiefKills", kdi.get("thief"))
	if hk != null or tk != null:
		out.append(["Hunter %d - Thief %d" % [int(jc.num(hk if hk != null else 0)), int(jc.num(tk if tk != null else 0))], false])
	return out

func p201_draw(jc) -> void :
	var lines: Array = []
	if _show_zealot(jc):
		lines.append_array(p201_zealot_lines(jc))
	lines.append_array(p146_acc)
	var dd: = p201_damage()
	if not dd.is_empty():
		var UD = load("res://scripts/ui/unique_damage.gd")
		var rows: Array = dd.get("top", []) if dd.get("top") is Array else []
		var nrow: = rows.size() if p201_expanded else mini(3, rows.size())
		lines.append(["DAMAGE" + ("" if p201_expanded or rows.size() <= 3 else "  (tap: all)"), true])
		for i in nrow:
			var r = rows[i]
			if r is Dictionary:
				lines.append(["%d  %s  %s" % [int(r.get("rank", i + 1)), str(r.get("name", "")), UD.fmt(int(r.get("dmg", 0)))], false])
		var me = dd.get("me")
		if me is Dictionary and (p201_expanded or int(me.get("rank", 0)) > 3 or (dd.get("p413") is Dictionary and int(me.get("rank", 0)) == 0)):
			lines.append(["%s  You  %s" % [str(int(me.get("rank", 0))) if int(me.get("rank", 0)) > 0 else "-", UD.fmt(int(me.get("dmg", 0)))], true])
		if dd.get("p413") is Dictionary:
			var x413: Dictionary = dd.p413
			lines.append(["You %.1f %%  %s" % [float(x413.get("pct", 0.0)), "in the reward" if bool(x413.get("eligible", false)) else "need 1 %"], true])
			if x413.get("pool") != null:
				lines.append(["Gift Silk pool %s" % UD.fmt(int(float(x413.pool))), false])
	if lines.is_empty():
		p201_rect = Rect2()
		return
	if p201_collapsed:
		lines = [lines[0]]
	var ur = UiRoot.instance
	var tp = ur.get("top") if ur != null else null
	var kk: = k
	var mm: = Rect2(get_viewport_rect().size.x - 140.0 * kk, 10.0 * kk, 80.0 * kk, 138.0 * kk)
	if tp != null and tp.has_method("minimap_rect"):
		kk = float(tp.k) if tp.get("k") != null else k
		mm = tp.minimap_rect()
	var org: = global_position
	var fs: = P201_FS * kk
	var w: = 96.0
	for ln in lines:
		w = maxf(w, UiTheme.text_w(str(ln[0]), fs, 700) / kk + P201_PAD * 2.0 + 12.0)
	w = minf(w, 170.0)
	var h: = P201_PAD * 2.0 + P201_ROW * lines.size()
	var right: = (mm.position.x - org.x) / kk - 6.0
	var r: = Rect2(Vector2(right - w, (mm.position.y - org.y) / kk + 2.0) * kk, Vector2(w, h) * kk)
	p201_rect = Rect2(r.position + org, r.size)
	if not OSk.frame9(self, r, "frame/int_window_", kk * 0.35, "", Color(0.02, 0.02, 0.025, 0.7)):
		UiTheme.rrect(self, r, 4.0 * kk, Color(0.03, 0.035, 0.045, 0.55))
	var yy: = r.position.y + P201_PAD * kk
	for ln in lines:
		var b: = bool(ln[1])
		UiTheme.text(self, Vector2(r.position.x + P201_PAD * kk, UiTheme.baseline(yy, P201_ROW * kk, fs)), str(ln[0]), fs, 
			Color(1, 1, 1, 1.0 if b else 0.9), 700 if b else 400, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - (P201_PAD * 2.0 + 10.0) * kk, true)
		yy += P201_ROW * kk

	var tsz: = 8.0 * kk
	var tr: = Rect2(Vector2(r.end.x - P201_PAD * kk - tsz, r.position.y + P201_PAD * kk + (P201_ROW * kk - tsz) * 0.5), Vector2(tsz, tsz))
	draw_rect(tr, Color(0, 0, 0, 0.5))
	draw_rect(tr, Color(0.85, 0.75, 0.5, 0.9), false, maxf(1.0, kk * 0.4))
	UiTheme.text(self, Vector2(tr.position.x, UiTheme.baseline(tr.position.y, tr.size.y, fs)), "+" if p201_collapsed else "-", fs, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
	_p201_toggle = Rect2(tr.position + org, tr.size).grow(5.0 * kk)

func _has_point(pt: Vector2) -> bool:
	return p201_rect.size.x > 0.0 and p201_rect.grow(2.0).has_point(pt + global_position)

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouse:
		accept_event()
		return
	if not (ev is InputEventScreenTouch) or ev.pressed:
		if ev is InputEventScreenTouch:
			accept_event()
		return
	accept_event()
	var gp: Vector2 = ev.position + global_position
	if _p201_toggle.has_point(gp):
		p201_collapsed = not p201_collapsed
	elif p201_rect.has_point(gp):
		if p201_collapsed:
			p201_collapsed = false
		else:
			p201_expanded = not p201_expanded
	queue_redraw()


func p_side_line(lines: Array, jc) -> void :
	var s: = str(jc.zealot_side()) if jc.has_method("zealot_side") else ""
	if s != "":
		lines.append(["Your side: %s" % ("Hunters" if s == "hunter" else "Thieves"), false])
