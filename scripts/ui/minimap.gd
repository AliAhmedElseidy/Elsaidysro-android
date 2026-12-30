class_name UiMinimap
extends Control





















signal quick_pressed(which: String)
signal world_map_pressed()

const MAP_DIR: = "res://assets/map/"
const SETTINGS: = "user://settings.cfg"

const N9: = 160.0
const IRT: = 70.0
const ZZ: = [40.0, 70.0, 110.0, 170.0]
const DEFAULT_ZOOM: = 1
const TILE_LRU: = 64
const REDRAW_S: = 0.1


const P9: = {
	"monster": Color("#e04545"), "player": Color("#4a90e8"), "npc": Color("#4ade4a"), 
	"ground_item": Color("#d8b93a"), "self": Color("#ffffff"), 
}
const MAP_FILL: = Color("#05070a")
const CANVAS_BG: = Color("#0a0d08")


const ZONE_NAMES: = {
	"jangan_province": "Jangan", "jangan": "Jangan", "jangan_world_deprecated": "Jangan", 
	"donwhang_province": "Donwhang", "donwhang_deprecated": "Donwhang", "hotan_province": "Hotan", 
	"europe_province": "Constantinople", "samarkand_province": "Samarkand", "ctf_arena": "Capture the Flag", "sook_ctf": "Capture the Flag", "zealot_hideout": "Zealots Hideout", "kalia_hideout": "Kalia's Hideout", "battle_arena_random": "Battle Arena", "arena_score_8": "Score (S)", 
	"zone_city": "Donggu City", "zone_field": "Donggu Plains", "zone_hills_test": "Hills Test", 
}


const TEXT: = Color(0.92, 0.92, 0.93)
const TEXT_DIM: = Color(0.82, 0.83, 0.85)
const RING: = Color(1, 1, 1, 0.34)
const BORDER: = Color(1, 1, 1, 0.62)
const BORDER_HI: = Color(1, 1, 1, 0.9)
const BTN_BG: = Color(8 / 255.0, 10 / 255.0, 14 / 255.0, 0.78)
const QUICK_BG: = Color(8 / 255.0, 10 / 255.0, 14 / 255.0, 0.85)
const PILL_BG: = Color(8 / 255.0, 10 / 255.0, 14 / 255.0, 0.62)
const DOT_OK: = Color("#5dbb63")
const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const MS: = 80.0 / 140.0
const MM_C: = Vector2(64.5, 108.5)
const MM_R: = 52.0
const MM_WORLD: = Rect2(99, 47, 24, 24)
const MM_ZIN: = Rect2(107, 136, 20, 20)
const MM_ZOUT: = Rect2(90, 152, 20, 20)



class ArtBtn extends Control:
	signal pressed
	var tex: Texture2D
	var tex_press: Texture2D
	var art_rect: = Rect2()
	var disabled: = false
	var down: = false
	func _ready() -> void :
		draw.connect( func():
			var t: = tex_press if down and tex_press != null else tex
			if t != null:
				draw_texture_rect(t, art_rect, false, Color(1, 1, 1, 0.5) if disabled else Color.WHITE))
	func _gui_input(ev: InputEvent) -> void :
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if ev.pressed:
				down = not disabled
			elif down:
				down = false
				if Rect2(Vector2.ZERO, size).has_point(ev.position):
					pressed.emit()
			queue_redraw()

const CLIP_SHADER: = "\nshader_type canvas_item;\nuniform vec2 center;\nuniform float radius;\nvarying vec2 lp;\nvoid vertex() { lp = VERTEX; }\nvoid fragment() { COLOR.a *= clamp(radius - length(lp - center) + 0.5, 0.0, 1.0); }\n"








var k: = 2.0:
	set(v):
		if is_equal_approx(v, k):
			return
		k = v
		if is_node_ready():
			_build()


var _zone: = ""
var _has_self: = false
var _sx: = 0.0
var _sz: = 0.0
var _rot: = 0.0
var _entities: Array = []
var _zoom: = DEFAULT_ZOOM
var _dirty: = true
var _since: = 0.0
var _coord_xz: = Vector2i(1 << 30, 1 << 30)
var _quest_dot: = false
var _macro_dot: = false
var _last_tap: = 0


