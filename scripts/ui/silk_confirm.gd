extends "res://scripts/ui/beta_dialog.gd"




var bag_slot: = -1
var _sent_at: = 0.0

func setup(arg) -> void :
	var d: Dictionary = arg if arg is Dictionary else {}
	bag_slot = int(d.get("bagSlot", -1))
	title = "Silk Scroll"
	body = "Add %s silk to your account?" % load("res://scripts/ui/item_db.gd").num(float(d.get("silk", 0)))
	list_h = 0.0
	buttons = [["ok", "OK", true], ["cancel", "Cancel", true]]

func on_button(id: String) -> void :
	match id:
		"cancel":
			close()
		"ok":
			if Time.get_ticks_msec() - _sent_at < 2000:
				return
			_sent_at = Time.get_ticks_msec()
			send("silk.redeem", {"bagSlot": bag_slot})
			close()
