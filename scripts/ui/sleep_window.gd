extends Control
















signal closed

const W: = 330.0
const H: = 168.0
const OSk: = preload("res://scripts/ui/orig_skin.gd")
const PF: = preload("res://scripts/ui/player_frame_orig.gd")
const PW: = 330.0
const PH: = 246.0
const KW: = 72.0
const LOADING_ART: = {"jangan_province": "loading_zangan", "donwhang_province": "loading_dunwhang", 
	"hotan_province": "loading_hotan", "samarkand_province": "loading_samarkand", 
	"europe_province": "loading_constantinople"}
const SHIELD: = Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.5)
const MAX_FPS: = 10
const WAKE_AT: = 0.72

var root = null
var k: = 2.0
var _win: = Rect2()
var _down: = -1
var asleep: = false


var _layer: CanvasLayer = null
var _view: Control = null
var _art: Texture2D = null
var _panel_r: = Rect2()
var _track_r: = Rect2()
var _knob_f: = 0.0
var _drag: = -1.0
var _saved: = {}
var _t0: = 0
var _xp: = 0.0
var _sp: = 0.0
var _gold0: = -1
var _timer: Timer = null
var _shown: = {}
var _paused: Array = []
var _mixers: Array = []

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	get_viewport().size_changed.connect(_relayout)
	Net.frame.connect(_on_frame)


func open(_arg = null) -> void :
	if visible or asleep:
		return
	visible = true
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_down = -1
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["chat"]

func _has_point(_pt: Vector2) -> bool:
	return visible

func _relayout() -> void :
	if visible:
		k = UiTheme.k(get_viewport())
		var css: = get_viewport_rect().size / k
		_win = Rect2(roundf((css.x - W) * 0.5) * k, roundf((css.y - H) * 0.5) * k, W * k, H * k)
		queue_redraw()
	if asleep:
		_layout_sleep()

func _btn(i: int) -> Rect2:
	if i == 2:
		return Rect2(_win.position + Vector2(W - 28.0, 8.0) * k, Vector2(17.0, 17.0) * k)
	var bw: = 96.0
	var x: = W * 0.5 - bw - 6.0 if i == 0 else W * 0.5 + 6.0
	return Rect2(_win.position + Vector2(x, H - 14.0 - 26.0) * k, Vector2(bw, 26.0) * k)

func _draw() -> void :
	if not visible:
		return
	draw_rect(Rect2(Vector2.ZERO, size), SHIELD)
	var sc: = k * 0.5
	if not OSk.frame9(self, _win, "frame/mframe_wnd_", sc, "common/com_bg_tile_b"):
		draw_rect(_win, Color(0.03, 0.035, 0.045, 0.97))
	OSk.tile(self, Rect2(_win.position + Vector2(12.0, 7.0) * k, Vector2(W - 24.0, 20.0) * k), OSk.tex("common/com_bg_tile_d"), sc)
	UiTheme.text(self, Vector2(_win.position.x, UiTheme.baseline(_win.position.y + 5.0 * k, 24.0 * k, 12.5 * k)), "Sleep Mode", 
		12.5 * k, OSk.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, _win.size.x, true)
	OSk.art_button(self, _btn(2), "common/com_windowclose", _down == 2)
	if OSk.p409_debug:
		OSk.dash_rect(self, p409_tap(), k)
	var box: = Rect2(_win.position + Vector2(12.0, 34.0) * k, Vector2(W - 24.0, 80.0) * k)
	OSk.frame9(self, box, "frame/int_window_", sc, "", Color(0.02, 0.02, 0.025, 0.85))
	var msg: = "Turn on Sleep Mode? The bot keeps playing while the screen rests. Keep the game open and do not lock the phone."
	draw_multiline_string(get_theme_default_font(), box.position + Vector2(10.0, 22.0) * k, msg, HORIZONTAL_ALIGNMENT_CENTER, 
		box.size.x - 20.0 * k, int(12.0 * k), -1, OSk.LABEL_TEXT)
	for i in 2:
		OSk.button(self, _btn(i), "Confirm" if i == 1 else "Cancel", "press" if _down == i else "", 12.0 * k)

