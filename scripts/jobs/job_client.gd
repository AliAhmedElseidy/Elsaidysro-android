extends Node










signal changed(what: String)

static var instance: Node = null

var job: = {}
var trade: = {}
var zealot: = {}
var last_result: = {}
var _result_at: = 0.0

func _ready() -> void :
	instance = self
	var net = get_node_or_null("/root/Net")
	if net != null and net.has_signal("frame"):
		net.frame.connect(_on_frame)
	var zz: = Node.new()
	zz.name = "ZealotZone"
	zz.set_script(load("res://scripts/jobs/zealot_zone.gd"))
	add_child(zz)
	var kz: = Node.new()
	kz.name = "KaliaZone"
	kz.set_script(load("res://scripts/jobs/zealot_zone.gd"))
	kz.p411_zone = "kalia_hideout"
	kz.p411_lights = "res://data/kalia_hideout_lights.json"
	kz.p411_data = "res://data/kalia_zone.json"
	add_child(kz)
	var az: = Node.new()
	az.name = "ArenaZone"
	az.set_script(load("res://scripts/jobs/zealot_zone.gd"))
	az.p411_zone = "arena_1v1"
	az.p411_lights = "res://data/arena_1v1_lights.json"
	az.p411_data = "res://data/arena_zone.json"
	add_child(az)
	var gz: = Node.new()
	gz.name = "GuildBossZone"
	gz.set_script(load("res://scripts/jobs/zealot_zone.gd"))
	gz.p411_zone = "guild_boss_room"
	gz.p411_lights = "res://data/guild_boss_room_lights.json"
	gz.p411_data = "res://data/guild_boss_zone.json"
	add_child(gz)
	var t173: = Timer.new()
	t173.wait_time = 2.0
	t173.autostart = true
	t173.timeout.connect(p173_tick)
	add_child(t173)

func _exit_tree() -> void :
	if instance == self:
		instance = null


func _on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	p_zealot_seen(t, d)
	p_safe_frame(t, d)
	match t:
		"zone.init":
			var s = d.get("self")
			if s is Dictionary and s.get("job") is Dictionary:
				_set_job(s.job)
			others.clear()
			for a in d.get("entities", []):
				if a is Dictionary and a.get("id") != null and (a.get("job") != null or a.get("jobType") != null):
					_note_other(int(a.id), a)
			if not others.is_empty():
				changed.emit("others")
				p109_sync.call_deferred()
		"job.info", "job.update", "job.state":
			_set_job(d)
		"caravan.state":
			trade = d.duplicate()
			trade["_rx"] = Time.get_ticks_msec()
			changed.emit("trade")
		"caravan.result":
			last_result = d.duplicate()
			_result_at = Time.get_ticks_msec()
			_announce_result(d)
			changed.emit("trade")
		"job.schedule":
			schedule = d.duplicate(true)
			changed.emit("schedule")
		"zealot.state":
			zealot = d.duplicate()
			zealot["_rx"] = Time.get_ticks_msec()
		"event.event":
			_zealot_event(d)
			changed.emit("zealot")
		"state.delta":
			for a in d.get("add", []):
				if a is Dictionary and a.get("id") != null and (a.get("job") != null or a.get("jobType") != null):
					_note_other(int(a.id), a)
				elif a is Dictionary and a.get("id") != null and str(a.get("kind", "")) == "player" and others.has(int(a.id)):
					others.erase(int(a.id))
					p109_sync.call_deferred()
			for r in d.get("rem", []):
				others.erase(int(r) if (r is int or r is float) else -1)
		"entity.job", "job.entity":
			if d.get("id") != null:
				_note_other(int(d.id), d)
				_self_entity_job(d)
		"job.death":
			_job_death(d)
		"job.cast":
			p148_cast(d)
		"job.cooldown":
			p148_cd[str(d.get("key", ""))] = d.duplicate()
			changed.emit("job")
		"sys.notice", "chat.recv":
			_notice(d)
		"revive.result", "zone.init":
			job_death = {}
			p109_sync.call_deferred()
			get_tree().create_timer(1.0).timeout.connect(p109_sync)

