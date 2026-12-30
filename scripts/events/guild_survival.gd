extends Control










const Kit: = preload("res://scripts/kit/kit_p9h323.gd")
const W: = 84.0
const LH: = 8.5
const FS: = 6.5
const GOLD: = Color(1.0, 0.86, 0.36)
const TOP_N: = 4
const RESULT_MS: = 20000.0

static var instance = null
var root = null
var main = null
var st: = {}
var result: = {}
var result_until: = 0.0
var end_at: = 0.0
var k: = 2.0
var _tick: Timer = null

func _ready() -> void :
	instance = self
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var net = get_node_or_null("/root/Net")
	if net != null and net.has_signal("frame"):
		net.frame.connect(on_frame)
	get_viewport().size_changed.connect(_refresh)
	_tick = Timer.new()
	_tick.wait_time = 1.0
	_tick.timeout.connect(_refresh)
	add_child(_tick)

func _exit_tree() -> void :
	if instance == self:
		instance = null

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			var zs = d.get("self")
			if not (zs is Dictionary and bool(zs.get("eventRoom", false)) and bool(zs.get(Kit.GS_FLAG, false))):
				p_reset()
		Kit.F_GS_ZONE:
			if not bool(d.get("inEvent", d.has("mode"))):
				p_reset()
		Kit.F_GS_STATE:
			if not bool(d.get(Kit.GS_FLAG, false)):
				return
			st = p_from_match(d)
			if d.get("timerMs") != null:
				end_at = Time.get_ticks_msec() + float(d.timerMs)
			_refresh()
		Kit.F_GS_RESULT:
			var r: Dictionary = d.get("result") if d.get("result") is Dictionary else {}
			if not bool(r.get(Kit.GS_FLAG, false)):
				return
			result = p_from_end(d)
			result_until = Time.get_ticks_msec() + RESULT_MS
			st["state"] = "ended"
			_toast(result)
			_refresh()

func live() -> bool:
	return str(st.get("state", "")) == "running" or ( not result.is_empty() and Time.get_ticks_msec() < result_until)

const REASONS: = {"guild_not_top4": "your guild was not in the top 4", "left_early": "you left the room", "no_kills": "your guild had no kills"}

func _toast(d: Dictionary) -> void :
	var mine = d.get("mine")
	if not (mine is Dictionary) or root == null or not root.has_method("toast"):
		return
	var silk: = int(mine.get("silk", 0))
	var rk: = int(mine.get("rank", 0))
	var msg: = ("Guild Survival: your guild placed %s - you earned %d Silk." % [_ord(rk), silk]) if silk > 0\
	else (("Guild Survival: your guild placed %s - no Silk this time." % _ord(rk)) if rk > 0 else "Guild Survival: no reward this time.")
	root.toast(msg, 6.0)

static func _ord(n: int) -> String:
	if n <= 0:
		return "-"
	var suf: = "th"
	if n % 100 < 11 or n % 100 > 13:
		suf = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, suf]

func _in_world() -> bool:
	return main != null and bool(main.get("online")) and main.get("self_ent") != null and not bool(main.get("_loading"))

func _refresh() -> void :
	k = UiTheme.k(get_viewport())
	visible = live() and (_in_world() or main == null)
	var run: = visible and str(st.get("state", "")) == "running" and end_at > 0.0
	if run and _tick.is_stopped():
		_tick.start()
	elif not run and not _tick.is_stopped():
		_tick.stop()
	queue_redraw()

func origin() -> Vector2:
	var css: = get_viewport_rect().size / k
	if root != null and root.get("top") != null and root.top.has_method("minimap_rect"):
		var mm: Rect2 = root.top.minimap_rect()
		var ox: = mm.position.x / k - 8.0 - W
		var oy: = mm.position.y / k + 22.0
		if oy + box_h() > mm.position.y / k + 78.0:
			ox -= 36.0
		return Vector2(ox, oy)
	return Vector2(css.x - 8.0 - 150.0 - W, 30.0)

