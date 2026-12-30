extends Control


















const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const Data: = preload("res://scripts/ui/skills_data.gd")
const W: = 364.0
const H: = 333.0
const TAB_Y: = -23.0
const BOARD: = Rect2(6, 29, 351, 270)
const LIST: = Rect2(10, 70, 342, 225)
const ROW_H: = 60.0
const LONG_MS: = 480.0
const MOVE_PX: = 10.0
const TXT: = Color(0.96, 0.96, 0.97)
const DIM: = Color(0.62, 0.63, 0.66)
const BLUE: = Color8(151, 224, 255)
const GROUP_DIR: = "res://assets/ui/hd/hd/icons/skillgroup/"

var host = null
var s: = 1.0
var o: = Vector2.ZERO
var cat: = 0
var mid: = ""
var scroll: = 0.0
var tip: = ""
var _data: = {}
var _hits: Array = []
var _down: = {}
var _vel: = 0.0
var _tex: = {}

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_window_orig.json")) if FileAccess.file_exists("res://data/skill_window_orig.json") else null
	_data = j if j is Dictionary else {"tabs": {}, "masteries": []}


func me() -> Dictionary:
	return host.me if host != null else {}

func race() -> String:
	return "european" if str(me().get("race", "")) == "european" else "chinese"

func cats() -> Array:
	return (_data.get("tabs", {}) as Dictionary).get(race(), [])

func masteries_of(c: int) -> Array:
	var out: Array = []
	var cs: = cats()
	if c < 0 or c >= cs.size():
		return out
	for m in _data.get("masteries", []):
		if str(m.race) == race() and str(m.tab) == str(cs[c]):
			out.append(m)
	return out

func mrow(id: String) -> Dictionary:
	for m in _data.get("masteries", []):
		if str(m.id) == id:
			return m
	return {}


func select_mastery(id: String) -> void :
	var m: = mrow(id)
	if not m.is_empty() and str(m.race) != race():
		m = {}
	if m.is_empty():
		var ms: = masteries_of(0)
		if ms.is_empty():
			return
		m = ms[0]
	mid = str(m.id)
	if host != null:
		host.sel_m = mid
	var cs: = cats()
	cat = maxi(0, cs.find(str(m.tab)))
	scroll = 0.0
	tip = ""
	queue_redraw()

func _cell(gid: String) -> Dictionary:
	for c in Data.cells(mid):
		if str(c.g) == gid:
			return c
	return {}


func cell_vm(gid: String) -> Dictionary:
	var c: = _cell(gid)
	if c.is_empty():
		return {"state": "none", "ok": false, "level": 0, "max": 0, "cell": {}}
	var z: = Data.zxt(c, me())
	var lv: = int(z.level)
	if z.next == null:
		return {"state": "max", "ok": false, "level": lv, "max": int(z.max), "cell": c}
	var chk: = Data.learn_check(z.next, mid, me())
	return {"state": "up" if lv > 0 else "add", "ok": bool(chk.ok), "code": str(chk.get("code", "")), "level": lv, "max": int(z.max), 
		"cell": c, "next": z.next}

func total_mastery() -> int:
	return Data.mastery_sum(me())


func _t(key: String) -> Texture2D:
	return OSkin.tex(key)

func _icon(name: String) -> Texture2D:
	if host != null and host.has_method("_icon"):
		return host._icon(name)
	return null

func _gicon(path: String) -> Texture2D:
	if not _tex.has(path):
		var p: = GROUP_DIR + path + "@2x.png"
		_tex[path] = load(p) if ResourceLoader.exists(p) else null
	return _tex[path]

func _micon(path: String) -> Texture2D:
	var k: = "m|" + path
	if not _tex.has(k):
		var p: = "res://assets/ui/hd/hd/icons/skillmastery/%s@2x.png" % path
		_tex[k] = load(p) if ResourceLoader.exists(p) else null
	return _tex[k]


