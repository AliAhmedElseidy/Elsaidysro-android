extends Node















const COLOURS: = ["blue", "red", "white", "yellow", "gray"]
const SWITCH_CD_MS: = 5000
const MARK_Y: = 3.3
const MARK_W: = 1.35

static var instance = null

var main: Node
var on: = false
var colour: = ""
var switch_locked: = false
var channel_ok: = true
var colours: Array = COLOURS.duplicate()
var bar: = {}
var last_reason: = ""
var cooldown_until_ms: = 0
var _pending_at_ms: = -100000
var revive_options: Array = []
var capes: = {}
# Phase 32: Open-World PK & Karma state (synced strictly from server pvp.pk.* frames)
var pk_mode: = false
var pk_murderer: = false
var pk_daily: = 0
var pk_total: = 0
var pk_penalty: = 0
var pk_forfeit: = 0
var pk_min_level: = 20
var pk_switch_locked: = false
var pk_channel_ok: = true
var pk_reset_day: = ""
var pk_cooldown_until_ms: = 0
var pk_last_reason: = ""
var _pk_pending_at_ms: = -100000
var pk_states: = {}
var ui_lang: = "en"
var ui_tab: = "cape"
const PREFS_PATH: = "user://pvp_ui_prefs.cfg"
var _marks: = {}
var _mats: = {}
var _layer: CanvasLayer
var _ov: Control
var _timer: Timer
var _bar_timer: Timer

signal changed

func setup(m: Node) -> void :
	main = m
	name = "PvpCape"
	instance = self
	_load_prefs()
	Net.frame.connect(_on_frame)
	_layer = CanvasLayer.new()
	_layer.layer = 4
	add_child(_layer)
	_ov = Control.new()
	_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ov.draw.connect(_draw_top_bar)
	_layer.add_child(_ov)
	_timer = Timer.new()
	_timer.wait_time = 0.5
	_timer.timeout.connect(_reattach)
	add_child(_timer)
	_bar_timer = Timer.new()
	_bar_timer.wait_time = 0.05
	_bar_timer.timeout.connect(_bar_tick)
	add_child(_bar_timer)

static func norm(c) -> String:
	return str(c).strip_edges().to_lower()


static func art_key(c) -> String:
	var s: = str(c).strip_edges().to_lower()
	return "gray" if s in ["black", "grey", "gray"] else s

func _self_id() -> int:
	return int(main.self_id) if main != null and main.get("self_id") != null else -1


