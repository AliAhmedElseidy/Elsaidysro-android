extends Control














const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const Data: = preload("res://scripts/ui/skills_data.gd")
const Db: = preload("res://scripts/ui/item_db.gd")
const TOPY: = -34.0
const SLOTS: = 8
const TXT: = Color(0.96, 0.96, 0.97)
const DIM: = Color(0.62, 0.63, 0.66)
const OFF: = Color(0.45, 0.46, 0.49)
const OK: = Color(0.62, 0.85, 0.55)
const PROW: = 40.0

var host = null
var s: = 1.0
var o: = Vector2.ZERO
var bw: = 300.0
var bh: = 333.0
var page: = 0
var _hits: Array = []
var _down: = {}
var _pick: = ""
var _pick_rows: Array = []
var _pick_s: = 0.0
var _drop_hi: = -1

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)

func place(orig_s: float, left_x: float, top_y: float, height_art: float) -> void :
	s = orig_s
	var vs: = get_viewport_rect().size
	var kk: = UiTheme.k(get_viewport())
	var ins: = UiTheme.p_ins_span(get_viewport(), top_y / kk, (top_y + height_art * s) / kk)
	var free_w: = vs.x - left_x - maxf(6.0, ins.size.x) * kk
	bh = height_art
	bw = clampf(free_w / s, 220.0, 330.0)
	o = Vector2(roundf(left_x + maxf(0.0, (free_w - bw * s) * 0.5)), top_y)
	queue_redraw()

