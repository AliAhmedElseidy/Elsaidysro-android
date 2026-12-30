extends Node3D
const MatFix: = preload("res://scripts/matfix.gd")
const ItemGlow: = preload("res://scripts/item_glow.gd")












const SCALE: = 0.15
const N3: = 0.15
static var ITEMS: = {}
static var _scene_cache: = {}





static var self_plus_from_inventory: = true

var style: = ""
var female: = false
var skel: Skeleton3D
var anim: AnimationPlayer
var body: Node3D
var _parts: = {}
var _equipped: = {}
var _plus: = {}
var _fx: = {}
var _glows: Array = []
var _companions: = {}
var _companion_moving: = false
var _pending: Array = []
var _cur_clip: = ""
var stance: = ""

static func item_defs() -> Dictionary:
	if ITEMS.is_empty():
		ITEMS = JSON.parse_string(FileAccess.get_file_as_string("res://data/item_visuals.json"))
		var p288_of: Dictionary = load("res://scripts/ui/item_db.gd").P288_GIFT_OF
		for g in p288_of:
			p288_alias(g, str(p288_of[g]))
	return ITEMS

static func scene(path: String) -> PackedScene:
	p21d_used[path] = Time.get_ticks_msec()
	if not _scene_cache.has(path):
		var p_t0: = Time.get_ticks_usec()
		_scene_cache[path] = load(path) if ResourceLoader.exists(path) else null
		Bench.p_sync_load(path, Time.get_ticks_usec() - p_t0)
	return _scene_cache[path]

func _ready() -> void :
	set_process( not _glows.is_empty() or not _companions.is_empty())

func _notification(what: int) -> void :
	if what == NOTIFICATION_ENTER_TREE and not _pending.is_empty():
		_flush_pending.call_deferred()
	elif what == NOTIFICATION_PREDELETE:
		p131_release()

func setup(p_style: String, equip: Dictionary = {}, plus = null) -> void :
	style = p_style
	female = style.contains("woman")
	var ps: = p_scene("res://assets/characters/%s/base.glb" % style)
	var swap: = ""
	if ps == null:


		var PB = load("res://scripts/ui/login/preset_body.gd")
		if PB.needs_swap(style):
			swap = style
			ps = p_scene("res://assets/characters/%s/base.glb" % PB.base_style(style))
	if ps == null:
		ps = p_scene("res://assets/characters/chinaman_warrior/base.glb")
	body = ps.instantiate()
	MatFix.apply(body, 1.0)
	body.scale = Vector3.ONE * SCALE
	add_child(body)
	skel = body.find_child("Skeleton3D", true, false)
	anim = body.find_child("AnimationPlayer", true, false)
	if swap != "":
		load("res://scripts/ui/login/preset_body.gd").swap_body(self, swap)
	apply_equip(equip, plus)
	p131_schedule()
	p173_job_final()






func apply_equip(equip: Dictionary, plus = null) -> void :
	for slot in _equipped.keys():
		if str(slot).begins_with("devil_") or str(slot).begins_with("job_"):
			continue
		if not equip.has(slot) or equip[slot] == null:
			unequip(slot)
	for slot in equip:
		var iid: String = str(equip[slot]) if equip[slot] != null else ""
		var p: = _plus_of(plus, slot)
		if iid != "" and (_equipped.get(slot, "") != iid or int(_plus.get(slot, 0)) != p):
			equip_item(slot, iid, p)
	p208_wing_sync.call_deferred()


func set_plus(plus) -> void :
	for slot in _equipped.keys():
		var p: = _plus_of(plus, slot)
		if int(_plus.get(slot, 0)) != p:
			equip_item(slot, _equipped[slot], p)

static func _plus_of(plus, slot: String) -> int:
	if plus is Dictionary and plus.get(slot) != null:
		return int(plus[slot])
	return 0

func _set_loop(clip: String) -> void :
	if anim and anim.has_animation(clip):
		EntAnim.p_set_loop(anim.get_animation(clip), Animation.LOOP_LINEAR)

func set_heading(rot_y: float) -> void :
	rotation.y = PI - rot_y


func unequip(slot: String) -> void :
	var st: Dictionary = _fx.get(slot, {})
	st["dead"] = true
	for h in st.get("handles", []):
		if is_instance_valid(h):
			h.stop()
	if st.get("glow") != null:
		st.glow.stop()
		_glows.erase(st.glow)
	for ap in st.get("players", []):
		if is_instance_valid(ap):
			ap.stop()
	_fx.erase(slot)
	for n in _parts.get(slot, []):
		if is_instance_valid(n):
			n.queue_free()
	_parts.erase(slot)
	_parts.erase(slot + "#hides")
	_equipped.erase(slot)
	_plus.erase(slot)
	_companions.erase(slot)
	_refresh_hides()
	set_process( not _glows.is_empty() or not _companions.is_empty())








