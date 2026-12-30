extends Node



































signal changed(key: String)

const CFG: = "user://settings.cfg"
static var cfg_path: = CFG

const RES_PRESETS: = [[1280, 720], [1366, 768], [1600, 900], [1920, 1080], [2560, 1440], [3440, 1440]]
const RENDER_SCALES: = [0.5, 0.65, 0.7, 0.8, 1.0]
const VIEW_LEVELS: = 6
const MINIMAP_ZZ: = [40, 70, 110, 170]
const ZOOM_STEP_MIN: = 0.5
const ZOOM_STEP_MAX: = 4.0
const ZOOM_STEP_DEFAULT: = 1.5
const PLAYERS_MIN: = 3
const PLAYERS_MAX: = 50





const DEFAULTS: = {
	"preset_index": 2, "render_scale": 1.0, "view_level": 0, 
	"img_enhance": false, "fx_fidelity": true, "progress_fx": false, "show_players": 50, "fog": false, 
	"look": 1, 
	"lighting": 1, 
	"town_life": 0, 
	"world_fx": false, 
	"day_night": false, 
	"fx_quality": 1, 
	"weather": false, 
	"others_fx": 0, 
	"skill_fx": 1, 
	"glow_exact": false, 
	"fps_cap": 0, 
	"ground_shadow": true, 
	"sc_target_enemy": false, 
	"sc_target_support": false, 
	"refuse_party": false, 
	"perf_box": false, 
	"short_bar": false, "short_bar_x": 0.5, "short_bar_y": 0.35, "short_bar_vert": false, 
	"actions_x": -1.0, "actions_y": -1.0, 
	"cam_radius": 12.5, "cam_zoom_step": 1.5, 
	"master": 0.7, "sfx": 1.0, "footsteps": 1.0, "music": 1.0, 
}
const KEYS: = {
	"preset_index": ["graphics", "preset_index"], "render_scale": ["graphics", "render_scale"], 
	"view_level": ["graphics", "view_level"], "img_enhance": ["graphics", "img_enhance"], 
	"fx_fidelity": ["graphics", "fx_fidelity"], "progress_fx": ["graphics", "progress_fx"], 
	"show_players": ["graphics", "show_players"], "fog": ["graphics", "fog"], "look": ["graphics", "look"], 
	"lighting": ["graphics", "lighting"], 
	"town_life": ["graphics", "town_life"], 
	"world_fx": ["graphics", "world_fx"], "day_night": ["graphics", "day_night"], 
	"ground_shadow": ["graphics", "ground_shadow"], 
	"fx_quality": ["graphics", "fx_quality"], "weather": ["graphics", "weather"], "others_fx": ["graphics", "others_fx"], "skill_fx": ["graphics", "skill_fx"], 
	"glow_exact": ["graphics", "glow_exact"], "fps_cap": ["graphics", "fps_cap"], 
	"sc_target_enemy": ["interface", "sc_target_enemy"], "sc_target_support": ["interface", "sc_target_support"], 
	"short_bar": ["interface", "short_bar"], "short_bar_x": ["interface", "short_bar_x"], "short_bar_y": ["interface", "short_bar_y"], 
	"short_bar_vert": ["interface", "short_bar_vert"], "actions_x": ["interface", "actions_x"], "actions_y": ["interface", "actions_y"], "refuse_party": ["interface", "refuse_party"], "perf_box": ["interface", "perf_box"], 
	"cam_radius": ["camera", "radius"], "cam_zoom_step": ["camera", "zoom_step"], 
	"master": ["sound", "master"], "sfx": ["sound", "sfx"], "footsteps": ["sound", "footsteps"], "music": ["sound", "music"], 
}
const BUSES: = [["Music", "Master"], ["SFX", "Master"], ["Footsteps", "SFX"]]

static var instance: Node = null

var main: Node = null
var v: = {}
var _base_terrain_r: = -1.0
var _base_stream_r: = -1.0
var _fx_low: = false


static func ensure(m: Node) -> Node:
	if instance != null and is_instance_valid(instance):
		return instance
	var s: Node = load("res://scripts/settings_store.gd").new()
	s.name = "Settings"
	if m != null:
		m.add_child(s)
	return s



static func _defaults() -> Dictionary:
	var d: = DEFAULTS.duplicate()
	d.show_players = P_NEVER_PLAYERS

	if OS.has_feature("cloud"):
		d.fps_cap = 30
	elif OS.get_name() == "Windows":
		d.fps_cap = 60
	d.progress_fx = true
	return d