func box_h() -> float:
	var h: = 3.0 + 11.0 + 5.0 * LH + 2.0 + ((3.0 + LH) if _six() else 0.0)
	if _result_line() != "":
		h += LH + 2.0
	return h

func _result_line() -> String:
	if result.is_empty():
		return ""
	if str(result.get("line", "")) != "":
		return str(result.line)
	var g: Array = result.get("guilds", []) if result.get("guilds") is Array else []
	if g.is_empty() or not (g[0] is Dictionary):
		return "Match over"
	return "Winner: %s" % str(g[0].get("name", "Guild #1"))

func _r(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(x * k, y * k, w * k, h * k)

func _t(x: float, y: float, s: String, fs: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, w: = -1.0) -> void :
	UiTheme.text(self, Vector2(x * k, y * k), s, fs * k, col, weight, align, w * k if w > 0.0 else -1.0, true)

func _fit(s: String, fs: float, weight: int, maxw: float) -> String:
	if UiTheme.text_w(s, fs * k, weight) / k <= maxw:
		return s
	var t: = s
	while t.length() > 1 and UiTheme.text_w(t + "…", fs * k, weight) / k > maxw:
		t = t.substr(0, t.length() - 1)
	return t + "…"

func _draw() -> void :
	if not visible:
		return
	var o: = origin()
	var x: = o.x
	var y: = o.y
	UiTheme.rrect(self, _r(x, y, W, box_h()), 3.0 * k, Color(0.039, 0.047, 0.063, 0.42), Color(0, 0, 0, 0), 0.0)
	var left: = maxf(0.0, (end_at - Time.get_ticks_msec()) / 1000.0) if str(st.get("state", "")) == "running" else 0.0
	_t(x + 3.0, y + 9.5, "Guild Survival", FS + 0.5, UiTheme.TEXT, 700)
	if left > 0.0:
		var ts: = "%d:%02d" % [int(left) / 60, int(left) % 60]
		_t(x + W - 3.0 - UiTheme.text_w(ts, (FS + 0.5) * k, 700) / k, y + 9.5, ts, FS + 0.5, GOLD, 700)
	draw_rect(_r(x + 4.0, y + 11.5, W - 8.0, 0.8), GOLD)
	var src: Dictionary = result if not result.is_empty() and result.get("guilds") is Array else st
	var top: Array = src.get("guilds", []) if src.get("guilds") is Array else []
	var me: Dictionary = st.get("myGuild", {}) if st.get("myGuild") is Dictionary else {}
	var my_rank: = int(me.get("rank", 0)) if me.get("rank") != null else 0
	if not result.is_empty() and result.get("mine") is Dictionary and int(result.mine.get("rank", 0)) > 0:
		my_rank = int(result.mine.rank)
		for rr in top:
			if rr is Dictionary and int(rr.get("rank", 0)) == my_rank:
				me = {"rank": my_rank, "name": str(rr.get("name", me.get("name", ""))), "kills": int(rr.get("kills", 0))}
	var yy: = y + 14.0
	for i in 5:
		var ly: = yy + (i + 1) * LH - 2.0
		if i >= top.size() or not (top[i] is Dictionary):
			_t(x + 3.0, ly, str(i + 1), FS, Color(1, 1, 1, 0.25), 400, HORIZONTAL_ALIGNMENT_LEFT, 8.0)
			continue
		var row: Dictionary = top[i]
		var rank: = int(row.get("rank", i + 1))
		var mine: = my_rank == rank
		if mine:
			draw_rect(_r(x + 1.0, ly - LH + 2.0, W - 2.0, LH), Color(1.0, 0.85, 0.35, 0.16))
		_row(x, ly, rank, str(row.get("name", "Guild #%d" % rank)), int(row.get("kills", 0)), mine, bool(row.get("top", rank <= TOP_N)))
	var sy: = yy + 5.0 * LH + 3.0
	var ly6: = yy + 5.0 * LH - 2.0
	if _six():
		draw_rect(_r(x + 3.0, sy - 1.5, W - 6.0, 0.5), Color(1, 1, 1, 0.25))
		ly6 = sy + LH - 2.0
		if my_rank > 5:
			_row(x, ly6, my_rank, str(me.get("name", "My guild")), int(me.get("kills", 0)), true, my_rank <= TOP_N)
		else:
			_t(x + 3.0, ly6, "No guild kills yet", FS, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_LEFT, W - 6.0)
	var rl: = _result_line()
	if rl != "":
		_t(x + 3.0, ly6 + LH + 1.5, _fit(rl, FS, 700, W - 6.0), FS, GOLD, 700)

func _row(x: float, ly: float, rank: int, nm: String, kills: int, bold: bool, top4: bool) -> void :
	var wgt: = 700 if bold else 400
	var rs: = str(rank)
	var rw: = 8.0 if rs.length() < 3 else 13.0
	_t(x + 3.0, ly, rs, FS, GOLD if top4 else (UiTheme.TEXT if bold else UiTheme.TEXT_DIM), 700 if top4 else wgt, HORIZONTAL_ALIGNMENT_LEFT, rw)
	var kv: = "%d" % kills
	var kw: = UiTheme.text_w(kv, FS * k, wgt) / k
	_t(x + W - 3.0 - kw, ly, kv, FS, GOLD if bold else UiTheme.TEXT, wgt)
	_t(x + 3.0 + rw + 1.0, ly, _fit(nm, FS, wgt, W - 6.0 - rw - 3.0 - kw - 2.0), FS, UiTheme.TEXT, wgt)

func covers(pos: Vector2) -> bool:
	return visible and _r(origin().x, origin().y, W, box_h()).has_point(pos)

static func covers_at(pos: Vector2) -> bool:
	return instance != null and is_instance_valid(instance) and instance.covers(pos)


func _six() -> bool:
	var me: Dictionary = st.get("myGuild", {}) if st.get("myGuild") is Dictionary else {}
	var r: = int(me.get("rank", 0)) if me.get("rank") != null else 0
	if not result.is_empty() and result.get("mine") is Dictionary and int(result.mine.get("rank", 0)) > 0:
		r = int(result.mine.rank)
	return r == 0 or r > 5






func p_rows(a) -> Array:
	var out: Array = []
	if a is Array:
		for g in a:
			if g is Dictionary:
				var rk: = int(g.get("rank", out.size() + 1))
				out.append({"rank": rk, "name": str(g.get("name", "")), "kills": int(g.get("kills", 0)), 
					"top": bool(g.get("top4", rk <= TOP_N)), "mine": bool(g.get("mine", false))})
	return out

func p_from_match(d: Dictionary) -> Dictionary:
	var rows: = p_rows(d.get("guilds"))
	var you: Dictionary = d.get("you") if d.get("you") is Dictionary else {}
	var yg: Dictionary = you.get("guild") if you.get("guild") is Dictionary else {}
	var me: = {}
	if not yg.is_empty():
		me = {"rank": int(yg.get("rank", 0)), "name": str(yg.get("name", "")), "kills": int(yg.get("kills", 0))}
	else:
		for r in rows:
			if bool(r.mine):
				me = {"rank": int(r.rank), "name": str(r.name), "kills": int(r.kills)}
	var s: = str(d.get("state", ""))
	return {"state": "ended" if s in ["ended", "finished", "done", "over"] else "running", "guilds": rows, "myGuild": me}

func p_from_end(d: Dictionary) -> Dictionary:
	var r: Dictionary = d.get("result") if d.get("result") is Dictionary else {}
	var rw: Dictionary = d.get("reward") if d.get("reward") is Dictionary else {}
	var rows: = p_rows(r.get("guildRanking"))
	var rk: = int(r.get("guildRank", 0)) if r.get("guildRank") != null else 0
	if rk <= 0:
		for x in rows:
			if bool(x.mine):
				rk = int(x.rank)
	return {"guilds": rows, "mine": {"rank": rk, "silk": int(rw.get("silk", 0))}}

func p_reset() -> void :
	if st.is_empty() and result.is_empty():
		return
	st = {}
	result = {}
	result_until = 0.0
	end_at = 0.0
	_refresh()
