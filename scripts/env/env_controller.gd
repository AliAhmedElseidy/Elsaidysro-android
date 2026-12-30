class_name SroEnvController
extends Node











signal env_updated(ctrl)

const H0: = 20000.0
const G0: = 5000.0
const GLOW_SCALE: = 80000.0
const TERRAIN_RADIUS_MUL: = 1.4
const SMOOTH_RATE: = 0.5
const DEFAULT_FALLBACK: = 0
const ENV_MAGIC: = 1447382349
const NO_ENV: = 65535

const ZONE_FALLBACK: = {
	"jangan": 0, "jangan_province": 0, "donwhang_province": 1, "europe_province": 30, 
	"hotan_province": 10, "samarkand_province": 43, "ctf_arena": 49, "arena_score_8": 48, 
}

static var current: SroEnvController = null
static var _profiles_by_id: = {}
static var profile_names: = {}


var levels: Array = []


var zone_id: = ""
var fallback_profile: = DEFAULT_FALLBACK
var world_env: Environment
var sun: DirectionalLight3D
var terrain_material: ShaderMaterial
var camera: Camera3D
var water_material: Material
var sky: Node3D


var override_time: = -1.0
var override_moon_phase: = -1
var override_profile: = -1
var view_level: = 0






const DAY_T: = 0.375
const FOG_NEAR_CLEAR_U: = 90.0
const FOG_MIN_SPAN_U: = 40.0
var day_only: = true
var fog_on: = true
var ab_fog_v10: = false
var calib: = 1.0


var clock_time: = 0.5
var clock_moon_phase: = 15
var clock_rate: = 0.0
var clock_server_time: = 0.0
var _anchor_ticks_ms: = 0


var grid_ok: = false
var grid_origin_x: = 0
var grid_origin_z: = 0
var grid_cell: = 48
var grid_cols: = 0
var grid_rows: = 0
var grid_env_ids: = PackedInt32Array()
var grid_water_level: = PackedFloat32Array()
var grid_water_type: = PackedByteArray()


var _target: = {"v": PackedFloat32Array(), "s": PackedFloat32Array()}
var _smoothed: = {"v": PackedFloat32Array(), "s": PackedFloat32Array()}
var _snap: = true
const SAMPLE_EPS: = 0.0001
const APPLY_EPS: = 1.0 / 2048.0
var full_rate: = false
var _sampled_pid: = -1
var _sampled_t: = -1.0
var _applied: = {"v": PackedFloat32Array(), "s": PackedFloat32Array()}
var _derived_level: = -1
var _start_ms: = 0
var profile_id: = -1
var time: = 0.5
var moon_phase: = 15
var elapsed_sec: = 0.0


var v: = PackedFloat32Array()
var s: = PackedFloat32Array()
var s2_half: = 0.5
var glow_radius_native: = 40000.0
var cloud_alpha: = 0.5
var star_opacity: = 0.0
var fog_color: = Vector3.ZERO
var water_tint: = Vector3.ZERO
var fog_start_u: = 285.0
var fog_end_u: = 375.0
var fog_base_u: = 375.0
var camera_far_u: = 525.0
var far_override: = -1.0
var stream_radius_u: = 423.0
var terrain_radius_u: = 525.0
var sun_pos: = Vector3(0, 1, 0)
var sun_visible: = true
var moon_pos: = Vector3(0, -1, 0)
var moon_visible: = false
var sun_dir: = Vector3(0, -1, 0)
var light_diffuse: = Vector3.ZERO
var light_ambient: = Vector3.ZERO
var emissive: = Vector3.ZERO
var terrain_factor: = Vector3.ONE
var terrain_lightmap: = Vector3.ZERO
var hemi: = Vector3.ZERO

func _init() -> void :
	var f08: = _fround(0.8)
	var fars: = [1500, 2500, 3500, 4500, 5500, 7500]
	for n in fars.size():
		var e: float = fars[n]
		var t: = minf(_fround(e * f08), INF if n >= 5 else 2500.0)
		levels.append({"far_native": e, "far_u": e * 0.15, "fog_base_u": t * 0.15})
	for k in ["v", "s"]:
		var a: = PackedFloat32Array()
		a.resize(30 if k == "v" else 6)
		_target[k] = a
		_smoothed[k] = a.duplicate()
		_applied[k] = a.duplicate()
	v.resize(30)
	s.resize(6)
	_start_ms = Time.get_ticks_msec()

