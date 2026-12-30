extends "res://scripts/ui/party_kit.gd"
























const SHARE_RANGE: = 150.0
var part: = "frames"
var pw = null
var exp_on: = true
var item_on: = true
var _panels: Array = []
var _sigv: = ""

func _ready() -> void :
	super._ready()
	modal = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	( func(): refresh()).call_deferred()


func _in_world() -> bool:
	if root == null or root.get("top") == null:
		return true
	return bool(root.top.visible)

func _others() -> Array:
	var out: Array = []
	if pw == null or not (pw.party is Dictionary):
		return out
	var me: String = pw.self_char_id()
	for m in pw.members():
		if m is Dictionary and str(m.get("charId", "")) != me:
			out.append(m)
	return out

func _app_shown() -> bool:
	return pw != null and pw.application is Dictionary and pw.party is Dictionary and pw.is_leader()

func wanted() -> bool:
	if pw == null or not _in_world():
		return false
	if part == "frames":
		return not _others().is_empty()
	return pw.invite is Dictionary or pw.create_dialog is Dictionary or _app_shown()

func refresh() -> void :
	if not is_inside_tree():
		return
	var w: = wanted()
	if w != visible:
		visible = w
	if part == "frames":
		_want_tick(pw != null and pw.party is Dictionary, 0.25)
	else:
		_want_tick(pw != null and (pw.invite is Dictionary or pw.application is Dictionary or pw.create_dialog is Dictionary), 1.0 if (pw != null and (pw.invite is Dictionary or pw.application is Dictionary)) else 0.5)
		if visible and get_parent() != null and get_index() != get_parent().get_child_count() - 1:
			get_parent().move_child(self, -1)
	_sigv = ""
	if visible:
		_relayout()

func reset_create() -> void :
	exp_on = true
	item_on = true
	var pw = root.win("party") if root != null and root.has_method("win") else null
	if pw != null and pw.has_method("p211_last"):
		var last: Array = pw.p211_last()
		exp_on = bool(last[0])
		item_on = bool(last[1])

func covers_point(pos: Vector2) -> bool:
	if not visible:
		return false
	for r in _panels:
		if (r as Rect2).has_point(pos):
			return true
	return false

func _has_point(pt: Vector2) -> bool:
	return covers_point(pt)

func _on_tick() -> void :
	var t0: = Time.get_ticks_usec()
	_on_tick_real()
	Bench.padd("party", Time.get_ticks_usec() - t0)

func _on_tick_real() -> void :
	if pw == null:
		return

	var now: = now_ms()
	if part == "prompts":
		if rq_on and pw.invite is Dictionary and _rq.expired():
			pw.expire_invite()
			return
		if pw.invite is Dictionary and float(pw.invite.get("expiresAt", 0)) <= now:
			pw.expire_invite()
			return
		if pw.application is Dictionary and float(pw.application.get("expiresAt", 0)) <= now:
			pw.expire_application()
			return
	var w: = wanted()
	if w != visible:
		refresh()
		return
	if not visible:
		return
	var s: = _signature(now)
	if s != _sigv:
		_sigv = s
		queue_redraw()

func _signature(now: float) -> String:
	if part == "prompts":
		var s: = ""
		if pw.invite is Dictionary:
			s += "i%d" % _secs(pw.invite.get("expiresAt", 0), now)
		if _app_shown():
			s += "a%d" % _secs(pw.application.get("expiresAt", 0), now)
		return s
	var sg: = "%d|%d|" % [pw.target_id(), _pop]
	for m in _others():
		var v: Dictionary = pw.member_vitals(m)
		sg += "%d:%d:%d:%s:%s:%s:" % [int(m.get("entityId", 0)), int(v.hp_pct), int(v.mp_pct), v.dead, _far(m), v.get("unknown", false)]
		for b in _buffs_of(m).slice(0, 4 if _pop < 0 else 99):
			sg += str(b[0]) + ("" if _pop < 0 else ("%d" % int(b[1])))
		sg += ";"
	if _pop >= 0 and now_ms() > _pop_until:
		sg += "x"
	return sg

static func _secs(exp_at, now: float) -> int:
	return maxi(0, int(ceil((float(exp_at) - now) / 1000.0)))

func _far(m: Dictionary) -> bool:
	var e = pw.p104_entity(m)
	if e == null:
		return true
	var mn = main_node()
	if mn == null or mn.get("self_ent") == null:
		return false
	var se = mn.self_ent
	return Vector2(float(e.bx) - float(se.bx), float(e.bz) - float(se.bz)).length() > SHARE_RANGE


func _relayout() -> void :
	if not visible or not is_inside_tree():
		return
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	_css = vs / k
	W = _css.x
	H = _css.y
	_win = Rect2(Vector2.ZERO, vs)
	queue_redraw()

func _draw() -> void :
	var t0: = Time.get_ticks_usec()
	_draw_real()
	Bench.padd("party", Time.get_ticks_usec() - t0)

func _draw_real() -> void :
	_hits.clear()
	_panels.clear()
	_ci = self
	_o = Vector2.ZERO
	if pw == null:
		return
	if part == "frames":
		_draw_frames()
	else:
		_draw_prompts()









const FW: = 116.0
const ROW_FULL: = 31.0
const ROW_MIN: = 19.0
const BUF_RANK: = {"imbue": 1, "stat": 2, "hawk": 3}
var _pop: = -1
var _pop_until: = 0.0

