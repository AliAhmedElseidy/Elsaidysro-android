extends RefCounted











const M: = preload("res://scripts/fx2/fx2_math.gd")
const Bin: = preload("res://scripts/fx2/efp_bin.gd")

enum Cmd{SET_ROTATION_MAT, SET_RVELOCITY_MAT, SET_ROTATION, SET_RVELOCITY, SET_ROTATION_AXIS, SET_RVELOCITY_AXIS, 
	SET_BAN_ROT, SET_POSITION, SET_CONE_POS, SET_BAN_POS, SET_SPHERE_POS, SET_VELOCITY, SET_CONE_VEL, FORCE, CONE_FORCE, 
	ATTRACTION, TEXTURE_SLIDE, SET_GRAPH_SCALE, SET_GRAPH_RANDOM_SCALE, SET_GRAPH_DIFFUSE, SET_SHAPE_ROT, 
	SET_SHAPE_ROT_VEL, NONE}
enum Life{EXTINCT, LOOP, NEVER}
enum View{NONE, BILLBOARD, YBILLBOARD, VBILLBOARD}
enum Render{NONE, PLATE, MESH, LINK_PIPE, LINK_DPIPE, LINK_OBJ}

const VARIANTS: = {"SetRotationMat": [Cmd.SET_ROTATION_MAT, 4], "SetRVelocityMat": [Cmd.SET_RVELOCITY_MAT, 1], 
	"SetRotation": [Cmd.SET_ROTATION, 4], "SetRVelocity": [Cmd.SET_RVELOCITY, 1], "SetRotationAxis": [Cmd.SET_ROTATION_AXIS, 4], 
	"SetRVelocityAxis": [Cmd.SET_RVELOCITY_AXIS, 1], "SetBANRot": [Cmd.SET_BAN_ROT, 4], "SetPosition": [Cmd.SET_POSITION, 12], 
	"SetConePos": [Cmd.SET_CONE_POS, 12], "SetBANPos": [Cmd.SET_BAN_POS, 12], "SetSpherePos": [Cmd.SET_SPHERE_POS, 3], 
	"SetVelocity": [Cmd.SET_VELOCITY, 4], "SetConeVel": [Cmd.SET_CONE_VEL, 4], "Force": [Cmd.FORCE, 4], 
	"ConeForce": [Cmd.CONE_FORCE, 4], "Attraction": [Cmd.ATTRACTION, 2], "TextureSlide": [Cmd.TEXTURE_SLIDE, 1], 
	"SetGraphScale": [Cmd.SET_GRAPH_SCALE, 1], "SetGraphRandomScale": [Cmd.SET_GRAPH_RANDOM_SCALE, 1], 
	"SetGraphDiffuse": [Cmd.SET_GRAPH_DIFFUSE, 1], "SetShapeRot": [Cmd.SET_SHAPE_ROT, 1], 
	"SetShapeRotVel": [Cmd.SET_SHAPE_ROT_VEL, 1]}


class PyRandom:
	var mt: = PackedInt64Array()
	var mi: = 625
	func _init(seed_v: int = 1) -> void :
		seed_(seed_v)
	static var _seeded: = {}
	func seed_(s: int) -> void :
		if _seeded.has(s):
			mt = (_seeded[s] as PackedInt64Array).duplicate()
			mi = 624
			return
		var n: = 624
		mt.resize(n)
		mt[0] = 19650218
		for i in range(1, n):
			mt[i] = (1812433253 * (mt[i - 1] ^ (mt[i - 1] >> 30)) + i) & 4294967295
		var key: = [s & 4294967295]
		var i2: = 1
		var j: = 0
		for k in range(n, 0, -1):
			mt[i2] = ((mt[i2] ^ (((mt[i2 - 1] ^ (mt[i2 - 1] >> 30)) * 1664525) & 4294967295)) + key[j] + j) & 4294967295
			i2 += 1
			j += 1
			if i2 >= n:
				mt[0] = mt[n - 1]
				i2 = 1
			if j >= 1:
				j = 0
		for k in range(n - 1, 0, -1):
			mt[i2] = ((mt[i2] ^ (((mt[i2 - 1] ^ (mt[i2 - 1] >> 30)) * 1566083941) & 4294967295)) - i2) & 4294967295
			i2 += 1
			if i2 >= n:
				mt[0] = mt[n - 1]
				i2 = 1
		mt[0] = 2147483648
		mi = n
		if _seeded.size() >= 64:
			_seeded.clear()
		_seeded[s] = mt.duplicate()
	func next_u() -> int:
		var n: = 624
		if mi >= n:
			for k in n:
				var y: = (mt[k] & 2147483648) | (mt[(k + 1) % n] & 2147483647)
				mt[k] = mt[(k + 397) % n] ^ (y >> 1) ^ (2567483615 if (y & 1) != 0 else 0)
			mi = 0
		var y2: = mt[mi]
		mi += 1
		y2 ^= (y2 >> 11)
		y2 ^= (y2 << 7) & 2636928640
		y2 ^= (y2 << 15) & 4022730752
		y2 ^= (y2 >> 18)
		return y2 & 4294967295
	func random() -> float:
		var a: = next_u() >> 5
		var b: = next_u() >> 6
		return (a * 67108864.0 + b) * (1.0 / 9.007199e+15)
	func u() -> float:
		return random()
	func s() -> float:
		return 2.0 * (random() - 0.5)