func _init() -> void :
	v = _defaults()

func _enter_tree() -> void :
	instance = self

func _exit_tree() -> void :
	_capture_cam()
	if instance == self:
		instance = null

func _ready() -> void :
	if main == null:
		main = get_parent()
	load_cfg()
	var t = _mget("terrain")
	var s = _mget("statics")
	if t != null and t.get("view_radius") != null:
		_base_terrain_r = float(t.view_radius)
	if s != null and s.get("view_radius") != null:
		_base_stream_r = float(s.view_radius)
	apply_all()
	get_viewport().size_changed.connect(apply_render)
	var net = get_node_or_null("/root/Net")
	if net and net.has_signal("frame"):
		net.frame.connect(_on_frame)

func _notification(what: int) -> void :

	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST\
	or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_capture_cam()

func _mget(prop: String):
	if main == null or not is_instance_valid(main):
		return null
	return main.get(prop)


func load_cfg() -> void :
	v = _defaults()
	var cf: = ConfigFile.new()
	if cf.load(cfg_path) != OK:
		_p23g_first = true
		return
	for key in KEYS:
		var sk: Array = KEYS[key]
		if cf.has_section_key(sk[0], sk[1]):
			v[key] = validate(key, cf.get_value(sk[0], sk[1]))


	if int(cf.get_value("meta", "v", 1)) < 2 and is_equal_approx(float(v.cam_radius), 24.0):
		v.cam_radius = DEFAULTS.cam_radius
	if not bool(cf.get_value("meta", "p22f_gs", false)):
		v.ground_shadow = true
	v.day_night = false
	if not cf.has_section_key("graphics", "fps_cap") and cf.has_section_key("graphics", "fps_limit"):
		v.fps_cap = p_fps_from_index(cf.get_value("graphics", "fps_limit"))
	if not cf.has_section_key("graphics", "fx_quality"):
		_p23g_first = true
	elif not bool(cf.get_value("meta", "p_fx3", false)):
		p_fx3_migrate = true
	if OS.has_feature("staging") and not bool(cf.get_value("meta", "p21y_pfx", false)):
		v.progress_fx = true
	p_rs_tier(cf)

func save_cfg() -> void :
	var cf: = ConfigFile.new()
	cf.load(cfg_path)
	cf.set_value("meta", "v", 2)
	if cf.has_section_key("ui", "show_perf"):
		cf.erase_section_key("ui", "show_perf")
	cf.set_value("meta", "p22f_gs", true)
	cf.set_value("meta", "p_rs_tier", true)
	cf.set_value("meta", "p_fx3", true)
	cf.set_value("meta", "p_rs065", true)
	if p_rs_chosen:
		cf.set_value("meta", "p_rs_chosen", true)
	if OS.has_feature("staging"):
		cf.set_value("meta", "p21y_pfx", true)
	for key in KEYS:
		var sk: Array = KEYS[key]
		cf.set_value(sk[0], sk[1], v[key])
	cf.save(cfg_path)

static func validate(key: String, x):
	var d = _defaults()[key]
	match key:
		"preset_index":
			return clampi(int(x), 0, RES_PRESETS.size() - 1) if (x is int or x is float) else d
		"render_scale":
			if (x is int or x is float) and is_finite(float(x)) and float(x) > 0.0:
				var best: float = RENDER_SCALES[0]
				for r in RENDER_SCALES:
					if absf(float(x) - r) < absf(float(x) - best):
						best = r
				return best
			return d
		"view_level":
			return 0
		"show_players":
			return clampi(int(x), PLAYERS_MIN, PLAYERS_MAX) if (x is int or x is float) else d
		"cam_radius":
			return clampf(float(x), 2.0, 100.0) if (x is int or x is float) and is_finite(float(x)) else d
		"cam_zoom_step":
			if (x is int or x is float) and is_finite(float(x)):
				return clampf(snappedf(float(x), 0.25), ZOOM_STEP_MIN, ZOOM_STEP_MAX)
			return d
		"master", "sfx", "footsteps", "music":
			return clampf(float(x), 0.0, 1.0) if (x is int or x is float) and is_finite(float(x)) else d
		"fps_cap":
			return p_fps_snap(int(x)) if (x is int or x is float) else d
		"fx_quality":
			return clampi(int(x), 0, 3) if (x is int or x is float) else d
		"others_fx", "skill_fx":
			return clampi(int(x), 0, 2) if (x is int or x is float) else d
		"short_bar_x", "short_bar_y":
			return clampf(float(x), 0.0, 1.0) if (x is int or x is float) and is_finite(float(x)) else d
		"actions_x", "actions_y":
			return clampf(float(x), -1.0, 1.0) if (x is int or x is float) and is_finite(float(x)) else d
		"img_enhance", "fx_fidelity", "progress_fx", "fog", "world_fx", "day_night", "ground_shadow", "sc_target_enemy", "sc_target_support", "weather", "glow_exact", "short_bar", "short_bar_vert", "refuse_party", "perf_box":
			return bool(x) if (x is bool or x is int) else d
		"look":
			return clampi(int(x), 0, LOOKS.size() - 1) if (x is int or x is float) else d
		"lighting":
			return clampi(int(x), 0, 1) if (x is int or x is float) else d
		"town_life":
			return clampi(int(x), 0, TOWN_LIFE_MODES.size() - 1) if (x is int or x is float) else d
	return d


