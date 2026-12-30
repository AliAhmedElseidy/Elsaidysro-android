extends Control









const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const DIR: = "res://assets/ui/macro/"
const TXT: = Color(0.96, 0.96, 0.97)
const DIM: = Color(0.62, 0.63, 0.66)
const SW: = [["hunt", "hunting", "Attack / Hunt"], ["potion", "potion", "Auto Potion"], ["item", "item", "Auto Pick"]]

signal closed

var root = null
var brain: Node = null
var k: = 2.0
var _r: = Rect2()
var _hits: Array = []
var _down: = ""
var _tex: = {}

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	get_viewport().size_changed.connect(_relayout)

func _bind() -> void :
	if brain == null and root != null:
		brain = root.get("macro")
		if brain == null:
			var mw = root.win("macro")
			if mw != null and mw.has_method("_bind"):
				mw._bind()
			brain = root.get("macro")
	if brain != null and not brain.changed.is_connected(_on_brain):
		brain.changed.connect(_on_brain)

func _on_brain(_w: String) -> void :
	if visible:
		queue_redraw()

func open(_arg = null) -> void :
	_bind()
	visible = true
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	closed.emit()

func toggle() -> void :
	if visible:
		close()
	else:
		open()

func covers(pos: Vector2) -> bool:
	return visible and (_r.has_point(pos) or p409_close_tap().has_point(pos))

func hides_hud() -> Array:
	return []

func blocks_world() -> bool:
	return false


func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	var ins: = UiTheme.p_ins_span(get_viewport(), 58.0, 58.0 + 138.0)
	var w: = 300.0 * k
	var h: = 138.0 * k
	_r = Rect2(roundf(vs.x - w - (maxf(8.0, ins.size.x) + 150.0) * k), roundf(58.0 * k), w, h)
	queue_redraw()

func _t(name: String) -> Texture2D:
	if not _tex.has(name):
		var hd: = DIR + "hd/" + name + "@2x.png"
		var p: = DIR + name + ".png"
		_tex[name] = load(hd) if ResourceLoader.exists(hd) else (load(p) if ResourceLoader.exists(p) else null)
	return _tex[name]

func _on(id: String) -> bool:
	if brain == null:
		return false
	match id:
		"hunt": return bool(brain.running)
		"potion": return brain.ap_master_on()
		"item": return bool(brain.cfg.get("autoPick", true))
	return false

func _draw() -> void :
	_hits.clear()
	var s: = k * 0.5
	OSkin.frame9(self, _r, "frame/msgbox_window_", s, "", Color(0.02, 0.02, 0.025, 0.92))
	UiTheme.text(self, Vector2(_r.position.x, UiTheme.baseline(_r.position.y + 6.0 * k, 20.0 * k, 12.0 * k)), "Macro", 12.0 * k, TXT, 700, HORIZONTAL_ALIGNMENT_CENTER, _r.size.x, true)
	var cr: = Rect2(_r.end.x - 26.0 * k, _r.position.y + 7.0 * k, 16.0 * k, 16.0 * k)
	OSkin.art_button(self, cr, "common/com_windowclose", _down == "close")
	_hits.append([p409_close_tap(), "close"])
	if OSkin.p409_debug:
		OSkin.dash_rect(self, p409_close_tap(), k)

	var box: = Rect2(_r.position.x + 15.0 * k, _r.position.y + 30.0 * k, 270.0 * k, 56.0 * k)
	var bt: = _t("macro_box")
	if bt != null:
		draw_texture_rect(bt, box, false)
	var pw: = 76.0 * k
	var gap: = (box.size.x - pw * SW.size()) / (SW.size() + 1)
	for i in SW.size():
		var id: String = SW[i][0]
		var pr: = Rect2(box.position.x + gap + i * (pw + gap), box.position.y + 8.0 * k, pw, 40.0 * k)
		var bg: = _t("macro_iconbg")
		if bg != null:
			draw_texture_rect(bg, pr, false)
		var on: = _on(id)
		var ic: = _t("macro_icon_%s_%s" % [SW[i][1], "on" if on else "off"])
		var ir: = Rect2(pr.position + Vector2((pr.size.x - 32.0 * k) * 0.5, 4.0 * k), Vector2(32.0, 32.0) * k)
		if ic != null:
			draw_texture_rect(ic, ir, false)
		if _down == id:
			draw_rect(ir, Color(1, 1, 1, 0.15))
		UiTheme.text(self, Vector2(pr.position.x - 8.0 * k, box.end.y + 13.0 * k), str(SW[i][2]), 10.0 * k, TXT if on else DIM, 600, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x + 16.0 * k)
		_hits.append([pr, id])

	var ob: = Rect2(_r.position.x + (_r.size.x - 120.0 * k) * 0.5, _r.end.y - 30.0 * k, 120.0 * k, 22.0 * k)
	OSkin.button(self, ob, "Macro Options", "press" if _down == "options" else "", 11.0 * k)
	_hits.append([ob, "options"])

func _hit(p: Vector2) -> String:
	for h in _hits:
		if (h[0] as Rect2).has_point(p):
			return str(h[1])
	return ""

func _gui_input(_ev: InputEvent) -> void :
	pass

func _input(ev: InputEvent) -> void :
	if not visible:
		return
	var pos: = Vector2.ZERO
	var pressed: = false
	if ev is InputEventScreenTouch:
		if ev.index != 0:
			return
		pos = ev.position
		pressed = ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position
		pressed = ev.pressed
	else:
		return
	if not _r.has_point(pos) and not p409_close_tap().has_point(pos) and _down == "":
		return
	get_viewport().set_input_as_handled()
	if pressed:
		_down = _hit(pos)
		queue_redraw()
		return
	var id: = _hit(pos)
	var d: = _down
	_down = ""
	queue_redraw()
	if id == "" or id != d:
		return
	_act(id)

func _act(id: String) -> void :
	if brain == null:
		return
	match id:
		"close":
			close()
		"hunt":
			if brain.running:
				brain.stop("sys.macro.end")
			else:
				brain.start()
		"potion":
			brain.ap_master_toggle()
		"item":
			brain.set_config({"autoPick": not bool(brain.cfg.get("autoPick", true))})
		"options":
			close()
			if root != null and root.has_method("open_window"):
				root.open_window("macro")
	queue_redraw()





func p409_close_tap() -> Rect2:
	var cr: = Rect2(_r.end.x - 26.0 * k, _r.position.y + 7.0 * k, 16.0 * k, 16.0 * k)
	return cr.grow(6.0 * k).merge(OSkin.close_tap(cr, k))
