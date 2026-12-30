extends RefCounted






static var _by_gid: = {}
static var _by_n: = {}

static func _load() -> void :
	if not _by_gid.is_empty():
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_shared.json")) if FileAccess.file_exists("res://data/skill_shared.json") else null
	var m = j.get("shared", {}) if j is Dictionary else {}
	for g in m:
		var n: = int(m[g])
		_by_gid[str(g)] = n
		if not _by_n.has(n):
			_by_n[n] = []
		(_by_n[n] as Array).append(str(g))
	if _by_gid.is_empty():
		_by_gid["-"] = 0


static func lines(key: String) -> Array:
	_load()
	if key.begins_with("ovl:"):
		return (_by_n.get(int(key.substr(4)), []) as Array).duplicate()
	var out: = [key]
	var n: = int(_by_gid.get(key, 0))
	if n > 0:
		for g in _by_n.get(n, []):
			if g != key:
				out.append(g)
	return out


const P68_CHAIN_TEST: = 1
