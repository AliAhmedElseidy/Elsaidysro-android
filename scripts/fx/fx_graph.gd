class_name FxGraph
extends RefCounted













const TICK_MS: = 50.0
const SUPPORTED_CMDS: = ["ProgramUpdate", "SetPosition", "SetSpherePos", "SetVelocity", "Force", 
	"SetConePos", "SetConeVel", "ConeForce", "Attraction", "SetGraphDiffuse", "SetGraphScale", 
	"SetGraphRandomScale", "SetShapeRot", "SetShapeRotVel", "TextureSlide", "SetRotation", 
	"SetRVelocity", "SetBANPos", "SetBANRot"]
const SUPPORTED_CTRLS: = ["NormalTimeLife", "StaticEmit", "LinkMode", "Program", "Shape", 
	"DiffuseGraph", "ScaleGraph", "ViewMode", "BAN", "NormalTimeLoopLife"]
const SUPPORTED_RENDER: = ["None", "Plate", "Mesh", "LinkPipe", "LinkDPipe", "LinkObj"]
const SUPPORTED_VIEW: = ["ViewNone", "ViewBillboard", "ViewYBillboard", "ViewVBillboard"]

class NodeT:
	var name: = ""
	var children: Array = []
	var births: = PackedFloat32Array()
	var int0: = 0
	var life_valid: = false
	var render: = "None"
	var resource: Dictionary = {}
	var cmds: Array = []
	var view: = "ViewNone"
	var static_pos: = Vector3.ZERO
	var rot0 = null
	var rvel = null
	var ban_pos: Array = []
	var ban_rot: Array = []
	var ban_ping: = false
	var link_ints: Array = []
	var ctrls: Dictionary = {}
	var leaf: LeafT = null
	var link: LinkT = null
	var unsupported: Array = []


	var p226_q = null
	var p226_cp: = PackedInt32Array()
	var p236_ban: = false
	var p259_leaf = null
	var p259_own: = PackedFloat32Array()
	var p237_att: = 0.0
	var p237_pm: = false

class LeafT:
	var is_mesh: = false
	var mesh_name: = ""
	var texture: = ""
	var ops: Array = []
	var attraction: = 0.0
	var diffuse_color_keys = null
	var diffuse_alpha_keys = null
	var diffuse_frames = null
	var scale_keys = null
	var scale_frames = null
	var random_scale: = false
	var shape_rot = null
	var shape_rot_vel = null
	var slide = null
	var view: = "ViewNone"
	var backface: = 1
	var tables: = {}
	var p228_spin_cmd = null

class LeafTables:
	var life: = 1
	var tint: = PackedColorArray()
	var has_diffuse: = false
	var scale: = PackedVector3Array()
	var has_scale: = false
	var spin: = PackedVector4Array()
	var mesh_rot: Array = []
	var slide: = PackedVector4Array()
	var windows: Array = []
	var gpu_base: = {}

class LinkT:
	var p259_kind: = ""
	var texture: = ""
	var static_pos: = Vector3.ZERO
	var sphere: = Vector3.ZERO
	var vel: = Vector3.ZERO
	var cone_vels: Array = []
	var force: = Vector3.ZERO
	var diffuse_frames = null
	var diffuse_keys = null
	var alpha_keys = null
	var scale_frames = null
	var scale_keys_x = null
	var slide = null

var path: = ""
var root: NodeT
var graph_scale: = 1.0
var ok: = false
var error: = ""
var node_count: = 0
var leaf_count: = 0
var link_count: = 0
var unsupported: Dictionary = {}

static func load_graph(p: String, cap_emit: int, cap_births: int, loop: = false) -> FxGraph:
	var g: = FxGraph.new()
	g.path = p
	g._p265_loop = loop
	if not FileAccess.file_exists(p):
		g.error = "missing " + p
		return g
	var j = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (j is Dictionary) or not (j.get("root") is Dictionary):
		g.error = "bad json " + p
		return g
	g.p240_ok = p240_allowed(p)
	g.graph_scale = float(j.get("scale", 1.0)) if j.get("scale") != null else 1.0
	if g.graph_scale == 0.0:
		g.graph_scale = 1.0
	g.root = g._compile(j.root, PackedFloat32Array([0.0]), cap_emit, cap_births)
	p236_mark(g.root, false)
	g.ok = true
	return g

static func _first(v):
	return v[0] if v is Array and v.size() > 0 else v

static func sro_quat(m) -> Quaternion:

	if m is Array and m.has(null):
		return Quaternion.IDENTITY
	var b: = Basis(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10]))
	if b.determinant() < 0.0:
		b = Basis(b.x, - b.y, b.z)
	return b.get_rotation_quaternion()