class Op:
	var name: = Cmd.NONE
	var v: = 0
	var val: = Vector3.ZERO
	var cone: = PackedFloat64Array([0.0, 0.0, 0.0])
	var f: = 0.0
	var has_mat: = false
	var mat: = Transform3D.IDENTITY
	var mats: Array = []
	var vecs: Array = []
	var quads: Array = []

class FxNode:
	var o: Dictionary
	var parent = null
	var depth: = 0
	var name: = ""
	var L: = 0
	var life: = Life.EXTINCT
	var has_emit: = false
	var emit: = {}
	var save_rot: = false
	var save_pos: = false
	var has_rvel: = false
	var has_srv: = false
	var lk_trans: = 0
	var lk_orbit: = 0
	var lk_rot: = 0
	var lk_vel: = 0
	var view: = View.NONE
	var render: = Render.NONE
	var cull: = 3
	var blend: = [5, 6]
	var cstage: = [2, 0, 2]
	var astage: = [2, 0, 2]
	var tex: = ""
	var mesh: = ""
	var has_scale_graph: = false
	var scale_graph: Array = []
	var ops: Array = []
	var table: Array = []
	var children: Array = []
	var groups: Array = []
	var parts: Array = []
	var life_list: Array = []
	var killed: Array = []
	var hidden: = false
	var mat_ref = null
	var em_start: = 0
	var em_dur: = 0
	var em_int: = 0
	var em_per: = 0.0
	var em_max: = 0.0
	var dk_tex: = ""
	var dk_st: = -1
	var dk_mesh: = ""

class Body:
	var age: = 0
	var pos: = Vector3.ZERO
	var prev_pos: = Vector3.ZERO
	var vel: = Vector3.ZERO
	var rot: = Transform3D.IDENTITY
	var drot: = Transform3D.IDENTITY
	var rotated: = false
	var group = null
	var is_particle: = false

class Particle extends Body:
	var node = null
	var saved: = Transform3D.IDENTITY
	var srot: = Transform3D.IDENTITY
	var srv: = Transform3D.IDENTITY
	var rvel: = Transform3D.IDENTITY
	var scale: = Vector3.ONE
	var diffuse: = PackedFloat64Array([255.0, 255.0, 255.0, 255.0])
	var uv: = PackedFloat64Array([0.0, 0.0, 1.0, 1.0])
	var dead: = false
	var freed: = false
	var has_diff: = false
	var released: = false
	var ref: = 0
	var groups: Array = []
	var serial: = 0
	var lp = null

class Element extends Body:
	var prev_rot: = Transform3D.IDENTITY
	var inited: = false
	var moved: = false

class Group:
	var node = null
	var parent = null
	var acc: = 0.0
	var finished: = false
	var gone: = false
	var elems: Array = []
	var a_trans = null
	var a_orbit = null
	var a_rot = null
	var a_vel = null
	var rot_identity: = false
	var ref: = 0
	var lp_tick: = -1
	var links: = -1
	var destroyed: = false


static func py_int(x: float) -> int:
	if is_nan(x):
		return 0
	if x > 9e+18:
		return 9000000000000000000
	if x < -9e+18:
		return -9000000000000000000
	return int(x)

static func f32(x: float) -> float:
	return PackedFloat32Array([x])[0]


static func _m4_at(p: PackedByteArray, off: int) -> Transform3D:
	var f: = PackedFloat32Array()
	f.resize(16)
	for i in 16:
		f[i] = p.decode_float(off + i * 4)
	return Transform3D(Basis(Vector3(f[0], f[1], f[2]), Vector3(f[4], f[5], f[6]), Vector3(f[8], f[9], f[10])), 
		Vector3(f[12], f[13], f[14]))

static func _rz(a: float) -> Basis:
	var c: = cos(a)
	var s: = sin(a)
	return Basis(Vector3(c, s, 0.0), Vector3( - s, c, 0.0), Vector3(0.0, 0.0, 1.0))

static func _ry(a: float) -> Basis:
	var c: = cos(a)
	var s: = sin(a)
	return Basis(Vector3(c, 0.0, - s), Vector3(0.0, 1.0, 0.0), Vector3(s, 0.0, c))


