class_name FxMat
extends RefCounted













enum View{PLAIN, BILLBOARD, YBILLBOARD, RIBBON}

static var _shaders: = {}
static var _materials: = {}
static var _textures: = {}
static var _meshes: = {}
static var _white: Texture2D
static var _plate: ArrayMesh
static var srgb_out: = true





static var gamma_add: = true
static var vbill_camera: = false
static var rules_new: = true


static func set_rules(new_rules: bool) -> void :
	rules_new = new_rules
	gamma_add = new_rules
	set_vbill_camera( not new_rules)
	_shaders.clear()
	_materials.clear()
	FxRand.reset_table()

static func set_vbill_camera(on: bool) -> void :
	vbill_camera = on
	if _globals_ok:
		RenderingServer.global_shader_parameter_set(&"fx_vbill_cam", 1.0 if on else 0.0)

const TEX_DIR: = "res://assets/fx/textures/"
const MESH_DIR: = "res://assets/fx/meshes/"

static func _arg(a) -> int:

	var s: = str(a)
	if s == "TEXTURE" or s == "2":
		return 0
	if s == "DIFFUSE" or s == "CURRENT" or s == "0" or s == "1":
		return 1
	return -1

static func stage(op) -> Vector4i:

	var o: Dictionary = op if op is Dictionary else {}
	var a1: = _arg(o.get("arg1"))
	var a2: = _arg(o.get("arg2"))
	if a1 < 0:
		a1 = 0
	if a2 < 0:
		a2 = 1
	match str(o.get("op", "")):
		"SELECTARG1":
			return Vector4i(1, 1, a1, a2)
		"SELECTARG2":
			return Vector4i(2, 1, a1, a2)
		"ADDSIGNED":
			return Vector4i(3, 1, a1, a2)
		"ADDSIGNED2X":
			return Vector4i(3, 2, a1, a2)
		"MODULATE2X":
			return Vector4i(0, 2, a1, a2)
		"MODULATE4X":
			return Vector4i(0, 4, a1, a2)
	return Vector4i(0, 1, a1, a2)

static func blend_of(res: Dictionary) -> String:
	var d: = "%s->%s" % [res.get("src_blend", ""), res.get("dst_blend", "")]
	match d:
		"SRCALPHA->ONE":
			return "add"
		"ONE->ONE":
			return "oneone"
		"SRCALPHA->INVSRCALPHA", "BOTHSRCALPHA->ONE", "SRCCOLOR->INVSRCALPHA", "INVSRCCOLOR->SRCCOLOR":
			return "mix"
		"ZERO->INVSRCALPHA":
			return "darken"
		"DESTCOLOR->ZERO":
			return "mul"
	return "add"

static func cull_of(backface: int, view: int) -> String:


	if backface == 1 or view != View.PLAIN:
		return "cull_disabled"
	if not rules_new:
		return ("cull_back" if backface == 2 else "cull_front") if p270_cull_flip else ("cull_front" if backface == 2 else "cull_back")
	return "cull_front" if p270_cull_flip else "cull_back"

