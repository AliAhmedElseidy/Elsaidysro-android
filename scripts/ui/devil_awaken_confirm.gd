extends "res://scripts/ui/beta_dialog.gd"





const Devil: = preload("res://scripts/ui/devil_spirit.gd")

var bag_slot: = -1
var uid: = ""

func setup(arg) -> void :
	var d: Dictionary = arg if arg is Dictionary else {}
	bag_slot = int(d.get("bagSlot", -1))
	uid = str(d.get("uid", ""))
	title = "Devil's Spirit"
	body = Devil.AWAKEN_Q
	list_h = 0.0
	buttons = [["yes", "Yes", true], ["no", "No", true]]

func on_button(id: String) -> void :
	if id == "yes":
		var inv = root.get("inventory") if root != null else null
		if inv != null and inv.has_method("p_pc_awaken_yes"):
			inv.p_pc_awaken_yes(bag_slot, uid)
	close()
