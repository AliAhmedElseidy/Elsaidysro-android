extends "res://scripts/ui/shop_base.gd"


































const GOLD_CAP: = 999999999999
const CELL: = 56.0
const GAP: = 6.0

var npc_id: = ""
var menu: = false
var tab: = "items"
var sel: = {}
var qty: = 1
var confirm: = 0.0
var confirm_key: = ""
var pending: = {}
var amt: = {"dep": "", "wd": ""}
var _sig: = ""

var bank_items: Array = []
var bank_cap: = 36
var bank_gold = null
var inv: = {"gold": 0, "bag": [], "equip": {}}
var pet: = {}
static var _wallet_refs: = 0
var _wallet_on: = false

var _left: = Rect2()
var _right: = Rect2()
var _cols: = 7
var _cw: = 56.0
var _sec: Array = []
var _card: = {}
var _blocks: Array = []
var _edits: = {}
var _gold_rows: = {}
var _menu_rect: = Rect2()

func _ready() -> void :
	super._ready()
	_add_surface("grid", _draw_grid)
	_add_surface("card", _draw_card)
	for kind in ["dep", "wd"]:
		var e: = LineEdit.new()
		e.max_length = 17
		e.placeholder_text = "0"
		e.virtual_keyboard_enabled = true
		e.virtual_keyboard_show_on_focus = true
		e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		e.select_all_on_focus = false
		e.mouse_filter = Control.MOUSE_FILTER_STOP
		e.visible = false
		e.text_changed.connect(_on_amt_typed.bind(kind))
		e.focus_entered.connect( func(): queue_redraw())
		e.focus_exited.connect( func():
			_sync_edit(kind)
			queue_redraw())
		add_child(e)
		_edits[kind] = e


func open(arg = null) -> void :
	var id: = ""
	var want_menu: = false
	if arg is Dictionary:
		id = str(arg.get("npcId", ""))
		want_menu = bool(arg.get("menu", false))
	elif arg is String:
		id = arg
	if id == "":
		return
	var ri = _root_inv()
	if ri != null and ri.visible and ri.has_method("close"):
		ri.close()
	if ri != null and ri.get("detail") != null and ri.detail.has_method("close"):
		ri.detail.close()
	_seed()
	if visible and npc_id == id and not want_menu:
		if menu:
			_enter_storage()
		else:
			_changed()
		return
	npc_id = id
	var p66_b = get_node_or_null("/root/Bench")
	if p66_b != null and p66_b.has_method("p20zf_crumb"):
		p66_b.p20zf_crumb("STORAGE open %s" % id)
	visible = true
	_set_guild(false)
	if want_menu:
		menu = true
		_relayout()
		return
	_enter_storage()


func _enter_storage() -> void :
	menu = false
	tab = "items";sel = {};qty = 1;confirm = 0.0;confirm_key = "";pending = {};_sig = "";amt = {"dep": "", "wd": ""}
	for n in _scroll:
		_scroll[n].s = 0.0
	_wallet_open()
	_set_context(true)
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_press = {}
	_down = ""
	_fling = ""
	set_process(false)
	for kind in _edits:
		_edits[kind].release_focus()
		_edits[kind].visible = false
	if not menu:
		_wallet_close()
		_set_context(false)
	menu = false
	npc_id = ""
	_set_guild(false)
	closed.emit()

func _wallet_open() -> void :
	if _wallet_on:
		return
	_wallet_on = true
	_wallet_refs += 1
	_send("exch.open", {})
	if not guild:
		bank_items = []
	_p20s_loaded = false
	_p20s_asked_at = Time.get_ticks_msec()
	get_tree().create_timer(3.0).timeout.connect(_p20s_retry)

func _wallet_close() -> void :
	if not _wallet_on:
		return
	_wallet_on = false
	_wallet_refs = maxi(0, _wallet_refs - 1)
	if _wallet_refs == 0:
		_send("exch.close", {})

func _set_context(on: bool) -> void :
	var ri = _root_inv()
	if ri == null or ri.get("detail") == null or not ("context" in ri.detail):
		return
	if on:
		ri.detail.context = {"mode": "storage", "npcId": npc_id, "act": _card_act, "guild": guild}
	elif str(ri.detail.context.get("mode", "")) == "storage":
		ri.detail.context = {"mode": "personal"}


