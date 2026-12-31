extends "res://scripts/ui/login/login_kit.gd"






























signal create_submitted(body: Dictionary)
signal back_requested
signal logout_requested

const PresetBody: = preload("res://scripts/ui/login/preset_body.gd")
const ICON_DIR: = "res://assets/icons/"

var race: = "chinese"
var gender: = "male"
var preset_i: = 0
var height_step: = 2
var body_step: = 2
var weapon_idx: = 0
var armor_idx: = 2
var topic: = "preset"
var confirming: = false
var has_chars: = true
var yaw: = 18.0
var e_name: LineEdit
var _art: = {}
var _rects: = {}
var _tex: = {}
var _top_h: = 52.0
var _bot_h: = 56.0
var _bot_y: = 300.0
var _safe_top: = 0.0
var _safe_bot: = 0.0
var _top_bar_h: = 52.0
var _bot_bar_h: = 56.0
var _pad_l: = 8.0
var _pad_r: = 8.0
var _left: = Rect2()
var _grid: = Rect2()
var _cell: = 44.0
var _cols: = 5
var _explain: = Rect2()
var _panel: = Rect2()
var _prev_rect: = Rect2()
var _rot: = Rect2()
var _dlg: = Rect2()
var _row_h: = 44.0

func _ready() -> void :
	super._ready()
	e_name = make_edit(16, Txt.t("cc.name_ph"))
	e_name.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	ascii_only(e_name)
	e_name.text_changed.connect( func(_t):
		error_text = ""
		_relayout())
	e_name.text_submitted.connect( func(_t):
		release_now()
		_tap("create"))

func attach_preview(p) -> void :
	preview = p
	if p != null and not p.rendered.is_connected(redraw):
		p.rendered.connect(redraw)


func start(p_has_chars: bool) -> void :
	has_chars = p_has_chars
	error_text = ""
	busy = false
	confirming = false
	e_name.text = ""
	yaw = 18.0
	height_step = 2
	body_step = 2
	if preview != null:
		preview.yaw_deg = yaw
		preview.zoom = false
	pick_race(race)

func pick_race(r: String) -> void :
	race = r if r in ["chinese", "european"] else "chinese"
	if p213_on_race.is_valid():
		p213_on_race.call(race)
	preset_i = 0
	weapon_idx = 0
	armor_idx = 2
	topic = "race"
	error_text = ""
	_relayout()
	_look_changed()

func set_busy(b: bool) -> void :
	busy = b
	redraw()

func set_error(s: String) -> void :

	if s == str(Txt.KEYS.get("bad_style", "")) and not bool(preset().get("shipped", true)):
		s = "This character is not available on the server yet — choose another one."
	error_text = s
	confirming = false
	_relayout()

func presets() -> Array:
	return PresetBody.presets(race, gender)

func preset() -> Dictionary:
	var ps: = presets()
	return ps[clampi(preset_i, 0, ps.size() - 1)] if ps.size() > 0 else {}

func style() -> String:
	return str(preset().get("key", "chinaman_bogy"))

func armors() -> Array:
	return PresetBody.data().get("armors", {}).get(race, [["heavy", "Armor", ""], ["light", "Protector", ""], ["clothes", "Garment", ""]])

func weapons() -> Array:
	return PresetBody.data().get("weapons", {}).get(race, [])

func armor() -> String:
	var a: = armors()
	return str(a[armor_idx % a.size()][0])

func weapon_row() -> Array:
	var ws: = weapons()
	return ws[weapon_idx % ws.size()] if ws.size() > 0 else ["sword", "Sword", true, "", ""]

func weapon() -> String:
	return str(weapon_row()[0])


func equip() -> Dictionary:
	var pre: = "eu_" if race == "european" else ""
	var out: = {}
	for s in PresetBody.data().get("starter_slots", ["chest", "pants", "boots"]):
		out[str(s)] = "%s%s01_%s" % [pre, armor(), s]
	var w: = weapon_row()
	out["weapon"] = str(w[0]) + "01"
	if bool(w[2]):
		out["shield"] = pre + "shield01"
	return out

func body() -> Dictionary:
	return {"name": e_name.text, "style": style(), "armorClass": armor(), "weapon": weapon(), 
		"presetId": int(preset().get("refObjId", 0)), "height": height_step, "body": body_step}

func name_valid() -> bool:
	return Txt.name_ok(e_name.text)