func _band() -> Array:
	var ins: = UiTheme.p_ins_span(get_viewport(), 150.0, _css.y)
	var top: = maxf(6.0, ins.position.y) + 150.0
	var bottom: = _css.y - 290.0
	var right: = _css.x - maxf(6.0, ins.size.x)
	var wleft: = right - 140.0
	if root != null and root.get("top") != null and root.top.has_method("pill_rect"):
		var pr: Rect2 = root.top.pill_rect()
		top = pr.end.y / k + 6.0
		wleft = minf(pr.position.x, root.top.minimap_rect().position.x) / k - 10.0
		var pc = root.get("premium_chip")
		if pc != null and pc.visible:
			var cr: Rect2 = pc.get_global_rect()
			top = maxf(top, cr.end.y / k + 10.0)
			wleft = minf(wleft, cr.position.x / k - 10.0)
	var m = main_node()
	var h = m.get("hud") if m != null else null
	if h != null and h.has_method("_discs"):
		var yb: = INF
		for d in h._discs():
			if str(d[2]) in ["page", "hwan", "devil", "skill", "quick", "attack"]:
				yb = minf(yb, (float(d[0].y) - float(d[1])) / k)
		if yb < INF:
			bottom = yb - 8.0


	var n: = maxi(1, _others().size())
	if bottom - top < n * ROW_MIN + (n - 1) * 2.0:
		top = maxf(6.0, ins.position.y) + 4.0
		right = wleft
	if OS.is_debug_build() and _band_log != "%d|%d|%d" % [top, bottom, right]:
		_band_log = "%d|%d|%d" % [top, bottom, right]
		print("JOBSRO party band top %.1f bottom %.1f right %.1f k %.2f" % [top, bottom, right, k])
	return [top, maxf(top + ROW_MIN, bottom), right]
var _band_log: = ""

func frame_rect(i: int, n: int) -> Rect2:
	if _qpt_ok():
		return _qpt_rect(i, n)
	var b: = _band()
	var avail: float = b[1] - b[0]
	var h: = clampf((avail - (n - 1) * 2.0) / maxf(1.0, float(n)), ROW_MIN, ROW_FULL)
	return Rect2(b[2] - FW, b[0] + i * (h + 2.0), FW, h)


func _buffs_of(m: Dictionary) -> Array:
	var out: Array = []
	var net = get_node_or_null("/root/Net")
	var sn: float = net.server_now() if net != null and net.has_method("server_now") else now_ms()
	for b in (m.get("buffs", []) if m.get("buffs") is Array else []):
		if not (b is Dictionary) or str(b.get("groupId", "")) == "":
			continue
		var exp: = float(b.get("expiresAt", 0)) if b.get("expiresAt") != null else 0.0
		var maint: = bool(b.get("maintained", false)) or exp <= 0.0
		var left: = maxf(0.0, (exp - sn) / 1000.0)
		if not maint and left <= 0.0:
			continue
		out.append([str(b.groupId), left, maint, bool(b.get("allyCast", false)), int(BUF_RANK.get(str(b.get("category", "stat")), 2))])
	out.sort_custom( func(x, y):
		if x[3] != y[3]:
			return x[3]
		if x[4] != y[4]:
			return x[4] < y[4]
		return (INF if x[2] else float(x[1])) > (INF if y[2] else float(y[1])))
	return out

func _buff_tex(g: String) -> Texture2D:
	return root._buff_icon(g) if root != null and root.has_method("_buff_icon") else null

func _buff_name(g: String) -> String:
	var sg = root.get("_skillg") if root != null else null
	return str(sg.get(g, {}).get("name", g)) if sg is Dictionary else g

func _class_tex(m: Dictionary) -> Texture2D:
	if pw != null and pw.has_method("_top_masteries"):
		var tm: Array = pw._top_masteries(m.get("topMasteries", []))
		if not tm.is_empty():
			return pw._mastery_tex(str(tm[0]))
	return null

