extends Node














const SAT: = 1.12
const CONTRAST: = 1.07
const GLOW_INTENSITY: = 0.3
const GLOW_THRESHOLD: = 0.92
const FSR_SHARPNESS: = 0.35
const VIGNETTE: = 0.16
const AUTO_FPS: = 45.0
const AUTO_SECS: = 20.0
const AUTO_WARMUP: = 40.0

var parts: = {"grade": true, "vignette": true, "sharpen": true, "glow": not (OS.get_name() in ["Android", "iOS"])}
var main: Node
var env: Environment
var mode: = "auto"
var on: = false
var _layer: CanvasLayer
var _auto_t: = 0.0
var _auto_frames: = 0
var _auto_done: = false
var _warm: = 0.0
var _saved_mode: = -1
var _saved_sharp: = 0.2

const SHADER: = "\nshader_type canvas_item;\nrender_mode unshaded, blend_mul;\nuniform float vignette = 0.16;\nvoid fragment() {\n\tvec2 d = SCREEN_UV - vec2(0.5);\n\td.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;          // round, not stretched to the wide screen\n\tfloat r = length(d) / length(vec2(0.5 * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 0.5));\n\tfloat m = 1.0 - vignette * smoothstep(0.7, 1.05, r);\n\tCOLOR = vec4(m, m, m, 1.0);\n}\n"












func setup(m: Node, e: Environment, start_mode: String) -> void :
	main = m
	env = e
	mode = start_mode if start_mode in ["auto", "classic", "vivid"] else "auto"
	_apply(mode == "vivid")
	set_process(mode == "auto")

func set_mode(m: String) -> void :
	mode = m if m in ["auto", "classic", "vivid"] else "auto"
	if mode == "auto" and load("res://scripts/env/light_mode.gd").classic:
		_auto_done = false
		_auto_t = 0.0
		_auto_frames = 0
		_warm = 0.0
		_apply(false)
		set_process(true)
	elif mode == "auto":


		set_process(false)
		_apply(false)
	else:
		set_process(false)
		_apply(mode == "vivid")

func set_parts(g: bool, v: bool, s: bool, gl: bool) -> void :
	parts = {"grade": g, "vignette": v, "sharpen": s, "glow": gl}
	_apply(on)


func _process(dt: float) -> void :
	if _auto_done or main == null or not bool(main.get("online")) or bool(main.get("_loading")):
		return
	if _warm < AUTO_WARMUP:
		_warm += dt
		return
	_auto_t += dt
	_auto_frames += 1
	if _auto_t >= AUTO_SECS:
		_auto_done = true
		set_process(false)
		var fps: = _auto_frames / _auto_t
		print("JOBSRO vivid auto: %.1f fps over %.0f s -> %s" % [fps, _auto_t, "Vivid" if fps >= AUTO_FPS else "Classic"])
		_apply(fps >= AUTO_FPS)

func _apply(v: bool) -> void :
	on = v
	if env != null:
		env.adjustment_enabled = v and parts.grade
		env.adjustment_brightness = 1.0
		env.adjustment_saturation = SAT
		env.adjustment_contrast = CONTRAST
		env.glow_enabled = v and parts.glow
		if v and parts.glow:
			env.glow_intensity = GLOW_INTENSITY
			env.glow_strength = 1.0
			env.glow_bloom = 0.0
			env.glow_hdr_threshold = GLOW_THRESHOLD
			env.glow_hdr_scale = 2.0
			env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
			for i in range(1, 8):
				env.set("glow_levels/%d" % i, 1.0 if i == 2 or i == 3 else 0.0)
	var vp: = get_viewport()
	if vp != null:
		if _saved_mode < 0:
			_saved_mode = vp.scaling_3d_mode
			_saved_sharp = vp.fsr_sharpness

		if v and parts.sharpen and vp.scaling_3d_scale < 0.99 and RenderingServer.get_current_rendering_method() == "forward_plus":
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.fsr_sharpness = FSR_SHARPNESS
		else:
			vp.scaling_3d_mode = _saved_mode
			vp.fsr_sharpness = _saved_sharp
	if v and parts.vignette and _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = -10
		var sm: = ShaderMaterial.new()
		var sh: = Shader.new()
		sh.code = SHADER
		sm.shader = sh
		sm.set_shader_parameter("vignette", VIGNETTE)
		for c in 2:
			var r: = ColorRect.new()
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.material = sm
			r.anchor_left = 0.0 if c == 0 else 0.8
			r.anchor_right = 0.2 if c == 0 else 1.0
			r.anchor_top = 0.0
			r.anchor_bottom = 1.0
			_layer.add_child(r)
		add_child(_layer)
	if _layer != null:
		_layer.visible = v and parts.vignette
