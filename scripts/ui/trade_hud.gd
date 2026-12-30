extends Control












const OSk: = preload("res://scripts/ui/orig_skin.gd")
const W: = 150.0
const H: = 30.0
const HX: = 44.0
const BW: = 40.0
const BH: = 20.0
const ICONS: = {"trader": "res://assets/icons/trade/cos_t_whiteelephant.png", "drop": "res://assets/icons/trade/icon_trade_timer.png", 
	"thief": "res://assets/icons/trade/cos_t_whiteelephant.png", "result": "res://assets/icons/trade/job_trader.png", 
	"return": "res://assets/icons/trade/cos_t_whiteelephant.png", "share": "res://assets/icons/trade/job_trader.png", 
	"summon": "res://assets/icons/trade/cos_t_whiteelephant.png", "cos": "res://assets/icons/trade/cos_t_whiteelephant.png", "leash": "res://assets/icons/trade/cos_t_whiteelephant.png"}
const RESULT_S: = 8.0

var tc = null
var top = null
var k: = 2.0
var expanded: = false
var _panel: = Rect2()
var _body: = Rect2()
var _btn: = Rect2()
var _btn_id: = ""
var _down: = ""
var _tick: Timer = null
var _tex: = {}
var _result_at: = -1000000000.0

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_viewport().size_changed.connect(queue_redraw)
	_tick = Timer.new()
	_tick.wait_time = 1.0
	_tick.timeout.connect( func(): if _shown() or _result_at > 0.0: queue_redraw())
	add_child(_tick)
	_tick.start()

func bind(client) -> void :
	tc = client
	if tc != null and not tc.changed.is_connected(_on_changed):
		tc.changed.connect(_on_changed)

func _on_changed(w) -> void :
	if str(w) == "trade.result" and str(tc.last_result.get("outcome", "")) in ["sold", "stolen_sold", "transport_lost"]:
		_result_at = Time.get_ticks_msec() / 1000.0
		p_point_toast()
	queue_redraw()

func mode() -> String:
	if tc == null:
		return ""
	var pm: = p_mode()
	if pm != "":
		return pm
	if not (tc.deliver as Dictionary).is_empty():
		return "thief"

	if Time.get_ticks_msec() / 1000.0 - _result_at < RESULT_S:
		return "result"
	if tc.has_transport():
		return "cos" if p_cos_mode() else "trader"
	if tc.can_summon():
		return "summon"
	return ""

func _shown() -> bool:
	return mode() != "" or p_thief_ui()

func _has_point(p: Vector2) -> bool:
	if p_exit_hit(p) != "":
		return true
	return _shown() and _panel.has_point(p)

func _icon(m: String) -> Texture2D:
	if not _tex.has(m):
		var p: String = ICONS.get(m, "")
		_tex[m] = load(p) if p != "" and ResourceLoader.exists(p) else null
	return _tex[m]

func _txt(p: Vector2, s: String, fs: float, col: Color, w: = 700, al: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(self, _panel.position + p * k, s, fs * k, col, w, al, width * k if width > 0.0 else -1.0, true)

func _strip(y: float, f: float, col: Color) -> void :
	var r: = Rect2(_panel.position + Vector2(5.0, y) * k, Vector2(W - 10.0, 2.0) * k)
	draw_rect(r, Color(0, 0, 0, 0.75))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(f, 0.0, 1.0), r.size.y)), col)

func _anchor() -> Vector2:
	var css: = get_viewport_rect().size / k
	var t = top
	if t == null:
		var ur = UiRoot.instance
		t = ur.get("top") if ur != null else null
	if t != null and t.has_method("minimap_rect"):
		var mm: Rect2 = t.minimap_rect()
		return Vector2(mm.position.x / k - 6.0 - W, mm.position.y / k)
	return Vector2(css.x - 8.0 - 132.0 - W, 10.0)