static func _template(file: Dictionary) -> FxNode:
	if not file.has("__tpl"):
		file["__tpl"] = build_node(file.root, null, 0)
	return file["__tpl"]

static func _clone(t: FxNode, parent) -> FxNode:
	var n: = FxNode.new()
	n.o = t.o
	n.parent = parent
	n.depth = t.depth
	n.name = t.name
	n.L = t.L
	n.life = t.life
	n.has_emit = t.has_emit
	n.emit = t.emit
	n.em_start = t.em_start
	n.em_dur = t.em_dur
	n.em_int = t.em_int
	n.em_per = t.em_per
	n.em_max = t.em_max
	n.save_rot = t.save_rot
	n.save_pos = t.save_pos
	n.has_rvel = t.has_rvel
	n.has_srv = t.has_srv
	n.lk_trans = t.lk_trans
	n.lk_orbit = t.lk_orbit
	n.lk_rot = t.lk_rot
	n.lk_vel = t.lk_vel
	n.view = t.view
	n.render = t.render
	n.cull = t.cull
	n.blend = t.blend
	n.cstage = t.cstage
	n.astage = t.astage
	n.tex = t.tex
	n.mesh = t.mesh
	n.has_scale_graph = t.has_scale_graph
	n.scale_graph = t.scale_graph
	n.ops = t.ops
	n.table = t.table
	n.hidden = t.hidden
	n.mat_ref = t.mat_ref
	for c in t.children:
		n.children.append(_clone(c, n))
	return n

static func _v3_at(p: PackedByteArray, off: int) -> Vector3:
	return Vector3(p.decode_float(off), p.decode_float(off + 4), p.decode_float(off + 8))

static func decode_op(d: Dictionary) -> Op:
	var vi = VARIANTS.get(str(d.command))
	if vi == null:
		return null
	var op: = Op.new()
	op.name = vi[0]
	op.v = mini(int(d.sourceType), int(vi[1]) - 1)
	var p: PackedByteArray = d.payload
	match op.name:
		Cmd.SET_POSITION, Cmd.SET_SPHERE_POS, Cmd.SET_VELOCITY, Cmd.FORCE:
			if p.size() >= 12:
				op.val = _v3_at(p, 0)
		Cmd.SET_CONE_POS, Cmd.SET_CONE_VEL, Cmd.CONE_FORCE:
			if p.size() >= 24:
				var c: = _v3_at(p, 12)
				op.cone = PackedFloat64Array([c.x, c.y, c.z])
		Cmd.SET_ROTATION, Cmd.SET_RVELOCITY:
			if p.size() >= 76:
				op.mat = _m4_at(p, 12)
				op.has_mat = true
		Cmd.SET_ROTATION_AXIS, Cmd.SET_RVELOCITY_AXIS, Cmd.SET_SHAPE_ROT, Cmd.SET_SHAPE_ROT_VEL:
			if p.size() >= 80:
				op.mat = _m4_at(p, 16)
				op.has_mat = true
		Cmd.SET_ROTATION_MAT, Cmd.SET_RVELOCITY_MAT:
			if p.size() >= 64:
				op.mat = _m4_at(p, 0)
				op.has_mat = true
		Cmd.ATTRACTION:
			if p.size() >= 4:
				op.f = p.decode_float(0)
		Cmd.SET_GRAPH_SCALE:
			if p.size() >= 4:
				var n: = p.decode_u32(0)
				for i in n:
					if 4 + i * 12 + 12 > p.size():
						break
					op.vecs.append(_v3_at(p, 4 + i * 12))
		Cmd.SET_GRAPH_DIFFUSE:
			if p.size() >= 4:
				var n: = p.decode_u32(0)
				for i in n:
					var o: = 4 + i * 4
					if o + 4 > p.size():
						break
					op.quads.append(PackedFloat64Array([p[o], p[o + 1], p[o + 2], p[o + 3]]))
		Cmd.TEXTURE_SLIDE:
			if p.size() >= 16:
				var n: = p.decode_u32(12)
				for i in n:
					var o: = 16 + i * 16
					if o + 16 > p.size():
						break
					op.quads.append(PackedFloat64Array([p.decode_float(o), p.decode_float(o + 4), p.decode_float(o + 8), p.decode_float(o + 12)]))
		Cmd.SET_BAN_POS:
			if p.size() >= 8:
				var n: = p.decode_u32(4)
				for i in n:
					if 8 + i * 12 + 12 > p.size():
						break
					op.vecs.append(_v3_at(p, 8 + i * 12))
		Cmd.SET_BAN_ROT:
			if p.size() >= 8:
				var n: = p.decode_u32(4)
				for i in n:
					if 8 + i * 64 + 64 > p.size():
						break
					op.mats.append(_m4_at(p, 8 + i * 64))
	return op

static func _item(v: Array, k: int):
	if v.is_empty():
		return null
	return v[mini(k, v.size() - 1)]


