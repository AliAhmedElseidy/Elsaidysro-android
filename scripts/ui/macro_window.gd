extends Control






























signal closed

const BrainScript: = preload("res://scripts/macro.gd")
const Db: = preload("res://scripts/ui/item_db.gd")

const TABS: = [["fight", "Fight"], ["potion", "Auto Potion"]]
const TITLE_H: = 44.0
const TAB_H: = 36.0
const FOOT_H: = 58.0
const CONTENT_Y: = TITLE_H + TAB_H
const MX: = 8.0
const PAD: = 10.0
const ROW_H: = 36.0
const SLOT: = 40.0
const RUN_GREEN: = Color("#3ecf62")
const WARN_RED: = Color("#c9484f")
const STATUS_TEXT: = {"rr_revive": "Dead — reviving in town…", "rr_teleport": "Teleporting to the death point…", 
	"rr_wait": "Waiting for the teleport cooldown…", "idle": "Idle", "hunting": "Hunting…", "returning": "Returning to hunt area…", 
	"recovering": "Path blocked — probing around…", "roaming": "Roaming for monsters…", "waiting": "Waiting — no skill ready…", 
	"dead": "Waiting — revive to continue", "paused": "Paused while riding / stall open", "switching": "Switching weapon…", 
	"blocked": "Attack weapon missing — rebind the loadout", 

	"buffering": "Buffering", "checking": "Checking party buffs", "healing": "Healing", "restoring": "Restoring MP", 
	"switching_support": "Switching support weapon", "reviving": "Reviving"}
const AP_HINT: = {"hp": "HP Potion", "mp": "MP Potion", "vigor": "Vigor Grain or Potion", "pill": "Universal Pill (auto)", "pillPur": "Purification Pill (auto)", "petHp": "Pet HP", "petHgp": "Pet HGP", "petRevive": "Pet revive item"}

var root = null
var main: Node = null
var brain: Node = null
var k: = 2.0
var tab: = "fight"
var panel: Control
var body: Control
var _css: = Vector2(820, 360)
var _win: = Rect2()
var _w: = 311.6
var _h: = 360.0
var _items: Array = []
var _content_h: = 0.0
var _scroll: = {"fight": 0.0, "potion": 0.0, "pick": 0.0}
var _pick: = {}
var _press: = {}
var _down: = ""
var _drag_val: = {}
var _sb: = {}
var _tex: = {}
var _ring: MeshInstance3D = null
var _ring_key: = ""
var _ring_timer: Timer

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	panel = Control.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.draw.connect(_draw_panel)
	panel.gui_input.connect(_panel_input)
	add_child(panel)
	body = Control.new()
	body.clip_contents = true
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.draw.connect(_draw_body)
	panel.add_child(body)
	_ring_timer = Timer.new()
	_ring_timer.wait_time = 0.25
	_ring_timer.timeout.connect(_ring_update)
	add_child(_ring_timer)
	get_viewport().size_changed.connect(_relayout)
	_bind()




func _bind() -> void :
	if root != null and main == null:
		main = root.get("main")
	if brain == null and root != null:
		brain = root.get("macro")
		if brain == null:
			brain = BrainScript.new()
			brain.main = main
			root.add_child(brain)
			root.set("macro", brain)
			if main and main.get("self_info") is Dictionary and not (main.self_info as Dictionary).is_empty():
				brain._on_frame("zone.init", {"self": main.self_info, "zoneId": main.get("zone_id")})
	if brain != null and not brain.changed.is_connected(_on_brain):
		brain.changed.connect(_on_brain)



func covers(pos: Vector2) -> bool:
	return visible and panel != null and panel.get_global_rect().has_point(pos)


func hides_hud() -> Array:
	return ["combat"]


func blocks_world() -> bool:
	return false




func open(_arg = null) -> void :
	_bind()
	if visible:
		return
	tab = "fight"
	_pick = {}
	visible = true
	_relayout()
	if is_inside_tree():
		_ring_timer.start()
	_ring_update()

func close() -> void :
	if not visible:
		return
	visible = false
	_pick = {}
	_press = {}
	_ring_timer.stop()
	if _ring:
		_ring.visible = false
	_ring_key = ""
	closed.emit()

func toggle() -> void :
	if visible:
		close()
	else:
		open()

func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	_css = vs / k
	var ins: = UiTheme.p_ins_span(get_viewport(), 0.0, _css.y)
	_w = minf(_css.x * 0.38, 320.0)
	_h = _css.y
	_win = Rect2((_css.x - ins.size.x - _w) * k, 0, (_w + ins.size.x) * k, vs.y)
	panel.position = _win.position
	panel.size = _win.size
	body.position = Vector2(0, CONTENT_Y * k)
	body.size = Vector2(_w * k, (_h - CONTENT_Y - FOOT_H) * k)
	_rebuild()

func _on_brain(what: String) -> void :
	if not visible:
		return
	if what == "status":
		panel.queue_redraw()
		return
	if what == "party":
		return
	if _press.get("mode", "") == "slider":
		return
	_rebuild()

func _view_h() -> float:
	return _h - CONTENT_Y - FOOT_H

func _rebuild() -> void :
	_items = []
	if not _pick.is_empty():
		_build_pick()
	else:
		match tab:
			"fight": _build_fight()
			"potion": _build_potion()
	var key: = "pick" if not _pick.is_empty() else tab
	_scroll[key] = clampf(float(_scroll[key]), 0.0, maxf(0.0, _content_h - _view_h()))
	panel.queue_redraw()
	body.queue_redraw()


func _add(w: Dictionary) -> Dictionary:
	_items.append(w)
	return w

func _wrap(s: String, size: float, width: float, weight: = 400) -> Array:
	var out: Array = []
	var line: = ""
	for word in s.split(" "):
		var t: = word if line == "" else line + " " + word
		if line != "" and UiTheme.text_w(t, size * k, weight) / k > width:
			out.append(line)
			line = word
		else:
			line = t
	if line != "":
		out.append(line)
	return out

func _text_block(x: float, y: float, s: String, size: float, width: float, col: Color, weight: = 400, lh: = 0.0) -> float:
	var step: = lh if lh > 0.0 else size * 1.3
	var lines: = _wrap(s, size, width, weight)
	for i in lines.size():
		_add({"k": "text", "p": Vector2(x, y + i * step + size * 0.95), "s": lines[i], "sz": size, "w": weight, "c": col})
	return lines.size() * step

