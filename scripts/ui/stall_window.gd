extends "res://scripts/ui/party_kit.gd"

































const Db: = preload("res://scripts/ui/item_db.gd")
const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const Fmt: = preload("res://scripts/ui/chat_format.gd")
const DetailScript: = preload("res://scripts/ui/item_detail.gd")

const MAX_ROWS: = 10
const INV_W: = 384.0
const FRAME_S: = 0.6
const ROW_H: = 46.0
const ROW_GAP: = 4.0
const BTN_H: = 32.0
const BUY_W: = 64.0

const COLORS: = [Color("#ffffff"), Color("#e05050"), Color("#e09040"), Color("#e0d060"), Color("#60c060"), Color("#5080d0"), Color("#9060c0"), Color("#404040")]
const MSG: = {"open": "stall.open", "update": "stall.update", "modify": "stall.modify", "close": "stall.close", 
	"enter": "stall.enter", "leave": "stall.leave", "buy": "stall.buy"}


var own = null
var view = null
var boards: = {}
var draft: = {"title": "", "notice": "", "color": 0, "rows": []}


var sel: = -1
var drop_hover: = false
var buy_until: = 0.0
var _enter_pending: = -1
var title_edit: LineEdit
var notice_edit: LineEdit
var price_edit: LineEdit
var detail: Control = null
var _typing: = false
var _kb: = 0.0
var _collapsed: = false
const DOCK_FRAC: = 0.4
const STRIP: = Vector2(46.0, 150.0)

func _ready() -> void :
	super._ready()
	modal = false
	make_list()
	title_edit = make_edit(40, "Enter the name of the stall.")
	title_edit.text_changed.connect( func(t: String):
		if not _typing:
			draft.title = t
			redraw())
	title_edit.text_submitted.connect( func(_t): title_edit.release_focus())
	notice_edit = make_edit(64, "Greeting message (optional)")
	notice_edit.text_changed.connect( func(t: String):
		if not _typing:
			draft.notice = t
			redraw())
	notice_edit.text_submitted.connect( func(_t): notice_edit.release_focus())
	price_edit = make_edit(16, "price", true)
	price_edit.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price_edit.text_changed.connect(_on_price_typed)
	price_edit.text_submitted.connect( func(_t): price_edit.release_focus())
	for e in [title_edit, notice_edit, price_edit]:
		e.focus_entered.connect( func(): set_process(true))
	set_process(false)
	detail = DetailScript.new()
	detail.set("context", {"mode": "auction"})
	add_child(detail)


func mode() -> String:
	if view is Dictionary:
		return "buyer"
	if own is Dictionary and str(own.get("mode", "")) == "selling":
		return "selling"
	return "setup"

func open(_arg = null) -> void :
	if _arg is Dictionary and _arg.get("ownerId") != null:
		browse(int(_arg.ownerId))
		return
	if visible:
		return
	visible = true
	disarm_all()
	sel = -1
	if mode() == "setup" and str(draft.title).strip_edges() == "":
		draft.title = _default_title()
	_sync_edits()
	if mode() == "setup":
		_open_with_inventory()
	_relayout()

func close() -> void :
	if not visible:
		return
	if mode() == "buyer":
		_send(MSG.leave, {})
		view = null
	_finish_close()

func covers(pos: Vector2) -> bool:
	return visible and (_win.has_point(pos) or (detail != null and detail.visible) or p409_close_at(pos))

func hides_hud() -> Array:
	return ["chat", "combat"]

func has_board(id: int) -> bool:
	return boards.has(id)



