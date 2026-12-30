extends "res://scripts/ui/char_window.gd"















const OrigWin: = preload("res://scripts/ui/orig_win.gd")
const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const PAGE: = Vector2(13.0, 38.0)
const C_LBL: = Color8(239, 218, 164)
const C_STAT: = Color8(255, 217, 83)
const C_LEVEL: = Color8(255, 226, 123)
const C_WHITE: = Color(1, 1, 1)
const C_VAL: = Color(1, 1, 1)
const C_CUR: = Color8(178, 235, 96)
const C_NEXT: = Color8(165, 183, 140)
var p284_win = OrigWin.new("character", Vector2(388.0, 408.0), true)
var _s: = 1.0
var _fr: = Rect2()
var _xp: = 0.0
var _xp_next: = 0.0
var _hits2: Array = []
var _press2: = {}

func open(_arg = null) -> void :
	if visible:
		return
	_seed_from_main()
	_p284_xp_from_main()
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc != null and jc.has_signal("changed") and not jc.changed.is_connected(_p284_job_changed):
		jc.changed.connect(_p284_job_changed)
	visible = true
	_relayout()

func covers(pos: Vector2) -> bool:
	return visible and _fr.has_point(pos)

func hides_hud() -> Array:
	return []

func _has_point(pt: Vector2) -> bool:
	return visible and (_fr.has_point(pt) or not _press2.is_empty())

func on_frame(t: String, d) -> void :
	if d is Dictionary and (t == "progress.update" or t == "zone.init" or t == "progress.levelUp"):
		var src = d.get("self") if t == "zone.init" else d
		if src is Dictionary:
			if src.get("xp") != null:
				_xp = float(src.xp)
			if src.get("xpToNext") != null:
				_xp_next = float(src.xpToNext)
			queue_redraw()
	super.on_frame(t, d)

func _p284_xp_from_main() -> void :
	var m = root.main if root != null and root.get("main") != null else null
	if m != null and m.get("self_info") is Dictionary:
		var si: Dictionary = m.self_info
		if si.get("xp") != null:
			_xp = float(si.xp)
		if si.get("xpToNext") != null:
			_xp_next = float(si.xpToNext)

func _p284_job_changed(_w: String) -> void :
	if visible:
		queue_redraw()

func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	_css = get_viewport_rect().size / k
	_s = OrigWin.scale_for(_css)
	var r: Rect2 = p284_win.rect(_css)
	_fr = Rect2(r.position * k, r.size * k)
	queue_redraw()


func P(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(_fr.position + (PAGE + Vector2(x, y)) * _s * k, Vector2(w, h) * _s * k)

func _art(key: String, x: float, y: float, w: = -1.0, h: = -1.0) -> void :
	var t: = OSkin.tex(key)
	if t == null:
		return
	var sz: = t.get_size()
	draw_texture_rect(t, P(x, y, sz.x if w < 0.0 else w, sz.y if h < 0.0 else h), false)

func _t2(r: Rect2, s: String, col: Color, align: = HORIZONTAL_ALIGNMENT_LEFT, size: = 11.0) -> void :
	var fs: = size * _s * k

	while fs > 6.0 and UiTheme.text_w(s, fs, 600) + 2.0 * k > r.size.x:
		fs -= 0.5
	UiTheme.text(self, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, fs)), s, fs, col, 600, align, r.size.x, true)