func get_value(key: String):
	match key:
		"pc_fullscreen":
			var pcl = get_node_or_null("/root/PcLayer")
			return bool(pcl.pcx_fs_get()) if pcl != null and pcl.has_method("pcx_fs_get") else false
		"show_perf":
			var b = get_node_or_null("/root/Bench")
			return bool(b.show_perf) if b else false
		"minimap_zoom":
			var mm = _minimap()
			if mm != null and mm.get("_zoom") != null:
				return int(mm._zoom)
			var cf: = ConfigFile.new()
			cf.load(cfg_path)
			return clampi(int(cf.get_value("ui", "minimap_zoom", 1)), 0, MINIMAP_ZZ.size() - 1)
		"cam_radius":
			var cam = _mget("cam")
			if cam != null and cam.get("dist") != null:
				return float(cam.dist)
	return v.get(key)


func set_value(key: String, x, persist: = true) -> void :
	match key:
		"pc_fullscreen":
			pcx_set_fullscreen(bool(x), persist)
			changed.emit(key)
			return
		"show_perf":
			var b = get_node_or_null("/root/Bench")
			if b and b.has_method("set_show_perf"):
				b.set_show_perf(bool(x))
			changed.emit(key)
			return
		"minimap_zoom":
			var i: = clampi(int(x), 0, MINIMAP_ZZ.size() - 1)
			var mm = _minimap()
			if mm != null and mm.has_method("_set_zoom"):
				mm._set_zoom(i)
			else:
				var cf: = ConfigFile.new()
				cf.load(cfg_path)
				cf.set_value("ui", "minimap_zoom", i)
				cf.save(cfg_path)
			changed.emit(key)
			return
	if not KEYS.has(key):
		return
	v[key] = validate(key, x)
	if key in P23G_ADV and not _p23g_applying:
		v.fx_quality = 3
	match key:
		"preset_index", "render_scale", "img_enhance": apply_render()
		"view_level", "fog": apply_view()
		"fx_fidelity": apply_fx()
		"look": apply_look()
		"lighting":
			apply_lighting()
			apply_look()
			apply_day_night()
		"town_life": apply_town_life()
		"world_fx": apply_world_fx()
		"day_night": apply_day_night()
		"ground_shadow": apply_ground_shadow()
		"sc_target_enemy", "sc_target_support": apply_shortcuts()
		"short_bar", "short_bar_vert", "short_bar_x", "short_bar_y": apply_short_bar()
		"fx_quality": p23g_level(int(v.fx_quality))
		"weather": apply_weather()
		"others_fx": apply_others_fx()
		"skill_fx": apply_skill_fx()
		"perf_box": apply_perf_box()
		"glow_exact": apply_glow()
		"fps_cap": apply_fps()
		"cam_radius", "cam_zoom_step": apply_camera()
		"master", "sfx", "footsteps", "music": apply_audio()
		"show_players":
			if persist:
				p195_mark_set()
				_send_players()
	if persist:
		if key == "render_scale":
			p_rs_chosen = true
		save_cfg()
		if (key in P73_GENERAL or key == "refuse_party") and not _p73_applying:
			var net = get_node_or_null("/root/Net")
			if net != null and net.has_method("p73_settings_changed"):
				net.p73_settings_changed(p73_general())
	changed.emit(key)

