extends Control
const ChatFmt: = preload("res://scripts/ui/chat_format.gd")
const BerserkScript: = preload("res://scripts/berserk.gd")
const HwanGauge: = preload("res://scripts/ui/hwan_gauge.gd")
const PlayerFrame: = preload("res://scripts/ui/player_frame_orig.gd")
const OSkin: = preload("res://scripts/ui/orig_skin.gd")











signal attack_pressed
signal slot_pressed(page: int, row: int, idx: int)
signal quick_cleared(idx: int)
var page_weapon: = {}
signal menu_pressed
signal page_changed(page: int)
signal chat_pressed


const GOLD: = Color8(215, 215, 218)
const GOLD_ON: = Color8(255, 255, 255)
const RING_BG: = Color(10 / 255.0, 10 / 255.0, 10 / 255.0, 0.82)

var joy_vec: = Vector2.ZERO
var page: = 0
var hp: = 0.0
var max_hp: = 1.0
var mp: = 0.0
var max_mp: = 1.0
var level: = 1
var cname: = ""
var exp_pct: = 0.0
var channel_text: = ""
var hwan: = 0
var mounted: = false
var _gauge: Control
var _devil_btn: Control

var _joy_idx: = -1
var _joy_center: = Vector2.ZERO
var _joy_knob: = Vector2.ZERO
var _buttons: Array = []
var _font: Font

const PW: = 1132.0
const PH: = 631.0


const F_ROW: = [[810.5, 380.5], [877.0, 380.5], [939.5, 379.5], [1005.0, 382.5]]
const Q_ROW: = [[779.0, 441.0], [839.0, 443.0], [902.0, 440.0], [967.0, 440.0]]
const S_ROW2: = [[750.0, 503.5], [816.0, 503.5], [881.0, 503.5], [946.5, 503.5]]

const S_ROW1: = [[776.0, 573.5], [842.0, 573.5], [907.0, 573.5], [973.0, 573.5]]
const ATK: = [1063.5, 555.0, 47.5]





const HWAN: = [1086.0, 462.0, 30.0]
const DEVIL: = [1086.0, 386.0, 30.0]
const JOY: = [167.5, 503.0, 78.0, 24.5]
const RIM: = Color8(235, 235, 238)
const DISC: = Color(10 / 255.0, 12 / 255.0, 16 / 255.0, 0.92)
const DISC_SKILL: = Color8(30, 40, 60, 235)
const DISC_ON: = Color8(78, 78, 84, 240)

const RIM_SOFT: = Color(1, 1, 1, 0.55)
const RIM_EMPTY: = Color(1, 1, 1, 0.16)
const RIM_EMPTY_P: = Color(1, 1, 1, 0.4)
const DISC_EMPTY: = Color(0.04, 0.047, 0.063, 0.32)

const BUBBLE: = [385.0, 567.0, 17.0]

var skills: = {}
var ammo: = {}
var quick: = {}
var chat_lines: Array = []
var cooldowns: = {}
var chat_visible: = true
var battery: = -1
var bridge: = false

var vis: = {"joy": true, "combat": true, "chat": true, "exp": true}

func _k() -> float:
	if UiTheme.p40_tablet(get_viewport()):
		return UiTheme.p40_fit_k(get_viewport()) * 360.0 / PH
	return get_viewport_rect().size.y / PH


func _pr(x: float, y: float) -> Vector2:
	var s: = get_viewport_rect().size
	return Vector2(s.x - (PW - x) * _k(), s.y - (PH - y) * _k())

func _pl(x: float, y: float) -> Vector2:
	var s: = get_viewport_rect().size
	return Vector2(x * _k(), s.y - (PH - y) * _k())

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_buttons = [[Rect2(0.945, 0.028, 0.045, 0.1), "menu", 0]]
	_gauge = HwanGauge.new()
	_gauge.hud = self
	add_child(_gauge)
	_devil_btn = load("res://scripts/ui/devil_button.gd").new()
	_devil_btn.hud = self
	add_child(_devil_btn)



	_cd_layer = Control.new()
	_cd_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cd_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_layer.draw.connect(_draw_cd)
	add_child(_cd_layer)
	p_ro_setup()


func hwan_disc() -> Array:
	return [_pr(HWAN[0], HWAN[1]), HWAN[2] * _k()]

func devil_disc() -> Array:
	return [_pr(DEVIL[0], DEVIL[1]), DEVIL[2] * _k()]


func _discs() -> Array:
	var out: Array = []
	out.append([_pr(ATK[0], ATK[1]), ATK[2] * _k(), "attack", 0])
	if _gauge != null and _gauge.is_shown():
		out.append([_pr(HWAN[0], HWAN[1]), HWAN[2] * _k(), "hwan", 0])
	if _devil_btn != null and _devil_btn.is_shown():
		out.append([_pr(DEVIL[0], DEVIL[1]), DEVIL[2] * _k(), "devil", 0])
	if _devil_btn != null and _devil_btn.has_method("ignore_shown") and _devil_btn.ignore_shown():
		out.append([_pr(P168_IGN[0], P168_IGN[1]), P168_IGN[2] * _k(), "devil_ign", 0])
	for i in 4:
		out.append([_pr(F_ROW[i][0], F_ROW[i][1]), 27.0 * _k(), "page", i])
		out.append([_pr(Q_ROW[i][0], Q_ROW[i][1]), Q_R * _k(), "quick", i])
		out.append([_pr(S_ROW2[i][0], S_ROW2[i][1]), S_R * _k(), "skill", i + 1])
		out.append([_pr(S_ROW1[i][0], S_ROW1[i][1]), S_R * _k(), "skill", i + 5])
	_p23c_discs(out)
	return out



func slot_targets() -> Array:
	var out: Array = []
	var p212_ur = UiRoot.instance
	if p_pcbar_on():
		out = pcx_bar.targets()
		if p212_ur != null and p212_ur.get("p212_sbar") != null and is_instance_valid(p212_ur.p212_sbar):
			out.append_array(p212_ur.p212_sbar.targets())
		return out
	for d in _discs():
		if d[2] == "skill":
			out.append([d[0], d[1], 0, int(d[3])])
		elif d[2] == "quick":
			out.append([d[0], d[1], 1, int(d[3])])
	if p212_ur != null and p212_ur.get("p212_sbar") != null and is_instance_valid(p212_ur.p212_sbar):
		out.append_array(p212_ur.p212_sbar.targets())
	return out


func slot_at(pos: Vector2) -> Array:
	for t in slot_targets():
		if (t[0] as Vector2).distance_to(pos) <= float(t[1]) + 4.0:
			return [page, int(t[2]), int(t[3])]
	return []

func _px(r: Rect2) -> Rect2:
	var s: = get_viewport_rect().size
	return Rect2(r.position * s, r.size * s)

func _joy_rect() -> Rect2:
	var c: = _pl(JOY[0], JOY[1])
	var r: float = JOY[2] * _k()
	return Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)

