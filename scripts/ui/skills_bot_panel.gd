extends Control


























const Data: = preload("res://scripts/ui/skills_data.gd")
const Db: = preload("res://scripts/ui/item_db.gd")
const BrainScript: = preload("res://scripts/macro.gd")

const MODE_H: = 36.0
const FOOT_H: = 52.0
const COL_PAD: = Vector2(10.0, 6.0)
const TILE_MIN: = 48.0
const TILE_H: = 42.0
const GAP: = 5.0
const LSLOT_H: = 44.0
const NA_ICON: = "act_attack"
const OK_GREEN: = Color("#9fd98a")
const BAD_RED: = Color("#ff8a6a")
const DANGER: = Color("#9c3a2b")
const DANGER_HI: = Color("#ff8d77")
const BLUE: = Color("#8fb8ff")
const BG: = Color(0.035, 0.038, 0.046, 0.99)
const CARD: = Color(0.075, 0.078, 0.088, 0.95)
const CARD_DN: = Color(0.2, 0.205, 0.22, 0.98)
const LINE_C: = Color(1, 1, 1, 0.2)
const LINE_HI: = Color(1, 1, 1, 0.38)

var host = null
var brain: Node = null
var k: = 2.0
var W: = 800.0
var H: = 300.0
var _cols: Array = []
var _col_nodes: Array = []
var _pick: = {}
var _pick_items: Array = []
var _pick_h: = 0.0
var _pick_s: = 0.0
var _pick_layer: Control
var _pick_body: Control
var _r: = {}
var _press: = {}
var _down: = ""
var _tex: = {}
var _sb: = {}
var _unit: = PackedVector2Array()
var _unit_uv: = PackedVector2Array()