func _card_act(act: String, v: Dictionary, q: int) -> void :
	if act == "store" and npc_id != "":
		_bsend("depositItem", {"npcId": npc_id, "bagSlot": int(v.ref.i), "qty": q})

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			if d.get("self") is Dictionary and d.self.get("inventory") is Dictionary:
				_set_inv(d.self.inventory)
			bank_items = []
			_p20s_loaded = false
			close()
			return
		"inv.update":
			_set_inv(d)
		"guild.bankState":
			if not guild:
				return
			bank_items = []
			for x in d.get("items", []):
				if x is Dictionary and x.get("stack") is Dictionary:
					bank_items.append({"slot": int(x.get("slot", 0)), "stack": x.stack})
			if d.get("capacity") != null:
				bank_cap = int(d.capacity)
			if d.get("gold") != null:
				bank_gold = int(d.gold)
		"bank.items":
			if guild:
				return
			_p20s_loaded = true
			print("JOBSRO storage: bank.items %d slots, capacity %s" % [(d.get("slots", []) as Array).size() if d.get("slots") is Array else -1, str(d.get("capacity"))])
			bank_items = []
			for x in d.get("slots", []):
				if x is Dictionary and x.get("stack") is Dictionary:
					bank_items.append({"slot": int(x.get("slot", 0)), "stack": x.stack})
			if d.get("capacity") != null:
				bank_cap = int(d.capacity)
		"exch.wallet":
			if guild:
				return
			if d.get("gold") != null:
				bank_gold = int(d.gold)
		"pet.state":
			pet = d
		_:
			return
	_on_change()

func _seed() -> void :
	var ri = _root_inv()
	if ri != null and ri.get("bag") is Array and not (ri.bag as Array).is_empty():
		inv = {"gold": int(ri.gold), "bag": ri.bag, "equip": ri.equip if ri.equip is Dictionary else {}}
		if ri.get("pet") is Dictionary:
			pet = ri.pet

func _set_inv(d: Dictionary) -> void :
	if d.get("bag") is Array:
		inv.bag = d.bag
	if d.get("equip") is Dictionary:
		inv.equip = d.equip
	if d.get("gold") != null:
		inv.gold = int(d.gold)

func _bank_sorted() -> Array:
	var a: = bank_items.duplicate()
	a.sort_custom( func(x, y): return int(x.slot) < int(y.slot))
	return a


func _on_change() -> void :
	if not visible or menu:
		return
	var s: = "%d|%d|" % [int(inv.gold), int(bank_gold) if bank_gold != null else 0]
	for x in _bank_sorted():
		s += "%d:%s:%d," % [int(x.slot), str(x.stack.get("itemId", "")), int(x.stack.get("qty", 1))]
	s += "|"
	for st in inv.bag:
		s += ("%s:%d," % [str(st.get("itemId", "")), int(st.get("qty", 1))]) if st is Dictionary else ","
	if s == _sig:
		return
	var p: = pending
	if not p.is_empty() and Time.get_ticks_msec() - float(p.at) < 8000.0 and str(p.sig) != s:
		pending = {}
		var q: = (" ×%s" % Db.num(int(p.get("qty", 1)))) if int(p.get("qty", 1)) > 1 else ""
		match str(p.kind):
			"out": _toast("Moved %s%s to your bag" % [p.name, q])
			"in": _toast("Stored %s%s" % [p.name, q])
			"gin": _toast("Deposited %s gold" % Db.num(int(p.amt)))
			_: _toast("Withdrew %s gold" % Db.num(int(p.amt)))
		if p.kind == "out" or p.kind == "in":
			sel = {}
			qty = 1
	_sig = s
	_changed()

func _changed() -> void :
	if not visible or _hold():
		return
	_layout_body()
	_redraw()


func _bank_gold() -> int:
	return int(bank_gold) if bank_gold != null else 0

func _limit(kind: String) -> int:
	if kind == "dep":
		return int(inv.gold)
	return mini(_bank_gold(), maxi(0, GOLD_CAP - int(inv.gold)))

func _sel_stack():
	if sel.is_empty():
		return null
	if str(sel.c) == "bank":
		for x in bank_items:
			if int(x.slot) == int(sel.i):
				return x.stack
		return null
	var i: = int(sel.i)
	return inv.bag[i] if i >= 0 and i < (inv.bag as Array).size() and inv.bag[i] is Dictionary else null

func _bag_list() -> Array:
	var out: Array = []
	var bag: Array = inv.bag
	for i in bag.size():
		if not (bag[i] is Dictionary):
			continue
		if bool(pet.get("active", false)) and pet.get("bagSlot") != null and int(pet.bagSlot) == i:
			continue
		if Db.p_bag_only(bag[i]):
			continue
		if Db.p288_gift(bag[i]) and (guild or not Db.p_gift_pet(bag[i])):
			continue
		out.append({"i": i, "s": bag[i]})
	return out


