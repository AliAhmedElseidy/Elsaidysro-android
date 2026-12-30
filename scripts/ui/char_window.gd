extends Control

















































signal closed

const W: = 540.0
const H: = 292.0
const TITLE: = Rect2(8, 6, 524, 40)
const CLOSE: = Rect2(488, 9, 38, 34)
const LX: = 16.0
const LW: = 248.0
const RX: = 282.0
const RW: = 242.0
const DIV_X: = 273.0
const Y0: = 56.0
const ROW_H: = 38.0
const PLUS: = 34.0
const STAT_PITCH: = 20.0
const BTN_H: = 36.0
const OK: = Color("#5dbb63")
const SHIELD: = Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.38)

const PROF_NAMES: = {"lumberjack": "Lumberjack", "miner": "Miner", "handyman": "Handyman", "enchanter": "Enchanter"}
const PROF_MAX: = 80
const STR_NOTE: = "HP, physical attack & defense"
const INT_NOTE: = "MP, magical attack & defense"

var root: Node = null
var k: = 2.0

var me: = {"name": "", "style": "", "level": 1, "str": 0, "int": 0, "statPoints": 0, "hp": 0, "mp": 0, 
	"derived": {}, "professions": []}
var pending: = {"str": 0, "int": 0}
var sent_log: Array = []
var _seeded: = false
var _css: = Vector2(820, 360)
var _win: = Rect2()
var _down: = ""
var _down_idx: = -1
var _sig: = ""
var _portrait: Texture2D = null
var _portrait_key: = ""
static var _portraits: = {}

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_seed_from_main()
	get_viewport().size_changed.connect(_relayout)


func open(_arg = null) -> void :
	if visible:
		return

	_seed_from_main()
	visible = true
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["chat"]

func _has_point(_pt: Vector2) -> bool:
	return visible

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			if d.get("self") is Dictionary:
				_seed(d.self)
		"stats.update":
			var b = d.get("base")
			if b is Dictionary:
				me["str"] = _i(b.get("str"), me["str"])
				me["int"] = _i(b.get("int"), me["int"])
				me.statPoints = _i(b.get("unspent"), me.statPoints)
			if d.get("derived") is Dictionary:
				me.derived = d.derived
			me.hp = _i(d.get("hp"), me.hp)
			me.mp = _i(d.get("mp"), me.mp)
			_seeded = true
		"progress.levelUp":
			me.level = _i(d.get("level"), me.level)
			me.statPoints = _i(d.get("statPoints"), me.statPoints)
		"vitals.update":
			me.hp = _i(d.get("hp"), me.hp)
			me.mp = _i(d.get("mp"), me.mp)
		"profession.update":
			if d.get("professions") is Array:
				me.professions = d.professions
		_:
			return
	_changed()


func _seed_from_main() -> void :
	var m = root.main if root != null and root.get("main") != null else null
	if m == null:
		return
	if not _seeded and m.get("self_info") is Dictionary and not (m.self_info as Dictionary).is_empty():
		_seed(m.self_info)

	if bool(m.get("online")):
		me.hp = int(m.hp)
		me.mp = int(m.mp)
		if m.get("hud") != null and m.hud.get("level") != null:
			me.level = int(m.hud.level)

func _seed(s: Dictionary) -> void :
	for kk in ["name", "style"]:
		if s.get(kk) != null:
			me[kk] = str(s[kk])
	for kk in ["level", "str", "int", "statPoints", "hp", "mp"]:
		me[kk] = _i(s.get(kk), me[kk])
	if s.get("derived") is Dictionary:
		me.derived = s.derived
	me.professions = s.professions if s.get("professions") is Array else []
	_seeded = true
	_changed()

static func _i(v, dflt) -> int:
	if v is int or v is float:
		return int(v)
	return int(dflt)

func free_points() -> int:
	return int(me.statPoints) - int(pending["str"]) - int(pending["int"])

func _changed() -> void :
	if not visible:
		return
	var s: = JSON.stringify([me, pending])
	if s != _sig:
		_sig = s
		queue_redraw()


func add_point(stat: String) -> void :
	if free_points() > 0:
		pending[stat] = int(pending[stat]) + 1
	_changed()

func reset_pending() -> void :
	pending = {"str": 0, "int": 0}
	_changed()

func apply() -> void :
	var a: = int(pending["str"]) + int(pending["int"])
	if a > 0:
		_send("stats.allocate", {"str": int(pending["str"]), "int": int(pending["int"])})
	pending = {"str": 0, "int": 0}
	_changed()

func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d])
	if sent_log.size() > 32:
		sent_log.pop_front()
	var net: = get_node_or_null("/root/Net")
	if net:
		net.send(t, d)


