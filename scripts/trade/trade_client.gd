extends Node
























signal changed(what)

static var instance: Node = null
var data: = {}
var job: = ""
var shop: = {}
var cargo: = {"transport": {}, "slots": [], "value": 0}
var walk: = {"phase": "", "route": "", "progress": 0.0, "dest": ""}
var drop: = {}
var deliver: = {}
var last_result: = {}
var sent: Array = []
var dry: = false
var known: = {}
var mock: = false

func _init() -> void :
	instance = self
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/trade_data.json")) if FileAccess.file_exists("res://data/trade_data.json") else null
	data = j if j is Dictionary else {}

func _ready() -> void :
	set_process(mock)
	var net = get_node_or_null("/root/Net")
	if net != null and net.has_signal("frame") and not net.frame.is_connected(on_frame):
		net.frame.connect(on_frame)

func good(id: String) -> Dictionary:
	for g in data.get("goods", []):
		if str(g.get("id", "")) == id:
			return g
	var al = data.get("aliases", {}).get(id)
	if al is Dictionary:
		return al
	return {}


func label(id: String) -> String:
	var g: = good(id)
	if g.has("name"):
		return str(g.name)
	for t in data.get("transports", []):
		if str(t.get("code", "")) == id:
			return str(t.get("name", id))
	var it = data.get("items", {}).get(id)
	if it is Dictionary:
		return str(it.get("name", id))
	return id.replace("_", " ").capitalize()

func icon_file(id: String) -> String:
	var g: = good(id)
	if g.has("icon"):
		return str(g.icon)
	for t in data.get("transports", []):
		if str(t.get("code", "")) == id:
			return str(t.get("icon", ""))
	var it = data.get("items", {}).get(id)
	return str(it.get("icon", "")) if it is Dictionary else ""


func job_kind() -> String:
	if mock:
		return job
	var jc = load("res://scripts/jobs/job_client.gd").instance
	return str(jc.job_kind()) if jc != null and jc.has_method("job_kind") else job


func phase() -> String:
	var ph: = str(walk.get("phase", ""))
	return "" if ph == "idle" else ph

func max_goods() -> int:
	for f in ["size", "max", "maxGoods", "capacity"]:
		if cargo.get(f) != null and int(cargo.get(f)) > 0:
			return int(cargo.get(f))
	return int(data.get("maxGoods", 5))

func cargo_count() -> int:
	var n: = 0
	for s in cargo.get("slots", []):
		if s is Dictionary:
			n += int(s.get("qty", 0))
	return n

func cargo_value() -> int:
	if not mock and cargo.get("value") != null and int(cargo.get("value", 0)) > 0:
		return int(cargo.value)
	var v: = 0
	for s in cargo.get("slots", []):
		if s is Dictionary:
			v += int(good(str(s.get("id", ""))).get("price", 0)) * int(s.get("qty", 0))
	return v

func has_transport() -> bool:
	return not (cargo.get("transport", {}) as Dictionary).is_empty()


func _send(t: String, d: Dictionary) -> void :
	sent.append([t, d.duplicate(true)])
	if dry:
		return
	if mock:
		_mock(t, d)
		return
	var net = Engine.get_main_loop().root.get_node_or_null("/root/Net") if Engine.get_main_loop() is SceneTree else null
	if net != null:
		net.send(t, d)

func buy(id: String, qty: int) -> void :
	_send("trade.buy", {"id": id, "qty": qty})

func unload(slot: int) -> void :
	_send("cargo.unload", {"slot": slot})

func walk_op(op: String) -> void :
	_send("trade.walk", {"op": op})

func pick(drop_id: String) -> void :
	_send("trade.pick", {"id": drop_id})

func deliver_to(npc: String) -> void :
	_send("trade.deliver", {"npc": npc})

func open_shop(npc: String) -> void :
	_send("trade.shop", {"npc": npc})


func my_char_id() -> String:
	var tree = Engine.get_main_loop()
	var main = tree.current_scene if tree is SceneTree else null
	var si = main.get("self_info") if main != null else null
	if si is Dictionary and si.get("charId") != null:
		return str(si.charId)
	for s in cargo.get("slots", []):
		if s is Dictionary and str(s.get("owner", "")) != "":
			return str(s.owner)
	return ""


func drop_pickable() -> bool:
	if drop.is_empty():
		return false
	if bool(drop.get("ownerOnly", false)) and job_kind() == "thief":
		return false
	if mock:
		return true
	var me: = my_char_id()
	var own: = 0
	var other: = 0
	for g in drop.get("goods", []):
		if g is Dictionary:
			if me != "" and str(g.get("owner", "")) == me:
				own += 1
			else:
				other += 1
	var jk: = job_kind()
	if jk == "thief":
		return other > 0
	if jk == "trader":
		return own > 0
	return false

func known_npc(id: String) -> bool:
	return id != "" and known.has(id)


func dest_npc() -> String:
	var dd = walk.get("dest", "")
	if dd is Dictionary and str(dd.get("npc", "")) != "":
		return str(dd.npc)
	return str(shop.get("npc", ""))


func sell_all(npc: String) -> void :
	_send("trade.deliver", {"npc": npc})


