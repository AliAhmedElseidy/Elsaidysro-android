extends Node3D
const MatFix: = preload("res://scripts/matfix.gd")




const DELAY_MS: = 120.0
const EXTRAP_MS: = 250.0
const BLEND_MS: = 150.0
const SNAP_U: = 60.0
const ONSEG_U: = 0.35
const RELAX: = 0.002




const CATCHUP: = 1.35
const RUN_MIN_U: = 1.2
const CharacterScript: = preload("res://scripts/character.gd")
const BerserkScript: = preload("res://scripts/berserk.gd")

static var MODELMAP: = {}
static var _cache: = {}

var id: = 0
var kind: = ""
var model_key: = ""
var ename: = ""
var bx: = 0.0
var bz: = 0.0
var rot_y: = 0.0
var hp: = 0.0
var max_hp: = 1.0
var dead: = false
var speed: = 7.5
var terrain
var chr
var mob_anim: AnimationPlayer
var mob_clips: = {}
var _mob_cur: = ""
var label: Label3D
var hpbar: MeshInstance3D
var height: = 1.8
var _smp: Array = []
var _off: = 0.0
var _last_arr: = 0.0
var _cx: = 0.0
var _cz: = 0.0
var _moving: = false
var _vel_s: = 0.0
var is_self: = false
var rarity: = ""
var premium_tier: = ""
var _label_y: = -1.0
var _head_next: = 0.0
var _head_bone: = -2
var anim: EntAnim
var weapon_type: = ""
var _prev_pos: = Vector2.ZERO
var npc_id: = ""

var mount_key: = ""
var mnt: Node3D
var _mnt_skel: Skeleton3D
var _mnt_ap: AnimationPlayer
var _saddle: = -1
var rider: Node3D
var _gap: = NAN
var st_samples: = 0
var st_snaps: = 0
var st_blends: = 0




const ROT_RATE: = 0.015
var rot_draw: = NAN
var face_ent: Node3D = null
var face_until: = 0.0
var path_active: = false

static func modelmap() -> Dictionary:
	if MODELMAP.is_empty():
		MODELMAP = JSON.parse_string(FileAccess.get_file_as_string("res://data/modelmap.json")).models
		for ext_path in ["res://data/p38_modelmap_ext.json", "res://data/p39_modelmap_ext.json"]:
			if FileAccess.file_exists(ext_path):
				var ext = JSON.parse_string(FileAccess.get_file_as_string(ext_path))
				if ext is Dictionary:
					for k in ext:
						if not MODELMAP.has(k):
							MODELMAP[k] = ext[k]
	return MODELMAP

static func _p38_set_owner_rec(node: Node, root_owner: Node) -> void :
	for c in node.get_children():
		c.owner = root_owner
		_p38_set_owner_rec(c, root_owner)

static func _p38_load_raw_glb(p: String) -> PackedScene:
	var buf: = FileAccess.get_file_as_bytes(p)
	if buf.is_empty():
		return null
	var doc: = GLTFDocument.new()
	var st: = GLTFState.new()
	var base: = p.get_base_dir() + "/"
	if doc.append_from_buffer(buf, base, st) != OK:
		return null
	var sc: = doc.generate_scene(st)
	if sc == null:
		return null
	_p38_set_owner_rec(sc, sc)
	var ps: = PackedScene.new()
	var err: = ps.pack(sc)
	sc.free()
	return ps if err == OK else null

static func _scene(p: String) -> PackedScene:
	_p21d_used[p] = Time.get_ticks_msec()
	if not _cache.has(p):
		var p_t0: = Time.get_ticks_usec()
		var ps: PackedScene = load(p) if ResourceLoader.exists(p) else null
		if ps == null and p.to_lower().ends_with(".glb") and FileAccess.file_exists(p):
			ps = _p38_load_raw_glb(p)
		_cache[p] = ps
		Bench.p_sync_load(p, Time.get_ticks_usec() - p_t0)
	return _cache[p]

func setup(d: Dictionary, p_terrain) -> void :
	terrain = p_terrain
	id = int(d.id)
	kind = str(d.get("kind", ""))
	model_key = str(d.get("modelKey", ""))
	ename = str(d.get("name", ""))
	_p18k_from_spawn(d)
	p208_title_from(d)
	p26_owner = int(d.ownerId) if d.get("ownerId") != null else -1
	p26_owner_name = str(d.get("ownerName", "")) if d.get("ownerName") != null else ""
	rarity = str(d.get("rarity", "")) if d.get("rarity") != null else ""
	p126_party = bool(d.get("party", false))
	premium_tier = str(d.get("premiumTier", "")) if d.get("premiumTier") != null else ""
	npc_id = str(d.get("npcId", "")) if d.get("npcId") != null else ""
	bx = float(d.get("x", 0.0))
	bz = float(d.get("z", 0.0))
	rot_y = float(d.get("rotY", 0.0))
	if d.get("y") is float:
		by = float(d.y)
	hp = float(d.get("hp", 1))
	max_hp = maxf(1.0, float(d.get("maxHp", 1)))
	dead = bool(d.get("dead", false))
	if kind == "ground_item":
		_setup_drop(d)
	elif kind == "player":
		p398_app = (d.get("appearance") as Dictionary).duplicate(true) if d.get("appearance") is Dictionary else {}
		p398_mount = d.get("mount") if d.get("mount") is Dictionary else null
		if not p398_lite:
			p398_build_body()
	else:
		if kind == "npc":

			var sook: Dictionary = load("res://scripts/event_ctf.gd").data().get("sook", {})
			if npc_id in sook.get("npcIds", []):
				model_key = str(sook.get("modelKey", model_key))
			if npc_id == "tp_store_td_gate" and model_key == "":
				model_key = "portal_cj"
		_setup_model(d)

	label = Label3D.new()
	label.visible = false
	add_child(label)


	var m = d.get("moving")
	if m is Dictionary and not dead:
		speed = float(m.get("speed", 1))
		on_move({"fx": bx, "fz": bz, "tx": m.tx, "tz": m.tz, "speed": speed})
	rot_draw = rot_y
	_apply_transform()
	_prev_pos = Vector2(bx, bz)
	if kind != "ground_item":
		p_vis_setup()
	if anim:
		if dead:
			if not _p19z_die_swap(true):
				anim.die(true)
		else:
			anim.update(_moving, speed)
	var ma = d.get("monsterAction")
	if ma is Dictionary and anim:
		anim.play_attack(str(ma.get("slot", "")))

	BerserkScript.entity_spawned(self, d)
	var dv = load("res://scripts/devil.gd")
	if dv.instance != null:
		dv.entity_spawned(self, d)
	if kind == "monster":
		load("res://scripts/fx/mob_body_fx.gd").entity_spawned(self)

static var DROPS: = {}
var spin: = false


func _setup_drop(d: Dictionary) -> void :
	if DROPS.is_empty():
		DROPS = JSON.parse_string(FileAccess.get_file_as_string("res://data/drop_models.json"))
	var gold: = int(d.get("gold", 0))
	var file: = ""
	if gold > 0:
		file = "gold_small" if gold < 100 else ("gold_normal" if gold < 1000 else "gold_large")
	else:
		var def: Dictionary = DROPS.get(str(d.get("itemId", ""))) if DROPS.has(str(d.get("itemId", ""))) else DROPS.get(str(d.get("modelKey", "")), DROPS.get("drop_item_bag", {}))
		file = str(def.get("file", "item_bag"))
		spin = bool(def.get("spin", false))
	height = 0.6
	var ps: = _scene("res://assets/models/drops/%s.glb" % file)
	if ps:
		var n: Node3D = ps.instantiate()
		MatFix.apply(n, 1.0)
		n.scale = Vector3.ONE * 0.15
		add_child(n)
		var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
		if ap and ap.get_animation_list().size() > 0:
			var a0: String = ap.get_animation_list()[0]
			EntAnim.p_set_loop(ap.get_animation(a0), Animation.LOOP_LINEAR)
			ap.play(a0)
			p_drop_ap = ap


	var vn: = VisibleOnScreenNotifier3D.new()
	vn.aabb = AABB(Vector3(-0.8, -0.2, -0.8), Vector3(1.6, 1.6, 1.6))
	vn.screen_entered.connect(p_drop_seen.bind(true))
	vn.screen_exited.connect(p_drop_seen.bind(false))
	add_child(vn)
	p_drop_on = false

