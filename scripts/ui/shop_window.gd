extends "res://scripts/ui/shop_base.gd"










































var npc_id: = ""
var tab: = "buy"
var cat: = 0
var race = null
var sel = null
var qty: = 1
var confirm: = 0.0
var repair_until: = 0.0
var pending: = {}
var _sig: = ""

var inv: = {"gold": 0, "bag": [], "equip": {}}
var pet: = {}
var me: = {"level": 0, "race": ""}

var _left: = Rect2()
var _right: = Rect2()
var _chips_h: = 0.0
var _chips: Array = []
var _cols: = 7
var _cw: = 64.0
var _cells: Array = []
var _card: = {}
var _blocks: Array = []
var _foot: Array = []
var _foot_h: = 0.0

const SELL_CONFIRM_GOLD: = 100000
const CELL_H: = 72.0
const GAP: = 6.0

func _ready() -> void :
	super._ready()
	_add_surface("chips", _draw_chips)
	_add_surface("grid", _draw_grid)
	_add_surface("card", _draw_card)
	_scroll.chips.axis = "x"


func open(arg = null) -> void :
	var id: = ""
	if arg is Dictionary:
		id = str(arg.get("npcId", ""))
	elif arg is String:
		id = arg
	if id != "" and not Npc.p191_known(id):
		_p191_pending = id
		_send("shop.info", {"npcId": id})
		return
	if Npc.npc(id).is_empty() or not Npc.npc(id).get("shop"):
		return
	Npc.p191_cur = id
	if Npc.p288_gift_shop():
		tab = "buy"
	var ri = _root_inv()
	if ri != null and ri.visible and ri.has_method("close"):
		ri.close()
	if ri != null and ri.get("detail") != null and ri.detail.has_method("close"):
		ri.detail.close()
	_seed()
	if visible and npc_id == id:
		_changed()
		return
	npc_id = id
	tab = "buy";cat = 0;race = null;sel = null;qty = 1;confirm = 0.0;repair_until = 0.0;pending = {};_sig = ""
	for n in _scroll:
		_scroll[n].s = 0.0
	visible = true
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
	_set_context(false)
	npc_id = ""
	closed.emit()


func _set_context(on: bool) -> void :
	var ri = _root_inv()
	if ri == null or ri.get("detail") == null or not ("context" in ri.detail):
		return
	if on and p288_on():
		ri.detail.context = {"mode": "personal"}
	elif on:
		ri.detail.context = {"mode": "shop", "npcId": npc_id, "act": _card_act}
	elif str(ri.detail.context.get("mode", "")) == "shop":
		ri.detail.context = {"mode": "personal"}


func _card_act(act: String, v: Dictionary, q: int) -> void :
	if act == "npcsell" and npc_id != "":
		_send("shop.sell", {"npcId": npc_id, "bagSlot": int(v.ref.i), "qty": maxi(1, int(v.stack.get("qty", 1)))})

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"giftsilk.balance":
			if visible and p288_on():
				_relayout()
			return
		"arena.coin", "arena.coins":
			if d.get("coins") != null:
				Npc.p208_arena_bal = int(d.coins)
				if visible:
					_relayout()
			return
		"shop.info":
			Npc.p191_put(d)
			if _p191_pending != "" and str(d.get("npcId", "")) == _p191_pending:
				var pid: = _p191_pending
				_p191_pending = ""
				open({"npcId": pid})
			return
		"zone.init":
			if d.get("self") is Dictionary:
				_seed_self(d.self)
				if d.self.get("inventory") is Dictionary:
					_set_inv(d.self.inventory)
			close()
		"inv.update":
			_set_inv(d)
			_on_inv()
		"pet.state":
			pet = d
			_on_inv(true)
		"progress.levelUp", "stats.update", "progress.update":
			if d.get("level") != null:
				me.level = int(d.level)
				_on_inv(true)
		"mastery.update":
			if not (me.get("levels") is Dictionary):
				me.levels = {}
			me.levels[str(d.get("masteryId", ""))] = int(d.get("level", 0))
			_on_inv(true)

func _seed() -> void :
	var ri = _root_inv()
	if ri != null and ri.get("bag") is Array and not (ri.bag as Array).is_empty():
		inv = {"gold": int(ri.gold), "bag": ri.bag, "equip": ri.equip if ri.equip is Dictionary else {}}
		if ri.get("pet") is Dictionary:
			pet = ri.pet
	_seed_self(_self_info())
	var m = _main()
	if m != null and m.get("hud") != null and m.hud.get("level") != null and int(m.hud.level) > 0:
		me.level = int(m.hud.level)

func _seed_self(s: Dictionary) -> void :
	if s.get("level") != null:
		me.level = int(s.level)
	if s.get("race") != null:
		me.race = str(s.race)
	if s.get("masteries") is Array:
		me.levels = Db.p18l_levels(s)

func _set_inv(d: Dictionary) -> void :
	if d.get("bag") is Array:
		inv.bag = d.bag
	if d.get("equip") is Dictionary:
		inv.equip = d.equip
	if d.get("gold") != null:
		inv.gold = int(d.gold)


func _on_inv(force: = false) -> void :
	if not visible:
		return
	var p: = pending
	var now: = Time.get_ticks_msec()
	if not p.is_empty() and now - float(p.at) < 8000.0 and int(inv.gold) != int(p.gold):
		pending = {}
		var buy: bool = p.kind == "buy"
		_toast("%s %s%s · %s%s" % ["Bought" if buy else "Sold", p.name, (" ×%s" % Db.num(int(p.qty))) if int(p.qty) > 1 else "", 
			"−" if buy else "+", Db.num(absi(int(inv.gold) - int(p.gold)))])
		if buy and sel is String:
			qty = maxi(1, mini(qty, maxi(1, Npc.buy_max(sel, int(inv.gold), inv.bag))))
	var s: = "%d|" % int(inv.gold)
	for st in inv.bag:
		s += ("%s:%d," % [str(st.get("itemId", "")), int(st.get("qty", 1))]) if st is Dictionary else ","
	if s != _sig or force:
		_sig = s
		_changed()

