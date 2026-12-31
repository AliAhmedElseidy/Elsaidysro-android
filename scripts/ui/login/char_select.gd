extends "res://scripts/ui/login/login_kit.gd"























signal enter_requested(c: Dictionary)
signal create_requested
signal delete_requested(c: Dictionary, typed: String)
signal logout_requested
signal selection_changed(c: Dictionary)

const PresetBody: = preload("res://scripts/ui/login/preset_body.gd")

var chars: Array = []
var sel: = -1
var loading: = false
var cover_text: = ""
var deleting: = false
var delete_error: = ""
var e_del: LineEdit
var stage = null
var p213_roc_bg: = false
var _art: = {}
var _rects: = {}
var _top_h: = 52.0
var _bot_h: = 56.0
var _bot_y: = 300.0
var _safe_top: = 0.0
var _safe_bot: = 0.0
var _top_bar_h: = 52.0
var _bot_bar_h: = 56.0
var _pad_l: = 8.0
var _pad_r: = 8.0
var _mid_pad_l: = 8.0
var _mid_pad_r: = 8.0
var _prev_rect: = Rect2()
var _info: = Rect2()
var _dlg: = Rect2()
var _st: = {}

func _ready() -> void :
	super._ready()
	e_del = make_edit(16, "")
	ascii_only(e_del)
	e_del.text_changed.connect( func(_t): redraw())
	e_del.text_submitted.connect( func(_t): _tap("del:ok"))

func attach_stage(st) -> void :
	stage = st
	if st != null and not st.moved.is_connected(_on_stage_moved):
		st.moved.connect(_on_stage_moved)

func _stage_on() -> bool:
	return stage != null and bool(stage.active)

func _on_stage_moved() -> void :
	_relayout()

func _stage_feed() -> void :
	if stage == null:
		return
	var eqs: Array = []
	var pls: Array = []
	var dvs: Array = []
	for c in chars:
		eqs.append(Txt.equip_dict(c.get("equip", [])))
		var pl: = {}
		for it in (c.get("equip", []) if c.get("equip") is Array else []):
			if it is Dictionary and it.get("plus") != null and int(it.get("slot", -1)) >= 0 and int(it.slot) < Txt.SLOT_ORDER.size():
				pl[Txt.SLOT_ORDER[int(it.slot)]] = int(it.plus) + int(load("res://scripts/ui/item_db.gd").p_adv_active(it))
		pls.append(pl)
		print("JOBSRO p286 select %s weapon %s plus %s (list equip: %s)" % [str(c.get("name", "")), str(eqs[eqs.size() - 1].get("weapon", "")), JSON.stringify(pl), JSON.stringify(c.get("equip", [])).left(300)])
		var dv = c.get("devil")
		var parts: Array = []
		if dv is Dictionary and bool(dv.get("on", false)):
			parts = load("res://scripts/devil.gd").look_parts(str(c.get("style", "")).contains("woman"), str(dv.get("color", dv.get("colour", ""))), int(dv.get("stage", 1)))
		dvs.append(parts)
	stage.set_chars(chars, eqs, pls, dvs, sel)

func attach_preview(p) -> void :
	preview = p
	if p != null and not p.rendered.is_connected(redraw):
		p.rendered.connect(redraw)


func set_chars(list_c: Array, select_id: = "") -> void :
	chars = list_c
	loading = false
	sel = 0 if chars.size() > 0 else -1
	for i in chars.size():
		if select_id != "" and str(chars[i].get("id", "")) == select_id:
			sel = i
	_relayout()
	_stage_feed()
	_sel_changed()

func set_loading(b: bool) -> void :
	loading = b
	_relayout()

func set_cover(s: String) -> void :
	cover_text = s
	_relayout()

func set_busy(b: bool) -> void :
	busy = b
	redraw()

func set_error(s: String) -> void :
	error_text = s
	if s != "":
		info_text = ""
	_relayout()

func set_info(s: String) -> void :
	info_text = s
	_relayout()

func selected() -> Dictionary:
	return chars[sel] if sel >= 0 and sel < chars.size() else {}

