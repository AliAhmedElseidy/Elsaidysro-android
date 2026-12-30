extends Control










const FRAME: = "res://assets/ui/hd/teleport/loading_form@2x.png"
const FILL: = "res://assets/ui/hd/teleport/gauge_loading.png"
const SRC_FRAME: = Rect2(0, 0, 1440, 58)
const INNER: = Rect2(28, 16, 1372, 24)
const W_CSS: = 300.0

var main: Node = null
var _frame: Texture2D
var _fill: Texture2D
var _start: = -1.0
var _dur: = 0.0
var _acc: = 0.0

func setup(m: Node) -> void :
	main = m
	name = "TeleportBar"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = load(FRAME) if ResourceLoader.exists(FRAME) else null
	_fill = load(FILL) if ResourceLoader.exists(FILL) else null
	var net = get_node_or_null("/root/Net")
	if net != null:
		net.frame.connect(_on_frame)
	visible = false
	set_process(false)

func _self_id() -> int:
	return int(main.self_id) if main != null and main.get("self_id") != null else -1

func _on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"return.begin":
			p158_kind = "return"
			_dur = maxf(1.0, float(d.get("durationMs", 5000)))
			_start = float(Time.get_ticks_msec())
			visible = true
			set_process(true)
			queue_redraw()
		"job.cast":
			if str(d.get("state", "")) == "start":
				p158_kind = "job"
				_dur = maxf(1.0, float(d.get("durationMs", 10000)))
				_start = float(Time.get_ticks_msec())
				p148_label = "Job mode... %d s" if str(d.get("action", "activate")) in ["activate", "on"] else "Leaving job mode... %d s"
				visible = true
				set_process(true)
				queue_redraw()
			else:
				_stop()
		"return.end", "zone.init":
			_stop()
		"fx.returnStop":
			if d.get("id") != null and int(d.id) == _self_id():
				_stop()
		"entity.teleport":
			if d.get("id") != null and int(d.id) == _self_id() and not bool(d.get("blink", false)):
				_stop()
		"combat.death":
			if d.get("id") != null and int(d.id) == _self_id():
				_stop()

func _stop() -> void :
	p148_label = ""
	p158_kind = ""
	if p158_hit != null:
		p158_hit.visible = false
	_start = -1.0
	visible = false
	set_process(false)

func _process(dt: float) -> void :
	if _start < 0.0:
		return
	if float(Time.get_ticks_msec()) - _start > _dur + 3000.0:
		_stop()
		return
	_acc += dt
	if _acc >= 0.1:
		_acc = 0.0
		queue_redraw()

func _draw() -> void :
	if _start < 0.0 or _frame == null:
		return
	var k: = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	var css: = vs / k
	var s: = W_CSS / SRC_FRAME.size.x
	var fr: = Rect2((css.x - W_CSS) * 0.5, css.y * 0.6, W_CSS, SRC_FRAME.size.y * s)
	var el: = clampf((float(Time.get_ticks_msec()) - _start) / _dur, 0.0, 1.0)
	var left: = maxf(0.0, (_dur - (float(Time.get_ticks_msec()) - _start)) / 1000.0)
	var label: = (p148_label if p148_label != "" else "Teleporting... %d s") % int(ceil(left))
	var fs: = 12.0
	UiTheme.text(self, Vector2(fr.position.x * k, (fr.position.y - 6.0) * k), label, fs * k, UiTheme.TEXT, 700, 
		HORIZONTAL_ALIGNMENT_CENTER, fr.size.x * k, true)
	draw_texture_rect_region(_frame, Rect2(fr.position * k, fr.size * k), SRC_FRAME)
	if _fill != null and el > 0.0:
		var ir: = Rect2((fr.position.x + INNER.position.x * s) * k, (fr.position.y + INNER.position.y * s) * k, 
			INNER.size.x * s * el * k, INNER.size.y * s * k)
		draw_texture_rect(_fill, ir, false)
	p158_draw(fr, k)


var p148_label: = ""





var p158_kind: = ""
var p158_hit: Control = null
var _p158_down: = false

func p158_draw(fr: Rect2, kk: float) -> void :
	if p158_kind == "":
		return
	var bw: = 96.0
	var bh: = 26.0
	var r: = Rect2(fr.position.x + (fr.size.x - bw) * 0.5, fr.end.y + 6.0, bw, bh)
	var OSk = load("res://scripts/ui/orig_skin.gd")
	var rc: = Rect2(r.position * kk, r.size * kk)
	if not OSk.button(self, rc, "Cancel", "press" if _p158_down else "", 12.0 * kk):
		draw_rect(rc, Color(0.1, 0.1, 0.12, 0.9))
		UiTheme.text(self, Vector2(rc.position.x, UiTheme.baseline(rc.position.y, rc.size.y, 12.0 * kk)), "Cancel", 12.0 * kk, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, rc.size.x)
	if p158_hit == null:
		p158_hit = Control.new()
		p158_hit.mouse_filter = Control.MOUSE_FILTER_STOP
		p158_hit.gui_input.connect(p158_input)
		add_child(p158_hit)
	p158_hit.position = rc.position
	p158_hit.size = rc.size
	p158_hit.visible = true

func p158_input(ev: InputEvent) -> void :
	var pressed: = false
	var released: = false
	if ev is InputEventScreenTouch or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		pressed = ev.pressed
		released = not ev.pressed
	else:
		return
	p158_hit.accept_event()
	if pressed:
		_p158_down = true
		queue_redraw()
	elif released and _p158_down:
		_p158_down = false
		var net = get_node_or_null("/root/Net")
		if net != null:
			if p158_kind == "job":
				net.send("job.cancel", {})
			elif p158_kind == "return":
				net.send("return.cancel", {})
		queue_redraw()