func _toggle(x: float, y: float, w: float, id: String, label: String, on: bool, dis: = false) -> float:
	var lines: = _wrap(label, 13.0, w - 30.0)
	var h: = maxf(ROW_H, 12.0 + lines.size() * 16.0)
	_add({"k": "toggle", "r": Rect2(x, y, w, h), "id": id, "lines": lines, "on": on, "dis": dis})
	return h

func _slider(x: float, y: float, w: float, id: String, v: float, lo: float, hi: float, step: float, dis: = false) -> float:
	_add({"k": "slider", "r": Rect2(x, y, w, 26.0), "id": id, "v": v, "min": lo, "max": hi, "step": step, "dis": dis})
	return 26.0

func _item_tex(item_id) -> Texture2D:
	if item_id == null:
		return null
	var g: = "male"
	if main and main.get("self_info") is Dictionary and main.self_info.get("gender") != null:
		g = str(main.self_info.gender)
	return Db.icon_tex(str(item_id), g)

func _icon(name: String) -> Texture2D:
	if name == "":
		return null
	if not _tex.has(name):
		_tex[name] = load("res://scripts/ui/hd_ui.gd").icon(name)
	return _tex[name]


func _build_fight() -> void :

	var c: Dictionary = brain.cfg
	var cw: = _w - MX * 2.0
	var x: = MX
	var y: = 6.0
	var ix: = x + PAD
	var iw: = cw - PAD * 2.0
	var nb: = 0
	for en in c.buffs:
		if str(en.t) == "skill":
			nb += 1
	_add({"k": "card", "r": Rect2(x, y, cw, 38.0)})
	_add({"k": "text", "p": Vector2(ix, y + 15.0), "s": "Skills Bot", "sz": 11.0, "w": 700, "c": UiTheme.TEXT})
	_add({"k": "text", "p": Vector2(ix, y + 29.0), "s": "%d attack · %d buff" % [brain.attack_skills().size(), nb], "sz": 9.5, "w": 400, "c": UiTheme.TEXT_OFF})
	_add({"k": "btn", "r": Rect2(x + cw - PAD - 76.0, y + 6.0, 76.0, 26.0), "id": "skillsbot", "label": "Edit"})
	y += 38.0 + 6.0

	var y0: = y
	var card: = _add({"k": "card", "r": Rect2()})
	var ry: = y + 6.0
	var gap: = 5.0
	var cw3: = (iw - gap * 2.0) / 3.0

	var rows: = [[["dontAttack", "Don't attack"], ["buffParty", "Buff party"], ["skipChampions", "No champs"]], 
		[["skipGiants", "No giants"], ["skipUniques", "No uniques"], ["autoAcceptRes", "Accept res"]], 
		[["autoRes", "Auto res"], ["useResScroll", "Res scroll"]]]
	for row in rows:
		for i in row.size():
			var f: Array = row[i]
			_add({"k": "chip", "r": Rect2(ix + i * (cw3 + gap), ry, cw3, 26.0), "id": "cfg:" + str(f[0]), "label": str(f[1]), 
				"on": bool(c.get(f[0], false)), "dis": bool(c.get("dontAttack", false)) and str(f[0]) in ["skipChampions", "skipGiants", "skipUniques", "roam"]})
		ry += 26.0 + gap

	var p24y_x: = ix + 2.0 * (cw3 + gap)
	_add({"k": "chip", "r": Rect2(p24y_x, ry - 26.0 - gap, cw3, 26.0), "id": "cfg:autoPick", "label": "Auto Pick", "on": bool(c.get("autoPick", true))})
	_add({"k": "chip", "r": Rect2(p24y_x, ry, cw3, 26.0), "id": "cfg:petAttack", "label": "Pet Attack", "on": bool(c.get("petAttack", true))})
	_add({"k": "ichip", "r": Rect2(ix, ry, cw3, 26.0), "id": "cfg:autoBerserk", "icon": "res://assets/ui/hud/zerk_active.webp", "on": bool(c.get("autoBerserk", false))})
	_add({"k": "ichip", "r": Rect2(ix + cw3 + gap, ry, cw3, 26.0), "id": "cfg:autoDevil", "icon": "res://assets/ui/hud/devil_available.webp", "on": bool(c.get("autoDevil", false))})
	ry += 26.0
	card.r = Rect2(x, y0, cw, ry - y0 + 6.0)
	y = ry + 6.0 + 6.0

	y0 = y
	card = _add({"k": "card", "r": Rect2()})
	ry = y + 6.0
	var val: = "—" if c.noLimit else "%du" % int(c.radiusU)
	if _drag_val.get("id", "") == "cfg:radiusU" and not c.noLimit:
		val = "%du" % int(_drag_val.v)
	_add({"k": "text", "p": Vector2(ix, ry + 15.0), "s": "Area %s" % val, "sz": 11.0, "w": 700, "c": UiTheme.TEXT})
	_add({"k": "chip", "r": Rect2(ix + iw - cw3, ry, cw3, 24.0), "id": "cfg:noLimit", "label": "No limit", "on": bool(c.noLimit)})
	ry += 26.0
	ry += _slider(ix, ry, iw, "cfg:radiusU", float(c.radiusU), 10.0, 150.0, 5.0, c.noLimit or bool(c.get("dontAttack", false)))
	var note: = "Don't attack: stands still, buffs the party, uses potions and res." if bool(c.get("dontAttack", false))\
	else ("Attacks the nearest monster in sight." if c.noLimit else "Attacks any monster in sight; walks only inside this circle.")
	ry += 2.0 + _text_block(ix, ry + 2.0, note, 9.5, iw, UiTheme.TEXT_OFF)
	card.r = Rect2(x, y0, cw, ry - y0 + 6.0)
	y = ry + 6.0 + 6.0
	_content_h = y


func _build_potion() -> void :
	var a: Dictionary = brain.ap
	var cw: = _w - MX * 2.0
	var x: = MX
	var y: = 8.0

	_add({"k": "chip", "r": Rect2(x, y, cw, 22.0), "id": "apmaster", "label": "Auto Potion: ON (works without the bot)" if brain.ap_master_on() else "Auto Potion: OFF", 
		"on": brain.ap_master_on()})
	y += 28.0
	for kind in ["hp", "mp", "vigor", "pill", "pillPur", "petHp", "petHgp", "petRevive"]:
		y += _potion_row(kind, a.get(kind, {"itemDefId": null, "enabled": true}), x, y, cw) + 3.0
	_content_h = y + 4.0

