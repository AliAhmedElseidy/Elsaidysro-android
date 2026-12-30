extends "res://scripts/ui/macro_window.gd"




















const OSk: = preload("res://scripts/ui/orig_skin.gd")
const TABS_O: = [["settings", "Settings"], ["attack", "Attack"], ["buff", "Buff"], ["party", "Party Buff"], ["potion", "Auto Potion"]]
const PADX: = 12.0
const TOP_H: = 32.0
const TABS_H: = 30.0
const TXT_O: = Color(0.96, 0.96, 0.97)
const DIM_O: = Color(0.62, 0.63, 0.66)
const OFF_O: = Color(0.42, 0.43, 0.46)
const OK_O: = Color(0.62, 0.85, 0.55)
const BAD_O: = Color(1.0, 0.55, 0.48)
const CHECK_RED: = Color(0.86, 0.18, 0.14)
const ROW_BG: = Color(0.07, 0.072, 0.08, 0.92)
const ROW_LINE: = Color(1, 1, 1, 0.16)
const CELL: = 44.0
const CGAP: = 4.0
const NA_ICON_O: = "act_attack"
const LONG_DRAG_MS: = 280.0

var _mem: = -1
var _ap_sub: = "char"

var _ga: Control = null
var _gu: Control = null
var _ghost_c: Control = null
var _ga_r: = Rect2()
var _gu_r: = Rect2()
var _acq: Array = []
var _use: Array = []
var _sa: = 0.0
var _su: = 0.0
var _t0: = 0.0
var _gdrag: = {}

func _ready() -> void :
	super._ready()
	_ga = Control.new()
	_ga.clip_contents = true
	_ga.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ga.draw.connect(_draw_ga)
	body.add_child(_ga)
	_gu = Control.new()
	_gu.clip_contents = true
	_gu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gu.draw.connect(_draw_gu)
	body.add_child(_gu)
	_ghost_c = Control.new()
	_ghost_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost_c.draw.connect(_draw_ghost_o)
	panel.add_child(_ghost_c)

func open(_arg = null) -> void :
	for kk in ["settings", "attack", "buff", "party", "potion"]:
		if not _scroll.has(kk):
			_scroll[kk] = 0.0
	_bind()
	if visible:
		return
	tab = "settings" if _arg == null or str(_arg) == "" else str(_arg)
	var p90_b = get_node_or_null("/root/Bench")
	if p90_b != null and p90_b.has_method("p90_event"):
		p90_b.p90_event("macro_open")
	_pick = {}
	_gdrag = {}
	visible = true
	_relayout()
	if is_inside_tree():
		_ring_timer.start()
	_ring_update()
	if brain != null and brain.get("lo_cfg") == null:
		Net.send("loadout.get", {})

func close() -> void :
	if brain != null and visible:
		brain.flush_saves()
	super.close()

func covers(pos: Vector2) -> bool:
	return visible and panel != null and (panel.get_global_rect().has_point(pos) or p409_global_tap().has_point(pos))

func hides_hud() -> Array:
	return ["combat", "chat"]


func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	_css = vs / k
	_w = minf(_css.x - 16.0, 680.0)
	_h = minf(_css.y - 8.0, 440.0)
	_win = Rect2(roundf((_css.x - _w) * 0.5 * k), roundf((_css.y - _h) * 0.5 * k), _w * k, _h * k)
	panel.position = _win.position
	panel.size = _win.size
	body.position = Vector2(PADX * k, _content_y() * k)
	body.size = Vector2(_cw() * k, _view_h() * k)
	_ghost_c.position = Vector2.ZERO
	_ghost_c.size = panel.size
	p409_sync()
	_rebuild()

func _content_y() -> float:
	return TOP_H + TABS_H + 4.0

func _view_h() -> float:
	return _h - _content_y() - FOOT_H

func _cw() -> float:
	return _w - PADX * 2.0

func _local(pos: Vector2) -> Vector2:
	var p: = (pos - _win.position) / k
	return Vector2(p.x - PADX, p.y)


func _skill_tab() -> bool:
	return tab in ["attack", "buff", "party"] and _pick.is_empty()

func _rebuild() -> void :
	_items = []
	var grids: = false
	if not _pick.is_empty():
		_build_pick()
	else:
		match tab:
			"settings": _build_settings()
			"attack", "buff", "party":
				_build_skills()
				grids = true
			"potion": _build_potion_o()
	_ga.visible = grids
	_gu.visible = grids
	if grids:
		_ga.position = _ga_r.position * k
		_ga.size = _ga_r.size * k
		_gu.position = _gu_r.position * k
		_gu.size = _gu_r.size * k
		_sa = clampf(_sa, 0.0, _ga_max())
		_su = clampf(_su, 0.0, _gu_max())
		_ga.queue_redraw()
		_gu.queue_redraw()
	var key: = "pick" if not _pick.is_empty() else tab
	_scroll[key] = clampf(float(_scroll.get(key, 0.0)), 0.0, maxf(0.0, _content_h - _view_h()))
	panel.queue_redraw()
	body.queue_redraw()


func _pframe(r: Rect2, title: String) -> void :
	_add({"k": "pframe", "r": r, "title": title})

func _cbrow(r: Rect2, id: String, label: String, on: bool, dis: = false, check_left: = false) -> void :
	_add({"k": "cbrow", "r": r, "id": id, "label": label, "on": on, "dis": dis, "left": check_left})





func _build_settings() -> void :
	var c: Dictionary = brain.cfg
	var cw: = _cw()
	var y: = 2.0
	_add({"k": "rowbg", "r": Rect2(0, y, cw, 38.0)})
	_add({"k": "text", "p": Vector2(10.0, y + 24.0), "s": "Hunting range", "sz": 12.5, "w": 700, "c": TXT_O})
	var choices: Array = BrainScript.P85_RANGES
	var bx: = 140.0
	var bw: = (cw - bx - 8.0 - (choices.size() - 1) * 6.0) / choices.size()
	var cur: = int(round(float(c.radiusU)))
	for i in choices.size():
		var v: = int(choices[i])
		var ok: bool = v >= BrainScript.P85_RANGE_MIN and v <= BrainScript.P85_RANGE_MAX
		_add({"k": "rbtn", "r": Rect2(bx + i * (bw + 6.0), y + 6.0, bw, 26.0), "id": ("range:%d" % v) if ok else "", "label": "%dm" % v, 
			"on": ok and v == cur and not bool(c.noLimit), "dis": not ok})
	y += 44.0
	var cols: = [["Hunting", [["dontAttack", "Don't attack monsters"], ["buffParty", "Buff party"], ["skipUniques", "Skip uniques"], 
			["autoRelog", "Auto attack after relog"]]], 
		["Revive", [["autoRes", "Auto resurrect"], ["autoAcceptRes", "Accept resurrection"], ["useResScroll", "Use resurrection scroll"]]], 
		["Pet +", [["autoPick", "Auto pick (pet)"], ["petAttack", "Pet attack"], ["autoBerserk", "Berserk mode"], ["autoDevil", "Devil's Spirit"]]]]
	var colw: = (cw - 2.0 * 8.0) / 3.0
	var ymax: = y
	for ci in cols.size():
		var x: = ci * (colw + 8.0)
		var yy: = y
		_add({"k": "text", "p": Vector2(x + 4.0, yy + 15.0), "s": str(cols[ci][0]), "sz": 12.0, "w": 700, "c": DIM_O})
		yy += 22.0
		for f in cols[ci][1]:
			_add({"k": "rowbg", "r": Rect2(x, yy, colw, 34.0)})
			var on: = bool(c.get(f[0], f[0] in ["autoPick", "petAttack"]))
			_add({"k": "cbrow", "r": Rect2(x, yy, colw, 34.0), "id": "cfg:" + str(f[0]), "label": str(f[1]), "on": on, "big": true})
			yy += 38.0
		ymax = maxf(ymax, yy)
	_content_h = ymax + 4.0


