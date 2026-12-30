class_name UiTopHud
extends Control
const PFOrig: = preload("res://scripts/ui/player_frame_orig.gd")














signal menu_pressed
signal char_pressed
signal channel_pick(ch: int)
signal target_action(action: String, id: int)
signal buff_pressed

var k: = 2.0
var ins: = Rect2()
var _il: = 0.0
var _ir: = 0.0

var cname: = ""
var level: = 1
var hp: = 0.0
var max_hp: = 1.0
var mp: = 0.0
var max_mp: = 1.0
var hwan: = 0
var portrait: Texture2D

var buffs: Array = []
var buff_more_open: = false

var target: = {}

var channel_text: = ""
var channels: Array = []
var channel_cur: = 0
var _chan_open: = false
var _chan_msg: = ""

var _press: = ""

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func relayout() -> void :
	k = UiTheme.k(get_viewport())
	ins = UiTheme.insets_css(get_viewport())
	_il = UiTheme.side_inset_css(get_viewport(), false, 6.0, 78.0)
	_ir = UiTheme.side_inset_css(get_viewport(), true, 6.0, 175.0)
	queue_redraw()

func L() -> float:
	return maxf(6.0, _il)

func R() -> float:
	return maxf(8.0, _ir)

func css_w() -> float:
	return get_viewport_rect().size.x / k


func _r(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(x * k, y * k, w * k, h * k)

func char_rect() -> Rect2:
	var cs: = PFOrig.css_size()
	return _r(L(), 6, cs.x, cs.y)

func burger_rect() -> Rect2:
	return _r(css_w() - R() - 36.0, 10, 36, 36)

func minimap_rect() -> Rect2:
	return _r(css_w() - R() - 124.0 - 0.0, 10, 80, 138)

func pill_rect() -> Rect2:
	var w: = maxf(60.0, UiTheme.text_w(channel_text, 9.0 * k) / k + 16.0)
	var mm: = minimap_rect()
	return Rect2(mm.position.x + 1.7 * k, 154.0 * k, w * k, 17.7 * k)

func target_rect() -> Rect2:
	if _p27_ok():
		return _p27_rect()
	if _tw_ok():
		return _r(css_w() * 0.5 - 90.0 * TW_S, 6, 180.0 * TW_S, _tw_h() * TW_S + (_target_btn_h() + 4.0 if _target_is_player() else 0.0))
	return _r(css_w() * 0.5 - 107.9, 6, 215.8, 55.5 + (_target_btn_h() if _target_is_player() else 0.0))

func _target_is_player() -> bool:
	return not target.is_empty() and str(target.get("kind", "")) == "player" and not bool(target.get("dead", false))\
	and not bool(target.get("no_actions", false))

func _target_btn_h() -> float:
	if _target_is_player() and p_tm_on():
		return 0.0
	if _target_is_player() and p_pcm_on():
		return p_pcm_h()
	return 26.0 * ceilf(_target_actions().size() / 3.0) if _target_is_player() else 26.0

func _buff_rect(i: int) -> Rect2:


	var c: = i % P208_BUFF_COLS
	var row: = i / P208_BUFF_COLS
	return _r(L() + PFOrig.css_size().x + 8.0 + c * 20.0, 8.0 + row * P208_BUFF_ROW_H, 16.5, 16.5)

func _chan_menu_rect() -> Rect2:
	var p: = pill_rect()
	var cols: = _p20u_cols()
	var rows: = int(ceil(channels.size() / float(cols)))
	var h: = (20.0 + rows * 26.0 + 8.0) * k
	var w: = 170.0 * cols * k
	return Rect2(p.end.x - w, p.end.y + 4.0 * k, w, h)

func _has_point(pt: Vector2) -> bool:
	if char_rect().has_point(pt) or burger_rect().has_point(pt):
		return true
	if p55_inv_rect().has_point(pt) or p55_mall_rect().has_point(pt) or p208_chest_rect().has_point(pt) or p_pvp_rect().has_point(pt):
		return true
	if not channel_text.is_empty() and pill_rect().has_point(pt):
		return true
	if _chan_open:
		return true
	if _target_is_player() and target_rect().has_point(pt):
		return true
	if _target_is_player() and p_tm_hit(pt) != "":
		return true
	if buff_tip >= 0 and _tip_rect().has_point(pt):
		return true
	for j in p208_shown().size():
		if _buff_rect(j).has_point(pt):
			return true
	return false


func _draw() -> void :
	_draw_char()
	_draw_buffs()
	_p20za_draw()
	_draw_tip()
	if not target.is_empty():
		_draw_target()
	_draw_burger()
	if not channel_text.is_empty():
		_draw_pill()
	if _chan_open:
		_draw_chan_menu()

func _draw_char() -> void :
	PFOrig.draw(self, Vector2(L(), 6.0) * k, PFOrig.CSS_SCALE * k, {"name": cname, "level": level, 
		"hp": hp, "max_hp": max_hp, "mp": mp, "max_mp": max_mp, "hwan": hwan, "portrait": portrait, 
		"selected": _press == "char" or str(target.get("kind", "")) == "self"})

func _bar(r: Rect2, v: float, mx: float, a: Color, b: Color, label: String, border: = false) -> void :
	UiTheme.rrect(self, r, 3.0 * k, Color(0, 0, 0, 0.5) if not border else Color(0.04, 0.04, 0.045), Color(1, 1, 1, 0.2) if border else Color(0, 0, 0, 0), k * 0.5 if border else 0.0)
	var inner: = r.grow( - k * 0.5) if border else r
	var f: = clampf(v / maxf(1.0, mx), 0.0, 1.0)
	if f > 0.0:
		var fr: = Rect2(inner.position, Vector2(inner.size.x * f, inner.size.y))
		var sb: = StyleBoxFlat.new()
		sb.set_corner_radius_all(int(round(3.0 * k)) if not border else 0)
		sb.anti_aliasing = true
		sb.bg_color = a.lerp(b, 0.5)

		sb.draw(get_canvas_item(), fr)
		draw_rect(Rect2(fr.position + Vector2(0, k * 0.5), Vector2(fr.size.x, fr.size.y * 0.42)), Color(a, 0.55))
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 8.0 * k)), label, 8.0 * k, Color.WHITE, 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)

func _draw_buffs() -> void :
	var shown: = p208_shown()
	for j in shown.size():
		var i: int = shown[j]
		var b: Dictionary = buffs[i]
		var r: = _buff_rect(j)
		if b.get("icon"):
			draw_texture_rect(b.icon, r, false, Color(1, 1, 1, 0.38) if bool(b.get("dim", false)) else Color.WHITE)
		else:
			UiTheme.rrect(self, r, 3.0 * k, Color(0.1, 0.1, 0.12, 0.8))

		if b.get("badge") != null:
			var on_b: = str(b.badge) == "ON"
			UiTheme.text(self, Vector2(r.position.x, r.position.y + 6.0 * k), str(b.badge), 7.0 * k, Color8(120, 235, 110) if on_b else Color8(200, 200, 205), 800, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)
		if not bool(b.get("maintained", false)) and float(b.get("left_s", 0.0)) > 0.0:
			var ls: = float(b.left_s)
			var s: = ("%d" % int(ceil(ls))) if ls < 60.0 else (("%dm" % int(ceil(ls / 60.0))) if ls < 3600.0 else (("%dh" % int(ceil(ls / 3600.0))) if ls < 86400.0 else ("%dd" % int(ceil(ls / 86400.0)))))
			UiTheme.text(self, Vector2(r.position.x, r.end.y + 7.0 * k), s, 8.0 * k, Color8(240, 240, 242), 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)


