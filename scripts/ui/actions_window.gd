extends "res://scripts/ui/party_kit.gd"




































const ACTIONS: = {
	"attack": ["Normal Attack", "act_attack"], "trace": ["Trace", "act_trace"], "exchange": ["Exchange", "act_exchange"], 
	"party": ["Party Invitation", "act_party"], "stall": ["Stall", "act_stall"], "autoPotion": ["Auto Potion", "act_autopotion"], 
	"return": ["Return", "act_return"], "teleport": ["Teleport", "act_teleport"], 
	"petAttack": ["Pet Attack", "act_pet_attack"], "petFollow": ["Pet Follow", "act_pet_follow"]}
const GRID: = ["attack", "trace", "exchange", "party", "stall", "autoPotion", "return", "teleport"]
const CELL_W: = 62.0
const CELL_H: = 74.0
const GAP: = 6.0
const HINT: = "tap: use on target · drag to hotbar to bind"

var gpet: = {}
var ghost: Control
var _drag: = {}
var _press_id: = ""
var _press_at: = Vector2.ZERO
var _press_idx: = -1
static var _tex: = {}

func _ready() -> void :
	super._ready()
	modal = false
	ghost = Control.new()
	ghost.set_anchors_preset(Control.PRESET_FULL_RECT)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.draw.connect(_draw_ghost)
	add_child(ghost)


func open(_arg = null) -> void :
	if visible:
		return
	visible = true
	_relayout()

func close() -> void :
	if not visible:
		return
	_drag = {}
	visible = false
	_down = ""
	closed.emit()

func covers(pos: Vector2) -> bool:
	return visible and (_win.has_point(pos) or not _drag.is_empty())

func hides_hud() -> Array:
	return ["chat"]

func on_frame(t: String, d) -> void :
	if t == "gpet.state" and d is Dictionary:
		gpet = d.get("st", d) if d.get("st") is Dictionary else d


func _cols() -> int:
	return GRID.size() if _css.x >= 640.0 else 5

func _size() -> Vector2:
	var c: = _cols()
	var rows: = int(ceil(GRID.size() / float(c)))
	var w: = c * CELL_W + (c - 1) * GAP + 24.0
	return Vector2(minf(w, _css.x - 8.0), 54.0 + rows * CELL_H + (rows - 1) * GAP + 8.0 + 18.0 + 10.0)



func _relayout() -> void :
	super._relayout()
	if not visible:
		return
	if p_mv_place():
		return
	var y: = minf(roundf((_css.y - H) * 0.5), 56.0)
	if absf(_win.position.y - y * k) > 0.5:
		_win.position.y = maxf(4.0, y) * k
		_layout()
		redraw()

func _cell_rect(i: int) -> Rect2:
	var c: = _cols()
	var row: = i / c
	var in_row: = mini(c, GRID.size() - row * c)
	var rw: = in_row * CELL_W + (in_row - 1) * GAP
	var x0: = (W - rw) * 0.5
	return Rect2(x0 + (i % c) * (CELL_W + GAP), 54.0 + row * (CELL_H + GAP), CELL_W, CELL_H)


func _draw_window() -> void :
	chrome("Actions")
	for i in GRID.size():
		var id: String = GRID[i]
		var r: = _cell_rect(i)
		var down: = _down == "act:" + id or str(_drag.get("id", "")) == id
		box(r, 4.0, Color(1, 1, 1, 0.12) if down else Color(0.07, 0.073, 0.082, 0.96), Color(1, 1, 1, 0.8) if down else Color(1, 1, 1, 0.22), 0.8 if down else 0.5)
		var tex: = icon_tex(id)
		if tex != null:
			_ci.draw_texture_rect(tex, _rc(Rect2(r.position.x + (CELL_W - 36.0) * 0.5, r.position.y + 6.0, 36.0, 36.0)), false)
		var lines: = wrap_text(str(ACTIONS[id][0]), 10.0, 500, CELL_W - 6.0, 2)
		var ly: = r.position.y + 6.0 + 36.0 + 4.0 + 10.0
		for ln in lines:
			txt(Vector2(r.position.x, ly), ln, 10.0, UiTheme.TEXT if down else UiTheme.TEXT_DIM, 500, HORIZONTAL_ALIGNMENT_CENTER, CELL_W)
			ly += 12.0
		hit_add(r, "act:" + id)
	var hy: = H - 10.0 - 18.0
	txt(Vector2(12, UiTheme.baseline(hy, 18.0, 11.0)), fit(HINT, 11.0, 400, W - 24.0), 11.0, UiTheme.TEXT_OFF, 400, HORIZONTAL_ALIGNMENT_CENTER, W - 24.0)