func _input(ev: InputEvent) -> void :
	var gate: UiRoot = UiRoot.instance


	if not is_visible_in_tree() or (gate != null and not gate.top.visible):
		if _joy_idx != -1:
			_joy_idx = -1
			joy_vec = Vector2.ZERO
		return
	if gate != null and (ev is InputEventScreenTouch or ev is InputEventScreenDrag) and ev.index != _joy_idx:
		if (ev is InputEventScreenTouch and ev.pressed and gate.captures(ev.position)) or gate.owns(ev.index):
			return
	if ev is InputEventScreenTouch:
		_p23e_last_idx = ev.index
		if ev.pressed:
			p23c_block.erase(ev.index)
		else:
			p_seen.erase(ev.index)
		if not ev.pressed and p23e_down and ev.index == p23e_idx:
			p23e_down = false
		if not ev.pressed and _p23f_keys.has(ev.index):
			_p23f().release(str(_p23f_keys[ev.index]))
			_p23f_keys.erase(ev.index)
			queue_redraw()
		if ev.pressed:
			p_seen[ev.index] = true


			var jr: = _joy_rect()
			if p_joy_on() and _joy_idx == -1 and jr.get_center().distance_to(ev.position) <= jr.size.x * 0.5:
				_joy_idx = ev.index
				_joy_center = jr.get_center()
				_update_knob(ev.position)
				get_viewport().set_input_as_handled()
				return
			for d in (_discs() if vis.combat and not p_pcbar_on() else (p_pc_discs() if vis.combat else [])):
				if (d[0] as Vector2).distance_to(ev.position) <= float(d[1]) + 4.0:
					_press_disc(d)
					get_viewport().set_input_as_handled()
					return
			var bb: = _bubble()
			if vis.chat and chat_visible and ((bb[0] as Vector2).distance_to(ev.position) <= float(bb[1]) + 6.0
					or ( not chat_lines.is_empty() and _chat_rect().has_point(ev.position))):
				chat_pressed.emit()
				get_viewport().set_input_as_handled()
				return
			for b in ([] if bridge else _buttons):
				var r: = _px(b[0])
				if r.grow(6).has_point(ev.position):
					_press(b)
					get_viewport().set_input_as_handled()
					return




			if p_jz_take(ev):
				return
			if p23c_consumes(ev.position):
				p23c_block[ev.index] = true
				return
		elif ev.index == _joy_idx:
			p_seen.erase(ev.index)


			_joy_idx = -1
			joy_vec = Vector2.ZERO
			queue_redraw()
		elif not _quick_hold.is_empty() or not _page_hold.is_empty():
			_page_hold = {}
			if not _quick_hold.is_empty():
				_quick_release()
	elif ev is InputEventScreenDrag and ev.index == _joy_idx:
		_update_knob(ev.position)
		get_viewport().set_input_as_handled()
	elif ev is InputEventScreenDrag and _joy_idx == -1 and p_joy_on() and _joy_rect().grow(_joy_rect().size.x * 0.25).has_point(ev.position)\
	and not (gate != null and gate.owns(ev.index)) and not p_seen.has(ev.index):


		_joy_idx = ev.index
		_joy_center = _joy_rect().get_center()
		_update_knob(ev.position)
		get_viewport().set_input_as_handled()

func _press_disc(d: Array) -> void :
	if str(d[2]) in ["attack", "skill", "quick", "hwan", "devil"] and UiRoot.instance != null and UiRoot.instance.stall_block():
		return
	_p23f_press(d)
	match d[2]:
		"attack":
			p23e_down = true
			p23e_idx = _p23e_last_idx
			attack_pressed.emit()
		"hwan":
			if BerserkScript.instance != null:
				BerserkScript.instance.tap()
		"devil":
			if _devil_btn != null and _devil_btn.devil != null:
				_devil_btn.devil.tap()
		"devil_ign":
			if _devil_btn != null and _devil_btn.devil != null:
				_devil_btn.devil.ignore_tap()
		"page":
			page = int(d[3])
			page_changed.emit(page)
			p282_hold_page(int(d[3]))
		"skill": slot_pressed.emit(page, 0, int(d[3]))
		"sc": p23c_shortcut.emit(str(d[3]))
		"quick":

			_quick_hold = {"slot": int(d[3]), "t": Time.get_ticks_msec(), "done": false}
			var hold: = _quick_hold
			get_tree().create_timer(QUICK_HOLD_MS / 1000.0).timeout.connect( func():
				if _quick_hold == hold and not bool(hold.done):
					hold.done = true
					_quick_hold = {}
					quick_cleared.emit(int(hold.slot)))
	queue_redraw()

const QUICK_HOLD_MS: = 600.0
var _quick_hold: = {}
var _page_hold: = {}
func _quick_release() -> void :
	if _quick_hold.is_empty() or bool(_quick_hold.done):
		_quick_hold = {}
		return
	var n: = int(_quick_hold.slot)
	_quick_hold = {}
	slot_pressed.emit(page, 1, n)

func _chat_rect() -> Rect2:
	var s: = get_viewport_rect().size
	var k: = _k()
	var n: = mini(4, chat_lines.size())
	var yb: = s.y - (PH - 586.0) * k
	return Rect2(p_chat_x(s), yb - n * 24.0 * k, p40_chat_w(s, k), n * 24.0 * k)

func _update_knob(p: Vector2) -> void :
	var rad: = _joy_rect().size.y * 0.5
	var d: = p - _joy_center


	if d.length() > rad:
		d = d.normalized() * rad
	_joy_knob = _joy_center + d
	joy_vec = d / rad
	if p_joy_layer != null and not bridge:
		p_joy_layer.queue_redraw()
	else:
		queue_redraw()

func _press(b: Array) -> void :
	match b[1]:
		"menu": menu_pressed.emit()
		"attack": attack_pressed.emit()
		"page":
			page = int(b[2])
			page_changed.emit(page)
		"slot": slot_pressed.emit(page, b[2][0], b[2][1])
	queue_redraw()

func set_vitals(p_hp: float, p_max_hp: float, p_mp: float, p_max_mp: float) -> void :
	if p_hp != hp or p_max_hp != max_hp or p_mp != mp or p_max_mp != max_mp:
		hp = p_hp
		max_hp = maxf(1.0, p_max_hp)
		mp = p_mp
		max_mp = maxf(1.0, p_max_mp)
		if p_vit_use():
			p_vit_layer.queue_redraw()
		else:
			queue_redraw()

func _ring(r: Rect2, bg: Color, border: = GOLD, width: = 2.0) -> void :
	var c: = r.get_center()
	var rad: = minf(r.size.x, r.size.y) * 0.5
	draw_circle(c, rad, bg)
	draw_arc(c, rad - width * 0.5, 0.0, TAU, 48, border, width, true)

func _panel(r: Rect2, bg: Color, radius: float) -> void :
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, r)

func _text(pos: Vector2, s: String, size: int, col: Color, center: = false) -> void :
	var w: = _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p: = pos - Vector2(w * 0.5, 0) if center else pos
	draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.8))
	draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw() -> void :
	var _t0: = Time.get_ticks_usec()
	if _gauge != null:
		if _gauge.berserk == null and BerserkScript.instance != null:
			_gauge.bind(BerserkScript.instance)
		_gauge.sync()
	if _devil_btn != null:
		if _devil_btn.devil == null and UiRoot.instance != null and UiRoot.instance.devil != null:
			_devil_btn.bind(UiRoot.instance.devil)
		_devil_btn.sync()
	_draw_all()
	Bench.padd("hud_draw", Time.get_ticks_usec() - _t0)