func browse(owner_id: int) -> void :
	_enter_pending = owner_id
	_send(MSG.enter, {"ownerId": owner_id})

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init", "auth.ok":
			own = null
			view = null
			boards.clear()
			_reset_draft()
			if visible:
				_finish_close()
			return
		"stall.board":
			var id: = int(d.get("id", -1))
			if d.get("stall") is Dictionary:
				boards[id] = d.stall
			else:
				boards.erase(id)
			var mn = root.get("main") if root != null else null
			if mn != null and mn.ents.has(id):
				load("res://scripts/stall_look.gd").sync(mn.ents[id], d.get("stall"), false)
			return
		"stall.own":
			var prev: = str(own.get("mode", "")) if own is Dictionary else ""
			own = d.get("stall") if d.get("stall") is Dictionary else null
			if own is Dictionary:
				if str(own.get("mode", "")) == "edit" and prev != "edit":
					draft = {"title": str(own.get("title", "")), "notice": str(own.get("notice", "")), "color": int(own.get("color", 0)), "rows": []}
					for l in own.get("listings", []):
						if l is Dictionary and l.get("item") is Dictionary:
							draft.rows.append({"bagSlot": int(l.bagSlot), "itemId": str(l.item.get("itemId", "")), "qty": int(l.get("qty", 1)), "price": Db.num(float(l.get("price", 0)))})
					sel = -1
				if not visible and view == null and root != null and root.has_method("open_window"):
					root.open_window("stall")
			else:
				_reset_draft()
				if prev == "selling" and visible:
					_finish_close()
		"stall.view":
			view = d
			_enter_pending = -1
			buy_until = 0.0
			if not visible and root != null and root.has_method("open_window"):
				root.open_window("stall")
		"stall.viewClosed":
			var was_buyer: = view is Dictionary and int(view.get("ownerId", -1)) == int(d.get("ownerId", -2))
			if was_buyer:
				view = null
			var r: = str(d.get("reason", ""))
			var key: = "sys.stall.modify" if r == "modify" else ("sys.stall.range" if r == "range" else ("sys.stall.owner_left" if r == "owner_left" else "sys.stall.closed"))
			if _enter_pending == int(d.get("ownerId", -2)) and r == "range":
				_toast(Fmt.tr_key("err.ERR_STALL_RANGE"))
			else:
				_sys(key)
				if was_buyer:
					_toast(Fmt.tr_key(key))
			_enter_pending = -1
			if was_buyer and visible:
				_finish_close()
				return
		"sys.notice":
			var k2: = str(d.get("key", ""))
			if visible and k2.begins_with("sys.stall."):
				_toast(Fmt.sys_text(d))
			return
		"err":
			var code: = str(d.get("code", ""))
			if visible and (code.begins_with("ERR_STALL") or code in ["ERR_NO_GOLD", "ERR_BAG_FULL", "ERR_VALIDATION"]):
				buy_until = 0.0
				var key2: = str(d.get("key", "")) if d.get("key") != null else ""
				var msg: = Fmt.tr_key(key2) if key2 != "" else ""
				if msg == "":
					msg = Fmt.tr_key("err." + code)
				if msg != "":
					_toast(msg)
			else:
				return
		"inv.update":
			if not visible:
				return
		_:
			return
	_state_changed()

func _reset_draft() -> void :
	draft = {"title": "", "notice": "", "color": 0, "rows": []}
	sel = -1

func _state_changed() -> void :
	if not visible:
		return
	_sync_edits()
	if mode() == "setup":
		var inv = _inv()
		if inv != null and not inv.visible:
			_open_with_inventory()
		_set_card_context(true)
	else:
		_set_card_context(false)
		if mode() == "selling":

			var inv2 = _inv()
			if inv2 != null and inv2.visible and inv2.has_method("close"):
				inv2.close()
	_relayout()

func _sys(key: String, params = null) -> void :
	if root != null and root.get("windows") is Dictionary and root.windows.has("chat"):
		root.windows.chat.on_frame("sys.notice", {"key": key, "params": params if params is Dictionary else {}})

func _default_title() -> String:
	var m = main_node()
	var nm: = str(m.hud.cname) if m != null and m.get("hud") != null else ""
	if nm == "":
		return ""
	return ("%s's stall" % nm).substr(0, 40)


func _inv():
	return root.get("inventory") if root != null else null

func _bag() -> Array:
	var inv = _inv()
	return inv.get("bag") if inv != null and inv.get("bag") is Array else []

func _gold() -> int:
	var inv = _inv()
	return int(inv.get("gold")) if inv != null and inv.get("gold") != null else 0

func _open_with_inventory() -> void :
	var inv = _inv()
	if inv != null and not inv.visible and inv.has_method("open"):
		inv.open()
	var p: = get_parent()
	if inv != null and p != null and inv.get_parent() == p and get_index() > inv.get_index():
		p.move_child(self, inv.get_index())
	_set_card_context(true)

func _set_card_context(on: bool) -> void :
	var inv = _inv()
	var det = inv.get("detail") if inv != null else null
	if det == null or not ("context" in det):
		return
	if on:
		det.context = {"mode": "stall", "act": _card_act}
	elif str(det.context.get("mode", "")) == "stall":
		det.context = {"mode": "personal"}

func _card_act(act: String, v: Dictionary, _q: int) -> void :
	if act == "stall_add" and v.get("ref") is Dictionary and str(v.ref.get("c", "")) == "bag":
		add_bag(int(v.ref.i))

func _finish_close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	drop_hover = false
	release_edits()
	for e in [title_edit, notice_edit, price_edit]:
		e.visible = false
	if detail != null and detail.visible:
		detail.close()
	_set_card_context(false)
	var inv = _inv()
	var inv_open: bool = inv != null and inv.visible
	var saved: Dictionary = (root.get("_win_hud_saved") as Dictionary).duplicate() if root != null and root.get("_win_hud_saved") is Dictionary else {}
	closed.emit()
	if root != null and root.has_method("_p18z_apply"):
		root._p18z_apply()
	elif inv_open and not saved.is_empty() and root != null:
		root.set("_hud_vis_saved", saved)
		var m = main_node()
		if m != null and m.get("hud") != null and m.hud.get("vis") is Dictionary:
			m.hud.vis.chat = false
			m.hud.vis.combat = false
			m.hud.queue_redraw()


static func bound_pet(st) -> bool:
	if not (st is Dictionary):
		return false
	var d: = Db.def(str(st.get("itemId", "")))
	return str(d.get("type", "")) == "petScroll" and st.get("rolls") is Dictionary and (st.rolls.get("petExpiresAt") is float or st.rolls.get("petExpiresAt") is int)