static func _fround(x: float) -> float:
	var b: = PackedFloat32Array([x])
	return b[0]


func setup(p_zone_id: String, zone_dir: String, p_world_env: Environment, p_sun: DirectionalLight3D, 
		p_terrain_material: ShaderMaterial, p_camera: Camera3D, p_water_material: Material = null, 
		with_sky: = true) -> void :
	zone_id = p_zone_id
	world_env = p_world_env
	sun = p_sun
	terrain_material = p_terrain_material
	camera = p_camera
	water_material = p_water_material
	fallback_profile = ZONE_FALLBACK.get(zone_id, DEFAULT_FALLBACK)
	load_profiles()
	grid_ok = false
	if zone_dir != "":
		load_env_grid(zone_dir.path_join("env.bin"))
	if sun:
		sun.light_energy = calib
		sun.light_specular = 0.15
	if world_env:
		world_env.fog_enabled = true
		world_env.fog_mode = Environment.FOG_MODE_DEPTH
		world_env.fog_density = 1.0
		world_env.fog_depth_curve = 0.92
		world_env.fog_sky_affect = 0.0
		world_env.background_mode = Environment.BG_COLOR
		world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	if with_sky and sky == null:
		sky = preload("res://scripts/env/sky.gd").new()
		sky.name = "SroSky"
		add_child(sky)
	_snap = true
	current = self

func set_zone(p_zone_id: String, zone_dir: String) -> void :
	zone_id = p_zone_id
	fallback_profile = ZONE_FALLBACK.get(zone_id, DEFAULT_FALLBACK)
	grid_ok = false
	load_env_grid(zone_dir.path_join("env.bin"))


func on_env_clock(d: Dictionary) -> void :
	clock_server_time = float(d.get("serverTime", 0.0))
	clock_time = float(d.get("time", 0.5))
	clock_moon_phase = int(d.get("moonPhase", 15))
	clock_rate = float(d.get("rate", 0.0))
	_anchor_ticks_ms = Time.get_ticks_msec()

func set_fog(_on: bool) -> void :
	pass

func set_view_level(i: int) -> void :
	view_level = clampi(i, 0, levels.size() - 1)

func force_next() -> void :
	_snap = true



func clock_now() -> Dictionary:
	if clock_server_time == 0.0:
		return {"time": clock_time, "moon_phase": clock_moon_phase}
	var el_ms: = float(Time.get_ticks_msec() - _anchor_ticks_ms)
	var n: = clock_time + el_ms / 1000.0 * clock_rate
	var r: = floorf(n)
	return {"time": n - r, "moon_phase": posmod(clock_moon_phase + int(r), 30)}


static func load_profiles(path: = "res://data/env_profiles.json") -> void :
	if not _profiles_by_id.is_empty():
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(j) != TYPE_DICTIONARY:
		push_error("[env] cannot parse " + path)
		return
	for p in j.profiles:
		_profiles_by_id[int(p.id)] = _compile(p)
		profile_names[int(p.id)] = str(p.get("name", ""))