func _draw_all() -> void :
	var set_: = ""
	for it in _cd_items(0):
		set_ += "%d|" % it[3]
	_cd_set = set_
	if _cd_layer != null:
		_cd_layer.queue_redraw()
	var s: = get_viewport_rect().size
	var fs: = int(s.y * 0.028)
	if bridge:
		_draw_bottom(s)
		return
	_draw_top(s, fs)
	_draw_bottom(s)

func _draw_top(s: Vector2, fs: int) -> void :



	var cf: = _px(Rect2(0.007, 0.017, 0.22, 0.117))
	var pf_s: = cf.size.y / PlayerFrame.H
	if p_vit_use():
		p_vit_layer.queue_redraw()
		_draw_top_rest(s, fs)
		return
	if PlayerFrame.draw(self, cf.position, pf_s, {"name": cname, "level": level, "hp": hp, "max_hp": max_hp, 
			"mp": mp, "max_mp": max_mp, "hwan": hwan}):
		_draw_top_rest(s, fs)
		return
	_panel(cf, Color(10 / 255.0, 12 / 255.0, 16 / 255.0, 0.42), s.y * 0.028)
	_ring(_px(Rect2(0.016, 0.036, 0.035, 0.078)), Color(0.1, 0.08, 0.06, 0.9))
	var tx: = cf.position.x + cf.size.x * 0.3
	_text(Vector2(tx, cf.position.y + cf.size.y * 0.32), "%s  Lv %d" % [cname, level], fs, Color8(235, 235, 238))
	var bw: = cf.size.x * 0.64
	var bh: = cf.size.y * 0.2
	var by: = cf.position.y + cf.size.y * 0.45
	draw_rect(Rect2(tx, by, bw, bh), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(tx, by, bw * clampf(hp / max_hp, 0, 1), bh), Color8(200, 45, 45))
	_text(Vector2(tx + bw * 0.5, by + bh * 0.85), "%d / %d" % [hp, max_hp], int(fs * 0.8), Color.WHITE, true)
	by += bh * 1.15
	draw_rect(Rect2(tx, by, bw, bh), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(tx, by, bw * clampf(mp / max_mp, 0, 1), bh), Color8(50, 95, 215))
	_text(Vector2(tx + bw * 0.5, by + bh * 0.85), "%d / %d" % [mp, max_mp], int(fs * 0.8), Color.WHITE, true)
	_draw_top_rest(s, fs)

func _draw_top_rest(s: Vector2, fs: int) -> void :

	_ring(_px(Rect2(0.835, 0.06, 0.1, 0.222)), Color(0.05, 0.07, 0.05, 0.75), GOLD, 3.0)
	var mb: = _px(Rect2(0.945, 0.028, 0.045, 0.1))
	if not bridge:
		_panel(mb, Color(10 / 255.0, 12 / 255.0, 16 / 255.0, 0.82), s.y * 0.033)
		for i in 3:
			var yy: = mb.position.y + mb.size.y * (0.32 + 0.18 * i)
			draw_line(Vector2(mb.position.x + mb.size.x * 0.25, yy), Vector2(mb.position.x + mb.size.x * 0.75, yy), GOLD, 2.0)
	if channel_text != "" and not bridge:
		var cp: = _px(Rect2(0.837, 0.428, 0.108, 0.049))
		_panel(cp, Color(10 / 255.0, 12 / 255.0, 16 / 255.0, 0.62), cp.size.y * 0.5)
		_text(cp.get_center() + Vector2(0, fs * 0.35), channel_text, int(fs * 0.8), Color.WHITE, true)

func _draw_bottom(s: Vector2) -> void :

	var k: = _k()
	var jc: = _pl(JOY[0], JOY[1])
	var jr: float = JOY[2] * k
	if p_joy_on():
		if p_joy_use():
			p_joy_layer.queue_redraw()
		else:
			_draw_joy(jc, jr, k)
	elif p_joy_layer != null:
		p_joy_layer.queue_redraw()
	var lf: = int(18.0 * k)
	if vis.combat and not p_pcbar_on():
		_draw_cluster(lf)
	elif vis.combat:
		p_pc_draw_sc()
	_draw_chat_exp(s, k, lf)

func _draw_joy(jc: Vector2, jr: float, k: float) -> void :

	var bc: = _joy_center if _joy_idx != -1 else jc
	draw_circle(bc, jr, Color(0, 0, 0, 0.26))
	draw_arc(bc, jr - 2.0 * k, 0, TAU, 72, Color(1, 1, 1, 0.08), 3.0 * k, true)
	draw_arc(bc, jr, 0, TAU, 72, Color(1, 1, 1, 0.34), maxf(1.0, 1.4 * k), true)
	var kp: = _joy_knob if _joy_idx != -1 else jc
	draw_circle(kp, JOY[3] * k, Color(0, 0, 0, 0.28))
	draw_arc(kp, JOY[3] * k, 0, TAU, 40, Color(1, 1, 1, 0.5), maxf(1.0, 1.4 * k), true)

