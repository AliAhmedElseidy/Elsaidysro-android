extends Control





















signal closed

const EMT: = 64.0
const SMT: = 6.0
const MAP_DIR: = "res://assets/map/"
const CMT: = 18.0
const Presets: = preload("res://scripts/ui/teleport_presets.gd")
const PICK_HINT: = "Select a teleport destination"

var root
var k: = 2.0
var _man: = {}
var _tex: Texture2D
var _self_sign: Texture2D
var _zoom: = 1.0
var _center = null
var _view: = {}
var _touches: = {}
var _press: = {}
var _pinch_d: = 0.0
var _next_redraw: = 0.0
var pick: = false
var _markers: Array = []
var _hover: = ""
var sent_log: Array = []

func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var txt: = FileAccess.get_file_as_string(MAP_DIR + "manifest.json")
	var m = JSON.parse_string(txt) if txt != "" else null
	if m is Dictionary:
		_man = m

	var sb: = FileAccess.get_file_as_bytes(MAP_DIR + "ui/mm_sign_character.png")
	if sb.size() > 0:
		var img: = Image.new()
		if img.load_png_from_buffer(sb) == OK:
			_self_sign = ImageTexture.create_from_image(img)


func open(arg = null) -> void :
	k = UiTheme.k(get_viewport())
	pick = arg is Dictionary and bool(arg.get("teleport_pick", false))
	_hover = ""
	_p60_town = ""
	_center = null
	_zoom = p_sess_zoom
	visible = true
	set_process(true)
	load("res://scripts/ui/unique_marks.gd").hold("world", true)
	load("res://scripts/ui/map_tiles.gd").hold("world", true)
	queue_redraw()

func close() -> void :
	if visible:
		load("res://scripts/ui/unique_marks.gd").hold("world", false)
		load("res://scripts/ui/map_tiles.gd").hold("world", false)
		visible = false
		set_process(false)
		_touches.clear()
		_press = {}
		_hover = ""
		p_aw_pop = {}
		pick = false
		_p60_town = ""
		load("res://scripts/ui/orig_map_data.gd").drop_town_textures()
		closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func _has_point(_pt: Vector2) -> bool:
	return visible


func _panel() -> Rect2:

	var vs: = get_viewport_rect().size
	var ins: Rect2 = UiTheme.p_ins_span(get_viewport(), 6.0, vs.y / k - 6.0)
	var mx: = maxf(10.0, ins.position.x) * k
	var w: = minf(vs.x - 2.0 * mx, 760.0 * k)
	var h: = vs.y - 12.0 * k
	return Rect2((vs.x - w) * 0.5, 6.0 * k, w, h)

func _title_h() -> float:
	return 34.0 * k

func _map_rect() -> Rect2:
	var p: = _panel()
	var bar: = p60_bar_h()
	return Rect2(p.position.x + 6.0 * k, p.position.y + _title_h() + 4.0 * k, p.size.x - 12.0 * k, p.size.y - _title_h() - 10.0 * k - bar)

func _close_rect() -> Rect2:
	var p: = _panel()
	return Rect2(p.end.x - 36.0 * k, p.position.y + 3.0 * k, 32.0 * k, 28.0 * k)

func _bounds() -> Dictionary:
	var pc: Dictionary = _man.get("parchment", {})
	if pc.is_empty():
		return {}
	var w: = float(pc.wPx) / float(pc.pxPerSector)
	var h: = float(pc.hPx) / float(pc.pxPerSector)
	return {"x0": float(pc.originGx), "x1": float(pc.originGx) + w, "z0": float(pc.northGz) - h, "z1": float(pc.northGz)}


func _a8(zone_id: String, x: float, z: float):
	var zd = (_man.get("zones", {}) as Dictionary).get(zone_id)
	if not (zd is Dictionary) or not (zd.get("rect") is Dictionary) or zd.get("ox") == null or zd.get("oz") == null:
		return null
	var su: = float(_man.get("sectorU", 288.0))
	return Vector2(float(zd.rect.x0) + (x - float(zd.ox)) / su, float(zd.rect.y0) + (z - float(zd.oz)) / su)


func _j8(gx: float, gz: float) -> Vector2:
	var r: Rect2 = _view.rect
	return Vector2(r.position.x + r.size.x * 0.5 + (gx - _view.cgx) * _view.pps, r.position.y + r.size.y * 0.5 + (_view.cgz - gz) * _view.pps)

func _layout() -> bool:
	var b: = _bounds()
	if b.is_empty():
		return false
	var r: = _map_rect()
	var s: = maxf(r.size.x / (b.x1 - b.x0), r.size.y / (b.z1 - b.z0))
	if _zoom <= 0.0:
		_zoom = P_OPEN_ZOOM
	_zoom = clampf(_zoom, P_MIN_ZOOM, maxf(P_MIN_ZOOM, EMT * k / s))
	var pps: = s * _zoom
	var hw: = r.size.x * 0.5 / pps
	var hh: = r.size.y * 0.5 / pps
	var c = _center
	if c == null:
		var me = _self_sector()
		c = me if me != null else Vector2((b.x0 + b.x1) * 0.5, (b.z0 + b.z1) * 0.5)
	var cx: float = _clamp_axis(c.x, b.x0, b.x1, hw)
	var cz: float = _clamp_axis(c.y, b.z0, b.z1, hh)
	_center = Vector2(cx, cz)
	_view = {"cgx": cx, "cgz": cz, "pps": pps, "rect": r}
	return true

