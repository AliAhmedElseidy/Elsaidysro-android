extends RefCounted

















const SHADER_HEAD: = "shader_type spatial;\nrender_mode unshaded, %s, depth_draw_opaque;\n"
const SHADER_BODY: = "\nuniform sampler2D albedo_tex : filter_linear_mipmap_anisotropic, repeat_enable;\nuniform vec4 albedo_color = vec4(1.0);\nuniform vec4 uv1_so = vec4(1.0, 1.0, 0.0, 0.0);\nuniform sampler2D opt_tex : filter_linear_mipmap, repeat_enable;\nuniform vec2 pow_uv = vec2(0.0);\nuniform vec3 pow_factor = vec3(0.0);\nuniform float pow_mul = 1.0;\n\nvec3 gamma_to_linear(vec3 c) {\n\treturn mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));\n}\n\nvoid fragment() {\n\tvec4 a = texture(albedo_tex, UV * uv1_so.xy + uv1_so.zw) * albedo_color;   // gamma values (no source_color)\n\tvec3 glow = clamp(texture(opt_tex, UV + pow_uv).rgb * pow_factor * pow_mul, 0.0, 1.0);\n\tALBEDO = gamma_to_linear(clamp(clamp(a.rgb, 0.0, 1.0) + glow, 0.0, 1.0));\n#ifdef ALPHA_TEST\n\tALPHA = a.a;\n\tALPHA_SCISSOR_THRESHOLD = 1.0 / 255.0;\n#endif\n}\n"























static var _shaders: = {}
static var _textures: = {}

var tier: = -1
var layer: Dictionary
var mats: Array = []
var _restore: Array = []
var carry_ms: = 0.0
var elapsed_ms: = 0
var direction: = 1
var uv: = Vector2.ZERO

static func d0(v: float) -> float:
	return float(int(v * 255.0) & 255) / 255.0


static func start(meshes: Array, glow_rows: Array, plus: int):
	var best: Dictionary = {}
	for r in glow_rows:
		if r is Dictionary and int(r.plus) <= plus and (best.is_empty() or int(r.plus) > int(best.plus)):
			best = r
	if best.is_empty() or meshes.is_empty():
		return null
	best = p_custom_row(best, plus)
	var tex: = _texture(str(best.texture))
	if tex == null:
		return null
	var g = load("res://scripts/item_glow.gd").new()
	g.layer = best
	g.tier = int(best.plus)
	var mul: = 2.0 if int(best.get("param4", 0)) == 5 else 1.0
	var alpha_test: = int(best.get("flag", 0)) != 0
	var ca: Array = best.colorA
	var f0: = Vector3(d0(float(ca[0])), d0(float(ca[1])), d0(float(ca[2])))
	for mi in meshes:
		var m: = mi as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var src: = m.get_active_material(s) as BaseMaterial3D
			if src == null:
				push_warning("[equipPowSheen] %s: non-PBR material - skipped" % m.name)
				continue

			var has_alpha: = src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			var sm: = ShaderMaterial.new()
			sm.shader = p_shader(src.cull_mode, alpha_test and has_alpha, bool(best.get("strong", false)))
			sm.set_shader_parameter("albedo_tex", src.albedo_texture)
			sm.set_shader_parameter("albedo_color", src.albedo_color)
			sm.set_shader_parameter("uv1_so", Vector4(src.uv1_scale.x, src.uv1_scale.y, src.uv1_offset.x, src.uv1_offset.y))
			sm.set_shader_parameter("opt_tex", tex)
			sm.set_shader_parameter("pow_mul", mul)
			sm.set_shader_parameter("pow_factor", f0)
			sm.set_shader_parameter("pow_uv", Vector2.ZERO)
			g._restore.append([m, s, m.get_surface_override_material(s)])
			m.set_surface_override_material(s, sm)
			g.mats.append(sm)
	if g.mats.is_empty():
		return null
	if bool(best.get("strong", false)):
		g.p_halo_on(meshes)
	return g

static func _texture(p: String) -> Texture2D:
	var rp: = "res://assets/" + p
	if not _textures.has(rp):
		_textures[rp] = load(rp) if ResourceLoader.exists(rp) else null
	return _textures[rp]