func _draw_cluster(lf: int) -> void :
	for d in _discs():
		var c: Vector2 = d[0]
		var r: float = d[1]
		var pk: = "%s:%s" % [str(d[2]), str(d[3])]
		var xf: Array = _p23f().xform(pk, r)
		var p23f_on: bool = float(xf[0]) != 1.0 or float(xf[1]) != 0.0
		if p23f_on:
			draw_set_transform(c * (1.0 - float(xf[0])) + Vector2(float(xf[1]), 0.0), 0.0, Vector2(float(xf[0]), float(xf[0])))
		match d[2]:
			"attack":

				var aa: = 0.42 if mounted or p49_cc else 1.0

				var atex = _p23e_tex(p23e_state)
				if atex != null:
					draw_texture_rect(atex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, aa))
				else:
					draw_circle(c, r, Color(DISC, DISC.a * aa))
					draw_arc(c, r - 1.0, 0, TAU, 64, Color(RIM_SOFT, RIM_SOFT.a * aa), 2.0, true)
				if not ammo.is_empty():

					var q: = int(ammo.get("qty", 0))
					var qs: = str(q)
					var fs: = int(lf * 0.72)
					var isz: = r * 0.34
					var qw: = _font.get_string_size(qs, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
					var x0: = c.x - (isz + 3.0 + qw) * 0.5
					var yc: = c.y + r * 0.42
					if ammo.get("icon") is Texture2D:
						draw_texture_rect(ammo.icon, Rect2(x0, yc - isz * 0.5, isz, isz), false, Color(1, 1, 1, aa))
					var qc: = Color8(235, 90, 80) if q <= 0 else (Color8(255, 160, 150) if bool(ammo.get("low", false)) else Color.WHITE)
					_text(Vector2(x0 + isz + 3.0, yc + fs * 0.36), qs, fs, Color(qc, aa))
			"hwan", "devil", "devil_ign":
				pass
			"sc":
				_p23c_draw_sc(c, r, str(d[3]))
			"page":

				var on: bool = int(d[3]) == page
				draw_circle(c, r, DISC_ON if on else DISC)
				var wt = page_weapon.get(int(d[3]))
				if wt is Texture2D:
					_icon_circle(wt, c, r - 1.0, Color(1, 1, 1, 1.0 if on else 0.8))
				draw_arc(c, r - 0.75, 0, TAU, 48, Color(1, 1, 1, 0.9) if on else RIM_EMPTY_P, 2.0 if on else 1.5, true)
				var fl: = int(lf * 0.72)
				_text(c + Vector2(0, - r - 5.0 * _k()), "F%d" % (int(d[3]) + 1), fl, RIM if on else Color(RIM, 0.75), true)
			"skill":
				var sk = skills.get("%d:%d" % [page, int(d[3])])
				if sk:
					draw_circle(c, r, DISC_SKILL)
					if sk.get("icon"):
						_icon_circle(sk.icon, c, r - 1.0)
					if bool(sk.get("missing", false)):
						draw_circle(c, r, Color(0, 0, 0, 0.6))
					if (mounted or p49_cc) and sk.get("entry") is Dictionary and str(sk.entry.get("kind", "")) == "skill":
						draw_circle(c, r, Color(0, 0, 0, 0.58))
				else:
					draw_circle(c, r, DISC_EMPTY)
					_text(c + Vector2(0, lf * 0.35), "+", lf, Color(RIM, 0.32), true)
				var rem: float = _cd_left(sk) if sk is Dictionary else 0.0
				if rem <= 0.0:
					draw_arc(c, r - 0.75, 0, TAU, 48, RIM_SOFT if sk else RIM_EMPTY, 1.5 if sk else 1.0, true)
			"quick":
				var q = quick.get(int(d[3]))
				var filled: bool = q != null and q.get("icon") != null
				draw_circle(c, r, DISC if filled else DISC_EMPTY)
				if filled:
					_icon_circle(q.icon, c, r - 1.0)
					if bool(q.get("missing", false)):
						draw_circle(c, r, Color(0, 0, 0, 0.6))
					_text(c + Vector2(r * 0.2, r * 0.9), str(q.get("count", "")), int(lf * 0.7), Color.WHITE)
				else:
					_text(c + Vector2(0, lf * 0.35), "+", lf, Color(RIM, 0.32), true)
				draw_arc(c, r - 0.75, 0, TAU, 40, RIM_SOFT if filled else RIM_EMPTY, 1.5 if filled else 1.0, true)
		if p23f_on:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_p23f().draw_rings(self, pk, c + Vector2(float(xf[1]), 0.0), r, _k())

func _cd_left(sk: Dictionary) -> float:
	var e = sk.get("entry")
	if not (e is Dictionary) or str(e.get("kind", "")) != "skill":
		return 0.0
	return float(cooldowns.get(str(e.get("groupId", "")), 0.0)) - Time.get_ticks_msec()

var _cd_layer: Control
var _cd_sig: = ""
var _cd_set: = ""


func _cd_items(lf: int) -> Array:
	var out: Array = []
	if not vis.combat:
		return out
	var IC = load("res://scripts/ui/item_cd.gd")
	var ic_on: bool = IC.any_active()
	for d in _discs():
		if d[2] == "quick":

			var q = quick.get(int(d[3]))
			if ic_on and q is Dictionary and q.get("itemId") != null:
				var qs: Array = IC.state_of(q.itemId)
				if float(qs[0]) > 0.0:
					out.append([d[0], d[1], "", 100 + int(d[3]), qs])
			continue
		if d[2] != "skill":
			continue
		var sk = skills.get("%d:%d" % [page, int(d[3])])
		if ic_on and sk is Dictionary and sk.get("entry") is Dictionary and str(sk.entry.get("kind", "")) == "item":
			var ss: Array = IC.state_of(sk.entry.get("itemDefId"))
			if float(ss[0]) > 0.0:
				out.append([d[0], d[1], "", int(d[3]), ss])
			continue
		var rem: float = _cd_left(sk) if sk is Dictionary else 0.0
		if rem > 0.0:
			out.append([d[0], d[1], ("%.0f" if rem > 10000.0 else "%.1f") % (rem / 1000.0), int(d[3])])
	return out


func _draw_cd() -> void :
	if p_pcbar_on():
		return
	var lf: = int(18.0 * _k())
	for it in _cd_items(lf):
		var c: Vector2 = it[0]
		var r: float = it[1]
		if it.size() > 4:

			load("res://scripts/ui/item_cd.gd").draw(_cd_layer, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), it[4], _font, lf * 0.95, true)
			continue
		_cd_layer.draw_circle(c, r, Color(0, 0, 0, 0.55))
		var size: = int(lf * 0.85)
		var w: = _font.get_string_size(it[2], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var p: Vector2 = c + Vector2(0, lf * 0.3) - Vector2(w * 0.5, 0)
		_cd_layer.draw_string_outline(_font, p, it[2], HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.8))
		_cd_layer.draw_string(_font, p, it[2], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)
		_cd_layer.draw_arc(c, r - 1.0, 0, TAU, 48, Color(1, 1, 1, 0.9), 2.5, true)

func _process(_dt: float) -> void :
	if _p23f_fx != null and _p23f_fx.active():
		queue_redraw()
	var ics: String = load("res://scripts/ui/item_cd.gd").sig()
	if cooldowns.is_empty() and _cd_sig == "" and ics == "":
		return
	var now: = Time.get_ticks_msec()
	for g in cooldowns.keys():
		if float(cooldowns[g]) <= now:
			cooldowns.erase(g)
	var items: = _cd_items(int(18.0 * _k()))
	var sig: = ""
	var set_: = ""
	for it in items:
		sig += "%d:%s|" % [it[3], it[2]]
		if it.size() > 4:
			sig += ics
		set_ += "%d|" % it[3]
	if set_ != _cd_set:
		queue_redraw()
	if sig != _cd_sig:
		_cd_sig = sig
		_cd_layer.queue_redraw()

func _bubble() -> Array:

	var r: float = BUBBLE[2] * _k()
	var x: = p_chat_x(get_viewport_rect().size) - r - 6.0 * _k()
	return [Vector2(x, _pl(BUBBLE[0], BUBBLE[1]).y), r]

func _draw_bubble(k: float) -> void :
	var b: = _bubble()
	var c: Vector2 = b[0]
	var r: float = b[1]
	draw_circle(c, r, Color(0.03, 0.035, 0.045, 0.55))
	draw_arc(c, r - 0.75, 0, TAU, 40, Color(1, 1, 1, 0.45), 1.2, true)

	var w: = r * 0.95
	var h: = r * 0.66
	var br: = Rect2(c.x - w * 0.5, c.y - h * 0.62, w, h)
	var sb: = StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(1, 1, 1, 0.85)
	sb.set_border_width_all(maxi(1, int(round(1.3 * k))))
	sb.set_corner_radius_all(int(round(h * 0.28)))
	sb.anti_aliasing = true
	sb.draw(get_canvas_item(), br)
	var t0: = Vector2(br.position.x + w * 0.28, br.end.y - 0.5)
	draw_polyline(PackedVector2Array([t0, t0 + Vector2( - w * 0.1, h * 0.36), t0 + Vector2(w * 0.2, 0)]), Color(1, 1, 1, 0.85), maxf(1.0, 1.3 * k), true)

