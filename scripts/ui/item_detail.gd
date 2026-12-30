class_name UiItemDetail
extends Control























const Db: = preload("res://scripts/ui/item_db.gd")
const Devil: = preload("res://scripts/ui/devil_spirit.gd")
const OSkin: = preload("res://scripts/ui/orig_skin.gd")

var on_act: Callable
var on_closed: Callable
var me: = {}







var context: = {"mode": "personal"}

var k: = 2.0
var v: = {}
var ref: = {}
var card_sig: = ""
var confirm: = {}
var pending_until: = 0.0
var _after: Callable
var _qty0: = 1

var _ops: Array = []
var _body_h: = 0.0
var _scroll: = 0.0
var _hits: Array = []
var _press: = {}
var _down_act: = ""
var _frame: = Rect2()
var _body_rect: = Rect2()
var _icons: = {}

const W_MAX: = 372.0
const PAD: = 10.0
const MMI_ICON: = {
	"equip": "<path d=\"M12 3l7 3v5c0 4.2-3 7.7-7 9-4-1.3-7-4.8-7-9V6z\"/><path d=\"M8.5 12l2.5 2.5 4.5-5\"/>", 
	"unequip": "<path d=\"M12 3l7 3v5c0 4.2-3 7.7-7 9-4-1.3-7-4.8-7-9V6z\"/><path d=\"M9 9l6 6M15 9l-6 6\"/>", 
	"use": "<path d=\"M10 3h4M11 3v4.5L6.5 16a3 3 0 0 0 2.7 4.5h5.6a3 3 0 0 0 2.7-4.5L13 7.5V3\"/><path d=\"M8.3 13h7.4\"/>", 
	"sell": "<circle cx=\"12\" cy=\"12\" r=\"8\"/><path d=\"M14.8 9.2c-.5-.9-1.6-1.4-2.8-1.4-1.6 0-2.8.8-2.8 2s1.1 1.7 2.8 2.1 2.8.9 2.8 2.1-1.2 2-2.8 2c-1.3 0-2.4-.6-2.9-1.5M12 6.2v1.6M12 16.2v1.6\"/>", 
	"drop": "<path d=\"M12 4v11M7.5 10.5L12 15l4.5-4.5\"/><path d=\"M5 19h14\"/>", 
	"alchemy": "<path d=\"M9.5 3h5M10.5 3v5L5.8 17.2A2.5 2.5 0 0 0 8 21h8a2.5 2.5 0 0 0 2.2-3.8L13.5 8V3\"/><path d=\"M8 14.5c2.7-1.3 5.3 1.3 8 0\"/>", 
	"close": "<path d=\"M6 6l12 12M18 6L6 18\"/>", 
	"split": "<path d=\"M12 4v6M12 10L6 16v4M12 10l6 6v4\"/>", 
	"destroy": "<path d=\"M4 6h16\"/><path d=\"M9 6V4h6v2\"/><path d=\"M6 6l1 14h10l1-14\"/><path d=\"M10 10v7M14 10v7\"/>", 
	"store": "<path d=\"M4 9l8-5 8 5v10H4z\"/><path d=\"M9 19v-6h6v6\"/>", 
}
const C_LINE: = Color(1, 1, 1, 0.22)
const C_LINE_HI: = Color(1, 1, 1, 0.5)
const C_BLUE_H: = Color("#8cc4ff")
const C_BLUE: = Color("#6fa8ff")
const C_RED: = Color("#ff6f5e")
const C_GREEN: = Color("#8fe07a")
const NAME_SEAL: = {"sun": Color("#e3261c"), "moon": Color("#ffc400"), "star": Color("#ff8a1a")}

var _body: Control

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_body = Control.new()
	_body.clip_contents = true
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.draw.connect(_draw_body)
	add_child(_body)

func is_open() -> bool:
	return visible

func _has_point(_p: Vector2) -> bool:
	if p_hover_at.x >= 0.0:
		return false
	if p283_docked():
		return visible and (_frame.has_point(_p) or not _press.is_empty())
	return visible


func _view(p_ref: Dictionary, stack: Dictionary) -> Dictionary:
	Devil.ensure_defs()
	var vv: = Db.view(p_ref, stack, me)
	var id: = str(vv.itemId)
	vv.devil = Devil.is_devil(id)
	if vv.devil:
		vv.kind = "Avatar - Devil's Spirit"
	elif Devil.is_extension(id):
		vv.kind = "Devil's Spirit Extension"
	return vv


func open(p_ref: Dictionary, stack: Dictionary, mode: = "") -> void :
	ref = {"c": str(p_ref.c), "i": int(p_ref.i)}
	card_sig = Db.sig(stack)
	_qty0 = maxi(1, int(stack.get("qty", 1)))
	confirm = {}
	pending_until = 0.0
	_after = Callable()
	_scroll = 0.0
	v = _view(ref, stack)
	if mode == "destroy":
		confirm = {"act": "destroy", "qty": v.qty, "armAt": 0.0, "armed2": false}
	elif mode == "reset":
		confirm = {"act": "reset", "qty": 1, "armAt": Time.get_ticks_msec() + P20ZB_RESET_ARM_MS, "armed2": false, "fromCard": true}
		_arm_timer.call_deferred()
	elif mode == "silk":
		confirm = {"act": "silk", "qty": 1, "armAt": 0.0, "fromCard": true}
	elif mode == "split":
		confirm = {"act": "split", "qty": clampi(int(v.qty) / 2, 1, maxi(1, int(v.qty) - 1)), "armAt": 0.0, "fromCard": true}
	k = UiTheme.k(get_viewport()) * p_pc_k()
	visible = true
	_render()

func close() -> void :
	if not visible:
		return
	visible = false
	v = {}
	confirm = {}
	_press = {}
	if on_closed.is_valid():
		on_closed.call()


func inventory_changed(now_stack) -> void :
	if not visible:
		return
	pending_until = 0.0
	if not (now_stack is Dictionary) or Db.sig(now_stack) != card_sig:
		if _after.is_valid():
			var f: = _after
			_after = Callable()
			f.call(now_stack)
		close()
		return
	if _after.is_valid() and maxi(1, int(now_stack.get("qty", 1))) != _qty0:
		var f2: = _after
		_after = Callable()
		f2.call(now_stack)
	_qty0 = maxi(1, int(now_stack.get("qty", 1)))
	v = _view(ref, now_stack)
	if not confirm.is_empty():
		confirm.qty = clampi(int(confirm.qty), 1, _confirm_max())
	_render()

func set_after(f: Callable) -> void :
	_after = f

func _confirm_max() -> int:
	if confirm.get("act") == "split":
		return maxi(1, int(v.qty) - 1)
	return int(v.qty)


func actions() -> Array:
	var acts: Array = []
	if p_hover_at.x >= 0.0:
		return acts
	if str(ref.c) == "equip":
		acts.append(["unequip", "Unequip"])
		if v.gear or bool(v.get("devil", false)):
			acts.append(["alchemy", "Alchemy"])
		return acts

	var mode: = str(context.get("mode", "personal"))
	var p288_g: = Db.p288_gift(v.get("stack"))
	if p288_g and mode == "storage" and not bool(context.get("guild", false)) and Db.p_gift_pet(v.get("stack")):
		p288_g = false
	if p288_g and mode in ["shop", "storage", "trade", "stall", "auction", "market"]:
		return [["close", "Close", "close"]]
	if mode == "shop" and str(context.get("npcId", "")) != "":
		if Db.p189_no_npc_sell(str(v.itemId)):
			return []
		return [["npcsell", "Sell %s" % Db.num(int(v.sellPrice) * int(v.qty)), "sell"]]
	if mode == "storage":
		if Db.p_bag_only(v.get("stack")):
			return [["close", "Close", "close"]]
		return [["store", "Store", "store"]]
	if mode == "trade":
		return [["offer", "Offer", "store"]]
	if mode == "stall":
		return [["stall_add", "Add to Stall", "store"]]
	if mode == "market":

		return context.get("acts", [["close", "Close", "close"]]) if context.get("acts") is Array else [["close", "Close", "close"]]
	if mode == "auction":


		return [["close", "Close", "close"]]
	var t: = str(v.type)
	if bool(v.get("devil", false)):

		if Devil.is_awakened(v.stack):
			acts.append(["equip", "Equip"])
		else:
			acts.append(["awaken", "Awaken", "use"])
		acts.append(["alchemy", "Alchemy"])
		return acts
	if v.gear or v.avatar:
		acts.append(["equip", "Equip"])
		if v.gear:
			acts.append(["alchemy", "Alchemy"])
	elif t == "elixir" or t == "powder" or t == "magicstone":
		acts.append(["alchemy", "Alchemy"])
	elif t == "statReset" or t == "masteryReset":
		acts.append(["reset", "Use"])
	elif p208_is_silk(v):
		acts.append(["use", "Use"])
	elif t != "":
		acts.append(["use", "Use"])
	if int(v.qty) > 1 and int(v.stackMax) > 1:
		acts.append(["split", "Split"])
	if int(v.sellPrice) > 0 and not p288_g:
		acts.append(["sell", "Sell"])
	return acts