var _manifest: Dictionary = {}
var _available: = {}
var _tiles: = {}
var _tick: = 0
var _signs: = {}
var _mutex: = Mutex.new()
var _done: Array = []
var _tasks: Array = []
var loaded_tiles: PackedStringArray = []


var _root: Control
var _label: Label
var _wrap: Panel
var _map: Control
var _world_btn
var _zoom_out
var _zoom_in
var _zoom_pad: Control = null
var _frame: Control = null
var _orig: = false
var _coords_y: Label = null
var _coords: Label
var _quick: Array = []
var _dots: Array = []
var _font: SystemFont
var _font_bold: SystemFont
var _mat: ShaderMaterial
var _prim_pts: = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _prim_uv: = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
var _prim_col: = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _arrow_pts: = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Roboto", "Arial", "sans-serif"])
	_font_bold = SystemFont.new()
	_font_bold.font_names = _font.font_names
	_font_bold.font_weight = 700
	_load_manifest()
	_load_zoom()
	_build()


func _exit_tree() -> void :
	var mb = get_node_or_null("/root/Bench")
	if not _tasks.is_empty():
		if mb != null and mb.has_method("p20zf_crumb"):
			mb.p20zf_crumb("EXIT minimap waits %d tile tasks" % _tasks.size())
	for t in _tasks:
		if mb != null and mb.has_method("p_orphan"):
			mb.p_orphan(int(t))
		else:
			WorkerThreadPool.wait_for_task_completion(t)
	_tasks.clear()




func set_zone(zone_id: String) -> void :
	if zone_id == _zone:
		return
	_zone = zone_id
	_apply_zone()


func set_self(x: float, z: float, heading_rad: float) -> void :
	_has_self = true
	_sx = x
	_sz = z
	_rot = heading_rad
	_dirty = true
	var c: = Vector2i(roundi(x), roundi(z))
	if c != _coord_xz:
		_coord_xz = c
		_set_coords("%d, %d" % [c.x, c.y])


func set_entities(list: Array) -> void :
	_entities = list
	_dirty = true



func set_quest_dot(on: bool) -> void :
	_quest_dot = on
	if _dots.size() == 2:
		_dots[0].visible = on


func set_macro_dot(on: bool) -> void :
	_macro_dot = on
	if _dots.size() == 2:
		_dots[1].visible = on




func _load_manifest() -> void :
	var txt: = FileAccess.get_file_as_string(MAP_DIR + "manifest.json")
	var m = JSON.parse_string(txt) if txt != "" else null
	if m is Dictionary:
		_manifest = m
		for n in _manifest.get("detail", {}).get("available", []):
			_available[String(n)] = true
	else:
		push_warning("UiMinimap: manifest.json missing - fallback map only")



func _zone_def(zone_id: String) -> Dictionary:
	if zone_id == "" or _manifest.is_empty():
		return {}
	return _manifest.get("zones", {}).get(zone_id, {})



func _a8(zone_id: String, x: float, z: float) -> Variant:
	var r: = _zone_def(zone_id)
	if r.is_empty():
		return null
	var su: = float(_manifest.sectorU)
	return Vector2(float(r.rect.x0) + (x - float(r.ox)) / su, float(r.rect.y0) + (z - float(r.oz)) / su)





func _tile(gx: int, gz: int) -> Variant:
	var n: = "%dx%d" % [gx, gz]
	if not _available.has(n):
		return null
	var e: Variant = _tiles.get(n)
	if e == null:
		if _tiles.size() >= TILE_LRU:
			var old: = ""
			var best: = 1 << 62
			for key in _tiles:
				if _tiles[key].last < best:
					best = _tiles[key].last
					old = key
			if old != "":
				_tiles.erase(old)
		e = {"tex": null, "state": "loading", "last": _tick}
		_tiles[n] = e
		var dn: Array = _done
		var mx: Mutex = _mutex
		var sc = get_script()
		_tasks.append(WorkerThreadPool.add_task( func(): sc.p_decode(n, dn, mx), false, "minimap tile"))
	_tick += 1
	e.last = _tick
	return e


