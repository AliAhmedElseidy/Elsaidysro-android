extends "res://scripts/ui/beta_dialog.gd"















const EVENT_ID: = "arena_1v1"
const C2S_REGISTER: = "event.register"


const ROOM_ZONES_DEFAULT: = ["arena_1v1"]
const COUNT_S: = 10.0

static var instance: Node = null
var state: = "idle"
var queued_at: = 0.0
var start_at: = 0.0
var count_t0: = 0.0
var opponent: = ""
var last_result: = {}
var hud: Control = null
var paused_left: = -1
var in_arena: = false

func _ready() -> void :
	super._ready()
	instance = self
	hud = load("res://scripts/ui/arena_hud.gd").new()
	hud.arena = self
	( func():
		if is_instance_valid(hud) and get_parent() != null:
			get_parent().add_child(hud)).call_deferred()

func _exit_tree() -> void :
	if instance == self:
		instance = null
	if is_instance_valid(hud):
		hud.queue_free()

static func room_zones() -> Array:
	var f: = FileAccess.open("res://data/arena_zone.json", FileAccess.READ)
	if f != null:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary and j.get("roomZones") is Array:
			return j.roomZones
	return ROOM_ZONES_DEFAULT

func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		d = {}
	match t:
		"event.queue":
			if str(d.get("id", "")) != EVENT_ID:
				return
			var qs: = str(d.get("state", "")).to_lower()
			if bool(d.get("queued", false)) or qs in ["registered", "queued", "waiting"]:
				_set_state("queued", d)
			elif state == "queued":
				_set_state("idle", d)
		"event.transfer":
			if str(d.get("eventId", "")) == EVENT_ID:
				in_arena = true
				_set_state("found", d)
			elif str(d.get("reason", "")) == "event_end" and in_arena:
				in_arena = false
				if state != "result":
					_set_state("idle", d)
		"zone.init":
			var zid: = str(d.get("zoneId", d.get("zone", "")))
			p_reopen(zid)
			if zid in room_zones():
				in_arena = true
				if not (state in ["countdown", "fight"]):
					_set_state("found", d)
			elif zid != "" and not (zid in room_zones()) and state in ["countdown", "fight"]:
				in_arena = false
				_set_state("idle", d)
		"event.match":
			if not in_arena and p_in_room():
				in_arena = true
			if not in_arena:
				return
			var ph: = str(d.get("phase", d.get("state", ""))).to_lower()
			_opp_from_teams(d)
			p_match_phase(ph, d)
		"event.event":
			if not in_arena and p_in_room():
				in_arena = true
			if not in_arena:
				return
			match str(d.get("type", "")):
				"countdown":
					paused_left = -1
					if d.get("endsAt") != null and float(d.endsAt) > 0.0:
						start_at = float(d.endsAt)
					elif d.get("countdownMs") != null and float(d.countdownMs) > 0.0:
						start_at = _server_now() + float(d.countdownMs)
					_set_state("countdown", d)
				"countdown_paused", "paused":
					p_pause(d)
				"fight":
					paused_left = -1
					_set_state("fight", d)
		"arena.result":
			in_arena = false
			p_pending = d
			_set_state("result", d)
		"err":
			var key: = str(d.get("key", ""))
			if key.begins_with("err.arena") and state == "queued":
				_set_state("idle", d)
		_:
			if t.begins_with("arena.") and d.get("state") != null:
				var raw: = str(d.get("state", "")).to_lower()
				if raw in ["idle", "queued", "found", "countdown", "fight", "result"]:
					if raw in ["found", "countdown", "fight"]:
						in_arena = true
					_set_state(raw, d)


func _opp_from_teams(d: Dictionary) -> void :
	var my_team = (d.get("you") as Dictionary).get("team") if d.get("you") is Dictionary else null
	if not (d.get("teams") is Array):
		return
	for tm in d.teams:
		if not (tm is Dictionary) or not (tm.get("members") is Array):
			continue
		if my_team != null and str(tm.get("team", tm.get("id", ""))) == str(my_team):
			continue
		for m in tm.members:
			if m is Dictionary and str(m.get("charId", "")) != _self_char() and str(m.get("name", "")) != "":
				opponent = str(m.name)
				return

func _self_char() -> String:
	var m = root.main if root != null and root.get("main") != null else null
	return str(m.self_info.get("charId", "")) if m != null and m.get("self_info") is Dictionary else ""