func _set_job(d: Dictionary) -> void :
	p109_sync.call_deferred()
	var d0: Dictionary = d
	d = job.duplicate()
	d.merge(d0, true)
	job = d.duplicate()
	job.merge({
		"job": str(d.get("job", d.get("type", ""))).to_lower() if d.get("job", d.get("type")) != null else "", 
		"name": str(d.get("name", d.get("alias", ""))) if d.get("name", d.get("alias")) != null else "", 
		"level": int(d.get("level", 1)) if d.get("level") != null else 1, 
		"active": bool(d.get("active", false)), 
		"bonus": d.get("bonus") if d.get("bonus") is Dictionary else {}, 
		"_rx": Time.get_ticks_msec(), 
	}, true)
	changed.emit("job")
	var ur1 = UiRoot.instance
	if ur1 != null and ur1.get("top") != null:
		ur1.top.queue_redraw()


func register(kind: String, alias: String) -> void :
	_send("job.register", {"job": kind, "name": alias})

func activate(on: bool) -> void :
	_send("job.activate", {"on": on})

func deposit(gold: int) -> void :
	_send("caravan.deposit", {"gold": gold})

func refresh_job() -> void :
	_send("job.info", {})

func refresh_caravan() -> void :
	_send("caravan.state", {})

func _send(t: String, d: Dictionary) -> void :
	var net = get_node_or_null("/root/Net")
	if net != null:
		net.send(t, d)
	print("JOBSRO job send %s %s" % [t, JSON.stringify(d)])


func has_job() -> bool:
	return str(job.get("job", "")) in ["thief", "hunter", "trader"]

func job_kind() -> String:
	return str(job.get("job", ""))

func job_title() -> String:
	return {"thief": "Thief", "hunter": "Hunter", "trader": "Trader"}.get(job_kind(), "None")

func bonus_text() -> String:
	var b: Dictionary = job.get("bonus", {}) if job.get("bonus") is Dictionary else {}
	var lv: = int(job.get("level", 1))
	var s: = int(b.get("str", 0))
	var i: = int(b.get("int", 0))
	if s <= 0 and i <= 0:
		return "+%d STR  +%d INT (job mode)" % [lv, lv]
	return "+%d STR  +%d INT" % [s, i]

func trade_phase() -> String:
	return str(trade.get("phase", "")) if trade.get("phase") != null else ""

static func num(v) -> float:
	return float(v) if v is float or v is int else 0.0

func ms_until(key: String, src: Dictionary) -> float:
	var rel: = key.trim_suffix("At") + "InMs"
	if src.get(rel) != null:
		return maxf(0.0, num(src.get(rel)) - (Time.get_ticks_msec() - num(src.get("_rx", Time.get_ticks_msec()))))
	var at: = num(src.get(key))
	if at <= 0.0:
		return -1.0
	var net = get_node_or_null("/root/Net")
	var now: float = net.server_now() if net != null and net.has_method("server_now") else Time.get_unix_time_from_system() * 1000.0
	return maxf(0.0, at - now)

static func clock(ms: float) -> String:
	var s: = int(ceil(ms / 1000.0))
	return "%d:%02d" % [s / 60, s % 60]

static func gold_text(v) -> String:
	var s: = str(int(num(v)))
	var out: = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out

func result_recent() -> bool:
	return not last_result.is_empty() and Time.get_ticks_msec() - _result_at < 120000.0


func _announce_result(d: Dictionary) -> void :
	var outcome: = str(d.get("outcome", "")).to_lower()
	var pay: = num(d.get("payout", d.get("gold", 0)))
	var text: = ""
	match outcome:
		"arrived", "delivered", "success":
			text = "The caravan reached Hotan. You received %s gold." % gold_text(pay) if pay > 0.0 else "The caravan reached Hotan."
		"destroyed", "robbed", "failed":
			if pay > 0.0:
				text = "The caravan was destroyed. Your share: %s gold (damage %s, rank %d)." % [gold_text(pay), gold_text(d.get("damage", 0)), int(num(d.get("rank", 0)))]
			else:
				text = "The caravan was destroyed."
		_:
			text = "Caravan event ended. Payout: %s gold." % gold_text(pay)
	var ur = UiRoot.instance
	if ur != null and ur.has_method("toast"):
		ur.toast(text)
	var main = get_tree().current_scene if get_tree() != null else null
	if main != null and main.get("hud") != null and main.hud.get("chat_lines") is Array:
		main.hud.chat_lines.append(["system", text])
		main.hud.queue_redraw()
	print("JOBSRO trade result %s" % JSON.stringify(d))




var others: = {}

