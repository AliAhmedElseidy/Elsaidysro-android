class_name UiMainMenu
extends Control








signal item_pressed(id: String)
signal closed

const ITEMS: = [
	["characteristic", "Character", "menu_characteristic"], 
	["inventory", "Inventory", "menu_inventory"], 
	["mastery", "Mastery", "menu_mastery"], 
	["alchemy", "Alchemy", "menu_alchemy"], 
	["quests", "Quests", "menu_quests"], 
	["party", "Party", "menu_party"], 
	["party_match", "Party Match", "menu_party_match"], 
	["social", "Friends", "menu_whispers"], 
	["event", "Events", "menu_event"], 
	["pvp", "PvP", "menu_pvp"], 
	["guild", "Guild", "menu_guild"], 
	["actions", "Actions", "menu_actions"], 
	["macro", "Macro", "menu_macro"], 
	["item_mall", "Item Mall", "menu_item_mall"], 
	["auctions", "Market", "menu_auctions"], 
	["ranking", "Rankings", "menu_ranking"], 
	["changelog", "Changelog", "menu_changelog"], 
	["job", "JOB", "menu_job"], 
	["sleep_mode", "Sleep Mode", "menu_sleep"], 
	["settings", "Settings", "menu_settings"], 
	["log_out", "Log out", "menu_log_out"], 
]
const HEAD_H: = 46.0
const ITEM_W: = 75.0
const ITEM_H: = 62.0
const GAP: = 2.0
const RING: = 36.8
const ICON: = 20.9

var k: = 2.0
var _logo: Texture2D
var _pressed: = -2
var _down_pos: = Vector2.ZERO

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://assets/ui/screens/logo.webp"):
		_logo = load("res://assets/ui/screens/logo.webp")
	visible = false

func open() -> void :
	k = UiTheme.k(get_viewport())
	visible = true
	queue_redraw()

func close() -> void :
	if visible:
		visible = false
		closed.emit()

func _panel() -> Rect2:
	return p149_panel()

func _close_rect() -> Rect2:
	return p55_close_rect()

func _item_rect(i: int) -> Rect2:
	var p: = _panel()
	var col: = i % 5
	var row: = i / 5
	return p149_item_rect(col, row)
	return Rect2(p.position.x + (8.0 + col * (ITEM_W + GAP)) * k, (HEAD_H + 6.0 + row * (ITEM_H + GAP)) * k, ITEM_W * k, ITEM_H * k)

func _draw() -> void :
	p55_draw()

func _spaced(pos: Vector2, s: String, size_px: float, spacing: float, col: Color) -> void :
	var x: = pos.x
	for ch in s:
		UiTheme.text(self, Vector2(x, pos.y), ch, size_px, col, 700)
		x += UiTheme.text_w(ch, size_px, 700) + spacing

func _has_point(_pt: Vector2) -> bool:
	return visible

func _hit(pos: Vector2) -> int:
	if _close_rect().has_point(pos):
		return -1
	for i in ITEMS.size():
		if _item_rect(i).has_point(pos):
			return i
	if p409_close_tap().has_point(pos):
		return -1
	return -3 if _panel().has_point(pos) else -4

func _gui_input(ev: InputEvent) -> void :
	var pressed: = false
	var released: = false
	var pos: = Vector2.ZERO
	if ev is InputEventScreenTouch:
		pos = ev.position;pressed = ev.pressed;released = not ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position;pressed = ev.pressed;released = not ev.pressed
	else:
		return
	accept_event()
	if pressed:
		_pressed = _hit(pos)
		_down_pos = pos
		queue_redraw()
	elif released:
		var h: = _hit(pos)
		var was: = _pressed
		_pressed = -2
		queue_redraw()
		if h != was:
			return
		if h == -1 or h == -4:
			close()
		elif h >= 0:
			item_pressed.emit(str(ITEMS[h][0]))





func p40_item_rect(p: Rect2, col: int, row: int) -> Rect2:
	if not UiTheme.p40_tablet(get_viewport()):
		return Rect2()
	var pw: = p.size.x / k
	var ph: = p.size.y / k
	if ph <= 400.0 and pw <= 420.0:
		return Rect2()
	var rows: = int(ceil(ITEMS.size() / 5.0))
	var gw: = 5.0 * ITEM_W + 4.0 * GAP
	var body: = ph - HEAD_H - 12.0
	var pitch: = clampf(body / float(rows), ITEM_H + GAP, (ITEM_H + GAP) * 1.5)
	var gh: = pitch * float(rows - 1) + ITEM_H
	var x0: = (pw - gw) * 0.5
	var y0: = HEAD_H + 6.0 + maxf(0.0, (body - gh) * 0.5)
	return Rect2(p.position.x + (x0 + col * (ITEM_W + GAP)) * k, (y0 + row * pitch) * k, ITEM_W * k, ITEM_H * k)







const P55_OSKIN: = preload("res://scripts/ui/orig_skin.gd")
const P55_FRAME_S: = 0.6
const P55_SLOT: = 40.8

func p55_band_h() -> float:
	return P55_OSKIN.top_h("frame/mframe_wnd_", P55_FRAME_S * k)

func p55_close_rect() -> Rect2:
	var p: = _panel()
	var art: = 16.0 * 1.4 * k
	var min_px: = 0.0
	var s: = maxf(art, min_px)
	var band: = p55_band_h()
	var y: = maxf(4.0 * k, (band - s) * 0.5)
	return Rect2(p.end.x - s - 12.0 * k, y, s, s)

func _p55_cell(r: Rect2) -> void :
	var t: Texture2D = P55_OSKIN.tex("common/p55_slot_cell")
	if t != null:
		draw_texture_rect(t, r, false)