func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	p_ghost_watch(t, d)
	if t.begins_with("trade.") or t == "cos.cargo":
		p_trade_seen = true
	match t:
		"job.info":
			job = str(d.get("job", ""))
		"trade.shop":
			shop = d.duplicate(true)
			if str(d.get("npc", "")) != "":
				known[str(d.npc)] = true
			if not mock:
				_refresh_shop_window.call_deferred()
		"trade.kit_cooldown":
			p_kit_cd(d)
		"statuses.update":
			p_tstat_frame(d)
		"cos.cargo":
			p_transport_gone_check(d)
			p_cargo_resets(d)
			cargo = {"transport": d.get("transport", {}) if d.get("transport") is Dictionary else {}, "slots": d.get("slots", []) if d.get("slots") is Array else [], "value": d.get("value", 0), 
				"size": d.get("size", 0), "cells": d.get("cells", []) if d.get("cells") is Array else []}
			p_thp_apply()
		"trade.walk.state":
			if not mock and str(d.get("phase", "")) in ["walking", "ferry"] and str(walk.get("phase", "")) not in ["walking", "ferry"]:
				_close_shop_window.call_deferred()
			if d.get("dest") is Dictionary and str(d.dest.get("npc", "")) != "":
				known[str(d.dest.npc)] = true
			walk = {"phase": str(d.get("phase", "")), "route": str(d.get("route", "")), "progress": clampf(float(d.get("progress", 0.0)), 0.0, 1.0), "dest": d.get("dest", "") if d.get("dest") is Dictionary else str(d.get("dest", "")), "reason": str(d.get("reason", ""))}
		"trade.drop":
			var gone: bool = d.get("goods") is Array and (d.goods as Array).is_empty() and float(d.get("expiresAt", 0)) <= 0.0
			drop = {} if gone else d.duplicate(true)
			p_pile(d, gone)
		"thief.deliver":
			deliver = d.duplicate(true)
		"trade.result":
			p_walk_reset()
			last_result = d.duplicate(true)
			last_result["_rx"] = Time.get_ticks_msec()
			if str(d.get("outcome", "")) == "stolen_sold":
				deliver = {}
		_:
			if not p_frame(t, d):
				return
	changed.emit(t)

func _close_shop_window() -> void :
	var ur = UiRoot.instance
	var w = ur.windows.get("trade_shop") if ur != null else null
	if w != null and w.visible:
		w.close()

func _open_shop_window() -> void :
	var ur = UiRoot.instance
	if ur != null and ur.has_method("open_window"):
		var w = ur.windows.get("trade_shop")
		if w != null and w.visible:
			w.queue_redraw()
		else:
			ur.open_window("trade_shop", shop)


var _mock_t: = 0.0
var mock_gold: = 0
var mock_speed: = 1.0

func mock_start(as_job: String) -> void :
	mock = true
	set_process(true)
	mock_gold = 50000000
	drop = {}
	deliver = {}
	last_result = {}
	walk = {"phase": "", "route": "", "progress": 0.0, "dest": ""}
	on_frame("job.info", {"job": as_job})
	var town: = "donwhang"
	var gl: Array = []
	for g in data.get("goods", []):
		if str(g.get("town", "")) == town:
			gl.append({"id": g.id, "price": g.price, "max": max_goods()})
	on_frame("trade.shop", {"npc": "npc_wc_special", "goods": gl, "transports": data.get("transports", [])})
	var tp: Dictionary = (data.get("transports", [{}]) as Array)[0]
	on_frame("cos.cargo", {"transport": {"code": tp.get("code", ""), "name": tp.get("name", ""), "hp": 3933, "maxHp": 3933, "cargo": tp.get("cargo", 32)}, "slots": []})
	on_frame("trade.walk.state", {"phase": "", "route": "", "progress": 0.0, "dest": ""})

func _quote_of(g: Dictionary) -> float:
	return float(data.get("quote", {}).get("%s_goods_at_hotan" % str(g.get("town", "")), data.get("quote", {}).get("donwhang_goods_at_hotan", 1.0)))

