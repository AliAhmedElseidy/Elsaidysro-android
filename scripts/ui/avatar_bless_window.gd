extends "res://scripts/ui/party_kit.gd"











const ROW: = 26.0
const TOP: = 46.0
const TABS: = [[0, "Hat"], [1, "Dress"], [2, "Attachment"]]
const NAMES: = {"STR": "Strength", "INT": "Intelligence", "HR": "Hit Rate", "ER": "Evasion Rate", "HP": "Max HP", "MP": "Max MP", 
	"HPRG": "HP Recovery", "MPRG": "MP Recovery", "LUCK": "Luck", "MDIA": "Ignore Monster Defense", "DRUA": "Damage Increase", 
	"DARA": "Damage Absorption", "STRA": "Strength", "INTA": "Intelligence", "HRA": "Hit Rate", "ERA": "Evasion Rate", 
	"HPA": "Max HP", "MPA": "Max MP", "LUCA": "Luck"}

var target: = {}
var slot: = -1
var info: Array = []
var sel: = ""
var _sent_at: = 0.0

func _ready() -> void :
	super._ready()
	modal = true
	make_list()

static func full_name(label: String) -> String:
	var u: = label.strip_edges().to_upper().trim_prefix("MATTR_").trim_prefix("AVATAR_")
	if NAMES.has(u):
		return str(NAMES[u])
	return label.replace("_", " ").to_lower().capitalize()

static func idstr(v) -> String:
	if v is float and is_equal_approx(v, roundf(v)):
		return str(int(v))
	return str(v)

static func num_text(v) -> String:
	var f: = float(v) if (v is float or v is int) else 0.0
	return str(int(f)) if is_equal_approx(f, roundf(f)) else str(snappedf(f, 0.1))


func open(arg = null) -> void :
	target = arg if arg is Dictionary else {}
	sel = ""
	slot = -1
	scroll = 0.0
	visible = true
	disarm_all()
	_send("avatar.blessInfo", {})
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["chat"]

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"avatar.blessInfo":
			info = d.slots if d.get("slots") is Array else []
			if slot < 0 or row_of(slot).get("itemId") == null:
				slot = -1
				for want in [1, 0, 2]:
					if row_of(want).get("itemId") != null:
						slot = want
						break
		"avatar.bless":
			if bool(d.get("ok", false)) and not bool(d.get("unchanged", false)):
				_toast("%s added." % full_name(str(d.get("label", d.get("option", "")))))
		_:
			return
	if visible:
		_relayout()


func row_of(s: int) -> Dictionary:
	for r in info:
		if r is Dictionary and int(r.get("slot", -1)) == s:
			return r
	return {}

func cur() -> Dictionary:
	return row_of(slot) if slot >= 0 else {}

func blues() -> Array:
	var r: = cur()
	return r.get("blues", []) if r.get("blues") is Array else []

func cap() -> int:
	return int(cur().get("max", 0))


func groups() -> Array:
	var out: Array = []
	var by: = {}
	var opts = cur().get("options", [])
	for o in (opts if opts is Array else []):
		if not (o is Dictionary):
			continue
		var lb: = str(o.get("label", o.get("id", "")))
		if not by.has(lb):
			by[lb] = {"label": lb, "name": full_name(lb), "value": o.get("value"), "taken": 0, "total": 0, "next": ""}
			out.append(by[lb])
		var g: Dictionary = by[lb]
		g.total = int(g.total) + 1
		if bool(o.get("taken", false)):
			g.taken = int(g.taken) + 1
		elif str(g.next) == "":
			g.next = idstr(o.get("id", ""))
	return out

func item_name() -> String:
	var r: = cur()
	if r.get("itemId") != null:
		var nm: = str(load("res://scripts/ui/item_db.gd").def(str(r.itemId)).get("name", ""))
		if nm != "":
			return nm
	return str(r.get("name", ""))


func _size() -> Vector2:
	return Vector2(minf(320.0, _css.x - 8.0), minf(420.0, _css.y - 8.0))

func _top_h() -> float:
	return 104.0

func _layout() -> void :
	var y0: = TOP + 30.0 + _top_h() + 10.0 + 24.0
	list_rect = Rect2(16.0, y0, W - 32.0, maxf(ROW, H - y0 - 16.0 - 30.0 - 10.0))
	content_h = maxf(ROW, groups().size() * ROW)