func _draw_target() -> void :
	if _p27_ok():
		_p27_draw()
		return
	if _tw_ok():
		_draw_tw()
		return
	var tr: = target_rect()
	UiTheme.rrect(self, tr, 10.0 * k, Color(0.039, 0.047, 0.063, 0.38))
	var x: = tr.position.x + 8.0 * k
	var y: = tr.position.y + 3.0 * k
	var fs: = 11.0 * k
	var name: = str(target.get("name", ""))
	UiTheme.text(self, Vector2(x, UiTheme.baseline(y, 13.0 * k, fs)), name, fs, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
	var cx: = x + UiTheme.text_w(name, fs, 700) + 8.0 * k
	var kind: = str(target.get("kind", ""))
	if kind == "monster" and target.get("level") != null:
		var lv: = "Lv %d" % int(target.level)
		UiTheme.text(self, Vector2(cx, UiTheme.baseline(y, 13.0 * k, 10.0 * k)), lv, 10.0 * k, UiTheme.TEXT_DIM, 800)
		cx += UiTheme.text_w(lv, 10.0 * k, 800) + 8.0 * k
	if bool(target.get("dead", false)):
		UiTheme.text(self, Vector2(cx, UiTheme.baseline(y, 13.0 * k, 11.0 * k)), "(dead)", 11.0 * k, UiTheme.RED_WARN, 700)

	if kind == "monster":
		var tags: Array = []
		var rar: = str(target.get("rarity", ""))
		if rar == "" or rar == "general":
			tags.append(["General", UiTheme.TEXT_DIM])
		else:
			tags.append([rar.capitalize(), UiTheme.RARITY.get(rar, UiTheme.TEXT)])
		match str(target.get("gap", "")):
			"nodrop": tags.append(["No drops", UiTheme.RED_WARN])
			"reduced": tags.append(["Reduced XP", UiTheme.TEXT_DIM])
		var tx: = x
		for t in tags:
			UiTheme.text(self, Vector2(tx, UiTheme.baseline(tr.position.y + 28.5 * k, 13.0 * k, 9.0 * k)), str(t[0]), 9.0 * k, t[1], 800)
			tx += UiTheme.text_w(str(t[0]), 9.0 * k, 800) + 5.0 * k
	if target.get("max_hp") != null and float(target.max_hp) > 0.0:
		_bar(Rect2(x, tr.position.y + 43.5 * k, 185.8 * k, 8.0 * k), float(target.get("hp", 0.0)), float(target.max_hp), UiTheme.HP_A, UiTheme.HP_B, 
			"%d/%d" % [int(target.get("hp", 0.0)), int(target.max_hp)], true)
	if _target_is_player():
		p_tm_draw()

func _target_actions() -> Array:
	var out: = []

	out.append(["whisper", "Whisper"])
	out.append(["trade", "Trade"])
	if not bool(target.get("in_party", false)) and not p141_other_job():
		out.append(["party", "Invite to Party"])
	if not p_tm_is_friend():
		out.append(["friend", "Add Friend"])
	var p208_fo = load("res://scripts/follow.gd").instance
	out.append(["trace", "Stop Trace" if p208_fo != null and p208_fo.active() and int(p208_fo.target_id) == int(target.get("id", -2)) else "Trace"])
	if bool(target.get("can_guild", false)):
		out.append(["guild", "Invite to Guild"])
	return out

func _target_action_rects() -> Array:
	if p_tm_on():
		return p_tm_rects()
	var tr: = target_rect()
	var x: = tr.position.x + 8.0 * k
	var ay: = tr.position.y + (_tw_h() * TW_S + 4.0) * k if _tw_ok() else tr.position.y + 57.0 * k
	if _p27_ok():
		ay = _p27_btn_y()
	if p_pcm_on():
		return p_pcm_rects(tr, ay)
	var out: = []

	var acts: = _target_actions()

	for r0 in range(0, acts.size(), 3):
		var ws: Array = []
		var total: = 0.0
		for i in range(r0, mini(r0 + 3, acts.size())):
			var w: = (UiTheme.text_w(str(acts[i][1]), 9.0 * k, 700) / k + 14.0) * k
			ws.append(w)
			total += w
		total += maxf(0.0, ws.size() - 1) * 5.0 * k
		x = tr.get_center().x - total * 0.5
		for j in ws.size():
			out.append([str(acts[r0 + j][0]), Rect2(x, ay + (r0 / 3) * 26.0 * k, ws[j], 20.0 * k)])
			x += float(ws[j]) + 5.0 * k
	return out

func _draw_burger() -> void :
	p55_draw()

func _draw_pill() -> void :
	var pr: = pill_rect()
	UiTheme.rrect(self, pr, pr.size.y * 0.5, Color(0.039, 0.047, 0.063, 0.62) if _press != "pill" else Color(0.2, 0.2, 0.22, 0.8), Color(1, 1, 1, 0.18), k * 0.5)
	UiTheme.text(self, Vector2(pr.position.x, UiTheme.baseline(pr.position.y, pr.size.y, 9.0 * k)), channel_text, 9.0 * k, UiTheme.TEXT, 400, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)

func _draw_chan_menu() -> void :
	var mr: = _chan_menu_rect()
	UiTheme.rrect(self, mr, 8.0 * k, UiTheme.BG, UiTheme.LINE_SOFT, k * 0.5)
	UiTheme.text(self, Vector2(mr.position.x + 10.0 * k, mr.position.y + 14.0 * k), _chan_msg if _chan_msg != "" else "Channels", 10.0 * k, UiTheme.TEXT, 700)
	for i in channels.size():
		var c: Dictionary = channels[i]
		var rr: = _chan_row(i)
		var cur: = int(c.get("id", 0)) == channel_cur
		var full: = bool(c.get("full", false)) or int(c.get("population", 0)) >= int(c.get("hardCap", 1 << 30))
		if cur:
			UiTheme.rrect(self, rr, 5.0 * k, Color(1, 1, 1, 0.12), UiTheme.LINE_SOFT, k * 0.5)
		var t: = "CH %d · %s" % [int(c.get("id", 0)), str(c.get("name", ""))]
		UiTheme.text(self, Vector2(rr.position.x + 8.0 * k, UiTheme.baseline(rr.position.y, rr.size.y, 9.5 * k)), t, 9.5 * k, UiTheme.TEXT_OFF if full else UiTheme.TEXT, 700 if cur else 400)
		p_draw_load(rr, c, full)

func _chan_row(i: int) -> Rect2:
	var mr: = _chan_menu_rect()
	var cols: = _p20u_cols()
	var rows: = maxi(1, int(ceil(channels.size() / float(cols))))
	var cw: = (mr.size.x - 8.0 * k) / cols
	var col: = i / rows
	var row: = i % rows
	return Rect2(mr.position.x + 4.0 * k + col * cw, mr.position.y + (20.0 + row * 26.0) * k, cw - (4.0 * k if cols > 1 else 0.0), 24.0 * k)


func _hit(pos: Vector2) -> String:
	if _chan_open:
		for i in channels.size():
			if _chan_row(i).has_point(pos):
				return "ch:%d" % int(channels[i].get("id", 0))
		if _chan_menu_rect().has_point(pos):
			return "chmenu"
	if burger_rect().has_point(pos):
		return "burger"
	if p55_inv_rect().has_point(pos):
		return "p55inv"
	if p55_mall_rect().has_point(pos):
		return "p55mall"
	if p208_chest_rect().has_point(pos):
		return "p208chest"
	if p_pvp_rect().has_point(pos):
		return "pvpbtn"
	if char_rect().has_point(pos):
		return "char"
	if not channel_text.is_empty() and pill_rect().has_point(pos):
		return "pill"
	if _target_is_player():
		var p_tm_h: = p_tm_hit(pos)
		if p_tm_h != "":
			return "t:" + p_tm_h
	var p208_sh: = p208_shown()
	for j in p208_sh.size():
		if _buff_rect(j).has_point(pos):
			return "buff:%d" % int(p208_sh[j])
	if buff_tip >= 0 and _p19m_cancel_rect().has_point(pos):
		return "tipcancel"
	if buff_tip >= 0 and _tip_rect().has_point(pos):
		return "tip"
	return "outside"

func _gui_input(ev: InputEvent) -> void :
	var pos: = Vector2.ZERO
	var pressed: = false
	if ev is InputEventScreenTouch:
		pos = ev.position;pressed = ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position;pressed = ev.pressed
	else:
		if ev is InputEventMouseMotion:
			p55_hover_at(ev.position)
		return
	accept_event()
	var h: = _hit(pos)
	if pressed:
		_press = h
		queue_redraw()
		return
	var was: = _press
	_press = ""
	queue_redraw()
	if h != was:
		if _chan_open and h == "outside":
			_chan_open = false
		return
	if h == "outside":
		_chan_open = false
		buff_tip = -1
		return
	if h.begins_with("buff:") and p208_item_tap(int(h.substr(5))):
		return
	if h.begins_with("buff:"):
		var bi: = int(h.substr(5))
		var tb: Dictionary = buffs[bi] if bi < buffs.size() else {}
		if not bool(tb.get("cancellable", false)) and not bool(tb.get("info", false)):
			return
		buff_tip = -1 if buff_tip == bi else bi
		var mine: = buff_tip
		get_tree().create_timer(6.0).timeout.connect( func():
			if buff_tip == mine:
				buff_tip = -1
				queue_redraw())
		queue_redraw()
		return
	if h == "tipcancel":
		_p19m_cancel()
		return
	if h == "tip":
		buff_tip = -1
		queue_redraw()
		return
	match h:
		"burger": menu_pressed.emit()
		"p55inv": p55_button.emit("inventory")
		"p55mall": p55_button.emit("item_mall")
		"p208chest": p55_button.emit("chest")
		"pvpbtn": p55_button.emit("pvp")
		"char": char_pressed.emit()
		"pill":
			_chan_open = not _chan_open
			_chan_msg = ""
		"buff":
			buff_more_open = not buff_more_open
			buff_pressed.emit()
		_:
			if h.begins_with("ch:"):
				var ch: = int(h.substr(3))
				var c: = {}
				for cc in channels:
					if int(cc.get("id", 0)) == ch:
						c = cc
				var full: = bool(c.get("full", false)) or int(c.get("population", 0)) >= int(c.get("hardCap", 1 << 30))
				if ch != channel_cur and not full:
					if p_load(c) == 2 and p_confirm_ch != ch:
						p_confirm_ch = ch
						_chan_msg = "CH %d is crowded - tap it again to switch" % ch
						queue_redraw()
						return
					p_confirm_ch = -1
					_chan_msg = "Switching to %s…" % str(c.get("name", ""))
					channel_pick.emit(ch)
			elif h == "t:tmenu":
				p_tm_open = not p_tm_open
				p_tm_tid = int(target.get("id", -1))
				queue_redraw()
			elif h.begins_with("t:"):
				p_tm_open = false
				target_action.emit(h.substr(2), int(target.get("id", -1)))


func _process(dt: float) -> void :
	if hwan < 5:
		return
	_pulse_acc += dt
	if _pulse_acc >= 0.05:
		_pulse_acc = 0.0
		queue_redraw()

var _pulse_acc: = 0.0
var target_icons: Array = []









const TW_S: = 0.75
const HdUi: = preload("res://scripts/ui/hd_ui.gd")
const TW_RANK: = {"champion": "champion", "giant": "giant", "unique": "unique", "elite": "elite", "titan": "titan"}

func _tw_ok() -> bool:
	return HdUi.skin("tw/tw_type1") != null

func _tw_type() -> int:
	var kind: = str(target.get("kind", ""))
	if kind == "player" or kind == "self":
		return 2
	if kind == "monster" and TW_RANK.has(str(target.get("rarity", ""))):
		return 2
	return 1

func _tw_h() -> float:
	return 52.0 if _tw_type() == 1 else 79.0

func tw_gem() -> String:
	match str(target.get("kind", "")):
		"npc": return "npc"
		"player", "self": return "player"
		"pet": return "animal"
	if target.get("level") == null:
		return "normal"
	var d: = int(target.level) - level
	if d >= 8: return "strong2"
	if d >= 4: return "strong1"
	if d <= -8: return "weak2"
	if d <= -4: return "weak1"
	return "normal"

func _tw_fill(tex: Texture2D, r: Rect2, f: float) -> void :
	f = clampf(f, 0.0, 1.0)
	if tex == null or f <= 0.0:
		return
	var ts: = tex.get_size()
	draw_texture_rect_region(tex, Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Rect2(Vector2.ZERO, Vector2(ts.x * f, ts.y)))

func _draw_tw() -> void :
	var tp: = _tw_type()
	var s: = TW_S * k
	var o: = target_rect().position
	var P: = func(x: float, y: float, w: float, h: float) -> Rect2: return Rect2(o + Vector2(x, y) * s, Vector2(w, h) * s)
	var plate: = HdUi.skin("tw/tw_type%d" % tp)
	if plate:
		draw_texture_rect(plate, Rect2(o, plate.get_size() * s), false)
	var gem: = HdUi.skin("tw/tw_gem_" + tw_gem())
	if gem:
		draw_texture_rect(gem, P.call(7.0, 4.0, 20.0, 20.0), false)
	var kind: = str(target.get("kind", ""))
	var dead: = bool(target.get("dead", false))

	var rx: = 170.0
	var ic: Texture2D = null
	if kind == "monster":
		ic = HdUi.skin("tw/tw_icon_" + str(TW_RANK.get(str(target.get("rarity", "")), "normal")))
	if ic:
		rx = 152.0
		draw_texture_rect(ic, P.call(rx, 6.5, 16.0, 16.0), false)
	var nb: Rect2 = P.call(34.0, 5.0, rx - 36.0, 19.0)
	var fs: = 9.0 * k
	var lv_s: = ("Lv %d" % int(target.level)) if target.get("level") != null else ""
	var lv_w: = UiTheme.text_w(lv_s, 8.0 * k, 700) if lv_s != "" else 0.0
	if lv_s != "":
		var lc: = UiTheme.TEXT_DIM
		match str(target.get("gap", "")):
			"nodrop": lc = UiTheme.RED_WARN
		UiTheme.text(self, Vector2(nb.end.x - lv_w, UiTheme.baseline(nb.position.y, nb.size.y, 8.0 * k)), lv_s, 8.0 * k, lc, 700)
	UiTheme.text(self, Vector2(nb.position.x, UiTheme.baseline(nb.position.y, nb.size.y, fs)), str(target.get("name", "")), fs, 
		UiTheme.TEXT if not dead else UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_LEFT, maxf(10.0, nb.size.x - lv_w - 6.0 * k), true)
	if str(target.get("title", "")) != "":
		var p208_x: = nb.position.x + UiTheme.text_w(str(target.get("name", "")), fs, 700) + roundf(fs * 0.4)
		var p208_room: = nb.end.x - lv_w - 6.0 * k - p208_x
		if p208_room > fs:
			UiTheme.text(self, Vector2(p208_x, UiTheme.baseline(nb.position.y, nb.size.y, fs)), str(target.title), fs, 
				target.get("titleColor", Color("#F2E38B")), 700, HORIZONTAL_ALIGNMENT_LEFT, p208_room, true)

	var mxh: = float(target.get("max_hp", 0.0)) if target.get("max_hp") != null else 0.0
	var hpf: = float(target.get("hp", 0.0)) / mxh if mxh > 0.0 else 0.0
	var hp_r: Rect2 = P.call(14.0, 37.0, 152.0, 4.0)
	if mxh > 0.0:
		_tw_fill(HdUi.skin("tw/tw_hp_npc" if kind == "npc" else "tw/tw_hp"), hp_r, 0.0 if dead else hpf)
	if mxh > 0.0 or dead:
		var pct: = "Dead" if dead else "%d%%" % int(ceil(clampf(hpf, 0.0, 1.0) * 100.0))
		var pr: = Rect2(hp_r.position.x, hp_r.get_center().y - 6.0 * k, hp_r.size.x, 12.0 * k)
		UiTheme.text(self, Vector2(pr.position.x, UiTheme.baseline(pr.position.y, pr.size.y, 7.0 * k)), pct, 7.0 * k, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, true)

	if tp != 1:
		var by: = 55.0
		for i in mini(target_icons.size(), 10):
			var bt = target_icons[i]
			var br: Rect2 = P.call(11.0 + i * 16.0, by, 14.0, 14.0)
			if bt is Texture2D:
				draw_texture_rect(bt, br, false)
			else:
				draw_rect(br, Color(0.1, 0.1, 0.12, 0.8))
	if _target_is_player():
		p_tm_draw()


var buff_tip: = -1

func _tip_lines() -> Array:
	if buff_tip < 0 or buff_tip >= buffs.size():
		return []
	var b: Dictionary = buffs[buff_tip]
	var tip: Dictionary = b.get("tip", {}) if b.get("tip") is Dictionary else {}
	var out: Array = [[str(tip.get("name", "")) if str(tip.get("name", "")) != "" else "Buff", true]]
	for ln in tip.get("lines", []):
		out.append([str(ln), false])
	var ls: = float(b.get("left_s", 0.0))
	if not bool(b.get("maintained", false)) and ls > 0.0 and not bool(b.get("no_left_line", false)):
		if bool(b.get("premium", false)) or ls >= 86400.0:
			var dd: = int(ceil(ls / 86400.0))
			out.append(["Expires in %d day%s" % [dd, "" if dd == 1 else "s"], false])
		elif ls >= 3600.0:
			out.append(["%d h %d min left" % [int(ls / 3600.0), int(fmod(ls, 3600.0) / 60.0)], false])
		else:
			out.append(["%d:%02d left" % [int(ls / 60.0), int(fmod(ls, 60.0))], false])
	return out

func _tip_rect() -> Rect2:
	var lines: = _tip_lines()
	if lines.is_empty():
		return Rect2()
	var w: = 0.0
	for ln in lines:
		w = maxf(w, UiTheme.text_w(str(ln[0]), (11.0 if ln[1] else 10.0) * k, 700 if ln[1] else 400) / k)
	var p208_n: = p208_shown().size()
	var br: = _buff_rect(((p208_n - 1) / P208_BUFF_COLS) * P208_BUFF_COLS if p208_n > 0 else 0)
	var extra: = 0.0
	if _p19m_tip_cancellable():
		w = maxf(w, UiTheme.text_w(_p19m_cancel_label(), 10.0 * k, 700) / k + 16.0)
		extra = 28.0
	return Rect2(br.position.x, br.end.y + 18.0 * k, (w + 20.0) * k, (12.0 + lines.size() * 15.0 + extra) * k)

func _draw_tip() -> void :
	var lines: = _tip_lines()
	if lines.is_empty():
		return
	var r: = _tip_rect()
	if not HdUi.panel_bg(self, r, k):
		UiTheme.rrect(self, r, 6.0 * k, Color(0.03, 0.035, 0.045, 0.92), Color(1, 1, 1, 0.25), k * 0.5)
	var y: = r.position.y + 6.0 * k
	for ln in lines:
		var fs: = (11.0 if ln[1] else 10.0) * k
		UiTheme.text(self, Vector2(r.position.x + 10.0 * k, UiTheme.baseline(y, 15.0 * k, fs)), str(ln[0]), fs, UiTheme.TEXT if ln[1] else UiTheme.TEXT_DIM, 700 if ln[1] else 400)
		y += 15.0 * k
	if _p19m_tip_cancellable():
		var cr: = _p19m_cancel_rect()
		if not load("res://scripts/ui/orig_skin.gd").button(self, cr, _p19m_cancel_label(), "press" if _press == "tipcancel" else "", 10.0 * k):
			UiTheme.rrect(self, cr, 5.0 * k, Color(0.55, 0.1, 0.1, 0.95) if _press != "tipcancel" else Color(0.75, 0.15, 0.15), Color(1, 1, 1, 0.6), k * 0.5)
			UiTheme.text(self, Vector2(cr.position.x, UiTheme.baseline(cr.position.y, cr.size.y, 10.0 * k)), _p19m_cancel_label(), 10.0 * k, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)




func _p19m_tip_cancellable() -> bool:
	if buff_tip < 0 or buff_tip >= buffs.size():
		return false
	var b: Dictionary = buffs[buff_tip]
	if b.get("action") is Dictionary:
		return true
	if p33_never_cancel(str(b.get("gid", ""))):
		return false
	return bool(b.get("cancellable", false)) and str(b.get("gid", "")) != ""

func _p19m_cancel_label() -> String:
	var b: Dictionary = buffs[buff_tip] if buff_tip >= 0 and buff_tip < buffs.size() else {}
	if b.get("action") is Dictionary:
		return str(b.action.get("label", ""))
	var nm: = str((b.get("tip", {}) as Dictionary).get("name", "")) if b.get("tip") is Dictionary else ""
	return "Cancel %s?" % (nm if nm != "" else "this buff")

func _p19m_cancel_rect() -> Rect2:
	if not _p19m_tip_cancellable():
		return Rect2()
	var r: = _tip_rect()
	return Rect2(r.position.x + 8.0 * k, r.end.y - 26.0 * k, r.size.x - 16.0 * k, 20.0 * k)

func _p19m_cancel() -> void :
	if not _p19m_tip_cancellable():
		return
	var gid: = str(buffs[buff_tip].get("gid", ""))
	var net = get_node_or_null("/root/Net")
	var act = buffs[buff_tip].get("action")
	if act is Dictionary and net != null:
		net.send(str(act.get("msg", "")), act.get("payload", {}))
		print("JOBSRO buff action ", str(act.get("msg", "")), " ", JSON.stringify(act.get("payload", {})))
		buff_tip = -1
		queue_redraw()
		return
	if net != null:
		net.send("buff.cancel", {"groupId": gid})
		print("JOBSRO buff.cancel ", gid)
	buff_tip = -1
	queue_redraw()


func _p19m_lock(r: Rect2) -> void :
	var s: = r.size.x * 0.36
	var o: = Vector2(r.end.x - s - 1.0 * k, r.end.y - s - 1.0 * k)
	var body: = Rect2(o + Vector2(0, s * 0.42), Vector2(s, s * 0.58))
	draw_rect(body.grow(1.0 * k), Color(0, 0, 0, 0.75))
	draw_rect(body, Color(0.86, 0.86, 0.88))
	draw_arc(o + Vector2(s * 0.5, s * 0.42), s * 0.3, PI, TAU, 10, Color(0, 0, 0, 0.75), 3.0 * k)
	draw_arc(o + Vector2(s * 0.5, s * 0.42), s * 0.3, PI, TAU, 10, Color(0.86, 0.86, 0.88), 1.6 * k)


func _p20u_cols() -> int:
	return 3 if channels.size() > 12 else (2 if channels.size() > 6 else 1)


var p20za_links: Array = []
var p20za_sig: = ""

func _p20za_draw() -> void :
	if p20za_links.is_empty():
		return
	var r0: = _buff_rect(0)
	var x: = r0.position.x
	var y: = maxf(r0.end.y + 12.0 * k, p20ze_top + 8.0 * k)
	var fs: = 8.5 * k
	var ic: = 14.0 * k
	var rh: = 17.0 * k
	var w: = UiTheme.text_w("My links", 8.0 * k, 700)
	for row in p20za_links:
		w = maxf(w, UiTheme.text_w(str(row.name), fs, 700) + 6.0 * k + (row.icons as Array).size() * (ic + 2.0 * k))
	UiTheme.rrect(self, Rect2(x - 3.0 * k, y - 2.0 * k, w + 6.0 * k, 13.0 * k + p20za_links.size() * rh + 2.0 * k), 4.0 * k, Color(0, 0, 0, 0.45))
	UiTheme.text(self, Vector2(x, UiTheme.baseline(y, 11.0 * k, 8.0 * k)), "My links", 8.0 * k, UiTheme.TEXT_DIM, 700)
	y += 13.0 * k
	for row in p20za_links:
		UiTheme.text(self, Vector2(x, UiTheme.baseline(y, rh, fs)), str(row.name), fs, Color8(240, 240, 242), 700, HORIZONTAL_ALIGNMENT_LEFT, -1, true)
		var ix: = x + UiTheme.text_w(str(row.name), fs, 700) + 6.0 * k
		for tex in row.icons:
			if tex != null:
				draw_texture_rect(tex, Rect2(ix, y + (rh - ic) * 0.5, ic, ic), false)
			ix += ic + 2.0 * k
		y += rh


var p20ze_top: = 0.0












const P27_S: = 0.6
const P27_BG: = {"specialmob": "res://assets/ui/tw_orig/bg_specialmob_tex236x78.png", 
	"player": "res://assets/ui/tw_orig/bg_player_tex236x35.png", 
	"commonenemy": "res://assets/ui/tw_orig/bg_commonenemy_tex236x36.png"}
const P27_RARITY_ICON: = {"champion": "champion", "unique": "unique", "giant": "giant", "titan": "titan", "elite": "elite"}
const P27_RARITY_TEXT: = {"champion": "Champion", "unique": "Unique", "giant": "Giant", "titan": "Titan", "elite": "Elite", 
	"strong": "Strong", "party": "Party"}
const P27_COS: = ["horse", "cos", "transport", "mount"]
var p27_good: Array = []
var p27_bad: Array = []
var _p27_tex: = {}

func _p27_ok() -> bool:
	return ResourceLoader.exists(P27_BG.specialmob)

func _p27_bgtex(key: String) -> Texture2D:
	if not _p27_tex.has(key):
		_p27_tex[key] = load(P27_BG[key]) if ResourceLoader.exists(P27_BG[key]) else null
	return _p27_tex[key]


func _p27_kind() -> Dictionary:
	if str(target.get("p_cos", "")) == "transport":
		return {"bg": "p_cos", "h": 51.0, "gauge": true}
	if str(target.get("p_cos", "")) == "pet":
		return {"bg": "p_cos", "h": 35.0, "gauge": false}
	var kind: = str(target.get("kind", ""))
	if kind == "monster":
		return {"bg": "specialmob", "h": 78.0, "gauge": true}
	if kind in P27_COS:
		return {"bg": "commonenemy", "h": 51.0, "gauge": true}
	if kind in ["npc", "pet", "growth_pet"]:
		return {"bg": "commonenemy", "h": 35.0, "gauge": false}
	return {"bg": "player", "h": 35.0, "gauge": false}

func _p27_rows(n: int) -> int:
	return int(ceil(n / 8.0))

func _p27_buff_h() -> float:
	var rg: = _p27_rows(p27_good.size())
	var rb: = _p27_rows(p27_bad.size())
	return (rg + rb) * 23.0 + (2.0 if rg > 0 and rb > 0 else 0.0)

func _p27_win() -> Rect2:
	return _r(css_w() * 0.5 - 118.0 * P27_S, 6, 236.0 * P27_S, float(_p27_kind().h) * P27_S)

func _p27_rect() -> Rect2:
	var w: = _p27_win()
	var h: = w.size.y + (1.0 + _p27_buff_h()) * P27_S * k
	if _target_is_player():
		h += (_target_btn_h() + 4.0) * k
	return Rect2(w.position, Vector2(w.size.x, h))

func _p27_btn_y() -> float:
	var w: = _p27_win()
	return w.end.y + (1.0 + _p27_buff_h()) * P27_S * k + 4.0 * k

func _p27_gem() -> String:
	match str(target.get("kind", "")):
		"pet", "growth_pet", "horse", "cos", "transport", "mount":
			return "animal"
		"npc", "player", "self":
			return "player"
	if target.get("level") == null:
		return "normal"
	var d: = int(target.level) - level
	if d <= -7: return "weak2"
	if d <= -4: return "weak1"
	if d <= 0: return "normal"
	if d <= 5: return "strong1"
	return "strong2"

func _p27_name_col() -> Color:
	if str(target.get("kind", "")) != "monster" or target.get("level") == null:
		return Color.WHITE
	var d: = int(target.level) - level
	if d <= -7: return Color("#87D2FF")
	if d <= -4: return Color("#A5E0CE")
	if d <= 0: return Color.WHITE
	if d <= 5: return Color("#FFB387")
	return Color("#FF8787")

func _p27_draw() -> void :
	if str(target.get("p_cos", "")) != "":
		p_cos_draw()
		return
	var kd: = _p27_kind()
	var s: = P27_S * k
	var o: = _p27_win().position
	var P: = func(x: float, y: float, w: float, h: float) -> Rect2: return Rect2(o + Vector2(x, y) * s, Vector2(w, h) * s)
	var bg: = _p27_bgtex(str(kd.bg))
	if bg:
		draw_texture_rect(bg, Rect2(o, Vector2(236.0, float(kd.h)) * s), false)
	var kind: = str(target.get("kind", ""))
	var dead: = bool(target.get("dead", false))
	if kind in ["player", "self"]:
		var rm: Texture2D = HdUi.skin("qpt/com_kindred_china16") if str(target.get("race", "")) == "china" else null
		if rm == null and str(target.get("race", "")) == "europe":
			rm = load("res://scripts/ui/party_kit.gd").race_tex("european", 24.0 * s)
		if rm:
			draw_texture_rect(rm, P.call(3.0, 0.0, 24.0, 24.0), false)
	else:
		var gem: = HdUi.skin("tw/tw_gem_" + _p27_gem())
		if gem:
			draw_texture_rect(gem, P.call(8.0, 5.0, 20.0, 20.0), false)
	var fs: = 12.0 * s
	var nm: = str(target.get("name", ""))
	var nb: Rect2 = P.call(34.0, 10.0, 170.0, 12.0)
	UiTheme.text(self, Vector2(nb.position.x, UiTheme.baseline(nb.position.y, nb.size.y, fs)), nm, fs, 
		_p27_name_col() if not dead else UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_LEFT, nb.size.x, true)
	if bool(kd.gauge):
		var mxh: = float(target.get("max_hp", 0.0)) if target.get("max_hp") != null else 0.0
		var f: = 0.0 if dead or mxh <= 0.0 else clampf(float(target.get("hp", 0.0)) / mxh, 0.0, 1.0)
		p29c_gauge(o, s, f)
	if kind == "monster":


		var rar: = str(target.get("rarity", "")).to_lower()
		var lv_s: = ("Lv %d" % int(target.level)) if target.get("level") != null else ""
		var lb: Rect2 = P.call(10.0, 56.0, 50.0, 16.0)
		UiTheme.text(self, Vector2(lb.position.x, UiTheme.baseline(lb.position.y, lb.size.y, fs)), lv_s, fs, Color.WHITE, 400)
		var ic: = HdUi.skin("tw/tw_icon_" + str(P27_RARITY_ICON.get(rar, "normal")))
		if ic:
			draw_texture_rect(ic, P.call(65.0, 54.0, 16.0, 16.0), false)
		var rb: Rect2 = P.call(85.0, 56.0, 140.0, 12.0)
		UiTheme.text(self, Vector2(rb.position.x, UiTheme.baseline(rb.position.y, rb.size.y, fs)), str(P27_RARITY_TEXT.get(rar, "General")) + ("(Party)" if bool(target.get("party", false)) else ""), 
			fs, Color.WHITE, 400, HORIZONTAL_ALIGNMENT_LEFT, rb.size.x, true)

	var y0: = float(kd.h) + 1.0
	var lists: = [p27_good, p27_bad]
	for li in 2:
		var arr: Array = lists[li]
		for i in arr.size():
			var t = arr[i]
			var r: Rect2 = P.call(4.0 + (i % 8) * 23.0, y0 + (i / 8) * 23.0, 20.0, 20.0)
			if t is Texture2D:
				draw_texture_rect(t, r, false)
		if not arr.is_empty():
			y0 += _p27_rows(arr.size()) * 23.0 + 2.0
	if _target_is_player():
		p_tm_draw()





const P29_HP: = "res://assets/ui/tw_orig/tw_hp.png"
var _p29_hp: Texture2D = null

func p29_gauge(o: Vector2, s: float, f: float) -> void :
	if _p29_hp == null and ResourceLoader.exists(P29_HP):
		_p29_hp = load(P29_HP)
	var x0: = roundf(o.x + 14.0 * s)
	var y0: = roundf(o.y + 37.0 * s)
	var w: = roundf(168.0 * s)
	var h: = maxf(1.0, roundf(4.0 * s))
	f = clampf(f, 0.0, 1.0)
	if f <= 0.0:
		return
	if _p29_hp == null:
		draw_rect(Rect2(x0, y0, roundf(w * f), h), Color("#FF3131"))
		return
	draw_texture_rect_region(_p29_hp, Rect2(x0, y0, roundf(w * f), h), Rect2(0.0, 0.0, 168.0 * f, 4.0))





const P29C_HP: = "res://assets/ui/tw_orig/tw_hp_npc.png"
var _p29c_hp: Texture2D = null

func p29c_gauge(o: Vector2, s: float, f: float) -> void :
	if _p29c_hp == null and ResourceLoader.exists(P29C_HP):
		_p29c_hp = load(P29C_HP)
	var x0: = roundf(o.x + 14.0 * s)
	var y0: = roundf(o.y + 37.0 * s)
	var x1: = roundf(o.x + 222.0 * s)
	var h: = maxf(1.0, roundf(o.y + 41.0 * s) - y0)
	f = clampf(f, 0.0, 1.0)
	if f <= 0.0:
		return
	var w: = roundf((x1 - x0) * f)
	if _p29c_hp == null:
		draw_rect(Rect2(x0, y0, w, h), Color("#CD0818"))
		return
	draw_texture_rect_region(_p29c_hp, Rect2(x0, y0, w, h), Rect2(0.0, 0.0, 208.0 * f, 4.0))



static var _p33_kinds: = {}

func p33_never_cancel(gid: String) -> bool:
	if gid == "" or gid.begins_with("status:") or gid == "revive_protection":
		return true
	if _p33_kinds.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_groups.json"))
		if j is Dictionary:
			for k in j:
				if j[k] is Dictionary:
					_p33_kinds[k] = str(j[k].get("kind", ""))
	return str(_p33_kinds.get(gid, "")) in ["debuff", "attack", "nuke"]





const P55_OSKIN: = preload("res://scripts/ui/orig_skin.gd")
const P55_GAP: = 4.0
signal p55_button(id: String)
var _p55_hover: = ""

func p55_inv_rect() -> Rect2:
	var b: = burger_rect()
	return Rect2(b.position.x, b.end.y + P55_GAP * k, b.size.x, b.size.y)

func p55_mall_rect() -> Rect2:
	var r: = p55_inv_rect()
	return Rect2(r.position.x, r.end.y + P55_GAP * k, r.size.x, r.size.y)

func p55_hover_at(pos: Vector2) -> void :
	var h: = ""
	if burger_rect().has_point(pos):
		h = "burger"
	elif p55_inv_rect().has_point(pos):
		h = "p55inv"
	elif p55_mall_rect().has_point(pos):
		h = "p55mall"
	elif p208_chest_rect().has_point(pos):
		h = "p208chest"
	elif p_pvp_rect().has_point(pos):
		h = "pvpbtn"
	if h != _p55_hover:
		_p55_hover = h
		queue_redraw()

func _p55_btn(r: Rect2, key: String, id: String) -> void :
	var st: = "_press" if _press == id else ("_focus" if _p55_hover == id else "")
	var t: Texture2D = P55_OSKIN.tex(key + st)
	if t == null:
		t = P55_OSKIN.tex(key)
	if t == null:
		return
	var ts: = t.get_size()
	var s: = minf(r.size.x / ts.x, r.size.y / ts.y)
	var sz: = ts * s
	draw_texture_rect(t, Rect2(r.get_center() - sz * 0.5, sz), false)

func p55_draw() -> bool:
	_p55_btn(burger_rect(), "underbar/ub_menu_button", "burger")
	_p55_btn(p55_inv_rect(), "mainpopup/main_sysbutton_inventory", "p55inv")
	_p55_btn(p55_mall_rect(), "underbar/ub_mall_button", "p55mall")
	p208_chest_draw()
	p_pvp_draw()
	return true

var _pvp_btn_hooked: = false
var _pvp_btn_tex: = {}
var _pvp_btn_swords: Texture2D = null

func p_pvp_rect() -> Rect2:
	var mm: = minimap_rect()
	return Rect2(mm.position.x - 42.0 * k, 10.0 * k, 36.0 * k, 36.0 * k)

func _p_pvp_hook() -> void :
	if _pvp_btn_hooked:
		return
	var pc = load("res://scripts/pvp_cape.gd").instance
	if pc != null:
		_pvp_btn_hooked = true
		pc.changed.connect( func(): queue_redraw())

func p_pvp_draw() -> void :
	_p_pvp_hook()
	var r: = p_pvp_rect()
	var pc = load("res://scripts/pvp_cape.gd").instance
	var on: bool = pc != null and bool(pc.on)
	var cstr: String = load("res://scripts/pvp_cape.gd").art_key(str(pc.colour)) if on else ""
	var border: = Color(1.0, 1.0, 1.0, 0.72) if (_p55_hover == "pvpbtn" or _press == "pvpbtn") else Color(0.82, 0.68, 0.38, 0.85)
	var fill: = Color(0.055, 0.058, 0.075, 0.90)
	if on:
		match cstr:
			"blue": border = Color8(84, 148, 255); fill = Color(0.08, 0.16, 0.36, 0.94)
			"red": border = Color8(248, 88, 76); fill = Color(0.36, 0.08, 0.08, 0.94)
			"yellow": border = Color8(250, 208, 72); fill = Color(0.36, 0.27, 0.06, 0.94)
			"white": border = Color8(245, 245, 250); fill = Color(0.32, 0.34, 0.38, 0.94)
			"gray": border = Color8(168, 174, 184); fill = Color(0.18, 0.20, 0.24, 0.94)
	UiTheme.rrect(self, r, 6.0 * k, fill, border, maxf(1.2, (1.8 if on else 1.2) * k))
	var drew_icon: = false
	if on and cstr in ["blue", "red", "yellow", "gray", "black"]:
		var tp: = "res://assets/ui/pvp/frpvp_%s.png" % cstr
		if not _pvp_btn_tex.has(tp):
			_pvp_btn_tex[tp] = load(tp) if ResourceLoader.exists(tp) else null
		if _pvp_btn_tex[tp] != null:
			draw_texture_rect(_pvp_btn_tex[tp], r.grow(-6.0 * k), false)
			drew_icon = true
	if not drew_icon:
		if _pvp_btn_swords == null:
			var img: = Image.new()
			var svg: = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\" width=\"24\" height=\"24\"><path d=\"M4 4l11 11M15 4L4 15M18 14l2 2-4 4-2-2M6 14l-2 2 4 4 2-2\" fill=\"none\" stroke=\"#FFFFFF\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>"
			if img.load_svg_from_string(svg, 1.4) == OK:
				_pvp_btn_swords = ImageTexture.create_from_image(img)
		if _pvp_btn_swords != null:
			draw_texture_rect(_pvp_btn_swords, Rect2(r.position.x + 8.0 * k, r.position.y + 4.0 * k, 20.0 * k, 18.0 * k), false)
		UiTheme.text(self, Vector2(r.position.x, r.end.y - 4.0 * k), "PvP", 8.5 * k, Color.WHITE if on else Color8(245, 224, 175), 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)



func p141_other_job() -> bool:
	var jc = load("res://scripts/jobs/job_client.gd").instance
	var ur = UiRoot.instance
	if jc == null or ur == null or ur.main == null or target.get("id") == null:
		return false
	var me: Dictionary = jc.job_of(int(ur.main.self_id), int(ur.main.self_id))
	var him: Dictionary = jc.job_of(int(target.id), int(ur.main.self_id))
	var JCS = load("res://scripts/jobs/job_client.gd")
	return JCS.party_side(me.get("kind", "")) != JCS.party_side(him.get("kind", ""))




const P182_ROW_H: = 32.0

func p182_rect(i: int) -> Rect2:
	if i < 7:
		return _buff_rect(i)
	var j: = i - 7
	var r: = _buff_rect(j % 8)
	r.position.y += (1 + j / 8) * P182_ROW_H * k
	return r

func p182_draw_more() -> void :
	if not buff_more_open or buffs.size() <= 8:
		return
	var first: = p182_rect(7)
	var last: = p182_rect(buffs.size() - 1)
	var bg: = Rect2(_buff_rect(0).position.x - 4.0 * k, first.position.y - 4.0 * k, _buff_rect(7).end.x - _buff_rect(0).position.x + 8.0 * k, 
		last.end.y - first.position.y + 18.0 * k)
	if not HdUi.panel_bg(self, bg, k):
		UiTheme.rrect(self, bg, 4.0 * k, Color(0.03, 0.035, 0.045, 0.85), Color(1, 1, 1, 0.2), k * 0.5)
	for i in range(7, buffs.size()):
		var b: Dictionary = buffs[i]
		var r: = p182_rect(i)
		if b.get("icon"):
			draw_texture_rect(b.icon, r, false, Color(1, 1, 1, 0.38) if bool(b.get("dim", false)) else Color.WHITE)
		else:
			UiTheme.rrect(self, r, 3.0 * k, Color(0.1, 0.1, 0.12, 0.8))
		if not bool(b.get("maintained", false)) and float(b.get("left_s", 0.0)) > 0.0:
			var ls: = float(b.left_s)
			var s: = ("%d" % int(ceil(ls))) if ls < 60.0 else (("%dm" % int(ceil(ls / 60.0))) if ls < 3600.0 else (("%dh" % int(ceil(ls / 3600.0))) if ls < 86400.0 else ("%dd" % int(ceil(ls / 86400.0)))))
			UiTheme.text(self, Vector2(r.position.x, r.end.y + 7.0 * k), s, 8.0 * k, Color8(240, 240, 242), 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)



func p208_chest_rect() -> Rect2:
	var r: = p55_mall_rect()
	return Rect2(r.position.x, r.end.y + P55_GAP * k, r.size.x, r.size.y)

func p208_chest_draw() -> void :
	var st: = "press" if _press == "p208chest" else ("focus" if _p55_hover == "p208chest" else "normal")


	var path: = "res://assets/ui/chest/main_sysbutton_chest_%s@2x.png" % st
	if not ResourceLoader.exists(path):
		path = "res://assets/ui/chest/main_sysbutton_chest_normal@2x.png"
	if not ResourceLoader.exists(path):
		return
	var r: = p208_chest_rect()
	if not p208_tex.has(path):
		p208_tex[path] = load(path)
	var sz: = r.size * 0.88
	r = Rect2(r.get_center() - sz * 0.5, sz)
	draw_texture_rect(p208_tex[path], r, false)
	if load("res://scripts/ui/chest_window.gd").has_new:
		var c: = Vector2(r.end.x - 4.0 * k, r.position.y + 4.0 * k)
		draw_circle(c, 4.5 * k, Color(0.047, 0.04, 0.03))
		draw_circle(c, 3.5 * k, Color("#e2493b"))
var p208_tex: = {}


func p208_item_tap(i: int) -> bool:
	if i < 0 or i >= buffs.size() or not bool((buffs[i] as Dictionary).get("item", false)):
		return false
	var b: Dictionary = buffs[i]
	var tip: Dictionary = b.get("tip", {}) if b.get("tip") is Dictionary else {}
	buff_tip = -1
	if UiRoot.instance != null:
		UiRoot.instance.open_window("buff_cancel", {"gid": str(b.get("gid", "")), "name": str(tip.get("name", "")), "lines": tip.get("lines", [])})
	queue_redraw()
	return true


const P208_BUFF_COLS: = 7
const P208_BUFF_ROW_H: = 27.0


func p208_shown() -> Array:
	var out: Array = []
	for i in buffs.size():
		if (buffs[i] as Dictionary).get("icon") != null:
			out.append(i)
	return out





var p_oneri: = 0
var p_confirm_ch: = -1

func p_load(c: Dictionary) -> int:
	var cap: = float(c.get("hardCap", 0))
	if cap <= 0.0:
		return -1
	var f: = float(c.get("population", 0)) / cap
	return 0 if f < 0.5 else (1 if f < 0.85 else 2)

func p_draw_load(rr: Rect2, c: Dictionary, full: bool) -> void :
	var fs: = 8.0 * k
	var txt: = ""
	var col: = UiTheme.TEXT_DIM
	if full:
		txt = "Full"
	elif int(c.get("id", 0)) == p_oneri:
		txt = "Recommended"
		col = Color8(120, 235, 110)
	else:
		match p_load(c):
			0:
				txt = "Quiet"
				col = Color8(120, 235, 110)
			1:
				txt = "Busy"
				col = Color8(240, 205, 90)
			2:
				txt = "Crowded"
				col = Color8(240, 110, 100)
	if txt == "":
		return
	var w: = UiTheme.text_w(txt, fs, 700)
	UiTheme.text(self, Vector2(rr.end.x - w - 6.0 * k, UiTheme.baseline(rr.position.y, rr.size.y, fs)), txt, fs, col, 700)







const P_PCM_COLS: = 2
const P_PCM_GAP: = 3.0
const P_PCM_H: = 17.0
const P_PCM_ROW: = 20.0
const P_PCM_FS: = 8.5

func p_pcm_on() -> bool:
	return OS.has_feature("pc")

func p_pcm_h() -> float:
	return P_PCM_ROW * ceilf(_target_actions().size() / float(P_PCM_COLS))

func p_pcm_frame_w() -> float:
	if _p27_ok():
		return _p27_win().size.x
	return target_rect().size.x

func p_pcm_w() -> float:
	return (p_pcm_frame_w() - P_PCM_GAP * k * (P_PCM_COLS - 1)) / float(P_PCM_COLS)

func p_pcm_fs() -> float:
	if not p_pcm_on():
		return 9.0 * k
	var fs: = P_PCM_FS * k
	var widest: = 0.0
	for a in _target_actions():
		widest = maxf(widest, UiTheme.text_w(str(a[1]), fs, 700))
	var room: = p_pcm_w() - 8.0 * k
	return fs if widest <= room or widest <= 0.0 else fs * room / widest

func p_pcm_rects(tr: Rect2, ay: float) -> Array:
	var out: = []
	var acts: = _target_actions()
	var w: = p_pcm_w()
	var g: = P_PCM_GAP * k
	var x0: = tr.get_center().x - p_pcm_frame_w() * 0.5
	var last_row: = (acts.size() - 1) / P_PCM_COLS
	for i in acts.size():
		var row: = i / P_PCM_COLS
		var x: = x0 + (i % P_PCM_COLS) * (w + g)
		if row == last_row and acts.size() % P_PCM_COLS != 0:
			x = tr.get_center().x - w * 0.5
		out.append([str(acts[i][0]), Rect2(x, ay + row * P_PCM_ROW * k, w, P_PCM_H * k)])
	return out








const P_COS_TEX: = {"transport": "res://assets/ui/tw_orig/hd/tw_frame_cos_196x51@4x.png", "pet": "res://assets/ui/tw_orig/hd/tw_frame_small_236x35@4x.png", 
	"gem": "res://assets/ui/tw_orig/hd/tw_gem_animal@4x.png", "hp": "res://assets/ui/tw_orig/hd/tw_hp@4x.png"}
var _p_cos_tex: = {}

func p_cos_t(k: String) -> Texture2D:
	if not _p_cos_tex.has(k):
		_p_cos_tex[k] = load(P_COS_TEX[k]) if ResourceLoader.exists(P_COS_TEX[k]) else null
	return _p_cos_tex[k]


func p_cos_3slice(tex: Texture2D, dst: Rect2, l: float, r: float, s: float) -> void :
	var ts: = tex.get_size()
	var L: = l * 4.0
	var R: = r * 4.0
	var dl: = roundf(l * s)
	var dr: = roundf(r * s)
	if dst.size.x <= dl + dr:
		draw_texture_rect(tex, dst, false)
		return
	draw_texture_rect_region(tex, Rect2(dst.position, Vector2(dl, dst.size.y)), Rect2(0, 0, L, ts.y))
	draw_texture_rect_region(tex, Rect2(dst.position + Vector2(dl, 0), Vector2(dst.size.x - dl - dr, dst.size.y)), Rect2(L, 0, ts.x - L - R, ts.y))
	draw_texture_rect_region(tex, Rect2(Vector2(dst.end.x - dr, dst.position.y), Vector2(dr, dst.size.y)), Rect2(ts.x - R, 0, R, ts.y))

func p_cos_draw() -> void :
	var kd: = _p27_kind()
	var pet: = str(target.get("p_cos", "")) == "pet"
	var s: = P27_S * k
	var o: = _p27_win().position
	var P: = func(x: float, y: float, w: float, h: float) -> Rect2: return Rect2(o + Vector2(x, y) * s, Vector2(w, h) * s)
	var fr: = p_cos_t("pet" if pet else "transport")
	if fr:
		p_cos_3slice(fr, Rect2(o, Vector2(236.0, float(kd.h)) * s), 40.0, 32.0, s)
	var gem: = p_cos_t("gem")
	if gem:
		draw_texture_rect(gem, P.call(8.0, 5.0, 20.0, 20.0), false)
	var dead: = bool(target.get("dead", false))
	var fs: = 12.0 * s
	var nb: Rect2 = P.call(34.0, 10.0, 162.0 if pet else 177.0, 12.0)
	UiTheme.text(self, Vector2(nb.position.x, UiTheme.baseline(nb.position.y, nb.size.y, fs)), str(target.get("name", "")), fs, 
		Color.WHITE if not dead else UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, nb.size.x, true)
	if bool(kd.gauge):
		var mxh: = float(target.get("max_hp", 0.0)) if target.get("max_hp") != null else 0.0
		var f: = 0.0 if dead or mxh <= 0.0 else clampf(float(target.get("hp", 0.0)) / mxh, 0.0, 1.0)
		var hp: = p_cos_t("hp")
		var gr: Rect2 = P.call(14.0, 37.0, 208.0, 4.0)
		var w: = roundf(gr.size.x * f)
		if f > 0.0 and hp != null:
			p_cos_3slice(hp, Rect2(gr.position.round(), Vector2(w, maxf(1.0, roundf(gr.size.y)))), 2.0, 2.0, s)
		elif f > 0.0:
			draw_rect(Rect2(gr.position, Vector2(w, gr.size.y)), Color("#FF3131"))
	var y0: = float(kd.h) + 1.0
	var lists: = [p27_good, p27_bad]
	for li in 2:
		var arr: Array = lists[li]
		for i in arr.size():
			var t = arr[i]
			var r: Rect2 = P.call(4.0 + (i % 8) * 23.0, y0 + (i / 8) * 23.0, 20.0, 20.0)
			if t is Texture2D:
				draw_texture_rect(t, r, false)
		if not arr.is_empty():
			y0 += _p27_rows(arr.size()) * 23.0 + 2.0








const P_TM_BTN: = 16.0
const P_TM_W: = 72.0
const P_TM_H: = 16.0
const P_TM_GAP: = 3.0
const P_TM_FS: = 8.5
var p_tm_open: = false
var p_tm_tid: = -1

func p_tm_on() -> bool:
	return true

func p_tm_phone() -> bool:
	return not OS.has_feature("pc")

func p_tm_step() -> float:
	return (26.0 if p_tm_phone() else 20.0)

func p_tm_frame() -> Rect2:
	return _p27_win() if _p27_ok() else target_rect()

func p_tm_is_friend() -> bool:
	var nm: = str(target.get("name", "")).to_lower()
	if nm == "":
		return false
	var SW = load("res://scripts/ui/social_window.gd")
	for f in SW.friends:
		if f is Dictionary and str(f.get("name", "")).to_lower() == nm:
			return true
	return false

func p_tm_btn_rect() -> Rect2:
	var fr: = p_tm_frame()
	return Rect2(fr.end.x + 3.0 * k, fr.position.y + 3.0 * k, P_TM_BTN * k, P_TM_BTN * k)


func p_tm_rects() -> Array:
	if p_tm_open and int(target.get("id", -1)) != p_tm_tid:
		p_tm_open = false
	var br: = p_tm_btn_rect()
	var out: = [["tmenu", br]]
	if not p_tm_open:
		return out
	var acts: = _target_actions()
	var cells: Array = []
	var row: = 0
	var col: = 0
	for a in acts:
		var id: = str(a[0])
		var want_row: int = int({"whisper": 0, "trade": 0, "party": 1, "friend": 1, "trace": 2, "guild": 2}.get(id, 3))
		if want_row != row:
			row = want_row
			col = 0
		cells.append([id, col, row])
		col += 1
		if col > 1:
			col = 0
			row += 1
	var rows_used: = {}
	for c in cells:
		rows_used[int(c[2])] = true
	var keys: Array = rows_used.keys()
	keys.sort()
	var w: = P_TM_W * k
	var h: = P_TM_H * k
	var g: = P_TM_GAP * k
	var fr: = p_tm_frame()
	var x0: = fr.position.x
	var y0: = p_tm_below_y()
	for c in cells:
		var ri: = keys.find(int(c[2]))
		out.append([str(c[0]), Rect2(x0 + int(c[1]) * (w + g), y0 + ri * p_tm_step() * k, w, h)])
	return out

func p_tm_label(id: String) -> String:
	for t in _target_actions():
		if str(t[0]) == id:
			return str(t[1])
	return ""

func p_tm_draw() -> void :
	var OSk_ = load("res://scripts/ui/orig_skin.gd")
	var fs: = P_TM_FS * k
	for a in p_tm_rects():
		var id: = str(a[0])
		var r: Rect2 = a[1]
		var st: = "press" if _press == "t:" + id or (id == "tmenu" and p_tm_open) else ""
		var lab: = "" if id == "tmenu" else p_tm_label(id)
		var f2: = fs
		while f2 > 6.0 * k and lab != "" and UiTheme.text_w(lab, f2, 700) > r.size.x - 6.0 * k:
			f2 -= 0.5 * k
		if not OSk_.button(self, r, lab, st, f2):
			UiTheme.rrect(self, r, 3.0 * k, UiTheme.BG_BTN if st == "" else Color(0.2, 0.2, 0.22), UiTheme.LINE, k * 0.5)
			if lab != "":
				UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, f2)), lab, f2, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if id == "tmenu":
			var c: = r.get_center()
			for i in 3:
				draw_rect(Rect2(c.x - 4.0 * k, c.y + (i - 1) * 3.0 * k - 0.6 * k, 8.0 * k, 1.2 * k), Color(1, 1, 1, 0.92))