func _act(act: String) -> void :
	if v.is_empty():
		return
	var now: = Time.get_ticks_msec()
	if act == "close":
		close()
		return
	if not confirm.is_empty():
		match act:
			"cancel":
				if confirm.act == "destroy" and not bool(confirm.get("fromCard", false)):
					close()
					return
				confirm = {}
			"qdec": confirm.qty = maxi(1, int(confirm.qty) - 1)
			"qinc": confirm.qty = mini(_confirm_max(), int(confirm.qty) + 1)
			"qmin": confirm.qty = 1
			"qmax": confirm.qty = _confirm_max()
			"half": confirm.qty = clampi(int(v.qty) / 2, 1, _confirm_max())
			"confirm":
				if pending_until > now:
					return
				if confirm.act == "reset" and now < float(confirm.get("armAt", 0.0)):
					return
				if (confirm.act == "destroy" or confirm.act == "reset") and not bool(confirm.get("armed2", false)):
					confirm.armed2 = true
					if confirm.act == "reset":
						confirm.armAt = now + P20ZB_RESET_ARM_MS
						_arm_timer()
					_render()
					return
				var c: = confirm
				pending_until = now + 2500.0
				if on_act.is_valid():
					on_act.call("silk_ok" if str(c.act) == "silk" else str(c.act), v, int(c.qty))
				if not visible or v.is_empty():
					return


				if int(c.qty) < int(v.qty) or c.act == "split" or c.act == "awaken":
					confirm = {}
				get_tree().create_timer(2.6).timeout.connect(_pending_expired)
		_render()
		return
	if pending_until > now:
		return
	match act:
		"sell", "drop":
			confirm = {"act": act, "qty": int(v.qty), "armAt": (now + 1200.0) if v.valuable else 0.0}
			_arm_timer()
			_render()
		"split":
			confirm = {"act": "split", "qty": clampi(int(v.qty) / 2, 1, maxi(1, int(v.qty) - 1)), "armAt": 0.0}
			_render()
		"awaken":
			confirm = {"act": "awaken", "qty": 1, "armAt": 0.0}
			_render()
		"silk":
			confirm = {"act": "silk", "qty": 1, "armAt": 0.0}
			_render()
		"destroy":
			confirm = {"act": "destroy", "qty": int(v.qty), "armAt": 0.0, "armed2": false, "fromCard": true}
			_render()
		"reset":
			confirm = {"act": "reset", "qty": 1, "armAt": now + P20ZB_RESET_ARM_MS, "armed2": false, "fromCard": true}
			_arm_timer()
			_render()
		"npcsell", "store", "offer", "stall_add", "mbuy":

			var vv: = v
			var cb = context.get("act")
			close()
			if cb is Callable and (cb as Callable).is_valid():
				cb.call(act, vv, int(vv.qty))
		_:
			pending_until = now + 1200.0
			if on_act.is_valid():
				on_act.call(act, v, int(v.qty))

func _pending_expired() -> void :
	if visible and pending_until > 0.0 and pending_until <= Time.get_ticks_msec():
		pending_until = 0.0
		_render()

func _arm_timer() -> void :
	var at: = float(confirm.get("armAt", 0.0))
	if at > Time.get_ticks_msec():
		get_tree().create_timer((at - Time.get_ticks_msec()) / 1000.0 + 0.05).timeout.connect(_render)


func _css_size() -> Vector2:
	return get_viewport_rect().size / k

func _render() -> void :
	if not visible or v.is_empty():
		return
	if p404_active():
		p404_render()
		return
	k = UiTheme.k(get_viewport()) * p_pc_k()


	size = get_viewport_rect().size
	var cs: = _css_size()
	var w: = minf(W_MAX, cs.x * 0.94)
	_build_body(w - PAD * 2.0)
	var foot_h: = _foot_height(w)
	var h: = minf(_body_h + PAD + 4.0 + foot_h, cs.y * 0.94)
	var fr: = Rect2((cs.x - w) * 0.5, (cs.y - h) * 0.5, w, h)
	if p283_docked():
		fr = p283_place(fr, cs)
	_frame = Rect2(fr.position * k, fr.size * k)
	var body_h: = h - foot_h
	_body_rect = Rect2(_frame.position + Vector2(0, 0), Vector2(_frame.size.x, body_h * k))
	_body.position = _body_rect.position
	_body.size = _body_rect.size
	_scroll = clampf(_scroll, 0.0, maxf(0.0, (_body_h + PAD + 4.0) - body_h))
	queue_redraw()
	_body.queue_redraw()

func _tw(s: String, size: float, weight: = 400) -> float:
	return UiTheme.text_w(s, size * k, weight) / k


func _th(s: String, size: float, w: float, weight: = 400, lh: = 1.35) -> float:
	var lines: = _wrap(s, size, w, weight)
	return lines.size() * size * lh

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



func _build_body(cw: float) -> void :
	_ops.clear()
	var x0: = PAD
	var y: = PAD
	var seal_key: = str(v.seal[0]) if not v.seal.is_empty() else ""
	var seal_col: Color = NAME_SEAL.get(seal_key, Color(0, 0, 0, 0))

	var tx: = x0 + 60.0
	var tw: = cw - 60.0 - 28.0
	var title_ops: Array = []
	var ty: = 0.0
	var name: = str(v.name) + ((" (+%d)" % int(v.get("shownPlus", v.plus))) if int(v.get("shownPlus", v.plus)) > 0 else "")
	var name_col: Color = seal_col if seal_key != "" else UiTheme.TEXT
	for ln in _wrap(name, 13.0, tw, 700):
		title_ops.append(["text", Vector2(tx, ty + 13.0 * 0.95), ln, 13.0, name_col, 700])
		ty += 13.0 * 1.25
	ty += 1.0
	if str(v.kind) != "":
		title_ops.append(["text", Vector2(tx, ty + 10.5 * 1.0), str(v.kind), 10.5, UiTheme.TEXT_DIM, 400])
		ty += 10.5 * 1.35

	if seal_key != "":
		title_ops.append(["textsh", Vector2(tx, ty + 11.0 * 1.0), str(v.seal[1]), 11.0, seal_col, 700])
		ty += 11.0 * 1.35
	var tags: Array = []
	if int(v.degree) > 0:
		tags.append(["%s Degree" % Db.ordinal(int(v.degree)), ""])
	if str(v.race) != "":
		tags.append(["Europe" if v.race == "european" else "China", "" if v.raceOk else "bad"])
	var dg: = Devil.gender_of(str(v.itemId))
	if dg != "":
		tags.append(["Female" if dg == "female" else "Male", "" if str(me.get("gender", dg)) == dg else "bad"])
	if str(ref.c) == "equip":
		tags.append(["Equipped", "eq"])
	if not tags.is_empty():
		ty += 4.0
		var cx: = tx
		for tg in tags:
			var tw2: = _tw(str(tg[0]), 9.5, 700 if tg[1] == "seal" else 400) + 10.0 + 2.0
			if cx + tw2 > tx + tw and cx > tx:
				cx = tx
				ty += 16.5 + 4.0
			var fill: = Color(0, 0, 0, 0.35)
			var border: = C_LINE
			var tcol: = UiTheme.TEXT
			match str(tg[1]):
				"seal":
					fill = seal_col
					border = seal_col.lightened(0.25)
					tcol = Color(0.06, 0.05, 0.04)
				"eq":
					tcol = C_GREEN
					border = Color(C_GREEN, 0.45)
				"bad":
					tcol = C_RED
					border = Color(C_RED, 0.45)
			title_ops.append(["rrect", Rect2(cx, ty, tw2, 16.5), 2.0, fill, border, 1.0])
			title_ops.append(["text", Vector2(cx + 6.0, ty + 3.0 + 9.5 * 0.82), str(tg[0]), 9.5, tcol, 700 if tg[1] == "seal" else 400])
			cx += tw2 + 4.0
		ty += 16.5
	var head_h: = maxf(50.0, ty)
	var icon_y: = y + (head_h - 50.0) * 0.5
	var ib: = Rect2(x0, icon_y, 50.0, 50.0)
	var well: = OSkin.tex("common/msgbox_itemwindow")
	var marks: = OSkin.tex("item/item_number_0") != null
	if well != null:
		_ops.append(["tex", ib, well])
	else:
		_ops.append(["rrect", ib, 3.0, Color(0.075, 0.075, 0.085), seal_col if seal_key != "" else C_LINE, 1.0 if seal_key == "" else 1.5])
	var tex: = Db.icon_tex(str(v.itemId), str(me.get("gender", "male")))
	var icr: = Rect2(ib.position + Vector2(5.0, 5.0), Vector2(40.0, 40.0))
	if tex:
		_ops.append(["tex", icr, tex])
	if marks:
		_ops.append(["marks", icr, str(v.itemId), v.stack])
	elif int(v.plus) > 0:
		var ps: = "+%d" % int(v.plus)
		_ops.append(["textol", Vector2(ib.end.x - 2.0 - _tw(ps, 10.0, 700), ib.position.y + 1.0 + 9.0), ps, 10.0, Color.WHITE, 700])
	if int(v.qty) > 1 and not marks:
		var qs: = Db.num(int(v.qty))
		_ops.append(["textsh", Vector2(ib.end.x - 3.0 - _tw(qs, 9.0, 700), ib.end.y - 2.5), qs, 9.0, Color.WHITE, 700])
	_ops.append(["cd", icr, str(v.itemId)])
	var toff: = y + (head_h - ty) * 0.5
	for op in title_ops:
		var o: Array = op.duplicate()
		if o[1] is Vector2:
			o[1] = (o[1] as Vector2) + Vector2(0, toff)
		elif o[1] is Rect2:
			o[1] = Rect2((o[1] as Rect2).position + Vector2(0, toff), (o[1] as Rect2).size)
		_ops.append(o)
	y += head_h

	if not v.rows.is_empty():
		y = _sec_head(y, x0, cw, "Basic Attributes", UiTheme.TEXT_DIM)
		for r in v.rows:
			_ops.append(["text", Vector2(x0, y + 1.5 + 11.5), str(r[1]), 11.5, UiTheme.TEXT_DIM, 400])
			_ops.append(["textr", Vector2(x0 + cw, y + 1.5 + 11.5), str(r[2]), 11.5, UiTheme.TEXT, 600])
			y += 11.5 * 1.35 + 3.0

	if v.gear or (bool(v.get("avatar", false)) and not (v.blues as Array).is_empty()):
		y = _sec_head(y, x0, cw, "Magic Attributes", C_BLUE_H)
		if v.blues.is_empty():
			_ops.append(["text", Vector2(x0, y + 11.5), "No magic attributes", 11.5, UiTheme.TEXT_OFF, 400])
			y += 11.5 * 1.35
		for b in v.blues:
			for ln in _wrap(str(b), 11.5, cw):
				_ops.append(["text", Vector2(x0, y + 1.0 + 11.5), ln, 11.5, C_BLUE, 400])
				y += 11.5 * 1.35 + 2.0

	var d: Dictionary = v.def
	var desc_lines: Array = []
	var p183d: Array = Db.p183_desc(d, p183_gender(), int(v.plus))
	desc_lines.append_array(p183d)
	if Db.p189_no_npc_sell(str(v.itemId)):
		desc_lines.append("Cannot be sold to an NPC")
	if Db.p288_gift(v.get("stack")):
		desc_lines.append("Gift item - cannot be traded" if Db.p_gift_pet(v.get("stack")) else "Gift item - cannot be traded or stored")
	if not v.gear:
		if d.get("desc") and p183d.is_empty():
			desc_lines.append(str(d.desc))
		if int(d.get("restoreHp", 0)) > 0: desc_lines.append("Restores %s HP" % Db.num(int(d.restoreHp)))
		if int(d.get("restoreMp", 0)) > 0: desc_lines.append("Restores %s MP" % Db.num(int(d.restoreMp)))
		if int(d.get("restoreHpPct", 0)) > 0: desc_lines.append("Restores %d%% HP" % int(d.restoreHpPct))
		if int(d.get("restoreMpPct", 0)) > 0: desc_lines.append("Restores %d%% MP" % int(d.restoreMpPct))
	if not desc_lines.is_empty():
		y += 8.0
		for dl in desc_lines:
			for ln in _wrap(str(dl), 11.5, cw):
				_ops.append(["text", Vector2(x0, y + 11.5), ln, 11.5, UiTheme.TEXT_DIM, 400])
				y += 11.5 * 1.35

	if bool(v.get("devil", false)):
		y = _sec_head(y, x0, cw, "While worn", UiTheme.TEXT_DIM)
		for wl in p184_worn_lines(int(v.plus)):
			_ops.append(["text", Vector2(x0, y + 1.5 + 11.5), str(wl), 11.5, C_BLUE, 600])
			y += 11.5 * 1.35 + 3.0
		y = _sec_head(y, x0, cw, "Devil's Spirit", UiTheme.TEXT_DIM)
		for dl2 in Devil.card_lines(v.stack):
			_ops.append(["text", Vector2(x0, y + 1.5 + 11.5), str(dl2[0]), 11.5, UiTheme.TEXT if dl2[1] == "ok" else UiTheme.TEXT_DIM, 600 if dl2[1] == "ok" else 400])
			y += 11.5 * 1.35 + 3.0

	var foot: Array = []
	var mline: = str(v.get("reqMasteryText", ""))
	if mline != "":
		foot.append([mline, Color.WHITE if bool(v.get("reqMasteryOk", false)) else C_RED])
	if int(v.reqLevel) > 1 or (int(v.reqLevel) > 0 and mline == ""):
		foot.append(["Required Lv %d" % int(v.reqLevel), UiTheme.TEXT_DIM if v.reqOk else C_RED])
	if v.dur != null and v.maxDur != null and float(v.maxDur) > 0.0:
		var p212_dp: String = (" (%d%%)" % int(v.durPct)) if v.get("durPct") != null else ""
		foot.append(["Durability %d/%d%s" % [int(v.dur), int(v.maxDur), p212_dp], C_RED if int(v.dur) == 0 else UiTheme.TEXT_DIM])
	if int(v.qty) > 1 or int(v.stackMax) > 1:
		foot.append(["Quantity %s" % Db.num(int(v.qty)), UiTheme.TEXT_DIM])
	if int(v.sellPrice) > 0:
		foot.append(["Sell %s%s" % [Db.num(int(v.sellPrice)), " each" if int(v.stackMax) > 1 else ""], UiTheme.TEXT])
	if not foot.is_empty():
		y += 8.0
		_ops.append(["line", y, x0, x0 + cw, C_LINE])
		y += 5.0
		var fx: = x0
		for i in foot.size():
			var s: = str(foot[i][0])
			var sw: = _tw(s, 10.5)
			var dot: = 7.0 + _tw("·", 10.5) + 7.0 if i > 0 else 0.0
			if i > 0 and fx + dot + sw > x0 + cw:
				fx = x0
				y += 10.5 * 1.35 + 2.0
				dot = 0.0
			if dot > 0.0:
				_ops.append(["text", Vector2(fx + 7.0, y + 10.5), "·", 10.5, UiTheme.TEXT_OFF, 700])
			fx += dot
			_ops.append(["text", Vector2(fx, y + 10.5), s, 10.5, foot[i][1], 400])
			fx += sw
		y += 10.5 * 1.35
	_body_h = y

