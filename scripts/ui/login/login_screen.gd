extends "res://scripts/ui/login/login_kit.gd"





















signal login_requested(user: String, password: String, remember: bool)
signal register_requested(data: Dictionary)
signal question_requested(user: String)
signal reset_requested(user: String, answer: String, new_password: String)
signal mode_changed(mode: String)
signal forgot_email_requested(email: String, captcha_id: String, code: String)
signal captcha_requested()

const BG_COL: = Color8(12, 11, 9)
const ART_W: = 960.0
const ART_H: = 559.0
const CARD_W: = 280.0
const FIELD_H: = 28.0
const GAP: = 8.0
const PAD: = 22.0

var mode: = "login"
var remember: = true
var questions: Array = []
var q_idx: = 0
var question = null
var e_user: LineEdit
var e_pass: LineEdit
var e_pass2: LineEdit
var e_mail: LineEdit
var e_answer: LineEdit
var _bg: Texture2D
var _card: = Rect2()
var _ctop: = 0.0
var _rows: = {}

func _ready() -> void :
	super._ready()
	if load("res://scripts/boot/cache_repair.gd").take_notice():
		info_text = "Cache cleared - the first start may be slower."
	_bg = art_tex("bg_1")
	e_user = make_edit(25, Txt.t("login.user"))
	e_pass = make_edit(64, Txt.t("login.pass"))
	e_pass.secret = true
	e_pass.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	e_pass2 = make_edit(64, Txt.t("login.pass2"))
	e_pass2.secret = true
	e_pass2.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	e_mail = make_edit(120, Txt.t("login.mail"))
	e_mail.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	e_answer = make_edit(64, Txt.t("login.answer"))
	e_user.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	for e in [e_user, e_pass, e_pass2, e_mail]:
		ascii_only(e)
	e_answer.max_length = 64
	for e in _edits:
		e.text_changed.connect( func(_t): redraw())
	e_user.text_submitted.connect( func(_t): _next_from(e_user))
	e_pass.text_submitted.connect( func(_t): _next_from(e_pass))
	e_pass2.text_submitted.connect( func(_t): _next_from(e_pass2))
	e_mail.text_submitted.connect( func(_t): _next_from(e_mail))
	e_answer.text_submitted.connect( func(_t): _next_from(e_answer))


func set_mode(m: String) -> void :
	mode = m
	error_text = ""
	question = null
	e_user.max_length = 25
	e_answer.max_length = 12 if m == "forgot" else 64
	e_answer.text = ""
	e_pass.text = ""
	e_pass2.text = ""
	e_user.editable = true
	_relayout()
	mode_changed.emit(m)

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

func set_questions(list_q: Array) -> void :
	questions = list_q
	q_idx = clampi(q_idx, 0, maxi(0, questions.size() - 1))
	redraw()

func set_question(q) -> void :
	question = q
	e_answer.text = ""
	e_pass.text = ""
	e_pass2.text = ""
	e_user.editable = q == null
	_relayout()

func clear_passwords() -> void :
	e_pass.text = ""
	e_pass2.text = ""

func main_enabled() -> bool:
	if busy:
		return false
	if mode == "forgot":
		return e_mail.text.strip_edges() != "" and e_answer.text.strip_edges() != "" and p_cap_id != ""
	if e_user.text.strip_edges() == "":
		return false
	match mode:
		"register":
			return e_pass.text != "" and e_pass2.text != "" and e_mail.text.strip_edges() != ""
	return e_pass.text != ""

func main_label() -> String:
	match mode:
		"forgot":
			return Txt.t("login.send")
		"register":
			return Txt.t("login.signup")
	return Txt.t("login.login")


func _art_rect() -> Rect2:
	var s: = _css.y / ART_H
	if _css.x / _css.y < ART_W / ART_H:
		s = _css.x / ART_W
	var w: = ART_W * s
	return Rect2((_css.x - w) * 0.5, 0.0, w, ART_H * s)