func _look_changed() -> void :
	if preview != null and visible:
		preview.body_scale = PresetBody.scale_steps(height_step, body_step)
		preview.yaw_deg = yaw
		preview.set_look(style(), equip())
	redraw()

func open(_arg = null) -> void :
	super.open(_arg)
	_look_changed()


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
	_pad_l = UiTheme.side_inset_css(vp, false, 0.0, _css.y) + 8.0
	_pad_r = UiTheme.side_inset_css(vp, true, 0.0, _css.y) + 8.0

	var tbh: = clampf(_top_bar_h * 0.78, 36.0, 44.0)
	var ty: = _safe_top + maxf(2.0, (_top_bar_h * 0.92 - tbh) * 0.5)
	_rects["race:european"] = Rect2(_css.x - _pad_r - 108.0, ty, 108.0, tbh)
	_rects["race:chinese"] = Rect2(_css.x - _pad_r - 108.0 - 8.0 - 108.0, ty, 108.0, tbh)

	var bh: = clampf(_bot_bar_h * 0.78, 44.0, 52.0)
	var by: = _bot_y + _bot_bar_h * 0.08 + (_bot_bar_h * 0.92 - bh) * 0.5
	by = minf(by, _css.y - _safe_bot - bh - 2.0)
	_rects["back"] = Rect2(_pad_l, by, 110.0, bh)
	_rects["create"] = Rect2(_css.x - _pad_r - 120.0, by, 120.0, bh)
	var safe_cx: = (_pad_l + _css.x - _pad_r) * 0.5
	var fw: = minf(240.0, maxf(80.0, _css.x - _pad_l - _pad_r - 110.0 - 120.0 - 3.0 * 12.0 - 52.0))
	var fx: = safe_cx - (fw + 52.0) * 0.5 + 52.0
	_rects["name_label"] = Rect2(fx - 52.0, by, 48.0, bh)
	e_name.visible = visible and not confirming
	place_edit(e_name, Rect2(fx, by + (bh - 34.0) * 0.5, fw, 34.0), 13.0)

	var top: = _top_h + 6.0
	var ah: = _bot_y - 6.0 - top
	var lw: = clampf(_css.x * 0.3, 220.0, 300.0)
	var rw: = clampf(_css.x * 0.3, 210.0, 290.0)
	_left = Rect2(_pad_l, top, lw, ah)
	_cols = 5 if lw < 280.0 else 6
	_cell = minf(52.0, floorf((lw - 12.0) / _cols))
	var rows: = int(ceil(13.0 / _cols))
	_grid = Rect2(_pad_l + (lw - _cell * _cols) * 0.5, top + 6.0, _cell * _cols, _cell * rows)
	var ps: = presets()
	for i in ps.size():
		_rects["p:%d" % i] = Rect2(_grid.position.x + (i % _cols) * _cell, _grid.position.y + (i / _cols) * _cell, _cell, _cell)
	_explain = Rect2(_pad_l, _grid.end.y + 8.0, lw, maxf(40.0, _left.end.y - _grid.end.y - 8.0))
	_panel = Rect2(_css.x - _pad_r - rw, top, rw, ah)
	var inner: = _panel.grow(-12.0)
	_row_h = clampf((inner.size.y - 4.0) / 5.0, 36.0, 50.0)
	var ry: = inner.position.y + maxf(0.0, (inner.size.y - _row_h * 5.0) * 0.5)
	for id in ["sex", "height", "body", "weapon", "armor"]:
		_rects["row:" + id] = Rect2(inner.position.x, ry, inner.size.x, _row_h)
		ry += _row_h

	var cx0: = _left.end.x + 8.0
	var cx1: = _panel.position.x - 8.0
	var rotw: = minf(3.0 * 46.0 + 20.0, cx1 - cx0)
	_rot = Rect2((cx0 + cx1) * 0.5 - rotw * 0.5, _bot_y - 6.0 - 52.0, rotw, 52.0)
	var bw3: = (rotw - 20.0) / 3.0
	for j in 3:
		_rects[["rot:l", "rot:zoom", "rot:r"][j]] = Rect2(_rot.position.x + 10.0 + j * bw3, _rot.position.y + 4.0, bw3, 44.0)
	_prev_rect = Rect2(cx0, top, maxf(40.0, cx1 - cx0), maxf(40.0, _rot.position.y - 4.0 - top))
	if preview != null:
		preview.set_render_size(preview_px(_prev_rect))
	var m: = _msg()
	var mw: = maxf(120.0, cx1 - cx0)
	_rects["msg"] = Rect2(cx0, top + 4.0, mw, msg_h(m, mw, 11.0, 3))

	var dw: = minf(320.0, _css.x - 24.0)
	var dh: = 20.0 + 18.0 + 8.0 + 16.0 + 12.0 + 44.0 + 16.0
	_dlg = Rect2(roundf((_css.x - dw) * 0.5), roundf(maxf(6.0, (_css.y - dh) * 0.5)), dw, dh)
	var dbw: = minf(120.0, (dw - 40.0 - 12.0) * 0.5)
	_rects["wc:ok"] = Rect2(_dlg.get_center().x - 6.0 - dbw, _dlg.end.y - 16.0 - 44.0, dbw, 44.0)
	_rects["wc:cancel"] = Rect2(_dlg.get_center().x + 6.0, _dlg.end.y - 16.0 - 44.0, dbw, 44.0)