func _changed() -> void :
	if not visible or _hold():
		return
	_layout_body()
	_redraw()


func _npc() -> Dictionary:
	return Npc.npc(npc_id)

func _same(a, b) -> bool:
	return typeof(a) == typeof(b) and a == b

func _build_lists() -> void :
	var n: = _npc()
	_chips = []
	_cells = []
	if tab == "buy":
		var tb: = Npc.tabs(n, str(me.race), race)
		var tabs: Array = tb.tabs
		var c: = mini(cat, maxi(0, tabs.size() - 1))
		if (tb.races as Array).size() > 1:
			for r in tb.races:
				_chips.append(["Europe" if r == "european" else "China", "race", r, r == tb.race])
			_chips.append(["|", "", null, false])
		if tabs.size() > 1 or not Npc.p191_qty(npc_id).is_empty():
			for i in tabs.size():
				_chips.append([str(tabs[i].get("name", "")), "cat", i, i == c])
		_cells = Npc.goods(tabs[c] if c < tabs.size() else null)
		if not (sel is String) or not _cells.has(sel):
			sel = _cells[0] if not _cells.is_empty() else null
	else:
		var bag: Array = inv.bag
		for i in bag.size():
			if Npc.sellable(i, bag[i], pet):
				_cells.append({"i": i, "s": bag[i]})
		var found: = false
		for x in _cells:
			if _same(x.i, sel):
				found = true
		if not found:
			sel = _cells[0].i if not _cells.is_empty() else null


func _build_card() -> void :
	_card = {}
	var now: = Time.get_ticks_msec()
	var def: = {}
	var stack = null
	var item_id: = ""
	var each: = 0
	var max_qty: = 0
	if tab == "buy":
		if not (sel is String):
			_card = {"empty": "Tap an item to see it here."}
			return
		item_id = sel
		def = Db.def(item_id)
		var p211r: Dictionary = Npc.p211_row(item_id)
		if not p211r.is_empty():
			stack = {"itemId": item_id, "plus": int(p211r.get("plus", 0)), "variance": 1073741823.0 if bool(p211r.get("whiteMax", false)) else (Npc.p212_white_variance(int(p211r.whitePct)) if int(p211r.get("whitePct", -1)) >= 0 else 0.0)}
		each = int(Npc.buy_price(item_id)) if Npc.buy_price(item_id) != null else 0
		max_qty = Npc.buy_max(item_id, int(inv.gold), inv.bag)
	else:
		var x = null
		for c in _cells:
			if _same(c.i, sel):
				x = c
		if x == null:
			_card = {"empty": "Tap an item to sell it."}
			return
		stack = x.s
		item_id = str(stack.get("itemId", ""))
		def = Db.def(item_id)
		each = int(def.get("sellPrice", 0))
		max_qty = maxi(1, int(stack.get("qty", 1)))
	var q: = maxi(1, mini(qty, maxi(1, max_qty)))
	qty = q
	var plus: = int(stack.get("plus", 0)) if stack is Dictionary else 0
	var rows: Array = []
	if Db.is_gear(def) and def.has("rollRanges"):
		var st: = Db.stats(def, float(stack.get("variance", 0)) if stack is Dictionary else 0.0, plus, 
			stack.get("blues", []) if stack is Dictionary and stack.get("blues") is Array else [])
		rows = Db.stat_rows(def, st).slice(0, 4)
	var extra: Array = []
	if tab == "buy" and bool(Npc.p211_row(item_id).get("fullBlue", false)):
		extra.append("Full blue options")
	if tab == "buy" and bool(Npc.p211_row(item_id).get("whiteMax", false)):
		extra.append("Max white stats")
	elif tab == "buy" and int(Npc.p211_row(item_id).get("whitePct", -1)) >= 0:
		extra.append("White stats %d%%" % int(Npc.p211_row(item_id).whitePct))
	if int(def.get("restoreHp", 0)) > 0: extra.append("Restores %s HP" % Db.num(int(def.restoreHp)))
	if int(def.get("restoreMp", 0)) > 0: extra.append("Restores %s MP" % Db.num(int(def.restoreMp)))
	if int(def.get("restoreHpPct", 0)) > 0: extra.append("Restores %d%% HP" % int(def.restoreHpPct))
	if int(def.get("restoreMpPct", 0)) > 0: extra.append("Restores %d%% MP" % int(def.restoreMpPct))
	if tab == "buy" and p288_on():
		extra.append("Gift - cannot be traded")
		var p288_pk = Npc.p288_rows.get(npc_id + "|" + item_id)
		if p288_pk is Dictionary and int(p288_pk.get("pack", 1)) > 1:
			extra.append("%s per purchase" % Db.num(int(p288_pk.pack)))
	var req: = int(def.get("reqLevel", 0))
	var ml: Dictionary = Db.p18l_mastery(def, me.get("levels"))
	var sl: = Db.seal(item_id)
	var total: = each * q
	var reason: = ""
	if tab == "buy":
		var p208_ac: = Npc.p208_arena(item_id)
		if p288_on():
			if Npc.p288_balance() < each:
				reason = "Not enough Gift Silk"
			elif Npc.free_for(item_id, Npc.stack_max(item_id), inv.bag) <= 0:
				reason = "No room in your inventory"
		elif int(inv.gold) < each:
			reason = "Not enough gold"
		elif p208_ac > 0 and Npc.p213_coins() >= 0 and Npc.p213_coins() < p208_ac:
			reason = "Not enough Arena Coin"
		elif Npc.free_for(item_id, Npc.stack_max(item_id), inv.bag) <= 0:
			reason = "No room in your inventory"
	var need: = tab == "sell" and (total > SELL_CONFIRM_GOLD or Npc.seal_word(item_id) != "" or plus > 0)
	var armed: = need and confirm > now
	var sub: = Db.kind(def, item_id)
	_card = {"item_id": item_id, "def": def, "plus": plus, "each": each, "max": max_qty, "q": q, "rows": rows, "extra": extra, 
		"req": req, "lvl_bad": req > 0 and int(me.level) < req, "seal": str(sl[1]) if not sl.is_empty() else "", 
		"seal_col": Db.SEAL_COLOR.get(str(sl[0]), C_DIM) if not sl.is_empty() else C_DIM, 
		"name_col": Db.SEAL_COLOR.get(str(sl[0]), Color(0.96, 0.96, 0.97)) if not sl.is_empty() else Color(0.96, 0.96, 0.97), 
		"mtext": str(ml.get("text", "")), "mok": bool(ml.get("ok", false)), "sub": sub, "total": total, 
		"reason": reason, "armed": armed, "label": "BUY" if tab == "buy" else ("TAP AGAIN TO SELL" if armed else "SELL"), 
		"name": str(def.get("name", item_id)) + ((" (+%d)" % plus) if plus > 0 else "")}
	p_gender_card(item_id)
	if str(def.get("type", "")) == "advElixir" and _card.get("extra") is Array:
		(_card.extra as Array).insert(0, "Duration: 14 days")