func _fields() -> Array:
	match mode:
		"register":
			return [[e_user, "login.user"], [e_pass, "login.pass"], [e_pass2, "login.pass2"], [e_mail, "login.mail"]]
		"forgot":
			return [[e_mail, "login.mail"], ["captcha", ""], [e_answer, "login.captcha"]]
	return [[e_user, "login.user"], [e_pass, "login.pass"], ["remember", ""]]

func _layout() -> void :
	var ar: = _art_rect()

	var sc: = ar.size.x / ART_W
	var ab: = Rect2(ar.position.x + 562.0 * sc, ar.position.y + 143.0 * sc, 359.0 * sc, 246.0 * sc).grow(6.0)
	if p213_scene:
		ab = p213_card_box()
	var cw: = minf(maxf(CARD_W, ab.size.x), _css.x - 16.0)
	var inner: = minf(cw, CARD_W) - PAD * 2.0

	var h: = 16.0 + 17.0 + 5.0 + 12.0 + 12.0
	var fl: = _fields()
	for f in fl:
		h += _row_h(f[0], inner) + GAP
	var m: = error_text if error_text != "" else info_text
	h += msg_h(m, inner, 11.0, 5) + (4.0 if m != "" else 0.0)
	h += 30.0 + (6.0 + 16.0 if mode == "login" else 0.0) + 14.0
	if mode == "login" and error_text == P19E_NOT_FOUND:
		h += 20.0
	var ch: = minf(maxf(h, ab.size.y), _css.y - 12.0)
	var cx: = ab.get_center().x
	var cy: = ab.get_center().y
	var cxl: = clampf(cx - cw * 0.5, 8.0, _css.x - cw - 8.0)
	var y: = clampf(cy - ch * 0.5, 6.0, maxf(6.0, _css.y - ch - 6.0))
	_card = Rect2(cxl, y, cw, maxf(ch, h))
	_ctop = y + maxf(0.0, (_card.size.y - h) * 0.5)
	var x: = cxl + (cw - inner - PAD * 2.0) * 0.5

	_rows.clear()
	var yy: = _ctop + 16.0 + 17.0 + 5.0 + 12.0 + 12.0
	var used: Array = []
	for f in fl:
		if f[0] is LineEdit:
			used.append(f[0])
	for e in _edits:
		if not used.has(e):
			e.visible = false
	for f in fl:
		var rh: = _row_h(f[0], inner)
		var r: = Rect2(x + PAD, yy, inner, rh)
		if f[0] is LineEdit:
			var le: LineEdit = f[0]
			le.placeholder_text = Txt.t(f[1])
			le.visible = visible
			place_edit(le, r, 12.0)
		else:
			_rows[f[0]] = r
		yy += rh + GAP
	_rows["msg"] = Rect2(x + PAD, yy, inner, msg_h(m, inner, 11.0, 5))
	yy += msg_h(m, inner, 11.0, 5) + (4.0 if m != "" else 0.0)
	if mode == "login" and error_text == P19E_NOT_FOUND:
		_rows["noacct"] = Rect2(x + PAD, yy, inner, 16.0)
		yy += 16.0 + 4.0
	var bw: = (inner - GAP) * 0.5
	_rows["main"] = Rect2(x + PAD, yy, bw, 30.0)
	_rows["alt"] = Rect2(x + PAD + bw + GAP, yy, bw, 30.0)
	yy += 30.0
	if mode == "login":
		_rows["forgot"] = Rect2(x + PAD, yy + 6.0, inner, 16.0)

func _row_h(f, inner: float) -> float:
	if f is String and f == "remember":
		return 20.0
	if f is String and f == "captcha":
		return 48.0
	if f is String and f == "qtext":
		return maxf(14.0, msg_h(str(question.get("question", "")) if question is Dictionary else "", inner, 11.0, 3))
	return FIELD_H


