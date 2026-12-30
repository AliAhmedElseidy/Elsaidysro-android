extends Control














const W: = 84.0
const LH: = 8.5
const FS: = 6.5
const GOLD: = Color(1.0, 0.86, 0.36)

static var instance = null
var root = null
var main = null
var st: = {}
var tab: = "guild"
var k: = 2.0
var _hits: Array = []
var _down: = ""
var sent_log: Array = []

func _ready() -> void :
	instance = self
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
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
		"guildboss.state":
			st = d
			_refresh()
		"guildboss.result":
			_result(d)
			st = {}
			_refresh()

func live() -> bool:
	return str(st.get("state", "")) in ["registered", "in_room", "boss_alive"]

func boss_alive() -> bool:
	var b = st.get("boss")
	return b is Dictionary and bool(b.get("alive", false))


func can_join() -> bool:
	return boss_alive() and str(st.get("state", "")) == "registered"


const REASONS: = {"below_min_damage": "your damage was below the minimum", "joined_guild_too_late": "you joined the guild too late", 
	"device_already_paid": "this device was already paid", "account_already_paid": "this account was already paid", 
	"guild_not_top3": "your guild was not in the top 3", "boss_survived": "the boss survived"}

func _result(d: Dictionary) -> void :
	var mine = d.get("mine")
	if not (mine is Dictionary) or root == null or not root.has_method("toast"):
		return
	var silk: = int(mine.get("silk", 0))
	var msg: = "Guild Boss: you earned %d Silk." % silk if silk > 0 else "Guild Boss: no reward - %s." % str(REASONS.get(str(mine.get("reason", "")), "no reward this time"))
	var split: = p_reward_split(mine)
	if silk > 0 and split != "":
		msg += """
""" + split
	root.toast(msg, 6.0)

func _in_world() -> bool:
	return main != null and bool(main.get("online")) and main.get("self_ent") != null and not bool(main.get("_loading"))

func _refresh() -> void :
	k = UiTheme.k(get_viewport())
	visible = live() and (_in_world() or main == null)
	if not visible:
		_hits.clear()
	queue_redraw()


