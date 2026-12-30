extends "res://scripts/ui/login/char_preview.gd"













const AV_SLOTS: = ["avatarDress", "avatarHat", "avatarAttach"]
const MatFixT: = preload("res://scripts/matfix.gd")

var base_style: = ""
var base_eq: = {}
var base_plus: = {}
var base_hwan: = false
var tried: = {}
var devil_on: = false
var pet_key: = ""
var pet: Node3D = null
var p_yaw: = 0.0
var _pc: = Vector3.ZERO
var _pet_seq: = 0
var _pet_row: = {}


func setup_from(main) -> bool:
	var se = main.get("self_ent") if main != null else null
	var c = se.chr if se != null and is_instance_valid(se) and se.get("chr") != null else null
	if c == null:
		return false
	base_style = str(c.style)
	base_eq = {}
	for slot in c._equipped:
		var s: = str(slot)
		if s.begins_with("job_") or s.begins_with("devil_"):
			continue
		base_eq[s] = str(c._equipped[slot])
	base_plus = (c._plus as Dictionary).duplicate()
	base_hwan = bool(c.get("hwan_hair"))
	return true

func female() -> bool:
	return base_style.contains("woman")


static func kind_of(d: Dictionary) -> String:
	var t: = str(d.get("type", ""))
	var s: = str(d.get("slot", ""))
	if s == "avatarDevil" or t == "devil":
		return "devil"
	if t == "avatar" and AV_SLOTS.has(s):
		return "avatar"
	if t == "petScroll" or t.begins_with("growthPet"):
		return "pet"
	return ""

static func modelmap() -> Dictionary:
	return load("res://scripts/entity.gd").modelmap()

static func pet_model(item_id: String, d: Dictionary) -> String:
	var mm: = modelmap()
	for k in [str(d.get("previewModel", "")), str(d.get("petModel", ""))]:
		if k != "" and mm.has(k):
			return k
	var base: = str(d.get("petId", d.get("growthPetId", "")))
	if base == "" or base == "<null>":
		base = item_id.trim_prefix("gift_").trim_suffix("_scroll").trim_suffix("_flute")
	for k in [base, "p_" + base.trim_prefix("pet_") + "_01", base + "_1"]:
		if mm.has(k):
			return k
	return ""


func try_item(item_id: String, d: Dictionary) -> bool:
	match kind_of(d):
		"avatar":
			tried[str(d.get("slot", ""))] = item_id
			pet_key = ""
		"devil":
			devil_on = true
			pet_key = ""
		"pet":
			var k: = pet_model(item_id, d)
			if k == "":
				return false
			pet_key = k
		_:
			return false
	refresh()
	return true

func reset() -> void :
	tried.clear()
	devil_on = false
	pet_key = ""
	p_yaw = 0.0
	refresh()

func refresh() -> void :
	if base_style == "":
		return
	var eq: = base_eq.duplicate()
	for s in tried:
		eq[s] = tried[s]
	var dv: Array = load("res://scripts/devil.gd").look_parts(female(), "red", 3) if devil_on else []
	yaw_deg = 0.0
	if str(_pet_row.get("key", "")) != pet_key:
		_p_set_pet()
	set_look(base_style, eq, base_plus, dv, base_hwan)


func turn(deg: float) -> void :
	p_yaw = wrapf(p_yaw + deg, -180.0, 180.0)
	if chr != null and not busy:
		_p_apply_yaw()
		_render()

func _p_apply_yaw() -> void :
	var b: = Basis(Vector3.UP, deg_to_rad(p_yaw))
	holder.transform = Transform3D(b, _pc - b * _pc)

func _p_set_pet() -> void :
	_pet_seq += 1
	var seq: = _pet_seq
	if pet != null and is_instance_valid(pet):
		pet.queue_free()
	pet = null
	_pet_row = {"key": pet_key}
	if pet_key == "":
		_p_reframe()
		return
	var row: Dictionary = modelmap().get(pet_key, {})
	var path: = "res://assets/models/%s.glb" % str(row.get("file", pet_key))
	if not ResourceLoader.exists(path):
		push_warning("JOBSRO mall try-on: no pet model %s" % path)
		return
	ResourceLoader.load_threaded_request(path)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		if seq != _pet_seq or not is_inside_tree():
			return
	var ps = ResourceLoader.load_threaded_get(path)
	if seq != _pet_seq or not is_inside_tree() or not (ps is PackedScene):
		return
	var n: Node3D = ps.instantiate()
	MatFixT.apply(n, 1.0)
	var sc: = float(row.get("scale", 0.15))
	n.scale = Vector3.ONE * sc
	n.position = Vector3(0.0, float(row.get("liftNative", 0.0)) * sc, 0.0)
	n.rotation.y = deg_to_rad(-30.0)
	holder.add_child(n)
	pet = n
	var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
	if ap != null:
		var clip: = _p_idle_clip(ap)
		if clip != "":
			ap.play(clip)
			ap.seek(0.0, true)
			ap.pause()
	await get_tree().process_frame
	if seq != _pet_seq or not is_inside_tree():
		return
	_p_reframe()

static func _p_idle_clip(ap: AnimationPlayer) -> String:
	var names: = ap.get_animation_list()
	for want in ["stand", "idle", "wait"]:
		for nm in names:
			if String(nm).to_lower().contains(want):
				return String(nm)
	return String(names[0]) if names.size() > 0 else ""

func _p_reframe() -> void :
	if chr != null and not busy:
		_frame(chr)
		_render()
		await get_tree().process_frame
		rendered.emit()