func _draw_chat_exp(s: Vector2, k: float, lf: int) -> void :
	if vis.chat and chat_visible:
		_draw_bubble(k)

	if vis.chat and chat_visible and ( not chat_lines.is_empty() or p_pcbar_on()):
		var cx: = p_chat_x(s)
		var cw: = p40_chat_w(s, k)
		var lh: = 22.0 * k
		var pitch: = 24.0 * k
		var yb: = s.y - (PH - 586.0) * k
		if p_pcbar_on():
			var pr: = p_pc_chat_rect(s)
			cx = pr.position.x
			cw = pr.size.x
			pitch = pr.size.y / 4.0
			lh = pitch - 2.0
			yb = pr.end.y

		var rows: = p24u_rows(cw, k)
		var n: = rows.size()
		for i2 in n:
			var row: Array = rows[i2]
			var y0: = yb - (n - i2) * pitch
			draw_rect(Rect2(cx, y0, cw, lh), Color(0, 0, 0, 0.38))
			var ch: = str(row[0])
			var fs: = int(14.0 * k) if not p_pcbar_on() else int(pitch * 0.62)
			var p: = Vector2(cx + 4.0 * k, y0 + lh * 0.75)
			var tagw: = 0.0
			if bool(row[2]):
				var tag: = "[%s] " % ChatFmt.label(ch)
				_text(p, tag, fs, ChatFmt.color(ch))
				tagw = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			_text(p + Vector2(tagw, 0), str(row[1]), fs, Color.WHITE)
	if not vis.exp:
		return



	var eh: = maxf(3.0, 5.0 * k)
	var er: = Rect2(0, s.y - eh, s.x, eh)
	var etrack: = OSkin.tex("pf/ub_exp_bar_0")
	var efill: = OSkin.tex("pf/ub_exp_bar")
	var ef: = clampf(exp_pct / 100.0, 0, 1)
	if p_pcbar_on():
		pass
	elif etrack != null and efill != null:
		draw_texture_rect(etrack, er, false, Color(0.55, 0.55, 0.55, 0.9))
		if ef > 0.0:
			draw_texture_rect_region(efill, Rect2(er.position, Vector2(er.size.x * ef, eh)), Rect2(0, 0, efill.get_width() * ef, efill.get_height()))
		for si in range(1, 10):
			draw_rect(Rect2(er.size.x * si / 10.0 - maxf(1.0, k * 0.5) * 0.5, er.position.y, maxf(1.0, k * 0.5), eh), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(0, er.position.y, s.x, maxf(1.0, k * 0.5)), Color(0, 0, 0, 0.8))
	else:
		draw_rect(er, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(0, s.y - eh, s.x * ef, eh), Color8(3, 154, 31))
	var ep: = _pl(27.0, 608.0)
	var ew: = _font.get_string_size("EXP ", HORIZONTAL_ALIGNMENT_LEFT, -1, lf).x
	if not p_pcbar_on():
		_text(ep, "EXP", lf, Color.WHITE)
		_text(ep + Vector2(ew, 0), "%.1f%%" % exp_pct, lf, Color8(40, 210, 60))
	var p_at: = ep + Vector2(_font.get_string_size("EXP 100.0%  ", HORIZONTAL_ALIGNMENT_LEFT, -1, lf).x, 0)
	if p_at != p_ro_at or lf != p_ro_fs:
		p_ro_at = p_at
		p_ro_fs = lf
		if p_ro != null:
			p_ro.queue_redraw()
	if battery >= 0:
		var batx: = _font.get_string_size("EXP 100.0%   ", HORIZONTAL_ALIGNMENT_LEFT, -1, lf).x
		_text(ep + Vector2(batx, 0), "BAT %d%%" % battery, int(lf * 0.9), Color8(200, 200, 205))





const S_R: = 29.0
const Q_R: = 26.0
const ICON_CROP: = 0.9
const CHAT_X: = 377.0
static var _circ_pts: = PackedVector2Array()

func _icon_circle(tex: Texture2D, c: Vector2, rad: float, mod: = Color.WHITE) -> void :
	if _circ_pts.is_empty():
		for i in 48:
			var a: = TAU * i / 48.0
			_circ_pts.append(Vector2(cos(a), sin(a)))
	var pts: = PackedVector2Array()
	var uvs: = PackedVector2Array()
	pts.resize(48)
	uvs.resize(48)
	for i in 48:
		pts[i] = c + _circ_pts[i] * rad
		uvs[i] = Vector2(0.5, 0.5) + _circ_pts[i] * (0.5 * ICON_CROP)
	draw_polygon(pts, PackedColorArray([mod]), uvs, tex)







signal p23c_shortcut(kind: String)
var p23c_sc: = {}
const SC_ROW: = [[939.5, 308.0], [1005.0, 308.0]]
const SC_R: = 21.0
var _p23c_tex: = {}

func _p23c_discs(out: Array) -> void :
	if p23c_sc.is_empty():
		var st = load("res://scripts/settings_store.gd").instance
		if st != null:
			p23c_sc = {"enemy": bool(st.get_value("sc_target_enemy")), "support": bool(st.get_value("sc_target_support"))}
	var on: Array = []
	for kind in ["enemy", "support"]:
		if bool(p23c_sc.get(kind, false)):
			on.append(kind)
	if on.is_empty():
		return
	var lay: = _p23w_sc_layout(on.size())
	for i in on.size():
		if lay.is_empty():
			out.append([_pr(SC_ROW[i][0], SC_ROW[i][1]), SC_R * _k(), "sc", on[i]])
		else:
			out.append([lay[0][i], float(lay[1]), "sc", on[i]])

func _p23c_draw_sc(c: Vector2, r: float, kind: String) -> void :
	if not _p23c_tex.has(kind):
		var p: = "res://assets/ui/hd/hd/icons/action/%s@2x.png" % ("icon_cha_autotarget" if kind == "enemy" else "icon_cha_party")
		_p23c_tex[kind] = load(p) if ResourceLoader.exists(p) else null
	draw_circle(c, r, Color(DISC, 0.5))
	if _p23c_tex[kind] != null:
		_icon_circle(_p23c_tex[kind], c, r - 1.0, Color(1, 1, 1, 0.62))
	draw_arc(c, r - 0.75, 0, TAU, 40, Color(1, 1, 1, 0.35), 1.2, true)

func p23c_consumes(pos: Vector2) -> bool:
	if not vis.combat:
		return false
	var lo: = Vector2(INF, INF)
	for d in _discs():
		if str(d[2]) == "sc":
			continue
		var c: Vector2 = d[0]
		var r: float = d[1]
		lo = Vector2(minf(lo.x, c.x - r), minf(lo.y, c.y - r))
	var s: = get_viewport_rect().size
	var top: = lo.y - 16.0 * _k()
	if not p_pcbar_on() and pos.x >= lo.x - 6.0 * _k() and pos.y >= top and pos.y <= s.y:
		return true
	if p_joy_on() and _joy_rect().grow(_joy_rect().size.x * 0.25).has_point(pos):
		return true
	var bb: = _bubble()
	if vis.chat and chat_visible and (bb[0] as Vector2).distance_to(pos) <= float(bb[1]) + 10.0:
		return true
	return false


