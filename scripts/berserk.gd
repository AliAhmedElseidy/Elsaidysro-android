extends Node





























signal changed

const MHW_TEXT: = {"err.hwan.not_ready": "The Berserk gauge is not full.", "err.hwan.active": "Berserk is already active."}


const FX_KEEP: = "fx/effects/system/system_hwan2_keep.json"
const FX_KEEP_S: = "fx/effects/system/system_hwan2_keep_s.json"
const FX_KEEP_S01: = "fx/effects/system/system_hwan2_keep_s_01.json"
const FX_ON: = "fx/effects/system/system_hwan2_motion.json"
const FX_OFF: = "fx/effects/system/system_hwan2_disappear.json"
const FX_HIT: = "fx/effects/hiteffect/hit_4_hwan2mode.json"
const GLOW_TEX: = "res://assets/fx/textures/n-light-02red.png"
const LIMBS: = ["Bip01 L UpperArm", "Bip01 R UpperArm", "Bip01 L HandMid", "Bip01 R Finger2", "Bip01 L Calf", "Bip01 R Calf"]
const NEAR_U: = 45.0
const MAX_REMOTE: = 10
const SCALE: = 1.2
const GLOW_U: = 3.0
const DRAIN_MS: = 60000.0
const HAIR_DIR: = "res://assets/characters/hwan_hair_%s/"



static var hair_scale: = Vector3(1.5, 1.5, 1.5)

static var instance: Node = null
static var force_hair: = false
static var self_limbs: = true

var main: Node = null

var count: = 0
var max_n: = 5
var on: = false
var until: = 0.0
var _last_on: = false

var on_ids: = {}
var views: = {}
var sent: Array = []
var sys_lines: Array = []
var sys_hook: = Callable()
var _timer: Timer
var _following: = 0
var _want_self: = -1

static var _glow_mesh: QuadMesh
static var _glow_mat: StandardMaterial3D
static var _hair_static: = {}
static var _hair_anim: = {}

class View:
	var ent: WeakRef
	var handles: Array = []
	var glow: Node3D
	var holder: Node3D
	var head_ba: Node3D
	var has_hair: = false
	var scaled: = false
	var base_scale: = Vector3.ONE
	var is_self: = false
	var hair_rel = null
	var anchors: Array = []
	var tinted: Array = []

func _ready() -> void :
	instance = self
	_timer = Timer.new()
	_timer.wait_time = 2.0
	_timer.timeout.connect(reconcile)
	add_child(_timer)
	set_process(false)

func _exit_tree() -> void :
	if instance == self:
		instance = null


func self_id() -> int:
	if _want_self >= 0:
		return _want_self
	return int(main.self_id) if main != null and main.get("self_id") != null else -1

func ready_to_fire() -> bool:
	return not on and count >= max_n


func left_ms() -> float:
	if not on or until <= 0.0:
		return 0.0
	var net: = _net()
	var now: float = net.server_now() if net != null and float(net.server_time0) > 0.0 else Time.get_unix_time_from_system() * 1000.0
	return maxf(0.0, until - now)


func set_state(d: Dictionary, from_snapshot: = false) -> void :
	var c = _first(d, ["count", "remainHwanCount", "hwanCount"])
	if c != null and str(c).is_valid_float():
		count = int(float(c))
	var m = _first(d, ["max", "hwanMax"])
	if m != null and float(m) > 0.0:
		max_n = int(m)
	var o = _first(d, ["on", "hwanOn"])
	if o != null:
		on = bool(o)
	var u = _first(d, ["until", "hwanUntil"])
	if u != null:
		until = float(u) if str(u).is_valid_float() else 0.0
	if not from_snapshot and on != _last_on:
		_sound("hwanchange" if on else "hwanreturn")
	if on != _last_on:
		var sid: = self_id()
		if sid >= 0:
			set_visual(sid, on)
	_last_on = on
	changed.emit()

static func _first(d: Dictionary, keys: Array):
	for k in keys:
		if d.has(k) and d[k] != null:
			return d[k]
	return null


func tap() -> void :
	if on:
		_sys(MHW_TEXT["err.hwan.active"])
		return
	if count < max_n:
		_sys(MHW_TEXT["err.hwan.not_ready"])
		return
	if Time.get_ticks_msec() - _p19r_tap_at < 2000:
		return
	_p19r_tap_at = Time.get_ticks_msec()
	_send("hwan.activate", {})