static func _shader(blend: String, cull: String, view: int, clamp_uv: bool) -> Shader:
	var key: = "%s|%s|%d|%s" % [blend, cull, view, clamp_uv]
	if _shaders.has(key):
		return _shaders[key]
	var bm: String = {"add": "blend_add", "oneone": "blend_add", "mix": "blend_mix", "darken": "blend_premul_alpha", "mul": "blend_mul"}[blend]
	var code: = "shader_type spatial;\n"
	code += "render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, %s, %s%s;\n" % [
		bm, cull, ", skip_vertex_transform" if (view == View.BILLBOARD or view == View.YBILLBOARD) else ""]
	code += "#define VIEW_KIND %d\n#define DARKEN %d\n#define ONEONE %d\n#define SRGB_OUT %d\n#define GAMMA_ADD %d\n" % [
		view, 1 if blend == "darken" else 0, 1 if blend == "oneone" else 0, 1 if srgb_out else 0, _gadd(blend)]
	code += "#define GAMMA_MIX %d\n#define FX_FREEZE %d\n" % [1 if gamma_exact and srgb_out and blend == "mix" else 0, 1 if freeze else 0]
	code += "uniform sampler2D tex : %s, %s;\n" % ["filter_linear" if p268_nomip else "filter_linear_mipmap", "repeat_disable" if clamp_uv else "repeat_enable"]
	code += "\nuniform ivec4 cop = ivec4(0, 1, 0, 1);   // kind, scale, arg1, arg2  (colour stage)\nuniform ivec4 aop = ivec4(0, 1, 0, 1);   // kind, scale, arg1, arg2  (alpha stage)\nuniform vec4 base_tint = vec4(1.0);      // ribbons: colorMul\nvarying vec4 v_tint;\nvarying vec4 v_uvtr;\n\nvoid vertex() {\n\tv_tint = COLOR;\n#if VIEW_KIND == 3\n\tv_uvtr = vec4(0.0, 0.0, 1.0, 1.0);\n\tv_tint *= base_tint;\n#else\n\tv_uvtr = INSTANCE_CUSTOM;\n#endif\n#if VIEW_KIND == 1 || VIEW_KIND == 2\n\t// Babylon billboard with BillboardUseParentOrientation: world position from the full parent\n\t// chain, then the particle's own 3x3 (scale x rotation x shape spin, carried in the instance\n\t// basis) laid into the camera frame.\n\tvec3 origin = MODEL_MATRIX[3].xyz;\n\tvec3 local = mat3(MODEL_MATRIX) * VERTEX;\n#if VIEW_KIND == 1\n\tmat3 cam = mat3(INV_VIEW_MATRIX);\n#else\n\tvec3 back = INV_VIEW_MATRIX[2].xyz;\n\tvec2 h = normalize(vec2(back.x, back.z) + vec2(0.0, 1e-6));\n\tmat3 cam = mat3(vec3(h.y, 0.0, -h.x), vec3(0.0, 1.0, 0.0), vec3(h.x, 0.0, h.y));\n#endif\n\tVERTEX = (VIEW_MATRIX * vec4(origin + cam * local, 1.0)).xyz;\n#endif\n}\n\n"
































	code += _frag()
	var sh: = Shader.new()
	sh.code = code
	_shaders[key] = sh
	return sh


static func _gadd(blend: String) -> int:
	if gamma_exact and srgb_out and (blend == "add" or blend == "oneone"):
		return 2
	return 1 if gamma_add and srgb_out and (blend == "add" or blend == "oneone") else 0

static func _frag() -> String:
	return "vec3 pick3(int a, vec3 t, vec3 d) { return a == 1 ? d : t; }\nfloat pick1(int a, float t, float d) { return a == 1 ? d : t; }\n// p0010 (FX_RENDER_RULES A): .bms effect meshes sample their UVs as stored; plates keep the invertY flip\nuniform bool mesh_uv = false;\n#if GAMMA_ADD || GAMMA_MIX\n#define FX_GBG 0.35\nvec3 to_lin(vec3 c) { return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045))); }\n#endif\n#if GAMMA_ADD == 2 || GAMMA_MIX\n// fx2 exact rule E: the original (D3D9) blends in gamma - read what is behind (opaque scene, linear) and blend in gamma\nuniform sampler2D fx_screen : hint_screen_texture, filter_nearest;\nvec3 to_gam(vec3 l) { l = clamp(l, vec3(0.0), vec3(1.0)); return mix(1.055 * pow(l, vec3(1.0 / 2.4)) - vec3(0.055), l * 12.92, lessThan(l, vec3(0.0031308))); }\n#endif\n\nvoid fragment() {\n\tvec2 b = UV;\n\tif (!mesh_uv) {\n\t\tb.y = 1.0 - b.y;                  // plates: our quad has UV (0,0) at its BOTTOM-left; the original's texture top-left = quad top-left\n\t}\n\tvec2 uv = b * v_uvtr.zw + v_uvtr.xy;  // p89: the flip before the TextureSlide cell (was after: multi-row sheets played bottom row first)\n\tvec4 t = texture(tex, uv);\n\tvec4 d = v_tint;\n\tvec3 c1 = pick3(cop.z, t.rgb, d.rgb);\n\tvec3 c2 = pick3(cop.w, t.rgb, d.rgb);\n\tvec3 c;\n\tif (cop.x == 1) c = c1;\n\telse if (cop.x == 2) c = c2;\n\telse if (cop.x == 3) c = clamp((c1 + c2 - 0.5) * float(cop.y), 0.0, 1.0);\n\telse c = clamp(c1 * c2 * float(cop.y), 0.0, 1.0);\n\tfloat a1 = pick1(aop.z, t.a, d.a);\n\tfloat a2 = pick1(aop.w, t.a, d.a);\n\tfloat a;\n\tif (aop.x == 1) a = a1;\n\telse if (aop.x == 2) a = a2;\n\telse if (aop.x == 3) a = clamp((a1 + a2 - 0.5) * float(aop.y), 0.0, 1.0);\n\telse a = clamp(a1 * a2 * float(aop.y), 0.0, 1.0);\n#if DARKEN\n\tc = vec3(0.0);\n#endif\n#if ONEONE\n\ta = 1.0;                              // (ONE, ONE): blend_add with alpha forced to 1\n#endif\n#if GAMMA_ADD\n\t// src_gamma * alpha taken in gamma (as D3D9 does), then added IN GAMMA over an assumed mid-grey ground and\n\t// linearised as the difference. p0011: the p0010 form lin(c * a) was exact only over black (the Effect\n\t// Viewer) and crushed faint glows ~4x on real ground (0.3 -> 0.07): the Sun / Moon / Star seal glow on worn\n\t// weapons vanished. Over d0 = FX_GBG: 0.3 -> 0.27, a soft edge 0.1 -> 0.07, a full core 1.0 -> 0.9.\n#if GAMMA_ADD == 2\n\tvec3 dl = textureLod(fx_screen, SCREEN_UV, 0.0).rgb;\n\tALBEDO = max(to_lin(clamp(c * a + to_gam(dl), vec3(0.0), vec3(1.0))) - clamp(dl, vec3(0.0), vec3(1.0)), vec3(0.0));\n#else\n\tvec3 bg = to_lin(vec3(FX_GBG));\n\tALBEDO = to_lin(clamp(c * a + vec3(FX_GBG), vec3(0.0), vec3(1.0))) - bg;\n#endif\n\tALPHA = 1.0;\n#elif GAMMA_MIX\n\t// mix in gamma: out = lin(a c + (1 - a) d_g); kept as a normal alpha blend (stacking preserved) whose colour gives\n\t// that result over the opaque background\n\tvec3 dl2 = clamp(textureLod(fx_screen, SCREEN_UV, 0.0).rgb, vec3(0.0), vec3(1.0));\n\tALBEDO = max((to_lin(clamp(c * a + to_gam(dl2) * (1.0 - a), vec3(0.0), vec3(1.0))) - dl2 * (1.0 - a)) / max(a, 1e-3), vec3(0.0));\n\tALPHA = a;\n#else\n#if SRGB_OUT\n\tc = mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));\n#endif\n\tALBEDO = c;\n\tALPHA = a;\n#endif\n}\n"












































