func select_index(i: int) -> void :
	if i < 0 or i >= chars.size() or i == sel:
		return
	sel = i
	error_text = ""
	if stage != null:
		stage.select(i)
	_sel_changed()
	_relayout()

func _sel_changed() -> void :
	var c: = selected()
	if preview != null and not c.is_empty() and not _stage_on():
		preview.zoom = false
		preview.body_scale = PresetBody.scale_of(c)
		var eq: = Txt.equip_dict(c.get("equip", []))
		var pl: = {}
		for it in (c.get("equip", []) if c.get("equip") is Array else []):
			if it is Dictionary and it.get("plus") != null and int(it.get("slot", -1)) >= 0 and int(it.slot) < Txt.SLOT_ORDER.size():
				pl[Txt.SLOT_ORDER[int(it.slot)]] = int(it.plus) + int(load("res://scripts/ui/item_db.gd").p_adv_active(it))
		var dv = c.get("devil")
		var dv_parts: Array = []
		if dv is Dictionary and bool(dv.get("on", false)):
			dv_parts = load("res://scripts/devil.gd").look_parts(str(c.get("style", "")).contains("woman"), str(dv.get("color", dv.get("colour", ""))), int(dv.get("stage", 1)))
		preview.set_look(str(c.get("style", "chinaman_bogy")), eq, pl, dv_parts)
	selection_changed.emit(c)
	redraw()

func open_delete() -> void :
	if selected().is_empty() or busy:
		return
	deleting = true
	delete_error = ""
	e_del.text = ""
	_relayout()

func close_delete() -> void :
	deleting = false
	delete_error = ""
	e_del.text = ""
	release_now()
	_relayout()

func set_delete_error(s: String) -> void :
	delete_error = s
	busy = false
	_relayout()


