extends CanvasLayer




const SHADER: = "\nshader_type canvas_item;\nrender_mode unshaded;\nuniform sampler2D screen_tex : hint_screen_texture, filter_nearest;\nuniform sampler2D glow_tex : filter_linear;\nuniform float k_scene = 0.77647;               // VSRO v3: binding 0 (_BlitTexture = the scene) x 198/255\nuniform float k_glow = 0.75294;                // binding 1 (_SroGlowTex) x 192/255\nvoid fragment() {\n\tvec3 sc = texture(screen_tex, SCREEN_UV).rgb;\n\tvec3 g = texture(glow_tex, SCREEN_UV).rgb;\n\tCOLOR = vec4(clamp(sc * k_scene + g * k_glow, 0.0, 1.0), 1.0);\n}\n"













var effect: CompositorEffect
var _rect: ColorRect
var _cam: Camera3D

func attach(cam: Camera3D) -> void :
	layer = -10
	_cam = cam
	effect = load("res://scripts/post/sro_glow.gd").new()
	var c: = Compositor.new()
	c.compositor_effects = [effect]
	cam.compositor = c
	var sh: = Shader.new()
	sh.code = P_SHADER_NOCOPY if p_nocopy else SHADER
	var m: = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("glow_tex", effect.glow_texture())
	_rect = ColorRect.new()
	_rect.material = m
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)

func detach() -> void :
	if _cam != null and is_instance_valid(_cam):
		_cam.compositor = null
	queue_free()





const P_SHADER_NOCOPY: = "\nshader_type canvas_item;\nrender_mode unshaded, blend_premul_alpha;\nuniform sampler2D glow_tex : filter_linear;\nuniform float k_scene = 0.77647;               // VSRO v3: the scene x 198/255\nuniform float k_glow = 0.75294;                // the glow x 192/255\nvoid fragment() {\n\tvec3 g = texture(glow_tex, SCREEN_UV).rgb;\n\tCOLOR = vec4(g * k_glow, 1.0 - k_scene);\n}\n"










static var p_nocopy: = true

func p_set_nocopy(on: bool) -> void :
	p_nocopy = on
	if _rect != null and _rect.material is ShaderMaterial:
		(_rect.material as ShaderMaterial).shader.code = P_SHADER_NOCOPY if on else SHADER