func _card_w() -> float:
	return _right.size.x - 16.0


func _sub_runs() -> Array:
	var runs: Array = [[str(_card.sub), C_DIM]]
	if str(_card.get("mtext", "")) != "":
		runs.append([" · ", C_DIM])
		runs.append([str(_card.mtext), Color.WHITE if bool(_card.get("mok", false)) else C_BAD])
	if int(_card.req) > 1 or (int(_card.req) > 0 and str(_card.get("mtext", "")) == ""):
		runs.append([" · ", C_DIM])
		runs.append(["Lv %d" % int(_card.req), C_BAD if _card.lvl_bad else C_DIM])
	if str(_card.seal) != "":
		runs.append([" · %s" % _card.seal, _card.get("seal_col", C_DIM)])
	return runs

func _head_h() -> float:
	var tw: = _card_w() - 54.0 - 10.0
	var nl: = _wrap(str(_card.name), 15.0, tw * k, 700).size()
	var s: = ""
	for r in _sub_runs():
		s += str(r[0])
	var sl: = _wrap(s, 13.0, tw * k, 500).size()
	return maxf(54.0, nl * 18.0 + 4.0 + sl * 15.6)

func _layout_body() -> void :
	var rw: = _right_w()
	_left = Rect2(_body.position.x, _body.position.y, _body.size.x - rw - 1.0, _body.size.y)
	_right = Rect2(_left.end.x + 1.0, _body.position.y, rw, _body.size.y)
	_build_lists()
	_build_card()

	_chips_h = 0.0
	if tab == "buy" and not _chips.is_empty():
		_chips_h = 8.0 + 32.0 + 6.0
	elif tab == "sell":
		_chips_h = 8.0 + 15.6 + 6.0
	_place_surface("chips", Rect2(_left.position, Vector2(_left.size.x, _chips_h)))
	_surf.chips.visible = tab == "buy" and not _chips.is_empty()
	var cw: = 8.0
	for c in _chips:
		cw += (1.0 if c[0] == "|" else p_pcs_chip_w(str(c[0]))) + 6.0
	_scroll.chips.max = maxf(0.0, cw + 2.0 - _left.size.x)

	var gw: = _left.size.x - 16.0
	_cols = maxi(1, int(floor((gw + GAP) / (64.0 + GAP))))
	_cw = (gw - GAP * (_cols - 1)) / _cols
	var gr: = Rect2(_left.position.x, _left.position.y + _chips_h, _left.size.x, _left.size.y - _chips_h)
	_place_surface("grid", gr)
	var rows: = int(ceil(_cells.size() / float(_cols)))
	var content: = 4.0 + rows * CELL_H + maxf(0.0, rows - 1) * GAP + 10.0
	_scroll.grid.max = maxf(0.0, content - gr.size.y)
	_scroll.grid.s = clampf(float(_scroll.grid.s), 0.0, float(_scroll.grid.max))

	_blocks = []
	_foot = []
	_foot_h = 0.0
	if _card.has("empty"):
		_blocks = [["empty", 18.0 + 14.0 * 1.3 * 2.0 + 18.0]]
	else:
		_blocks.append(["head", _head_h()])
		var nr: int = (_card.rows as Array).size() + (_card.extra as Array).size()
		if nr > 0:
			_blocks.append(["rows", 12.0 + nr * 16.25 + (nr - 1) * 3.0])
		_blocks.append(["each", 16.0])
		if int(_card.max) > 1:
			_blocks.append(["step", 44.0])
			_blocks.append(["quick", 38.0])
		var tail: Array = [["total", 19.0]]
		if str(_card.reason) != "":
			tail.append(["why", 15.6])
		tail.append(["go", p_pcs_go_h()])
		var all_h: = 12.0
		for b in _blocks + tail:
			all_h += float(b[1])
		all_h += GAP * (_blocks.size() + tail.size() - 1)
		if all_h > _right.size.y:
			_foot = tail
			_foot_h = 8.0 + 6.0
			for b in tail:
				_foot_h += float(b[1])
			_foot_h += GAP * (tail.size() - 1)
		else:
			_blocks += tail
	var ch: = 12.0
	for b in _blocks:
		ch += float(b[1])
	ch += GAP * maxf(0.0, _blocks.size() - 1)
	var cr: = Rect2(_right.position, Vector2(_right.size.x, _right.size.y - _foot_h))
	_place_surface("card", cr)
	_scroll.card.max = maxf(0.0, ch - cr.size.y)
	_scroll.card.s = clampf(float(_scroll.card.s), 0.0, float(_scroll.card.max))


