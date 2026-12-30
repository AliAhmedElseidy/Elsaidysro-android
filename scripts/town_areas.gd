extends RefCounted




const DATA: = "res://data/town_areas.json"
static var _zones: = {}
static var _loaded: = false

static func _load() -> void :
	_loaded = true
	var j = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	if j is Dictionary and j.get("zones") is Dictionary:
		_zones = j.zones

static func in_town(zone_id: String, x: float, z: float) -> bool:
	if not _loaded:
		_load()
	var zd = _zones.get(zone_id)
	if not (zd is Dictionary):
		return false
	for r in zd.get("rects", []):
		if x >= float(r[0]) and x < float(r[2]) and z >= float(r[1]) and z < float(r[3]):
			return true
	return false

static func town_of(zone_id: String) -> String:
	if not _loaded:
		_load()
	var zd = _zones.get(zone_id)
	return str(zd.get("town", "")) if zd is Dictionary else ""