func relayout() -> void :
	var vs: = get_viewport_rect().size
	var kk: = UiTheme.k(get_viewport())
	exw = 0.0
	var css: = vs / kk
	var sc: float = OrigWin.scale_for(css)
	var fr: Rect2 = p282_win.rect(css)
	p282_frame = Rect2(fr.position * kk, fr.size * kk)
	s = sc * kk
	o = p282_frame.position + Vector2(13.0, 63.0) * s
	if host != null and host.has_method("p83_place_bar"):
		var p357_top: = p282_frame.position.y + 34.0 * s
		if vs.x - p282_frame.end.x - 14.0 * kk >= 220.0 * s or host.p83_sb == null:
			host.p83_place_bar(s, p282_frame.end.x + 8.0 * kk, p357_top, H)
		else:
			host.p83_sb.p357_place_left(s, p282_frame.position.x - 8.0 * kk, p357_top, H)
	queue_redraw()

func R(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(o + Vector2(x, y) * s, Vector2(w, h) * s)

func _list_h() -> float:
	return mrow(mid).get("groups", []).size() * ROW_H * LS

func _max_scroll() -> float:
	return maxf(0.0, _list_h() - LIST.size.y)

func _has_point(p: Vector2) -> bool:
	return p282_frame.has_point(p) or not _down.is_empty() or (host != null and not (host._drag as Dictionary).is_empty()) or p282_win.dragging()\
	or _bar_touch or (p85_bar() and host.p83_sb.area().has_point(p))


func _draw() -> void :
	_hits.clear()
	if mid == "":
		return

	var kk: = UiTheme.k(get_viewport())
	draw_set_transform(p282_frame.position)
	p282_win.draw_chrome(self, kk, s / kk, "Skill", "close" if str(_down.get("id", "")) == "close" else "")
	draw_set_transform(Vector2.ZERO)
	var p409_t: Rect2 = p282_win.p409_tap(s / kk)
	_hits.append([Rect2(p282_frame.position + Vector2(388.0 - 37.0, 12.0) * s, Vector2(36.0, 36.0) * s).merge(Rect2(p282_frame.position + p409_t.position * kk, p409_t.size * kk)), "close", null])

	var cs: = cats()
	for i in cs.size():
		var r: = R(4 + i * 62, -23, 60, 24)
		var t: = _t("common/com_tab_on" if i == cat else "common/com_tab_off")
		if t != null:
			draw_texture_rect(t, r, false)
		_txt(r, str(cs[i]), 11.0, TXT if i == cat else DIM)
		_hits.append([r, "cat", i])

	if not _pcx():
		var p357_r: = R(W - 96, -23, 92, 22)
		var p357_on: bool = host != null and host.has_method("p83_bar_open") and host.p83_bar_open()
		OSkin.button(self, p357_r, "Skill Bar" if not p357_on else "Skill Bar  ✓", "press" if str(_down.get("id", "")) == "bar" else "", 11.0 * s * 0.92)
		_hits.append([p357_r, "bar", null])

	OSkin.frame9(self, R(0, 0, W, H), "frame/equip_window_", s)
	OSkin.tile(self, R(27, 12, 319, 17), _t("common/com_bg_tile_d"), s)

	var ms: = masteries_of(cat)
	for j in ms.size():
		var r: = R(12 + j * 68, 4, 68, 28)
		var on: = str(ms[j].id) == mid
		var t: = _t("skill/skl_mastery_tab_on" if on else "skill/skl_mastery_tab_off")
		if t != null:
			draw_texture_rect(t, r, false)
		_txt(Rect2(r.position + Vector2(0, 5) * s, r.size - Vector2(0, 5) * s), str(ms[j].name), 11.0, TXT)
		_hits.append([r, "mastery", str(ms[j].id)])

	OSkin.frame9(self, R(BOARD.position.x, BOARD.position.y, BOARD.size.x, BOARD.size.y), "frame/int_window_", s, "", Color(0.02, 0.02, 0.025, 0.9))
	_draw_subject()
	_draw_list()

	var fb: = _t("skill/skl_wnd_box")
	if fb != null:
		draw_texture_rect(fb, R(0, 299, 364, 34), false)
	_txt_l(R(14, 307, 70, 16), "Skill point", 11.0, TXT)
	_txt_l(R(86, 307, 90, 16), Data.num(int(me().get("sp", 0))), 11.0, TXT)
	_txt_l(R(183, 307, 114, 16), "Total mastery level", 11.0, TXT)
	_txt_r(R(293, 307, 48, 16), str(total_mastery()), 11.0, BLUE)
	if tip != "":
		_draw_tip()
	if _pcx() and _pc_tip != "":
		_pc_draw_tip()

func _draw_subject() -> void :
	var b: = BOARD.position
	var st: = _t("skill/skl_mastery_subject")
	if st != null:
		if not OSkin.nine(self, R(b.x, b.y, 352 + exw, 44), st, Rect2(45, 4, 75, 4), s):
			draw_texture_rect(st, R(b.x, b.y, 352 + exw, 44), false)
	var m: = mrow(mid)
	var ic: = _micon(str(m.get("icon", "")))
	if ic != null:
		draw_texture_rect(ic, R(b.x + 7, b.y + 7, 32, 32), false)
	_txt_l(R(b.x + 48, b.y + 12, 175, 24), str(m.get("name", "")), 13.0, TXT)
	var lv: = int((me().get("levels", {}) as Dictionary).get(mid, 0))
	var y: = Data.raise_check(mid, me())
	var can: = bool(y.ok)
	var down: = str(_down.get("id", "")) == "raise"
	var ut: = _t("skill/skl_mastery_levelup_press" if down and can else "skill/skl_mastery_levelup")
	if ut != null:
		draw_texture_rect(ut, R(b.x + 219 + exw, b.y + 13, 64, 20), false, Color(1, 1, 1) if can else Color(0.45, 0.45, 0.45))
	_txt(R(b.x + 219 + exw, b.y + 13, 64, 20), "LEVEL UP", 9.5, TXT if can else DIM)
	_hits.append([R(b.x + 215 + exw, b.y + 9, 72, 28), "raise", null])
	_txt(R(b.x + 292 + exw, b.y + 12, 48, 20), "Lv %d" % lv, 10.0, TXT)

func _draw_list() -> void :
	var clip: = R(LIST.position.x, LIST.position.y, LIST.size.x + exw, LIST.size.y)
	var groups: Array = mrow(mid).get("groups", [])
	var bar: = _t("skill/skl_mastery_bar")
	var nothing: = _t("skill/skl_mastery_nothing")
	var rh: = ROW_H * LS
	for gi in groups.size():
		var y0: = LIST.position.y + gi * rh - scroll
		if y0 + rh < LIST.position.y or y0 > LIST.end.y:
			continue
		var g: Dictionary = groups[gi]
		_clip_tex(bar, R(LIST.position.x, y0, 328 * LS, 60 * LS), clip)
		_clip_tex(_gicon(str(g.icon)), R(LIST.position.x + 7 * LS, y0 + 8 * LS, 20 * LS, 20 * LS), clip)
		var cols: Dictionary = g.get("cols", {})
		for col in 8:
			var cx: = LIST.position.x + (37 + col * 36) * LS
			var e = cols.get(str(col))
			if not (e is Dictionary):
				_clip_tex(nothing, R(cx, y0 + 3 * LS, 32 * LS, 32 * LS), clip)
				continue
			_draw_cell(str(e.g), bool(e.ours), cx, y0 + 3 * LS, clip)

func _draw_cell(gid: String, ours: bool, x: float, y: float, clip: Rect2) -> void :
	var vm: = cell_vm(gid) if ours else {"state": "none", "level": 0}
	var c: Dictionary = vm.get("cell", {})
	var icon: = _icon(str(c.get("i", "sro_" + gid)))
	var lv: = int(vm.level)
	var mod: = Color(1, 1, 1) if lv > 0 else (Color(0.55, 0.55, 0.55) if ours else Color(0.3, 0.3, 0.3))
	var ir: = R(x, y, 32 * LS, 32 * LS)
	if icon == null:
		_clip_tex(_t("skill/skl_mastery_nothing"), ir, clip)
		return
	_clip_tex(icon, ir, clip, mod)
	if ours and ir.intersects(clip):
		_hits.append([ir.intersection(clip), "cell", gid])
	if lv > 0:
		_clip_tex(_t("skill/skl_level_tab"), R(x + 19 * LS, y + 17 * LS, 16 * LS, 16 * LS), clip)
		var ds: = str(lv)
		if ds.length() == 1:
			_clip_tex(_t("skill/skl_lv_number_" + ds), R(x + 26 * LS, y + 24 * LS, 8 * LS, 8 * LS), clip)
		else:
			_clip_tex(_t("skill/skl_lv_number_" + ds.substr(0, 1)), R(x + 24 * LS, y + 24 * LS, 8 * LS, 8 * LS), clip)
			_clip_tex(_t("skill/skl_lv_number_" + ds.substr(1, 1)), R(x + 29 * LS, y + 24 * LS, 8 * LS, 8 * LS), clip)
	var br: = R(x, y + 32 * LS, 32 * LS, 20 * LS)
	match str(vm.state):
		"max":
			_clip_tex(_t("skill/skl_level_max"), br, clip)
			_btn_txt(br, clip, "MAX", TXT)
		"add", "up":
			var down: = str(_down.get("id", "")) == "learn" and str(_down.get("arg", "")) == gid
			var pend: = host != null and float(host._learn_pending.get(str(vm.next.id), 0.0)) > Time.get_ticks_msec()
			var ok: = bool(vm.ok) and not pend
			var nm: = "skl_button_" + str(vm.state) + ("_press" if down and ok else "")
			_clip_tex(_t("skill/" + nm), br, clip, Color(1, 1, 1) if ok else Color(0.45, 0.45, 0.45))
			_btn_txt(br, clip, "ADD" if str(vm.state) == "add" else "UP", TXT if ok else DIM)
			if br.intersects(clip):
				_hits.append([br.intersection(clip), "learn", gid])

func _draw_tip() -> void :
	var vm: = cell_vm(tip)
	var c: Dictionary = vm.get("cell", {})
	if c.is_empty():
		return
	var lines: Array = []
	var cur = null
	for e in c.get("lv", []):
		if int(e.l) == int(vm.level):
			cur = e
	var src = cur if cur != null else vm.get("next")
	lines.append(["%s%s" % [str(c.get("n", tip)), (" Lv %d" % int(vm.level)) if int(vm.level) > 0 else ""], TXT, 12.0])
	if src is Dictionary:
		if str(src.get("kl", "")) != "":
			lines.append([str(src.kl) + ("   MP %d" % int(src.mp) if src.get("mp") != null else ""), DIM, 10.5])
		for ef in p212_hit_lines(src.get("eff", [])):
			lines.append([str(ef), TXT, 10.5])
		if str(src.get("wl", "")) != "":
			lines.append([str(src.wl), DIM, 10.5])
	var nx = vm.get("next")
	if nx is Dictionary:
		lines.append([str(nx.get("rq", "")), BLUE if bool(vm.ok) else Color(1.0, 0.55, 0.5), 10.5])
	elif str(vm.state) == "max":
		lines.append(["Max level", DIM, 10.5])
	var p212_o: = p212_orig_tip(tip, vm)
	if not p212_o.is_empty():
		lines = p212_o
	var kk: = UiTheme.k(get_viewport())
	if _pc_tip_lines_only:
		_pc_lines = lines
		return
	if _pc_card_at.x >= 0.0:
		kk *= float(load("res://scripts/ui/orig_win.gd").get("pcx_scale"))
	var w: = 0.0
	for l in lines:
		w = maxf(w, UiTheme.text_w(str(l[0]), float(l[2]) * kk, 600))
	w = minf(w + 20.0 * kk, R(0, 0, ww(), 0).size.x * 0.9)
	var h: = 12.0 * kk
	for l in lines:
		h += float(l[2]) * kk * 1.45
	var r: = Rect2(o + Vector2((ww() * s - w) * 0.5, BOARD.position.y * s + 48.0 * s), Vector2(w, h))
	if _pc_card_at.x >= 0.0:
		r.position = _pc_card_pos(r.size)
	var ci: CanvasItem = _pc_ci if _pc_ci != null else self
	OSkin.frame9(ci, r, "frame/msgbox_window_", 0.5 * s, "", OSkin.TIP_FILL)
	var y: = r.position.y + 6.0 * kk
	for l in lines:
		var fs: = float(l[2]) * kk
		UiTheme.text(ci, Vector2(r.position.x + 10.0 * kk, y + fs), str(l[0]), fs, l[1], 600, HORIZONTAL_ALIGNMENT_LEFT, w - 20.0 * kk)
		y += fs * 1.45
	if _pc_card_at.x < 0.0:
		_hits.push_front([r, "tip", null])



func _btn_txt(br: Rect2, clip: Rect2, t: String, col: Color) -> void :
	if clip.encloses(br):
		_txt(br, t, 9.0 * LS, col)

func _clip_tex(t: Texture2D, r: Rect2, clip: Rect2, mod: = Color(1, 1, 1)) -> void :
	if t == null or not r.intersects(clip):
		return
	var v: = r.intersection(clip)
	if v.size == r.size:
		draw_texture_rect(t, r, false, mod)
		return
	var ts: = t.get_size()
	var src: = Rect2((v.position - r.position) / r.size * ts, v.size / r.size * ts)
	draw_texture_rect_region(t, v, src, mod)

func _txt(r: Rect2, t: String, size: float, col: Color) -> void :
	var fs: = size * s * 0.92
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), t, fs, col, 600, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)