func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	for i in 24:
		var a: = TAU * i / 24.0
		_unit.append(Vector2(cos(a), sin(a)))
		_unit_uv.append(Vector2(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
	for i in 3:
		var c: = Control.new()
		c.clip_contents = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(_draw_col.bind(i))
		add_child(c)
		_col_nodes.append(c)
	_pick_layer = Control.new()
	_pick_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pick_layer.draw.connect(_draw_pick_frame)
	_pick_layer.visible = false
	add_child(_pick_layer)
	_pick_body = Control.new()
	_pick_body.clip_contents = true
	_pick_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pick_body.draw.connect(_draw_pick_body)
	_pick_layer.add_child(_pick_body)
	gui_input.connect(_input_ev)

func bind(b: Node) -> void :
	if b == brain:
		return
	if brain != null and brain.changed.is_connected(_on_brain):
		brain.changed.disconnect(_on_brain)
	brain = b
	if brain != null:
		brain.changed.connect(_on_brain)


func place(rect_css: Rect2, kk: float) -> void :
	k = kk
	position = rect_css.position * k
	size = rect_css.size * k
	W = rect_css.size.x
	H = rect_css.size.y
	_rebuild()

func has_pick() -> bool:
	return not _pick.is_empty()

func close_pick() -> void :
	_pick = {}
	_rebuild()

func reset() -> void :
	_pick = {}
	_press = {}
	_down = ""

func _on_brain(what: String) -> void :
	if not is_visible_in_tree():
		return
	if what == "status":
		queue_redraw()
		return
	if what == "party" and ( not _pick.is_empty() or brain.bot_mode() != "buffer"):
		return
	_rebuild()


func _cfg():
	return brain.lo_cfg if brain != null else null

func _layout() -> void :
	_r.mode = Rect2(0, 0, W, 0)
	_r.foot = Rect2(0, H, W, 0)
	_r.erase("big")
	_r.erase("status")
	_r.erase("mode_btns")
	var y0: = 0.0
	var ch: = H
	var a: = W * 0.5
	var rects: Array = [[Rect2(0, y0, a, ch), "atk"], [Rect2(a, y0, W - a, ch), "buf"]]
	var keep: = {}
	for c in _cols:
		keep[c.name] = c.s
	_cols.clear()
	for rr in rects:
		_cols.append({"r": rr[0], "name": rr[1], "items": [], "h": 0.0, "s": float(keep.get(rr[1], 0.0))})

	var pw: = minf(640.0, W - 20.0)
	_r.pick = Rect2((W - pw) * 0.5, 10.0, pw, H - 20.0)

func _rebuild() -> void :
	if brain == null or W <= 0.0:
		return
	_layout()
	if _cfg() is Dictionary:
		for i in _cols.size():
			var c: Dictionary = _cols[i]
			var items: Array = []
			var cw: float = c.r.size.x - COL_PAD.x * 2.0
			var y: = COL_PAD.y
			match str(c.name):
				"atk": y = _build_atk(items, cw, y)
				"buf": y = _build_buf(items, cw, y)
				"sup": y = _build_sup(items, cw, y)
				"bsup": y = _build_bsup(items, cw, y)
				"bpar": y = _build_bpar(items, cw, y)
			c.items = items
			c.h = y + 8.0
			c.s = clampf(float(c.s), 0.0, maxf(0.0, float(c.h) - c.r.size.y))
	for i in _col_nodes.size():
		var n: Control = _col_nodes[i]
		n.visible = i < _cols.size() and _cfg() is Dictionary
		if n.visible:
			n.position = (_cols[i].r as Rect2).position * k
			n.size = (_cols[i].r as Rect2).size * k
			n.queue_redraw()
	if not _pick.is_empty():
		_build_pick()
	_pick_layer.visible = not _pick.is_empty()
	_pick_layer.position = Vector2.ZERO
	_pick_layer.size = size
	queue_redraw()
	_pick_layer.queue_redraw()
	_pick_body.queue_redraw()

func _wrap(s: String, sz: float, w: float, weight: = 400) -> Array:
	var out: Array = []
	var line: = ""
	for word in s.split(" "):
		var t: = word if line == "" else line + " " + word
		if line != "" and _tw(t, sz, weight) > w:
			out.append(line)
			line = word
		else:
			line = t
	if line != "":
		out.append(line)
	return out

func _tw(s: String, sz: float, weight: = 400, ls: = 0.0) -> float:
	return UiTheme.text_w(s, sz * k, weight) / k + ls * s.length()

func _fit(s: String, sz: float, w: float, weight: = 400) -> String:
	if _tw(s, sz, weight) <= w:
		return s
	var t: = s
	while t.length() > 1 and _tw(t + "…", sz, weight) > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"


func _colh(items: Array, cw: float, y: float, s: String) -> float:
	items.append({"k": "colh", "p": Vector2(COL_PAD.x, y + 4.0 + 12.5 * 0.85), "s": s.to_upper(), "w": cw})
	return y + 4.0 + 14.0 + 2.0

func _h(items: Array, cw: float, y: float, s: String, small: = "", add_id: = "", add_dis: = false) -> float:
	y += 8.0
	var h: = {"k": "h", "p": Vector2(COL_PAD.x, y + 10.5 * 0.8), "s": s.to_upper(), "small": small, "w": cw}
	items.append(h)
	if add_id != "":
		var aw: = _tw("+ ADD", 10.0, 700, 0.8) + 18.0
		items.append({"k": "add", "r": Rect2(COL_PAD.x + cw - aw, y - 6.0, aw, 22.0), "id": add_id, "dis": add_dis})
		h.w = cw - aw - 6.0
	h.s = _fit_ls(str(h.s), 10.5, float(h.w), 700, 1.7)
	return y + 10.5 + 5.0

func _fit_ls(s: String, sz: float, w: float, weight: int, ls: float) -> String:
	if _tw(s, sz, weight, ls) <= w:
		return s
	var t: = s
	while t.length() > 1 and _tw(t + "…", sz, weight, ls) > w:
		t = t.substr(0, t.length() - 1)
	return t + "…"

func _hint(items: Array, cw: float, y: float, s: String, sz: = 11.0) -> float:
	var lines: = _wrap(s, sz, cw)
	for i in lines.size():
		items.append({"k": "text", "p": Vector2(COL_PAD.x, y + 4.0 + i * sz * 1.3 + sz * 0.9), "s": lines[i], "sz": sz, "c": UiTheme.TEXT_OFF, "w": 400})
	return y + 4.0 + lines.size() * sz * 1.3 + 2.0


func _loadout(items: Array, cw: float, y: float, ref: String) -> float:
	var s = brain.lo_set_ref(ref)
	var st: = _state(s)
	var sw: = _tw(str(st[0]), 11.0, 600)
	var h: Dictionary = items.back()
	if str(h.get("k", "")) == "h":
		h.w = cw - sw - 8.0
		h.s = _fit_ls(str(h.s), 10.5, float(h.w), 700, 1.7)
		items.append({"k": "text", "p": Vector2(COL_PAD.x + cw - sw, (h.p as Vector2).y), "s": st[0], "sz": 11.0, "c": st[1], "w": 600})
	var w: = minf(cw, 260.0)
	for which in ["weapon", "shield"]:
		var r: = Rect2(COL_PAD.x, y, w, LSLOT_H)
		items.append_array(_lslot(r, s, which, ref))
		y += LSLOT_H + 6.0
	return y - 6.0


func _lslot(r: Rect2, s, which: String, ref: String) -> Array:
	var uid = s.get(which) if s is Dictionary else null
	var id: = "lo-pick:%s:%s" % [ref, which]
	if which == "shield" and s is Dictionary and s.get("weapon") != null and brain.lo_weapon_type(s.weapon) in BrainScript.TWO_HANDED:
		return [{"k": "lslot", "r": r, "st": "lock", "t1": "Shield", "t2": "Two-handed weapon"}]
	if uid == null:
		return [{"k": "lslot", "r": r, "id": id, "st": "empty", "t1": "Weapon" if which == "weapon" else "Shield"}]
	var en = brain.lo_by_uid.get(str(uid))
	if en == null:
		return [{"k": "lslot", "r": r, "id": id, "st": "miss", "t1": "Missing", "t2": "Tap to rebind"}]
	var v: = Db.view(en.ref, en.stack, _me())
	var where: = "Equipped" if str(en.ref.c) == "equip" else "Bag %d" % (int(en.ref.i) + 1)
	var u: = str(uid)
	return [{"k": "lslot", "r": r, "id": id, "st": "item", "tex": _item_tex(v.itemId), "plus": int(v.plus), "seal": v.seal, 
		"t1": "%s%s" % [v.name, (" (+%d)" % int(v.plus)) if int(v.plus) > 0 else ""], "t2": "%s · #%s" % [where, u.substr(maxi(0, u.length() - 4))]}, 
		{"k": "x", "r": Rect2(r.end.x - 26.0, r.position.y + (r.size.y - 26.0) * 0.5, 26.0, 26.0), "id": "lo-unbind:%s:%s" % [ref, which]}]


func _state(s) -> Array:
	if brain.lo_pending_for(s):
		return ["Switching…", UiTheme.TEXT]
	match brain.lo_status(s):
		"missing": return ["Bound item missing", BAD_RED]
		"worn": return ["Equipped", OK_GREEN]
		"ready": return ["Ready", UiTheme.TEXT_DIM]
	return ["No weapon bound", UiTheme.TEXT_DIM]

func _grid(items: Array, cw: float, y: float, list: Array, n: int, target: String, part: String) -> float:
	var ncol: = maxi(1, int(floor((cw + GAP) / (TILE_MIN + GAP))))
	var tw: = (cw - (ncol - 1) * GAP) / ncol
	for i in n:
		var r: = Rect2(COL_PAD.x + (i % ncol) * (tw + GAP), y + (i / ncol) * (TILE_H + GAP), tw, TILE_H)
		var id: = "bot-slot:%s:%s:%d" % [target, part, i]
		var it = list[i] if i < list.size() else null
		if not (it is Dictionary):
			items.append({"k": "sk", "r": r, "id": id, "empty": true})
		elif str(it.t) == "auto":
			items.append({"k": "sk", "r": r, "id": id, "tex": _icon(NA_ICON), "label": "Normal Attack"})
		else:
			items.append({"k": "sk", "r": r, "id": id, "tex": _icon(BrainScript.skill_icon(it.id)), "label": BrainScript.skill_name(it.id)})
	return y + int(ceil(n / float(ncol))) * (TILE_H + GAP) - GAP

func _tg(items: Array, x: float, y: float, id: String, label: String, on: bool) -> float:
	var w: = _tw(label, 11.0, 600) + 18.0
	items.append({"k": "tg", "r": Rect2(x, y, w, 26.0), "id": id, "label": label, "on": on})
	return w

func _step(items: Array, right: float, y: float, id: String, val: String) -> float:
	var vw: = maxf(34.0, _tw(val, 11.5, 700) + 8.0)
	var w: = 26.0 * 2.0 + vw
	var x: = right - w
	items.append({"k": "step", "r": Rect2(x, y, w, 24.0), "v": val, "vw": vw})
	items.append({"k": "sbtn", "r": Rect2(x, y, 26.0, 24.0), "id": id + "-", "label": "−"})
	items.append({"k": "sbtn", "r": Rect2(x + 26.0 + vw, y, 26.0, 24.0), "id": id + "+", "label": "+"})
	return w

func _pot(items: Array, cw: float, y: float, kind: String, label: String) -> float:
	var p: Dictionary = brain.ap.get(kind, {})
	var x: = COL_PAD.x
	var tw: = _tg(items, x, y, "pot:" + kind, label, bool(p.get("enabled", false)))
	var sw: = _step(items, COL_PAD.x + cw, y + 1.0, "pot:" + kind, "%d%%" % int(p.get("thresholdPct", 0)))
	var nm: = "no potion set"
	if p.get("itemDefId") != null:
		nm = str(Db.def(str(p.itemDefId)).get("name", p.itemDefId))
	var nx: = x + tw + 6.0
	items.append({"k": "text", "p": Vector2(nx, y + 13.0 + 10.5 * 0.36), "s": _fit(nm, 10.5, cw - tw - sw - 12.0), "sz": 10.5, "c": UiTheme.TEXT_DIM, "w": 400})
	return y + 26.0 + 5.0

func _build_atk(items: Array, cw: float, y: float) -> float:
	y = _colh(items, cw, y, "Attack")
	y = _h(items, cw, y, "Attack loadout")
	y = _loadout(items, cw, y, "attack")
	y = _h(items, cw, y, "Attack rotation")
	y = _grid(items, cw, y, brain.attack_skills(), 12, "attack", "")
	return y + 6.0

func _build_buf(items: Array, cw: float, y: float) -> float:
	var sp: Dictionary = BrainScript.buff_split(brain.cfg.buffs)
	y = _colh(items, cw, y, "Buff")
	y = _h(items, cw, y, "Buff loadout")
	y = _loadout(items, cw, y, "buff")
	y = _h(items, cw, y, "With attack weapon")
	y = _grid(items, cw, y, sp.pre, 6, "buffs", "pre")
	var bound: bool = BrainScript._lo_bound(brain.lo_set_ref("buff"))
	y = _h(items, cw, y, "With buff loadout", "" if bound else "(bind a buff weapon first)")
	y = _grid(items, cw, y, sp.post, 6, "buffs", "post")
	return y

func _build_sup(items: Array, cw: float, y: float) -> float:
	var c: Dictionary = brain.cfg
	y = _colh(items, cw, y, "Support")
	y = _h(items, cw, y, "Targets")
	var x: = COL_PAD.x
	y += 1.0
	for f in [["skipUniques", "Skip uniques"], ["skipGiants", "Skip giants"], ["skipChampions", "Skip champions"]]:
		var w: = _tw(str(f[1]), 11.0, 600) + 18.0
		if x > COL_PAD.x and x + w > COL_PAD.x + cw:
			x = COL_PAD.x
			y += 31.0
		x += _tg(items, x, y, "cfg:" + str(f[0]), str(f[1]), bool(c[f[0]])) + 5.0
	y += 26.0 + 6.0
	items.append({"k": "text", "p": Vector2(COL_PAD.x, y + 12.0 + 11.5 * 0.36), "s": "Hunt radius", "sz": 11.5, "c": UiTheme.TEXT_DIM, "w": 400})
	_step(items, COL_PAD.x + cw, y + 1.0, "rad", str(int(c.radiusU)))
	y += 26.0
	y = _h(items, cw, y, "Auto potion")
	y = _pot(items, cw, y, "hp", "HP")
	y = _pot(items, cw, y, "mp", "MP")
	return y

func _build_bsup(items: Array, cw: float, y: float) -> float:
	y = _colh(items, cw, y, "Support")
	y = _h(items, cw, y, "Support weapon (Buff loadout)")
	y = _loadout(items, cw, y, "buff")
	y = _hint(items, cw, y, "Skills that need it switch to this set. The attack loadout is not used while buffering.")
	y = _h(items, cw, y, "Auto potion")
	y = _pot(items, cw, y, "hp", "HP")
	y = _pot(items, cw, y, "mp", "MP")
	return y

func _build_bpar(items: Array, cw: float, y: float) -> float:
	var rules: Array = brain._buf_rules()
	var members: Array = brain.buf_party_list()
	y = _colh(items, cw, y, "Party Buff")
	for cat in BrainScript.BUF_CATS:
		y = _h(items, cw, y, str(BrainScript.BUF_CAT_LABEL[cat]), "", "buf-add:" + str(cat), rules.size() >= BrainScript.BUF_MAX_RULES)
		var any: = false
		for i in rules.size():
			var r: Dictionary = rules[i]
			if str(r.get("c", "")) != cat:
				continue
			any = true
			y = _rule(items, cw, y, r, i, members)
		if not any:
			items.append({"k": "text", "p": Vector2(COL_PAD.x + 4.0, y + 2.0 + 11.0 * 0.9), "s": "-", "sz": 11.0, "c": UiTheme.TEXT_OFF, "w": 400})
			y += 20.0
	return y


func _rule(items: Array, cw: float, y: float, r: Dictionary, i: int, members: Array) -> float:
	var tt: Array = BrainScript.buf_target_text(r, members)
	var rr: = Rect2(COL_PAD.x, y, cw, 32.0)
	items.append({"k": "rule", "r": rr, "miss": bool(tt[1]), "tex": _icon(BrainScript.skill_icon(r.get("g")))})
	var right: = rr.end.x - 4.0
	items.append({"k": "x", "r": Rect2(right - 28.0, y + 2.0, 28.0, 28.0), "id": "buf-del:%d" % i})
	right -= 28.0 + 6.0
	var c: = str(r.get("c", ""))
	if c == "heal" or c == "mp":
		var pv: = int(r.get("p")) if r.get("p") != null and int(r.get("p")) != 0 else (50 if c == "mp" else 70)
		right -= _step(items, right, y + 4.0, "buf-p:%d" % i, "%d%%" % pv) + 6.0
	var tl: = str(tt[0]) + " ▾"
	var tw: = minf(_tw(tl, 10.5, 600) + 16.0, cw * 0.42)
	items.append({"k": "tbtn", "r": Rect2(right - tw, y + 4.0, tw, 24.0), "id": "buf-tgt:%d" % i, "label": _fit(tl, 10.5, tw - 16.0, 600), "miss": bool(tt[1])})
	right -= tw + 6.0
	var nx: = rr.position.x + 4.0 + 26.0 + 6.0
	items.append({"k": "text", "p": Vector2(nx, y + 16.0 + 11.5 * 0.36), "s": _fit(BrainScript.skill_name(r.get("g")), 11.5, maxf(10.0, right - nx), 600), "sz": 11.5, "c": UiTheme.TEXT, "w": 600})
	return y + 32.0 + 4.0

func _me() -> Dictionary:
	var m = host.get("me") if host != null else null
	return m if m is Dictionary else {}

func _item_tex(item_id) -> Texture2D:
	if item_id == null:
		return null
	var g: = "male"
	var main = brain.main if brain != null else null
	if main != null and main.get("self_info") is Dictionary and main.self_info.get("gender") != null:
		g = str(main.self_info.gender)
	return Db.icon_tex(str(item_id), g)

func _icon(name: String) -> Texture2D:
	if name == "":
		return null
	if not _tex.has(name):
		_tex[name] = load("res://scripts/ui/hd_ui.gd").icon(name)
	return _tex[name]


func _open(p: Dictionary) -> void :
	_pick = p
	_pick_s = 0.0
	_rebuild()


func _skill_groups(list: Array, fit: Callable) -> Array:
	var by: = {}
	var order: Array = []
	for s in list:
		var g: = Data.group(str(s.gid))
		var mid: = str(g[2]) if not g.is_empty() else ""
		if not by.has(mid):
			by[mid] = []
			order.append(mid)
		s.fit = fit.call(s)
		by[mid].append(s)
	var fits: = {}
	for mid in order:
		fits[mid] = by[mid].any( func(x): return bool(x.fit))
	order.sort_custom( func(a, b): return (bool(fits[a]) and not bool(fits[b])) or (fits[a] == fits[b] and (a if a != "" else "~") < (b if b != "" else "~")))
	var out: Array = []
	for mid in order:
		var arr: Array = by[mid]
		arr.sort_custom( func(a, b): return (int(b.fit) < int(a.fit)) or (a.fit == b.fit and str(a.name) < str(b.name)))
		var mn: = str(Data.mastery(mid).get("name", "")) if mid != "" else ""
		out.append([mn if mn != "" else "Other", arr])
	return out

func _build_pick() -> void :
	_pick_items.clear()
	var pw: float = _r.pick.size.x
	var cw: = pw - 16.0
	var x0: = 8.0
	var y: = 8.0
	var p: = _pick
	var ncol: = maxi(1, int(floor((cw + GAP) / (92.0 + GAP))))
	var tw: = (cw - (ncol - 1) * GAP) / ncol
	var th: = 72.0
	var tiles: = func(list: Array, act: String, yy: float) -> float:
		for i in list.size():
			var s: Dictionary = list[i]
			var r: = Rect2(x0 + (i % ncol) * (tw + GAP), yy + (i / ncol) * (th + GAP), tw, th)
			_pick_items.append({"k": "pskill", "r": r, "id": "%s:%s" % [act, s.gid], "tex": _icon(str(s.icon)), "label": str(s.name), "unfit": not bool(s.get("fit", true))})
		return yy + int(ceil(list.size() / float(ncol))) * (th + GAP) + 3.0
	var heading: = func(s: String, yy: float) -> float:
		_pick_items.append({"k": "pgh", "p": Vector2(x0 + 2.0, yy + 10.0), "s": s.to_upper()})
		return yy + 17.0
	match str(p.type):
		"skill":
			var set = brain.lo_set_ref("buff") if str(p.target) == "buffs" and str(p.part) == "post" else brain.lo_set_ref("attack")
			var wt = brain.lo_weapon_type(set.get("weapon")) if set is Dictionary and set.get("weapon") != null else null
			var fit: = func(s): return wt == null or (s.w as Array).is_empty() or wt in s.w
			if str(p.role) == "attack":
				y = heading.call("Common · Actions", y)
				y = tiles.call([{"gid": BrainScript.NA_GID, "icon": NA_ICON, "name": "Normal Attack"}], "pick-skill", y)
			var groups: = _skill_groups(brain.learned(str(p.role)), fit)
			if groups.is_empty():
				_pick_items.append({"k": "hint", "p": Vector2(x0, y + 16.0), "s": "No learned skills for this slot."})
				y += 34.0
			for g in groups:
				y = heading.call(str(g[0]), y)
				y = tiles.call(g[1], "pick-skill", y)
		"bufskill":
			var groups2: = _skill_groups(brain.buf_skills(str(p.cat)), func(_s): return true)
			if groups2.is_empty():
				_pick_items.append({"k": "hint", "p": Vector2(x0, y + 16.0), "s": "No learned skills of this kind."})
				y += 34.0
			for g in groups2:
				y = heading.call(str(g[0]), y)
				y = tiles.call(g[1], "buf-pick-skill", y)
		"item":
			var want: = "shield" if str(p.which) == "shield" else "weapon"
			var set2 = brain.lo_set_ref(str(p.set))
			var any: = false
			for uid in brain.lo_by_uid:
				var en: Dictionary = brain.lo_by_uid[uid]
				var d: = Db.def(str(en.stack.itemId))
				if str(d.get("type", "")) != want:
					continue
				any = true
				var v: = Db.view(en.ref, en.stack, _me())
				var sub: Array = []
				if not (v.seal as Array).is_empty():
					sub.append(str(v.seal[1]))
				if int(v.degree) > 0:
					sub.append("%s degree" % Db.ordinal(int(v.degree)))
				if v.dur != null and v.maxDur != null:
					sub.append("Dur %d/%d" % [int(v.dur), int(v.maxDur)])
				var blues: Array = (v.blues as Array).slice(0, 2)
				var bl: Array = []
				for bb in blues:
					bl.append(str(bb[0]) if bb is Array else str(bb))
				var u: = str(uid)
				var rh: = 58.0 if not bl.is_empty() else 50.0
				_pick_items.append({"k": "prow", "r": Rect2(x0, y, cw, rh), "id": "pick-item:" + u, "tex": _item_tex(v.itemId), "seal": v.seal, "plus": int(v.plus), 
					"t1": "%s%s" % [v.name, (" (+%d)" % int(v.plus)) if int(v.plus) > 0 else ""], "t2": " · ".join(sub), "t3": " · ".join(bl), 
					"right": "Equipped" if str(en.ref.c) == "equip" else "Bag %d" % (int(en.ref.i) + 1), "right2": "#" + u.substr(maxi(0, u.length() - 4)), 
					"sel": set2 is Dictionary and str(set2.get(str(p.which))) == u, "no": not (bool(v.reqOk) and bool(v.raceOk))})
				y += rh + GAP
			if not any:
				_pick_items.append({"k": "hint", "p": Vector2(x0, y + 16.0), "s": "No %s in your inventory." % want})
				y += 34.0
		"buftgt":
			var rules: Array = brain._buf_rules()
			var i: = int(p.i)
			if i < rules.size():
				var r: Dictionary = rules[i]
				var members: Array = brain.buf_party_list()
				for t in brain.buf_targets_for(brain.sk(r.get("g")), r.get("c")):
					if t == "member":
						y = heading.call("Party member (kept by character)", y)
						if members.is_empty():
							_pick_items.append({"k": "hint", "p": Vector2(x0, y + 14.0), "s": "Not in a party."})
							y += 26.0
						for m in members:
							var cid: = BrainScript.id_str(m.get("charId"))
							y = _prow_simple(x0, y, cw, "buf-pick-tgt:member:%d" % members.find(m), str(m.get("name", "")), 
								str(r.get("t", "")) == "member" and BrainScript.id_str(r.get("id")) == cid)
					elif t == "slot":
						y = heading.call("Party slot", y)
						for kk in 8:
							var nm: = (" · " + str(members[kk].get("name", ""))) if kk < members.size() and members[kk] is Dictionary else ""
							y = _prow_simple(x0, y, cw, "buf-pick-tgt:slot:%d" % (kk + 1), "Slot %d%s" % [kk + 1, nm], 
								str(r.get("t", "")) == "slot" and int(r.get("s")) == kk + 1 if r.get("s") != null else false)
					else:
						y = _prow_simple(x0, y, cw, "buf-pick-tgt:%s:0" % t, str(BrainScript.BUF_TGT_LABEL.get(t, t)), str(r.get("t", "")) == t)
	_pick_h = y + 4.0

	var bh: = minf(H - 20.0, 49.0 + _pick_h + 2.0)
	_r.pick = Rect2(_r.pick.position.x, (H - bh) * 0.5, _r.pick.size.x, bh)
	_r.pick_head = Rect2(_r.pick.position, Vector2(_r.pick.size.x, 48.0))
	_r.pick_x = Rect2(_r.pick.end.x - 8.0 - 32.0, _r.pick.position.y + 8.0, 32.0, 32.0)
	_r.pick_rm = Rect2(_r.pick_x.position.x - 8.0 - 150.0, _r.pick.position.y + 9.0, 150.0, 30.0)
	_r.pick_body = Rect2(_r.pick.position.x + 1.0, _r.pick.position.y + 49.0, _r.pick.size.x - 2.0, bh - 50.0)
	_pick_body.position = _r.pick_body.position * k
	_pick_body.size = _r.pick_body.size * k
	_pick_s = clampf(_pick_s, 0.0, maxf(0.0, _pick_h - _r.pick_body.size.y))

func _prow_simple(x0: float, y: float, cw: float, id: String, label: String, sel: bool) -> float:
	_pick_items.append({"k": "prow", "r": Rect2(x0, y, cw, 34.0), "id": id, "t1": label, "sel": sel})
	return y + 34.0 + GAP

func _pick_title() -> String:
	var p: = _pick
	match str(p.get("type", "")):
		"item": return "Choose the exact %s" % ("shield" if str(p.which) == "shield" else "weapon")
		"bufskill": return "Add · %s" % str(BrainScript.BUF_CAT_LABEL.get(str(p.cat), p.cat))
		"buftgt": return "Target rule"
		"skill": return "Choose an attack skill" if str(p.role) == "attack" else "Choose a buff"
	return ""


func _act(id: String) -> void :
	var a: = id.split(":")
	match a[0]:
		"botmode":
			brain.buf_set_mode(a[1])
			_rebuild()
		"lo-pick":
			_open({"type": "item", "set": a[1], "which": a[2]})
		"lo-unbind":
			brain.lo_unbind(a[1], a[2])
		"bot-slot":
			var target: = a[1]
			var part: = a[2]
			var i: = int(a[3])
			var cur: Array = brain.attack_skills() if target == "attack" else BrainScript.buff_split(brain.cfg.buffs)[part if part != "" else "pre"]
			_open({"type": "skill", "role": "attack" if target == "attack" else "buffs", "target": target, "part": part, "i": i, "filled": i < cur.size()})
		"pick-skill":
			var p: = _pick
			_pick = {}
			brain.bot_pick(str(p.target), str(p.part), int(p.i), id.substr(11))
			_rebuild()
		"pick-remove":
			var p2: = _pick
			_pick = {}
			brain.bot_pick(str(p2.target), str(p2.part), int(p2.i), null)
			_rebuild()
		"pick-item":
			var p3: = _pick
			_pick = {}
			brain.lo_bind(str(p3.set), str(p3.which), id.substr(10))
			_rebuild()
		"pick-close":
			close_pick()
		"cfg":
			brain.set_config({a[1]: not bool(brain.cfg[a[1]])})
		"rad-", "rad+":
			brain.set_config({"radiusU": clampi(int(brain.cfg.radiusU) + (5 if a[0] == "rad+" else -5), 10, 150)})
		"pot":
			brain.set_ap(a[1], {"enabled": not bool(brain.ap[a[1]].get("enabled", false))})
		"pot-", "pot+":
			var ap: Dictionary = brain.ap[a[1]]
			brain.set_ap(a[1], {"thresholdPct": clampi(int(ap.get("thresholdPct", 50)) + (5 if a[0] == "pot+" else -5), 10, 90)})
		"bot-start":
			brain.start_bot()
			queue_redraw()
		"bot-stop":
			brain.stop("sys.macro.end")
			queue_redraw()
		"buf-add":
			if brain._buf_rules().size() >= BrainScript.BUF_MAX_RULES:
				brain.p382_prune_stale_members()
			if brain._buf_rules().size() < BrainScript.BUF_MAX_RULES:
				_open({"type": "bufskill", "cat": a[1]})
		"buf-pick-skill":
			var p4: = _pick
			_pick = {}
			brain.buf_add(str(p4.cat), id.substr(15))
			_rebuild()
		"buf-tgt":
			_open({"type": "buftgt", "i": int(a[1])})
		"buf-pick-tgt":
			var p5: = _pick
			_pick = {}
			var t: = a[1]
			if t == "member":
				var members: Array = brain.buf_party_list()
				var mi: = int(a[2])
				if mi >= 0 and mi < members.size():
					brain.buf_set_target(int(p5.i), "member", members[mi].get("charId"), members[mi].get("name"))
			elif t == "slot":
				brain.buf_set_target(int(p5.i), "slot", null, null, int(a[2]))
			else:
				brain.buf_set_target(int(p5.i), t)
			_rebuild()
		"buf-p-", "buf-p+":
			brain.buf_step(int(a[1]), 5 if a[0] == "buf-p+" else -5)
		"buf-del":
			brain.buf_del(int(a[1]))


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

func _box(ci: CanvasItem, r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0), bw: = 0.75) -> void :
	_sbox(fill, border, radius * k, (maxf(1.0, bw * k) if border.a > 0.0 else 0.0)).draw(ci.get_canvas_item(), Rect2(r.position * k, r.size * k))

func _t(ci: CanvasItem, p: Vector2, s: String, sz: float, col: Color, weight: = 400, ls: = 0.0) -> void :
	if ls <= 0.0:
		UiTheme.text(ci, p * k, s, sz * k, col, weight)
		return
	var x: = p.x * k
	for ch in s:
		UiTheme.text(ci, Vector2(x, p.y * k), ch, sz * k, col, weight)
		x += UiTheme.text_w(ch, sz * k, weight) + ls * k

func _tc(ci: CanvasItem, r: Rect2, s: String, sz: float, col: Color, weight: = 400) -> void :
	UiTheme.text(ci, Vector2(r.position.x * k, UiTheme.baseline(r.position.y * k, r.size.y * k, sz * k)), s, sz * k, col, weight, HORIZONTAL_ALIGNMENT_CENTER, r.size.x * k)

func _circle_icon(ci: CanvasItem, c: Vector2, rad: float, tex: Texture2D, mod: = Color.WHITE) -> void :
	if tex == null:
		ci.draw_circle(c * k, rad * k, Color(0.12, 0.125, 0.14))
		return
	var pts: = PackedVector2Array()
	pts.resize(_unit.size())
	for i in _unit.size():
		pts[i] = (c + _unit[i] * rad) * k
	ci.draw_polygon(pts, PackedColorArray([mod]), _unit_uv, tex)
	ci.draw_arc(c * k, rad * k, 0.0, TAU, 24, Color(1, 1, 1, 0.4), maxf(1.0, k * 0.5), true)

func _dashed(ci: CanvasItem, r: Rect2, c: Color) -> void :
	var wpx: = maxf(1.0, 0.75 * k)
	var segs: = [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]
	for seg in segs:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var L: = a.distance_to(b)
		var dir: = (b - a) / L
		var s: = 3.0
		while s < L - 3.0:
			ci.draw_line((a + dir * s) * k, (a + dir * minf(s + 4.0, L - 3.0)) * k, c, wpx)
			s += 7.0

func _draw() -> void :
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	if brain == null:
		return
	if not (_cfg() is Dictionary):
		_tc(self, Rect2(0, 0, W, H), "Loading your loadouts…", 13.0, UiTheme.TEXT_DIM)
		return
	var hl: = maxf(1.0, k * 0.5)

	for i in _cols.size() - 1:
		var cr: Rect2 = _cols[i].r
		draw_rect(Rect2(cr.end.x * k - hl, cr.position.y * k, hl, cr.size.y * k), LINE_C)

	for c in _cols:
		var cr2: Rect2 = c.r
		if float(c.h) > cr2.size.y + 1.0:
			var th: = maxf(18.0, cr2.size.y * cr2.size.y / float(c.h))
			var ty: = cr2.position.y + (cr2.size.y - th) * (float(c.s) / maxf(1.0, float(c.h) - cr2.size.y))
			_box(self, Rect2(cr2.end.x - 4.0, ty, 2.5, th), 1.25, Color(1, 1, 1, 0.28))
	_draw_foot()

func _pill(ci: CanvasItem, r: Rect2, label: String, on: bool, dn: bool, ls: = 0.0, weight: = 600, dis: = false) -> void :
	var fill: = CARD_DN if dn else (Color(0.2, 0.205, 0.22, 0.98) if on else Color(0.06, 0.063, 0.072, 0.95))
	var border: = Color(1, 1, 1, 0.9) if on else LINE_HI
	if dis:
		fill.a *= 0.4
		border.a *= 0.4
	_box(ci, r, r.size.y * 0.5, fill, border, 1.0 if on else 0.75)
	var sz: = 11.0
	var lw: = _tw(label, sz, weight, ls)
	_t(ci, Vector2(r.get_center().x - lw * 0.5, r.get_center().y + sz * 0.36), label, sz, (Color.WHITE if on else UiTheme.TEXT_DIM) if not dis else UiTheme.TEXT_OFF, weight, ls)


func _draw_foot() -> void :
	if not _r.has("big"):
		return
	var hl: = maxf(1.0, k * 0.5)
	var fr: Rect2 = _r.foot
	draw_rect(Rect2(fr.position * k, fr.size * k), Color(0.05, 0.053, 0.06, 0.98))
	draw_rect(Rect2(0, fr.position.y * k, size.x, hl), LINE_C)
	var live: Array = brain.bot_live()
	var sr: Rect2 = _r.status
	var sw: = str(live[1])
	var box: = Rect2(sr.position.x, sr.position.y + (0.0 if sw != "" else 8.0), sr.size.x, 24.0)
	_box(self, box, 3.0, Color(0.03, 0.032, 0.04, 0.95), LINE_C)
	var tx: = box.position.x + 8.0
	if brain.running:
		draw_circle(Vector2(tx + 3.5, box.get_center().y) * k, 3.5 * k, Color("#3ecf62"))
		tx += 12.0
	_t(self, Vector2(tx, box.get_center().y + 11.5 * 0.36), _fit(str(live[0]), 11.5, box.end.x - tx - 6.0, 600), 11.5, UiTheme.TEXT, 600)
	if sw != "":
		_t(self, Vector2(sr.position.x, box.end.y + 3.0 + 11.0 * 0.85), _fit(sw, 11.0, sr.size.x, 600), 11.0, UiTheme.TEXT_DIM, 600)
	var run: bool = brain.running
	var br: Rect2 = _r.big
	var dn: = _down == ("bot-stop" if run else "bot-start")
	if run:
		_box(self, br, 3.0, DANGER.lightened(0.15) if dn else DANGER, DANGER_HI, 1.0)
	else:
		_box(self, br, 3.0, Color(1, 1, 1) if dn else Color(0.88, 0.885, 0.9), Color(1, 1, 1, 0.95), 1.0)
	var lbl: = "STOP BOT" if run else "START BOT"
	var lw: = _tw(lbl, 13.0, 800, 1.5)
	_t(self, Vector2(br.get_center().x - lw * 0.5, br.get_center().y + 13.0 * 0.36), lbl, 13.0, Color.WHITE if run else Color(0.06, 0.065, 0.075), 800, 1.5)

func _draw_col(i: int) -> void :
	if i >= _cols.size():
		return
	var ci: Control = _col_nodes[i]
	var c: Dictionary = _cols[i]
	var off: = Vector2(0, - float(c.s))
	var vh: float = c.r.size.y
	for it in c.items:
		var r = it.get("r")
		if r is Rect2 and ((r as Rect2).end.y + off.y < -4.0 or (r as Rect2).position.y + off.y > vh + 4.0):
			continue
		_draw_item(ci, it, off)

func _draw_item(ci: CanvasItem, it: Dictionary, off: Vector2) -> void :
	var dn: = it.has("id") and _down == str(it.id)
	var hl: = maxf(1.0, k * 0.5)
	match str(it.k):
		"colh":
			_t(ci, it.p + off, str(it.s), 12.5, Color.WHITE, 700, 2.5)
		"h":
			var p: Vector2 = it.p + off
			_t(ci, p, str(it.s), 10.5, UiTheme.TEXT_DIM, 700, 1.7)
			var tw: = _tw(str(it.s), 10.5, 700, 1.7)
			var sm: = str(it.get("small", ""))
			if sm != "":
				_t(ci, p + Vector2(tw + 6.0, 0), sm, 10.0, UiTheme.TEXT_OFF, 500)
				tw += _tw(sm, 10.0, 500) + 6.0
			var lx0: = p.x + tw + 6.0
			var lx1: = p.x + float(it.w)
			if lx1 > lx0:
				ci.draw_line(Vector2(lx0, p.y - 3.5) * k, Vector2(lx1, p.y - 3.5) * k, LINE_C, hl)
		"text":
			_t(ci, it.p + off, str(it.s), float(it.sz), it.c, int(it.w))
		"add":
			var r: Rect2 = Rect2(it.r.position + off, it.r.size)
			var dis: = bool(it.dis)
			_box(ci, r, 11.0, CARD_DN if dn else Color(0.1, 0.103, 0.115, 0.95 if not dis else 0.4), Color(1, 1, 1, 0.75 if not dis else 0.3), 1.0)
			var lw: = _tw("+ ADD", 10.0, 700, 0.8)
			_t(ci, Vector2(r.get_center().x - lw * 0.5, r.get_center().y + 10.0 * 0.36), "+ ADD", 10.0, Color.WHITE if not dis else UiTheme.TEXT_OFF, 700, 0.8)
		"lslot":
			_draw_lslot(ci, it, off, dn)
		"x":
			var r2: Rect2 = Rect2(it.r.position + off, it.r.size)
			var cc: = r2.get_center()
			ci.draw_circle(cc * k, 10.0 * k, CARD_DN if dn else Color(0.1, 0.103, 0.115, 0.98))
			ci.draw_arc(cc * k, 10.0 * k, 0.0, TAU, 20, LINE_HI, hl, true)
			_tc(ci, Rect2(cc - Vector2(10, 10), Vector2(20, 20)), "×", 13.0, UiTheme.TEXT, 700)
		"sk":
			var r3: Rect2 = Rect2(it.r.position + off, it.r.size)
			if bool(it.get("empty", false)):
				_box(ci, r3, 3.0, CARD_DN if dn else Color(0.05, 0.053, 0.06, 0.8))
				_dashed(ci, r3, Color(1, 1, 1, 0.3))
				_tc(ci, r3, "+", 18.0, UiTheme.TEXT_DIM, 400)
			else:
				_box(ci, r3, 3.0, CARD_DN if dn else CARD, LINE_C)
				_circle_icon(ci, Vector2(r3.get_center().x, r3.position.y + 4.0 + 14.0), 14.0, it.tex)
				var lbl: = _fit(str(it.label), 9.0, r3.size.x - 4.0, 500)
				var lw2: = _tw(lbl, 9.0, 500)
				_t(ci, Vector2(r3.get_center().x - lw2 * 0.5, r3.end.y - 4.0), lbl, 9.0, UiTheme.TEXT, 500)
		"tg":
			_pill(ci, Rect2(it.r.position + off, it.r.size), str(it.label), bool(it.on), dn)
		"step":
			var r4: Rect2 = Rect2(it.r.position + off, it.r.size)
			_box(ci, r4, 3.0, Color(0.05, 0.053, 0.06, 0.95), LINE_HI)
			_tc(ci, Rect2(r4.position.x + 26.0, r4.position.y, float(it.vw), r4.size.y), str(it.v), 11.5, UiTheme.TEXT, 700)
		"sbtn":
			var r5: Rect2 = Rect2(it.r.position + off, it.r.size)
			_box(ci, r5.grow(-1.0), 2.0, CARD_DN if dn else Color(0.11, 0.113, 0.125, 0.98))
			_tc(ci, r5, str(it.label), 14.0, Color.WHITE, 700)
		"rule":
			var r6: Rect2 = Rect2(it.r.position + off, it.r.size)
			var miss: = bool(it.miss)
			_box(ci, r6, 3.0, Color(0.06, 0.063, 0.072, 0.9), Color(BAD_RED, 0.6) if miss else LINE_C)
			var ir: = Rect2(r6.position.x + 4.0, r6.position.y + 3.0, 26.0, 26.0)
			_box(ci, ir, 2.0, Color(0.03, 0.032, 0.04), LINE_HI)
			if it.tex != null:
				ci.draw_texture_rect(it.tex, Rect2((ir.position + Vector2(1, 1)) * k, (ir.size - Vector2(2, 2)) * k), false)
		"tbtn":
			var r7: Rect2 = Rect2(it.r.position + off, it.r.size)
			var miss2: = bool(it.miss)
			_box(ci, r7, 3.0, CARD_DN if dn else Color(0.1, 0.103, 0.115, 0.98), Color(BAD_RED, 0.8) if miss2 else LINE_HI)
			_t(ci, Vector2(r7.position.x + 8.0, r7.get_center().y + 10.5 * 0.36), str(it.label), 10.5, BAD_RED if miss2 else UiTheme.TEXT, 600)


func _draw_lslot(ci: CanvasItem, it: Dictionary, off: Vector2, dn: bool) -> void :
	var r: Rect2 = Rect2(it.r.position + off, it.r.size)
	match str(it.st):
		"empty":
			_box(ci, r, 3.0, CARD_DN if dn else Color(0.05, 0.053, 0.06, 0.85))
			_dashed(ci, r, Color(1, 1, 1, 0.32))
			var s: = "+  " + str(it.t1)
			var lw: = _tw(s, 12.0, 600)
			_t(ci, Vector2(r.get_center().x - lw * 0.5, r.get_center().y + 12.0 * 0.36), s, 12.0, UiTheme.TEXT_DIM, 600)
		"lock":
			_box(ci, r, 3.0, Color(0.05, 0.053, 0.06, 0.45))
			_dashed(ci, r, Color(1, 1, 1, 0.18))
			_tc(ci, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.6)), str(it.t1), 12.0, UiTheme.TEXT_OFF, 600)
			_tc(ci, Rect2(r.position + Vector2(0, r.size.y * 0.45), Vector2(r.size.x, r.size.y * 0.5)), str(it.t2), 10.5, UiTheme.TEXT_OFF, 400)
		"miss":
			_box(ci, r, 3.0, Color(0.16, 0.06, 0.05, 0.9) if dn else Color(0.1, 0.045, 0.04, 0.9), Color(BAD_RED, 0.8), 1.0)
			_tc(ci, Rect2(r.position.x, r.position.y, 34.0, r.size.y), "!", 18.0, BAD_RED, 800)
			_t(ci, Vector2(r.position.x + 34.0, r.position.y + 19.0), str(it.t1), 12.0, BAD_RED, 600)
			_t(ci, Vector2(r.position.x + 34.0, r.position.y + 34.0), str(it.t2), 10.5, UiTheme.TEXT_DIM, 400)
		"item":
			_box(ci, r, 3.0, CARD_DN if dn else CARD, LINE_C)
			var ir: = Rect2(r.position.x + 5.0, r.position.y + 5.0, 34.0, 34.0)
			_item_icon(ci, ir, it.tex, it.seal, int(it.plus))
			var tx: = ir.end.x + 8.0
			var tw: = r.end.x - 30.0 - tx
			_t(ci, Vector2(tx, r.position.y + 19.0), _fit(str(it.t1), 12.0, tw, 600), 12.0, UiTheme.TEXT, 600)
			_t(ci, Vector2(tx, r.position.y + 34.0), _fit(str(it.t2), 10.5, tw), 10.5, UiTheme.TEXT_DIM, 400)

