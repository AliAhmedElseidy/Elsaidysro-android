extends Control




































signal closed

const DATA: = "res://data/pet_data.json"
const SHIELD: = Color(8 / 255.0, 10 / 255.0, 14 / 255.0, 0.97)
const DEFAULT_SETTINGS: = {"grab": true, "scope": "own", "gold": true, "equipment": true, "other": true, "filter": "all", "filters": ["gold", "potions", "stones", "elixirs", "items", "sos", "pet_items", "other"]}
const HP_OK: = Color("#5dbb63")
const HP_MID: = Color("#e0b44a")
const HP_LOW: = Color("#e05050")
const HGP: = Color8(80, 190, 110)
const XP: = Color8(3, 154, 31)
const TITLE_H: = 40.0
const ROW_H: = 34.0

var root = null
var k: = 2.0
var page: = "pet"
var pet: = {}
var gpet: = {}
var mount = null
var settings: = DEFAULT_SETTINGS.duplicate()
var char_key: = ""
var sent_log: Array = []
var now_hook: = Callable()
var settings_dir: = "user://"
var _data: = {}
var _icons: = {}
var _css: = Vector2(820, 360)
var _win: = Rect2()
var _hits: Array = []
var _down: = ""
var _down_idx: = -1
var _tick: Timer
var _dismissed_at: = 0
var minis: Control

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var d = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	_data = d if d is Dictionary else {}
	_tick = Timer.new()
	_tick.wait_time = 1.0
	_tick.timeout.connect(queue_redraw)
	add_child(_tick)
	minis = Control.new()
	minis.name = "pet_minis"
	minis.mouse_filter = Control.MOUSE_FILTER_STOP
	minis.draw.connect(_draw_minis)
	minis.gui_input.connect(_minis_input)
	var host: Node = root.top if root != null and root.get("top") != null else self
	host.add_child.call_deferred(minis)
	get_viewport().size_changed.connect(_relayout)
	_relayout.call_deferred()


func open(arg = null) -> void :
	page = "gpet" if str(arg) == "gpet" else "pet"
	visible = true
	_relayout()
	_sync_tick()

func close() -> void :
	if not visible:
		return
	visible = false
	_down = ""
	_tick.stop()
	closed.emit()

func toggle(which: = "pet") -> void :
	if visible and page == which:
		close()
	elif root != null and root.has_method("open_window"):
		if visible:
			page = which
			_relayout()
		else:
			root.open_window("pet", which)
	else:
		open(which)

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["joy", "combat", "chat", "exp"]

func overlay_covers(pos: Vector2) -> bool:
	if minis == null or not minis.is_visible_in_tree():
		return false
	for h in _mini_items():
		if (h[0] as Rect2).has_point(pos):
			return true
	return false

func _has_point(_p: Vector2) -> bool:
	return visible


func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"zone.init":
			pet = {}
			gpet = {}
			var s = d.get("self")
			if s is Dictionary:
				var ck: = str(s.get("charId", s.get("name", "")))
				if ck != char_key:
					char_key = ck
					settings = _load_settings()
				var sid: = int(s.get("entityId", -1))
				mount = null
				for e in d.get("entities", []):
					if e is Dictionary and int(e.get("id", -2)) == sid and e.get("mount") is Dictionary:
						mount = e.mount
			_mounted_changed()
			_changed()
		"pet.state":
			pet = d
			if d.get("settings") is Dictionary:
				var p214_f: = str(settings.get("filter", "all"))
				var p365_es: Dictionary = (d.settings as Dictionary).duplicate()
				if not (p365_es.get("filters") is Array):
					p365_es["filters"] = (settings.get("filters", []) as Array).duplicate()
				settings = _merge(p365_es)
				if not (d.settings as Dictionary).has("filter") or d.settings.get("filter") == null:
					settings.filter = p214_f
				_save_settings()
			if visible and page == "pet" and not bool(d.get("active", false)) and Time.get_ticks_msec() - _dismissed_at < 3000:
				close()
			_changed()
		"gpet.state" when p_is_transport_state(d):
			pass
		"gpet.state":
			gpet = p212_gpet_merge(d)
			if visible and page == "gpet" and not bool(d.get("active", false)) and Time.get_ticks_msec() - _dismissed_at < 3000 and _p20q_state() != "ready":
				close()
			_changed()
		"inv.update":
			if visible:
				queue_redraw()
		"combat.event":

			if bool(d.get("mountHit", false)) and mount is Dictionary and d.get("mountHp") != null and root != null\
			and root.get("main") != null and int(d.get("dst", -1)) == int(root.main.self_id):
				mount["hp"] = float(d.mountHp)
				if d.get("mountMaxHp") != null:
					mount["maxHp"] = float(d.mountMaxHp)
				_place_minis()
		"mount.update":
			if root != null and root.get("main") != null and int(d.get("id", -1)) == int(root.main.self_id):
				mount = d.get("mount") if d.get("mount") is Dictionary else null
				if mount is Dictionary and (mount.get("transport") != null or str(mount.get("modelKey", "")).to_upper().begins_with("COS_T_")):
					mount = null
				_mounted_changed()
				_changed()

func _changed() -> void :
	_sync_tick()
	queue_redraw()
	_place_minis()

func _mounted_changed() -> void :
	if root != null and root.get("main") != null and root.main.get("hud") != null:
		var h = root.main.hud
		if "mounted" in h and (h.get("mounted") == true) != (mount != null):
			h.set("mounted", mount != null)
			h.queue_redraw()