func _draw() -> void :
	_hits[""] = []
	if not visible:
		return
	var vs: = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), C_BACK)
	var f: = _r(_fr)
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, f, k):
		_box(self, f, 4.0, C_FRAME, C_LINE, 1.0)
	_draw_head()

	draw_rect(Rect2(_right.position.x * k - maxf(1.0, 0.5 * k), _body.position.y * k, maxf(1.0, 0.5 * k), _body.size.y * k), Color(1, 1, 1, 0.25))
	if tab == "sell":
		var hint: = "Your bag · %d sellable · equipped items stay on you" % _cells.size()
		_t(self, Vector2((_left.position.x + 8.0) * k, (_left.position.y + 8.0 + 13.0) * k), _ellipsis(hint, 13.0, 500, (_left.size.x - 16.0) * k), 13.0, C_DIM, 500)
	if not _foot.is_empty():
		var y: = (_right.end.y - _foot_h)
		draw_rect(Rect2(_right.position.x * k, y * k, _right.size.x * k, maxf(1.0, 0.5 * k)), Color(1, 1, 1, 0.18))
		var yy: = y + 8.0
		for b in _foot:
			_card_block(self, "", str(b[0]), Rect2(_right.position.x + 8.0, yy, _card_w(), float(b[1])))
			yy += float(b[1]) + GAP

func _draw_head() -> void :
	var n: = _npc()
	var hr: = Rect2(_fr.position.x + 1.0, _fr.position.y + 1.0, _fr.size.x - 2.0, HEAD_H)
	_vgrad(self, _r(hr), C_HEAD_A, C_HEAD_B)
	draw_rect(Rect2(hr.position.x * k, hr.end.y * k, hr.size.x * k, maxf(1.0, 0.5 * k)), Color(1, 1, 1, 0.35))
	var cy: = hr.position.y + HEAD_H * 0.5
	var x: = hr.position.x + 12.0
	var nm: = _ellipsis(str(n.get("name", "")), 15.0, 700, hr.size.x * 0.24 * k)
	_t(self, Vector2(x * k, UiTheme.baseline((cy - 10.0) * k, 20.0 * k, 15.0 * k)), nm, 15.0, C_TEXT, 700)
	x += _tw(nm, 15.0, 700) / k + 10.0

	var p288_g: = p288_on()
	var tr: = Rect2(x, cy - 19.0, 85.0 if p288_g else 168.0, 38.0)
	_box(self, _r(tr), 6.0, Color(0, 0, 0, 0), C_LINE, 1.0)
	for i in (1 if p288_g else 2):
		var id: String = ["buy", "sell"][i]
		var r: = _r(Rect2(tr.position.x + 1.0 + i * 83.0, tr.position.y + 1.0, 83.0, 36.0))
		_button(self, "", r, id.to_upper(), "tab-" + id, null, "tabon" if tab == id else "tab", true, 14.0, 800, 14.0 * 0.12)
	if not p288_g:
		draw_rect(Rect2((tr.position.x + 84.0) * k, (tr.position.y + 1.0) * k, maxf(1.0, 0.5 * k), 36.0 * k), Color(1, 1, 1, 0.4))
	x = tr.end.x + 10.0

	if n.get("repair"):
		var cost: = Npc.repair_cost(inv.bag, inv.equip)
		var armed: bool = repair_until > Time.get_ticks_msec()
		var lbl: = "Nothing to repair" if cost == 0 else ("Confirm repair %s" % Db.num(cost) if armed else "Repair all %s" % Db.num(cost))
		var w: = _tw(lbl, 13.0, 700) / k + 24.0
		_button(self, "", _r(Rect2(x, cy - 18.0, w, 36.0)), lbl, "repair", null, "armed" if armed else "", cost > 0 and int(inv.gold) >= cost)
		x += w + 10.0
	if n.get("bank"):
		var w2: = _tw("Storage", 13.0, 700) / k + 24.0
		_button(self, "", _r(Rect2(x, cy - 18.0, w2, 36.0)), "Storage", "storage", null, "", true, 13.0, 700, 0.0, 6.0)
		x += w2 + 10.0

	var xr: = Rect2(hr.end.x - 6.0 - 44.0, cy - 20.0, 44.0, 40.0)
	_button(self, "", _r(xr), "✕", "close", null, "x", true, 18.0, 700)
	var gs: = Db.num(int(inv.gold))
	if p288_g:
		gs = ("…" if Npc.p288_balance() < 0 or UiRoot.instance == null or int(UiRoot.instance.p288_gift) < 0 else Db.num(Npc.p288_balance())) + " Gift Silk"
	var gw: = _tw(gs, 15.0, 700) / k
	var gx: = xr.position.x - 10.0 - gw
	_t(self, Vector2(gx * k, UiTheme.baseline((cy - 10.0) * k, 20.0 * k, 15.0 * k)), gs, 15.0, C_TEXT, 700)
	if p288_g:
		p288_silk_icon(self, Rect2((gx - 6.0 - 16.0) * k, (cy - 8.0) * k, 16.0 * k, 16.0 * k))
	else:
		_coin(self, Vector2((gx - 6.0 - 6.0) * k, cy * k), 12.0)
	if Npc.p208_has_arena() and Npc.p213_coins() >= 0:
		var as_: = Db.num(Npc.p213_coins())
		var aw: = _tw(as_, 13.0, 700) / k
		_t(self, Vector2((gx - 22.0 - aw) * k, UiTheme.baseline((cy - 10.0) * k, 20.0 * k, 13.0 * k)), as_, 13.0, C_TEXT, 700)
		p213_ac_icon(self, Rect2((gx - 22.0 - aw - 22.0) * k, (cy - 9.0) * k, 18.0 * k, 18.0 * k))