func _msg() -> String:
	if error_text != "":
		return error_text
	if e_name.text != "" and not name_valid():
		return Txt.t("cc.name_rule")
	return ""


func _eu() -> bool:
	return race == "european"

func _draw_bg() -> void :
	if (p213_bg_node != null and is_instance_valid(p213_bg_node) and bool(p213_bg_node.ready_())) or p213_roc_bg:
		return
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color.BLACK)
	var art_name: = "loading_charactercustom_europe" if _eu() else "loading_charactercustom"
	if not _art.has(art_name):
		_art[art_name] = art_tex(art_name)
	var tex: Texture2D = _art[art_name]
	if tex != null:
		var s: = maxf(_css.x / tex.get_width(), _css.y / tex.get_height())
		var sz: = tex.get_size() * s
		art(tex, Rect2((_css - sz) * 0.5, sz), Color(0.42, 0.42, 0.46))

func _draw_window() -> void :
	var eu: = _eu()

	if not eu:
		var bt: = cs_tex("back_image")
		if bt != null:
			var bh: = _bot_y - _top_h
			var bw: = bt.get_width() * bh / float(bt.get_height())
			art(bt, Rect2(_prev_rect.get_center().x - bw * 0.5, _top_h, bw, bh), Color(1, 1, 1, 0.5))
	draw_preview(_prev_rect)
	var m: = _msg()
	if m != "":
		var mr: Rect2 = _rects.msg
		box(mr.grow_individual(4.0, 3.0, 4.0, 3.0), 4.0, Color(0, 0, 0, 0.55))
		msg(mr.position - Vector2(0, 3), mr.size.x, m, Color(1.0, 0.62, 0.6) if error_text != "" else UiTheme.TEXT_DIM, 11.0, 3)
	_draw_rotate()
	_draw_presets()
	_draw_explain()
	_draw_panel()

	letterbox(cs_tex("redbar_up_europe" if eu else "redbar_up"), 0.0, _top_h, true)
	letterbox(cs_tex("redbar_down_europe" if eu else "redbar_down"), _bot_y, _bot_h, false)
	var ts: = clampf(_top_bar_h * 0.34, 14.0, 26.0)
	gold_title(Vector2(_pad_l + 10.0, _safe_top + _top_bar_h * 0.46 + ts * 0.36), fit("CREATE NEW CHARACTER", ts, 800, (_rects["race:chinese"] as Rect2).position.x - _pad_l - 24.0), ts)
	var btn: = "button_europe" if eu else "button"
	for r in ["chinese", "european"]:
		_toggle_btn(_rects["race:" + r], "race:" + r, "Chinese" if r == "chinese" else "European", btn, race == r)
	art_button(_rects.back, "back", "Back" if has_chars else Txt.t("cs.logout"), btn, busy, 12.5)
	var nl: Rect2 = _rects.name_label
	stxt(Vector2(nl.position.x, UiTheme.baseline(nl.position.y, nl.size.y, 12.0)), "Name", 12.0, GOLD, 700, HORIZONTAL_ALIGNMENT_RIGHT, nl.size.x - 4.0)
	art_button(_rects.create, "create", "Create", btn, busy or not name_valid(), 13.5)
	if confirming:
		_draw_confirm()

