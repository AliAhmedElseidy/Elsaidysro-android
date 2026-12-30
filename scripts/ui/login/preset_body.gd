extends RefCounted
















const DATA_PATH: = "res://data/char_presets.json"
const MatFix: = preload("res://scripts/matfix.gd")

const BASES: = {"chinese|male": "chinaman_warrior", "chinese|female": "chinawoman_warrior", 
	"european|male": "europeman_warrior", "european|female": "europewoman_knight"}

static var _data: = {}
static var _by_key: = {}
static var _scenes: = {}

static func data() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_data = d if d is Dictionary else {"presets": []}
		for p in _data.get("presets", []):
			_by_key[str(p.key)] = p
	return _data

static func presets(race: String, gender: String) -> Array:
	var out: Array = []
	for p in data().get("presets", []):
		if str(p.race) == race and str(p.gender) == gender:
			out.append(p)
	out.sort_custom( func(a, b): return int(a.index) < int(b.index))
	return out

static func get_preset(key: String) -> Dictionary:
	data()
	return _by_key.get(key, {})

static func race_of(style: String) -> String:
	var p: = get_preset(style)
	if not p.is_empty():
		return str(p.race)
	return "european" if style.begins_with("europe") else "chinese"

static func gender_of(style: String) -> String:
	return "female" if style.contains("woman") else "male"


static func label(style: String) -> String:
	var p: = get_preset(style)
	return str(p.kind) if not p.is_empty() else style

static func icon_path(style: String) -> String:
	var p: = get_preset(style)
	return "res://assets/icons/%s.png" % str(p.icon) if not p.is_empty() else ""

static func own_base(style: String) -> String:
	return "res://assets/characters/%s/base.glb" % style

static func preset_glb(style: String) -> String:
	return "res://assets/characters/presets/%s.glb" % style

static func needs_swap(style: String) -> bool:
	return not ResourceLoader.exists(own_base(style)) and ResourceLoader.exists(preset_glb(style))

static func base_style(style: String) -> String:
	if not needs_swap(style):
		return style
	return str(BASES.get(race_of(style) + "|" + gender_of(style), "chinaman_warrior"))

static func steps(which: String) -> Array:
	var a = data().get("heights" if which == "height" else "bodies", [])
	return a if a is Array and a.size() == 5 else [0.92, 0.96, 1.0, 1.04, 1.08]


static func scale_of(c: Dictionary) -> Vector3:
	return scale_steps(int(c.get("height", 2)) if c.get("height") != null else 2, int(c.get("body", 2)) if c.get("body") != null else 2)

static func scale_steps(h: int, b: int) -> Vector3:
	var hs: float = float(steps("height")[clampi(h, 0, 4)])
	var bs: float = float(steps("body")[clampi(b, 0, 4)])
	return Vector3(bs * hs, hs, bs * hs)


static func setup(c: Node3D, style: String, equip: Dictionary = {}, plus = null) -> void :
	if not needs_swap(style):
		c.setup(style, equip, plus)
		return
	c.setup(base_style(style), {}, null)
	swap_body(c, style)
	c.apply_equip(equip, plus)



static func clear_cache() -> void :
	_scenes.clear()

static func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[path]


static func swap_body(c: Node3D, style: String) -> bool:
	var ps: = _scene(preset_glb(style))
	var sk: Skeleton3D = c.get("skel")
	if ps == null or sk == null:
		return false
	var inst: Node = ps.instantiate()
	MatFix.apply(inst, 1.0)
	var src_skel: Skeleton3D = inst.find_child("Skeleton3D", true, false)
	var meshes: = inst.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		inst.free()
		return false
	for ch in sk.get_children():
		if ch is MeshInstance3D and c._is_base_part(ch):
			sk.remove_child(ch)
			ch.queue_free()
	for mi in meshes:
		var m: = mi as MeshInstance3D
		var skn: Skin = m.skin.duplicate() if m.skin else null
		if skn != null and src_skel != null:
			for b in skn.get_bind_count():
				if skn.get_bind_name(b) == &"":
					skn.set_bind_name(b, src_skel.get_bone_name(skn.get_bind_bone(b)))
				skn.set_bind_bone(b, -1)
		m.get_parent().remove_child(m)
		m.owner = null
		sk.add_child(m)
		m.skin = skn
		m.skeleton = NodePath("..")
	inst.free()
	c.style = style
	c.set("_base_skin", null)
	c._refresh_hides()
	return true
