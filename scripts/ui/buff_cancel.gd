extends "res://scripts/ui/beta_dialog.gd"






var gid: = ""

func setup(arg) -> void :
	var d: Dictionary = arg if arg is Dictionary else {}
	gid = str(d.get("gid", ""))
	title = str(d.get("name", "")) if str(d.get("name", "")) != "" else "Cancel Effect"
	var lines: Array = d.get("lines", []) if d.get("lines") is Array else []
	body = ("\n".join(lines) + "\n\n" if not lines.is_empty() else "") + "Cancel this effect? The remaining time is lost."
	list_h = 0.0
	buttons = [["yes", "Yes", true], ["no", "No", true]]

func on_button(id: String) -> void :
	if id == "yes" and gid != "":
		send("buff.cancel", {"groupId": gid})
	close()
