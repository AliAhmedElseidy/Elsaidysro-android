extends Control














signal closed

const Db: = preload("res://scripts/ui/item_db.gd")
const Npc: = preload("res://scripts/ui/shop_npc.gd")

const HEAD_H: = 46.0
const C_BACK: = Color(0.02, 0.022, 0.026, 0.86)
const C_FRAME: = Color(0.05, 0.052, 0.058, 0.975)
const C_HEAD_A: = Color(0.12, 0.122, 0.13, 0.92)
const C_HEAD_B: = Color(0.055, 0.056, 0.062, 0.92)
const C_DARK: = Color(0, 0, 0, 0.35)
const C_LINE: = Color(1, 1, 1, 0.55)
const C_LINE_S: = Color(1, 1, 1, 0.28)
const C_TEXT: = UiTheme.TEXT
const C_DIM: = UiTheme.TEXT_DIM
const C_BAD: = Color("#ff8a70")
const C_GREEN: = Color("#9fe07a")
const C_PRIMARY: = Color(0.88, 0.885, 0.9)
const C_PRIMARY_T: = Color(0.06, 0.065, 0.075)
const C_ARMED_A: = Color("#e0896b")
const C_ARMED_B: = Color("#8e3a22")
const C_ARMED_BORDER: = Color("#ffb89c")

var root = null
var k: = 2.0
var sent_log: Array = []
var toasts: Array = []

var _css: = Vector2(820, 360)
var _fr: = Rect2()
var _body: = Rect2()
var _surf: = {}
var _hits: = {}
var _scroll: = {}
var _press: = {}
var _down: = ""
var _down_v = null
var _vel: = 0.0
var _fling: = ""
var _sb: = {}
var _dirty: = false

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)
	get_viewport().size_changed.connect(_relayout)


func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["joy", "combat", "chat"]

func _has_point(_p: Vector2) -> bool:
	return visible

func _add_surface(name: String, draw_cb: Callable) -> Control:
	var c: = Control.new()
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect( func():
		_hits[name] = []
		draw_cb.call(c))
	add_child(c)
	_surf[name] = c
	_scroll[name] = {"s": 0.0, "max": 0.0, "axis": "y"}
	return c

func _place_surface(name: String, css: Rect2) -> void :
	var c: Control = _surf[name]
	c.position = css.position * k
	c.size = css.size * k

func _redraw() -> void :
	if not visible:
		return
	queue_redraw()
	for n in _surf:
		_surf[n].queue_redraw()


func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	_css = get_viewport_rect().size / k
	var ins: = UiTheme.p_ins_span(get_viewport(), 0.0, _css.y)
	var l: = maxf(8.0, ins.position.x)
	var t: = maxf(6.0, ins.position.y)
	var r: = maxf(8.0, ins.size.x)
	var b: = maxf(6.0, ins.size.y)
	_fr = Rect2(l, t, _css.x - l - r, _css.y - t - b)
	_body = Rect2(_fr.position.x + 1.0, _fr.position.y + 1.0 + HEAD_H + 1.0, _fr.size.x - 2.0, _fr.size.y - 2.0 - HEAD_H - 1.0)
	_layout_body()
	_redraw()

func _layout_body() -> void :
	pass

func _right_w() -> float:
	return clampf(_body.size.x * 0.36, 250.0, 330.0)


func _r(css: Rect2) -> Rect2:
	return Rect2(css.position * k, css.size * k)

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


func _box(ci: CanvasItem, r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0), bw: = 1.0) -> void :
	_sbox(fill, border, radius * k, (maxf(1.0, bw * k * 0.5) if border.a > 0.0 else 0.0)).draw(ci.get_canvas_item(), r)

func _vgrad(ci: CanvasItem, r: Rect2, a: Color, b: Color, radius: = 0.0) -> void :
	if radius > 0.0:
		_box(ci, r, radius, a.lerp(b, 0.5))
		var n: = 4
		for i in n:
			var t0: = float(i) / n
			var sub: = Rect2(r.position.x + radius * k * 0.3, r.position.y + r.size.y * t0, r.size.x - radius * k * 0.6, r.size.y / n + 0.5)
			ci.draw_rect(sub.intersection(r.grow( - radius * k * 0.3)), a.lerp(b, t0 + 0.5 / n))
		return
	var m: = 6
	for i in m:
		var t: = float(i) / m
		ci.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * t, r.size.x, r.size.y / m + 0.5), a.lerp(b, t + 0.5 / m))


