extends "res://scripts/ui/beta_dialog.gd"



const REASON: = {"below_threshold": "You dealt less than 1 % of the boss's HP.", "left": "You left the room before the end.", 
	"dead": "You were not in the room at the end.", "time": "The boss was not defeated in time."}

func _n(v) -> String:
	return load("res://scripts/ui/item_db.gd").num(float(v) if v != null and (v is int or v is float or str(v).is_valid_float()) else 0.0)

func setup(arg) -> void :
	var d: Dictionary = arg if arg is Dictionary else {}
	title = "SOLO UNIQUE - Result"
	win_w = 520.0
	var td = d.get("topDealer")
	var tdn: = str(td.get("name", "")) if td is Dictionary else (str(td) if td != null else "")
	body = ("Top damage: %s" % tdn) if tdn != "" else "The boss was not defeated."
	cols = [["Rank", 0.12], ["Name", 0.38], ["Damage", 0.2], ["Share", 0.12], ["Gift Silk", 0.18]]
	rows = []
	var rs: Array = d.get("rows") if d.get("rows") is Array else []
	for i in rs.size():
		var r = rs[i]
		if not (r is Dictionary):
			continue
		var pct = r.get("pct", r.get("share", 0))
		rows.append([str(i), [str(int(r.get("rank", i + 1))), str(r.get("name", "?")), _n(r.get("damage", r.get("dmg", 0))), 
			"%.1f %%" % (float(pct) if pct != null else 0.0), _n(r.get("giftSilk", 0))], true, ""])
	list_h = ROW_H * clampf(rows.size(), 3.0, 8.0)
	var you: Dictionary = d.get("you") if d.get("you") is Dictionary else {}
	if bool(you.get("eligible", false)) and float(you.get("giftSilk", 0)) > 0.0:
		footer = "Your reward: %s Gift Silk" % _n(you.giftSilk)
	else:
		var why: = str(you.get("reason", ""))
		footer = "No reward. " + str(REASON.get(why, why)) if why != "" else "No reward."
	buttons = [["ok", "OK", true]]

func on_button(_id: String) -> void :
	close()