func _draw_frames() -> void :
	if _qpt_ok():
		_draw_qpt(_others())
		return
	var ms: = _others()
	var lead: = str(pw.party.get("leaderCharId", "")) if pw.party is Dictionary else ""
	var tid: int = pw.target_id()
	var band: = _band()
	for i in ms.size():
		var m: Dictionary = ms[i]
		var r: = frame_rect(i, ms.size())
		if r.end.y > float(band[1]) + 0.5:
			break
		var v: Dictionary = pw.member_vitals(m)
		var eid: = int(m.get("entityId", -1))
		var linkdead: = bool(m.get("linkdead", false))
		var a: = 1.0
		if linkdead:
			a = 0.4
		elif _far(m) or not v.visible:
			a = 0.55
		var fill: = Color(0.035, 0.04, 0.05, 0.62 * a)
		var border: = Color(1, 1, 1, 0.3 * a)
		if v.dead:
			fill = Color(70.0 / 255.0, 10.0 / 255.0, 10.0 / 255.0, 0.72 * a)
			border = Color(201.0 / 255.0, 72.0 / 255.0, 79.0 / 255.0, 0.8 * a)
		var sel: bool = bool(v.visible) and tid == eid
		if sel:
			border = Color(1, 1, 1, 0.95)
		box(r, 3.0, fill, border, 1.0 if sel else 0.5)
		var full: = r.size.y >= ROW_FULL - 0.5

		var pd: = minf(r.size.y - 4.0, 20.0) if full else r.size.y - 4.0
		var pc: = Vector2(r.position.x + 2.0 + pd * 0.5, r.position.y + 2.0 + pd * 0.5)
		_ci.draw_circle(_p(pc), pd * 0.5 * k, Color(0.11, 0.11, 0.12, a))
		var tex = pw._portrait(str(m.get("style", ""))) if pw.has_method("_portrait") else null
		if tex != null:
			_ci.draw_texture_rect(tex, _rc(Rect2(pc - Vector2(pd, pd) * 0.46, Vector2(pd, pd) * 0.92)), false, Color(1, 1, 1, a))
		_ci.draw_arc(_p(pc), pd * 0.5 * k, 0, TAU, 32, Color(1, 1, 1, 0.5 * a), maxf(1.0, 0.7 * k), true)
		var x0: = r.position.x + 4.0 + pd + 3.0
		var xr: = r.end.x - 3.0

		var ct: = _class_tex(m)
		var cs: = 10.0 if full else 9.0
		if ct != null:
			_ci.draw_texture_rect(ct, _rc(Rect2(xr - cs, r.position.y + 2.0, cs, cs)), false, Color(1, 1, 1, a))
			xr -= cs + 2.0

		var fs: = 9.0 if full else 8.5
		var base_y: = r.position.y + 2.0 + fs
		var name_col: = Color(1.0, 1.0, 148.0 / 255.0, a) if not linkdead else Color(0.7, 0.7, 0.72, a)
		var x: = x0
		if str(m.get("charId", "")) == lead:
			crown(Vector2(x, r.position.y + 2.5), 7.0, Color(1, 1, 1, a))
			x += 8.5
		var tail: = " %d" % int(m.get("level", 1)) + p353_tag(m, v)
		var nm: = fit(str(m.get("name", "")), fs, 700, maxf(16.0, xr - x - tw(tail, 7.5)))
		txt(Vector2(x, base_y), nm, fs, name_col, 700)
		txt(Vector2(x + tw(nm, fs, 700), base_y), tail, 7.5, Color(0.85, 0.86, 0.88, 0.7 * a))

		var bufs: = _buffs_of(m)
		var nshow: = mini(bufs.size(), 4 if full else 3)
		var isz: = 9.0 if full else 7.5
		var bx: = x0
		var bw: = r.end.x - 3.0 - bx
		if not full and nshow > 0:
			bw -= nshow * (isz + 1.0) + 1.0
		var by: = r.position.y + 2.0 + fs + 2.5
		var fa: = 0.25 if (v.dead or v.get("unknown", false)) else 1.0
		if p353_ch_only(m, v):
			txt(Vector2(bx, by + 6.0), "CH %d" % p23i_other_channel(m), 8.5, Color(1, 1, 1, 0.85), 700)
			continue
		box(Rect2(bx, by, bw, 3.0), 1.0, Color(0, 0, 0, 0.55 * a))
		if v.hp_pct > 0.0:
			UiTheme.vgrad_bar(self, _rc(Rect2(bx, by, bw * v.hp_pct / 100.0, 3.0)), Color(UiTheme.HP_A, fa * a), Color(UiTheme.HP_B, fa * a), 0.0)
		if v.has_mp:
			box(Rect2(bx, by + 4.0, bw, 2.0), 1.0, Color(0, 0, 0, 0.55 * a))
			if v.mp_pct > 0.0:
				UiTheme.vgrad_bar(self, _rc(Rect2(bx, by + 4.0, bw * v.mp_pct / 100.0, 2.0)), Color(UiTheme.MP_A, fa * a), Color(UiTheme.MP_B, fa * a), 0.0)

		var ix: = (bx) if full else (bx + bw + 2.0)
		var iy: = (by + 7.5) if full else (by - 1.0)
		for j in nshow:
			var bt: = _buff_tex(str(bufs[j][0]))
			var ir: = Rect2(ix + j * (isz + 1.5), iy, isz, isz)
			if bt != null:
				_ci.draw_texture_rect(bt, _rc(ir), false, Color(1, 1, 1, a))
			else:
				box(ir, 1.0, Color(1, 1, 1, 0.15 * a))
			if bool(bufs[j][3]):
				box(ir, 1.0, Color(0, 0, 0, 0), Color(1, 1, 1, 0.7 * a), 0.5)
		if full and bufs.size() > nshow:
			txt(Vector2(ix + nshow * (isz + 1.5) + 1.0, iy + isz - 1.0), "+%d" % (bufs.size() - nshow), 7.5, Color(1, 1, 1, 0.6 * a))
		_panels.append(_rc(r))
		hit_add(r, "card:%d" % eid)
	if _pop >= 0:
		_draw_pop(ms)


