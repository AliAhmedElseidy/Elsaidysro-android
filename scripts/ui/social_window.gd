extends "res://scripts/ui/beta_dialog.gd"























const ONLINE_COL: = Color(0.56, 0.86, 0.56)
const NAME_MAX: = 16

static var friends: Array = []
static var blocked: Array = []
static var _blocked_lc: = {}
static var friends_loaded: = false
static var blocked_loaded: = false

var tab: = "friends"
var _pending: = ""
var _tab_r: = {}

func _ready() -> void :
	super._ready()
	var net: = get_node_or_null("/root/Net")
	if net != null and net.has_signal("frame"):
		net.frame.connect(_on_frame)


static func is_blocked(nm: String) -> bool:
	return nm != "" and _blocked_lc.has(nm.strip_edges().to_lower())

static func _set_blocked(names: Array) -> void :
	blocked = []
	_blocked_lc = {}
	for n in names:
		var s: = str(n).strip_edges()
		if s != "" and not _blocked_lc.has(s.to_lower()):
			blocked.append(s)
			_blocked_lc[s.to_lower()] = true
	blocked.sort_custom( func(a, b): return str(a).to_lower() < str(b).to_lower())

static func _friend_idx(nm: String) -> int:
	var lc: = nm.to_lower()
	for i in friends.size():
		if str(friends[i].get("name", "")).to_lower() == lc:
			return i
	return -1


static func note_frame(t: String, d) -> bool:
	if not (d is Dictionary):
		return false
	match t:
		"friend.list":
			if d.get("friends") is Array:
				friends = []
				for e in d.friends:
					if e is Dictionary and str(e.get("name", "")).strip_edges() != "":
						friends.append({"name": str(e.name).strip_edges(), "online": bool(e.get("online", false))})
					elif e is String and e.strip_edges() != "":
						friends.append({"name": e.strip_edges(), "online": false})
				friends_loaded = true
				return true
		"friend.add", "friend.update":
			var nm: = str(d.get("name", "")).strip_edges()
			if nm == "":
				return false
			var i: = _friend_idx(nm)
			if i < 0:
				if t == "friend.update":
					return false
				friends.append({"name": nm, "online": bool(d.get("online", false))})
			else:
				friends[i]["online"] = bool(d.get("online", friends[i].get("online", false)))
			return true
		"friend.remove":
			var i: = _friend_idx(str(d.get("name", "")).strip_edges())
			if i >= 0:
				friends.remove_at(i)
				return true
		"block.list":
			if d.get("names") is Array:
				_set_blocked(d.names)
				blocked_loaded = true
				return true
		"block.add":
			var nm: = str(d.get("name", "")).strip_edges()
			if nm != "" and not is_blocked(nm):
				_set_blocked(blocked + [nm])
				return true
		"block.remove":
			var lc: = str(d.get("name", "")).strip_edges().to_lower()
			if _blocked_lc.has(lc):
				_set_blocked(blocked.filter( func(n): return str(n).to_lower() != lc))
				return true
	return false


func setup(arg) -> void :
	title = "Social"
	body = ""
	win_w = 420.0
	top_pad = 32.0
	list_h = ROW_H * 7.0
	selected = ""
	_pending = ""
	add_edit("Character name", NAME_MAX)
	edit.text = ""
	if arg is Dictionary:
		if str(arg.get("tab", "")) in ["friends", "block"]:
			tab = str(arg.tab)
		if arg.get("name") != null:
			edit.text = str(arg.name).strip_edges().substr(0, NAME_MAX)
	_build()
	send("friend.list", {})
	send("block.list", {})

func _on_frame(t: String, d) -> void :
	if t.begins_with("friend.") or t.begins_with("block."):
		note_frame(t, d)
		var lc: = _pending.to_lower()
		if lc != "" and ((tab == "friends" and _friend_idx(lc) >= 0) or (tab == "block" and is_blocked(lc))):
			_pending = ""
			if edit != null and edit.text.strip_edges().to_lower() == lc:
				edit.text = ""
		if visible:
			_build()
	elif t == "err" and d is Dictionary:
		var key: = str(d.get("key", ""))
		if key.begins_with("err.friend.") or key.begins_with("err.block."):
			_pending = ""

func _build() -> void :
	rows = []
	if tab == "friends":
		cols = [["Name", 0.46], ["Status", 0.26], ["", 0.28]]
		var lst: = friends.duplicate()
		lst.sort_custom( func(a, b):
			if bool(a.online) != bool(b.online):
				return bool(a.online)
			return str(a.name).to_lower() < str(b.name).to_lower())
		var on_n: = 0
		for f in lst:
			var on: = bool(f.online)
			on_n += 1 if on else 0
			rows.append([str(f.name), [str(f.name), "Online" if on else "Offline", "Whisper"], true, "", null])
		footer = "Online %d / %d" % [on_n, friends.size()]
		buttons = [["whisper", "Whisper", selected != ""], ["delete", "Delete", selected != ""], ["add", "Add", true], ["close", "Close", true]]
	else:
		cols = [["Name", 1.0]]
		for n in blocked:
			rows.append([str(n), [str(n)], true, "", null])
		footer = "Blocked players cannot chat with you anywhere."
		buttons = [["unblock", "Unblock", selected != ""], ["block", "Block", true], ["close", "Close", true]]
	if selected != "" and not rows.any( func(r): return str(r[0]) == selected):
		selected = ""
		_build()
		return
	queue_redraw()

