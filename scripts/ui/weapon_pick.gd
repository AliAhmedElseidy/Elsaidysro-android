extends Control










signal closed

const OrigWin: = preload("res://scripts/ui/orig_win.gd")
const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const Db: = preload("res://scripts/ui/item_db.gd")
const SIZE: = Vector2(216.0, 300.0)
const COLS: = 5
const ROWS: = 4
const LAT: = Vector2(18.0, 112.0)
const TXT: = Color(0.96, 0.96, 0.97)
const DIM: = Color(0.62, 0.63, 0.66)

var root = null
var page: = 0
var which: = "weapon"
var win = OrigWin.new("weapon_pick", SIZE)
var k: = 2.0
var s: = 1.0
var _css: = Vector2.ZERO
var _fr: = Rect2()
var _rows: Array = []
var _scroll: = 0.0
var _down: = {}

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	get_viewport().size_changed.connect(_relayout)

func _mac():
	return root.get("macro") if root != null else null


func open(arg = null) -> void :
	page = clampi(int(arg) if arg != null else 0, 0, 3)
	which = "weapon"
	_scroll = 0.0
	var mac = _mac()
	if mac != null and mac.get("lo_cfg") == null:
		Net.send("loadout.get", {})
	if mac != null and mac.has_signal("changed") and not mac.changed.is_connected(_on_mac):
		mac.changed.connect(_on_mac)
	visible = true
	_list()
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_down = {}
	closed.emit()

func covers(pos: Vector2) -> bool:
	return visible and _fr.has_point(pos)

func hides_hud() -> Array:
	return []

func _has_point(p: Vector2) -> bool:
	return _fr.has_point(p) or not _down.is_empty() or win.p409_tap(s).has_point((p - _fr.position) / k)

func _on_mac(what: String) -> void :
	if visible and (what == "loadout" or what == "inv"):
		_list()
		queue_redraw()

func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	_css = get_viewport_rect().size / k
	s = OrigWin.scale_for(_css)
	var r: Rect2 = win.rect(_css)
	_fr = Rect2(r.position * k, r.size * k)
	queue_redraw()


func R(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(_fr.position + Vector2(x, y) * s * k, Vector2(w, h) * s * k)


func _set_uid(w: String):
	var mac = _mac()
	var st = mac.lo_set_ref("style:%d" % page) if mac != null and mac.has_method("lo_set_ref") else null
	return st.get(w) if st is Dictionary else null

func _shield_locked() -> bool:
	var mac = _mac()
	var wu = _set_uid("weapon")
	return mac != null and wu != null and mac.lo_weapon_type(wu) in mac.TWO_HANDED

func _list() -> void :
	_rows.clear()
	var mac = _mac()
	if mac == null:
		return
	for uid in mac.lo_by_uid:
		var en = mac.lo_by_uid[uid]
		var iid: = str(en.stack.get("itemId", ""))
		if str(Db.def(iid).get("type", "")) == which:
			_rows.append([str(uid), iid, str(en.ref.c) == "equip"])
	_rows.sort_custom( func(a, b): return (0 if a[2] else 1) < (0 if b[2] else 1) or (a[2] == b[2] and str(a[1]) < str(b[1])))

func _max_scroll() -> float:
	return maxf(0.0, ceil(_rows.size() / float(COLS)) * 36.0 - ROWS * 36.0)


func _slot_r(i: int) -> Rect2:
	return Rect2(Vector2(52.0 if i == 0 else 132.0, 52.0), Vector2(32.0, 32.0))

func _draw() -> void :
	if not visible:
		return
	draw_set_transform(_fr.position)
	win.draw_chrome(self, k, s, "F%d Weapon" % (page + 1), "close" if str(_down.get("id", "")) == "close" else "")
	draw_set_transform(Vector2.ZERO)
	var mac = _mac()
	for i in 2:
		var w: = "weapon" if i == 0 else "shield"
		var sr: = _slot_r(i)
		var rr: = R(sr.position.x, sr.position.y, 32.0, 32.0)
		var locked: = i == 1 and _shield_locked()
		var art: = OSkin.tex("equip/equip_slot_" + w)
		if art != null:
			draw_texture_rect(art, rr.grow(4.0 * s * k), false, Color(1, 1, 1, 0.45 if locked else 1.0))
		var uid = _set_uid(w)
		var en = mac.lo_by_uid.get(str(uid)) if mac != null and uid != null else null
		if en != null:
			var t: = Db.icon_tex(str(en.stack.itemId))
			if t != null:
				draw_texture_rect(t, rr, false)
		if w == which:
			OSkin.select_frame(self, rr)
		_txt(R(sr.position.x - 24.0, 88.0, 80.0, 14.0), "Two-handed" if locked else ("Weapon" if i == 0 else "Shield"), 10.0, TXT if w == which else DIM)

	OSkin.frame9(self, R(LAT.x - 6.0, LAT.y - 6.0, COLS * 36.0 + 12.0, ROWS * 36.0 + 12.0), "frame/int_window_", s * k)
	var clip: = R(LAT.x, LAT.y, COLS * 36.0, ROWS * 36.0)
	var cur = _set_uid(which)
	var first: = int(floor(_scroll / 36.0))
	for row in range(first, first + ROWS + 1):
		for col in COLS:
			var y: = LAT.y + row * 36.0 - _scroll
			var cell: = R(LAT.x + col * 36.0, y, 36.0, 36.0)
			if not clip.grow(1.0).encloses(cell):
				continue
			OSkin.lattice_cell(self, cell, col, row)
			var i: = row * COLS + col
			if i >= _rows.size():
				continue
			var ir: = R(LAT.x + col * 36.0, y, 32.0, 32.0)
			var t: = Db.icon_tex(str(_rows[i][1]))
			if t != null:
				draw_texture_rect(t, ir, false)
			if cur != null and str(cur) == str(_rows[i][0]):
				OSkin.select_frame(self, ir)
	if _rows.is_empty():
		_txt(R(LAT.x, LAT.y + 60.0, COLS * 36.0, 16.0), "No %s in the bag" % which, 10.0, DIM)
	var cb: = R(70.0, 266.0, 76.0, 24.0)
	OSkin.button(self, cb, "Clear", "press" if str(_down.get("id", "")) == "clear" else "", 11.0 * s * k)

func _txt(r: Rect2, t: String, size: float, col: Color) -> void :
	var fs: = size * s * k
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), t, fs, col, 600, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)


