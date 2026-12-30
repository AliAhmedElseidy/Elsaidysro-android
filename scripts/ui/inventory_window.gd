class_name UiInventoryWindow
extends Control










































signal closed
signal hotbar_drop(row: int, idx: int, item_id: String)

const DetailScript: = preload("res://scripts/ui/item_detail.gd")
const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const Db: = preload("res://scripts/ui/item_db.gd")
const Devil: = preload("res://scripts/ui/devil_spirit.gd")

const WIN_W: = 384.0
const TITLE: = Rect2(9, 6, 367, 42)
const CLOSE: = Rect2(325, 7, 40, 40)


const STACK_BTN: = Rect2(233, 24, 86, 26)
const TRASH: = Rect2(128, 23, 190, 29)
const FRAME_S: = 0.8
const ROT_ART: = ["equip/equip_rotate_left_button", "equip/equip_rotate_reset_button", "equip/equip_rotate_right_button"]
const GOLD_H: = 28.0
const EQ_ART: = {"avatarHat": "equip/equip_slot_extraneous", "avatarDress": "equip/equip_slot_cloth", 
	"avatarAttach": "equip/equip_slot_extraneous01", "avatarDevil": "equip/equip_slot_specialdress"}
const TOP: = 56.0
const DOLL_X: = 9.0
const DOLL_W: = 108.0
const DOLL_PAD_T: = 16.0
const SLOT: = 36.0
const ROW_PITCH: = 39.0
const COL_X: = [19.0, 71.0]
const AV_H: = 41.0
const BAG_X: = 125.0
const BAG_W: = 251.0
const CELL: = 42.0
const CELL_PITCH: = 45.0
const CELL_X0: = 8.5
const CELL_Y0: = 8.0
const COLS: = 5


const DOLL: = [["weapon", 0, 0], ["shield", 1, 0], ["shoulder", 0, 1], ["head", 1, 1], ["gloves", 0, 2], ["chest", 1, 2], 
	["boots", 0, 3], ["pants", 1, 3], ["earring", 0, 4], ["necklace", 1, 4], ["ringL", 0, 5], ["ringR", 1, 5]]
const SLOT_ART: = {"weapon": "slot_weapon", "shield": "slot_shield", "head": "slot_head", "shoulder": "slot_shoulder", 
	"chest": "slot_chest", "gloves": "slot_gloves", "pants": "slot_pants", "boots": "slot_boots", "earring": "slot_earring", 
	"necklace": "slot_necklace", "ringL": "slot_ring_l", "ringR": "slot_ring_r"}
const AVATAR: = [["avatarHat", "Hat"], ["avatarDress", "Dress"], ["avatarAttach", "Attachment"]]

const EQ: = Db.EQUIP_SLOTS


const TABS: = [["gear", "Gear"], ["avatar", "Avatar"], ["devil", "Devil"]]
const SW_H: = 30.0
const DEVIL_SLOT: = 52.0
const AV_SLOT: = 44.0

const LONG_MS: = 350.0
const ARM_MS: = 300.0
const MOVE_PX: = 12.0
const DOUBLE_MS: = 260.0
const PET_ON: = Color("#62d26f")





const CharPreview: = preload("res://scripts/ui/login/char_preview.gd")
const PV_W: = 104.0
const PV_MAX_H: = 283.0
const PV_BTN_H: = 18.0
const PV_STEP: = 15.0
var preview: Node = null
var pv_hit: Control
var pv_img: Control
var _pv_key: = ""
var _pv_at: = 0.0

var main: Node = null
var k: = 2.0

var bag: Array = []
var equip: = {}
var gold: = 0
var pet: = {}
var me: = {"level": 0, "race": "", "gender": "male", "professions": []}
var item_cd: = {}

var panel: Control
var bag_view: Control
var ghost: Control
var detail: DetailScript

var _css: = Vector2(820, 360)
var _win: = Rect2()
var _bag_h: = 290.0
var _scroll: = 0.0
var _vel: = 0.0
var _pet_slot: = -1
var _press: = {}
var _drag: = {}
var _last_tap: = {}
var quick_pick: = -1
var _tap_timer: = 0.0
var _down_btn: = ""
var _sb: = {}
var doll_tab: = "gear"

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	panel = Control.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.draw.connect(_draw_panel)
	panel.gui_input.connect(_panel_input)
	add_child(panel)
	pv_img = Control.new()
	pv_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pv_img.visible = false
	pv_img.draw.connect( func():
		var t = preview.texture() if preview != null and preview.has_image else null
		if t != null:
			pv_img.draw_texture_rect(t, Rect2(Vector2.ZERO, pv_img.size), false))
	panel.add_child(pv_img)
	pv_hit = Control.new()
	pv_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	pv_hit.visible = false
	pv_hit.gui_input.connect( func(ev: InputEvent):
		if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
			ev = ev.duplicate()
			ev.position += pv_hit.position
		_panel_input(ev)
		pv_hit.accept_event())
	panel.add_child(pv_hit)
	bag_view = Control.new()
	bag_view.clip_contents = true
	bag_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bag_view.draw.connect(_draw_bag)
	panel.add_child(bag_view)
	p283_over = Control.new()
	p283_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	p283_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p283_over.draw.connect(p283_draw_over)
	panel.add_child(p283_over)
	ghost = Control.new()
	ghost.set_anchors_preset(Control.PRESET_FULL_RECT)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.draw.connect(_draw_ghost)
	add_child(ghost)
	detail = DetailScript.new()
	detail.on_act = _on_card_act
	add_child(detail)
	set_process(false)
	var net: = get_node_or_null("/root/Net")
	if net:
		net.frame.connect(_on_frame)
	get_viewport().size_changed.connect(_relayout)


func open() -> void :
	if main and bag.is_empty() and main.get("bag") is Array and not (main.bag as Array).is_empty():
		bag = main.bag
		var inv = main.self_info.get("inventory") if main.get("self_info") is Dictionary else null
		if inv is Dictionary:
			equip = inv.get("equip", {}) if inv.get("equip") is Dictionary else {}
			gold = int(inv.get("gold", 0))
		_seed_me(main.self_info)
	Devil.ensure_defs()
	var p66_b = get_node_or_null("/root/Bench")
	if p66_b != null and p66_b.has_method("p20zf_crumb"):
		p66_b.p20zf_crumb("BAG open %d items" % bag.size())
	visible = true
	_relayout()
	_mark_pet()
	_redraw_all()
	_pv_refresh(true)

func close() -> void :
	quick_pick = -1
	p_pc_sell = false
	if not visible:
		return
	_cancel_drag()
	detail.close()
	visible = false
	_pv_free()
	_press = {}
	set_process(false)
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
	_s = OrigWin.scale_for(_css)
	var wr: Rect2 = p281_win.rect(_css)
	_win = Rect2(wr.position * k, wr.size * k)
	panel.position = _win.position
	panel.size = _win.size
	_bag_h = 288.0 * _s
	var lr: = _bag_rect()
	bag_view.position = lr.position * k
	bag_view.size = lr.size * k
	_scroll = 0.0
	p281_page = clampi(p281_page, 0, p281_pages() - 1)
	detail.me = me
	if preview != null:
		var pr: = _pv_rect()
		preview.set_render_size(_pv_px(pr))
	_pv_hit_place()
	p409_place()
	_redraw_all()

func _redraw_all() -> void :
	panel.queue_redraw()
	if p283_over != null:
		p283_over.queue_redraw()
	bag_view.queue_redraw()
	ghost.queue_redraw()


func _on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			var s = d.get("self")
			if s is Dictionary:
				_seed_me(s)
				var inv = s.get("inventory")
				if inv is Dictionary:
					_set_inventory(inv)
		"inv.update":
			_set_inventory(d)
			p_pc_awaken_after()
			if d.get("equip") != null:
				_pv_refresh()
		"appearance.update", "devil.update", "hwan.update", "entity.devil", "entity.hwan":
			_pv_refresh()
		"pet.state":
			var p281_was: = _pet_slot
			pet = d
			_mark_pet()
			if _pet_slot >= 0 and _pet_slot != p281_was:
				p281_pet_born = Time.get_ticks_msec()
			if visible:
				bag_view.queue_redraw()
		"progress.update", "stats.update", "level.up":
			if d.get("level") != null:
				me.level = int(d.level)
		"mastery.update":
			if not (me.get("levels") is Dictionary):
				me.levels = {}
			me.levels[str(d.get("masteryId", ""))] = int(d.get("level", 0))
			detail.me = me
		"sys.notice":
			_p18n_notice(d)
		"err":

			var key: = str(d.get("key", "")) if d.get("key") != null else ""
			if Devil.ERR_TEXT.has(key):
				_toast(Devil.ERR_TEXT[key])
				if detail.is_open():
					detail.pending_until = 0.0
					detail._render()
			_p18n_notice(d)

func _seed_me(s: Dictionary) -> void :
	me.level = int(s.get("level", me.level))
	me.race = str(s.get("race", me.race)) if s.get("race") != null else me.race
	me.gender = load("res://scripts/ui/mall_window.gd").gender_of(s, str(me.gender))
	if s.get("professions") is Array:
		me.professions = s.professions
	if s.get("masteries") is Array:
		me.levels = Db.p18l_levels(s)
	detail.me = me

func _set_inventory(inv: Dictionary) -> void :
	if inv.get("bag") is Array:
		bag = inv.bag
	if inv.get("equip") is Dictionary:
		equip = inv.equip
	if inv.get("gold") != null:
		gold = int(inv.gold)
	_mark_pet()
	if not visible:
		return
	if main and main.get("hud") and main.hud.get("level") != null:
		me.level = int(main.hud.level)
	_scroll = clampf(_scroll, 0.0, _max_scroll())
	if detail.is_open():
		detail.me = me
		detail.inventory_changed(_stack_at(detail.ref))
	_redraw_all()

func _stack_at(ref: Dictionary):
	if ref.is_empty():
		return null
	if str(ref.c) == "bag":
		var i: = int(ref.i)
		return bag[i] if i >= 0 and i < bag.size() and bag[i] is Dictionary else null
	var name: String = EQ[int(ref.i)] if int(ref.i) >= 0 and int(ref.i) < EQ.size() else ""
	var e = equip.get(name)
	return e if e is Dictionary else null