func _item_icon(ci: CanvasItem, ir: Rect2, tex, seal, plus: int) -> void :
	var sc = Db.SEAL_COLOR.get(str(seal[0])) if seal is Array and not (seal as Array).is_empty() else null
	_box(ci, ir, 3.0, Color(0.03, 0.032, 0.04), sc if sc != null else LINE_HI, 1.0)
	if tex != null:
		ci.draw_texture_rect(tex, Rect2((ir.position + ir.size * 0.06) * k, ir.size * 0.88 * k), false)
	if plus > 0:
		var ps: = "+%d" % plus
		_t(ci, Vector2(ir.end.x - 1.0 - _tw(ps, 10.0, 800), ir.position.y + 9.5), ps, 10.0, Color.WHITE, 800)

func _draw_pick_frame() -> void :
	if _pick.is_empty():
		return
	var ci: = _pick_layer
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
	var pr: Rect2 = _r.pick
	_box(ci, pr, 4.0, Color(0.075, 0.078, 0.088, 0.99), Color(1, 1, 1, 0.45), 1.0)
	var ph: Rect2 = _r.pick_head
	ci.draw_rect(Rect2(Vector2(ph.position.x, ph.end.y) * k, Vector2(ph.size.x * k, maxf(1.0, k * 0.5))), Color(1, 1, 1, 0.25))
	var tl: = _pick_title().to_upper()
	var maxw: float = (_r.pick_rm.position.x if bool(_pick.get("filled", false)) else _r.pick_x.position.x) - ph.position.x - 20.0
	_t(ci, Vector2(ph.position.x + 12.0, ph.get_center().y + 12.5 * 0.36), _fit(tl, 12.5, maxw, 700), 12.5, Color.WHITE, 700, 1.2)
	if str(_pick.get("type", "")) == "skill" and bool(_pick.get("filled", false)):
		var rr: Rect2 = _r.pick_rm
		_box(ci, rr, 3.0, DANGER.lightened(0.15) if _down == "pick-remove" else DANGER, DANGER_HI, 1.0)
		_tc(ci, rr, "REMOVE FROM SLOT", 11.0, Color.WHITE, 800)
	var xr: Rect2 = _r.pick_x
	_box(ci, xr, 3.0, CARD_DN if _down == "pick-close" else Color(0.07, 0.073, 0.082), Color(1, 1, 1, 0.3))
	_tc(ci, xr, "×", 17.0, UiTheme.TEXT, 700)
	if _pick_h > _r.pick_body.size.y + 1.0:
		var bh: float = _r.pick_body.size.y
		var th: = maxf(18.0, bh * bh / _pick_h)
		var ty: float = _r.pick_body.position.y + (bh - th) * (_pick_s / maxf(1.0, _pick_h - bh))
		_box(ci, Rect2(pr.end.x - 5.0, ty, 2.5, th), 1.25, Color(1, 1, 1, 0.28))