func _t(ci: CanvasItem, pos: Vector2, s: String, size: float, col: Color, weight: = 400, spacing: = 0.0, shadow: = false) -> float:
	if spacing <= 0.0:
		UiTheme.text(ci, pos, s, size * k, col, weight, HORIZONTAL_ALIGNMENT_LEFT, -1.0, shadow)
		return UiTheme.text_w(s, size * k, weight)
	var x: = pos.x
	for ch in s:
		UiTheme.text(ci, Vector2(x, pos.y), ch, size * k, col, weight, HORIZONTAL_ALIGNMENT_LEFT, -1.0, shadow)
		x += UiTheme.text_w(ch, size * k, weight) + spacing * k
	return x - pos.x - spacing * k


func _tw(s: String, size: float, weight: = 400, spacing: = 0.0) -> float:
	var w: = UiTheme.text_w(s, size * k, weight)
	if spacing > 0.0 and s.length() > 1:
		w += spacing * k * (s.length() - 1)
	return w


func _tc(ci: CanvasItem, r: Rect2, s: String, size: float, col: Color, weight: = 400, spacing: = 0.0) -> void :
	var w: = _tw(s, size, weight, spacing)
	_t(ci, Vector2(r.get_center().x - w * 0.5, UiTheme.baseline(r.position.y, r.size.y, size * k)), s, size, col, weight, spacing)

func _ellipsis(s: String, size: float, weight: int, maxw: float) -> String:
	if _tw(s, size, weight) <= maxw:
		return s
	var t: = s
	while t.length() > 1 and _tw(t + "…", size, weight) > maxw:
		t = t.substr(0, t.length() - 1)
	return t + "…"

func _wrap(s: String, size: float, w: float, weight: = 400) -> PackedStringArray:
	var out: = PackedStringArray()
	var cur: = ""
	for word in s.split(" "):
		var t: = word if cur == "" else cur + " " + word
		if cur != "" and _tw(t, size, weight) > w:
			out.append(cur)
			cur = word
		else:
			cur = t
	out.append(cur)
	return out


func _coin(ci: CanvasItem, c: Vector2, d: float) -> void :
	var r: = d * 0.5 * k
	ci.draw_circle(c, r + maxf(1.0, 0.5 * k), Color(0, 0, 0, 0.5))
	ci.draw_circle(c, r, Color(0.62, 0.64, 0.68))
	ci.draw_circle(c - Vector2(r, r) * 0.18, r * 0.72, Color(0.8, 0.81, 0.84))
	ci.draw_circle(c - Vector2(r, r) * 0.3, r * 0.34, Color(0.97, 0.97, 0.98))


func _fade_bottom(ci: Control, name: String) -> void :
	var sc: Dictionary = _scroll[name]
	if float(sc.max) <= 0.5 or float(sc.s) >= float(sc.max) - 0.5:
		return
	var h: = 16.0 * k
	var n: = 8
	for i in n:
		var c: = C_FRAME
		c.a = C_FRAME.a * float(i + 1) / n
		ci.draw_rect(Rect2(0, ci.size.y - h + h * i / n, ci.size.x, h / n + 0.5), c)

func _hit_push(surface: String, r: Rect2, act: String, v = null) -> void :
	if not _hits.has(surface):
		_hits[surface] = []
	_hits[surface].append([r, act, v])


