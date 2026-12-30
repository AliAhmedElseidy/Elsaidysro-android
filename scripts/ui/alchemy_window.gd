extends "res://scripts/ui/shop_base.gd"








































const Rules: = preload("res://scripts/ui/alchemy_rules.gd")

const SUSPENSE_MS: = {"enhance": 1050.0, "stone": 850.0}
const REVEAL_MS: = 900.0
const COOLDOWN_MS: = 500.0
const PANEL_MS: = 3400.0
const WATCHDOG_MS: = 6000.0
const TOP_H: = 34.0
const PAD: = 6.0
const GAP: = 6.0
const CELL_MIN: = 40.0
const CELL_GAP: = 4.0
const GO_H: = 36.0
const C_SEC: = Color(0, 0, 0, 0.35)
const C_SEC_LINE: = Color(1, 1, 1, 0.16)
const C_MAT: = Color(0.085, 0.087, 0.095, 1.0)
const C_MAT_LINE: = Color(1, 1, 1, 0.26)
const C_OK: = Color("#8fe07a")
const C_MAGIC: = Color("#6fa8ff")
const C_BLUE_H: = Color("#8cc4ff")
const C_FAIL: = Color("#ff6f5e")
const C_FAIL_SOFT: = Color("#ff9b6a")
const ICONS: = {
	"enhance": "<path d=\"M12 3l2.2 5.4L20 9l-4.4 3.8L17 19l-5-3-5 3 1.4-6.2L4 9l5.8-.6z\"/>", 
	"stone": "<path d=\"M12 3l6 5-2.5 11h-7L6 8z\"/><path d=\"M6 8h12M12 3l-2.5 16M12 3l2.5 16\"/>", 
	"use": "<path d=\"M10 3h4M11 3v4.5L6.5 16a3 3 0 0 0 2.7 4.5h5.6a3 3 0 0 0 2.7-4.5L13 7.5V3\"/><path d=\"M8.3 13h7.4\"/>", 
	"close": "<path d=\"M6 6l12 12M18 6L6 18\"/>", 
}
const WHY: = {"degree": "Wrong degree", "target": "Not for this item", "capacity": "No free magic slot", 
	"counter_cap": "Already at maximum", "unknown_opt": "No option at this degree", 
	"astral_gate": "Astral needs a higher Immortal on this item first."}
const MODE_TEXT: = {"append": "Adds a new magic attribute", "replace": "Re-rolls the existing attribute", "counter": "Adds one charge", 
	"attr": "Resets this white attribute (a new value)"}


var tab: = "enhance"
var ref = null
var sel_sig: = ""
var sel_item: = ""
var powder: = false
var stone = null
var pending: = 0.0
var phase: = "idle"
var dirty: = false
var await_ = null
var fx: = {}
var time_skew: = 0.0

var inv: = {"gold": 0, "bag": [], "equip": {}}
var me: = {"level": 0, "race": "", "gender": "male"}


var _top: = Rect2()
var _secs: = {}
var _go: = Rect2()
var _big: = Rect2()
var _card_icon: = Rect2()
var _cols: = 6
var _cw: = 40.0
var _grid: Array = []
var _card_ops: Array = []
var _card_h: = 0.0
var _center_ops: Array = []
var _center_h: = 0.0
var _view = null
var _stones: Array = []
var _fxc: Control
var _svgs: = {}

func _ready() -> void :
	super._ready()
	_add_surface("left", _draw_left)
	_add_surface("center", _draw_center)
	_add_surface("right", _draw_right)
	_fxc = Control.new()
	_fxc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fxc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fxc.draw.connect(_fx_draw)
	add_child(_fxc)


func open(arg = null) -> void :
	var ri = _root_inv()
	if ri != null and ri.visible and ri.has_method("close"):
		ri.close()
	if ri != null and ri.get("detail") != null and ri.detail.has_method("close"):
		ri.detail.close()
	_seed()
	var opts: Dictionary = arg if arg is Dictionary else {}
	tab = str(opts.get("tab", tab if tab != "" else "enhance"))
	if tab != "stone":
		tab = "enhance"
	stone = null
	_fx_reset()
	p173_open(opts)
	var r = opts.get("ref")
	if r is Dictionary and str(r.get("c", "bag")) == "equip":
		r = null
	if r is Dictionary:
		var s = _stack_at({"c": str(r.get("c", "bag")), "i": int(r.get("i", -1))})
		ref = {"c": str(r.get("c", "bag")), "i": int(r.get("i", -1))} if s != null else null
		sel_sig = Db.sig(s) if s != null else ""
		sel_item = str(s.get("itemId", "")) if s != null else ""
	elif ref == null or _stack_at(ref) == null:
		ref = null
	for n in _scroll:
		_scroll[n].s = 0.0
	visible = true
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_fx_reset()
	_press = {}
	_down = ""
	_fling = ""
	set_process(false)
	closed.emit()

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			if d.get("self") is Dictionary:
				_seed_self(d.self)
				if d.self.get("inventory") is Dictionary:
					_set_inv(d.self.inventory)
		"inv.update":
			_set_inv(d)
		"progress.update", "stats.update", "level.up":
			if d.get("level") != null:
				me.level = int(d.level)
		"item.enhanced", "stone.applied", "err", "item.adv_applied", "item.advanced":
			_on_server(t, d)
			return
		"alchemy.rates":
			p181_rates = d.duplicate(true)
		_:
			return
	if visible:
		_changed()

func _seed() -> void :
	var ri = _root_inv()
	if ri != null and ri.get("bag") is Array and not (ri.bag as Array).is_empty():
		inv = {"gold": int(ri.gold), "bag": ri.bag, "equip": ri.equip if ri.equip is Dictionary else {}}
		if ri.get("me") is Dictionary:
			for kk in ["level", "race", "gender"]:
				if ri.me.has(kk):
					me[kk] = ri.me[kk]
	var s: = _self_info()
	if not s.is_empty():
		_seed_self(s)

func _seed_self(s: Dictionary) -> void :
	if s.get("level") != null:
		me.level = int(s.level)
	if s.get("race") != null:
		me.race = str(s.race)
	if s.get("gender") != null:
		me.gender = str(s.gender)

func _set_inv(d: Dictionary) -> void :
	if d.get("bag") is Array:
		inv.bag = d.bag
	if d.get("equip") is Dictionary:
		inv.equip = d.equip
	if d.get("gold") != null:
		inv.gold = int(d.gold)

func _stack_at(r) -> Variant:
	if not (r is Dictionary):
		return null
	if str(r.c) == "bag":
		var i: = int(r.i)
		var bag: Array = inv.bag
		return bag[i] if i >= 0 and i < bag.size() and bag[i] is Dictionary else null
	var i2: = int(r.i)
	if i2 < 0 or i2 >= Db.EQUIP_SLOTS.size():
		return null
	var e = (inv.equip as Dictionary).get(Db.EQUIP_SLOTS[i2])
	return e if e is Dictionary else null

static func ref_key(r) -> String:
	return "%s:%d" % [str(r.c), int(r.i)] if r is Dictionary else ""

func _now() -> float:
	return Time.get_ticks_msec() + time_skew


func _changed() -> void :
	if not visible:
		return
	if phase != "idle":
		dirty = true
		return
	if _hold():
		return
	dirty = false
	_layout_body()
	_redraw()

func _redraw() -> void :
	super._redraw()
	if _fxc != null:
		_fxc.queue_redraw()


func _view_now() -> Variant:
	if ref is Dictionary and str(ref.get("c", "")) == "equip":
		ref = null
	if ref == null:
		return null
	var s = _stack_at(ref)
	if s == null:
		return null
	var v: = Db.view(ref, s, me)
	if str(v.itemId) != sel_item:
		ref = null
		return null
	sel_sig = str(v.sig)
	return v

func _enh_model(v: Dictionary) -> Dictionary:
	var cfg: = Rules.enhance_cfg()
	var dv: bool = Db.is_devil(v.def, str(v.itemId))
	var mp: = P173_DEVIL_MAX if dv else Rules.max_plus()
	if p181_rates is Dictionary:
		mp = p181_max(dv)
	var maxed: = int(v.plus) >= mp
	var gear_t: = "devil" if dv else str(v.def.get("type", ""))
	var elix: = Rules.elixirs_for(inv.bag, gear_t)
	var powd: = Rules.powders_for(inv.bag, 1 if dv else int(v.degree))
	var use_powder: bool = powder and not powd.is_empty()
	elix = p194_only(elix, "elix")
	if p_adv_placed():
		return p_adv_model(v)
	powd = p194_only(powd, "powd")
	use_powder = not powd.is_empty()
	var blues: Array = v.stack.get("blues", []) if v.stack.get("blues") is Array else []
	var luck: = Rules.counter_value(blues, "luck")
	var astr: = Rules.counter_value(blues, "astr")
	var ec: Dictionary = Rules.stones_cfg().get("enhanceCounters", {})
	var rate: = 0.0 if maxed else minf(1.0, Rules.enhance_rate(int(v.plus), use_powder) + (float(ec.get("luckBonusPct", 0)) / 100.0 if luck > 0.0 else 0.0))
	if dv and not maxed:
		rate = p173_devil_rate(int(v.plus), use_powder)
	if p181_rates is Dictionary and not maxed:
		rate = p181_rate(v, dv, use_powder, luck > 0.0)
	var floor_plus = ec.get("astralFloorPlus")
	var on_fail: = "The item keeps its plus."
	if p181_rates is Dictionary:
		on_fail = p181_fail_text(v, dv, astr > 0.0)
	if str(cfg.get("failurePolicy", "")) == "reset":
		if int(v.plus) == 0:
			on_fail = "Nothing is lost but the elixir."
		elif astr > 0.0 and floor_plus != null and int(v.plus) >= int(floor_plus):
			on_fail = "Astral protects: falls to +%d." % int(floor_plus)
		else:
			on_fail = "Plus resets to +0."
	return {"maxed": maxed, "elix": elix, "powd": powd, "use_powder": use_powder, "luck": luck, "rate": rate, 
		"on_fail": on_fail, "need": gear_t, "mult": float(cfg.get("powderBonusMult", 1.5)), 
		"can": not maxed and not elix.is_empty() and pending <= _now()}

func _stone_list(v: Dictionary) -> Array:
	var blues: Array = v.stack.get("blues", []) if v.stack.get("blues") is Array else []
	var ok: Array = []
	var no: Array = []
	for s in Rules.stones_in(inv.bag):
		var chk: = Rules.stone_check(s.def, v.def, blues)
		s.chk = chk
		(ok if bool(chk.ok) else no).append(s)
	var out: = ok + no
	var sel_s = null
	for s in out:
		if stone != null and int(s.i) == int(stone):
			sel_s = s

	if sel_s != null:
		stone = int(sel_s.i)
	return out

func _sel_stone() -> Variant:
	for s in _stones:
		if stone != null and int(s.i) == int(stone):
			return s
	return null