func _on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	if t.begins_with("pvp.") and not (t in ["pvp.cape.state", "pvp.cape", "pvp.cape.bar", "pvp.cape.revive", "pvp.pk.state", "pvp.pk.snapshot", "pvp.pk.update"]):
		print("JOBSRO pvp frame %s %s" % [t, JSON.stringify(d).left(300)])
	match t:
		"zone.init":
			_clear_marks()
			capes.clear()
			pk_states.clear()
			bar = {}
			revive_options = []
			Net.send("pvp.cape.state", {})
			Net.send("pvp.pk.state", {})
		"pvp.cape.state":
			on = bool(d.get("on", false))
			colour = norm(d.get("colour", "")) if d.get("colour") != null else ""
			switch_locked = bool(d.get("switchLocked", false))
			channel_ok = bool(d.get("channelOk", true))
			if d.get("colours") is Array and not (d.colours as Array).is_empty():
				colours = (d.colours as Array).map( func(x): return norm(x))
			if d.get("bar") is Dictionary and not (d.bar as Dictionary).is_empty():
				_bar_start(d.bar)
			elif d.has("bar") and d.get("bar") == null:
				bar = {}
			if d.get("removed") != null:
				last_reason = str(d.removed)
			var sid: = _self_id()
			if sid >= 0:
				_set_cape(sid, on, colour)
			print("JOBSRO pvp.cape.state on %s colour %s locked %s channelOk %s colours %s" % [on, colour, switch_locked, channel_ok, JSON.stringify(d.get("colours"))])
			changed.emit()
		"pvp.cape":
			var id: = int(d.get("id", -1))
			if id >= 0:
				_set_cape(id, bool(d.get("on", false)), norm(d.get("colour", "")))
				if id == _self_id():
					on = bool(d.get("on", false))
					colour = norm(d.get("colour", "")) if on else ""
					cooldown_until_ms = Time.get_ticks_msec() + SWITCH_CD_MS
					last_reason = ""
					changed.emit()
		"pvp.cape.snapshot", "pvp.capes":
			for x in d.get("capes", d.get("list", [])):
				if x is Dictionary and x.get("id") != null:
					_set_cape(int(x.id), bool(x.get("on", true)), norm(x.get("colour", "")))
		"pvp.pk.state":
			_apply_self_pk(d)
			changed.emit()
		"pvp.pk.snapshot":
			pk_states.clear()
			for x in d.get("pk", []):
				if x is Dictionary and x.get("id") != null:
					_set_pk_entry(int(x.id), x)
			changed.emit()
		"pvp.pk.update":
			var pkid: = int(d.get("id", -1))
			if pkid >= 0:
				_set_pk_entry(pkid, d)
				if pkid == _self_id():
					var prev_mode: = pk_mode
					_apply_self_pk(d)
					if pk_mode != prev_mode:
						pk_cooldown_until_ms = Time.get_ticks_msec() + SWITCH_CD_MS
					pk_last_reason = ""
				changed.emit()
		"pvp.cape.bar":
			var st: = str(d.get("state", ""))
			if st == "start":
				_bar_start(d)
			else:
				if st == "cancel":
					last_reason = str(d.get("reason", ""))
					print("JOBSRO pvp.cape.bar cancel %s" % last_reason)
				elif st == "done":
					last_reason = ""
					cooldown_until_ms = Time.get_ticks_msec() + SWITCH_CD_MS
				bar = {}
				_bar_timer.stop()
				_ov.queue_redraw()
			changed.emit()
		"err":
			var key: = str(d.get("key", ""))
			var code: = str(d.get("code", ""))
			var recent_cape: = Time.get_ticks_msec() - _pending_at_ms < 4000
			var recent_pk: = Time.get_ticks_msec() - _pk_pending_at_ms < 4000
			if key.begins_with("err.pvp.") or key == "err.autowalk.murderer" or ((recent_cape or recent_pk) and (key == "err.ERR_COOLDOWN" or code == "ERR_COOLDOWN")):
				var txt: = tr_key(key, code, d.get("params", {}))
				if recent_pk or key in ["err.pvp.level", "err.pvp.target_protected", "err.pvp.town", "err.pvp.in_combat", "err.pvp.rearm_wait", "err.pvp.disabled", "err.pvp.murderer_portal", "err.pvp.murderer_stall", "err.pvp.murderer_transport", "err.autowalk.murderer"]:
					pk_last_reason = txt
				if recent_cape or key.begins_with("err.pvp.cape_") or key == "err.ERR_COOLDOWN" or code == "ERR_COOLDOWN":
					last_reason = txt
				changed.emit()
		"pvp.cape.revive":
			revive_options = d.get("options", ["here", "town"]) if d.get("options") is Array else ["here", "town"]
			changed.emit()
		"revive.result":
			var rid: = int(d.get("id", _self_id())) if d.get("id") != null else _self_id()
			if rid == _self_id():
				revive_options = []
				changed.emit()

func _bar_start(b: Dictionary) -> void :
	bar = {"action": str(b.get("action", "")), "colour": norm(b.get("colour", "")), 
		"startsAt": float(b.get("startsAt", Net.server_now())), "endsAt": float(b.get("endsAt", Net.server_now() + 5000.0))}
	_bar_timer.start()
	_ov.queue_redraw()

func bar_frac() -> float:
	if bar.is_empty():
		return 0.0
	var a: = float(bar.startsAt)
	var b: = float(bar.endsAt)
	return clampf((Net.server_now() - a) / maxf(1.0, b - a), 0.0, 1.0)

func _bar_tick() -> void :
	if bar.is_empty():
		_bar_timer.stop()
	_ov.queue_redraw()
	changed.emit()


func cooldown_left_s() -> float:
	return maxf(0.0, float(cooldown_until_ms - Time.get_ticks_msec()) / 1000.0)

func turn_on(c: String) -> void :
	_pending_at_ms = Time.get_ticks_msec()
	last_reason = ""
	Net.send("pvp.cape.on", {"colour": art_key(c)})

func turn_off() -> void :
	_pending_at_ms = Time.get_ticks_msec()
	last_reason = ""
	Net.send("pvp.cape.off", {})