func _layout() -> void :
	_rects.clear()
	var vp: = get_viewport()
	var ins: = UiTheme.insets_css(vp)
	_safe_top = maxf(0.0, ins.position.y)
	_safe_bot = maxf(0.0, ins.size.y)
	var usable_h: = maxf(240.0, _css.y - _safe_top - _safe_bot)
	_top_bar_h = clampf(usable_h * 0.143, 44.0, 96.0)
	_bot_bar_h = clampf(usable_h * 0.155, 56.0, 104.0)
	_top_h = _safe_top + _top_bar_h
	_bot_h = _safe_bot + _bot_bar_h
	_bot_y = _css.y - _bot_h

	var top_pad_l: = UiTheme.side_inset_css(vp, false, 0.0, _top_h) + 8.0
	var top_pad_r: = UiTheme.side_inset_css(vp, true, 0.0, _top_h) + 8.0
	_mid_pad_l = UiTheme.side_inset_css(vp, false, _top_h, _bot_y) + 8.0
	_mid_pad_r = UiTheme.side_inset_css(vp, true, _top_h, _bot_y) + 8.0
	_pad_l = UiTheme.side_inset_css(vp, false, _bot_y, _css.y) + 8.0
	_pad_r = UiTheme.side_inset_css(vp, true, _bot_y, _css.y) + 8.0

	var tbh: = clampf(_top_bar_h * 0.78, 36.0, 44.0)
	var tbw: = clampf(_css.x - top_pad_l - top_pad_r, 80.0, 104.0)
	var tby: = _safe_top + maxf(2.0, (_top_bar_h * 0.92 - tbh) * 0.5)
	_rects["logout"] = Rect2(_css.x - top_pad_r - tbw, tby, tbw, tbh)

	var safe_l: = _pad_l
	var safe_r: = _css.x - _pad_r
	var safe_w: = maxf(220.0, safe_r - safe_l)
	var safe_cx: = (safe_l + safe_r) * 0.5
	var bh: = clampf(_bot_bar_h * 0.78, 44.0, 52.0)
	var by: = _bot_y + _bot_bar_h * 0.08 + (_bot_bar_h * 0.92 - bh) * 0.5
	by = minf(by, _css.y - _safe_bot - bh - 2.0)
	var gap: = clampf(safe_w * 0.014, 6.0, 14.0)
	var aw: = clampf(_bot_bar_h * 0.85, 44.0, 60.0)
	var sw: = clampf(safe_w * 0.21, 108.0, 172.0)
	var ow: = clampf((safe_w - sw - 2.0 * aw - 4.0 * gap) * 0.5, 68.0, 136.0)
	var total_w: = sw + 2.0 * ow + 2.0 * aw + 4.0 * gap
	if total_w > safe_w:
		var scale_b: = safe_w / maxf(1.0, total_w)
		sw *= scale_b
		ow *= scale_b
		aw *= scale_b
		gap *= scale_b
	_rects["enter"] = Rect2(safe_cx - sw * 0.5, by, sw, bh)
	_rects["delete"] = Rect2(safe_cx - sw * 0.5 - gap - ow, by, ow, bh)
	_rects["create"] = Rect2(safe_cx + sw * 0.5 + gap, by, ow, bh)
	_rects["prev"] = Rect2(safe_l, by, aw, bh)
	_rects["next"] = Rect2(safe_r - aw, by, aw, bh)

	var ah: = maxf(60.0, _bot_y - _top_h)
	var info_avail_w: = maxf(120.0, _css.x - _mid_pad_l - _mid_pad_r - 8.0)
	var iw: = clampf(minf(_css.x * 0.26, info_avail_w * 0.45), 168.0, 240.0)
	var ih: = iw * 140.0 / 228.0
	if ih > ah - 20.0:
		ih = maxf(40.0, ah - 20.0)
		iw = ih * 228.0 / 140.0
	_info = Rect2(_mid_pad_l + 4.0, _top_h + 10.0, iw, ih)
	if stage != null and stage.get("p56d_focus") != null:
		_info.position.x = _css.x - _mid_pad_r - 4.0 - iw
	var m: = error_text if error_text != "" else info_text
	var mw: = minf(420.0, safe_w - 16.0)
	var mh: = msg_h(m, mw, 11.0, 2)
	_rects["msg"] = Rect2(safe_cx - mw * 0.5, _bot_y - 8.0 - mh, mw, mh)

	var pw: = minf(ah * 0.8, info_avail_w * 0.5)
	_prev_rect = Rect2(safe_cx - pw * 0.5, _top_h + 6.0, pw, maxf(40.0, ah - 12.0 - 50.0))
	if preview != null and not _stage_on():
		preview.set_render_size(preview_px(_prev_rect))
	_layout_strip()
	_layout_delete()
	if _stage_on():
		_layout_stage()

func _layout_strip() -> void :
	var n: = chars.size()
	if n == 0 or _stage_on():
		return
	var avail_w: = maxf(160.0, _css.x - _mid_pad_l - _mid_pad_r - 16.0)
	var gap: = 6.0
	var cw: = clampf((avail_w - gap * maxf(0, n - 1)) / n, 60.0, 148.0)
	if n * cw + maxf(0, n - 1) * gap > avail_w:
		cw = maxf(44.0, (avail_w - gap * maxf(0, n - 1)) / n)
	var total_w: = n * cw + maxf(0, n - 1) * gap
	var strip_cx: = (_mid_pad_l + _css.x - _mid_pad_r) * 0.5
	var x0: = strip_cx - total_w * 0.5
	var sy: = maxf(_top_h + 6.0, _bot_y - 6.0 - 44.0)
	for i in n:
		_rects["c:%d" % i] = Rect2(x0 + i * (cw + gap), sy, cw, 44.0)
	var mr: Rect2 = _rects.msg
	_rects["msg"] = Rect2(mr.position.x, sy - 8.0 - mr.size.y, mr.size.x, mr.size.y)

