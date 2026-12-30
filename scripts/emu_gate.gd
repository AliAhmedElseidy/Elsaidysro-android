extends Control





const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const MSG: = "Emulators are not supported. Please use the PC version."
static var shown: = false

var _btn: = Rect2()
var _down: = false


static func check(main: Node) -> void :
	if not is_instance_valid(main) or shown or OS.get_name() != "Android" or OS.has_feature("cloud"):
		return
	if not bool(main.call("p21e_flag", "emuBlock", false)):
		return
	var net = main.get_node_or_null("/root/Net")
	if net == null:
		return
	if net.get("p_dev_emu") == null:
		main.get_tree().create_timer(2.0).timeout.connect( func(): check(main))
		return
	if not bool(net.p_dev_emu):
		return
	shown = true
	print("JOBSRO emu gate: emulator (%s) -> blocked" % str(net.get("p_dev_why")))
	net.disconnect_ws(1000, "emulator")
	var layer: = CanvasLayer.new()
	layer.layer = 128
	var g: = Control.new()
	g.set_script(load("res://scripts/emu_gate.gd"))
	layer.add_child(g)
	main.get_tree().root.add_child(layer)

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_viewport().size_changed.connect(queue_redraw)

func _draw() -> void :
	var vs: = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.88))
	var s: = clampf(vs.y / 720.0, 0.6, 2.0)
	var box: = Rect2(vs * 0.5 - Vector2(250, 80) * s, Vector2(500, 160) * s)
	if not OSkin.frame9(self, box, "frame/int_window_", s):
		draw_rect(box, Color(0.08, 0.08, 0.1, 0.96))
	var fs: = 15.0 * s
	UiTheme.text(self, Vector2(box.position.x, box.position.y + 62.0 * s), MSG, fs, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, true)
	_btn = Rect2(box.get_center().x - 38.0 * s, box.end.y - 50.0 * s, 76.0 * s, 24.0 * s)
	OSkin.button(self, _btn, "Quit", "press" if _down else "", 12.0 * s)

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventScreenTouch or ev is InputEventMouseButton:
		var on: = _btn.has_point(ev.position)
		if ev.pressed:
			_down = on
		elif _down and on:
			get_tree().quit()
		else:
			_down = false
		queue_redraw()
	accept_event()
