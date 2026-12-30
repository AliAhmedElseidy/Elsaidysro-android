extends Control







const SETTINGS: = "user://settings.cfg"
const ZZ: = [60.0, 100.0, 160.0, 240.0, 400.0]
const W: = 182.0
const H: = 196.0
const TITLE: = 16.0
const D: = "res://scripts/ui/orig_map_data.gd"
const OSkin: = preload("res://scripts/ui/orig_skin.gd")

var root = null
var k: = 2.0
var pos: = Vector2(-1, -1)
var zoom: = 1
var _t: = 0.0
var _drag: = {}
var _press: = {}
var _btn: = {}

static func open_for(ur) -> void :
	if ur == null:
		return
	var m = ur.get("p60_mini")
	if m == null or not is_instance_valid(m):
		m = load("res://scripts/ui/mini_float.gd").new()
		m.root = ur
		m.name = "MiniFloat"
		ur.add_child(m)
		ur.set("p60_mini", m)
	m.open()

func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var cf: = ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		var p = cf.get_value("ui", "mini_float_pos2") if cf.has_section_key("ui", "mini_float_pos2") else null
		if p is Vector2:
			pos = p
		zoom = clampi(int(cf.get_value("ui", "mini_float_zoom", 1)), 0, ZZ.size() - 1)
		p146_dz = clampi(int(cf.get_value("ui", "mini_float_zoom_dungeon", 3)), 0, ZZ.size() - 1)

func open(_arg = null) -> void :
	k = UiTheme.k(get_viewport())
	_place()
	visible = true
	set_process(true)
	load("res://scripts/ui/unique_marks.gd").hold("mini", true)
	load("res://scripts/ui/map_tiles.gd").hold("mini", true)
	queue_redraw()

func close() -> void :
	load("res://scripts/ui/unique_marks.gd").hold("mini", false)
	load("res://scripts/ui/map_tiles.gd").hold("mini", false)
	visible = false
	set_process(false)
	_drag = {}
	_press = {}

func covers(p: Vector2) -> bool:
	return visible and (get_global_rect().has_point(p) or p409_close_tap().has_point(p - get_global_rect().position))

func _touch() -> float:
	return 15.0

func _size_css() -> Vector2:
	var fr: = _free_rect()
	return Vector2(W, clampf(minf(H, fr.size.y), 110.0, H))

func _place() -> void :
	var vs: = get_viewport_rect().size / k
	var s: = _size_css()
	if pos.x < 0.0:
		pos = _home(s)
	pos = Vector2(clampf(pos.x, 0.0, maxf(0.0, vs.x - s.x)), clampf(pos.y, 0.0, maxf(0.0, vs.y - s.y)))
	position = pos * k
	size = s * k

func _save() -> void :
	var cf: = ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("ui", "mini_float_pos2", pos)
	cf.set_value("ui", "mini_float_zoom", p146_fz if p146_in else zoom)
	cf.set_value("ui", "mini_float_zoom_dungeon", zoom if p146_in else p146_dz)
	cf.save(SETTINGS)

func _process(dt: float) -> void :
	_t += dt
	if _t >= 0.1:
		_t = 0.0
		queue_redraw()

func _mm():
	return root.get("minimap") if root != null else null

func _self() -> Dictionary:
	if root == null or root.main == null or root.main.self_ent == null:
		return {}
	var e = root.main.self_ent
	return {"x": float(e.bx), "z": float(e.bz), "rot": float(e.rot_y)}