func _build_card() -> void :
	var stack = _sel_stack()
	if stack == null:
		_card = {"empty": "Tap an item in storage or in your bag."}
		return
	var item_id: = str(stack.get("itemId", ""))
	var def: = Db.def(item_id)
	var have: = maxi(1, int(stack.get("qty", 1)))
	var mx: = have
	var reason: = ""
	if str(sel.c) == "bank":
		var room: = Npc.free_for(item_id, maxi(1, int(def.get("stackMax", 1))), inv.bag)
		mx = mini(have, room)
		if room <= 0:
			reason = "Your bag is full"
	elif Npc.free_bank_slot(bank_items, bank_cap) == null:
		reason = "Storage is full"
		mx = 0
	var q: = maxi(1, mini(qty, maxi(1, mx)))
	qty = q
	var plus: = int(stack.get("plus", 0))
	var ri = _root_inv()
	var levels = ri.me.get("levels") if ri != null and ri.get("me") is Dictionary else {}
	var ml: Dictionary = Db.p18l_mastery(def, levels)
	var sl: = Db.seal(item_id)
	_card = {"item_id": item_id, "plus": plus, "have": have, "max": mx, "q": q, "reason": reason, 
		"name": str(def.get("name", item_id)) + ((" (+%d)" % plus) if plus > 0 else ""), 
		"name_col": Db.SEAL_COLOR.get(str(sl[0]), Color(0.96, 0.96, 0.97)) if not sl.is_empty() else Color(0.96, 0.96, 0.97), 
		"seal": str(sl[1]) if not sl.is_empty() else "", 
		"seal_col": Db.SEAL_COLOR.get(str(sl[0]), C_DIM) if not sl.is_empty() else C_DIM, 
		"mtext": str(ml.get("text", "")), "mok": bool(ml.get("ok", false)), 
		"sub": Db.kind(def, item_id) + ((" · %s in stack" % Db.num(have)) if have > 1 else ""), 
		"where": "In storage" if str(sel.c) == "bank" else "In your bag", 
		"label": "MOVE TO BAG" if str(sel.c) == "bank" else "MOVE TO STORAGE"}

func _card_w() -> float:
	return _right.size.x - 16.0

func _head_h() -> float:
	var tw: = (_card_w() - 64.0) * k
	var nl: = _wrap(str(_card.name), 15.0, tw, 700).size()
	var sl: = _wrap(str(_card.sub), 13.0, tw, 500).size()
	var extra: = 0.0
	if str(_card.get("seal", "")) != "":
		extra += 15.6
	if str(_card.get("mtext", "")) != "":
		extra += 15.6
	return maxf(54.0, nl * 18.0 + 4.0 + sl * 15.6 + 4.0 + 15.6 + extra)

func _layout_body() -> void :
	for kind in _edits:
		_edits[kind].visible = false
	_surf.grid.visible = false
	_surf.card.visible = false
	if menu:
		var w: = minf(320.0, _css.x - 24.0)
		var n: = Npc.npc(npc_id)
		var gl: = _wrap(_greeting(n), 13.0, (w - 28.0) * k, 400).size()
		var nb: = 2 + (1 if _in_guild() else 0)
		var h: = 44.0 + 10.0 + gl * 17.0 + 12.0 + nb * 40.0 + 4.0
		h = load("res://scripts/ui/npc_talk.gd").height_css(_greeting(n), nb, w)
		_menu_rect = Rect2(roundf((_css.x - w) * 0.5), roundf((_css.y - h) * 0.5), w, h)
		return
	var rw: = _right_w()
	_left = Rect2(_body.position.x, _body.position.y, _body.size.x - rw - 1.0, _body.size.y)
	_right = Rect2(_left.end.x + 1.0, _body.position.y, rw, _body.size.y)
	if tab == "gold":
		var gw: = (_body.size.x - 30.0) * 0.5
		for i in 2:
			var kind: String = ["dep", "wd"][i]
			var r: = Rect2(_body.position.x + 10.0 + i * (gw + 10.0), _body.position.y + 10.0, gw, _body.size.y - 20.0)
			_gold_rows[kind] = r
			var e: LineEdit = _edits[kind]
			var ir: = _input_rect(r)
			e.visible = true
			_style_edit(e, Rect2(ir.position.x + 30.0, ir.position.y + 1.0, ir.size.x - 31.0, ir.size.y - 2.0))
			if not e.has_focus():
				_sync_edit(kind)
		return
	_surf.grid.visible = true
	_surf.card.visible = true

	var gw2: = _left.size.x - 16.0
	_cols = maxi(1, int(floor((gw2 + GAP) / (CELL + GAP))))
	_cw = (gw2 - GAP * (_cols - 1)) / _cols
	_sec = []
	var y: = 0.0
	var bank: = _bank_sorted()
	var bag: = _bag_list()
	for part in [["bank", bank], ["bag", bag]]:
		_sec.append({"kind": "head", "c": part[0], "y": y, "h": 25.0, "n": (part[1] as Array).size()})
		y += 25.0
		if (part[1] as Array).is_empty():
			_sec.append({"kind": "empty", "c": part[0], "y": y, "h": 4.0 + 18.0 + 18.2 + 18.0 + 10.0})
			y += 4.0 + 18.0 + 18.2 + 18.0 + 10.0
		else:
			var rows: = int(ceil((part[1] as Array).size() / float(_cols)))
			var gh: = 4.0 + rows * CELL + (rows - 1) * GAP + 10.0
			_sec.append({"kind": "grid", "c": part[0], "y": y, "h": gh, "list": part[1]})
			y += gh
	y += 8.0
	_place_surface("grid", _left)
	_scroll.grid.max = maxf(0.0, y - _left.size.y)
	_scroll.grid.s = clampf(float(_scroll.grid.s), 0.0, float(_scroll.grid.max))

	_build_card()
	_blocks = []
	if _card.has("empty"):
		_blocks = [["empty", 18.0 + 14.0 * 1.3 * 2.0 + 18.0]]
	else:
		_blocks.append(["head", _head_h()])
		if int(_card.max) > 1:
			_blocks.append(["step", 44.0])
			_blocks.append(["quick", 38.0])
		if str(_card.reason) != "":
			_blocks.append(["why", 15.6])
		_blocks.append(["go", 52.0])
	var ch: = 12.0
	for b in _blocks:
		ch += float(b[1])
	ch += GAP * maxf(0.0, _blocks.size() - 1)
	_place_surface("card", _right)
	_scroll.card.max = maxf(0.0, ch - _right.size.y)
	_scroll.card.s = clampf(float(_scroll.card.s), 0.0, float(_scroll.card.max))