func cancel_bar() -> void :

	if bar.is_empty():
		return
	_pending_at_ms = Time.get_ticks_msec()
	if str(bar.get("action", "")) == "on":
		Net.send("pvp.cape.off", {})
	else:
		Net.send("pvp.cape.on", {"colour": art_key(colour)})

func revive(choice: String) -> void :
	Net.send("pvp.cape.revive", {"choice": choice})
	revive_options = []
	changed.emit()

# --- Phase 32: Open-World PK & Karma client state helpers (no server rule duplication) ---

func _set_pk_entry(id: int, d: Dictionary) -> void :
	var m: = bool(d.get("pkMode", false))
	var mur: = bool(d.get("murderer", int(d.get("penaltyPoint", 0)) > 0))
	if m or mur:
		pk_states[id] = {
			"pkMode": m,
			"murderer": mur,
			"penaltyPoint": int(d.get("penaltyPoint", 0)),
			"dailyPk": int(d.get("dailyPk", 0)),
			"totalPk": int(d.get("totalPk", 0)),
		}
	else:
		pk_states.erase(id)

func _apply_self_pk(d: Dictionary) -> void :
	if d.has("pkMode"):
		pk_mode = bool(d.get("pkMode", false))
	if d.has("penaltyPoint"):
		pk_penalty = int(d.get("penaltyPoint", 0))
	if d.has("murderer"):
		pk_murderer = bool(d.get("murderer", pk_penalty > 0))
	else:
		pk_murderer = pk_penalty > 0
	if d.has("dailyPk"):
		pk_daily = int(d.get("dailyPk", 0))
	if d.has("totalPk"):
		pk_total = int(d.get("totalPk", 0))
	if d.has("penaltyForfeit"):
		pk_forfeit = int(d.get("penaltyForfeit", 0))
	if d.has("minLevel"):
		pk_min_level = int(d.get("minLevel", 20))
	if d.has("switchLocked"):
		pk_switch_locked = bool(d.get("switchLocked", false))
	if d.has("channelOk"):
		pk_channel_ok = bool(d.get("channelOk", true))
	if d.has("dailyResetDay"):
		pk_reset_day = str(d.get("dailyResetDay", ""))
	var sid: = _self_id()
	if sid >= 0:
		_set_pk_entry(sid, {"pkMode": pk_mode, "murderer": pk_murderer, "penaltyPoint": pk_penalty, "dailyPk": pk_daily, "totalPk": pk_total})

func is_murderer(id: int) -> bool:
	if id == _self_id():
		return pk_murderer
	var rec = pk_states.get(id)
	return rec is Dictionary and bool(rec.get("murderer", false))

func is_pk_mode(id: int) -> bool:
	if id == _self_id():
		return pk_mode
	var rec = pk_states.get(id)
	return rec is Dictionary and bool(rec.get("pkMode", false))

func pk_cooldown_left_s() -> float:
	return maxf(0.0, float(pk_cooldown_until_ms - Time.get_ticks_msec()) / 1000.0)

func pk_turn_on() -> void :
	_pk_pending_at_ms = Time.get_ticks_msec()
	pk_last_reason = ""
	Net.send("pvp.pk.on", {})

func pk_turn_off() -> void :
	_pk_pending_at_ms = Time.get_ticks_msec()
	pk_last_reason = ""
	Net.send("pvp.pk.off", {})

func pk_refresh() -> void :
	Net.send("pvp.pk.state", {})

func _load_prefs() -> void :
	var cf: = ConfigFile.new()
	if cf.load(PREFS_PATH) == OK:
		var l: = str(cf.get_value("ui", "lang", "en"))
		var tb: = str(cf.get_value("ui", "tab", "cape"))
		ui_lang = "ar" if l == "ar" else "en"
		ui_tab = "pk" if tb == "pk" else "cape"

func _save_prefs() -> void :
	var cf: = ConfigFile.new()
	cf.set_value("ui", "lang", ui_lang)
	cf.set_value("ui", "tab", ui_tab)
	cf.save(PREFS_PATH)

func set_ui_lang(lang: String) -> void :
	var nl: = "ar" if lang == "ar" else "en"
	if nl != ui_lang:
		ui_lang = nl
		_save_prefs()
		changed.emit()

