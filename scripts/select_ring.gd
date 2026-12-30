extends Node3D









var size_u: = 24.0 * 0.15
const GRID: = 5
const LIFT: = 0.03
const RESAMPLE: = 0.25
const TEX: = {"monster": "res://assets/ui/select/select_04.png", "player": "res://assets/ui/select/select_03.png", 
	"other": "res://assets/ui/select/select_02.png"}
const ORANGE_KINDS: = ["monster", "pet", "growth_pet", "cos", "horse", "transport", "mount"]

var main: Node
var _mi: MeshInstance3D
var _im: ImmediateMesh
var _mats: = {}
var _at: = Vector3(INF, 0, INF)
var _id: = -1
var _cls: = ""

func setup(m: Node) -> void :
	main = m
	name = "SelectRing"
	_im = ImmediateMesh.new()
	_mi = MeshInstance3D.new()
	_mi.mesh = _im
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.visible = false
	add_child(_mi)

func _mat(cls: String) -> StandardMaterial3D:
	if not _mats.has(cls):
		var mt: = StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_texture = load(TEX[cls]) if ResourceLoader.exists(TEX[cls]) else null
		mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mt.disable_fog = true
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mats[cls] = mt
	return _mats[cls]

static func class_of(kind: String) -> String:
	if kind in ORANGE_KINDS:
		return "monster"
	if kind == "player":
		return "player"
	return "other"

func _process(_dt: float) -> void :
	if main == null:
		return
	var tid: = int(main.get("target_id")) if main.get("target_id") != null else -1
	var ents = main.get("ents")
	var e = ents.get(tid) if tid >= 0 and ents is Dictionary else null
	if e == null or not is_instance_valid(e) or bool(e.get("dead")) or not (e as Node3D).is_visible_in_tree()\
	or str(e.get("kind")) == "ground_item":
		_mi.visible = false
		_id = -1
		return
	var cls: = class_of(str(e.get("kind")))
	if cls != _cls:
		_cls = cls
		_mi.material_override = _mat(cls)
	var p: Vector3 = (e as Node3D).global_position
	if tid != _id or Vector2(p.x - _at.x, p.z - _at.z).length() > RESAMPLE or absf(p.y - _at.y) > 0.3:
		_id = tid
		_at = p
		_build(p)
	_mi.global_position = Vector3(p.x - _at.x, 0.0, p.z - _at.z)
	_mi.visible = true



func _build(p: Vector3) -> void :
	var terrain = main.get("terrain")
	var h: = size_u * 0.5
	var step: = size_u / float(GRID - 1)
	var flat: = true
	if terrain != null and terrain.has_method("height_at"):
		flat = absf(float(terrain.height_at(p.x, - p.z)) - p.y) > 0.5
	var v: Array = []
	for r in GRID:
		for c in GRID:
			var x: = p.x - h + c * step
			var z: = p.z - h + r * step
			var y: float = p.y if flat else float(terrain.height_at(x, - z))
			v.append(Vector3(x, y + LIFT, z))
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in GRID - 1:
		for c in GRID - 1:
			var a: = r * GRID + c
			for k in [a, a + 1, a + GRID + 1, a, a + GRID + 1, a + GRID]:
				_im.surface_set_uv(Vector2(float(k % GRID) / float(GRID - 1), float(k / GRID) / float(GRID - 1)))
				_im.surface_add_vertex(v[k])
	_im.surface_end()
