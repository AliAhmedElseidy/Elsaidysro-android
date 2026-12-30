extends Control













































signal closed

const Data: = preload("res://scripts/ui/skills_data.gd")
const Db: = preload("res://scripts/ui/item_db.gd")
const BotPanel: = preload("res://scripts/ui/skills_bot_panel.gd")

const MODES: = [["mastery", "Mastery"], ["bot", "Skills Bot"], ["bar", "Skill Bar"]]
const MODE_LABEL: = {"mastery": "MASTERY", "bot": "SKILLS BOT", "bar": "SKILL BAR"}
const ROW_SLOTS: = 8
const HUD_SLOTS: = 8
const ARM_MS: = 300.0
const LONG_MS: = 480.0
const MOVE_PX: = 12.0
const PAGE_HOVER_MS: = 350.0
const OK_GREEN: = Color("#9fd98e")
const BAD_RED: = Color("#ff8f7a")
const ARROW_GREEN: = Color("#2fa84f")
const ACTIVE_GREEN: = Color("#9fd98a")
const KIND_COL: = {"atk": Color("#ff9a6b"), "buf": Color("#8fd0ff"), "heal": Color("#8fe39a"), "deb": Color("#d49bff"), "pas": Color("#c4c6cc")}
const WEAPON_NAMES: = {"sword": "Sword", "blade": "Blade", "spear": "Spear", "glavie": "Glaive", "bow": "Bow", 
	"eu_sword": "One-handed sword", "eu_tsword": "Two-handed sword", "eu_axe": "Dual axe", "eu_dagger": "Dagger", 
	"eu_crossbow": "Crossbow", "eu_staff": "Cleric rod", "eu_darkstaff": "Warlock rod", "eu_tstaff": "Wizard staff", "eu_harp": "Harp"}
const NA_ICON: = "act_attack"

var root: Node = null
var k: = 2.0
var mode: = "mastery"
var sel_m: = ""
var sel_g: = ""
var bar_sel: = 0
const WSET_H: = 46.0
const WSET: = ["weapon", "shield"]
var me: = {"level": 1, "race": "chinese", "sp": 0, "sp_exp": 0, "sp_next": 400, "levels": {}, "known": {}, "glv": {}}
var equip: = {}
var sent_log: Array = []

var panel: Control
var tree_view: Control
var side_view: Control
var pick_view: Control
var ghost: Control
var bot_view: Control = null