func _layout_body() -> void :
	_top = Rect2(_fr.position.x + 1.0, _fr.position.y + 1.0, _fr.size.x - 2.0, TOP_H)
	var by: = _top.end.y + 1.0 + PAD
	var bh: = _fr.end.y - 1.0 - PAD - by
	var bw: = _fr.size.x - 2.0 - PAD * 2.0 - GAP * 2.0
	var x: = _fr.position.x + 1.0 + PAD
	var ws: Array = p162_widths(bw, bh) if p162_on() else [bw * 34.0 / 100.0, bw * 30.0 / 100.0, bw * 36.0 / 100.0]
	var names: = ["left", "center", "right"]
	for i in 3:
		_secs[names[i]] = Rect2(x, by, ws[i], bh)
		x += ws[i] + GAP
	_view = _view_now()

	var lr: Rect2 = _secs.left
	var inner_l: = Rect2(lr.position + Vector2(1.0 + PAD, 1.0 + PAD), lr.size - Vector2(2.0 + PAD * 2.0, 2.0 + PAD * 2.0))
	if p162_on():
		_card_ops = []
		_card_h = 0.0
		inner_l.size = Vector2.ZERO
	else:
		_build_card(inner_l.size.x)
	_place_surface("left", inner_l)
	_scroll.left.max = maxf(0.0, _card_h - inner_l.size.y)
	_scroll.left.s = clampf(float(_scroll.left.s), 0.0, float(_scroll.left.max))
	_card_icon = Rect2(inner_l.position + Vector2(0, _card_icon_y - float(_scroll.left.s)), Vector2(44, 44))

	var cr: Rect2 = _secs.center
	var inner_c: = Rect2(cr.position + Vector2(1.0 + PAD, 1.0 + PAD), cr.size - Vector2(2.0 + PAD * 2.0, 2.0 + PAD * 2.0))
	var has_go: bool = _view != null
	_go = Rect2(inner_c.position.x, inner_c.end.y - GO_H, inner_c.size.x, GO_H) if has_go else Rect2()
	var content: = Rect2(inner_c.position, Vector2(inner_c.size.x, inner_c.size.y - (GO_H + 7.0 if has_go else 0.0)))
	if p162_on():
		_center_ops = []
		_center_h = 0.0
		p162_layout(cr)
		content.size = Vector2.ZERO
	else:
		_build_center(content.size.x)
	_place_surface("center", content)
	_scroll.center.max = maxf(0.0, _center_h - content.size.y)
	_scroll.center.s = clampf(float(_scroll.center.s), 0.0, float(_scroll.center.max))
	if not p162_on():
		_big = Rect2(content.position + _big_local - Vector2(0, float(_scroll.center.s)), Vector2(50, 50)) if tab == "enhance" and _view != null else Rect2()

	var rr: Rect2 = _secs.right
	var inner_r: = Rect2(rr.position + Vector2(1.0 + PAD, 1.0 + PAD), rr.size - Vector2(2.0 + PAD * 2.0, 2.0 + PAD * 2.0))
	_cols = maxi(1, int(floor((inner_r.size.x + CELL_GAP) / (CELL_MIN + CELL_GAP))))
	_cw = (inner_r.size.x - CELL_GAP * (_cols - 1)) / _cols
	_grid = []
	var y: = 2.0
	var list: = p194_list()
	var eq: Array = list.filter( func(e): return str(e.ref.c) == "equip")
	var bg: Array = list.filter( func(e): return str(e.ref.c) == "bag")
	for part in [["Bag", bg, "No equipment in bag"]]:
		_grid.append({"kind": "head", "y": y, "t": part[0]})
		y += 9.5 + 5.0
		var arr: Array = part[1]
		if arr.is_empty():
			_grid.append({"kind": "hint", "y": y, "t": part[2], "h": 11.0 + 28.0})
			y += 11.0 + 28.0 + 8.0
		else:
			var rows: = int(ceil(arr.size() / float(_cols)))
			var gh: = rows * _cw + (rows - 1) * CELL_GAP
			_grid.append({"kind": "grid", "y": y, "h": gh, "list": arr})
			y += gh + 8.0
		y += 2.0
	_place_surface("right", inner_r)
	_scroll.right.max = maxf(0.0, y - inner_r.size.y)
	_scroll.right.s = clampf(float(_scroll.right.s), 0.0, float(_scroll.right.max))


var _card_icon_y: = 0.0

func _build_card(w: float) -> void :
	_card_ops = []
	var v = _view
	if v == null:
		var y0: = 14.0
		for ln in ["No item selected.", "Choose one from the list."]:
			_card_ops.append(["textc", Vector2(0, y0 + 11.0), ln, 11.0, C_DIM, 400, w])
			y0 += 11.0 * 1.35
		_card_h = y0 + 14.0
		_card_icon_y = 0.0
		return
	var fsz: = 11.0
	var seal_key: = str(v.seal[0]) if not v.seal.is_empty() else ""
	var seal_col: Color = Db.SEAL_COLOR.get(seal_key, Color(0, 0, 0, 0))
	var tx: = 44.0 + 10.0
	var tw: = w - tx
	var t_ops: Array = []
	var ty: = 0.0
	var name_col: Color = seal_col if seal_key != "" else Color(0.96, 0.96, 0.97)
	var nm: = str(v.name) + ((" (+%d)" % int(v.plus)) if int(v.plus) > 0 else "")
	for ln in _wrap(nm, 13.0, tw * k, 700):
		t_ops.append(["text", Vector2(tx, ty + 13.0 * 0.95), ln, 13.0, name_col, 700])
		ty += 13.0 * 1.25
	ty += 1.0
	if str(v.kind) != "":
		t_ops.append(["text", Vector2(tx, ty + 10.5), str(v.kind), 10.5, C_DIM, 400])
		ty += 10.5 * 1.35
	var tags: Array = []
	if seal_key != "":
		tags.append([str(v.seal[1]), "seal"])
	if int(v.degree) > 0:
		tags.append(["%s Degree" % Db.ordinal(int(v.degree)), ""])
	if str(v.race) != "":
		tags.append(["Europe" if v.race == "european" else "China", "" if v.raceOk else "bad"])
	if str(v.ref.c) == "equip":
		tags.append(["Equipped", "eq"])
	if not tags.is_empty():
		ty += 4.0
		var cx: = tx
		for tg in tags:
			var tw2: = _tw(str(tg[0]), 9.5, 700 if tg[1] == "seal" else 400) / k + 12.0
			if cx + tw2 > tx + tw and cx > tx:
				cx = tx
				ty += 16.5 + 4.0
			var fill: = Color(0, 0, 0, 0.35)
			var border: = Color(1, 1, 1, 0.22)
			var tcol: = C_TEXT
			match str(tg[1]):
				"seal":
					fill = seal_col
					border = seal_col.lightened(0.25)
					tcol = Color(0.06, 0.05, 0.04)
				"eq":
					tcol = C_OK
					border = Color(C_OK, 0.45)
				"bad":
					tcol = C_FAIL
					border = Color(C_FAIL, 0.45)
			t_ops.append(["rrect", Rect2(cx, ty, tw2, 16.5), 2.0, fill, border])
			t_ops.append(["text", Vector2(cx + 6.0, ty + 3.0 + 9.5 * 0.82), str(tg[0]), 9.5, tcol, 700 if tg[1] == "seal" else 400])
			cx += tw2 + 4.0
		ty += 16.5
	var head_h: = maxf(44.0, ty)
	_card_icon_y = (head_h - 44.0) * 0.5
	_card_ops.append(["icon", Rect2(0, _card_icon_y, 44, 44), str(v.itemId), int(v.plus), int(v.qty), seal_key])
	var toff: = (head_h - ty) * 0.5
	for op in t_ops:
		var o: Array = op.duplicate()
		if o[1] is Vector2:
			o[1] = (o[1] as Vector2) + Vector2(0, toff)
		else:
			o[1] = Rect2((o[1] as Rect2).position + Vector2(0, toff), (o[1] as Rect2).size)
		_card_ops.append(o)
	var y: = head_h

	var next: Array = []
	if tab == "enhance" and int(v.plus) < Rules.max_plus() and v.gear and v.def.has("rollRanges"):
		var blues: Array = v.stack.get("blues", []) if v.stack.get("blues") is Array else []
		next = Db.stat_rows(v.def, Db.stats(v.def, float(v.stack.get("variance", 0)), int(v.plus) + 1, blues))
	if not v.rows.is_empty():
		y = _sec_head(y, w, "Basic Attributes", C_DIM)
		for i in v.rows.size():
			var r: Array = v.rows[i]
			var val: = str(r[2])
			var nx: = ""
			if i < next.size() and str(next[i][2]) != val:
				nx = "→ " + str(next[i][2])
			_card_ops.append(["text", Vector2(0, y + 1.5 + fsz), str(r[1]), fsz, C_DIM, 400])
			if nx != "":
				var nw: = _tw(nx, fsz, 700) / k
				_card_ops.append(["textr", Vector2(w, y + 1.5 + fsz), nx, fsz, C_OK, 700])
				_card_ops.append(["textr", Vector2(w - nw - 5.0, y + 1.5 + fsz), val, fsz, C_TEXT, 600])
			else:
				_card_ops.append(["textr", Vector2(w, y + 1.5 + fsz), val, fsz, C_TEXT, 600])
			y += fsz * 1.35 + 3.0
	if v.gear:
		y = _sec_head(y, w, "Magic Attributes", C_BLUE_H)
		if v.blues.is_empty():
			_card_ops.append(["text", Vector2(0, y + fsz), "No magic attributes", fsz, UiTheme.TEXT_OFF, 400])
			y += fsz * 1.35
		for b in v.blues:
			for ln in _wrap(str(b), fsz, w * k):
				_card_ops.append(["text", Vector2(0, y + 1.0 + fsz), ln, fsz, C_MAGIC, 400])
				y += fsz * 1.35 + 2.0
	var foot: Array = []
	if int(v.reqLevel) > 0:
		foot.append(["Required Lv %d" % int(v.reqLevel), C_DIM if v.reqOk else C_FAIL])
	if v.dur != null and v.maxDur != null and float(v.maxDur) > 0.0:
		foot.append(["Durability %d/%d" % [int(v.dur), int(v.maxDur)], C_FAIL if int(v.dur) == 0 else C_DIM])
	if int(v.qty) > 1 or int(v.stackMax) > 1:
		foot.append(["Quantity %s" % Db.num(int(v.qty)), C_DIM])
	if not foot.is_empty():
		y += 8.0
		_card_ops.append(["line", Rect2(0, y, w, 1)])
		y += 5.0
		var fx0: = 0.0
		for i in foot.size():
			var s: = str(foot[i][0])
			var sw: = _tw(s, 10.5) / k
			var dot: = 7.0 + _tw("·", 10.5) / k + 7.0 if i > 0 else 0.0
			if i > 0 and fx0 + dot + sw > w:
				fx0 = 0.0
				y += 10.5 * 1.35 + 2.0
				dot = 0.0
			if dot > 0.0:
				_card_ops.append(["text", Vector2(fx0 + 7.0, y + 10.5), "·", 10.5, UiTheme.TEXT_OFF, 700])
			fx0 += dot
			_card_ops.append(["text", Vector2(fx0, y + 10.5), s, 10.5, foot[i][1], 400])
			fx0 += sw
		y += 10.5 * 1.35
	_card_h = y + 4.0

func _sec_head(y: float, w: float, title: String, col: Color) -> float:
	y += 8.0
	_card_ops.append(["line", Rect2(0, y, w, 1)])
	y += 6.0
	_card_ops.append(["spaced", Vector2(0, y + 9.5 * 0.85), title.to_upper(), 9.5, col, 700, 9.5 * 0.16])
	return y + 9.5 + 4.0


var _big_local: = Vector2.ZERO

func _build_center(w: float) -> void :
	_center_ops = []
	var v = _view
	if v == null:
		var hint: = "Select an item to enhance." if tab == "enhance" else "Select an item to apply a magic stone."
		var y0: = 14.0
		for ln in _wrap(hint, 11.0, (w - 8.0) * k):
			_center_ops.append(["textc", Vector2(0, y0 + 11.0), ln, 11.0, C_DIM, 400, w])
			y0 += 11.0 * 1.35
		_center_h = y0 + 14.0
		return
	var y: = 0.0
	if tab == "enhance":
		var m: = _enh_model(v)

		var arrow_w: = 0.0
		var p: = int(v.plus)
		if bool(m.maxed):
			arrow_w = _tw("MAX", 15.0, 700, 1.5) / k
		else:
			arrow_w = (_tw("+%d" % p, 15.0, 700) + _tw("▶", 12.0, 700) + _tw("+%d" % (p + 1), 15.0, 700)) / k + 12.0
		var ow: = 50.0 + 12.0 + arrow_w
		var ox: = (w - ow) * 0.5
		y = 2.0
		_big_local = Vector2(ox, y)
		_center_ops.append(["big", Rect2(ox, y, 50, 50), str(v.itemId), p, str(v.seal[0]) if not v.seal.is_empty() else ""])
		_center_ops.append(["arrow", Vector2(ox + 62.0, y + 25.0), p, bool(m.maxed)])
		y += 50.0 + 7.0

		var elix: Array = m.elix
		var ed = elix[0].def if not elix.is_empty() else null
		var eid: = str(elix[0].id) if not elix.is_empty() else ""
		_center_ops.append(["mat", Rect2(0, y, w, 38), eid, str(ed.name) if ed != null else "Elixir (%s)" % str(m.need), 
			("Owned %s" % Db.num(Rules.qty_sum(elix))) if not elix.is_empty() else "None in bag", "missing" if elix.is_empty() else "", ""])
		y += 38.0 + 5.0
		var powd: Array = m.powd
		if not powd.is_empty() or powder:
			var pid: = str(powd[0].id) if not powd.is_empty() else ""
			_center_ops.append(["mat", Rect2(0, y, w, 38), pid, "Lucky Powder %s" % ("· ON" if bool(m.use_powder) else "· OFF"), 
				"Owned %s" % Db.num(Rules.qty_sum(powd)), "on" if bool(m.use_powder) else "", "powder"])
		else:
			_center_ops.append(["mat", Rect2(0, y, w, 38), "", "Lucky Powder", "None for %s degree" % Db.ordinal(int(v.degree)), "dim", ""])
		y += 38.0 + 7.0

		if bool(m.maxed):
			_center_ops.append(["textc", Vector2(0, y + 12.0), "Maximum plus reached", 11.5, C_TEXT, 400, w])
			y += 15.5 + 7.0
		else:

			for ln in _wrap(str(m.on_fail), 10.0, w * k):
				_center_ops.append(["textc", Vector2(0, y + 10.0), ln, 10.0, C_DIM, 400, w])
				y += 13.0
			y += 4.0
	else:
		_stones = _stone_list(v)
		var sel_s = _sel_stone()
		if _stones.is_empty():
			_center_ops.append(["textc", Vector2(0, 14.0 + 11.0), "No magic stones in your bag.", 11.0, C_DIM, 400, w])
			y = 14.0 + 11.0 * 1.35 + 14.0
		else:
			for s in _stones:
				var ok: = bool(s.chk.ok)
				var small: = "%s · %s" % [Db.ordinal(int(s.def.get("degree", 0))), str(s.chk.mode)] if ok else str(WHY.get(str(s.chk.err), str(s.chk.err)))
				_center_ops.append(["stone", Rect2(0, y, w, 36), s, small, sel_s != null and int(sel_s.i) == int(s.i)])
				y += 36.0 + 4.0
			y += 3.0
		if sel_s != null:
			if bool(sel_s.chk.ok):


				for ln in _wrap(str(MODE_TEXT.get(str(sel_s.chk.mode), "")), 11.5, w * k):
					_center_ops.append(["textc", Vector2(0, y + 11.5), ln, 11.5, C_TEXT, 400, w])
					y += 15.0
				y += 4.0
				for ln in _wrap("The stone is consumed whether it succeeds or not.", 10.0, w * k):
					_center_ops.append(["textc", Vector2(0, y + 10.0), ln, 10.0, C_DIM, 400, w])
					y += 13.0
			else:
				_center_ops.append(["textc", Vector2(0, y + 12.0), str(WHY.get(str(sel_s.chk.err), str(sel_s.chk.err))), 11.5, C_TEXT, 400, w])
				y += 15.5
			y += 4.0
	_center_h = y