func _sync_tick() -> void :
	if visible and page == "pet" and bool(pet.get("active", false)) and pet.get("expiresAt") != null:
		if _tick.is_stopped() and _tick.is_inside_tree():
			_tick.start()
	else:
		_tick.stop()


func _merge(s: Dictionary) -> Dictionary:
	var out: = DEFAULT_SETTINGS.duplicate()
	for kk in out:
		if s.has(kk) and s[kk] != null:
			out[kk] = s[kk]
	if str(out.scope) != "own" and str(out.scope) != "all":
		out.scope = "own"
	if not (str(out.filter) in P214_FILTERS):
		out.filter = "all"
	return p365_fix(out, s)

func _settings_file() -> String:
	return settings_dir + "mmo_pet_v1_%s.json" % (char_key if char_key != "" else "x").validate_filename()

func _load_settings() -> Dictionary:
	if P365_SERVER_ONLY:
		return DEFAULT_SETTINGS.duplicate(true)
	var p: = _settings_file()
	if FileAccess.file_exists(p):
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		if d is Dictionary:
			return _merge(d)
	return DEFAULT_SETTINGS.duplicate()

func _save_settings() -> void :
	if P365_SERVER_ONLY or char_key == "":
		return
	var f: = FileAccess.open(_settings_file(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))


func update_settings(n: Dictionary) -> void :
	for kk in n:
		settings[kk] = n[kk]
	settings = _merge(settings)
	_save_settings()
	_send("pet.settings", settings.duplicate())
	queue_redraw()

func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d.duplicate()])
	var net: = get_node_or_null("/root/Net")
	if net != null:
		net.send(t, d)


func _now_ms() -> float:
	return float(now_hook.call()) if now_hook.is_valid() else Time.get_unix_time_from_system() * 1000.0


static func fmt_dur(ms: float) -> String:
	if ms <= 0.0:
		return "Expired"
	var t: = int(floor(ms / 60000.0))
	var n: = t / 1440
	var r: = (t % 1440) / 60
	if n > 0:
		return "%dd %dh" % [n, r]
	if r > 0:
		return "%dh %dm" % [r, t % 60]
	return "%dm" % maxi(t, 1)

func pet_name() -> String:
	var pid: = str(pet.get("petId", "")) if pet.get("petId") != null else ""
	return str((_data.get("pets", {}) as Dictionary).get(pid, {}).get("name", "")) if pid != "" else ""

func _gdef() -> Dictionary:
	var pid: = str(gpet.get("petId", "")) if gpet.get("petId") != null else ""
	return (_data.get("growthPets", {}) as Dictionary).get(pid, {})

func _glevel() -> Dictionary:
	var lv: Array = _gdef().get("levels", [])
	var i: = int(gpet.get("level", 1) if gpet.get("level") != null else 1) - 1
	return lv[i] if i >= 0 and i < lv.size() else {}

func _mount_name() -> String:
	if not (mount is Dictionary):
		return ""
	var mk: = str(mount.get("modelKey", ""))
	return str((_data.get("mounts", {}) as Dictionary).get(mk, {}).get("name", mk))

func _icon(key: String, circle: = false) -> Texture2D:
	var ck: = key + ("|c" if circle else "")
	if _icons.has(ck):
		return _icons[ck]
	var p: = "res://assets/icons/%s.png" % key
	var t: Texture2D = null
	if ResourceLoader.exists(p):
		t = UiTheme.circle_tex(p) if circle else load("res://scripts/ui/hd_ui.gd").icon(key)
	_icons[ck] = t
	return t

func pet_active() -> bool:
	return bool(pet.get("active", false)) and pet.get("petId") != null and pet_name() != ""

func gpet_active() -> bool:
	return bool(gpet.get("active", false)) and gpet.get("petId") != null and not _gdef().is_empty()


func _relayout() -> void :
	k = UiTheme.k(get_viewport())
	_css = get_viewport_rect().size / k
	var w: = minf(_css.x - 16.0, 760.0)
	_win = Rect2(roundf((_css.x - w) * 0.5) * k, 0.0, w * k, _css.y * k)
	_place_minis()
	queue_redraw()

func _mini_x0() -> float:



	var pf: = load("res://scripts/ui/player_frame_orig.gd")
	return maxf(6.0, UiTheme.side_inset_css(get_viewport(), false, 6.0, 48.0)) + (pf.FACE_R.position.x + pf.FACE_R.size.x) * pf.CSS_SCALE + 3.0



const MINI_D: = 30.0
const MINI_GAP: = 4.0
const MINI_BAR: = 3.0


func _mini_items() -> Array:
	var out: = []
	var x: = _mini_x0()
	var h: = MINI_D + 3.0 + MINI_BAR
	var y: = p208_mini_y()


	for kv in [[pet_active(), "mini:pet", "pet"], [mount is Dictionary, "mini:mount", "mount"], [gpet_active() or p212_gpet_dead(), "mini:gpet", "gpet"]]:
		if kv[0]:
			out.append([Rect2(x * k, y * k, MINI_D * k, h * k), kv[1], kv[2]])
			x += MINI_D + MINI_GAP
	return out

func _place_minis() -> void :
	if minis == null:
		return
	var items: = _mini_items()
	if items.is_empty():
		minis.visible = false
		return
	var r: Rect2 = items[0][0]
	for it in items:
		r = r.merge(it[0])
	minis.visible = true
	minis.position = r.position
	minis.size = r.size
	minis.queue_redraw()