const TABLE_W: = 1024
const TEXELS_PER_AGE: = 7
static var _table_img: Image
static var _table_tex: ImageTexture
static var _table_used: = 0
static var _table_dirty: = false
static var _globals_ok: = false
const TABLE_H0: = 128

static func ensure_globals() -> void :
	if _globals_ok:
		return
	_globals_ok = true

	RenderingServer.global_shader_parameter_add(&"fx_clock", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	RenderingServer.global_shader_parameter_add(&"fx_vbill_cam", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0 if vbill_camera else 0.0)
	_table_img = Image.create(TABLE_W, TABLE_H0, false, Image.FORMAT_RGBAF)
	_table_tex = ImageTexture.create_from_image(_table_img)
	RenderingServer.global_shader_parameter_add(&"fx_table", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, _table_tex)

static func set_clock(ticks: float) -> void :
	if _globals_ok:
		RenderingServer.global_shader_parameter_set(&"fx_clock", ticks)


static func table_base(T: FxGraph.LeafTables, is_plate: bool, use_mrot: bool) -> int:
	var key: = 1 if is_plate else (2 if use_mrot else 3)
	if T.gpu_base.has(key):
		return T.gpu_base[key]
	ensure_globals()
	var stride: = TEXELS_PER_AGE if key == 2 else 4
	var n: = T.life * stride
	var base: = _table_used
	var need: = base + n
	var h: = _table_img.get_height()
	if need > TABLE_W * h:
		while need > TABLE_W * h:
			h *= 2
		var img: = Image.create(TABLE_W, h, false, Image.FORMAT_RGBAF)
		img.blit_rect(_table_img, Rect2i(0, 0, TABLE_W, _table_img.get_height()), Vector2i.ZERO)
		_table_img = img
		_table_tex = ImageTexture.create_from_image(_table_img)
		RenderingServer.global_shader_parameter_set(&"fx_table", _table_tex)
	var spin: PackedVector4Array = T.spin if is_plate else PackedVector4Array()
	var mrot: Array = T.mesh_rot if ( not is_plate and use_mrot) else []
	for d in T.life:
		var i: = base + d * stride
		var tint: Color = T.tint[d] if T.has_diffuse else Color(1, 1, 1, 1)
		_px(i, tint)
		var sc: Vector3 = T.scale[d] if T.has_scale else Vector3.ONE
		_px(i + 1, Color(sc.x, sc.y, sc.z, 0))
		var sp: = Vector4(1, 0, 0, 1)
		if not spin.is_empty():
			sp = spin[mini(d, spin.size() - 1)]
		_px(i + 2, Color(sp.x, sp.y, sp.z, sp.w))
		var sl: = Vector4(0, 0, 1, 1)
		if not T.slide.is_empty():
			sl = T.slide[mini(d, T.slide.size() - 1)]
		_px(i + 3, Color(sl.x, sl.y, sl.z, sl.w))
		if stride == 7:
			var b: = Basis(mrot[mini(d, mrot.size() - 1)] as Quaternion)
			_px(i + 4, Color(b.x.x, b.x.y, b.x.z, 0))
			_px(i + 5, Color(b.y.x, b.y.y, b.y.z, 0))
			_px(i + 6, Color(b.z.x, b.z.y, b.z.z, 0))
	_table_used = need
	_table_dirty = true
	T.gpu_base[key] = base
	return base



static func flush_tables() -> void :
	if _table_dirty:
		_table_dirty = false
		_table_tex.update(_table_img)

static func _px(i: int, c: Color) -> void :
	_table_img.set_pixel(i % TABLE_W, i / TABLE_W, c)

static func table_texels() -> int:
	return _table_used

static func _shader_gpu(blend: String, cull: String, view: int, clamp_uv: bool) -> Shader:
	var key: = "gpu|%s|%s|%d|%s" % [blend, cull, view, clamp_uv]
	if _shaders.has(key):
		return _shaders[key]
	ensure_globals()
	var bm: String = {"add": "blend_add", "oneone": "blend_add", "mix": "blend_mix", "darken": "blend_premul_alpha", "mul": "blend_mul"}[blend]
	var code: = "shader_type spatial;\n"
	code += "render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, %s, %s;\n" % [bm, cull]
	code += "#define VIEW_KIND %d\n#define DARKEN %d\n#define ONEONE %d\n#define SRGB_OUT %d\n#define GAMMA_ADD %d\n" % [
		view, 1 if blend == "darken" else 0, 1 if blend == "oneone" else 0, 1 if srgb_out else 0, _gadd(blend)]
	code += "#define GAMMA_MIX %d\n#define FX_FREEZE %d\n" % [1 if gamma_exact and srgb_out and blend == "mix" else 0, 1 if freeze else 0]
	code += "uniform sampler2D tex : %s, %s;\n" % ["filter_linear" if p268_nomip else "filter_linear_mipmap", "repeat_disable" if clamp_uv else "repeat_enable"]
	code += GPU_VERTEX
	code += _frag()
	if no_inst:
		code = code.replace("instance uniform vec4", "uniform vec4")
	var sh: = Shader.new()
	sh.code = code
	_shaders[key] = sh
	return sh

const GPU_VERTEX: = "\nuniform ivec4 cop = ivec4(0, 1, 0, 1);\nuniform ivec4 aop = ivec4(0, 1, 0, 1);\nglobal uniform float fx_clock;\nglobal uniform float fx_vbill_cam;\nglobal uniform sampler2D fx_table : filter_nearest;\ninstance uniform vec4 fx_a;      // start tick, life ticks, loop, attraction\ninstance uniform vec4 fx_b;      // alpha multiplier (fade), colorMul rgb\ninstance uniform vec4 fx_c;      // table base texel, flags\ninstance uniform vec4 fx_d;      // window terms: first0, span0, first1, span1 (ticks)\ninstance uniform vec4 fx_r0;     // leaf node world transform, rows\ninstance uniform vec4 fx_r1;\ninstance uniform vec4 fx_r2;\nvarying vec4 v_tint;\nvarying vec4 v_uvtr;\n\nvec4 tbl(int i) {\n\tint w = textureSize(fx_table, 0).x;\n\treturn texelFetch(fx_table, ivec2(i % w, i / w), 0);\n}\n\nvoid vertex() {\n\t// instance transform carries the part's data: col0 pos0, col1 velocity+force, col2 held scale,\n\t// origin.x birth tick (the multimesh node sits at the leaf node's world origin)\n\tvec3 norg = vec3(fx_r0.w, fx_r1.w, fx_r2.w);\n\tvec3 pos0 = MODEL_MATRIX[0].xyz;\n\tvec3 velf = MODEL_MATRIX[1].xyz;\n\tvec3 held = MODEL_MATRIX[2].xyz;\n\tfloat birth = MODEL_MATRIX[3].x - norg.x;\n\tfloat life = fx_a.y;\n\tfloat c = (fx_clock - fx_a.x) - birth;\n\tbool hide = c < 0.0;\n\tfloat u = c;\n\tbool frz = false;\n\tif (!hide) {\n\t\tif (fx_a.z > 0.5 && fx_a.z < 1.5) {\n\t\t\tu = c - floor(c / life) * life;\n\t\t} else if (u >= life) {\n#if FX_FREEZE\n\t\t\tif (fx_a.z > 1.5) {\n\t\t\t\tu = life - 0.001;                // fx2 (FX_SPEC rule 3): a play-once part keeps its last frame drawn\n\t\t\t\tfrz = true;\n\t\t\t} else {\n\t\t\t\thide = true;\n\t\t\t}\n#else\n\t\t\thide = true;\n#endif\n\t\t}\n\t}\n\tint flags = int(fx_c.y + 0.5);\n\tint d = int(clamp(floor(u) - 1.0, 0.0, life - 1.0));\n\tint base = int(fx_c.x + 0.5) + d * ((flags & 32) != 0 ? 7 : 4);\n\tvec4 tint = (flags & 1) != 0 ? tbl(base) : vec4(1.0);\n\tvec3 sc = (flags & 4) != 0 ? held : ((flags & 2) != 0 ? tbl(base + 1).xyz : vec3(1.0));\n\tif (sc.x == 0.0 && sc.y == 0.0 && sc.z == 0.0) {\n\t\thide = true;\n\t}\n\tsc = mix(sc, vec3(1e-4), vec3(equal(sc, vec3(0.0))));\n\ttint.rgb *= fx_b.yzw;\n\ttint.a *= fx_b.x;\n#if FX_FREEZE\n\tif (frz) {\n\t\t// a frozen part whose diffuse alpha can no longer give 1/512 opacity is collapsed (faded-out last frames)\n\t\tfloat amax = 1.0;\n\t\tif (aop.x == 1) {\n\t\t\tamax = aop.z == 1 ? tint.a : 1.0;\n\t\t} else if (aop.x == 2) {\n\t\t\tamax = aop.w == 1 ? tint.a : 1.0;\n\t\t} else if (aop.x != 3) {\n\t\t\tamax = (aop.z == 1 || aop.w == 1) ? tint.a * float(aop.y) : 1.0;\n\t\t}\n\t\tif (amax < 0.002) {\n\t\t\thide = true;\n\t\t}\n\t}\n#endif\n\tvec4 sp = (flags & 8) != 0 ? tbl(base + 2) : vec4(1.0, 0.0, 0.0, 1.0);\n\tv_uvtr = (flags & 16) != 0 ? tbl(base + 3) : vec4(0.0, 0.0, 1.0, 1.0);\n\tmat3 R = mat3(1.0);\n\tif ((flags & 32) != 0) {\n\t\tR = mat3(tbl(base + 4).xyz, tbl(base + 5).xyz, tbl(base + 6).xyz);\n\t}\n\tfloat m = fx_a.w == 0.0 ? 1.0 : exp(fx_a.w * u);\n\tvec3 p = (pos0 + velf * u) * m;\n\t// windowed velocity / force terms (Ovt / kvt); vectors in instance COLOR.xyz / CUSTOM.xyz\n\tvec3 vwin = vec3(0.0);\n\tfor (int w = 0; w < 2; w++) {\n\t\tif ((flags & (256 << w)) == 0) {\n\t\t\tcontinue;\n\t\t}\n\t\tfloat first = w == 0 ? fx_d.x : fx_d.z;\n\t\tfloat span = w == 0 ? fx_d.y : fx_d.w;\n\t\tvec3 wv = w == 0 ? COLOR.xyz : INSTANCE_CUSTOM.xyz;\n\t\tfloat disp;\n\t\tfloat rate;\n\t\tif ((flags & (64 << w)) != 0) {\n\t\t\tfloat e = min(max(u - first, 0.0), span);\n\t\t\tdisp = 0.5 * e * (e + 1.0) + span * max(0.0, u - first - span);\n\t\t\trate = e;\n\t\t} else {\n\t\t\tdisp = max(0.0, u - first);\n\t\t\trate = u >= first ? 1.0 : 0.0;\n\t\t}\n\t\tp += wv * (disp * m);\n\t\tvwin += wv * rate;\n\t}\n\tmat3 nb = transpose(mat3(fx_r0.xyz, fx_r1.xyz, fx_r2.xyz));\n\tvec3 wp = nb * p + norg;\n\tif ((flags & 512) != 0) {\n\t\t// p128: a position-only follower keeps the frame's yaw of its birth (instance origin.y)\n\t\tfloat dl = (MODEL_MATRIX[3].y - norg.y) - atan(nb[2].x, nb[2].z);\n\t\tmat3 ry = mat3(vec3(cos(dl), 0.0, -sin(dl)), vec3(0.0, 1.0, 0.0), vec3(sin(dl), 0.0, cos(dl)));\n\t\twp = norg + ry * (wp - norg);\n\t\tnb = ry * nb;\n\t}\n\tif ((flags & 1024) != 0) {\n\t\t// p225 (FX_SPEC_2 1): world birth - start / velocity / windows were put in the world at the particle's birth\n\t\t// (origin apart in CUSTOM.xyz when Attraction pulls to it); the facing is the birth one (quaternion in\n\t\t// COLOR / CUSTOM), the size the frame's (scale is never linked)\n\t\tvec3 ps0 = vec3(length(nb[0]), length(nb[1]), length(nb[2]));\n\t\twp = (flags & 8192) != 0 ? INSTANCE_CUSTOM.xyz + p : p;\n\t\t// p227 (OFF): the ch1-follow offset needs one more instance uniform per leaf (instance-uniform budget) - not shipped\n\t\tmat3 sd = mat3(vec3(ps0.x, 0.0, 0.0), vec3(0.0, ps0.y, 0.0), vec3(0.0, 0.0, ps0.z));\n\t\tif ((flags & 6144) != 0) {\n\t\t\tvec4 q = (flags & 2048) != 0 ? COLOR : INSTANCE_CUSTOM;\n\t\t\tvec3 q2 = q.xyz * 2.0;\n\t\t\tmat3 qm = mat3(\n\t\t\t\tvec3(1.0 - q2.y * q.y - q2.z * q.z, q2.x * q.y + q2.z * q.w, q2.x * q.z - q2.y * q.w),\n\t\t\t\tvec3(q2.x * q.y - q2.z * q.w, 1.0 - q2.x * q.x - q2.z * q.z, q2.y * q.z + q2.x * q.w),\n\t\t\t\tvec3(q2.x * q.z + q2.y * q.w, q2.y * q.z - q2.x * q.w, 1.0 - q2.x * q.x - q2.y * q.y));\n\t\t\tnb = qm * sd * (q.w < 0.0 ? -1.0 : 1.0);   // p278: w < 0 = a mirrored birth frame (B = -turn(q))\n\t\t}\n#if VIEW_KIND == 4\n\t\telse {\n\t\t\tnb = sd;                             // VBillboard: the live velocity is already a world one\n\t\t}\n#endif\n\t}\n\tif ((flags & 16384) != 0 && (flags & 6144) != 0) {\n\t\t// p226: SetRotation mode 3 - this copy's facing is turned value^j about the mode-3 node (start / velocity\n\t\t// were turned at birth)\n\t\tvec4 q = (flags & 2048) != 0 ? COLOR : INSTANCE_CUSTOM;\n\t\tvec3 q2 = q.xyz * 2.0;\n\t\tnb = nb * mat3(\n\t\t\tvec3(1.0 - q2.y * q.y - q2.z * q.z, q2.x * q.y + q2.z * q.w, q2.x * q.z - q2.y * q.w),\n\t\t\tvec3(q2.x * q.y - q2.z * q.w, 1.0 - q2.x * q.x - q2.z * q.z, q2.y * q.z + q2.x * q.w),\n\t\t\tvec3(q2.x * q.z + q2.y * q.w, q2.y * q.z - q2.x * q.w, 1.0 - q2.x * q.x - q2.y * q.y));\n\t}\n\tvec3 lv = vec3(sp.x * VERTEX.x + sp.y * VERTEX.y, sp.z * VERTEX.x + sp.w * VERTEX.y, VERTEX.z) * sc;\n#if VIEW_KIND == 4\n\t// ViewVBillboard: local Y along the live velocity. p0010 (FX_RENDER_RULES F): X = up x (the velocity's\n\t// horizontal perpendicular), independent of the camera (viewer); fx_vbill_cam = 1 is the old\n\t// camera-facing rule (web qvt), kept for the A/B\n\tvec3 vv = velf + vwin;\n\tfloat ln = length(vv);\n\tif (ln > 1e-6) {\n\t\tvec3 vn = vv / ln;\n\t\tvec3 xx;\n\t\tif (fx_vbill_cam > 0.5) {\n\t\t\txx = cross(CAMERA_POSITION_WORLD - wp, vn);\n\t\t} else {\n\t\t\tvec3 hz = vec3(-vn.z, 0.0, vn.x);\n\t\t\txx = length(hz) > 1e-6 ? cross(vn, normalize(hz)) : vec3(1.0, 0.0, 0.0);\n\t\t}\n\t\tfloat g = length(xx);\n\t\tif (g > 1e-6) {\n\t\t\txx /= g;\n\t\t\tR = mat3(xx, vn, cross(xx, vn));\n\t\t}\n\t}\n#endif\n\tvec3 world;\n#if VIEW_KIND == 1 || VIEW_KIND == 2\n\tvec3 ps = vec3(length(nb[0]), length(nb[1]), length(nb[2]));\n#if VIEW_KIND == 1\n\tmat3 cam = mat3(INV_VIEW_MATRIX);\n#else\n\tvec3 back = INV_VIEW_MATRIX[2].xyz;\n\tvec2 h = normalize(vec2(back.x, back.z) + vec2(0.0, 1e-6));\n\tmat3 cam = mat3(vec3(h.y, 0.0, -h.x), vec3(0.0, 1.0, 0.0), vec3(h.x, 0.0, h.y));\n#endif\n\tworld = wp + cam * (ps * (R * lv));\n#else\n\tworld = wp + nb * (R * lv);\n#endif\n\tif (hide) {\n\t\tworld = wp;                          // collapse: zero-area triangles, nothing drawn\n\t\ttint.a = 0.0;\n\t}\n\tv_tint = tint;\n\tVERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;\n}\n\n"



































































































































































































static func material_gpu(res: Dictionary, tex_name: String, view: int, clamp_uv: bool, is_mesh: = false) -> ShaderMaterial:

	var cs: = stage(res.get("color_op"))
	var as_: = stage(res.get("alpha_op"))
	var blend: = blend_of(res)
	var cull: = cull_of(int(res.get("backface", 1)), view if view != 4 else View.BILLBOARD)
	var key: = "gpu|%s|%s|%s|%s|%s|%d|%s|%s" % [tex_name, cs, as_, blend, cull, view, clamp_uv, is_mesh]
	if _materials.has(key):
		return _materials[key]
	var m: = ShaderMaterial.new()
	m.shader = _shader_gpu(blend, cull, view, clamp_uv)
	m.set_shader_parameter("mesh_uv", is_mesh and rules_new)
	m.set_shader_parameter("tex", texture(tex_name, clamp_uv))
	m.set_shader_parameter("cop", cs)
	m.set_shader_parameter("aop", as_)
	m.render_priority = 1
	_materials[key] = m
	return m


static func texture(name: String, clamp_uv: = false) -> Texture2D:
	if name == "":
		return white()
	if _textures.has(name):
		return _textures[name]
	var p: = TEX_DIR + name
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	if t == null:
		push_warning("[fx] missing texture " + p)
		t = white()
	_textures[name] = t
	return t

static func white() -> Texture2D:
	if _white == null:
		var img: = Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 1))
		_white = ImageTexture.create_from_image(img)
	return _white

