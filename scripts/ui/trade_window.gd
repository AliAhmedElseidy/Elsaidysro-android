extends "res://scripts/ui/party_kit.gd"






























































const PromptScript: = preload("res://scripts/ui/trade_prompt.gd")
const Db: = preload("res://scripts/ui/item_db.gd")
const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const FRAME_S: = 0.6
const LOCK_TINT: = Color(0.62, 0.1, 0.08, 0.32)

const SLOTS: = 12
const COLS: = 4
const CELL: = 42.0
const CELL_GAP: = 4.0
const WHOLE_STACK: = 10000
const GOLD_DIGITS: = 13
const INV_W: = 384.0
const PANE_Y: = 42.0
const PANE_H: = 204.0
const BTN_H: = 32.0
const ATTACH_MS: = 5000.0


var incoming = null
var session = null
var seq: = 0
var gold_req = null
var rollback_tick: = 0


var prompt: Control = null
var gold_edit: LineEdit
var sel: = {}
var drop_hover: = false
var confirmed_rev: = -1
var _shown_gold: = -1
var _shown_seq: = -1
var _typing: = false
var _cancel_timer: SceneTreeTimer = null
var _q_local: = 0

func _ready() -> void :
	super._ready()
	modal = false
	gold_edit = make_edit(GOLD_DIGITS + 4, "0", true)
	gold_edit.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold_edit.select_all_on_focus = true
	gold_edit.text_changed.connect(_on_gold_typed)
	gold_edit.text_submitted.connect( func(_t): gold_edit.release_focus())
	gold_edit.focus_exited.connect( func(): set_gold(false))
	prompt = PromptScript.new()
	prompt.set("gw", self)
	prompt.set("root", root)
	var host: Node = root if root is Node else get_parent()
	if host != null:
		( func(): host.add_child(prompt)).call_deferred()


func open(_arg = null) -> void :
	if visible or not (session is Dictionary):
		return
	visible = true
	disarm_all()
	sel = {}
	_relayout()


func close() -> void :
	if not visible:
		return
	if session is Dictionary:
		_send("trade.cancel", {})
	_finish_close()

func covers(pos: Vector2) -> bool:
	return visible and (_win.has_point(pos) or p409_close_at(pos))

func hides_hud() -> Array:
	return ["chat", "combat"]

func overlay_covers(pos: Vector2) -> bool:
	return prompt != null and prompt.covers_point(pos)

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"trade.incoming":
			incoming = d
		"trade.update":
			_on_update(d)
		"trade.close":
			_clear()
			var r: = str(d.get("reason", ""))
			if r != "completed":
				_sys("sys.trade.declined" if r == "declined" else ("sys.trade.partner_left" if r == "partner_left" else "sys.trade.cancelled"))
			if visible:
				_finish_close()
		"err":

			if d.get("q") != null and gold_req is Dictionary and int(gold_req.q) == int(d.q):
				gold_req = null
				rollback_tick += 1
				_sync_gold_field(true)
		"auth.ok":
			_clear()
			if visible:
				_finish_close()
		_:
			return
	_state_changed()

func _on_update(d: Dictionary) -> void :
	var gr = gold_req
	var was_open: = session is Dictionary
	session = d
	incoming = null
	if not was_open:
		seq += 1
	if gr is Dictionary and int(d.get("self", {}).get("gold", -1)) == int(gr.gold):
		gold_req = null
		var other: Dictionary = d.get("other", {})
		var same: = int(other.get("gold", 0)) == int(gr.otherGold) and (other.get("items", []) as Array).size() == int(gr.otherItems)
		if bool(gr.approveAfter) and not bool(d.get("self", {}).get("approved", false)) and same:
			_send("trade.approve", {"rev": int(d.get("rev", 0))})
	if confirmed_rev != int(d.get("rev", -2)) or not both_approved():
		confirmed_rev = -1
	if sel.get("side") == "self" and int(sel.get("i", -1)) >= self_items().size():
		sel = {}
	_sync_gold_field(false)
	_open_with_inventory()

func _clear() -> void :
	incoming = null
	session = null
	gold_req = null
	seq += 1
	sel = {}
	drop_hover = false
	confirmed_rev = -1