func _setup_model(d: Dictionary) -> void :
	var mm: Dictionary = p212_pet_row(model_key)
	if mm.is_empty():
		mm = modelmap().get(model_key, {})
	if mm.is_empty() and model_key.begins_with("pet_"):
		var p211_cut: = model_key.rfind("_")
		if p211_cut > 0 and model_key.substr(p211_cut + 1).is_valid_int():
			mm = modelmap().get(model_key.substr(0, p211_cut), {})
	var file: String = mm.get("file", model_key)
	var sc: float = float(mm.get("scale", 0.15))
	height = float(mm.get("height", 1.8))
	p221_no_face = bool(mm.get("noFace", false))
	p221_lift = float(mm.get("liftNative", 0.0))
	if str(d.get("rarity", "")) == "champion":
		var champ: = file.trim_suffix("_clon2").trim_suffix("_clon") + "_champ"
		if ResourceLoader.exists("res://assets/models/%s.glb" % champ):
			file = champ
	var ps: = _scene("res://assets/models/%s.glb" % file)
	if ps == null and ResourceLoader.exists("res://assets/static/%s.glb" % file):
		ps = _scene("res://assets/static/%s.glb" % file)
	if ps == null and mm.is_empty() and not model_key.begins_with("mob_") and modelmap().has("mob_" + model_key):
		mm = modelmap()["mob_" + model_key]
		file = str(mm.get("file", model_key))
		sc = float(mm.get("scale", 0.15))
		height = float(mm.get("height", 1.8))
		p221_no_face = bool(mm.get("noFace", false))
		p221_lift = float(mm.get("liftNative", 0.0))
		ps = _scene("res://assets/models/%s.glb" % file)
	if ps == null:
		var cap: = MeshInstance3D.new()
		cap.mesh = CapsuleMesh.new()
		cap.position.y = 0.9
		add_child(cap)

		if _setup_mount_seat(mm.get("mount"), 1.0):
			anim = EntAnim.new(null, false, model_key)
			anim.attach_mount(_mnt_ap)
		return
	var n: Node3D = ps.instantiate()
	MatFix.apply(n, 1.0)
	p415_sane_rest(n)

	var pct: = float(d.get("scalePct", 100)) / 100.0
	if bool(mm.get("fixedScale", false)):
		pct = 1.0
	var rar: = str(d.get("rarity", ""))
	var mult: = 1.2 if rar == "champion" else (2.0 if rar == "giant" else 1.0)
	mult = float(P224_RARITY_SCALE.get(rar, mult))
	if P224_RARITY_SCALE.has(rar):
		pct = 1.0
	height = height * pct * mult
	var seat: = _setup_mount_seat(mm.get("mount"), pct * mult)
	if seat:


		seat.add_child(n)
		rider = n
	else:
		n.scale = Vector3.ONE * sc * pct * mult
		n.position.y += p221_lift * sc * pct * mult
		add_child(n)
		_vis = n
	mob_anim = n.find_child("AnimationPlayer", true, false)
	anim = EntAnim.new(mob_anim, false, model_key, kind == "npc")
	if mnt:
		anim.attach_mount(_mnt_ap)
		_rider_height()





func _setup_mount_seat(mdef, o: float) -> Node3D:
	if not (mdef is Dictionary):
		return null
	var mps: = _scene("res://assets/models/%s.glb" % str(mdef.get("file", "")))
	if mps == null:
		return null
	mnt = mps.instantiate()
	MatFix.apply(mnt, 1.0)
	mnt.scale = Vector3.ONE * float(mdef.get("scale", 0.15)) * o
	add_child(mnt)
	_mnt_skel = mnt.find_child("Skeleton3D", true, false)
	_mnt_ap = mnt.find_child("AnimationPlayer", true, false)
	_saddle = _mnt_skel.find_bone("saddle") if _mnt_skel else -1
	var seat: = Node3D.new()
	seat.name = "riderseat"
	if _saddle >= 0:
		var ba: = BoneAttachment3D.new()
		ba.name = "saddle"
		ba.bone_name = "saddle"
		_mnt_skel.add_child(ba)
		ba.add_child(seat)
	else:
		add_child(seat)
	var off = mdef.get("riderOffset")
	if not (off is Array and off.size() >= 3):
		off = [0, 0, 0]
	seat.position = Vector3(float(off[0]), float(off[1]), float(off[2]))
	seat.rotation.y = deg_to_rad(float(mdef.get("riderRotYDeg", 0)))
	return seat


func _rel(n: Node, stop: Node = null) -> Transform3D:
	var t: = Transform3D.IDENTITY
	var p: Node = n
	while p and p != self and p != stop:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t




func _rider_height() -> void :
	if rider == null:
		return
	var seat: = rider.get_parent() as Node3D
	var seat_rel: = _rel(seat)
	if _saddle >= 0:
		seat_rel = _rel(_mnt_skel) * _mnt_skel.get_bone_global_pose(_saddle) * seat.transform
	var top: = - INF
	for mi in rider.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (seat_rel * _rel(mi, seat)) * (mi as MeshInstance3D).get_aabb()
		top = maxf(top, bb.end.y)
	var c: = top + 0.15
	if is_finite(c) and c > height:
		height = c





func set_mount(m) -> void :
	if kind == "player":
		p398_mount = m if m is Dictionary else null
	if chr == null:
		return
	if not (m is Dictionary):
		if mount_key == "":
			return
		mount_key = ""
		_clear_mount()
		if anim:
			anim.ride_stop()
		return
	var key: = str(m.get("modelKey", ""))
	if key == mount_key:
		return
	_clear_mount()
	mount_key = key
	var mm: Dictionary = modelmap().get(key, {})
	if mm.is_empty():
		if anim:
			anim.riding = true
		return
	var ps: = _scene("res://assets/models/%s.glb" % str(mm.get("file", key)))
	if ps:
		mnt = ps.instantiate()
		MatFix.apply(mnt, 1.0)
		mnt.scale = Vector3.ONE * float(mm.get("scale", 0.15))
		add_child(mnt)
		_mnt_skel = mnt.find_child("Skeleton3D", true, false)
		_mnt_ap = mnt.find_child("AnimationPlayer", true, false)
		_saddle = _mnt_skel.find_bone("saddle") if _mnt_skel else -1
	chr.set_hands_visible(false)
	if anim:
		anim.ride_start(_mnt_ap)
	_ride_follow()


func _clear_mount() -> void :
	if anim:
		anim.detach_mount()
	if mnt:
		remove_child(mnt)
		mnt.queue_free()
	mnt = null
	_mnt_skel = null
	_mnt_ap = null
	_saddle = -1
	if chr:
		chr.position = Vector3.ZERO
		chr.set_hands_visible(true)




func _ride_follow() -> void :
	if chr == null or mnt == null or _saddle < 0 or dead:
		return
	if not is_self and p_vis_enabled and not p_vis_on:
		return
	var rp: Vector3 = _rel(_mnt_skel) * _mnt_skel.get_bone_global_pose(_saddle).origin
	if not rp.is_equal_approx(chr.position):
		chr.position = rp

func _make_hpbar() -> void :
	hpbar = MeshInstance3D.new()
	var q: = QuadMesh.new()
	q.size = Vector2(1.2, 0.12)
	hpbar.mesh = q
	var mat: = ShaderMaterial.new()
	mat.shader = FxMat.hpbar_shader()
	hpbar.material_override = mat
	hpbar.position.y = height + 0.15
	hpbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hpbar)
	set_hp(hp, max_hp)



func label_y() -> float:





	var anchor: = height + 0.35
	if kind != "player" and kind != "npc":
		return anchor
	if p398_lite:
		return p398_lite_label_y(anchor)
	var sk: Skeleton3D = chr.skel if chr else null
	if sk == null:
		if _label_sk == null or not is_instance_valid(_label_sk):
			_label_sk = find_child("Skeleton3D", true, false) as Skeleton3D
		sk = _label_sk
	if sk == null or not sk.is_inside_tree():
		return _label_y if _label_y >= 0.0 else anchor
	var key: = sk.get_instance_id() ^ ((mnt.get_instance_id() if mnt != null else 0) << 1)
	if key != _label_key:
		var hb: = sk.find_bone("Bip01 Head")
		if hb >= 0:
			_label_key = key
			var head_y: = (sk.global_transform * sk.get_bone_global_rest(hb)).origin.y - global_position.y
			_gap = clampf(anchor - head_y, 0.42, 0.55) if mnt == null else 0.55
			_label_y = head_y + _gap
			if kind == "player" and chr != null:
				p398_style_y[str(chr.style) + ("|" + mount_key if mnt != null else "")] = _label_y
	return _label_y if _label_y >= 0.0 else anchor