static func emit_births(se, cap: int, rate0: = true) -> PackedFloat32Array:
	var out: = PackedFloat32Array()
	if not (se is Dictionary):
		out.append(0.0)
		return out
	var n: = maxf(0.0, float(se.get("min", 0)))
	var r: = maxf(0.0, float(se.get("max", 0)))
	var burst: = maxf(1.0, float(se.get("burst_rate", 1)))
	var a: = float(se.get("min_particles", 0))
	var o: = float(se.get("spawn_rate", 1))
	var c: = 0.0
	var u: = int(ceil(r / burst))
	for e in u:
		if out.size() >= cap:
			break
		var t: = minf(a, c + o)
		var cnt: = int(floor(t)) - int(floor(c))
		c = t
		for k in cnt:
			if out.size() >= cap:
				break
			out.append(n + e * burst)
	if out.is_empty() and a > 0.0 and (o > 0.0 or not p234_on or not rate0) and not p252_on:
		out.append(n)
	return out


static func combine_births(parent: PackedFloat32Array, own: PackedFloat32Array, cap: int) -> PackedFloat32Array:
	if parent.size() == 1 and parent[0] == 0.0:
		return own
	var out: = PackedFloat32Array()
	for r in parent:
		for e in own:
			out.append(r + e)
	out.sort()
	if out.size() > cap:
		out.resize(cap)
	return out

func _compile(n: Dictionary, parent_births: PackedFloat32Array, cap_emit: int, cap_births: int, parent_cp: = PackedInt32Array()) -> NodeT:
	node_count += 1
	var t: = NodeT.new()
	t.name = str(n.get("name", ""))
	var ctrls: Dictionary = n.get("controllers", {}) if n.get("controllers") is Dictionary else {}
	t.ctrls = ctrls
	for k in ctrls:
		if not SUPPORTED_CTRLS.has(k):
			_unsup(t, "ctrl:" + k)
	var gd: Dictionary = n.get("global_data", {}) if n.get("global_data") is Dictionary else {}
	t.int0 = int(gd.get("int0", 0))
	t.life_valid = t.int0 >= 1 and t.int0 <= 1200
	var own_births: = emit_births(_first(ctrls.get("StaticEmit")), cap_emit, p240_ok or p252_on)
	if p252_on:
		own_births = p252_own(_first(ctrls.get("StaticEmit")), own_births, cap_emit) if _p252_child else PackedFloat32Array([0.0])
	t.p259_own = own_births
	t.births = combine_births(parent_births, own_births, cap_births)
	t.cmds = []
	for c in n.get("render_commands", []):
		if p267_on and c is Dictionary and p267_never(c, t.int0):
			continue
		t.cmds.append(c)
	for c in n.get("program", []):
		t.cmds.append(c)
	for c in t.cmds:
		if not SUPPORTED_CMDS.has(str(c.get("cmd", ""))):
			_unsup(t, "cmd:" + str(c.get("cmd", "")))
	t.view = str((n.get("view_mode", {}) as Dictionary).get("cmd", "ViewNone")) if n.get("view_mode") is Dictionary else "ViewNone"
	if not SUPPORTED_VIEW.has(t.view):
		_unsup(t, "view:" + t.view)
	var shape = ctrls.get("Shape")
	var render: = "None"
	if shape is Dictionary:
		render = str(shape.get("render", "None"))
		t.resource = shape.get("resource", {}) if shape.get("resource") is Dictionary else {}
	if not SUPPORTED_RENDER.has(render):
		_unsup(t, "render:" + render)
	var lm = _first(ctrls.get("LinkMode"))
	if lm is Dictionary and lm.get("ints") is Array:
		t.link_ints = lm.ints

	for c in t.cmds:
		var cmd: = str(c.get("cmd", ""))
		var p = c.get("param")
		if cmd == "SetRotation" and int(c.get("type", 0)) == 3 and p226_graph and (p240_ok or p245_m3_all) and t.p226_q == null and p is Dictionary and p.get("matrix") is Array and p.matrix.size() == 16:
			t.p226_q = sro_quat(p.matrix)
		elif cmd == "SetRotation" and t.rot0 == null and p is Dictionary and p.get("matrix") is Array and p.matrix.size() == 16:
			t.rot0 = sro_quat(p.matrix)
		elif cmd == "Attraction" and (p is float or p is int):
			t.p237_att += float(p)
		elif cmd == "SetRVelocity" and t.rvel == null and p is Dictionary and p.get("matrix") is Array and p.matrix.size() == 16:
			t.rvel = sro_quat(p.matrix)
		elif cmd == "SetBANPos" and t.ban_pos.is_empty() and p is Dictionary and p.get("frames") is Array:
			for f in p.frames:
				t.ban_pos.append(Vector3(float(f[0]), float(f[1]), float(f[2])))
		elif cmd == "SetBANRot" and t.ban_rot.is_empty() and p is Dictionary and p.get("matrices") is Array:
			for m in p.matrices:
				t.ban_rot.append(sro_quat(m))
	if not t.ban_pos.is_empty():
		t.ban_ping = _ban_pingpong(t.ban_pos)
	if render == "None":
		t.render = "None"
		for c in t.cmds:
			if str(c.get("cmd", "")) == "SetPosition":
				t.static_pos += _vec(c.get("param"))
				if int(c.get("type", 0)) / 3 == 1:
					t.p237_pm = true
	elif render == "LinkPipe" or render == "LinkDPipe" or render == "LinkObj":
		t.render = "Link"
		t.link = _compile_link(t)
		t.link.p259_kind = render
		if p259_compile:
			t.p259_leaf = _compile_leaf(t, false)
		link_count += 1
	elif render == "Plate" or render == "Mesh":
		t.render = render
		t.leaf = _compile_leaf(t, render == "Mesh")
		leaf_count += 1
	else:
		t.render = "None"
	p226_copies(t, parent_births, own_births, parent_cp, cap_births)
	for ch in n.get("children", []):
		if ch is Dictionary:
			var p252_save: = _p252_par
			var p252_child_was: = _p252_child
			_p252_par = [t.int0 if t.life_valid else -1, ctrls.has("NormalTimeLoopLife")]
			_p252_child = true
			t.children.append(_compile(ch, t.births, cap_emit, cap_births, t.p226_cp))
			_p252_par = p252_save
			_p252_child = p252_child_was
	return t