func _txt_l(r: Rect2, t: String, size: float, col: Color) -> void :
	var fs: = size * s * 0.92
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), t, fs, col, 600, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, true)

func _txt_r(r: Rect2, t: String, size: float, col: Color) -> void :
	var fs: = size * s * 0.92
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), t, fs, col, 600, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, true)


func _hit(p: Vector2) -> Array:
	for h in _hits:
		if (h[0] as Rect2).has_point(p):
			return h
	return []

func _gui_input(ev: InputEvent) -> void :
	var pos: = Vector2.ZERO
	var pressed: = false
	var released: = false
	var moved: = false
	if ev is InputEventScreenTouch:
		if ev.index != 0:
			return
		pos = ev.position
		pressed = ev.pressed
		released = not ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position
		pressed = ev.pressed
		released = not ev.pressed
	elif ev is InputEventMouseButton and ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		scroll = clampf(scroll + (-30.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 30.0), 0.0, _max_scroll())
		accept_event()
		queue_redraw()
		return
	elif ev is InputEventScreenDrag and ev.index == 0:
		pos = ev.position
		moved = true
	elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		pos = ev.position
		moved = true
	elif ev is InputEventMouseMotion and _pcx():
		_pc_motion(ev.position)
		return
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT and _pcx():
		_pc_right(ev.position)
		accept_event()
		return
	else:
		return
	accept_event()
	if _pcx() and ev is InputEventMouseButton and host != null and not (host._drag as Dictionary).is_empty():
		return
	if host != null and not (host._drag as Dictionary).is_empty():
		if moved:
			host._drag_move(pos)
		elif released:
			host._drop()
			modulate.a = 1.0
			set_process(false)
		return
	if pressed and p282_title_press(pos):
		return
	if p282_win.dragging():
		if moved:
			var kk: = UiTheme.k(get_viewport())
			if p282_win.drag_move(pos, kk, get_viewport_rect().size / kk):
				relayout()
		elif released:
			p282_win.drag_end()
		return
	if pressed and host != null and host.has_method("p83_bar_press") and not p282_frame.has_point(pos) and host.p83_bar_press(pos):
		_bar_touch = true
		return
	if _bar_touch:
		if released:
			_bar_touch = false
			host.p83_bar_release(pos)
		elif moved and host.has_method("p85_bar_move"):
			host.p85_bar_move(pos)
		return
	if pressed:
		var h: = _hit(pos)
		_vel = 0.0
		_down = {"id": str(h[1]) if not h.is_empty() else "", "arg": h[2] if not h.is_empty() else null, "pos": pos, 
			"at": Time.get_ticks_msec(), "moved": false, "scroll0": scroll, "last": pos, "lt": Time.get_ticks_msec()}
		set_process(true)
		queue_redraw()
		return
	if moved and bool(_down.get("armed", false)):
		if (pos - Vector2(_down.pos)).length() > MOVE_PX * UiTheme.k(get_viewport()) and not bool(_down.pas) and host != null:
			var gd: = str(_down.arg)
			var ic: = str(_down.icon)
			_down = {}
			tip = ""
			host._start_drag(gd, ic, pos)
		return
	if released and bool(_down.get("armed", false)):
		_down = {}
		set_process(false)
		queue_redraw()
		return
	if moved and not _down.is_empty():
		if _pcx() and str(_down.id) == "cell" and (pos - Vector2(_down.pos)).length() > MOVE_PX * UiTheme.k(get_viewport()) * 0.5:
			var pg: = str(_down.arg)
			_down = {}
			if _pc_pick(pg, pos):
				return
		if (pos - Vector2(_down.pos)).length() > MOVE_PX * UiTheme.k(get_viewport()):
			_down.moved = true
		if _down.moved and R(LIST.position.x, LIST.position.y, LIST.size.x + exw, LIST.size.y).has_point(Vector2(_down.pos)):
			var dt: = maxf(1.0, Time.get_ticks_msec() - float(_down.lt))
			_vel = - (pos.y - Vector2(_down.last).y) / s / dt * 1000.0
			_down.last = pos
			_down.lt = Time.get_ticks_msec()
			scroll = clampf(float(_down.scroll0) - (pos.y - Vector2(_down.pos).y) / s, 0.0, _max_scroll())
			queue_redraw()
		return
	if released and not _down.is_empty():
		var d: = _down
		_down = {}
		queue_redraw()
		if d.moved:
			return
		var h: = _hit(pos)
		if h.is_empty() or str(h[1]) != str(d.id):
			if str(d.id) != "tip" and tip != "" and h.is_empty():
				tip = ""
			return
		if _pcx() and str(h[1]) == "cell" and _pc_pick(str(h[2]), pos):
			return
		_act(str(h[1]), h[2])