func _draw_chips(ci: Control) -> void :
	var x: = 8.0 - float(_scroll.chips.s)
	for c in _chips:
		if c[0] == "|":
			ci.draw_rect(Rect2(x * k, (8.0 + 5.0) * k, maxf(1.0, 0.5 * k), 22.0 * k), Color(1, 1, 1, 0.35))
			x += 1.0 + 6.0
			continue
		var w: = p_pcs_chip_w(str(c[0]))
		_button(ci, "chips", _r(Rect2(x, 8.0, w, 32.0)), str(c[0]), str(c[1]), c[2], "chipon" if c[3] else "chip", true, 13.0, 700, 0.0, 16.0)
		x += w + 6.0

func _cell_rect(i: int) -> Rect2:
	var col: = i % _cols
	var row: = i / _cols
	return Rect2(8.0 + col * (_cw + GAP), 4.0 + row * (CELL_H + GAP), _cw, CELL_H)

func _draw_grid(ci: Control) -> void :
	var s: = float(_scroll.grid.s)
	var vh: = ci.size.y / k
	if _cells.is_empty():
		var msg: = "Nothing for sale here." if tab == "buy" else "Nothing in your bag can be sold here."
		_tc(ci, _r(Rect2(10.0, 4.0 + 18.0, ci.size.x / k - 20.0, 18.0)), msg, 14.0, C_DIM, 500)
		return
	var first: = maxi(0, int(floor((s - 4.0) / (CELL_H + GAP))))
	var last: = int(floor((s + vh) / (CELL_H + GAP)))
	for row in range(first, last + 1):
		for col in _cols:
			var i: = row * _cols + col
			if i >= _cells.size():
				break
			var r: = _cell_rect(i)
			r.position.y -= s
			var rc: = _r(r)
			var item_id: String
			var q: = 1
			var plus: = 0
			var price: = 0
			var key
			if tab == "buy":
				item_id = _cells[i]
				price = int(Npc.buy_price(item_id))
				key = item_id
				plus = int(Npc.p211_row(item_id).get("plus", 0))
			else:
				var st: Dictionary = _cells[i].s
				item_id = str(st.get("itemId", ""))
				q = int(st.get("qty", 1))
				plus = int(st.get("plus", 0))
				price = int(Db.def(item_id).get("sellPrice", 0))
				key = int(_cells[i].i)
			var on: = _same(key, sel)
			var dn: bool = _down == "pick" and str(_down_v) == str(key)
			if on:
				_box(ci, rc, 6.0, Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.95), 2.0)
			else:
				_box(ci, rc, 6.0, Color(1, 1, 1, 0.1) if dn else C_DARK, C_LINE_S, 1.0)
			var ib: = Rect2(rc.get_center().x - 23.0 * k, rc.position.y + 4.0 * k, 46.0 * k, 46.0 * k)
			_icon_box(ci, ib, item_id, q, plus)
			if tab == "buy":
				p196_degree(ci, ib, item_id)
				p_gender_tag(ci, ib, item_id)
			var ps: = Db.num(price)
			var fs: = 13.0
			while fs > 10.0 and _tw(ps, fs, 700) + 12.0 * k > rc.size.x - 4.0 * k:
				fs -= 0.5
			var pw: = _tw(ps, fs, 700) + 3.0 * k + 9.0 * k
			var px: = rc.get_center().x - pw * 0.5
			var py: = ib.end.y + 3.0 * k
			if tab == "buy" and p288_on():
				p288_silk_icon(ci, Rect2(px, py + 2.0 * k, 9.0 * k, 9.0 * k))
			else:
				_coin(ci, Vector2(px + 4.5 * k, py + 6.5 * k), 9.0)
			_t(ci, Vector2(px + 12.0 * k, py + 11.0 * k), ps, fs, C_TEXT, 700)
			var p208_c: = Npc.p208_arena(item_id) if tab == "buy" else 0
			if p208_c > 0:
				var at: = Db.num(p208_c)
				var aw2: = _tw(at, 9.5, 700) + 6.0 * k + 13.0 * k
				var ar: = Rect2(ib.end.x - aw2, ib.position.y, aw2, 13.0 * k)
				ci.draw_rect(ar, Color(0, 0, 0, 0.72))
				p213_ac_icon(ci, Rect2(ar.position.x + 1.0 * k, ar.position.y + 0.5 * k, 12.0 * k, 12.0 * k))
				_t(ci, Vector2(ar.position.x + 15.0 * k, ar.position.y + 10.0 * k), at, 9.5, Color.WHITE, 700)
			_hit_push("grid", rc, "pick", key)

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
			var lines: = _wrap(str(_card.empty), 14.0, (r.size.x - 20.0) * k, 500)
			var yy: = r.position.y + 18.0
			for ln in lines:
				_tc(ci, _r(Rect2(r.position.x, yy, r.size.x, 14.0 * 1.3)), ln, 14.0, C_DIM, 500)
				yy += 14.0 * 1.3
		"head":
			var ib: = _r(Rect2(r.position.x, r.position.y + (r.size.y - 54.0) * 0.5, 54.0, 54.0))
			_icon_box(ci, ib, str(_card.item_id), 1, int(_card.plus))
			var tx: = r.position.x + 64.0
			var tw: = (r.size.x - 64.0) * k
			var nl: = _wrap(str(_card.name), 15.0, tw, 700)
			var s: = ""
			for rr in _sub_runs():
				s += str(rr[0])
			var sl: = _wrap(s, 13.0, tw, 500)
			var th: = nl.size() * 18.0 + 4.0 + sl.size() * 15.6
			var yy: = r.position.y + (r.size.y - th) * 0.5
			for ln in nl:
				_t(ci, Vector2(tx * k, (yy + 14.5) * k), ln, 15.0, _card.get("name_col", Color(0.96, 0.96, 0.97)), 700)
				yy += 18.0
			yy += 4.0
			if sl.size() == 1:
				var xx: = tx * k
				for rr in _sub_runs():
					xx += _t(ci, Vector2(xx, (yy + 12.5) * k), str(rr[0]), 13.0, rr[1], 500)
			else:
				for ln in sl:
					_t(ci, Vector2(tx * k, (yy + 12.5) * k), ln, 13.0, C_BAD if _card.lvl_bad and ln.contains("Lv ") else C_DIM, 500)
					yy += 15.6
		"rows":
			_box(ci, rc, 6.0, Color(0, 0, 0, 0.3))
			var yy: = r.position.y + 6.0
			for row in _card.rows:
				_t(ci, Vector2((r.position.x + 8.0) * k, (yy + 12.5) * k), str(row[1]), 13.0, C_DIM, 500)
				var vw: = _tw(str(row[2]), 13.0, 700)
				_t(ci, Vector2((r.end.x - 8.0) * k - vw, (yy + 12.5) * k), str(row[2]), 13.0, C_TEXT, 700)
				yy += 16.25 + 3.0
			for ex in _card.extra:
				_t(ci, Vector2((r.position.x + 8.0) * k, (yy + 12.5) * k), str(ex), 13.0, C_GREEN, 500)
				yy += 16.25 + 3.0
		"each":
			var bl: = (r.position.y + 13.5) * k
			var xx: = rc.position.x
			var p208_e: = Npc.p208_arena(str(_card.item_id)) if tab == "buy" else 0
			var p_parts: = [["Price" if tab == "buy" else "Sells for", 13.0, C_DIM, 500], [Db.num(int(_card.each)), 16.0, Color.WHITE, 800]]
			if tab == "buy" and p288_on():
				p_parts.append(["Gift Silk", 13.0, Color.WHITE, 700])
			if p208_e > 0:
				p_parts.append(["+ %s Arena Coin" % Db.num(p208_e), 13.0, Color.WHITE, 700])
			p_parts.append(["each", 13.0, C_DIM, 500])
			var p_sc: = p_line_fit(p_parts, rc.size.x)
			for pp in p_parts:
				xx += _t(ci, Vector2(xx, bl), str(pp[0]), float(pp[1]) * p_sc, pp[2], int(pp[3])) + 6.0 * k * p_sc
		"step":
			var q: = int(_card.q)
			var mx: = int(_card.max)
			_button(ci, surf, _r(Rect2(r.position.x, r.position.y, 48.0, 44.0)), "−", "q-1", null, "step", q > 1, 22.0, 800)
			_button(ci, surf, _r(Rect2(r.end.x - 48.0, r.position.y, 48.0, 44.0)), "+", "q+1", null, "step", q < mx, 22.0, 800)

			var vr: = _r(Rect2(r.position.x + 56.0, r.position.y, r.size.x - 112.0, 44.0))
			UiTheme.text(ci, Vector2(vr.position.x, UiTheme.baseline(vr.position.y, vr.size.y, 24.0 * k)), Db.num(q), 24.0 * k, 
				Color.WHITE, 800, HORIZONTAL_ALIGNMENT_CENTER, vr.size.x)
		"quick":


			var qw: = (r.size.x - 18.0) / 4.0
			var cq: = int(_card.q)
			var cm: = int(_card.max)
			var labels: = ["1", "+50", "+100", "MAX"]
			var acts: = ["q1", "q50", "q100", "qmax"]
			var ens: = [cq > 1, cq < cm, cq < cm, cq < cm]
			var sq: Array = Npc.p191_qty(npc_id)
			if sq.size() == 4:
				labels = [];acts = [];ens = []
				for n in sq:
					labels.append(str(int(n)));acts.append("qset:%d" % int(n));ens.append(int(n) <= cm and cq != int(n))
			for i in 4:
				_button(ci, surf, _r(Rect2(r.position.x + i * (qw + 6.0), r.position.y, qw, 38.0)), labels[i], acts[i], null, "quick", ens[i], 13.0, 700)
		"total":
			var bl2: = (r.position.y + 16.0) * k
			var xx2: = rc.position.x
			var p208_t: = Npc.p208_arena(str(_card.item_id)) * int(_card.q) if tab == "buy" else 0
			var p_parts2: = [["Total", 14.0, C_DIM, 500], [Db.num(int(_card.total)), 19.0, Color.WHITE, 800]]
			if tab == "buy" and p288_on():
				p_parts2.append(["Gift Silk", 14.0, Color.WHITE, 700])
			if p208_t > 0:
				p_parts2.append(["+ %s Arena Coin" % Db.num(p208_t), 14.0, Color.WHITE, 700])
			var p_sc2: = p_line_fit(p_parts2, rc.size.x)
			for pp in p_parts2:
				xx2 += _t(ci, Vector2(xx2, bl2), str(pp[0]), float(pp[1]) * p_sc2, pp[2], int(pp[3])) + 6.0 * k * p_sc2
		"why":
			_t(ci, Vector2(rc.position.x, (r.position.y + 12.5) * k), str(_card.reason), 13.0, C_BAD, 600)
		"go":
			var en: bool = str(_card.reason) == "" and int(_card.max) >= 1
			var style: = "armed" if _card.armed else ("sell" if tab == "sell" else "primary")
			_button(ci, surf, rc, str(_card.label), tab, null, style, en, p_pcs_go_fs(), 800, p_pcs_go_fs() * (0.06 if _card.armed else 0.14), 8.0)


