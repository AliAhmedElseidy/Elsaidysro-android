extends RefCounted












const Db: = preload("res://scripts/ui/item_db.gd")

const SLOT: = "avatarDevil"
const EQUIP_INDEX: = 15
const EXTENSION: = "devil_spirit_extension"
const COLORS: = ["red", "yellow", "blue"]
const ERR_TEXT: = {
	"err.devil.gender": "This Devil's Spirit is for the other gender.", 
	"err.devil.not_awakened": "Awaken the Devil's Spirit first.", 
	"err.devil.already_awake": "This Devil's Spirit is already awakened.", 
	"err.devil.not_worn": "You are not wearing a Devil's Spirit.", 
	"err.devil.not_tradable": "A Devil's Spirit cannot be traded.", 
}
const AWAKEN_Q: = "Do you want to awaken the Devil's spirit?"

static var _done: = false

static func is_devil(item_id: String) -> bool:
	item_id = item_id.trim_prefix("gift_")
	return item_id.begins_with("devil_spirit_") and item_id != EXTENSION

static func is_extension(item_id: String) -> bool:
	return item_id == EXTENSION

static func gender_of(item_id: String) -> String:
	item_id = item_id.trim_prefix("gift_")
	if item_id.begins_with("devil_spirit_m_"):
		return "male"
	if item_id.begins_with("devil_spirit_w_"):
		return "female"
	return ""

static func rolls(stack) -> Dictionary:
	if stack is Dictionary and stack.get("rolls") is Dictionary:
		return stack.rolls
	return {}

static func awakened_until(stack) -> float:
	var r: = rolls(stack)
	return float(r.awakenedUntil) if r.get("awakenedUntil") != null else 0.0

static func is_awakened(stack, now_ms: = -1.0) -> bool:
	if p_permanent:
		return true
	var u: = awakened_until(stack)
	if now_ms < 0.0:
		now_ms = Time.get_unix_time_from_system() * 1000.0
	return u > now_ms

static func stage(stack) -> int:
	var r: = rolls(stack)
	return int(r.devilStage) if r.get("devilStage") != null else 0


static func date_text(ms: float) -> String:
	var bias: = int(Time.get_time_zone_from_system().get("bias", 0))
	var dt: = Time.get_datetime_dict_from_unix_time(int(ms / 1000.0) + bias * 60)
	return "%04d-%02d-%02d %02d:%02d" % [dt.year, dt.month, dt.day, dt.hour, dt.minute]


static func card_lines(stack) -> Array:
	var out: Array = []
	if p_permanent:
		return out
	var u: = awakened_until(stack)
	if u > 0.0 and is_awakened(stack):
		out.append([p183_remaining(u), "ok"])
	elif u > 0.0:
		out.append(["Awaken period is over.", "dim"])
	else:
		out.append(["Not awakened", "dim"])
	return out

static func _icon_ok(key: String) -> bool:
	if key == "":
		return false
	var p: = "res://assets/icons/%s.png" % key
	return load("res://scripts/ui/hd_ui.gd").icon_exists(key) or FileAccess.file_exists(p)

static func _icon_for(item_id: String, mall_icon: String) -> String:
	if _icon_ok(mall_icon):
		return mall_icon
	var g: = "w" if gender_of(item_id) == "female" else "m"
	for k in ["sro_mall_avatar_%s_nasrun" % g, "sro_event_avatar_%s_nasrun" % g, "sro_mall_nasrun_extension"]:
		if _icon_ok(k):
			return k
	return mall_icon

static func _synth(item_id: String) -> Dictionary:
	if is_extension(item_id):
		return {"name": "Devil's Spirit Awaken Extension" if p_permanent else "Devil's Spirit Awaken Extension (28 days)", "type": "devilExtension", "stackMax": 10, "reqLevel": 1, 
			"sellPrice": 0, "icon": _icon_for(item_id, "sro_mall_nasrun_extension"), 
			"desc": "Extends the awaken period of the worn Devil's Spirit." if p_permanent else "Extends the awaken period of the worn Devil's Spirit by 28 days."}
	var parts: = item_id.trim_prefix("devil_spirit_").split("_")
	var g: = "Female" if parts.size() > 0 and parts[0] == "w" else "Male"
	var col: = parts[1] if parts.size() > 1 else ""
	var nm: = "Devil's Spirit (%s)" % g
	var mall: = "sro_mall_avatar_%s_nasrun" % ("w" if g == "Female" else "m")
	if col == "premium":
		nm += " - Premium, 28 days"
	elif col in COLORS:
		nm += " - %s, %s days" % [col.capitalize(), (parts[2].trim_suffix("d") if parts.size() > 2 else "")]
		if col != "red":
			mall += "_" + col
	if p_permanent:
		nm = "Devil's Spirit"
	return {"name": nm, "type": "avatar", "slot": SLOT, "gender": g.to_lower(), "stackMax": 1, "reqLevel": 1, "sellPrice": 0, 
		"icon": _icon_for(item_id, mall)}

static func all_ids() -> Array:
	var out: Array = [EXTENSION]
	for g in ["m", "w"]:
		for c in COLORS:
			for d in ["7d", "28d"]:
				out.append("devil_spirit_%s_%s_%s" % [g, c, d])
		out.append("devil_spirit_%s_premium" % g)
	return out


static func ensure_defs(mall_defs = null) -> void :
	if _done and not (mall_defs is Dictionary):
		return
	_done = true
	Db._load()
	for id in all_ids():
		var d: Dictionary = {}
		if mall_defs is Dictionary and mall_defs.get(id) is Dictionary:
			var m: Dictionary = mall_defs[id]
			d = _synth(id)
			if m.get("name") != null:
				d.name = Db.p_no_time(str(m.name)) if p_permanent else str(m.name)
			if m.get("desc") != null and not p_permanent:
				d.desc = str(m.desc)
			if m.get("stackMax") != null:
				d.stackMax = int(m.stackMax)
			d.icon = _icon_for(id, str(m.get("icon", "")) if m.get("icon") != null else "")
		elif not (Db._items.get(id) is Dictionary):
			d = _synth(id)
		if not d.is_empty():
			Db._items[id] = d



static func p183_remaining(until_ms: float) -> String:
	var left: = maxi(0, int((until_ms - Time.get_unix_time_from_system() * 1000.0) / 60000.0))
	return "Remaining time : %dDay %dHours %dMinutes" % [left / 1440, (left % 1440) / 60, left % 60]


static var p_permanent: = true