func _draw() -> void :
	_btn_id = ""
	p_draw_piles()
	p_draw_exit()
	if p_thief_ui():
		p_draw_thief()
		return
	var m: = mode()
	if m == "":
		_panel = Rect2()
		return
	k = UiTheme.k(get_viewport())
	var a: = _anchor()
	var h: = (P_HUB_H if p_hub_on(m) else H + (HX if expanded and m not in ["result", "return", "share", "leash", "cos", "summon"] else 0.0))
	_panel = Rect2(roundf(a.x) * k, roundf(a.y) * k, W * k, h * k)
	_body = Rect2(_panel.position, Vector2(W, H) * k)
	p_hub_hits = []
	if not OSk.frame9(self, _panel, "frame/int_window_", k * 0.5, "", Color(0.02, 0.02, 0.025, 0.8)):
		draw_rect(_panel, Color(0.02, 0.02, 0.025, 0.8))
	var ic: = _icon(m)
	var ir: = Rect2(_panel.position + Vector2(5, 4) * k, Vector2(20, 20) * k)
	if ic != null:
		draw_texture_rect(ic, ir, false)
	var line: = ""
	var col: = Color.WHITE
	var details: Array = []
	if m in ["return", "share", "leash", "cos", "summon"]:
		p_draw_line(m)
		return
	match m:
		"trader":
			var rkey: = str(tc.walk.get("route", "")) if str(tc.walk.get("route", "")) != "" else "donwhang_hotan"
			var rt: Dictionary = tc.data.get("routes", {}).get(rkey, {})
			var ph: String = tc.phase()
			var p_aw: bool = ph == "" and tc.p_trade_autowalk()
			if p_aw:
				ph = "walking"
				tc.walk["progress"] = tc.p_autowalk_progress()
				if str(tc.walk.get("route", "")) == "":
					rkey = "hotan_donwhang" if p_zone_is("hotan") else "donwhang_hotan"
					rt = tc.data.get("routes", {}).get(rkey, {})
			var pc: = int(roundf(float(tc.walk.get("progress", 0.0)) * 100.0))
			var dd = tc.walk.get("dest", "")
			var dname: String = str(dd.get("zone", "")).replace("_province", "").capitalize() if dd is Dictionary else str(dd).capitalize()
			var to: = str(rt.get("toName", dname if dname != "" else "Hotan"))
			line = {"walking": "To %s %d%%" % [to, pc], "ferry": "Ferry %d%%" % pc, "paused": "Paused %d%%" % pc, "stopped": "Stopped %d%%" % pc, 
				"arrived": "Arrived %s" % to}.get(ph, "%s > %s" % [str(rt.get("fromName", "Donwhang")), to])
			col = Color8(255, 220, 120) if ph == "arrived" else Color.WHITE
			_btn_id = {"walking": "stop", "paused": "resume", "stopped": "resume", "": "start"}.get(ph, "")
			if ph == "arrived" and tc.cargo_count() > 0:
				_btn_id = "sell"
			if tc.cargo_count() == 0 and ph in ["", "arrived"]:
				line = p_ready_text()
				col = Color.WHITE
				_btn_id = ""
			elif ph == "" and tc.cargo_count() > 0:
				line = "Loaded %d/%d" % [tc.cargo_count(), tc.max_goods()]
			var tp: Dictionary = tc.cargo.get("transport", {})
			if ph in ["walking", "ferry", "stopped", "paused"]:
				_strip(25.0, float(tc.walk.get("progress", 0.0)), Color8(214, 170, 70))
			details = ["%s -> %s" % [str(rt.get("fromName", "Donwhang")), to], 
				"%s  %d / %d goods" % [str(tp.get("name", "")), tc.cargo_count(), tc.max_goods()], 
				"HP %d / %d" % [int(tp.get("hp", 0)), int(tp.get("maxHp", 0))]]
			if ph == "arrived":
				details[2] = "Sell at the specialty trader"
			elif ph == "stopped" and str(tc.walk.get("reason", "")) != "":
				details[2] = "Stopped: %s" % str(tc.walk.reason).replace("_", " ")
		"drop":
			var left: = maxf(0.0, (float(tc.drop.get("expiresAt", 0.0)) - Time.get_unix_time_from_system() * 1000.0) / 1000.0)
			line = "Goods %d:%02d" % [int(left) / 60, int(left) % 60]
			col = Color8(255, 140, 120)
			_btn_id = "pick" if not tc.mock or tc.job_kind() == "thief" else ""
			_strip(26.0, left / 1800.0, Color8(255, 140, 120))
			var ng: = 0
			for s in tc.drop.get("goods", []):
				ng += int(s.get("qty", 1)) if s is Dictionary else 1
			details = ["A transport died" if tc.job_kind() == "thief" else "Your transport died", "%d good%s on the ground" % [ng, "" if ng == 1 else "s"], "Pick needs a summoned transport"]
		"thief":
			var walking: bool = str(tc.walk.get("route", "")) == "thief" or not tc.mock
			var ph2: String = tc.phase() if walking else ""
			var pc2: = int(roundf(float(tc.walk.get("progress", 0.0)) * 100.0)) if walking else 0
			line = {"walking": "To dealer %d%%" % pc2, "ferry": "Ferry %d%%" % pc2, "paused": "Paused %d%%" % pc2, "stopped": "Stopped %d%%" % pc2}.get(ph2, "Stolen goods")
			_btn_id = "stop" if ph2 == "walking" else ("" if ph2 == "ferry" else ("ret_cancel" if bool(tc.thief_btn.get("returning", false)) else "ret_start"))
			if walking and ph2 != "":
				_strip(26.0, float(tc.walk.get("progress", 0.0)), Color8(214, 170, 70))
			details = [str(tc.data.get("npcs", {}).get(str(tc.deliver.get("npc", "thief_buy")), {}).get("name", "Stolen Goods Dealer")), 
				str(tc.deliver.get("zone", "Thief Village")), "Pays %s gold" % _gold(int(tc.deliver.get("value", 0)))]
		"result":
			if str(tc.last_result.get("outcome", "")) == "transport_lost":
				line = "Transport lost"
				col = Color8(255, 140, 120)
			else:
				line = p_sold_line()
				col = Color8(255, 220, 120)
	var tw: = W - 30.0 - (BW + 6.0 if _btn_id != "" else 4.0)
	_txt(Vector2(29, 18), line, 9.5, col, 700, HORIZONTAL_ALIGNMENT_LEFT, tw)
	if _btn_id != "":
		_btn = Rect2(_panel.position + Vector2(W - BW - 4.0, 2.0) * k, Vector2(BW, BH) * k)
		OSk.button(self, _btn, {"start": "Start", "stop": "Stop", "resume": "Resume", "go": "Go", "pick": "Pick", "sell": "Sell", "ret_start": "Return"}.get(_btn_id, ""), "press" if _down == "btn" else "", 9.0 * k)
	if p_hub_on(m):
		p_draw_hub_rows()
	elif expanded and m not in ["result", "return", "share", "leash", "cos", "summon"]:
		draw_line(_panel.position + Vector2(5, H) * k, _panel.position + Vector2(W - 5.0, H) * k, Color(1, 1, 1, 0.18), maxf(1.0, k * 0.5))
		for i in details.size():
			_txt(Vector2(8, H + 12.0 + i * 13.0), str(details[i]), 9.0, OSk.TITLE_TEXT if i == 0 else Color(0.88, 0.88, 0.9), 700 if i == 0 else 400, HORIZONTAL_ALIGNMENT_LEFT, W - 14.0)