func set_ui_tab(tab: String) -> void :
	var nt: = "pk" if tab == "pk" else "cape"
	if nt != ui_tab:
		ui_tab = nt
		_save_prefs()
		changed.emit()

func tr_key(key: String, code: String = "", _params = {}) -> String:
	var table: Dictionary = TEXTS_AR if ui_lang == "ar" else TEXTS
	if table.has(key):
		return str(table[key])
	if TEXTS.has(key):
		return str(TEXTS[key])
	if key == "err.ERR_COOLDOWN" or code == "ERR_COOLDOWN":
		var ls: = maxf(cooldown_left_s(), pk_cooldown_left_s())
		if ui_lang == "ar":
			return ("انتظر %.1f ثانية قبل التبديل مرة أخرى." % ls) if ls > 0.0 else "انتظر 5 ثوانٍ قبل التبديل مرة أخرى."
		return ("Cooldown active (%.1fs left)." % ls) if ls > 0.0 else "Please wait 5 seconds before switching again."
	return key if key != "" else code



const MARK: = {
	"blue": {"c1": [1, 36, 202], "c2": [115, 109, 254], "c3": [76, 108, 255], "lo": 62, "hi": 255, "a1": 0}, 
	"red": {"c1": [230, 28, 11], "c2": [255, 19, 0], "c3": [248, 101, 89], "lo": 80, "hi": 255, "a1": 0}, 
	"yellow": {"c1": [229, 174, 11], "c2": [245, 151, 9], "c3": [250, 209, 87], "lo": 80, "hi": 255, "a1": 0}, 
	"white": {"c1": [255, 255, 255], "c2": [255, 255, 255], "c3": [255, 255, 255], "lo": 80, "hi": 205, "a1": 0}, 
	"gray": {"c1": [255, 255, 255], "c2": [255, 255, 255], "c3": [255, 255, 255], "lo": 80, "hi": 228, "a1": 1}, 
}

func _mat(c: String) -> ShaderMaterial:
	c = art_key(c)
	if _mats.has(c):
		return _mats[c]
	var d: Dictionary = MARK.get(c, MARK.white)
	var m: = ShaderMaterial.new()
	m.shader = load("res://scripts/pvp_mark.gdshader")
	var sword_p: = "res://assets/ui/pvp/shortsword_gray_02@2x.png"
	var glow_p: = "res://assets/ui/pvp/shortsword_glow_02@2x.png"
	m.set_shader_parameter("t_sword", load(sword_p) if ResourceLoader.exists(sword_p) else null)
	m.set_shader_parameter("t_glow", load(glow_p) if ResourceLoader.exists(glow_p) else null)
	for k in ["c1", "c2", "c3"]:
		var v: Array = d[k]
		m.set_shader_parameter(k, Vector3(float(v[0]), float(v[1]), float(v[2])) / 255.0)
	m.set_shader_parameter("l1_alpha", float(d.a1))
	m.set_shader_parameter("glow_lo", float(d.lo) / 255.0)
	m.set_shader_parameter("glow_hi", float(d.hi) / 255.0)
	m.set_shader_parameter("size", MARK_W)
	m.set_shader_parameter("text_frac", _p22h_text_frac())
	m.set_shader_parameter("linear_out", RenderingServer.get_current_rendering_method() != "gl_compatibility")
	_mats[c] = m
	return m



func _p22h_text_frac() -> float:
	var vp: = get_viewport().get_visible_rect().size if get_viewport() else Vector2(1, 1)
	var dpr: = maxf(1.0, DisplayServer.screen_get_dpi() / 160.0)
	if not (OS.get_name() in ["Android", "iOS"]):
		dpr = 13.0 / 8.0
	var k: = dpr * (vp.y / maxf(1.0, float(DisplayServer.window_get_size().y)))
	return 34.0 * k / maxf(1.0, vp.y)

func _set_cape(id: int, is_on: bool, c: String) -> void :
	if is_on and c != "":
		capes[id] = c
	else:
		capes.erase(id)
	_attach(id)
	if capes.is_empty():
		_timer.stop()
	elif _timer.is_stopped():
		_timer.start()