func valid_rows() -> Array:
	var bag: = _bag()
	var out: Array = []
	for r in draft.rows:
		var i: = int(r.bagSlot)
		var st = bag[i] if i >= 0 and i < bag.size() else null
		if st is Dictionary and str(st.get("itemId", "")) == str(r.itemId) and not Db.p288_gift(st):
			out.append([r, st])
	return out

func editable() -> bool:
	return mode() == "setup"

func add_bag(i: int) -> void :
	if not editable():
		return
	var bag: = _bag()
	var st = bag[i] if i >= 0 and i < bag.size() else null
	if not (st is Dictionary):
		return
	if bound_pet(st):
		_sys("sys.stall.pet_bound")
		_toast(Fmt.tr_key("sys.stall.pet_bound"))
		return
	if Db.p288_gift(st):
		_toast("Gift item - cannot be traded or stored")
		return
	for r in draft.rows:
		if int(r.bagSlot) == i and str(r.itemId) == str(st.itemId):
			_toast(Fmt.tr_key("sys.stall.already_listed").split(".")[0] + ".")
			return
	if valid_rows().size() >= MAX_ROWS:
		_toast(Fmt.tr_key("sys.stall.list_full", {"count": MAX_ROWS}))
		return
	var gear: = Db.is_gear(Db.def(str(st.itemId)))
	var row: = {"bagSlot": i, "itemId": str(st.itemId), "qty": 1 if gear else int(st.get("qty", 1)), "price": ""}
	var at: = -1
	for j in draft.rows.size():
		if int(draft.rows[j].bagSlot) == i:
			at = j
	if at >= 0:
		draft.rows[at] = row
	else:
		draft.rows.append(row)
		at = draft.rows.size() - 1
	sel = at
	_sync_edits()
	_relayout()
	scroll_to(content_h)

func _sel_row():
	if sel < 0 or sel >= draft.rows.size():
		return null
	return draft.rows[sel]

func _sel_stack():
	var r = _sel_row()
	if r == null:
		return null
	var bag: = _bag()
	var i: = int(r.bagSlot)
	var st = bag[i] if i >= 0 and i < bag.size() else null
	return st if st is Dictionary and str(st.get("itemId", "")) == str(r.itemId) else null

static func digits_of(s: String) -> int:
	var dg: = ""
	for ch in s:
		if ch >= "0" and ch <= "9":
			dg += ch
	dg = dg.substr(0, 10)
	return int(dg) if dg != "" else 0

func _on_price_typed(t: String) -> void :
	if _typing:
		return
	var r = _sel_row()
	if r == null:
		return
	var n: = digits_of(t)
	var f: = Db.num(n) if t.strip_edges() != "" and n > 0 else ("" if t.strip_edges() == "" else "0")
	r.price = f
	if f != t:
		_typing = true
		price_edit.text = f
		price_edit.caret_column = f.length()
		_typing = false
	redraw()

func _sync_edits() -> void :
	_typing = true
	if title_edit.text != str(draft.title):
		title_edit.text = str(draft.title)
	if notice_edit.text != str(draft.notice):
		notice_edit.text = str(draft.notice)
	var r = _sel_row()
	var pt: = str(r.price) if r != null else ""
	if price_edit.text != pt:
		price_edit.text = pt
	_typing = false


func open_problem() -> String:
	var rows: = valid_rows()
	if str(draft.title).strip_edges() == "":
		return "Enter a stall name."
	if rows.is_empty():
		return Fmt.tr_key("ui.stall.drag_hint") if Fmt.tr_key("ui.stall.drag_hint") != "" else "Drag items from your inventory to list them."
	for rs in rows:
		if digits_of(str(rs[0].price)) < 1:
			return "Every listing needs a price."
	return ""

func send_open() -> void :
	if open_problem() != "":
		return
	var items: Array = []
	for rs in valid_rows():
		var r: Dictionary = rs[0]
		var st: Dictionary = rs[1]
		var gear: = Db.is_gear(Db.def(str(st.itemId)))
		items.append({"bagSlot": int(r.bagSlot), "qty": 1 if gear else clampi(int(r.qty), 1, int(st.get("qty", 1))), "price": digits_of(str(r.price))})
	var body: = {"title": str(draft.title).strip_edges(), "notice": str(draft.notice).strip_edges(), "color": 0, "items": items}
	_send(MSG.update if own is Dictionary else MSG.open, body)
	release_edits()


func _input(ev: InputEvent) -> void :
	if not visible or not editable():
		return
	if not (ev is InputEventScreenDrag or ev is InputEventScreenTouch):
		return
	var inv = _inv()
	var dr = inv.get("_drag") if inv != null and inv.visible else null
	var src_i: = -1
	if dr is Dictionary and not dr.is_empty() and dr.get("src") is Dictionary and str(dr.src.get("c", "")) == "bag":
		src_i = int(dr.src.get("i", -1))
	var hov: = src_i >= 0 and _r(list_rect).has_point(ev.position)
	if ev is InputEventScreenTouch and not ev.pressed:
		if hov:
			add_bag.call_deferred(src_i)
		hov = false
	if hov != drop_hover:
		drop_hover = hov
		redraw()