func _state_changed() -> void :
	if visible:
		_relayout()
	if prompt != null:
		prompt.call("refresh")

func _sys(key: String) -> void :
	if root != null and root.get("windows") is Dictionary and root.windows.has("chat"):
		root.windows.chat.on_frame("sys.notice", {"key": key})


func _inv():
	return root.get("inventory") if root != null else null

func _open_with_inventory() -> void :
	if not visible:
		if root != null and root.has_method("open_window"):
			root.open_window("trade")
		else:
			open()
	var inv = _inv()
	if inv != null and not inv.visible and inv.has_method("open"):
		inv.open()


	var p: = get_parent()
	if inv != null and p != null and inv.get_parent() == p and get_index() > inv.get_index():
		p.move_child(self, inv.get_index())
	_set_card_context(true)
	_relayout()




func _set_card_context(on: bool) -> void :
	var inv = _inv()
	var det = inv.get("detail") if inv != null else null
	if det == null or not ("context" in det):
		return
	if on:
		det.context = {"mode": "trade", "act": _card_act}
	elif str(det.context.get("mode", "")) == "trade":
		det.context = {"mode": "personal"}

func _card_act(act: String, v: Dictionary, _q: int) -> void :
	if act == "offer" and v.get("ref") is Dictionary and str(v.ref.get("c", "")) == "bag":
		offer(int(v.ref.i))



func _finish_close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	drop_hover = false
	release_edits()
	gold_edit.visible = false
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


func self_side() -> Dictionary:
	return session.get("self", {}) if session is Dictionary and session.get("self") is Dictionary else {}

func other_side() -> Dictionary:
	return session.get("other", {}) if session is Dictionary and session.get("other") is Dictionary else {}

func self_items() -> Array:
	var s: = self_side()
	return s.get("items", []) if s.get("items") is Array else []

func other_items() -> Array:
	var o: = other_side()
	return o.get("items", []) if o.get("items") is Array else []

func approved() -> bool:
	return bool(self_side().get("approved", false))

func both_approved() -> bool:
	return approved() and bool(other_side().get("approved", false))

func rev() -> int:
	return int(session.get("rev", 0)) if session is Dictionary else 0

func partner() -> String:
	return str(session.get("partnerName", "")) if session is Dictionary else ""


static func g7(s: String) -> int:
	var digits: = ""
	for ch in s:
		if ch >= "0" and ch <= "9":
			digits += ch
	digits = digits.substr(0, GOLD_DIGITS)
	return int(digits) if digits != "" else 0




func _sync_gold_field(force: bool) -> void :
	var g: = int(self_side().get("gold", 0))
	if force or g != _shown_gold or seq != _shown_seq:
		_shown_gold = g
		_shown_seq = seq
		_typing = true
		gold_edit.text = Db.num(g)
		_typing = false


func _on_gold_typed(t: String) -> void :
	if _typing:
		return
	var n: = g7(t)
	var f: = Db.num(n) if t.strip_edges() != "" else ""
	if f != t:
		_typing = true
		gold_edit.text = f
		gold_edit.caret_column = f.length()
		_typing = false
	redraw()


func set_gold(approve_after: bool) -> bool:
	if not visible or not (session is Dictionary) or approved():
		return false
	var n: = g7(gold_edit.text)
	if n == int(self_side().get("gold", 0)):
		return false
	var q: = _send_q("trade.setGold", {"gold": n})
	gold_req = {"q": q, "gold": n, "approveAfter": approve_after, "sentAt": Time.get_ticks_msec(), 
		"otherGold": int(other_side().get("gold", 0)), "otherItems": other_items().size()}
	return true


func _send_q(t: String, d: Dictionary) -> int:
	_send(t, d)
	var net: = get_node_or_null("/root/Net")
	if net != null and not bool(net.get("bridge_mode")):
		return int(net.get("_q"))
	_q_local += 1
	return - _q_local


