extends RefCounted





const FILE: = "res://assets/map/ui/landmarks_x4.png"
const REG: = {
	"xy_flyship": [8, 8, 256, 256, 64, 64], 
	"map_icon_tel04": [272, 8, 160, 192, 40, 48], 
	"map_icon_tel01": [280, 272, 160, 112, 40, 28], 
	"map_icon_tel02": [440, 8, 144, 144, 36, 36], 
	"map_icon_tel03": [592, 8, 144, 144, 36, 36], 
	"xy_ferry": [744, 8, 128, 128, 32, 32], 
	"xy_dungeon": [880, 8, 128, 128, 32, 32], 
	"tahomet_gate": [8, 272, 128, 128, 32, 32], 
	"xy_gate": [144, 272, 128, 128, 32, 32], 
	"map_world_iconwf": [448, 272, 96, 96, 24, 24], 
}
static var tex: Texture2D = null

static func load_tex() -> void :
	if tex != null:
		return



	if ResourceLoader.exists(FILE):
		tex = ResourceLoader.load(FILE, "Texture2D", ResourceLoader.CACHE_MODE_REUSE) as Texture2D
	if tex == null:
		push_warning("map_atlas: %s did not load" % FILE)

static func drop() -> void :
	tex = null


static func key_of(icon: String) -> String:
	return icon.get_file().get_basename().trim_suffix("@2x")


static func region(icon: String) -> Array:
	var r = REG.get(key_of(icon))
	if tex == null or r == null:
		return []
	return [Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])), Vector2(float(r[4]), float(r[5]))]