func _build_potion_o() -> void :
	var cw: = _cw()
	var y: = 2.0
	var tw: = (cw - 8.0) * 0.5
	_add({"k": "subtab", "r": Rect2(0, y, tw, 26.0), "id": "apsub:char", "label": "Character", "on": _ap_sub == "char"})
	_add({"k": "subtab", "r": Rect2(tw + 8.0, y, tw, 26.0), "id": "apsub:pet", "label": "Pet", "on": _ap_sub == "pet"})
	y += 32.0
	var colw: = (cw - 16.0) * 0.5
	var a: Dictionary = brain.ap
	if _ap_sub == "char":
		var vg: Dictionary = a.vigor
		var y1: = _prow(0.0, y, colw, "apslot:vigor", vg.get("itemDefId"), "apvig:hpEnabled", "Vigor (HP)", bool(vg.hpEnabled), "apvig:hpThresholdPct", int(vg.hpThresholdPct))
		_prow(colw + 16.0, y, colw, "apslot:hp", a.hp.get("itemDefId"), "apen:hp", "HP", bool(a.hp.enabled), "appct:hp", int(a.hp.thresholdPct))
		y = y1 + 6.0
		y1 = _prow(0.0, y, colw, "apslot:vigor", vg.get("itemDefId"), "apvig:mpEnabled", "Vigor (MP)", bool(vg.mpEnabled), "apvig:mpThresholdPct", int(vg.mpThresholdPct))
		_prow(colw + 16.0, y, colw, "apslot:mp", a.mp.get("itemDefId"), "apen:mp", "MP", bool(a.mp.enabled), "appct:mp", int(a.mp.thresholdPct))
		y = y1 + 6.0

		var pur: Dictionary = a.get("pillPur", {}) if a.get("pillPur") is Dictionary else {}
		_prow(0.0, y, colw, "pillslot:purification", _pill_item("purification"), "apen:pillPur", "Purification Pills", bool(pur.get("enabled", false)), "", 0)
		y1 = _prow(colw + 16.0, y, colw, "pillslot:pill", _pill_item("pill"), "apen:pill", "Universal Pills", bool(a.pill.get("enabled", false)), "", 0)
		y = y1 + 2.0
		y += _text_block(0.0, y + 2.0, "Tap a slot to choose the item from your bag. Universal Pill: poison / burn / freeze / shock / zombie. Purification Pill (from the bag): sleep / curses.", 9.0, cw, DIM_O)
	else:
		var tg: = str(a.petHp.get("target", "growth"))
		var y1: = _prow(0.0, y, colw, "apslot:petHp", a.petHp.get("itemDefId"), "apen:petHp", "HP Recovery Kit", bool(a.petHp.enabled), "appct:petHp", int(a.petHp.thresholdPct))
		var pr: Dictionary = a.get("petRevive", {"itemDefId": null, "enabled": true})
		_prow(colw + 16.0, y, colw, "apslot:petRevive", pr.get("itemDefId"), "apen:petRevive", "Resurrect Pet", bool(pr.get("enabled", true)), "", 0)
		_cbrow(Rect2(colw + 16.0 + 48.0, y + 40.0, 104.0, 22.0), "aptgt:growth", "Attack Pet", tg not in ["mount", "trans"], false, true)
		_cbrow(Rect2(colw + 16.0 + 48.0 + 110.0, y + 40.0, 80.0, 22.0), "aptgt:mount", "Horse", tg == "mount", false, true)
		_cbrow(Rect2(colw + 16.0 + 48.0 + 196.0, y + 40.0, 80.0, 22.0), "aptgt:trans", "Trans", tg == "trans", false, true)
		y = y1 + 6.0
		y1 = _prow(0.0, y, colw, "apslot:petHgp", a.petHgp.get("itemDefId"), "apen:petHgp", "HGP Recovery Potion", bool(a.petHgp.enabled), "appct:petHgp", int(a.petHgp.thresholdPct))
		y = y1 + 6.0
		var cu: Dictionary = a.get("petCure", {"enabled": true})
		y1 = _prow(0.0, y, colw, "pcure:slot", brain.p_cure_item(), "apen:petCure", "Abnormal State Recovery Potion", bool(cu.get("enabled", true)), "", 0)
		_add({"k": "text", "p": Vector2(46.0, y + 36.0), "s": "Used on your trade transport when it has an abnormal state.", "sz": 9.0, "w": 400, "c": DIM_O})
		y = y1 + 2.0
		y += _text_block(0.0, y + 2.0, "HP kit is used on: the attack pet, the horse or the trade transport.", 9.0, cw, DIM_O)
	_content_h = y + 6.0


func _prow(x: float, y: float, w: float, slot_id: String, item_id, cb_id: String, label: String, on: bool, sid: String, pct: int, dis: = false) -> float:
	_add({"k": "oslot", "r": Rect2(x, y + 2.0, 40.0, 40.0), "id": slot_id, "tex": _item_tex(item_id) if item_id != null else null, 
		"qty": brain.item_count(item_id) if item_id != null else -1, "dis": dis})
	if dis:
		_add({"k": "cbrow", "r": Rect2(x + 46.0, y, w - 46.0, 22.0), "label": label, "on": false, "dis": true, "left": true})
	else:
		_cbrow(Rect2(x + 46.0, y, w - 46.0 - (60.0 if sid != "" else 0.0), 22.0), cb_id, label, on, false, true)
	if sid != "":
		_add({"k": "vbox", "r": Rect2(x + w - 56.0, y + 2.0, 40.0, 18.0), "s": "%d" % _live(sid, pct)})
		_add({"k": "text", "p": Vector2(x + w - 12.0, y + 15.0), "s": "%", "sz": 10.0, "w": 600, "c": TXT_O})
		_oslider(x + 46.0, y + 24.0, w - 46.0, sid, float(pct), 10.0, 90.0, 5.0, not on)
		return y + 46.0
	return y + 44.0


func _oslider(x: float, y: float, w: float, id: String, v: float, lo: float, hi: float, step: float, dis: bool) -> void :
	_add({"k": "arrow", "r": Rect2(x, y, 18.0, 18.0), "id": "arr:%s:-%s" % [id, str(step)] if not dis else "", "dir": -1, "dis": dis})
	_add({"k": "slider", "r": Rect2(x + 21.0, y - 4.0, w - 42.0, 26.0), "id": id, "v": v, "min": lo, "max": hi, "step": step, "dis": dis})
	_add({"k": "arrow", "r": Rect2(x + w - 18.0, y, 18.0, 18.0), "id": "arr:%s:+%s" % [id, str(step)] if not dis else "", "dir": 1, "dis": dis})


func _pill_item(group: String):
	var slot = brain.ap.get("pill" if group == "pill" else "pillPur")
	var pick = slot.get("itemDefId") if slot is Dictionary else null
	if pick != null and str(Db.def(str(pick)).get("cooldownGroup", "")) == group:
		return pick
	for st in brain.bag:
		if st is Dictionary and st.get("itemId") != null:
			var df: = Db.def(str(st.itemId))
			if str(df.get("cooldownGroup", "")) == group and df.get("cure") != null:
				return str(st.itemId)
	return null