func _unsup(t: NodeT, what: String) -> void :
	t.unsupported.append(what)
	unsupported[what] = int(unsupported.get(what, 0)) + 1

static func _vec(p) -> Vector3:
	if p is Array and p.size() >= 3:
		return Vector3(float(p[0]), float(p[1]), float(p[2]))
	return Vector3.ZERO

static func _ban_pingpong(frames: Array) -> bool:

	if frames.size() < 2:
		return false
	var a: Vector3 = frames[0]
	var mx: = 0.0
	for f in frames:
		mx = maxf(mx, (f - a).length())
	return mx > 0.0001 and (frames[-1] - a).length() / mx > 0.15

func _compile_leaf(t: NodeT, is_mesh: bool) -> LeafT:
	var L: = LeafT.new()
	L.is_mesh = is_mesh
	L.view = t.view
	if is_mesh and t.view == "ViewVBillboard" and _vbmesh_elem(t):
		L.view = "ViewBillboard"
	L.backface = int(t.resource.get("backface", 1))
	var meshes: Array = t.resource.get("meshes", []) if t.resource.get("meshes") is Array else []
	if meshes.size() > 0 and meshes[0] is Dictionary:
		var m0: Dictionary = meshes[0]
		if m0.get("mesh") != null:
			L.mesh_name = str(m0.mesh)
		var tx = m0.get("textures", [])
		if tx is Array and tx.size() > 0 and tx[0] != null:
			L.texture = str(tx[0])
	for c in t.cmds:
		var cmd: = str(c.get("cmd", ""))
		var p = c.get("param")
		var typ: = int(c.get("type", 0))
		match cmd:
			"Attraction":
				L.attraction += float(p) if (p is float or p is int) else 0.0
			"SetPosition":
				L.ops.append({"kind": "pos", "type": typ, "vec": _vec(p), "cmd": c})
			"SetSpherePos":
				var v: = _vec(p)
				L.ops.append({"kind": "sphere", "type": typ, "vec": Vector3(absf(v.x), absf(v.y), absf(v.z)), "cmd": c})
			"SetVelocity":
				L.ops.append({"kind": "vel", "type": typ, "vec": _vec(p), "cmd": c})
			"Force":
				L.ops.append({"kind": "force", "type": typ, "vec": _vec(p), "cmd": c})
			"SetConePos", "SetConeVel", "ConeForce":
				var kind: = "conePos" if cmd == "SetConePos" else ("coneVel" if cmd == "SetConeVel" else "coneForce")
				L.ops.append({"kind": kind, "type": typ, "cone": _cone(p), "cmd": c})
			"SetGraphDiffuse":
				if p is Dictionary and p.get("frames") is Array and p.frames.size() > 0:
					L.diffuse_frames = p.frames
			"SetGraphScale":
				if p is Dictionary and p.get("frames") is Array and p.frames.size() > 0:
					L.scale_frames = p.frames
			"SetGraphRandomScale":
				L.random_scale = true
			"SetShapeRot":
				if L.shape_rot == null and p is Dictionary and p.get("matrix") is Array:
					L.shape_rot = p.matrix
			"SetShapeRotVel":
				if L.shape_rot_vel == null and p is Dictionary and p.get("matrix") is Array:
					L.shape_rot_vel = p.matrix
					L.p228_spin_cmd = c
			"TextureSlide":
				if L.slide == null:
					L.slide = c
	return L

static func _cone(p) -> Dictionary:
	var v = p.get("vec", [0, 0, 0]) if p is Dictionary else [0, 0, 0]
	return {"minR": float(v[0]), "maxR": float(v[1]), "angle": float(v[2]) * PI / 180.0}