func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":

			for id in views.keys():
				_remove(id, false)
			on_ids.clear()
			var s = d.get("self")
			if s is Dictionary:


				_last_on = bool(_first(s, ["on", "hwanOn"]) if _first(s, ["on", "hwanOn"]) != null else on)
				set_state(s, true)
				_want_self = int(s.entityId) if s.get("entityId") != null else -1
				if on and _want_self >= 0:
					on_ids[_want_self] = true
				reconcile.call_deferred()
		"hwan.update":
			set_state(d, false)
		"combat.death":
			set_visual(int(d.get("id", -1)), false)
		"entity.hwan":
			var id: = int(d.get("id", -1))
			if id == self_id():
				set_state({"on": d.get("hwanOn")}, false)
			else:
				set_visual(id, bool(d.get("hwanOn", false)))
		"err":
			var key: = str(d.get("key", "")) if d.get("key") != null else ""
			if MHW_TEXT.has(key) and Time.get_ticks_msec() > _p19v_quiet_until:
				_sys(MHW_TEXT[key])

func _sys(text: String) -> void :
	sys_lines.append(text)
	if sys_hook.is_valid():
		sys_hook.call(text)
		return


	var ur = get_parent()
	if ur != null and ur.has_method("win"):
		var cw = ur.win("chat")
		if cw != null and cw.has_method("on_frame"):
			cw.on_frame("chat.recv", {"ch": "system", "text": text})

func _send(t: String, d: Dictionary) -> void :
	sent.append([t, d.duplicate()])
	var net: = _net()
	if net != null:
		net.send(t, d)

func _net() -> Node:
	return get_node_or_null("/root/Net") if is_inside_tree() else null

func _sound(name: String) -> void :
	var a: = SroAudio.instance
	if a == null:
		return
	if name.begins_with("bathwan"):
		a.hwan_hit(name == "bathwancrihit")
	else:
		a.hwan_change(name == "hwanchange")



static func entity_spawned(ent: Node3D, d: Dictionary) -> void :
	if instance == null or str(d.get("kind", "")) != "player" or not bool(d.get("hwanOn", false)):
		return
	instance.on_ids[int(d.id)] = true
	instance.reconcile.call_deferred()

static func entity_died(ent: Node3D) -> void :
	if instance != null and instance.on_ids.has(int(ent.id)):
		instance.set_visual(int(ent.id), false)


func set_visual(id: int, v: bool) -> void :
	var was: = on_ids.has(id)
	if v:
		on_ids[id] = true
		if not was:
			_remove(id, false)
			_apply(id, true)
	else:
		on_ids.erase(id)
		if was:
			_remove(id, true)
	reconcile()
	if v and not views.has(id):
		reconcile.call_deferred()

func _ent(id: int) -> Node3D:
	if main == null or not (main.get("ents") is Dictionary) or not main.ents.has(id):
		return null
	var e = main.ents[id]
	return e if is_instance_valid(e) and not e.is_queued_for_deletion() else null

func _allowed(id: int, e: Node3D) -> bool:
	var sid: = self_id()
	if id == sid:
		return true



	return e.chr != null and not bool(e.get("p398_lite")) and not bool(e.get("p398_hidden"))

static func _china(e: Node3D) -> bool:
	return e.chr != null and str(e.chr.style).begins_with("china")


func _apply(id: int, entering: bool) -> bool:
	var e: = _ent(id)
	if e == null or str(e.kind) != "player" or e.chr == null or e.chr.skel == null or not e.is_inside_tree():
		return false
	var sk: Skeleton3D = e.chr.skel
	if sk.find_bone("Bip01 Spine") < 0:
		return false
	if not _allowed(id, e):
		return false
	var is_self: = id == self_id()
	var v: = View.new()
	v.ent = weakref(e)
	v.is_self = is_self
	views[id] = v



	var spine: Node3D = SkillFx.attach(e, "Bip01 Spine")[0]


	_upright(v, e, spine, FX_KEEP)
	if self_limbs or not is_self:
		for b in (LIMBS if not no_limbs else []):
			var at: Array = SkillFx.attach(e, b)
			if at[0] != e:
				_upright(v, e, at[0], FX_KEEP_S01 if b.ends_with("Calf") else FX_KEEP_S)
	if entering:
		FxPlayer.play(FX_ON, SkillFx.attach(e, "Bip01")[0], {"loop": false, "duration_ms": 2000.0, "frame": FxPlayer.Frame.BONE, "fx2_group": "_berserk"})
	if _china(e) or force_hair:
		_hair_on(e, v, is_self)
	_tint_on(e, v)
	_grow(e, v, true)
	return true


