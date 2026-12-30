extends CanvasLayer






const ROWS_ABC: = [["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"], ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"], 
	["a", "s", "d", "f", "g", "h", "j", "k", "l"], ["SHIFT", "z", "x", "c", "v", "b", "n", "m", "BACK"], 
	["?123", "@", "SPACE", ".", "ENTER", "HIDE"]]
const ROWS_SYM: = [["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"], ["!", "@", "#", "$", "%", "&", "*", "(", ")", "-"], 
	["_", "+", "=", "/", ":", ";", "'", "\"", "?"], ["ABC", ",", "<", ">", "[", "]", "~", "|", "BACK"], 
	["ABC", "SPACE", ".", "ENTER", "HIDE"]]

var _panel: Panel
var _grid: VBoxContainer
var _shift: = false
var _sym: = false
var _target: Control = null
var _hidden_for: Control = null
var _t: = 0.0

func _ready() -> void :
	layer = 120
	_panel = Panel.new()
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.065, 0.96)
	sb.border_color = Color(1, 1, 1, 0.25)
	sb.set_border_width_all(1)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	add_child(_panel)
	p_skin_setup()
	_grid = VBoxContainer.new()
	_panel.add_child(_grid)
	_build()

func _build() -> void :
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	for row in (ROWS_SYM if _sym else ROWS_ABC):
		var hb: = HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_grid.add_child(hb)
		for k in row:
			var b: = Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.text = _label(str(k))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.size_flags_stretch_ratio = 4.0 if k == "SPACE" else (1.6 if str(k).length() > 1 else 1.0)
			b.pressed.connect(_press.bind(str(k)))
			p_skin_key(b)
			hb.add_child(b)
	_layout()

func _label(k: String) -> String:
	match k:
		"SPACE": return "space"
		"BACK": return "<-"
		"ENTER": return "Enter"
		"HIDE": return "Hide"
		"SHIFT": return "SHIFT" if _shift else "Shift"
	return k.to_upper() if _shift and k.length() == 1 else k

func _layout() -> void :
	var vs: = _panel.get_viewport_rect().size if _panel.is_inside_tree() else Vector2(1280, 720)
	var h: = vs.y * 0.42
	var top: = false
	if _target != null and is_instance_valid(_target):
		top = _target.get_global_rect().end.y > vs.y - h - 8.0
	_panel.position = Vector2(0, 0 if top else vs.y - h)
	_panel.size = Vector2(vs.x, h)
	_grid.position = Vector2(6, 6)
	_grid.reset_size()
	_grid.size = _panel.size - Vector2(12, 12)
	var fs: = int(clampf(h / 9.0, 14.0, 40.0))
	for hb in _grid.get_children():
		for b in hb.get_children():
			if b is Button:
				b.add_theme_font_size_override("font_size", fs)

func _press(k: String) -> void :
	match k:
		"SHIFT":
			_shift = not _shift
			_build()
		"?123":
			_sym = true
			_build()
		"ABC":
			_sym = false
			_build()
		"HIDE":
			_hidden_for = _target
			_panel.visible = false
		"BACK":
			_key(KEY_BACKSPACE, 0)
		"ENTER":
			_key(KEY_ENTER, 0)
		"SPACE":
			_key(KEY_SPACE, 32)
		_:
			var ch: = k.to_upper() if _shift else k
			_key(KEY_NONE, ch.unicode_at(0))
			if _shift:
				_shift = false
				_build()

func _key(code: Key, uni: int) -> void :
	for down in [true, false]:
		var e: = InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.unicode = uni
		e.pressed = down
		Input.parse_input_event(e)


func _process(dt: float) -> void :
	_t += dt
	if _t < 0.2:
		return
	_t = 0.0
	var f: = _panel.get_viewport().gui_get_focus_owner()
	var text: = (f is LineEdit and (f as LineEdit).editable) or (f is TextEdit and (f as TextEdit).editable)
	if not text:
		_target = null
		_hidden_for = null
		if _panel.visible:
			_panel.visible = false
		return
	if f != _target:
		_target = f
		_hidden_for = null

		if f is LineEdit:
			(f as LineEdit).virtual_keyboard_enabled = false
		elif f is TextEdit:
			(f as TextEdit).virtual_keyboard_enabled = false
		DisplayServer.virtual_keyboard_hide()
		_layout()
	if not _panel.visible and _hidden_for != f:
		_layout()
		_panel.visible = true



static func covers(pos: Vector2) -> bool:
	var kb = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("CloudKeyboard") if Engine.get_main_loop() is SceneTree else null
	if kb == null or kb.get("_panel") == null or not (kb._panel as Control).visible:
		return false
	return (kb._panel as Control).get_global_rect().has_point(pos)




const OSK: = preload("res://scripts/ui/orig_skin.gd")
var p_sb: = {}

func p_skin_setup() -> void :
	var t_n: Texture2D = OSK.tex("common/com_button")
	var t_p: Texture2D = OSK.tex("common/com_button_press")
	if t_n == null:
		return
	for st in [["normal", t_n], ["hover", t_n], ["focus", t_n], ["pressed", t_p if t_p != null else t_n], ["disabled", t_n]]:
		var sb: = StyleBoxTexture.new()
		sb.texture = st[1]
		sb.texture_margin_left = 6
		sb.texture_margin_top = 6
		sb.texture_margin_right = 6
		sb.texture_margin_bottom = 6
		sb.content_margin_left = 2
		sb.content_margin_right = 2
		p_sb[st[0]] = sb
	if OSK.art_ok():
		_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		_panel.draw.connect(_p_draw_panel)

func p_skin_key(b: Button) -> void :
	if p_sb.is_empty():
		return
	for k in p_sb:
		b.add_theme_stylebox_override(k, p_sb[k])
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, OSK.BTN_TEXT)

func _p_draw_panel() -> void :
	var r: = Rect2(Vector2.ZERO, _panel.size)
	if not OSK.frame9(_panel, r, "frame/msgbox2_window_", maxf(0.5, _panel.size.y / 300.0), "common/com_bg_tile_b"):
		_panel.draw_rect(r, Color(0.05, 0.055, 0.065, 0.96))
