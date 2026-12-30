class_name FxModel
extends RefCounted













const MODEL_SCALE: = 0.15

static var _scenes: = {}
static var _pool: = {}

static func res_path(p: String) -> String:
	return p if p.begins_with("res://") else "res://assets/" + p

static func scene(p: String) -> PackedScene:
	var rp: = res_path(p)
	if _scenes.has(rp):
		return _scenes[rp]
	var ps: PackedScene = load(rp) if ResourceLoader.exists(rp) else null
	if ps == null:
		push_warning("[fx] missing projectile model " + rp)
	_scenes[rp] = ps
	return ps



static func spawn(p: String, parent: Node3D) -> Node3D:
	if p == "" or parent == null:
		return null
	var rp: = res_path(p)
	var c: Node3D = null
	var pool: Array = _pool.get(rp, [])
	while not pool.is_empty() and c == null:
		var x = pool.pop_back()
		if is_instance_valid(x):
			c = x
	if c == null:
		c = _build(rp)
		if c == null:
			return null
	parent.add_child(c)
	var a: = parent.global_transform.basis.y.length()
	var s: = MODEL_SCALE / (a if a > 1e-06 else 1.0)
	var animated: bool = c.get_meta("animated", false)
	c.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(s, s, s)) if animated else Basis.from_scale(Vector3(s, s, - s)), Vector3.ZERO)
	if animated:
		var ap: AnimationPlayer = c.get_meta("ap")
		var clip: String = c.get_meta("clip")
		if ap and clip != "":
			ap.play(clip)
			ap.seek(0.0, true)
	c.visible = true
	return c

static func release(c: Node3D) -> void :
	if c == null or not is_instance_valid(c):
		return
	if c.get_meta("animated", false):
		var ap: AnimationPlayer = c.get_meta("ap")
		if ap:
			ap.stop()
	var par: = c.get_parent()
	if par:
		par.remove_child(c)
	var rp: String = c.get_meta("path", "")
	var pool: Array = _pool.get(rp, [])
	if pool.size() < 16:
		pool.append(c)
		_pool[rp] = pool
	else:
		c.free()

static func _build(rp: String) -> Node3D:
	var ps: = scene(rp)
	if ps == null:
		return null
	var inst: = ps.instantiate()
	var ap: = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var c: = Node3D.new()
	c.name = "fx_proj_" + rp.get_file().get_basename()
	c.set_meta("path", rp)
	if ap and ap.get_animation_list().size() > 0:


		var clip: = ""
		for n in ap.get_animation_list():
			if String(n).ends_with("fly"):
				clip = n
				break
		if clip == "":
			clip = ap.get_animation_list()[0]
		ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		c.add_child(inst)
		c.set_meta("animated", true)
		c.set_meta("ap", ap)
		c.set_meta("clip", clip)
		_no_shadow(inst)
		return c

	var src: MeshInstance3D = null
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh and (mi as MeshInstance3D).mesh.get_surface_count() > 0:
			src = mi
			break
	if src == null:
		inst.free()
		c.free()
		return null
	var m: = MeshInstance3D.new()
	m.mesh = src.mesh
	m.transform = src.transform
	for s in src.get_surface_override_material_count():
		m.set_surface_override_material(s, src.get_surface_override_material(s))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(m)
	c.set_meta("animated", false)
	inst.free()
	return c

static func _no_shadow(n: Node) -> void :
	for mi in n.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF




static func p_release_all() -> int:
	var n: = 0
	for rp in _pool:
		for x in _pool[rp]:
			if is_instance_valid(x) and (x as Node).get_parent() == null:
				(x as Node).free()
				n += 1
	_pool.clear()
	_scenes.clear()
	return n