func _mark_pet() -> void :
	_pet_slot = -1
	if not bool(pet.get("active", false)):
		return
	var pid: = str(pet.get("petId", "")) if pet.get("petId") != null else ""
	var is_scroll: = func(s) -> bool:
		if not (s is Dictionary):
			return false
		var dd: = Db.def(str(s.get("itemId", "")))
		return str(dd.get("type", "")) == "petScroll" and (pid == "" or str(dd.get("petId", "")) == pid)
	var bs: = int(pet.get("bagSlot", -1)) if pet.get("bagSlot") != null else -1
	if bs >= 0 and bs < bag.size() and is_scroll.call(bag[bs]):
		_pet_slot = bs
		return
	for i in bag.size():
		if is_scroll.call(bag[i]):
			_pet_slot = i
			return


func _doll_rect() -> Rect2:
	return p281_r(P281_EQ.x, P281_EQ.y, 178.0, 355.0)


func _pv_rect() -> Rect2:
	return p281_r(P281_EQ.x + 12.0, P281_EQ.y + 12.0, 154.0, 320.0)

func _pv_hit_place() -> void :
	if pv_hit != null:
		pv_hit.visible = false



func _pv_px(r: Rect2) -> Vector2i:
	var vr: = get_viewport().get_visible_rect().size
	var ws: = Vector2(DisplayServer.window_get_size())
	var phys: = maxf(1.0, ws.x / maxf(1.0, vr.x)) if ws.x > 0.0 else 1.0
	return Vector2i(int(r.size.x * k * phys), int(r.size.y * k * phys))

func _pv_side() -> bool:
	return false


func _side_taken() -> bool:
	var ur = main.get("ui_root") if main != null else null
	if ur == null or not (ur.get("windows") is Dictionary):
		return false
	var tw = ur.windows.get("trade")
	var sw = ur.windows.get("stall")
	return (tw != null and tw.visible) or (sw != null and sw.visible)

func _pv_btn(i: int) -> Rect2:
	match i:
		0: return p281_r(P281_EQ.x + 54.0, P281_EQ.y + 327.0, 28.0, 16.0)
		1: return p281_r(P281_EQ.x + 81.0, P281_EQ.y + 327.0, 16.0, 16.0)
	return p281_r(P281_EQ.x + 96.0, P281_EQ.y + 327.0, 28.0, 16.0)

func _pv_shown() -> bool:
	return not P66_NO_3D


func _pv_look() -> Array:
	var se = main.get("self_ent") if main != null else null
	var c = se.chr if se != null and is_instance_valid(se) and se.get("chr") != null else null
	if c == null:
		return []
	var eq: = {}
	var devil: Array = []
	var suit_parts: Array = []
	for slot in c._equipped:
		var id: = str(c._equipped[slot])
		if str(slot).begins_with("job_"):
			var sv: Dictionary = CharacterScript_defs().get(id, {}).get("v", {}).get("male", {})
			suit_parts.append([str(slot), str(sv.get("model", ""))])
			continue
		if str(slot).begins_with("devil_"):
			var v: Dictionary = CharacterScript_defs().get(id, {}).get("v", {}).get("male", {})
			devil.append([str(slot), str(v.get("model", "")), v.get("hides", [])])
		else:
			eq[slot] = id
	var suit: Array = [str(c.get("p109_key")), suit_parts, (c.get("p109_hides") as Array).duplicate()] if bool(c.get("p109_suit_on")) and not suit_parts.is_empty() else []
	return [str(c.style), eq, c._plus.duplicate(), devil, bool(c.hwan_hair), suit]

static func CharacterScript_defs() -> Dictionary:
	return load("res://scripts/character.gd").ITEMS

func _pv_refresh(now: = false) -> void :
	if not visible or not _pv_shown():
		return
	if not now:
		_pv_at = Time.get_ticks_msec() + 250.0
		set_process(true)
		return
	var look: = _pv_look()
	if look.is_empty():
		return
	if preview == null:
		preview = CharPreview.new()
		preview.warm_frames = 8
		preview.yaw_deg = 0.0
		preview.live = true
		preview.live_fps = 0.0
		preview.fill_v = 0.56
		preview.p306_hat_top = true
		add_child(preview)
		if preview.vp != null:
			preview.vp.scaling_3d_scale = 1.0
		preview.p285_match_world(main)
		preview.rendered.connect( func(): panel.queue_redraw())
		var pr: = _pv_rect()
		preview.set_render_size(_pv_px(pr))
	var key: = JSON.stringify(look)
	if key == _pv_key and preview.has_image:
		return
	_pv_key = key
	preview.p_suit = look[5] if look.size() > 5 else []
	preview.set_look(look[0], look[1], look[2], look[3], look[4])

func _pv_free() -> void :
	_pv_at = 0.0
	if pv_img != null:
		pv_img.visible = false
	_pv_key = ""
	if preview != null:
		preview.queue_free()
		preview = null

func _pv_rotate(i: int) -> void :
	if preview == null:
		return
	var y: float = preview.yaw_deg
	match i:
		0: y -= PV_STEP
		1: y = 0.0
		2: y += PV_STEP
	preview.set_yaw(wrapf(y, -180.0, 180.0))
	panel.queue_redraw()
	( func(): panel.queue_redraw()).call_deferred()

func _draw_preview(ci: CanvasItem) -> void :
	if not _pv_shown():
		if pv_img != null:
			pv_img.visible = false
		return
	var r: = _pv_rect()
	var tex = preview.texture() if preview != null and preview.has_image else null
	pv_img.visible = tex != null
	if tex != null:
		pv_img.position = r.position * k
		pv_img.size = r.size * k
		pv_img.queue_redraw()
	pass

func _slot_rect(col: int, row: int) -> Rect2:
	return Rect2(COL_X[col], TOP + 1.0 + DOLL_PAD_T + row * ROW_PITCH, SLOT, SLOT)


func _switch_rect() -> Rect2:
	var d: = _doll_rect()
	return Rect2(DOLL_X, d.end.y + 5.0, DOLL_W, SW_H)

func _avatar_row() -> Rect2:
	return _switch_rect()

func _tab_rect(i: int) -> Rect2:
	var s: = _switch_rect()
	var w: = (s.size.x - 4.0) / TABS.size()
	return Rect2(s.position.x + 2.0 + i * w, s.position.y + 2.0, w, s.size.y - 4.0)


func _avatar_slot(i: int) -> Rect2:
	var d: = _doll_rect()
	var pitch: = (d.size.y - DOLL_PAD_T - 8.0) / 3.0
	return Rect2(d.position.x + (d.size.x - AV_SLOT) * 0.5, d.position.y + DOLL_PAD_T + 6.0 + i * pitch, AV_SLOT, AV_SLOT)


func _devil_slot() -> Rect2:
	var d: = _doll_rect()
	return Rect2(d.position.x + (d.size.x - DEVIL_SLOT) * 0.5, d.position.y + DOLL_PAD_T + 22.0, DEVIL_SLOT, DEVIL_SLOT)

func set_doll_tab(t: String) -> void :
	if t == "devil":
		t = "avatar"
	if t == doll_tab or not (t in ["gear", "avatar"]):
		return
	doll_tab = t
	panel.queue_redraw()

func _bag_rect() -> Rect2:
	return p281_r(P281_INV.x + 18.0, P281_INV.y + 13.0, 144.0, 288.0)

func _rows() -> int:
	return 8

func _content_h() -> float:
	return 288.0 * _s

func _max_scroll() -> float:
	return 0.0


func _cell_rect(i: int) -> Rect2:
	var j: = i - p281_page * P281_PAGE
	return Rect2(Vector2(36.0 * (j % 4), 36.0 * (j / 4)) * _s, Vector2(32.0, 32.0) * _s)

func _local_css(pos: Vector2) -> Vector2:
	return (pos - _win.position) / k


func _hit(pos: Vector2, dragging: = false) -> Dictionary:
	var p: = _local_css(pos)
	var ch: String = p281_win.hit(p, _s)
	if ch == "out":
		return {"kind": "out"}
	if ch == "close" and not dragging and not p281_stack().grow(2.0 * _s).has_point(p):
		return {"kind": "close"}
	if not dragging:
		if p281_stack().grow(2.0 * _s).has_point(p):
			return {"kind": "stack"}
		if _pcx() and p_pc_sell_rect().grow(2.0 * _s).has_point(p):
			return {"kind": "pcsell"}
		if p281_toggle().has_point(p):
			return {"kind": "tab", "tab": "avatar" if doll_tab == "gear" else "gear", "i": 1000}
		if _pv_shown():
			for bi in 3:
				if _pv_btn(bi).grow(3.0 * _s).has_point(p):
					return {"kind": "pv", "b": bi, "i": 1100 + bi}
	for ti in mini(3, p281_pages()):
		if p281_tab(ti).has_point(p):
			return {"kind": "ptab", "page": ti, "i": 1300 + ti}
	var slots: Dictionary = P281_AV_SLOTS if doll_tab == "avatar" else P281_EQ_SLOTS
	for name in slots:
		if p281_eq_slot(str(name)).grow(4.0 * _s).has_point(p):
			return {"kind": "equip", "name": str(name), "i": EQ.find(str(name))}
	var br: = _bag_rect()
	if br.grow(2.0 * _s if dragging else 0.0).has_point(p):
		var q: = p - br.position
		var c: = clampi(int(floor(q.x / (36.0 * _s))), 0, 3)
		var rr: = clampi(int(floor(q.y / (36.0 * _s))), 0, 7)
		var i: = p281_page * P281_PAGE + rr * 4 + c
		if i < bag.size():
			return {"kind": "bag", "i": i}
		return {"kind": "bagbg"}
	if ch == "title" and not dragging:
		return {"kind": "title"}
	return {"kind": "panel"}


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

func _txt(ci: CanvasItem, pos: Vector2, s: String, size: float, col: Color, weight: = 400, spacing: = 0.0, shadow: = false) -> float:
	var x: = pos.x * k
	if spacing <= 0.0:
		UiTheme.text(ci, pos * k, s, size * k, col, weight, HORIZONTAL_ALIGNMENT_LEFT, -1.0, shadow)
		return UiTheme.text_w(s, size * k, weight) / k
	for ch in s:
		UiTheme.text(ci, Vector2(x, pos.y * k), ch, size * k, col, weight, HORIZONTAL_ALIGNMENT_LEFT, -1.0, shadow)
		x += UiTheme.text_w(ch, size * k, weight) + spacing * k
	return x / k - pos.x