func _compile_link(t: NodeT) -> LinkT:
	var K: = LinkT.new()
	var meshes: Array = t.resource.get("meshes", []) if t.resource.get("meshes") is Array else []
	if meshes.size() > 0 and meshes[0] is Dictionary:
		var tx = meshes[0].get("textures", [])
		if tx is Array and tx.size() > 0 and tx[0] != null:
			K.texture = str(tx[0])
	for c in t.cmds:
		var cmd: = str(c.get("cmd", ""))
		var p = c.get("param")
		match cmd:
			"SetPosition":
				K.static_pos += _vec(p)
			"SetSpherePos":
				var v: = _vec(p)
				K.sphere = Vector3(absf(v.x), absf(v.y), absf(v.z))
			"SetVelocity":
				K.vel += _vec(p)
			"SetConeVel":
				K.cone_vels.append(_cone(p))
			"Force":
				K.force += _vec(p)
			"SetGraphDiffuse":
				if p is Dictionary and p.get("frames") is Array and p.frames.size() > 0:
					K.diffuse_frames = p.frames
			"SetGraphScale":
				if p is Dictionary and p.get("frames") is Array and p.frames.size() > 0:
					K.scale_frames = p.frames
			"TextureSlide":
				if K.slide == null:
					K.slide = c
	var dg = _first(t.ctrls.get("DiffuseGraph"))
	if K.diffuse_frames == null and dg is Dictionary:
		K.alpha_keys = dg.get("alpha", {}).get("keys") if dg.get("alpha") is Dictionary else null
		K.diffuse_keys = dg.get("color", {}).get("keys") if dg.get("color") is Dictionary else null
		if K.alpha_keys is Array and K.alpha_keys.is_empty():
			K.alpha_keys = null
		if K.diffuse_keys is Array and K.diffuse_keys.is_empty():
			K.diffuse_keys = null
	var sg = _first(t.ctrls.get("ScaleGraph"))
	if K.scale_frames == null and sg is Dictionary and sg.get("x") is Dictionary:
		K.scale_keys_x = sg.x.get("keys")
		if K.scale_keys_x is Array and K.scale_keys_x.is_empty():
			K.scale_keys_x = null
	return K




static func window(c: Dictionary, life: int):
	var b1: = int(c.get("b1", 0))
	var st: = float(c.get("start", 0))
	var en: = float(c.get("end", 1))
	var f2: = float(c.get("f2", 0))
	if b1 == 0 and st == 0.0 and f2 == 0.0:
		return null
	var o: int = life * int(st / 100.0) if (b1 & 1) else int(st)
	var s: = b1 >> 1
	var cc: = 0
	match (s >> 1) % 5:
		1:
			cc = life * int(f2 / 100.0)
		2:
			cc = o + int(f2)
		3:
			cc = o - life * int(f2 / -100.0)
		4:
			cc = o if f2 < 1.0 else o + int(f2 * ((life * en / 100.0) if (s & 1) else en))
		_:
			cc = int(f2)
	if cc >= life:
		cc = life - 1
	if cc < o:
		cc = o
	if o <= 0 and cc >= life - 1:
		return null
	return {"first": maxi(0, o), "span": cc - maxi(0, o) + 1}


static func slide_count(b1: int, st: float, en: float, f2: float, life: int) -> int:
	var a: int = life * int(st / 100.0) if (b1 & 1) else int(st)
	var o: = b1 >> 1
	var s: float = life * en / 100.0 if (o & 1) else en
	var c: = 0
	match (o >> 1) % 5:
		1:
			c = life * int(f2 / 100.0)
		2:
			c = a + int(f2)
		3:
			c = a - life * int(f2 / -100.0)
		4:
			if f2 < 1.0:
				return 0
			c = a + int(f2 * s)
		_:
			c = int(f2)
	if c >= life:
		c = life - 1
	if c > life or a > c or s < 1e-06:
		return 0
	return int((c - a) / s) + 1

static func slide_cells(cmd, life: int) -> PackedVector4Array:
	var out: = PackedVector4Array()
	if not (cmd is Dictionary):
		return out
	var p = cmd.get("param")
	var grid = p.get("grid") if p is Dictionary else null
	if not (grid is Array) or grid.size() < 3:
		return out
	var cols: = maxi(1, int(grid[0]))
	var rows: = maxi(1, int(grid[1]))
	var step: = float(grid[2])
	var n: = slide_count(int(cmd.get("b1", 0)), float(cmd.get("start", 0)), float(cmd.get("end", 0)), float(cmd.get("f2", 0)), life)
	if n < 1:
		return out
	var cw: = 1.0 / cols
	var ch: = 1.0 / rows
	var d: = 0.0
	for e in n:
		var k: = int(d)
		out.append(Vector4((k % cols) * cw, (int(k / cols) % rows) * ch, cw, ch))
		d += step
	return out