func approve_pressed() -> void :
	if not (session is Dictionary) or approved():
		return
	var typed: = g7(gold_edit.text)
	if gold_req is Dictionary and Time.get_ticks_msec() - float(gold_req.sentAt) < ATTACH_MS:
		gold_req.approveAfter = true
	elif typed == int(self_side().get("gold", 0)):
		_send("trade.approve", {"rev": rev()})
	else:
		set_gold(true)



static func bound_pet(st) -> bool:
	if not (st is Dictionary):
		return false
	var d: = Db.def(str(st.get("itemId", "")))
	return str(d.get("type", "")) == "petScroll" and st.get("rolls") is Dictionary and (st.rolls.get("petExpiresAt") is float or st.rolls.get("petExpiresAt") is int)

func accepts_bag(i: int) -> bool:
	if not (session is Dictionary) or approved():
		return false
	var inv = _inv()
	var bag: Array = inv.get("bag") if inv != null and inv.get("bag") is Array else []
	var st = bag[i] if i >= 0 and i < bag.size() else null
	return st == null or not (bound_pet(st) or Db.p288_gift(st))

func offer(bag_slot: int) -> void :
	if not accepts_bag(bag_slot):
		return
	_send("trade.offerItem", {"bagSlot": bag_slot, "qty": WHOLE_STACK})

func retract(bag_slot: int) -> void :
	if session is Dictionary and not approved():
		_send("trade.retract", {"bagSlot": bag_slot})
		sel = {}
		redraw()


func own_pane_has(pos: Vector2) -> bool:
	return visible and _r(_pane_rect(0)).has_point(pos)



func _input(ev: InputEvent) -> void :
	if not visible or not (session is Dictionary):
		return
	if not (ev is InputEventScreenDrag or ev is InputEventScreenTouch):
		return
	var inv = _inv()
	var dr = inv.get("_drag") if inv != null and inv.visible else null
	var src_i: = -1
	if dr is Dictionary and not dr.is_empty() and dr.get("src") is Dictionary and str(dr.src.get("c", "")) == "bag":
		src_i = int(dr.src.get("i", -1))
	var hov: = src_i >= 0 and accepts_bag(src_i) and own_pane_has(ev.position)
	if ev is InputEventScreenTouch and not ev.pressed:
		if hov:
			offer(src_i)
		elif src_i >= 0 and own_pane_has(ev.position) and Db.p288_gift(_inv_bag_at(src_i)):
			_toast("Gift item - cannot be traded or stored")
		hov = false
	if hov != drop_hover:
		drop_hover = hov
		redraw()


func _size() -> Vector2:
	var avail: = _css.x - INV_W - 12.0
	var w: = minf(420.0, avail) if avail >= 330.0 else minf(420.0, _css.x - 8.0)
	return Vector2(w, minf(_css.y - 8.0, PANE_Y + PANE_H + 6.0 + 26.0 + 8.0 + BTN_H + 12.0))

func _relayout() -> void :
	super._relayout()
	if not visible:
		return

	var avail: = _css.x - INV_W
	if avail >= W + 8.0:
		var x: = maxf(4.0, roundf((avail - W) * 0.5))
		_win.position.x = x * k
		_layout()
		redraw()

func _pane_rect(side: int) -> Rect2:
	var pw: = (W - 24.0 - 8.0) * 0.5
	return Rect2(12.0 + side * (pw + 8.0), PANE_Y, pw, PANE_H)

func _cell_rect(side: int, i: int) -> Rect2:
	var p: = _pane_rect(side)
	var gw: = COLS * CELL + (COLS - 1) * CELL_GAP
	var x0: = p.position.x + (p.size.x - gw) * 0.5
	return Rect2(x0 + (i % COLS) * (CELL + CELL_GAP), p.position.y + 28.0 + (i / COLS) * (CELL + CELL_GAP), CELL, CELL)

func _gold_row_y() -> float:
	return PANE_Y + 28.0 + 3.0 * CELL + 2.0 * CELL_GAP + 8.0

func _info_y() -> float:
	return PANE_Y + PANE_H + 6.0

func _actions_y() -> float:
	return _info_y() + 26.0 + 8.0