func _draw_minis() -> void :
	var o: = minis.position
	for it in _mini_items():
		var r: Rect2 = it[0]
		r.position -= o
		var rad: = MINI_D * 0.5 * k
		var c: = Vector2(r.get_center().x, r.position.y + rad)
		var key: = ""
		var hp: = -1.0
		var mx: = 1.0
		var dead: = false
		match str(it[2]):
			"pet":
				key = "sro_" + str(pet.get("petId", ""))
			"mount":
				key = "sro_" + str(mount.get("modelKey", ""))
				hp = float(mount.get("hp", 0) if mount.get("hp") != null else 0)
				mx = maxf(1.0, float(mount.get("maxHp", 1) if mount.get("maxHp") != null else 1))
			"gpet":
				key = str(_gdef().get("icon", "")) if _gdef().get("icon") != null else ""
				hp = float(gpet.get("hp", 0) if gpet.get("hp") != null else 0)
				mx = maxf(1.0, float(gpet.get("maxHp", 1) if gpet.get("maxHp") != null else 1))
				dead = bool(gpet.get("dead", false))
		minis.draw_circle(c, rad, Color8(12, 12, 14, 235))
		var ic: = _icon(key, true) if key != "" else null
		if ic:
			var ir: = rad - 2.0 * k
			minis.draw_texture_rect(ic, Rect2(c - Vector2(ir, ir), Vector2(ir, ir) * 2.0), false, Color(0.45, 0.45, 0.45) if dead else Color.WHITE)
		minis.draw_arc(c, rad - 0.75 * k, 0, TAU, 48, Color.WHITE if _down == str(it[1]) else UiTheme.LINE_STRONG, 1.5 * k, true)
		if _down == str(it[1]):
			minis.draw_circle(c, rad, Color(1, 1, 1, 0.15))
		if hp >= 0.0 and str(it[2]) == "mount":

			var fr: = clampf(hp / mx, 0.0, 1.0)
			var br2: = Rect2(r.position.x, r.position.y + (MINI_D + 1.0) * k, MINI_D * k, (MINI_BAR + 2.0) * k)
			minis.draw_rect(br2, Color(0, 0, 0, 0.7))
			minis.draw_rect(Rect2(br2.position, Vector2(br2.size.x * fr, br2.size.y)), HP_OK if fr > 0.5 else (HP_MID if fr > 0.25 else HP_LOW))
		elif hp >= 0.0:
			var br: = Rect2(r.position.x + 2.0 * k, r.position.y + (MINI_D + 2.0) * k, (MINI_D - 4.0) * k, MINI_BAR * k)
			minis.draw_rect(br, Color(0, 0, 0, 0.6))
			minis.draw_rect(Rect2(br.position, Vector2(br.size.x * clampf(hp / mx, 0.0, 1.0), br.size.y)), UiTheme.HP_B.lerp(UiTheme.HP_A, 0.35))
		if dead:
			UiTheme.text(minis, Vector2(r.position.x - 4.0 * k, c.y + 3.0 * k), "Dead", 8.0 * k, UiTheme.RED_WARN, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 8.0 * k, true)

func _mini_hit(pos: Vector2) -> String:
	for it in _mini_items():
		if (it[0] as Rect2).has_point(pos):
			return str(it[1])
	return ""

func _minis_input(ev: InputEvent) -> void :
	var pos: = Vector2.ZERO
	var pressed: = false
	if ev is InputEventScreenTouch:
		pos = ev.position;pressed = ev.pressed
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position;pressed = ev.pressed
	else:
		return
	minis.accept_event()
	pos += minis.global_position
	var h: = _mini_hit(pos)
	if pressed:
		_down = h
		minis.queue_redraw()
		return
	var was: = _down
	_down = ""
	minis.queue_redraw()
	if h != "" and h == was:
		mini_tap(h)

func mini_tap(id: String) -> void :
	match id:
		"mini:pet": toggle("pet")
		"mini:mount": _send("mount.dismount", {})
		"mini:gpet": toggle("gpet")


func close_rect() -> Rect2:
	return Rect2(_win.size.x / k - 44.0, 4.0, 40.0, 32.0)


func _layout() -> Array:
	var out: = []
	var w: = _win.size.x / k
	out.append([close_rect(), "close"])
	var col_w: = (w - 14.0 * 2.0 - 16.0) * 0.5
	var x0: = 14.0
	var x1: = x0 + col_w + 16.0
	var y: = TITLE_H + 6.0
	if page == "pet":
		if pet_active():
			out.append([Rect2(x0 + col_w - 120.0, y + 9.0, 120.0, 32.0), "pet.dismiss"])
		y += 50.0 + 10.0
		y += 20.0
		out.append([Rect2(x0, y, col_w, ROW_H), "set:grab"])
		y += ROW_H + 10.0 + 20.0
		out.append([Rect2(x0, y, col_w, ROW_H), "set:scope:own"])
		out.append([Rect2(x0, y + ROW_H, col_w, ROW_H), "set:scope:all"])
		var yr: = TITLE_H + 6.0 + 20.0
		for hr in p365_rows(x1, yr, col_w):
			out.append(hr)
	else:
		var p20q_st: = _p20q_state()
		if p20q_st == "ready" and not gpet_active():
			out.append([_p20q_btn_rect(x0, col_w), "p20q:ready"])
		elif p20q_st != "":
			out.append([_p20q_btn_rect(x1, col_w), "p20q:" + p20q_st])
		if gpet_active():
			out.append([Rect2(x0 + col_w - 120.0, y + 9.0, 120.0, 32.0), "gpet.dismiss"])
			y += 50.0 + 10.0 + 3.0 * 22.0 + 10.0 + 20.0
			out.append([Rect2(x0, y, col_w, ROW_H), "gpet:offensive"])
			out.append([Rect2(x0, y + ROW_H, col_w, ROW_H), "gpet:defensive"])
			y += ROW_H * 2.0 + 6.0
			out.append([Rect2(x0, y, (col_w - 8.0) * 0.5, 32.0), "gpet:attack"])
			out.append([Rect2(x0 + (col_w - 8.0) * 0.5 + 8.0, y, (col_w - 8.0) * 0.5, 32.0), "gpet:follow"])
	return out