static func material(res: Dictionary, tex_name: String, view: int, clamp_uv: bool, is_mesh: = false) -> ShaderMaterial:
	var cs: = stage(res.get("color_op"))
	var as_: = stage(res.get("alpha_op"))
	var blend: = blend_of(res)
	var cull: = cull_of(int(res.get("backface", 1)), view)
	var key: = "%s|%s|%s|%s|%s|%d|%s|%s" % [tex_name, cs, as_, blend, cull, view, clamp_uv, is_mesh]
	if _materials.has(key):
		return _materials[key]
	var m: = ShaderMaterial.new()
	m.shader = _shader(blend, cull, view, clamp_uv)
	m.set_shader_parameter("mesh_uv", is_mesh and rules_new)
	m.set_shader_parameter("tex", texture(tex_name, clamp_uv))
	m.set_shader_parameter("cop", cs)
	m.set_shader_parameter("aop", as_)
	m.render_priority = 1
	_materials[key] = m
	return m

static func material_count() -> int:
	return _materials.size()


static func plate() -> ArrayMesh:
	if _plate == null:
		var a: = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, -0.5, 0), Vector3(0.5, -0.5, 0), Vector3(0.5, 0.5, 0), Vector3(-0.5, 0.5, 0)])
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_plate = ArrayMesh.new()
		_plate.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _plate