func _mock(t: String, d: Dictionary) -> void :
	match t:
		"trade.buy":
			var q: = clampi(int(d.get("qty", 1)), 1, max_goods() - cargo_count())
			if q <= 0 or not has_transport():
				on_frame("trade.result", {"outcome": "refused", "why": "full" if has_transport() else "no_transport"})
				return
			var price: = int(good(str(d.id)).get("price", 0)) * q
			if price > mock_gold:
				on_frame("trade.result", {"outcome": "refused", "why": "gold"})
				return
			mock_gold -= price
			var sl: Array = cargo.slots.duplicate(true)
			sl.append({"id": str(d.id), "qty": q, "owner": "me"})
			on_frame("cos.cargo", {"transport": cargo.transport, "slots": sl})
			on_frame("trade.result", {"outcome": "bought", "cost": price})
		"cargo.unload":
			var sl2: Array = cargo.slots.duplicate(true)
			var i: = int(d.get("slot", -1))
			if i >= 0 and i < sl2.size():
				sl2.remove_at(i)
			on_frame("cos.cargo", {"transport": cargo.transport, "slots": sl2})
		"trade.walk":
			var thief_run: = str(walk.get("route", "")) == "thief"
			match str(d.get("op", "")):
				"start", "resume":
					if thief_run:
						on_frame("trade.walk.state", {"phase": "walking", "route": "thief", "progress": walk.progress, "dest": "thief_village"})
					else:
						on_frame("trade.walk.state", {"phase": "walking", "route": "donwhang_hotan", "progress": walk.progress, "dest": "hotan"})
				"stop":
					on_frame("trade.walk.state", {"phase": "paused", "route": walk.route, "progress": walk.progress, "dest": walk.dest})
		"trade.pick":
			var v: = 0
			for s in drop.get("goods", []):
				if s is Dictionary:
					v += int(good(str(s.get("id", ""))).get("price", 0)) * int(s.get("qty", 0))
			drop = {}
			on_frame("job.info", {"job": "thief"})
			on_frame("thief.deliver", {"npc": "thief_buy", "zone": "Thief Village", "x": 13679.01, "z": 1336.14, "value": int(v * float(data.get("thiefRate", 0.75)))})
		"trade.deliver":
			if deliver.is_empty():
				return
			var p0: float = float(walk.progress) if str(walk.get("route", "")) == "thief" else 0.0
			on_frame("trade.walk.state", {"phase": "walking", "route": "thief", "progress": p0, "dest": "thief_village"})
		"trade.sell":
			var pay: = 0
			var cost: = 0
			var keep: Array = []
			var left: = int(d.get("qty", 0))
			for s in cargo.slots:
				var g: = good(str(s.get("id", "")))
				var take: = int(s.get("qty", 0))
				if not bool(d.get("all", false)):
					take = mini(take, left) if str(s.get("id", "")) == str(d.get("id", "")) else 0
					left -= take
				pay += int(int(g.get("price", 0)) * _quote_of(g)) * take
				cost += int(g.get("price", 0)) * take
				if int(s.get("qty", 0)) - take > 0:
					keep.append({"id": s.id, "qty": int(s.qty) - take, "owner": s.get("owner", "me")})
			if pay <= 0:
				on_frame("trade.result", {"outcome": "refused", "why": "nothing"})
				return
			mock_gold += pay
			on_frame("cos.cargo", {"transport": cargo.transport, "slots": keep})
			if keep.is_empty():
				on_frame("trade.walk.state", {"phase": "", "route": "", "progress": 0.0, "dest": ""})
			on_frame("trade.result", {"outcome": "sold", "payout": pay, "profit": pay - cost})

func _process(dt: float) -> void :
	if not mock:
		return
	if not drop.is_empty() and float(drop.get("expiresAt", 0.0)) <= Time.get_unix_time_from_system() * 1000.0:
		drop = {}
		on_frame("trade.result", {"outcome": "expired"})
	if str(walk.get("phase", "")) != "walking":
		return
	_mock_t += dt
	if _mock_t < 0.5:
		return
	_mock_t = 0.0
	var p: = minf(1.0, float(walk.progress) + 0.01 * mock_speed)
	if p >= 1.0 and str(walk.get("route", "")) == "thief":
		var pay: = int(deliver.get("value", 0))
		mock_gold += pay
		deliver = {}
		on_frame("trade.walk.state", {"phase": "", "route": "", "progress": 0.0, "dest": ""})
		on_frame("trade.result", {"outcome": "sold", "payout": pay, "profit": pay, "thief": true})
		return
	on_frame("trade.walk.state", {"phase": "arrived" if p >= 1.0 else "walking", "route": walk.route, "progress": p, "dest": walk.dest})


func mock_transport_hit(frac: float) -> void :
	if not mock or not has_transport():
		return
	var tp: Dictionary = (cargo.transport as Dictionary).duplicate()
	tp.hp = maxi(0, int(tp.get("hp", 0)) - int(float(tp.get("maxHp", 1)) * frac))
	if int(tp.hp) <= 0:
		mock_transport_dies()
		return
	on_frame("cos.cargo", {"transport": tp, "slots": cargo.slots})


func mock_transport_dies() -> void :
	if not mock:
		return
	on_frame("trade.drop", {"id": "drop1", "x": 0.0, "z": 0.0, "goods": cargo.slots.duplicate(true), "expiresAt": Time.get_unix_time_from_system() * 1000.0 + 1800000.0})
	on_frame("cos.cargo", {"transport": {}, "slots": []})
	on_frame("trade.walk.state", {"phase": "", "route": "", "progress": 0.0, "dest": ""})






const P_F: = {
	"return": ["trade.thief_return", "thief.return", "thief.return.state"], 
	"share": ["trade.share", "hunter.share"], 
}
const P_RET_MS: = 300000.0
var ret: = {}
var share: = {}

