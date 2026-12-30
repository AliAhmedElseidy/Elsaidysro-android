extends Node3D










const MAX_RAIN: = 1200
const MAX_SNOW: = 800
const FADE_S: = 4.0
const RAIN_SND: = "res://assets/audio/vsro/sounds/etc/rain1.ogg"

var main: Node
var on: = false
var kind: = ""
var amount: = 0
var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _mat: ShaderMaterial
var _count: = 0.0
var _target: = 0
var _snd: AudioStreamPlayer

const SHADER: = "\nshader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, blend_mix, skip_vertex_transform;\nuniform sampler2D t0 : source_color, filter_linear_mipmap;\nuniform sampler2D t1 : source_color, filter_linear_mipmap;\nuniform sampler2D t2 : source_color, filter_linear_mipmap;\nuniform int ntex = 3;\nuniform float snow = 0.0;           // 0 rain (Y-billboard streak), 1 snow (billboard + sway)\nuniform float speed = 22.0;\nuniform vec2 size = vec2(0.06, 0.9);\nuniform float alpha = 0.55;\nuniform float content_w = 1.0;     // p21v: share of the quad width the sprite's drop occupies (rain1/3: a 3 px streak in 32 px)\nuniform float alpha_norm = 1.0;    // p21v: 1 / the sprite's max alpha (rain1/3 max 51/255) -> `alpha` is the drop's real opacity\nuniform float radius = 12.0;       // p21v: the volume the camera sees around the player (was 25 u / 40 u: too sparse to see)\nuniform float top = 12.0;\nuniform float depth = 14.0;\nuniform vec3 center = vec3(0.0);   // p21x: the window the camera sees (ground footprint centre, ground y - 1)\nuniform float span = 24.0;         // p21x: its side (u), from the view frustum, in 1.25x steps\nuniform vec3 near_c = vec3(0.0);   // p21x: every 2nd drop stays in a dense square around the player\nuniform float near_span = 24.0;\nvarying float v_tex;\n\nfloat h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }\n\nvoid vertex() {\n\tfloat id = float(INSTANCE_ID);\n\tfloat t = TIME;\n\tfloat fall = fract(h1(id + 13.0) + t * speed / depth);\n\t// p21x: world-fixed drops folded into the square the camera sees (they stay put while it moves; a drop that\n\t// leaves one side comes back on the other), not a fixed 12 u disc around the player\n\tvec2 seed = vec2(h1(id + 1.0), h1(id + 7.0)) * 4096.0;\n\tbool nr = mod(id, 2.0) < 0.5;\n\tvec3 cc = nr ? near_c : center;\n\tfloat sp = nr ? near_span : span;\n\tfloat hh = nr ? 14.0 : depth;\n\tfall = nr ? fract(h1(id + 13.0) + t * speed / hh) : fall;\n\tvec2 lo = cc.xz - vec2(sp * 0.5);\n\tvec2 xz = lo + mod(seed - lo, vec2(sp));\n\tvec3 p = vec3(xz.x, cc.y + hh - fall * hh, xz.y);\n\tif (snow > 0.5) {\n\t\tfloat ph = t * 3.14159265 + h1(id + 3.0) * 6.2831853;   // 0.5 Hz\n\t\tp.x += sin(ph) * 0.6;\n\t\tp.z += cos(ph) * 0.6;\n\t}\n\tvec3 right = normalize(INV_VIEW_MATRIX[0].xyz);\n\tvec3 up = snow > 0.5 ? normalize(INV_VIEW_MATRIX[1].xyz) : vec3(0.0, 1.0, 0.0);\n\tif (snow < 0.5) {\n\t\tvec3 back = INV_VIEW_MATRIX[2].xyz;\n\t\tvec2 hz = normalize(vec2(back.x, back.z) + vec2(0.0, 1e-6));\n\t\tright = vec3(hz.y, 0.0, -hz.x);\n\t}\n\t// p21u: never thinner than ~1.5 px (a 0.06 u streak 10-25 u away was sub-pixel on a phone: rain looked absent)\n\tfloat zv = max(0.1, -(VIEW_MATRIX * vec4(p, 1.0)).z);\n\tfloat px = 2.0 * zv / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);\n\tvec2 sz = vec2(max(size.x, 1.5 * px), max(size.y, 1.5 * px));   // 2026-11-12 review: the quad = the streak band only (fragment)\n\tvec3 w = p + right * VERTEX.x * sz.x + up * VERTEX.y * sz.y;\n\tVERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;\n\tv_tex = mod(id, float(ntex));\n}\n\nvoid fragment() {\n\tvec2 uv = vec2(0.5 + (UV.x - 0.5) * content_w, UV.y);   // the sprite's centred content band (rain: ~10 % of its width)\n\tvec4 c = v_tex < 0.5 ? texture(t0, uv) : (v_tex < 1.5 ? texture(t1, uv) : texture(t2, uv));\n\tALBEDO = c.rgb;\n\tALPHA = min(1.0, c.a * alpha_norm) * alpha;\n}\n"



































































