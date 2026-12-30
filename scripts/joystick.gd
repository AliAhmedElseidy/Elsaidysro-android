extends Control



var vec: = Vector2.ZERO
var radius: = 90.0
var _idx: = -1
var _center: = Vector2.ZERO
var _knob: = Vector2.ZERO

func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _input(ev: InputEvent) -> void :
	var vw: = get_viewport_rect().size.x
	if ev is InputEventScreenTouch:
		if ev.pressed and _idx == -1 and ev.position.x < vw * 0.33:
			_idx = ev.index
			_center = ev.position
			_knob = ev.position
			get_viewport().set_input_as_handled()
		elif not ev.pressed and ev.index == _idx:
			_idx = -1
			vec = Vector2.ZERO
		queue_redraw()
	elif ev is InputEventScreenDrag and ev.index == _idx:
		var d: Vector2 = ev.position - _center
		if d.length() > radius:
			d = d.normalized() * radius
		_knob = _center + d
		vec = d / radius
		get_viewport().set_input_as_handled()
		queue_redraw()

func _draw() -> void :
	if _idx == -1:
		return
	draw_circle(_center, radius, Color(1, 1, 1, 0.12))
	draw_arc(_center, radius, 0, TAU, 48, Color(1, 1, 1, 0.5), 2.0)
	draw_circle(_knob, 34, Color(1, 1, 1, 0.45))
