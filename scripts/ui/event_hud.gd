extends Control





















const BANNER_MS: = 4500.0
const FADE_MS: = 600.0

var ctf = null
var k: = 2.0
var _css: = Vector2(820, 360)
var _banners: Array = []
var _tick: Timer
var _hits: Array = []
var _down: = ""
var _buff_tex: Texture2D = null
var _cols: = {}
var _dead_since: = -1.0

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tick = Timer.new()
	_tick.one_shot = false
	_tick.timeout.connect(_refresh)
	add_child(_tick)
	var d: Dictionary = ctf.data()
	for t in ["red", "blue"]:
		_cols[t] = Color(str(d.get("teamColors", {}).get(t, "#ffffff")))
	var bp: = str(d.get("icons", {}).get("buff", ""))
	if bp != "" and ResourceLoader.exists(bp):
		_buff_tex = load(bp)
	ctf.changed.connect( func(_w): _refresh())
	get_viewport().size_changed.connect(_refresh)
	_refresh()

func team_col(t: String) -> Color:
	return _cols.get(t, UiTheme.TEXT)

func push_banner(s: String) -> void :
	if s.strip_edges() == "":
		return
	if p214_recent(s):
		return
	var p214_ur = ctf.root if ctf != null and ctf.get("root") != null else null
	if p214_ur != null and str(p214_ur.get("_toast")) == s and Time.get_ticks_msec() - int(p214_ur.get("p214_toast_at")) < 1500:
		return
	_banners.append({"text": s, "until": Time.get_ticks_msec() + BANNER_MS})
	while _banners.size() > 3:
		_banners.pop_front()
	_refresh()


func covers_touch(pos: Vector2) -> bool:
	return visible and _hit_at(pos) != ""

func _hit_at(pos: Vector2) -> String:
	for h in _hits:
		if (h[0] as Rect2).has_point(pos):
			return str(h[1])
	return ""

func _input(ev: InputEvent) -> void :
	if not visible or _hits.is_empty():
		return
	var pos: = Vector2(-1, -1)
	var pressed: = false
	if ev is InputEventScreenTouch:
		pos = ev.position
		pressed = ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		pos = ev.position
		pressed = ev.pressed
	else:
		return
	var h: = _hit_at(pos)
	if pressed:
		_down = h
		if h != "":
			queue_redraw()
		return
	var was: = _down
	_down = ""
	if h == "" or h != was:
		if was != "":
			queue_redraw()
		return
	queue_redraw()
	match h:
		"chip":
			ctf.open_window()
		"flag":
			ctf.take_flag()
		"score_board":
			p_board_open = not p_board_open
		_:
			if h.begins_with("areg:"):
				ctf.register(h.substr(5))
				_announce_off[h.substr(5)] = true
			elif h.begins_with("aoff:"):
				_announce_off[h.substr(5)] = true
			_refresh()

func _queue_line() -> String:
	if ctf == null or ctf.in_match:
		return ""
	for e in ctf.events:
		if bool(e.get("me", false)) and str(e.get("state", "")) != "running":
			var nm: = str(e.get("name", "")) if str(e.get("name", "")) != "" else str(ctf.type_name(str(e.get("type", ""))))
			var s: = "%s · Registered" % nm
			if int(e.get("count", 0)) > 0:
				s += " (%d)" % int(e.get("count", 0))
			var at: = float(e.get("starts_at", 0.0))
			if at > 0.0 and at - ctf.now_ms() > 0.0:
				s += " · " + fmt(at - ctf.now_ms())
			return s
	return ""

func _refresh() -> void :
	k = UiTheme.k(get_viewport())
	_css = get_viewport_rect().size / k
	var now: = Time.get_ticks_msec()
	while not _banners.is_empty() and now > float(_banners[0].until):
		_banners.pop_front()
	if ctf != null:
		while not ctf.feed.is_empty() and now > float(ctf.feed[0].until):
			ctf.feed.pop_front()
	var m = ctf.main if ctf != null else null
	var dead: bool = m != null and m.get("self_ent") != null and bool(m.self_ent.dead)
	if dead and now - float(ctf.get("p_revived_at")) < P_REVIVED_HOLD_MS:
		dead = false
	if dead and _dead_since < 0.0:
		_dead_since = now
	elif not dead:
		_dead_since = -1.0
	var show: bool = ctf != null and (ctf.in_match or not _banners.is_empty() or _queue_line() != "" or not ctf.feed.is_empty()
		or _announce_open() or (dead and ctf.in_arena) or p20zq_live()
		or float(ctf.p20zn_protect_until) > ctf.now_ms())
	visible = show and _in_world()
	var fading: = false
	for b in _banners:
		if float(b.until) - now < FADE_MS:
			fading = true
	if not visible:
		_tick.stop()
		_hits.clear()
	elif fading:
		_want_tick(0.1)
	elif ctf.in_match or not _banners.is_empty() or not ctf.feed.is_empty():
		_want_tick(0.1 if not ctf.p213_my_channel().is_empty() else 0.5)
	else:
		_want_tick(1.0)
	queue_redraw()

func _want_tick(s: float) -> void :
	if _tick.is_stopped() or absf(_tick.wait_time - s) > 0.001:
		_tick.wait_time = s
		_tick.start()

func _in_world() -> bool:
	var m = ctf.main if ctf != null else null
	return m != null and bool(m.get("online")) and m.get("self_ent") != null and not bool(m.get("_loading"))

static func fmt(ms: float) -> String:
	var s: = maxi(0, int(ceil(ms / 1000.0)))
	return "%d:%02d" % [s / 60, s % 60]


func _r(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(x * k, y * k, w * k, h * k)

func _t(x: float, y: float, s: String, fs: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, w: = -1.0) -> void :
	UiTheme.text(self, Vector2(x * k, y * k), s, fs * k, col, weight, align, w * k if w > 0.0 else -1.0, true)

func _plate(x: float, y: float, w: float, h: float) -> void :
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, _r(x, y, w, h), k):
		UiTheme.rrect(self, _r(x, y, w, h), 10.0 * k, Color(0.039, 0.047, 0.063, 0.62), UiTheme.LINE_SOFT, maxf(1.0, 0.8 * k))

func _draw() -> void :
	_hits.clear()
	if ctf == null:
		return
	var cx: = _css.x * 0.5
	var y: = _top_y()
	_p20zq_draw()
	if _p20zn_draw():
		_draw_banners(cx, 150.0)
		return
	if ctf.in_match:
		if ctf.match_type() == ctf.TYPE_SURVIVAL:
			y = _draw_survival(cx, y)
			_rank_h = 0.0
		else:
			y = _draw_teams(cx, y)
		y = _draw_self_line(cx, y)
		y = p213_draw_channel(cx, y)
		y = _draw_action(cx, y)
	else:
		var q: = _queue_line()
		if q != "":
			var w: = minf(_css.x - 16.0, UiTheme.text_w(q, 10.0 * k, 700) / k + 24.0)
			var r: = _r(cx - w * 0.5, y + 2.0, w, 22.0)
			UiTheme.rrect(self, r, 11.0 * k, Color(0.12, 0.125, 0.14, 0.8) if _down == "chip" else UiTheme.BG_SOFT, UiTheme.LINE, maxf(1.0, 0.8 * k))
			_t(cx - w * 0.5, UiTheme.baseline(y + 2.0, 22.0, 10.0), q, 10.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, w)
			_hits.append([r, "chip"])
			y += 30.0
	if not (ctf.in_match and ctf.match_type() == ctf.TYPE_SURVIVAL):
		_draw_feed()
	_draw_banners(cx, maxf(y + 6.0, 150.0) if ctf.in_match else y + 4.0)