func _draw() -> void :
	_hits[""] = []
	if not visible:
		return
	var vs: = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.012, 0.013, 0.016, 0.95))
	var f: = _r(_fr)
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, f, k):
		_box(self, f, 4.0, C_FRAME, Color(1, 1, 1, 0.3), 1.0)
		_corners(f)

	var tr: = _r(_top)
	_vgrad(self, tr, Color(1, 1, 1, 0.07), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(tr.position.x, tr.end.y, tr.size.x, maxf(1.0, 0.5 * k)), Color(1, 1, 1, 0.3))
	var cy: = _top.position.y + TOP_H * 0.5
	_t(self, Vector2((_top.position.x + 12.0) * k, UiTheme.baseline((cy - 8.0) * k, 16.0 * k, 16.0 * k)), "ALCHEMY", 16.0, C_TEXT, 700, 16.0 * 0.22, true)
	var tabs: = [] if p162_on() else [["enhance", "Enhance", "tab-enhance"], ["stone", "Magic Stone", "tab-stone"]]
	var tws: Array = []
	var total: = 0.0
	for tb in tabs:
		var wv: = 14.0 + 15.0 + 6.0 + _tw(str(tb[1]).to_upper(), 11.0, 700, 1.1) / k + 14.0
		tws.append(wv)
		total += wv
	total += 4.0
	var tx: = _top.get_center().x - total * 0.5
	for i in tabs.size():
		var r: = Rect2(tx, _top.end.y - 30.0, tws[i], 30.0)
		_tab_btn(r, str(tabs[i][1]), str(tabs[i][2]), str(tabs[i][0]), tab == str(tabs[i][0]))
		tx += float(tws[i]) + 4.0
	var xr: = Rect2(_top.end.x - 6.0 - 34.0, cy - 17.0, 34.0, 34.0)
	var xd: = _down == "close"
	if not load("res://scripts/ui/orig_skin.gd").art_button(self, Rect2(_r(xr).get_center() - Vector2(11, 11) * k, Vector2(22, 22) * k), "common/com_windowclose", xd):
		_box(self, _r(xr), 3.0, Color(1, 1, 1, 0.1) if xd else Color(0, 0, 0, 0), Color(1, 1, 1, 0.3), 1.0)
		_svg_at(self, "close", _r(xr).get_center(), 15.0, C_DIM)
	_hit_push("", _r(xr), "close")
	p409_x = Rect2(_r(xr).get_center() - Vector2(11, 11) * k, Vector2(22, 22) * k)

	for n in ["left", "center", "right"]:
		if p162_on() and n != "right":
			continue
		var sr: Rect2 = _secs[n]
		_box(self, _r(sr), 3.0, C_SEC, C_SEC_LINE, 1.0)
	if p162_on():
		p162_draw()

	if _view != null:
		var busy: = pending > _now()
		var en: = false
		var label: = ""
		var icon: = ""
		if tab == "enhance":
			en = bool(_enh_model(_view).can)
			label = "Fusing…" if busy else "Enhance"
			icon = "enhance"
		else:
			var ss = _sel_stone()
			en = ss != null and bool(ss.chk.ok) and not busy
			label = "Applying…" if busy else "Apply Stone"
			icon = "stone"
		_go_button(_r(_go), label, icon, "enhance" if tab == "enhance" else "apply", en)
	p409_push()

func _corners(f: Rect2) -> void :
	var o: = 14.0 * k
	var lw: = 2.0 * k * 0.75
	var c: = Color(1, 1, 1, 0.8)
	draw_rect(Rect2(f.position - Vector2(k * 0.5, k * 0.5), Vector2(o, lw)), c)
	draw_rect(Rect2(f.position - Vector2(k * 0.5, k * 0.5), Vector2(lw, o)), c)
	draw_rect(Rect2(f.end - Vector2(o - k * 0.5, lw - k * 0.5), Vector2(o, lw)), c)
	draw_rect(Rect2(f.end - Vector2(lw - k * 0.5, o - k * 0.5), Vector2(lw, o)), c)

func _tab_btn(r: Rect2, label: String, act: String, icon: String, on: bool) -> void :
	var rc: = _r(r)
	var dn: = _down == act
	var fill: = Color(1, 1, 1, 0.16) if on else (Color(1, 1, 1, 0.1) if dn else Color(0.07, 0.072, 0.08, 1.0))
	var OSk = load("res://scripts/ui/orig_skin.gd")
	var tt: Texture2D = OSk.tex("common/com_short_tab_on" if on else "common/com_short_tab_off")
	if tt == null or not OSk.nine(self, rc, tt, Rect2(8, 6, 8, 6), rc.size.y / 24.0, Color(1.15, 1.15, 1.15) if dn else Color.WHITE):
		_box(self, rc, 3.0, fill, Color(1, 1, 1, 0.8) if on else Color(1, 1, 1, 0.28), 1.0)
		if on:
			draw_rect(Rect2(rc.position.x + k, rc.end.y - 2.0 * k, rc.size.x - 2.0 * k, 2.0 * k), Color(1, 1, 1, 0.9))
	var col: = C_TEXT if on else C_DIM
	var s: = label.to_upper()
	var tw: = _tw(s, 11.0, 700, 1.1)
	var x: = rc.get_center().x - (15.0 * k + 6.0 * k + tw) * 0.5
	_svg_at(self, icon, Vector2(x + 7.5 * k, rc.get_center().y), 15.0, col)
	_t(self, Vector2(x + 21.0 * k, UiTheme.baseline(rc.position.y, rc.size.y, 11.0 * k)), s, 11.0, col, 700, 1.1)
	_hit_push("", rc, act)

func _go_button(rc: Rect2, label: String, icon: String, act: String, en: bool) -> void :
	var dn: = en and _down == act
	if p162_on() and p162_go(rc, label, act, en, dn):
		return
	var fill: = Color(1, 1, 1) if dn else C_PRIMARY
	var border: = Color(1, 1, 1, 0.95)
	var tc: = C_PRIMARY_T
	if not en:
		fill = Color(0.5, 0.505, 0.52, 0.4)
		border = Color(1, 1, 1, 0.35)
		tc = Color(0.06, 0.065, 0.075, 0.6)
	if load("res://scripts/ui/orig_skin.gd").button(self, rc, "", "disable" if not en else ("press" if dn else ""), 13.0 * k):
		tc = Color.WHITE if en else Color(1, 1, 1, 0.45)
	else:
		_box(self, rc, 3.0, fill, border, 1.0)
	var s: = label.to_upper()
	var tw: = _tw(s, 13.0, 700, 0.78)
	var x: = rc.get_center().x - (15.0 * k + 5.0 * k + tw) * 0.5
	_svg_at(self, icon, Vector2(x + 7.5 * k, rc.get_center().y), 15.0, tc)
	_t(self, Vector2(x + 20.0 * k, UiTheme.baseline(rc.position.y, rc.size.y, 13.0 * k)), s, 13.0, tc, 700, 0.78)
	if en:
		_hit_push("", rc, act)


func _cell(ci: CanvasItem, rc: Rect2, item_id: String, plus: int, qty: int, seal_key: String, radius: = 3.0, plus_fs: = 10.0, equipped: = false, sel: = false, down: = false) -> void :
	var border: = Color(1, 1, 1, 0.26)
	if seal_key != "":
		border = Db.SEAL_COLOR.get(seal_key, border)
	_box(ci, rc, radius, Color(0.12, 0.122, 0.13) if down else Color(0.055, 0.057, 0.063), border, 1.0 if seal_key == "" else 2.0)
	var tex: = Db.icon_tex(item_id, str(me.gender))
	if tex:
		var s: = rc.size * 0.84
		ci.draw_texture_rect(tex, Rect2(rc.get_center() - s * 0.5, s), false)
	if plus > 0:
		var ps: = "+%d" % plus
		UiTheme.text_ol(ci, Vector2(rc.end.x - 2.0 * k - _tw(ps, plus_fs, 700), rc.position.y + (1.0 + plus_fs * 0.82) * k), ps, plus_fs * k, Color.WHITE, 700)
	if qty > 1:
		var qs: = Db.num(qty)
		_t(ci, Vector2(rc.end.x - 3.0 * k - _tw(qs, 9.0, 700), rc.end.y - 1.5 * k), qs, 9.0, Color.WHITE, 700, 0.0, true)
	if equipped:
		_t(ci, Vector2(rc.position.x + 2.0 * k, rc.end.y - 1.5 * k), "E", 8.0, C_OK, 700, 0.0, true)
	if sel:
		_box(ci, rc, radius, Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.95), 3.0)

func _draw_left(ci: Control) -> void :
	var off: = Vector2(0, - float(_scroll.left.s))
	for op in _card_ops:
		_op(ci, op, off, ci.size.x / k)
	_fade_bottom(ci, "left")

func _draw_center(ci: Control) -> void :
	var off: = Vector2(0, - float(_scroll.center.s))
	for op in _center_ops:
		_op(ci, op, off, ci.size.x / k)
	_fade_bottom(ci, "center")