func setup(m: Node) -> void :
	main = m
	name = "Weather"
	var sh: = Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	var q: = QuadMesh.new()
	q.size = Vector2(1, 1)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = q
	_mm.instance_count = MAX_RAIN
	_mm.visible_instance_count = 0
	for i in MAX_RAIN:
		_mm.set_instance_transform(i, Transform3D.IDENTITY)
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.material_override = _mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	_mmi.visible = false
	add_child(_mmi)
	if not Net.frame.is_connected(_p23h_frame):
		Net.frame.connect(_p23h_frame)
	_snd = AudioStreamPlayer.new()
	_snd.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_snd)
	set_process(false)

func set_enabled(v: bool) -> void :
	on = v
	if not v:
		_apply_weather("", 0, true)
	else:
		_p23h_apply()


func command(a: PackedStringArray) -> void :
	if not on:
		print("JOBSRO weather ignored (weatherfx off)")
		return
	if a.size() > 1 and a[1] == "clear":
		_apply_weather("", 0, false)
	elif a.size() > 2 and (a[1] == "rain" or a[1] == "snow"):
		_apply_weather(a[1], int(a[2]), false)
	print("JOBSRO weather %s %d -> %d drops" % [kind, amount, _target])

func _apply_weather(k: String, n: int, now: bool) -> void :
	if k != "" and k != kind:
		_count = 0.0
		var tx: Array = ["rain1", "rain3", "rain1"] if k == "rain" else ["snow1", "snow2", "snow2"]
		for i in 3:
			_mat.set_shader_parameter("t%d" % i, load("res://assets/weather/%s.png" % tx[i]))
		_mat.set_shader_parameter("ntex", 2)
		_mat.set_shader_parameter("content_w", 0.1 if k == "rain" else 0.65)
		_mat.set_shader_parameter("alpha_norm", 5.0 if k == "rain" else 1.0)
		_mat.set_shader_parameter("snow", 1.0 if k == "snow" else 0.0)
		_mat.set_shader_parameter("speed", 22.0 if k == "rain" else 2.5)
		_mat.set_shader_parameter("size", Vector2(0.06, 0.9) if k == "rain" else Vector2(0.18, 0.18))
		_mat.set_shader_parameter("alpha", 0.55 if k == "rain" else 0.9)
	if k != "":
		kind = k
	amount = n
	_target = 0 if k == "" else (roundi(MAX_RAIN * clampf(n / 255.0, 0.0, 1.0)) if k == "rain" else roundi(MAX_SNOW * clampf(n / 10.0, 0.0, 1.0)))
	if now:
		_count = 0.0
		_mm.visible_instance_count = 0
		_mmi.visible = false
		_snd.stop()
		kind = ""
		set_process(false)
		return
	var rain: = kind == "rain" and _target > 0
	if rain and not _snd.playing and ResourceLoader.exists(RAIN_SND):
		var s = load(RAIN_SND)
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		_snd.stream = s
		_snd.play()
	elif not rain:
		_snd.stop()
	set_process(true)