func p_frame(t: String, d: Dictionary) -> bool:
	if t in P_F.return :
		var ph: = str(d.get("phase", d.get("state", d.get("op", "start"))))
		if ph in ["cancel", "cancelled", "canceled", "done", "arrived", "idle", "end", "stop", "stopped", "failed"] or d.get("active") == false:
			ret = {"phase": ph, "reason": str(d.get("reason", d.get("why", ""))), "_end": Time.get_ticks_msec()} if ph in ["cancel", "cancelled", "canceled", "failed", "stop", "stopped"] else {}
		else:
			var now: = p_now()
			var a: = float(d.get("startAt", d.get("startedAt", now)))
			var b: = float(d.get("endsAt", d.get("endAt", 0.0)))
			if b <= 0.0 and d.get("leftMs") != null:
				b = now + float(d.leftMs)
			if b <= 0.0 and d.get("progress") != null:
				b = now + (1.0 - clampf(float(d.progress), 0.0, 1.0)) * float(d.get("totalMs", P_RET_MS))
				a = b - float(d.get("totalMs", P_RET_MS))
			if b <= 0.0:
				b = a + P_RET_MS
			ret = {"phase": "active", "startAt": a, "endsAt": b}
		return true
	if t in P_F.share:
		share = d.duplicate(true)
		share["_rx"] = Time.get_ticks_msec()
		return true
	return p_frame2(t, d)

func p_now() -> float:
	var net = Engine.get_main_loop().root.get_node_or_null("/root/Net") if Engine.get_main_loop() is SceneTree else null
	return float(net.server_now()) if net != null and net.has_method("server_now") else Time.get_unix_time_from_system() * 1000.0

func ret_active() -> bool:
	return str(ret.get("phase", "")) == "active"

func ret_frac() -> float:
	if not ret_active():
		return 0.0
	var a: = float(ret.get("startAt", 0.0))
	var b: = float(ret.get("endsAt", 0.0))
	return clampf((p_now() - a) / maxf(1.0, b - a), 0.0, 1.0)

const P_RET_CANCEL: = "trade.thief_return"
const P_RET_START: = "trade.thief_return"

func p_return_start() -> void :
	_send(P_RET_START, {"op": "start"})


func p_thief_loaded() -> bool:
	if thief_btn.has("show"):
		return bool(thief_btn.show)
	return job_kind() == "thief" and (cargo_count() > 0 or not deliver.is_empty())

func p_return_cancel() -> void :
	_send(P_RET_CANCEL, {"op": "cancel"})

func ret_left_s() -> float:
	return maxf(0.0, (float(ret.get("endsAt", 0.0)) - p_now()) / 1000.0) if ret_active() else 0.0








var thief_btn: = {}
var leash: = {}
var piles: = {}
var ridden: = {}

func transport_op(op: String) -> void :
	_send("trade.transport", {"op": op})

func unload_cell(i: int) -> void :
	_send("cargo.unload", {"cell": i})

func cells() -> Array:
	return cargo.get("cells", []) if cargo.get("cells") is Array else []

func mounted() -> bool:
	var tp: Dictionary = cargo.get("transport", {})
	if bool(tp.get("mounted", false)):
		return true
	var main = p_main()
	if main != null and tp.get("id") != null and ridden.has(int(tp.id)) and main.get("self_id") != null:
		return int(ridden[int(tp.id)]) == int(main.self_id)
	return false

func p_pile(d: Dictionary, gone: bool) -> void :
	var id: = str(d.get("id", ""))
	if id == "":
		return
	if gone:
		piles.erase(id)
	else:
		piles[id] = d.duplicate(true)
	p_pile_items(id, d, gone)


func live_piles() -> Array:
	var now: = p_now()
	var out: Array = []
	for id in piles.keys():
		var d: Dictionary = piles[id]
		if float(d.get("expiresAt", 0)) > 0.0 and float(d.expiresAt) <= now:
			piles.erase(id)
			continue
		out.append(d)
	return out

func p_frame2(t: String, d: Dictionary) -> bool:
	match t:
		"trade.transport_button":
			transport_btn = d.duplicate(true)
			if not bool(d.get("show", false)) or not bool(d.get("summoned", false)):
				p_no_transport()
			return true
		"err":
			p_ride_lock(d)
			if str(d.get("key", "")) == "err.trade.kit_cooldown" and d.get("params") is Dictionary:
				var kp: Dictionary = d.params
				load("res://scripts/ui/item_cd.gd").set_server("trade_kit", Net.server_now() + float(kp.get("remainingMs", 0)), float(kp.get("cooldownMs", 1100)))
			if str(d.get("key", "")) in ["err.trade.no_transport", "err.trade.transport_none", "err.cos.no_transport"]:
				p_no_transport()
			if str(d.get("key", "")) == "err.trade.no_transport":
				p_nt_note()
			return false
		"revive.result":
			p_revive_check(d)
			return false
		"mount.update":
			p_rider_from_mount(d)
			return p_v4_frame(t, d)
		"state.delta":
			for a in d.get("add", []):
				if a is Dictionary and str(a.get("kind", "")) == "player" and a.get("mount") is Dictionary:
					p_rider_from_mount({"id": a.get("id"), "mount": a.mount})
			return false
		"entity.hp", "party.update", "party.left":
			return p_v4_frame(t, d)
		"combat.event":
			return p_thp_hit(d)
		"zone.init":
			p_walk_reset()
			p_self_mount_init(d)
			p_zone_transport_check(d)
			drop = {}
			ret = {}
			piles.clear()
			pile_items.clear()
			fake_pile.clear()
			fake_label.clear()
			return false
		"trade.thief_button":
			thief_btn = {"show": bool(d.get("show", false)), "returning": bool(d.get("returning", false))}
			return true
		"trade.leash":
			leash = d.duplicate(true) if bool(d.get("on", false)) else {}
			return true
		"sys.notice":
			var nk: = str(d.get("key", ""))
			if nk in ["sys.trade.trip_limit", "sys.trade.thief_limit"]:
				var np: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
				var ur = UiRoot.instance
				if ur != null and ur.has_method("toast"):
					ur.toast(str(np.get("text", "%s %d/%d" % ["Thief limit" if nk.ends_with("thief_limit") else "Trade limit", int(np.get("used", 0)), int(np.get("max", 15))])))
			return false
		"trade.mount":
			print("JOBSRO ride rx trade.mount %s" % JSON.stringify(d))
			var tid: = int(d.get("transport", -1))
			if d.get("rider") == null:
				ridden.erase(tid)
			else:
				ridden[tid] = int(d.rider)
				p_self_transport(tid, int(d.rider))
			p_apply_ridden(tid, 0)
			return true
	return false