static func _shader(cull: int, alpha_test: bool) -> Shader:
	var key: = "%d|%s" % [cull, alpha_test]
	if _shaders.has(key):
		return _shaders[key]
	var cm: = "cull_back"
	if cull == BaseMaterial3D.CULL_FRONT:
		cm = "cull_front"
	elif cull == BaseMaterial3D.CULL_DISABLED:
		cm = "cull_disabled"
	var sh: = Shader.new()
	sh.code = (SHADER_HEAD % cm) + ("#define ALPHA_TEST\n" if alpha_test else "") + SHADER_BODY
	_shaders[key] = sh
	return sh


func step(dt_ms: float) -> void :
	carry_ms += dt_ms
	var n: = int(floor(carry_ms))
	carry_ms -= n
	elapsed_ms += n
	if bool(layer.get("strong", false)):
		p_strong_step(n)
	var r: = int(layer.periodMs)
	var ca: Array = layer.colorA
	var cb: Array = layer.colorB
	var f_changed: = false
	var f: = Vector3.ZERO
	if r != 0:
		var t: float
		if elapsed_ms < r:
			t = float(elapsed_ms) / r
			if direction < 0:
				t = 1.0 - t
		else:
			t = 1.0 if direction > 0 else 0.0
			elapsed_ms = 0
			direction = -1 if direction > 0 else 1
		f = Vector3(d0(ca[0] + t * (cb[0] - ca[0])), d0(ca[1] + t * (cb[1] - ca[1])), d0(ca[2] + t * (cb[2] - ca[2])))
		f_changed = true
	var sp: Array = layer.uvSpeed

	uv.x = fposmod(uv.x + n * float(sp[0]) / 20.0, 1.0)
	uv.y = fposmod(uv.y + n * float(sp[1]) / 20.0, 1.0)
	for sm in mats:
		if f_changed:
			sm.set_shader_parameter("pow_factor", f)
		sm.set_shader_parameter("pow_uv", uv)

func factor() -> Vector3:
	return mats[0].get_shader_parameter("pow_factor") if not mats.is_empty() else Vector3.ZERO


func stop() -> void :
	p_halo_off()
	for r in _restore:
		var m: MeshInstance3D = r[0]
		if is_instance_valid(m):
			m.set_surface_override_material(r[1], r[2])
	_restore.clear()
	mats.clear()






const P11_A: = [0.7, 0.1, 1.0]
const P11_B: = [1.0, 0.22, 0.72]
const P11_PERIOD_MS: = 1000
const P_HUE_MS: = 2000.0
const P_RAINBOW_BODY: = "\nuniform sampler2D albedo_tex : filter_linear_mipmap_anisotropic, repeat_enable;\nuniform vec4 albedo_color = vec4(1.0);\nuniform vec4 uv1_so = vec4(1.0, 1.0, 0.0, 0.0);\nuniform sampler2D opt_tex : filter_linear_mipmap, repeat_enable;\nuniform vec2 pow_uv = vec2(0.0);\nuniform vec3 pow_factor = vec3(0.0);\nuniform float pow_mul = 1.0;\nuniform float pow_hue = 0.0;\n\nvec3 gamma_to_linear(vec3 c) {\n\treturn mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));\n}\n\nvec3 hue_rgb(float h) {\n\treturn clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);\n}\n\nvoid fragment() {\n\tvec4 a = texture(albedo_tex, UV * uv1_so.xy + uv1_so.zw) * albedo_color;\n\tvec3 t = texture(opt_tex, UV + pow_uv).rgb;\n\tfloat l = max(t.r, max(t.g, t.b));\n\tvec3 glow = clamp((0.45 + 0.55 * l) * pow_factor * pow_mul, 0.0, 1.0);   // one colour over the whole weapon, strong\n\tALBEDO = gamma_to_linear(clamp(clamp(a.rgb, 0.0, 1.0) + glow, 0.0, 1.0));\n#ifdef ALPHA_TEST\n\tALPHA = a.a;\n\tALPHA_SCISSOR_THRESHOLD = 1.0 / 255.0;\n#endif\n}\n"





























var p_hue: = 0.0