func _toggle_btn(r: Rect2, id: String, label: String, base: String, on: bool) -> void :
	var down: = _down == id and not busy
	nine(cs_tex(base + "_press") if on or down else cs_tex(base), r, 7.0, 5.0)
	stxt(Vector2(r.position.x + 4.0, UiTheme.baseline(r.position.y, r.size.y, 12.5)), label, 12.5, BTN_TEXT if on else Color(BTN_TEXT, 0.7), 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)
	hit_add(r, ("x:" + id) if busy else id)


func _draw_rotate() -> void :
	nine(cs_tex("rotate_window"), _rot, 10.0, 8.0)
	var zoomed: bool = preview != null and bool(preview.zoom)
	var ids: = ["rot:l", "rot:zoom", "rot:r"]
	var arts: = ["rotate_left", "zoomout" if zoomed else "zoomin", "rotate_right"]
	for j in 3:
		var r: Rect2 = _rects[ids[j]]
		var t: = cs_tex(arts[j])
		art_pic(r, ids[j], arts[j], pic_in(t, r, minf(36.0, r.size.y - 6.0)), busy)

func _ptex(icon: String) -> Texture2D:
	if not _tex.has(icon):
		var p: = ICON_DIR + icon + ".png"
		_tex[icon] = load(p) if ResourceLoader.exists(p) else null
	return _tex[icon]


func _draw_presets() -> void :
	nine(cs_tex("explain_window_02"), _grid.grow(6.0), 10.0, 8.0)
	var ps: = presets()
	for i in ps.size():
		var id: = "p:%d" % i
		var r: Rect2 = (_rects[id] as Rect2).grow(-2.0)
		var on: = i == preset_i
		var t: = _ptex(str(ps[i].get("icon", "")))
		if t != null:
			art(t, r, Color(1, 1, 1) if on or _down == id else Color(0.72, 0.72, 0.74))
		box(r, 1.0, Color(0, 0, 0, 0), GOLD if on else Color(GOLD_DIM, 0.55), 1.4 if on else 0.6)
		if on:
			box(r.grow(1.5), 1.0, Color(0, 0, 0, 0), Color(GOLD, 0.45), 0.8)
		hit_add(_rects[id], id if not busy else "x:" + id)

func _draw_explain() -> void :
	nine(cs_tex("explain_window_02"), _explain, 10.0, 8.0)
	var x: = _explain.position.x + 10.0
	var w: = _explain.size.x - 20.0
	var y: = _explain.position.y + 8.0
	var head: = ""
	var sub: = ""
	var body_t: = ""
	var tx: Dictionary = PresetBody.data().get("texts", {})
	match topic:
		"race":
			head = "Chinese" if race == "chinese" else "European"
			body_t = str(tx.get("race_" + race, ""))
		"height":
			head = "Height"
			body_t = str(tx.get("height", ""))
		"body":
			head = "Body"
			body_t = str(tx.get("body", ""))
		"weapon":
			var wr: = weapon_row()
			head = str(wr[1])
			body_t = str(wr[3]) if str(wr[3]) != "" else str(tx.get("weapon", ""))
		"armor":
			var ar: Array = armors()[armor_idx % armors().size()]
			head = str(ar[1])
			body_t = str(ar[2]) if ar.size() > 2 else str(tx.get("armor", ""))
		_:
			var p: = preset()
			head = str(p.get("name", ""))
			sub = str(p.get("kind", ""))
			body_t = str(p.get("story", ""))
	gold_title(Vector2(x, y + 12.0), fit(head, 13.0, 800, w), 13.0)
	y += 16.0
	if sub != "":
		txt(Vector2(x, y + 10.0), fit(sub, 10.0, 400, w), 10.0, GOLD_DIM)
		y += 14.0
	var fs: = 10.0
	var max_l: = int(floor((_explain.end.y - 6.0 - y) / (fs + 3.0)))
	if max_l <= 0:
		return
	for ln in wrap_para(body_t, fs, 400, w, max_l):
		txt(Vector2(x, y + fs + 1.0), ln, fs, UiTheme.TEXT_DIM)
		y += fs + 3.0