func _layout_delete() -> void :
	var safe_l: = maxf(_mid_pad_l, _pad_l)
	var safe_r: = minf(_css.x - _mid_pad_r, _css.x - _pad_r)
	var safe_w: = maxf(240.0, safe_r - safe_l)
	var safe_h: = maxf(200.0, _css.y - _safe_top - _safe_bot - 12.0)
	var dw: = minf(360.0, safe_w - 16.0)
	var warn_h: = msg_h(Txt.t("cs.delete_warning"), dw - 40.0, 10.5, 4)
	var dmh: = msg_h(delete_error, dw - 40.0, 10.5, 2)
	var dh: = 20.0 + 18.0 + 8.0 + warn_h + 8.0 + 14.0 + 6.0 + 32.0 + 6.0 + dmh + 6.0 + 44.0 + 16.0
	var dy: = _safe_top + 6.0 + maxf(0.0, (safe_h - dh) * 0.5)
	_dlg = Rect2(roundf((safe_l + safe_r - dw) * 0.5), roundf(dy), dw, dh)
	var ey: = _dlg.position.y + 20.0 + 18.0 + 8.0 + warn_h + 8.0 + 14.0 + 6.0
	e_del.visible = deleting and visible
	if deleting:
		place_edit(e_del, Rect2(_dlg.position.x + 20.0, ey, dw - 40.0, 32.0), 12.0)
		e_del.placeholder_text = str(selected().get("name", ""))
	var by: = ey + 32.0 + 6.0 + dmh + 6.0
	var dbw: = minf(130.0, (dw - 40.0 - 12.0) * 0.5)
	_rects["del:cancel"] = Rect2(_dlg.get_center().x - 6.0 - dbw, by, dbw, 44.0)
	_rects["del:ok"] = Rect2(_dlg.get_center().x + 6.0, by, dbw, 44.0)
	_rects["del:msg"] = Rect2(_dlg.position.x + 20.0, ey + 32.0 + 6.0, dw - 40.0, dmh)

func _layout_stage() -> void :
	_st.clear()
	if sel < 0 or not stage.ready_:
		return
	var si: Dictionary = stage.screen_info(sel)
	if si.is_empty():
		return
	var head: Vector2 = si.head / k
	var feet: Vector2 = si.feet / k
	var bx: = clampf(feet.x, 160.0, _css.x - 160.0)
	var ly: = clampf(head.y - 44.0, _top_h + 4.0, maxf(_top_h + 4.0, _bot_y - 80.0))
	_st["label"] = Rect2(bx - 150.0, ly, 300.0, 36.0)


func _draw_bg() -> void :
	if _stage_on() and cover_text == "" and stage.ready_:
		return
	if p213_roc_bg and cover_text == "":
		return
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color.BLACK)
	if cover_text != "" or _stage_on():
		return
	var art_name: = "loading_charactercustom_europe"
	if not _art.has(art_name):
		_art[art_name] = art_tex(art_name)
	var tex: Texture2D = _art[art_name]
	if tex != null:
		var s: = maxf(_css.x / tex.get_width(), _css.y / tex.get_height())
		var sz: = tex.get_size() * s
		art(tex, Rect2((_css - sz) * 0.5, sz), Color(0.55, 0.55, 0.6))

func _draw_window() -> void :
	if p213_race_on():
		p213_draw_race()
		return
	if cover_text != "":
		draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color8(6, 8, 12))
		txt(Vector2(0, _css.y * 0.5 + 5.0), cover_text, 14.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, _css.x)
		return
	var st_ready: = not _stage_on() or bool(stage.ready_)
	if st_ready and not loading:
		if _stage_on():
			_draw_stage_names()
		else:
			draw_preview(_prev_rect)
			_draw_strip()

	letterbox(cs_tex("blackbar_up_europe"), 0.0, _top_h, true)
	letterbox(cs_tex("blackbar_down_europe"), _bot_y, _bot_h, false)
	var ts: = clampf(_top_bar_h * 0.34, 14.0, 26.0)
	var t_pad_l: = UiTheme.side_inset_css(get_viewport(), false, 0.0, _top_h) + 8.0
	gold_title(Vector2(t_pad_l + 10.0, _safe_top + _top_bar_h * 0.46 + ts * 0.36), "CHARACTER SELECT", ts)
	art_button(_rects.logout, "logout", Txt.t("cs.logout"), "button_europe", busy, 12.0)
	if loading or not st_ready:
		stxt(Vector2(0, _bot_y + _bot_bar_h * 0.55), Txt.t("cs.loading"), 13.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, _css.x)
		return
	var c: = selected()
	if not _stage_on() or stage.get("p56d_focus") == null or int(stage.p56d_focus) >= 0:
		_draw_info(c)
	var mr: Rect2 = _rects.msg
	if error_text != "":
		_msg_plate(mr, error_text, Color(1.0, 0.62, 0.6))
	elif info_text != "":
		_msg_plate(mr, info_text, UiTheme.TEXT)
	var n: = chars.size()
	var pr: Rect2 = _rects.prev
	var nr: Rect2 = _rects.next
	art_pic(pr, "prev", "bigarrow_left", pic_in(cs_tex("bigarrow_left"), pr, minf(40.0, pr.size.y * 0.86)), busy or n < 2)
	art_pic(nr, "next", "bigarrow_right", pic_in(cs_tex("bigarrow_right"), nr, minf(40.0, nr.size.y * 0.86)), busy or n < 2)
	art_button(_rects.delete, "delete", "DELETE", "button_europe", busy or c.is_empty(), 12.5)
	art_button(_rects.enter, "enter", "START", "button_europe", busy or c.is_empty(), 15.0)
	art_button(_rects.create, "create", "CREATE", "button_europe", busy, 12.5)
	if deleting:
		_draw_delete()