func reset_defaults(keys: Array) -> void :
	for key in keys:
		if DEFAULTS.has(key):
			v[key] = _defaults()[key]
	apply_all()
	save_cfg()
	changed.emit("")


func apply_all() -> void :
	apply_fps()
	apply_render()
	apply_view()
	apply_camera()
	apply_fx()
	apply_audio()
	apply_lighting()
	apply_look()
	apply_town_life()
	apply_world_fx()
	apply_day_night()
	apply_ground_shadow()
	apply_shortcuts()
	apply_perf_box()
	if _p23g_first:
		_p23g_first = false
		p23g_level(p23g_device_level())
	elif p_fx3_migrate:
		p_fx3_migrate = false
		var lv3: = int(v.get("fx_quality", 1))
		var rs3: float = float(v.get("render_scale", 1.0))
		if lv3 < 3:
			p23g_level(1 if lv3 == 0 else lv3)
			if absf(float(v.render_scale) - rs3) > 0.001:
				_p23g_applying = true
				set_value("render_scale", rs3, false)
				_p23g_applying = false
				if absf(rs3 - 1.0) > 0.001:
					v.fx_quality = 3
		else:
			apply_weather()
			apply_others_fx()
			apply_skill_fx()
			apply_glow()
			apply_world_caps()
		save_cfg()
	else:
		apply_weather()
		apply_others_fx()
		apply_skill_fx()
		apply_glow()
		apply_world_caps()
		_p23g_last_level = int(v.get("fx_quality", 1)) if int(v.get("fx_quality", 1)) < 3 else -1
	p_rs065_apply()




static func scale_for(idx: int, rs: float, win: Vector2, ratio: = 1.0) -> float:
	var pair: Array = RES_PRESETS[clampi(idx, 0, RES_PRESETS.size() - 1)]
	var w: = maxf(1.0, win.x)
	var h: = maxf(1.0, win.y)
	var tw: = minf(w, float(pair[0]) * rs)
	var th: = minf(h, float(pair[1]) * rs)
	var level: = clampf(maxf(w / ratio / tw, h / ratio / th), 0.25, 2.0)
	return clampf(w / ratio / level / w, 0.25, 1.0)

static func buffer_for(idx: int, rs: float, win: Vector2, ratio: = 1.0) -> Vector2i:
	var s: = scale_for(idx, rs, win, ratio)
	return Vector2i(int(round(win.x * s)), int(round(win.y * s)))


static func dpr() -> float:
	return maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)

func window_px() -> Vector2:
	var ws: = Vector2(DisplayServer.window_get_size())
	if ws.x < 2.0 or ws.y < 2.0:
		ws = get_viewport().get_visible_rect().size
	return ws

func apply_render() -> void :
	var vp: = get_viewport()
	if vp == null:
		return
	var idx: = int(v.preset_index)
	var rs: = float(v.render_scale)
	var win: = window_px()
	var d: = dpr()
	var real_win: = DisplayServer.window_get_size().x >= 2
	if real_win and main != null and is_instance_valid(main) and main.has_method("_apply_web_settings") and main.is_inside_tree():
		main._apply_web_settings({"presetIndex": idx, "renderScale3d": rs, "dpr": d, "cssW": win.x / d, "cssH": win.y / d})
	else:
		vp.scaling_3d_scale = scale_for(idx, rs, win, d)


	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if bool(v.img_enhance) else Viewport.SCREEN_SPACE_AA_DISABLED

func apply_view() -> void :
	var env = _mget("env_ctl")
	if env == null or not env.has_method("set_view_level"):
		return
	env.set_view_level(int(v.view_level))
	if env.has_method("set_fog"):
		env.set_fog(bool(v.fog))
	if env.has_signal("env_updated") and not env.env_updated.is_connected(_on_env_updated):
		env.env_updated.connect(_on_env_updated, CONNECT_ONE_SHOT)


func _on_env_updated(ctrl) -> void :
	var t = _mget("terrain")
	var s = _mget("statics")
	if t != null and ctrl.get("terrain_radius_u") != null:
		t.view_radius = maxf(_base_terrain_r, float(ctrl.terrain_radius_u))
	if s != null and ctrl.get("stream_radius_u") != null:
		s.view_radius = maxf(_base_stream_r, float(ctrl.stream_radius_u))

func apply_camera() -> void :
	var cam = _mget("cam")
	if cam == null:
		return
	var lo: = float(cam.min_dist) if cam.get("min_dist") != null else 6.0
	var hi: = float(cam.max_dist) if cam.get("max_dist") != null else 36.0
	cam.dist = clampf(float(v.cam_radius), lo, hi)
	if "zoom_step" in cam:
		cam.zoom_step = float(v.cam_zoom_step)