func _tw(s: String, size: float, weight: = 400, spacing: = 0.0) -> float:
	return UiTheme.text_w(s, size * k, weight) / k + spacing * s.length()

func _draw_panel() -> void :
	var ci: = panel
	var ks: = k * _s
	p281_win.draw_chrome(ci, k, _s, "Inventory", "close" if _down_btn == "close" else "")

	var sb: = p281_stack()
	OSkin.button(ci, Rect2(sb.position * k, sb.size * k), "Auto Stack", "press" if _down_btn == "stack" else "", 11.0 * ks)
	if _pcx():
		var sl: = p_pc_sell_rect()
		OSkin.button(ci, Rect2(sl.position * k, sl.size * k), "Sell", "press" if p_pc_sell or _down_btn == "pcsell" else "", 11.0 * ks)
	var np: = p281_pages()

	for ti in mini(3, np):
		var tr: = p281_tab(ti)
		var on: = ti == p281_page
		var tname: = ("common/com_tab_" if ti == 0 else "common/com_short_tab_") + ("on" if on else "off")
		var tt: = OSkin.tex(tname)
		if tt != null:
			ci.draw_texture_rect(tt, Rect2(tr.position * k, tr.size * k), false)
		UiTheme.text(ci, Vector2(tr.position.x * k, (tr.get_center().y + 11.0 * _s * 0.36) * k), "Page %d" % (ti + 1), 11.0 * ks, 
			Color.WHITE if on else Color(0.78, 0.78, 0.8), 700 if on else 400, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x * k)
	var ir: = p281_r(P281_INV.x, P281_INV.y, 176.0, 308.0)
	OSkin.frame9(ci, Rect2(ir.position * k, ir.size * k), "frame/int_window_", ks)
	p281_outline(ci, p281_r(P281_INV.x + 15.0, P281_INV.y + 10.0, 146.0, 290.0))
	_draw_gold_bar(ci)
	var strip: = p281_r(189.0, 68.0, 9.0, 292.0)
	OSkin.tile(ci, Rect2(strip.position * k, strip.size * k), OSkin.tex("common/com_bg_tile_a"), ks)

	var er: = _doll_rect()
	var tl: = p281_r(P281_EQ.x + 12.0, P281_EQ.y + 12.0, 154.0, 331.0)
	OSkin.tile(ci, Rect2(tl.position * k, tl.size * k), OSkin.tex("common/com_bg_tile_d"), ks)
	OSkin.frame9(ci, Rect2(er.position * k, er.size * k), "frame/equip_window_", ks)
	_draw_preview(ci)
	if p283_over != null:
		p283_over.queue_redraw()



func _gold_rect() -> Rect2:
	return p281_r(P281_INV.x, P281_INV.y + 305.0, 176.0, 28.0)

func _draw_gold_bar(ci: CanvasItem) -> void :
	var g: = _gold_rect()
	var gt: = OSkin.tex("frame/int_window_downbox")
	if gt != null:
		ci.draw_texture_rect(gt, Rect2(g.position * k, g.size * k), false)
	var mb: = p281_r(P281_INV.x + 12.0, P281_INV.y + 310.0, 20.0, 20.0)
	OSkin.art_button(ci, Rect2(mb.position * k, mb.size * k), "common/com_moneybutton")
	var amount: = Db.num(gold)
	var fs: = 11.0 * _s
	var right: = g.position.x + (176.0 - 39.0) * _s
	_txt(ci, Vector2(right - _tw(amount, fs, 700), g.position.y + 14.0 * _s + fs * 0.36), amount, fs, Color.WHITE, 700)
	var gl: = p281_r(P281_INV.x + 143.0, P281_INV.y + 314.0, 24.0, 12.0)
	_txt(ci, Vector2(gl.position.x, gl.get_center().y + fs * 0.36), "Gold", fs, Color.WHITE, 400)


func _draw_switch(ci: CanvasItem) -> void :
	var s: = _switch_rect()
	var on_t: = OSkin.tex("common/com_short_tab_on")
	var off_t: = OSkin.tex("common/com_short_tab_off")
	if on_t == null or off_t == null:
		_box(ci, s, 8.0, Color(0.035, 0.038, 0.045, 0.9), Color(1, 1, 1, 0.22))
	for ti in TABS.size():
		var r: = _tab_rect(ti)
		var on: bool = TABS[ti][0] == doll_tab
		var down: bool = _down_btn == "tab:" + str(TABS[ti][0])
		var rk: = Rect2(r.position * k, r.size * k)
		if on_t != null and off_t != null:
			OSkin.nine(ci, rk, on_t if on else off_t, Rect2(8, 6, 8, 6), r.size.y / 24.0 * k, Color(1.15, 1.15, 1.15) if down else Color.WHITE)
		elif on:
			_box(ci, r, 6.0, Color(0.86, 0.865, 0.88, 1.0), Color(1, 1, 1, 0.95))
		elif down:
			_box(ci, r, 6.0, Color(1, 1, 1, 0.12))
		var lbl: = str(TABS[ti][1])
		var fs: = 9.0
		var lw: = _tw(lbl, fs, 700)
		var tc: Color = Color.WHITE if on else Color(0.8, 0.8, 0.82)
		if on_t == null and on:
			tc = Color(0.06, 0.065, 0.075)
		_txt(ci, Vector2(r.position.x + (r.size.x - lw) * 0.5, r.position.y + r.size.y * 0.5 + fs * 0.36), lbl, fs, tc, 700, 0.0, on_t != null)

func _draw_avatar_tab(ci: CanvasItem) -> void :
	for name in P281_AV_SLOTS:
		var r: = p281_eq_slot(str(name))
		p281_slot_art(ci, r, str(P281_AV_SLOTS[name][2]))
		var st = equip.get(str(name))
		if st is Dictionary:
			_draw_item(ci, r, st, 0.0, 32.0 * _s, {"c": "equip", "i": EQ.find(str(name))}, true)
	p281_slot_art(ci, p281_r(P281_EQ.x + P281_FLAG[0], P281_EQ.y + P281_FLAG[1], 32.0, 32.0), str(P281_FLAG[2]))

func _draw_devil_tab(ci: CanvasItem) -> void :
	var r: = _devil_slot()
	var st = equip.get(Devil.SLOT)
	var has_art: = _slot_art(ci, r, str(EQ_ART.get(Devil.SLOT, "")))
	if st is Dictionary:
		_draw_item(ci, r, st, 4.0, DEVIL_SLOT - 8.0, {"c": "equip", "i": Devil.EQUIP_INDEX}, false)
	elif not has_art:

		var l1: = "Devil's"
		var l2: = "Spirit"
		_txt(ci, Vector2(r.position.x + (r.size.x - _tw(l1, 8.5)) * 0.5, r.position.y + r.size.y * 0.5 - 1.0), l1, 8.5, UiTheme.TEXT_OFF)
		_txt(ci, Vector2(r.position.x + (r.size.x - _tw(l2, 8.5)) * 0.5, r.position.y + r.size.y * 0.5 + 9.0), l2, 8.5, UiTheme.TEXT_OFF)
	var d: = _doll_rect()
	var y: = r.end.y + 8.0
	var lines: Array = []
	if st is Dictionary:
		lines.append([str(Db.def(str(st.get("itemId", ""))).get("name", "Devil's Spirit")), UiTheme.TEXT, 700])
		for cl in Devil.card_lines(st):
			lines.append([str(cl[0]), UiTheme.TEXT if cl[1] == "ok" else UiTheme.TEXT_DIM, 400])
	else:
		lines.append(["Devil's Spirit", UiTheme.TEXT_DIM, 700])
		lines.append(["Empty", UiTheme.TEXT_OFF, 400])
	for ln in lines:
		for wl in _wrap_css(str(ln[0]), 8.5, d.size.x - 12.0, int(ln[2])):
			_txt(ci, Vector2(d.position.x + (d.size.x - _tw(wl, 8.5, int(ln[2]))) * 0.5, y + 8.5), wl, 8.5, ln[1], int(ln[2]))
			y += 8.5 * 1.35
		y += 2.0

func _wrap_css(s: String, size: float, w: float, weight: = 400) -> PackedStringArray:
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

func _draw_gear_tab(ci: CanvasItem) -> void :
	var weapon = equip.get("weapon")
	var wdef: = Db.def(str(weapon.itemId)) if weapon is Dictionary else {}
	var two_handed: = str(wdef.get("type", "")) == "weapon" and str(wdef.get("weaponType", "")) in Db.TWO_HANDED
	for name in P281_EQ_SLOTS:
		var r: = p281_eq_slot(str(name))
		p281_slot_art(ci, r, str(P281_EQ_SLOTS[name][2]))
		var st = equip.get(str(name))
		var ghost_def: Dictionary = wdef if name == "shield" and two_handed and not (st is Dictionary) else {}
		_draw_item(ci, r, st if st is Dictionary else null, 0.0, 32.0 * _s, {"c": "equip", "i": EQ.find(str(name))}, true, ghost_def)
	p281_slot_art(ci, p281_r(P281_EQ.x + P281_JOB[0], P281_EQ.y + P281_JOB[1], 32.0, 32.0), str(P281_JOB[2]))


func _slot_art(ci: CanvasItem, r: Rect2, key: String) -> bool:
	var t: Texture2D = OSkin.tex(key) if key != "" else null
	if t == null:
		_box(ci, r, 6.0, Color(0.07, 0.072, 0.08, 1.0))
		_box(ci, r, 6.0, Color(0, 0, 0, 0), Color(1, 1, 1, 0.16))
		return false
	ci.draw_texture_rect(t, Rect2(r.position * k, r.size * k), false)
	return true

func _equip_rect(name: String) -> Rect2:
	return p281_eq_slot(name)

func _draw_trash_glyph(ci: CanvasItem, p: Vector2, s: float) -> void :

	var c: = Color("#ff8d77")
	var f: = s / 24.0
	var w: = maxf(1.0, 1.7 * f * k)
	var pts: = [[4, 6, 20, 6], [9, 6, 9, 4], [9, 4, 15, 4], [15, 4, 15, 6], [6, 6, 7, 20], [7, 20, 17, 20], [17, 20, 18, 6], [10, 10, 10, 17], [14, 10, 14, 17]]
	for l in pts:
		ci.draw_line((p + Vector2(l[0], l[1]) * f) * k, (p + Vector2(l[2], l[3]) * f) * k, c, w, true)


