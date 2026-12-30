extends "res://scripts/ui/party_kit.gd"










var gw = null
var prompt_order: = 1
var _panels: Array = []
var _sigv: = ""
var _bottom: = 0.0

func _ready() -> void :
	super._ready()
	modal = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	( func(): refresh()).call_deferred()

func _in_world() -> bool:
	if root == null or root.get("top") == null:
		return true
	return bool(root.top.visible)


func wanted() -> bool:
	return gw != null and _in_world() and gw.invite is Dictionary

func tick_secs() -> float:
	return 1.0

func expired(now: float) -> bool:
	if rq_on and gw.invite is Dictionary:
		return _rqb().expired()
	return gw.invite is Dictionary and float(gw.invite.get("expiresAt", 0)) <= now

func on_expire() -> void :
	gw.expire_invite()

func signature(now: float) -> String:
	return "g%d" % _secs(gw.invite.get("expiresAt", 0), now) if gw.invite is Dictionary else ""


func refresh() -> void :
	if not is_inside_tree():
		return
	var w: = wanted()
	if w != visible:
		visible = w
		if not w:
			_bottom = 0.0
			_restack_others.call_deferred()
	_want_tick(w, tick_secs())
	if visible and get_parent() != null and get_index() != get_parent().get_child_count() - 1:
		get_parent().move_child(self, -1)
	_sigv = ""
	if visible:
		_relayout()

func covers_point(pos: Vector2) -> bool:
	if not visible:
		return false
	for r in _panels:
		if (r as Rect2).has_point(pos):
			return true
	return false

func _has_point(pt: Vector2) -> bool:
	return covers_point(pt)

func bottom_css() -> float:
	return _bottom if visible else 0.0

static func _secs(exp_at, now: float) -> int:
	return maxi(0, int(ceil((float(exp_at) - now) / 1000.0)))

func _on_tick() -> void :
	if gw == null:
		return
	var now: = now_ms()
	if expired(now):
		on_expire()
		return
	if wanted() != visible:
		refresh()
		return
	if not visible:
		return
	var s: = signature(now) + "|%d" % int(_stack_top())
	if s != _sigv:
		_sigv = s
		queue_redraw()

func _relayout() -> void :
	if not visible or not is_inside_tree():
		return
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	_css = vs / k
	W = _css.x
	H = _css.y
	_win = Rect2(Vector2.ZERO, vs)
	queue_redraw()


func _stack_top() -> float:
	var y: = P174_Y
	if root == null or not (root.get("windows") is Dictionary):
		return y
	var pw = root.windows.get("party")
	if pw != null and pw.get("prompts") != null and pw.prompts.visible:
		for r in pw.prompts.get("_panels"):
			y = maxf(y, (r as Rect2).end.y / k + 8.0)
	for id in root.windows:
		var w = root.windows[id]
		if w == null or w == gw:
			continue
		var p = w.get("prompt")
		if p != null and p != self and p.visible and int(p.get("prompt_order")) < prompt_order and p.has_method("bottom_css"):
			var b: float = p.bottom_css()
			if b > 0.0:
				y = maxf(y, b + 8.0)
	return y

func _draw() -> void :
	_hits.clear()
	_panels.clear()
	_ci = self
	_o = Vector2.ZERO
	if gw == null:
		return
	var b: = draw_toast(_stack_top())
	if b != _bottom:
		_bottom = b
		_restack_others.call_deferred()


func _restack_others() -> void :
	if root == null or not (root.get("windows") is Dictionary):
		return
	for id in root.windows:
		var w = root.windows[id]
		var p = w.get("prompt") if w != null else null
		if p != null and p != self and p.visible and int(p.get("prompt_order")) > prompt_order:
			p.queue_redraw()

func _toast_box(y: float, w: float, h: float) -> Rect2:
	var r: = Rect2(minf(P174_X, maxf(4.0, _css.x - w - 4.0)), y, w, h)
	box(r, 8.0, UiTheme.BG, PANEL_BORDER)
	_panels.append(_rc(r))
	hit_add(r, "toast")
	return r


func bold_lines(bold: String, rest: String, fs: float, maxw: float) -> Array:
	var lines: Array = []
	var words: = (bold + " " + rest).split(" ", false)
	var cur: = ""
	for wd in words:
		var cand: String = wd if cur == "" else cur + " " + wd
		if cur == "" or _mixed_w(cand, bold, fs) <= maxw:
			cur = cand
		else:
			lines.append(cur)
			cur = wd
	if cur != "":
		lines.append(cur)
	return lines