func _potion_row(kind: String, s: Dictionary, x: float, y: float, cw: float) -> float:

	var card: = _add({"k": "card", "r": Rect2()})
	var sx: = x + 5.0
	var sy: = y + 4.0
	var id = s.get("itemDefId")
	_add({"k": "slot", "r": Rect2(sx, sy, 32.0, 32.0), "id": "apslot:" + kind, "tex": _item_tex(id), "qty": brain.item_count(id) if id != null else -1, 
		"empty": id == null, "hint": "", "dis": false})
	var bx: = sx + 32.0 + 7.0
	var bw: = x + cw - 6.0 - bx
	var by: = sy - 1.0
	var label: String = {"hp": "HP", "mp": "MP", "vigor": "Vigor", "pill": "Universal", "pillPur": "Purification", "petHp": "Pet HP", "petHgp": "Pet HGP", "petRevive": "Pet Revive"}[kind]
	_add({"k": "text", "p": Vector2(bx, by + 10.0), "s": label, "sz": 10.5, "w": 800, "c": UiTheme.TEXT})
	var nw: float = UiTheme.text_w(label, 10.5 * k, 800) / k + 6.0
	var right: = 0.0
	match kind:
		"hp", "mp", "petHp", "petHgp", "pill", "pillPur", "petRevive":
			right = 58.0
			_add({"k": "chip", "r": Rect2(bx + bw - 54.0, by, 54.0, 17.0), "id": "apen:" + kind, "label": "Bad status" if kind in ["pill", "pillPur"] else "Auto", 
				"on": bool(s.enabled), "small": true})
	var nm: String = str(Db.def(str(id)).get("name", id)) if id != null else str(AP_HINT[kind])
	var lines: = _wrap(nm, 9.0, maxf(10.0, bw - nw - right))
	if not lines.is_empty():
		_add({"k": "text", "p": Vector2(bx + nw, by + 10.0), "s": lines[0], "sz": 9.0, "w": 400, "c": UiTheme.TEXT_OFF})
	by += 15.0
	match kind:
		"hp", "mp", "petHp", "petHgp":
			by += _mini_slider(bx, by, bw, "appct:" + kind, "<", int(s.thresholdPct), false)
			if kind == "petHp":
				var tg: = str(s.get("target", "growth"))
				var rw: = (bw - 16.0) / 3.0
				_add({"k": "radio", "r": Rect2(bx, by, rw, 22.0), "id": "aptgt:growth", "label": "Attack Pet", "on": tg not in ["mount", "trans"]})
				_add({"k": "radio", "r": Rect2(bx + rw + 8.0, by, rw, 22.0), "id": "aptgt:mount", "label": "Horse", "on": tg == "mount"})
				_add({"k": "radio", "r": Rect2(bx + (rw + 8.0) * 2.0, by, rw, 22.0), "id": "aptgt:trans", "label": "Trans", "on": tg == "trans"})
				by += 22.0
				var st: = _pet_status(tg)
				if st != "":
					_add({"k": "text", "p": Vector2(bx, by + 9.0), "s": st, "sz": 9.5, "w": 400, "c": WARN_RED})
					by += 12.0
			elif kind == "petHgp":
				var st2: = _pet_status("growth")
				if st2 != "":
					_add({"k": "text", "p": Vector2(bx, by + 9.0), "s": st2, "sz": 9.5, "w": 400, "c": WARN_RED})
					by += 12.0
		"petRevive":

			if id == null and _pet_status("growth") == "Dead":
				_add({"k": "text", "p": Vector2(bx, by + 9.0), "s": "No revive item", "sz": 9.5, "w": 400, "c": WARN_RED})
				by += 12.0
		"vigor":
			var hw: = (bw - 8.0) * 0.5
			for vi in 2:
				var vk: String = ["hp", "mp"][vi]
				var vx: = bx + vi * (hw + 8.0)
				var en: bool = bool(s[vk + "Enabled"])
				_add({"k": "chip", "r": Rect2(vx, by + 2.0, 30.0, 17.0), "id": "apvig:%sEnabled" % vk, "label": vk.to_upper(), "on": en, "small": true})
				var vv: = "<%d%%" % _live("apvig:%sThresholdPct" % vk, int(s[vk + "ThresholdPct"]))
				_add({"k": "text", "p": Vector2(vx + hw - UiTheme.text_w(vv, 9.0 * k, 700) / k, by + 15.0), "s": vv, "sz": 9.0, "w": 700, "c": UiTheme.TEXT})
				_slider(vx + 32.0, by - 2.0, hw - 32.0 - 30.0, "apvig:%sThresholdPct" % vk, float(s[vk + "ThresholdPct"]), 10.0, 90.0, 5.0, not en)
			by += 22.0
	var h: = maxf(40.0, by - y + 3.0)
	card.r = Rect2(x, y, cw, h)
	return h


func _mini_slider(x: float, y: float, w: float, id: String, prefix: String, v: int, dis: bool) -> float:
	var vv: = _live(id, v)
	var vs: = "%s%d%%" % [prefix, vv]
	_add({"k": "text", "p": Vector2(x + w - UiTheme.text_w(vs, 9.5 * k, 700) / k, y + 15.0), "s": vs, "sz": 9.5, "w": 700, "c": UiTheme.TEXT})
	_slider(x, y - 2.0, w - 40.0, id, float(v), 10.0, 90.0, 5.0, dis)
	return 22.0

func _live(id: String, v: int) -> int:
	return int(_drag_val.v) if _drag_val.get("id", "") == id else v

func _thr_slider(x: float, y: float, w: float, id: String, label: String, v: int, dis: bool) -> float:
	var vv: = _live(id, v)
	_add({"k": "text", "p": Vector2(x, y + 11.0), "s": label, "sz": 11.0, "w": 400, "c": UiTheme.TEXT_DIM})
	var vs: = "%d%%" % vv
	_add({"k": "text", "p": Vector2(x + w - UiTheme.text_w(vs, 11.0 * k, 700) / k, y + 11.0), "s": vs, "sz": 11.0, "w": 700, "c": UiTheme.TEXT})
	return 14.0 + _slider(x, y + 14.0, w, id, float(v), 10.0, 90.0, 5.0, dis) + 4.0


func _pet_status(target: String) -> String:
	if target == "trans":
		var tc = load("res://scripts/trade/trade_client.gd").instance
		return "" if tc != null and tc.has_transport() else "No transport summoned"
	if target == "mount":
		return "" if brain.self_mount != null else "No pet summoned"
	var p = brain.gpet
	if p is Dictionary and bool(p.get("active", false)):
		return "Dead" if bool(p.get("dead", false)) else ""
	return "No pet summoned"


func _open_pick(p: Dictionary) -> void :
	_pick = p
	_scroll.pick = 0.0
	_rebuild()