func _layout() -> void :
	gold_edit.visible = visible and session is Dictionary
	if gold_edit.visible:
		var p: = _pane_rect(0)
		if OSkin.tex("exchange/exc_box") != null:
			place_edit(gold_edit, _gold_box(p), 12.0)
			for st in ["normal", "read_only", "focus"]:
				var e: = StyleBoxEmpty.new()
				e.content_margin_left = 6.0 * k
				e.content_margin_right = 6.0 * k
				gold_edit.add_theme_stylebox_override(st, e)
			gold_edit.add_theme_color_override("font_color", Color.WHITE)
		else:
			place_edit(gold_edit, Rect2(p.end.x - 8.0 - 120.0, _gold_row_y(), 120.0, 28.0), 12.0)
		gold_edit.editable = not approved()
		gold_edit.modulate.a = 0.5 if approved() else 1.0


func _gold_box(p: Rect2) -> Rect2:
	return Rect2(p.position.x + 34.0, _gold_row_y() + 3.0, p.size.x - 34.0 - 42.0, 22.0)

func _money_btn(p: Rect2) -> Rect2:
	return Rect2(p.position.x + 9.0, _gold_row_y() + 4.0, 20.0, 20.0)


func button(r: Rect2, id: String, label: String, variant: = "", disabled: = false, fs: = 12.0) -> void :
	if OSkin.tex("common/com_button") == null:
		super.button(r, id, label, variant, disabled, fs)
		return
	var down: = _down == id and not disabled
	OSkin.button(_ci, _rc(r), fit(label, fs, 700, r.size.x - 8.0), "disable" if disabled else ("press" if down else ""), fs * k, 
		Color(1.0, 0.62, 0.55) if variant == "danger" else Color.WHITE)
	hit_add(r, ("x:" + id) if disabled else id)

func _chrome_orig(title: String) -> bool:
	OSkin.frame9(_ci, _rc(Rect2(0, 0, W, H)), "frame/mframe_wnd_", FRAME_S * k, "common/com_bg_tile_a")
	var sc: = 16.5 * FRAME_S
	txt(Vector2(16.0, sc + 12.0 * 0.36), title, 12.0, OSkin.TITLE_TEXT, 700)
	var cr: = Rect2(W - 30.0, sc - 8.0, 16.0, 16.0)
	OSkin.art_button(_ci, _rc(cr), "common/com_windowclose", _down == "close")
	p409_close_hit(cr, Rect2(W - 46.0, 0.0, 42.0, 34.0))
	return true