func set_hp(h: float, mh: float) -> void :
	hp = h
	max_hp = maxf(1.0, mh)
	if hpbar:
		FxMat.iparam(hpbar, &"frac", clampf(hp / max_hp, 0.0, 1.0))
		hpbar.visible = hp < max_hp and not dead

func set_weapon(item_id: String) -> void :
	var def: Dictionary = CharacterScript.item_defs().get(item_id, {}) if item_id != "" else {}
	weapon_type = str(def.get("wt", "")) if item_id != "" else ""
	if anim:
		anim.set_stance_from_weapon(weapon_type)
		if not is_self and kind == "player":
			anim.p_cast_prefetch(weapon_type)

func now_ms() -> float:
	return Time.get_ticks_msec()


func _seg_len(k: Dictionary) -> float:
	return 0.0 if k.stop else Vector2(k.tx - k.fx, k.tz - k.fz).length()

func _eval(T: float) -> Dictionary:
	if _smp.is_empty():
		return {}
	var ki: = -1
	for i in range(_smp.size() - 1, -1, -1):
		if _smp[i].s <= T:
			ki = i
			break
	if ki < 0:
		return {"x": _smp[0].fx, "z": _smp[0].fz, "moving": false}
	var k: Dictionary = _smp[ki]
	var L: = _seg_len(k)
	if k.stop or L < 1e-06:
		return {"x": k.fx, "z": k.fz, "moving": false}
	var Tc: = minf(T, k.s + EXTRAP_MS) if ki == _smp.size() - 1 else T
	var dd: = minf(L, k.sp * maxf(0.0, Tc - k.s) / 1000.0)
	return {"x": k.fx + (k.tx - k.fx) / L * dd, "z": k.fz + (k.tz - k.fz) / L * dd, 
		"moving": dd < L - 0.0001 and Tc == T}

func _add_sample(k: Dictionary) -> void :
	if k.get("st") != null and float(Net.server_time0) > 0.0:
		_add_sample_st(k)
		return
	var t: = now_ms()
	var before: = _eval(t - _off - DELAY_MS) if not _smp.is_empty() else {"x": bx, "z": bz}
	var s: float
	if _smp.is_empty():
		s = t
		_off = 0.0
	else:
		var p: Dictionary = _smp[-1]
		_off += (t - _last_arr) * RELAX
		var sd: = -1.0
		var L: = _seg_len(p)
		if not p.stop and L > 1e-06:
			var ux: float = (p.tx - p.fx) / L
			var uz: float = (p.tz - p.fz) / L
			var rx: float = k.fx - p.fx
			var rz: float = k.fz - p.fz
			var along: = rx * ux + rz * uz
			var perp: = absf(rx * uz - rz * ux)
			if perp <= ONSEG_U and along >= - ONSEG_U and along <= L - 0.05:
				sd = p.s + maxf(0.0, along) / p.sp * 1000.0
		if sd >= 0.0:
			s = sd
		else:
			s = maxf(p.s + L / maxf(p.sp, 0.01) * 1000.0, t - _off)
		if t - s < _off:
			_off = t - s
	_last_arr = t
	_settled = false
	k.s = s
	_smp.append(k)
	var T: = t - _off - DELAY_MS
	while _smp.size() > 2 and _smp[1].s <= T - 1000.0:
		_smp.pop_front()
	var after: = _eval(T)
	st_samples += 1
	if Vector2(after.x - bx, after.z - bz).length() > SNAP_U:
		st_snaps += 1
		_cx = 0.0
		_cz = 0.0
		bx = after.x
		bz = after.z
		rot_draw = NAN
	else:
		st_blends += 1
		_cx += before.x - after.x
		_cz += before.z - after.z


var _path: = {}

func _path_move(d: Dictionary) -> void :
	var f: = Vector2(float(d.fx), float(d.fz))
	if f.distance_to(Vector2(bx, bz)) > 3.0:
		bx = f.x
		bz = f.y
		_dirty = true
	_path = {"fx": bx, "fz": bz, "tx": float(d.tx), "tz": float(d.tz), "sp": maxf(0.01, speed), "t0": now_ms()}

func _path_stop(d: Dictionary) -> void :
	var e: = Vector2(float(d.x) - bx, float(d.z) - bz).length()
	if e > 0.05 and e <= 3.0:
		var sp: float = float(_path.sp) if not _path.is_empty() else e / 0.15
		_path = {"fx": bx, "fz": bz, "tx": float(d.x), "tz": float(d.z), "sp": sp, "t0": now_ms()}
	else:
		_path = {}
		bx = float(d.x)
		bz = float(d.z)
		_dirty = true

func _path_tick() -> void :
	if _path.is_empty():
		_moving = false
		return
	var L: = Vector2(_path.tx - _path.fx, _path.tz - _path.fz).length()
	var c: = 1.0 if L < 1e-06 else minf(1.0, (now_ms() - float(_path.t0)) / 1000.0 * float(_path.sp) / L)
	var nx: float = lerpf(_path.fx, _path.tx, c)
	var nz: float = lerpf(_path.fz, _path.tz, c)
	if L > 1e-06:
		rot_y = atan2(_path.tx - _path.fx, _path.tz - _path.fz)
	bx = nx
	bz = nz
	_dirty = true
	_moving = true
	if c >= 1.0:
		_path = {}
		_moving = false

func on_move(d: Dictionary) -> void :
	if dead:
		return
	clear_face()
	if d.get("fy") != null:
		by = float(d.fy)
	speed = float(d.get("speed", 7.5))
	var fx: = float(d.fx)
	var fz: = float(d.fz)
	var tx: = float(d.get("tx", fx))
	var tz: = float(d.get("tz", fz))
	var L: = Vector2(tx - fx, tz - fz).length()
	var vx: = 0.0
	var vz: = 0.0
	if L > 0.0001:
		vx = (tx - fx) / L * speed
		vz = (tz - fz) / L * speed
	_p18s_push(_p18s_time(d), fx, fz, vx, vz)
	if not _p18s.is_empty() and L > 0.0001:
		_p18s[-1]["ex"] = tx
		_p18s[-1]["ez"] = tz

func on_stop(d: Dictionary) -> void :
	if dead:
		return


	if d.get("y") != null:
		by = float(d.y)
		_p24i_lx = float(d.x)
		_p24i_lz = float(d.z)
	_p18s_push(_p18s_time(d), float(d.x), float(d.z), 0.0, 0.0, true)

func on_teleport(d: Dictionary) -> void :
	if dead:
		return
	if p212_pet_glide(d):
		return
	_smp.clear()
	_path = {}
	_p18s.clear()
	_p18s_err = Vector2.ZERO
	_cx = 0.0
	_cz = 0.0
	bx = float(d.x)
	bz = float(d.z)
	by = float(d.y) if d.get("y") != null else NAN
	rot_draw = NAN
	_moving = false
	_dirty = true



func set_dead(v: bool) -> void :
	dead = v
	if kind == "monster":
		load("res://scripts/fx/mob_body_fx.gd").dead_changed(self, v)
	if v and model_key.to_upper().begins_with("COS_T_"):
		p_transport_corpse_off()
	if hpbar:
		hpbar.visible = false
	if v:
		_smp.clear()
		_path = {}
		_p18s.clear()
		_p18s_err = Vector2.ZERO
		_cx = 0.0
		_cz = 0.0
		_moving = false
		_settled = true
		path_active = false
		clear_face()
		_dirty = true
	if anim:
		if v:
			if not _p19z_die_swap(false):
				anim.die()
		else:
			_p19z_die_restore()
			anim.revive()
	if v:
		BerserkScript.entity_died(self)




const KICK_U: = 0.5
var _vis: Node3D
var _kick_tw: Tween
func kick(from: Node3D) -> void :
	var v: Node3D = chr if chr != null else _vis
	if v == null or mnt != null or dead or from == null or not is_instance_valid(from):
		return
	var w: = global_position - from.global_position
	w.y = 0.0
	if w.length_squared() < 1e-06:
		return
	var off: Vector3 = v.get_parent().global_transform.basis.inverse() * (w.normalized() * KICK_U)
	if _kick_tw != null and _kick_tw.is_valid():
		_kick_tw.kill()
	v.position = Vector3.ZERO
	_kick_tw = create_tween()
	_kick_tw.tween_property(v, "position", off, 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_kick_tw.tween_property(v, "position", Vector3.ZERO, 0.45).set_delay(0.35).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)


func set_face(t: Node3D, ms: float) -> void :
	if p221_no_face:
		return
	if t == null or t == self:
		clear_face()
		return
	face_ent = t
	face_until = now_ms() + ms

func clear_face() -> void :
	face_ent = null
	face_until = 0.0