func _draw_pick_body() -> void :
	var ci: = _pick_body
	var off: = Vector2(0, - _pick_s)
	var vh: float = _r.pick_body.size.y if _r.has("pick_body") else 0.0
	for it in _pick_items:
		var r = it.get("r")
		if r is Rect2 and ((r as Rect2).end.y + off.y < -4.0 or (r as Rect2).position.y + off.y > vh + 4.0):
			continue
		var dn: bool = it.has("id") and _down == str(it.id)
		match str(it.k):
			"pgh":
				_t(ci, it.p + off, str(it.s), 10.0, UiTheme.TEXT_DIM, 700, 1.4)
			"hint":
				_t(ci, it.p + off, str(it.s), 12.0, UiTheme.TEXT_DIM)
			"pskill":
				var rr: Rect2 = Rect2(it.r.position + off, it.r.size)
				var a: = 0.45 if bool(it.unfit) else 1.0
				_box(ci, rr, 3.0, CARD_DN if dn else Color(0.07, 0.073, 0.082, a), Color(1, 1, 1, 0.25 * a))
				_circle_icon(ci, Vector2(rr.get_center().x, rr.position.y + 6.0 + 17.0), 17.0, it.tex, Color(1, 1, 1, a))
				var ly: = rr.position.y + 6.0 + 34.0 + 3.0 + 10.5
				for ln in _wrap(str(it.label), 10.5, rr.size.x - 6.0).slice(0, 2):
					var lw: = _tw(ln, 10.5, 500)
					_t(ci, Vector2(rr.get_center().x - lw * 0.5, ly), ln, 10.5, Color(UiTheme.TEXT, a), 500)
					ly += 12.0
			"prow":
				var r2: Rect2 = Rect2(it.r.position + off, it.r.size)
				var a2: = 0.55 if bool(it.get("no", false)) else 1.0
				var sel: = bool(it.get("sel", false))
				_box(ci, r2, 3.0, CARD_DN if dn else Color(0.08, 0.083, 0.092, a2), Color(1, 1, 1, 0.9) if sel else Color(1, 1, 1, 0.22 * a2), 1.0 if sel else 0.75)
				var tx: = r2.position.x + 9.0
				if it.has("tex"):
					var ir: = Rect2(r2.position.x + 5.0, r2.position.y + 5.0, 40.0, 40.0)
					_item_icon(ci, ir, it.tex, it.get("seal"), int(it.get("plus", 0)))
					tx = ir.end.x + 9.0
				var rw: = 0.0
				if it.has("right"):
					rw = maxf(_tw(str(it.right), 11.0, 600), _tw(str(it.right2), 10.0)) + 8.0
					_t(ci, Vector2(r2.end.x - 8.0 - _tw(str(it.right), 11.0, 600), r2.position.y + 18.0), str(it.right), 11.0, UiTheme.TEXT, 600)
					_t(ci, Vector2(r2.end.x - 8.0 - _tw(str(it.right2), 10.0), r2.position.y + 32.0), str(it.right2), 10.0, UiTheme.TEXT_DIM)
				var tw: = r2.end.x - 8.0 - rw - tx
				if it.has("t2"):
					_t(ci, Vector2(tx, r2.position.y + 17.0), _fit(str(it.t1), 12.5, tw, 600), 12.5, Color(1, 1, 1, a2), 600)
					_t(ci, Vector2(tx, r2.position.y + 31.0), _fit(str(it.t2), 10.5, tw), 10.5, Color(UiTheme.TEXT_DIM, a2))
					if str(it.get("t3", "")) != "":
						_t(ci, Vector2(tx, r2.position.y + 45.0), _fit(str(it.t3), 10.5, tw), 10.5, Color(BLUE, a2))
				else:
					_t(ci, Vector2(tx, r2.get_center().y + 12.5 * 0.36), _fit(str(it.t1), 12.5, tw, 600), 12.5, Color.WHITE, 600)