static func key_scalar(keys: Array, t: float) -> float:
	if keys.is_empty():
		return NAN
	if t <= float(keys[0][0]):
		return float(keys[0][1])
	for r in range(1, keys.size()):
		if t <= float(keys[r][0]):
			var i: = float(keys[r - 1][0])
			var o: = float(keys[r][0])
			var f: = (t - i) / (o - i) if o > i else 0.0
			return lerpf(float(keys[r - 1][1]), float(keys[r][1]), f)
	return float(keys[-1][1])


static func _mix4(a: Array, b: Array, f: float, dflt: float) -> Vector4:
	var r: = Vector4()
	for k in 4:
		if k >= a.size():
			r[k] = dflt
			continue
		var x: = float(a[k])
		var y: = float(b[k]) if k < b.size() else x
		r[k] = x + (y - x) * f
	return r


static func key_vec(keys: Array, t: float, dflt: float) -> Vector4:
	if t <= float(keys[0][0]):
		return _mix4(keys[0][1], keys[0][1], 0.0, dflt)
	for i in range(1, keys.size()):
		if t <= float(keys[i][0]):
			var a: = float(keys[i - 1][0])
			var s: = float(keys[i][0])
			return _mix4(keys[i - 1][1], keys[i][1], (t - a) / (s - a) if s > a else 0.0, dflt)
	return _mix4(keys[-1][1], keys[-1][1], 0.0, dflt)


static func frames_vec(frames: Array, t: float, dflt: float) -> Vector4:
	if frames.size() == 1:
		return _mix4(frames[0], frames[0], 0.0, dflt)
	var r: = clampf(t, 0.0, 1.0) * (frames.size() - 1)
	var a: = mini(int(floor(r)), frames.size() - 2)
	return _mix4(frames[a], frames[a + 1], r - a, dflt)

static func _mat_mul(e: Array, t: Array) -> Array:
	var n: = []
	n.resize(16)
	for r in 4:
		for i in 4:
			var a: = 0.0
			for k in 4:
				a += float(e[r * 4 + k]) * float(t[k * 4 + i])
			n[r * 4 + i] = a
	return n

const IDENT16: = [1.0, 0, 0, 0, 0, 1.0, 0, 0, 0, 0, 1.0, 0, 0, 0, 0, 1.0]



static func _proj(m: Array) -> Projection:
	if m.has(null):
		m = m.map( func(x): return 0.0 if x == null else x)
	return Projection(Vector4(float(m[0]), float(m[4]), float(m[8]), float(m[12])), 
		Vector4(float(m[1]), float(m[5]), float(m[9]), float(m[13])), 
		Vector4(float(m[2]), float(m[6]), float(m[10]), float(m[14])), 
		Vector4(float(m[3]), float(m[7]), float(m[11]), float(m[15])))

