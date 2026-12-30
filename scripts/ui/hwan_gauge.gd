extends Control














const ICON: = "res://assets/ui/hud/zerk_active.webp"
const RED: = Color8(255, 90, 60)
const DRAIN_MS: = 60000.0

var hud: Control = null
var berserk: Node = null
var _icon: Texture2D
var _glow: Control
var _tick: Timer
var _pulse_t: = 0.0
var _mode: = ""

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon = load(ICON) if ResourceLoader.exists(ICON) else null
	_glow = Control.new()
	_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.show_behind_parent = true
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	_tick = Timer.new()
	_tick.timeout.connect(_on_tick)
	add_child(_tick)
	get_viewport().size_changed.connect(refresh)

func bind(p_berserk: Node) -> void :
	if berserk == p_berserk:
		return
	berserk = p_berserk
	if berserk != null and not berserk.changed.is_connected(refresh):
		berserk.changed.connect(refresh)
	refresh()

func disc() -> Array:
	if hud != null and hud.has_method("hwan_disc"):
		return hud.hwan_disc()
	return [Vector2(100, 100), 27.0]

func _mode_now() -> String:
	if berserk == null:
		return ""
	if bool(berserk.on):
		return "on"
	return "ready" if berserk.ready_to_fire() else ""


func is_shown() -> bool:
	return (hud == null or bool((hud.get("vis") as Dictionary).get("combat", true))) and _mode_now() != ""

var _last_key: = []
func sync() -> void :
	var key: = [is_shown(), disc()]
	if key != _last_key:
		_last_key = key
		refresh()

func refresh() -> void :
	var mode: = _mode_now()
	if mode != _mode:
		_mode = mode
		_pulse_t = 0.0
		_glow.modulate.a = 1.0
		if mode == "on":
			_tick.wait_time = 0.2
			_tick.start()
		elif mode == "ready":
			_tick.wait_time = 0.1
			_tick.start()
		else:
			_tick.stop()
		if hud != null:
			hud.queue_redraw()
	visible = is_shown()
	_glow.queue_redraw()
	queue_redraw()

func _on_tick() -> void :
	if not visible:
		return
	if _mode == "ready":
		_pulse_t = fmod(_pulse_t + _tick.wait_time, 1.1)
		_glow.modulate.a = 0.35 + 0.65 * (0.5 - 0.5 * cos(TAU * _pulse_t / 1.1))
	elif _mode == "on":
		queue_redraw()
		if berserk != null and berserk.left_ms() <= 0.0 and float(berserk.until) > 0.0:
			_tick.stop()

func _draw_glow() -> void :
	if not is_shown():
		return
	var dd: = disc()
	var c: Vector2 = dd[0]
	var r: float = dd[1]
	var col: = Color(1.0, 0.42, 0.25, 0.8)
	var steps: = 6
	var blur: = r * 0.45
	for i in steps:
		var t: = float(i) / float(steps - 1)
		_glow.draw_arc(c, r + blur * t * 0.7, 0, TAU, 64, Color(col, col.a * (1.0 - t) * 0.5), blur / steps * 1.6, true)

func _draw() -> void :
	if not is_shown():
		return
	var dd: = disc()
	var c: Vector2 = dd[0]
	var r: float = dd[1]
	if _icon:
		draw_texture_rect(_icon, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
	else:
		draw_circle(c, r, Color(0.3, 0.05, 0.03, 0.9))
	if _mode == "on" and berserk != null:
		var frac: = clampf(float(berserk.left_ms()) / DRAIN_MS, 0.0, 1.0)
		var rr: = r + 2.5 * r / 30.0
		draw_arc(c, rr, 0, TAU, 64, Color(0, 0, 0, 0.55), 3.5 * r / 30.0, true)
		if frac > 0.0:
			draw_arc(c, rr, - PI * 0.5, - PI * 0.5 + TAU * frac, maxi(8, int(64 * frac)), RED, 3.5 * r / 30.0, true)