func _gui_input(ev: InputEvent) -> void :
	if not visible:
		return
	var pressed: = false
	var released: = false
	var pos: = Vector2.ZERO
	if ev is InputEventScreenTouch:
		pos = ev.position
		pressed = ev.pressed
		released = not ev.pressed
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position
		pressed = ev.pressed
		released = not ev.pressed
	else:
		return
	accept_event()
	var hit: = -1
	for i in 3:
		if _btn(i).has_point(pos):
			hit = i
	if hit < 0 and p409_tap().has_point(pos):
		hit = 2
	if pressed:
		_down = hit
	elif released:
		if hit >= 0 and hit == _down:
			if hit == 1:
				close()
				enter_sleep()
			else:
				close()
		elif hit < 0 and _down < 0 and not _win.has_point(pos):
			close()
		_down = -1


func enter_sleep() -> void :
	if asleep:
		return
	asleep = true
	var main: = get_tree().current_scene
	var vp: = get_viewport()
	_saved = {"max_fps": Engine.max_fps, "disable_3d": vp.disable_3d, "mute": AudioServer.is_bus_mute(0), 
		"keep_on": DisplayServer.screen_is_kept_on(), "layers": []}
	for c in main.get_children():
		if c is CanvasLayer and (c as CanvasLayer).visible:
			(c as CanvasLayer).visible = false
			_saved.layers.append(c)
	Engine.max_fps = MAX_FPS
	vp.disable_3d = true
	AudioServer.set_bus_mute(0, true)
	DisplayServer.screen_set_keep_on(true)
	_pause_visuals(main)
	_t0 = Time.get_ticks_msec()
	_xp = 0.0
	_sp = 0.0
	_gold0 = _gold()
	_shown = {}
	_build_layer(main)
	_refresh()
	print("JOBSRO sleep on (max fps %d, 3D off, layers hidden %d, paused %d nodes + %d animation mixers)" % [MAX_FPS, 
		_saved.layers.size(), _paused.size(), _mixers.size()])

func exit_sleep() -> void :
	if not asleep:
		return
	asleep = false
	if _view != null and is_instance_valid(_view) and _view.draw.is_connected(_draw_sleep):
		_view.draw.disconnect(_draw_sleep)
	if _timer != null:
		_timer.stop()
	p105_wake.call_deferred(_layer)
	_layer = null
	_view = null
	_art = null
	print("JOBSRO sleep off after %d s" % int((Time.get_ticks_msec() - _t0) / 1000.0))


func _pause_visuals(main: Node) -> void :
	_paused = []
	_mixers = []
	FxPlayer.p94_sleep = true
	var nodes: Array = []
	for key in ["cam", "env_ctl", "audio", "town_life", "world_fx", "weather"]:
		var n = main.get(key)
		if n is Node and is_instance_valid(n):
			nodes.append(n)
	for c in main.get_children():
		if c is CanvasLayer:
			for c2 in c.get_children():
				if c2.get_script() != null and str(c2.get_script().resource_path).ends_with("nameplates.gd"):
					nodes.append(c2)
	for n in nodes:
		_paused.append([n, (n as Node).process_mode])
		(n as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var er = main.get("ents_root")
	if er is Node:
		for m in (er as Node).find_children("*", "AnimationMixer", true, false):
			if (m as AnimationMixer).active:
				(m as AnimationMixer).active = false
				_mixers.append(m)

func _resume_visuals() -> void :
	FxPlayer.p94_sleep = false
	for pm in _paused:
		if is_instance_valid(pm[0]):
			(pm[0] as Node).process_mode = pm[1]
	for m in _mixers:
		if is_instance_valid(m):
			(m as AnimationMixer).active = true
	_paused = []
	_mixers = []

func _build_layer(main: Node) -> void :
	_layer = CanvasLayer.new()
	_layer.layer = 120
	main.add_child(_layer)
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_view)
	_view.draw.connect(_draw_sleep)
	_view.gui_input.connect(_sleep_input)
	var zone: = str(main.get("zone_loaded")) if main.get("zone_loaded") != null else ""
	var ap: = "res://assets/ui/screens/%s.webp" % str(LOADING_ART.get(zone, "loading_china_1"))
	_art = load(ap) if ResourceLoader.exists(ap) else null
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_refresh)
	_layer.add_child(_timer)
	_timer.start()
	_layout_sleep()

