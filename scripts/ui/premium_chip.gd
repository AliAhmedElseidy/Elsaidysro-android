extends Control














signal pressed

const CROWN_SVG: = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\" width=\"24\" height=\"24\"><path d=\"M4 17 3 8l5 4 4-7 4 7 5-4-1 9z\" fill=\"none\" stroke=\"#FFFFFF\" stroke-width=\"1.8\" stroke-linejoin=\"round\"/><path d=\"M4 20h16\" stroke=\"#FFFFFF\" stroke-width=\"1.8\" stroke-linecap=\"round\"/></svg>"

var k: = 2.0
var tier: = ""
var expires_at: = 0.0
var anchor: = Vector2.ZERO
var right_limit: = INF
var now_hook: = Callable()
var _labels: = {}
var _crown: Texture2D
var _crown_px: = 0
var _timer: Timer
var _down: = false

func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_STOP
	_timer = Timer.new()
	_timer.wait_time = 60.0
	_timer.timeout.connect(_refresh)
	add_child(_timer)
	var cat = JSON.parse_string(FileAccess.get_file_as_string("res://data/mall_catalog.json")) if FileAccess.file_exists("res://data/mall_catalog.json") else null
	if cat is Dictionary and cat.get("premium") is Array:
		for t in cat.premium:
			if t is Dictionary:
				_labels[str(t.get("tier", ""))] = str(t.get("label", ""))
	_refresh()

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			var s = d.get("self")
			if s is Dictionary:
				set_premium(s.get("premiumTier"), s.get("premiumExpiresAt"))
				if s.get("premium") is Dictionary:
					p185_take(s.premium)
		"premium.update":
			set_premium(d.get("tier"), d.get("expiresAt"))
			p185_take(d)

func set_premium(p_tier, p_exp) -> void :
	tier = str(p_tier) if p_tier != null else ""
	expires_at = float(p_exp) if p_exp != null and str(p_exp).is_valid_float() else 0.0
	_refresh()

func _now_ms() -> float:
	if now_hook.is_valid():
		return float(now_hook.call())
	var net: = get_node_or_null("/root/Net")
	if net != null and float(net.get("server_time0")) > 0.0:
		return float(net.server_now())
	return Time.get_unix_time_from_system() * 1000.0

func days_left() -> int:
	if expires_at <= 0.0:
		return 0
	return maxi(0, int(ceil((expires_at - _now_ms()) / 86400000.0)))

func active() -> bool:
	if not p185.is_empty():
		return bool(p185.get("on", false)) and (float(p185.get("until", 0)) <= 0.0 or float(p185.until) > _now_ms())
	return tier != "" and (expires_at <= 0.0 or expires_at > _now_ms())

func label() -> String:
	var name: String = _labels.get(tier, tier.capitalize() + " Premium")
	if expires_at <= 0.0:
		return name
	var n: = days_left()
	return "%s · %d day%s left" % [name, n, "" if n == 1 else "s"]

func relayout(p_k: float, p_anchor: Vector2, p_right: = INF) -> void :
	k = p_k
	anchor = p_anchor
	right_limit = p_right
	_refresh()

func _refresh() -> void :
	visible = active() and SHOW_CHIP
	if visible:
		if _timer.is_stopped() and _timer.is_inside_tree():
			_timer.start()
		var fs: = 9.0 * k
		var w: = (12.0 + 4.0 + 8.0 + 8.0) * k + UiTheme.text_w(label(), fs, 700)
		size = Vector2(w, 17.7 * k)
		position = Vector2(minf(anchor.x, right_limit - w), anchor.y)
	else:
		_timer.stop()
	queue_redraw()

func covers(pos: Vector2) -> bool:
	return visible and get_global_rect().has_point(pos)

func _gui_input(ev: InputEvent) -> void :
	var pos: = Vector2.ZERO
	var down: = false
	if ev is InputEventScreenTouch:
		pos = ev.position;down = ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position;down = ev.pressed
	else:
		return
	accept_event()
	if down:
		_down = true
		queue_redraw()
		return
	var was: = _down
	_down = false
	queue_redraw()
	if was and Rect2(Vector2.ZERO, size).has_point(pos):
		pressed.emit()

func _crown_tex(px: int) -> Texture2D:
	if _crown != null and _crown_px == px:
		return _crown
	var img: = Image.new()
	if img.load_svg_from_string(CROWN_SVG, maxf(0.25, px / 24.0)) == OK:
		_crown = ImageTexture.create_from_image(img)
		_crown_px = px
	return _crown

func _draw() -> void :
	if not visible:
		return
	var r: = Rect2(Vector2.ZERO, size)
	UiTheme.rrect(self, r, r.size.y * 0.5, Color(0.2, 0.2, 0.22, 0.8) if _down else Color(0.039, 0.047, 0.063, 0.62), Color(1, 1, 1, 0.18), k * 0.5)
	var ic: = _crown_tex(int(round(12.0 * k)))
	if ic:
		draw_texture_rect(ic, Rect2(Vector2(6.0 * k, (r.size.y - 12.0 * k) * 0.5), Vector2(12, 12) * k), false)
	var fs: = 9.0 * k
	var name: String = _labels.get(tier, tier.capitalize() + " Premium")
	var x: = 6.0 * k + 12.0 * k + 4.0 * k
	var by: = UiTheme.baseline(0.0, r.size.y, fs)
	UiTheme.text(self, Vector2(x, by), name, fs, UiTheme.TEXT, 700)
	if expires_at > 0.0:
		var n: = days_left()
		UiTheme.text(self, Vector2(x + UiTheme.text_w(name, fs, 700), by), " · %d day%s left" % [n, "" if n == 1 else "s"], fs, UiTheme.TEXT_DIM, 700)

const SHOW_CHIP: = false





var p185: = {}
var _p185_rx: = 0.0

func p185_take(d: Dictionary) -> void :
	if not d.has("on") and not d.has("goldTime") and not d.has("buff"):
		return
	var p_prev = p185.get("goldTime")
	p185 = d.duplicate(true)
	if (d.get("goldTime") == null) and bool(d.get("on", false)) and p_prev is Dictionary:


		p185["goldTime"] = p_prev
		return
	_p185_rx = Time.get_ticks_msec()

func gold_left_ms() -> float:
	var g = p185.get("goldTime")
	if not (g is Dictionary):
		return 0.0
	var left: = float(g.get("msLeftToday", 0))
	if bool(g.get("draining", false)) and not bool(g.get("paused", false)) and g.get("enabled", true) != false:
		left -= Time.get_ticks_msec() - _p185_rx
	return maxf(0.0, left)