func load_env_grid(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_warning("[env] no env.bin at %s - fallback profile %d only" % [path, fallback_profile])
		return false
	var b: = FileAccess.get_file_as_bytes(path)
	if b.size() < 32 or b.decode_u32(0) != ENV_MAGIC or b.decode_u16(4) != 1:
		push_error("[env] bad env.bin " + path)
		return false
	grid_origin_x = b.decode_s32(8)
	grid_origin_z = b.decode_s32(12)
	grid_cell = b.decode_u32(16)
	grid_cols = b.decode_u32(20)
	grid_rows = b.decode_u32(24)
	var c: = grid_cols * grid_rows
	if b.size() != 32 + c * 7:
		push_error("[env] env.bin size %d != header + %d cells x 7" % [b.size(), c])
		return false
	grid_env_ids = _u16_array(b, 32, c)
	grid_water_level = b.slice(32 + c * 2, 32 + c * 6).to_float32_array()
	grid_water_type = b.slice(32 + c * 6, 32 + c * 7)
	grid_ok = true
	_snap = true
	return true

static func _u16_array(b: PackedByteArray, off: int, n: int) -> PackedInt32Array:
	var out: = PackedInt32Array()
	out.resize(n)
	for i in n:
		out[i] = b.decode_u16(off + i * 2)
	return out


func env_id_at(x: float, z: float) -> int:
	if not grid_ok:
		return NO_ENV
	var cx: = clampi(int(floor((x - grid_origin_x) / grid_cell)), 0, grid_cols - 1)
	var cz: = clampi(int(floor((z - grid_origin_z) / grid_cell)), 0, grid_rows - 1)
	return grid_env_ids[cz * grid_cols + cx]


static func _cr(a: float, b: float, c: float, d: float, t: float) -> float:
	if p301_linear:
		return b + (c - b) * t
	return 0.5 * (2.0 * b + ( - a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t
		+ ( - a + 3.0 * b - 3.0 * c + d) * t * t * t)



static func _compile(p: Dictionary) -> Array:
	var out: Array = []
	for r in 10:
		var a: = PackedFloat64Array()
		for k in p["v%d" % (r + 1)]:
			a.append_array(PackedFloat64Array([k[0], k[1], k[2], k[3]]))
		out.append(a)
	for r in 6:
		var a: = PackedFloat64Array()
		for k in p["s%d" % (r + 1)]:
			a.append_array(PackedFloat64Array([k[0], k[1]]))
		out.append(a)
	return out

static func _seg(k: PackedFloat64Array, stride: int, n: int, t: float) -> int:
	var ti: = stride - 1
	if t <= k[ti]:
		return -1
	if t >= k[(n - 1) * stride + ti]:
		return n - 1
	var r: = 0
	while r + 1 < n and k[(r + 1) * stride + ti] < t:
		r += 1
	return r


static func eval_scalar(k: PackedFloat64Array, t: float) -> float:
	var n: = k.size() >> 1
	if n == 1:
		return k[0]
	var r: = _seg(k, 2, n, t)
	if r < 0:
		return k[0]
	if r >= n - 1:
		return k[(n - 1) * 2]
	var i: = k[r * 2 + 1]
	var a: = k[r * 2 + 3]
	return _cr(k[maxi(r - 1, 0) * 2], k[r * 2], k[r * 2 + 2], k[mini(r + 2, n - 1) * 2], (t - i) / (a - i))


static func eval_vector_into(k: PackedFloat64Array, t: float, out: PackedFloat32Array, off: int) -> PackedFloat32Array:
	var n: = k.size() >> 2
	var a: = 0 if n == 1 else _seg(k, 4, n, t)
	if n == 1 or a < 0 or a >= n - 1:
		var e: = 0 if (n == 1 or a < 0) else (n - 1) * 4
		out[off] = k[e]
		out[off + 1] = k[e + 1]
		out[off + 2] = k[e + 2]
		return out
	var o: = k[a * 4 + 3]
	var u: = (t - o) / (k[a * 4 + 7] - o)
	var c: = maxi(a - 1, 0) * 4
	var l: = a * 4
	var h: = l + 4
	var d: = mini(a + 2, n - 1) * 4
	for j in 3:
		out[off + j] = _cr(k[c + j], k[l + j], k[h + j], k[d + j], u)
	return out


static func sample_profile(cp: Array, t: float, out: Dictionary) -> void :
	var ov: PackedFloat32Array = out.v
	var os: PackedFloat32Array = out.s
	for r in 10:
		ov = eval_vector_into(cp[r], t, ov, r * 3)
	for r in 6:
		os[r] = eval_scalar(cp[10 + r], t)
	out.v = ov
	out.s = os


static func smooth(u: Dictionary, target: Dictionary, dt: float, snap: bool) -> void :
	if snap:
		u.v = target.v.duplicate()
		u.s = target.s.duplicate()
		return
	var i: = minf(dt * SMOOTH_RATE, 1.0)
	var uv: PackedFloat32Array = u.v
	var us: PackedFloat32Array = u.s
	var tv: PackedFloat32Array = target.v
	var ts: PackedFloat32Array = target.s
	for n in 30:
		uv[n] += (tv[n] - uv[n]) * i
	for n in 6:
		us[n] += (ts[n] - us[n]) * i
	u.v = uv
	u.s = us


func derive(u: Dictionary, t: float, lvl: int) -> void :
	var uv: PackedFloat32Array = u.v
	for n in 30:
		v[n] = clampf(uv[n], 0.0, 1.0)
	s = u.s.duplicate()
	s2_half = (1.0 - clampf(s[1], -1.0, 1.0)) / 2.0
	glow_radius_native = (s[0] + 1.0) / 2.0 * GLOW_SCALE
	cloud_alpha = clampf((s[4] + 1.0) / 2.0, 0.0, 1.0)
	star_opacity = clampf(s[5], 0.0, 1.0)


	fog_color = _v3(p21w_fog_k) if not ab_fog_v10 else Vector3(sqrt(v[27]), sqrt(v[28]), sqrt(v[29]))
	water_tint = _v3(9)
	var i: Dictionary = levels[lvl] if lvl >= 0 and lvl < levels.size() else levels[2]
	var last: bool = i == levels[levels.size() - 1]
	fog_base_u = i.fog_base_u
	camera_far_u = i.far_u
	stream_radius_u = i.fog_base_u + 48.0
	terrain_radius_u = i.fog_base_u * TERRAIN_RADIUS_MUL
	fog_start_u = i.far_u * 8.0 if last else maxf(FOG_NEAR_CLEAR_U, s[2] * i.fog_base_u)
	fog_end_u = i.far_u * 8.0 + 1.0 if last else maxf(fog_start_u + FOG_MIN_SPAN_U, s[3] * i.fog_base_u)
	if not last and fog_end_u > i.far_u:

		fog_end_u = i.far_u
		fog_start_u = minf(fog_start_u, fog_end_u - FOG_MIN_SPAN_U)
	var a: = fposmod(t - 0.25, 1.0) * TAU
	sun_pos = Vector3(cos(a), sin(a), 0.0)
	sun_visible = t >= 0.25 and t <= 0.875
	var m: = fposmod(t - 0.75, 1.0)
	var r: = TAU * (0.25 + 1.2 * (m - 0.25))
	moon_pos = Vector3(cos(r), sin(r), 0.0)
	moon_visible = t < 0.5 or t > 0.75
	sun_dir = - sun_pos
	if p241_on:
		sun_dir = P241_SUN
		sun_pos = - P241_SUN
	light_diffuse = _v3(2) * 0.6
	light_ambient = _v3(3) * 0.6
	emissive = _v3(1)
	terrain_factor = _v3(5)
	terrain_lightmap = _v3(6)
	hemi = Vector3(minf(1.0, emissive.x + light_ambient.x), minf(1.0, emissive.y + light_ambient.y), 
		minf(1.0, emissive.z + light_ambient.z))
	if p21z_original:
		_p31_lvl0 = lvl == 0
		_p21z_apply()
	if lvl == 0:
		p32_level1()
	p298_fog()

func _v3(k: int) -> Vector3:
	return Vector3(v[k * 3], v[k * 3 + 1], v[k * 3 + 2])


func _focus_xz():
	if camera == null or not camera.is_inside_tree():
		return null
	var tn = camera.get("target")
	var p: Vector3 = tn.global_position if tn is Node3D else camera.global_position
	return Vector2(p.x, - p.z)


func _process(dt: float) -> void :
	var _t0: = Time.get_ticks_usec()
	_process_real(dt)
	Bench.padd("env", Time.get_ticks_usec() - _t0)

func _process_real(dt: float) -> void :
	update(dt)

func update(dt: float) -> void :
	if _profiles_by_id.is_empty():
		return
	elapsed_sec = float(Time.get_ticks_msec() - _start_ms) / 1000.0
	var c: = clock_now()
	var t: float = override_time if override_time >= 0.0 else (p296_t(p296_game_hour()) if p296_on else (DAY_T if day_only else c.time))
	p296_t_now = t
	var mp: int = override_moon_phase if override_moon_phase >= 0 else c.moon_phase
	var pid: = override_profile if override_profile >= 0 else fallback_profile
	if override_profile < 0 and grid_ok:
		var f = _focus_xz()
		if f != null:
			var id: = env_id_at(f.x, f.y)
			if id != NO_ENV and _profiles_by_id.has(id):
				pid = id
	var prof = _profiles_by_id.get(pid, _profiles_by_id.get(fallback_profile))
	if prof == null:
		return
	profile_id = pid
	moon_phase = mp







	var snap: = _snap or full_rate
	var resample: = snap or pid != _sampled_pid or absf(t - _sampled_t) >= SAMPLE_EPS\
	or view_level != _derived_level



	if resample and not snap and pid == _sampled_pid and view_level == _derived_level and override_time < 0.0\
	and (p296_on or not day_only) and Time.get_ticks_msec() - p21q_sample_ms < P21Q_LIVE_MS:
		resample = false
	if resample:
		p21q_sample_ms = Time.get_ticks_msec()
	if resample:
		sample_profile(prof, t, _target)
		if not p296_on and not p324_classic:
			p294_morning(prof, pid)
		p322_noon_hold(prof)
		if p299_floor_on:
			p296_floor(_target)
		_sampled_pid = pid
		_sampled_t = t
	smooth(_smoothed, _target, dt, _snap)
	_snap = false
	if resample or _max_diff(_smoothed, _applied) >= APPLY_EPS:
		_applied.v = _smoothed.v.duplicate()
		_applied.s = _smoothed.s.duplicate()
		derive(_smoothed, t, view_level)
		_derived_level = view_level
		time = t
		_apply()
		if sky:
			sky.update_env(self)
		env_updated.emit(self)
	elif sky:
		sky.tick(self)

static func _max_diff(a: Dictionary, b: Dictionary) -> float:
	var m: = 0.0
	var av: PackedFloat32Array = a.v
	var bv: PackedFloat32Array = b.v
	for n in 30:
		m = maxf(m, absf(av[n] - bv[n]))
	var as_: PackedFloat32Array = a.s
	var bs: PackedFloat32Array = b.s
	for n in 6:
		m = maxf(m, absf(as_[n] - bs[n]))
	return m

func _apply() -> void :
	var fc: = Color(fog_color.x, fog_color.y, fog_color.z)
	if world_env:





		world_env.fog_depth_begin = fog_start_u
		world_env.fog_depth_end = fog_end_u
		world_env.fog_light_color = fc
		world_env.background_color = fc




		world_env.ambient_light_color = Color(hemi.x, hemi.y, hemi.z).linear_to_srgb()
		world_env.ambient_light_energy = calib
		if p296_gamma:
			p296_apply_ambient()
	var far_want: = far_override if far_override > 0.0 else camera_far_u
	if camera and camera.far != far_want:
		camera.far = far_want
	if sun:

		var d: = Vector3(sun_dir.x, sun_dir.y, - sun_dir.z)
		var up: = Vector3.UP if absf(d.y) < 0.999 else Vector3.RIGHT
		sun.basis = Basis.looking_at(d, up)
		sun.light_color = Color(light_diffuse.x * p244_k, light_diffuse.y * p244_k, light_diffuse.z * p244_k).linear_to_srgb()
		sun.light_energy = calib
		if p296_gamma:
			p296_apply_sun()
	if terrain_material:
		terrain_material.set_shader_parameter("u_sun_dir", sun_dir)
		terrain_material.set_shader_parameter("u_terrain_factor", terrain_factor * p244_k)
		terrain_material.set_shader_parameter("u_terrain_lm_add", terrain_lightmap)
		p297_terrain()
		terrain_material.set_shader_parameter("u_fog_color", fog_color)
		terrain_material.set_shader_parameter("u_fog_range", Vector2(fog_start_u, fog_end_u))
	if water_material is ShaderMaterial:
		var wm: = water_material as ShaderMaterial
		wm.set_shader_parameter("u_tint", water_tint)
		wm.set_shader_parameter("u_fog_color", fog_color)
		wm.set_shader_parameter("u_fog_range", Vector2(fog_start_u, fog_end_u))

func snapshot() -> Dictionary:
	return {
		"profile": profile_id, "time": time, "moon_phase": moon_phase, "view_level": view_level, 
		"sun_dir": sun_dir, "sun_diffuse": light_diffuse, "ambient": light_ambient, "emissive": emissive, 
		"terrain_factor": terrain_factor, "hemi": hemi, "fog_color": fog_color, 
		"fog_start": fog_start_u, "fog_end": fog_end_u, "far": camera_far_u, 
		"stream_radius": stream_radius_u, "terrain_radius": terrain_radius_u, 
		"water_tint": water_tint, "cloud_alpha": cloud_alpha, "star_opacity": star_opacity, 
		"sun_visible": sun_visible, "moon_visible": moon_visible, "s2_half": s2_half, 
		"glow_radius": glow_radius_native, 
	}

func _notification(what: int) -> void :
	if what == NOTIFICATION_PREDELETE and current == self:
		current = null


const P21Q_LIVE_MS: = 2000
var p21q_sample_ms: = 0




static var p21w_fog_k: = 8














static var p21z_original: = true
static var p21z_flag1: = true
static var p21z_flag2: = false
static var p21z_light_k: = 0.6
const P21Z_U: = 2500.0 * 0.15

func _p21z_apply() -> void :
	fog_color = _v3(7)
	if _p31_lvl0:
		pass
	elif not p21z_flag1:
		fog_start_u = 10000.0 * 0.15
		fog_end_u = 10000.0 * 0.15
	elif not p21z_flag2:
		fog_start_u = s[2] * P21Z_U
		fog_end_u = s[3] * P21Z_U
	else:
		fog_start_u = -200.0 * 0.15
		fog_end_u = s[3] * P21Z_U / 10.0
	light_diffuse = _v3(2) * p21z_light_k
	light_ambient = _v3(3) * p21z_light_k
	hemi = Vector3(minf(1.0, emissive.x + light_ambient.x), minf(1.0, emissive.y + light_ambient.y), 
		minf(1.0, emissive.z + light_ambient.z))
	if p241_on and p241_ambient:


		hemi = Vector3(minf(1.0, _v3(3).x), minf(1.0, _v3(3).y), minf(1.0, _v3(3).z)) * 0.612







var _p31_lvl0: = false





static var p32_opt: = 2
const P32_SHORT_END: = 150.0

func p32_level1() -> void :
	if p32_opt >= 3:
		var k: = P32_SHORT_END / maxf(1.0, fog_end_u)
		fog_end_u = P32_SHORT_END
		fog_start_u = clampf(fog_start_u * k, FOG_NEAR_CLEAR_U, fog_end_u - FOG_MIN_SPAN_U)
	if p32_opt >= 1:
		camera_far_u = fog_end_u

func p32_cull_radius() -> float:
	return fog_end_u if view_level == 0 and p32_opt >= 2 else -1.0




static var p241_on: = true
const P241_SUN: = Vector3(-0.98058, -0.19612, 0.0)



static var p241_ambient: = true


static var p244_k: = 1.0







const P294_PROFILES: = [12, 10]
const P294_T: = 0.3

var p294_off: = false

func p294_morning(prof: Array, pid: int) -> void :
	if p294_off or not (pid in P294_PROFILES):
		return
	sample_profile(prof, P294_T, _target)

















static var p296_on: = true
const P296_DAY_REAL_S: = 1800.0
const P296_FLOOR_V6: = 0.4
const P296_FLOOR_V4: = 0.45
var p296_hour: = -1.0
var p296_t_now: = 0.5

func p296_game_hour() -> float:
	if p296_hour >= 0.0:
		return p296_hour
	var gs: = Net.server_now() / 1000.0 * (86400.0 / P296_DAY_REAL_S)
	return fposmod(gs, 86400.0) / 3600.0

static func p296_t(h: float) -> float:
	if h >= 4.0 and h < 20.0:
		return (6.0 + (h - 4.0) * 0.75) / 24.0
	var hh: = h + 24.0 if h < 4.0 else h
	return fposmod((18.0 + (hh - 20.0) * 1.5) / 24.0, 1.0)

func p296_is_night() -> bool:
	return p296_t_now < 0.25 or p296_t_now > 0.75

static func p296_floor(out: Dictionary) -> void :
	var v: PackedFloat32Array = out.v
	for pair in [[15, P296_FLOOR_V6], [9, P296_FLOOR_V4]]:
		var o: int = pair[0]
		var l: = 0.299 * v[o] + 0.587 * v[o + 1] + 0.114 * v[o + 2]
		if l < pair[1]:
			var k: float = pair[1] / maxf(l, 0.01)
			for j in 3:
				v[o + j] = minf(1.0, v[o + j] * k)
	out.v = v







static var p296_gamma: = true

func p296_amb_sun() -> Array:
	var v4: = _v3(3)
	var v3: = _v3(2)
	var a: = Vector3.ZERO
	var su: = Vector3.ZERO
	for j in 3:
		var ka: = P298_OBJ_AMB if p298_on else 0.36
		var kd: = P298_LIGHT_SCALE * P302_MAT_DIFFUSE if p298_on else 0.3528
		var ag: = 2.0 * minf(1.0, ka * v4[j])
		var fg: = 2.0 * minf(1.0, ka * v4[j] + kd * v3[j])
		a[j] = pow(ag, 2.2)
		su[j] = maxf(0.0, pow(fg, 2.2) - a[j])
	return [a, su]

func p296_apply_ambient() -> void :
	var a: Vector3 = p296_amb_sun()[0]
	var e: = maxf(maxf(a.x, a.y), maxf(a.z, 0.0001))
	world_env.ambient_light_color = Color(a.x / e, a.y / e, a.z / e).linear_to_srgb()
	world_env.ambient_light_energy = e * calib

func p296_apply_sun() -> void :
	var su: Vector3 = p296_amb_sun()[1]
	var e: = maxf(maxf(su.x, su.y), maxf(su.z, 0.0001))
	sun.light_color = Color(su.x / e, su.y / e, su.z / e).linear_to_srgb()
	sun.light_energy = e * calib
	if p298_on:
		sun.basis = Basis.looking_at(P298_OBJ_SUN_GODOT, Vector3.UP)






static var p297_on: = true
static var p297_k_amb: = 1.5
static var p297_k_diff: = 1.5

func p297_terrain() -> void :
	terrain_material.set_shader_parameter("u_pathb", p297_on)
	if not p297_on:
		return
	if p298_on:
		terrain_material.set_shader_parameter("u_pb_amb", _v3(5))
		terrain_material.set_shader_parameter("u_pb_diff", _v3(2) * P298_LIGHT_SCALE)
		return
	terrain_material.set_shader_parameter("u_pb_amb", _v3(3) * 0.6 * p297_k_amb)
	terrain_material.set_shader_parameter("u_pb_diff", _v3(2) * 0.6 * p297_k_diff)








static var p298_on: = true
const P298_LIGHT_SCALE: = 0.8
const P298_OBJ_AMB: = 0.6
const P298_OBJ_SUN_GODOT: = Vector3(-0.70711, -0.70711, 0.0)

func p298_fog() -> void :
	if p298_on and zone_id.ends_with("_province"):
		fog_start_u = maxf(fog_start_u, fog_end_u - FOG_MIN_SPAN_U)




static var p299_floor_on: = false



static var p301_linear: = true





const P302_MAT_DIFFUSE: = 0.588






static var p322_on: = true
const P322_T16: = 0.625

func p322_noon_hold(prof: Array) -> void :
	if not p322_on or not p296_on or override_time >= 0.0:
		return
	var h: = p296_game_hour()
	if h >= 10.0 and h < 16.0:
		sample_profile(prof, P322_T16, _target)
	elif h >= 7.0 and h < 10.0:
		var w: = smoothstep(7.0, 10.0, h)
		var hold: = {"v": PackedFloat32Array(_target.v), "s": PackedFloat32Array(_target.s)}
		sample_profile(prof, P322_T16, hold)
		var tv: PackedFloat32Array = _target.v
		var ts: PackedFloat32Array = _target.s
		for i in tv.size():
			tv[i] = lerpf(tv[i], hold.v[i], w)
		for i in ts.size():
			ts[i] = lerpf(ts[i], hold.s[i], w)
		_target.v = tv
		_target.s = ts




static var p324_classic: = false
