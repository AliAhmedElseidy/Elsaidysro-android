extends Control












const Presets: = preload("res://scripts/ui/teleport_presets.gd")
const TEXTS: = {
	"err.autowalk.dead": "You are dead.", 
	"err.autowalk.event": "Auto walk is not available in events.", 
	"err.autowalk.murderer": "Murderers cannot use auto walk.", 
	"err.autowalk.transport": "Not while carrying trade goods.", 
	"err.autowalk.job": "Not in job mode.", 
	"err.autowalk.busy": "You are busy.", 
	"err.autowalk.loading": "The world is still loading.", 
	"err.autowalk.bad_target": "You cannot go there.", 
	"err.autowalk.no_path": "No way to get there.", 
	"err.autowalk.too_fast": "Please wait a moment.", 
	"err.autowalk.server_busy": "The server is busy, try again.", 
	"err.autowalk.teleport_refused": "The teleport was refused.", 
}
const END_TEXTS: = {"blocked": "Auto walk stopped: the way is blocked.", "teleport_failed": "Auto walk stopped: the teleport failed."}

static var points: Array = []
static var points_version: = ""
static var active: = false
static var route: = {}
static var _started: = 0
static var _bar: Control = null

var ur = null
var k: = 1.0
var _down: = false
var _next: = 0

static func list() -> Array:
	return points if not points.is_empty() else Presets.PRESETS

static func on_frame(t: String, d, root) -> void :
	if not (d is Dictionary):
		return
	match t:
		"teleport.points":
			var out: Array = []
			for p in (d.get("points", []) if d.get("points") is Array else []):
				if p is Dictionary and p.get("pos") is Dictionary and str(p.get("id", "")) != "":
					out.append([str(p.id), str(p.get("label", p.id)), str(p.get("zone", "")), float(p.pos.get("x", 0.0)), float(p.pos.get("z", 0.0))])
			if not out.is_empty():
				points = out
				points_version = str(d.get("version", ""))
				print("JOBSRO autowalk points %d version %s" % [points.size(), points_version])
		"autowalk.route":
			if bool(d.get("ok", false)):
				active = true
				route = d
				if not bool(d.get("resumed", false)):
					_started = Time.get_ticks_msec()
				_show(root, true)
			else:
				_show(root, false)
				var key: = str(d.get("key", ""))
				if root != null and root.has_method("toast"):
					root.toast(text_of(key, d.get("params")))
			print("JOBSRO autowalk route %s" % JSON.stringify(d).left(300))
		"autowalk.end":
			_show(root, false)
			var why: = str(d.get("reason", ""))
			if END_TEXTS.has(why) and root != null and root.has_method("toast"):
				root.toast(END_TEXTS[why])
			print("JOBSRO autowalk end %s" % JSON.stringify(d))

static func text_of(key: String, params = null) -> String:
	if TEXTS.has(key):
		return TEXTS[key]
	var s: String = load("res://scripts/ui/err_toast.gd").text_of("", key, params)
	return s if s != "" else "Auto walk is not possible right now."

static func start(x: float, z: float, zone: String) -> void :
	var net = Engine.get_main_loop().root.get_node_or_null("/root/Net") if Engine.get_main_loop() is SceneTree else null
	if net != null:
		net.send("autowalk.start", {"x": snappedf(x, 0.1), "z": snappedf(z, 0.1), "zone": zone})
	print("JOBSRO autowalk start %.1f %.1f %s" % [x, z, zone])

static func stop() -> void :
	var net = Engine.get_main_loop().root.get_node_or_null("/root/Net") if Engine.get_main_loop() is SceneTree else null
	if net != null:
		net.send("autowalk.stop", {})

static func _show(root, on: bool) -> void :
	if not on:
		active = false
		route = {}
	if _bar == null or not is_instance_valid(_bar):
		if not on or root == null:
			return
		_bar = load("res://scripts/ui/autowalk.gd").new()
		_bar.ur = root
		root.add_child(_bar)
	_bar.visible = on
	_bar.queue_redraw()


func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _rects() -> Array:
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	var fs: = 12.0 * k
	var tw: = UiTheme.text_w("Auto walking...", fs, 700)
	var bw: = 64.0 * k
	var h: = 30.0 * k
	var w: = tw + bw + 30.0 * k
	var r: = Rect2((vs.x - w) * 0.5, 108.0 * k, w, h)
	var b: = Rect2(r.end.x - bw - 4.0 * k, r.position.y + 3.0 * k, bw, h - 6.0 * k)
	return [r, b]

func _draw() -> void :
	if not active or p_trade_walk():
		return
	var rb: = _rects()
	var r: Rect2 = rb[0]
	var b: Rect2 = rb[1]
	UiTheme.rrect(self, r, 6.0 * k, Color(0.03, 0.04, 0.06, 0.82), Color(0.62, 0.55, 0.38, 0.85), k * 0.75)
	UiTheme.text(self, Vector2(r.position.x + 10.0 * k, UiTheme.baseline(r.position.y, r.size.y, 12.0 * k)), "Auto walking...", 12.0 * k, Color(0.96, 0.93, 0.78), 700)
	load("res://scripts/ui/orig_skin.gd").button(self, b, "Stop", "press" if _down else "", 10.5 * k)

func _process(_dt: float) -> void :
	if not visible:
		return
	var now: = Time.get_ticks_msec()
	if now < _next:
		return
	_next = now + 250

	var eta: = float(route.get("etaSec", 0.0)) + float(route.get("castMs", 0.0)) / 1000.0
	if active and _started > 0 and now - _started > int((eta * 3.0 + 120.0) * 1000.0):
		_show(ur, false)
	queue_redraw()

func _input(ev: InputEvent) -> void :
	if not visible or not active or p_trade_walk():
		return
	var pos: = Vector2(-1, -1)
	var down: = false
	if ev is InputEventScreenTouch:
		pos = ev.position
		down = ev.pressed
	elif ev is InputEventMouseButton:
		pos = ev.position
		down = ev.pressed
	else:
		return
	var rb: = _rects()
	if not (rb[0] as Rect2).has_point(pos):
		if not down:
			_down = false
		return
	get_viewport().set_input_as_handled()
	if ev is InputEventMouseButton:
		return
	if down:
		_down = (rb[1] as Rect2).has_point(pos)
	elif _down and (rb[1] as Rect2).has_point(pos):
		_down = false
		stop()
	else:
		_down = false
	queue_redraw()


static func p_trade_walk() -> bool:
	var tc = load("res://scripts/trade/trade_client.gd").instance
	return tc != null and tc.has_method("p_trade_autowalk") and tc.p_trade_autowalk()