func _sec_head(y: float, x0: float, cw: float, title: String, col: Color) -> float:
	y += 8.0
	_ops.append(["line", y, x0, x0 + cw, C_LINE])
	y += 6.0
	var t: = title.to_upper()
	var x: = x0
	for ch in t:
		_ops.append(["text", Vector2(x, y + 9.5 * 0.85), ch, 9.5, col, 700])
		x += _tw(ch, 9.5, 700) + 9.5 * 0.16
	_ops.append(["fade", Rect2(x + 6.0, y + 4.0, x0 + cw - x - 6.0, 1.0), Color(col, 0.45)])
	return y + 9.5 + 4.0


func _foot_height(w: float) -> float:
	if confirm.is_empty():
		var rows: = _act_rows(actions().size())
		return 1.0 + 8.0 + rows * 36.0 + (rows - 1) * 6.0 + 10.0
	var cw: = w - 20.0
	var h: = 1.0 + 8.0 + 12.5 * 1.35
	if _has_stepper():
		h += 6.0 + 30.0
	if confirm.act == "split":
		h += 4.0 + 11.0 * 1.35
	var warn: = _warn_text()
	if warn != "":
		h += 6.0 + _th(warn, 10.5, cw - 14.0) + 10.0 + 2.0
	h += 8.0 + 36.0 + 10.0
	return h


func _act_rows(n: int) -> int:
	return 1 if n <= 4 else 2

func _has_stepper() -> bool:
	if confirm.is_empty():
		return false
	if confirm.act == "destroy" or confirm.act == "awaken" or confirm.act == "reset" or confirm.act == "silk":
		return false
	return int(v.qty) > 1

func _warn_text() -> String:
	if confirm.is_empty():
		return ""
	if confirm.act == "destroy":
		return "This item will be permanently lost. It cannot be recovered."
	if confirm.act == "reset":
		if str(v.type) == "masteryReset":
			return "ALL your masteries and skills are removed and every SP spent on them is returned. The skills leave your skill bars and macro lists. You go back to character select. Use it in a town, out of combat. This cannot be undone."
		return "ALL your stat points are returned so you can spend them again. You go back to character select. Use it in a town, out of combat. This cannot be undone."
	if (confirm.act == "drop" or confirm.act == "sell") and v.valuable:
		var s: = "Valuable item"
		if not v.seal.is_empty():
			s += " · " + str(v.seal[1])
		if int(v.plus) > 0:
			s += " · +%d" % int(v.plus)
		var bl = v.stack.get("blues", [])
		if bl is Array and not bl.is_empty():
			s += " · magic attributes"
		s += ". This cannot be undone%s." % (" once someone picks it up" if confirm.act == "drop" else "")
		return s
	return ""


func _draw() -> void :
	if not visible or v.is_empty():
		return
	if p404_active():
		p404_draw()
		return
	_hits.clear()
	if not p283_docked():
		draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, 0.35))
	var f: = _frame


	var orig: = OSkin.frame9(self, f, "frame/frame_tooltip_", k, "", OSkin.TIP_FILL)
	if not orig:
		UiTheme.rrect(self, f, 4.0 * k, Color(0.05, 0.052, 0.058, 0.985), C_LINE, maxf(1.0, k * 0.5))
		var o: = 14.0 * k
		var lw: = 2.0 * k * 0.75
		draw_rect(Rect2(f.position - Vector2(k * 0.5, k * 0.5), Vector2(o, lw)), Color(1, 1, 1, 0.8))
		draw_rect(Rect2(f.position - Vector2(k * 0.5, k * 0.5), Vector2(lw, o)), Color(1, 1, 1, 0.8))
		draw_rect(Rect2(f.end - Vector2(o - k * 0.5, lw - k * 0.5), Vector2(o, lw)), Color(1, 1, 1, 0.8))
		draw_rect(Rect2(f.end - Vector2(lw - k * 0.5, o - k * 0.5), Vector2(lw, o)), Color(1, 1, 1, 0.8))

	var xr: = Rect2(f.end.x - 35.0 * k, f.position.y + 5.0 * k, 30.0 * k, 30.0 * k)
	if not OSkin.art_button(self, Rect2(xr.get_center() - Vector2(9, 9) * k, Vector2(18, 18) * k), "common/com_windowclose", _down_act == "close"):
		if _down_act == "close":
			UiTheme.rrect(self, xr, 3.0 * k, Color(1, 1, 1, 0.08), C_LINE, maxf(1.0, k * 0.5))
		var xi: = _svg("close", 15.0 * k, UiTheme.TEXT_DIM)
		if xi:
			draw_texture_rect(xi, Rect2(xr.get_center() - Vector2(7.5, 7.5) * k, Vector2(15, 15) * k), false)
	_hits.append([xr, "close"])

	var over: = (_body_h + PAD + 4.0) * k - _body_rect.size.y
	if over > 1.0:
		var track: = _body_rect.size.y - 12.0 * k
		var th: = maxf(20.0 * k, track * _body_rect.size.y / (_body_h * k + (PAD + 4.0) * k))
		var ty: = _body_rect.position.y + 6.0 * k + (track - th) * (_scroll * k / over)
		UiTheme.rrect(self, Rect2(f.end.x - 5.0 * k, ty, 3.0 * k, th), 1.5 * k, Color(1, 1, 1, 0.28))
	_draw_foot()

