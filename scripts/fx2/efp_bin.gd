extends RefCounted





class Reader:
	var d: PackedByteArray
	var pos: = 0
	var fail: = false
	func _init(b: PackedByteArray) -> void :
		d = b
	func left() -> int:
		return d.size() - pos
	func u8() -> int:
		if left() < 1:
			fail = true
			pos = d.size()
			return 0
		pos += 1
		return d[pos - 1]
	func u16() -> int:
		if left() < 2:
			fail = true
			pos = d.size()
			return 0
		pos += 2
		return d.decode_u16(pos - 2)
	func u32() -> int:
		if left() < 4:
			fail = true
			pos = d.size()
			return 0
		pos += 4
		return d.decode_u32(pos - 4)
	func i32() -> int:
		if left() < 4:
			fail = true
			pos = d.size()
			return 0
		pos += 4
		return d.decode_s32(pos - 4)
	func f32() -> float:
		if left() < 4:
			fail = true
			pos = d.size()
			return 0.0
		pos += 4
		return d.decode_float(pos - 4)
	func skip(k: int) -> bool:
		if k > left():
			fail = true
			pos = d.size()
			return false
		pos += k
		return true
	func seek(p: int) -> bool:
		if p > d.size():
			fail = true
			return false
		pos = p
		return true
	func str_(mx: = 4096) -> String:
		var n: = u32()
		if fail or n > mx or n > left():
			fail = true
			return ""
		var s: = d.slice(pos, pos + n).get_string_from_ascii()
		pos += n
		return s

const NO_PAYLOAD: = ["NeverExtinct", "NormalTimeExtinct", "NormalTimeLoop", "ViewNone", "ViewBillboard", "ViewYBillboard", 
	"ViewVBillboard", "RenderNone", "RenderPlate", "RenderMesh", "RenderLinkPipe", "RenderLinkDPipe", "RenderLinkObj", 
	"ProgramUpdate", "NormalTimeLife", "NormalTimeLoopLife"]
const FIXED: = {"StaticEmit": 20, "SetRotationMat": 64, "SetRVelocityMat": 64, "SetRotation": 76, "SetRVelocity": 76, 
	"SetRotationAxis": 80, "SetRVelocityAxis": 80, "SetShapeRot": 80, "SetShapeRotVel": 80, "SetPosition": 12, 
	"SetSpherePos": 12, "SetVelocity": 12, "Force": 12, "SetConePos": 24, "SetConeVel": 24, "ConeForce": 24, 
	"Attraction": 4, "SetGraphRandomScale": 4}
const COUNTED: = {"TextureSlide": [12, 16], "SetGraphScale": [0, 12], "SetGraphDiffuse": [0, 4], "SetBANRot": [4, 64], 
	"SetBANPos": [4, 12]}

static var _cache: = {}
var err: = ""
var r: Reader

static func load_efp(path: String):
	if _cache.has(path):
		return _cache[path]
	var f: = FileAccess.open(path, FileAccess.READ)
	if f == null:
		_cache[path] = null
		return null
	var b: = f.get_buffer(f.get_length())
	var p = load("res://scripts/fx2/efp_bin.gd").new()
	var res = p.parse_efp(b)
	if res == null:
		push_warning("FX2 efp %s: %s" % [path, p.err])
	_cache[path] = res
	return res

func _fail(m: String) -> bool:
	if err == "":
		err = "%s @0x%X" % [m, r.pos]
	return false

func _count(unit: int) -> int:
	var n: = r.u32()
	if r.fail:
		_fail("eof")
		return -1
	if unit > 0 and n * unit > r.left():
		_fail("bad count")
		return -1
	return n

func _skip_counted(prefix: int, unit: int) -> bool:
	if not r.skip(prefix):
		return _fail("eof")
	var n: = _count(unit)
	if n < 0:
		return false
	return r.skip(n * unit) or _fail("eof")

func _skip_blend(value_bytes: int) -> bool:
	if not r.skip(8):
		return _fail("eof")
	var n: = _count(4 + value_bytes)
	if n < 0:
		return false
	return r.skip(n * (4 + value_bytes)) or _fail("eof")

func _skip_strlist() -> bool:
	var n: = _count(4)
	if n < 0:
		return false
	for i in n:
		r.str_()
		if r.fail:
			return _fail("bad string")
	return true

func _command_payload(c: String) -> bool:
	if c in NO_PAYLOAD:
		return true
	if FIXED.has(c):
		return r.skip(int(FIXED[c])) or _fail("eof")
	if COUNTED.has(c):
		return _skip_counted(int(COUNTED[c][0]), int(COUNTED[c][1]))
	return _fail("unknown command '%s'" % c)