func _layout_sleep() -> void :
	if not is_instance_valid(_view):
		return
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport().get_visible_rect().size
	var th: = 36.0
	var top: = maxf(8.0, (vs.y / k - (PH + 18.0 + th)) * 0.5)

	var cx: = clampf(vs.x / k * 0.66, PW * 0.5 + 12.0, vs.x / k - PW * 0.5 - 12.0) if vs.x / k > PW + 24.0 else vs.x / k * 0.5
	_panel_r = Rect2(roundf(cx - PW * 0.5) * k, roundf(top) * k, PW * k, PH * k)
	var tw: = minf(vs.x / k * 0.6, 380.0)
	_track_r = Rect2(roundf(clampf(cx - tw * 0.5, 8.0, vs.x / k - tw - 8.0)) * k, _panel_r.end.y + 18.0 * k, tw * k, th * k)
	_knob_f = 0.0
	_redraw()

func _knob_rect() -> Rect2:
	var travel: = _track_r.size.x - (KW + 8.0) * k
	return Rect2(_track_r.position + Vector2(4.0 * k + travel * clampf(_knob_f, 0.0, 1.0), 4.0 * k), 
		Vector2(KW * k, _track_r.size.y - 8.0 * k))


func _redraw() -> void :
	if not asleep or not is_instance_valid(_view):
		return
	_view.queue_redraw()