func _op(ci: Control, op: Array, off: Vector2, _w: float) -> void :
	match str(op[0]):
		"text":
			_t(ci, (op[1] + off) * k, str(op[2]), float(op[3]), op[4], int(op[5]))
		"textr":
			var p: Vector2 = op[1] + off
			_t(ci, Vector2(p.x * k - _tw(str(op[2]), float(op[3]), int(op[5])), p.y * k), str(op[2]), float(op[3]), op[4], int(op[5]))
		"textc":
			var p2: Vector2 = op[1] + off
			var tw: = _tw(str(op[2]), float(op[3]), int(op[5]))
			_t(ci, Vector2(p2.x * k + (float(op[6]) * k - tw) * 0.5, p2.y * k), str(op[2]), float(op[3]), op[4], int(op[5]))
		"spaced":
			var p3: Vector2 = op[1] + off
			var x: = _t(ci, p3 * k, str(op[2]), float(op[3]), op[4], int(op[5]), float(op[6]))
			var fx0: = p3.x * k + x + 6.0 * k
			var fw: = ci.size.x - fx0
			var n: = 8
			for i in n:
				var c: Color = op[4]
				c.a = 0.45 * (1.0 - float(i) / n)
				ci.draw_rect(Rect2(fx0 + fw * i / n, (p3.y - 9.5 * 0.35) * k, fw / n + 0.5, maxf(1.0, 0.5 * k)), c)
		"line":
			var r: Rect2 = op[1]
			ci.draw_rect(Rect2((r.position + off) * k, Vector2(r.size.x * k, maxf(1.0, 0.5 * k))), Color(1, 1, 1, 0.2))
		"rrect":
			var r2: Rect2 = op[1]
			_box(ci, Rect2((r2.position + off) * k, r2.size * k), float(op[2]), op[3], op[4], 1.0)
		"icon":
			var r3: Rect2 = op[1]
			_cell(ci, Rect2((r3.position + off) * k, r3.size * k), str(op[2]), int(op[3]), int(op[4]), str(op[5]), 3.0, 10.0)
		"big":
			var r4: Rect2 = op[1]
			var p: = int(op[3])
			var rc: = Rect2((r4.position + off) * k, r4.size * k)
			_cell(ci, rc, str(op[2]), 0, 1, str(op[4]), 4.0)
			var ps: = "+%d" % p
			_t(ci, Vector2(rc.end.x - 2.0 * k - _tw(ps, 12.0, 700), rc.position.y + (1.0 + 12.0 * 0.82) * k), ps, 12.0, Color.WHITE, 700, 0.0, true)
		"arrow":
			var pa: Vector2 = op[1] + off
			var bl: = (pa.y + 15.0 * 0.36) * k
			if bool(op[3]):
				_t(ci, Vector2(pa.x * k, bl), "MAX", 15.0, Color.WHITE, 700, 1.5)
			else:
				var x2: = pa.x * k
				x2 += _t(ci, Vector2(x2, bl), "+%d" % int(op[2]), 15.0, C_TEXT, 700) + 6.0 * k
				x2 += _t(ci, Vector2(x2, (pa.y + 12.0 * 0.36) * k), "▶", 12.0, C_DIM, 700) + 6.0 * k
				_t(ci, Vector2(x2, bl), "+%d" % (int(op[2]) + 1), 15.0, C_OK, 700)
		"mat":
			var r5: Rect2 = op[1]
			var rc5: = Rect2((r5.position + off) * k, r5.size * k)
			var state: = str(op[5])
			var act: = str(op[6])
			var dn: = act != "" and _down == act
			var border: = C_MAT_LINE
			if state == "missing":
				border = Color(C_FAIL, 0.5)
			elif state == "on":
				border = C_OK
			var a: = 0.55 if state == "dim" else 1.0
			_box(ci, rc5, 3.0, Color(0.16, 0.162, 0.17, a) if dn else Color(C_MAT, a), Color(border, border.a * a), 1.0)
			if state == "on":
				_box(ci, rc5.grow(-1.0 * k), 3.0, Color(0, 0, 0, 0), Color(C_OK, 0.25), 2.0)
			var sr: = Rect2(rc5.position + Vector2(6.0, 4.0) * k, Vector2(30, 30) * k)
			_dashed(ci, sr, Color(1, 1, 1, 0.45 * a))
			if str(op[2]) != "":
				var tex: = Db.icon_tex(str(op[2]), str(me.gender))
				if tex:
					var s: = sr.size * 0.88
					ci.draw_texture_rect(tex, Rect2(sr.get_center() - s * 0.5, s), false, Color(1, 1, 1, a))
			elif act == "" and state != "dim":
				_svg_at(ci, "use", sr.get_center(), 15.0, Color(C_DIM, a))
			var tx: = sr.end.x + 7.0 * k
			var tw: = rc5.end.x - 6.0 * k - tx
			_t(ci, Vector2(tx, rc5.position.y + (r5.size.y * 0.5 - 1.5) * k), _ellipsis(str(op[3]), 11.0, 700, tw), 11.0, Color(C_TEXT, a), 700)
			_t(ci, Vector2(tx, rc5.position.y + (r5.size.y * 0.5 + 10.5) * k), _ellipsis(str(op[4]), 10.0, 400, tw), 10.0, Color(C_FAIL if state == "missing" else C_DIM, a), 400)
			if act != "":
				_hit_push("center", rc5, act)
		"rate":
			var pr: Vector2 = op[1] + off
			var w6: = float(op[6])
			var fw: = _tw(str(op[2]), 11.5) + _tw(str(op[3]), 13.0, 700) + _tw(str(op[4]), 10.0) + _tw(str(op[5]), 11.5)
			var x3: = pr.x * k + (w6 * k - fw) * 0.5
			if fw > w6 * k:
				x3 = pr.x * k
			var bl2: = pr.y * k
			x3 += _t(ci, Vector2(x3, bl2), str(op[2]), 11.5, C_TEXT)
			x3 += _t(ci, Vector2(x3, bl2), str(op[3]), 13.0, Color.WHITE, 800)
			if str(op[4]) != "":
				x3 += _t(ci, Vector2(x3, bl2), str(op[4]), 10.0, C_OK)
			if str(op[5]) != "":
				_t(ci, Vector2(x3, bl2), _ellipsis(str(op[5]), 11.5, 400, ci.size.x - x3), 11.5, C_TEXT)
		"stone":
			var r7: Rect2 = op[1]
			var s: Dictionary = op[2]
			var rc7: = Rect2((r7.position + off) * k, r7.size * k)
			if rc7.end.y < 0.0 or rc7.position.y > ci.size.y:
				return
			var ok: = bool(s.chk.ok)
			var a: = 1.0 if ok else 0.5
			var on: bool = op[4]
			var dn: = _down == "stone" and str(_down_v) == str(s.i)
			_box(ci, rc7, 3.0, Color(0.16, 0.162, 0.17, a) if dn else Color(C_MAT, a), Color(C_MAT_LINE, C_MAT_LINE.a * a), 1.0)
			var tex: = Db.icon_tex(str(s.id), str(me.gender))
			if tex:
				ci.draw_texture_rect(tex, Rect2(rc7.position + Vector2(6.0, 4.0) * k, Vector2(28, 28) * k), false, Color(1, 1, 1, a))
			var qs: = Db.num(maxi(1, int(s.stack.get("qty", 1))))
			var qw: = _tw(qs, 10.0, 700)
			_t(ci, Vector2(rc7.end.x - 6.0 * k - qw, UiTheme.baseline(rc7.position.y, rc7.size.y, 10.0 * k)), qs, 10.0, Color(C_DIM, a), 700)
			var tx2: = rc7.position.x + 40.0 * k
			var tw2: = rc7.end.x - 6.0 * k - qw - 6.0 * k - tx2
			_t(ci, Vector2(tx2, rc7.position.y + (18.0 - 2.0) * k), _ellipsis(str(s.def.get("name", s.id)), 10.5, 700, tw2), 10.5, Color(C_TEXT, a), 700)
			_t(ci, Vector2(tx2, rc7.position.y + (18.0 + 10.0) * k), _ellipsis(str(op[3]), 9.5, 400, tw2), 9.5, Color(C_MAGIC if ok else C_FAIL, a), 400)
			if on:
				_box(ci, rc7, 3.0, Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.95), 3.0)
			_hit_push("center", rc7, "stone", int(s.i))

func _dashed(ci: CanvasItem, r: Rect2, col: Color) -> void :
	ci.draw_rect(r, Color(0.03, 0.032, 0.036, col.a / 0.45 if col.a < 0.45 else 1.0))
	var dl: = 3.0 * k
	var lw: = maxf(1.0, 0.5 * k)
	for side in 4:
		var a: Vector2
		var b: Vector2
		match side:
			0: a = r.position;b = Vector2(r.end.x, r.position.y)
			1: a = Vector2(r.end.x, r.position.y);b = r.end
			2: a = r.end;b = Vector2(r.position.x, r.end.y)
			_: a = Vector2(r.position.x, r.end.y);b = r.position
		var len: = a.distance_to(b)
		var dir: = (b - a) / len
		var t: = 0.0
		while t < len:
			ci.draw_line(a + dir * t, a + dir * minf(len, t + dl), col, lw)
			t += dl * 2.0

func _draw_right(ci: Control) -> void :
	var s: = float(_scroll.right.s)
	var vh: = ci.size.y / k
	var sel_key: = ref_key(ref)
	for g in _grid:
		var y0: float = float(g.y) - s
		match str(g.kind):
			"head":
				if y0 > vh or y0 + 12.0 < 0.0:
					continue
				var bl: = (y0 + 9.5 * 0.85) * k
				var x: = _t(ci, Vector2(0, bl), str(g.t).to_upper(), 9.5, C_TEXT, 700, 9.5 * 0.16)
				var fx0: = x + 6.0 * k
				var fw: = ci.size.x - fx0
				for i in 8:
					ci.draw_rect(Rect2(fx0 + fw * i / 8.0, bl - 9.5 * 0.35 * k, fw / 8.0 + 0.5, maxf(1.0, 0.5 * k)), Color(1, 1, 1, 0.45 * (1.0 - i / 8.0)))
			"hint":
				if y0 > vh or y0 + float(g.h) < 0.0:
					continue
				_tc(ci, _r(Rect2(0, y0, ci.size.x / k, float(g.h))), str(g.t), 11.0, C_DIM)
			"grid":
				if y0 > vh or y0 + float(g.h) < 0.0:
					continue
				var list: Array = g.list
				var first: = maxi(0, int(floor( - y0 / (_cw + CELL_GAP))))
				var last: = int(floor((vh - y0) / (_cw + CELL_GAP)))
				for row in range(first, last + 1):
					for col in _cols:
						var i: = row * _cols + col
						if i >= list.size():
							break
						var e: Dictionary = list[i]
						var key: = ref_key(e.ref)
						var r: = _r(Rect2(col * (_cw + CELL_GAP), y0 + row * (_cw + CELL_GAP), _cw, _cw))
						var st: Dictionary = e.stack
						var sl: = Db.seal(str(st.get("itemId", "")))
						_cell(ci, r, str(st.get("itemId", "")), int(st.get("plus", 0)), int(st.get("qty", 1)), str(sl[0]) if not sl.is_empty() else "", 
							3.0, 10.0, str(e.ref.c) == "equip", key == sel_key, _down == "pick" and str(_down_v) == key)
						_hit_push("right", r, "pick", key)
	_fade_bottom(ci, "right")

func _svg_at(ci: CanvasItem, key: String, c: Vector2, px: float, col: Color) -> void :
	var at: = p147_art(key)
	if at != null:
		var lit: = 1.0 if col.r > 0.8 else 0.78
		ci.draw_texture_rect(at, Rect2(c - Vector2(px, px) * k * 0.6, Vector2(px, px) * k * 1.2), false, Color(lit, lit, lit, col.a))
		return
	var ck: = "%s|%d|%s" % [key, int(px * k), col.to_html()]
	var tex: Texture2D = _svgs.get(ck)
	if tex == null and not _svgs.has(ck):
		var body: = str(ICONS.get(key, ""))
		var svg: = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\" width=\"24\" height=\"24\" fill=\"none\" stroke=\"#%s\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" opacity=\"%s\">%s</svg>" % [col.to_html(false), str(snappedf(col.a, 0.01)), body]
		var img: = Image.new()
		if img.load_svg_from_string(svg, maxf(0.25, px * k / 24.0)) == OK:
			tex = ImageTexture.create_from_image(img)
		_svgs[ck] = tex
	if tex:
		ci.draw_texture_rect(tex, Rect2(c - Vector2(px, px) * k * 0.5, Vector2(px, px) * k), false)


