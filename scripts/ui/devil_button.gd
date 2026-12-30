extends Control










const ICONS: = {"disabled": "res://assets/ui/hud/devil_disabled.webp", 
	"available": "res://assets/ui/hud/devil_available.webp", "active": "res://assets/ui/hud/devil_active.webp"}
const RED: = Color8(255, 90, 60)
const DURATION_MS: = 600000.0
const COOLDOWN_MS: = 900000.0

var hud: Control = null
var devil: Node = null
var _tex: = {}
var _tick: Timer
var _mode: = ""

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for k in ICONS:
		if ResourceLoader.exists(ICONS[k]):
			_tex[k] = load(ICONS[k])
	_tick = Timer.new()
	_tick.wait_time = 1.0
	_tick.timeout.connect(refresh)
	add_child(_tick)

func bind(p_devil: Node) -> void :
	if devil == p_devil:
		return
	devil = p_devil
	if devil != null and not devil.changed.is_connected(refresh):
		devil.changed.connect(refresh)
	refresh()

func disc() -> Array:
	return hud.devil_disc() if hud != null and hud.has_method("devil_disc") else [Vector2(100, 40), 27.0]

func _mode_now() -> String:
	return str(devil.mode()) if devil != null else ""

func is_shown() -> bool:
	return (hud == null or bool((hud.get("vis") as Dictionary).get("combat", true))) and _mode_now() != ""

var _last_key: = []
func sync() -> void :
	var key: = [is_shown(), disc()]
	if key != _last_key:
		_last_key = key
		refresh()

func refresh() -> void :
	var m: = _mode_now()
	if m != _mode:
		_mode = m
		if hud != null:
			hud.queue_redraw()
	if m == "active" or m == "disabled":
		if _tick.is_stopped():
			_tick.start()
	else:
		_tick.stop()
	visible = is_shown()
	queue_redraw()

func _draw() -> void :
	p168_draw_ignore()
	if not is_shown():
		return
	var dd: = disc()
	var c: Vector2 = dd[0]
	var r: float = dd[1]
	var tex: Texture2D = _tex.get(_mode)
	if tex:
		draw_texture_rect(tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
	else:
		draw_circle(c, r, Color(0.1, 0.1, 0.12, 0.9))
	var frac: = 0.0
	var col: = RED
	if _mode == "active":
		frac = clampf(float(devil.left_ms()) / DURATION_MS, 0.0, 1.0)
	elif _mode == "disabled":
		frac = clampf(float(devil.cooldown_ms()) / COOLDOWN_MS, 0.0, 1.0)
		col = Color(1, 1, 1, 0.75)
	if frac > 0.0:
		var rr: = r + 2.5 * r / 30.0
		var w: = 3.5 * r / 30.0
		draw_arc(c, rr, 0, TAU, 64, Color(0, 0, 0, 0.55), w, true)
		draw_arc(c, rr, - PI * 0.5, - PI * 0.5 + TAU * frac, maxi(8, int(64 * frac)), col, w, true)
	if _mode == "disabled":
		var s: = int(ceil(float(devil.cooldown_ms()) / 1000.0))
		var fs: = maxf(10.0, r * 0.42)
		UiTheme.text(self, Vector2(c.x - r, c.y + fs * 0.36), "%d:%02d" % [s / 60, s % 60], fs, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, true)


const P168_ICON: = "res://assets/ui/hd/hd/icons/skill/etc/mall_nasrun_mobdeffenceignore01@2x.png"
var _p168_tex: Texture2D = null

func ignore_shown() -> bool:
	return is_shown() and devil != null and devil.has_method("ignore_shown") and devil.ignore_shown()

func ignore_disc() -> Array:
	return hud.devil_ign_disc() if hud != null and hud.has_method("devil_ign_disc") else [Vector2(40, 40), 20.0]

func p168_draw_ignore() -> void :
	if not ignore_shown():
		return

	var ip: = P168_ICON.replace("01@2x", "02@2x") if int(devil.ignore.get("msid", 1)) == 2 else P168_ICON
	if _p168_tex == null or _p168_tex.resource_path != ip:
		_p168_tex = load(ip) if ResourceLoader.exists(ip) else null
	var dd: = ignore_disc()
	var c: Vector2 = dd[0]
	var r: float = dd[1]
	var sq: = Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
	draw_rect(sq.grow(1.5), Color(0, 0, 0, 0.7))
	var cd: float = devil.ignore_cd_ms()
	var left: float = devil.ignore_left_ms()
	if _p168_tex != null:
		draw_texture_rect(_p168_tex, sq, false, Color(1, 1, 1, 0.45 if cd > 0.0 and left <= 0.0 else 1.0))
	draw_rect(sq, Color(0.85, 0.72, 0.38, 0.95) if left <= 0.0 else RED, false, maxf(1.5, r * 0.1))
	if left > 0.0:
		var f: = clampf(left / 300000.0, 0.0, 1.0)
		draw_rect(Rect2(sq.position.x, sq.end.y + 2.0, sq.size.x * f, maxf(2.0, r * 0.12)), RED)
	elif cd > 0.0:
		var s: = int(ceil(cd / 1000.0))
		var fs: = maxf(9.0, r * 0.45)
		UiTheme.text(self, Vector2(c.x - r, c.y + fs * 0.36), "%d:%02d" % [s / 60, s % 60], fs, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, true)
	if (left > 0.0 or cd > 0.0) and _tick != null and _tick.is_stopped():
		_tick.start()