static func _clamp_axis(v: float, lo: float, hi: float, half: float) -> float:
	return (lo + hi) * 0.5 if hi - lo <= half * 2.0 + 1e-06 else clampf(v, lo + half, hi - half)

func _self_sector():
	if root == null or root.main == null or root.main.self_ent == null:
		return null
	return _a8(str(root.main.zone_id), root.main.self_ent.bx, root.main.self_ent.bz)


func _process(_dt: float) -> void :
	var t: = Time.get_ticks_msec()
	if t >= _next_redraw:
		_next_redraw = t + 250.0
		queue_redraw()

func _draw() -> void :
	var vs: = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.35))
	var p: = _panel()
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, p, k):
		UiTheme.rrect(self, p, 10.0 * k, UiTheme.BG, UiTheme.LINE_SOFT, k * 0.5)
	UiTheme.text(self, Vector2(p.position.x + 12.0 * k, p.position.y + 22.0 * k), p60_title(), 13.0 * k, UiTheme.TEXT, 700)
	var cr: = _close_rect()
	UiTheme.rrect(self, cr, 6.0 * k, UiTheme.BG_BTN, UiTheme.LINE, k * 0.5)
	UiTheme.text(self, Vector2(cr.position.x, UiTheme.baseline(cr.position.y, cr.size.y, 14.0 * k)), "✕", 14.0 * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
	var mr: = _map_rect()
	draw_rect(mr, Color("#05070a"))
	if p124_zone() != {}:
		p60_draw_buttons()
		p124_draw(mr)
		draw_rect(mr, UiTheme.LINE_SOFT, false, maxf(1.0, k * 0.5))
		return
	p60_draw_buttons()
	if _p60_town != "":
		p60_draw_town(mr)
		draw_rect(mr, UiTheme.LINE_SOFT, false, maxf(1.0, k * 0.5))
		return
	if not load("res://scripts/ui/map_tiles.gd").ok() or not _layout():
		UiTheme.text(self, Vector2(mr.position.x, mr.get_center().y), "Map unavailable", 12.0 * k, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x)
		return
	var pc: Dictionary = _man.parchment
	var o: = _j8(float(pc.originGx), float(pc.northGz))
	var dst: = Rect2(o, Vector2(float(pc.wPx) / float(pc.pxPerSector), float(pc.hPx) / float(pc.pxPerSector)) * float(_view.pps))

	load("res://scripts/ui/map_tiles.gd").draw(self, dst, mr)
	var zid: = str(root.main.zone_id) if root and root.main else ""
	_markers.clear()
	p_aw_hl = []
	if pick:
		_draw_presets(mr)
	p60_draw_world(mr)
	load("res://scripts/ui/unique_marks.gd").draw(self, mr, p_um_px, float(_view.pps) / 32.0 / k, k)

	p208_dots.clear()
	if root and root.get("party_members") is Array:
		for pm in root.party_members:
			var pe = root.main.ents.get(int(pm.get("entityId", -1))) if root.main.get("ents") is Dictionary else null
			var ps = _a8(zid, pe.bx, pe.bz) if pe != null else _a8(str(pm.get("zoneId", zid)), float(pm.get("x", 0.0)), float(pm.get("z", 0.0)))
			if ps != null:
				var pp: = _j8(ps.x, ps.y)
				if mr.has_point(pp):
					var p211_ch: int = load("res://scripts/ui/party_window.gd").p211_other_channel(pm)
					draw_circle(pp, 4.0 * k, Color("#4ade4a") if p211_ch < 0 else Color(0.62, 0.63, 0.66))
					draw_arc(pp, 4.0 * k, 0, TAU, 20, Color(0, 0.08, 0.02, 0.75), 1.5 * k, true)
					if p211_ch >= 0:
						load("res://scripts/ui/party_window.gd").p211_map_label(self, pp + Vector2(5.0 * k, p211_fs() * 0.35), "CH %d" % p211_ch, p211_fs())
					p208_dots.append([pp, str(pm.get("name", "")) + ((" (CH %d)" % p211_ch) if p211_ch >= 0 else "")])
	p208_draw_tip()
	p_aw_draw_route(mr)

	var me = _self_sector()
	if me != null:
		var mp: = _j8(me.x, me.y)
		if mr.has_point(mp):
			if _self_sign:
				var sz: = Vector2(_self_sign.get_width(), _self_sign.get_height()) * 1.4 * k
				draw_set_transform(mp, root.main.self_ent.rot_y - PI / 2.0, Vector2.ONE)
				draw_texture_rect(_self_sign, Rect2( - sz * 0.5, sz), false)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_circle(mp, 4.0 * k, Color.WHITE)
	p125_caravan(mr)
	draw_rect(mr, UiTheme.LINE_SOFT, false, maxf(1.0, k * 0.5))
	if pick:
		p_aw_draw_hover_name()
		_draw_pick_hint(mr)
	p_aw_draw_popup()


func _draw_presets(mr: Rect2) -> void :
	var hp: = Vector2(-1, -1)
	var hl: = ""
	for p in load(P_AW).list():
		var s = _a8(str(p[2]), float(p[3]), float(p[4]))
		if s == null:
			continue
		var c: = _j8(s.x, s.y)
		_markers.append([str(p[0]), str(p[1]), c])
		if not mr.grow(CMT * k).has_point(c):
			continue
		if _hover == str(p[0]):
			var p_hr: = maxf(CMT, p_aw_size() * 0.5 + 3.0) * k
			draw_circle(c, p_hr, Color(120.0 / 255.0, 200.0 / 255.0, 1.0, 0.18))
			draw_arc(c, p_hr, 0, TAU, 40, Color(150.0 / 255.0, 215.0 / 255.0, 1.0, 0.9), 1.5 * k, true)
			hp = c
			hl = str(p[1])
		if not p_aw_icon(c, mr) and mr.has_point(c):
			draw_circle(c, 5.0 * k, Color("#6fc3ff"))
			draw_arc(c, 5.0 * k, 0, TAU, 24, Color(0.02, 0.06, 0.1, 0.8), 1.5 * k, true)
	if hl != "":
		p_aw_hl = [hp, hl]


func _draw_pick_hint(mr: Rect2) -> void :
	var w: = UiTheme.text_w(PICK_HINT, 12.0 * k, 600) + 28.0 * k
	var r: = Rect2(mr.get_center().x - w * 0.5, mr.position.y + 8.0 * k, w, 24.0 * k)
	UiTheme.rrect(self, r, 4.0 * k, Color(8.0 / 255.0, 20.0 / 255.0, 34.0 / 255.0, 0.82), Color(150.0 / 255.0, 215.0 / 255.0, 1.0, 0.45), k * 0.5)
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 12.0 * k)), PICK_HINT, 12.0 * k, Color("#bfe3ff"), 600, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func preset_at(pos: Vector2) -> String:
	var best: = ""
	var bd: = maxf(CMT, p_aw_size() * 0.5) * k
	for m in _markers:
		var d: = (m[2] as Vector2).distance_to(pos)
		if d <= bd:
			bd = d
			best = str(m[0])
	return best


