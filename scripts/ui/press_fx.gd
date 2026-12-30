extends RefCounted






const PRESS_MS: = 80.0
const PULSE_MS: = 100.0
const SHAKE_MS: = 180.0
const SCALE_DOWN: = 0.93

var st: = {}

static func _now() -> float:
	return float(Time.get_ticks_msec())

func press(key: String) -> void :
	st[key] = {"down": _now(), "up": -1.0, "shake": -1.0}

func release(key: String) -> void :
	if st.has(key) and float(st[key].up) < 0.0:
		st[key].up = _now()

func refuse(key: String) -> void :
	st[key] = {"down": -1.0, "up": -1.0, "shake": _now()}

func active() -> bool:
	var now: = _now()
	for k in st.keys():
		var s: Dictionary = st[k]
		var live: = float(s.up) < 0.0 and float(s.down) >= 0.0
		if live or now - float(s.up) < PULSE_MS or now - float(s.shake) < SHAKE_MS:
			return true
		st.erase(k)
	return false


func xform(key: String, r: float) -> Array:
	if not st.has(key):
		return [1.0, 0.0]
	var s: Dictionary = st[key]
	var now: = _now()
	if float(s.shake) >= 0.0:
		var t: = (now - float(s.shake)) / SHAKE_MS
		if t < 1.0:
			return [1.0, sin(t * TAU * 3.0) * r * 0.12 * (1.0 - t)]
		return [1.0, 0.0]
	if float(s.down) < 0.0:
		return [1.0, 0.0]
	var sc: = 1.0
	if float(s.up) < 0.0:
		sc = lerpf(1.0, SCALE_DOWN, clampf((now - float(s.down)) / PRESS_MS, 0.0, 1.0))
	else:
		sc = lerpf(SCALE_DOWN, 1.0, clampf((now - float(s.up)) / PULSE_MS, 0.0, 1.0))
	return [sc, 0.0]


func draw_rings(ci: CanvasItem, key: String, c: Vector2, r: float, k: float) -> void :
	if not st.has(key):
		return
	var s: Dictionary = st[key]
	var now: = _now()
	if float(s.shake) >= 0.0 or float(s.down) < 0.0:
		return
	if float(s.up) < 0.0:
		ci.draw_arc(c, r * SCALE_DOWN + 1.5 * k, 0, TAU, 48, Color(1, 1, 1, 0.85), maxf(1.0, 1.4 * k), true)
	else:
		var t: = clampf((now - float(s.up)) / PULSE_MS, 0.0, 1.0)
		if t < 1.0:
			ci.draw_arc(c, r * (1.0 + 0.28 * t) + 1.5 * k, 0, TAU, 48, Color(1, 1, 1, 0.8 * (1.0 - t)), maxf(1.0, 1.6 * k * (1.0 - t * 0.5)), true)


static func attach_button(b: Button) -> void :
	var ring: = Control.new()
	ring.name = "p23f_ring"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.set_meta("t", -1.0)
	ring.draw.connect( func():
		var c: = ring.size * 0.5
		var r: = minf(ring.size.x, ring.size.y) * 0.5
		var t0: = float(ring.get_meta("t"))
		if t0 == -2.0:
			ring.draw_arc(c, r + 1.5, 0, TAU, 40, Color(1, 1, 1, 0.85), 1.4, true)
		elif t0 >= 0.0:
			var t: = clampf((_now() - t0) / PULSE_MS, 0.0, 1.0)
			if t < 1.0:
				ring.draw_arc(c, r * (1.0 + 0.28 * t) + 1.5, 0, TAU, 40, Color(1, 1, 1, 0.8 * (1.0 - t)), 1.6 * (1.0 - t * 0.5), true))
	b.add_child(ring)
	b.button_down.connect( func():
		b.pivot_offset = b.size * 0.5
		var tw: = b.create_tween()
		tw.tween_property(b, "scale", Vector2(SCALE_DOWN, SCALE_DOWN), PRESS_MS / 1000.0)
		ring.set_meta("t", -2.0)
		ring.queue_redraw())
	b.button_up.connect( func():
		b.pivot_offset = b.size * 0.5
		var tw: = b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, PULSE_MS / 1000.0)
		ring.set_meta("t", _now())
		var tw2: = ring.create_tween()
		tw2.tween_method( func(_x): ring.queue_redraw(), 0.0, 1.0, PULSE_MS / 1000.0 + 0.02))