func _gold(n: int) -> String:
	var s: = str(n)
	var out: = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

func _gui_input(ev: InputEvent) -> void :
	var pressed: bool = (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT)
	var released: bool = (ev is InputEventScreenTouch and not ev.pressed) or (ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT)
	if (pressed or released) and p_hub_hit(ev.position) != "":
		accept_event()
		if pressed:
			_down = "hub:" + p_hub_hit(ev.position)
			queue_redraw()
		elif _down == "hub:" + p_hub_hit(ev.position):
			_down = ""
			tap(p_hub_hit(ev.position))
		return
	if (pressed or released) and p_exit_hit(ev.position) != "":
		accept_event()
		if released:
			p_exit_tap(p_exit_hit(ev.position))
		return
	if not (pressed or released) or not _shown():
		return
	accept_event()
	var on: = "btn" if _btn_id != "" and _btn.grow(2.0 * k).has_point(ev.position) else ("body" if _panel.has_point(ev.position) else "")
	if on == "body" and p_icon_rect().has_point(ev.position) and mode() in ["trader", "thief", "return", "cos", "leash", "summon"]:
		on = "icon"
	if pressed:
		_down = on
		queue_redraw()
		return
	var hit: = on != "" and on == _down
	_down = ""
	if hit:
		tap(_btn_id if on == "btn" else ("cargo" if on == "icon" else "expand"))
	queue_redraw()