func _set_state(s: String, d: Dictionary) -> void :
	var prev: = state
	state = s
	var opp = d.get("opponent", d.get("enemy", d.get("rival")))
	if opp is Dictionary:
		opponent = str(opp.get("name", ""))
	elif opp != null:
		opponent = str(opp)
	elif d.get("opponentName") != null:
		opponent = str(d.opponentName)
	match s:
		"idle":
			queued_at = 0.0
			start_at = 0.0
			paused_left = -1
			opponent = ""
		"queued":
			if prev != "queued":
				queued_at = Time.get_ticks_msec()
		"found", "countdown":
			for kk in ["startAt", "fightAt", "countdownUntil", "endsAt"]:
				if d.get(kk) != null and float(d.get(kk)) > 0.0:
					start_at = float(d.get(kk))
			if d.get("seconds") != null:
				start_at = _server_now() + float(d.seconds) * 1000.0
			if s == "countdown" and prev != "countdown":
				count_t0 = Time.get_ticks_msec()
		"fight":
			paused_left = -1
		"result":
			last_result = d
			paused_left = -1
			if root != null and root.has_method("open_window"):
				root.open_window("arena_result", d)
	if visible:
		setup(null)
		queue_redraw()
	if is_instance_valid(hud):
		hud.queue_redraw()

func _server_now() -> float:
	var net: = get_node_or_null("/root/Net")
	return float(net.server_now()) if net != null and net.has_method("server_now") else Time.get_unix_time_from_system() * 1000.0


func count_left() -> int:
	if state != "countdown" and state != "found":
		return 0
	if paused_left >= 0:
		return paused_left
	if start_at > 0.0:
		return clampi(int(ceil((start_at - _server_now()) / 1000.0)), 0, int(COUNT_S))
	if state == "countdown":
		return clampi(int(ceil(COUNT_S - (Time.get_ticks_msec() - count_t0) / 1000.0)), 0, int(COUNT_S))
	return 0

func queue_secs() -> int:
	return int((Time.get_ticks_msec() - queued_at) / 1000.0) if queued_at > 0.0 else 0


func setup(_arg) -> void :
	title = "Arena 1v1"
	win_w = 380.0
	match state:
		"queued":
			body = "Searching for an opponent... %d:%02d" % [queue_secs() / 60, queue_secs() % 60]
			buttons = [["cancel", "Cancel queue", true], ["close", "Close", true]]
		"found", "countdown":
			body = "Match found%s. Get ready!" % ((" - vs " + opponent) if opponent != "" else "")
			buttons = [["close", "Close", true]]
		"fight":
			body = "The duel is on%s." % ((" - vs " + opponent) if opponent != "" else "")
			buttons = [["close", "Close", true]]
		_:
			body = "Fight one player in the Arena. Start the queue; when an opponent is found you are moved into the arena. " + \
			"10 seconds to prepare (move and buffs, no attacks), then the duel starts."
			buttons = [["start", "Start queue", true], ["rank", "Rankings", true], ["close", "Close", true]]
	footer = ""

func on_button(id: String) -> void :
	match id:
		"start":
			send(C2S_REGISTER, {"id": EVENT_ID})
			_set_state("queued", {})
		"cancel":
			send(C2S_REGISTER, {"id": EVENT_ID, "cancel": true})
			_set_state("idle", {})
		"rank":
			close()
			if root != null and root.has_method("open_window"):
				root.open_window("ranking", "arena")
		_:
			close()




func p_in_room() -> bool:
	var m = root.main if root != null and root.get("main") != null else null
	return m != null and str(m.get("zone_loaded")) in room_zones()






func p_match_phase(ph: String, d: Dictionary) -> void :
	var ms: = float(d.get("countdownMs")) if d.get("countdownMs") != null else -1.0
	match ph:
		"waiting":
			paused_left = -1
			start_at = 0.0
			if state != "found":
				_set_state("found", d)
		"countdown", "prepare", "starting":
			paused_left = -1
			if ms > 0.0:
				start_at = _server_now() + ms
			_set_state("countdown", d)
		"paused":
			p_pause(d)
		"fight", "running", "started", "battle":
			paused_left = -1
			_set_state("fight", d)
		"ended":
			pass
		_:
			if ms > 0.0:
				start_at = _server_now() + ms
				_set_state("countdown", d)

func p_pause(d: Dictionary) -> void :
	var ms: = float(d.get("countdownMs")) if d.get("countdownMs") != null else -1.0
	paused_left = clampi(int(ceil(ms / 1000.0)), 0, int(COUNT_S)) if ms >= 0.0 else count_left()
	if state != "countdown":
		_set_state("countdown", d)
	if is_instance_valid(hud):
		hud.queue_redraw()





static var p_pending: = {}

func p_result(d: Dictionary) -> void :
	if opponent != "" and d.get("opponent") == null and d.get("opponentName") == null:
		d["opponentName"] = opponent
	p_pending = d
	_set_state("result", d)

func p_reopen(zid: String) -> void :
	if p_pending.is_empty() or zid == "" or zid in room_zones():
		return
	var d: = p_pending
	p_pending = {}
	in_arena = false
	if root != null and root.has_method("open_window"):
		root.open_window("arena_result", d)