func _draw_pop(ms: Array) -> void :
	var m: = {}
	var row: = -1
	for i in ms.size():
		if int(ms[i].get("entityId", -1)) == _pop:
			m = ms[i]
			row = i
	if m.is_empty() or now_ms() > _pop_until:
		_pop = -1
		return
	var bufs: = _buffs_of(m)
	var sts: Array = m.get("statuses", []) if m.get("statuses") is Array else []
	var lines: = maxi(1, bufs.size()) + sts.size()
	var pw_: = 170.0
	var ph: = 22.0 + lines * 15.0 + 6.0
	var fr: = frame_rect(row, ms.size())
	var y: = clampf(fr.position.y, 6.0, _css.y - ph - 6.0)
	var r: = Rect2(fr.end.x + 4.0, y, pw_, ph) if _qpt_ok() else Rect2(fr.position.x - pw_ - 4.0, y, pw_, ph)
	box(r, 4.0, Color(0.05, 0.055, 0.065, 0.94), Color(1, 1, 1, 0.45), 0.75)
	txt(Vector2(r.position.x + 7.0, r.position.y + 14.0), fit("%s · Lv %d" % [str(m.get("name", "")), int(m.get("level", 1))], 10.0, 700, pw_ - 14.0), 10.0, Color.WHITE, 700)
	var yy: = r.position.y + 22.0
	if bufs.is_empty():
		txt(Vector2(r.position.x + 7.0, yy + 10.0), "No buffs", 9.0, UiTheme.TEXT_DIM)
		yy += 15.0
	for b in bufs:
		var bt: = _buff_tex(str(b[0]))
		if bt != null:
			_ci.draw_texture_rect(bt, _rc(Rect2(r.position.x + 7.0, yy + 1.0, 12.0, 12.0)), false)
		var left: = "active" if bool(b[2]) else _fmt_left(float(b[1]))
		var lw: = tw(left, 8.5)
		txt(Vector2(r.position.x + 23.0, yy + 10.5), fit(_buff_name(str(b[0])), 9.0, 400, pw_ - 34.0 - lw), 9.0, UiTheme.TEXT)
		txt(Vector2(r.end.x - 7.0 - lw, yy + 10.5), left, 8.5, UiTheme.TEXT_DIM)
		yy += 15.0
	for st in sts:
		if st is Dictionary:
			txt(Vector2(r.position.x + 7.0, yy + 10.5), "● " + str(st.get("code", "?")).to_upper(), 9.0, DANGER)
			yy += 15.0
	_panels.append(_rc(r))
	hit_add(r, "pop")

static func _fmt_left(s: float) -> String:
	var t: = int(ceil(s))
	if t >= 3600:
		return "%dh %dm" % [t / 3600, (t % 3600) / 60]
	if t >= 60:
		return "%dm %ds" % [t / 60, t % 60]
	return "%ds" % t





var _tx: = -1.0

func _draw_prompts() -> void :
	var has_c: bool = pw.create_dialog is Dictionary
	p_prompt_raise(has_c or pw.invite is Dictionary or _app_shown())
	var side: bool = has_c and (pw.invite is Dictionary or _app_shown())
	var y: = 104.0
	if has_c:
		var cw: = _create_w()
		var ch: = _create_h(cw)
		var cx: = maxf(136.0, roundf(_css.x * 0.5 - cw - 4.0))
		_tx = cx if side else -1.0
		_draw_create(clampf(90.0, 4.0, maxf(4.0, _css.y - ch - 4.0)))
		_tx = cx + cw + 8.0 if side else -1.0
	if pw.invite is Dictionary:
		y = _draw_invite(y) + 8.0
	if _app_shown():
		_draw_application(y if side else maxf(y, 150.0))
	_tx = -1.0

func _toast_box(y: float, w: float, h: float) -> Rect2:
	var r: = Rect2(_tx if _tx >= 0.0 else minf(136.0, maxf(4.0, _css.x - w - 4.0)), y, w, h)
	box(r, 8.0, UiTheme.BG, PANEL_BORDER)
	_panels.append(_rc(r))
	hit_add(r, "toast")
	return r


func _bold_line(x: float, y: float, maxw: float, bold: String, rest: String, fs: float, icon_race: = "", draw: = true) -> int:
	var bw: = tw(bold, fs, 700)
	var ix: = 0.0
	if icon_race != "":
		ix = fs + 6.0
	var first_w: = maxf(10.0, maxw - bw - ix - tw(" ", fs))
	var words: = rest.split(" ", false)
	var l1: = ""
	var i: = 0
	while i < words.size():
		var cand: String = words[i] if l1 == "" else l1 + " " + words[i]
		if tw(cand, fs) > first_w:
			break
		l1 = cand
		i += 1
	var remain: = ""
	while i < words.size():
		remain += (" " if remain != "" else "") + words[i]
		i += 1
	var lines: = wrap_text(remain, fs, 400, maxw) if remain != "" else PackedStringArray()
	if draw:
		txt(Vector2(x, y), bold, fs, UiTheme.TEXT, 700)
		var cx: = x + bw + tw(" ", fs)
		if icon_race != "":
			race_icon(Vector2(cx, y - fs * 0.95), fs + 2.0, icon_race)
			cx += ix
		txt(Vector2(cx, y), l1, fs, UiTheme.TEXT_DIM)
		for li in lines.size():
			txt(Vector2(x, y + (li + 1) * (fs + 4.0)), lines[li], fs, UiTheme.TEXT_DIM)
	return 1 + lines.size()

func _draw_invite(y: float) -> float:
	if rq_on:
		return _rq_draw_party(y)
	var inv: Dictionary = pw.invite
	var w: = minf(210.0, _css.x - 16.0)
	var rest: = "(Lv %d) invites you to a party (%d/%d)" % [int(inv.get("fromLevel", 1)), int(inv.get("partySize", 1)), int(inv.get("partyCap", 8)) if inv.get("partyCap") != null else 8]
	var n: = _bold_line(0, 0, w - 24.0, str(inv.get("fromName", "")), rest, 12.0, "", false)
	var h: = 12.0 + n * 16.0 + 18.0 + 32.0 + 12.0
	var r: = _toast_box(y, w, h)
	_bold_line(r.position.x + 12.0, y + 12.0 + 12.0, w - 24.0, str(inv.get("fromName", "")), rest, 12.0)
	var my: = y + 12.0 + n * 16.0 + 12.0
	txt(Vector2(r.position.x, my), "Expires in %ds" % _secs(inv.get("expiresAt", 0), now_ms()), 11.0, UiTheme.TEXT_OFF, 400, HORIZONTAL_ALIGNMENT_CENTER, w)
	_actions(r, r.end.y - 12.0 - 32.0, "inv_yes", "Accept", "inv_no", "Decline", "")
	return r.end.y