func _action(act: String, v) -> void :
	if act == "close":
		close()
		return
	if phase != "idle":
		return
	match act:
		"tab-enhance", "tab-stone":
			tab = "stone" if act == "tab-stone" else "enhance"
			_fx_clear()
			_scroll.center.s = 0.0
			_changed()
			return
		"pick":
			if _p194_long:
				_p194_long = false
				return
			var parts: = str(v).split(":")
			var r: = {"c": parts[0], "i": int(parts[1])}
			var s = _stack_at(r)
			if s == null:
				return
			if p194_place(r, s):
				_changed()
				return
			ref = r
			sel_sig = Db.sig(s)
			sel_item = str(s.get("itemId", ""))
			stone = null
			_scroll.left.s = 0.0
			_fx_clear()
			_changed()
			return
		"powder":
			powder = not powder
			_changed()
			return
		"stone":
			stone = int(v)
			_changed()
			return
		"unslot":
			p194_unslot(str(v))
			_changed()
			return
	if pending > _now() or ref == null:
		return
	var s0 = _stack_at(ref)
	if s0 == null:
		_changed()
		return
	var view: = Db.view(ref, s0, me)
	if str(view.itemId) != sel_item or str(view.sig) != sel_sig:
		_changed()
		return
	if act == "enhance" and p_adv_placed():
		p_adv_fuse(view)
		return
	if act == "enhance":
		var dv2: bool = Db.is_devil(view.def, str(view.itemId))
		var elix: = p194_only(Rules.elixirs_for(inv.bag, "devil" if dv2 else str(view.def.get("type", ""))), "elix")
		if elix.is_empty() or int(view.plus) >= Rules.max_plus():
			return
		var powd: Array = p194_only(Rules.powders_for(inv.bag, 1 if dv2 else int(view.degree)), "powd")
		var d: = {"target": {"c": str(ref.c), "i": int(ref.i)}, "elixir": {"c": "bag", "i": int(elix[0].i)}}
		if not powd.is_empty():
			d["powder"] = {"c": "bag", "i": int(powd[0].i)}
		pending = _now() + WATCHDOG_MS
		await_ = {"kind": "enhance", "key": ref_key(ref), "from": int(view.plus), "name": str(view.name), "adv": int(view.get("adv", 0))}
		_fx_start("enhance", view)
		_elixir_snd("use")
		_send("item.enhance", d)
		return
	if act == "apply":
		if p194_mat.get("stone") is Dictionary:
			if p194_get("stone") == null:
				_p388_toast("The stone is no longer in your bag - place it again.")
				return
			stone = int(p194_mat.stone.i)
		if stone == null:
			_p388_toast("Place a magic stone first.")
			return
		var ss = _stack_at({"c": "bag", "i": int(stone)})
		var sd: = Db.def(str(ss.get("itemId", ""))) if ss != null else {}
		if not (str(sd.get("type", "")) in ["magicstone", "attrstone"]):
			return
		var p390_c: = Rules.stone_check(sd, view.def, view.stack.get("blues", []) if view.stack.get("blues") is Array else [])
		if not bool(p390_c.get("ok", false)):
			_p388_toast("%s: %s" % [str(sd.get("name", "This stone")), str(WHY.get(str(p390_c.get("err", "")), "it does not fit this item"))])
			return
		pending = _now() + WATCHDOG_MS
		await_ = {"kind": "stone", "key": ref_key(ref), "name": str(view.name), "effect": str(sd.get("name", "")), "attr": str(sd.get("type", "")) == "attrstone"}
		_fx_start("stone", view)
		_elixir_snd("use")
		_send("stone.apply", {"target": {"c": str(ref.c), "i": int(ref.i)}, "stone": {"c": "bag", "i": int(stone)}})


func _on_server(t: String, d: Dictionary) -> void :
	if not visible or await_ == null or phase != "processing":
		return
	var w: Dictionary = await_
	var r: = {}
	if w.kind == "adv" and t in ["item.enhanced", "item.adv_applied", "item.advanced"]:
		r = p_adv_result(w, d)
	elif t == "item.enhanced" and w.kind == "enhance":
		var plus: = int(d.get("plus", 0)) if d.get("plus") != null else 0
		if bool(d.get("success", false)):
			r = {"ok": true, "kind": "enhance", "title": "Enhancement Success", "body": "%s is now +%d" % [w.name, plus], "num": "+%d" % plus, "badge": "+%d" % plus}
		elif bool(d.get("destroyed", false)):
			r = {"ok": false, "kind": "enhance", "title": "Item Destroyed", "destroyed": true, 
				"body": "%s was destroyed." % w.name, "num": "X", "badge": ""}
		else:
			r = {"ok": false, "kind": "enhance", "title": "Enhancement Failed", "destroyed": bool(d.get("destroyed", false)), 
				"body": ("%s fell to +%d" % [w.name, plus]) if plus < int(w.from) else ("%s stays +%d" % [w.name, plus]), "num": "+%d" % plus, "badge": "+%d" % plus}
	elif t == "stone.applied" and w.kind == "stone":
		var asm: = ""
		if d.get("assimilation") is Dictionary and d.assimilation.get("kind") != null:
			asm = str(d.assimilation.kind)
		if bool(d.get("success", false)) and bool(w.get("attr", false)):
			r = {"ok": true, "magic": true, "kind": "stone", "title": "Attribute Stone Applied", 
				"body": "%s: a new value from %s%s%s" % [w.name, w.effect, p212_attr_pct(d), (" (assimilation: %s)" % asm.replace("_", " ")) if asm != "" and asm != "prevented" else ""]}
		elif bool(d.get("success", false)):
			r = {"ok": true, "magic": true, "kind": "stone", "title": "Magic Stone Applied", 
				"body": p_magic_body(w, d, asm)}
		else:
			r = {"ok": false, "kind": "stone", "title": "Magic Stone Failed", "body": "%s shattered" % w.effect}
	elif t == "err":
		var why = d.get("key") if d.get("key") != null else (d.get("code") if d.get("code") != null else "error")
		var p212_t: = str(load("res://scripts/ui/err_toast.gd").text_of(str(d.get("code", "")), str(d.get("key", "")), d.get("params")))
		if str(d.get("key", "")) == "err.stone.counter_cap" and str(w.get("effect", "")).contains("Astral"):
			p212_t = P388_ASTRAL
		r = {"ok": false, "kind": w.kind, "title": "Rejected", "body": p212_t if p212_t != "" else "The server refused it (%s)" % str(why)}
	else:
		return
	p_adv_body(w, r)
	await_ = null
	fx.reveal_at = maxf(_now(), float(fx.t0) + float(SUSPENSE_MS.get(str(w.kind), 1000.0)))
	fx.result = r
	set_process(true)


func _fx_reset() -> void :
	phase = "idle"
	await_ = null
	pending = 0.0
	dirty = false
	fx = {}
	if _fxc != null:
		_fxc.queue_redraw()

func _fx_clear() -> void :
	if phase != "idle":
		return
	fx = {}
	if _fxc != null:
		_fxc.queue_redraw()

func _fx_start(kind: String, v: Dictionary) -> void :
	var item: = _big if kind == "enhance" and _big.size.x > 0.0 else _card_icon
	var mid: Rect2 = _secs.get("center", Rect2())
	var size: = maxf(item.size.x, 48.0)
	var c: = item.get_center()
	fx = {"kind": kind, "t0": _now(), "cx": c.x, "cy": c.y, "size": size, "go": _go, "mid": mid, 
		"seal": str(v.seal[0]) if not v.seal.is_empty() else "", "item": str(v.itemId), 
		"badge": ("+%d" % int(v.plus)) if kind == "enhance" else "", "state": "charge", "num": ""}
	phase = "processing"
	set_process(true)
	_redraw()

func _elixir_snd(kind: String) -> void :
	var au = SroAudio.instance if SroAudio.instance != null else null
	if au != null and au.has_method("elixir"):
		au.elixir(kind)




func _result_feedback(r: Dictionary) -> void :
	if str(r.get("title", "")) == "Rejected":
		return
	if bool(r.get("ok", false)):
		_elixir_snd("suc")
		var m = root.get("main") if root != null else null
		var se = m.get("self_ent") if m != null else null
		if se != null and is_instance_valid(se):
			FxPlayer.play("res://assets/fx/effects/system/system_item_elixir.json", se, {"duration_ms": 2500.0, "loop": false})
	else:
		_elixir_snd("des" if bool(r.get("destroyed", false)) else "fail")

func _reveal(r: Dictionary) -> void :
	if not visible:
		return
	_result_feedback(r)
	phase = "reveal"
	pending = 0.0
	fx.state = "ok" if bool(r.get("ok", false)) else "bad"
	fx.magic = bool(r.get("magic", false))
	fx.title = str(r.get("title", ""))
	fx.body = str(r.get("body", ""))
	if r.get("num") != null:
		fx.num = str(r.num)
	if r.get("badge") != null:
		fx.badge = str(r.badge)
	fx.tr = _now()

	dirty = false
	_layout_body()
	super._redraw()

func _fx_step() -> void :
	if fx.is_empty():
		return
	var now: = _now()
	if phase == "processing":
		if fx.has("result") and now >= float(fx.reveal_at):
			var r: Dictionary = fx.result
			fx.erase("result")
			_reveal(r)
		elif not fx.has("result") and now >= float(fx.t0) + WATCHDOG_MS:
			await_ = null
			_reveal({"ok": false, "kind": fx.kind, "title": "No Response", "body": "The server did not answer. Check your bag before trying again."})
	if fx.has("tr"):
		var tr: = float(fx.tr)
		if phase == "reveal" and now >= tr + REVEAL_MS:
			phase = "cooldown"
		if phase == "cooldown" and now >= tr + REVEAL_MS + COOLDOWN_MS:
			phase = "idle"
			fx.settle = tr + REVEAL_MS + COOLDOWN_MS
			if dirty:
				_changed()
			else:
				super._redraw()
		if phase == "idle" and now >= tr + PANEL_MS + 360.0:
			fx = {}
	_fxc.queue_redraw()

func fx_active() -> bool:
	return not fx.is_empty()

func _process(dt: float) -> void :

	if _fling != "" and absf(_vel) > 0.0:
		_vel *= exp( - dt * 3.2)
		if absf(_vel) < 25.0:
			_vel = 0.0
		var before: = float(_scroll[_fling].s)
		_scroll_to(_fling, before + _vel * dt)
		if is_equal_approx(before, float(_scroll[_fling].s)):
			_vel = 0.0
	else:
		_fling = ""
	_fx_step()
	if _fling == "" and fx.is_empty():
		set_process(false)