func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	_css = vs / k
	var x: = maxf(4.0, roundf((_css.x - W) * 0.5))
	var y: = maxf(4.0, roundf((_css.y - H) * 0.5))
	_win = Rect2(x * k, y * k, W * k, H * k)
	_sig = ""
	_changed()

func _r(r: Rect2) -> Rect2:
	return Rect2(_win.position + r.position * k, r.size * k)

func _plus_rect(row: int) -> Rect2:
	return Rect2(LX + LW - PLUS, Y0 + row * (ROW_H + 4.0) + (ROW_H - PLUS) * 0.5, PLUS, PLUS)

func _btn_rect(i: int) -> Rect2:
	var bw: = (LW - 8.0) * 0.5
	return Rect2(LX + i * (bw + 8.0), H - 12.0 - BTN_H, bw, BTN_H)

func _hit(pos: Vector2) -> String:
	if not _win.has_point(pos):
		return "backdrop"
	if _r(CLOSE).has_point(pos):
		return "close"
	for i in 2:
		if _r(_plus_rect(i).grow(3.0)).has_point(pos):
			return "plus_str" if i == 0 else "plus_int"
		if _r(_btn_rect(i)).has_point(pos):
			return "reset" if i == 0 else "apply"
	if _r(p409_tap()).has_point(pos):
		return "close"
	return "panel"


func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenDrag:
		accept_event()
		return
	if not (ev is InputEventScreenTouch):
		return
	accept_event()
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
			"backdrop", "close": close()
			"plus_str": add_point("str")
			"plus_int": add_point("int")
			"reset": reset_pending()
			"apply": apply()

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == KEY_ESCAPE or ev.keycode == KEY_C):
		close()
		get_viewport().set_input_as_handled()


func _txt(pos: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(self, _win.position + pos * k, s, size * k, col, weight, align, width * k if width > 0.0 else -1.0)

func _tw(s: String, size: float, weight: = 400) -> float:
	return UiTheme.text_w(s, size * k, weight) / k

func _box(r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0), bw: = 0.5) -> void :
	UiTheme.rrect(self, _r(r), radius * k, fill, border, maxf(1.0, bw * k) if border.a > 0.0 else 0.0)

func _hline(x: float, y: float, w: float) -> void :
	draw_rect(_r(Rect2(x, y, w, 0.0)).grow_individual(0, 0, 0, maxf(1.0, 0.5 * k)), UiTheme.LINE_SOFT)

func _draw() -> void :
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), SHIELD)
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, _r(Rect2(0, 0, W, H)), k):
		_box(Rect2(0, 0, W, H), 10.0, UiTheme.BG, Color(1, 1, 1, 0.3))
	_draw_title()
	_draw_alloc()
	_draw_professions()
	_draw_buttons()
	draw_rect(_r(Rect2(DIV_X, Y0 + 2.0, 0.0, H - Y0 - 14.0)).grow_individual(0, 0, maxf(1.0, 0.5 * k), 0), UiTheme.LINE_SOFT)
	_draw_derived()

func _draw_title() -> void :
	if _p169_orig() == null:
		_box(TITLE, 8.0, Color(0.04, 0.043, 0.05, 0.88), Color(1, 1, 1, 0.3))
	var pc: = Vector2(TITLE.position.x + 6.0 + 14.0, TITLE.position.y + TITLE.size.y * 0.5)
	var tex: = _portrait_tex()
	draw_circle(_win.position + pc * k, 14.0 * k, Color(0.11, 0.11, 0.12))
	if tex:
		draw_texture_rect(tex, Rect2(_win.position + (pc - Vector2(13, 13)) * k, Vector2(26, 26) * k), false)
	draw_arc(_win.position + pc * k, 14.0 * k - 0.5 * k, 0, TAU, 48, UiTheme.LINE_STRONG, maxf(1.0, 1.0 * k), true)
	var title: = "Character — %s" % str(me.name)
	_txt(Vector2(pc.x + 22.0, TITLE.position.y + TITLE.size.y * 0.5 + 14.0 * 0.36), title, 14.0, UiTheme.TEXT, 700)
	var cdown: = _down == "close"
	var OSk = _p169_orig()
	if OSk != null:
		var cs: = minf(CLOSE.size.x, CLOSE.size.y) * 0.62
		OSk.art_button(self, _r(Rect2(CLOSE.get_center() - Vector2(cs, cs) * 0.5, Vector2(cs, cs))), "common/com_windowclose", cdown)
		if OSk.p409_debug:
			OSk.dash_rect(self, _r(p409_tap()), k)
	else:
		_box(CLOSE, 4.0, Color(0.2, 0.2, 0.22, 0.95) if cdown else Color(0.1, 0.102, 0.11, 0.95), Color(1, 1, 1, 0.3))
		_txt(Vector2(CLOSE.position.x, CLOSE.position.y + CLOSE.size.y * 0.5 + 15.0 * 0.36), "✕", 15.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, CLOSE.size.x)