func _remove(id: int, leaving: bool) -> void :
	var v: View = views.get(id)
	if v == null:
		return
	views.erase(id)
	for h in v.handles:
		h.stop()
	if is_instance_valid(v.glow):
		v.glow.queue_free()
	var e: Node3D = v.ent.get_ref()
	_hair_off(v, e)
	var alive: = e != null and is_instance_valid(e) and not e.is_queued_for_deletion()
	for pr in v.anchors:
		if is_instance_valid(pr[0]):
			(pr[0] as Node).queue_free()
	if alive:
		_tint_off(e)
	if v.scaled and alive:
		_grow(e, v, false)
	if leaving and alive and e.is_inside_tree():
		FxPlayer.play(FX_OFF, SkillFx.attach(e, "Bip01")[0], {"loop": false, "duration_ms": 1500.0, "frame": FxPlayer.Frame.BONE, "fx2_group": "_berserk"})


func reconcile() -> void :
	for id in on_ids.keys():
		var e: = _ent(id)
		if e == null:
			if main != null and main.get("ents") is Dictionary and main.ents.has(id):
				continue
			if id == _want_self and on:
				continue
			on_ids.erase(id)
			_remove(id, false)
			continue
		var v: View = views.get(id)
		if v != null and v.ent.get_ref() != e:
			_remove(id, false)
		if not views.has(id):
			_apply(id, false)
		elif id != self_id() and not _allowed(id, e):
			_remove(id, false)
	for id in views.keys():
		if not on_ids.has(id):
			_remove(id, false)
	if on_ids.is_empty():
		_timer.stop()
	elif _timer.is_stopped() and _timer.is_inside_tree():
		_timer.start()

func _fx(v: View, path: String, parent: Node3D, loop: bool, ms: float) -> void :
	var h: = FxPlayer.play(path, parent, {"loop": loop, "duration_ms": ms, "frame": FxPlayer.Frame.BONE, "fx2_group": "_berserk"})
	if h != null:
		v.handles.append(h)



const TRAIL_TEX: = "res://assets/fx/trails/mirage_texture_hwan.png"
static func attack_trail(e: Node3D, active_ms: float) -> void :
	if instance == null or e == null or not instance.on_ids.has(int(e.id)) or not instance.views.has(int(e.id)):
		return
	var a: = e.find_child("ai_start", true, false) as Node3D
	var b: = e.find_child("ai_end", true, false) as Node3D
	if a and b:
		FxTrail.start(a, b, TRAIL_TEX, [200, 255, 255, 255], active_ms, 160.0, "ONE")


func on_combat(d: Dictionary) -> void :
	var sid: = self_id()
	if int(d.get("src", -1)) != sid or not on_ids.has(sid):
		return
	var kind: = str(d.get("kind", ""))
	if kind == "heal" or kind == "dot" or bool(d.get("miss", false)) or bool(d.get("blocked", false)):
		return
	if not (float(d.get("dmg", 0) if d.get("dmg") != null else 0) > 0.0) or int(d.get("dst", -1)) == sid:
		return
	var dst: = _ent(int(d.get("dst", -1)))
	if dst == null:
		return
	FxPlayer.play(FX_HIT, SkillFx.attach(dst, "Bip01 Spine")[0], {"loop": false, "duration_ms": 800.0, "fx2_group": "_berserk"})
	_sound("bathwancrihit" if bool(d.get("crit", false)) else "bathwanhit")


func _glow(parent: Node3D) -> MeshInstance3D:
	if _glow_mesh == null:
		_glow_mesh = QuadMesh.new()
		_glow_mesh.size = Vector2.ONE
		_glow_mat = StandardMaterial3D.new()
		_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_glow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_glow_mat.billboard_keep_scale = true
		_glow_mat.albedo_texture = load(GLOW_TEX) if ResourceLoader.exists(GLOW_TEX) else null
		_glow_mesh.material = _glow_mat
	var g: = MeshInstance3D.new()
	g.name = "hwan_glow"
	g.mesh = _glow_mesh
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(g)
	var sy: = absf(parent.global_transform.basis.get_scale().y)
	g.scale = Vector3.ONE * (GLOW_U / (sy if sy > 0.0001 else 1.0))
	return g