func _draw_window() -> void :
	_chrome_orig("Exchange")
	if not (session is Dictionary):
		return
	var me: = self_side()
	var ot: = other_side()
	_draw_pane(0, "You", bool(me.get("approved", false)), self_items())
	_draw_pane(1, partner(), bool(ot.get("approved", false)), p138_other_shown())

	var gy: = _gold_row_y()
	var p0: = _pane_rect(0)
	var p1: = _pane_rect(1)
	if OSkin.tex("exchange/exc_box") != null:


		var eb: = OSkin.tex("exchange/exc_box")
		for side in 2:
			var pp: = p0 if side == 0 else p1
			OSkin.art_button(_ci, _rc(_money_btn(pp)), "common/com_moneybutton" if side == 0 and not approved() else "common/com_moneybutton_disable", side == 0 and _down == "gold")
			OSkin.nine(_ci, _rc(_gold_box(pp)), eb, Rect2(3, 3, 3, 3), k)
			txt(Vector2(pp.end.x - 38.0, UiTheme.baseline(gy, 28.0, 11.0)), "Gold", 11.0, Color.WHITE, 400)
		hit_add(_money_btn(p0).grow(8.0), "gold")
		var ob: = _gold_box(p1)
		txt(Vector2(ob.position.x + 6.0, UiTheme.baseline(ob.position.y, ob.size.y, 12.0)), Db.num(float(ot.get("gold", 0)) if p138_partner_locked() else 0.0), 12.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_RIGHT, ob.size.x - 12.0)
	else:
		txt(Vector2(p0.position.x + 8.0, UiTheme.baseline(gy, 28.0, 12.0)), "Gold:", 12.0, UiTheme.TEXT_DIM)
		txt(Vector2(p1.position.x + 8.0, UiTheme.baseline(gy, 28.0, 12.0)), "Gold:", 12.0, UiTheme.TEXT_DIM)
		txt(Vector2(p1.position.x + 8.0, UiTheme.baseline(gy, 28.0, 12.0)), "%sg" % Db.num(float(ot.get("gold", 0)) if p138_partner_locked() else 0.0), 12.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_RIGHT, p1.size.x - 16.0)

	var iy: = _info_y()
	OSkin.frame9(_ci, _rc(Rect2(10.0, iy - 2.0, W - 20.0, 30.0)), "frame/frame_msg_", k, "", Color(0, 0, 0, 0.92))
	var info: = _sel_stack()
	var tx: = 14.0
	var tw_max: = W - 28.0
	if not info.is_empty():
		if sel.get("side") == "self" and not approved():
			button(Rect2(W - 12.0 - 88.0, iy, 88.0, 26.0), "retract", "Retract", "", false, 11.0)
			tw_max -= 96.0
		txt(Vector2(tx, UiTheme.baseline(iy, 26.0, 12.0)), fit(stack_label(info), 12.0, 700, tw_max), 12.0, UiTheme.TEXT, 700)
	elif confirmed_rev == rev() and both_approved():
		txt(Vector2(tx, UiTheme.baseline(iy, 26.0, 12.0)), fit("Waiting for %s to confirm…" % partner(), 12.0, 400, tw_max), 12.0, UiTheme.TEXT_DIM)
	else:
		txt(Vector2(tx, UiTheme.baseline(iy, 26.0, 10.5)), fit("drag bag items in · tap your item to retract · changes reset approvals", 10.5, 400, tw_max), 10.5, UiTheme.TEXT_OFF)

	var ay: = _actions_y()
	var bw: = 112.0
	var x0: = (W - bw * 3.0 - 16.0) * 0.5
	if approved():
		button(Rect2(x0, ay, bw, BTN_H), "unapprove", "Unapprove")
	else:
		button(Rect2(x0, ay, bw, BTN_H), "approve", "Approve", "primary")
	button(Rect2(x0 + bw + 8.0, ay, bw, BTN_H), "confirm", "Confirm", "primary" if both_approved() else "", not both_approved() or confirmed_rev == rev())
	button(Rect2(x0 + (bw + 8.0) * 2.0, ay, bw, BTN_H), "cancel", "Cancel")

func _draw_pane(side: int, head: String, locked: bool, items: Array) -> void :
	if OSkin.tex("frame/sframe_wnd_left_up") != null and OSkin.tex("common/com_lattice_left_up") != null:
		_draw_pane_orig(side, head, locked, items)
		return
	var p: = _pane_rect(side)
	var border: = Color(K_OK, 0.95) if locked else Color(1, 1, 1, 0.16)
	var fill: = Color(0, 0, 0, 0.3)
	if side == 0 and drop_hover:
		border = Color(1, 1, 1, 0.95)
		fill = Color(1, 1, 1, 0.07)
	box(p, 6.0, fill, border, 1.0 if (locked or (side == 0 and drop_hover)) else 0.5)
	var hy: = p.position.y + 6.0
	var lock_w: = tw("✓ locked", 11.0, 700) if locked else 0.0
	txt(Vector2(p.position.x + 8.0, UiTheme.baseline(hy, 18.0, 12.0)), fit(head, 12.0, 700, p.size.x - 20.0 - lock_w), 12.0, UiTheme.TEXT, 700)
	if locked:
		txt(Vector2(p.position.x + 8.0, UiTheme.baseline(hy, 18.0, 11.0)), "✓ locked", 11.0, Color(0.62, 0.9, 0.64), 700, HORIZONTAL_ALIGNMENT_RIGHT, p.size.x - 16.0)
	var gender: = _gender()
	for i in SLOTS:
		var r: = _cell_rect(side, i)
		var it = items[i] if i < items.size() else null
		var st = it.get("stack") if it is Dictionary else null
		var is_sel: bool = sel.get("side") == ("self" if side == 0 else "other") and int(sel.get("i", -1)) == i
		box(r, 4.0, Color(0.095, 0.098, 0.11, 1.0) if st is Dictionary else Color(0.047, 0.05, 0.055, 0.6), Color(1, 1, 1, 0.9) if is_sel else Color(1, 1, 1, 0.14), 1.0 if is_sel else 0.5)
		if st is Dictionary:
			_draw_stack(r, st, gender)
			hit_add(r, "cell:%d:%d" % [side, i])