func tap(id: String) -> void :
	if id != "expand" and id != "cargo" and id != _btn_id and not (id in P_HUB_IDS) and not (id in P_THIEF_IDS):
		return
	match id:
		"expand":
			expanded = not expanded
		"start", "resume", "stop":
			if id == "stop" and tc.phase() == "" and tc.p_trade_autowalk():
				load("res://scripts/ui/autowalk.gd").stop()
			else:
				tc.walk_op(id)
		"go":
			tc.deliver_to(str(tc.deliver.get("npc", "thief_buy")))
		"pick":
			tc.pick(str(tc.drop.get("id", "")))
		"sell":
			tc.sell_all(tc.dest_npc())
		"ret_cancel":
			tc.p_return_cancel()
		"ret_start":
			tc.p_return_start()
		"summon":
			tc.transport_op("summon")
		"ride":
			tc.transport_op("mount")
		"dismount":
			tc.transport_op("dismount")
		"dismiss":
			tc.transport_op("dismiss")
		"abandon":
			_p_abandon_ask = Time.get_ticks_msec() + 6000
		"abandon_yes":
			_p_abandon_ask = 0
			tc.abandon()
		"abandon_no":
			_p_abandon_ask = 0
		"cargo":
			var ur = UiRoot.instance
			if ur != null and ur.has_method("open_window"):
				ur.open_window("trade_cart", {"atTrader": p_at_buyer()})
	queue_redraw()





const P_CANCEL_S: = 5.0

func p_mode() -> String:
	if tc == null or not ("ret" in tc):
		return ""
	if tc.ret_active():
		return "return"
	if not (tc.leash as Dictionary).is_empty():
		return "leash"
	if tc.p_thief_loaded() and (tc.deliver as Dictionary).is_empty() and not ( not (tc.drop as Dictionary).is_empty() and tc.drop_pickable()):
		return "thief"
	if str(tc.ret.get("phase", "")) != "" and (Time.get_ticks_msec() - int(tc.ret.get("_end", 0))) / 1000.0 < P_CANCEL_S:
		return "return"
	if not (tc.share as Dictionary).is_empty() and (Time.get_ticks_msec() - int(tc.share.get("_rx", 0))) / 1000.0 < RESULT_S:
		return "share"
	return ""

func p_draw_line(m: String) -> void :
	var line: = ""
	var col: = Color.WHITE
	if m == "return":
		if tc.ret_active():
			var left: float = tc.ret_left_s()
			line = "Return %d:%02d" % [int(left) / 60, int(left) % 60]
			_btn_id = "ret_cancel"
			_strip(26.0, tc.ret_frac(), Color8(214, 170, 70))
		else:
			var why: = str(tc.ret.get("reason", "")).replace("_", " ")
			line = "Return cancelled" + (": " + why if why != "" else "")
			col = Color8(255, 140, 120)
	elif m == "leash":
		var dist: = float(tc.leash.get("distance", 0.0))
		var mx: = maxf(1.0, float(tc.leash.get("max", 100.0)))
		line = "Too far %d / %d m" % [int(dist), int(mx)]
		col = Color8(255, 140, 120)
	elif m == "summon":
		line = "White Elephant"
		_btn_id = "summon"
	elif m == "cos":
		var tp: Dictionary = tc.cargo.get("transport", {})
		line = "%s%s" % [str(tp.get("name", "Transport")), " (riding)" if tc.mounted() else ""]
	else:
		line = "Hunter share +%s" % _gold(int(tc.share.get("payout", tc.share.get("amount", tc.share.get("gold", 0)))))
		col = Color8(255, 220, 120)
	var tw: = W - 30.0 - (BW + 6.0 if _btn_id != "" else 4.0)
	_txt(Vector2(29, 18), line, 9.5, col, 700, HORIZONTAL_ALIGNMENT_LEFT, tw)
	if _btn_id != "":
		_btn = Rect2(_panel.position + Vector2(W - BW - 4.0, 2.0) * k, Vector2(BW, BH) * k)
		OSk.button(self, _btn, {"summon": "Summon"}.get(_btn_id, "Cancel"), "press" if _down == "btn" else "", 9.0 * k)
	if p_hub_on(m):
		p_draw_hub_rows()