func _greeting(_n: Dictionary) -> String:
	return "\"Your goods are safe with me — any of your kin may claim them.\""

func _in_guild() -> bool:
	var gw = root.windows.get("guild") if root != null and root.get("windows") is Dictionary else null
	if gw != null and "guild" in gw:
		return gw.guild != null
	var s: = _self_info()
	return s.get("guild") != null or s.get("guildId") != null


func _input_rect(r: Rect2) -> Rect2:
	return Rect2(r.position.x + 12.0, r.position.y + 12.0 + 35.6 + 10.0, r.size.x - 24.0, 46.0)

func _style_edit(e: LineEdit, css: Rect2) -> void :
	e.position = css.position * k
	e.size = css.size * k
	e.add_theme_font_override("font", UiTheme.font(800))
	e.add_theme_font_size_override("font_size", int(round(19.0 * k)))
	e.add_theme_color_override("font_color", Color.WHITE)
	e.add_theme_color_override("font_placeholder_color", UiTheme.TEXT_OFF)
	e.add_theme_color_override("caret_color", Color.WHITE)
	e.add_theme_color_override("selection_color", Color(1, 1, 1, 0.25))
	e.add_theme_constant_override("caret_width", maxi(1, int(round(1.2 * k))))
	var sb: = StyleBoxEmpty.new()
	sb.content_margin_left = 4.0 * k
	for st in ["normal", "focus", "read_only"]:
		e.add_theme_stylebox_override(st, sb)

func _sync_edit(kind: String) -> void :
	var e: LineEdit = _edits[kind]
	var s: String = Db.num(float(amt[kind])) if str(amt[kind]) != "" else ""
	if e.text != s:
		e.text = s


func _on_amt_typed(txt: String, kind: String) -> void :
	var digits: = ""
	for ch in txt:
		if ch >= "0" and ch <= "9":
			digits += ch
	digits = digits.substr(0, 13)
	amt[kind] = digits
	confirm = 0.0
	var e: LineEdit = _edits[kind]
	if e.text != digits:
		e.text = digits
		e.caret_column = digits.length()
	queue_redraw()

func _amt(kind: String) -> int:
	return int(str(amt[kind])) if str(amt[kind]) != "" else 0


func _draw() -> void :
	_hits[""] = []
	if not visible:
		return
	var vs: = get_viewport_rect().size
	if menu:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0.016, 0.024, 0.04, 0.38))
		_draw_menu()
		return
	draw_rect(Rect2(Vector2.ZERO, vs), C_BACK)
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, _r(_fr), k):
		_box(self, _r(_fr), 4.0, C_FRAME, C_LINE, 1.0)
	_draw_head()
	if tab == "items":
		draw_rect(Rect2(_right.position.x * k - maxf(1.0, 0.5 * k), _body.position.y * k, maxf(1.0, 0.5 * k), _body.size.y * k), Color(1, 1, 1, 0.25))
	else:
		for kind in ["dep", "wd"]:
			_draw_gold_row(kind, _gold_rows[kind])