func cam_limits() -> Vector2:
	var cam = _mget("cam")
	if cam != null and cam.get("min_dist") != null:
		return Vector2(float(cam.min_dist), float(cam.max_dist))
	return Vector2(6.0, 36.0)

func _capture_cam() -> void :
	var cam = _mget("cam")
	if cam == null or cam.get("dist") == null:
		return
	if absf(float(cam.dist) - float(v.cam_radius)) > 0.05:
		v.cam_radius = validate("cam_radius", float(cam.dist))
		save_cfg()

func apply_fx() -> void :
	var low: = not bool(v.fx_fidelity)
	if low == _fx_low:
		return
	var fx = load("res://scripts/fx/fx_player.gd")
	if fx and fx.has_method("set_low_fidelity"):
		fx.set_low_fidelity(low)
	_fx_low = low


const LOOKS: = ["auto", "classic", "vivid"]
func apply_look() -> void :
	var vv = _mget("vivid")
	if vv != null and vv.has_method("set_mode"):
		vv.set_mode("auto" if int(v.get("lighting", 1)) == 0 else "classic")

const TOWN_LIFE_MODES: = ["auto", "on", "off"]
func apply_town_life() -> void :
	var tl = _mget("town_life")
	if tl != null and tl.has_method("set_mode"):
		tl.set_mode(TOWN_LIFE_MODES[int(v.town_life)])

func apply_audio() -> void :
	for b in BUSES:
		if AudioServer.get_bus_index(b[0]) < 0:
			AudioServer.add_bus()
			var i: = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b[0])
			AudioServer.set_bus_send(i, b[1])
	_bus_vol("Master", float(v.master))
	_bus_vol("Music", float(v.music))
	_bus_vol("SFX", float(v.sfx))
	_bus_vol("Footsteps", float(v.footsteps))

func _bus_vol(bus: String, lin: float) -> void :
	var i: = AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, lin <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(lin, 0.001)))

func _minimap():
	var ur = _mget("ui_root")
	if ur != null and is_instance_valid(ur):
		return ur.get("minimap")
	return null


func _send_players() -> void :
	var net = get_node_or_null("/root/Net")
	if net == null or bool(net.get("bridge_mode")):
		return
	net.send("view.players", {"n": int(v.show_players)})
	p192_sent_n = int(v.show_players)
	_p192_ok = false
	p192_crumb("view.players sent n=%d" % p192_sent_n)

func _on_frame(t: String, d) -> void :
	if t == "world.activate":
		if p195_is_set():
			get_tree().create_timer(0.3).timeout.connect(_send_players)
	elif t == "zone.init":
		if d is Dictionary and d.get("self") is Dictionary:
			var sd: Dictionary = d.self
			var ps = sd.get("playersSet", sd.settings.get("playersSet") if sd.get("settings") is Dictionary else null)
			if ps != null:
				p_srv_players_set = 1 if bool(ps) else 0
			if p_srv_players_set == 0 and not _p_low_sent:
				_p_low_sent = true
				p192_crumb("view.players never set (server playersSet false) - sending %d" % P_NEVER_PLAYERS)
				v.show_players = P_NEVER_PLAYERS
				get_tree().create_timer(0.5).timeout.connect( func():
					var znet = get_node_or_null("/root/Net")
					if znet != null:
						znet.send("view.players", {"n": P_NEVER_PLAYERS})
						p192_sent_n = P_NEVER_PLAYERS)
				changed.emit("show_players")
		p192_world_entry()
	elif t == "view.players.ok" and d is Dictionary and d.get("n") != null:
		_p192_ok = true
		p192_crumb("view.players ok n=%d (asked %d)" % [int(d.n), p192_sent_n])
		var n: int = validate("show_players", d.n)
		var p_never: bool = p_srv_players_set == 0 if p_srv_players_set >= 0 else ( not p195_is_set() and d.get("set") != true)
		if int(d.n) > P_NEVER_PLAYERS and p_never and not _p_low_sent:
			_p_low_sent = true
			p192_crumb("view.players server n=%d, never set - sending %d" % [int(d.n), P_NEVER_PLAYERS])
			var lnet = get_node_or_null("/root/Net")
			if lnet != null:
				lnet.send("view.players", {"n": P_NEVER_PLAYERS})
				p192_sent_n = P_NEVER_PLAYERS
			d = d.duplicate()
			d.n = P_NEVER_PLAYERS
			n = P_NEVER_PLAYERS
		if int(d.n) > PLAYERS_MAX:
			p192_crumb("view.players server n=%d above the max - sending %d" % [int(d.n), PLAYERS_MAX])
			var pnet = get_node_or_null("/root/Net")
			if pnet != null:
				pnet.send("view.players", {"n": PLAYERS_MAX})
				p192_sent_n = PLAYERS_MAX
		if n != int(v.show_players):
			v.show_players = n
			save_cfg()
			changed.emit("show_players")