func _draw_panel() -> void :
	var eu: = _eu()
	nine(cs_tex("customize_window_europe" if eu else "customize_window"), _panel, 34.0, 20.0, Color.WHITE, 
		Color(0, 0, 0, 0.88) if eu else Color(0, 0, 0, 0.62))
	var lab_w: = 58.0
	for id in ["sex", "height", "body", "weapon", "armor"]:
		var r: Rect2 = _rects["row:" + id]
		var label: String = {"sex": "Sex", "height": "Height", "body": "Body", "weapon": "Arms", "armor": "Armor"}[id]
		stxt(Vector2(r.position.x + 2.0, UiTheme.baseline(r.position.y, r.size.y, 11.0)), label, 11.0, GOLD, 700)
		var c: = Rect2(r.position.x + lab_w, r.position.y, r.size.x - lab_w, r.size.y)
		match id:
			"sex":
				_draw_sex(c)
			"height", "body":
				_draw_steps(c, id, height_step if id == "height" else body_step)
			"weapon":
				var wr: = weapon_row()
				_draw_chooser(c, id, str(wr[1]), "sro_item_%s01" % str(wr[0]))
			"armor":
				var ar: Array = armors()[armor_idx % armors().size()]
				_draw_chooser(c, id, str(ar[1]), "")

func _draw_sex(c: Rect2) -> void :
	var w: = (c.size.x - 6.0) * 0.5
	for j in 2:
		var g: = "male" if j == 0 else "female"
		var id: = "gender:" + g
		var hr: = Rect2(c.position.x + j * (w + 6.0), c.position.y, w, c.size.y)
		var base: = ("man" if j == 0 else "woman") + ("_on" if gender == g else "_off")
		var t: = cs_tex(base)
		var ph: = minf(34.0, c.size.y - 8.0)
		var pr: = pic_in(t, hr, ph)
		if pr.size.x > hr.size.x:
			pr = Rect2(hr.position.x, pr.position.y, hr.size.x, pr.size.y)
		art_pic(hr, id, base, pr, busy)
		var gem: = pr.size.x * 0.2
		var lx: = pr.position.x + (gem if j == 0 else 0.0)
		stxt(Vector2(lx, UiTheme.baseline(pr.position.y, pr.size.y, 11.0)), "Male" if j == 0 else "Female", 11.0, 
			BTN_TEXT if gender == g else Color(BTN_TEXT, 0.6), 700, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x - gem)

func _arrows(c: Rect2, id: String) -> Rect2:
	var aw: = minf(40.0, c.size.x * 0.22)
	var lr: = Rect2(c.position.x, c.position.y, aw, c.size.y)
	var rr: = Rect2(c.end.x - aw, c.position.y, aw, c.size.y)
	var asz: = minf(26.0, c.size.y - 10.0)
	art_pic(lr, id + ":prev", "arrow_left", pic_in(cs_tex("arrow_left"), lr, asz), busy)
	art_pic(rr, id + ":next", "arrow_right", pic_in(cs_tex("arrow_right"), rr, asz), busy)
	return Rect2(lr.end.x + 2.0, c.position.y, rr.position.x - lr.end.x - 4.0, c.size.y)


func _draw_steps(c: Rect2, id: String, step: int) -> void :
	var t: = _arrows(c, id)
	var cy: = t.get_center().y
	var x0: = t.position.x + 8.0
	var x1: = t.end.x - 8.0
	box(Rect2(x0, cy - 1.5, x1 - x0, 3.0), 1.5, Color(0, 0, 0, 0.6), GOLD_DIM, 0.6)
	var sw: = (x1 - x0) / 4.0
	for s in 5:
		var sx: = x0 + s * sw
		box(Rect2(sx - 2.5, cy - 4.0, 5.0, 8.0), 1.0, GOLD if s <= step else Color(0.2, 0.17, 0.1), Color(0, 0, 0, 0.8), 0.5)
		hit_add(Rect2(sx - sw * 0.5, t.position.y, sw, t.size.y), ("x:" if busy else "") + "%s:%d" % [id, s])
	var th: = cs_tex("slider")
	var tr: = pic_in(th, Rect2(x0 + step * sw - 10.0, t.position.y, 20.0, t.size.y), minf(24.0, t.size.y - 12.0))
	art(th, tr)