static func km(n: float) -> String:
	var a: = absf(n)
	for u in [[1000000000.0, "B"], [1000000.0, "M"], [1000.0, "K"]]:
		if a >= float(u[0]):
			var x: = a / float(u[0])
			var s: = ("%.2f" % (floorf(x * 100.0) / 100.0)) if x < 10.0 else (("%.1f" % (floorf(x * 10.0) / 10.0)) if x < 100.0 else "%d" % int(floorf(x)))
			if s.contains("."):
				s = s.rstrip("0").rstrip(".")
			return s + str(u[1])
	return str(int(n))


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
	return 3.0 + 11.0 + 5.0 * LH + 3.0 + LH + 2.0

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
	_hits.clear()
	if not visible:
		return
	var o: = origin()
	var x: = o.x
	var y: = o.y
	var h: = box_h()
	UiTheme.rrect(self, _r(x, y, W, h), 3.0 * k, Color(0.039, 0.047, 0.063, 0.42), Color(0, 0, 0, 0), 0.0)

	for i in 2:
		var tb: String = ["guild", "player"][i]
		var tr: = Rect2(x + i * W * 0.5, y, W * 0.5, 13.0)
		var on: = tab == tb
		if on:
			draw_rect(_r(tr.position.x + 4.0, y + 11.5, tr.size.x - 8.0, 0.8), GOLD)
		_t(tr.position.x, y + 9.5, "Guild" if tb == "guild" else "Player", FS + 0.5, UiTheme.TEXT if on else UiTheme.TEXT_DIM, 700 if on else 400, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
		_hits.append([_r(tr.position.x, tr.position.y - 2.0, tr.size.x, tr.size.y + 4.0), "tab:" + tb])
	var top: Array = st.get("guilds" if tab == "guild" else "players", []) if st.get("guilds" if tab == "guild" else "players") is Array else []
	var me: Dictionary = st.get("myGuild" if tab == "guild" else "me", {}) if st.get("myGuild" if tab == "guild" else "me") is Dictionary else {}
	var my_rank: = int(me.get("rank", 0)) if me.get("rank") != null else 0
	var yy: = y + 14.0
	for i in 5:
		var ly: = yy + (i + 1) * LH - 2.0
		if i >= top.size() or not (top[i] is Dictionary):
			_t(x + 3.0, ly, str(i + 1), FS, Color(1, 1, 1, 0.25), 400, HORIZONTAL_ALIGNMENT_LEFT, 8.0)
			continue
		var row: Dictionary = top[i]
		var mine: = my_rank == i + 1
		if mine:
			draw_rect(_r(x + 1.0, ly - LH + 2.0, W - 2.0, LH), Color(1.0, 0.85, 0.35, 0.16))
		_row(x, ly, str(int(row.get("rank", i + 1))), str(row.get("name", "")), float(row.get("dmg", row.get("damage", 0))), mine)

	var sy: = yy + 5.0 * LH + 3.0
	draw_rect(_r(x + 3.0, sy - 1.5, W - 6.0, 0.5), Color(1, 1, 1, 0.25))
	var ly6: = sy + LH - 2.0
	if my_rank > 0:
		var nm: = str(me.get("name", st.get("guildName", "") if tab == "guild" else ""))
		if nm == "" and tab == "player" and main != null and main.get("self_ent") != null:
			nm = str(main.self_ent.ename)
		_row(x, ly6, str(my_rank), nm, float(me.get("dmg", me.get("damage", 0))), true)
	else:
		_t(x + 3.0, ly6, "No guild damage yet" if tab == "guild" else "No damage yet", FS, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_LEFT, W - 6.0)

func _row(x: float, ly: float, rank: String, nm: String, dmg: float, bold: bool) -> void :
	var wgt: = 700 if bold else 400
	var rw: = 8.0 if rank.length() < 3 else 13.0
	_t(x + 3.0, ly, rank, FS, UiTheme.TEXT_DIM if not bold else UiTheme.TEXT, wgt, HORIZONTAL_ALIGNMENT_LEFT, rw)
	var dv: = km(dmg)
	var dw: = UiTheme.text_w(dv, FS * k, wgt) / k
	_t(x + W - 3.0 - dw, ly, dv, FS, GOLD if bold else UiTheme.TEXT, wgt)
	_t(x + 3.0 + rw + 1.0, ly, _fit(nm, FS, wgt, W - 6.0 - rw - 3.0 - dw - 2.0), FS, UiTheme.TEXT, wgt)


func covers(pos: Vector2) -> bool:
	return visible and _hit_at(pos) != "" or (visible and _r(origin().x, origin().y, W, box_h()).has_point(pos))

static func covers_at(pos: Vector2) -> bool:
	return instance != null and is_instance_valid(instance) and instance.covers(pos)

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
	tap(h)

func tap(h: String) -> void :
	if h.begins_with("tab:"):
		tab = h.substr(4)
	queue_redraw()

func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d])
	var net = get_node_or_null("/root/Net")
	if net != null:
		net.send(t, d)




static func p_reward_split(mine: Dictionary) -> String:
	var base = null
	for k in ["base", "baseSilk", "damageSilk"]:
		if mine.get(k) != null:
			base = int(mine[k])
			break
	var bonus = null
	for k in ["bonus", "guildBonus", "bonusSilk"]:
		if mine.get(k) != null:
			bonus = int(mine[k])
			break
	if base == null and bonus == null:
		return ""
	var parts: Array = []
	if base != null:
		parts.append("Damage %s Silk" % _p_n(int(base)))
	if bonus != null and int(bonus) > 0:
		parts.append("Guild bonus %s Silk" % _p_n(int(bonus)))
	return " + ".join(PackedStringArray(parts))

static func _p_n(n: int) -> String:
	var s: = str(absi(n))
	var out: = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