static func mesh(name: String) -> ArrayMesh:
	if _meshes.has(name):
		return _meshes[name]
	var out: = build_mesh(name)
	if out == null:
		push_warning("[fx] mesh %s missing - plate fallback (web does the same)" % (MESH_DIR + name))
	_meshes[name] = out
	return out



static func build_mesh(name: String) -> ArrayMesh:
	var p: = MESH_DIR + name
	var out: ArrayMesh = null
	if ResourceLoader.exists(p):
		var ps: PackedScene = load(p)
		if ps:
			var inst: = ps.instantiate()
			var src: MeshInstance3D = null
			for mi in inst.find_children("*", "MeshInstance3D", true, false):
				if (mi as MeshInstance3D).mesh and (mi as MeshInstance3D).mesh.get_surface_count() > 0:
					src = mi
					break
			if src:
				out = ArrayMesh.new()
				for s in src.mesh.get_surface_count():
					var arr: Array = src.mesh.surface_get_arrays(s)
					var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					for i in v.size():
						v[i] = Vector3(v[i].x, v[i].y, - v[i].z)
					var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
					if idx.is_empty():
						for i in v.size():
							idx.append(i)
					for i in range(0, idx.size() - 2, 3):
						var tmp: = idx[i + 1]
						idx[i + 1] = idx[i + 2]
						idx[i + 2] = tmp
					var b: = []
					b.resize(Mesh.ARRAY_MAX)
					b[Mesh.ARRAY_VERTEX] = v
					b[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]
					b[Mesh.ARRAY_INDEX] = idx
					out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
			inst.free()
	return out