func R(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(o + Vector2(x, y) * s, Vector2(w, h) * s)

func area() -> Rect2:
	return R(0, TOPY, bw, bh - TOPY)


func _root():
	return host.root if host != null else null

func _mac():
	var r = _root()
	return r.get("macro") if r != null else null

func _hud_page() -> int:
	return host._hud_page() if host != null else 0

func _entry(i: int):
	return host._slot_entry(page, i) if host != null else null

func _wset(which: String):
	var mac = _mac()
	var st = mac.lo_set_ref("style:%d" % page) if mac != null and mac.has_method("lo_set_ref") else null
	return st.get(which) if st is Dictionary else null

func _shield_locked() -> bool:
	var mac = _mac()
	var wu = _wset("weapon")
	return mac != null and wu != null and mac.lo_weapon_type(wu) in mac.TWO_HANDED


func add_skill(gid: String) -> void :
	for i in SLOTS:
		var it = _entry(i)
		if it is Dictionary and str(it.get("kind", "")) == "skill" and str(it.get("groupId", "")) == gid:
			_toast("Already on F%d (slot %d)" % [page + 1, i + 1])
			return
	for i in SLOTS:
		if _entry(i) == null:
			if _root() != null and _root().has_method("hotbar_set_slot"):
				_root().hotbar_set_slot(page, i, {"kind": "skill", "groupId": gid})
			queue_redraw()
			return
	_toast("F%d is full - tap a slot to empty it" % (page + 1))


func _slot_r(i: int) -> Rect2:
	var cell: = minf(58.0, (bw - 24.0 - 3.0 * 8.0) / 4.0)
	var x0: = (bw - (cell * 4.0 + 8.0 * 3.0)) * 0.5
	return Rect2(x0 + (i % 4) * (cell + 8.0), 132.0 + (i / 4) * (cell + 14.0), cell, cell)

func _wslot_r(j: int) -> Rect2:
	var cell: = 46.0
	var gap: = 40.0
	var x0: = (bw - (cell * 2.0 + gap)) * 0.5
	return Rect2(x0 + j * (cell + gap), 52.0, cell, cell)

func slot_at(p: Vector2) -> int:
	if not visible or _pick != "":
		return -1
	for i in SLOTS:
		var r: = _slot_r(i)
		if R(r.position.x - 4, r.position.y - 4, r.size.x + 8, r.size.y + 8).has_point(p):
			return i
	return -1

func set_drop_hi(i: int) -> void :
	if i != _drop_hi:
		_drop_hi = i
		queue_redraw()


func _draw() -> void :
	_hits.clear()
	OSkin.frame9(self, R(0, TOPY, bw, bh - TOPY), "frame/equip_window_", s, "common/com_bg_tile_b")
	for i in 4:
		var r: = R(12 + i * 52, TOPY + 9, 50, 22)
		var t: = OSkin.tex("common/com_tab_on" if i == page else "common/com_tab_off")
		if t != null:
			draw_texture_rect(t, r, false)
		_txt(r, "F%d" % (i + 1), 11.0, TXT if i == page else DIM)
		_hits.append([r, "page", i])
	var cr: = R(bw - 30, TOPY + 11, 16, 16)
	OSkin.art_button(self, cr, "common/com_windowclose", str(_down.get("id", "")) == "close")
	_hits.append([p409_close_tap(), "close", null])
	if OSkin.p409_debug and _pick == "":
		OSkin.dash_rect(self, p409_close_tap(), UiTheme.k(get_viewport()))
	OSkin.tile(self, R(27, 12, bw - 54, 17), OSkin.tex("common/com_bg_tile_d"), s)
	_txt(R(27, 10, bw - 54, 20), "Skill Bar  F%d" % (page + 1), 12.0, TXT)
	OSkin.frame9(self, R(6, 29, bw - 12, bh - 35), "frame/int_window_", s, "", Color(0.02, 0.02, 0.025, 0.9))
	var hp: = _hud_page()
	if page == hp:
		_txt_l(R(14, 33, bw - 28, 16), "F%d is on the HUD" % (page + 1), 10.0, OK)
	else:
		_txt_l(R(14, 33, bw - 100, 16), "The HUD shows F%d" % (hp + 1), 10.0, DIM)
		var ur: = R(bw - 92, 32, 78, 18)
		OSkin.button(self, ur, "Use F%d" % (page + 1), "press" if str(_down.get("id", "")) == "use" else "", 10.0 * s * 0.9)
		_hits.append([ur, "use", null])
	_draw_wset()
	_txt_l(R(14, 116, bw - 28, 14), "Skills: tap a skill in the Skill window to add, tap a slot to remove", 9.5, DIM)
	for i in SLOTS:
		_draw_slot(i)
	_txt(R(10, bh - 30, bw - 20, 14), "Slots 9-10 stay for the PC bar.", 9.0, OFF)
	if _pick != "":
		_draw_pick()

func _draw_wset() -> void :
	var mac = _mac()
	for j in 2:
		var which: = "weapon" if j == 0 else "shield"
		var r: = _wslot_r(j)
		var rr: = R(r.position.x, r.position.y, r.size.x, r.size.y)
		var locked: = j == 1 and _shield_locked()
		var art: = Db.art("res://assets/ui/equip/%s.png" % ("slot_weapon" if j == 0 else "slot_shield"))
		if art != null:
			draw_texture_rect(art, rr, false, Color(1, 1, 1, 0.45 if locked else 1.0))
		else:
			draw_rect(rr, Color(0.07, 0.072, 0.08))
		var uid = _wset(which)
		var en = mac.lo_by_uid.get(str(uid)) if mac != null and uid != null else null
		var label: = "Weapon" if j == 0 else ("Shield" if not locked else "Two-handed")
		if en != null:
			var tex = Db.icon_tex(str(en.stack.itemId))
			if tex != null:
				draw_texture_rect(tex, rr.grow(-3.0 * s), false)
			var d: = Db.def(str(en.stack.itemId))
			label = str(d.get("name", en.stack.itemId))
		elif uid != null:
			draw_rect(rr, Color(0.8, 0.25, 0.2, 0.35))
			label = "Not in the bag"
		if str(_down.get("id", "")) == "wset" and int(_down.get("arg", -1)) == j:
			draw_rect(rr, Color(1, 1, 1, 0.12))
		_txt(R(r.position.x - 34, r.end.y + 2, r.size.x + 68, 13), _fit(label, 9.5, r.size.x + 68), 9.5, TXT if en != null else DIM)
		if not locked:
			_hits.append([rr, "wset", j])

func _draw_slot(i: int) -> void :
	var r: = _slot_r(i)
	var rr: = R(r.position.x, r.position.y, r.size.x, r.size.y)
	var cell: = OSkin.tex("common/p55_slot_cell")
	if cell != null:
		draw_texture_rect(cell, rr, false)
	else:
		OSkin.lattice_cell(self, rr, 0, 0)
	var it = _entry(i)
	var ev: Array = host._entry_view(it) if host != null else [null, "", "empty"]
	if ev[0] != null:
		draw_texture_rect(ev[0], rr.grow(-3.0 * s), false)
	if _drop_hi == i:
		draw_rect(rr, Color(1, 1, 1, 0.22))
		draw_rect(rr, Color(1, 1, 1, 0.9), false, maxf(1.0, 1.5 * s))
	elif str(_down.get("id", "")) == "slot" and int(_down.get("arg", -1)) == i:
		draw_rect(rr, Color(1, 1, 1, 0.12))
	_txt_l(R(r.position.x + 2, r.position.y + 1, 12, 10), str(i + 1), 8.0, DIM)
	if str(ev[2]) != "empty":
		_txt(R(r.position.x - 6, r.end.y + 1, r.size.x + 12, 12), _fit(str(ev[1]), 8.5, r.size.x + 12), 8.5, TXT)
	_hits.append([rr, "slot", i])


func _pick_box() -> Rect2:
	return Rect2(8, 4, bw - 16, bh - 12)

func _pick_list() -> Rect2:
	var b: = _pick_box()
	return Rect2(b.position.x + 10, b.position.y + 30, b.size.x - 20, b.size.y - 40)

func _pick_max() -> float:
	return maxf(0.0, _pick_rows.size() * (PROW + 4.0) - _pick_list().size.y)

func _draw_pick() -> void :
	var b: = _pick_box()
	_hits = _hits.filter( func(h): return str(h[1]) == "page")
	OSkin.frame9(self, R(b.position.x, b.position.y, b.size.x, b.size.y), "frame/msgbox_window_", 0.6 * s, "", Color(0.02, 0.02, 0.025, 0.97))
	_txt(R(b.position.x, b.position.y + 6, b.size.x, 18), "Choose the %s" % _pick, 11.5, TXT)
	var xr: = R(b.end.x - 26, b.position.y + 7, 16, 16)
	OSkin.art_button(self, xr, "common/com_windowclose", false)
	_hits.push_front([p409_pick_tap(), "pick_x", null])
	if OSkin.p409_debug:
		OSkin.dash_rect(self, p409_pick_tap(), UiTheme.k(get_viewport()))
	var L: = _pick_list()
	var clip: = R(L.position.x, L.position.y, L.size.x, L.size.y)
	for i in _pick_rows.size():
		var y: = L.position.y + i * (PROW + 4.0) - _pick_s
		if y + PROW < L.position.y or y > L.end.y:
			continue
		var row: Array = _pick_rows[i]
		var rr: = R(L.position.x, y, L.size.x, PROW)
		var vis: = rr.intersection(clip)
		if vis.size.y <= 1.0:
			continue
		draw_rect(vis, Color(0.07, 0.072, 0.08, 0.95))
		draw_rect(vis, Color(1, 1, 1, 0.18), false, maxf(1.0, 0.6 * s))
		var ic: = R(L.position.x + 4, y + 4, 32, 32)
		if clip.encloses(ic):
			OSkin.lattice_cell(self, ic, 0, 0)
			if row[1] != null:
				draw_texture_rect(row[1], ic.grow(-1.5 * s), false)
		if clip.encloses(R(L.position.x, y + 10, 10, 20)):
			var cur = _wset(_pick)
			var sel: = (str(row[0]) == "" and cur == null) or (str(row[0]) != "" and str(cur) == str(row[0]))
			_txt_l(R(L.position.x + 44, y + 4, L.size.x - 110, 16), _fit(str(row[2]), 10.5, L.size.x - 110), 10.5, TXT)
			_txt_l(R(L.position.x + 44, y + 21, L.size.x - 110, 14), "worn" if bool(row[3]) else ("empties the slot" if str(row[0]) == "" else "in the bag"), 9.0, OK if bool(row[3]) else DIM)
			if sel:
				_txt(R(L.end.x - 60, y + 10, 54, 20), "chosen", 9.5, OK)
		if str(_down.get("id", "")) == "pick_item" and str(_down.get("arg", "~")) == str(row[0]):
			draw_rect(vis, Color(1, 1, 1, 0.12))
		_hits.push_front([vis, "pick_item", str(row[0])])
	if _pick_max() > 0.5:
		var vh: = L.size.y
		var sh: = maxf(16.0, vh * vh / (vh + _pick_max()))
		var sy: = L.position.y + (vh - sh) * (_pick_s / _pick_max())
		draw_rect(R(L.end.x + 3, sy, 2.5, sh), Color(1, 1, 1, 0.35))
	_hits.push_back([R(b.position.x, b.position.y, b.size.x, b.size.y), "pick_bg", null])
	_hits.push_back([area(), "pick_bg", null])

func _open_pick(which: String) -> void :
	var mac = _mac()
	_pick_rows = [["", null, "None", false]]
	var rows: Array = []
	if mac != null:
		for uid in mac.lo_by_uid:
			var en = mac.lo_by_uid[uid]
			var d: = Db.def(str(en.stack.itemId))
			if str(d.get("type", "")) == which:
				var pl: = int(en.stack.get("plus", 0)) if en.stack.get("plus") != null else 0
				rows.append([str(uid), Db.icon_tex(str(en.stack.itemId)), str(d.get("name", en.stack.itemId)) + ((" +%d" % pl) if pl > 0 else ""), str(en.ref.c) == "equip"])
	rows.sort_custom( func(a, b): return (0 if a[3] else 1) < (0 if b[3] else 1) or (a[3] == b[3] and str(a[2]) < str(b[2])))
	_pick_rows.append_array(rows)
	_pick = which
	_pick_s = 0.0
	queue_redraw()


func _fit(t: String, size: float, w: float) -> String:
	var fs: = size * s * 0.92
	if UiTheme.text_w(t, fs, 600) <= w * s:
		return t
	while t.length() > 1 and UiTheme.text_w(t + "…", fs, 600) > w * s:
		t = t.substr(0, t.length() - 1)
	return t + "…"

func _txt(r: Rect2, t: String, size: float, col: Color) -> void :
	var fs: = size * s * 0.92
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), t, fs, col, 600, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)