var p23e_state: = "idle"
var p23e_down: = false
var p23e_idx: = -1
var _p23e_last_idx: = -1
var _p23e_texs: = {}

func _p23e_tex(st: String):
	if not _p23e_texs.has(st):
		var p: = "res://assets/ui/atk/atk_%s.svg" % st
		_p23e_texs[st] = load(p) if ResourceLoader.exists(p) else null
	return _p23e_texs[st]


var _p23f_fx = null
var _p23f_keys: = {}

func _p23f():
	if _p23f_fx == null:
		_p23f_fx = load("res://scripts/ui/press_fx.gd").new()
	return _p23f_fx

func _p23f_press(d: Array) -> void :
	var key: = "%s:%s" % [str(d[2]), str(d[3])]
	if str(d[2]) in ["hwan", "devil", "devil_ign"]:
		return
	var refused: = false
	if str(d[2]) == "skill":
		var sk = skills.get("%d:%d" % [page, int(d[3])])
		refused = sk is Dictionary and _cd_left(sk) > 0.0
	elif str(d[2]) == "quick":
		var q = quick.get(int(d[3]))
		if q is Dictionary and q.get("itemId") != null:
			refused = float(load("res://scripts/ui/item_cd.gd").state_of(q.itemId)[0]) > 0.0
	if refused:
		_p23f().refuse(key)
	else:
		_p23f().press(key)
		_p23f_keys[_p23e_last_idx] = key
	queue_redraw()