func _draw_body() -> void :
	if p404_active():
		return
	if v.is_empty():
		return
	var off: = Vector2(0, - _scroll)
	for op in _ops:
		match str(op[0]):
			"text":
				UiTheme.text(_body, (op[1] + off) * k, str(op[2]), float(op[3]) * k, op[4], int(op[5]))
			"textsh":
				UiTheme.text(_body, (op[1] + off) * k, str(op[2]), float(op[3]) * k, op[4], int(op[5]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
			"textol":
				UiTheme.text_ol(_body, (op[1] + off) * k, str(op[2]), float(op[3]) * k, op[4], int(op[5]))
			"textr":
				var p: Vector2 = op[1] + off
				var w: = _tw(str(op[2]), float(op[3]), int(op[5]))
				UiTheme.text(_body, (p - Vector2(w, 0)) * k, str(op[2]), float(op[3]) * k, op[4], int(op[5]))
			"rrect":
				var r: Rect2 = op[1]
				UiTheme.rrect(_body, Rect2((r.position + off) * k, r.size * k), float(op[2]) * k, op[3], op[4], float(op[5]) * k * 0.5)
			"tex":
				var r2: Rect2 = op[1]
				_body.draw_texture_rect(op[2], Rect2((r2.position + off) * k, r2.size * k), false)
			"cd":
				var r5: Rect2 = op[1]
				var IC = load("res://scripts/ui/item_cd.gd")
				IC.draw(_body, Rect2((r5.position + off) * k, r5.size * k), IC.state_of(str(op[2])), UiTheme.font(700), 15.0 * k)
			"marks":
				var r4: Rect2 = op[1]
				OSkin.item_marks(_body, Rect2((r4.position + off) * k, r4.size * k), str(op[2]), op[3], Db.def(str(op[2])))
			"line":
				_body.draw_rect(Rect2(Vector2(float(op[2]), float(op[1])) * k + off * k, Vector2((float(op[3]) - float(op[2])) * k, maxf(1.0, k * 0.5))), op[4])
			"fade":
				var r3: Rect2 = op[1]
				var n: = 8
				for i in n:
					var c: Color = op[2]
					c.a *= 1.0 - float(i) / n
					_body.draw_rect(Rect2((r3.position + off + Vector2(r3.size.x * i / n, 0)) * k, Vector2(r3.size.x / n * k + 0.5, maxf(1.0, k * 0.5))), c)

func _draw_foot() -> void :
	var f: = _frame
	var y: = _body_rect.end.y
	var x0: = f.position.x + 10.0 * k
	var cw: = f.size.x - 20.0 * k
	draw_rect(Rect2(f.position.x, y, f.size.x, maxf(1.0, k * 0.5)), C_LINE)
	var now: = Time.get_ticks_msec()
	if confirm.is_empty():
		draw_rect(Rect2(f.position.x + 3.0 * k, y + k, f.size.x - 6.0 * k, f.end.y - y - 4.0 * k), Color(0, 0, 0, 0.3))
		var acts: = actions()
		var gap: = 6.0 * k
		var rows: = _act_rows(acts.size())
		var per: = int(ceil(acts.size() / float(rows)))
		for i in acts.size():
			var a: Array = acts[i]
			var row: = i / per
			var col: = i % per
			var n_row: = mini(per, acts.size() - row * per)
			var bw: = (cw - gap * (n_row - 1)) / n_row
			var r: = Rect2(x0 + col * (bw + gap), y + 9.0 * k + row * (36.0 + 6.0) * k, bw, 36.0 * k)
			var primary: bool = a[0] == "equip" or a[0] == "unequip" or a[0] == "use" or a[0] == "npcsell" or a[0] == "store"
			_button(r, str(a[1]), str(a[0]), str(a[2]) if a.size() > 2 else str(a[0]), primary, false, pending_until > now)
		return

	var q: = ""
	match str(confirm.act):
		"sell": q = "Sell for %s Gold?" % Db.num(int(v.sellPrice) * int(confirm.qty))
		"drop": q = "Drop to the ground?"
		"split": q = "Split Stack"
		"destroy": q = "Destroy Item"
		"awaken": q = Devil.AWAKEN_Q
		"silk": q = p208_silk_q(v)
		"reset": q = "Reset all masteries and skills?" if str(v.type) == "masteryReset" else "Reset all stat points?"
	var yy: = y + 9.0 * k
	UiTheme.text(self, Vector2(f.position.x, yy + 12.5 * k * 0.95), q, 12.5 * k, UiTheme.TEXT, 700 if confirm.act == "destroy" or confirm.act == "split" else 400, HORIZONTAL_ALIGNMENT_CENTER, f.size.x)
	yy += 12.5 * 1.35 * k
	if _has_stepper():
		yy += 6.0 * k
		var mid: = f.position.x + f.size.x * 0.5
		var mx: = int(_confirm_max())
		var label: = "%s / %s" % [Db.num(int(confirm.qty)), Db.num(mx)]
		var lw: = maxf(72.0, _tw(label, 11.5, 700) + 8.0) * k
		var bw: = 34.0 * k
		var g: = 5.0 * k
		var total: = bw * 4.0 + g * 4.0 + lw
		if confirm.act == "split":
			total += g + 44.0 * k
		var x: = mid - total * 0.5
		for it in [["qmin", "«"], ["qdec", "−"]]:
			_small_btn(Rect2(x, yy, bw, 30.0 * k), str(it[1]), str(it[0]))
			x += bw + g
		UiTheme.text(self, Vector2(x, yy + 15.0 * k + 11.5 * k * 0.36), label, 11.5 * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, lw)
		x += lw + g
		for it in [["qinc", "+"], ["qmax", "»"]]:
			_small_btn(Rect2(x, yy, bw, 30.0 * k), str(it[1]), str(it[0]))
			x += bw + g
		if confirm.act == "split":
			_small_btn(Rect2(x, yy, 44.0 * k, 30.0 * k), "Half", "half", int(confirm.qty) == int(v.qty) / 2)
		yy += 30.0 * k
	if confirm.act == "split":
		yy += 4.0 * k
		UiTheme.text(self, Vector2(f.position.x, yy + 11.0 * k), "You have %s · keeps %s" % [Db.num(int(v.qty)), Db.num(int(v.qty) - int(confirm.qty))], 11.0 * k, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, f.size.x)
		yy += 11.0 * 1.35 * k
	var warn: = _warn_text()
	if warn != "":
		yy += 6.0 * k
		var lines: = _wrap(warn, 10.5, cw / k - 14.0)
		var wh: = (lines.size() * 10.5 * 1.35 + 10.0) * k
		var wr: = Rect2(x0, yy, cw, wh)
		UiTheme.rrect(self, wr, 2.0 * k, Color(0.47, 0.12, 0.07, 0.35), Color(C_RED, 0.4), maxf(1.0, k * 0.5))
		var ly: = yy + 5.0 * k
		for ln in lines:
			UiTheme.text(self, Vector2(x0 + 7.0 * k, ly + 10.5 * k), ln, 10.5 * k, Color("#ffb8a8"))
			ly += 10.5 * 1.35 * k
		yy += wh
	yy += 8.0 * k
	var armed: bool = v.valuable == false or now >= float(confirm.get("armAt", 0.0)) or confirm.act == "split" or confirm.act == "destroy" or confirm.act == "reset"
	if confirm.act == "reset":
		armed = now >= float(confirm.get("armAt", 0.0))
	var bw2: = (cw - 6.0 * k) * 0.5
	_button(Rect2(x0, yy, bw2, 36.0 * k), "Cancel", "cancel", "", false, false, false)
	var lbl: String = {"sell": "Sell", "drop": "Drop", "split": "Split", "destroy": "Destroy", "awaken": "Awaken", "reset": "Reset"}.get(str(confirm.act), "OK")
	if (confirm.act == "destroy" or confirm.act == "reset") and bool(confirm.get("armed2", false)):
		lbl = "Confirm"
	var red: bool = (v.valuable and (confirm.act == "drop" or confirm.act == "sell")) or confirm.act == "destroy" or confirm.act == "reset"
	_button(Rect2(x0 + bw2 + 6.0 * k, yy, bw2, 36.0 * k), lbl, "confirm", str(confirm.act), true, red, not armed or pending_until > now)

func _button(r: Rect2, label: String, act: String, icon: String, primary: bool, red: bool, disabled: bool) -> void :
	var down: = _down_act == act and not disabled
	if OSkin.tex("common/com_button") != null:
		_button_orig(r, label, act, icon, red, disabled, down)
		return
	var fill: = Color(0.16, 0.165, 0.18) if not down else Color(0.24, 0.245, 0.26)
	var border: = C_LINE_HI
	var tcol: = UiTheme.TEXT
	if primary:
		fill = Color(0.88, 0.885, 0.9) if not down else Color(1, 1, 1)
		border = Color(1, 1, 1, 0.95)
		tcol = Color(0.06, 0.065, 0.075)
	if red:
		fill = Color("#9c3a2b") if not down else Color("#c4503d")
		border = Color("#ff8d77")
		tcol = Color.WHITE
	if disabled:
		fill.a *= 0.4
		border.a *= 0.4
		tcol.a *= 0.4
	UiTheme.rrect(self, r, 3.0 * k, fill, border, maxf(1.0, k * 0.5))
	var txt: = label.to_upper()
	var fs: = 11.0 * k
	var spacing: = 0.06 * 11.0 * k
	var tw: = 0.0
	for ch in txt:
		tw += UiTheme.text_w(ch, fs, 700) + spacing
	var ic: Texture2D = null
	var total: = tw + (15.0 * k + 5.0 * k if ic else 0.0)
	var x: = r.get_center().x - total * 0.5
	if ic:
		draw_texture_rect(ic, Rect2(x, r.get_center().y - 7.5 * k, 15.0 * k, 15.0 * k), false)
		x += 20.0 * k
	var by: = UiTheme.baseline(r.position.y, r.size.y, fs)
	for ch in txt:
		UiTheme.text(self, Vector2(x, by), ch, fs, tcol, 700)
		x += UiTheme.text_w(ch, fs, 700) + spacing
	if not disabled:
		_hits.append([r, act])



func _button_orig(r: Rect2, label: String, act: String, icon: String, red: bool, disabled: bool, down: bool) -> void :
	var state: = "disable" if disabled else ("press" if down else "")
	var mod: = Color(1.0, 0.62, 0.55) if red else Color.WHITE
	OSkin.button(self, r, "", state, 11.0 * k, mod)
	var tcol: Color = OSkin.BTN_TEXT if not disabled else Color(OSkin.BTN_TEXT, 0.45)
	var txt: = label.to_upper()
	var fs: = 11.0 * k
	var spacing: = 0.06 * 11.0 * k
	var tw: = 0.0
	for ch in txt:
		tw += UiTheme.text_w(ch, fs, 700) + spacing
	var ic: Texture2D = null
	var total: = tw + (15.0 * k + 5.0 * k if ic else 0.0)
	var x: = r.get_center().x - total * 0.5
	var dy: = k if down else 0.0
	if ic:
		draw_texture_rect(ic, Rect2(x, r.get_center().y - 7.5 * k + dy, 15.0 * k, 15.0 * k), false)
		x += 20.0 * k
	var by: = UiTheme.baseline(r.position.y, r.size.y, fs) + dy
	for ch in txt:
		UiTheme.text(self, Vector2(x, by), ch, fs, tcol, 700, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
		x += UiTheme.text_w(ch, fs, 700) + spacing
	if not disabled:
		_hits.append([r, act])

func _small_btn(r: Rect2, label: String, act: String, off: = false) -> void :
	var down: = _down_act == act
	if OSkin.tex("common/com_button") != null:
		OSkin.button(self, r, "", "disable" if off else ("press" if down else ""), 11.0 * k)
		UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 14.0 * k)), label, (11.0 if label.length() > 1 else 14.0) * k, Color(OSkin.BTN_TEXT, 0.45) if off else OSkin.BTN_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)
		if not off:
			_hits.append([r, act])
		return
	UiTheme.rrect(self, r, 3.0 * k, Color(0.1, 0.1, 0.11) if not down else Color(0.2, 0.2, 0.22), C_LINE, maxf(1.0, k * 0.5))
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 14.0 * k)), label, (11.0 if label.length() > 1 else 14.0) * k, UiTheme.TEXT_OFF if off else UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if not off:
		_hits.append([r, act])

