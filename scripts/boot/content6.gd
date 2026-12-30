extends Node












const PACK_DIR: = "user://packs/"
const STALL_MS: = 20000
const SPACE_MARGIN: = 64 * 1048576


var _w_have: = 0
var _w_total: = 1
var _w_phase: = ""
var _w_result: = ""
var _w_done: = false
var _w_cancel: = false



static func view(full: Dictionary) -> Dictionary:
	var s6 = full.get("shell6")
	var s5 = full.get("shell5")
	if not (s6 is Dictionary) or not (s6.get("base") is Dictionary):
		return {}
	var chain: Array = []
	if s5 is Dictionary and s5.get("packs") is Array:
		chain = s5.packs
	var url: = str(s5.get("base", full.get("base", ""))) if s5 is Dictionary and s5.get("base") != null else str(full.get("base", ""))
	var packs: Array = [s6.base]
	for p in chain:
		if p is Dictionary and safe_name(str(p.get("file", ""))):
			packs.append(p)
	return {"version": str(s5.get("version", full.get("version", "?"))) if s5 is Dictionary else str(full.get("version", "?")), 
		"base": url, "packs": packs}

static func safe_name(f: String) -> bool:
	return f != "" and not f.contains("/") and not f.contains("\\") and not f.contains("..")


static func is_ok(e: Dictionary) -> bool:
	var path: = PACK_DIR + str(e.get("file", ""))
	if not FileAccess.file_exists(path):
		return false
	var f: = FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() != int(e.get("size", -1)):
		return false
	f.close()
	var mk: = path + ".ok"
	return FileAccess.file_exists(mk) and FileAccess.get_file_as_string(mk).strip_edges() == str(e.get("sha256", "")).to_lower()


static func bytes_left(list: Array) -> int:
	var n: = 0
	for e in list:
		if is_ok(e):
			continue
		n += maxi(0, _dl_size(e) - _dl_have(e))
	return n

static func _dl_size(e: Dictionary) -> int:
	var g = e.get("gz")
	return int(g.get("size", 0)) if g is Dictionary else int(e.get("size", 0))


static func _dl_have(e: Dictionary) -> int:
	var part: = PACK_DIR + str(e.get("file", "")) + ".part"
	var have: = _fsize(part)
	var g = e.get("gz")
	if not (g is Dictionary):
		return have
	var raw: = 0
	var gz: = 0
	for b in blocks_of(e):
		if raw + int(b[0]) > have:
			break
		raw += int(b[0])
		gz += int(b[1])
	return gz


static func blocks_of(e: Dictionary) -> Array:
	var g = e.get("gz")
	if not (g is Dictionary):
		return []
	var out: Array = []
	var bs: = int(g.get("block", 0))
	var left: = int(e.get("size", 0))
	for z in g.get("gzs", []):
		var r: = mini(bs, left)
		out.append([r, int(z)])
		left -= r
	return out


static func space_short(list: Array) -> int:
	var need: = SPACE_MARGIN
	for e in list:
		if not is_ok(e):
			need += maxi(0, int(e.get("size", 0)) - _fsize(PACK_DIR + str(e.get("file", "")) + ".part"))
	var free: = space_left()
	return 0 if free < 0 else need - free

static func space_left() -> int:
	var d: = DirAccess.open(PACK_DIR)
	return int(d.get_space_left()) if d != null else -1

static func _fsize(p: String) -> int:
	if not FileAccess.file_exists(p):
		return 0
	var f: = FileAccess.open(p, FileAccess.READ)
	return int(f.get_length()) if f != null else 0

static func mount_list(v: Dictionary) -> Array:
	var out: Array = []
	for e in v.get("packs", []):
		if is_ok(e):
			out.append(PACK_DIR + str(e.file))
	return out