func _draw() -> void :
	var s: = size
	var t: = _touch() * k
	var th: = maxf(TITLE * k, t)

	draw_rect(Rect2(Vector2.ZERO, s), Color(0.04, 0.045, 0.05, 0.96))
	if not OSkin.frame9(self, Rect2(Vector2.ZERO, s), "frame/msgbox2_window_", k * 0.5):
		draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, 0.3), false, k)
	var me: = _self()
	var title: = "Mini Map"
	var tid: = ""
	if not me.is_empty():
		var mm0 = _mm()
		var dung: bool = mm0 != null and mm0.has_method("_zone_def") and mm0._zone_def(str(mm0._zone)).has("dungeon")
		tid = "" if dung else load(D).town_at(me.x, me.z)
		if dung != p146_in:
			if dung:
				p146_fz = zoom
				zoom = p146_dz
			else:
				p146_dz = zoom
				zoom = p146_fz
			p146_in = dung
		title = str(load(D).town(tid).get("name", "")) if tid != "" else _zone_name()
	UiTheme.text(self, Vector2(0, UiTheme.baseline(0, th, 9.5 * k)), title, 9.5 * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, s.x)
	_btn.clear()
	var cs: = minf(th - 6.0 * k, t)
	_btn["close"] = Rect2(s.x - cs - 6.0 * k, (th - cs) * 0.5, cs, cs)
	var by: = s.y - t - 4.0 * k
	_btn["out"] = Rect2(6.0 * k, by, t, t)
	_btn["in"] = Rect2(6.0 * k + t + 4.0 * k, by, t, t)
	_btn["world"] = Rect2(s.x - t - 6.0 * k, by, t, t)
	var mr: = Rect2(4.0 * k, th + 1.0 * k, s.x - 8.0 * k, by - th - 4.0 * k)
	draw_rect(mr, Color("#05070a"))
	if not me.is_empty():
		_draw_map(mr, me, tid)
	draw_rect(mr, Color(1, 1, 1, 0.25), false, maxf(1.0, k * 0.5))
	_art_btn("close", "common/com_windowclose")
	_art_btn("out", "map/mm_zoomout", zoom >= ZZ.size() - 1)
	_art_btn("in", "map/mm_zoomin", zoom <= 0)
	_art_btn("world", "map/mm_map_button")
	if OSkin.p409_debug:
		OSkin.dash_rect(self, p409_close_tap(), k)

func _art_btn(id: String, key: String, dim: = false) -> void :
	var r: Rect2 = _btn[id]
	var tx: = OSkin.tex(key + ("_press" if _press.get("id", "") == id else ""))
	if tx == null:
		tx = OSkin.tex(key)
	if tx != null:
		var ts: = tx.get_size()
		var sc: = minf(r.size.x / ts.x, r.size.y / ts.y)
		var sz: = ts * sc
		draw_texture_rect(tx, Rect2(r.get_center() - sz * 0.5, sz), false, Color(1, 1, 1, 0.45 if dim else 1.0))
	else:
		UiTheme.rrect(self, r, 4.0 * k, UiTheme.BG_BTN, UiTheme.LINE, k * 0.5)
		UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 13.0 * k)), {"close": "X", "out": "-", "in": "+", "world": "W"}[id], 
			13.0 * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _zone_name() -> String:
	var mm = _mm()
	if mm != null and mm.get("_label") != null:
		return str(mm._label.text)
	return "Mini Map"