func _portrait_tex() -> Texture2D:
	var style: = str(me.style)
	if style == _portrait_key:
		return _portrait
	_portrait_key = style
	if _portraits.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/portraits.json"))
		_portraits = j if j is Dictionary else {"_": ""}
	var key: = UiRoot.p52_face(style)
	_portrait = UiTheme.circle_tex("res://assets/icons/%s.png" % key) if key != "" else null
	return _portrait

func _draw_alloc() -> void :
	var fp: = free_points()
	var rows: = [["Strength", "str", STR_NOTE], ["Intelligence", "int", INT_NOTE]]
	for i in 2:
		var y: = Y0 + i * (ROW_H + 4.0)
		var stat: String = rows[i][1]
		_box(Rect2(LX - 4.0, y, LW + 4.0, ROW_H), 6.0, Color(1, 1, 1, 0.03))
		_txt(Vector2(LX + 4.0, y + 16.0), str(rows[i][0]), 13.0, UiTheme.TEXT_DIM)
		_txt(Vector2(LX + 4.0, y + 31.0), str(rows[i][2]), 10.5, UiTheme.TEXT_OFF)

		var pr: = _plus_rect(i)
		var xr: = pr.position.x - 8.0
		var pend: = int(pending[stat])
		if pend > 0:
			var ps: = " +%d" % pend
			xr -= _tw(ps, 13.0, 700)
			_txt(Vector2(xr, y + 24.0), ps, 13.0, OK, 700)
		var vs: = "%d" % p212_total(stat)
		xr -= _tw(vs, 13.0, 700)
		_txt(Vector2(xr, y + 24.0), vs, 13.0, UiTheme.TEXT, 700)

		var dis: = fp <= 0
		var down: = _down == "plus_" + stat and not dis
		var fill: = Color(0.24, 0.245, 0.26) if down else Color(0.16, 0.165, 0.18)
		var border: = Color(1, 1, 1, 0.55)
		var tc: = UiTheme.TEXT
		if dis:
			fill.a *= 0.5;border.a *= 0.4;tc.a *= 0.4
		var pt: Texture2D = _p169_orig().tex("orig2/com_plus_button" + ("_disable" if dis else ("_press" if down else ""))) if _p169_orig() != null else null
		if pt != null:
			var ps2: = minf(pr.size.x, pr.size.y) * 0.8
			draw_texture_rect(pt, _r(Rect2(pr.get_center() - Vector2(ps2, ps2) * 0.5, Vector2(ps2, ps2))), false)
		else:
			_box(pr, 4.0, fill, border)
			_draw_plus(pr, tc)
	var fy: = Y0 + 2.0 * (ROW_H + 4.0) + 12.0
	var lbl: = "Free points: "
	_txt(Vector2(LX + 4.0, fy), lbl, 11.0, UiTheme.TEXT_DIM)
	_txt(Vector2(LX + 4.0 + _tw(lbl, 11.0), fy), "%d" % fp, 11.0, OK if fp > 0 else UiTheme.TEXT, 700)
	_hline(LX, fy + 8.0, LW)

func _draw_plus(r: Rect2, col: Color) -> void :
	var c: = _win.position + r.get_center() * k
	var a: = 6.5 * k
	var t: = maxf(1.5, 1.6 * k)
	draw_line(c - Vector2(a, 0), c + Vector2(a, 0), col, t, true)
	draw_line(c - Vector2(0, a), c + Vector2(0, a), col, t, true)

func _draw_professions() -> void :
	var y: = Y0 + 2.0 * (ROW_H + 4.0) + 12.0 + 8.0 + 16.0
	_txt(Vector2(LX + 4.0, y), "Professions", 11.0, UiTheme.TEXT_DIM)
	var list: Array = me.professions if me.professions is Array else []
	if list.is_empty():
		_txt(Vector2(LX + 4.0, y + 17.0), "None — visit a Profession Trainer.", 11.0, UiTheme.TEXT_OFF)
		return
	y += 6.0
	for p in list:
		if not (p is Dictionary):
			continue
		var id: = str(p.get("id", ""))
		var name: = str(PROF_NAMES.get(id, id))
		var maxed: bool = p.get("xpToNext") == null
		var lv: = "Lv %d/%d" % [_i(p.get("level"), 1), PROF_MAX] + (" — Max" if maxed else "")
		_txt(Vector2(LX + 4.0, y + 14.0), name, 12.0, UiTheme.TEXT)
		_txt(Vector2(LX + 4.0, y + 14.0), lv, 12.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_RIGHT, LW - 8.0)
		var pct: = 100.0 if maxed else clampf(roundf(float(p.get("xp", 0)) / maxf(1.0, float(p.get("xpToNext", 1))) * 100.0), 0.0, 100.0)
		var br: = Rect2(LX + 4.0, y + 19.0, LW - 8.0, 4.0)
		_box(br, 2.0, Color(1, 1, 1, 0.08), Color(0, 0, 0, 0.6))
		if pct > 0.0:
			_box(Rect2(br.position, Vector2(br.size.x * pct / 100.0, br.size.y)), 2.0, Color(0.85, 0.86, 0.88, 0.85))
		y += 28.0