func apply_world_fx() -> void :
	var w = _mget("world_fx")
	if w != null and w.has_method("set_enabled"):
		w.set_enabled(bool(v.get("world_fx", false)))

func apply_day_night() -> void :
	var on: = bool(v.get("day_night", false)) or int(v.get("lighting", 1)) == 0
	var e = _mget("env_ctl")
	if e != null and e.get("day_only") != null:
		e.day_only = not on
		if e.has_method("force_next"):
			e.force_next()
	var lf = _mget("lens_flare")
	if lf != null and lf.has_method("set_enabled"):
		lf.set_enabled(on or (e != null and e.get_script() != null and bool(e.get_script().p296_on)))


func apply_ground_shadow() -> void :
	var g = _mget("ground_shadow")
	if g != null and g.has_method("set_enabled"):
		g.set_enabled(bool(v.get("ground_shadow", true)))


func apply_shortcuts() -> void :
	var h = _mget("hud")
	if h != null:
		h.set("p23c_sc", {"enemy": bool(v.get("sc_target_enemy", false)), "support": bool(v.get("sc_target_support", false))})
		h.queue_redraw()










const P23G_ADV: = ["world_fx", "weather", "ground_shadow", "skill_fx", "progress_fx", "glow_exact", "render_scale"]
const P23G_LEVELS: = [
	{"world_fx": false, "weather": false, "ground_shadow": false, "skill_fx": 0, "progress_fx": false, "glow_exact": false, "render_scale": 0.65}, 
	{"world_fx": true, "weather": false, "ground_shadow": true, "skill_fx": 1, "progress_fx": true, "glow_exact": false, "render_scale": 1.0}, 
	{"world_fx": true, "weather": true, "ground_shadow": true, "skill_fx": 2, "progress_fx": true, "glow_exact": true, "render_scale": 1.0}, 
]
var _p23g_applying: = false
var _p23g_first: = false

static func p23g_device_level() -> int:



	return 0 if OS.get_name() != "Windows" and p_low_ram() else 1

func p23g_level(lv: int) -> void :
	if lv < 0 or lv > 2:
		return
	_p23g_applying = true
	var t: Dictionary = P23G_LEVELS[lv]
	for kk in t:
		set_value(kk, t[kk], false)
	var p23g_was: = int(_p23g_last_level)
	v.fx_quality = lv
	_p23g_applying = false
	apply_world_caps()
	if p23g_was >= 0 and lv < p23g_was:
		p23g_release()
	_p23g_last_level = lv
	save_cfg()
	print("JOBSRO p23g effects level %s" % ["Low", "Medium", "High"][lv])

func apply_weather() -> void :
	var w = _mget("weather")
	if w != null and w.has_method("set_enabled"):
		w.set_enabled(bool(v.get("weather", false)))

func apply_others_fx() -> void :
	SkillFx.p23g_others = 0

func apply_skill_fx() -> void :
	var m: = int(v.get("skill_fx", 1))
	if SkillFx.p_fx_mode == m:
		return
	SkillFx.p_fx_mode = m
	var bfx = load("res://scripts/fx/buff_fx.gd")
	bfx.p_fx_refresh_all()
	print("JOBSRO skill effects: %s" % ["None", "Mine + combat", "All"][clampi(m, 0, 2)])

func apply_glow() -> void :
	var want: = bool(v.get("glow_exact", false))
	if FxMat.gamma_exact == want and FxMat.gamma_add:
		return
	FxMat.gamma_add = true
	FxMat.gamma_exact = want
	FxMat._shaders.clear()
	FxMat._materials.clear()
	FxPlayer.clear_pools()