func _draw() -> void :
	super._draw()
	if not visible:
		return

	var on_t: = OSkin.tex("common/com_short_tab_on")
	var off_t: = OSkin.tex("common/com_short_tab_off")
	var tw: = 120.0
	var tx: = _win.position.x + 18.0
	var ty: = _win.position.y + 44.0
	_tab_r = {}
	for tb in [["friends", "Friends"], ["block", "Block List"]]:
		var r: = Rect2(tx, ty, tw, 26.0)
		_tab_r[tb[0]] = r
		var rk: = Rect2(r.position * k, r.size * k)
		var on: bool = tab == tb[0]
		var down: bool = _down == "btn:tab:" + str(tb[0])
		if on_t != null and off_t != null:
			OSkin.nine(self, rk, on_t if on else off_t, Rect2(8, 6, 8, 6), r.size.y / 24.0 * k, Color(1.15, 1.15, 1.15) if down else Color.WHITE)
		else:
			draw_rect(rk, Color(1, 1, 1, 0.16 if on else (0.1 if down else 0.05)))
			draw_rect(rk, Color(1, 1, 1, 0.3), false, maxf(1.0, k * 0.5))
		UiTheme.text(self, Vector2(rk.position.x, rk.position.y + rk.size.y * 0.5 + 11.0 * 0.36 * k), str(tb[1]), 11.0 * k, 
			Color.WHITE if on else Color(0.78, 0.78, 0.8), 700, HORIZONTAL_ALIGNMENT_CENTER, rk.size.x)
		_hits.append([rk, "btn", "tab:" + str(tb[0]), true])
		tx += tw + 4.0

	draw_line(Vector2(_win.position.x + 18.0, ty + 26.0) * k, Vector2(_win.end.x - 18.0, ty + 26.0) * k, Color(1, 1, 1, 0.22), maxf(1.0, k * 0.5))
	if rows.is_empty() and _list.size.y > 0.0:
		var msg: = ""
		if tab == "friends":
			msg = "Loading…" if not friends_loaded else "No friends yet. Type a name and tap Add."
		else:
			msg = "Loading…" if not blocked_loaded else "Nobody is blocked. Type a name and tap Block."
		UiTheme.text(self, Vector2(_list.position.x * k, (_list.position.y + _list.size.y * 0.5 + 4.0) * k), msg, 11.5 * k, UiTheme.TEXT_OFF, 400, 
			HORIZONTAL_ALIGNMENT_CENTER, _list.size.x * k)


func _draw_cells(rr: Rect2, row: Array, col: Color, on: bool) -> void :
	if tab != "friends" or (row[1] as Array).size() < 3:
		super._draw_cells(rr, row, col, on)
		return
	var cy: = (rr.position.y + ROW_H * 0.5 + 4.0) * k
	var online: bool = str(row[1][1]) == "Online"
	var w0: = _list.size.x * float(cols[0][1])
	var w1: = _list.size.x * float(cols[1][1])
	var w2: = _list.size.x * float(cols[2][1])
	var nm: = str(row[1][0])
	UiTheme.text(self, Vector2((rr.position.x + 8.0) * k, cy), nm, 11.5 * k, UiTheme.TEXT if online else UiTheme.TEXT_DIM, 700)
	UiTheme.text(self, Vector2((rr.position.x + w0) * k, cy), str(row[1][1]), 10.5 * k, ONLINE_COL if online else UiTheme.TEXT_OFF, 400, 
		HORIZONTAL_ALIGNMENT_CENTER, w1 * k)
	var br: = Rect2((rr.position.x + w0 + w1 + 6.0) * k, (rr.position.y + 3.0) * k, (w2 - 12.0) * k, (ROW_H - 8.0) * k)
	var st: = "press" if _down == "btn:wsp:" + str(row[0]) else ""
	if not OSkin.button(self, br, "Whisper", st, 10.5 * k):
		draw_rect(br, Color(0.2, 0.2, 0.22))
		UiTheme.text(self, Vector2(br.position.x, br.position.y + br.size.y * 0.66), "Whisper", 10.5 * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
	_hits.append([br, "btn", "wsp:" + str(row[0]), true])

func on_row(id: String) -> void :
	selected = "" if selected == id else id
	_build()

func _my_name() -> String:
	var m = root.get("main") if root != null else null
	var h = m.get("hud") if m != null else null
	return str(h.get("cname")) if h != null and h.get("cname") != null else ""

func _typed() -> String:
	return edit.text.strip_edges() if edit != null else ""

func on_button(id: String) -> void :
	if id.begins_with("tab:"):
		var nt: = id.substr(4)
		if nt != tab:
			tab = nt
			selected = ""
			_scroll = 0.0
			_pending = ""
			_build()
		return
	if id.begins_with("wsp:"):
		_whisper(id.substr(4))
		return
	match id:
		"close":
			close()
		"ok":
			on_button("add" if tab == "friends" else "block")
		"whisper":
			if selected != "":
				_whisper(selected)
		"delete":
			if selected != "":
				send("friend.remove", {"name": selected})
		"unblock":
			if selected != "":
				send("block.remove", {"name": selected})
		"add", "block":
			var nm: = _typed()
			if nm == "":
				toast("Type a character name.")
				if edit != null:
					edit.grab_focus()
				return
			if _my_name() != "" and nm.to_lower() == _my_name().to_lower():
				toast("You cannot add yourself." if id == "add" else "You cannot block yourself.")
				return
			if id == "add" and _friend_idx(nm) >= 0:
				toast("%s is already on your friends list." % nm)
				return
			if id == "block" and is_blocked(nm):
				toast("%s is already blocked." % nm)
				return
			_pending = nm
			send("friend.add" if id == "add" else "block.add", {"name": nm})


func _whisper(nm: String) -> void :
	if nm == "":
		return
	close()
	if root != null and root.has_method("open_window"):
		root.open_window("chat", {"whisper": nm})