func _timer_text() -> String:
	var left: float = ctf.timer_left()
	match str(ctf.game.get("state", "")):
		"camp":
			return "Start " + fmt(left)
		"sudden_death":
			return "SD " + fmt(left)
		"ended":
			return "--:--"
	return fmt(left)

func _flag_line(f: Dictionary) -> Array:
	var now: float = ctf.now_ms()
	var st: = str(f.get("state", ""))
	match st:
		"white":
			return ["on the white pole", UiTheme.TEXT_DIM]
		"home":
			return ["home", UiTheme.TEXT_DIM]
		"carried":
			var cid: = str(f.get("carrier", ""))
			var s: String = str(ctf.name_of_char(cid))
			var ce: = float(f.get("carry_ends_at", 0.0))
			if ce > now:
				s += " " + fmt(ce - now)
			return [s, team_col(str(ctf.team_of_char(cid)))]
		"dropped":
			var s2: = "dropped"
			var ra: = float(f.get("returns_at", 0.0))
			if ra > now:
				s2 += " " + fmt(ra - now)
			return [s2, UiTheme.TEXT]
		"pole":
			var p: = str(f.get("pole", ""))
			return ["on the %s pole" % p.capitalize(), team_col(p)]
	return [st, UiTheme.TEXT_DIM]

func _draw_teams(cx: float, y: float) -> float:
	if p_duel():
		return p_duel_bar(cx - 122.0, y, 244.0, true)
	var g: Dictionary = ctf.game
	var w: = 244.0
	var x: = cx - w * 0.5
	var h: = 58.0
	_plate(x, y, w, h)
	var sc: Dictionary = g.get("scores", {})
	_t(x + 10.0, y + 19.0, "RED", 10.0, team_col("red"), 700)
	_t(x + 10.0, y + 19.0, str(int(sc.get("red", 0))), 15.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_RIGHT, 66.0)
	_t(x + w - 76.0, y + 19.0, str(int(sc.get("blue", 0))), 15.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_LEFT, 66.0)
	_t(x + w - 76.0, y + 19.0, "BLUE", 10.0, team_col("blue"), 700, HORIZONTAL_ALIGNMENT_RIGHT, 66.0)
	var mine: String = str(ctf.my_team())
	if mine == "red" or mine == "blue":
		draw_rect(_r(x + 10.0 if mine == "red" else x + w - 76.0, y + 22.5, 66.0, 1.5), team_col(mine))
	_t(cx - 40.0, y + 20.0, _timer_text(), 13.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, 80.0)

	var flags: Array = g.get("flags", [])
	if flags.size() == 1:
		var fl: = _flag_line(flags[0])
		_t(x + 10.0, y + 36.0, "Flag: " + str(fl[0]), 9.5, fl[1], 400, HORIZONTAL_ALIGNMENT_CENTER, w - 20.0)
	elif flags.size() >= 2:
		var half: = (w - 24.0) * 0.5
		for i in 2:
			var f: Dictionary = flags[i]
			var fl2: = _flag_line(f)
			var lbl: = "%s flag: %s" % [str(f.get("team", "")).capitalize(), str(fl2[0])]
			_t(x + 10.0 + i * (half + 4.0), y + 36.0, lbl, 9.0, fl2[1], 400, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, half)

	var l3: = ""
	if ctf.match_type() == ctf.TYPE_SOOK:
		var parts: Array = []
		for gt in g.get("gates", []):
			parts.append("%s %s" % [str(gt.get("team", "")).capitalize(), "open" if bool(gt.get("open", false)) else "locked"])
		if not parts.is_empty():
			l3 = "Gates: " + " · ".join(PackedStringArray(parts))
	else:
		var kh: Array = g.get("key_holder", [])
		var names: = PackedStringArray()
		for t in kh:
			names.append(str(t).capitalize())
		l3 = ("Key: " + ", ".join(names)) if not names.is_empty() else "Key: none"
		if int(g.get("captures_to_win", 0)) > 0:
			l3 += " · First to %d" % int(g.captures_to_win)
	_t(x + 10.0, y + 50.0, l3, 9.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, w - 20.0)
	return y + h + 6.0

func _draw_survival(cx: float, y: float) -> float:
	var g: Dictionary = ctf.game
	var w: = 244.0
	var x: = cx - w * 0.5
	_plate(x, y, w, 30.0)
	_t(cx - 40.0, y + 19.0, _timer_text(), 13.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, 80.0)
	_p20zj_kills_corner()
	return y + 36.0

func _draw_self_line(cx: float, y: float) -> float:
	var g: Dictionary = ctf.game
	var now: float = ctf.now_ms()
	var s: = ""
	var col: = UiTheme.TEXT
	var icon: = false
	if ctf.carrying():
		icon = true
		col = team_col(str(ctf.my_team()))
		s = "Attach the flag to the flagpole in your camp" if ctf.match_type() == ctf.TYPE_SOOK else "Bring the flag to your camp"
		for f in g.get("flags", []):
			if str(f.get("carrier", "")) == str(ctf.my_char):
				if float(f.get("attach_ends_at", 0.0)) > now:
					s = "Attaching the flag " + fmt(float(f.attach_ends_at) - now)
				elif float(f.get("carry_ends_at", 0.0)) > now:
					s += "  " + fmt(float(f.carry_ends_at) - now)
	elif _dead_since >= 0.0 and ctf.team_games():
		s = str(ctf.text("UIIT_MSG_FLAGWAR_GO_TO_REVIVAL"))
		var rs: = float(ctf.p_score_revive_sec()) if ctf.p_score() else float(g.get("respawn_sec", 0.0))
		if rs <= 0.0:
			rs = float(ctf.data().get("rules", {}).get("respawnSec", 30))
		var left: float = float(ctf.p_score_respawn_left(_dead_since)) if ctf.p_score() else rs * 1000.0 - (Time.get_ticks_msec() - _dead_since)
		if left > 0.0:
			s += "  " + fmt(left)
	if s == "":
		return y
	var tw: = UiTheme.text_w(s, 11.0 * k, 700) / k
	var w: = tw + (26.0 if icon else 0.0) + 20.0
	var x: = cx - w * 0.5
	UiTheme.rrect(self, _r(x, y, w, 22.0), 11.0 * k, Color(0.039, 0.047, 0.063, 0.62))
	var tx: = x + 10.0
	if icon and _buff_tex != null:
		draw_texture_rect(_buff_tex, _r(tx, y + 2.0, 18.0, 18.0), false)
		tx += 24.0
	_t(tx, UiTheme.baseline(y, 22.0, 11.0), s, 11.0, col, 700)
	return y + 28.0

