extends RefCounted








const HdTex: = preload("res://scripts/ui/hd_tex.gd")

static var _icons: = {}
static var _skin: = {}
static var _loaded: = false
static var _cache: = {}
static var _files: = {}

static func _ensure() -> void :
	if _loaded:
		return
	_loaded = true
	for pair in [["res://data/hd_icons.json", "icons"], ["res://data/hd_ui.json", "keys"]]:
		if FileAccess.file_exists(pair[0]):
			var v = JSON.parse_string(FileAccess.get_file_as_string(pair[0]))
			if v is Dictionary and v.get(pair[1]) is Dictionary:
				if pair[1] == "icons":
					_icons = v[pair[1]]
				else:
					_skin = v[pair[1]]
					if v.get("files") is Dictionary:
						_files = v.files

static func icon_path(name: String) -> String:
	return "res://assets/icons/%s.png" % name

static func icon_exists(name: String) -> bool:
	_ensure()
	return name != "" and (_icons.has(name) or ResourceLoader.exists(icon_path(name)))

static func icon(name: String) -> Texture2D:
	if name == "":
		return null
	if name == P_ADV_SEAL_ICON:
		return p_adv_seal_anim()
	if P_ADV_SEAL2.has(name):
		return p_adv_seal_anim2(name)
	var ck: = "i|" + name
	if _cache.has(ck):
		return _cache[ck]
	_ensure()
	var t: Texture2D = null
	var hp = _icons.get(name)
	if hp != null and ResourceLoader.exists(str(hp)):
		t = HdTex.wrap(load(str(hp)), 0.25 if str(hp).contains("@4x") else 0.5)
	elif ResourceLoader.exists(icon_path(name)):
		t = load(icon_path(name))
	_cache[ck] = t
	return t


static func skin(key: String) -> Texture2D:
	var ck: = "s|" + key
	if _cache.has(ck):
		return _cache[ck]
	_ensure()
	var t: Texture2D = null
	var e = _skin.get(key)
	if e is Dictionary and ResourceLoader.exists(str(e.get("path", ""))):
		t = HdTex.wrap(load(str(e.path)), float(e.get("scale", 1.0)))
	_cache[ck] = t
	return t


static func file(path: String) -> Texture2D:
	var ck: = "f|" + path
	if _cache.has(ck):
		return _cache[ck]
	_ensure()
	var t: Texture2D = null
	var e = _files.get(path)
	if e is Dictionary and ResourceLoader.exists(str(e.get("path", ""))):
		t = HdTex.wrap(load(str(e.path)), float(e.get("scale", 1.0)))
	_cache[ck] = t
	return t



static func panel_bg(ci: CanvasItem, r: Rect2, k: float) -> bool:
	return load("res://scripts/ui/orig_skin.gd").frame9(ci, r, "frame/mframe_wnd_", 0.6 * k, "common/com_bg_tile_a")

static func skin_mapped(key: String) -> bool:
	_ensure()
	return _skin.has(key)





const P_ADV_SEAL_ICON: = "sro_item_archemy_upper_reinforce_weapon2_seal"
const P_ADV_SEAL_DIR: = "res://assets/icons/adv_seal_anim/adv_seal_f%02d.png"
static var _p_adv_anim: Texture2D = null

static func p_adv_seal_anim() -> Texture2D:
	if _p_adv_anim != null:
		return _p_adv_anim
	var at: = AnimatedTexture.new()
	at.frames = 32
	for f in 32:
		var p: = P_ADV_SEAL_DIR % f
		var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
		if t == null:
			return load("res://scripts/ui/hd_tex.gd").wrap(load("res://assets/ui/hd/hd/icons4x/%s@4x.png" % P_ADV_SEAL_ICON), 0.25)
		at.set_frame_texture(f, HdTex.wrap(t, 0.25))
		at.set_frame_duration(f, 0.04)
	_p_adv_anim = at
	return at


const P_ADV_SEAL2: = {"sro_item_archemy_upper_reinforce_armor2_seal": "res://assets/icons/adv_seal_anim_armor/adv_seal_armor_f%02d.png", 
	"sro_item_archemy_upper_reinforce_accessary2_seal": "res://assets/icons/adv_seal_anim_accessory/adv_seal_accessory_f%02d.png", 
	"sro_item_archemy_upper_reinforce_shield2_seal": "res://assets/icons/adv_seal_anim_shield/adv_seal_shield_f%02d.png"}
static var _p_adv_anim2: = {}

static func p_adv_seal_anim2(name: String) -> Texture2D:
	if _p_adv_anim2.has(name):
		return _p_adv_anim2[name]
	var at: = AnimatedTexture.new()
	at.frames = 32
	for f in 32:
		var p: String = str(P_ADV_SEAL2[name]) % f
		var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
		if t == null:
			return load("res://scripts/ui/hd_tex.gd").wrap(load("res://assets/ui/hd/hd/icons4x/%s@4x.png" % name), 0.25)
		at.set_frame_texture(f, HdTex.wrap(t, 0.25))
		at.set_frame_duration(f, 0.04)
	_p_adv_anim2[name] = at
	return at