func p_apply_ridden(tid: int, tries: int) -> void :
	var tree = Engine.get_main_loop()
	var main = tree.current_scene if tree is SceneTree else null
	var ents = main.get("ents") if main != null else null
	if not (ents is Dictionary) or not ents.has(tid) or not is_instance_valid(ents[tid]):
		if tries < 10 and ridden.has(tid) and tree is SceneTree:
			tree.create_timer(0.5).timeout.connect( func(): p_apply_ridden(tid, tries + 1))
		return
	var e: Node3D = ents[tid]
	var on: = ridden.has(tid)
	e.set_meta(&"trade_ridden", on)
	e.visible = not on
	if "p398_hidden" in e:
		e.p398_hidden = on


var transport_btn: = {}

func _refresh_shop_window() -> void :
	var ur = UiRoot.instance
	var w = ur.windows.get("trade_shop") if ur != null else null
	if w != null and w.visible:
		w.queue_redraw()


func can_summon() -> bool:
	if has_transport():
		return false
	if transport_btn.has("show"):
		return bool(transport_btn.show) and not bool(transport_btn.get("summoned", false))
	return p_trade_seen and job_kind() in ["trader", "thief"]
var p_trade_seen: = false


var ride_lock_until: = 0.0

func p_ride_lock(d: Dictionary) -> void :
	var key: = str(d.get("key", ""))
	if not (key.contains("ride") or key.contains("mount") or key.contains("combat") or key.contains("cooldown")):
		return
	var p: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
	var secs = p.get("secs", p.get("seconds", null))
	if secs == null and p.get("leftMs", p.get("inMs", null)) != null:
		secs = float(p.get("leftMs", p.get("inMs"))) / 1000.0
	if secs != null and float(secs) > 0.0:
		ride_lock_until = Time.get_ticks_msec() + float(secs) * 1000.0
		changed.emit("ride_lock")





var party_ids: = {}

func dismiss_state() -> String:
	if transport_btn.has("summoned"):
		if not bool(transport_btn.summoned):
			return ""
		return "on" if bool(transport_btn.get("dismiss", false)) else "grey"
	return "on" if has_transport() and cargo_count() == 0 and not mounted() else ""

func p_v4_frame(t: String, d: Dictionary) -> bool:
	match t:
		"entity.hp":
			var tp = cargo.get("transport", {})
			if d.get("id") != null and d.get("hp") != null:
				p_thp_note(int(d.id), float(d.hp), d.get("maxHp"))
			if tp is Dictionary and tp.get("id") != null and d.get("id") != null and int(tp.id) == int(d.id):
				tp["hp"] = d.get("hp", tp.get("hp", 0))
				if d.get("maxHp") != null:
					tp["maxHp"] = d.maxHp
				return true
		"mount.update":
			var m = d.get("mount")
			var tp2 = cargo.get("transport", {})
			if m is Dictionary and m.get("transport") != null and tp2 is Dictionary and m.get("hp") != null and tp2.get("id") != null and int(m.transport) == int(tp2.id):
				tp2["hp"] = m.hp
				if m.get("maxHp") != null:
					tp2["maxHp"] = m.maxHp
				p_thp_note(int(m.transport), float(m.hp), m.get("maxHp"))
				return true
		"party.update":
			party_ids.clear()
			for mm in d.get("members", []):
				if mm is Dictionary and mm.get("entityId") != null:
					party_ids[int(mm.entityId)] = true
		"party.left":
			party_ids.clear()
	return false





const P_FAKE0: = 1950000000
var pile_items: = {}
var fake_pile: = {}
var _p_fake_next: = P_FAKE0

func p_main():
	var tree = Engine.get_main_loop()
	return tree.current_scene if tree is SceneTree else null