func equip_item(slot: String, item_id: String, plus: int = 0) -> void :
	p_eq_n += 1
	unequip(slot)
	if item_id == "" or item_id == "null":
		return
	_equipped[slot] = item_id
	_plus[slot] = plus
	var def: Dictionary = item_defs().get(item_id, {})
	if def.is_empty() and load("res://scripts/ui/item_db.gd").abyss_alias(item_id) != "":
		def = item_defs().get(load("res://scripts/ui/item_db.gd").abyss_alias(item_id), {})
	if def.is_empty():
		return
	var vis: Dictionary = def.v.get("female" if female else "male", {})
	var model: String = vis.get("model", "")
	if model == "":
		return
	var ps: = p_scene("res://assets/" + model)
	if ps == null:
		return
	var inst: Node = ps.instantiate()
	MatFix.apply(inst, 1.0)
	var added: Array = []
	var st: = {"handles": [], "players": [], "log": [], "item": item_id}
	_fx[slot] = st
	var compound = vis.get("compound")
	if def.kind == "skinned":
		var src_skel: Skeleton3D = inst.find_child("Skeleton3D", true, false)
		var devil_fix: = str(def.get("type", "")) == "devil"
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m: = mi as MeshInstance3D
			var sk: = m.skin.duplicate() if m.skin else null
			if sk and src_skel:
				for b in sk.get_bind_count():
					if sk.get_bind_name(b) == &"":
						sk.set_bind_name(b, src_skel.get_bone_name(sk.get_bind_bone(b)))
					sk.set_bind_bone(b, -1)
				if devil_fix:
					m.mesh = _devil_mesh(m.mesh)
					_devil_mirror_binds(sk)


				if _same_binds(sk, _base_skin_named()):
					sk = _base_skin_named()
			m.get_parent().remove_child(m)
			m.owner = null
			skel.add_child(m)
			m.skin = sk
			m.skeleton = NodePath("..")
			added.append(m)
		inst.free()
		var sk_amb: Array = vis.get("ambient", [])
		if not sk_amb.is_empty():
			_when_in_tree(_start_ambient.bind(st, sk_amb, [skel], "%s:%s" % [slot, item_id]))
	elif compound is Dictionary:
		var r: = _attach_rig(inst, str(def.get("attachBone", compound.get("wearerBone", ""))))
		if r.is_empty():
			return
		added.append(r.ba)
		var adj = def.get("attachAdjust", def.get("adj"))
		if adj is Dictionary and adj.get("rotateDeg") is Array:

			var q: = _euler_basis(adj.rotateDeg)
			for n in r.nodes:
				n.basis = n.basis * q

		for ap in r.players:
			st.players.append(ap)
			var lst: PackedStringArray = ap.get_animation_list()
			for an in lst:
				EntAnim.p_set_loop(ap.get_animation(an), Animation.LOOP_LINEAR)
			if lst.size() > 0:
				ap.play(lst[0])
		var amb: Array = compound.get("ambient", [])
		if not amb.is_empty():
			_when_in_tree(_start_ambient.bind(st, amb, r.nodes, "%s:%s" % [slot, item_id]))
	elif def.kind == "attachment":
		var bone_name: String = def.get("attachBone", def.get("bone", "Bip01 R HandMid"))
		if skel.find_bone(bone_name) < 0:
			inst.free()
			return
		var ba: = _bone_node(skel, bone_name)
		added.append(ba)
		var tops: = _move_children(inst, ba)
		inst.free()
		var first_mesh: = _first_mesh(tops)
		var adj = def.get("attachAdjust", def.get("adj"))
		var rot_deg = adj.get("rotateDeg") if adj is Dictionary else null
		if first_mesh and rot_deg is Array:
			first_mesh.basis = first_mesh.basis * _euler_basis(rot_deg)

		var off = def.get("offhand") if def.get("type", "") == "weapon" else null
		var off_fx: Array = []
		if off is Dictionary:
			var ops: = p_scene("res://assets/" + str(off.model))
			var ob: = str(off.get("attachBone", ""))
			if ops and skel.find_bone(ob) >= 0:
				var oi: Node = ops.instantiate()
				MatFix.apply(oi, 1.0)
				var oba: = _bone_node(skel, ob)
				added.append(oba)
				var otops: = _move_children(oi, oba)
				oi.free()
				tops.append_array(otops)
				var off_mesh: = _first_mesh(otops)
				var oadj = off.get("attachAdjust")
				if off_mesh and oadj is Dictionary and oadj.get("rotateDeg") is Array:
					off_mesh.basis = off_mesh.basis * _euler_basis(oadj.rotateDeg)
				if off_mesh:
					off_fx = [off_mesh, oadj.get("rotateDeg") if oadj is Dictionary else null]
		var typ: = str(def.get("type", ""))
		if typ == "weapon" or typ == "shield":

			var rows: Array = []
			if def.get("rareFx") is Array:
				rows.append_array(def.rareFx)
			if def.get("enchantFx") is Array:
				for e in def.enchantFx:
					if plus >= int(e.get("threshold", 0)):
						rows.append(e)
			var fx_mesh: = _first_mesh(tops)
			if not rows.is_empty() and fx_mesh:
				_when_in_tree(_start_weapon_fx.bind(st, fx_mesh, rows, rot_deg))

			if not rows.is_empty() and not off_fx.is_empty() and off_fx[0] != fx_mesh:
				_when_in_tree(_start_weapon_fx.bind(st, off_fx[0], rows, off_fx[1]))

			var mg = def.get("meshGlow")
			if mg is Array and not mg.is_empty():
				var gm: Array = []
				for c in tops:
					if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
						gm.append(c)
				var g = ItemGlow.start(gm, mg, plus)
				st["glow"] = g
				st["glow_note"] = "tier +%d" % g.tier if g != null else "plus %d below the lowest tier" % plus
				if g != null:
					_glows.append(g)
	else:
		inst.free()
		return

	var comp = def.get("companion") if def.get("type", "") == "avatar" else null
	if comp is Dictionary:
		var cps: = p_scene("res://assets/" + str(comp.model))
		if cps:
			var ci: Node = cps.instantiate()
			MatFix.apply(ci, 1.0)
			var cr: = _attach_rig(ci, str(comp.get("bone", "")))
			if not cr.is_empty():
				added.append(cr.ba)
				st.players.append_array(cr.players)
				_companions[slot] = cr.players
				_update_companions(_body_moving(), true)
	_parts[slot] = added
	_parts[slot + "#hides"] = vis.get("hides", [])

	if riding and (slot == "weapon" or slot == "shield"):
		for n in added:
			n.visible = false
	_refresh_hides()
	set_process( not _glows.is_empty() or not _companions.is_empty())


static func _euler_basis(r: Array) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(float(r[0])), deg_to_rad(float(r[1])), deg_to_rad(float(r[2]))), EULER_ORDER_YXZ)

static func _first_mesh(tops: Array) -> Node3D:
	for c in tops:
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			return c
	return null


static func _move_children(inst: Node, to: Node) -> Array:
	var tops: Array = []
	for c in inst.get_children():
		for sub in c.find_children("*", "", true, false):
			sub.owner = null
		c.owner = null
		inst.remove_child(c)
		to.add_child(c)
		tops.append(c)
	return tops


static func _bone_node(sk: Skeleton3D, bone_name: String) -> BoneAttachment3D:
	var ba: = BoneAttachment3D.new()
	ba.bone_name = bone_name
	sk.add_child(ba)
	return ba




func _attach_rig(inst: Node, bone_name: String) -> Dictionary:
	if bone_name == "" or skel.find_bone(bone_name) < 0:
		inst.free()
		return {}
	var ba: = _bone_node(skel, bone_name)
	var nodes: Array = []
	var players: Array = []
	for c in _move_children(inst, ba):
		if c is AnimationPlayer:
			players.append(c)
		elif c is Node3D:
			nodes.append(c)
	inst.free()
	return {"ba": ba, "nodes": nodes, "players": players}

func _when_in_tree(cb: Callable) -> void :
	if is_inside_tree():
		cb.call()
	else:
		_pending.append(cb)

func _flush_pending() -> void :
	var q: = _pending
	_pending = []
	for cb in q:
		cb.call()