func _draw_bg() -> void :
	if p213_scene:
		p213_draw_scene()
		return
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), BG_COL)
	art(_bg, _art_rect())

func _draw_window() -> void :
	panel(_card, true)
	var x: = _card.position.x
	var w: = _card.size.x
	var y: = _ctop + 16.0
	spaced(Vector2(x, y + 15.0), w, Txt.t("login.title"), 17.0, 3.0)
	_p19j_dev_tag()
	var sub: = Txt.t("login.tagline")
	if mode == "register":
		sub = Txt.t("login.sub_register")
	elif mode == "forgot":
		sub = Txt.t("login.sub_forgot")
	itxt(Vector2(x + 8.0, y + 17.0 + 5.0 + 11.0), fit(sub, 11.0, 400, w - 16.0), 11.0, UiTheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, w - 16.0)
	if _rows.has("remember"):
		check(_rows.remember, "remember", Txt.t("login.remember"), remember, 11.0)
	if _rows.has("question"):
		var qr: Rect2 = _rows.question
		var qtext: = str(questions[q_idx].get("text", "")) if q_idx < questions.size() and questions[q_idx] is Dictionary else "…"
		_q_selector(qr, qtext)
	if _rows.has("qtext") and question is Dictionary:
		var r: Rect2 = _rows.qtext
		msg(r.position - Vector2(0, 2), r.size.x, str(question.get("question", "")), UiTheme.TEXT, 11.0)
	if _rows.has("captcha"):
		p_cap_draw(_rows.captcha)
	var mr: Rect2 = _rows.msg
	if error_text != "":
		msg(mr.position, mr.size.x, error_text, UiTheme.RED_WARN.lightened(0.25), 11.0, 5)
	elif info_text != "":
		msg(mr.position, mr.size.x, info_text, K_OK.lightened(0.2), 11.0, 5)
	button(_rows.main, "main", main_label(), "primary", not main_enabled(), 12.0)
	var alt: = Txt.t("login.signup") if mode == "login" else Txt.t("login.back")
	button(_rows.alt, "alt", alt, "", busy, 12.0)
	if _rows.has("forgot"):
		link(_rows.forgot, "forgot" if not busy else "x:forgot", Txt.t("login.forgot"), 11.0)
	if _rows.has("noacct"):
		link(_rows.noacct, "noacct" if not busy else "x:noacct", "No account? Register", 11.0)
	p_rep_draw()

func _q_selector(r: Rect2, value: String) -> void :
	var bw: = r.size.y
	box(Rect2(r.position.x + bw + 4.0, r.position.y, r.size.x - 2.0 * (bw + 4.0), r.size.y), 4.0, Color(0, 0, 0, 0.35), UiTheme.LINE_SOFT)
	for pair in [[Rect2(r.position, Vector2(bw, bw)), "q:prev", "‹"], [Rect2(r.end.x - bw, r.position.y, bw, bw), "q:next", "›"]]:
		var down: bool = _down == pair[1]
		box(pair[0], 4.0, Color(1, 1, 1, 0.16) if down else Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.35))
		txt(Vector2(pair[0].position.x, UiTheme.baseline(pair[0].position.y, pair[0].size.y, 16.0) - 1.0), pair[2], 16.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, pair[0].size.x)
		hit_add(pair[0], pair[1])
	var vw: = r.size.x - 2.0 * (bw + 4.0) - 12.0
	txt(Vector2(r.position.x + bw + 10.0, UiTheme.baseline(r.position.y, r.size.y, 10.5)), fit(value, 10.5, 400, vw), 10.5, UiTheme.TEXT, 400, HORIZONTAL_ALIGNMENT_CENTER, vw)


func spaced(pos: Vector2, w: float, s: String, fs: float, sp: float) -> void :
	var total: = 0.0
	for ch in s:
		total += tw(ch, fs, 700) + sp
	total -= sp
	var xx: = pos.x + (w - total) * 0.5
	for ch in s:
		txt(Vector2(xx, pos.y), ch, fs, UiTheme.TEXT, 700)
		xx += tw(ch, fs, 700) + sp