func _build_pick() -> void :
	var cw: = _w - MX * 2.0
	var x: = MX
	var y: = 8.0
	_add({"k": "text", "p": Vector2(x + 2.0, y + 14.0), "s": str(_pick.title), "sz": 13.0, "w": 800, "c": UiTheme.TEXT})
	_add({"k": "btn", "r": Rect2(x + cw - 36.0, y - 2.0, 36.0, 32.0), "id": "pick:cancel", "label": "✕"})
	y += 34.0
	if bool(_pick.get("clear", false)):
		_add({"k": "btn", "r": Rect2(x, y, cw, 32.0), "id": "pick:clear", "label": str(_pick.get("clear_label", "Clear slot"))})
		y += 38.0
	var rows: Array = _pick.rows
	if rows.is_empty():
		y += _text_block(x, y + 8.0, str(_pick.get("empty", "No matching items in bag")), 12.0, cw, UiTheme.TEXT_DIM) + 16.0
	for r in rows:
		if r.get("head") != null:
			_add({"k": "text", "p": Vector2(x + 2.0, y + 16.0), "s": str(r.head), "sz": 10.0, "w": 800, "c": UiTheme.TEXT_OFF, "ls": 0.6})
			y += 22.0
			continue
		_add({"k": "row", "r": Rect2(x, y, cw, 42.0), "id": "pick:" + str(r.id), "tex": r.get("tex"), "label": str(r.label), 
			"right": str(r.get("right", "")), "dim": bool(r.get("dim", false))})
		y += 46.0
	_content_h = y + 4.0


static func ap_matches(kind: String, d: Dictionary, item_id: String) -> bool:
	if not d.is_empty():
		var t: = str(d.get("type", ""))
		match kind:
			"hp", "mp", "vigor": return t == "consumable" and str(d.get("cooldownGroup", "")) == kind
			"pill": return t == "consumable" and d.get("cure") != null and str(d.get("cooldownGroup", "")) != "purification"
			"pillPur": return t == "consumable" and d.get("cure") != null and str(d.get("cooldownGroup", "")) == "purification"
			"petHp": return t == "petConsumable" and str(d.get("action", "")) == "hp"
			"petHgp": return t == "petConsumable" and str(d.get("action", "")) == "hgp"
			"petRevive": return t == "petConsumable" and str(d.get("action", "")) == "revive"
	match kind:
		"hp": return item_id.begins_with("hp_potion_")
		"mp": return item_id.begins_with("mp_potion_")
		"vigor": return item_id.begins_with("vigor_potion_") or item_id.begins_with("vigor_grain_")
		"pill": return item_id.begins_with("pill_universal")
		"pillPur": return item_id.begins_with("pill_purification")
		"petHp": return item_id.begins_with("cos_hp_potion_")
		"petHgp": return item_id.begins_with("pet_hgp_")
		"petRevive": return item_id.contains("revival")
	return false

func _bag_groups(pred: Callable) -> Array:
	var order: Array = []
	var qty: = {}
	for st in brain.bag:
		if not (st is Dictionary):
			continue
		var id: = str(st.get("itemId", ""))
		if id == "" or not pred.call(Db.def(id), id):
			continue
		if not qty.has(id):
			order.append(id)
			qty[id] = 0
		qty[id] += int(st.get("qty", 1))
	var rows: Array = []
	for id in order:
		rows.append({"id": "item:" + id, "label": str(Db.def(id).get("name", id)), "tex": _item_tex(id), "right": str(qty[id])})
	return rows

func _pick_ap(kind: String) -> void :
	var rows: = _bag_groups( func(d, id): return ap_matches(kind, d, id))
	_open_pick({"type": "ap", "kind": kind, "title": "Assign %s" % AP_HINT[kind], "rows": rows, "clear": true})

func _pick_speed() -> void :

	var rows: = _bag_groups( func(d, _id): return str(d.get("type", "")) == "consumable" and d.get("buff") != null)
	_open_pick({"type": "speed", "title": "Speed item", "rows": rows, "clear": brain.cfg.speedItem != null, "empty": "No speed scroll in your bag"})

func _pick_act(id: String) -> void :
	var p: = _pick
	match str(p.type):
		"ap":
			var kind: = str(p.kind)
			var item = null if id == "clear" else id.substr(5)
			brain.set_ap(kind, {"itemDefId": item})
		"speed":
			brain.set_config({"speedItem": null if id == "clear" else id.substr(5)})
	_pick = {}
	_rebuild()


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

func _box(ci: CanvasItem, r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0), bw: = 0.5) -> void :
	_sbox(fill, border, radius * k, (maxf(1.0, bw * k) if border.a > 0.0 else 0.0)).draw(ci.get_canvas_item(), Rect2(r.position * k, r.size * k))

func _txt(ci: CanvasItem, p: Vector2, s: String, size: float, col: Color, weight: = 400, ls: = 0.0) -> void :
	if ls <= 0.0:
		UiTheme.text(ci, p * k, s, size * k, col, weight)
		return
	var x: = p.x * k
	for ch in s:
		UiTheme.text(ci, Vector2(x, p.y * k), ch, size * k, col, weight)
		x += UiTheme.text_w(ch, size * k, weight) + ls * k