func _draw_application(y: float) -> float:
	var ap: Dictionary = pw.application
	var w: = minf(210.0, _css.x - 16.0)
	var rest: = "(Lv %d) wants to join your party" % int(ap.get("level", 1))
	var race: = "european" if str(ap.get("race", "")) == "european" else "chinese"
	var n: = _bold_line(0, 0, w - 24.0, str(ap.get("name", "")), rest, 12.0, race, false)
	var h: = 12.0 + n * 16.0 + 18.0 + 32.0 + 12.0
	var r: = _toast_box(y, w, h)
	_bold_line(r.position.x + 12.0, y + 12.0 + 12.0, w - 24.0, str(ap.get("name", "")), rest, 12.0, race)
	var my: = y + 12.0 + n * 16.0 + 12.0
	txt(Vector2(r.position.x, my), "Expires in %ds" % _secs(ap.get("expiresAt", 0), now_ms()), 11.0, UiTheme.TEXT_OFF, 400, HORIZONTAL_ALIGNMENT_CENTER, w)
	_actions(r, r.end.y - 12.0 - 32.0, "app_yes", "Accept", "app_no", "Decline", "")
	return r.end.y

const LTP_HINT: = "Long Term Party — 4 members max; +10% XP/SP while the party is full"
const CREATE_HINT: = "Share settings are permanent for the life of the party."
const THEN_INVITE: = "The party starts when the player accepts your invite."

func _create_w() -> float:
	return minf(320.0, _css.x - 16.0)

func _create_lines(iw: float) -> Array:
	var ltp: = not exp_on and not item_on
	var pend: bool = pw.create_dialog.get("pendingInviteTargetId") != null
	return [wrap_text(LTP_HINT, 11.0, 700, iw) if ltp else PackedStringArray(), wrap_text(CREATE_HINT, 11.0, 400, iw), 
		wrap_text(THEN_INVITE, 11.0, 400, iw) if pend else PackedStringArray()]

func _create_h(w: float) -> float:
	var ls: = _create_lines(w - 24.0)
	return 12.0 + 20.0 + 30.0 * 3.0 + 4.0 + ((ls[0] as PackedStringArray).size() + (ls[1] as PackedStringArray).size() + (ls[2] as PackedStringArray).size()) * 15.0 + 10.0 + 32.0 + 12.0

func _draw_create(y: float) -> float:
	var w: = _create_w()
	var iw: = w - 24.0
	var ls: = _create_lines(iw)
	var l_ltp: PackedStringArray = ls[0]
	var l_hint: PackedStringArray = ls[1]
	var l_inv: PackedStringArray = ls[2]
	var h: = _create_h(w)
	var r: = _toast_box(y, w, h)
	var x: = r.position.x + 12.0
	var cy: = y + 12.0
	var p211_inv: bool = pw.create_dialog.get("pendingInviteTargetId") != null
	txt(Vector2(x, cy + 13.0), "Party invite" if p211_inv else "Create a party", 13.0, UiTheme.TEXT, 700)
	cy += 20.0
	check(Rect2(x, cy, iw, 30.0), "chk_exp", "EXP share", exp_on)
	cy += 30.0
	check(Rect2(x, cy, iw, 30.0), "chk_item", "Item share", item_on)
	cy += 30.0
	check(Rect2(x, cy, iw, 30.0), "chk_members", "Members can invite", members_on)
	cy += 34.0
	for ln in l_ltp:
		txt(Vector2(x, cy + 11.0), ln, 11.0, UiTheme.TEXT, 700)
		cy += 15.0
	for ln in l_hint:
		txt(Vector2(x, cy + 11.0), ln, 11.0, UiTheme.TEXT_DIM)
		cy += 15.0
	for ln in l_inv:
		txt(Vector2(x, cy + 11.0), ln, 11.0, UiTheme.TEXT_DIM)
		cy += 15.0
	_actions(r, r.end.y - 12.0 - 32.0, "create_ok", "Invite" if p211_inv else "Create party", "create_cancel", "Cancel", "primary")
	return r.end.y

func _actions(r: Rect2, y: float, a_id: String, a_lbl: String, b_id: String, b_lbl: String, a_variant: String) -> void :
	var bw: = minf(116.0, (r.size.x - 28.0) * 0.5)
	var x0: = r.position.x + (r.size.x - bw * 2.0 - 8.0) * 0.5
	button(Rect2(x0, y, bw, 32.0), a_id, a_lbl, a_variant)
	button(Rect2(x0 + bw + 8.0, y, bw, 32.0), b_id, b_lbl)


func _on_tap(id: String) -> void :
	match id:
		"inv_yes", "rqp_yes": pw.respond_invite(true)
		"inv_no", "rqp_no": pw.respond_invite(false)
		"app_yes": pw.respond_application(true)
		"app_no": pw.respond_application(false)
		"chk_exp":
			exp_on = not exp_on
			queue_redraw()
		"chk_item":
			item_on = not item_on
			queue_redraw()
		"chk_members":
			members_on = not members_on
			queue_redraw()
		"create_ok":
			var e: = exp_on
			var it: = item_on
			pw.set("members_invite", members_on)
			reset_create()
			pw.create_party(e, it)
		"create_cancel":
			reset_create()
			pw.cancel_create()
		_:
			if id == "qtab":
				qpt_expanded = not qpt_expanded
				scroll = 0.0
				_pop = -1
				queue_redraw()
			elif id == "pop":
				_pop = -1
				queue_redraw()
			elif id.begins_with("card:"):
				var eid: = int(id.substr(5))
				_select(eid)
				_pop = -1
				queue_redraw()