func _hit(pos: Vector2) -> String:
	var p: = (pos - _win.position) / k
	for h in _layout():
		if (h[0] as Rect2).has_point(p):
			return str(h[1])
	if p409_tap().has_point(p):
		return "close"
	return "panel"

func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouse or ev is InputEventScreenDrag:
		accept_event()
		return
	if not (ev is InputEventScreenTouch):
		return
	accept_event()
	if ev.pressed:
		if _down_idx != -1:
			return
		_down_idx = ev.index
		_down = _hit(ev.position)
		queue_redraw()
	elif ev.index == _down_idx:
		var h: = _hit(ev.position)
		var was: = _down
		_down = ""
		_down_idx = -1
		queue_redraw()
		if h == was:
			tap(h)

func _target_monster() -> int:
	if root == null or root.get("main") == null:
		return -1
	var m = root.main
	var tid: = int(m.target_id) if m.get("target_id") != null else -1
	if tid < 0 or not (m.get("ents") is Dictionary) or not m.ents.has(tid):
		return -1
	var e = m.ents[tid]
	return tid if str(e.kind) == "monster" and not bool(e.dead) and float(e.hp) > 0.0 else -1

func tap(id: String) -> void :
	match id:
		"close": close()
		"pet.dismiss":
			_dismissed_at = Time.get_ticks_msec()
			_send("pet.dismiss", {})
		"gpet.dismiss":
			if not bool(gpet.get("dead", false)):
				_dismissed_at = Time.get_ticks_msec()
				_send("gpet.dismiss", {})
		"set:grab": update_settings({"grab": not bool(settings.grab)})
		"set:scope:own": update_settings({"scope": "own"})
		"set:scope:all": update_settings({"scope": "all"})
		"set:gold": update_settings({"gold": not bool(settings.gold)})
		"set:equipment": update_settings({"equipment": not bool(settings.equipment)})
		"set:other": update_settings({"other": not bool(settings.other)})
		"set:filter:all", "set:filter:stones", "set:filter:gold", "set:filter:items", "set:filter:sos", "set:filter:elixirs":
			p208_set_filter(id.substr(11))
		_ when id.begins_with("set:type:") or id.begins_with("set:types:"):
			p365_tap(id)
		"gpet:offensive":
			if not bool(gpet.get("dead", false)):
				_send("gpet.command", {"op": "mode", "mode": "offensive"})
		"gpet:defensive":
			if not bool(gpet.get("dead", false)):
				_send("gpet.command", {"op": "mode", "mode": "defensive"})
		"gpet:attack":
			var tid: = _target_monster()
			if tid >= 0 and not bool(gpet.get("dead", false)):
				_send("gpet.command", {"op": "attack", "targetId": tid})
		"gpet:follow":
			if not bool(gpet.get("dead", false)):
				_send("gpet.command", {"op": "follow"})
		"p20q:dead", "p20q:starving", "p20q:ready":
			_p20q_fix(id.substr(5))

func _unhandled_key_input(ev: InputEvent) -> void :
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	if visible and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
	elif ev.keycode == KEY_P and root != null and root.get("top") != null and root.top.visible:
		toggle("pet")
		get_viewport().set_input_as_handled()


func _t(pos: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(self, _win.position + pos * k, s, size * k, col, weight, align, width * k if width > 0.0 else -1.0)

func _box(r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0)) -> void :
	UiTheme.rrect(self, Rect2(_win.position + r.position * k, r.size * k), radius * k, fill, border, maxf(1.0, 0.5 * k) if border.a > 0.0 else 0.0)

func _btn(r: Rect2, id: String, label: String, enabled: = true, primary: = false) -> void :
	var dn: = _down == id
	var fill: = Color(0.24, 0.245, 0.26) if dn else Color(0.16, 0.165, 0.18)
	var border: = Color(1, 1, 1, 0.55)
	var tc: = UiTheme.TEXT
	if primary:
		fill = Color(1, 1, 1) if dn else Color(0.88, 0.885, 0.9)
		border = Color(1, 1, 1, 0.95)
		tc = Color(0.06, 0.065, 0.075)
	if not enabled:
		fill.a *= 0.45;border.a *= 0.4;tc = UiTheme.TEXT_OFF
	if load("res://scripts/ui/orig_skin.gd").button(self, Rect2(_win.position + r.position * k, r.size * k), label, 
			"disable" if not enabled else ("press" if dn else ""), 12.0 * k):
		return
	_box(r, 4.0, fill, border)
	_t(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 12.0 * 0.36), label, 12.0, tc, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _group_title(x: float, y: float, s: String) -> void :
	_t(Vector2(x, y + 14.0), s, 11.0, UiTheme.TEXT_DIM, 700)