func _svg(key: String, px: float, col: Color) -> Texture2D:
	var ck: = "%s|%d|%s" % [key, int(px), col.to_html()]
	if _icons.has(ck):
		return _icons[ck]
	var body: = str(MMI_ICON.get(key, ""))
	if body == "":
		return null
	var hex: = "#" + col.to_html(false)
	var svg: = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\" width=\"24\" height=\"24\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.7\" stroke-linecap=\"round\" stroke-linejoin=\"round\" opacity=\"%s\">%s</svg>" % [hex, str(snappedf(col.a, 0.01)), body]
	var img: = Image.new()
	if img.load_svg_from_string(svg, maxf(0.25, px / 24.0)) != OK:
		return null
	var tex: = ImageTexture.create_from_image(img)
	_icons[ck] = tex
	return tex


func _hit(pos: Vector2) -> String:
	for h in _hits:
		if (h[0] as Rect2).has_point(pos):
			return str(h[1])
	if _frame.has_point(pos):
		return "" if not _body_rect.has_point(pos) else "body"
	return "backdrop"

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_scroll_by((-40.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 40.0))
		accept_event()
		return
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.index != 0 and not _press.is_empty() and int(_press.get("idx", 0)) != ev.index:
			return
		if ev.pressed:
			_press = {"idx": ev.index, "pos": ev.position, "act": _hit(ev.position), "scroll0": _scroll, "moved": false}
			_down_act = str(_press.act)
			queue_redraw()
		elif not _press.is_empty():
			var p: = _press
			_press = {}
			_down_act = ""
			queue_redraw()
			if bool(p.moved):
				return
			var h: = _hit(ev.position)
			if h != str(p.act):
				return
			if h == "backdrop":
				close()
			elif h != "" and h != "body":
				_act(h)
	elif ev is InputEventScreenDrag:
		accept_event()
		if _press.is_empty() or int(_press.idx) != ev.index:
			return
		var d: Vector2 = ev.position - _press.pos
		if d.length() > 10.0 * k:
			_press.moved = true
			_down_act = ""
		if bool(_press.moved) and _body_rect.has_point(_press.pos):
			_scroll = float(_press.scroll0) - d.y / k
			_scroll_by(0.0)

func _scroll_by(dy: float) -> void :
	var over: = (_body_h + PAD + 4.0) - _body_rect.size.y / k
	_scroll = clampf(_scroll + dy, 0.0, maxf(0.0, over))
	_body.queue_redraw()
	queue_redraw()


var _cd_sig: = ""

func _process(_dt: float) -> void :
	if not visible or _body == null:
		return
	var cs: String = load("res://scripts/ui/item_cd.gd").sig()
	if cs != _cd_sig:
		_cd_sig = cs
		_body.queue_redraw()


const P20ZB_RESET_ARM_MS: = 1000.0


func p183_gender() -> String:
	var m = get_tree().current_scene if is_inside_tree() else null
	if m != null and m.get("self_info") is Dictionary:
		return str(m.self_info.get("gender", ""))
	return ""



func p184_worn_lines(plus: int) -> Array:
	var p: = clampi(plus, 0, 5)
	var out: Array = ["Max HP %d%% increase" % (15 + p), "Max MP %d%% increase" % (15 + p)]
	if p >= 3:
		out.append("Blocking rate 1 increase")
	out.append("Reinforcement +%d / +5" % p)
	return out




static func p208_is_silk(vv: Dictionary) -> bool:
	var d: Dictionary = vv.get("def") if vv.get("def") is Dictionary else {}
	var id: = str(vv.get("stack", {}).get("itemId", "")) if vv.get("stack") is Dictionary else ""
	return str(vv.get("type", "")) == "silkScroll" or str(d.get("type", "")) == "silkScroll" or id.begins_with("silk_scroll")

static func p208_silk_amount(vv: Dictionary) -> int:
	var d: Dictionary = vv.get("def") if vv.get("def") is Dictionary else {}
	for k in ["silk", "silkAmount"]:
		if d.get(k) != null and str(d.get(k)).is_valid_float():
			return int(d.get(k))
	if d.get("params") is Dictionary and (d.params as Dictionary).get("silk") != null:
		return int(d.params.silk)
	var re: = RegEx.create_from_string("(\\d[\\d,]*)")
	var m: = re.search(str(vv.get("name", d.get("name", ""))))
	return int(m.get_string(1).replace(",", "")) if m != null else 0

static func p208_silk_q(vv: Dictionary) -> String:
	var n: = p208_silk_amount(vv)
	return "Add %s silk to your account?" % Db.num(n) if n > 0 else "Add this silk to your account?"






var p283_anchor: = Rect2()

func p283_docked() -> bool:
	return p283_anchor.size.x > 0.0 and str(context.get("mode", "personal")) == "personal"

func p283_place(fr: Rect2, cs: Vector2) -> Rect2:
	if p_hover_at.x >= 0.0:
		return p_hover_place(fr, cs)
	var a: = Rect2(p283_anchor.position / k, p283_anchor.size / k)
	var gap: = 6.0
	var x: = a.position.x - gap - fr.size.x
	if x < 4.0:
		x = a.end.x + gap
		if x + fr.size.x > cs.x - 4.0:
			return fr
	var y: = clampf(a.position.y + 8.0, 4.0, maxf(4.0, cs.y - fr.size.y - 4.0))
	return Rect2(x, y, fr.size.x, fr.size.y)

func _input(ev: InputEvent) -> void :
	if not visible or not p283_docked():
		return
	if ev is InputEventScreenTouch and ev.pressed and not _frame.has_point(ev.position):
		close()













const P404_FILL: = Color8(26, 35, 69, 181)
const P404_CREAM: = Color8(239, 218, 164)
const P404_SEAL: = Color8(255, 217, 83)
const P404_BLUE: = Color8(0, 234, 255)
const P404_RED: = Color8(255, 74, 74)
const P404_GREY: = Color8(200, 200, 200)
const P404_BTN_TEXT: = Color8(254, 251, 216)
const P404_WHITE_LABEL: = {"phyAtk": "Phy. atk. pwr.", "magAtk": "Mag. atk. pwr.", "phyDef": "Phy. def. pwr.", "magDef": "Mag. def. pwr.", 
	"phyAbs": "Phy. absorption", "magAbs": "Mag. absorption", "hr": "Attack rate", "er": "Parry rate", "cri": "Critical", 
	"blk": "Blocking rate", "phyRein": "Phy.  reinforce", "magRein": "Mag. reinforce"}