func _draw_pane_orig(side: int, head: String, locked: bool, items: Array) -> void :
	var p: = _pane_rect(side)
	OSkin.frame9(_ci, _rc(p), "frame/sframe_wnd_", FRAME_S * k, "common/com_bg_tile_b")
	var hh: = 36.0 * FRAME_S
	var st_txt: = "Approved" if locked else ""
	var st_w: = tw(st_txt, 10.0, 700) + 8.0 if locked else 0.0
	txt(Vector2(p.position.x + 10.0, UiTheme.baseline(p.position.y + 1.0, hh, 11.0)), fit(head, 11.0, 700, p.size.x - 24.0 - st_w), 11.0, Color.WHITE, 700)
	if locked:
		txt(Vector2(p.position.x + 10.0, UiTheme.baseline(p.position.y + 1.0, hh, 10.0)), st_txt, 10.0, Color8(255, 130, 118), 700, HORIZONTAL_ALIGNMENT_RIGHT, p.size.x - 20.0)
	var gender: = _gender()
	var grid: = Rect2()
	for i in SLOTS:
		var r: = _cell_rect(side, i)
		grid = r.grow(CELL_GAP * 0.5) if i == 0 else grid.merge(r.grow(CELL_GAP * 0.5))
		OSkin.lattice_cell(_ci, _rc(r.grow(CELL_GAP * 0.5)), i % COLS, i / COLS)
		var it = items[i] if i < items.size() else null
		var st = it.get("stack") if it is Dictionary else null
		if st is Dictionary:
			_draw_stack(r, st, gender)
			hit_add(r, "cell:%d:%d" % [side, i])
		var is_sel: bool = sel.get("side") == ("self" if side == 0 else "other") and int(sel.get("i", -1)) == i
		if is_sel:
			OSkin.select_frame(_ci, _rc(r))
	if locked:
		_ci.draw_rect(_rc(grid), LOCK_TINT)
	if side == 0 and drop_hover:
		_ci.draw_rect(_rc(grid), Color(0.3, 0.55, 1.0, 0.12))
		OSkin.select_frame(_ci, _rc(grid.grow(2.0)))