static func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func _fx_draw() -> void :
	p162_fx()
	if fx.is_empty() or not visible:
		return
	var ci: = _fxc
	var now: = _now()
	var t0: = float(fx.t0)
	var st: = str(fx.state)
	var tr: = float(fx.get("tr", now))
	var since: = (now - tr) / 1000.0 if fx.has("tr") else -1.0
	var settle_a: = 1.0
	if fx.has("settle"):
		settle_a = 1.0 - clampf((now - float(fx.settle)) / 350.0, 0.0, 1.0)
	var fr: = _r(_fr)
	var c: = Vector2(float(fx.cx), float(fx.cy)) * k
	var size: = float(fx.size) * k
	var ok_col: = C_MAGIC if bool(fx.get("magic", false)) else C_OK

	var dim_a: = clampf((now - t0) / 250.0, 0.0, 1.0) * settle_a
	if dim_a > 0.0:
		ci.draw_rect(fr, Color(0, 0, 0, 0.62 * dim_a))
	if settle_a > 0.0:
		var ca: = settle_a

		var gs: = 1.0
		var ga: = 0.0
		var gcol: = Color(1, 1, 1)
		if st == "charge":
			var ph: = fmod((now - t0) / 460.0, 2.0)
			var b: = ph if ph <= 1.0 else 2.0 - ph
			gs = lerpf(0.88, 1.08, b)
			ga = lerpf(0.55, 1.0, b) * clampf((now - t0) / 300.0, 0.0, 1.0)
		elif st == "ok":
			var tt: = clampf(since / 0.8, 0.0, 1.0)
			gs = lerpf(1.0, 1.35, tt / 0.3) if tt < 0.3 else lerpf(1.35, 1.1, (tt - 0.3) / 0.7)
			ga = lerpf(1.0, 0.55, maxf(0.0, tt - 0.3) / 0.7)
			gcol = ok_col
		else:
			var tt2: = clampf(since / 0.6, 0.0, 1.0)
			gs = lerpf(1.05, 0.3, tt2)
			ga = 1.0 - tt2
			gcol = C_FAIL
		for i in 6:
			var rr: = size * 1.25 * gs * (1.0 - i * 0.14)
			if not p162_on():
				ci.draw_circle(c, rr, Color(gcol, 0.07 * ga * ca))

		var ring_a: = 0.0 if p162_on() else clampf((now - t0) / 300.0, 0.0, 1.0)
		var r1: = size * 0.86
		var r2: = size * 0.7
		var rot: = (now - t0) / 2600.0 * TAU
		var rot2: = - (now - t0) / 1500.0 * TAU
		var rcol: = Color(1, 1, 1, 0.8)
		if st == "ok":
			var tt3: = clampf(since / 0.6, 0.0, 1.0)
			r1 *= lerpf(1.0, 1.7, tt3)
			ring_a = 1.0 - tt3
			rcol = Color(ok_col, 0.85)
		elif st == "bad":
			var tt4: = clampf(since / 0.45, 0.0, 1.0)
			r1 *= lerpf(1.0, 0.7, tt4)
			ring_a = 1.0 - tt4
			rcol = Color(C_FAIL, 0.7)
		if ring_a > 0.0:
			_dash_circle(ci, c, r1, rot, 24, Color(rcol, rcol.a * ring_a * ca), maxf(1.0, 1.5 * k))
			if st == "charge":
				_dash_circle(ci, c, r2, rot2, 40, Color(1, 1, 1, 0.75 * ring_a * ca), maxf(1.0, 1.0 * k))

		for i in 8:
			var ang: = deg_to_rad(i * 45.0 + 22.0) - PI * 0.5
			var dirv: = Vector2(cos(ang), sin(ang))
			var dist: = 0.0
			var sa: = 0.0
			if st == "charge":
				var delay: = 0.0
				if i % 2 == 1: delay = 0.16
				if (i + 1) % 3 == 0: delay = 0.31
				if i % 4 == 0: delay = 0.45
				var ph2: = fposmod((now - t0) / 1000.0 - delay, 0.62) / 0.62
				dist = lerpf(1.35, 0.45, ph2) * size
				sa = (ph2 / 0.35) if ph2 < 0.35 else (1.0 - (ph2 - 0.35) / 0.65)
			elif st == "ok" and since < 0.7:
				var ph3: = since / 0.7
				dist = lerpf(0.5, 1.7, ph3) * size
				sa = 1.0 - ph3
			if sa > 0.0:
				var p0: = c + dirv * dist
				ci.draw_line(p0 - dirv * 5.5 * k, p0 + dirv * 5.5 * k, Color(1, 1, 1, sa * ca), maxf(1.0, 3.0 * k * 0.6), true)

		var sc: = 1.0
		var shake: = 0.0
		if st == "charge":
			var ph4: = fmod((now - t0) / 460.0, 2.0)
			sc = lerpf(1.0, 1.06, ph4 if ph4 <= 1.0 else 2.0 - ph4)
		elif st == "ok" and since < 0.7:
			var ph5: = since / 0.7
			sc = lerpf(1.0, 1.16, ph5 / 0.28) if ph5 < 0.28 else lerpf(1.16, 1.0, (ph5 - 0.28) / 0.72)
		elif st == "bad" and since < 0.42:
			var ph6: = since / 0.42
			var keys: = [[0.0, 0.0], [0.15, -5.0], [0.3, 5.0], [0.45, -4.0], [0.6, 3.0], [0.8, -1.0], [1.0, 0.0]]
			for j in keys.size() - 1:
				if ph6 >= keys[j][0] and ph6 <= keys[j + 1][0]:
					shake = lerpf(keys[j][1], keys[j + 1][1], (ph6 - keys[j][0]) / (keys[j + 1][0] - keys[j][0]))
		var isz: = size * sc
		var ir: = Rect2(c + Vector2(shake * k, 0) - Vector2(isz, isz) * 0.5, Vector2(isz, isz))
		var border: = Color(1, 1, 1, 0.6)
		if str(fx.seal) != "":
			border = Db.SEAL_COLOR.get(str(fx.seal), border)
		if st == "bad":
			border = Color("#7a2f1f")
		_box(ci, ir, 4.0, Color(0.055, 0.057, 0.063, ca), Color(border, border.a * ca), 1.5)
		var tex: = Db.icon_tex(str(fx.item), str(me.gender))
		if tex:
			var mod: = Color(1, 1, 1, ca)
			if st == "bad":
				var dl: = clampf(since / 0.6, 0.0, 1.0)
				mod = Color(lerpf(1.0, 0.5, dl), lerpf(1.0, 0.5, dl), lerpf(1.0, 0.52, dl), ca)
			ci.draw_texture_rect(tex, Rect2(ir.position + ir.size * 0.08, ir.size * 0.84), false, mod)
		if str(fx.badge) != "":
			var bcol: = Color.WHITE if st == "charge" else (ok_col if st == "ok" else C_FAIL_SOFT)
			var bs: = 12.0
			if st == "ok" and since >= 0.1 and since < 0.6:
				bs = lerpf(22.8, 12.0, (since - 0.1) / 0.5)
			_t(ci, Vector2(ir.end.x - 3.0 * k - _tw(str(fx.badge), bs, 800), ir.position.y + (1.0 + bs * 0.82) * k), str(fx.badge), bs, Color(bcol, ca), 800, 0.0, true)

		if st == "bad" and since > 0.05:
			var prog: = clampf((since - 0.05) / 0.32, 0.0, 1.0)
			var paths: = [[[52, 6], [45, 28], [57, 41], [41, 58], [53, 73], [46, 95]], [[57, 41], [77, 49]], [[41, 58], [22, 65]], [[53, 73], [66, 86]]]
			for pth in paths:
				var pts: = PackedVector2Array()
				var tot: = 0.0
				for j in range(1, pth.size()):
					tot += Vector2(pth[j][0], pth[j][1]).distance_to(Vector2(pth[j - 1][0], pth[j - 1][1]))
				var left: = tot * prog
				pts.append(ir.position + Vector2(pth[0][0], pth[0][1]) / 100.0 * ir.size)
				for j in range(1, pth.size()):
					var a: = Vector2(pth[j - 1][0], pth[j - 1][1])
					var b: = Vector2(pth[j][0], pth[j][1])
					var sl: = a.distance_to(b)
					if left <= 0.0:
						break
					var e: = b if left >= sl else a + (b - a) * (left / sl)
					pts.append(ir.position + e / 100.0 * ir.size)
					left -= sl
				if pts.size() > 1:
					ci.draw_polyline(pts, Color(C_FAIL_SOFT, ca), maxf(1.0, 2.4 / 100.0 * ir.size.x), true)

		if str(fx.num) != "" and since >= 0.0:
			var ns: = 30.0
			var na: = 0.0
			var ny: = 0.0
			var ncol: = ok_col
			if st == "ok":
				var q: = clampf(since / 0.8, 0.0, 1.0)
				if q < 0.45:
					ns *= lerpf(0.4, 1.25, q / 0.45);na = q / 0.45;ny = lerpf(0.0, -0.12, q / 0.45)
				else:
					ns *= lerpf(1.25, 1.0, (q - 0.45) / 0.55);na = 1.0;ny = lerpf(-0.12, -0.08, (q - 0.45) / 0.55)
			else:
				ncol = C_FAIL_SOFT
				var q2: = clampf(since / 0.7, 0.0, 1.0)
				if q2 < 0.4:
					ns *= lerpf(1.15, 1.0, q2 / 0.4);na = q2 / 0.4;ny = lerpf(-0.2, 0.0, q2 / 0.4)
				else:
					ns *= lerpf(1.0, 0.95, (q2 - 0.4) / 0.6);na = lerpf(1.0, 0.9, (q2 - 0.4) / 0.6);ny = lerpf(0.0, 0.12, (q2 - 0.4) / 0.6)
			var nw: = _tw(str(fx.num), ns, 800)
			var np: = c + Vector2( - nw * 0.5, ny * ns * k + ns * 0.36 * k)
			_t(ci, np, str(fx.num), ns, Color(ncol, na * ca), 800, 0.0, true)

	var go: Rect2 = fx.go
	if go.size.x > 0.0:
		var gauge_a: = 1.0 if st == "charge" else 1.0 - clampf(since / 0.22, 0.0, 1.0)
		if gauge_a > 0.0 and p162_on():
			var gr0: = _r(go)
			var bt: = p162_t("alcm_button_01_disable")
			if bt != null:
				ci.draw_texture_rect(bt, gr0, false, Color(1, 1, 1, gauge_a))
			UiTheme.text(ci, Vector2(gr0.position.x, UiTheme.baseline(gr0.position.y, gr0.size.y, 12.0 * k)), "Fusing...", 12.0 * k, Color(1, 1, 1, 0.8 * gauge_a), 700, HORIZONTAL_ALIGNMENT_CENTER, gr0.size.x, true)
		elif gauge_a > 0.0:
			var gr: = _r(go)
			_box(ci, gr, 3.0, Color(0.05, 0.052, 0.058, gauge_a), Color(1, 1, 1, 0.8 * gauge_a), 1.0)
			var dur: = float(SUSPENSE_MS.get(str(fx.kind), 1000.0))
			var p: = _ease((now - t0) / dur)
			var fw: = (gr.size.x - 2.0 * k) * p
			_vgrad(ci, Rect2(gr.position + Vector2(k, k), Vector2(fw, gr.size.y - 2.0 * k)), Color(0.55, 0.56, 0.6, gauge_a), Color(0.85, 0.86, 0.9, gauge_a))
			for j in 4:
				ci.draw_circle(Vector2(gr.position.x + k + fw, gr.get_center().y), (10.0 - j * 2.2) * k, Color(1, 1, 1, 0.1 * gauge_a))
			var lbl: = "CHANNELING" if str(fx.kind) == "enhance" else "BINDING"
			var fl: = 0.7 + 0.3 * absf(sin((now - t0) / 420.0 * PI))
			var lw: = _tw(lbl, 12.0, 700, 12.0 * 0.24)
			_t(ci, Vector2(gr.get_center().x - lw * 0.5, UiTheme.baseline(gr.position.y, gr.size.y, 12.0 * k)), lbl, 12.0, Color(1, 1, 1, fl * gauge_a), 700, 12.0 * 0.24, true)

	if st != "charge" and since >= 0.0:
		var fd: = 0.75 if st == "ok" else 0.6
		var q3: = since / fd
		if q3 < 1.0:
			var fa: = (q3 / 0.14) if q3 < 0.14 else 1.0 - (q3 - 0.14) / 0.86
			var fcol: = Color(0.9, 1.0, 0.9) if st == "ok" and not bool(fx.get("magic", false)) else (Color(0.84, 0.9, 1.0) if st == "ok" else Color(1.0, 0.45, 0.25))
			for j in 7:
				ci.draw_circle(c, size * (0.4 + j * 0.9), Color(fcol, 0.1 * fa * (1.0 - j / 7.0)))

	if fx.has("title") and since >= 0.14:
		var pa: = clampf((since - 0.14) / 0.4, 0.0, 1.0)
		var dy: = (1.0 - pa) * 8.0
		var out: = (now - tr - PANEL_MS) / 340.0
		if out > 0.0:
			pa *= 1.0 - clampf(out, 0.0, 1.0)
		if pa > 0.0:
			var mid: Rect2 = fx.mid
			var pw: = maxf(mid.size.x - 12.0, 120.0)
			var lines: = _wrap(str(fx.body), 12.5, (pw - 24.0) * k, 500)
			var ph: = 10.0 + 12.5 * 1.2 + 5.0 + lines.size() * 12.5 * 1.3 + 11.0
			var top: = minf(float(fx.cy) + float(fx.size) * 0.5 + 14.0, mid.end.y - 96.0)
			var pr: = _r(Rect2(mid.position.x + 6.0, top + dy, pw, ph))
			var bcol: = ok_col if st == "ok" else C_FAIL
			var p162_fr: bool = p162_on() and load("res://scripts/ui/orig_skin.gd").frame9(ci, pr, "frame/msgbox2_window_", k * 0.5, "", Color(0.02, 0.02, 0.025, 0.92 * pa), Color(1, 1, 1, pa))
			if not p162_fr:
				_box(ci, pr, 3.0, Color(0.06, 0.062, 0.07, 0.97 * pa) if st == "ok" else Color(0.1, 0.05, 0.045, 0.97 * pa), Color(bcol, 0.85 * pa), 1.0)
			var n: = 0 if p162_fr else 10
			for j in n:
				var tt5: = (float(j) + 0.5) / n
				var aa: = 1.0 - absf(tt5 - 0.5) * 2.0
				ci.draw_rect(Rect2(pr.position.x + pr.size.x * (0.1 + 0.8 * j / n), pr.position.y - k, pr.size.x * 0.8 / n + 0.5, 2.0 * k), Color(bcol, aa * pa))
			var title: = str(fx.title).to_upper()
			var tw: = _tw(title, 12.5, 700, 12.5 * 0.09)
			_t(ci, Vector2(pr.get_center().x - minf(tw, pr.size.x - 24.0 * k) * 0.5, pr.position.y + (10.0 + 12.5 * 0.95) * k), _ellipsis(title, 12.5, 700, pr.size.x - 24.0 * k), 12.5, Color(bcol, pa), 700, 12.5 * 0.09, true)
			var yy: = pr.position.y + (10.0 + 12.5 * 1.2 + 5.0) * k
			for ln in lines:
				var lw2: = _tw(ln, 12.5, 500)
				_t(ci, Vector2(pr.get_center().x - lw2 * 0.5, yy + 12.5 * 0.95 * k), ln, 12.5, Color(C_TEXT, pa), 500)
				yy += 12.5 * 1.3 * k

func _dash_circle(ci: CanvasItem, c: Vector2, r: float, rot: float, n: int, col: Color, w: float) -> void :
	for i in n:
		var a0: = rot + TAU * i / n
		var a1: = a0 + TAU / n * 0.55
		ci.draw_arc(c, r, a0, a1, 4, col, w, true)