func _txt_l(r: Rect2, t: String, size: float, col: Color) -> void :
	var fs: = size * s * 0.92
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), t, fs, col, 600, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, true)


func _hit(p: Vector2) -> Array:
	for h in _hits:
		if (h[0] as Rect2).has_point(p):
			return h
	return []

func press(pos: Vector2) -> bool:
	if not visible or not (area().has_point(pos) or (_pick == "" and p409_close_tap().has_point(pos))):
		return false
	var h: = _hit(pos)
	_down = {"id": str(h[1]) if not h.is_empty() else "", "arg": h[2] if not h.is_empty() else null, "pos": pos, "s0": _pick_s, "moved": false}
	queue_redraw()
	return true

func move(pos: Vector2) -> void :
	if _down.is_empty():
		return
	var d: Vector2 = pos - Vector2(_down.pos)
	if not bool(_down.moved) and d.length() > 10.0 * UiTheme.k(get_viewport()):
		_down.moved = true
	if bool(_down.moved) and _pick != "":
		_pick_s = clampf(float(_down.s0) - d.y / s, 0.0, _pick_max())
		queue_redraw()

func release(pos: Vector2) -> void :
	var d: = _down
	_down = {}
	queue_redraw()
	if d.is_empty() or bool(d.get("moved", false)):
		return
	var h: = _hit(pos)
	if h.is_empty() or str(h[1]) != str(d.id):
		return
	_act(str(h[1]), h[2])