func _build_skills() -> void :
	var cw: = _cw()
	var vh: = _view_h()
	var lw: = floorf(cw * 0.5)
	var rx: = lw + 8.0
	var rw: = cw - rx
	if tab == "party":
		lw = floorf(cw * 0.36)
		rx = lw + 8.0
		rw = cw - rx
	_pframe(Rect2(0, 0, lw, vh), "Party" if tab == "party" else "Acquired Skills")
	_pframe(Rect2(rx, 0, rw, vh), _party_title() if tab == "party" else "Skills to Use")
	_ga_r = Rect2(6.0, 24.0, lw - 12.0, vh - 30.0)
	_acq = _acq_list()
	var top: = 24.0
	if tab == "attack" or tab == "buff":
		var ref: = "attack" if tab == "attack" else "buff"
		top = _wset_row_o(rx + 6.0, top + 2.0, rw - 12.0, ref) + 4.0
	else:
		_cbrow(Rect2(rx + 6.0, top + 2.0, rw - 12.0, 26.0), "cfg:buffParty", "Buff party (tap a member, then tap his buffs)", bool(brain.cfg.get("buffParty", false)), false, true)
		top += 32.0
		if p382_msg != "" and Time.get_ticks_msec() < p382_until:
			_add({"k": "text", "p": Vector2(rx + 10.0, top + 12.0), "s": p382_msg, "sz": 11.0, "w": 600, "c": BAD_O})
			top += 18.0
	_gu_r = Rect2(rx + 6.0, top, rw - 12.0, vh - top - 6.0)
	_use = _use_list()
	_content_h = vh

func _acq_list() -> Array:
	var out: Array = []
	match tab:
		"attack":
			out.append({"gid": str(BrainScript.NA_GID), "icon": NA_ICON_O, "name": "Normal Attack", "kind": "na"})
			for s2 in _sorted(brain.learned("attack")):
				out.append({"gid": str(s2.gid), "icon": str(s2.icon), "name": str(s2.name), "kind": "atk", "w": s2.get("w", [])})
			for s2 in _sorted(brain.learned("buffs")):
				out.append({"gid": str(s2.gid), "icon": str(s2.icon), "name": str(s2.name), "kind": "buf", "w": s2.get("w", [])})
		"buff":
			for s2 in _sorted(brain.learned("buffs")):
				out.append({"gid": str(s2.gid), "icon": str(s2.icon), "name": str(s2.name), "kind": "buf", "w": s2.get("w", [])})
		"party":
			var members: Array = brain.buf_party_list()
			if _mem < 0 or _mem >= members.size():
				_mem = 0 if not members.is_empty() else -1
			for i in members.size():
				var m = members[i]
				if m is Dictionary:
					out.append({"gid": "", "icon": "", "name": str(m.get("name", "")), "kind": "member", "mi": i, 
						"n": _rules_for(BrainScript.id_str(m.get("charId"))).size()})
	return out

func _sorted(list: Array) -> Array:
	var l: = list.duplicate()
	l.sort_custom( func(a, b): return str(a.get("gid", "")) < str(b.get("gid", "")))
	return l

func _use_list() -> Array:
	var out: Array = []
	match tab:
		"attack":
			var rot: Array = brain.attack_skills()
			for i in 12:
				out.append(_ucell("rot", i, rot[i] if i < rot.size() else null))
			var pre: Array = BrainScript.buff_split(brain.cfg.buffs).pre
			for i in 6:
				out.append(_ucell("pre", i, pre[i] if i < pre.size() else null))
		"buff":
			var post: Array = BrainScript.buff_split(brain.cfg.buffs).post
			for i in 6:
				out.append(_ucell("post", i, post[i] if i < post.size() else null))
		"party":
			var have: = {}
			for g in _member_gids():
				have[str(g)] = true
			for s2 in _sorted(_party_buffs()):
				var c: = _ucell("mem", out.size(), {"t": "skill", "id": str(s2.gid)})
				c.on = have.has(str(s2.gid))
				out.append(c)
	return out

func _ucell(region: String, i: int, it) -> Dictionary:
	var c: = {"region": region, "i": i, "gid": null, "tex": null, "label": ""}
	if it is Dictionary:
		if str(it.get("t", "")) == "auto":
			c.gid = str(BrainScript.NA_GID)
			c.tex = _icon(NA_ICON_O)
			c.label = "Normal Attack"
		else:
			c.gid = str(it.id)
			c.tex = _icon(BrainScript.skill_icon(it.id))
			c.label = BrainScript.skill_name(it.id)
	return c

func _member_row(x: float, y: float, w: float) -> float:
	var members: Array = brain.buf_party_list()
	if members.is_empty():
		_add({"k": "text", "p": Vector2(x, y + 14.0), "s": "Not in a party.", "sz": 10.5, "w": 400, "c": DIM_O})
		_cbrow(Rect2(x + w - 120.0, y, 120.0, 22.0), "cfg:buffParty", "Buff party", bool(brain.cfg.get("buffParty", false)), false, true)
		return y + 24.0
	if _mem < 0 or _mem >= members.size():
		_mem = 0
	var cx: = x
	var cy: = y
	for i in members.size():
		var m = members[i]
		if not (m is Dictionary):
			continue
		var nm: = str(m.get("name", ""))
		var bw: = clampf(UiTheme.text_w(nm, 10.5 * k, 700) / k + 18.0, 56.0, w)
		if cx > x and cx + bw > x + w:
			cx = x
			cy += 26.0
		var n: = _rules_for(BrainScript.id_str(m.get("charId"))).size()
		_add({"k": "subtab", "r": Rect2(cx, cy, bw, 22.0), "id": "mem:%d" % i, "label": nm + ((" (%d)" % n) if n > 0 else ""), "on": i == _mem, "small": true})
		cx += bw + 4.0
	return cy + 26.0

func _member_gids() -> Array:
	var members: Array = brain.buf_party_list()
	if _mem < 0 or _mem >= members.size() or not (members[_mem] is Dictionary):
		return []
	var out: Array = []
	for r in _rules_for(BrainScript.id_str(members[_mem].get("charId"))):
		out.append(str(r.get("g", "")))
	return out

func _rules_for(cid: String) -> Array:
	var out: Array = []
	for r in brain._buf_rules():
		if r is Dictionary and str(r.get("t", "")) == "member" and BrainScript.id_str(r.get("id")) == cid:
			out.append(r)
	return out

func _party_buffs() -> Array:
	var out: Array = []
	for s2 in brain.learned("buffs"):
		var d: Dictionary = brain.sk(s2.gid)
		if d.is_empty() or str(d.get("t", "")) != "ally":
			continue
		out.append(s2)
	return out