func _draw_action(cx: float, y: float) -> float:
	var ar = ctf.arena
	if ar == null or not ar.has_method("flag_action"):
		return y
	var s: String = ar.flag_action()
	if s == "":
		return y
	var w: = maxf(150.0, UiTheme.text_w(s, 12.0 * k, 700) / k + 36.0)
	var r: = _r(cx - w * 0.5, y, w, 34.0)
	var down: = _down == "flag"
	if not P213_OSKIN.button(self, r, s, "press" if down else "", 12.0 * k):
		UiTheme.rrect(self, r, 6.0 * k, Color(0.12, 0.1, 0.07, 0.92), Color(0.85, 0.68, 0.32), maxf(1.0, 0.8 * k))
		_t(cx - w * 0.5, UiTheme.baseline(y, 34.0, 12.0), s, 12.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, w)
	_hits.append([r, "flag"])
	return y + 40.0

func _draw_feed() -> void :

	var y: = _feed_y() + _rank_h
	var right: = _css.x - _right_margin()
	for f in ctf.feed:
		var tm: = str(f.get("team", ""))
		var c: Color = team_col(tm) if tm == "red" or tm == "blue" else UiTheme.TEXT
		var s: = str(f.text)
		var w: = minf(220.0, UiTheme.text_w(s, 10.0 * k, 700) / k + 12.0)
		UiTheme.rrect(self, _r(right - w, y, w, 16.0), 4.0 * k, Color(0.039, 0.047, 0.063, 0.55))
		_t(right - w + 6.0, y + 12.0, s, 10.0, c, 700, HORIZONTAL_ALIGNMENT_LEFT, w - 10.0)
		y += 19.0

func _draw_banners(cx: float, y: float) -> void :
	var now: = Time.get_ticks_msec()
	var maxw: = minf(460.0, _css.x - 24.0)
	for b in _banners:
		var a: = clampf((float(b.until) - now) / FADE_MS, 0.0, 1.0)
		for ln in _wrap(str(b.text), 11.0, maxw):
			var c: = UiTheme.TEXT
			c.a = a
			_t(cx - maxw * 0.5, y + 12.0, ln, 11.0, c, 700, HORIZONTAL_ALIGNMENT_CENTER, maxw)
			y += 15.0
		y += 4.0

func _wrap(s: String, fs: float, maxw: float) -> PackedStringArray:
	var out: = PackedStringArray()
	var cur: = ""
	for word in s.replace("\n", " ").split(" ", false):
		var cand: String = word if cur == "" else cur + " " + word
		if UiTheme.text_w(cand, fs * k, 700) / k <= maxw or cur == "":
			cur = cand
		else:
			out.append(cur)
			cur = word
			if out.size() >= 3:
				break
	if cur != "" and out.size() < 3:
		out.append(cur)
	return out


var _announce_off: = {}
var _revive_sent: = 0.0

func _uiroot():
	return ctf.root if ctf != null else null

func _top_y() -> float:
	var r = _uiroot()
	if r != null and r.get("top") != null and not (r.top.target as Dictionary).is_empty():
		return (r.top.target_rect() as Rect2).end.y / k + 6.0
	return 64.0

func _right_margin() -> float:
	var r = _uiroot()
	return float(r.top.R()) if r != null and r.get("top") != null and r.top.has_method("R") else 8.0

func _feed_y() -> float:
	var r = _uiroot()
	if r != null and r.get("top") != null and r.top.has_method("pill_rect"):
		return (r.top.pill_rect() as Rect2).end.y / k + 8.0
	return 190.0


