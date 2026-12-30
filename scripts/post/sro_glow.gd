@tool
extends CompositorEffect






const TARGET: = 512
const K_SCENE: = 0.77647
const K_GLOW: = 0.75294

const SRC_DOWN: = "#version 450\n// p300 SroGlow pass 1 \"Down\" (SilkroadMobile Hidden/SroMobile/Glow module 0, = the original client glow):\n// glow = srgb(scene) x 128/255, bilinear down-sample to the glow target.\nlayout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;\nlayout(set = 0, binding = 0) uniform sampler2D scene_tex;\nlayout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst;\nlayout(push_constant, std430) uniform Params { vec2 dst_size; float lum_mult; float pad; } p;\nvec3 to_srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c)); }\nvoid main() {\n\tivec2 g = ivec2(gl_GlobalInvocationID.xy);\n\tif (g.x >= int(p.dst_size.x) || g.y >= int(p.dst_size.y)) return;\n\tvec2 uv = (vec2(g) + 0.5) / p.dst_size;\n\tvec3 c = clamp(to_srgb(texture(scene_tex, uv).rgb * p.lum_mult), 0.0, 1.0);   // Mobile stores colour / 2 (luminance multiplier)\n\timageStore(dst, g, vec4(c * 0.50196, 1.0));\n}\n"















const SRC_BLUR: = "#version 450\n// p300 SroGlow passes 2 / 3 (modules 2 \"Across\" and 4 \"Downward\"): centre x 80/255 + taps at +-2.6 / +-5.2 (x 1/512 uv)\n// weights 0.27451 / 0.19608, clamp after every add. Pass 2 (threshold = 1) first subtracts 40/255 from every sample.\nlayout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;\nlayout(set = 0, binding = 0) uniform sampler2D src;\nlayout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst;\nlayout(push_constant, std430) uniform Params { vec2 size; vec2 dir; float threshold; float pad0; float pad1; float pad2; } p;\nvec3 tap(vec2 uv) {\n\tvec3 c = texture(src, uv).rgb;\n\treturn p.threshold > 0.5 ? max(c - 0.15686, vec3(0.0)) : c;\n}\nvoid main() {\n\tivec2 g = ivec2(gl_GlobalInvocationID.xy);\n\tif (g.x >= int(p.size.x) || g.y >= int(p.size.y)) return;\n\tvec2 uv = (vec2(g) + 0.5) / p.size;\n\tvec3 acc = tap(uv) * 0.31373;\n\tconst float OFS[2] = float[](2.6, 5.2);\n\tconst float W[2] = float[](0.27451, 0.19608);\n\tfor (int i = 0; i < 2; i++) {\n\t\tvec2 o = p.dir * OFS[i] * 0.00195312;\n\t\tacc = min(acc + W[i] * tap(uv + o), vec3(1.0));\n\t\tacc = min(acc + W[i] * tap(uv - o), vec3(1.0));\n\t}\n\timageStore(dst, g, vec4(acc, 1.0));\n}\n"


























var rd: RenderingDevice
var _sh: = {}
var _pl: = {}
var _sampler: = RID()
var _ta: = RID()
var _tb: = RID()
var on: = true
var _lum: = 2.0 if RenderingServer.get_current_rendering_method() == "mobile" else 1.0

func _init() -> void :
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	rd = RenderingServer.get_rendering_device()
	_setup()


func glow_texture() -> Texture2DRD:
	var t: = Texture2DRD.new()
	t.texture_rd_rid = _ta
	return t

func _notification(what: int) -> void :
	if what == NOTIFICATION_PREDELETE and rd != null:
		for k in _sh:
			if _sh[k].is_valid():
				rd.free_rid(_sh[k])
		for r in [_sampler, _ta, _tb]:
			if r.is_valid():
				rd.free_rid(r)

func _make(key: String, src: String) -> bool:
	var s: = RDShaderSource.new()
	s.source_compute = src
	var spirv: = rd.shader_compile_spirv_from_source(s)
	if spirv.compile_error_compute != "":
		push_error("[sroglow] %s: %s" % [key, spirv.compile_error_compute])
		return false
	_sh[key] = rd.shader_create_from_spirv(spirv)
	_pl[key] = rd.compute_pipeline_create(_sh[key])
	return true

func _setup() -> bool:
	if not _sh.is_empty():
		return true
	if not (_make("down", SRC_DOWN) and _make("blur", SRC_BLUR)):
		return false
	var ss: = RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = rd.sampler_create(ss)
	var tf: = RDTextureFormat.new()
	tf.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	tf.width = TARGET
	tf.height = TARGET
	tf.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	_ta = rd.texture_create(tf, RDTextureView.new())
	_tb = rd.texture_create(tf, RDTextureView.new())
	return true

static func _u_tex(binding: int, sampler: RID, tex: RID) -> RDUniform:
	var u: = RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(sampler)
	u.add_id(tex)
	return u

static func _u_img(binding: int, tex: RID) -> RDUniform:
	var u: = RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = binding
	u.add_id(tex)
	return u

func _run(key: String, uniforms: Array, push: PackedFloat32Array, w: int, h: int) -> void :
	var set: = UniformSetCacheRD.get_cache(_sh[key], 0, uniforms)
	var cl: = rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, _pl[key])
	rd.compute_list_bind_uniform_set(cl, set, 0)
	var b: = push.to_byte_array()
	rd.compute_list_set_push_constant(cl, b, b.size())
	rd.compute_list_dispatch(cl, (w + 7) / 8, (h + 7) / 8, 1)
	rd.compute_list_end()

func _render_callback(_type: int, data: RenderData) -> void :
	if not on or rd == null:
		return
	var rsb: = data.get_render_scene_buffers() as RenderSceneBuffersRD
	if rsb == null:
		return
	var size: = rsb.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	for view in rsb.get_view_count():
		var color: = rsb.get_color_layer(view)
		if _sh.is_empty():
			on = false
			return
		_run("down", [_u_tex(0, _sampler, color), _u_img(1, _ta)], PackedFloat32Array([TARGET, TARGET, _lum, 0]), TARGET, TARGET)
		_run("blur", [_u_tex(0, _sampler, _ta), _u_img(1, _tb)], PackedFloat32Array([TARGET, TARGET, 1, 0, 1, 0, 0, 0]), TARGET, TARGET)
		_run("blur", [_u_tex(0, _sampler, _tb), _u_img(1, _ta)], PackedFloat32Array([TARGET, TARGET, 0, 1, 0, 0, 0, 0]), TARGET, TARGET)
