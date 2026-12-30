extends MeshInstance3D

const LIFE: = 0.25
var _t: = 0.0
static var _mat: StandardMaterial3D
static var _mesh: QuadMesh

func _ready() -> void :
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_mat.albedo_color = Color(1.0, 0.75, 0.35, 1.0)
		_mat.no_depth_test = true
		var tex: = load("res://assets/fx/hit_flash.png") if ResourceLoader.exists("res://assets/fx/hit_flash.png") else null
		if tex:
			_mat.albedo_texture = tex
		_mesh = QuadMesh.new()
		_mesh.size = Vector2(1.6, 1.6)
	mesh = _mesh
	material_override = _mat
	cast_shadow = SHADOW_CASTING_SETTING_OFF

func _process(dt: float) -> void :
	_t += dt
	var k: = _t / LIFE
	scale = Vector3.ONE * (0.6 + k)
	transparency = k
	if _t >= LIFE:
		queue_free()