func _select(eid: int) -> void :
	if pw.entity(eid) == null:
		return
	var m = main_node()
	if m == null:
		return
	if m.has_method("_select"):
		m._select(eid)
	else:
		m.set("target_id", eid)
	_sigv = ""
	_on_tick()












const QPT_W: = 122.0
const QPT_PITCH: = 44.0
const QPT_NAME: = 9.0
const STRIP_BAR: = 46.0
const TAB_W: = 16.0
const PFrame: = preload("res://scripts/ui/player_frame_orig.gd")
const HdUiQ: = preload("res://scripts/ui/hd_ui.gd")
static var qpt_expanded: = false

func _qpt_ok() -> bool:
	return HdUiQ.skin("qpt/slot") != null

func _qpt_band() -> Array:
	var ins: = UiTheme.p_ins_span(get_viewport(), 90.0, _css.y)
	var top: = maxf(6.0, ins.position.y) + 90.0
	var left: = maxf(6.0, ins.position.x)
	if root != null and root.get("top") != null:
		var t = root.top
		if t.has_method("L"):
			left = float(t.L())


		top = 6.0 + float(load("res://scripts/ui/player_frame_orig.gd").css_size().y) + 6.0
		var pw = root.windows.get("pet") if root.get("windows") is Dictionary else null
		if pw != null and pw.get("minis") != null and pw.minis.visible and pw.has_method("_mini_items"):
			for it in pw._mini_items():
				top = maxf(top, (it[0] as Rect2).end.y / k + 4.0)
	var bottom: = _css.y - 120.0
	var m = main_node()
	var h = m.get("hud") if m != null else null
	if h != null and h.has_method("_joy_rect"):
		bottom = (h._joy_rect() as Rect2).position.y / k - 6.0
	return [top, maxf(top + 30.0, bottom), left]

func _row_h() -> float:
	var b: = _qpt_band()
	return clampf((float(b[1]) - float(b[0])) / 8.0, 14.0, 26.0)

func _qpt_s() -> float:
	return float(PFrame.CSS_SCALE)

func _qpt_rect(i: int, _n: int) -> Rect2:
	var b: = _qpt_band()
	if not qpt_expanded:
		var rh: = _row_h()
		return Rect2(float(b[2]), float(b[0]) + i * rh, _strip_w(), rh)
	var s: = _qpt_s()
	return Rect2(float(b[2]), float(b[0]) + i * QPT_PITCH * s - scroll, QPT_W * s, 40.0 * s)

func _strip_w() -> float:
	return 4.0 + (_row_h() - 4.0) + 4.0 + STRIP_BAR + 4.0

func _qtex(key: String) -> Texture2D:
	return HdUiQ.skin("qpt/" + key)

func _qpt_far_tier(m: Dictionary, v: Dictionary) -> int:
	if not bool(v.get("visible", false)):
		return 100
	var e = pw.p104_entity(m)
	var mn = main_node()
	if e == null or mn == null or mn.get("self_ent") == null:
		return 100
	var d: = Vector2(float(e.bx) - float(mn.self_ent.bx), float(e.bz) - float(mn.self_ent.bz)).length() / SHARE_RANGE
	if d < 0.5:
		return 0
	return clampi(int(floor(d * 10.0)) * 10, 50, 100)

func _draw_qpt(ms: Array) -> void :
	qpt_expanded = true
	var b: = _qpt_band()
	var n: = ms.size()
	if list == null:
		make_list()
	if not qpt_expanded:
		list.visible = false
		var rh: = _row_h()
		var sr: = Rect2(float(b[2]), float(b[0]), _strip_w(), rh * n)
		box(sr, 4.0, Color(0.03, 0.035, 0.045, 0.45))
		for i in n:
			_draw_row(ms[i], _qpt_rect(i, n))
		_panels.append(_rc(sr))
		_draw_tab(Rect2(sr.end.x, sr.position.y, TAB_W, minf(maxf(sr.size.y, 24.0), 40.0)), "›")
	else:
		var s: = _qpt_s()
		var colh: = minf(float(b[1]) - float(b[0]), mini(n, P212_ROWS) * QPT_PITCH * s)
		list_rect = Rect2(float(b[2]) - 4.0, float(b[0]) - 4.0, QPT_W * s + 8.0, colh + 8.0)
		content_h = n * QPT_PITCH * s + 8.0
		scroll = clampf(scroll, 0.0, max_scroll())
		list.position = list_rect.position * k
		list.size = list_rect.size * k
		list.visible = true
		list.queue_redraw()
		_panels.append(_rc(list_rect))
	if _pop >= 0:
		_draw_pop(ms)

func _draw_list() -> void :
	if pw == null or not qpt_expanded:
		return
	var ms: = _others()
	var lead: = str(pw.party.get("leaderCharId", "")) if pw.party is Dictionary else ""
	for i in ms.size():
		var r: = _qpt_rect(i, ms.size())
		r.position.y += scroll
		_draw_slot(ms[i], r, _qpt_s(), lead)