func _attach(id: int) -> void :
	var e = main.ents.get(id) if main != null else null
	var mk = _marks.get(id)
	if mk != null and ( not is_instance_valid(mk) or e == null or not is_instance_valid(e) or (mk as Node).get_parent() != e):
		if is_instance_valid(mk):
			(mk as Node).queue_free()
		_marks.erase(id)
		mk = null
	if not capes.has(id):
		if mk != null:
			(mk as Node).queue_free()
			_marks.erase(id)
		return
	if e == null or not is_instance_valid(e):
		return
	if mk == null:
		var q: = QuadMesh.new()
		q.size = Vector2(1, 1)
		var mi: = MeshInstance3D.new()
		mi.name = "pvp_mark"
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 8, 4))
		(e as Node).add_child(mi)
		_marks[id] = mi
		mk = mi

	(mk as Node3D).position = Vector3(0, float(e.label_y()) if e.has_method("label_y") else MARK_Y, 0)
	(mk as MeshInstance3D).material_override = _mat(str(capes[id]))

func _reattach() -> void :
	for id in capes.keys():
		var mk = _marks.get(id)
		if mk == null or not is_instance_valid(mk):
			_attach(id)
		else:
			var e = main.ents.get(id)
			if e != null and is_instance_valid(e) and e.has_method("label_y"):
				(mk as Node3D).position.y = float(e.label_y())
	var tf: = _p22h_text_frac()
	for c in _mats:
		(_mats[c] as ShaderMaterial).set_shader_parameter("text_frac", tf)

func _clear_marks() -> void :
	for id in _marks:
		if is_instance_valid(_marks[id]):
			(_marks[id] as Node).queue_free()
	_marks.clear()


func _events_open() -> bool:
	var ur = UiRoot.instance
	if ur == null:
		return false
	var w = (ur.windows as Dictionary).get("event") if ur.get("windows") is Dictionary else null
	return w != null and is_instance_valid(w) and bool(w.visible)