func _frame(c: Node3D) -> void :
	holder.transform = Transform3D.IDENTITY
	if pet == null or not is_instance_valid(pet):
		_pc = Vector3.ZERO
		c.visible = true
		super._frame(c)
		_p_apply_yaw()
		return
	if P_PET_ALONE:
		_p_frame_pet(c)
		return
	var sc: = c.scale
	c.scale = Vector3.ONE
	var lo: = Vector3(INF, INF, INF)
	var hi: = Vector3( - INF, - INF, - INF)
	var sk: Skeleton3D = c.get("skel")
	if sk != null and sk.get_bone_count() > 0:
		for i in sk.get_bone_count():
			var p: = (sk.global_transform * sk.get_bone_global_pose(i)).origin
			lo = lo.min(p)
			hi = hi.max(p)
	if not (hi.y - lo.y > 0.2 and hi.y - lo.y < 50.0):
		lo = Vector3(-0.3, 0.0, -0.3)
		hi = Vector3(0.3, 1.8, 0.3)
	var h: = hi.y - lo.y
	hi.y += h * 0.13
	if p306_hat_top:
		hi.y = maxf(hi.y, p306_mesh_top(c, lo.y, h))
	c.scale = sc
	h = hi.y - lo.y
	var pb: = _p_aabb(pet)
	pet.position.x += (hi.x + h * 0.12) - pb.position.x
	pet.position.z += - pb.get_center().z
	pb = _p_aabb(pet)
	var lo2: = lo.min(pb.position)
	var hi2: = hi.max(pb.end)
	lo2.y = minf(lo2.y, lo.y)
	_pc = Vector3((lo2.x + hi2.x) * 0.5, 0.0, 0.0)
	var rad: = 0.0
	for v in [Vector2(lo2.x, lo2.z), Vector2(hi2.x, lo2.z), Vector2(lo2.x, hi2.z), Vector2(hi2.x, hi2.z)]:
		rad = maxf(rad, (v - Vector2(_pc.x, _pc.z)).length())
	var hh: = hi2.y - lo2.y
	var cy: = lo2.y + hh * 0.5
	var aspect: = float(_size.x) / float(maxi(1, _size.y))
	var half_v: = deg_to_rad(cam.fov * 0.5)
	var half_w: = atan(tan(half_v) * aspect)
	var d: = (hh * (fill_v if fill_v > 0.0 else 0.6)) / tan(half_v)
	d = maxf(d, (rad * 1.06) / tan(half_w) + rad * 0.5)
	cam.position = Vector3(_pc.x, cy + hh * 0.04, d)
	cam.look_at(Vector3(_pc.x, cy, 0.0), Vector3.UP)
	_p_apply_yaw()



static func _p_aabb(n: Node3D) -> AABB:
	var sk: Skeleton3D = n.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk != null and sk.get_bone_count() > 1:
		var lo: = Vector3(INF, INF, INF)
		var hi: = Vector3( - INF, - INF, - INF)
		for i in sk.get_bone_count():
			var p: = (sk.global_transform * sk.get_bone_global_pose(i)).origin
			lo = lo.min(p)
			hi = hi.max(p)
		var size: = hi - lo
		if size.y > 0.05 and size.y < 50.0:
			var m: = maxf(size.y * 0.18, 0.08)
			lo.y = minf(lo.y, n.global_position.y)
			return AABB(lo - Vector3(m, 0.0, m), size + Vector3(m * 2.0, m, m * 2.0))
	return _p_mesh_aabb(n)

static func _p_mesh_aabb(n: Node3D) -> AABB:
	var bb: = AABB()
	var first: = true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: = mi as MeshInstance3D
		if m.mesh == null:
			continue
		var b: = m.global_transform * m.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	return bb if not first else AABB(n.global_position - Vector3(0.3, 0.0, 0.3), Vector3(0.6, 0.8, 0.6))


const P_PET_ALONE: = true

func _p_frame_pet(c: Node3D) -> void :
	c.visible = false
	pet.position.x = 0.0
	pet.position.z = 0.0
	var pb: = _p_aabb(pet)
	pet.position.x -= pb.get_center().x
	pet.position.z -= pb.get_center().z
	pb = _p_aabb(pet)
	_pc = Vector3.ZERO
	var rad: = maxf(pb.size.x, pb.size.z) * 0.5
	var hh: = maxf(pb.size.y, 0.2)
	var cy: = pb.position.y + hh * 0.5
	var aspect: = float(_size.x) / float(maxi(1, _size.y))
	var half_v: = deg_to_rad(cam.fov * 0.5)
	var half_w: = atan(tan(half_v) * aspect)
	var d: = maxf((hh * 0.75) / tan(half_v), (rad * 1.25) / tan(half_w) + rad * 0.5)
	cam.position = Vector3(0.0, cy + hh * 0.12, d)
	cam.look_at(Vector3(0.0, cy, 0.0), Vector3.UP)
	_p_apply_yaw()






var _bd: TextureRect = null

func set_backdrop(tex: Texture2D, region_px: Rect2) -> void :
	if vp == null or tex == null:
		return
	vp.transparent_bg = false
	for ch in vp.get_children():
		if ch is WorldEnvironment and (ch as WorldEnvironment).environment != null:
			var env: Environment = (ch as WorldEnvironment).environment
			env.background_mode = Environment.BG_CANVAS
			env.background_canvas_max_layer = 0
	if _bd == null:
		_bd = TextureRect.new()
		_bd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bd.stretch_mode = TextureRect.STRETCH_SCALE
		_bd.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		vp.add_child(_bd)
	var at: = AtlasTexture.new()
	at.atlas = tex
	at.region = region_px
	_bd.texture = at
	_bd.position = Vector2.ZERO
	_bd.size = Vector2(vp.size)

func set_render_size(px: Vector2i) -> void :
	super.set_render_size(px)
	if _bd != null and vp != null:
		_bd.size = Vector2(vp.size)