func _process(dt: float) -> void :
	if not _down.is_empty() and not bool(_down.moved) and str(_down.id) == "cell" and Time.get_ticks_msec() - float(_down.at) >= LONG_MS:
		var gid: = str(_down.arg)
		var vm: = cell_vm(gid)
		var c: Dictionary = vm.get("cell", {})
		_down = {}
		if P102_NO_DRAG:
			tip = gid
			queue_redraw()
			return
		if p85_bar() and int(vm.level) > 0:
			tip = gid
			_down = {"id": "armed", "arg": gid, "pos": get_viewport().get_mouse_position(), "at": Time.get_ticks_msec(), "moved": false, "armed": true, 
				"icon": str(c.get("i", "")), "pas": bool(c.get("pas", false))}
			queue_redraw()
			return
		if int(vm.level) > 0 and not bool(c.get("pas", false)) and host != null:
			tip = ""
			if not (host.has_method("p83_bar_open") and host.p83_bar_open()):
				modulate.a = 0.12
			host._start_drag(gid, str(c.get("i", "")), get_viewport().get_mouse_position())
		queue_redraw()
		return
	if _down.is_empty():
		if absf(_vel) > 20.0:
			scroll = clampf(scroll + _vel * dt, 0.0, _max_scroll())
			_vel *= exp(-4.0 * dt)
			if scroll <= 0.0 or scroll >= _max_scroll():
				_vel = 0.0
			queue_redraw()
		elif host == null or (host._drag as Dictionary).is_empty():
			_vel = 0.0
			set_process(false)

