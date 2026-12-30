extends Control






signal closed

const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const W: = 360.0
const ROW_H: = 30.0
const BTN_H: = 26.0

var root = null
var k: = 2.0
var title: = ""
var body: = ""
var buttons: Array = []
var rows: Array = []
var list_h: = 0.0
var win_w: = W
var cols: Array = []
var selected: = ""
var footer: = ""
var _win: = Rect2()
var _list: = Rect2()
var _hits: Array = []
var _down: = ""
var _scroll: = 0.0
var _press_y: = -1.0
var _moved: = false
var edit: LineEdit = null

func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func open(arg = null) -> void :
	k = UiTheme.k(get_viewport())
	_scroll = 0.0
	setup(arg)
	visible = true
	queue_redraw()

func setup(_arg) -> void :
	pass

func close() -> void :
	if not visible:
		return
	visible = false
	if edit != null:
		edit.release_focus()
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func _has_point(_pt: Vector2) -> bool:
	return visible

func on_button(_id: String) -> void :
	pass

func on_row(_id: String) -> void :
	pass

func add_edit(placeholder: String, max_len: int) -> void :
	if edit != null:
		return
	edit = LineEdit.new()
	edit.placeholder_text = placeholder
	edit.max_length = max_len
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.022, 0.028, 0.95)
	sb.border_color = Color(0.72, 0.62, 0.38, 0.9)
	sb.set_border_width_all(1)
	edit.add_theme_stylebox_override("normal", sb)
	edit.add_theme_stylebox_override("focus", sb)
	edit.add_theme_color_override("font_color", Color.WHITE)
	edit.text_submitted.connect( func(_t): on_button("ok"))
	add_child(edit)

func _layout() -> void :
	var vs: = get_viewport_rect().size / k
	var w: = minf(win_w, vs.x - 24.0)
	var lines: = _wrap(body, 12.0, w - 40.0) if body != "" else []
	var h: = 50.0 + top_pad + lines.size() * 17.0 + (12.0 if lines.size() > 0 else 0.0)
	if edit != null:
		h += 40.0
	if list_h > 0.0:
		h += list_h + 10.0 + (20.0 if not cols.is_empty() else 0.0)
	if footer != "":
		h += 20.0
	h += BTN_H + 26.0
	h = minf(h, vs.y - 16.0)
	_win = Rect2((vs.x - w) * 0.5, (vs.y - h) * 0.5, w, h)

func _wrap(t: String, fs: float, width: float) -> Array:
	var out: Array = []
	for para in t.split("\n"):
		var line: = ""
		for word in para.split(" "):
			var trial: = word if line == "" else line + " " + word
			if UiTheme.text_w(trial, fs * k, 400) / k > width and line != "":
				out.append(line)
				line = word
			else:
				line = trial
		out.append(line)
	return out