func _button(ci: CanvasItem, surface: String, r: Rect2, label: String, act: String, v = null, style: = "", enabled: = true, size: = 13.0, weight: = 700, spacing: = 0.0, radius: = 6.0) -> void :
	var down: = enabled and _down == act and str(_down_v) == str(v)
	if p167_button(ci, surface, r, label, act, v, style, enabled, size, weight, down):
		return
	var fill: = C_DARK
	var border: = Color(1, 1, 1, 0.6)
	var tcol: = C_TEXT
	match style:
		"primary":
			fill = C_PRIMARY if not down else Color(1, 1, 1)
			border = Color(1, 1, 1, 0.95)
			tcol = C_PRIMARY_T
		"sell":
			fill = Color(0.74, 0.745, 0.76) if not down else Color(0.9, 0.9, 0.92)
			border = Color(1, 1, 1, 0.9)
			tcol = C_PRIMARY_T
		"armed":
			fill = C_ARMED_B
			border = C_ARMED_BORDER
			tcol = Color.WHITE
		"step":
			fill = Color(0, 0, 0, 0.45)
		"quick":
			border = Color(1, 1, 1, 0.45)
		"tab":
			fill = Color(0, 0, 0, 0.35)
			border = Color(0, 0, 0, 0)
			tcol = C_DIM
		"tabon":
			fill = C_PRIMARY
			border = Color(0, 0, 0, 0)
			tcol = C_PRIMARY_T
		"chip":
			border = Color(1, 1, 1, 0.45)
			tcol = C_DIM
		"chipon":
			fill = Color(1, 1, 1, 0.16)
			border = Color(1, 1, 1, 0.95)
		"x":
			border = Color(1, 1, 1, 0.5)
	if down and style not in ["primary", "sell", "tabon"]:
		fill = Color(1, 1, 1, 0.14)
	if not enabled:
		var a: = 0.35 if style == "step" else 0.45
		fill.a *= a
		border.a *= a
		tcol.a *= a
	if style == "armed":
		_box(ci, r, radius, C_ARMED_B, border, 1.0)
		_vgrad(ci, r.grow(-1.0), C_ARMED_A, C_ARMED_B if not down else C_ARMED_A, radius)
	elif style in ["tab", "tabon"]:
		ci.draw_rect(r, fill)
	else:
		_box(ci, r, radius, fill, border, 1.0)
	_tc(ci, r, label, size, tcol, weight, spacing)
	if enabled:
		_hit_push(surface, r, act, v)


func _icon_box(ci: CanvasItem, r: Rect2, item_id: String, qty: int, plus: int) -> void :
	var seal: = Db.seal(item_id)
	var sc: Color = Db.SEAL_COLOR.get(str(seal[0]), Color(1, 1, 1, 0.35)) if not seal.is_empty() else Color(1, 1, 1, 0.35)
	_box(ci, r, 4.0, Color(0, 0, 0, 0.5), sc, 1.0 if seal.is_empty() else 3.0)
	var tex: = Db.icon_tex(item_id, _gender())
	if tex:
		ci.draw_texture_rect(tex, r.grow(-1.0 * k), false)
	if Db.p18l_glow(ci, r, item_id):
		set_meta("p18l_sox", true)
		if not is_processing():
			set_process(true)
	elif not seal.is_empty():
		_box(ci, r, 4.0, Color(0, 0, 0, 0), sc, 3.0)
	if plus > 0:
		_t(ci, r.position + Vector2(2.0 * k, (1.0 + 11.0) * k), "+%d" % plus, 13.0, C_GREEN, 800, 0.0, true)
	if qty > 1:
		var qs: = Db.num(qty)
		_t(ci, Vector2(r.end.x - 2.0 * k - _tw(qs, 13.0, 800), r.end.y - 2.0 * k), qs, 13.0, Color.WHITE, 800, 0.0, true)

func _gender() -> String:
	var m = root.get("main") if root != null else null
	if m != null and m.get("self_info") is Dictionary:
		return str(m.self_info.get("gender", "male"))
	return "male"


func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var sname: = _surface_at(ev.position)
			if sname != "":
				_scroll_by(sname, (-60.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 60.0))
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
			_vel = 0.0
			_fling = ""
			var h: = _hit(ev.position)
			_press = {"idx": ev.index, "pos": ev.position, "act": h[0], "v": h[1], "rect": _hit_rect(ev.position), "surf": _surface_at(ev.position), 
				"s0": 0.0, "moved": false, "last": ev.position, "lt": Time.get_ticks_msec()}
			if _press.surf != "":
				_press.s0 = float(_scroll[_press.surf].s)
			_set_down(str(h[0]), h[1])
		elif not _press.is_empty() and int(_press.idx) == ev.index:
			var p: = _press
			_press = {}
			_set_down("", null)
			if p.has("pcd"):
				p_pcd_end(p, ev.position)
				_release_hold()
				return
			if bool(p.moved):
				if p.surf != "" and absf(_vel) > 60.0 and Time.get_ticks_msec() - int(p.lt) < 80:
					_fling = p.surf
					set_process(true)
				else:
					_vel = 0.0
				_release_hold()
				return


			if str(p.act) != "" and (p.rect as Rect2).grow(2.0 * k).has_point(ev.position):
				_action(str(p.act), p.v)
			elif str(p.act) == "" and not _in_frame(ev.position) and not _in_frame(p.pos):
				_backdrop()
			_release_hold()
	elif ev is InputEventScreenDrag:
		accept_event()
		if _press.is_empty() or int(_press.idx) != ev.index:
			return
		var d: Vector2 = ev.position - _press.pos
		if p_pcd_move(ev.position, d):
			return
		if not bool(_press.moved) and d.length() > 10.0 * k:
			_press.moved = true
			_set_down("", null)
		if bool(_press.moved) and str(_press.surf) != "":
			var sname: String = _press.surf
			var ax: String = _scroll[sname].axis
			var dd: float = (d.x if ax == "x" else d.y) / k
			var now: = Time.get_ticks_msec()
			var dt: = maxf(1.0, now - float(_press.lt))
			var step: float = ((ev.position - _press.last) as Vector2).x if ax == "x" else ((ev.position - _press.last) as Vector2).y
			_vel = lerpf(_vel, - (step / k) / (dt / 1000.0), 0.5)
			_press.last = ev.position
			_press.lt = now
			_scroll_to(sname, float(_press.s0) - dd)