func _act(id: String, arg) -> void :
	match id:
		"close":
			if host != null:
				host.close()
		"cat":
			var ms: = masteries_of(int(arg))
			if not ms.is_empty():
				select_mastery(str(ms[0].id))
		"mastery":
			select_mastery(str(arg))
		"raise":
			var y: = Data.raise_check(mid, me())
			if not bool(y.ok):
				_toast(Data.err_text(str(y.code), str(me().get("race", ""))))
				return
			if Time.get_ticks_msec() - p417_raise_at < 1200:
				return
			p417_raise_at = Time.get_ticks_msec()
			p417_confirm_raise()
		"learn":
			var vm: = cell_vm(str(arg))
			if not (vm.get("next") is Dictionary):
				return
			if not bool(vm.ok):
				_toast(Data.err_text(str(vm.get("code", "")), str(me().get("race", ""))))
				return
			var nid: = str(vm.next.id)
			var now: = float(Time.get_ticks_msec())
			if host != null and float(host._learn_pending.get(nid, 0.0)) > now:
				return
			if host != null:
				host._learn_pending[nid] = now + 1500.0
			_send("skill.learn", {"skillId": nid})
		"cell":
			if p85_bar():
				var vm2: = cell_vm(str(arg))
				if int(vm2.level) > 0 and not bool((vm2.get("cell", {}) as Dictionary).get("pas", false)):
					tip = ""
					host.p85_bar_add(str(arg))
				elif int(vm2.level) <= 0:
					_toast("Learn the skill first")
				else:
					_toast("A passive skill cannot go on the bar")
			else:
				tip = "" if tip == str(arg) else str(arg)
		"bar":
			if host != null and host.has_method("p83_bar"):
				host.p83_bar( not host.p83_bar_open())
		"tip":
			tip = ""
	queue_redraw()