func _draw_announce(cx: float, y: float) -> float:
	if ctf.in_match or ctf.in_arena:
		return y
	for e in ctf.events:
		var id: = str(e.get("id", ""))
		if str(e.get("state", "")) != "registration" or bool(e.get("me", false)) or _announce_off.has(id):
			continue
		var nm: = str(e.get("name", "")) if str(e.get("name", "")) != "" else str(ctf.type_name(str(e.get("type", ""))))
		var s: = "%s registration is open" % nm
		var at: = float(e.get("starts_at", 0.0))
		if at > 0.0 and at - ctf.now_ms() > 0.0:
			s += " · starts in " + fmt(at - ctf.now_ms())
		var w: = minf(_css.x - 16.0, UiTheme.text_w(s, 10.5 * k, 700) / k + 24.0 + 96.0 + 40.0)
		var x: = cx - w * 0.5
		_plate(x, y, w, 40.0)
		_t(x + 12.0, UiTheme.baseline(y, 40.0, 10.5), s, 10.5, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_LEFT, w - 150.0)
		var br: = _r(x + w - 136.0, y + 5.0, 92.0, 30.0)
		UiTheme.rrect(self, br, 6.0 * k, Color(0.92, 0.92, 0.94) if _down != "areg:" + id else Color(1, 1, 1), Color(1, 1, 1, 0.9), maxf(1.0, 0.8 * k))
		UiTheme.text(self, Vector2(br.position.x, UiTheme.baseline(br.position.y, br.size.y, 11.0 * k)), "Register", 11.0 * k, Color(0.06, 0.065, 0.075), 800, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
		_hits.append([br, "areg:" + id])
		var xr: = _r(x + w - 40.0, y, 40.0, 40.0)
		_t(x + w - 40.0, UiTheme.baseline(y, 40.0, 13.0), "✕", 13.0, UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, 40.0)
		_hits.append([xr, "aoff:" + id])
		_want_tick(1.0)
		return y + 46.0
	return y

func _announce_open() -> bool:
	return false
	if ctf == null or ctf.in_match or ctf.in_arena:
		return false
	for e in ctf.events:
		if str(e.get("state", "")) == "registration" and not bool(e.get("me", false)) and not _announce_off.has(str(e.get("id", ""))):
			return true
	return false



func _draw_ranking(cx: float, y: float) -> float:
	_rank_h = 0.0
	var ps: Array = ctf.game.get("players", []) if ctf.game.get("players") is Array else []
	if ps.is_empty():
		return y
	var a: = ps.duplicate()
	a.sort_custom( func(p, q):
		var pe: = bool(p.get("eliminated", false))
		var qe: = bool(q.get("eliminated", false))
		if pe != qe:
			return not pe
		return int(p.get("kills", 0)) > int(q.get("kills", 0)))
	var n: = mini(8, a.size())
	var w: = 132.0
	var lh: = 12.5

	var x: = _css.x - _right_margin() - w
	var y0: = 8.0
	var r = _uiroot()
	if r != null and r.get("top") != null and r.top.has_method("minimap_rect"):
		var mm: Rect2 = r.top.minimap_rect()
		x = mm.position.x / k - 8.0 - w
		y0 = mm.position.y / k
	UiTheme.rrect(self, _r(x, y0, w, 6.0 + n * lh), 5.0 * k, Color(0.039, 0.047, 0.063, 0.6), UiTheme.LINE_SOFT, maxf(1.0, 0.6 * k))
	var me: = str(ctf.game.get("you", {}).get("char_id", ""))
	for i in n:
		var p: Dictionary = a[i]
		var out: = bool(p.get("eliminated", false))
		var mine: bool = me != "" and str(p.get("char_id", "")) == me
		var c: = UiTheme.TEXT if not out else UiTheme.TEXT_DIM
		var yy: = y0 + 3.0 + (i + 1) * lh - 3.0
		_t(x + 6.0, yy, "%d %s" % [i + 1, hidden_nm(p.get("name", ""))], 8.5, c, 700 if mine else 400, HORIZONTAL_ALIGNMENT_LEFT, w - 40.0)
		_t(x + w - 34.0, yy, "out" if out else str(int(p.get("kills", 0))), 8.5, c, 700 if mine else 400, HORIZONTAL_ALIGNMENT_RIGHT, 28.0)
	_rank_h = 0.0
	return y

var _rank_h: = 0.0


func _p20zj_kills_corner() -> void :
	var ps: Array = ctf.game.get("players", []) if ctf.game.get("players") is Array else []
	var me: = str(ctf.game.get("you", {}).get("char_id", ""))
	var mine: = int(ctf.game.get("you", {}).get("kills", -1))
	for p in ps:
		if p is Dictionary and me != "" and str(p.get("char_id", "")) == me:
			mine = int(p.get("kills", 0))
	if mine < 0:
		mine = 0
	var rank: = 1
	for p in ps:
		if p is Dictionary and str(p.get("char_id", "")) != me and int(p.get("kills", 0)) > mine:
			rank += 1
	var txt: = "Kills %d · Rank %d/%d" % [mine, rank, maxi(ps.size(), rank)]
	var w: = UiTheme.text_w(txt, 9.5 * k, 700) / k + 16.0
	var x: = _css.x - _right_margin() - w
	var y0: = 8.0
	var r = _uiroot()
	if r != null and r.get("top") != null and r.top.has_method("minimap_rect"):
		var mm: Rect2 = r.top.minimap_rect()
		x = mm.position.x / k - 8.0 - w
		y0 = mm.position.y / k
	UiTheme.rrect(self, _r(x, y0, w, 20.0), 5.0 * k, Color(0.039, 0.047, 0.063, 0.6), UiTheme.LINE_SOFT, maxf(1.0, 0.6 * k))
	_t(x, UiTheme.baseline(y0, 20.0, 9.5), txt, 9.5, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, w)


const P20ZN_W: = 150.0
const P20ZN_LH: = 12.5

func _p20zn_draw() -> bool:
	if ctf.in_match or ctf.in_arena or _queue_line() != "" or float(ctf.p20zn_protect_until) > ctf.now_ms():
		_p20zn_time()
		var r = _uiroot()
		var x: = 8.0
		var y: = 120.0
		if r != null and r.get("top") != null:
			var t = r.top
			if t.has_method("L"):
				x = float(t.L())
			if t.has_method("_buff_rect"):
				y = (t._buff_rect(0) as Rect2).end.y / k + 14.0
			if r.has_method("_p20ze_party_bottom"):
				y = maxf(y, float(r._p20ze_party_bottom(t)) / k + 6.0)
		y = maxf(y, p214_left_floor())
		if ctf.in_match:
			if ctf.match_type() == ctf.TYPE_SURVIVAL:
				if not p_gsurv_on():
					p214_survival_right()
				y = _p20zn_self(x, y)
			elif ctf.match_type() == ctf.TYPE_SOOK:
				p213_sook_center()
			elif ctf.match_type() == ctf.P216_TYPE:
				p216_tdefend_right()
			elif ctf.p_score():
				p_score_draw()
			elif ctf.match_type() in ["solo_unique", "solo"] or p413_solo_on():
				pass
			elif p_gb_on() or p_styria_on():
				pass
			else:
				var p216o: = p216_right_origin()
				_p20zn_score(p216o.x, p216o.y)
				y = _p20zn_self(x, y)
		_p20zn_shield_row(x, y)
		if float(ctf.p20zn_protect_until) > ctf.now_ms():
			_want_tick(0.25)
		return true
	return false



func _p20zn_time() -> void :
	var s: = ""
	var tap: = false
	if ctf.in_match:
		s = _timer_text()
	else:
		for e in ctf.events:
			if bool(e.get("me", false)) and str(e.get("state", "")) != "running":
				var at: = float(e.get("starts_at", 0.0))
				if at > 0.0 and at - ctf.now_ms() > 0.0:
					s = fmt(at - ctf.now_ms())
					tap = true
	if s == "":
		return
	var r = _uiroot()
	var w: = UiTheme.text_w(s, 11.0 * k, 700) / k + 6.0
	var x: = _css.x - _right_margin() - 140.0 - w
	var y0: = 8.0
	if r != null and r.get("top") != null and r.top.has_method("minimap_rect"):
		var mm: Rect2 = r.top.minimap_rect()
		x = mm.position.x / k - 6.0 - w
		y0 = mm.position.y / k
	if ctf.in_match and ctf.match_type() == ctf.TYPE_SOOK:
		p213_sook_timer(s)
	else:
		_t(x, y0 + 12.0, s, 11.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_RIGHT, w)
	if tap:
		_hits.append([_r(x - 4.0, y0, w + 8.0, 18.0), "chip"])

func _p20zn_bg(x: float, y: float, rows: int) -> void :
	UiTheme.rrect(self, _r(x - 3.0, y - 2.0, P20ZN_W + 6.0, rows * P20ZN_LH + 5.0), 4.0 * k, Color(0.039, 0.047, 0.063, 0.68))


func _p20zn_ranking(x: float, y: float) -> float:
	var ps: Array = ctf.game.get("players", []) if ctf.game.get("players") is Array else []
	if ps.is_empty():
		return y
	var a: = ps.duplicate()
	a.sort_custom( func(p, q):
		var pe: = bool(p.get("eliminated", false))
		var qe: = bool(q.get("eliminated", false))
		if pe != qe:
			return not pe
		return int(p.get("kills", 0)) > int(q.get("kills", 0)))
	var me: = str(ctf.game.get("you", {}).get("char_id", ""))
	var my_i: = -1
	for i in a.size():
		if me != "" and str(a[i].get("char_id", "")) == me:
			my_i = i
	var rows: Array = []
	for i in mini(5, a.size()):
		rows.append([i + 1, a[i]])
	if my_i >= 5:
		rows.append([my_i + 1, a[my_i]])
	_p20zn_bg(x, y, rows.size())
	for j in rows.size():
		var p: Dictionary = rows[j][1]
		var mine: bool = me != "" and str(p.get("char_id", "")) == me
		var yy: = y + (j + 1) * P20ZN_LH - 2.0
		var c: = UiTheme.TEXT if not bool(p.get("eliminated", false)) else UiTheme.TEXT_DIM
		_t(x, yy, str(rows[j][0]), 8.5, c, 700 if mine else 400, HORIZONTAL_ALIGNMENT_LEFT, 18.0)
		_t(x + 20.0, yy, hidden_nm(p.get("name", "")), 8.5, c, 700 if mine else 400, HORIZONTAL_ALIGNMENT_LEFT, P20ZN_W - 50.0)
		_t(x + P20ZN_W - 28.0, yy, str(int(p.get("kills", 0))), 8.5, c, 700 if mine else 400, HORIZONTAL_ALIGNMENT_RIGHT, 28.0)
	return y + rows.size() * P20ZN_LH + 8.0


func _p20zn_score(x: float, y: float) -> float:
	if p_duel():
		return p_duel_bar(x, y, P20ZN_W, false)
	var g: Dictionary = ctf.game
	var sc: Dictionary = g.get("scores", {})
	var lines: Array = []
	var flags: Array = g.get("flags", [])
	for f in flags:
		var fl: = _flag_line(f)
		lines.append([("%s flag: %s" % [str(f.get("team", "")).capitalize(), str(fl[0])]) if flags.size() > 1 else "Flag: " + str(fl[0]), fl[1]])
	if ctf.match_type() == ctf.TYPE_SOOK:
		var parts: Array = []
		for gt in g.get("gates", []):
			parts.append("%s %s" % [str(gt.get("team", "")).capitalize(), "open" if bool(gt.get("open", false)) else "locked"])
		if not parts.is_empty():
			lines.append(["Gates: " + " · ".join(PackedStringArray(parts)), UiTheme.TEXT_DIM])
	_p20zn_bg(x, y, 1 + lines.size())
	var yy: = y + P20ZN_LH - 2.0
	_t(x, yy, "RED %d" % int(sc.get("red", 0)), 9.5, team_col("red"), 700)
	_t(x + 60.0, yy, "BLUE %d" % int(sc.get("blue", 0)), 9.5, team_col("blue"), 700)
	for ln in lines:
		yy += P20ZN_LH
		_t(x, yy, str(ln[0]), 8.5, ln[1], 400, HORIZONTAL_ALIGNMENT_LEFT, P20ZN_W)
	return y + (1 + lines.size()) * P20ZN_LH + 8.0


func _p20zn_self(x: float, y: float) -> float:
	var g: Dictionary = ctf.game
	var now: float = ctf.now_ms()
	if ctf.carrying():
		var s: = "Attach the flag to the flagpole in your camp."
		for f in g.get("flags", []):
			if str(f.get("carrier", "")) == str(ctf.my_char) and float(f.get("carry_ends_at", 0.0)) > now:
				s += " " + fmt(float(f.carry_ends_at) - now)
		_t(x, y + 9.0, s, 8.5, team_col(str(ctf.my_team())), 700, HORIZONTAL_ALIGNMENT_LEFT, P20ZN_W + 40.0)
		y += 14.0
	var ar = ctf.arena
	if ar != null and ar.has_method("flag_action"):
		var a: String = ar.flag_action()
		if a != "":
			var r: = _r(x, y, P20ZN_W, 26.0)
			if not P213_OSKIN.button(self, r, a, "press" if _down == "flag" else "", 10.0 * k):
				UiTheme.rrect(self, r, 5.0 * k, Color(0.12, 0.1, 0.07, 0.92), Color(0.85, 0.68, 0.32))
				_t(x, UiTheme.baseline(y, 26.0, 10.0), a, 10.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, P20ZN_W)
			_hits.append([r, "flag"])
			y += 32.0
	return y


func _p20zn_shield_row(x: float, y: float) -> void :
	var left: float = float(ctf.p20zn_protect_until) - float(ctf.now_ms())
	if left <= 0.0:
		return
	_p20zn_bg(x, y, 1)
	var c: = Vector2((x + 6.0) * k, (y + 4.5) * k)
	var pts: = PackedVector2Array([c + Vector2(-5, -4) * k, c + Vector2(5, -4) * k, c + Vector2(5, 1) * k, c + Vector2(0, 6) * k, c + Vector2(-5, 1) * k])
	draw_colored_polygon(pts, Color(0.75, 0.85, 1.0, 0.95))
	_t(x + 16.0, y + P20ZN_LH - 2.0, "Protected %d" % maxi(1, int(ceil(left / 1000.0))), 9.5, UiTheme.TEXT, 700)


func p20zq_live() -> bool:
	return _p20zu_head() != null


func _p20zu_head():
	if ctf == null:
		return null
	var now: = float(Time.get_ticks_msec())
	while not ctf.p20zu_q.is_empty():
		var h: Dictionary = ctf.p20zu_q[0]
		if float(h.until) <= 0.0:
			h.until = now + float(h.ms)
			return h
		if float(h.until) > now:
			return h
		ctf.p20zu_q.pop_front()
	return null



func _p20zq_draw() -> void :
	var h = _p20zu_head()
	if h == null:
		return
	_want_tick(0.1)
	var s: = str(h.text)
	var a: = clampf((float(h.until) - Time.get_ticks_msec()) / 1200.0, 0.0, 1.0)
	var maxw: = _css.x * 0.7
	var fs: = 10.0
	while fs > 6.0 and UiTheme.text_w(s, fs * k, 800) / k > maxw:
		fs -= 0.5
	while s.length() > 8 and UiTheme.text_w(s, fs * k, 800) / k > maxw:
		s = s.left(s.length() - 3) + ".."
	var y: = _css.y * 0.25
	var x: = (_css.x - maxw) * 0.5
	UiTheme.text(self, Vector2(x * k, y * k), s, fs * k, Color(1, 1, 1, a), 800, HORIZONTAL_ALIGNMENT_CENTER, maxw * k, false)



const P213_CH_TEXT: = {"take": "Obtaining the flag", "place": "Attaching the flag", "key": "Obtaining the key"}

func p213_draw_channel(cx: float, y: float) -> float:
	var c: Dictionary = ctf.p213_my_channel()
	if c.is_empty():
		return y
	var tot: float = maxf(0.1, float(c.sec) * 1000.0)
	var f: = clampf(1.0 - float(c.left) / tot, 0.0, 1.0)
	if p213_bar_art(cx, y, f, "%s  %d s" % [str(P213_CH_TEXT.get(str(c.kind), "")), int(ceil(float(c.left) / 1000.0))]):
		return y + 40.0
	var w: = 200.0
	var r: = Rect2(cx - w * 0.5, y + 6.0, w, 14.0)
	var R: = Rect2(r.position * k, r.size * k)
	draw_rect(R, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(R.position, Vector2(R.size.x * f, R.size.y)), Color(0.95, 0.78, 0.25, 0.95))
	draw_rect(R, Color(1, 1, 1, 0.7), false, 1.0)
	_t(cx - w * 0.5, y + 6.0 + 11.0, "%s  %.1f" % [str(P213_CH_TEXT.get(str(c.kind), "")), float(c.left) / 1000.0], 10.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, w)
	return y + 26.0




const P213_TIMER_COL: = Color(1.0, 0.84, 0.18)

func p213_sook_timer(s: String) -> void :
	var r = _uiroot()
	var fs: = 22.0
	var w: = UiTheme.text_w(s, fs * k, 800) / k + 8.0
	var x: = _css.x - _right_margin() - 160.0 - w
	var y0: = 6.0
	if r != null and r.get("top") != null and r.top.has_method("minimap_rect"):
		var mm: Rect2 = r.top.minimap_rect()
		x = mm.position.x / k - 10.0 - w
		y0 = mm.position.y / k
	if p213_timer_art(s, x + w, y0):
		return
	_t(x + 1.5, y0 + 23.5, s, fs, Color(0, 0, 0, 0.85), 800, HORIZONTAL_ALIGNMENT_RIGHT, w)
	_t(x, y0 + 22.0, s, fs, P213_TIMER_COL, 800, HORIZONTAL_ALIGNMENT_RIGHT, w)

func p213_sook_center() -> void :
	var cy: = _css.y * 0.6
	cy = p213_draw_channel(_css.x * 0.5, cy)
	_draw_action(_css.x * 0.5, cy)


var p213_dig: = {}

func p213_timer_art(s: String, right: float, top: float) -> bool:
	if p213_dig.is_empty():
		for c in ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"]:
			var pth: = "res://assets/ui/ctf_timer/timer_%s.png" % c
			if ResourceLoader.exists(pth):
				p213_dig[c] = load(pth)
		if ResourceLoader.exists("res://assets/ui/ctf_timer/timer.png"):
			p213_dig[":"] = load("res://assets/ui/ctf_timer/timer.png")
	if p213_dig.size() < 11:
		return false
	var h: = 30.0
	var parts: Array = []
	var tw: = 0.0
	for ch in s:
		if not p213_dig.has(ch):
			continue
		var t: Texture2D = p213_dig[ch]
		var sc: = h / 52.0 if ch != ":" else h / 52.0
		var w: = (36.0 if ch != ":" else 22.0) * sc
		var hh: = (52.0 if ch != ":" else 38.0) * sc
		parts.append([t, w, hh])
		tw += w
	var x: = right - tw
	for p in parts:
		var yy: = top + 4.0 + (h - float(p[2])) * 0.5
		draw_texture_rect(p[0], Rect2(Vector2(x, yy) * k, Vector2(float(p[1]), float(p[2])) * k), false)
		x += float(p[1])
	return true


const P213_OSKIN: = preload("res://scripts/ui/orig_skin.gd")
const P213_BAR_FRAME: = "res://assets/ui/hd/teleport/loading_form@2x.png"
const P213_BAR_FILL: = "res://assets/ui/hd/teleport/gauge_loading.png"
const P213_BAR_SRC: = Rect2(0, 0, 1440, 58)
const P213_BAR_INNER: = Rect2(28, 16, 1372, 24)
const P213_BAR_W: = 260.0
var p213_bar_tex: = []

func p213_bar_art(cx: float, y: float, f: float, label: String) -> bool:
	if p213_bar_tex.is_empty():
		p213_bar_tex = [load(P213_BAR_FRAME) if ResourceLoader.exists(P213_BAR_FRAME) else null, 
			load(P213_BAR_FILL) if ResourceLoader.exists(P213_BAR_FILL) else null]
	var fr_t: Texture2D = p213_bar_tex[0]
	var fi_t: Texture2D = p213_bar_tex[1]
	if fr_t == null:
		return false
	var s: = P213_BAR_W / P213_BAR_SRC.size.x
	var fr: = Rect2(cx - P213_BAR_W * 0.5, y + 16.0, P213_BAR_W, P213_BAR_SRC.size.y * s)
	_t(fr.position.x, fr.position.y - 4.0, label, 12.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, fr.size.x)
	draw_texture_rect_region(fr_t, Rect2(fr.position * k, fr.size * k), P213_BAR_SRC)
	if fi_t != null and f > 0.0:
		draw_texture_rect(fi_t, Rect2((fr.position.x + P213_BAR_INNER.position.x * s) * k, (fr.position.y + P213_BAR_INNER.position.y * s) * k, 
			P213_BAR_INNER.size.x * s * f * k, P213_BAR_INNER.size.y * s * k), false)
	return true





func p214_left_floor() -> float:

	var pf = load("res://scripts/ui/player_frame_orig.gd")
	var mp_end: float = (pf.MP_R as Rect2).end.y * float(pf.CSS_SCALE) if pf != null else 39.75
	return 6.0 + mp_end + 3.0 + 20.0 + 14.0

func p214_survival_right() -> void :
	var r = _uiroot()
	var x: = _css.x - _right_margin() - 150.0 - P20ZN_W
	var y: = 30.0
	if r != null and r.get("top") != null and r.top.has_method("minimap_rect"):
		var mm: Rect2 = r.top.minimap_rect()
		x = mm.position.x / k - 8.0 - P20ZN_W
		y = mm.position.y / k + 22.0
	_p20zn_ranking(x, y)


func p214_recent(s: String) -> bool:
	var now: = Time.get_ticks_msec()
	for b in _banners:
		if str(b.text) == s and float(b.until) - BANNER_MS > now - 1500.0:
			return true
	return false




const P216_RED: = Color(0.93, 0.27, 0.22)
const P216_BLUE: = Color(0.35, 0.6, 1.0)

func p216_tdefend_right() -> void :
	var w: = P20ZN_W
	var o: = p216_right_origin()
	var x: = o.x
	var y: = o.y
	var g: Dictionary = ctf.game
	var sc: Dictionary = g.get("scores", {}) if g.get("scores") is Dictionary else {}
	var rows: Array = []
	var teams: Dictionary = g.get("teams", {}) if g.get("teams") is Dictionary else {}
	if g.get("top") is Array and not (g.top as Array).is_empty():
		for m in g.top:
			rows.append([hidden_nm(m.get("name", "")), int(m.get("kills", 0)), str(m.get("team", "")), "name:" + str(m.get("name", ""))])
	else:
		for side in ["red", "blue"]:
			for m in (teams.get(side, {}).get("members", []) as Array):
				rows.append([hidden_nm(m.get("name", "")), int(m.get("kills", 0)), side, str(m.get("char_id", ""))])
	rows.sort_custom( func(a, b): return int(a[1]) > int(b[1]))
	var n: = mini(5, rows.size())
	var lh: = P20ZN_LH
	var h: = 6.0 + lh + 2.0 * 14.0 + n * lh + 4.0
	UiTheme.rrect(self, _r(x, y, w, h), 5.0 * k, Color(0.039, 0.047, 0.063, 0.6), UiTheme.LINE_SOFT, maxf(1.0, 0.6 * k))
	var yy: = y + 3.0 + lh - 3.0
	_t(x + 6.0, yy, "Red %d" % int(sc.get("red", 0)), 9.0, P216_RED, 700, HORIZONTAL_ALIGNMENT_LEFT, w * 0.5 - 6.0)
	_t(x + w * 0.5, yy, "Blue %d" % int(sc.get("blue", 0)), 9.0, P216_BLUE, 700, HORIZONTAL_ALIGNMENT_RIGHT, w * 0.5 - 6.0)
	var by: = y + 6.0 + lh
	var tw: Dictionary = g.get("towers", {}) if g.get("towers") is Dictionary else {}
	for side in ["red", "blue"]:
		var t: Dictionary = tw.get(side, {}) if tw.get(side) is Dictionary else {}
		var f: = clampf(float(t.get("hp", 0.0)) / maxf(1.0, float(t.get("maxHp", 1.0))), 0.0, 1.0) if not t.is_empty() else 0.0
		var col: Color = P216_RED if side == "red" else P216_BLUE
		var bx: = x + 6.0
		var bw: = w - 12.0
		draw_rect(_r(bx, by + 2.0, bw, 9.0), Color(0, 0, 0, 0.7))
		draw_rect(_r(bx, by + 2.0, bw * f, 9.0), Color(col, 0.85))
		draw_rect(_r(bx, by + 2.0, bw, 9.0), Color(1, 1, 1, 0.3), false, maxf(1.0, 0.5 * k))
		_t(bx + 3.0, by + 9.5, "%s Tower  %d%%" % [side.capitalize(), int(round(f * 100.0))], 7.5, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_LEFT, bw - 6.0)
		by += 14.0
	var me: = str(g.get("you", {}).get("char_id", ""))
	for i in n:
		var rw: Array = rows[i]
		var col2: Color = P216_RED if rw[2] == "red" else P216_BLUE
		var ly: = by + 2.0 + (i + 1) * lh - 3.0
		var mine: bool = (me != "" and rw[3] == me) or (str(rw[3]).begins_with("name:") and p218_my_name() != "" and str(rw[3]) == "name:" + p218_my_name())
		_t(x + 6.0, ly, "R" if rw[2] == "red" else "B", 8.5, col2, 700, HORIZONTAL_ALIGNMENT_LEFT, 10.0)
		_t(x + 17.0, ly, "%d %s" % [i + 1, rw[0]], 8.5, UiTheme.TEXT, 700 if mine else 400, HORIZONTAL_ALIGNMENT_LEFT, w - 52.0)
		_t(x + w - 34.0, ly, str(rw[1]), 8.5, UiTheme.TEXT, 700 if mine else 400, HORIZONTAL_ALIGNMENT_RIGHT, 28.0)




func p216_right_origin() -> Vector2:
	var r = _uiroot()
	if r != null and r.get("top") != null and r.top.has_method("minimap_rect"):
		var mm: Rect2 = r.top.minimap_rect()
		return Vector2(mm.position.x / k - 8.0 - P20ZN_W, mm.position.y / k + 22.0)
	return Vector2(_css.x - _right_margin() - 150.0 - P20ZN_W, 30.0)


func p218_my_name() -> String:
	var m = ctf.main if ctf != null else null
	return str(m.hud.cname) if m != null and m.get("hud") != null else ""


func p413_solo_on() -> bool:
	var su = load("res://scripts/events/solo_unique.gd").instance
	return su != null and is_instance_valid(su) and bool(su.on)



static func hidden_nm(v) -> String:
	var s: = "" if v == null else str(v).strip_edges()
	return "Enemy" if s == "" or s == "<null>" else s




func p_duel() -> bool:
	var aw = load("res://scripts/ui/arena_window.gd").instance
	return aw != null and bool(aw.get("in_arena"))

func p_duel_names() -> Array:
	var me: = ""
	var opp: = ""
	var my_cid: = str(ctf.game.get("you", {}).get("char_id", ""))
	for side in (ctf.game.get("teams", {}) as Dictionary):
		for mm in ctf.game.teams[side].get("members", []):
			var lbl: = "%s (Lv %d)" % [str(mm.get("name", "")), int(mm.get("level", 0))]
			if str(mm.get("char_id", "")) == my_cid:
				me = lbl
			elif opp == "":
				opp = lbl
	var aw = load("res://scripts/ui/arena_window.gd").instance
	if opp == "" and aw != null and str(aw.get("opponent")) != "":
		opp = str(aw.opponent)
	if me == "":
		var m = ctf.get_parent().get("main") if ctf.get_parent() != null else null
		var se = get_tree().current_scene.get("self_ent") if get_tree() != null and get_tree().current_scene != null else null
		me = str(se.ename) if se != null else "You"
	return [me, opp if opp != "" else "..."]

func p_opp_hp() -> float:
	var nm: = str(p_duel_names()[1]).get_slice(" (Lv", 0)
	var cs = get_tree().current_scene if get_tree() != null else null
	if cs == null or not (cs.get("ents") is Dictionary):
		return -1.0
	for id in cs.ents:
		var e = cs.ents[id]
		if is_instance_valid(e) and str(e.get("kind")) == "player" and str(e.get("ename")) == nm and float(e.get("max_hp") if e.get("max_hp") != null else 0.0) > 0.0:
			return clampf(float(e.hp) / float(e.max_hp), 0.0, 1.0)
	return -1.0

func p_duel_bar(x: float, y: float, w: float, big: bool) -> float:

	var h: = 26.0 if big else P20ZN_LH + 6.0
	var tw: = 86.0 if big else 70.0
	var tx: = x + (w - tw) * 0.5 if big else x
	if big:
		_plate(tx, y, tw, h)
	else:
		_p20zn_bg(x, y, 1)
	_t(tx, y + (17.0 if big else P20ZN_LH - 2.0), _timer_text(), 13.0 if big else 9.5, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, tw)
	return y + h + 8.0





var p_board_open: = false
var _p_frame: StyleBoxTexture = null

func p_score_emblem(team: String, px: int) -> Texture2D:
	return load("res://scripts/nameplates.gd").p_emblem(team, px)

func p_score_draw() -> void :
	var g: Dictionary = ctf.game
	var sc: Dictionary = g.get("scores", {}) if g.get("scores") is Dictionary else {}
	var teams: Dictionary = g.get("teams", {}) if g.get("teams") is Dictionary else {}
	var now: = Time.get_ticks_msec()
	var me: = str(g.get("you", {}).get("char_id", ""))
	var rows: Array = []
	for side in ["blue", "red"]:
		for m in (teams.get(side, {}).get("members", []) as Array):
			var cid: = str(m.get("char_id", ""))
			var pts: = int(m.get("score", 0))
			var was: = int(_p_prev.get(cid, pts))
			var nm: = p_score_name(m, me)
			if pts > was:
				_p_scorer = {"name": nm, "side": side, "pts": pts - was, "until": now + 3000}
			_p_prev[cid] = pts
			rows.append([nm, pts, side, cid])
	rows.sort_custom( func(a, b): return int(a[1]) > int(b[1]))
	var n: = mini(5, rows.size())
	p_own_gain(me, now)
	var show_sc: = not _p_scorer.is_empty() and float(_p_scorer.until) > now
	var w: = P_SCORE_W
	var lh: = P_SCORE_LH
	var o: = p216_right_origin()
	var x: = o.x + P20ZN_W - w
	var y: = o.y
	var h: = 3.0 + 11.0 + n * lh + (lh if show_sc else 0.0) + 2.0
	var r: = _r(x, y, w, h)
	UiTheme.rrect(self, r, 3.0 * k, Color(0.039, 0.047, 0.063, 0.42), Color(0, 0, 0, 0), 0.0)
	_hits.append([r, "score_board"])

	var cx: = x + w * 0.5
	var ty: = y + 10.0
	var es: = 9.0
	var eb: = p_score_emblem("blue", 20)
	var er: = p_score_emblem("red", 20)
	if eb != null:
		draw_texture_rect(eb, _r(cx - 3.5 - es, ty - 8.0, es, es), false)
	if er != null:
		draw_texture_rect(er, _r(cx + 3.5, ty - 8.0, es, es), false)
	_t(cx - 3.0, ty, ":", 7.5, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, 6.0)
	_t(x + 2.0, ty, str(int(sc.get("blue", 0))), 8.0, P_SCORE_GOLD, 700, HORIZONTAL_ALIGNMENT_RIGHT, w * 0.5 - 7.0 - es)
	_t(cx + 6.0 + es, ty, str(int(sc.get("red", 0))), 8.0, P_SCORE_GOLD, 700, HORIZONTAL_ALIGNMENT_LEFT, w * 0.5 - 8.0 - es)

	var yy: = y + 13.0
	for i in n:
		var rw: Array = rows[i]
		var mine: bool = me != "" and str(rw[3]) == me
		var ly: = yy + (i + 1) * lh - 2.0
		if mine:
			draw_rect(_r(x + 1.0, ly - lh + 2.0, w - 2.0, lh), Color(1.0, 0.85, 0.35, 0.16))
		_t(x + 3.0, ly, str(i + 1), 6.5, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_LEFT, 8.0)
		var em: = p_score_emblem(str(rw[2]), 20)
		if em != null:
			draw_texture_rect(em, _r(x + 10.0, ly - 6.5, 7.0, 7.0), false)
		_t(x + 19.0, ly, str(rw[0]), 6.5, UiTheme.TEXT, 700 if mine else 400, HORIZONTAL_ALIGNMENT_LEFT, w - 40.0)
		_t(x + w - 22.0, ly, str(int(rw[1])), 6.5, UiTheme.TEXT, 700 if mine else 400, HORIZONTAL_ALIGNMENT_RIGHT, 19.0)
	if show_sc:
		var sy: = yy + (n + 1) * lh - 2.0
		_t(x + 3.0, sy, "%s %s%d" % [str(_p_scorer.name), "+" if int(_p_scorer.pts) > 0 else "", int(_p_scorer.pts)], 6.5, 
			P216_BLUE if str(_p_scorer.side) == "blue" else P216_RED, 700, HORIZONTAL_ALIGNMENT_LEFT, w - 6.0)
		_want_tick(0.5)
	if _dead_since >= 0.0:
		p_board_open = false
		_draw_self_line(_css.x * 0.5, _top_y())
		_want_tick(0.5)
	if p_board_open:
		p_score_board(maxf(_top_y(), 64.0))


func p_score_name(m: Dictionary, me: String) -> String:
	var nm: = str(m.get("name", "")).strip_edges()
	if nm != "":
		return nm
	if me != "" and str(m.get("char_id", "")) == me:
		var mn: = p218_my_name()
		if mn == "" and ctf.main != null and ctf.main.get("self_ent") != null:
			mn = str(ctf.main.self_ent.ename)
		if mn != "":
			return mn
	return hidden_nm("")

func p_score_board(y: float) -> void :
	var g: Dictionary = ctf.game
	var teams: Dictionary = g.get("teams", {}) if g.get("teams") is Dictionary else {}
	var sc: Dictionary = g.get("scores", {}) if g.get("scores") is Dictionary else {}
	var rows: = 1
	for side in ["blue", "red"]:
		rows = maxi(rows, (teams.get(side, {}).get("members", []) as Array).size())
	var lh: = 9.5
	var col_w: = 104.0
	var w: = col_w * 2.0 + 16.0
	var h: = 22.0 + rows * lh + 6.0
	var x: = _css.x * 0.5 - w * 0.5
	var r: = _r(x, y, w, h)
	if _p_frame == null and ResourceLoader.exists("res://assets/ui/arena_score/list_frame.png"):
		_p_frame = StyleBoxTexture.new()
		_p_frame.texture = load("res://assets/ui/arena_score/list_frame.png")
		for s in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			_p_frame.set_texture_margin(s, 12.0)
	draw_rect(r, Color(0.02, 0.025, 0.035, 0.7))
	if _p_frame != null:
		draw_style_box(_p_frame, r)
	UiTheme.rrect(self, r, 3.0 * k, Color(0, 0, 0, 0), UiTheme.LINE, maxf(1.0, 0.6 * k))
	_hits.append([r, "score_board"])
	var me: = str(g.get("you", {}).get("char_id", ""))
	for i in 2:
		var side: String = ["blue", "red"][i]
		var col: Color = P216_BLUE if side == "blue" else P216_RED
		var cx0: = x + 6.0 + i * (col_w + 4.0)
		var em: = p_score_emblem(side, 20)
		if em != null:
			draw_texture_rect(em, _r(cx0, y + 5.0, 10.0, 10.0), false)
		_t(cx0 + 13.0, y + 13.5, "Dragon" if side == "blue" else "Tiger", 7.5, col, 700, HORIZONTAL_ALIGNMENT_LEFT, 50.0)
		_t(cx0 + col_w - 34.0, y + 13.5, str(int(sc.get(side, 0))), 8.0, col, 700, HORIZONTAL_ALIGNMENT_RIGHT, 30.0)
		draw_rect(_r(cx0, y + 17.0, col_w - 4.0, 1.0), Color(col, 0.6))
		var mem: Array = (teams.get(side, {}).get("members", []) as Array).duplicate()
		mem.sort_custom( func(a, b): return int(a.get("score", 0)) > int(b.get("score", 0)))
		for j in mem.size():
			var m: Dictionary = mem[j]
			var ly: = y + 26.0 + j * lh
			var bold: = 700 if str(m.get("char_id", "")) == me and me != "" else 400
			_t(cx0, ly, "%d" % (j + 1), 6.5, UiTheme.TEXT_DIM, bold, HORIZONTAL_ALIGNMENT_LEFT, 9.0)
			_t(cx0 + 10.0, ly, p_score_name(m, me), 6.5, UiTheme.TEXT if not bool(m.get("left", false)) else UiTheme.TEXT_DIM, bold, HORIZONTAL_ALIGNMENT_LEFT, col_w - 40.0)
			_t(cx0 + col_w - 34.0, ly, str(int(m.get("score", 0))), 6.5, UiTheme.TEXT, bold, HORIZONTAL_ALIGNMENT_RIGHT, 30.0)


var _p_prev: = {}
var _p_scorer: = {}
const P_SCORE_GOLD: = Color(1.0, 0.86, 0.36)
const P_SCORE_W: = 84.0
const P_SCORE_LH: = 8.5




var _p_own_at: = 0.0

func p_own_gain(me: String, now: int) -> void :
	var mg = ctf.get("p_my_gain")
	if not (mg is Dictionary) or mg.is_empty() or float(mg.until) <= now or float(mg.until) == _p_own_at:
		return
	_p_own_at = float(mg.until)
	var side: = ""
	var nm: = ""
	var teams: Dictionary = ctf.game.get("teams", {}) if ctf.game.get("teams") is Dictionary else {}
	for sd in teams:
		for m in (teams[sd].get("members", []) as Array):
			if me != "" and str(m.get("char_id", "")) == me:
				side = str(sd)
				nm = p_score_name(m, me)
	if nm == "":
		nm = p_score_name({"char_id": me}, me)
	_p_scorer = {"name": nm, "side": side if side != "" else str(ctf.my_team()), "pts": int(mg.pts), "until": float(mg.until)}



const P_REVIVED_HOLD_MS: = 4000.0




func p_gb_on() -> bool:
	if ctf.match_type() == "guild_boss":
		return true
	var gb = load("res://scripts/events/guild_boss.gd").instance
	return gb != null and is_instance_valid(gb) and gb.live()


func p_styria_on() -> bool:
	if ctf.match_type() == "styria_clash":
		return true
	var sc = load("res://scripts/events/styria_clash.gd").instance
	return sc != null and is_instance_valid(sc) and sc.running()


func p_gsurv_on() -> bool:
	var gs = load("res://scripts/events/guild_survival.gd").instance
	return gs != null and is_instance_valid(gs) and gs.live()