func _hit(pos_px: Vector2) -> Dictionary:
	var p: = pos_px / k
	if not _pick.is_empty():
		if _r.pick_x.grow(4.0).has_point(p):
			return {"id": "pick-close"}
		if str(_pick.get("type", "")) == "skill" and bool(_pick.get("filled", false)) and _r.pick_rm.has_point(p):
			return {"id": "pick-remove"}
		if _r.pick_body.has_point(p):
			var q: Vector2 = p - _r.pick_body.position + Vector2(0, _pick_s)
			for i in range(_pick_items.size() - 1, -1, -1):
				var it: Dictionary = _pick_items[i]
				if it.has("id") and (it.r as Rect2).has_point(q):
					return {"id": str(it.id), "box": "pick"}
			return {"box": "pick"}
		if _r.pick.has_point(p):
			return {}
		return {"id": "pick-close"}
	if not (_cfg() is Dictionary):
		return {}
	if p.y < float((_r.mode as Rect2).size.y):
		for b in _r.get("mode_btns", []):
			if (b[0] as Rect2).grow(2.0).has_point(p):
				return {"id": str(b[1])}
		return {}
	if _r.has("big") and p.y >= H - FOOT_H:
		if (_r.big as Rect2).grow(3.0).has_point(p):
			return {"id": "bot-stop" if brain.running else "bot-start"}
		return {}
	for ci in _cols.size():
		var c: Dictionary = _cols[ci]
		var cr: Rect2 = c.r
		if not cr.has_point(p):
			continue
		var q: = p - cr.position + Vector2(0, float(c.s))
		for i in range(c.items.size() - 1, -1, -1):
			var it: Dictionary = c.items[i]
			if it.has("id") and (it.r as Rect2).grow(2.0).has_point(q):
				return {"id": str(it.id), "box": ci}
		return {"box": ci}
	return {}