func _act(id: String, arg) -> void :
	match id:
		"close":
			if host != null:
				host.p83_bar(false)
		"page":
			page = int(arg)
			_pick = ""
		"use":
			if _root() != null and _root().has_method("hotbar_set_page"):
				_root().hotbar_set_page(page)
		"wset":
			if int(arg) == 1 and _shield_locked():
				_toast("A two-handed weapon takes no shield")
			else:
				_open_pick("weapon" if int(arg) == 0 else "shield")
		"pick_x":
			_pick = ""
		"pick_item":
			var mac = _mac()
			if mac != null:
				if str(arg) == "":
					mac.lo_unbind("style:%d" % page, _pick)
				else:
					mac.lo_bind("style:%d" % page, _pick, str(arg))
			_pick = ""
		"slot":
			var i: = int(arg)
			if _entry(i) != null:
				if _root() != null and _root().has_method("hotbar_set_slot"):
					_root().hotbar_set_slot(page, i, null)
			else:
				_toast("Tap a learned skill in the mastery window to add it")
	queue_redraw()

func _toast(msg: String) -> void :
	if host != null and host.has_method("_toast"):
		host._toast(msg)


func p357_place_left(orig_s: float, right_x: float, top_y: float, height_art: float) -> void :
	s = orig_s
	var kk: = UiTheme.k(get_viewport())
	var ins: = UiTheme.p_ins_span(get_viewport(), top_y / kk, (top_y + height_art * s) / kk)
	var lm: = maxf(6.0, ins.position.x) * kk
	bh = height_art
	bw = clampf((right_x - lm) / s, 220.0, 330.0)
	o = Vector2(roundf(maxf(lm, right_x - bw * s)), top_y)
	queue_redraw()








func p409_close_tap() -> Rect2:
	var cr: = R(bw - 30, TOPY + 11, 16, 16)
	var r: = R(bw - 40, TOPY, 40, 32).merge(OSkin.close_tap(cr, UiTheme.k(get_viewport())))
	var ymax: = R(0, 10, 1, 1).position.y
	if r.end.y > ymax:
		r.size.y = maxf(0.0, ymax - r.position.y)
	return r

func p409_pick_tap() -> Rect2:
	var b: = _pick_box()
	var xr: = R(b.end.x - 26, b.position.y + 7, 16, 16)
	var r: = xr.grow(6.0 * s).merge(OSkin.close_tap(xr, UiTheme.k(get_viewport())))
	return r.intersection(R(b.position.x, b.position.y, b.size.x, b.size.y))