func _msg_plate(r: Rect2, s: String, col: Color) -> void :
	box(r.grow_individual(8.0, 3.0, 8.0, 3.0), 4.0, Color(0, 0, 0, 0.55))
	msg(r.position - Vector2(0, 3), r.size.x, s, col, 11.0, 2)


func _draw_info(c: Dictionary) -> void :
	if c.is_empty():
		return
	art(cs_tex("info_europe"), _info)
	var u: = _info.size.x / 228.0
	var o: = _info.position
	var nfs: = clampf(13.0 * u, 10.5, 15.0)
	stxt(o + Vector2(32.0, 29.0 + 11.0) * u, fit(str(c.get("name", "")), nfs, 700, 164.0 * u), nfs, GOLD, 700, HORIZONTAL_ALIGNMENT_CENTER, 164.0 * u)
	var sfs: = clampf(10.0 * u, 9.0, 12.0)
	var sfs_hm: = clampf(8.2 * u, 7.2, 9.5)
	if c.get("hp") != null:
		var hp_s: = "HP %d" % int(c.hp)
		stxt(o + Vector2(46.0, 53.8) * u + Vector2(0, sfs_hm * 0.36), fit(hp_s, sfs_hm, 700, 136.0 * u), sfs_hm, BTN_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, 136.0 * u)
	if c.get("mp") != null:
		var mp_s: = "MP %d" % int(c.mp)
		stxt(o + Vector2(46.0, 65.8) * u + Vector2(0, sfs_hm * 0.36), fit(mp_s, sfs_hm, 700, 136.0 * u), sfs_hm, BTN_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, 136.0 * u)
	var ry: = o + Vector2(38.0, 80.0 + 11.0) * u
	stxt(ry, "Level", sfs, GOLD_DIM, 400)
	stxt(ry + Vector2(tw("Level ", sfs, 400), 0), str(int(c.get("level", 1))), sfs, BTN_TEXT, 700)
	if c.get("sp") != null:
		var sx: = o + Vector2(126.0, 80.0 + 11.0) * u
		stxt(sx, "SP", sfs, GOLD_DIM, 400)
		stxt(sx + Vector2(tw("SP ", sfs, 400), 0), str(int(c.sp)), sfs, BTN_TEXT, 700)
	var st: = str(c.get("style", ""))
	var kind: = "%s · %s" % [PresetBody.label(st), "European" if PresetBody.race_of(st) == "european" else "Chinese"]
	stxt(o + Vector2(32.0, 102.0 + 11.0) * u, fit(kind, sfs, 400, 164.0 * u), sfs, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, 164.0 * u)