func _decode_tile(n: String) -> void :
	var bytes: = FileAccess.get_file_as_bytes(MAP_DIR + "detail/" + n + ".webp")
	var img: Image = null
	if bytes.size() > 0:
		img = Image.new()
		if img.load_webp_from_buffer(bytes) == OK:
			img.generate_mipmaps()
		else:
			img = null
	_mutex.lock()
	_done.append([n, img])
	_mutex.unlock()


func _collect_tiles() -> void :
	if _tasks.is_empty():
		return
	var i: = _tasks.size() - 1
	while i >= 0:
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
		i -= 1
	_mutex.lock()
	var done: = _done.duplicate()
	_done.clear()
	_mutex.unlock()
	for d in done:
		var e: Variant = _tiles.get(d[0])
		if e == null:
			continue
		if d[1] == null:
			e.state = "missing"
			continue
		e.tex = ImageTexture.create_from_image(d[1])
		e.state = "ready"
		loaded_tiles.append(d[0])
		_dirty = true



func _sign(n: String) -> Texture2D:
	if _signs.has(n):
		return _signs[n]
	var tex: Texture2D = null
	var bytes: = FileAccess.get_file_as_bytes(MAP_DIR + "ui/" + n + ".png")
	if bytes.size() > 0:
		var img: = Image.new()
		if img.load_png_from_buffer(bytes) == OK:
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	_signs[n] = tex
	return tex




func _build() -> void :
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_quick.clear()
	_dots.clear()
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.size = Vector2(80, 138) * k
	add_child(_root)
	_orig = true
	_coords_y = null
	_zoom_pad = null
	_frame = null
	_build_orig()



func _build_quick(qy: float) -> void :
	var icons0: = _load_quick_icons()
	var icon_by: = {"bug": icons0[0], "quests": icons0[1], "macro": icons0[2]}
	var names: = ["macro", "quests", "bug"]
	var dot_by: = {}
	for i in 3:
		var b: = Button.new()
		b.position = Vector2(-20 + 32 * i, qy) * k
		b.size = Vector2(28, 28) * k
		b.focus_mode = Control.FOCUS_NONE
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		var which: String = names[i]
		var mt: Texture2D = p83_macro_tex() if which == "macro" else null
		if mt == null:
			var mp: = "res://assets/ui/menu/%s.png" % ("bug_report" if which == "bug" else "quests")
			mt = load(mp) if ResourceLoader.exists(mp) else null
		if mt != null:
			b.icon = mt
			b.expand_icon = true
			var empty: = StyleBoxEmpty.new()
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				b.add_theme_stylebox_override(st, empty)
		else:
			b.icon = icon_by[which]
			_style_button(b, QUICK_BG, 5.0)
		b.pressed.connect( func(): quick_pressed.emit(which))
		_root.add_child(b)
		load("res://scripts/ui/press_fx.gd").attach_button(b)
		_quick.append(b)
		if which != "bug":

			var d: = Panel.new()
			d.mouse_filter = Control.MOUSE_FILTER_IGNORE
			d.position = Vector2(28 - 9 + 3, -3) * k
			d.size = Vector2(9, 9) * k
			var ds: = StyleBoxFlat.new()
			ds.bg_color = DOT_OK
			ds.border_color = Color(0.047, 0.04, 0.03)
			ds.set_border_width_all(maxi(1, roundi(k)))
			ds.set_corner_radius_all(999)
			ds.anti_aliasing = true
			ds.shadow_color = Color(DOT_OK, 0.9)
			ds.shadow_size = roundi(2.5 * k)
			d.add_theme_stylebox_override("panel", ds)
			b.add_child(d)
			dot_by[which] = d
	_dots = [dot_by["quests"], dot_by["macro"]]
	_dots[0].visible = _quest_dot
	_dots[1].visible = _macro_dot



func _mm(r: Rect2) -> Rect2:
	return Rect2(r.position * MS * k, r.size * MS * k)