func _action(act: String, v) -> void :
	var now: = Time.get_ticks_msec()
	match act:
		"close":
			close()
			return
		"storage":
			var id: = npc_id
			if root != null and root.has_method("open_window"):
				root.open_window("storage", {"npcId": id})
			close()
			return
		"tab-buy", "tab-sell":
			if act == "tab-sell" and p288_on():
				return
			tab = act.substr(4);sel = null;qty = 1;confirm = 0.0
			_scroll.grid.s = 0.0;_scroll.card.s = 0.0
			_changed()
			return
		"race":
			race = v;cat = 0;sel = null;qty = 1
			_scroll.grid.s = 0.0
			_changed()
			return
		"cat":
			cat = int(v);sel = null;qty = 1
			_scroll.grid.s = 0.0
			_changed()
			return
		"pick":
			if not _same(v, sel):
				sel = v;qty = 1;confirm = 0.0
				_scroll.card.s = 0.0
			_changed()
			return
	var mx: = 0
	if tab == "buy":
		mx = Npc.buy_max(str(sel), int(inv.gold), inv.bag) if sel is String else 0
	else:
		var st = inv.bag[int(sel)] if (sel is int) and int(sel) < (inv.bag as Array).size() else null
		mx = maxi(1, int(st.get("qty", 1))) if st is Dictionary else 1
	if act.begins_with("qset:"):
		qty = clampi(int(act.substr(5)), 1, maxi(1, mx));confirm = 0.0
		_changed()
		return
	match act:
		"q-1":
			qty = maxi(1, qty - 1);confirm = 0.0
		"q+1":
			qty = mini(maxi(1, mx), qty + 1);confirm = 0.0
		"q1":
			qty = 1;confirm = 0.0
		"q50", "q100":

			qty = mini(maxi(1, mx), (0 if qty == 1 else qty) + (50 if act == "q50" else 100));confirm = 0.0
		"q10":
			qty = mini(maxi(1, mx), (0 if qty == 1 else qty) + 10);confirm = 0.0
		"qmax":
			qty = maxi(1, mx);confirm = 0.0
		"repair":
			if repair_until > now:
				repair_until = 0.0
				_send("item.repair", {"npcId": npc_id})
			else:
				repair_until = now + 4000.0
				_later(4.1, func():
					if visible and repair_until > 0.0 and repair_until <= Time.get_ticks_msec():
						repair_until = 0.0
						_changed())
		"buy":
			if not (sel is String) or mx < 1:
				return
			var d: = Db.def(sel)
			var q: = maxi(1, mini(qty, mx))
			pending = {"kind": "buy", "name": str(d.get("name", sel)), "qty": q, "gold": int(inv.gold), "at": now}
			_send("shop.buy", {"npcId": npc_id, "itemId": sel, "qty": q})
			return
		"sell":
			if not (sel is int) or int(sel) >= (inv.bag as Array).size() or not (inv.bag[int(sel)] is Dictionary):
				return
			var s: Dictionary = inv.bag[int(sel)]
			var d2: = Db.def(str(s.get("itemId", "")))
			if d2.is_empty():
				return
			var q2: = maxi(1, mini(qty, int(s.get("qty", 1))))
			var needs: = int(d2.get("sellPrice", 0)) * q2 > SELL_CONFIRM_GOLD or Npc.seal_word(str(s.itemId)) != "" or int(s.get("plus", 0)) > 0
			if needs and not (confirm > now):
				confirm = now + 4000.0
				_changed()
				_later(4.1, func():
					if visible and confirm > 0.0 and confirm <= Time.get_ticks_msec():
						confirm = 0.0
						_changed())
				return
			confirm = 0.0
			pending = {"kind": "sell", "name": str(d2.get("name", s.itemId)), "qty": q2, "gold": int(inv.gold), "at": now}
			_send("shop.sell", {"npcId": npc_id, "bagSlot": int(sel), "qty": q2})
			_changed()
			return
		_:
			return
	_changed()