func _wset_row_o(x: float, y: float, w: float, ref: String) -> float:
	var s = brain.lo_set_ref(ref)
	var half: = (w - 6.0) * 0.5
	for j in 2:
		var which: = "weapon" if j == 0 else "shield"
		var bx: = x + j * (half + 6.0)
		var r: = Rect2(bx, y, 40.0, 40.0)
		var uid = s.get(which) if s is Dictionary else null
		var locked: bool = j == 1 and s is Dictionary and s.get("weapon") != null and brain.lo_weapon_type(s.weapon) in BrainScript.TWO_HANDED
		var en = brain.lo_by_uid.get(str(uid)) if uid != null else null
		var name: = "Weapon" if j == 0 else "Shield"
		var tex: Texture2D = null
		if en != null:
			tex = _item_tex(en.stack.itemId)
			var d: = Db.def(str(en.stack.itemId))
			var pl: = int(en.stack.get("plus", 0)) if en.stack.get("plus") != null else 0
			name = str(d.get("name", en.stack.itemId)) + ((" +%d" % pl) if pl > 0 else "")
		elif uid != null:
			name = "Not in the bag"
		if locked:
			name = "Two-handed"
		_add({"k": "lslot", "r": r, "id": "" if locked else "lo:%s:%s" % [ref, which], "which": which, "tex": tex, "locked": locked})
		_add({"k": "text", "p": Vector2(r.end.x + 6.0, y + 17.0), "s": _fit_o(name, 10.0, half - 50.0), "sz": 10.0, "w": 600, "c": TXT_O if en != null else DIM_O})
		if uid != null and not locked:
			_add({"k": "obtn", "r": Rect2(r.end.x + 6.0, y + 22.0, 46.0, 17.0), "id": "lox:%s:%s" % [ref, which], "label": "Clear"})
	return y + 44.0

func _fit_o(t: String, size: float, w: float) -> String:
	if UiTheme.text_w(t, size * k, 600) / k <= w:
		return t
	while t.length() > 1 and UiTheme.text_w(t + "…", size * k, 600) / k > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"


func _cols(w: float) -> int:
	return maxi(1, int(floor((w + CGAP) / (CELL + CGAP))))

func _ga_pitch() -> float:
	return CELL + CGAP

func _gu_pitch() -> float:
	return CELL + 14.0

func _ga_max() -> float:
	if tab == "party":
		return maxf(0.0, _acq.size() * 38.0 - _ga_r.size.y)
	var rows: = int(ceil(_acq.size() / float(_cols(_ga_r.size.x))))
	return maxf(0.0, rows * _ga_pitch() - _ga_r.size.y)

func _gu_max() -> float:
	var rows: = int(ceil(_use.size() / float(_cols(_gu_r.size.x))))
	return maxf(0.0, rows * _gu_pitch() - _gu_r.size.y)

func _ga_cell(i: int) -> Rect2:
	if tab == "party":
		return Rect2(2.0, i * 38.0 - _sa, _ga_r.size.x - 6.0, 34.0)
	var n: = _cols(_ga_r.size.x)
	var x0: = (_ga_r.size.x - (n * (CELL + CGAP) - CGAP)) * 0.5
	return Rect2(x0 + (i % n) * (CELL + CGAP), (i / n) * _ga_pitch() - _sa, CELL, CELL)

func _gu_cell(i: int) -> Rect2:
	var n: = _cols(_gu_r.size.x)
	var x0: = (_gu_r.size.x - (n * (CELL + CGAP) - CGAP)) * 0.5
	return Rect2(x0 + (i % n) * (CELL + CGAP), (i / n) * _gu_pitch() - _su, CELL, CELL)

func _ga_at(cp: Vector2) -> int:
	var p: = cp - _ga_r.position
	for i in _acq.size():
		if _ga_cell(i).has_point(p):
			return i
	return -1

func _gu_at(cp: Vector2) -> int:
	var p: = cp - _gu_r.position
	for i in _use.size():
		var r: = _gu_cell(i)
		if Rect2(r.position, Vector2(r.size.x, r.size.y + 12.0)).has_point(p):
			return i
	return -1

func _cell_bg(ci: CanvasItem, r: Rect2) -> void :
	var cell: = OSk.tex("common/p55_slot_cell")
	if cell != null:
		ci.draw_texture_rect(cell, r, false)
	elif not OSk.lattice_cell(ci, r, 0, 0):
		ci.draw_rect(r, Color(0.05, 0.05, 0.06))

func _draw_ga() -> void :
	var ci: = _ga
	var used: = {}
	for c in _use:
		if c.gid != null:
			used[str(c.gid)] = true
	if tab == "party":
		_draw_members(ci)
		return
	for i in _acq.size():
		var r: = _ga_cell(i)
		if r.end.y < -2.0 or r.position.y > _ga_r.size.y + 2.0:
			continue
		var rr: = Rect2(r.position * k, r.size * k)
		_cell_bg(ci, rr)
		var a: Dictionary = _acq[i]
		var tex: = _icon(str(a.icon))
		var dim: = not _fits(a)
		if tex != null:
			ci.draw_texture_rect(tex, rr.grow(-2.0 * k), false, Color(1, 1, 1, 0.45 if dim else 1.0))
		if used.has(str(a.gid)):
			ci.draw_rect(rr.grow(-1.0 * k), Color(1, 1, 1, 0.85), false, maxf(1.0, 1.2 * k))
		if _down == "ag:%d" % i:
			ci.draw_rect(rr, Color(1, 1, 1, 0.18))
	_scrollbar(ci, _ga_r.size, _sa, _ga_max())

