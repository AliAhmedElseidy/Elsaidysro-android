extends RefCounted












const OSkin: = preload("res://scripts/ui/orig_skin.gd")
const CLOSE_PAD: = 10.0
const TITLE_H: = 40.0
const SLOP: = 6.0
const SETTINGS: = "user://settings.cfg"
const PAGE_H: = 408.0

var id: = ""
var size: = Vector2(388.0, 408.0)
var dock_left: = false
var pos: = Vector2(-1.0, -1.0)
var _loaded: = false
var _drag: = {}

func _init(win_id: String, art_size: = Vector2(388.0, 408.0), left: = false) -> void :
	id = win_id
	size = art_size
	dock_left = left

static func scale_for(css: Vector2) -> float:
	return clampf((css.y - 4.0) / PAGE_H, 0.5, 1.6) * pcx_scale


func rect(css: Vector2) -> Rect2:
	_load()
	var s: = scale_for(css)
	var sz: = size * s
	var p: = pos
	if p.x < 0.0:
		p = Vector2(80.0 * s if dock_left else css.x - sz.x - 80.0 * s, (css.y - sz.y) * 0.5)
	p.x = clampf(p.x, 0.0, maxf(0.0, css.x - sz.x))
	p.y = clampf(p.y, 0.0, maxf(0.0, css.y - sz.y))
	return Rect2(p, sz)

static func r(x: float, y: float, w: float, h: float, s: float) -> Rect2:
	return Rect2(Vector2(x, y) * s, Vector2(w, h) * s)


func draw_chrome(ci: CanvasItem, k: float, s: float, title: String, down: = "") -> void :
	var ks: = k * s
	var fr: = Rect2(Vector2.ZERO, size * ks)
	if not OSkin.frame9(ci, fr, "frame/mframe_wnd_", ks, "common/com_bg_tile_a"):
		ci.draw_rect(fr, Color(0.06, 0.065, 0.075, 0.97))
	var tr: = r(20.0, 12.0, size.x - 21.0 - 20.0, 34.0, s)
	var fs: = 12.0 * s
	UiTheme.text(ci, Vector2(tr.position.x * k, (tr.position.y + tr.size.y * 0.5 + fs * 0.36) * k), title, fs * k, OSkin.TITLE_TEXT, 700, 
		HORIZONTAL_ALIGNMENT_CENTER, tr.size.x * k, true)
	var cr: = r(size.x - 27.0, 22.0, 16.0, 16.0, s)
	if not OSkin.art_button(ci, Rect2(cr.position * k, cr.size * k), "common/com_windowclose", down == "close"):
		UiTheme.text(ci, Vector2(cr.position.x * k, (cr.end.y - 2.0 * s) * k), "x", 14.0 * s * k, OSkin.TITLE_TEXT, 700)
	if OSkin.p409_debug:
		var p409_t: = p409_tap(s)
		OSkin.dash_rect(ci, Rect2(p409_t.position * k, p409_t.size * k), k)


func hit(p: Vector2, s: float) -> String:
	var a: = p / s
	var c: = Vector2(size.x - 27.0, 22.0)
	if Rect2(c - Vector2(CLOSE_PAD, CLOSE_PAD), Vector2(16.0, 16.0) + Vector2(CLOSE_PAD, CLOSE_PAD) * 2.0).has_point(a):
		return "close"
	if p409_tap(s).has_point(p):
		return "close"
	if not Rect2(Vector2.ZERO, size).has_point(a):
		return "out"
	return "title" if a.y <= TITLE_H else "in"


func drag_begin(start: Vector2, css: Vector2) -> void :
	_drag = {"start": start, "pos0": rect(css).position, "moved": false}

func dragging() -> bool:
	return not _drag.is_empty()

func drag_moved() -> bool:
	return bool(_drag.get("moved", false))

func drag_move(now: Vector2, k: float, css: Vector2) -> bool:
	if _drag.is_empty():
		return false
	var delta: Vector2 = (now - (_drag.start as Vector2)) / k
	if not bool(_drag.moved) and delta.length() < SLOP:
		return false
	_drag.moved = true
	pos = (_drag.pos0 as Vector2) + delta
	pos = rect(css).position
	return true

func drag_end() -> void :
	if bool(_drag.get("moved", false)):
		_save()
	_drag = {}

func _load() -> void :
	if _loaded:
		return
	_loaded = true
	var cf: = ConfigFile.new()
	if cf.load(SETTINGS) == OK and cf.has_section_key("ui", "p281_" + id):
		var v = cf.get_value("ui", "p281_" + id)
		if v is Vector2:
			pos = v

func _save() -> void :
	var cf: = ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("ui", "p281_" + id, pos)
	cf.save(SETTINGS)







func p409_tap(s: float) -> Rect2:
	var t: = OSkin.close_tap(r(size.x - 27.0, 22.0, 16.0, 16.0, s), 1.0)
	var bottom: = minf(t.end.y, 46.0 * s)
	return Rect2(t.position, Vector2(t.size.x, maxf(0.0, bottom - t.position.y)))




static var pcx_scale: = 1.0
