extends RefCounted











const PROP: = "res://assets/models/stall/cj_store.glb"
const PROP_SCALE: = 0.15
const TINT: = [Color("#ffffff"), Color("#e05050"), Color("#e09040"), Color("#e0d060"), Color("#60c060"), 
	Color("#5080d0"), Color("#9060c0"), Color("#404040")]
const META: = &"stall_prop"

static var _ps: PackedScene = null

static func sync(e: Node3D, stall, instant: = false) -> void :
	if e == null or not is_instance_valid(e):
		return
	if bool(e.get("p398_lite")):
		return
	var chr = e.get("chr")
	var an = e.get("anim")
	if stall is Dictionary:
		var host: Node3D = chr if chr is Node3D else e
		var prop: Node3D = e.get_meta(META) if e.has_meta(META) else null
		if prop == null or not is_instance_valid(prop):
			var p28_ps: PackedScene = p28_model(e)
			if p28_ps == null:
				return
			prop = p28_ps.instantiate() as Node3D
			prop.name = "StallProp"
			prop.scale = Vector3.ONE * PROP_SCALE
			host.add_child(prop)
			e.set_meta(META, prop)
		pass
		if an != null and an.has_method("set_stalling"):
			an.set_stalling(true, instant)
	else:
		if e.has_meta(META):
			var p = e.get_meta(META)
			if p is Node and is_instance_valid(p):
				(p as Node).queue_free()
			e.remove_meta(META)
		if an != null and an.has_method("set_stalling"):
			an.set_stalling(false)

static func is_stalling(e: Node3D) -> bool:
	return e != null and is_instance_valid(e) and e.has_meta(META)

static func _tint(prop: Node3D, idx: int) -> void :
	var col: Color = TINT[clampi(idx, 0, TINT.size() - 1)]
	for mi in prop.find_children("*", "MeshInstance3D", true, false):
		var m: = mi as MeshInstance3D
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var src: = m.get_surface_override_material(s)
			if src == null:
				src = m.mesh.surface_get_material(s)
			if src is BaseMaterial3D:
				var own: BaseMaterial3D = src if src.has_meta(&"stall_own") else (src.duplicate() as BaseMaterial3D)
				own.set_meta(&"stall_own", true)
				if not own.has_meta(&"stall_base"):
					own.set_meta(&"stall_base", (src as BaseMaterial3D).albedo_color)
				own.albedo_color = (own.get_meta(&"stall_base") as Color) * col
				m.set_surface_override_material(s, own)



const P28_EURO: = "res://assets/models/stall/euro_streetstall01.glb"
static var _p28_euro: PackedScene = null

static func p28_model(e: Node3D) -> PackedScene:
	if str(e.get("model_key")).begins_with("europe") and ResourceLoader.exists(P28_EURO):
		if _p28_euro == null:
			_p28_euro = load(P28_EURO)
		return _p28_euro
	if _ps == null and ResourceLoader.exists(PROP):
		_ps = load(PROP)
	return _ps