func _send(t: String, d: Dictionary) -> void :
	if host != null and host.has_method("_send"):
		host._send(t, d)

func _toast(msg: String) -> void :
	if host != null and host.has_method("_toast"):
		host._toast(msg)





const LS: = 1.0
var exw: = 0.0
var _bar_touch: = false

func ww() -> float:
	return W + exw




const TOPY: = -34.0

func p85_bar() -> bool:
	return host != null and host.has_method("p83_bar_open") and host.p83_bar_open()



const P102_NO_DRAG: = false




func p212_hit_lines(eff) -> Array:
	var out: Array = []
	if not (eff is Array):
		return out
	var hits: = 0
	var pct: = -1
	var re_h: = RegEx.create_from_string("^([0-9]+)-hit chain$")
	var re_p: = RegEx.create_from_string("atk[.] power .*[(]([0-9]+)%[)]")
	for ef in eff:
		var m: = re_h.search(str(ef))
		if m != null:
			hits = int(m.get_string(1))
		var mp: = re_p.search(str(ef))
		if mp != null and pct < 0:
			pct = int(mp.get_string(1))
	for ef in eff:
		if hits > 1 and pct > 0 and re_h.search(str(ef)) != null:
			out.append("%d%% x %d hits = %d%% total" % [pct, hits, pct * hits])
		else:
			out.append(str(ef))
	return out