func apply_face(moving_now: bool) -> void :
	if face_ent == null or moving_now:
		return
	if now_ms() >= face_until or not is_instance_valid(face_ent):
		clear_face()
		return
	if face_ent.dead:
		return
	var dx: float = face_ent.bx - bx
	var dz: float = face_ent.bz - bz
	if dx * dx + dz * dz > 1e-08:
		rot_y = atan2(dx, dz)




var _turn_until: = 0.0
func turn_state(moving: bool) -> bool:
	if moving or is_nan(rot_draw):
		_turn_until = 0.0
		return false
	var t: = Time.get_ticks_msec()
	if absf(wrapf(rot_y - rot_draw, - PI, PI)) > 0.5:
		_turn_until = t + 350.0
	return t < _turn_until

func ease_rot(dt_ms: float) -> bool:
	if is_nan(rot_draw):
		rot_draw = rot_y
		return true
	if rot_draw == rot_y:
		return false
	var d: = wrapf(rot_y - rot_draw, - PI, PI)
	if absf(d) < 0.0001:
		rot_draw = rot_y
	else:
		rot_draw += d * (1.0 - exp( - minf(200.0, dt_ms) * ROT_RATE))
	return true


func turn_left_to(x: float, z: float) -> float:
	var want: = atan2(x - bx, z - bz)
	var cur: = rot_y if is_nan(rot_draw) else rot_draw
	return absf(wrapf(want - cur, - PI, PI))

var _role: = ""
var _dirty: = true
var _settled: = false

func _process(dt: float) -> void :
	var _t0: = Time.get_ticks_usec()
	_process_real(dt)
	Bench.padd("entities", Time.get_ticks_usec() - _t0)

func _process_real(dt: float) -> void :
	if kind == "ground_item" and not p_drop_on:
		p_drop_t += dt
		if p_drop_t < 1.0:
			return
		p_drop_t = 0.0
	if mnt and chr:
		_ride_follow()
	if is_self:
		return
	if not p_vis_on and p_vis_enabled and anim != null and anim.ap != null and anim.ap.active:
		for pvm in p_vis_mixers():
			(pvm as AnimationMixer).active = false
	if spin:
		rot_y += dt * 1.5
		rot_draw = rot_y
		_dirty = true
	if not _p24k.is_empty():
		p24k_step()
	elif not dead:
		_p18s_tick(dt)
	var mv: = _moving
	var ddx: = bx - _prev_pos.x
	var ddz: = bz - _prev_pos.y
	var v: = sqrt(ddx * ddx + ddz * ddz) / maxf(dt, 0.0001)
	_vel_s = lerpf(_vel_s, v, minf(1.0, dt * 12.0))



	mv = _p19c_mv if not dead else false
	if P_MM.on and _p24k.is_empty() and not dead and not _p18s.is_empty() and (kind == "player" or kind == "monster"):
		P_MM.remote_frame(self, Net, dt, _p18s, _p18s_render_time(), Net.server_now(), p43_delay(), mv, 
			p21_pace() if kind == "player" else 1.0, _p21c_base if _p21c_base > 0.0 else P21I_PLAIN_DEFAULT, 
			anim != null and anim.riding)
	if not mv:
		v = 0.0
	path_active = mv
	_prev_pos.x = bx
	_prev_pos.y = bz
	if face_ent != null:
		apply_face(path_active)
	if rot_draw != rot_y and ease_rot(dt * 1000.0):
		_dirty = true
	if _dirty:
		_dirty = false
		_apply_transform()
	if anim:
		if anim.is_player and mv:
			anim.turning = turn_state(true)
		_p18u_rec(v)
		if mv:
			_p18u_clear()
			var pace: = p21_pace() if kind == "player" else 1.0
			anim.update(true, speed, pace)
			if anim.riding and anim.mnt != null:
				anim.mnt.speed_scale = p21e_mount_pace()
		elif anim.p19g_is_loco():
			anim.p18u_idle()
			_p18u_mark(v)
		else:
			anim.update(false, speed)
		anim.tick_timers()
		p95_anim_lod(dt)

static var nav: SroNav
var by: = NAN

func _apply_transform() -> void :
	var y: float
	if nav:
		y = p24i_floor()
		by = y
	else:



		y = terrain.height_at(bx, bz) if terrain else 0.0
		if is_nan(by):
			by = y
	position = Vector3(bx, y, - bz)
	rotation.y = PI - (rot_y if is_nan(rot_draw) else rot_draw)


var _label_key: = 0
var _label_sk: Skeleton3D = null




func _add_sample_st(k: Dictionary) -> void :
	var t: = now_ms()
	var before: = _eval(t - _off - DELAY_MS) if not _smp.is_empty() else {"x": bx, "z": bz}
	_off = 0.0
	k.s = float(k.st) - (float(Net.server_now()) - t)
	if not _smp.is_empty() and float(k.s) <= float(_smp[-1].s):
		k.s = float(_smp[-1].s) + 1.0
	_last_arr = t
	_settled = false
	_smp.append(k)
	var T: = t - DELAY_MS
	while _smp.size() > 2 and _smp[1].s <= T - 1000.0:
		_smp.pop_front()
	var after: = _eval(T)
	if after.is_empty():
		return
	st_samples += 1
	if Vector2(after.x - bx, after.z - bz).length() > SNAP_U:
		st_snaps += 1
		_cx = 0.0
		_cz = 0.0
		bx = after.x
		bz = after.z
		rot_draw = NAN
	else:
		st_blends += 1
		_cx += before.x - after.x
		_cz += before.z - after.z


var guild_name: = ""

func _p18k_from_spawn(d: Dictionary) -> void :
	if d.has("guild"):
		_p18k_set_guild(d.get("guild"))
		return
	if Net.has_method("p18k_has") and Net.p18k_has(id):
		_p18k_set_guild(Net.p18k_get(id))

func _p18k_set_guild(g) -> void :
	if g == null:
		guild_name = ""
		return
	if g is Dictionary:
		g = g.get("name", "")
	var s: = str(g).strip_edges()
	guild_name = s





const P18S_DELAY: = 300.0
const P18S_EXTRAP: = 150.0
const P18S_BLEND: = 0.25
const P18S_SNAP: = 8.0
var _p18s: Array = []
var _p18s_err: = Vector2.ZERO
var _p18s_steps: Array = []
var _p18s_raw: Array = []
var _p18s_log_at: = 0.0

func _p18s_time(d: Dictionary) -> float:
	var arr: = P_CLK.now(Net) if float(Net.server_time0) > 0.0 else now_ms()
	if d.get("st") != null:
		_p21_learn_lat(arr - float(d.st))
		p43_learn_late(arr - float(d.st) - p_bd(d))
		return float(d.st)
	if kind != "player":
		return arr
	return _p21_no_st_time(d, arr)

func _p18s_push(t: float, x: float, z: float, vx: float, vz: float, stop: = false) -> void :
	if not _p18s.is_empty() and t <= float(_p18s[-1].t):
		t = float(_p18s[-1].t) + 1.0
	if P_MM.on:
		P_MM.remote_push(_p18s_render_time(), t, stop)
	if not _p18s.is_empty():
		var prev: Dictionary = _p18s[-1]
		var jump: = Vector2(x - float(prev.x), z - float(prev.z)).length()
		_p18s_raw.append(jump)
		if _p18s_raw.size() > 240:
			_p18s_raw.pop_front()
	_p18s.append({"t": t, "x": x, "z": z, "vx": vx, "vz": vz, "stop": stop})
	if _p5_capped:
		_p5_capped = false
		_p5_boost_until = now_ms() + P5_BOOST_MS
	while _p18s.size() > 12:
		_p18s.pop_front()
	var ideal: = _p18s_at(_p18s_render_time())
	var drawn: = Vector2(bx, bz)
	if drawn.distance_to(ideal) > _p21i_snap():
		bx = ideal.x
		bz = ideal.y
		_p18s_err = Vector2.ZERO
		rot_draw = NAN
	else:
		_p18s_err = drawn - ideal
		_p21_set_blend(t)
	_dirty = true

func _p18s_render_time() -> float:
	if float(Net.server_time0) <= 0.0:
		return now_ms() - p43_delay() + _p21_lead


	return P_CLK.render(Net, p43_delay()) + _p21_lead