func _source() -> Dictionary:
	var s: = {"has": false}
	var has: = r.u8()
	if r.fail or has > 1:
		_fail("source flag")
		return {}
	if has == 0:
		return s
	s.has = true
	s.command = r.str_()
	s.sourceType = r.u8()
	s.sourceByte = r.u8()
	s.times = [r.f32(), r.f32(), r.f32()]
	if r.fail:
		_fail("eof")
		return {}
	var p0: = r.pos
	if not _command_payload(str(s.command)):
		return {}
	s.payload = r.d.slice(p0, r.pos)
	return s

func _source_list() -> Array:
	var n: = _count(1)
	if n < 0:
		return []
	var out: Array = []
	for i in n:
		var s: = _source()
		if s.is_empty():
			return []
		out.append(s)
	return out

func _resource() -> Dictionary:
	var v: Array = []
	for i in 9:
		v.append(r.u32())
	if r.fail:
		_fail("eof")
		return {}
	var res: = {"cull": v[0], "src": v[1], "dst": v[2], "stage1": [v[3], v[4], v[5]], "stage2": [v[6], v[7], v[8]], "meshes": []}
	var n: = _count(8)
	if n < 0:
		return {}
	for i in n:
		var m: = {"mesh": r.str_(), "textures": []}
		var tc: = _count(4)
		if tc < 0:
			return {}
		for j in tc:
			m.textures.append(r.str_())
		res.meshes.append(m)
	return res

func _controller_payload(name: String, block_end: int) -> bool:
	if name == "NormalTimeLife" or name == "NormalTimeLoopLife":
		return true
	if name == "StaticEmit":
		return r.skip(20) or _fail("eof")
	if name == "Program":
		_source_list()
		return err == ""
	if name == "LinkMode":
		return r.skip(16) or _fail("eof")
	if name == "BAN":
		return _skip_strlist()
	if name == "ViewMode":
		r.str_()
		return not r.fail
	if name == "Shape":
		r.str_()
		return not _resource().is_empty()
	if name == "ScaleGraph":
		return _skip_blend(4) and _skip_blend(4) and _skip_blend(4) and (r.skip(8) or _fail("eof"))
	if name == "DiffuseGraph":
		return _skip_blend(1) and _skip_blend(4)
	if block_end > r.d.size() or block_end < r.pos:
		return _fail("unknown controller '%s'" % name)
	return r.seek(block_end) or _fail("eof")

func _global_payload(name: String) -> bool:
	if name == "BlendScaleGraph":
		return _skip_blend(12)
	if name == "BlendDiffuseGraph":
		return _skip_blend(4)
	if name == "BSAnimation":
		return _skip_strlist()
	return _fail("unknown parameter '%s'" % name)

func _obj(depth: int) -> Dictionary:
	if depth > 64:
		_fail("tree too deep")
		return {}
	var skip: = r.u32()
	var base: = r.pos
	var o: = {"name": r.str_(), "controllers": [], "globals": [], "children": []}
	var n: = r.u32()
	if r.fail or n > 4096:
		_fail("bad controller count")
		return {}
	var block_end: = base + skip
	for i in n:
		var cn: = r.str_()
		var p0: = r.pos
		if not _controller_payload(cn, block_end):
			return {}
		o.controllers.append({"name": cn, "payload": r.d.slice(p0, r.pos)})
	o.lifeFrames = r.u32()
	n = r.u32()
	if r.fail or n > 4096:
		_fail("bad parameter count")
		return {}
	for i in n:
		var gn: = r.str_()
		var p1: = r.pos
		if not _global_payload(gn):
			return {}
		o.globals.append({"name": gn, "payload": r.d.slice(p1, r.pos)})
	o.list0 = _source_list()
	o.emitList = _source_list()
	o.list2 = _source_list()
	o.life = _source()
	o.programList = _source_list()
	if err != "":
		return {}
	if r.left() < 20:
		_fail("eof")
		return {}
	o.scalars = r.d.slice(r.pos, r.pos + 20)
	r.pos += 20
	o.view = _source()
	o.res = _resource()
	o.render = _source()
	o.list3 = _source_list()
	o.baked = _source_list()
	if err != "":
		return {}
	var cc: = _count(4)
	if cc < 0:
		return {}
	for i in cc:
		var ch: = _obj(depth + 1)
		if ch.is_empty():
			return {}
		o.children.append(ch)
	return o