func _draw_panel() -> void :
	var ci: = panel
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(ci, Rect2(Vector2.ZERO, panel.size), k):
		ci.draw_rect(Rect2(Vector2.ZERO, panel.size), Color(0.031, 0.039, 0.055, 0.94))
	ci.draw_rect(Rect2(0, 0, maxf(1.0, k * 0.5), panel.size.y), UiTheme.LINE_SOFT)

	ci.draw_rect(Rect2(0, 0, panel.size.x, TITLE_H * k), Color(0.05, 0.053, 0.06, 0.95))
	_txt(ci, Vector2(12.0, TITLE_H * 0.5 + 16.0 * 0.36), "Macro", 16.0, UiTheme.TEXT, 700, 0.3)
	var cr: = Rect2(_w - 8.0 - 36.0, 4.0, 36.0, 36.0)
	_box(ci, cr, 8.0, Color(0.2, 0.2, 0.22, 0.95) if _down == "close" else Color(0.1, 0.102, 0.11, 0.95), Color(1, 1, 1, 0.3))
	UiTheme.text(ci, Vector2(cr.position.x * k, UiTheme.baseline(cr.position.y * k, cr.size.y * k, 16.0 * k)), "✕", 16.0 * k, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x * k)
	ci.draw_rect(Rect2(0, TITLE_H * k - maxf(1.0, k * 0.5), panel.size.x, maxf(1.0, k * 0.5)), UiTheme.LINE_SOFT)

	var tw: = _w / TABS.size()
	for i in TABS.size():
		var on: bool = TABS[i][0] == tab and _pick.is_empty()
		var lbl: String = str(TABS[i][1]).to_upper()
		var fs: = 11.5
		var lw: = UiTheme.text_w(lbl, fs * k, 700) / k + lbl.length() * 0.5
		_txt(ci, Vector2(i * tw + (tw - lw) * 0.5, TITLE_H + TAB_H * 0.5 + fs * 0.36), lbl, fs, UiTheme.TEXT if TABS[i][0] == tab else UiTheme.TEXT_OFF, 700, 0.5)
		if TABS[i][0] == tab:
			ci.draw_rect(Rect2((i * tw + 10.0) * k, (CONTENT_Y - 2.5) * k, (tw - 20.0) * k, 2.5 * k), UiTheme.LINE_STRONG if on else UiTheme.LINE)
	ci.draw_rect(Rect2(0, CONTENT_Y * k - maxf(1.0, k * 0.5), panel.size.x, maxf(1.0, k * 0.5)), UiTheme.LINE_SOFT)
	_draw_foot(ci)

	var key: = "pick" if not _pick.is_empty() else tab
	var vh: = _view_h()
	if _content_h > vh + 1.0:
		var frac: = vh / _content_h
		var sh: = maxf(18.0, vh * frac)
		var sy: = CONTENT_Y + (vh - sh) * (float(_scroll[key]) / maxf(1.0, _content_h - vh))
		_box(ci, Rect2(_w - 4.0, sy, 2.5, sh), 1.25, Color(1, 1, 1, 0.28))

func _foot_rect() -> Rect2:
	return Rect2(0, _h - FOOT_H, _w, FOOT_H)

func _btn_rect() -> Rect2:
	return Rect2(_w - 10.0 - 96.0, _h - FOOT_H + 9.0, 96.0, 40.0)

func _draw_foot(ci: CanvasItem) -> void :
	var fr: = _foot_rect()
	ci.draw_rect(Rect2(fr.position * k, fr.size * k), Color(0.045, 0.048, 0.056, 0.98))
	ci.draw_rect(Rect2(0, fr.position.y * k, panel.size.x, maxf(1.0, k * 0.5)), UiTheme.LINE_SOFT)
	var br: = _btn_rect()
	var run: bool = brain.running
	var label: = "Stop" if run else "Start"
	var down: = _down == "startstop"
	_box(ci, br, 10.0, Color(0.22, 0.225, 0.24, 0.98) if down else (Color(0.16, 0.165, 0.18, 0.95) if run else Color(0.09, 0.094, 0.105, 0.95)), 
		Color(1, 1, 1, 0.8 if run else 0.55), 1.0)
	var fs: = 13.0
	var lw: = UiTheme.text_w(label.to_upper(), fs * k, 800) / k + label.length() * 0.6
	_txt(ci, Vector2(br.position.x + (br.size.x - lw) * 0.5, br.position.y + br.size.y * 0.5 + fs * 0.36), label.to_upper(), fs, UiTheme.TEXT, 800, 0.6)

	var sx: = 12.0
	var sw: = br.position.x - sx - 8.0
	var line1: = ""
	var line2: = ""
	var st: String = brain.status
	line1 = ("Hunting %s" % brain.target_name) if st == "hunting" and brain.target_name != "" else str(STATUS_TEXT.get(st, st))
	if not run:
		line1 = "Stopped"
	if run and brain._buf_active():
		line1 = "BUFFER · " + line1
	if brain.lo_pending != null:
		line2 = "Weapon switch: %s…" % ("to BUFF loadout" if str(brain.lo_pending.kind) == "buff" else "to ATTACK loadout")
	elif run and brain.lo_bot_block == "buff":
		line2 = "Buff weapon missing"
	elif run and brain.lo_bot_block == "attack" and st != "blocked":
		line2 = "Attack weapon missing"
	var y: = fr.position.y + (19.0 if line2 != "" else 29.0 + 13.0 * 0.36 - 4.0)
	var dx: = sx
	if run:
		ci.draw_circle(Vector2(sx + 4.0, y - 4.5) * k, 4.0 * k, RUN_GREEN)
		dx += 13.0
	var l1: = _wrap(line1, 13.0, sw - (dx - sx), 700)
	_txt(ci, Vector2(dx, y), str(l1[0]) if not l1.is_empty() else "", 13.0, UiTheme.TEXT, 700)
	if line2 != "":
		_txt(ci, Vector2(sx, y + 16.0), line2, 10.5, UiTheme.TEXT_DIM, 400)

func _draw_body() -> void :
	var ci: = body
	var key: = "pick" if not _pick.is_empty() else tab
	var off: = Vector2(0, - float(_scroll[key]))
	var vh: = _view_h()
	for w in _items:
		var r: Rect2 = w.get("r", Rect2())
		if w.k != "text" and (r.end.y + off.y < -4.0 or r.position.y + off.y > vh + 4.0):
			continue
		match str(w.k):
			"card":
				_box(ci, Rect2(r.position + off, r.size), 12.0, Color(0.047, 0.05, 0.058, 0.62), Color(1, 1, 1, 0.2))
			"text":
				var p: Vector2 = w.p + off
				if p.y < -20.0 or p.y > vh + 20.0:
					continue
				_txt(ci, p, str(w.s), float(w.sz), w.c, int(w.w), float(w.get("ls", 0.0)))
			"toggle":
				_draw_toggle(ci, w, off)
			"slider":
				_draw_slider(ci, w, off)
			"slot":
				_draw_slot(ci, w, off)
			"radio":
				_draw_radio(ci, w, off)
			"chip", "ichip":
				_p20p_draw_chip(ci, w, off)
			"btn":
				var rr: = Rect2(r.position + off, r.size)
				var dn: = _down == str(w.id)
				_box(ci, rr, 8.0, Color(0.18, 0.185, 0.2, 0.95) if dn else Color(0.08, 0.084, 0.095, 0.9), Color(1, 1, 1, 0.4))
				var fs: = 12.0 if str(w.label) != "✕" else 15.0
				UiTheme.text(ci, Vector2(rr.position.x * k, UiTheme.baseline(rr.position.y * k, rr.size.y * k, fs * k)), str(w.label), fs * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x * k)
			"row":
				var rr2: = Rect2(r.position + off, r.size)
				var dn2: = _down == str(w.id)
				_box(ci, rr2, 8.0, Color(0.16, 0.165, 0.18, 0.95) if dn2 else Color(0.07, 0.074, 0.084, 0.9), Color(1, 1, 1, 0.22))
				var tex: Texture2D = w.get("tex")
				var mod: = Color(1, 1, 1, 0.4 if w.dim else 1.0)
				if tex:
					ci.draw_texture_rect(tex, Rect2((rr2.position + Vector2(7.0, 6.0)) * k, Vector2(30.0, 30.0) * k), false, mod)
				var rs: = str(w.right)
				var rw: = UiTheme.text_w(rs, 12.0 * k, 700) / k if rs != "" else 0.0
				var nl: = _wrap(str(w.label), 12.0, rr2.size.x - 46.0 - rw - 14.0)
				var ny: = rr2.position.y + rr2.size.y * 0.5 + 12.0 * 0.36 - (7.0 if nl.size() > 1 else 0.0)
				for i in mini(2, nl.size()):
					_txt(ci, Vector2(rr2.position.x + 46.0, ny + i * 14.0), str(nl[i]), 12.0, UiTheme.TEXT_OFF if w.dim else UiTheme.TEXT)
				if rs != "":
					_txt(ci, Vector2(rr2.end.x - 10.0 - rw, rr2.position.y + rr2.size.y * 0.5 + 12.0 * 0.36), rs, 12.0, UiTheme.TEXT, 700)