func _mixed_w(s: String, bold: String, fs: float) -> float:
	if s.begins_with(bold):
		return tw(bold, fs, 700) + tw(s.substr(bold.length()), fs)
	return tw(s, fs)

func draw_bold_lines(lines: Array, bold: String, cx: float, y: float, fs: float) -> void :
	for i in lines.size():
		var s: String = lines[i]
		var ly: = y + i * (fs + 5.0)
		if i == 0 and s.begins_with(bold):
			var rest: = s.substr(bold.length())
			var w: = tw(bold, fs, 700) + tw(rest, fs)
			var x: = cx - w * 0.5
			txt(Vector2(x, ly), bold, fs, UiTheme.TEXT, 700)
			txt(Vector2(x + tw(bold, fs, 700), ly), rest, fs, UiTheme.TEXT_DIM)
		else:
			txt(Vector2(cx - tw(s, fs) * 0.5, ly), s, fs, UiTheme.TEXT_DIM)

func actions_row(r: Rect2, y: float, a_id: String, a_lbl: String, b_id: String, b_lbl: String) -> void :
	var bw: = minf(116.0, (r.size.x - 28.0) * 0.5)
	var x0: = r.position.x + (r.size.x - bw * 2.0 - 8.0) * 0.5
	button(Rect2(x0, y, bw, 32.0), a_id, a_lbl)
	button(Rect2(x0 + bw + 8.0, y, bw, 32.0), b_id, b_lbl)


func draw_toast(y: float) -> float:
	if rq_on:
		var inv0: Dictionary = gw.invite
		_rqb().touch(str(inv0.get("guildId", "")) + "|" + str(inv0.get("expiresAt", "")) + "|" + str(inv0.get("fromName", "")))

		return rq_draw({"title": "Agreement window", "lines": ["[%s]has applied for your guild." % str(inv0.get("fromName", "")), 
			"Do you want to join [%s]guild?" % str(inv0.get("guildName", ""))], "yes": "Yes", "no": "No"}, y)
	var inv: Dictionary = gw.invite
	var w: = minf(P174_W, _css.x - 16.0)
	var bold: = str(inv.get("fromName", ""))
	var rest: = "invites you to join %s." % str(inv.get("guildName", ""))
	var lines: = bold_lines(bold, rest, 12.0, w - 24.0)
	var h: = 12.0 + lines.size() * 17.0 + 20.0 + 32.0 + 12.0
	var r: = _toast_box(y, w, h)
	draw_bold_lines(lines, bold, r.get_center().x, y + 12.0 + 12.0, 12.0)
	var my: = y + 12.0 + lines.size() * 17.0 + 13.0
	txt(Vector2(r.position.x, my), "Expires in %ds" % _secs(inv.get("expiresAt", 0), now_ms()), 11.0, UiTheme.TEXT_OFF, 400, HORIZONTAL_ALIGNMENT_CENTER, w)
	actions_row(r, r.end.y - 12.0 - 32.0, "yes", "Accept", "no", "Decline")
	return r.end.y

func _on_tap(id: String) -> void :
	match id:
		"yes", "rq_yes": gw.respond_invite(true)
		"no", "rq_no": gw.respond_invite(false)





const P174_X: = 136.0
const P174_Y: = 104.0
const P174_W: = 210.0




const ReqBox: = preload("res://scripts/ui/req_box.gd")
static var rq_on: = true
var _rq = null
var _rq_idx: = -1

func rq_kind() -> String:
	return "guild"

func _rqb():
	if _rq == null:
		_rq = ReqBox.new(rq_kind())
	return _rq

func rq_draw(spec: Dictionary, y: float) -> float:
	var rb: Rect2 = _rqb().rect(_css)
	var down: = _down.trim_prefix("rq_") if _down.begins_with("rq_") else ""
	var hits: Array = _rqb().draw(self, rb, k, spec, down)
	_panels.append(_rc(rb))
	for h in hits:
		hit_add(h[0], "rq_" + str(h[1]))
	return y

func _gui_input(ev: InputEvent) -> void :
	if rq_on and ev is InputEventScreenTouch and ev.pressed and _rq_idx == -1 and hit_at(ev.position) == "rq_title":
		_rq_idx = ev.index
		_rqb().drag_begin(ev.position, _css)
		accept_event()
		return
	if _rq_idx != -1:
		if ev is InputEventScreenDrag and ev.index == _rq_idx:
			if _rqb().drag_move(ev.position, k, _css):
				queue_redraw()
			accept_event()
			return
		if ev is InputEventScreenTouch and not ev.pressed and ev.index == _rq_idx:
			_rq_idx = -1
			_rqb().drag_end()
			queue_redraw()
			accept_event()
			return
	super._gui_input(ev)