func p_pile_items(pid: String, d: Dictionary, gone: bool) -> void :
	var main = p_main()
	if main == null or not main.has_method("_add_entity"):
		return
	for fid in pile_items.get(pid, []):
		fake_pile.erase(fid)
		fake_uid.erase(fid)
		fake_label.erase(fid)
		if main.has_method("remove_entity") and main.ents.has(fid):
			main.remove_entity(fid)
	pile_items.erase(pid)
	if gone:
		return
	var units: Array = []
	for g0 in d.get("goods", []):
		var g = p_v5_good(g0, d)
		if g is Dictionary:
			var nu: = 1 if g.get("uid") != null else maxi(1, int(g.get("qty", 1)))
			for i in nu:
				units.append(g)
	var ids: Array = []
	var n: = units.size()
	for i in n:
		var g: Dictionary = units[i]
		var ang: = TAU * float(i) / maxf(1.0, float(n))
		var r: = 0.0 if n == 1 else 1.8
		_p_fake_next += 1
		var fid: = _p_fake_next
		main._add_entity({"id": fid, "kind": "ground_item", "itemId": str(g.get("id", g.get("itemCode", ""))), "modelKey": str(d.get("modelKey", "drop_trade")), "name": str(g.get("name", label(str(g.get("id", ""))))), 
			"x": float(d.get("x", 0.0)) + cos(ang) * r, "z": float(d.get("z", 0.0)) + sin(ang) * r})
		ids.append(fid)
		fake_pile[fid] = pid
		if g.get("uid") != null:
			fake_uid[fid] = str(g.uid)
		fake_label[fid] = str(g.get("label", "%s (%s)" % [str(g.get("name", label(str(g.get("id", ""))))), str(g.get("ownerName", ""))]))
	pile_items[pid] = ids


func p_pick_item(fid: int) -> bool:
	if not fake_pile.has(fid):
		return false
	p_nt_sent = [str(fake_pile[fid]), Time.get_ticks_msec()]
	if fake_uid.has(fid):
		_send("trade.pick", {"id": str(fake_pile[fid]), "uid": str(fake_uid[fid])})
	else:
		pick(str(fake_pile[fid]))
	return true


func p_transport_gone_check(d: Dictionary) -> void :
	var old = cargo.get("transport", {})
	if not (old is Dictionary) or old.get("id") == null:
		return
	if d.get("transport") is Dictionary and (d.transport as Dictionary).get("id") != null and int(d.transport.id) == int(old.id):
		return
	p_hide_entity(int(old.id))

func p_hide_entity(eid: int) -> void :
	var main = p_main()
	if main != null and "ents" in main and main.ents.has(eid) and is_instance_valid(main.ents[eid]):
		if bool(main.ents[eid].get("dead")) or main.ents[eid].has_meta(&"p_corpse") or (main.get("_p_tdying") is Dictionary and (main._p_tdying as Dictionary).has(eid)):
			return
		main.ents[eid].visible = false
		main.ents[eid].set("p398_hidden", true)

func abandon() -> void :
	_send("trade.transport", {"op": "abandon"})
var fake_label: = {}
var fake_uid: = {}






func p_walk_reset() -> void :
	walk = {"phase": "", "route": "", "progress": 0.0, "dest": ""}

func p_no_transport() -> void :
	if bool(transport_btn.get("summoned", false)):
		transport_btn["summoned"] = false
		transport_btn["dismiss"] = false
	if has_transport() or not (cargo.get("slots", []) as Array).is_empty():
		cargo = {"transport": {}, "slots": [], "value": 0, "size": cargo.get("size", 0), "cells": []}
	deliver = {}
	if not ret_active():
		thief_btn = {}
	leash = {}
	p_tstat = []
	p_walk_reset()

func p_cargo_resets(d: Dictionary) -> void :
	var old_t = cargo.get("transport", {})
	var new_t = d.get("transport")
	if not (new_t is Dictionary) or (new_t as Dictionary).is_empty():
		deliver = {}
		leash = {}
		p_walk_reset()
		return
	if old_t is Dictionary and old_t.get("id") != null and new_t.get("id") != null and int(old_t.id) != int(new_t.id):
		p_walk_reset()
		return
	var n_new: = 0
	for s in (d.get("slots", []) if d.get("slots") is Array else []):
		if s is Dictionary:
			n_new += int(s.get("qty", 1))
	if str(walk.get("phase", "")) == "arrived" and n_new > cargo_count():
		p_walk_reset()


func p_v5_good(g0, d: Dictionary):
	if not (g0 is Dictionary):
		return g0
	var g: Dictionary = g0
	if d.get("uid") != null and g.get("uid") == null and (d.get("goods", []) as Array).size() == 1:
		g = g0.duplicate()
		g["uid"] = d.uid
		for f in ["itemCode", "label", "owner", "ownerName", "name"]:
			if d.get(f) != null and g.get(f) == null:
				g[f] = d.get(f)
	return g


func p_trade_autowalk() -> bool:
	var aw = load("res://scripts/ui/autowalk.gd")
	return bool(aw.active) and (has_transport() or str(walk.get("phase", "")) in ["walking", "ferry"])

func p_autowalk_progress() -> float:
	var aw = load("res://scripts/ui/autowalk.gd")
	var eta: = float((aw.route as Dictionary).get("etaSec", 0.0))
	if eta <= 0.0:
		return 0.0
	return clampf(float(Time.get_ticks_msec() - int(aw._started)) / 1000.0 / eta, 0.0, 0.99)





