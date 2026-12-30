extends FxInstance









const FX2: = preload("res://scripts/fx2/fx2_effect.gd")
const FX2S: = preload("res://scripts/fx2/fx2_skill.gd")
const _FLIPZ: = Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))
const LOOP_TAIL_MS: = 3000

var fx2r: = true
var n = null
var efp: = ""
var _kill_applied: = false
var _released: = false

static var _has: = {}
static var _gid_of: = {}
static var _gid_ready: = false
static var _seed: = 2
static var stat: = {}

static func efp_for(rp: String) -> String:
	if _has.has(rp):
		return _has[rp]
	var e: = ""
	if rp.begins_with("res://assets/fx/effects/") and rp.ends_with(".json"):
		var c: = rp.trim_prefix("res://assets/fx/effects/").get_basename() + ".efp"
		if FileAccess.file_exists(FX2.particles_dir + c):
			e = c
	_has[rp] = e
	return e

static func group_for(efp_path: String) -> String:
	if not _gid_ready:
		_gid_ready = true
		FX2S.enabled("")
		for gid in FX2S._on.keys():
			var g: Dictionary = load("res://scripts/fx/skill_fx.gd").group(str(gid))
			var ps: = []
			for row in g.get("effects", []):
				ps.append(FX2S.efp_of(row.get("path")))
				ps.append(FX2S.efp_of(row.get("path2")))
			ps.append(FX2S.efp_of(g.get("hitEffect")))
			ps.append(FX2S.efp_of(g.get("hitEffectCritical")))
			for p in ps:
				if p != "" and not _gid_of.has(p):
					_gid_of[p] = str(gid)
	return str(_gid_of.get(efp_path, "_route"))

static func _bump(k: String) -> void :
	stat[k] = int(stat.get(k, 0)) + 1


func start(efp_path: String, parent: Node3D, opts: Dictionary) -> void :
	efp = efp_path
	p_parent_id = parent.get_instance_id() if parent != null else 0
	p_kill_tails(parent, efp_path)
	graph = FxGraph.new()
	loop = bool(opts.get("loop", false))
	duration_ms = maxf(100.0, float(opts.get("duration_ms", 1000.0)))
	root = Node3D.new()
	root.name = "fx2r_" + efp_path.get_file().get_basename()
	parent.add_child(root)
	frame = root
	if FxPlayer.p270_on and int(opts.get("frame", FxPlayer.Frame.AUTO)) != FxPlayer.Frame.BONE:
		p270_node = Node3D.new()
		p270_node.name = "p270_mirror"
		root.add_child(p270_node)



func anchor():
	var m: Node3D = p270_node if p270_node != null else root
	if m == null or not is_instance_valid(m) or not m.is_inside_tree():
		return null
	if p270_lock:
		p270_lock_now()
	var bb = p_b_basis(m.global_position)
	if bb != null:
		return Transform3D(bb, m.global_position)
	var gb: = m.global_transform.basis * _FLIPZ
	if gb.determinant() <= 1e-09:
		return null
	return Transform3D(gb.orthonormalized(), m.global_position)


func attach(opts: Dictionary, owner_e) -> bool:
	var a = anchor()
	if a == null:
		_bump("mirror")
		return false
	var scn: Node = root.get_tree().current_scene
	if scn == null:
		scn = root.get_tree().root
	var g: = str(opts.get("fx2_group", "")) if opts.get("fx2_group") != null else group_for(efp)
	n = FX2.play(scn, efp, a, float(opts.get("scale_u", 1.0)), _seed, g)
	_seed = (_seed + 1) % 64
	if n == null:
		_bump("fx2_null")
		return false
	if owner_e != null:
		n.owner_ent = owner_e
	var fi: = maxf(0.0, float(opts.get("fade_in_ms", 0.0)))
	var fo: = maxf(0.0, float(opts.get("fade_out_ms", 0.0)))
	if fi > 0.0 or fo > 0.0:
		n.set_fade(fi, fo)
	if loop:
		n.set_hold(true)
	n.driver = _follow
	p_cr_init(opts)
	_bump("routed")
	return true

func _alive_fx() -> bool:
	return n != null and is_instance_valid(n) and not n.killed