func _draw_head() -> void :
	var hr: = Rect2(_fr.position.x + 1.0, _fr.position.y + 1.0, _fr.size.x - 2.0, HEAD_H)
	_vgrad(self, _r(hr), C_HEAD_A, C_HEAD_B)
	draw_rect(Rect2(hr.position.x * k, hr.end.y * k, hr.size.x * k, maxf(1.0, 0.5 * k)), Color(1, 1, 1, 0.35))
	var cy: = hr.position.y + HEAD_H * 0.5
	var x: = hr.position.x + 12.0
	var by: = UiTheme.baseline((cy - 10.0) * k, 20.0 * k, 15.0 * k)
	x += _t(self, Vector2(x * k, by), "Guild Storage" if guild else "Storage", 15.0, C_TEXT, 700) / k + 10.0
	var tr: = Rect2(x, cy - 19.0, 168.0, 38.0)
	_box(self, _r(tr), 6.0, Color(0, 0, 0, 0), C_LINE, 1.0)
	for i in 2:
		var id: String = ["items", "gold"][i]
		_button(self, "", _r(Rect2(tr.position.x + 1.0 + i * 83.0, tr.position.y + 1.0, 83.0, 36.0)), id.to_upper(), "tab-" + id, null, "tabon" if tab == id else "tab", true, 14.0, 800, 14.0 * 0.12)
	draw_rect(Rect2((tr.position.x + 84.0) * k, (tr.position.y + 1.0) * k, maxf(1.0, 0.5 * k), 36.0 * k), Color(1, 1, 1, 0.4))
	x = tr.end.x + 10.0
	var cap: = "%s / %s slots" % [Db.num(bank_items.size()), Db.num(bank_cap)]
	_t(self, Vector2(x * k, UiTheme.baseline((cy - 8.0) * k, 16.0 * k, 13.0 * k)), cap, 13.0, C_DIM, 700)
	var xr: = Rect2(hr.end.x - 6.0 - 44.0, cy - 20.0, 44.0, 40.0)
	_button(self, "", _r(xr), "✕", "close", null, "x", true, 18.0, 700)

	var gx: = xr.position.x - 10.0
	for w in [[int(inv.gold), "on you"], [_bank_gold(), "guild" if guild else "storage"]]:
		var small: String = w[1]
		var sw: = _tw(small, 13.0, 600, 0.52) / k
		var ns: = Db.num(int(w[0]))
		var nw: = _tw(ns, 15.0, 700) / k
		var x0: = gx - sw - 2.0 - 5.0 - nw - 5.0 - 12.0
		_coin(self, Vector2((x0 + 6.0) * k, cy * k), 12.0)
		_t(self, Vector2((x0 + 17.0) * k, by), ns, 15.0, C_TEXT, 700)
		_t(self, Vector2((x0 + 17.0 + nw + 7.0) * k, by), small, 13.0, C_DIM, 600, 0.52)
		gx = x0 - 12.0

func _draw_grid(ci: Control) -> void :
	var s: = float(_scroll.grid.s)
	var vh: = ci.size.y / k
	for sec in _sec:
		var y0: float = float(sec.y) - s
		if y0 > vh or y0 + float(sec.h) < 0.0:
			continue
		match str(sec.kind):
			"head":
				var bl: = (y0 + 8.0 + 11.0) * k
				var title: = ("IN GUILD STORAGE" if guild else "IN STORAGE") if sec.c == "bank" else "IN BAG"
				var xx: = 10.0 * k
				xx += _t(ci, Vector2(xx, bl), title, 13.0, C_TEXT, 800, 13.0 * 0.12) + 8.0 * k
				var em: = "%s / %s" % [Db.num(int(sec.n)), Db.num(bank_cap)] if sec.c == "bank" else Db.num(int(sec.n))
				_t(ci, Vector2(xx, bl), em, 13.0, C_DIM, 800)
				if sec.c == "bag":
					var note: = "equipped items stay on you"
					_t(ci, Vector2(ci.size.x - 10.0 * k - _tw(note, 13.0, 500), bl), note, 13.0, UiTheme.TEXT_OFF.lightened(0.15), 500)
			"empty":
				var et: = ("Storage is empty." if (_p20s_loaded or guild) else "Loading storage...") if sec.c == "bank" else "Your bag is empty."
				_tc(ci, _r(Rect2(10.0, y0 + 4.0 + 18.0, ci.size.x / k - 20.0, 18.2)), et, 14.0, C_DIM, 500)
			"grid":
				var list: Array = sec.list
				var first: = maxi(0, int(floor(( - y0 - 4.0) / (CELL + GAP))))
				var last: = int(floor((vh - y0) / (CELL + GAP)))
				for row in range(first, last + 1):
					for col in _cols:
						var i: = row * _cols + col
						if i >= list.size():
							break
						var x: Dictionary = list[i]
						var st: Dictionary = x.stack if sec.c == "bank" else x.s
						var idx: = int(x.slot) if sec.c == "bank" else int(x.i)
						var key: = "%s:%d" % [sec.c, idx]
						var r: = _r(Rect2(8.0 + col * (_cw + GAP), y0 + 4.0 + row * (CELL + GAP), _cw, CELL))
						var on: bool = not sel.is_empty() and str(sel.c) == str(sec.c) and int(sel.i) == idx
						var dn: bool = _down == "pick" and str(_down_v) == key
						if on:
							_box(ci, r, 6.0, Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.95), 2.0)
						else:
							_box(ci, r, 6.0, Color(1, 1, 1, 0.1) if dn else C_DARK, C_LINE_S, 1.0)
						var ib: = Rect2(r.get_center() - Vector2(23.0, 23.0) * k, Vector2(46.0, 46.0) * k)
						_icon_box(ci, ib, str(st.get("itemId", "")), int(st.get("qty", 1)), int(st.get("plus", 0)))
						_hit_push("grid", r, "pick", key)

func _draw_card(ci: Control) -> void :
	var y: = 6.0 - float(_scroll.card.s)
	for b in _blocks:
		_card_block(ci, "card", str(b[0]), Rect2(8.0, y, _card_w(), float(b[1])))
		y += float(b[1]) + GAP
	_fade_bottom(ci, "card")