func _draw_buttons() -> void :
	var a: = int(pending["str"]) + int(pending["int"])
	for i in 2:
		var r: = _btn_rect(i)
		var id: = "reset" if i == 0 else "apply"
		var dis: = a == 0
		var down: = _down == id and not dis
		var fill: = Color(0.24, 0.245, 0.26) if down else Color(0.16, 0.165, 0.18)
		var border: = Color(1, 1, 1, 0.55)
		var tc: = UiTheme.TEXT
		if i == 1:
			fill = Color(1, 1, 1) if down else Color(0.88, 0.885, 0.9)
			border = Color(1, 1, 1, 0.95)
			tc = Color(0.06, 0.065, 0.075)
		if dis:
			fill.a *= 0.5;border.a *= 0.5;tc.a *= 0.5
		var lbl: = "Reset" if i == 0 else "Apply"
		if _p169_orig() != null and _p169_orig().button(self, _r(r), lbl, "disable" if dis else ("press" if down else ""), 13.0 * k):
			continue
		_box(r, 4.0, fill, border)
		_txt(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 13.0 * 0.36), lbl, 13.0, tc, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func derived_rows() -> Array:
	var s: Dictionary = me.derived if me.derived is Dictionary else {}
	var f: = func(key: String) -> float:
		var v = s.get(key)
		return float(v) if (v is float or v is int) else 0.0
	var rng: = func(a: String, b: String, inc: String) -> String:
		return "%d - %d" % [floori(f.call(a) * (1.0 + f.call(inc))), floori(f.call(b) * (1.0 + f.call(inc)))]
	return [
		["Level", "%d" % int(me.level)], 
		["HP", "%d / %d" % [int(me.hp), int(f.call("maxHp"))]], 
		["MP", "%d / %d" % [int(me.mp), int(f.call("maxMp"))]], 
		["Phys. attack", rng.call("physAtkMin", "physAtkMax", "physAtkIncPct")], 
		["Mag. attack", rng.call("magAtkMin", "magAtkMax", "magAtkIncPct")], 
		["Phys. defense", "%d" % floori(f.call("physDef"))], 
		["Mag. defense", "%d" % floori(f.call("magDef"))], 
		["Hit rate", "%d" % floori(f.call("hitRatio"))], 
		["Parry ratio", "%d" % floori(f.call("parryRatio"))], 
		["Phys. balance", "%d%%" % floori(f.call("physBalancePct"))], 
		["Mag. balance", "%d%%" % floori(f.call("magBalancePct"))], 
	]

func _draw_derived() -> void :
	var rows: = derived_rows()
	for i in rows.size():
		var y: = Y0 + i * STAT_PITCH
		if i % 2 == 0:
			_box(Rect2(RX - 4.0, y, RW + 4.0, STAT_PITCH), 4.0, Color(1, 1, 1, 0.03))
		var by: = y + STAT_PITCH * 0.5 + 13.0 * 0.36
		_txt(Vector2(RX + 2.0, by), str(rows[i][0]), 13.0, UiTheme.TEXT_DIM)
		_txt(Vector2(RX, by), str(rows[i][1]), 13.0, UiTheme.TEXT, 400, HORIZONTAL_ALIGNMENT_RIGHT, RW - 4.0)


func _p169_orig():
	var OSk = load("res://scripts/ui/orig_skin.gd")
	return OSk if OSk.tex("common/com_button") != null else null



func p212_total(stat: String) -> int:
	var b: = int(me[stat])
	var dv = me.get("derived")
	if dv is Dictionary and (dv.get(stat) is float or dv.get(stat) is int):
		return maxi(b, int(dv[stat]))
	return b




const P409_OS: = preload("res://scripts/ui/orig_skin.gd")
func p409_tap() -> Rect2:
	var cs: = minf(CLOSE.size.x, CLOSE.size.y) * 0.62
	return P409_OS.close_tap(Rect2(CLOSE.get_center() - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), 1.0)