func _start_weapon_fx(st: Dictionary, mesh: Node3D, rows: Array, rot_deg) -> void :
	if st.get("dead", false) or not is_instance_valid(mesh):
		return
	var desc: = mesh.find_children("*", "Node3D", true, false)
	for row in rows:
		var bone: = str(row.get("bone", ""))
		var s: Node3D = null
		if bone != "":
			for d in desc:
				if String(d.name).ends_with(bone):
					s = d
					break
		var c: Node3D = s if s else mesh
		if s and rot_deg is Array and float(rot_deg[1]) == 180.0:
			var fix: = Node3D.new()
			fix.name = String(s.name) + "_glowfix"
			s.get_parent().add_child(fix, true)
			var ry: = Basis(Vector3.UP, PI)
			fix.transform = Transform3D(ry * Basis(s.quaternion) * ry, s.position)
			c = fix
		var opts: = {"loop": true, "duration_ms": 1200.0, "scale_u": float(row.get("rawScale", 100)) / 100.0, 
			"frame": FxPlayer.Frame.BONE}
		if row.get("offset") is Array:
			var o: Array = row.offset
			opts["offset"] = Vector3(float(o[0]), float(o[1]), float(o[2])) * N3

		var t: = {"node": c, "opts": opts, "graph": str(row.graph), "h": null}
		_wfx_add(st, t)
		st.log.append({"kind": "enchantFx" if row.has("threshold") else "rareFx", "graph": str(row.graph), 
			"bone": bone, "node": String(c.name), "scale_u": opts.scale_u, "alive": false})







const WFX_MAX: = 5
const WFX_RANGE: = 40.0
static var _wfx: Array = []
static var _wfx_node: Node = null
static var wfx_self: Node = null
var wfx_always: = false

func _wfx_add(st: Dictionary, t: Dictionary) -> void :
	for e in _wfx:
		if e.st == st:
			e.t.append(t)
			if e.on:
				_wfx_play(e, t)
			_wfx_arm()
			return
	var e: = {"chr": self, "st": st, "t": [t], "on": false}
	_wfx.append(e)
	if wfx_always or self == wfx_self:
		_wfx_set(e, true)
	_wfx_arm()

static func _wfx_play(e: Dictionary, t: Dictionary) -> void :
	if t.h != null or not is_instance_valid(t.node) or not (t.node as Node).is_inside_tree():
		return
	p_wfx_n += 1
	t.h = p420_fx2_play(t) if p420_fx2 else null
	if t.h == null:
		t.h = FxPlayer.play(str(t.graph), t.node, t.opts)
	if t.h != null:
		e.st.handles.append(t.h)

static func _wfx_set(e: Dictionary, on: bool) -> void :
	e.on = on
	for t in e.t:
		if on:
			_wfx_play(e, t)
		elif t.h != null:
			if is_instance_valid(t.h):
				t.h.stop()
			e.st.handles.erase(t.h)
			t.h = null

static func _wfx_arm() -> void :
	if _wfx_node != null and is_instance_valid(_wfx_node):
		return
	var tree: = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var tm: = Timer.new()
	tm.wait_time = 0.5
	tm.autostart = true
	tm.timeout.connect(_wfx_tick)
	_wfx_node = tm
	tree.root.add_child.call_deferred(tm)

static var _ambs: Array = []

static func _wfx_tick() -> void :
	var ak: Array = []
	for m in _ambs:
		if bool(m.st.get("dead", false)) or not is_instance_valid(m.a):
			continue
		ak.append(m)
		if not m.h.is_alive() and (m.a as Node3D).is_inside_tree():
			m.st.handles.erase(m.h)
			m.h = FxPlayer.play(str(m.row.graph), m.a, {"loop": true, "duration_ms": 4000.0, "flip_x": true, 
				"link_pos_only": true, "frame": FxPlayer.Frame.BONE})
			m.st.handles.append(m.h)
	_ambs = ak
	var cam: Camera3D = null
	var tree: = Engine.get_main_loop() as SceneTree
	if tree != null:
		cam = tree.root.get_viewport().get_camera_3d()
	var ranked: Array = []
	var keep: Array = []
	for e in _wfx:
		var c = e.chr
		if not is_instance_valid(c) or bool(e.st.get("dead", false)):
			continue
		keep.append(e)
		if c.wfx_always or c == wfx_self:
			if not e.on:
				_wfx_set(e, true)
			else:
				_wfx_revive(e)
			continue
		var d: = INF
		if cam != null and (c as Node3D).is_inside_tree() and (c as Node3D).is_visible_in_tree():
			d = cam.global_position.distance_to((c as Node3D).global_position)
		ranked.append([d, e])
	_wfx = keep
	ranked.sort_custom( func(a, b): return a[0] < b[0])
	var chars_on: = {}
	for r in ranked:
		var want: bool = r[0] <= WFX_RANGE and (chars_on.has(r[1].chr) or chars_on.size() < WFX_MAX)
		if want:
			chars_on[r[1].chr] = true
		if want != bool(r[1].on):
			_wfx_set(r[1], want)
		elif want:
			_wfx_revive(r[1])



static func _wfx_revive(e: Dictionary) -> void :
	for t in e.t:
		if t.h != null and ( not is_instance_valid(t.h) or not t.h.is_alive()) and bool((t.opts as Dictionary).get("loop", false)):
			e.st.handles.erase(t.h)
			t.h = null
			_wfx_play(e, t)







func _start_ambient(st: Dictionary, amb: Array, nodes: Array, key: String) -> void :
	if st.get("dead", false):
		return
	for row in amb:
		var marker: = str(row.get("marker", ""))
		var hits: Array = []
		for n in nodes:
			if not is_instance_valid(n):
				continue
			var all: Array = [n]
			all.append_array(n.find_children("*", "Node3D", true, false))
			for d in all:
				var nm: = String(d.name)
				if nm == marker or nm.ends_with("_" + marker):
					hits.append([d])
				if d is Skeleton3D and (d as Skeleton3D).find_bone(marker) >= 0:
					hits.append([d, marker])
		if hits.size() != 1:
			push_error("[ambientFx] marker '%s' unresolved or ambiguous in %s - effect suppressed (fail-closed)" % [marker, key])
			st.log.append({"kind": "ambient", "graph": str(row.graph), "bone": marker, "alive": false})
			continue
		var m: Node3D = hits[0][0]
		if hits[0].size() == 2:
			m = _bone_node(hits[0][0], marker)
			m.name = marker + "_marker"
		var a: = Node3D.new()
		a.name = marker + "_ambient"
		m.add_child(a)
		var p: Array = row.get("position", [0, 0, 0])
		a.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		if row.get("rotateDeg") is Array:
			a.basis = _euler_basis(row.rotateDeg)
		var bt: = float(row.get("birthTime", 0))
		if bt > 0.0:
			get_tree().create_timer(bt / 1000.0).timeout.connect(_play_ambient.bind(st, a, row))
		else:
			_play_ambient(st, a, row)