func _input_ev(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var h: = _hit(ev.position)
			if h.has("box"):
				_scroll(h.box, (-40.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 40.0) + _scroll_of(h.box))
		accept_event()
		return
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.pressed:
			if not _press.is_empty():
				return
			var h: = _hit(ev.position)
			_press = {"idx": ev.index, "pos": ev.position, "hit": h, "mode": "tap", "s0": _scroll_of(h.get("box"))}
			_down = str(h.get("id", ""))
			_redraw_all()
		elif not _press.is_empty() and int(_press.idx) == ev.index:
			var p: = _press
			_press = {}
			_down = ""
			if str(p.mode) == "tap":
				var h2: = _hit(ev.position)
				if h2.has("id") and str(h2.id) == str(p.hit.get("id", "")):
					_act(str(h2.id))
			_redraw_all()
	elif ev is InputEventScreenDrag:
		accept_event()
		if _press.is_empty() or int(_press.idx) != ev.index:
			return
		var d: Vector2 = ev.position - _press.pos
		if str(_press.mode) == "scroll":
			_scroll(_press.hit.box, float(_press.s0) - d.y / k)
		elif str(_press.mode) == "tap" and d.length() > 10.0 * k:
			_press.mode = "scroll" if _press.hit.has("box") else "none"
			_down = ""
			_redraw_all()

func _scroll_of(box) -> float:
	if box == null:
		return 0.0
	if str(box) == "pick":
		return _pick_s
	return float(_cols[int(box)].s) if int(box) < _cols.size() else 0.0

func _scroll(box, v: float) -> void :
	if str(box) == "pick":
		var ns: = clampf(v, 0.0, maxf(0.0, _pick_h - _r.pick_body.size.y))
		if not is_equal_approx(ns, _pick_s):
			_pick_s = ns
			_pick_body.queue_redraw()
			_pick_layer.queue_redraw()
		return
	var i: = int(box)
	if i >= _cols.size():
		return
	var c: Dictionary = _cols[i]
	var ns2: = clampf(v, 0.0, maxf(0.0, float(c.h) - c.r.size.y))
	if not is_equal_approx(ns2, float(c.s)):
		c.s = ns2
		_col_nodes[i].queue_redraw()
		queue_redraw()

func _redraw_all() -> void :
	queue_redraw()
	for n in _col_nodes:
		n.queue_redraw()
	_pick_layer.queue_redraw()
	_pick_body.queue_redraw()