func _build_orig() -> void :
	var gold: = OSkin.TITLE_TEXT

	var mr: = _mm(Rect2(MM_C - Vector2(MM_R, MM_R), Vector2(MM_R, MM_R) * 2.0))
	_wrap = Panel.new()
	_wrap.position = mr.position
	_wrap.size = mr.size
	_wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	var bgs: = StyleBoxFlat.new()
	bgs.bg_color = CANVAS_BG
	bgs.set_corner_radius_all(roundi(mr.size.x * 0.5))
	bgs.corner_detail = 16
	bgs.anti_aliasing = true
	_wrap.add_theme_stylebox_override("panel", bgs)
	_wrap.gui_input.connect(_on_wrap_input)
	_root.add_child(_wrap)
	_map = Control.new()
	_map.position = Vector2.ZERO
	_map.size = mr.size
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _mat == null:
		var sh: = Shader.new()
		sh.code = CLIP_SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
	_mat.set_shader_parameter("center", _map.size * 0.5)
	_mat.set_shader_parameter("radius", _map.size.x * 0.5)
	_map.material = _mat
	_map.draw.connect(_draw_map)
	_wrap.add_child(_map)

	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.size = Vector2(140, 184) * MS * k
	_frame.draw.connect( func():
		var t: = OSkin.tex("map/mm_window")
		if t != null:
			_frame.draw_texture_rect(t, Rect2(Vector2.ZERO, _frame.size), false))
	_root.add_child(_frame)

	_label = Label.new()
	_label.position = Vector2(5, 5) * MS * k
	_label.size = Vector2(118, 23) * MS * k
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.clip_text = true
	_label.add_theme_font_override("font", _font_bold)
	_label.add_theme_font_size_override("font_size", roundi(8.5 * k))
	_label.add_theme_color_override("font_color", gold)
	_shadow(_label)
	_root.add_child(_label)

	var cf: = FontVariation.new()
	cf.base_font = _font
	var ts: = TextServerManager.get_primary_interface()
	cf.opentype_features = {ts.name_to_tag("tnum"): 1}
	_coords = _band_label(cf, Rect2(8, 29, 56, 17))
	_coords_y = _band_label(cf, Rect2(67, 29, 56, 17))

	var wb: = ArtBtn.new()
	var wr: = _mm(MM_WORLD)
	var hs: = 22.0 * k
	wb.position = wr.get_center() - Vector2(hs, hs) * 0.5
	wb.size = Vector2(hs, hs)
	wb.art_rect = Rect2(wr.position - wb.position, wr.size)
	wb.tex = OSkin.tex("map/mm_map_button")
	wb.tex_press = OSkin.tex("map/mm_map_button_press")
	wb.mouse_filter = Control.MOUSE_FILTER_STOP
	wb.pressed.connect( func(): world_map_pressed.emit())
	_root.add_child(wb)
	_world_btn = wb

	_zoom_in = _art_only(MM_ZIN, "map/mm_zoomin")
	_zoom_out = _art_only(MM_ZOUT, "map/mm_zoomout")
	var zi_r: = _mm(MM_ZIN)
	var zo_r: = _mm(MM_ZOUT)
	var pad: = Rect2(zi_r.get_center(), Vector2.ZERO).expand(zo_r.get_center()).grow(11.0 * k)
	_zoom_pad = Control.new()
	_zoom_pad.position = pad.position
	_zoom_pad.size = pad.size
	_zoom_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	_zoom_pad.gui_input.connect(_on_zoom_pad)
	_root.add_child(_zoom_pad)
	_build_quick(108.0)
	if _coord_xz.x != 1 << 30:
		_set_coords("%d, %d" % [_coord_xz.x, _coord_xz.y])
	else:
		_coords.visible = false
		_coords_y.visible = false
	_apply_zone()

func _band_label(cf: Font, r: Rect2) -> Label:
	var l: = Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = r.position * MS * k
	l.size = r.size * MS * k
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.add_theme_font_override("font", cf)
	l.add_theme_font_size_override("font_size", roundi(7.5 * k))
	l.add_theme_color_override("font_color", Color.WHITE)
	_shadow(l)
	_root.add_child(l)
	return l

func _art_only(r_art: Rect2, key: String) -> ArtBtn:
	var b: = ArtBtn.new()
	var r: = _mm(r_art)
	b.position = r.position
	b.size = r.size
	b.art_rect = Rect2(Vector2.ZERO, r.size)
	b.tex = OSkin.tex(key)
	b.tex_press = OSkin.tex(key + "_press")
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(b)
	return b