func _hair_on(e: Node3D, v: View, animate: bool) -> void :
	var sex: = "woman" if bool(e.chr.female) else "man"
	var holder: = Node3D.new()
	holder.name = "hwan_hair_holder"
	holder.scale = hair_scale
	e.add_child(holder)
	if animate:
		var ps: = _scene(HAIR_DIR % sex + "hair.glb")
		if ps == null:
			holder.queue_free()
			return
		var inst: Node3D = ps.instantiate()
		load("res://scripts/matfix.gd").apply(inst, 1.0)
		holder.add_child(inst)
		var lib: = _anim_lib(sex)
		if lib != null:
			var ap: = AnimationPlayer.new()
			ap.name = "hwan_hair_anim"
			inst.add_child(ap)
			ap.add_animation_library("", lib)
			var clips: = lib.get_animation_list()
			if not clips.is_empty():
				ap.play(clips[0])
	else:
		var mesh: = _static_hair(sex)
		if mesh == null:
			holder.queue_free()
			return
		var mi: = MeshInstance3D.new()
		mi.name = "hwan_hair_static"
		mi.mesh = mesh
		holder.add_child(mi)
	v.holder = holder
	v.has_hair = true
	v.head_ba = SkillFx.attach(e, "Bip01 Head")[0]

	if e.chr.has_method("set_hwan_hair"):
		e.chr.set_hwan_hair(true)
	_follow_one(v, e)
	if v.head_ba.is_inside_tree() and holder.is_inside_tree():
		v.hair_rel = v.head_ba.global_transform.affine_inverse() * holder.global_transform
	_following += 1
	set_process(true)

func _hair_off(v: View, e: Node3D) -> void :
	if not v.has_hair:
		return
	v.has_hair = false
	if is_instance_valid(v.holder):
		v.holder.queue_free()
	v.holder = null
	_following = maxi(0, _following - 1)
	if e != null and is_instance_valid(e) and e.chr != null and e.chr.has_method("set_hwan_hair"):
		e.chr.set_hwan_hair(false)
	if _following == 0:
		set_process(false)


func _process(_dt: float) -> void :
	_tint_tick()
	var any: = not views.is_empty()
	for id2 in views:
		var v2: View = views[id2]
		var e2: Node3D = v2.ent.get_ref()
		if e2 != null and not v2.anchors.is_empty():
			_aura_follow(v2, e2)
	for id in views:
		var v: View = views[id]
		if not v.has_hair:
			continue
		any = true
		var e: Node3D = v.ent.get_ref()
		if e != null and is_instance_valid(v.head_ba) and is_instance_valid(v.holder):
			_follow_one(v, e)
	if not any:
		_following = 0
		set_process(false)

func _follow_one(v: View, e: Node3D) -> void :
	if not e.is_inside_tree() or not v.head_ba.is_inside_tree():
		return
	if v.hair_rel != null:
		v.holder.global_transform = v.head_ba.global_transform * (v.hair_rel as Transform3D)
		return
	v.holder.position = e.to_local(v.head_ba.global_position)

static func _scene(path: String) -> PackedScene:
	return load(path) if ResourceLoader.exists(path) else null

static func _anim_lib(sex: String) -> AnimationLibrary:
	if _hair_anim.has(sex):
		return _hair_anim[sex]
	var lib: AnimationLibrary = null
	var ps: = _scene(HAIR_DIR % sex + "anims.glb")
	if ps != null:
		var inst: = ps.instantiate()
		var ap: = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.has_animation_library(""):
			lib = ap.get_animation_library("").duplicate(true)
			for a in lib.get_animation_list():
				lib.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		inst.free()
	_hair_anim[sex] = lib
	return lib



static func _static_hair(sex: String) -> ArrayMesh:
	if _hair_static.has(sex):
		return _hair_static[sex]
	var out: ArrayMesh = null
	var ps: = _scene(HAIR_DIR % sex + "hair.glb")
	if ps != null:
		var inst: = ps.instantiate()
		load("res://scripts/matfix.gd").apply(inst, 1.0)
		var st: = SurfaceTool.new()
		var mat: Material = null
		var n: = 0
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			if m.mesh == null:
				continue
			for s in m.mesh.get_surface_count():
				st.append_from(m.mesh, s, Transform3D.IDENTITY)
				if mat == null:
					mat = m.get_active_material(s)
				n += 1
		if n > 0:
			out = ArrayMesh.new()
			var arrays: = st.commit_to_arrays()

			arrays[Mesh.ARRAY_BONES] = null
			arrays[Mesh.ARRAY_WEIGHTS] = null
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			if mat != null:
				out.surface_set_material(0, mat)
		inst.free()
	_hair_static[sex] = out
	return out