func _card_block(ci: CanvasItem, surf: String, kind: String, r: Rect2) -> void :
	var rc: = _r(r)
	match kind:
		"empty":
			var yy: = r.position.y + 18.0
			for ln in _wrap(str(_card.empty), 14.0, (r.size.x - 20.0) * k, 500):
				_tc(ci, _r(Rect2(r.position.x, yy, r.size.x, 14.0 * 1.3)), ln, 14.0, C_DIM, 500)
				yy += 14.0 * 1.3
		"head":
			var ib: = _r(Rect2(r.position.x, r.position.y + (r.size.y - 54.0) * 0.5, 54.0, 54.0))
			_icon_box(ci, ib, str(_card.item_id), 1, int(_card.plus))
			var tx: = r.position.x + 64.0
			var tw: = (r.size.x - 64.0) * k
			var nl: = _wrap(str(_card.name), 15.0, tw, 700)
			var sl: = _wrap(str(_card.sub), 13.0, tw, 500)
			var th: = nl.size() * 18.0 + 4.0 + sl.size() * 15.6 + 4.0 + 15.6
			var yy: = r.position.y + (r.size.y - th) * 0.5
			for ln in nl:
				_t(ci, Vector2(tx * k, (yy + 14.5) * k), ln, 15.0, _card.get("name_col", Color(0.96, 0.96, 0.97)), 700)
				yy += 18.0
			yy += 4.0
			for ln in sl:
				_t(ci, Vector2(tx * k, (yy + 12.5) * k), ln, 13.0, C_DIM, 500)
				yy += 15.6
			if str(_card.get("seal", "")) != "":
				_t(ci, Vector2(tx * k, (yy + 12.5) * k), str(_card.seal), 13.0, _card.get("seal_col", C_DIM), 700)
				yy += 15.6
			if str(_card.get("mtext", "")) != "":
				_t(ci, Vector2(tx * k, (yy + 12.5) * k), str(_card.mtext), 12.0, Color.WHITE if bool(_card.get("mok", false)) else C_BAD, 500)
				yy += 15.6
			yy += 4.0
			_t(ci, Vector2(tx * k, (yy + 12.5) * k), str(_card.where), 13.0, Color(0.84, 0.85, 0.87), 500)
		"step":
			var q: = int(_card.q)
			var mx: = int(_card.max)
			_button(ci, surf, _r(Rect2(r.position.x, r.position.y, 48.0, 44.0)), "−", "q-1", null, "step", q > 1, 22.0, 800)
			_button(ci, surf, _r(Rect2(r.end.x - 48.0, r.position.y, 48.0, 44.0)), "+", "q+1", null, "step", q < mx, 22.0, 800)
			var vr: = _r(Rect2(r.position.x + 56.0, r.position.y, r.size.x - 112.0, 44.0))
			_box(ci, vr, 6.0, Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.35), 1.0)
			_tc(ci, vr, Db.num(q), 18.0, Color.WHITE, 800)
		"quick":
			var qw: = (r.size.x - 12.0) / 3.0
			var labels: = ["×10", "×100", "MAX %s" % Db.num(int(_card.max))]
			var acts: = ["q10", "q100", "qmax"]
			for i in 3:
				_button(ci, surf, _r(Rect2(r.position.x + i * (qw + 6.0), r.position.y, qw, 38.0)), labels[i], acts[i], null, "quick", true, 13.0, 700)
		"why":
			_t(ci, Vector2(rc.position.x, (r.position.y + 12.5) * k), str(_card.reason), 13.0, C_BAD, 600)
		"go":
			var en: bool = str(_card.reason) == "" and int(_card.max) >= 1
			_button(ci, surf, rc, str(_card.label), "move", null, "primary", en, 18.0, 800, 18.0 * 0.14, 8.0)