func _process(dt: float) -> void :
	var cam: = get_viewport().get_camera_3d() if get_viewport() else null
	var me = main.get("self_ent") if main != null else null
	if cam != null:
		var gy0: float = (me as Node3D).global_position.y if me != null and is_instance_valid(me) else cam.global_position.y - 2.0
		_p21x_window(cam, gy0)
		_p21x_near(cam, gy0)
	var step: = dt * float(maxi(_target, MAX_RAIN)) / FADE_S
	_count = move_toward(_count, float(_target), step)
	var n: = int(round(_count))
	_mm.visible_instance_count = n
	_mmi.visible = n > 0
	if n == 0 and _target == 0:
		kind = ""
		set_process(false)








const P21X_DMAX: = 70.0
const P21X_SPAN0: = 24.0
var _p21x_c: = Vector3(INF, 0, INF)
var _p21x_span: = 0.0

func _p21x_window(cam: Camera3D, gy: float) -> void :
	var vs: = get_viewport().get_visible_rect().size
	var lo: = Vector2(INF, INF)
	var hi: = Vector2( - INF, - INF)
	var cp: = cam.global_position
	for sp in [Vector2(0, 0), Vector2(vs.x, 0), Vector2(0, vs.y), vs, Vector2(vs.x * 0.5, 0)]:
		var o: = cam.project_ray_origin(sp)
		var d: = cam.project_ray_normal(sp)
		var tt: = P21X_DMAX
		if d.y < -0.0001:
			tt = minf(tt, (gy - o.y) / d.y)
		var q: = o + d * maxf(0.0, tt)
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.z))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.z))
	lo = Vector2(minf(lo.x, cp.x), minf(lo.y, cp.z))
	hi = Vector2(maxf(hi.x, cp.x), maxf(hi.y, cp.z))
	var side: = maxf(hi.x - lo.x, hi.y - lo.y) + 4.0
	var span: = P21X_SPAN0
	while span < side and span < 400.0:
		span *= 1.25
	var c: = Vector3((lo.x + hi.x) * 0.5, gy - 1.0, (lo.y + hi.y) * 0.5)
	if span == _p21x_span and c.distance_squared_to(_p21x_c) < 0.0625:
		return
	_p21x_c = c
	if span != _p21x_span:
		_p21x_span = span
		var h: = clampf(span * 0.35, 14.0, 40.0)
		_mat.set_shader_parameter("span", span)
		_mat.set_shader_parameter("top", h)
		_mat.set_shader_parameter("depth", h)
		_mmi.custom_aabb = AABB(Vector3( - span * 0.5 - 2.0, -2.0, - span * 0.5 - 2.0), Vector3(span + 4.0, h + 4.0, span + 4.0))
	_mat.set_shader_parameter("center", c)
	global_position = c


var _p21x_nc: = Vector3(INF, 0, INF)
var _p21x_ns: = 0.0

func _p21x_near(cam: Camera3D, gy: float) -> void :
	var me = main.get("self_ent") if main != null else null
	var p: Vector3 = (me as Node3D).global_position if me != null and is_instance_valid(me) else cam.global_position
	var ns: = clampf(cam.global_position.distance_to(p) * 2.0, 24.0, 72.0)
	ns = snappedf(ns, 6.0)
	var c: = Vector3(p.x, gy - 1.0, p.z)
	if ns == _p21x_ns and c.distance_squared_to(_p21x_nc) < 0.0625:
		return
	_p21x_nc = c
	_p21x_ns = ns
	_mat.set_shader_parameter("near_c", c)
	_mat.set_shader_parameter("near_span", ns)





var _p23h_srv: = {}

func _p23h_frame(t: String, d) -> void :
	if t != "env.weather" or not (d is Dictionary):
		return
	_p23h_srv = {"type": str(d.get("type", "clear")), "amount": int(d.get("amount", 0))}
	print("JOBSRO env.weather %s %d" % [_p23h_srv.type, _p23h_srv.amount])
	if on:
		_p23h_apply()

func _p23h_apply() -> void :
	if _p23h_srv.is_empty():
		return
	var ty: = str(_p23h_srv.type)
	var n: = int(_p23h_srv.amount)
	if ty == "rain" and n > 0:
		_apply_weather("rain", clampi(n, 0, 255), false)
	elif ty == "snow" and n > 0:
		_apply_weather("snow", n if n <= 10 else int(round(n * 10.0 / 255.0)), false)
	else:
		_apply_weather("", 0, false)
