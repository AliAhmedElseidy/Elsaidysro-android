extends Control














const SLOTS: = 5
const IDX0: = 101
const LONG_MS: = 600.0
const DISC: = Color(0.04, 0.047, 0.063, 0.38)
const DISC_FILLED: = Color8(30, 40, 60, 170)
const RIM: = Color(1, 1, 1, 0.45)
const RIM_EMPTY: = Color(1, 1, 1, 0.16)
const ICON_CROP: = 0.92

var root = null
var _press: = {}
var _drag_off: = Vector2.ZERO
var _circ: PackedVector2Array = PackedVector2Array()
var _font: Font = null
var _acc: = 0.0

func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	for i in 48:
		var a: = TAU * i / 48.0
		_circ.append(Vector2(cos(a), sin(a)))
	set_process(true)


func _main():
	return root.get("main") if root != null else null

func _hud():
	var m = _main()
	return m.get("hud") if m != null else null

func _store():
	return load("res://scripts/settings_store.gd").instance

func _k() -> float:
	var h = _hud()
	return float(h._k()) if h != null and h.has_method("_k") else 1.0

func vertical() -> bool:
	var s = _store()
	return s != null and bool(s.get_value("short_bar_vert"))

func entries() -> Array:
	var m = _main()
	var hb = m.get("hotbar") if m != null else null
	var ex: Array = hb.get("extra", []) if hb is Dictionary and hb.get("extra") is Array else []
	var out: Array = []
	for i in SLOTS:
		out.append(ex[i] if i < ex.size() else null)
	return out

func set_entry(i: int, entry) -> void :
	var m = _main()
	if m == null or i < 0 or i >= SLOTS:
		return
	var hb: Dictionary = m.hotbar if m.get("hotbar") is Dictionary else {}
	var ex: Array = hb.get("extra", []) if hb.get("extra") is Array else []
	while ex.size() < 10:
		ex.append(null)
	ex[i] = entry
	hb["extra"] = ex
	m.hotbar = hb
	if root != null:
		root.set("_hotbar_save_at", Time.get_ticks_msec() + 1500.0)
	queue_redraw()


func _r() -> float:
	return 29.0 * _k()

func _gap() -> float:
	return 8.0 * _k()

func _btn() -> float:
	return 16.0 * _k()

func bar_size() -> Vector2:
	var along: = _btn() + _gap() + SLOTS * 2.0 * _r() + (SLOTS - 1) * _gap() + _gap() + _btn()
	var across: = 2.0 * _r()
	return Vector2(across, along) if vertical() else Vector2(along, across)


func _layout() -> Dictionary:
	var v: = vertical()
	var b: = _btn()
	var r: = _r()
	var across: = 2.0 * r
	var pos: = 0.0
	var grip: = Rect2(Vector2((across - b) * 0.5, 0.0), Vector2(b, b)) if v else Rect2(Vector2(0.0, (across - b) * 0.5), Vector2(b, b))
	pos = b + _gap()
	var cs: Array = []
	for i in SLOTS:
		var c: = pos + r
		cs.append(Vector2(r, c) if v else Vector2(c, r))
		pos += 2.0 * r + _gap()
	var turn: = Rect2(Vector2((across - b) * 0.5, pos), Vector2(b, b)) if v else Rect2(Vector2(pos, (across - b) * 0.5), Vector2(b, b))
	return {"grip": grip, "slots": cs, "turn": turn}

func place() -> void :
	var s = _store()
	var vp: = get_viewport_rect().size
	var sz: = bar_size()
	size = sz
	var fx: = float(s.get_value("short_bar_x")) if s != null else 0.5
	var fy: = float(s.get_value("short_bar_y")) if s != null else 0.35
	position = Vector2(clampf(fx * vp.x - sz.x * 0.5, 0.0, maxf(0.0, vp.x - sz.x)), clampf(fy * vp.y - sz.y * 0.5, 0.0, maxf(0.0, vp.y - sz.y)))
	queue_redraw()


func targets() -> Array:
	var out: Array = []
	var s = _store()
	if s == null or not bool(s.get_value("short_bar")):
		return out
	if size.x <= 0.0:
		place()
	var L: = _layout()
	for i in SLOTS:
		out.append([global_position + (L.slots[i] as Vector2), _r(), 0, IDX0 + i])
	return out


func _process(dt: float) -> void :
	_acc += dt
	if visible:
		p212_cd_tick()
	if _acc < 0.25:
		if not _press.is_empty() and str(_press.get("what", "")) == "slot" and not bool(_press.get("long_done", false))\
		and Time.get_ticks_msec() - float(_press.at) >= LONG_MS:
			_long_press(int(_press.idx))
		return
	_acc = 0.0
	var s = _store()
	var top = root.get("top") if root != null else null
	var want: bool = s != null and bool(s.get_value("short_bar")) and top != null and is_instance_valid(top) and top.visible
	if want != visible:
		visible = want
		if want:
			place()
	if visible:
		queue_redraw()