func p_icon_rect() -> Rect2:
	return Rect2(_panel.position + Vector2(3, 2) * k, Vector2(24, 24) * k)





const P_PILE_R2: = 2025.0
var _p_pile_main = null

func _process(_dt: float) -> void :
	if (tc != null and "piles" in tc and not (tc.piles as Dictionary).is_empty()) or p_exit_near() or (tc != null and tc.p_trade_autowalk()):
		queue_redraw()

func p_cos_mode() -> bool:
	return tc != null and tc.has_transport() and tc.job_kind() == "thief" and not tc.p_thief_loaded()

func p_draw_piles() -> void :
	if tc == null or not ("piles" in tc) or (tc.piles as Dictionary).is_empty():
		return
	if "fake_label" in tc and not (tc.fake_label as Dictionary).is_empty():
		p_draw_item_labels()
		return
	var cam: = get_viewport().get_camera_3d()
	if cam == null:
		return
	if _p_pile_main == null or not is_instance_valid(_p_pile_main):
		var tree = get_tree()
		_p_pile_main = tree.current_scene if tree != null else null
	var me = _p_pile_main.get("self_ent") if _p_pile_main != null else null
	var terrain = _p_pile_main.get("terrain") if _p_pile_main != null else null
	var kk: = UiTheme.k(get_viewport())
	var now: float = tc.p_now()
	for d in tc.live_piles():
		var x: = float(d.get("x", 0.0))
		var z: = float(d.get("z", 0.0))
		if me != null and is_instance_valid(me):
			var dx: float = x - float(me.bx)
			var dz: float = z - float(me.bz)
			if dx * dx + dz * dz >= P_PILE_R2:
				continue
		var y: float = terrain.height_at(x, z) if terrain != null and terrain.has_method("height_at") else (float(me.global_position.y) if me != null else 0.0)
		var wp: = Vector3(x, y + 1.2, - z)
		if cam.is_position_behind(wp):
			continue
		var p: = cam.unproject_position(wp)
		var names: Array = []
		for g in d.get("goods", []):
			if g is Dictionary:
				var lb: = str(g.get("label", "%s (%s)" % [str(g.get("name", g.get("id", ""))), str(g.get("ownerName", ""))]))
				if not names.has(lb):
					names.append(lb)
		var left: = maxf(0.0, (float(d.get("expiresAt", 0.0)) - now) / 1000.0)
		var t2: = "%d:%02d%s" % [int(left) / 60, int(left) % 60, "  owner only" if bool(d.get("ownerOnly", false)) else ""]
		var fs: = 9.0 * kk
		var yy: = p.y - fs * 1.2 * names.size()
		for n in names:
			UiTheme.text(self, Vector2(p.x - 160.0 * kk, yy), str(n), fs, Color8(255, 220, 120), 700, HORIZONTAL_ALIGNMENT_CENTER, 320.0 * kk, true)
			yy += fs * 1.2
		pass



func p_at_buyer() -> bool:
	if tc.phase() == "arrived":
		return true
	if tc.job_kind() == "thief" and not (tc.deliver as Dictionary).is_empty() and _p_pile_main != null:
		var me = _p_pile_main.get("self_ent")
		if me != null and is_instance_valid(me):
			return Vector2(float(tc.deliver.get("x", 0.0)) - float(me.bx), float(tc.deliver.get("z", 0.0)) - float(me.bz)).length() <= 15.0
	return false





const P_EXIT: = Vector2(13632.15, 1261.2)
const P_EXIT_R: = 25.0
const P_EXIT_DEST: = [["gate_wc", "To Donwhang"], ["gate_kt", "To Hotan"]]
var _p_exit_open: = false
var _p_exit_rects: = {}

func p_exit_near() -> bool:
	var tree = get_tree()
	var main = tree.current_scene if tree != null else null
	if main == null or str(main.get("zone_loaded")) != "thief_village":
		return false
	for e in main.ents.values():
		if is_instance_valid(e) and str(e.get("npc_id")) == "tp_store_td_gate":
			return false
	var me = main.get("self_ent")
	return me != null and is_instance_valid(me) and Vector2(float(me.bx) - P_EXIT.x, float(me.bz) - P_EXIT.y).length() <= P_EXIT_R

