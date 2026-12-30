extends Control


















const W: = 84.0
const LH: = 8.5
const FS: = 6.5
const GOLD: = Color(1.0, 0.86, 0.36)
const RED: = Color(0.94, 0.33, 0.3)
const BLUE: = Color(0.38, 0.62, 1.0)
const SUIT_META: = "p213_ctf_suit"

static var instance = null
var root = null
var main = null
var st: = {}
var st_at: = 0.0
var teams: = {}
var _suited: = {}
var k: = 2.0
var _tick: Timer
var sent_log: Array = []

func _ready() -> void :
	instance = self
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_tick = Timer.new()
	_tick.wait_time = 0.5
	_tick.timeout.connect(_on_tick)
	add_child(_tick)
	var net = get_node_or_null("/root/Net")
	if net != null and net.has_signal("frame"):
		net.frame.connect(on_frame)
	get_viewport().size_changed.connect(_refresh)

func _exit_tree() -> void :
	if instance == self:
		instance = null

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"styria.state":
			st = d
			st_at = float(Time.get_ticks_msec())
			if str(d.get("state", "")) == "ended":
				_all_suits_off()
			_refresh()
		"styria.team":
			var id: = int(d.get("id", -1))
			var tm: = str(d.get("team", ""))
			if tm == "":
				teams.erase(id)
			else:
				teams[id] = tm
			_apply_suits()
		"styria.teams":
			teams.clear()
			var tt = d.get("teams")
			if tt is Dictionary:
				for key in tt:
					teams[int(key)] = str(tt[key])
			_apply_suits()
		"styria.box":
			var txt: = str(d.get("text", "")) if d.get("text") != null else ""
			_notice(txt if txt != "" else "The Storage Boxes have appeared!")

func running() -> bool:
	return str(st.get("state", "")) in ["waiting", "running"]

func _refresh() -> void :
	k = UiTheme.k(get_viewport())
	visible = running()
	if visible:
		if _tick.is_stopped():
			_tick.start()
	elif not _tick.is_stopped():
		_tick.stop()
	queue_redraw()

func _on_tick() -> void :
	_apply_suits()
	queue_redraw()


func left_ms() -> float:
	if st.get("endsAt") != null:
		var net = get_node_or_null("/root/Net")
		var now: float = float(net.server_now()) if net != null and net.has_method("server_now") else Time.get_unix_time_from_system() * 1000.0
		return maxf(0.0, float(st.endsAt) - now)
	if st.get("timerMs") != null:
		return maxf(0.0, float(st.timerMs) - (float(Time.get_ticks_msec()) - st_at))
	return 0.0

static func mmss(ms: float) -> String:
	var s: = maxi(0, int(ceil(ms / 1000.0)))
	return "%d:%02d" % [s / 60, s % 60]

func _notice(s: String) -> void :
	if not load("res://scripts/ui/orig_notice.gd").say(s, "quest") and root != null and root.has_method("toast"):
		root.toast(s, 4.0)


func _ent(id: int):
	if main == null:
		return null
	if main.get("self_ent") != null and is_instance_valid(main.self_ent) and int(main.get("self_id")) == id:
		return main.self_ent
	return main.ents.get(id) if main.get("ents") is Dictionary else null


static func suit_model(chr, team: String) -> String:
	var body: = str(chr.get("style")).get_slice("_", 0)
	var race: = "eu" if body.begins_with("europe") else "ch"
	var sex: = "w" if body.ends_with("woman") else "m"
	return "items/ctf_suit/%s_%s_ctf_%s.glb" % [race, sex, "red" if team == "red" else "blue"]

func _suit_on(e, tm: String) -> bool:
	var chr = e.get("chr")
	if chr == null or not chr.has_method("set_job_suit"):
		return false
	var m: = suit_model(chr, tm)
	e.set_meta(SUIT_META, true)
	chr.set_job_suit("hunter:ctf_" + m.get_file().get_basename(), [["job_suit", m]], load("res://scripts/event_arena.gd").P213_SUIT_HIDES)
	return true

func _suit_off(e) -> void :
	if e == null or not is_instance_valid(e):
		return
	e.remove_meta(SUIT_META)
	var chr = e.get("chr")
	if chr != null and chr.has_method("set_job_suit"):
		chr.set_job_suit("", [], [])