func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.pressed and _press.is_empty():
			_press = {"what": _hit(ev.position), "at": Time.get_ticks_msec(), "pos": ev.position, "touch": ev.index}
			var w: = str(_press.what)
			if w.begins_with("slot:"):
				_press["what"] = "slot"
				_press["idx"] = int(w.substr(5))
			elif w == "grip":
				_drag_off = ev.position
			queue_redraw()
		elif not ev.pressed and not _press.is_empty() and int(_press.touch) == ev.index:
			var p: = _press
			_press = {}
			_release(p, ev.position)
			queue_redraw()
	elif ev is InputEventScreenDrag:
		accept_event()
		if not _press.is_empty() and int(_press.touch) == ev.index and str(_press.what) == "grip":
			var vp: = get_viewport_rect().size
			var np: Vector2 = position + ev.position - _drag_off
			position = Vector2(clampf(np.x, 0.0, maxf(0.0, vp.x - size.x)), clampf(np.y, 0.0, maxf(0.0, vp.y - size.y)))

func _hit(p: Vector2) -> String:
	var L: = _layout()
	var pad: = 4.0 * _k()
	if (L.grip as Rect2).grow(pad * 2.0).has_point(p):
		return "grip"
	if (L.turn as Rect2).grow(pad * 2.0).has_point(p):
		return "turn"
	for i in SLOTS:
		if (L.slots[i] as Vector2).distance_to(p) <= _r() + pad:
			return "slot:%d" % i
	return ""

func _release(p: Dictionary, at: Vector2) -> void :
	var s = _store()
	match str(p.what):
		"grip":
			var vp: = get_viewport_rect().size
			if s != null and vp.x > 0.0 and vp.y > 0.0:
				var c: = position + size * 0.5
				s.set_value("short_bar_x", clampf(c.x / vp.x, 0.0, 1.0))
				s.set_value("short_bar_y", clampf(c.y / vp.y, 0.0, 1.0))
		"turn":
			if s != null:
				s.set_value("short_bar_vert", not vertical())
			place()
		"slot":
			if bool(p.get("long_done", false)) or (at - (p.pos as Vector2)).length() > 14.0 * _k():
				return
			var e = entries()[int(p.idx)]
			if e is Dictionary:
				var m = _main()
				if m != null and m.has_method("p212_use_entry"):
					m.p212_use_entry(e)
			else:
				open_pick(int(p.idx), "pick")

func _long_press(i: int) -> void :
	_press["long_done"] = true
	if entries()[i] is Dictionary:
		open_pick(i, "menu")
	else:
		open_pick(i, "pick")

func open_pick(i: int, md: String) -> void :
	if root == null:
		return
	var pk = load("res://scripts/ui/short_bar_pick.gd").new()
	pk.bar = self
	pk.slot = i
	pk.mode = md
	pk.menu_at = global_position + (_layout().slots[i] as Vector2)
	root.add_child(pk)


func _icon_of(e: Dictionary) -> Texture2D:
	var m = _main()
	if m == null:
		return null
	var key: = ""
	match str(e.get("kind", "")):
		"skill":
			var sg: Dictionary = m.get_script().SKILLG if m.get_script() != null else {}
			key = str(sg.get(str(e.get("groupId", "")), {}).get("icon", ""))
		"item":
			var ic: Dictionary = m.get_script().ITEMIC if m.get_script() != null else {}
			key = str(ic.get(p214_item_id(e), {}).get("icon", ""))
		"action":
			var aid: = str(e.get("actionId", ""))
			key = {"autoPotion": "act_autopotion", "petAttack": "act_pet_attack", "petFollow": "act_pet_follow"}.get(aid, "act_" + aid)
	var t: Texture2D = m._icon(key) if key != "" and m.has_method("_icon") else null
	if t == null and str(e.get("kind", "")) == "item":
		t = load("res://scripts/ui/item_db.gd").icon_tex(p214_item_id(e))
	return t

func _circle_icon(tex: Texture2D, c: Vector2, rad: float, mod: = Color.WHITE) -> void :
	var pts: = PackedVector2Array()
	var uvs: = PackedVector2Array()
	pts.resize(48)
	uvs.resize(48)
	for i in 48:
		pts[i] = c + _circ[i] * rad
		uvs[i] = Vector2(0.5, 0.5) + _circ[i] * (0.5 * ICON_CROP)
	draw_polygon(pts, PackedColorArray([mod]), uvs, tex)

