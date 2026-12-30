class_name FxTrail
extends MeshInstance3D






const STEP_MS: = 1000.0 / 120.0
static var _mats: = {}

var a: Node3D
var b: Node3D
var active_ms: = 800.0
var length_ms: = 200.0
var color: = Color(1, 1, 1, 1)
var _t: = 0.0
var _acc: = 0.0
var _pa: Array = []
var _pb: Array = []
var _last_a = null
var _last_b = null
var _cap: = 8
var _im: ImmediateMesh

static func start(start_node: Node3D, end_node: Node3D, texture_path: String, rgba: Array, active: float, length: float, op: = "ONE") -> FxTrail:
	if start_node == null or end_node == null or not start_node.is_inside_tree():
		return null
	var tr: = FxTrail.new()
	tr.a = start_node
	tr.b = end_node
	tr.active_ms = active
	tr.length_ms = maxf(60.0, length)
	tr._cap = clampi(int(ceil(tr.length_ms / STEP_MS)), 8, 48)
	tr.color = Color(float(rgba[0]) / 255.0, float(rgba[1]) / 255.0, float(rgba[2]) / 255.0, float(rgba[3] if rgba.size() > 3 else 255) / 255.0)
	if p254_on and rgba.size() > 3:

		tr.color = Color(float(rgba[1]) / 255.0, float(rgba[2]) / 255.0, float(rgba[3]) / 255.0, float(rgba[0]) / 255.0)
	tr.top_level = true
	tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tr._im = ImmediateMesh.new()
	tr.mesh = tr._im
	tr.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000))
	tr.material_override = _mat(texture_path, op)
	SkillFx.world_parent(start_node).add_child(tr)
	return tr


static func warm_material(op: String, tex: = "") -> ShaderMaterial:
	return _mat(tex, op)

static func _mat(tex: String, op: String) -> ShaderMaterial:
	var k: = tex + "|" + op
	if _mats.has(k):
		return _mats[k]
	var res: = {"src_blend": "SRCALPHA", "dst_blend": "INVSRCALPHA" if op == "INVSRCALPHA" else "ONE", 
		"color_op": {"op": "MODULATE", "arg1": "TEXTURE", "arg2": "DIFFUSE"}, 
		"alpha_op": {"op": "MODULATE", "arg1": "TEXTURE", "arg2": "DIFFUSE"}, "backface": 1}
	if op != "INVSRCALPHA" and op != "SA_ONE":
		res.src_blend = "ONE"


	var m: = FxMat.material(res, "", FxMat.View.RIBBON, false)
	m = m.duplicate()
	m.set_shader_parameter("tex", load(tex) if ResourceLoader.exists(tex) else FxMat.white())
	_mats[k] = m
	return m

func _process(dt: float) -> void :
	var now: = dt * 1000.0
	_t += now
	if not is_instance_valid(a) or not is_instance_valid(b) or _t > active_ms + (length_ms + 50.0 if p256_on else 200.0):
		queue_free()
		return
	var pa: = a.global_position
	var pb: = b.global_position
	if _t <= active_ms:
		_acc += now
		while _acc >= STEP_MS:
			_acc -= STEP_MS
			var f: = 1.0 - _acc / maxf(1.0, now)
			_pa.append(pa if _last_a == null else (_last_a as Vector3).lerp(pa, clampf(f, 0.0, 1.0)))
			_pb.append(pb if _last_b == null else (_last_b as Vector3).lerp(pb, clampf(f, 0.0, 1.0)))
			if _pa.size() > _cap:
				_pa.pop_front()
				_pb.pop_front()
	elif p256_on:

		var keep: = int(ceil(maxf(0.0, length_ms - (_t - active_ms)) / STEP_MS))
		while _pa.size() > maxi(keep, 0):
			_pa.pop_front()
			_pb.pop_front()
	elif _pa.size() > 1:
		_pa.pop_front()
		_pb.pop_front()
	_last_a = pa
	_last_b = pb
	_im.clear_surfaces()
	var v: = _pa.size()
	if v < 2:
		return
	var fade: = 1.0 if (_t <= active_ms or p256_on) else 1.0 - (_t - active_ms) / 200.0
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for e in v:
		var u: = float(e) / (v - 1)
		var c: = Color(color.r, color.g, color.b, color.a * u * fade)
		_im.surface_set_color(c)
		_im.surface_set_uv(Vector2(u, 0))
		_im.surface_add_vertex(_pa[e])
		_im.surface_set_color(c)
		_im.surface_set_uv(Vector2(u, 1))
		_im.surface_add_vertex(_pb[e])
	_im.surface_end()


static var p254_on: = true


static var p256_on: = true