func _draw_item(ci: CanvasItem, r: Rect2, st, inset: float, icon_px: float, ref: Dictionary, doll: bool, ghost_def: = {}) -> void :
	var src = _drag.get("src", {})
	var is_src: = not _drag.is_empty() and str(src.c) == str(ref.c) and int(src.i) == int(ref.i)
	if st == null:
		if not ghost_def.is_empty():
			var gt: = Db.icon_tex(str(equip.weapon.itemId), str(me.gender))
			if gt:
				ci.draw_texture_rect(gt, Rect2((r.position + Vector2(inset, inset)) * k, Vector2(icon_px, icon_px) * k), false, Color(0.55, 0.55, 0.55, 0.45))
		return
	var item_id: = str(st.get("itemId", ""))
	var tex: = Db.icon_tex(item_id, str(me.gender))
	var mod: = Color(1, 1, 1, 0.3 if is_src else 1.0)
	var worn: bool = st.get("dur") != null and st.get("maxDur") != null and float(st.maxDur) > 0.0 and float(st.dur) / float(st.maxDur) < 0.2
	var broken: bool = st.get("dur") != null and float(st.get("dur", 1)) == 0.0
	if doll and worn and not broken:
		mod = Color(0.62, 0.52, 0.48, mod.a)
	if item_id.ends_with("_flute") and st.get("rolls") is Dictionary and int(st.rolls.get("petDead", 0)) == 1:
		mod = Color(0.38, 0.38, 0.38, mod.a)
	var ir: = Rect2(r.position + Vector2(inset, inset), Vector2(icon_px, icon_px))
	if tex:
		ci.draw_texture_rect(tex, Rect2(ir.position * k, ir.size * k), false, mod)
		if str(ref.get("c", "")) == "bag":
			Db.p212_red(ci, Rect2(ir.position * k, ir.size * k), item_id)
	if Db.p18l_glow(ci, Rect2(ir.position * k, ir.size * k), item_id):
		set_meta("p18l_sox", true)
		if not is_processing():
			set_process(true)



	if broken:
		var bt: = OSkin.tex("item/icon_item_broken")
		if bt != null:
			ci.draw_texture_rect(bt, Rect2(ir.position * k, ir.size * k), false)
		elif doll:
			ci.draw_rect(Rect2(r.position * k, r.size * k), Color(0.9, 0.25, 0.28, 0.38))
	var p281_q: = int(st.get("qty", 1)) if st.get("qty") != null else 1
	if p281_q > 1:
		OSkin.digits(ci, ir.end * k, p281_q, ir.size.x * k / 32.0)
	var IC = load("res://scripts/ui/item_cd.gd")
	if not doll and IC.any_active():
		IC.draw(ci, Rect2(ir.position * k, ir.size * k), IC.state_of(item_id), UiTheme.font(700), 13.0 * k)
		if not is_processing():
			set_process(true)

func _draw_badges(ci: CanvasItem, r: Rect2, st: Dictionary, item_id: String) -> void :
	var qty: = int(st.get("qty", 1))
	if qty > 1:
		var qs: = str(qty)
		_txt(ci, Vector2(r.end.x - 3.0 - _tw(qs, 10.0, 700), r.end.y - 2.0), qs, 10.0, Color.WHITE, 700, 0.0, true)
	var plus: = int(st.get("plus", 0))
	if plus > 0 and not Db.is_avatar(item_id, Db.def(item_id)):
		var ps: = "+%d" % plus
		UiTheme.text_ol(ci, Vector2(r.end.x - 2.0 - _tw(ps, 10.0, 800), r.position.y + 1.0 + 9.0) * k, ps, 10.0 * k, Color.WHITE, 800)



var _sparkle_on: = false
var _sparkle_next: = 0.0



var _edge_on: = false
var _edge_next: = 0.0
const EDGE_FPS: = 10.0

func _draw_edge(ci: CanvasItem, r: Rect2, key: String) -> void :
	var tex: = Db.icon_tex(key)
	if tex == null:
		return
	var n: = maxi(1, int(tex.get_width() / maxf(1.0, float(tex.get_height()))))
	var fw: = float(tex.get_width()) / n
	var f: = int(Time.get_ticks_msec() / (1000.0 / EDGE_FPS)) % n
	ci.draw_texture_rect_region(tex, Rect2(r.position * k, r.size * k), Rect2(f * fw, 0, fw, tex.get_height()))
	_edge_on = true

func _draw_bag() -> void :
	_sparkle_on = false
	_edge_on = false
	p281_pet_on = false
	var ci: = bag_view
	var tg: Dictionary = _drag.get("target", {})
	var lifted: = int(_press.get("hit", {}).get("i", -1)) if bool(_press.get("long", false)) and str(_press.get("hit", {}).get("kind", "")) == "bag" else -1
	var base: = p281_page * P281_PAGE
	for j in P281_PAGE:
		var col: = j % 4
		var row: = j / 4
		OSkin.lattice_cell(ci, Rect2(Vector2(col * 36.0, row * 36.0) * _s * k, Vector2(36.0, 36.0) * _s * k), col, row)
		var i: = base + j
		if i >= bag.size():
			continue
		var r: = _cell_rect(i)
		var rk: = Rect2(r.position * k, r.size * k)
		var st = bag[i]
		if st is Dictionary:
			var item_id: = str(st.get("itemId", ""))
			_draw_item(ci, r, st, 0.0, 32.0 * _s, {"c": "bag", "i": i}, false)
			var edge: = str(Db.def(item_id).get("iconEdge", ""))
			if edge != "":
				_draw_edge(ci, r, edge)
			if i == _pet_slot:
				p281_pet_fx(ci, rk)
		if str(tg.get("kind", "")) == "bag" and int(tg.i) == i:
			OSkin.select_frame(ci, rk)
		elif i == lifted:
			OSkin.select_frame(ci, rk, 0.75)
	if (_sparkle_on or _edge_on) and visible and not is_processing():
		set_process(true)

func _draw_ghost() -> void :
	if _drag.is_empty():
		return
	var st: Dictionary = _drag.stack
	if _pcx():
		var pt: = Db.icon_tex(str(st.get("itemId", "")), str(me.gender))
		var ps: float = 32.0 * maxf(1.0, floorf(get_viewport_rect().size.y / 768.0))
		if pt: ghost.draw_texture_rect(pt, Rect2(_drag.pos - Vector2(ps, ps) * 0.5, Vector2(ps, ps)), false, Color(1, 1, 1, 0.9))
		return
	var reveal: = bool(_drag.get("reveal", false))

	if reveal:
		for t in _hotbar_targets():
			var on: bool = str(_drag.get("target", {}).get("kind", "")) == "hotbar" and int(_drag.target.row) == int(t[2]) and int(_drag.target.idx) == int(t[3])
			ghost.draw_arc(t[0], float(t[1]) + 3.0 * k, 0, TAU, 40, Color(1, 1, 1, 0.95 if on else 0.45), (3.0 if on else 1.5) * k, true)
			if on:
				ghost.draw_circle(t[0], float(t[1]), Color(1, 1, 1, 0.15))
	var tex: = Db.icon_tex(str(st.get("itemId", "")), str(me.gender))
	var sz: = 44.0 * k
	var c: Vector2 = _drag.pos - Vector2(0, 26.0 * k)
	var r: = Rect2(c - Vector2(sz, sz) * 0.5, Vector2(sz, sz))
	ghost.draw_rect(r.grow(2.0 * k), Color(0, 0, 0, 0.45))
	if tex:
		ghost.draw_texture_rect(tex, r, false, Color(1, 1, 1, 0.92))
	ghost.draw_rect(r.grow(2.0 * k), Color(1, 1, 1, 0.8), false, maxf(1.0, k))


func _hotbar_targets() -> Array:
	var out: Array = []
	if main == null or main.get("hud") == null:
		return out
	var h: Node = main.hud
	if h.has_method("slot_targets"):
		return h.slot_targets()
	if h.has_method("_discs"):
		for d in h._discs():
			if d[2] == "skill":
				out.append([d[0], d[1], 0, int(d[3])])
			elif d[2] == "quick":
				out.append([d[0], d[1], 1, int(d[3])])
	return out

func _hotbar_at(pos: Vector2) -> Dictionary:
	for t in _hotbar_targets():
		if (t[0] as Vector2).distance_to(pos) <= float(t[1]) + 6.0 * k:
			return {"kind": "hotbar", "row": int(t[2]), "idx": int(t[3])}
	return {}


static func hotbar_ok(d: Dictionary) -> bool:
	var t: = str(d.get("type", ""))
	return t == "consumable" or Db.is_equippable(d) or t == "petScroll" or t == "mount" or t == "growthPetFlute" or t == "petConsumable"


static func quick_ok(d: Dictionary) -> bool:
	return str(d.get("type", "")) == "consumable" and str(d.get("cooldownGroup", "")) in Db.QUICK_GROUPS


func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		if detail.is_open():
			detail.close()
		else:
			close()
		get_viewport().set_input_as_handled()

func _panel_input(ev: InputEvent) -> void :


	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_scroll_to(_scroll + ( - CELL_PITCH if ev.button_index == MOUSE_BUTTON_WHEEL_UP else CELL_PITCH))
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
			_vel = 0.0
			var h: = _hit(ev.position)
			_press = {"idx": ev.index, "pos": ev.position, "t": Time.get_ticks_msec(), "hit": h, "scroll0": _scroll, "mode": "tap", "long": false, "last": ev.position, "lt": Time.get_ticks_msec()}
			_down_btn = str(h.kind) if h.kind == "close" or h.kind == "stack" or h.kind == "pcsell" else ("tab:" + str(h.tab)) if h.kind == "tab" else ("pv:%d" % int(h.b)) if h.kind == "pv" else ""
			p281_press(h, ev.position)
			set_process(true)
			panel.queue_redraw()
		elif not _press.is_empty() and int(_press.idx) == ev.index:
			_release(ev.position)
	elif ev is InputEventScreenDrag:
		panel.accept_event()
		if _press.is_empty() or int(_press.idx) != ev.index:
			return
		_move(ev.position)