func _tap(id: String) -> void :
	match id:
		"main":
			submit()
		"alt":
			info_text = ""
			set_mode("register" if mode == "login" else "login")
		"forgot":
			info_text = ""
			set_mode("forgot")
		"noacct":
			info_text = ""
			set_mode("register")
		"remember":
			remember = not remember
			redraw()
		"cap:new":
			captcha_requested.emit()
		"q:prev", "q:next":
			if questions.size() > 0:
				q_idx = (q_idx + (1 if id == "q:next" else -1) + questions.size()) % questions.size()
				redraw()
		"repair":
			p_rep_ask = true
			for e in _edits:
				e.visible = false
			redraw()
		"repair:cancel":
			p_rep_ask = false
			_relayout()
		"repair:ok":
			p_rep_ask = false
			busy = true
			info_text = "Repairing - the game restarts…"
			_relayout()
			load("res://scripts/boot/cache_repair.gd").run(get_tree())

func _next_from(e: LineEdit) -> void :
	var order: Array = []
	for f in _fields():
		if f[0] is LineEdit:
			order.append(f[0])
	var i: = order.find(e)
	if i >= 0 and i + 1 < order.size():
		(order[i + 1] as LineEdit).grab_focus()
	else:
		release_now()
		submit()

func submit() -> void :
	if not main_enabled():
		return
	error_text = ""
	var user: = e_user.text.strip_edges()
	match mode:
		"login":
			login_requested.emit(user, e_pass.text, remember)
		"register":
			if e_pass.text != e_pass2.text:
				set_error(Txt.t("login.mismatch"))
				return
			register_requested.emit({"userId": user, "password": e_pass.text, "email": e_mail.text.strip_edges()})
		"forgot":
			forgot_email_requested.emit(e_mail.text.strip_edges(), p_cap_id, e_answer.text.strip_edges())
	redraw()


const P19E_NOT_FOUND: = "Account not found."


func _p19j_dev_tag() -> void :
	var net: = get_node_or_null("/root/Net")
	if net == null or not net.has_method("is_dev") or not net.is_dev():
		return
	var host: = str(net.origin).replace("https://", "").replace("http://", "")

	var bar: = Rect2(0.0, 0.0, _css.x, 24.0)
	box(bar, 0.0, Color(0.78, 0.08, 0.08, 0.96), Color(1, 1, 1, 0.9))
	txt(Vector2(0.0, UiTheme.baseline(0.0, 24.0, 14.0)), "DEV SERVER  -  %s  -  not live" % host, 14.0, Color.WHITE, 800, HORIZONTAL_ALIGNMENT_CENTER, _css.x)
	var r: = Rect2(_card.position.x + 8.0, _card.position.y + 6.0, 44.0, 16.0)
	box(r, 3.0, Color(0.75, 0.1, 0.1, 0.95), Color(1, 1, 1, 0.9))
	txt(Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 11.0)), "DEV", 11.0, Color.WHITE, 800, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	txt(Vector2(r.end.x + 6.0, UiTheme.baseline(r.position.y, r.size.y, 9.5)), host, 9.5, Color(1, 0.7, 0.7), 400)




var p213_scene: = false:
	set(v):
		if v != p213_scene:
			p213_scene = v
			if is_inside_tree():
				_relayout()

var p213_logo: Texture2D = null

func p213_bars() -> Vector2:
	return Vector2(clampf(_css.y * 0.143, 44.0, 96.0), clampf(_css.y * 0.155, 56.0, 104.0))

func p213_card_box() -> Rect2:
	var b: = p213_bars()
	var w: = maxf(CARD_W, _css.x * 0.3)
	var top: = b.x
	var h: = _css.y - b.x - b.y
	return Rect2(_css.x * 0.7 - w * 0.5, top, w, h)