var _zoom_down = null
func _on_zoom_pad(ev: InputEvent) -> void :
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	_zoom_pad.accept_event()
	var p: Vector2 = ev.position + _zoom_pad.position
	var near = _zoom_in if p.distance_to(_zoom_in.position + _zoom_in.size * 0.5) <= p.distance_to(_zoom_out.position + _zoom_out.size * 0.5) else _zoom_out
	if ev.pressed:
		_zoom_down = near
		near.down = not near.disabled
		near.queue_redraw()
		return
	var was = _zoom_down
	_zoom_down = null
	for b in [_zoom_in, _zoom_out]:
		if b.down:
			b.down = false
			b.queue_redraw()
	if was == near and not near.disabled:
		_set_zoom(_zoom - 1 if near == _zoom_in else _zoom + 1)


func _shadow(l: Label) -> void :
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", roundi(k))
	l.add_theme_constant_override("shadow_outline_size", maxi(1, roundi(1.5 * k)))


func _style_button(b: Button, bg: Color, radius: float) -> void :
	var bw: = maxi(1, roundi(k))
	var mk: = func(border: Color, fill: Color) -> StyleBoxFlat:
		var s: = StyleBoxFlat.new()
		s.bg_color = fill
		s.border_color = border
		s.set_border_width_all(bw)
		s.set_corner_radius_all(roundi(radius * k))
		s.anti_aliasing = true
		s.shadow_color = Color(0, 0, 0, 0.6)
		s.shadow_size = roundi(2 * k)
		s.shadow_offset = Vector2(0, k)
		s.content_margin_left = 0
		s.content_margin_right = 0
		s.content_margin_top = 0
		s.content_margin_bottom = 0
		return s
	var normal: StyleBoxFlat = mk.call(BORDER, bg)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", mk.call(BORDER_HI, bg))
	b.add_theme_stylebox_override("pressed", mk.call(BORDER_HI, Color(0.16, 0.17, 0.19, bg.a)))
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", 
			"font_hover_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", 
			"icon_focus_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(c, TEXT if c.begins_with("font") else Color.WHITE)
	b.add_theme_color_override("font_disabled_color", TEXT)
	b.add_theme_color_override("icon_disabled_color", Color.WHITE)



func _load_quick_icons() -> Array:
	var out: Array = [null, null, null]
	var txt: = FileAccess.get_file_as_string("res://data/ui_icons.json")
	var j = JSON.parse_string(txt) if txt != "" else null
	if not (j is Dictionary):
		return out
	var px: = maxi(1, roundi(18 * k))
	var hexc: = TEXT.to_html(false)
	var keys: = ["quick_bug", "quick_quests", "quick_macro"]
	for i in 3:
		var d: Dictionary = j.get("icons", {}).get(keys[i], {})
		if d.is_empty():
			continue
		var paint: = "fill=\"#%s\"" % hexc
		if String(d.get("mode", "fill")) == "stroke":
			paint = "fill=\"none\" stroke=\"#%s\"" % hexc
		var svg: = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" viewBox=\"%s\" %s>%s</svg>" % [
			px, px, d.get("viewBox", "0 0 512 512"), paint, String(d.get("body", "")).replace("currentColor", "#" + hexc)]
		var img: = Image.new()
		if img.load_svg_from_string(svg, 1.0) == OK:
			out[i] = ImageTexture.create_from_image(img)
	return out


func _set_coords(t: String) -> void :
	if _coords == null:
		return
	if _coords_y != null:
		var parts: = t.split(",")
		_coords.visible = true
		_coords_y.visible = true
		_coords.text = "X:%s" % parts[0].strip_edges()
		_coords_y.text = "Y:%s" % (parts[1].strip_edges() if parts.size() > 1 else "")


func _apply_zone() -> void :
	if _root == null:
		return
	_root.visible = _zone != ""
	_label.text = ZONE_NAMES.get(_zone, _zone.capitalize())
	var u: = not _zone_def(_zone).is_empty()
	_world_btn.visible = u
	_zoom_out.visible = u
	_zoom_in.visible = u
	if _zoom_pad != null:
		_zoom_pad.visible = u
	_refresh_zoom_buttons()
	_dirty = true