func p_draw_exit() -> void :
	_p_exit_rects = {}
	if not p_exit_near():
		_p_exit_open = false
		return
	var cam: = get_viewport().get_camera_3d()
	var main = get_tree().current_scene
	if cam == null or main == null:
		return
	var terrain = main.get("terrain")
	var y: float = terrain.height_at(P_EXIT.x, P_EXIT.y) if terrain != null and terrain.has_method("height_at") else float(main.self_ent.global_position.y)
	var wp: = Vector3(P_EXIT.x, y + 1.6, - P_EXIT.y)
	if cam.is_position_behind(wp):
		return
	var kk: = UiTheme.k(get_viewport())
	var p: = cam.unproject_position(wp)
	var r: = Rect2(p.x - 70.0 * kk, p.y - 12.0 * kk, 140.0 * kk, 24.0 * kk)
	OSk.button(self, r, "Thief Village Exit", "press" if _p_exit_open else "", 10.0 * kk)
	_p_exit_rects["exit"] = r
	if _p_exit_open:
		for i in P_EXIT_DEST.size():
			var br: = Rect2(r.position.x, r.end.y + (4.0 + i * 28.0) * kk, r.size.x, 24.0 * kk)
			OSk.button(self, br, str(P_EXIT_DEST[i][1]), "", 10.0 * kk)
			_p_exit_rects[str(P_EXIT_DEST[i][0])] = br

func p_exit_hit(p: Vector2) -> String:
	for id in _p_exit_rects:
		if (_p_exit_rects[id] as Rect2).has_point(p):
			return str(id)
	return ""

func p_exit_tap(id: String) -> void :
	if id == "exit":
		_p_exit_open = not _p_exit_open
	elif id != "":
		_p_exit_open = false
		var net = get_node_or_null("/root/Net")
		if net != null:
			net.send("teleport.use", {"teleporterId": "store_td_gate", "destId": id})
	queue_redraw()






const P_HUB_H: = 62.0
const P_HUB_IDS: = ["ride", "dismount", "cargo", "dismiss", "abandon", "abandon_yes", "abandon_no"]
var p_hub_hits: Array = []

func p_hub_on(m: String) -> bool:
	return tc != null and m in ["trader", "cos", "leash", "thief"] and tc.has_transport()

func p_ready_text() -> String:
	var town: = ""
	var main = get_tree().current_scene if get_tree() != null else null
	if main != null and main.get("zone_loaded") != null:
		town = str(main.zone_loaded).replace("_province", "").capitalize()
	var trp = tc.shop.get("trips") if tc.shop.get("trips") is Dictionary else null
	var t2: = ""
	if trp != null and trp.get("used") != null:
		t2 = "  Trade limit %d/%d" % [int(trp.used), int(trp.get("max", 15))]
	return "Ready%s%s" % [(" - " + town) if town != "" else "", t2]

func p_hub_hit(p: Vector2) -> String:
	for h in p_hub_hits:
		if (h[0] as Rect2).has_point(p):
			return str(h[1])
	return ""

func p_hub_btn(x: float, w: float, label: String, id: String, enabled: = true) -> void :
	var r: = Rect2(_panel.position + Vector2(x, 30.0) * k, Vector2(w, 16.0) * k)
	OSk.button(self, r, label, ("press" if _down == "hub:" + id else "") if enabled else "disable", 8.5 * k)
	if enabled:
		p_hub_hits.append([r, id])