func _item_for_hit(h: Dictionary):
	match str(h.get("kind", "")):
		"bag":
			var i: = int(h.i)
			return bag[i] if i < bag.size() and bag[i] is Dictionary else null
		"equip":
			var e = equip.get(str(h.name))
			return e if e is Dictionary else null
	return null

func _move(pos: Vector2) -> void :
	var p: = _press
	var d: Vector2 = pos - p.pos
	var now: = Time.get_ticks_msec()
	if str(p.hit.get("kind", "")) == "title":
		if p281_win.drag_move(pos, k, _css):
			_relayout()
		return
	if p.mode == "drag":
		_drag_move(pos)
		return
	if p.mode == "scroll":
		var dt: = maxf(1.0, now - float(p.lt))
		var dy: float = (pos.y - (p.last as Vector2).y) / k
		_vel = lerpf(_vel, - dy / (dt / 1000.0), 0.5)
		p.last = pos
		p.lt = now
		_scroll_to(float(p.scroll0) - d.y / k)
		return
	if d.length() <= MOVE_PX * k:
		return
	var h: Dictionary = p.hit
	var st = _item_for_hit(h)
	var held: float = now - float(p.t)
	if bool(p.long) and detail.is_open():
		detail.close()
	if st != null and h.kind == "equip":
		_start_drag({"c": "equip", "i": int(h.i)}, st, pos)
	elif st != null and h.kind == "bag" and (held >= ARM_MS or absf(d.x) > absf(d.y) * 1.5 or _pcx()):
		_start_drag({"c": "bag", "i": int(h.i)}, st, pos)
	elif h.kind == "bag" or h.kind == "bagbg":
		p.mode = "scroll"
		p.last = pos
		p.lt = now
		_down_btn = ""
		_scroll_to(float(p.scroll0) - d.y / k)
	else:
		p.mode = "none"
		_down_btn = ""
		panel.queue_redraw()
	if p.long:
		p.long = false
		bag_view.queue_redraw()

func _release(pos: Vector2) -> void :
	var p: = _press
	_press = {}
	_down_btn = ""
	if p281_win.dragging():
		p281_win.drag_end()
	var now: = Time.get_ticks_msec()
	match str(p.mode):
		"drag":
			_drop(pos)
		"scroll":
			if absf(_vel) < 60.0 or now - float(p.lt) > 80.0:
				_vel = 0.0
		"tap":
			var h: = _hit(pos)
			var same: bool = h.kind == p.hit.kind and int(h.get("i", -1)) == int(p.hit.get("i", -1))
			if same:
				if bool(p.long):
					pass
				elif now - float(p.t) >= LONG_MS and not _pcx():
					_long_press(h)
				elif p_pc_sell_click(h):
					pass
				elif _pc_pick(h, pos):
					pass
				else:
					_tap(h)
	panel.queue_redraw()
	bag_view.queue_redraw()
	_update_process()

func _update_process() -> void :
	set_process( not _press.is_empty() or not _drag.is_empty() or absf(_vel) > 0.0 or _tap_timer > 0.0 or _pv_at > 0.0 or (visible and (_sparkle_on or _edge_on or _cd_sig != "" or bool(get_meta("p18l_sox", false)))))

func _process(dt: float) -> void :
	var now: = Time.get_ticks_msec()

	if visible:
		var cs: String = load("res://scripts/ui/item_cd.gd").sig()
		if cs != _cd_sig:
			_cd_sig = cs
			bag_view.queue_redraw()
			if cs == "":
				_update_process()
	if _sparkle_on and visible and now >= _sparkle_next:
		_sparkle_next = now + 33.0
		bag_view.queue_redraw()
	elif _edge_on and visible and now >= _edge_next:
		_edge_next = now + (50.0 if p281_pet_on else 1000.0 / EDGE_FPS)
		bag_view.queue_redraw()
	var sox: = bool(get_meta("p18l_sox", false))
	if sox and not visible:
		set_meta("p18l_sox", false)
		_update_process()
	elif sox and now >= int(get_meta("p18l_sox_at", 0)):
		set_meta("p18l_sox", false)
		set_meta("p18l_sox_at", now + 40)
		panel.queue_redraw()
		bag_view.queue_redraw()
	elif not sox:
		_update_process()


	if not _press.is_empty() and _press.mode == "tap" and not _press.long and now - float(_press.t) >= LONG_MS and not _pcx():
		if _item_for_hit(_press.hit) != null:
			_press.long = true
			_last_tap = {}
			_tap_timer = 0.0
			p281_long(_press.hit)
			bag_view.queue_redraw()
			panel.queue_redraw()
	if _pv_at > 0.0 and now >= _pv_at:
		_pv_at = 0.0
		_pv_refresh(true)

	if _tap_timer > 0.0 and now >= _tap_timer:
		_tap_timer = 0.0
		var lt: = _last_tap
		_last_tap = {}
		_open_card(lt.hit)

	if _press.is_empty() and _drag.is_empty() and absf(_vel) > 0.0:
		_vel *= exp( - dt * 3.2)
		if absf(_vel) < 25.0:
			_vel = 0.0
		var before: = _scroll
		_scroll_to(_scroll + _vel * dt)
		if is_equal_approx(before, _scroll):
			_vel = 0.0

	if not _drag.is_empty() and not bool(_drag.get("reveal", false)):
		var p: = _local_css(_drag.pos)
		var br: = _bag_rect()
		if p.x >= br.position.x and p.x <= br.end.x:
			var edge: = 26.0
			var sp: = 0.0
			if p.y < br.position.y + edge and p.y > br.position.y - 20.0:
				sp = - (1.0 - (p.y - br.position.y) / edge) * 520.0
			elif p.y > br.end.y - edge and p.y < br.end.y + 20.0:
				sp = (1.0 - (br.end.y - p.y) / edge) * 520.0
			if sp != 0.0:
				_scroll_to(_scroll + clampf(sp, -520.0, 520.0) * dt)
				_retarget()
	_update_process()

func _scroll_to(s: float) -> void :
	var ns: = clampf(s, 0.0, _max_scroll())
	if not is_equal_approx(ns, _scroll):
		_scroll = ns
		bag_view.queue_redraw()


func _tap(h: Dictionary) -> void :
	var now: = Time.get_ticks_msec()
	match str(h.kind):
		"close":
			close()
		"stack":
			_send("inv.autostack", {})
		"pcsell":
			p_pc_sell_set( not p_pc_sell)
		"tab":
			set_doll_tab(str(h.tab))
		"pv":
			_pv_rotate(int(h.b))
		"ptab":
			p281_set_page(int(h.page))
		"equip":
			_open_card(h)
		"bag":
			var st = _item_for_hit(h)
			if st == null:
				return
			var d: = Db.def(str(st.itemId))
			if quick_pick >= 0:

				var slot: = quick_pick
				quick_pick = -1
				p24v_last_uid = str(st.get("uid", "")) if st.get("uid") != null else ""
				hotbar_drop.emit(1, slot, str(st.itemId))
				close()
				return
			if p_pc_split(h, st):
				return
			_open_card(h)

func _open_card(h: Dictionary) -> void :
	var st = _item_for_hit(h)
	if st == null:
		return
	detail.set("p_hover_at", Vector2(-1, -1))
	detail.me = me
	var ref: = {"c": "bag", "i": int(h.i)} if h.kind == "bag" else {"c": "equip", "i": int(h.i)}
	detail.p283_anchor = _win
	detail.open(ref, st)



func _long_press(h: Dictionary) -> void :
	if _item_for_hit(h) == null:
		return
	_open_card(h)


func _right_click(i: int, st: Dictionary) -> bool:
	var d: = Db.def(str(st.itemId))
	match str(d.get("type", "")):
		"consumable":
			return _use_consumable(i, d)
		"silkScroll", "title", "titleColor", "goldScroll":
			_send("inv.use", {"bagSlot": i})
			return true
		"balloon":
			if get_parent().has_method("p208_balloon_active") and get_parent().p208_balloon_active(str(d.get("balloonCat", ""))):
				_toast(P208_BALLOON_BUSY)
				var cw = get_parent().win("chat") if get_parent().has_method("win") else null
				if cw != null and cw.has_method("on_frame"):
					cw.on_frame("chat.recv", {"ch": "system", "text": P208_BALLOON_BUSY})
				return true
			_send("inv.use", {"bagSlot": i})
			return true
		"elixir", "powder", "magicstone", "attrstone":
			get_parent().open_window("alchemy")
			return true
		"auctioneer":
			var r: = get_parent()
			var mw = r.win("auctions")
			if mw != null and mw.visible:
				mw.open({"create": i})
			else:
				r.open_window("auctions", {"create": i})
			return true
		"petScroll":
			_pet_scroll(i)
			return true
		"growthPetFlute":
			_send("gpet.summon", {"bagSlot": i})
			return true
		"petConsumable":
			_pet_food(i)
			return true
		"mount":
			_send("mount.use", {"bagSlot": i})
			return true
		"repairHammer":
			_p18n_hammer(i)
			return true
		"reviveScroll":
			if load("res://scripts/macro.gd").p359_scroll_blocked() != "":
				_toast(load("res://scripts/macro.gd").P359_TEXT)
				return true
			_send("inv.use", {"bagSlot": i})
			return true
		"statReset", "masteryReset":
			p_pcr_real_card()
			detail.open({"c": "bag", "i": i}, st, "reset")
			return true
		"bagExpand", "storageExpand", "carrierExpand", "professionScroll", "spSaver", "spScroll":
			_not_native(str(d.get("name", "This item")))
			return true
	return false


func _use_consumable(i: int, d: Dictionary) -> bool:

	var m = UiRoot.instance.macro if UiRoot.instance != null else null
	if m != null and m.potion_send(i) != "na":
		return true
	var g: = str(d.get("cooldownGroup", ""))
	var now: = Time.get_ticks_msec()
	if g != "" and float(item_cd.get(g, 0.0)) > now:
		return true
	_send("inv.use", {"bagSlot": i})
	if g != "":
		item_cd[g] = now + float(d.get("cooldownMs", 0))
	return true