const P404_MOUNT: = {"head": "Head", "shoulder": "Shoulder", "chest": "Chest", "pants": "Legs", "gloves": "Hands", "boots": "Foot"}
static var p404_on: = true
var _p404: = {}
static var _p404_tex: = {}
static var _p404_font: = {}

static func p404_tex(n: String) -> Texture2D:
	if not _p404_tex.has(n):
		var p: = "res://assets/ui/orig_tip/%s.png" % n
		_p404_tex[n] = load(p) if ResourceLoader.exists(p) else null
	return _p404_tex[n]

static func p404_font(bold: bool) -> Font:
	var w: = 600 if bold else 400
	if not _p404_font.has(w):
		var f: = SystemFont.new()
		f.font_names = PackedStringArray(["Arial", "Liberation Sans", "Roboto", "sans-serif"])
		f.font_weight = w
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_p404_font[w] = f
	return _p404_font[w]

func p404_active() -> bool:
	return p404_on and (confirm.is_empty() or p404c_on) and not v.is_empty() and p404_tex("com_tooltip_corner") != null

func _p404_add(out: Array, text: String, col: Color, bold: = false, icon: Texture2D = null) -> void :
	out.append([text, col, bold, icon])

func _p404_blank(out: Array) -> void :
	if not out.is_empty() and str(out[-1][0]) != "":
		out.append(["", Color(0, 0, 0, 0), false, null])



func p404_lines() -> Array:
	var out: Array = []
	var d: Dictionary = v.def if v.get("def") is Dictionary else {}
	var stack: Dictionary = v.stack if v.get("stack") is Dictionary else {}
	var sealed: = not (v.seal as Array).is_empty()
	var blues: Array = v.blues if v.get("blues") is Array else []
	var name: = str(v.name) + ((" (+%d)" % int(v.get("shownPlus", v.plus))) if int(v.get("shownPlus", v.plus)) > 0 else "")
	var ncol: = P404_SEAL if sealed else (P404_BLUE if not blues.is_empty() else Color.WHITE)
	_p404_add(out, name, ncol, true)
	if str(d.get("type", "")) == "advElixir":
		_p404_add(out, "Duration: 14 days", P404_SEAL, true)
	_p404_blank(out)
	if sealed:
		_p404_add(out, str(v.seal[1]), P404_SEAL, true)
	var kind: = str(v.kind)
	var sort: = kind.get_slice(" - ", 1) if kind.contains(" - ") else kind
	if str(v.type) == "armor":
		sort = p416_armor_sort(kind, d)
	if sort != "":
		_p404_add(out, "Sort of item: %s" % sort, P404_CREAM)
	if str(v.type) == "armor" and P404_MOUNT.has(str(d.get("slot", ""))):
		_p404_add(out, "Mounting part: %s" % str(P404_MOUNT[str(d.slot)]), P404_CREAM)
	if int(v.degree) > 0:
		_p404_add(out, "Degree: %d degrees" % int(v.degree), P404_CREAM)

	var desc: Array = Db.p183_desc(d, p183_gender(), int(v.plus))
	if desc.is_empty() and d.get("desc") is String and str(d.desc) != "":
		desc = [str(d.desc)]
	if not v.gear:
		for key in [["restoreHp", "HP recovery [%s]"], ["restoreMp", "MP recovery [%s]"]]:
			if int(d.get(key[0], 0)) > 0:
				desc.append(str(key[1]) % Db.num(int(d.get(key[0]))))
		for key2 in [["restoreHpPct", "HP recovery [%d]%%"], ["restoreMpPct", "MP recovery [%d]%%"]]:
			if int(d.get(key2[0], 0)) > 0:
				desc.append(str(key2[1]) % int(d.get(key2[0])))
	if not desc.is_empty():
		_p404_blank(out)
		for dl in desc:
			for ln in _p404_wrap(str(dl), 200.0):
				_p404_add(out, ln, Color.WHITE)

	if v.gear and d.has("rollRanges"):
		var st: Dictionary = Db.stats(d, float(stack.get("variance", 0)), int(v.get("shownPlus", v.plus)), blues)
		p_seal_reinf(st, stack)
		var pct: = func(key: String) -> int: return int(st.get("_pct_" + key, 0))
		var rows: Array = []
		var has: = func(key: String) -> bool:
			var r = (d.rollRanges as Dictionary).get(key)
			return r is Array and r.size() >= 2 and (float(r[0]) != 0.0 or float(r[1]) != 0.0)
		if has.call("physAtkMin"): rows.append("%s %d ~ %d (+%d%%)" % [P404_WHITE_LABEL.phyAtk, int(st.get("physAtkMin", 0)), int(st.get("physAtkMax", 0)), pct.call("physAtkMin")])
		if has.call("magAtkMin"): rows.append("%s %d ~ %d (+%d%%)" % [P404_WHITE_LABEL.magAtk, int(st.get("magAtkMin", 0)), int(st.get("magAtkMax", 0)), pct.call("magAtkMin")])
		if has.call("physDef"): rows.append("%s %.1f (+%d%%)" % [P404_WHITE_LABEL.phyDef, float(st.get("physDef", 0)), pct.call("physDef")])
		if has.call("magDef"): rows.append("%s %.1f (+%d%%)" % [P404_WHITE_LABEL.magDef, float(st.get("magDef", 0)), pct.call("magDef")])
		if has.call("physAbsorb"): rows.append("%s %.1f (+%d%%)" % [P404_WHITE_LABEL.phyAbs, float(st.get("physAbsorb", 0)), pct.call("physAbsorb")])
		if has.call("magAbsorb"): rows.append("%s %.1f (+%d%%)" % [P404_WHITE_LABEL.magAbs, float(st.get("magAbsorb", 0)), pct.call("magAbsorb")])
		for r0 in rows:
			pass
		if not rows.is_empty() or v.dur != null:
			_p404_blank(out)
		for r1 in rows:
			_p404_add(out, r1, Color.WHITE)
		if v.dur != null and v.maxDur != null and float(v.maxDur) > 0.0:
			_p404_add(out, "Durability %d/%d (+%d%%)" % [int(v.dur), int(v.maxDur), int(v.durPct) if v.get("durPct") != null else 0], 
				P404_RED if int(v.dur) == 0 else Color.WHITE)
		if has.call("attackRate"): _p404_add(out, "%s %d (+%d%%)" % [P404_WHITE_LABEL.hr, int(st.get("attackRate", 0)), pct.call("attackRate")], Color.WHITE)
		if has.call("parryRatio"): _p404_add(out, "%s %d (+%d%%)" % [P404_WHITE_LABEL.er, int(st.get("parryRatio", 0)), pct.call("parryRatio")], Color.WHITE)
		if has.call("critRating"): _p404_add(out, "%s %d (+%d%%)" % [P404_WHITE_LABEL.cri, int(st.get("critRating", 0)), pct.call("critRating")], Color.WHITE)
		if has.call("blockRatio"): _p404_add(out, "%s %d (+%d%%)" % [P404_WHITE_LABEL.blk, int(st.get("blockRatio", 0)), pct.call("blockRatio")], Color.WHITE)
		if has.call("physReinforceMinPct"):
			_p404_add(out, "%s %.1f %% ~ %.1f %% (+%d%%)" % [P404_WHITE_LABEL.phyRein, float(st.get("physReinforceMinPct", 0)), float(st.get("physReinforceMaxPct", 0)), pct.call("physReinforceMinPct")], Color.WHITE)
		elif has.call("physReinforcePct"):
			_p404_add(out, "%s %.1f %% (+%d%%)" % [P404_WHITE_LABEL.phyRein, float(st.get("physReinforcePct", 0)), pct.call("physReinforcePct")], Color.WHITE)
		if has.call("magReinforceMinPct"):
			_p404_add(out, "%s %.1f %% ~ %.1f %% (+%d%%)" % [P404_WHITE_LABEL.magRein, float(st.get("magReinforceMinPct", 0)), float(st.get("magReinforceMaxPct", 0)), pct.call("magReinforceMinPct")], Color.WHITE)
		elif has.call("magReinforcePct"):
			_p404_add(out, "%s %.1f %% (+%d%%)" % [P404_WHITE_LABEL.magRein, float(st.get("magReinforcePct", 0)), pct.call("magReinforcePct")], Color.WHITE)
	p_adv_lines(out)

	if bool(v.get("devil", false)):
		_p404_blank(out)
		_p404_add(out, "Basic option", P404_CREAM)
		for wl in p184_worn_lines(int(v.plus)):
			_p404_add(out, str(wl), Color.WHITE)
		_p404_blank(out)
		for dl2 in Devil.card_lines(v.stack):
			_p404_add(out, str(dl2[0]), Color.WHITE if dl2[1] == "ok" else P404_CREAM, dl2[1] == "ok")

	var req: Array = []
	if int(v.reqLevel) > 0:
		req.append(["Required level %d" % int(v.reqLevel), v.reqOk])
	var mline: = str(v.get("reqMasteryText", ""))
	if mline != "":
		req.append([mline, bool(v.get("reqMasteryOk", false))])
	var dg: = Devil.gender_of(str(v.itemId))
	if dg != "":
		req.append(["Female" if dg == "female" else "Male", str(me.get("gender", dg)) == dg])
	if str(v.race) != "":
		req.append(["European" if v.race == "european" else "Chinese", v.raceOk])
	if not req.is_empty():
		_p404_blank(out)
		for rq in req:
			_p404_add(out, str(rq[0]), Color.WHITE if bool(rq[1]) else P404_RED)
	if not v.gear and (int(v.qty) > 1 or int(v.stackMax) > 1):
		_p404_add(out, "Quantity %d" % int(v.qty), Color.WHITE)
		_p404_add(out, "Maximum possessing number %d" % int(v.stackMax), Color.WHITE)
	if v.gear and d.get("maxMagicOptions") != null:
		_p404_add(out, "Max No. of magic options: %dUnit" % int(d.maxMagicOptions), P404_CREAM)
	if not blues.is_empty():
		_p404_blank(out)
		for bl in blues:
			_p404_add(out, str(bl), P404_BLUE, true)
	if v.gear and str(v.type) in ["weapon", "armor", "shield", "accessory"]:
		if int(v.get("adv", 0)) > 0:
			_p404_add(out, "Advanced elixir is in effect  [+%d]" % int(v.adv), P404_SEAL, true)
			if str(context.get("mode", "")) == "market":
				var p_mlt: = str(Db.p_adv_left_text(Db.p_adv_left_ms(v.stack if v.get("stack") is Dictionary else {})))
				if p_mlt != "":
					_p404_add(out, p_mlt, P404_SEAL)
		else:
			_p404_add(out, "Able to use Advanced elixir.", P404_GREY, true)
	if str(context.get("mode", "")) == "market" and context.get("lines") is Array:
		_p404_blank(out)
		for ml in context.lines:
			_p404_add(out, str(ml), P404_CREAM, true)
	return out