static func efx_window(mode: int, a: float, b: float, c: float, L: int) -> Array:
	if L < 1:
		return []
	for x in [a, b, c]:
		if is_nan(x) or is_inf(x):
			return []
	var start: = L * py_int(a / 100.0) if (mode & 1) != 0 else py_int(a)
	var step: = float(L) * b / 100.0 if ((mode >> 1) & 1) != 0 else b
	var em: = (mode >> 2) % 5
	var end: = 0
	if em == 0:
		end = py_int(c)
	elif em == 1:
		end = L * py_int(c / 100.0)
	elif em == 2:
		end = start + py_int(c)
	elif em == 3:
		end = start - L * py_int(c / -100.0)
	else:
		if c < 1.0:
			return []
		end = start + py_int(c * step)
	if end >= L:
		end = L - 1
	if end > L or start > end or step < 1e-06:
		return []
	return [start, step, end]

static func build_node(o: Dictionary, parent, depth: int) -> FxNode:
	var nd: = FxNode.new()
	nd.o = o
	nd.parent = parent
	nd.depth = depth
	nd.name = str(o.name)
	nd.L = int(o.lifeFrames)
	var life_s: String = str(o.life.command) if bool(o.life.get("has", false)) else "NormalTimeExtinct"
	nd.life = Life.LOOP if life_s == "NormalTimeLoop" else (Life.NEVER if life_s == "NeverExtinct" else Life.EXTINCT)
	for d in o.emitList:
		if bool(d.get("has", false)) and str(d.command) == "StaticEmit":
			nd.emit = Bin.static_emit(d.payload)
			nd.has_emit = not nd.emit.is_empty()
			if nd.has_emit:
				nd.em_start = int(nd.emit.start)
				nd.em_dur = int(nd.emit.duration)
				nd.em_int = int(nd.emit.interval)
				nd.em_per = float(nd.emit.perEvent)
				nd.em_max = float(nd.emit.maxAlive)
			break
	var s: PackedByteArray = o.scalars
	nd.save_rot = s[0] != 0
	nd.save_pos = s[1] != 0
	nd.lk_orbit = s.decode_s32(2)
	nd.lk_rot = s.decode_s32(6)
	nd.lk_vel = s.decode_s32(10)
	nd.has_rvel = s[14] != 0
	nd.lk_trans = s.decode_s32(15)
	nd.has_srv = s[19] != 0
	var vs: String = str(o.view.command) if bool(o.view.get("has", false)) else "ViewNone"
	nd.view = View.BILLBOARD if vs == "ViewBillboard" else (View.YBILLBOARD if vs == "ViewYBillboard" else (View.VBILLBOARD if vs == "ViewVBillboard" else View.NONE))
	var rs: String = str(o.render.command) if bool(o.render.get("has", false)) else "RenderNone"
	nd.render = {"RenderPlate": Render.PLATE, "RenderMesh": Render.MESH, "RenderLinkPipe": Render.LINK_PIPE, 
		"RenderLinkDPipe": Render.LINK_DPIPE, "RenderLinkObj": Render.LINK_OBJ}.get(rs, Render.NONE)
	var res: Dictionary = o.res
	nd.cull = 3 if int(res.cull) == 2 else int(res.cull)
	nd.blend = [int(res.src), int(res.dst)]
	nd.cstage = res.stage1.duplicate()
	nd.astage = res.stage2.duplicate()
	for mm in res.meshes:
		if nd.tex == "" and not (mm.textures as Array).is_empty():
			nd.tex = str(mm.textures[0])
		if nd.mesh == "" and str(mm.mesh) != "":
			nd.mesh = str(mm.mesh)
	for g in o.globals:
		if str(g.name) == "BlendScaleGraph":
			nd.has_scale_graph = true
			nd.scale_graph = Bin.blend_scale_graph(g.payload)
	var n: = maxi(nd.L, 1)
	nd.table.resize(n)
	for i in n:
		nd.table[i] = []
	for d in o.baked:
		if not bool(d.get("has", false)) or not VARIANTS.has(str(d.command)):
			continue
		var w: = efx_window(int(d.sourceByte), float(d.times[0]), float(d.times[1]), float(d.times[2]), nd.L)
		if w.is_empty():
			continue
		var op: = decode_op(d)
		if op == null:
			continue
		var t: = f32(float(w[0]))
		var fs: = f32(float(w[1]))
		var k: = 0
		while t <= float(w[2]) and k < 4096:
			var it: = int(t)
			if it >= 0 and it < n:
				nd.table[it].append([op, k])
			t = f32(t + fs)
			k += 1
		nd.ops.append(op)
	for c in o.children:
		nd.children.append(build_node(c, nd, depth + 1))
	return nd