func p_revive_check(d: Dictionary) -> void :
	var main = p_main()
	if main == null or main.get("self_id") == null:
		return
	if d.get("ok") != null and not bool(d.ok):
		return
	if d.get("id") != null and int(d.id) != int(main.self_id):
		return
	var tree = Engine.get_main_loop()
	if tree is SceneTree:
		tree.create_timer(1.5).timeout.connect(p_transport_alive_check)

func p_transport_alive_check() -> void :
	if not has_transport():
		return
	var main = p_main()
	var tid = (cargo.get("transport", {}) as Dictionary).get("id")
	if main == null or tid == null or not ("ents" in main):
		return
	var e = main.ents.get(int(tid))
	if e == null or not is_instance_valid(e) or bool(e.get("dead")) or (bool(e.get("p398_hidden")) and not e.visible and not ridden.has(int(tid))):
		p_no_transport()

func p_zone_transport_check(d: Dictionary) -> void :
	if not has_transport():
		return
	var tid = (cargo.get("transport", {}) as Dictionary).get("id")
	if tid == null:
		p_no_transport()
		return
	for a in d.get("entities", []):
		if a is Dictionary and a.get("id") != null and int(a.id) == int(tid):
			return
	p_zone_late(int(tid))






func p_rider_from_mount(d: Dictionary) -> void :
	if d.get("id") == null:
		return
	var rid: = int(d.id)
	var m = d.get("mount")
	var main = p_main()
	if main != null and main.get("self_id") != null and rid != int(main.self_id):
		print("JOBSRO ride rx mount %d %s" % [rid, JSON.stringify(m).left(200)])
	if m is Dictionary and m.get("transport") != null:
		var tid: = int(m.transport)
		ridden[tid] = rid
		p_self_transport(tid, rid)
		p_apply_ridden(tid, 0)
	elif m == null:
		for tid in ridden.keys():
			if int(ridden[tid]) == rid:
				ridden.erase(tid)
				p_apply_ridden(int(tid), 0)




func p_kit_cd(d: Dictionary) -> void :
	var dur: = float(d.get("cooldownMs", 1100))
	var until: = float(d.get("until", 0))
	if until <= 0.0:
		until = Net.server_now() + float(d.get("remainingMs", dur))
	load("res://scripts/ui/item_cd.gd").set_server("trade_kit", until, dur)





var p_tstat: Array = []
const P_TLOCK: = ["st", "fz", "rt", "stns"]

func p_tstat_frame(d: Dictionary) -> void :
	var tid = (cargo.get("transport", {}) as Dictionary).get("id")
	if tid == null or d.get("id") == null or int(d.id) != int(tid):
		return
	var out: Array = []
	for s in d.get("statuses", []) if d.get("statuses") is Array else []:
		if s is Dictionary and str(s.get("code", "")) != "":
			out.append(str(s.code))
	p_tstat = out

func p_transport_locked() -> bool:
	if p_tstat.is_empty() or not has_transport() or not mounted():
		return false
	for c in p_tstat:
		if c in P_TLOCK:
			return true
	return false






var p_thp: = {}

func p_thp_note(id: int, hp: float, mx) -> void :
	p_thp[id] = [hp, float(mx) if mx != null else -1.0, Time.get_ticks_msec()]
	var main = p_main()
	if main != null and main.get("_p_ehp_last") is Dictionary:
		main._p_ehp_last[id] = hp

func p_thp_apply() -> void :
	var tp = cargo.get("transport", {})
	if not (tp is Dictionary) or tp.get("id") == null or not p_thp.has(int(tp.id)):
		return
	var r: Array = p_thp[int(tp.id)]
	tp["hp"] = r[0]
	if float(r[1]) > 0.0:
		tp["maxHp"] = r[1]

func p_thp_hit(d: Dictionary) -> bool:
	var tp = cargo.get("transport", {})
	if not (tp is Dictionary) or tp.get("id") == null or d.get("dst") == null or int(d.dst) != int(tp.id) or d.get("dstHp") == null:
		return false
	if float(d.dstHp) < 0.0:
		return false
	p_thp_note(int(tp.id), float(d.dstHp), null)
	tp["hp"] = float(d.dstHp)
	return true






const P_NT_QUIET_MS: = 4000
const P_NT_ANSWER_MS: = 3000
var p_nt_sent: Array = ["", 0]
var p_nt_pile: = ""
var p_nt_ms: = 0

func p_nt_note() -> void :
	if str(p_nt_sent[0]) != "" and Time.get_ticks_msec() - int(p_nt_sent[1]) <= P_NT_ANSWER_MS:
		p_nt_pile = str(p_nt_sent[0])
		p_nt_ms = Time.get_ticks_msec()

func p_nt_held(fid: int) -> bool:
	if p_nt_pile == "":
		return false
	if has_transport() or not fake_pile.has(fid) or str(fake_pile[fid]) != p_nt_pile:
		p_nt_pile = ""
		return false
	var now: = Time.get_ticks_msec()
	var quiet: = now - p_nt_ms >= P_NT_QUIET_MS
	p_nt_ms = now
	if quiet:
		p_nt_pile = ""
		return false
	return true