func parse_efp(b: PackedByteArray):
	if b.size() < 12 or b.slice(0, 8).get_string_from_ascii() != "JMXVEFF ":
		err = "not a JMXVEFF file"
		return null
	var ver: = b.slice(8, 12).get_string_from_ascii()
	if not (ver in ["0010", "0011", "0012", "0013"]):
		err = "unsupported JMXVEFF version " + ver
		return null
	r = Reader.new(b)
	r.seek(12)
	var out: = {"version": ver, "rootScale": 1.0, "hasRootScale": false, "ints0013": [0, 0, 0]}
	if ver == "0012" or ver == "0013":
		out.hasRootScale = true
		out.rootScale = r.f32()
	if ver == "0013":
		out.ints0013 = [r.i32(), r.i32(), r.i32()]
	if r.fail:
		err = "short header"
		return null
	var root: = _obj(0)
	if root.is_empty():
		return null
	out.root = root
	return out


static func blend_scale_graph(payload: PackedByteArray) -> Array:
	var rd: = Reader.new(payload)
	rd.skip(8)
	var n: = rd.u32()
	var keys: Array = []
	if rd.fail or n * 16 > rd.left():
		return keys
	for i in n:
		keys.append([rd.f32(), Vector3(rd.f32(), rd.f32(), rd.f32())])
	return keys

static func static_emit(p: PackedByteArray) -> Dictionary:
	if p.size() < 20:
		return {}
	return {"start": p.decode_u32(0), "duration": p.decode_u32(4), "interval": p.decode_u32(8), "maxAlive": p.decode_u32(12), 
		"perEvent": p.decode_float(16)}


static var _bms: = {}

static func load_bms(path: String):
	if _bms.has(path):
		return _bms[path]
	var f: = FileAccess.open(path, FileAccess.READ)
	if f == null:
		_bms[path] = null
		return null
	var d: = f.get_buffer(f.get_length())
	var res = _parse_bms(d)
	_bms[path] = res
	return res

static func _seek_section(rd: Reader, off: int) -> bool:
	if off == 0 or off > rd.d.size():
		return false
	rd.pos = off
	return true

static func _parse_bms(d: PackedByteArray):
	if d.size() < 12 or d.slice(0, 7).get_string_from_ascii() != "JMXVBMS":
		return null
	var rd: = Reader.new(d)
	rd.seek(12)
	var h: Array = []
	for i in 12:
		h.append(rd.u32())
	var v_off: int = h[0]
	var skin_off: int = h[1]
	var face_off: int = h[2]
	rd.u32()
	var vflag: = rd.u32()
	rd.u32()
	rd.str_()
	rd.str_()
	rd.u32()
	if rd.fail:
		return null
	var lm: = (vflag & 1024) != 0
	var morph: = (vflag & 2048) != 0
	var stride: = 32 + (8 if lm else 0) + (36 if morph else 0) + 12
	var pos: = PackedVector3Array()
	var uv: = PackedVector2Array()
	var vc: = 0
	if not _seek_section(rd, v_off):
		return null
	vc = rd.u32()
	if rd.fail or vc * stride > rd.left():
		return null
	for i in vc:
		pos.append(Vector3(rd.f32(), rd.f32(), rd.f32()))
		rd.skip(12)
		uv.append(Vector2(rd.f32(), rd.f32()))
		if lm:
			rd.skip(8)
		if morph:
			rd.skip(36)
		rd.skip(12)
	rd.fail = false
	var after_skin: = 0
	if _seek_section(rd, skin_off):
		var bc: = rd.u32()
		if not rd.fail and bc > 0 and bc * 5 <= rd.left():
			for i in bc:
				rd.str_(1024)
			if not rd.fail and vc > 0 and vc * 6 <= rd.left():
				rd.skip(vc * 6)
		after_skin = rd.pos if not rd.fail else 0
	rd.fail = false
	var face_at: = 0
	for at in ([face_off, after_skin] if after_skin > 0 else [face_off]):
		if _plausible(rd, at):
			face_at = at
			break
	if face_at == 0 and after_skin > 0:
		for at in range(maxi(0, after_skin - 64), after_skin + 65):
			if _plausible(rd, at):
				face_at = at
				break
	if face_at == 0 or not _seek_section(rd, face_at):
		return null
	var fc: = rd.u32()
	if rd.fail or fc * 6 > rd.left():
		return null
	var idx: = PackedInt32Array()
	for i in fc * 3:
		var k: = rd.u16()
		idx.append(k if k < vc else 0)
	return {"pos": pos, "uv": uv, "idx": idx}

static func _plausible(rd: Reader, at: int) -> bool:
	rd.fail = false
	if not _seek_section(rd, at):
		return false
	var k: = rd.u32()
	var good: = not rd.fail and k > 0 and k * 6 <= rd.left()
	rd.fail = false
	return good
