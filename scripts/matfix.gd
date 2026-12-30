extends RefCounted





static var _done: = {}



static var _keep: Array = []

static func apply(root: Node, roughness: float) -> void :
	var p223_glb: = root.scene_file_path.trim_prefix("res://assets/")
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: = mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat: = m.mesh.surface_get_material(i)
			if mat is BaseMaterial3D and not _done.has(mat.get_instance_id()):
				p_done_prune()
				_done[mat.get_instance_id()] = true
				_p21d_keep(mat)
				mat.metallic = 0.0
				mat.metallic_specular = 0.5
				mat.roughness = roughness

				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				if roughness >= 1.0:
					p220_original_light(mat)
					p223_bmt(mat, p223_glb)





static var _p21d_sig: = {}

static func _p21d_keep(mat: BaseMaterial3D) -> void :
	if p21e_old_keep:
		var full: Material = mat.duplicate()
		full.get_rid()
		_keep.append(full)
		return
	var sig: String = load("res://scripts/statics.gd")._sig(mat)
	if _p21d_sig.has(sig):
		return
	_p21d_sig[sig] = true
	var keep: BaseMaterial3D = mat.duplicate()
	for t in BaseMaterial3D.TEXTURE_MAX:
		keep.set_texture(t, null)
	keep.get_rid()
	_keep.append(keep)


static var p21e_old_keep: = false








const P220_DIFFUSE_X2: = 0.588 * 2.0

static func p220_original_light(mat: BaseMaterial3D) -> void :
	if not mat.has_meta("p324_orig"):
		mat.set_meta("p324_orig", [mat.shading_mode, mat.diffuse_mode, mat.specular_mode, mat.albedo_color])
	_p324_mx.lock()
	p324_mats.append(weakref(mat))
	if p324_mats.size() % 2048 == 0:
		p324_mats = p324_mats.filter( func(w): return w.get_ref() != null)
	_p324_mx.unlock()
	p324_one(mat)

static func p324_one(mat: BaseMaterial3D) -> void :
	if not p220_on:
		var o: Array = mat.get_meta("p324_orig")
		mat.shading_mode = o[0]
		mat.diffuse_mode = o[1]
		mat.specular_mode = o[2]
		mat.albedo_color = o[3]
		return
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var a: = mat.albedo_color.a
	var p296_k: = 1.0 if p296_gamma else P220_DIFFUSE_X2
	mat.albedo_color = Color(p296_k, p296_k, p296_k, a)






static var _p223: Dictionary = {}
static var _p223_loaded: = false
static var _p223_mx: = Mutex.new()

static func p223_bmt(mat: BaseMaterial3D, glb: String) -> void :
	_p223_mx.lock()
	if not _p223_loaded:
		_p223_loaded = true
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/bmt_flags.json"))
		if j is Dictionary and j.get("flags") is Dictionary:
			_p223 = j.flags
	_p223_mx.unlock()
	if glb == "" or not p223_on:
		return
	var v = _p223.get(glb + "|" + mat.resource_name)
	if v == null:
		return
	var bits: = int(v)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED if (bits & 1) != 0 else BaseMaterial3D.CULL_BACK
	if (bits & 2) != 0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 128.0 / 255.0
	elif mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED



static var p223_on: = false


static var p296_gamma: = true



static var p220_on: = true
static var p324_mats: Array = []
static var _p324_mx: = Mutex.new()

static func p324_refresh() -> int:
	_p324_mx.lock()
	var live: Array = p324_mats.filter( func(w): return w.get_ref() is BaseMaterial3D)
	p324_mats = live.duplicate()
	_p324_mx.unlock()
	for w in live:
		var m = w.get_ref()
		if m is BaseMaterial3D:
			p324_one(m)
	return live.size()


static func p_done_prune() -> void :
	if _done.size() < 4096:
		return
	for k in _done.keys():
		if not is_instance_id_valid(int(k)):
			_done.erase(k)