func p213_draw_scene() -> void :
	var b: = p213_bars()
	letterbox(cs_tex("blackbar_up_europe"), 0.0, b.x, true)
	letterbox(cs_tex("blackbar_down_europe"), _css.y - b.y, b.y, false)
	if p213_logo == null:
		p213_logo = art_tex("logo")
	if p213_logo == null and ResourceLoader.exists("res://assets/ui/screens/logo.webp"):
		p213_logo = load("res://assets/ui/screens/logo.webp")
	if p213_logo != null:
		var ts: = p213_logo.get_size()
		var mid_h: = _css.y - b.x - b.y
		var lw: = minf(_css.x * 0.36, mid_h * 0.62 * ts.x / maxf(1.0, ts.y))
		var lh: = lw * ts.y / maxf(1.0, ts.x)
		var cx: = _css.x * 0.27
		art(p213_logo, Rect2(cx - lw * 0.5, b.x + (mid_h - lh) * 0.42, lw, lh))




var p_rep_ask: = false

func p_rep_rect() -> Rect2:
	var w: = 108.0
	var h: = 30.0
	if p213_scene:
		var b: = p213_bars()
		return Rect2(14.0, _css.y - b.y + (b.y - h) * 0.5, w, h)
	return Rect2(12.0, _css.y - h - 12.0, w, h)

func p_rep_draw() -> void :
	art_button(p_rep_rect(), "repair", "Repair", "button_europe", busy, 12.0)
	if not p_rep_ask:
		return
	box(Rect2(Vector2.ZERO, _css), 0.0, Color(0, 0, 0, 0.62))
	hit_add(Rect2(Vector2.ZERO, _css), "x:modal")
	var pw: = minf(340.0, _css.x - 32.0)
	var r: = Rect2((_css.x - pw) * 0.5, _css.y * 0.5 - 86.0, pw, 172.0)
	panel(r, true)
	gold_title(Vector2(r.position.x, r.position.y + 28.0), "Repair", 15.0, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	msg(Vector2(r.position.x + 18.0, r.position.y + 42.0), r.size.x - 36.0, 
		"The game restarts. The first start rebuilds the graphics cache and may be slower. Your account, settings and downloads are kept.", 
		UiTheme.TEXT, 11.0, 5)
	var bw: = (r.size.x - 48.0) * 0.5
	art_button(Rect2(r.position.x + 16.0, r.end.y - 44.0, bw, 30.0), "repair:ok", "Repair", "warning_button", false, 12.0)
	art_button(Rect2(r.end.x - 16.0 - bw, r.end.y - 44.0, bw, 30.0), "repair:cancel", "Cancel", "warning_button", false, 12.0)


var p_cap_id: = ""
var p_cap_tex: Texture2D = null

func set_captcha(id: String, tex: Texture2D) -> void :
	p_cap_id = id
	p_cap_tex = tex
	e_answer.text = ""
	redraw()

func p_cap_draw(r: Rect2) -> void :
	var lw: = 70.0
	var ir: = Rect2(r.position, Vector2(r.size.x - lw - 6.0, r.size.y))
	box(ir, 4.0, Color(0.92, 0.92, 0.9, 1.0), UiTheme.LINE_SOFT)
	if p_cap_tex != null:
		var ts: = p_cap_tex.get_size()
		var s: = minf((ir.size.x - 8.0) / maxf(1.0, ts.x), (ir.size.y - 6.0) / maxf(1.0, ts.y))
		var sz: = ts * s
		art(p_cap_tex, Rect2(ir.get_center() - sz * 0.5, sz))
	else:
		itxt(Vector2(ir.position.x, UiTheme.baseline(ir.position.y, ir.size.y, 11.0)), "…", 11.0, UiTheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, ir.size.x)
	link(Rect2(r.end.x - lw, r.position.y + (r.size.y - 16.0) * 0.5, lw, 16.0), "cap:new" if not busy else "x:cap", Txt.t("login.new_code"), 11.0)