func _draw_map(mr: Rect2, me: Dictionary, tid: String) -> void :
	var half: float = ZZ[zoom]
	var sc: = minf(mr.size.x, mr.size.y) * 0.5 / half
	var c: = mr.get_center()
	var mm = _mm()
	var dz: Dictionary = mm._zone_def(str(mm._zone)) if mm != null and mm.has_method("_zone_def") else {}
	if not dz.has("dungeon") and p210_draw(mr, me):
		return
	if dz.has("dungeon"):
		p142_dungeon(dz, mr, me, sc, c)

	elif mm != null and mm.has_method("p60_tile"):
		var g: Vector2 = load(D).sector(me.x, me.z)
		var pps: = 288.0 * sc
		var hw: = mr.size.x * 0.5 / pps
		var hh: = mr.size.y * 0.5 / pps
		for gz in range(floori(g.y - hh), floori(g.y + hh) + 1):
			for gx in range(floori(g.x - hw), floori(g.x + hw) + 1):
				var e = mm.p60_tile(gx, gz)
				if e == null or str(e.state) != "ready":
					continue
				var p: = Vector2(c.x + (gx - g.x) * pps, c.y + (g.y - (gz + 1)) * pps)
				_clip_tex(e.tex, Rect2(p, Vector2(pps + 0.5, pps + 0.5)), mr)

	if tid != "" and not dz.has("dungeon"):
		var t: Dictionary = load(D).town(tid)
		var tt: Texture2D = load(D).tex(str(t.file))
		if tt != null:
			var p0: = Vector2(c.x + (float(t.x0) - me.x) * sc, c.y - (float(t.z0) - me.z) * sc)
			_clip_tex(tt, Rect2(p0, Vector2((float(t.x1) - float(t.x0)) * sc, (float(t.z0) - float(t.z1)) * sc)), mr)

	if mm != null and mm.has_method("p60_entities"):
		for e in mm.p60_entities():
			if not (e is Dictionary) or e.get("dead", false) or not bool(e.get("party", false)):
				continue
			var p: = Vector2(c.x + (float(e.get("x", 0.0)) - me.x) * sc, c.y - (float(e.get("z", 0.0)) - me.z) * sc)
			if not mr.grow(-2.0 * k).has_point(p):
				continue
			var col: Color = {"monster": Color("#e05a4a"), "player": Color("#ffffff"), "npc": Color("#ffd75a")}.get(str(e.get("kind", "")), Color(0, 0, 0, 0))
			if col.a > 0.0:
				draw_circle(p, 2.4 * k, col)

	var ch: Texture2D = mm._sign("mm_sign_character") if mm != null and mm.has_method("_sign") else null
	if ch != null:
		var hs: = ch.get_size() * 0.5 * k
		draw_set_transform(c, me.rot - PI * 0.5, Vector2.ONE)
		draw_texture_rect(ch, Rect2( - hs, hs * 2.0), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(c, 3.0 * k, Color.WHITE)

func _clip_tex(tx: Texture2D, dst: Rect2, mr: Rect2) -> void :
	var vis: = dst.intersection(mr)
	if tx == null or vis.size.x <= 0.0 or vis.size.y <= 0.0:
		return
	var ts: = tx.get_size()
	var sx: = ts.x / dst.size.x
	var sy: = ts.y / dst.size.y
	draw_texture_rect_region(tx, vis, Rect2((vis.position - dst.position) * Vector2(sx, sy), vis.size * Vector2(sx, sy)))




const P64_SLOP: = 6.0
const P64_CLOSE_PAD: = 12.0

func _btn_hit(id: String, p: Vector2) -> bool:
	if id == "close":
		return p409_close_tap().has_point(p)
	var pad: = (P64_CLOSE_PAD if id == "close" else 4.0) * k
	return (_btn[id] as Rect2).grow(pad).has_point(p)

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.pressed:
			if not _drag.is_empty():
				return
			var bid: = ""
			for id in ["out", "in", "world", "close"]:
				if _btn.has(id) and _btn_hit(id, ev.position):
					bid = id
					break
			_drag = {"idx": ev.index, "start": ev.position, "moved": false}
			if bid != "":
				_press = {"idx": ev.index, "id": bid}
				queue_redraw()
		else:
			if _drag.is_empty() or int(_drag.idx) != ev.index:
				return
			var moved: = bool(_drag.moved)
			_drag = {}
			if not _press.is_empty() and int(_press.idx) == ev.index:
				var id: = str(_press.id)
				_press = {}
				if not moved and not ev.canceled and _btn_hit(id, ev.position):
					_on_button(id)
				queue_redraw()
			elif not moved and not ev.canceled:
				p210_dot_tap(ev.position)
			if moved:
				_save()
	elif ev is InputEventScreenDrag:
		accept_event()
		if _drag.is_empty() or int(_drag.idx) != ev.index:
			return
		if not bool(_drag.moved):
			if (ev.position - (_drag.start as Vector2)).length() < P64_SLOP * k:
				return
			_drag.moved = true
			if not _press.is_empty():
				_press = {}
				queue_redraw()
		p63_move(pos + ev.relative / k)

func _on_button(id: String) -> void :
	match id:
		"close":
			close()
		"in":
			zoom = maxi(0, zoom - 1)
			_save()
		"out":
			zoom = mini(ZZ.size() - 1, zoom + 1)
			_save()
		"world":
			close()
			if root != null:
				root.open_window("world_map")
	queue_redraw()


func _top():
	return root.get("top") if root != null else null

func _mm_css() -> Rect2:
	var t = _top()
	if t == null or not is_instance_valid(t):
		var vs: = get_viewport_rect().size / k
		return Rect2(vs.x - 150.0, 0.0, 150.0, 150.0)
	var r: Rect2 = t.minimap_rect()
	r.position += (t as Control).get_global_rect().position
	return Rect2(r.position / k, r.size / k)

func _f_top_css() -> float:
	var h = root.main.get("hud") if root != null and root.main != null else null
	if h == null or not is_instance_valid(h) or not h.has_method("_pr"):
		return get_viewport_rect().size.y / k * 0.5
	var y: = INF
	for f in h.F_ROW:
		y = minf(y, h._pr(float(f[0]), float(f[1])).y - (27.0 + 16.0) * float(h._k()))
	return y / k

func _skills_left_css() -> float:
	var vs: = get_viewport_rect().size / k
	var h = root.main.get("hud") if root != null and root.main != null else null
	if h == null or not is_instance_valid(h) or not h.has_method("_pr"):
		return vs.x * 0.7
	var x: = INF
	for row in [h.F_ROW, h.Q_ROW]:
		for f in row:
			x = minf(x, h._pr(float(f[0]), float(f[1])).x)
	return minf(x / k - 34.0, vs.x * 0.7)

func _free_rect() -> Rect2:
	var vs: = get_viewport_rect().size / k
	var mm: = _mm_css()
	var right: = minf(mm.position.x - 40.0 - 6.0, _skills_left_css() - 6.0)
	var top: = clampf(mm.end.y - 40.0, 6.0, vs.y * 0.4)
	return Rect2(right - W, top, W, maxf(0.0, vs.y - 8.0 - top))

func _home(s: Vector2) -> Vector2:
	var fr: = _free_rect()
	return Vector2(fr.end.x - s.x, fr.position.y)


func p63_move(np: Vector2) -> void :
	var vs: = get_viewport_rect().size / k
	var s: = _size_css()
	pos = Vector2(clampf(np.x, 0.0, maxf(0.0, vs.x - s.x)), clampf(np.y, 0.0, maxf(0.0, vs.y - s.y)))
	position = pos * k


func p142_dungeon(dz: Dictionary, mr: Rect2, me: Dictionary, sc: float, c: Vector2) -> void :
	var mm = _mm()
	var t: Texture2D = mm._p124_t(str(dz.dungeon)) if mm != null and mm.has_method("_p124_t") else null
	if t == null:
		return
	var dp: Dictionary = dz.get("dungeonPx", {})
	var ppu: = float(dp.get("pxPerU", 0.888889))
	var su: = float(t.get_width()) / ppu
	var x0: = - float(dp.get("cx", 512.0)) / ppu
	var z0: = float(dp.get("cy", 512.0)) / ppu
	_clip_tex(t, Rect2(Vector2(c.x + (x0 - float(me.x)) * sc, c.y - (z0 - float(me.z)) * sc), Vector2(su, su) * sc), mr)
	var fb: Texture2D = mm._p124_t("res://assets/map/dungeon/mm_dungeonfloor.webp")
	if fb != null and str(dz.get("floor", "")) != "":
		var bs: = Vector2(18, 18) * k
		var bp: = Vector2(mr.get_center().x - bs.x * 0.5, mr.position.y + 3.0 * k)
		draw_texture_rect(fb, Rect2(bp, bs), false)
		UiTheme.text(self, Vector2(bp.x, UiTheme.baseline(bp.y, bs.y, 8.0 * k)), str(dz.floor), 8.0 * k, Color.WHITE, 700, 
			HORIZONTAL_ALIGNMENT_CENTER, bs.x, true)


var p146_dz: = 3
var p146_fz: = 1
var p146_in: = false








const P210_ZC: = [1.25, 0.8, 0.5, 0.32, 0.2]
const P210_MAP_DIR: = "res://assets/map/"
const P210_PARTY: = Color("#4ade4a")
const P210_RING: = Color(0, 0.08, 0.02, 0.75)
const P210_FS: = 10.0
const P210_FS_SMALL: = 9.5
var p210_man: = {}
var p210_tex: Texture2D = null
var p210_sign: Texture2D = null
var p210_tried: = false
var p210_view: = {}
var p210_dots: Array = []
var p210_tip: = {}
var p210_car: Texture2D = null

func p210_load() -> void :
	if p210_tried:
		return
	p210_tried = true
	var txt: = FileAccess.get_file_as_string(P210_MAP_DIR + "manifest.json")
	var m = JSON.parse_string(txt) if txt != "" else null
	if m is Dictionary:
		p210_man = m

	var sb: = FileAccess.get_file_as_bytes(P210_MAP_DIR + "ui/mm_sign_character.png")
	if sb.size() > 0:
		var img: = Image.new()
		if img.load_png_from_buffer(sb) == OK:
			p210_sign = ImageTexture.create_from_image(img)


func p210_a8(zone_id: String, x: float, z: float):
	var zd = (p210_man.get("zones", {}) as Dictionary).get(zone_id)
	if not (zd is Dictionary) or not (zd.get("rect") is Dictionary) or zd.get("ox") == null or zd.get("oz") == null:
		return null
	var su: = float(p210_man.get("sectorU", 288.0))
	return Vector2(float(zd.rect.x0) + (x - float(zd.ox)) / su, float(zd.rect.y0) + (z - float(zd.oz)) / su)


func p210_j8(gx: float, gz: float) -> Vector2:
	var r: Rect2 = p210_view.rect
	return Vector2(r.get_center().x + (gx - float(p210_view.cgx)) * float(p210_view.pps), r.get_center().y + (float(p210_view.cgz) - gz) * float(p210_view.pps))

func p210_zc() -> float:
	return float(P210_ZC[clampi(zoom, 0, P210_ZC.size() - 1)])


func p210_draw(mr: Rect2, me: Dictionary) -> bool:
	p210_load()
	var pc: Dictionary = p210_man.get("parchment", {})
	if pc.is_empty() or not load("res://scripts/ui/map_tiles.gd").ok() or root == null or root.main == null:
		return false
	var zid: = str(root.main.zone_id)
	var g = p210_a8(zid, float(me.x), float(me.z))
	if g == null:
		g = load(D).sector(float(me.x), float(me.z))
	var zc: = p210_zc()
	var pps: = zc * float(pc.pxPerSector) * k


	var w: = float(pc.wPx) / float(pc.pxPerSector)
	var h: = float(pc.hPx) / float(pc.pxPerSector)
	var cx: float = p210_clamp(g.x, float(pc.originGx), float(pc.originGx) + w, mr.size.x * 0.5 / pps)
	var cz: float = p210_clamp(g.y, float(pc.northGz) - h, float(pc.northGz), mr.size.y * 0.5 / pps)
	p210_view = {"cgx": cx, "cgz": cz, "pps": pps, "rect": mr}
	var o: = p210_j8(float(pc.originGx), float(pc.northGz))
	load("res://scripts/ui/map_tiles.gd").draw(self, Rect2(o, Vector2(float(pc.wPx), float(pc.hPx)) / float(pc.pxPerSector) * pps), mr)
	p210_world(mr, zc, p210_j8(g.x, g.y))
	load("res://scripts/ui/unique_marks.gd").draw(self, mr, p_um_px, zc, k)

	p210_dots.clear()
	if root.get("party_members") is Array:
		var ents = root.main.get("ents")
		for pm in root.party_members:
			if not (pm is Dictionary):
				continue
			var pe = ents.get(int(pm.get("entityId", -1))) if ents is Dictionary else null
			var ps = p210_a8(zid, float(pe.bx), float(pe.bz)) if pe is Object and is_instance_valid(pe)\
			else p210_a8(str(pm.get("zoneId", zid)), float(pm.get("x", 0.0)), float(pm.get("z", 0.0)))
			if ps == null:
				continue
			var pp: = p210_j8(ps.x, ps.y)
			if mr.grow(-2.0 * k).has_point(pp):
				var p211_ch: int = load("res://scripts/ui/party_window.gd").p211_other_channel(pm)
				draw_circle(pp, 4.0 * k, P210_PARTY if p211_ch < 0 else Color(0.62, 0.63, 0.66))
				draw_arc(pp, 4.0 * k, 0, TAU, 20, P210_RING, 1.5 * k, true)
				if p211_ch >= 0:
					load("res://scripts/ui/party_window.gd").p211_map_label(self, pp + Vector2(5.0 * k, p211_fs() * 0.35), "CH %d" % p211_ch, p211_fs())
				p210_dots.append([pp, str(pm.get("name", "")) + ((" (CH %d)" % p211_ch) if p211_ch >= 0 else "")])
	p210_caravan(mr)

	var mp: = p210_j8(g.x, g.y)
	if p210_sign != null:
		var sz: = Vector2(p210_sign.get_width(), p210_sign.get_height()) * 1.4 * k
		draw_set_transform(mp, float(me.rot) - PI / 2.0, Vector2.ONE)
		draw_texture_rect(p210_sign, Rect2( - sz * 0.5, sz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(mp, 4.0 * k, Color.WHITE)
	p210_draw_tip(mr)
	return true


func p210_world(mr: Rect2, zc: float, me_px: Vector2) -> void :
	var DD = load(D)
	var taken: Array = [Rect2(me_px - Vector2(8, 8) * k, Vector2(16, 16) * k)]
	for m in DD.data().get("markers", []):

		var sec: Vector2 = DD.sector(float(m.x), float(m.z))
		var dst: = p_mark_rect(p210_j8(sec.x, sec.y), Vector2(float(m.w), float(m.h)), zc)
		if not dst.intersects(mr):
			continue
		if not p_atlas_blit(str(m.icon), dst, mr):
			_clip_tex(DD.tex(str(m.icon)), dst, mr)
		if str(m.get("opens", "")) != "":
			taken.append(Rect2(dst.position + dst.size * 0.2, dst.size * 0.6))
	for t in [-1, 0, 1, 2]:
		if (t == 1 and zc < DD.ZOOM_T1) or (t == 2 and zc < DD.ZOOM_T2):
			continue
		var fs: = (P210_FS if t <= 0 else P210_FS_SMALL) * k
		var wt: = 700 if t < 2 else 400
		for l in DD.data().get("labels", []):
			if int(l.tier) != t:
				continue
			var sec: Vector2 = DD.sector(float(l.x), float(l.z))
			var p: = p210_j8(sec.x, sec.y)
			if not mr.grow(200.0 * k).has_point(p):
				continue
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


func p210_caravan(mr: Rect2) -> void :
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc == null or root == null or root.main == null:
		return
	var cp: Dictionary = jc.caravan_pos(root.main)
	if cp.is_empty():
		return
	var g = p210_a8(str(cp.zone), float(cp.x), float(cp.z))
	if g == null:
		return
	var p: = p210_j8(g.x, g.y)
	if not mr.has_point(p):
		return
	if p210_car == null and ResourceLoader.exists(P210_MAP_DIR + "ui/xy_merchant.png"):
		p210_car = load(P210_MAP_DIR + "ui/xy_merchant.png")
	var sz: = Vector2(20, 20) * k
	if p210_car != null:
		draw_texture_rect(p210_car, Rect2(p - sz * 0.5, sz), false)
	var fs: = P210_FS_SMALL * k
	var tw: = UiTheme.text_w("Caravan", fs, 700)
	UiTheme.text(self, Vector2(p.x - tw * 0.5, p.y + sz.y * 0.32 + fs * 0.85), "Caravan", fs, Color.WHITE, 700)


func p210_dot_tap(pos: Vector2) -> bool:
	var best: = -1
	var bd: = 16.0 * k
	for i in p210_dots.size():
		var d: = (p210_dots[i][0] as Vector2).distance_to(pos)
		if d < bd and str(p210_dots[i][1]) != "":
			bd = d
			best = i
	if best < 0:
		return false
	p210_tip = {"name": str(p210_dots[best][1]), "pos": p210_dots[best][0], "until": Time.get_ticks_msec() + 3000}
	queue_redraw()
	return true


func p210_draw_tip(mr: Rect2) -> void :
	if p210_tip.is_empty():
		return
	if Time.get_ticks_msec() > int(p210_tip.until):
		p210_tip = {}
		return
	var nm: = str(p210_tip.name)
	for dd in p210_dots:
		if str(dd[1]) == nm:
			p210_tip.pos = dd[0]
			break
	var fs: = p211_fs()
	var w: = UiTheme.text_w(nm, fs, 400)
	var p: Vector2 = p210_tip.pos
	var x: = clampf(p.x - w * 0.5, mr.position.x, maxf(mr.position.x, mr.end.x - w))
	var y: = maxf(p.y - 6.0 * k, mr.position.y + fs)
	load("res://scripts/ui/party_window.gd").p211_map_label(self, Vector2(x, y), nm, fs)


static func p210_clamp(v: float, lo: float, hi: float, half: float) -> float:
	return (lo + hi) * 0.5 if hi - lo <= half * 2.0 + 1e-06 else clampf(v, lo + half, hi - half)


func p211_fs() -> float:
	return clampf(7.0 * pow(p210_zc() / 0.5, 0.3), 5.5, 9.0) * k






func p409_close_tap() -> Rect2:
	if not _btn.has("close"):
		return Rect2()
	var cr: Rect2 = _btn["close"]
	return cr.grow(P64_CLOSE_PAD * k).merge(OSkin.close_tap(cr, k))

func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(point) or (visible and p409_close_tap().has_point(point))







func p_mark_rect(p: Vector2, art: Vector2, zc: float) -> Rect2:
	var true_r: = Rect2(p, art * zc * k)
	if zc >= 0.4:
		return true_r
	var sz: = art * 0.4 * k
	return Rect2(true_r.get_center() - sz * 0.5, sz)


func p_um_px(zone_id: String, x: float, z: float):
	var s = p210_a8(zone_id, x, z)
	return p210_j8(s.x, s.y) if s != null else null


func _exit_tree() -> void :
	if not visible:
		return
	load("res://scripts/ui/unique_marks.gd").hold("mini", false)
	load("res://scripts/ui/map_tiles.gd").hold("mini", false)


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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	draw_texture_rect_region(A.tex, vis, Rect2(src.position + (vis.position - dst.position) * s, vis.size * s))
	return true