func _draw_gold_row(kind: String, r: Rect2) -> void :
	_box(self, _r(r), 8.0, Color(0, 0, 0, 0.28), Color(1, 1, 1, 0.3), 1.0)
	var x: = r.position.x + 12.0
	var y: = r.position.y + 12.0
	var limit: = _limit(kind)
	var raw: = _amt(kind)
	var a: = mini(raw, limit)
	var armed: bool = confirm > Time.get_ticks_msec() and confirm_key == kind
	_t(self, Vector2(x * k, (y + 13.0) * k), "DEPOSIT" if kind == "dep" else "WITHDRAW", 16.0, C_TEXT, 800, 16.0 * 0.08)
	var sb: = (y + 16.0 + 4.0 + 12.5) * k
	var xx: = x * k
	xx += _t(self, Vector2(xx, sb), ("from your character" if kind == "dep" else "from storage") + " · max ", 13.0, C_DIM, 500)
	_t(self, Vector2(xx, sb), Db.num(limit), 14.0, Color.WHITE, 800)

	var ir: = _input_rect(r)
	var e: LineEdit = _edits[kind]
	_box(self, _r(ir), 6.0, Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.85) if e.has_focus() else Color(1, 1, 1, 0.5), 2.0 if e.has_focus() else 1.0)
	_coin(self, Vector2((ir.position.x + 12.0 + 6.0) * k, (ir.position.y + 23.0) * k), 12.0)

	var qy: = ir.end.y + 10.0
	var qw: = (r.size.x - 24.0 - 18.0) / 4.0
	var vals: = [10000, 100000, 1000000]
	for i in 3:
		var v: int = vals[i]
		var lbl: = "+%s" % (("%dM" % (v / 1000000)) if v >= 1000000 else ("%dk" % (v / 1000)))
		_button(self, "", _r(Rect2(x + i * (qw + 6.0), qy, qw, 38.0)), lbl, "add-" + kind, v, "quick", true, 13.0, 700)
	_button(self, "", _r(Rect2(x + 3.0 * (qw + 6.0), qy, qw, 38.0)), "ALL", "all-" + kind, null, "quick", true, 13.0, 700)
	if raw > limit and limit > 0:
		_t(self, Vector2(x * k, (qy + 38.0 + 10.0 + 12.5) * k), "Only %s available - clamped" % Db.num(limit), 13.0, C_BAD, 600)
	var gr: = Rect2(x, r.end.y - 12.0 - 52.0, r.size.x - 24.0, 52.0)
	var lbl2: = ("TAP AGAIN · %s" % Db.num(a)) if armed else ("%s%s" % ["DEPOSIT" if kind == "dep" else "WITHDRAW", (" " + Db.num(a)) if a > 0 else ""])
	_button(self, "", _r(gr), lbl2, "go-" + kind, null, "armed" if armed else "primary", a > 0, 18.0, 800, 18.0 * (0.06 if armed else 0.14), 8.0)

func _draw_menu() -> void :
	var n: = Npc.npc(npc_id)
	var mr: = _menu_rect
	if load("res://scripts/ui/orig_skin.gd").tex("orig2/npc_conversation_window_left_up") != null:
		var ch: Array = [["Storage", "menu-storage"]]
		if _in_guild():
			ch.append(["Guild Storage", "menu-guild"])
		ch.append(["Close", "menu-close"])
		for h in load("res://scripts/ui/npc_talk.gd").draw(self, _r(mr), k, str(n.get("name", "")), _greeting(n), ch, str(_down)):
			_hit_push("", h[0], str(h[1]))
		return
	var tr: = Rect2(mr.position.x + 6.0, mr.position.y + 6.0, mr.size.x - 12.0, 36.0)
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, _r(mr), k):
		_box(self, _r(mr), 6.0, Color(0.05, 0.052, 0.058, 0.97), C_LINE, 1.0)
		_box(self, _r(tr), 5.0, Color(0.04, 0.043, 0.05, 0.9), Color(1, 1, 1, 0.3), 1.0)
	_t(self, Vector2((tr.position.x + 10.0) * k, UiTheme.baseline(tr.position.y * k, tr.size.y * k, 14.0 * k)), _ellipsis(str(n.get("name", "")), 14.0, 700, (tr.size.x - 60.0) * k), 14.0, C_TEXT, 700)
	_button(self, "", _r(Rect2(tr.end.x - 34.0, tr.position.y + 2.0, 32.0, 32.0)), "✕", "menu-close", null, "x", true, 15.0, 700, 0.0, 4.0)
	var y: = mr.position.y + 44.0 + 10.0
	for ln in _wrap(_greeting(n), 13.0, (mr.size.x - 28.0) * k, 400):
		_t(self, Vector2((mr.position.x + 14.0) * k, (y + 13.0) * k), ln, 13.0, C_DIM, 400)
		y += 17.0
	y += 12.0
	var btns: Array = [["Storage", "menu-storage"]]
	if _in_guild():
		btns.append(["Guild Storage", "menu-guild"])
	btns.append(["Close", "menu-close"])
	for b in btns:
		_button(self, "", _r(Rect2(mr.position.x + 12.0, y, mr.size.x - 24.0, 36.0)), str(b[0]), str(b[1]), null, "", true, 13.0, 700)
		y += 40.0


func _backdrop() -> void :
	if menu:
		close()

func _in_frame(pos: Vector2) -> bool:
	return _r(_menu_rect if menu else _fr).has_point(pos)