func _field(r: Rect2, id: String, label: String, on: bool, radio: bool, enabled: = true) -> void :
	if _down == id:
		_box(r, 4.0, Color(1, 1, 1, 0.08))
	_box(Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1.0), 0.0, Color(1, 1, 1, 0.08))
	var tc: = UiTheme.TEXT if enabled else UiTheme.TEXT_OFF
	_t(Vector2(r.position.x + 8.0, r.position.y + r.size.y * 0.5 + 12.0 * 0.36), label, 12.0, tc, 400)
	var c: = _win.position + Vector2(r.end.x - 22.0, r.position.y + r.size.y * 0.5) * k
	var cb: Texture2D = load("res://scripts/ui/orig_skin.gd").tex("orig2/com_checkbutton_" + ("on" if on else "off"))
	if cb != null:
		var cbs: = 18.0 * k
		draw_texture_rect(cb, Rect2(c - Vector2(cbs, cbs) * 0.5, Vector2(cbs, cbs)), false, Color(1, 1, 1, 1.0 if enabled else 0.4))
		return
	if radio:
		draw_arc(c, 8.0 * k, 0, TAU, 32, Color(1, 1, 1, 0.8 if enabled else 0.3), 1.5 * k, true)
		if on:
			draw_circle(c, 4.5 * k, Color(1, 1, 1, 1.0 if enabled else 0.4))
	else:

		var tr: = Rect2(c - Vector2(17, 9) * k, Vector2(34, 18) * k)
		UiTheme.rrect(self, tr, 9.0 * k, Color(1, 1, 1, 0.55) if on else Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.5), k * 0.5)
		var kc: = Vector2(tr.end.x - 9.0 * k, c.y) if on else Vector2(tr.position.x + 9.0 * k, c.y)
		draw_circle(kc, 7.0 * k, Color.WHITE if on else Color(0.72, 0.73, 0.76))

func _bar(r: Rect2, v: float, mx: float, a: Color, label: String) -> void :
	_box(r, 3.0, Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.2))
	var f: = clampf(v / maxf(1.0, mx), 0.0, 1.0)
	if f > 0.0:
		_box(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2.0) * f, r.size.y - 2.0)), 2.0, a)
	_t(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 9.0 * 0.36), label, 9.0, Color.WHITE, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _draw() -> void :
	if not visible:
		return
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), SHIELD)
	var w: = _win.size.x / k
	load("res://scripts/ui/hd_ui.gd").panel_bg(self, _win, k)
	_t(Vector2(14.0, TITLE_H * 0.5 + 15.0 * 0.36), "Pet" if page == "pet" else "Growth Pet", 15.0, UiTheme.TEXT, 700)
	var cr: = close_rect()
	var OSk = load("res://scripts/ui/orig_skin.gd")
	var cs: = minf(cr.size.x, cr.size.y) * 0.62
	if not OSk.art_button(self, Rect2(_win.position + (cr.get_center() - Vector2(cs, cs) * 0.5) * k, Vector2(cs, cs) * k), "common/com_windowclose", _down == "close"):
		if _down == "close":
			_box(cr, 6.0, Color(1, 1, 1, 0.1))
		_t(Vector2(cr.position.x, cr.position.y + cr.size.y * 0.5 + 15.0 * 0.36), "✕", 15.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
	if OSk.p409_debug:
		var p409_t: = p409_tap()
		OSk.dash_rect(self, Rect2(_win.position + p409_t.position * k, p409_t.size * k), k)
	_box(Rect2(14.0, TITLE_H, w - 28.0, 1.0), 0.0, Color(1, 1, 1, 0.14))
	if page == "pet":
		_draw_pet(w)
	else:
		_draw_gpet(w)

func _status(x: float, y: float, col_w: float, icon: Texture2D, name: String, name_tail: String, sub: String, sub_col: Color) -> void :
	_box(Rect2(x, y, col_w, 50.0), 6.0, Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.12))
	var ic: = _win.position + Vector2(x + 8.0, y + 8.0) * k
	UiTheme.rrect(self, Rect2(ic, Vector2(34, 34) * k), 4.0 * k, Color(0.1, 0.1, 0.12), Color(1, 1, 1, 0.3), k * 0.5)
	if icon:
		draw_texture_rect(icon, Rect2(ic + Vector2(1, 1) * k, Vector2(32, 32) * k), false)
	_t(Vector2(x + 50.0, y + 20.0), name, 13.0, UiTheme.TEXT, 700)
	if name_tail != "":
		_t(Vector2(x + 50.0 + UiTheme.text_w(name, 13.0 * k, 700) / k + 5.0, y + 20.0), name_tail, 11.0, UiTheme.TEXT_DIM, 700)
	_t(Vector2(x + 50.0, y + 38.0), sub, 11.0, sub_col, 400)

func _draw_pet(w: float) -> void :
	var col_w: = (w - 14.0 * 2.0 - 16.0) * 0.5
	var x0: = 14.0
	var x1: = x0 + col_w + 16.0
	var y: = TITLE_H + 6.0
	if pet_active():
		var left: = float(pet.get("expiresAt", 0)) - _now_ms() if pet.get("expiresAt") != null else 0.0
		_status(x0, y, col_w, _icon("sro_" + str(pet.petId)), pet_name(), "", 
			"Rental: %s" % (fmt_dur(left) if pet.get("expiresAt") != null else "—"), UiTheme.TEXT_DIM)
		_btn(Rect2(x0 + col_w - 120.0, y + 9.0, 112.0, 32.0), "pet.dismiss", "DISMISS PET")
	else:
		_box(Rect2(x0, y, col_w, 50.0), 6.0, Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.12))
		_t(Vector2(x0 + 10.0, y + 25.0 + 11.0 * 0.36), "No pet summoned — right-click a summon scroll in your bag.", 11.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_LEFT, col_w - 20.0)
	y += 60.0
	_group_title(x0, y, "Grab function")
	y += 20.0
	_field(Rect2(x0, y, col_w, ROW_H), "set:grab", "Auto-grab nearby drops", bool(settings.grab), false)
	y += ROW_H + 10.0
	_group_title(x0, y, "Target grab authority")
	y += 20.0
	_field(Rect2(x0, y, col_w, ROW_H), "set:scope:own", "Grab only my items", str(settings.scope) == "own", true)
	_field(Rect2(x0, y + ROW_H, col_w, ROW_H), "set:scope:all", "Grab all items (unowned too)", str(settings.scope) == "all", true)
	var yr: = TITLE_H + 6.0
	_group_title(x1, yr, "Target item")
	yr += 20.0
	p365_draw(x1, yr, col_w)