func p55_draw() -> bool:
	var p: = _panel()
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, 0.25))
	load("res://scripts/ui/hd_ui.gd").panel_bg(self, p, k)
	var band: = p55_band_h()
	var lx: = p.position.x + 24.0 * k
	var lh: = minf(30.0 * k, band - 8.0 * k)
	if _logo:
		var _ts: = _logo.get_size()
		var lw: = lh * _ts.x / maxf(1.0, _ts.y)
		draw_texture_rect(_logo, Rect2(lx, (band - lh) * 0.5, lw, lh), false)
		_spaced(Vector2(lx + lw + 8.0 * k, UiTheme.baseline((band - 12.0 * k) * 0.5, 12.0 * k, 10.0 * k)), "MOBILE", 10.0 * k, 2.8 * k, UiTheme.TEXT_DIM)
	var cr: = p55_close_rect()
	var ct: Texture2D = P55_OSKIN.tex("common/com_windowclose_press" if _pressed == -1 else "common/com_windowclose")
	if ct != null:
		draw_texture_rect(ct, cr, false)
	if P55_OSKIN.p409_debug:
		P55_OSKIN.dash_rect(self, p409_close_tap(), k)
	for i in ITEMS.size():
		var r: = _item_rect(i)
		var c: = Vector2(r.position.x + r.size.x * 0.5, r.position.y + (4.0 + RING * 0.5) * k)
		var sr: = Rect2(c - Vector2(P55_SLOT, P55_SLOT) * 0.5 * k, Vector2(P55_SLOT, P55_SLOT) * k)
		_p55_cell(sr)
		if _pressed == i:
			draw_rect(sr.grow(-2.0 * k), Color(1, 1, 1, 0.12))
		var ot: = p147_tex(str(ITEMS[i][0]))
		if ot != null:
			var ts: = ot.get_size()
			var sc: = P147_BOX * k / maxf(ts.x, ts.y)
			draw_texture_rect(ot, Rect2(c - ts * sc * 0.5, ts * sc), false)
		else:
			var ic: = UiTheme.icon(str(ITEMS[i][2]), ICON * k, UiTheme.TEXT)
			if ic:
				draw_texture_rect(ic, Rect2(c - Vector2(ICON, ICON) * 0.5 * k, Vector2(ICON, ICON) * k), false)
		var lfs: = p149_label_fs(str(ITEMS[i][1]))
		UiTheme.text(self, Vector2(r.position.x, r.position.y + 51.8 * k), str(ITEMS[i][1]), lfs * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	return true





const P147_BOX: = 30.0
var _p147: = {}

func p147_tex(id: String) -> Texture2D:
	if id == "pvp":
		var pc = load("res://scripts/pvp_cape.gd").instance
		var pkey: = "red"
		if pc != null and bool(pc.on) and str(pc.colour) != "":
			var ak: String = load("res://scripts/pvp_cape.gd").art_key(str(pc.colour))
			if ak in ["blue", "red", "yellow", "gray", "black"]:
				pkey = ak
		var cache_k: = "pvp_" + pkey
		if not _p147.has(cache_k):
			var pp: = "res://assets/ui/pvp/frpvp_%s.png" % pkey
			if ResourceLoader.exists(pp):
				_p147[cache_k] = load(pp)
			else:
				var img: = Image.new()
				var svg: = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\" width=\"24\" height=\"24\"><path d=\"M4 4l11 11M15 4L4 15M18 14l2 2-4 4-2-2M6 14l-2 2 4 4 2-2\" fill=\"none\" stroke=\"#FFFFFF\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>"
				_p147[cache_k] = ImageTexture.create_from_image(img) if img.load_svg_from_string(svg, 1.5) == OK else null
		return _p147[cache_k]
	if id == "job":
		var jc = load("res://scripts/jobs/job_client.gd").instance
		id = "job_" + (str(jc.job_kind()) if jc != null and jc.has_method("job_kind") and str(jc.job_kind()) in ["thief", "trader"] else "hunter")
	if not _p147.has(id):
		var p: = "res://assets/ui/menu/%s.png" % id
		_p147[id] = load(p) if ResourceLoader.exists(p) else null
	return _p147[id]





const P149_CELL: = Vector2(64.0, 58.0)
const P149_GAP: = 2.0
const P149_PAD: = 10.0
const P149_COLS: = 5

func p149_rows() -> int:
	return int(ceil(ITEMS.size() / float(P149_COLS)))

func p149_size_css() -> Vector2:
	var band: = p55_band_h() / k
	var w: = P149_PAD * 2.0 + P149_COLS * P149_CELL.x + (P149_COLS - 1) * P149_GAP
	var h: = band + 4.0 + p149_rows() * P149_CELL.y + (p149_rows() - 1) * P149_GAP + P149_PAD
	return Vector2(w, h)

func p149_panel() -> Rect2:
	var vs: = get_viewport_rect().size
	var sz: = p149_size_css() * k
	sz = Vector2(minf(sz.x, vs.x), minf(sz.y, vs.y))
	return Rect2(vs.x - sz.x, 0.0, sz.x, sz.y)

func p149_item_rect(col: int, row: int) -> Rect2:
	var p: = p149_panel()
	var x: = P149_PAD + col * (P149_CELL.x + P149_GAP)
	var y: = p55_band_h() / k + 4.0 + row * (P149_CELL.y + P149_GAP)
	return Rect2(p.position + Vector2(x, y) * k, P149_CELL * k)

func p149_label_fs(t: String) -> float:
	var fs: = 10.0
	while fs > 7.0 and UiTheme.text_w(t, fs * k, 700) > (P149_CELL.x - 2.0) * k:
		fs -= 0.5
	return fs





func p409_close_tap() -> Rect2:
	var cr: = p55_close_rect()
	return cr.merge(P55_OSKIN.close_tap(cr, k))