func _draw_stack(r: Rect2, st: Dictionary, gender: String) -> void :
	if OSkin.tex("item/item_number_0") != null:
		var iid: = str(st.get("itemId", ""))
		var t: = plain_tex(Db.icon_tex(iid, gender))
		var ir: = Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 6))
		if t != null:
			_ci.draw_texture_rect(t, _rc(ir), false)
		p397_seal(_rc(ir), iid)
		OSkin.item_marks(_ci, _rc(ir), iid, st, Db.def(iid))
		return
	var item_id: = str(st.get("itemId", ""))
	var tex: = plain_tex(Db.icon_tex(item_id, gender))
	var ir: = Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 6))
	if tex != null:
		_ci.draw_texture_rect(tex, _rc(ir), false)
	p397_seal(_rc(ir), item_id)
	var seal: = Db.cell_seal(item_id)
	if seal != "":
		box(ir.grow(1.0), 2.0, Color(0, 0, 0, 0), Db.SEAL_COLOR[seal], 1.25)
	var qty: = int(st.get("qty", 1))
	if qty > 1:
		var qs: = str(qty)
		UiTheme.text(_ci, _p(Vector2(r.end.x - 3.0 - tw(qs, 10.0, 700), r.end.y - 2.0)), qs, 10.0 * k, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
	var plus: = int(st.get("plus", 0))
	if plus > 0 and not Db.is_avatar(item_id, Db.def(item_id)):
		var ps: = "+%d" % plus
		UiTheme.text(_ci, _p(Vector2(r.end.x - 2.0 - tw(ps, 10.0, 800), r.position.y + 10.0)), ps, 10.0 * k, Color.WHITE, 800, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)

func _gender() -> String:
	var inv = _inv()
	if inv != null and inv.get("me") is Dictionary:
		return str(inv.me.get("gender", "male"))
	var m = main_node()
	if m != null and m.get("self_info") is Dictionary:
		return str(m.self_info.get("gender", "male"))
	return "male"

func _sel_stack() -> Dictionary:
	if sel.is_empty():
		return {}
	var items: = self_items() if sel.get("side") == "self" else p138_other_shown()
	var i: = int(sel.get("i", -1))
	if i < 0 or i >= items.size() or not (items[i] is Dictionary) or not (items[i].get("stack") is Dictionary):
		return {}
	return items[i].stack


static func stack_label(st: Dictionary) -> String:
	var item_id: = str(st.get("itemId", ""))
	var s: = str(Db.def(item_id).get("name", item_id))
	if int(st.get("plus", 0)) > 0 and not Db.is_avatar(item_id, Db.def(item_id)):
		s += " (+%d)" % int(st.plus)
	if int(st.get("qty", 1)) > 1:
		s += " ×%s" % Db.num(float(st.qty))
	return s


func cancel_pressed() -> void :
	_send("trade.cancel", {})

	if is_inside_tree():
		_cancel_timer = get_tree().create_timer(3.0)
		var tm: = _cancel_timer
		tm.timeout.connect( func():
			if tm == _cancel_timer and visible:
				_clear()
				_finish_close()
				_state_changed())

func _on_tap(id: String) -> void :
	match id:
		"close", "cancel":
			cancel_pressed()
			return
		"approve":
			approve_pressed()
			return
		"unapprove":
			_send("trade.unapprove", {})
			return
		"confirm":
			if both_approved():
				_send("trade.confirm", {"rev": rev()})
				confirmed_rev = rev()
				redraw()
			return
		"gold":
			if not approved() and gold_edit.visible and gold_edit.editable:
				gold_edit.grab_focus()
			return
		"x:confirm":
			_toast("Both sides must approve first." if not both_approved() else "Waiting for %s to confirm…" % partner())
			return
		"retract":
			var items: = self_items()
			var i: = int(sel.get("i", -1))
			if sel.get("side") == "self" and i >= 0 and i < items.size():
				retract(int(items[i].get("bagSlot", -1)))
			return
	if id.begins_with("cell:"):
		var parts: = id.split(":")
		var side: = "self" if parts[1] == "0" else "other"
		var i: = int(parts[2])
		sel = {} if (sel.get("side") == side and int(sel.get("i", -1)) == i) else {"side": side, "i": i}
		if side == "other":
			p395_card(i)
		redraw()

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		cancel_pressed()
		get_viewport().set_input_as_handled()


func respond_incoming(accept: bool) -> void :
	_send("trade.respond", {"accept": accept})
	incoming = null
	_state_changed()




func p138_partner_locked() -> bool:
	return bool(other_side().get("approved", false))

func p138_other_shown() -> Array:
	return other_items() if p138_partner_locked() else []


func _inv_bag_at(i: int):
	var inv = _inv()
	var bag: Array = inv.get("bag") if inv != null and inv.get("bag") is Array else []
	return bag[i] if i >= 0 and i < bag.size() else null





const P395_Detail: = preload("res://scripts/ui/item_detail.gd")
var p395_detail = null

func p395_card(i: int) -> void :
	var shown: Array = p138_other_shown()
	if i < 0 or i >= shown.size() or not (shown[i] is Dictionary) or not (shown[i].get("stack") is Dictionary):
		return
	if p395_detail == null or not is_instance_valid(p395_detail):
		p395_detail = P395_Detail.new()
		p395_detail.set("context", {"mode": "auction"})
		add_child(p395_detail)
	var inv = _inv()
	p395_detail.set("me", inv.me if inv != null and inv.get("me") is Dictionary else {})
	p395_detail.set("context", {"mode": "auction"})
	p395_detail.open({"c": "trade", "i": i}, shown[i].stack)
	move_child(p395_detail, -1)