func _p18s_at(r: float) -> Vector2:
	if _p18s.is_empty():
		return Vector2(bx, bz)
	if r <= float(_p18s[0].t):
		return Vector2(_p18s[0].x, _p18s[0].z)
	var last: Dictionary = _p18s[-1]
	if r >= float(last.t):
		var age: = (r - float(last.t)) / 1000.0
		var vel: = Vector2(float(last.vx), float(last.vz))
		if last.has("ex") and vel.length() > 0.01:
			var to_end: = Vector2(float(last.ex) - float(last.x), float(last.ez) - float(last.z)).length()
			if p5_joy(last):
				return Vector2(last.x, last.z) + vel.normalized() * minf(p5_dist(age, vel.length()), to_end)
			return Vector2(last.x, last.z) + vel.normalized() * minf(age * vel.length(), to_end)
		if age <= P18S_EXTRAP / 1000.0:
			return Vector2(last.x, last.z) + vel * age
		var coast: = Vector2(last.x, last.z) + vel * (P18S_EXTRAP / 1000.0)
		var extra: = age - P18S_EXTRAP / 1000.0
		if extra >= P19C_EASE:
			return coast + vel * (P19C_EASE * 0.5)
		return coast + vel * (extra - extra * extra / (2.0 * P19C_EASE))
	for i in _p18s.size() - 1:
		var a: Dictionary = _p18s[i]
		var b: Dictionary = _p18s[i + 1]
		if float(b.t) < r:
			continue
		var span: = float(b.t) - float(a.t)
		var u: = 0.0 if span < 1.0 else clampf((r - float(a.t)) / span, 0.0, 1.0)
		return Vector2(lerpf(float(a.x), float(b.x), u), lerpf(float(a.z), float(b.z), u))
	return Vector2(float(last.x), float(last.z))

func _p18s_tick(dt: float) -> void :
	if _p18s.is_empty():
		_moving = false
		_p19c_mv = false
		return
	var r: = _p18s_render_time()
	var last: Dictionary = _p18s[-1]
	if bool(last.get("stop", false)) and r >= float(last.t):
		_p21_rest_lead(r, float(last.t))
		_p19c_settle(dt * (1.6 if now_ms() < _p21_hurry_until else 1.0), Vector2(float(last.x), float(last.z)))
		return
	if p5_joy(last) and not bool(last.get("stop", false)) and r > float(last.t) + P5_CAP:
		_p5_capped = true
	var ideal: = _p18s_at(r)
	_p21_rsp = _p21_speed_at(r)
	var p2b_bl: = _p21_blend
	if r > float(last.t):
		p2b_bl = maxf(p2b_bl, _p18s_err.length() / (0.35 * maxf(speed, 1.0)))
	var k: = clampf(dt / maxf(P18S_BLEND, p2b_bl), 0.0, 1.0)
	_p18s_err *= (1.0 - k)
	if _p18s_err.length() < 0.01:
		_p18s_err = Vector2.ZERO
	var want: = ideal + _p18s_err
	var delta: = want - Vector2(bx, bz)
	var gap: = delta.length()
	var sl: = gap
	if gap > _p21i_snap():
		bx = ideal.x
		bz = ideal.y
		_p18s_err = Vector2.ZERO
		rot_draw = NAN
		sl = gap
	else:

		var cap: = maxf(speed, 1.0) * (p2b_catch(gap) if r <= float(last.t) else 1.2) * dt
		if gap > cap and cap > 0.0:
			var stepped: = delta / gap * cap
			bx += stepped.x
			bz += stepped.y
			_p18s_err = Vector2(bx, bz) - ideal
			sl = cap
			rot_y = atan2(stepped.x, stepped.y)
		else:
			bx = want.x
			bz = want.y
			if gap > maxf(0.02, 0.5 * dt):
				rot_y = atan2(delta.x, delta.y)
			sl = gap
	if p19c_debug:
		_p18s_steps.append(sl)
		if _p18s_steps.size() > 600:
			_p18s_steps.pop_front()
	_moving = sl / maxf(dt, 0.0001) > 0.45

	var lv: = Vector2(float(last.vx), float(last.vz)).length()
	_p19c_mv = _moving or (lv > 0.1 and r < float(last.t) + _p21b_extrap_ms(last, lv))
	_dirty = true
	_p18s_log()

func _p18s_log() -> void :
	if not p19c_debug:
		return
	var now: = now_ms()
	if _p18s_log_at <= 0.0:
		_p18s_log_at = now
		return
	if now - _p18s_log_at < 10000.0 or _p18s_steps.size() < 20:
		return
	if kind == "npc" or kind == "ground_item":
		_p18s_steps.clear()
		_p18s_raw.clear()
		_p18s_log_at = now
		return
	var drawn: = _p18s_pct(_p18s_steps)
	var raw: = _p18s_pct(_p18s_raw)
	if drawn.x < 0.02 and raw.x < 0.02:
		_p18s_steps.clear()
		_p18s_raw.clear()
		_p18s_log_at = now
		return
	var win: = (now - _p18s_log_at) / 1000.0
	print("JOBSRO remote step %s kind=%s drawn max %.3f p95 %.3f over0.5 %d | raw max %.3f p95 %.3f over0.5 %d / %.0fs" % [
		ename if ename != "" else str(id), kind, drawn.x, drawn.y, int(drawn.z), 
		raw.x, raw.y, int(raw.z), win])
	_p18s_steps.clear()
	_p18s_raw.clear()
	_p18s_log_at = now

func _p18s_pct(a: Array) -> Vector3:
	if a.is_empty():
		return Vector3.ZERO
	var s: Array = a.duplicate()
	s.sort()
	var mx: float = s[-1]
	var p95: float = s[mini(s.size() - 1, int(0.95 * (s.size() - 1)))]
	var over: = 0
	for v in s:
		if float(v) > 0.5:
			over += 1
	return Vector3(mx, p95, over)


var _p18u_zero_at: = -1.0
var _p18u_logged: = false
var _p18u_walk_after: = 0
var _p18u_hist: Array = []
var _p18u_after: = 0

func _p18u_clear() -> void :
	_p18u_zero_at = -1.0
	_p18u_logged = false
	_p18u_walk_after = 0

func _p18u_mark(spd: float) -> void :
	if not p19c_debug or anim == null or kind != "player" or _p18s.is_empty():
		return
	if _p18u_zero_at < 0.0:
		_p18u_zero_at = now_ms()
	if not anim.p18u_is_idle():
		_p18u_walk_after += 1
		return
	if _p18u_logged:
		return
	_p18u_logged = true
	print("JOBSRO stop idle %s %d ms walk_after %d speed %.2f" % [ename if ename != "" else str(id), int(now_ms() - _p18u_zero_at), _p18u_walk_after, spd])
	_p18u_after = 60

func _p18u_stop_pos() -> Variant:
	if _p18s.is_empty() or not bool(_p18s[-1].get("stop", false)):
		return null
	return Vector2(float(_p18s[-1].x), float(_p18s[-1].z))

func _p18u_foot() -> Vector2:
	if chr == null or chr.get("skel") == null:
		return Vector2.ZERO
	var sk: Skeleton3D = chr.skel
	var acc: = Vector2.ZERO
	var n: = 0
	for i in sk.get_bone_count():
		var nm: = str(sk.get_bone_name(i)).to_lower()
		if nm.contains("foot") or nm.contains("toe"):
			var o: Vector3 = sk.get_bone_global_pose(i).origin
			acc += Vector2(o.x, o.z)
			n += 1
	return acc / n if n > 0 else Vector2.ZERO

func _p18u_rec(spd: float) -> void :
	if not p19c_debug:
		return
	var an: = ""
	var fr: = 0.0
	if anim != null and anim.ap != null:
		an = anim.cur
		fr = anim.ap.current_animation_position
	var foot: = _p18u_foot()
	_p18u_hist.append({"t": now_ms(), "x": bx, "z": bz, "v": spd, "a": an, "f": fr, "fx": foot.x, "fz": foot.y})
	if _p18u_hist.size() > 90:
		_p18u_hist.pop_front()
	if _p18u_after > 0:
		_p18u_after -= 1
		if _p18u_after == 0:
			_p18u_dump()

func _p18u_dump() -> void :
	if _p18u_hist.is_empty() or _p18u_zero_at < 0.0:
		return
	var origin: Dictionary = _p18u_hist[-1]
	for h in _p18u_hist:
		if float(h.t) >= _p18u_zero_at:
			origin = h
			break
	print("JOBSRO stop table %s" % (ename if ename != "" else str(id)))
	for h in _p18u_hist:
		var dt: = int(float(h.t) - _p18u_zero_at)
		if dt < -1000 or dt > 1000:
			continue
		print("JOBSRO frm %+d x %.3f z %.3f dx %.3f v %.3f anim %s frame %.3f foot %.4f %.4f" % [
			dt, float(h.x), float(h.z), 
			Vector2(float(h.x) - float(origin.x), float(h.z) - float(origin.z)).length(), 
			float(h.v), str(h.a), float(h.f), 
			float(h.fx) - float(origin.fx), float(h.fz) - float(origin.fz)])