func _draw_toggle(ci: CanvasItem, w: Dictionary, off: Vector2) -> void :
	var r: = Rect2(w.r.position + off, w.r.size)
	var dis: = bool(w.dis)
	var on: = bool(w.on)
	var bx: = Rect2(r.position.x, r.position.y + (r.size.y - 20.0) * 0.5, 20.0, 20.0)
	if _down == str(w.id):
		_box(ci, Rect2(r.position.x - 4.0, r.position.y + 2.0, r.size.x + 8.0, r.size.y - 4.0), 8.0, Color(1, 1, 1, 0.06))
	if on:
		_box(ci, bx, 4.0, Color(0.93, 0.93, 0.94, 0.45 if dis else 1.0))
		var c: = Color(0.05, 0.055, 0.065)
		var a: = (bx.position + Vector2(4.5, 10.5)) * k
		var b: = (bx.position + Vector2(8.5, 14.5)) * k
		var d: = (bx.position + Vector2(15.5, 6.0)) * k
		ci.draw_polyline(PackedVector2Array([a, b, d]), c, 2.2 * k, true)
	else:
		_box(ci, bx, 4.0, Color(0.06, 0.064, 0.072, 0.9), Color(1, 1, 1, 0.3 if dis else 0.6), 1.0)
	var lines: Array = w.lines
	var y0: = r.position.y + r.size.y * 0.5 - (lines.size() - 1) * 8.0 + 13.0 * 0.36
	for i in lines.size():
		_txt(ci, Vector2(r.position.x + 30.0, y0 + i * 16.0), str(lines[i]), 13.0, UiTheme.TEXT_OFF if dis else UiTheme.TEXT)

func _draw_slider(ci: CanvasItem, w: Dictionary, off: Vector2) -> void :
	var r: = Rect2(w.r.position + off, w.r.size)
	var dis: = bool(w.dis)
	var v: = float(_drag_val.v) if _drag_val.get("id", "") == str(w.id) else float(w.v)
	var t: = clampf((v - float(w.min)) / (float(w.max) - float(w.min)), 0.0, 1.0)
	var kr: = 8.0
	var x0: = r.position.x + kr
	var x1: = r.end.x - kr
	var cy: = r.position.y + r.size.y * 0.5
	_box(ci, Rect2(x0, cy - 2.0, x1 - x0, 4.0), 2.0, Color(1, 1, 1, 0.14))
	var kx: = lerpf(x0, x1, t)
	_box(ci, Rect2(x0, cy - 2.0, kx - x0, 4.0), 2.0, Color(1, 1, 1, 0.3 if dis else 0.85))
	ci.draw_circle(Vector2(kx, cy) * k, kr * k, Color(0.45, 0.46, 0.48) if dis else UiTheme.TEXT)

func _draw_radio(ci: CanvasItem, w: Dictionary, off: Vector2) -> void :
	var r: = Rect2(w.r.position + off, w.r.size)
	var c: = Vector2(r.position.x + 9.0, r.position.y + r.size.y * 0.5)
	ci.draw_arc(c * k, 8.0 * k, 0, TAU, 32, Color(1, 1, 1, 0.6), 1.2 * k, true)
	if bool(w.on):
		ci.draw_circle(c * k, 4.5 * k, UiTheme.TEXT)
	_txt(ci, Vector2(r.position.x + 24.0, c.y + 12.0 * 0.36), str(w.label), 12.0, UiTheme.TEXT)

func _draw_slot(ci: CanvasItem, w: Dictionary, off: Vector2) -> void :
	var r: = Rect2(w.r.position + off, w.r.size)
	var dn: = _down == str(w.id)
	var empty: = bool(w.empty)
	var fill: = Color(0.16, 0.165, 0.18, 1.0) if dn else Color(0.03, 0.032, 0.04, 0.85)
	_box(ci, r, 7.0, fill)
	if empty:
		_dashed(ci, r, Color(1, 1, 1, 0.35))
		var hint: = str(w.hint)
		if hint == "":
			UiTheme.text(ci, Vector2(r.position.x * k, UiTheme.baseline(r.position.y * k, r.size.y * k, 18.0 * k)), "+", 18.0 * k, UiTheme.TEXT_OFF, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x * k)
		else:
			UiTheme.text(ci, Vector2(r.position.x * k, (r.position.y + 17.0) * k), "+", 16.0 * k, UiTheme.TEXT_OFF, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x * k)
			var hl: = _wrap(hint, 7.5, r.size.x - 4.0)
			for i in mini(2, hl.size()):
				var hw: = UiTheme.text_w(str(hl[i]), 7.5 * k, 400) / k
				_txt(ci, Vector2(r.position.x + (r.size.x - hw) * 0.5, r.position.y + 28.0 + i * 9.0), str(hl[i]), 7.5, UiTheme.TEXT_OFF)
		return
	_box(ci, r, 7.0, Color(0, 0, 0, 0), Color(1, 1, 1, 0.3), 0.75)
	var tex: Texture2D = w.get("tex")
	var inset: = r.size.x * 0.1
	var mod: = Color(1, 1, 1, 0.55 if bool(w.dis) else 1.0)
	if tex:
		ci.draw_texture_rect(tex, Rect2((r.position + Vector2(inset, inset)) * k, (r.size - Vector2(inset, inset) * 2.0) * k), false, mod)
	else:
		UiTheme.text(ci, Vector2(r.position.x * k, UiTheme.baseline(r.position.y * k, r.size.y * k, 10.0 * k)), "?", 10.0 * k, UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x * k)
	if bool(w.get("weapon", false)):
		_box(ci, Rect2(r.position.x + 2.0, r.end.y - 11.0, 12.0, 9.0), 2.0, Color(0, 0, 0, 0.75))
		_txt(ci, Vector2(r.position.x + 4.0, r.end.y - 3.5), "W", 7.0, UiTheme.TEXT, 800)
	var qty: = int(w.get("qty", -1))
	if qty >= 0:
		var qs: = str(qty)
		_txt(ci, Vector2(r.end.x - 3.0 - UiTheme.text_w(qs, 10.0 * k, 700) / k, r.end.y - 3.0), qs, 10.0, Color.WHITE if qty > 0 else WARN_RED, 700)
	var badge: = str(w.get("badge", ""))
	if badge != "":
		var bc: = Rect2(r.end.x - 13.0, r.position.y + 1.0, 12.0, 12.0)
		_box(ci, bc, 6.0, Color(0, 0, 0, 0.8), Color(1, 1, 1, 0.7), 0.75)
		UiTheme.text(ci, Vector2(bc.position.x * k, UiTheme.baseline(bc.position.y * k, bc.size.y * k, 8.0 * k)), badge, 8.0 * k, UiTheme.TEXT, 800, HORIZONTAL_ALIGNMENT_CENTER, bc.size.x * k)

