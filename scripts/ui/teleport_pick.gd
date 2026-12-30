extends "res://scripts/ui/party_kit.gd"

































const Presets: = preload("res://scripts/ui/teleport_presets.gd")
const TBT: = 30.0
const BTN_H: = 36.0
const ROW_H: = 46.0
const GAP: = 6.0
const TOP: = 54.0

var death = null
var ret = null
var view: = "main"


const ARENAS: = [["S", "Arena S · Path Of Thunder Bird (8 v 8)"], ["M", "Arena M · Path Of Dragon (16 v 16)"], 
	["L", "Arena L · Path Of Phoenix (32 v 32)"]]

static func is_gm() -> bool:
	var n = Engine.get_main_loop().root.get_node_or_null("/root/Net") if Engine.get_main_loop() is SceneTree else null
	return n != null and bool(n.get_meta("is_gm", false))

static func arena_camp(k: String) -> Dictionary:
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/zones.json"))
	var a = j.zones.get("ctf_arena", {}).get("arenas", {}).get(k) if j is Dictionary else null
	return a.camps[0] if a is Dictionary and a.get("camps") is Array and not a.camps.is_empty() else {}
static var _zone_names: = {}

func _ready() -> void :
	super._ready()
	modal = false
	make_list()
	list.visible = false


func open(_arg = null) -> void :
	if visible:
		return
	view = "main"
	scroll = 0.0
	visible = true
	_relayout()
	_want_tick(true, TBT)

func close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	_want_tick(false)
	closed.emit()

func covers(pos: Vector2) -> bool:
	return visible and _win.has_point(pos)

func hides_hud() -> Array:
	return ["chat"]

func on_frame(t: String, d) -> void :
	if t == "taction.marks" and d is Dictionary:
		death = d.get("death") if d.get("death") is Dictionary else null
		ret = d.get("ret") if d.get("ret") is Dictionary else null
		if visible:
			redraw()

func _on_tick() -> void :
	redraw()


static func zone_name(zid: String) -> String:
	if _zone_names.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/zones.json"))
		if j is Dictionary and j.get("zones") is Dictionary:
			for z in j.zones:
				_zone_names[z] = str(j.zones[z].get("name", ""))
	return str(_zone_names.get(zid, ""))


static func fmt_ago(ms: float) -> String:
	if ms <= 0.0:
		return "Expired"
	var t: = int(floor(ms / 60000.0))
	var d: = t / 1440
	var h: = (t % 1440) / 60
	if d > 0:
		return "%dd %dh" % [d, h]
	if h > 0:
		return "%dh %dm" % [h, t % 60]
	return "%dm" % maxi(t, 1)


func where_text(mark) -> String:
	if not (mark is Dictionary):
		return ""
	var zn: = zone_name(str(mark.get("zone", "")))
	if zn == "":
		return ""
	var age: = maxf(0.0, now_ms() - float(mark.get("at", 0.0)))
	return "%s · %s ago" % [zn, fmt_ago(maxf(age, 1.0))]


func members() -> Array:
	var out: Array = []
	var m = main_node()
	var list_src: Array = root.party_members if root != null and root.get("party_members") is Array else []
	for pm in list_src:
		if not (pm is Dictionary):
			continue
		if m != null and m.get("self_id") != null and int(pm.get("entityId", -2)) == int(m.self_id):
			continue
		var zone: = str(pm.get("zoneId", ""))
		var x = pm.get("x")
		var z = pm.get("z")
		var eid: = int(pm.get("entityId", -1))
		if m != null and m.get("ents") is Dictionary and m.ents.has(eid) and m.get("zone_id") != null:
			var e = m.ents[eid]
			zone = str(m.zone_id)
			x = e.bx
			z = e.bz
		var pr: Array = Presets.nearest(zone, float(x), float(z)) if x != null and z != null and zone != "" else []
		out.append({"name": str(pm.get("name", "?")), "level": pm.get("level"), "zone": zone, "preset": pr, 
			"dead": bool(pm.get("dead", false)), "charId": str(pm.get("charId", "")), 
			"ch": load("res://scripts/ui/party_window.gd").p211_other_channel(pm), 
			"chan": int(pm.get("channel", pm.get("ch", Net.channel))) if (pm.get("channel", pm.get("ch")) is int or pm.get("channel", pm.get("ch")) is float) else int(Net.channel), 
			"offline": pm.get("online") != null and not bool(pm.get("online"))})
	return out

func in_party() -> bool:
	return root != null and root.get("party_id") != null and str(root.get("party_id")) != ""


func _size() -> Vector2:
	var h: = TOP + 22.0 + BTN_H + (4.0 if is_gm() else 3.0) * (ROW_H + GAP) + GAP + BTN_H + 12.0
	return Vector2(minf(340.0, _css.x - 8.0), minf(h, _css.y - 8.0))

func _layout() -> void :
	var y0: = TOP + 22.0
	list_rect = Rect2(12.0, y0, W - 24.0, maxf(40.0, H - 12.0 - BTN_H - GAP - y0))
	if list != null:
		list.visible = view == "members"


func _two_line(r: Rect2, id: String, label: String, sub: String, disabled: bool) -> void :
	var down: = _down == id and not disabled
	var fill: = Color(0.24, 0.245, 0.26) if down else Color(0.14, 0.145, 0.16, 0.96)
	var border: = Color(1, 1, 1, 0.5)
	var tc: = UiTheme.TEXT
	var sc: = UiTheme.TEXT_DIM
	if disabled:
		fill.a *= 0.45
		border.a *= 0.4
		tc.a *= 0.42
		sc.a *= 0.6
	box(r, 4.0, fill, border)
	txt(Vector2(r.position.x + 4.0, r.position.y + 19.0), fit(label, 13.0, 700, r.size.x - 8.0), 13.0, tc, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)
	txt(Vector2(r.position.x + 4.0, r.position.y + 36.0), fit(sub, 11.0, 400, r.size.x - 8.0), 11.0, sc, 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)
	hit_add(r, ("x:" + id) if disabled else id)