static func icon_tex(id: String) -> Texture2D:
	if _tex.has(id):
		return _tex[id]
	var hi: Texture2D = load("res://scripts/ui/hd_ui.gd").icon(str(ACTIONS.get(id, ["", ""])[1]))
	var t: Texture2D = plain_tex(hi) if hi != null else null
	_tex[id] = t
	return t


func main_obj():
	return main_node()


func target_player(sys_key: String) -> int:
	var m = main_obj()
	var tid: = int(m.target_id) if m != null and m.get("target_id") != null else -1
	var e = m.ents.get(tid) if m != null and m.get("ents") is Dictionary and tid >= 0 else null
	var self_id: = int(m.self_id) if m != null and m.get("self_id") != null else -2
	if e == null or str(e.kind) != "player" or tid == self_id or bool(e.dead):
		_sys(sys_key)
		return -1
	return tid

func perform(id: String) -> void :
	if not (id in ["stall", "party"]) and UiRoot.instance != null and UiRoot.instance.stall_block():
		return
	var m = main_obj()
	var evc = load("res://scripts/event_ctf.gd").instance
	if id in ["exchange", "stall", "return", "teleport"] and evc != null and evc.in_event_zone():
		var lt: String = evc.error_text("err.event.locked")
		_toast(lt if lt != "" else "Not allowed during the event.")
		return
	match id:
		"attack":
			if m != null and m.has_method("_on_attack_btn"):
				m._on_attack_btn()
		"trace":
			var tt: = target_player("sys.action.select_trace")
			var fo = load("res://scripts/follow.gd").instance
			if tt >= 0 and fo != null:
				fo.start(tt)
				if has_method("close"):
					close()
		"exchange":
			var t: = target_player("sys.action.select_exchange")
			if t >= 0:
				_send("trade.request", {"targetId": t})
		"party":
			var t2: = target_player("sys.action.select_invite")
			if t2 >= 0:
				var pw = root.win("party") if root != null and root.has_method("win") else null
				if pw != null and pw.has_method("invite_target"):
					pw.invite_target(t2)
				elif root != null and str(root.get("party_id")) != "":
					_send("party.invite", {"targetId": t2})
		"stall":
			if not _open("stall"):
				_not_native("The stall window")
		"autoPotion":
			var mb = root.get("macro") if root != null else null
			if mb != null and mb.has_method("ap_master_toggle"):
				mb.ap_master_toggle()
				return
			if _open("macro"):
				var mw = root.windows.get("macro") if root.get("windows") is Dictionary else null
				if mw != null and mw.get("tab") != null:
					mw.set("tab", "potion")
					if mw.has_method("_relayout"):
						mw._relayout()
		"return":
			_send("return.start", {})
		"teleport":
			if not _open("teleport_pick"):
				_not_native("The teleport picker")
		"petAttack":
			if _pet_ok():
				var tid: = int(m.target_id) if m != null and m.get("target_id") != null else -1
				var e = m.ents.get(tid) if m != null and m.get("ents") is Dictionary and tid >= 0 else null
				if e == null or str(e.kind) != "monster" or bool(e.dead) or float(e.hp) <= 0.0:
					_sys("sys.action.pet_select_target")
				else:
					_send("gpet.command", {"op": "attack", "targetId": tid})
		"petFollow":
			if _pet_ok():
				_send("gpet.command", {"op": "follow"})