func fetch_blocking(e: Dictionary, base: String, tls) -> String:
	if is_ok(e):
		return ""
	var pck: = PACK_DIR + str(e.file)
	var g = e.get("gz")
	_w_phase = "download"
	var r: String = _get_blocks(base + str(g.file), pck + ".part", e, g, tls) if g is Dictionary\
	else _get_to(base + str(e.file), pck + ".part", int(e.size), str(e.sha256), tls)
	if r != "":
		return r
	if FileAccess.file_exists(pck):
		DirAccess.remove_absolute(pck)
	DirAccess.rename_absolute(pck + ".part", pck)
	var m: = FileAccess.open(pck + ".ok", FileAccess.WRITE)
	if m:
		m.store_string(str(e.sha256).to_lower())
		m.close()
	return ""


func _open(url: String, from: int, tls) -> Array:
	var m: = RegEx.create_from_string("^(https?)://([^/:]+)(?::(\\d+))?(/.*)$").search(url)
	if m == null:
		return [null, 0, "net: bad url"]
	var https: = m.get_string(1) == "https"
	var hc: = HTTPClient.new()
	if hc.connect_to_host(m.get_string(2), int(m.get_string(3)) if m.get_string(3) != "" else (443 if https else 80), tls if https else null) != OK:
		return [null, 0, "net: connect"]
	var t0: = Time.get_ticks_msec()
	while hc.get_status() == HTTPClient.STATUS_CONNECTING or hc.get_status() == HTTPClient.STATUS_RESOLVING:
		hc.poll()
		if _w_cancel:
			return [null, 0, "cancel"]
		if Time.get_ticks_msec() - t0 > STALL_MS:
			return [null, 0, "net: connect timeout"]
		OS.delay_msec(10)
	if hc.get_status() != HTTPClient.STATUS_CONNECTED:
		return [null, 0, "net: connect status %d" % hc.get_status()]
	var hdr: = PackedStringArray(["Accept-Encoding: identity"])
	if from > 0:
		hdr.append("Range: bytes=%d-" % from)
	if hc.request(HTTPClient.METHOD_GET, m.get_string(4), hdr) != OK:
		return [null, 0, "net: request"]
	t0 = Time.get_ticks_msec()
	while hc.get_status() == HTTPClient.STATUS_REQUESTING:
		hc.poll()
		if _w_cancel:
			return [null, 0, "cancel"]
		if Time.get_ticks_msec() - t0 > STALL_MS:
			return [null, 0, "net: request timeout"]
		OS.delay_msec(10)
	if not hc.has_response():
		return [null, 0, "net: no response"]
	return [hc, hc.get_response_code(), ""]


func _chunk(hc: HTTPClient, last: Array):
	while hc.get_status() == HTTPClient.STATUS_BODY:
		hc.poll()
		if _w_cancel:
			return null
		var c: = hc.read_response_body_chunk()
		if c.size() > 0:
			last[0] = Time.get_ticks_msec()
			return c
		if Time.get_ticks_msec() - int(last[0]) > STALL_MS:
			return null
		OS.delay_msec(5)
	return PackedByteArray()

static func _hash_file(path: String, hctx: HashingContext, upto: int) -> void :
	var rf: = FileAccess.open(path, FileAccess.READ)
	if rf == null:
		return
	var left: = upto
	while left > 0:
		var buf: = rf.get_buffer(mini(left, 1 << 20))
		if buf.is_empty():
			break
		hctx.update(buf)
		left -= buf.size()
	rf.close()