func marker_pos(preset_id: String) -> Vector2:
	for m in _markers:
		if str(m[0]) == preset_id:
			return m[2]
	return Vector2(-1, -1)

func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d])
	var net: = get_node_or_null("/root/Net")
	if net:
		net.send(t, d)


func _zoom_at(factor: float, at: Vector2) -> void :
	if _view.is_empty():
		return
	var r: Rect2 = _view.rect
	var gx: float = _view.cgx + (at.x - r.get_center().x) / _view.pps
	var gz: float = _view.cgz - (at.y - r.get_center().y) / _view.pps
	var s: float = float(_view.pps) / _zoom
	_zoom = clampf(_zoom * factor, P_MIN_ZOOM, maxf(P_MIN_ZOOM, EMT * k / s))
	var np: = s * _zoom
	_center = Vector2(gx - (at.x - r.get_center().x) / np, gz + (at.y - r.get_center().y) / np)
	p_sess_zoom = _zoom
	queue_redraw()

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and _p60_town == "" and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_zoom_at(1.18 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18, ev.position)
		accept_event()
		return
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.pressed:
			_touches[ev.index] = ev.position
			_pinch_d = 0.0
			if _press.is_empty():

				_press = {"idx": ev.index, "pos": ev.position, "moved": _touches.size() > 1, "close": _close_rect().has_point(ev.position), 
					"out": not _panel().has_point(ev.position)}
				if pick and _map_rect().has_point(ev.position):
					_hover = preset_at(ev.position)
					if _hover != "":
						queue_redraw()
		else:
			_touches.erase(ev.index)
			_pinch_d = 0.0
			if not _press.is_empty() and int(_press.idx) == ev.index:
				var pr: = _press
				_press = {}
				var hv: = _hover
				if _hover != "":
					_hover = ""
					queue_redraw()
				if not bool(pr.moved) and not ev.canceled and not p_aw_pop.is_empty():
					p_aw_tap(ev.position)
				elif not bool(pr.moved) and not ev.canceled:
					if bool(pr.close) and _close_rect().has_point(ev.position):
						close()
					elif bool(pr.out) and not _panel().has_point(ev.position):
						close()
					elif p208_dot_tap(ev.position):
						pass
					elif p60_tap(ev.position):
						pass
					elif _map_rect().has_point(ev.position) and _p60_town == "" and p124_zone() == {}:
						var id: = preset_at(ev.position)
						if id != "" and (hv == "" or hv == id):
							_send("taction.teleport", {"presetId": id})
							close()
						elif id == "" and not pick:
							p_aw_open(ev.position)
	elif ev is InputEventScreenDrag:
		accept_event()
		if not _touches.has(ev.index):
			return
		_touches[ev.index] = ev.position
		if _touches.size() >= 2:
			var ks: Array = _touches.keys()
			var a: Vector2 = _touches[ks[0]]
			var b: Vector2 = _touches[ks[1]]
			var d: = a.distance_to(b)
			if _pinch_d > 0.0 and d > 1.0 and _p60_town == "":
				_zoom_at(d / _pinch_d, (a + b) * 0.5)
			_pinch_d = d
			if not _press.is_empty():
				_press.moved = true
			return
		if _press.is_empty() or int(_press.idx) != ev.index or _view.is_empty() or _p60_town != "":
			return
		if not bool(_press.moved) and ev.position.distance_to(_press.pos) < SMT * k:
			return
		_press.moved = true
		_hover = ""
		_center = Vector2(_center.x - ev.relative.x / _view.pps, _center.y + ev.relative.y / _view.pps)
		queue_redraw()