func leaf_tables(L: LeafT, life: int, node_raw_ctrls: Dictionary) -> LeafTables:

	if L.tables.has(life):
		return L.tables[life]
	var T: = LeafTables.new()
	T.life = life
	var dg = _first(node_raw_ctrls.get("DiffuseGraph"))
	var sg = _first(node_raw_ctrls.get("ScaleGraph"))
	var ckeys = dg.get("color", {}).get("keys") if dg is Dictionary and dg.get("color") is Dictionary else null
	var akeys = dg.get("alpha", {}).get("keys") if dg is Dictionary and dg.get("alpha") is Dictionary else null
	if ckeys is Array and ckeys.is_empty():
		ckeys = null
	if akeys is Array and akeys.is_empty():
		akeys = null
	var has_dg: = dg is Dictionary
	var skeys = null
	if sg is Dictionary and sg.get("x") is Dictionary and sg.get("y") is Dictionary and sg.get("z") is Dictionary:
		skeys = [sg.x.get("keys", []), sg.y.get("keys", []), sg.z.get("keys", [])]
	L.diffuse_color_keys = ckeys
	L.diffuse_alpha_keys = akeys
	L.scale_keys = skeys
	T.has_diffuse = has_dg or L.diffuse_frames != null
	T.has_scale = skeys != null or L.scale_frames != null
	T.tint.resize(life)
	T.scale.resize(life)
	for d in life:
		var f: = minf(1.0, float(d) / (life - 1)) if life > 1 else 0.0
		var tint: = Color(1, 1, 1, 1)
		if has_dg:
			var c: = Vector4(255, 255, 255, 255)
			if ckeys != null:
				c = key_vec(ckeys, f, 255.0)
			var a: = 255.0
			if akeys != null:
				var v: = key_scalar(akeys, f)
				a = 255.0 if is_nan(v) else v
			tint = Color(c.x / 255.0, c.y / 255.0, c.z / 255.0, a / 255.0)
		elif L.diffuse_frames != null:
			var c2: = frames_vec(L.diffuse_frames, f, 255.0)
			tint = Color(c2.x / 255.0, c2.y / 255.0, c2.z / 255.0, c2.w / 255.0)
		T.tint[d] = tint
		var sc: = Vector3.ONE
		if skeys != null:
			sc = Vector3(_nz(key_scalar(skeys[0], f)), _nz(key_scalar(skeys[1], f)), _nz(key_scalar(skeys[2], f)))
		elif L.scale_frames != null:
			var s4: = frames_vec(L.scale_frames, f, 1.0)
			sc = Vector3(s4.x, s4.y, s4.z)
		T.scale[d] = sc

	if L.shape_rot != null or L.shape_rot_vel != null:
		var a16: Array = L.shape_rot if (L.shape_rot is Array and L.shape_rot.size() == 16) else IDENT16
		var o16: Array = L.shape_rot_vel if (L.shape_rot_vel is Array and L.shape_rot_vel.size() == 16) else IDENT16


		var pa: = _proj(a16)
		var po: = _proj(o16)
		if L.is_mesh:
			T.mesh_rot.resize(life)
		else:
			T.spin.resize(life)


		var sw = window(L.p228_spin_cmd, life) if (p228_on and L.p228_spin_cmd is Dictionary) else null
		for e in life:
			if L.is_mesh:

				var b: = Basis(Vector3(pa.x.x, pa.y.x, pa.z.x), Vector3(pa.x.y, pa.y.y, pa.z.y), Vector3(pa.x.z, pa.y.z, pa.z.z))
				if b.determinant() < 0.0:
					b = Basis(b.x, - b.y, b.z)
				T.mesh_rot[e] = b.get_rotation_quaternion()
			else:
				T.spin[e] = Vector4(pa.x.x, pa.y.x, pa.x.y, pa.y.y)
			if sw == null or (e >= int(sw.first) and e < int(sw.first) + int(sw.span)):
				pa = po * pa
	T.slide = slide_cells(L.slide, life)
	for op in L.ops:
		var k: String = op.kind
		if k == "vel" or k == "force" or k == "coneVel" or k == "coneForce":
			T.windows.append(window(op.cmd, life))
		else:
			T.windows.append(null)
	L.tables[life] = T
	return T

static func _nz(v: float) -> float:
	return 1.0 if is_nan(v) else v






func _vbmesh_elem(t: NodeT) -> bool:
	if not FxMat.vbmesh_elem:
		return false
	var ok: = p325_vbmesh_all
	for k in FxMat.fx2_vbmesh_paths:
		if path.contains(str(k)):
			ok = true
	if not ok:
		return false
	for c in t.cmds:
		if str(c.get("cmd", "")) == "SetVelocity":
			return false
	return true



static func p226_copies(t: NodeT, parent: PackedFloat32Array, own: PackedFloat32Array, parent_cp: PackedInt32Array, cap: int) -> void :
	var m3: = t.p226_q != null
	if not m3 and parent_cp.is_empty():
		return
	var pairs: Array = []
	if parent.size() == 1 and parent[0] == 0.0:
		for e in own.size():
			pairs.append([own[e], e if m3 else (parent_cp[0] if parent_cp.size() > 0 else -1)])
	else:
		for i in parent.size():
			for e in own.size():
				pairs.append([parent[i] + own[e], e if m3 else (parent_cp[i] if i < parent_cp.size() else -1)])
		pairs.sort_custom( func(a, b): return a[0] < b[0])
		if pairs.size() > cap:
			pairs.resize(cap)
	var bs: = PackedFloat32Array()
	var cp: = PackedInt32Array()
	for q in pairs:
		bs.append(q[0])
		cp.append(q[1])
	t.births = bs
	t.p226_cp = cp


static var p228_on: = false


static var p226_graph: = true



static var p234_on: = true



static func p236_mark(t: NodeT, above: bool) -> void :
	t.p236_ban = above or not t.ban_pos.is_empty() or not t.ban_rot.is_empty()
	for c in t.children:
		p236_mark(c, t.p236_ban)






static var p240_all: = false
const P240_EFPS: = ["/skill/europe/wizard_fire_bolt_b.", "/skill/europe/cleric_devide_healshield_keep_a.", 
	"/skill/europe/bard_dance_magical_a.", "/skill/europe/bard_dance_magic_apply_a.", "/skill/europe/cleric_devide_ready_a.", 
	"/skill/europe/cleric_holy_circle_a.", "_ganggi_keep_", "_gigongta_keep_", "/skill/china/fire_hwabyeok_keep", 
	"/skill/china/lightning_gyeonggong_keep", 

	"/skill/europe/wizard_earth_root_a.", "/battle/deco_wind_screw_a.", "/skill/europe/cleric_blessing_body_a.", 
	"/skill/europe/cleric_blessing_force_a.", "/skill/china/spear_pierce_shoot_c.", 


	"/hiteffect/hit_4_cold_assist_b.", "/hiteffect/hit_4_temptation.", "/skill/china/fire_gongup_effect_a.", 
	"/skill/china/fire_gongup_effect_c.", "/skill/china/spear_pierce_shoot_b.", "/skill/china/water_resurrection_effect_b.", 
	"/skill/europe/bard_dance_mana_a.", "/skill/europe/bard_pleasure_move_a.", "/skill/europe/rog_poison_trap_a.", 
	"/skill/europe/skill_harp_base."]