func _load_zoom() -> void :
	var cf: = ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		var v = cf.get_value("ui", "minimap_zoom", DEFAULT_ZOOM)
		if typeof(v) == TYPE_INT and v >= 0 and v < ZZ.size():
			_zoom = v


func _set_zoom(i: int) -> void :
	i = clampi(i, 0, ZZ.size() - 1)
	if i == _zoom:
		return
	_zoom = i
	var cf: = ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("ui", "minimap_zoom", i)
	cf.save(SETTINGS)
	_refresh_zoom_buttons()
	_dirty = true
	_since = REDRAW_S


func _refresh_zoom_buttons() -> void :
	_zoom_out.disabled = _zoom == ZZ.size() - 1
	_zoom_in.disabled = _zoom == 0
	_zoom_out.queue_redraw()
	_zoom_in.queue_redraw()



func _on_wrap_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		var now: = Time.get_ticks_msec()
		if now - _last_tap < 360:
			return
		_last_tap = now
		accept_event()
		world_map_pressed.emit()




func _process(delta: float) -> void :
	_collect_tiles()
	_since += delta
	if _dirty and _since >= REDRAW_S and _map != null:
		_since = 0.0
		_dirty = false
		_map.queue_redraw()


func _draw_map() -> void :
	var f: = _map.size.x / N9
	var r: = N9 * 0.5
	if not _has_self or _zone == "":
		return
	var u: = not _zone_def(_zone).is_empty()
	var rng: float = ZZ[_zoom] if u else IRT
	var s: = r / rng
	var g: Variant = _a8(_zone, _sx, _sz) if u else null
	_map.draw_rect(Rect2(Vector2.ZERO, _map.size), MAP_FILL)
	if g != null and _zone_def(_zone).has("dungeon"):
		p124_dungeon(_zone_def(_zone), s, f)
	elif g != null:
		_draw_tiles(g, 288.0 * s, f)
		p60_town_overlay(s, f)


	for e in _entities:
		if not (e is Dictionary) or e.get("dead", false):
			continue
		var px: = r + (float(e.get("x", 0.0)) - _sx) * s
		var py: = r - (float(e.get("z", 0.0)) - _sz) * s
		if px < -4 or px > N9 + 4 or py < -4 or py > N9 + 4:
			continue
		var kind: = String(e.get("kind", ""))
		var p: = Vector2(px, py) * f
		if u:
			match kind:
				"monster":
					_sign_at("mm_sign_unique" if String(e.get("rarity", "")) == "unique" else "mm_sign_monster", p, P9.monster, f)
				"player":
					_sign_at("mm_sign_party" if e.get("party", false) else "mm_sign_otherplayer", p, P9.player, f)
				"npc":
					_sign_at("mm_sign_animal" if String(e.get("npc_id", "")).begins_with("carrier_") else "mm_sign_npc", p, P9.npc, f)
				"pet", "growth_pet":
					_sign_at("mm_sign_animal", p, P9.ground_item, f)
				"ground_item":
					_map.draw_circle(p, 2.0 * f, P9.ground_item)
			continue
		if not P9.has(kind) or kind == "self":
			continue
		var rad: = 3.2 if kind == "player" else (2.0 if kind == "ground_item" else 2.8)
		_map.draw_circle(p, rad * f, P9[kind])
		if kind == "player":
			_map.draw_circle(p, rad * f, Color(1, 1, 1, 0.55), false, 1.0 * f)


	var c: = Vector2(r, r) * f
	var ch: = _sign("mm_sign_character") if u else null
	if ch != null:
		var hs: = ch.get_size() * 0.5 * f
		var rot: = _rot - PI * 0.5
		var corners: = [Vector2( - hs.x, - hs.y), Vector2(hs.x, - hs.y), Vector2(hs.x, hs.y), Vector2( - hs.x, hs.y)]
		for i in 4:
			_prim_pts[i] = c + corners[i].rotated(rot)
		_map.draw_primitive(_prim_pts, _prim_col, _prim_uv, ch)
	else:
		var a: = [Vector2(0, -7), Vector2(4.5, 5), Vector2(0, 2.5), Vector2(-4.5, 5)]
		for i in 4:
			_arrow_pts[i] = c + (a[i] * f).rotated(_rot)
		_map.draw_colored_polygon(_arrow_pts, P9.self)

	if u:
		_draw_party_arrows(r, s, f)
	p125_caravan(r, s, f)