func _size() -> Vector2:
	if mode() == "selling":
		if _collapsed:
			return STRIP
		return Vector2(clampf(_css.x * DOCK_FRAC, 300.0, 440.0), maxf(200.0, _css.y - 8.0))
	var avail: = _css.x - INV_W - 12.0
	var w: = minf(430.0, avail) if mode() == "setup" and avail >= 340.0 else minf(440.0, _css.x - 8.0)
	return Vector2(w, maxf(200.0, _css.y - 8.0))




func _process(_dt: float) -> void :
	if not visible or not _edit_focus():
		set_process(false)
		_set_kb(0.0)
		return
	var c: = 0.0
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var px: = float(DisplayServer.virtual_keyboard_get_height())
		if px > 0.0:
			var win_h: = float(DisplayServer.window_get_size().y)
			var scr_h: = float(DisplayServer.screen_get_size().y)
			var covered: = maxf(0.0, px - maxf(0.0, scr_h - win_h))
			c = covered * _css.y / maxf(1.0, win_h)
	_set_kb(c)

func _set_kb(c: float) -> void :
	if absf(c - _kb) < 1.0:
		return
	_kb = c
	_relayout()

func _relayout() -> void :
	super._relayout()
	if not visible:
		return
	if mode() == "selling":

		_win.position.x = 4.0 * k
		if _collapsed:
			_win.position.y = roundf((_css.y - H) * 0.5) * k
		if list != null:
			list.visible = not _collapsed
			list.position = _win.position + list_rect.position * k
			list.size = list_rect.size * k
		redraw()
		return
	if list != null and not list.visible:
		list.visible = true
	if mode() == "setup":
		var avail: = _css.x - INV_W
		if avail >= W + 8.0:
			_win.position.x = maxf(4.0, roundf((avail - W) * 0.5)) * k
			_layout()
			if list != null:
				list.position = _win.position + list_rect.position * k
				list.size = list_rect.size * k
			redraw()
	var fb: = _focused_box()
	if _kb > 0.0 and fb.size.x > 0.0:
		_win.position.y = minf(_win.position.y / k, (_css.y - _kb - 6.0) - fb.end.y) * k
		_layout()
		if list != null:
			list.position = _win.position + list_rect.position * k
			list.size = list_rect.size * k
		redraw()

func _focused_box() -> Rect2:
	if price_edit != null and price_edit.visible and price_edit.has_focus():
		return _price_box()
	if title_edit != null and title_edit.visible and title_edit.has_focus():
		return _title_box()
	if notice_edit != null and notice_edit.visible and notice_edit.has_focus():
		return _notice_box()
	return Rect2()

const TITLE_Y: = 44.0
const NOTICE_Y: = 76.0
const COLOR_Y: = 108.0

func _list_top() -> float:
	return TITLE_Y + 34.0

func _footer_h() -> float:
	match mode():
		"setup":
			return (36.0 if _sel_row() != null else 0.0) + BTN_H + 10.0
		"selling":
			var logs: Array = own.get("log", []) if own is Dictionary and own.get("log") is Array else []
			return 20.0 + mini(2, logs.size()) * 15.0 + BTN_H + 10.0
	return 22.0 + BTN_H + 10.0

func _btn_y() -> float:
	return H - 12.0 - BTN_H

func _layout() -> void :
	var lt: = _list_top()
	list_rect = Rect2(14.0, lt, W - 28.0, maxf(ROW_H + 12.0, H - lt - _footer_h() - 12.0 - P28_GREET_H))
	var n: = _rows_n()
	content_h = 6.0 + n * (ROW_H + ROW_GAP) + 22.0
	var setup: = mode() == "setup"
	title_edit.visible = setup and visible
	notice_edit.visible = setup and visible
	if setup and visible:
		place_edit(title_edit, _title_box(), 12.0)
		place_edit(notice_edit, _notice_box(), 11.0)
		for e in [title_edit, notice_edit]:
			_clear_edit_style(e)
	var r = _sel_row()
	price_edit.visible = setup and visible and r != null
	if price_edit.visible:
		place_edit(price_edit, _price_box(), 12.0)
		_clear_edit_style(price_edit)

func _clear_edit_style(e: LineEdit) -> void :
	if OSkin.tex("stall/stl_slot_01") == null:
		return
	for st in ["normal", "read_only", "focus"]:
		var sb: = StyleBoxEmpty.new()
		sb.content_margin_left = 6.0 * k
		sb.content_margin_right = 6.0 * k
		e.add_theme_stylebox_override(st, sb)
	e.add_theme_color_override("font_color", Color.WHITE)

func _title_box() -> Rect2:
	return Rect2(48.0, TITLE_Y, W - 48.0 - 14.0 - (112.0 if mode() == "selling" else 0.0), 28.0)

