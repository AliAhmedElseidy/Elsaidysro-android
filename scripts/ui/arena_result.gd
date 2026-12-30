extends "res://scripts/ui/beta_dialog.gd"



func setup(arg) -> void :
	var d: Dictionary = arg if arg is Dictionary else {}
	title = "Arena 1v1 - Result"
	win_w = 360.0
	var r: = str(d.get("result", d.get("outcome", d.get("you", "")))).to_lower()
	if d.get("won") != null:
		r = "win" if bool(d.won) else "lose"
	var head: = "Victory!" if r in ["win", "won", "victory"] else ("Draw" if r == "draw" else ("Match cancelled" if r in ["cancelled", "canceled"] else "Defeat"))
	var opp = d.get("opponent", d.get("enemy"))
	var on: = str(opp.get("name", "")) if opp is Dictionary else (str(opp) if opp != null else str(d.get("opponentName", "")))
	if opp is Dictionary and opp.get("level") != null and on != "":
		on += " (Lv %d)" % int(opp.level)
	body = head + ((" - vs " + on) if on != "" else "")
	if str(d.get("reason", "")) != "":
		body += """
""" + str(d.reason).replace("_", " ").capitalize()
	var lines: Array = []
	for kk in [["delta", "Points"], ["pointsDelta", "Points"], ["points", "Total points"], ["ratingDelta", "Rating"], ["rating", "Rating now"], ["rank", "Rank"], 
			["coins", "Arena coins"], ["reward", "Reward"]]:
		if d.get(kk[0]) != null:
			var v = d.get(kk[0])
			var vs: = str(v)
			if (v is int or v is float) and (kk[0].ends_with("Delta") or kk[0] == "delta") and float(v) > 0.0:
				vs = "+" + vs
			lines.append("%s: %s" % [kk[1], vs])
	footer = "   ".join(lines)
	buttons = [["ok", "OK", true]]

func on_button(_id: String) -> void :
	close()