func _note_other(id: int, a: Dictionary) -> void :
	var src: Dictionary = a.job if a.get("job") is Dictionary else a
	var kind: = str(src.get("type", src.get("job", a.get("jobType", "")))).to_lower()
	if a.get("job") is String:
		kind = str(a.job).to_lower()
	var on_default: = a.get("job") is Dictionary and src.get("active") == null and src.get("on") == null
	var info: = {"kind": kind, "active": on_default or bool(src.get("on", src.get("active", a.get("on", a.get("jobActive", false))))), 
		"name": str(src.get("name", a.get("jobName", ""))) if src.get("name", a.get("jobName")) != null else ""}
	if kind in ["thief", "hunter", "trader"]:
		others[id] = info
	else:
		others.erase(id)
	changed.emit("others")
	p109_sync.call_deferred()


func job_of(id: int, self_id: int) -> Dictionary:
	if id == self_id:
		return {"kind": job_kind(), "active": true, "name": str(job.get("name", ""))} if has_job() and bool(job.get("active", false)) else {}
	var o = others.get(id)
	return o if o is Dictionary and bool(o.get("active", false)) else {}




static var _suits: = {}

static func suits() -> Dictionary:
	if _suits.is_empty():
		var p: = "res://data/job_suits.json"
		var j = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
		_suits = j if j is Dictionary else {"_": true}
	return _suits

func p109_sync() -> void :
	var main = get_tree().current_scene if get_tree() != null else null
	if main == null or not (main.get("ents") is Dictionary):
		return
	var sid: = int(main.get("self_id")) if main.get("self_id") != null else -1
	for id in main.ents:
		var e = main.ents[id]
		if not is_instance_valid(e) or str(e.get("kind")) != "player" or e.get("chr") == null:
			continue
		p109_apply(e, job_of(int(id), sid))

func p109_apply(e: Node, jb: Dictionary) -> void :
	if e.has_meta("p213_ctf_suit"):
		return
	var chr = e.get("chr")
	if chr == null or not chr.has_method("set_job_suit"):
		return
	if jb.is_empty():
		chr.set_job_suit("", [], [])
		return
	var body: = str(chr.get("style")).get_slice("_", 0)
	var s: = suits()
	var parts = (s.get(str(jb.kind), {}) as Dictionary).get(body, []) if s.get(str(jb.kind)) is Dictionary else []
	if not (parts is Array) or parts.is_empty():
		chr.set_job_suit("", [], [])
		return
	var hd = s.get("hides", [])
	if hd is Dictionary:
		hd = hd.get(str(jb.kind), [])
	chr.set_job_suit("%s:%s" % [str(jb.kind), body], parts, hd if hd is Array else [])


func _zealot_event(d: Dictionary) -> void :
	var t: = str(d.get("type", d.get("kind", "")))
	var text: = ""
	if t == "unique_spawn":
		if d.get("uniqueRoomName") != null:
			text = "%s appeared in the %s" % [str(d.get("uniqueName", "A unique")), str(d.uniqueRoomName)]
		else:
			text = "%s appeared in room %d" % [str(d.get("uniqueName", "A unique")), int(num(d.get("uniqueRoom", d.get("index", 1))))]
	elif t == "unique_dead":
		var who: = str(d.get("killerName", ""))
		text = ("%s was defeated by %s" % [str(d.get("uniqueName", "The unique")), who]) if who != "" else ("%s was defeated" % str(d.get("uniqueName", "The unique")))
	if text == "":
		return
	var ur = UiRoot.instance
	if ur != null and ur.has_method("toast"):
		ur.toast(text, 3.0)






var job_death: = {}

func _self_entity_job(d: Dictionary) -> void :
	var main = get_tree().current_scene if get_tree() != null else null
	if main == null or main.get("self_id") == null or int(d.id) != int(main.self_id) or job.is_empty():
		return
	job["active"] = bool(d.get("on", job.get("active", false)))
	changed.emit("job")
	p109_sync.call_deferred()

func _job_death(d: Dictionary) -> void :
	var main = get_tree().current_scene if get_tree() != null else null
	if main != null and main.get("self_id") != null and d.get("id") != null and int(d.id) != int(main.self_id):
		return
	job_death = d.duplicate()
	changed.emit("job")

func channel_ok() -> bool:
	return job.get("channelOk") == null or bool(job.get("channelOk"))