static var p212_tt: = {}

func p212_tt_level(gid: String, lv: int) -> Dictionary:
	if p212_tt.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_tooltips.json"))
		p212_tt = j.get("groups", {}) if j is Dictionary else {"_none": true}
	var g = p212_tt.get(gid)
	if not (g is Dictionary):
		return {}
	var e = g.get(str(lv))
	return e if e is Dictionary else {}

func p212_orig_tip(gid: String, vm: Dictionary) -> Array:
	var lv: = int(vm.get("level", 0))
	var e: = p212_tt_level(gid, maxi(1, lv))
	if e.is_empty():
		return []
	var out: Array = []
	var kk: = UiTheme.k(get_viewport())
	var maxw: = R(0, 0, ww(), 0).size.x * 0.9 - 20.0 * kk
	var hits: = 0
	var pct: = -1
	var re_h: = RegEx.create_from_string("^Successive shots ([0-9]+)Time")
	var re_p: = RegEx.create_from_string("pwr[.] .*[(]([0-9]+)%[)]")
	for ln in e.get("lines", []):
		var m: = re_h.search(str(ln))
		if m != null:
			hits = int(m.get_string(1))
		var mp: = re_p.search(str(ln))
		if mp != null and pct < 0:
			pct = int(mp.get_string(1))

	var disp: Array = e.get("display", []) if e.get("display") is Array else []
	var ch: = str(e.get("conditionHeader", ""))
	var desc: = str(e.get("description", ""))
	for i in disp.size():
		var ln: = str(disp[i])
		if ch != "" and ln == ch and i > 2:
			break
		if i == 0:
			out.append([ln, TXT, 12.0])
		elif ln.strip_edges() == "":
			out.append(["", TXT, 4.0])
		else:
			var sz: = 10.0 if ln == desc else 10.5
			var col: = DIM if (ln == desc or i == 2) else TXT
			for w in p212_wrap(ln, sz, maxw):
				out.append([w, col, sz])
			if hits > 1 and pct > 0 and re_h.search(ln) != null:
				out.append(["%d%% x %d hits = %d%% total" % [pct, hits, pct * hits], BLUE, 10.5])
	var ce: = e if lv <= 0 else p212_tt_level(gid, lv + 1)
	if not ce.is_empty() and not (ce.get("conditions", []) as Array).is_empty():
		var col: = BLUE if bool(vm.get("ok", false)) else Color(1.0, 0.55, 0.5)
		out.append([str(ce.get("conditionHeader", "")), DIM, 10.5])
		for c in ce.get("conditions", []):
			out.append([str(c), col, 10.5])
	elif str(vm.get("state", "")) == "max":
		out.append(["Max level", DIM, 10.5])
	return out