func _notice_box() -> Rect2:
	return Rect2(48.0, list_rect.end.y + 6.0, W - 48.0 - 14.0, 28.0)

func _editor_y() -> float:
	return _btn_y() - 36.0

func _price_box() -> Rect2:
	return Rect2(146.0, _editor_y() + 2.0, 126.0, 26.0)

func _rows_n() -> int:
	match mode():
		"setup": return draft.rows.size()
		"selling": return (own.get("listings", []) as Array).size() if own.get("listings") is Array else 0
		"buyer": return (view.get("listings", []) as Array).size() if view.get("listings") is Array else 0
	return 0

func _row_rect(i: int) -> Rect2:
	var w: = list_rect.size.x - 12.0 - 6.0
	if mode() == "buyer":
		w -= BUY_W + 6.0
	return Rect2(list_rect.position.x + 6.0, list_rect.position.y + 6.0 + i * (ROW_H + ROW_GAP), w, ROW_H)


func button(r: Rect2, id: String, label: String, variant: = "", disabled: = false, fs: = 12.0) -> void :
	if OSkin.tex("common/com_button") == null:
		super.button(r, id, label, variant, disabled, fs)
		return
	var down: = _down == id and not disabled
	OSkin.button(_ci, _rc(r), fit(label, fs, 700, r.size.x - 8.0), "disable" if disabled else ("press" if down else ""), fs * k, 
		Color(1.0, 0.62, 0.55) if variant == "danger" else Color.WHITE)
	hit_add(r, ("x:" + id) if disabled else id)


func _draw_window() -> void :
	var m: = mode()
	if m == "selling" and _collapsed:

		if not OSkin.frame9(_ci, _rc(Rect2(0, 0, W, H)), "frame/mframe_wnd_", FRAME_S * k, "common/com_bg_tile_a"):
			box(Rect2(0, 0, W, H), 6.0, Color(0, 0, 0, 0.6), Color(1, 1, 1, 0.2))
		_icon_art(Rect2((W - 28.0) * 0.5, 14.0, 28.0, 28.0), "stall/stl_titlebutton")
		_icon_art(Rect2((W - 20.0) * 0.5, 52.0, 20.0, 20.0), "stall/stl_condition_icon_01")
		button(Rect2(6.0, H - 40.0, W - 12.0, 30.0), "expand", ">")
		hit_add(Rect2(0.0, 0.0, W, H - 44.0), "expand")
		return
	var title: = "Stall"
	if not OSkin.frame9(_ci, _rc(Rect2(0, 0, W, H)), "frame/mframe_wnd_", FRAME_S * k, "common/com_bg_tile_a"):
		chrome(title)
	else:
		var sc: = 16.5 * FRAME_S
		txt(Vector2(16.0, sc + 12.0 * 0.36), title, 12.0, OSkin.TITLE_TEXT, 700)
		OSkin.art_button(_ci, _rc(Rect2(W - 30.0, sc - 8.0, 16.0, 16.0)), "common/com_windowclose", _down == "close")
		p409_close_hit(Rect2(W - 30.0, sc - 8.0, 16.0, 16.0), Rect2(W - 46.0, 0.0, 42.0, 34.0))
	if m == "selling":
		button(Rect2(W - 84.0, 6.0, 30.0, 22.0), "collapse", "<")

	_icon_art(Rect2(14.0, TITLE_Y, 28.0, 28.0), "stall/stl_titlebutton")
	var tb: = _title_box()
	_slot_box(tb, "stall/stl_slot_01")
	var t_str: = ""
	match m:
		"buyer": t_str = str(view.get("title", ""))
		"selling": t_str = str(own.get("title", ""))
	if m != "setup":
		txt(Vector2(tb.position.x + 8.0, UiTheme.baseline(tb.position.y, tb.size.y, 12.0)), fit(t_str, 12.0, 700, tb.size.x - 16.0), 12.0, Color.WHITE, 700)
	if m == "selling":

		var sr: = Rect2(W - 14.0 - 106.0, TITLE_Y + 2.0, 106.0, 24.0)
		_slot_box(sr, "stall/stl_slot_04")
		_icon_art(Rect2(sr.position.x + 3.0, sr.position.y + 2.0, 20.0, 20.0), "stall/stl_condition_icon_01")
		txt(Vector2(sr.position.x + 26.0, UiTheme.baseline(sr.position.y, sr.size.y, 10.5)), "Operating", 10.5, OSkin.TITLE_TEXT, 700)

	var nb: = _notice_box()
	_icon_art(Rect2(14.0, nb.position.y, 28.0, 28.0), "stall/stl_wordbutton")
	_slot_box(nb, "stall/stl_slot_03")
	if m != "setup":
		var ntxt: = ""
		if m == "buyer":
			ntxt = str(view.get("notice", ""))
			if ntxt == "":
				ntxt = p28_default_msg(str(view.get("ownerName", "")))
		else:
			ntxt = str(own.get("notice", ""))
			if ntxt == "":
				var mm = main_node()
				ntxt = p28_default_msg(str(mm.hud.cname) if mm != null and mm.get("hud") != null else "")
		txt(Vector2(nb.position.x + 8.0, UiTheme.baseline(nb.position.y, nb.size.y, 11.0)), fit(ntxt, 11.0, 400, nb.size.x - 16.0), 11.0, Color(0.9, 0.9, 0.9), 400)


	if not OSkin.frame9(_ci, _rc(list_rect.grow(3.0)), "frame/equip_window_", 0.6 * k, "common/com_bg_tile_d"):
		box(list_rect, 6.0, Color(0, 0, 0, 0.35), Color(1, 1, 1, 0.16))
	if drop_hover:
		_ci.draw_rect(_rc(list_rect), Color(0.3, 0.55, 1.0, 0.12))
		OSkin.select_frame(_ci, _rc(list_rect))
	match m:
		"setup": _draw_setup_footer()
		"selling": _draw_selling_footer()
		"buyer": _draw_buyer_footer()