func apply_world_caps() -> void :
	var w = _mget("world_fx")
	if w == null or not (w.get("limits") is Dictionary):
		return
	if not w.has_meta("p23g_base"):
		w.set_meta("p23g_base", (w.limits as Dictionary).duplicate())
	var base: Dictionary = w.get_meta("p23g_base")
	var lim: Dictionary = base.duplicate()
	w.limits = lim




var _p23g_last_level: = -1

func p23g_release() -> void :
	FxPlayer.clear_pools()
	FxMat._shaders.clear()
	FxMat._materials.clear()
	FxMat._textures.clear()
	FxMat._meshes.clear()
	FxPlayer.graphs.clear()
	var w = _mget("world_fx")
	if w != null and w.has_method("set_enabled"):
		w.set_enabled(false)
		w.set_enabled(bool(v.get("world_fx", false)))


	var vp: = get_viewport()
	if vp != null:
		var sc: = vp.scaling_3d_scale
		vp.scaling_3d_scale = sc * 0.999
		( func(): vp.scaling_3d_scale = sc).call_deferred()
	print("JOBSRO p23g effects released (level down)")


const P73_GENERAL: = ["fps_cap", "sc_target_enemy", "sc_target_support", "short_bar", "short_bar_x", "short_bar_y", "short_bar_vert", "actions_x", "actions_y", "cam_radius", "cam_zoom_step", "master", "sfx", "footsteps", "music"]
var _p73_applying: = false

func p73_general() -> Dictionary:
	var out: = {}
	for k in P73_GENERAL:
		if v.has(k):
			out[k] = v[k]
	out["partyRefuseAll"] = bool(v.get("refuse_party", false))
	return out


func p73_apply_server(st) -> void :
	var data = st.get("data", st) if st is Dictionary else null
	if not (data is Dictionary):
		return
	_p73_applying = true
	if not data.has("fps_cap") and data.has("fps_limit"):
		data = data.duplicate()
		data["fps_cap"] = p_fps_from_index(data.fps_limit)
	for k in P73_GENERAL:
		if data.has(k) and str(data[k]) != str(v.get(k)):
			set_value(k, data[k], true)
	if data.has("partyRefuseAll") and bool(data.partyRefuseAll) != bool(v.get("refuse_party", false)):
		set_value("refuse_party", bool(data.partyRefuseAll), true)
	_p73_applying = false





var p192_sent_n: = 0
var _p192_ok: = false
var _p192_tries: = 0

func p192_world_entry() -> void :
	if not p195_is_set():
		p192_crumb("view.players not sent (never set: the server keeps its saved value)")
		return
	_p192_tries = 0
	_p192_ok = false
	get_tree().create_timer(0.5).timeout.connect(p192_try)

func p192_try() -> void :
	if _p192_ok or _p192_tries >= 3:
		return
	_p192_tries += 1
	_send_players()
	get_tree().create_timer(3.0).timeout.connect(p192_try)

func p192_crumb(text: String) -> void :
	print("JOBSRO " + text)
	var b = get_node_or_null("/root/Bench")
	if b != null and b.has_method("p20zf_crumb"):
		b.p20zf_crumb(text)




func p195_is_set() -> bool:
	var cf: = ConfigFile.new()
	return cf.load(cfg_path) == OK and bool(cf.get_value("meta", "p195_players_set", false))

func p195_mark_set() -> void :
	var cf: = ConfigFile.new()
	cf.load(cfg_path)
	cf.set_value("meta", "p195_players_set", true)
	cf.save(cfg_path)


func apply_short_bar() -> void :
	var ur = UiRoot.instance
	if ur != null and ur.has_method("p212_short_bar_apply"):
		ur.p212_short_bar_apply()



func apply_lighting() -> void :
	load("res://scripts/env/light_mode.gd").apply(int(v.get("lighting", 1)) == 0, main)





const FPS_LIMITS: = [20, 30, 40, 50, 60, 0]

func apply_fps() -> void :
	var cap: int = p_fps_snap(int(v.get("fps_cap", 0)))
	var ur = UiRoot.instance
	var sw = ur.windows.get("sleep_mode") if ur != null and ur.get("windows") is Dictionary else null
	if sw != null and is_instance_valid(sw) and sw.get("asleep") == true and sw.get("_saved") is Dictionary:
		sw._saved["max_fps"] = cap
		return
	Engine.max_fps = cap
	if OS.get_name() == "Windows":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if cap == 0 and not p_dual_gpu() else DisplayServer.VSYNC_ENABLED)
	print("JOBSRO fps limit: %s" % (str(cap) if cap > 0 else "unlimited"))