func p212_wrap(t: String, px: float, maxw: float) -> Array:
	var kk: = UiTheme.k(get_viewport())
	var fs: = px * kk
	if UiTheme.text_w(t, fs, 600) <= maxw:
		return [t]
	var out: Array = []
	var cur: = ""
	for word in t.split(" ", false):
		var nxt: = word if cur == "" else cur + " " + word
		if cur != "" and UiTheme.text_w(nxt, fs, 600) > maxw:
			out.append(cur)
			cur = word
		else:
			cur = nxt
	if cur != "":
		out.append(cur)
	return out






const OrigWin: = preload("res://scripts/ui/orig_win.gd")
var p282_win = OrigWin.new("skill")
var p282_frame: = Rect2()


func p282_title_press(pos: Vector2) -> bool:
	if not _hit(pos).is_empty():
		return false
	var kk: = UiTheme.k(get_viewport())
	var sc: = s / kk
	if p282_win.hit((pos - p282_frame.position) / kk, sc) != "title":
		return false
	p282_win.drag_begin(pos, get_viewport_rect().size / kk)
	return true








var p417_raise_at: = -100000


func p417_confirm_raise() -> void :
	var lv: = int((me().get("levels", {}) as Dictionary).get(mid, 0))
	var arg: = {"masteryId": mid, "name": str(mrow(mid).get("name", mid)), "toLv": lv + 1, "sp": Data.cost_to(lv + 1)}
	var ur = host.get("root") if host != null else null
	if ur != null and ur.has_method("open_window") and ur.open_window("mastery_confirm", arg):
		return
	_send("mastery.raise", {"masteryId": mid})



var _pc_tip: = ""
var _pc_at: = Vector2.ZERO
var _pc_lines: Array = []
var _pc_tip_lines_only: = false

func _pcx() -> bool:
	return bool(load("res://scripts/hud.gd").get("pcx_pc"))

func _pc_pick(gid: String, pos: Vector2) -> bool:
	var vm: = cell_vm(gid)
	var c: Dictionary = vm.get("cell", {})
	if int(vm.get("level", 0)) <= 0 or bool(c.get("pas", false)) or host == null:
		return false
	tip = ""
	_pc_tip = ""
	host._start_drag(gid, str(c.get("i", "")), pos)
	set_process(true)
	queue_redraw()
	return true

func _pc_motion(p: Vector2) -> void :
	if host != null and not (host._drag as Dictionary).is_empty():
		host._drag_move(p)
		return
	var h: = _hit(p)
	var g: = str(h[2]) if not h.is_empty() and str(h[1]) == "cell" else ""
	_pc_at = p
	if g != _pc_tip or g != "":
		_pc_tip = g
		queue_redraw()

func _pc_right(p: Vector2) -> void :
	if host != null and not (host._drag as Dictionary).is_empty():
		host._cancel_drag()
		set_process(false)
		queue_redraw()
		return
	_pc_motion(p)

func _pc_draw_tip() -> void :
	pc_card(self, _pc_tip, Vector2(p282_frame.end.x, _pc_at.y), false)



var _pc_card_at: = Vector2(-1, -1)
var _pc_above: = false
var _pc_ci: CanvasItem = null

func _pc_card_pos(sz: Vector2) -> Vector2:
	var vr: = get_viewport_rect()
	var p: = Vector2(_pc_card_at.x - sz.x * 0.5, _pc_card_at.y - sz.y - 6.0) if _pc_above else Vector2(_pc_card_at.x + 10.0, _pc_card_at.y - sz.y * 0.5)
	if not _pc_above and p.x + sz.x > vr.end.x - 4.0:
		p.x = p282_frame.position.x - 10.0 - sz.x
	return Vector2(clampf(p.x, 4.0, maxf(4.0, vr.end.x - sz.x - 4.0)), clampf(p.y, 4.0, maxf(4.0, vr.end.y - sz.y - 4.0)))


func pc_card(ci: CanvasItem, gid: String, at: Vector2, above: bool) -> void :
	var t0: = tip
	tip = gid
	_pc_card_at = at
	_pc_above = above
	_pc_ci = ci
	_draw_tip()
	_pc_ci = null
	_pc_card_at = Vector2(-1, -1)
	tip = t0