func report() -> Dictionary:
	var r: = {"count": count, "max": max_n, "on": on, "until": until, "on_ids": on_ids.keys(), "views": {}}
	for id in views:
		var v: View = views[id]
		var alive: = 0
		for h in v.handles:
			if h.is_alive():
				alive += 1
		var e: Node3D = v.ent.get_ref()
		r.views[id] = {"self": v.is_self, "fx": v.handles.size(), "fx_alive": alive, "glow": is_instance_valid(v.glow), 
			"hair": v.has_hair, "scaled": v.scaled, "scale": e.scale.x if e != null else 0.0}
	return r

var _p19r_tap_at: = -100000
var _p19v_quiet_until: = -1






const TINT_C1: = Vector3(17, 80, 150)
const TINT_C2: = Vector3(60, 90, 250)
const TINT_MS: = 700.0
static var TINT_STRENGTH: = 0.22
static var _tint_mat: ShaderMaterial = null

static func _tint_material() -> ShaderMaterial:
	if _tint_mat == null:
		var sh: = Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled;\nuniform vec3 tint = vec3(0.0);\nvoid fragment() {\n\tfloat f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);\n\tALBEDO = tint * (0.45 + 0.55 * f * f);\n}\n"







		_tint_mat = ShaderMaterial.new()
		_tint_mat.shader = sh
		_tint_mat.render_priority = 1
	return _tint_mat

func _tint_tick() -> void :
	if _tint_mat == null:
		return
	var ph: = fmod(Time.get_ticks_msec() / TINT_MS, 2.0)
	var u: = ph if ph <= 1.0 else 2.0 - ph
	var t: = (TINT_C1 + (TINT_C2 - TINT_C1) * u) / 255.0


	var c: = Vector3(0.55 + 0.45 * t.x, 0.45 + 0.55 * t.y, t.z)
	_tint_mat.set_shader_parameter("tint", Vector3(pow(c.x, 2.2), pow(c.y, 2.2), pow(c.z, 2.2)) * TINT_STRENGTH)


static func _opaque(mi: MeshInstance3D) -> bool:
	if mi.mesh == null:
		return false
	for i in mi.mesh.get_surface_count():
		var m: = mi.get_active_material(i)
		if m is BaseMaterial3D and ((m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
				or (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS):
			return false
	return true

func _tint_on(e: Node3D, v: View) -> void :
	if e.chr == null:
		return
	var mat: = _tint_material()
	for mi in (e.chr as Node).find_children("*", "MeshInstance3D", true, false):
		var m: = mi as MeshInstance3D
		if m.visible and _opaque(m) and m.material_overlay == null and not m.name.begins_with("hwan_hair") and not String(m.name).ends_with("_hair"):
			m.material_overlay = mat
			v.tinted.append(weakref(m))
	_tint_tick()
	set_process(true)

func _tint_off(e: Node3D) -> void :
	if e.chr == null:
		return
	for mi in (e.chr as Node).find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_overlay == _tint_mat:
			(mi as MeshInstance3D).material_overlay = null


func _grow(e: Node3D, v: View, up: bool) -> void :
	if up:
		if not v.scaled:
			v.base_scale = e.scale
			v.scaled = true
		var tw: = e.create_tween()
		tw.tween_property(e, "scale", v.base_scale * SCALE, 1.0)
	else:
		var tw2: = e.create_tween()
		tw2.tween_property(e, "scale", v.base_scale, 1.0)


static var AURA_ROT: = Vector3.ZERO
static var no_limbs: = false
func _aura_follow(v: View, e: Node3D) -> void :
	if not e.is_inside_tree():
		return
	var b: = e.global_transform.basis.orthonormalized()
	for pr in v.anchors:
		var anc: Node3D = pr[0]
		var bone: Node3D = pr[1]
		if is_instance_valid(anc) and is_instance_valid(bone) and bone.is_inside_tree():
			anc.global_transform = Transform3D(b, bone.global_position)

func _upright(v: View, e: Node3D, bone: Node3D, path: String) -> void :
	var anc: = Node3D.new()
	anc.name = "hwan_anchor"
	anc.top_level = true
	e.add_child(anc)
	v.anchors.append([anc, bone])
	_aura_follow(v, e)
	var h: = FxPlayer.play(path, anc, {"loop": true, "duration_ms": 60000.0, "frame": FxPlayer.Frame.WORLD, "fx2_group": "_berserk", "post_rot": AURA_ROT})
	if h != null:
		v.handles.append(h)
