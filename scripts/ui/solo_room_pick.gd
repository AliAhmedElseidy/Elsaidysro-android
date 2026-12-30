extends "res://scripts/ui/beta_dialog.gd"


const NAME: = {"str": "STR Room", "int": "INT Room"}

func setup(arg) -> void :
	var d: Dictionary = arg if arg is Dictionary else {}
	var opts: Array = d.get("options") if d.get("options") is Array else ["str", "int"]
	title = "SOLO UNIQUE"
	body = "Your STR and INT are equal. Choose the room you want to enter."
	list_h = 0.0
	buttons = []
	for o in opts:
		var id: = str(o).to_lower()
		buttons.append([id, NAME.get(id, id.to_upper()), true])
	buttons.append(["cancel", "Cancel", true])

func on_button(id: String) -> void :
	if id != "cancel":
		var su = load("res://scripts/events/solo_unique.gd").instance
		if su != null:
			su.register(id)
	close()