static func p_custom_row(best: Dictionary, plus: int) -> Dictionary:
	if plus < 11 or int(best.get("plus", 0)) < 10:
		return best
	var r: = best.duplicate(true)
	r["plus"] = mini(plus, 12)
	r["strong"] = true
	r["param4"] = 5
	if plus >= 12:
		r["rainbow"] = true
		r["periodMs"] = 0
		r["colorA"] = [1.0, 0.0, 0.0]
		r["colorB"] = [1.0, 0.0, 0.0]
	else:
		r["colorA"] = P11_A.duplicate()
		r["colorB"] = P11_B.duplicate()
		r["periodMs"] = P11_PERIOD_MS
	return r

static func p_shader(cull: int, alpha_test: bool, rainbow: bool) -> Shader:
	if not rainbow:
		return _shader(cull, alpha_test)
	var key: = "%d|%s|rainbow" % [cull, alpha_test]
	if _shaders.has(key):
		return _shaders[key]
	var cm: = "cull_back"
	if cull == BaseMaterial3D.CULL_FRONT:
		cm = "cull_front"
	elif cull == BaseMaterial3D.CULL_DISABLED:
		cm = "cull_disabled"
	var sh: = Shader.new()
	sh.code = (SHADER_HEAD % cm) + ("#define ALPHA_TEST\n" if alpha_test else "") + P_RAINBOW_BODY
	_shaders[key] = sh
	return sh

func p_hue_rgb(h: float) -> Vector3:
	return Vector3(clampf(absf(fposmod(h, 1.0) * 6.0 - 3.0) - 1.0, 0.0, 1.0), clampf(2.0 - absf(fposmod(h, 1.0) * 6.0 - 2.0), 0.0, 1.0), 
		clampf(2.0 - absf(fposmod(h, 1.0) * 6.0 - 4.0), 0.0, 1.0))


func p_strong_step(n: int) -> void :
	var f: = Vector3.ZERO
	if bool(layer.get("rainbow", false)):
		p_hue = fposmod(p_hue + float(n) / P_HUE_MS, 1.0)
		f = p_hue_rgb(p_hue)
		for sm in mats:
			sm.set_shader_parameter("pow_factor", f)
	else:
		f = factor()
	if p_halo_mat != null:
		p_halo_mat.set_shader_parameter("halo_col", Vector3(pow(f.x, 2.2), pow(f.y, 2.2), pow(f.z, 2.2)))





const P_HALO_U: = 0.022
const P_HALO_K: = 1.35
const P_HALO_CODE: = "\nshader_type spatial;\nrender_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;\nuniform vec3 halo_col = vec3(1.0);\nuniform float halo_k = 1.0;\nuniform float inflate_u = 0.02;\nvoid vertex() {\n\tfloat sc = max(length(MODEL_MATRIX[0].xyz), 0.0001);\n\tVERTEX += NORMAL * (inflate_u / sc);\n}\nvoid fragment() {\n\tfloat f = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);\n\tALBEDO = halo_col * halo_k;\n\tALPHA = clamp(0.16 + 1.25 * f * f, 0.0, 1.0);\n}\n"















static var _p_halo_shader: Shader = null
var p_halo_mat: ShaderMaterial = null
var _p_halo_restore: Array = []

func p_halo_on(meshes: Array) -> void :
	if _p_halo_shader == null:
		_p_halo_shader = Shader.new()
		_p_halo_shader.code = P_HALO_CODE
	p_halo_mat = ShaderMaterial.new()
	p_halo_mat.shader = _p_halo_shader
	p_halo_mat.set_shader_parameter("halo_k", P_HALO_K)
	p_halo_mat.set_shader_parameter("inflate_u", P_HALO_U)
	var ca: Array = layer.colorA
	p_halo_mat.set_shader_parameter("halo_col", Vector3(pow(float(ca[0]), 2.2), pow(float(ca[1]), 2.2), pow(float(ca[2]), 2.2)))
	for mi in meshes:
		var m: = mi as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		_p_halo_restore.append([m, m.material_overlay])
		m.material_overlay = p_halo_mat

func p_halo_off() -> void :
	for r in _p_halo_restore:
		if is_instance_valid(r[0]):
			(r[0] as GeometryInstance3D).material_overlay = r[1]
	_p_halo_restore.clear()
	p_halo_mat = null