func _fit_txt(pos: Vector2, s: String, size: float, col: Color, weight: int, maxw: float, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	var fs: = size
	while fs > 8.0 and tw(s, fs, weight) > maxw:
		fs -= 0.5
	txt(pos, s, fs, col, weight, align, width)

func _draw_window() -> void :
	chrome("Magic Option")
	var Db = load("res://scripts/ui/item_db.gd")
	var OS_ = load("res://scripts/ui/orig_skin.gd")
	var tabs_l: Array = []
	for t in TABS:
		if row_of(int(t[0])).get("itemId") != null:
			tabs_l.append([str(t[0]), str(t[1])])
	if tabs_l.size() > 1:
		tabs(Rect2(12.0, TOP, W - 24.0, 26.0), tabs_l, str(slot), 11.5)
	var tb: = Rect2(12.0, TOP + 30.0, W - 24.0, _top_h())
	box(tb, 3.0, Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.22))
	var sr: = Rect2(tb.position.x + 10.0, tb.position.y + 10.0, 36.0, 36.0)
	var iw: Texture2D = OS_.tex("common/msgbox_itemwindow")
	if iw != null:
		_ci.draw_texture_rect(iw, _rc(sr.grow(3.0)), false)
	var r: = cur()
	if r.get("itemId") != null:
		var tex = Db.icon_tex(str(r.itemId))
		if tex != null:
			_ci.draw_texture_rect(plain_tex(tex), _rc(sr), false)
	var nx: = sr.end.x + 10.0
	_fit_txt(Vector2(nx, sr.position.y + 15.0), item_name() if item_name() != "" else "Wear an avatar first", 12.5, UiTheme.TEXT, 700, tb.end.x - nx - 8.0)
	var bl: = blues()
	if r.get("itemId") != null:
		txt(Vector2(nx, sr.position.y + 32.0), "Magic options %d / %d" % [bl.size(), cap()], 11.0, UiTheme.TEXT_DIM)
	var y: = sr.end.y + 14.0
	for ln in Db.blue_lines({"blues": bl}):
		if y > tb.end.y - 4.0:
			break
		_fit_txt(Vector2(tb.position.x + 10.0, y), str(ln), 11.0, Color("#8cc4ff"), 400, tb.size.x - 20.0)
		y += 14.0
	var hr: = Rect2(list_rect.position.x, list_rect.position.y - 24.0, list_rect.size.x, 22.0)
	if not p153_bar(hr, false, true):
		box(hr, 2.0, Color(0.2, 0.25, 0.35, 0.9))
	txt(Vector2(hr.position.x, UiTheme.baseline(hr.position.y, hr.size.y, 11.5)), "Option", 11.5, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, hr.size.x)
	var bw: = 96.0
	var by: = H - 16.0 - 30.0
	var g: = _sel_group()
	var ok: bool = not g.is_empty() and str(g.next) != "" and bl.size() < cap() and now_ms() - _sent_at > 800.0
	button(Rect2(W * 0.5 - bw - 6.0, by, bw, 30.0), "confirm", "Confirm", "", not ok, 12.0)
	button(Rect2(W * 0.5 + 6.0, by, bw, 30.0), "cancel", "Cancel", "", false, 12.0)

func _sel_group() -> Dictionary:
	for g in groups():
		if str(g.label) == sel:
			return g
	return {}

func _draw_list() -> void :
	var gs: = groups()
	if gs.is_empty():
		txt(Vector2(list_rect.position.x, list_rect.position.y + 18.0), "Wear an avatar to add magic options." if cur().is_empty() else "No options.", 11.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, list_rect.size.x)
		return
	var full: = blues().size() >= cap()
	for i in gs.size():
		var g: Dictionary = gs[i]
		var r: = Rect2(list_rect.position.x, list_rect.position.y + i * ROW, list_rect.size.x - 6.0, ROW - 2.0)
		var on: = sel == str(g.label)
		if not p153_bar(r, on):
			box(r, 2.0, Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.5 if on else 0.12))
		var done: = str(g.next) == ""
		var col: = UiTheme.TEXT_OFF if done or full else UiTheme.TEXT
		var by: = UiTheme.baseline(r.position.y, r.size.y, 11.5)
		var right: = "%d / %d" % [int(g.taken), int(g.total)]
		var rw: = tw(right, 11.5) + 10.0
		var label: = ("%s  +%s" % [str(g.name), num_text(g.value)]) if g.value != null else str(g.name)
		_fit_txt(Vector2(r.position.x + 8.0, by), label, 11.5, col, 700 if on else 400, r.size.x - rw - 16.0)
		txt(Vector2(r.position.x, by), right, 11.5, col, 400, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 8.0)
		hit_add(r, ("x:opt:" if done else "opt:") + str(g.label))

func _on_tap(id: String) -> void :
	match id:
		"close", "cancel", "backdrop":
			close()
			return
		"confirm":
			var g: = _sel_group()
			if g.is_empty() or str(g.next) == "":
				return
			var nid: = str(g.next)
			var d: = {"slot": slot, "option": int(nid) if nid.is_valid_int() else nid}
			if target.get("npcId") != null:
				d.npcId = str(target.npcId)
			_sent_at = now_ms()
			_send("avatar.bless", d)
			redraw()
			return
		"x:confirm":
			_toast("Choose an option first." if sel == "" else "No free magic option slot on this avatar.")
			return
	if id.begins_with("tab:"):
		slot = int(id.substr(4))
		sel = ""
		_relayout()
	elif id.begins_with("opt:"):
		sel = id.substr(4)
		redraw()
	elif id.begins_with("x:opt:"):
		_toast("This option is already at its maximum.")