func p_draw_hub_rows() -> void :
	var tp: Dictionary = tc.cargo.get("transport", {})
	var lock: float = (float(tc.ride_lock_until) - Time.get_ticks_msec()) / 1000.0 if "ride_lock_until" in tc else 0.0
	if tc.mounted():
		p_hub_btn(3.0, 46.0, "Get off", "dismount")
	elif lock > 0.0:
		p_hub_btn(3.0, 46.0, "Ride %ds" % int(ceil(lock)), "ride", false)
	else:
		p_hub_btn(3.0, 46.0, "Ride", "ride")
	if _p_abandon_ask > Time.get_ticks_msec():
		UiTheme.text(self, _panel.position + Vector2(5.0, 42.0) * k, "Abandon?", 8.5 * k, Color8(255, 140, 120), 700, HORIZONTAL_ALIGNMENT_LEFT, 46.0 * k, true)
		p_hub_btn(52.0, 46.0, "Yes", "abandon_yes")
		p_hub_btn(101.0, 46.0, "No", "abandon_no")
		_p_hub_hp()
		return
	p_hub_btn(52.0, 46.0, "Cargo", "cargo")
	var ds: String = tc.dismiss_state() if tc.has_method("dismiss_state") else ""
	if ds == "on":
		p_hub_btn(101.0, 46.0, "Dismiss", "dismiss")
	elif not tc.mounted():
		p_hub_btn(101.0, 46.0, "Abandon", "abandon")
	_p_hub_hp()
	return
	var hp: = float(tp.get("hp", 0))
	var mx: = maxf(1.0, float(tp.get("maxHp", 1)))
	var br: = Rect2(_panel.position + Vector2(5.0, 50.0) * k, Vector2(W - 10.0, 8.0) * k)
	draw_rect(br, Color(0, 0, 0, 0.75))
	draw_rect(Rect2(br.position, Vector2(br.size.x * clampf(hp / mx, 0.0, 1.0), br.size.y)), Color8(190, 40, 40))
	UiTheme.text(self, Vector2(br.position.x, br.position.y + 7.0 * k), "%s / %s" % [_gold(int(hp)), _gold(int(mx))], 7.0 * k, Color.WHITE, 700, 
		HORIZONTAL_ALIGNMENT_CENTER, br.size.x, true)


var _p_abandon_ask: = 0

func _p_hub_hp() -> void :
	var tp: Dictionary = tc.cargo.get("transport", {})
	var hp: = float(tp.get("hp", 0))
	var mx: = maxf(1.0, float(tp.get("maxHp", 1)))
	var br: = Rect2(_panel.position + Vector2(5.0, 50.0) * k, Vector2(W - 10.0, 8.0) * k)
	draw_rect(br, Color(0, 0, 0, 0.75))
	draw_rect(Rect2(br.position, Vector2(br.size.x * clampf(hp / mx, 0.0, 1.0), br.size.y)), Color8(190, 40, 40))
	UiTheme.text(self, Vector2(br.position.x, br.position.y + 7.0 * k), "%s / %s" % [_gold(int(hp)), _gold(int(mx))], 7.0 * k, Color.WHITE, 700, 
		HORIZONTAL_ALIGNMENT_CENTER, br.size.x, true)



func p_draw_item_labels() -> void :
	var cam: = get_viewport().get_camera_3d()
	var main = get_tree().current_scene if get_tree() != null else null
	if cam == null or main == null or not ("ents" in main):
		return
	var me = main.get("self_ent")
	var kk: = UiTheme.k(get_viewport())
	var fs: = maxf(6.0, roundf(8.0 * kk))
	for fid in tc.fake_label:
		if not main.ents.has(fid):
			continue
		var e: Node3D = main.ents[fid]
		if not is_instance_valid(e) or not e.is_visible_in_tree():
			continue
		if me != null and is_instance_valid(me):
			var dx: float = float(e.bx) - float(me.bx)
			var dz: float = float(e.bz) - float(me.bz)
			if dx * dx + dz * dz >= P_PILE_R2:
				continue
		var wp: Vector3 = e.global_position + Vector3(0, 0.75, 0)
		if cam.is_position_behind(wp):
			continue
		var p: = cam.unproject_position(wp)
		if int(fid) % 2 == 1:
			p.y -= fs * 1.25
		UiTheme.text(self, Vector2(p.x - 120.0 * kk, p.y), str(tc.fake_label[fid]), fs, Color.WHITE, 400, HORIZONTAL_ALIGNMENT_CENTER, 240.0 * kk, true)

func p_zone_is(z: String) -> bool:
	var main = get_tree().current_scene if get_tree() != null else null
	return main != null and main.get("zone_loaded") != null and str(main.zone_loaded).to_lower().contains(z)





const P_THIEF_IDS: = ["summon", "ret_start", "ret_cancel", "ride", "dismount", "abandon", "abandon_yes", "abandon_no"]

func p_thief_ui() -> bool:
	if tc == null or tc.job_kind() != "thief":
		return false
	return tc.can_summon() or tc.has_transport() or tc.ret_active() or bool(tc.thief_btn.get("show", false))