func _later(secs: float, f: Callable) -> void :
	if is_inside_tree():
		get_tree().create_timer(secs).timeout.connect(f)



var _p19i_ci: CanvasItem = null
var _p19i_rect: = Rect2()
var _p19i_edit: LineEdit = null
var _p19i_max: = 1

func _p19i_type(mx: int) -> void :
	if not (_p19i_ci is Control):
		return
	_p19i_max = maxi(1, mx)
	if _p19i_edit == null or not is_instance_valid(_p19i_edit):
		_p19i_edit = LineEdit.new()
		_p19i_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		_p19i_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_p19i_edit.max_length = 6
		_p19i_edit.select_all_on_focus = true
		_p19i_edit.text_submitted.connect( func(_t): _p19i_apply())
		_p19i_edit.focus_exited.connect( func(): _p19i_apply())
	if _p19i_edit.get_parent() != _p19i_ci:
		if _p19i_edit.get_parent() != null:
			_p19i_edit.get_parent().remove_child(_p19i_edit)
		(_p19i_ci as Control).add_child(_p19i_edit)
	_p19i_edit.position = _p19i_rect.position
	_p19i_edit.size = _p19i_rect.size
	_p19i_edit.add_theme_font_size_override("font_size", int(_p19i_rect.size.y * 0.42))
	_p19i_edit.text = str(qty)
	_p19i_edit.visible = true
	_p19i_edit.grab_focus()
	_p19i_edit.select_all()