func _pet_scroll(i: int) -> void :
	if bool(pet.get("active", false)) and int(pet.get("bagSlot", -1)) == i:
		UiRoot.instance.open_window("pet", "pet")
		return
	var settings = pet.get("settings")
	if not (settings is Dictionary):
		settings = {"grab": true, "scope": "own", "gold": true, "equipment": true, "other": true}
	_send("pet.summon", {"bagSlot": i, "settings": settings})


func _pet_food(i: int) -> void :
	var d: = {"bagSlot": i}
	var mounted: bool = main != null and main.get("self_ent") != null and main.self_ent.get("mount") != null and main.self_ent.mount != null
	var st = bag[i] if i >= 0 and i < bag.size() else null
	var hgp: bool = st is Dictionary and (str(Db.def(str(st.get("itemId", ""))).get("action", "")) == "hgp" or str(st.get("itemId", "")).begins_with("pet_hgp_"))
	if hgp:
		d.petTarget = "growth"
	elif mounted or p_kit_for_transport(st):
		d.petTarget = "mount"
	_send("inv.use", d)


func _use_real(i: int, st: Dictionary) -> void :
	var d: = Db.def(str(st.itemId))
	var t: = str(d.get("type", "")) if d.has("type") else Db.item_type(str(st.itemId), st)
	if Db.is_equippable(d) or t == "avatar":
		_equip_from_bag(i, d, st)
		return
	match t:
		"silkScroll", "title", "titleColor", "balloon", "goldScroll":
			_right_click(i, st)
			return
		"consumable":
			_use_consumable(i, d)
			return
		"petScroll":
			_pet_scroll(i)
			return
		"mount":
			_send("mount.use", {"bagSlot": i})
			return
		"growthPetFlute":
			_send("gpet.summon", {"bagSlot": i})
			return
		"petConsumable":
			_pet_food(i)
			return
	if t != "" and _right_click(i, st):
		return
	_send("inv.use", {"bagSlot": i})


func _ring_slot() -> String:

	return "ringL" if not (equip.get("ringL") is Dictionary) or equip.get("ringR") is Dictionary else "ringR"


func _equip_from_bag(i: int, d: Dictionary, st: Dictionary) -> void :
	if p_pc_devil_gate(i, st):
		return
	var slot: = str(d.get("slot", "")) if d.get("slot") != null else ""
	var item_id: = str(st.get("itemId", ""))
	if (slot == "" or slot == "avatarDress") and Db.is_avatar(item_id, d):
		var rx: = RegEx.create_from_string("_attach\\d*$")
		var rh: = RegEx.create_from_string("_hat\\d*$")
		if slot == "" or not slot.begins_with("avatar"):
			slot = "avatarAttach" if rx.search(item_id) else "avatarHat" if rh.search(item_id) else "avatarDress"
	if slot == "" and str(d.get("type", "")) == "weapon":
		slot = "weapon"
	if slot == "" and str(d.get("type", "")) == "shield":
		slot = "shield"
	if slot == "ring":
		slot = _ring_slot()
	var eqi: = EQ.find(slot)
	if eqi < 0:
		return
	_send("inv.move", {"from": {"c": "bag", "i": i}, "to": {"c": "equip", "i": eqi}})


func _equip_double(i: int) -> void :
	var st = bag[i] if i < bag.size() else null
	if not (st is Dictionary):
		return
	var d: = Db.def(str(st.itemId))
	if not Db.is_equippable(d):
		return
	if p_pc_devil_gate(i, st):
		return
	if Devil.is_devil(str(st.itemId)) and not Devil.is_awakened(st):
		_toast(Devil.ERR_TEXT["err.devil.not_awakened"])
		_open_card({"kind": "bag", "i": i})
		return
	if str(d.get("type", "")) == "weapon" and Db.TOOL_PROFESSION.has(str(d.get("weaponType", ""))):
		var need: String = Db.TOOL_PROFESSION[str(d.weaponType)]
		var has: = false
		for pr in me.get("professions", []):
			if pr is Dictionary and str(pr.get("id", pr.get("professionId", ""))) == need:
				has = true
		if not has:
			_toast("Requires the %s profession." % need.capitalize())
			return
	if Db.is_gear(d) and str(d.get("race", "")) != "" and str(me.race) != "" and str(d.race) != str(me.race):
		_toast("Only European characters can wear that." if d.race == "european" else "Only Chinese characters can wear that.")
		return
	var slot: = str(d.get("slot", ""))
	if slot == "ring":
		slot = _ring_slot()
	var eqi: = EQ.find(slot)
	if eqi < 0:
		return
	_send("inv.move", {"from": {"c": "bag", "i": i}, "to": {"c": "equip", "i": eqi}})


func _unequip(eqi: int) -> void :
	var name: String = EQ[eqi]
	if not (equip.get(name) is Dictionary):
		return
	var empty: = -1
	for j in bag.size():
		if not (bag[j] is Dictionary):
			empty = j
			break
	if empty < 0:
		_toast("Your bag is full.")
		return
	_send("inv.move", {"from": {"c": "equip", "i": eqi}, "to": {"c": "bag", "i": empty}})


func _nonce() -> String:
	var t: = Time.get_unix_time_from_system() * 1000.0
	var chars: = "0123456789abcdefghijklmnopqrstuvwxyz"
	var s: = ""
	var n: = int(t)
	while n > 0:
		s = chars[n % 36] + s
		n /= 36
	for _i in 6:
		s += chars[randi() % 36]
	return s

func _on_card_act(act: String, v: Dictionary, qty: int) -> void :
	var ref: Dictionary = v.ref
	var i: = int(ref.i)
	var st: Dictionary = v.stack
	match act:
		"silk_ok":
			detail.close()
			_send("inv.use", {"bagSlot": i})
		"equip":
			detail.close()
			_equip_from_bag(i, v.def, st)
		"unequip":
			detail.close()
			_unequip(i)
		"bless":
			detail.close()
			var bt: = {"itemId": str(v.itemId), "name": str(v.name), "blues": st.get("blues", []) if st.get("blues") is Array else []}
			if str(ref.c) == "equip":
				var sn: = str(EQ[i]) if i >= 0 and i < EQ.size() else ""
				bt.slot = {"avatarHat": 0, "avatarDress": 1, "avatarAttach": 2, "avatarFlag": 3}.get(sn, 1)
			else:
				bt.bagSlot = i
			get_parent().open_window("avatar_bless", bt)
		"use":
			detail.close()
			_use_real(i, st)
		"awaken":


			_send("inv.use", {"bagSlot": i})
		"alchemy":
			detail.close()
			var r: = get_parent()
			if v.gear or bool(v.get("devil", false)):
				r.open_window("alchemy", {"ref": {"c": str(ref.c), "i": i}, "tab": "enhance"})
			else:
				r.open_window("alchemy", {"tab": "stone" if str(v.type) in ["magicstone", "attrstone"] else "enhance", 
					"from": "powder" if str(v.type) == "powder" else str(v.itemId)})
		"sell", "drop":
			var gold0: = gold
			var nm: = str(v.name)
			var payload: = {"bagSlot": i, "itemId": str(v.itemId), "qty": qty, "plus": int(st.get("plus", 0)), "nonce": _nonce()}
			if act == "sell":
				detail.set_after( func(_now): _sold_toast(nm, qty, gold0))
				_send("inv.sell", payload)
			else:
				detail.set_after( func(_now): _toast("Dropped %s%s" % [nm, (" ×%d" % qty) if qty > 1 else ""]))
				_send("inv.drop", payload)
		"split":
			_send("inv.split", {"bagSlot": i, "itemId": str(v.itemId), "qty": qty})
		"destroy":
			_send("inv.destroy", {"bagSlot": i, "itemId": str(v.itemId), "qty": int(st.get("qty", 1))})
			detail.close()
		"reset":

			_send("item.reset", {"op": "mastery" if str(v.type) == "masteryReset" else "stats", "bagSlot": i})
			detail.close()


func _start_drag(src: Dictionary, st: Dictionary, pos: Vector2) -> void :
	_press.mode = "drag"
	_press.long = false
	_last_tap = {}
	_tap_timer = 0.0
	_vel = 0.0
	_drag = {"src": src, "stack": st, "pos": pos, "target": {}, "reveal": false}
	_drag_move(pos)

func _drag_move(pos: Vector2) -> void :
	_drag.pos = pos

	if not bool(_drag.reveal) and str(_hit(pos, true).kind) == "out" and str(_drag.src.c) in ["bag", "equip"]:
		_drag.reveal = true
		panel.modulate.a = 1.0 if _pcx() else 0.12
		_set_hud_reveal(true)
	_retarget()

func _retarget() -> void :
	var t: = {}
	if bool(_drag.reveal):
		t = _hotbar_at(_drag.pos)
	else:
		var h: = _hit(_drag.pos, true)
		if str(h.kind) == "ptab":
			p281_set_page(int(h.page))
		match str(h.kind):
			"bag", "equip", "trash":
				t = h
		t = p212_smart_target(t, h)
	if str(t.get("kind", "")) == "bag" and str(_drag.src.c) == "bag" and int(t.i) == int(_drag.src.i):
		t = {}
	if str(t.get("kind", "")) == "equip" and str(_drag.src.c) == "equip" and int(t.i) == int(_drag.src.i):
		t = {}
	if JSON.stringify(t) != JSON.stringify(_drag.get("target", {})):
		_drag.target = t
		panel.queue_redraw()
		bag_view.queue_redraw()
	ghost.queue_redraw()

func _drop(_pos: Vector2) -> void :
	var t: Dictionary = _drag.get("target", {})
	var src: Dictionary = _drag.src
	var st: Dictionary = _drag.stack
	_cancel_drag()
	match str(t.get("kind", "")):
		"bag":
			_send("inv.move", {"from": {"c": str(src.c), "i": int(src.i)}, "to": {"c": "bag", "i": int(t.i)}})
		"equip":
			if str(src.c) == "bag" and p_pc_devil_gate(int(src.i), st):
				return
			_send("inv.move", {"from": {"c": str(src.c), "i": int(src.i)}, "to": {"c": "equip", "i": int(t.i)}})
		"equipauto":
			_equip_from_bag(int(src.i), Db.def(str(st.get("itemId", ""))), st)
		"unequipauto":
			var fi: = p212_first_free()
			if fi < 0:
				_toast("Your inventory is full.")
			else:
				_send("inv.move", {"from": {"c": str(src.c), "i": int(src.i)}, "to": {"c": "bag", "i": fi}})
		"trash":
			detail.me = me
			detail.open({"c": "bag", "i": int(src.i)}, st, "destroy")
		"hotbar":

			p24v_last_uid = str(st.get("uid", "")) if st.get("uid") != null else ""
			hotbar_drop.emit(int(t.row), int(t.idx), str(st.get("itemId", "")))

