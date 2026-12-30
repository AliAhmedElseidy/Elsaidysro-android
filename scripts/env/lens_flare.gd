extends CanvasLayer









const DATA: = "res://data/lens_flare.json"
const REF_W: = 1024.0

var enabled: = false
var _els: Array = []
var _ci: Control
var _sun: = Vector2(-1000000000.0, -1000000000.0)
var _vs: = Vector2.ZERO
var _shown: = false

func _ready() -> void :
	layer = -1
	var j = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	if j is Dictionary:
		for e in j.get("elements", []):
			var sz: = float(e.get("size", 0.0))
			var path: = "res://assets/sky/%s.png" % str(e.get("texture", ""))
			if sz <= 0.0 or not ResourceLoader.exists(path):
				continue
			_els.append([load(path), sz, float(e.get("t", 0.0)), clampf(float(e.get("alpha", 0)) / 255.0, 0.0, 1.0)])
	_ci = Control.new()
	_ci.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ci.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat: = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_ci.material = mat
	_ci.visible = false
	_ci.draw.connect(_draw_flare)
	add_child(_ci)
	set_process(false)

func set_enabled(v: bool) -> void :
	enabled = v
	set_process(v)
	if not v:
		_hide()

func _hide() -> void :
	if _shown:
		_shown = false
		_ci.visible = false

func _process(_dt: float) -> void :
	var env = SroEnvController.current
	var cam: = get_viewport().get_camera_3d() if get_viewport() else null
	if env == null or cam == null or not bool(env.sun_visible):
		_hide()
		return
	var sp: Vector3 = env.sun_pos
	var wp: = cam.global_position + Vector3(sp.x, sp.y, - sp.z) * 100.0
	if cam.is_position_behind(wp):
		_hide()
		return
	var vs: = get_viewport().get_visible_rect().size
	var s: = cam.unproject_position(wp)
	if s.x < 0.0 or s.y < 0.0 or s.x > vs.x or s.y > vs.y:
		_hide()
		return
	var f: float = load("res://scripts/env/sun_occl.gd").factor(self, cam, sp)
	if f <= 0.002:
		_hide()
		_p21x_f = 0.0
		return
	if not _shown:
		_shown = true
		_ci.visible = true
	elif s.distance_squared_to(_sun) < 0.25 and vs == _vs and absf(f - _p21x_f) < 0.01:
		return
	_p21x_f = f
	_sun = s
	_vs = vs
	_ci.queue_redraw()

func _draw_flare() -> void :
	var c: = _vs * 0.5
	var k: = _vs.x / REF_W
	for e in _els:
		var px: float = float(e[1]) * k
		var p: Vector2 = _sun + (c - _sun) * float(e[2])
		_ci.draw_texture_rect(e[0], Rect2(p - Vector2(px, px) * 0.5, Vector2(px, px)), false, Color(1, 1, 1, float(e[3]) * _p21x_f))

var _p21x_f: = 1.0