func _pet_ok() -> bool:
	if not bool(gpet.get("active", false)):
		_sys("sys.action.pet_none")
		return false
	if bool(gpet.get("dead", false)):
		_sys("sys.action.pet_dead")
		return false
	return true

func _open(win_id: String) -> bool:
	return root != null and root.has_method("open_window") and root.open_window(win_id)

func _not_native(what: String) -> void :
	_toast("%s is not in the native client yet" % what)

const SYS_TEXT: = {"sys.action.select_trace": "Select another player to trace.", 
	"sys.action.select_exchange": "Select another player to exchange with.", 
	"sys.action.select_invite": "Select another player to invite.", "sys.action.pet_none": "Summon a pet first.", 
	"sys.action.pet_dead": "Your pet is dead.", "sys.action.pet_select_target": "Select a monster for your pet to attack.", 
	"err.premium.required": "Requires an active premium subscription."}


func _sys(key: String) -> void :
	if root != null and root.get("windows") is Dictionary and root.windows.has("chat"):
		root.windows.chat.on_frame("sys.notice", {"key": key})
	_toast(str(SYS_TEXT.get(key, key)))


func _hud():
	var m = main_obj()
	return m.get("hud") if m != null else null

func _hotbar_targets() -> Array:
	var out: Array = []
	var h = _hud()
	if h == null or not h.has_method("slot_targets"):
		return out
	for t in h.slot_targets():
		if int(t[2]) == 0:
			out.append(t)
	return out

func _hud_page() -> int:
	var h = _hud()
	return int(h.page) if h != null and h.get("page") != null else 0

func _gui_input(ev: InputEvent) -> void :
	if p_mv_input(ev):
		return
	if ev is InputEventScreenTouch:
		if ev.pressed and _press_idx == -1:
			var h: = hit_at(ev.position)
			if h.begins_with("act:"):
				_press_id = h.substr(4)
				_press_at = ev.position
				_press_idx = ev.index
		elif not ev.pressed and ev.index == _press_idx:
			_press_idx = -1
			if not _drag.is_empty():
				accept_event()
				_drop()
				_down = ""
				_down_idx = -1
				redraw()
				return
	elif ev is InputEventScreenDrag and ev.index == _press_idx:
		if _drag.is_empty() and _press_id != "" and ev.position.distance_to(_press_at) > TAP_SLOP * k:
			_drag = {"id": _press_id, "pos": ev.position, "target": {}}
			_down = ""
			redraw()
		if not _drag.is_empty():
			accept_event()
			_drag.pos = ev.position
			var t: = {}
			var gp: Vector2 = get_global_transform_with_canvas() * ev.position
			for s in _hotbar_targets():
				if (s[0] as Vector2).distance_to(gp) <= float(s[1]) + 6.0 * k:
					t = {"idx": int(s[3])}
			_drag.target = t
			ghost.queue_redraw()
			return
	super._gui_input(ev)

func _drop() -> void :
	var t: Dictionary = _drag.get("target", {})
	var id: = str(_drag.get("id", ""))
	_drag = {}
	ghost.queue_redraw()
	if t.is_empty() or id == "":
		return
	var entry: = {"kind": "action", "actionId": id}
	if int(t.idx) >= 200 and root != null and root.has_method("p_pcbar_drop"):
		root.p_pcbar_drop(int(t.idx), entry)
		var pb = load("res://scripts/hud.gd").get("pcx_bar")
		var pg: = int(pb.get("page")) if pb != null and is_instance_valid(pb) else 0
		_toast("%s → slot %s (F%d)" % [str(ACTIONS[id][0]), "M" if int(t.idx) == 200 else str((int(t.idx) - 200) % 10), pg + 1])
		return
	if root != null and root.has_method("hotbar_set_slot"):
		root.hotbar_set_slot(_hud_page(), int(t.idx) - 1, entry)
	if int(t.idx) >= 101:
		_toast("%s → short bar slot %d" % [str(ACTIONS[id][0]), int(t.idx) - 100])
	else:
		_toast("%s → slot %d (F%d)" % [str(ACTIONS[id][0]), int(t.idx), _hud_page() + 1])