func _slot_box(r: Rect2, key: String) -> void :
	var t: = OSkin.tex(key)
	if t == null:
		box(r, 4.0, Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.2))
		return
	OSkin.nine(_ci, _rc(r), t, Rect2(4, 4, 4, 4), r.size.y / t.get_height() * k)

func _icon_art(r: Rect2, key: String) -> void :
	var t: = OSkin.tex(key)
	if t != null:
		_ci.draw_texture_rect(t, _rc(r), false)

func _draw_colors() -> void :
	var y: = COLOR_Y
	txt(Vector2(14.0, UiTheme.baseline(y, 24.0, 10.5)), "Color", 10.5, OSkin.TITLE_TEXT, 700)
	var x: = 58.0
	var sel_t: = OSkin.tex("stall/stl_color_select")
	for i in COLORS.size():
		var r: = Rect2(x + i * 32.0, y, 28.0, 24.0)
		var sw: = r.grow(-3.0)
		box(sw, 2.0, COLORS[i], Color(0, 0, 0, 0.8), 1.0)
		if int(draft.color) == i:
			if sel_t != null:
				_ci.draw_texture_rect(sel_t, _rc(r.grow(-1.0)), false)
			else:
				box(r, 3.0, Color(0, 0, 0, 0), Color.WHITE, 1.5)
		hit_add(r, "color:%d" % i)

func _draw_setup_footer() -> void :
	var r = _sel_row()
	if r != null:
		var st = _sel_stack()
		var y: = _editor_y()
		var gear: bool = st != null and Db.is_gear(Db.def(str(st.itemId)))
		txt(Vector2(14.0, UiTheme.baseline(y, 30.0, 10.5)), "Qty", 10.5, OSkin.TITLE_TEXT, 700)
		button(Rect2(38.0, y + 1.0, 28.0, 28.0), "qdec", "−", "", gear or int(r.qty) <= 1, 14.0)
		txt(Vector2(66.0, UiTheme.baseline(y, 30.0, 12.0)), str(int(r.qty)), 12.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, 42.0)
		var maxq: = int(st.get("qty", 1)) if st != null else 1
		button(Rect2(108.0, y + 1.0, 28.0, 28.0), "qinc", "+", "", gear or int(r.qty) >= mini(maxq, 1000), 14.0)
		var pb: = _price_box()
		var eb: = OSkin.tex("exchange/exc_box")
		if eb != null:
			OSkin.nine(_ci, _rc(pb), eb, Rect2(3, 3, 3, 3), k)
		txt(Vector2(pb.end.x + 5.0, UiTheme.baseline(y, 30.0, 10.5)), "Gold", 10.5, Color.WHITE, 400)
		button(Rect2(W - 14.0 - 76.0, y + 1.0, 76.0, 28.0), "remove", "Remove", "", false, 11.0)
	var by: = _btn_y()
	var problem: = open_problem()
	var bw: = 130.0
	if own is Dictionary:
		button(Rect2(W * 0.5 - bw - 5.0, by, bw, BTN_H), "open", "Open stall", "primary", problem != "")
		confirm_button(Rect2(W * 0.5 + 5.0, by, bw, BTN_H), "close_stall", "Close stall", "Close it?")
	else:
		button(Rect2((W - bw) * 0.5, by, bw, BTN_H), "open", "Open stall", "primary", problem != "")