func _p23r_fit(t: String, fs: int, w: float) -> String:
	t = t.replace(char(10), " ")
	if w <= 0.0 or _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return t
	var lo: = 0
	var hi: = t.length()
	while lo < hi:
		var mid: = (lo + hi + 1) / 2
		if _font.get_string_size(t.left(mid) + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
			lo = mid
		else:
			hi = mid - 1
	return t.left(lo).strip_edges() + "..."






func _p23w_sc_layout(n: int) -> Array:
	var ml = get_tree().root.get_node_or_null("Main") if is_inside_tree() else null
	var ur = ml.get("ui_root") if ml != null else null
	var top = ur.get("top") if ur != null else null
	if top == null or not is_instance_valid(top) or not top.is_visible_in_tree():
		return []
	var o: Vector2 = (top as Control).get_global_rect().position
	var pill: Rect2 = top.pill_rect()
	pill.position += o
	var mmr: Rect2 = top.minimap_rect()
	mmr.position += o
	var left: = minf(pill.position.x, mmr.position.x)
	var above: = mmr.end.y
	var mm = ur.get("minimap")
	if mm != null and is_instance_valid(mm) and mm.get("_quick") is Array:
		for b in mm._quick:
			if b is Control and (b as Control).is_visible_in_tree():
				var br: = (b as Control).get_global_rect()
				left = minf(left, br.position.x)
				above = maxf(above, br.end.y) if br.end.y <= pill.end.y else above
	var gap: = 6.0 * _k()
	var r: = SC_R * _k()
	var f_top: = INF
	for i in 4:
		f_top = minf(f_top, _pr(F_ROW[i][0], F_ROW[i][1]).y - (27.0 + 16.0) * _k())
	var y_hi: = minf(above, pill.position.y) + gap
	var y_lo: = f_top - gap
	r = minf(r, maxf(10.0 * _k(), (y_lo - y_hi) * 0.5))
	var cy: = clampf(pill.get_center().y, y_hi + r, y_lo - r)
	var cs: Array = []
	var x: = left - gap - r
	for i in n:
		cs.push_front(Vector2(x, cy))
		x -= 2.0 * r + gap
	return [cs, r]



func p24u_rows(cw: float, k: float) -> Array:
	var fs: = int(14.0 * k)
	if p_pcbar_on():
		fs = int(p_pc_chat_rect(get_viewport_rect().size).size.y / 4.0 * 0.62)
	var out: Array = []
	var i: = chat_lines.size() - 1
	while i >= 0 and out.size() < 4:
		var line: Array = chat_lines[i]
		var ch: = str(line[0])
		var tagw: = _font.get_string_size("[%s] " % ChatFmt.label(ch), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var parts: = p24u_wrap(str(line[1]), fs, cw - 8.0 * k - tagw, cw - 8.0 * k)
		var rows: Array = []
		for j in parts.size():
			rows.append([ch, parts[j], j == 0])
		out = rows + out
		i -= 1
	return out.slice(maxi(0, out.size() - 4))

func p24u_wrap(t: String, fs: int, w_first: float, w_rest: float) -> Array:
	var words: = t.split(" ", false)
	var rows: Array = []
	var cur: = ""
	for wd0 in words:
		var wd: String = wd0
		var cand: = wd if cur == "" else cur + " " + wd
		var lim: = w_first if rows.is_empty() else w_rest
		if cur != "" and _font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > lim:
			rows.append(cur)
			cur = ""
			lim = w_rest
			cand = wd

		while _font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > lim and cand.length() > 1:
			var cut: = p_fit_chars(cand, fs, lim)
			rows.append(cand.substr(0, cut))
			cand = cand.substr(cut)
			lim = w_rest
		cur = cand
	if cur != "" or rows.is_empty():
		rows.append(cur)
	return rows




func p40_chat_w(s: Vector2, k: float) -> float:
	var cx: = p_chat_x(s)
	var cw: = s.x * (283.0 / PW)
	var yb: = s.y - (PH - 586.0) * k
	var y0: = yb - 4.0 * 24.0 * k
	var lim: = INF
	for d in _discs():
		var c: Vector2 = d[0]
		var r: float = d[1]
		if c.y + r >= y0 and c.y - r <= yb and c.x + r > cx:
			lim = minf(lim, c.x - r)
	if lim < INF and cx + cw > lim - 6.0 * k:
		cw = maxf(60.0 * k, lim - 6.0 * k - cx)
	return cw


func p40_controls_left(y0: float, y1: float) -> float:
	var lim: = INF
	for d in _discs():
		var c: Vector2 = d[0]
		var r: float = d[1]
		if c.y + r >= y0 and c.y - r <= y1:
			lim = minf(lim, c.x - r)
	return lim


var p49_cc: = false


const P168_IGN: = [1086.0, 334.0, 18.0]

func devil_ign_disc() -> Array:
	return [_pr(P168_IGN[0], P168_IGN[1]), P168_IGN[2] * _k()]


signal p282_page_long(page: int)
const P282_HOLD_MS: = 500.0

func p282_hold_page(p: int) -> void :
	_page_hold = {"p": p, "t": Time.get_ticks_msec()}
	var hold: = _page_hold
	get_tree().create_timer(P282_HOLD_MS / 1000.0).timeout.connect( func():
		if _page_hold == hold:
			_page_hold = {}
			p282_page_long.emit(int(hold.p)))





var p_ro: Control = null
var p_ro_at: = Vector2(-1, -1)
var p_ro_fs: = 0
var p_ro_fps: = -1
var p_ro_ping: = -1

func p_ro_setup() -> void :
	p_ro = Control.new()
	p_ro.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_ro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_ro.draw.connect(p_ro_draw)
	add_child(p_ro)
	var t: = Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(p_ro_tick)
	add_child(t)

func p_ro_tick() -> void :
	var fps: = int(round(Engine.get_frames_per_second()))
	var ping: = -1
	var b = get_node_or_null("/root/Bench")
	var pn = get_node_or_null("/root/Net")
	if pn != null and pn.has_method("p_pp_ms"):
		var pp: = float(pn.p_pp_ms())
		ping = p_ping_shown(pp) if pp > 0.0 else -2
	elif b != null and b.get("_rtts") is Array and not (b._rtts as Array).is_empty():
		ping = int(round(b._pct(b._rtts, 0.5)))
	else:
		var net = get_node_or_null("/root/Net")
		if net != null and float(net.get("rtt_ms")) > 0.0:
			ping = int(net.rtt_ms)
	var on: = bool(vis.get("exp", true))
	if fps != p_ro_fps or ping != p_ro_ping or on != p_ro_vis:
		p_ro_fps = fps
		p_ro_ping = ping
		p_ro_vis = on
		p_ro.queue_redraw()

func p_ro_draw() -> void :
	if not bool(vis.get("exp", true)) or p_ro_fs <= 0 or p_ro_at.x < 0.0:
		return
	var fs: = int(p_ro_fs * 0.9)
	var x: = p_ro_at.x
	var by: = p_ro_at.y
	var t: = "FPS %d" % maxi(p_ro_fps, 0)
	p_ro.draw_string_outline(_font, Vector2(x, by), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
	p_ro.draw_string(_font, Vector2(x, by), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	x += _font.get_string_size(t + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

	var lit: = 0
	var col: = Color8(150, 150, 155)
	if p_ro_ping >= 0:
		var lim: = p_ping_limits()
		lit = 3 if p_ro_ping < lim.x else (2 if p_ro_ping <= lim.y else 1)
		col = Color8(60, 220, 80) if lit == 3 else (Color8(240, 210, 60) if lit == 2 else Color8(235, 70, 60))
	elif p_ro_ping == -2:
		lit = 3
		col = Color8(60, 220, 80)
	var h: = fs * 0.72
	var bw: = maxf(2.0, fs * 0.2)
	var gap: = maxf(1.0, fs * 0.1)
	for i in 3:
		var bh: = h * (0.45 + 0.275 * i)
		var r: = Rect2(x + i * (bw + gap), by - bh, bw, bh)
		p_ro.draw_rect(r.grow(1.0), Color(0, 0, 0, 0.8))
		p_ro.draw_rect(r, col if i < lit else Color(0.25, 0.25, 0.27, 0.9))
	x += 3.0 * (bw + gap) + fs * 0.25
	var pt: = ("%dms" % p_ro_ping) if p_ro_ping >= 0 else "-"
	p_ro.draw_string_outline(_font, Vector2(x, by), pt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
	p_ro.draw_string(_font, Vector2(x, by), pt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	var pw: = x + _font.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x - p_ro_at.x
	p_pb_place(Rect2(p_ro_at.x - 6.0, by - fs - 6.0, pw + 12.0, fs + 12.0))
var p_ro_vis: = true




var p_pb_hit: Control = null
var p_pb_taps: Array = []
var p_pb_box = null

func p_pb_place(r: Rect2) -> void :
	if p_pb_hit == null:
		p_pb_hit = Control.new()
		p_pb_hit.mouse_filter = Control.MOUSE_FILTER_STOP
		p_pb_hit.gui_input.connect(p_pb_input)
		add_child(p_pb_hit)
	p_pb_hit.position = r.position
	p_pb_hit.size = r.size
	if bool(Engine.get_meta(&"p_pb_on", false)) and (p_pb_box == null or not is_instance_valid(p_pb_box)):
		p_pb_open.call_deferred()

func p_pb_input(ev: InputEvent) -> void :
	var pressed: = (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)\
	or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed)
	if not pressed:
		return
	p_pb_hit.accept_event()
	var now: = Time.get_ticks_msec()
	if not p_pb_taps.is_empty() and now - int(p_pb_taps[-1]) < 60:
		return
	p_pb_taps.append(now)
	while not p_pb_taps.is_empty() and now - int(p_pb_taps[0]) > 1200:
		p_pb_taps.pop_front()
	if p_pb_taps.size() >= 3:
		p_pb_taps.clear()
		var want: = not (p_pb_box != null and is_instance_valid(p_pb_box))
		var st = load("res://scripts/settings_store.gd").instance
		if st != null and is_instance_valid(st):
			st.set_value("perf_box", want)
		else:
			Engine.set_meta(&"p_pb_on", want)
			p_pb_sync()

func p_pb_sync() -> void :
	if bool(Engine.get_meta(&"p_pb_on", false)):
		p_pb_open()
	elif p_pb_box != null and is_instance_valid(p_pb_box):
		p_pb_box.queue_free()
		p_pb_box = null

func p_pb_open() -> void :
	if p_pb_box != null and is_instance_valid(p_pb_box):
		return
	var m = get_tree().root.get_node_or_null("Main") if get_tree() != null else null
	if m == null or not ResourceLoader.exists("res://scripts/ui/perf_live.gd"):
		return
	p_pb_box = load("res://scripts/ui/perf_live.gd").new()
	p_pb_box.main = m
	m.add_child(p_pb_box)





static var p_vit_enabled: = true
var p_vit_layer: Control = null
var p_vit_ok: = true

func p_vit_use() -> bool:
	if not p_vit_enabled or not p_vit_ok or bridge:
		return false
	if p_vit_layer == null:
		p_vit_layer = Control.new()
		p_vit_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		p_vit_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_vit_layer.show_behind_parent = true
		p_vit_layer.draw.connect(p_vit_draw)
		add_child(p_vit_layer)
	return true

func p_vit_draw() -> void :
	if not p_vit_enabled or bridge:
		return
	var t0: = Time.get_ticks_usec()
	var cf: = _px(Rect2(0.007, 0.017, 0.22, 0.117))
	var pf_s: = cf.size.y / PlayerFrame.H
	if not PlayerFrame.draw(p_vit_layer, cf.position, pf_s, {"name": cname, "level": level, "hp": hp, "max_hp": max_hp, 
			"mp": mp, "max_mp": max_mp, "hwan": hwan}):
		p_vit_ok = false
		queue_redraw()
	Bench.padd("hud_draw", Time.get_ticks_usec() - t0)




func p_ping_shown(pure: float) -> int:
	var m = get_tree().current_scene if get_tree() != null else null
	var pct: = 60.0
	var mn: = 10.0
	if m != null and m.has_method("p21e_flag"):
		pct = float(m.p21e_flag("pingDisplayPercent", 60))
		mn = float(m.p21e_flag("pingDisplayMin", 10))
	return int(round(maxf(mn, pure * pct / 100.0)))



func p_ping_limits() -> Vector2:
	var m = get_tree().current_scene if get_tree() != null else null
	var y: = 180.0
	var r: = 300.0
	if m != null and m.has_method("p21e_flag"):
		y = float(m.p21e_flag("pingYellowFrom", 180))
		r = float(m.p21e_flag("pingRedFrom", 300))
	return Vector2(y, r)





static var pcx_pc: = false
var p_seen: = {}
var p23c_block: = {}

func p_joy_on() -> bool:
	return vis.joy and not pcx_pc


func p_chat_x(s: Vector2) -> float:
	if pcx_pc:
		return 27.0 * _k() + BUBBLE[2] * _k() * 2.0 + 12.0 * _k()
	return s.x * (CHAT_X / PW)


func p_tap_blocked(idx: int) -> bool:
	p_seen.erase(idx)
	if p23c_block.has(idx):
		p23c_block.erase(idx)
		return true
	return false





func pcx_key(kind: String, data: int, down: bool, kid: int) -> bool:
	if not down:
		if _p23f_keys.has(kid):
			_p23f().release(str(_p23f_keys[kid]))
			_p23f_keys.erase(kid)
		if p23e_down and p23e_idx == kid:
			p23e_down = false
		if kind == "page":
			_page_hold = {}
		elif kind == "quick" and not _quick_hold.is_empty():
			_quick_release()
		queue_redraw()
		return true
	for d in (_discs() if vis.combat else []):
		if str(d[2]) == kind and int(d[3]) == data:
			_p23e_last_idx = kid
			_press_disc(d)
			return true
	return false




static var pcx_bar = null

static func p_pcbar_on() -> bool:
	return pcx_bar != null and is_instance_valid(pcx_bar) and pcx_bar.visible



func p_pc_chat_rect(s: Vector2) -> Rect2:
	var bs: = maxf(1.0, floorf(s.y / 768.0))
	var cap_x: = roundf((s.x - 816.0 * bs) * 0.5)
	var x0: = p_chat_x(s)
	var h: = 4.0 * 20.0 * bs
	if cap_x - 10.0 * bs - x0 >= 300.0 * bs:
		return Rect2(x0, s.y - 6.0 * bs - h, minf(399.0 * bs, cap_x - 10.0 * bs - x0), h)
	return Rect2(x0, s.y - 52.0 * bs - 6.0 * bs - h, minf(399.0 * bs, s.x - x0 - 8.0), h)




func p_pc_discs() -> Array:
	return _discs().filter( func(d): return str(d[2]) in ["hwan", "devil", "devil_ign", "sc"])







const P_JZ_UP: = 1.9
const P_JZ_RIGHT: = 2.2

func p_jz_rect() -> Rect2:
	var s: = get_viewport_rect().size
	var jr: = _joy_rect()
	var c: = jr.get_center()
	var r: = jr.size.x * 0.5
	var right: = c.x + r * P_JZ_RIGHT
	if vis.chat and chat_visible:
		var bb: = _bubble()
		right = minf(right, (bb[0] as Vector2).x - float(bb[1]) - 10.0 * _k())
	var top: = c.y - r * P_JZ_UP
	return Rect2(0.0, top, maxf(c.x + r, right), s.y - top)

func p_jz_clamp(c: Vector2) -> Vector2:
	var s: = get_viewport_rect().size
	var r: = _joy_rect().size.x * 0.5
	return Vector2(clampf(c.x, r, maxf(r, s.x - r)), clampf(c.y, r, maxf(r, s.y - r)))

func p_jz_take(ev: InputEventScreenTouch) -> bool:
	if not p_joy_on() or _joy_idx != -1 or not p_jz_rect().has_point(ev.position):
		return false
	if vis.chat and chat_visible and not chat_lines.is_empty() and _chat_rect().grow(6.0 * _k()).has_point(ev.position):
		return false
	_joy_idx = ev.index
	_joy_center = p_jz_clamp(ev.position)
	_update_knob(ev.position)
	get_viewport().set_input_as_handled()
	return true


func p_fit_chars(t: String, fs: int, w: float) -> int:
	var lo: = 1
	var hi: = t.length() - 1
	while lo < hi:
		var mid: = (lo + hi + 1) / 2
		if _font.get_string_size(t.substr(0, mid), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
			lo = mid
		else:
			hi = mid - 1
	return maxi(1, lo)





func p_pc_draw_sc() -> void :
	for d in _discs():
		if str(d[2]) == "sc":
			var c: Vector2 = d[0]
			var r: float = d[1]
			var pk: = "sc:%s" % str(d[3])
			var xf: Array = _p23f().xform(pk, r)
			var on: bool = float(xf[0]) != 1.0 or float(xf[1]) != 0.0
			if on:
				draw_set_transform(c * (1.0 - float(xf[0])) + Vector2(float(xf[1]), 0.0), 0.0, Vector2(float(xf[0]), float(xf[0])))
			_p23c_draw_sc(c, r, str(d[3]))
			if on:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_p23f().draw_rings(self, pk, c + Vector2(float(xf[1]), 0.0), r, _k())




func p_sc_first(ev: InputEvent, gate) -> bool:
	if not (ev is InputEventScreenTouch) or not ev.pressed or not vis.combat or not is_visible_in_tree():
		return false
	var d: = p_sc_at(ev.position)
	if d.is_empty() or p_sc_modal(gate, ev.position):
		return false
	_p23e_last_idx = ev.index
	p_seen[ev.index] = true
	_press_disc(d)
	get_viewport().set_input_as_handled()
	return true

func p_sc_at(pos: Vector2) -> Array:
	for d in _discs():
		if str(d[2]) == "sc" and (d[0] as Vector2).distance_to(pos) <= float(d[1]) + 4.0:
			return d
	return []

func p_sc_modal(gate, pos: Vector2) -> bool:
	if gate == null:
		return false
	if (gate.get("conn") != null and gate.conn.visible) or (gate.get("menu") != null and gate.menu.visible):
		return true
	for id in gate.windows:
		var w: Control = gate.windows[id]
		if w.visible and w.has_method("covers") and w.covers(pos):
			return true
	return false




var p_joy_layer: Control = null

func p_joy_use() -> bool:
	if bridge:
		return false
	if p_joy_layer == null:
		p_joy_layer = Control.new()
		p_joy_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		p_joy_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_joy_layer.show_behind_parent = true
		p_joy_layer.draw.connect(p_joy_draw)
		add_child(p_joy_layer)
	return true

func p_joy_draw() -> void :
	if bridge or not p_joy_on() or not is_visible_in_tree():
		return
	var k: = _k()
	var jc: = _pl(JOY[0], JOY[1])
	var jr: float = JOY[2] * k
	var L: = p_joy_layer
	var bc: = _joy_center if _joy_idx != -1 else jc
	L.draw_circle(bc, jr, Color(0, 0, 0, 0.26))
	L.draw_arc(bc, jr - 2.0 * k, 0, TAU, 72, Color(1, 1, 1, 0.08), 3.0 * k, true)
	L.draw_arc(bc, jr, 0, TAU, 72, Color(1, 1, 1, 0.34), maxf(1.0, 1.4 * k), true)
	var kp: = _joy_knob if _joy_idx != -1 else jc
	L.draw_circle(kp, JOY[3] * k, Color(0, 0, 0, 0.28))
	L.draw_arc(kp, JOY[3] * k, 0, TAU, 40, Color(1, 1, 1, 0.5), maxf(1.0, 1.4 * k), true)