const P19C_EASE: = 0.1
static var p19c_debug: = false
var _p19c_mv: = false



func _p19c_settle(dt: float, stop: Vector2) -> void :
	_p18s_err = Vector2.ZERO
	_dirty = true
	var cur: = Vector2(bx, bz)
	var rem: = stop - cur
	var d: = rem.length()
	_moving = false
	if d <= 0.05 or d > _p21i_snap():
		if d > 1e-05:
			bx = stop.x
			bz = stop.y
			_dirty = true
			if d > _p21i_snap():
				rot_draw = NAN
		_p19c_mv = false
		return
	var fwd: = Vector2(sin(rot_y), cos(rot_y))
	if rem.dot(fwd) < 0.0 and d < 1.0:
		bx = stop.x
		bz = stop.y
		_dirty = true
		_p19c_mv = false
		return
	var step: = maxf(speed, 1.0) * dt
	if step >= d:
		bx = stop.x
		bz = stop.y
		_p19c_mv = false
	else:
		bx += rem.x / d * step
		bz += rem.y / d * step
		rot_y = atan2(rem.x, rem.y)
		_p19c_mv = true
		_moving = true
	_dirty = true






static var P19Z_DIE: = {}
var _p19z_body: Node3D = null
var _p19z_body_anim: EntAnim = null

func _p19z_die_file() -> String:
	if P19Z_DIE.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/mob_die_models.json")) if FileAccess.file_exists("res://data/mob_die_models.json") else null
		P19Z_DIE = j.get("models", {}) if j is Dictionary else {"_": {}}
	var e = P19Z_DIE.get(model_key)
	if not (e is Dictionary):
		return ""
	if rarity == "champion" and str(e.get("champFile", "")) != "":
		return str(e.champFile)
	return str(e.get("file", ""))

func _p19z_die_swap(from_spawn: bool) -> bool:
	if kind != "monster" or _vis == null or _p19z_body != null:
		return false
	var f: = _p19z_die_file()
	if f == "":
		return false
	var ps: = _scene("res://assets/models/%s.glb" % f)
	if ps == null:
		return false
	var n: Node3D = ps.instantiate()
	MatFix.apply(n, 1.0)
	p415_sane_rest(n)
	n.transform = _vis.transform
	_vis.get_parent().add_child(n)
	var dap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
	if dap == null:
		n.queue_free()
		return false
	_p19z_body = _vis
	_p19z_body_anim = anim
	_vis.visible = false
	_vis = n
	anim = EntAnim.new(dap, false, f)
	anim.die(from_spawn)
	return true

func _p19z_die_restore() -> void :
	if _p19z_body == null:
		return
	if _vis != null and is_instance_valid(_vis):
		_vis.queue_free()
	_vis = _p19z_body
	_vis.visible = true
	anim = _p19z_body_anim
	_p19z_body = null
	_p19z_body_anim = null


const P21_BASE_RUN: = 7.5
var _p21_lat: = 80.0
var _p21_blend: = 0.25
var _p21_rsp: = 0.0
var _p21_lead: = 0.0
var _p21_hurry_until: = 0.0


func p21_pace() -> float:
	var s: = _p21_rsp if _p21_rsp > 0.5 else speed
	if anim != null and anim.riding:
		return 1.0
	p21c_pace_of(s)
	return 1.0

func _p21_speed_at(r: float) -> float:
	for i in range(_p18s.size() - 1, -1, -1):
		var smp: Dictionary = _p18s[i]
		if float(smp.t) <= r:
			return Vector2(float(smp.vx), float(smp.vz)).length()
	return 0.0

func _p21_learn_lat(sample: float) -> void :
	if sample < -500.0 or sample > 3000.0:
		return

	_p21_lat = lerpf(_p21_lat, sample, 0.5 if sample < _p21_lat else 0.05)




func _p21_no_st_time(d: Dictionary, arr: float) -> float:
	var est: = arr - clampf(_p21_lat, 0.0, 400.0)
	if _p18s.is_empty():
		return est
	var prev: Dictionary = _p18s[-1]
	var v: = Vector2(float(prev.vx), float(prev.vz)).length()
	if v <= 0.5:
		return maxf(est, float(prev.t) + 1.0)
	var x: = float(d.get("fx", d.get("x", prev.x)))
	var z: = float(d.get("fz", d.get("z", prev.z)))
	var tl: = float(prev.t) + Vector2(x - float(prev.x), z - float(prev.z)).length() / v * 1000.0
	return maxf(clampf(tl, est - 400.0, est), float(prev.t) + 1.0)



func _p21_set_blend(t: float) -> void :
	if kind != "player":
		_p21_blend = P18S_BLEND
		return
	var e: = _p18s_err.length()
	var gap: = 0.0
	if _p18s.size() >= 2:
		gap = (t - float(_p18s[-2].t)) / 1000.0
	var b: = maxf(P18S_BLEND, e / (p2b_share(e) * maxf(speed, 1.0)))
	if gap > 0.4:
		b *= 1.0 + minf(1.0, gap - 0.4)
	_p21_blend = clampf(b, P18S_BLEND, 1.2)



func p21_action_start() -> void :
	if is_self or _p18s.is_empty() or kind != "player":
		return
	var last: Dictionary = _p18s[-1]
	if not bool(last.get("stop", false)):
		return
	var r: = _p18s_render_time()
	if r >= float(last.t):
		return
	_p21_lead += minf(400.0, float(last.t) - r)
	_p21_hurry_until = now_ms() + 400.0


func _p21_rest_lead(r: float, stop_t: float) -> void :
	if _p21_lead <= 0.0:
		return
	_p21_lead = maxf(0.0, _p21_lead - maxf(0.0, r - stop_t))



func _p21b_extrap_ms(last: Dictionary, lv: float) -> float:
	if not last.has("ex") or lv <= 0.01:
		return P18S_EXTRAP
	var leg_ms: = Vector2(float(last.ex) - float(last.x), float(last.ez) - float(last.z)).length() / lv * 1000.0
	if p5_joy(last):
		return minf(leg_ms, P5_CAP + P19C_EASE * 500.0)
	return leg_ms



const P21C_MIN: = 0.85
const P21C_MAX: = 1.25
var _p21c_base: = 0.0

func p21c_pace_of(s: float) -> float:
	if s <= 0.5:
		return 1.0
	if s >= P21I_PLAIN_LO and s <= P21I_PLAIN_HI and (_p21i_plain <= 0.0 or s < _p21i_plain):
		_p21i_plain = s
	var base: = _p21i_plain if _p21i_plain > 0.0 else P21I_PLAIN_DEFAULT
	_p21c_base = base
	return clampf(s / base, P21C_MIN, P21C_MAX)



static var _p21d_used: = {}

static func p21d_trim(ttl_ms: float) -> int:
	var now: = float(Time.get_ticks_msec())
	var n: = 0
	for p in _cache.keys():
		if str(p).contains("/drops/"):
			continue
		if now - float(_p21d_used.get(p, 0.0)) > ttl_ms:
			_cache.erase(p)
			_p21d_used.erase(p)
			n += 1
	return n




var _p21e_mount_speed: = 0.0
var _p21e_mount_base: = 0.0

func p21e_set_mount_speed(sp: float) -> void :
	_p21e_mount_speed = sp
	if sp > 0.5 and (_p21e_mount_base <= 0.0 or sp > _p21e_mount_base * 1.6 or (sp < _p21e_mount_base and sp >= _p21e_mount_base * 0.9)):
		_p21e_mount_base = sp

func p21e_mount_pace() -> float:
	if _p21e_mount_base <= 0.0:
		return 1.0
	var s: = _p21_rsp if _p21_rsp > 0.5 else _p21e_mount_speed
	return clampf(s / _p21e_mount_base, 0.85, 1.25)


const P21I_PLAIN_LO: = 5.0
const P21I_PLAIN_HI: = 9.0
const P21I_PLAIN_DEFAULT: = 7.0
var _p21i_plain: = 0.0


func _p21i_snap() -> float:
	return maxf(P18S_SNAP, speed * 0.6)






const P24I_STEP: = 0.5
const P24I_MAX: = 6.0
var _p24i_lx: = NAN
var _p24i_lz: = NAN