func _draw_stage_names() -> void :
	for i in chars.size():
		var si: Dictionary = stage.screen_info(i)
		if si.is_empty():
			continue
		var r: Rect2 = Rect2(si.rect.position / k, si.rect.size / k)
		if i != sel:
			var nm: = str(chars[i].get("name", ""))
			var hy: float = maxf(si.head.y / k - 6.0, _top_h + 14.0)
			var tr: = Rect2(r.get_center().x - tw(nm, 10.5, 700) * 0.5 - 2.0, hy - 11.0, tw(nm, 10.5, 700) + 4.0, 14.0)
			if not (_st.has("label") and (_st.label as Rect2).grow_individual(-60.0, 0, -60.0, 0).intersects(tr)):
				stxt(Vector2(r.get_center().x - 80.0, hy), nm, 10.5, Color(1, 1, 1, 0.88), 700, HORIZONTAL_ALIGNMENT_CENTER, 160.0)
		var hr: = r.grow(6.0).intersection(Rect2(0.0, _top_h, _css.x, _bot_y - _top_h))
		if hr.size.x > 0.0 and hr.size.y > 0.0:
			hit_add(hr, "s:%d" % i)
	var c: = selected()
	if c.is_empty() or _st.is_empty():
		return
	var lr: Rect2 = _st.label
	stxt(Vector2(lr.position.x, lr.position.y + 15.0), str(c.get("name", "")), 16.0, UiTheme.TEXT, 800, HORIZONTAL_ALIGNMENT_CENTER, lr.size.x)
	stxt(Vector2(lr.position.x, lr.position.y + 31.0), _meta(c), 11.0, GOLD, 400, HORIZONTAL_ALIGNMENT_CENTER, lr.size.x)


func _draw_strip() -> void :
	for i in chars.size():
		var id: = "c:%d" % i
		if not _rects.has(id):
			continue
		var r: Rect2 = _rects[id]
		nine(cs_tex("button_europe_press" if i == sel or _down == id else "button_europe"), r, 7.0, 5.0)
		stxt(Vector2(r.position.x + 4.0, r.position.y + 19.0), fit(str(chars[i].get("name", "")), 12.0, 700, r.size.x - 10.0), 12.0, BTN_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)
		stxt(Vector2(r.position.x + 4.0, r.position.y + 34.0), "Lv %d" % int(chars[i].get("level", 1)), 10.0, GOLD, 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)
		hit_add(r, id)

func _meta(c: Dictionary) -> String:
	return "Lv %d · %s" % [int(c.get("level", 1)), PresetBody.label(str(c.get("style", "")))]


func _draw_delete() -> void :
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.016, 0.024, 0.04, 0.6))
	nine(cs_tex("warning_delete"), _dlg, 12.0, 10.0)
	var x: = _dlg.position.x + 20.0
	var w: = _dlg.size.x - 40.0
	var y: = _dlg.position.y + 20.0
	gold_title(Vector2(x, y + 14.0), fit(Txt.t("cs.delete_title") % str(selected().get("name", "")), 15.0, 800, w), 15.0, w, HORIZONTAL_ALIGNMENT_CENTER)
	y += 18.0 + 8.0
	y += msg(Vector2(x, y - 2.0), w, Txt.t("cs.delete_warning"), UiTheme.TEXT_DIM, 10.5, 4) + 8.0
	txt(Vector2(x, y + 10.0), Txt.t("cs.delete_type"), 10.5, UiTheme.TEXT)
	var dr: Rect2 = _rects["del:msg"]
	if delete_error != "":
		msg(dr.position - Vector2(0, 3), dr.size.x, delete_error, Color(1.0, 0.62, 0.6), 10.5, 2)
	var ok: = e_del.text == str(selected().get("name", "")) and not busy

	hit_add(Rect2(Vector2( - _win.position / k), _css), "shield")
	hit_add(_dlg, "dlg")
	art_button(_rects["del:cancel"], "del:cancel", Txt.t("cs.delete_cancel"), "warning_button", busy, 12.0)
	art_button(_rects["del:ok"], "del:ok", "Delete", "warning_button", not ok, 12.0)