static func sample_blend(nd: FxNode, t: float) -> Vector3:
	var keys: = nd.scale_graph
	if not nd.has_scale_graph or keys.is_empty():
		return Vector3.ONE
	if t <= float(keys[0][0]):
		return keys[0][1]
	for i in keys.size() - 1:
		var t0: = float(keys[i][0])
		var t1: = float(keys[i + 1][0])
		if t < t1:
			var u: = 0.0 if t1 <= t0 else (t - t0) / (t1 - t0)
			return (keys[i][1] as Vector3) * (1.0 - u) + (keys[i + 1][1] as Vector3) * u
	return keys[keys.size() - 1][1]


var file: Dictionary
var root: FxNode
var el: = Element.new()
var s_: = 1.0
var alpha: = 255
var hold: = false
var alive: = true
var rng: PyRandom
var all: Array = []
var root_groups: Array = []
var serial: = 0

func _init(p_file: Dictionary, scale: = 1.0, p_alpha: = 255, seed_v: = 1) -> void :
	file = p_file
	alpha = p_alpha
	rng = PyRandom.new(seed_v)
	var rs: = float(file.rootScale) if bool(file.hasRootScale) else 1.0
	s_ = (rs if rs > 0.0 else 1.0) * scale
	el.age = -1
	root = _clone(_template(file), null)
	var g: = _new_group(root, el)
	root.groups.append(g)
	root_groups.append(g)

func S() -> float:
	return s_

func _new_group(node: FxNode, parent) -> Group:
	var g: = Group.new()
	g.node = node
	g.parent = parent
	g.a_trans = _anc(parent, node.lk_trans)
	g.a_orbit = _anc(parent, node.lk_orbit)
	g.a_rot = _anc(parent, node.lk_rot)
	g.a_vel = _anc(parent, node.lk_vel)
	g.rot_identity = node.lk_rot < 0
	return g

func _anc(parent, n: int):
	if n <= 0:
		return null
	var a = parent
	for i in n - 1:
		if a.group == null:
			break
		a = a.group.parent
	return a


func set_world(pos: Vector3, rot3: PackedFloat64Array = PackedFloat64Array()) -> void :
	var np: = pos / s_
	if rot3.is_empty():
		if np != el.pos:
			el.moved = true
		el.pos = np
		return
	var nr: = Transform3D(Basis(Vector3(rot3[0], rot3[1], rot3[2]), Vector3(rot3[4], rot3[5], rot3[6]), 
		Vector3(rot3[8], rot3[9], rot3[10])), Vector3.ZERO)
	if np == el.pos and nr == el.rot and not legacy_follow:
		return
	el.moved = true
	el.pos = np
	el.rot = nr
	el.rotated = true

func update() -> bool:
	if not alive:
		return false
	if not el.inited:
		el.prev_rot = el.rot
		el.prev_pos = el.pos
		el.rotated = true
		el.inited = true
	el.drot = el.rot * el.prev_rot.affine_inverse()
	el.age += 1
	_order_dirty = true
	_step(root)
	var any: = false
	for g in root.groups:
		if not g.finished or g.ref > 0:
			any = true
			break
	alive = any
	if not alive:
		return false
	if hold:
		for p in root.killed:
			p.dead = false
			p.age = 0
		root.killed.clear()
	el.prev_rot = el.rot
	el.prev_pos = el.pos
	el.rotated = false
	el.moved = false
	return true

func render_follow() -> void :
	if not alive or not el.inited or ( not el.moved and not el.rotated):
		return
	el.drot = el.rot * el.prev_rot.affine_inverse()
	_follow(root)
	el.prev_rot = el.rot
	el.prev_pos = el.pos
	el.rotated = false
	el.moved = false

func _follow(nd: FxNode) -> void :
	for p in nd.parts:
		var g: Group = p.group
		p.rotated = false
		if nd.save_rot:
			p.saved = p.rot
		if nd.save_pos:
			p.prev_pos = p.pos
		var a = g.a_orbit
		if a != null and a.rotated:
			p.pos = a.drot * (p.pos - a.prev_pos) + a.prev_pos
		a = g.a_rot
		if a != null and a.rotated:
			p.rot = a.drot * p.rot
			p.rotated = true
		a = g.a_vel
		if a != null and a.rotated:
			p.vel = a.drot * p.vel
		a = g.a_trans
		if a != null:
			p.pos = p.pos - a.prev_pos + a.pos
	if nd.save_rot:
		for p in nd.parts:
			p.drot = p.rot * p.saved.affine_inverse()
	for c in nd.children:
		_follow(c)