const NOTICE: = {
	"sys.job.registered": "You are now a %s: %s.", 
	"sys.caravan.waiting": "The trade caravan waits in Jangan: it leaves in %d min. Hunters can add gold at Specialty Trader Jodaesan.", 
	"sys.caravan.started": "The trade caravan left Jangan for Hotan. Pot: %s gold.", 
	"sys.caravan.arrived": "The trade caravan reached Hotan: hunters are paid x%s.", 
	"sys.caravan.destroyed": "The trade caravan was destroyed: the thieves share the pot of %s gold.", 
	"sys.caravan.deposited": "You added %s gold to the caravan (your total %s, x%s on arrival).", 
}

func _notice(d: Dictionary) -> void :
	var key: = str(d.get("key", ""))
	if not NOTICE.has(key):
		if key == "raw":
			var p0: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
			var rt: = str(p0.get("text", d.get("text", "")))
			if rt.to_lower().contains("caravan"):
				_red_notice(rt)
			return
		if key.begins_with("sys.caravan."):
			var t0: = str(load("res://scripts/ui/chat_format.gd").sys_text(d))
			if t0 != "":
				_red_notice(t0)
		return
	var p: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
	var text: = ""
	match key:
		"sys.job.registered": text = NOTICE[key] %[str(p.get("job", "")).capitalize(), str(p.get("name", ""))]
		"sys.caravan.waiting": text = NOTICE[key] %int(num(p.get("minutes", 10)))
		"sys.caravan.started": text = NOTICE[key] %gold_text(p.get("pot", 0))
		"sys.caravan.arrived": text = NOTICE[key] %str(snappedf(num(p.get("multiplier", 3)), 0.1)).trim_suffix(".0")
		"sys.caravan.destroyed": text = NOTICE[key] %gold_text(p.get("pot", 0))
		"sys.caravan.deposited": text = NOTICE[key] %[gold_text(p.get("gold", 0)), gold_text(p.get("total", 0)), 
			str(snappedf(num(p.get("multiplier", 3)), 0.1)).trim_suffix(".0")]
	if key.begins_with("sys.caravan."):
		_red_notice(text)
		return
	var ur = UiRoot.instance
	if ur != null and ur.has_method("toast"):
		ur.toast(text, 3.5)


func _red_notice(text: String) -> void :
	if load("res://scripts/ui/orig_notice.gd").say(text, "notice"):
		return
	var ur = UiRoot.instance
	if ur != null and ur.has_method("toast"):
		ur.toast(text, 5.0)



func caravan_pos(main_node) -> Dictionary:
	var ph: = trade_phase()
	if not (ph in ["waiting", "running", "moving"]):
		return {}
	var zid: = str(trade.get("zoneId", ""))
	var eid = trade.get("entityId")
	if eid != null and main_node != null and main_node.get("ents") is Dictionary:
		var e = main_node.ents.get(int(float(eid)))
		if e != null and is_instance_valid(e):
			return {"zone": str(main_node.zone_id), "x": float(e.bx), "z": float(e.bz)}
	if trade.get("x") == null or trade.get("z") == null:
		return {}
	return {"zone": zid, "x": num(trade.x), "z": num(trade.z)}


func trade_num(keys: Array):
	for kk in keys:
		if trade.get(kk) != null:
			return num(trade.get(kk))
	return null

func result_age_ms() -> float:
	return Time.get_ticks_msec() - _result_at


func ms_since(key: String, src: Dictionary) -> float:
	var at: = num(src.get(key))
	if at <= 0.0:
		return -1.0
	var net = get_node_or_null("/root/Net")
	var now: float = net.server_now() if net != null and net.has_method("server_now") else Time.get_unix_time_from_system() * 1000.0
	return maxf(0.0, now - at)


func leave() -> void :
	_send("job.leave", {})



func leave_wait_ms() -> float:
	if job.get("canLeaveInMs") != null:
		return maxf(0.0, num(job.canLeaveInMs) - (Time.get_ticks_msec() - num(job.get("_rx", Time.get_ticks_msec()))))
	for kk in ["canLeaveAt", "leaveAt"]:
		if job.get(kk) != null:
			return ms_until(kk, job)
	if job.get("registeredAt") != null:
		var since: = ms_since("registeredAt", job)
		return maxf(0.0, 86400000.0 - since) if since >= 0.0 else -1.0
	return -1.0




var p148_casting: = {}
var p148_cd: = {}
const P148_CANCEL: = {"move": "you moved", "damage": "you were hit", "attack": "you attacked", "dead": "you died", 
	"zone": "you changed area", "cancel": "cancelled"}