func _draw_gu() -> void :
	var ci: = _gu
	var region: = ""
	for i in _use.size():
		var c: Dictionary = _use[i]
		var r: = _gu_cell(i)
		if r.end.y + 14.0 < -2.0 or r.position.y > _gu_r.size.y + 2.0:
			continue
		var rr: = Rect2(r.position * k, r.size * k)
		_cell_bg(ci, rr)
		if c.tex != null:
			ci.draw_texture_rect(c.tex, rr.grow(-2.0 * k), false, Color(1, 1, 1, 0.4) if str(c.region) == "mem" and not bool(c.get("on", false)) else Color.WHITE)
			if str(c.region) == "mem" and bool(c.get("on", false)):
				ci.draw_rect(rr.grow(-1.0 * k), Color(1, 1, 1, 0.95), false, maxf(1.5, 2.0 * k))
		elif str(c.region) in ["pre", "post"]:
			UiTheme.text(ci, Vector2(rr.position.x, UiTheme.baseline(rr.position.y, rr.size.y, 8.5 * k)), "buff", 8.5 * k, Color(1, 1, 1, 0.22), 600, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
		if _down == "ug:%d" % i:
			ci.draw_rect(rr, Color(1, 1, 1, 0.18))
		if not _gdrag.is_empty() and int(_gdrag.get("hover", -1)) == i:
			ci.draw_rect(rr, Color(1, 1, 1, 0.9), false, maxf(1.0, 1.5 * k))
		if str(c.label) != "":

			UiTheme.text(ci, Vector2(rr.position.x, rr.end.y + 10.0 * k), _fit_o(str(c.label), 8.0, CELL - 2.0), 8.0 * k, TXT_O, 600, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
		if str(c.region) != region:
			region = str(c.region)
	_scrollbar(ci, _gu_r.size, _su, _gu_max())

func _scrollbar(ci: CanvasItem, size_css: Vector2, s: float, mx: float) -> void :
	if mx <= 0.5:
		return
	var vh: = size_css.y
	var sh: = maxf(16.0, vh * vh / (vh + mx))
	var sy: = (vh - sh) * (s / mx)
	ci.draw_rect(Rect2((size_css.x - 3.0) * k, sy * k, 2.5 * k, sh * k), Color(1, 1, 1, 0.35))

func _fits(a: Dictionary) -> bool:
	if not a.has("w") or (a.w as Array).is_empty():
		return true
	var set = brain.lo_set_ref("buff" if tab == "buff" else "attack")
	var wt = brain.lo_weapon_type(set.get("weapon")) if set is Dictionary and set.get("weapon") != null else null
	return wt == null or wt in a.w


func _rot() -> Array:
	return (brain.attack_skills() as Array).duplicate(true)

func _write_rot(rot: Array) -> void :
	var weapons: Array = (brain.cfg.attack as Array).filter( func(x): return str(x.t) == "weapon")
	brain.set_list("attack", (weapons + rot).slice(0, 12))

func _entry(gid: String) -> Dictionary:
	return {"t": "auto"} if gid == str(BrainScript.NA_GID) else {"t": "skill", "id": gid}


func _place(a: Dictionary, j_cell: int) -> void :
	var gid: = str(a.gid)
	match tab:
		"attack", "buff":
			var region: = "rot" if str(a.kind) in ["atk", "na"] else ("post" if tab == "buff" else "pre")
			var lst: Array
			var cap: int
			var sp: Dictionary = BrainScript.buff_split(brain.cfg.buffs)
			if region == "rot":
				lst = _rot()
				cap = 12
			else:
				lst = (sp[region] as Array).duplicate(true)
				cap = 6
			for e in lst:
				if e is Dictionary and (str(e.get("id", "")) == gid or (gid == str(BrainScript.NA_GID) and str(e.get("t", "")) == "auto")):
					_toast_o("Already in the list")
					return
			var j: = -1
			if j_cell >= 0 and j_cell < _use.size() and str(_use[j_cell].region) == region:
				j = int(_use[j_cell].i)
			if j >= 0 and j < lst.size():
				lst[j] = _entry(gid)
			elif lst.size() < cap:
				lst.append(_entry(gid))
			else:
				_toast_o("The list is full")
				return
			if region == "rot":
				_write_rot(lst)
			elif region == "pre":
				brain.buff_write(lst, sp.post)
			else:
				brain.buff_write(sp.pre, lst)
		"party":
			_toggle_party_buff(gid, true)
	_rebuild()

func _remove(ci: int) -> void :
	var c: Dictionary = _use[ci]
	if c.gid == null:
		return
	var i: = int(c.i)
	match str(c.region):
		"rot":
			var lst: = _rot()
			if i < lst.size():
				lst.remove_at(i)
				_write_rot(lst)
		"pre", "post":
			var sp: Dictionary = BrainScript.buff_split(brain.cfg.buffs)
			var l2: Array = (sp[c.region] as Array).duplicate(true)
			if i < l2.size():
				l2.remove_at(i)
				brain.buff_write(l2 if c.region == "pre" else sp.pre, sp.post if c.region == "pre" else l2)
		"mem":
			_toggle_party_buff(str(c.gid), false)
	_rebuild()

func _reorder(from_cell: int, to_cell: int) -> void :
	var a: Dictionary = _use[from_cell]
	var b: Dictionary = _use[to_cell]
	if str(a.region) != str(b.region) or str(a.region) == "mem" or a.gid == null:
		return
	var reg: = str(a.region)
	var lst: Array
	var sp: Dictionary = BrainScript.buff_split(brain.cfg.buffs)
	lst = _rot() if reg == "rot" else (sp[reg] as Array).duplicate(true)
	var i: = int(a.i)
	var j: = mini(int(b.i), lst.size() - 1)
	if i >= lst.size() or i == j:
		return
	var e = lst[i]
	lst.remove_at(i)
	lst.insert(j, e)
	if reg == "rot":
		_write_rot(lst)
	elif reg == "pre":
		brain.buff_write(lst, sp.post)
	else:
		brain.buff_write(sp.pre, lst)
	_rebuild()

func _toggle_party_buff(gid: String, add: bool) -> void :
	var members: Array = brain.buf_party_list()
	if _mem < 0 or _mem >= members.size() or not (members[_mem] is Dictionary):
		_toast_o("Select a party member first")
		return
	var m: Dictionary = members[_mem]
	var cid: = BrainScript.id_str(m.get("charId"))
	var rules: Array = brain._buf_rules()
	for i in range(rules.size() - 1, -1, -1):
		var r = rules[i]
		if r is Dictionary and str(r.get("t", "")) == "member" and BrainScript.id_str(r.get("id")) == cid and str(r.get("g", "")) == gid:
			if not add:
				brain.buf_del(i)
			return
	if not add:
		return
	if rules.size() >= BrainScript.BUF_MAX_RULES:
		brain.p382_prune_stale_members()
		rules = brain._buf_rules()
	if rules.size() >= BrainScript.BUF_MAX_RULES:
		p382_msg = "Party buff list is full (%d of %d) - untick a buff first." % [rules.size(), BrainScript.BUF_MAX_RULES]
		p382_until = Time.get_ticks_msec() + 6000
		_rebuild()
		return
	if brain.buf_add("party", gid):
		brain.buf_set_target(brain._buf_rules().size() - 1, "member", m.get("charId"), m.get("name"))

func _toast_o(msg: String) -> void :
	if root != null and root.has_method("toast"):
		root.toast(msg)


func _open_item_pick(ref: String, which: String) -> void :
	var rows: Array = []
	for uid in brain.lo_by_uid:
		var en: Dictionary = brain.lo_by_uid[uid]
		var d: = Db.def(str(en.stack.itemId))
		if str(d.get("type", "")) != which:
			continue
		var pl: = int(en.stack.get("plus", 0)) if en.stack.get("plus") != null else 0
		rows.append({"id": "uid:" + str(uid), "label": str(d.get("name", en.stack.itemId)) + ((" +%d" % pl) if pl > 0 else ""), "tex": _item_tex(en.stack.itemId), 
			"right": "Equipped" if str(en.ref.c) == "equip" else "Bag %d" % (int(en.ref.i) + 1)})
	_open_pick({"type": "item", "ref": ref, "which": which, "title": "Choose the %s (bag)" % which, "rows": rows, 
		"clear": brain.lo_set_ref(ref) is Dictionary and brain.lo_set_ref(ref).get(which) != null, "empty": "No %s in the bag" % which})

func _open_pill_pick(group: String) -> void :
	var rows: = _bag_groups( func(d, _id): return str(d.get("cooldownGroup", "")) == group and d.get("cure") != null)
	var kind: = "pill" if group == "pill" else "pillPur"
	var cur = brain.ap.get(kind, {}) if brain.ap.get(kind) is Dictionary else {}
	_open_pick({"type": "ap", "kind": kind, "title": "Choose the %s" % ("Universal Pill" if group == "pill" else "Purification Pill"), "rows": rows, 
		"clear": cur.get("itemDefId") != null, "empty": "No such pill in your bag"})

func _pick_act(id: String) -> void :
	var p: = _pick
	match str(p.get("type", "")):
		"item":
			_pick = {}
			if id == "clear":
				brain.lo_unbind(str(p.ref), str(p.which))
			elif id.begins_with("uid:"):
				brain.lo_bind(str(p.ref), str(p.which), id.substr(4))
			_rebuild()
		_:
			super._pick_act(id)


func _hit(pos: Vector2) -> Dictionary:
	var p: = (pos - _win.position) / k
	if p409_close_tap().has_point(p):
		return {"kind": "close", "id": "close"}
	if p.x < 0.0 or p.y < 0.0 or p.x > _w or p.y > _h:
		return {"kind": "out"}
	if p.y >= TOP_H and p.y < TOP_H + TABS_H:
		var tw: = (_w - PADX * 2.0) / TABS_O.size()
		var i: = clampi(int((p.x - PADX) / tw), 0, TABS_O.size() - 1)
		return {"kind": "tab", "id": "tab:" + str(TABS_O[i][0])}
	if p.y >= _h - FOOT_H:
		if _btn_rect().grow(4.0).has_point(p):
			return {"kind": "btn", "id": "startstop"}
		if _save_rect().grow(4.0).has_point(p):
			return {"kind": "btn", "id": "save"}
		return {"kind": "foot"}
	var key: = "pick" if not _pick.is_empty() else tab
	var cp: = Vector2(p.x - PADX, p.y - _content_y() + float(_scroll.get(key, 0.0)))
	if _skill_tab():
		if _ga_r.has_point(cp):
			var ai: = _ga_at(cp)
			return {"kind": "agrid", "id": "ag:%d" % ai if ai >= 0 else "agrid", "idx": ai, "cp": cp}
		if _gu_r.has_point(cp):
			var ui: = _gu_at(cp)
			return {"kind": "ugrid", "id": "ug:%d" % ui if ui >= 0 else "ugrid", "idx": ui, "cp": cp}
	for i in range(_items.size() - 1, -1, -1):
		var w: Dictionary = _items[i]
		if not w.has("id") or str(w.id) == "":
			continue
		var r: Rect2 = w.r
		var g: = r.grow(6.0) if w.k == "slider" else r
		if g.has_point(cp):
			return {"kind": str(w.k), "id": str(w.id), "w": w, "cp": cp}
	return {"kind": "content"}

func _btn_rect() -> Rect2:
	return Rect2(_w - PADX - 96.0, _h - FOOT_H + 14.0, 96.0, 30.0)

func _save_rect() -> Rect2:
	return Rect2(_w - PADX - 96.0 - 8.0 - 96.0, _h - FOOT_H + 14.0, 96.0, 30.0)

func _panel_input(ev: InputEvent) -> void :
	if ev is InputEventScreenTouch and ev.pressed:
		_t0 = float(Time.get_ticks_msec())
	super._panel_input(ev)

func _move(pos: Vector2) -> void :
	var p: = _press
	if p.is_empty():
		return
	var hk: = str(p.hit.get("kind", ""))
	if hk != "agrid" and hk != "ugrid":
		super._move(pos)
		return
	var d: Vector2 = pos - p.pos
	match str(p.mode):
		"drag":
			_gdrag.pos = pos
			var cp: = (pos - _win.position) / k - Vector2(PADX, _content_y())
			_gdrag.hover = _gu_at(cp) if _gu_r.has_point(cp) else -1
			_ghost_c.queue_redraw()
			_gu.queue_redraw()
			return
		"gscroll":
			if hk == "agrid":
				_sa = clampf(float(p.s0) - d.y / k, 0.0, _ga_max())
				_ga.queue_redraw()
			else:
				_su = clampf(float(p.s0) - d.y / k, 0.0, _gu_max())
				_gu.queue_redraw()
			return
	if d.length() <= 10.0 * k:
		return
	var idx: = int(p.hit.get("idx", -1))
	var held: = float(Time.get_ticks_msec()) - _t0 >= LONG_DRAG_MS and tab != "party"
	if held and idx >= 0 and (hk == "agrid" or _use[idx].gid != null):
		p.mode = "drag"
		var tex: Texture2D = _icon(str(_acq[idx].icon)) if hk == "agrid" else _use[idx].tex
		_gdrag = {"from": "a" if hk == "agrid" else "u", "idx": idx, "pos": pos, "tex": tex, "hover": -1}
	else:
		p.mode = "gscroll"
		p.s0 = _sa if hk == "agrid" else _su
	_down = ""
	_ga.queue_redraw()
	_gu.queue_redraw()

func _release(pos: Vector2) -> void :
	var p: = _press
	if not p.is_empty() and str(p.mode) == "drag":
		_press = {}
		_down = ""
		var g: = _gdrag
		_gdrag = {}
		_ghost_c.queue_redraw()
		var cp: = (pos - _win.position) / k - Vector2(PADX, _content_y())
		var to: = _gu_at(cp) if _gu_r.has_point(cp) else -1
		if str(g.from) == "a":
			if to >= 0 or _gu_r.has_point(cp):
				_place(_acq[int(g.idx)], to)
		elif to >= 0:
			_reorder(int(g.idx), to)
		_gu.queue_redraw()
		return
	if not p.is_empty() and str(p.mode) == "gscroll":
		_press = {}
		_down = ""
		_ga.queue_redraw()
		_gu.queue_redraw()
		return
	super._release(pos)
	_ga.queue_redraw()
	_gu.queue_redraw()

func _tap(h: Dictionary) -> void :
	var id: = str(h.id)
	var parts: = id.split(":")
	match parts[0]:
		"save":
			brain.flush_saves()
			if brain.has_method("lo_save"):
				brain.lo_save()
			_toast_o("Macro saved")
			return
		"ag":
			if tab == "party":
				_mem = int(_acq[int(parts[1])].mi)
				_su = 0.0
				_rebuild()
				return
			_place(_acq[int(parts[1])], -1)
			return
		"ug":
			if tab == "party":
				var pc: Dictionary = _use[int(parts[1])]
				_toggle_party_buff(str(pc.gid), not bool(pc.get("on", false)))
				_rebuild()
				return
			_remove(int(parts[1]))
			return
		"range":
			brain.set_config({"radiusU": int(parts[1]), "noLimit": false})
			return
		"lo":
			_open_item_pick(parts[1], parts[2])
			return
		"lox":
			brain.lo_unbind(parts[1], parts[2])
			_rebuild()
			return
		"mem":
			_mem = int(parts[1])
			_su = 0.0
			_rebuild()
			return
		"apsub":
			_ap_sub = parts[1]
			_rebuild()
			return
		"pillslot":
			_open_pill_pick(parts[1])
			return
		"arr":
			var sid: = parts[1] + ":" + parts[2]
			var step: = float(parts[3])
			var cur: = _slider_val(sid)
			var lo: = 10.0
			var hi: = 150.0 if sid == "cfg:radiusU" else 90.0
			_commit_slider(sid, int(clampf(cur + step, lo, hi)))
			_rebuild()
			return
	super._tap(h)

func _slider_val(sid: String) -> float:
	var parts: = sid.split(":")
	match parts[0]:
		"cfg": return float(brain.cfg.get(parts[1], 0))
		"appct": return float(brain.ap[parts[1]].get("thresholdPct", 50))
		"apvig": return float(brain.ap.vigor.get(parts[1], 30))
	return 0.0


func _draw_panel() -> void :
	var ci: = panel
	var sc: = k * 0.5
	if not OSk.frame9(ci, Rect2(Vector2.ZERO, panel.size), "frame/mframe_wnd_", sc, "common/com_bg_tile_b"):
		ci.draw_rect(Rect2(Vector2.ZERO, panel.size), Color(0.03, 0.035, 0.045, 0.97))
	OSk.tile(ci, Rect2(PADX * k, 7.0 * k, (_w - PADX * 2.0) * k, 20.0 * k), OSk.tex("common/com_bg_tile_d"), sc)
	UiTheme.text(ci, Vector2(0, UiTheme.baseline(5.0 * k, 24.0 * k, 12.5 * k)), "Macro Options", 12.5 * k, TXT_O, 700, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, true)
	OSk.art_button(ci, Rect2((_w - 28.0) * k, 8.0 * k, 17.0 * k, 17.0 * k), "common/com_windowclose", _down == "close")
	if OSk.p409_debug:
		var p409_r: = p409_close_tap()
		OSk.dash_rect(ci, Rect2(p409_r.position * k, p409_r.size * k), k)
	var tw: = (_w - PADX * 2.0) / TABS_O.size()
	for i in TABS_O.size():
		var on: bool = TABS_O[i][0] == tab
		var r: = Rect2((PADX + i * tw + 1.0) * k, TOP_H * k, (tw - 2.0) * k, TABS_H * k)
		var t: = OSk.tex("common/com_tab_on" if on else "common/com_tab_off")
		if t != null:
			ci.draw_texture_rect(t, r, false)
		UiTheme.text(ci, Vector2(r.position.x, UiTheme.baseline(r.position.y + 2.0 * k, r.size.y, 11.5 * k)), str(TABS_O[i][1]), 11.5 * k, 
			TXT_O if on else DIM_O, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)
	OSk.frame9(ci, Rect2((PADX - 4.0) * k, (_content_y() - 3.0) * k, (_w - PADX * 2.0 + 8.0) * k, (_view_h() + 6.0) * k), "frame/int_window_", sc, "", Color(0.02, 0.02, 0.025, 0.85))

	var run: bool = brain.running
	OSk.button(ci, Rect2(_btn_rect().position * k, _btn_rect().size * k), "Stop" if run else "Start", "press" if _down == "startstop" else "", 11.5 * k)
	OSk.button(ci, Rect2(_save_rect().position * k, _save_rect().size * k), "Save", "press" if _down == "save" else "", 11.5 * k)
	var st: String = brain.status
	var line: = ("Hunting %s" % brain.target_name) if st == "hunting" and brain.target_name != "" else str(STATUS_TEXT.get(st, st))
	if not run:
		line = "Stopped"
	var fy: = _h - FOOT_H + 14.0
	if run:
		ci.draw_circle(Vector2(PADX + 5.0, fy + 15.0) * k, 4.0 * k, RUN_GREEN)
	UiTheme.text(ci, Vector2((PADX + (14.0 if run else 0.0)) * k, UiTheme.baseline(fy * k, 30.0 * k, 11.5 * k)), _fit_o(line, 11.5, _save_rect().position.x - PADX - 20.0), 11.5 * k, TXT_O, 700)
	var key: = "pick" if not _pick.is_empty() else tab
	var vh: = _view_h()
	if not _skill_tab() and _content_h > vh + 1.0:
		var sh: = maxf(18.0, vh * vh / _content_h)
		var sy: = _content_y() + (vh - sh) * (float(_scroll.get(key, 0.0)) / maxf(1.0, _content_h - vh))
		_box(ci, Rect2(_w - PADX + 3.0, sy, 2.5, sh), 1.25, Color(1, 1, 1, 0.3))

func _draw_ghost_o() -> void :
	if _gdrag.is_empty() or _gdrag.get("tex") == null:
		return
	var c: Vector2 = _gdrag.pos - _win.position - Vector2(0, 24.0 * k)
	var s: = CELL * k
	_ghost_c.draw_texture_rect(_gdrag.tex, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, 0.85))
	_ghost_c.draw_rect(Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), Color(1, 1, 1, 0.9), false, maxf(1.0, k))