func _draw_sleep() -> void :
	if not asleep or _view == null or not is_instance_valid(_view):
		return
	var ci: = _view
	var vs: = ci.size
	ci.draw_rect(Rect2(Vector2.ZERO, vs), Color.BLACK)
	if _art != null:
		var asz: = _art.get_size()
		var f: = maxf(vs.x / asz.x, vs.y / asz.y)
		var dsz: = asz * f
		ci.draw_texture_rect(_art, Rect2((vs - dsz) * 0.5, dsz), false, Color(0.42, 0.42, 0.42))
	var sc: = k * 0.5
	var P: = _panel_r
	if not OSk.frame9(ci, P, "frame/mframe_wnd_", sc, "common/com_bg_tile_b"):
		ci.draw_rect(P, Color(0.03, 0.035, 0.045, 0.97))
	OSk.tile(ci, Rect2(P.position + Vector2(12.0, 7.0) * k, Vector2(PW - 24.0, 20.0) * k), OSk.tex("common/com_bg_tile_d"), sc)
	UiTheme.text(ci, Vector2(P.position.x, UiTheme.baseline(P.position.y + 5.0 * k, 24.0 * k, 12.5 * k)), "Sleep Mode", 
		12.5 * k, OSk.TITLE_TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, P.size.x, true)

	var R: = 30.0 * k
	var cc: = P.position + Vector2(30.0 * k + R, 36.0 * k + R)
	ci.draw_circle(cc, R + 2.0 * k, Color(0, 0, 0, 0.85))
	var pt = root.top.get("portrait") if root != null and root.get("top") != null else null
	if pt is Texture2D:
		ci.draw_texture_rect(pt, Rect2(cc - Vector2(R, R), Vector2(R, R) * 2.0), false)
	ci.draw_arc(cc, R + 1.0 * k, 0.0, TAU, 64, Color(0.85, 0.86, 0.88), 2.0 * k, true)
	ci.draw_arc(cc, R + 3.0 * k, 0.0, TAU, 64, Color(0, 0, 0, 0.9), 1.5 * k, true)
	var nfs: = 15.0 * k
	var tx: = cc.x + R + 14.0 * k
	var nm: = str(_shown.get("name", ""))
	var lv_t: = "Lv. %d" % int(_shown.get("level", 0))
	UiTheme.text(ci, Vector2(tx, cc.y - 3.0 * k), nm, nfs, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
	UiTheme.text(ci, Vector2(tx, cc.y + 17.0 * k), lv_t, 12.5 * k, OSk.LABEL_TEXT, 700, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)

	var box: = OSk.tex("skill/skl_wnd_box")
	var cell: = OSk.tex("common/p55_slot_cell")
	var y: = 36.0 + 60.0 + 14.0
	for key in ["exp", "sp", "gold"]:
		var rr: = Rect2(P.position + Vector2(16.0, y) * k, Vector2(PW - 32.0, 32.0) * k)
		if not OSk.nine(ci, rr, box, Rect2(8, 8, 8, 8), rr.size.y / 36.0):
			ci.draw_rect(rr, Color(0, 0, 0, 0.6))
		var cr: = Rect2(rr.position + Vector2(3.0, 3.0) * k, Vector2(26.0, 26.0) * k)
		if cell != null:
			ci.draw_texture_rect(cell, cr, false)
		_slot_icon(ci, key, cr.grow(-3.0 * k))
		var lbl: String = {"exp": "EXP", "sp": "SP", "gold": "Gold"}[key]
		UiTheme.text(ci, Vector2(cr.end.x + 9.0 * k, UiTheme.baseline(rr.position.y, rr.size.y, 12.0 * k)), lbl, 12.0 * k, OSk.LABEL_TEXT, 700, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
		UiTheme.text(ci, Vector2(rr.position.x, UiTheme.baseline(rr.position.y, rr.size.y, 13.0 * k)), str(_shown.get(key, "")), 13.0 * k, 
			Color.WHITE, 700, HORIZONTAL_ALIGNMENT_RIGHT, rr.size.x - 12.0 * k, true)
		y += 38.0
	var st: = str(_shown.get("state", ""))
	if st != "":
		UiTheme.text(ci, Vector2(P.position.x, UiTheme.baseline(P.position.y + (y + 1.0) * k, 18.0 * k, 13.0 * k)), st, 13.0 * k, 
			Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, P.size.x, true)

	var T: = _track_r
	if not OSk.nine(ci, T, box, Rect2(8, 8, 8, 8), T.size.y / 36.0):
		ci.draw_rect(T, Color(0, 0, 0, 0.6))
	UiTheme.text(ci, Vector2(T.position.x + (KW + 8.0) * k, UiTheme.baseline(T.position.y, T.size.y, 12.0 * k)), "Swipe to open  >>>", 12.0 * k, 
		Color(OSk.LABEL_TEXT, 0.75), 700, HORIZONTAL_ALIGNMENT_CENTER, T.size.x - (KW + 16.0) * k, true)
	if not OSk.button(ci, _knob_rect(), ">>", "press" if _drag >= 0.0 else "", 13.0 * k):
		ci.draw_rect(_knob_rect(), Color(0.85, 0.85, 0.88))

func _slot_icon(ci: CanvasItem, key: String, r: Rect2) -> void :
	match key:
		"gold":
			var g: = OSk.tex("common/msgbox_gold_icon")
			if g != null:
				ci.draw_texture_rect(g, r, false)
		_:

			var bar: = OSk.tex("pf/ub_exp_bar")
			var br: = Rect2(r.position.x + 1.0 * k, r.end.y - 6.0 * k, r.size.x - 2.0 * k, 4.0 * k)
			if bar != null:
				ci.draw_texture_rect(bar, br, false)
			else:
				ci.draw_rect(br, Color8(60, 190, 60))
			UiTheme.text(ci, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y - 6.0 * k, 9.0 * k)), key.to_upper(), 9.0 * k, 
				Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, true)

func _sleep_input(ev: InputEvent) -> void :
	if not asleep or not is_instance_valid(_view):
		return
	var pos: = Vector2.ZERO
	var down: = false
	var up: = false
	var drag: = false
	if ev is InputEventScreenTouch:
		pos = ev.position
		down = ev.pressed
		up = not ev.pressed
	elif ev is InputEventScreenDrag:
		pos = ev.position
		drag = true
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position
		down = ev.pressed
		up = not ev.pressed
	elif ev is InputEventMouseMotion and _drag >= 0.0:
		pos = ev.position
		drag = true
	else:
		return
	var travel: = maxf(1.0, _track_r.size.x - (KW + 8.0) * k)
	if down and _track_r.grow(12.0 * k).has_point(pos) and pos.x <= _knob_rect().end.x + 12.0 * k:
		_drag = pos.x
		_view.queue_redraw()
	elif drag and _drag >= 0.0:
		_knob_f = (pos.x - _drag) / travel
		_view.queue_redraw()
	elif up:
		if _drag >= 0.0 and (pos.x - _drag) / travel >= WAKE_AT:
			_drag = -1.0
			exit_sleep()
			return
		_drag = -1.0
		_knob_f = 0.0
		_redraw()