func _draw_ghost() -> void :
	if _drag.is_empty():
		return
	var tg: Dictionary = _drag.get("target", {})
	for t in ([] if load("res://scripts/hud.gd").p_pcbar_on() else _hotbar_targets()):
		var on: bool = not tg.is_empty() and int(tg.idx) == int(t[3])
		ghost.draw_arc(t[0], float(t[1]) + 3.0 * k, 0, TAU, 40, Color(1, 1, 1, 0.95 if on else 0.45), (3.0 if on else 1.5) * k, true)
		if on:
			ghost.draw_circle(t[0], float(t[1]), Color(1, 1, 1, 0.15))
	var c: Vector2 = _drag.pos - Vector2(0, 26.0 * k)
	var sz: = 40.0 * k
	var r: = Rect2(c - Vector2(sz, sz) * 0.5, Vector2(sz, sz))
	ghost.draw_rect(r.grow(2.0 * k), Color(0, 0, 0, 0.45))
	var tex: = icon_tex(str(_drag.id))
	if tex != null:
		ghost.draw_texture_rect(tex, r, false, Color(1, 1, 1, 0.92))
	ghost.draw_rect(r.grow(2.0 * k), Color(1, 1, 1, 0.8), false, maxf(1.0, k))


func _on_tap(id: String) -> void :
	if id == "close":
		close()
	elif id.begins_with("act:"):
		perform(id.substr(4))

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()





const P_MV_TITLE: = 34.0
var p_mv_idx: = -1
var p_mv_at: = Vector2.ZERO
var p_mv_win0: = Vector2.ZERO

func p_mv_store():
	return load("res://scripts/settings_store.gd").instance

func p_mv_clamp(p: Vector2) -> Vector2:
	var vs: = size if size.x > 0.0 else get_viewport_rect().size
	return Vector2(clampf(p.x, 0.0, maxf(0.0, vs.x - _win.size.x)), clampf(p.y, 0.0, maxf(0.0, vs.y - _win.size.y)))

func p_mv_place() -> bool:
	var s = p_mv_store()
	if s == null:
		return false
	var fx: = float(s.get_value("actions_x"))
	var fy: = float(s.get_value("actions_y"))
	if fx < 0.0 or fy < 0.0:
		return false
	var vs: = size if size.x > 0.0 else get_viewport_rect().size
	_win.position = p_mv_clamp(Vector2(fx * vs.x, fy * vs.y) - _win.size * 0.5)
	_layout()
	redraw()
	return true

func p_mv_input(ev: InputEvent) -> bool:
	if ev is InputEventScreenTouch:
		if ev.pressed and p_mv_idx == -1 and _press_idx == -1 and _drag.is_empty():
			var title: = Rect2(_win.position, Vector2(_win.size.x, P_MV_TITLE * k))
			if title.has_point(ev.position) and hit_at(ev.position) == "panel":
				p_mv_idx = ev.index
				p_mv_at = ev.position
				p_mv_win0 = _win.position
				accept_event()
				return true
		elif not ev.pressed and ev.index == p_mv_idx:
			p_mv_idx = -1
			accept_event()
			var s = p_mv_store()
			var vs: = size if size.x > 0.0 else get_viewport_rect().size
			if s != null and vs.x > 0.0 and vs.y > 0.0 and _win.position.distance_to(p_mv_win0) > 0.5:
				var c: = _win.get_center()
				s.set_value("actions_x", clampf(c.x / vs.x, 0.0, 1.0))
				s.set_value("actions_y", clampf(c.y / vs.y, 0.0, 1.0))
			return true
	elif ev is InputEventScreenDrag and ev.index == p_mv_idx:
		_win.position = p_mv_clamp(p_mv_win0 + ev.position - p_mv_at)
		_layout()
		redraw()
		accept_event()
		return true
	return false
