extends Node









const LAYER: = 1 << 19


static var k_fill: = 0.18
static var k_key: = 0.3
static var k_rim: = 0.16
static var on: = true
const KEY_CAM: = Vector3(-0.4, 0.85, 0.5)
const RIM_CAM: = Vector3(0.55, 0.35, -0.8)
const L_DAY: = 1.0

var main: Node = null
var _lights: Array = []
var _t: = 0.0
var scale_now: = 1.0

static func mark(n: Node) -> void :
	if n == null or not is_instance_valid(n):
		return
	for vi in n.find_children("*", "VisualInstance3D", true, false):
		(vi as VisualInstance3D).layers |= LAYER

func _ready() -> void :
	name = "PlayerLight"
	for spec in [[KEY_CAM, k_key], [RIM_CAM, k_rim], [Vector3(0, 0.2, 1), k_fill]]:
		var l: = DirectionalLight3D.new()
		l.light_cull_mask = LAYER
		l.shadow_enabled = false
		l.light_specular = 0.0
		l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		l.light_bake_mode = Light3D.BAKE_DISABLED
		add_child(l)
		_lights.append([l, spec[0], spec[1]])
	_apply(true)


func level() -> float:
	if main == null:
		return 1.0
	var we: Environment = main.get("world_env")
	var sun: DirectionalLight3D = main.get("sun")
	var a: = 0.0
	if we != null:
		var c: = we.ambient_light_color.srgb_to_linear()
		a = (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) * we.ambient_light_energy
	var s: = 0.0
	if sun != null and sun.visible:
		var c2: = sun.light_color.srgb_to_linear()
		s = (0.299 * c2.r + 0.587 * c2.g + 0.114 * c2.b) * sun.light_energy
	return (a + s) / maxf(0.0001, l_day_ref)

static var l_day_ref: = 0.866

func _process(dt: float) -> void :
	_t += dt
	_apply(_t >= 0.5)

func _apply(rescale: bool) -> void :
	if rescale:
		_t = 0.0
		var lv: = clampf(level() / L_DAY, 0.0, 1.0)
		scale_now = lv if on else 0.0


		var FX2E = load("res://scripts/fx2/fx2_effect.gd")
		if absf(lv - _soft_lv) > 0.02:
			_soft_lv = lv
			FX2E.set_soft(FX2E.soft_mode, FX2E.SOFT_BG * lv)
	var cam: = get_viewport().get_camera_3d() if is_inside_tree() else null
	for e in _lights:
		var l: DirectionalLight3D = e[0]
		l.light_energy = float(e[2]) * scale_now
		l.visible = l.light_energy > 0.001
		if cam != null:
			var d: Vector3 = cam.global_transform.basis * (e[1] as Vector3).normalized()
			l.basis = Basis.looking_at( - d, Vector3.UP if absf(d.y) < 0.999 else Vector3.RIGHT)
var _soft_lv: = -1.0