func _draw_selling_footer() -> void :
	var y: = list_rect.end.y + 6.0 + P28_GREET_H
	txt(Vector2(14.0, UiTheme.baseline(y, 18.0, 11.0)), "Earned this session:", 11.0, OSkin.TITLE_TEXT, 700)
	txt(Vector2(14.0, UiTheme.baseline(y, 18.0, 11.0)), "%s Gold" % Db.num(float(own.get("earned", 0))), 11.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_RIGHT, W - 28.0)
	var logs: Array = own.get("log", []) if own.get("log") is Array else []
	var ly: = y + 20.0
	for i in mini(2, logs.size()):
		var l = logs[logs.size() - 1 - i]
		if not (l is Dictionary):
			continue
		var s: = "%s bought %s ×%d — %s" % [str(l.get("buyer", "")), str(l.get("itemName", "")), int(l.get("qty", 1)), Db.num(float(l.get("price", 0)))]
		txt(Vector2(14.0, UiTheme.baseline(ly, 15.0, 10.0)), fit(s, 10.0, 400, W - 28.0), 10.0, Color(0.85, 0.85, 0.85), 400)
		ly += 15.0
	var by: = _btn_y()
	var bw: = 130.0
	button(Rect2(W * 0.5 - bw - 5.0, by, bw, BTN_H), "modify", "Modify stall")
	confirm_button(Rect2(W * 0.5 + 5.0, by, bw, BTN_H), "close_stall", "Close stall", "Close it?")

func _draw_buyer_footer() -> void :
	var y: = list_rect.end.y + 6.0 + P28_GREET_H
	var g: = OSkin.tex("common/msgbox_gold_icon")
	if g != null:
		_ci.draw_texture_rect(g, _rc(Rect2(12.0, y, 18.0, 18.0)), false)
	txt(Vector2(34.0, UiTheme.baseline(y, 18.0, 11.0)), "Your gold:  %s" % Db.num(float(_gold())), 11.0, Color.WHITE, 700)
	var bw: = 130.0
	button(Rect2((W - bw) * 0.5, _btn_y(), bw, BTN_H), "close", "Close")


func _draw_list() -> void :
	var m: = mode()
	var gender: = _gender()
	var rows: Array = []
	match m:
		"setup":
			var bag: = _bag()
			for i in draft.rows.size():
				var r: Dictionary = draft.rows[i]
				var bi: = int(r.bagSlot)
				var st = bag[bi] if bi >= 0 and bi < bag.size() else null
				if not (st is Dictionary) or str(st.get("itemId", "")) != str(r.itemId):
					st = null
				var pr: = str(r.price)
				rows.append([st, int(r.qty), pr if pr != "" else "price?", digits_of(pr), "row:%d" % i])
		"selling", "buyer":
			var src: Dictionary = own if m == "selling" else view
			var ls: Array = src.get("listings", []) if src.get("listings") is Array else []
			for i in ls.size():
				var l = ls[i]
				if not (l is Dictionary):
					continue
				rows.append([l.get("item") if l.get("item") is Dictionary else null, int(l.get("qty", 1)), Db.num(float(l.get("price", 0))), int(l.get("price", 0)), "card:%d" % i])
	for i in rows.size():
		var rr: = _row_rect(i)
		_draw_row(rr, rows[i], gender, m == "setup" and i == sel)
		hit_add(rr, str(rows[i][4]))
		if m == "buyer":
			var price: = int(rows[i][3])
			var ls2: Array = view.listings
			var bslot: = int(ls2[i].get("bagSlot", -1)) if ls2[i] is Dictionary else -1
			var busy: = buy_until > Time.get_ticks_msec()
			var poor: = _gold() < price
			var bb: = Rect2(rr.end.x + 6.0, rr.position.y + (ROW_H - 30.0) * 0.5, BUY_W, 30.0)
			confirm_button(bb, "buy:%d" % bslot, "Buy", "Pay?", "primary", busy or poor, 11.0)
	var hint: = ""
	match m:
		"setup":
			hint = "Drag items from your inventory, or tap one and Add to Stall." if rows.is_empty() else ("%d more slot%s" % [MAX_ROWS - rows.size(), "" if MAX_ROWS - rows.size() == 1 else "s"] if rows.size() < MAX_ROWS else "")
		"selling":
			hint = "All items sold." if rows.is_empty() else ""
		"buyer":
			hint = "Everything is sold out." if rows.is_empty() else ""
	if hint != "":
		var hy: = list_rect.position.y + 6.0 + rows.size() * (ROW_H + ROW_GAP)
		txt(Vector2(list_rect.position.x, UiTheme.baseline(hy, 20.0, 10.5)), hint, 10.5, Color(0.72, 0.72, 0.74), 400, HORIZONTAL_ALIGNMENT_CENTER, list_rect.size.x)