func _follow(node) -> void :
	if p_foot and p_foot_gone(node):
		return
	if p93_kill_at >= 0.0 and not _kill_applied:
		_kill_applied = true
		node.hold_until_ms = node.age_ms
		if node.fx != null:
			node.fx.hold = false
		node.set_fade(node.fade_in_ms, maxf(1.0, p93_kill_ms))
	p_cr_step(node)
	if _released:
		p_follow_released(node)
		return
	var a = anchor()
	if a != null:
		node.set_world_xform(a)
	elif node.fx != null and node.fx.hold and (root == null or not is_instance_valid(root) or not root.is_inside_tree()):
		node.kill()

func update(_cam: Camera3D) -> void :
	pass

func end_eff() -> float:
	return 1000000000000.0 if _alive_fx() else 0.0


func hide_all() -> void :
	if not _alive_fx():
		return
	if loop and p93_kill_at < 0.0 and n.fx != null and n.fx.hold and not n._owner_hidden():

		p_keep_on_caster()
		n.set_meta(&"fx2r_keep", self)
		_released = true
		n.set_hold(false)
		p_tail_add(n)
		var nid: int = n.get_instance_id()
		n.get_tree().create_timer(LOOP_TAIL_MS / 1000.0).timeout.connect( func() -> void :
			var nn = instance_from_id(nid)
			if nn != null and is_instance_valid(nn) and not nn.killed:
				nn.kill())
		return
	n.kill()

func gpu_start() -> void :
	pass

func reset(_parent: Node3D, _opts: Dictionary) -> void :
	pass











var _p_prev: = Vector3.INF
var _p_last = null

func p_b_basis(pos: Vector3):
	var par: = root.get_parent() if root != null else null
	if par is FxMover and (par as FxMover).mode != FxMover.Mode.ATTACH:
		var mv: = par as FxMover
		var d: = Vector3.ZERO
		if mv.mode == FxMover.Mode.PIERCE:
			d = mv.heading
		elif _p_prev != Vector3.INF and pos.distance_squared_to(_p_prev) > 1e-08:
			d = pos - _p_prev
		else:
			var g = mv._goal()
			d = (g - pos) if g is Vector3 else mv.heading
		_p_prev = pos
		if d.length_squared() < 1e-06:
			return _p_last
		var f: = d.normalized()
		_p_last = Basis.looking_at( - f, Vector3.RIGHT if absf(f.y) > 0.999 else Vector3.UP)
		return _p_last
	if par is BoneAttachment3D:
		var e: Node = par
		while e != null and not ("rot_y" in e):
			e = e.get_parent()
		if e != null:
			return FX2S._basis(FX2S._heading(e))
	return null






func p_anchor_gone() -> void :
	if _alive_fx():
		n.kill()








var _p_rel_ent: Node3D = null
var _p_rel_xf: = Transform3D.IDENTITY

func p_keep_on_caster() -> void :
	_p_rel_ent = null
	var par: = root.get_parent() if root != null and is_instance_valid(root) else null
	if par == null or par is FxMover:
		return
	var e: Node = par
	while e != null and not ("rot_y" in e):
		e = e.get_parent()
	var a = anchor()
	if e == null or a == null or not (e is Node3D) or not (e as Node3D).is_inside_tree():
		return
	_p_rel_ent = e
	_p_rel_xf = (e as Node3D).global_transform.affine_inverse() * (a as Transform3D)

func p_follow_released(node) -> void :
	if _p_rel_ent == null or not is_instance_valid(_p_rel_ent) or not _p_rel_ent.is_inside_tree():
		return
	node.set_world_xform(_p_rel_ent.global_transform * _p_rel_xf)











const P_CR_AT: = 0.3
static var p_cr_on: = true
var _p_cr_ent: Node3D = null
var _p_cr_s: = Vector3.INF
var _p_cr_ref: = Vector3.INF
var _p_cr_n0: = Vector3.ZERO
var _p_cr_best: = INF
var _p_cr_best_e: = Vector3.ZERO

func p_cr_init(opts: Dictionary) -> void :
	_p_cr_ent = null
	if not p_cr_on or not bool(opts.get("p_cast_rigid", false)) or n == null or not is_instance_valid(n):
		return
	if n.has_method("p_rigid_on") and n.p_rigid_on():
		p_foot_rigid(opts)
		return
	var e: Node = root.get_parent() if root != null and is_instance_valid(root) else null
	while e != null and not ("rot_y" in e):
		if e is FxMover:
			return
		e = e.get_parent()
	if e == null or not (e is Node3D) or not (e as Node3D).is_inside_tree():
		return
	_p_cr_ent = e
	_p_cr_s = (e as Node3D).global_position
	_p_cr_n0 = n.global_position
	p_foot_init(opts)