func _draw() -> void :
	if not visible:
		return
	_layout()
	_hits.clear()
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, 0.35))
	var r: = Rect2(_win.position * k, _win.size * k)
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, r, k):
		draw_rect(r, Color(0.05, 0.05, 0.06, 0.96))
	UiTheme.text(self, Vector2(r.position.x, r.position.y + 25.0 * k), title, 13.0 * k, OSkin.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var y: = _win.position.y + 50.0 + top_pad
	for ln in (_wrap(body, 12.0, _win.size.x - 40.0) if body != "" else []):
		UiTheme.text(self, Vector2(r.position.x, (y + 12.0) * k), ln, 12.0 * k, UiTheme.TEXT, 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		y += 17.0
	if body != "":
		y += 12.0
	if edit != null:
		edit.position = Vector2(_win.position.x + 30.0, y) * k
		edit.size = Vector2(_win.size.x - 60.0, 30.0) * k
		edit.add_theme_font_size_override("font_size", int(14.0 * k))
		y += 40.0
	if list_h > 0.0 and not cols.is_empty():
		var hx: = _win.position.x + 18.0
		for c in cols:
			var cw: = (_win.size.x - 36.0) * float(c[1])
			UiTheme.text(self, Vector2(hx * k, (y + 13.0) * k), str(c[0]), 11.0 * k, UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, cw * k)
			hx += cw
		y += 20.0
	if list_h > 0.0:
		_list = Rect2(_win.position.x + 18.0, y, _win.size.x - 36.0, minf(list_h, _win.end.y - BTN_H - 26.0 - (20.0 if footer != "" else 0.0) - y))
		var lr: = Rect2(_list.position * k, _list.size * k)
		draw_rect(lr, Color(0, 0, 0, 0.45))
		draw_rect(lr, Color(1, 1, 1, 0.15), false, maxf(1.0, k * 0.5))
		var max_scroll: = maxf(0.0, rows.size() * ROW_H - _list.size.y)
		_scroll = clampf(_scroll, 0.0, max_scroll)
		for i in rows.size():
			var ry: = _list.position.y + i * ROW_H - _scroll
			if ry + ROW_H < _list.position.y or ry > _list.end.y:
				continue
			var row: Array = rows[i]
			var rr: = Rect2(_list.position.x + 2.0, ry + 1.0, _list.size.x - 4.0, ROW_H - 2.0)
			var vis: = Rect2(rr.position * k, rr.size * k).intersection(lr)
			if vis.size.y <= 0.0:
				continue
			var on: = bool(row[2])
			if (_down == "row:" + str(row[0]) and on) or (selected != "" and str(row[0]) == selected):
				draw_rect(vis, Color(1, 1, 1, 0.12))
			var col: = UiTheme.TEXT if on else UiTheme.TEXT_OFF
			if row[1] is Array and rr.position.y >= _list.position.y - 0.5 and rr.end.y <= _list.end.y + 0.5:
				_draw_cells(rr, row, col, on)
			elif rr.position.y >= _list.position.y - 0.5 and rr.end.y <= _list.end.y + 0.5:
				UiTheme.text(self, Vector2((rr.position.x + 8.0) * k, (rr.position.y + ROW_H * 0.5 + 4.0) * k), str(row[1]), 12.0 * k, col, 700 if on else 400)
				if str(row[3]) != "":
					var sw: = UiTheme.text_w(str(row[3]), 10.5 * k, 400)
					UiTheme.text(self, Vector2(rr.end.x * k - sw - 8.0 * k, (rr.position.y + ROW_H * 0.5 + 4.0) * k), str(row[3]), 10.5 * k, UiTheme.TEXT_DIM if on else UiTheme.TEXT_OFF, 400)
			_hits.append([vis, "row", str(row[0]), on])
		y = _list.end.y + 10.0
	if footer != "":
		UiTheme.text(self, Vector2(r.position.x, (_win.end.y - BTN_H - 26.0) * k), footer, 11.5 * k, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var n: = buttons.size()
	if n > 0:
		var bw: = minf(120.0, (_win.size.x - 36.0 - (n - 1) * 8.0) / n)
		var x: = _win.position.x + (_win.size.x - (bw * n + (n - 1) * 8.0)) * 0.5
		var by: = _win.end.y - BTN_H - 16.0
		for b in buttons:
			var br: = Rect2(Vector2(x, by) * k, Vector2(bw, BTN_H) * k)
			var st: = "disable" if not bool(b[2]) else ("press" if _down == "btn:" + str(b[0]) else "")
			if not OSkin.button(self, br, str(b[1]), st, 12.0 * k):
				draw_rect(br, Color(0.2, 0.2, 0.22))
				UiTheme.text(self, Vector2(br.position.x, br.position.y + br.size.y * 0.66), str(b[1]), 12.0 * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
			_hits.append([br, "btn", str(b[0]), bool(b[2])])
			x += bw + 8.0


func _draw_cells(rr: Rect2, row: Array, col: Color, on: bool) -> void :
	var x: = rr.position.x
	var cy: = (rr.position.y + ROW_H * 0.5 + 4.0) * k
	for i in mini(cols.size(), (row[1] as Array).size()):
		var cw: = _list.size.x * float(cols[i][1])
		var tx: = x
		var tw: = cw
		if i == 0:
			var ic = row[4] if row.size() > 4 else null
			if ic is Texture2D:
				draw_texture_rect(ic, Rect2((x + 4.0) * k, (rr.position.y + 2.0) * k, (ROW_H - 6.0) * k, (ROW_H - 6.0) * k), false, Color.WHITE if on else Color(1, 1, 1, 0.5))
				tx += ROW_H
				tw -= ROW_H
			else:
				tx += 8.0
				tw -= 8.0
		var t: = str(row[1][i])
		var fs: = 11.5 if i == 0 else 10.5
		while t.length() > 2 and UiTheme.text_w(t, fs * k, 400) / k > tw - 4.0:
			t = t.trim_suffix("…")
			t = t.substr(0, t.length() - 1) + "…"
		UiTheme.text(self, Vector2(tx * k, cy), t, fs * k, col, 700 if i == 0 and on else 400, 
			HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_CENTER, -1.0 if i == 0 else tw * k)
		x += cw

func _hit(p: Vector2) -> Array:
	for h in _hits:
		if (h[0] as Rect2).has_point(p) and bool(h[3]):
			return h
	return []

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_scroll += ( - ROW_H if ev.button_index == MOUSE_BUTTON_WHEEL_UP else ROW_H)
			queue_redraw()
		accept_event()
		return
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.pressed:
			var h: = _hit(ev.position)
			_down = (str(h[1]) + ":" + str(h[2])) if not h.is_empty() else ""
			_press_y = ev.position.y
			_moved = false
			if not Rect2(_win.position * k, _win.size * k).has_point(ev.position):
				_down = "out"
			queue_redraw()
		else:
			var d: = _down
			_down = ""
			queue_redraw()
			if _moved or ev.canceled:
				return
			if d == "out":
				close()
				return
			var h: = _hit(ev.position)
			if h.is_empty() or (str(h[1]) + ":" + str(h[2])) != d:
				return
			if str(h[1]) == "btn":
				on_button(str(h[2]))
			else:
				on_row(str(h[2]))
	elif ev is InputEventScreenDrag:
		accept_event()
		if _press_y >= 0.0 and absf(ev.position.y - _press_y) > 6.0 * k:
			_moved = true
			_down = ""
		if _moved and _list.size.y > 0.0:
			_scroll -= ev.relative.y / k
			queue_redraw()

func send(t: String, d: Dictionary) -> void :
	var net: = get_node_or_null("/root/Net")
	if net != null:
		net.send(t, d)

func toast(t: String) -> void :
	if root != null and root.has_method("toast"):
		root.toast(t)


var top_pad: = 0.0