func _draw_top_bar() -> void :
	if bar.is_empty() or _events_open():
		return
	var k: = UiTheme.k(get_viewport())
	var css: = _ov.get_viewport_rect().size / k
	var w: = 180.0
	var x: = (css.x - w) * 0.5
	var y: = 46.0
	var r: = Rect2(x * k, y * k, w * k, 26.0 * k)
	UiTheme.rrect(_ov, r, 6.0 * k, UiTheme.BG, UiTheme.LINE, maxf(1.0, 0.8 * k))
	var lbl: = "PvP Mode on…" if str(bar.get("action", "")) == "on" else "PvP Mode off…"
	UiTheme.text(_ov, Vector2(r.position.x, r.position.y + 11.0 * k), lbl, 10.0 * k, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var br: = Rect2(r.position.x + 8.0 * k, r.position.y + 16.0 * k, (w - 16.0) * k, 5.0 * k)
	UiTheme.rrect(_ov, br, 2.5 * k, Color(1, 1, 1, 0.12))
	UiTheme.rrect(_ov, Rect2(br.position, Vector2(br.size.x * bar_frac(), br.size.y)), 2.5 * k, Color(0.92, 0.92, 0.94))


const TEXTS: = {
	"err.pvp.cape_disabled": "PvP mode is off on this server.", 
	"err.pvp.cape_channel": "PvP mode works on channel 1 only.", 
	"err.pvp.cape_colour": "Pick a colour first.", 
	"err.pvp.cape_already": "PvP mode is already on.", 
	"err.pvp.cape_none": "PvP mode is not on.", 
	"err.pvp.cape_busy": "PvP mode is changing - wait.", 
	"err.pvp.cape_dead": "Not while dead.", 
	"err.pvp.cape_event": "Not during an event.", 
	"err.pvp.cape_no_revive": "No PvP revive to choose.", 
	"err.pvp.cape_required": "Both players need PvP mode.", 
	"err.pvp.cape_target": "That target cannot be attacked.", 
	"err.pvp.cape_team": "Same colour - your team.", 
	"err.pvp.cape_town": "No PvP in town.", 
	"err.pvp.cape_switch": "Remove PvP mode first.", 
	"err.ERR_COOLDOWN": "Please wait 5 seconds before switching PvP cape again.",
	"err.pvp.disabled": "PK/PvP is disabled on this server.",
	"err.pvp.in_combat": "Not while in combat.",
	"err.pvp.level": "Level requirement not met.",
	"err.pvp.target_protected": "Target is protected from PK.",
	"err.pvp.town": "Not allowed in town safe zone.",
	"err.pvp.rearm_wait": "Wait before changing PvP/PK mode again.",
	"err.pvp.murderer_portal": "A murderer cannot use teleports.",
	"err.pvp.murderer_stall": "A murderer cannot open a stall.",
	"err.pvp.murderer_transport": "A murderer cannot use transport.",
	"err.pvp.not_murderer": "That player is not a murderer.",
	"err.autowalk.murderer": "Murderers cannot use auto walk.",
	"sys.pvp.cape_removed_channel": "PvP mode removed - you changed channel.", 
}

const TEXTS_AR: = {
	"err.pvp.cape_disabled": "وضع PvP معطّل على هذا السيرفر.",
	"err.pvp.cape_channel": "يعمل وضع PvP/PK في القناة 1 فقط.",
	"err.pvp.cape_colour": "اختر لونًا أولًا.",
	"err.pvp.cape_already": "وضع PvP مفعّل بالفعل.",
	"err.pvp.cape_none": "وضع PvP غير مفعّل.",
	"err.pvp.cape_busy": "لا يمكن التبديل الآن — انتظر.",
	"err.pvp.cape_dead": "لا يمكنك ذلك أثناء الموت.",
	"err.pvp.cape_event": "لا يمكن التبديل أثناء فعالية أو مبارزة.",
	"err.pvp.cape_no_revive": "لا يوجد إنعاش PvP متاح.",
	"err.pvp.cape_required": "كلا اللاعبَين يحتاجان تفعيل PvP أو PK.",
	"err.pvp.cape_target": "لا يمكن مهاجمة هذا الهدف.",
	"err.pvp.cape_team": "نفس اللون — زميلك في الفريق.",
	"err.pvp.cape_town": "ممنوع القتال داخل المدينة.",
	"err.pvp.cape_switch": "أطفئ وضع PvP/Cape أولًا.",
	"err.ERR_COOLDOWN": "انتظر 5 ثوانٍ قبل التبديل مرة أخرى.",
	"err.pvp.disabled": "وضع PK/PvP معطّل على السيرفر.",
	"err.pvp.in_combat": "لا يمكن التغيير أثناء القتال.",
	"err.pvp.level": "لم تستوفِ الحد الأدنى للمستوى.",
	"err.pvp.target_protected": "هذا اللاعب محمي من PK.",
	"err.pvp.town": "ممنوع PK داخل منطقة الأمان.",
	"err.pvp.rearm_wait": "انتظر قبل تغيير وضع PvP/PK مجددًا.",
	"err.pvp.murderer_portal": "لا يمكن للقاتل استخدام البوابات أو النقل.",
	"err.pvp.murderer_stall": "لا يمكن للقاتل فتح متجر.",
	"err.pvp.murderer_transport": "لا يمكن للقاتل استخدام مركبة النقل.",
	"err.pvp.not_murderer": "هذا اللاعب ليس قاتلًا (Murderer).",
	"err.autowalk.murderer": "لا يمكن للقاتل استخدام المشي التلقائي.",
	"sys.pvp.cape_removed_channel": "تم إيقاف وضع PvP لتغيير القناة.",
}

static func colour_name(c: String) -> String:
	return {"blue": "Blue", "gray": "Grey", "grey": "Grey", "black": "Black", "red": "Red", "white": "White", "yellow": "Yellow"}.get(str(c).to_lower(), str(c).capitalize())



func hostile(id: int) -> bool:
	if not on or colour == "" or not capes.has(id):
		return false
	if _p22k_in_town(main.get("self_ent")) or _p22k_in_town(main.ents.get(id)):
		return false
	if p68_party(id):
		return false
	var c: = art_key(str(capes[id]))
	return c != art_key(colour)


func _p22k_in_town(e) -> bool:
	if e == null or not is_instance_valid(e) or main == null:
		return false
	return load("res://scripts/town_areas.gd").in_town(str(main.get("zone_id")), float(e.bx), float(e.bz))



func p68_party(id: int) -> bool:
	var ur = main.get("ui_root") if main != null else null
	if ur == null or not (ur.get("party_members") is Array):
		return false
	for pm in ur.party_members:
		if pm is Dictionary and int(pm.get("entityId", -1)) == id:
			return true
	return false