func _get_to(url: String, part: String, size: int, sha: String, tls) -> String:
	var hctx: = HashingContext.new()
	hctx.start(HashingContext.HASH_SHA256)
	var have: = _fsize(part)
	if have > size:
		DirAccess.remove_absolute(part)
		have = 0
	_hash_file(part, hctx, have)
	_w_have = have
	_w_total = maxi(1, size)
	if have < size:
		var o: = _open(url, have, tls)
		if o[0] == null:
			return str(o[2])
		var hc: HTTPClient = o[0]
		var code: = int(o[1])
		var f: FileAccess
		if code == 206 and have > 0:
			f = FileAccess.open(part, FileAccess.READ_WRITE)
			if f != null:
				f.seek_end()
		elif code == 200:
			f = FileAccess.open(part, FileAccess.WRITE)
			hctx = HashingContext.new()
			hctx.start(HashingContext.HASH_SHA256)
			_w_have = 0
		else:
			return "net: HTTP %d" % code
		if f == null:
			return "disk: open"
		var last: = [Time.get_ticks_msec()]
		while true:
			var c = _chunk(hc, last)
			if c == null:
				f.close()
				return "cancel" if _w_cancel else "net: stalled"
			if (c as PackedByteArray).is_empty():
				break
			f.store_buffer(c)
			if f.get_error() != OK:
				f.close()
				return "disk: write"
			hctx.update(c)
			_w_have += (c as PackedByteArray).size()
		f.close()
		if _fsize(part) < size:
			return "net: closed at %d / %d" % [_fsize(part), size]
	if hctx.finish().hex_encode() != sha.to_lower():
		DirAccess.remove_absolute(part)
		return "sha: %s" % part.get_file()
	return ""


func _get_blocks(url: String, part: String, e: Dictionary, g: Dictionary, tls) -> String:
	var blocks: Array = blocks_of(e)
	var size: = int(e.size)
	var have: = _fsize(part)
	var k: = 0
	var raw: = 0
	var gz: = 0
	while k < blocks.size() and raw + int(blocks[k][0]) <= have:
		raw += int(blocks[k][0])
		gz += int(blocks[k][1])
		k += 1
	if raw != have:
		var cut: = FileAccess.open(part, FileAccess.READ_WRITE)
		if cut == null or cut.resize(raw) != OK:
			if cut != null:
				cut.close()
			DirAccess.remove_absolute(part)
			k = 0
			raw = 0
			gz = 0
		else:
			cut.close()
	var hctx: = HashingContext.new()
	hctx.start(HashingContext.HASH_SHA256)
	_hash_file(part, hctx, raw)
	_w_total = maxi(1, int(g.size))
	_w_have = gz
	if k < blocks.size():
		var o: = _open(url, gz, tls)
		if o[0] == null:
			return str(o[2])
		var hc: HTTPClient = o[0]
		var code: = int(o[1])
		if code == 200 and gz > 0:
			return "net: range ignored"
		if code != 206 and code != 200:
			return "net: HTTP %d" % code
		var f: = FileAccess.open(part, FileAccess.READ_WRITE if FileAccess.file_exists(part) else FileAccess.WRITE)
		if f == null:
			return "disk: open"
		f.seek_end()
		var buf: = PackedByteArray()
		var last: = [Time.get_ticks_msec()]
		while k < blocks.size():
			var need: = int(blocks[k][1])
			while buf.size() < need:
				var c = _chunk(hc, last)
				if c == null:
					f.close()
					return "cancel" if _w_cancel else "net: stalled"
				if (c as PackedByteArray).is_empty():
					f.close()
					return "net: closed at block %d / %d" % [k, blocks.size()]
				buf.append_array(c)
				_w_have = gz + mini(buf.size(), need)
			var member: = buf.slice(0, need)
			buf = buf.slice(need)
			var out: = member.decompress(int(blocks[k][0]), FileAccess.COMPRESSION_GZIP)
			if out.size() != int(blocks[k][0]):
				f.close()
				return "sha: block %d" % k
			f.store_buffer(out)
			if f.get_error() != OK:
				f.close()
				return "disk: write"
			f.flush()
			hctx.update(out)
			raw += out.size()
			gz += need
			k += 1
			_w_have = gz
		f.close()
	if raw != size or hctx.finish().hex_encode() != str(e.sha256).to_lower():
		DirAccess.remove_absolute(part)
		return "sha: %s (%d / %d bytes)" % [part.get_file(), raw, size]
	return ""