func _draw_row(r: Rect2, row: Array, gender: String, selected: bool) -> void :
	var st = row[0]
	var t: = OSkin.tex("stall/stl_slot_02" if st != null else "stall/stl_slot_05")
	var sc: = r.size.y / 44.0
	if t != null:
		OSkin.nine(_ci, _rc(r), t, Rect2(40, 0, 26, 0), sc * k)
	else:
		box(r, 4.0, Color(0.06, 0.06, 0.07, 0.95), Color(1, 1, 1, 0.16))
	var ir: = Rect2(r.position + Vector2(4.0, 4.0) * sc, Vector2(32.0, 32.0) * sc)
	if st is Dictionary:
		var iid: = str(st.get("itemId", ""))
		var tex: = plain_tex(Db.icon_tex(iid, gender))
		if tex != null:
			_ci.draw_texture_rect(tex, _rc(ir), false)
		p397_seal(_rc(ir), iid)
		OSkin.item_marks(_ci, _rc(ir), iid, st, Db.def(iid), false)
		var nm: = str(Db.def(iid).get("name", iid))
		if int(st.get("plus", 0)) > 0 and not Db.is_avatar(iid, Db.def(iid)):
			nm += " (+%d)" % int(st.plus)
		var nx: = r.position.x + 46.0 * sc
		txt(Vector2(nx, UiTheme.baseline(r.position.y + 1.0, 20.0 * sc, 10.5)), fit(nm, 10.5, 700, r.end.x - 28.0 * sc - nx), 10.5, Color.WHITE, 700)
	else:
		txt(Vector2(r.position.x + 46.0 * sc, UiTheme.baseline(r.position.y + 1.0, 20.0 * sc, 10.5)), "(item moved)", 10.5, Color(0.6, 0.6, 0.62), 400)

	var by: = r.position.y + 25.0 * sc
	var bh: = 14.0 * sc
	txt(Vector2(r.position.x + 42.0 * sc, UiTheme.baseline(by, bh, 10.0)), "×%d" % int(row[1]), 10.0, Color.WHITE, 400, HORIZONTAL_ALIGNMENT_CENTER, 42.0 * sc)
	var pw: = r.end.x - 26.0 * sc - (r.position.x + 86.0 * sc)
	var pcol: = Color.WHITE if int(row[3]) > 0 else Color(1.0, 0.55, 0.5)
	txt(Vector2(r.position.x + 86.0 * sc, UiTheme.baseline(by, bh, 10.5)), str(row[2]), 10.5, pcol, 700, HORIZONTAL_ALIGNMENT_RIGHT, pw - 6.0)
	if selected:
		OSkin.select_frame(_ci, _rc(ir))
		box(r, 3.0, Color(1, 1, 1, 0.05), Color(0.55, 0.75, 1.0, 0.8), 1.0)

func _gender() -> String:
	var inv = _inv()
	if inv != null and inv.get("me") is Dictionary:
		return str(inv.me.get("gender", "male"))
	return "male"


func _on_tap(id: String) -> void :
	match id:
		"collapse", "expand":
			_collapsed = id == "collapse"
			_relayout()
			return
		"close":
			if mode() != "buyer" and own is Dictionary:
				_send(MSG.close, {})
			close()
			return
		"open":
			send_open()
			return
		"x:open":
			_toast(open_problem())
			return
		"close_stall":
			if confirm_tap("close_stall"):
				_send(MSG.close, {})
			return
		"modify":
			_send(MSG.modify, {})
			return
		"qdec", "qinc":
			var r = _sel_row()
			var st = _sel_stack()
			if r != null and st != null:
				r.qty = clampi(int(r.qty) + (1 if id == "qinc" else -1), 1, mini(int(st.get("qty", 1)), 1000))
				redraw()
			return
		"x:qdec", "x:qinc":
			var st2 = _sel_stack()
			if st2 != null and Db.is_gear(Db.def(str(st2.itemId))):
				_toast("Equipment sells as a single piece.")
			return
		"remove":
			if sel >= 0 and sel < draft.rows.size():
				draft.rows.remove_at(sel)
			sel = -1
			_sync_edits()
			_relayout()
			return
	if id.begins_with("color:"):
		draft.color = clampi(int(id.substr(6)), 0, COLORS.size() - 1)
		redraw()
	elif id.begins_with("row:"):
		var i: = int(id.substr(4))
		sel = -1 if sel == i else i
		_sync_edits()
		_relayout()
	elif id.begins_with("card:"):
		var i2: = int(id.substr(5))
		var src = own if mode() == "selling" else view
		var ls: Array = src.get("listings", []) if src is Dictionary and src.get("listings") is Array else []
		if i2 >= 0 and i2 < ls.size() and ls[i2] is Dictionary and ls[i2].get("item") is Dictionary and detail != null:
			var inv = _inv()
			detail.set("me", inv.me if inv != null and inv.get("me") is Dictionary else {})
			detail.open({"c": "bag", "i": int(ls[i2].get("bagSlot", 0))}, ls[i2].item)
			move_child(detail, -1)
	elif id.begins_with("buy:"):
		var bslot: = int(id.substr(4))
		if confirm_tap(id) and view is Dictionary and buy_until <= Time.get_ticks_msec():
			buy_until = Time.get_ticks_msec() + 2000.0
			_send(MSG.buy, {"ownerId": int(view.get("ownerId", -1)), "bagSlot": bslot})
			get_tree().create_timer(2.05).timeout.connect(redraw)
	elif id.begins_with("x:buy:"):
		_toast("Not enough gold." if buy_until <= Time.get_ticks_msec() else "Buying…")

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		if detail != null and detail.visible:
			detail.close()
		else:
			close()
		get_viewport().set_input_as_handled()



const P28_GREET_H: = 40.0

static func p28_default_msg(owner_name: String) -> String:
	return "Welcome to [%s]'s stall." % owner_name if owner_name != "" else ""