func _draw_party_arrows(r: float, s: float, f: float) -> void :
	var ur = UiRoot.instance
	if ur == null or not (ur.get("party_members") is Array):
		return
	var t: = OSkin.tex("map/mm_sign_partyarrow")
	if t == null:
		return
	for pm in ur.party_members:
		if not (pm is Dictionary) or pm.get("x") == null or pm.get("z") == null:
			continue
		if pm.get("zoneId") != null and str(pm.zoneId) != _zone:
			continue
		var d: = Vector2((float(pm.x) - _sx) * s, - (float(pm.z) - _sz) * s)
		if d.length() <= r - 4.0:
			continue
		var dir: = d.normalized()
		var c: = (Vector2(r, r) + dir * (r - 7.0)) * f
		var hs: = t.get_size() * 0.5 * f
		var rot: = dir.angle() + PI * 0.5
		var corners: = [Vector2( - hs.x, - hs.y), Vector2(hs.x, - hs.y), Vector2(hs.x, hs.y), Vector2( - hs.x, hs.y)]
		for i in 4:
			_prim_pts[i] = c + corners[i].rotated(rot)
		_map.draw_primitive(_prim_pts, _prim_col, _prim_uv, t)



func _draw_tiles(g: Vector2, pps: float, f: float) -> void :
	var un: Dictionary = p216_tile_bounds()
	var hw: = N9 * 0.5 / pps
	var x0: = maxi(int(un.x0), floori(g.x - hw))
	var x1: = mini(int(un.x1), floori(g.x + hw))
	var z0: = maxi(int(un.z0), floori(g.y - hw))
	var z1: = mini(int(un.z1), floori(g.y + hw))
	var sz: = Vector2(pps + 0.5, pps + 0.5) * f
	for t in range(z0, z1 + 1):
		for gx in range(x0, x1 + 1):
			var e: Variant = _tile(gx, t)
			if e == null:
				continue
			if e.state != "ready":
				continue

			var p: = Vector2(N9 * 0.5 + (gx - g.x) * pps, N9 * 0.5 + (g.y - (t + 1)) * pps) * f
			_map.draw_texture_rect(e.tex, Rect2(p, sz), false)



func _sign_at(n: String, p: Vector2, col: Color, f: float, rad: = 2.8) -> void :
	var t: = _sign(n)
	if t != null:
		var sz: = t.get_size() * f
		_map.draw_texture_rect(t, Rect2(p - sz * 0.5, sz), false)
	else:
		_map.draw_circle(p, rad * f, col)





func p60_town_overlay(s: float, f: float) -> void :
	var D = load("res://scripts/ui/orig_map_data.gd")
	var id: String = D.town_at(_sx, _sz)
	if id == "":
		return
	var t: Dictionary = D.town(id)
	var tex: Texture2D = D.tex(str(t.file))
	if tex == null:
		return
	var r: = N9 * 0.5
	var p0: = Vector2(r + (float(t.x0) - _sx) * s, r - (float(t.z0) - _sz) * s) * f
	var sz: = Vector2((float(t.x1) - float(t.x0)) * s, (float(t.z0) - float(t.z1)) * s) * f
	_map.draw_texture_rect(tex, Rect2(p0, sz), false)


func p60_tile(gx: int, gz: int) -> Variant:
	return _tile(gx, gz)

func p60_entities() -> Array:
	return _entities







var _p65_down: = {}