func _draw_chooser(c: Rect2, id: String, label: String, icon: String) -> void :
	var t: = _arrows(c, id)
	var x: = t.position.x
	var w: = t.size.x
	var it: = _ptex(icon) if icon != "" else null
	if it != null:
		var isz: = minf(26.0, t.size.y - 12.0)
		var ir: = Rect2(x + 2.0, t.get_center().y - isz * 0.5, isz, isz)
		art(it, ir)
		box(ir, 1.0, Color(0, 0, 0, 0), Color(GOLD_DIM, 0.7), 0.6)
		x += isz + 6.0
		w -= isz + 6.0
	stxt(Vector2(x, UiTheme.baseline(t.position.y, t.size.y, 11.0)), fit(label, 11.0, 700, w), 11.0, BTN_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, w)
	hit_add(t, ("x:" if busy else "") + id + ":next")


func _draw_confirm() -> void :
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.016, 0.024, 0.04, 0.6))
	nine(cs_tex("warning_create"), _dlg, 12.0, 10.0)
	var x: = _dlg.position.x + 20.0
	var w: = _dlg.size.x - 40.0
	gold_title(Vector2(x, _dlg.position.y + 20.0 + 14.0), fit(e_name.text, 15.0, 800, w), 15.0, w, HORIZONTAL_ALIGNMENT_CENTER)
	txt(Vector2(x, _dlg.position.y + 20.0 + 18.0 + 8.0 + 12.0), fit(str(PresetBody.data().get("texts", {}).get("confirm", "Do you want to create a new character?")), 11.5, 400, w), 11.5, UiTheme.TEXT, 400, HORIZONTAL_ALIGNMENT_CENTER, w)
	hit_add(Rect2(Vector2( - _win.position / k), _css), "shield")
	hit_add(_dlg, "dlg")
	art_button(_rects["wc:ok"], "wc:ok", "Create", "warning_button", busy, 12.0)
	art_button(_rects["wc:cancel"], "wc:cancel", Txt.t("cs.delete_cancel"), "warning_button", busy, 12.0)


func _step(id: String, d: int) -> void :
	match id:
		"height":
			height_step = clampi(height_step + d, 0, 4)
		"body":
			body_step = clampi(body_step + d, 0, 4)
	topic = id
	if preview != null:
		preview.set_body_scale(PresetBody.scale_steps(height_step, body_step))
	redraw()

func _tap(id: String) -> void :
	if busy:
		return
	if confirming:
		match id:
			"wc:ok":
				confirming = false
				_relayout()
				if name_valid():
					error_text = ""
					create_submitted.emit(body())
			"wc:cancel":
				confirming = false
				_relayout()
		return
	if id.begins_with("p:"):
		var i: = int(id.substr(2))
		if i != preset_i:
			preset_i = i
			_look_changed()
		topic = "preset"
		error_text = ""
		redraw()
		return
	if id.begins_with("race:"):
		var r: = id.substr(5)
		if r != race:
			pick_race(r)
		else:
			topic = "race"
			redraw()
		return
	if id.begins_with("gender:"):
		var g: = id.substr(7)
		if g != gender:
			gender = g
			preset_i = 0
			topic = "preset"
			error_text = ""
			_relayout()
			_look_changed()
		return
	for sid in ["height", "body"]:
		if id.begins_with(sid + ":"):
			var a: = id.substr(sid.length() + 1)
			if a == "prev" or a == "next":
				_step(sid, 1 if a == "next" else -1)
			else:
				_step(sid, int(a) - (height_step if sid == "height" else body_step))
			return
	match id:
		"weapon:prev", "weapon:next":
			var n: = weapons().size()
			weapon_idx = (weapon_idx + (1 if id.ends_with("next") else -1) + n) % n
			topic = "weapon"
			_look_changed()
		"armor:prev", "armor:next":
			var n2: = armors().size()
			armor_idx = (armor_idx + (1 if id.ends_with("next") else -1) + n2) % n2
			topic = "armor"
			_look_changed()
		"rot:l", "rot:r":
			yaw = fposmod(yaw + (-30.0 if id == "rot:l" else 30.0) + 180.0, 360.0) - 180.0
			if preview != null:
				preview.set_yaw(yaw)
		"rot:zoom":
			if preview != null:
				preview.set_zoom( not bool(preview.zoom))
			redraw()
		"back":
			if has_chars:
				back_requested.emit()
			else:
				logout_requested.emit()
		"create":
			if name_valid():
				error_text = ""
				confirming = true
				_relayout()


var p213_bg_node: Node = null
var p213_roc_bg: = false
var p213_on_race: Callable = Callable()