func p_cr_step(node) -> void :
	if _p_cr_ent == null or not is_instance_valid(_p_cr_ent) or not _p_cr_ent.is_inside_tree():
		return
	var o: Vector3 = _p_cr_ent.global_position
	if _p_cr_ref == Vector3.INF:
		var d: = Vector2(o.x - _p_cr_s.x, o.z - _p_cr_s.z).length()
		if d <= P_CR_AT:
			_p_cr_ref = Vector3(_p_cr_s.x, o.y, _p_cr_s.z)
		elif d > _p_cr_best + P_CR_AT:
			_p_cr_ref = _p_cr_best_e
		else:
			if d < _p_cr_best:
				_p_cr_best = d
				_p_cr_best_e = o
			return
	var p: = _p_cr_n0 + (o - _p_cr_ref)
	if p != node.global_position:
		node.global_position = p





static var _p_tails: = {}
static var p_tail_kills: = 0
var p_parent_id: = 0

static func p_tail_key(parent: Node, efp_path: String) -> String:
	return "%d|%s" % [parent.get_instance_id() if parent != null else 0, efp_path]

func p_tail_add(node) -> void :
	if p_parent_id == 0 or node == null:
		return
	var k: = "%d|%s" % [p_parent_id, efp]
	var arr: Array = _p_tails.get(k, [])
	arr.append(node.get_instance_id())
	_p_tails[k] = arr
	if _p_tails.size() > 512:
		_p_tails.clear()

func p_kill_tails(parent: Node, efp_path: String) -> void :
	if parent == null:
		return
	var k: = p_tail_key(parent, efp_path)
	var arr = _p_tails.get(k)
	if not (arr is Array):
		return
	_p_tails.erase(k)
	for nid in arr:
		var nn = instance_from_id(int(nid))
		if nn != null and is_instance_valid(nn) and not nn.killed:
			nn.kill()
			p_tail_kills += 1











const P_FOOT: = "skill_cast_foot"
const P_FOOT_MIN_MS: = 8000.0
var p_foot: = false
var p_foot_cap_ms: = 0.0
static var p_foot_kills: = 0
static var p_foot_n: = 0

static var p_foot_on: = true

func p_foot_init(opts: Dictionary) -> void :
	if not p_foot_on or not efp.contains(P_FOOT):
		return
	p_foot = true
	p_foot_n += 1
	_p_cr_ref = _p_cr_s
	p_foot_cap_ms = maxf(P_FOOT_MIN_MS, float(opts.get("duration_ms", 0.0))) + LOOP_TAIL_MS
	p_foot_snap.call_deferred()

func p_foot_owner() -> Node3D:
	if p_foot_ent != null and is_instance_valid(p_foot_ent):
		return p_foot_ent
	if _p_cr_ent != null and is_instance_valid(_p_cr_ent):
		return _p_cr_ent
	if _p_rel_ent != null and is_instance_valid(_p_rel_ent):
		return _p_rel_ent
	return null


func p_foot_gone(node) -> bool:
	if node == null or not is_instance_valid(node) or node.killed:
		return false
	var e: = p_foot_owner()
	var gone: bool = e == null or not e.is_inside_tree() or bool(e.get("dead")) or float(node.age_ms) > p_foot_cap_ms
	if gone:
		node.kill()
		p_foot_kills += 1
	return gone




var p_foot_ent: Node3D = null

func p_foot_rigid(opts: Dictionary) -> void :
	if not p_foot_on or not efp.contains(P_FOOT):
		return
	var e: Node = root.get_parent() if root != null and is_instance_valid(root) else null
	while e != null and not ("rot_y" in e):
		if e is FxMover:
			return
		e = e.get_parent()
	if e == null or not (e is Node3D) or not (e as Node3D).is_inside_tree():
		return
	p_foot = true
	p_foot_n += 1
	p_foot_ent = e
	p_foot_cap_ms = maxf(P_FOOT_MIN_MS, float(opts.get("duration_ms", 0.0))) + LOOP_TAIL_MS
	n._p_rigid_o = (e as Node3D).global_position
	n._p_rigid_n = n.global_position
	n._p_rigid_wait = false
	p_foot_snap.call_deferred()



func p_foot_snap() -> void :
	if n == null or not is_instance_valid(n) or n.killed:
		return
	if p_foot_ent != null and is_instance_valid(p_foot_ent) and p_foot_ent.is_inside_tree():
		n.p_rigid_move(p_foot_ent.global_position)
	elif _p_cr_ent != null:
		p_cr_step(n)
