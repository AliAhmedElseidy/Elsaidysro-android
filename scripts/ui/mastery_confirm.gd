extends "res://scripts/ui/beta_dialog.gd"




var mastery_id: = ""
var _sent_at: = -100000

func setup(arg) -> void :
	var d: Dictionary = arg if arg is Dictionary else {}
	mastery_id = str(d.get("masteryId", ""))
	title = "Mastery"
	body = "%s mastery to Lv %d?" % [str(d.get("name", mastery_id)), int(d.get("toLv", 0))]
	list_h = 0.0
	buttons = [["yes", "Yes", true], ["no", "No", true]]

func on_button(id: String) -> void :
	match id:
		"no":
			close()
		"yes":
			if mastery_id == "" or Time.get_ticks_msec() - _sent_at < 1200:
				return
			_sent_at = Time.get_ticks_msec()
			send("mastery.raise", {"masteryId": mastery_id})
			close()