func _draw() -> void :
	var L: = _layout()
	var k: = _k()
	var r: = _r()
	var es: = entries()
	var m = _main()
	var h = _hud()

	var g: Rect2 = L.grip
	draw_rect(g, Color(0, 0, 0, 0.35))
	for j in 3:
		var t: = (float(j) + 1.0) / 4.0
		if vertical():
			draw_line(g.position + Vector2(g.size.x * 0.2, g.size.y * t), g.position + Vector2(g.size.x * 0.8, g.size.y * t), Color(1, 1, 1, 0.7), 1.5 * k)
		else:
			draw_line(g.position + Vector2(g.size.x * t, g.size.y * 0.2), g.position + Vector2(g.size.x * t, g.size.y * 0.8), Color(1, 1, 1, 0.7), 1.5 * k)
	var tr: Rect2 = L.turn
	var tc: = tr.get_center()
	draw_circle(tc, tr.size.x * 0.5, Color(0, 0, 0, 0.35))
	draw_arc(tc, tr.size.x * 0.3, 0.3, TAU - 0.9, 20, Color(1, 1, 1, 0.75), 1.5 * k, true)
	for i in SLOTS:
		var c: Vector2 = L.slots[i]
		var e = es[i]
		var filled: = e is Dictionary
		draw_circle(c, r, DISC_FILLED if filled else DISC)
		if filled:
			var tex: = _icon_of(e)
			if tex != null:
				_circle_icon(tex, c, r - 1.0, Color(1, 1, 1, 0.92))
			if p212_grey(e, m, h):
				draw_circle(c, r, Color(0, 0, 0, 0.58))
			if str(e.get("kind", "")) == "item" and m != null and m.has_method("_item_count"):
				var n: = int(m._item_count(str(e.get("itemDefId", ""))))
				draw_string(_font, c + Vector2(r * 0.15, r * 0.9), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, int(12.0 * k), Color.WHITE)
			if p212_cd_draw(e, c, r, h):
				continue
		else:
			var fs2: = int(18.0 * k)
			var w2: = _font.get_string_size("+", HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
			draw_string(_font, c + Vector2( - w2 * 0.5, fs2 * 0.35), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1, 1, 1, 0.3))
		var down: bool = not _press.is_empty() and str(_press.get("what", "")) == "slot" and int(_press.get("idx", -1)) == i
		draw_arc(c, r - 0.75, 0, TAU, 48, Color(1, 1, 1, 0.9) if down else (RIM if filled else RIM_EMPTY), 1.5 if filled else 1.0, true)





var p212_cd_sig: = ""
var p212_cd_at: = 0.0

func p212_grey(e: Dictionary, m, h) -> bool:
	if m == null:
		return false
	var kind: = str(e.get("kind", ""))
	if kind == "item" or kind == "action":
		if m.has_method("p24v_missing") and bool(m.p24v_missing(e)):
			return true
		if m.has_method("p77_ap_off") and bool(m.p77_ap_off(e)):
			return true
	if kind != "skill":
		return false
	if h != null and (bool(h.get("mounted")) or bool(h.get("p49_cc"))):
		return true
	var se = m.get("self_ent")
	return se != null and is_instance_valid(se) and bool(se.get("dead"))

func p212_cd_draw(e: Dictionary, c: Vector2, r: float, h) -> bool:
	var lf: = int(18.0 * _k())
	var IC = load("res://scripts/ui/item_cd.gd")
	if str(e.get("kind", "")) == "item":
		var st: Array = IC.state_of(e.get("itemDefId"))
		if float(st[0]) <= 0.0:
			return false
		IC.draw(self, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), st, _font, lf * 0.95, true)
		return false
	if str(e.get("kind", "")) != "skill" or h == null or not (h.get("cooldowns") is Dictionary):
		return false
	var rem: = float(h.cooldowns.get(str(e.get("groupId", "")), 0.0)) - Time.get_ticks_msec()
	if rem <= 0.0:
		return false
	var txt: = ("%.0f" if rem > 10000.0 else "%.1f") % (rem / 1000.0)
	draw_circle(c, r, Color(0, 0, 0, 0.55))
	var size: = int(lf * 0.85)
	var w: = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p: Vector2 = c + Vector2(0, lf * 0.3) - Vector2(w * 0.5, 0)
	draw_string_outline(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.8))
	draw_string(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)
	draw_arc(c, r - 1.0, 0, TAU, 48, Color(1, 1, 1, 0.9), 2.5, true)
	return true


func p212_cd_tick() -> void :
	var now: = Time.get_ticks_msec()
	if now < p212_cd_at:
		return
	p212_cd_at = now + 33.0
	var h = _hud()
	var IC = load("res://scripts/ui/item_cd.gd")
	var sig: = ""
	for e in entries():
		if not (e is Dictionary):
			continue
		if str(e.get("kind", "")) == "skill" and h != null and h.get("cooldowns") is Dictionary:
			var rem: = float(h.cooldowns.get(str(e.get("groupId", "")), 0.0)) - now
			if rem > 0.0:
				sig += "s%d|" % int(rem / 100.0)
		elif str(e.get("kind", "")) == "item":
			var st: Array = IC.state_of(e.get("itemDefId"))
			if float(st[0]) > 0.0:
				sig += "i%d|" % int(float(st[1]) * 200.0)
	if sig != p212_cd_sig:
		p212_cd_sig = sig
		queue_redraw()



static func p214_item_id(e: Dictionary) -> String:
	for kk in ["itemDefId", "itemId", "defId", "id"]:
		var v = e.get(kk)
		if v != null and str(v) != "" and str(v) != "<null>":
			return str(v)
	return ""




func _has_point(p: Vector2) -> bool:
	return _hit(p) != ""