func _dashed(ci: CanvasItem, r: Rect2, c: Color) -> void :
	var dl: = 4.0
	var gl: = 3.0
	var wpx: = maxf(1.0, 0.75 * k)
	var pts: = [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]
	for seg in pts:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var L: = a.distance_to(b)
		var dir: = (b - a) / L
		var s: = 3.0
		while s < L - 3.0:
			var e2: = minf(s + dl, L - 3.0)
			ci.draw_line((a + dir * s) * k, (a + dir * e2) * k, c, wpx)
			s += dl + gl


func _local(pos: Vector2) -> Vector2:
	return (pos - _win.position) / k

func _hit(pos: Vector2) -> Dictionary:
	var p: = _local(pos)
	if p.x < 0.0 or p.y < 0.0:
		return {"kind": "out"}
	if Rect2(_w - 8.0 - 36.0, 4.0, 36.0, 36.0).grow(3.0).has_point(p):
		return {"kind": "close", "id": "close"}
	if p.y >= TITLE_H and p.y < CONTENT_Y:
		var i: = clampi(int(p.x / (_w / TABS.size())), 0, TABS.size() - 1)
		return {"kind": "tab", "id": "tab:" + str(TABS[i][0])}
	if p.y >= _h - FOOT_H:
		if _btn_rect().grow(4.0).has_point(p):
			return {"kind": "btn", "id": "startstop"}
		return {"kind": "foot"}
	var key: = "pick" if not _pick.is_empty() else tab
	var cp: = Vector2(p.x, p.y - CONTENT_Y + float(_scroll[key]))
	for i in range(_items.size() - 1, -1, -1):
		var w: Dictionary = _items[i]
		if not w.has("id"):
			continue
		var r: Rect2 = w.r
		var g: = r.grow(6.0) if w.k == "slider" else r
		if g.has_point(cp):
			return {"kind": str(w.k), "id": str(w.id), "w": w, "cp": cp}
	return {"kind": "content"}

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		if not _pick.is_empty():
			_pick = {}
			_rebuild()
		else:
			close()
		get_viewport().set_input_as_handled()

func _panel_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_scroll_by(-40.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 40.0)
		panel.accept_event()
		return
	if ev is InputEventMouse:
		panel.accept_event()
		return
	if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		ev = ev.duplicate()
		ev.position += panel.position
	if ev is InputEventScreenTouch:
		panel.accept_event()
		if ev.pressed:
			if not _press.is_empty():
				return
			var h: = _hit(ev.position)
			var key: = "pick" if not _pick.is_empty() else tab
			_press = {"idx": ev.index, "pos": ev.position, "hit": h, "mode": "tap", "scroll0": float(_scroll[key])}
			if h.kind == "slider" and not bool(h.w.dis):
				_press.mode = "slider"
				_slide(h.w, h.cp.x)
			_down = str(h.get("id", ""))
			panel.queue_redraw()
			body.queue_redraw()
		elif not _press.is_empty() and int(_press.idx) == ev.index:
			_release(ev.position)
	elif ev is InputEventScreenDrag:
		panel.accept_event()
		if _press.is_empty() or int(_press.idx) != ev.index:
			return
		_move(ev.position)

func _move(pos: Vector2) -> void :
	var p: = _press
	var d: Vector2 = pos - p.pos
	if p.mode == "slider":
		_slide(p.hit.w, _local(pos).x)
		return
	if p.mode == "scroll":
		var key2: = "pick" if not _pick.is_empty() else tab
		_scroll[key2] = clampf(float(p.scroll0) - d.y / k, 0.0, maxf(0.0, _content_h - _view_h()))
		body.queue_redraw()
		panel.queue_redraw()
		return
	if d.length() > 10.0 * k:
		var hk: = str(p.hit.kind)
		if hk != "close" and hk != "tab" and hk != "btn" and hk != "foot" and hk != "out":
			p.mode = "scroll"
		else:
			p.mode = "none"
		_down = ""
		body.queue_redraw()
		panel.queue_redraw()

func _slide(w: Dictionary, css_x: float) -> void :
	var r: Rect2 = w.r
	var t: = clampf((css_x - (r.position.x + 8.0)) / maxf(1.0, r.size.x - 16.0), 0.0, 1.0)
	var lo: = float(w.min)
	var hi: = float(w.max)
	var st: = float(w.step)
	var v: = clampf(lo + round((hi - lo) * t / st) * st, lo, hi)
	if _drag_val.get("id", "") == str(w.id) and float(_drag_val.v) == v:
		return
	_drag_val = {"id": str(w.id), "v": v}
	_rebuild()

func _release(pos: Vector2) -> void :
	var p: = _press
	_press = {}
	_down = ""
	if p.mode == "slider":
		var v: = int(_drag_val.get("v", 0))
		var id: = str(_drag_val.get("id", ""))
		_drag_val = {}
		_commit_slider(id, v)
		_rebuild()
		return
	if p.mode == "tap":
		var h: = _hit(pos)
		if str(h.get("id", "")) == str(p.hit.get("id", "")) and h.get("id") != null:
			_tap(h)
	panel.queue_redraw()
	body.queue_redraw()

