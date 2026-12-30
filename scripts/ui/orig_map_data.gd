extends RefCounted









const PATH: = "res://data/orig_map.json"
const SEC_X: = 135.0
const SEC_Z: = 92.0
const SEC_U: = 288.0
const ZOOM_T1: = 0.75
const ZOOM_T2: = 1.5
const NPC_ICON: = [["smith", "xy_weapon"], ["armor", "xy_armor"], ["potion", "xy_potion"], ["accessory", "xy_etc"], 
	["warehouse", "xy_warehouse"], ["stable", "xy_stable"], ["tp_gate", "gate"], ["", "xy_npc"]]

static var _d: = {}
static var _tex: = {}

static func data() -> Dictionary:
	if _d.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_d = j if j is Dictionary else {"markers": [], "labels": [], "towns": {}, "npcs": {}, "npcIcons": {}}
	return _d

static func ok() -> bool:
	return not (data().get("towns", {}) as Dictionary).is_empty()

static func sector(x: float, z: float) -> Vector2:
	return Vector2(x / SEC_U + SEC_X, z / SEC_U + SEC_Z)

static func tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	if path.contains("/hd/"):
		t = load("res://scripts/ui/hd_tex.gd").wrap(load(path), 0.5) if ResourceLoader.exists(path) else null
	elif ResourceLoader.exists(path):
		t = load(path)
	_tex[path] = t
	return t

static func drop_town_textures() -> void :
	for p in _tex.keys():
		if str(p).contains("/map/towns/"):
			_tex.erase(p)


static func town_at(x: float, z: float) -> String:
	var ts: Dictionary = data().get("towns", {})
	for id in ts:
		var t: Dictionary = ts[id]
		if x >= float(t.x0) and x <= float(t.x1) and z <= float(t.z0) and z >= float(t.z1):
			return str(id)
	return ""

static func town(id: String) -> Dictionary:
	return (data().get("towns", {}) as Dictionary).get(id, {})

static func npc_icon(key: String) -> String:
	var k: = key.to_lower()
	var icons: Dictionary = data().get("npcIcons", {})
	for row in NPC_ICON:
		if k.contains(str(row[0])):
			return str(icons.get(str(row[1]), ""))
	return ""


static func town_npcs(id: String, ents) -> Array:
	var t: = town(id)
	var out: Array = []
	if t.is_empty():
		return out
	if ents is Dictionary:
		for e in (ents as Dictionary).values():
			if e == null or str(e.get("kind")) != "npc":
				continue
			var x: = float(e.bx)
			var z: = float(e.bz)
			if x >= float(t.x0) and x <= float(t.x1) and z <= float(t.z0) and z >= float(t.z1):
				out.append({"x": x, "z": z, "icon": npc_icon(str(e.get("npc_id")) + " " + str(e.get("model_key")))})
	if out.is_empty():
		for n in data().get("npcs", {}).get(id, []):
			out.append({"x": float(n.x), "z": float(n.z), "icon": str(n.get("icon", ""))})
	return out