func _step(nd: FxNode) -> void :
	if nd.groups.is_empty() and nd.parts.is_empty() and nd.killed.is_empty():
		return
	if not nd.killed.is_empty():
		var k: = nd.killed
		nd.killed = []
		for p in k:
			_free(p)
	for g in nd.groups:
		_emit(g)
	for p in nd.parts:
		var g: Group = p.group
		p.rotated = false
		p.has_diff = false
		if nd.save_rot:
			p.saved = p.rot
		if nd.save_pos:
			p.prev_pos = p.pos
		if g.links < 0:
			g.links = 1 if (g.a_orbit != null or g.a_rot != null or g.a_vel != null or g.a_trans != null) else 0
		if g.links == 1:
			var a = g.a_orbit
			if a != null and a.rotated:
				p.pos = a.drot * (p.pos - a.prev_pos) + a.prev_pos
			a = g.a_rot
			if a != null and a.rotated:
				p.rot = a.drot * p.rot
				p.rotated = true
			a = g.a_vel
			if a != null and a.rotated:
				p.vel = a.drot * p.vel
			if nd.has_rvel:
				p.rot = p.rvel * p.rot
				p.rotated = true
			a = g.a_trans
			if a != null:
				p.pos = p.pos - a.prev_pos + a.pos
		elif nd.has_rvel:
			p.rot = p.rvel * p.rot
			p.rotated = true
		p.pos = p.pos + p.vel
		if nd.has_srv:
			p.srot = p.srot * p.srv
	var n: = nd.table.size()
	var tick: = el.age
	for p in nd.life_list:
		var pg: Group = p.group
		if pg.lp_tick != tick:
			pg.lp_tick = tick
			var prev = null
			for e in pg.elems:
				e.lp = prev
				prev = e
	for p in nd.life_list:
		if p.age >= 0 and p.age < n:
			for e in nd.table[p.age]:
				var c: Op = e[0]
				var nm: = c.name
				if nm == Cmd.SET_GRAPH_DIFFUSE and alpha == 255:
					var nq: = c.quads.size()
					if nq > 0:
						p.diffuse = c.quads[mini(e[1], nq - 1)]
						p.has_diff = true
				elif nm == Cmd.TEXTURE_SLIDE:
					var nt: = c.quads.size()
					if nt > 0:
						p.uv = c.quads[mini(e[1], nt - 1)]
				elif nm == Cmd.SET_GRAPH_SCALE:
					var ns: = c.vecs.size()
					if ns > 0:
						p.scale = c.vecs[mini(e[1], ns - 1)]
				else:
					_op(p, c, e[1])
	if nd.save_rot:
		for p in nd.parts:
			p.drot = p.rot * p.saved.affine_inverse()
	for c in nd.children:
		_step(c)
	var L: = nd.L
	for p in nd.life_list:
		if nd.life == Life.LOOP:
			p.age = (p.age + 1) % L if L > 0 else 0
		elif nd.life == Life.NEVER:
			if p.age != 1:
				p.age += 1
			if L == 0:
				_kill(p)
		else:
			p.age += 1
			if p.age >= L:
				p.age = L - 1
				_kill(p)

func _kill(p: Particle) -> void :
	p.dead = true
	p.node.killed.append(p)

func _free(p: Particle) -> void :
	if p.freed or not p.dead:
		return
	p.freed = true
	var g: Group = p.group
	g.acc -= 1.0
	p.node.life_list.erase(p)
	g.elems.erase(p)
	all.erase(p)
	var cgs: = p.groups.duplicate()
	for cg in cgs:
		_release_group(cg)
	p.released = true
	if p.ref == 0:
		_final(p)

func _release_group(cg: Group) -> void :
	cg.gone = true
	cg.node.groups.erase(cg)
	if cg.parent.is_particle:
		cg.parent.groups.erase(cg)
	if cg.ref == 0:
		_destroy_group(cg)

var _dead_groups: = {}

func _final(p: Particle) -> void :
	p.node.parts.erase(p)
	var g: Group = p.group
	g.ref -= 1
	if g.ref == 0 and g.gone:
		_destroy_group(g)

func _destroy_group(g: Group) -> void :
	if g.destroyed:
		return
	g.destroyed = true
	if g.parent.is_particle:
		var P: Particle = g.parent
		P.ref -= 1
		if P.ref == 0 and P.released:
			_final(P)

func _emit(g: Group) -> void :
	var nd: FxNode = g.node
	if g.gone or not nd.has_emit:
		return
	var a: int = g.parent.age - nd.em_start
	if a < nd.em_dur:
		g.finished = false
		if nd.em_int > 0 and a >= 0 and a % nd.em_int == 0:
			var old: = g.acc
			var v: = nd.em_per + g.acc
			g.acc = v if nd.em_max >= v else nd.em_max
			var nsp: = py_int(g.acc) - py_int(old)
			for i in nsp:
				_spawn(g)
	else:
		g.finished = true