const P60_DATA: = "res://scripts/ui/orig_map_data.gd"
var _p60_town: = ""
var _p60_hits: Array = []
var _p60_btn: = {}
var _p60_down: = ""

func _p60_touch() -> float:
	return 20.0

func p60_bar_h() -> float:
	return (_p60_touch() + 6.0) * k

func p60_title() -> String:
	if p124_zone() != {}:
		return "Zealots Hideout  1F"
	if _p60_town != "":
		return str(load(P60_DATA).town(_p60_town).get("name", "Town Map"))
	return "World Map"

func _p60_self_town() -> String:
	if root == null or root.main == null or root.main.self_ent == null or p124_zone() != {}:
		return ""
	return load(P60_DATA).town_at(float(root.main.self_ent.bx), float(root.main.self_ent.bz))

func p60_draw_buttons() -> void :
	var mr: = _map_rect()
	var h: = _p60_touch() * k
	var w: = 70.0 * k
	var y: = mr.end.y + 4.0 * k
	_p60_btn.clear()
	var x: = mr.position.x
	for b in [["mini", "Mini"], ["town", "Town map"], ["world", "World"], ["center", "Center"]]:
		var r: = Rect2(x, y, w, h)
		_p60_btn[b[0]] = r
		var st: = ""
		if (b[0] == "world" and _p60_town == "") or (b[0] == "town" and (_p60_town != "" or _p60_self_town() == "")) or (b[0] == "center" and _p60_town != ""):
			st = "disable"
		elif _p60_down == b[0]:
			st = "press"
		load("res://scripts/ui/orig_skin.gd").button(self, r, str(b[1]), st, 10.5 * k)
		x += w + 8.0 * k


func _p60_blit(t: Texture2D, dst: Rect2, mr: Rect2) -> void :
	var vis: = dst.intersection(mr)
	if t == null or vis.size.x <= 0.0 or vis.size.y <= 0.0:
		return
	var ts: = t.get_size()
	var sx: = ts.x / dst.size.x
	var sy: = ts.y / dst.size.y
	draw_texture_rect_region(t, vis, Rect2((vis.position - dst.position) * Vector2(sx, sy), vis.size * Vector2(sx, sy)))

func p60_draw_world(mr: Rect2) -> void :
	var D = load(P60_DATA)
	var zc: float = float(_view.pps) / 32.0 / k
	var taken: Array = []
	_p60_hits.clear()
	for m in D.data().get("markers", []):


		var sec: Vector2 = D.sector(float(m.x), float(m.z))
		var p: = _j8(sec.x, sec.y)
		var dst: = p_mark_rect(p, Vector2(float(m.w), float(m.h)), zc)
		if not dst.intersects(mr):
			continue
		if not p_atlas_blit(str(m.icon), dst, mr):
			_p60_blit(D.tex(str(m.icon)), dst, mr)
		if str(m.get("opens", "")) != "":
			_p60_hits.append([dst, str(m.opens)])
			taken.append(Rect2(dst.position + dst.size * 0.2, dst.size * 0.6))
	for t in [-1, 0, 1, 2]:
		if (t == 1 and zc < D.ZOOM_T1) or (t == 2 and zc < D.ZOOM_T2):
			continue
		var fs: = (13.0 if t <= 0 else 12.0) * k
		var wt: = 700 if t < 2 else 400
		for l in D.data().get("labels", []):
			if int(l.tier) != t:
				continue
			var sec: Vector2 = D.sector(float(l.x), float(l.z))
			var p: = _j8(sec.x, sec.y)
			var tw: = UiTheme.text_w(str(l.name), fs, wt)
			var r: = Rect2(p.x - tw * 0.5 - 2.0 * k, p.y - fs * 0.7, tw + 4.0 * k, fs * 1.4) if t == -1\
			else Rect2(p.x + 2.0 * k, p.y - fs * 0.7 - 2.0 * k, tw + 4.0 * k, fs * 1.4 + 4.0 * k)
			if not mr.encloses(r):
				continue
			if t != -1 and taken.any( func(q): return (q as Rect2).intersects(r)):
				continue
			taken.append(r)
			var bx: = p.x - tw * 0.5 if t == -1 else p.x + 4.0 * k
			UiTheme.text(self, Vector2(bx, p.y + fs * 0.36), str(l.name), fs, Color.WHITE, wt)

