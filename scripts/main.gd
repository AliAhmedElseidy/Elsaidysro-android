extends Node3D





const Terrain: = preload("res://scripts/terrain.gd")
const Statics: = preload("res://scripts/statics.gd")
const EntityScript: = preload("res://scripts/entity.gd")
const CharacterScript: = preload("res://scripts/character.gd")
const OrbitCam: = preload("res://scripts/orbit_cam.gd")
const HudScript: = preload("res://scripts/hud.gd")
const Crowd: = preload("res://scripts/crowd.gd")
const HitFlash: = preload("res://scripts/hitflash.gd")

const JANGAN_SPAWN: = Vector2(9649.35, 1645.35)

var terrain: Node3D
var statics: Node3D
var ents_root: Node3D
var cam: Camera3D
var hud: Control
var ui: CanvasLayer
var status_lbl: Label
var vitals_lbl: Label
var login_flow: Node = null
var action_box: HBoxContainer
var crowd: Node

var online: = false
var zone_id: = ""
var ents: = {}
var self_id: = -1
var self_ent: Node3D
var self_info: = {}
var hp: = 0.0
var mp: = 0.0
var max_hp: = 1.0
var max_mp: = 1.0

var self_target: = Vector2.ZERO
var self_moving: = false
var self_speed: = 7.5
var _joy_send_t: = 0.0
var _joy_last_send_ms: = 0.0
var _joy_last_heading: = 999.0
var _joy_was_active: = false
var target_id: = -1
var auto_attack: = false
var _atk_t: = 0.0
var known_skill: = ""
var _cmd_t: = 0.0
var _load_t0: = 0

func _ready() -> void :
	if OS.has_feature("cloud"):
		p67_cloud_setup()
	if Net.get("p_main_ps") == null and scene_file_path != "":
		Net.set("p_main_ps", load(scene_file_path))
	var p20j_b = get_node_or_null("/root/Bench")
	if p20j_b != null and p20j_b.has_method("p20j_event"):
		p20j_b.p20j_event("main scene ready")
	if p20j_b != null and p20j_b.has_method("p20zf_crumb"):
		p20j_b.p20zf_crumb("BUILD " + p_build_tag())
		p20j_b.p20zf_crumb("scene login")
	call_deferred("p_crash_report_run")
	if OS.get_name() == "Windows" and ResourceLoader.exists("res://pc/pc_devguard.gd"):
		load("res://pc/pc_devguard.gd").start()
	if OS.get_name() == "Windows" and ResourceLoader.exists("res://pc/pc_dualgpu.gd"):
		load("res://pc/pc_dualgpu.gd").start()
	print("JOBSRO userdir ", OS.get_user_data_dir())
	get_viewport().gui_focus_changed.connect(_p19e_focus)
	_confirm_vulkan_start()



	TranslationServer.set_locale("en")
	if not get_tree().node_added.is_connected(_ltr):
		get_tree().node_added.connect(_ltr)
	print("JOBSRO locale os %s -> %s, layout LTR" % [OS.get_locale(), TranslationServer.get_locale()])

	get_viewport().scaling_3d_scale = clampf(720.0 / maxf(1.0, DisplayServer.window_get_size().y), 0.25, 1.0)
	var p_bt: = Time.get_ticks_msec()
	_build_world()
	p_bootstep("world (zone %s)" % zone_loaded, p_bt)
	p_bt = Time.get_ticks_msec()
	_build_ui()
	p_bootstep("ui", p_bt)
	p_bt = Time.get_ticks_msec()
	audio = SroAudio.new()
	audio.main = self
	add_child(audio)
	p_bootstep("audio", p_bt)
	p_bt = Time.get_ticks_msec()
	if not Net.bridge_mode:
		add_child(load("res://scripts/settings_store.gd").new())
		add_child(load("res://scripts/fx/buff_fx.gd").new())
		add_child(load("res://scripts/fx/balloon_fx.gd").new())
		add_child(load("res://scripts/follow.gd").new())
	Net.frame.connect(_on_frame)
	_p14_ready()
	Net.status.connect( func(m): _status(m))
	Net.closed.connect( func(c, r):
		_entering = false
		_status("socket closed %d %s" % [c, r]))
	crowd = Crowd.new()
	crowd.main = self
	add_child(crowd)
	p_bootstep("settings / fx owners / crowd", p_bt)
	p_bt = Time.get_ticks_msec()
	_enter_offline()
	p_bootstep("placeholder player", p_bt)
	if Net.bridge_mode:
		_entering = true
		Net.overlay.ui_phase_changed.connect(_on_web_phase)
		Net.overlay.ui_rects_changed.connect(_on_web_rects)
		Net.overlay.web_log.connect(_on_web_log)
		hud.chat_pressed.connect( func(): Net.overlay.eval_js("document.getElementById('mm-chat-compact')?.click()"))
		Net.overlay.show()
		hud.bridge = true
	else:
		_start_login()

static func _ltr(n: Node) -> void :
	if n is Control and not (n.get_parent() is Control):
		(n as Control).layout_direction = Control.LAYOUT_DIRECTION_LTR


var world_env: Environment
var sun: DirectionalLight3D
var water_node: MeshInstance3D
var nav: SroNav
var env_ctl: SroEnvController
var _preload_skills: Array = []
var weapon_of: = {}
var ui_root: UiRoot = null
var audio: SroAudio = null
var vivid: Node = null
var town_life: Node = null

func _build_world() -> void :
	var env: = WorldEnvironment.new()
	world_env = Environment.new()
	world_env.background_mode = Environment.BG_COLOR
	world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_env.ambient_light_energy = 1.0
	world_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world_env.fog_enabled = true
	world_env.fog_mode = Environment.FOG_MODE_DEPTH
	world_env.fog_density = 1.0
	world_env.fog_depth_curve = 1.0
	env.environment = world_env
	add_child(env)
	vivid = load("res://scripts/vivid.gd").new()
	add_child(vivid)
	vivid.setup(self, world_env, "classic")
	sun = DirectionalLight3D.new()
	sun.light_energy = 1.0
	sun.light_specular = 0.15
	sun.shadow_enabled = false
	add_child(sun)
	_zone_load(p394_start_zone())
	ents_root = Node3D.new()
	add_child(ents_root)
	cam = OrbitCam.new()
	cam.fov = rad_to_deg(0.8)
	cam.near = 1.0
	cam.pitch = OrbitCam.DEFAULT_PITCH
	cam.dist = OrbitCam.DEFAULT_DIST
	add_child(cam)
	cam.make_current()

	env_ctl = SroEnvController.new()
	env_ctl.name = "Env"
	add_child(env_ctl)
	env_ctl.setup(zone_loaded, str(_zone_def(zone_loaded).dir), world_env, sun, terrain.material(), cam, water_node.material_override)
	env_ctl.set_view_level(0)
	terrain.view_radius = env_ctl.terrain_radius_u
	statics.view_radius = env_ctl.stream_radius_u
	player_light = load("res://scripts/env/player_light.gd").new()
	player_light.main = self
	add_child(player_light)
	town_life = load("res://scripts/town_life.gd").new()
	town_life.name = "TownLife"
	add_child(town_life)
	town_life.setup(self, "off")
	town_life.zone_loaded(zone_loaded)
	world_fx = load("res://scripts/world_fx.gd").new()
	world_fx.name = "WorldFxCtl"
	add_child(world_fx)
	world_fx.setup(self)
	world_fx.zone_loaded(zone_loaded)
	lens_flare = load("res://scripts/env/lens_flare.gd").new()
	lens_flare.name = "LensFlare"
	add_child(lens_flare)
	if RenderingServer.get_rendering_device() != null and not load("res://scripts/env/light_mode.gd").classic:
		p300_glow = load("res://scripts/post/sro_glow_layer.gd").new()
		add_child(p300_glow)
		p300_glow.attach(cam)
	add_child(load("res://scripts/ui/orig_notice.gd").new())
	ground_shadow = load("res://scripts/env/ground_shadow.gd").new()
	add_child(ground_shadow)
	ground_shadow.setup(self)
	var p22e_st = load("res://scripts/settings_store.gd").instance
	if p22e_st != null and p22e_st.has_method("apply_ground_shadow"):
		p22e_st.apply_ground_shadow()
	weather = load("res://scripts/env/weather.gd").new()
	add_child(weather)
	weather.setup(self)
	var p23h_st = load("res://scripts/settings_store.gd").instance
	if p23h_st != null and p23h_st.has_method("apply_weather"):
		p23h_st.apply_weather()
		p23h_st.apply_world_caps()
	var p22g_pc = load("res://scripts/pvp_cape.gd").new()
	add_child(p22g_pc)
	p22g_pc.setup(self)
	var p21y_x = load("res://scripts/fx/exp_fx.gd").new()
	add_child(p21y_x)
	p21y_x.setup(self)

func _focus(x: float, z: float) -> void :
	terrain.update_focus(x, z)
	statics.update_focus(x, z)










const DEFAULT_ZONE: = "jangan_province"
const MatFixS: = preload("res://scripts/matfix.gd")
static var ZONES: = {}
var zone_loaded: = ""
var _zsw: = {}
var _nav_task: = -1
var _nav_new: SroNav = null
var _nav_ok: = [false]
var _zone_t0: = 0
var zone_load_ms: = -1


class HeightsRef extends RefCounted:
	var heights: PackedInt32Array
	var origin_x: = 0.0
	var origin_z: = 0.0
	var cell: = 3.0
	var cols: = 0
	var rows: = 0

func _zone_def(zid: String) -> Dictionary:
	if ZONES.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/zones.json"))
		ZONES = j.zones if j is Dictionary else {}
	return ZONES.get(zid, {})

func _zone_load(zid: String) -> void :
	var z: = _zone_def(zid)
	var dir: = str(z.get("dir", "res://zones/jangan"))
	zone_loaded = zid
	terrain = Terrain.new()
	add_child(terrain)
	terrain.load_zone(dir, str(z.get("tiles", "res://assets/terrain/tiles_grid.png")))
	statics = Statics.new()
	add_child(statics)
	statics.load_zone(dir, terrain)
	water_node = preload("res://scripts/water.gd").new()
	add_child(water_node)
	water_node.build(str(z.get("water", "res://data/jangan_water.json")))


	nav = null
	EntityScript.nav = null
	var hr: = HeightsRef.new()
	hr.heights = terrain.heights
	hr.origin_x = terrain.origin_x
	hr.origin_z = terrain.origin_z
	hr.cell = terrain.cell
	hr.cols = terrain.cols
	hr.rows = terrain.rows
	_nav_new = SroNav.new()
	_nav_new.p24f_dev = true
	_nav_new.p218_floor = float(z.get("entityFloorY")) if z.get("entityFloorY") != null else NAN
	_nav_ok = [false]
	_nav_task = WorkerThreadPool.add_task(_nav_job.bind(_nav_new, dir, hr, _nav_ok), true, "zone nav")

static func _nav_job(n: SroNav, dir: String, hr: RefCounted, ok: Array) -> void :
	ok[0] = n.load_zone(dir, hr)

func _nav_poll() -> void :
	if _nav_task < 0 or not WorkerThreadPool.is_task_completed(_nav_task):
		return
	WorkerThreadPool.wait_for_task_completion(_nav_task)
	_nav_task = -1
	if _nav_ok[0]:
		nav = _nav_new
		EntityScript.nav = nav
		print("JOBSRO nav %s: %s %d file blockers (%d with derived)" % [zone_loaded, str(nav.p_loaded_path).get_file(), int(nav.file_blocker_count), int(nav.blocker_count)])
		for id in ents:
			var e = ents[id]
			if is_instance_valid(e) and e.kind != "ground_item" and e.has_method("_apply_transform"):
				e._apply_transform()
	else:
		push_error("nav: %s failed to load" % zone_loaded)
	_nav_new = null

func _zone_release() -> void :
	if is_instance_valid(tp_box):
		tp_box.queue_free()
	_pending = {}
	if town_life != null:
		town_life.zone_released()
	if world_fx != null:
		world_fx.zone_released()
	if _nav_task >= 0:

		_p23q_step("ZONE release leaves the nav load to Bench")
		var nb = get_node_or_null("/root/Bench")
		if nb != null and nb.has_method("p_orphan"):
			nb.p_orphan(_nav_task)
		else:
			WorkerThreadPool.wait_for_task_completion(_nav_task)
		_nav_task = -1
	nav = null
	_nav_new = null
	EntityScript.nav = null
	crowd.clear()
	for id in ents:
		ents[id].terrain = null
	_p23q_step("ZONE release %s nodes" % zone_loaded)
	for n in [terrain, statics, water_node]:
		if n != null:
			if n == terrain and n.has_method("p23q_jobs_done") and not n.p23q_jobs_done():
				n.p23q_defer = true
				remove_child(n)
				_p23q_grave.append(n)
				continue
			remove_child(n)
			n.free()
	terrain = null
	statics = null
	water_node = null



	for p in EntityScript._cache.keys():
		if not str(p).contains("/drops/"):
			EntityScript._cache.erase(p)
	_strip_keeps(MatFixS._keep)
	p23n_zone_release()
	get_tree().create_timer(2.0).timeout.connect(p_lru_zone_trim)


static func _strip_keeps(arr: Array) -> void :
	var seen: = {}
	var out: = []
	for m in arr:
		if m is BaseMaterial3D:
			var sig: String = Statics._sig(m)
			if seen.has(sig):
				continue
			seen[sig] = true
			for t in BaseMaterial3D.TEXTURE_MAX:
				(m as BaseMaterial3D).set_texture(t, null)
		out.append(m)
	arr.clear()
	arr.append_array(out)

func _zone_switch_now(zid: String) -> void :
	var t0: = Time.get_ticks_msec()
	var tr_r: float = terrain.view_radius if terrain else 700.0
	var st_r: float = statics.view_radius if statics else 450.0
	var from: = zone_loaded
	_p23q_step("ZONE switch %s -> %s start" % [from, zid])
	p90_crumb("zone switch %s -> %s" % [from, zid])
	_zone_release()
	p217_mem_step("zone released %s" % from)
	var t1: = Time.get_ticks_msec()
	_p23q_step("ZONE released, load %s" % zid)
	_zone_load(zid)
	_p23q_step("ZONE loaded %s" % zid)
	p217_mem_step("zone load start %s" % zid)
	terrain.view_radius = tr_r
	statics.view_radius = st_r
	if town_life != null:
		town_life.zone_loaded(zid)
	if world_fx != null:
		world_fx.zone_loaded(zid)
	env_ctl.set_zone(zid, str(_zone_def(zid).dir))
	env_ctl.terrain_material = terrain.material()
	env_ctl.water_material = water_node.material_override
	env_ctl.force_next()
	print("JOBSRO zone switch %s -> %s: release %d ms, load %d ms" % [from, zid, t1 - t0, Time.get_ticks_msec() - t1])



func _zone_begin(zid: String, after: Callable = Callable(), force: = false) -> bool:
	if _zone_def(zid).is_empty():
		return false
	show_loading(zid)
	_zone_t0 = Time.get_ticks_msec()
	zone_load_ms = -1
	if _zsw.is_empty():
		_zsw = {"zone": zid, "frames": 0, "queue": [], "after": after, "force": force}
	else:
		_zsw.zone = zid
		_zsw.after = after
		_zsw.force = force
	return true

func _zone_tick() -> void :
	_nav_poll()
	_p394_tick()
	_p19r_drain()
	if _zsw.is_empty():
		return
	_zsw.frames += 1
	if _zsw.frames < 3:
		return
	var sw: = _zsw
	if str(sw.zone) != zone_loaded or sw.force:
		_zone_switch_now(str(sw.zone))
	_zsw = {}
	if (sw.after as Callable).is_valid():
		(sw.after as Callable).call()
	_p19r_backlog.append_array(sw.queue)
	_p19r_drain()


func _zone_place_self(zid: String) -> void :
	if self_ent == null:
		return
	var sp: Dictionary = _zone_def(zid).get("spawn", {})
	self_ent.terrain = terrain
	self_ent.bx = float(sp.get("x", 0.0))
	self_ent.bz = float(sp.get("z", 0.0))
	self_ent.by = float(sp.y) if sp.get("y") != null else NAN
	self_target = Vector2(self_ent.bx, self_ent.bz)
	self_moving = false
	_focus(self_ent.bx, self_ent.bz)

func _enter_offline() -> void :
	online = false
	var sp: = JANGAN_SPAWN
	if FileAccess.file_exists("user://start.txt"):
		var t: = FileAccess.get_file_as_string("user://start.txt").split(" ", false)
		if t.size() >= 2:
			sp = Vector2(float(t[0]), float(t[1]))
	var d: = {"id": 1, "kind": "player", "name": "OFFLINE", "x": sp.x, "z": sp.y, 
		"rotY": 0.0, "appearance": {"style": "chinaman_warrior", 
		"equip": {"weapon": "sword03", "chest": "heavy03_chest", "pants": "heavy03_pants", 
			"head": "heavy03_head", "shoulder": "heavy03_shoulder", "gloves": "heavy03_gloves", 
			"boots": "heavy03_boots", "shield": "shield03"}}}
	_spawn_self(d)

func _spawn_self(d: Dictionary) -> void :
	for id in ents.keys():
		ents[id].queue_free()
	ents.clear()
	self_id = int(d.id)
	var e: = _add_entity(d)
	e.is_self = true
	self_ent = e
	if e.get("chr") != null:
		CharacterScript.wfx_self = e.chr
	self_target = Vector2(e.bx, e.bz)
	self_moving = false
	cam.target = e
	_focus(e.bx, e.bz)

func _add_entity(d: Dictionary) -> Node3D:
	var id: = int(d.id)
	d = p380_keep_dead(d)
	p218_entity_fix(d)
	p91_take_ko(d)
	if _p21e_pending_mount.has(id) and id != self_id and str(d.get("kind", "")) == "player" and not (d.get("mount") is Dictionary):
		var pm: Dictionary = _p21e_pending_mount[id]
		_p21e_pending_mount.erase(id)
		if _now() - float(pm.at) < 10000.0 and pm.m is Dictionary:
			d = d.duplicate()
			d["mount"] = pm.m
	if ents.has(id):
		if _p19r_in_place(ents[id], d):
			return ents[id]
		ents[id].queue_free()
	var e: Node3D = EntityScript.new()
	ents_root.add_child(e)
	if str(d.get("kind", "")) == "player" and id != self_id:
		e.p398_lite = p398_start_lite(id) or p_spawn_defer(id, d)
	e.setup(d, terrain)
	var app = d.get("appearance")
	if app is Dictionary and app.get("equip") is Dictionary:
		weapon_of[id] = str(app.equip.get("weapon", "")) if app.equip.get("weapon") != null else ""
	ents[id] = e
	if e.kind == "ground_item":
		audio.ground_drop(d)
	if e.kind == "player" and d.get("stall") is Dictionary:

		load("res://scripts/stall_look.gd").sync(e, d.stall, true)
		var sw = ui_root.windows.get("stall") if ui_root != null else null
		if sw != null:
			sw.boards[id] = d.stall
	elif e.kind == "player":
		p160_stall_known(e, id)
	return e

func remove_entity(id: int) -> void :
	if ents.has(id) and id != self_id and str(ents[id].kind) in ["player", "monster"]:
		_p23n_left += 1
		_p23n_left_at = _now()
	if ents.has(id) and id != self_id:

		_action_finalize(id, "removed")
		_dy_release_entity(id)
		_swing_seen.erase(id)
		weapon_of.erase(id)
		_atk_pick.erase(id)
		if audio != null and audio.has_method("p_forget"):
			audio.p_forget(ents[id])
		p134_retire(ents[id])
		ents.erase(id)
		if id == target_id:
			target_id = -1


func _mk_label(pos: Vector2, size: int) -> Label:
	var l: = Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	ui.add_child(l)
	return l

func _build_ui() -> void :
	ui = CanvasLayer.new()
	add_child(ui)
	var np_layer: = CanvasLayer.new()
	np_layer.layer = 0
	add_child(np_layer)
	var np: Node2D = preload("res://scripts/nameplates.gd").new()
	np.main = self
	np_layer.add_child(np)
	hud = HudScript.new()
	ui.add_child(hud)
	if Net.has_meta("p68_hud_chat"):
		if Net.get_meta("p68_hud_chat") is Array:
			hud.chat_lines = (Net.get_meta("p68_hud_chat") as Array).duplicate(true)
		Net.remove_meta("p68_hud_chat")
	hud.attack_pressed.connect(_on_attack_btn)
	hud.slot_pressed.connect(_on_hud_slot)
	hud.quick_cleared.connect( func(i: int):
		if i >= 0 and i < quick_ids.size() and quick_ids[i] != null:
			quick_ids[i] = null
			if ui_root != null:
				ui_root._save_quick()
			_refresh_slots())
	hud.page_changed.connect( func(pg): _refresh_slots())
	hud.page_changed.connect(p78_page_changed)
	hud.p23c_shortcut.connect(p23c_shortcut)

	if not Net.bridge_mode:
		ui_root = UiRoot.new()
		ui_root.main = self
		add_child(ui_root)
		hud.bridge = true
	status_lbl = _mk_label(Vector2(8, 690), 14)
	_build_hud()
	_build_loading()
	vitals_lbl = _mk_label(Vector2(8, 670), 14)
	vitals_lbl.visible = false
	_p19r_build_revive()

var hp_bar: ProgressBar
var mp_bar: ProgressBar
var tgt_box: VBoxContainer
var tgt_name: Label
var tgt_bar: ProgressBar

func _mk_bar(col: Color, w: float) -> ProgressBar:
	var b: = ProgressBar.new()
	b.custom_minimum_size = Vector2(w, 22)
	b.show_percentage = false
	var fill: = StyleBoxFlat.new()
	fill.bg_color = col
	var bg: = StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	return b

func _build_hud() -> void :
	var v: = VBoxContainer.new()
	v.position = Vector2(12, 96)
	ui.add_child(v)
	hp_bar = _mk_bar(Color(0.8, 0.15, 0.12), 300)
	mp_bar = _mk_bar(Color(0.15, 0.35, 0.85), 300)
	v.add_child(hp_bar)
	v.add_child(mp_bar)
	v.visible = false
	tgt_box = VBoxContainer.new()
	tgt_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tgt_box.position = Vector2(-180, 10)
	tgt_box.custom_minimum_size = Vector2(360, 0)
	ui.add_child(tgt_box)
	tgt_name = Label.new()
	tgt_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tgt_name.add_theme_font_size_override("font_size", 22)
	tgt_name.add_theme_constant_override("outline_size", 6)
	tgt_name.add_theme_color_override("font_outline_color", Color.BLACK)
	tgt_box.add_child(tgt_name)
	tgt_bar = _mk_bar(Color(0.8, 0.15, 0.12), 360)
	tgt_box.add_child(tgt_bar)
	tgt_box.visible = false

func _update_hud() -> void :
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	mp_bar.max_value = max_mp
	mp_bar.value = mp
	var t: Node3D = ents.get(target_id)
	tgt_box.visible = t != null and online and not Net.bridge_mode and ui_root == null
	if t:
		tgt_name.text = "%s  %d/%d" % [t.ename, t.hp, t.max_hp]
		tgt_bar.max_value = t.max_hp
		tgt_bar.value = t.hp


var load_layer: CanvasLayer
var load_bar: ProgressBar
var _loading: = true
var _entering: = false
const LOADING_ART: = {"jangan_province": "loading_zangan", "donwhang_province": "loading_dunwhang", 
	"hotan_province": "loading_hotan", "samarkand_province": "loading_samarkand", 
	"europe_province": "loading_constantinople"}

func _build_loading() -> void :
	load_layer = CanvasLayer.new()
	load_layer.layer = 50
	add_child(load_layer)
	var tr: = TextureRect.new()
	tr.name = "art"
	tr.texture = load("res://assets/ui/screens/loading_zangan.webp")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	load_layer.add_child(tr)
	load_bar = _mk_bar(Color(0.85, 0.7, 0.3), 600)
	load_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	load_bar.position = Vector2(-300, -70)
	load_layer.add_child(load_bar)

func show_loading(zone: String) -> void :
	_loading = true
	load_layer.visible = true
	var art: String = LOADING_ART.get(zone, "loading_china_1")
	var art_path: = "res://assets/ui/screens/%s.webp" % art
	if not ResourceLoader.exists(art_path):
		art_path = "res://assets/ui/screens/loading_zangan.webp"
	(load_layer.get_node("art") as TextureRect).texture = load(art_path)

var _wr_pending: = {}
var _srv_ready: = {}
var world_active: = false
const WR_SAFETY_MS: = 30000
var _ready_frames: = 0

func _send_world_ready() -> void :
	if _wr_pending.is_empty():
		return
	var lm: = Time.get_ticks_msec() - int(_wr_pending.t0)
	if not Net.bridge_mode:
		Net.send("world.ready", {"zone": str(_wr_pending.zone), "loadMs": lm})
		var p24b_b = get_node_or_null("/root/Bench")
		if p24b_b != null and p24b_b.has_method("p20zf_crumb"):
			p24b_b.p20zf_crumb("world ready %s" % str(_wr_pending.zone))
	print("JOBSRO world.ready sent %s after %d ms" % [str(_wr_pending.zone), lm])
	_wr_pending = {}
	p355_release()
	if Engine.has_meta(&"p211_tp_member"):
		var p211_tp = Engine.get_meta(&"p211_tp_member")
		Engine.remove_meta(&"p211_tp_member")
		if p211_tp is Dictionary and Time.get_ticks_msec() - int(p211_tp.get("at", 0)) < 60000 and not Net.bridge_mode:
			Net.send("taction.teleport", p211_tp.msg)

func _update_loading() -> void :


	if not _wr_pending.is_empty():
		var late: = Time.get_ticks_msec() - int(_wr_pending.at) > WR_SAFETY_MS
		if late or ( not p_still_covered() and not _srv_ready.is_empty()):
			_send_world_ready()
	if not _loading:
		if p_cover_on:
			p_cover_low(false)
		return
	var pend: int = statics.pending() + terrain.pending()
	if online and statics.has_method("p_pending_near"):

		pend = statics.p_pending_near(P_NEAR_R) + terrain.pending()
	if _nav_task >= 0:
		pend += 1
	load_bar.max_value = 100
	load_bar.value = 100.0 - minf(100.0, pend * 0.25)


	var ready: = pend == 0 and not _entering and _zsw.is_empty()


	if online and pend > 0 and p_zi_ms > 0:
		p_seen_work = true
	if ready and online and p_zi_ms > 0 and not p_seen_work and Time.get_ticks_msec() - p_zi_ms < 1500:
		ready = false
	if ready and online and p_warm_state == 1 and p_zi_ms > 0 and Time.get_ticks_msec() - p_zi_ms < P_WARM_CAP_MS:
		ready = false
	if ready and online and p_zi_ms > 0 and p_entry_wave_hold():
		ready = false
	if ready and online and p_zi_ms > 0 and p_gfx_prep_hold():
		ready = false
	p_cover_low( not ready)
	p_load_log(pend)


	if ready and (self_ent == null or not is_finite(self_ent.by)):
		ready = false
	if ready and _ready_frames < 2:
		_ready_frames += 1
		ready = false
	hud.visible = not _loading or ready
	if ui_root != null:
		ui_root.visible = not _loading or ready
	if ready:
		_ready_frames = 0
		_loading = false
		load_layer.visible = false
		p_ew_since = 0
		if _zone_t0 > 0:
			zone_load_ms = Time.get_ticks_msec() - _zone_t0
			_zone_t0 = 0
			print("JOBSRO zone ready %s in %d ms self y %.2f" % [zone_loaded, zone_load_ms, self_ent.by if self_ent != null else NAN])
			var p20zf_b = get_node_or_null("/root/Bench")
			if p20zf_b != null and p20zf_b.has_method("p20zf_crumb"):
				p20zf_b.p20zf_crumb("zone ready %s %.1f %.1f" % [zone_loaded, self_ent.bx if self_ent != null else 0.0, self_ent.bz if self_ent != null else 0.0])
			p90_mem("zone")
		EntAnim.snap_until_ms = Time.get_ticks_msec() + 3000.0



func _on_web_phase(p: String) -> void :
	hud.visible = p == "world"




const MM_RES_PRESETS: = [[1280, 720], [1366, 768], [1600, 900], [1920, 1080], [2560, 1440], [3440, 1440]]
var web_settings: = {}

func _apply_web_settings(st: Dictionary) -> void :
	web_settings = st
	var dpr: = maxf(0.5, _num(st.get("dpr"), 1.0))
	var cw: = maxf(1.0, _num(st.get("cssW"), 1.0))
	var ch: = maxf(1.0, _num(st.get("cssH"), 1.0))
	var idx: = clampi(int(_num(st.get("presetIndex"), 0.0)), 0, MM_RES_PRESETS.size() - 1)
	var rs: = _num(st.get("renderScale3d"), 1.0)
	if rs <= 0.0:
		rs = 1.0
	var pair: Array = MM_RES_PRESETS[idx]
	var tw: = minf(cw * dpr, float(pair[0]) * rs)
	var th: = minf(ch * dpr, float(pair[1]) * rs)
	var level: = clampf(maxf(cw / tw, ch / th), 0.25, 2.0)
	var buf_w: = cw / level
	var win: = DisplayServer.window_get_size()
	get_viewport().scaling_3d_scale = clampf(buf_w / maxf(1.0, float(win.x)), 0.25, 1.0)
	if st.get("viewDistanceIdx") != null and env_ctl:
		env_ctl.set_view_level(int(_num(st.viewDistanceIdx, 0.0)))
	if st.get("cameraRadiusU") != null and cam:
		cam.dist = clampf(_num(st.cameraRadiusU, 14.0), cam.min_dist, cam.max_dist)
	print("[settings] preset %d rs %.2f -> 3D %dx%d (scale %.3f) view %s cam %s" % [idx, rs, 
		int(get_viewport().scaling_3d_scale * win.x), int(get_viewport().scaling_3d_scale * win.y), 
		get_viewport().scaling_3d_scale, str(st.get("viewDistanceIdx")), str(st.get("cameraRadiusU"))])

func _on_web_log(text: String) -> void :
	if text.begins_with("SETTINGS "):
		var st = JSON.parse_string(text.substr(9))
		if st is Dictionary:
			_apply_web_settings(st)
		return
	if text.begins_with("HUDVIS "):
		var v = JSON.parse_string(text.substr(7))
		if v is Dictionary:
			for k in v:
				hud.vis[k] = bool(v[k])
			if not hud.vis.joy:
				hud.joy_vec = Vector2.ZERO
			hud.queue_redraw()

func _set_cd(group: String, ready_at_server: float) -> void :
	var left: = ready_at_server - Net.server_now()
	if group != "" and left > 50.0:
		var until: = Time.get_ticks_msec() + left
		for g in load("res://scripts/skill_shared.gd").lines(group):
			if until > float(hud.cooldowns.get(g, 0.0)):
				hud.cooldowns[g] = until
		hud.queue_redraw()

func _web_target(id: int) -> void :
	p343_note_pick(id)
	if Net.bridge_mode and Net.overlay:
		Net.overlay.eval_js("window.__sroSetTarget && __sroSetTarget(%s)" % ("null" if id < 0 else str(id)))


func _on_web_rects(json: String) -> void :
	var rs = JSON.parse_string(json)
	var scr: = DisplayServer.window_get_size()
	var big: = false
	if rs is Array:
		for r in rs:
			if r is Array and r.size() >= 4 and float(r[2]) * float(r[3]) > 0.15 * scr.x * scr.y:
				big = true
	hud.chat_visible = not big
	hud.queue_redraw()

func _status(m: String) -> void :
	status_lbl.text = m
	status_lbl.visible = not online or ui_root == null
	print("JOBSRO ", m)




func _start_login() -> void :
	login_flow = load("res://scripts/ui/login/login_flow.gd").new()
	login_flow.main = self
	add_child(login_flow)
	login_flow.start()

func begin_world(c: Dictionary, r: Dictionary) -> void :
	_status("entering %s on channel %d..." % [c.name, Net.channel])
	_load_t0 = Time.get_ticks_msec()


	var cz: = str(c.get("zone", "")) if c.get("zone") != null else ""
	if Net.channel == Net.P20U_EVENT_CHANNEL:
		cz = ""
	if cz == "" or cz == zone_loaded or not _zone_begin(cz):
		show_loading(zone_loaded)
	_entering = true
	Net.open_ws(str(r.wsUrl), str(r.ticket))


func _on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	if t == "zone.init":
		p398_zone_room = bool(d.get("eventRoom", false))
	if t == "entity.stop" and p24k_swallow(d):
		return
	if p23x_rx_n > 0 and (t in p23x_rx_types or (p23x_rx_types.has("*") and not (t in ["entity.move", "entity.stop", "env.clock", "state.delta"])) or (p23x_rx_types.has("*cd") and (JSON.stringify(d).to_lower().contains("cool") or JSON.stringify(d).to_lower().contains("readyat")))):
		p23x_rx_n -= 1
		print("JOBSRO rxlog %d %s %s" % [Time.get_ticks_msec(), t, JSON.stringify(d).left(900)])

	if not _zsw.is_empty():
		_zsw.queue.append([t, d])
		return
	if not _p394_q.is_empty() and not _p19r_draining:
		_p19r_backlog.append([t, d])
		return
	if not _p19r_backlog.is_empty() and not _p19r_draining:
		_p19r_backlog.append([t, d])
		return
	if t == "zone.transfer" and d.get("ticket") != null:
		_p19r_ws_transfer(d)
	if t == "zone.transfer" or t == "zone.init":
		_p21e_pending_mount.clear()
		var zt: = str(d.get("zoneId", ""))
		p380_zone_check(zt)
		if zt != zone_loaded and _zone_begin(zt):
			if t == "zone.init":
				_zsw.queue.append([t, d])
			return
	if t == "zone.init" and d is Dictionary:
		if Net.k8_active and d.get("self") is Dictionary and d.self.get("settings") != null:
			var p73ss = load("res://scripts/settings_store.gd").instance
			if p73ss != null and is_instance_valid(p73ss) and p73ss.has_method("p73_apply_server"):
				p73ss.p73_apply_server(d.self.settings)
		if p23x_rx_n > 0 and d.get("self") is Dictionary:
			var ks: Array = []
			for k in d.self:
				ks.append("%s:%d" % [k, JSON.stringify(d.self[k]).length()])
			print("JOBSRO rxlog zone.init self keys ", ", ".join(ks))
		var p72s = d.get("skillTiming") if d.get("skillTiming") != null else (d.self.get("skillTiming") if d.get("self") is Dictionary else null)
		if p72s != null:
			p72_take(p72s)
	match t:
		"world.ready":

			_srv_ready = d
			print("JOBSRO srv world.ready zone %s resumed %s transfer %s serverLoadMs %s" % [str(d.get("zoneId", "")), 
				str(d.get("resumed", false)), str(d.get("transfer", false)), str(d.get("serverLoadMs", "-"))])
		"world.activate":
			world_active = true
			_p91b_kick = true
			print("JOBSRO world.activate loadMs %s" % str(d.get("loadMs", "-")))
		"zone.init":
			if mv_ce_note(d):
				mv_reset_epoch()
			_p21d_crumb("zone.init rx")
			p_fx2_trim_after_load()
			_p21e_pending_mount.clear()
			if d.get("clientFlags") is Dictionary:
				p21e_flags_apply(d.clientFlags)
			_p21d_first_frame = false
			_pend_hits.clear()
			_pend_ehp.clear()
			_on_zone_init(d)

			hud.cooldowns.clear()
			var zs = d.get("self")
			if zs is Dictionary and zs.get("cooldowns") is Array:
				for c in zs.cooldowns:
					if c is Dictionary:
						_set_cd(str(c.get("groupId", "")), _num(c.get("readyAt"), 0.0))
		"cast.ok":
			_set_cd(str(d.get("groupId", "")), _num(d.get("readyAt"), 0.0))
			if not bool(d.get("shared", false)) and not p49_is_imbue(str(d.get("groupId", ""))):
				p24x_lock(d)
		"env.clock":
			env_ctl.on_env_clock(d)
		"state.delta":
			var p_pb_t0: = Time.get_ticks_usec()
			_p19r_petlog(d)
			var p19r_add: = {}
			for a in d.get("add", []):
				p19r_add[int(a.id)] = true
				if int(a.id) != self_id:
					_add_entity(a)
			for id in d.get("rem", []):
				if p19r_add.has(int(id)):
					continue
				if p214_pets.has(int(id)):
					continue

				p_jobrem_log(int(id))
				if p_tcorpse_hold(int(id)):
					continue
				remove_entity(int(id))
			Bench.padd("state_delta", Time.get_ticks_usec() - p_pb_t0)
		"entity.move":
			var id: = int(d.id)
			if p73_dash_busy(id):
				return
			if id == self_id:


				if _self_casting() and not p68_dashing(self_id):
					_cast_cancel_local(self_id, null)
					var sa = _actions.get(self_id)
					if sa != null and not sa.fired:
						_action_finalize(self_id, "moved")
				_self_move(d)
			elif ents.has(id):
				if not _mt.is_empty() and id == int(_mt.id):
					_mt.rows.append("%d,MOVE,%s" % [Time.get_ticks_msec(), JSON.stringify(d).replace(",", ";")])
				ents[id].on_move(d)
		"entity.stop", "entity.teleport":
			var id: = int(d.id)
			if t == "entity.teleport":
				_p21e_pending_mount.erase(id)
			if id == self_id:
				var mv_bump: = mv_ce_note(d)
				if mv_bump:
					mv_reset_epoch()
				if t == "entity.stop" and not mv_bump and mv_stale_stop(d):
					return
				if t == "entity.stop":
					mv_hold_note(d)


				var blink: = bool(d.get("blink", false))
				if t == "entity.teleport" and not blink and Vector2(float(d.x) - self_ent.bx, float(d.z) - self_ent.bz).length() > 150.0:
					show_loading(zone_id)
					audio.warp()
				if Net.is_dev():
					print("JOBSRO self %s server %.2f,%.2f drawn %.2f,%.2f err %.2f" % [t, float(d.x), float(d.z), self_ent.bx, self_ent.bz, 
						Vector2(float(d.x) - self_ent.bx, float(d.z) - self_ent.bz).length()])
				var err: = Vector2(float(d.x) - self_ent.bx, float(d.z) - self_ent.bz)
				if t == "entity.stop":
					P_MOVE_METRICS.self_stop(err.length())
				if t == "entity.teleport" and p68_dashing(id):
					_self_blend = Vector3(err.x, err.y, P68_DASH_MS)
					p68_dash_at.erase(id)
				elif t == "entity.stop" and Net.soft_move and err.length() <= SOFT_U:
					_self_blend = Vector3.ZERO
				elif t == "entity.stop" and Net.soft_move and err.length() <= SOFT_SNAP_U:
					_self_blend = Vector3(err.x, err.y, STOP_BLEND_MS)
				elif t == "entity.stop" and err.length() <= STOP_BLEND_U:
					_self_blend = Vector3(err.x, err.y, STOP_BLEND_MS)
				else:
					_self_blend = Vector3.ZERO
					self_ent.bx = float(d.x)
					self_ent.bz = float(d.z)
				if t == "entity.stop" and d.get("y") != null and not is_nan(self_ent.by) and absf(self_ent.by - float(d.y)) > 1.0:

					var cy: = "stop-y %s x %.1f z %.1f pred %.2f srv %.2f speed %.1f err %.2f" % [zone_id, float(d.x), float(d.z), self_ent.by, float(d.y), self_speed, err.length()]
					print("JOBSRO " + cy)
					_p21d_crumb(cy)
				if t == "entity.stop":



					if d.get("y") != null:
						self_ent.by = float(d.y)
						self_ent._p24i_lx = float(d.x)
						self_ent._p24i_lz = float(d.z)
				self_target = Vector2(float(d.x), float(d.z))
				self_moving = false


				if Net.is_dev():
					print("JOBSRO self %s applied: now %.2f,%.2f (%s)" % [t, self_ent.bx, self_ent.bz, "glide" if _self_blend.z > 0.0 else "snap"])
				if t == "entity.teleport" and _self_blend.z <= 0.0:
					self_ent.rot_draw = NAN


					self_ent.by = float(d.y) if d.get("y") != null else NAN
			elif ents.has(id):
				if not _mt.is_empty() and id == int(_mt.id):
					_mt.rows.append("%d,%s,%s" % [Time.get_ticks_msec(), t.to_upper(), JSON.stringify(d).replace(",", ";")])
				if t == "entity.stop":
					ents[id].on_stop(d)
				elif p68_dashing(id):
					p68_dash_at.erase(id)
					ents[id].on_stop(d)
				else:
					ents[id].on_teleport(d)
		"statuses.update":
			p74_statuses(d)

			var sid_: = int(d.get("id", -1))
			if ents.has(sid_) and ents[sid_].anim and d.get("statuses") is Array:
				var st_on: = false
				for x in d.statuses:
					if x is Dictionary and str(x.get("code", "")) == "st":
						st_on = true
				ents[sid_].anim.set_stunned(st_on)
		"entity.hp":
			var id: = int(d.id)
			if ctl_on:
				_ctl_if(id, -1, "ehp", "id %d hp %s" % [id, str(d.get("hp"))])
			if ents.has(id) and str(ents[id].get("model_key")).begins_with("COS_T_"):
				_p_ehp_last[id] = float(d.hp)
			if int(_pend_hits.get(id, 0)) > 0:
				_pend_ehp[id] = [float(d.hp), float(d.maxHp)]
			elif ents.has(id):
				ents[id].set_hp(float(d.hp), float(d.maxHp))
				if id == self_id and float(d.hp) > 0.0:
					_p21f_alive_sign("entity.hp %d" % int(float(d.hp)))
		"vitals.update":
			if not p212_vitals_fresh(d):
				return
			hp = float(d.get("hp", hp))
			if d.get("hp") != null and float(d.hp) > 0.0:
				_p21f_alive_sign("vitals %d" % int(float(d.hp)))
			mp = float(d.get("mp", mp))
		"stats.update", "progress.update", "xp.update":
			p164_balance(d)
			_set_exp(d)
			_set_level(d)
			hp = float(d.get("hp", hp))
			mp = float(d.get("mp", mp))
			if d.get("derived") is Dictionary:
				max_hp = float(d.derived.get("maxHp", max_hp))
				max_mp = float(d.derived.get("maxMp", max_mp))
			p24m_clamp_vitals(d)
		"auto.stop":
			p175_auto_stop(d)
		"auto.windup":
			p398_note(d)
			_on_auto_windup(d)
		"combat.event":
			if int(d.get("dst", -1)) == self_id and d.get("src") != null:
				FxPlayer.p99_attackers[int(d.src)] = Time.get_ticks_msec() + 5000.0
				p192_hit_unseen(int(d.src))
			if ctl_on:
				var hit_local: = -1.0
				if d.get("st") != null and d.get("hitMs") != null:
					hit_local = float(d.st) + float(d.hitMs) - (Net.server_now() - _now())
				if ctl_on:
					_ctl_if(int(d.get("src", -1)), int(d.get("dst", -1)), "cev", "src %s dst %s kind %s dmg %s dstHp %s st %s hitMs %s hitLocalIn %d rtt %d" % [str(d.get("src")), 
						str(d.get("dst")), str(d.get("kind")), str(d.get("dmg")), str(d.get("dstHp")), str(d.get("st")), str(d.get("hitMs")), 
						int(hit_local - _now()) if hit_local > 0.0 else -99999, int(Net.rtt_ms)])
			if ctl_on and bool(d.get("crit", false)):
				print("JOBSRO p25c crit rx src %s dst %s kind %s dmg %s" % [str(d.get("src")), str(d.get("dst")), str(d.get("kind")), str(d.get("dmg"))])
			if d.has("dstHp") and ents.has(int(d.get("dst", -1))):
				d["_hpBefore"] = ents[int(d.dst)].hp
			var p_ct: = Time.get_ticks_usec()
			_on_combat_event(d)
			p_sect("cev_rx", p_ct)
		"combat.monsterAction":


			var id: = int(d.get("id", d.get("src", -1)))
			var tid: = int(d.get("targetId", -1))
			var contact: = _num(d.get("contactMs"), 0.0)
			var slot: = str(d.get("slot", ""))
			if ctl_on:
				_ctl_if(id, tid, "mact", "src %d dst %d skill %s contactMs %d castMs %s" % [id, tid, str(d.get("skillId")), int(contact), str(d.get("castMs"))])


			var p_mt: = Time.get_ticks_usec()
			var mc = _mob_contacts(str(d.get("skillId", "")), ents.get(id))
			if mc is Dictionary:
				if SkillFx.log_timing:
					print("JOBSRO mob contact %s clip %s contacts %s (server %d, slot %s)" % [d.get("skillId"), mc.get("clip"), str(mc.c), int(contact), slot])
				contact = float(mc.c[0])
				if str(mc.get("clip", "")) != "":
					slot = str(mc.clip)
				_dy_hit_schedule(id, _key(id, d.get("aid")), contact, mc.c)
			else:
				_dy_cast_start(id, _key(id, d.get("aid")), contact)
			p_mt = p_sect("mact_sched", p_mt)
			if ents.has(id):
				ents[id].set_face(ents.get(tid), contact + 500.0)
				p_mt = p_sect("mact_face", p_mt)
				if ents[id].anim:
					ents[id].anim.play_attack(slot)
				p_mt = p_sect("mact_anim", p_mt)
				SkillFx.monster_action(ents[id], str(d.get("skillId", "")), ents.get(tid), 
					_num(d.get("castMs"), 0.0), contact, d)
				p_mt = p_sect("mact_fx", p_mt)
				audio.attack_shout(ents[id])
				audio.monster_skill(ents[id], str(d.get("skillId", "")), _num(d.get("castMs"), 0.0), contact)
				p_sect("mact_snd", p_mt)
		"item.reset.done":
			_p20r_reset_done(d)
		"combat.death":

			var did: = int(d.id)
			if not p_transport_dead_ok(did, {}):
				print("JOBSRO transport death ignored id %d (its HP %s)" % [did, str(_p_ehp_last.get(did))])
				return
			p_tcorpse_note(did)
			p380_mark_dead(did)
			p92_target_dead(did)
			if ctl_on:
				_ctl_if(did, int(d.get("killerId", -1)), "death_rx", "id %d killer %s aid %s" % [did, str(d.get("killerId")), str(d.get("aid"))])
			var dk: = _key(int(d.get("killerId", -1)), d.get("aid")) if d.get("aid") != null else _auto_key(int(d.get("killerId", -1)))
			var p21f_rx: = _now()
			if p21w_death_shown(did):
				pass
			else:
				_dy_gate_follow(dk, func(): p21w_death_late(did, p21f_rx))
		"revive.result":


			var rid: = int(d.get("id", self_id)) if d.get("id") != null else self_id
			if rid == self_id:
				if mv_ce_note(d):
					mv_reset_epoch()
			if d.get("ok") == null or bool(d.get("ok")):
				p380_dead.erase(rid)
			if d.get("ok") != null and not bool(d.get("ok")):
				print("JOBSRO revive.result failed id %d reason %s" % [rid, str(d.get("reason", ""))])
			elif rid == self_id:
				_p21f_alive_at = _now()
				if self_ent:
					self_ent.set_dead(false)
					audio.revive(self_ent)
				hp = float(d.get("hp", hp))
				mp = float(d.get("mp", mp))
			elif ents.has(rid):
				ents[rid].set_dead(false)
				if d.get("hp") != null:
					ents[rid].set_hp(float(d.hp), ents[rid].max_hp)
				audio.revive(ents[rid])
		"cast.start":
			p398_note(d)
			_on_cast_start(d)
		"skill.timing":
			p72_take(d)
		"return.begin":
			p73_return_begin(d)
		"return.end":
			p73_return_until = 0.0
		"skill.fire":
			p68_dash_fire(d)
			_on_skill_fire(d)
		"cast.cancel":

			var id: = int(d.get("id", -1))
			if id == self_id:
				Net.p28_kick("cast.cancel")
			_cast_cancel_local(id, d.get("aid"))
			var act = _actions.get(id)
			if act != null and not (d.get("aid") != null and act.aid != null and int(act.aid) != int(d.aid)):
				_action_finalize(id, "cancelled")
		"progress.levelUp":


			_set_level(d)
		"fx.levelUp":
			if ents.has(int(d.get("id", -1))):
				SkillFx.level_up(ents[int(d.id)])
				audio.level_up(ents[int(d.id)])
		"fx.itemUsed":
			if ents.has(int(d.get("id", -1))):
				SkillFx.item_used(ents[int(d.id)], str(d.get("group", "")))
				if int(d.id) == self_id and _now() - p90_combat_at < 10000.0:
					p90_mem("potion_combat")
				audio.item_used(ents[int(d.id)], str(d.get("group", "")))
		"appearance.update":
			var id: = int(d.id)
			if ents.has(id) and ents[id].chr and d.get("equip") is Dictionary:

				ents[id].chr.apply_equip(d.equip, _self_plus() if id == self_id and CharacterScript.self_plus_from_inventory else d.get("plus"))
				var wid: String = str(d.equip.get("weapon", "")) if d.equip.get("weapon") != null else ""
				ents[id].set_weapon(wid)
				weapon_of[id] = wid
			elif ents.has(id) and bool(ents[id].get("p398_lite")) and d.get("equip") is Dictionary:
				ents[id].p398_take_appearance({"equip": d.equip, "plus": d.get("plus")})
				weapon_of[id] = str(d.equip.get("weapon", "")) if d.equip.get("weapon") != null else ""
		"mount.update":

			var id: = int(d.get("id", -1))
			if ents.has(id):
				ents[id].set_mount(d.get("mount"))
				_p21e_mount_speed(id, d)
			elif id != self_id:
				_p21e_pending_mount[id] = {"m": d.get("mount"), "at": _now(), "d": d}
		"buff.ended":
			_p21e_buff_ended(d)
		"client.flags":
			p21e_flags_apply(d.get("flags") if d.get("flags") is Dictionary else d)
		"gold.confirm":
			if d is Dictionary and ui_root != null:
				ui_root.open_window("gold_confirm", d)
		"gold.redeemed":
			if d is Dictionary and ui_root != null:
				p208_sys("%s gold has been added." % load("res://scripts/ui/item_db.gd").num(float(load("res://scripts/kit/kit_p9h323.gd").gold_of(d))))
		"silk.confirm":
			if d is Dictionary and ui_root != null:
				ui_root.open_window("silk_confirm", d)
		"party.target":
			if d is Dictionary:
				p211_leader_target = int(d.get("targetId", -1)) if d.get("targetId") != null else -1
		"silk.sent":
			if d is Dictionary and ui_root != null:
				p208_sys("%s silk sent%s." % [load("res://scripts/ui/item_db.gd").num(float(d.get("silk", 0))), (" to " + str(d.to)) if d.get("to") != null else ""])
		"silk.received":
			if d is Dictionary and ui_root != null:
				p208_sys("You received %s silk%s." % [load("res://scripts/ui/item_db.gd").num(float(d.get("silk", 0))), (" from " + str(d.from)) if d.get("from") != null else ""])
		"silk.redeemed":
			if d is Dictionary and ui_root != null:
				p208_sys("%s silk has been added to your account." % load("res://scripts/ui/item_db.gd").num(float(d.get("silk", 0))))
		"arena.coin":
			if d is Dictionary and d.get("coins") != null:
				load("res://scripts/ui/shop_npc.gd").p208_arena_bal = int(d.coins)
				var p208_sw = ui_root.windows.get("shop") if ui_root != null else null
				if p208_sw != null and p208_sw.visible:
					p208_sw._relayout()
		"chest.notify":
			if d is Dictionary:
				load("res://scripts/ui/chest_window.gd").has_new = int(d.get("count", 0)) > 0
				if ui_root != null and ui_root.get("top") != null:
					ui_root.top.queue_redraw()
		"chest.received":
			if d is Dictionary and ui_root != null:
				var p208_t: String = load("res://scripts/ui/chest_window.gd").received(d)
				var p208_cw = ui_root.win("chat")
				if p208_cw != null and p208_cw.has_method("on_frame"):
					p208_cw.on_frame("chat.recv", {"ch": "system", "text": p208_t})
				ui_root.toast(p208_t)
				if ui_root.get("top") != null:
					ui_root.top.queue_redraw()
		"entity.rich":
			var rich_id: = int(d.get("id", -1))
			if ents.has(rich_id) and ents[rich_id].has_method("rich_from"):
				ents[rich_id].rich_from(d)
		"entity.title":
			var p208_id: = int(d.get("id", -1))
			if ents.has(p208_id) and ents[p208_id].has_method("p208_title_from"):
				ents[p208_id].p208_title_from(d)
		"entity.pickup":

			var id: = int(d.get("id", -1))
			if ents.has(id) and ents[id].anim and (ents[id].kind == "player" or ents[id].kind == "pet"):
				ents[id].anim.play_pickup()
			if ents.has(id) and ents[id].kind == "player":
				audio.pickup(ents[id])
		"inv.update":
			if d.get("bag") is Array:
				bag = d.bag
				_refresh_slots()

			if d.get("equip") is Dictionary and self_info.get("inventory") is Dictionary:
				self_info.inventory.equip = d.equip
				if CharacterScript.self_plus_from_inventory and self_ent and self_ent.chr:
					self_ent.chr.set_plus(_self_plus())
		"chat.recv":
			if str(d.get("ch", "local")) == "system":
				print("JOBSRO sys line %s" % str(d.get("text", d.get("key", ""))))

			if str(d.get("ch", "local")) != "system" and not load("res://scripts/ui/social_window.gd").is_blocked(str(d.get("from", "")) if d.get("from") != null else ""):
				var cfrom: = str(d.get("from", "")) if d.get("from") != null else ""
				if cfrom != "" and (d.get("channel") is float or d.get("channel") is int):
					cfrom = "%s CH%d" % [cfrom, int(d.channel)]
				hud.chat_lines.append([str(d.get("ch", "local")), load("res://scripts/ui/chat_format.gd").clean(("%s: %s" % [cfrom, d.get("text", "")]) if cfrom != "" else str(d.get("text", "")))])
				if hud.chat_lines.size() > 50:
					hud.chat_lines.pop_front()
				hud.queue_redraw()
		"chat.pm":
			if str(d.get("kind", "")) in ["in", "out"] and not (str(d.kind) == "in" and load("res://scripts/ui/social_window.gd").is_blocked(str(d.get("peer", "")))):
				hud.chat_lines.append(["pm", load("res://scripts/ui/chat_format.gd").clean("%s: %s%s" % [d.get("peer", ""), "→ " if str(d.kind) == "out" else "← ", d.get("text", "")])])
				if hud.chat_lines.size() > 50:
					hud.chat_lines.pop_front()
				hud.queue_redraw()
		"err":
			_status("err %s %s <- %s" % [d.get("code", ""), d.get("key", ""), Net.request_of(d.get("q"))])
			p42_err(d)
			p72_err(d)
			if Net.request_of(d.get("q")) == "combat.attack" or str(d.get("code", "")) == "ERR_RANGE":
				_p21_pred_cancel("refused")
				if str(d.get("code", "")) == "ERR_RANGE":
					auto_attack = false
			if str(d.get("key", "")) == "" and (Net.request_of(d.get("q")).begins_with("item.") or Net.request_of(d.get("q")).begins_with("inv.")):
				print("JOBSRO err raw %s" % JSON.stringify(d))


			if p21w_not_found(d, Net.request_of(d.get("q"))):
				pass
			elif Net.request_of(d.get("q")) == "combat.attack" and str(d.get("code", "")) == "ERR_VALIDATION" and target_id >= 0 and p88_is_lying(target_id):
				auto_attack = false
			elif ui_root != null:
				load("res://scripts/ui/err_toast.gd").on_err(d, Net.request_of(d.get("q")), ui_root, Time.get_ticks_msec())
			if not online:
				_entering = false
		"kick":
			_status("kicked: %s" % d.get("reason", ""))
			_p19r_kick(d)
		"sys.notice":
			print("JOBSRO notice sys %s" % JSON.stringify(d).left(300))
			if str(d.get("key", "")) == "sys.gpet.starving" and ui_root != null:
				var fm = load("res://scripts/ui/chat_format.gd")
				ui_root.toast(fm.tr_key("sys.gpet.starving", fm.resolve(d.get("params", {}))), 4.0)
			elif load("res://scripts/event_ctf.gd").p20zx_cat("sys.notice", d) == "":
				_p20s_banner(d)
		"notice.broadcast":
			print("JOBSRO notice bc %s" % JSON.stringify(d).left(300))
			if load("res://scripts/event_ctf.gd").p20zx_cat("notice.broadcast", d) == "":
				_p19w_notice(d)
		"party.assist":
			p23c_assist_result(d)
		"gpet.state", "pet.state":
			print("JOBSRO %s %s" % [t, JSON.stringify(d).left(400)])
			p214_pet_state(t, d)



func _self_plus() -> Dictionary:
	var out: = {}
	var inv = self_info.get("inventory")
	if inv is Dictionary and inv.get("equip") is Dictionary:
		for slot in inv.equip:
			var it = inv.equip[slot]
			if it is Dictionary and it.get("plus") != null:
				out[slot] = int(load("res://scripts/ui/item_db.gd").p_shown_plus(it))
	return out

func _on_zone_init(d: Dictionary) -> void :
	_srv_ready = {}
	p_warm_state = 1
	p_zi_ms = Time.get_ticks_msec()
	p_seen_work = false
	world_active = false
	audio.zone_init()
	online = true
	_entering = false
	crowd.clear()

	for act_id in _actions.keys():
		_action_finalize(act_id, "reset")
	_dy_flush_all()
	_dy_by_ent.clear()
	_swing_seen.clear()
	_self_cast_until = 0.0
	_self_swing_until = 0.0
	_self_down_until = 0.0
	zone_id = str(d.get("zoneId", ""))
	self_info = d.get("self", {})
	self_id = int(self_info.get("entityId", -1))
	hp = float(self_info.get("hp", 0))
	mp = float(self_info.get("mp", 0))
	var der: Dictionary = self_info.get("derived", {})
	max_hp = float(der.get("maxHp", 1))
	max_mp = float(der.get("maxMp", 1))
	hud.cname = str(self_info.get("name", ""))
	hud.level = int(self_info.get("level", 1))
	_set_exp(self_info)
	hud.channel_text = "CH %d" % Net.channel
	var p24v_pending: = ui_root != null and float(ui_root.get("_hotbar_save_at")) > 0.0 and hotbar is Dictionary and not hotbar.is_empty()
	var p24v_local = hotbar
	hotbar = self_info.get("hotbar", {}) if self_info.get("hotbar") is Dictionary else {}
	if p24v_pending:
		hotbar = p24v_local
	p24v_refill()
	if ui_root != null and ui_root.has_method("p_gear_purge"):
		ui_root.p_gear_purge()
	bag = (self_info.get("inventory", {}) as Dictionary).get("bag", [])
	if p78_page >= 0:
		hud.page = p78_page
		hotbar["page"] = p78_page
	elif hotbar.has("page"):
		hud.page = int(hotbar.page)
	p78_page = int(hud.page)
	_refresh_slots()

	_preload_skills.clear()
	for pg in hotbar.get("pages", []):
		if pg is Array:
			for e in pg:
				if e is Dictionary and str(e.get("kind", "")) == "skill":
					_preload_skills.append(str(e.groupId))
	hud.queue_redraw()
	known_skill = ""
	for s in self_info.get("knownSkills", []):
		var gid: = str(s.get("groupId", s.get("id", ""))) if s is Dictionary else str(s)
		if known_skill == "" and gid != "":
			known_skill = gid
	var self_d: = {}
	for e in d.get("entities", []):
		if int(e.id) == self_id:
			self_d = e
	if self_d.is_empty():
		self_d = {"id": self_id, "kind": "player", "x": 0, "z": 0}
	if not self_d.has("appearance"):
		var eq: = {}
		var inv: Dictionary = self_info.get("inventory", {})
		for slot in inv.get("equip", {}):
			var it = inv.equip[slot]
			if it is Dictionary:
				eq[slot] = it.itemId
		self_d.appearance = {"style": self_info.get("style", "chinaman_warrior"), "equip": eq}
	if CharacterScript.self_plus_from_inventory and self_d.appearance is Dictionary:
		self_d.appearance.plus = _self_plus()
	self_d.name = self_info.get("name", "")
	_spawn_self(self_d)
	p394_spawn(d.get("entities", []))
	p214_pets.clear()
	_p19r_self_pets(d)


	_p394_after.append(_p394_warm)
	_p394_tick()
	if _zone_def(zone_id).is_empty():
		_status("zone %s is not in this build" % zone_id)
	var load_ms: = Time.get_ticks_msec() - _load_t0


	_wr_pending = {"zone": zone_id, "t0": _zone_t0 if _zone_t0 > 0 else p_wr_t0(), "at": Time.get_ticks_msec()}
	_p18l_resume_ready()
	_status("in world: %s @ %s (%.1f, %.1f) ch%d, %d entities, load %d ms, skill %s" % [self_info.get("name", ""), 
		zone_id, self_ent.bx, self_ent.bz, Net.channel, ents.size(), load_ms, known_skill])
	var p20zg_b = get_node_or_null("/root/Bench")
	if p20zg_b != null and p20zg_b.has_method("p20zf_crumb"):
		p20zg_b.p20zf_crumb("world %s" % str(self_info.get("name", "")))


func _set_exp(d: Dictionary) -> void :
	if not (d.has("xp") or d.has("xpToNext")):
		return
	var nxt: = _num(d.get("xpToNext"), 0.0)
	hud.exp_pct = 0.0 if nxt <= 0.0 else clampf(100.0 * _num(d.get("xp")) / nxt, 0.0, 100.0)
	hud.queue_redraw()

static func _num(v, dflt: = 0.0) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and v.is_valid_float():
		return v.to_float()
	return dflt

func _self_move(d: Dictionary) -> void :
	if self_ent.dead:
		return
	if p54_twitch(d):
		return
	if mv_ce_note(d):
		mv_reset_epoch()
	elif mv_echo_move(d):
		return
	var f: = Vector2(float(d.fx), float(d.fz))
	var fe: = f - Vector2(self_ent.bx, self_ent.bz)
	if P_MOVE_METRICS.on:
		var mm_bl: bool = Net.soft_move and fe.length() > SOFT_U and fe.length() <= SOFT_SNAP_U
		P_MOVE_METRICS.self_echo(fe.length(), not mm_bl and fe.length() > 3.0, mm_bl)
	if Net.soft_move and fe.length() > SOFT_U and fe.length() <= SOFT_SNAP_U:
		_self_blend = Vector3(fe.x, fe.y, STOP_BLEND_MS)
		print("JOBSRO self correct %.2f u (blend)" % fe.length())
	elif fe.length() > 3.0:
		_self_snaps += 1
		print("JOBSRO self snap %.2f u" % f.distance_to(Vector2(self_ent.bx, self_ent.bz)))
		self_ent.bx = f.x
		self_ent.bz = f.y
		if d.get("fy") != null:
			self_ent.by = float(d.fy)
			self_ent.p24i_mark()
	if not pcx_old_leg(d):
		self_target = Vector2(float(d.tx), float(d.tz))
	self_speed = float(d.get("speed", 7.5))
	if not _p21e_self_mounted:
		_p21e_foot_speed = self_speed
	self_moving = true
	self_ent.clear_face()

static func _now() -> float:
	if EntAnim.now_override >= 0.0:
		return EntAnim.now_override
	return float(Time.get_ticks_msec())


func _face(e: Node3D, tid: int, ms: = 2500.0) -> void :
	if e != null and e.has_method("set_face"):
		e.set_face(ents.get(tid), ms)







var _self_cast_until: = 0.0
var _self_swing_until: = 0.0
var _self_down_until: = 0.0

func _self_casting() -> bool:
	return _now() < _self_cast_until

func _self_locked() -> bool:
	var t: = _now()
	return t < _self_cast_until or t < _self_swing_until or t < _self_down_until or (self_ent != null and self_ent.dead) or p49_cc_locked()



func _drop_self_prediction() -> void :
	if self_ent == null:
		return
	self_moving = false
	self_target = Vector2(self_ent.bx, self_ent.bz)






const TURN_OK_RAD: = 0.35
const TURN_MAX_MS: = 150.0

func _turn_first_ms(e: Node3D, tid: int) -> float:
	if e == null or e != self_ent or tid == self_id or not ents.has(tid):
		return 0.0
	var t: Node3D = ents[tid]
	var left: float = e.turn_left_to(t.bx, t.bz)
	if left <= TURN_OK_RAD:
		return 0.0
	return minf(TURN_MAX_MS, log(left / TURN_OK_RAD) / EntityScript.ROT_RATE)

var _atk_pick: = {}
func _play_attack_on(e: Node3D, tid: int) -> void :
	if e == null or e.anim == null:
		return
	var wait: = _turn_first_ms(e, tid)
	if e.kind == "player":
		_atk_pick[int(e.id)] = [e.anim.pick_attack(), maxf(0.0, wait), _now()]
	if wait <= 0.0:
		e.anim.play_attack()
		if ctl_on:
			_ctl_if(int(e.id), tid, "clip", "attack %d" % int(e.id))
		_berserk_trail(e)
		return
	var eid: int = e.id
	_gate_at(_now() + wait, func():
		var x = ents.get(eid)
		if x != null and x.anim:
			x.anim.play_attack()
			_berserk_trail(x))

func _berserk_trail(e) -> void :
	if e.kind != "player" or e.anim == null or e.anim.ap == null:
		return
	load("res://scripts/berserk.gd").attack_trail(e, e.anim.ap.current_animation_length * 1000.0)
	load("res://scripts/fx/buff_fx.gd").imbue_trail(e, e.anim.ap.current_animation_length * 1000.0)


var _gate_q: Array = []
var _gate_next: = INF

func _gate_at(t: float, cb: Callable) -> void :
	if t <= _now():
		cb.call()
		return
	_gate_q.append([t, cb])
	_gate_next = minf(_gate_next, t)

func _run_gates() -> void :
	if _gate_q.is_empty() or _now() < _gate_next:
		return
	var now: = _now()
	var due: Array = []
	_gate_next = INF
	var i: = 0
	while i < _gate_q.size():
		var g: Array = _gate_q[i]
		if float(g[0]) <= now:
			due.append(g[1])
			_gate_q.remove_at(i)
		else:
			_gate_next = minf(_gate_next, float(g[0]))
			i += 1
	for cb in due:
		(cb as Callable).call()






const CY: = 8000.0
var _dy: = {}
var _dy_by_ent: = {}
var _dy_due: = INF

static func _key(id: int, aid) -> String:
	return str(id) if aid == null else "%d:%d" % [id, int(aid)]

static func _auto_key(id: int) -> String:
	return "%d:auto" % id

func _dy_cast_start(ent: int, key: String, ms: float) -> void :
	if ctl_on:
		_ctl_if(ent, -1, "gate", "%s hold %d" % [key, int(ms)])
	_dy_release(key)
	if ms <= 0.0:
		return
	_dy_open(ent, key, _now() + minf(ms, CY), [])

func _dy_hit_schedule(ent: int, key: String, first: float, offs: Array) -> void :
	if ctl_on:
		_ctl_if(ent, -1, "gate", "%s first %d offs %s" % [key, int(first), str(offs)])
	_dy_release(key)
	var now: = _now()
	var hits: Array = []
	for o in offs:
		hits.append(now + minf(maxf(0.0, float(o)), CY))
	_dy_open(ent, key, now + minf(maxf(0.0, first), CY), hits)

func _dy_remaining(key: String) -> float:
	var g = _dy.get(key)
	return maxf(0.0, float(g.anchor) - _now()) if g != null else 0.0

func _dy_open(ent: int, key: String, anchor: float, hits: Array) -> void :
	var fin: = anchor
	for h in hits:
		fin = maxf(fin, float(h))
	_dy[key] = {"ent": ent, "anchor": anchor, "hits": hits, "final": fin, "q": [], "last": 0.0}
	var s: Dictionary = _dy_by_ent.get_or_add(ent, {})
	s[key] = true
	_dy_due = minf(_dy_due, fin)

func _dy_drop(key: String) -> void :
	var g = _dy.get(key)
	if g == null:
		return
	_dy.erase(key)
	var s = _dy_by_ent.get(g.ent)
	if s != null:
		s.erase(key)
		if s.is_empty():
			_dy_by_ent.erase(g.ent)

func _dy_release(key: String) -> void :
	var g = _dy.get(key)
	if g == null:
		return
	_dy_drop(key)
	var q: Array = g.q
	while not q.is_empty():
		var it: Array = q.pop_front()
		(it[1] as Callable).call()

func _dy_release_entity(ent: int) -> void :
	var s = _dy_by_ent.get(ent)
	if s == null:
		return
	for key in (s as Dictionary).keys():
		_dy_release(key)

func _dy_flush_all() -> void :
	for key in _dy.keys():
		_dy_release(key)
	_dy_due = INF

func _dy_gate(key: String, cb: Callable) -> void :
	var g = _dy.get(key) if key != "" else null
	if g == null:
		cb.call()
		return
	_dy_dispatch(key, g, float(g.anchor), cb)

func _dy_gate_hit(key: String, idx: int, cb: Callable) -> void :
	var g = _dy.get(key)
	if g == null:
		cb.call()
		return
	var hits: Array = g.hits
	var at: float = float(hits[clampi(idx, 0, hits.size() - 1)]) if hits.size() > 0 else float(g.anchor)
	_dy_dispatch(key, g, at, cb)

func _dy_gate_follow(key: String, cb: Callable) -> void :
	var g = _dy.get(key)
	if g == null:
		cb.call()
		return
	var r: = maxf(float(g.anchor), float(g.last))
	for it in g.q:
		r = maxf(r, float(it[0]))
	_dy_dispatch(key, g, r, cb)

func _dy_dispatch(key: String, g: Dictionary, at: float, cb: Callable) -> void :
	var now: = _now()
	var a: = minf(maxf(at, float(g.last)), now + CY)
	if a <= now:
		_dy_flush_due(g, a)
		g.last = maxf(float(g.last), a)
		cb.call()
		if is_same(_dy.get(key), g) and (g.q as Array).is_empty() and _now() >= float(g.final):
			_dy_drop(key)
		return
	var q: Array = g.q
	var o: = q.size()
	while o > 0 and float(q[o - 1][0]) > a:
		o -= 1
	q.insert(o, [a, cb])
	_dy_due = minf(_dy_due, a)

func _dy_flush_due(g: Dictionary, t: float) -> void :
	var q: Array = g.q
	while not q.is_empty() and float(q[0][0]) <= t:
		var it: Array = q.pop_front()
		g.last = maxf(float(g.last), float(it[0]))
		(it[1] as Callable).call()


func _dy_tick() -> void :
	if _dy.is_empty() or _now() < _dy_due:
		return
	var now: = _now()
	_dy_due = INF
	for key in _dy.keys():
		var g = _dy.get(key)
		if g == null:
			continue
		_dy_flush_due(g, now)
		if not is_same(_dy.get(key), g):
			continue
		var q: Array = g.q
		if q.is_empty():
			if now >= float(g.final):
				_dy_drop(key)
			else:
				_dy_due = minf(_dy_due, float(g.final))
		else:
			_dy_due = minf(_dy_due, float(q[0][0]))



var _actions: = {}
const TLT: = 3000.0

func _stop_cast_fx(a: Dictionary) -> void :
	var st = a.get("fx")
	if st is Dictionary:
		for h in st.get("cast", []):
			h.stop()
		st.cast = []
		st.done = true



func _action_finalize(id: int, reason: String) -> void :
	var a = _actions.get(id)
	if a == null:
		return
	_actions.erase(id)
	a.reason = reason
	if reason != "superseded" and reason != "completed":
		_dy_release(_key(id, a.aid))
	if reason != "completed" and a.get("fx") is Dictionary:
		a.fx["cut"] = true
		p_dup_note("cut")
	_stop_cast_fx(a)
	if reason != "completed":
		for h in a.get("snd", []):
			h.cancel()
	var e = ents.get(id)
	if e != null and e.anim and reason != "death":
		e.anim.skill_cancel()

func _actions_tick() -> void :
	if _actions.is_empty():
		return
	var now: = _now()
	var late: = -1
	for id in _actions:
		var a: Dictionary = _actions[id]
		if not a.fired and now > float(a.end) + TLT:
			late = id
			break
	if late >= 0:
		_action_finalize(late, "timeout")


func _cast_cancel_local(id: int, aid) -> void :
	if aid == null:
		_dy_release_entity(id)
	else:
		_dy_release(_key(id, aid))
	if ents.has(id):
		ents[id].clear_face()
	if id == self_id:
		_self_cast_until = 0.0
		p53_rel = 0.0



func _on_cast_start(d: Dictionary) -> void :
	var p_cs_pre: = Time.get_ticks_usec()
	var id: = int(d.get("id", -1))
	p74_cast_started(d)
	if load("res://scripts/fx2/fx2_effect.gd").p_spawnlog and int(d.get("id", -1)) == self_id:
		print("JOBSRO fxcast %s t=%d castMs %s" % [str(d.get("groupId", d.get("skillId", ""))), Time.get_ticks_msec(), str(d.get("castMs"))])
	if ctl_on:
		_ctl_if(id, int(d.get("targetId", -1)) if d.get("targetId") != null else -1, "cast", "id %d skill %s castMs %s" % [id, str(d.get("skillId", d.get("groupId"))), str(d.get("castMs"))])
	var tid: = int(d.targetId) if d.get("targetId") != null else -1
	var cast_ms: = _num(d.get("castMs"), 0.0)
	var group: = str(d.get("groupId", ""))
	if p49_is_imbue(group):
		p49_imbue_cast(id, group)
		return
	var now: = _now()


	var p21w_inst: = cast_ms <= 0.0 or bool(d.get("instant", false))
	if id == self_id and not d.has("p42") and p42_adopt(d):
		return
	if id == self_id:
		_drop_self_prediction()
		_self_cast_until = now + cast_ms if cast_ms > 0.0 else maxf(_self_cast_until, now + cast_ms)
		p_srv_lock = false
		p24x_lock(d)
		p53_rel = now + maxf(0.0, cast_ms)
		p28_hook(group)
	if ents.has(id):
		ents[id].set_face(p_fx_tgt(tid) if tid >= 0 else null, cast_ms + 500.0)
		if id != self_id:
			ents[id].p21_action_start()

	var anchor: = now - maxf(0.0, Net.server_now() - _num(d.get("at"), Net.server_now()))
	var started: = minf(anchor, now)
	_action_finalize(id, "superseded")
	var aid = d.get("aid")
	var act: = {"aid": aid, "group": group, "started": started, "end": started + cast_ms, "fired": false, "fx": null, "reason": ""}
	_actions[id] = act
	_dy_cast_start(id, _key(id, aid), maxf(0.0, started + cast_ms - now))
	var e = ents.get(id)
	if e == null:
		return
	var p_cs_t0: = Time.get_ticks_usec()
	Bench.padd("cs_pre", p_cs_t0 - p_cs_pre)
	if e.anim and not p21w_inst:
		var tok: = int(aid) if aid != null else 0
		var wait: = _turn_first_ms(e, tid)
		if wait <= 0.0:
			e.anim.skill_windup(tok, group, started)
			if ctl_on:
				_ctl_if(id, tid, "clip", "skill %d %s" % [id, group])
		else:
			var eid: int = id
			_gate_at(now + wait, func():
				var x = ents.get(eid)
				if x != null and x.anim and is_same(_actions.get(eid), act):
					x.anim.skill_windup(int(act.aid) if act.aid != null else tok, group, started))
	var p_cs_t1: = Time.get_ticks_usec()
	act.fx = null if p21w_inst else pcast_at(e, func(): return SkillFx.windup(e, group, p_fx_tgt(tid) if tid >= 0 else null))
	var p_cs_t2: = Time.get_ticks_usec()
	act.snd = audio.skill_windup(e, group, SkillFx.group(group))
	Bench.padd("cast_anim", p_cs_t1 - p_cs_t0)
	Bench.padd("cast_fx", p_cs_t2 - p_cs_t1)
	Bench.padd("cast_snd", Time.get_ticks_usec() - p_cs_t2)


func _schedule_fire_gate(id: int, key: String, flight: float, offs: Array) -> void :
	if offs.is_empty():
		return
	var n: = _dy_remaining(key)
	var hits: Array = []
	for o in offs:
		hits.append(n + flight + float(o))
	_dy_hit_schedule(id, key, n, hits)



func _on_skill_fire(d: Dictionary) -> void :
	var p_sf0: = Time.get_ticks_usec()
	var id: = int(d.get("id", -1))
	var sid: = str(d.get("skillId", ""))
	if sid != "":
		_p20x_last_sid[id] = sid
	if d.get("anchor") is Dictionary:
		_p20z_fire_anchor[id] = d.anchor
	var grp: = SkillFx.group_of_skill(sid)
	if p49_is_imbue(grp):
		p49_imbue_fire(id, sid, grp)
		return
	var aid = d.get("aid")
	var tid: = int(d.targetId) if d.get("targetId") != null else -1
	if id == self_id:
		var am: = _num(EntAnim.skill_def(grp).get("actionMs"), 0.0)
		p53_rel = minf(p53_rel, _now())
		if am > 0.0:
			if not p_srv_lock:
				_self_cast_until = maxf(_self_cast_until, _now() + am)
		p24x_lock(d)
		p28_hook(grp)
	var flight: = _num(d.get("flightMs"), -1.0)
	if flight < 0.0:
		flight = SkillFx.flight_ms(ents.get(id), sid, ents.get(tid)) if tid >= 0 and ents.has(id) and ents.has(tid) else 0.0
	var offs: Array = SkillFx.data().hitPlans.get(sid, [])


	var imp = SkillFx.impact_plan(ents.get(id), sid, ents.get(tid) if tid >= 0 else null)
	if imp is Array and not imp.is_empty():
		offs = imp
		flight = 0.0
	if SkillFx.log_timing:
		print("JOBSRO fire gate t=%d %s hits %s" % [_now(), sid, str(offs)])
	Bench.padd("sf_plan", Time.get_ticks_usec() - p_sf0)
	var act = _actions.get(id)
	if act != null and not act.fired and (aid == null or act.aid == null or int(act.aid) == int(aid)):
		if aid != null:
			act.aid = aid
		act.fired = true
		var key: = _key(id, act.aid)
		var p_sfg: = Time.get_ticks_usec()
		_schedule_fire_gate(id, key, flight, offs)
		_predict_impacts(id, key, sid, tid)
		Bench.padd("sf_gate", Time.get_ticks_usec() - p_sfg)
		_dy_gate(key, func():
			if not is_same(_actions.get(id), act) and str(act.reason) != "death":
				return
			_finisher(id, act, sid, grp, tid, key, flight, offs))
		return

	_action_finalize(id, "superseded")
	var na: = {"aid": aid, "group": grp, "started": _now(), "end": _now(), "fired": true, "fx": null, "reason": ""}
	_actions[id] = na



	var e0 = ents.get(id)
	if e0 != null:
		na.snd = audio.skill_windup(e0, grp, SkillFx.group(grp))
	var k2: = _key(id, aid)
	_schedule_fire_gate(id, k2, flight, offs)
	_predict_impacts(id, k2, sid, tid)
	_finisher(id, na, sid, grp, tid, k2, flight, offs)

func _finisher(id: int, act: Dictionary, sid: String, grp: String, tid: int, key: String, flight: float, offs: Array) -> void :
	var e = ents.get(id)
	if e != null:
		var p_sfa: = Time.get_ticks_usec()
		if e.anim:
			e.anim.skill_finisher(int(act.aid) if act.aid != null else 0, grp)
		var p_sff: = Time.get_ticks_usec()
		pcast_at(e, func(): return SkillFx.fire(e, sid, p_fx_tgt(tid) if tid >= 0 else null, act.fx))
		Bench.padd("sf_anim", p_sff - p_sfa)
		Bench.padd("sf_fx", Time.get_ticks_usec() - p_sff)
		if _p20z_fire_anchor.has(id) and grp.begins_with(SkillFx.P20X_CIRCLE):
			var an: Dictionary = _p20z_fire_anchor[id]
			SkillFx.p20y_draw(self, grp, float(an.get("x", 0.0)), float(an.get("z", 0.0)), Net.server_now() + SkillFx.P20X_LIFE_MS)
		else:
			pcast_at(e, func(): SkillFx.p20x_circle(e, grp))
		_p20z_fire_anchor.erase(id)
		audio.skill_fire(e, grp, SkillFx.group(grp))
	if flight > 0.0 and offs.is_empty():
		_dy_cast_start(id, key, flight)
	if is_same(_actions.get(id), act):
		_actions.erase(id)




static var BASE_ATK: = {}
var _swing_seen: = {}


func _wt(id: int) -> String:
	var e = ents.get(id)
	var w: = ""
	if e != null:
		w = e.weapon_type
	if w == "":
		w = SkillFx.weapon_type_of_item(str(weapon_of.get(id, "")))
	return w if w != "" else "unarmed"


func _on_auto_windup(d: Dictionary) -> void :
	var id: = int(d.get("id", -1))
	var tid: = int(d.get("targetId", -1))
	if ctl_on:
		_ctl_if(id, tid, "windup", "src %d dst %d castMs %s" % [id, tid, str(d.get("castMs"))])
	var rel: = _num(d.get("castMs"), -1.0)
	_swing_seen[id] = _now()
	if ents.has(id) and id != self_id:
		ents[id].p21_action_start()
	var pk_late = _atk_pick.get(id)
	if id != self_id and pk_late is Array and (pk_late as Array).size() > 2 and _now() - float(pk_late[2]) < 400.0\
	and float(_p21_hit_started.get(id, 0.0)) >= float(pk_late[2]):
		_swing_seen.erase(id)
		return
	if id == self_id:
		p28_hook("")


		_drop_self_prediction()
		_self_swing_until = _now() + maxf(0.0, rel)
		p47_swing_lock(d)
		p53_rel = _now() + maxf(0.0, rel)
		if d.get("releaseAt") != null:
			p53_rel = _now() + maxf(0.0, float(d.releaseAt) - Net.server_now())
		p53_multi_hit(maxf(0.0, rel))
		p53_test_swing()
		_p21_last_windup = _now()
		if _p21_pred_take(tid):
			p42_ranged_release(tid, rel)
			return
	_auto_swing(id, tid, rel, false, false)


func _auto_swing(src: int, tid: int, release_ms: float, melee: bool, crit: bool) -> void :
	if ctl_on:
		_ctl_if(src, tid, "swing", "src %d dst %d melee %s rel %d" % [src, tid, str(melee), int(release_ms)])
	var e = ents.get(src)
	if e == null:
		return
	e.set_face(ents.get(tid), 2000.0)
	_play_attack_on(e, tid)
	audio.swing(e, _wt(src), crit)
	if not melee and ents.has(tid):
		SkillFx.auto_swing(e, ents[tid], _wt(src), crit, release_ms)


func _xmt(d: Dictionary, shown: bool) -> float:
	if str(d.get("kind", "")) != "auto" or bool(d.get("followup", false)):
		return 0.0
	var src: = int(d.get("src", -1))
	return SkillFx.auto_flight_ms(ents.get(src), ents.get(int(d.get("dst", -1))), _wt(src), shown)


func _kmt(d: Dictionary) -> Array:
	var src: = int(d.get("src", -1))
	if str(d.get("kind", "")) != "auto" or d.get("aid") != null or not ents.has(src) or ents[src].kind != "player":
		return []
	var wt: = _wt(src)
	if SkillFx.AUTO_SWING.has(wt):
		return []
	if BASE_ATK.is_empty():
		BASE_ATK = JSON.parse_string(FileAccess.get_file_as_string("res://data/base_attacks.json"))
	var ba = BASE_ATK.get(wt)
	var offs = ba.get("hitOffsetsMs") if ba is Dictionary else null


	var pk = _atk_pick.get(src)
	if ba is Dictionary and ba.get("contacts") is Dictionary and pk is Array:
		var m: = p_re_atk0().search(str(pk[0]))
		var chr = ents[src].get("chr")
		var lists: Array = ba.contacts.get("w" if chr != null and bool(chr.female) else "m", [])
		if m != null and int(m.get_string(1)) - 1 < lists.size():
			var out: Array = []
			for c in lists[int(m.get_string(1)) - 1]:
				out.append(float(c) + float(pk[1]))
			return out
	return offs if offs is Array else []


func _on_combat_event(d: Dictionary) -> void :
	var src: = int(d.get("src", -1))
	var dst: = int(d.get("dst", -1))
	if ents.has(dst) and str(ents[dst].get("model_key")).begins_with("COS_T_"):
		print("JOBSRO transport hit t=%d id %d src %d skill %s aid %s hit %s fu %s sec %s kind %s dmg %s imb %s dstHp %s lethal %s ehp %s" % [Time.get_ticks_msec(), dst, src, str(d.get("skillId")), str(d.get("aid")), str(d.get("hitIndex")), str(d.get("followup")), str(d.get("secondary")), str(d.get("kind")), str(d.get("dmg")), str(d.get("imbueDmg")), str(d.get("dstHp")), str(d.get("lethal")), str(_p_ehp_last.get(dst))])
	p_tlethal_note(dst, d)
	_pend_hits[dst] = int(_pend_hits.get(dst, 0)) + 1
	var kind: = str(d.get("kind", ""))
	var followup: = bool(d.get("followup", false))
	var aid = d.get("aid")
	var downed = d.get("ko") if d.get("ko") != null else d.get("kb")
	if src == self_id or dst == self_id:
		if _now() - p90_combat_at > 10000.0:
			p90_mem("combat")
		p90_combat_at = _now()
	p74_knock(d)
	if (d.get("dstHp") != null and float(d.dstHp) <= 0.0) or bool(d.get("lethal", false)):
		p92_target_dead(dst)
	if dst == self_id and _num(downed, 0.0) > 0.0:
		_self_down_until = _now() + _num(downed, 0.0)
	p24k_note(d)
	if bool(d.get("secondary", false)):
		var k2: = _auto_key(src) if aid == null else _key(src, aid)
		if d.get("hitIndex") == null:
			_dy_gate(k2, func(): _apply_combat(d, true))
		else:
			_dy_gate_hit(k2, int(d.hitIndex), func(): _apply_combat(d, true))
		return
	var seen = null
	if kind == "auto" and not followup and _swing_seen.has(src):
		seen = _swing_seen[src]
		_swing_seen.erase(src)
	var shown: bool = seen != null and _now() - float(seen) < 10000.0
	var hold: = _xmt(d, shown)
	var offs: = _kmt(d)
	if not offs.is_empty():

		if not followup:




			var pk0 = _atk_pick.get(src)
			var keep: bool = shown and pk0 is Array and (pk0 as Array).size() > 2 and _now() - float(pk0[2]) < 3000.0
			if not keep:
				var p_sw: = Time.get_ticks_usec()
				_auto_swing(src, dst, -1.0, true, bool(d.get("crit", false)))
				p_sect("cev_swing", p_sw)
				_p21_hit_started[src] = _now()
			offs = _kmt(d)
			if keep:
				var ago: = _now() - float(pk0[2])
				var sh: Array = []
				for o in offs:
					sh.append(maxf(0.0, float(o) - ago))
				offs = sh
			offs = _offs_at_server_hit(d, offs)
			_dy_hit_schedule(src, _auto_key(src), float(offs[0]), offs)
		var hi: = int(d.hitIndex) if d.get("hitIndex") != null else (1 if followup else 0)
		_dy_gate_hit(_auto_key(src), hi, func(): _apply_combat(d, true))
		return
	if hold > 0.0:

		if not shown:
			_auto_swing(src, dst, -1.0, false, bool(d.get("crit", false)))
		var hl: = _hit_in(d)
		if hl > -100000000.0:
			hold = maxf(hold, hl + SkillFx.auto_flight_ms(ents.get(src), ents.get(dst), _wt(src), true))
		_dy_cast_start(src, _auto_key(src), hold)
		_dy_gate(_auto_key(src), func(): _apply_combat(d, true))
		return
	var o: = kind == "auto" and aid != null
	if o and d.get("hitIndex") != null:

		_dy_gate_hit(_key(src, aid), int(d.hitIndex), func(): _apply_combat(d, true))
		return
	if kind == "skill":
		if p24m_spread(d, _key(src, aid), func(): _apply_combat(d, o)):
			return
		_dy_gate_hit(_key(src, aid), int(d.hitIndex) if d.get("hitIndex") != null else 0, func(): _apply_combat(d, o))
	else:
		_dy_gate(_key(src, aid) if o else "", func(): _apply_combat(d, o))


func _apply_combat(d: Dictionary, swing_shown: bool) -> void :
	var p_at: = Time.get_ticks_usec()
	_apply_combat_real(d, swing_shown)
	p_sect("cev_apply", p_at)


func _apply_combat_real(d: Dictionary, swing_shown: bool) -> void :
	var src: = int(d.get("src", -1))
	var dst: = int(d.get("dst", -1))
	_release_pending_hit(dst)
	if ctl_on:
		_ctl_if(src, dst, "apply", "src %d dst %d dmg %s dstHp %s" % [src, dst, str(d.get("dmg")), str(d.get("dstHp"))])
	var kind: = str(d.get("kind", ""))
	var followup: = bool(d.get("followup", false))
	var secondary: = bool(d.get("secondary", false))
	var e = ents.get(dst)
	if d.has("dstHp") and not (dst == self_id and p212_stale_self_hp(d)):
		if dst == self_id:
			hp = float(d.dstHp)
		if e != null and not _p_ehp_last.has(dst):
			e.set_hp(float(d.dstHp), e.max_hp)
		elif e != null:
			e.set_hp(float(_p_ehp_last[dst]), e.max_hp)
	var s = ents.get(src)
	if e != null and bool(e.get_meta(&"trade_ridden", false)):
		e = p_fx_tgt(dst)
	if kind != "heal" and kind != "dot" and src != dst and not followup and not secondary and s != null:
		s.set_face(e, 2000.0)
	if e == null:
		return
	if bool(d.get("noEffect", false)):
		return
	if secondary or kind == "heal":
		_hit_fx(e, d)
		if secondary and kind == "skill" and not bool(d.get("miss", false)):
			_p20x_secondary_hit(e, s, d, src)
		elif secondary and kind == "auto" and str(d.get("imbueGroup", "")) != "" and d.get("imbueGroup") != null:
			var ig2: = str(d.imbueGroup)
			SkillFx.skill_hit(e, ig2, false, 0, s)
			audio.imbue_hit(s, e, ig2)
		p21w_lethal_hit(d)
		return
	if kind == "dot":
		_hit_fx(e, d)
		return
	if kind == "auto" and not followup and not swing_shown and s != null and s.anim:
		s.anim.play_attack()
	var no_swing: bool = kind == "auto" and not followup and not swing_shown and s != null
	if no_swing:
		audio.swing(s, _wt(src), bool(d.get("crit", false)))
	if bool(d.get("miss", false)):
		p_pred_note(d, src, dst, "miss")
		_hit_fx(e, d)
		audio.avoid_voice(e)
		return
	var crit: = bool(d.get("crit", false))
	var sid: = str(d.get("skillId", ""))
	var blocked: = bool(d.get("blocked", false))
	if kind == "auto":
		var wt: = _wt(src)
		if not blocked and sid == "" and s != null and s.kind == "player":
			SkillFx.auto_hit(e, wt, crit, s)
		var ig: = str(d.get("imbueGroup", "")) if d.get("imbueGroup") != null else ""
		if blocked or ig == "":
			audio.auto_impact(s, e, wt, crit, blocked, 130.0 if no_swing else 0.0)
		else:
			audio.imbue_hit(s, e, ig)
	if blocked:
		_hit_fx(e, d)
		if e.anim:
			e.anim.play_block()
		return
	_hit_fx(e, d)
	SkillFx.blood(e, e.anim != null and e.anim.down)
	if _num(d.get("dmg"), 0.0) > 0.0:
		audio.damage_voice(e, crit)
	if ui_root != null and ui_root.berserk != null:
		ui_root.berserk.on_combat(d)
	var ko: = _num(d.get("ko"), 0.0)
	if ko > 0.0 and e.anim:
		e.anim.knockdown(ko)
	if kind == "skill" and sid != "":
		if SkillFx.log_timing:
			print("JOBSRO skill hit shown t=%d %s idx %s dst %d" % [_now(), sid, str(d.get("hitIndex")), dst])

		var pk: = "%d|%d|%s|%d" % [src, dst, SkillFx.group_of_skill(sid), int(d.hitIndex) if d.get("hitIndex") != null else 0]
		if _now() > float(_pred_hits.get(pk, 0.0)):
			SkillFx.skill_hit(e, sid, crit, int(d.hitIndex) if d.get("hitIndex") != null else 0, s)
			audio.skill_hit(e, SkillFx.group_of_skill(sid), s)
		else:
			_pred_hits.erase(pk)
			if crit:
				if p_pred_fired.has(pk):
					if SkillFx.group(SkillFx.group_of_skill(sid)).get("hitEffectCritical") != null:
						SkillFx.skill_hit(e, sid, true, int(d.hitIndex) if d.get("hitIndex") != null else 0, s)
				else:
					p_pred_flag[pk] = "crit"
			p_pred_fired.erase(pk)
	if kind == "auto" and sid.begins_with("msk_"):
		SkillFx.monster_hit(e, sid, crit, s)

	var kb: = _num(d.get("kb"), 0.0) > 0.0
	if ko <= 0.0 and e.anim and not p21w_is_lethal(d):
		e.anim.play_hit((crit and not _p21_runs(e)) or kb)
	var knock = d.get("knock")
	if knock is Dictionary:
		p24k_apply(e, d, knock)
	elif kb and ko <= 0.0 and not p70_no_push(sid):
		e.kick(s)
	p21w_lethal_hit(d)



func _apply_death(id: int) -> void :
	if ctl_on:
		_ctl_if(id, -1, "death", "id %d" % id)
	if id == self_id:
		var evd = load("res://scripts/event_ctf.gd").instance
		if evd != null and evd.in_event_zone() and ui_root != null and ui_root.macro != null and ui_root.macro.e != null:
			ui_root.macro.stop()
	_action_finalize(id, "death")
	_dy_release_entity(id)
	var e = ents.get(id)
	if e != null and bool(e.dead) and id != self_id:
		e.set_hp(0.0, e.max_hp)
		p_dup_note("death_again")
	elif e != null:
		e.set_hp(0.0, e.max_hp)
		e.set_dead(true)
		audio.death(e)
	if id == self_id:
		_self_cast_until = 0.0
		_self_down_until = 0.0
		_self_swing_until = 0.0
		p53_rel = 0.0
		_drop_self_prediction()
		hp = 0.0
		_status("you died")
	if id == target_id:
		auto_attack = false





		if id == self_id or not ents.has(id) or not (str(ents[id].kind) in ["monster", "player"]):
			target_id = -1
		elif str(ents[id].kind) == "monster":
			target_id = -1
			_web_target(-1)



func _hitstorm(secs: float, mode: = "all") -> void :
	var mobs: Array = []
	for id in ents:
		if ents[id].kind == "monster" and not ents[id].dead:
			mobs.append(ents[id])
	mobs.sort_custom( func(x, y): return Vector2(x.bx - self_ent.bx, x.bz - self_ent.bz).length() < Vector2(y.bx - self_ent.bx, y.bz - self_ent.bz).length())
	mobs = mobs.slice(0, 20)
	print("JOBSRO hitstorm %d mobs %.0f s %s" % [mobs.size(), secs, mode])
	var n: = 0
	var t_end: = _now() + secs * 1000.0
	while _now() < t_end and not mobs.is_empty():
		for k in 5:
			var m = mobs[n % mobs.size()]
			n += 1
			if not is_instance_valid(m):
				continue
			if m.anim:
				m.anim.play_attack()
			audio.swing(m, "")
			audio.auto_impact(m, self_ent, "", false, false, 0.0)
			audio.damage_voice(self_ent, false)
			if mode == "all" or mode == "hand":
				SkillFx.hit(self_ent, SkillFx.HE + "hit_3_hand.json", SkillFx.HIT_MS, SkillFx.face_dir(m, self_ent))
			if mode == "all" or mode == "blood":
				SkillFx.blood(self_ent)
			self_ent.anim.play_hit(false)
		await get_tree().create_timer(0.25).timeout
	print("JOBSRO hitstorm done %d hits" % n)

func _fxtest(grp: String, min_d: = 0.0) -> void :
	seed(grp.hash())
	var tgt = null
	var bd: = INF
	for id in ents:
		var e2 = ents[id]
		if e2.kind == "monster" and not e2.dead:
			var dd: = Vector2(e2.bx - self_ent.bx, e2.bz - self_ent.bz).length()
			if dd < bd and dd >= min_d:
				bd = dd
				tgt = e2
	var g: = SkillFx.group(grp)
	print("JOBSRO fxtest %s target %s at %.1f u rows %d" % [grp, str(tgt.id) if tgt else "-", bd, (g.get("effects", []) as Array).size()])
	if tgt != null:
		self_ent.set_face(tgt, 4000.0)

		var dv: Vector3 = tgt.global_position - self_ent.global_position
		cam.yaw = atan2( - dv.x, - dv.z) + 1.1
		cam.pitch = 0.45
		cam.dist = clampf(dv.length() * 1.4 + 10.0, 14.0, 34.0)
	var tok: = 900000 + randi() % 1000
	var p271_t0: = Time.get_ticks_usec()
	if self_ent.anim:
		self_ent.anim.skill_windup(tok, grp, _now())
	var p271_t1: = Time.get_ticks_usec()
	var st: = SkillFx.windup(self_ent, grp, tgt)
	var p271_t2: = Time.get_ticks_usec()
	audio.skill_windup(self_ent, grp, g)
	if FxPlayer.p271_log != null:
		print("JOBSRO HITCHPARTS %s anim %.1f fx %.1f audio %.1f ms" % [grp, (p271_t1 - p271_t0) / 1000.0, (p271_t2 - p271_t1) / 1000.0, (Time.get_ticks_usec() - p271_t2) / 1000.0])
	await get_tree().create_timer(float(g.get("castMs", 0)) / 1000.0).timeout
	if self_ent.anim:
		self_ent.anim.skill_finisher(tok, grp)
	SkillFx.fire(self_ent, grp, tgt, st)
	audio.skill_fire(self_ent, grp, g)
	var plan = SkillFx.impact_plan(self_ent, grp, tgt)
	print("JOBSRO fxtest impacts %s" % str(plan))
	if not (plan is Array):
		return
	for i in plan.size():
		var at: = float(plan[i])
		get_tree().create_timer(at / 1000.0).timeout.connect( func():
			if tgt != null and is_instance_valid(tgt):
				SkillFx.skill_hit(tgt, grp, false, i, self_ent)
				audio.skill_hit(tgt, grp, self_ent)
				if tgt.anim:
					tgt.anim.play_hit())

func _shots(prefix: String, times: Array) -> void :
	var t0: = _now()
	for t in times:
		var wait: = float(t) - (_now() - t0)
		if wait > 0.0:
			await get_tree().create_timer(wait / 1000.0).timeout
		await RenderingServer.frame_post_draw
		var img: = get_viewport().get_texture().get_image()
		var path: = ProjectSettings.globalize_path("user://%s_%s.png" % [prefix, str(t)])
		WorkerThreadPool.add_task( func(): img.save_png(path))



static var MOB_CONTACTS: = {}
func _mob_contacts(msk: String, mob):
	if MOB_CONTACTS.is_empty():
		MOB_CONTACTS = JSON.parse_string(FileAccess.get_file_as_string("res://data/mob_contacts.json"))
	var m = MOB_CONTACTS.msk.get(msk)
	if m is Dictionary and (m.c as Array).size() > 0:
		return m
	return null


func _hit_fx(e: Node3D, d: Dictionary) -> void :
	var l: Label3D = p_dn().take()
	var dmg: = int(_num(d.get("dmg"), 0.0) + _num(d.get("imbueDmg"), 0.0))
	var miss: = bool(d.get("miss", false))
	var blocked: = bool(d.get("blocked", false))
	var mine: = _dmg_mine(d)
	if dmg <= 0 and not miss and not blocked and str(d.get("kind", "")) != "heal":
		dmg = _dmg_from_hp(e, d, mine)
		if dmg <= 0:
			p_dn().give_back(l)
			return
	if str(d.get("kind", "")) == "heal" and (dmg <= 0 or p24d_buff_pulse(d)):
		p_dn().give_back(l)
		return
	l.text = "MISS" if miss else ("BLOCK" if blocked else str(dmg))



	if str(d.get("kind", "")) == "heal":
		l.modulate = Color(1, 0.9, 0.2) if bool(d.get("crit", false)) else Color(1, 1, 1)
	elif int(d.get("dst", -1)) == self_id:
		l.modulate = Color("#FF3D3D") if bool(d.get("crit", false)) and not miss and not blocked else Color("#FF3A3A")
	else:
		l.modulate = Color("#FFFFFF")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0014
	l.font_size = 21
	l.outline_size = 6
	l.no_depth_test = true
	l.render_priority = 127
	l.outline_render_priority = 126
	var p25c_word = p25c_crit_style(l, d, miss, blocked)
	var p68_word = p68_ignore_word(l, d, miss, blocked, p25c_word != null)
	var base_y: float = p23y_num_y(e)
	p_dn().start(l, e, base_y)



var _tap_start: = {}
func _input(ev: InputEvent) -> void :
	if ev is InputEventScreenTouch and not ev.pressed and OS.get_name() == "Android":
		_p19e_retap(ev.position)
	if ev is InputEventScreenTouch and ev.pressed:
		if UiRoot.instance != null and UiRoot.instance.captures(ev.position):
			_tap_start.erase(ev.index)
			return
		_tap_start[ev.index] = [ev.position, Time.get_ticks_msec()]

func _unhandled_input(ev: InputEvent) -> void :
	if ev is InputEventScreenTouch and not ev.pressed and not ev.canceled:

		var gate: UiRoot = UiRoot.instance
		var p_blk: bool = hud != null and hud.has_method("p_tap_blocked") and hud.p_tap_blocked(ev.index)
		if p_blk or (gate != null and (gate.owns(ev.index) or (gate.window_open() and not pcx_on()) or not _tap_start.has(ev.index))):
			_tap_start.erase(ev.index)
			return
		if not p35_on_joystick(ev.position):
			p23c_tap_pick(ev.index, ev.position)

func _tap_pick(idx: int, pos: Vector2) -> void :
	var st = _tap_start.get(idx)
	var dps: = OrbitCam.dp_scale() / 3.0
	if st == null or (st[0] as Vector2).distance_to(pos) > 20 * dps or Time.get_ticks_msec() - st[1] > 350:
		return

	var best: = -1
	var bd: = 70.0 * dps
	for id in ents:
		var e: Node3D = ents[id]
		if id == self_id or (e.dead and e.kind != "ground_item"):
			continue
		var wp: Vector3 = e.global_position + Vector3(0, e.height * 0.5, 0)
		if cam.is_position_behind(wp):
			continue
		var dd: = cam.unproject_position(wp).distance_to(pos)
		if dd < bd:
			bd = dd
			best = id



	var rb: = _npc_ray_pick(pos)
	if rb >= 0 and (best < 0 or str(ents[best].kind) == "npc"):
		best = rb
	if best >= 0:
		var e: Node3D = ents[best]
		match e.kind:
			"monster":

				_select(best)
			"ground_item":
				if ui_root != null and ui_root.stall_block():
					return
				if p_trade_goods_pick(best):
					return
				Net.send("loot.pickup", {"id": best})
				_status("pick up %s" % e.ename)
			"npc":
				if str(e.npc_id).begins_with("tp_"):
					if ui_root != null and ui_root.stall_block():
						return
					_open_teleport(best)
				elif best == target_id and UiRoot.instance != null and load("res://scripts/event_ctf.gd").is_sook_npc(str(e.npc_id), str(e.model_key)):
					var sid: = str(e.npc_id)
					_walk_then(best, 6.0, func(): UiRoot.instance.open_window("event", {"view": "sook", "npcId": sid, "entityId": best}))
				elif best == target_id and UiRoot.instance != null:

					var r: Dictionary = load("res://scripts/ui/shop_npc.gd").route(str(e.npc_id), str(e.model_key))
					if str(r.get("window", "")) != "":
						_walk_then(best, float(r.range), func(): UiRoot.instance.open_window(str(r.window), r.arg))
				else:
					target_id = best
			_:
				target_id = best
				auto_attack = false
				Net.send("target.set", {"id": best})
				_web_target(best)
		return

	if self_ent != null and not cam.is_position_behind(self_ent.global_position + Vector3(0, self_ent.height * 0.5, 0)) and cam.unproject_position(self_ent.global_position + Vector3(0, self_ent.height * 0.5, 0)).distance_to(pos) < 60.0:
		select_self()
		return


	if online and target_id >= 0:
		target_id = -1
		Net.send("target.clear", {})




func _npc_ray_pick(pos: Vector2) -> int:
	var ro: = cam.project_ray_origin(pos)
	var rd: = cam.project_ray_normal(pos)
	var best: = -1
	var bt: = INF
	for id in ents:
		var e: Node3D = ents[id]
		if e.kind != "npc" or Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length() > 60.0:
			continue
		var box: = AABB()
		var any: = false
		for mi in e.find_children("*", "MeshInstance3D", true, false):
			if not (mi as MeshInstance3D).is_visible_in_tree():
				continue
			var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			box = bb if not any else box.merge(bb)
			any = true
		if not any:
			continue
		var hit = box.intersects_ray(ro, rd)
		if hit != null:
			var t: = ro.distance_to(hit)
			if t < bt:
				bt = t
				best = id
	return best


static var TP: = {}
var _pending: = {}
var tp_box: VBoxContainer

func _walk_then(id: int, rng: float, cb: Callable) -> void :
	if ui_root != null and ui_root.stall_block():
		return
	var e: Node3D = ents[id]
	var d: = Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length()
	if d <= rng:
		cb.call()
		return
	var dir: = Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).normalized()
	var tgt: = Vector2(e.bx, e.bz) - dir * (rng * 0.6)
	tgt = p_thief_town_target(Vector2(self_ent.bx, self_ent.bz), tgt)
	self_target = tgt
	self_moving = true
	Net.send("move.click", mv_stamp("move.click", {"x": snappedf(tgt.x, 0.01), "z": snappedf(tgt.y, 0.01)}))
	_pending = {"id": id, "range": rng, "cb": cb, "t0": Time.get_ticks_msec()}

func _check_pending() -> void :
	if _pending.is_empty() or not ents.has(_pending.id):
		_pending = {}
		return
	if (hud != null and hud.joy_vec.length() > 0.1) or Net.p212_cast_ms > int(_pending.get("t0", 0)):
		_pending = {}
		return
	var e: Node3D = ents[_pending.id]
	if Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length() <= _pending.range or p_pending_stopped_near(e):
		var cb: Callable = _pending.cb
		_pending = {}
		cb.call()

func _tp_def(tid: String) -> Dictionary:
	if TP.is_empty():
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/teleporters.json"))
		for z in raw.get("zones", {}):
			for g in raw.zones[z]:
				TP[g.id] = g
	return TP.get(tid, {})

func _open_teleport(id: int) -> void :
	var e: Node3D = ents[id]
	var tid: String = str(e.npc_id).substr(3)
	var def: = _tp_def(tid)
	if tp_box:
		tp_box.queue_free()
	tp_box = VBoxContainer.new()
	tp_box.set_anchors_preset(Control.PRESET_CENTER)
	tp_box.position = Vector2(-220, -160)
	tp_box.custom_minimum_size = Vector2(440, 0)
	ui.add_child(tp_box)
	var title: = Label.new()
	title.text = e.ename
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	tp_box.add_child(title)
	for d in def.get("destinations", []):
		var b: = Button.new()
		var cost: = int(d.get("costGold", 0))
		b.text = "%s%s" % [d.get("label", d.id), ("   (%d gold)" % cost) if cost > 0 else ""]
		b.custom_minimum_size = Vector2(0, 72)
		b.add_theme_font_size_override("font_size", 24)
		var dest: String = d.id
		b.pressed.connect( func():
			tp_box.queue_free()
			if ents.has(id):
				var rng: = float(def.get("interactRangeU", 25.0)) * 0.8
				_walk_then(id, rng, func(): Net.send("teleport.use", {"teleporterId": tid, "destId": dest}))
			else:
				Net.send("teleport.use", {"teleporterId": tid, "destId": dest}))
		tp_box.add_child(b)
	var c: = Button.new()
	c.text = "Close"
	c.custom_minimum_size = Vector2(0, 60)
	c.pressed.connect( func(): tp_box.queue_free())
	tp_box.add_child(c)


func _ground_pick(pos: Vector2):
	var o: = cam.project_ray_origin(pos)
	var dir: = cam.project_ray_normal(pos)
	var prev: = 0.0
	var t: = 0.0
	while t < 200.0:
		var p: = o + dir * t
		var gy: float = nav.sample_y(p.x, - p.z) if nav else terrain.height_at(p.x, - p.z)
		if p.y <= gy:
			var lo: = prev
			var hi: = t
			for i in 12:
				var mid: = (lo + hi) * 0.5
				var q: = o + dir * mid
				var qy: float = nav.sample_y(q.x, - q.z) if nav else terrain.height_at(q.x, - q.z)
				if q.y <= qy:
					hi = mid
				else:
					lo = mid
			var r: = o + dir * hi
			return Vector2(r.x, - r.z)
		prev = t
		t += 1.0
	return null


func _select(id: int) -> void :
	id = p_rider_to_transport(id)
	target_id = id
	Net.send("target.set", {"id": id})
	_web_target(id)


func select_self() -> void :
	if self_id >= 0 and ents.has(self_id):
		auto_attack = false
		_select(self_id)



func _tap_attack(id: int) -> void :
	if ui_root != null and ui_root.stall_block():
		return
	id = p_rider_to_transport(id)
	if p_own_transport(id):
		auto_attack = false
		return
	var p_tg: = p_transport_attack_refusal(id)
	if p_tg != "":
		auto_attack = false
		if ui_root != null:
			ui_root.toast(p_tg)
		return
	if _now() < _self_down_until or not ents.has(id):
		return
	_pending = {}
	auto_attack = true
	_atk_t = 0.0
	_ctl("send", "combat.attack %d" % id)
	Net.send("combat.attack", {"id": id})
	if Net.p46_sent_now:
		_p21_predict_swing(id)
	if not _self_casting() and self_ent:
		self_ent.set_face(ents[id], 2500.0)
	_status("attack %s (%d)" % [ents[id].ename, id])

func _attack(id: int) -> void :
	id = p_rider_to_transport(id)
	if target_id != id:
		_select(id)
	_tap_attack(id)

func _nearest_monster() -> int:
	var best: = -1
	var bd: = 1000000000.0
	for id in ents:
		var e: Node3D = ents[id]
		if e.kind == "monster" and not e.dead:
			var dd: = Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length()
			if dd < bd:
				bd = dd
				best = id
	return best


func _on_attack_btn() -> void :
	_ctl("input", "atk tgt %d" % target_id)
	if not online or (ui_root != null and ui_root.stall_block()):
		return
	if p49_cc_locked():
		return
	if _p20q_mount_block():
		return
	var id: = target_id if ents.has(target_id) and not ents[target_id].dead else -1


	var evc = load("res://scripts/event_ctf.gd").instance
	var p212_hid: = p212_owner_of(id)
	var hostile: bool = id >= 0 and ((evc != null and evc.hostile_player(p212_hid)) or p22g_hostile(p212_hid))
	if id >= 0 and evc != null and evc.in_match and str(ents[id].kind) == "player":
		print("JOBSRO event pvp target %d %s hostile %s my_team %s its_team '%s' state %s" % [id, ents[id].ename, str(hostile), 
			evc.my_team(), evc.team_of_entity(id), str(evc.game.get("state"))])
	if id >= 0 and str(ents[id].kind) in ["player", "pet", "growth_pet"] and not hostile:
		id = -1
	if id < 0 and not pcx_on():
		id = _nearest_monster()
	if id >= 0:
		_attack(id)

func _on_skill_btn() -> void :
	_ctl("input", "skill %s tgt %d" % [known_skill, target_id])
	if not online or known_skill == "":
		_status("no known skill")
		return
	if float(hud.cooldowns.get(known_skill, 0.0)) > _now():
		return
	var id: = _live_target()
	if id >= 0:
		Net.send("skill.cast", {"groupId": known_skill, "targetId": id})
	else:
		Net.send("skill.cast", {"groupId": known_skill})


var hotbar: = {}
var bag: Array = []
var quick_ids: Array = [null, null, null, null]
static var SKILLG: = {}
static var ITEMIC: = {}
static var _icon_cache: = {}

func _icon(name: String) -> Texture2D:
	if name == "":
		return null
	if not _icon_cache.has(name):
		_icon_cache[name] = load("res://scripts/ui/hd_ui.gd").icon(name)
	return _icon_cache[name]

func _item_count(item_id: String) -> int:
	var n: = 0
	for st in bag:
		if st is Dictionary and str(st.get("itemId", "")) == item_id:
			n += int(st.get("qty", 1))
	return n

func _refresh_slots() -> void :
	if SKILLG.is_empty():
		SKILLG = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_groups.json"))
		ITEMIC = JSON.parse_string(FileAccess.get_file_as_string("res://data/item_icons.json"))
	hud.skills.clear()
	var pages: Array = hotbar.get("pages", []) if hotbar is Dictionary else []
	for pg in pages.size():
		var row: Array = pages[pg] if pages[pg] is Array else []
		for i in mini(8, row.size()):
			var e = row[i]
			if e is Dictionary:
				var icon: = ""
				match str(e.get("kind", "")):
					"skill": icon = str(SKILLG.get(str(e.get("groupId", "")), {}).get("icon", ""))
					"item": icon = p342_icon_key(str(e.get("itemDefId", "")))
					"action":
						var aid: = str(e.get("actionId", ""))
						icon = {"autoPotion": "act_autopotion", "petAttack": "act_pet_attack", "petFollow": "act_pet_follow"}.get(aid, "act_" + aid)
				hud.skills["%d:%d" % [pg, i + 1]] = {"icon": _icon(icon), "entry": e, "missing": p24v_missing(e) or p77_ap_off(e)}

	hud.quick.clear()
	for i in 4:
		if quick_ids[i] != null:
			hud.quick[i] = p280_quick_disc(i)
	hud.queue_redraw()

func _use_item(item_id: String) -> void :
	for i in bag.size():
		if bag[i] is Dictionary and str(bag[i].get("itemId", "")) == item_id:
			if str(load("res://scripts/ui/item_db.gd").def(item_id).get("type", "")) == "mount":
				Net.send("mount.use", {"bagSlot": i})
				return
			if item_id == "res_scroll" and load("res://scripts/macro.gd").p359_scroll_blocked() != "":
				if ui_root != null:
					ui_root.toast(load("res://scripts/macro.gd").P359_TEXT, 4.0)
				return

			var m = ui_root.macro if ui_root != null else null
			if m == null or m.potion_send(i) == "na":
				Net.send("inv.use", {"bagSlot": i})
			return




const LAND_GROUPS: = ["wizard_psychica_teleport_a", "wizard_psychica_teleport_b", "lightning_gyeonggong_b", "lightning_gyeonggong_d"]
func _cast_msg(gid: String, tid: int) -> Dictionary:
	var d: = {"groupId": gid}
	if gid in LAND_GROUPS and self_ent != null:
		var r: float = self_ent.rot_y if is_nan(self_ent.rot_draw) else self_ent.rot_draw
		d.gx = snappedf(self_ent.bx + sin(r) * 200.0, 0.01)
		d.gz = snappedf(self_ent.bz + cos(r) * 200.0, 0.01)
		return d
	tid = _p19r_revive_tid(gid, tid)
	tid = p74_ft_target(gid, tid)
	var evc = load("res://scripts/event_ctf.gd").instance
	if evc != null and evc.in_match:


		if tid >= 0 and ents.has(tid) and str(ents[tid].kind) == "player":
			print("JOBSRO event pvp cast %s -> %d %s hostile %s dead %s dist %.1f" % [gid, tid, ents[tid].ename, str(evc.hostile_player(tid)), 
				str(ents[tid].dead), Vector2(ents[tid].bx - self_ent.bx, ents[tid].bz - self_ent.bz).length()])
	tid = p47_ally_tid(gid, tid)
	if tid >= 0:
		d.targetId = tid
	return d

func _on_hud_slot(pg: int, row: int, idx: int) -> void :
	if not online:
		return
	if row == 1:
		if quick_ids[idx] != null:
			p24v_use_entry(p280_quick_entry(idx))
		elif ui_root != null:
			ui_root.p282_open_bag()
		return
	var s = hud.skills.get("%d:%d" % [pg, idx])
	if s == null:
		if ui_root != null and idx >= 1 and idx <= 8:
			ui_root.open_window("mastery")
		return
	var e: Dictionary = s.entry
	match str(e.get("kind", "")):
		"skill":
			if p355_world_wait():
				p355_held = [pg, row, idx]
				return
			if p49_cc_locked():
				return
			p356 = {}
			if _p20q_mount_block():
				return
			if float(hud.cooldowns.get(str(e.groupId), 0.0)) > _now() + 1500.0:
				return
			if p24o_action_locked(str(e.groupId)):
				return
			var p343_msg: = _cast_msg(str(e.groupId), _live_target())
			if p343_no_revive_target(str(e.groupId), p343_msg):
				return
			if p356_far(str(e.groupId), p343_msg):
				p356_start(str(e.groupId), p343_msg, pg, row, idx)
				return
			_ctl("send", "skill.cast %s" % str(e.groupId))
			Net.send("skill.cast", p343_msg)
		"item":
			p24v_use_entry(e)
		"action":
			var aid: = str(e.get("actionId", ""))
			if aid == "attack":
				_on_attack_btn()
			elif UiRoot.instance != null:
				var aw = UiRoot.instance.win("actions")
				if aw != null and aw.has_method("perform"):
					aw.perform(aid)

func _on_respawn_btn() -> void :
	Net.send("respawn.request", {})


var _tr: = {}

func _trace_start(who: String, secs: float) -> void :
	var id: = -1
	if who == "self":
		id = self_id
	elif who.is_valid_int():
		id = int(who)
	else:
		for k in ents:
			if ents[k].ename == who:
				id = k
	if not ents.has(id):
		print("JOBSRO trace: no entity ", who)
		return
	var e: Node3D = ents[id]
	_tr = {"id": id, "until": Time.get_ticks_msec() + secs * 1000.0, "pts": [], "s0": [e.st_samples, e.st_snaps, e.st_blends]}
	print("JOBSRO trace start ", id, " ", e.ename)



var _mt: = {}
func _mtrace_tick() -> void :
	if _mt.is_empty():
		return
	var e = ents.get(int(_mt.id))
	if e == null or Time.get_ticks_msec() >= float(_mt.until):
		var mdir: = P20I_EXT_CMD.get_base_dir() if OS.get_name() == "Android" else "user:/"
		var f: = FileAccess.open("%s/mtrace_%d.csv" % [mdir, int(_mt.id)], FileAccess.WRITE)
		f.store_string("""
""".join(_mt.rows))
		print("JOBSRO mtrace done %d rows" % _mt.rows.size())
		_mt = {}
		return
	var clip: = ""
	var ap = e.chr.anim if e.get("chr") != null and e.chr != null else e.get("mob_anim")
	if ap != null:
		clip = str(ap.current_animation)

	_mt.rows.append("%d,%.3f,%.3f,%.3f,%s,%d,%.1f,%.1f,%.1f" % [Time.get_ticks_msec(), e.bx, e.bz, float(e.rot_draw) if not is_nan(e.rot_draw) else -99.0, clip, 1 if e.get("_moving") else 0, 
		e._p18s_render_time(), e.p43_delay(), Net.server_now()])

func _trace_tick() -> void :
	_mtrace_tick()
	if _tr.is_empty():
		return
	var e: Node3D = ents.get(_tr.id)
	if e == null:
		_tr = {}
		return
	_tr.pts.append(Vector3(Time.get_ticks_usec() / 1000.0, e.bx, e.bz))
	if Time.get_ticks_msec() < _tr.until:
		return

	var pts: Array = _tr.pts
	var steps: = []
	var jumps: = 0
	var maxj: = 0.0
	var moving_frames: = 0
	var spd_err: = []
	for i in range(1, pts.size()):
		var d: = Vector2(pts[i].y - pts[i - 1].y, pts[i].z - pts[i - 1].z).length()
		var dtm: float = (pts[i].x - pts[i - 1].x) / 1000.0
		maxj = maxf(maxj, d)
		if d > 1.0:
			jumps += 1
		if d > 0.0001 and dtm > 0.0:
			moving_frames += 1
			spd_err.append(absf(d / dtm - e.speed))
	spd_err.sort()
	var f: = FileAccess.open("user://trace_%d.csv" % _tr.id, FileAccess.WRITE)
	for p in pts:
		f.store_line("%.1f,%.3f,%.3f" % [p.x, p.y, p.z])
	print("JOBSRO trace done ", JSON.stringify({"id": _tr.id, "name": e.ename, "frames": pts.size(), 
		"movingFrames": moving_frames, "maxFrameStepU": snappedf(maxj, 0.001), "stepsOver1u": jumps, 
		"speedErrP50": snappedf(spd_err[spd_err.size() / 2], 0.01) if spd_err.size() > 0 else 0.0, 
		"speedErrP95": snappedf(spd_err[int(spd_err.size() * 0.95)], 0.01) if spd_err.size() > 0 else 0.0, 
		"samples": e.st_samples - _tr.s0[0], "snaps": e.st_snaps - _tr.s0[1], "blends": e.st_blends - _tr.s0[2], 
		"end": [snappedf(e.bx, 0.01), snappedf(e.bz, 0.01)]}))
	_tr = {}

var _at: = {}
func _animtrace_tick() -> void :
	if _at.is_empty():
		return
	var e: Node3D = ents.get(_at.id)
	if e and e.anim and e.anim.ap:
		var c: = String(e.anim.ap.current_animation)
		if c != _at.last:
			_at.last = c
			_at.log.append([Time.get_ticks_msec() - int(_at.t0), c])
	if Time.get_ticks_msec() >= float(_at.until):
		var f: = FileAccess.open("user://animtrace.json", FileAccess.WRITE)
		f.store_string(JSON.stringify({"t0": Time.get_unix_time_from_system(), "log": _at.log}))
		print("JOBSRO animtrace done ", _at.log.size())
		_at = {}


func _process(dt: float) -> void :
	var _t0: = Time.get_ticks_usec()
	_main_process(dt)
	var p_t1: = Time.get_ticks_usec()
	Bench.padd("main_proc", p_t1 - _t0)
	p23e_atk_tick(dt)
	p32_cull(dt)
	var p_t2: = Time.get_ticks_usec()
	Bench.padd("main_cull", p_t2 - p_t1)
	p398_tick()
	Bench.padd("main_p398", Time.get_ticks_usec() - p_t2)
	p134_drain()
	p36_ring_ensure()
	p48_bar_ensure()
	p42_tick()
	p46_spam_tick()
	_p23n_tick()
	_p23q_tick()
	Bench.padd("main", Time.get_ticks_usec() - _t0)

func _labtrace_tick() -> void :
	if _labtr.is_empty() or self_ent == null:
		return
	var ly: float = self_ent.label_y()
	var r0: = self_ent.global_position
	if not cam.is_position_behind(r0):
		var d: = cam.unproject_position(r0).distance_to(cam.unproject_position(r0 + Vector3(0, ly, 0)))
		_labtr.px = [minf(_labtr.px[0], d), maxf(_labtr.px[1], d)]
	_labtr.ly = [minf(_labtr.ly[0], ly), maxf(_labtr.ly[1], ly)]
	_labtr.n += 1
	if Time.get_ticks_msec() >= int(_labtr.until):
		print("JOBSRO labtrace frames %d label_y %.3f..%.3f root->label px %.1f..%.1f (%s)" % [_labtr.n, _labtr.ly[0], _labtr.ly[1], 
			_labtr.px[0], _labtr.px[1], self_ent.anim.cur if self_ent.anim else "-"])
		_labtr = {}

func _main_process(dt: float) -> void :
	_labtrace_tick()
	_animtrace_tick()
	_trace_tick()
	_cmd_t += dt
	if _cmd_t > 1.0:
		_cmd_t = 0.0
		_poll_cmd()
	_zone_tick()
	_tour_tick(dt)
	if self_ent == null:
		return
	_joystick(dt)
	_check_pending()
	p_ridden_sync()
	_update_loading()
	if self_ent.p24k_active():
		self_moving = false
		_self_blend = Vector3.ZERO
		self_ent.p24k_step()
		if not self_ent.p24k_active():
			self_target = Vector2(self_ent.bx, self_ent.bz)

	if self_moving and p_ttown_active():
		self_target = p_thief_town_target(Vector2(self_ent.bx, self_ent.bz), self_target)
	if self_moving:

		var to: = self_target - Vector2(self_ent.bx, self_ent.bz)
		var step: = self_speed * dt
		if to.length() > 0.0001:
			self_ent.rot_y = atan2(to.x, to.y)
		if nav:
			var y0: float = self_ent.by if not is_nan(self_ent.by) else nav.sample_y(self_ent.bx, self_ent.bz)
			nav.move_circle_xz(self_ent.bx, self_ent.bz, self_target.x, self_target.y, step, y0)
			p221_grace_door(self_ent.bx, self_ent.bz)
			p410_door_in(self_ent.bx, self_ent.bz)
			p412_door_in(self_ent.bx, self_ent.bz)
			p_ab_door_in(self_ent.bx, self_ent.bz)
			var moved: = Vector2(nav.out_x - self_ent.bx, nav.out_z - self_ent.bz).length()
			self_ent.bx = nav.out_x
			self_ent.bz = nav.out_z


			self_ent.by = nav.out_y
			self_ent.p24i_mark()
			if to.length() <= step or (nav.out_blocked and moved < 0.001):
				self_moving = false
		else:
			var p: = Vector2(self_ent.bx, self_ent.bz)
			if to.length() <= step:
				p = self_target
				self_moving = false
			else:
				p += to.normalized() * step
			self_ent.bx = p.x
			self_ent.bz = p.y
	mv_corr_step(dt)

	if _self_blend.z > 0.0:
		if self_moving:
			_self_blend = Vector3.ZERO
		else:
			var f: = minf(1.0, dt * 1000.0 / _self_blend.z)
			self_ent.bx += _self_blend.x * f
			self_ent.bz += _self_blend.y * f
			_self_blend = Vector3(_self_blend.x * (1.0 - f), _self_blend.y * (1.0 - f), _self_blend.z - dt * 1000.0)

	if self_ent.face_ent != null:
		self_ent.apply_face(self_moving)
	self_ent.ease_rot(dt * 1000.0)
	self_ent._apply_transform()
	if self_ent.anim:
		self_ent.anim.turning = self_ent.turn_state(self_moving)
		self_ent.anim.update(self_moving, self_speed, p6_self_pace(dt) if self_moving and not self_ent.anim.riding else 1.0)
		if self_ent.anim.riding and self_ent.anim.mnt != null:
			self_ent.anim.mnt.speed_scale = self_ent.p21e_mount_pace() if self_moving else 1.0
		self_ent.anim.tick_timers()
	if P_MOVE_METRICS.on:
		P_MOVE_METRICS.self_frame(Net, self_ent.p43_delay(), dt, self_ent.bx, self_ent.bz, self_ent.rot_y, self_moving, self_speed, 
			self_ent.p21c_pace_of(self_speed), self_ent._p21c_base if self_ent._p21c_base > 0.0 else 7.0, 
			self_ent.anim != null and self_ent.anim.riding, _joy_last_heading if _joy_was_active else NAN, self_ent)
	_dy_tick()
	_p21_pred_tick()
	_p21d_tick()
	_run_gates()
	_actions_tick()
	if _p91b_kick and world_active and self_ent.anim:
		_p91b_kick = false
		self_ent.anim.p91b_prewarm(p91b_known_groups())
	if not _preload_skills.is_empty() and self_ent.anim:
		p_preload_step()
	elif not p_pre_hold.is_empty():
		p_pre_hold.clear()
	_focus(self_ent.bx, self_ent.bz)


	_update_hud()
	hud.set_vitals(hp, max_hp, mp, max_mp)
	vitals_lbl.text = "HP %d/%d  MP %d/%d  |  %s  ents %d  rtt %d ms  pos %.1f, %.1f" % [hp, max_hp, mp, max_mp, 
		("LIVE ch%d" % Net.channel) if online else "OFFLINE", ents.size(), Net.rtt_ms, self_ent.bx, self_ent.bz]



var _joy_script: = {}
var _touchlog: Node = null
const STOP_BLEND_U: = 3.0
const STOP_BLEND_MS: = 150.0
var _self_blend: = Vector3.ZERO
var _self_snaps: = 0

func _joystick(dt: float) -> void :
	var v: Vector2 = hud.joy_vec
	if not _joy_script.is_empty():
		if Time.get_ticks_msec() < _joy_script.until:
			var r: = deg_to_rad(float(_joy_script.deg))
			v = Vector2(sin(r), - cos(r)) * float(_joy_script.mag)
		else:
			_joy_script = {}
			print("JOBSRO joy done self_snaps=%d pos %.2f,%.2f" % [_self_snaps, self_ent.bx, self_ent.bz])
	if v.length() > 0.15 and ui_root != null and ui_root.stall_block():
		v = Vector2.ZERO
	if v.length() > 0.15 and p_tlock():
		v = Vector2.ZERO
	if v.length() > 0.15 and p_trade_leash_block(p_joy_leash_target(v)):
		v = Vector2.ZERO
	if self_ent != null and self_ent.dead:
		v = Vector2.ZERO
	if v.length() > 0.15 and _p20v_rooted():
		v = Vector2.ZERO
	if v.length() > 0.15 and p28_joy_locked() and not p214_unstick():
		p53_note(true)
		return
	p214_lock_since = -1.0
	var active: = v.length() > 0.15
	if not active:
		p214_feet_since = -1.0
	var now: = Time.get_ticks_msec()
	if active:
		p53_note(false)
		auto_attack = false
		p407_joy_cancel()
		var gb: Array = cam.ground_basis()
		var gdir: Vector3 = gb[0] * - v.y + gb[1] * v.x
		var dir: = Vector2(gdir.x, - gdir.z).normalized()
		var mag: = minf(1.0, v.length())
		var heading: = atan2(dir.x, dir.y)
		_joy_send_t += dt
		var turned: = absf(wrapf(heading - _joy_last_heading, - PI, PI)) > 0.12
		if _joy_send_t >= 0.08 or (turned and now - _joy_last_send_ms >= 50):
			_joy_send_t = 0.0
			_joy_last_send_ms = now
			_joy_last_heading = heading
			var tgt: = Vector2(self_ent.bx, self_ent.bz) + dir * (5.0 + mag * 16.0)
			var p213_ev = load("res://scripts/event_ctf.gd").instance
			if p213_ev != null and p213_ev.get("arena") != null and p213_ev.arena.has_method("p213_gate_clamp"):
				tgt = p213_ev.arena.p213_gate_clamp(Vector2(self_ent.bx, self_ent.bz), tgt)
			tgt = p221_grace_target(Vector2(self_ent.bx, self_ent.bz), tgt)
			tgt = p410_door_target(Vector2(self_ent.bx, self_ent.bz), tgt)
			tgt = p412_door_target(Vector2(self_ent.bx, self_ent.bz), tgt)
			tgt = p_ab_door_target(Vector2(self_ent.bx, self_ent.bz), tgt)
			tgt = p_thief_town_target(Vector2(self_ent.bx, self_ent.bz), tgt)



			p214_feet_unstick()
			if not p53_feet_locked() and not p50_return_wait():
				self_target = tgt
				self_moving = true
				self_ent.clear_face()
			if online and not p49_cc_locked() and not p50_return_wait():
				Net.send("move.click", mv_stamp("move.click", {"x": snappedf(tgt.x, 0.01), "z": snappedf(tgt.y, 0.01)}))
				_ctl("move", "joystick move.click")
				P_MOVE_METRICS.self_tx("move.click", {"x": snappedf(tgt.x, 0.01), "z": snappedf(tgt.y, 0.01)})
	elif _joy_was_active:
		_joy_last_heading = 999.0
		if online:



			Net.send("move.stop", mv_stamp("move.stop", {}))
			P_MOVE_METRICS.self_tx("move.stop", {})
		self_target = Vector2(self_ent.bx, self_ent.bz)
		self_moving = false
	_joy_was_active = active













const TOUR_ZONES: = ["jangan_province", "donwhang_province", "hotan_province", "samarkand_province", 
	"europe_province", "jangan_province"]
var _tour: = {}
var _tour_dts: = PackedFloat32Array()

func _tour_start(secs: float, mode: String) -> void :
	if mode == "":
		mode = "gm" if online else "offline"
	if mode != "offline" and not online:
		mode = "offline"
	_tour = {"mode": mode, "secs": maxf(3.0, secs), "i": -1, "phase": "next", "results": []}
	print("JOBSRO_ZONETOUR start ", JSON.stringify({"mode": mode, "secs": _tour.secs}))

func _tour_tick(dt: float) -> void :
	if _tour.is_empty():
		return
	var now: = Time.get_ticks_msec()
	match str(_tour.phase):
		"next":
			_tour.i += 1
			if _tour.i >= TOUR_ZONES.size():
				_tour_finish()
				return
			var zid: String = TOUR_ZONES[_tour.i]
			_tour.zone = zid
			_tour.t0 = now
			_tour.deadline = now + 180000
			_tour.phase = "loading"
			_tour.hop_from = ""
			match str(_tour.mode):
				"offline":
					_zone_begin(zid, _zone_place_self.bind(zid), true)
				"gm":
					if zid == zone_loaded:
						_tour.t0 = -1
					else:
						Net.send("chat.send", {"ch": "local", "text": "/gm zone " + zid})
				"gate":
					if zid == zone_loaded:
						_tour.t0 = -1
		"loading":
			var arrived: bool = zone_loaded == str(_tour.zone) and _zsw.is_empty() and not _loading\
			and self_ent != null and (_tour.mode == "offline" or _tour.t0 < 0 or zone_load_ms >= 0)
			if arrived:
				_tour.load_ms = (now - int(_tour.t0)) if int(_tour.t0) >= 0 else -1
				_tour.phase = "settle"
				_tour.until = now + 2000
			elif now > int(_tour.deadline):
				_tour_record({"zone": _tour.zone, "error": "timeout (loaded %s)" % zone_loaded})
				_tour.phase = "next"
			elif _tour.mode == "gate" and _zsw.is_empty() and not _loading and zone_loaded != _tour.hop_from:
				_tour.hop_from = zone_loaded
				_tour_gate_hop(str(_tour.zone))
		"settle":
			if now >= int(_tour.until):
				_tour.phase = "sample"
				_tour.until = now + int(float(_tour.secs) * 1000.0)
				_tour.start = now
				_tour_dts = PackedFloat32Array()
				_tour.win = []
				_tour.draws = 0.0
				_tour.prims = 0.0
				_tour.objs = 0.0
				_tour.yaw0 = cam.yaw
		"sample":
			_tour_dts.append(dt * 1000.0)
			_tour.win.append(now)
			_tour.draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			_tour.prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			_tour.objs += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			var span: = float(_tour.secs) * 1000.0
			cam.yaw = float(_tour.yaw0) + TAU * clampf(float(now - int(_tour.start)) / span, 0.0, 1.0)
			if now >= int(_tour.until):
				cam.yaw = float(_tour.yaw0)
				_tour_zone_done(float(now - int(_tour.start)))
				_tour.phase = "next"

func _tour_zone_done(span_ms: float) -> void :
	var dts: PackedFloat32Array = _tour_dts
	var n: = dts.size()
	var a: = dts.duplicate()
	a.sort()
	var worst: = INF
	var w: Array = _tour.win
	var j: = 0
	for i in w.size():
		while int(w[i]) - int(w[j]) > 1000:
			j += 1
		if int(w[i]) - int(w[0]) >= 1000:
			worst = minf(worst, float(i - j + 1))
	var m: = 1048576.0
	_tour_record({
		"zone": _tour.zone, "mode": _tour.mode, "loadMs": _tour.load_ms, 
		"fps": snappedf(n * 1000.0 / maxf(1.0, span_ms), 0.1), 
		"worst1s": worst if worst < INF else -1, 
		"p50": snappedf(a[int(n * 0.5)], 0.01) if n > 0 else -1, 
		"p95": snappedf(a[mini(n - 1, int(n * 0.95))], 0.01) if n > 0 else -1, 
		"max": snappedf(a[n - 1], 0.01) if n > 0 else -1, 
		"draws": int(_tour.draws / maxf(1, n)), "prims": int(_tour.prims / maxf(1, n)), "objs": int(_tour.objs / maxf(1, n)), 
		"staticMB": snappedf(OS.get_static_memory_usage() / m, 0.1), 
		"vidMB": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / m, 0.1), 
		"texMB": snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / m, 0.1), 
		"bufMB": snappedf(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / m, 0.1), 
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), 
		"statics": statics._live.size(), "chunks": terrain._chunks.size(), 
		"x": snappedf(self_ent.bx, 0.1), "z": snappedf(self_ent.bz, 0.1), 
		"renderer": RenderingServer.get_current_rendering_method(), 
		"scale3d": snappedf(get_viewport().scaling_3d_scale, 0.01), 
	})

func _tour_record(r: Dictionary) -> void :
	_tour.results.append(r)
	print("JOBSRO_ZONETOUR ", JSON.stringify(r))
	var f: = FileAccess.open("user://zonetour.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_tour.results, " "))

func _tour_finish() -> void :
	print("JOBSRO_ZONETOUR_DONE ", _tour.results.size(), " zones -> ", ProjectSettings.globalize_path("user://zonetour.json"))
	_tour = {}



func _tour_gate_hop(target: String) -> void :
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/teleporters.json"))
	var zs: Dictionary = raw.get("zones", {})
	var hop: = {}
	for gates_only in [true, false]:
		var prev: = {zone_loaded: null}
		var q: = [zone_loaded]
		while not q.is_empty() and not prev.has(target):
			var cz: String = q.pop_front()
			for tp in zs.get(cz, []):
				if gates_only and not str(tp.id).begins_with("gate_"):
					continue
				if gates_only and str(tp.id).begins_with("gate_npc_"):
					continue
				for d in tp.get("destinations", []):
					var tz: = str(d.get("toZone", ""))
					if tz != cz and not prev.has(tz):
						prev[tz] = [cz, tp, d]
						q.append(tz)
		if prev.has(target):
			var z: = target
			while prev[z] != null and str(prev[z][0]) != zone_loaded:
				z = str(prev[z][0])
			hop = {"tp": prev[z][1], "dest": prev[z][2]}
			break
	if hop.is_empty():
		_tour_record({"zone": target, "error": "no teleporter path from " + zone_loaded})
		_tour.phase = "next"
		return
	var tid: = str(hop.tp.id)
	var eid: = -1
	for id in ents:
		if str(ents[id].npc_id) == "tp_" + tid:
			eid = id
	if eid < 0:
		_tour_record({"zone": target, "error": "teleporter %s not in view" % tid})
		_tour.phase = "next"
		return
	var rng: = float(hop.tp.get("interactRangeU", 25.0)) * 0.8
	var dest: = str(hop.dest.id)
	print("JOBSRO_ZONETOUR hop %s via %s -> %s" % [zone_loaded, tid, dest])
	_walk_then(eid, rng, func(): Net.send("teleport.use", {"teleporterId": tid, "destId": dest}))






func _confirm_vulkan_start() -> void :
	const BOOT: = "user://render_boot.txt"
	if OS.get_name() != "Android" or not RenderingServer.get_current_rendering_driver_name().begins_with("vulkan"):
		return
	for i in 2:
		await RenderingServer.frame_post_draw
	if FileAccess.file_exists(BOOT):
		DirAccess.remove_absolute(BOOT)
		print("JOBSRO renderer: main scene drew - Vulkan start confirmed")


var _cmd_queue: Array = []


func _poll_cmd() -> void :
	if not Net.is_dev():
		_cmd_queue.clear()
		return
	var p: = "user://cmd.txt"
	if OS.has_feature("staging") and FileAccess.file_exists(P20I_EXT_CMD):
		p = P20I_EXT_CMD
	if FileAccess.file_exists(p):
		var txt: = FileAccess.get_file_as_string(p)
		DirAccess.remove_absolute(p)
		_cmd_queue.append_array(txt.split("\n", false))
	while not _cmd_queue.is_empty():
		var line: String = _cmd_queue.pop_front()
		var a: = line.strip_edges().split(" ", false)
		if a.is_empty():
			continue
		if a[0] == "wait":
			return
		print("JOBSRO cmd ", line)
		match a[0]:
			"crowd":
				crowd.spawn(int(a[1]), int(a[2]) if a.size() > 2 else 0, int(a[3]) if a.size() > 3 else 25, 
					float(a[4]) if a.size() > 4 else 14.0, int(a[5]) if a.size() > 5 else 0)
			"clear":
				crowd.clear()
			"split":
				var on: = a.size() < 3 or a[2] == "on"
				match a[1]:
					"anim":
						for e in ents.values():
							if is_instance_valid(e) and not e.is_self:
								for m in e.find_children("*", "AnimationMixer", true, false):
									(m as AnimationMixer).active = on
					"fxupd":
						FxPlayer.p94_sleep = not on
					"fxbudget":
						FxPlayer.p99_on = on
					"merge":
						load("res://scripts/character.gd").p131_on = on
					"uber":
						load("res://scripts/character.gd").p_uber_on = on
					"np100":
						for c in get_children():
							if c is CanvasLayer:
								for c2 in c.get_children():
									if c2.has_method("p100_set"):
										c2.p100_set(on)
					"fx":
						FxPlayer.max_active = 400 if on else 0
						if not on:
							FxPlayer.stop_all()
					"np":
						for c in get_children():
							if c is CanvasLayer:
								for c2 in c.get_children():
									if c2.get_script() != null and str(c2.get_script().resource_path).ends_with("nameplates.gd"):
										c2.visible = on
										c2.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
					"ui":
						if ui_root != null:
							ui_root.visible = on
					"3d":
						get_viewport().disable_3d = not on
					"audio":
						AudioServer.set_bus_mute(0, not on)
						if audio != null:
							audio.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
				print("JOBSRO split %s %s" % [a[1], str(on)])
			"p398n":
				p398_n_override = -1 if a.size() < 2 or a[1] == "off" else int(a[1])
				_p398_next = 0
				print("JOBSRO p398n %d" % p398_n_override)
			"fakerx":
				var fxj = JSON.parse_string(line.substr(line.find(a[1]) + a[1].length()).strip_edges()) if a.size() > 2 else null
				if fxj is Dictionary:
					Net.frame.emit(a[1], fxj)
				print("JOBSRO fakerx %s %s" % [a[1], "ok" if fxj is Dictionary else "bad json"])
			"p398room":
				p398_room_test = a.size() > 1 and a[1] == "on"
				_p398_next = 0
				print("JOBSRO p398room %s" % str(p398_room_test))
			"p398case":
				p398_dev_case(a[1] if a.size() > 1 else "", int(a[2]) if a.size() > 2 else -1)
			"p398stat":
				p398_dev_stat()
			"pvrsim":
				_p_pvr = 1 if (a.size() < 2 or a[1] == "on") else 0
				_p398_next = 0
				print("JOBSRO pvrsim ", _p_pvr == 1)
			"p408stat":
				print(cam.p408_stat() if cam != null and cam.has_method("p408_stat") else "JOBSRO p408stat: no camera")
			"crowdfull":
				crowd.p96_spawn(int(a[1]), int(a[2]) if a.size() > 2 else 30, float(a[3]) if a.size() > 3 else 20.0, 
					int(a[4]) if a.size() > 4 else 60)
			"framelisten":
				if a.size() > 1 and a[1] == "stat":
					Net.p_fl_print()
				else:
					Net.p_fl_profile(a.size() < 2 or a[1] == "on")
			"wirereplay":
				p_wire_replay(a[1] if a.size() > 1 else "crowdwire.bin")
			"recbus":
				p_recbus(a)
			"crowdwire":
				if a.size() > 1 and a[1] == "rec":
					crowd.p_wire = true
					var p_cw_dir: = P20I_EXT_CMD.get_base_dir() if OS.get_name() == "Android" else "user:/"
					crowd.p_rec_start(p_cw_dir.path_join(a[2] if a.size() > 2 else "crowdwire.bin"))
				elif a.size() > 1 and a[1] == "stop":
					crowd.p_rec_stop()
				else:
					crowd.p_wire = a.size() < 2 or a[1] == "on"
				print("JOBSRO crowdwire wire=%s rec=%s" % [crowd.p_wire, crowd.p_rec != null])
			"visanim":
				var p_va_on: = a.size() < 2 or a[1] == "on"
				EntityScript.p_vis_enabled = p_va_on
				var p_va_n: = 0
				for p_va_id in ents:
					var p_va_e = ents[p_va_id]
					if is_instance_valid(p_va_e) and not p_va_e.is_self and not bool(p_va_e.get("p_vis_on")):
						for p_va_m in p_va_e.p_vis_mixers():
							(p_va_m as AnimationMixer).active = not p_va_on
						p_va_n += 1
				print("JOBSRO visanim %s (%d bodies off screen now)" % [str(p_va_on), p_va_n])
			"animstat":
				print("JOBSRO animstat ", JSON.stringify(_animstat()))
			"animlod":
				var E = load("res://scripts/entity.gd")
				if a.size() > 1 and (a[1] == "on" or a[1] == "off"):
					E.p95_on = a[1] == "on"
				elif a.size() > 4:
					E.p95_on = true
					E.p95_near = float(a[1])
					E.p95_far = float(a[2])
					E.p95_mid_hz = float(a[3])
					E.p95_far_hz = float(a[4])
				var nm: = 0
				for e in ents.values():
					if is_instance_valid(e) and e.get("p95_step") != null and float(e.p95_step) > 0.0:
						nm += 1
				print("JOBSRO animlod on %s near %.0f far %.0f mid %.0f Hz far %.0f Hz, bodies on a lower rate %d of %d" % [str(E.p95_on), 
					E.p95_near, E.p95_far, E.p95_mid_hz, E.p95_far_hz, nm, ents.size()])
			"npcache":
				var npn = null
				for c in get_children():
					if c is CanvasLayer:
						for c2 in c.get_children():
							if c2.get_script() != null and str(c2.get_script().resource_path).ends_with("nameplates.gd"):
								npn = c2
				if npn != null:
					npn.p82_on = a.size() < 2 or a[1] == "on"
				print("JOBSRO npcache ", npn.p82_on if npn != null else "no nameplates node")
			"mempurge":
				p_mem_purge("dev")
			"rxload":
				p_rx_load(int(a[1]) if a.size() > 1 else 2000, int(a[2]) if a.size() > 2 else 20)
			"lootload":
				p_loot_load(int(a[1]) if a.size() > 1 else 30, int(a[2]) if a.size() > 2 else 30, a[3] if a.size() > 3 else "far", 
					float(a[4]) if a.size() > 4 else 20.0)
			"rxburst":

				p_rx_burst(int(a[1]) if a.size() > 1 else 500, a.size() > 2 and a[2] == "old")
			"openwin":
				if ui_root != null and ui_root.has_method("open_window"):
					ui_root.open_window(a[1], a[2] if a.size() > 2 else null)
				print("JOBSRO openwin ", a[1])
			"chswitch":
				if ui_root != null and ui_root.has_method("_switch_channel"):
					ui_root._switch_channel(int(a[1]) if a.size() > 1 else int(Net.channel))
			"closewin":
				var cwn = ui_root.windows.get(a[1]) if ui_root != null else null
				if cwn != null and cwn.has_method("close"):
					cwn.close()
			"crowdplus":
				crowd.plus = int(a[1]) if a.size() > 1 else 0
			"fxcount":
				FxPlayer.p20i_diag = a.size() < 2 or a[1] == "on"
				print("JOBSRO fxcount ", FxPlayer.p20i_diag)
			"crowdskill":
				crowd.p20l_skill_pct = int(a[1]) if a.size() > 1 else 0
				print("JOBSRO crowdskill ", crowd.p20l_skill_pct)
			"tag":
				Bench.tag = a[1] if a.size() > 1 else ""
			"netflush":
				Net.set("p_late_on", a.size() < 2 or a[1] == "on")
				print("JOBSRO netflush ", "on" if (a.size() < 2 or a[1] == "on") else "off")
			"cam":
				cam.pitch = float(a[1])
				cam.dist = float(a[2])
				cam.yaw = float(a[3]) if a.size() > 3 else 0.0
			"hittest":
				if self_ent != null and self_ent.anim != null:
					match a[1]:
						"hit", "hard":
							SkillFx.blood(self_ent, self_ent.anim.down)
							audio.damage_voice(self_ent, a[1] == "hard")
							self_ent.anim.play_hit(a[1] == "hard")
						"block":
							self_ent.anim.play_block()
						"ko":
							self_ent.anim.knockdown(3000.0)
						"stun":
							self_ent.anim.set_stunned(true)
						"unstun":
							self_ent.anim.set_stunned(false)
						"kick":
							self_ent.anim.play_hit(true)
							var near = null
							for id in ents:
								if id != self_id and ents[id].kind == "monster":
									near = ents[id]
									break
							if near != null:
								self_ent.kick(near)
					if a.size() > 2:
						await get_tree().create_timer(float(a[2]) / 1000.0).timeout
						get_viewport().get_texture().get_image().save_png("user://hit_%s.png" % a[1])
			"hitstorm":
				_hitstorm(float(a[1]), a[2] if a.size() > 2 else "all")
			"castnear":
				var best: = -1
				var bd: = INF
				for id in ents:
					var e2 = ents[id]
					if e2.kind == "monster" and not e2.dead:
						var dd: = Vector2(e2.bx - self_ent.bx, e2.bz - self_ent.bz).length()
						if dd < bd:
							bd = dd
							best = id
				print("JOBSRO castnear %s -> %d at %.1f u" % [a[1], best, bd])
				if best >= 0:
					target_id = best
					Net.send("skill.cast", _cast_msg(a[1], best))
			"shots":
				_shots(a[1], Array(a.slice(2)))
			"fxlog":
				SkillFx.log_timing = a[1] == "on"
			"fxroots":
				var sp: Vector3 = self_ent.global_position if self_ent else Vector3.ZERO
				var tg = ents.get(target_id) if target_id != 0 else null
				var tp: Vector3 = tg.global_position if tg != null and is_instance_valid(tg) else Vector3(INF, 0, INF)
				for inst in FxPlayer.active:
					if inst.alive and is_instance_valid(inst.root) and inst.root.is_inside_tree():
						var r: Vector3 = inst.root.global_position
						var ds: = Vector2(r.x - sp.x, r.z - sp.z).length()
						var dt: = Vector2(r.x - tp.x, r.z - tp.z).length()
						print("JOBSRO fxroot ", (str(inst.graph.path).get_file() if inst.graph != null else "?"), " dself ", snappedf(ds, 0.01), " dtarget ", snappedf(dt, 0.01), " yself ", snappedf(r.y - sp.y, 0.01))
			"viewports":
				var out: = []
				for vp in get_tree().root.find_children("*", "SubViewport", true, false):
					var v: = vp as SubViewport
					out.append("%s upd=%d size=%s 3d=%s own=%s" % [str(v.get_path()).right(70), v.render_target_update_mode, str(v.size), 
						not v.disable_3d, str(v.get_parent().get("visible")) if v.get_parent() != null else "-"])
				var per: = {}
				for c in get_tree().root.get_children():
					per[str(c.name)] = c.find_children("*", "", true, false).size()
				print("JOBSRO viewports %d %s | nodes %s" % [out.size(), JSON.stringify(out), JSON.stringify(per)])
			"mtrace":
				var mid: = -1
				for k in ents:
					if ents[k].ename == a[1] or str(k) == a[1]:
						mid = k
				if mid >= 0:
					_mt = {"id": mid, "until": Time.get_ticks_msec() + float(a[2]) * 1000.0, "rows": ["t,x,z,yaw,clip,moving"]}
					print("JOBSRO mtrace start ", mid)
			"vividparts":
				if vivid != null:
					vivid.set_parts(a[1] == "1", a[2] == "1", a[3] == "1", a[4] == "1")
			"setting":
				for c in get_children():
					if c.has_method("apply_all") and c.has_method("set_value"):
						c.set_value(a[1], float(a[2]) if a[2].contains(".") else int(a[2]), not (a.size() > 3 and a[3] == "nosave"))
						print("JOBSRO setting ", a[1], " = ", c.get_value(a[1]), " (not saved)" if a.size() > 3 and a[3] == "nosave" else "")
			"uiwin":
				if ui_root != null:
					if a[1] == "close":
						for wid in ui_root.windows:
							var ww = ui_root.windows[wid]
							if ww.visible and ww.has_method("close"):
								ww.close()
						if ui_root.inventory.visible:
							ui_root.inventory.close()
					else:
						ui_root._open(a[1])
						print("JOBSRO uiwin %s visible %s" % [a[1], str(ui_root.windows[a[1]].visible) if ui_root.windows.has(a[1]) else str(ui_root.inventory.visible)])
			"insets":
				var th = ui_root.get("top") if ui_root != null else null
				print("JOBSRO insets win %s safe %s cutouts %s css %s cut_css %s il %s ir %s orient %d" % [DisplayServer.window_get_size(), 
					DisplayServer.get_display_safe_area(), str(DisplayServer.get_display_cutouts()), str(UiTheme.insets_css(get_viewport())), 
					str(UiTheme.cutouts_css(get_viewport())), str(th.get("_il")) if th != null else "-", str(th.get("_ir")) if th != null else "-", 
					DisplayServer.screen_get_orientation()])
				print("JOBSRO p40 scale k %s hud_k %s tablet %s vp %s dpi %d" % [UiTheme.k(get_viewport()), hud._k(), UiTheme.p40_tablet(get_viewport()), 
					get_viewport().get_visible_rect().size, DisplayServer.screen_get_dpi()])
			"p46spam":
				_p46_spam = {"g": a[1], "until": _now() + float(a[2]) * 1000.0, "every": 1000.0 / maxf(1.0, float(a[3])), "next": 0.0, "n": 0}
				print("JOBSRO p46spam start %s" % a[1])
			"p46":
				if a.size() > 1 and a[1] == "reset":
					for k in Net.p46_stats:
						Net.p46_stats[k] = 0
				print(Net.p46_line())
			"labtrace":
				_labtr = {"until": Time.get_ticks_msec() + float(a[1]) * 1000.0, "ly": [INF, - INF], "px": [INF, - INF], "n": 0}
			"devil":
				if a.size() > 1 and a[1] == "anim" and self_ent != null and self_ent.anim != null:
					self_ent.anim.set_devil("res://assets/anims/avatar_nasrun_%s.glb" % ("w" if self_ent.chr != null and self_ent.chr.female else "m"))
				else:
					var dv = ui_root.get("devil") if ui_root != null else null
					if dv != null:
						dv.tap()
			"labeldbg":
				var lid: = int(a[1]) if a.size() > 1 else self_id
				if ents.has(lid):
					var le = ents[lid]
					print("JOBSRO labeldbg %s h %.2f label_y %.2f gap %s head_y %s scale %s" % [le.ename, le.height, le.label_y(), str(le.get("_gap")), str(le.get("_label_y")), str(le.scale)])
			"winsize":
				DisplayServer.window_set_size(Vector2i(int(a[1]), int(a[2])))
				print("JOBSRO winsize ", DisplayServer.window_get_size(), " vp ", get_viewport().get_visible_rect().size)
			"follow":
				var fo = load("res://scripts/follow.gd").instance
				if fo != null:
					if a[1] == "stop":
						fo.stop("test")
					elif a[1] == "debug":
						fo.debug = true
					else:
						fo.start(int(a[1]))
			"type":
				for ch in " ".join(a.slice(1)):
					var ke: = InputEventKey.new()
					ke.pressed = true
					ke.unicode = ch.unicode_at(0)
					ke.keycode = KEY_SPACE if ch == " " else OS.find_keycode_from_string(ch.to_upper())
					Input.parse_input_event(ke)
					var ku: = ke.duplicate()
					ku.pressed = false
					Input.parse_input_event(ku)
			"npctalk":
				var nid: = int(a[1])
				if ents.has(nid) and ents[nid].kind == "npc" and UiRoot.instance != null:
					_select(nid)
					var ne = ents[nid]
					var nr: Dictionary = load("res://scripts/ui/shop_npc.gd").route(str(ne.npc_id), str(ne.model_key))
					print("JOBSRO npctalk %s -> %s" % [nid, str(nr)])
					if str(nr.get("window", "")) != "":
						_walk_then(nid, float(nr.range), func(): UiRoot.instance.open_window(str(nr.window), nr.arg))
			"netsim":
				print("JOBSRO " + Net.P_NETSIM.configure(a) if Net.is_dev() else "JOBSRO netsim: dev only")
			"softmove":
				Net.soft_move = a[1] == "on"
				print("JOBSRO softmove ", Net.soft_move)
			"hostile":
				var ev2 = load("res://scripts/event_ctf.gd").instance
				var hid: = int(a[1])
				if ev2 != null:
					print("JOBSRO hostile %d -> %s in_match %s state %s type %s my_team %s its_team '%s' kind %s ename %s ent_char '%s' names %s" % [hid, str(ev2.hostile_player(hid)), 
						str(ev2.in_match), str(ev2.game.get("state")), ev2.match_type(), ev2.my_team(), ev2.team_of_entity(hid), 
						str(ents[hid].kind) if ents.has(hid) else "-", str(ents[hid].ename) if ents.has(hid) else "-", 
						str(ev2._ent_char.get(hid, "")), str(ev2._name_team)])
			"ctl":
				ctl_on = a[1] == "on"
				print("JOBSRO ctl ", ctl_on)
			"p21pred":
				p21_pred = a[1] == "on"
				print("JOBSRO p21pred ", p21_pred)
			"netdrop":
				Net._was_open = false
				Net._connecting = false
				Net.connected = false
				Net.ws = WebSocketPeer.new()
				Net._on_ws_closed(-1)
			"wfxdump":
				var wid: = int(a[1]) if a.size() > 1 else self_id
				var wc = ents[wid].get("chr") if ents.has(wid) else null
				if wc != null:
					for sl in wc._equipped:
						var fst: Dictionary = wc._fx.get(sl, {})
						var alive: = 0
						for h in fst.get("handles", []):
							if h != null and h.is_alive():
								alive += 1
						print("JOBSRO wfx %s %s +%d rows %s alive %d/%d glow %s" % [sl, wc._equipped[sl], int(wc._plus.get(sl, 0)), 
							JSON.stringify(fst.get("log", [])), alive, (fst.get("handles", []) as Array).size(), str(fst.get("glow_note", "-"))])
			"fxgamma":

				FxMat.gamma_add = a[1] == "on" or a[1] == "exact"
				FxMat.gamma_exact = a[1] == "exact"
				FxMat._shaders.clear()
				FxMat._materials.clear()
				FxPlayer.clear_pools()
				print("JOBSRO fxgamma ", FxMat.gamma_add, " exact ", FxMat.gamma_exact)
			"fxmirror":
				FxPlayer.p270_on = a[1] == "on"
				FxPlayer.clear_pools()
				print("JOBSRO fxmirror ", FxPlayer.p270_on)
			"fxnomip":
				FxMat.p268_nomip = a[1] == "on"
				FxMat._shaders.clear()
				FxMat._materials.clear()
				FxPlayer.clear_pools()
				print("JOBSRO fxnomip ", FxMat.p268_nomip)
			"fxfreeze":
				FxMat.freeze = a[1] == "on"
				FxMat._shaders.clear()
				FxMat._materials.clear()
				FxPlayer.clear_pools()
				print("JOBSRO fxfreeze ", FxMat.freeze)
			"fxvbmesh":
				FxMat.vbmesh_elem = a[1] == "on"
				FxPlayer.graphs.clear()
				FxPlayer.clear_pools()
				print("JOBSRO fxvbmesh ", FxMat.vbmesh_elem)
			"fxhold":
				FxMat.hold = a[1] == "on"
				print("JOBSRO fxhold ", FxMat.hold)
			"renderer":
				var RG = load("res://scripts/boot/render_guard.gd")
				if a.size() > 1:
					RG.set_mode(a[1])
				print("JOBSRO renderer mode ", RG.mode(), " now ", RG.info())
			"sunk":
				env_ctl.p244_k = float(a[1])
				env_ctl.force_next()
				print("JOBSRO sunk ", env_ctl.p244_k)
			"fx2":
				if a.size() > 2 and (a[1] == "flat" or a[1] == "nodraw"):
					var EF2 = load("res://scripts/fx2/fx2_effect.gd")
					if a[1] == "flat":
						EF2.dev_flat = a[2] == "on"
						EF2._mats.clear()
					else:
						EF2.dev_nodraw = a[2] == "on"
					print("JOBSRO fx2 ", a[1], " ", a[2])
					return
				if a.size() > 2 and a[1] == "grow":
					if ClassDB.class_exists("EfpNative") and ClassDB.class_has_method("EfpNative", "set_grow"):
						ClassDB.class_call_static("EfpNative", "set_grow", a[2] == "on")
					print("JOBSRO fx2 grow ", a[2])
					return
				if a.size() > 2 and a[1] == "mt":
					var EM = load("res://scripts/fx2/fx2_effect.gd")
					if a[2] == "workers" and a.size() > 3 and EM.p_mc_ok():
						ClassDB.class_call_static("EfpNative", "set_workers", int(a[3]), int(a[4]) if a.size() > 4 else 0)
					elif a[2] == "on" or a[2] == "off":
						EM.p_mc_on = a[2] == "on"
						if not EM.p_mc_on:
							EM.p_mc_drive()
					print("JOBSRO fx2 mt ", " ".join(a.slice(2)))
					return
				if a.size() > 2 and a[1] == "slotkeep":
					if ClassDB.class_exists("EfpNative") and ClassDB.class_has_method("EfpNative", "set_slot_keep"):
						ClassDB.class_call_static("EfpNative", "set_slot_keep", a[2] == "on")
					print("JOBSRO fx2 slotkeep ", a[2])
					return
				if a.size() > 2 and a[1] == "posreuse":
					if ClassDB.class_exists("EfpNative") and ClassDB.class_has_method("EfpNative", "set_pos_reuse"):
						ClassDB.class_call_static("EfpNative", "set_pos_reuse", a[2] == "on")
					print("JOBSRO fx2 posreuse ", a[2])
					return
				if a.size() > 2 and a[1] == "layout":
					if ClassDB.class_exists("EfpNative"):
						ClassDB.class_call_static("EfpNative", "set_layout", a[2] == "on")
					print("JOBSRO fx2 layout ", a[2])
					return
				if a.size() > 2 and a[1] == "batch":
					load("res://scripts/fx2/fx2_effect.gd").global_batch = a[2] == "on"
					print("JOBSRO fx2 batch ", a[2])
					return
				if a.size() > 1 and a[1] == "nstats":
					if ClassDB.class_exists("EfpNative"):
						print("JOBSRO fx2 nstats ", ClassDB.class_call_static("EfpNative", "stats", true))
					return
				if a.size() > 1 and a[1] == "native":
					var EF5 = load("res://scripts/fx2/fx2_effect.gd")
					if not EF5._nat_tried:
						EF5._native_boot()
					if a.size() > 2:
						EF5.use_native = a[2] == "on" and EF5.native_available()
					print("JOBSRO fx2 native use=", EF5.use_native, " loaded=", EF5.native_loaded)
					return
				if a.size() > 2 and a[1] == "phase":
					load("res://scripts/fx2/fx2_effect.gd").phase_spread = a[2] == "on"
					print("JOBSRO fx2 phase ", a[2])
					return
				if a.size() > 2 and a[1] == "legacy":
					load("res://scripts/fx2/efp_sim.gd").legacy_follow = a[2] == "on"
					print("JOBSRO fx2 legacy ", a[2])
					return
				if a.size() > 2 and (a[1] == "pilot" or a[1] == "gainx"):
					var EF4 = load("res://scripts/fx2/fx2_effect.gd")
					if a[1] == "pilot":
						EF4.pilot = a[2] == "on"
					else:
						EF4.gain_x = float(a[2])
					print("JOBSRO fx2 pilot ", EF4.pilot, " gainx ", EF4.gain_x)
					return
				if a.size() > 2 and (a[1] == "srgb" or a[1] == "gains"):
					var EF3 = load("res://scripts/fx2/fx2_effect.gd")
					if a[1] == "srgb":
						EF3.set_srgb_blend(a[2] == "on")
					else:
						EF3.gains_off = a[2] == "off"
					print("JOBSRO fx2 ", a[1], " ", a[2], " renderer ", RenderingServer.get_current_rendering_method())
					return
				if a.size() > 2 and a[1] == "interp":
					if ClassDB.class_exists("EfpNative"):
						ClassDB.class_call_static("EfpNative", "set_interp", a[2] == "on")
					print("JOBSRO fx2 interp ", a[2])
					return
				if a.size() > 2 and a[1] == "soft":
					var EF6 = load("res://scripts/fx2/fx2_effect.gd")
					EF6.set_soft(int(a[2]), float(a[3]) if a.size() > 3 else 0.15)
					print("JOBSRO fx2 soft ", EF6.soft_mode)
					return
				if a.size() > 1 and a[1] == "route":
					if a.size() > 2:
						FxPlayer.fx2_route = a[2] == "on"
					print("JOBSRO fx2 route ", FxPlayer.fx2_route, " ", JSON.stringify(load("res://scripts/fx2/fx2_route.gd").stat))
					return
				if a.size() > 1 and a[1] == "stat":
					var SK2 = load("res://scripts/fx2/fx2_skill.gd")
					var live: = get_tree().root.find_children("*", "MeshInstance3D", true, false).filter( func(x): return x.get_script() == load("res://scripts/fx2/fx2_effect.gd")).size()
					print("JOBSRO fx2 stat ", JSON.stringify(SK2.stat), " live_nodes ", live, " enabled_groups ", SK2._on.size(), " dev_off ", SK2.dev_off, " cur_scene ", get_tree().current_scene)
					return
				load("res://scripts/fx2/fx2_skill.gd").dev_off = a.size() > 1 and a[1] == "off"
				print("JOBSRO fx2 ", "off" if load("res://scripts/fx2/fx2_skill.gd").dev_off else "on")
			"fx2glow":

				var on2: = a.size() < 2 or a[1] != "off"
				load("res://scripts/fx2/fx2_effect.gd").set_glow_boost(float(a[2]) if on2 and a.size() > 2 else (3.0 if on2 else 1.0))
				if world_env != null:
					world_env.glow_enabled = on2
					world_env.glow_intensity = float(a[3]) if a.size() > 3 else 1.0
					world_env.glow_strength = 1.0
					world_env.glow_bloom = 0.0
					world_env.glow_hdr_threshold = 1.3
					world_env.glow_hdr_scale = 2.0
					world_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
					for gi in 7:
						world_env.set("glow_levels/%d" % (gi + 1), 1.0 if gi + 1 in [2, 3, 4] else 0.0)
				print("JOBSRO fx2glow ", on2)
			"fxeng":

				var on: = a.size() < 2 or a[1] != "old"
				var FI = load("res://scripts/fx/fx_instance.gd")
				FI.p225_on = on
				FI.p226_on = on
				FI.p237_on = on
				FxGraph.p226_graph = on
				FxGraph.p234_on = on
				SkillFx.p238_on = on
				FxGraph.p240_all = a.size() > 2 and a[2] == "all"
				FxPlayer.clear_pools()
				FxPlayer.graphs.clear()
				print("JOBSRO fxeng ", "new" if on else "old")
			"fxrules":
				FxMat.set_rules(a[1] != "old")
				FxPlayer.clear_pools()
				print("JOBSRO fxrules ", "new" if FxMat.rules_new else "old")
			"fogrules":
				if a.size() > 1:
					env_ctl.p21z_original = a[1] == "original"
				print("JOBSRO fogrules %s start %.1f end %.1f light k %.2f" % ["original" if env_ctl.p21z_original else "current", env_ctl.fog_start_u, env_ctl.fog_end_u, env_ctl.p21z_light_k])
			"fogflags":
				if a.size() > 2:
					env_ctl.p21z_flag1 = a[1] == "1"
					env_ctl.p21z_flag2 = a[2] == "1"
				print("JOBSRO fogflags %s %s" % [env_ctl.p21z_flag1, env_ctl.p21z_flag2])
			"lightk":
				if a.size() > 1 and a[1].is_valid_float():
					env_ctl.p21z_light_k = float(a[1])
				print("JOBSRO lightk ", env_ctl.p21z_light_k)
			"apset":
				if ui_root != null and ui_root.macro != null and a.size() > 2:
					var pj = JSON.parse_string(" ".join(a.slice(2)))
					if pj is Dictionary:
						ui_root.macro.set_ap(a[1], pj)
					print("JOBSRO apset %s %s" % [a[1], JSON.stringify(ui_root.macro.ap.get(a[1]))])
			"lethal":
				p21w_lethal_on = a.size() < 2 or a[1] == "on"
				print("JOBSRO lethal ", p21w_lethal_on)
			"fogab":
				env_ctl.ab_fog_v10 = a[1] == "v10"
				env_ctl.force_next()
			"noticephone":
				load("res://scripts/ui/orig_notice.gd").p319_mobile_test = a.size() < 2 or a[1] == "on"
			"lighting":
				var p324_st = load("res://scripts/settings_store.gd").instance
				if p324_st != null:
					p324_st.set_value("lighting", 0 if a.size() > 1 and a[1] == "classic" else 1, false)
				var p324_lm = load("res://scripts/env/light_mode.gd")
				print("JOBSRO lighting classic %s glow %s statics %d chars %d" % [p324_lm.classic, p300_glow != null and is_instance_valid(p300_glow), 
					load("res://scripts/statics.gd").p324_mats.size(), load("res://scripts/matfix.gd").p324_mats.size()])
			"p322":
				env_ctl.get_script().p322_on = a.size() < 2 or a[1] == "on"
				env_ctl.force_next()
			"notice":
				var p307_ok: bool = load("res://scripts/ui/orig_notice.gd").say(" ".join(a.slice(2)), a[1] if a.size() > 1 else "notice")
				var p307_i = load("res://scripts/ui/orig_notice.gd").instance
				print("JOBSRO notice shown %s layer %s visible %s" % [p307_ok, p307_i.layer if p307_i != null else -1, p307_i.visible if p307_i != null else false])
			"pvinfo":
				var p306_inv = ui_root.inventory if ui_root != null else null
				if p306_inv != null and p306_inv.preview != null and p306_inv.preview.vp != null:
					var p306_vp: SubViewport = p306_inv.preview.vp
					print("JOBSRO pvinfo size %s scale3d %s mode %s msaa %s screen_aa %s rect %s k %s win %s canvas %s main_scale3d %s" % [p306_vp.size, p306_vp.scaling_3d_scale, p306_vp.scaling_3d_mode, p306_vp.msaa_3d, p306_vp.screen_space_aa, p306_inv._pv_rect(), p306_inv.k, DisplayServer.window_get_size(), get_viewport().get_visible_rect().size, get_viewport().scaling_3d_scale])
			"p282pv":
				var pinv = ui_root.inventory if ui_root != null else null
				if pinv != null and pinv.preview != null and pinv.preview.chr != null:
					var pc = pinv.preview.chr
					var wn: Array = []
					for n in pc._parts.get("weapon", []):
						wn.append("%s vis %s at %s" % [n.name, (n as Node3D).is_visible_in_tree() if n is Node3D else "-", (n as Node3D).global_position if n is Node3D else "-"])
					print("JOBSRO p282pv clip %s parts %s weapon %s pos %s" % [pc.anim.current_animation if pc.anim else "-", str(pc._parts.keys()), str(wn), pc.global_position])
					var psk: Skeleton3D = pc.skel
					var far: Array = []
					for bi in psk.get_bone_count():
						var bp: = (psk.global_transform * psk.get_bone_global_pose(bi)).origin
						if absf(bp.x) > 0.8 or bp.y > 2.3 or bp.y < -0.2 or absf(bp.z) > 0.8:
							far.append("%s %s" % [psk.get_bone_name(bi), bp])
					print("JOBSRO p282pv far bones ", far)
					var pimg: Image = pinv.preview.texture().get_image()
					if pimg != null:
						pimg.save_png("user://igpv_%s_0.png" % (a[1] if a.size() > 1 else "x"))
				if self_ent != null and self_ent.chr != null:
					var sc = self_ent.chr
					print("JOBSRO p282pv world clip %s parts %s pos %s cam %s" % [sc.anim.current_animation if sc.anim else "-", str(sc._parts.keys()), (sc as Node3D).global_position, cam.global_position])
			"p282front":
				if self_ent != null and self_ent.chr != null:
					var fwd: Vector3 = (self_ent.chr as Node3D).global_basis.z.normalized()
					var at: Vector3 = (self_ent.chr as Node3D).global_position + Vector3(0, 1.0, 0)
					cam.target = null
					cam.global_position = at + fwd * (float(a[1]) if a.size() > 1 else 4.0) + Vector3(0, 0.3, 0)
					cam.look_at(at, Vector3.UP)
			"p295orbit":
				if cam != null and self_ent != null:
					var o_c: Vector3 = (self_ent.chr as Node3D).global_position + Vector3(0, 1.6, 0) if self_ent.chr != null else Vector3.ZERO
					var o_r: = float(a[3]) if a.size() > 3 else 9.0
					var o_h: = float(a[4]) if a.size() > 4 else 4.0
					var o_deg: = float(a[2]) if a.size() > 2 else 180.0
					cam.target = null
					var o_t: = create_tween()
					o_t.tween_method( func(d: float):
						var rr: = deg_to_rad(d)
						cam.global_position = o_c + Vector3(sin(rr) * o_r, o_h, cos(rr) * o_r)
						cam.look_at(o_c, Vector3.UP), 0.0, o_deg, float(a[1]))
			"p294zone":
				if env_ctl != null:
					env_ctl.set_zone(a[1], a[2])
					if a.size() > 3:
						env_ctl.p294_off = a[3] == "off"
					env_ctl.force_next()
					print("JOBSRO p294zone ", a[1], " morning ", not env_ctl.p294_off)
			"p294env":
				if env_ctl != null:
					var f294 = env_ctl._focus_xz()
					print("JOBSRO p294env zone %s grid %s focus %s envId %s profile %d tf %s lm %s" % [env_ctl.zone_id, env_ctl.grid_ok, f294, 
						env_ctl.env_id_at(f294.x, f294.y) if f294 != null and env_ctl.grid_ok else -1, env_ctl.profile_id, env_ctl.terrain_factor, env_ctl.terrain_lightmap])
			"p291spin":
				if cam != null:
					var p291_t: = create_tween()
					p291_t.tween_property(cam, "yaw", float(cam.yaw) + TAU, float(a[1]) if a.size() > 1 else 3.0)
			"p290at":
				if not online and self_ent != null:
					var p290_eq: Dictionary = (self_ent.chr._equipped as Dictionary).duplicate() if self_ent.chr != null else {}
					_spawn_self({"id": 1, "kind": "player", "name": "OFFLINE", "x": float(a[1]), "z": float(a[2]), 
						"rotY": float(a[3]) if a.size() > 3 else 0.0, "appearance": {"style": str(self_ent.chr.style) if self_ent.chr != null else "chinaman_warrior", "equip": p290_eq}})
					print("JOBSRO p290at %s %s" % [a[1], a[2]])
			"p281bag":
				p281_sample_bag(int(a[1]) if a.size() > 1 else 226, int(a[2]) if a.size() > 2 else 0)
				if a.size() > 3 and ui_root != null:
					ui_root.inventory.set_doll_tab(a[3])
			"p281cycle":
				p281_cycle(int(a[1]) if a.size() > 1 else 10)
			"inv":
				if ui_root != null:
					ui_root.inventory.toggle()
			"audiolog":
				load("res://scripts/audio/sro_audio.gd").log_play = a[1] == "on"
			"fxalive":
				var by: = {}
				for inst in FxPlayer.active:
					var k: = "%s%s" % [str(inst.key).get_file(), " LOOP" if inst.loop else ""]
					var v: Array = by.get_or_add(k, [0, 0.0])
					v[0] += 1
					v[1] = maxf(v[1], inst.elapsed_ms)
				var fm = load("res://scripts/fx/fx_mover.gd")
				print("JOBSRO fxalive %d movers %d nodes %d orphans %d %s" % [FxPlayer.active.size(), fm.live.size(), 
					get_tree().get_node_count(), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), JSON.stringify(by)])
			"fxwarm":
				_p271_warm(Array(a[1].split(",")))
			"fxmonhit":
				var mon = null
				var bdm: = INF
				for mid in ents:
					var me2 = ents[mid]
					if me2.kind == "monster" and not me2.dead:
						var dm: = Vector2(me2.bx - self_ent.bx, me2.bz - self_ent.bz).length()
						if dm < bdm:
							bdm = dm
							mon = me2
				print("JOBSRO fxmonhit mon=%s def=%s ents=%s" % [str(mon.id) if mon != null else "-", str( not SkillFx._mon_def(a[1]).is_empty()), str(ents.keys().map( func(x): return [x, ents[x].kind, ents[x].dead]))])
				if mon != null:
					_shots(a[2], Array(a.slice(3)))
					SkillFx.monster_action(mon, a[1], self_ent, 0.0, 0.0, {})
					SkillFx.monster_hit(self_ent, a[1], true, mon)
			"exporbs":
				var xo = get_node_or_null("ExpFx")
				var srcm = null
				var bdx: = INF
				for xid in ents:
					var xe = ents[xid]
					if xe.kind == "monster":
						var dx: = Vector2(xe.bx - self_ent.bx, xe.bz - self_ent.bz).length()
						if dx < bdx:
							bdx = dx
							srcm = xe
				print("JOBSRO exporbs node=%s src=%s" % [str(xo != null), str(srcm.id) if srcm != null else "-"])
				if xo != null and srcm != null:
					var fp: Vector3 = xo._bip(srcm)
					xo._streams(xo.G, int(a[1]), fp, self_ent)
					xo._streams(xo.Y, int(a[2]), fp, self_ent)
			"fxhitch":
				_p271_hitch(a[1])
			"fxtestshot":
				_shots(a[2], Array(a.slice(3)))
				_fxtest(a[1], 0.0)
			"shotseq":

				_p420_shotseq(a[1], Array(a.slice(2)))
			"plight":
				load("res://scripts/env/player_light.gd").on = a.size() < 2 or a[1] != "off"
				if player_light != null:
					player_light._apply(true)
				print("JOBSRO plight ", load("res://scripts/env/player_light.gd").on)
			"bzcrowd":
				p_bzcrowd(int(a[1]) if a.size() > 1 else 10, false, int(a[2]) if a.size() > 2 else 0)
			"abysscrowd":
				p_bzcrowd(int(a[1]) if a.size() > 1 else 6, true)
			"fakereq":
				var fk: = a[1] if a.size() > 1 else "party"
				var fnow: = Net.server_now()
				if fk == "party":
					Net.frame.emit("party.invited", {"fromCharId": "c0", "fromName": "Tester", "fromLevel": 80, "partySize": 2, "partyCap": 8, 
						"expiresAt": fnow + 15000, "expShare": true, "itemShare": false, "membersInvite": true})
				elif fk == "guild":
					Net.frame.emit("guild.invited", {"guildId": 0, "guildName": "Legends", "fromName": "Tester", "expiresAt": fnow + 15000})
				else:
					Net.frame.emit("trade.incoming", {"fromId": 0, "fromName": "Tester"})
			"wizcrowd":

				_wiz_token += 1
				if a.size() > 1 and int(a[1]) > 0:
					_wizcrowd_run(int(a[1]), float(a[2]) if a.size() > 2 else 3000.0, _wiz_token)
				else:
					crowd.clear()
				print("JOBSRO wizcrowd ", a[1] if a.size() > 1 else "0")
			"simcast":

				_p420_simcast(a[1], float(a[2]) if a.size() > 2 else 500.0, float(a[3]) if a.size() > 3 else 0.0)
			"fxtest":
				_fxtest(a[1], float(a[2]) if a.size() > 2 else 0.0)
			"audio":
				audio.set_enabled(a[1] == "on")
			"viewlevel":
				var vss = load("res://scripts/settings_store.gd").instance
				if vss != null and vss.has_method("p_view_test"):
					vss.p_view_test(int(a[1]) if a.size() > 1 else 0)
			"perfbox":
				var pb = get_node_or_null("/root/Bench")
				if pb != null and pb.has_method("set_show_perf"):
					pb.set_show_perf(a.size() > 1 and a[1] == "on")
			"vsync":
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if a[1] == "on" else DisplayServer.VSYNC_DISABLED)
			"goto":
				if not online and self_ent:
					self_ent.bx = float(a[1])
					self_ent.bz = float(a[2])
					self_target = Vector2(self_ent.bx, self_ent.bz)
			"heading":
				if self_ent:
					self_ent.rot_y = float(a[1])
			"shot":
				get_viewport().get_texture().get_image().save_png("user://shot.png")
				print("JOBSRO shot saved")
			"select":
				_select(int(a[1]))
				print("JOBSRO select ", target_id, " ", ents[target_id].kind if ents.has(target_id) else "-")
			"attack":
				_on_attack_btn()
				print("JOBSRO attack target ", target_id, " ", ents[target_id].kind if ents.has(target_id) else "-")
			"skill":
				_on_skill_btn()
			"move":
				if online:
					var tgt: = Vector2(self_ent.bx + float(a[1]), self_ent.bz + float(a[2]))
					self_target = tgt
					self_moving = true
					Net.send("move.click", mv_stamp("move.click", {"x": snappedf(tgt.x, 0.01), "z": snappedf(tgt.y, 0.01)}))
			"respawn":
				_on_respawn_btn()
			"look":
				if not online:
					var eq: = {}
					var pl: = {}
					for kv in a.slice(2):
						var p2: PackedStringArray = kv.split(":")
						eq[p2[0]] = p2[1]
						if p2.size() > 2:
							pl[p2[0]] = int(p2[2])
					_spawn_self({"id": 1, "kind": "player", "name": "OFFLINE", "x": self_ent.bx, "z": self_ent.bz, 
						"rotY": 0.0, "appearance": {"style": a[1], "equip": eq, "plus": pl}})
			"show":
				var nd: Node3D = {"terrain": terrain, "statics": statics, "ents": ents_root}.get(a[1], null)
				if a[1] == "water":
					nd = water_node
				if nd:
					nd.visible = a[2] == "on"
			"trace":
				_trace_start(a[1], float(a[2]) if a.size() > 2 else 20.0)
			"joy":
				_joy_script = {"deg": float(a[1]), "until": Time.get_ticks_msec() + float(a[2]) * 1000.0, 
					"mag": float(a[3]) if a.size() > 3 else 1.0}
				_self_snaps = 0
			"tp":
				Net.send("teleport.use", {"teleporterId": a[1], "destId": a[2]})
			"ev":
				var evc = load("res://scripts/event_ctf.gd").instance
				if evc != null:
					evc.dev(a.slice(1))
			"sook":
				var sc = _zone_def("sook_ctf").get("camps", {}).get(a[1] if a.size() > 1 else "blue")
				if sc is Dictionary:
					if online:
						Net.send("chat.send", {"ch": "local", "text": "/gm zone sook_ctf %.1f %.1f" % [float(sc.x), float(sc.z)]})
					else:
						_zone_begin("sook_ctf", func():
							_zone_place_self("sook_ctf")
							self_ent.bx = float(sc.x)
							self_ent.bz = float(sc.z)
							self_ent.by = float(sc.y)
							self_target = Vector2(self_ent.bx, self_ent.bz), true)
			"arena":
				var ak: = a[1].to_upper() if a.size() > 1 else "S"
				var azid: = "ctf_arena"
				if ak.begins_with("SCORE"):
					azid = "arena_score_8"
					ak = "S"
				var ar = _zone_def(azid).get("arenas", {}).get(ak)
				if ar is Dictionary:
					var camp: Dictionary = ar.camps[1 if a.size() > 2 and a[2].to_upper() == "B" else 0]
					if online:
						Net.send("chat.send", {"ch": "local", "text": "/gm zone %s %.1f %.1f" % [azid, float(camp.x), float(camp.z)]})
					else:
						_zone_begin(azid, func():
							_zone_place_self(azid)
							self_ent.bx = float(camp.x)
							self_ent.bz = float(camp.z)
							self_ent.by = float(camp.y)
							self_target = Vector2(self_ent.bx, self_ent.bz), true)
			"zone":
				if online:
					Net.send("chat.send", {"ch": "local", "text": "/gm zone " + a[1]})
				else:
					_zone_begin(a[1], _zone_place_self.bind(a[1]), true)
			"texdump":
				var tl: Array = RenderingServer.call("get_texture_debug_usage") if RenderingServer.has_method("get_texture_debug_usage") else []
				var tot: = 0
				for t in tl:
					tot += int(t.get("bytes", 0))
				tl.sort_custom( func(x, y): return int(x.get("bytes", 0)) > int(y.get("bytes", 0)))
				var fo: = FileAccess.open("user://texdump%s.json" % (("_" + a[1]) if a.size() > 1 else ""), FileAccess.WRITE)
				fo.store_string(JSON.stringify({"zone": zone_loaded, "count": tl.size(), "mb": tot / 1048576.0, "tex": tl}, " "))
				print("JOBSRO texdump %s %d textures %.1f MB" % [zone_loaded, tl.size(), tot / 1048576.0])
			"zonetour":
				_tour_start(float(a[1]) if a.size() > 1 else 20.0, a[2] if a.size() > 2 else "")
			"entdump":
				var rr: = float(a[1]) if a.size() > 1 else 80.0
				for id in ents:
					var e: Node3D = ents[id]
					if Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length() <= rr:
						print("JOBSRO ent %s %s %s model=%s npc=%s pos=%.1f,%.1f,%.1f scale=%s rotY=%.4f" % [id, e.kind, e.ename, e.get("model_key"), 
							e.get("npc_id"), e.bx, e.by, e.bz, str(e.scale), float(e.get("rot_y") if e.get("rot_y") != null else 0.0)])
			"pvcost":
				var iw = ui_root.get("inventory") if ui_root != null else null
				var pv = iw.get("preview") if iw != null else null
				print("JOBSRO pvcost %s" % (str(pv.render_ms()) if pv != null else "no preview"))
			"stagefake":
				if login_flow != null and login_flow.get("select") != null and not login_flow.chars.is_empty():
					var base: Dictionary = login_flow.chars[0]
					var styles: = ["chinawoman_warrior", "europeman_knight", "chinaman_fighter", "europewoman_adventurer"]
					var fl: Array = [base]
					for i in int(a[1]) - 1:
						var c2: = base.duplicate(true)
						c2.name = "%s%d" % [str(base.name).substr(0, 8), i + 2]
						c2.style = styles[i % styles.size()]
						c2.id = "fake%d" % i
						c2.equip = []
						fl.append(c2)
					login_flow.select.set_chars(fl, "")
			"locodump":
				for id in ents:
					var e: Node3D = ents[id]
					if e.kind == "player" and e.anim and e.anim.ap:
						var an = e.anim
						print("JOBSRO loco %s %s wt=%s st=%s idle=%s walk=%s run=%s ready=%s atk=%s cur=%s" % [id, an.body, an.loco_wt, 
							an.stance, an._f("idle"), an._f("walk"), an._f("run"), an._ready_clip(), an._f("attack"), an.cur])
			"animdump":
				var rad: = float(a[1]) if a.size() > 1 else 40.0
				var out: = {}
				for id in ents:
					var e: Node3D = ents[id]
					if e.anim and e.anim.ap and Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length() <= rad:
						var ap: AnimationPlayer = e.anim.ap
						out[str(id)] = [e.ename, String(ap.current_animation), snappedf(ap.current_animation_position, 0.01), e.anim.busy, e.anim.dead, snappedf(e.bx, 0.1), snappedf(e.bz, 0.1), e._moving, e._smp.size(), e.speed, e.st_samples]
				print("JOBSRO animdump t=%d n=%d" % [Time.get_ticks_msec(), out.size()])
				var fo: = FileAccess.open("user://animdump.json", FileAccess.WRITE)
				fo.store_string(JSON.stringify(out))
			"joyafterswing":
				_p53_joy_arm = {"ms": float(a[1]), "deg": float(a[2]), "secs": float(a[3]) if a.size() > 3 else 2.5}
			"loginmode":
				var lf316 = get("login_flow")
				if lf316 != null and is_instance_valid(lf316) and lf316.login != null:
					if a.size() > 1 and a[1] == "codeshown":
						lf316.login.set_mode("login")
						lf316.login.set_info(load("res://scripts/ui/login/login_text.gd").t("login.code_shown") % "my-secret-42")
					else:
						lf316.login.set_mode(a[1] if a.size() > 1 else "login")
			"loginview":
				var lf7 = get("login_flow")
				if lf7 != null and is_instance_valid(lf7):
					if a.size() > 1 and a[1] == "off":
						lf7._show_select()
					else:
						lf7._show_login()
					print("JOBSRO loginview ", lf7.get("state"))
			"p219water":
				p219_water(a[1] if a.size() > 1 else "cut", a[2] if a.size() > 2 else "tint")
			"p217stage":
				p217_dev_stage(a[1] if a.size() > 1 else "4")
			"charsel":
				p56_swap_stage(a[1] if a.size() > 1 else "orig")
			"p56cam":
				var lf6 = get("login_flow")
				if lf6 != null and is_instance_valid(lf6) and lf6.get("stage") != null and lf6.stage.get("p56_free") != null:
					lf6.stage.p56_free = [] if a.size() < 7 else [float(a[1]), float(a[2]), float(a[3]), float(a[4]), float(a[5]), float(a[6])]
					lf6.stage._frame_cam()
					print("JOBSRO p56cam ", lf6.stage.p56_free)
			"campos":
				cam.target = null
				cam.global_position = Vector3(float(a[1]), float(a[2]), - float(a[3]))
				cam.look_at(Vector3(float(a[4]), float(a[5]), - float(a[6])), Vector3.UP)
			"camfollow":
				cam.target = self_ent
			"worldfx":
				if world_fx != null:
					world_fx.dev(a)
			"daynight":
				env_ctl.day_only = a[1] != "on"
				env_ctl.force_next()
				if lens_flare != null:
					lens_flare.set_enabled(a[1] == "on")
				print("JOBSRO daynight day_only=", env_ctl.day_only)
			"benchgpu":
				var bb = get_node_or_null("/root/Bench")
				if bb != null and bb.has_method("p21q_set_gpu"):
					bb.p21q_set_gpu(a[1] == "on")
			"groundshadow":
				if ground_shadow != null:
					ground_shadow.set_enabled(a[1] == "on")
			"weatherfx":
				if weather != null:
					weather.set_enabled(a[1] == "on")
			"weather":
				if weather != null:
					weather.command(a)
			"sunglow":
				if env_ctl.sky != null and env_ctl.sky.get("_sun_mat") != null:
					env_ctl.sky._sun_mat.set_shader_parameter("tex", load("res://assets/sky/glow.png" if a[1] == "on" else "res://assets/sky/lens2.png"))
			"townlife":
				if town_life != null:
					town_life.dev(a)
			"crowdchurn":
				crowd.p_churn_set(a.size() < 2 or a[1] == "on", float(a[2]) if a.size() > 2 else 6.0)
			"netlag":
				Net.set("p_netlag_ms", maxi(0, int(a[1]) if a.size() > 1 else 0))
				print("JOBSRO netlag ", Net.get("p_netlag_ms"))
			"fxspawn":
				load("res://scripts/fx2/fx2_effect.gd").p_spawnlog = a.size() < 2 or a[1] == "on"
				print("JOBSRO fxspawn ", load("res://scripts/fx2/fx2_effect.gd").p_spawnlog)
			"fx2live":
				p_fx2live()
			"adrforce":
				load("res://scripts/ui/login/char_preview.gd").set("p_adr_force", a.size() < 2 or a[1] == "on")
				print("JOBSRO adrforce ", load("res://scripts/ui/login/char_preview.gd").get("p_adr_force"))
			"settingget":
				for c in get_children():
					if c.has_method("apply_all") and c.has_method("get_value"):
						print("JOBSRO settingget %s = %s" % [a[1], JSON.stringify(c.get_value(a[1]))])
			"castgap":
				pcast_log = a.size() < 2 or a[1] == "on"
			"touchlog":
				if _touchlog == null:
					_touchlog = load("res://scripts/touchlog.gd").new()
					_touchlog.main = self
					add_child(_touchlog)
				if a[1] == "dump":
					_touchlog.flush()
				else:
					_touchlog.set_on(a[1] == "on")
			"camon":
				for k in ents:
					if ents[k].ename == a[1] or str(k) == a[1]:
						cam.target = ents[k]
			"chattest":
				hud.chat_lines = [["local", "Mira: selling hp potions 20 each"], ["party", "IceCube: come to the west gate"], ["global", "PrinceOfDusk: Hunt (level 50-110) team"], ["system", "Elite Thief: WTS Sun+7 blade 30m"]]
				hud.queue_redraw()
			"equip":
				var eq_order: = []
				for i in bag.size():
					if bag[i] is Dictionary and str(bag[i].get("itemId", "")) == a[1]:
						eq_order.append(i)
				for i in bag.size():
					if not eq_order.has(i):
						eq_order.append(i)
				for i in eq_order:
					if bag[i] is Dictionary and str(bag[i].get("itemId", "")).contains(a[1]):
						print("JOBSRO equip ", bag[i].itemId, " bag ", i, " -> ", a[2])
						if str(a[2]) == "0":
							p59_manual_weapon()
						Net.send("inv.move", {"from": {"c": "bag", "i": i}, "to": {"c": "equip", "i": int(a[2]) if a[2].is_valid_int() else a[2]}})
						break
			"touch":
				var te: = InputEventScreenTouch.new()
				te.position = Vector2(float(a[1]), float(a[2]))
				te.pressed = true
				Input.parse_input_event(te)
				var tr: = te.duplicate()
				tr.pressed = false
				get_tree().create_timer(float(a[3]) / 1000.0 if a.size() > 3 else 0.08).timeout.connect( func(): Input.parse_input_event(tr))
			"buffs":
				var bl: = []
				for gid in SkillFx.groups_from_self(self_info):
					for row in SkillFx.group(gid).get("effects", []):
						if row.phase == "ACT_L" or row.phase == "ACT_OL":
							bl.append(gid)
							break
				var bs = load("res://scripts/fx/buff_fx.gd")
				if a.size() > 1:
					bs.logging = a[1] == "log"
				var bf = bs.instance
				print("JOBSRO buffs known ", bl, " live ", bf.snapshot() if bf != null else "-")
			"selfdead":
				self_ent.dead = a[1] == "on"
			"chatline":
				hud.chat_lines.append(["system", " ".join(a.slice(1))])
				hud.queue_redraw()
			"gm":
				Net.send("chat.send", {"ch": "local", "text": "/gm " + " ".join(a.slice(1))})
			"macro":
				var mb = UiRoot.instance.macro if UiRoot.instance != null else null
				if mb != null:
					match a[1]:
						"start": mb.start()
						"stop": mb.stop()
						"attack":
							var al = JSON.parse_string(" ".join(a.slice(2))) if a[2].begins_with("[") else null
							mb.set_list("attack", al if al is Array else [{"t": "skill", "id": a[2]}, {"t": "auto"}])
						"getcfg": print("JOBSRO macro cfg ", JSON.stringify(mb.serialize_macro()))
						"buffs":
							var bl = JSON.parse_string(" ".join(a.slice(2)))
							if bl is Array:
								mb.set_list("buffs", bl)
						"cfg":
							var cp = JSON.parse_string(" ".join(a.slice(2)))
							if cp is Dictionary:
								mb.set_config(cp)
					print("JOBSRO macro ", JSON.stringify({"running": mb.e != null, "rr": mb.e.get("rr", "") if mb.e != null else "", 
						"phase": mb.e.get("phase", "") if mb.e != null else "", "x": self_ent.bx, "z": self_ent.bz, "dead": self_ent.dead, 
						"sys": mb.sys_log.slice(-4), "status": mb.get("status")}))
			"fstatus":
				var sb = load("res://scripts/fx/buff_fx.gd").instance
				if sb != null:
					if a[2] == "on":
						sb.set_statuses(self_id, [{"code": a[1]}], [])
					else:
						sb.set_statuses(self_id, [], [{"code": a[1], "reason": a[3] if a.size() > 3 else "expired"}])
			"mapzoom":
				var wmz = ui_root.win("world_map") if ui_root != null and ui_root.has_method("win") else null
				if wmz != null and wmz.visible:
					wmz._zoom_at(float(a[1]) if a.size() > 1 else 0.5, wmz._map_rect().get_center())
					print("JOBSRO mapzoom zoom %.2f zc %.3f icon %.1f css" % [wmz._zoom, wmz.p_aw_zc(), wmz.p_aw_size()])
			"drag":
				var p1: = Vector2(float(a[1]), float(a[2]))
				var p2: = Vector2(float(a[3]), float(a[4]))
				var dur: = float(a[5]) / 1000.0 if a.size() > 5 else 0.8
				var t0: = InputEventScreenTouch.new()
				t0.position = p1
				t0.pressed = true
				Input.parse_input_event(t0)
				for i in 12:
					var fr: = float(i + 1) / 12.0
					get_tree().create_timer(0.35 + dur * fr).timeout.connect( func():
						var dg: = InputEventScreenDrag.new()
						dg.position = p1.lerp(p2, fr)
						dg.relative = (p2 - p1) / 12.0
						Input.parse_input_event(dg))
				get_tree().create_timer(0.45 + dur).timeout.connect( func():
					var t1: = InputEventScreenTouch.new()
					t1.position = p2
					t1.pressed = false
					Input.parse_input_event(t1))
			"hwan":
				var bz = load("res://scripts/berserk.gd").instance
				if bz != null:
					if a.size() > 1 and a[1] == "on":
						bz.tap()
					print("JOBSRO hwan count %s max %s on %s" % [bz.count, bz.max_n, bz.on])
			"dntwin":
				load("res://scripts/fx/damage_numbers.gd").p_twin_on = a.size() < 2 or a[1] == "on"
				print("JOBSRO dntwin ", load("res://scripts/fx/damage_numbers.gd").p_twin_on)
			"fxpool":
				if a.size() > 1:
					FxPlayer.pool_total_cap = int(a[1])
				print("JOBSRO fxpool cap %d %s" % [FxPlayer.pool_total_cap, JSON.stringify(FxPlayer.stats())])
			"errtexts":
				var ET = load("res://scripts/ui/err_toast.gd")
				for ln in FileAccess.get_file_as_string("user://errkeys.txt").split("""
""", false):
					var k: = ln.strip_edges()
					var cd: = k if k.begins_with("ERR_") else ""
					var ky: = k if k.begins_with("err.") else ""
					print("JOBSRO errtext %s | %s | %s" % [k, "skip" if ET.skipped(cd, ky, "", null) else "", ET.text_of(cd, ky)])
			"fxhit":
				var he = ents.get(int(a[1]))
				var hh = SkillFx.hit(he, "res://assets/fx/effects/hiteffect/%s.json" % a[2], 800.0, Vector3.ZERO) if he != null else null
				var hi = hh.inst if hh != null else null
				print("JOBSRO fxhit ent=%s inst=%s pend=%s active=%d root_in_tree=%s end=%s" % [str(he != null), str(hi != null), str(hh.pend != null) if hh != null else "-", 
					FxPlayer.active.size(), str(hi.root.is_inside_tree()) if hi != null else "-", str(hi.end_ms) if hi != null else "-"])
			"fxskillhit":
				var sh = ents.get(int(a[1]))
				var n0: = FxPlayer.active.size()
				SkillFx.skill_hit(sh, a[2], false, 0, self_ent)
				print("JOBSRO fxskillhit active %d -> %d pending %d fd %s" % [n0, FxPlayer.active.size(), FxPlayer._pending.size(), str(SkillFx.face_dir(self_ent, sh))])
				for ii in range(n0, FxPlayer.active.size()):
					var xi = FxPlayer.active[ii]
					var xr: Node3D = xi.root
					print("JOBSRO fxskillhit   %s parent=%s origin=%s scale=%s ent_at=%s visible=%s" % [str(xi.graph.path).get_file(), xr.get_parent().name, 
						str(xr.global_position), str(xr.global_basis.get_scale()), str(sh.global_position), str(xr.is_visible_in_tree())])
			"fxcull":
				FxPlayer.cull_offscreen = a[1] == "on"
				print("JOBSRO fxcull ", FxPlayer.cull_offscreen, " skipped_last ", FxPlayer.skipped_last)
			"fxat":
				var fe = ents.get(int(a[1]))
				var fpath: String = ("res://assets/fx/effects/%s.json" % a[2]) if a[2].contains("/") else ("res://assets/fx/effects/hiteffect/%s.json" % a[2])
				var fh: Vector3 = Vector3(0, SkillFx.hit_height(fe), 0)
				match a[3]:
					"world":
						FxPlayer.play(fpath, SkillFx.world3d(fe), {"offset": fe.global_position + fh, "duration_ms": 800.0, "loop": false, "frame": FxPlayer.Frame.WORLD})
					"entity":
						FxPlayer.play(fpath, fe, {"offset": fh, "duration_ms": 800.0, "loop": false, "frame": FxPlayer.Frame.ENTITY})
					_:
						SkillFx.hit(fe, fpath, 800.0, SkillFx.face_dir(self_ent, fe))
				print("JOBSRO fxat ", a[3], " active ", FxPlayer.active.size())
			"fx2live":
				var FXE = load("res://scripts/fx2/fx2_effect.gd")
				var old: = 0
				for nd in get_tree().get_nodes_in_group(&"fx2_live"):
					if is_instance_valid(nd) and not nd.killed and nd.fx != null and nd.fx.hold and float(nd.age_ms) > 30000.0:
						old += 1
						print("JOBSRO fx2live held %s age %.0f s at %s owner %s" % [str(nd.efp_name), float(nd.age_ms) / 1000.0, 
							str(nd.global_position), str(nd.owner_ent.name) if nd.owner_ent != null and is_instance_valid(nd.owner_ent) else "-"])
				print("JOBSRO fx2live nodes %d, held > 30 s %d, orphan kills %d" % [int(FXE.p_live_n), old, int(FXE.p_orphan_kills)])
			"fxdump":
				for inst in FxPlayer.active:
					var r3 = inst.root
					print("JOBSRO fxdump %s parent=%s pos=%s el=%.0f end=%.0f loop=%s alive=%s" % [str(inst.graph.path).get_file() if inst.graph else "?", 
						(r3.get_parent().name if r3 != null and is_instance_valid(r3) and r3.get_parent() != null else "-"), 
						(str(r3.global_position) if r3 != null and is_instance_valid(r3) and r3.is_inside_tree() else "-"), inst.elapsed_ms, inst.end_ms, str(inst.loop), str(inst.alive)])
			"remotelog":
				load("res://scripts/entity.gd").p19c_debug = a.size() > 1 and a[1] == "on"
				P_MOVE_METRICS.on = a.size() > 1 and a[1] == "on"
				FxPlayer.p_fx_on = P_MOVE_METRICS.on
				P_MOVE_METRICS.reset(float(Time.get_ticks_msec()))
				print("JOBSRO remotelog ", load("res://scripts/entity.gd").p19c_debug)
			"p6cap":
				var p6e = load("res://scripts/entity.gd")
				p6e.p6_cap = clampf(float(a[1]), 1.0, 4.0) if a.size() > 1 else p6e.P6_MAX
				print("JOBSRO p6cap ", p6e.p6_cap)
			"potcd":
				var mp_ = UiRoot.instance.macro if UiRoot.instance != null else null
				if mp_ != null:
					print("JOBSRO potcd ", mp_.item_cd, " snow ", int(mp_._snow()), " toast ", UiRoot.instance._toast)
			"diag":
				var dbn = get_node("/root/Bench")
				dbn.set("p_verbose", a.size() > 1 and a[1] == "on")
				p_diag_measure(bool(dbn.get("p_verbose")))
			"lsuser":
				p_lsuser(a[1] if a.size() > 1 else "")
			"zonestat":
				p_zonestat()
			"dupstat":
				print(p_dupstat_line())
			"objstat":
				p66_objstat()
			"statsz":
				p_statsz()
			"partycards":
				var pw = ui_root.windows.get("party") if ui_root != null else null
				var fr = pw.get("frames") if pw != null else null
				if fr != null:
					for h in fr._hits:
						if str(h[1]).begins_with("card:"):
							var eid: = int(str(h[1]).substr(5))
							var r: Rect2 = h[0]
							r.position += (fr as Control).global_position
							print("JOBSRO partycard %d dead %s rect %d %d %d %d" % [eid, str(ents[eid].dead) if ents.has(eid) else "-", 
								int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y)])
				print("JOBSRO partycards target %d" % target_id)
			"bufftips":
				var tp = ui_root.get("top") if ui_root != null else null
				if tp != null and tp.get("buffs") is Array:
					for bb in tp.buffs:
						if bb is Dictionary and bb.get("tip") is Dictionary:
							print("JOBSRO bufftip %s | %s | %s" % [str(bb.get("gid", "")), str(bb.tip.get("name", "")), " / ".join(PackedStringArray(bb.tip.get("lines", []).map( func(x): return str(x))))])
				for rb in ui_root.self_buffs:
					if rb is Dictionary and str(rb.get("groupId", "")) == "item:devil_spirit":
						print("JOBSRO bufftip raw devil row %s" % JSON.stringify(rb))
			"reach":
				print("JOBSRO reach %d %s" % [p74_in_reach(a[1], target_id), _p74_dbg])
			"known":
				var kg: = {}
				for k in self_info.get("knownSkills", []):
					var kid: = str(k.get("id", "")) if k is Dictionary else str(k)
					var gg: = p68_group_of(kid)
					if a.size() < 2 or gg.begins_with(a[1]):
						kg[gg] = maxi(int(kg.get(gg, 0)), int(kid.substr(gg.length() + 1)) if kid.length() > gg.length() + 1 and kid.substr(gg.length() + 1).is_valid_int() else 0)
				print("JOBSRO known %s" % JSON.stringify(kg))
			"p68state":
				p68_state()
			"chswitch":
				if ui_root != null:
					ui_root._switch_channel(int(a[1]))
			"zlift":
				var jcz = load("res://scripts/jobs/job_client.gd").instance
				var zz = jcz.get_node_or_null("ZealotZone") if jcz != null else null
				if zz != null and a.size() > 1:
					zz.p123_set(float(a[1]))
					print("JOBSRO zlift ", zz.lift)
			"rxlog":
				p23x_rx_types = Array(a[1].split(","))
				p23x_rx_n = int(a[2]) if a.size() > 2 else 30
			"tgtenemy":
				p23c_shortcut("enemy")
			"tgtsupport":
				p23c_shortcut("support")
				print("JOBSRO tgtsupport leader_target %d -> target %d" % [p211_leader_target, target_id])
			"p310icons":
				var p310_bf = load("res://scripts/fx/buff_fx.gd").instance
				var p310_gs: Array = p310_bf.buffs[int(a[1])].keys() if p310_bf != null and p310_bf.buffs.has(int(a[1])) else []
				print("JOBSRO p310icons %s groups %s icons %d" % [a[1], str(p310_gs), ui_root.p310_target_icons(int(a[1]), p310_gs, false).size()])
			"p311check":
				var p311_pw = ui_root.win("party") if ui_root != null and ui_root.has_method("win") else (ui_root.windows.get("party") if ui_root != null else null)
				var p311_res: = "FAIL no party window"
				if p311_pw != null:
					p311_res = "FAIL no member"
					for p311_m in p311_pw.members():
						if p311_m is Dictionary and str(p311_m.get("name", "")) == a[1]:
							var p311_v: Dictionary = p311_pw.member_vitals(p311_m)
							var p348_ok: = bool(p311_v.get("unknown", false)) if a[2] == "U" else (absf(float(p311_v.hp_pct) - float(a[2])) <= 1.0 and not bool(p311_v.get("unknown", false)))
							p311_res = ("PASS" if p348_ok else "FAIL") + " hp %.1f%% (want %s) visible %s" % [float(p311_v.hp_pct), a[2], str(p311_v.visible)]
				print("JOBSRO p311check %s %s" % [a[1], p311_res])
			"p351check":
				p351_check()
			"p353check":
				var p353_pw = ui_root.win("party") if ui_root != null and ui_root.has_method("win") else null
				var p353_res: = "FAIL no party window / frames"
				if p353_pw != null and p353_pw.get("frames") != null:
					p353_res = "FAIL no member"
					for p353_m in p353_pw.members():
						if p353_m is Dictionary and str(p353_m.get("name", "")) == a[1]:
							var p353_v: Dictionary = p353_pw.member_vitals(p353_m)
							var p353_only: bool = p353_pw.frames.p353_ch_only(p353_m, p353_v)
							var p353_ok: bool = (p353_only if a[2] == "chonly" else ( not p353_only and p353_pw.frames.p353_tag(p353_m, p353_v) != ""))
							p353_res = ("PASS" if p353_ok else "FAIL") + " chonly %s tag '%s' hp %.0f%%" % [str(p353_only), p353_pw.frames.p353_tag(p353_m, p353_v), float(p353_v.hp_pct)]
				print("JOBSRO p353check %s %s" % [a[1], p353_res])
			"p357check":
				p357_check(a[1] if a.size() > 1 else "sword_smash_a", a.size() > 2 and a[2] == "keep")
			"partydump":
				for p211_pm in (ui_root.party_members if ui_root != null else []):
					if p211_pm is Dictionary:
						print("JOBSRO partydump %s ch=%s online=%s zone=%s x=%s z=%s ent=%s" % [str(p211_pm.get("name")), str(p211_pm.get("channel")), 
							str(p211_pm.get("online")), str(p211_pm.get("zoneId")), str(p211_pm.get("x")), str(p211_pm.get("z")), str(p211_pm.get("entityId"))])
			"slot":
				_on_hud_slot(int(a[1]), int(a[2]), int(a[3]))
			"hudcd":
				print("JOBSRO hudcd ", hud.cooldowns, " items ", hud._cd_items(18).size(), " vis ", hud.vis, " bridge ", hud.bridge, " e ", hud.skills.values().map( func(x): return x.get("entry")))
			"taction":
				Net.send("taction.teleport", {"presetId": a[1]})
			"frame":
				var fj = JSON.parse_string(" ".join(a.slice(2)))
				Net.frame.emit(a[1], fj if fj is Dictionary else {})
			"send":
				var js = JSON.parse_string(" ".join(a.slice(2)))
				Net.send(a[1], js if js is Dictionary else {})
			"ammorebuy":
				var mbx = ui_root.macro if ui_root != null else null
				if mbx != null:
					print("JOBSRO ammorebuy ", mbx._ammo_rebuy(mbx._ammo_need()))
			"unequip":
				if str(a[1]) == "0":
					p59_manual_weapon()
				Net.send("inv.move", {"from": {"c": "equip", "i": int(a[1])}, "to": {"c": "bag", "i": int(a[2])}})
			"hidelogin":
				if login_flow != null and login_flow.get("layer") != null:
					login_flow.layer.visible = false
					if login_flow.get("stage") != null:
						login_flow.stage.stop()
					get_viewport().disable_3d = false
			"sky":
				if env_ctl != null and env_ctl.sky != null:
					env_ctl.sky.visible = a.size() < 2 or a[1] == "on"
			"envres":
				var we: WorldEnvironment = null
				for c in get_children():
					if c is WorldEnvironment:
						we = c
				if we != null:
					we.environment = world_env if (a.size() < 2 or a[1] == "on") else null
			"envtick":
				if env_ctl != null:
					env_ctl.set_process(a.size() < 2 or a[1] == "on")
			"envdump":
				if env_ctl != null:
					print("JOBSRO envdump ", env_ctl.snapshot())
				print("JOBSRO envdump we fog ", world_env.fog_enabled, " ", world_env.fog_depth_begin, "..", world_env.fog_depth_end, 
					" bg ", world_env.background_color, " amb ", world_env.ambient_light_color, " x", world_env.ambient_light_energy)
				print("JOBSRO envdump sun ", sun.visible, " basis ", sun.basis, " col ", sun.light_color, " x", sun.light_energy)
				print("JOBSRO envdump cam ", cam.global_transform, " near ", cam.near, " far ", cam.far, " fov ", cam.fov, 
					" scale3d ", get_viewport().scaling_3d_scale, " dbg ", get_viewport().debug_draw)
				var tm: ShaderMaterial = terrain.material()
				print("JOBSRO envdump terrain fog ", tm.get_shader_parameter("u_fog_range"), " sun ", tm.get_shader_parameter("u_sun_dir"), 
					" tf ", tm.get_shader_parameter("u_terrain_factor"))
			"vmem":
				print("JOBSRO vmem total %d MB tex %d MB buf %d MB" % [
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) >> 20, 
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) >> 20, 
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) >> 20])
			"probe":
				var old_p: = cam.get_node_or_null("DbgProbe")
				if old_p != null:
					old_p.free()
				if a.size() < 2 or a[1] != "off":
					var bx: = MeshInstance3D.new()
					bx.name = "DbgProbe"
					var bm: = BoxMesh.new()
					bm.size = Vector3(1.5, 1.5, 1.5)
					bx.mesh = bm
					var sm: = StandardMaterial3D.new()
					sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					sm.albedo_color = Color(1, 0, 0)
					sm.no_depth_test = a.size() > 1 and a[1] == "nodepth"
					bx.material_override = sm
					bx.position = Vector3(0, 0, -6)
					cam.add_child(bx)
			"equiplist":
				var el: = []
				if self_ent != null and self_ent.chr != null:
					for sl in self_ent.chr._equipped:
						el.append("%s:%s" % [sl, self_ent.chr._equipped[sl]])
				print("JOBSRO equiplist ", " ".join(el))
			"mountuse":
				for i in bag.size():
					if bag[i] is Dictionary and str(bag[i].get("itemId", "")).contains(a[1] if a.size() > 1 else "horse"):
						print("JOBSRO mountuse ", bag[i].itemId, " bag ", i)
						Net.send("mount.use", {"bagSlot": i})
						break
			"fakearena":
				var fa_st: = a[1] if a.size() > 1 else "queued"
				var fa_w = load("res://scripts/ui/arena_window.gd").instance
				if fa_w == null:
					print("JOBSRO fakearena: no arena window")
					return
				var fa_now: = float(Net.server_now()) if Net.has_method("server_now") else Time.get_unix_time_from_system() * 1000.0
				match fa_st:
					"queued": fa_w.on_frame("event.queue", {"id": "arena_1v1", "state": "registered", "queued": true, "count": 3})
					"idle": fa_w.on_frame("event.queue", {"id": "arena_1v1", "state": "unregistered", "queued": false, "count": 2})
					"countdown":
						fa_w.on_frame("event.transfer", {"channel": 10, "eventId": "arena_1v1", "room": 1})
						fa_w.on_frame("event.event", {"type": "countdown", "endsAt": fa_now + (float(a[2]) if a.size() > 2 else 10.0) * 1000.0})
					"paused": fa_w.on_frame("event.event", {"type": "countdown_paused"})
					"fight": fa_w.on_frame("event.match", {"state": "running", "phase": "fight", "you": {"team": "red"}, 
						"teams": [{"team": "red", "members": [{"charId": "me", "name": "Me", "level": 80, "hpPct": 100}]}, 
							{"team": "blue", "members": [{"charId": "c9", "name": "Tester", "level": 80, "hpPct": 100}]}]})
					"result": fa_w.on_frame("arena.result", {"you": a[2] if a.size() > 2 else "win", "reason": "", "opponent": {"name": "Tester", "level": 80}, 
						"points": 1215, "delta": 15})
			"bagfind":
				var bf_hits: = []
				for i in bag.size():
					if bag[i] is Dictionary and str(bag[i].get("itemId", "")).to_lower().contains(a[1].to_lower() if a.size() > 1 else ""):
						bf_hits.append("%d:%s" % [i, bag[i].get("itemId", "")])
				print("JOBSRO bagfind ", " ".join(bf_hits))
			"baglist":
				var names: = []
				for i in bag.size():
					if bag[i] is Dictionary:
						names.append("%d:%s" % [i, bag[i].get("itemId", "")])
				print("JOBSRO bag ", " ".join(names))
			"cast":
				Net.send("skill.cast", _cast_msg(a[1], int(a[2]) if a.size() > 2 else -1))
			"animtrace":
				_at = {"id": self_id if a[1] == "self" else int(a[1]), "until": Time.get_ticks_msec() + float(a[2]) * 1000.0, "t0": Time.get_ticks_msec(), "log": [], "last": ""}
			"tdebug":
				terrain.material().set_shader_parameter("debug_mode", int(a[1]))
			"fog":
				world_env.fog_enabled = a[1] == "on"
			"view":
				env_ctl.set_view_level(int(a[1]))
			"lightmaps":
				print("JOBSRO lightmaps ", a[1] if a.size() > 1 else "on", " materials ", load("res://scripts/statics.gd").p305_set(a.size() < 2 or a[1] == "on"))
			"sroglow":
				if p300_glow != null and is_instance_valid(p300_glow):
					p300_glow.detach()
					p300_glow = null
				var p300_cam: = get_viewport().get_camera_3d()
				if a.size() > 1 and a[1] == "on" and p300_cam != null:
					p300_glow = load("res://scripts/post/sro_glow_layer.gd").new()
					add_child(p300_glow)
					p300_glow.attach(p300_cam)
				print("JOBSRO sroglow ", p300_glow != null)
			"p296gamma":
				env_ctl.get_script().p296_gamma = a[1] == "on"
				env_ctl.force_next()
			"p297k":
				env_ctl.p297_k_amb = float(a[1])
				env_ctl.p297_k_diff = float(a[2])
				if a.size() > 3:
					env_ctl.p297_on = a[3] == "on"
				env_ctl.force_next()
				print("JOBSRO p297k ", env_ctl.p297_k_amb, " ", env_ctl.p297_k_diff, " ", env_ctl.p297_on)
			"time":
				var p296_v: = -1.0 if a.size() < 2 or a[1] == "off" else float(a[1])
				env_ctl.override_time = p296_v if p296_v >= 0.0 and p296_v <= 1.0 and a[1].contains(".") else -1.0
				env_ctl.p296_hour = fposmod(p296_v, 24.0) if env_ctl.override_time < 0.0 and p296_v >= 0.0 else -1.0
				env_ctl.force_next()
				print("JOBSRO time t %.3f hour %.2f night %s" % [env_ctl.p296_t(env_ctl.p296_game_hour()), env_ctl.p296_game_hour(), env_ctl.p296_t(env_ctl.p296_game_hour()) < 0.25 or env_ctl.p296_t(env_ctl.p296_game_hour()) > 0.75])
			"camdump":
				print("JOBSRO cam ", cam.global_position, " -> ", cam.target.global_position if cam.target else null, " far ", cam.far, " fog ", world_env.fog_enabled)
			"scale":
				get_viewport().scaling_3d_scale = float(a[1])
			"animmute":
				p_anim_mute(a.size() < 2 or a[1] == "on")
			"nanim":
				var ANS = load("res://scripts/anim_native.gd")
				if a.size() > 1 and a[1] != "stat":
					ANS.set_enabled(a[1] == "on")
				print("JOBSRO nanim enabled %s ok %s stats %s" % [str(ANS.enabled), str(ANS.ok), JSON.stringify(ANS.stats)])
			"scalemode":
				var svp: = get_viewport()
				svp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if a.size() > 1 and a[1] == "fsr" else Viewport.SCALING_3D_MODE_BILINEAR
				if a.size() > 2:
					svp.fsr_sharpness = float(a[2])
				print("JOBSRO scalemode %s sharpness %.2f scale %.2f renderer %s" % [str(svp.scaling_3d_mode), svp.fsr_sharpness, svp.scaling_3d_scale, RenderingServer.get_current_rendering_method()])
			"ui":
				ui.visible = a.size() < 2 or a[1] == "on"
			"topui":
				if ui_root != null and ui_root.get("top") != null:
					ui_root.top.visible = a.size() < 2 or a[1] == "on"
			"diag":
				var on: = a.size() < 3 or a[2] == "on"
				for id in ents:
					var e: Node3D = ents[id]
					match a[1]:
						"anim":
							var ap: AnimationPlayer = e.chr.anim if e.chr else e.mob_anim
							if ap:
								ap.active = on
						"labels":
							e.label.visible = on
						"entproc":
							if id != self_id:
								e.set_process(on)
						"hide":
							e.visible = on
				print("JOBSRO diag ", a[1], " ", on)
			"quit":
				var qb = get_node_or_null("/root/Bench")
				if qb != null and qb.has_method("p20j_event"):
					qb.p20j_event("dev command quit")
				if OS.get_name() == "Windows" and qb != null and qb.has_method("p20k_exit"):
					qb.p20k_exit(false)
				elif qb != null and qb.has_method("p_quit"):
					qb.p_quit()
				else:
					get_tree().quit()
			"enterchar":
				if login_flow != null:
					for c in login_flow.chars:
						if str(c.get("name", "")) == a[1]:
							login_flow.enter_world(c)
					print("JOBSRO enterchar %s of %s" % [a[1], str(login_flow.chars.map( func(c): return "%s/%s" % [str(c.get("name", "")), str(c.get("race", ""))]))])
			"status":
				print("JOBSRO status ", JSON.stringify({"online": online, "zone": zone_id, "self": self_id, 
					"x": self_ent.bx, "z": self_ent.bz, "y": self_ent.by, "loaded": zone_loaded, "ents": ents.size(), "hp": hp, "mp": mp, 
					"frames": Net.frames_in, "bytes": Net.bytes_in, "rtt": Net.rtt_ms, "skill": known_skill, 
					"missingStatics": statics.missing.keys(), "loading": _loading, "pendStatics": statics.pending(), 
					"pendTerrain": terrain.pending(), "hud": hud.visible, "locked": _self_locked(), "t": Time.get_ticks_msec()}))
		return


var _labtr: = {}


var ctl_on: = false

func _ctl(ev: String, s: String) -> void :
	if ctl_on:
		print("JOBSRO_CTL %d %s %s" % [int(_now()), ev, s])


func _ctl_if(a: int, b: int, ev: String, s: String) -> void :
	if ctl_on and (a == self_id or b == self_id or (target_id >= 0 and (a == target_id or b == target_id))):
		print("JOBSRO_CTL %d %s %s" % [int(_now()), ev, s])





var _pend_hits: = {}
var _pend_ehp: = {}


func _hit_in(d: Dictionary) -> float:
	if d.get("st") == null or d.get("hitMs") == null or float(Net.server_time0) <= 0.0:
		return -1000000000.0
	return float(d.st) + float(d.hitMs) - float(Net.server_now())

func _offs_at_server_hit(d: Dictionary, offs: Array) -> Array:
	var hl: = _hit_in(d)
	if hl < -100000000.0 or offs.is_empty():
		return offs



	var delta: = maxf(0.0, maxf(0.0, hl) - float(offs[0]))
	var out: Array = []
	for o in offs:
		out.append(maxf(0.0, float(o) + delta))
	return out

func _release_pending_hit(dst: int) -> void :
	var n: = int(_pend_hits.get(dst, 0)) - 1
	if n > 0:
		_pend_hits[dst] = n
		return
	_pend_hits.erase(dst)
	var h = _pend_ehp.get(dst)
	if h != null:
		_pend_ehp.erase(dst)
		if ents.has(dst):
			ents[dst].set_hp(float(h[0]), float(h[1]))

const SOFT_U: = 3.0
const SOFT_SNAP_U: = 30.0

func _p14_ready() -> void :
	Net.pos_provider = func(): return Vector2(self_ent.bx + mv_corr.x, self_ent.bz + mv_corr.y) if self_ent != null else null
	Net.p_mv_act_fn = mv_stamp_act

func _skg() -> Dictionary:
	if SKILLG.is_empty():
		SKILLG = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_groups.json"))
	return SKILLG


func _live_target() -> int:
	if target_id >= 0 and ents.has(target_id) and ents[target_id].dead:
		return -1
	return target_id







var _pred_hits: = {}

func _predict_impacts(src: int, key: String, sid: String, tid: int) -> void :
	if tid < 0 or tid == src or not ents.has(tid) or not ents.has(src):
		return
	var g = _dy.get(key)
	if g == null or (g.hits as Array).is_empty():
		return
	var grp: = SkillFx.group_of_skill(sid)
	if SkillFx.group(grp).is_empty():
		return
	if _pred_hits.size() > 256:
		p_pred_prune()
	var hits: Array = g.hits
	for i in hits.size():
		var at: = float(hits[i])
		_pred_hits["%d|%d|%s|%d" % [src, tid, grp, i]] = at + 4000.0
		var pkey: = "%d|%d|%s|%d" % [src, tid, grp, i]
		_gate_at(at, func():
			var fl: = str(p_pred_flag.get(pkey, ""))
			p_pred_flag.erase(pkey)
			p_pred_fired[pkey] = true
			if fl == "miss":
				return
			var t = ents.get(tid)
			if t == null or t.dead:
				return
			var s = ents.get(src)
			SkillFx.skill_hit(t, sid, fl == "crit", i, s)
			audio.skill_hit(t, grp, s)
			if SkillFx.log_timing:
				print("JOBSRO skill impact predicted t=%d %s idx %d dst %d" % [_now(), sid, i, tid]))


func _set_level(d: Dictionary) -> void :
	if d.get("level") == null:
		return
	var lv: = int(d.level)
	if lv <= 0 or lv == hud.level:
		return
	hud.level = lv
	self_info["level"] = lv
	hud.queue_redraw()


func _p18l_resume_ready() -> void :
	if int(Net.get("_p18l_resume_ms")) <= 0:
		return
	if self_ent == null:
		return
	var n: = Time.get_ticks_msec() - int(Net._p18l_resume_ms)
	Net._p18l_resume_ms = 0
	if p_still_covered():
		print("resume: world.ready waits for the loading screen (%d ms)" % n)
		return
	_send_world_ready()
	print("resume: ready sent after %d ms" % n)


func _dmg_mine(d: Dictionary) -> bool:
	return int(d.get("src", -1)) == self_id and int(d.get("dst", -1)) != self_id



func _dmg_from_hp(e: Node3D, d: Dictionary, mine: bool) -> int:
	var dmg: = 0
	if d.get("_hpBefore") != null and d.get("dstHp") != null:
		dmg = int(roundf(float(d._hpBefore) - _num(d.dstHp, float(d._hpBefore))))
	if mine and Time.get_ticks_msec() > int(Engine.get_meta(&"jobsro_dmg0_log", 0)):
		Engine.set_meta(&"jobsro_dmg0_log", Time.get_ticks_msec() + 5000)
		var raw: = d.duplicate()
		raw.erase("_hpBefore")
		print("JOBSRO dmg0 shown %d from hp %s -> %s event %s" % [dmg, str(d.get("_hpBefore")), str(d.get("dstHp")), JSON.stringify(raw)])
	return dmg





func _p19e_focus(c: Control) -> void :
	if OS.get_name() != "Android" or c == null:
		return
	_p19e_show.call_deferred(c)

func _p19e_show(c: Control) -> void :
	if not is_instance_valid(c) or not c.has_focus():
		return
	if c is LineEdit:
		var le: LineEdit = c
		if le.editable and le.virtual_keyboard_enabled:
			DisplayServer.virtual_keyboard_show(le.text, le.get_global_rect(), int(le.virtual_keyboard_type) as DisplayServer.VirtualKeyboardType, 
				le.max_length if le.max_length > 0 else -1, le.caret_column, le.caret_column)
	elif c is TextEdit:
		var te: TextEdit = c
		if te.editable:
			DisplayServer.virtual_keyboard_show(te.text, te.get_global_rect(), DisplayServer.KEYBOARD_TYPE_MULTILINE)

func _p19e_retap(pos: Vector2) -> void :
	var f: = get_viewport().gui_get_focus_owner()
	if f != null and (f is LineEdit or f is TextEdit) and f.get_global_rect().has_point(pos):
		_p19e_show.call_deferred(f)




const P19R_BATCH: = 40
var _p19r_backlog: Array = []
var _p19r_draining: = false
var _p19r_revive_layer: CanvasLayer = null

func _p19r_build_revive() -> void :
	_p19r_revive_layer = CanvasLayer.new()
	_p19r_revive_layer.layer = 45
	add_child(_p19r_revive_layer)
	var rv = load("res://scripts/ui/revive_prompt.gd").new()
	rv.main = self
	_p19r_revive_layer.add_child(rv)

func _p19r_drain() -> void :
	if _p19r_backlog.is_empty() or _p19r_draining:
		return
	_p19r_draining = true
	var n: = 0
	while not _p19r_backlog.is_empty() and n < P19R_BATCH and _zsw.is_empty() and _p394_q.is_empty():
		var f: Array = _p19r_backlog.pop_front()
		_on_frame(str(f[0]), f[1])
		n += 1
	_p19r_draining = false



func _p19r_in_place(old, d: Dictionary) -> bool:
	var k: = str(d.get("kind", ""))
	if old == null or not is_instance_valid(old) or k == "" or k == "player" or k == "ground_item":
		return false
	if str(old.kind) != k or str(old.model_key) != str(d.get("modelKey", "")):
		return false
	if d.has("dead") and bool(d.dead) != bool(old.dead):
		old.set_dead(bool(d.dead))
	var tp: = {"id": int(d.id), "x": d.get("x", old.bx), "z": d.get("z", old.bz)}
	if d.get("y") != null:
		tp.y = d.y
	if d.get("rotY") != null:
		tp.rotY = d.rotY
	old.on_teleport(tp)
	if d.get("hp") != null:
		old.set_hp(float(d.hp), maxf(1.0, float(d.get("maxHp", old.max_hp))))
	return true



func _p19r_self_pets(d: Dictionary) -> void :
	var zs = d.get("self")
	if not (zs is Dictionary) or not (zs.get("pets") is Array):
		return
	var n: = 0
	for p in zs.pets:
		if p is Dictionary and p.get("id") != null and p.get("x") != null and p.get("z") != null and int(p.id) != self_id:
			_add_entity(p)
			p214_pets[int(p.id)] = "zone"
			n += 1
	print("JOBSRO zone.init self.pets %d, placed %d%s" % [zs.pets.size(), n, 
		"" if n > 0 or zs.pets.is_empty() else " (no entity fields: %s)" % str((zs.pets[0] as Dictionary).keys() if zs.pets[0] is Dictionary else zs.pets[0])])



func _p19r_revive_tid(gid: String, tid: int) -> int:
	if str(_skg().get(gid, {}).get("kind", "")) != "revive":
		return tid
	if target_id >= 0 and target_id != self_id and ents.has(target_id) and str(ents[target_id].kind) == "player" and bool(ents[target_id].dead):
		return target_id
	if p343_pick_ok():
		return p343_rev_pick
	if tid >= 0 and ents.has(tid) and bool(ents[tid].dead):
		return tid
	return -1


const P19R_KINDS: = ["player", "monster", "npc", "ground_item"]
func _p19r_petlog(d: Dictionary) -> void :
	for a in d.get("add", []):
		if a is Dictionary and not (str(a.get("kind", "")) in P19R_KINDS):
			print("JOBSRO petdelta add %s (present %s)" % [JSON.stringify(a).left(400), str(ents.has(int(a.get("id", -1))))])
	for id in d.get("rem", []):
		var e = ents.get(int(id))
		if e != null and not (str(e.kind) in P19R_KINDS):
			print("JOBSRO petdelta rem %d kind %s model %s (add in same delta: %s)" % [int(id), str(e.kind), str(e.model_key), 
				str(d.get("add", []).any( func(a): return a is Dictionary and int(a.get("id", -2)) == int(id)))])



func _p19r_ws_transfer(d: Dictionary) -> void :
	print("JOBSRO zone.transfer ws -> %s zone %s" % [str(d.wsUrl), str(d.get("zoneId", ""))])
	Net.intentional = true
	if Net.ws != null:
		Net.ws.close(1000, "zone transfer")
	var url: = str(d.wsUrl) if d.get("wsUrl") != null else str(Net.get("_ws_url"))
	Net.open_ws(url, str(d.ticket))




const P19R_KICK_TEXT: = {"kick.event_end": "The event has ended - returning to town."}
func _p19r_kick(d: Dictionary) -> void :
	var reason: = str(d.get("reason", ""))
	var key: = "kick." + reason
	var txt: = ""
	var fmt = load("res://scripts/ui/chat_format.gd")
	if fmt.has_key(key):
		txt = fmt.tr_key(key, {})
	if txt == "" and P19R_KICK_TEXT.has(key):
		txt = str(P19R_KICK_TEXT[key])
	if txt != "" and ui_root != null:
		ui_root.toast(txt, 4.0)
	if reason != "event_end":
		return
	var t0: = Time.get_ticks_msec()
	await get_tree().create_timer(2.5).timeout
	var evc = load("res://scripts/event_ctf.gd").instance
	if evc != null and int(evc.get("_p19r_xfer_at")) >= t0 - 1000:
		return
	var home: = int(Net.get_meta("event_home_channel", 0)) if Net.has_meta("event_home_channel") else 0
	print("JOBSRO kick event_end: no transfer - home channel %d" % home)
	if home > 0 and ui_root != null:
		Net.remove_meta("event_home_channel")
		Net.p19r_transfer(home)
		ui_root._switch_channel(home)



func _p19w_notice(d: Dictionary) -> void :
	var txt: = str(d.get("text", d.get("message", d.get("msg", ""))))
	if txt == "" and d.get("key") != null:
		var fm = load("res://scripts/ui/chat_format.gd")
		txt = fm.tr_key(str(d.key), fm.resolve(d.get("params", {})))
	if txt == "":
		print("JOBSRO notice.broadcast without text: %s" % JSON.stringify(d).left(200))
		return
	var evc = load("res://scripts/event_ctf.gd").instance
	if load("res://scripts/ui/orig_notice.gd").say(txt, p405_notice_type(d, txt)):
		pass
	elif evc != null and evc.get("hud") != null and evc.hud.visible:
		evc.banner(txt)
	elif ui_root != null:
		ui_root.toast(txt, 5.0)
	if ui_root != null:
		var cw = ui_root.win("chat") if ui_root.has_method("win") else null
		if cw != null and cw.has_method("on_frame"):
			cw.on_frame("chat.recv", {"ch": "notice", "from": "", "text": txt})


const P20I_EXT_CMD: = "/sdcard/Android/data/com.forumshare.game.staging/files/cmd.txt"


func _exit_tree() -> void :
	var b = get_node_or_null("/root/Bench")
	if b != null and b.has_method("p20zf_crumb"):
		b.p20zf_crumb("RELOAD old world exit begin")
	if b != null and b.has_method("p20j_event"):
		b.p20j_event("main scene exit tree")
	p156_net_unhook()


var _p20q_mount_note: = 0

func _p20q_mount_block() -> bool:
	if self_ent == null or str(self_ent.get("mount_key")) == "":
		return false
	if Time.get_ticks_msec() - _p20q_mount_note > 2500 and ui_root != null and ui_root.has_method("toast"):
		_p20q_mount_note = Time.get_ticks_msec()
		ui_root.toast("You cannot attack while riding - dismount first.")
	return true


func _p20r_reset_done(d: Dictionary) -> void :
	var op: = str(d.get("op", ""))
	var msg: = ""
	if op == "mastery":
		_p20r_drop_skills()
		msg = "Masteries reset - %s SP returned. Choose your character to continue." % str(int(d.get("sp", 0)))
	else:
		msg = "Stats reset - %s points returned. Choose your character to continue." % str(int(d.get("statPoints", 0)))
	print("JOBSRO item.reset.done %s -> character select" % op)
	Net.p20r_to_select(msg)


func _p20r_drop_skills() -> void :
	var hb: Dictionary = hotbar if hotbar is Dictionary else {}
	var pages = hb.get("pages", [])
	var n: = 0
	if pages is Array:
		for pi in (pages as Array).size():
			var pg = pages[pi]
			if not (pg is Array):
				continue
			for si in (pg as Array).size():
				var en = pg[si]
				if en is Dictionary and str(en.get("kind", "")) == "skill":
					pg[si] = null
					n += 1
	hotbar = hb
	_refresh_slots()
	if ui_root != null and ui_root.has_method("_hotbar_save"):
		ui_root._hotbar_save_at = 0.0
		ui_root._hotbar_save()
	var mb = ui_root.macro if ui_root != null else null
	if mb != null:
		if mb.running:
			mb.stop("sys.macro.end")
		mb.set_list("attack", (mb.cfg.attack as Array).filter( func(x): return str(x.get("t", "")) != "skill"))
		mb.set_list("buffs", (mb.cfg.buffs as Array).filter( func(x): return str(x.get("t", "")) != "skill"))
		mb.flush_saves()
	print("JOBSRO reset: %d skill slots cleared, macro lists cleaned" % n)


func _p20s_banner(d: Dictionary) -> void :
	var fm = load("res://scripts/ui/chat_format.gd")
	var txt: = str(fm.sys_text(d))
	var key: = str(d.get("key", ""))
	if txt == "" or not (str(d.get("display", "")) == "banner" or key.contains("gift") or txt.to_lower().begins_with("beta gift")):
		return
	var evc = load("res://scripts/event_ctf.gd").instance
	var p318_l: = txt.to_lower()
	var p318_ev: = p318_l.contains("capture the flag") or p318_l.contains("event") or p318_l.contains("registration") or p318_l.contains("survival") or p318_l.contains("tower")
	if load("res://scripts/ui/orig_notice.gd").say(txt, "quest" if p318_ev else "notice"):
		pass
	elif evc != null and evc.get("hud") != null and evc.hud.visible:
		evc.banner(txt)
	elif ui_root != null:
		ui_root.toast(txt, 6.0)
	print("JOBSRO banner notice %s: %s" % [key, txt.left(120)])


const P20V_ROOT_GROUPS: = ["cold_bingbyeok_", "fire_hwabyeok_"]

func _p20v_rooted() -> bool:
	var bl: Array = ui_root.self_buffs if ui_root != null and ui_root.get("self_buffs") is Array else []
	for b in bl:
		if not (b is Dictionary):
			continue
		var g: = str(b.get("groupId", ""))
		for p in P20V_ROOT_GROUPS:
			if g.begins_with(p):
				return true
	return false


var _p20x_last_sid: = {}

func _p20x_secondary_hit(e, s, d: Dictionary, src: int) -> void :
	var sid: = str(d.get("skillId", ""))
	if sid == "":
		sid = str(_p20x_last_sid.get(src, ""))
	if sid == "":
		return
	var crit: = bool(d.get("crit", false))
	var idx: = int(d.hitIndex) if d.get("hitIndex") != null else 0
	SkillFx.skill_hit(e, sid, crit, idx, s)
	audio.skill_hit(e, SkillFx.group_of_skill(sid), s)
	SkillFx.blood(e, e.anim != null and e.anim.down)
	if e.anim and _num(d.get("ko"), 0.0) <= 0.0:
		e.anim.play_hit(crit and not _p21_runs(e))
	if SkillFx.log_timing:
		print("JOBSRO skill hit shown (secondary) %s dst %d" % [sid, int(d.get("dst", -1))])


var _p20z_fire_anchor: = {}


var _p21_hit_started: = {}


func _p21_runs(e) -> bool:
	if e == null or str(e.get("kind")) != "player":
		return false
	if e == self_ent:
		return self_moving
	return bool(e.get("_p19c_mv"))





static var p21_pred: = true
var _p21_pred: = {}

func _p21_predict_swing(id: int) -> void :
	if not p21_pred or self_ent == null or self_ent.anim == null or self_ent.anim.riding or self_ent.anim.dead or p47_protected() or p49_cc_locked():
		return
	var t = ents.get(id)
	if t == null or t.dead or self_moving or _self_casting():
		return
	var now: = _now()
	if now < _self_swing_until or now < _self_down_until or now - _p21_last_windup < 2500.0:
		return
	if p24m_self_cc():
		return
	var wt: = _wt(self_id)
	if SkillFx.AUTO_SWING.has(wt) and not P42_RANGED:
		return
	var mb = load("res://scripts/macro.gd")
	mb._load_data()
	var reach: = float((mb.WRANGE as Dictionary).get(wt, mb.AUTO_RANGE))
	var m24t = ui_root.macro if ui_root != null else null
	if m24t != null and m24t.has_method("p24t_reach") and float(m24t.p24t_reach()) > 0.0:
		reach = float(m24t.p24t_reach())
	if Vector2(t.bx - self_ent.bx, t.bz - self_ent.bz).length() > reach:
		return
	_auto_swing(self_id, id, -1.0, true, false)
	_p21_pred = {"tid": id, "at": now}
	_ctl("pred", "swing tgt %d reach %.1f" % [id, reach])

func _p21_pred_take(tid: int) -> bool:
	if _p21_pred.is_empty():
		return false
	var ok: bool = int(_p21_pred.tid) == tid and _now() - float(_p21_pred.at) < 700.0
	_p21_pred = {}
	if ok:
		_ctl("pred", "kept tgt %d" % tid)
	return ok

func _p21_pred_cancel(why: String) -> void :
	if _p21_pred.is_empty():
		return
	_p21_pred = {}
	if self_ent != null and self_ent.anim != null:
		self_ent.anim.p21_cancel_swing()
	_ctl("pred", "cancel %s" % why)

func _p21_pred_tick() -> void :
	if _p21_pred.is_empty():
		return
	if self_moving:
		_p21_pred_cancel("moving")
	elif _now() - float(_p21_pred.at) >= 700.0:
		_p21_pred_cancel("no windup")
var _p21_last_windup: = -1000000000.0


static var p21d_ttl_ms: = 300000.0
var _p21d_next: = 0.0
var _p21d_first_frame: = false

func _p21d_tick() -> void :
	var now: = float(Time.get_ticks_msec())
	if not p21e_mem_trim:
		return
	if not _p21d_first_frame and zone_loaded != "" and _zsw.is_empty() and self_ent != null and online:
		_p21d_first_frame = true
		_p21d_crumb("world frame zone %s ents %d" % [zone_loaded, ents.size()])
	if now < _p21d_next:
		return
	_p21d_next = now + 30000.0
	var b = get_node_or_null("/root/Bench")
	var low: bool = b != null and b.has_method("p21d_low") and b.p21d_low()
	var ttl: = 30000.0 if low else p21d_ttl_ms
	var nc: int = CharacterScript.p21d_trim(ttl)
	var ne: int = EntityScript.p21d_trim(ttl)
	if nc + ne > 0:
		print("JOBSRO cache trim: %d gear + %d models dropped (unused %d s%s)" % [nc, ne, int(ttl / 1000.0), ", low memory" if low else ""])
		if b != null and b.has_method("p20zf_crumb") and low:
			b.p20zf_crumb("TRIM low memory gear %d models %d" % [nc, ne])

func _p21d_crumb(text: String) -> void :
	var b = get_node_or_null("/root/Bench")
	if b != null and b.has_method("p20zf_crumb"):
		b.p20zf_crumb(text)






static var p21e_mem_trim: = true
static var p21e_flags: = {}
var _p21e_pending_mount: = {}

func p21e_flags_apply(f) -> void :
	if not (f is Dictionary):
		return
	for k in f:
		p21e_flags[str(k)] = f[k]
	if f.has("memTrim"):
		p21e_mem_trim = bool(f.memTrim)
		load("res://scripts/matfix.gd").p21e_old_keep = not p21e_mem_trim
	print("JOBSRO client flags %s (memTrim %s)" % [JSON.stringify(p21e_flags), str(p21e_mem_trim)])
	load("res://scripts/emu_gate.gd").check(self)

func p21e_flag(key: String, def = false):
	return p21e_flags.get(key, def)


func _p21e_mount_speed(id: int, d: Dictionary) -> void :
	var e = ents.get(id)
	if e == null:
		return
	var m = d.get("mount")
	var sp = null
	if m is Dictionary:
		sp = m.get("runSpeedU", m.get("runSpeed", m.get("speed")))
	if sp == null:
		sp = d.get("runSpeedU", d.get("runSpeed"))
	if sp != null and e.has_method("p21e_set_mount_speed"):
		e.p21e_set_mount_speed(float(sp) if m is Dictionary else 0.0)
	if id == self_id:
		if m is Dictionary and sp != null:
			if not _p21e_self_mounted:
				_p21e_foot_speed = self_speed
			_p21e_self_mounted = true
			self_speed = float(sp)
		elif not (m is Dictionary) and _p21e_self_mounted:
			_p21e_self_mounted = false
			self_speed = _p21e_foot_speed if _p21e_foot_speed > 0.5 else 7.5


var _p21e_self_mounted: = false
var _p21e_foot_speed: = 7.5



func _p21e_buff_ended(d: Dictionary) -> void :
	var id: = int(d.get("id", -1))
	var gid: = str(d.get("groupId", ""))
	if id == self_id or id == target_id:
		print("JOBSRO buff.ended %d %s (%s)" % [id, gid, str(d.get("reason", ""))])
	if id != self_id or gid == "" or ui_root == null or not (ui_root.get("self_buffs") is Array):
		return
	var keep: Array = (ui_root.self_buffs as Array).filter( func(b): return not (b is Dictionary and str(b.get("groupId", "")) == gid))
	if keep.size() != (ui_root.self_buffs as Array).size():
		Net.frame.emit("buffs.update", {"id": id, "buffs": keep})








var _p21f_alive_at: = -1000000000000.0

func _p21f_apply_death(id: int, rx_at: float) -> void :
	if id == self_id and _p21f_alive_at >= rx_at:
		print("JOBSRO death of self (arrived %d ms before the revive) dropped - already revived" % int(_p21f_alive_at - rx_at))
		return
	_apply_death(id)

func _p21f_alive_sign(why: String) -> void :
	if self_ent == null or not bool(self_ent.dead):
		return
	print("JOBSRO self alive again (%s) - no revive.result seen" % why)
	_p21f_alive_at = _now()
	self_ent.set_dead(false)
	audio.revive(self_ent)


var world_fx: Node = null
var lens_flare: Node = null
var ground_shadow: Node = null
var weather: Node = null




const P21W_DEV_CMDS: = ["bagfind", "equiplist", "mountuse", "fakearena", "fx2", "fx2glow", "simcast", "shotseq", "renderer", "wizcrowd", "animstat", "plight", "bzcrowd", "abysscrowd", "fakereq", 
	"sunk", "fxeng", "crowd", "clear", "crowdplus", "p398n", "p398room", "fakerx", "p398case", "p398stat", "pvrsim", "fxcount", "crowdskill", "tag", "cam", "hittest", "hitstorm", "castnear", 
	"shots", "fxlog", "fxroots", "viewports", "mtrace", "vividparts", "setting", "uiwin", "insets", "labtrace", "devil", 
	"labeldbg", "winsize", "follow", "type", "npctalk", "softmove", "hostile", "ctl", "p21pred", "netdrop", 
	"wfxdump", "fxgamma", "fxnomip", "fxmirror", "fxfreeze", "fxvbmesh", "fxhold", "fxrules", "fogab", "inv", "audiolog", "fxalive", 
	"fxtest", "fxtestshot", "fxhitch", "fxwarm", "fxmonhit", "exporbs", "audio", "vsync", "perfbox", "viewlevel", "zonestat", "lsuser", "scalemode", "animmute", "nanim", "diag", "goto", "heading", "shot", "select", "attack", "skill", "move", "respawn", 
	"look", "show", "trace", "joy", "tp", "ev", "sook", "arena", "zone", "texdump", "zonetour", "entdump", "zlift", 
	"pvcost", "stagefake", "locodump", "animdump", "campos", "camfollow", "worldfx", "daynight", "benchgpu", 
	"groundshadow", "weatherfx", "weather", "sunglow", "townlife", "touchlog", "castgap", "settingget", "adrforce", "fx2live", "crowdchurn", "netlag", "fxspawn", "camon", "chattest", 
	"equip", "touch", "mapzoom", "buffs", "selfdead", "chatline", "macro", "fstatus", "drag", "hwan", "fxpool", "errtexts", 
	"fxhit", "fxskillhit", "fxcull", "fxat", "fxdump", "fx2live", "remotelog", "p6cap", "potcd", "hudcd", "taction", "frame", 
	"send", "ammorebuy", "unequip", "hidelogin", "sky", "envres", "envtick", "envdump", "vmem", "probe", 
	"baglist", "cast", "animtrace", "tdebug", "fog", "view", "time", "p297k", "p296gamma", "sroglow", "lightmaps", "pvinfo", "notice", "p311check", "p310icons", "noticephone", "p322", "lighting", "loginmode", "camdump", "scale", "ui", "diag", "quit", 
	"enterchar", "status", "fogrules", "fogflags", "lightk", "lethal", "apset", "p68state", "chswitch", "partycards", "known", "bufftips", "reach", "animlod", "crowdfull", "split"]

func p21w_chat_cmd(raw: String) -> bool:
	if not Net.is_dev() or not raw.begins_with("/"):
		return false
	var line: = raw.substr(1).strip_edges()
	var a: = line.split(" ", false)
	if a.is_empty() or not (a[0].to_lower() in P21W_DEV_CMDS):
		return false
	_cmd_queue.append(a[0].to_lower() + line.substr(a[0].length()))
	if hud != null:
		hud.chat_lines.append(["system", "dev: " + line])
		if hud.chat_lines.size() > 50:
			hud.chat_lines.pop_front()
		hud.queue_redraw()
	_poll_cmd()
	return true





var _p21w_rt_at: = -1000000000.0

func p21w_not_found(d: Dictionary, req: String) -> bool:
	if str(d.get("code", "")) != "ERR_NOT_FOUND":
		return false
	var p97k: = str(d.get("key", "")) if d.get("key") != null else ""
	if p97k == "err.skill.needs_ally" or p97k.begins_with("err.pvp.") or p97k.contains("protect") or p97k.contains("safe") or p97k.contains("town"):
		p97_keyed_refusal(d, req)
		return false
	if not (req.begins_with("combat.attack") or req.begins_with("skill.cast") or req.begins_with("target.set")):
		return false
	var gone: = target_id
	var rj = JSON.parse_string(req.substr(req.find(" ") + 1)) if req.find(" ") > 0 else null
	if rj is Dictionary and rj.get("id", rj.get("targetId")) != null:
		gone = int(rj.get("id", rj.get("targetId")))
	if ents.has(gone) and not ents[gone].dead and str(ents[gone].kind) != "monster":
		p97_protect_hint(gone)
		return true
	if ents.has(gone) and str(ents[gone].kind) == "monster" and gone != self_id:
		print("JOBSRO p384 %d is gone on the server (ERR_NOT_FOUND) - removed here too" % gone)
		remove_entity(gone)


	print("JOBSRO p21w %s: %d gone - selection cleared, nothing picked" % [req, gone])
	return true




static var p21w_lethal_on: = true
var _p21w_lethal_at: = {}

func p21w_is_lethal(d: Dictionary) -> bool:
	if p21w_lethal_on and bool(d.get("lethal", false)) and not p_transport_dead_ok(int(d.get("dst", -1)), d):
		return false
	return p21w_lethal_on and bool(d.get("lethal", false))

func p21w_lethal_hit(d: Dictionary) -> void :
	if not p21w_is_lethal(d):
		return
	var dst: = int(d.get("dst", -1))
	var e = ents.get(dst)
	if e == null or bool(e.dead):
		return
	if ctl_on:
		_ctl_if(int(d.get("src", -1)), dst, "lethal", "dst %d" % dst)
	if _p21w_lethal_at.size() > 256:
		p_lethal_prune()
	_p21w_lethal_at[dst] = _now()
	_p21f_apply_death(dst, _now())


func p21w_death_shown(id: int) -> bool:
	var at = _p21w_lethal_at.get(id)
	if at == null:
		return false
	_p21w_lethal_at.erase(id)
	return _now() - float(at) < 15000.0 and ents.has(id) and bool(ents[id].dead)


func p21w_death_late(id: int, rx_at: float) -> void :
	if p21w_death_shown(id):
		return
	_p21f_apply_death(id, rx_at)


func p22g_hostile(id: int) -> bool:
	var pc = load("res://scripts/pvp_cape.gd").instance
	return pc != null and pc.hostile(id)








const P23C_NO_TAP: = ["pet", "growth_pet", "cos"]
const P23C_TAP_PX: = 44.0

func _p23c_tappable(id, e) -> bool:
	if id == self_id or e == null or not is_instance_valid(e):
		return false
	if str(e.kind) in P23C_NO_TAP and not p212_foreign_gpet(e):
		return false
	if e.dead and e.kind != "ground_item" and e.kind != "player":
		return false
	return (e as Node3D).is_visible_in_tree()

func _p23c_body_pick(pos: Vector2) -> int:
	var ro: = cam.project_ray_origin(pos)
	var rd: = cam.project_ray_normal(pos)
	var best: = -1
	var bt: = INF
	for id in ents:
		var e: Node3D = ents[id]
		if not _p23c_tappable(id, e) or e.kind == "ground_item":
			continue
		if Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length() > 60.0:
			continue
		if pcx_on() and str(e.kind) == "monster":
			var pt: = pck_mob_t(e, ro, rd)
			if pt < bt:
				bt = pt
				best = id
			continue
		var p_gt: = p_gate_pick_t(e, ro, rd, pos)
		if p_gt < bt:
			bt = p_gt
			best = id
			continue
		var box: = AABB()
		var any: = false
		for mi in e.find_children("*", "MeshInstance3D", true, false):
			if not (mi as MeshInstance3D).is_visible_in_tree() or (mi as Node).name == "pvp_mark":
				continue
			var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			box = bb if not any else box.merge(bb)
			any = true
		if not any:
			continue
		var hit = box.intersects_ray(ro, rd)
		if hit != null:
			var t: = ro.distance_to(hit)
			if t < bt:
				bt = t
				best = id
	return best

func _p23c_near_pick(pos: Vector2) -> int:
	var dps: = OrbitCam.dp_scale() / 3.0
	var lim: = P23C_TAP_PX * maxf(1.0, dps)
	var pri: = [-1, -1]
	var pd: = [lim, lim]
	for id in ents:
		var e: Node3D = ents[id]
		if not _p23c_tappable(id, e):
			continue
		if pcx_on() and str(e.kind) == "monster":
			continue
		var wp: Vector3 = e.global_position + Vector3(0, e.height * 0.5, 0)
		if cam.is_position_behind(wp):
			continue
		var dd: = cam.unproject_position(wp).distance_to(pos)
		var cls: = 0 if e.kind in ["monster", "player"] else 1
		if dd < pd[cls]:
			pd[cls] = dd
			pri[cls] = id
	return pri[0] if pri[0] >= 0 else pri[1]

func p23c_tap_pick(idx: int, pos: Vector2) -> void :
	var st = _tap_start.get(idx)
	var dps: = OrbitCam.dp_scale() / 3.0
	var p_tol: = PCX_CLICK_PX if pcx_on() else 20 * dps
	var p_ms: = 1500 if pcx_on() else 350
	if st == null or (st[0] as Vector2).distance_to(pos) > p_tol or Time.get_ticks_msec() - st[1] > p_ms:
		return
	var best: = _p23c_body_pick(pos)
	if best < 0:
		var p213_ev = load("res://scripts/event_ctf.gd").instance
		if p213_ev != null and p213_ev.get("arena") != null and p213_ev.arena.has_method("p213_tap") and p213_ev.arena.p213_tap(pos):
			return
		best = _p23c_near_pick(pos)
	if best >= 0:
		best = p_npc_over(best, pos)
	if best < 0 and pcx_on():
		best = p_name_pick(pos)
	if best >= 0 and pcx_on() and str(ents[best].kind) == "npc" and not pcx_npc_hit(best, pos):
		best = -1
	if best >= 0:
		_p23c_act(best)
		return
	if self_ent != null and not cam.is_position_behind(self_ent.global_position + Vector3(0, self_ent.height * 0.5, 0)) and cam.unproject_position(self_ent.global_position + Vector3(0, self_ent.height * 0.5, 0)).distance_to(pos) < 60.0:
		select_self()
		return
	if pcx_on():
		if online and target_id >= 0:
			target_id = -1
			Net.send("target.clear", {})
		pcx_ground_click(pos)
		return

	if online and target_id >= 0:
		target_id = -1
		Net.send("target.clear", {})


func _p23c_act(best: int) -> void :
	var e: Node3D = ents[best]
	if pcx_on():
		_pending = {}
		if str(e.kind) == "npc" and pcx_npc_click(best):
			return
	match e.kind:
		"monster":
			if pcx_on() and best == target_id and not ents[best].dead:
				_on_attack_btn()
				return
			_select(best)
		"ground_item":
			if ui_root != null and ui_root.stall_block():
				return
			if p_trade_goods_pick(best):
				return
			Net.send("loot.pickup", {"id": best})
			_status("pick up %s" % e.ename)
			if pcx_on():
				get_node("/root/PcLayer").call("pcx_pick_click")
		"npc":
			if str(e.npc_id).begins_with("tp_"):
				if ui_root != null and ui_root.stall_block():
					return
				_open_teleport(best)
			elif best == target_id and UiRoot.instance != null and load("res://scripts/event_ctf.gd").is_sook_npc(str(e.npc_id), str(e.model_key)):
				var sid: = str(e.npc_id)
				_walk_then(best, 6.0, func(): UiRoot.instance.open_window("event", {"view": "sook", "npcId": sid, "entityId": best}))
			elif best == target_id and UiRoot.instance != null:
				var r: Dictionary = load("res://scripts/ui/shop_npc.gd").route(str(e.npc_id), str(e.model_key))
				if str(r.get("window", "")) != "":
					_walk_then(best, float(r.range), func(): UiRoot.instance.open_window(str(r.window), r.arg))
			else:
				target_id = best
		_:
			target_id = best
			auto_attack = false
			Net.send("target.set", {"id": best})
			_web_target(best)
			p27_stall_tap(best)




func p23c_shortcut(kind: String) -> void :
	if kind == "enemy":
		var cand: Array = []
		for id in ents:
			var e = ents[id]
			if id == self_id or e == null or str(e.kind) != "player" or bool(e.dead):
				continue


			if p_teammate(int(id)):
				continue
			if not p_job_enemy(int(id)):
				continue
			var d: = Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length()
			if d <= 45.0:
				cand.append([d, int(id)])
		p_sc_add_transports(cand)
		if cand.is_empty():
			p_sc_msg("No enemy nearby.")
			return
		cand.sort_custom( func(a, b): return a[0] < b[0])
		var nxt: int = cand[0][1]
		for i in cand.size():
			if int(cand[i][1]) == target_id:
				nxt = int(cand[(i + 1) % cand.size()][1])
				break
		_select(nxt)
	elif kind == "support":
		var mb = ui_root.macro if ui_root != null else null
		var pt = mb.get("party") if mb != null else null
		if not (pt is Dictionary) or str(pt.get("leaderCharId", "")) == "":
			p_sc_msg("You are not in a party.")
			return
		if str(pt.get("leaderCharId", "")) == str(mb.get("char_id")):
			p_sc_msg("You are the party leader.")
			return
		if p211_leader_target >= 0 and ents.has(p211_leader_target) and p211_leader_target != self_id:
			p23c_assist_result({"targetId": p211_leader_target})
			return
		Net.send("party.assist", {})

func p23c_assist_result(d: Dictionary) -> void :
	var tid = d.get("targetId")
	if tid == null or not ents.has(int(tid)):
		p_sc_msg("Your party leader has no target.")
		return
	var e = ents[int(tid)]
	if str(e.kind) in P23C_NO_TAP:
		return
	_select(int(tid))




const P23E_RANGE: = 30.0
var _p23e_acc: = 0.0

func p23e_atk_tick(dt: float) -> void :
	_p23e_acc += dt
	if _p23e_acc < 0.25 or hud == null or self_ent == null:
		return
	_p23e_acc = 0.0
	var st: = "idle"
	if bool(hud.get("p23e_down")) or auto_attack:
		st = "pressed"
	elif not _p23e_enemy_near():
		st = "notarget"
	if str(hud.get("p23e_state")) != st:
		hud.set("p23e_state", st)
		hud.queue_redraw()

func _p23e_enemy_near() -> bool:
	if target_id >= 0 and ents.has(target_id) and not ents[target_id].dead and (str(ents[target_id].kind) == "monster" or p22g_hostile(target_id)):
		return true
	var r2: = P23E_RANGE * P23E_RANGE
	for id in ents:
		var e = ents[id]
		if e.dead or id == self_id:
			continue
		if str(e.kind) == "monster" or (str(e.kind) == "player" and p22g_hostile(int(id))):
			var dx: float = e.bx - self_ent.bx
			var dz: float = e.bz - self_ent.bz
			if dx * dx + dz * dz <= r2:
				return true
	return false






var _p23n_left: = 0
var _p23n_left_at: = 0.0

func _p23n_tick() -> void :
	if _p23n_left < 3 or _now() - _p23n_left_at < 10000.0:
		return
	_p23n_left = 0
	var np: int = FxPlayer.p23n_trim_pools(4)
	var nc: int = CharacterScript.p21d_trim(5000.0)
	var ne: int = EntityScript.p21d_trim(5000.0)
	print("JOBSRO p23n trim after leavers: %d fx trees, %d gear, %d models" % [np, nc, ne])

func p23n_zone_release() -> void :
	load("res://scripts/character.gd").p_arr_release()
	FxPlayer.clear_pools()
	FxPlayer.graphs.clear()
	FxMat._textures.clear()
	FxMat._meshes.clear()
	FxMat._materials.clear()
	FxMat.p_clear_wtex()
	FxModel.p_release_all()
	CharacterScript.p21d_trim(60000.0)
	_p23n_left = 0


var _p23q_grave: Array = []

func _p23q_tick() -> void :
	if _p23q_grave.is_empty():
		return
	for i in range(_p23q_grave.size() - 1, -1, -1):
		var n = _p23q_grave[i]
		if not is_instance_valid(n):
			_p23q_grave.remove_at(i)
		elif n.p23q_jobs_done():
			n.p23q_collect()
			n.free()
			_p23q_grave.remove_at(i)
			print("JOBSRO p23q old terrain freed after its chunk jobs")


func _p23q_step(text: String) -> void :
	print("JOBSRO step " + text)
	_p21d_crumb(text)

var p23x_rx_types: Array = []
var p23x_rx_n: = 0





func p23y_num_y(e: Node3D) -> float:
	var y: = float(e.get("height")) + 0.6 if e.get("height") != null else 2.4
	var cam: = get_viewport().get_camera_3d()
	if cam == null:
		return y
	var top: = get_viewport().get_visible_rect().size.y * 0.08
	var lo: = 1.0
	var hi: = y
	var ok: = func(h: float) -> bool:
		var p: = e.global_position + Vector3(0, h + 1.5, 0)
		return not cam.is_position_behind(p) and cam.unproject_position(p).y >= top
	if ok.call(hi):
		return y
	for i in 10:
		var mid: = (lo + hi) * 0.5
		if ok.call(mid):
			lo = mid
		else:
			hi = mid
	return maxf(1.0, lo)






func p24d_buff_pulse(d: Dictionary) -> bool:
	for k in ["tick", "hot", "periodic", "pulse"]:
		if bool(d.get(k, false)):
			return true
	if str(d.get("source", "")) == "buff":
		return true
	var sid: = str(d.get("skillId", "")) if d.get("skillId") != null else ""
	if sid == "":
		return false
	var g: = SkillFx.group_of_skill(sid)
	var bf = load("res://scripts/fx/buff_fx.gd").instance
	if bf == null:
		return false
	if p24d_buff_groups.has(g):
		return true
	for id in bf.buffs:
		var have: Dictionary = bf.buffs[id]
		if have.has(g) or have.has(sid):
			p24d_buff_groups[g] = true
			return true
	return false

static var p24d_buff_groups: = {}






var _p24k_pend: = {}

func p24k_note(d: Dictionary) -> void :
	var kn = d.get("knock")
	if not (kn is Dictionary) or not bool(kn.get("moved", false)):
		return
	_p24k_pend[int(d.get("dst", -1))] = {"x": float(kn.get("x", 0.0)), "z": float(kn.get("z", 0.0)), 
		"until": _now() + _num(d.get("hitMs"), 0.0) + 4000.0}

func p24k_swallow(d: Dictionary) -> bool:
	var id: = int(d.get("id", -1))
	if not _p24k_pend.has(id):
		return false
	var pk: Dictionary = _p24k_pend[id]
	if _now() > float(pk.until):
		_p24k_pend.erase(id)
		return false
	if Vector2(float(d.get("x", 0.0)) - float(pk.x), float(d.get("z", 0.0)) - float(pk.z)).length() > 0.75:
		_p24k_pend.erase(id)
		return false


	if id == self_id and d.get("y") != null and not self_ent.p24k_active():
		self_ent.by = float(d.y)
	return true

func p24k_apply(e: Node3D, d: Dictionary, kn: Dictionary) -> void :
	var lock: = maxf(_num(d.get("kb"), 0.0), _num(d.get("ko"), 0.0))
	var moved: = bool(kn.get("moved", false))
	if e == self_ent:
		_self_down_until = maxf(_self_down_until, _now() + lock)
		self_moving = false
		_self_blend = Vector3.ZERO
	if moved and kn.get("x") != null and kn.get("z") != null:
		var ky: float = float(kn.y) if kn.get("y") != null else e.by

		var dist: = Vector2(float(kn.x) - e.bx, float(kn.z) - e.bz).length()
		if str(kn.get("kind", "")) == "knockback" or (_num(d.get("kb"), 0.0) > 0.0 and _num(d.get("ko"), 0.0) <= 0.0):
			e.p24k_slide(float(kn.x), ky, float(kn.z), maxf(1.0, dist / P70_KNOCK_SPEED * 1000.0))
		else:
			e.p24k_slide(float(kn.x), ky, float(kn.z))
	print("JOBSRO knock %s id %d moved %s from %.2f,%.2f to %s,%s y %s lock %d" % [str(kn.get("kind", "")), int(d.get("dst", -1)), 
		str(moved), e.bx, e.bz, str(kn.get("x")), str(kn.get("z")), str(kn.get("y")), int(lock)])





func p24m_clamp_vitals(d: Dictionary) -> void :
	if d.get("maxHp") != null:
		max_hp = float(d.maxHp)
	if d.get("maxMp") != null:
		max_mp = float(d.maxMp)
	hp = minf(hp, max_hp)
	mp = minf(mp, max_mp)
	if self_ent != null and self_ent.has_method("set_hp"):
		self_ent.set_hp(hp, max_hp)

func p24m_self_cc() -> bool:
	var m = ui_root.macro if ui_root != null else null
	if m == null or not (m.get("statuses") is Array):
		return false
	var t: = Net.server_now()
	for st in m.statuses:
		if st is Dictionary and str(st.get("code", "")) in ["st", "fz", "se"] and float(st.get("expiresAt", 0)) > t:
			return true
	return false

func p24m_spread(d: Dictionary, key: String, cb: Callable) -> bool:
	var hi: = int(d.hitIndex) if d.get("hitIndex") != null else 0
	if hi <= 0 or _dy.get(key) != null:
		return false
	var offs: Array = SkillFx.data().hitPlans.get(str(d.get("skillId", "")), [])
	if offs.size() <= hi:
		return false
	var wait: = float(offs[hi]) - float(offs[0])
	if wait <= 0.0:
		return false
	get_tree().create_timer(wait / 1000.0).timeout.connect(cb)
	return true





func p24o_action_locked(gid: String) -> bool:
	var t: = _now()
	if t < _self_down_until:
		return true
	if gid.contains("_chain_"):
		return false
	return false






func p24v_device_path() -> String:
	return "user://hotbar_%s.json" % str(self_info.get("charId", self_info.get("name", "x"))).validate_filename()

func p24v_device_save() -> void :
	if not (hotbar is Dictionary) or self_info.is_empty():
		return
	var f: = FileAccess.open(p24v_device_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"at": int(Time.get_unix_time_from_system() * 1000.0), "pages": hotbar.get("pages", [])}))

func p24v_refill() -> void :
	if Net.k8_active:
		print("JOBSRO p73 K8: the server's bar (rev) rules - no p24v device refill")
		return
	var srv_items: = 0
	var restored: = 0
	if not FileAccess.file_exists(p24v_device_path()):
		p24v_device_save()
		print("JOBSRO p24v hotbar: no device copy yet - saved the server's bar as the baseline")
		return
	var dev = JSON.parse_string(FileAccess.get_file_as_string(p24v_device_path()))
	if not (dev is Dictionary) or not (dev.get("pages") is Array):
		return
	if not (hotbar is Dictionary):
		hotbar = {}
	var pages: Array = hotbar.get("pages", []) if hotbar.get("pages") is Array else []
	while pages.size() < 4:
		pages.append([])
	for pi in 4:
		if not (pages[pi] is Array):
			pages[pi] = []
		var dp = dev.pages[pi] if pi < dev.pages.size() and dev.pages[pi] is Array else []
		while (pages[pi] as Array).size() < 10:
			pages[pi].append(null)
		for si in 10:
			if pages[pi][si] is Dictionary:
				srv_items += 1
			elif si < dp.size() and dp[si] is Dictionary:
				pages[pi][si] = dp[si]
				restored += 1
				print("JOBSRO p24v hotbar restored F%d slot %d: %s" % [pi + 1, si + 1, JSON.stringify(dp[si])])
	hotbar.pages = pages
	print("JOBSRO p24v hotbar: server slots %d, restored from the device copy %d" % [srv_items, restored])
	if restored > 0 and ui_root != null:
		ui_root.set("_hotbar_save_at", Time.get_ticks_msec() + 1500.0)

func p24v_bag_index_uid(uid: String) -> int:
	for i in bag.size():
		if bag[i] is Dictionary and str(bag[i].get("uid", "")) == uid:
			return i
	return -1

func p24v_worn_uid(uid: String) -> bool:
	var inv = self_info.get("inventory")
	var eq = inv.get("equip") if inv is Dictionary else null
	if eq is Dictionary:
		for k in eq:
			if eq[k] is Dictionary and str(eq[k].get("uid", "")) == uid:
				return true
	return false

func p24v_missing(e) -> bool:
	if not (e is Dictionary) or str(e.get("kind", "")) != "item":
		return false
	if e.get("uid") != null and str(e.uid) != "":
		return p24v_bag_index_uid(str(e.uid)) < 0 and not p24v_worn_uid(str(e.uid)) and _item_count(str(e.get("itemDefId", ""))) <= 0
	return _item_count(str(e.get("itemDefId", ""))) <= 0

func p24v_use_entry(e: Dictionary) -> void :
	if e.get("uid") != null and str(e.uid) != "":
		if p24v_worn_uid(str(e.uid)):
			return
		var i: = p24v_bag_index_uid(str(e.uid))
		if i >= 0:
			if p_bar_equip(i):
				return
			Net.send("inv.use", {"bagSlot": i})
			return
	var p_gi: = p_bar_gear_index(str(e.get("itemDefId", "")))
	if p_gi >= 0 and p_bar_equip(p_gi):
		return
	_use_item(str(e.get("itemDefId", "")))


func p24x_lock(d: Dictionary) -> void :
	if d.get("lockUntil") == null:
		return
	if p72_has(str(d.get("groupId", ""))):
		return
	_self_cast_until = _now() + (float(d.lockUntil) - Net.server_now())
	p_srv_lock = true






const P25C_YELLOW: = Color(1.0, 0.84, 0.12)
const P25C_FONT: = 31

func p25c_crit_style(l: Label3D, d: Dictionary, miss: bool, blocked: bool):
	if not bool(d.get("crit", false)) or miss or blocked or str(d.get("kind", "")) == "heal":
		return null
	l.modulate = P25C_YELLOW
	l.font_size = P25C_FONT
	l.outline_size = 8
	var w: Label3D = p_dn().word(l, 0)
	w.text = "CRITICAL"
	w.modulate = P25C_YELLOW
	w.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	w.fixed_size = true
	w.pixel_size = l.pixel_size
	w.font_size = 17
	w.outline_size = 6
	w.no_depth_test = true
	w.render_priority = 127
	w.outline_render_priority = 126
	w.offset = Vector2(0, 30)
	if ctl_on:
		print("JOBSRO p25c crit drawn src %s dst %s dmg %s" % [str(d.get("src")), str(d.get("dst")), l.text])
	return w


const P26B_MARGIN: = 40.0

func p26b_fire(sid: String, grp: String) -> void :
	var offs: Array = SkillFx.data().hitPlans.get(sid, [])
	if offs.size() < 2:
		return
	var last: = 0.0
	for o in offs:
		last = maxf(last, float(o))
	if last <= 0.0:
		return
	Net.p26_multi(grp, _now() + last + P26B_MARGIN)





const P27_STALL_RANGE: = 15.0

func p27_stall_tap(id: int) -> void :
	if ui_root == null or not ents.has(id) or str(ents[id].kind) != "player":
		return
	var sw = ui_root.windows.get("stall") if ui_root.get("windows") is Dictionary else null
	if sw == null or not sw.has_method("has_board") or not sw.has_board(id) or not sw.has_method("browse"):
		return
	_walk_then(id, P27_STALL_RANGE, func(): sw.browse(id))


var _p28_group: = ""
var _p28_ms = null

func p28_hook(group: String) -> void :
	if group != "":
		_p28_group = group
	if not Net.p28_state_fn.is_valid():
		Net.p28_state_fn = func() -> Dictionary: return {"cast": _self_cast_until, "swing": _self_swing_until, "group": _p28_group, "bar": p47_bar_end()}
		Net.p47_kind_fn = func(g: String) -> String: return str(_skg().get(g, {}).get("kind", ""))
		Net.p47_cd_fn = func(g: String) -> float: return maxf(0.0, float(hud.cooldowns.get(g, 0.0)) - _now())
		Net.p49c_no_target_fn = p49c_no_target
		Net.p73_dir_fn = p73_dir
		Net.set("p_prestop_fn", p_prestop)
		Net.p28_refuse_fn = p28_would_refuse
		Net.p28_imbue_fn = func(g: String) -> bool: return str(_skg().get(g, {}).get("kind", "")) == "imbue"
		Net.p39_gone_fn = func(id: int) -> bool: return not ents.has(id) or bool(ents[id].dead)

func p28_joy_locked() -> bool:
	if p97_logout_counting():
		return true
	if not p72_table.is_empty():
		return _now() < p72_free_until
	return _now() < p53_rel


func p28_would_refuse(gid: String) -> bool:
	if _now() < _self_down_until:
		return true
	if p74_refuse(gid):
		return true
	if float(hud.cooldowns.get(gid, 0.0)) > _now() + 1500.0:
		return true
	if _p28_ms == null:
		_p28_ms = JSON.parse_string(FileAccess.get_file_as_string("res://data/macro_skills.json"))
	if not (_p28_ms is Dictionary):
		return false
	var ids: Array = _p28_ms.get("groups", {}).get(gid, [])
	if ids.is_empty():
		return false
	var min_mp: = INF
	var weapons: Array = []
	for sid in ids:
		var r: Dictionary = _p28_ms.get("skills", {}).get(str(sid), {})
		min_mp = minf(min_mp, float(r.get("mp", 0)))
		if weapons.is_empty() and r.get("w") is Array:
			weapons = r.w
	if min_mp < INF and mp < min_mp:
		return true
	var wt: = _wt(self_id)
	if not weapons.is_empty() and wt != "" and not (wt in weapons):
		return true
	if p49c_no_ammo(wt):
		return true
	return false



var _p32_acc: = 0.0
var _p32_hidden: = {}

func p32_cull(dt: float) -> void :
	_p32_acc += dt
	if _p32_acc < 0.25 or self_ent == null:
		return
	_p32_acc = 0.0
	var r: float = env_ctl.p32_cull_radius() if env_ctl != null and env_ctl.has_method("p32_cull_radius") else -1.0
	if r <= 0.0:
		if not _p32_hidden.is_empty():
			for id in _p32_hidden:
				if ents.has(id) and is_instance_valid(ents[id]):
					ents[id].visible = true
			_p32_hidden.clear()
		return
	var keep: = {target_id: true}
	var m = ui_root.macro if ui_root != null else null
	if m != null and m.get("attackers") is Dictionary:
		for a in m.attackers:
			if _now() - float(m.attackers[a]) < 8000.0:
				keep[int(a)] = true
	var pw = ui_root.windows.get("party") if ui_root != null and ui_root.get("windows") is Dictionary else null
	if pw != null and pw.has_method("members"):
		for mm in pw.members():
			if mm is Dictionary and mm.get("entityId") != null:
				keep[int(mm.entityId)] = true
	var r2: = r * r
	for id in ents:
		var e = ents[id]
		if id == self_id or not is_instance_valid(e) or not (str(e.kind) in ["monster", "player"]):
			continue
		var far: bool = Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length_squared() > r2 and not keep.has(id)
		if far and e.visible:
			e.visible = false
			_p32_hidden[id] = true
		elif not far and _p32_hidden.has(id):
			e.visible = true
			_p32_hidden.erase(id)





func p35_on_joystick(pos: Vector2) -> bool:
	if hud == null or not hud.has_method("_joy_rect") or not bool(hud.vis.get("joy", true)) or (hud.has_method("p_joy_on") and not hud.p_joy_on()):
		return false
	var jr: Rect2 = hud._joy_rect()
	return jr.get_center().distance_to(pos) <= jr.size.x * 0.5


var _p36_ring: Node3D = null

func p36_ring_ensure() -> void :
	if _p36_ring != null:
		return
	_p36_ring = load("res://scripts/select_ring.gd").new()
	add_child(_p36_ring)
	_p36_ring.setup(self)













const P42_WAIT_MS: = 1500.0
const P42_RANGED: = true
var _p42: = {}

func p42_hook() -> void :
	if not Net.p73_dir_fn.is_valid():
		Net.p73_dir_fn = p73_dir
	if not Net.p47_kind_fn.is_valid():
		Net.p47_kind_fn = func(g: String) -> String: return str(_skg().get(g, {}).get("kind", ""))
	if not Net.p42_cast_fn.is_valid():
		Net.p42_cast_fn = p42_on_sent
	if not _p46b_hooked:
		_p46b_hooked = true
		Net.frame.connect(p46b_frame)

func p42_on_sent(d: Dictionary, q: int) -> void :
	var g: = str(d.get("groupId", ""))
	p72_on_sent(g, q)
	if g == "" or not online or self_ent == null or self_ent.dead or self_ent.anim == null or self_ent.anim.riding:
		return
	if not _p42.is_empty() or _self_casting() or _now() < _self_down_until or p24m_self_cc() or p47_protected() or p49_cc_locked() or Net.p49d_held:
		return
	var cast_ms: = _num(EntAnim.skill_def(g).get("castMs"), 0.0)
	if cast_ms <= 0.0:
		return
	var tid: = int(d.targetId) if d.get("targetId") != null else -1
	if tid >= 0 and tid != self_id:
		var t = ents.get(tid)
		if t == null or t.dead:
			return
		var mb = ui_root.macro if ui_root != null else null
		var p74r: = p74_in_reach(g, tid)
		if p74r == 0:
			return
		if p74r < 0 and mb != null and mb.has_method("_entry_reach"):
			var reach: = float(mb._entry_reach({"t": "skill", "id": g}))
			var dist: = Vector2(t.bx - self_ent.bx, t.bz - self_ent.bz).length()
			_p46b_dist = dist
			if reach > 0.0 and not p46b_in_reach(g, dist, reach):
				return
	_p42 = {"g": g, "q": q, "at": _now(), "tid": tid, "dist": _p46b_dist if tid >= 0 else -1.0}
	_p46b_dist = -1.0
	_on_cast_start({"id": self_id, "groupId": g, "targetId": tid if tid >= 0 else null, "castMs": cast_ms, 
		"at": Net.server_now(), "p42": true})
	_ctl("pred", "cast %s q %d tgt %d" % [g, q, tid])

func p42_adopt(d: Dictionary) -> bool:
	if _p42.is_empty():
		return false
	var g: = str(d.get("groupId", ""))
	var act = _actions.get(self_id)
	if g != str(_p42.g) or act == null or str(act.group) != g or act.aid != null:
		if g == str(_p42.g):
			p46b_learn(g, float(_p42.get("dist", -1.0)), false)
		p42_cancel("server started %s" % g)
		return false
	var aid = d.get("aid")
	if aid != null:
		var k0: = _key(self_id, null)
		var k1: = _key(self_id, aid)
		var gt = _dy.get(k0)
		if gt != null:
			_dy.erase(k0)
			_dy[k1] = gt
			var s = _dy_by_ent.get(self_id)
			if s != null:
				s.erase(k0)
				s[k1] = true
		act.aid = aid
		if self_ent.anim != null and self_ent.anim.get("_sk") is Dictionary and not (self_ent.anim._sk as Dictionary).is_empty():
			self_ent.anim._sk["token"] = int(aid)
	var cast_ms: = _num(d.get("castMs"), 0.0)
	_self_cast_until = maxf(_self_cast_until, _now() + cast_ms)
	p24x_lock(d)
	p53_rel = maxf(p53_rel, float(_p42.at) + cast_ms)
	p28_hook(g)
	_ctl("pred", "cast %s kept (%d ms after the press)" % [g, int(_now() - float(_p42.at))])
	p46b_learn(g, float(_p42.get("dist", -1.0)), true)
	_p42 = {}
	return true

func p42_err(d: Dictionary) -> void :
	if not _p42.is_empty() and d.get("q") == null and str(d.get("code", "")) == "ERR_BUSY" and _now() - float(_p42.at) < P42_WAIT_MS:
		p42_cancel("refused ERR_BUSY (no q)")
		return
	if _p42.is_empty() or d.get("q") == null or int(d.q) != int(_p42.q):
		return
	p42_cancel("refused %s %s" % [str(d.get("code", "")), str(d.get("key", ""))])

func p42_tick() -> void :
	p42_hook()
	p356_tick()
	p49_hud_tick()
	Net.p46_self_id = self_id
	if not _p42.is_empty() and _now() - float(_p42.at) > P42_WAIT_MS:
		p42_cancel("no answer in %d ms" % int(P42_WAIT_MS))

func p42_cancel(why: String) -> void :
	if _p42.is_empty():
		return
	var g: = str(_p42.g)
	_p42 = {}
	var act = _actions.get(self_id)
	if act != null and str(act.group) == g and act.aid == null:
		_action_finalize(self_id, "cancelled")
		if self_ent != null:
			self_ent.clear_face()
		_self_cast_until = 0.0
		Net.p28_kick("p42 cut")
	_ctl("pred", "cast %s cut: %s" % [g, why])


func p42_ranged_release(tid: int, rel: float) -> void :
	var wt: = _wt(self_id)
	if self_ent != null and ents.has(tid) and SkillFx.AUTO_SWING.has(wt):
		SkillFx.auto_swing(self_ent, ents[tid], wt, false, rel)



const P42_REACH_PAD_RANGED: = 10.0
const P42_REACH_PAD: = 1.0


var _p46_spam: = {}

func p46_spam_tick() -> void :
	if _p46_spam.is_empty():
		return
	var now: = _now()
	if now >= float(_p46_spam.until):
		print("JOBSRO p46spam done %s presses %d" % [str(_p46_spam.g), int(_p46_spam.n)])
		_p46_spam = {}
		return
	if now < float(_p46_spam.next):
		return
	_p46_spam.next = now + float(_p46_spam.every)
	_p46_spam.n = int(_p46_spam.n) + 1
	var gl: PackedStringArray = str(_p46_spam.g).split(",")
	var g: = gl[(int(_p46_spam.n) - 1) % gl.size()]
	if g == "atk":
		_on_attack_btn()
		return
	if _live_target() < 0:
		var nm: = _nearest_monster()
		if nm >= 0:
			_select(nm)
	for key in hud.skills:
		var hs = hud.skills[key]
		if hs is Dictionary and hs.get("entry") is Dictionary and str(hs.entry.get("groupId", "")) == g:
			var kp: PackedStringArray = str(key).split(":")
			_on_hud_slot(int(kp[0]), 0, int(kp[1]))
			return
	if float(hud.cooldowns.get(g, 0.0)) > now or p24o_action_locked(g):
		return
	var tid: = _live_target()
	if tid < 0:
		tid = _nearest_monster()
		if tid >= 0:
			target_id = tid
	Net.send("skill.cast", _cast_msg(g, tid))







var _p46b_ok: = {}
var _p46b_far: = {}
var _p46b_dist: = -1.0
var _p46b_hooked: = false

func p46b_in_reach(g: String, dist: float, reach: float) -> bool:
	if _p46b_far.has(g) and dist >= float(_p46b_far[g]) - 0.5:
		return false
	return dist <= maxf(reach, float(_p46b_ok.get(g, 0.0)))

func p46b_learn(g: String, dist: float, ok: bool) -> void :
	if dist < 0.0:
		return
	if ok:
		_p46b_ok[g] = maxf(float(_p46b_ok.get(g, 0.0)), dist)
		if _p46b_far.has(g) and float(_p46b_far[g]) <= dist:
			_p46b_far.erase(g)
	else:
		_p46b_far[g] = minf(float(_p46b_far.get(g, INF)), dist)

func p46b_frame(t: String, d) -> void :
	p407_dropped(t, d)
	if t == "cast.queued" and d is Dictionary and str(d.get("state", "")) == "dropped" and str(d.get("groupId", "")) == _p74_lock_g:
		_p74_lock_g = ""
	if t != "cast.queued" or _p42.is_empty() or not (d is Dictionary):
		return
	if d.get("groupId") != null and str(d.groupId) != str(_p42.g):
		return
	p42_cancel("server holds it (cast.queued %s)" % str(d.get("state", "")))




func p47_swing_lock(d: Dictionary) -> void :
	if d.get("lockUntil") == null:
		return
	_self_swing_until = maxf(_now(), _now() + (float(d.lockUntil) - Net.server_now()))

func p47_bar_end() -> float:
	var a = _actions.get(self_id)
	return float(a.end) if a != null and not bool(a.get("fired", false)) else 0.0



func p47_protected() -> bool:
	var mb = ui_root.macro if ui_root != null else null
	if mb == null:
		return false
	var sn: = Net.server_now()
	for b in mb.buffs:
		if b is Dictionary and str(b.get("groupId", "")) == "revive_protection" and (b.get("expiresAt") == null or float(b.expiresAt) > sn):
			return true
	return false




func p47_ally_tid(gid: String, tid: int) -> int:
	if tid < 0 or tid == self_id or not ents.has(tid):
		return tid
	var row: Dictionary = _skg().get(gid, {})
	if str(row.get("target", "")) != "ally" or str(row.get("kind", "")) == "revive":
		return tid
	if p97_noself.has(gid) or p97_noself.has(p68_group_of(gid)):
		return tid
	var e = ents[tid]
	var kd: = str(e.kind)
	if kd in ["monster"]:
		return self_id
	if kd in ["player", "pet", "growth_pet"]:
		var evc = load("res://scripts/event_ctf.gd").instance
		var pid: = tid
		if kd != "player" and int(e.get("p26_owner") if e.get("p26_owner") != null else -1) >= 0:
			pid = int(e.p26_owner)
		if (evc != null and evc.hostile_player(pid)) or p22g_hostile(pid):
			return self_id
	return tid


var _p48_bar: Control = null

func p48_bar_ensure() -> void :
	if _p48_bar != null or ui_root == null:
		return
	_p48_bar = load("res://scripts/ui/teleport_bar.gd").new()
	ui_root.add_child(_p48_bar)
	_p48_bar.setup(self)









func p49_cc_locked() -> bool:
	if self_ent == null:
		return false
	if _now() < _self_down_until:
		return true
	var m = ui_root.macro if ui_root != null else null
	if m == null or not (m.get("statuses") is Array):
		return false
	var t: = Net.server_now()
	for st in m.statuses:
		if st is Dictionary and str(st.get("code", "")) in ["st", "fz", "se"]:
			var ex: = float(st.get("expiresAt", 0)) if st.get("expiresAt") != null else 0.0
			if ex <= 0.0 or ex > t:
				return true
	return false

func p49_hud_tick() -> void :
	if hud == null:
		return
	var cc: = p49_cc_locked() or _now() < p73_return_until
	if bool(hud.get("p49_cc")) != cc:
		hud.set("p49_cc", cc)
		hud.queue_redraw()

func p49_is_imbue(group: String) -> bool:
	return group != "" and str(_skg().get(group, {}).get("kind", "")) == "imbue"

func p49_imbue_cast(id: int, group: String) -> void :
	var e = ents.get(id)
	if e != null:
		audio.skill_windup(e, group, SkillFx.group(group))

func p49_imbue_fire(id: int, sid: String, grp: String) -> void :
	var e = ents.get(id)
	if e == null:
		return
	SkillFx.fire(e, sid, null, null)
	audio.skill_fire(e, grp, SkillFx.group(grp))


var _p49b_dead_at: = -1.0








var _p49c_ammo_msg: = 0.0

func p49c_no_ammo(wt: String) -> bool:
	if not (wt in ["bow", "eu_crossbow"]) or hud == null:
		return false
	var am = hud.get("ammo")
	var empty: bool = not (am is Dictionary) or (am as Dictionary).is_empty() or int((am as Dictionary).get("qty", 0)) <= 0
	if empty and _now() - _p49c_ammo_msg > 3000.0 and ui_root != null and ui_root.has_method("toast"):
		_p49c_ammo_msg = _now()
		ui_root.toast("Out of bolts" if wt == "eu_crossbow" else "Out of arrows")
	return empty


func p49c_no_target(g: String) -> bool:
	if g in LAND_GROUPS or str(_skg().get(g, {}).get("target", "")) != "enemy":
		return false
	return true





func p50_return_wait() -> bool:
	return _p48_bar != null and float(_p48_bar.get("_start")) >= 0.0








var p53_rel: = 0.0

func p53_feet_locked() -> bool:
	return _now() < p53_rel or _now() < _self_down_until or (self_ent != null and self_ent.dead) or p49_cc_locked() or _now() < mv_hold_until







const P54_STEP_U: = 2.0

func p54_twitch(d: Dictionary) -> bool:
	if not auto_attack or _joy_was_active or target_id < 0 or not ents.has(target_id):
		return false
	var t = ents[target_id]
	if t.dead:
		return false
	var mb = load("res://scripts/macro.gd")
	mb._load_data()
	var reach: = float((mb.WRANGE as Dictionary).get(_wt(self_id), mb.AUTO_RANGE))
	var m24t = ui_root.macro if ui_root != null else null
	if m24t != null and m24t.has_method("p24t_reach") and float(m24t.p24t_reach()) > 0.0:
		reach = float(m24t.p24t_reach())
	var me: = Vector2(self_ent.bx, self_ent.bz)
	if Vector2(t.bx, t.bz).distance_to(me) > reach:
		return false
	if Vector2(float(d.get("tx", me.x)), float(d.get("tz", me.y))).distance_to(me) > P54_STEP_U:
		return false
	_ctl("p54", "twitch kept still: server step %.2f u, target drawn %.1f u (reach %.1f)" % [
		Vector2(float(d.tx), float(d.tz)).distance_to(me), Vector2(t.bx, t.bz).distance_to(me), reach])
	return true


var _p53_held_at: = -1.0

func p53_note(held: bool) -> void :
	if not ctl_on:
		return
	if held:
		if _p53_held_at < 0.0:
			_p53_held_at = _now()
			_ctl("p53", "joystick held: hit not released (release in %d ms)" % int(p53_rel - _now()))
	elif _p53_held_at >= 0.0:
		_ctl("p53", "walk %d ms after the release (held %d ms)" % [int(_now() - p53_rel), int(_now() - _p53_held_at)])
		_p53_held_at = -1.0


func p56_swap_stage(which: String) -> void :
	var lf = get("login_flow")
	if lf == null or not is_instance_valid(lf) or lf.get("stage") == null:
		print("JOBSRO p56 no select stage")
		return
	var old = lf.stage
	var pend: Array = old.get("_pending") if old.get("_pending") is Array else []
	old.stop()
	old.queue_free()
	var path: = "res://scripts/ui/login/char_stage_orig.gd" if which == "orig" else "res://scripts/ui/login/char_stage.gd"
	var st = load(path).new()
	lf.add_child(st)
	lf.select.attach_stage(st)
	lf.stage = st
	st.start(self)
	if pend.size() >= 5:
		st.set_chars(pend[0], pend[1], pend[2], pend[3], int(pend[4]))
	print("JOBSRO p56 stage -> %s" % which)


var _p53_joy_arm: = {}

func p53_test_swing() -> void :
	if _p53_joy_arm.is_empty():
		return
	var arm: Dictionary = _p53_joy_arm
	_p53_joy_arm = {}
	_ctl("p53", "test press in %d ms (release in %d ms)" % [int(arm.ms), int(p53_rel - _now())])
	get_tree().create_timer(maxf(0.0, float(arm.ms)) / 1000.0).timeout.connect( func():
		_joy_script = {"deg": float(arm.deg), "until": Time.get_ticks_msec() + float(arm.secs) * 1000.0, "mag": 1.0}
		_self_snaps = 0)




func p53_multi_hit(rel: float) -> void :
	var wt: = _wt(self_id)
	if SkillFx.AUTO_SWING.has(wt):
		return
	if BASE_ATK.is_empty():
		BASE_ATK = JSON.parse_string(FileAccess.get_file_as_string("res://data/base_attacks.json"))
	var ba = BASE_ATK.get(wt)
	var offs = ba.get("hitOffsetsMs") if ba is Dictionary else null
	if not (offs is Array) or (offs as Array).size() < 2:
		return
	var first: = float(offs[0])
	var last: = float(offs[offs.size() - 1])
	if last > first:
		p53_rel = maxf(p53_rel, _now() + rel + (last - first))




func p59_manual_weapon() -> void :
	p78_manual_at = float(Time.get_ticks_msec())


	var ur = UiRoot.instance
	if ur != null and ur.get("macro") != null and ur.macro.has_method("p59_manual_weapon"):
		ur.macro.p59_manual_weapon()
	print("JOBSRO p59 manual weapon change: sent at once, nothing cancelled locally (p69)")


func p66_objstat() -> void :
	var cls: = {}
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var c: = n.get_class()
		cls[c] = int(cls.get(c, 0)) + 1
		for ch in n.get_children():
			stack.append(ch)
	var top: Array = cls.keys()
	top.sort_custom( func(x, y): return int(cls[x]) > int(cls[y]))
	var tparts: Array = []
	for i in mini(12, top.size()):
		tparts.append("%s %d" % [top[i], int(cls[top[i]])])
	var sz: = func(path: String, member: String) -> int:
		var sc = load(path)
		var v = sc.get(member) if sc != null else null
		return (v as Array).size() if v is Array else ((v as Dictionary).size() if v is Dictionary else -1)
	var caches: = {
		"matfix.keep": sz.call("res://scripts/matfix.gd", "_keep"), "matfix.done": sz.call("res://scripts/matfix.gd", "_done"), 
		"statics.keep": sz.call("res://scripts/statics.gd", "_keep"), "statics.keep_sig": sz.call("res://scripts/statics.gd", "_keep_sig"), 
		"chr.wfx": sz.call("res://scripts/character.gd", "_wfx"), "chr.ambs": sz.call("res://scripts/character.gd", "_ambs"), 
		"chr.scene_cache": sz.call("res://scripts/character.gd", "_scene_cache"), "ent.cache": sz.call("res://scripts/entity.gd", "_cache"), 
		"anim.moving": sz.call("res://scripts/anim.gd", "_moving_cache"), "anim.lib": sz.call("res://scripts/anim.gd", "_lib_cache"), 
		"fx.graphs": FxPlayer.graphs.size(), "fx.pools": FxPlayer.pools.size(), "fx.active": FxPlayer.active.size(), 
		"fx.pooled": FxPlayer.pools.values().reduce( func(acc, v): return acc + ((v as Array).size() if v is Array else 0), 0), 
		"fxmodel.pool": sz.call("res://scripts/fx/fx_model.gd", "_pool"), "fxmover.live": FxMover.live.size(), 
		"fxmat.mats": sz.call("res://scripts/fx/fx_mat.gd", "_materials"), "fxmat.tex": sz.call("res://scripts/fx/fx_mat.gd", "_textures"), 
		"glow.tex": sz.call("res://scripts/item_glow.gd", "_textures"), "itemdb.tex": sz.call("res://scripts/ui/item_db.gd", "_tex"), 
		"main.icon_cache": _icon_cache.size(), "ents": ents.size(), 
		"anim.libload": load("res://scripts/anim.gd").get("p_dbg_lib"), "fxmat.wload": load("res://scripts/fx/fx_mat.gd").get("p_dbg_wtex"), 
		"matfix.p324": sz.call("res://scripts/matfix.gd", "p324_mats"), 
	}
	print("JOBSRO objstat objs %d res %d nodes %d orphans %d vidMB %d staticMB %d | %s | %s" % [
		int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), 
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), 
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), int(OS.get_static_memory_usage() / 1048576.0), 
		", ".join(PackedStringArray(tparts)), JSON.stringify(caches)])




func p67_cloud_setup() -> void :
	Engine.max_fps = 30
	if get_tree().root.get_node_or_null("CloudKeyboard") == null:
		var kb: Node = load("res://scripts/ui/cloud_keyboard.gd").new()
		kb.name = "CloudKeyboard"
		get_tree().root.add_child.call_deferred(kb)
	print("JOBSRO cloud build: in-game keyboard, 30 fps")






func p68_ignore_word(l: Label3D, d: Dictionary, miss: bool, blocked: bool, has_crit: bool):
	if miss or blocked or str(d.get("kind", "")) == "heal":
		return null
	if not ((int(_num(d.get("hf"), 0.0)) & 32) != 0 or bool(d.get("ignore", false))):
		return null
	var w: Label3D = p_dn().word(l, 1)
	w.text = "IGNORE"
	w.modulate = Color(1, 1, 1)
	w.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	w.fixed_size = true
	w.pixel_size = l.pixel_size
	w.font_size = 17
	w.outline_size = 6
	w.no_depth_test = true
	w.render_priority = 127
	w.outline_render_priority = 126
	w.offset = Vector2(0, 52 if has_crit else 30)
	return w


func p68_state() -> void :
	var hb: = JSON.stringify(hotbar.get("pages", [])) if hotbar is Dictionary else "-"
	var mb = ui_root.macro if ui_root != null else null
	var mc: = JSON.stringify(mb.serialize_macro()) if mb != null and mb.has_method("serialize_macro") else "-"
	var bf: Array = []
	if ui_root != null and ui_root.get("self_buffs") is Array:
		for b in ui_root.self_buffs:
			if b is Dictionary:
				bf.append(str(b.get("groupId", "")))
	bf.sort()
	var sf: = FileAccess.get_file_as_string("user://settings.cfg") if FileAccess.file_exists("user://settings.cfg") else ""
	var cd: = ""
	if cam != null and cam.get("dist") != null:
		cd = "%.2f" % float(cam.dist)
	print("JOBSRO p68state hotbar %s/%d quick %s page %d macro %s/%d running %s buffs %s settings %s cam %s chat %d ch %d" % [
		hb.md5_text().left(8), hb.length(), JSON.stringify(quick_ids), int(hud.page), mc.md5_text().left(8), mc.length(), 
		str(mb.get("running")) if mb != null else "-", ",".join(bf), sf.md5_text().left(8), cd, 
		(hud.chat_lines as Array).size() if hud.get("chat_lines") is Array else -1, int(Net.channel)])
	var cds: Array = []
	for g in hud.cooldowns:
		if float(hud.cooldowns[g]) > _now():
			cds.append("%s:%ds" % [g, int((float(hud.cooldowns[g]) - _now()) / 1000.0)])
	print("JOBSRO p68state cooldowns %s" % ",".join(cds))








const P68_DASH_GROUPS: = ["warrior_frenzya_tount_sprint_a"]
const P68_DASH_MS: = 278.0
const P68_DASH_WAIT_MS: = 900.0
var p68_dash_at: = {}

func p68_group_of(sk: String) -> String:
	var us: = sk.rfind("_")
	return sk.left(us) if us > 0 and sk.substr(us + 1).is_valid_int() else sk

func p68_dash_fire(d: Dictionary) -> void :
	var g: = p68_group_of(str(d.get("skillId", d.get("groupId", ""))))
	if not (g in P68_DASH_GROUPS) or d.get("id") == null:
		return
	var id: = int(d.id)
	p68_dash_at[id] = float(Time.get_ticks_msec())
	if d.get("dash") is Dictionary and p73_dash(id, d.dash):
		return
	var to = d.get("to")
	var tx = d.get("tx") if d.get("tx") != null else (to.get("x") if to is Dictionary else null)
	var tz = d.get("tz") if d.get("tz") != null else (to.get("z") if to is Dictionary else null)
	if tx == null or tz == null:
		return
	var p: = {"id": id, "x": float(tx), "z": float(tz)}
	var ty = d.get("ty") if d.get("ty") != null else (to.get("y") if to is Dictionary else null)
	if ty != null:
		p["y"] = float(ty)
	p68_dash_at.erase(id)
	if id == self_id and self_ent != null:
		_self_blend = Vector3(float(tx) - self_ent.bx, float(tz) - self_ent.bz, P68_DASH_MS)
		self_target = Vector2(float(tx), float(tz))
		self_moving = false
		if p.has("y"):
			self_ent.by = float(p.y)
	elif ents.has(id):
		ents[id].on_stop(p)

func p68_dashing(id: int) -> bool:
	return p68_dash_at.has(id) and float(Time.get_ticks_msec()) - float(p68_dash_at[id]) <= P68_DASH_WAIT_MS





const P70_KNOCK_SPEED: = 37.5
const P70_NO_PUSH: = ["warrior_frenzya_tount_sprint_a"]

func p70_no_push(sid: String) -> bool:
	return p68_group_of(sid) in P70_NO_PUSH











var p72_table: = {}
var p72_rules: = {}
var p72_free_until: = 0.0
var _p72_q: = -1

func p72_take(d) -> void :
	var src = d
	if d is Dictionary:
		for k in ["groups", "table", "rows", "skills", "timing"]:
			if d.get(k) != null:
				src = d[k]
				break
	var n: = 0
	if d is Dictionary and src != d:
		for k in d:
			if not (d[k] is Dictionary or d[k] is Array):
				p72_rules[str(k)] = d[k]
		if d.get("reach") is Dictionary:
			p74_reach = d.reach
		if d.get("downAttackGroups") is Array:
			p74_down_ok = {}
			for g2 in d.downAttackGroups:
				p74_down_ok[str(g2)] = true
		if d.get("needsDownedGroups") is Array:
			p74_needs_down = {}
			for g3 in d.needsDownedGroups:
				p74_needs_down[str(g3)] = true
	if src is Dictionary:
		for g in src:
			if p72_put(str(g), src[g]):
				n += 1
	elif src is Array:
		for r in src:
			if r is Dictionary and p72_put(str(r.get("groupId", r.get("skillId", r.get("g", r.get("id", ""))))), r):
				n += 1
	print("JOBSRO p72 timing table: %d skill groups (keys %s)" % [n, str((d as Dictionary).keys()) if d is Dictionary else "array"])
	p79_take_move(d)
	p97_take(d)
	for g in ["warrior_twohanda_cry_b", "rog_daggera_slash_a", "sword_chain_a", "spear_stun_a", "warrior_frenzya_tount_sprint_a"]:
		if p72_table.has(g):
			print("JOBSRO p72 %s = %s" % [g, JSON.stringify(p72_table[g]).left(300)])

func p72_put(g: String, v) -> bool:
	if g == "":
		return false
	var ms: = -1.0
	var rules: = {}
	if v is float or v is int:
		ms = float(v)
	elif v is Array and not (v as Array).is_empty():
		p72_table[g] = {"free": float(v[v.size() - 1]), "levels": v, "rules": {}}
		return true
	elif v is Dictionary:
		for k in ["freeMs", "totalMs", "free", "ms", "untilFreeMs"]:
			if v.get(k) != null:
				ms = float(v[k])
				break
		rules = (v as Dictionary).duplicate()
	if ms < 0.0:
		return false
	p72_table[g] = {"free": ms, "rules": rules}

	var base: = p68_group_of(g)
	if base != g and ( not p72_table.has(base) or bool(p72_table[base].get("lv", false)) and float(p72_table[base].free) < ms):
		p72_table[base] = {"free": ms, "rules": rules, "lv": true}
	return true

func p72_has(g: String) -> bool:
	return p72_table.has(g)

func p72_on_sent(g: String, q: int) -> void :
	if not p72_table.has(g) or self_ent == null:
		return
	_p74_lock_g = ""
	if str(_skg().get(g, {}).get("target", "")) == "enemy" and p74_in_reach(g, _live_target()) == 0:
		_p74_lock_g = g
		_p72_q = q
		print("JOBSRO p74 %s out of range: lock at the server's start" % g)
		return
	var until: = _now() + p73_free_ms(g)
	p72_free_until = maxf(p72_free_until, _now() + p79_move_ms(g))
	_self_cast_until = maxf(_self_cast_until, until)
	_p72_q = q
	_ctl("p72", "%s free in %d ms (table), walk in %d ms" % [g, int(p73_free_ms(g)), int(p79_move_ms(g))])

func p72_err(d: Dictionary) -> void :
	if d.get("q") == null or int(d.q) != _p72_q:
		return
	p72_free_until = 0.0
	_self_cast_until = 0.0
	_p72_q = -1
	_p74_lock_g = ""



func p73_dir():
	if self_ent == null:
		return null
	var v: Vector2 = hud.joy_vec if hud != null else Vector2.ZERO
	if v.length() > 0.15 and cam != null:
		var gb: Array = cam.ground_basis()
		var gdir: Vector3 = gb[0] * - v.y + gb[1] * v.x
		var dir: = Vector2(gdir.x, - gdir.z).normalized()
		return atan2(dir.x, dir.y)
	return self_ent.rot_y if is_nan(self_ent.rot_draw) else self_ent.rot_draw



var p73_dash_hold: = {}

func p73_dash(id: int, ds: Dictionary) -> bool:
	if ds.get("x") == null or ds.get("z") == null:
		return false
	var ms: = maxf(1.0, _num(ds.get("ms"), P68_DASH_MS))
	var x: = float(ds.x)
	var z: = float(ds.z)
	p68_dash_at.erase(id)
	p73_dash_hold[id] = _now() + ms + 400.0
	if id == self_id and self_ent != null:
		if ds.get("fx") != null and ds.get("fz") != null and Vector2(float(ds.fx) - self_ent.bx, float(ds.fz) - self_ent.bz).length() > 3.0:
			self_ent.bx = float(ds.fx)
			self_ent.bz = float(ds.fz)
		_self_blend = Vector3(x - self_ent.bx, z - self_ent.bz, ms)
		self_target = Vector2(x, z)
		self_moving = false
		if ds.get("y") != null:
			self_ent.by = float(ds.y)
	elif ents.has(id):
		ents[id].p24k_slide(x, float(ds.y) if ds.get("y") != null else ents[id].by, z, ms)
	print("JOBSRO p73 dash id %d to %.1f,%.1f in %d ms" % [id, x, z, int(ms)])
	return true

func p73_dash_busy(id: int) -> bool:
	return p73_dash_hold.has(id) and _now() < float(p73_dash_hold[id])


var p73_return_until: = 0.0

func p73_return_begin(d: Dictionary) -> void :
	p73_return_until = _now() + _num(d.get("durationMs"), 10000.0)
	Net.p28_clear()
	auto_attack = false


func p73_free_ms(g: String) -> float:
	var e: Dictionary = p72_table.get(g, {})
	var lv = e.get("levels")
	if lv is Array and not (lv as Array).is_empty():
		var l: = p73_level(g)
		return float(lv[clampi(l - 1, 0, lv.size() - 1)]) if l > 0 else float(lv[lv.size() - 1])
	return float(e.get("free", 0.0))

func p73_level(g: String) -> int:
	var best: = 0
	var ks = self_info.get("knownSkills", []) if self_info is Dictionary else []
	var sw = ui_root.windows.get("mastery") if ui_root != null else null
	if sw != null and sw.get("me") is Dictionary and (sw.me.get("glv") as Dictionary).has(g):
		return int(sw.me.glv[g])
	for k in ks:
		var id: = str(k.get("id", "")) if k is Dictionary else str(k)
		if id.begins_with(g + "_"):
			var n: = id.substr(g.length() + 1)
			if n.is_valid_int():
				best = maxi(best, int(n))
	return best









const P74_CC: = ["st", "fz", "se", "stns", "fe"]
var p74_reach: = {}
var p74_down_ok: = {}
var p74_needs_down: = {}
var p74_lying: = {}
var p74_ft: = {}
var _p74_msg_at: = 0.0

func p74_statuses(d: Dictionary) -> void :
	if int(d.get("id", -1)) != self_id or not (d.get("statuses") is Array):
		return
	var ft: = {}
	for x in d.statuses:
		if not (x is Dictionary):
			continue
		var c: = str(x.get("code", ""))
		if c in P74_CC and auto_attack:
			auto_attack = false
			print("JOBSRO p74 %s ends the auto attack" % c)
		if c == "ft" and x.get("srcId") != null:
			ft = {"src": int(x.srcId), "until": float(x.get("expiresAt", 0))}
	if not ft.is_empty() and (p74_ft.is_empty() or int(p74_ft.src) != int(ft.src)):
		if ents.has(int(ft.src)):
			_select(int(ft.src))
		print("JOBSRO p74 Scorn: target forced to %d" % int(ft.src))
	p74_ft = ft

func p74_knock(d: Dictionary) -> void :
	var dst: = int(d.get("dst", -1))
	var ko: = _num(d.get("ko"), 0.0)
	if ko > 0.0:
		p88_mark_lying(d, dst, ko)
	if dst == self_id and auto_attack and (ko > 0.0 or _num(d.get("kb"), 0.0) > 0.0):
		auto_attack = false
		print("JOBSRO p74 knocked: the auto attack ends")
	elif ko > 0.0 and auto_attack and int(d.get("src", -1)) == self_id and dst == target_id:


		auto_attack = false
		_p21_pred_cancel("own knockdown")
		print("JOBSRO p129 my knockdown: the auto attack ends")

func p74_is_lying(id: int) -> bool:
	return p88_is_lying(id)

func p74_refuse(gid: String) -> bool:
	if str(_skg().get(gid, {}).get("target", "")) != "enemy":
		return false
	var t: = _live_target()
	if t < 0 or t == self_id:
		return false
	if p74_is_lying(t) and not p74_down_ok.is_empty() and not p74_down_ok.has(gid):
		p74_msg("You cannot do that to a target lying on the ground.")
		return true
	if p74_needs_down.has(gid) and not p74_is_lying(t):
		p74_msg("This skill needs a target lying on the ground.")
		return true
	return false

func p74_msg(t: String) -> void :
	if _now() - _p74_msg_at < 1500.0:
		return
	_p74_msg_at = _now()
	if ui_root != null and ui_root.has_method("toast"):
		ui_root.toast(t)

func p74_ft_target(gid: String, tid: int) -> int:
	if p74_ft.is_empty():
		return tid
	if Net.server_now() > float(p74_ft.get("until", 0)) and float(p74_ft.get("until", 0)) > 0.0:
		p74_ft = {}
		return tid
	if str(_skg().get(gid, {}).get("target", "")) != "enemy":
		return tid
	return int(p74_ft.src) if ents.has(int(p74_ft.src)) else tid


func p74_in_reach(gid: String, tid: int) -> int:
	if p74_reach.is_empty() or not ents.has(tid) or self_ent == null:
		return -1
	var e = ents[tid]
	var r: Dictionary = p74_reach
	var tr: = float(r.get("playerRadiusWu", 4))
	if str(e.kind) == "monster":
		var mr: = float((r.get("modelRadiusWu", {}) as Dictionary).get(str(e.get("model_key")), r.get("defaultRadiusWu", 4)))
		var cf: = float((r.get("classFactor", {}) as Dictionary).get(str(e.get("rarity")), 1.0)) if e.get("rarity") != null else 1.0
		tr = floorf(mr * cf)
	var radii: = float(r.get("playerRadiusWu", 4)) + tr
	var R: = 0.0
	var sr = (r.get("skillRangeWu", {}) as Dictionary).get(gid) if gid != "" else null
	if sr is Array and not (sr as Array).is_empty():
		var lv: = p73_level(gid)
		R = float(sr[clampi(lv - 1, 0, sr.size() - 1)] if lv > 0 else sr[sr.size() - 1])
	elif sr != null:
		R = float(sr)
	if R <= 0.0:
		var wr: Dictionary = r.get("weaponRangeWu", {})
		R = float(wr.get(_wt(self_id), wr.get("unarmed", 15)))
	if p74_needs_down.has(gid):
		R = 0.0
	var mx: = radii + R
	var u: = float(r.get("unitU", 0.15))
	var d_wu: = Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length() / u
	_p74_dbg = "gid %s tid %d kind %s model %s rarity %s tr %.1f radii %.1f R %.1f (weapon %s) max %.1f d_wu %.1f" % [gid, tid, str(e.kind), 
		str(e.get("model_key")), str(e.get("rarity")), tr, radii, R, _wt(self_id), mx, d_wu]
	return 1 if floorf(d_wu) <= floorf(mx) + float(r.get("toleranceWu", 2)) else 0


var _p74_lock_g: = ""

func p74_cast_started(d: Dictionary) -> void :
	if _p74_lock_g == "" or int(d.get("id", -1)) != self_id or bool(d.get("p42", false)):
		return
	var g: = str(d.get("groupId", ""))
	if g != _p74_lock_g:
		return
	_p74_lock_g = ""
	_ctl("p72", "%s free in %d ms (table, from the server's start), walk in %d ms" % [g, int(p73_free_ms(g)), int(p79_move_ms(g))])
	var until: = _now() + p73_free_ms(g)
	p72_free_until = maxf(p72_free_until, _now() + p79_move_ms(g))
	_self_cast_until = maxf(_self_cast_until, until)


func p77_ap_off(e) -> bool:
	if not (e is Dictionary) or str(e.get("kind", "")) != "action" or str(e.get("actionId", "")) != "autoPotion":
		return false
	var mb = ui_root.macro if ui_root != null else null
	return mb != null and mb.has_method("ap_master_on") and not mb.ap_master_on()


var p78_page: = -1
var p78_manual_at: = 0.0

func p78_page_changed(pg: int) -> void :
	if pg < 0 or pg > 3:
		return
	p78_page = pg
	if hotbar is Dictionary:
		hotbar["page"] = pg
	if ui_root != null:
		ui_root.set("_hotbar_save_at", Time.get_ticks_msec() + 1500.0)
var _p74_dbg: = ""





var p79_move: = {}
var _p79_lv: = {}

func p79_take_move(d) -> void :
	if not (d is Dictionary) or not (d.get("moveGroups") is Dictionary):
		return
	p79_move = {}
	_p79_lv = {}
	for k in d.moveGroups:
		var g: = str(k)
		var v = d.moveGroups[k]
		if not (v is float or v is int or (v is Array and not (v as Array).is_empty())):
			continue
		p79_move[g] = v
		var base: = p68_group_of(g)
		if base != g and (v is float or v is int):
			if not p79_move.has(base) or _p79_lv.has(base) and float(p79_move[base]) < float(v):
				p79_move[base] = float(v)
				_p79_lv[base] = true
	print("JOBSRO p79 moveGroups: %d groups" % p79_move.size())
	for g in ["warrior_twohanda_cry_b", "rog_daggera_slash_a", "sword_chain_a", "spear_stun_a", "warrior_frenzya_tount_sprint_a"]:
		if p79_move.has(g):
			print("JOBSRO p79 %s walk %s / skills %s" % [g, JSON.stringify(p79_move[g]), JSON.stringify(p72_table.get(g, {}).get("levels", p72_table.get(g, {}).get("free")))])

func p79_move_ms(g: String) -> float:
	var p97: = p97_joy_ms(g)
	if p97 >= 0.0:
		return p_hold_ms(g, p97)
	if not p79_move.has(g):
		return p73_free_ms(g)
	var v = p79_move[g]
	if v is Array:
		var l: = p73_level(g)
		return float(v[clampi(l - 1, 0, v.size() - 1)]) if l > 0 else float(v[v.size() - 1])
	return float(v)







const P88_WALK_GRACE_MS: = 400.0
var p88_since: = {}

func p88_mark_lying(d: Dictionary, dst: int, ko: float) -> void :
	if dst < 0:
		return
	var hit: = _now()
	if d.get("st") != null and d.get("hitMs") != null:
		hit = maxf(_now(), float(d.st) + float(d.hitMs) - (Net.server_now() - _now()))
	p74_lying[dst] = hit + ko
	p88_since[dst] = _now()
	print("JOBSRO p88 lying %d (knock by %s) for %d ms" % [dst, str(d.get("src")), int(hit + ko - _now())])

func p88_is_lying(id: int) -> bool:
	if id < 0:
		return false
	var e = ents.get(id)
	if e == null or bool(e.dead):
		p88_clear(id)
		return false
	if p74_lying.has(id):
		if _now() >= float(p74_lying[id]):
			p88_clear(id)
		elif bool(e.get("path_active")) and _now() - float(p88_since.get(id, 0.0)) > P88_WALK_GRACE_MS:
			p88_clear(id)
			return false
		else:
			return true
	return e.anim != null and bool(e.anim.get("down")) and bool(e.anim.get("_ko_timer_active"))

func p88_clear(id: int) -> void :
	p74_lying.erase(id)
	p88_since.erase(id)


var p90_combat_at: = -1000000.0

func p90_crumb(text: String) -> void :
	var b = get_node_or_null("/root/Bench")
	if b != null and b.has_method("p20zf_crumb"):
		b.p20zf_crumb(text)

func p90_mem(tag: String) -> void :
	var b = get_node_or_null("/root/Bench")
	if b != null and b.has_method("p90_event"):
		b.p90_event(tag)





func p91_take_ko(d: Dictionary) -> void :
	var id: = int(d.get("id", -1))
	if id < 0:
		return
	var until: = -1.0
	if d.get("koUntil") != null and float(d.koUntil) > 0.0:
		until = float(d.koUntil) - (Net.server_now() - _now())
	elif d.get("koMs") != null and float(d.koMs) > 0.0:
		until = _now() + float(d.koMs)
	if until > _now():
		p74_lying[id] = until
		p88_since[id] = _now()
		print("JOBSRO p91 lying %d from the entity snapshot for %d ms" % [id, int(until - _now())])







var _p92_done: = {}

func p92_target_dead(did: int) -> void :
	if did < 0 or did == self_id or _p92_done.has(did) or self_ent == null:
		return
	var mine: = did == target_id
	if not _p21_pred.is_empty() and int(_p21_pred.get("tid", -1)) == did:
		mine = true
	var w = Net.get("_p28_wait")
	if w is Dictionary and w.get("targetId") != null and int(w.targetId) == did:
		mine = true
	if not mine:
		return
	if _p92_done.size() > 200:
		_p92_done.clear()
	_p92_done[did] = true
	_p21_pred_cancel("target dead")
	if did == target_id:
		auto_attack = false
	var bot_on: bool = ui_root != null and ui_root.get("macro") != null and bool(ui_root.macro.get("running"))
	if bot_on:
		return
	if self_moving and not _joy_was_active and online and not p49_cc_locked():
		Net.send("move.stop", mv_stamp("move.stop", {}))
		print("JOBSRO p92 target %d died before we reached it: approach stopped at %.1f,%.1f" % [did, self_ent.bx, self_ent.bz])


var _p91b_kick: = false

func p91b_known_groups() -> Array:
	var out: Array = []
	for s in self_info.get("knownSkills", []):
		var gid: = str(s.get("groupId", s.get("id", ""))) if s is Dictionary else str(s)
		if gid != "":
			out.append(SkillFx.group_of_skill(gid) if SkillFx.group(gid).is_empty() else gid)
	return out





var p97_anim: = {}
var p97_nostop: = {}

func p97_take(d) -> void :
	if not (d is Dictionary):
		return
	if d.get("animGroups") is Dictionary:
		p97_anim = {}
		for k in d.animGroups:
			var v = d.animGroups[k]
			if v is float or v is int or (v is Array and not (v as Array).is_empty()):
				p97_anim[str(k)] = v
	p235_take(d)
	var ns = d.get("noStopGroups")
	if ns is Array or ns is Dictionary:
		p97_nostop = {}
		for k in ns:
			p97_nostop[str(k)] = true
	if d.get("animGroups") != null or ns != null:
		print("JOBSRO p97 animGroups %d, noStopGroups %d" % [p97_anim.size(), p97_nostop.size()])
		var top: = []
		for g in p97_anim:
			var v = p97_anim[g]
			top.append([float(v.max() if v is Array else v), g])
		top.sort()
		top.reverse()
		print("JOBSRO p97 longest animGroups %s; noStop %s" % [str(top.slice(0, 6)), str(p97_nostop.keys().slice(0, 14))])


func p97_joy_ms(g: String) -> float:
	var base: = p68_group_of(g)
	if p97_nostop.has(g) or p97_nostop.has(base):
		return 0.0
	var v = p97_anim.get(g, p97_anim.get(base))
	if v == null:
		return -1.0
	var ms: = 0.0
	if v is Array:
		var l: = p73_level(g)
		ms = float(v[clampi(l - 1, 0, v.size() - 1)]) if l > 0 else float(v[v.size() - 1])
	else:
		ms = float(v)
	ms += p235_wait_ms(g)
	if ms > P97_JOY_CAP_MS:
		print("JOBSRO p97 %s animGroups %d ms capped to %d" % [g, int(ms), int(P97_JOY_CAP_MS)])
	return clampf(ms, 0.0, P97_JOY_CAP_MS)

func p97_logout_counting() -> bool:
	var w = ui_root.windows.get("log_out") if ui_root != null and ui_root.get("windows") is Dictionary else null
	return w != null and is_instance_valid(w) and w.has_method("p97_counting") and bool(w.p97_counting())



var p97_noself: = {}

func p97_keyed_refusal(d: Dictionary, req: String) -> void :
	if str(d.get("key", "")) != "err.skill.needs_ally" or not req.begins_with("skill.cast"):
		return
	var rj = JSON.parse_string(req.substr(req.find(" ") + 1)) if req.find(" ") > 0 else null
	if rj is Dictionary and rj.get("groupId") != null:
		p97_noself[str(rj.groupId)] = true
	elif rj is Dictionary and rj.get("skillId") != null:
		p97_noself[p68_group_of(str(rj.skillId))] = true



func p97_protect_hint(id: int) -> void :
	var bf = load("res://scripts/fx/buff_fx.gd").instance
	if bf == null or not (bf.get("buffs") is Dictionary) or not (bf.buffs.get(id, {}) as Dictionary).has("revive_protection"):
		return
	if ui_root != null and ui_root.has_method("toast") and _now() - _p97_hint_at > 2000.0:
		_p97_hint_at = _now()
		ui_root.toast("Protected - that player cannot be attacked yet")
var _p97_hint_at: = -10000.0

const P97_JOY_CAP_MS: = 10000.0




const P134_PER_FRAME: = 6
var _p134_q: Array = []

func p134_retire(e: Node) -> void :
	if e == null or not is_instance_valid(e):
		return
	if e is Node3D:
		(e as Node3D).visible = false
	e.process_mode = Node.PROCESS_MODE_DISABLED
	_p134_q.append(e)

func p134_drain() -> void :
	var n: = 0
	while not _p134_q.is_empty() and n < P134_PER_FRAME:
		var e = _p134_q.pop_front()
		if e != null and is_instance_valid(e):
			e.queue_free()
		n += 1








func p156_net_unhook() -> void :
	var n = get_node_or_null("/root/Net")
	if n == null:
		return
	for f in ["pos_provider", "p28_state_fn", "p28_refuse_fn", "p28_imbue_fn", "p39_gone_fn", "p42_cast_fn", "p47_kind_fn", 
			"p47_cd_fn", "p49c_no_target_fn", "p73_dir_fn", "p_mv_act_fn"]:
		if n.get(f) is Callable:
			n.set(f, Callable())







func p160_stall_known(e: Node3D, id: int) -> void :
	var sw = ui_root.windows.get("stall") if ui_root != null and ui_root.get("windows") is Dictionary else null
	if sw == null or not (sw.get("boards") is Dictionary):
		return
	var st = sw.boards.get(id)
	if st is Dictionary:
		load("res://scripts/stall_look.gd").sync(e, st, true)




func p164_balance(d: Dictionary) -> void :
	if not (d.get("derived") is Dictionary) or not (self_info is Dictionary):
		return
	if not (self_info.get("derived") is Dictionary):
		self_info["derived"] = {}
	if d.derived.has("balance"):
		self_info.derived["balance"] = d.derived.balance





func p175_auto_stop(d: Dictionary) -> void :
	var id: = int(d.get("id", -1))
	_swing_seen.erase(id)
	if id != self_id:
		return
	auto_attack = false
	_p21_pred_cancel("auto.stop " + str(d.get("reason", "")))
	_ctl("rx", "auto.stop %s" % str(d.get("reason", "")))


var _p192_unseen: = {}

func p192_hit_unseen(src: int) -> void :
	if src < 0 or ents.has(src):
		return
	var now: = Time.get_ticks_msec()
	if now - int(_p192_unseen.get(src, -100000)) < 5000:
		return
	_p192_unseen[src] = now
	var t: = "hit by %d (not in view) ents=%d players=%d" % [src, ents.size(), ents.values().filter( func(e): return is_instance_valid(e) and str(e.kind) == "player").size()]
	print("JOBSRO " + t)
	_p21d_crumb(t)


func p208_sys(text: String) -> void :
	var cw = ui_root.win("chat") if ui_root != null else null
	if cw != null and cw.has_method("on_frame"):
		cw.on_frame("chat.recv", {"ch": "system", "text": text})
	if ui_root != null:
		ui_root.toast(text)


var p211_leader_target: = -1


func p212_foreign_gpet(e) -> bool:
	return e != null and str(e.kind) == "growth_pet" and e.get("p26_owner") != null and int(e.p26_owner) >= 0 and int(e.p26_owner) != self_id

func p212_owner_of(id: int) -> int:
	if id >= 0 and ents.has(id) and str(ents[id].kind) == "growth_pet" and ents[id].get("p26_owner") != null and int(ents[id].p26_owner) >= 0:
		return int(ents[id].p26_owner)
	return id





var p212_vseq: = -1
var p212_vat: = 0.0

func p212_vitals_fresh(d: Dictionary) -> bool:
	if d.get("seq") == null:
		return true
	if p212_vsock != int(Net.p212_sock):
		p212_vsock = int(Net.p212_sock)
		p212_vitals_reset()
	var sq: = int(d.seq)
	if p212_vseq >= 0 and sq < p212_vseq and p212_vseq - sq < 100000:
		return false
	p212_vseq = sq
	if d.get("at") != null:
		p212_vat = float(d.at)
	return true

func p212_stale_self_hp(d: Dictionary) -> bool:
	return d.get("st") != null and p212_vat > 0.0 and float(d.st) < p212_vat

func p212_vitals_reset() -> void :
	p212_vseq = -1
	p212_vat = 0.0
var p212_vsock: = -1


func p212_use_entry(e: Dictionary) -> void :
	if not online:
		return
	match str(e.get("kind", "")):
		"skill":
			if p49_cc_locked() or _p20q_mount_block():
				return
			if float(hud.cooldowns.get(str(e.groupId), 0.0)) > _now() + 1500.0:
				return
			if p24o_action_locked(str(e.groupId)):
				return
			_ctl("send", "skill.cast %s" % str(e.groupId))
			Net.send("skill.cast", _cast_msg(str(e.groupId), _live_target()))
		"item":
			p24v_use_entry(e)
		"action":
			var aid: = str(e.get("actionId", ""))
			if aid == "attack":
				_on_attack_btn()
			elif UiRoot.instance != null:
				var aw = UiRoot.instance.win("actions")
				if aw != null and aw.has_method("perform"):
					aw.perform(aid)





var p214_pets: = {}
var p214_pet_ids: = {"pet": -1, "gpet": -1}

func p214_pet_state(t: String, d: Dictionary) -> void :
	var kind: = "gpet" if t == "gpet.state" else "pet"
	var old: = int(p214_pet_ids.get(kind, -1))
	var eid: = int(d.get("entityId", -1)) if d.get("entityId") != null else -1
	var active: = bool(d.get("active", false)) and not bool(d.get("dead", false))
	if active and eid >= 0:
		if old >= 0 and old != eid:
			p214_pets.erase(old)
		p214_pets[eid] = kind
		p214_pet_ids[kind] = eid
	elif not active:
		for id in [old, eid]:
			if id >= 0 and p214_pets.has(id):
				p214_pets.erase(id)
				if ents.has(id) and id != self_id and not bool(d.get("dead", false)):
					remove_entity(id)
		p214_pet_ids[kind] = -1




const P214_UNSTICK_MS: = 6000.0
var p214_lock_since: = -1.0

func p214_unstick() -> bool:
	var now: = _now()
	if p214_lock_since < 0.0:
		p214_lock_since = now
		return false
	if now - p214_lock_since < P214_UNSTICK_MS:
		return false
	print("JOBSRO p214 unstick: rel %.0f table %.0f waiting %s logout %s" % [p53_rel - now, p72_free_until - now, str(Net.p28_waiting()), str(p97_logout_counting())])
	if p97_logout_counting():
		return false
	p53_rel = 0.0
	p72_free_until = 0.0
	Net.p28_clear()
	p214_lock_since = -1.0
	return true

var p214_feet_since: = -1.0

func p214_feet_unstick() -> void :
	var now: = _now()
	var locked: bool = (now < p53_rel or now < _self_down_until or p50_return_wait()) and not (self_ent != null and bool(self_ent.dead))
	if not locked:
		p214_feet_since = -1.0
		return
	if p214_feet_since < 0.0:
		p214_feet_since = now
		return
	if now - p214_feet_since < P214_UNSTICK_MS:
		return
	print("JOBSRO p214 feet unstick: rel %.0f down %.0f return %s cc %s" % [p53_rel - now, _self_down_until - now, str(p50_return_wait()), str(p49_cc_locked())])
	p53_rel = 0.0
	_self_down_until = 0.0
	p214_feet_since = -1.0



func p217_mem_step(tag: String) -> void :
	var b = get_node_or_null("/root/Bench")
	var s: = "MEMSTEP " + tag
	if b != null and b.has_method("p90_sample"):
		var m: Dictionary = b.p90_sample("p217")
		s += " | rss %d avail %d static %d vid %d tex %d objs %d nodes %d" % [int(m.get("rssMb", -1)), int(m.get("availMb", -1)), 
			int(m.get("staticMb", -1)), int(m.get("vidMb", -1)), int(m.get("texMb", -1)), int(m.get("objs", -1)), int(m.get("nodes", -1))]
	print("JOBSRO " + s)
	if b != null and b.has_method("p20zf_crumb"):
		b.p20zf_crumb(s)
	if b != null and b.has_method("p90_event"):
		b.p90_event("p217")


func p217_dev_stage(arg: String) -> void :
	if login_flow == null or not is_instance_valid(login_flow) or login_flow.get("stage") == null:
		print("JOBSRO p217stage: no login flow")
		return
	var st = login_flow.stage
	if arg == "off":
		st.stop()
		login_flow.p217_free_previews()
		return
	var anubis: = arg == "anubis"
	var n: = 1 if anubis else clampi(int(arg), 1, 4)
	var styles: = ["chinaman_warrior", "chinawoman_warrior", "europeman_warrior", "europewoman_knight"]
	var list_c: Array = []
	var eqs: Array = []
	var pls: Array = []
	var dvs: Array = []
	for i in n:
		list_c.append({"id": str(9000 + i), "name": "P217_%d" % i, "style": styles[i % 4], "level": 80})
		eqs.append({"weapon": "sword03", "chest": "heavy03_chest", "pants": "heavy03_pants", "head": "heavy03_head", 
			"shoulder": "heavy03_shoulder", "gloves": "heavy03_gloves", "boots": "heavy03_boots", "shield": "shield03"})
		pls.append({})
		dvs.append([])
	if anubis:
		list_c[0].style = "europewoman_knight"
		eqs[0] = {"avatarDress": "avatar_eu_wedding_dress", "avatarHat": "avatar_eu_wedding_hat", "avatarAttach": "avatar_carnival_attach"}
		dvs[0] = load("res://scripts/devil.gd").look_parts(true, "", 5)
	p217_mem_step("dev stage start (%s)" % arg)
	st.start(self)
	st.set_chars(list_c, eqs, pls, dvs, 0)






func p218_entity_fix(d: Dictionary) -> void :
	if str(d.get("modelKey", "")) == "tdefend_tower":
		var team: = str(load("res://scripts/event_ctf.gd").p218_tower_team.get(int(d.get("id", -1)), ""))
		if team == "":
			team = "red" if str(d.get("name", "")).to_lower().begins_with("red") else "blue"
		d["modelKey"] = "mob_tdefend_tower_red" if team == "red" else "mob_tdefend_tower_blue"
	if d.get("y") == null and d.get("fy") == null:
		var fy = _zone_def(zone_loaded).get("entityFloorY")
		if fy != null:
			d["y"] = float(fy)


func p219_water(mode: String, tint: String) -> void :
	if world_fx == null:
		return
	var n: = 0
	for w in world_fx.get("_water"):
		var m = w[0]
		if not (m is BaseMaterial3D):
			continue
		var bm: = m as BaseMaterial3D
		if not bm.has_meta("p219_orig"):
			bm.set_meta("p219_orig", [bm.albedo_color, bm.transparency, bm.blend_mode, bm.alpha_scissor_threshold])
		var o: Array = bm.get_meta("p219_orig")
		bm.albedo_color = Color(1, 1, 1, (o[0] as Color).a) if tint == "white" else o[0]
		match mode:
			"blend":
				bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				bm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			"add":
				bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			_:
				bm.transparency = o[1]
				bm.blend_mode = o[2]
		n += 1
	print("JOBSRO p219water %s %s: %d materials" % [mode, tint, n])





var _p221_doors: Array = []

func p221_grace_door(px: float, pz: float) -> void :
	if zone_loaded != "battle_arena_random":
		return
	var evc = load("res://scripts/event_ctf.gd").instance
	if evc == null or not evc.p221_grace_on():
		return
	p221_load_doors()
	for d in _p221_doors:
		var dz: float = d[0]
		var s: float = d[1]
		if px < float(d[2]) or px > float(d[3]):
			continue
		if s * (pz - dz) > 0.0 and s * (nav.out_z - dz) < P221_DOOR_IN:
			nav.out_z = dz + s * P221_DOOR_IN




const P221_DOOR_IN: = 1.0

func p221_grace_target(pos: Vector2, tgt: Vector2) -> Vector2:
	if zone_loaded != "battle_arena_random":
		return tgt
	var evc = load("res://scripts/event_ctf.gd").instance
	if evc == null or not evc.p221_grace_on():
		return tgt
	p221_load_doors()
	for d in _p221_doors:
		var dz: float = d[0]
		var s: float = d[1]
		if pos.x < float(d[2]) or pos.x > float(d[3]):
			continue
		if s * (pos.y - dz) > 0.0 and s * (tgt.y - dz) < P221_DOOR_IN:
			tgt.y = dz + s * P221_DOOR_IN
	return tgt

func p221_load_doors() -> void :
	if not _p221_doors.is_empty():
		return
	var L = JSON.parse_string(FileAccess.get_file_as_string("res://data/tdefend_layout.json"))
	if not (L is Dictionary):
		return
	for side in ["south", "north"]:
		var b = L.bases[side]
		_p221_doors.append([float(b.door.from[1]), -1.0 if side == "south" else 1.0, float(b.walkArea.minX) - 1.0, float(b.walkArea.maxX) + 1.0])





var p235_waits: = {}
var p235_clip: = {}

func p235_take(d: Dictionary) -> void :
	if d.get("waitGroups") is Dictionary:
		p235_waits = {}
		for k in d.waitGroups:
			p235_waits[str(k)] = d.waitGroups[k]
		print("JOBSRO p235 waitGroups %d" % p235_waits.size())
	if p235_clip.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_wait_clip.json")) if FileAccess.file_exists("res://data/skill_wait_clip.json") else null
		p235_clip = j.wait if j is Dictionary and j.get("wait") is Dictionary else {"_": 1}

func p235_wait_ms(g: String) -> float:
	var base: = p68_group_of(g)
	if not (p235_clip.has(g) or p235_clip.has(base)):
		return 0.0
	var v = p235_waits.get(g, p235_waits.get(base))
	if v == null:
		return 0.0
	if v is Array:
		var l: = p73_level(g)
		return float(v[clampi(l - 1, 0, v.size() - 1)]) if l > 0 else float(v[v.size() - 1])
	return float(v)


func _p271_hitch(gid: String) -> void :
	var w0: = FxPlayer.warm_log.duplicate()
	var m0: = FxMat.material_count()
	FxPlayer.p271_log = []
	var b0: = FxPlayer.st_built
	var as0: = FxPlayer.st_async
	var pd0: = int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))
	var ps0: = int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))
	var t0: = Time.get_ticks_usec()
	_fxtest(gid, 0.0)
	var cast_us: = Time.get_ticks_usec() - t0
	var last: = Time.get_ticks_usec()
	var mx: = 0.0
	var over: = []
	var n: = 0
	while Time.get_ticks_usec() - t0 < 2000000:
		await get_tree().process_frame
		var now: = Time.get_ticks_usec()
		var ms: = float(now - last) / 1000.0
		last = now
		n += 1
		mx = maxf(mx, ms)
		if ms > 25.0:
			over.append(snappedf(ms, 0.1))
	print("JOBSRO HITCHKEYS %s %s" % [gid, str(FxPlayer.p271_log)])
	FxPlayer.p271_log = null
	print("JOBSRO HITCH %s cast %.1f ms max %.1f ms frames %d over25 %s warm_variants %d | new materials %d trees built %d async %d pipeline draw %d spec %d" % [gid, float(cast_us) / 1000.0, mx, n, str(over), int(FxPlayer.warm_log.get("variants", 0)), FxMat.material_count() - m0, FxPlayer.st_built - b0, FxPlayer.st_async - as0, int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)) - pd0, int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)) - ps0])

func _p271_warm(groups: Array) -> void :
	var t0: = Time.get_ticks_msec()
	var n: = SkillFx.warmup(self_ent, groups, [_wt(self_id)])
	_p274_warm_anims(groups)
	while not FxPlayer._warm_q.is_empty() or not FxPlayer._warm_hold.is_empty() or not FxPlayer._jobs.is_empty() or not FxPlayer._pending.is_empty():
		await get_tree().process_frame
	print("JOBSRO WARMDONE entries %d in %d ms log %s" % [n, Time.get_ticks_msec() - t0, str(FxPlayer.warm_log)])




func _p274_warm_anims(groups: Array) -> void :
	if self_ent == null or self_ent.anim == null:
		return
	var an = self_ent.anim
	var todo: = []
	for gid in groups:
		var def: Dictionary = an.skill_def(str(gid))
		var clip = def.get("clip")
		if not (clip is Dictionary):
			continue
		var glb: String = str(clip.get("woman" if an.female else "man", ""))
		if glb == "" or not ResourceLoader.exists("res://assets/" + glb):
			continue
		todo.append([str(gid), def, "res://assets/" + glb])
	var t0: = Time.get_ticks_msec()



	var pbs = get_node_or_null("/root/Bench")
	while pbs != null and pbs.has_method("p_streaming") and pbs.p_streaming():
		await get_tree().process_frame
		if self_ent == null or not is_instance_valid(self_ent) or self_ent.anim != an:
			return
	var nxt: = 0
	for ii in todo.size():
		while nxt < todo.size() and nxt - ii < P_CLIP_INFLIGHT:
			ResourceLoader.load_threaded_request(todo[nxt][2])
			nxt += 1
		var it: Array = todo[ii]
		while ResourceLoader.load_threaded_get_status(it[2]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		if self_ent == null or not is_instance_valid(self_ent) or self_ent.anim != an:
			return
		var _keep = ResourceLoader.load_threaded_get(it[2])
		var pbg = get_node_or_null("/root/Bench")
		while pbg != null and pbg.has_method("p_bg_allow") and not pbg.p_bg_allow():
			await get_tree().process_frame
		if self_ent == null or not is_instance_valid(self_ent) or self_ent.anim != an:
			return
		an._skill_lib(it[0], it[1])
		await get_tree().process_frame
	print("JOBSRO p274 anim warm %d clips in %d ms" % [todo.size(), Time.get_ticks_msec() - t0])


func _p276_hotbar_groups() -> Array:
	var out: = {}
	var hb = self_info.get("hotbar", {})
	if hb is Dictionary:
		for pg in hb.get("pages", []):
			if pg is Array:
				for e in pg:
					if e is Dictionary and str(e.get("kind", "")) == "skill":
						var gid0: = str(e.get("groupId", ""))
						var gid: = gid0 if SkillFx.data().groups.has(gid0) else SkillFx.group_of_skill(gid0)
						if gid != "":
							out[gid] = true
	return out.keys()




func p280_quick_entry(i: int) -> Dictionary:
	var q = quick_ids[i] if i >= 0 and i < quick_ids.size() else null
	if q is Dictionary:
		return q
	return {"kind": "item", "itemDefId": str(q)} if q != null else {}

func p280_quick_disc(i: int) -> Dictionary:
	var e: = p280_quick_entry(i)
	var iid: = str(e.get("itemDefId", ""))
	var gear: bool = load("res://scripts/ui/item_db.gd").is_equippable(load("res://scripts/ui/item_db.gd").def(iid))
	return {"icon": _icon(p342_icon_key(iid)), "count": "" if gear else _item_count(iid), 
		"itemId": iid, "missing": p24v_missing(e)}


func p281_sample_bag(n: int, page: int) -> void :
	var Db = load("res://scripts/ui/item_db.gd")
	Db._load()
	var bag_s: Array = []
	bag_s.resize(n)
	var want: = {"consumable": 10, "weapon": 6, "armor": 6, "accessory": 4, "avatar": 2, "petScroll": 1, "elixir": 2}
	var got: = {}
	var i: = 0
	for id in Db._items:
		var t: = str(Db._items[id].get("type", ""))
		if not want.has(t) or int(got.get(t, 0)) >= int(want[t]) or i >= n:
			continue
		if Db.icon_tex(str(id)) == null:
			continue
		got[t] = int(got.get(t, 0)) + 1
		bag_s[i] = {"itemId": str(id), "qty": (1 + (i * 37) % 250) if t == "consumable" or t == "elixir" else 1, "uid": "s%d" % i}
		i += 3 if i % 5 == 0 else 1
	var eq: = {}
	if self_ent != null and self_ent.chr != null:
		for slot in self_ent.chr._equipped:
			if not str(slot).begins_with("devil_"):
				eq[str(slot)] = {"itemId": str(self_ent.chr._equipped[slot]), "uid": "e" + str(slot)}
	var inv = ui_root.inventory if ui_root != null else null
	if inv == null:
		return
	ui_root.p281_test = true
	inv._set_inventory({"bag": bag_s, "equip": eq, "gold": 922928467})
	if not inv.visible:
		inv.open()
	ui_root.p282_raise(inv)
	inv.p281_set_page(page)
	print("JOBSRO p281bag %d items, types %s, page %d/%d" % [i, JSON.stringify(got), inv.p281_page + 1, inv.p281_pages()])


func p281_cycle(n: int) -> void :
	var inv = ui_root.inventory if ui_root != null else null
	if inv == null:
		return
	if inv.visible:
		inv.close()
	await get_tree().create_timer(1.0).timeout
	var base: = [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)]
	print("JOBSRO p281cycle base nodes %d vram %.1f MB" % [int(base[0]), float(base[1]) / 1048576.0])
	for c in n:
		inv.open()
		var t0: = Time.get_ticks_msec()
		while (inv.preview == null or not inv.preview.has_image) and Time.get_ticks_msec() - t0 < 6000:
			await get_tree().process_frame
		var open_nodes: = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		var open_vram: = float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0
		var ms: = Time.get_ticks_msec() - t0
		inv.close()
		await get_tree().create_timer(1.0).timeout
		print("JOBSRO p281cycle %d render %d ms open nodes %d vram %.1f MB | closed nodes %d vram %.1f MB preview %s orphans %d" % [c + 1, ms, 
			open_nodes, open_vram, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), 
			float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0, "freed" if inv.preview == null else "ALIVE", 
			int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
	print("JOBSRO p281cycle done")


var p300_glow: CanvasLayer = null




func p342_icon_key(iid: String) -> String:
	var k: = str(ITEMIC.get(iid, {}).get("icon", "")) if ITEMIC.get(iid) is Dictionary else ""
	if k != "":
		return k
	var Db = load("res://scripts/ui/item_db.gd")
	if iid.begins_with("gift_"):
		var b: String = Db.p288_base(iid)
		k = str(ITEMIC.get(b, {}).get("icon", "")) if ITEMIC.get(b) is Dictionary else ""
		if k != "":
			return k
	return Db.icon_name(iid) if iid != "" else ""






var p343_rev_pick: = -1
var p343_rev_at: = 0.0

func p343_note_pick(id: int) -> void :
	if id >= 0 and id != self_id and ents.has(id) and str(ents[id].kind) == "player" and bool(ents[id].dead):
		p343_rev_pick = id
		p343_rev_at = _now()

func p343_pick_ok() -> bool:
	return p343_rev_pick >= 0 and _now() - p343_rev_at < 120000.0 and ents.has(p343_rev_pick) and str(ents[p343_rev_pick].kind) == "player" and bool(ents[p343_rev_pick].dead)

func p343_no_revive_target(gid: String, msg: Dictionary) -> bool:
	if str(_skg().get(gid, {}).get("kind", "")) != "revive" or msg.has("targetId"):
		return false
	if ui_root != null:
		ui_root.toast("Select a dead player to resurrect.")
	return true


const P351_SRV_KEYS: = ["v", "attack", "buffs", "attack2", "buffs2", "radiusU", "skipChampions", "skipGiants", "skipUniques", 
	"autoAttackFiller", "roam", "noLimit", "speedItem"]

func p351_check() -> void :
	var mb = ui_root.macro if ui_root != null else null
	if mb == null:
		print("JOBSRO p351check brain FAIL no macro brain")
		return
	if mb.char_id == null:
		mb.char_id = "p351test"
	var want: = {"radiusU": 150, "skipUniques": false, "autoAttackFiller": false, 
		"autoBerserk": true, "autoDevil": true, "autoPick": false, "petAttack": false, 
		"dontAttack": true, "autoAcceptRes": true, "autoRes": true, "useResScroll": true, "buffParty": true}
	mb.set_config(want)
	var full: Dictionary = mb.serialize_macro()
	for pass_n in ["stripped", "full"]:
		var srv: = {}
		for kk in full:
			if pass_n == "full" or kk in P351_SRV_KEYS:
				srv[kk] = full[kk]
		mb.hydrate_macro(mb.char_id, JSON.parse_string(JSON.stringify(srv)))
		for kk in want:
			var got = mb.cfg.get(kk)
			var ok: bool = (float(got) == float(want[kk])) if kk == "radiusU" else (got == want[kk])
			print("JOBSRO p351check %s %s %s (got %s)" % [pass_n, kk, "PASS" if ok else "FAIL", str(got)])
	mb.set_config({"radiusU": 30, "skipChampions": false, "skipGiants": false, "skipUniques": true, "autoAttackFiller": true, 
		"noLimit": false, "autoBerserk": false, "autoDevil": false, "autoPick": true, "petAttack": true, 
		"dontAttack": false, "autoAcceptRes": false, "autoRes": false, "useResScroll": false, "buffParty": false})






var p355_held: Array = []

func p355_world_wait() -> bool:
	return online and not _wr_pending.is_empty()

func p355_release() -> void :
	if p355_held.is_empty():
		return
	var h: Array = p355_held
	p355_held = []
	print("JOBSRO p355 held skill press sent after world.ready")
	get_tree().create_timer(0.3).timeout.connect( func(): _on_hud_slot(int(h[0]), int(h[1]), int(h[2])))







const P356_REACH: = 20.0
const P356_TIMEOUT_MS: = 8000.0
var p356: = {}

func p356_single_revive(gid: String) -> bool:
	var g: Dictionary = _skg().get(gid, {})
	return str(g.get("target", "")) == "corpse" and str(g.get("kind", "")) == "revive" and not gid.contains("_group_")

func p356_far(gid: String, msg: Dictionary) -> bool:
	if not p356_single_revive(gid) or msg.get("targetId") == null or self_ent == null:
		return false
	var t = ents.get(int(msg.targetId))
	if t == null or not t.dead:
		return false
	return Vector2(t.bx - self_ent.bx, t.bz - self_ent.bz).length() > P356_REACH

func p356_start(gid: String, msg: Dictionary, pg: int, row: int, idx: int) -> void :
	p356 = {"gid": gid, "tid": int(msg.targetId), "at": _now(), "pg": pg, "row": row, "idx": idx, "sent": -1000000000000.0}
	print("JOBSRO p356 revive %s: walking to %d" % [gid, int(msg.targetId)])
	p356_walk()

func p356_walk() -> void :
	var t = ents.get(int(p356.tid))
	if t == null or self_ent == null:
		return
	var me: = Vector2(self_ent.bx, self_ent.bz)
	var to: = Vector2(t.bx, t.bz)
	var goal: = to + (me - to).normalized() * (P356_REACH * 0.6) if me.distance_to(to) > 0.1 else to
	Net.send("move.click", mv_stamp("move.click", {"x": snappedf(goal.x, 0.01), "z": snappedf(goal.y, 0.01)}))
	p356.sent = _now()

func p356_tick() -> void :
	if p356.is_empty():
		return
	var t = ents.get(int(p356.tid))
	var why: = ""
	if self_ent == null or self_ent.dead:
		why = "self dead"
	elif t == null or not t.dead:
		why = "target revived / gone"
	elif _now() - float(p356.at) > P356_TIMEOUT_MS:
		why = "timeout"
	elif hud != null and hud.joy_vec.length() > 0.1:
		why = "joystick"
	if why != "":
		print("JOBSRO p356 revive walk cancelled: %s" % why)
		p356 = {}
		return
	if Vector2(t.bx - self_ent.bx, t.bz - self_ent.bz).length() <= P356_REACH:
		var h: = p356
		p356 = {}
		print("JOBSRO p356 in reach - casting %s" % str(h.gid))
		_on_hud_slot(int(h.pg), int(h.row), int(h.idx))
		return
	if _now() - float(p356.sent) > 1500.0:
		p356_walk()


func p357_check(gid: String, keep: = false) -> void :
	if ui_root == null:
		print("JOBSRO p357check FAIL no ui")
		return
	ui_root.open_window("mastery")
	var sw = ui_root.win("mastery") if ui_root.has_method("win") else null
	if sw == null or not sw.has_method("p83_bar"):
		print("JOBSRO p357check FAIL no mastery window")
		return
	sw.p83_bar(true)
	var opened: bool = sw.p83_bar_open()
	var pg: int = int(sw.p83_sb.page)
	var hb: Dictionary = hotbar if hotbar is Dictionary else {}
	var before: = JSON.stringify(hb.get("pages", []))
	sw.p85_bar_add(gid)
	var pages: Array = (hotbar.get("pages", []) if hotbar is Dictionary else [])
	var found: = -1
	if pg < pages.size() and pages[pg] is Array:
		for i in (pages[pg] as Array).size():
			var en = pages[pg][i]
			if en is Dictionary and str(en.get("groupId", "")) == gid:
				found = i
	print("JOBSRO p357check %s bar open %s page F%d slot %d changed %s" % ["PASS" if opened and found >= 0 else "FAIL", str(opened), pg + 1, found, str(before != JSON.stringify(pages))])
	if not keep:
		sw.p83_bar(false)






var p380_dead: = {}
var p380_zone: = ""

func p380_mark_dead(id: int) -> void :
	if id == self_id:
		return
	var en = ents.get(id)
	if en != null and str(en.get("kind")) == "player":
		p380_dead[id] = true

func p380_keep_dead(d: Dictionary) -> Dictionary:
	var id: = int(d.get("id", -1))
	if not p380_dead.has(id):
		return d
	if d.get("dead") == null:
		var c: = d.duplicate()
		c["dead"] = true
		return c
	if not bool(d.dead):
		p380_dead.erase(id)
	return d

func p380_zone_check(zid: String) -> void :
	if zid != p380_zone:
		p380_dead.clear()
		p380_zone = zid












const P394_BUDGET_MS: = 8
const P394_FIRST: = 4
const P394_WAIT_MS: = 3000.0
var _p394_q: Array = []
var _p394_after: Array = []
var _p394_req: = {}
var p394_stats: = {}

func _p394_warm() -> void :






	if self_ent == null or not is_instance_valid(self_ent):
		return
	print("JOBSRO warm-ups start (art %s)" % ("up" if p_still_covered() else "gone"))
	if load("res://scripts/settings_store.gd").p_low_ram():


		SkillFx.warmup(self_ent, SkillFx.groups_from_self(self_info), [_wt(self_id)], [], 1)
		p_warm_rest()
	else:
		SkillFx.warmup(self_ent, SkillFx.groups_from_self(self_info), [_wt(self_id)])
	p_p274_wrap(_p276_hotbar_groups())
	p_warm_watch()

func p394_gear_paths(e: Dictionary) -> Array:
	var out: Array = []
	if str(e.get("kind", "")) != "player":
		return out
	var app = e.get("appearance")
	if not (app is Dictionary):
		return out
	var style: = str(app.get("style", "chinaman_warrior"))
	out.append("res://assets/characters/%s/base.glb" % style)
	var fem: = style.contains("woman")
	var defs: Dictionary = CharacterScript.item_defs()
	if app.get("equip") is Dictionary:
		for slot in app.equip:
			var iid = app.equip[slot]
			if iid == null or str(iid) == "":
				continue
			var def = defs.get(str(iid), {})
			if not (def is Dictionary) or not (def.get("v") is Dictionary):
				continue
			var vis = def.v.get("female" if fem else "male", {})
			if vis is Dictionary and str(vis.get("model", "")) != "":
				out.append("res://assets/" + str(vis.model))
	return out

func p394_spawn(list: Array) -> void :
	_p394_q.clear()
	var me: = Vector2(self_ent.bx, self_ent.bz) if self_ent != null else Vector2.ZERO
	var rest: Array = []
	for e in list:
		if not (e is Dictionary) or int(e.get("id", -1)) == self_id:
			continue
		if str(e.get("kind", "")) == "ground_item":
			_add_entity(e)
			continue
		var dx: = float(e.get("x", 0.0)) - me.x
		var dz: = float(e.get("z", 0.0)) - me.y
		rest.append([dx * dx + dz * dz, e])
	rest.sort_custom( func(a, b): return float(a[0]) < float(b[0]))
	var now: = float(Time.get_ticks_msec())
	for i in rest.size():
		var e: Dictionary = rest[i][1]
		if i < P394_FIRST:
			_add_entity(e)
			continue
		var paths: Array = []
		if p398_spawn_lite(rest, i):
			_p394_q.append([e, paths, now])
			continue
		for path in p394_gear_paths(e):
			if CharacterScript._scene_cache.has(path) or not ResourceLoader.exists(path):
				continue
			if not _p394_req.has(path):
				ResourceLoader.load_threaded_request(path)
				_p394_req[path] = true
			paths.append(path)
		_p394_q.append([e, paths, now])
	p394_stats = {"n": rest.size(), "frames": 0, "t0": now, "ms": 0}
	if not _p394_q.is_empty():
		print("JOBSRO p394 crowd: %d bodies, %d now, %d queued, %d gear files loading" % [rest.size(), mini(rest.size(), P394_FIRST), _p394_q.size(), _p394_req.size()])


func _p394_gear_ready(item: Array) -> bool:
	var paths: Array = item[1]
	var left: Array = []
	for path in paths:
		var st: = ResourceLoader.load_threaded_get_status(path) if _p394_req.has(path) else ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			left.append(path)
			continue
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res = ResourceLoader.load_threaded_get(path)
			if res is PackedScene and not CharacterScript._scene_cache.has(path):
				CharacterScript._scene_cache[path] = res
				CharacterScript.p21d_used[path] = Time.get_ticks_msec()
		_p394_req.erase(path)
	item[1] = left
	return left.is_empty() or float(Time.get_ticks_msec()) - float(item[2]) > P394_WAIT_MS

func _p394_tick() -> void :
	if _p394_q.is_empty():
		if not _p394_after.is_empty():
			var cbs: = _p394_after.duplicate()
			_p394_after.clear()
			for cb in cbs:
				if (cb as Callable).is_valid():
					(cb as Callable).call()
		return
	if not _zsw.is_empty():
		return
	var t0: = Time.get_ticks_msec()
	var n: = 0
	while not _p394_q.is_empty() and (n == 0 or Time.get_ticks_msec() - t0 < P394_BUDGET_MS):
		if not _p394_gear_ready(_p394_q[0]):
			break
		var item: Array = _p394_q.pop_front()
		_add_entity(item[0])
		n += 1
	p394_stats.frames = int(p394_stats.get("frames", 0)) + 1
	if _p394_q.is_empty():
		p394_stats.ms = int(float(Time.get_ticks_msec()) - float(p394_stats.get("t0", 0.0)))
		print("JOBSRO p394 crowd built: %d bodies in %d frames, %d ms" % [int(p394_stats.get("n", 0)), int(p394_stats.frames), int(p394_stats.ms)])
		_p394_tick()



func p394_switch_release() -> void :
	p217_mem_step("switch release start")
	_p394_q.clear()
	_p394_after.clear()
	for p in EntityScript._cache.keys():
		if not str(p).contains("/drops/"):
			EntityScript._cache.erase(p)
	_strip_keeps(MatFixS._keep)
	p23n_zone_release()
	CharacterScript.p21d_trim(0.0)
	var an = load("res://scripts/anim.gd")
	an._lib_cache.clear()
	an._moving_cache.clear()
	p217_mem_step("switch release done")





func p394_start_zone() -> String:
	if Net.bridge_mode or FileAccess.file_exists("user://start.txt") or OS.has_feature("editor"):
		return DEFAULT_ZONE



	if _zone_def("login_roc").is_empty() or not FileAccess.file_exists("res://zones/login_roc/heights.bin"):
		return DEFAULT_ZONE
	return "login_roc"








const P398_MARGIN: = 0
const P398_DWELL_MS: = 3000
const P398_PROMOTE_PER_TICK: = 1
const P398_AGGRO_MS: = 8000.0
static var p398_enabled: = true
var _p398_next: = 0
var _p398_aggro: = {}
var _p398_wait: = {}
var p398_stats: = {}

var p398_n_override: = -1

func p398_n() -> int:
	if p398_n_override >= 0:
		return p398_n_override
	var ss = load("res://scripts/settings_store.gd").instance
	if ss == null or not is_instance_valid(ss) or not ss.has_method("get_value"):
		return 1000000
	var v = ss.get_value("show_players")
	return p_pvr_cap(int(v) if v != null and str(v).is_valid_int() else 10)

func p398_note(d: Dictionary) -> void :
	var tgt: = int(d.get("targetId", -1)) if d.get("targetId") != null else -1
	if tgt != self_id or self_id < 0:
		return
	for k in ["id", "casterId", "src", "attackerId"]:
		if d.get(k) != null:
			_p398_aggro[int(d.get(k))] = float(Time.get_ticks_msec()) + P398_AGGRO_MS
			return

func p398_keep() -> Dictionary:
	var out: = {}
	var now: = float(Time.get_ticks_msec())
	if target_id >= 0:
		out[target_id] = true
	var lt = get("p211_leader_target")
	if lt != null and int(lt) >= 0:
		out[int(lt)] = true
	for k in FxPlayer.p99_attackers:
		if float(FxPlayer.p99_attackers[k]) > now:
			out[int(k)] = true
	for k in load("res://scripts/event_arena.gd").p398_carriers:
		out[int(k)] = true
	for k in _p398_aggro.keys():
		if float(_p398_aggro[k]) > now:
			out[int(k)] = true
		else:
			_p398_aggro.erase(k)
	if ui_root != null and is_instance_valid(ui_root):
		var pm = ui_root.get("party_members") if not p398_event_room() else null
		if pm is Array:
			for m in pm:
				if m is Dictionary and m.get("entityId") != null:
					out[int(m.entityId)] = true
		var ws = ui_root.get("windows")
		if ws is Dictionary:
			var tw = ws.get("trade")
			if tw != null and is_instance_valid(tw):
				var ses = tw.get("session")
				if ses is Dictionary and ses.get("partnerId") != null:
					out[int(ses.partnerId)] = true
				var inc = tw.get("incoming")
				if inc is Dictionary and inc.get("fromId") != null:
					out[int(inc.fromId)] = true
			var sw = ws.get("stall")
			if sw != null and is_instance_valid(sw):
				var vw = sw.get("view")
				if vw is Dictionary and vw.get("ownerId") != null:
					out[int(vw.ownerId)] = true
	return out

func p398_full_count() -> int:
	var n: = 0
	for id in ents:
		var e = ents[id]
		if id != self_id and is_instance_valid(e) and e.kind == "player" and not e.p398_lite:
			n += 1
	return n


func p398_start_lite(id: int) -> bool:
	if not p398_enabled:
		return false
	if p398_keep().has(id):
		return false
	if p_pvr():
		return true
	return p398_full_count() >= p398_n()


func p398_spawn_lite(rest: Array, i: int) -> bool:
	if not p398_enabled:
		return false
	var e: Dictionary = rest[i][1]
	if str(e.get("kind", "")) != "player":
		return false
	if p398_keep().has(int(e.get("id", -1))):
		return false
	var rank: = 0
	for j in i:
		if str((rest[j][1] as Dictionary).get("kind", "")) == "player":
			rank += 1
	return rank >= (mini(p398_n(), P_PVR_ENTRY_BODIES) if p_pvr() else p398_n())

func p398_tick() -> void :
	var now: = Time.get_ticks_msec()
	if now < _p398_next or not p398_enabled or self_ent == null or not is_instance_valid(self_ent) or not _zsw.is_empty():
		return
	_p398_next = now + (500 if p_pvr() else 125)
	var n: = p398_n()
	var keep: = p398_keep()
	var me: = Vector2(self_ent.bx, self_ent.bz)
	var list: Array = []
	var p398_view: = cam if p398_event_room() and cam != null and is_instance_valid(cam) else null
	for id in ents:
		var e = ents[id]
		if id == self_id or not is_instance_valid(e) or e.kind != "player" or e.is_queued_for_deletion():
			continue
		var p398_d: = me.distance_squared_to(Vector2(e.bx, e.bz))
		if not e.p398_lite:
			p398_d *= P398_STICKY
		if p398_view != null and not p398_view.is_position_in_frustum((e as Node3D).global_position + Vector3(0.0, 1.0, 0.0)):
			p398_d += P398_BEHIND
		list.append([p398_d, e])
	list.sort_custom( func(a, b): return float(a[0]) < float(b[0]))
	var promoted: = 0
	var full: = 0
	for i in list.size():
		var e = list[i][1]
		var always: = keep.has(int(e.id))
		if e.p398_lite:
			if (i < n or always) and promoted < (1 if p_pvr() else P398_PROMOTE_PER_TICK) and _p398_ready(e):
				e.p398_promote()
				_p398_after_promote(e)
				p398_promotions += 1
				promoted += 1
				full += 1
		else:
			if not always and i >= n + P398_MARGIN and now - int(e.p398_full_at) > P398_DWELL_MS:
				_p398_before_demote(e)
				e.p398_demote()
			else:
				full += 1
	for id in _p398_wait.keys():
		if not ents.has(id) or not is_instance_valid(ents[id]) or not ents[id].p398_lite:
			_p398_wait.erase(id)
	p398_pets(keep)
	p398_stats = {"full": full, "lite": list.size() - full, "n": n}


func _p398_ready(e) -> bool:
	var id: = int(e.id)
	if not _p398_wait.has(id):
		var paths: Array = []
		for path in p394_gear_paths({"kind": "player", "appearance": e.p398_app}):
			if CharacterScript._scene_cache.has(path) or not ResourceLoader.exists(path):
				continue
			if not _p394_req.has(path):
				ResourceLoader.load_threaded_request(path)
				_p394_req[path] = true
			paths.append(path)
		_p398_wait[id] = [{}, paths, float(Time.get_ticks_msec())]
	if _p394_gear_ready(_p398_wait[id]):
		_p398_wait.erase(id)
		return true
	return false

func _p398_after_promote(e) -> void :
	p160_stall_known(e, int(e.id))
	for path in ["res://scripts/berserk.gd", "res://scripts/devil.gd"]:
		var inst = load(path).instance
		if inst != null and is_instance_valid(inst) and inst.has_method("reconcile"):
			inst.reconcile()
	var bf = load("res://scripts/fx/buff_fx.gd").instance
	if bf != null and is_instance_valid(bf) and bf.has_method("reconcile"):
		bf.reconcile()

func _p398_before_demote(e) -> void :
	var id: = int(e.id)
	for path in ["res://scripts/berserk.gd", "res://scripts/devil.gd"]:
		var inst = load(path).instance
		if inst != null and is_instance_valid(inst) and inst.has_method("_remove"):
			inst._remove(id, false)
	var bf = load("res://scripts/fx/buff_fx.gd").instance
	if bf != null and is_instance_valid(bf):
		var bb = bf.get("buffs")
		if bb is Dictionary and bb.get(id) is Dictionary:
			for g in bb[id]:
				bf._stop(bb[id][g].handles)
				bb[id][g].handles = []
		var st = bf.get("stats")
		if st is Dictionary and st.get(id) is Dictionary:
			for p in st[id]:
				bf._stop(st[id][p])
				st[id][p] = []



var _p398_dev_party: Array = []

func p398_dev_case(kind: String, id: int) -> void :
	var now: = Time.get_ticks_msec()
	match kind:
		"attack":
			_on_frame("combat.event", {"src": id, "dst": self_id, "dmg": 1, "kind": "normal", "hp": hp, "maxHp": max_hp})
		"aim":
			_on_frame("cast.start", {"id": id, "targetId": self_id, "groupId": "", "castMs": 500})
		"party":
			if ui_root != null:
				_p398_dev_party.append({"entityId": id, "name": "SIM"})
				var pm = ui_root.get("party_members")
				if pm is Array:
					pm.append({"entityId": id, "name": "SIM"})
		"trade":
			var tw = ui_root.windows.get("trade") if ui_root != null else null
			if tw != null:
				tw.set("incoming", {"fromId": id, "fromName": "SIM"})
		"stall":
			var sw = ui_root.windows.get("stall") if ui_root != null else null
			if sw != null:
				sw.set("view", {"ownerId": id, "listings": []})
		"ctf":
			load("res://scripts/event_arena.gd").p398_carriers[id] = true
		"clear":
			FxPlayer.p99_attackers.clear()
			_p398_aggro.clear()
			load("res://scripts/event_arena.gd").p398_carriers.clear()
			if ui_root != null:
				var pm = ui_root.get("party_members")
				if pm is Array:
					for x in _p398_dev_party:
						pm.erase(x)
				var tw = ui_root.windows.get("trade")
				if tw != null:
					tw.set("incoming", {})
				var sw = ui_root.windows.get("stall")
				if sw != null:
					sw.set("view", null)
			_p398_dev_party.clear()
	_p398_next = 0
	print("JOBSRO p398case %s %d at %d" % [kind, id, now])

func p398_dev_stat() -> void :
	var full: Array = []
	var lite: = 0
	for id in ents:
		var e = ents[id]
		if id == self_id or not is_instance_valid(e) or e.kind != "player":
			continue
		if e.p398_lite:
			lite += 1
		else:
			full.append(int(id))
	full.sort()
	print("JOBSRO p398stat n %d full %d lite %d keep %s full ids %s" % [p398_n(), full.size(), lite, str(p398_keep().keys()), str(full)])



func p398_pets(keep: Dictionary) -> void :
	for id in ents:
		var e = ents[id]
		if not is_instance_valid(e) or not (str(e.kind) in ["pet", "growth_pet", "cos"]):
			continue
		if bool(e.get_meta(&"trade_ridden", false)):
			continue
		var ow: = int(e.get("p26_owner")) if e.get("p26_owner") != null else -1
		var hide: = false
		if ow >= 0 and ow != self_id and ents.has(ow) and is_instance_valid(ents[ow]) and bool(ents[ow].get("p398_lite")):
			hide = not keep.has(int(id))
		if hide != bool(e.p398_hidden):
			e.p398_hidden = hide
			e.visible = not hide






func p407_joy_cancel() -> void :
	p407_joy_at = _now()
	if Net.p28_waiting():
		print("JOBSRO p407 joystick: the waiting skill %s is cancelled" % str(Net._p28_wait.get("groupId", "")) if Net._p28_wait is Dictionary else "JOBSRO p407 joystick: the waiting skill is cancelled")
		Net.p28_clear()
	if not _p21_pred.is_empty():
		_p21_pred_cancel("joystick")
	if not p356.is_empty():
		p356 = {}




static func p405_notice_type(d: Dictionary, txt: String) -> String:
	if d.get("achievement") is Dictionary:
		return "achieve"
	return "warning" if txt.to_lower().begins_with("unique") else "notice"




var p407_joy_at: = -1000000000000.0

func p407_dropped(t: String, d) -> void :
	if t != "cast.queued" or not (d is Dictionary) or str(d.get("state", "")) != "dropped":
		return
	var why: = str(d.get("reason", ""))
	if why == "replaced" or not (why.contains("move") or _now() - p407_joy_at < 1500.0):
		return
	var g: = str(d.get("groupId", ""))
	if Net.p28_waiting() and (g == "" or str(Net._p28_wait.get("groupId", "")) == g):
		Net.p28_clear()
	if not _p21_pred.is_empty():
		_p21_pred_cancel("server dropped (move)")
	p356 = {}








func p410_outside(d: Array, px: float, pz: float) -> bool:
	return px >= float(d[2]) and px <= float(d[3]) and float(d[1]) * (pz - float(d[0])) < 0.0

func p410_door_in(px: float, pz: float) -> void :
	if zone_loaded != "battle_arena_random" or nav == null:
		return
	p221_load_doors()
	for d in _p221_doors:
		var dz: float = d[0]
		var s: float = d[1]
		if p410_outside(d, px, pz) and s * (nav.out_z - dz) > - P221_DOOR_IN:
			nav.out_z = dz - s * P221_DOOR_IN

func p410_door_target(pos: Vector2, tgt: Vector2) -> Vector2:
	if zone_loaded != "battle_arena_random":
		return tgt
	p221_load_doors()
	for d in _p221_doors:
		var dz: float = d[0]
		var s: float = d[1]
		if p410_outside(d, pos.x, pos.y) and s * (tgt.y - dz) > - P221_DOOR_IN:
			tgt.y = dz - s * P221_DOOR_IN
	return tgt





const P412_DOORS: = [[-0.295, -1.0, -5.0, 4.845], [288.19, 1.0, -4.943, 4.902]]

func p412_outside(d: Array, px: float, pz: float) -> bool:
	return pz >= float(d[2]) and pz <= float(d[3]) and float(d[1]) * (px - float(d[0])) < 0.0

func p412_door_in(px: float, pz: float) -> void :
	if zone_loaded != "sook_ctf" or nav == null:
		return
	for d in P412_DOORS:
		var dx: float = d[0]
		var s: float = d[1]
		if p412_outside(d, px, pz) and s * (nav.out_x - dx) > - P221_DOOR_IN:
			nav.out_x = dx - s * P221_DOOR_IN

func p412_door_target(pos: Vector2, tgt: Vector2) -> Vector2:
	if zone_loaded != "sook_ctf":
		return tgt
	for d in P412_DOORS:
		var dx: float = d[0]
		var s: float = d[1]
		if p412_outside(d, pos.x, pos.y) and s * (tgt.x - dx) > - P221_DOOR_IN:
			tgt.x = dx - s * P221_DOOR_IN
	return tgt


func _p420_simcast(gid: String, hit_ms: float, want_d: float = 0.0) -> void :
	var tid: = -1
	var bd: = INF
	for id in ents:
		var e2 = ents[id]
		if e2.kind == "monster" and not e2.dead:
			var dd: = absf(Vector2(e2.bx - self_ent.bx, e2.bz - self_ent.bz).length() - want_d)
			if dd < bd:
				bd = dd
				tid = int(id)
	if tid < 0:
		print("JOBSRO simcast: no monster near")
		return
	var g: = SkillFx.group(gid)
	var cast: = float(g.get("castMs", 1000))
	var sid: = gid + "_1"
	var aid: = 870000 + randi() % 10000
	print("JOBSRO simcast %s target %d cast %.0f" % [gid, tid, cast])
	_on_frame("cast.start", {"id": self_id, "skillId": sid, "groupId": gid, "targetId": tid, "castMs": cast, "aid": aid, "at": Net.server_now()})
	await get_tree().create_timer(cast / 1000.0).timeout
	_on_frame("skill.fire", {"id": self_id, "skillId": sid, "targetId": tid, "aid": aid})
	await get_tree().create_timer(hit_ms / 1000.0).timeout
	_on_frame("combat.event", {"src": self_id, "dst": tid, "dmg": 1, "kind": "skill", "aid": aid, "skillId": sid, "hitIndex": 0})

func _p420_shotseq(prefix: String, times: Array) -> void :
	var dir: = P20I_EXT_CMD.get_base_dir() if OS.get_name() == "Android" else ProjectSettings.globalize_path("user://")
	var t0: = Time.get_ticks_msec()
	for t in times:
		var wait: = float(t) - float(Time.get_ticks_msec() - t0)
		if wait > 0.0:
			await get_tree().create_timer(wait / 1000.0).timeout
		await RenderingServer.frame_post_draw
		var img: = get_viewport().get_texture().get_image()
		var path: = "%s/%s_%s.png" % [dir, prefix, str(t)]
		WorkerThreadPool.add_task( func(): img.save_png(path))
	print("JOBSRO shotseq ", prefix, " ", times.size(), " -> ", dir)


var _wiz_token: = 0
const WIZ_ATTACKS: = ["wizard_firea_point_a", "wizard_firea_point_b", "wizard_colda_area_a", "wizard_colda_point_a", 
	"wizard_colda_point_b", "wizard_eartha_point_a", "wizard_eartha_point_b", "wizard_eartha_area_a", "wizard_psychica_light_a", 
	"wizard_psychica_area_a", "wizard_firea_spray_a", "wizard_colda_area_b", "wizard_firea_trap_a"]

func _wizcrowd_run(n: int, period: float, token: int) -> void :
	crowd.clear()
	await get_tree().create_timer(0.5).timeout
	crowd.spawn(n, 1, 0, 14.0, 0)
	await get_tree().create_timer(3.0).timeout
	var bots: Array = []
	var mob: = -1
	for id in ents:
		var e = ents[id]
		if e.kind == "monster" and not e.dead and mob < 0:
			mob = int(id)
		elif e.kind == "player" and int(id) != int(self_id):
			bots.append(int(id))
	print("JOBSRO wizcrowd bots ", bots.size(), " mob ", mob)
	if mob < 0 or bots.is_empty():
		return
	var t0: = Time.get_ticks_msec()
	var next: = {}
	var rng: = RandomNumberGenerator.new()
	rng.seed = 4242
	while token == _wiz_token and is_inside_tree():
		var el: = float(Time.get_ticks_msec() - t0)
		for i in bots.size():
			if el >= float(next.get(i, float(i) * period / bots.size())):
				next[i] = el + period
				_wiz_cast(bots[i], WIZ_ATTACKS[rng.randi() % WIZ_ATTACKS.size()], mob)
		await get_tree().process_frame

func _wiz_cast(eid: int, gid: String, tid: int) -> void :
	var g: = SkillFx.group(gid)
	var cast: = float(g.get("castMs", 1000))
	var aid: = 850000 + randi() % 100000
	crowd.p_emit("cast.start", {"id": eid, "skillId": gid + "_1", "groupId": gid, "targetId": tid, "castMs": cast, "aid": aid, "at": Net.server_now()})
	await get_tree().create_timer(cast / 1000.0).timeout
	if not ents.has(eid):
		return
	crowd.p_emit("skill.fire", {"id": eid, "skillId": gid + "_1", "targetId": tid, "aid": aid})
	await get_tree().create_timer(0.45).timeout
	if ents.has(eid):
		crowd.p_emit("combat.event", {"src": eid, "dst": tid, "dmg": 1, "kind": "skill", "aid": aid, "skillId": gid + "_1", "hitIndex": 0})


func _animstat() -> Dictionary:
	var out: = {"ents": 0, "animating": 0, "on_screen": 0, "off_screen": 0, "hidden": 0, "names_only": 0, "dead": 0, "mixers": 0, "lod_manual": 0}
	var cam: = get_viewport().get_camera_3d()
	var vr: = get_viewport().get_visible_rect()
	var vr2: = vr.grow_individual(vr.size.x * 0.25, vr.size.y * 0.25, vr.size.x * 0.25, vr.size.y * 0.25)
	for id in ents:
		var e = ents[id]
		if not is_instance_valid(e):
			continue
		out.ents += 1
		var mx: Array = (e as Node).find_children("*", "AnimationMixer", true, false)
		var running: = 0
		for m in mx:
			var am: = m as AnimationMixer
			if am.active and am.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
				running += 1
			elif am.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
				out.lod_manual += 1
		out.mixers += running
		if bool(e.get("p398_lite")):
			out.names_only += 1
			if running > 0:
				out["names_only_animating"] = int(out.get("names_only_animating", 0)) + 1
			continue
		if running == 0:
			continue
		out.animating += 1
		if bool(e.get("dead")):
			out.dead += 1
		if not (e as Node3D).is_visible_in_tree():
			out.hidden += 1
		elif cam != null:
			var head: Vector3 = (e as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
			if cam.is_position_behind(head) or not vr2.has_point(cam.unproject_position(head)):
				out.off_screen += 1
			else:
				out.on_screen += 1
	return out


var player_light: Node = null



func p_teammate(id: int) -> bool:
	var sty = load("res://scripts/events/styria_clash.gd").instance
	var ctf = load("res://scripts/event_ctf.gd").instance
	if sty != null and is_instance_valid(sty) and sty.running():


		var et: Dictionary = ctf.get("p_ent_team") if ctf != null and is_instance_valid(ctf) and ctf.get("p_ent_team") is Dictionary else {}
		var you = sty.st.get("you")
		var smine: = str(sty.teams.get(int(self_id), et.get(int(self_id), you.get("team", "") if you is Dictionary else "")))
		if smine != "":
			return str(sty.teams.get(id, et.get(id, ""))) == smine
	if ctf == null or not is_instance_valid(ctf) or not bool(ctf.get("in_match")) or not ctf.team_games():
		return false
	var mine: String = ctf.my_team()
	return mine != "" and ctf.team_of_entity(id) == mine


func p_bzcrowd(n: int, abyss: bool, mobs: = 0) -> void :
	crowd.clear()
	await get_tree().create_timer(0.3).timeout
	if mobs > 0:
		crowd.spawn(n, mobs, 15, 14.0, 70)
	else:
		crowd.spawn(n, 0, 0, 8.0, 0)
	await get_tree().create_timer(2.5).timeout
	var bz = load("res://scripts/berserk.gd").instance
	for id in ents:
		var e = ents[id]
		if e.kind != "player" or int(id) == int(self_id):
			continue
		if abyss and e.chr != null:
			for sl in [["avatarDress", "avatar_abyss_king_dress"], ["avatarHat", "avatar_abyss_king_hat"], ["avatarAttach", "avatar_abyss_king_attach"]]:
				e.chr.equip_item(sl[0], sl[1])
		elif bz != null:
			bz.set_visual(int(id), true)
	print("JOBSRO bzcrowd ", n, " abyss=", abyss)







const P_PVR_CAP: = 12
const P_PVR_ENTRY_BODIES: = 2
static var _p_pvr: = -1

static func p_pvr() -> bool:
	if _p_pvr < 0:
		var ad: = RenderingServer.get_video_adapter_name().to_lower()
		_p_pvr = 1 if OS.get_name() == "Android" and ad.contains("bxm-8-256") else 0
		if _p_pvr == 1:
			print("JOBSRO PowerVR guard on (%s): Show Players <= %d, bodies added one by one" % [ad, P_PVR_CAP])
	return _p_pvr == 1

static func p_pvr_cap(n: int) -> int:
	return mini(n, P_PVR_CAP) if p_pvr() else n





func p_still_covered() -> bool:
	return _loading or (load_layer != null and load_layer.visible)



func p_build_tag() -> String:
	var ver: = str(Engine.get_meta(&"jobsro_version", "?")).get_slice(" ", 0)
	var shell: = int(Engine.get_meta(&"jobsro_shell", 0))
	var app: String = "pc" if OS.get_name() == "Windows" else ("ios" if OS.get_name() == "iOS" else (("lite-" + str(load("res://scripts/store_policy.gd").store_name())) if shell >= 6 else ("1.2.0" if Engine.has_meta(&"jobsro_baked5") else "1.1")))
	var flavor: = "cloud" if OS.has_feature("cloud") else ("staging" if OS.has_feature("staging") else "normal")
	return "%s s%d app %s %s" % [ver, shell, app, flavor]




func p_fx2_trim_after_load() -> void :
	var t0: = Time.get_ticks_msec()
	while p_still_covered() and Time.get_ticks_msec() - t0 < 90000:
		await get_tree().create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	load("res://scripts/fx2/fx2_effect.gd").p_zone_flush()






const P_COVER_SCALE: = 0.2
var p_cover_on: = false
var p_cover_saved: = 1.0
var p_load_next: = 0
var p_load_t0: = 0

func p_cover_low(on: bool) -> void :
	var vp: = get_viewport()
	if on and not p_cover_on:
		var sfx: = AudioServer.get_bus_index("SFX")
		if sfx >= 0:
			AudioServer.set_bus_mute(sfx, true)
		p_cover_saved = vp.scaling_3d_scale
		vp.scaling_3d_scale = minf(p_cover_saved, P_COVER_SCALE)
		p_cover_on = true
		p_load_t0 = Time.get_ticks_msec()
	elif not on and p_cover_on:
		p_cover_on = false
		var ss = load("res://scripts/settings_store.gd").instance
		if ss != null and is_instance_valid(ss) and ss.has_method("apply_audio"):
			ss.apply_audio()
		elif AudioServer.get_bus_index("SFX") >= 0:
			AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), false)
		if ss != null and is_instance_valid(ss) and ss.has_method("apply_render"):
			ss.apply_render()
		else:
			vp.scaling_3d_scale = p_cover_saved
		print("JOBSRO LOADSTEP streamed in %d ms - full 3D buffer back, scale %.3f" % [Time.get_ticks_msec() - p_load_t0, vp.scaling_3d_scale])
		if online:
			p_postload_log()


func p_load_log(pend: int) -> void :
	var now: = Time.get_ticks_msec()
	if now < p_load_next:
		return
	p_load_next = now + 1000
	if not bool(get_node("/root/Bench").get("p_verbose")):
		return
	print("JOBSRO LOADSTEP %d ms: statics %d (near %d) terrain %d nav %s entering %s zsw %s self_y %s fps %d" % [now - p_load_t0, 
		statics.pending() if statics != null else -1, statics.p_pending_near(P_NEAR_R) if statics != null and statics.has_method("p_pending_near") else -1, 
		terrain.pending() if terrain != null else -1, str(_nav_task >= 0), 
		str(_entering), str( not _zsw.is_empty()), str(self_ent != null and is_finite(self_ent.by)), Engine.get_frames_per_second()])


func p_postload_log() -> void :
	for i in 30:
		await get_tree().create_timer(1.0).timeout
		if not is_inside_tree():
			return
		if bool(get_node("/root/Bench").get("p_verbose")):
			print("JOBSRO POSTLOAD %d s fps %d bodies queued %d" % [i + 1, Engine.get_frames_per_second(), _p394_q.size()])
var p_zi_ms: = 0
var p_seen_work: = false


func p_zonestat() -> void :
	var zone_nodes: = {}
	for c in get_children():
		var sc = c.get_script()
		var f: String = sc.resource_path.get_file() if sc != null else ""
		if f in ["terrain.gd", "statics.gd", "water.gd"]:
			zone_nodes[f] = int(zone_nodes.get(f, 0)) + 1
			zone_nodes[f + ".children"] = int(zone_nodes.get(f + ".children", 0)) + c.get_child_count()
	var other: = {}
	for k in EntityScript._cache.keys():
		var ks: = str(k)
		for z in ["jangan", "charsel", "login", "europe", "hotan", "donwhang"]:
			if ks.contains(z):
				other[z] = int(other.get(z, 0)) + 1
	var st_drain: = -1
	var sts = load("res://scripts/statics.gd")
	if sts != null and sts.get("_drain") is Array:
		st_drain = (sts._drain as Array).size()
	print("JOBSRO zonestat zone %s | nodes %s | old terrains held %d | statics drain %d | entity cache %d %s | res %d orphans %d nodes %d | vidMB %d texMB %d" % [
		zone_loaded, JSON.stringify(zone_nodes), _p23q_grave.size(), st_drain, EntityScript._cache.size(), JSON.stringify(other), 
		int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), 
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), 
		int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0)])


func p_bootstep(what: String, t0: int) -> void :
	print("JOBSRO BOOTSTEP %s %d ms" % [what, Time.get_ticks_msec() - t0])


func p_lsuser(sub: String) -> void :
	var root: = "user://" + sub
	var d: = DirAccess.open(root)
	if d == null:
		print("JOBSRO lsuser %s: no such folder" % root)
		return
	var files: = 0
	var bytes: = 0
	var newest: = 0
	var stack: Array = [root]
	while not stack.is_empty():
		var p: String = stack.pop_back()
		var dd: = DirAccess.open(p)
		if dd == null:
			continue
		for f in dd.get_files():
			files += 1
			var fa: = FileAccess.open(p.path_join(f), FileAccess.READ)
			if fa != null:
				bytes += fa.get_length()
			newest = maxi(newest, int(FileAccess.get_modified_time(p.path_join(f))))
		for sd in dd.get_directories():
			stack.append(p.path_join(sd))
	print("JOBSRO lsuser %s: %d files, %.1f MB, newest %s | top: %s" % [root, files, bytes / 1048576.0, 
		Time.get_datetime_string_from_unix_time(newest) if newest > 0 else "-", str(d.get_directories())])


const P_WARM_CAP_MS: = 60000
var p_warm_state: = 0
var p_p274_n: = 0

func p_p274_wrap(groups: Array) -> void :
	p_p274_n += 1
	await _p274_warm_anims(groups)
	p_p274_n -= 1

func p_warm_watch() -> void :
	var t0: = Time.get_ticks_msec()
	var wdone: = {}
	var fx2 = load("res://scripts/fx2/fx2_effect.gd")
	while Time.get_ticks_msec() - t0 < P_WARM_CAP_MS + 5000:
		await get_tree().create_timer(0.1).timeout
		if not is_inside_tree():
			return
		var fx2_q = fx2.get("_warm_q") if fx2 != null else null

		var parts: = {"fx": FxPlayer._warm_q.is_empty() and FxPlayer._warm_hold.is_empty(), "fxjobs": FxPlayer._jobs.is_empty() and FxPlayer._pending.is_empty(), 
			"fx2": not (fx2_q is Array) or (fx2_q as Array).is_empty(), "clips": p_p274_n <= 0, "stream": not (has_node("/root/Bench") and get_node("/root/Bench").has_method("p_streaming") and get_node("/root/Bench").p_streaming())}
		for k in parts:
			if parts[k] and not wdone.has(k):
				wdone[k] = Time.get_ticks_msec() - t0
		if FxPlayer._warm_q.is_empty() and FxPlayer._warm_hold.is_empty() and FxPlayer._jobs.is_empty() and FxPlayer._pending.is_empty() and ( not (fx2_q is Array) or (fx2_q as Array).is_empty()) and p_p274_n <= 0:
			break
	p_warm_state = 2
	var pb = get_node_or_null("/root/Bench")
	if pb != null and pb.has_method("p_pso_save") and not bool(pb.get("p_pso_world_done")):
		pb.p_pso_world_done = true
		pb.p_pso_save("first world warm-ups done")
	var wl: Dictionary = FxPlayer.warm_log
	print("JOBSRO WARMDONE %d ms (art %s) parts %s | fx steps %d frames %d main %.0f ms worst %s" % [Time.get_ticks_msec() - t0, "up" if p_still_covered() else "gone", str(wdone), 
		int(wl.get("steps", 0)), int(wl.get("frames", 0)), float(wl.get("total_ms", 0.0)), str(wl.get("worst_step", ""))])
const P_NEAR_R: = 140.0


func p_diag_measure(on: bool) -> void :
	await get_tree().create_timer(2.0).timeout
	var f0: = Engine.get_process_frames()
	var t0: = Time.get_ticks_msec()
	await get_tree().create_timer(15.0).timeout
	if not is_inside_tree():
		return
	print("JOBSRO DIAG verbose %s: %.1f fps over 15 s" % [str(on), (Engine.get_process_frames() - f0) * 1000.0 / maxf(1.0, Time.get_ticks_msec() - t0)])





const P_CLIP_INFLIGHT: = 4
var p_pre_req: = {}
var p_pre_hold: = {}

func p_preload_step() -> void :
	var an = self_ent.anim
	var g: String = _preload_skills.back()
	var def: = EntAnim.skill_def(g)
	var clip = null if def.is_empty() else def.get("clip")
	var glb: = ""
	if clip is Dictionary:
		glb = str(clip.get("woman" if an.female else "man", ""))
	var res: = "res://assets/" + glb
	if glb == "" or not ResourceLoader.exists(res):
		_preload_skills.pop_back()
		return
	if p_pre_req.has(res):
		var st: = ResourceLoader.load_threaded_get_status(res)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		p_pre_req.erase(res)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			p_pre_hold[res] = ResourceLoader.load_threaded_get(res)
	elif an.ap.has_animation_library(g.replace("/", "_")):
		_preload_skills.pop_back()
		p_pre_hold.erase(res)
		return
	elif not p_pre_hold.has(res) and not ResourceLoader.has_cached(res):
		var pbs = get_node_or_null("/root/Bench")
		if pbs != null and pbs.has_method("p_streaming") and pbs.p_streaming():
			return
		p_pre_req[res] = true
		ResourceLoader.load_threaded_request(res)
		return
	var pbg = get_node_or_null("/root/Bench")
	if pbg != null and pbg.has_method("p_bg_allow") and not pbg.p_bg_allow():
		return
	_preload_skills.pop_back()
	an._skill_lib(g, def)
	p_pre_hold.erase(res)



func p_rx_burst(nb: int, old: bool) -> void :
	var ids: = []
	for k in ents:
		if int(k) != self_id and ents[k] != null and is_instance_valid(ents[k]):
			ids.append(int(k))
		if ids.size() >= 40:
			break
	if ids.is_empty() or not ("p_rxq" in Net):
		print("JOBSRO rxburst: nothing to move")
		return
	var frames: = []
	for i in nb:
		var e = ents[ids[i % ids.size()]]
		var sg: = 1.0 if (i / ids.size()) % 2 == 0 else -1.0
		frames.append({"t": "entity.move", "d": {"id": ids[i % ids.size()], "x": e.bx, "z": e.bz, "tx": e.bx + sg * 1.5, "tz": e.bz, "speed": 4.0}})
	if old:
		var t0: = Time.get_ticks_usec()
		for f in frames:
			Net._dispatch(f)
		print("JOBSRO rxburst OLD: %d entity.move frames for %d entities handled in ONE frame: %.1f ms" % [nb, ids.size(), (Time.get_ticks_usec() - t0) / 1000.0])
		return
	var i0: = 0
	while i0 < frames.size():
		Net.p_rxq.append(JSON.stringify({"t": "batch", "d": frames.slice(i0, i0 + 25)}).to_utf8_buffer())
		if "p_rxt" in Net:
			Net.p_rxt.append(Time.get_ticks_msec())
		i0 += 25
	if not p_rx_quiet:
		print("JOBSRO rxburst: %d entity.move frames for %d entities queued (budgeted path)" % [nb, ids.size()])



func p_crash_report_run() -> void :
	load("res://scripts/p20zf_crash_report.gd").run(self)



func p_warm_rest() -> void :
	var t0: = Time.get_ticks_msec()
	while p_still_covered() and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().create_timer(0.25).timeout
		if not is_inside_tree():
			return
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or self_ent == null or not is_instance_valid(self_ent):
		return
	print("JOBSRO warm-ups rest (weak class, after the art)")
	SkillFx.warmup(self_ent, [], [], [], 2)





func p_mem_purge(why: String) -> void :
	var nm: = FxModel.p_release_all()
	var np: int = FxPlayer.p23n_trim_pools(0)
	FxMat.p_clear_wtex()
	var nc: int = CharacterScript.p21d_trim(5000.0)
	var ne: int = EntityScript.p21d_trim(5000.0)
	print("JOBSRO memory purge (%s): %d model spares, %d fx trees, %d gear, %d models" % [why, nm, np, nc, ne])



var p_rx_quiet: = false

func p_rx_load(per_s: int, secs: int) -> void :
	var t_end: = Time.get_ticks_msec() + secs * 1000
	var next_log: = Time.get_ticks_msec() + 1000
	p_rx_quiet = true
	print("JOBSRO rxload start: %d moves/s for %d s" % [per_s, secs])
	while Time.get_ticks_msec() < t_end and is_inside_tree():
		p_rx_burst(maxi(1, per_s / 10), false)
		await get_tree().create_timer(0.1).timeout
		if Time.get_ticks_msec() >= next_log:
			next_log += 1000
			print("JOBSRO rxload: ping %d ms, backlog age %d ms, queued %d, fps %d" % [int(Net.rtt_ms), 
				int(Net.p_rx_age()) if Net.has_method("p_rx_age") else -1, int(Net.p_rx_left()) if Net.has_method("p_rx_left") else -1, 
				int(Engine.get_frames_per_second())])
	p_rx_quiet = false
	print("JOBSRO rxload end")





var p_loot_seq: = 0
func p_loot_load(per_s: int, secs: int, where: String, life: float) -> void :
	if self_ent == null or not ("p_rxq" in Net):
		print("JOBSRO lootload: not in the world")
		return
	var t_end: = Time.get_ticks_msec() + secs * 1000
	var next_log: = Time.get_ticks_msec() + 1000
	var live: Array = []
	var rng: = RandomNumberGenerator.new()
	rng.seed = 4242
	var keys: = ["drop_item_bag", "gold_small", "drop_item_bag", "drop_item_bag"]
	print("JOBSRO lootload start: %d drops/s for %d s (%s, life %.0f s)" % [per_s, secs, where, life])
	while is_inside_tree() and (Time.get_ticks_msec() < t_end or not live.is_empty()):
		var now: = Time.get_ticks_msec()
		var adds: Array = []
		if now < t_end:
			for i in maxi(1, per_s / 10):
				p_loot_seq += 1
				var ang: = rng.randf() * TAU
				var dist: = rng.randf_range(250.0, 700.0) if where == "far" else rng.randf_range(3.0, 20.0)
				var gold: = 50 if keys[p_loot_seq % keys.size()] == "gold_small" else 0
				adds.append({"id": 1950000000 + p_loot_seq, "kind": "ground_item", "x": self_ent.bx + cos(ang) * dist, 
					"z": self_ent.bz + sin(ang) * dist, "gold": gold, "modelKey": "drop_item_bag", "name": "Loot %d" % p_loot_seq})
				live.append([1950000000 + p_loot_seq, now + int(life * 1000.0)])
		var rems: Array = []
		while not live.is_empty() and (int(live[0][1]) <= now or now >= t_end + int(life * 1000.0)):
			rems.append(int(live.pop_front()[0]))
		var d: = {}
		if not adds.is_empty():
			d["add"] = adds
		if not rems.is_empty():
			d["rem"] = rems
		if not d.is_empty():
			Net.p_rxq.append(JSON.stringify({"t": "batch", "d": [{"t": "state.delta", "d": d}]}).to_utf8_buffer())
			if "p_rxt" in Net:
				Net.p_rxt.append(now)
		await get_tree().create_timer(0.1).timeout
		if Time.get_ticks_msec() >= next_log:
			next_log += 1000
			var gi: = 0
			for k in ents:
				if is_instance_valid(ents[k]) and str(ents[k].kind) == "ground_item":
					gi += 1
			print("JOBSRO lootload: ground items %d, ents %d, nodes %d, fps %d, backlog age %d ms, ping %d ms" % [gi, ents.size(), 
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Engine.get_frames_per_second()), 
				int(Net.p_rx_age()) if Net.has_method("p_rx_age") else -1, int(Net.rtt_ms)])
	print("JOBSRO lootload end")

func p_sect(key: String, t0: int) -> int:
	var t: = Time.get_ticks_usec()
	Bench.padd(key, t - t0)
	return t





const P_EW_QUIET_MS: = 400
const P_EW_CAP_MS: = 3000
const P_EW_CAP_WEAK_MS: = 5000
var p_ew_since: = 0
var p_ew_last: = 0
var p_ew_count: = -1
var p_ew_start_count: = 0

func p_pipe_total() -> int:
	var n: = 0
	for nm in ["CANVAS", "MESH", "SURFACE", "DRAW", "SPECIALIZATION"]:
		var cn: String = "PIPELINE_COMPILATIONS_" + nm
		if ClassDB.class_has_integer_constant("Performance", cn):
			n += int(Performance.get_monitor(ClassDB.class_get_integer_constant("Performance", cn)))
	return n

func p_entry_wave_hold() -> bool:
	if p_ew_since < 0:
		return false
	var now: = Time.get_ticks_msec()
	var pc: = p_pipe_total()
	if p_ew_since == 0:
		p_ew_since = now
		p_ew_last = now
		p_ew_count = pc
		p_ew_start_count = pc
	if pc != p_ew_count:
		p_ew_count = pc
		p_ew_last = now
	var cap: = P_EW_CAP_WEAK_MS if load("res://scripts/settings_store.gd").p_low_ram() else P_EW_CAP_MS
	var quiet: = now - p_ew_last >= P_EW_QUIET_MS
	if quiet or now - p_ew_since >= cap:
		print("JOBSRO entry wave: art held %d ms, %d pipelines created under it (%s)" % [now - p_ew_since, pc - p_ew_start_count, 
			"settled" if quiet else "cap"])
		p_ew_since = -1
		return false
	return true






const P_SPAWN_BODIES_PER_FRAME: = 1
var p_sp_frame: = -1
var p_sp_built: = 0
var p_sp_deferred: = 0

static var p_sd_enabled: = true

func p_spawn_defer(id: int, d: Dictionary) -> bool:
	if not p_sd_enabled or not p398_enabled or p_still_covered():
		return false
	var f: = Engine.get_process_frames()
	if f != p_sp_frame:
		p_sp_frame = f
		p_sp_built = 0
	for path in p394_gear_paths(d):
		if not CharacterScript._scene_cache.has(path) and ResourceLoader.exists(path):
			p_sp_deferred += 1
			return true
	if p_sp_built >= P_SPAWN_BODIES_PER_FRAME:
		p_sp_deferred += 1
		return true
	p_sp_built += 1
	return false


var p_am_saved: = {}

func p_anim_mute(on: bool) -> void :
	var n: = 0
	for id in ents:
		var e = ents[id]
		if not is_instance_valid(e) or int(id) == self_id:
			continue
		var aps: Array = []
		if e.get("anim") != null and e.anim != null and e.anim.get("ap") != null and is_instance_valid(e.anim.ap):
			aps.append(e.anim.ap)
		if e.get("mob_anim") != null and is_instance_valid(e.mob_anim):
			aps.append(e.mob_anim)
		for ap in aps:
			var k: int = (ap as Node).get_instance_id()
			if on and not p_am_saved.has(k):
				var dummy: = Node.new()
				dummy.name = "p_mute"
				(ap as Node).add_child(dummy)
				p_am_saved[k] = [ap, (ap as AnimationMixer).root_node, dummy]
				(ap as AnimationMixer).root_node = (ap as Node).get_path_to(dummy)
				n += 1
	if not on:
		for k in p_am_saved.keys():
			var s: Array = p_am_saved[k]
			if is_instance_valid(s[0]):
				(s[0] as AnimationMixer).root_node = s[1]
				n += 1
			if is_instance_valid(s[2]):
				(s[2] as Node).queue_free()
		p_am_saved.clear()
	print("JOBSRO animmute %s (%d players)" % [str(on), n])


var p_rec_fx: AudioEffectRecord = null

func p_recbus(a: Array) -> void :
	var bi: = AudioServer.get_bus_index("Master")
	if a.size() > 1 and a[1] == "on":
		if p_rec_fx == null:
			p_rec_fx = AudioEffectRecord.new()
			p_rec_fx.format = AudioStreamWAV.FORMAT_16_BITS
			AudioServer.add_bus_effect(bi, p_rec_fx)
		p_rec_fx.set_recording_active(true)
		print("JOBSRO recbus on (mix rate %d)" % int(AudioServer.get_mix_rate()))
		return
	if p_rec_fx == null:
		print("JOBSRO recbus: not recording")
		return
	p_rec_fx.set_recording_active(false)
	var w: AudioStreamWAV = p_rec_fx.get_recording()
	var nm: String = a[2] if a.size() > 2 else "recbus"
	var dir: = P20I_EXT_CMD.get_base_dir() if OS.get_name() == "Android" else OS.get_user_data_dir()
	var path: = dir.path_join(nm + ".wav")
	var err: = w.save_to_wav(path) if w != null else ERR_UNAVAILABLE
	for i in AudioServer.get_bus_effect_count(bi):
		if AudioServer.get_bus_effect(bi, i) == p_rec_fx:
			AudioServer.remove_bus_effect(bi, i)
			break
	p_rec_fx = null
	print("JOBSRO recbus saved %s err %d bytes %d" % [path, err, w.data.size() if w != null else -1])


var p_rx_atk0: RegEx = null

func p_re_atk0() -> RegEx:
	if p_rx_atk0 == null:
		p_rx_atk0 = RegEx.create_from_string("attack0(\\d)")
	return p_rx_atk0



var p_wr_busy: = false

func p_wire_replay(name: String) -> void :
	if p_wr_busy:
		print("JOBSRO wirereplay: already running")
		return
	var dir: = P20I_EXT_CMD.get_base_dir() if OS.get_name() == "Android" else "user://"
	var f: = FileAccess.open(dir.path_join(name), FileAccess.READ)
	if f == null:
		print("JOBSRO wirereplay: cannot open %s" % dir.path_join(name))
		return
	p_wr_busy = true
	var t0: = Time.get_ticks_msec()
	var n: = 0
	print("JOBSRO wirereplay start %s (%d bytes)" % [name, f.get_length()])
	while f.get_position() < f.get_length() and is_inside_tree():
		var at: = f.get_32()
		var ln: = f.get_32()
		var pkt: = f.get_buffer(ln)
		while Time.get_ticks_msec() - t0 < at and is_inside_tree():
			await get_tree().process_frame
		Net.p_wire_in(pkt)
		n += 1
	p_wr_busy = false
	print("JOBSRO wirereplay done %d packets in %.1f s" % [n, (Time.get_ticks_msec() - t0) / 1000.0])


var p_dn_node: Node3D = null

func p_dn() -> Node3D:
	if p_dn_node == null or not is_instance_valid(p_dn_node):
		p_dn_node = load("res://scripts/fx/damage_numbers.gd").new()
		add_child(p_dn_node)
	return p_dn_node




const P_JOB_SIDE: = {"hunter": "law", "trader": "law", "thief": "thief"}

func p_job_enemy(id: int) -> bool:
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc == null or not is_instance_valid(jc):
		return true
	var mine: Dictionary = jc.job_of(int(self_id), int(self_id))
	if mine.is_empty():
		return true
	var his: Dictionary = jc.job_of(id, int(self_id))
	if his.is_empty():
		return false
	var ms = P_JOB_SIDE.get(str(mine.get("kind", "")))
	var hs = P_JOB_SIDE.get(str(his.get("kind", "")))
	return ms != null and hs != null and ms != hs





const PCX_RATE_MS: = 125
const PCX_SKY_U: = 40.0
var _pcx: = -1
var _pcx_last: = 0
var _pcx_mark: MeshInstance3D = null
var _pcx_tw: Tween = null

func pcx_on() -> bool:
	if _pcx < 0:
		_pcx = 1 if get_node_or_null("/root/PcLayer") != null and OS.get_name() == "Windows" else 0
	return _pcx == 1


func pcx_ground_at(pos: Vector2):
	if cam == null or self_ent == null:
		return null
	var ro: = cam.project_ray_origin(pos)
	var rd: = cam.project_ray_normal(pos)
	var nv = load("res://scripts/entity.gd").nav
	var under: = func(q: Vector3) -> bool:
		var g: = - INF
		if nv != null and nv.has_method("sample_y"):
			g = float(nv.sample_y(q.x, - q.z, self_ent.global_position.y))
		elif self_ent.get("terrain") != null and self_ent.terrain.has_method("height_at"):
			g = float(self_ent.terrain.height_at(q.x, - q.z))
		return is_finite(g) and q.y < g
	var t: = 0.0
	var prev: = 0.0
	while t < PCX_RAY_U:
		t += 0.5 if t < 80.0 else (1.0 if t < 250.0 else 2.0)
		if under.call(ro + rd * t):
			var lo: = prev
			var hi: = t
			for i in 10:
				var mid: = (lo + hi) * 0.5
				if under.call(ro + rd * mid):
					hi = mid
				else:
					lo = mid
			return ro + rd * hi
		prev = t
	return null

func pcx_ground_click(pos: Vector2) -> void :
	if not online or self_ent == null or self_ent.dead:
		return
	if ui_root != null and ui_root.stall_block():
		return
	if _p20v_rooted():
		return
	if p28_joy_locked() and not p214_unstick():
		p53_note(true)
		return
	p214_lock_since = -1.0
	p53_note(false)
	auto_attack = false
	p407_joy_cancel()
	var hit = pcx_ground_at(pos)
	var me: = Vector2(self_ent.bx, self_ent.bz)
	var tgt: Vector2
	if hit != null:
		tgt = Vector2((hit as Vector3).x, - (hit as Vector3).z)
	else:
		var rd: = cam.project_ray_normal(pos)
		var d2: = Vector2(rd.x, - rd.z)
		if d2.length() < 0.05:
			return
		var p_sky = p_sky_target(me, d2.normalized())
		if p_sky == null:
			return
		tgt = p_sky
	_pending = {}
	var p213_ev = load("res://scripts/event_ctf.gd").instance
	if p213_ev != null and p213_ev.get("arena") != null and p213_ev.arena.has_method("p213_gate_clamp"):
		tgt = p213_ev.arena.p213_gate_clamp(me, tgt)
	tgt = p221_grace_target(me, tgt)
	tgt = p410_door_target(me, tgt)
	tgt = p412_door_target(me, tgt)
	tgt = p_ab_door_target(me, tgt)
	tgt = p_thief_town_target(me, tgt)
	if p49_cc_locked() or p50_return_wait() or p_trade_leash_block(tgt) or p_tlock():
		return
	if not p53_feet_locked():
		self_target = tgt
		self_moving = true
		self_ent.clear_face()
	if hit != null:
		pcx_marker(hit as Vector3)
	pcx_send(tgt)

func pcx_marker(at: Vector3) -> void :
	if _pcx_mark == null or not is_instance_valid(_pcx_mark):
		var tm: = TorusMesh.new()
		tm.inner_radius = 0.73
		tm.outer_radius = 0.8
		tm.rings = 48
		tm.ring_segments = 8
		var mat: = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("#b9a25c")
		tm.material = mat
		_pcx_mark = MeshInstance3D.new()
		_pcx_mark.mesh = tm
		_pcx_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_pcx_mark)
	if _pcx_tw != null and _pcx_tw.is_valid():
		_pcx_tw.kill()
	_pcx_mark.global_position = at + Vector3(0, 0.05, 0)
	_pcx_mark.scale = Vector3.ONE
	_pcx_mark.visible = true
	_pcx_tw = create_tween()
	_pcx_tw.tween_property(_pcx_mark, "scale", Vector3(0.01, 0.01, 0.01), 0.4)
	_pcx_tw.tween_callback( func(): _pcx_mark.visible = false)





const PCX_RAY_U: = 700.0
const PCX_FAR_U: = 1200.0
var _pcx_want = null
var _pcx_armed: = false
var _pcx_sent: Array = []

func pcx_send(tgt: Vector2) -> void :
	_pcx_want = tgt
	var wait: = PCX_RATE_MS - (Time.get_ticks_msec() - _pcx_last)
	if wait <= 0:
		pcx_flush()
	elif not _pcx_armed:
		_pcx_armed = true
		get_tree().create_timer(wait / 1000.0).timeout.connect(pcx_flush)

func pcx_flush() -> void :
	_pcx_armed = false
	if _pcx_want == null or not online:
		_pcx_want = null
		return
	var tgt: Vector2 = _pcx_want
	_pcx_want = null
	if p49_cc_locked() or p50_return_wait():
		return
	_pcx_last = Time.get_ticks_msec()
	_pcx_sent.append([tgt, _pcx_last])
	if _pcx_sent.size() > 6:
		_pcx_sent.pop_front()
	Net.send("move.click", mv_stamp("move.click", {"x": snappedf(tgt.x, 0.01), "z": snappedf(tgt.y, 0.01)}))
	_ctl("move", "pc click move.click")


func pcx_old_leg(d: Dictionary) -> bool:
	if _pcx < 1 or _pcx_sent.is_empty() or d.get("tx") == null:
		return false
	var lt: = Vector2(float(d.tx), float(d.tz))
	var newest: Vector2 = _pcx_want if _pcx_want != null else (_pcx_sent[-1][0] as Vector2)
	if lt.distance_to(newest) < 0.6 or Time.get_ticks_msec() - int(_pcx_sent[-1][1]) > 1500:
		return false
	for i in range(_pcx_sent.size() - (1 if _pcx_want == null else 0)):
		if lt.distance_to(_pcx_sent[i][0] as Vector2) < 0.6:
			self_target = newest
			return true
	return false


const PCX_CLICK_PX: = 40.0








static var pcast_log: = false

func pcast_anchor(e: Node3D):
	if e == null or not is_instance_valid(e):
		return null
	var cur: = Vector2(e.bx, e.bz)
	var p = null
	if e == self_ent:
		if _self_blend.z > 0.0 and not self_moving:
			p = cur + Vector2(_self_blend.x, _self_blend.y)
	elif str(e.kind) == "player" and e.get("_p18s") is Array and not (e._p18s as Array).is_empty():
		var last: Dictionary = (e._p18s as Array)[-1]
		if bool(last.get("stop", false)) and last.get("x") != null:
			p = Vector2(float(last.x), float(last.z))
	if p == null:
		return null
	var gap: = (p as Vector2).distance_to(cur)
	if gap < 0.05 or gap > 12.0:
		return null
	if pcast_log:
		print("JOBSRO castgap %d %s %.2f u" % [int(e.get("id")) if e.get("id") != null else -1, "self" if e == self_ent else "player", gap])
	return p


func pcast_at(e: Node3D, cb: Callable):
	var p = pcast_anchor(e)
	if p == null:
		return cb.call()
	var keep: Vector3 = e.global_position
	e.global_position = Vector3((p as Vector2).x, keep.y, - (p as Vector2).y)
	var r = cb.call()
	e.global_position = keep
	return r






const PCX_TALK_U: = 6.0
const PCX_NPC_SHRINK: = 0.6

func pcx_npc_box(e: Node3D) -> AABB:
	var box: = AABB()
	var any: = false
	for mi in e.find_children("*", "MeshInstance3D", true, false):
		if not (mi as MeshInstance3D).is_visible_in_tree():
			continue
		var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = bb if not any else box.merge(bb)
		any = true
	return box if any else AABB(e.global_position - Vector3(0.5, 0, 0.5), Vector3(1, 2, 1))

func pcx_npc_hit(id: int, pos: Vector2) -> bool:
	var e: Node3D = ents[id]
	var ro: = cam.project_ray_origin(pos)
	var rd: = cam.project_ray_normal(pos)
	if p_gate_pick_t(e, ro, rd, pos) < INF:
		return true
	if p_person_pick(e, ro, rd, pos):
		return true


	for mi in e.find_children("*", "MeshInstance3D", true, false):
		var m3: = mi as MeshInstance3D
		if not m3.is_visible_in_tree() or m3.mesh == null:
			continue
		var gb: AABB = m3.global_transform * m3.get_aabb()
		if gb.intersects_ray(ro, rd) == null:
			continue
		if pcx_mesh_hit(m3, ro, rd):
			return true
	var lp: Vector3 = e.global_position + Vector3(0, float(e.label_y()) if e.has_method("label_y") else 2.5, 0)
	if cam.is_position_behind(lp):
		return false
	var sp: = cam.unproject_position(lp)
	return absf(pos.x - sp.x) <= 70.0 and absf(pos.y - sp.y) <= 16.0


func pcx_npc_range(e: Node3D, base: float) -> float:
	var box: = pcx_npc_box(e)
	if maxf(box.size.x, box.size.z) > 6.0:
		return maxf(PCX_TALK_U, base * 0.8)
	return PCX_TALK_U

func pcx_npc_click(id: int) -> bool:
	var e: Node3D = ents[id]
	if ui_root != null and ui_root.stall_block():
		return true
	target_id = id
	var nid: = str(e.npc_id)
	if nid.begins_with("tp_"):
		var def: = _tp_def(nid.substr(3))
		_walk_then(id, pcx_npc_range(e, float(def.get("interactRangeU", 25.0))), func():
			if ents.has(id):
				_open_teleport(id))
		p_pending_open_u(float(def.get("interactRangeU", 25.0)) - 0.1)
		return true
	if UiRoot.instance != null and load("res://scripts/event_ctf.gd").is_sook_npc(nid, str(e.model_key)):
		_walk_then(id, 6.0, func(): UiRoot.instance.open_window("event", {"view": "sook", "npcId": nid, "entityId": id}))
		return true
	if UiRoot.instance != null:
		var r: Dictionary = load("res://scripts/ui/shop_npc.gd").route(nid, str(e.model_key))
		if str(r.get("window", "")) != "":
			_walk_then(id, minf(float(r.range), pcx_npc_range(e, float(r.range))), func(): UiRoot.instance.open_window(str(r.window), r.arg))
			p_pending_open_u(float(r.range))
			return true
	return false








var pstop_at: = -1.0

func pstop_casting() -> bool:
	if self_ent == null or pstop_at < 0.0:
		return false
	var win: = maxf(250.0, float(Net.rtt_ms) * 1.5 + 150.0)
	return _now() - pstop_at <= win and ( not _p42.is_empty() or _now() < _self_cast_until)


var pstop_held = null

func pstop_release() -> void :
	pstop_at = -1.0
	if pstop_held is Dictionary:
		var d: Dictionary = pstop_held
		pstop_held = null
		_self_move(d)



static var _pcx_faces: = {}

func pcx_mesh_hit(m3: MeshInstance3D, ro: Vector3, rd: Vector3) -> bool:
	var key: = m3.mesh.get_rid()
	var f: PackedVector3Array = _pcx_faces.get(key, PackedVector3Array())
	if not _pcx_faces.has(key):
		f = m3.mesh.get_faces()
		_pcx_faces[key] = f
	if f.is_empty():
		return true
	var inv: = m3.global_transform.affine_inverse()
	var lro: Vector3 = inv * ro
	var lrd: Vector3 = (inv.basis * rd).normalized()
	var i: = 0
	while i + 2 < f.size():
		if Geometry3D.ray_intersects_triangle(lro, lrd, f[i], f[i + 1], f[i + 2]) != null:
			return true
		i += 3
	return false


func p_fx2live() -> void :
	var scn: = get_tree().current_scene
	if scn == null:
		return
	var tot: = 0
	var orphan: = 0
	var routed: = 0
	var per: = {}
	var per_own: = {}
	var glob: = 0
	for c in scn.get_children():
		if c.get("efp_name") == null or bool(c.get("killed")):
			continue
		tot += 1
		if bool(c.get("_global")):
			glob += 1
		var o = c.get("owner_ent")
		if o == null or not is_instance_valid(o):
			orphan += 1
		else:
			per_own[o.get_instance_id()] = int(per_own.get(o.get_instance_id(), 0)) + 1
		var d = c.get("driver")
		if d is Callable and (d as Callable).is_valid() and str((d as Callable).get_method()) == "_follow":
			routed += 1
		var k: = str(c.get("efp_name")).get_file()
		per[k] = int(per.get(k, 0)) + 1
	var top: = per.keys()
	top.sort_custom( func(x, y): return int(per[x]) > int(per[y]))
	var ts: = []
	for k in top.slice(0, 8):
		ts.append("%s=%d" % [k, int(per[k])])
	var mx: = 0
	for k in per_own:
		mx = maxi(mx, int(per_own[k]))
	var ng: = int(ClassDB.class_call_static("EfpNative", "global_count")) if ClassDB.class_exists("EfpNative") and ClassDB.class_has_method("EfpNative", "global_count") else -1
	var bv: = 0
	var bs: = 0
	var bt = get_tree().root.find_child("Fx2Batch", true, false)
	if bt is MeshInstance3D and (bt as MeshInstance3D).mesh is ArrayMesh:
		var am: ArrayMesh = (bt as MeshInstance3D).mesh
		bs = am.get_surface_count()
		for i in bs:
			bv += am.surface_get_array_len(i)
	print("JOBSRO fx2live total %d no_owner %d routed %d owners %d max_per_owner %d batched %d native_global %d batch_surf %d batch_verts %d fxplayer_active %d fps %d top %s" % [tot, orphan, routed, 
		per_own.size(), mx, glob, ng, bs, bv, FxPlayer.active.size(), Engine.get_frames_per_second(), " ".join(ts)])








func p_prestop(d: Dictionary) -> void :
	if self_ent == null or not online or self_ent.dead:
		return
	var g: = str(d.get("groupId", ""))
	if g == "" or (p97_anim.is_empty() and p97_nostop.is_empty()):
		return
	var base: = p68_group_of(g)
	if p97_nostop.has(g) or p97_nostop.has(base) or p_nostop_local(g, base):
		return
	_pcx_want = null
	if not self_moving:
		return
	Net.send("move.stop", mv_stamp("move.stop", {}))
	_ctl("pred", "prestop %s at %.2f %.2f" % [g, self_ent.bx, self_ent.bz])


func p_hold_ms(g: String, anim_ms: float) -> float:
	var base: = p68_group_of(g)
	if p97_nostop.has(g) or p97_nostop.has(base):
		return anim_ms
	var mv: = -1.0
	if p79_move.has(g) or p79_move.has(base):
		var v = p79_move.get(g, p79_move.get(base))
		if v is Array:
			var l: = p73_level(g)
			mv = float(v[clampi(l - 1, 0, v.size() - 1)]) if l > 0 else float(v[v.size() - 1])
		else:
			mv = float(v)
	return clampf(maxf(anim_ms, mv), 0.0, P97_JOY_CAP_MS)



func p_nostop_local(g: String, base: String) -> bool:
	if str(_skg().get(base, _skg().get(g, {})).get("kind", "")) == "imbue":
		return true
	return base.begins_with("lightning_gyeonggong_") or base == "rog_daggera_speed_a"



func p_wr_t0() -> int:
	var rs = Net.get("_p18l_resume_ms")
	return maxi(_load_t0, int(rs) if rs != null else 0)










const PCK_FILE: = "res://data/pick_boxes.json"
static var pck_boxes: = {}
static var pck_loaded: = false

static func pck_box(file: String):
	if not pck_loaded:
		pck_loaded = true
		var raw = JSON.parse_string(FileAccess.get_file_as_string(PCK_FILE)) if FileAccess.file_exists(PCK_FILE) else null
		if raw is Dictionary and raw.get("boxes") is Dictionary:
			pck_boxes = raw.boxes
	var f: = file.to_lower()
	for i in 4:
		if pck_boxes.has(f):
			var b: Array = pck_boxes[f]
			return AABB(Vector3(float(b[0]), float(b[1]), - float(b[5])), Vector3(float(b[3]) - float(b[0]), float(b[4]) - float(b[1]), float(b[5]) - float(b[2])))
		var s2: = f.trim_suffix("_champ").trim_suffix("_clon2").trim_suffix("_clon")
		if s2 == f:
			break
		f = s2
	return null


func pck_parts(e: Node3D) -> Array:
	var mm: Dictionary = e.modelmap().get(str(e.model_key), {})
	if mm.is_empty():
		mm = e.modelmap().get("mob_" + str(e.model_key), {})
	var file: = str(mm.get("file", e.model_key))
	var node = e.get("rider") if e.get("rider") != null else e.get("_vis")
	if node != null and is_instance_valid(node):
		var b = pck_box(file)
		if b != null:
			return [node, b]
	var mt = mm.get("mount")
	var mn = e.get("mnt")
	if mt is Dictionary and mn != null and is_instance_valid(mn):
		var b2 = pck_box(str(mt.get("file", "")))
		if b2 != null:
			return [mn, b2]
	return [node if node != null and is_instance_valid(node) else e, null]


func pck_mob_t(e: Node3D, ro: Vector3, rd: Vector3) -> float:
	var pp: = pck_parts(e)
	var node: Node3D = pp[0]
	if pp[1] == null:
		var bt: = INF
		for mi in e.find_children("*", "MeshInstance3D", true, false):
			var m3: = mi as MeshInstance3D
			if not m3.is_visible_in_tree() or m3.mesh == null or m3 == e.get("hpbar") or m3.name == "pvp_mark":
				continue
			var gb: AABB = m3.global_transform * m3.get_aabb()
			var gh = gb.intersects_ray(ro, rd)
			if gh != null and pcx_mesh_hit(m3, ro, rd):
				bt = minf(bt, ro.distance_to(gh))
		return bt
	var xf: = node.global_transform
	var inv: = xf.affine_inverse()
	var hit = (pp[1] as AABB).intersects_ray(inv * ro, inv.basis * rd)
	return ro.distance_to(xf * (hit as Vector3)) if hit != null else INF


func pck_hover(pos: Vector2) -> int:
	if cam == null or self_ent == null:
		return -1
	var ro: = cam.project_ray_origin(pos)
	var rd: = cam.project_ray_normal(pos)
	var best: = -1
	var bt: = INF
	for id in ents:
		var e: Node3D = ents[id]
		if str(e.kind) != "monster" or not _p23c_tappable(id, e) or Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length() > 60.0:
			continue
		var t: = pck_mob_t(e, ro, rd)
		if t < bt:
			bt = t
			best = id
	return best if best >= 0 else _p23c_near_pick(pos)


func p_lru_zone_trim() -> void :
	var an = load("res://scripts/anim.gd")
	var before: int = an._lib_cache.size()
	var n: int = an.p_lru_trim(0)
	print("JOBSRO lru zone trim: %d of %d skill libraries released (%d still used by live bodies)" % [n, before, before - n])









const P_GFX_QUIET_MS: = 1500
const P_GFX_CAP_MS: = 180000
const P_GFX_TEXT: = "Preparing graphics for your device - first time only"
static var p_gfx_force: = false
var p_gfx_since: = 0
var p_gfx_last: = 0
var p_gfx_count: = 0
var p_gfx_start: = 0
var p_gfx_total: = 0.0
var p_gfx_label: Label = null

func p_gfx_marker() -> String:


	var exe: = OS.get_executable_path()
	var mt: = FileAccess.get_modified_time(exe) if exe != "" else 0
	var key: = "%d_%s" % [mt, OS.get_version()] if mt > 0 else str(Engine.get_meta(&"jobsro_version", "0"))
	return "user://gfx_prep_%s.done" % key.validate_filename()

func p_gfx_needed() -> bool:
	if p_gfx_since < 0:
		return false
	if OS.get_name() != "iOS" and not p_gfx_force:
		return false
	return p_gfx_force or not FileAccess.file_exists(p_gfx_marker())

func p_gfx_expected() -> float:
	var ref = null
	if FileAccess.file_exists("res://data/ios_gfx_prep.json"):
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/ios_gfx_prep.json"))
		if j is Dictionary:
			ref = j.get(str(zone_loaded))
	if ref != null and float(ref) > 0.0:
		return float(ref)
	var seen: = {}
	for gi in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not (gi as Node3D).is_visible_in_tree():
			continue
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			var m: Mesh = (gi as MeshInstance3D).mesh
			for si in m.get_surface_count():
				var mt = (gi as MeshInstance3D).get_active_material(si)
				seen["%d|%d" % [mt.get_rid().get_id() if mt != null else 0, m.surface_get_format(si) if m is ArrayMesh else 0]] = true
		else:
			seen[gi.get_class() + str((gi as GeometryInstance3D).material_override)] = true
	return maxf(60.0, float(seen.size()))

func p_gfx_ui(pct: int) -> void :
	if p_gfx_label == null or not is_instance_valid(p_gfx_label):
		p_gfx_label = Label.new()
		p_gfx_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		p_gfx_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p_gfx_label.add_theme_font_size_override("font_size", 22)
		p_gfx_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.75))
		p_gfx_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		p_gfx_label.add_theme_constant_override("outline_size", 6)
		p_gfx_label.size = Vector2(900, 30)
		p_gfx_label.position = Vector2(-450, -108)
		load_layer.add_child(p_gfx_label)
	p_gfx_label.visible = pct >= 0
	if pct >= 0:
		p_gfx_label.text = "%s  %d%%" % [P_GFX_TEXT, pct]
		load_bar.value = pct

func p_gfx_prep_hold() -> bool:
	if not p_gfx_needed():
		return false
	var now: = Time.get_ticks_msec()
	var pc: = p_pipe_total()
	if p_gfx_since == 0:
		p_gfx_since = now
		p_gfx_last = now
		p_gfx_count = pc
		p_gfx_start = pc
		p_gfx_total = p_gfx_expected()
		print("JOBSRO gfx prep start zone %s expected %d pipelines" % [str(zone_loaded), int(p_gfx_total)])
	if pc != p_gfx_count:
		p_gfx_count = pc
		p_gfx_last = now
	var made: = float(pc - p_gfx_start)
	var quiet: = now - p_gfx_last >= P_GFX_QUIET_MS and now - p_gfx_since >= P_GFX_QUIET_MS
	if quiet or now - p_gfx_since >= P_GFX_CAP_MS:
		p_gfx_ui(100)
		print("JOBSRO gfx prep done %d ms, %d pipelines (%s)" % [now - p_gfx_since, int(made), "settled" if quiet else "cap"])
		if quiet and not p_gfx_force:
			for old in DirAccess.get_files_at("user://"):
				if old.begins_with("gfx_prep_") and old.ends_with(".done"):
					DirAccess.remove_absolute("user://" + old)
			var f: = FileAccess.open(p_gfx_marker(), FileAccess.WRITE)
			if f != null:
				f.store_string("""%d pipelines %d ms
""" %[int(made), now - p_gfx_since])
				f.close()
		p_gfx_since = -1
		get_tree().create_timer(1.0).timeout.connect( func(): if p_gfx_label != null and is_instance_valid(p_gfx_label): p_gfx_label.visible = false)
		return false
	var tot: = maxf(p_gfx_total, made / 0.95)
	p_gfx_ui(clampi(int(made / tot * 100.0), 0, 99))
	return true


var _p_leash_toast: = 0

func p_trade_leash_block(tgt = null) -> bool:
	var tc = load("res://scripts/trade/trade_client.gd").instance
	if tc == null or not ("leash" in tc) or (tc.leash as Dictionary).is_empty():
		return false
	if not p_leash_holds(tc, tgt):
		return false
	if Time.get_ticks_msec() - _p_leash_toast > 2500 and ui_root != null:
		_p_leash_toast = Time.get_ticks_msec()
		ui_root.toast("Wait for your transport.")
	return true

func p_own_transport(id: int) -> bool:
	var tc = load("res://scripts/trade/trade_client.gd").instance
	if tc == null:
		return false
	var tp = tc.cargo.get("transport", {})
	return tp is Dictionary and tp.get("id") != null and int(tp.id) == id



func p_transport_attack_refusal(id: int) -> String:
	var e = ents.get(id)
	if e == null or not is_instance_valid(e):
		return ""
	var mk: = str(e.get("model_key")).to_upper()
	if not (mk.begins_with("COS_T_") or str(e.get("kind")) == "transport"):
		return ""
	var tc = load("res://scripts/trade/trade_client.gd").instance
	var ow: = int(e.get("p26_owner")) if e.get("p26_owner") != null else -1
	if ow < 0:
		return ""
	if tc != null and "party_ids" in tc and (tc.party_ids as Dictionary).has(ow):
		return "You cannot attack a party member's transport."
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc == null:
		return ""
	var mine: = str(jc.job_of(self_id, self_id).get("kind", ""))
	var theirs: = str(jc.job_of(ow, self_id).get("kind", ""))
	if mine == "" or theirs == "":
		return "You cannot attack that transport."
	if mine in ["trader", "hunter"] and theirs != "thief":
		return "You cannot attack that transport."
	if mine == "thief" and not (theirs in ["trader", "hunter"]):
		return "You cannot attack that transport."
	return ""

func p_trade_goods_pick(id: int) -> bool:
	var tc = load("res://scripts/trade/trade_client.gd").instance
	if tc == null or not tc.has_method("p_pick_item"):
		return false
	if tc.has_method("p_nt_held") and tc.p_nt_held(id):
		return true
	if "fake_pile" in tc and (tc.fake_pile as Dictionary).has(id):
		p_goods_walk_pick(id)
		return true
	if tc.p_pick_item(id):
		_status("pick up %s" % (ents[id].ename if ents.has(id) else "goods"))
		return true
	return false



func p_rider_to_transport(id: int) -> int:
	if id == self_id or not ents.has(id):
		return id
	var e = ents[id]
	if str(e.get("kind")) != "player":
		return id
	var mt = e.get("p398_mount")
	if mt is Dictionary and mt.get("transport") != null and ents.has(int(mt.transport)):
		return int(mt.transport)
	return id


func p_jobrem_log(id: int) -> void :
	var e = ents.get(id)
	if e == null or not is_instance_valid(e):
		return
	var jc = load("res://scripts/jobs/job_client.gd").instance
	var jb: Dictionary = jc.job_of(id, self_id) if jc != null else {}
	if not jb.is_empty() or str(e.get("model_key")).begins_with("COS_T_"):
		print("JOBSRO jobrem id %d kind %s job %s model %s at %.1f,%.1f" % [id, str(e.kind), str(jb.get("kind", "")), str(e.get("model_key")), float(e.bx), float(e.bz)])




func p_bar_equip(i: int) -> bool:
	if i < 0 or i >= bag.size() or not (bag[i] is Dictionary):
		return false
	var Db = load("res://scripts/ui/item_db.gd")
	var d: Dictionary = Db.def(str(bag[i].get("itemId", "")))
	if not Db.is_equippable(d):
		return false
	var inv = ui_root.get("inventory") if ui_root != null else null
	if inv != null and inv.has_method("_equip_double"):
		inv._equip_double(i)
		return true
	return false

func p_bar_gear_index(item_id: String) -> int:
	if item_id == "":
		return -1
	var Db = load("res://scripts/ui/item_db.gd")
	if not Db.is_equippable(Db.def(item_id)):
		return -1
	for i in bag.size():
		if bag[i] is Dictionary and str(bag[i].get("itemId", "")) == item_id:
			return i
	return -1




const P_GATE_HALF: = 2.5
const P_GATE_H: = 4.0
func p_gate_pick_t(e: Node3D, ro: Vector3, rd: Vector3, pos: Vector2) -> float:
	if str(e.get("kind")) != "npc" or str(e.get("npc_id")) != "tp_store_td_gate":
		return INF
	var c: Vector3 = e.global_position
	var box: = AABB(c - Vector3(P_GATE_HALF, 0.3, P_GATE_HALF), Vector3(P_GATE_HALF * 2.0, P_GATE_H, P_GATE_HALF * 2.0))
	var hit = box.intersects_ray(ro, rd)
	if hit != null:
		return ro.distance_to(hit)
	var lp: Vector3 = c + Vector3(0, float(e.label_y()) if e.has_method("label_y") else 2.5, 0)
	if not cam.is_position_behind(lp):
		var sp: = cam.unproject_position(lp)
		if absf(pos.x - sp.x) <= 70.0 and absf(pos.y - sp.y) <= 16.0:
			return ro.distance_to(lp)
	return INF






var _p_ehp_last: = {}
func p_transport_dead_ok(id: int, d: Dictionary) -> bool:
	var e = ents.get(id)
	if e == null or not str(e.get("model_key")).begins_with("COS_T_"):
		return true
	if _p_ehp_last.has(id):
		return float(_p_ehp_last[id]) <= 0.0
	if d.get("dstHp") != null:
		return float(d.dstHp) <= 0.0
	return float(e.get("hp")) <= 0.0








func p_leash_holds(tc, tgt) -> bool:
	if not tc.has_transport():
		tc.leash = {}
		return false
	var tid = (tc.cargo.get("transport", {}) as Dictionary).get("id")
	var te = ents.get(int(tid)) if tid != null else null
	var tp: = Vector2.INF
	if te != null and is_instance_valid(te) and not bool(te.get("dead")):
		tp = Vector2(float(te.bx), float(te.bz))
	elif tid != null and ents.has(int(tid)):
		tc.leash = {}
		return false
	elif tc.leash.get("transport") is Dictionary and tc.leash.transport.get("x") != null:
		tp = Vector2(float(tc.leash.transport.x), float(tc.leash.transport.z))
	if tp == Vector2.INF or not (tgt is Vector2) or self_ent == null:
		return tgt == null and tp != Vector2.INF
	var me: = Vector2(self_ent.bx, self_ent.bz)
	return (tgt as Vector2).distance_to(tp) >= me.distance_to(tp)


func p_joy_leash_target(v: Vector2):
	if cam == null or self_ent == null or not cam.has_method("ground_basis"):
		return null
	var gb: Array = cam.ground_basis()
	var gdir: Vector3 = gb[0] * - v.y + gb[1] * v.x
	var dir: = Vector2(gdir.x, - gdir.z)
	if dir.length() < 0.0001:
		return null
	return Vector2(self_ent.bx, self_ent.bz) + dir.normalized() * (5.0 + minf(1.0, v.length()) * 16.0)






const P_GOODS_PICK_U: = 1.5

func p_goods_walk_pick(id: int) -> void :
	if not ents.has(id) or self_ent == null:
		return
	_status("pick up %s" % ents[id].ename)
	_walk_then(id, P_GOODS_PICK_U, func() -> void :
		var tc = load("res://scripts/trade/trade_client.gd").instance
		if tc == null or not ents.has(id) or not (tc.fake_pile as Dictionary).has(id) or self_ent == null or self_ent.dead:
			return
		if self_ent.anim != null:
			self_ent.anim.play_pickup()
		if audio != null:
			audio.pickup(self_ent)
		tc.p_pick_item(id))






var _p_ttown_toast: = 0

func p_thief_town_target(me: Vector2, tgt: Vector2) -> Vector2:
	var tc = load("res://scripts/trade/trade_client.gd").instance
	if tc == null or not tc.has_transport() or str(tc.job_kind()) != "thief":
		return tgt
	var TA = load("res://scripts/town_areas.gd")
	var z: = str(zone_id)
	var d: = me.distance_to(tgt)
	if d < 0.001 or TA.in_town(z, me.x, me.y):
		return tgt
	var dir: = (tgt - me) / d
	var mg: = dir * P_TTOWN_MARGIN
	if not TA.in_town(z, tgt.x + mg.x, tgt.y + mg.y) and not p_town_on_path(TA, z, me, tgt + mg):
		return tgt
	var last: = me
	var s: = 0.25
	while s <= d:
		var q: = me + dir * s
		if TA.in_town(z, q.x + mg.x, q.y + mg.y):
			break
		last = q
		s += 0.25
	if Time.get_ticks_msec() - _p_ttown_toast > 2500 and ui_root != null:
		_p_ttown_toast = Time.get_ticks_msec()
		ui_root.toast("A thief with a trade transport cannot enter a town.")
	return last

func p_town_on_path(TA, z: String, me: Vector2, tgt: Vector2) -> bool:
	var d: = me.distance_to(tgt)
	var s: = 0.5
	while s < d:
		var q: = me.lerp(tgt, s / d)
		if TA.in_town(z, q.x, q.y):
			return true
		s += 0.5
	return false







const P_PEND_STILL_MS: = 350

func p_pending_open_u(u: float) -> void :
	if not _pending.is_empty():
		_pending["open_u"] = u
		_pending["lp"] = Vector2(self_ent.bx, self_ent.bz)
		_pending["still"] = Time.get_ticks_msec()

func p_pending_stopped_near(e: Node3D) -> bool:
	if not _pending.has("open_u") or self_ent == null:
		return false
	var p: = Vector2(self_ent.bx, self_ent.bz)
	if p.distance_to(_pending.lp as Vector2) > 0.05:
		_pending["lp"] = p
		_pending["still"] = Time.get_ticks_msec()
		return false
	if Time.get_ticks_msec() - int(_pending.still) < P_PEND_STILL_MS:
		return false
	return Vector2(e.bx - p.x, e.bz - p.y).length() <= float(_pending.open_u)



const P_TTOWN_MARGIN: = 1.0

func p_ttown_active() -> bool:
	var tc = load("res://scripts/trade/trade_client.gd").instance
	return tc != null and tc.has_transport() and str(tc.job_kind()) == "thief"


func p_tlock() -> bool:
	var tc = load("res://scripts/trade/trade_client.gd").instance
	return tc != null and tc.has_method("p_transport_locked") and tc.p_transport_locked()







const P_TCORPSE_MS: = 2500.0
var _p_tdying: = {}

func p_tcorpse_note(id: int) -> void :
	if ents.has(id) and str(ents[id].get("model_key")).to_upper().begins_with("COS_T_"):
		_p_tdying[id] = _now()

func p_tcorpse_hold(id: int) -> bool:
	if not ents.has(id) or not is_instance_valid(ents[id]):
		return false
	var e = ents[id]
	if not str(e.get("model_key")).to_upper().begins_with("COS_T_"):
		return false
	var died: bool = (_p_tdying.has(id) and _now() - float(_p_tdying[id]) < 4000.0) or bool(e.get("dead"))\
	or (_p_ehp_last.has(id) and float(_p_ehp_last[id]) <= 0.0)
	if not died or e.has_meta(&"p_corpse"):
		return died and e.has_meta(&"p_corpse")
	e.set_meta(&"p_corpse", true)
	_p_tdying.erase(id)
	if target_id == id:
		target_id = -1
	var tree: = get_tree()
	tree.create_timer(0.15).timeout.connect( func() -> void :
		if ents.has(id) and is_same(ents[id], e) and is_instance_valid(e) and not bool(e.get("dead")) and e.has_method("set_dead"):
			e.set_dead(true))
	tree.create_timer(P_TCORPSE_MS / 1000.0).timeout.connect( func() -> void :
		if ents.has(id) and is_same(ents[id], e):
			remove_entity(id))
	return true






const P_PERSON_HALF: = 0.75
const P_NAME_PX: = Vector2(90.0, 20.0)

func p_person_pick(e: Node3D, ro: Vector3, rd: Vector3, pos: Vector2) -> bool:
	if str(e.get("kind")) != "npc" or str(e.get("npc_id")).begins_with("tp_"):
		return false
	var box: = pcx_npc_box(e)
	if maxf(box.size.x, box.size.z) > 6.0:
		return false
	var c: Vector3 = e.global_position
	var h: = maxf(1.6, float(e.get("height")) if e.get("height") != null else box.size.y)
	var hw: = maxf(P_PERSON_HALF, minf(1.5, maxf(box.size.x, box.size.z) * 0.5))
	var vol: = AABB(c - Vector3(hw, 0.1, hw), Vector3(hw * 2.0, h + 0.3, hw * 2.0))
	if vol.intersects_ray(ro, rd) != null:
		return true
	var lp: Vector3 = c + Vector3(0, float(e.label_y()) if e.has_method("label_y") else 2.5, 0)
	if cam.is_position_behind(lp):
		return false
	var sp: = cam.unproject_position(lp)
	return absf(pos.x - sp.x) <= P_NAME_PX.x and absf(pos.y - sp.y) <= P_NAME_PX.y


func p_name_pick(pos: Vector2) -> int:
	var best: = -1
	var bd: = INF
	for id in ents:
		var e = ents[id]
		if not is_instance_valid(e) or str(e.get("kind")) != "npc" or not _p23c_tappable(id, e):
			continue
		var d: = Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length()
		if d > 60.0:
			continue
		var lp: Vector3 = e.global_position + Vector3(0, float(e.label_y()) if e.has_method("label_y") else 2.5, 0)
		if cam.is_position_behind(lp):
			continue
		var sp: = cam.unproject_position(lp)
		if absf(pos.x - sp.x) <= P_NAME_PX.x and absf(pos.y - sp.y) <= P_NAME_PX.y and d < bd:
			bd = d
			best = int(id)
	return best







func p_fx_tgt(id: int):
	var e = ents.get(id)
	if e == null or not is_instance_valid(e) or not bool(e.get_meta(&"trade_ridden", false)):
		return e
	var tc = load("res://scripts/trade/trade_client.gd").instance
	var rid = tc.ridden.get(id) if tc != null and "ridden" in tc else null
	if rid != null and ents.has(int(rid)) and is_instance_valid(ents[int(rid)]):
		return ents[int(rid)]
	if rid != null and int(rid) == self_id and self_ent != null:
		return self_ent
	return e

func p_ridden_sync() -> void :
	var tc = load("res://scripts/trade/trade_client.gd").instance
	if tc == null or not ("ridden" in tc) or (tc.ridden as Dictionary).is_empty():
		return
	for tid in tc.ridden:
		var t = ents.get(int(tid))
		var r = p_fx_tgt(int(tid))
		if t == null or r == null or r == t or not is_instance_valid(t):
			continue
		if absf(float(t.bx) - float(r.bx)) > 0.01 or absf(float(t.bz) - float(r.bz)) > 0.01:
			t.bx = float(r.bx)
			t.bz = float(r.bz)
			t.global_position = (r as Node3D).global_position




func p_tlethal_note(dst: int, d: Dictionary) -> void :
	if not ents.has(dst) or not str(ents[dst].get("model_key")).begins_with("COS_T_"):
		return
	var dh = d.get("dstHp")
	if dh != null and float(dh) > 0.0:
		_p_ehp_last[dst] = float(dh)
		return
	if not _p_ehp_last.has(dst) or dh == null:
		return
	if bool(d.get("lethal", false)) and _num(d.get("dmg"), 0.0) + _num(d.get("imbueDmg"), 0.0) >= float(_p_ehp_last[dst]) - 1.0:
		_p_ehp_last[dst] = 0.0




var p_srv_lock: = false


var p_sc_last: = ""

func p_sc_msg(t: String) -> void :
	p_sc_last = t
	if ui_root != null and ui_root.has_method("toast"):
		ui_root.toast(t, 2.0)





func p_sc_add_transports(cand: Array) -> void :
	var jc = load("res://scripts/jobs/job_client.gd").instance
	if jc == null or (jc.job_of(int(self_id), int(self_id)) as Dictionary).is_empty():
		return
	for id in ents:
		var e = ents[id]
		if e == null or not is_instance_valid(e) or bool(e.get("dead")) or not (e as Node3D).visible:
			continue
		var mk: = str(e.get("model_key")).to_upper()
		if not (mk.begins_with("COS_T_") or str(e.get("kind")) == "transport"):
			continue
		if p_own_transport(int(id)) or int(e.get("p26_owner")) < 0 or int(e.get("p26_owner")) == int(self_id):
			continue
		if p_transport_attack_refusal(int(id)) != "":
			continue
		var d: = Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length()
		if d <= 45.0:
			cand.append([d, int(id)])



func p_pred_prune() -> void :
	var now: = _now()
	for k in _pred_hits.keys():
		if float(_pred_hits[k]) < now:
			_pred_hits.erase(k)
	if _pred_hits.size() > 1024:
		var ks: Array = _pred_hits.keys()
		ks.sort_custom( func(x, y): return float(_pred_hits[x]) < float(_pred_hits[y]))
		for i in ks.size() / 2:
			_pred_hits.erase(ks[i])
	p_dup_note("pred_prune")


var p_dup: = {}

func p_dup_note(k: String) -> void :
	p_dup[k] = int(p_dup.get(k, 0)) + 1

func p_dupstat_line() -> String:
	var FR2 = load("res://scripts/fx2/fx2_route.gd")
	var nconn: = Net.frame.get_connections().size() if Net != null else -1
	return "JOBSRO DUPSTAT %s tail_kills %d net_frame_handlers %d pred_hits %d actions %d ents %d" % [JSON.stringify(p_dup), int(FR2.p_tail_kills), 
		nconn, _pred_hits.size(), _actions.size(), ents.size()]


func p_lethal_prune() -> void :
	var now: = _now()
	for k in _p21w_lethal_at.keys():
		if now - float(_p21w_lethal_at[k]) >= 15000.0:
			_p21w_lethal_at.erase(k)
	if _p21w_lethal_at.size() > 1024:
		_p21w_lethal_at.clear()
	p_dup_note("lethal_prune")


const P_MOVE_METRICS: = preload("res://scripts/movement/move_metrics.gd")










const MV_RING: = 256
const MV_IGNORE_U: = 1.0
const MV_CORR_MS: = 200.0
var mv_seq: = 0
var mv_ring: Array = []
var mv_corr: = Vector2.ZERO
var mv_last_stop_s: = -1
var mv_last_click_s: = -1




func mv_stamp(t: String, d: Dictionary) -> Dictionary:
	if self_ent == null:
		return d
	mv_seq = (mv_seq + 1) % 65536
	d["s"] = mv_seq
	d["ct"] = Time.get_ticks_msec()
	if mv_ce >= 0:
		d["ce"] = mv_ce
	var stop: = t == "move.stop"
	var at: = Vector2(self_ent.bx + mv_corr.x, self_ent.bz + mv_corr.y)
	mv_ring.append({"s": mv_seq, "x": at.x, "z": at.y, "tx": float(d.get("x", at.x)), "tz": float(d.get("z", at.y)), "stop": stop})
	while mv_ring.size() > MV_RING:
		mv_ring.pop_front()
	if stop:
		mv_last_stop_s = mv_seq
	else:
		mv_last_click_s = mv_seq
	return d

func mv_entry(ack) -> Dictionary:
	if ack == null:
		return {}
	var a: = int(ack)
	for i in range(mv_ring.size() - 1, -1, -1):
		if int(mv_ring[i].s) == a:
			return mv_ring[i]
	return {}


static func mv_newer(a: int, b: int) -> bool:
	if b < 0:
		return true
	var dd: = (a - b + 65536) % 65536
	return dd != 0 and dd < 32768

func mv_echo_move(d: Dictionary) -> bool:
	var e: = mv_entry(d.get("ack"))
	if e.is_empty():
		return d.get("ack") != null
	if mv_last_ack >= 0 and mv_newer(mv_last_ack, int(d.ack)):
		return true
	if int(d.ack) == mv_last_ack:
		return false
	mv_last_ack = int(d.ack)
	mv_hold_until = 0.0
	var srv: = Vector2(float(d.fx), float(d.fz))
	var div: = srv - Vector2(float(e.x), float(e.z))
	if div.length() > SOFT_SNAP_U:
		_self_snaps += 1
		mv_shift_after(int(d.ack), div - mv_corr)
		mv_corr = Vector2.ZERO
		print("JOBSRO self snap %.2f u (ack %d)" % [div.length(), int(d.ack)])
		self_ent.bx += div.x
		self_ent.bz += div.y
		if d.get("fy") != null:
			self_ent.by = float(d.fy)
			self_ent.p24i_mark()
	elif div.length() > MV_IGNORE_U:
		mv_corr += div
		mv_shift_after(int(d.ack), div)
		print("JOBSRO self correct %.2f u (ack %d)" % [div.length(), int(d.ack)])
	if P_MOVE_METRICS.on:
		P_MOVE_METRICS.self_echo(div.length(), div.length() > SOFT_SNAP_U, div.length() > MV_IGNORE_U and div.length() <= SOFT_SNAP_U)
	var stx: = Vector2(float(d.get("tx", d.fx)), float(d.get("tz", d.fz)))
	if not bool(e.stop) and stx.distance_to(Vector2(float(e.tx), float(e.tz))) > 0.6:
		self_target = stx + mv_corr
	self_speed = float(d.get("speed", 7.5))
	if not _p21e_self_mounted:
		_p21e_foot_speed = self_speed
	if not mv_newer(mv_last_stop_s, int(d.ack)):
		self_moving = true
	self_ent.clear_face()
	return true

func mv_stale_stop(d: Dictionary) -> bool:
	var e: = mv_entry(d.get("ack"))
	var stale: = d.get("ack") != null and d.get("until") == null and (e.is_empty() or (mv_last_click_s >= 0 and mv_newer(mv_last_click_s, int(d.ack))))
	if not stale and d.get("ack") == null and d.get("until") == null and mv_last_ack >= 0 and self_moving and mv_last_click_s >= 0:
		stale = true
	if not stale and not e.is_empty():
		mv_stop_applies(d, e)
	return stale

func mv_corr_step(dt: float) -> void :
	if mv_corr.length() < 0.001:
		mv_corr = Vector2.ZERO
		return
	var k: = minf(1.0, dt * 1000.0 / MV_CORR_MS)
	var step: = mv_corr * k
	self_ent.bx += step.x
	self_ent.bz += step.y
	mv_corr -= step



var p6_prev: = Vector2.INF
var p6_vs: = 0.0

func p6_self_pace(dt: float) -> float:
	self_ent.p21c_pace_of(self_speed)
	return 1.0


var p_pred_flag: = {}
var p_pred_fired: = {}

func p_pred_note(d: Dictionary, src: int, dst: int, what: String) -> void :
	var sid: = str(d.get("skillId", ""))
	if sid == "" or str(d.get("kind", "")) != "skill":
		return
	var pk: = "%d|%d|%s|%d" % [src, dst, SkillFx.group_of_skill(sid), int(d.hitIndex) if d.get("hitIndex") != null else 0]
	if _pred_hits.has(pk) and not p_pred_fired.has(pk):
		p_pred_flag[pk] = what
	p_pred_fired.erase(pk)
	if p_pred_flag.size() > 512 or p_pred_fired.size() > 512:
		p_pred_flag.clear()
		p_pred_fired.clear()


static var p_statsz_prev: = {}

func p_statsz() -> void :
	var now: = {}
	var dirs: Array = ["res://scripts"]
	while not dirs.is_empty():
		var dp: String = dirs.pop_back()
		var da: = DirAccess.open(dp)
		if da == null:
			continue
		for sub in da.get_directories():
			dirs.append(dp + "/" + sub)
		for f in da.get_files():
			var fn: = f.trim_suffix(".remap")
			if fn.ends_with(".gdc"):
				fn = fn.trim_suffix(".gdc") + ".gd"
			if not fn.ends_with(".gd"):
				continue
			var path: = dp + "/" + fn
			if now.has(path + "#") or not ResourceLoader.has_cached(path):
				continue
			now[path + "#"] = true
			var sc = load(path)
			if sc == null:
				continue
			for pr in sc.get_property_list():
				if (int(pr.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or not (int(pr.type) in [TYPE_ARRAY, TYPE_DICTIONARY]):
					continue
				if str(pr.name) == "p_statsz_prev":
					continue
				var v = sc.get(pr.name)
				if v is Array or v is Dictionary:
					now[path.get_file() + "." + str(pr.name)] = v.size()
	for rc in get_tree().root.get_children():
		if rc == get_tree().current_scene or rc == self:
			continue
		var st: Array = [rc]
		while not st.is_empty():
			var nd: Node = st.pop_back()
			for ch in nd.get_children():
				st.append(ch)
			if nd.get_script() == null:
				continue
			for pr in nd.get_property_list():
				if (int(pr.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or not (int(pr.type) in [TYPE_ARRAY, TYPE_DICTIONARY]):
					continue
				var v = nd.get(pr.name)
				if v is Array or v is Dictionary:
					now["@" + str(nd.name) + "." + str(pr.name)] = v.size()
	var p_sig_objs: Array = [get_tree(), get_tree().root, RenderingServer]
	for rc in get_tree().root.get_children():
		if rc != get_tree().current_scene and rc != self:
			var st2: Array = [rc]
			while not st2.is_empty():
				var nd2: Node = st2.pop_back()
				p_sig_objs.append(nd2)
				for ch in nd2.get_children():
					st2.append(ch)
	for o in p_sig_objs:
		for sg in o.get_signal_list():
			var nc: int = o.get_signal_connection_list(sg.name).size()
			if nc > 0:
				now["~" + (str(o.name) if o is Node else o.get_class()) + "." + str(sg.name)] = nc
	var grow: Array = []
	var total: = 0
	for k in now:
		if str(k).ends_with("#"):
			continue
		total += int(now[k])
		var d: = int(now[k]) - int(p_statsz_prev.get(k, 0))
		if d != 0:
			grow.append([k, d, int(now[k])])
	grow.sort_custom( func(x, y): return absi(int(x[1])) > absi(int(y[1])))
	var parts: Array = []
	for i in mini(25, grow.size()):
		parts.append("%s %+d=%d" % grow[i])
	print("JOBSRO statsz objs %d containers %d total %d | %s" % [int(Performance.get_monitor(Performance.OBJECT_COUNT)), now.size() - now.keys().filter( func(k): return str(k).ends_with("#")).size(), total, ", ".join(PackedStringArray(parts))])
	p_statsz_prev = now




func p_ab_door_in(px: float, pz: float) -> void :
	var ab = load("res://scripts/events/arena_bases.gd")
	if nav == null or not ab.active():
		return
	ab.clamp_move(px, pz, nav.out_x, nav.out_z)
	nav.out_x = ab.out_x
	nav.out_z = ab.out_z

func p_ab_door_target(pos: Vector2, tgt: Vector2) -> Vector2:
	var ab = load("res://scripts/events/arena_bases.gd")
	if not ab.active():
		return tgt
	ab.clamp_move(float(pos.x), float(pos.y), float(tgt.x), float(tgt.y))
	return Vector2(ab.out_x, ab.out_z)








const P_SKY_MAX_U: = 300.0
const P_SKY_EDGE_U: = 2.0
const P_SKY_STEP_U: = 1.0
const P_SKY_DROP_U: = 3.0

func p_sky_target(me: Vector2, dir: Vector2):
	var reach: = P_SKY_MAX_U
	var zb = _zone_def(zone_loaded).get("bounds")
	if zb is Dictionary:
		var lo: = Vector2(float(zb.get("minX", -1000000000.0)) + P_SKY_EDGE_U, float(zb.get("minZ", -1000000000.0)) + P_SKY_EDGE_U)
		var hi: = Vector2(float(zb.get("maxX", 1000000000.0)) - P_SKY_EDGE_U, float(zb.get("maxZ", 1000000000.0)) - P_SKY_EDGE_U)
		if absf(dir.x) > 1e-06:
			reach = minf(reach, maxf(0.0, ((hi.x if dir.x > 0.0 else lo.x) - me.x) / dir.x))
		if absf(dir.y) > 1e-06:
			reach = minf(reach, maxf(0.0, ((hi.y if dir.y > 0.0 else lo.y) - me.y) / dir.y))
	var last: = me
	if nav == null:
		last = me + dir * reach
	else:
		last = p_sky_march(nav, me, dir, reach, self_ent.by)
	if last.distance_to(me) < 1.0:
		return null
	if Net.is_dev():
		print("JOBSRO sky click -> %.2f,%.2f (%.1f u, reach %.1f)" % [last.x, last.y, last.distance_to(me), reach])
	return last


static func p_sky_march(n, me: Vector2, dir: Vector2, reach: float, by: float) -> Vector2:
	var y: float = by if not is_nan(by) else n.sample_y(me.x, me.y)
	var last: = me
	var d: = P_SKY_STEP_U
	while d <= reach:
		var q: = me + dir * d
		var qy: float = n.sample_y(q.x, q.y, y)
		if is_nan(qy) or absf(qy - y) > P_SKY_DROP_U or n.is_blocked(q.x, q.y, qy) or qy < n.water_floor(q.x, q.y):
			break
		last = q
		y = qy
		d += P_SKY_STEP_U
	return last










const P_AIM_NEAR_U: = 30.0
const P_RT_MAX_U: = 60.0
const P_FLOOR_DY: = 4.0

func p_same_floor(e, dist: float) -> bool:
	if self_ent == null or is_nan(float(self_ent.by)) or is_nan(float(e.by)):
		return true
	return absf(float(e.by) - float(self_ent.by)) <= maxf(P_FLOOR_DY, 0.35 * dist)

func p_aim_near(id: int) -> bool:
	if self_ent == null or not ents.has(id):
		return false
	var e = ents[id]
	var dd: = Vector2(float(e.bx) - float(self_ent.bx), float(e.bz) - float(self_ent.bz)).length()
	return dd <= P_AIM_NEAR_U and p_same_floor(e, dd)

func p_retarget_pick(gone: int) -> int:
	if self_ent == null:
		return -1
	var r: float = self_ent.rot_y if is_nan(self_ent.rot_draw) else self_ent.rot_draw
	var f: = Vector2(sin(r), cos(r))
	var best: = -1
	var bc: = INF
	for id in ents:
		var e = ents[id]
		if int(id) == gone or str(e.kind) != "monster" or bool(e.dead):
			continue
		var v: = Vector2(float(e.bx) - float(self_ent.bx), float(e.bz) - float(self_ent.bz))
		var dd: = v.length()
		if dd > P_RT_MAX_U or not p_same_floor(e, dd):
			continue
		var c: = dd * (1.5 - 0.5 * (v.normalized().dot(f) if dd > 0.01 else 1.0))
		if c < bc:
			bc = c
			best = int(id)
	return best







const P_NPC_OVER_KINDS: = ["player", "pet", "growth_pet", "cos", "horse", "transport", "mount"]

func p_npc_yields(e) -> bool:
	if e == null or not is_instance_valid(e):
		return false
	var k: = str(e.get("kind"))
	if k in P_NPC_OVER_KINDS:
		return true
	var mk: = str(e.get("model_key")).to_upper()
	if mk.begins_with("COS_") or mk.contains("ELEPHANT"):
		return true
	return k == "monster" and e.get("p26_owner") != null and int(e.p26_owner) >= 0

func p_npc_over(best: int, pos: Vector2) -> int:
	if best < 0 or not ents.has(best) or self_ent == null or cam == null or not p_npc_yields(ents[best]):
		return best
	var ro: = cam.project_ray_origin(pos)
	var rd: = cam.project_ray_normal(pos)
	var npc: = -1
	var nd: = INF
	for id in ents:
		var e = ents[id]
		if not is_instance_valid(e) or str(e.get("kind")) != "npc" or not _p23c_tappable(id, e) or not p_trade_npc(str(e.get("npc_id"))):
			continue
		var d: = Vector2(e.bx - self_ent.bx, e.bz - self_ent.bz).length()
		if d > 60.0 or d >= nd:
			continue
		if p_person_pick(e, ro, rd, pos):
			nd = d
			npc = int(id)
	if npc >= 0:
		print("JOBSRO npc over: tap on %s %d -> npc %d" % [str(ents[best].get("kind")), best, npc])
		return npc
	return best




static var p_trade_npcs: = {}

func p_trade_npc(nid: String) -> bool:
	var k: = nid.to_lower()
	if k == "" or k.contains("stable"):
		return false
	if p_trade_npcs.is_empty():
		var raw = JSON.parse_string(FileAccess.get_file_as_string("res://data/trade_data.json"))
		var nn = raw.get("npcs") if raw is Dictionary else null
		if nn is Dictionary:
			for n in nn:
				p_trade_npcs[str(n).to_lower()] = true
		p_trade_npcs["-"] = false
	if bool(p_trade_npcs.get(k, false)):
		return true
	var tc = load("res://scripts/trade/trade_client.gd").instance
	return tc != null and tc.has_method("known_npc") and bool(tc.known_npc(nid))







func mv_shift_after(ack: int, v: Vector2) -> void :
	for r in mv_ring:
		if mv_newer(int(r.s), ack):
			r.x = float(r.x) + v.x
			r.z = float(r.z) + v.y

func mv_stop_applies(d: Dictionary, e: Dictionary) -> void :
	if d.get("x") == null or d.get("z") == null:
		mv_corr = Vector2.ZERO
		return
	var err: = Vector2(float(d.x), float(d.z)) - Vector2(self_ent.bx + mv_corr.x, self_ent.bz + mv_corr.y)
	mv_corr = Vector2.ZERO
	if not e.is_empty():
		mv_shift_after(int(d.ack), err)





func mv_stamp_act(d: Dictionary) -> void :
	if self_ent == null or not Net.soft_move:
		return
	mv_seq = (mv_seq + 1) % 65536
	var at: = Vector2(self_ent.bx + mv_corr.x, self_ent.bz + mv_corr.y)
	if is_finite(at.x) and is_finite(at.y):
		d["px"] = snappedf(at.x, 0.01)
		d["pz"] = snappedf(at.y, 0.01)
	d["s"] = mv_seq
	d["ct"] = Time.get_ticks_msec()
	if mv_ce >= 0:
		d["ce"] = mv_ce
	mv_ring.append({"s": mv_seq, "x": at.x, "z": at.y, "tx": at.x, "tz": at.y, "stop": false})
	while mv_ring.size() > MV_RING:
		mv_ring.pop_front()





const MV_HOLD_MAX_MS: = 5000.0
var mv_hold_until: = 0.0

func mv_hold_note(d: Dictionary) -> void :
	if d.get("until") == null or d.get("st") == null:
		return
	var ms: = float(d.until) - float(d.st)
	if not is_finite(ms) or ms <= 0.0:
		return
	mv_hold_until = _now() + minf(ms, MV_HOLD_MAX_MS)
	if Net.is_dev():
		print("JOBSRO self hold %d ms (ack %s)" % [int(minf(ms, MV_HOLD_MAX_MS)), str(d.get("ack"))])




var mv_ce: = -1
var mv_last_ack: = -1

func mv_ce_note(d: Dictionary) -> bool:
	var v = d.get("ce")
	if (v is int or v is float) and is_finite(float(v)) and float(v) >= 0.0:
		var rose: = int(v) > maxi(mv_ce, 0)
		mv_ce = int(v)
		return rose
	return false




func mv_reset_epoch() -> void :
	mv_ring.clear()
	mv_corr = Vector2.ZERO
	mv_hold_until = 0.0
	if Net.is_dev():
		print("JOBSRO self epoch %d: pending inputs dropped" % mv_ce)







const P398_BEHIND: = 1000000000.0
var p398_room_test: = false
var p398_zone_room: = false

func p398_event_room() -> bool:
	if p398_room_test or p398_zone_room:
		return true
	var ev = load("res://scripts/event_ctf.gd").instance
	if ev != null and is_instance_valid(ev) and ev.in_event_zone():
		return true
	var sty = load("res://scripts/events/styria_clash.gd").instance
	return sty != null and is_instance_valid(sty) and sty.running()






const P398_STICKY: = 0.64
var p398_promotions: = 0