func _draw() -> void :
	if not visible:
		return
	_hits2.clear()
	draw_set_transform(_fr.position)
	p284_win.draw_chrome(self, k, _s, "Character", "close" if str(_press2.get("id", "")) == "close" else "")
	draw_set_transform(Vector2.ZERO)
	var p409_t: Rect2 = p284_win.p409_tap(_s)
	_hits2.append([Rect2(_fr.position + Vector2(388.0 - 37.0, 12.0) * _s * k, Vector2(36.0, 36.0) * _s * k).merge(Rect2(_fr.position + p409_t.position * k, p409_t.size * k)), "close"])

	var sf: = P(0, 0, 364, 356)
	OSkin.frame9(self, sf, "frame/sframe_wnd_", _s * k)
	_art("character/chr_window_left_01", 0, 27)
	_art("character/chr_window_right_01", 348, 27)
	_art("character/chr_window_left_02", 0, 248)
	_art("character/chr_window_right_02", 348, 248)
	_art("character/chr_window_mid_mid01", 16, 63, 332, 12)
	_art("character/chr_window_mid_mid02", 16, 248, 332, 12)
	_art("character/chr_job_window", 0, 260)
	for tl in [["common/com_bg_tile_b", 16, 75, 332, 173], ["common/com_bg_tile_b", 16, 260, 332, 60], ["common/com_bg_tile_d", 16, 26, 332, 37]]:
		var rr: = P(tl[1], tl[2], tl[3], tl[4])
		OSkin.tile(self, rr, OSkin.tex(str(tl[0])), _s * k)

	_t2(P(9, 7, 200, 14), str(me.name), C_WHITE)
	_t2(P(9, 7, 346, 14), "Lv %d" % int(me.level), C_LEVEL, HORIZONTAL_ALIGNMENT_RIGHT)

	_t2(P(32, 41, 65, 12), "Current Exp.", C_CUR)
	_t2(P(96, 41, 72, 12), "%d" % int(_xp), C_CUR, HORIZONTAL_ALIGNMENT_CENTER)
	_t2(P(197, 41, 65, 12), "Next Exp.", C_NEXT)
	_t2(P(260, 41, 72, 12), "%d" % int(_xp_next), C_NEXT, HORIZONTAL_ALIGNMENT_CENTER)

	_t2(P(17, 85, 70, 12), "Stat Point", C_STAT)
	_t2(P(89, 85, 28, 12), "%d" % free_points(), C_STAT, HORIZONTAL_ALIGNMENT_RIGHT)
	if p293_pending() > 0:
		p293_buttons()
	else:
		_t2(P(170, 85, 100, 12), "Honor Point", C_STAT)
		_t2(P(277, 85, 28, 12), "N/A", C_STAT, HORIZONTAL_ALIGNMENT_RIGHT)

	var dv: Dictionary = me.derived if me.derived is Dictionary else {}
	var f: = func(key: String) -> float:
		var v = dv.get(key)
		return float(v) if (v is float or v is int) else 0.0
	for i in 2:
		var y: = 107.0 + i * 29.0
		_art("character/chr_stat_window", 15, y)
		_t2(P(17, y + 6.0, 46, 12), "Str" if i == 0 else "Int", C_LBL)
		var can: = free_points() > 0
		var pid: = "plus_str" if i == 0 else "plus_int"
		var pr: = P(62, y + 2.0, 20, 20)
		var pkey: = "orig2/com_plus_button" + ("_press" if str(_press2.get("id", "")) == pid and can else ("" if can else "_disable"))
		OSkin.art_button(self, pr, pkey)
		if can:
			_hits2.append([pr.grow(6.0 * _s * k), pid])
		var p293_st: = "str" if i == 0 else "int"
		var p293_add: = int(pending[p293_st])
		if p293_add > 0:
			draw_rect(P(82, y + 4.0, 34, 17), C_P293, false, maxf(1.0, 1.2 * _s * k))
		_t2(P(84, y + 7.0, 30, 12), "%d" % (p212_total(p293_st) + p293_add), C_P293 if p293_add > 0 else C_VAL, HORIZONTAL_ALIGNMENT_CENTER)

		var gk: = "character/chr_hp" if i == 0 else "character/chr_mp"
		var cur: = float(me.hp if i == 0 else me.mp)
		var mx: float = f.call("maxHp" if i == 0 else "maxMp")
		var ratio: = clampf(cur / mx, 0.0, 1.0) if mx > 0.0 else 0.0
		var gt: = OSkin.tex(gk)
		if gt != null and ratio > 0.0:
			var gs: = gt.get_size()
			draw_texture_rect_region(gt, P(153, y + 6.0, 188.0 * ratio, 12), Rect2(0, 0, gs.x * ratio, gs.y))
		_t2(P(133, y + 8.0, 18, 11), "HP" if i == 0 else "MP", C_WHITE)
		_t2(P(153, y + 7.0, 188, 12), "%d / %d" % [mini(int(cur), int(mx)), int(mx)], C_VAL, HORIZONTAL_ALIGNMENT_CENTER)

	var rng: = func(a: String, b: String, inc: String) -> String:
		return "%d ~ %d" % [floori(f.call(a) * (1.0 + f.call(inc))), floori(f.call(b) * (1.0 + f.call(inc)))]
	var left: = [["Phy. atk", rng.call("physAtkMin", "physAtkMax", "physAtkIncPct")], ["Phy. def.", "%d" % floori(f.call("physDef"))], 
		["Phy. balance", "%d %%" % mini(120, floori(f.call("physBalancePct")))], ["Hit rate", "%d" % floori(f.call("hitRatio"))]]
	var right: = [["Mag. atk", rng.call("magAtkMin", "magAtkMax", "magAtkIncPct")], ["Mag. def.", "%d" % floori(f.call("magDef"))], 
		["Mag. balance", "%d %%" % mini(120, floori(f.call("magBalancePct")))], ["Parry ratio", "%d" % floori(f.call("parryRatio"))]]
	var ys: = [171.0, 191.0, 212.0, 233.0]
	for i in 4:
		_t2(P(14, ys[i], 61, 15), str(left[i][0]), C_LBL)
		_t2(P(75, ys[i], 98, 15), str(left[i][1]), C_VAL, HORIZONTAL_ALIGNMENT_CENTER)
		_t2(P(202, ys[i], 61, 15), str(right[i][0]), C_LBL)
		_t2(P(263, ys[i], 98, 15), str(right[i][1]), C_VAL, HORIZONTAL_ALIGNMENT_CENTER)

	var jc = load("res://scripts/jobs/job_client.gd").instance
	var job: Dictionary = jc.job if jc != null and jc.get("job") is Dictionary else {}
	var kind: = str(job.get("job", ""))
	_t2(P(20, 273, 99, 15), "Job alias", C_WHITE)
	_t2(P(20, 296, 99, 15), "Job level", C_WHITE)
	_t2(P(20, 322, 110, 15), "Job experience", C_WHITE)
	if kind == "":
		_t2(P(147, 273, 99, 15), "<Nothing>", C_VAL, HORIZONTAL_ALIGNMENT_CENTER)
		_t2(P(179, 296, 78, 15), "<Nothing>", C_VAL, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_t2(P(147, 273, 99, 15), str(job.get("name", "")) if str(job.get("name", "")) != "" else "<Nothing>", C_VAL, HORIZONTAL_ALIGNMENT_CENTER)
		var ik: String = {"thief": "common/com_job_thief", "hunter": "common/com_job_hunter", "trader": "common/com_job_merchant", "merchant": "common/com_job_merchant"}.get(kind, "")
		if ik != "":
			_art(ik, 146, 295, 16, 16)
		_t2(P(179, 296, 78, 15), kind.capitalize() if kind != "trader" else "Trader", C_VAL, HORIZONTAL_ALIGNMENT_RIGHT)
		_t2(P(277, 296, 72, 15), "1 Level", C_VAL)
	var jx: = float(job.get("exp", job.get("xp", 0))) if job.get("exp", job.get("xp")) != null else 0.0
	var jn: = float(job.get("expToNext", job.get("xpToNext", 0))) if job.get("expToNext", job.get("xpToNext")) != null else 0.0
	var jr: = clampf(jx / jn, 0.0, 1.0) if jn > 0.0 else 0.0
	var jt: = OSkin.tex("character/chr_job")
	if jt != null and jr > 0.0:
		var js: = jt.get_size()
		draw_texture_rect_region(jt, P(136, 322, js.x * jr, js.y), Rect2(0, 0, js.x * jr, js.y))
	_t2(P(149, 321, 181, 15), ("%d%% (%d)" % [int(jr * 100.0), int(jx)]) if kind != "" and jn > 0.0 else "0%", C_VAL, HORIZONTAL_ALIGNMENT_CENTER)


func _hit2(pos: Vector2) -> String:
	for h in _hits2:
		if (h[0] as Rect2).has_point(pos):
			return str(h[1])
	if p284_win.hit((pos - _fr.position) / k, _s) == "title":
		return "title"
	return ""

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.index != 0:
			return
		if ev.pressed:
			var h: = _hit2(ev.position)
			_press2 = {"id": h, "pos": ev.position}
			if h == "title":
				p284_win.drag_begin(ev.position, _css)
			queue_redraw()
		else:
			var p: = _press2
			_press2 = {}
			if p284_win.dragging():
				p284_win.drag_end()
				queue_redraw()
				return
			queue_redraw()
			if p.is_empty() or _hit2(ev.position) != str(p.id):
				return
			match str(p.id):
				"close":
					close()
				"plus_str":
					add_point("str")
				"plus_int":
					add_point("int")
				"p293_ok":
					apply()
				"p293_cancel":
					reset_pending()
	elif ev is InputEventScreenDrag and ev.index == 0 and p284_win.dragging():
		accept_event()
		if p284_win.drag_move(ev.position, k, _css):
			_relayout()






const C_P293: = Color8(110, 230, 90)

func p293_pending() -> int:
	return int(pending["str"]) + int(pending["int"])

func p293_buttons() -> void :
	for b in [["Cancel", "p293_cancel", 180.0], ["OK", "p293_ok", 268.0]]:
		var r: = P(float(b[2]), 76.0, 76.0, 20.0)
		OSkin.button(self, r, str(b[0]), "press" if str(_press2.get("id", "")) == str(b[1]) else "", 11.0 * _s * k)
		_hits2.append([r.grow(3.0 * _s * k), str(b[1])])

func close() -> void :
	if visible:
		reset_pending()
	super.close()