func _p404_wrap(s: String, w_orig: float, bold: = false) -> PackedStringArray:
	var f: = p404_font(bold)
	var out: = PackedStringArray()
	var cur: = ""
	for wd in s.split(" ", false):
		var t: = wd if cur == "" else cur + " " + wd
		if cur != "" and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > w_orig:
			out.append(cur)
			cur = wd
		else:
			cur = t
	if cur != "":
		out.append(cur)
	return out




const P404_MAX_W: = 400.0
const P404_ICON: = 48.0
const P404_ICON_GAP: = 6.0


func _p404_split(lines: Array) -> Array:
	var hdr: Array = []
	var body: Array = []
	var in_hdr: = true
	for ln in lines:
		if in_hdr and str(ln[0]) == "" and not hdr.is_empty() and hdr.size() > 1:
			in_hdr = false
		if in_hdr:
			if str(ln[0]) != "":
				hdr.append([str(ln[0]), ln[1], ln[2], null])
		else:
			body.append(ln)
	return [hdr, body]

func p404_render() -> void :
	k = UiTheme.k(get_viewport()) * p_pc_k()
	size = get_viewport_rect().size
	var vp: = get_viewport_rect().size
	var s: = k * 0.75
	var all: = _p404_split(p404_lines())
	var acts: Array = actions()
	var cf: = {}
	if not confirm.is_empty():
		cf = p404c_parts()
		all[1] = cf.body
		acts = cf.acts

	var maxw: = minf(P404_MAX_W, (vp.x * 0.92) / s - 16.0)
	var hcol: = maxw - P404_ICON - P404_ICON_GAP
	var hdr: Array = []
	for ln in all[0]:
		for wl in _p404_wrap(str(ln[0]), hcol, bool(ln[2])):
			hdr.append([wl, ln[1], ln[2], null])
	var body: Array = []
	for ln in all[1]:
		if str(ln[0]) == "":
			body.append(ln)
			continue
		for wl in _p404_wrap(str(ln[0]), maxw, bool(ln[2])):
			body.append([wl, ln[1], ln[2], null])
	var w: = 0.0
	for ln in hdr:
		w = maxf(w, P404_ICON + P404_ICON_GAP + p404_font(bool(ln[2])).get_string_size(str(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	for ln in body:
		w = maxf(w, p404_font(bool(ln[2])).get_string_size(str(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	var btn_w: float = p404w_btn( not cf.is_empty()).w
	var btn_gap: = 4.0
	w = minf(maxw, maxf(w, acts.size() * btn_w + maxf(0.0, acts.size() - 1) * btn_gap))
	if bool(cf.get("step", false)):
		w = minf(maxw, maxf(w, p404c_step_w()))
	w = maxw
	var pitch: = 18.0
	var hdr_h: = maxf(P404_ICON, pitch * hdr.size())
	var h: = hdr_h + pitch * body.size() + (pitch + 24.0 if not acts.is_empty() else 0.0)
	if bool(cf.get("step", false)):
		h += 24.0 + 6.0
	s = minf(s, (vp.y * 0.92) / (h + 16.0))
	var box: = Rect2(Vector2.ZERO, Vector2(w, h) * s)
	box.position = ((vp - box.size) * 0.5).round()
	if p283_docked():
		var cs: = vp / k
		var fr2: = p283_place(Rect2(box.position / k, (box.size + Vector2(16, 16) * s) / k), cs)
		box.position = (fr2.position * k + Vector2(8, 8) * s).round()

	var m: = (8.0 + 12.0) * s
	box.position.x = clampf(box.position.x, m, maxf(m, vp.x - box.size.x - m))
	box.position.y = clampf(box.position.y, m, maxf(m, vp.y - box.size.y - m))
	_p404 = {"hdr": hdr, "body": body, "s": s, "pitch": pitch, "hdr_h": hdr_h, "box": box, "acts": acts, "step": bool(cf.get("step", false)), "cf": not cf.is_empty(), "btn": p404w_btn( not cf.is_empty())}
	_frame = box.grow(8.0 * s)
	_body_rect = Rect2()
	_body.size = Vector2.ZERO
	queue_redraw()

func p404_draw() -> void :
	if _p404.is_empty():
		return
	_hits.clear()
	if not p283_docked():
		draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, 0.35))
	var s: float = _p404.s
	var box: Rect2 = _p404.box
	var a: = float(196) / 255.0
	var m: = Color(1, 1, 1, a)
	var b: = 8.0 * s
	var o: = box.position
	var z: = box.size
	var pc: = p404_pieces()
	if not pc.is_empty():
		draw_texture_rect(pc.tl, Rect2(o.x - b, o.y - b, b, b), false, m)
		draw_texture_rect(pc.tr, Rect2(o.x + z.x, o.y - b, b, b), false, m)
		draw_texture_rect(pc.br, Rect2(o.x + z.x, o.y + z.y, b, b), false, m)
		draw_texture_rect(pc.bl, Rect2(o.x - b, o.y + z.y, b, b), false, m)
		draw_texture_rect(pc.left, Rect2(o.x - b, o.y, b, z.y), false, m)
		draw_texture_rect(pc.right, Rect2(o.x + z.x, o.y, b, z.y), false, m)
		draw_texture_rect(pc.top, Rect2(o.x, o.y - b, z.x, b), false, m)
		draw_texture_rect(pc.bottom, Rect2(o.x, o.y + z.y, z.x, b), false, m)
	draw_rect(box, P404_FILL)
	var fs: = maxi(6, int(round(12.0 * s)))
	var pitch: float = float(_p404.pitch) * s

	var ib: = Rect2(o, Vector2(P404_ICON, P404_ICON) * s)
	var well: = OSkin.tex("common/msgbox_itemwindow")
	if well != null:
		draw_texture_rect(well, ib, false)
	var tex: = Db.icon_tex(str(v.itemId), str(me.get("gender", "male")))
	var icr: = Rect2(ib.position + Vector2(4, 4) * s, Vector2(40, 40) * s)
	if tex:
		draw_texture_rect(tex, icr, false)
	if OSkin.tex("item/item_number_0") != null:
		OSkin.item_marks(self, icr, str(v.itemId), v.stack, Db.def(str(v.itemId)))
	var hx: = o.x + (P404_ICON + P404_ICON_GAP) * s
	var y: = o.y
	for ln in _p404.hdr:
		var f: = p404_font(bool(ln[2]))
		draw_string(f, Vector2(hx, y + (pitch - f.get_height(fs)) * 0.5 + f.get_ascent(fs)), str(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ln[1])
		y += pitch
	y = o.y + float(_p404.hdr_h) * s
	for ln in _p404.body:
		if str(ln[0]) != "":
			var f2: = p404_font(bool(ln[2]))
			draw_string(f2, Vector2(o.x, y + (pitch - f2.get_height(fs)) * 0.5 + f2.get_ascent(fs)), str(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ln[1])
		y += pitch
	if bool(_p404.get("step", false)):
		y += 6.0 * s
		p404c_draw_step(o.x, z.x, y, s, fs)
		y += 24.0 * s

	var acts: Array = _p404.acts
	if not acts.is_empty():
		y += pitch
		var art: Dictionary = _p404.get("btn", p404w_btn(false))
		var gap: = 4.0 * s
		var bw: = minf(float(art.w) * s, (z.x - (acts.size() - 1) * gap) / float(acts.size()))
		var bh: = 24.0 * s
		var row: = acts.size() * bw + (acts.size() - 1) * gap
		var x0: = o.x + (z.x - row) * 0.5
		var share: = z.x / float(acts.size())
		var fbt: = p404_font(false)
		for i in acts.size():
			var ac: Array = acts[i]
			var r: = Rect2(x0, y, bw, bh)
			var off: bool = ac.size() > 3 and bool(ac[3])
			var down: = _down_act == str(ac[0]) and not off
			var t: Texture2D = p404w_tex(str(art.n), off, down)
			if t != null:
				draw_texture_rect(t, r, false, Color(1.0, 0.62, 0.55) if ac.size() > 4 and bool(ac[4]) else Color.WHITE)
			var lab: = str(ac[1])
			var lw: = fbt.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(fbt, Vector2(r.get_center().x - lw * 0.5, r.position.y + (bh - fbt.get_height(fs)) * 0.5 + fbt.get_ascent(fs) + (s if down else 0.0)), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(P404_BTN_TEXT, 0.45) if off else P404_BTN_TEXT)
			if not off:
				_hits.append([Rect2(o.x + share * i, y - 8.0 * s, share, bh + 16.0 * s), str(ac[0])])
			x0 += bw + gap

	var fr: = box.grow(b)
	var xc: = Vector2(fr.end.x - 2.0 * s, fr.position.y + 2.0 * s)
	var xs: = 18.0 * s
	if not OSkin.art_button(self, Rect2(xc - Vector2(xs, xs) * 0.5, Vector2(xs, xs)), "common/com_windowclose", _down_act == "close"):
		draw_circle(xc, xs * 0.5, Color(0.1, 0.12, 0.2, 0.9))
	var xh: = p404w_close_hit(xc, s)
	_hits.push_front([xh, "close"])
	if p404w_show_hit:
		p404w_dash(xh, Color(1, 0.3, 0.3, 0.95), maxf(1.0, s))



static var _p404_pc: = {}

static func p404_pieces() -> Dictionary:
	if _p404_pc.is_empty():
		var c: Texture2D = p404_tex("com_tooltip_corner")
		var e: Texture2D = p404_tex("com_tooltip_edge")
		if c == null or e == null:
			return {}
		var ci: = c.get_image().duplicate()
		var ei: = e.get_image().duplicate()
		for im in [ci, ei]:
			if im.is_compressed():
				im.decompress()
		var mk: = func(img: Image, fx: bool, fy: bool) -> Texture2D:
			var x: = img.duplicate()
			if fx: x.flip_x()
			if fy: x.flip_y()
			return ImageTexture.create_from_image(x)
		var topi: = ei.duplicate()
		topi.rotate_90(CLOCKWISE)
		_p404_pc = {"tl": mk.call(ci, false, false), "tr": mk.call(ci, true, false), "bl": mk.call(ci, false, true), "br": mk.call(ci, true, true), 
			"left": mk.call(ei, false, false), "right": mk.call(ei, true, false), "top": mk.call(topi, false, false), "bottom": mk.call(topi, false, true)}
	return _p404_pc






static var p404c_on: = true

func _p404c_armed() -> bool:
	var now: = Time.get_ticks_msec()
	var armed: bool = v.valuable == false or now >= float(confirm.get("armAt", 0.0)) or confirm.act == "split" or confirm.act == "destroy" or confirm.act == "reset"
	if confirm.act == "reset":
		armed = now >= float(confirm.get("armAt", 0.0))
	return armed and pending_until <= now

func p404c_question() -> String:
	match str(confirm.act):
		"sell": return "Sell for %s Gold?" % Db.num(int(v.sellPrice) * int(confirm.qty))
		"drop": return "Drop to the ground?"
		"split": return "Split Stack"
		"destroy": return "Destroy Item"
		"awaken": return Devil.AWAKEN_Q
		"silk": return p208_silk_q(v)
		"reset": return "Reset all masteries and skills?" if str(v.type) == "masteryReset" else "Reset all stat points?"
	return ""


func p404c_parts() -> Dictionary:
	var body: Array = [["", Color(0, 0, 0, 0), false, null]]
	_p404_add(body, p404c_question(), Color.WHITE, true)
	if confirm.act == "split":
		_p404_add(body, "You have %s - keeps %s" % [Db.num(int(v.qty)), Db.num(int(v.qty) - int(confirm.qty))], P404_GREY)
	var warn: = _warn_text()
	if warn != "":
		_p404_add(body, warn, P404_RED)
	var lbl: String = {"sell": "Sell", "drop": "Drop", "split": "Split", "destroy": "Destroy", "awaken": "Awaken", "reset": "Reset"}.get(str(confirm.act), "OK")
	if (confirm.act == "destroy" or confirm.act == "reset") and bool(confirm.get("armed2", false)):
		lbl = "Confirm"
	var red: bool = (v.valuable and (confirm.act == "drop" or confirm.act == "sell")) or confirm.act == "destroy" or confirm.act == "reset"
	var acts: Array = [["cancel", "Cancel", "", false, false], ["confirm", lbl, str(confirm.act), not _p404c_armed(), red]]
	return {"body": body, "acts": acts, "step": _has_stepper()}

const P404C_SB: = 56.0
const P404C_LW: = 88.0
func p404c_step_w() -> float:
	return P404C_SB * 4.0 + 4.0 * 4.0 + P404C_LW + (4.0 + P404C_SB if confirm.get("act") == "split" else 0.0)

func p404c_draw_step(x0: float, zw: float, y: float, s: float, fs: int) -> void :
	var total: = p404c_step_w() * s
	var x: = x0 + (zw - total) * 0.5
	var bh: = 24.0 * s
	var items: Array = [["qmin", "<<", P404C_SB], ["qdec", "-", P404C_SB], ["", "%s / %s" % [Db.num(int(confirm.qty)), Db.num(int(_confirm_max()))], P404C_LW], 
		["qinc", "+", P404C_SB], ["qmax", ">>", P404C_SB]]
	if confirm.act == "split":
		items.append(["half", "Half", P404C_SB])
	var fb: = p404_font(true)
	for it in items:
		var r: = Rect2(x, y, float(it[2]) * s, bh)
		var lab: = str(it[1])
		if str(it[0]) == "":
			draw_rect(r, Color(0, 0, 0, 0.45))
			draw_rect(r, Color(P404_CREAM, 0.55), false, maxf(1.0, s * 0.75))
		else:
			var off: bool = str(it[0]) == "half" and int(confirm.qty) == int(v.qty) / 2
			var down: = _down_act == str(it[0]) and not off
			var t: Texture2D = p404w_tex("com_m_button02", off, down)
			if t != null:
				draw_texture_rect(t, r, false)
			if not off:
				_hits.append([r.grow_individual(2.0 * s, 10.0 * s, 2.0 * s, 10.0 * s), str(it[0])])
		var col: Color = P404_CREAM if str(it[0]) == "" else P404_BTN_TEXT
		var lw: = fb.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(fb, Vector2(r.get_center().x - lw * 0.5, r.position.y + (bh - fb.get_height(fs)) * 0.5 + fb.get_ascent(fs)), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		x += r.size.x + 4.0 * s





func p404w_btn(confirm_row: bool) -> Dictionary:
	if confirm_row and p404_tex("com_mid_button02") != null:
		return {"n": "com_mid_button02", "w": 112.0}
	if p404_tex("com_mid_button") != null:
		return {"n": "com_mid_button", "w": 88.0}
	return {"n": "com_button", "w": 76.0}

static func p404w_tex(base: String, off: bool, down: bool) -> Texture2D:
	var t: Texture2D = p404_tex(base + ("_disable" if off else ("_press" if down else "")))
	if t == null:
		t = p404_tex("com_button_disable" if off else ("com_button_press" if down else "com_button"))
	return t



const P404W_CLOSE_HIT: = 44.0
static var p404w_show_hit: = false

static func p404w_close_hit(xc: Vector2, s: float) -> Rect2:
	var hz: = P404W_CLOSE_HIT * s
	return Rect2(xc + Vector2(6.0, -6.0) * s - Vector2(hz, hz) * 0.5, Vector2(hz, hz))

func p404w_dash(r: Rect2, col: Color, wdt: float) -> void :
	var seg: = 6.0 * wdt
	for e in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var n: = int(a.distance_to(b) / (seg * 2.0)) + 1
		for i in n:
			var t0: = float(i) / n
			draw_line(a.lerp(b, t0), a.lerp(b, minf(1.0, t0 + 0.5 / n)), col, wdt)




const P416_EU: = {"Armor": "Heavy armor", "Protector": "Light armor", "Garment": "Robe"}

func p416_armor_sort(kind: String, d: Dictionary) -> String:
	var cls: = kind.get_slice(" - ", 0) if kind.contains(" - ") else kind
	if str(d.get("race", "")) == "european":
		return str(P416_EU.get(cls, cls))
	return cls





const P_ORIG_WIN: = preload("res://scripts/ui/orig_win.gd")

static func p_pc_k() -> float:
	return P_ORIG_WIN.pcx_scale


var p_hover_at: = Vector2(-1, -1)

func p_hover_place(fr: Rect2, cs: Vector2) -> Rect2:
	var c: = p_hover_at / k
	var x: = c.x + 18.0
	if x + fr.size.x > cs.x - 4.0:
		x = c.x - 18.0 - fr.size.x
	if p283_anchor.size.x > 0.0:
		var a: = Rect2(p283_anchor.position / k, p283_anchor.size / k)
		x = a.position.x - 6.0 - fr.size.x
		if x < 4.0:
			x = a.end.x + 6.0
	x = clampf(x, 4.0, maxf(4.0, cs.x - fr.size.x - 4.0))
	var y: = clampf(c.y - fr.size.y * 0.3, 4.0, maxf(4.0, cs.y - fr.size.y - 4.0))
	return Rect2(x, y, fr.size.x, fr.size.y)




func p_adv_lines(out: Array) -> void :
	var n: = int(v.get("adv", 0))
	if n <= 0 or str(context.get("mode", "")) == "market":
		return
	_p404_blank(out)
	var lt: = str(Db.p_adv_left_text(float(v.get("advLeftMs", 0.0))))
	if lt != "":
		_p404_add(out, lt, P404_CREAM)






const P_SEAL_KEYS: = ["physReinforceMinPct", "physReinforceMaxPct", "magReinforceMinPct", "magReinforceMaxPct", "physReinforcePct", "magReinforcePct"]

static func p_seal_reinf(st: Dictionary, stack: Dictionary) -> void :
	var sr = stack.get("sealReinf")
	if not (sr is Dictionary):
		return
	for k in P_SEAL_KEYS:
		if sr.get(k) != null:
			st[k] = float(sr[k])