func _sold_toast(nm: String, qty: int, gold0: int) -> void :
	var g: = gold - gold0
	_toast(("Sold %s%s for %s Gold" % [nm, (" ×%d" % qty) if qty > 1 else "", Db.num(g)]) if g > 0 else "Sold %s" % nm)

func _cancel_drag() -> void :
	if _drag.is_empty():
		return
	if bool(_drag.get("reveal", false)):
		_set_hud_reveal(false)
	_drag = {}
	panel.modulate.a = 1.0
	_redraw_all()



func _set_hud_reveal(on: bool) -> void :
	var r: = get_parent()
	if r != null and r.has_method("p18z_reveal"):
		r.p18z_reveal(on)
		return
	if main == null or main.get("hud") == null:
		return
	var h: Node = main.hud
	if not (h.get("vis") is Dictionary):
		return
	h.vis.combat = on
	h.queue_redraw()


var sent_log: Array = []
func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d])
	if sent_log.size() > 32:
		sent_log.pop_front()
	var net: = get_node_or_null("/root/Net")
	if net:
		if net.p59_weapon_slot_move(t, d) and UiRoot.instance != null and UiRoot.instance.main != null:
			UiRoot.instance.main.p59_manual_weapon()
		net.send(t, d)

func _toast(msg: String) -> void :
	var r: = get_parent()
	if r and r.has_method("toast"):
		r.toast(msg)

func _not_native(what: String) -> void :
	_toast("%s is not in the native client yet" % what)


var _cd_sig: = ""


var _p18n_wait: = false



func _p18n_hammer(bag_slot: int) -> void :
	_p18n_wait = true
	_send("item.repairHammer", {"bagSlot": bag_slot})

func _p18n_notice(d: Dictionary) -> void :
	if not _p18n_wait:
		return
	var key: = str(d.get("key", "")) if d.get("key") != null else ""
	if key == "":
		key = "err.%s" % str(d.get("code", ""))
	if key != "sys.economy.repaired_free" and key != "sys.economy.nothing_to_repair" and not key.begins_with("err."):
		return
	_p18n_wait = false
	var Fmt = load("res://scripts/ui/chat_format.gd")
	var text: = ""
	if Fmt.has_key(key):
		text = Fmt.tr_key(key, Fmt.resolve(d.get("params")))
	if text.strip_edges() != "":
		_toast(text)


var p24v_last_uid: = ""





const P66_NO_3D: = false


const P208_BALLOON_BUSY: = "Cannot be used with the active balloon."






func p212_kind_tab(item_id: String) -> String:
	var d: = Db.def(item_id)
	if Db.is_devil(d, item_id):
		return "avatar"
	if Db.is_avatar(item_id, d):
		return "avatar"
	return "gear" if Db.is_equippable(d) else ""

func p212_smart_target(t: Dictionary, h: Dictionary) -> Dictionary:
	var src: Dictionary = _drag.src
	var iid: = str(_drag.stack.get("itemId", ""))
	if str(src.c) == "bag":
		var kt: = p212_kind_tab(iid)
		var on_doll: = _doll_rect().has_point(_local_css(_drag.pos))
		if str(t.get("kind", "")) == "equip" and kt != doll_tab:
			return {}
		if str(t.get("kind", "")) != "equip" and on_doll:
			return {"kind": "equipauto"} if kt != "" and kt == doll_tab else {}
		return t
	if str(src.c) == "equip":
		if str(h.get("kind", "")) == "bagbg":
			return {"kind": "unequipauto"}
		if str(t.get("kind", "")) == "bag" and int(t.i) < bag.size() and bag[int(t.i)] is Dictionary:
			return {"kind": "unequipauto"}
	return t

func p212_first_free() -> int:
	for i in bag.size():
		if not (bag[i] is Dictionary):
			return i
	return -1











const OrigWin: = preload("res://scripts/ui/orig_win.gd")
const P281_INV: = Vector2(13.0, 63.0)
const P281_EQ: = Vector2(198.0, 41.0)
const P281_PAGE: = 32
const P281_EQ_SLOTS: = {"head": [5.0, 86.0, "equip_slot_helm"], "chest": [5.0, 129.0, "equip_slot_mail"], 
	"shoulder": [141.0, 86.0, "equip_slot_shoulderguard"], "gloves": [141.0, 129.0, "equip_slot_gauntlet"], 
	"pants": [5.0, 172.0, "equip_slot_pants"], "boots": [141.0, 172.0, "equip_slot_boots"], 
	"weapon": [12.0, 12.0, "equip_slot_weapon"], "shield": [134.0, 12.0, "equip_slot_shield"], 
	"earring": [5.0, 215.0, "equip_slot_earring"], "necklace": [141.0, 215.0, "equip_slot_necklace"], 
	"ringL": [5.0, 258.0, "equip_slot_l_ring"], "ringR": [141.0, 258.0, "equip_slot_r_ring"]}
const P281_JOB: = [141.0, 308.0, "equip_slot_specialdress"]
const P281_AV_SLOTS: = {"avatarHat": [5.0, 86.0, "equip_slot_helm"], "avatarDress": [5.0, 129.0, "equip_slot_cloth"], 
	"avatarAttach": [141.0, 129.0, "equip_slot_pandernt"], "avatarDevil": [5.0, 172.0, "equip_slot_extraneous01"]}
const P281_FLAG: = [141.0, 86.0, "equip_slot_plag"]
var p281_win = OrigWin.new("inventory")
var p281_page: = 0
var _s: = 1.0