func _hold() -> bool:
	if _press.is_empty():
		return false
	_dirty = true
	return true

func _release_hold() -> void :
	if _dirty:
		_dirty = false
		_changed()

func _changed() -> void :
	_redraw()

func _hit_rect(pos: Vector2) -> Rect2:
	for n in _surf:
		var c: Control = _surf[n]
		if not c.visible or not Rect2(c.position, c.size).has_point(pos):
			continue
		for h in _hits.get(n, []):
			if (h[0] as Rect2).has_point(pos - c.position):
				return Rect2((h[0] as Rect2).position + c.position, (h[0] as Rect2).size)
	for h in _hits.get("", []):
		if (h[0] as Rect2).has_point(pos):
			return h[0]
	return Rect2()

func _set_down(act: String, v) -> void :
	if act == _down and str(v) == str(_down_v):
		return
	_down = act
	_down_v = v
	_redraw()

func _process(dt: float) -> void :
	var sox: = bool(get_meta("p18l_sox", false))
	if sox and not visible:
		sox = false
		set_meta("p18l_sox", false)
	if sox:
		var now: = Time.get_ticks_msec()
		if now >= int(get_meta("p18l_sox_at", 0)):
			set_meta("p18l_sox", false)
			set_meta("p18l_sox_at", now + 40)
			_redraw()
	if _fling == "" or absf(_vel) <= 0.0:
		_fling = ""
		if not sox:
			set_process(false)
		return
	_vel *= exp( - dt * 3.2)
	if absf(_vel) < 25.0:
		_vel = 0.0
	var before: = float(_scroll[_fling].s)
	_scroll_to(_fling, before + _vel * dt)
	if is_equal_approx(before, float(_scroll[_fling].s)):
		_vel = 0.0

func _scroll_by(name: String, d: float) -> void :
	_scroll_to(name, float(_scroll[name].s) + d)

func _scroll_to(name: String, s: float) -> void :
	var sc: Dictionary = _scroll[name]
	var ns: = clampf(s, 0.0, maxf(0.0, float(sc.max)))
	if not is_equal_approx(ns, float(sc.s)):
		sc.s = ns
		_surf[name].queue_redraw()

func _surface_at(pos: Vector2) -> String:
	for n in _surf:
		var c: Control = _surf[n]
		if c.visible and Rect2(c.position, c.size).has_point(pos) and float(_scroll[n].max) > 0.5:
			return n
	return ""

func _in_frame(pos: Vector2) -> bool:
	return _r(_fr).has_point(pos)


func _hit(pos: Vector2) -> Array:
	for n in _surf:
		var c: Control = _surf[n]
		if not c.visible or not Rect2(c.position, c.size).has_point(pos):
			continue
		for h in _hits.get(n, []):
			if (h[0] as Rect2).has_point(pos - c.position):
				return [h[1], h[2]]
	for h in _hits.get("", []):
		if (h[0] as Rect2).has_point(pos):
			return [h[1], h[2]]
	return ["", null]

func _action(_act: String, _v) -> void :
	pass

func _backdrop() -> void :
	pass

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func close() -> void :
	pass


func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d])
	if sent_log.size() > 32:
		sent_log.pop_front()
	var net: = get_node_or_null("/root/Net")
	if net:
		net.send(t, d)

func _toast(msg: String) -> void :
	toasts.append(msg)
	if root != null and root.has_method("toast"):
		root.toast(msg, 2.6)


