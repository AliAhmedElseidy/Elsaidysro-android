extends RefCounted












const OSkin: = preload("res://scripts/ui/orig_skin.gd")

const W: = 212.0
const H: = 70.0
const CSS_SCALE: = 0.75
const PIPS: = [[7.0, 13.0], [4.0, 28.0], [7.0, 43.0], [17.0, 54.0], [31.0, 60.0]]
const HP_R: = Rect2(79, 25, 124, 12)
const MP_R: = Rect2(79, 41, 124, 12)
const NAME_R: = Rect2(71, 4, 93, 15)
const LV_R: = Rect2(168, 7, 37, 15)
const FACE_R: = Rect2(15, 7, 48, 48)
const GLOW_R: = Rect2(-4, -3, 220, 80)
const PULSE_S: = 1.2

static func css_size() -> Vector2:
	return Vector2(W, H) * CSS_SCALE

static func art_ok() -> bool:
	return OSkin.tex("pf/pmi_bg") != null


static func draw(ci: CanvasItem, o: Vector2, s: float, d: Dictionary) -> bool:
	var bg: = OSkin.tex("pf/pmi_bg")
	if bg == null:
		return false
	var R: = func(r: Rect2) -> Rect2: return Rect2(o + r.position * s, r.size * s)
	var hw: = clampi(int(d.get("hwan", 0)), 0, 5)
	var full: = hw >= 5
	if full:
		var g: = OSkin.tex("pf/pmi_jahwan_glow")
		if g != null:


			var pa: = 0.775 + 0.225 * sin(Time.get_ticks_msec() / 1000.0 * TAU / PULSE_S)
			ci.draw_texture_rect_region(g, R.call(GLOW_R), Rect2(Vector2.ZERO, GLOW_R.size), Color(1, 1, 1, pa))
	if bool(d.get("selected", false)):
		var sel: = OSkin.tex("pf/pmi_select")
		if sel != null:
			ci.draw_texture_rect_region(sel, R.call(GLOW_R), Rect2(Vector2.ZERO, GLOW_R.size))
	ci.draw_texture_rect(bg, R.call(Rect2(0, 0, W, H)), false)

	var pt = d.get("portrait")
	if pt is Texture2D:
		ci.draw_texture_rect(pt, R.call(FACE_R.grow(-3.0)), false)
	if full:
		var fg: = OSkin.tex("pf/pmi_jahwan_face")
		if fg != null:
			ci.draw_texture_rect(fg, R.call(FACE_R), false)

	var pip: = OSkin.tex("pf/pmi_jahwan")
	if pip != null:
		for i in hw:
			ci.draw_texture_rect(pip, R.call(Rect2(PIPS[i][0], PIPS[i][1], 8, 8)), false)

	_gauge(ci, R.call(HP_R), OSkin.tex("pf/pmi_hp"), float(d.get("hp", 0.0)), float(d.get("max_hp", 1.0)))
	_gauge(ci, R.call(MP_R), OSkin.tex("pf/pmi_mp"), float(d.get("mp", 0.0)), float(d.get("max_mp", 1.0)))
	var fs: = 9.0 * s
	var hr: Rect2 = R.call(Rect2(HP_R.position + Vector2(0, 1), HP_R.size))
	var mr: Rect2 = R.call(Rect2(MP_R.position + Vector2(0, 1), MP_R.size))
	UiTheme.text(ci, Vector2(hr.position.x, UiTheme.baseline(hr.position.y, hr.size.y, fs)), "%d / %d" % [int(d.get("hp", 0)), int(d.get("max_hp", 0))], fs, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, hr.size.x, true)
	UiTheme.text(ci, Vector2(mr.position.x, UiTheme.baseline(mr.position.y, mr.size.y, fs)), "%d / %d" % [int(d.get("mp", 0)), int(d.get("max_mp", 0))], fs, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x, true)
	var nr: Rect2 = R.call(NAME_R)
	var nfs: = 10.0 * s
	var nm: = str(d.get("name", ""))
	while nm.length() > 1 and UiTheme.text_w(nm, nfs, 700) > nr.size.x:
		nm = nm.substr(0, nm.length() - 1)
	UiTheme.text(ci, Vector2(nr.position.x + 2.0 * s, UiTheme.baseline(nr.position.y, nr.size.y, nfs)), nm, nfs, Color8(255, 255, 255), 700, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
	var lr: Rect2 = R.call(LV_R)
	UiTheme.text(ci, Vector2(lr.position.x, UiTheme.baseline(lr.position.y, lr.size.y, nfs)), "Lv.%d" % int(d.get("level", 1)), nfs, OSkin.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, lr.size.x, true)
	p148_job_icon(ci, R)
	return true

static func _gauge(ci: CanvasItem, r: Rect2, t: Texture2D, v: float, mx: float) -> void :
	var f: = clampf(v / maxf(1.0, mx), 0.0, 1.0)
	if f <= 0.0:
		return
	if t == null:
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Color8(200, 45, 45))
		return
	var ts: = t.get_size()
	ci.draw_texture_rect_region(t, Rect2(r.position, Vector2(r.size.x * f, r.size.y)), Rect2(0, 0, ts.x * f, ts.y))




const P148_JOB_R: = Rect2(52, 46, 24, 24)

static func p148_job_icon(ci: CanvasItem, R: Callable) -> void :
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc == null or not jc.has_method("is_active") or not jc.is_active():
		return
	var p: = "res://assets/ui/menu/job_%s.png" % (jc.job_kind() if jc.job_kind() in ["thief", "trader"] else "hunter")
	var rr: Rect2 = R.call(P148_JOB_R)
	var t: Texture2D = OSkin.small(p, int(round(rr.size.x)))
	if t != null:
		ci.draw_texture_rect(t, rr, false)