func _draw_gpet(w: float) -> void :
	var col_w: = (w - 14.0 * 2.0 - 16.0) * 0.5
	var x0: = 14.0
	var x1: = x0 + col_w + 16.0
	var y: = TITLE_H + 6.0
	var lvd: = _glevel()
	if not gpet_active() or lvd.is_empty():
		if _p20q_state() == "ready":
			_p20q_draw(x0, col_w, "ready")
			return
		_box(Rect2(x0, y, col_w, 50.0), 6.0, Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.12))
		_t(Vector2(x0 + 10.0, y + 25.0 + 11.0 * 0.36), "No pet summoned — right-click a flute in your bag.", 11.0, UiTheme.TEXT_DIM, 400)
		return
	var dead: = bool(gpet.get("dead", false))
	var lv: = int(gpet.get("level", 1) if gpet.get("level") != null else 1)
	var ik = _gdef().get("icon")
	_status(x0, y, col_w, _icon(str(ik)) if ik != null else null, str(lvd.get("name", "")), "Lv %d" % lv, 
		"Dead" if dead else str(_gdef().get("name", "")), UiTheme.RED_WARN if dead else UiTheme.TEXT_DIM)
	_btn(Rect2(x0 + col_w - 120.0, y + 9.0, 112.0, 32.0), "gpet.dismiss", "Unsummon", not dead)
	y += 60.0
	var bars: = [["HP", float(gpet.get("hp", 0) if gpet.get("hp") != null else 0), float(gpet.get("maxHp", 1) if gpet.get("maxHp") != null else 1), UiTheme.HP_A.lerp(UiTheme.HP_B, 0.4)], 
		["HGP", float(gpet.get("hgp", 0) if gpet.get("hgp") != null else 0), float(gpet.get("hgpMax", 1) if gpet.get("hgpMax") != null else 1), HGP]]
	for b in bars:
		_t(Vector2(x0, y + 11.0 + 10.0 * 0.36), str(b[0]), 10.0, UiTheme.TEXT_DIM, 700)
		_bar(Rect2(x0 + 36.0, y + 3.0, col_w - 36.0, 16.0), b[1], b[2], b[3], "%d / %d" % [int(b[1]), int(b[2])])
		y += 22.0
	var xtn = gpet.get("xpToNext")
	var xpv: = float(gpet.get("xp", 0) if gpet.get("xp") != null else 0)
	_t(Vector2(x0, y + 11.0 + 10.0 * 0.36), "XP", 10.0, UiTheme.TEXT_DIM, 700)
	_bar(Rect2(x0 + 36.0, y + 3.0, col_w - 36.0, 16.0), 1.0 if xtn == null else xpv, 1.0 if xtn == null else float(xtn), XP, 
		"MAX" if xtn == null else "%d / %d" % [int(xpv), int(xtn)])
	y += 22.0 + 10.0
	_group_title(x0, y, "Commands")
	y += 20.0
	var off: = str(gpet.get("mode", "")) == "offensive"
	_field(Rect2(x0, y, col_w, ROW_H), "gpet:offensive", "Offensive (attacks your target)", off, true, not dead)
	_field(Rect2(x0, y + ROW_H, col_w, ROW_H), "gpet:defensive", "Defensive (only fights back when attacked)", not off, true, not dead)
	y += ROW_H * 2.0 + 6.0
	var can_attack: = not dead and _target_monster() >= 0
	var bw: = (col_w - 8.0) * 0.5
	_btn(Rect2(x0, y, bw, 32.0), "gpet:attack", "Attack", can_attack)
	_btn(Rect2(x0 + bw + 8.0, y, bw, 32.0), "gpet:follow", "Follow", not dead)
	y += 32.0 + 14.0
	_t(Vector2(x0, y), "click: order · drag to hotbar to bind" if can_attack or dead else "Select a living monster first", 10.0, UiTheme.TEXT_OFF, 400)

	var low: = float(gpet.get("hgp", 0) if gpet.get("hgp") != null else 0) <= 3000.0
	var hv: = func(v) -> String: return str(int(v) / 2 if low else int(v))
	var yr: = TITLE_H + 6.0
	var p20q_st: = _p20q_state()
	if p20q_st != "":
		_p20q_draw(x1, col_w, p20q_st)
		yr += P20Q_BLOCK_H + 8.0
	_group_title(x1, yr, "Combat stats")
	yr += 22.0
	var amin: = int(lvd.get("attackMin", 0))
	var amax: = int(lvd.get("attackMax", 0))
	var rows: = [["Attack", "%d – %d" % [amin >> 1 if low else amin, amax >> 1 if low else amax]], 
		["Phys. defense", hv.call(lvd.get("physDef", 0))], ["Mag. defense", hv.call(lvd.get("magDef", 0))], 
		["Hit ratio", hv.call(lvd.get("hitRatio", 0))], ["Parry ratio", hv.call(lvd.get("parryRatio", 0))]]
	for r in rows:
		_box(Rect2(x1, yr, col_w, 26.0), 0.0, Color(1, 1, 1, 0.03))
		_t(Vector2(x1 + 8.0, yr + 13.0 + 11.0 * 0.36), str(r[0]), 11.0, UiTheme.TEXT_DIM, 400)
		_t(Vector2(x1, yr + 13.0 + 11.0 * 0.36), str(r[1]), 11.0, UiTheme.RED_WARN if low else UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_RIGHT, col_w - 8.0)
		yr += 28.0
	if low:
		_t(Vector2(x1, yr + 14.0), "Starving — combat stats halved. Feed your pet!", 11.0, UiTheme.RED_WARN, 700)