func _main():
	return root.get("main") if root != null else null

func _self_info() -> Dictionary:
	var m = _main()
	return m.self_info if m != null and m.get("self_info") is Dictionary else {}


func _root_inv():
	return root.get("inventory") if root != null else null





func p167_button(ci: CanvasItem, surface: String, r: Rect2, label: String, act: String, v, style: String, enabled: bool, size: float, weight: int, down: bool) -> bool:
	var OSk = load("res://scripts/ui/orig_skin.gd")
	if OSk.tex("common/com_button") == null:
		return false
	if style == "x":
		var cs: = minf(r.size.x, r.size.y) * 0.7
		if not OSk.art_button(ci, Rect2(r.get_center() - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), "common/com_windowclose", down):
			return false
		if enabled:
			_hit_push(surface, p409_x_tap(r), act, v)
			if OSk.p409_debug:
				OSk.dash_rect(ci, p409_x_tap(r), k)
			return true
	elif style in ["tab", "tabon", "chip", "chipon"]:
		var on: = style in ["tabon", "chipon"]
		var t: Texture2D = OSk.tex("common/com_short_tab_on" if on else "common/com_short_tab_off")
		if t == null or not OSk.nine(ci, r, t, Rect2(8, 6, 8, 6), r.size.y / 24.0, Color(1.15, 1.15, 1.15) if down else Color.WHITE):
			return false
		_tc(ci, r, label, size, Color.WHITE if on else Color(0.82, 0.82, 0.85, 1.0 if enabled else 0.45), weight, 0.0)
	else:
		if not OSk.button(ci, r, "", "disable" if not enabled else ("press" if down else ""), size * k):
			return false
		var tc: = Color(1.0, 0.7, 0.66) if style == "armed" else Color.WHITE
		if not enabled:
			tc.a = 0.45
		_tc(ci, Rect2(r.position + Vector2(0, k if down else 0.0), r.size), label, size, tc, weight, 0.0)
	if enabled:
		_hit_push(surface, r, act, v)
	return true





func p409_x_tap(r: Rect2) -> Rect2:
	var OSk = load("res://scripts/ui/orig_skin.gd")
	var cs: = minf(r.size.x, r.size.y) * 0.7
	var tap: Rect2 = OSk.close_tap(Rect2(r.get_center() - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), k)
	return r.merge(tap)







var pcd_ghost: Control = null
var pcd_at: = Vector2.ZERO
var pcd_item: = {}

func p_pcd_pc() -> bool:
	return bool(load("res://scripts/hud.gd").get("pcx_pc"))


func pcd_src(_v) -> Dictionary:
	return {}


func pcd_drop(_src: Dictionary, _pos: Vector2) -> void :
	pass

func pcd_over(name: String, pos: Vector2) -> bool:
	var c = _surf.get(name)
	return c != null and (c as Control).visible and Rect2((c as Control).position, (c as Control).size).has_point(pos)

func p_pcd_move(pos: Vector2, d: Vector2) -> bool:
	if _press.has("pcd"):
		pcd_at = pos
		if pcd_ghost != null:
			pcd_ghost.queue_redraw()
		return true
	if bool(_press.moved) or str(_press.get("act", "")) != "pick" or d.length() <= 6.0 * k or not p_pcd_pc():
		return false
	var src: = pcd_src(_press.v)
	if src.is_empty() or not (src.get("stack") is Dictionary):
		return false
	_press["pcd"] = src
	_press.moved = true
	_set_down("", null)
	pcd_at = pos
	pcd_item = src.stack
	if pcd_ghost == null:
		pcd_ghost = Control.new()
		pcd_ghost.set_anchors_preset(Control.PRESET_FULL_RECT)
		pcd_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pcd_ghost.draw.connect( func():
			if pcd_item.is_empty():
				return
			var sz: = 46.0 * k
			_icon_box(pcd_ghost, Rect2(pcd_at - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), str(pcd_item.get("itemId", "")), int(pcd_item.get("qty", 1)), int(pcd_item.get("plus", 0))))
		add_child(pcd_ghost)
	move_child(pcd_ghost, get_child_count() - 1)
	pcd_ghost.visible = true
	pcd_ghost.queue_redraw()
	return true

func p_pcd_end(p: Dictionary, pos: Vector2) -> void :
	pcd_item = {}
	if pcd_ghost != null:
		pcd_ghost.visible = false
	pcd_drop(p.pcd, pos)
	_redraw()