func _apply_suits() -> void :
	if main == null:
		return
	for id in teams:
		var tm: String = teams[id]
		if _suited.get(id, "") == tm:
			continue
		var e = _ent(id)
		if e == null or not is_instance_valid(e) or not _suit_on(e, tm):
			continue
		_suited[id] = tm
	for id in _suited.keys():
		if not teams.has(id):
			_suit_off(_ent(id))
			_suited.erase(id)

func _all_suits_off() -> void :
	teams.clear()
	_apply_suits()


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
	return 3.0 + 11.0 + LH + 5.0 * LH + (LH + 3.0 if _you_line() != "" else 0.0) + 3.0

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

func _you_line() -> String:
	var you = st.get("you")
	if not (you is Dictionary) or you.get("rank") == null:
		return ""
	var rank: = int(you.rank)
	return "" if rank <= 5 else "%d  You  %s" % [rank, km(float(you.get("points", 0)))]

func _draw() -> void :
	if not visible:
		return
	var o: = origin()
	var x: = o.x
	var y: = o.y
	UiTheme.rrect(self, _r(x, y, W, box_h()), 3.0 * k, Color(0.039, 0.047, 0.063, 0.42), Color(0, 0, 0, 0), 0.0)

	var cx: = x + W * 0.5
	var ty: = y + 10.0
	var es: = 9.0
	var NP = load("res://scripts/nameplates.gd")
	var er: Texture2D = NP.p_emblem("red", 20)
	var eb: Texture2D = NP.p_emblem("blue", 20)
	if er != null:
		draw_texture_rect(er, _r(cx - 3.5 - es, ty - 8.0, es, es), false)
	if eb != null:
		draw_texture_rect(eb, _r(cx + 3.5, ty - 8.0, es, es), false)
	_t(cx - 3.0, ty, ":", 7.5, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, 6.0)
	_t(x + 2.0, ty, km(float(st.get("red", 0))), 8.0, RED, 700, HORIZONTAL_ALIGNMENT_RIGHT, W * 0.5 - 7.0 - es)
	_t(cx + 6.0 + es, ty, km(float(st.get("blue", 0))), 8.0, BLUE, 700, HORIZONTAL_ALIGNMENT_LEFT, W * 0.5 - 8.0 - es)

	var t2: = ty + LH
	var waiting: = str(st.get("state", "")) == "waiting"
	_t(x, t2, ("Starts in " if waiting else "") + mmss(left_ms()), FS, GOLD, 700, HORIZONTAL_ALIGNMENT_CENTER, W)

	var top: Array = st.get("top", []) if st.get("top") is Array else []
	var yy: = t2 + 1.0
	for i in 5:
		var ly: = yy + (i + 1) * LH
		if i >= top.size() or not (top[i] is Dictionary):
			_t(x + 3.0, ly, str(i + 1), FS, Color(1, 1, 1, 0.25), 400, HORIZONTAL_ALIGNMENT_LEFT, 8.0)
			continue
		var row: Dictionary = top[i]
		var col: = RED if str(row.get("team", "")) == "red" else BLUE
		_t(x + 3.0, ly, str(i + 1), FS, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_LEFT, 8.0)
		draw_circle(Vector2((x + 12.5) * k, (ly - 2.3) * k), 1.6 * k, col)
		var pv: = km(float(row.get("points", 0)))
		var pw: = UiTheme.text_w(pv, FS * k, 700) / k
		_t(x + W - 3.0 - pw, ly, pv, FS, UiTheme.TEXT, 700)
		_t(x + 16.0, ly, _fit(str(row.get("name", "")), FS, 400, W - 16.0 - 3.0 - pw - 3.0), FS, UiTheme.TEXT, 400)
	var yl: = _you_line()
	if yl != "":
		var sy: = yy + 6.0 * LH + 3.0
		draw_rect(_r(x + 3.0, sy - LH + 1.0, W - 6.0, 0.5), Color(1, 1, 1, 0.25))
		_t(x + 3.0, sy, yl, FS, GOLD, 700, HORIZONTAL_ALIGNMENT_LEFT, W - 6.0)


static func km(n: float) -> String:
	return load("res://scripts/events/guild_boss.gd").km(n)