func p281_r(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(Vector2(x, y) * _s, Vector2(w, h) * _s)

func p281_pages() -> int:
	return clampi(int(ceil(bag.size() / float(P281_PAGE))), 1, P331_MAX_PAGES)

func p281_eq_slot(name: String) -> Rect2:
	var t = (P281_AV_SLOTS if doll_tab == "avatar" else P281_EQ_SLOTS).get(name)
	if t == null:
		return Rect2()
	return p281_r(P281_EQ.x + float(t[0]), P281_EQ.y + float(t[1]), 32.0, 32.0)

func p281_tab(i: int) -> Rect2:
	var xs: = [4.0, 64.0, 118.0]
	var ws: = [60.0, 56.0, 57.0]
	return p281_r(P281_INV.x + xs[i], P281_INV.y - 23.0, ws[i], 24.0)

func p281_toggle() -> Rect2:
	return p281_r(P281_EQ.x + 1.0, P281_EQ.y + 305.0, 40.0, 40.0)

func p281_stack() -> Rect2:
	return p281_r(278.0, 17.0, 76.0, 24.0)

func p281_set_page(p: int) -> void :
	p = clampi(p, 0, p281_pages() - 1)
	if p == p281_page:
		return
	p281_page = p
	panel.queue_redraw()
	bag_view.queue_redraw()


func p281_slot_art(ci: CanvasItem, r: Rect2, art: String) -> void :
	var t: = OSkin.tex("equip/" + art)
	if t != null:
		ci.draw_texture_rect(t, Rect2((r.position - Vector2(4.0, 4.0) * _s) * k, (r.size + Vector2(8.0, 8.0) * _s) * k), false)


func p281_outline(ci: CanvasItem, r: Rect2) -> void :
	var rk: = Rect2(r.position * k, r.size * k)
	var e: = 4.0 * _s * k
	var ls: = OSkin.tex("common/com_lattice_outline_left_side")
	var rs: = OSkin.tex("common/com_lattice_outline_right_side")
	if ls == null or rs == null:
		return
	ci.draw_texture_rect(ls, Rect2(rk.position + Vector2(0, e), Vector2(e, rk.size.y - 2.0 * e)), false)
	ci.draw_texture_rect(rs, Rect2(Vector2(rk.end.x - e, rk.position.y + e), Vector2(e, rk.size.y - 2.0 * e)), false)
	var lu: = OSkin.tex("common/com_lattice_outline_left_up")
	var ru: = OSkin.tex("common/com_lattice_outline_right_up")
	var ld: = OSkin.tex("common/com_lattice_outline_left_down")
	var rd: = OSkin.tex("common/com_lattice_outline_right_down")
	if lu != null:
		ci.draw_texture_rect(lu, Rect2(rk.position, Vector2(e, e)), false)
	if ru != null:
		ci.draw_texture_rect(ru, Rect2(Vector2(rk.end.x - e, rk.position.y), Vector2(e, e)), false)
	if ld != null:
		ci.draw_texture_rect(ld, Rect2(Vector2(rk.position.x, rk.end.y - e), Vector2(e, e)), false)
	if rd != null:
		ci.draw_texture_rect(rd, Rect2(rk.end - Vector2(e, e), Vector2(e, e)), false)


func p281_press(h: Dictionary, at: Vector2) -> void :
	match str(h.get("kind", "")):
		"ptab":
			_down_btn = ""
		"title":
			p281_win.drag_begin(at, _css)


func p281_long(h: Dictionary) -> void :
	var st = _item_for_hit(h)
	if st == null or _press.is_empty():
		return
	match str(h.get("kind", "")):
		"bag":
			_start_drag({"c": "bag", "i": int(h.i)}, st, _press.pos)
		"equip":
			_start_drag({"c": "equip", "i": int(h.i)}, st, _press.pos)




var p281_pet_on: = false
var p281_pet_born: = 0
var p281_pet_seed: = randi() % 9

func p281_pet_fx(ci: CanvasItem, rk: Rect2) -> void :
	var now: = Time.get_ticks_msec()
	var et: = OSkin.tex("pet/pt_edge_effect")
	if et != null:
		var counter: = (p281_pet_seed + int(now / 50)) % 9
		var f: = 8 - counter
		var fw: = et.get_width() / 9.0
		ci.draw_texture_rect_region(et, rk, Rect2(f * fw, 0.0, fw, et.get_height()))
	var lt: = OSkin.tex("pet/pt_life_effect")
	var age: = now - p281_pet_born
	if lt != null and p281_pet_born > 0 and age < 640:
		var lw: = lt.get_width() / 8.0
		ci.draw_texture_rect_region(lt, rk, Rect2(int(age / 80) * lw, 0.0, lw, lt.get_height()))
	p281_pet_on = true
	_edge_on = true





var p283_over: Control = null

func p283_draw_over() -> void :
	if not visible:
		return
	var ci: = p283_over
	if doll_tab == "avatar":
		_draw_avatar_tab(ci)
	else:
		_draw_gear_tab(ci)
	var tb: = p281_toggle()
	OSkin.art_button(ci, Rect2(tb.position * k, tb.size * k), "equip/equip_slot_avata_button" if doll_tab == "gear" else "equip/equip_slot_equipment_button", _down_btn == "tab:" + ("avatar" if doll_tab == "gear" else "gear"))
	if _pv_shown():
		for i in 3:
			var b: = _pv_btn(i)
			OSkin.art_button(ci, Rect2(b.position * k, b.size * k), ROT_ART[i], _down_btn == "pv:%d" % i)
	var tg: Dictionary = _drag.get("target", {})
	if str(tg.get("kind", "")) == "equip":
		var hr: = _equip_rect(str(tg.name))
		if hr.size.x > 0.0:
			OSkin.select_frame(ci, Rect2(hr.position * k, hr.size * k))
	if OSkin.p409_debug:
		var p409_t: Rect2 = p281_win.p409_tap(_s)
		OSkin.dash_rect(ci, Rect2(p409_t.position * k, p409_t.size * k), k)


const P331_MAX_PAGES: = 3






var p409_hit: Control = null

func p409_place() -> void :
	if p409_hit == null:
		p409_hit = Control.new()
		p409_hit.mouse_filter = Control.MOUSE_FILTER_STOP
		p409_hit.gui_input.connect( func(ev: InputEvent):
			if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
				ev = ev.duplicate()
				ev.position += p409_hit.position
			_panel_input(ev)
			p409_hit.accept_event())
		panel.add_child(p409_hit)
	var t: Rect2 = p281_win.p409_tap(_s)
	p409_hit.position = t.position * k
	p409_hit.size = t.size * k




var _pc_held: = false
var _pc_hover: = {}
var _pc_mouse: = Vector2.ZERO

func _pcx() -> bool:
	return bool(load("res://scripts/hud.gd").get("pcx_pc"))

func _pc_pick(h: Dictionary, pos: Vector2) -> bool:
	if not _pcx() or not (str(h.get("kind", "")) in ["bag", "equip"]):
		return false
	var st = _item_for_hit(h)
	if not (st is Dictionary):
		return false
	if str(h.kind) == "bag" and p_pc_split(h, st):
		_press = {}
		return true
	var src: = {"c": "bag", "i": int(h.i)} if str(h.kind) == "bag" else {"c": "equip", "i": int(h.get("i", -1))}
	_start_drag(src, st, pos)
	_press = {}
	p_pbg_sound(str(st.get("itemId", "")))
	_pc_held = true
	_pc_hover = {}
	p_pc_card_close()
	return true

func _input(ev: InputEvent) -> void :
	if not _pcx() or not visible:
		return
	if _pc_held:
		if _drag.is_empty():
			_pc_held = false
			return
		if ev is InputEventMouseMotion:
			_drag_move(ev.position)
			p_pcd_route(ev.position, false)
		elif ev is InputEventScreenTouch and ev.index == 0 and not ev.pressed:
			_pc_held = false
			_drag_move(ev.position)
			p_pcd_route(ev.position, true)
			if str(_drag.get("target", {}).get("kind", "")) in ["bag", "equip", "equipauto", "unequipauto"]:
				p_pbg_sound(str(_drag.stack.get("itemId", "")))
			_drop(ev.position)
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			_pc_held = false
			_cancel_drag()
		elif not (ev is InputEventScreenTouch or ev is InputEventMouseButton):
			return
		get_viewport().set_input_as_handled()
		return
	if p_pc_sell and ((ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT) or (ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE)):
		p_pc_sell_set(false)
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		var h: = _hit(ev.position)
		var st = _item_for_hit(h)
		if str(h.get("kind", "")) == "bag" and st is Dictionary:
			_use_real(int(h.i), st)
			get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion:
		var h2: = _hit(ev.position)
		var nh: = h2 if (str(h2.get("kind", "")) in ["bag", "equip"] and _item_for_hit(h2) is Dictionary) else {}
		_pc_mouse = ev.position
		if JSON.stringify(nh) != JSON.stringify(_pc_hover):
			_pc_hover = nh
			if nh.is_empty():
				p_pc_card_close()
			else:
				var hst = _item_for_hit(nh)
				p_pc_card({"c": "bag", "i": int(nh.i)} if str(nh.kind) == "bag" else {"c": "equip", "i": int(nh.get("i", -1))}, hst, ev.position)


func p_pc_card(ref: Dictionary, st, at: Vector2) -> void :
	if not (st is Dictionary) or detail == null:
		return
	if p_pc_sell and detail.is_open() and not (detail.get("p_hover_at") is Vector2 and (detail.p_hover_at as Vector2).x >= 0.0):
		return
	if p_pcr_confirm_open():
		return
	detail.me = me
	detail.p283_anchor = _win
	detail.set("p_hover_at", at)
	detail.open(ref, st)

func p_pc_card_close() -> void :
	if detail != null and detail.is_open() and detail.get("p_hover_at") is Vector2 and (detail.p_hover_at as Vector2).x >= 0.0:
		detail.close()
	if detail != null:
		detail.set("p_hover_at", Vector2(-1, -1))





var p_pc_sell: = false

func p_pc_sell_rect() -> Rect2:
	return p281_r(34.0, 17.0, 76.0, 24.0)

func p_pc_sell_set(on: bool) -> void :
	p_pc_sell = on and _pcx()
	if p_pc_sell and not _drag.is_empty():
		_pc_held = false
		_cancel_drag()
	panel.queue_redraw()

func p_pc_sell_click(h: Dictionary) -> bool:
	if not p_pc_sell or not _pcx() or str(h.get("kind", "")) != "bag":
		return false
	if not (_item_for_hit(h) is Dictionary):
		return true
	p_pc_card_close()
	_open_card(h)
	var ids: Array = []
	for a in detail.actions():
		ids.append(str(a[0]))
	if "npcsell" in ids:
		detail.call("_act", "npcsell")
	elif "sell" in ids:
		detail.call("_act", "sell")
	return true






var p_pc_awaken: = {}

func p_pc_devil_gate(i: int, st) -> bool:
	if not _pcx() or not (st is Dictionary) or not Devil.is_devil(str(st.get("itemId", ""))) or Devil.is_awakened(st):
		return false
	p_pc_card_close()
	var r = get_parent()
	if r != null and r.has_method("open_window"):
		r.open_window("devil_awaken", {"bagSlot": i, "uid": str(st.get("uid", "")) if st.get("uid") != null else "", "itemId": str(st.itemId)})
	return true

func p_pc_awaken_yes(i: int, uid: String) -> void :
	var st = bag[i] if i >= 0 and i < bag.size() else null
	if not (st is Dictionary) or not Devil.is_devil(str(st.get("itemId", ""))) or (uid != "" and str(st.get("uid", "")) != uid):
		return
	p_pc_awaken = {"uid": uid, "i": i, "until": Time.get_ticks_msec() + 15000}
	_send("inv.use", {"bagSlot": i})

func p_pc_awaken_after() -> void :
	if p_pc_awaken.is_empty():
		return
	if Time.get_ticks_msec() > int(p_pc_awaken.until):
		p_pc_awaken = {}
		return
	var uid: = str(p_pc_awaken.uid)
	for k in bag.size():
		var st = bag[k]
		if not (st is Dictionary) or not Devil.is_devil(str(st.get("itemId", ""))):
			continue
		if (uid != "" and str(st.get("uid", "")) == uid) or (uid == "" and k == int(p_pc_awaken.i)):
			if Devil.is_awakened(st):
				p_pc_awaken = {}
				_equip_from_bag(k, Db.def(str(st.itemId)), st)
			return








const PCD_BESIDE: = ["trade", "stall"]

func p_pcd_route(pos: Vector2, release: bool) -> void :
	if _drag.is_empty() or not (_drag.get("src") is Dictionary) or str(_drag.src.get("c", "")) != "bag":
		return
	var r = get_parent()
	var ws = r.get("windows") if r != null else null
	if not (ws is Dictionary):
		return
	for id in PCD_BESIDE:
		var w = ws.get(id)
		if w == null or not is_instance_valid(w) or not w.visible or not w.has_method("_input"):
			continue
		var e: InputEvent
		if release:
			var t: = InputEventScreenTouch.new()
			t.index = 0
			t.pressed = false
			t.position = pos
			e = t
		else:
			var d: = InputEventScreenDrag.new()
			d.index = 0
			d.position = pos
			e = d
		w._input(e)








func p_pbg_sound(item_id: String) -> void :
	if not _pcx() or item_id == "":
		return
	var au = load("res://scripts/audio/sro_audio.gd").get("instance")
	if au != null and au.has_method("item_pick"):
		au.item_pick(item_id)






func p_pcr_real_card() -> void :
	if _pcx() and detail != null:
		detail.set("p_hover_at", Vector2(-1, -1))
		_pc_hover = {}

func p_pcr_confirm_open() -> bool:
	if detail == null or not detail.is_open():
		return false
	if detail.get("p_hover_at") is Vector2 and (detail.p_hover_at as Vector2).x >= 0.0:
		return false
	return detail.get("confirm") is Dictionary and not (detail.confirm as Dictionary).is_empty()


func p_kit_for_transport(st) -> bool:
	if not (st is Dictionary) or not (str(st.get("itemId", "")).begins_with("cos_hp_potion") or str(st.get("itemId", "")).begins_with("cos_cure_all")):
		return false
	var tc = load("res://scripts/trade/trade_client.gd").instance
	return tc != null and tc.has_transport()





func p_pc_split(h: Dictionary, st) -> bool:
	if p_touch_dev() or not Input.is_key_pressed(KEY_SHIFT) or not (st is Dictionary) or int(st.get("qty", 1)) < 2:
		return false
	p_pcr_real_card()
	detail.me = me
	detail.p283_anchor = _win
	detail.open({"c": "bag", "i": int(h.i)}, st, "split")
	return true

static func p_touch_dev() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios")
