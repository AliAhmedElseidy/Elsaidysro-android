extends Node











const EVENT_ID: = "solo_unique"

static var instance = null
var root = null
var main = null
var on: = false
var zone: = {}
var st: = {}
var st_at: = 0.0
var result: = {}

func _ready() -> void :
	instance = self
	var net = get_node_or_null("/root/Net")
	if net != null and net.has_signal("frame"):
		net.frame.connect(_on_frame)

func _exit_tree() -> void :
	if instance == self:
		instance = null

func _on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	match t:
		"event.zone":
			_zone(d)
		"solo.state":
			st = d
			st_at = float(Time.get_ticks_msec())
			_damage_panel(d)
		"solo.result":
			result = d
			if root != null and root.has_method("open_window"):
				root.open_window("solo_result", d)
		"err", "event.error":
			_err(str(d.get("key", d.get("code", ""))), d)
		"event.queue":
			if str(d.get("state", d.get("status", ""))) == "refused":
				_err(str(d.get("key", "")), d)

func _zone(d: Dictionary) -> void :
	var solo: bool = str(d.get("mode", "")) == "solo" and d.get("inEvent", true) != false
	if solo and not on:
		on = true
		zone = d
		_enter()
	elif solo:
		zone = d
	elif on:
		on = false
		zone = {}
		st = {}
		if root != null and root.has_method("_p21e_damage"):
			root._p21e_damage({"id": -1, "reset": true})


func _enter() -> void :
	var mc = root.get("macro") if root != null else null
	if mc != null and mc.get("e") != null and (blocks("macro") or blocks("autoHunt")):
		mc.stop("sys.macro.end")
	get_tree().create_timer(3.0).timeout.connect(_warm)
	var fl = load("res://scripts/follow.gd").instance
	if fl != null and is_instance_valid(fl) and fl.has_method("stop"):
		fl.stop("event")


func blocks(kind: String) -> bool:
	return on and zone.get(kind) != null and zone.get(kind) == false

static func blocked(kind: String) -> bool:
	return instance != null and is_instance_valid(instance) and instance.blocks(kind)

func register(room: = "") -> void :
	var p: = {"id": EVENT_ID}
	if room != "":
		p.room = room
	Net.send("event.register", p)

const ROOM_NAME: = {"str": "STR", "int": "INT"}

func _err(key: String, d: Dictionary) -> void :
	match key:
		"err.event.solo.choose_room":
			if root != null and root.has_method("open_window"):
				root.open_window("solo_room_pick", d)
		"err.event.solo.wrong_room":
			var rm: = str(d.get("room", "")).to_lower()
			_say("This room is for %s characters only." % ROOM_NAME.get(rm, rm.to_upper()) if rm != "" else "This room is not for your character build.")

func _say(s: String) -> void :
	if not load("res://scripts/ui/orig_notice.gd").say(s, "quest") and root != null and root.has_method("toast"):
		root.toast(s, 4.0)


func boss_name() -> String:
	var id: = int(st.get("entityId", -1)) if st.get("entityId") != null else -1
	var e = main.ents.get(id) if main != null and main.get("ents") != null else null
	if e != null and is_instance_valid(e) and str(e.get("ename")) != "":
		return str(e.ename)
	var rm: = str(zone.get("soloRoom", "")).to_lower()
	return "Thief Boss Kalia" + (" (%s)" % ROOM_NAME.get(rm, rm.to_upper()) if rm != "" else "")



func _damage_panel(d: Dictionary) -> void :
	if root == null or not root.has_method("_p21e_damage"):
		return
	var top: Array = []
	var rows: Array = d.get("top5") if d.get("top5") is Array else []
	var you: Dictionary = d.get("you") if d.get("you") is Dictionary else {}
	var my_name: = str(main.self_ent.ename) if main != null and main.get("self_ent") != null else ""
	var my_rank: = 0
	for i in rows.size():
		var r = rows[i]
		if r is Dictionary:
			top.append({"rank": int(r.get("rank", i + 1)), "name": str(r.get("name", "")), "dmg": int(float(r.get("damage", r.get("dmg", 0))))})
			if my_name != "" and str(r.get("name", "")) == my_name:
				my_rank = i + 1
	var ph: = str(d.get("phase", ""))
	root._p21e_damage({"id": int(d.get("entityId", -1)) if d.get("entityId") != null else -1, "top": top, 
		"me": {"rank": my_rank, "dmg": int(float(you.get("damage", 0)))}, "final": ph == "ended" or ph == "result", 
		"p413": {"pct": float(you.get("pct", 0.0)), "eligible": bool(you.get("eligible", false)), "pool": d.get("poolGs")}})
	var jh = root.get("p106_hud")
	if jh != null and is_instance_valid(jh):
		jh.queue_redraw()


func build() -> Array:
	var si: Dictionary = main.self_info if main != null and main.get("self_info") is Dictionary else {}
	var s: = int(si.get("str", 0))
	var i: = int(si.get("int", 0))
	var cw = root.win("char") if root != null and root.has_method("win") else null
	if cw != null and cw.get("me") is Dictionary and (int(cw.me.get("str", 0)) > 0 or int(cw.me.get("int", 0)) > 0):
		s = int(cw.me.get("str", 0))
		i = int(cw.me.get("int", 0))
	return [s, i]




const KALIA_SKILLS: = ["msk_33950", "msk_33951", "msk_33952", "msk_33953", "msk_33954", "msk_33955", "msk_33956"]

func _warm() -> void :
	if not on or main == null or main.get("self_ent") == null or not is_instance_valid(main.self_ent):
		return
	var n: int = load("res://scripts/fx/skill_fx.gd").warmup(main.self_ent, [], [], KALIA_SKILLS)
	print("JOBSRO p415b solo warm-up: %d effect entries queued" % n)