func _p19i_apply() -> void :
	if _p19i_edit == null or not _p19i_edit.visible:
		return
	var t: = _p19i_edit.text.strip_edges()
	_p19i_edit.visible = false
	if t.is_valid_int():
		qty = clampi(int(t), 1, _p19i_max)
		confirm = 0.0
	_changed()

var _p191_pending: = ""


func p196_degree(ci: CanvasItem, ib: Rect2, item_id: String) -> void :
	var d: = Db.def(item_id)
	var dg: = int(d.get("degree", d.get("luckTier", 0)))
	if dg <= 0:
		return
	var tx: = "D%d" % dg
	UiTheme.text_ol(ci, Vector2(ib.position.x + 2.0 * k, ib.position.y + 10.0 * k), tx, 9.5 * k, Color.WHITE, 700)


func p213_ac_icon(ci: CanvasItem, r: Rect2) -> void :
	var t: = Db.icon_tex("arena_coin")
	if t != null:
		ci.draw_texture_rect(t, r, false)




const P288_SILK_ICON: = "res://assets/icons/jade.png"

func p288_on() -> bool:
	return npc_id != "" and Npc.p191_cur == npc_id and Npc.p288_gift_shop()

func p288_silk_icon(ci: CanvasItem, r: Rect2) -> void :
	var t = Db.art(P288_SILK_ICON)
	if t is Texture2D:
		ci.draw_texture_rect(t, r, false)





func pcd_src(v) -> Dictionary:
	if tab != "sell" or not (v is int) or int(v) < 0 or int(v) >= (inv.bag as Array).size():
		return {}
	var st = inv.bag[int(v)]
	return {"i": int(v), "stack": st} if st is Dictionary else {}

func pcd_drop(src: Dictionary, pos: Vector2) -> void :
	if pcd_over("grid", pos) or not _in_frame(pos):
		return
	_action("pick", int(src.i))
	if int((src.stack as Dictionary).get("qty", 1)) <= 1:
		_action("sell", null)






const P_PCS_S: = 0.8
const P_PCS_W: = 740.0
const P_PCS_H: = 370.0

func p_pcs_on() -> bool:
	return OS.has_feature("pc")

func _relayout() -> void :
	if not p_pcs_on():
		super._relayout()
		return
	if not visible:
		return
	k = UiTheme.k(get_viewport()) * P_PCS_S
	_css = get_viewport_rect().size / k
	var fw: = minf(_css.x - 16.0, P_PCS_W)
	var fh: = minf(_css.y - 12.0, P_PCS_H)
	_fr = Rect2(roundf((_css.x - fw) * 0.5), roundf((_css.y - fh) * 0.5), fw, fh)
	_body = Rect2(_fr.position.x + 1.0, _fr.position.y + 1.0 + HEAD_H + 1.0, _fr.size.x - 2.0, _fr.size.y - 2.0 - HEAD_H - 1.0)
	_layout_body()
	_redraw()

func p_pcs_chip_w(label: String) -> float:
	var w: = _tw(label, 13.0, 700) / k + 28.0
	if not p_pcs_on():
		return w
	for c in _chips:
		if str(c[0]) != "|":
			w = maxf(w, _tw(str(c[0]), 13.0, 700) / k + 28.0)
	return w

func p_pcs_go_h() -> float:
	return 40.0 if p_pcs_on() else 52.0

func p_pcs_go_fs() -> float:
	return 16.0 if p_pcs_on() else 18.0






func p_gender(item_id: String) -> String:
	if not p288_on():
		return ""
	var row = Npc.p288_rows.get(npc_id + "|" + item_id)
	if row is Dictionary and str(row.get("gender", "?")) != "?":
		return str(row.gender)
	var g: = str(Db.def(item_id).get("gender", "")).to_lower()
	return g if g in ["male", "female"] else ""

func p_gender_tag(ci: CanvasItem, ib: Rect2, item_id: String) -> void :
	var g: = p_gender(item_id)
	if g == "":
		return
	var t: = "Male" if g == "male" else "Female"
	var h: = 12.0 * k
	var w: = _tw(t, 9.0, 700) + 6.0 * k
	var r: = Rect2(ib.position.x, ib.end.y - h, w, h)
	ci.draw_rect(r, Color(0, 0, 0, 0.72))
	_t(ci, Vector2(r.position.x + 3.0 * k, r.position.y + 9.5 * k), t, 9.0, Color8(150, 200, 255) if g == "male" else Color8(255, 170, 205), 700)

func p_gender_card(item_id: String) -> void :
	if tab != "buy" or not (_card.get("extra") is Array):
		return
	var g: = p_gender(item_id)
	if g == "":
		return
	var t: = "Male" if g == "male" else "Female"
	var nm: = str(_card.name)
	if not (nm.contains("(Male)") or nm.contains("(Female)")):
		_card["name"] = nm.trim_suffix(" (M)").trim_suffix(" (F)").trim_suffix("(M)").trim_suffix("(F)") + " (%s)" % t
	(_card.extra as Array).insert(0, "%s characters only" % t)


func p_line_fit(parts: Array, w: float) -> float:
	var need: = 0.0
	for pp in parts:
		need += UiTheme.text_w(str(pp[0]), float(pp[1]) * k, int(pp[3])) + 6.0 * k
	return clampf(w / maxf(1.0, need), 0.62, 1.0)