static func has_mesh(name: String) -> bool:
	return _meshes.has(name)

static func adopt_mesh(name: String, m: ArrayMesh) -> void :
	if not _meshes.has(name):
		_meshes[name] = m

static func has_texture(name: String) -> bool:
	return name == "" or _textures.has(name)


static func load_texture(name: String) -> Texture2D:
	var p: = TEX_DIR + name


	if not ResourceLoader.exists(p):
		return null
	_p_wtex_mx.lock()
	var t = _p_wtex.get(name)
	_p_wtex_mx.unlock()
	if t != null:
		return t




	_p_wtex_mx.lock()
	var tried: bool = p_wign.has(p) or ResourceLoader.has_cached(p)
	p_wign[p] = true
	_p_wtex_mx.unlock()
	t = null if tried else ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not tried:
		p_dbg_wtex[0 if t != null else 1] += 1
	if t == null:



		t = ResourceLoader.load(p)
	_p_wtex_mx.lock()
	if _p_wtex.has(name):
		t = _p_wtex[name]
	elif t != null:
		_p_wtex[name] = t
	_p_wtex_mx.unlock()
	return t as Texture2D

static func adopt_texture(name: String, t: Texture2D) -> void :
	if name != "" and not _textures.has(name):
		if t == null:
			texture(name)
			return
		_textures[name] = t