var p240_ok: = true

static func p240_allowed(p: String) -> bool:
	if p240_all:
		return true
	for k in P240_EFPS:
		if p.contains(k):
			return true
	for k in P245_EFPS:
		if p.contains(k):
			return true
	for k in P249_EFPS:
		if p.contains(k):
			return true
	for k in P251_EFPS:
		if p.contains(k):
			return true
	return false






static var p245_m3_all: = true


const P245_EFPS: = ["/skill/china/cold_bingpan_ice", "/skill/china/cold_gigongjang_shot_", "/skill/china/fire_gigongsul_fire_", 
	"/skill/china/force_bow_area.", "/skill/china/force_bow_critical.", "/skill/china/force_bow_critical_a.", 
	"/skill/china/lightning_storm_shoot_", "/skill/china/mirage_bow_critical.", "/skill/china/mirage_bow_smash.", 
	"/skill/china/mirage_bow_area.", "/skill/china/mirage_bow_gwantong.", "/skill/china/mirage_bow_chain.", 
	"/skill/china/water_juhwa_shot_", 
	"skill_bonemage_magicattack_motion", "skill_devilsaytan_ac4_bomb", 

	"/skill/china/cold_gigongsul_ice_"]





const P249_EFPS: = [
	"/monster/eu/etc/mirage_wind_bolt_chain.", "/monster/eu/skill/skill_bigspider_ac2_poison_shot.", "/monster/eu/skill/skill_bigspider_ac3_spiderline_shot.", 
	"/monster/eu/skill/skill_cos_lizard_ac1_shot.", "/monster/eu/skill/skill_devilsaytan_ac4_shot.", "/monster/eu/skill/skill_dowb_ac2_windblade_shot.", 
	"/monster/eu/skill/skill_flammaster_ac2_shot.", "/monster/eu/skill/skill_ladon_ac2_thunder_shot.", "/monster/eu/skill/skill_siren_ac2_sound_shot.", 
	"/monster/eu/skill/skill_siren_ac3_sound_shot.", "/monster/eu/skill/skill_tombbugghost_thorn_shot.", "/monster/eu/skill/skill_tomesoldier_ac3_zangpung.", 
	"/monster/eu/skill/skill_whitesnake_ac1_redglass_shot.", "/monster/eu/skill/skill_whitesnake_ac2_blackglass_shot.", "/monster/eu/skill/skill_whitesnake_ac4_greenglass_shot.", 
	"/monster/eu/skill/skill_whitesnake_ac5_blueglass_shot.", "/monster/event/event_princess_ac3_shot.", "/monster/rm_rocky_sonnar.", 
	"/monster/skill_bonegeneral_swordforce_dust.", "/monster/skill_bonegeneral_swordforce_shot.", "/monster/skill_bonemage_chainlightning_shot.", 
	"/monster/skill_bonemage_lightning_shot.", "/monster/skill_devilbug_gas_shot.", "/monster/skill_earthking_fire_shot.", 
	"/monster/skill_earthking_firebomb_shot.", "/monster/skill_isyutaru_icestorm_shot.", "/monster/skill_isyutaru_wand_shot.", 
	"/monster/skill_nachal_attack1-1_shot.", "/monster/skill_nachal_attack1-2_shot.", "/monster/skill_nachal_attack1-3_shot.", 
	"/monster/skill_planar_cold_shot.", "/monster/skill_planar_sonnar.", "/monster/skill_scorpion_poison_shot.", 
	"/monster/skill_tombstone_force_shot.", "/monster/skill_tombstone_force_shot_01.", "/monster/skill_tombstone_ghost_shot.", 
	"/monster/skill_tombstone_ghost_shot_01.", "/monster/skill_uruchi_swordforce_dust.", "/monster/skill_uruchi_swordforce_shot.", 
	"/monster/skill_whitespider_cold_shot.", "/monster/skill_whitespider_poison_shot.", "/monster/skill_yeoha_force_shot.", 
	"/skill/china/mirage_bow_fire.", "/skill/china/mirage_bow_normal.", "/skill/china/mirage_bow_poison.", 
	"/skill/china/sword_geomgi_shoot_a.", "/skill/china/sword_geomgi_shoot_b.", "/skill/china/sword_geomgi_shoot_c.", 
	"/skill/china/sword_geomgi_shoot_d.", "/skill/europe/bard_battle_pierce_a.", "/skill/europe/bard_battle_pierce_b.", 
	"/skill/europe/bard_hystery_change_a.", "/skill/europe/rog_trans_absorption.", "/skill/europe/skill_staff_base.", 
	"/skill/europe/warlock_blood_flower_a.", "/skill/europe/warlock_blood_flower_b.", "/skill/europe/warlock_blood_touch_a.", 
	"/skill/europe/wizard_cold_bolt_a.", "/skill/europe/wizard_cold_bolt_b.", "/skill/europe/wizard_fire_bolt_a.", 
	"/skill/europe/wizard_light_lighting_b."]