func _check(ci: CanvasItem, r: Rect2, on: bool, dis: bool) -> void :

	ci.draw_rect(r, Color(0.03, 0.03, 0.035))
	ci.draw_rect(r, Color(1, 1, 1, 0.18 if dis else 0.45), false, maxf(1.0, 0.8 * k))
	if on:
		var a: = r.position + Vector2(r.size.x * 0.18, r.size.y * 0.52)
		var b: = r.position + Vector2(r.size.x * 0.42, r.size.y * 0.78)
		var d: = r.position + Vector2(r.size.x * 0.86, r.size.y * 0.2)
		ci.draw_polyline(PackedVector2Array([a, b, d]), Color(CHECK_RED, 0.45 if dis else 1.0), maxf(1.5, 2.2 * k), true)

func _draw_slider(ci: CanvasItem, w: Dictionary, off: Vector2) -> void :

	var r: = Rect2(w.r.position + off, w.r.size)
	var dis: = bool(w.dis)
	var v: = float(_drag_val.v) if _drag_val.get("id", "") == str(w.id) else float(w.v)
	var t: = clampf((v - float(w.min)) / (float(w.max) - float(w.min)), 0.0, 1.0)
	var x0: = r.position.x + 6.0
	var x1: = r.end.x - 6.0
	var cy: = r.position.y + r.size.y * 0.5
	ci.draw_rect(Rect2(Vector2(x0, cy - 2.5) * k, Vector2(x1 - x0, 5.0) * k), Color(0.02, 0.02, 0.025))
	ci.draw_rect(Rect2(Vector2(x0, cy - 2.5) * k, Vector2(x1 - x0, 5.0) * k), Color(1, 1, 1, 0.22), false, maxf(1.0, 0.6 * k))
	var n: = 8
	for i in range(1, n):
		var nx: = lerpf(x0, x1, float(i) / n)
		ci.draw_line(Vector2(nx, cy - 1.0) * k, Vector2(nx, cy + 1.0) * k, Color(1, 1, 1, 0.25), maxf(1.0, 0.6 * k))
	var kx: = lerpf(x0, x1, t)
	var tr: = Rect2(Vector2(kx - 4.0, cy - 7.0) * k, Vector2(8.0, 14.0) * k)
	ci.draw_rect(tr, Color(0.38, 0.36, 0.32) if dis else Color(0.72, 0.68, 0.6))
	ci.draw_rect(tr, Color(0, 0, 0, 0.8), false, maxf(1.0, 0.7 * k))