func _draw_tab(r: Rect2, glyph: String) -> void :
	box(r, 4.0, Color(0.03, 0.035, 0.045, 0.7) if _down != "qtab" else Color(0.2, 0.2, 0.22, 0.85), Color(1, 1, 1, 0.35), 0.75)
	txt(Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 14.0)), glyph, 14.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var hr: = Rect2(r.position.x, r.position.y, maxf(r.size.x, 30.0 / k), maxf(r.size.y, 40.0 / k))
	_panels.append(_rc(hr))
	hit_add(hr, "qtab")


func _draw_row(m: Dictionary, r: Rect2) -> void :
	var v: Dictionary = pw.member_vitals(m)
	var eid: = int(m.get("entityId", -1))
	var a: = 0.4 if bool(m.get("linkdead", false)) else (0.55 if not v.visible else 1.0)
	var mod: = Color(1, 1, 1, a)
	var d: = r.size.y - 4.0
	var fr: = Rect2(r.position.x + 4.0, r.position.y + 2.0, d, d)
	_face(m, v, _rc(fr), mod)
	var br: = Rect2(fr.end.x + 4.0, r.get_center().y - 2.0, STRIP_BAR, 4.0)
	if p353_ch_only(m, v):
		txt(Vector2(br.position.x, br.position.y + 5.0), "CH %d" % p23i_other_channel(m), 9.0, Color(1, 1, 1, 0.85), 700)
	else:
		box(br, 1.0, Color(0, 0, 0, 0.6 * a))
		_qfill(_qtex("qpt_hp"), _rc(br), float(v.hp_pct) / 100.0, Color(1, 1, 1, a * (0.25 if (v.dead or v.get("unknown", false)) else 1.0)))
	var hh: = maxf(r.size.y, 40.0 / k)
	hit_add(Rect2(r.position.x, r.get_center().y - hh * 0.5, r.size.x, hh), "card:%d" % eid)


func _face(m: Dictionary, v: Dictionary, fr: Rect2, mod: Color) -> void :
	var face: = _qtex("qpt_face")
	if face:
		_ci.draw_texture_rect(face, fr, false, mod)
	var tex = pw._portrait(str(m.get("style", ""))) if pw.has_method("_portrait") else null
	if tex != null:
		_ci.draw_texture_rect(tex, fr.grow( - fr.size.x * 0.035), false, mod)
	var ft: = _qpt_far_tier(m, v)
	if ft >= 50:
		var ov: = _qtex("qpt_face_faraway_%d" % ft)
		if ov:
			_ci.draw_texture_rect(ov, fr, false, mod)
	if v.dead or float(v.hp_pct) < 30.0:
		var wt: = _qtex("qpt_face_warning")
		if wt:
			_ci.draw_texture_rect(wt, fr, false, mod)
	if bool(v.visible) and pw.target_id() == int(m.get("entityId", -1)):
		var st: = _qtex("qpt_face_select")
		if st:
			_ci.draw_texture_rect(st, fr, false)


