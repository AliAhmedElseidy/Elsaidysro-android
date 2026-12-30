extends Control







signal closed

const MAX_W: = 700.0
const TITLE_H: = 40.0

var root = null
var k: = 2.0
var _panel_r: = Rect2()
var _scroll: ScrollContainer
var _box: VBoxContainer
var _built: = false

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_box)
	get_viewport().size_changed.connect(_relayout)

func open(_arg = null) -> void :
	if visible:
		return
	if not _built:


		for block in _text().split("""

""", false):
			var l: = Label.new()
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.add_theme_color_override("font_color", UiTheme.TEXT)
			l.text = block
			_box.add_child(l)
		_built = true
	visible = true
	_relayout()
	_scroll.scroll_vertical = 0

func close() -> void :
	if not visible:
		return
	visible = false
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["chat"]

func _has_point(_pt: Vector2) -> bool:
	return visible

func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var s: = get_viewport_rect().size
	var w: = minf(MAX_W * k, s.x - 16.0 * k)
	var h: = s.y - 12.0 * k
	_panel_r = Rect2((s.x - w) * 0.5, (s.y - h) * 0.5, w, h)
	_scroll.position = _panel_r.position + Vector2(14.0, TITLE_H + 6.0) * k
	_scroll.size = _panel_r.size - Vector2(28.0, TITLE_H + 14.0) * k
	_box.custom_minimum_size = Vector2(_scroll.size.x - 10.0 * k, 0)
	for l in _box.get_children():
		(l as Label).add_theme_font_size_override("font_size", int(11.0 * k))
	queue_redraw()

func _close_rect() -> Rect2:
	return Rect2(_panel_r.end.x - 44.0 * k, _panel_r.position.y, 44.0 * k, TITLE_H * k)

func _draw() -> void :
	draw_rect(Rect2(Vector2.ZERO, size), Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.38))
	UiTheme.rrect(self, _panel_r, 8.0 * k, UiTheme.BG, UiTheme.LINE_SOFT, 1.0)
	UiTheme.text(self, _panel_r.position + Vector2(14.0 * k, 26.0 * k), "About", 14.0 * k, UiTheme.TEXT, 700)
	var c: = _close_rect()
	UiTheme.text(self, c.position + Vector2(0, 26.0 * k), "✕", 14.0 * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
	draw_rect(Rect2(_panel_r.position.x, _panel_r.position.y + TITLE_H * k, _panel_r.size.x, maxf(1.0, 0.5 * k)), UiTheme.LINE_SOFT)

func _gui_input(ev: InputEvent) -> void :
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not tap:
		return
	var p: Vector2 = (ev as InputEventMouseButton).position if ev is InputEventMouseButton else (ev as InputEventScreenTouch).position
	if _close_rect().has_point(p) or not _panel_r.has_point(p):
		close()
		accept_event()

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _text() -> String:
	var out: = PackedStringArray()
	var ver: = str(Engine.get_meta(&"jobsro_version")) if Engine.has_meta(&"jobsro_version") else ""
	var vi: = Engine.get_version_info()
	out.append("JOB SRO" + ((" · " + ver) if ver != "" else ""))
	out.append("")
	out.append("This game uses Godot Engine %s (godotengine.org)." % str(vi.get("string", "")))
	out.append("")
	out.append("GODOT ENGINE LICENCE")
	out.append(Engine.get_license_text().strip_edges())
	out.append("")
	out.append("THIRD-PARTY COMPONENTS INCLUDED IN GODOT ENGINE")
	for comp in Engine.get_copyright_info():
		var parts: Array = comp.get("parts", [])
		var lic: = PackedStringArray()
		var holders: = PackedStringArray()
		for part in parts:
			if str(part.get("license", "")) != "" and not lic.has(str(part.license)):
				lic.append(str(part.license))
			for cr in part.get("copyright", []):
				holders.append(str(cr))
		out.append("• %s — %s" % [str(comp.get("name", "")), ", ".join(lic)])
		for h in holders:
			out.append("    © " + h)
	out.append("")
	out.append("LICENCE TEXTS")
	var li: Dictionary = Engine.get_license_info()
	var names: = li.keys()
	names.sort()
	for n in names:
		out.append("")
		out.append("— " + str(n) + " —")
		out.append(str(li[n]).strip_edges())
	return "\n".join(out)
