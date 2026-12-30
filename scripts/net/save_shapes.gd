extends RefCounted






static func fix(t: String, d: Dictionary) -> void :
	match t:
		"hotbar.save":
			var pages = d.get("pages")
			var out: Array = []
			for i in 4:
				var pg = pages[i] if pages is Array and i < (pages as Array).size() else null
				var row: Array = []
				for j in 10:
					row.append(pg[j] if pg is Array and j < (pg as Array).size() else null)
				out.append(row)
			d["pages"] = out
			if not d.has("m"):
				d["m"] = null
			var ex = d.get("extra")
			d["extra"] = (ex as Array).slice(0, 10) if ex is Array else []
		"autopotion.save":
			var vg = d.get("vigor")
			if vg is Dictionary:
				for k in ["hpThresholdPct", "mpThresholdPct"]:
					var v = vg.get(k)
					vg[k] = 30 if v == null else clampi(int(round(str(v).to_float())), 10, 90)