func p_draw_thief() -> void :
	k = UiTheme.k(get_viewport())
	var a: = _anchor()
	var has_t: bool = tc.has_transport()
	var h: = P_HUB_H if has_t else 50.0
	_panel = Rect2(roundf(a.x) * k, roundf(a.y) * k, W * k, h * k)
	_body = Rect2(_panel.position, Vector2(W, H) * k)
	p_hub_hits = []
	if not OSk.frame9(self, _panel, "frame/int_window_", k * 0.5, "", Color(0.02, 0.02, 0.025, 0.8)):
		draw_rect(_panel, Color(0.02, 0.02, 0.025, 0.8))
	var ic: = _icon("summon")
	if ic != null:
		draw_texture_rect(ic, Rect2(_panel.position + Vector2(5, 4) * k, Vector2(20, 20) * k), false)
	var line: = "White Elephant"
	var col: = Color.WHITE
	if tc.ret_active():
		var left: float = tc.ret_left_s()
		line = "Return %d:%02d" % [int(left) / 60, int(left) % 60]
		_strip(25.0, tc.ret_frac(), Color8(214, 170, 70))
	elif not (tc.leash as Dictionary).is_empty():
		line = "Too far %d / %d m" % [int(float(tc.leash.get("distance", 0.0))), int(maxf(1.0, float(tc.leash.get("max", 100.0))))]
		col = Color8(255, 140, 120)
	elif has_t:
		var n: int = tc.cargo_count()
		line = "%s%s%s" % [str((tc.cargo.get("transport", {}) as Dictionary).get("name", "White Elephant")), " (riding)" if tc.mounted() else "", 
			("  %d good%s" % [n, "" if n == 1 else "s"]) if n > 0 else ""]
	_txt(Vector2(29, 18), line, 9.5, col, 700, HORIZONTAL_ALIGNMENT_LEFT, W - 34.0)
	if _p_abandon_ask > Time.get_ticks_msec() and has_t:
		UiTheme.text(self, _panel.position + Vector2(5.0, 42.0) * k, "Abandon?", 8.5 * k, Color8(255, 140, 120), 700, HORIZONTAL_ALIGNMENT_LEFT, 46.0 * k, true)
		p_hub_btn(52.0, 46.0, "Yes", "abandon_yes")
		p_hub_btn(101.0, 46.0, "No", "abandon_no")
	else:
		if has_t:
			p_hub_btn(3.0, 46.0, "Abandon", "abandon")
		else:
			p_hub_btn(3.0, 46.0, "Summon", "summon", tc.can_summon())
		var returning: bool = tc.ret_active() or bool(tc.thief_btn.get("returning", false))
		if returning:
			p_hub_btn(52.0, 46.0, "Cancel", "ret_cancel")
		else:
			var can_ret: bool = bool(tc.thief_btn.get("show", false)) if tc.thief_btn.has("show") else tc.cargo_count() > 0
			p_hub_btn(52.0, 46.0, "Return", "ret_start", can_ret)
		var lock: float = (float(tc.ride_lock_until) - Time.get_ticks_msec()) / 1000.0 if "ride_lock_until" in tc else 0.0
		if tc.mounted():
			p_hub_btn(101.0, 46.0, "Get off", "dismount")
		elif lock > 0.0 and has_t:
			p_hub_btn(101.0, 46.0, "Ride %ds" % int(ceil(lock)), "ride", false)
		else:
			p_hub_btn(101.0, 46.0, "Ride", "ride", has_t)
	if has_t:
		_p_hub_hp()


func p_point_name() -> String:
	var k: = str(tc.job_kind()) if tc != null and tc.has_method("job_kind") else ""
	return {"thief": "Thief", "hunter": "Hunter"}.get(k, "Trader")

func p_sold_line() -> String:
	var s: = "Sold +%s" % _gold(int(tc.last_result.get("payout", 0)))
	if int(tc.last_result.get("jobPoint", 0)) >= 1:
		s += "  +1 %s point" % p_point_name()
	return s

func p_point_toast() -> void :
	if int(tc.last_result.get("jobPoint", 0)) < 1 or not (str(tc.last_result.get("outcome", "")) in ["sold", "stolen_sold"]):
		return
	var ur = UiRoot.instance
	if ur != null and ur.has_method("toast"):
		ur.toast("+1 %s point" % p_point_name(), 2.5)