const P20Q_STARVE: = 3000.0
const P20Q_BLOCK_H: = 84.0
const P20Q_GRASS: = "pet_revival_grass"
const P20Q_HGP: = "pet_hgp_potion_01"

func _p20q_bag() -> Array:
	var inv = root.get("inventory") if root != null else null
	return inv.bag if inv != null and inv.get("bag") is Array else []

func _p20q_slot(pred: Callable) -> int:
	var b: = _p20q_bag()
	for i in b.size():
		var st = b[i]
		if st is Dictionary and st.get("itemId") != null and pred.call(str(st.itemId)):
			return i
	return -1

func _p20q_count(pred: Callable) -> int:
	var n: = 0
	for st in _p20q_bag():
		if st is Dictionary and st.get("itemId") != null and pred.call(str(st.itemId)):
			n += int(st.get("qty", 1))
	return n

static func _p20q_is_grass(id: String) -> bool:
	return id == P20Q_GRASS

static func _p20q_is_hgp(id: String) -> bool:
	return id.begins_with("pet_hgp_")

static func _p20q_is_flute(id: String) -> bool:
	return id.ends_with("_flute")


func _p20q_state() -> String:
	if p212_gpet_dead():
		return "dead"
	if gpet_active():
		if bool(gpet.get("dead", false)):
			return "dead"
		if float(gpet.get("hgp", 0) if gpet.get("hgp") != null else 0) <= P20Q_STARVE:
			return "starving"
		return ""
	return "ready" if _p20q_slot(_p20q_is_flute) >= 0 else ""

func _p20q_btn_rect(x: float, col_w: float) -> Rect2:
	return Rect2(x + 10.0, TITLE_H + 6.0 + 42.0, col_w - 20.0, 34.0)

func _p20q_info(st: String) -> Array:
	match st:
		"dead":
			var n: = _p20q_count(_p20q_is_grass)
			return ["DEAD", UiTheme.RED_WARN, "Use Grass of life (%d)" % n if n > 0 else "No Grass of life in your bag", n > 0]
		"starving":
			var n2: = _p20q_count(_p20q_is_hgp)
			return ["STARVING", UiTheme.RED_WARN, "Feed HGP potion (%d)" % n2 if n2 > 0 else "No HGP potion in your bag", n2 > 0]
		"ready":
			return ["READY", UiTheme.TEXT, "Summon", true]
	return ["", UiTheme.TEXT, "", false]

func _p20q_draw(x: float, col_w: float, st: String) -> void :
	var y: = TITLE_H + 6.0
	var inf: = _p20q_info(st)
	_box(Rect2(x, y, col_w, P20Q_BLOCK_H), 6.0, Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.18))
	_t(Vector2(x, y + 28.0), str(inf[0]), 22.0, inf[1], 800, HORIZONTAL_ALIGNMENT_CENTER, col_w)
	_btn(_p20q_btn_rect(x, col_w), "p20q:" + st, str(inf[2]), bool(inf[3]), true)

func _p20q_fix(st: String) -> void :
	match st:
		"dead":
			var i: = _p20q_slot(_p20q_is_grass)
			if i >= 0:
				var p212_msg: = {"bagSlot": i, "petTarget": "growth"}
				var p212_fs: = p212_dead_flute()
				if p212_fs < 0 and gpet.get("bagSlot") != null:
					p212_fs = int(gpet.bagSlot)
				if p212_fs >= 0:
					p212_msg["petSlot"] = p212_fs
				_send("inv.use", p212_msg)
		"starving":
			var i2: = _p20q_slot(_p20q_is_hgp)
			if i2 >= 0:
				_send("inv.use", {"bagSlot": i2, "petTarget": "growth"})
		"ready":
			var i3: = _p20q_slot(_p20q_is_flute)
			if i3 >= 0:
				_send("gpet.summon", {"bagSlot": i3})




const P208_FILTERS: = [["stones", "Stones only"], ["gold", "Gold only"], ["items", "Items only"], ["sos", "SoS items only"], 
	["elixirs", "Elixirs only"], ["all", "Other (everything)"]]

func p208_filter() -> String:
	var f: = str(settings.get("filter", "all"))
	return f if f in ["stones", "gold", "items", "sos", "elixirs", "all"] else "all"

func p208_set_filter(f: String) -> void :
	update_settings({"filter": f, "gold": f in ["all", "gold"], "equipment": f in ["all", "items", "sos"], "other": f in ["all", "stones", "elixirs"]})


func p208_mini_y() -> float:
	var pf: = load("res://scripts/ui/player_frame_orig.gd")
	return 6.0 + pf.MP_R.end.y * pf.CSS_SCALE + 5.0





var p212_last_gpet: = {}

func p212_gpet_merge(d: Dictionary) -> Dictionary:
	var g: = d.duplicate()
	if bool(g.get("active", false)) and g.get("petId") != null:
		p212_last_gpet = g.duplicate()
	elif bool(g.get("dead", false)) and g.get("petId") == null and not p212_last_gpet.is_empty():
		for kk in ["petId", "level", "maxHp", "bagSlot"]:
			if p212_last_gpet.get(kk) != null:
				g[kk] = p212_last_gpet[kk]
		g["hp"] = 0
	return g