func _tap(id: String) -> void :
	if p213_race_on():
		p213_tap_race(id)
		return
	if cover_text != "" or loading:
		return
	if deleting:
		match id:
			"del:cancel":
				close_delete()
			"del:ok":
				var c: = selected()
				if not c.is_empty() and e_del.text == str(c.get("name", "")) and not busy:
					delete_error = ""
					delete_requested.emit(c, e_del.text)
		return
	if id.begins_with("c:") or id.begins_with("s:"):
		if not busy:
			select_index(int(id.substr(2)))
		return
	match id:
		"prev", "next":
			if not busy and chars.size() > 1:
				select_index((sel + (1 if id == "next" else -1) + chars.size()) % chars.size())
		"enter":
			var c: = selected()
			if not c.is_empty() and not busy:
				enter_requested.emit(c)
		"create":
			if not busy:
				if _stage_on() and stage.has_method("p213r_begin") and bool(stage.ready_):
					stage.p213r_begin()
					redraw()
				else:
					create_requested.emit()
		"delete":
			open_delete()
		"logout":
			if not busy:
				logout_requested.emit()





var p213_race_pick: = ""

func p213_race_on() -> bool:
	return stage != null and is_instance_valid(stage) and str(stage.get("p213r_state")) != "" and stage.get("p213r_state") != null

func p213_draw_race() -> void :
	var stt: = str(stage.p213r_state)
	letterbox(cs_tex("blackbar_up_europe"), 0.0, _top_h, true)
	letterbox(cs_tex("blackbar_down_europe"), _bot_y, _bot_h, false)
	var ts: = clampf(_top_bar_h * 0.34, 14.0, 26.0)
	var t_pad_l: = UiTheme.side_inset_css(get_viewport(), false, 0.0, _top_h) + 8.0
	gold_title(Vector2(t_pad_l + 10.0, _safe_top + _top_bar_h * 0.46 + ts * 0.36), "CHARACTER SELECT", ts)
	if stt == "pick":
		var rs: = {}
		for r in ["european", "chinese"]:
			var si: Dictionary = stage.p213r_idol_screen(r)
			if si.is_empty():
				continue
			var pp: Vector2 = si.pos / k
			var lab: = "EUROPE" if r == "european" else "CHINA"
			var w: = tw(lab, 16.0, 800) + 28.0
			rs[r] = Rect2(pp.x - w * 0.5, clampf(pp.y - 34.0, _top_h + 6.0, _bot_y - 36.0), w, 30.0)
		if rs.size() == 2 and (rs.european as Rect2).intersects((rs.chinese as Rect2).grow(8.0)):
			var e: Rect2 = rs.european
			var c: Rect2 = rs.chinese
			var mid: = (e.get_center().x + c.get_center().x) * 0.5
			var left_is_eu: = e.get_center().x <= c.get_center().x
			var gap: = 10.0
			if left_is_eu:
				e.position.x = mid - gap * 0.5 - e.size.x
				c.position.x = mid + gap * 0.5
			else:
				c.position.x = mid - gap * 0.5 - c.size.x
				e.position.x = mid + gap * 0.5
			rs.european = e
			rs.chinese = c
		for r in rs:
			var lr: Rect2 = rs[r]
			var lab: = "EUROPE" if r == "european" else "CHINA"
			box(lr, 4.0, Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.55))
			stxt(Vector2(lr.position.x, lr.position.y + 21.0), lab, 16.0, UiTheme.TEXT, 800, HORIZONTAL_ALIGNMENT_CENTER, lr.size.x)
			hit_add(lr.grow(10.0), "race:" + r)
	if stt in ["fly", "pick"] and _rects.has("create"):
		art_button(_rects.create, "race:cancel", "Cancel", "button_europe", stt != "pick", 12.0)
	if stt == "go" or stt == "done":
		_ci.draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, float(stage.p213r_progress()) if stt == "go" else 1.0))
	if stt == "done":
		p213_race_pick = str(stage.p213r_choice)
		stage.p213r_state = ""
		create_requested.emit.call_deferred()

func p213_tap_race(id: String) -> void :
	match id:
		"race:cancel":
			if str(stage.p213r_state) == "pick":
				stage.p213r_cancel()
		"race:european", "race:chinese":
			stage.p213r_choose(id.substr(5))
	redraw()