func _commit_slider(id: String, v: int) -> void :
	if id == "":
		return
	var parts: = id.split(":")
	match parts[0]:
		"cfg": brain.set_config({parts[1]: v})
		"appct": brain.set_ap(parts[1], {"thresholdPct": v})
		"apvig": brain.set_ap("vigor", {parts[1]: v})

func _tap(h: Dictionary) -> void :
	var id: = str(h.id)
	if id == "close":
		close()
		return
	if id.begins_with("tab:"):
		tab = id.substr(4)
		_pick = {}
		_rebuild()
		return
	if id == "startstop":
		if brain.running:
			brain.stop("sys.macro.end")
		else:
			brain.start()
		panel.queue_redraw()
		return
	if id.begins_with("pick:"):
		var a: = id.substr(5)
		if a == "cancel":
			_pick = {}
			_rebuild()
		else:
			_pick_act(a)
		return
	var parts: = id.split(":")
	match parts[0]:
		"cfg":
			var kk: = parts[1]
			brain.set_config({kk: not bool(brain.cfg[kk])})
		"speed":
			if not brain.running:
				_pick_speed()
		"apmaster":
			brain.ap_master_toggle()
		"apslot":
			_pick_ap(parts[1])
		"apen":
			brain.set_ap(parts[1], {"enabled": not bool(brain.ap[parts[1]].enabled), "userSet": true} if parts[1] in ["pill", "pillPur"] else {"enabled": not bool(brain.ap[parts[1]].enabled)})
		"apvig":
			brain.set_ap("vigor", {parts[1]: not bool(brain.ap.vigor[parts[1]])})
		"aptgt":
			brain.set_ap("petHp", {"target": parts[1]})
		"skillsbot":

			if root != null and root.has_method("open_window"):
				root.open_window("mastery", "bot")

func _scroll_by(dy: float) -> void :
	var key: = "pick" if not _pick.is_empty() else tab
	_scroll[key] = clampf(float(_scroll[key]) + dy, 0.0, maxf(0.0, _content_h - _view_h()))
	body.queue_redraw()
	panel.queue_redraw()


func _ring_update() -> void :
	if not visible or main == null or main.get("self_ent") == null or not (main is Node3D):
		return
	var se = main.self_ent
	var run: bool = brain.running
	var an = brain.anchor()
	var cx: float = an.x if an != null else round(float(se.bx) * 2.0) / 2.0
	var cz: float = an.y if an != null else round(float(se.bz) * 2.0) / 2.0
	var rad: float = 3.0 if brain.cfg.noLimit else float(brain.cfg.radiusU)
	var key: = "%s|%s|%s|%d" % [cx, cz, rad, int(run)]
	if key == _ring_key and _ring != null and _ring.visible:
		return
	_ring_key = key
	if _ring == null:
		_ring = MeshInstance3D.new()
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m: = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.no_depth_test = false
		_ring.material_override = m
		_ring.mesh = ImmediateMesh.new()
		(main as Node3D).add_child(_ring)
		_ring.top_level = true
	var col: = RUN_GREEN if run else Color("#3a9e52")
	var y0: float = float(se.by) if se.get("by") != null and not is_nan(float(se.by)) else 0.0
	var im: ImmediateMesh = _ring.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)

	_ring_band(im, cx, cz, rad - 0.4, rad + 0.4, y0, 0.25, Color(col, 0.85 if run else 0.5))
	var n: = 8
	var r_in: = 0.3
	var r_out: = rad - 0.4 - 0.3
	for i in n - 1:
		var a: = r_in + (r_out - r_in) * i / (n - 1)
		var b: = r_in + (r_out - r_in) * (i + 1) / (n - 1)
		_ring_band(im, cx, cz, a, b, y0, 0.2, Color(col, 0.18 if run else 0.1))
	im.surface_end()
	_ring.visible = true

func _ring_band(im: ImmediateMesh, cx: float, cz: float, r0: float, r1: float, y0: float, lift: float, c: Color) -> void :
	var nav = main.get("nav")
	var seg: = 96
	var prev: Array = []
	var py0: = y0
	var py1: = y0
	for s in seg + 1:
		var a: = float(s) / seg * TAU
		var x0: = cx + sin(a) * r0
		var z0: = cz + cos(a) * r0
		var x1: = cx + sin(a) * r1
		var z1: = cz + cos(a) * r1
		if nav:
			py0 = nav.sample_y(x0, z0, py0)
			py1 = nav.sample_y(x1, z1, py1)
		var v0: = Vector3(x0, py0 + lift, - z0)
		var v1: = Vector3(x1, py1 + lift, - z1)
		if not prev.is_empty():
			for v in [prev[0], prev[1], v1, prev[0], v1, v0]:
				im.surface_set_color(c)
				im.surface_add_vertex(v)
		prev = [v0, v1]

func _exit_tree() -> void :
	if _ring and is_instance_valid(_ring):
		_ring.queue_free()


var _p20p_icons: = {}

func _p20p_draw_chip(ci: CanvasItem, w: Dictionary, off: Vector2) -> void :
	var r: = Rect2(w.r.position + off, w.r.size)
	var on: = bool(w.get("on", false))
	var dis: = bool(w.get("dis", false))
	var dn: = _down == str(w.id)
	var fill: = Color(0.92, 0.92, 0.94, 0.5 if dis else 0.95) if on else (Color(0.18, 0.185, 0.2, 0.95) if dn else Color(0.06, 0.064, 0.072, 0.9))
	_box(ci, r, 6.0, fill, Color(1, 1, 1, 0.25 if dis else 0.5), 0.75)
	if str(w.k) == "ichip":
		var path: = str(w.get("icon", ""))
		if not _p20p_icons.has(path):
			_p20p_icons[path] = load(path) if ResourceLoader.exists(path) else null
		var tex: Texture2D = _p20p_icons[path]
		var sz: = r.size.y - 4.0
		if tex:
			ci.draw_texture_rect(tex, Rect2((Vector2(r.get_center().x - sz * 0.5, r.position.y + 2.0)) * k, Vector2(sz, sz) * k), false, Color(1, 1, 1, 1.0 if on else 0.35))
		return
	var fs: = 9.5 if bool(w.get("small", false)) else 10.5
	var col: = Color(0.05, 0.055, 0.065) if on else (UiTheme.TEXT_OFF if dis else UiTheme.TEXT)
	var lab: = str(w.get("label", ""))
	UiTheme.text(ci, Vector2(r.position.x * k, UiTheme.baseline(r.position.y * k, r.size.y * k, fs * k)), lab, fs * k, col, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x * k)