func _action(act: String, v) -> void :
	var now: = Time.get_ticks_msec()
	match act:
		"menu-close", "close":
			close()
			return
		"menu-storage":
			_set_guild(false)
			_enter_storage()
			return
		"menu-guild":
			_set_guild(true)
			_enter_storage()
			_send("guild.bank", {"op": "open", "npcId": npc_id})
			return
		"tab-items", "tab-gold":
			tab = act.substr(4)
			confirm = 0.0
			for kind in _edits:
				_edits[kind].release_focus()
			_changed()
			return
		"pick":
			var parts: = str(v).split(":")
			var s: = {"c": parts[0], "i": int(parts[1])}
			if sel.is_empty() or str(sel.c) != s.c or int(sel.i) != s.i:
				sel = s
				qty = 1
				_scroll.card.s = 0.0
			_changed()
			return
	var stack = _sel_stack()
	var room: = 1 << 40
	if stack != null and str(sel.c) == "bank":
		var sid: = str(stack.get("itemId", ""))
		room = Npc.free_for(sid, maxi(1, int(Db.def(sid).get("stackMax", 1))), inv.bag)
	var mx: int = mini(int(stack.get("qty", 1)), room) if stack != null else 1
	match act:
		"q-1":
			qty = maxi(1, qty - 1)
		"q+1":
			qty = mini(maxi(1, mx), qty + 1)
		"q10", "q100":
			qty = mini(maxi(1, mx), (0 if qty == 1 else qty) + (10 if act == "q10" else 100))
		"qmax":
			qty = maxi(1, mx)
		"move":
			if stack == null:
				return
			var q: = maxi(1, mini(qty, mx))
			var d: = Db.def(str(stack.get("itemId", "")))
			pending = {"kind": "out" if str(sel.c) == "bank" else "in", "name": str(d.get("name", stack.get("itemId", ""))), "qty": q, "at": now, "sig": _sig}
			if str(sel.c) == "bank":
				_bsend("withdrawItem", {"npcId": npc_id, "bankSlot": int(sel.i), "qty": q})
			else:
				var slot = Npc.free_bank_slot(bank_items, bank_cap)
				if slot == null:
					_bsend("depositItem", {"npcId": npc_id, "bagSlot": int(sel.i), "qty": q})
				else:
					_bsend("depositItem", {"npcId": npc_id, "bagSlot": int(sel.i), "qty": q, "slot": int(slot)})
			return
		_:
			var kind: = "dep" if act.ends_with("-dep") else ("wd" if act.ends_with("-wd") else "")
			if kind == "":
				return
			var limit: = _limit(kind)
			if act.begins_with("add-"):
				amt[kind] = str(mini(limit, _amt(kind) + int(v)))
				confirm = 0.0
				_sync_edit(kind)
			elif act.begins_with("all-"):
				amt[kind] = str(limit)
				confirm = now + 4000.0
				confirm_key = kind
				_sync_edit(kind)
				_disarm_later()
			elif act.begins_with("go-"):
				var a: = mini(_amt(kind), limit)
				if not (a > 0):
					return
				var is_all: = a == limit and limit > 0
				if is_all and not (confirm > now and confirm_key == kind):
					confirm = now + 4000.0
					confirm_key = kind
					_disarm_later()
					queue_redraw()
					return
				confirm = 0.0
				pending = {"kind": "gin" if kind == "dep" else "gout", "amt": a, "at": now, "sig": _sig}
				_bsend("depositGold" if kind == "dep" else "withdrawGold", {"npcId": npc_id, "amount": a})
				amt[kind] = ""
				_sync_edit(kind)
			queue_redraw()
			return
	_changed()

func _disarm_later() -> void :
	if is_inside_tree():
		get_tree().create_timer(4.1).timeout.connect( func():
			if visible and confirm > 0.0 and confirm <= Time.get_ticks_msec():
				confirm = 0.0
				queue_redraw())








var guild: = false

func _set_guild(on: bool) -> void :
	if guild == on:
		return
	guild = on
	if visible:
		_set_context(true)
	bank_items = []
	bank_gold = null
	bank_cap = 36
	_sig = ""

func _bsend(op: String, d: Dictionary) -> void :
	if guild:
		d["op"] = op
		_send("guild.bank", d)
	else:
		_send("bank." + op, d)


var _p20s_loaded: = false
var _p20s_asked_at: = 0

func _p20s_retry() -> void :
	if not visible or menu or guild or _p20s_loaded or not _wallet_on:
		return
	print("JOBSRO storage: no bank.items %d ms after exch.open - asking again" % (Time.get_ticks_msec() - _p20s_asked_at))
	_send("exch.open", {})





func pcd_src(v) -> Dictionary:
	if tab != "items" or menu:
		return {}
	var parts: = str(v).split(":")
	if parts.size() != 2 or not (parts[0] in ["bag", "bank"]):
		return {}
	var c: = str(parts[0])
	var i: = int(parts[1])
	var st = null
	if c == "bank":
		for x in bank_items:
			if int(x.slot) == i:
				st = x.stack
	elif i >= 0 and i < (inv.bag as Array).size():
		st = inv.bag[i]
		if Db.p_bag_only(st):
			return {}
	return {"c": c, "i": i, "stack": st} if st is Dictionary else {}

func pcd_side(pos: Vector2) -> String:
	if pcd_over("card", pos):
		return "card"
	if not pcd_over("grid", pos):
		return ""
	var g: Control = _surf["grid"]
	var y: = (pos.y - g.position.y) / k + float(_scroll.grid.s)
	for sec in _sec:
		if y >= float(sec.y) and y < float(sec.y) + float(sec.h):
			return str(sec.c)
	return ""

func pcd_drop(src: Dictionary, pos: Vector2) -> void :
	var side: = pcd_side(pos)
	if side == "" or side == str(src.c):
		return
	_action("pick", "%s:%d" % [str(src.c), int(src.i)])
	if int((src.stack as Dictionary).get("qty", 1)) <= 1:
		_action("move", null)