func _p60_town_geom(mr: Rect2, t: Dictionary, tex: Texture2D) -> Dictionary:
	var ts: = tex.get_size() if tex != null else Vector2(1024, 768)
	var s: = minf(mr.size.x / ts.x, mr.size.y / ts.y)
	var sz: = ts * s
	return {"rect": Rect2(mr.position + (mr.size - sz) * 0.5, sz), "x0": float(t.x0), "z0": float(t.z0), "x1": float(t.x1), "z1": float(t.z1)}

func _p60_town_px(g: Dictionary, x: float, z: float) -> Vector2:
	var r: Rect2 = g.rect
	return r.position + Vector2((x - float(g.x0)) / (float(g.x1) - float(g.x0)) * r.size.x, (float(g.z0) - z) / (float(g.z0) - float(g.z1)) * r.size.y)

func p60_draw_town(mr: Rect2) -> void :
	var D = load(P60_DATA)
	var t: Dictionary = D.town(_p60_town)
	if t.is_empty():
		_p60_town = ""
		return
	var tex: Texture2D = D.tex(str(t.file))
	var g: = _p60_town_geom(mr, t, tex)
	if tex != null:
		draw_texture_rect(tex, g.rect, false)
	var isz: = 22.0 * k
	for n in D.town_npcs(_p60_town, root.main.get("ents") if root != null and root.main != null else null):
		var p: = _p60_town_px(g, float(n.x), float(n.z))
		var it: Texture2D = D.tex(str(n.icon))
		if it != null and mr.has_point(p):
			draw_texture_rect(it, Rect2(p - Vector2(isz, isz) * 0.5, Vector2(isz, isz)), false)
	var taken: Array = []
	var fs: = 12.0 * k
	for l in t.get("labels", []):
		var p: = _p60_town_px(g, float(l.x), float(l.z))
		var tw: = UiTheme.text_w(str(l.name), fs, 400)
		var r: = Rect2(p.x - tw * 0.5 - 2.0 * k, p.y + 10.0 * k, tw + 4.0 * k, fs * 1.4)
		if not mr.encloses(r) or taken.any( func(q): return (q as Rect2).intersects(r)):
			continue
		taken.append(r)
		UiTheme.text(self, Vector2(p.x - tw * 0.5, r.position.y + fs * 1.05), str(l.name), fs, Color.WHITE, 400)
	if root != null and root.main != null and root.main.self_ent != null and _p60_self_town() == _p60_town:
		var mp: = _p60_town_px(g, float(root.main.self_ent.bx), float(root.main.self_ent.bz))
		if _self_sign and mr.has_point(mp):
			var sz: = Vector2(_self_sign.get_width(), _self_sign.get_height()) * 1.4 * k
			draw_set_transform(mp, root.main.self_ent.rot_y - PI / 2.0, Vector2.ONE)
			draw_texture_rect(_self_sign, Rect2( - sz * 0.5, sz), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func p60_tap(pos: Vector2) -> bool:
	for id in _p60_btn:
		if (_p60_btn[id] as Rect2).has_point(pos):
			match str(id):
				"mini":
					load("res://scripts/ui/mini_float.gd").open_for(root)
					close()
				"town":
					var tid: = _p60_self_town()
					if tid != "" and _p60_town == "":
						_p60_town = tid
				"world":
					if _p60_town != "":
						_p60_town = ""
						load(P60_DATA).drop_town_textures()
				"center":
					if _p60_town == "":
						_center = null
			queue_redraw()
			return true
	if pick or _p60_town != "" or not _map_rect().has_point(pos):
		return false
	for h in _p60_hits:
		if (h[0] as Rect2).has_point(pos):
			_p60_town = str(h[1])
			queue_redraw()
			return true
	return false





var _p124_tex: Texture2D = null

func p124_zone() -> Dictionary:
	if root == null or root.main == null:
		return {}
	var zd = (_man.get("zones", {}) as Dictionary).get(str(root.main.zone_id))
	return zd if zd is Dictionary and zd.has("dungeon") else {}

func p124_draw(mr: Rect2) -> void :
	var zd: = p124_zone()
	if _p124_tex == null and ResourceLoader.exists(str(zd.dungeon)):
		_p124_tex = load(str(zd.dungeon))
	var dp: Dictionary = zd.get("dungeonPx", {})
	var vis: Array = dp.get("visible", [0, 0, 1024, 1024])
	var src: = Rect2(float(vis[0]), float(vis[1]), float(vis[2]) - float(vis[0]), float(vis[3]) - float(vis[1]))
	var sc: = minf(mr.size.x / src.size.x, mr.size.y / src.size.y)
	var dst: = Rect2(mr.get_center() - src.size * sc * 0.5, src.size * sc)
	if _p124_tex != null:
		draw_texture_rect_region(_p124_tex, dst, src)
	var ppu: = float(dp.get("pxPerU", 0.888889))
	var cx: = float(dp.get("cx", 512.0))
	var cy: = float(dp.get("cy", 512.0))
	var to_px: = func(x: float, z: float) -> Vector2:
		return dst.position + (Vector2(cx + x * ppu, cy - z * ppu) - src.position) * sc
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/zealot_zone.json")) if _p124_data.is_empty() else _p124_data
	if _p124_data.is_empty() and data is Dictionary:
		_p124_data = data
	var jc = load("res://scripts/jobs/job_client.gd").instance
	var z: Dictionary = jc.zealot if jc != null else {}
	var ph: = str(z.get("phase", ""))
	var cur: = int(float(z.get("uniqueRoom", z.get("index", 0)))) if z.get("uniqueRoom", z.get("index")) != null else 0
	var fs: = 12.0 * k
	var ui: = load("res://assets/map/ui/mm_sign_unique.png") if ResourceLoader.exists("res://assets/map/ui/mm_sign_unique.png") else null
	for bo in _p124_data.get("bosses", []):
		var p: Vector2 = to_px.call(float(bo.x), float(bo.z))
		var room: = int(bo.room)
		var st: = "Next"
		var col: = UiTheme.TEXT_DIM
		if ph == "ended" or (ph == "running" and room < cur):
			st = "Killed"
		elif ph == "running" and room == cur:
			st = "Alive"
			col = Color.WHITE
		elif ph == "camp" and room == maxi(1, cur):
			st = "First"
			col = Color.WHITE
		if ui != null:
			var isz: = Vector2(ui.get_width(), ui.get_height()) * 1.6 * k
			draw_texture_rect(ui, Rect2(p - isz * 0.5, isz), false, Color(1, 1, 1, 1.0 if st != "Killed" else 0.4))
		var label: = "%s  (Room %d)" % [str(bo.name), room]
		var tw: = UiTheme.text_w(label, fs, 700)
		UiTheme.text(self, Vector2(p.x - tw * 0.5, p.y + 14.0 * k + fs), label, fs, col, 700)
		var tw2: = UiTheme.text_w(st, fs * 0.9, 400)
		UiTheme.text(self, Vector2(p.x - tw2 * 0.5, p.y + 16.0 * k + fs * 2.1), st, fs * 0.9, col, 400)
	var gates: Dictionary = _p124_data.get("gates", {})
	for g in ["thief", "hunter"]:
		var gp = gates.get(g)
		if not (gp is Array):
			continue
		var p2: Vector2 = to_px.call(float(gp[0]), float(gp[1]))
		var gi: Texture2D = load("res://scripts/ui/orig_skin.gd").tex("tw/tw_job_" + g)
		var gsz: = Vector2(18, 18) * k
		if gi != null:
			draw_texture_rect(gi, Rect2(p2 - gsz * 0.5, gsz), false)
		var gl: = "%s gate" % g.capitalize()
		var gw: = UiTheme.text_w(gl, fs * 0.9, 400)
		UiTheme.text(self, Vector2(p2.x - gw * 0.5, p2.y + 12.0 * k + fs), gl, fs * 0.9, Color.WHITE, 400)
	if root.main.get("ents") is Dictionary and ui != null:
		for id in root.main.ents:
			var e = root.main.ents[id]
			if e != null and str(e.get("rarity")) == "unique" and not bool(e.get("dead")):
				var pe: Vector2 = to_px.call(float(e.bx), float(e.bz))
				var usz: = Vector2(ui.get_width(), ui.get_height()) * 2.0 * k
				draw_texture_rect(ui, Rect2(pe - usz * 0.5, usz), false)
	if root.main.self_ent != null and _self_sign:
		var mp: Vector2 = to_px.call(float(root.main.self_ent.bx), float(root.main.self_ent.bz))
		var sz: = Vector2(_self_sign.get_width(), _self_sign.get_height()) * 1.4 * k
		draw_set_transform(mp, root.main.self_ent.rot_y - PI / 2.0, Vector2.ONE)
		draw_texture_rect(_self_sign, Rect2( - sz * 0.5, sz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

var _p124_data: = {}


var _p125_tex: Texture2D = null

func p125_caravan(mr: Rect2) -> void :
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc == null or root == null or root.main == null:
		return
	var cp: Dictionary = jc.caravan_pos(root.main)
	if cp.is_empty():
		return
	var g = _a8(str(cp.zone), float(cp.x), float(cp.z))
	if g == null:
		return
	var p: = _j8(g.x, g.y)
	if not mr.has_point(p):
		return
	if _p125_tex == null and ResourceLoader.exists("res://assets/map/ui/xy_merchant.png"):
		_p125_tex = load("res://assets/map/ui/xy_merchant.png")
	var sz: = Vector2(26, 26) * k
	if _p125_tex != null:
		draw_texture_rect(_p125_tex, Rect2(p - sz * 0.5, sz), false)
	var fs: = 11.0 * k
	var tw: = UiTheme.text_w("Caravan", fs, 700)
	UiTheme.text(self, Vector2(p.x - tw * 0.5, p.y + sz.y * 0.32 + fs * 0.85), "Caravan", fs, Color.WHITE, 700)


var p208_dots: Array = []
var p208_tip: = {}

func p208_dot_tap(pos: Vector2) -> bool:
	var best: = -1
	var bd: = 16.0 * k
	for i in p208_dots.size():
		var d: = (p208_dots[i][0] as Vector2).distance_to(pos)
		if d < bd and str(p208_dots[i][1]) != "":
			bd = d
			best = i
	if best < 0:
		return false
	p208_tip = {"name": str(p208_dots[best][1]), "pos": p208_dots[best][0], "until": Time.get_ticks_msec() + 3000}
	get_tree().create_timer(3.05).timeout.connect(queue_redraw)
	queue_redraw()
	return true

func p208_draw_tip() -> void :
	if p208_tip.is_empty() or Time.get_ticks_msec() > int(p208_tip.until):
		return
	var nm: = str(p208_tip.name)
	var fs: = p211_fs()
	var w: = UiTheme.text_w(nm, fs, 400)
	var p: Vector2 = p208_tip.pos
	load("res://scripts/ui/party_window.gd").p211_map_label(self, Vector2(p.x - w * 0.5, p.y - 6.0 * k), nm, fs)


func p211_fs() -> float:
	return clampf(6.5 * pow(maxf(1.0, _zoom), 0.22), 6.0, 10.0) * k







func p_mark_rect(p: Vector2, art: Vector2, zc: float) -> Rect2:
	var true_r: = Rect2(p, art * zc * k)
	if zc >= 0.4:
		return true_r
	var sz: = art * 0.4 * k
	return Rect2(true_r.get_center() - sz * 0.5, sz)


func p_um_px(zone_id: String, x: float, z: float):
	var s = _a8(zone_id, x, z)
	return _j8(s.x, s.y) if s != null else null


func _exit_tree() -> void :
	if not visible:
		return
	load("res://scripts/ui/unique_marks.gd").hold("world", false)
	load("res://scripts/ui/map_tiles.gd").hold("world", false)







const P_AW: = "res://scripts/ui/autowalk.gd"
var p_aw_pop: = {}

func p_aw_icon(c: Vector2, mr: = Rect2()) -> bool:
	var A = load("res://scripts/ui/map_atlas.gd")
	if A.tex == null:
		A.load_tex()
	var rg: Array = A.region("map_world_iconwf")
	if rg.is_empty() or _view.is_empty():
		return false
	var sz: = p_aw_size() * k
	var dst: = Rect2(c - Vector2(sz, sz) * 0.5, Vector2(sz, sz))
	if mr.size.x > 0.0:
		var vis: = dst.intersection(mr)
		if vis.size.x <= 0.0 or vis.size.y <= 0.0:
			return true
		var src: Rect2 = rg[0]
		var sc: = src.size / dst.size
		p_atlas_draw(A.tex, Rect2(src.position + (vis.position - dst.position) * sc, vis.size * sc), vis)
		return true
	p_atlas_draw(A.tex, rg[0], dst)
	return true


func p_aw_world(pos: Vector2) -> Dictionary:
	if _view.is_empty():
		return {}
	var r: Rect2 = _view.rect
	var gx: float = _view.cgx + (pos.x - r.get_center().x) / _view.pps
	var gz: float = _view.cgz - (pos.y - r.get_center().y) / _view.pps
	var zones: Dictionary = _man.get("zones", {})
	var cands: Array = []
	for p in load(P_AW).list():
		if not (str(p[2]) in cands):
			cands.append(str(p[2]))
	var own: = str(root.main.zone_id) if root and root.main else ""
	var best: = ""
	var bd: = INF
	for zid in cands:
		var zd = zones.get(zid)
		if not (zd is Dictionary) or not (zd.get("rect") is Dictionary) or zd.get("ox") == null:
			continue
		var rc: Dictionary = zd.rect
		if gx < float(rc.x0) or gx >= float(rc.x1) or gz < float(rc.y0) or gz >= float(rc.y1):
			continue
		if zid == own:
			best = zid
			break
		var d: = Vector2((float(rc.x0) + float(rc.x1)) * 0.5, (float(rc.y0) + float(rc.y1)) * 0.5).distance_to(Vector2(_view.cgx, _view.cgz))
		if d < bd:
			bd = d
			best = zid
	if best == "":
		return {}
	var zb: Dictionary = zones[best]
	var su: = float(_man.get("sectorU", 288.0))
	return {"x": float(zb.ox) + (gx - float(zb.rect.x0)) * su, "z": float(zb.oz) + (gz - float(zb.rect.y0)) * su, "zone": best}

func p_aw_open(pos: Vector2) -> void :
	var w: = p_aw_world(pos)
	if w.is_empty():
		return
	w["pos"] = pos
	p_aw_pop = w
	queue_redraw()

func _p_aw_btns() -> Array:
	var p: Vector2 = p_aw_pop.pos
	var bw: = 78.0 * k
	var bh: = 24.0 * k
	var box: = Rect2(p.x - bw - 8.0 * k, p.y - bh * 2.0 - 18.0 * k, bw * 2.0 + 16.0 * k, bh + 10.0 * k)
	var mr: = _map_rect()
	box.position.x = clampf(box.position.x, mr.position.x + 2.0 * k, mr.end.x - box.size.x - 2.0 * k)
	box.position.y = clampf(box.position.y, mr.position.y + 2.0 * k, mr.end.y - box.size.y - 2.0 * k)
	var walk: = Rect2(box.position + Vector2(5.0 * k, 5.0 * k), Vector2(bw, bh))
	var cancel: = Rect2(walk.end.x + 6.0 * k, walk.position.y, bw, bh)
	return [box, walk, cancel]

func p_aw_draw_popup() -> void :
	if p_aw_pop.is_empty():
		return
	var p: Vector2 = p_aw_pop.pos
	draw_circle(p, 4.0 * k, Color(1.0, 0.86, 0.35))
	draw_arc(p, 4.0 * k, 0, TAU, 20, Color(0.1, 0.07, 0.02, 0.9), 1.5 * k, true)
	var bs: = _p_aw_btns()
	UiTheme.rrect(self, bs[0], 5.0 * k, Color(0.03, 0.04, 0.06, 0.9), Color(0.62, 0.55, 0.38, 0.9), k * 0.75)
	var sk = load("res://scripts/ui/orig_skin.gd")
	sk.button(self, bs[1], "Walk here", "", 10.5 * k)
	sk.button(self, bs[2], "Cancel", "", 10.5 * k)

func p_aw_tap(pos: Vector2) -> void :
	var bs: = _p_aw_btns()
	var w: = p_aw_pop
	p_aw_pop = {}
	if (bs[1] as Rect2).has_point(pos):
		load(P_AW).start(float(w.x), float(w.z), str(w.zone))
		close()
		return
	queue_redraw()


func p_aw_draw_route(mr: Rect2) -> void :
	var A = load(P_AW)
	if not bool(A.active) or not (A.route.get("path") is Array):
		return
	var zid: = str(A.route.get("zone", ""))
	var pts: = PackedVector2Array()
	for q in A.route.path:
		if q is Dictionary:
			var s = _a8(zid, float(q.get("x", 0.0)), float(q.get("z", 0.0)))
			if s != null:
				pts.append(_j8(s.x, s.y))
	if pts.size() >= 2:
		draw_polyline(pts, Color(1.0, 0.86, 0.35, 0.85), maxf(1.5, 2.0 * k), true)




func p_atlas_draw(t: Texture2D, src: Rect2, dst: Rect2) -> void :
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	draw_texture_rect_region(t, dst, src)


func p_atlas_blit(icon: String, dst: Rect2, mr: Rect2) -> bool:
	var A = load("res://scripts/ui/map_atlas.gd")
	var rg: Array = A.region(icon)
	if rg.is_empty():
		return false
	var vis: = dst.intersection(mr)
	if vis.size.x <= 0.0 or vis.size.y <= 0.0:
		return true
	var src: Rect2 = rg[0]
	var s: = src.size / dst.size
	p_atlas_draw(A.tex, Rect2(src.position + (vis.position - dst.position) * s, vis.size * s), vis)
	return true




func p_aw_size() -> float:
	if _view.is_empty():
		return 30.0
	var zc: float = float(_view.pps) / 32.0 / k
	return 17.0 * pow(maxf(zc, 0.05) / 0.75, 0.35)








const P_OPEN_ZOOM: = 3.6
const P_MIN_ZOOM: = 2.4
static var p_sess_zoom: = -1.0
var p_aw_hl: Array = []

func p_aw_zc() -> float:
	return float(_view.pps) / 32.0 / k if not _view.is_empty() else 1.0

func p_aw_draw_hover_name() -> void :
	if p_aw_hl.is_empty():
		return
	var hp: Vector2 = p_aw_hl[0]
	var hl: = str(p_aw_hl[1])
	var w: = UiTheme.text_w(hl, 12.0 * k, 700)
	var at: = hp + Vector2( - w * 0.5, - (maxf(9.0, p_aw_size() * 0.5) + 4.0) * k)
	UiTheme.text(self, at + Vector2(k, k), hl, 12.0 * k, Color(0, 0, 0, 0.8), 700)
	UiTheme.text(self, at, hl, 12.0 * k, Color("#bfe3ff"), 700)