func p24i_floor() -> float:
	var dx: = bx - _p24i_lx
	var dz: = bz - _p24i_lz
	var d: = sqrt(dx * dx + dz * dz)
	var y: float
	if is_nan(by) or is_nan(d) or d <= P24I_STEP or d > P24I_MAX:
		y = nav.sample_y(bx, bz, by)
	else:
		var n: = ceili(d / P24I_STEP)
		y = by
		for i in range(1, n + 1):
			var t: = float(i) / float(n)
			y = nav.sample_y(_p24i_lx + dx * t, _p24i_lz + dz * t, y)
	_p24i_lx = bx
	_p24i_lz = bz
	return y


func p24i_mark() -> void :
	_p24i_lx = bx
	_p24i_lz = bz





const P24K_SLIDE_MS: = 300.0
var _p24k: = {}

func p24k_slide(tx: float, ty: float, tz: float, ms: = P24K_SLIDE_MS) -> void :
	if dead:
		return
	_p24k = {"fx": bx, "fz": bz, "tx": tx, "tz": tz, "t0": now_ms(), "ms": maxf(1.0, ms)}
	by = ty
	_p24i_lx = tx
	_p24i_lz = tz
	_p18s.clear()
	_p18s_err = Vector2.ZERO
	_moving = false
	_p19c_mv = false
	_dirty = true

func p24k_active() -> bool:
	return not _p24k.is_empty()

func p24k_step() -> void :
	var u: = clampf((now_ms() - float(_p24k.t0)) / float(_p24k.ms), 0.0, 1.0)
	var e: = 1.0 - (1.0 - u) * (1.0 - u)
	bx = lerpf(float(_p24k.fx), float(_p24k.tx), e)
	bz = lerpf(float(_p24k.fz), float(_p24k.tz), e)
	_moving = false
	_p19c_mv = false
	_dirty = true
	if u >= 1.0:
		var tx: = float(_p24k.tx)
		var tz: = float(_p24k.tz)
		_p24k = {}
		if not is_self and _p18s.is_empty():
			_p18s_push(_p18s_render_time(), tx, tz, 0.0, 0.0, true)


var p26_owner: = -1
var p26_owner_name: = ""









const P43_MARGIN: = 40.0
const P43_MIN: = 80.0
const P43_MAX: = 300.0
static var p43_late: = 120.0

static func p43_learn_late(sample: float) -> void :
	if sample < -500.0 or sample > 3000.0:
		return
	p2c_ring.append([Time.get_ticks_msec(), sample])
	if p2c_ring.size() > P2C_MAX_N:
		p2c_ring.pop_front()
	if sample > p43_late:
		p43_late = lerpf(p43_late, sample, 0.5)
	else:
		p43_late = lerpf(p43_late, sample, 0.01)

static func p43_delay() -> float:
	var d: = p2c_delay()
	if d >= 0.0:
		return d
	return clampf(p43_late + P43_MARGIN, P43_MIN, P43_MAX)







static var p95_on: = false
static var p95_near: = 28.0
static var p95_far: = 48.0
static var p95_mid_hz: = 20.0
static var p95_far_hz: = 10.0
var p95_step: = 0.0
var p95_acc: = 0.0
var p95_set: Array = []

func p95_anim_lod(dt: float) -> void :
	p95_n -= 1
	if p95_n <= 0:
		p95_n = 8
		p95_want = p95_tier()
	var want: = p95_want
	if want == 0.0:
		if p95_step > 0.0:
			p95_release()
		return
	if p95_step == 0.0 or not p95_set.has(anim.ap):
		p95_release()
		p95_take()
	p95_step = want
	p95_acc += dt
	if p95_acc < p95_step:
		return
	var t: = p95_acc
	p95_acc = 0.0
	var hov = anim._hov
	if hov != null and is_instance_valid(hov) and hov.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL and not p95_set.has(hov):
		p95_set.append(hov)
	for m in p95_set:
		if is_instance_valid(m):
			(m as AnimationMixer).advance(t)

func p95_tier() -> float:



	if not p95_on or anim.ap == null or not is_instance_valid(anim.ap):
		return 0.0
	if not is_visible_in_tree():
		return 1.0 / p95_far_hz
	var cam: = get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	var head: = global_position + Vector3(0.0, 1.0, 0.0)
	if cam.is_position_behind(head):
		return 1.0 / p95_far_hz
	var vr: = get_viewport().get_visible_rect()
	if vr.grow_individual(vr.size.x * 0.25, vr.size.y * 0.25, vr.size.x * 0.25, vr.size.y * 0.25).has_point(cam.unproject_position(head)):
		return 0.0
	return 1.0 / p95_far_hz

func p95_take() -> void :
	p95_set = []
	p95_acc = 0.0
	for m in find_children("*", "AnimationMixer", true, false):
		var mx: = m as AnimationMixer
		if mx.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE:
			mx.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			p95_set.append(mx)
	p95_step = 1.0

func p95_release() -> void :
	for m in p95_set:
		if is_instance_valid(m):
			if p95_acc > 0.0:
				(m as AnimationMixer).advance(p95_acc)
			(m as AnimationMixer).callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var hov = anim._hov if anim != null else null
	if hov != null and is_instance_valid(hov) and hov.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		hov.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	p95_set = []
	p95_acc = 0.0
	p95_step = 0.0
var p95_n: = 0
var p95_want: = 0.0


var p126_party: = false




const P208_TITLE_DEFAULT: = Color("#F2E38B")
var p208_title: = ""
var p208_title_col: = ""


func p208_title_from(d: Dictionary) -> void :
	if d.has("title"):
		var t = d.get("title")
		if t is Dictionary:
			p208_title = str(t.get("text", "")).strip_edges().to_upper() if t.get("text") != null else ""
			p208_title_col = str(t.get("color", "")).strip_edges() if t.get("color") != null else ""
		else:
			p208_title = "" if t == null else str(t).strip_edges().to_upper()
	if d.has("color") and d.has("title") and not (d.get("title") is Dictionary):
		p208_title_col = "" if d.get("color") == null else str(d.get("color")).strip_edges()
	if d.has("titleColor"):
		p208_title_col = "" if d.get("titleColor") == null else str(d.get("titleColor")).strip_edges()
	rich_from(d)

func p208_title_color() -> Color:
	if p208_title_col != "" and Color.html_is_valid(p208_title_col):
		return Color.html(p208_title_col)
	return P208_TITLE_DEFAULT





static var p212_by_file: = {}

func p212_pet_row(k: String) -> Dictionary:
	if not k.begins_with("pet_") or k.begins_with("pet_aries_"):
		return {}
	var cut: = k.rfind("_")
	var base: = k.substr(0, cut) if cut > 0 and k.substr(cut + 1).is_valid_int() else k
	if p212_by_file.is_empty():
		var mods: Dictionary = modelmap()
		for key in mods:
			var row = mods[key]
			if row is Dictionary and str(row.get("file", "")).begins_with("pets/"):
				var f: = str(row.file).substr(5)
				var slot: = "gpet:" + f if str(key).begins_with("pet_aries_") else "pet:" + f
				if not p212_by_file.has(slot):
					p212_by_file[slot] = row
	if kind == "growth_pet" and p212_by_file.has("gpet:" + base):
		return p212_by_file["gpet:" + base]
	if kind == "pet" and not modelmap().has(base) and p212_by_file.has("pet:" + base):
		return p212_by_file["pet:" + base]
	return {}



const P212_GLIDE_U: = 80.0
func p212_pet_glide(d: Dictionary) -> bool:
	if not (kind == "growth_pet" or kind == "pet") or d.get("x") == null or d.get("z") == null:
		return false
	var dist: = Vector2(float(d.x) - bx, float(d.z) - bz).length()
	if dist < 0.5 or dist > P212_GLIDE_U:
		return false
	on_move({"fx": bx, "fz": bz, "tx": float(d.x), "tz": float(d.z), "speed": maxf(25.0, dist / 0.6)})
	return true




var p221_no_face: = false
var p221_lift: = 0.0



const P224_RARITY_SCALE: = {"champion": 1.5, "giant": 3.0, "elite": 1.7}






var p398_lite: = false
var p398_app: = {}
var p398_mount = null
var p398_full_at: = 0

func p398_build_body() -> void :
	var app: Dictionary = p398_app
	chr = CharacterScript.new()
	chr.p131_allow = true
	add_child(chr)
	var eq = app.get("equip", {})

	chr.setup(str(app.get("style", model_key)), eq if eq is Dictionary else {}, app.get("plus"))
	anim = EntAnim.new(chr.anim, true)
	anim.p_ent_ref = weakref(self)
	anim.female = chr.female
	anim.set_body(chr.style)
	set_weapon(str(eq.get("weapon", "")) if eq is Dictionary and eq.get("weapon") != null else "")

	if p398_mount is Dictionary:
		set_mount(p398_mount)
	p398_full_at = Time.get_ticks_msec()