func hit_center(act: String, v = null) -> Vector2:
	for n in _surf:
		var c: Control = _surf[n]
		for h in _hits.get(n, []):
			if str(h[1]) == act and (v == null or str(h[2]) == str(v)):
				return (h[0] as Rect2).get_center() + c.position
	for h in _hits.get("", []):
		if str(h[1]) == act and (v == null or str(h[2]) == str(v)):
			return (h[0] as Rect2).get_center()
	return Vector2(-1, -1)


const P147_ART: = {"enhance": "res://assets/ui/hd/hd/icons/native/item/etc/archemy_reinforce_recipe_weapon_b@2x.png", 
	"stone": "res://assets/ui/hd/hd/icons/native/item/etc/archemy_magicstone_str@2x.png", 
	"use": "res://assets/ui/menu/alchemy.png"}
var _p147_art: = {}

func p147_art(key: String) -> Texture2D:
	if not _p147_art.has(key):
		var p: = str(P147_ART.get(key, ""))
		_p147_art[key] = load(p) if p != "" and ResourceLoader.exists(p) else null
	return _p147_art[key]









const P162_W: = 376.0
const P162_H: = 378.0
const P162_INK: = Color(0.24, 0.15, 0.07)
var _p162_box: = Rect2()
var _p162_s: = 1.0

func p162_on() -> bool:
	return load("res://scripts/ui/orig_skin.gd").tex("orig2/alcm_window_1") != null

func p162_widths(bw: float, bh: float) -> Array:
	var box_w: = minf(bh * P162_W / P162_H, bw * 0.6)
	return [0.0, box_w, maxf(0.0, bw - box_w)]

func p162_t(k2: String) -> Texture2D:
	return load("res://scripts/ui/orig_skin.gd").tex("orig2/" + k2)