func p148_cast(d: Dictionary) -> void :
	var st: = str(d.get("state", ""))
	if st == "start":
		p148_casting = d.duplicate()
		p148_casting["_rx"] = Time.get_ticks_msec()
	else:
		p148_casting = {}
		if st == "cancel":
			var what: = "Job mode" if str(d.get("action", "")) in ["activate", "on", ""] else "Leaving job mode"
			var ur = UiRoot.instance
			if ur != null and ur.has_method("toast"):
				ur.toast("%s stopped: %s." % [what, str(P148_CANCEL.get(str(d.get("reason", "cancel")), "cancelled"))], 3.0)
	changed.emit("job")

func p148_cancel() -> void :
	_send("job.cancel", {})

func is_active() -> bool:
	return has_job() and bool(job.get("active", false))


func p148_switch_locked() -> bool:
	return bool(job.get("switchLocked", false)) or (is_active() and job.get("switchLocked") == null)

func p148_bot_allowed() -> bool:
	return bool(job.get("botAllowed", true)) if job.get("botAllowed") != null else not is_active()




func p173_tick() -> void :
	if (has_job() and bool(job.get("active", false))) or not others.is_empty():
		p109_sync()




var schedule: = {}

func next_start_ms(kind: String) -> float:
	var e = schedule.get(kind)
	if not (e is Dictionary) or e.get("nextStartAt") == null:
		return -1.0
	var at: = num(e.get("nextStartAt"))
	if at <= 0.0:
		return -1.0
	var net = get_node_or_null("/root/Net")
	if net == null or not net.has_method("server_now"):
		return -1.0
	var left: float = at - float(net.server_now())
	return left if left > 0.0 else -1.0

static func hms(ms: float) -> String:
	var s: = int(ceil(ms / 1000.0))
	return "%d:%02d:%02d" % [s / 3600, (s % 3600) / 60, s % 60]




static func party_side(kind) -> String:
	var k: = str(kind).to_lower() if kind != null else ""
	if k in ["trader", "hunter"]:
		return "caravan"
	return "thief" if k == "thief" else ""





var p_zealot_team: = ""

func p_zealot_seen(t: String, d: Dictionary) -> void :
	var key: = str(d.get("key", "")) if t == "sys.notice" else ""
	if t != "sys.zealot.entered" and key != "sys.zealot.entered":
		return
	var pr = d.get("params")
	var team: = str(d.get("team", pr.get("team", "") if pr is Dictionary else ""))
	if team in ["hunter", "thief"]:
		p_zealot_team = team
		changed.emit("zealot")

func zealot_side() -> String:
	if p_zealot_team != "":
		return p_zealot_team
	var k: = job_kind() if has_job() else ""
	return "thief" if k == "thief" else ("hunter" if k in ["hunter", "trader"] else "")






var p_safe: = {}
var p_safe_self: = {}

func p_safe_frame(t: String, d: Dictionary) -> void :
	match t:
		"zone.init":
			p_safe.clear()
			for a in d.get("entities", []):
				if a is Dictionary:
					p_safe_note(a)
			var sf = d.get("self")
			var main = get_tree().current_scene if get_tree() != null else null
			if sf is Dictionary and main != null and main.get("self_id") != null:
				var s2: Dictionary = sf.duplicate()
				s2["id"] = int(main.self_id)
				p_safe_note(s2)
		"state.delta":
			for r in d.get("rem", []):
				if r is int or r is float:
					p_safe.erase(int(r))
			for a in d.get("add", []):
				if a is Dictionary:
					p_safe_note(a)
		"entity.trade_safe":
			p_safe_note(d)
		"trade.safe":
			p_safe_self = d.duplicate()
			var main = get_tree().current_scene if get_tree() != null else null
			if main != null and main.get("self_id") != null:
				p_safe_note({"id": int(main.self_id), "tradeSafe": d.get("tradeSafe", false), "tradeStars": d.get("tradeStars", 0)})
			changed.emit("trade_safe")
		"trade.safe_notice":
			var tx: = str(d.get("text", "")).strip_edges()
			if tx == "" and str(d.get("key", "")) != "":
				tx = str(load("res://scripts/ui/chat_format.gd").sys_text(d))
			if tx != "":
				_red_notice(tx)

func p_safe_note(a: Dictionary) -> void :
	if a.get("id") == null:
		return
	var id: = int(a.id)
	if bool(a.get("tradeSafe", false)):
		p_safe[id] = int(num(a.get("tradeStars", 0)))
	else:
		p_safe.erase(id)

func trade_safe_of(id: int) -> bool:
	return p_safe.has(id)