func _play_ambient(st: Dictionary, a: Node3D, row: Dictionary) -> void :
	if st.get("dead", false) or not is_instance_valid(a) or not a.is_inside_tree():
		return
	var h: = FxPlayer.play(str(row.graph), a, {"loop": true, "duration_ms": 4000.0, "flip_x": true, 
		"link_pos_only": true, "frame": FxPlayer.Frame.BONE})
	st.handles.append(h)
	_ambs.append({"st": st, "a": a, "row": row, "h": h})
	_wfx_arm()
	st.log.append({"kind": "ambient", "graph": str(row.graph), "bone": str(row.marker), "node": String(a.get_parent().name), "alive": h.is_alive()})


func _process(delta: float) -> void :


	if not is_visible_in_tree():
		return
	var t0: = Time.get_ticks_usec()
	var ms: = delta * 1000.0
	var ent = get_parent()
	if ent != null and ent.get("p_vis_on") == false:
		p_glow_ms += ms
	else:
		for g in _glows:
			g.step(ms + p_glow_ms)
		p_glow_ms = 0.0
	if not _companions.is_empty():
		_update_companions(_body_moving())
	Bench.padd("glow", Time.get_ticks_usec() - t0)


func _body_moving() -> bool:
	if anim == null:
		return false
	var c: = String(anim.current_animation)
	var leaf: = c.get_slice("/", c.get_slice_count("/") - 1)
	return c.begins_with("run") or c.begins_with("walk") or c.begins_with("ride_run") or leaf.begins_with("run") or leaf.begins_with("walk")


func _update_companions(moving: bool, force: = false) -> void :
	if moving == _companion_moving and not force:
		return
	_companion_moving = moving
	for slot in _companions:
		for ap in _companions[slot]:
			if not is_instance_valid(ap):
				continue
			var lst: PackedStringArray = ap.get_animation_list()
			var pick: = ""
			for an in lst:
				if an.ends_with("run" if moving else "stand"):
					pick = an
					break
			if pick == "" and lst.size() > 0:
				pick = lst[0]
			if pick != "" and ap.current_animation != pick:
				EntAnim.p_set_loop(ap.get_animation(pick), Animation.LOOP_LINEAR)
				ap.play(pick)


func fx_report() -> Dictionary:
	var out: = {}
	for slot in _fx:
		var st: Dictionary = _fx[slot]
		var clips: Array = []
		for ap in st.get("players", []):
			if is_instance_valid(ap):
				clips.append({"name": String(ap.current_animation), "playing": ap.is_playing(), 
					"pos": snappedf(ap.current_animation_position, 0.001)})
		var fx: Array = []
		for i in st.log.size():
			var e: Dictionary = st.log[i].duplicate()
			fx.append(e)
		var g = st.get("glow")
		out[slot] = {"item": st.get("item", ""), "plus": _plus.get(slot, 0), "fx": fx, "clips": clips, 
			"glow": ({"tier": g.tier, "materials": g.mats.size(), "factor": g.factor(), "uv": g.uv}
				if g != null else st.get("glow_note", null))}
	return out

var riding: = false
var hwan_hair: = false


var devil_on: = false
const DEVIL_HIDE_SLOTS: = ["head", "shoulder", "chest", "pants", "gloves", "boots", "avatarDress", "avatarHat", "avatarAttach"]


func set_devil_look(parts: Array) -> void :
	for slot in _equipped.keys():
		if str(slot).begins_with("devil_"):
			unequip(slot)
	devil_on = not parts.is_empty()
	for p in parts:
		var id: = "__devil__" + str(p[1])
		if not ITEMS.has(id):
			var vv: = {"model": str(p[1]), "hides": p[2]}
			ITEMS[id] = {"kind": "skinned", "type": "devil", "v": {"male": vv, "female": vv}}
		equip_item(str(p[0]), id)
	_refresh_hides()


func set_hands_visible(v: bool) -> void :
	riding = not v
	for slot in ["weapon", "shield"]:
		for n in _parts.get(slot, []):
			if is_instance_valid(n):
				n.visible = v


var _base_skin: Skin



func _base_skin_named() -> Skin:
	if _base_skin:
		return _base_skin
	for c in skel.get_children():
		if c is MeshInstance3D and c.skin:
			_base_skin = c.skin.duplicate()
			for b in _base_skin.get_bind_count():
				if _base_skin.get_bind_name(b) == &"":
					_base_skin.set_bind_name(b, skel.get_bone_name(_base_skin.get_bind_bone(b)))
				_base_skin.set_bind_bone(b, -1)
			break
	for c in skel.get_children():
		if c is MeshInstance3D and c.skin and _same_binds(c.skin, _base_skin, true):
			c.skin = _base_skin
	return _base_skin

func _same_binds(a: Skin, b: Skin, by_index: = false) -> bool:
	if a == null or b == null or a.get_bind_count() != b.get_bind_count():
		return false
	for i in a.get_bind_count():
		if not by_index and a.get_bind_name(i) != b.get_bind_name(i):
			return false
		if by_index and a.get_bind_name(i) == &"" and a.get_bind_bone(i) != skel.find_bone(b.get_bind_name(i)):
			return false
		var pa: = a.get_bind_pose(i)
		var pb: = b.get_bind_pose(i)
		if not pa.origin.is_equal_approx(pb.origin) or not pa.basis.is_equal_approx(pb.basis):
			if (pa.origin - pb.origin).length() > 0.001 or not (pa.basis.x - pb.basis.x).length() < 0.001\
			or not (pa.basis.y - pb.basis.y).length() < 0.001 or not (pa.basis.z - pb.basis.z).length() < 0.001:
				return false
	return true

func skin_bindings() -> int:
	var s: = {}
	for c in skel.get_children():
		if c is MeshInstance3D and c.skin:
			s[c.skin.get_instance_id()] = true
	return s.size()



func set_hwan_hair(v: bool) -> void :
	if hwan_hair != v:
		hwan_hair = v
		_refresh_hides()





static var _devil_mesh_cache: = {}

