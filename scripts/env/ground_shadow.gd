extends Node3D












const DATA: = "res://data/ground_shadow.json"
const TEX: = "res://assets/sky/shadowsphere.png"
const MAXN: = 10
const LIFT: = 0.02
const RESAMPLE: = 0.25
const PICK_S: = 0.25
const KINDS: = ["player", "monster", "npc", "pet"]

var main: Node
var on: = false
var _bc: = {}
var _mat: StandardMaterial3D
var _slots: Array = []
var _pick: Array = []
var _acc: = 0.0

func setup(m: Node) -> void :
	main = m
	name = "GroundShadow"
	var j = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	if j is Dictionary:
		var b: Dictionary = j.get("BCRadius", {})
		for k in b:
			_bc[k] = float((b[k] as Dictionary).get("BCRadius", 4))
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(0, 0, 0, 168.0 / 255.0)
	_mat.albedo_texture = load(TEX) if ResourceLoader.exists(TEX) else null
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_mat.disable_fog = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for i in MAXN:
		var mi: = MeshInstance3D.new()
		var im: = ImmediateMesh.new()
		mi.mesh = im
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_slots.append({"mi": mi, "im": im, "at": Vector3(INF, 0, INF), "size": 0.0, "id": 0})
	set_process(false)

func set_enabled(v: bool) -> void :
	on = v
	set_process(v)
	if not v:
		for s in _slots:
			(s.mi as MeshInstance3D).visible = false
			s.id = 0

func _width(e: Node) -> float:
	var r: = float(_bc.get(str(e.get("model_key")).to_upper(), 4.0))
	return (r + 5.0) * 0.15

func _process(dt: float) -> void :
	if main == null:
		return
	_acc += dt
	if _acc >= PICK_S:
		_acc = 0.0
		_choose()
	var terrain = main.get("terrain")
	for i in MAXN:
		var s: Dictionary = _slots[i]
		var mi: MeshInstance3D = s.mi
		var e = _pick[i] if i < _pick.size() else null
		if e == null or not is_instance_valid(e) or not (e as Node3D).is_visible_in_tree():
			mi.visible = false
			s.id = 0
			continue
		var p: Vector3 = (e as Node3D).global_position
		var w: = _width(e)
		var id: = (e as Node).get_instance_id()
		if id != s.id or w != s.size or Vector2(p.x - s.at.x, p.z - s.at.z).length() > RESAMPLE:
			s.id = id
			s.size = w
			s.at = p
			_build(s.im, p, w, terrain)
		mi.global_position = Vector3(p.x - s.at.x, 0.0, p.z - s.at.z)
		mi.visible = true


func _build(im: ImmediateMesh, p: Vector3, w: float, terrain) -> void :
	var h: = w * 0.5
	var v: Array = []
	for r in 3:
		for c in 3:
			var x: = p.x - h + c * h
			var z: = p.z - h + r * h
			var y: float = (terrain.height_at(x, - z) if terrain != null else p.y) + LIFT
			v.append(Vector3(x, y, z))
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in 2:
		for c in 2:
			var a: = r * 3 + c
			for k in [a, a + 1, a + 4, a, a + 4, a + 3]:
				im.surface_set_uv(Vector2(float(k % 3) * 0.5, float(k / 3) * 0.5))
				im.surface_add_vertex(v[k])
	im.surface_end()

func _choose() -> void :
	var cam: = get_viewport().get_camera_3d() if get_viewport() else null
	var self_ent = main.get("self_ent")
	var ents = main.get("ents")
	var c: = cam.global_position if cam != null else Vector3.ZERO
	var cand: Array = []
	if ents is Dictionary:
		for id in ents:
			var e = ents[id]
			if e == null or not is_instance_valid(e) or e == self_ent:
				continue
			if not (str(e.get("kind")) in KINDS) or not (e as Node3D).is_visible_in_tree():
				continue
			if bool(e.get("p398_lite")):
				continue
			cand.append([(e as Node3D).global_position.distance_squared_to(c), e])
	cand.sort_custom( func(a, b): return a[0] < b[0])
	_pick.clear()
	if self_ent != null and is_instance_valid(self_ent) and (self_ent as Node3D).is_visible_in_tree():
		_pick.append(self_ent)
	for x in cand:
		if _pick.size() >= MAXN:
			break
		_pick.append(x[1])