func _spawn(g: Group) -> void :
	var nd: FxNode = g.node
	var P = g.parent
	var p: = Particle.new()
	p.is_particle = true
	p.node = nd
	p.group = g
	serial += 1
	p.serial = serial
	p.rot = P.rot
	var pd: Transform3D = P.drot
	if g.rot_identity:
		p.rot = Transform3D(Basis.IDENTITY, p.rot.origin)
		pd = Transform3D(Basis.IDENTITY, pd.origin)
	p.drot = pd.affine_inverse()
	p.rot = p.drot * p.rot
	p.saved = p.rot
	p.pos = P.pos
	p.prev_pos = P.pos
	p.vel = P.vel
	if g.a_trans != null:
		p.vel = p.vel - g.a_trans.vel
		p.pos = p.pos + (g.a_trans.prev_pos - g.a_trans.pos)
	nd.parts.append(p)
	nd.life_list.append(p)
	g.elems.append(p)
	all.append(p)
	g.ref += 1
	for c in nd.children:
		var cg: = _new_group(c, p)
		c.groups.append(cg)
		p.groups.append(cg)
		p.ref += 1

func _cone(c: PackedFloat64Array) -> Vector3:
	var mn: = c[0]
	var mx: = c[1]
	var ang: = c[2]
	var v: = Vector3(0.0, rng.u() * (mx - mn) + mn, 0.0)
	v = _rz(rng.u() * ang) * v
	return _ry(rng.u() * 6.283185482025146) * v

func _op(p: Particle, c: Op, k: int) -> void :
	var nm: = c.name
	if nm == Cmd.SET_GRAPH_DIFFUSE:
		var nq: = c.quads.size()
		if nq == 0:
			return
		var q2: PackedFloat64Array = c.quads[mini(k, nq - 1)]
		if alpha != 255:
			q2 = PackedFloat64Array([q2[0], q2[1], q2[2], float((int(q2[3]) * alpha) >> 8)])
		p.diffuse = q2
		p.has_diff = true
		return
	if nm == Cmd.TEXTURE_SLIDE:
		var nt: = c.quads.size()
		if nt > 0:
			p.uv = c.quads[mini(k, nt - 1)]
		return
	if nm == Cmd.SET_GRAPH_SCALE:
		var ns: = c.vecs.size()
		if ns > 0:
			p.scale = c.vecs[mini(k, ns - 1)]
		return
	var P = p.group.parent
	var Lp = p.lp
	var v: = c.v
	match c.name:
		Cmd.SET_ROTATION, Cmd.SET_ROTATION_MAT, Cmd.SET_ROTATION_AXIS, Cmd.SET_BAN_ROT:
			var Mx = _item(c.mats, k) if c.name == Cmd.SET_BAN_ROT else (c.mat if c.has_mat else null)
			if Mx == null:
				return
			if v == 0:
				p.rot = Mx
			elif v == 1:
				p.rot = (p.rot * Mx) if c.name != Cmd.SET_BAN_ROT else (Mx * p.rot)
			elif v == 2:
				p.rot = P.rot * Mx
			elif Lp != null:
				p.rot = Lp.rot * Mx
			else:
				return
			p.rotated = true
		Cmd.SET_RVELOCITY, Cmd.SET_RVELOCITY_MAT, Cmd.SET_RVELOCITY_AXIS:
			if c.has_mat:
				p.rvel = c.mat
		Cmd.SET_POSITION, Cmd.SET_CONE_POS, Cmd.SET_BAN_POS:
			var val: = Vector3.ZERO
			if c.name == Cmd.SET_POSITION:
				val = c.val
			elif c.name == Cmd.SET_CONE_POS:
				val = _cone(c.cone)
			else:
				var x = _item(c.vecs, k)
				if x == null:
					return
				val = x
			var org: = v % 3
			var fr: = v / 3
			if (org == 2 or fr == 3) and Lp == null:
				return
			var w: = val
			if fr == 1:
				w = p.rot * val
			elif fr == 2:
				w = P.rot * val
			elif fr == 3:
				w = Lp.rot * val
			if org == 0:
				p.pos = p.pos + w
			elif org == 1:
				p.pos = P.pos + w
			else:
				p.pos = Lp.pos + w
		Cmd.SET_SPHERE_POS:
			var b: = Vector3.ZERO
			while true:
				var x: = rng.s()
				var y: = rng.s()
				var z: = rng.s()
				b = Vector3(x, y, z)
				if b.dot(b) <= 1.0:
					break
			if v == 0:
				p.pos = b
			elif v == 1:
				p.pos = b * c.val + P.pos
			elif Lp != null:
				p.pos = b * c.val + Lp.pos
		Cmd.SET_VELOCITY, Cmd.SET_CONE_VEL, Cmd.FORCE, Cmd.CONE_FORCE:
			var is_set: = c.name == Cmd.SET_VELOCITY or c.name == Cmd.SET_CONE_VEL
			var val2: = c.val if (c.name == Cmd.SET_VELOCITY or c.name == Cmd.FORCE) else _cone(c.cone)
			if v == 3 and Lp == null:
				return
			if c.name == Cmd.CONE_FORCE and v == 0:
				p.vel = p.vel + val2
				val2 = _cone(c.cone)
				v = 1
			var w2: = val2
			if v == 1:
				w2 = p.rot * val2
			elif v == 2:
				w2 = P.rot * val2
			elif v == 3:
				w2 = Lp.rot * val2
			p.vel = w2 if is_set else p.vel + w2
		Cmd.ATTRACTION:
			var ob = P if v == 0 else Lp
			if ob == null:
				return
			var dd: Vector3 = p.pos - ob.pos
			var ln: = dd.length()
			if ln > 1e-09:
				p.vel = p.vel + dd / ln * c.f
		Cmd.TEXTURE_SLIDE:
			var q = _item(c.quads, k)
			if q != null:
				for i in 4:
					p.uv[i] = q[i]
		Cmd.SET_GRAPH_SCALE:
			var sc = _item(c.vecs, k)
			if sc != null:
				p.scale = sc
		Cmd.SET_GRAPH_RANDOM_SCALE:
			p.scale = sample_blend(p.node, rng.u())
		Cmd.SET_GRAPH_DIFFUSE:
			var q2 = _item(c.quads, k)
			if q2 == null:
				return
			var dv: = PackedFloat64Array([q2[0], q2[1], q2[2], q2[3]])
			if alpha != 255:
				dv[3] = float((int(dv[3]) * alpha) >> 8)
			p.diffuse = dv
			p.has_diff = true
		Cmd.SET_SHAPE_ROT:
			if c.has_mat:
				p.srot = c.mat
		Cmd.SET_SHAPE_ROT_VEL:
			if c.has_mat:
				p.srv = c.mat