static func _devil_mesh(src: Mesh) -> Mesh:
	if src == null or not (src is ArrayMesh):
		return src
	if _devil_mesh_cache.has(src):
		return _devil_mesh_cache[src]
	var am: = src as ArrayMesh
	var out: = ArrayMesh.new()
	for si in am.get_surface_count():
		var arr: = am.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i] = Vector3( - v[i].x, v[i].y, - v[i].z)
		arr[Mesh.ARRAY_VERTEX] = v
		if arr[Mesh.ARRAY_NORMAL] is PackedVector3Array:
			var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in nn.size():
				nn[i] = Vector3( - nn[i].x, nn[i].y, - nn[i].z)
			arr[Mesh.ARRAY_NORMAL] = nn
		if arr[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
			var tt: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
			for i in range(0, tt.size(), 4):
				tt[i] = - tt[i]
				tt[i + 2] = - tt[i + 2]
			arr[Mesh.ARRAY_TANGENT] = tt
		var fmt: = am.surface_get_format(si) & ~ Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		out.add_surface_from_arrays(am.surface_get_primitive_type(si), arr, [], {}, fmt)
		out.surface_set_material(si, am.surface_get_material(si))
		out.surface_set_name(si, am.surface_get_name(si))
	_devil_mesh_cache[src] = out
	return out

static func _mirror_bone(n: String) -> String:
	if n.contains(" L "):
		return n.replace(" L ", " R ")
	if n.contains(" R "):
		return n.replace(" R ", " L ")
	return n

func _devil_mirror_binds(sk: Skin) -> void :
	var base: = _base_skin_named()
	var pose_of: = {}
	if base:
		for b in base.get_bind_count():
			pose_of[String(base.get_bind_name(b))] = base.get_bind_pose(b)
	var own: = {}
	for b in sk.get_bind_count():
		own[String(sk.get_bind_name(b))] = sk.get_bind_pose(b)
	for b in sk.get_bind_count():
		var n: = String(sk.get_bind_name(b))
		var mn: = _mirror_bone(n)
		if mn == n:
			continue
		if skel != null and skel.find_bone(mn) < 0:


			var up: = mn.rstrip("0123456789")
			if up != mn and skel.find_bone(up) >= 0:
				mn = up
			else:
				continue
		sk.set_bind_name(b, mn)
		if own.has(mn):
			sk.set_bind_pose(b, own[mn])
		elif pose_of.has(mn):
			sk.set_bind_pose(b, pose_of[mn])
		elif skel.find_bone(mn) >= 0:
			sk.set_bind_pose(b, skel.get_bone_global_rest(skel.find_bone(mn)).affine_inverse())

func _refresh_hides() -> void :
	var hidden: = {}
	for k in _p19b_hide_keys():
		for h in _parts[k]:
			hidden[h] = true
	for c in skel.get_children():
		if c is MeshInstance3D and c.get_parent() == skel and _is_base_part(c):
			var nm: = String(c.name)
			var hide: = hwan_hair and nm.ends_with("_hair")
			for h in hidden:
				if nm.ends_with("_" + h):
					hide = true
			c.visible = not hide

	for slot in DEVIL_HIDE_SLOTS:
		for n in _parts.get(slot, []):
			if is_instance_valid(n):
				n.visible = not p173_dv()
	_p18y_avatar_armor()
	p173_devil_parts()
	if p109_suit_on:
		for slot in p109_hides:
			for n in _parts.get(slot, []):
				if is_instance_valid(n):
					n.visible = false
	p173_job_final()
	p131_schedule()
	P_LIGHT.mark(self)

func _is_base_part(n: Node) -> bool:
	for k in _parts:
		if not str(k).ends_with("#hides") and n in _parts[k]:
			return false
	return true



func _p18y_avatar_armor() -> void :
	if p173_dv():
		return
	if p109_suit_on:
		for sl in ["chest", "pants", "shoulder", "gloves", "boots", "head"]:
			_p18y_show_slot(sl, true)
		for sl in _parts:
			if str(sl).begins_with("avatar") and not str(sl).ends_with("#hides"):
				_p18y_show_slot(str(sl), false)
		return
	var dress: = str(_equipped.get("avatarDress", "")) != ""
	var hat: = str(_equipped.get("avatarHat", "")) != ""
	_p18y_show_slot("chest", not dress)
	_p18y_show_slot("pants", not dress)
	_p18y_show_slot("shoulder", not dress)
	_p18y_show_slot("gloves", not dress)
	_p18y_show_slot("boots", not dress)
	_p18y_show_slot("head", not hat)

func _p18y_show_slot(slot: String, show: bool) -> void :
	for n in _parts.get(slot, []):
		if is_instance_valid(n):
			n.visible = show

func _p18y_armor_slot(part: String) -> String:
	match part:
		"torso_upper", "torso_lower", "chest", "body":
			return "chest"
		"pelvis", "thigh", "calf", "pants", "legs", "leg":
			return "pants"
		"arm_upper", "shoulder":
			return "shoulder"
		"arm_lower", "hand", "glove", "gloves":
			return "gloves"
		"foot", "feet", "boot", "boots", "ankle":
			return "boots"
		_:
			return ""




func _p19b_hide_keys() -> Array:
	var dress: = str(_equipped.get("avatarDress", "")) != "" and not p109_suit_on
	var hat: = str(_equipped.get("avatarHat", "")) != "" and not p109_suit_on
	var keys: Array = []
	for k in _parts:
		if not str(k).ends_with("#hides"):
			continue
		var slot: = str(k).trim_suffix("#hides")
		if p109_suit_on and (slot.begins_with("avatar") or slot.begins_with("devil_")):
			continue
		if p109_suit_on and p109_hides.has(slot):
			continue
		if dress and (slot == "chest" or slot == "pants" or slot == "shoulder" or slot == "gloves" or slot == "boots"):
			continue
		if hat and slot == "head":
			continue
		keys.append(k)
	return keys






static var p21d_used: = {}

static func p21d_trim(ttl_ms: float) -> int:
	var now: = float(Time.get_ticks_msec())
	var n: = 0
	var live: = p_live_paths()
	for p in _scene_cache.keys():
		if live.has(p):
			continue
		if now - float(p21d_used.get(p, 0.0)) > ttl_ms:
			_scene_cache.erase(p)
			p21d_used.erase(p)
			n += 1
	return n




var p109_suit_on: = false
var p109_hides: Array = []
var p109_key: = ""

func set_job_suit(key: String, parts: Array, hides: Array) -> void :
	if key == p109_key and (key == "" or p173_suit_present()):
		return
	p109_key = key
	for slot in _equipped.keys():
		if str(slot).begins_with("job_"):
			unequip(slot)
	p109_suit_on = not parts.is_empty()
	p109_hides = hides.duplicate() if p109_suit_on else []
	for p in parts:
		var id: = "__job__" + str(p[1])
		var vv: = {"model": str(p[1]), "hides": p206_body_hides(key)}
		ITEMS[id] = {"kind": "skinned", "type": "job", "v": {"male": vv, "female": vv}}
		equip_item(str(p[0]), id)
	_refresh_hides()
	p208_wing_sync.call_deferred()







static var p131_on: = true
static var _p131_cache: = {}
var p131_allow: = false
var _p131_mi: MeshInstance3D = null
var _p131_off: Array = []
var _p131_dirty: = false

func p131_schedule() -> void :
	if not p131_allow or _p131_dirty:
		return
	_p131_dirty = true
	_p131_merge.call_deferred()

func _p131_restore() -> void :
	for c in _p131_off:
		if is_instance_valid(c):
			(c as MeshInstance3D).layers = int(c.get_meta(&"p131_layers", 1))
	_p131_off = []

func _p131_merge() -> void :
	_p131_dirty = false
	if skel == null or not is_instance_valid(skel):
		return
	_p131_restore()
	var ent = get_parent()
	if not p131_on or ent == null or ent.get("is_self") == null or bool(ent.is_self):
		if _p131_mi != null:
			_p131_mi.visible = false
		return
	var bs: = _base_skin_named()
	var parts: Array = []
	for c in skel.get_children():
		if c is MeshInstance3D and c != _p131_mi and (c as MeshInstance3D).visible and (c as MeshInstance3D).skin == bs and (c as MeshInstance3D).mesh is ArrayMesh and (c as MeshInstance3D).material_override == null:
			parts.append(c)
	if parts.size() < 2:
		if _p131_mi != null:
			_p131_mi.visible = false
		return
	var key: = ""
	for c in parts:
		var m: ArrayMesh = (c as MeshInstance3D).mesh
		key += "%d:" % m.get_rid().get_id()
		for si in m.get_surface_count():
			var mt = (c as MeshInstance3D).get_active_material(si)
			key += "%d," % (mt.get_rid().get_id() if mt != null else 0)
		key += "|"
	if p_uber_on:
		key = "U%d|" % int(load("res://scripts/matfix.gd").p220_on) + key
	var am: ArrayMesh = _p131_cache.get(key)
	if am == null and p_uber_on:
		am = p_uber_mesh(parts)
		if am != null:
			_p131_cache[key] = am
	if am == null:
		am = ArrayMesh.new()
		var box: = AABB()
		var first: = true

		var groups: Array = []
		for c in parts:
			var mi: = c as MeshInstance3D
			var m: ArrayMesh = mi.mesh
			var ab: = m.get_aabb()
			box = ab if first else box.merge(ab)
			first = false
			for si in m.get_surface_count():
				var fmt: = m.surface_get_format(si) & (Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_BONES | Mesh.ARRAY_FORMAT_WEIGHTS | Mesh.ARRAY_FORMAT_INDEX | Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
				var mat: = mi.get_active_material(si)
				var prim: = m.surface_get_primitive_type(si)
				var g = null
				for gg in groups:
					if gg[0] == mat and gg[1] == fmt and gg[2] == prim and prim == Mesh.PRIMITIVE_TRIANGLES and (fmt & Mesh.ARRAY_FORMAT_INDEX) != 0:
						g = gg
						break
				if g == null:
					groups.append([mat, fmt, prim, [p_arrays(m, si)]])
				else:
					(g[3] as Array).append(p_arrays(m, si))
		for g in groups:
			var arrs: Array = g[3]
			var joined: Array = arrs[0] if arrs.size() == 1 else _p137_join(arrs)
			am.add_surface_from_arrays(g[2], joined, [], {}, int(g[1]) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			am.surface_set_material(am.get_surface_count() - 1, g[0])
		am.custom_aabb = box.grow(maxf(0.5, box.size.y))
		_p131_cache[key] = am
	if _p131_mi == null:
		_p131_mi = MeshInstance3D.new()
		_p131_mi.name = "p131_merged"
		skel.add_child(_p131_mi)
		P_LIGHT.mark(_p131_mi)
		_p131_mi.skeleton = NodePath("..")
	p131_use(key)
	_p131_mi.mesh = am
	_p131_mi.skin = bs
	_p131_mi.transform = (parts[0] as MeshInstance3D).transform
	_p131_mi.cast_shadow = (parts[0] as MeshInstance3D).cast_shadow
	_p131_mi.layers = (parts[0] as MeshInstance3D).layers | P_LIGHT.LAYER
	_p131_mi.visible = true
	if p_uber_on and not is_in_group(&"p131_uber"):
		add_to_group(&"p131_uber")
	for c in parts:
		if not c.has_meta(&"p131_layers"):
			c.set_meta(&"p131_layers", (c as MeshInstance3D).layers)
		(c as MeshInstance3D).layers = 0
		_p131_off.append(c)


static func _p137_join(arrs: Array) -> Array:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	var base: = 0
	for a in arrs:
		var nv: = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for t in Mesh.ARRAY_MAX:
			var v = a[t]
			if v == null:
				continue
			if t == Mesh.ARRAY_INDEX:
				var idx: PackedInt32Array = v
				if base != 0:
					idx = idx.duplicate()
					for i in idx.size():
						idx[i] += base
				out[t] = idx if out[t] == null else (out[t] as PackedInt32Array) + idx
			elif out[t] == null:
				out[t] = v.duplicate()
			else:
				out[t] = out[t] + v
		base += nv
	return out




func p173_dv() -> bool:
	return devil_on and not p109_suit_on

func p173_devil_parts() -> void :
	for slot in _parts:
		if str(slot).begins_with("devil_") and not str(slot).ends_with("#hides"):
			for n in _parts[slot]:
				if is_instance_valid(n):
					n.visible = not p109_suit_on

func p173_suit_present() -> bool:
	for slot in _equipped.keys():
		if str(slot).begins_with("job_"):
			return true
	return false






var _p173_q: = false

func p173_job_final() -> void :
	if _p173_q:
		return
	_p173_q = true
	_p173_job_check.call_deferred()

func _p173_job_check() -> void :
	_p173_q = false
	var ent = get_parent()
	if ent == null or not is_instance_valid(ent) or str(ent.get("kind")) != "player" or ent.get("chr") != self:
		return
	var jc = load("res://scripts/jobs/job_client.gd").instance
	var main = get_tree().current_scene if is_inside_tree() else null
	if jc == null or main == null or main.get("self_id") == null:
		return
	jc.p109_apply(ent, jc.job_of(int(ent.id), int(main.self_id)))





static var _p206_hides: = {}

static func p206_body_hides(key: String) -> Array:
	var job: = key.get_slice(":", 0)
	if _p206_hides.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/job_suits.json"))
		_p206_hides = (j.get("bodyHides") if j is Dictionary and j.get("bodyHides") is Dictionary else {"_": []})
	var h = _p206_hides.get(job, [])
	return (h as Array).duplicate() if h is Array else []





func p208_wing_dress() -> bool:
	var d: = str(_equipped.get("avatarDress", "")).to_lower()
	return d != "" and not p109_suit_on and (d.contains("wing") or d.contains("fairy"))

func p208_wing_sync() -> void :
	if not is_inside_tree():
		return
	var ent = get_parent()
	var an = ent.get("anim") if ent != null else null
	if an != null and an.has_method("p208_set_wing"):
		an.p208_set_wing("res://assets/anims/avatar_wing_%s.glb" % ("w" if female else "m") if p208_wing_dress() else "")


static func p288_alias(gift_id: String, base: String) -> void :
	if ITEMS.is_empty():
		return
	if not ITEMS.has(gift_id) and ITEMS.get(base) is Dictionary:
		ITEMS[gift_id] = ITEMS[base]





static var p420_fx2: = true
const P420_FX2: = preload("res://scripts/fx2/fx2_effect.gd")

static func p420_fx2_play(t: Dictionary):
	var efp: = str(t.graph).trim_prefix("fx/effects/").get_basename() + ".efp"
	var n: Node3D = t.node
	var gs: = n.global_transform.basis.get_scale()
	var k: = 1.0 / maxf(0.0001, (gs.x + gs.y + gs.z) / 3.0)
	var off: Vector3 = t.opts.get("offset", Vector3.ZERO)
	var h = P420_FX2.play(n, efp, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), off * k), float(t.opts.get("scale_u", 1.0)))
	if h != null:
		h.set_hold(true)
		h.global_transform = Transform3D(n.global_transform.basis.orthonormalized(), n.global_transform * (off * k))
	return h


const P_LIGHT: = preload("res://scripts/env/player_light.gd")


static var p_eq_n: = 0
static var p_wfx_n: = 0







static var _p131_users: = {}
var _p131_key: = ""

func p131_use(key: String) -> void :
	if key == _p131_key:
		return
	p131_release()
	_p131_key = key
	_p131_users[key] = int(_p131_users.get(key, 0)) + 1

func p131_release() -> void :
	if _p131_key == "":
		return
	var n: = int(_p131_users.get(_p131_key, 0)) - 1
	if n <= 0:
		_p131_users.erase(_p131_key)
		_p131_cache.erase(_p131_key)
	else:
		_p131_users[_p131_key] = n
	_p131_key = ""




static func p_adv_of(plus, slot: String) -> int:
	if not (plus is Dictionary) or plus.get("advPlus") == null:
		return 0
	var a = plus.advPlus
	if a is Dictionary:
		return int(a.get(slot, 0)) if a.get(slot) != null else 0
	return int(a) if slot == "weapon" and (a is int or a is float) else 0

static func p_with_adv(plus, adv):
	if adv == null:
		return plus
	var out: Dictionary = (plus as Dictionary).duplicate() if plus is Dictionary else {}
	out["advPlus"] = adv
	return out






static var p_uber_on: = true
static var _p_uber_shaders: = {}
static var _p_uber_mats: = {}
const P_UBER_MAX: = 8

static func p_uber_ok(mat) -> bool:
	if not (mat is StandardMaterial3D):
		return false
	var m: = mat as StandardMaterial3D
	if m.albedo_texture == null or m.next_pass != null:
		return false
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		return false
	for f in BaseMaterial3D.FEATURE_MAX:
		if m.get_feature(f):
			return false
	for f in BaseMaterial3D.FLAG_MAX:
		if f != BaseMaterial3D.FLAG_USE_TEXTURE_REPEAT and m.get_flag(f):
			return false
	if not m.get_flag(BaseMaterial3D.FLAG_USE_TEXTURE_REPEAT):
		return false
	if m.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
		return false
	if m.shading_mode != BaseMaterial3D.SHADING_MODE_PER_VERTEX and m.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
		return false
	if m.blend_mode != BaseMaterial3D.BLEND_MODE_MIX or m.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY:
		return false
	if m.depth_test != BaseMaterial3D.DEPTH_TEST_DEFAULT or m.stencil_mode != BaseMaterial3D.STENCIL_MODE_DISABLED:
		return false
	if m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or m.grow or m.proximity_fade_enabled:
		return false
	if m.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED or m.alpha_antialiasing_mode != BaseMaterial3D.ALPHA_ANTIALIASING_OFF:
		return false
	if m.metallic_texture != null or m.roughness_texture != null or m.roughness_texture_channel != BaseMaterial3D.TEXTURE_CHANNEL_RED:
		return false
	if m.metallic_texture_channel != BaseMaterial3D.TEXTURE_CHANNEL_RED:
		return false
	return true

static func p_uber_state(m: StandardMaterial3D) -> String:
	return "%d|%d|%.4f|%d|%d|%d|%s|%s|%s|%.4f|%.4f|%.4f" % [m.transparency, m.cull_mode, m.alpha_scissor_threshold, m.shading_mode, 
		m.diffuse_mode, m.specular_mode, m.albedo_color, m.uv1_scale, m.uv1_offset, m.roughness, m.metallic, m.metallic_specular]

static func p_uber_code(m: StandardMaterial3D, n: int) -> String:
	var filt: = "filter_linear_mipmap_anisotropic, repeat_enable"
	var cull: String = ["cull_back", "cull_front", "cull_disabled"][m.cull_mode]
	var dif: String = ["diffuse_burley", "diffuse_lambert", "diffuse_lambert_wrap", "diffuse_toon"][m.diffuse_mode]
	var spe: String = ["specular_schlick_ggx", "specular_toon", "specular_disabled"][m.specular_mode]
	var pv: = m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var scissor: = m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var c: = "shader_type spatial;\nrender_mode blend_mix, depth_draw_opaque, %s, %s, %s%s;\n" % [cull, dif, spe, ", vertex_lighting" if pv else ""]
	c += "uniform vec4 albedo : source_color;\n"
	c += "uniform sampler2D tex[%d] : source_color, %s;\n" % [n, filt]
	if scissor:
		c += "uniform float alpha_scissor_threshold : hint_range(0.0, 1.0, 0.001);\n"
	c += "uniform float roughness : hint_range(0.0, 1.0);\nuniform sampler2D texture_metallic : hint_default_white, %s;\nuniform vec4 metallic_texture_channel;\n" % filt
	c += "uniform sampler2D texture_roughness : hint_roughness_r, %s;\nuniform float specular : hint_range(0.0, 1.0, 0.01);\nuniform float metallic : hint_range(0.0, 1.0, 0.01);\n" % filt
	c += "uniform vec3 uv1_scale;\nuniform vec3 uv1_offset;\nvarying flat int slot;\n"
	c += "void vertex() {\n" + ("\tROUGHNESS = roughness;\n" if pv else "") + "\tUV = UV * uv1_scale.xy + uv1_offset.xy;\n\tslot = int(CUSTOM0.x + 0.5);\n}\n"
	c += "void fragment() {\n\tvec2 base_uv = UV;\n\tvec2 gx = dFdx(base_uv);\n\tvec2 gy = dFdy(base_uv);\n\tvec4 albedo_tex;\n"
	for i in n:
		c += "\t%sif (slot == %d) { albedo_tex = textureGrad(tex[%d], base_uv, gx, gy); }\n" % ["" if i == 0 else "else ", i, i]
	c += "\tALBEDO = albedo.rgb * albedo_tex.rgb;\n"
	c += "\tfloat metallic_tex = dot(texture(texture_metallic, base_uv), metallic_texture_channel);\n\tMETALLIC = metallic_tex * metallic;\n\tSPECULAR = specular;\n"
	c += "\tvec4 roughness_texture_channel = vec4(1.0, 0.0, 0.0, 0.0);\n\tfloat roughness_tex = dot(texture(texture_roughness, base_uv), roughness_texture_channel);\n\tROUGHNESS = roughness_tex * roughness;\n"
	if scissor:
		c += "\tALPHA *= albedo.a * albedo_tex.a;\n\tALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;\n"
	c += "}\n"
	return c


static func p_uber_material(m: StandardMaterial3D, texs: Array) -> ShaderMaterial:
	var n: = 4 if texs.size() <= 4 else P_UBER_MAX
	var tk: = p_uber_state(m) + "#"
	for t in texs:
		tk += "%d," % (t as Texture2D).get_rid().get_id()
	var sm: ShaderMaterial = _p_uber_mats.get(tk)
	if sm != null:
		return sm
	var sk: = p_uber_state(m) + "#%d" % n
	var sh: Shader = _p_uber_shaders.get(sk)
	if sh == null:
		sh = Shader.new()
		sh.code = p_uber_code(m, n)
		_p_uber_shaders[sk] = sh
	sm = ShaderMaterial.new()
	sm.shader = sh
	var padded: Array = texs.duplicate()
	while padded.size() < n:
		padded.append(texs[0])
	sm.set_shader_parameter("albedo", m.albedo_color)
	sm.set_shader_parameter("tex", padded)
	sm.set_shader_parameter("roughness", m.roughness)
	sm.set_shader_parameter("metallic", m.metallic)
	sm.set_shader_parameter("specular", m.metallic_specular)
	sm.set_shader_parameter("metallic_texture_channel", Plane(1, 0, 0, 0))
	sm.set_shader_parameter("uv1_scale", m.uv1_scale)
	sm.set_shader_parameter("uv1_offset", m.uv1_offset)
	if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		sm.set_shader_parameter("alpha_scissor_threshold", m.alpha_scissor_threshold)
	if _p_uber_mats.size() > 512:
		_p_uber_mats.clear()
	_p_uber_mats[tk] = sm
	return sm



func p_uber_mesh(parts: Array) -> ArrayMesh:
	var groups: = {}
	var order: Array = []
	var box: = AABB()
	var first: = true
	for c in parts:
		var mi: = c as MeshInstance3D
		var m: ArrayMesh = mi.mesh
		var ab: = m.get_aabb()
		box = ab if first else box.merge(ab)
		first = false
		for si in m.get_surface_count():
			var mat = mi.get_active_material(si)
			if not p_uber_ok(mat) or m.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				return null
			var fmt: = m.surface_get_format(si)
			var need: = Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_BONES\
			| Mesh.ARRAY_FORMAT_WEIGHTS | Mesh.ARRAY_FORMAT_INDEX
			if (fmt & need) != need:
				return null
			var w8: = (fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0
			var k: = p_uber_state(mat) + ("|w8" if w8 else "|w4")
			if not groups.has(k):
				groups[k] = {"mat": mat, "w8": w8, "texs": [], "surf": []}
				order.append(k)
			var gr: Dictionary = groups[k]
			var tx: Texture2D = (mat as StandardMaterial3D).albedo_texture
			var slot: int = gr.texs.find(tx)
			if slot < 0:
				gr.texs.append(tx)
				slot = gr.texs.size() - 1
			gr.surf.append([m, si, slot])
	var am: = ArrayMesh.new()
	for k in order:
		var gr: Dictionary = groups[k]
		var chunks: = {}
		for s in gr.surf:
			var ci: = int(s[2]) / P_UBER_MAX
			if not chunks.has(ci):
				chunks[ci] = []
			chunks[ci].append(s)
		for ci in chunks:
			var arrs: Array = []
			for s in chunks[ci]:
				var src: Array = p_arrays(s[0] as ArrayMesh, int(s[1]))
				var a: Array = []
				a.resize(Mesh.ARRAY_MAX)
				for t in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
					a[t] = src[t]
				var cu: = PackedFloat32Array()
				cu.resize((src[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
				cu.fill(float(int(s[2]) % P_UBER_MAX))
				a[Mesh.ARRAY_CUSTOM0] = cu
				arrs.append(a)
			var joined: Array = arrs[0] if arrs.size() == 1 else _p137_join(arrs)
			var flags: = Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			if bool(gr.w8):
				flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, joined, [], {}, flags)
			var lo: = int(ci) * P_UBER_MAX
			am.surface_set_material(am.get_surface_count() - 1, p_uber_material(gr.mat, (gr.texs as Array).slice(lo, lo + P_UBER_MAX)))
	am.custom_aabb = box.grow(maxf(0.5, box.size.y))
	return am


static func p_uber_relight() -> void :
	var tree: = Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(&"p131_uber", &"p131_schedule")
var p_glow_ms: = 0.0


var _p_used: = {}
static var _p_reg: Array = []

func p_scene(path: String) -> PackedScene:
	if _p_used.is_empty():
		_p_reg.append(weakref(self))
	_p_used[path] = true
	return scene(path)

static func p_live_paths() -> Dictionary:
	var live: = {}
	var keep: Array = []
	for w in _p_reg:
		var c = w.get_ref()
		if c == null or not is_instance_valid(c) or (c as Node).is_queued_for_deletion():
			continue
		keep.append(w)
		for p in c._p_used:
			live[p] = true
	_p_reg = keep
	return live


static var p_arr_cache: = {}
static var p_arr_bytes: = 0
const P_ARR_MAX: = 32 * 1024 * 1024

static func p_arrays(m: ArrayMesh, si: int) -> Array:
	var k: = "%d:%d" % [m.get_instance_id(), si]
	var e = p_arr_cache.get(k)
	if e != null:
		return e[0]
	var t0: = Time.get_ticks_usec()
	var a: = m.surface_get_arrays(si)
	var nv: = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if a[Mesh.ARRAY_VERTEX] is PackedVector3Array else 0
	var ni: = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] is PackedInt32Array else 0
	var b: = nv * 96 + ni * 4
	if p_arr_bytes + b > P_ARR_MAX:
		p_arr_cache.clear()
		p_arr_bytes = 0
	p_arr_cache[k] = [a, b]
	p_arr_bytes += b
	Bench.padd("mergeread", Time.get_ticks_usec() - t0)
	return a

static func p_arr_release() -> void :
	p_arr_cache.clear()
	p_arr_bytes = 0