func p398_take_appearance(app: Dictionary) -> void :
	for k in app:
		p398_app[k] = app[k]

func p398_promote() -> void :
	if not p398_lite or kind != "player":
		return
	p398_lite = false
	p398_build_body()
	_label_key = 0
	_label_y = -1.0
	if anim:
		if dead:
			if not _p19z_die_swap(true):
				anim.die(true)
		else:
			anim.update(_moving, speed)

func p398_demote() -> void :
	if p398_lite or kind != "player" or chr == null:
		return
	p398_lite = true
	if mnt:
		_clear_mount()
	mount_key = ""
	remove_child(chr)
	chr.queue_free()
	chr = null
	anim = null
	_label_sk = null
	_label_key = 0
	_label_y = -1.0





static var p398_style_y: = {}
var p398_hidden: = false

func p398_lite_label_y(anchor: float) -> float:
	var st: = str(p398_app.get("style", model_key))
	var mk: = str((p398_mount as Dictionary).get("modelKey", "")) if p398_mount is Dictionary else ""
	if mk != "" and p398_style_y.has(st + "|" + mk):
		return float(p398_style_y[st + "|" + mk])
	if p398_style_y.has(st):
		return float(p398_style_y[st])
	if not p398_style_y.is_empty():
		var sum: = 0.0
		for k in p398_style_y:
			sum += float(p398_style_y[k])
		return sum / float(p398_style_y.size())
	return maxf(anchor, 2.8)





static func p415_sane_rest(n: Node) -> void :
	for sk in n.find_children("*", "Skeleton3D", true, false):
		var s3: = sk as Skeleton3D
		for i in s3.get_bone_count():
			var r: = s3.get_bone_rest(i)
			if not r.origin.is_finite() or r.origin.length() > 100000.0:
				r.origin = Vector3.ZERO
				s3.set_bone_rest(i, r)
				s3.set_bone_pose_position(i, Vector3.ZERO)




const RICH_TIERS: = ["", "bronze", "silver", "gold", "platinum", "diamond"]
var rich_tier: = ""

func rich_from(d: Dictionary) -> void :
	for kk in ["richTier", "rich", "vipTier", "vip"]:
		if d.has(kk):
			var v = d.get(kk)
			if v is Dictionary:
				v = v.get("tier", v.get("name"))
			if v == null:
				rich_tier = ""
			elif (v is int or v is float):
				rich_tier = RICH_TIERS[clampi(int(v), 0, 5)]
			else:
				var t: = str(v).strip_edges().to_lower()
				rich_tier = t if t in RICH_TIERS else ""
			return


var p_drop_ap: AnimationPlayer = null
var p_drop_on: = true

func p_drop_seen(on: bool) -> void :
	p_drop_on = on
	if p_drop_ap != null and is_instance_valid(p_drop_ap):
		if on:
			p_drop_ap.play()
		else:
			p_drop_ap.pause()
var p_drop_t: = 0.0






var p_vis_on: = true
var p_vis_off_at: = 0

func p_vis_setup() -> void :
	var vn: = VisibleOnScreenNotifier3D.new()
	vn.aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3.0, maxf(2.5, height + 1.5), 3.0))
	vn.screen_entered.connect(p_vis_seen.bind(true))
	vn.screen_exited.connect(p_vis_seen.bind(false))
	add_child(vn)

func p_vis_mixers() -> Array:
	var out: Array = []
	if anim != null:
		for k in ["ap", "mnt"]:
			var m = anim.get(k)
			if m is AnimationMixer and is_instance_valid(m) and not out.has(m):
				out.append(m)
	if mob_anim != null and is_instance_valid(mob_anim) and not out.has(mob_anim):
		out.append(mob_anim)
	if chr != null and is_instance_valid(chr) and chr.get("_fx") is Dictionary:
		for st in (chr._fx as Dictionary).values():
			for ap in (st as Dictionary).get("players", []):
				if ap is AnimationMixer and is_instance_valid(ap) and not out.has(ap):
					out.append(ap)
	return out

func p_vis_seen(on: bool) -> void :
	if is_self or on == p_vis_on:
		p_vis_on = on
		return
	p_vis_on = on
	if not p_vis_enabled:
		return
	var now: = Time.get_ticks_msec()
	if not on:
		p_vis_off_at = now
		for m in p_vis_mixers():
			(m as AnimationMixer).active = false
		return
	var away: = clampf((now - p_vis_off_at) / 1000.0, 0.0, 5.0)
	p_vis_back += 1
	for m in p_vis_mixers():
		var am: = m as AnimationMixer
		if am.active:
			continue
		am.active = true
		if away > 0.0:
			am.advance(away)

static var p_vis_enabled: = true
static var p_vis_back: = 0


func p_transport_corpse_off() -> void :
	if not is_inside_tree():
		return
	get_tree().create_timer(3.2).timeout.connect( func():
		if is_instance_valid(self) and dead:
			visible = false
			p398_hidden = true)


const P_MM: = preload("res://scripts/movement/move_metrics.gd")
const P_CLK: = preload("res://scripts/movement/move_clock.gd")




const P2B_GAP: = 1.5
func p2b_catch(gap: float) -> float:
	if gap <= P2B_GAP:
		return 1.2
	if now_ms() < _p5_boost_until:
		return minf(2.0, 1.2 + 0.3 * (gap - P2B_GAP))
	return minf(1.6, 1.2 + 0.2 * (gap - P2B_GAP))

func p2b_share(e: float) -> float:
	if kind != "player" or e <= P2B_GAP:
		return 0.35
	if now_ms() < _p5_boost_until:
		return minf(0.9, 0.35 + 0.2 * (e - P2B_GAP))
	return minf(0.6, 0.35 + 0.125 * (e - P2B_GAP))





const P6_MIN: = 0.5
const P6_MAX: = 1.5
const P6_STILL: = 0.3

func p6_pace(legp: float) -> float:
	if kind != "player" or _vel_s < P6_STILL:
		return legp
	return p6_of(_vel_s)

func p6_of(drawn: float) -> float:
	var base: = _p21i_plain if _p21i_plain > 0.0 else P21I_PLAIN_DEFAULT
	return clampf(drawn / base, P6_MIN, p6_cap)



static var p6_cap: = P6_MAX





const P5_GAP: = 300.0
const P5_CAP: = 450.0

func p5_joy(last: Dictionary) -> bool:
	if kind != "player" or _p18s.size() < 2:
		return false
	if last.has("ex") and Vector2(float(last.ex) - float(last.x), float(last.ez) - float(last.z)).length() > P5_LEG_U:
		return false
	return float(last.t) - float(_p18s[-2].t) < P5_GAP

func p5_dist(age: float, v: float) -> float:
	var cap: = P5_CAP / 1000.0
	if age <= cap:
		return age * v
	var extra: = age - cap
	if extra >= P19C_EASE:
		return cap * v + v * P19C_EASE * 0.5
	return cap * v + v * (extra - extra * extra / (2.0 * P19C_EASE))



const P5_BOOST_MS: = 1000.0
var _p5_capped: = false
var _p5_boost_until: = 0.0





const P2C_WIN_MS: = 3000.0
const P2C_MAX_N: = 240
const P2C_PCT: = 0.95
const P2C_MARGIN: = 40.0
const P2C_MIN: = 60.0
static var p2c_ring: Array = []
static var _p2c_frame: = -1
static var _p2c_val: = -1.0

static func p2c_delay() -> float:
	var f: = Engine.get_process_frames()
	if f == _p2c_frame:
		return _p2c_val
	_p2c_frame = f
	var now: = float(Time.get_ticks_msec())
	while not p2c_ring.is_empty() and now - float(p2c_ring[0][0]) > P2C_WIN_MS:
		p2c_ring.pop_front()
	if p2c_ring.size() < 8:
		_p2c_val = -1.0
		return _p2c_val
	var v: Array = []
	for e in p2c_ring:
		v.append(float(e[1]))
	v.sort()
	var p: = float(v[mini(v.size() - 1, int(P2C_PCT * (v.size() - 1)))])
	_p2c_val = clampf(p + P2C_MARGIN, P2C_MIN, P43_MAX)
	return _p2c_val






const P5_LEG_U: = 30.0




static func p_bd(d: Dictionary) -> float:
	var v = d.get("bd")
	if not (v is int or v is float):
		return 0.0
	var b: = float(v)
	return b if is_finite(b) and b > 0.0 and b <= 3000.0 else 0.0