func p_my_transport_id() -> int:
	var tp = cargo.get("transport", {})
	return int(tp.id) if tp is Dictionary and tp.get("id") != null else -1

func p_transport_like(a: Dictionary) -> bool:
	var id: = int(a.get("id", -1))
	var mk: = str(a.get("modelKey", "")).to_lower()
	return ridden.has(id) or id == p_my_transport_id() or str(a.get("kind", "")) in ["cos", "transport"]\
	or mk.contains("elephant") or mk.contains("cos_t_") or a.get("transport") != null

func p_ghost_watch(t: String, d: Dictionary) -> void :
	var adds: Array = []
	if t == "state.delta":
		adds = d.get("add", []) if d.get("add") is Array else []
		for r in (d.get("rem", []) if d.get("rem") is Array else []):
			var rid: = int(r) if (r is int or r is float) else -1
			if ridden.has(rid) or rid == p_my_transport_id():
				print("JOBSRO cos rem %d (ridden by %s, my transport %d)" % [rid, str(ridden.get(rid, "-")), p_my_transport_id()])
	elif t == "zone.init":
		adds = d.get("entities", []) if d.get("entities") is Array else []
		print("JOBSRO cos zone.init ridden %s my transport %d" % [JSON.stringify(ridden), p_my_transport_id()])
	elif t == "trade.walk.state":
		var ph: = str(d.get("phase", ""))
		if ph != str(walk.get("phase", "")) or str(d.get("reason", "")) != "":
			print("JOBSRO walk %s route %s progress %.2f reason %s dest %s" % [ph, str(d.get("route", "")), float(d.get("progress", 0.0)), str(d.get("reason", "")), JSON.stringify(d.get("dest", "")).left(120)])
	for a in adds:
		if not (a is Dictionary) or a.get("id") == null or not p_transport_like(a):
			continue
		print("JOBSRO cos add %s (ridden by %s)" % [JSON.stringify(a).left(260), str(ridden.get(int(a.id), "-"))])
		p_adopt_mine(a)
		if ridden.has(int(a.id)):
			p_apply_ridden.call_deferred(int(a.id), 0)
			p_ridden_later(int(a.id))

func p_adopt_mine(a: Dictionary) -> void :
	var main = p_main()
	if main == null or main.get("self_id") == null:
		return
	var me: = int(main.self_id)
	var id: = int(a.id)
	if ridden.has(id):
		return
	var riding: = false
	for k in ridden:
		riding = riding or int(ridden[k]) == me
	if riding and (id == p_my_transport_id() or (a.get("ownerId") != null and int(a.ownerId) == me)):
		print("JOBSRO cos adopt %d as my ridden transport (was %s)" % [id, JSON.stringify(ridden)])
		ridden[id] = me

func p_ridden_later(tid: int) -> void :
	var tree = Engine.get_main_loop()
	if not (tree is SceneTree):
		return
	for sec in [1.0, 3.0]:
		tree.create_timer(sec).timeout.connect( func():
			if ridden.has(tid):
				p_apply_ridden(tid, 0))





const P_ZONE_GRACE_S: = 4.0

func p_self_id() -> int:
	var main = p_main()
	return int(main.self_id) if main != null and main.get("self_id") != null else -1

func p_self_transport(tid: int, rider: int) -> void :
	if tid < 0 or rider != p_self_id() or rider < 0:
		return
	if has_transport() and p_my_transport_id() == tid:
		return
	var nm: = "Transport"
	var main = p_main()
	if main != null and "ents" in main and main.ents.has(tid) and is_instance_valid(main.ents[tid]):
		nm = str(main.ents[tid].get("ent_name")) if main.ents[tid].get("ent_name") != null else nm
	print("JOBSRO ride: my transport %d from a ride frame (cos.cargo had %s)" % [tid, str(p_my_transport_id())])
	cargo = {"transport": {"id": tid, "name": nm}, "slots": cargo.get("slots", []) if has_transport() else [], "value": 0, "size": maxi(5, int(cargo.get("size", 5))), "cells": []}
	transport_btn["summoned"] = true
	changed.emit("cos.cargo")

func p_self_mount_init(d: Dictionary) -> void :
	var me = d.get("self")
	if not (me is Dictionary):
		return
	var m = (me as Dictionary).get("mount")
	if m is Dictionary and m.get("transport") != null:
		var sid: = int(me.get("id", p_self_id()))
		ridden[int(m.transport)] = sid
		p_self_transport(int(m.transport), sid)

func p_zone_late(tid: int) -> void :
	if ridden.has(tid) and int(ridden[tid]) == p_self_id():
		return
	var tree = Engine.get_main_loop()
	if not (tree is SceneTree):
		p_no_transport()
		return
	tree.create_timer(P_ZONE_GRACE_S).timeout.connect( func():
		if not has_transport() or p_my_transport_id() != tid:
			return
		var main = p_main()
		var here: bool = main != null and "ents" in main and main.ents.has(tid) and is_instance_valid(main.ents[tid])
		if not here and not (ridden.has(tid) and int(ridden[tid]) == p_self_id()):
			p_no_transport())