func _draw_slot(ci: CanvasItem, w: Dictionary, off: Vector2) -> void :
	super._draw_slot(ci, w, off)

func _draw_body() -> void :
	var ci: = body
	var key: = "pick" if not _pick.is_empty() else tab
	var off: = Vector2(0, - float(_scroll.get(key, 0.0)))

	for w in _items:
		var r0: Rect2 = w.get("r", Rect2())
		var rr0: = Rect2((r0.position + off) * k, r0.size * k)
		match str(w.k):
			"rowbg":
				ci.draw_rect(rr0, ROW_BG)
				ci.draw_rect(rr0, ROW_LINE, false, maxf(1.0, 0.6 * k))
			"pframe":
				OSk.frame9(ci, rr0, "frame/int_window_", k * 0.5, "", Color(0.03, 0.03, 0.035, 0.85))
				OSk.tile(ci, Rect2(rr0.position + Vector2(4.0, 3.0) * k, Vector2(rr0.size.x - 8.0 * k, 17.0 * k)), OSk.tex("common/com_bg_tile_d"), k * 0.5)
				UiTheme.text(ci, Vector2(rr0.position.x, UiTheme.baseline(rr0.position.y + 3.0 * k, 17.0 * k, 10.5 * k)), str(w.title), 10.5 * k, TXT_O, 600, HORIZONTAL_ALIGNMENT_CENTER, rr0.size.x)
	super._draw_body()
	for w in _items:
		var r: Rect2 = w.get("r", Rect2())
		var rr: = Rect2((r.position + off) * k, r.size * k)
		match str(w.k):
			"cbrow":
				var dis: = bool(w.get("dis", false))
				var cbs: = 20.0 if bool(w.get("big", false)) else 15.0
				var lab: = str(w.label)
				var lfs: = 12.0 if bool(w.get("big", false)) else 10.5
				if bool(w.get("left", false)):
					var cr: = Rect2(Vector2(r.position.x, r.position.y + (r.size.y - cbs) * 0.5) + off, Vector2(cbs, cbs))
					_check(ci, Rect2(cr.position * k, cr.size * k), bool(w.on), dis)
					UiTheme.text(ci, Vector2((cr.end.x + 6.0) * k, UiTheme.baseline(rr.position.y, rr.size.y, 10.5 * k)), _fit_o(lab, 10.5, r.size.x - cbs - 8.0), 10.5 * k, OFF_O if dis else TXT_O, 600)
				else:
					var cr2: = Rect2(Vector2(r.end.x - cbs - 8.0, r.position.y + (r.size.y - cbs) * 0.5) + off, Vector2(cbs, cbs))
					_check(ci, Rect2(cr2.position * k, cr2.size * k), bool(w.on), dis)
					UiTheme.text(ci, Vector2(rr.position.x + 8.0 * k, UiTheme.baseline(rr.position.y, rr.size.y, lfs * k)), _fit_o(lab, lfs, r.size.x - cbs - 24.0), lfs * k, OFF_O if dis else TXT_O, 600)
				if _down == str(w.get("id", "")) and str(w.get("id", "")) != "":
					ci.draw_rect(rr, Color(1, 1, 1, 0.06))
			"vbox":
				ci.draw_rect(rr, Color(0.02, 0.02, 0.025))
				ci.draw_rect(rr, Color(1, 1, 1, 0.35), false, maxf(1.0, 0.7 * k))
				UiTheme.text(ci, Vector2(rr.position.x, UiTheme.baseline(rr.position.y, rr.size.y, 10.5 * k)), str(w.s), 10.5 * k, TXT_O, 700, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
			"arrow":
				var dis2: = bool(w.get("dis", false))
				ci.draw_rect(rr, Color(0.26, 0.24, 0.2) if not dis2 else Color(0.14, 0.14, 0.15))
				ci.draw_rect(rr, Color(0, 0, 0, 0.85), false, maxf(1.0, 0.7 * k))
				ci.draw_rect(rr.grow(-1.5 * k), Color(1, 1, 1, 0.18), false, maxf(1.0, 0.5 * k))
				var cx: = rr.get_center()
				var hs: = rr.size.x * 0.22
				var dir: = float(w.get("dir", 1))
				var pts: = PackedVector2Array([cx + Vector2( - hs * dir, - hs), cx + Vector2( - hs * dir, hs), cx + Vector2(hs * dir, 0)])
				ci.draw_colored_polygon(pts, Color(0.9, 0.88, 0.82) if not dis2 else Color(0.4, 0.4, 0.42))
				if _down == str(w.get("id", "")) and str(w.get("id", "")) != "":
					ci.draw_rect(rr, Color(1, 1, 1, 0.2))
			"subtab":
				var on: = bool(w.get("on", false))
				var t2: = OSk.tex("common/com_tab_on" if on else "common/com_tab_off")
				if t2 != null:
					ci.draw_texture_rect(t2, rr, false)
				else:
					ci.draw_rect(rr, Color(1, 1, 1, 0.12 if on else 0.05))
				var fs: = 10.0 if bool(w.get("small", false)) else 11.5
				UiTheme.text(ci, Vector2(rr.position.x, UiTheme.baseline(rr.position.y + 1.0 * k, rr.size.y, fs * k)), _fit_o(str(w.label), fs, r.size.x - 8.0), fs * k, TXT_O if on else DIM_O, 700, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
			"oslot", "lslot":
				var art: Texture2D = null
				if str(w.k) == "lslot":
					art = Db.art("res://assets/ui/equip/%s.png" % ("slot_weapon" if str(w.which) == "weapon" else "slot_shield"))
				if art != null:
					ci.draw_texture_rect(art, rr, false, Color(1, 1, 1, 0.45 if bool(w.get("locked", false)) else 1.0))
				else:
					_cell_bg(ci, rr)
				var tex = w.get("tex")
				if tex != null:
					ci.draw_texture_rect(tex, rr.grow(-3.0 * k), false, Color(1, 1, 1, 0.4 if bool(w.get("dis", false)) else 1.0))
				var q: = int(w.get("qty", -1))
				if q >= 0:
					UiTheme.text(ci, Vector2(rr.position.x + 3.0 * k, rr.position.y + 10.0 * k), str(q), 8.5 * k, TXT_O, 700)
				if _down == str(w.get("id", "")) and str(w.get("id", "")) != "":
					ci.draw_rect(rr, Color(1, 1, 1, 0.15))
			"obtn":
				OSk.button(ci, rr, str(w.label), "press" if _down == str(w.id) else "", 9.5 * k)
			"rbtn":
				var st: = "disable" if bool(w.get("dis", false)) else ("press" if bool(w.get("on", false)) or _down == str(w.id) else "")
				OSk.button(ci, rr, str(w.label), st, 11.5 * k)
				if bool(w.get("on", false)):
					ci.draw_rect(rr.grow(1.0 * k), Color(1, 1, 1, 0.95), false, maxf(1.5, 1.5 * k))


func _party_title() -> String:
	var members: Array = brain.buf_party_list()
	if _mem >= 0 and _mem < members.size() and members[_mem] is Dictionary:
		return "Buffs for %s" % str(members[_mem].get("name", ""))
	return "Buffs"

func _draw_members(ci: CanvasItem) -> void :
	if _acq.is_empty():
		UiTheme.text(ci, Vector2(6.0 * k, 20.0 * k), "Not in a party.", 11.0 * k, DIM_O, 600)
		return
	for i in _acq.size():
		var r: = _ga_cell(i)
		if r.end.y < -2.0 or r.position.y > _ga_r.size.y + 2.0:
			continue
		var rr: = Rect2(r.position * k, r.size * k)
		var sel: = int(_acq[i].mi) == _mem
		var t2: = OSk.tex("common/com_tab_on" if sel else "common/com_tab_off")
		if t2 != null:
			ci.draw_texture_rect(t2, rr, false)
		else:
			ci.draw_rect(rr, Color(1, 1, 1, 0.12 if sel else 0.05))
		var n: = int(_acq[i].n)
		UiTheme.text(ci, Vector2(rr.position.x + 8.0 * k, UiTheme.baseline(rr.position.y, rr.size.y, 11.5 * k)), _fit_o(str(_acq[i].name), 11.5, r.size.x - 64.0), 11.5 * k, TXT_O if sel else DIM_O, 700)
		if n > 0:
			UiTheme.text(ci, Vector2(rr.end.x - 48.0 * k, UiTheme.baseline(rr.position.y, rr.size.y, 11.0 * k)), "%d buff%s" % [n, "" if n == 1 else "s"], 10.0 * k, OK_O, 700, HORIZONTAL_ALIGNMENT_RIGHT, 40.0 * k)
	_scrollbar(ci, _ga_r.size, _sa, _ga_max())


var p382_msg: = ""
var p382_until: = 0






var p409_catch: Control = null

func p409_close_tap() -> Rect2:
	var xr: = Rect2(_w - 28.0, 8.0, 17.0, 17.0)
	return Rect2(_w - 34.0, 2.0, 32.0, 28.0).merge(OSk.close_tap(xr, 1.0))

func p409_global_tap() -> Rect2:
	var r: = p409_close_tap()
	return Rect2(get_global_rect().position + _win.position + r.position * k, r.size * k)

func p409_sync() -> void :
	if p409_catch == null:
		p409_catch = Control.new()
		p409_catch.name = "P409CloseTap"
		p409_catch.mouse_filter = Control.MOUSE_FILTER_STOP
		p409_catch.gui_input.connect(p409_catch_input)
		add_child(p409_catch)
	var r: = p409_close_tap()
	p409_catch.position = _win.position + r.position * k
	p409_catch.size = r.size * k

func p409_catch_input(ev: InputEvent) -> void :
	if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		var e2: InputEvent = ev.duplicate()
		e2.position += p409_catch.position - panel.position
		_panel_input(e2)
	else:
		_panel_input(ev)
	p409_catch.accept_event()