static func leaf_variant_key(res: Dictionary, va: Array) -> String:
	var view: int = va[1]
	var cull: = cull_of(int(res.get("backface", 1)), view if view != 4 else View.BILLBOARD)
	return "%s|%s|%s|%d|%s|%s" % ["gpu" if va[0] else "cpu", blend_of(res), cull, view, va[2], va[3]]

static func ribbon_variant_key(res: Dictionary) -> String:
	return "ribbon|%s" % blend_of(res)



static var freeze: = false


static var gamma_exact: = false


static var hold: = false

static var vbmesh_elem: = true
static var fx2_vbmesh_paths: Array = ["/skill/china/cold_", "/skill/china/lightning_", "/skill/china/fire_", 
	"/hiteffect/hit_4_cold", "/hiteffect/hit_4_lightning", "/hiteffect/hit_4_fire"]



static var p268_nomip: = false



static var p270_cull_flip: = false



static var no_inst: = RenderingServer.get_current_rendering_method() == "gl_compatibility"
static var _hp_gl: Shader = null

static func iparam(gi: GeometryInstance3D, pname: StringName, v) -> void :
	if no_inst:
		var m: = gi.material_override as ShaderMaterial
		if m != null:
			m.set_shader_parameter(pname, v)
	else:
		gi.set_instance_shader_parameter(pname, v)

static func hpbar_shader() -> Shader:
	var base: Shader = load("res://scripts/hpbar.gdshader")
	if not no_inst:
		return base
	if _hp_gl == null:
		_hp_gl = Shader.new()
		_hp_gl.code = base.code.replace("instance uniform float frac", "uniform float frac")
	return _hp_gl



static var _p_wtex: = {}
static var _p_wtex_mx: = Mutex.new()

static func p_clear_wtex() -> void :
	_p_wtex_mx.lock()
	_p_wtex.clear()
	_p_wtex_mx.unlock()

static var p_dbg_wtex: = [0, 0]
static var p_wign: = {}