func _hit(p: Vector2) -> Dictionary:
	var a: = (p - _fr.position) / (s * k)
	var ch: String = win.hit((p - _fr.position) / k, s)
	if ch == "close":
		return {"id": "close"}
	for i in 2:
		if _slot_r(i).grow(6.0).has_point(a):
			return {"id": "slot", "arg": i}
	if Rect2(70.0, 266.0, 76.0, 24.0).grow(3.0).has_point(a):
		return {"id": "clear"}
	if Rect2(LAT, Vector2(COLS, ROWS) * 36.0).has_point(a):
		var q: = a - LAT + Vector2(0.0, _scroll)
		var i: = int(floor(q.y / 36.0)) * COLS + int(floor(q.x / 36.0))
		return {"id": "item", "arg": i, "list": true}
	if ch == "title":
		return {"id": "title"}
	return {"id": ""}

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.index != 0:
			return
		if ev.pressed:
			var h: = _hit(ev.position)
			_down = h.duplicate()
			_down["pos"] = ev.position
			_down["s0"] = _scroll
			_down["moved"] = false
			if str(h.id) == "title":
				win.drag_begin(ev.position, _css)
			queue_redraw()
		else:
			var d: = _down
			_down = {}
			if win.dragging():
				win.drag_end()
				queue_redraw()
				return
			queue_redraw()
			if d.is_empty() or bool(d.get("moved", false)):
				return
			var h: = _hit(ev.position)
			if str(h.id) == str(d.id) and str(h.get("arg", "")) == str(d.get("arg", "")):
				_act(h)
	elif ev is InputEventScreenDrag and ev.index == 0 and not _down.is_empty():
		accept_event()
		if win.dragging():
			if win.drag_move(ev.position, k, _css):
				_relayout()
			return
		if (ev.position - Vector2(_down.pos)).length() > 8.0 * k:
			_down.moved = true
		if bool(_down.moved) and bool(_down.get("list", false)):
			_scroll = clampf(float(_down.s0) - (ev.position.y - Vector2(_down.pos).y) / (s * k), 0.0, _max_scroll())
			queue_redraw()

func _act(h: Dictionary) -> void :
	var mac = _mac()
	match str(h.id):
		"close":
			close()
			return
		"slot":
			if int(h.arg) == 1 and _shield_locked():
				_toast("A two-handed weapon takes no shield")
			else:
				which = "weapon" if int(h.arg) == 0 else "shield"
				_scroll = 0.0
				_list()
		"clear":
			if mac != null:
				mac.lo_unbind("style:%d" % page, which)
		"item":
			var i: = int(h.arg)
			if i >= 0 and i < _rows.size() and mac != null:
				if which == "shield" and _shield_locked():
					_toast("A two-handed weapon takes no shield")
				else:
					mac.lo_bind("style:%d" % page, which, str(_rows[i][0]))
	queue_redraw()

func _toast(msg: String) -> void :
	if root != null and root.has_method("toast"):
		root.toast(msg)