func _draw_slot(m: Dictionary, r: Rect2, s: float, lead: String) -> void :
	var v: Dictionary = pw.member_vitals(m)
	var eid: = int(m.get("entityId", -1))
	var a: = 0.4 if bool(m.get("linkdead", false)) else (0.55 if not v.visible else 1.0)
	var mod: = Color(1, 1, 1, a)
	var P: = func(x: float, y: float, w: float, h: float) -> Rect2: return _rc(Rect2(r.position + Vector2(x, y) * s, Vector2(w, h) * s))
	var plate: = _qtex("slot")
	if plate:
		_ci.draw_texture_rect(plate, P.call(0.0, 0.0, 122.0, 40.0), false, mod)
	_face(m, v, P.call(6.0, 6.0, 28.0, 28.0), mod)
	if bool(v.visible) and pw.target_id() == eid:
		var gs: = _qtex("qpt_grope_select")
		if gs:
			_ci.draw_texture_rect(gs, P.call(-3.0, -4.0, 132.0, 48.0), false)
	var race: = p367_race(m)
	var rm: = _qtex("com_kindred_china16") if race == "chinese" else null
	if rm:
		_ci.draw_texture_rect(rm, P.call(-2.0, 2.0, 16.0, 16.0), false, mod)
	else:
		var rt: = race_tex(race, 16.0 * s * k)
		if rt != null:
			_ci.draw_texture_rect(rt, P.call(-2.0, 2.0, 16.0, 16.0), false, mod)
	if str(m.get("charId", "")) == lead:
		var ct: = _qtex("com_pt_leader")
		if ct:
			_ci.draw_texture_rect(ct, P.call(28.0, 2.0, 12.0, 12.0), false, mod)
	var nr: Rect2 = P.call(43.0, 5.0, 73.0, 14.0)
	var fs: = maxf(QPT_NAME * s, 11.0 / k)
	var p353_t: = p353_tag(m, v).strip_edges()
	var p353_w: = (tw(p353_t, 9.0, 700) + 4.0) if p353_t != "" else 0.0
	var nm: = fit(str(m.get("name", "")), fs, 700, nr.size.x / k - p353_w)
	UiTheme.text(_ci, Vector2(nr.position.x, UiTheme.baseline(nr.position.y, nr.size.y, fs * k)), nm, fs * k, 
		Color(1, 1, 1, a) if not v.dead else Color(1, 0.6, 0.6, a), 700, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
	if p353_t != "":
		UiTheme.text(_ci, Vector2(nr.position.x, UiTheme.baseline(nr.position.y, nr.size.y, 9.0 * k)), p353_t, 9.0 * k, Color(1, 1, 1, 0.85 * a), 700, HORIZONTAL_ALIGNMENT_RIGHT, nr.size.x)
	var fa: = 0.25 if (v.dead or v.get("unknown", false)) else 1.0
	var p23i_ch: = p23i_other_channel(m) if p353_ch_only(m, v) else -1
	if p23i_ch > 0:
		var cr: Rect2 = P.call(42.0, 22.0, 76.0, 12.0)
		UiTheme.text(_ci, Vector2(cr.position.x, UiTheme.baseline(cr.position.y, cr.size.y, 10.0 * k)), "CH %d" % p23i_ch, 10.0 * k, Color(1, 1, 1, 0.85), 700)
	else:
		_qfill(_qtex("qpt_hp"), P.call(42.0, 24.0, 76.0, 4.0), float(v.hp_pct) / 100.0, Color(1, 1, 1, a * fa))
	if v.has_mp and p23i_ch <= 0:
		_qfill(_qtex("qpt_mp"), P.call(42.0, 30.0, 76.0, 4.0), float(v.mp_pct) / 100.0, Color(1, 1, 1, a * fa))
	var hh: = maxf(QPT_PITCH * s, 40.0 / k)
	hit_add(Rect2(r.position.x, r.position.y + (QPT_PITCH * s - hh) * 0.5, r.size.x, hh), "card:%d" % eid)

func _qfill(t: Texture2D, r: Rect2, f: float, mod: Color) -> void :
	f = clampf(f, 0.0, 1.0)
	if t == null or f <= 0.0:
		return
	var ts: = t.get_size()
	_ci.draw_texture_rect_region(t, Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Rect2(Vector2.ZERO, Vector2(ts.x * f, ts.y)), mod)




func p23i_other_channel(m: Dictionary) -> int:
	if not bool(m.get("online", true)) or bool(m.get("linkdead", false)):
		return -1
	var ch = m.get("channel")
	if not (ch is float or ch is int):
		return -1
	var c: = int(ch)
	return c if c > 0 and c != int(Net.channel) else -1


const P212_ROWS: = 3





func p353_ch_only(m: Dictionary, v: Dictionary) -> bool:
	return p23i_other_channel(m) > 0 and bool(v.get("unknown", true))

func p353_tag(m: Dictionary, v: Dictionary) -> String:
	var ch: = p23i_other_channel(m)
	return (" CH%d" % ch) if ch > 0 and not bool(v.get("unknown", true)) else ""





const ReqBox: = preload("res://scripts/ui/req_box.gd")
static var rq_on: = true
var _rq = ReqBox.new("party")
var _rq_idx: = -1

static func _flag(d: Dictionary, keys: Array):
	for kk in keys:
		if d.has(kk) and d[kk] != null:
			return d[kk]
	return null

func _rq_draw_party(y: float) -> float:
	var inv: Dictionary = pw.invite
	_rq.touch(str(inv.get("fromCharId", "")) + "|" + str(inv.get("expiresAt", "")) + "|" + str(inv.get("fromName", "")))
	var es = _flag(inv, ["expShare", "exp_share", "expMode"])
	var isv = _flag(inv, ["itemShare", "item_share", "itemMode"])
	var mi = _flag(inv, ["membersInvite", "memberInvite", "anyoneInvite", "membersCanInvite", "joinAnyone"])
	var spec: = {"title": "Confirmation window", 
		"lines": ["[%s] sent you  party invite." % str(inv.get("fromName", "")), "Accept party invitation?"], 
		"exp": null if es == null else ("Exp Auto Share" if bool(es) else "Exp Free-For-All"), 
		"item": null if isv == null else ("Item Auto Share" if bool(isv) else "Item Free-For-All"), 
		"members": mi != null and bool(mi), "yes": "Accept", "no": "Refuse"}
	var rb: Rect2 = _rq.rect(_css)
	var down: = _down.trim_prefix("rqp_") if _down.begins_with("rqp_") else ""
	var hits: Array = _rq.draw(self, Rect2(rb.position + _o / k, rb.size), k, spec, down)
	_panels.append(_rc(rb))
	for h in hits:
		hit_add(h[0], "rqp_" + str(h[1]))
	return y

func _gui_input(ev: InputEvent) -> void :
	if rq_on and ev is InputEventScreenTouch and ev.pressed and _rq_idx == -1 and hit_at(ev.position) == "rqp_title":
		_rq_idx = ev.index
		_rq.drag_begin(ev.position, _css)
		accept_event()
		return
	if _rq_idx != -1:
		if ev is InputEventScreenDrag and ev.index == _rq_idx:
			if _rq.drag_move(ev.position, k, _css):
				queue_redraw()
			accept_event()
			return
		if ev is InputEventScreenTouch and not ev.pressed and ev.index == _rq_idx:
			_rq_idx = -1
			_rq.drag_end()
			queue_redraw()
			accept_event()
			return
	super._gui_input(ev)
var members_on: = false






var p_raised_from: = -1

func p_prompt_raise(want: bool) -> void :
	var par: = get_parent()
	if par == null:
		return
	if want and get_index() < par.get_child_count() - 1:
		if p_raised_from < 0:
			p_raised_from = get_index()
		par.move_child.call_deferred(self, -1)
	elif not want and p_raised_from >= 0:
		var back: = mini(p_raised_from, par.get_child_count() - 1)
		p_raised_from = -1
		par.move_child.call_deferred(self, back)