func _p65_part(pos: Vector2) -> String:
	for pair in [[_zoom_in, "in"], [_zoom_out, "out"], [_world_btn, "world"]]:
		var c = pair[0]
		if c is Control and is_instance_valid(c) and (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().has_point(pos):
			return pair[1]
	if _wrap != null and is_instance_valid(_wrap) and _wrap.is_visible_in_tree() and _wrap.get_global_rect().has_point(pos):
		return "world"
	return ""

func _input(ev: InputEvent) -> void :
	if not (ev is InputEventScreenTouch) or ev.index < 1 or not is_visible_in_tree():
		return
	if ev.pressed:
		var p: = _p65_part(ev.position)
		if p != "":
			_p65_down[ev.index] = p
			get_viewport().set_input_as_handled()
		return
	var was = _p65_down.get(ev.index)
	_p65_down.erase(ev.index)
	if was == null or _p65_part(ev.position) != was:
		return
	get_viewport().set_input_as_handled()
	match str(was):
		"in": _set_zoom(_zoom - 1)
		"out": _set_zoom(_zoom + 1)
		_:
			var now: = Time.get_ticks_msec()
			if now - _last_tap < 360:
				return
			_last_tap = now
			world_map_pressed.emit()


func p83_macro_tex() -> Texture2D:
	for p in ["res://assets/ui/macro/hd/macro_default@2x.png", "res://assets/ui/macro/macro_default.png"]:
		if ResourceLoader.exists(p):
			return load(p)
	return null




var _p124_tex: = {}

func _p124_t(path: String) -> Texture2D:
	if not _p124_tex.has(path):
		_p124_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _p124_tex[path]

func p124_dungeon(zd: Dictionary, s: float, f: float) -> void :
	var t: = _p124_t(str(zd.dungeon))
	var dp: Dictionary = zd.get("dungeonPx", {})
	if t != null:
		var ppu: = float(dp.get("pxPerU", 0.888889))
		var su: = float(t.get_width()) / ppu
		var x0: = - float(dp.get("cx", 512.0)) / ppu
		var z0: = float(dp.get("cy", 512.0)) / ppu
		var r: = N9 * 0.5
		_map.draw_texture_rect(t, Rect2(Vector2(r + (x0 - _sx) * s, r - (z0 - _sz) * s) * f, Vector2(su, su) * s * f), false)
	var fb: = _p124_t("res://assets/map/dungeon/mm_dungeonfloor.webp")
	if fb != null and str(zd.get("floor", "")) != "":
		var bs: = Vector2(26, 26) * f
		var bp: = Vector2(N9 * 0.5 - 13.0, 6.0) * f
		_map.draw_texture_rect(fb, Rect2(bp, bs), false)
		UiTheme.text(_map, Vector2(bp.x, UiTheme.baseline(bp.y, bs.y, 10.0 * f)), str(zd.floor), 10.0 * f, Color.WHITE, 700, 
			HORIZONTAL_ALIGNMENT_CENTER, bs.x, true)



func p125_caravan(r: float, s: float, f: float) -> void :
	var jc = load("res://scripts/jobs/job_client.gd").instance
	var ur = UiRoot.instance
	if jc == null or ur == null or ur.main == null:
		return
	var cp: Dictionary = jc.caravan_pos(ur.main)
	if cp.is_empty() or str(cp.zone) != _zone:
		return
	var t: = _p124_t("res://assets/map/ui/xy_merchant.png")
	if t == null:
		return
	var d: = Vector2((float(cp.x) - _sx) * s, - (float(cp.z) - _sz) * s)
	if d.length() > r - 8.0:
		d = d.normalized() * (r - 8.0)
	var sz: = Vector2(18, 18) * f
	_map.draw_texture_rect(t, Rect2((Vector2(r, r) + d) * f - sz * 0.5, sz), false)





func p216_tile_bounds() -> Dictionary:
	var un: Dictionary = _manifest.union
	var zr = _zone_def(_zone).get("rect")
	if not (zr is Dictionary):
		return un
	return {"x0": mini(int(un.x0), int(zr.x0)), "x1": maxi(int(un.x1), int(zr.x1)), 
		"z0": mini(int(un.z0), int(zr.y0)), "z1": maxi(int(un.z1), int(zr.y1))}


static func p_decode(n: String, dn: Array, mx: Mutex) -> void :
	var bytes: = FileAccess.get_file_as_bytes(MAP_DIR + "detail/" + n + ".webp")
	var img: Image = null
	if bytes.size() > 0:
		img = Image.new()
		if img.load_webp_from_buffer(bytes) == OK:
			img.generate_mipmaps()
		else:
			img = null
	mx.lock()
	dn.append([n, img])
	mx.unlock()