var _seeded: = false
var _css: = Vector2(820, 360)
var _pad: = Rect2(4, 4, 4, 4)
var _hdr_h: = 39.6
var _r: = {}
var _modes_r: Array = []
var _tabs: Array = []
var _tab_lbl: Array = []
var _bar_r: = {}
var _cells: Array = []
var _rows: Array = []
var _occ: = {}
var _max_row: = 0
var _cs: = 44.0
var _colw: = 54.0
var _tree_w: = 400.0
var _tscroll: = 0.0
var _dscroll: = 0.0
var _pscroll: = 0.0
var _vel: = 0.0
var _vel_on: = ""
var _press: = {}
var _drag: = {}
var _down: = ""
var _learn_pending: = {}
var _dl: Array = []
var _dl_h: = 0.0
var _act: = {}
var _pick: = {}
var _pick_ops: Array = []
var _pick_h: = 0.0
var _tex: = {}
var _sb: = {}
var _unit_pts: = PackedVector2Array()
var _unit_uv: = PackedVector2Array()
var _font_i: Font = null

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	for i in 32:
		var a: = TAU * i / 32.0
		_unit_pts.append(Vector2(cos(a), sin(a)))
		_unit_uv.append(Vector2(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
	panel = Control.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.draw.connect(_draw_panel)
	panel.gui_input.connect(_panel_input)
	add_child(panel)
	tree_view = Control.new()
	tree_view.clip_contents = true
	tree_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(tree_view)
	side_view = Control.new()
	side_view.clip_contents = true
	side_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(side_view)
	pick_view = Control.new()
	pick_view.clip_contents = true
	pick_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pick_view.draw.connect(_draw_pick_body)
	pick_view.visible = false
	panel.add_child(pick_view)
	p68_orig = load("res://scripts/ui/skill_window_orig.gd").new()
	p68_orig.host = self
	p68_orig.visible = false
	add_child(p68_orig)
	p83_sb = load("res://scripts/ui/skill_bar_orig.gd").new()
	p83_sb.host = self
	p83_sb.visible = false
	add_child(p83_sb)
	ghost = Control.new()
	ghost.set_anchors_preset(Control.PRESET_FULL_RECT)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.draw.connect(_draw_ghost)
	add_child(ghost)
	set_process(false)
	get_viewport().size_changed.connect(_relayout)


func open(_arg = null) -> void :
	_seed()
	mode = "mastery"
	p83_bar_on = false
	sel_m = _main_mastery()
	visible = true
	if root != null and root.get("_toast_lbl") != null:
		root.move_child(root._toast_lbl, -1)
	_relayout()

func close() -> void :
	if not visible:
		return
	_cancel_drag()
	_press = {}
	_pick = {}
	_vel = 0.0
	if bot_view != null:
		bot_view.reset()
	visible = false
	set_process(false)
	if root != null and root.has_method("p85_hide_hud_top"):
		root.p85_hide_hud_top(false)
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible and p68_orig != null and p68_orig._has_point(_pos)

func hides_hud() -> Array:
	return []


func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	var ch: = false
	match t:
		"zone.init":
			var s = d.get("self")
			if s is Dictionary:
				_seed_from(s)
				ch = true
		"skills.update":
			if d.get("known") is Array:
				_set_known(d.known)
			if d.get("sp") != null:
				me.sp = int(d.sp)
			_learn_pending.clear()
			ch = true
		"mastery.update":
			me.levels[str(d.get("masteryId", ""))] = int(d.get("level", 0))
			if d.get("sp") != null:
				me.sp = int(d.sp)
			ch = true
		"progress.update":
			for kk in [["sp", "sp"], ["spExp", "sp_exp"], ["spExpToNext", "sp_next"]]:
				if d.get(kk[0]) != null:
					me[kk[1]] = int(d[kk[0]])
			ch = true
		"progress.levelUp":
			if d.get("level") != null:
				me.level = int(d.level)
				ch = true
		"inv.update":
			if d.get("equip") is Dictionary:
				equip = d.equip
				ch = true
		"err":
			if not _learn_pending.is_empty():
				_learn_pending.clear()
				ch = true
	if ch and visible:
		if t == "zone.init":
			if sel_m == "" or str(Data.mastery(sel_m).get("race", "")) != str(me.race):
				sel_m = _main_mastery()
				sel_g = ""
			_relayout()
		else:
			_refresh()


func _seed() -> void :
	if _seeded:
		return
	var main = root.get("main") if root != null else null
	if main != null and main.get("self_info") is Dictionary and not (main.self_info as Dictionary).is_empty():
		_seed_from(main.self_info)

func _seed_from(s: Dictionary) -> void :
	_seeded = true
	me.level = int(s.get("level", me.level))
	if s.get("race") != null:
		me.race = str(s.race)
	me.sp = int(s.get("sp", me.sp))
	me.sp_exp = int(s.get("spExp", me.sp_exp))
	me.sp_next = int(s.get("spExpToNext", me.sp_next)) if s.get("spExpToNext") != null else me.sp_next
	var lv: = {}
	for m in s.get("masteries", []):
		if m is Dictionary:
			lv[str(m.get("masteryId", ""))] = int(m.get("level", 0))
	me.levels = lv
	_set_known(s.get("knownSkills", []))
	var inv = s.get("inventory")
	if inv is Dictionary and inv.get("equip") is Dictionary:
		equip = inv.equip


func _main_mastery() -> String:
	var best: = Data.first_mastery(str(me.race))
	var bl: = int(me.levels.get(best, 0))
	for g in Data.tabs(str(me.race)):
		for mid in g[1]:
			if int(me.levels.get(str(mid), 0)) > bl:
				best = str(mid)
				bl = int(me.levels[str(mid)])
	return best

func _set_known(list) -> void :
	var kn: = {}
	for id in list:
		kn[str(id.get("id", "")) if id is Dictionary else str(id)] = true
	me.known = kn
	me.glv = Data.glv_of(kn)


func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	_css = vs / k
	var ins: = UiTheme.p_ins_span(get_viewport(), 0.0, _css.y)
	_pad = Rect2(maxf(4.0, ins.position.x), maxf(4.0, ins.position.y), maxf(4.0, ins.size.x), maxf(4.0, ins.size.y))
	panel.position = Vector2.ZERO
	panel.size = vs
	_hdr_h = clampf(_css.y * 0.11, 36.0, 44.0)
	var x0: = _pad.position.x
	var x1: = _css.x - _pad.size.x
	var y0: = _pad.position.y
	var y1: = _css.y - _pad.size.y
	var w: = x1 - x0
	_r.hdr = Rect2(x0, y0, w, _hdr_h)
	_r.close = Rect2(x1 - 8.0 - 36.0, y0 + (_hdr_h - 36.0) * 0.5, 36.0, 36.0)

	_modes_r.clear()
	var mx: float = _r.close.position.x - 14.0 + 8.0
	var mh: = _hdr_h - 6.0
	for i in range(MODES.size() - 1, -1, -1):
		var lbl: String = MODES[i][1].to_upper()
		var bw: = _tw_sp(lbl, 11.5, 700, 1.38) + 24.0
		mx -= bw
		_modes_r.push_front([Rect2(mx, y0 + 3.0, bw, mh), MODES[i][0]])
		mx -= 4.0

	var L: = maxf(52.0, _css.x * 0.1)
	var R: = maxf(clampf(_css.x * 0.26, 150.0, 196.0), _css.x * 0.29)
	if w - L - R < 260.0:
		R = maxf(clampf(_css.x * 0.26, 150.0, 196.0), w - L - 260.0)
	var by: = y0 + _hdr_h
	var bh: = y1 - by
	_r.tabs = Rect2(x0, by, L, bh)
	_r.side = Rect2(x1 - R, by, R, bh)
	var cx: = x0 + L
	var cw: = w - L - R
	_r.head = Rect2(cx, by, cw, 38.0)
	_r.tree = Rect2(cx, by + 38.0, cw, bh - 38.0)
	_r.side_title = Rect2(_r.side.position.x + 1.0, by, R - 1.0, 27.0)
	_r.act = Rect2(_r.side.position.x + 1.0, y1 - 54.0, R - 1.0, 54.0)
	_r.act_btn = Rect2(_r.act.position.x + 12.0, _r.act.position.y + 8.0, _r.act.size.x - 24.0, 38.0)
	_r.side_body = Rect2(_r.side.position.x + 1.0, by + 27.0, R - 1.0, _r.act.position.y - by - 27.0)
	_r.body = Rect2(x0, by, w, bh)

	_layout_tabs()

	_tree_w = cw
	_cs = clampf(floor((_tree_w - 6.0 * 2.0 - 4.0 * (ROW_SLOTS - 1)) / ROW_SLOTS), 28.0, 44.0)
	_colw = (_tree_w - 16.0 - 12.0 - 4.0 * (ROW_SLOTS - 1)) / ROW_SLOTS
	tree_view.position = _r.tree.position * k
	tree_view.size = _r.tree.size * k
	side_view.position = _r.side_body.position * k
	side_view.size = _r.side_body.size * k
	_layout_bar()
	_refresh()
	p68_sync()

func _layout_tabs() -> void :
	_tabs.clear()
	_tab_lbl.clear()
	var groups: = Data.tabs(str(me.race))
	var n: = 0
	for g in groups:
		n += (g[1] as Array).size()
	var r: Rect2 = _r.tabs
	var lab_h: = 14.0
	var avail: = r.size.y - 8.0 - 10.0 - groups.size() * lab_h - (n - groups.size()) * 5.0 - (groups.size() - 1) * 7.0
	var th: = clampf(floor(avail / maxf(1.0, n)), 30.0, 46.0)
	var y: = r.position.y + 8.0
	for g in groups:
		_tab_lbl.append([Vector2(r.position.x + 10.0, y + 10.0), str(g[0]).to_upper()])
		y += lab_h
		for mid in g[1]:
			_tabs.append([Rect2(r.position.x + 6.0, y, r.size.x - 12.0, th), str(mid)])
			y += th + 5.0
		y += 7.0 - 5.0

func _layout_bar() -> void :
	var b: Rect2 = _r.body
	var sw: = clampf(b.size.x * 0.26, 170.0, 240.0)
	_bar_r.styles = Rect2(b.position.x, b.position.y, sw, b.size.y)
	_bar_r.ed = Rect2(b.position.x + sw, b.position.y, b.size.x - sw, b.size.y)
	var cards: Array = []
	for i in 4:
		cards.append(Rect2(b.position.x + 8.0, b.position.y + 8.0 + i * 58.0, sw - 16.0, 52.0))
	_bar_r.cards = cards
	var ex: float = _bar_r.ed.position.x + 12.0
	var ew: float = _bar_r.ed.size.x - 24.0
	var ey: float = _bar_r.ed.position.y + 8.0
	_bar_r.ed_head = Rect2(ex, ey, ew, 30.0)
	_bar_r.use = Rect2(ex + ew - 132.0, ey, 132.0, 30.0)
	_bar_r.sec = Vector2(ex, ey + 30.0 + 14.0)
	var gy: = ey + 30.0 + 26.0
	var tw: = (ew - 4.0 * 6.0) / 5.0
	var th: = clampf((b.end.y - gy - 44.0 - 6.0 - WSET_H - 30.0) / 2.0, 50.0, 74.0)
	var tiles: Array = []
	for i in 10:
		tiles.append(Rect2(ex + (i % 5) * (tw + 6.0), gy + (i / 5) * (th + 6.0), tw, th))
	_bar_r.tiles = tiles

	var wy: = gy + 2.0 * th + 6.0 + 22.0
	_bar_r.wsec = Vector2(ex, wy)
	var ww: = tw * 2.0 + 6.0
	_bar_r.wtiles = [Rect2(ex, wy + 10.0, ww, WSET_H), Rect2(ex + ww + 6.0, wy + 10.0, ww, WSET_H)]
	_bar_r.hint = Vector2(ex, wy + 10.0 + WSET_H + 18.0)

	var pw: = minf(640.0, b.size.x - 20.0)
	var ph: = b.size.y - 20.0
	_bar_r.pick = Rect2(b.position.x + (b.size.x - pw) * 0.5, b.position.y + 10.0, pw, ph)
	_bar_r.pick_head = Rect2(_bar_r.pick.position.x, _bar_r.pick.position.y, pw, 48.0)
	_bar_r.pick_x = Rect2(_bar_r.pick.end.x - 8.0 - 32.0, _bar_r.pick.position.y + 8.0, 32.0, 32.0)
	_bar_r.pick_rm = Rect2(_bar_r.pick_x.position.x - 8.0 - 150.0, _bar_r.pick.position.y + 9.0, 150.0, 30.0)
	_bar_r.pick_body = Rect2(_bar_r.pick.position.x + 1.0, _bar_r.pick.position.y + 49.0, pw - 2.0, ph - 50.0)
	pick_view.position = _bar_r.pick_body.position * k
	pick_view.size = _bar_r.pick_body.size * k


func _refresh() -> void :
	if not visible:
		return
	_rebuild()
	if not _pick.is_empty():
		_build_pick()
	tree_view.visible = mode == "mastery"
	side_view.visible = mode == "mastery"
	pick_view.visible = mode == "bar" and not _pick.is_empty()
	_sync_bot()
	panel.queue_redraw()
	tree_view.queue_redraw()
	side_view.queue_redraw()
	pick_view.queue_redraw()
	ghost.queue_redraw()
	if p68_orig != null:
		p68_orig.queue_redraw()

func _rebuild() -> void :
	_cells.clear()
	_rows.clear()
	_occ.clear()
	_max_row = 0
	var ml: = int(me.levels.get(sel_m, 0))
	for c in Data.cells(sel_m):
		var z: = Data.zxt(c, me)
		var h: Dictionary = c.lv[0]
		var nxt = z.next
		var gated: = bool(h.get("gat", false))
		var dis: = bool(h.get("dis", false))
		var locked: bool = int(z.level) == 0 and nxt != null and ml < int(nxt.rm)
		var x: bool = not dis and not gated and nxt != null and ml >= int(nxt.rm)
		var s: = Data.learn_check(nxt, sel_m, me) if x else {}
		_cells.append({"c": c, "z": z, "x": x, "ok": bool(s.get("ok", false)), "code": str(s.get("code", "")), 
			"dim": locked or gated or dis, "maxed": int(z.level) >= int(z.max), "known": int(z.level) > 0 and not bool(c.get("pas", false))})
		_occ["%d:%d" % [int(c.row), int(c.col)]] = true
		if not _rows.has(int(c.row)):
			_rows.append(int(c.row))
		_max_row = maxi(_max_row, int(c.row))
	_rows.sort()
	_tscroll = clampf(_tscroll, 0.0, _tree_max())

func _cell_vm(gid: String) -> Dictionary:
	for v in _cells:
		if str(v.c.g) == gid:
			return v
	return {}



func _tree_content_h() -> float:
	if _max_row <= 0:
		return 0.0
	return 10.0 + 8.0 + _max_row * (_cs + 22.0) + (_max_row - 1) * 12.0 + 36.0 + 40.0

func _tree_max() -> float:
	return maxf(0.0, _tree_content_h() - _r.get("tree", Rect2()).size.y)

func _side_max() -> float:
	return maxf(0.0, _dl_h - _r.get("side_body", Rect2()).size.y)

func _pick_max() -> float:
	return maxf(0.0, _pick_h - _bar_r.get("pick_body", Rect2()).size.y)

func _local(pos: Vector2) -> Vector2:
	return pos / k

func _hit(pos: Vector2) -> Dictionary:
	var p: = _local(pos)
	if _r.close.grow(4.0).has_point(p):
		return {"kind": "close"}
	for m in _modes_r:
		if (m[0] as Rect2).has_point(p):
			return {"kind": "mode", "id": m[1]}
	if mode == "bot":
		return {"kind": "panel"}
	if mode == "bar":
		return _hit_bar(p)
	return {"kind": "panel"}


func _hit_bar(p: Vector2) -> Dictionary:
	if not _pick.is_empty():
		if _bar_r.pick_x.grow(4.0).has_point(p):
			return {"kind": "pick_x"}
		if bool(_pick.get("filled", false)) and _bar_r.pick_rm.has_point(p):
			return {"kind": "pick_rm"}
		if _bar_r.pick_body.has_point(p):
			var q: Vector2 = p - _bar_r.pick_body.position + Vector2(0, _pscroll)
			for op in _pick_ops:
				if op[0] == "tile" and (op[1] as Rect2).has_point(q):
					return {"kind": "pick_skill", "id": op[2]}
			return {"kind": "pick_body"}
		if _bar_r.pick.has_point(p):
			return {"kind": "panel"}
		return {"kind": "pick_out"}
	for i in 4:
		if (_bar_r.cards[i] as Rect2).has_point(p):
			return {"kind": "style", "i": i}
	if _bar_r.use.has_point(p) and bar_sel != _hud_page():
		return {"kind": "use"}
	for i in 10:
		if (_bar_r.tiles[i] as Rect2).has_point(p):
			return {"kind": "bar_slot", "i": i}
	for j in 2:
		if (_bar_r.wtiles[j] as Rect2).has_point(p):
			return {"kind": "wset", "i": j}
	return {"kind": "panel"}


func _sbox(fill: Color, border: Color, radius: float, bw: float) -> StyleBoxFlat:
	var key: = "%s|%s|%d|%d" % [fill.to_html(), border.to_html(), int(radius * 10), int(bw * 10)]
	if _sb.has(key):
		return _sb[key]
	var sb: = StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(int(round(radius)))
	sb.corner_detail = 6
	sb.anti_aliasing = true
	if bw > 0.0:
		sb.border_color = border
		sb.set_border_width_all(maxi(1, int(round(bw))))
	_sb[key] = sb
	return sb

func _box(ci: CanvasItem, r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0), bw: = 0.5) -> void :
	_sbox(fill, border, radius * k, (maxf(1.0, bw * k) if border.a > 0.0 else 0.0)).draw(ci.get_canvas_item(), Rect2(r.position * k, r.size * k))

func _txt(ci: CanvasItem, pos: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(ci, pos * k, s, size * k, col, weight, align, width * k if width > 0.0 else -1.0)

func _tw(s: String, size: float, weight: = 400) -> float:
	return UiTheme.text_w(s, size * k, weight) / k


func _tw_sp(s: String, size: float, weight: int, em: float) -> float:
	return _tw(s, size, weight) + s.length() * size * em * 0.1

func _txt_sp(ci: CanvasItem, pos: Vector2, s: String, size: float, col: Color, weight: int, em: float) -> float:
	var x: = pos.x
	for ch in s:
		UiTheme.text(ci, Vector2(x, pos.y) * k, ch, size * k, col, weight)
		x += _tw(ch, size, weight) + size * em * 0.1
	return x - pos.x

func _italic() -> Font:
	if _font_i == null:
		var f: = SystemFont.new()
		f.font_names = PackedStringArray(["Roboto", "Arial", "sans-serif"])
		f.font_italic = true
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_font_i = f
	return _font_i

func _icon(name: String) -> Texture2D:
	if name == "":
		return null
	if _tex.has(name):
		return _tex[name]
	var t: Texture2D = load("res://scripts/ui/hd_ui.gd").icon(name)
	_tex[name] = t
	return t


func _circle_icon(ci: CanvasItem, c: Vector2, r: float, tex: Texture2D, mod: = Color.WHITE) -> void :
	if tex == null:
		return
	ci.draw_set_transform(c * k, 0.0, Vector2(r, r) * k)
	ci.draw_colored_polygon(_unit_pts, mod, _unit_uv, tex)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _circle(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void :
	ci.draw_circle(c * k, r * k, col, true, -1.0, true)

func _ring(ci: CanvasItem, c: Vector2, r: float, col: Color, w: float) -> void :
	ci.draw_arc(c * k, (r - w * 0.5) * k, 0.0, TAU, 48, col, maxf(1.0, w * k), true)

func _arrow_badge(ci: CanvasItem, c: Vector2) -> void :

	_circle(ci, c, 7.5, Color(0, 0, 0, 0.55))
	_circle(ci, c, 6.5, ARROW_GREEN)
	var f: = 10.0 / 12.0
	var o: = c - Vector2(6, 6) * f
	var pts: = PackedVector2Array()
	for p in [Vector2(6, 2.2), Vector2(10, 7), Vector2(7.4, 7), Vector2(7.4, 9.8), Vector2(4.6, 9.8), Vector2(4.6, 7), Vector2(2, 7)]:
		pts.append((o + p * f) * k)
	ci.draw_colored_polygon(pts, Color.WHITE)


func _button(ci: CanvasItem, r: Rect2, label: String, id: String, primary: bool, disabled: bool, size: = 12.0) -> void :
	var down: = _down == id and not disabled
	var fill: = Color(0.12, 0.125, 0.14) if not down else Color(0.22, 0.225, 0.24)
	var border: = Color(1, 1, 1, 0.55)
	var tcol: = UiTheme.TEXT
	if primary:
		fill = Color(0.88, 0.885, 0.9) if not down else Color(1, 1, 1)
		border = Color(1, 1, 1, 0.95)
		tcol = Color(0.06, 0.065, 0.075)
	if disabled:
		fill.a *= 0.4
		border.a *= 0.35
		tcol = UiTheme.TEXT_OFF
	_box(ci, r, 4.0, fill, border, 1.0 if primary else 0.75)
	_txt(ci, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + size * 0.36), label, size, tcol, 800 if primary else 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw_panel() -> void :
	var ci: = panel
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(ci, Rect2(Vector2.ZERO, panel.size), k):
		ci.draw_rect(Rect2(Vector2.ZERO, panel.size), Color(0.031, 0.039, 0.055, 0.97))
	_draw_header(ci)
	if mode == "bot":
		return
	if mode == "bar":
		_draw_bar(ci)


func _draw_header(ci: CanvasItem) -> void :
	var h: Rect2 = _r.hdr
	ci.draw_rect(Rect2(Vector2.ZERO, Vector2(panel.size.x, h.end.y * k)), Color(0.055, 0.058, 0.066, 0.94))
	ci.draw_rect(Rect2(Vector2(0, h.end.y * k - maxf(1.0, k * 0.5)), Vector2(panel.size.x, maxf(1.0, k * 0.5))), Color(1, 1, 1, 0.3))
	var base: = h.position.y + h.size.y * 0.5 + 14.0 * 0.36
	var x: = h.position.x + 10.0
	var t1: = Data.t_("ui.skill.title") + " — "
	_txt(ci, Vector2(x, base), t1, 14.0, UiTheme.TEXT, 700)
	x += _tw(t1, 14.0, 700)
	_txt(ci, Vector2(x, base), Data.t_("ui.skill.sp_amount", {"sp": int(me.sp)}), 14.0, Color.WHITE, 800)
	for m in _modes_r:
		var on: bool = m[1] == mode
		var r: Rect2 = m[0]
		var down: = _down == "mode:" + str(m[1])
		_box(ci, r, 3.0, Color(0.2, 0.205, 0.22, 0.95) if on or down else Color(0.07, 0.074, 0.084, 0.9), Color(1, 1, 1, 0.9) if on else Color(1, 1, 1, 0.25), 1.0 if on else 0.75)
		var lbl: String = MODE_LABEL.get(str(m[1]), "")
		_txt_sp(ci, Vector2(r.get_center().x - _tw_sp(lbl, 11.5, 700, 1.2) * 0.5, r.get_center().y + 11.5 * 0.36), lbl, 11.5, Color.WHITE if on else UiTheme.TEXT_DIM, 700, 1.2)
	var cr: Rect2 = _r.close
	_box(ci, cr, 4.0, Color(0.2, 0.2, 0.22, 0.95) if _down == "close" else Color(0.1, 0.102, 0.11, 0.95), Color(1, 1, 1, 0.3))
	_txt(ci, Vector2(cr.position.x, cr.position.y + cr.size.y * 0.5 + 15.0 * 0.36), "✕", 15.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)

func _draw_tab(ci: CanvasItem, r: Rect2, mid: String) -> void :
	var on: = mid == sel_m
	var m: = Data.mastery(mid)
	_box(ci, r, 8.0, Color(0.18, 0.185, 0.2, 0.92) if on else Color(0.07, 0.073, 0.08, 0.75), Color(1, 1, 1, 0.95) if on else Color(1, 1, 1, 0.22), 1.5 if on else 1.0)
	var isz: = clampf(r.size.y - 8.0, 20.0, 28.0)
	var ic: = Vector2(r.position.x + 5.0 + isz * 0.5, r.get_center().y)
	_circle(ci, ic, isz * 0.5 + 0.5, Color(0.05, 0.05, 0.055))
	_circle_icon(ci, ic, isz * 0.5, _icon(str(m.get("icon", ""))))
	_ring(ci, ic, isz * 0.5 + 0.75, Color(1, 1, 1, 0.45), 1.5)
	var tx: = r.position.x + 5.0 + isz + 5.0
	var tw: = r.end.x - 3.0 - tx
	var nm: = str(m.get("name", mid))
	var ns: = 9.5
	while ns > 7.0 and _tw(nm, ns, 700) > tw:
		ns -= 0.5
	var cy: = r.get_center().y
	_txt(ci, Vector2(tx, cy - 1.5), nm, ns, Color.WHITE if on else UiTheme.TEXT, 700)
	_txt(ci, Vector2(tx, cy + 10.0), Data.t_("ui.common.level_short", {"level": int(me.levels.get(mid, 0))}), 10.0, Color.WHITE if on else UiTheme.TEXT_DIM, 800)
	if Data.raise_check(mid, me).ok:
		_arrow_badge(ci, ic + Vector2(isz * 0.5 - 2.0, - isz * 0.5 + 2.0))

func _draw_head(ci: CanvasItem, hr: Rect2) -> void :
	var m: = Data.mastery(sel_m)
	var h: = int(me.levels.get(sel_m, 0))
	var base: = hr.position.y + hr.size.y * 0.5 + 13.0 * 0.36
	var x: = hr.position.x + 10.0
	var nm: = str(m.get("name", sel_m))
	_txt(ci, Vector2(x, base), nm, 13.0, Color.WHITE, 700)
	x += _tw(nm, 13.0, 700) + 6.0
	_txt(ci, Vector2(x, base), Data.t_("ui.common.level_short", {"level": h}), 11.0, UiTheme.TEXT_DIM, 400)
	x += _tw(Data.t_("ui.common.level_short", {"level": h}), 11.0) + 14.0

	var v: = Data.cost_to(h + 1)
	var label: = Data.t_("ui.skill.max_button") if v < 0 else Data.t_("ui.skill.raise", {"sp": v})
	var bw: = _tw(label, 12.0, 700) + 26.0
	var br: = Rect2(hr.end.x - 10.0 - bw, hr.position.y + 5.0, bw, 28.0)
	_r.raise_btn = br
	var y: = Data.raise_check(sel_m, me)
	_button(ci, br, label, "raise", false, v < 0 or not bool(y.ok))

	var sum: = Data.mastery_sum(me)
	var cap: = Data.p47_total_cap(me)
	var caps: = Data.t_("ui.skill.caps", {"sum": sum, "cap": cap, "exp": int(me.sp_exp), "next": int(me.sp_next)})
	var room: = br.position.x - 10.0 - x
	if _tw(caps, 10.0) > room:
		caps = caps.split(" · ")[0]
	if _tw(caps, 10.0) <= room:
		_txt(ci, Vector2(br.position.x - 10.0 - _tw(caps, 10.0), base - 1.0), caps, 10.0, BAD_RED if sum >= cap else UiTheme.TEXT_DIM, 400)







func _sec(y: float, title: String, cw: float, x0: float) -> float:
	y += 10.0
	var w: = _txt_w_sp(title, 10.0, 700, 1.4)
	_dl.append(["ts", Vector2(x0, y + 9.0), title, 10.0, UiTheme.TEXT_DIM, 700, 1.4])
	_dl.append(["line", y + 5.5, x0 + w + 6.0, x0 + cw])
	return y + 10.0 + 5.0

func _txt_w_sp(s: String, size: float, weight: int, em: float) -> float:
	return _tw_sp(s, size, weight, em)


func _wrap(s: String, size: float, w: float, weight: = 400) -> PackedStringArray:
	var out: = PackedStringArray()
	for para in s.split("\n"):
		var cur: = ""
		for word in para.split(" "):
			var t: = word if cur == "" else cur + " " + word
			if cur != "" and _tw(t, size, weight) > w:
				out.append(cur)
				cur = word
			else:
				cur = t
		out.append(cur)
	return out






func _hud_page() -> int:
	var main = root.get("main") if root != null else null
	if main != null and main.get("hud") != null:
		return int(main.hud.page)
	return 0

func _hotbar_pages() -> Array:
	var main = root.get("main") if root != null else null
	var hb = main.get("hotbar") if main != null else null
	if hb is Dictionary and hb.get("pages") is Array:
		return hb.pages
	return []

func _slot_entry(page: int, i: int):
	var pages: = _hotbar_pages()
	if page < pages.size() and pages[page] is Array and i < (pages[page] as Array).size():
		return pages[page][i]
	return null

func _style_name(i: int) -> String:
	var mac = root.get("macro") if root != null else null
	var cfg = mac.get("lo_cfg") if mac != null else null
	if cfg is Dictionary and cfg.get("styles") is Array and i < (cfg.styles as Array).size() and cfg.styles[i] is Dictionary:
		var n: = str(cfg.styles[i].get("name", ""))
		if n != "":
			return n
	return "Style %d" % (i + 1)

func _entry_view(it) -> Array:
	if not (it is Dictionary):
		return [null, "", "empty"]
	match str(it.get("kind", "")):
		"skill":
			var g: = Data.group(str(it.get("groupId", "")))
			return [_icon(str(g[1]) if not g.is_empty() else ""), str(g[0]) if not g.is_empty() else str(it.get("groupId", "")), "skill"]
		"action":
			if str(it.get("actionId", "")) == "attack":
				return [_icon(NA_ICON), "Normal Attack", "skill"]
			return [null, "Action", "other"]
		"item":
			var iid: = str(it.get("itemDefId", ""))
			return [Db.icon_tex(iid) if iid != "" else null, str(Db.def(iid).get("name", "Item")) if iid != "" else "Item", "item"]
	return [null, "Action", "other"]

func _draw_bar(ci: CanvasItem) -> void :
	var cur: = _hud_page()
	var sr: Rect2 = _bar_r.styles
	ci.draw_rect(Rect2(Vector2(sr.end.x * k - maxf(1.0, k * 0.5), sr.position.y * k), Vector2(maxf(1.0, k * 0.5), sr.size.y * k)), UiTheme.LINE_SOFT)
	for i in 4:
		var r: Rect2 = _bar_r.cards[i]
		var sel: = i == bar_sel
		_box(ci, r, 4.0, Color(0.16, 0.165, 0.18, 0.95) if sel else Color(0.08, 0.083, 0.092, 0.9), Color(1, 1, 1, 0.9) if sel else Color(1, 1, 1, 0.22), 1.0 if sel else 0.75)
		var lab: = "STYLE %d%s" % [i + 1, " · ACTIVE" if i == cur else ""]
		_txt_sp(ci, r.position + Vector2(9.0, 7.0 + 10.5 * 0.85), lab, 10.5, ACTIVE_GREEN if i == cur else UiTheme.TEXT_DIM, 700, 1.4)
		_txt(ci, r.position + Vector2(9.0, 7.0 + 12.0 + 3.0 + 12.5 * 0.85), _style_name(i), 12.5, Color.WHITE if sel else UiTheme.TEXT, 600)

		var fk: = "F%d" % (i + 1)
		var kr: = Rect2(r.end.x - 9.0 - 26.0, r.get_center().y - 13.0, 26.0, 26.0)
		_circle(ci, kr.get_center(), 13.0, Color(0.3, 0.3, 0.33, 0.95) if i == cur else Color(0.06, 0.065, 0.08, 0.9))
		_ring(ci, kr.get_center(), 13.0, Color(1, 1, 1, 0.8) if i == cur else Color(1, 1, 1, 0.35), 1.5)
		_txt(ci, Vector2(kr.position.x, kr.get_center().y + 11.0 * 0.36), fk, 11.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, kr.size.x)

	var eh: Rect2 = _bar_r.ed_head
	var st: = "STYLE %d" % (bar_sel + 1)
	var sw: = _txt_sp(ci, Vector2(eh.position.x, eh.get_center().y + 13.0 * 0.36), st, 13.0, Color.WHITE, 700, 1.4)
	var nm: = _style_name(bar_sel)
	var nr: = Rect2(eh.position.x + sw + 10.0, eh.get_center().y - 13.0, _tw(nm, 12.0, 600) + 16.0, 26.0)
	_box(ci, nr, 3.0, Color(0.07, 0.073, 0.082), Color(1, 1, 1, 0.25))
	_txt(ci, Vector2(nr.position.x + 8.0, nr.get_center().y + 12.0 * 0.36), nm, 12.0, UiTheme.TEXT, 600)
	if bar_sel == cur:
		var on: = "On the HUD"
		_txt(ci, Vector2(eh.end.x - _tw(on, 11.0, 600), eh.get_center().y + 11.0 * 0.36), on, 11.0, ACTIVE_GREEN, 600)
	else:
		_button(ci, _bar_r.use, "USE THIS STYLE", "use", true, false, 11.5)
	var sec: = "SKILLS · MANUAL (YOU PRESS THEM ON THE HUD)"
	var secw: = _txt_sp(ci, _bar_r.sec, sec, 10.5, UiTheme.TEXT_DIM, 700, 1.6)
	ci.draw_line(Vector2(_bar_r.sec.x + secw + 6.0, _bar_r.sec.y - 4.0) * k, Vector2(eh.end.x, _bar_r.sec.y - 4.0) * k, Color(1, 1, 1, 0.25), maxf(1.0, k * 0.5))
	for i in 10:
		var r: Rect2 = _bar_r.tiles[i]
		var it = _slot_entry(bar_sel, i)
		var ev: = _entry_view(it)
		var down: = _down == "bar_slot:%d" % i
		var hidden: = i >= HUD_SLOTS
		if ev[2] == "empty":
			_box(ci, r, 4.0, Color(0.16, 0.165, 0.18, 0.9) if down else Color(0.05, 0.053, 0.06, 0.8), Color(1, 1, 1, 0.3), 0.75)
			_dash_rect(ci, r)
			_txt(ci, Vector2(r.position.x, r.get_center().y + 18.0 * 0.36), "+", 18.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		else:
			_box(ci, r, 4.0, Color(0.16, 0.165, 0.18, 0.95) if down else Color(0.085, 0.088, 0.098, 0.95), Color(1, 1, 1, 0.3), 0.75)
			var ic: = Vector2(r.get_center().x, r.position.y + 6.0 + 16.0)
			if ev[0] != null:
				_circle_icon(ci, ic, 16.0, ev[0])
				_ring(ci, ic, 16.5, Color(1, 1, 1, 0.45), 1.0)
			var lines: = _wrap(str(ev[1]), 10.0, r.size.x - 6.0)
			var ly: = r.position.y + 6.0 + 32.0 + 2.0 + 10.0 if ev[0] != null else r.get_center().y - (mini(2, lines.size()) - 1) * 6.0 + 3.5
			for ln in lines.slice(0, 2):
				_txt(ci, Vector2(r.position.x, ly), ln, 10.0, UiTheme.TEXT if ev[2] == "skill" else UiTheme.TEXT_DIM, 500, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
				ly += 11.5
		_txt(ci, r.position + Vector2(4.0, 10.0), str((i + 1) % 10), 8.5, UiTheme.TEXT_OFF, 700)
		if hidden:
			var tag: = "not on HUD"
			var tw: = _tw(tag, 7.5, 700) + 6.0
			var trr: = Rect2(r.end.x - tw - 3.0, r.position.y + 3.0, tw, 11.0)
			_box(ci, trr, 3.0, Color(0, 0, 0, 0.6), Color(1, 1, 1, 0.25), 0.5)
			_txt(ci, Vector2(trr.position.x, trr.position.y + 8.3), tag, 7.5, UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, tw)
	_draw_wset(ci)
	_txt(ci, _bar_r.hint, "The mobile HUD shows slots 1-8 of each style (F1-F4); slots 9 and 10 are kept for the PC bar.", 10.0, UiTheme.TEXT_OFF, 400)
	if not _pick.is_empty():
		_draw_pick_frame(ci)


func _mac():
	return root.get("macro") if root != null else null

func _wset_of(which: String):
	var mac = _mac()
	var st = mac.lo_set_ref("style:%d" % bar_sel) if mac != null and mac.has_method("lo_set_ref") else null
	return st.get(which) if st is Dictionary else null

func _wset_shield_off() -> bool:
	var mac = _mac()
	var wu = _wset_of("weapon")
	return mac != null and wu != null and mac.lo_weapon_type(wu) in mac.TWO_HANDED

func _draw_wset(ci: CanvasItem) -> void :
	var sec: = "WEAPON SET · EQUIPPED WHEN F%d IS SELECTED" % (bar_sel + 1)
	var secw: = _txt_sp(ci, _bar_r.wsec, sec, 10.5, UiTheme.TEXT_DIM, 700, 1.6)
	var eh: Rect2 = _bar_r.ed_head
	ci.draw_line(Vector2(_bar_r.wsec.x + secw + 6.0, _bar_r.wsec.y - 4.0) * k, Vector2(eh.end.x, _bar_r.wsec.y - 4.0) * k, Color(1, 1, 1, 0.25), maxf(1.0, k * 0.5))
	var mac = _mac()
	for j in 2:
		var which: String = WSET[j]
		var r: Rect2 = _bar_r.wtiles[j]
		var off: = j == 1 and _wset_shield_off()
		var down: = _down == "wset:%d" % j
		var uid = _wset_of(which)
		var en = mac.lo_by_uid.get(str(uid)) if mac != null and uid != null else null
		_box(ci, r, 4.0, Color(0.16, 0.165, 0.18, 0.95) if down else Color(0.06, 0.063, 0.07, 0.9), Color(1, 1, 1, 0.12 if off else 0.3), 0.75)
		var ic: = Vector2(r.position.x + 8.0 + 15.0, r.get_center().y)
		var title: = "Weapon" if j == 0 else "Shield"
		var sub: = ""
		if uid == null:
			_ring(ci, ic, 15.0, Color(1, 1, 1, 0.25), 1.0)
			_txt(ci, Vector2(ic.x - 15.0, ic.y + 16.0 * 0.36), "+", 16.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, 30.0)
			sub = "Two-handed weapon" if off else ("Keep the current weapon" if j == 0 else "Keep the current shield")
		elif en == null:
			_ring(ci, ic, 15.0, Color(1, 0.45, 0.4, 0.8), 1.0)
			sub = "Not in the bag"
		else:
			var tex = Db.icon_tex(str(en.stack.itemId))
			if tex != null:
				_circle_icon(ci, ic, 15.0, tex)
			_ring(ci, ic, 15.5, Color(1, 1, 1, 0.45), 1.0)
			var d: = Db.def(str(en.stack.itemId))
			var pl: = int(en.stack.get("plus", 0)) if en.stack.get("plus") != null else 0
			title = str(d.get("name", en.stack.itemId)) + ((" +%d" % pl) if pl > 0 else "")
			sub = "Weapon" if j == 0 else "Shield"
		var tx: = ic.x + 15.0 + 8.0
		var tw: = r.end.x - tx - 6.0
		_txt(ci, Vector2(tx, r.get_center().y - 2.0), _fit(title, 11.5, tw), 11.5, UiTheme.TEXT_OFF if off else Color.WHITE, 600)
		_txt(ci, Vector2(tx, r.get_center().y + 12.0), _fit(sub, 9.5, tw), 9.5, UiTheme.TEXT_OFF if off else UiTheme.TEXT_DIM, 400)

func _fit(t: String, size: float, w: float) -> String:
	if _tw(t, size, 600) <= w:
		return t
	while t.length() > 1 and _tw(t + "…", size, 600) > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"

func _dash_rect(ci: CanvasItem, r: Rect2) -> void :
	var col: = Color(1, 1, 1, 0.28)
	var w: = maxf(1.0, k * 0.75)
	var step: = 5.0
	var x: = r.position.x + 4.0
	while x < r.end.x - 4.0:
		var x2: = minf(x + 3.0, r.end.x - 4.0)
		ci.draw_line(Vector2(x, r.position.y + 0.5) * k, Vector2(x2, r.position.y + 0.5) * k, col, w)
		ci.draw_line(Vector2(x, r.end.y - 0.5) * k, Vector2(x2, r.end.y - 0.5) * k, col, w)
		x += step
	var y: = r.position.y + 4.0
	while y < r.end.y - 4.0:
		var y2: = minf(y + 3.0, r.end.y - 4.0)
		ci.draw_line(Vector2(r.position.x + 0.5, y) * k, Vector2(r.position.x + 0.5, y2) * k, col, w)
		ci.draw_line(Vector2(r.end.x - 0.5, y) * k, Vector2(r.end.x - 0.5, y2) * k, col, w)
		y += step


func _build_pick() -> void :
	_pick_ops.clear()
	var W: float = _bar_r.pick_body.size.x
	var y: = 8.0
	var x0: = 8.0
	var cw: = W - 16.0
	if _pick.has("wset"):
		_build_wpick(x0, y, cw)
		return
	_pick_ops.append(["h", Vector2(x0 + 2.0, y + 10.0), "COMMON · ACTIONS"])
	y += 17.0
	var ncol: = maxi(1, int(floor((cw + 5.0) / (92.0 + 5.0))))
	var tw: = (cw - (ncol - 1) * 5.0) / ncol
	var th: = 74.0
	_pick_ops.append(["tile", Rect2(x0, y, tw, th), "__normal_attack", _icon(NA_ICON), "Normal Attack"])
	y += th + 8.0
	_pick_ops.append(["h", Vector2(x0 + 2.0, y + 10.0), "SKILLS"])
	y += 17.0
	var learned: = _learned()
	if learned.is_empty():
		_pick_ops.append(["hint", Vector2(x0, y + 14.0), "No learned skills for this slot."])
		y += 30.0
	for i in learned.size():
		var r: = Rect2(x0 + (i % ncol) * (tw + 5.0), y + (i / ncol) * (th + 5.0), tw, th)
		_pick_ops.append(["tile", r, learned[i][0], _icon(str(learned[i][2])), str(learned[i][1])])
	y += int(ceil(learned.size() / float(ncol))) * (th + 5.0) + 8.0
	_pick_h = y
	_pscroll = clampf(_pscroll, 0.0, _pick_max())


func _build_wpick(x0: float, y: float, cw: float) -> void :
	var which: String = _pick.wset
	var mac = _mac()
	var rows: Array = []
	if mac != null:
		for uid in mac.lo_by_uid:
			var en = mac.lo_by_uid[uid]
			var d: = Db.def(str(en.stack.itemId))
			if str(d.get("type", "")) == which:
				var pl: = int(en.stack.get("plus", 0)) if en.stack.get("plus") != null else 0
				rows.append([str(uid), Db.icon_tex(str(en.stack.itemId)), str(d.get("name", en.stack.itemId)) + ((" +%d" % pl) if pl > 0 else ""), 
					str(en.ref.c) == "equip"])
	rows.sort_custom( func(a, b): return (0 if a[3] else 1) < (0 if b[3] else 1) or ((a[3] == b[3]) and a[2] < b[2]))
	_pick_ops.append(["h", Vector2(x0 + 2.0, y + 10.0), ("WEAPONS" if which == "weapon" else "SHIELDS") + " · WORN AND IN THE BAG"])
	y += 17.0
	if rows.is_empty():
		_pick_ops.append(["hint", Vector2(x0, y + 14.0), "No %s in the bag." % which])
		y += 30.0
	var ncol: = maxi(1, int(floor((cw + 5.0) / (92.0 + 5.0))))
	var tw: = (cw - (ncol - 1) * 5.0) / ncol
	var th: = 74.0
	for i in rows.size():
		var r: = Rect2(x0 + (i % ncol) * (tw + 5.0), y + (i / ncol) * (th + 5.0), tw, th)
		_pick_ops.append(["tile", r, "uid:" + str(rows[i][0]), rows[i][1], str(rows[i][2]) + (" (worn)" if rows[i][3] else "")])
	y += int(ceil(rows.size() / float(ncol))) * (th + 5.0) + 8.0
	_pick_h = y
	_pscroll = clampf(_pscroll, 0.0, _pick_max())

func _open_wpick(j: int) -> void :
	if j == 1 and _wset_shield_off():
		_toast("A two-handed weapon takes no shield")
		return
	_pick = {"i": -1, "wset": WSET[j], "filled": _wset_of(WSET[j]) != null}
	_pscroll = 0.0
	_build_pick()
	pick_view.visible = true
	pick_view.queue_redraw()
	panel.queue_redraw()


func _learned() -> Array:
	var out: Array = []
	for gid in me.glv:
		var g: = Data.group(str(gid))
		if g.is_empty() or str(g[3]) == "passive":
			continue
		var m: = Data.mastery(str(g[2]))
		if str(m.get("race", "")) != str(me.race):
			continue
		out.append([str(gid), str(g[0]), str(g[1]), str(g[2])])
	out.sort_custom( func(a, b): return (a[3] + a[1]) < (b[3] + b[1]))
	return out

func _draw_pick_frame(ci: CanvasItem) -> void :
	var b: Rect2 = _r.body
	ci.draw_rect(Rect2(b.position * k, b.size * k), Color(0, 0, 0, 0.6))
	var pr: Rect2 = _bar_r.pick
	_box(ci, pr, 4.0, Color(0.075, 0.078, 0.088, 0.99), Color(1, 1, 1, 0.45), 1.0)
	var ph: Rect2 = _bar_r.pick_head
	ci.draw_rect(Rect2(Vector2(ph.position.x, ph.end.y) * k, Vector2(ph.size.x * k, maxf(1.0, k * 0.5))), Color(1, 1, 1, 0.25))
	var ptitle: = "CHOOSE A SKILL OR ACTION"
	if _pick.has("wset"):
		ptitle = "F%d · CHOOSE A %s" % [bar_sel + 1, str(_pick.wset).to_upper()]
	_txt_sp(ci, Vector2(ph.position.x + 12.0, ph.get_center().y + 12.5 * 0.36), ptitle, 12.5, Color.WHITE, 700, 1.2)
	if bool(_pick.get("filled", false)):
		var rr: Rect2 = _bar_r.pick_rm
		var down: = _down == "pick_rm"
		_box(ci, rr, 3.0, Color("#c4503d") if down else Color("#9c3a2b"), Color("#ff8d77"), 1.0)
		_txt(ci, Vector2(rr.position.x, rr.get_center().y + 11.0 * 0.36), "REMOVE FROM SLOT", 11.0, Color.WHITE, 800, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
	var xr: Rect2 = _bar_r.pick_x
	_box(ci, xr, 3.0, Color(0.2, 0.2, 0.22) if _down == "pick_x" else Color(0.07, 0.073, 0.082), Color(1, 1, 1, 0.3))
	_txt(ci, Vector2(xr.position.x, xr.get_center().y + 16.0 * 0.36), "×", 17.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, xr.size.x)

func _draw_pick_body() -> void :
	var ci: = pick_view
	var oy: = - _pscroll
	for op in _pick_ops:
		match op[0]:
			"h":
				_txt_sp(ci, op[1] + Vector2(0, oy), op[2], 10.0, UiTheme.TEXT_DIM, 700, 1.4)
			"hint":
				_txt(ci, op[1] + Vector2(0, oy), op[2], 12.0, UiTheme.TEXT_DIM)
			"tile":
				var r: Rect2 = Rect2(op[1].position + Vector2(0, oy), op[1].size)
				if r.end.y < 0.0 or r.position.y > _bar_r.pick_body.size.y:
					continue
				var down: = _down == "pick_skill:" + str(op[2])
				_box(ci, r, 3.0, Color(0.18, 0.185, 0.2) if down else Color(0.07, 0.073, 0.082), Color(1, 1, 1, 0.25), 0.75)
				var ic: = Vector2(r.get_center().x, r.position.y + 6.0 + 17.0)
				_circle_icon(ci, ic, 17.0, op[3])
				_ring(ci, ic, 17.5, Color(1, 1, 1, 0.45), 1.0)
				var ly: = r.position.y + 6.0 + 34.0 + 3.0 + 10.5
				for ln in _wrap(str(op[4]), 10.5, r.size.x - 6.0).slice(0, 2):
					_txt(ci, Vector2(r.position.x, ly), ln, 10.5, UiTheme.TEXT, 500, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
					ly += 12.0


func _draw_ghost() -> void :
	if _drag.is_empty():
		return
	if bool(load("res://scripts/hud.gd").get("pcx_pc")):
		var pt: = _icon(str(_drag.icon))
		var ps: float = 32.0 * maxf(1.0, floorf(get_viewport_rect().size.y / 768.0))
		if pt: ghost.draw_texture_rect(pt, Rect2(_drag.pos - Vector2(ps, ps) * 0.5, Vector2(ps, ps)), false, Color(1, 1, 1, 0.9))
		return
	var tg: Dictionary = _drag.get("target", {})
	for t in _hotbar_targets():
		var on: bool = str(tg.get("kind", "")) == "slot" and int(tg.idx) == int(t[3])
		ghost.draw_arc(t[0], float(t[1]) + 3.0 * k, 0, TAU, 40, Color(1, 1, 1, 0.95 if on else 0.45), (3.0 if on else 1.5) * k, true)
		if on:
			ghost.draw_circle(t[0], float(t[1]), Color(1, 1, 1, 0.15))
	for p in _page_discs():
		var on2: bool = str(tg.get("kind", "")) == "page" and int(tg.page) == int(p[2])
		ghost.draw_arc(p[0], float(p[1]) + 2.0 * k, 0, TAU, 32, Color(1, 1, 1, 0.9 if on2 else 0.3), (2.5 if on2 else 1.0) * k, true)
	var c: Vector2 = _drag.pos - (Vector2.ZERO if bool(load("res://scripts/hud.gd").get("pcx_pc")) else Vector2(0, 26.0 * k))
	ghost.draw_circle(c, 24.0 * k, Color(0, 0, 0, 0.45))
	var tex: = _icon(str(_drag.icon))
	if tex:
		ghost.draw_set_transform(c, 0.0, Vector2(22.0, 22.0) * k)
		ghost.draw_colored_polygon(_unit_pts, Color(1, 1, 1, 0.92), _unit_uv, tex)
		ghost.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ghost.draw_arc(c, 23.0 * k, 0, TAU, 40, Color(1, 1, 1, 0.8), maxf(1.0, k), true)

func _hud() -> Node:
	var main = root.get("main") if root != null else null
	return main.get("hud") if main != null else null


func _hotbar_targets() -> Array:
	var out: Array = []
	var h: = _hud()
	if h == null or not h.has_method("slot_targets"):
		return out
	for t in h.slot_targets():
		if int(t[2]) == 0:
			out.append(t)
	return out

func _page_discs() -> Array:
	var out: Array = []
	if load("res://scripts/hud.gd").p_pcbar_on():
		return out
	var h: = _hud()
	if h == null or not h.has_method("_discs"):
		return out
	for d in h._discs():
		if str(d[2]) == "page":
			out.append([d[0], d[1], int(d[3])])
	return out


func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		if mode == "bot" and bot_view != null and bot_view.has_pick():
			bot_view.close_pick()
		elif not _pick.is_empty():
			_close_pick()
		else:
			close()
		get_viewport().set_input_as_handled()

func _panel_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var dy: = -40.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 40.0
			var p: = _local(ev.position)
			if mode == "bar" and not _pick.is_empty():
				_scroll_box("pick", _pscroll + dy)
			elif mode == "mastery" and _r.side.has_point(p):
				_scroll_box("side", _dscroll + dy)
			elif mode == "mastery":
				_scroll_box("tree", _tscroll + dy)
		panel.accept_event()
		return
	if ev is InputEventMouse:
		panel.accept_event()
		return
	if ev is InputEventScreenTouch:
		panel.accept_event()
		if ev.pressed:
			if not _press.is_empty():
				return
			_vel = 0.0
			var h: = _hit(ev.position)
			var box: = ""
			match str(h.kind):
				"cell", "tree": box = "tree"
				"side": box = "side"
				"pick_body", "pick_skill": box = "pick"
			if box == "" and mode == "mastery" and _r.side_body.has_point(_local(ev.position)):
				box = "side"
			var s0: = _tscroll if box == "tree" else (_dscroll if box == "side" else _pscroll)
			_press = {"idx": ev.index, "pos": ev.position, "t": Time.get_ticks_msec(), "hit": h, "box": box, "s0": s0, 
				"mode": "tap", "long": false, "last": ev.position, "lt": Time.get_ticks_msec()}
			_down = _down_id(h)
			set_process(true)
			panel.queue_redraw()
		elif not _press.is_empty() and int(_press.idx) == ev.index:
			_release(ev.position)
	elif ev is InputEventScreenDrag:
		panel.accept_event()
		if _press.is_empty() or int(_press.idx) != ev.index:
			return
		_move(ev.position)

func _down_id(h: Dictionary) -> String:
	match str(h.kind):
		"close", "raise", "learn", "use", "pick_x", "pick_rm":
			return str(h.kind)
		"mode":
			return "mode:" + str(h.id)
		"bar_slot":
			return "bar_slot:%d" % int(h.i)
		"wset":
			return "wset:%d" % int(h.i)
		"pick_skill":
			return "pick_skill:" + str(h.id)
	return ""

func _move(pos: Vector2) -> void :
	var p: = _press
	var d: Vector2 = pos - p.pos
	var now: = Time.get_ticks_msec()
	if p.mode == "drag":
		_drag_move(pos)
		return
	if p.mode == "scroll":
		var dt: = maxf(1.0, now - float(p.lt))
		var dy: float = (pos.y - (p.last as Vector2).y) / k
		_vel = lerpf(_vel, - dy / (dt / 1000.0), 0.5)
		p.last = pos
		p.lt = now
		_scroll_box(str(p.box), float(p.s0) - d.y / k)
		return
	if d.length() <= MOVE_PX * k:
		return
	var h: Dictionary = p.hit
	var held: float = now - float(p.t)
	if str(h.kind) == "cell":
		var v: = _cell_vm(str(h.id))

		if not v.is_empty() and bool(v.known) and (held >= ARM_MS or absf(d.x) > absf(d.y) * 1.5):
			_start_drag(str(h.id), str(v.c.i), pos)
			return
	if str(p.box) != "":
		p.mode = "scroll"
		p.last = pos
		p.lt = now
		_vel_on = str(p.box)
		_down = ""
		p.long = false
		_scroll_box(str(p.box), float(p.s0) - d.y / k)
		tree_view.queue_redraw()
	else:
		p.mode = "none"
		_down = ""
		panel.queue_redraw()

func _release(pos: Vector2) -> void :
	var p: = _press
	_press = {}
	_down = ""
	match str(p.mode):
		"drag":
			_drop()
		"scroll":
			if absf(_vel) < 60.0 or Time.get_ticks_msec() - float(p.lt) > 80.0:
				_vel = 0.0
		"tap":
			var h: = _hit(pos)
			var same: bool = str(h.kind) == str(p.hit.kind) and str(h.get("id", "")) == str(p.hit.get("id", "")) and int(h.get("i", -1)) == int(p.hit.get("i", -1))
			if same:
				_tap(h)
	panel.queue_redraw()
	tree_view.queue_redraw()
	_update_process()

func _update_process() -> void :
	set_process( not _press.is_empty() or not _drag.is_empty() or absf(_vel) > 0.0)

func _process(dt: float) -> void :
	var now: = Time.get_ticks_msec()

	if not _press.is_empty() and _press.mode == "tap" and not _press.long and now - float(_press.t) >= LONG_MS:
		if str(_press.hit.kind) == "cell":
			_press.long = true
			_select(str(_press.hit.id))

	if not _drag.is_empty():
		var tg: Dictionary = _drag.get("target", {})
		if str(tg.get("kind", "")) == "page" and now - float(_drag.get("since", now)) >= PAGE_HOVER_MS:
			var pg: = int(tg.page)
			var h: = _hud()
			if h != null and int(h.page) != pg:
				h.page = pg
				if h.has_signal("page_changed"):
					h.page_changed.emit(pg)
				h.queue_redraw()

	if _press.is_empty() and _drag.is_empty() and absf(_vel) > 0.0:
		_vel *= exp( - dt * 3.2)
		if absf(_vel) < 25.0:
			_vel = 0.0
		var before: = _tscroll if _vel_on == "tree" else (_dscroll if _vel_on == "side" else _pscroll)
		_scroll_box(_vel_on, before + _vel * dt)
		var after: = _tscroll if _vel_on == "tree" else (_dscroll if _vel_on == "side" else _pscroll)
		if is_equal_approx(before, after):
			_vel = 0.0
	_update_process()

func _scroll_box(box: String, s: float) -> void :
	match box:
		"tree":
			var ns: = clampf(s, 0.0, _tree_max())
			if not is_equal_approx(ns, _tscroll):
				_tscroll = ns
				tree_view.queue_redraw()
		"side":
			var ns2: = clampf(s, 0.0, _side_max())
			if not is_equal_approx(ns2, _dscroll):
				_dscroll = ns2
				side_view.queue_redraw()
		"pick":
			var ns3: = clampf(s, 0.0, _pick_max())
			if not is_equal_approx(ns3, _pscroll):
				_pscroll = ns3
				pick_view.queue_redraw()

func _tap(h: Dictionary) -> void :
	match str(h.kind):
		"close":
			close()
		"mode":
			_set_mode(str(h.id))
		"tab":
			if str(h.id) != sel_m:
				sel_m = str(h.id)
				sel_g = ""
				_tscroll = 0.0
				_dscroll = 0.0
				_refresh()
		"raise":
			_raise()
		"cell":
			_select(str(h.id))
		"learn":
			_learn()
		"style":
			bar_sel = int(h.i)
			_refresh()
		"use":
			_use_style()
		"bar_slot":
			_open_pick(int(h.i))
		"wset":
			_open_wpick(int(h.i))
		"pick_x", "pick_out":
			_close_pick()
		"pick_rm":
			_pick_apply(null)
		"pick_skill":
			_pick_apply(str(h.id))

func _select(gid: String) -> void :
	if gid != sel_g:
		_dscroll = 0.0
	sel_g = gid
	panel.queue_redraw()
	tree_view.queue_redraw()
	side_view.queue_redraw()

func _set_mode(m: String) -> void :
	if m == mode:
		return
	mode = m
	_pick = {}
	if m == "bar":
		bar_sel = _hud_page()
	if m != "mastery":
		_need_loadouts()
	_refresh()
	p68_sync()


func _need_loadouts() -> void :
	var mac = root.get("macro") if root != null else null
	if mac == null or mac.get("lo_cfg") == null:
		_send("loadout.get", {})


func _sync_bot() -> void :
	var on: = mode == "bot" and visible
	if on and bot_view == null:
		bot_view = BotPanel.new()
		bot_view.host = self
		panel.add_child(bot_view)
	if bot_view == null:
		return
	bot_view.visible = on
	if on:
		bot_view.bind(root.get("macro") if root != null else null)
		bot_view.place(_r.body, k)



func _raise() -> void :
	var h: = int(me.levels.get(sel_m, 0))
	if Data.cost_to(h + 1) < 0:
		return
	var y: = Data.raise_check(sel_m, me)
	if not bool(y.ok):
		_toast(Data.err_text(str(y.code), str(me.race)))
		return
	_send("mastery.raise", {"masteryId": sel_m})


func _learn() -> void :
	if str(_act.get("kind", "")) != "learn":
		return
	var id: = str(_act.id)
	var now: = Time.get_ticks_msec()
	if float(_learn_pending.get(id, 0.0)) > now:
		return
	_learn_pending[id] = now + 1500.0
	_send("skill.learn", {"skillId": id})
	panel.queue_redraw()

func _start_drag(gid: String, icon: String, pos: Vector2) -> void :
	_press.mode = "drag"
	_press.long = false
	_down = ""
	_vel = 0.0
	_drag = {"gid": gid, "icon": icon, "pos": pos, "target": {}, "since": Time.get_ticks_msec()}
	panel.modulate.a = 0.12
	if p83_bar_open():
		pass
	elif root != null and root.has_method("p18z_reveal"):
		root.p18z_reveal(true)
	else:
		var h: = _hud()
		if h != null and h.get("vis") is Dictionary:
			h.vis.combat = true
			h.queue_redraw()
	_drag_move(pos)
	tree_view.queue_redraw()

func _drag_move(pos: Vector2) -> void :
	_drag.pos = pos
	var t: = {}
	if p83_bar_open():
		var bi: int = p83_sb.slot_at(pos)
		p83_sb.set_drop_hi(bi)
		if bi >= 0:
			t = {"kind": "bar", "idx": bi}
		if JSON.stringify(t) != JSON.stringify(_drag.get("target", {})):
			_drag.target = t
			_drag.since = Time.get_ticks_msec()
		ghost.queue_redraw()
		return
	for s in _hotbar_targets():
		if (s[0] as Vector2).distance_to(pos) <= float(s[1]) + 6.0 * k:
			t = {"kind": "slot", "idx": int(s[3])}
	if t.is_empty():
		for p in _page_discs():
			if (p[0] as Vector2).distance_to(pos) <= float(p[1]) + 4.0 * k:
				t = {"kind": "page", "page": int(p[2])}
	if JSON.stringify(t) != JSON.stringify(_drag.get("target", {})):
		_drag.target = t
		_drag.since = Time.get_ticks_msec()
	ghost.queue_redraw()

func _drop() -> void :
	var t: Dictionary = _drag.get("target", {})
	var gid: = str(_drag.get("gid", ""))
	_cancel_drag()
	if str(t.get("kind", "")) == "bar" and gid != "" and root != null and root.has_method("hotbar_set_slot"):
		root.hotbar_set_slot(int(p83_sb.page), int(t.idx), {"kind": "skill", "groupId": gid})
		_toast("%s → slot %d (F%d)" % [str(_cell_vm(gid).get("c", {}).get("n", gid)), int(t.idx) + 1, int(p83_sb.page) + 1])
		p83_sb.queue_redraw()
		return
	if str(t.get("kind", "")) == "slot" and gid != "":

		if root != null and root.has_method("_on_skill_hotbar_drop"):
			root._on_skill_hotbar_drop(_hud_page(), int(t.idx), gid)
			if int(t.idx) >= 200:
				_toast("%s → bar slot %s" % [str(_cell_vm(gid).get("c", {}).get("n", gid)), "M" if int(t.idx) == 200 else str((int(t.idx) - 200) % 10)])
			elif int(t.idx) >= 101:
				_toast("%s → short bar slot %d" % [str(_cell_vm(gid).get("c", {}).get("n", gid)), int(t.idx) - 100])
			else:
				_toast("%s → slot %d (F%d)" % [str(_cell_vm(gid).get("c", {}).get("n", gid)), int(t.idx), _hud_page() + 1])

func _cancel_drag() -> void :
	if _drag.is_empty():
		return
	_drag = {}
	panel.modulate.a = 1.0
	if p83_sb != null:
		p83_sb.set_drop_hi(-1)
	if p83_bar_open():
		pass
	elif root != null and root.has_method("p18z_reveal"):
		root.p18z_reveal(false)
	else:
		var h: = _hud()
		if h != null and h.get("vis") is Dictionary:
			h.vis.combat = false
			h.queue_redraw()
	ghost.queue_redraw()
	tree_view.queue_redraw()


func _use_style() -> void :

	if root != null and root.has_method("hotbar_set_page"):
		root.hotbar_set_page(bar_sel)
	_refresh()

func _open_pick(i: int) -> void :
	_pick = {"i": i, "filled": _slot_entry(bar_sel, i) != null}
	_pscroll = 0.0
	_build_pick()
	pick_view.visible = true
	pick_view.queue_redraw()
	panel.queue_redraw()

func _close_pick() -> void :
	_pick = {}
	pick_view.visible = false
	panel.queue_redraw()


func _pick_apply(gid) -> void :
	var i: = int(_pick.get("i", -1))
	if _pick.has("wset"):
		var which: String = _pick.wset
		_close_pick()
		var mac = _mac()
		if mac != null:
			if gid == null:
				mac.lo_unbind("style:%d" % bar_sel, which)
			elif str(gid).begins_with("uid:"):
				mac.lo_bind("style:%d" % bar_sel, which, str(gid).substr(4))
		panel.queue_redraw()
		return
	_close_pick()
	if i < 0:
		return
	var entry = null
	if gid != null:
		entry = {"kind": "action", "actionId": "attack"} if str(gid) == "__normal_attack" else {"kind": "skill", "groupId": str(gid)}
	if root != null and root.has_method("hotbar_set_slot"):
		root.hotbar_set_slot(bar_sel, i, entry)
	panel.queue_redraw()


func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d])
	if sent_log.size() > 32:
		sent_log.pop_front()
	var net: = get_node_or_null("/root/Net")
	if net:
		net.send(t, d)

func _toast(msg: String) -> void :
	if root != null and root.has_method("toast"):
		root.toast(msg)


var p68_orig = null

func p68_sync() -> void :
	if p68_orig == null:
		return
	var on: = visible and mode == "mastery"
	panel.visible = not on
	p68_orig.visible = on
	p68_orig.modulate.a = 1.0
	if p83_sb != null:
		p83_sb.visible = on and p83_bar_on
	if on:
		if p68_orig.mid == "" or str(p68_orig.mrow(p68_orig.mid).get("race", "")) != ("european" if str(me.race) == "european" else "chinese"):
			p68_orig.select_mastery(sel_m if sel_m != "" else _main_mastery())
		p68_orig.relayout()






var p83_sb = null
var p83_bar_on: = false

func p83_bar_open() -> bool:
	return p83_bar_on and p83_sb != null and p83_sb.visible

func p83_bar(on: bool) -> void :
	p83_bar_on = on
	if on and p83_sb != null:
		p83_sb.page = _hud_page()
		_need_loadouts()
	p68_sync()

func p83_place_bar(sc: float, left_x: float, top_y: float, h_art: float) -> void :
	if p83_sb != null:
		p83_sb.place(sc, left_x, top_y, h_art)

func p83_bar_press(pos: Vector2) -> bool:
	return p83_sb != null and p83_sb.visible and p83_sb.press(pos)

func p83_bar_release(pos: Vector2) -> void :
	if p83_sb != null:
		p83_sb.release(pos)


func p85_bar_add(gid: String) -> void :
	if p83_sb != null and p83_sb.visible:
		p83_sb.add_skill(gid)

func p85_bar_move(pos: Vector2) -> void :
	if p83_sb != null:
		p83_sb.move(pos)