var _order: Array = []
var _order_dirty: = true

func draw_order() -> Array:
	if not _order_dirty:
		return _order
	_order_dirty = false
	var last_only: = str(file.version) == "0013" and (int(file.ints0013[0]) & 1) != 0
	var out: Array = []
	for i in range(all.size() - 1, -1, -1):
		var p: Particle = all[i]
		var nd: FxNode = p.node
		var zw: = not p.has_diff and nd.render == Render.MESH
		var bi: = -1
		if nd.dk_st < 0:
			nd.dk_tex = nd.tex.to_lower()
			var st0: = [nd.cull, nd.blend[0], nd.blend[1], nd.cstage[0], nd.cstage[1], nd.cstage[2], nd.astage[0], nd.astage[1], nd.astage[2]]
			var sk0: = str(st0)
			if not _dk_ids.has(sk0):
				_dk_ids[sk0] = _dk_ids.size()
			nd.dk_st = int(_dk_ids[sk0])
		var tl: String = nd.dk_tex
		if zw:
			if not out.is_empty() and out[-1].zw and str(out[-1].tex) == tl:
				bi = out.size() - 1
		else:
			var lo: = out.size() - 1 if (last_only and out.size() > 1) else 0
			for j in range(out.size() - 1, lo - 1, -1):
				if out[j].zw:
					break
				if str(out[j].tex) == tl:
					bi = j
					break
		if bi < 0:
			out.append({"tex": tl, "zw": zw, "ents": []})
			bi = out.size() - 1
		var st: int = nd.dk_st
		var ents: Array = out[bi].ents
		var ei: = -1
		var lo2: = ents.size() - 1 if (last_only and ents.size() > 1) else 0
		for j in range(ents.size() - 1, lo2 - 1, -1):
			if ents[j].st == st:
				ei = j
				break
		if ei < 0:
			ents.append({"st": st, "ps": []})
			ei = ents.size() - 1
		ents[ei].ps.append(p)
	var res: Array = []
	for b in out:
		for e in b.ents:
			res.append_array(e.ps)
	_order = res
	return res
static var _dk_ids: = {}
static var legacy_follow: = false






func dispose() -> void :
	var stack: Array = [root] if root != null else []
	while not stack.is_empty():
		var nd = stack.pop_back()
		if nd == null:
			continue
		for g in nd.groups:
			for pe in g.elems:
				_p_cut(pe)
			g.node = null
			g.parent = null
			g.elems = []
			g.a_trans = null
			g.a_orbit = null
			g.a_rot = null
			g.a_vel = null
		for pt in nd.parts:
			_p_cut(pt)
		stack.append_array(nd.children)
		nd.children = []
		nd.groups = []
		nd.parts = []
		nd.life_list = []
		nd.parent = null
	for pt in all:
		_p_cut(pt)
	for g in root_groups:
		g.node = null
		g.parent = null
	root_groups = []
	all = []
	_dead_groups = {}
	_order = []
	el = Element.new()
	root = null

static func _p_cut(b) -> void :
	if b == null:
		return
	b.group = null
	if b is Particle:
		b.node = null
		b.groups = []
		b.lp = null