func _on_frame(t: String, d) -> void :
	if not asleep or not (d is Dictionary):
		return
	match t:
		"chat.recv", "sys.notice":
			if str(d.get("key", "")) == "sys.progress.xp":
				var p: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
				_xp += float(p.get("xp", 0)) if (p.get("xp") is float or p.get("xp") is int) else 0.0
				_sp += float(p.get("sp", 0)) if (p.get("sp") is float or p.get("sp") is int) else 0.0
				_refresh()
		"inv.update", "combat.death", "revive.result":
			_refresh.call_deferred()

func _gold() -> int:
	var inv = root.get("inventory") if root != null else null
	return int(inv.get("gold")) if inv != null and inv.get("gold") != null else -1

static func _num(v: float) -> String:
	var s: = str(int(v))
	var out: = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out

func _refresh() -> void :
	if not asleep or not is_instance_valid(_view):
		return
	p_sleep_purge_tick()
	var main: = get_tree().current_scene
	var se = main.get("self_ent") if main != null else null
	var info: Dictionary = main.get("self_info") if main != null and main.get("self_info") is Dictionary else {}
	var hud = main.get("hud")
	var lv: = int(hud.get("level")) if hud != null and hud.get("level") != null else 0
	var g: = _gold()
	var gd: = float(g - _gold0) if g >= 0 and _gold0 >= 0 else 0.0
	var mb = root.get("macro") if root != null else null
	var dead: = se != null and bool(se.get("dead"))
	var now: = {
		"name": str(info.get("name", "")) if info.get("name") != null else "", 
		"level": lv, 
		"exp": "+%s" % _num(_xp), 
		"sp": "+%s" % _num(_sp), 
		"gold": "%s%s" % ["+" if gd >= 0.0 else "-", _num(absf(gd))], 
		"state": "Dead" if dead else ("Bot stopped" if mb == null or not bool(mb.get("running")) else ""), 
	}
	var changed: = false
	for key in now:
		if not _shown.has(key) or str(_shown[key]) != str(now[key]):
			_shown[key] = now[key]
			changed = true
	if changed:
		_redraw()






func p105_wake(cover: CanvasLayer) -> void :
	RenderingServer.render_loop_enabled = true
	var vp: = get_viewport()


	var wm: = get_tree().current_scene
	if wm != null and wm.has_method("p_mem_purge"):
		wm.p_mem_purge("wake")
	AudioServer.set_bus_mute(0, bool(_saved.get("mute", false)))
	DisplayServer.screen_set_keep_on(bool(_saved.get("keep_on", true)))
	await RenderingServer.frame_post_draw
	vp.disable_3d = bool(_saved.get("disable_3d", false))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await p_resume_gradual()
	await RenderingServer.frame_post_draw
	for c in _saved.get("layers", []):
		if is_instance_valid(c):
			(c as CanvasLayer).visible = true
	Engine.max_fps = int(_saved.get("max_fps", 0))
	if is_instance_valid(cover):
		cover.queue_free()
	print("JOBSRO p105 wake restored in steps")












func p409_tap() -> Rect2:
	return OSk.close_tap(_btn(2), k)





const P_SLEEP_PURGE_S: = 600
var p_sleep_purge_at: = 0

func p_sleep_purge_tick() -> void :
	var now: = Time.get_ticks_msec()
	if p_sleep_purge_at == 0:
		p_sleep_purge_at = now + P_SLEEP_PURGE_S * 1000
		return
	if now < p_sleep_purge_at:
		return
	p_sleep_purge_at = now + P_SLEEP_PURGE_S * 1000
	var main: = get_tree().current_scene
	if main != null and main.has_method("p_mem_purge"):
		main.p_mem_purge("sleep")

func p_resume_gradual() -> void :
	p_sleep_purge_at = 0
	FxPlayer.p94_sleep = false
	for pm in _paused:
		if is_instance_valid(pm[0]):
			(pm[0] as Node).process_mode = pm[1]
	_paused = []
	var ms: Array = _mixers
	_mixers = []
	var i: = 0
	for m in ms:
		if is_instance_valid(m):
			(m as AnimationMixer).active = true
		i += 1
		if i % 8 == 0 and is_inside_tree():
			await get_tree().process_frame