func p_tm_hit(pos: Vector2) -> String:
	var best: = ""
	var bd: = INF
	var ph: = p_tm_phone()
	for a in p_tm_rects():
		var r: Rect2 = a[1]
		var gx: = (3.0 if ph else 1.0) * k
		var gy: = ((p_tm_step() - P_TM_H) * 0.5 + 0.5 if ph else 1.5) * k
		if str(a[0]) == "tmenu":
			var s: = maxf(r.size.x, (36.0 if ph else 20.0) * k)
			r = Rect2(r.get_center() - Vector2(s, s) * 0.5, Vector2(s, s))
			gx = 0.0
			gy = 0.0
		if r.grow_individual(gx, gy, gx, gy).has_point(pos):
			var d: = r.get_center().distance_squared_to(pos)
			if d < bd:
				bd = d
				best = str(a[0])
	return best


func p_tm_cover_rect() -> Rect2:
	var r: = target_rect()
	if _target_is_player():
		for a in p_tm_rects():
			r = r.merge(a[1])
	return r

func p_tm_on_joy(ev: InputEvent) -> bool:
	var ml = get_tree().root.get_node_or_null("Main") if is_inside_tree() else null
	var hd = ml.get("hud") if ml != null else null
	if hd == null or not is_instance_valid(hd) or not hd.has_method("p_joy_on") or not hd.p_joy_on():
		return false
	var lp: Vector2 = (hd as CanvasItem).make_input_local(ev).position
	var jr: Rect2 = hd._joy_rect()
	if jr.grow(jr.size.x * 0.25).has_point(lp):
		return true
	return hd.has_method("p_jz_rect") and (hd.p_jz_rect() as Rect2).has_point(lp)

func _input(ev: InputEvent) -> void :
	if not p_tm_open or not (ev is InputEventScreenTouch) or not ev.pressed:
		return
	if not _target_is_player():
		p_tm_open = false
		return
	var lp: Vector2 = make_input_local(ev).position
	if p_tm_hit(lp) != "":
		return
	if p_tm_on_joy(ev):
		return
	p_tm_open = false
	queue_redraw()




func p_tm_below_y() -> float:
	if _p27_ok():
		return _p27_btn_y()
	return target_rect().end.y + 2.0 * k