func p212_dead_flute() -> int:
	var b: = _p20q_bag()
	for i in b.size():
		var st = b[i]
		if st is Dictionary and str(st.get("itemId", "")).ends_with("_flute") and st.get("rolls") is Dictionary and int(st.rolls.get("petDead", 0)) == 1:
			return i
	return -1

func p212_gpet_dead() -> bool:
	if bool(gpet.get("active", false)) and not bool(gpet.get("dead", false)):
		return false
	if bool(gpet.get("dead", false)) and not _gdef().is_empty():
		return true
	var fi: = p212_dead_flute()
	if bool(gpet.get("active", false)) or fi < 0:
		return false
	if gpet.get("petId") == null:
		gpet["petId"] = str(_p20q_bag()[fi].itemId).trim_suffix("_flute")
	gpet["dead"] = true
	return not _gdef().is_empty()



const P214_FILTERS: = ["all", "stones", "gold", "items", "sos", "elixirs", "other"]






const P365_SERVER_ONLY: = true
const P365_TYPES: = [["gold", "Gold"], ["potions", "Potions"], ["stones", "Alchemy stones"], ["elixirs", "Elixirs"], 
	["items", "Equipment"], ["sos", "SoS items"], ["pet_items", "Pet items"], ["other", "Other items"]]
const P365_ROW_H: = 30.0

static func p365_ids() -> Array:
	var a: Array = []
	for t in P365_TYPES:
		a.append(str(t[0]))
	return a


static func p365_fix(out: Dictionary, src: Dictionary) -> Dictionary:
	var ids: = p365_ids()
	var raw = src.get("filters")
	var want: Array = []
	if raw is Array:
		want = ids.duplicate() if "all" in raw else raw
	else:
		var f: = str(src.get("filter", "all"))
		want = ids.duplicate() if f == "all" or not (f in ids) else [f]
	var l: Array = []
	for i in ids:
		if i in want:
			l.append(i)
	out["filters"] = l
	if l.size() == ids.size() or l.is_empty():
		out["filter"] = "all"
	else:
		out["filter"] = "other"
		for i in l:
			if i in P214_FILTERS:
				out["filter"] = i
				break
	out["gold"] = "gold" in l
	out["equipment"] = "items" in l or "sos" in l
	out["other"] = "potions" in l or "stones" in l or "elixirs" in l or "other" in l
	return out

func p365_on(i: String) -> bool:
	return i in (settings.get("filters", []) as Array)

func p365_tap(id: String) -> void :
	var l: Array = (settings.get("filters", []) as Array).duplicate()
	if id == "set:types:all":
		l = p365_ids()
	elif id == "set:types:none":
		l = []
	else:
		var t: = id.substr(9)
		if not (t in p365_ids()):
			return
		if t in l:
			l.erase(t)
		else:
			l.append(t)
	update_settings({"filters": l})

func p365_rows(x1: float, yr: float, col_w: float) -> Array:
	var out: Array = []
	for i in P365_TYPES.size():
		out.append([Rect2(x1, yr + i * P365_ROW_H, col_w, P365_ROW_H), "set:type:" + str(P365_TYPES[i][0])])
	var yb: = yr + P365_TYPES.size() * P365_ROW_H + 6.0
	var hw: = (col_w - 8.0) * 0.5
	out.append([Rect2(x1, yb, hw, 28.0), "set:types:all"])
	out.append([Rect2(x1 + hw + 8.0, yb, hw, 28.0), "set:types:none"])
	return out

func p365_draw(x1: float, yr: float, col_w: float) -> void :
	for i in P365_TYPES.size():
		var tid: = str(P365_TYPES[i][0])
		_field(Rect2(x1, yr + i * P365_ROW_H, col_w, P365_ROW_H), "set:type:" + tid, str(P365_TYPES[i][1]), p365_on(tid), false)
	var yb: = yr + P365_TYPES.size() * P365_ROW_H + 6.0
	var hw: = (col_w - 8.0) * 0.5
	var n: = (settings.get("filters", []) as Array).size()
	for b in [[Rect2(x1, yb, hw, 28.0), "set:types:all", "All on", n == P365_TYPES.size()], 
			[Rect2(x1 + hw + 8.0, yb, hw, 28.0), "set:types:none", "All off", n == 0]]:
		var r: Rect2 = b[0]
		_box(r, 5.0, Color(1, 1, 1, 0.14 if _down == str(b[1]) else 0.06), Color(1, 1, 1, 0.3 if bool(b[3]) else 0.15))
		_t(Vector2(r.position.x + 8.0, r.position.y + r.size.y * 0.5 + 12.0 * 0.36), str(b[2]), 12.0, UiTheme.TEXT if not bool(b[3]) else UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 16.0)




const P409_OS: = preload("res://scripts/ui/orig_skin.gd")
func p409_tap() -> Rect2:
	var cr: = close_rect()
	var cs: = minf(cr.size.x, cr.size.y) * 0.62
	return P409_OS.close_tap(Rect2(cr.get_center() - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), 1.0)


func p_is_transport_state(d) -> bool:
	if not (d is Dictionary):
		return false
	var pid: = str(d.get("petId", d.get("modelKey", ""))).to_upper()
	if pid.begins_with("COS_T_") or pid.contains("WHITEELEPHANT"):
		return true
	var tc = load("res://scripts/trade/trade_client.gd").instance
	var tp = tc.cargo.get("transport", {}) if tc != null else {}
	return tp is Dictionary and tp.get("id") != null and d.get("entityId") != null and int(d.entityId) == int(tp.id)
