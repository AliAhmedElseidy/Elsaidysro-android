extends Node3D











const G0: = 5000.0
const H0: = 20000.0
const DOME_K: = 0.96
const V8_K: = 0.955
const SUN_DIST_K: = 0.93
const SUN_SIZE: = 666.666687
const MOON_SIZE: = 1000.0
const CLOUD_H: = 0.32
const CLOUD_K: = 0.9
const STAR_K: = 0.95
const STAR_COUNT: = 1100
const STAR_PER_BATCH: = 100
const STAR_BATCHES: = 10

var v8_enabled: = false

var _linear_out: = false
var _dome: MeshInstance3D
var _dome_mat: ShaderMaterial
var _v8: MeshInstance3D
var _v8_mat: ShaderMaterial
var _stars: MeshInstance3D
var _stars_mat: ShaderMaterial
var _star_level: = PackedByteArray()
var _star_alpha: = PackedFloat32Array()
var _sun: MeshInstance3D
var _sun_mat: ShaderMaterial
var _moon: MeshInstance3D
var _moon_mat: ShaderMaterial
var _moon_tex: Array = []
var _moon_shown: = -1
var _clouds: MeshInstance3D
var _clouds_mat: ShaderMaterial
var _far: = 0.0

var _built: = false

func _ready() -> void :
	_build()

func _build() -> void :
	if _built:
		return
	_built = true
	_linear_out = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	_build_dome()
	_build_stars()
	_build_sun_moon()
	_build_clouds()

static func _huge(mi: MeshInstance3D) -> void :
	mi.custom_aabb = AABB(Vector3(-10000000.0, -10000000.0, -10000000.0), Vector3(20000000.0, 20000000.0, 20000000.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.ignore_occlusion_culling = true

func _mat(path: String, prio: int) -> ShaderMaterial:
	var m: = ShaderMaterial.new()
	m.shader = load(path)
	m.render_priority = prio
	m.set_shader_parameter("u_linear_out", _linear_out)
	return m

func _build_dome() -> void :

	var sm: = SphereMesh.new()
	sm.radius = G0
	sm.height = G0 * 2.0
	sm.radial_segments = 68
	sm.rings = 34
	_dome_mat = _mat("res://scripts/env/sky_dome.gdshader", -128)
	_dome = MeshInstance3D.new()
	_dome.name = "skyDome"
	_dome.mesh = sm
	_dome.material_override = _dome_mat
	_huge(_dome)
	add_child(_dome)
	var sv: = SphereMesh.new()
	sv.radius = G0
	sv.height = G0 * 2.0
	sv.radial_segments = 36
	sv.rings = 18
	_v8_mat = _mat("res://scripts/env/sky_flat.gdshader", -121)
	_v8 = MeshInstance3D.new()
	_v8.name = "skyV8Layer"
	_v8.mesh = sv
	_v8.material_override = _v8_mat
	_v8.visible = false
	_huge(_v8)
	add_child(_v8)

func _build_stars() -> void :

	var st: = [1597463007]
	var rnd: = func() -> float:
		st[0] = (st[0] * 1664525 + 1013904223) & 4294967295
		return float(st[0]) / 4294967300.0
	var pts: = PackedVector3Array()
	var uvs: = PackedVector2Array()
	pts.resize(STAR_COUNT)
	uvs.resize(STAR_COUNT)
	for e in STAR_COUNT:
		var t: float = 0.05 + 0.95 * rnd.call()
		var a: = sqrt(maxf(0.0, 1.0 - t * t))
		var o: float = rnd.call() * PI * 2.0

		pts[e] = Vector3(cos(o) * a * G0, t * G0, - sin(o) * a * G0)
		uvs[e] = Vector2(mini(e / STAR_PER_BATCH, STAR_BATCHES), 0.0)
	var arr: = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	var mesh: = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arr)
	_stars_mat = _mat("res://scripts/env/sky_stars.gdshader", -126)
	_stars = MeshInstance3D.new()
	_stars.name = "skyStars"
	_stars.mesh = mesh
	_stars.material_override = _stars_mat
	_stars.visible = false
	_huge(_stars)
	add_child(_stars)
	_star_level.resize(STAR_BATCHES)
	for i in STAR_BATCHES:
		_star_level[i] = 128 + int(floor(rnd.call() * 128.0))
	_star_alpha.resize(STAR_BATCHES + 1)

func _billboard(nm: String, shader: String, prio: int) -> Array:
	var q: = QuadMesh.new()
	q.size = Vector2(1, 1)
	var m: = _mat(shader, prio)
	var mi: = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = q
	mi.material_override = m
	_huge(mi)
	add_child(mi)
	return [mi, m]

func _build_sun_moon() -> void :
	var s: = _billboard("skySun", "res://scripts/env/sky_sun.gdshader", -125)
	_sun = s[0]
	_sun_mat = s[1]
	_sun_mat.set_shader_parameter("tex", load("res://assets/sky/lens2.png"))
	var m: = _billboard("skyMoon", "res://scripts/env/sky_moon.gdshader", -124)
	_moon = m[0]
	_moon_mat = m[1]
	_moon_mat.set_shader_parameter("u_color", Vector3.ONE)
	for i in range(1, 31):
		_moon_tex.append(load("res://assets/sky/moon%02d.png" % i))
	_moon.visible = false

func _build_clouds() -> void :

	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg: = 48
	for i in seg:
		var a0: = TAU * i / seg
		var a1: = TAU * (i + 1) / seg

		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(a0) * G0, 0.0, - sin(a0) * G0))
		st.add_vertex(Vector3(cos(a1) * G0, 0.0, - sin(a1) * G0))
	_clouds_mat = _mat("res://scripts/env/sky_clouds.gdshader", -123)
	_clouds_mat.set_shader_parameter("cloud_tex", load("res://assets/sky/cloud1.png"))
	_clouds = MeshInstance3D.new()
	_clouds.name = "skyClouds"
	_clouds.mesh = st.commit()
	_clouds.material_override = _clouds_mat
	_huge(_clouds)
	add_child(_clouds)


