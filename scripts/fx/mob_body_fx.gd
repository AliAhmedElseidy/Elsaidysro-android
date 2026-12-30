extends RefCounted








const DATA: = "res://data/mob_body_fx.json"
const META: = &"mob_body_fx"
const LIFE_MS: = 86400000.0
static var _models = null
static var _size: = {}
static var started: = 0
static var scale_mul: = 1.0

static func rows_for(e) -> Array:
	if _models == null:
		var j = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_models = j.get("models", {}) if j is Dictionary else {}
		_size = j.get("sizeMul", {}) if j is Dictionary and j.get("sizeMul") is Dictionary else {}
	if (_models as Dictionary).is_empty():
		return []
	var key: = str(e.get("model_key"))
	var mm: Dictionary = e.modelmap().get(key, {}) if e.has_method("modelmap") else {}
	var r = _models.get(str(mm.get("file", key)))
	return r if r is Array else []

static func entity_spawned(e) -> void :
	if e == null or str(e.get("kind")) != "monster" or bool(e.get("dead")) or e.has_meta(META):
		return
	var rows: = rows_for(e)
	if rows.is_empty():
		return
	var key: = str(e.get("model_key"))
	var mul: = float(_size.get(str((e.modelmap().get(key, {}) as Dictionary).get("file", key)), 1.0)) * scale_mul
	var hs: Array = []
	for r in rows:
		if not (r is Dictionary) or r.get("path") == null:
			continue
		var at: Array = SkillFx.attach(e, r.get("bone"))
		var parent: Node3D = at[0]
		var o = r.get("offset")
		var off: = Vector3(float(o[0]), float(o[1]), float(o[2])) if o is Array and o.size() >= 3 else Vector3.ZERO
		off.y += float(at[2])

		var s: = parent.global_transform.basis.y.length()
		var h: = FxPlayer.play(str(r.path), parent, {"offset": off, "loop": true, "duration_ms": LIFE_MS, "frame": at[1], 
			"scale_u": (s if absf(s - 1.0) > 0.001 else SkillFx.model_scale(e)) / FxPlayer.ROOT_SCALE * mul})
		if h != null:
			hs.append(h)
	e.set_meta(META, hs)
	started += 1

static func dead_changed(e, dead: bool) -> void :
	if e == null:
		return
	if not dead:
		entity_spawned(e)
		return
	if not e.has_meta(META):
		return
	for h in e.get_meta(META):
		if h != null:
			h.stop()
	e.remove_meta(META)