func _draw_window() -> void :
	chrome("Teleport")
	var x: = 12.0
	var w: = W - 24.0
	if view == "members":
		txt(Vector2(x, TOP + 14.0), "Move to party member", 12.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, w)
		button(Rect2(x, H - 12.0 - BTN_H, w, BTN_H), "back", "Back", "", false, 13.0)
		return
	if view == "arenas":
		txt(Vector2(x, TOP + 14.0), "Capture the Flag arenas (GM)", 12.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, w)
		var ya: = TOP + 22.0
		for ar in ARENAS:
			_two_line(Rect2(x, ya, w, ROW_H), "arena:" + str(ar[0]), str(ar[1]), "Camp A · /gm zone ctf_arena", false)
			ya += ROW_H + GAP
		button(Rect2(x, H - 12.0 - BTN_H, w, BTN_H), "back", "Back", "", false, 13.0)
		return
	txt(Vector2(x, TOP + 14.0), "Where do you want to go?", 12.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, w)
	var y: = TOP + 22.0
	button(Rect2(x, y, w, BTN_H), "from_map", "Choose on the map", "", false, 13.0)
	y += BTN_H + GAP
	var dw: = where_text(death)
	_two_line(Rect2(x, y, w, ROW_H), "last_death", "Where you died", dw if dw != "" else "No death point recorded yet.", dw == "")
	y += ROW_H + GAP
	var rw: = where_text(ret)
	_two_line(Rect2(x, y, w, ROW_H), "last_return", "Where you returned from", rw if rw != "" else "No return point recorded yet.", rw == "")
	y += ROW_H + GAP
	var n: = members().size() if in_party() else 0
	var ps: = ("%d member%s" % [n, "" if n == 1 else "s"]) if n > 0 else "You are not in a party."
	_two_line(Rect2(x, y, w, ROW_H), "party", "Move to party member", ps, n == 0)
	y += ROW_H + GAP
	if is_gm():
		_two_line(Rect2(x, y, w, ROW_H), "arenas", "Arena (GM)", "Capture the Flag S / M / L", false)
		y += ROW_H + GAP
	button(Rect2(x, y, w, BTN_H), "close_btn", "Close", "", false, 13.0)

func _draw_list() -> void :
	if view != "members":
		return
	var ms: = members()
	var y: = list_rect.position.y
	var w: = list_rect.size.x
	for i in ms.size():
		var mm: Dictionary = ms[i]
		var pr: Array = mm.preset
		var lv: = (" · Lv %d" % int(mm.level)) if mm.level != null else ""
		var zn: = zone_name(str(mm.zone))

		var sub: = "%s · CH %d" % [zn if zn != "" else (str(mm.zone) if str(mm.zone) != "" else "Unknown place"), int(mm.get("chan", Net.channel))]
		var p211_off: = bool(mm.get("offline", false)) or (str(mm.get("charId", "")) == "" and pr.is_empty())
		if bool(mm.get("offline", false)):
			sub = "Offline"
		_two_line(Rect2(list_rect.position.x, y, w, ROW_H), "member:%d" % i, str(mm.name) + lv, sub, p211_off)
		y += ROW_H + GAP
	if ms.is_empty():
		txt(Vector2(list_rect.position.x, y + 18.0), "You are not in a party.", 12.0, UiTheme.TEXT_OFF, 400, HORIZONTAL_ALIGNMENT_CENTER, w)
	content_h = maxf(0.0, y - list_rect.position.y - GAP)


func _go(preset_id: String) -> void :
	_send("taction.teleport", {"presetId": preset_id})
	close()

func _on_tap(id: String) -> void :
	match id:
		"close", "close_btn":
			close()
		"from_map":
			if root != null and root.has_method("open_window"):
				root.open_window("world_map", {"teleport_pick": true})
		"last_death", "last_return":
			_go(id)
		"arenas":
			view = "arenas"
			redraw()
		"party":
			view = "members"
			scroll = 0.0
			_layout()
			redraw()
		"back":
			view = "main"
			_layout()
			redraw()
		_:
			if id.begins_with("arena:"):
				var c: = arena_camp(id.substr(6))
				if not c.is_empty():
					_send("chat.send", {"ch": "local", "text": "/gm zone ctf_arena %.1f %.1f" % [float(c.x), float(c.z)]})
					close()
			elif id.begins_with("member:"):
				var ms: = members()
				var i: = int(id.substr(7))
				if i >= 0 and i < ms.size():
					p211_go_member(ms[i])

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		if view == "members" or view == "arenas":
			view = "main"
			_layout()
			redraw()
		else:
			close()
		get_viewport().set_input_as_handled()






func p211_go_member(mm: Dictionary) -> void :
	var cid: = str(mm.get("charId", ""))
	var pr: Array = mm.get("preset", []) if mm.get("preset") is Array else []
	if cid == "" and pr.is_empty():
		return
	var msg: = {"memberCharId": cid}
	if not pr.is_empty():
		msg["presetId"] = str(pr[0])
	var ch: = int(mm.get("ch", -1))
	if ch >= 0 and root != null and root.has_method("_switch_channel"):
		if root.has_method("p401_dead_block") and root.p401_dead_block():
			return
		Engine.set_meta(&"p211_tp_member", {"msg": msg, "at": Time.get_ticks_msec()})
		close()
		root._switch_channel(ch)
		return
	_send("taction.teleport", msg)
	close()