func update_env(e) -> void :
	_build()
	var far: float = e.camera_far_u
	var v: PackedFloat32Array = e.v
	if far != _far:
		_far = far
		_dome_mat.set_shader_parameter("u_scale", DOME_K * far / G0)
		_v8_mat.set_shader_parameter("u_scale", V8_K * far / G0)
		_stars_mat.set_shader_parameter("u_scale", STAR_K * far / G0)
		_clouds_mat.set_shader_parameter("u_scale", CLOUD_K * far / G0)
		_clouds_mat.set_shader_parameter("u_height", CLOUD_H * CLOUD_K * far)
		var l: = SUN_DIST_K * far
		_sun_mat.set_shader_parameter("u_size", SUN_SIZE / H0 * 2.0 * l)
		_moon_mat.set_shader_parameter("u_size", MOON_SIZE / H0 * 2.0 * l)

	_dome_mat.set_shader_parameter("u_v9", Vector3(v[24], v[25], v[26]))
	_dome_mat.set_shader_parameter("u_v2", Vector3(v[3], v[4], v[5]))
	_dome_mat.set_shader_parameter("u_v5", Vector3(v[12], v[13], v[14]))
	_dome_mat.set_shader_parameter("u_s2_half", e.s2_half)
	_dome_mat.set_shader_parameter("u_glow_radius", e.glow_radius_native)
	_dome_mat.set_shader_parameter("u_sun_pos_native", e.sun_pos * H0)
	_dome_mat.set_shader_parameter("u_fog_color", e.fog_color)
	_v8.visible = v8_enabled
	if v8_enabled:
		_v8_mat.set_shader_parameter("u_color", Vector4(v[21], v[22], v[23], 0.5))

	var l: = SUN_DIST_K * far
	_sun.visible = e.sun_visible
	if e.sun_visible:
		var sp: Vector3 = e.sun_pos
		_sun_mat.set_shader_parameter("u_center", Vector3(sp.x, sp.y, - sp.z) * l)
		_sun_mat.set_shader_parameter("u_color", Vector3(v[0], v[1], v[2]))
	var mo: Vector3 = e.moon_pos
	_moon_mat.set_shader_parameter("u_center", Vector3(mo.x, mo.y, - mo.z) * l)

	_clouds_mat.set_shader_parameter("u_tint", Vector3(v[12], v[13], v[14]))
	_clouds_mat.set_shader_parameter("u_alpha", e.cloud_alpha)
	tick(e)



func tick(e) -> void :
	_build()
	_p21x_sun_fade(e)
	_clouds_mat.set_shader_parameter("u_phase", fmod(e.elapsed_sec, 500.0) / 500.0)
	var so: float = e.star_opacity
	var show_stars: = so > 0.001
	_stars.visible = show_stars
	if show_stars:


		var now: = Time.get_ticks_msec()
		if now - p21q_star_ms >= 100 or so != p21q_star_so:
			var reroll: = now - p21q_star_ms >= 100
			if reroll:
				p21q_star_ms = now
			p21q_star_so = so
			for t in STAR_BATCHES:
				if reroll and randf() < 0.469:
					_star_level[t] = 128 + randi() % 128
				_star_alpha[t] = _star_level[t] / 255.0 * so
			_star_alpha[STAR_BATCHES] = so
			_stars_mat.set_shader_parameter("u_batch_alpha", _star_alpha)
	var mp: int = e.moon_phase
	var show_moon: bool = e.moon_visible and mp != 29
	_moon.visible = show_moon
	if show_moon and _moon_shown != mp:
		_moon_shown = mp
		_moon_mat.set_shader_parameter("tex", _moon_tex[clampi(mp, 0, 29)])


var p21q_star_ms: = 0
var p21q_star_so: = -1.0


var _p21x_fade: = -1.0

func _p21x_sun_fade(e) -> void :
	if _sun == null or not _sun.visible:
		return
	var f: float = load("res://scripts/env/sun_occl.gd").factor(self, get_viewport().get_camera_3d() if get_viewport() else null, e.sun_pos)
	if absf(f - _p21x_fade) > 0.005:
		_p21x_fade = f
		_sun_mat.set_shader_parameter("u_fade", f)