func p162_at(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(_p162_box.position + Vector2(x, y) * _p162_s, Vector2(w, h) * _p162_s)

func p162_layout(cr: Rect2) -> void :
	_p162_s = minf(cr.size.x / P162_W, cr.size.y / P162_H)
	var sz: = Vector2(P162_W, P162_H) * _p162_s
	_p162_box = Rect2(cr.position + (cr.size - sz) * 0.5, sz)
	var by: = 178.0
	_go = p162_at(136.0, 150.0 + by, 104.0, 28.0) if _view != null else Rect2()
	_big = p162_at(57.0, 222.0, 34.0, 34.0) if _view != null else Rect2()
	_card_icon = _big

func p162_draw() -> void :
	var b: = _p162_box
	var w1: = p162_t("alcm_window_1")
	var pan: = p162_t("alcm_window_quick_mastery")
	if pan != null:
		var ph: = 228.0
		draw_texture_rect(pan, _r(p162_at(0, 150, P162_W, ph)), false)
	if w1 != null:
		draw_texture_rect(w1, _r(p162_at(0, 0, P162_W, 172)), false)
	var fs: = 10.5 * _p162_s / 0.85
	var tr: = _r(p162_at(10, 14, 355, 22))
	UiTheme.text(self, Vector2(tr.position.x, UiTheme.baseline(tr.position.y, tr.size.y, fs * k)), "Alchemy", fs * k, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, true)

	if _view != null:
		var big: = _r(_big)
		var tex: = Db.icon_tex(str(_view.itemId), str(me.gender))
		if tex:
			draw_texture_rect(tex, big, false)
		if int(_view.plus) > 0:
			var ps: = "+%d" % int(_view.plus)
			UiTheme.text_ol(self, Vector2(big.end.x - _tw(ps, 11.0, 700), big.position.y + 11.0 * k), ps, 11.0 * k, Color.WHITE, 700)

	var lines: Array = []
	if _view == null:
		lines.append(["Tap an item in your bag to place it in the circle.", 11.0, 400])
		p194_slots()
	elif tab == "enhance":
		var m: = _enh_model(_view)
		var elix: Array = m.elix
		p194_slots()
		var p: = int(_view.plus)
		lines.append(["%s  %s" % [str(_view.name), ("MAX" if bool(m.maxed) else "+%d  >  +%d" % [p, p + int(m.get("step", 1))])], 11.5, 700])
		p_adv_note(lines, m, p)
		if bool(m.maxed):
			lines.append(["Maximum plus reached", 11.0, 400])
		else:
			if elix.is_empty():
				lines.append(["Place an elixir or a magic stone.", 11.0, 700])
			lines.append([str(m.on_fail), 10.0, 400])
			if not (m.powd as Array).is_empty() and not elix.is_empty():
				lines.append(["Lucky Powder in use." if bool(m.use_powder) else "Tap the Lucky Powder to use it.", 10.0, 700])
	else:
		_stones = _stone_list(_view)
		var sel_s = _sel_stone()
		p194_slots()
		lines.append([str(_view.name), 11.5, 700])
		if _stones.is_empty():
			lines.append(["No magic stones in your bag.", 11.0, 400])
		elif sel_s != null and bool(sel_s.chk.ok):
			lines.append([str(MODE_TEXT.get(str(sel_s.chk.mode), "")), 11.0, 700])
			lines.append(["The stone is consumed whether it succeeds or not.", 10.0, 400])
		elif sel_s != null:
			lines.append([str(WHY.get(str(sel_s.chk.err), str(sel_s.chk.err))), 11.0, 700])
	var pr: = p162_at(39, 92, 300, 56)
	var y: = pr.position.y
	for ln in lines:
		var fz: float = float(ln[1]) * _p162_s / 0.85
		var txt: = _ellipsis(str(ln[0]), fz, int(ln[2]), pr.size.x * k)
		UiTheme.text(self, Vector2(pr.position.x * k, UiTheme.baseline(y * k, fz * 1.35 * k, fz * k)), txt, fz * k, P162_INK, int(ln[2]), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x * k)
		y += fz * 1.35

func p162_slot(n: int, item_id: String, qty: int, on: bool, act: String, v, dim: = false) -> void :
	var r: = _r(p162_at(164.0 + n * 48.0, 224.0, 32.0, 32.0))
	if item_id != "":
		var tex: = Db.icon_tex(item_id, str(me.gender))
		if tex:
			draw_texture_rect(tex, r, false, Color(1, 1, 1, 0.45 if dim else 1.0))
		if qty > 1:
			var qs: = Db.num(qty)
			_t(self, Vector2(r.end.x - 2.0 * k - _tw(qs, 9.0, 700), r.end.y - 2.0 * k), qs, 9.0, Color.WHITE, 700, 0.0, true)
	if on:
		_box(self, r.grow(1.5 * k), 2.0, Color(1, 1, 1, 0.0), Color(1.0, 0.85, 0.4, 0.95), 2.0)
	if act != "" and (item_id != "" or act == "powder"):
		_hit_push("", r.grow(4.0 * k), act, v)

func p162_go(rc: Rect2, label: String, act: String, en: bool, dn: bool) -> bool:
	var t: = p162_t("alcm_button_01" if en else "alcm_button_01_disable")
	if t == null:
		return false
	draw_texture_rect(t, rc, false, Color(1.15, 1.15, 1.15) if dn else Color.WHITE)
	var s2: = label.replace("Enhance", "Fuse").replace("Apply Stone", "Fuse")
	UiTheme.text(self, Vector2(rc.position.x, UiTheme.baseline(rc.position.y, rc.size.y, 12.0 * k) + (k if dn else 0.0)), s2, 12.0 * k, 
		Color.WHITE if en else Color(1, 1, 1, 0.45), 700, HORIZONTAL_ALIGNMENT_CENTER, rc.size.x, true)
	if en:
		_hit_push("", rc, act)
	return true


var _p162_add: Control = null
var _p162_sheet: = {}

func p162_fx() -> void :
	_p162_sheet = {}
	if not p162_on() or _big.size.x <= 0.0:
		return
	var st: = str(fx.get("state", ""))
	var key: = ""
	var t0: = float(fx.get("t0", _now()))
	var dur: = 1000.0
	if st == "charge":
		key = "alcm_effect_prepare"
		dur = 800.0
	elif st == "ok" and fx.has("tr"):
		key = "alcm_effect_success"
		t0 = float(fx.tr)
	elif st == "bad" and fx.has("tr"):
		key = "alcm_effect_fail_1"
		t0 = float(fx.tr)
	if key != "":
		var tex: = p162_t(key)
		var el: = _now() - t0
		if tex != null and (st == "charge" or el <= dur):
			var f: = int(fmod(el / dur, 1.0) * 16.0) if st == "charge" else mini(15, int(el / dur * 16.0))
			var ts: = tex.get_size()
			var fw: = ts.x / 4.0
			var fh: = ts.y / 4.0
			var c: = _r(_big).get_center()
			var size: = _big.size.x * 2.6 * k
			_p162_sheet = {"tex": tex, "src": Rect2((f % 4) * fw, (f / 4) * fh, fw, fh), "dst": Rect2(c - Vector2(size, size) * 0.5, Vector2(size, size))}
	if _p162_add == null and _fxc != null:
		_p162_add = Control.new()
		_p162_add.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_p162_add.set_anchors_preset(Control.PRESET_FULL_RECT)
		var mat: = CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_p162_add.material = mat
		_p162_add.draw.connect( func():
			if not _p162_sheet.is_empty():
				_p162_add.draw_texture_rect_region(_p162_sheet.tex, _p162_sheet.dst, _p162_sheet.src))
		_fxc.add_child(_p162_add)
	if _p162_add != null:
		_p162_add.queue_redraw()





const P173_DEVIL_MAX: = 5

func p173_open(opts: Dictionary) -> void :
	var src: = str(opts.get("from", ""))
	if src == "powder":
		powder = true
	elif src == "devil_jewel" and opts.get("ref") == null:
		for e in Rules.eligible(inv.bag, inv.equip):
			if Db.is_devil(Db.def(str(e.stack.get("itemId", ""))), str(e.stack.get("itemId", ""))):
				opts["ref"] = e.ref
				break



const P173_JEWEL: = [80, 70, 60, 50, 40]
const P173_POWDER: = [50, 30, 20, 8, 8]

func p173_devil_rate(plus: int, with_powder: bool) -> float:
	var i: = clampi(plus, 0, P173_JEWEL.size() - 1)
	var c: int = P173_JEWEL[i]
	if with_powder and c < 100:
		c += P173_POWDER[i]
	var ur = UiRoot.instance
	var pc = ur.get("premium_chip") if ur != null else null
	if pc != null and pc.has_method("active") and pc.active():
		c += 5
	return clampf(float(c) / 100.0, 0.1, 1.0)








static var p181_rates = null

func p181_tbl(dv: bool) -> Dictionary:
	if not (p181_rates is Dictionary):
		return {}
	return p181_rates.get("devil") if dv and p181_rates.get("devil") is Dictionary else p181_rates

func p181_max(dv: bool) -> int:
	return int(p181_tbl(dv).get("maxPlus", p181_rates.get("maxPlus", 10)))

static func p181_at(a, i: int) -> float:
	if not (a is Array) or (a as Array).is_empty():
		return 0.0
	return float(a[clampi(i, 0, (a as Array).size() - 1)])

func p181_rate(v: Dictionary, dv: bool, use_powder: bool, has_luck: bool) -> float:
	var tb: = p181_tbl(dv)
	var p: = int(v.plus)
	var c: = p181_at(tb.get("elixir"), p)
	if use_powder and c < 100.0 and tb.get("powder") is Dictionary:
		var g: = str(v.def.get("grade", v.stack.get("grade", "A"))).to_upper()
		c += p181_at(tb.powder.get(g, tb.powder.get("A")), p)
	if has_luck and c < 100.0:
		c += float(p181_rates.get("luckBonus", 0))
	var ur = UiRoot.instance
	var pc = ur.get("premium_chip") if ur != null else null
	if pc != null and pc.has_method("active") and pc.active():
		c += float(p181_rates.get("premiumBonus", 0))
	return clampf(c, float(p181_rates.get("min", 10)), float(p181_rates.get("max", 100))) / 100.0

func p181_fail_text(v: Dictionary, dv: bool, astral: bool) -> String:
	var p: = int(v.plus)
	if p == 0:
		return "Nothing is lost but the elixir."
	if p >= 4 and astral:
		return "Astral protects: falls to +4."
	if p >= 5 and not dv:
		return "Failure resets to +0; the item may be destroyed (Immortal protects)."
	return "Plus resets to +0."








var p194_mat: = {"elix": null, "powd": null, "stone": null}
var _p194_long: = false
var _p194_card = null

func p194_list() -> Array:
	var out: Array = Rules.eligible(inv.bag, inv.equip)
	var have: = {}
	for e in out:
		have[ref_key(e.ref)] = true
	for i in inv.bag.size():
		var s = inv.bag[i]
		if not (s is Dictionary):
			continue
		var t: = str(Db.def(str(s.get("itemId", ""))).get("type", ""))
		if t in ["elixir", "powder", "magicstone", "attrstone", "advElixir"] and not have.has("bag:%d" % i):
			out.append({"ref": {"c": "bag", "i": i}, "stack": s})
	return out

func p194_get(k2: String):
	var m = p194_mat.get(k2)
	if not (m is Dictionary):
		return null
	var s = inv.bag[int(m.i)] if int(m.i) >= 0 and int(m.i) < inv.bag.size() else null
	if not (s is Dictionary) or str(s.get("itemId", "")) != str(m.id) or int(s.get("qty", 1)) <= 0:
		var ni: = p388_find(str(m.id), int(m.i))
		if ni >= 0:
			m.i = ni
			if k2 == "stone":
				stone = ni
			return inv.bag[ni]
		p194_mat[k2] = null
		if k2 == "stone":
			stone = null
		return null
	return s

func p194_only(list: Array, k2: String) -> Array:
	if p194_get(k2) == null:
		return []
	var i: = int(p194_mat[k2].i)
	return list.filter( func(e): return int(e.i) == i)

func p194_place(r: Dictionary, s: Dictionary) -> bool:
	if str(r.c) != "bag":
		return false
	var t: = str(Db.def(str(s.get("itemId", ""))).get("type", ""))
	var m: = {"i": int(r.i), "id": str(s.get("itemId", ""))}
	if p_adv_place(t, m):
		return true
	if t in ["elixir", "powder", "magicstone", "attrstone"]:
		var why: = p198_fit(t, int(r.i))
		if why != "":
			var ur = UiRoot.instance
			if ur != null and ur.has_method("toast"):
				ur.toast(why, 2.2)
			return true
	match t:
		"elixir":
			p194_mat.elix = m
			p194_mat.stone = null
			stone = null
			tab = "enhance"
		"powder":
			p194_mat.powd = m
			p194_mat.stone = null
			stone = null
			tab = "enhance"
		"magicstone", "attrstone":
			p194_mat.stone = m
			p194_mat.elix = null
			p194_mat.powd = null
			stone = int(r.i)
			tab = "stone"
		_:
			return false
	_fx_clear()
	return true

func p194_unslot(k2: String) -> void :
	if p194_mat.has(k2):
		p194_mat[k2] = null
	if k2 == "stone":
		stone = null
		tab = "enhance"

func p194_slots() -> void :
	var order: = [["elix", 0], ["powd", 1], ["stone", 0]]
	for o in order:
		var s = p194_get(str(o[0]))
		if s is Dictionary:
			var on: bool = str(o[0]) == "powd" or (str(o[0]) == "stone" and _sel_stone() != null)
			p162_slot(int(o[1]), str(s.get("itemId", "")), int(s.get("qty", 1)), on, "unslot", str(o[0]))


func _set_down(act: String, v) -> void :
	super._set_down(act, v)
	if act == "pick":
		_p194_long = false
		var key: = str(v)
		get_tree().create_timer(0.5).timeout.connect( func():
			if _down == "pick" and str(_down_v) == key:
				_p194_long = true
				p194_card(key))

func p194_card(key: String) -> void :
	var parts: = key.split(":")
	if parts.size() < 2:
		return
	var r: = {"c": parts[0], "i": int(parts[1])}
	var s = _stack_at(r)
	if s == null:
		return
	if _p194_card == null:
		_p194_card = load("res://scripts/ui/item_detail.gd").new()
		_p194_card.on_act = func(_a, _b = null): pass
		add_child(_p194_card)
	_p194_card.context = {"mode": "auction"}
	_p194_card.me = me
	_p194_card.open(r, s)
	_set_down("", null)


func p198_fit(t: String, i: int) -> String:
	if ref == null or _stack_at(ref) == null:
		return "Place an item in the circle first."
	var v: = Db.view(ref, _stack_at(ref), me)
	var dv: bool = Db.is_devil(v.def, str(v.itemId))
	match t:
		"elixir":
			if not Rules.elixirs_for(inv.bag, "devil" if dv else str(v.def.get("type", ""))).any( func(e): return int(e.i) == i):
				return "This elixir cannot be used on this item."
		"powder":
			if not Rules.powders_for(inv.bag, 1 if dv else int(v.degree)).any( func(e): return int(e.i) == i):
				return "This powder cannot be used on this item."
		"magicstone", "attrstone":
			for st in _stone_list(v):
				if int(st.i) == i:
					return "" if bool(st.chk.ok) else "This stone cannot be used on this item."
			return "This stone cannot be used on this item."
	return ""


func p212_attr_pct(d: Dictionary) -> String:
	if d.get("value") == null:
		return ""

	var nv: = int(float(d.value) / 31.0 * 100.0)
	if d.get("before") is float or d.get("before") is int:
		return " (%d%% -> %d%%)" % [int(float(d.before) / 31.0 * 100.0), nv]
	return " (%d%%)" % nv







const P388_ASTRAL: = "Astral needs a higher Immortal on this item first."

func p388_find(item_id: String, near: int) -> int:
	var best: = -1
	for i in inv.bag.size():
		var st = inv.bag[i]
		if st is Dictionary and str(st.get("itemId", "")) == item_id and int(st.get("qty", 1)) > 0:
			if best < 0 or absi(i - near) < absi(best - near):
				best = i
	return best

func _p388_toast(t: String) -> void :
	var ur = UiRoot.instance
	if ur != null and ur.has_method("toast"):
		ur.toast(t, 2.5)






const P409_OS: = preload("res://scripts/ui/orig_skin.gd")
var p409_x: = Rect2()

func p409_push() -> void :
	if p409_x.size.x <= 0.0:
		return
	var t: Rect2 = P409_OS.close_tap(p409_x, k)
	_hit_push("", t, "close")
	if P409_OS.p409_debug:
		P409_OS.dash_rect(self, t, k)





func pcd_src(v) -> Dictionary:
	var parts: = str(v).split(":")
	if phase != "idle" or parts.size() != 2 or parts[0] != "bag":
		return {}
	var st = _stack_at({"c": parts[0], "i": int(parts[1])})
	return {"key": str(v), "stack": st} if st is Dictionary else {}

func pcd_drop(src: Dictionary, pos: Vector2) -> void :
	if pcd_over("right", pos) or not _in_frame(pos):
		return
	_action("pick", str(src.key))





func p_magic_body(w: Dictionary, d: Dictionary, asm: String) -> String:
	var asm_s: = (" (assimilation: %s)" % asm.replace("_", " ")) if asm != "" and asm != "prevented" else ""
	var o: Dictionary = d.option if d.get("option") is Dictionary else d
	if o.get("value") == null:
		return "%s bound to %s%s" % [w.effect, w.name, asm_s]
	var nm: = ""
	for k in ["name", "stat", "label"]:
		if o.get(k) != null and str(o.get(k)) != "":
			nm = str(o.get(k))
			break
	if nm == "":
		nm = str(w.get("effect", ""))
	var mx: = (" / %d" % int(o.max)) if o.get("max") != null else ""
	return "Success: %s is now %d%s%s" % [nm, int(o.value), mx, asm_s]







const P_ADV_WARN: = "Do you want to use advanced elixir? Advanced elixir can be used only once for each item. Tap again to use it."
const P_ADV_ARM_MS: = 5000.0
var p_adv_armed: = 0.0

func p_adv_placed() -> bool:
	var s = p194_get("elix")
	return s is Dictionary and str(Db.def(str(s.get("itemId", ""))).get("type", "")) == "advElixir"


func p_adv_fit(v: Dictionary, elixir_id: String) -> String:
	var ed: = Db.def(elixir_id)
	var applies: = str(ed.get("appliesTo", "weapon"))
	if str(v.def.get("type", "")) != applies or Db.is_devil(v.def, str(v.itemId)):
		return {"armor": "This Advanced Elixir works on Set pieces only (not shields).", "accessory": "This Advanced Elixir works on accessories only.", 
			"shield": "This Advanced Elixir works on shields only."}.get(applies, "The Advanced Elixir works on weapons only.")
	if int(v.degree) != int(ed.get("degree", 8)):
		return "You have to match Advanced elixir and equipment's grade."
	var sealed: = not (v.seal as Array).is_empty()
	if bool(ed.get("forSeal", false)) != sealed:
		return "This elixir is for Seal items only." if bool(ed.get("forSeal", false)) else "This elixir is for normal items only."
	if int(v.get("adv", 0)) > 0:
		return "Unable to use an advanced elixir. Advanced elixir is already applied."
	return ""

func p_adv_place(t: String, m: Dictionary) -> bool:
	if t == "advElixir":
		if ref == null or _stack_at(ref) == null:
			_p388_toast("Place an item in the circle first.")
			return true
		var why: = p_adv_fit(Db.view(ref, _stack_at(ref), me), str(m.id))
		if why != "":
			_p388_toast(why)
			return true
		p194_mat.elix = m
		p194_mat.powd = null
		p194_mat.stone = null
		stone = null
		tab = "enhance"
		p_adv_armed = 0.0
		_fx_clear()
		return true
	if p_adv_placed() and t in ["elixir", "powder", "magicstone", "attrstone"]:
		_p388_toast("The Advanced Elixir is used alone.")
		return true
	return false

func p_adv_model(v: Dictionary) -> Dictionary:
	var s = p194_get("elix")
	var id: = str(s.get("itemId", "")) if s is Dictionary else ""
	var why: = p_adv_fit(v, id) if id != "" else "Place an Advanced Elixir."
	var n: = int(Db.def(id).get("advPlus", 2))
	var e: = [{"i": int(p194_mat.elix.i), "stack": s, "def": Db.def(id), "id": id}] if s is Dictionary else []
	return {"maxed": false, "elix": e, "powd": [], "use_powder": false, "luck": 0.0, "rate": 1.0, "step": n, "adv": true, 
		"on_fail": why if why != "" else "Always succeeds. +%d for 14 days, then it ends." % n, "need": str(Db.def(id).get("appliesTo", "weapon")), "mult": 1.0, 
		"can": why == "" and pending <= _now()}

func p_adv_fuse(view: Dictionary) -> void :
	var s = p194_get("elix")
	if not (s is Dictionary):
		return
	var why: = p_adv_fit(view, str(s.get("itemId", "")))
	if why != "":
		_p388_toast(why)
		return
	if p_adv_armed < _now():
		p_adv_armed = _now() + P_ADV_ARM_MS
		_p388_toast(P_ADV_WARN)
		return
	p_adv_armed = 0.0
	pending = _now() + WATCHDOG_MS
	await_ = {"kind": "adv", "key": ref_key(ref), "from": int(view.plus), "name": str(view.name), "n": int(Db.def(str(s.get("itemId", ""))).get("advPlus", 2))}
	_fx_start("enhance", view)
	_elixir_snd("use")
	_send("item.enhance", {"target": {"c": str(ref.c), "i": int(ref.i)}, "elixir": {"c": "bag", "i": int(p194_mat.elix.i)}})

func p_adv_result(w: Dictionary, d: Dictionary) -> Dictionary:
	if d.get("success") != null and not bool(d.success):
		return {"ok": false, "kind": "enhance", "title": "Rejected", "body": "The Advanced Elixir was not applied.", "num": "", "badge": ""}
	var n: = int(d.get("advPlus", w.get("n", 2)))
	var shown: = int(d.get("plus", w.get("from", 0))) + n
	return {"ok": true, "kind": "enhance", "title": "Advanced Elixir", "body": "%s is now +%d for 14 days" % [w.name, shown], "num": "+%d" % shown, "badge": "+%d" % shown}





func p_adv_note(lines: Array, m: Dictionary, p: int) -> void :
	var a: = int(_view.get("adv", 0)) if _view is Dictionary else 0
	if a <= 0 or bool(m.get("adv", false)):
		return
	if bool(m.maxed):
		lines.append(["Shown +%d with the Advanced Elixir (real +%d is the maximum)" % [p + a, p], 10.0, 400])
	else:
		lines.append(["Shown +%d > +%d with the Advanced Elixir" % [p + a, p + a + 1], 10.0, 400])

func p_adv_body(w: Dictionary, r: Dictionary) -> void :
	var a: = int(w.get("adv", 0))
	var num: = str(r.get("num", ""))
	if str(w.get("kind", "")) != "enhance" or a <= 0 or not num.begins_with("+"):
		return
	r["body"] = str(r.get("body", "")) + "  (shown +%d with the Advanced Elixir)" % (int(num.substr(1)) + a)