const P_LOW_RAM_PLAYERS: = 25
var _p_low_sent: = false

static func p_low_ram() -> bool:
	if p_force_weak():
		return true
	if OS.get_name() == "Windows":
		return false
	var phys: = float(OS.get_memory_info().get("physical", -1))
	if phys > 0.0:
		return phys <= 4.5 * 1073741800.0
	if OS.get_name() == "iOS":
		return p_ios_low_ram(OS.get_model_name())
	return false



static func p_ios_low_ram(model: String) -> bool:
	if not model.begins_with("iPhone"):
		return false
	var parts: = model.trim_prefix("iPhone").split(",")
	if parts.size() < 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return false
	var major: = int(parts[0])
	var minor: = int(parts[1])
	if major <= 12:
		return true
	if major == 13:
		return minor == 1 or minor == 2
	if major == 14:
		return minor == 4 or minor == 5 or minor == 6
	return false
var p_srv_players_set: = -1


const FPS_CAPS: = [20, 30, 60, 0]

static func p_fps_snap(x: int) -> int:
	if x <= 0:
		return 0
	var best: = 20
	for c in [20, 30, 60]:
		if x >= c:
			best = c
	return best

static func p_fps_from_index(i) -> int:
	if not (i is int or i is float):
		return 0
	return [20, 30, 30, 30, 60, 0][clampi(int(i), 0, 5)]



func p_view_test(i: int) -> void :
	var env = _mget("env_ctl")
	if env == null or not env.has_method("set_view_level"):
		return
	env.set_view_level(clampi(i, 0, VIEW_LEVELS - 1))
	if env.has_signal("env_updated") and not env.env_updated.is_connected(_on_env_updated):
		env.env_updated.connect(_on_env_updated, CONNECT_ONE_SHOT)
	print("JOBSRO viewlevel test %d (not saved)" % i)





const P_LOW_RAM_SCALE: = 0.65
var p_rs_chosen: = false

func p_rs_tier(cf: ConfigFile) -> void :
	p_rs_chosen = bool(cf.get_value("meta", "p_rs_chosen", false))
	p_rs065 = not _p23g_first and not bool(cf.get_value("meta", "p_rs065", false)) and p_low_ram()
	if true:
		return
	v.render_scale = validate("render_scale", P_LOW_RAM_SCALE)
	print("JOBSRO settings: weak class - 3D render scale %.2f by default (the player can raise it)" % float(v.render_scale))
	save_cfg.call_deferred()



static var _p_fw: = -1

static func p_force_weak() -> bool:
	if _p_fw < 0:
		_p_fw = 1 if OS.has_feature("staging") and FileAccess.file_exists("/sdcard/Android/data/com.forumshare.game.staging/files/force_weak.txt") else 0
		if _p_fw == 1:
			print("JOBSRO TEST: weak class forced (force_weak.txt)")
	return _p_fw == 1


const P_NEVER_PLAYERS: = 10


var p_fx3_migrate: = false


func apply_perf_box() -> void :
	Engine.set_meta(&"p_pb_on", bool(v.get("perf_box", false)))
	var hud = _mget("hud")
	if hud != null and is_instance_valid(hud) and hud.has_method("p_pb_sync"):
		hud.p_pb_sync()



var p_rs065: = false

func p_rs065_apply() -> void :
	if not p_rs065:
		return
	p_rs065 = false
	if float(v.render_scale) > P_LOW_RAM_SCALE + 0.001:
		_p23g_applying = true
		set_value("render_scale", P_LOW_RAM_SCALE, false)
		_p23g_applying = false
		if int(v.get("fx_quality", 1)) != 0:
			v.fx_quality = 3
		_p23g_last_level = -1 if int(v.fx_quality) == 3 else _p23g_last_level
		print("JOBSRO settings: <= 4 GB install - 3D render scale 0.65 once (owner 2026-10-29)")
	save_cfg()



func pcx_set_fullscreen(on: bool, _send: bool) -> void :

	var pc = get_node_or_null("/root/PcLayer")
	if pc != null and pc.has_method("pcx_fs_set"):
		pc.pcx_fs_set(on)



const P_DGPU: = "res://pc/pc_dualgpu.gd"

static func p_dual_gpu() -> bool:
	return OS.get_name() == "Windows" and ResourceLoader.exists(P_DGPU) and bool(load(P_DGPU).is_dual())