const P251_EFPS: = [
	"/skill/china/bow_range_motion_a.png.", "/skill/china/bow_range_motion_b.png.", "/skill/china/bow_range_motion_c.png.", 
	"/skill/china/cold_bingbyeok_keep_b.png.", "/skill/china/cold_bingbyeok_keep_c.png.", "/skill/china/cold_gigongta_motion_a.png.", 
	"/skill/china/cold_gigongta_motion_b.png.", "/skill/china/cold_gigongta_motion_c.png.", "/skill/china/fire_gigongta_motion_a.png.", 
	"/skill/china/fire_gigongta_motion_b.png.", "/skill/china/fire_gigongta_motion_c.png.", "/skill/china/fire_hwabyeok_keep_a.png.", 
	"/skill/china/fire_hwabyeok_keep_b.png.", "/skill/china/fire_hwabyeok_keep_c.png.", "/skill/china/lightning_gigongta_motion_a.png.", 
	"/skill/china/water_hpheal_effect_c.png.", "/skill/europe/bard_dance_heal_a.png.", "/skill/europe/bard_dance_magical_a.png.", 
	"/skill/europe/bard_dance_mana_a.png.", "/skill/europe/bard_dance_physical_a.png.", "/skill/europe/bard_hystery_discord_a.png.", 
	"/skill/europe/rog_poison_weapon_motion_a.png."]





static var p252_on: = true
var _p252_par: Array = [-1, false]

func p252_own(se, own: PackedFloat32Array, cap: int) -> PackedFloat32Array:
	var pl: = int(_p252_par[0])
	if pl < 1:
		return own
	if _p265_loop and se is Dictionary:
		return p265_loop_births(se, pl, cap)
	if bool(_p252_par[1]):

		if not (se is Dictionary):
			return own
		var a: = float(se.get("min_particles", 0))
		var own_in: = PackedFloat32Array()
		for e0 in own:
			if e0 < pl:
				own_in.append(e0)
		own = own_in
		if own.is_empty() or own.size() >= int(a):
			return own
		var out: = PackedFloat32Array(own)
		var w: = 1
		while out.size() < int(a) and out.size() < cap and w * pl < 1200:
			for e in own:
				if out.size() >= int(a) or out.size() >= cap:
					break
				out.append(e + w * pl)
			w += 1
		return out
	var kept: = PackedFloat32Array()
	for e in own:
		if e < pl:
			kept.append(e)
	return kept
var _p252_child: = false


static var p259_compile: = true


var _p265_loop: = false






static func p265_loop_births(se: Dictionary, pl: int, capn: int) -> PackedFloat32Array:
	var out: = PackedFloat32Array()
	var delay: = int(maxf(0.0, float(se.get("min", 0))))
	var window: = int(maxf(0.0, float(se.get("max", 0))))
	var spacing: = int(maxf(1.0, float(se.get("burst_rate", 1))))
	var cap: = float(se.get("min_particles", 0))
	var rate: = float(se.get("spawn_rate", 1))
	if cap <= 0.0 or rate <= 0.0 or window <= 0:
		return out
	var acc: = 0.0
	var T: = delay
	while T < 1200 and out.size() < int(cap) and out.size() < capn:
		var age: = T % pl
		if age >= delay and age < delay + window and age < pl and (T - delay) % spacing == 0:
			var t: = minf(cap, acc + rate)
			var cnt: = int(floor(t)) - int(floor(acc))
			acc = t
			for k in cnt:
				out.append(float(T))
		T += 1
	return out




static var p267_on: = true

static func p267_never(c: Dictionary, life_ticks: int) -> bool:
	var life: = maxi(1, life_ticks)
	var b1: = int(c.get("b1", 0))
	var p0: = float(c.get("start", 0))
	var p1: = float(c.get("end", 0))
	var p2: = float(c.get("f2", 0))
	var first: int = int(p0 / 100.0) * life if (b1 & 1) else int(p0)
	var step: float = life * p1 / 100.0 if (b1 & 2) else p1
	var last: = 0
	match (b1 >> 2) % 5:
		0:
			last = int(p2)
		1:
			last = int(p2 / 100.0) * life
		2:
			last = first + int(p2)
		3:
			last = first - int(p2 / -100.0) * life
		_:
			if p2 < 1.0:
				return true
			last = first + int(p2 * step)
	last = mini(last, life - 1)
	return first > last or step < 1e-06



static var p325_vbmesh_all: = true
